#!/usr/bin/env python3
"""PTY regression tests for the MLIR-native vimlite.

The tests deliberately exercise the same user-visible contracts as the
assembly original: cursor positions reported on the status line, file contents
after :w, UTF-8 boundaries and widths, undo, search and page motion.
"""

import fcntl
import os
import pty
import re
import select
import signal
import struct
import sys
import tempfile
import termios
import time

EDITOR = "./vimlite"
CURSOR_RE = re.compile(rb"\x1b\[(\d+);(\d+)H")

failures = []
tests_run = [0]


class Session:
    def __init__(self, path=None, rows=0, cols=0, preload=None, env=None):
        self.master, slave = pty.openpty()
        if rows and cols:
            fcntl.ioctl(slave, termios.TIOCSWINSZ,
                        struct.pack("HHHH", rows, cols, 0, 0))
        self.pid = os.fork()
        if self.pid == 0:
            os.setsid()
            os.dup2(slave, 0)
            os.dup2(slave, 1)
            os.dup2(slave, 2)
            os.close(self.master)
            os.close(slave)
            argv = [EDITOR] + ([path] if path else [])
            os.execve(EDITOR, argv, os.environ if env is None else env)
        os.close(slave)
        self.output = bytearray()
        if preload:
            os.write(self.master, preload)
        self.drain(0.35)

    def drain(self, timeout=0.25):
        deadline = time.time() + timeout
        while time.time() < deadline:
            ready, _, _ = select.select([self.master], [], [], 0.03)
            if not ready:
                continue
            try:
                chunk = os.read(self.master, 65536)
            except OSError:
                return
            if not chunk:
                return
            self.output += chunk

    def send(self, data):
        if isinstance(data, str):
            data = data.encode()
        # A bare Escape is a prefix that consumes lookahead. Give the editor
        # the same inter-key timing a terminal user produces so Escape is
        # delivered as a standalone key instead of swallowing the next byte.
        start = 0
        for i, byte in enumerate(data):
            if byte != 0x1B:
                continue
            if i + 1 < len(data) and data[i + 1] in b"[O":
                continue
            if i > start:
                os.write(self.master, data[start:i])
                self.drain()
            os.write(self.master, b"\x1b")
            self.drain()
            time.sleep(0.12)
            start = i + 1
        if start < len(data):
            os.write(self.master, data[start:])
            self.drain()

    def cursor(self):
        matches = list(CURSOR_RE.finditer(self.output))
        if not matches:
            fail("no cursor position in output")
            return (0, 0)
        return (int(matches[-1].group(1)), int(matches[-1].group(2)))

    def alive(self):
        try:
            os.kill(self.pid, 0)
            return True
        except ProcessLookupError:
            return False

    def close(self):
        try:
            os.close(self.master)
        except OSError:
            pass
        deadline = time.time() + 1.0
        while time.time() < deadline:
            pid, status = os.waitpid(self.pid, os.WNOHANG)
            if pid:
                return os.waitstatus_to_exitcode(status)
            time.sleep(0.01)
        os.kill(self.pid, signal.SIGKILL)
        _, status = os.waitpid(self.pid, 0)
        return os.waitstatus_to_exitcode(status)


def fail(message):
    raise AssertionError(message)


def check(condition, message):
    if not condition:
        fail(message)


def cursor_is(session, line, col, message):
    got = session.cursor()
    check(got == (line, col), f"{message}: expected {line},{col}, got {got}")


def check_file(path, expected, message):
    try:
        with open(path, "rb") as handle:
            data = handle.read()
    except OSError as exc:
        fail(f"{message}: {exc}")
    check(data == expected, f"{message}: expected {expected!r}, got {data!r}")


def write_file(path, data):
    with open(path, "wb") as handle:
        handle.write(data if isinstance(data, bytes) else data.encode())


def finish_quit(session):
    # :q! then ensure the process left cleanly.
    session.send(b":q!\r")
    code = session.close()
    check(code == 0, f"editor exited with {code}")


def test_page_motions(tmp):
    original = b"0\n1\n2\n3\n4\n5\n6\n7\n8\n9"
    for name, keys, expect, line, col, message in [
        ("page-ctrl-f", b"\x06", b"0\n1\n2\n3\n\n5\n6\n7\n8\n9", 4, 1, "Ctrl-F"),
        ("page-half", b"\x04", b"0\n1\n\n3\n4\n5\n6\n7\n8\n9", 3, 1, "Ctrl-D"),
        ("page-half-up", b"\x04\x15", b"\n1\n2\n3\n4\n5\n6\n7\n8\n9", 1, 1, "Ctrl-U"),
        ("page-clamp", b"\x06\x06\x06", b"0\n1\n2\n3\n4\n5\n6\n7\n8\n", 4, 1, "page clamp"),
    ]:
        path = os.path.join(tmp, name)
        write_file(path, original)
        s = Session(path, 6, 20)
        s.send(keys)
        cursor_is(s, line, col, message)
        s.send(b"x")
        s.send(b":w\r")
        check_file(path, expect, message)
        finish_quit(s)
        tests_run[0] += 1

    path = os.path.join(tmp, "page-csi")
    write_file(path, original)
    s = Session(path, 6, 20)
    s.send(b"\x1b[6~\x1b[5~x:w\r")
    check_file(path, b"\n1\n2\n3\n4\n5\n6\n7\n8\n9", "Page Up after Page Down")
    finish_quit(s)
    tests_run[0] += 1


def test_save_as_and_undo(tmp):
    target = os.path.join(tmp, "save-as.txt")
    s = Session()
    s.send(b"idiscard this\x1bu")
    s.send(b"iFASM editor\x1b")
    s.send(b":w " + target.encode() + b"\r")
    check_file(target, b"FASM editor", "undo or :w filename")
    finish_quit(s)
    tests_run[0] += 1


def test_explicit_write_and_saveas(tmp):
    from pathlib import Path

    root = Path(tmp)
    original = root / "write-original.txt"
    existing = root / "write-existing.txt"
    copy = root / "write-copy.txt"
    renamed = root / "write-renamed.txt"
    original.write_bytes(b"original")
    existing.write_bytes(b"untouched")
    s = Session(str(original))
    try:
        s.send(b"i+\x1b")
        s.send(f":w {existing}\r")
        check_file(existing, b"untouched", "unforced write overwrote an existing file")
        check(b"File exists; use ! to overwrite" in s.output, "missing overwrite diagnostic")
        s.send(f":w! {existing}\r:w {copy}\r")
        check_file(existing, b"+original", "forced write did not replace the destination")
        check_file(copy, b"+original", "ordinary write to a new path failed")
        check_file(original, b"original", "writing a copy unexpectedly saved the original")
        s.output.clear()
        s.send(b":q\r")
        check(b"No write since last change" in s.output, "writing a copy cleared the modified flag")
        s.send(f":saveas {root / 'missing-parent' / 'target'}\r:w\r")
        check_file(original, b"+original", "failed save-as changed the current filename")
        s.send(f":saveas {renamed}\r")
        check_file(renamed, b"+original", "save-as failed")
        s.send(b"A!\x1b:w\r")
        check_file(renamed, b"+original!", "save-as did not adopt its successful destination")
        check_file(original, b"+original", "writing after save-as changed the old file")
        s.send(f":set hidden\r:e {existing}\r:e {renamed}\r:saveas! {existing}\r")
        check_file(existing, b"+original", "save-as overwrote another open buffer")
        check(b"File is open in another buffer" in s.output, "missing open-buffer diagnostic")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_forced_write_refuses_retarget_to_open_buffer(tmp):
    from pathlib import Path

    root = Path(tmp)
    original = root / "write-redirected.txt"
    occupied = root / "write-occupied.txt"
    recovered = root / "write-recovered.txt"
    original.write_bytes(b"original")
    occupied.write_bytes(b"occupied")
    s = Session(str(original))
    try:
        s.send(f":set hidden\ri+\x1b:e {occupied}\r:buffer 1\r")
        original.unlink()
        os.link(occupied, original)
        for command in (":w!", f":saveas! {original}"):
            s.output.clear()
            s.send(command + "\r")
            check(b"File is open in another buffer" in s.output,
                  f"{command} ignored the redirected path's open inode")
            check_file(occupied, b"occupied", f"{command} overwrote another open file")
        s.output.clear()
        s.send(b":q\r")
        check(b"No write since last change" in s.output, "failed forced overwrite marked the buffer saved")
        s.send(f":saveas {recovered}\r")
        check_file(recovered, b"+original", "failed forced overwrite lost the pending edits")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_write_protects_inode_loaded_before_retarget(tmp):
    from pathlib import Path

    root = Path(tmp)
    source = root / "inode-source.txt"
    occupied = root / "inode-occupied.txt"
    link = root / "inode-link.txt"
    source.write_bytes(b"source")
    occupied.write_bytes(b"occupied")
    link.symlink_to(occupied.name)
    s = Session(str(source))
    try:
        s.send(f":set hidden\r:e {link}\riPending \x1b:buffer 1\r")
        link.unlink()
        link.symlink_to("inode-removed.txt")
        s.output.clear()
        s.send(f":w! {occupied}\r")
        check(b"File is open in another buffer" in s.output,
              "a redirected buffer stopped protecting its loaded inode")
        check_file(occupied, b"occupied", "forced export overwrote the loaded inode")
        s.send(f":bdelete! 2\r:w! {occupied}\r")
        check_file(occupied, b"source", "closing the stale buffer did not release the inode")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_open_missing_file_aliases(tmp):
    from pathlib import Path

    path = Path(tmp) / "missing-alias-target.txt"
    alias = Path(tmp) / "missing-alias-link.txt"
    alias.symlink_to(path.name)
    s = Session(str(path))
    try:
        s.send(f"ihello\x1b:tabnew {alias}\rA!\x1bgT:w\r")
        check_file(path, b"hello!", "opening an alias of a new file did not share its live edits")
        check(alias.is_symlink(), "saving a shared new file replaced its alias")
    finally:
        s.send(b":qa!\r")
        code = s.close()
    check(code == 0, f"editor exited with {code}")
    tests_run[0] += 1


def test_open_file_aliases(tmp):
    from pathlib import Path

    root = Path(tmp)
    original = root / "identity.txt"
    symlink = root / "identity-symlink.txt"
    hardlink = root / "identity-hardlink.txt"
    original.write_bytes(b"original")
    original.chmod(0o751)
    symlink.symlink_to(original)
    os.link(original, hardlink)
    s = Session(str(original))
    try:
        s.send(b"i+\x1b:set hidden\r")
        for path in (symlink, hardlink):
            s.output.clear()
            s.send(f":e {path}\r")
            check(b"+original" in s.output, f"opening alias {path.name} lost live edits")
        s.send(f":w {hardlink}\r")
        check_file(original, b"+original", "writing an alias did not save the current file")
        s.send(f"gg0xx:w {symlink}\r")
        check_file(hardlink, b"riginal", "a shorter write through a symlink did not truncate its target")
        check(symlink.is_symlink() and os.path.samefile(original, hardlink),
              "writing through an alias changed the link identities")
        check(original.stat().st_mode & 0o777 == 0o751,
              "saving an existing file changed its permissions")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_special_file_open_keeps_buffer(tmp):
    path = os.path.join(tmp, "unsupported-pipe")
    os.mkfifo(path)
    s = Session()
    try:
        s.send(b"iunsaved\x1b:set hidden\r")
        for command in ("e", "split", "tabnew"):
            s.output.clear()
            s.send(f":{command} {path}\r")
            check(b"Could not open file" in s.output, f":{command} blocked or opened a FIFO")
            check(b"unsaved" in s.output, f":{command} did not preserve the previous document")
            check(b":unsupported-pipe" not in s.output, f":{command} left a failed tab behind")
        reader = os.open(path, os.O_RDONLY | os.O_NONBLOCK)
        try:
            s.output.clear()
            s.send(f":w! {path}\r")
            check(b"Could not write file" in s.output, "writing a FIFO with a reader succeeded")
            check(os.read(reader, 64) == b"", "writing a FIFO sent the document to its reader")
        finally:
            os.close(reader)
        s.output.clear()
        s.send(f":w! {path}\r")
        check(b"Could not write file" in s.output, "writing a FIFO without a reader blocked")
        target = os.path.join(tmp, "after-fifo.txt")
        s.send(f":w {target}\r")
        check_file(target, b"unsaved", "buffer was unusable after failed FIFO operations")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_write_requires_observed_destination(tmp):
    path = os.path.join(tmp, "failed-initial-open.txt")
    os.mkfifo(path)
    s = Session(path)
    try:
        check(b"Could not open file" in s.output, "the initial open did not reject the FIFO")
        s.send(b"ipending\x1b")
        os.unlink(path)
        s.output.clear()
        s.send(b":wq\r")
        check(b"File changed on disk" in s.output, "write trusted a name after its initial read failed")
        check(not os.path.exists(path), "the rejected write created the file")
        s.send(b":w!\r")
        check_file(path, b"pending", "a rejected write lost the buffer's pending edits")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_write_quit_rejects_explicit_path(tmp):
    path = os.path.join(tmp, "quit-original.txt")
    target = os.path.join(tmp, "quit-target.txt")
    write_file(path, b"original")
    s = Session(path)
    try:
        s.send(b"i+\x1b")
        for command in ("wq", "x!", "wqa", "wall"):
            s.output.clear()
            s.send(f":{command} {target}\r")
            check(b"Unknown command" in s.output, f":{command} silently accepted a write path")
            check_file(path, b"original", f":{command} unexpectedly wrote the current file")
            check(not os.path.exists(target), f":{command} created an unsupported destination")
        s.send(b":wq\r")
        check_file(path, b"+original", "invalid write-and-quit lost the pending edit")
    finally:
        code = s.close()
    check(code == 0, f"write-and-quit exited with {code}")
    tests_run[0] += 1


def test_write_file_limit_preserves_original(tmp):
    import resource

    path = os.path.join(tmp, "size-limited.txt")
    target = os.path.join(tmp, "size-limited-export.txt")
    original = b"original"
    write_file(path, original)
    s = Session(path)
    try:
        original_limit = resource.prlimit(s.pid, resource.RLIMIT_FSIZE)
        resource.prlimit(s.pid, resource.RLIMIT_FSIZE, (len(original), original_limit[1]))
        s.send(b"i+\x1b:wq\r")
        check_file(path, original, "a rejected write damaged the old file")
        check(b"Could not write file" in s.output, "write limit was not diagnosed")
        s.output.clear()
        s.send(f":w {target}\r:q\r")
        check(not os.path.exists(target), "a rejected export created an incomplete file")
        check(b"No write since last change" in s.output, "failed write-and-quit lost the edit")
        resource.prlimit(s.pid, resource.RLIMIT_FSIZE, original_limit)
        s.send(b":w\r")
        check_file(path, b"+" + original, "failed write did not retain the buffer for retry")
        s.send(b":q!\r")
    finally:
        code = s.close()
    check(code == 0, f"editor exited with {code}")
    tests_run[0] += 1


def test_resize_seals_preserve_original(tmp):
    original = b"original"
    for seal, replacement in ((fcntl.F_SEAL_SHRINK, b"new"),
                              (fcntl.F_SEAL_GROW, b"longer contents")):
        fd = os.memfd_create("vimlite-sealed", os.MFD_ALLOW_SEALING)
        try:
            os.write(fd, original)
            fcntl.fcntl(fd, fcntl.F_ADD_SEALS, seal)
            os.set_inheritable(fd, True)
            s = Session(f"/proc/self/fd/{fd}")
            try:
                s.send(b"0C" + replacement + b"\x1b:w!\r")
                check(os.pread(fd, len(replacement) + len(original), 0) == original,
                      f"rejected sealed resize to {len(replacement)} bytes damaged the file")
                check(b"Could not write file" in s.output, "sealed resize was not diagnosed")
                s.send(b"0Cmodified\x1b:w\r")
                check(os.pread(fd, len(original) + 1, 0) == b"modified",
                      "an allowed in-place write failed after the rejected resize")
            finally:
                finish_quit(s)
        finally:
            os.close(fd)
    tests_run[0] += 1


def test_save_through_dangling_symlink(tmp):
    from pathlib import Path

    root = Path(tmp)
    original = root / "write-source.txt"
    alias = root / "write-dangling.txt"
    intermediate = root / "write-intermediate.txt"
    dest = root / "write-created.txt"
    original.write_bytes(b"payload")
    alias.symlink_to(intermediate.name)
    intermediate.symlink_to(dest.name)
    s = Session(str(original))
    try:
        s.send(f":w {alias}\r")
        check(b"File exists; use ! to overwrite" in s.output,
              "unforced export did not treat a dangling symlink as occupied")
        check(not dest.exists(), "unforced export created a symlink target")

        s.send(f":w! {alias}\r")
        check_file(dest, b"payload", "forced export did not create the link target")
        check(alias.readlink() == Path(intermediate.name) and
              intermediate.readlink() == Path(dest.name),
              "forced export replaced a dangling link instead of its target")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_save_new_file_with_max_basename(tmp):
    folder = os.path.join(tmp, "max-basename")
    os.mkdir(folder)
    name = "x" * os.pathconf(folder, "PC_NAME_MAX")
    target = os.path.join(folder, name)
    s = Session(target)
    try:
        s.send(b"ipayload\x1b:w\r")
        check_file(target, b"payload", "staged save rejected a maximum-length basename")
        check(os.listdir(folder) == [name], "successful save left a staging entry behind")
        s.send(b"A!\x1b:w\r")
        check_file(target, b"payload!", "save of a maximum-length basename kept a stale stamp")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_save_rejects_external_changes(tmp):
    path = os.path.join(tmp, "external-modification.txt")
    other = os.path.join(tmp, "external-other-buffer.txt")
    write_file(path, b"original")
    write_file(other, b"other")
    initial = os.stat(path)
    s = Session(path)
    try:
        s.send(f":set hidden\ri+\x1b:e {other}\r")
        write_file(path, b"external")
        # Same inode, size, and mtime: ctime is needed to see this change.
        os.utime(path, ns=(initial.st_atime_ns, initial.st_mtime_ns))
        s.send(b":buffer 1\r")
        s.output.clear()
        s.send(b":wq\r")
        check_file(path, b"external", "unforced write overwrote a changed file")
        check(b"File changed on disk" in s.output, "external change was not diagnosed")
        check(b"+original" in s.output, "rejected write lost the live edits")

        s.send(b":w!\r")
        check_file(path, b"+original", "forced write did not replace external edits")
        s.send(b"A!\x1b:w\r")
        check_file(path, b"+original!", "a successful save did not refresh its disk stamp")

        os.unlink(path)
        os.mkfifo(path)
        for reader in (False, True):
            fd = os.open(path, os.O_RDONLY | os.O_NONBLOCK) if reader else None
            try:
                s.output.clear()
                s.send(b":w\r")
                check(b"File changed on disk" in s.output,
                      f"FIFO replacement (reader={reader}) was not diagnosed as a conflict")
                if fd is not None:
                    check(os.read(fd, 64) == b"", "save sent the document to a replacement FIFO")
            finally:
                if fd is not None:
                    os.close(fd)
        os.unlink(path)

        s.output.clear()
        s.send(b":w\r")
        check(not os.path.exists(path), "unforced write silently recreated a removed file")
        check(b"File changed on disk" in s.output, "external deletion was not diagnosed")
        s.send(b":wq!\r")
        check_file(path, b"+original!", "forced write-and-quit did not recreate a removed file")
    finally:
        code = s.close()
    check(code == 0, f"forced write-and-quit exited with {code}")
    tests_run[0] += 1


def test_reload_active_document(tmp):
    path = os.path.join(tmp, "reload-edits.txt")
    write_file(path, b"previous disk data\n")
    s = Session(path)
    try:
        s.send(b":set hidden\riunsaved \x1b")
        for command in (":e\r", f":e {path}\r"):
            s.output.clear()
            s.send(command)
            check(b"No write since last change" in s.output,
                  "hidden allowed an unforced reload of the modified buffer")
            check(b"unsaved previous disk data" in s.output, "unforced reload lost the edit")

        os.unlink(path)
        s.output.clear()
        s.send(b":e!\r")
        check(b"Could not open file" in s.output, "missing reload was accepted over unsaved data")
        check(b"unsaved previous disk data" in s.output, "failed reload lost the edit")

        write_file(path, b"new disk data\n")
        s.output.clear()
        s.send(f":e! {path}\r")
        check(b"new disk data" in s.output and b"unsaved previous disk data" not in s.output,
              "forced :edit with the current filename did not reload the file")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_oil_open_removed_entry(tmp):
    folder = os.path.join(tmp, "oil-removed-entry")
    os.mkdir(folder)
    path = os.path.join(folder, "gone.txt")
    write_file(path, b"file data\n")
    s = Session(folder, 10, 70)
    try:
        s.send(f":tabnew {path}\rgT")
        s.send(b"/gone.txt\r")
        os.unlink(path)
        for key in (b"\x13", b"\x14", b"\r"):
            s.output.clear()
            s.send(key)
            check(b"Could not open file" in s.output,
                  f"Oil accepted removed entry for {key!r} even though it was not on disk")
        s.send(b":w\r")
        check(not os.path.exists(path), "failed Oil open made :write recreate the removed entry")
    finally:
        s.send(b":qa!\r")
        code = s.close()
    check(code == 0, f"editor exited with {code}")
    tests_run[0] += 1


def test_relative_names_survive_chdir(tmp):
    from pathlib import Path

    left = Path(tmp) / "left"
    right = Path(tmp) / "right"
    left.mkdir()
    right.mkdir()
    (left / "same.txt").write_bytes(b"left")
    (right / "same.txt").write_bytes(b"right")
    s = Session()
    try:
        s.send(f":cd {left}\r:e same.txt\r")
        s.send(b"I+\x1b")
        s.send(f":cd {right}\r:w\r")
        check_file(left / "same.txt", b"+left", ":cd retargeted the active buffer")
        check_file(right / "same.txt", b"right", ":w overwrote a different file in the new cwd")
        s.send(":saveas renamed.txt\r")
        s.send(b"I!\x1b")
        s.send(f":cd {left}\r:w\r")
        check_file(right / "renamed.txt", b"!+left", ":cd retargeted a relative :saveas name")
        check(not (left / "renamed.txt").exists(), "relative save-as path escaped its directory")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_gap_growth(tmp):
    target = os.path.join(tmp, "grown-gap.txt")
    s = Session()
    s.send(b"i")
    s.send(b"g" * 5000)
    s.send(b"\x1b:w " + target.encode() + b"\r")
    check_file(target, b"g" * 5000, "gap growth")
    finish_quit(s)
    tests_run[0] += 1


def test_crlf(tmp):
    path = os.path.join(tmp, "crlf.txt")
    write_file(path, b"one\r\ntwo\r\nembedded\rreturn\nlast\r")
    s = Session(path)
    s.send(b":w\r")
    check_file(path, b"one\ntwo\nembedded\rreturn\nlast\r",
               "normalize CRLF without removing standalone carriage returns")
    check(b"18446744073709551615" not in s.output, "cursor column underflowed")
    finish_quit(s)
    tests_run[0] += 1


def test_file_byte_scan_boundaries(tmp):
    path = os.path.join(tmp, "scan-boundaries.txt")
    widths = (15, 16, 17, 31, 32, 33)
    rows = [b"a" * 5 + b"\r" + b"b" * (width - 6) + b"@" for width in widths]
    write_file(path, b"\r\n".join(rows))
    s = Session(path, rows=12, cols=80)
    try:
        for row, width in enumerate(widths, 1):
            s.send(b"/@\r" if row == 1 else b"n")
            cursor_is(s, row, width + 1, "single-byte search at vector/tail boundary")
        s.send(b":w\r")
        check_file(path, b"\n".join(rows), "CRLF scan must preserve bare CR and the final byte")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_read_past_zero_size_hint(tmp):
    path = "/proc/self/cmdline"
    target = os.path.join(tmp, "proc-cmdline")
    s = Session(path)
    try:
        s.send(f":w {target}\r")
        expected = os.fsencode(EDITOR) + b"\0" + os.fsencode(path) + b"\0"
        check_file(target, expected, "loading a zero-size proc file lost its payload")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_read_grows_beyond_multiple_pages(tmp):
    path = "/proc/self/environ"
    target = os.path.join(tmp, "proc-environ")
    payload = bytes(range(33, 127)) * 137
    s = Session(path, env={b"PAYLOAD": payload})
    try:
        s.send(f":w {target}\r")
        check_file(target, b"PAYLOAD=" + payload + b"\0",
                   "loading a zero-size proc file lost data while growing the scratch mapping")
    finally:
        finish_quit(s)
    tests_run[0] += 1



def test_word_motions(tmp):
    path = os.path.join(tmp, "words.txt")
    write_file(path, b"one two")
    s = Session(path)
    s.send(b"w")
    cursor_is(s, 1, 5, "w")
    s.send(b"e")
    cursor_is(s, 1, 7, "e")
    s.send(b"l")
    cursor_is(s, 1, 7, "normal l must not cross the final character")
    s.send(b"b")
    cursor_is(s, 1, 5, "b")
    s.send(b"\x1b[H")
    cursor_is(s, 1, 1, "Home")
    s.send(b"\x1b[F")
    cursor_is(s, 1, 7, "End")
    finish_quit(s)
    tests_run[0] += 1


def test_unicode_words(tmp):
    path = os.path.join(tmp, "unicode-words.txt")
    write_file(path, b"\xe7\x8c\xab dog")
    s = Session(path)
    s.send(b"w")
    cursor_is(s, 1, 4, "w over Unicode word")
    s.send(b"e")
    cursor_is(s, 1, 6, "e over Unicode word")
    s.send(b"b")
    cursor_is(s, 1, 4, "b over Unicode word")
    s.send(b"0b")
    cursor_is(s, 1, 1, "b at first word")
    finish_quit(s)
    tests_run[0] += 1


def test_unicode_edit_and_width(tmp):
    path = os.path.join(tmp, "unicode.txt")
    write_file(path, b"a\xe7\x95\x8cb")
    s = Session(path)
    s.send(b"l")
    cursor_is(s, 1, 2, "cursor before wide char")
    s.send(b"l")
    cursor_is(s, 1, 4, "wide char width")
    s.send(b"hx:w\r")
    check_file(path, b"ab", "x across UTF-8")
    finish_quit(s)

    path = os.path.join(tmp, "wide-stop.txt")
    write_file(path, b"abcdefghijklmnop\xe7\x95\x8c")
    s = Session(path)
    s.send(b"$")
    cursor_is(s, 1, 17, "$ before wide char")
    finish_quit(s)

    path = os.path.join(tmp, "tab-stop.txt")
    write_file(path, b"abcdefghijklmnopqrs\tX")
    s = Session(path)
    s.send(b"$")
    cursor_is(s, 1, 25, "$ after tab")
    finish_quit(s)

    path = os.path.join(tmp, "scrolled.txt")
    write_file(path, b"abc\xe7\x95\x8cdefgh")
    s = Session(path, 6, 4)
    s.send(b"lllll")
    cursor_is(s, 1, 4, "horizontal scroll cursor")
    check(b"\xe7\x95\x8c" in s.output, "wide char clipped away")
    finish_quit(s)

    path = os.path.join(tmp, "combining.txt")
    s = Session()
    s.send(b"i" + b"e\xcc\x81\xe7\x95\x8c\xf0\x9f\x99\x82" + b"\x1b:w " + path.encode() + b"\r")
    cursor_is(s, 1, 4, "combining/emoji width")
    check_file(path, b"e\xcc\x81\xe7\x95\x8c\xf0\x9f\x99\x82", "UTF-8 insertion")
    finish_quit(s)
    tests_run[0] += 1


def test_backspace_unicode(tmp):
    path = os.path.join(tmp, "backspace.txt")
    write_file(path, b"a\xe7\x95\x8c")
    s = Session(path)
    s.send(b"A\x7f\x1b:w\r")
    check_file(path, b"a", "Backspace across UTF-8")
    finish_quit(s)
    tests_run[0] += 1


def test_search(tmp):
    path = os.path.join(tmp, "search.txt")
    write_file(path, b"alpha beta alpha")
    s = Session(path)
    s.send(b"/alpha\r")
    cursor_is(s, 1, 12, "forward search wraps")
    s.send(b"n")
    cursor_is(s, 1, 1, "n wraps")
    s.send(b"N")
    cursor_is(s, 1, 12, "N reverses")
    finish_quit(s)
    tests_run[0] += 1

    path = os.path.join(tmp, "overlap.txt")
    write_file(path, b"ababaXababa")
    s = Session(path)
    s.send(b"/aba\r")
    cursor_is(s, 1, 3, "overlapping forward match")
    s.send(b"n")
    cursor_is(s, 1, 7, "overlapping advance")
    s.send(b"?aba\r")
    cursor_is(s, 1, 3, "backward search")
    finish_quit(s)
    tests_run[0] += 1

    path = os.path.join(tmp, "gap-search.txt")
    write_file(path, b"abcdef")
    s = Session(path)
    s.send(b"2liX\x1b/bXc\r")
    cursor_is(s, 1, 2, "search across gap")
    finish_quit(s)
    tests_run[0] += 1

    path = os.path.join(tmp, "reverse.txt")
    write_file(path, b"alpha beta alpha")
    s = Session(path)
    s.send(b"$?alpha\r")
    cursor_is(s, 1, 12, "backward search misses")
    finish_quit(s)
    tests_run[0] += 1


def test_tab_and_delete(tmp):
    target = os.path.join(tmp, "tabs-saved.txt")
    s = Session()
    s.send(b"ia\tb\x1b:w " + target.encode() + b"\r")
    check_file(target, b"a       b", "tab expansion")
    s.send(b"\x1b[Dx:w\r")
    check_file(target, b"a      b", "arrow/Delete")
    finish_quit(s)

    path = os.path.join(tmp, "delete-key.txt")
    write_file(path, b"abc")
    s = Session(path)
    s.send(b"l\x1b[3~:w\r")
    check_file(path, b"ac", "Delete sequence")
    finish_quit(s)

    path = os.path.join(tmp, "delete-line.txt")
    write_file(path, b"abc\nxyz")
    s = Session(path)
    s.send(b"D:w\r")
    check_file(path, b"\nxyz", "D")
    s.send(b"u:w\r")
    check_file(path, b"abc\nxyz", "undo D")
    finish_quit(s)

    path = os.path.join(tmp, "backspace-ascii.txt")
    write_file(path, b"abc")
    s = Session(path)
    s.send(b"A\x7f\x1b:w\r")
    check_file(path, b"ab", "insert Backspace")
    finish_quit(s)
    tests_run[0] += 1


def test_open_and_merge(tmp):
    path = os.path.join(tmp, "lines.txt")
    write_file(path, b"one\ntwo")
    s = Session(path)
    s.send(b"omid\x1b:w\r")
    check_file(path, b"one\nmid\ntwo", "o")
    s.send(b"k0Otop\x1b:w\r")
    check_file(path, b"top\none\nmid\ntwo", "O")
    finish_quit(s)

    path = os.path.join(tmp, "merge.txt")
    write_file(path, b"first\nsecond")
    s = Session(path)
    s.send(b"j0i\x7f\x1b:w\r")
    check_file(path, b"firstsecond", "Backspace merge")
    cursor_is(s, 1, 5, "cursor after merge")
    finish_quit(s)

    path = os.path.join(tmp, "indexed-merge.txt")
    write_file(path, b"aa\nbb\ncc\ndd")
    s = Session(path)
    s.send(b"jjddG")
    cursor_is(s, 3, 1, "line index after deletion")
    s.send(b":w\r")
    check_file(path, b"aa\nbb\ndd", "dd")
    finish_quit(s)
    tests_run[0] += 1


def test_open_row_undo_restores_origin(tmp):
    cases = (
        ("above", b"base\nnext", b"lO", b"new\nbase\nnext"),
        ("below", b"base\nnext", b"lo", b"base\nnew\nnext"),
        ("after-fold", b"head\nbody\ntail", b"2zflo", b"head\nbody\nnew\ntail"),
        ("after-final-fold", b"head\nbody", b"2zflo", b"head\nbody\nnew"),
    )
    for name, original, keys, edited in cases:
        path = os.path.join(tmp, f"open-row-{name}.txt")
        write_file(path, original)
        s = Session(path, 10, 40)
        try:
            s.send(keys + b"new\x1b:w\r")
            check_file(path, edited, f"{name}: inserting a row")
            s.send(b"u")
            cursor_is(s, 1, 2, f"{name}: undo returned to the original cursor")
            s.send(b":w\r")
            check_file(path, original, f"{name}: undo removed the whole insert group")
            s.send(b"\x12:w\r")
            check_file(path, edited, f"{name}: redo restored the whole insert group")
        finally:
            finish_quit(s)
    tests_run[0] += 1


def test_quit_and_ctrl_c(tmp):
    path = os.path.join(tmp, "dirty.txt")
    write_file(path, b"safe")
    s = Session(path)
    s.send(b"i!\x1b:q\r")
    check(s.alive(), "dirty :q exited")
    s.send(b":q!\r")
    time.sleep(0.05)
    check(s.close() == 0, ":q! failed")
    check_file(path, b"safe", ":q! modified file")
    tests_run[0] += 1

    s = Session()
    s.send(b"\x03")
    time.sleep(0.05)
    check(s.close() == 0, "Ctrl-C exit status")
    check(b"\x1b[0m" in bytes(s.output), "exit did not reset attributes")
    tests_run[0] += 1

    other = os.path.join(tmp, "clean.txt")
    write_file(other, b"other")
    s = Session(path)
    try:
        s.send(b"i!\x03")
        check(b"NORMAL" in s.output.rsplit(b"\x1b[H", 1)[-1],
              "Ctrl-C in Insert exited instead of returning to Normal")
        s.send(b"d\x03")
        check(s.alive(), "Ctrl-C with a pending operator exited")
        s.send(f":set hidden\r:e {other}\r")
        s.output.clear()
        s.send(b"\x03")
        check(b"No write since last change" in s.output,
              "Ctrl-C in a clean buffer ignored unsaved edits in another buffer")
        s.send(b":wa\r")
        check_file(path, b"!safe", "Ctrl-C did not preserve the Insert edit")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_save_as_backspace_and_cancel(tmp):
    source = os.path.join(tmp, "command-source")
    target = os.path.join(tmp, "command-target")
    write_file(source, b"save me")
    s = Session(source)
    s.send(b":w " + target.encode() + b"wrong" + b"\x7f" * 5 + b"\r")
    check_file(target, b"save me", "save-as backspaces")
    s.send(b":q\x1b")
    finish_quit(s)
    tests_run[0] += 1


def test_replace_join_and_goto(tmp):
    path = os.path.join(tmp, "replace.txt")
    write_file(path, b"abc")
    s = Session(path)
    s.send(b"rX:w\r")
    check_file(path, b"Xbc", "r{char}")
    s.send(b"J:w\r")
    check_file(path, b"Xbc", "J at last line is a no-op")
    finish_quit(s)

    path = os.path.join(tmp, "join.txt")
    write_file(path, b"one\ntwo")
    s = Session(path)
    s.send(b"J:w\r")
    check_file(path, b"one two", "J joins with a space")
    finish_quit(s)

    path = os.path.join(tmp, "goto.txt")
    write_file(path, b"one\n  two\nthree")
    s = Session(path)
    s.send(b"G")
    cursor_is(s, 3, 1, "G goes to the last line")
    s.send(b"gg")
    cursor_is(s, 1, 1, "gg goes to the first line")
    s.send(b"j")
    cursor_is(s, 2, 1, "j keeps display column")
    s.send(b"^")
    cursor_is(s, 2, 3, "^ goes to the first nonblank")
    finish_quit(s)
    tests_run[0] += 1


def test_insert_page_and_edit_command(tmp):
    path = os.path.join(tmp, "insert-page.txt")
    write_file(path, b"0\n1\n2\n3\n4\n5\n6\n7\n8\n9")
    s = Session(path, 6, 20)
    s.send(b"i\x1b[6~X\x1b:w\r")
    check_file(path, b"0\n1\n2\n3\nX4\n5\n6\n7\n8\n9", "Page Down in insert mode")
    finish_quit(s)

    path = os.path.join(tmp, "edit-target.txt")
    source = os.path.join(tmp, "edit-source.txt")
    write_file(source, b"source")
    write_file(path, b"target")
    s = Session(source)
    s.send(b"i!\x1b:e " + path.encode() + b"\r")
    check(s.alive(), ":e while dirty exited")
    check(b"No write since last change" in bytes(s.output), "missing dirty :e diagnostic")
    s.send(b":w\r")
    s.send(b":edit " + path.encode() + b"\r")
    s.send(b"u")
    check(b"Nothing to undo" in bytes(s.output), "undo survived :e")
    s.send(b"ggx:w\r")
    check_file(source, b"!source", "source buffer changed")
    check_file(path, b"arget", ":e did not load the target")
    finish_quit(s)

    path = os.path.join(tmp, "missing-reload.txt")
    write_file(path, b"starting text")
    s = Session(path)
    s.send(b"$")
    os.unlink(path)
    s.send(b":e\r")
    cursor_is(s, 1, 1, "reloading a removed file resets the cursor")
    s.send(b"iX\x1b:w\r")
    check_file(path, b"X", "save after reloading a removed file")
    finish_quit(s)

    s = Session()
    s.send(b":e\r")
    check(b"No file name" in bytes(s.output), "unnamed reload opened a nameless file")
    s.output.clear()
    s.send(b":w\r")
    check(b"No file name" in bytes(s.output), "missing :w no-name diagnostic")
    s.send(b"q\x1b")
    time.sleep(0.05)
    check(s.alive(), "q in normal mode must not quit (it starts macro recording)")
    s.send(b":q\r")
    check(s.close() == 0, ":q did not exit a clean buffer")
    tests_run[0] += 1


def test_redo_and_append(tmp):
    path = os.path.join(tmp, "redo.txt")
    write_file(path, b"abc")
    s = Session(path)
    s.send(b"iXY\x1bu\x12:w\r")
    check_file(path, b"XYabc", "undo then Ctrl-R redo")
    finish_quit(s)

    path = os.path.join(tmp, "append-a.txt")
    write_file(path, b"abc")
    s = Session(path)
    s.send(b"aX\x1b:w\r")
    check_file(path, b"aXbc", "a appends after the cursor")
    finish_quit(s)

    path = os.path.join(tmp, "append-I.txt")
    write_file(path, b"  abc")
    s = Session(path)
    s.send(b"IX\x1b:w\r")
    check_file(path, b"  Xabc", "I inserts at first nonblank")
    finish_quit(s)
    tests_run[0] += 1


def test_directory_diagnostic(tmp):
    directory = os.path.join(tmp, "a-directory")
    os.mkdir(directory)
    write_file(os.path.join(directory, "entry.txt"), b"oil entry")
    s = Session(directory)
    check(b"entry.txt" in bytes(s.output), "directory open did not enter the Oil listing")
    check(b"OIL" in bytes(s.output), "Oil listing has no mode indicator")
    s.send(b":q!\r")
    time.sleep(0.05)
    check(s.close() == 0, "could not quit after opening a directory")
    tests_run[0] += 1


def test_oil_browser(tmp):
    directory = os.path.join(tmp, "oil-browser")
    os.mkdir(directory)
    write_file(os.path.join(directory, "alpha.txt"), b"oil file")
    os.mkdir(os.path.join(directory, "folder"))
    write_file(os.path.join(directory, "folder", "child.txt"), b"child entry")
    s = Session(directory, 12, 60)
    check(b"alpha.txt" in s.output, "Oil listing omitted a file")
    check(b"folder/" in s.output, "Oil listing omitted a directory marker")
    s.send(b"jj\r")
    check(b"oil file" in s.output, "Oil did not open the selected file")
    s.send(b"-")
    check(b"alpha.txt" in s.output, "Oil minus did not return to the listing")
    s.send(b"j\x10")
    check(b"oil file" in s.output, "Oil preview omitted the selected file")
    s.send(b"\x1b")
    finish_quit(s)
    tests_run[0] += 1


def test_oil_split_and_tabs(tmp):
    directory = os.path.join(tmp, "oil-split")
    os.mkdir(directory)
    path = os.path.join(directory, "alpha.txt")
    write_file(path, b"split base")
    s = Session(directory, 12, 60)
    s.send(b"j\x13")
    check(b"split base" in s.output, "Oil Ctrl-S did not show the file beside the listing")
    check(b"|" in s.output, "Oil Ctrl-S rendered no pane divider")
    s.send(b"A!\x1b:w\r")
    check_file(path, b"split base!", "Oil split edit did not save")
    s.send(b":q\r")
    check(b"OIL" in s.output, "Oil split :q did not return to the listing")
    s.send(b"j\x14")
    check(b"split base!" in s.output, "Oil Ctrl-T did not open a file tab")
    s.send(b"gT")
    check(b"alpha.txt" in s.output, "Oil gT did not return to the directory tab")
    s.send(b"gt")
    check(b"split base!" in s.output, "Oil gt did not return to the file tab")
    s.send(b":q\r")
    check(b"OIL" in s.output, "Oil tab :q did not return to the directory tab")
    finish_quit(s)
    tests_run[0] += 1


def test_oil_quickfix_and_float(tmp):
    directory = os.path.join(tmp, "oil-qf")
    os.mkdir(directory)
    write_file(os.path.join(directory, "first.txt"), b"first entry")
    write_file(os.path.join(directory, "second.txt"), b"second entry")
    def wait_for_frame(session, text, message):
        deadline = time.monotonic() + 3
        while text not in session.output and time.monotonic() < deadline:
            session.drain(0.05)
        check(text in session.output, message)

    s = Session(directory, 12, 60)
    try:
        wait_for_frame(s, b"Oil: Enter select", "Oil did not finish starting")
        s.send(b"gQ")
        wait_for_frame(s, b"Quickfix list updated", "Oil gQ did not fill the quickfix list")
        s.send(b":cfirst\r")
        wait_for_frame(s, b"first entry", "quickfix :cfirst did not open the first entry")
        s.send(b":clast\r")
        wait_for_frame(s, b"second entry", "quickfix :clast did not open the last entry")
    finally:
        finish_quit(s)

    base = os.path.join(tmp, "float-base.txt")
    write_file(base, b"behind overlay")
    f = Session(base, 12, 60)
    try:
        wait_for_frame(f, b"behind overlay", "original buffer did not finish starting")
        f.output.clear()
        f.send(f":Oil --float {directory}\r")
        wait_for_frame(f, b"first.txt", "floating Oil did not render the listing")
        check(b"behind overlay" in f.output, "floating Oil did not keep the original buffer")
        f.send(b":Oil --toggle-float\r")
        f.send(b":Oil --toggle-float\r")
        f.output.clear()
        f.send(b"\x03")
        wait_for_frame(f, b"behind overlay", "closing floating Oil did not restore the buffer")
    finally:
        finish_quit(f)
    tests_run[0] += 1


def test_large_document(tmp):
    path = os.path.join(tmp, "large.txt")
    n = 2 * 1024 * 1024 + 257
    write_file(path, b"z" * n)
    s = Session(path)
    s.send(b"iQ\x1bu:w\r")
    check_file(path, b"z" * n, "large file load/undo/save")
    finish_quit(s)

    path = os.path.join(tmp, "many-lines.txt")
    lines = 65540
    data = b"x\n" * lines + b"tail"
    write_file(path, data)
    s = Session(path)
    check(b"1/65541" in bytes(s.output), "line index capacity")
    finish_quit(s)
    tests_run[0] += 1


def test_piece_tree_random_edits(tmp):
    """Seeded insert/delete stream compared against a bytearray model."""
    import random
    rng = random.Random(0xC0FFEE)
    path = os.path.join(tmp, "piece-tree.txt")
    write_file(path, b"")
    s = Session(path)
    model = bytearray()
    for step in range(120):
        if len(model) == 0 or len(model) >= 40 or rng.random() < 0.55:
            if len(model) >= 40:
                at = rng.randrange(len(model))
                s.send(b"0" + b"l" * at + b"x")
                del model[at]
                continue
            at = len(model)
            text = bytes(rng.choice(b"abcdefghij") for _ in range(rng.randint(1, 5)))
            s.send(b"A" + text + b"\x1b")
            model[at:at] = text
        else:
            at = rng.randrange(len(model))
            s.send(b"0" + b"l" * at + b"x")
            del model[at]
        time.sleep(0.02)
    # Cursor/line assertions on a piece boundary crossing.
    s.send(b"0:w\r")
    deadline = time.time() + 10
    while time.time() < deadline and b"written" not in bytes(s.output):
        s.drain(0.1)
    check_file(path, bytes(model), "piece tree random edit stream")
    cursor_is(s, 1, 1, "piece tree cursor after edits")
    finish_quit(s)
    tests_run[0] += 1


def test_document_tail_edit(tmp):
    path = os.path.join(tmp, "tail-edit.txt")
    write_file(path, "first\n界🙂")
    s = Session(path, 10, 40)
    # Trim the loaded backing, then append, truncate and rewrite the
    # edited backing, including a newline that is reused at a new offset.
    s.send("GA\x7f\x7f\x7fadded🙂\x7f\r\x7freplacement\rend\x1b:w\r")
    edited = b"firstaddedreplacement\nend"
    check_file(path, edited, "truncate and reuse the document tail")
    s.send(b"G0")
    cursor_is(s, 2, 1, "last line after replacing a truncated newline")
    s.send(b"u:w\r")
    check_file(path, "first\n界🙂".encode(), "undo tail edits")
    s.send(b"\x12:w\r")
    check_file(path, edited, "redo tail edits")
    finish_quit(s)
    tests_run[0] += 1


def main():
    global EDITOR
    if len(sys.argv) > 1:
        EDITOR = sys.argv[1]
    tmp = tempfile.mkdtemp(prefix="vimlite-mlir-tests-")
    tests = [
        test_page_motions,
        test_save_as_and_undo,
        test_explicit_write_and_saveas,
        test_forced_write_refuses_retarget_to_open_buffer,
        test_write_protects_inode_loaded_before_retarget,
        test_open_missing_file_aliases,
        test_open_file_aliases,
        test_special_file_open_keeps_buffer,
        test_write_requires_observed_destination,
        test_write_quit_rejects_explicit_path,
        test_write_file_limit_preserves_original,
        test_resize_seals_preserve_original,
        test_save_through_dangling_symlink,
        test_save_new_file_with_max_basename,
        test_save_rejects_external_changes,
        test_reload_active_document,
        test_oil_open_removed_entry,
        test_relative_names_survive_chdir,
        test_gap_growth,
        test_crlf,
        test_file_byte_scan_boundaries,
        test_read_past_zero_size_hint,
        test_read_grows_beyond_multiple_pages,
        test_word_motions,
        test_unicode_words,
        test_unicode_edit_and_width,
        test_backspace_unicode,
        test_search,
        test_tab_and_delete,
        test_open_and_merge,
        test_open_row_undo_restores_origin,
        test_quit_and_ctrl_c,
        test_save_as_backspace_and_cancel,
        test_replace_join_and_goto,
        test_insert_page_and_edit_command,
        test_redo_and_append,
        test_directory_diagnostic,
        test_oil_browser,
        test_oil_split_and_tabs,
        test_oil_quickfix_and_float,
        test_large_document,
        test_piece_tree_random_edits,
        test_document_tail_edit,
    ]
    for test in tests:
        try:
            test(tmp)
            print(f"ok   {test.__name__}")
        except AssertionError as exc:
            failures.append((test.__name__, str(exc)))
            print(f"FAIL {test.__name__}: {exc}")
    print(f"\n{tests_run[0]} session tests run, {len(failures)} failed")
    for name, message in failures:
        print(f"  {name}: {message}")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
