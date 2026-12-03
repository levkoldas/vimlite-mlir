#!/usr/bin/env python3
"""Oil browser regression tests kept in this repository.

These cover local Oil behavior and exercise remote listing and staged operations
against hermetic command-line fixtures.
"""

import json
import os
import resource
import shutil
import signal
import stat
import subprocess
import sys
import tempfile
import time
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, os.path.dirname(__file__))
import run_tests as rt

Session = rt.Session
check = rt.check
check_file = rt.check_file
write_file = rt.write_file
finish_quit = rt.finish_quit
cursor_is = rt.cursor_is

failures = []
tests_run = [0]


def output_after(session, start, *markers):
    deadline = time.monotonic() + 4
    while markers and not all(session.output.find(marker, start) >= 0 for marker in markers):
        if time.monotonic() >= deadline:
            break
        session.drain(0.05)
    return bytes(session.output[start:])


def test_listing_sort_and_selection(tmp):
    directory = os.path.join(tmp, "oil-listing")
    os.mkdir(directory)
    os.mkdir(os.path.join(directory, "folder"))
    write_file(os.path.join(directory, "folder", "child.txt"), b"child")
    for name in ("b.txt", "a.txt", ".hidden", "file2.txt", "file10.txt"):
        write_file(os.path.join(directory, name), name.encode())

    s = Session(directory, 16, 72)
    listing = output_after(s, 0)
    check(b"../" in listing, "Oil omitted the parent row")
    check(b"folder/" in listing, "Oil omitted a directory marker")
    check(listing.index(b"folder/") < listing.index(b"a.txt"),
          "Oil did not put directories first")
    check(b".hidden" not in listing, "Oil showed a dotfile before g.")

    s.send(b"g.")
    listing = bytes(s.output)
    check(b".hidden" in listing, "Oil g. did not show dotfiles")

    s.send(b"gI")  # case-insensitive name order
    s.send(b"gN")  # natural numeric name order
    listing = bytes(s.output)
    check(listing.rfind(b"file2.txt") < listing.rfind(b"file10.txt"),
          "Oil gN did not use natural numeric order")

    s.send(b"ggj")
    s.send(b"\r")
    time.sleep(0.15)
    check(b"child" in bytes(s.output) or b"Permissions denied" in bytes(s.output),
          "Oil Enter did not open the selected directory")
    s.send(b"-")
    time.sleep(0.15)
    check(b"folder/" in bytes(s.output), "Oil - did not return to the parent")

    s.send(b"j")
    s.send(b"\r")
    time.sleep(0.1)
    s.send(b"-")
    time.sleep(0.1)
    check(b"a.txt" in bytes(s.output), "Oil parent selection was not preserved")
    finish_quit(s)
    tests_run[0] += 1


def test_help_overlay(tmp):
    directory = os.path.join(tmp, "oil-help")
    os.mkdir(directory)
    write_file(os.path.join(directory, "entry.txt"), b"x")
    s = Session(directory, 14, 70)
    s.send(b"g?")
    first_page = bytes(s.output)
    check(b"Oil: Enter open" in first_page or b"Oil: Enter" in first_page,
          "Oil help did not show the mapping panel")
    start = len(s.output)
    for _ in range(20):
        s.send(b"j")
    time.sleep(0.15)
    page = output_after(s, start)
    check(b"Help scrolls with" in page, "Oil help did not scroll to the end")
    check(b"Ctrl-L refresh" in page, "Oil help omitted Ctrl-L")
    check(b"Esc or q close" in page, "Oil help omitted its footer")
    s.send(b"q")
    time.sleep(0.1)
    finish_quit(s)
    tests_run[0] += 1


def test_columns_and_chmod(tmp):
    directory = os.path.join(tmp, "oil-columns")
    os.mkdir(directory)
    path = os.path.join(directory, "mode.txt")
    write_file(path, b"mode")
    os.chmod(path, 0o644)
    s = Session(directory, 14, 72)
    s.send(b"gC")
    s.send(b"m\x1b")
    check(b"mode.txt" in bytes(s.output), "Oil gC lost the listing")
    s.send(b"j")  # parent row, then mode.txt
    s.send(b"gR")
    check(b"Permissions octal" in bytes(s.output), "Oil gR did not prompt for permissions")
    s.send(b"0600\r")
    check(b"Permissions change staged" in bytes(s.output),
          "Oil gR did not stage the mode")
    s.send(b":w\r")
    check(b"Apply directory changes?" in bytes(s.output),
          "Oil gR :w did not request confirmation")
    s.send(b"y")
    time.sleep(0.2)
    check(stat.S_IMODE(os.stat(path).st_mode) == 0o600,
          "Oil gR did not apply the staged permissions")
    finish_quit(s)
    tests_run[0] += 1


def test_metadata_columns_track_listing_origins(tmp):
    directory = Path(tmp, "oil-metadata-origins")
    directory.mkdir()
    empty = directory / "a-empty.txt"
    empty.touch()
    empty.chmod(0o640)
    original = directory / "z-mode.txt"
    original.write_bytes(b"content")
    original.chmod(0o641)

    s = Session(str(directory), 14, 72)
    try:
        s.send(b"gCzp\x1b")
        check(b"0 rw-r----- a-empty.txt" in s.output,
              "Oil did not display the zero-byte file's known size")
        check(b"7 rw-r----x z-mode.txt" in s.output,
              "Oil misreported the file's other-execute permission")

        s.output.clear()
        s.send(b"G0Direnamed.txt\x1boz-mode.txt\x1b")
        frame = s.output.rsplit(b"\x1b[H", 1)[-1]
        check(b"7 rw-r----x renamed.txt" in frame, "Oil lost metadata on the renamed row")
        check(b"           --------- z-mode.txt" in frame,
              "Oil assigned the listed file's metadata to a draft at the same path")

        original.chmod(0o600)
        original.write_bytes(b"new")
        s.output.clear()
        s.send(b":e!\r")
        check(b"3 rw------- z-mode.txt" in s.output, "Oil kept stale metadata on refresh")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_columns_preserve_draft_and_cached_listing(tmp):
    directory = Path(tmp, "oil-columns-draft")
    directory.mkdir()
    original = directory / "original.txt"
    original.write_bytes(b"rename me")
    original.chmod(0o640)

    s = Session(str(directory), 14, 72)
    try:
        outside = directory / "added-externally.txt"
        outside.touch()
        s.output.clear()
        s.send(b"gCp\x1b")
        check(b"rw-r----- original.txt" in s.output, "Oil did not show the permissions column")
        check(b"added-externally.txt" not in s.output,
              "Oil rescanned the listing when only its columns changed")

        s.send(b"G0Direnamed.txt\x1b")
        s.output.clear()
        s.send(b"gCz\x1b")
        frame = s.output.rsplit(b"\x1b[H", 1)[-1]
        check(b"9 rw-r----- renamed.txt" in frame, "Changing columns lost a staged rename")
        check(b"Discard staged Oil changes" not in frame,
              "Closing the column prompt asked to discard a staged rename")
        s.send(b":w\ry")
        check_file(directory / "renamed.txt", b"rename me", "Saved rename after changing columns")
        check(b"added-externally.txt" in s.output,
              "Oil did not refresh the listing after saving the rename")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_sort_changes_commit_only_on_successful_reload(tmp):
    directory = Path(tmp, "oil-sort-confirm")
    directory.mkdir()
    (directory / "a-long.txt").write_bytes(b"longer")
    (directory / "z-short.txt").write_bytes(b"x")

    s = Session(str(directory), 14, 72)
    try:
        s.send(b"Gooil-draft\x1bgsr")
        check(b"Discard staged Oil changes" in s.output,
              "Oil did not confirm sorting an edited listing")
        s.send(b"n")
        check(b"oil-draft" in s.output.rsplit(b"\x1b[H", 1)[-1],
              "Declining the sort discarded the draft")
        s.output.clear()
        s.send(b":e!\r")
        frame = s.output.rsplit(b"\x1b[H", 1)[-1]
        check(0 <= frame.find(b"a-long.txt") < frame.find(b"z-short.txt"),
              "Declining the sort changed how a subsequent refresh ordered entries")

        moved = directory.with_name("oil-sort-moved")
        directory.rename(moved)
        try:
            s.output.clear()
            s.send(b"gsr")
            check(b"Could not open file" in s.output, "Oil did not report the failed sort reload")
        finally:
            moved.rename(directory)
        s.output.clear()
        s.send(b":e!\r")
        frame = s.output.rsplit(b"\x1b[H", 1)[-1]
        check(0 <= frame.find(b"a-long.txt") < frame.find(b"z-short.txt"),
              "A failed sort reload changed how a subsequent refresh ordered entries")

        s.output.clear()
        s.send(b"Gooil-draft\x1bgS")
        check(b"Discard staged Oil changes" in s.output,
              "The size-sort shortcut bypassed draft confirmation")
        s.output.clear()
        s.send(b"y")
        frame = s.output.rsplit(b"\x1b[H", 1)[-1]
        check(0 <= frame.find(b"z-short.txt") < frame.find(b"a-long.txt"),
              "Confirming size sort did not install the requested ordering")
        check(b"oil-draft" not in frame, "Confirming the sort retained the discarded draft")

        (directory / "a-long.txt").write_bytes(b"")
        s.output.clear()
        s.send(b"\x0c")
        frame = s.output.rsplit(b"\x1b[H", 1)[-1]
        check(0 <= frame.find(b"a-long.txt") < frame.find(b"z-short.txt"),
              "Refreshing the listing did not sort by the updated sizes")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_failed_entry_stat_preserves_listing(_tmp):
    # A readable directory without search permission can still yield dirents,
    # but stat of those entries must fail, not silently remove their rows.
    with tempfile.TemporaryDirectory(prefix="oil-no-search-", dir="/tmp") as tmp:
        fixture = Path(tmp)
        fixture.chmod(0o755)
        directory = fixture / "listing"
        directory.mkdir()
        (directory / "kept-entry").touch()
        (directory / ".kept-hidden").touch()
        if os.geteuid() == 0:
            editor = fixture / "editor"
            shutil.copy2(rt.EDITOR, editor)
            editor.chmod(0o755)
            execv = os.execv

            def exec_unprivileged(path, argv):
                os.chdir(fixture)
                os.setgroups([])
                os.setgid(65534)
                os.setuid(65534)
                execv(path, argv)

            with patch.object(rt, "EDITOR", str(editor)), patch.object(os, "execv", exec_unprivileged):
                s = Session(str(directory), 14, 72)
        else:
            s = Session(str(directory), 14, 72)
        try:
            check(b"kept-entry" in s.output, "Oil did not load the initial listing")
            directory.chmod(0o444)
            s.output.clear()
            s.send(b"g.")
            frame = s.output.rsplit(b"\x1b[H", 1)[-1]
            check(b"Could not open file" in frame and b"kept-entry" in frame,
                  "Oil replaced the live listing after failing to stat a directory entry")
            directory.chmod(0o755)
            s.output.clear()
            s.send(b"\x0c")
            frame = s.output.rsplit(b"\x1b[H", 1)[-1]
            check(b"kept-entry" in frame and b".kept-hidden" not in frame,
                  "A failed Oil reload changed the hidden-entry preference")
        finally:
            directory.chmod(0o755)
            finish_quit(s)
    tests_run[0] += 1


def test_local_and_ssh_listing_order(tmp):
    directory = Path(tmp, "oil-sorted-parity")
    directory.mkdir()
    (directory / "a-dir").mkdir()
    (directory / "z-dir").mkdir()
    escaped = br"file\nwith\ttab\\slash\r.bin"
    unusual = directory / "file\nwith\ttab\\slash\r.bin"
    unusual.write_bytes(b"x" * 40)
    target = directory / "target-file.bin"
    target.write_bytes(b"x" * 100)
    link = directory / "z-link.bin"
    link.symlink_to(target.name)
    sec = 1_700_000_000_000_000_000
    for entry, fraction in ((target, 100_000_000), (unusual, 500_000_000), (link, 900_000_000)):
        os.utime(entry, ns=(sec + fraction, sec + fraction), follow_symlinks=False)
    (directory / "..visible-when-toggled").touch()

    transport = Path(tmp, "oil-sorted-transport")
    transport.mkdir()
    ssh = transport / "ssh"
    write_file(ssh, f"#!{sys.executable}\n"
                    "import os, sys\n"
                    "os.execl('/bin/sh', 'sh', '-c', sys.argv[-1])\n")
    ssh.chmod(0o700)
    sftp = transport / "sftp"
    write_file(sftp, "#!/bin/sh\nexit 1\n")
    sftp.chmod(0o700)
    env = {"PATH": str(transport) + os.pathsep + os.environ["PATH"]}

    for path in (str(directory), f"oil-ssh://fixture.invalid{directory}/"):
        with patch.dict(os.environ, env):
            s = Session(path, 16, 104)

        def check_order(names):
            frame = s.output.rsplit(b"\x1b[H", 1)[-1]
            positions = [frame.find(name) for name in names]
            check(all(a < b for a, b in zip([-1] + positions, positions)),
                  f"Oil displayed the wrong listing order for {path}: {names!r}")
            return frame

        try:
            frame = check_order([b"../", b"a-dir/", b"z-dir/", escaped, b"target-file.bin", b"z-link.bin"])
            hidden = b"..visible-when-toggled"
            check(hidden not in frame, f"Oil listed a hidden filename before g. for {path}")
            s.send(b"gS")
            check_order([b"../", b"z-link.bin", escaped, b"target-file.bin"])
            s.send(b"gsngM")
            check_order([b"../", b"target-file.bin", escaped, b"z-link.bin"])
            s.send(b"gsngsr")
            check_order([b"../", b"z-dir/", b"a-dir/", b"z-link.bin", b"target-file.bin", escaped])
            s.send(b"g.")
            check_order([b"../", escaped, hidden])
            if path.startswith("oil-ssh://"):
                moved = directory.with_name("oil-sorted-unavailable")
                directory.rename(moved)
                try:
                    s.output.clear()
                    s.send(b"\x0c")
                    frame = check_order([b"../", escaped, hidden])
                    check(b"Could not open file" in frame,
                          "Oil did not report a failed SSH listing refresh")
                finally:
                    moved.rename(directory)
        finally:
            finish_quit(s)
    tests_run[0] += 1


def transport_fixture(tmp, name, **commands):
    directory = Path(tmp, name)
    directory.mkdir()
    for executable, script in commands.items():
        command = directory / executable
        write_file(command, f"#!{sys.executable}\n" + script)
        command.chmod(0o700)
    env = dict(os.environ, PATH=str(directory) + os.pathsep + os.environ["PATH"],
               OIL_SSH_OPTIONS="")
    return directory, env


SSH_SHELL = "import os, sys\nos.execl('/bin/sh', 'sh', '-c', sys.argv[-1])\n"
SSH_URL = "oil-ssh://fixture.invalid"


def apply_oil_changes(s, keys, *, succeeds=True):
    start = len(s.output)
    s.send(keys + b":w\r")
    prompt = b"Apply directory changes?"
    check(prompt in output_after(s, start, prompt), "Oil did not stage directory changes")
    start = len(s.output)
    s.send(b"y")
    message = (b"Directory changes applied" if succeeds
               else b"Could not apply all directory changes")
    check(message in output_after(s, start, message), f"Oil did not report {message!r}")


def test_ssh_listing_rejects_malformed_responses(tmp):
    directory, env = transport_fixture(tmp, "ssh-responses", ssh=r'''
import sys
from pathlib import Path
root = Path(__file__).parent
sys.stdout.buffer.write((root / "find-output").read_bytes())
sys.exit((root / "sftp-only").exists())
''', sftp=r'''
import os, signal, sys
from pathlib import Path
root = Path(__file__).parent
sys.stdin.buffer.read()
sys.stdout.buffer.write((root / "sftp-output").read_bytes())
sys.stdout.buffer.flush()
if (root / "sftp-signal").exists():
    os.kill(os.getpid(), signal.SIGTERM)
''')
    exact = directory / "find-output"
    fallback = directory / "sftp-output"
    exact.write_bytes(b"f\t7\t-1.8000000000\tleading\nname\t.bin\0")
    fallback_row = b"lrwxrwxrwx ? 1000 1000 12 Jan 01 1970 \t arrow -> name\n"
    fallback.write_bytes(fallback_row)
    s = Session(SSH_URL + "/directory/", 12, 90, env=env)
    try:
        visible = br"leading\nname\t.bin"
        check(visible in output_after(s, 0, visible), "SSH changed an exact filename")
        bad_rows = (b"f\t\t0\tmissing-size\0", b"f\t-1\t0\tnegative-size\0",
                    b"f\t18446744073709551616\t0\toverflow\0", b"f\t1\t 0\tbad-time\0",
                    b"x\t1\t0\tunknown-type\0", b"f\t1\t0\t\0", b"f\t1\t0\t..\0",
                    b"f\t1\t0\tparent/child\0", b"f\t1\t0\tunterminated")
        for row in bad_rows:
            exact.write_bytes(b"f\t1\t0\tvalid-but-partial\0" + row)
            start = len(s.output)
            s.send(b"\x0c")
            out = output_after(s, start, b"Could not open file")
            check(b"Could not open file" in out and visible in out
                  and b"valid-but-partial" not in out and b"arrow -> name" not in out,
                  f"SSH published a partial or downgraded listing for {row!r}")
        (directory / "sftp-only").touch()
        start = len(s.output)
        s.send(b"\x0c")
        shown = br"\t arrow -> name"
        check(shown in output_after(s, start, shown), "SFTP fallback changed a literal symlink name")
        for row in (b"-rw-r--r-- ? 1000 1000 bad Jan 01 1970 bad-size\n",
                    b"-rw-r--r-- ? 1000 1000 10 Jan 01 1970junk bad-year\n",
                    b"-rw-r--r-- ? 1000 1000 10 Feb 30 1970 bad-day\n",
                    b"-rw-r--r-- ? 1000 1000 10 Jan 01 1970 bad/name\n",
                    b"-rw-r--r-- ? 1000 1000 10 Jan 01 1970 ambiguous\\001name\n",
                    b"-rw-r--r-- ? 1000 1000 10 Jan 01 1970 incomplete", b"\0unread-suffix\n"):
            fallback.write_bytes(b"-rw-r--r-- ? 1000 1000 10 Jan 01 1970 valid-but-partial\n" + row)
            start = len(s.output)
            s.send(b"\x0c")
            out = output_after(s, start, b"Could not open file")
            check(b"Could not open file" in out and shown in out and b"valid-but-partial" not in out,
                  f"Oil published a malformed SFTP response {row!r}")
        (directory / "sftp-signal").touch()
        fallback.write_bytes(b"-rw-r--r-- ? 1000 1000 10 Jan 01 1970 valid-but-partial\n")
        start = len(s.output)
        s.send(b"\x0c")
        out = output_after(s, start, b"Could not open file")
        check(b"Could not open file" in out and b"valid-but-partial" not in out,
              "Oil accepted data from a signaled SFTP process")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_ssh_directory_and_symlink_semantics(tmp):
    root, env = transport_fixture(tmp, "ssh-filesystem", ssh=r'''
import os, sys
from pathlib import Path
command = sys.argv[-1]
if "readlink -n" in command and Path(__file__).with_name("bad-link").exists():
    sys.stdout.buffer.write(b"not-a-valid\0link")
    sys.exit(0)
os.execl("/bin/sh", "sh", "-c", command)
''', sftp="raise SystemExit(1)\n")
    remote = root / "remote"
    remote.mkdir()
    source = remote / "source"
    source.mkdir()
    target = "missing name\n\n"
    (source / "link").symlink_to(target)
    alias = root / "alias"
    alias.symlink_to(source, target_is_directory=True)
    s = Session(SSH_URL + str(alias), 12, 90, env=env)
    try:
        check(b"link" in output_after(s, 0, b"link"), "SSH did not list a symlink to a directory")
    finally:
        finish_quit(s)
    for corrupt in (False, True):
        local = root / ("bad-destination" if corrupt else "destination")
        local.mkdir()
        if corrupt:
            (root / "bad-link").touch()
        s = Session(SSH_URL + str(remote) + "/", 12, 90, env=env)
        try:
            s.send(f"/source/\ry:Oil {local}\r")
            apply_oil_changes(s, b"p", succeeds=not corrupt)
            if corrupt:
                check(not list(local.iterdir()), "Oil published a partially downloaded SSH directory")
            else:
                link = local / "source" / "link"
                check(link.is_symlink() and os.readlink(link) == target,
                      "Oil changed bytes in a dangling symlink target")
        finally:
            finish_quit(s)
    tests_run[0] += 1


def test_sftp_uses_literal_paths(tmp):
    root, env = transport_fixture(tmp, "sftp-literal", ssh=SSH_SHELL, sftp=r'''
import glob, re, shlex, sys
from pathlib import Path
line = re.sub(r"\\([\\*?\[])", lambda m: chr(0xe000 + ord(m[1])), sys.stdin.read())
verb, mode, pattern = shlex.split(line)
assert verb == "chmod"
pattern = "".join(glob.escape(chr(ord(c) - 0xe000)) if 0xe000 <= ord(c) < 0xe080 else c
                  for c in pattern)
target, = glob.glob(pattern)
Path(target).chmod(int(mode, 8))
''')
    source = root / "source"
    source.mkdir()
    unusual = source / "file [x]*?{a,b}.bin"
    unusual.write_text("literal file contents")
    decoy = source / "file xmatch{a,b}.bin"
    decoy.write_text("glob match")
    decoy.chmod(0o644)
    newline = source / "newline\n[*]"
    newline.write_text("newline path")
    newline.chmod(0o644)
    s = Session(SSH_URL + str(source) + "/", 14, 96, env=env)
    try:
        s.send(b"j\r")
        check(b"literal file contents" in output_after(s, 0, b"literal file contents"),
              "SSH opened a wildcard match instead of the selected file")
        s.send(b"A!\x1b:w\r")
        check_file(unusual, b"literal file contents!", "SSH save changed the literal path")
        s.send(f":Oil {SSH_URL}{source}/\rggjgR0600\r")
        apply_oil_changes(s, b"")
        check(stat.S_IMODE(unusual.stat().st_mode) == 0o600
              and stat.S_IMODE(decoy.stat().st_mode) == 0o644, "SFTP chmod expanded a glob")
        s.send(b"/newline\rgR0660\r")
        apply_oil_changes(s, b"")
        check(stat.S_IMODE(newline.stat().st_mode) == 0o660,
              "SSH chmod failed to use a literal newline-containing name")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_ssh_remote_creation_is_exclusive(tmp):
    root, env = transport_fixture(tmp, "ssh-create", ssh="import os\nos.umask(0o027)\n" + SSH_SHELL)
    directory = root / "directory"
    directory.mkdir()
    s = Session(SSH_URL + str(directory) + "/", 14, 96, env=env)
    try:
        apply_oil_changes(s, b"o'new' [*]\\nsecond line\x1b")
        created = directory / "'new' [*]\nsecond line"
        check_file(created, b"", "SSH did not create the literal empty file")
        check(stat.S_IMODE(created.stat().st_mode) == 0o640,
              "SSH did not use the remote umask when creating a file")
        for i, kind in enumerate(("file", "directory", "symlink", "fifo")):
            name = f"collision-{i}"
            path = directory / name
            start = len(s.output)
            s.send(b"o" + name.encode() + b"\x1b:w\r")
            check(b"Apply directory changes?" in output_after(s, start, b"Apply directory changes?"),
                  "Oil did not stage remote file creation")
            if kind == "file":
                path.write_text("unchanged")
            elif kind == "directory":
                path.mkdir()
            elif kind == "symlink":
                path.symlink_to("absent")
            else:
                os.mkfifo(path)
            start = len(s.output)
            s.send(b"y")
            check(b"Could not apply all directory changes" in output_after(
                s, start, b"Could not apply all directory changes"), f"SSH touched an existing {kind}")
            s.send(b"u\x0c")
        check_file(directory / "collision-0", b"unchanged", "SSH touch truncated an existing file")
        check(not list((directory / "collision-1").iterdir()) and not (directory / "absent").exists(),
              "SSH touched inside a directory or through a dangling symlink")
        check(not list(directory.glob(".oil-upload.*")), "SSH leaked a failed publication stage")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_ssh_uploads_use_exact_destinations(tmp):
    root, env = transport_fixture(tmp, "ssh-uploads", ssh=r'''
import os, sys
from pathlib import Path
command = sys.argv[-1]
if "head -c" in command and Path(__file__).with_name("short-upload").exists():
    read, write = os.pipe()
    os.write(write, b"partial")
    os.close(write)
    os.dup2(read, 0)
    os.close(read)
os.execl("/bin/sh", "sh", "-c", command)
''')
    remote = root / "remote"
    remote.mkdir()
    local = root / "local"
    local.mkdir()
    source = local / "source.bin"
    payload = bytes(range(256)) * 64
    source.write_bytes(payload)
    s = Session(str(local), 14, 100, env=env)
    try:
        s.send(f"/source.bin\ry:Oil {SSH_URL}{remote}/\r")
        apply_oil_changes(s, b"p0Dioutput ['*']\\n\x1b")
        destination = remote / "output ['*']\n"
        check_file(destination, payload, "SSH copy truncated or redirected the uploaded bytes")
        (root / "short-upload").touch()
        apply_oil_changes(s, b"p0Diincomplete\x1b", succeeds=False)
        check(not (remote / "incomplete").exists() and not list(remote.glob(".oil-upload.*")),
              "SSH published or leaked a short upload")
    finally:
        finish_quit(s)
    (root / "short-upload").unlink()
    text = remote / "text.txt"
    text.write_text("original")
    text.chmod(0o751)
    link = remote / "link.txt"
    link.symlink_to(text.name)
    s = Session(SSH_URL + str(remote) + "/", 14, 100, env=env)
    try:
        s.send(b"/link.txt\r\rA!\x1b:w\r")
        check_file(text, b"original!", "SSH save did not follow a symlink to its target")
        check(link.is_symlink() and stat.S_IMODE(text.stat().st_mode) == 0o751,
              "SSH save changed a symlink or its target permissions")
        (root / "short-upload").touch()
        start = len(s.output)
        s.send(b"A more bytes\x1b:w\r")
        out = output_after(s, start, b"Could not write remote file")
        check(b"Could not write remote file" in out, "SSH did not report a short write")
        check_file(text, b"original!", "SSH short write replaced an existing file")
        check(not list(remote.glob(".oil-upload.*")), "SSH short write leaked its staging file")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_ssh_staged_directory_upload(tmp):
    root, env = transport_fixture(tmp, "ssh-directory-upload", ssh=r'''
import os, sys
from pathlib import Path
root = Path(__file__).parent
command = sys.argv[-1]
if "head -c" in command:
    if (root / "fail-upload").exists():
        sys.exit(1)
    if (root / "late-collision").exists():
        occupied = root / "remote" / "tree"
        occupied.mkdir()
        (occupied / "existing").write_bytes(b"other writer")
os.execl("/bin/sh", "sh", "-c", command)
''')
    local = root / "local"
    source = local / "tree" / "nested" / "payload"
    source.parent.mkdir(parents=True)
    source.write_bytes(b"complete directory data")
    remote = root / "remote"
    remote.mkdir()
    target = remote / "tree"
    s = Session(str(local), 14, 100, env=env)
    try:
        s.send(f"/tree/\ry:Oil {SSH_URL}{remote}/\r")
        failure = root / "fail-upload"
        failure.touch()
        apply_oil_changes(s, b"p", succeeds=False)
        check(not list(remote.iterdir()), "Failed SSH directory upload left partial or staging files")
        failure.unlink()
        s.send(b"u\x0c")

        collision = root / "late-collision"
        collision.touch()
        apply_oil_changes(s, b"p", succeeds=False)
        check_file(target / "existing", b"other writer", "SSH replaced a concurrent directory")
        check(set(remote.iterdir()) == {target} and not (target / "nested").exists(),
              "SSH leaked staging files or modified the concurrent destination")
        collision.unlink()
        shutil.rmtree(target)
        s.send(b"u\x0c")

        apply_oil_changes(s, b"p")
        check_file(target / "nested" / "payload", b"complete directory data",
                   "SSH did not publish the directory after retry")
        check(set(remote.iterdir()) == {target}, "Successful SSH upload leaked its staging directory")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_ssh_readonly_copy_with_equivalent_ports(tmp):
    root, env = transport_fixture(tmp, "ssh-readonly-copy", ssh=r'''
import json, os, sys
from pathlib import Path
with Path(__file__).with_name("commands").open("a") as log:
    log.write(json.dumps(sys.argv[1:]) + "\n")
os.execl("/bin/sh", "sh", "-c", sys.argv[-1])
''', sftp="raise SystemExit(1)\n")
    remote = root / "remote"
    source = remote / "readonly"
    destination = root / "destination"
    source.mkdir(parents=True)
    destination.mkdir()
    (source / "child").write_bytes(b"directory contents")
    source.chmod(0o555)
    s = Session(SSH_URL + ":00222" + str(remote) + "/", 14, 100, env=env)
    copied = destination / source.name
    try:
        s.send(f"/readonly/\ry:Oil {SSH_URL}:222{destination}/\r")
        apply_oil_changes(s, b"p")
        check_file(copied / "child", b"directory contents", "SSH did not copy the read-only directory")
        check(stat.S_IMODE(copied.stat().st_mode) == 0o555, "SSH left the copied directory writable")
        check(stat.S_IMODE(source.stat().st_mode) == 0o555, "SSH changed the source mode")
        commands = [json.loads(line) for line in (root / "commands").read_text().splitlines()]
        check(any("cp -aT" in argv[-1] for argv in commands),
              "equivalent explicit ports used staged transport instead of copying server-side")
        check(all(argv[argv.index("-p") + 1] == "222" for argv in commands),
              "SSH received an unnormalized explicit port")
        check(not list(destination.glob(".oil-copy.*")), "SSH leaked a private staging directory")
    finally:
        finish_quit(s)
        source.chmod(0o755)
        if copied.exists():
            copied.chmod(0o755)
    tests_run[0] += 1


def test_staged_create_rename_copy_delete(tmp):
    directory = os.path.join(tmp, "oil-stage")
    os.mkdir(directory)
    write_file(os.path.join(directory, "a.txt"), b"alpha")
    write_file(os.path.join(directory, "b.txt"), b"beta")
    s = Session(directory, 14, 72)

    # Create a new path after the last listing row.
    s.send(b"G")
    s.send(b"o")
    s.send(b"created.txt")
    s.send(b"\x1b")
    s.send(b":w\r")
    check(b"Apply directory changes?" in bytes(s.output),
          "Oil create did not request confirmation")
    s.send(b"y")
    time.sleep(0.2)
    check_file(os.path.join(directory, "created.txt"), b"",
               "Oil listing create did not create the file")

    # Copy an original entry with y/p, then rename the staged copy.
    s.send(b"/a.txt\r")
    s.send(b"y")
    s.send(b"p")
    s.send(b"0Di")
    s.send(b"copied.txt")
    s.send(b"\x1b")
    # A second yank must not change the first staged copy's source.
    s.send(b"/b.txt\r")
    s.send(b"y")
    s.send(b"p")
    s.send(b"0Di")
    s.send(b"second.txt")
    s.send(b"\x1b")
    s.send(b":w\r")
    s.send(b"y")
    time.sleep(0.2)
    check_file(os.path.join(directory, "copied.txt"), b"alpha",
               "Oil y/p copy did not copy the selected entry")
    check_file(os.path.join(directory, "second.txt"), b"beta",
               "Oil y/p copy did not preserve the second source")
    check_file(os.path.join(directory, "a.txt"), b"alpha",
               "Oil in-place paste disturbed the original source row")
    check_file(os.path.join(directory, "b.txt"), b"beta",
               "Oil in-place paste disturbed the following original row")

    # Delete a row and confirm the applied plan.
    s.send(b"/b.txt\r")
    s.send(b"dd")
    s.send(b":w\r")
    s.send(b"y")
    time.sleep(0.2)
    check(not os.path.exists(os.path.join(directory, "b.txt")),
          "Oil dd did not delete the selected entry")
    finish_quit(s)
    tests_run[0] += 1


def test_staged_destination_collisions(tmp):
    for kind, stage in [
        ("create", b"Gocollision"),
        ("file-copy", b"/source\ryp0Dicollision"),
        ("directory-copy", b"/source\ryp0Dicollision/"),
    ]:
        directory = Path(tmp, f"oil-collision-{kind}")
        directory.mkdir()
        source = directory / "source"
        if kind == "directory-copy":
            source.mkdir()
            write_file(source / "new-child", b"source contents")
        else:
            write_file(source, b"source contents")
        target = directory / "collision"
        s = Session(str(directory), 14, 72)
        try:
            s.send(stage + b"\x1b:w\r")
            check(b"Apply directory changes?" in bytes(s.output),
                  f"Oil {kind} did not request confirmation")
            # An entry created after staging must not be overwritten or merged.
            if kind == "directory-copy":
                target.mkdir()
                write_file(target / "existing-child", b"original contents")
            else:
                write_file(target, b"original contents")
            start = len(s.output)
            s.send(b"y")
            check(b"Could not apply all directory changes" in output_after(s, start),
                  f"Oil {kind} accepted an existing destination")
            if kind == "directory-copy":
                check_file(target / "existing-child", b"original contents",
                           "Oil copy changed the existing destination tree")
                check(not (target / "new-child").exists(),
                      "Oil copy merged files into an existing destination tree")
            else:
                check_file(target, b"original contents",
                           f"Oil {kind} overwrote an existing destination")
        finally:
            finish_quit(s)
    tests_run[0] += 1


def test_duplicate_staged_destination_applies_nothing(tmp):
    directory = Path(tmp, "oil-duplicate-stage")
    directory.mkdir()
    write_file(directory / "first", b"one")
    write_file(directory / "second", b"two")
    s = Session(str(directory), 14, 72)
    try:
        s.send(b"/first\r0Diduplicate\x1b/second\r0Diduplicate\x1b:w\r")
        check(b"Apply directory changes?" in s.output, "Oil did not stage both renames")
        start = len(s.output)
        s.send(b"y")
        error = b"Could not apply all directory changes"
        check(error in output_after(s, start, error), "Oil accepted duplicate destinations")
        check_file(directory / "first", b"one", "Oil applied the first conflicting rename")
        check_file(directory / "second", b"two", "Oil applied the second conflicting rename")
        check(not (directory / "duplicate").exists(), "Oil published a conflicting destination")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_staged_sources_reject_replacement(tmp):
    for kind, keys in [
        ("rename", b"/source\r0Direnamed\x1b"),
        ("delete", b"/source\rdd"),
        ("copy", b"/source\ryp0Dicopied\x1b"),
        ("chmod", b"/source\rgR0600\r"),
    ]:
        root = Path(tmp, f"oil-stale-{kind}")
        directory = root / "listing"
        directory.mkdir(parents=True)
        source = directory / "source"
        write_file(source, b"first identity")
        replacement = root / "replacement"
        write_file(replacement, b"other identity")
        replacement.chmod(0o640)
        s = Session(str(directory), 14, 72)
        try:
            s.send(keys + b"Gocreated\x1b:w\r")
            check(b"Apply directory changes?" in s.output, f"Oil did not stage the {kind}")
            replacement.replace(source)
            start = len(s.output)
            s.send(b"y")
            error = b"Could not apply all directory changes"
            check(error in output_after(s, start, error), f"Oil accepted a stale {kind} source")
            check_file(source, b"other identity", f"Oil {kind} disturbed the replacement")
            check(stat.S_IMODE(source.stat().st_mode) == 0o640,
                  f"Oil {kind} changed permissions on the replacement")
            check({p.name for p in directory.iterdir()} == {"source"},
                  f"Oil partially applied the plan containing a stale {kind} source")
        finally:
            finish_quit(s)
    tests_run[0] += 1


def test_staged_copy_uses_source_before_rename(tmp):
    directory = Path(tmp, "oil-copy-and-rename")
    directory.mkdir()
    write_file(directory / "source", b"original contents")
    s = Session(str(directory), 14, 72)
    try:
        s.send(b"/source\ryp0Dicopied\x1b/source\r0Direnamed\x1b:w\ry")
        check_file(directory / "copied", b"original contents", "Oil copied after moving its source")
        check_file(directory / "renamed", b"original contents", "Oil did not rename the copied source")
        check(not (directory / "source").exists(), "Oil retained the old source path")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_removing_blank_line_retains_entry_origin(tmp):
    directory = Path(tmp, "oil-remove-blank")
    directory.mkdir()
    write_file(directory / "source", b"existing contents")
    s = Session(str(directory), 14, 72)
    try:
        s.send(b"/source\rO\x1bj0i\x7frenamed\x1b:w\r")
        check(b"Apply directory changes?" in s.output, "Oil did not stage the edited row")
        s.send(b"y")
        check_file(directory / "renamedsource", b"existing contents",
                   "Oil lost the entry origin after removing the preceding empty line")
        check(not (directory / "source").exists(), "Oil left the renamed source at its old path")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_recursive_copy_and_delete(tmp):
    directory = Path(tmp, "oil-recursive")
    source = directory / "source-tree"
    duplicate = directory / "duplicate-tree"
    deep = Path(*(["subdir"] * 12)) / "leaf"
    files = {deep: b"deep", Path("branch", "leaf"): b"branch",
             Path("branch", "..keep"): b"dot-prefixed"}
    # Include enough siblings to require more than one getdents batch.
    files.update({Path(f"sibling-{i:02}"): bytes([i]) for i in range(48)})
    for path, contents in files.items():
        (source / path).parent.mkdir(parents=True, exist_ok=True)
        write_file(source / path, contents)
    external = Path(tmp, "oil-external-target")
    external.mkdir()
    write_file(external / "keep", b"external")
    (source / "external-link").symlink_to(external, target_is_directory=True)

    s = Session(str(directory), 14, 72)
    try:
        s.send(b"/source-tree\ryp0Diduplicate-tree/\x1b:w\ry")
        for path, contents in files.items():
            check_file(duplicate / path, contents, f"Oil recursive copy lost {path}")
        link = duplicate / "external-link"
        check(link.is_symlink() and link.readlink() == external,
              "Oil recursive copy dereferenced a directory symlink")

        os.mkfifo(duplicate / "fifo")
        s.send(b"/duplicate-tree\rdd:w\ry")
        check(not duplicate.exists(), "Oil recursive delete left the copied tree")
        check_file(source / deep, b"deep", "Oil recursive delete reached the original tree")
        check_file(external / "keep", b"external",
                   "Oil recursive delete followed a symlink outside the tree")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_failed_clipboard_cut_keeps_source(tmp):
    directory = Path(tmp, "oil-cut-destination")
    directory.mkdir()
    source = Path(tmp, "oil-cut-source")
    source.mkdir()
    payload = b"cut contents" * 512
    write_file(source / "payload", payload)
    provider = Path(tmp, "oil-clipboard-provider")
    write_file(provider, f"#!/bin/sh\nprintf '%s\\n' cut '{source.as_uri()}'\n")
    provider.chmod(0o700)

    # Force the first write to be short and the remainder to fail with EFBIG.
    limit = resource.getrlimit(resource.RLIMIT_FSIZE)
    handler = signal.signal(signal.SIGXFSZ, signal.SIG_IGN)
    try:
        resource.setrlimit(resource.RLIMIT_FSIZE, (1024, limit[1]))
        with patch.dict(os.environ, {"OIL_CLIP_PASTE": str(provider),
                                     "VIMLITE_TERM_DISABLE": "osc52"}):
            s = Session(rows=14, cols=72)
    finally:
        resource.setrlimit(resource.RLIMIT_FSIZE, limit)
        signal.signal(signal.SIGXFSZ, handler)
    try:
        # Open Oil in a fresh buffer without startup clipboard mappings.
        s.send(f":e {directory}\r")
        s.send(b"gP")
        check(b"Copy staged" in bytes(s.output), "Oil did not stage the clipboard cut")
        start = len(s.output)
        s.send(b":w\ry")
        check(b"Could not apply all directory changes" in output_after(s, start),
              "Oil reported success after a failed write in a clipboard cut")
        check_file(source / "payload", payload,
                   "Oil removed the clipboard cut source after its copy failed")
        check(not (directory / source.name / "payload").exists(),
              "Oil left a partial file after a clipboard cut failed")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_quickfix_full_list(tmp):
    directory = os.path.join(tmp, "oil-qf-full")
    os.mkdir(directory)
    for i in range(20):
        write_file(os.path.join(directory, "f%02d.txt" % i), ("entry%d" % i).encode())
    s = Session(directory, 18, 72)
    try:
        s.send(b":cnext\r")
        check(b"empty or has no next" in s.output,
              "Oil quickfix navigation did not report an empty list")
        s.output.clear()
        s.send(b"gQ")
        check(b"Quickfix list updated; use :cnext" in s.output,
              "Oil gQ did not fill the quickfix list")
        s.output.clear()
        s.send(b":cnext\r")
        check(b"entry0" in s.output, "quickfix :cnext did not open the first entry")
        s.output.clear()
        s.send(b":cnext\r")
        check(b"entry1" in s.output, "quickfix :cnext did not advance")
        s.output.clear()
        s.send(b":clast\r")
        check(b"entry19" in s.output, "quickfix :clast missed the final entry")
        s.output.clear()
        s.send(b":cnext\r")
        check(b"empty or has no next" in s.output,
              "quickfix :cnext past the end did not report the end")
        s.output.clear()
        s.send(b":cprev\r")
        check(b"entry18" in s.output, "a failed :cnext changed the quickfix index")
        s.send(f":Oil {directory}\rgL")
        s.output.clear()
        s.send(b":ll 20\r")
        check(b"entry19" in s.output, "numbered location-list jump missed the last entry")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_split_tabs_and_float(tmp):
    directory = os.path.join(tmp, "oil-view")
    os.mkdir(directory)
    path = os.path.join(directory, "alpha.txt")
    write_file(path, b"view base")
    s = Session(directory, 14, 72)
    s.send(b"j\x13")  # Ctrl-S
    check(b"view base" in bytes(s.output), "Oil Ctrl-S did not open a split")
    check(b"|" in bytes(s.output), "Oil Ctrl-S did not draw the divider")
    s.send(b"A!\x1b")
    s.send(b":w\r")
    check_file(path, b"view base!", "Oil split save did not write the file")
    s.send(b":q\r")
    check(b"OIL" in bytes(s.output), "Oil split :q did not return to the listing")
    s.send(b"j\x14")  # Ctrl-T
    check(b"view base!" in bytes(s.output), "Oil Ctrl-T did not open a file tab")
    s.send(b"gT")
    check(b"alpha.txt" in bytes(s.output), "Oil gT did not return to the directory tab")
    s.send(b"gt")
    check(b"view base!" in bytes(s.output), "Oil gt did not return to the file tab")
    s.send(b":q\r")
    check(b"OIL" in bytes(s.output), "Closing file tab did not return to Oil tab")
    finish_quit(s)

    base = os.path.join(tmp, "oil-float-base.txt")
    write_file(base, b"behind float")
    f = Session(base, 14, 72)
    f.send((":Oil --float %s\r" % directory).encode())
    check(b"behind float" in bytes(f.output), "Oil float did not preserve the base buffer")
    check(b"alpha.txt" in bytes(f.output), "Oil float did not render the listing")
    f.send(b":Oil --toggle-float\r")
    f.send(b":Oil --toggle-float\r")
    f.send(b"\x03")
    check(b"behind float" in bytes(f.output), "Closing float did not restore the base buffer")
    finish_quit(f)
    tests_run[0] += 1


def test_trash_delete(tmp):
    directory = os.path.join(tmp, "oil-trash")
    data_home = os.path.join(tmp, "oil-trash-xdg")
    os.mkdir(directory)
    os.makedirs(os.path.join(data_home, "Trash", "files"))
    os.makedirs(os.path.join(data_home, "Trash", "info"))
    path = os.path.join(directory, "purge-me.txt")
    write_file(path, b"trash me")
    old_xdg = os.environ.get("XDG_DATA_HOME")
    os.environ["XDG_DATA_HOME"] = data_home
    try:
        s = Session(rows=14, cols=72)
        try:
            # Open Oil in a fresh buffer without startup Trash mappings.
            s.send(f":e {directory}\r")
            s.send(b"gD")
            check(b"move entries to Trash" in bytes(s.output),
                  "Oil gD did not enable Trash deletion")
            s.send(b"jD:w\ry")
            check(not os.path.exists(path), "Oil Trash deletion left the original file")
            trash_files = Path(data_home, "Trash", "files")
            trash_info = Path(data_home, "Trash", "info")
            check_file(trash_files / "purge-me.txt", b"trash me",
                       "Oil did not move the file into the FreeDesktop Trash")
            purge_tree = trash_files / "purge-tree"
            (purge_tree / "child").mkdir(parents=True)
            write_file(purge_tree / "child" / "leaf", b"nested")
            write_file(purge_tree / "sibling", b"sibling")
            write_file(trash_files / "keep-me.txt", b"unrelated")
            for name in ("purge-tree", "keep-me.txt"):
                write_file(trash_info / f"{name}.trashinfo",
                           f"[Trash Info]\nPath={directory}/{name}\nDeletionDate=2026-01-01T00:00:00\n")

            s.send(b"g\\")
            start = len(s.output)
            s.send(b"/keep-me.txt\ry/purge-me.txt\rdd/purge-tree\rdd:w\ry")
            check(b"Directory changes applied" in output_after(s, start),
                  "Oil did not apply both Trash purges")
            for name in ("purge-me.txt", "purge-tree"):
                check(not (trash_files / name).exists(), f"Oil did not purge {name}")
                check(not (trash_info / f"{name}.trashinfo").exists(),
                      f"Oil did not remove Trash metadata for {name}")
            check_file(trash_files / "keep-me.txt", b"unrelated",
                       "Oil purged an unrelated Trash entry")
            check((trash_info / "keep-me.txt.trashinfo").is_file(),
                  "Oil removed metadata for an unrelated Trash entry")
        finally:
            finish_quit(s)
    finally:
        if old_xdg is None:
            os.environ.pop("XDG_DATA_HOME", None)
        else:
            os.environ["XDG_DATA_HOME"] = old_xdg
    tests_run[0] += 1


def test_trash_refresh_is_transactional(tmp):
    from terminal_integration_tests import no_address_space_growth

    root = Path(tmp, "trash-refresh")
    listing = root / "return"
    listing.mkdir(parents=True)
    write_file(listing / "return-here.txt", b"original listing")
    data = root / "data"
    files = data / "Trash/files"
    files.mkdir(parents=True)
    (files / "other").mkdir()
    write_file(files / "other/other-child", b"directory payload")
    retained = files / "selected"
    write_file(retained, b"selected payload")

    s = Session(str(listing), 18, 110, env=dict(os.environ, XDG_DATA_HOME=str(data)))
    try:
        s.send(b":Oil --trash\r/selected\r\x10")
        check(b"selected payload" in output_after(s, 0, b"selected payload"),
              "aggregate Trash did not open the selected payload")
        s.send(b"\x10")

        extras = [files / f"extra-{i:03d}" for i in range(24)]
        for item in extras:
            item.touch()
        with no_address_space_growth(s.pid):
            start = len(s.output)
            s.send(b"\x0c")
            failed = output_after(s, start, b"Could not load Trash listing")
            check(b"Could not load Trash listing" in failed and b"extra-000" not in failed,
                  "an allocation failure published a partial Trash listing")
        start = len(s.output)
        s.send(b"\x10")
        check(b"selected payload" in output_after(s, start, b"selected payload"),
              "the previous payload was lost after the failed refresh")
        s.send(b"\x10")
        for item in extras:
            item.unlink()

        s.send(b"dd:Oil --trash\r")
        check(b"Write Oil changes before navigating" in s.output,
              "reopening aggregate Trash silently discarded staged edits")
        s.send(b"uG")
        retained.unlink()
        fallback = files / "fallback"
        write_file(fallback, b"fallback payload")
        start = len(s.output)
        s.send(b"\x0c\x10")
        check(b"fallback payload" in output_after(s, start, b"fallback payload"),
              "aggregate refresh did not clamp the row after its payload vanished")
        s.send(b"\x10")

        moved = listing.rename(root / "temporarily-moved")
        start = len(s.output)
        s.send(b"g\\\x0c\x10")
        check(b"fallback payload" in output_after(s, start, b"fallback payload"),
              "failed navigation left Trash metadata unusable across refresh")
        moved.rename(listing)
        start = len(s.output)
        s.send(b"\x10gg\r")
        check(b"return-here.txt" in output_after(s, start, b"return-here.txt"),
              "aggregate Trash parent did not return to the original directory")

        start = len(s.output)
        s.send(b":Oil --trash\rgQgL:copen\r")
        label = b"| oil-trash://all/other/"
        check(label in output_after(s, start, label),
              "the quickfix overlay did not label the Trash directory")
        start = len(s.output)
        s.send(b":cclose\r:cfirst\r")
        check(b"other-child" in output_after(s, start, b"other-child"),
              "quickfix did not open the Trash directory")
        start = len(s.output)
        s.send(b":ll 2\r")
        check(b"fallback payload" in output_after(s, start, b"fallback payload"),
              "location navigation did not open the listed Trash payload")
    finally:
        s.send(b"\x1b")
        finish_quit(s)
    tests_run[0] += 1


def test_local_directory_preview_escapes_names_and_rejects_missing(tmp):
    root = Path(tmp, "oil-preview-local")
    folder = root / "folder"
    folder.mkdir(parents=True)
    (folder / "nested").mkdir()
    (folder / "link").symlink_to("nested", target_is_directory=True)
    write_file(folder / "part\nnext\tback\\slash\r", b"")
    write_file(folder / ".hidden-child", b"")
    s = Session(str(root), 12, 98)
    try:
        start = len(s.output)
        s.send(b"j\x10")
        escaped = br"part\nnext\tback\\slash\r"
        preview = output_after(s, start, escaped, b"nested/", b"link/")
        check(escaped in preview and b"nested/" in preview and b"link/" in preview,
              "local directory preview changed a filename or lost a directory marker")
        check(b".hidden-child" not in preview, "local preview ignored Oil's hidden setting")

        s.send(b"\x10")
        folder.rename(root / "moved")
        start = len(s.output)
        s.send(b"\x10")
        after = output_after(s, start)
        check(b"Could not load preview" in after and b" PREVIEW " not in after,
              "Oil treated a deleted preview directory as an empty one")
    finally:
        s.send(b"\x1b")
        finish_quit(s)
    tests_run[0] += 1


def test_preview_scroll_and_reload(tmp):
    root = Path(tmp, "oil-preview-scroll")
    root.mkdir()
    write_file(root / "a.txt", b"first-line\n" + b"middle\n" * 40 + b"last-no-newline")
    second = root / "b.txt"
    write_file(second, b"replacement-content\n" + b"middle\n" * 40 + b"replacement-end")
    s = Session(str(root), 9, 98)
    try:
        start = len(s.output)
        s.send(b"j\x10")
        check(b"first-line" in output_after(s, start, b"first-line"),
              "Oil did not render the first preview row")
        start = len(s.output)
        s.send(b"\x06" * 10)
        tail = output_after(s, start, b"last-no-newline")
        check(b"last-no-newline" in tail and b"first-line" not in tail,
              "preview paging did not reach the last unterminated line")
        start = len(s.output)
        s.send(b"\x02" * 10)
        check(b"first-line" in output_after(s, start, b"first-line"),
              "paging backward did not reset the preview's starting position")
        s.send(b"\x06" * 10)
        start = len(s.output)
        s.send(b"j")
        switched = output_after(s, start, b"replacement-content")
        check(b"replacement-content" in switched and b"last-no-newline" not in switched,
              "selecting a new entry reused the scrolled preview's position or contents")

        s.send(b"\x06" * 10)
        start = len(s.output)
        s.send(b"j")
        stayed = output_after(s, start, b"replacement-end")
        check(b"replacement-end" in stayed and b"replacement-content" not in stayed,
              "a clamped listing move reset the current preview's scroll")

        write_file(second, b"refreshed-content")
        write_file(root / "new-entry.txt", b"")
        start = len(s.output)
        s.send(b"\x0c")
        refreshed = output_after(s, start, b"refreshed-content", b"new-entry.txt")
        check(b" PREVIEW " in refreshed and b"refreshed-content" in refreshed
              and b"new-entry.txt" in refreshed and b"replacement-end" not in refreshed,
              "Ctrl-L did not refresh the listing and selected preview together")

        s.send(b"\x10Godraft-entry\x1bkk\x10")
        write_file(second, b"confirmed-refresh")
        start = len(s.output)
        s.send(b"\x0c")
        prompt = output_after(s, start, b"Discard staged Oil changes")
        check(b"Discard staged Oil changes" in prompt and b"refreshed-content" in prompt
              and b"confirmed-refresh" not in prompt,
              "refresh changed the preview before confirmation")

        start = len(s.output)
        s.send(b"n")
        retained = output_after(s, start, b"draft-entry", b"refreshed-content")
        check(b"draft-entry" in retained and b"refreshed-content" in retained,
              "canceling the refresh discarded the draft or replaced the preview")

        start = len(s.output)
        s.send(b"\x0cy")
        confirmed = output_after(s, start, b"confirmed-refresh")
        check(b" PREVIEW " in confirmed and b"confirmed-refresh" in confirmed
              and b"draft-entry" not in confirmed,
              "confirming the refresh did not discard the draft and reload the preview")
    finally:
        s.send(b"\x1b")
        finish_quit(s)
    tests_run[0] += 1


def test_remote_preview_rejects_malformed_records(tmp):
    _, env = transport_fixture(tmp, "oil-preview-protocol", ssh=r'''
import shlex
import sys

command = sys.argv[-1]
if command.startswith("find"):
    if shlex.split(command)[2] == "/base/folder/":
        data = b"f\t1\t0\tvalid-but-partial\0f\t1\t0.1x\tbad-mtime\0"
    else:
        data = b"d\t0\t0\tfolder\0f\t1\t0\tmissing\0f\t0\t0\tzero\0"
    sys.stdout.buffer.write(data)
elif "/missing" in command:
    print("failed-partial-output")
    sys.exit(1)
elif "/zero" not in command:
    sys.exit(1)
''')
    s = Session(SSH_URL + "/base/", 15, 98, env=env)
    try:
        check(b"folder/" in output_after(s, 0, b"folder/"), "Oil did not display the remote folder")
        failed = b"Could not load preview"
        start = len(s.output)
        s.send(b"j\x10")
        preview = output_after(s, start, failed)
        check(failed in preview and b"valid-but-partial" not in preview,
              "Oil published a partial SSH directory preview")

        start = len(s.output)
        s.send(b"j\x10")
        missing = output_after(s, start)
        check(failed in missing and b" PREVIEW " not in missing and b"failed-partial-output" not in missing,
              "Oil treated a failed remote fetch as an empty preview")
        start = len(s.output)
        s.send(b"j\x10")
        empty = output_after(s, start, b" PREVIEW ")
        check(b" PREVIEW " in empty and b"failed-partial-output" not in empty,
              "Oil did not distinguish a valid empty remote preview from a failed fetch")
    finally:
        s.send(b"\x1b")
        finish_quit(s)
    tests_run[0] += 1


def test_remote_preview_capture_limits(tmp):
    _, env = transport_fixture(tmp, "oil-preview-capture", aws=r'''
import sys
from urllib.parse import quote

service, operation, *args = sys.argv[1:]
if service == "s3api" and operation == "list-objects-v2":
    prefix, = [a.removeprefix("--prefix=") for a in args if a.startswith("--prefix=")]
    def record(name, kind="-"):
        print(kind, quote(prefix + name, safe=""), "0",
              "None" if kind == "d" else "2026-01-01T00:00:00Z", sep="\t")
    if prefix.endswith("folder/"):
        record("long-s3-child-" + "x" * 500)
        for i in range(1100):
            record(f".{i:04}" + "x" * 507)
        record("past-capture-boundary")
    else:
        record("folder/", "d")
        for name in ("exact", "failed", "overflow"):
            record(name)
elif service == "s3" and operation == "cp":
    uri, sink, *_ = args
    assert sink == "-"
    name = uri.rsplit("/", 1)[-1]
    prefix = (name + "-prefix\n").encode()
    sys.stdout.buffer.write(prefix.ljust(256 * 1024, b"x"))
    if name != "exact":
        sys.stdout.buffer.write(b"!")
    sys.exit(name == "failed")
else:
    sys.exit(1)
''')
    s = Session("oil-s3://fixture/base/", 12, 98, env=env)
    try:
        truncated = b"Preview truncated"
        failed = b"Could not load preview"
        start = len(s.output)
        s.send(b"j\x10")
        listing = output_after(s, start, b"|long-s3-child-", truncated)
        check(b"|long-s3-child-" in listing and truncated in listing
              and b"past-capture-boundary" not in listing and failed not in listing,
              "an over-cap remote directory lost valid S3 records or its truncation notice")

        start = len(s.output)
        s.send(b"j")
        exact = output_after(s, start, b"|exact-prefix")
        check(b"|exact-prefix" in exact and truncated not in exact,
              "an exactly full remote file was not a complete preview")

        start = len(s.output)
        s.send(b"j")
        error = output_after(s, start, failed)
        check(failed in error and b"|failed-prefix" not in error and b"|exact-prefix" not in error
              and truncated not in error,
              "a failed overflowing AWS download displayed partial or stale preview text")

        start = len(s.output)
        s.send(b"j")
        partial = output_after(s, start, b"|overflow-prefix", truncated)
        check(b"|overflow-prefix" in partial and truncated in partial and failed not in partial,
              "an overflowing successful AWS download did not show its bounded prefix")
    finally:
        s.send(b"\x1b")
        finish_quit(s)
    tests_run[0] += 1


def test_trash_local_preflight_and_long_names(tmp):
    root = Path(tmp, "trash-local-preflight")
    home = root / "home"
    home.mkdir(parents=True)
    data = home / ".local/share"
    files, info = data / "Trash/files", data / "Trash/info"
    marker = "long-prefix"
    prefix = marker + "%\n"
    limit = os.pathconf(root, "PC_NAME_MAX")
    source = root / (prefix + "a" * (limit - len(prefix)))
    env = dict(os.environ, XDG_DATA_HOME="relative-data", HOME=str(home))
    s = Session(str(root), 14, 110, env=env)
    try:
        s.send(f":cd {root}\rg\\")
        check(files.is_dir() and info.is_dir() and not (root / "relative-data").exists(),
              "Trash did not initialize the absolute home fallback")
        s.send(b"g\\gD")
        for payload in (b"first version", b"second version"):
            source.write_bytes(payload)
            s.send(f"\x0c/{marker}\rdd:w\ry")
            check(not source.exists(), "could not trash a maximum-length name")
        stored = {path.read_bytes(): path.name for path in files.iterdir()}
        check(stored.keys() == {b"first version", b"second version"},
              "trashing a colliding maximum-length basename overwrote or lost a version")
        original = f"Path={source.as_uri()[len('file://'):]}"
        for name in stored.values():
            metadata = (info / f"{name}.trashinfo").read_text().splitlines()
            check(metadata[:2] == ["[Trash Info]", original],
                  "Trash did not preserve the escaped path after truncating the storage name")

        tree = root / "tree"
        tree.mkdir()
        (tree / "payload").write_bytes(b"inside source")
        s.send(b"\x0c/tree\rdd:w\ry")
        check(not tree.exists(), "Trash rejected the directory")
        check_file(files / "tree/payload", b"inside source", "Trash lost a directory's contents")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_trash_local_rejects_unsafe_roots(tmp):
    root = Path(tmp, "trash-local-unsafe")
    source = root / "source"
    source.mkdir(parents=True)
    payload = source / "payload"
    payload.write_bytes(b"keep")
    nested = source / "missing-data"
    s = Session(str(root), 14, 100, env=dict(os.environ, XDG_DATA_HOME=str(nested)))
    try:
        s.send(b"gD/source\rdd:w\ry")
        check(not nested.exists(), "trashing a directory initialized Trash inside that same directory")
        check_file(payload, b"keep", "failed recursive trashing disturbed the source")
    finally:
        finish_quit(s)

    data_home = root / "data"
    trash = data_home / "Trash"
    trash.mkdir(parents=True)
    unrelated = root / "unrelated"
    unrelated.mkdir()
    (trash / "files").symlink_to(unrelated, target_is_directory=True)
    s = Session(str(source), 14, 100, env=dict(os.environ, XDG_DATA_HOME=str(data_home)))
    try:
        s.send(b"g\\")
        check(b"Trash unavailable" in s.output, "Trash opened a symlinked files directory")
        s.send(b"gD/payload\rdd:w\ry")
        check(not any(unrelated.iterdir()), "Trash wrote into a symlinked files directory")
        check_file(payload, b"keep", "failed Trash preflight removed the original file")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_trash_local_metadata_paths(tmp):
    data_home = Path(tmp, "trash-local-metadata")
    files = data_home / "Trash/files"
    info = data_home / "Trash/info"
    files.mkdir(parents=True)
    info.mkdir()
    fixtures = {
        "relative": b"[Trash Info]\r\nPath=sub/my%25file%0A\r\nPath=/ignored\r\n",
        "absolute": b"[Trash Info]\nPath=/original/my%20file\n",
        "bad-header": b"[Other]\nPath=/wrong\n",
        "bad-first-path": b"[Trash Info]\nPath=%00\nPath=/ignored\n",
        "parent-component": b"[Trash Info]\nPath=sub/%2E%2E/file\n",
    }
    for name, content in fixtures.items():
        write_file(files / name, f"contents of {name}\n")
        (info / f"{name}.trashinfo").write_bytes(content)
    write_file(files / "fifo-metadata", b"contents of fifo-metadata\n")
    os.mkfifo(info / "fifo-metadata.trashinfo")
    write_file(files / "symlink-metadata", b"contents of symlink-metadata\n")
    (info / "symlink-metadata.trashinfo").symlink_to("absolute.trashinfo")
    s = Session(tmp, 18, 180, env=dict(os.environ, XDG_DATA_HOME=str(data_home)))
    try:
        s.send(b":Oil --trash\r")
        expected = {name: None for name in (*fixtures, "fifo-metadata", "symlink-metadata")}
        expected["relative"] = os.fsencode(data_home / "sub/my%file")
        expected["absolute"] = b"/original/my file"
        for name, original in expected.items():
            start = len(s.output)
            s.send(f"/^{name}$\r\x10")
            contents = f"contents of {name}".encode()
            preview = output_after(s, start, contents)
            check(contents in preview, f"Trash could not preview the payload for {name}")
            if original is None:
                check(b"Source: " not in preview, f"Trash trusted malformed metadata for {name}")
            else:
                check(b"Source: " + original in preview, f"Trash decoded the wrong path for {name}")
            s.send(b"\x10")

        unrelated = data_home / "outside-info"
        info.rename(unrelated)
        info.symlink_to(unrelated, target_is_directory=True)
        s.send(b"/^absolute$\rdd:w\ry")
        check((files / "absolute").is_file() and (unrelated / "absolute.trashinfo").is_file(),
              "purging followed a symlinked info directory and disturbed an unrelated file")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_local_copy_failure_is_atomic(tmp):
    root = Path(tmp, "oil-local-copy")
    tree = root / "readonly-tree"
    nested = tree / "nested"
    nested.mkdir(parents=True)
    write_file(nested / "payload", b"contents")
    os.mkfifo(tree / "unsupported")
    nested.chmod(0o555)
    tree.chmod(0o555)
    destination = root / "copied"
    try:
        def copy_tree():
            s = Session(str(root), 14, 100)
            try:
                s.send(b"/readonly-tree\ryp0Dicopied/\x1b:w\ry")
            finally:
                finish_quit(s)

        copy_tree()
        check(set(root.iterdir()) == {tree},
              "failed copy exposed a partial destination or left private staging files")
        check_file(nested / "payload", b"contents", "failed copy disturbed the source")

        tree.chmod(0o755)
        (tree / "unsupported").unlink()
        tree.chmod(0o555)
        copy_tree()
        check_file(destination / "nested/payload", b"contents", "read-only copy lost a nested file")
        for path in (destination, destination / "nested"):
            check(stat.S_IMODE(path.stat().st_mode) == 0o555, "copy changed a directory's mode")
    finally:
        for path in (tree, nested, destination, destination / "nested"):
            if path.is_dir():
                path.chmod(0o755)
    tests_run[0] += 1


def test_local_copy_with_long_parent(tmp):
    # A stage name fits in PATH_MAX here, but its absolute payload path does not.
    root = Path(tmp, "oil-long-copy-parent")
    while len(os.fsencode(root)) + 201 < 4072:
        root /= "d" * 200
    root /= "d" * (4072 - len(os.fsencode(root)) - 1)
    root.mkdir(parents=True)
    source = root / "source"
    target = root / "copy"
    write_file(source, b"long parent")

    s = Session(str(root), 14, 100)
    try:
        apply_oil_changes(s, b"/source\ryp0Dicopy\x1b")
        check_file(target, b"long parent", "Oil could not copy into a long parent path")
        check(set(root.iterdir()) == {source, target}, "Oil left its private staging directory")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_ssh_root_has_no_parent(tmp):
    # Exercise the real adapter and editor against a hermetic SSH transport.
    directory = os.path.join(tmp, "ssh-fixture")
    os.mkdir(directory)
    ssh = os.path.join(directory, "ssh")
    log = os.path.join(directory, "calls")
    write_file(ssh, b'#!/bin/sh\nprintf "%s\\n" "$*" >> "$VIMLITE_TEST_SSH_LOG"\n')
    os.chmod(ssh, 0o700)
    with_env = {"PATH": directory + os.pathsep + os.environ["PATH"],
                "VIMLITE_TEST_SSH_LOG": log}
    old = {key: os.environ.get(key) for key in with_env}
    try:
        os.environ.update(with_env)
        s = Session("oil-ssh://alice@[::1]:2200/subdir/", 14, 72)
    finally:
        for key, value in old.items():
            if value is None:
                os.environ.pop(key, None)
            else:
                os.environ[key] = value
    try:
        s.send(b"-")
        with open(log, "rb") as handle:
            calls = handle.readlines()
        check(len(calls) == 2 and b"'/subdir/'" in calls[0] and b"'/'" in calls[1],
              "Oil did not navigate from the SSH subdirectory to the host root")
        s.send(b"-")
        with open(log, "rb") as handle:
            check(handle.readlines() == calls,
                  "Oil SSH root incorrectly attempted another parent operation")
        start = len(s.output)
        s.send(b"g!")
        with open(log, "rb") as handle:
            terminal = handle.readlines()[-1]
        check(terminal.startswith(b"-tt -p 2200 -- alice@::1 cd -- '/' && exec ")
              and b"Returned from shell" in output_after(s, start, b"Returned from shell"),
              "Oil did not start the SSH terminal on the configured endpoint")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def s3_fixture(tmp):
    directory = Path(tempfile.mkdtemp(prefix="oil-s3-fixture-", dir=tmp))
    state = directory / "objects.json"
    objects = {
        "p": "exact p", "p/child": "prefix p",
        "p/": "", "p/empty %/": "",
        "solo/": "",
        "remove": "exact remove", "remove/child": "prefix remove",
        "trash": "exact trash", "trash/": "",
        "file.txt": "file contents",
        ".Trash/files/restore/": "",
        "-listing/": "",
        "-listing/  leading\t%25\n雪\r.txt": "data",
        "-listing/\tunicode 雪%\n/": "",
        ".Trash/info/restore.trashinfo": "[Trash Info]\nPath=s3%3A//bucket/restore/\n",
    }
    state.write_text(json.dumps(objects))
    aws = directory / "aws"
    write_file(aws, f"#!{sys.executable}\n" + '''\
import json
import os
import sys
from pathlib import Path
from urllib.parse import quote

state = Path(os.environ["OIL_TEST_S3_OBJECTS"])
objects = json.loads(state.read_text())
service, operation, *args = sys.argv[1:]
uri = "s3://bucket/"
if service == "s3api":
    options = dict(arg.split("=", 1) for arg in args if arg.startswith("--") and "=" in arg)
    if operation == "head-object":
        if options["--key"] == "denied-object":
            sys.exit("An error occurred (403) when calling the HeadObject operation: Forbidden")
        if options["--key"] not in objects:
            sys.exit("An error occurred (404) when calling the HeadObject operation: Not Found")
    elif operation == "list-objects-v2":
        prefix = options["--prefix"]
        assert "--no-paginate" not in args or "--max-keys" in args
        keys = sorted(key for key in objects if key.startswith(prefix))
        if "--max-keys" in args:
            if prefix == "denied-prefix/":
                sys.exit("An error occurred (AccessDenied) when calling ListObjectsV2")
            print("0 uncertain" if prefix == "invalid-count/" else int(bool(keys)))
        else:
            assert args[args.index("--encoding-type") + 1] == "url"
            assert args[args.index("--output") + 1] == "text"
            query = args[args.index("--query") + 1]
            if options.get("--delimiter") == "/":
                directories = set()
                for index, key in enumerate(keys, 1):
                    child = key[len(prefix):]
                    if "/" in child:
                        directories.add(prefix + child.split("/")[0] + "/")
                    else:
                        stamp = ("invalid" if prefix == "invalid-time/"
                                 else "2026-01-01T00:00:00.123Z")
                        if key == "metadata-order/shared":
                            stamp = "1970-01-01T00:00:00Z"
                        elif key == "metadata-order/a-nonempty":
                            stamp = "1969-12-31T23:59:59Z"
                        print("-", quote(key, safe=""), len(objects[key].encode()), stamp, sep=chr(9))
                    if prefix == "paged/" and index == 1000:
                        sys.stdout.flush()
                for key in sorted(directories):
                    print("d", quote(key, safe=""), 0, "None", sep=chr(9))
                if prefix == "late-failure/":
                    sys.exit("S3 listing failed between pages")
            elif query.startswith("Contents[*].[Key,Size]"):
                for key in keys:
                    print(quote(key, safe=""), len(objects[key].encode()), sep=chr(9))
            else:
                if keys:
                    print("present")
                for key in keys:
                    if key.endswith("/") and not objects[key]:
                        print(quote(key, safe=""))
    elif operation == "list-buckets":
        print("d", "bucket", 0, "2026-01-01T01:00:00+01:00", sep=chr(9))
    elif operation == "put-object":
        key = options["--key"]
        if "--if-none-match" in args:
            assert args[args.index("--if-none-match") + 1] == "*"
            if key in objects:
                sys.exit("An error occurred (PreconditionFailed) when calling PutObject")
        objects[key] = Path(args[args.index("--body") + 1]).read_text() if "--body" in args else ""
        state.write_text(json.dumps(objects))
    else:
        sys.exit(f"Unexpected s3api operation: {operation}")
    sys.exit(0)

if service != "s3":
    sys.exit(f"Unexpected AWS service: {service}")
src, *remaining = args
src_key = src.removeprefix(uri)
if operation in ("cp", "mv", "rm"):
    dest = remaining[0]
    recursive = "--recursive" in remaining
    if recursive:
        assert src_key.endswith("/"), args
        keys = [key for key in objects if key.startswith(src_key)
                and (operation == "rm" or not key.endswith("/") or objects[key])]
    else:
        keys = [src_key] if src.startswith(uri) else []
    if operation == "rm":
        for key in keys:
            objects.pop(key, None)
    elif dest.startswith(uri):
        dest_key = dest.removeprefix(uri)
        if recursive:
            assert dest_key.endswith("/"), args
        if not src.startswith(uri):
            assert operation == "cp" and not recursive, args
            objects[dest_key] = sys.stdin.read() if src == "-" else Path(src).read_text()
        else:
            for key in keys:
                suffix = key[len(src_key):] if recursive else ""
                if not recursive and dest_key.endswith("/"):
                    suffix = key.rsplit("/", 1)[-1]
                contents = objects.pop(key) if operation == "mv" else objects[key]
                objects[dest_key + suffix] = contents
                if operation == "mv" and src_key == "split/":
                    state.write_text(json.dumps(objects))
                    sys.exit("recursive move failed after its first object")
    else:
        contents = objects[src_key]
        if dest == "-":
            print(contents, end="")
        else:
            if src_key == "failed-download":
                Path(dest).write_text("partial")
                sys.exit("download failed mid-stream")
            if src_key == "raced-download":
                Path(os.environ["OIL_TEST_S3_RACE_DEST"]).write_text("concurrent writer")
            Path(dest).write_text(contents)
elif operation == "sync":
    dest = remaining[0]
    if src.startswith(uri) and src_key.endswith("/"):
        for key, contents in objects.items():
            if key.startswith(src_key) and (not key.endswith("/") or contents):
                path = Path(dest, key[len(src_key):])
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(contents)
    elif dest.startswith(uri) and dest.endswith("/"):
        for path in Path(src).rglob("*"):
            if path.is_file():
                objects[dest.removeprefix(uri) + path.relative_to(src).as_posix()] = path.read_text()
    else:
        sys.exit("Sync requires a slash-qualified S3 prefix")
else:
    sys.exit(f"Unexpected S3 operation: {operation}")
state.write_text(json.dumps(objects))
''')
    aws.chmod(0o700)
    aws_env = {"PATH": str(directory) + os.pathsep + os.defpath,
               "OIL_TEST_S3_OBJECTS": str(state)}
    return directory, state, aws_env


def test_s3_sort_retains_object_and_distinguishes_missing_metadata(tmp):
    _, state, aws_env = s3_fixture(tmp)
    objects = json.loads(state.read_text())
    objects.update({
        "metadata-order/shared": "",
        "metadata-order/shared/child": "nested",
        "metadata-order/a-nonempty": "x",
    })
    state.write_text(json.dumps(objects))
    prefix = b" " * 11 + b"-" * 20 + b" shared/"
    empty_object = b"0 0000000000.000000000 shared"
    nonempty = b"1 -000000001.000000000 a-nonempty"

    s = Session("oil-s3://bucket/metadata-order/", 14, 104, env=dict(os.environ, **aws_env))
    try:
        s.send(b"gCzm\x1b")
        frame = output_after(s, 0, nonempty)
        check(prefix in frame, "Oil gave a virtual S3 prefix a size or timestamp")
        check(empty_object in frame, "Oil hid the real zero size or epoch mtime of an S3 object")
        s.send(b"G")

        for key, first, second, selected_row in (
            (b"gS", empty_object, nonempty, 3),
            (b"gM", nonempty, empty_object, 4),
        ):
            s.output.clear()
            s.send(key)
            frame = output_after(s, 0, second).rsplit(b"\x1b[H", 1)[-1]
            check(0 <= frame.find(prefix) < frame.find(first) < frame.find(second),
                  "Oil did not apply the metadata key in order while keeping directories first")
            check(s.cursor()[0] == selected_row,
                  "Sorting moved the cursor from the selected S3 object to its same-named prefix")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_s3_metadata_and_transfer_safety(tmp):
    directory, state, aws_env = s3_fixture(tmp)
    objects = json.loads(state.read_text())
    objects.update({
        "invalid-time/file": "invalid metadata",
        "late-failure/file": "page before AWS failed",
        "ambiguous/dir/file": "first",
        "ambiguous/dir//file": "second",
        "dot-component/./file": "dot component",
        "non-empty-slash/": "slash-ended file",
        "failed-download": "entire payload",
        "raced-download": "entire payload",
    })
    state.write_text(json.dumps(objects))
    local = directory / "local"
    local.mkdir()
    env = dict(os.environ, **aws_env, OIL_TEST_S3_RACE_DEST=str(local / "raced-download"))
    s = Session("oil-s3://", 15, 104, env=env)
    try:
        check(b"bucket/" in output_after(s, 0, b"bucket/"), "Oil could not list the S3 buckets")
        start = len(s.output)
        s.send(b":Oil oil-s3://bucket/-listing/\r")
        listing = output_after(s, start, b"leading")
        check(br"  leading\t%25\n" + "雪".encode() + br"\r.txt" in listing
              and br"\tunicode " + "雪".encode() + br"%\n/" in listing,
              "Oil changed an encoded S3 name while listing a prefix")
        for failed_listing, forbidden in (("invalid-time", b"invalid metadata"),
                                          ("late-failure", b"page before AWS failed")):
            start = len(s.output)
            s.send(f":Oil oil-s3://bucket/{failed_listing}/\r")
            failure = output_after(s, start, b"Could not open file")
            check(b"Could not open file" in failure and forbidden not in failure,
                  f"Oil accepted a partial S3 response for {failed_listing}")

        for name in ("ambiguous/", "dot-component/", "non-empty-slash/", "failed-download", "raced-download"):
            s.send(f":Oil oil-s3://bucket/\r/{name}\ry:Oil {local}\r")
            apply_oil_changes(s, b"p", succeeds=False)
            target = local / name.rstrip("/")
            if name == "raced-download":
                check_file(target, b"concurrent writer", "Oil overwrote a destination created during download")
                target.unlink()
            else:
                check(not target.exists(), f"Oil published an incomplete or unrepresentable S3 copy: {name}")
            check(not list(local.iterdir()) and json.loads(state.read_text()) == objects,
                  "A failed S3 download left staging files or changed the remote source")
            s.send(b"u\x0c")

        s.send(f":Oil oil-s3://bucket/\r/p/\ry:Oil {local}\r")
        apply_oil_changes(s, b"p")
        check((local / "p" / "empty %").is_dir() and (local / "p" / "child").read_text() == "prefix p",
              "Oil did not materialize a nested empty S3 folder on download")
        s.send(b"/p/\ry:Oil oil-s3://bucket/\r")
        apply_oil_changes(s, b"p0Diuploaded/\x1b")
        apply_oil_changes(s, b"o-created/\x1bo-empty-file\x1b")
        copied = json.loads(state.read_text())
        check(copied.get("uploaded/child") == "prefix p" and copied.get("uploaded/empty %/") == "",
              "Oil dropped an empty directory while uploading a local tree to S3")
        check(copied.get("-created/") == "" and copied.get("-empty-file") == "",
              "Oil did not create the exact S3 folder marker and empty object")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_s3_create_rejects_late_path_collisions(tmp):
    _, state, aws_env = s3_fixture(tmp)
    for row, key in ((b"late-file/", "late-file"), (b"late-dir", "late-dir/child")):
        s = Session("oil-s3://bucket/", 15, 90, env=dict(os.environ, **aws_env))
        try:
            s.send(b"o" + row + b"\x1b:w\r")
            prompt = b"Apply directory changes?"
            check(prompt in output_after(s, 0, prompt), "Oil did not stage the create")
            expected = json.loads(state.read_text())
            expected[key] = "created by another client"
            state.write_text(json.dumps(expected))
            start = len(s.output)
            s.send(b"y")
            failed = b"Could not apply all directory changes"
            check(failed in output_after(s, start, failed), "Oil accepted a late S3 path collision")
            check(json.loads(state.read_text()) == expected, "Oil created an ambiguous S3 path")
        finally:
            finish_quit(s)
    tests_run[0] += 1


def test_s3_copy_rejects_uncertain_destinations(tmp):
    _, state, aws_env = s3_fixture(tmp)
    env = dict(os.environ, **aws_env)
    for name, collision in (("colliding", {"colliding/other": "occupied"}),
                            ("denied-object", {}), ("denied-prefix", {}), ("invalid-count", {})):
        s = Session("oil-s3://bucket/", 18, 90, env=env)
        try:
            baseline = json.loads(state.read_text())
            start = len(s.output)
            s.send(b"/file.txt\ryp0Di" + name.encode() + b"\x1b:w\r")
            prompt = b"Apply directory changes?"
            check(prompt in output_after(s, start, prompt), f"Oil did not stage the S3 copy to {name}")
            baseline.update(collision)
            state.write_text(json.dumps(baseline))
            start = len(s.output)
            s.send(b"y")
            error = b"Could not apply all directory changes"
            check(error in output_after(s, start, error), f"S3 copy accepted an uncertain destination: {name}")
            check(json.loads(state.read_text()) == baseline, f"S3 copy mutated {name} after a failed probe")
        finally:
            finish_quit(s)
    tests_run[0] += 1


def test_s3_listing_streams_pages(tmp):
    _, state, aws_env = s3_fixture(tmp)
    state.write_text(json.dumps({f"paged/row-{i:04d}": "" for i in range(1002)}))
    s = Session("oil-s3://bucket/paged/", 14, 82, env=dict(os.environ, **aws_env))
    try:
        check(b"row-0000" in output_after(s, 0, b"row-0000"), "Oil lost the first S3 page")
        begin = len(s.output)
        s.send(b"G")
        tail = output_after(s, begin, b"row-1000", b"row-1001")
        check(b"row-1000" in tail and b"row-1001" in tail, "Oil lost rows from the second S3 page")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_s3_long_listing_name_remains_usable(tmp):
    _, state, aws_env = s3_fixture(tmp)
    name = "long-object-".ljust(1020, "x") + "\n%.?"
    payload = "full S3 key was used"
    state.write_text(json.dumps({name: payload, "small-object": "short key"}))

    with patch.dict(os.environ, aws_env):
        s = Session("oil-s3://bucket/", 16, 80)
    try:
        check(b"long-object-" in s.output, "Oil omitted a legal 1024-byte S3 key")
        start = len(s.output)
        s.send(b"/long-object-\r\r")
        check(payload.encode() in output_after(s, start, payload.encode()),
              "Oil could not fetch the listed S3 object by its full key")
    finally:
        finish_quit(s)

    with patch.dict(os.environ, aws_env):
        s = Session("oil-s3://bucket/", 16, 80)
    try:
        for keys in (b"/small-object\r0Direnamed-small\x1b",
                     b"/long-object-\r0Direnamed-long\x1b"):
            start = len(s.output)
            s.send(keys + b":w\r")
            prompt = b"Apply directory changes?"
            check(prompt in output_after(s, start, prompt), "Oil could not stage an S3 rename")
            start = len(s.output)
            s.send(b"y")
            applied = b"Directory changes applied"
            check(applied in output_after(s, start, applied), "Oil could not apply the S3 rename")
        check(json.loads(state.read_text()) == {"renamed-long": payload, "renamed-small": "short key"},
              "Oil renamed the wrong S3 object or lost its contents")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_s3_staged_prefix_identity(tmp):
    _, state, aws_env = s3_fixture(tmp)

    with patch.dict(os.environ, aws_env):
        s = Session("oil-s3://bucket/", 18, 72)
    def apply(keys):
        start = len(s.output)
        s.send(keys + b":w\r")
        deadline = time.monotonic() + 4
        while b"Apply directory changes?" not in output_after(s, start) and time.monotonic() < deadline:
            s.drain(0.05)
        check(b"Apply directory changes?" in output_after(s, start), "S3 plan was not staged")
        start = len(s.output)
        s.send(b"y")
        deadline = time.monotonic() + 4
        while time.monotonic() < deadline:
            out = output_after(s, start)
            if b"Directory changes applied" in out:
                return
            check(b"Could not apply all directory changes" not in out, "S3 plan failed to apply")
            s.drain(0.05)
        check(False, "S3 changes did not complete")

    try:
        # Yank the file after staging the directory, and omit the destination
        # slash so the edited row cannot supply the source kind.
        apply(b"/p/\ryp0Diclone\x1b/file.txt\ryp0Dicopied-file\x1b/solo/\ryp0Dicopied-solo\x1b")
        objects = json.loads(state.read_text())
        check(objects.get("clone/child") == "prefix p" and "clone" not in objects,
              "Oil copied the same-named S3 object instead of the staged prefix")
        check(objects.get("copied-file") == "file contents",
              "Oil did not preserve the separate staged file source")
        check(objects.get("clone/") == "" and objects.get("clone/empty %/") == ""
              and objects.get("copied-solo/") == "" and objects.get("solo/") == "",
              "Oil dropped folder markers while copying an S3 prefix")

        apply(b"/p/\r0Direnamed\x1b")
        objects = json.loads(state.read_text())
        check(objects.get("p") == "exact p" and "p/child" not in objects
              and objects.get("renamed/child") == "prefix p",
              "Oil renamed the wrong identity for the S3 prefix")
        check("p/" not in objects and "p/empty %/" not in objects
              and objects.get("renamed/") == "" and objects.get("renamed/empty %/") == "",
              "Oil did not move S3 folder markers with the rest of the prefix")

        apply(b"/remove/\rdd")
        objects = json.loads(state.read_text())
        check(objects.get("remove") == "exact remove" and "remove/child" not in objects,
              "Oil deleted the S3 object instead of its same-named prefix")

        apply(b"gD/trash/\rdd")
        objects = json.loads(state.read_text())
        check(objects.get("trash") == "exact trash" and "trash/" not in objects
              and objects.get(".Trash/files/trash/") == "",
              "Oil moved the S3 object to Trash instead of its same-named prefix")

        objects[".Trash/files/trash"] = "exact trash object"
        state.write_text(json.dumps(objects))
        apply(b"g\\/trash/\rdd")
        objects = json.loads(state.read_text())
        check(objects.get(".Trash/files/trash") == "exact trash object"
              and ".Trash/files/trash/" not in objects
              and ".Trash/info/trash.trashinfo" not in objects,
              "Oil purged the wrong identity from S3 Trash")

        apply(b"/restore/\r0Di/recovered\x1b")
        objects = json.loads(state.read_text())
        check(objects.get("recovered/") == "" and ".Trash/files/restore/" not in objects
              and ".Trash/info/restore.trashinfo" not in objects,
              "Oil did not restore the marker-only S3 prefix")
    finally:
        s.send(b":qa!\r")
        check(s.close() == 0, "editor did not quit after testing S3 changes")
    tests_run[0] += 1


def test_external_clipboard_copy_payload(tmp):
    root = Path(tmp, "oil-clipboard-copy")
    directory = root / "source"
    directory.mkdir(parents=True)
    entry = directory / "a %\n雪 #?.txt"
    entry.write_bytes(b"entry")
    capture = root / "payload"
    provider = root / "copy-provider"
    provider.write_text('#!/bin/sh\ncat > "$1"\n')
    provider.chmod(0o700)
    for desktop, header in (("GNOME", b"copy\n"), ("ubuntu:GNOME:Classic", b"copy\n"),
                            ("NOTGNOME:KDE:GNOME-TOOLS", b""), ("KDE", b"")):
        with patch.dict(os.environ, {"OIL_CLIP_COPY": str(provider),
                                     "OIL_CLIP_COPY_ARG": str(capture),
                                     "VIMLITE_TERM_DISABLE": "osc52",
                                     "XDG_CURRENT_DESKTOP": desktop}):
            s = Session(directory, 14, 72)
        try:
            s.send(b"ggjgY")
            expected = header + entry.as_uri().encode()
            check_file(capture, expected, f"{desktop} clipboard received the wrong payload")
            check(b"Entry path copied to system clipboard" in s.output,
                  "Oil reported a system copy as an internal yank")
            for keys in (b"gggY", b"o staged.txt\x1bgY"):
                start = len(s.output)
                s.send(keys)
                check(b"System clipboard unavailable" in output_after(s, start),
                      "Oil accepted a parent or staged row as a copy source")
                check_file(capture, expected, "An invalid Oil selection replaced the clipboard")
        finally:
            finish_quit(s)
    tests_run[0] += 1


def test_remote_oil_rejects_local_clipboard(tmp):
    _, env = transport_fixture(tmp, "oil-remote-clipboard", ssh=r'''
import sys
sys.stdout.buffer.write(b"f\t0\t0\tremote-entry\0")
''')
    s = Session(SSH_URL + "/base/", 14, 72,
                env=dict(env, VIMLITE_TERM_CAPS="osc52", VIMLITE_TERM_DISABLE=""))
    try:
        check(b"remote-entry" in output_after(s, 0, b"remote-entry"),
              "Oil did not load the remote clipboard test fixture")
        for keys in (b"/remote-entry\rgY", b"gP"):
            start = len(s.output)
            s.send(keys)
            out = output_after(s, start, b"System clipboard unavailable")
            check(b"System clipboard unavailable" in out and b"\x1b]52;c;" not in out,
                  "Remote Oil tried to use the local clipboard")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_external_clipboard_stages_atomically(tmp):
    root = Path(tmp, "oil-external-clipboard")
    destination = root / "destination"
    destination.mkdir(parents=True)
    first, second = root / "first-copy.txt", root / "second-copy.txt"
    first.write_bytes(b"first")
    second.write_bytes(b"second")
    nonlocal_path = root / "elsewhere.invalid" / "decoy.txt"
    nonlocal_path.parent.mkdir()
    nonlocal_path.write_bytes(b"decoy")
    clipboard = root / "clipboard.txt"
    local_uri = "FiLe://LOCALHOST" + first.as_uri()[7:]
    clipboard.write_bytes(f"copy\r\n# URI list\r\n\r\n{local_uri}\r\n".encode())
    with patch.dict(os.environ, {"OIL_CLIP_PASTE": "/bin/cat",
                                 "OIL_CLIP_PASTE_ARG": str(clipboard),
                                 "VIMLITE_TERM_DISABLE": "osc52"}):
        s = Session(rows=14, cols=72)
    try:
        s.send(f":cd {root}\r:e {destination}\r")
        s.send(b"gP")
        check(b"first-copy.txt" in s.output, "valid CRLF clipboard did not stage a copy")
        invalid_rows = (
            f"{root.as_uri()}/bad%".encode(),
            b"file://elsewhere.invalid/decoy.txt",
            os.fsencode(nonlocal_path) + b"\0ignored",
        )
        for invalid in invalid_rows:
            clipboard.write_bytes(f"cut\r\n{second.as_uri()}\r\n".encode() + invalid + b"\r\n")
            s.output.clear()
            s.send(b"gP")
            out = output_after(s, 0, b"System clipboard unavailable")
            check(b"System clipboard unavailable" in out and b"first-copy.txt" in out
                  and b"second-copy.txt" not in out,
                  f"malformed clipboard changed the existing staged rows: {invalid!r}")
        s.send(b":w\r")
        s.send(b"y")
        check_file(destination / first.name, b"first", "failed paste discarded the previous copy")
        check(first.exists() and second.exists() and nonlocal_path.exists()
              and list(destination.iterdir()) == [destination / first.name],
              "failed paste applied some of the new clipboard")
    finally:
        s.send(b":qa!\r")
        s.close()
    tests_run[0] += 1


def test_clipboard_packed_sources_survive_rollback_and_undo(tmp):
    root = Path(tmp, "oil-packed-clipboard")
    destination, source = root / "destination", root / "source"
    destination.mkdir(parents=True)
    source.mkdir()
    first = source / "literal-end\r"
    first.write_bytes(b"CR is part of the filename")
    entries = {source / (f"batch-{i:03}-" + "x" * (i % 23)): f"data-{i:03}".encode()
               for i in range(96)}
    for path, data in entries.items():
        path.write_bytes(data)
    clipboard = root / "clipboard.txt"
    clipboard.write_bytes(os.fsencode(first.relative_to(root)))
    payload = b"".join(path.as_uri().encode() + b"\r\n" for path in entries)

    with patch.dict(os.environ, {"OIL_CLIP_PASTE": "/bin/cat",
                                 "OIL_CLIP_PASTE_ARG": str(clipboard),
                                 "VIMLITE_TERM_DISABLE": "osc52"}):
        s = Session(destination, 14, 72)
    try:
        s.send(f":cd {root}\rgP")
        check(b"Copy staged" in output_after(s, 0, b"Copy staged"),
              "An unterminated plain path lost its trailing carriage return")
        clipboard.write_bytes(payload + os.fsencode(source / "does-not-exist"))
        start = len(s.output)
        s.send(b"gP")
        failure = b"System clipboard unavailable"
        check(failure in output_after(s, start, failure), "A missing batch source did not abort staging")
        clipboard.write_bytes(payload)
        start = len(s.output)
        s.send(b"gP")
        check(b"Copy staged" in output_after(s, start, b"Copy staged"),
              "A second paste could not reuse the rolled-back paths")
        apply_oil_changes(s, b"u\x12")
        expected = {path.name: data for path, data in entries.items()}
        expected[first.name] = first.read_bytes()
        check({path.name: path.read_bytes() for path in destination.iterdir()} == expected,
              "A rolled-back, grown, or redone batch lost a source path")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_clipboard_accepts_long_encoded_uri(tmp):
    root = Path(tmp, "oil-long-clipboard-uri")
    destination = root / "destination"
    destination.mkdir(parents=True)
    # Escaping spaces makes the URI exceed PATH_MAX without making the path too long.
    nested = root.joinpath(*(" " * 180 + str(i) for i in range(8)))
    nested.mkdir(parents=True)
    source = nested / "a #?.txt"
    source.write_bytes(b"long path")
    clipboard = root / "clipboard.txt"
    clipboard.write_text("file:" + source.as_uri()[7:])
    with patch.dict(os.environ, {"OIL_CLIP_PASTE": "/bin/cat",
                                 "OIL_CLIP_PASTE_ARG": str(clipboard),
                                 "VIMLITE_TERM_DISABLE": "osc52"}):
        s = Session(rows=14, cols=72)
    try:
        s.send(f":e {destination}\rgP")
        check(b"Copy staged" in output_after(s, 0, b"Copy staged"),
              "Oil rejected a URI whose decoded path fits")
        s.send(b":w\ry")
        check_file(destination / source.name, b"long path", "Oil mangled the decoded file path")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_clipboard_cut_follows_edited_rows_and_undo(tmp):
    root = Path(tmp, "oil-clipboard-cut-origins")
    destination = root / "destination"
    destination.mkdir(parents=True)
    keep, move = root / "keep-source", root / "move-source"
    keep.write_bytes(b"keep")
    move.write_bytes(b"move")
    clipboard = root / "clipboard.txt"
    clipboard.write_text(f"cut\n{keep.as_uri()}\n{move.as_uri()}\n")
    with patch.dict(os.environ, {"OIL_CLIP_PASTE": "/bin/cat",
                                 "OIL_CLIP_PASTE_ARG": str(clipboard),
                                 "VIMLITE_TERM_DISABLE": "osc52"}):
        s = Session(rows=14, cols=72)
    try:
        s.send(f":e {destination}\r")
        s.send(b"gP")
        check(b"Copy staged" in s.output, "Oil did not stage the clipboard cut")
        start = len(s.output)
        s.send(b"u:w\r")
        clean = b"No directory changes"
        check(clean in output_after(s, start, clean), "Undo left an invisible clipboard cut")
        check(not any(destination.iterdir()), "Undo unexpectedly copied a clipboard cut")
        s.send(b"\x12/keep-source\rdd/move-source\r0Direnamed\x1b:w\ry")
        check_file(keep, b"keep", "Oil deleted the source of a removed clipboard row")
        check_file(destination / "renamed", b"move", "Oil ignored the edited clipboard destination")
        check(not move.exists(), "Oil redo lost the staged cut identity")
        check(not (destination / keep.name).exists() and not (destination / move.name).exists(),
              "Oil copied paths not present in the final clipboard rows")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_duplicate_staged_cut_applies_nothing(tmp):
    for spelling in ("identical", "dot", "symlink-parent"):
        root = Path(tmp, f"oil-duplicate-cut-{spelling}")
        destination = root / "destination"
        destination.mkdir(parents=True)
        source_dir = root / "sources"
        source_dir.mkdir()
        source = source_dir / "source"
        source.write_bytes(b"cut data")
        uri = source.as_uri()
        if spelling == "dot":
            uri = f"{source_dir.as_uri()}/./{source.name}"
        elif spelling == "symlink-parent":
            alias = root / "alias"
            alias.symlink_to(source_dir, target_is_directory=True)
            uri = (alias / source.name).as_uri()

        clipboard = root / "clipboard.txt"
        clipboard.write_text(f"cut\n{source.as_uri()}\n{uri}\n")
        with patch.dict(os.environ, {"OIL_CLIP_PASTE": "/bin/cat",
                                     "OIL_CLIP_PASTE_ARG": str(clipboard),
                                     "VIMLITE_TERM_DISABLE": "osc52"}):
            s = Session(str(destination), rows=14, cols=72)
        try:
            s.send(b"gP0Difirst-destination\x1bk0Diseconddestination\x1b:w\r")
            confirm = b"Apply directory changes?"
            check(confirm in output_after(s, 0, confirm), "Oil did not stage both cuts")
            start = len(s.output)
            s.send(b"y")
            error = b"Could not apply all directory changes"
            check(error in output_after(s, start, error), f"Oil accepted the same cut twice: {spelling}")
            check_file(source, b"cut data", f"Oil partially applied a cut: {spelling}")
            check(not any(destination.iterdir()), f"Oil created a conflicting cut target: {spelling}")
        finally:
            finish_quit(s)
    tests_run[0] += 1


def test_cut_competes_with_listed_change(tmp):
    for change, nested, listed_keys in (
        ("rename", False, b"/source\r0Direnamed\x1b"),
        ("delete", False, b"/source\rdd"),
        ("rename", True, b"/source\r0Direnamed/\x1b"),
    ):
        root = Path(tmp, f"oil-cut-and-{change}-{nested}")
        destination = root / "destination"
        destination.mkdir(parents=True)
        source = destination / "source"
        cut_parent = source / "nested" if nested else destination
        if nested:
            cut_parent.mkdir(parents=True)
        payload = cut_parent / "child" if nested else source
        payload.write_bytes(b"original")
        alias = root / "alias"
        alias.symlink_to(cut_parent, target_is_directory=True)
        clipboard = root / "clipboard.txt"
        clipboard.write_text(f"cut\n{(alias / payload.name).as_uri()}\n")
        with patch.dict(os.environ, {"OIL_CLIP_PASTE": "/bin/cat",
                                     "OIL_CLIP_PASTE_ARG": str(clipboard),
                                     "VIMLITE_TERM_DISABLE": "osc52"}):
            s = Session(str(destination), rows=14, cols=72)
        try:
            s.send(listed_keys + b"gP0Dicutsource\x1b:w\r")
            confirm = b"Apply directory changes?"
            check(confirm in output_after(s, 0, confirm), f"Oil did not stage a cut and a {change}")
            start = len(s.output)
            s.send(b"y")
            error = b"Could not apply all directory changes"
            check(error in output_after(s, start, error), f"Oil accepted a cut and {change} of overlapping sources")
            check_file(payload, b"original", f"Oil partially applied a cut and {change}")
            check(set(destination.iterdir()) == {source}, f"Oil created a conflicting cut/{change} target")
        finally:
            finish_quit(s)
    tests_run[0] += 1


def test_clipboard_copy_uses_source_before_cut_or_rename(tmp):
    for change in ("cut", "rename"):
        root = Path(tmp, f"oil-copy-before-{change}")
        destination = root / "destination"
        destination.mkdir(parents=True)
        source_dir = root if change == "cut" else destination
        source = source_dir / "source"
        source.write_bytes(b"original")
        source.chmod(0o640)
        alias = root / "alias"
        alias.symlink_to(source_dir, target_is_directory=True)
        clipboard = root / "clipboard.txt"
        with patch.dict(os.environ, {"OIL_CLIP_PASTE": "/bin/cat",
                                     "OIL_CLIP_PASTE_ARG": str(clipboard),
                                     "VIMLITE_TERM_DISABLE": "osc52"}):
            s = Session(str(destination), rows=14, cols=72)
        try:
            if change == "cut":
                clipboard.write_text(f"cut\n{source.as_uri()}\n")
                s.send(b"gP")
                staged = b"Copy staged"
                check(staged in output_after(s, 0, staged), "Oil did not stage the cut before the copy")
                s.send(b"0Dimoved\x1b")
            else:
                s.send(b"/source\rgR0600\r0Dimoved\x1b")
            clipboard.write_text(f"copy\n{(alias / source.name).as_uri()}\n")
            s.send(b"gP0Dicopied\x1b:w\r")
            confirm = b"Apply directory changes?"
            check(confirm in output_after(s, 0, confirm), f"Oil did not stage the copy and {change}")
            s.send(b"y")
            check_file(destination / "copied", b"original", f"Oil copied after the {change}")
            check_file(destination / "moved", b"original", f"Oil did not finish the {change}")
            check(not source.exists(), f"Oil retained the source of the {change}")
            if change == "rename":
                check(stat.S_IMODE((destination / "copied").stat().st_mode) == 0o600,
                      "Oil copied before applying the staged chmod")
        finally:
            finish_quit(s)
    tests_run[0] += 1


def test_clipboard_can_cut_separate_hard_links(tmp):
    root = Path(tmp, "oil-cut-hard-links")
    destination = root / "destination"
    destination.mkdir(parents=True)
    first = root / "first" / "source"
    second = root / "second" / "source"
    first.parent.mkdir()
    second.parent.mkdir()
    first.write_bytes(b"linked")
    os.link(first, second)
    clipboard = root / "clipboard.txt"
    clipboard.write_text(f"cut\n{first.as_uri()}\n{second.as_uri()}\n")
    with patch.dict(os.environ, {"OIL_CLIP_PASTE": "/bin/cat",
                                 "OIL_CLIP_PASTE_ARG": str(clipboard),
                                 "VIMLITE_TERM_DISABLE": "osc52"}):
        s = Session(str(destination), rows=14, cols=72)
    try:
        s.send(b"gP0Disecond-moved\x1bk0Difirst-moved\x1b:w\ry")
        check_file(destination / "first-moved", b"linked", "Oil did not move the first hard link")
        check_file(destination / "second-moved", b"linked", "Oil mistook the second hard link for an alias")
        check(not first.exists() and not second.exists(), "Oil retained hard-link sources")
    finally:
        finish_quit(s)
    tests_run[0] += 1


def test_oil_rejects_recursive_destination(tmp):
    for operation in ("copy", "cut", "internal-copy"):
        root = Path(tmp, f"oil-recursive-destination-{operation}")
        source = root / "source"
        destination = source / "nested" / "destination"
        destination.mkdir(parents=True)
        payload = source / "payload"
        payload.write_bytes(b"preserved")
        alias = root / "alias"
        alias.symlink_to(destination, target_is_directory=True)
        if operation == "internal-copy":
            s = Session(str(root), rows=14, cols=72)
        else:
            clipboard = root / "clipboard.txt"
            clipboard.write_text(f"{operation}\n{source.as_uri()}\n")
            with patch.dict(os.environ, {"OIL_CLIP_PASTE": "/bin/cat",
                                         "OIL_CLIP_PASTE_ARG": str(clipboard),
                                         "VIMLITE_TERM_DISABLE": "osc52"}):
                s = Session(str(alias), rows=14, cols=72)
        try:
            if operation == "internal-copy":
                s.send(f"/source\ry:e {alias}\rp:w\r")
            else:
                s.send(b"gP:w\r")
            confirm = b"Apply directory changes?"
            check(confirm in output_after(s, 0, confirm), f"Oil did not stage the recursive {operation}")
            start = len(s.output)
            s.send(b"y")
            error = b"Could not apply all directory changes"
            check(error in output_after(s, start, error), f"Oil accepted a recursive {operation} into itself")
            check_file(payload, b"preserved", f"Oil disturbed the recursive {operation} source")
            check(not any(destination.iterdir()), f"Oil left a partial recursive {operation} destination")
        finally:
            finish_quit(s)
    tests_run[0] += 1


def test_clipboard_rejects_overlapping_cuts(tmp):
    for ancestor_first in (True, False):
        root = Path(tmp, f"oil-overlapping-cuts-{ancestor_first}")
        destination = root / "destination"
        destination.mkdir(parents=True)
        source = root / "source"
        nested = source / "nested"
        nested.mkdir(parents=True)
        child = nested / "child"
        child.write_bytes(b"preserved")
        alias = root / "alias"
        alias.symlink_to(nested, target_is_directory=True)
        paths = [source.as_uri(), (alias / child.name).as_uri()]
        if not ancestor_first:
            paths.reverse()
        clipboard = root / "clipboard.txt"
        clipboard.write_text("cut\n" + "\n".join(paths) + "\n")
        with patch.dict(os.environ, {"OIL_CLIP_PASTE": "/bin/cat",
                                     "OIL_CLIP_PASTE_ARG": str(clipboard),
                                     "VIMLITE_TERM_DISABLE": "osc52"}):
            s = Session(str(destination), rows=14, cols=72)
        try:
            s.send(b"gP:w\r")
            confirm = b"Apply directory changes?"
            check(confirm in output_after(s, 0, confirm), "Oil did not stage the overlapping cuts")
            start = len(s.output)
            s.send(b"y")
            error = b"Could not apply all directory changes"
            check(error in output_after(s, start, error), "Oil accepted nested cuts")
            check_file(child, b"preserved", "Oil partially applied nested cuts")
            check(not any(destination.iterdir()), "Oil created a destination for nested cuts")
        finally:
            finish_quit(s)
    tests_run[0] += 1


def main():
    if len(sys.argv) > 1:
        rt.EDITOR = sys.argv[1]
    tmp = tempfile.mkdtemp(prefix="vimlite-oil-tests-")
    tests = [
        test_listing_sort_and_selection,
        test_help_overlay,
        test_columns_and_chmod,
        test_metadata_columns_track_listing_origins,
        test_columns_preserve_draft_and_cached_listing,
        test_sort_changes_commit_only_on_successful_reload,
        test_failed_entry_stat_preserves_listing,
        test_local_and_ssh_listing_order,
        test_ssh_listing_rejects_malformed_responses,
        test_ssh_directory_and_symlink_semantics,
        test_sftp_uses_literal_paths,
        test_ssh_remote_creation_is_exclusive,
        test_ssh_uploads_use_exact_destinations,
        test_ssh_staged_directory_upload,
        test_ssh_readonly_copy_with_equivalent_ports,
        test_staged_create_rename_copy_delete,
        test_staged_destination_collisions,
        test_duplicate_staged_destination_applies_nothing,
        test_staged_sources_reject_replacement,
        test_staged_copy_uses_source_before_rename,
        test_removing_blank_line_retains_entry_origin,
        test_recursive_copy_and_delete,
        test_failed_clipboard_cut_keeps_source,
        test_external_clipboard_copy_payload,
        test_remote_oil_rejects_local_clipboard,
        test_external_clipboard_stages_atomically,
        test_clipboard_packed_sources_survive_rollback_and_undo,
        test_clipboard_accepts_long_encoded_uri,
        test_clipboard_cut_follows_edited_rows_and_undo,
        test_duplicate_staged_cut_applies_nothing,
        test_cut_competes_with_listed_change,
        test_clipboard_copy_uses_source_before_cut_or_rename,
        test_clipboard_can_cut_separate_hard_links,
        test_oil_rejects_recursive_destination,
        test_clipboard_rejects_overlapping_cuts,
        test_ssh_root_has_no_parent,
        test_s3_metadata_and_transfer_safety,
        test_s3_sort_retains_object_and_distinguishes_missing_metadata,
        test_s3_copy_rejects_uncertain_destinations,
        test_s3_create_rejects_late_path_collisions,
        test_s3_listing_streams_pages,
        test_s3_long_listing_name_remains_usable,
        test_s3_staged_prefix_identity,
        test_quickfix_full_list,
        test_split_tabs_and_float,
        test_trash_delete,
        test_trash_refresh_is_transactional,
        test_local_directory_preview_escapes_names_and_rejects_missing,
        test_preview_scroll_and_reload,
        test_remote_preview_rejects_malformed_records,
        test_remote_preview_capture_limits,
        test_trash_local_preflight_and_long_names,
        test_trash_local_rejects_unsafe_roots,
        test_trash_local_metadata_paths,
        test_local_copy_failure_is_atomic,
        test_local_copy_with_long_parent,
    ]
    for test in tests:
        try:
            test(tmp)
            print("ok   " + test.__name__)
        except AssertionError as exc:
            failures.append((test.__name__, str(exc)))
            print("FAIL %s: %s" % (test.__name__, exc))
    print("\n%d Oil session tests run, %d failed" % (tests_run[0], len(failures)))
    for name, message in failures:
        print("  %s: %s" % (name, message))
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
