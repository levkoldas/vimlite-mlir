#!/usr/bin/env python3
"""PTY regressions for regex substitute, folds, :normal and paired objects."""

import os
import shlex
import sys
import tempfile
import time
from pathlib import Path
from urllib.parse import quote
from unittest.mock import patch

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run_tests as rt


def session_with(text, rows=10, cols=60):
    path = os.path.join(tempfile.mkdtemp(), "feature.txt")
    rt.write_file(path, text)
    return rt.Session(path, rows, cols), path


def replay(session, keys):
    session.output.clear()
    session.send(keys)
    time.sleep(0.25)
    session.drain(0.15)


def test_numeric_substitute_ranges():
    for command, expected in [
        (b":1,2s/a/b/g\r", b"bb\nbb\naa\n"),
        (b":2s/a/b/\r", b"aa\nba\naa\n"),
        (b":%s/a/b/g\r", b"bb\nbb\nbb\n"),
        (b":1,$s/a/b/g\r", b"bb\nbb\nbb\n"),
    ]:
        session, path = session_with(b"aa\naa\naa\n")
        replay(session, command)
        session.send(b":w\r")
        time.sleep(0.25)
        session.drain(0.15)
        rt.check_file(path, expected, "numeric substitute " + repr(command))
        rt.finish_quit(session)


def test_ranged_sort_and_undo():
    original = b"TOP\nzulu\n\nbeta\nalpha\0z\nalpha\0a\nbottom"
    ascending = b"TOP\n\nalpha\0a\nalpha\0z\nbeta\nzulu\nbottom"
    descending = b"TOP\nzulu\nbottom\nbeta\nalpha\0z\nalpha\0a\n"
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp, "ranged-sort.txt")
        path.write_bytes(original)
        session = rt.Session(str(path), 10, 72)
        try:
            session.send(b":2 , 6 sort\r:w\r")
            rt.check_file(path, ascending, "sort must preserve bytes outside its range")
            session.send(b"u:w\r")
            rt.check_file(path, original, "sort must undo in one step")
            session.send(b"\x12:w\r")
            rt.check_file(path, ascending, "redo must restore sorted lines and their index")
            session.send(b":2\r:.,$sort!\r:w\r")
            rt.check_file(path, descending, "reverse sort of a dot-to-end range")
            session.send(b":sort!\r:w\r")
            rt.check_file(path, b"zulu\nbottom\nbeta\nalpha\0z\nalpha\0a\nTOP\n",
                          "whole-buffer reverse sort after a ranged sort")
        finally:
            rt.finish_quit(session)

        path.write_bytes(b"a\nb\nz")
        other = Path(tmp, "after-sort.txt")
        other.write_bytes(b"after sort")
        session = rt.Session(str(path), 10, 72)
        try:
            session.send(b":sort!\r:w\r")
            rt.check_file(path, b"z\nb\na", "sort must preserve an unterminated final line")
            session.output.clear()
            session.send(f":sort!\r:e {other}\r")
            rt.check(b"after sort" in session.output, "sorting an already sorted file made it dirty")
        finally:
            rt.finish_quit(session)


def test_sort_ignore_case_keeps_ties_stable():
    original = b"outside\nbanana\nAPPLE\n\napple\nBANANA\nApple\n\nlast"
    ascending = b"outside\n\n\nAPPLE\napple\nApple\nbanana\nBANANA\nlast"
    descending = b"outside\nbanana\nBANANA\nAPPLE\napple\nApple\n\n\nlast"
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp, "case-sort.txt")
        path.write_bytes(original)
        session = rt.Session(str(path))
        try:
            session.send(b":2,8sort i \r:w\r")
            rt.check_file(path, ascending, "ignore-case sort reordered ties or lost blank rows")
            session.send(b":2,8sort! i\r:w\r")
            rt.check_file(path, descending, "reverse ignore-case sort reordered ties")
            session.send(b":2,8sort! i\ru:w\r")
            rt.check_file(path, ascending, "already ordered ignore-case sort replaced undo")
            session.output.clear()
            session.send(b":2,8sort! ix\r")
            rt.check(b"Usage: sort[!] [i|n|x]" in session.output, "sort did not reject an unknown flag")
            session.send(b":w\r")
            rt.check_file(path, ascending, "sort with an unknown flag edited the file")
        finally:
            rt.finish_quit(session)


def test_sort_decimal_preserves_ties_and_ranges():
    rows = [
        b"ten 10 and 0", b"positive 0002", b"negative -12", b"without digits",
        b"larger 900000000000000000002", b"zero -000", b"another unnumbered",
        b"smaller 900000000000000000001", b"two 2", b"second negative -2",
        b"floor -900000000000000000000", b"other zero 0",
    ]
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp, "decimal-sort.txt")
        original = b"\n".join([b"outside 30", *rows, b"outside -30"])
        path.write_bytes(original)
        session = rt.Session(str(path))
        try:
            ascending = [3, 6, 10, 2, 9, 5, 11, 1, 8, 0, 7, 4]
            descending = [4, 7, 0, 1, 8, 5, 11, 9, 2, 10, 3, 6]
            for command, order in [(b":2,13sort n\r", ascending), (b":2,13sort! n\r", descending)]:
                session.send(command + b":w\r")
                expected = b"\n".join([b"outside 30", *(rows[i] for i in order), b"outside -30"])
                rt.check_file(path, expected, "decimal sort changed ties, scope, or number order")
            session.send(b":2,13sort! n\ru:w\r")
            expected = b"\n".join([b"outside 30", *(rows[i] for i in ascending), b"outside -30"])
            rt.check_file(path, expected, "an already ordered decimal sort replaced undo")
        finally:
            rt.finish_quit(session)


def test_sort_hex_matches_signed_keys_and_keeps_ties():
    rows = [b"0xF z", b"1a t", b"0X0001 q", b"-0xa v", b"-FF w", b"0x z",
            b"? z", b"0 q", b"0xg t", b"-0X00 z", b" ABC q", b"00a s", b"A z",
            b"7" + b"F" * 130 + b" t", b"-0X8" + b"0" * 130 + b" z"]

    def document(order):
        return b"\n".join([b"keep top", *(rows[i] for i in order), b"keep bottom"])

    original = document(range(len(rows)))
    ascending = document([6, 14, 4, 3, 5, 7, 8, 9, 2, 11, 12, 0, 1, 10, 13])
    descending = document([13, 10, 1, 0, 11, 12, 2, 5, 7, 8, 9, 3, 4, 14, 6])
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp, "hex-sort.txt")
        path.write_bytes(original)
        session = rt.Session(str(path))
        try:
            for command, expected in ((b":2,16sort x\r", ascending), (b":2,16sort! x\r", descending)):
                session.send(command + b":w\r")
                rt.check_file(path, expected, "hex sort lost sign, prefix, ties, or range")
            session.send(b"u:w\r")
            rt.check_file(path, ascending, "hex sort did not undo as one edit")
        finally:
            rt.finish_quit(session)


def test_invalid_sort_stops_macro_and_preserves_binary_order():
    prefix = b"p" * 96 + b"\0"
    rows = [prefix + b"\xff", prefix + b"\x7f", prefix + b"\x80", prefix]
    original = b"\n".join(rows) + b"\n"
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp, "sort-replay.txt")
        path.write_bytes(original)
        session = rt.Session(str(path))
        try:
            for command in (b":sort invalid\r", b":1,3sort invalid\r"):
                session.send(b"qa" + command + b"xq:e!\r")
                session.output.clear()
                session.send(b"@a")
                rt.check(b"Usage: sort" in session.output and b"macro played" not in session.output,
                         "the sort error was replaced by a macro success message")
                session.send(b":w\r")
                rt.check_file(path, original, "a command after the failed sort changed the text")
            session.send(b":sort\r:w\r")
            expected = b"\n".join(rows[i] for i in (3, 1, 2, 0)) + b"\n"
            rt.check_file(path, expected, "byte sorting broke unsigned, NUL, or prefix ordering")
        finally:
            rt.finish_quit(session)


def test_read_inserts_one_normalized_block():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        target = root / "target.txt"
        source = root / "source.txt"
        empty = root / "empty.txt"
        fifo = root / "fifo"
        content = b"x" * 65535
        source.write_bytes(content + b"\r\nlast")
        empty.touch()
        os.mkfifo(fifo)
        target.write_bytes(b"head\ntail")
        session = rt.Session(str(target), 10, 72)
        try:
            session.send(f":read {source}\r")
            rt.cursor_is(session, 2, 1, "cursor must point to the first imported line")
            session.send(b":w\r")
            rt.check_file(target, b"head\n" + content + b"\nlast\ntail",
                          "normalize CRLF across a read boundary and separate the next line")
            session.send(f":read {empty}\r")
            rt.cursor_is(session, 2, 1, "empty :read must not move the cursor")
            for path in (root, fifo, root / "missing"):
                session.output.clear()
                session.send(f":r {path}\r")
                rt.check(b"Could not open file" in session.output, f":read did not reject {path}")
                rt.cursor_is(session, 2, 1, "failed :read must not move the cursor")
            session.send(b"u:w\r")
            rt.check_file(target, b"head\ntail", "empty or failed :read replaced the undo snapshot")
            session.send(f"G:read {source}\r:w\r")
            rt.check_file(target, b"head\ntail\n" + content + b"\nlast",
                          "append to an unterminated line with exactly one separator")
        finally:
            rt.finish_quit(session)

        target.write_bytes(b"")
        source.write_bytes(b"only")
        session = rt.Session(str(target))
        try:
            session.send(f":r {source}\r:w\r")
            rt.check_file(target, b"only", "reading into an empty buffer must not add a blank line")
        finally:
            rt.finish_quit(session)


def test_read_address_and_default_file():
    with tempfile.TemporaryDirectory() as tmp:
        target = Path(tmp) / "target.txt"
        source = Path(tmp) / "source.txt"
        target.write_bytes(b"head\ntail")
        source.write_bytes(b"  imported")
        s = rt.Session(str(target), 10, 72)
        try:
            s.send(f":0r {source}\r")
            rt.cursor_is(s, 1, 3, "zero address inserts above line one at the first nonblank")
            s.send(f"G:2read {source}\r")
            rt.cursor_is(s, 3, 3, "read inserts below its address, not the cursor")
            s.send(b":$read\r")
            rt.cursor_is(s, 5, 1, "omitted path reads the on-disk buffer file")
            s.output.clear()
            s.send(f":999read {source}\r")
            rt.check(b"Invalid line range" in s.output, "read accepted an out-of-range address")
            s.send(b"u:w\r")
            rt.check_file(target, b"  imported\nhead\n  imported\ntail",
                          "one undo removes the entire read")
            s.send(b"\x12:w\r")
            rt.check_file(target, b"  imported\nhead\n  imported\ntail\nhead\ntail",
                          "redo restores the read from disk")
        finally:
            rt.finish_quit(s)


def test_save_guards_dangling_symlink_changes():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        path = root / "document.txt"
        destination = root / "destination.txt"
        for existing_link in (False, True):
            if existing_link:
                path.symlink_to("previously-missing.txt")
            session = rt.Session(str(path))
            try:
                session.send(b"ipayload\x1b")
                replacement = root / "replacement"
                replacement.symlink_to(destination.name)
                replacement.replace(path)
                session.output.clear()
                session.send(b":w\r")
                rt.check(b"File changed on disk" in session.output,
                         "unforced save did not detect a new or replaced dangling symlink")
                rt.check(not destination.exists(), "unforced save followed a changed link")
                session.send(b":w!\rA+\x1b:w\r")
                rt.check_file(destination, b"payload+", "forced save did not refresh the file stamp")
                rt.check(path.readlink() == Path(destination.name), "save replaced the symlink")
            finally:
                rt.finish_quit(session)
            path.unlink()
            destination.unlink()

        intermediate = root / "intermediate"
        path.symlink_to(intermediate.name)
        intermediate.symlink_to(destination.name)
        session = rt.Session(str(path))
        try:
            session.send(b"iunchanged link\x1b:w\r")
            rt.check_file(destination, b"unchanged link", "an unchanged dangling link was refused")
        finally:
            rt.finish_quit(session)


def test_save_guards_redirected_dangling_target():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        path = root / "document.txt"
        intermediate = root / "intermediate"
        target = root / "target.txt"
        new_parent = root / "new-parent"
        new_parent.mkdir()
        path.symlink_to(intermediate.name)
        intermediate.symlink_to(target.name)
        session = rt.Session(str(path))
        try:
            session.send(b"ipayload\x1b")
            for redirect in (Path("other.txt"), Path("new-parent") / target.name):
                replacement = root / "replacement"
                replacement.symlink_to(redirect)
                replacement.replace(intermediate)
                session.output.clear()
                session.send(b":w\r")
                rt.check(b"File changed on disk" in session.output,
                         "a redirect behind an unchanged dangling link was not detected")
                rt.check(not (root / redirect).exists(), "unforced save followed the redirect")
            session.send(b":w!\r")
            rt.check_file(new_parent / target.name, b"payload", "forced save did not follow the redirect")
            rt.check(not target.exists(), "forced save also created the original target")
        finally:
            rt.finish_quit(session)


def test_save_guards_unobserved_dangling_parent():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        path = root / "document.txt"
        target = Path("missing-parent") / "new.txt"
        path.symlink_to(target)
        session = rt.Session(str(path))
        try:
            session.send(b"ipayload\x1b:w\r")
            rt.check(b"Could not write file" in session.output,
                     "a parent that was always missing was reported as changed")
            (root / target.parent).mkdir()
            session.output.clear()
            session.send(b":w\r")
            rt.check(b"File changed on disk" in session.output,
                     "save trusted a dangling target's newly reachable parent")
            rt.check(not path.exists(), "unforced save created the dangling target")
            session.send(b":w!\r")
            rt.check_file(root / target, b"payload", "forced save lost the pending edits")
            rt.check(path.readlink() == target, "forced save replaced the dangling link")
        finally:
            rt.finish_quit(session)


def test_save_guards_redirected_new_file_parent():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        original = root / "original-dir"
        redirected = root / "redirected-dir"
        original.mkdir()
        redirected.mkdir()
        parent = root / "parent"
        parent.symlink_to(original.name)
        target = parent / "new.txt"
        session = rt.Session(str(target))
        try:
            session.send(b"iunsaved\x1b")
            parent.unlink()
            session.output.clear()
            session.send(b":w\r")
            rt.check(b"File changed on disk" in session.output,
                     "save did not detect a vanished parent of an absent file")
            parent.write_bytes(b"not a directory")
            session.output.clear()
            session.send(b":w\r")
            rt.check(b"File changed on disk" in session.output,
                     "save did not detect the parent being replaced by a file")
            rt.check_file(parent, b"not a directory", "a failed save rewrote the parent")
            replacement = root / "replacement"
            replacement.symlink_to(redirected.name)
            replacement.replace(parent)
            session.output.clear()
            session.send(b":w\r")
            rt.check(b"File changed on disk" in session.output,
                     "save did not detect a redirected parent of an absent file")
            session.send(b":q\r")
            rt.check(b"No write since last change" in session.output,
                     "rejected save marked the pending edit clean")
            rt.check(not target.exists() and not (original / target.name).exists(),
                     "unforced save created a file after its parent was redirected")
            session.send(b":w!\rA!\x1b:w\r")
            rt.check_file(redirected / target.name, b"unsaved!",
                          "forced save and subsequent ordinary write did not use the new parent")
        finally:
            rt.finish_quit(session)


def test_new_file_write_resolves_exact_path():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        path = root / "document.txt"
        actual = root / "actual"
        (actual / "nested").mkdir(parents=True)
        (root / "bridge").symlink_to("actual/nested")
        path.symlink_to("bridge/../new.txt")
        session = rt.Session(str(path))
        try:
            session.send(b"ipayload\x1b")
            session.output.clear()
            session.send(f":w! {root}/missing/\r")
            rt.check(b"Could not write file" in session.output,
                     "write ignored the trailing slash of a missing directory")
            rt.check(not (root / "missing").exists(),
                     "write created a regular file for a directory path")
            session.send(b":w\r")
            rt.check_file(actual / "new.txt", b"payload",
                          "save did not resolve .. after following a parent symlink")
            rt.check(not (root / "new.txt").exists(), "save lexically collapsed ..")
        finally:
            rt.finish_quit(session)


def test_write_through_alias_saves_new_buffer():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        parent = root / "actual"
        parent.mkdir()
        alias = root / "alias"
        alias.symlink_to(parent.name)
        path = parent / "document.txt"
        session = rt.Session(str(path))
        try:
            session.send(f"ipayload\x1b:w {alias / path.name}\rA!\x1b:w\r")
            rt.check_file(path, b"payload!", "writing a new file through an alias left a stale disk stamp")
        finally:
            rt.finish_quit(session)


def test_write_and_saveas_through_dangling_aliases():
    for save_as in (False, True):
        with tempfile.TemporaryDirectory() as tmp:
            target = Path(tmp, "new.txt")
            link = Path(tmp, "link.txt")
            link.symlink_to(target.name)
            source, destination = (link, target) if save_as else (target, link)
            command = "saveas" if save_as else "w"
            session = rt.Session(str(source))
            try:
                session.send(f"ipayload\x1b:{command} {destination}\r")
                rt.check_file(target, b"payload", f":{command} refused the current new file's alias")
                rt.check(link.readlink() == Path(target.name), f":{command} replaced the alias")
                if save_as:
                    link.unlink()
                session.send(b"A!\x1b:w\r")
                rt.check_file(target, b"payload!", f":{command} did not adopt or refresh the saved path")
            finally:
                rt.finish_quit(session)


def test_explicit_write_guards_changed_dangling_buffer_name():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        target = root / "new.txt"
        link = root / "link.txt"
        link.symlink_to(target.name)
        session = rt.Session(str(link))
        try:
            session.send(b"ipayload\x1b")
            replacement = root / "replacement"
            replacement.symlink_to(f"./{target.name}")
            replacement.replace(link)
            session.output.clear()
            session.send(f":w {target}\r")
            rt.check(b"File changed on disk" in session.output,
                     "an explicit alias skipped validation of the buffer's replaced link")
            rt.check(not target.exists(), "an unforced alias write created the changed link's target")
            session.send(f":w! {target}\rA!\x1b:w\r")
            rt.check_file(target, b"payload!", "forced alias write did not preserve edits and refresh the stamp")
        finally:
            rt.finish_quit(session)


def test_new_file_write_protects_other_buffer_aliases():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        source = root / "source.txt"
        source.write_bytes(b"source")
        claimed = root / "claimed.txt"
        alias = root / "alias.txt"
        alias.symlink_to(claimed.name)
        session = rt.Session(str(source))
        try:
            session.send(f":set hidden\ri+\x1b:e {claimed}\r:buffer 1\r")
            session.output.clear()
            session.send(f":saveas! {root}/./{claimed.name}\r")
            rt.check(b"File is open in another buffer" in session.output,
                     "save-as adopted a different spelling of another buffer's missing file")
            rt.check(not claimed.exists(), "save-as created another buffer's missing file")
            session.send(b":w\r")
            rt.check_file(source, b"+source", "rejected save-as changed the buffer's name")

            source.unlink()
            source.symlink_to(alias.name)
            session.output.clear()
            session.send(b"A!\x1b:w!\r")
            rt.check(b"File is open in another buffer" in session.output,
                     "forced write followed a new dangling link into another buffer's missing file")
            rt.check(not claimed.exists(), "forced write created another buffer's missing file")
            session.send(b":bdelete 2\r:w!\r")
            rt.check_file(claimed, b"+source!", "rejected forced write lost the pending edit")
        finally:
            rt.finish_quit(session)


def test_save_refuses_inode_claimed_by_retargeted_buffer():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        original = root / "original.txt"
        other = root / "other.txt"
        alias = root / "alias.txt"
        original.write_bytes(b"original")
        other.write_bytes(b"other")
        alias.symlink_to(other.name)
        session = rt.Session(str(original))
        try:
            session.send(f":set hidden\ri+\x1b:e {alias}\r:buffer 1\r")
            replacement = root / "replacement"
            replacement.symlink_to(original.name)
            replacement.replace(alias)
            session.output.clear()
            session.send(b":w\r")
            rt.check(b"File is open in another buffer" in session.output,
                     "ordinary write ignored another buffer's retargeted name")
            rt.check_file(original, b"original", "ordinary write overwrote a shared inode")
            session.send(b":bdelete 2\r:w\r")
            rt.check_file(original, b"+original", "write did not recover after the other buffer closed")
        finally:
            rt.finish_quit(session)


def test_save_refuses_missing_target_claimed_by_retargeted_buffer():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        source = root / "source.txt"
        source.write_bytes(b"source")
        destination = root / "destination"
        destination.mkdir()
        redirected = root / "redirected"
        redirected.mkdir()
        alias = root / "alias"
        alias.symlink_to(destination.name)
        target = destination / "new.txt"
        session = rt.Session(str(source))
        try:
            session.send(f":set hidden\ri+\x1b:e {alias / target.name}\riother\x1b:buffer 1\r")
            replacement = root / "replacement"
            replacement.symlink_to(redirected.name)
            replacement.replace(alias)
            session.output.clear()
            session.send(f":saveas! {target}\r")
            rt.check(b"File is open in another buffer" in session.output,
                     "save-as ignored another buffer's original missing destination")
            rt.check(not target.exists(), "save-as created another buffer's missing file")
            session.send(b":w\r")
            rt.check_file(source, b"+source", "rejected save-as changed the active buffer name")
            session.send(f":bdelete! 2\r:saveas {target}\rA!\x1b:w\r")
            rt.check_file(target, b"+source!", "closing the other buffer did not release the destination")
        finally:
            rt.finish_quit(session)


def test_open_missing_directory_path_preserves_live_buffer():
    with tempfile.TemporaryDirectory() as tmp:
        source = Path(tmp, "source.txt")
        source.write_bytes(b"source")
        missing = Path(tmp, "missing")
        session = rt.Session(str(source))
        try:
            session.send(b":set hidden\ri+\x1b")
            session.output.clear()
            session.send(f":edit {missing}/\r")
            rt.check(b"Could not open file" in session.output,
                     "edit treated a missing directory path as a new text file")
            session.send(b":w\r")
            rt.check_file(source, b"+source", "failed directory open lost the pending edit")
            rt.check(not missing.exists(), "failed directory open created a file")
        finally:
            rt.finish_quit(session)


def test_reload_discards_edits_to_unsaved_new_file():
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp, "not-yet-saved.txt")
        session = rt.Session(str(path))
        try:
            session.send(b"iunsaved edits\x1b")
            session.output.clear()
            session.send(b":e!\r")
            rt.check(b"Could not open file" not in session.output,
                     "a new file was treated as an existing file lost from disk")
            rt.check(not path.exists(), "reload unexpectedly created the file")
            session.send(b"u:w\r")
            rt.check_file(path, b"", "reload did not discard the text and undo state")
        finally:
            rt.finish_quit(session)


def test_global_action_and_range_are_validated():
    original = b"drop zero\ndrop one\nkeep middle\ndrop two\ndrop three\n"
    expected = b"drop zero\nkeep middle\ndrop three\n"
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp, "global.txt")
        path.write_bytes(original)
        session = rt.Session(str(path), 10, 76)
        try:
            for command, message in (
                (b":g/drop/p\r", b"Use :g/pattern/d"),
                (b":g/drop/\r", b"Use :g/pattern/d"),
                (b":4,2join\r", b"Invalid line range"),
                (b":18446744073709551617,2d\r", b"Invalid line range"),
            ):
                session.output.clear()
                session.send(command)
                rt.check(message in session.output, f"{command!r} was not rejected")
            session.send(b":1,2delete-extra\r:w\r")
            rt.check_file(path, original, "unsupported Ex commands must not delete lines")
            session.send(b":2,4g/drop/delete\r:w\r")
            rt.check_file(path, expected, "global delete must stay inside its range")
            session.send(b"u:w\r")
            rt.check_file(path, original, "all global deletions must undo together")
            session.send(b"\x12:w\r")
            rt.check_file(path, expected, "redo must reapply all global deletions")
        finally:
            rt.finish_quit(session)


def test_long_command_keeps_previous_status():
    with patch.dict(os.environ, {"VIMLITE_TERM_CAPS": "paste"}):
        session = rt.Session(rows=10, cols=100)
    try:
        session.send(b":pwd\r")
        cwd = os.fsencode(os.getcwd())
        rt.check(cwd in session.output, ":pwd did not publish the working directory")
        session.send(b":\x1b[200~" + b"x" * 4095 + b"\x1b[201~")
        session.output.clear()
        session.send(b"\x1b")
        rt.check(cwd in session.output, "abandoning a long command corrupted the status message")
    finally:
        rt.finish_quit(session)


def test_join_range_preserves_boundaries_and_history():
    original = b"lead\nAlpha \n\tbeta\n  )\ntail\n"
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp, "join.txt")
        path.write_bytes(original)
        session = rt.Session(str(path), 12, 80)
        try:
            session.send(b":2,4join\r:w\r")
            rt.check_file(path, b"lead\nAlpha beta)\ntail\n",
                          "ranged join doubled spaces, joined the wrong rows, or lost the final LF")
            session.send(b":2,2join\r")
            session.send(b"u:w\r")
            rt.check_file(path, original, "single-address join replaced the previous undo")
            session.send(b":2,4join!\r:w\r")
            rt.check_file(path, b"lead\nAlpha \tbeta  )\ntail\n",
                          "bang join must only remove the selected separators")
            session.send(b"u\x12:w\r")
            rt.check_file(path, b"lead\nAlpha \tbeta  )\ntail\n", "redo lost part of a raw join")
        finally:
            rt.finish_quit(session)

        path.write_bytes(b"only\n")
        session = rt.Session(str(path), 10, 72)
        try:
            session.send(b"99J:w\r")
            rt.check_file(path, b"only\n", "join treated the final newline as another editable line")
        finally:
            rt.finish_quit(session)


def test_named_register_growth_and_linewise_put():
    big = b"x" * 6000
    cases = (
        (big + b"\nmarker\nend\n", b'j"byygg"ayyG"bp"ap',
         big + b"\nmarker\nend\nmarker\n" + big + b"\n"),
        (b"one\ntwo\nlast", b'"ayyGp', b"one\ntwo\nlast\none"),
        (b"one\n\nthree\n", b"jyyjP", b"one\n\n\nthree\n"),
        (b"first\nlast", b"GddP", b"last\nfirst"),
    )
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp, "registers.txt")
        for original, keys, expected in cases:
            path.write_bytes(original)
            session = rt.Session(str(path), 10, 72)
            try:
                session.send(keys + b":w\r")
                rt.check_file(path, expected, f"registers using {keys!r}")
            finally:
                rt.finish_quit(session)


def test_visual_unicode_and_linewise_change():
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp, "visual.txt")
        cases = (
            ("界\nAB", b"vyjp", "界\nA界B"),
            ("first\né界Z\nlast\n", b"jVd", "first\nlast\n"),
            ("one\ntwo\nthree\nfour\n", b"j2ccX\x1b", "one\nX\nfour\n"),
            ("one\ntwo\nthree\nfour\n", b"j2ccX\x1bu", "one\ntwo\nthree\nfour\n"),
        )
        for original, keys, expected in cases:
            path.write_text(original)
            session = rt.Session(str(path), 10, 72)
            try:
                session.send(keys + b":w\r")
                rt.check_file(path, expected.encode(), f"selection using {keys!r}")
            finally:
                rt.finish_quit(session)


def test_oil_rejects_untracked_text_imports():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        source = root / "source.txt"
        source.write_text("untracked-name\n")
        folder = root / "directory"
        folder.mkdir()
        (folder / "keep-me").touch()
        session = rt.Session(str(source), 12, 80)
        try:
            session.send(f"yy:Oil {folder}\r")
            session.output.clear()
            session.send(b"P")
            rt.check(b"Use Oil p to paste entries" in session.output,
                     "text put bypassed Oil's origin tracking")
            session.output.clear()
            session.send(f":read {source}\r")
            rt.check(b"Oil does not support :read" in session.output,
                     ":read bypassed Oil's origin tracking")
            rt.check(b"keep-me" in session.output and b"untracked-name" not in session.output,
                     "Oil showed untracked text as a directory entry")
        finally:
            session.send(b":qa!\r")
            rt.check(session.close() == 0, "Oil session did not exit cleanly")


def test_normal_replays_keys():
    session, path = session_with(b"one two three\n")
    replay(session, b":normal dw\r")
    session.send(b":w\r")
    time.sleep(0.25)
    session.drain(0.15)
    rt.check_file(path, b"two three\n", ":normal dw")
    rt.finish_quit(session)


def test_fold_hides_closed_lines():
    session, _ = session_with(b"head\n  a\n  b\ntail\nend\n", rows=4)
    try:
        replay(session, b"3zf")
        output = bytes(session.output)
        rt.check(b"head" in output and b"+-- fold" in output and b"tail" in output
                 and b"  a" not in output and b"  b" not in output,
                 "closed fold left screen rows between its header and the next line")
        replay(session, b"j")
        rt.cursor_is(session, 2, 1, "j skipped the closed fold body")
        replay(session, b"k")
        rt.cursor_is(session, 1, 1, "k returned to the fold header")
        replay(session, b"zo")
        rt.check(b"  a" in session.output, "zo did not reopen the fold")
    finally:
        rt.finish_quit(session)


def test_fold_absolute_line_operators_include_hidden_endpoints():
    text = b"above\nouter\ninner\nsecret\nfold-tail\nbelow\nend\n"
    cases = ((b"ggd4G", b"below\nend\n"), (b"6Gd4gg", b"above\nend\n"))
    for keys, expected in cases:
        session, path = session_with(text)
        try:
            session.send(b"3G2zf2G4zf" + keys + b":w\r")
            rt.check_file(path, expected, "the linewise motion cut through a closed fold")
            replay(session, b"u")
            rt.check(b"+-- fold" in session.output and b"secret" not in session.output,
                     "undo did not restore the original closed fold")
        finally:
            rt.finish_quit(session)


def test_fold_nested_manual_toggle():
    session, _ = session_with(b"outer\ninner\nhidden-one\nhidden-two\nouter-tail\npost\n")
    try:
        replay(session, b"j3zfgg5zf")
        rt.check(b"inner" not in session.output, "outer fold did not hide its closed child")
        replay(session, b"zo")
        rt.check(b"inner" in session.output and b"outer-tail" in session.output
                 and b"hidden-one" not in session.output,
                 "opening the parent incorrectly changed its child's state")
        replay(session, b"jzc")
        rt.cursor_is(session, 1, 1, "zc on a closed child did not close and land on its parent")
        replay(session, b"zojzo")
        rt.check(b"hidden-one" in session.output and b"hidden-two" in session.output,
                 "zo did not open the child after opening its parent")
    finally:
        rt.finish_quit(session)


def test_fold_delete_preserves_or_removes_descendants():
    text = b"outer\ninner\nhidden-one\nhidden-two\nouter-tail\npeer\npeer-body\npost\n"
    for key, reveals_child in ((b"zd", False), (b"zD", True)):
        session, path = session_with(text, rows=12)
        try:
            replay(session, b"j3zfgg5zf6G2zfgg" + key)
            rt.check(b"inner" in session.output and b"peer-body" not in session.output,
                     "fold deletion left the outer fold closed or modified a sibling")
            rt.check((b"hidden-one" in session.output) == reveals_child,
                     "fold deletion used the wrong descendant policy")
            replay(session, b"zM")
            rt.check(b"inner" in session.output, "deleted outer fold was only opened")
            session.send(b":w\r")
            rt.check_file(path, text, "deleting a fold must not delete its text")
        finally:
            rt.finish_quit(session)


def test_fold_rejects_crossing_after_unbalanced_tree_recovery():
    text = (b"root\n  outer\n        singleton\n    branch\n      leaf-head\n"
            b"      leaf-body\n  outer-tail\nnext\n  peer\n  peer-body\nend\n")
    session, _ = session_with(text, rows=14)
    try:
        replay(session, b"zXzM/leaf-head\r")
        rt.cursor_is(session, 5, 7, "the hidden leaf header did not reveal its ancestors")
        rt.check(b"singleton" in session.output and b"leaf-body" not in session.output
                 and b"peer-body" not in session.output,
                 "recovery after an irregular dedent lost the leaf or opened a sibling")
        replay(session, b"4G5zf")
        rt.check(b"Folds cannot overlap without nesting" in session.output
                 and b"leaf-body" not in session.output,
                 "crossing creation changed the recovered fold tree")
        replay(session, b"zDzM2Gzo")
        rt.check(b"leaf-body" in session.output and b"outer-tail" in session.output
                 and b"peer-body" not in session.output,
                 "recursive deletion did not stop at the recovered branch boundary")
    finally:
        rt.finish_quit(session)


def test_fold_splice_coalesces_identical_ranges():
    session, _ = session_with(b"header\nstill-a\nstill-b\ncut-a\ncut-b\ncut-c\nsuffix\n")
    try:
        replay(session, b"4zfzo6zf:4,6delete\rgg")
        rt.check(b"still-b" not in session.output and b"suffix" in session.output,
                 "the surviving fold did not retain its closed state")
        replay(session, b"zo")
        rt.check(b"still-b" in session.output and b"+-- fold" not in session.output,
                 "a line splice left identical stacked folds")
        replay(session, b"u")
        rt.check(b"cut-c" not in session.output and b"+-- fold" in session.output,
                 "undo did not restore the pre-splice fold geometry")
    finally:
        rt.finish_quit(session)


def test_fold_visual_linewise_put_keeps_suffix_header():
    original = b"put-row\nprefix-cut\n\nheader\nsecret-body\noutside\n"
    edited = b"put-row\nprefix-cu\nput-row\nput-row\nheader\nsecret-body\noutside\n"
    session, path = session_with(original)
    try:
        replay(session, b"yy4G2zf")
        replay(session, b"2G$vj2p")
        rt.check(b"+-- fold" in session.output and b"secret-body" not in session.output,
                 "a put ending in LF discarded the surviving suffix fold")
        replay(session, b"5G0j")
        rt.cursor_is(session, 6, 1, "j did not skip the shifted suffix fold")
        replay(session, b"u")
        rt.check(b"+-- fold" in session.output and b"secret-body" not in session.output,
                 "undo did not restore the closed suffix fold")
        replay(session, b"\x125G0jk")
        rt.cursor_is(session, 5, 1, "redo did not restore the shifted closed header")
        session.send(b":w\r")
        rt.check_file(path, edited, "the visual put did not preserve the suffix text")
    finally:
        rt.finish_quit(session)


def test_fold_multiline_substitute_preserves_nested_ranges():
    text = b"x x above\nouter\nchild\nsecret\nx end-of-fold\nx below\nafter\n"
    session, _ = session_with(text, rows=12)
    try:
        replay(session, b"3G2zf2G4zf:%s/x/&\\rcontinued/g\r")
        replay(session, b"gg3j")
        rt.cursor_is(session, 4, 1, "inserted rows above the fold misplaced its header")
        rt.check(b"outer" in session.output and b"continued below" in session.output
                 and b"child" not in session.output and b"continued end-of-fold" not in session.output,
                 "substitution dropped the fold or exposed a split fragment inside it")
        replay(session, b"u")
        rt.cursor_is(session, 2, 1, "undo did not restore the original fold position")
        rt.check(b"x x above" in session.output and b"secret" not in session.output,
                 "undo did not restore the original text and fold")
        replay(session, b"\x12zo")
        rt.check(b"child" in session.output and b"continued end-of-fold" in session.output
                 and b"secret" not in session.output,
                 "redo lost the remapped fold or opening the parent opened the child")
    finally:
        rt.finish_quit(session)


def test_fold_multiline_substitute_keeps_eof_sentinel_visible():
    session, _ = session_with(b"header\nsecret")
    try:
        replay(session, b"2zf:2s/$/\\r/\rj")
        rt.cursor_is(session, 2, 1, "the expanded fold hid the new EOF sentinel")
        rt.check(b"+-- fold" in session.output and b"secret" not in session.output,
                 "splitting the last row discarded its fold")
    finally:
        rt.finish_quit(session)


def test_fold_split_mouse_rows():
    with patch.dict(os.environ, {"VIMLITE_TERM_CAPS": "mouse"}):
        session, path = session_with(b"head\nhidden-a\nhidden-b\ntail\nend\n", cols=72)
    try:
        replay(session, b"3zf\x17v")
        rt.check(session.output.count(b"tail") >= 2 and b"hidden-a" not in session.output,
                 "split panes did not render their shared closed fold as one row")
        row, col = session.cursor()
        session.send(f"\x1b[<0;{col};{row + 1}M")
        rt.cursor_is(session, row + 1, col, "mouse selects the first line after the fold")
        session.send(b"x:w\r")
        rt.check_file(path, b"head\nhidden-a\nhidden-b\nail\nend\n",
                      "mouse did not edit the line displayed at the clicked row")
    finally:
        session.send(b":qa!\r")
        rt.check(session.close() == 0, "fold split session did not exit cleanly")


def test_fold_split_viewport_starts_inside_newly_closed_fold():
    text = (b"before-folds\nfirst-header\nfirst-body-a\nfirst-body-b\n"
            b"second-header\nsecond-body\nend\n")
    session, _ = session_with(text, cols=72)
    try:
        replay(session, b"3Gzt\x17v")
        replay(session, b"ggzt2G3zf5G2zf")
        output = session.output
        rt.check(output.count(b"first-header") == 2 and output.count(b"second-header") == 2
                 and output.count(b"before-folds") == 1 and output.count(b"+-- fold") == 4
                 and b"first-body" not in output and b"second-body" not in output,
                 "the scrolled split did not start at the shared fold header")
    finally:
        session.send(b":qa!\r")
        rt.check(session.close() == 0, "fold split session did not exit cleanly")


def test_fold_drops_empty_unterminated_last_row():
    for edit, close_after_undo in ((b"2zf:2s/^secret$//\r", b""),
                                   (b"2zfzojDzM", b"ggzc")):
        session, _ = session_with(b"header\nsecret")
        try:
            replay(session, edit)
            rt.check(b"+-- fold" not in session.output,
                     "a fold still concealed the EOF sentinel after losing its only body row")
            replay(session, b"u" + close_after_undo)
            rt.check(b"+-- fold" in session.output and b"secret" not in session.output,
                     "undo did not restore the fold over the restored final row")
            replay(session, b"\x12")
            rt.check(b"+-- fold" not in session.output,
                     "redo restored a fold over the EOF sentinel")
        finally:
            rt.finish_quit(session)


def test_fold_undo_retires_new_final_row():
    session, _ = session_with(b"header\n")
    try:
        replay(session, b"Gisecret\x1b")
        replay(session, b"gg2zf")
        rt.check(b"+-- fold" in session.output, "the newly editable last row did not fold")
        replay(session, b"u")
        rt.check(b"+-- fold" not in session.output,
                 "undo left a fold over the row that went back to being the EOF sentinel")
        replay(session, b"\x12")
        rt.check(b"+-- fold" in session.output and b"secret" not in session.output,
                 "redo did not restore the fold after restoring its last row")
    finally:
        rt.finish_quit(session)


def test_fold_tracks_line_edits():
    session, path = session_with(b"above\nheader\nsecret-a\nsecret-b\nafter\n")
    try:
        session.send(b"j3zfggOinserted\x1b")
        replay(session, b"gg2j")
        rt.cursor_is(session, 3, 1, "fold header did not move with inserted lines")
        rt.check(b"secret-b" not in session.output, "insertion above the fold exposed its body")
        session.send(b"ooutside\x1b")
        session.send(b"gg2jdd:w\r")
        rt.check_file(path, b"inserted\nabove\noutside\nafter\n",
                      "o must insert below a closed fold and dd must delete the whole fold")
    finally:
        rt.finish_quit(session)


def test_fold_multiline_repeat_and_paste_keep_inline_anchor():
    text = b"primer\nheader\nsecret\noutside\n"
    cases = (
        (b"i\rpref\r\x1b4G2zf2.", b"8Gzc", 5,
         b"\npref\nprimer\n\npref\n\npref\nheader\nsecret\noutside\n"),
        (b"2G2zfi\x1b[200~\npref\n\x1b[201~\x1b", b"4Gzc", 3,
         b"primer\n\npref\nheader\nsecret\noutside\n"),
        (b"yy2G2zfP", b"3Gzc", 3, b"primer\nprimer\nheader\nsecret\noutside\n"),
    )
    with patch.dict(os.environ, {"VIMLITE_TERM_DISABLE": "", "VIMLITE_TERM_CAPS": "paste"}):
        for keys, close, header_row, expected in cases:
            session, path = session_with(text, rows=14)
            try:
                session.send(keys)
                replay(session, close)
                rt.cursor_is(session, header_row, 1, "the splice anchored the fold to the wrong fragment")
                rt.check(b"+-- fold" in session.output and b"secret" not in session.output,
                         "closing the remapped fold exposed its original body")
                replay(session, b"j")
                rt.cursor_is(session, header_row + 1, 1, "j did not skip the remapped fold")
                replay(session, b"u")
                rt.check(b"header" in session.output and b"secret" not in session.output,
                         "undo did not restore the original closed fold")
                replay(session, b"\x12" + close)
                rt.cursor_is(session, header_row, 1, "redo did not restore the remapped header")
                session.send(b":w\r")
                rt.check_file(path, expected, "multiline splice changed unexpected text")
            finally:
                rt.finish_quit(session)


def test_fold_inline_splits_keep_final_fragments():
    text = b"put-head\nQput-tail\nfold-head\nbody-suffix\noutside\n"
    cases = (
        (b"4G04li\r\x1b", b"body\n-suffix"),
        (b"4G0i\x1b[200~chunk\n\x1b[201~\x1b", b"chunk\nbody-suffix"),
        (b"ggvjy4G0P", b"put-head\nQbody-suffix"),
    )
    with patch.dict(os.environ, {"VIMLITE_TERM_DISABLE": "", "VIMLITE_TERM_CAPS": "paste"}):
        for edit, replacement in cases:
            session, path = session_with(text)
            try:
                session.send(b"3G2zfzo" + edit)
                replay(session, b"zMgg3j0")
                rt.cursor_is(session, 4, 1, "the split added a visible row to the closed fold")
                rt.check(b"+-- fold" in session.output and b"suffix" not in session.output,
                         "closing the fold exposed a fragment of its last row")
                session.send(b"x:w\r")
                expected = text.replace(b"body-suffix", replacement).replace(b"outside", b"utside")
                rt.check_file(path, expected, "j did not skip all the edited fold's fragments")
            finally:
                rt.finish_quit(session)


def test_fold_survives_block_edit_and_toggle():
    original = b"above\nheader\nsecret-a\nsecret-b\nafter\n"
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp, "fold-block.txt")
        path.write_bytes(original)
        session = rt.Session(str(path), rows=10, cols=64)
        try:
            replay(session, b"j3zfgg\x16jjIQ\r")
            rt.check(b"Qheader" in session.output and b"+-- fold" in session.output
                     and b"secret" not in session.output,
                     "rectangular insert discarded a fold without deleting any lines")
            replay(session, b"jza")
            rt.check(b"Qsecret-a" in session.output and b"Qsecret-b" in session.output,
                     "za did not open the original edited fold")
            replay(session, b"za")
            rt.check(b"+-- fold" in session.output and b"secret" not in session.output,
                     "za did not close the open fold")
            session.send(b":w\r")
            rt.check_file(path, b"Qabove\nQheader\nQsecret-a\nQsecret-b\nQafter\n",
                          "rectangle across a closed fold")
        finally:
            rt.finish_quit(session)


def test_fold_history_across_buffers():
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp, "fold-history.txt")
        path.write_bytes(b"above\nheader\nsecret-a\nsecret-b\nafter\n")
        other = Path(tmp, "other.txt")
        other.write_bytes(b"other buffer\n")
        session = rt.Session(str(path), rows=10, cols=64)
        try:
            replay(session, b"j3zfdd")
            rt.check(b"after" in session.output and b"header" not in session.output,
                     "deletion did not remove the folded lines")
            replay(session, f":set hidden\r:e {other}\r".encode())
            rt.check(b"other buffer" in session.output, "failed to switch to the other buffer")
            replay(session, b":bp\ru")
            rt.check(b"header" in session.output and b"+-- fold" in session.output
                     and b"secret" not in session.output, "undo lost the deleted closed fold")
            replay(session, b"\x12")
            rt.check(b"after" in session.output and b"header" not in session.output
                     and b"+-- fold" not in session.output, "redo retained obsolete folds")

            replay(session, b"uggxjzoggu")
            rt.check(b"above" in session.output and b"secret-a" in session.output
                     and b"+-- fold" not in session.output,
                     "undoing a character edit reverted a later fold toggle")
            replay(session, b"jzc")
            rt.check(b"+-- fold" in session.output, "the open fold no longer closes")
            replay(session, b"zEzM")
            rt.check(b"secret-b" in session.output and b"+-- fold" not in session.output,
                     "zE opened folds instead of removing them")
        finally:
            rt.finish_quit(session)


def test_fold_undo_preserves_closed_body():
    session, _ = session_with(b"header\nsecret-text\noutside\n")
    try:
        replay(session, b"2zfzojxggzc")
        replay(session, b"u")
        rt.check(b"+-- fold" in session.output and b"secret-text" not in session.output,
                 "undo reopened the fold hiding the original edit cursor")
        rt.cursor_is(session, 1, 1, "undo landed on the visible fold header")
        replay(session, b"zo")
        rt.check(b"secret-text" in session.output, "undo did not restore the hidden text")
    finally:
        rt.finish_quit(session)


def test_fold_ranges_during_sort():
    original = b"stay-header\nstay-body\nzulu\nalpha\ncharlie\nbeta\n"
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp, "fold-sort.txt")
        path.write_bytes(original)
        session = rt.Session(str(path), rows=10, cols=64)
        try:
            replay(session, b"2zf3G2zf:3,6sort\r")
            rt.check(b"stay-header" in session.output and b"stay-body" not in session.output
                     and session.output.count(b"+-- fold") == 1 and b"zulu" in session.output,
                     "sorting discarded an unrelated fold or kept a moved header folded")
            session.send(b":w\r")
            rt.check_file(path, b"stay-header\nstay-body\nalpha\nbeta\ncharlie\nzulu\n",
                          "sorting folded and non-folded lines")
            replay(session, b"u")
            rt.check(session.output.count(b"+-- fold") == 2 and b"alpha" not in session.output,
                     "undo did not restore the fold anchored in the sorted range")
        finally:
            rt.finish_quit(session)


def test_fold_sort_preserves_stationary_edges():
    original = b"apple-fold\nbanana-secret\ndelta\ncharlie\nyankee-fold\nzulu-secret"
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp, "fold-sort-edges.txt")
        path.write_bytes(original)
        session = rt.Session(str(path), rows=10, cols=64)
        try:
            replay(session, b"2zf5G2zf:sort\r")
            rt.check(session.output.count(b"+-- fold") == 2
                     and b"banana-secret" not in session.output and b"zulu-secret" not in session.output,
                     "sort discarded closed folds on stationary prefix or suffix rows")
            session.send(b":w\r")
            rt.check_file(path, b"apple-fold\nbanana-secret\ncharlie\ndelta\nyankee-fold\nzulu-secret",
                          "sort must only rewrite the moved rows and retain their separators")
        finally:
            rt.finish_quit(session)


def test_fold_sort_undo_does_not_move_new_fold():
    session, _ = session_with(b"zulu\nalpha\nbravo\n")
    try:
        replay(session, b":sort\rgg2zf")
        rt.check(b"alpha" in session.output and b"+-- fold" in session.output
                 and b"bravo" not in session.output, "the sorted rows did not fold")
        replay(session, b"u")
        rt.check(b"alpha" in session.output and b"bravo" in session.output
                 and b"+-- fold" not in session.output,
                 "undo transferred a fold created after sorting onto different rows")
        replay(session, b"\x12")
        rt.check(b"alpha" in session.output and b"+-- fold" in session.output
                 and b"bravo" not in session.output, "redo lost the fold over the sorted rows")
    finally:
        rt.finish_quit(session)


def test_fold_sort_retires_final_row():
    original = b"header\n\nfold-body"
    sorted_text = b"header\nfold-body\n"
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp, "fold-sort-tail.txt")
        path.write_bytes(original)
        session = rt.Session(str(path))
        try:
            session.send(b"3zf")
            replay(session, b":2,3sort\r")
            rt.check(b"+-- fold" in session.output and b"fold-body" not in session.output,
                     "an already ordered sort opened the enclosing fold")
            rt.cursor_is(session, 1, 1, "an already ordered sort landed inside a closed fold")
            replay(session, b":2,3sort!\r")
            rt.check(b"+-- fold" in session.output and b"fold-body" not in session.output,
                     "sorting the fold body did not preserve the enclosing fold")
            replay(session, b"j")
            rt.cursor_is(session, 2, 1, "the trimmed fold still hides the EOF sentinel")
            session.send(b":w\r")
            rt.check_file(path, sorted_text, "sort must move the empty row to EOF")
            replay(session, b"uj")
            rt.cursor_is(session, 1, 1, "undo did not restore the fold's original extent")
            session.send(b":w\r")
            rt.check_file(path, original, "undo must restore the unterminated final row")
            replay(session, b"\x12ggj")
            rt.cursor_is(session, 2, 1, "redo did not restore the trimmed fold")
            session.send(b":w\r")
            rt.check_file(path, sorted_text, "redo must restore the EOF sentinel")
        finally:
            rt.finish_quit(session)


def test_line_index_splice_grows_and_restores():
    suffix = b"next\n" + b"\n" * 510 + b"last"
    original = b"head\n" + suffix
    edited = b"head\nnew\n" + suffix
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp, "index-growth.txt")
        path.write_bytes(original)
        session = rt.Session(str(path))
        try:
            session.send(b":1s/^head$/head\\rnew/\r3G$")
            rt.cursor_is(session, 3, 4, "inserting at index capacity misaddressed the suffix")
            session.send(b"u2G$")
            rt.cursor_is(session, 2, 4, "undo did not restore the pre-growth line bounds")
            session.send(b"\x123G$:w\r")
            rt.cursor_is(session, 3, 4, "redo did not restore the grown index")
            rt.check_file(path, edited, "growing the newline index changed unrelated bytes")
            session.send(b":2delete\r2G$:w\r")
            rt.cursor_is(session, 2, 4, "deleting the inserted row misaddressed the suffix")
            rt.check_file(path, original, "deleting the inserted row must preserve the suffix")
            session.send(b"ggiwide\x1b")
            session.send(b"2G$:w\r")
            rt.cursor_is(session, 2, 4, "in-place index adjustment misplaced the next row")
            rt.check_file(path, b"wide" + original, "byte insertion rewrote unrelated lines")
            session.send(b"u2G$")
            rt.cursor_is(session, 2, 4, "undo lost the previous in-place line offsets")
        finally:
            rt.finish_quit(session)


def test_line_index_same_size_split_and_join():
    suffix = b"\nfirst\n\nthird\nlong suffix\nlast"
    initial = b"leftXright" + suffix
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp, "line-index-same-size.txt")
        path.write_bytes(initial)
        session = rt.Session(str(path))
        try:
            session.send(b"4lr\r7G$:w\r")
            rt.cursor_is(session, 7, 4, "same-size split lost the suffix's last row")
            rt.check_file(path, b"left\nright" + suffix, "same-size split changed suffix bytes")
            session.send(b"ggJ6G$:w\r")
            rt.cursor_is(session, 6, 4, "same-size join lost the suffix's last row")
            rt.check_file(path, b"left right" + suffix, "same-size join changed suffix bytes")
            session.send(b"u6G$")
            rt.cursor_is(session, 6, 11, "undo did not restore an interior suffix row")
        finally:
            rt.finish_quit(session)


def test_line_index_splice_across_dense_and_sparse_blocks():
    with tempfile.TemporaryDirectory() as tmp:
        source = Path(tmp, "rows.txt")
        target = Path(tmp, "document.txt")
        added = b"\n" + b"a" * 14 + b"\n\n" + b"b" * 35 + b"\nlast-read\n"
        source.write_bytes(added)
        target.write_bytes(b"head\ntail")
        session = rt.Session(str(target), 12, 80)
        try:
            session.send(f":1read {source}\r")
            for row, col in ((2, 1), (3, 14), (4, 1), (5, 35), (6, 9), (7, 4)):
                session.send(f"{row}G$".encode())
                rt.cursor_is(session, row, col, "a dense or sparse block lost or duplicated an LF")
            session.send(b":w\r")
            rt.check_file(target, b"head\n" + added + b"tail",
                          "multi-block insertion damaged the surrounding rows")
        finally:
            rt.finish_quit(session)


def test_blockwise_insert():
    for keys, expected in [
        (b"\x16jjIXX\r", b"XXabc\nXXdef\nXXghi\n"),
        # A appends at the right edge of the selection, not at every line end.
        (b"\x16jjAZZ\r", b"aZZbc\ndZZef\ngZZhi\n"),
    ]:
        session, path = session_with(b"abc\ndef\nghi\n")
        replay(session, keys)
        session.send(b":w\r")
        time.sleep(0.25)
        session.drain(0.15)
        rt.check_file(path, expected, "block insert " + repr(keys))
        rt.finish_quit(session)


def test_paired_text_objects():
    cases = [
        (b"foo(bar baz) qux\n", b"3lci(", b"foo() qux\n"),
        (b"foo(bar baz) qux\n", b"5lda(", b"foo qux\n"),
        (b'"hello world" tail\n', b'di"', b'"" tail\n'),
    ]
    for text, keys, expected in cases:
        session, path = session_with(text)
        replay(session, keys)
        session.send(b"\x1b:w\r")
        time.sleep(0.25)
        session.drain(0.15)
        rt.check_file(path, expected, "paired object " + repr(keys))
        rt.finish_quit(session)


def test_grep_quickfix_and_tabnew():
    directory = tempfile.mkdtemp()
    rt.write_file(os.path.join(directory, "a.txt"), b"x\nunique_marker here\ny\n")
    session = rt.Session(directory, 14, 72)
    time.sleep(0.2)
    replay(session, (":grep unique_marker " + directory + "\r").encode())
    rt.check(b"matches in quickfix" in bytes(session.output), "grep did not populate quickfix")
    replay(session, b":cnext\r")
    rt.check(b"a.txt" in bytes(session.output), "grep quickfix did not open the file")
    rt.check(session.cursor()[0] == 2, "grep quickfix did not seek to the match")
    replay(session, b":tabnew\rgt\r")
    rt.check(session.alive(), "tabnew/gt failed")
    session.send(b":qa!\r")
    rt.check(session.close() == 0, "qa! failed to quit multi-tab session")


def test_grep_paths_and_failures():
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        (root / "oil").mkdir()
        (root / "first file.txt").write_text("header\nmatch with space\n")
        (root / "second:part.txt").write_text("header\nlonger header\nmatch with space\n")
        (root / "nested").mkdir()
        (root / "nested" / "line\nbreak.txt").write_text("match with space and newline filename\n")
        (root / "large.txt").write_text("marker " + "x" * 70_000 + "\n")
        s = rt.Session(str(root / "oil"), 14, 80)
        try:
            replay(s, f":cd {root}\r")
            replay(s, b":grep 'match with space' 'first file.txt' second:part.txt nested\r")
            rt.check(b"matches in quickfix" in s.output, "grep lost quoted arguments")
            replay(s, b":cnext\r")
            rt.check(b"first file.txt" in s.output and s.cursor()[0] == 2,
                     "grep jumped to the wrong match after changing directory")
            replay(s, b":cnext\r")
            rt.check(b"second:part.txt" in s.output and s.cursor()[0] == 3,
                     "grep reused the first path or misread a colon in the filename")
            replay(s, b":cnext\r")
            rt.check(b"match with space and newline filename" in s.output and s.cursor()[0] == 1,
                     "grep treated a newline inside a filename as a record boundary")

            replay(s, b":grep marker large.txt\r")
            rt.check(b"command output too large" in s.output, "grep accepted truncated output")
            replay(s, b":grep [ large.txt\r")
            rt.check(b"grep failed" in s.output, "grep reported an invalid pattern as no match")
            replay(s, b":grep\r")
            rt.check(b"usage: grep" in s.output, "grep accepted missing arguments")
            replay(s, b":cfirst\r")
            rt.check(b"first file.txt" in s.output and s.cursor()[0] == 2,
                     "a failed grep discarded the previous quickfix list")

            replay(s, b":grep absent 'first file.txt'\r")
            rt.check(b"no matches" in s.output, "grep did not recognize its no-match status")
            replay(s, b":cnext\r")
            rt.check(b"The quickfix list is empty" in s.output, "no-match grep left stale entries")
        finally:
            rt.finish_quit(s)


def test_grep_quoted_escapes():
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        target = root / 'quoted"name.txt'
        target.write_text('header\n  two "words" ready\n')
        s = rt.Session(str(target), 14, 100)
        try:
            s.send(f":cd {root}\r")
            s.send(r':grep "two \"\bwords\b\" ready" "quoted\"name.txt"' + "\r:cfirst\r")
            rt.cursor_is(s, 2, 3, "grep lost an escaped quote, regex escape, or line-only placement")
        finally:
            rt.finish_quit(s)


def test_grep_absolute_path_without_cwd():
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        source = root / "source.txt"
        source.write_text("first line\nneedle in absolute path\n")
        gone = root / "gone"
        gone.mkdir()
        s = rt.Session(str(source), 14, 100)
        try:
            replay(s, f":cd {gone}\r")
            gone.rmdir()
            replay(s, f":grep needle {source}\r:cfirst\r")
            rt.check(s.cursor() == (2, 1),
                     "an unavailable working directory blocked an absolute grep result")
        finally:
            rt.finish_quit(s)


def test_quickfix_parse_allocation_failure_preserves_list():
    from terminal_integration_tests import no_address_space_growth

    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        source = root / "source.txt"
        source.write_text("first\nneedle one\nthird\nneedle two\n")
        many = root / "many.txt"
        many.write_text("replacement\n")
        s = rt.Session(str(source), 14, 100, env=dict(os.environ, LC_ALL="C"))
        try:
            # Preload both command-history entries and both small list stores.
            replacement = f":grep replacement {many}\r"
            s.send(replacement)
            s.send(f":grep needle {source}\r:clast\r")
            rt.cursor_is(s, 4, 1, "could not select a result in the original list")
            many.write_text("replacement\n" * 299 + "replacement final entry\n")
            with no_address_space_growth(s.pid):
                replay(s, replacement)
                rt.check(b"Not enough memory" in s.output, "grep unexpectedly accepted the replacement list")
            replay(s, b"gg:cc\r")
            rt.check(b" NORMAL " + os.fsencode(source) in s.output and s.cursor() == (4, 1),
                     "an allocation failure lost the previous list or its selected entry")
            replay(s, replacement + ":cc 300\r:cnext\r")
            rt.check(b" NORMAL " + os.fsencode(many) in s.output
                     and b"replacement final entry" in s.output and b"has no next entry" in s.output,
                     "the replacement list could not be loaded after the allocation limit was removed")
        finally:
            rt.finish_quit(s)


def test_make_status_and_quickfix():
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        (root / "Makefile").write_text(
            "check:\n\t@printf '%s' \"$(VALUE)\" > arg.out\n"
            "broken:\n\t@printf 'diagnostic.c:3:4: error: synthetic\\n' >&2; exit 2\n"
            "locations:\n"
            "\t@printf 'diagnostic.c:0: ignored\\ndiagnostic.c:9223372036854775808: ignored\\n"
            "source:42:part.c:2\\r\\ndiagnostic.c:1'\n"
        )
        (root / "diagnostic.c").write_text("one\ntwo\nthree\n")
        (root / "source:42:part.c").write_text("other file\nbare location\n")
        s = rt.Session(str(root / "diagnostic.c"), 14, 80)
        try:
            replay(s, f":cd {root}\r")
            value = "long value " * 25
            replay(s, f":make check A=1 B=2 C=3 D=4 E=5 F=6 G=7 H=8 'VALUE={value}'\r")
            rt.check(b"make finished" in s.output, "successful make did not report completion")
            rt.check((root / "arg.out").read_text() == value, "make lost or truncated its arguments")

            replay(s, b":make broken\r")
            rt.check(b"make failed" in s.output, "failed make reported success")
            replay(s, b":cnext\r")
            rt.check(b"diagnostic.c" in s.output and s.cursor() == (3, 4),
                     "make did not jump to the stderr diagnostic's column")
            replay(s, b":cnext\r")
            rt.check(b"has no next entry" in s.output, "make parsed a status line as a diagnostic")

            replay(s, b":make locations\r:cnext\r")
            rt.check(b"source:42:part.c" in s.output and s.cursor()[0] == 2,
                     "make lost a CRLF location or treated a zero or overflowing line as valid")
            replay(s, b":cnext\r")
            rt.check(b"diagnostic.c" in s.output and s.cursor()[0] == 1,
                     "make lost the final location without a newline")
            replay(s, b":cnext\r")
            rt.check(b"has no next entry" in s.output and s.cursor()[0] == 1,
                     "the replacement make list kept stale diagnostics")
        finally:
            rt.finish_quit(s)


def test_make_capture_boundary_preserves_quickfix():
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        exact = root / "exact.c"
        wrong = root / "wrong.c"
        exact.write_text("one\nexact result\n")
        wrong.write_text("wrong result\n")
        diagnostic = "exact.c:2:\n"
        padding = 65536 - len(diagnostic)
        (root / "Makefile").write_text(
            f"exact:\n\t@printf '{diagnostic.rstrip()}\\n%{padding}s' ''\n"
            "overflow:\n\t@printf 'wrong.c:1:\\n%65536s' ''; exit 2\n"
        )
        s = rt.Session(str(exact), 14, 100)
        try:
            replay(s, f":cd {root}\r:make --no-print-directory exact\r")
            rt.check(b"make finished" in s.output, "make rejected an exactly full capture")
            replay(s, b":cfirst\r")
            rt.cursor_is(s, 2, 1, "exactly full capture lost its diagnostic")
            replay(s, b":make --no-print-directory overflow\r")
            rt.check(b"command output too large" in s.output,
                     "a failed build published its truncated diagnostic output")
            replay(s, b"gg:cfirst\r")
            rt.check(b" NORMAL " + os.fsencode(exact) in s.output and s.cursor() == (2, 1),
                     "capture failure lost the previous quickfix list")
        finally:
            rt.finish_quit(s)


def test_make_quickfix_byte_columns():
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        target = root / "source.c"
        target.write_text("a界z\n\né界\n")
        (root / "Makefile").write_text(
            "all:\n\t@printf '%s\\n' "
            "'source.c:1:4: inside UTF-8' 'source.c:1:5: next scalar' "
            "'source.c:2:5: empty line' 'source.c:3:900: past EOL' "
            "'source.c:1:9223372036854775808: unknown column' "
            "'source.c:1:0: unknown column' 'source.c:1:99 bottles' "
            "'source.c:1:99' 'source.c:1: plain message'\n"
        )
        session = rt.Session(str(target))
        try:
            session.send(f":cd {root}\r:make\r")
            for ordinal, (row, col) in enumerate(
                ((1, 2), (1, 4), (2, 1), (3, 2), (1, 1), (1, 1), (1, 1), (1, 1), (1, 1)), 1
            ):
                session.send(f":cc {ordinal}\r")
                rt.cursor_is(session, row, col, f"quickfix byte column for diagnostic {ordinal}")
            replay(session, b":copen\r")
            rt.check(b"/source.c:2 " in session.output and b"/source.c:3 " in session.output,
                     "quickfix lost labels for diagnostics on different lines of the same file")
            session.send(f":grep '^a' {target}\r:cfirst\r")
            rt.cursor_is(session, 1, 1, "grep inherited a column from the preceding make list")
        finally:
            rt.finish_quit(session)


def test_make_jumps_to_vlc_diagnostic():
    repo = Path(__file__).resolve().parent.parent
    vlc = Path(os.environ.get("VLC", repo / "build/tools/vlc")).resolve()
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        source = root / "bad fragment:part.mlir"
        source.write_text("llvm.func @broken() {\n    missing.op\n}\n")
        (root / "Makefile").write_text(
            f"all:\n\t@{shlex.quote(str(vlc))} -verify {shlex.quote(source.name)}\n"
        )
        session = rt.Session(str(source), 12, 100)
        try:
            replay(session, f":cd {root}\r:make\r")
            rt.check(b"make failed" in session.output, "invalid MLIR did not fail the build")
            replay(session, b":cfirst\r")
            rt.cursor_is(session, 2, 5, "quickfix did not use the compiler's line and byte column")
        finally:
            rt.finish_quit(session)


def test_make_quickfix_colored_locations():
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        source = root / "source.c"
        source.write_text("header\n    colored GCC\n colored Clang\n")
        (root / "literal.c").write_text("wrong file without literal escape\n")
        (root / "\x1b[1mliteral.c").write_text("/* literal escape filename */\n")
        (root / "Makefile").write_text(
            "all:\n"
            "\t@printf '\\033[01m\\033[Ksource.c:2:5:\\033[m\\033[K error: GCC\\n' >&2\n"
            "\t@printf '\\033[1msource.c:3:2: \\033[0merror: Clang\\n' >&2\n"
            "\t@printf '\\033[1mliteral.c:1:1: literal filename\\n' >&2\n"
        )
        s = rt.Session(str(source), 14, 100)
        try:
            s.send(f":cd {root}\r:make\r:cfirst\r")
            rt.cursor_is(s, 2, 5, "GCC color sequences hid the diagnostic")
            s.send(b":cnext\r")
            rt.cursor_is(s, 3, 2, "Clang color sequences hid the diagnostic")
            replay(s, b":cnext\r")
            rt.check(b"literal escape filename" in s.output, "a literal filename lost its leading escape")
        finally:
            rt.finish_quit(s)


def test_make_quickfix_follows_build_directories():
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        outer = root / "build dir"
        inner = outer / "child:dir"
        inner.mkdir(parents=True)
        original = root / "diagnostic.c"
        original.write_text("editor directory document\nwrong file\n")
        (outer / "diagnostic.c").write_text("outer before\nouter after\n")
        (inner / "diagnostic.c").write_text("first line\nsecond line\ninner diagnostic\n")
        (root / "Makefile").write_text("all:\n\t@printf 'diagnostic.c:1: root\\n'\n")
        (outer / "Makefile").write_text(
            "all:\n"
            "\t@printf 'diagnostic.c:1: before\\n'\n"
            "\t@$(MAKE) -C 'child:dir'\n"
            "\t@printf 'diagnostic.c:2: after\\n'\n"
        )
        (inner / "Makefile").write_text("all:\n\t@printf 'diagnostic.c:3: inner\\n' >&2\n")
        with patch.dict(os.environ, {"LC_ALL": "C", "MAKEFLAGS": "", "GNUMAKEFLAGS": "", "MAKELEVEL": "0"}):
            s = rt.Session(str(original), 14, 100)
        try:
            replay(s, f":cd {root}\r:make -j2 -C 'build dir'\r")
            rt.check(b"make finished" in s.output, "recursive command did not finish")
            replay(s, b":cfirst\r")
            rt.check(b" NORMAL " + os.fsencode(outer / "diagnostic.c") in s.output and s.cursor()[0] == 1,
                     "make -C resolved a diagnostic against the editor's directory")
            replay(s, b":cnext\r")
            rt.check(b" NORMAL " + os.fsencode(inner / "diagnostic.c") in s.output and s.cursor()[0] == 3,
                     "recursive make lost the child's diagnostic directory")
            replay(s, b":cnext\r")
            rt.check(b" NORMAL " + os.fsencode(outer / "diagnostic.c") in s.output and s.cursor()[0] == 2,
                     "leaving a recursive make did not restore the parent directory")
            replay(s, b":make\r:cfirst\r")
            rt.check(b" NORMAL " + os.fsencode(original) in s.output and s.cursor()[0] == 1,
                     "a new make inherited a previous command's directory")
        finally:
            rt.finish_quit(s)


def test_make_quickfix_parallel_subdirectories():
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        original = root / "not-a-diagnostic"
        original.write_text("original document\n")
        (root / "Makefile").write_text(
            "all: left right\n"
            ".PHONY: left right\n"
            "left right:\n\t@$(MAKE) -C $@\n"
        )
        # Bound waits so a broken jobserver can't strand the editor. Left emits
        # while right is still active, with conflicting relative filenames.
        wait_for = "i=0; until [ -e ../{} ]; do i=$$((i+1)); [ $$i -lt 100 ] || exit 1; sleep 0.01; done"
        for name, line, before, after in (
            ("left", 1, "touch ../left-ready; " + wait_for.format("right-ready"),
             "touch ../left-done"),
            ("right", 2, wait_for.format("left-ready"), "touch ../right-ready; " + wait_for.format("left-done")),
        ):
            subdir = root / name
            subdir.mkdir()
            (subdir / "diagnostic.c").write_text(f"{name}\n{name} line two\n")
            (subdir / "Makefile").write_text(
                f"all:\n\t@{before} && printf 'diagnostic.c:{line}: {name}\\n' && {after}\n"
            )
        with patch.dict(os.environ, {"LC_ALL": "C", "MAKEFLAGS": "", "GNUMAKEFLAGS": "", "MAKELEVEL": "0"}):
            session = rt.Session(str(original), 14, 100)
        try:
            replay(session, f":cd {root}\r:make -j2\r")
            rt.check(b"make finished" in session.output, "parallel sub-makes did not finish")
            destinations = set()
            for command in (b":cfirst\r", b":cnext\r"):
                replay(session, command)
                for name in ("left", "right"):
                    if b" NORMAL " + os.fsencode(root / name / "diagnostic.c") in session.output:
                        destinations.add((name, session.cursor()[0]))
            rt.check(destinations == {("left", 1), ("right", 2)},
                     f"parallel make attached a diagnostic to the wrong directory: {destinations}")
            replay(session, b":cnext\r")
            rt.check(b"has no next entry" in session.output, "parallel make added a spurious location")
        finally:
            rt.finish_quit(session)


def test_make_quickfix_database_directories():
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        outer = root / "build"
        inner = outer / "child"
        inner.mkdir(parents=True)
        original = root / "source.c"
        original.write_text("editor directory\nwrong file\n")
        (outer / "source.c").write_text("outer directory\nouter diagnostic\n")
        (inner / "source.c").write_text("inner directory\nsecond line\ninner diagnostic\n")
        (outer / "gmake").symlink_to("/usr/bin/make")
        (outer / "Makefile").write_text(
            "all:\n\t@printf 'source.c:2: outer\\n' >&2\n\t@./gmake -C child\n"
        )
        (inner / "Makefile").write_text("all:\n\t@printf 'source.c:3: inner\\n' >&2\n")
        env = dict(os.environ, LC_ALL="C", MAKEFLAGS="", GNUMAKEFLAGS="", MAKELEVEL="0")
        s = rt.Session(str(original), 14, 100, env=env)
        try:
            replay(s, f":cd {root}\r:make -prR -C build\r:cfirst\r")
            rt.check(b" NORMAL " + os.fsencode(outer / "source.c") + b" " in s.output
                     and s.cursor() == (2, 1),
                     "make -p lost the top-level build directory")
            replay(s, b":cnext\r")
            rt.check(b" NORMAL " + os.fsencode(inner / "source.c") + b" " in s.output
                     and s.cursor() == (3, 1),
                     "make -p lost the gmake subdirectory")
        finally:
            rt.finish_quit(s)


def test_remote_document_round_trip():
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        uri = "oil-s3://fixture/subdir/"
        payload = b"payload data\n" * 25_000
        (root / "source").write_bytes(payload)
        aws = root / "aws"
        aws.write_text(f"#!{sys.executable}\n" + """\
import fcntl
import os
import sys
from pathlib import Path
from urllib.parse import quote

root = Path(__file__).parent
service, operation, *args = sys.argv[1:]
if (service, operation) == ("s3api", "list-objects-v2"):
    assert "--bucket" in args and "fixture" in args and "--prefix=subdir/" in args
    print("-", quote("subdir/payload.txt", safe=""), (root / "source").stat().st_size,
          "2026-01-01T00:00:00Z", sep="\\t")
elif (service, operation) != ("s3", "cp"):
    sys.exit("unexpected command")
elif args[:2] == ["s3://fixture/subdir/payload.txt", "-"]:
    if (root / "fail-get").exists():
        sys.exit(3)
    print("AWS warning", file=sys.stderr)
    sys.stdout.buffer.write((root / "source").read_bytes())
elif args[0] == "-" and args[1] in ("s3://fixture/subdir/payload.txt",
                                       "s3://fixture/subdir/copy.txt"):
    if (root / "stop-reading").exists():
        os.close(0)
        sys.exit(0)
    # Force stdout to block unless the editor drains it while feeding stdin.
    fcntl.fcntl(1, fcntl.F_SETPIPE_SZ, 4096)
    sys.stdout.buffer.write(b"x" * 65536)
    sys.stdout.buffer.flush()
    (root / "uploaded").write_bytes(sys.stdin.buffer.read())
else:
    sys.exit(2)
""")
        aws.chmod(0o700)
        server = str(Path(__file__).with_name("fake_lsp_server.py").resolve())
        env = dict(os.environ, VIMLITE_LSP_SERVER=server,
                   PATH=str(root) + os.pathsep + os.environ.get("PATH", os.defpath))
        s = rt.Session(uri, 14, 80, env=env)
        try:
            replay(s, b"/payload.txt\r\r")
            rt.check(b"payload data" in s.output, "Oil did not open the remote file")
            for keys in (b"K", b"gd", b"\x1b[20~"):
                replay(s, keys)
                rt.check(b"LSP: requires a local document" in s.output and b"payload data" in s.output,
                         f"{keys!r} tried to send a remote document to the local language server")
            replay(s, b"gg0iX\x1b:w\r")
            rt.check((root / "uploaded").read_bytes() == b"X" + payload,
                     "remote write stalled, lost bytes, or included AWS stderr")

            (root / "stop-reading").touch()
            replay(s, b"gg0iY\x1b:w\r")
            rt.check(b"Could not write remote file" in s.output,
                     "remote write accepted a client that did not read all input")
            replay(s, b":q\r")
            rt.check(b"No write since last change" in s.output,
                     "the failed remote write did not preserve the unsaved changes")

            (root / "stop-reading").unlink()
            replay(s, f":w! {uri}copy.txt\r")
            rt.check((root / "uploaded").read_bytes() == b"YX" + payload,
                     "remote export did not write the live buffer")
            replay(s, b":q\r")
            rt.check(b"No write since last change" in s.output,
                     "exporting to another remote path cleared the modified flag")

            (root / "fail-get").touch()
            replay(s, b":e!\r")
            rt.check(b"Could not read remote file" in s.output and b"YXpayload data" in s.output,
                     "failed remote reload did not preserve the live buffer")
            (root / "fail-get").unlink()
            (root / "source").write_bytes(b"remote replacement\n")
            replay(s, b":e!\r")
            rt.check(b"remote replacement" in s.output and b"YXpayload data" not in s.output,
                     "remote reload mistook the file for a directory")

            local = root / "local.txt"
            replay(s, f":saveas {local}\r")
            rt.check_file(local, b"remote replacement\n", "save-as did not adopt the local path")
            project = root / "project"
            project.mkdir()
            replay(s, f":cd {project}\rK")
            rt.check(b"hover-ok" in s.output, "language server was not found after changing directories")
            replay(s, b"-")
            rt.check(b"local.txt" in s.output and b"payload.txt" not in s.output,
                     "save-as returned to the old remote Oil directory instead of the local parent")
        finally:
            rt.finish_quit(s)


def test_ssh_trash_round_trip():
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        listing = root / "directory with 'quotes'"
        listing.mkdir()
        item = listing / "payload%.txt"
        item.write_bytes(b"remote payload\n")
        data = root / "remote data"
        trash = data / "Trash"
        payloads, metadata = trash / "files", trash / "info"
        payloads.mkdir(parents=True)
        metadata.mkdir()
        (payloads / item.name).write_bytes(b"existing\n")
        ssh = root / "ssh"
        ssh.write_text("#!/bin/sh\nfor command do :; done\nexec /bin/sh -c \"$command\"\n")
        ssh.chmod(0o700)
        env = dict(os.environ, XDG_DATA_HOME=str(data), OIL_SSH_OPTIONS="",
                   PATH=str(root) + os.pathsep + os.environ.get("PATH", os.defpath))
        session = rt.Session(f"oil-ssh://fixture{listing}/", 14, 130, env=env)
        try:
            replay(session, b"/payload\r")
            rt.check(b"payload%.txt" in session.output, "SSH did not list the source")
            replay(session, b"gDdd:w\ry")
            copied = payloads / (item.name + ".1")
            info = metadata / (copied.name + ".trashinfo")
            rt.check_file(copied, b"remote payload\n", "SSH Trash lost the source payload")
            rt.check_file(payloads / item.name, b"existing\n", "SSH Trash overwrote a collision")
            rt.check(not item.exists(), "SSH Trash left the original in place")
            rt.check(f"Path={quote(str(item))}\n" in info.read_text(),
                     "SSH Trash did not encode the original path")

            replay(session, b"g\\/payload%.txt.1\r")
            rt.check(b"payload%.txt.1" in session.output, "SSH Trash listing omitted the item")
            replay(session, b"dd:w\ry")
            rt.check(not copied.exists() and not info.exists(), "SSH purge left data or metadata")
            rt.check_file(payloads / item.name, b"existing\n", "SSH purge removed an unrelated item")
        finally:
            rt.finish_quit(session)


def test_visual_text_object():
    session, path = session_with(b"foo bar\n")
    replay(session, b"viwd")
    session.send(b"\x1b:w\r")
    time.sleep(0.25)
    session.drain(0.15)
    rt.check_file(path, b" bar\n", "viwd leaves the space after the inner word")
    rt.finish_quit(session)


def test_indentation_fold_recompute():
    text = (b"root\n  parent-head\n    child-head\n \n\tchild-body\n"
            b"  parent-tail\n \ntail\n")
    session, _ = session_with(text, rows=12)
    try:
        session.send(b":set tabstop=4\r")
        replay(session, b"zXzM")
        rt.check(b"parent-head" in session.output and b"tail" in session.output
                 and b"parent-tail" not in session.output and b"child-head" not in session.output,
                 "zX/zM did not fold the complete nested indentation range")
        replay(session, b"jzo")
        rt.check(b"child-head" in session.output and b"parent-tail" in session.output
                 and b"child-body" not in session.output,
                 "tabs at the same indentation or blank interior lines split the child fold")
        replay(session, b"/child-body\r")
        rt.cursor_is(session, 5, 5, "search did not reveal and select a hidden match")
    finally:
        rt.finish_quit(session)


def test_fold_index_crosses_mapping_growth():
    text = "".join(f"root-{i:03}\n  fold-{i:03}\n  hidden-{i:03}\n"
                   for i in range(100)).encode()
    session, path = session_with(text)
    try:
        replay(session, b"zXzM175j")
        rt.cursor_is(session, 8, 1, "large counted motion did not use visible rows")
        rt.check(b"fold-087" in session.output and b"hidden-087" not in session.output,
                 "fold row mapping was lost when the fold table grew")
        session.send(b"0x:w\r")
        rt.check_file(path, text.replace(b"  fold-087", b" fold-087"),
                      "visible rank selected the wrong physical document line")
    finally:
        rt.finish_quit(session)


def test_word_search_uses_literal_punctuation_fallback():
    token = rb".+[]\?${}"
    text = (b" \t" + token + b"\nunrelated\n" + token + b"\n!!" + token
            + b"!!\n!!! keyword\nkeyword_suffix\n keyword\n   \t\n")
    session, path = session_with(text, rows=12)
    try:
        session.send(b"gg0*")
        rt.cursor_is(session, 3, 1, "star did not find the literal punctuation WORD")
        session.send(b"n")
        rt.cursor_is(session, 4, 3, "repeat interpreted punctuation as regex operators")
        session.send(b"3G0g#")
        rt.cursor_is(session, 1, 9, "backward search ignored the WORD after whitespace")
        session.send(b"5G0*")
        rt.cursor_is(session, 7, 2, "star did not prefer a whole keyword over punctuation")
        session.send(b"5G0g*")
        rt.cursor_is(session, 6, 1, "g* stopped matching keyword substrings")
        session.output.clear()
        session.send(b"8G0:normal *jx\r")
        rt.check(b"No string under cursor" in session.output, "blank-line word search failed silently")
        session.send(b":w\r")
        rt.check_file(path, text, "failed word search did not stop scripted keys")
        session.send(b"n")
        rt.cursor_is(session, 5, 5, "failed word search overwrote the previous pattern")
    finally:
        rt.finish_quit(session)


def test_zero_width_search_keeps_cursor_on_editable_character():
    session, path = session_with("first\n\nlasté".encode(), rows=10)
    try:
        session.send(b"/$\r")
        rt.cursor_is(session, 1, 5, "end anchor left the cursor after the first row")
        session.send(b"n")
        rt.cursor_is(session, 2, 1, "repeat skipped the empty row or got stuck at the same EOL")
        session.send(b"n")
        rt.cursor_is(session, 3, 5, "EOF match did not land on the final Unicode scalar")
        session.send(b"N")
        rt.cursor_is(session, 2, 1, "reverse repeat missed an empty row")
        session.send(b"2n")
        rt.cursor_is(session, 1, 5, "counted repeat did not wrap after the EOF match")
        session.send(b"$/$\r")
        rt.cursor_is(session, 2, 1, "fresh search did not skip the current rendered position")
        session.send(b"nx:w\r")
        rt.check_file(path, b"first\n\nlast", "delete after EOF search did not edit the match row")
    finally:
        rt.finish_quit(session)
    session, _ = session_with(b"one")
    try:
        session.send(b"$/$\r")
        rt.cursor_is(session, 1, 3, "a lone wrapped match should still be usable")
        session.output.clear()
        session.send(b":set nowrapscan\rn")
        rt.check(b"pattern not found" in session.output, "nowrapscan repeated the current EOL")
    finally:
        rt.finish_quit(session)


def test_regex_backreferences():
    for text, pattern, expected in [
        (b"aa\n", rb"/(a)\1" + b"\r", True),
        (b"ab\n", rb"/(a)\1" + b"\r", False),
        (b"aa\n", rb"/^(.)\1" + b"\r", True),
    ]:
        session, _ = session_with(text)
        replay(session, pattern)
        output = bytes(session.output)
        rt.check((b"pattern not found" not in output) == expected,
                 "backreference " + repr(pattern))
        rt.finish_quit(session)


def test_quickfix_float():
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        original = root / "document.txt"
        original.write_text("original document\n")
        listing = root / "files"
        listing.mkdir()
        (listing / "entry.txt").write_text("needle\n")
        with patch.dict(os.environ, {"VIMLITE_TERM_CAPS": "mouse"}):
            s = rt.Session(str(original), 14, 110)
        try:
            replay(s, f":grep needle {listing}\r")
            replay(s, b":copen\r")
            rt.check(b"+ Quickfix " in s.output and b"entry.txt:1" in s.output,
                     "copen did not render the quickfix entries")
            replay(s, b":ccl")
            rt.check(b":ccl" in s.output and b"+ Quickfix " in s.output,
                     "quickfix panel hid the command prompt")
            replay(s, b"ose\r")
            rt.check(b"+ Quickfix " not in s.output and b"original document" in s.output,
                     "cclose did not restore the unobstructed document")

            replay(s, b"0idraft: \x1b")
            replay(s, f":Oil --float {listing}\r")
            replay(s, b":copen\r")
            rt.check(b"+ Quickfix " in s.output, "quickfix did not render over floating Oil")
            replay(s, b"\x1b[<0;55;3M")
            rt.check(b"Close floating Oil before jumping" in s.output,
                     "clicking the topmost panel did not report the floating Oil guard")
            replay(s, b":ccl")
            rt.check(b":ccl" in s.output, "floating Oil hid the command prompt")
            replay(s, b"ose\r:cnext\r")
            rt.check(b"Close floating Oil before jumping" in s.output,
                     "quickfix jumped out from under floating Oil")
            replay(s, b"q:w\r")
            rt.check_file(original, b"draft: original document\n",
                          "the refused jump lost floating Oil's return snapshot")
            replay(s, b":cnext\r")
            rt.check(b"needle" in s.output, "the refused jump advanced the quickfix index")
        finally:
            rt.finish_quit(s)


def test_quickfix_mouse_respects_split_and_popup_bounds():
    with tempfile.TemporaryDirectory() as directory:
        source = Path(directory) / "source.txt"
        source.write_text("needle\n" * 12 + "tail\n" * 20)
        with patch.dict(os.environ, {"VIMLITE_TERM_CAPS": "mouse"}):
            s = rt.Session(str(source), 14, 110)
        try:
            replay(s, f"\x17v:grep needle {source}\r:copen\r:clast\r")
            last = s.cursor()
            rt.check(last[0] == 12 and b"|>" in s.output,
                     "clast did not select the last quickfix result")

            # The centered 72-cell popup starts at terminal column 20, row 2.
            replay(s, b"\x1b[<64;55;4M")
            rt.check(s.cursor() == last and b"source.txt:2" in s.output,
                     "wheel up did not scroll just the quickfix panel")
            replay(s, b"\x1b[<65;55;4M\x1b[<65;55;4M")
            rt.check(s.cursor() == last and b"source.txt:12" in s.output,
                     "wheel down went past the final page or moved the pane")
            replay(s, b"\x1b[<64;55;4M")
            replay(s, b"\x1b[<0;20;4M")
            rt.check(s.cursor() == last, "quickfix side border selected a result or focused a pane")

            # Row four displays the second result in the scrolled eight-entry slice.
            replay(s, b"\x1b[<0;55;4M")
            rt.check(s.cursor() == (3, last[1]) and b"|>" in s.output,
                     "quickfix click used the wrong entry or changed pane focus")
            replay(s, b"\x1b[<0;55;4M:cc\r")
            rt.check(s.cursor()[0] == 2, "click did not account for the updated quickfix slice")
            replay(s, b"\x1b[<64;55;4M\x1b[<64;55;4M\x1b[<0;55;3M")
            rt.check(s.cursor() == (1, last[1]), "wheel up went past the first entry")
        finally:
            s.send(b":qa!\r")
            rt.check(s.close() == 0, "quickfix split session did not exit cleanly")


def test_quickfix_mouse_opens_oil_result():
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        (root / "entry.txt").write_text("document from the Oil quickfix list\n")
        with patch.dict(os.environ, {"VIMLITE_TERM_CAPS": "mouse"}):
            s = rt.Session(str(root), 14, 110)
        try:
            replay(s, b"gQ:copen\r")
            rt.check(b"+ Quickfix " in s.output and b"entry.txt" in s.output,
                     "Oil entries were not displayed in quickfix")
            replay(s, b"\x1b[<0;55;3M")
            rt.check(b"document from the Oil quickfix list" in s.output,
                     "quickfix result could not be clicked from non-floating Oil")

            child = root / "directories" / "child"
            child.mkdir(parents=True)
            (child / "nested-entry.txt").touch()
            replay(s, f":clearjumps\r:Oil {child.parent}\rgQ:cfirst\r")
            rt.check(b" OIL " in s.output and b"nested-entry.txt" in s.output,
                     "an Oil path-only result no longer opens its directory")
            replay(s, b"\x0f")
            rt.check(b"nested-entry.txt" in s.output
                     and b"document from the Oil quickfix list" not in s.output,
                     "a borrowed Oil listing polluted the suspended document's jump history")
        finally:
            rt.finish_quit(s)


def test_quickfix_initial_oil_append_has_no_selection():
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        (root / "first.txt").write_text("payload of the first Oil result\n")
        s = rt.Session(str(root), 10, 100)
        try:
            replay(s, b"gA:copen\r")
            rt.check(b"+ Quickfix " in s.output and b"|>" not in s.output,
                     "the first Oil append preselected an entry")
            replay(s, b":cclose\r:cnext\r")
            rt.check(b"payload of the first Oil result" in s.output,
                     "cnext skipped the first appended result")
        finally:
            rt.finish_quit(s)


def test_quickfix_empty_panel_at_minimum_width():
    with tempfile.TemporaryDirectory() as directory:
        source = Path(directory) / "source.txt"
        source.write_text("first\nsecond\nthird\n")
        with patch.dict(os.environ, {"VIMLITE_TERM_CAPS": "mouse"}):
            s = rt.Session(str(source), 6, 12)
        try:
            s.send(b":copen\r")
            rt.check(b"+Quickfix+" in s.output, "the quickfix title was clipped")
            rt.check(b"| Empty  |" in s.output, "the empty quickfix label was clipped")
            s.send(b"\x1b[<0;5;3M")
            rt.cursor_is(s, 1, 1, "clicking the empty panel moved the document cursor")
            s.send(b":cclose\r\x1b[<0;5;3M")
            rt.cursor_is(s, 3, 5, "closing the empty panel did not restore hit-testing")
        finally:
            rt.finish_quit(s)


def test_quickfix_narrow_diagnostic_label():
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        source = root / "source.c"
        source.write_text("first\nlast\n")
        wide_name = "界\u0301abcdefgh"
        (root / wide_name).write_text("diagnostic source\n")
        terminal_wide = "abcdefg界"
        (root / "second.c").touch()
        (root / terminal_wide).touch()
        (root / "Makefile").write_text(
            "all:\n\t@printf '%s\\n' 'source.c:12345678912: diagnostic'"
            f" '{wide_name}:12345678912: diagnostic'"
            " 'second.c:12345678: diagnostic'"
            f" '{terminal_wide}:1234567: diagnostic'\n"
        )
        s = rt.Session(str(source), 10, 16)
        try:
            s.send(f":cd {root}\r:make\r:copen\r")
            rt.check(b"| " + "…/source.c".encode() + b" |" in s.output,
                     "a truncated diagnostic line number displaced the filename")
            rt.check("| …abcdefgh  |".encode() in s.output,
                     "a combining mark from a clipped character attached to the ellipsis")
            rt.check("| …/second.c |".encode() in s.output,
                     "the diagnostic line number consumed the whole path budget")
            rt.check(f"| …{terminal_wide} |".encode() in s.output,
                     "the diagnostic line number displaced a wide filename suffix")
        finally:
            rt.finish_quit(s)


def test_quickfix_navigation_counts():
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        source = root / "source.txt"
        source.write_text("skip\nneedle\n" * 4)
        listing = root / "files"
        listing.mkdir()
        for name in ("one", "two", "three"):
            (listing / f"{name}.txt").write_text(f"location document {name}\n")
        s = rt.Session(str(source), 14, 100)
        try:
            s.send(f":grep needle {source}\r:2cnext\r")
            rt.cursor_is(s, 4, 1, "initial counted next did not start before the first entry")
            s.send(b":cnext 2\r")
            rt.cursor_is(s, 8, 1, "trailing count was not relative to the current entry")
            s.send(b":2cprev\r")
            rt.cursor_is(s, 4, 1, "prefixed count was not relative when moving backward")
            replay(s, b":9223372036854775807cnext\r")
            rt.check(b"has no next entry" in s.output,
                     "a forward count overflowing the signed index reported the wrong boundary")
            replay(s, b":2cprev\r")
            rt.check(b"No previous quickfix entry" in s.output,
                     "a backward count beyond the first entry reported the wrong boundary")
            s.send(b"gg:cc\r")
            rt.cursor_is(s, 4, 1, "a rejected relative count changed the quickfix index")
            s.send(b":3cc\r")
            rt.cursor_is(s, 6, 1, "prefixed cc did not select the absolute entry")
            replay(s, b":2cnext 1\r")
            rt.check(b"Unknown command" in s.output and s.cursor() == (6, 1),
                     "quickfix accepted both a prefixed and a trailing count")

            replay(s, f":Oil {listing}\rgL:2lprev\r")
            rt.check(b"location document three" in s.output,
                     "initial counted previous did not start after the last location entry")
            replay(s, b":lprev 1\r")
            rt.check(b"location document one" in s.output,
                     "trailing location-list count selected the wrong entry")
            replay(s, b":3ll\r")
            rt.check(b"location document two" in s.output,
                     "location-list ordinal was interpreted as a document line address")
        finally:
            rt.finish_quit(s)


def test_quickfix_navigation_is_transactional():
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        first = root / "a.txt"
        second = root / "b.txt"
        first.write_text("first document\nneedle one\nbetween\nneedle two\n")
        second.write_text("other document\nneedle three\n")
        alias = root / "alias.txt"
        alias.hardlink_to(first)
        s = rt.Session(str(first), 14, 100)
        try:
            replay(s, f":grep needle {alias} {second}\r:cfirst\r")
            rt.check(s.cursor()[0] == 2, "cfirst did not select the first matching line")
            replay(s, b"A edited\x1b:cnext\r")
            rt.check(s.cursor()[0] == 4, "cnext did not recognize the modified buffer by its file alias")
            replay(s, b":cmisspelled\r")
            rt.check(s.cursor()[0] == 4, "an unknown command changed the quickfix position")
            replay(s, b":cnext\r")
            rt.check(b"No write since last change" in s.output and b"other document" not in s.output,
                     "cnext abandoned a dirty buffer without permission")
            second.unlink()
            replay(s, b":set hidden\r:cnext\r")
            rt.check(b"Could not open file" in s.output and b"needle one edited" in s.output,
                     "missing quickfix target replaced the original buffer")
            second.mkdir()
            replay(s, b":cnext\r")
            rt.check(b"Could not open file" in s.output and b"needle one edited" in s.output,
                     "a diagnostic file replaced by a directory opened an Oil listing")
            second.rmdir()
            replay(s, b"gg:cc\r")
            rt.check(s.cursor()[0] == 4, "a failed open advanced the quickfix position")
            second.write_text("other document\nneedle three\n")
            replay(s, b":set nohidden\r:1cnext!\r")
            rt.check(b"other document" in s.output and s.cursor()[0] == 2,
                     "counted cnext! did not retry the restored target from a dirty buffer")
            replay(s, b":cfirst\r")
            rt.check(b"needle one edited" in s.output and s.cursor()[0] == 2,
                     "jumping back did not restore the dirty buffer")
        finally:
            rt.finish_quit(s)


def test_quickfix_dirty_buffer_requires_existing_target():
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        source = root / "source.txt"
        source.write_text("first\nneedle one\nbetween\nneedle two\n")
        s = rt.Session(str(source), 14, 100)
        try:
            s.send(f":grep needle {source}\r:cfirst\rA edited\x1b")
            source.rename(root / "moved")
            source.mkdir()
            replay(s, b":cnext\r")
            rt.check(b"Could not open file" in s.output and s.cursor()[0] == 2,
                     "a stale quickfix path jumped within its dirty old buffer")
            source.rmdir()
            (root / "moved").rename(source)
            replay(s, b":cnext\r")
            rt.check(b"needle one edited" in s.output and s.cursor() == (4, 1),
                     "the rejected jump changed the selection or discarded the draft")
        finally:
            rt.finish_quit(s)


def test_quickfix_seek_resets_vertical_goal():
    session, path = session_with(b"0123456789\n  x\nabcdefghij\n")
    try:
        replay(session, f":grep 'x$' {path}\r8lj")
        rt.cursor_is(session, 2, 3, "setup did not land at the end of the short line")
        replay(session, b":cfirst\rj")
        rt.cursor_is(session, 3, 3, "quickfix seek retained the old vertical motion column")
    finally:
        rt.finish_quit(session)


def test_oil_lists_keep_raw_paths_and_quickfix_lines():
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        source = root / "source.txt"
        source.write_text("one\ntwo\nneedle first\nfour\nneedle second\n")
        listing = root / "files"
        listing.mkdir()
        (listing / "line\nbreak.txt").write_text("file with a newline in its name\n")
        s = rt.Session(str(source), 14, 100)
        try:
            replay(s, b":lnext\r")
            rt.check(b"The location list is empty" in s.output,
                     "empty location list navigation reported quickfix instead")
            replay(s, f":grep needle {source}\r:cfirst\r:Oil {listing}\r")
            replay(s, b"gLgA:ll\r:copen\r")
            rt.check(b"file with a newline in its name" in s.output,
                     "Oil location list used the escaped display name as the path")
            rt.check(b"line?break.txt" in s.output, "quickfix did not sanitize the displayed path")
            replay(s, b":lprev\r")
            rt.check(b"No previous location entry" in s.output,
                     "location list boundary reported quickfix instead")
            replay(s, b":cnext\r")
            rt.check(b"needle second" in s.output and s.cursor()[0] == 5,
                     "building or appending an Oil list lost the quickfix index or line numbers")
            replay(s, b":cnext\r")
            rt.check(b"file with a newline in its name" in s.output,
                     "appended Oil entry did not preserve its raw path")
        finally:
            rt.finish_quit(s)


def test_review_regressions():
    cases = [
        (b"abc\n", b"d$:w\r", b"\n"),
        (b"x\n", b":set tabstop=4\rA\tY\x1b:w\r", b"x   Y\n"),
        (b"ax\n", b":%s/(a|b)x/\\1Y/g\r:w\r", b"aY\n"),
        (b'"hello world" tail\n', b'ldi"\x1b:w\r', b'"" tail\n'),
    ]
    for text, keys, expected in cases:
        session, path = session_with(text)
        replay(session, keys)
        session.send(b":w\r")
        time.sleep(0.25)
        session.drain(0.15)
        rt.check_file(path, expected, "regression " + repr(keys))
        rt.finish_quit(session)

    session, _ = session_with(b"a\nb\nc\nd\ne\n")
    replay(session, b"3G")
    rt.check(session.cursor()[0] == 3, "3G did not select line 3")
    rt.finish_quit(session)

    session, path = session_with(b"bb\n")
    replay(session, b":%s/x*/X/g\r")
    session.send(b":w\r")
    time.sleep(0.25)
    session.drain(0.15)
    rt.check_file(path, b"XbXb\n", "zero-width global substitute")
    rt.finish_quit(session)



def main():
    rt.EDITOR = (sys.argv[1] if len(sys.argv) > 1
                 else os.environ.get("VIMLITE_EDITOR", "./vimlite"))
    tests = [
        test_numeric_substitute_ranges,
        test_ranged_sort_and_undo,
        test_sort_ignore_case_keeps_ties_stable,
        test_sort_decimal_preserves_ties_and_ranges,
        test_sort_hex_matches_signed_keys_and_keeps_ties,
        test_invalid_sort_stops_macro_and_preserves_binary_order,
        test_read_inserts_one_normalized_block,
        test_read_address_and_default_file,
        test_save_guards_dangling_symlink_changes,
        test_save_guards_redirected_dangling_target,
        test_save_guards_unobserved_dangling_parent,
        test_save_guards_redirected_new_file_parent,
        test_new_file_write_resolves_exact_path,
        test_write_through_alias_saves_new_buffer,
        test_write_and_saveas_through_dangling_aliases,
        test_explicit_write_guards_changed_dangling_buffer_name,
        test_new_file_write_protects_other_buffer_aliases,
        test_save_refuses_inode_claimed_by_retargeted_buffer,
        test_save_refuses_missing_target_claimed_by_retargeted_buffer,
        test_open_missing_directory_path_preserves_live_buffer,
        test_reload_discards_edits_to_unsaved_new_file,
        test_global_action_and_range_are_validated,
        test_long_command_keeps_previous_status,
        test_join_range_preserves_boundaries_and_history,
        test_named_register_growth_and_linewise_put,
        test_visual_unicode_and_linewise_change,
        test_oil_rejects_untracked_text_imports,
        test_normal_replays_keys,
        test_fold_hides_closed_lines,
        test_fold_absolute_line_operators_include_hidden_endpoints,
        test_fold_nested_manual_toggle,
        test_fold_delete_preserves_or_removes_descendants,
        test_fold_rejects_crossing_after_unbalanced_tree_recovery,
        test_fold_splice_coalesces_identical_ranges,
        test_fold_visual_linewise_put_keeps_suffix_header,
        test_fold_multiline_substitute_preserves_nested_ranges,
        test_fold_multiline_substitute_keeps_eof_sentinel_visible,
        test_fold_split_mouse_rows,
        test_fold_split_viewport_starts_inside_newly_closed_fold,
        test_fold_drops_empty_unterminated_last_row,
        test_fold_undo_retires_new_final_row,
        test_fold_tracks_line_edits,
        test_fold_multiline_repeat_and_paste_keep_inline_anchor,
        test_fold_inline_splits_keep_final_fragments,
        test_fold_survives_block_edit_and_toggle,
        test_fold_history_across_buffers,
        test_fold_undo_preserves_closed_body,
        test_fold_ranges_during_sort,
        test_fold_sort_preserves_stationary_edges,
        test_fold_sort_undo_does_not_move_new_fold,
        test_fold_sort_retires_final_row,
        test_line_index_splice_grows_and_restores,
        test_line_index_same_size_split_and_join,
        test_line_index_splice_across_dense_and_sparse_blocks,
        test_blockwise_insert,
        test_paired_text_objects,
        test_grep_quickfix_and_tabnew,
        test_grep_paths_and_failures,
        test_grep_quoted_escapes,
        test_grep_absolute_path_without_cwd,
        test_quickfix_parse_allocation_failure_preserves_list,
        test_make_status_and_quickfix,
        test_make_capture_boundary_preserves_quickfix,
        test_make_quickfix_byte_columns,
        test_make_quickfix_colored_locations,
        test_make_quickfix_follows_build_directories,
        test_make_quickfix_parallel_subdirectories,
        test_make_quickfix_database_directories,
        test_make_jumps_to_vlc_diagnostic,
        test_remote_document_round_trip,
        test_ssh_trash_round_trip,
        test_visual_text_object,
        test_indentation_fold_recompute,
        test_fold_index_crosses_mapping_growth,
        test_regex_backreferences,
        test_word_search_uses_literal_punctuation_fallback,
        test_zero_width_search_keeps_cursor_on_editable_character,
        test_quickfix_float,
        test_quickfix_mouse_respects_split_and_popup_bounds,
        test_quickfix_mouse_opens_oil_result,
        test_quickfix_initial_oil_append_has_no_selection,
        test_quickfix_empty_panel_at_minimum_width,
        test_quickfix_narrow_diagnostic_label,
        test_quickfix_navigation_counts,
        test_quickfix_navigation_is_transactional,
        test_quickfix_dirty_buffer_requires_existing_target,
        test_quickfix_seek_resets_vertical_goal,
        test_oil_lists_keep_raw_paths_and_quickfix_lines,
        test_review_regressions,
    ]
    failures = []
    for test in tests:
        try:
            test()
            print("ok   " + test.__name__)
        except Exception as exc:
            failures.append((test.__name__, str(exc)))
            print("FAIL " + test.__name__ + ": " + str(exc))
    print("\n%d feature tests run, %d failed" % (len(tests), len(failures)))
    for name, message in failures:
        print("  %s: %s" % (name, message))
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
