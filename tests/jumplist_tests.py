#!/usr/bin/env python3
"""Regression tests for the jump list (Ctrl-O / Ctrl-I)."""

import os
import sys
import tempfile
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run_tests as rt

failures = []
checks = 0


def check(name, cond):
    global checks
    checks += 1
    if not cond:
        failures.append(name)
        print("FAIL", name)


def test_deleted_buffer_identities():
    with tempfile.TemporaryDirectory() as tmp:
        first, deleted, replacement = (os.path.join(tmp, name) for name in ("a.txt", "b.txt", "c.txt"))
        for path, data in ((first, b"original\nline\n"), (deleted, b"deleted\nline\n"),
                           (replacement, b"replacement\nline\n")):
            rt.write_file(path, data)
        s = rt.Session(first)
        try:
            s.send(f"G:e {deleted}\rGgg:b 1\r:bd 2\r:tabnew {replacement}\rgT")
            s.send(b"k")
            live = s.cursor()
            for keys in (b"\x1e", b":b #\r", b"\x0f"):
                s.output.clear()
                s.send(keys)
                check(f"{keys!r} does not open the recycled buffer",
                      b"original" in s.output and b"replacement" not in s.output)
            check("jump skips deleted entries", s.cursor() == (2, 1))
            s.send(b"\x09")
            check("forward returns to the live position before traversal", s.cursor() == live)
        finally:
            s.send(b":qa!\r")
            check("editor quits all tabs", s.close() == 0)


def test_history_wraps():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "wrap.txt")
        rt.write_file(path, b"line\n" * 112)
        s = rt.Session(path, rows=116, cols=70)
        try:
            s.send("".join(f"{row}G" for row in range(2, 112)))
            s.send(b":vsplit\r")
            s.send(b"\x0f" * 100)
            check("a split inherits the 100 newest origins after wrapping", s.cursor() == (11, 36))
            s.send(b"\x0f")
            check("ring does not traverse evicted entries", s.cursor() == (11, 36))
            s.send(b"\x09" * 100)
            check("forward reaches the live position after wrapping", s.cursor() == (111, 36))
        finally:
            s.send(b":qa!\r")
            check("wrapped split history test exits cleanly", s.close() == 0)


def test_branch_from_shortened_origin_keeps_oldest_jump():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "shortened-wrap.txt")
        rt.write_file(path, b"line\n" * 99 + b"abc\nlast")
        s = rt.Session(path, rows=108, cols=70)
        try:
            jumps = "".join(f"{row}G" for row in range(2, 101))
            s.send(f":normal {jumps}ll101G\r:100s/c//\r101j")
            s.send(b"\x0f")
            check("backward history reaches the shortened origin", s.cursor() == (100, 2))
            s.send(b"101G100\x0f")
            check("branching from a clamped origin preserves the oldest distinct jump",
                  s.cursor() == (1, 1))
        finally:
            rt.finish_quit(s)


def test_live_position_and_branch():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "branch.txt")
        rt.write_file(path, b"first\n  second\nthird\nfourth\nfifth\nsixth\n")
        s = rt.Session(path)
        try:
            s.send(b"2G4Gjj\x0f")
            check("backward returns to the actual origin without a duplicate", s.cursor() == (2, 3))
            s.send(b"\x09")
            check("forward remembers ordinary movement after the last jump", s.cursor() == (6, 1))
            s.send(b"\x0f2G\x09")
            check("a no-op jump does not discard forward history", s.cursor() == (6, 1))
            s.send(b"\x0f5G\x09")
            check("a real jump branches away from the old forward path", s.cursor() == (5, 1))
            s.send(b"``")
            check("previous context reaches the branch origin", s.cursor() == (2, 3))
            s.send(b"``")
            check("previous context toggles instead of consuming history", s.cursor() == (5, 1))
        finally:
            rt.finish_quit(s)


def test_clearjumps_is_window_local():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "clear-jumps.txt")
        rt.write_file(path, b"one\ntwo\nthree\nfour\nfive\n")
        s = rt.Session(path, rows=12, cols=80)
        try:
            s.send(b"2G4G\x0f:vsplit\r")
            s.output.clear()
            s.send(b":clearjumps extra\r")
            rejected = b"Unknown command" in s.output
            s.send(b"\x09")
            check("invalid clearjumps keeps the pending resume",
                  rejected and s.cursor() == (4, 41))
            s.send(b"\x0f:clearjumps\r\x09\x0f")
            check("clearjumps drops both backward and forward history", s.cursor() == (2, 41))
            s.send(b"``")
            check("clearjumps keeps the previous-context mark", s.cursor() == (4, 41))
            s.send(b"\x0f")
            check("jumps after clearing start a new list", s.cursor() == (2, 41))
            s.send(b":cle\r\x09")
            check("short spelling also clears the forward history", s.cursor() == (2, 41))
            s.send(b"\x17h\x09")
            check("clearing one split keeps the other split's history", s.cursor() == (4, 1))
        finally:
            rt.finish_quit(s)


def test_split_history_diverges_and_reuses_slot():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "split-history.txt")
        rt.write_file(path, b"one\ntwo\nthree\nfour\nfive\nsix\n")
        s = rt.Session(path, rows=12, cols=80)
        try:
            s.send(b"2G4G\x0f:vsplit\r\x09")
            check("a split inherits a pending live resume", s.cursor() == (4, 41))
            s.send(b"5G6G\x17h\x09")
            check("new jumps in the split do not replace the source's resume", s.cursor() == (4, 1))
            s.send(b"3G\x17l:close\r:vsplit\r\x0f")
            check("a reused split slot contains only the new source's history", s.cursor() == (4, 41))
            s.send(b"\x09")
            check("the reused split resumes at its own live position", s.cursor() == (3, 41))
        finally:
            s.send(b":qa!\r")
            check("split history test exits cleanly", s.close() == 0)


def test_tab_history_diverges_and_reuses_slot():
    with tempfile.TemporaryDirectory() as tmp:
        first, other = (os.path.join(tmp, name) for name in ("first.txt", "other.txt"))
        rt.write_file(first, b"first buffer\nsecond\nthird\nfourth\nfifth\n")
        rt.write_file(other, b"other buffer\n")
        s = rt.Session(first, rows=12, cols=80)
        try:
            s.send(f"2G4G:tabnew {other}\r")
            s.output.clear()
            s.send(b"\x0f")
            check("a new tab can traverse into the inherited buffer",
                  s.cursor() == (3, 1) and b"first buffer" in s.output)
            s.send(b"3G5GgT\x0f")
            check("a tab does not see jumps made in another tab", s.cursor() == (3, 1))
            s.send(b"\x09gt:tabclose\r")
            s.send(f":tabnew {other}\r\x0f")
            check("a reused tab slot does not retain its previous jumps", s.cursor() == (3, 1))
            s.output.clear()
            s.send(b"\x09")
            check("cross-buffer traversal returns to the active tab's document",
                  s.cursor() == (2, 1) and b"other buffer" in s.output)
        finally:
            s.send(b":qa!\r")
            check("tab history test exits cleanly", s.close() == 0)


def test_cross_buffer_resume_after_split_edit():
    with tempfile.TemporaryDirectory() as tmp:
        first, other = (os.path.join(tmp, name) for name in ("first.txt", "other.txt"))
        rt.write_file(first, "abéc\nnext\n")
        rt.write_file(other, b"origin buffer\nother line\n")
        s = rt.Session(first, rows=12, cols=80)
        try:
            s.send(f"lllmA:e {other}\rj`A:vsplit\r\x0f")
            s.send(b"\x17h0x\x17l\x09x:w\r")
            with open(first, "rb") as handle:
                check("forward resume avoids a stale newline after an edit in another split",
                      handle.read() == "bé\nnext\n".encode())
            with open(other, "rb") as handle:
                check("forward resumes in the edited buffer, not the jump origin",
                      handle.read() == b"origin buffer\nother line\n")
        finally:
            s.send(b":qa!\r")
            check("split edit resume test exits cleanly", s.close() == 0)


def test_counted_navigation():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "counted.txt")
        rt.write_file(path, b"one\ntwo\nthree\nfour\nfive\n")
        s = rt.Session(path)
        try:
            s.send(b"2G3G4G5G2\x0f")
            check("counted backward jump visits two distinct destinations", s.cursor() == (3, 1))
            s.send(b"2\x09")
            check("counted forward jump resumes at the original live location", s.cursor() == (5, 1))
            s.send(b"999999999999999999\x0f")
            check("an excessive backward count stops at the oldest destination", s.cursor() == (1, 1))
            s.send(b"999999999999999999\x09")
            check("an excessive forward count stops at the remembered location", s.cursor() == (5, 1))
            s.send(b"``")
            check("counted jump keeps the command's origin as previous context", s.cursor() == (1, 1))
        finally:
            rt.finish_quit(s)


def test_counted_cross_buffer_navigation():
    with tempfile.TemporaryDirectory() as tmp:
        first, other = (os.path.join(tmp, name) for name in ("first.txt", "other.txt"))
        rt.write_file(first, b"first buffer\nfirst line\nlast line\n")
        rt.write_file(other, b"other buffer\nother line\n")
        s = rt.Session(first)
        try:
            s.send(f"jmA:e {other}\rjllmB:b 1\r`B`Aj0iNEW-\x1b")
            s.output.clear()
            s.send(b"2\x0f")
            check("counted jump lands without opening an intermediate buffer",
                  s.cursor() == (2, 1) and b"first line" in s.output and b"other line" not in s.output)
            s.output.clear()
            s.send(b"\x09")
            check("history can step forward through the intermediate buffer",
                  s.cursor() == (2, 3) and b"other line" in s.output)
            s.output.clear()
            s.send(b"\x09")
            check("history returns to the original dirty resume location",
                  s.cursor() == (3, 4) and b"NEW-last line" in s.output)
        finally:
            rt.finish_quit(s)


def test_history_skips_normalized_duplicates():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "shortened.txt")
        rt.write_file(path, b"one\ntwo\nthree\nfour\n")
        s = rt.Session(path)
        try:
            s.send(b"2G3G4G:2,4d\rl\x0f")
            check("history clamps a stale origin after text is removed", s.cursor() == (2, 1))
            s.send(b"\x0f")
            check("backward skips a second origin clamped to the current position", s.cursor() == (1, 1))
            s.send(b"\x09")
            check("forward reaches the remaining distinct origin", s.cursor() == (2, 1))
            s.send(b"\x09")
            check("forward skips the clamped duplicate and reaches the live position",
                  s.cursor() == (1, 2))
            s.send(b"2\x0f")
            check("a normalized duplicate does not consume a backward count", s.cursor() == (1, 1))
            s.send(b"2\x09")
            check("a normalized duplicate does not consume a forward count", s.cursor() == (1, 2))
        finally:
            rt.finish_quit(s)


def test_live_resume_preserves_previous_context():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "resume.txt")
        rt.write_file(path, b"one\ntwo\nthree\nfour\n")
        s = rt.Session(path)
        try:
            s.send(b"2G4Gkk\x0f\x09")
            check("forward reaches the live position shared by a history origin", s.cursor() == (2, 1))
            s.send(b"j\x09")
            check("a duplicate resume needs no extra forward step", s.cursor() == (3, 1))
            s.send(b"``")
            check("resuming at the same position does not overwrite the previous context",
                  s.cursor() == (1, 1))
        finally:
            rt.finish_quit(s)


def test_history_resumes_after_buffer_deletion():
    with tempfile.TemporaryDirectory() as tmp:
        first, other = (os.path.join(tmp, name) for name in ("first.txt", "deleted.txt"))
        rt.write_file(first, b"one\ntwo\nthree\nfour\n")
        rt.write_file(other, b"buffer to delete\n")
        s = rt.Session(first)
        try:
            s.send(f"2G3G:e {other}\r\x0f:bd 2\r")
            s.send(b"\x09j\x0f")
            check("forward over a deleted resume returns to live history", s.cursor() == (2, 1))
            s.send(b"\x09")
            check("new traversal can resume at the new live position", s.cursor() == (3, 1))
        finally:
            rt.finish_quit(s)


def test_cross_buffer_history_ends_visual_selection():
    with tempfile.TemporaryDirectory() as tmp:
        first, other = (os.path.join(tmp, name) for name in ("first.txt", "other.txt"))
        rt.write_file(first, b"first buffer\nmarked line\n")
        rt.write_file(other, b"other buffer\nother line\n")
        s = rt.Session(first)
        try:
            s.send(f"jlmA:e {other}\rl`Av")
            s.output.clear()
            s.send(b"\x0f")
            check("cross-buffer history returns without the selection from the visited buffer",
                  s.cursor() == (1, 2) and b"other buffer" in s.output)
            s.send(b"v")
            s.output.clear()
            s.send(b"\x1e")
            check("switching to the alternate buffer also drops the previous view's selection",
                  s.cursor() == (2, 2) and b"marked line" in s.output)
        finally:
            rt.finish_quit(s)


def test_history_keeps_resume_in_temporary_oil():
    with tempfile.TemporaryDirectory() as tmp:
        first, other, listing = (os.path.join(tmp, name) for name in ("first.txt", "other.txt", "listing"))
        rt.write_file(first, b"first buffer\nmarked line\n")
        rt.write_file(other, b"other buffer\nresume here\n")
        os.mkdir(listing)
        rt.write_file(os.path.join(listing, "entry.txt"), b"entry\n")
        for option, message in (("", b"Close Oil before jumping"),
                                ("--float ", b"Close floating Oil before jumping")):
            s = rt.Session(first, rows=14, cols=100)
            try:
                s.send(f"jlmA:e {other}\rjl`A:Oil {option}{listing}\r")
                s.output.clear()
                s.send(b"\x0f")
                check(f"backward history cannot leave Oil {option}",
                      message in s.output and b"entry.txt" in s.output)
                s.output.clear()
                s.send(b"Gq\x0f")
                check("motions in Oil do not add an origin to document history",
                      s.cursor() == (2, 2) and b"resume here" in s.output)
                s.send(f":Oil {option}{listing}\r")
                s.output.clear()
                s.send(b"\x09")
                check(f"forward history cannot consume the saved resume in Oil {option}",
                      message in s.output and b"entry.txt" in s.output)
                s.output.clear()
                s.send(b"q\x09")
                check("closing Oil lets history return to the original resume",
                      s.cursor() == (2, 2) and b"marked line" in s.output)
            finally:
                rt.finish_quit(s)


def test_history_skips_suspended_document():
    with tempfile.TemporaryDirectory() as tmp:
        first, other, listing = (os.path.join(tmp, name) for name in ("first.txt", "other.txt", "listing"))
        rt.write_file(first, b"first buffer\nolder origin\nmarked line\n")
        rt.write_file(other, b"other buffer\nnewer origin\n")
        os.mkdir(listing)
        rt.write_file(os.path.join(listing, "entry.txt"), b"entry\n")
        s = rt.Session(first, rows=14, cols=100)
        try:
            s.send(f"2G3GmA:e {other}\rj`A:Oil {listing}\r:b 2\rk")
            s.output.clear()
            s.send(b"'A")
            check("a file mark cannot target a suspended document's listing",
                  s.cursor() == (1, 1) and b"Target is suspended in Oil" in s.output)
            s.output.clear()
            s.send(b"2\x0f")
            check("counted history skips origins in the suspended document",
                  s.cursor() == (2, 1) and b"newer origin" in s.output and b"entry.txt" not in s.output)
            s.output.clear()
            s.send(b":b 1\rq\x0f")
            check("closing the parked listing makes its history reachable again",
                  s.cursor() == (2, 1) and b"older origin" in s.output)
        finally:
            rt.finish_quit(s)


def test_quickfix_jump_returns_to_origin():
    with tempfile.TemporaryDirectory() as tmp:
        first, target = (os.path.join(tmp, name) for name in ("source.txt", "target.txt"))
        rt.write_file(first, b"start here\nnext line\n")
        rt.write_file(target, b"other file\nneedle\nlast line\n")
        s = rt.Session(first)
        try:
            listing = os.path.join(tmp, "listing")
            os.mkdir(listing)
            s.send(f"l:grep needle {target}\r:Oil --float {listing}\r")
            s.output.clear()
            s.send(b":cfirst\r")
            check("quickfix cannot jump through a floating Oil overlay",
                  b"Close floating Oil before jumping" in s.output and b"other file" not in s.output)
            s.send(b"q:cfirst\r")
            check("quickfix reaches the matching line", s.cursor() == (2, 1) and b"other file" in s.output)
            s.output.clear()
            s.send(b"\x0f")
            check("quickfix jump can return to its origin", s.cursor() == (1, 2) and b"start here" in s.output)
            s.output.clear()
            s.send(b"\x09")
            check("quickfix jump can return forward", s.cursor() == (2, 1) and b"other file" in s.output)
        finally:
            rt.finish_quit(s)


def test_make_quickfix_reveals_folded_diagnostic():
    with tempfile.TemporaryDirectory() as tmp:
        target = os.path.join(tmp, "source:42:part.txt")
        rt.write_file(target, b"start\nmiddle\nfolded diagnostic\nlast\n")
        rt.write_file(os.path.join(tmp, "missing.c"), b"wrong diagnostic target\n")
        rt.write_file(os.path.join(tmp, "Makefile"),
                      b"broken:\n"
                      b"\t@printf 'missing.c\\000suffix:1: error: malformed\\n' >&2\n"
                      b"\t@printf 'source:42:part.txt:3:4: error: synthetic\\n' >&2; exit 2\n")
        s = rt.Session(target, rows=12, cols=110)
        try:
            s.send(b"3zf")
            s.output.clear()
            s.send(f":cd {tmp}\r:make broken\r")
            check("make keeps the target folded before jumping",
                  b"make failed" in s.output and b"folded diagnostic" not in s.output)
            s.output.clear()
            s.send(b":cfirst\r")
            check("quickfix reveals and jumps to a diagnostic with a colon in the filename",
                  s.cursor() == (3, 4) and b"folded diagnostic" in s.output)
            s.output.clear()
            s.send(b":copen extra\r")
            check("invalid copen leaves the quickfix panel closed",
                  b"Unknown command" in s.output and b"+ Quickfix " not in s.output)
        finally:
            rt.finish_quit(s)


def main():
    rt.EDITOR = os.environ.get("VIMLITE_EDITOR", "./vimlite")
    path = os.path.join(tempfile.mkdtemp(), "jumps.c")
    with open(path, "wb") as handle:
        handle.write(b"alpha\nbeta\ngamma\n")

    s = rt.Session(path)
    time.sleep(0.4)
    s.drain(0.3)
    check("initial", s.cursor() == (1, 1))
    s.send(b"G")
    time.sleep(0.3)
    check("goto-last", s.cursor() == (4, 1))

    s.send(b"gg")
    time.sleep(0.3)
    s.drain(0.3)
    check("goto-first", s.cursor() == (1, 1))

    s.send(b"\x0f")
    time.sleep(0.3)
    s.drain(0.3)
    check("ctrl-o", s.cursor() == (4, 1))
    check("jump-status", b"jump" in bytes(s.output))

    s.send(b"\x09")
    time.sleep(0.3)
    s.drain(0.3)
    check("ctrl-i", s.cursor() == (1, 1))

    s.close()
    test_deleted_buffer_identities()
    test_history_wraps()
    test_branch_from_shortened_origin_keeps_oldest_jump()
    test_live_position_and_branch()
    test_clearjumps_is_window_local()
    test_split_history_diverges_and_reuses_slot()
    test_tab_history_diverges_and_reuses_slot()
    test_counted_navigation()
    test_counted_cross_buffer_navigation()
    test_cross_buffer_resume_after_split_edit()
    test_history_skips_normalized_duplicates()
    test_live_resume_preserves_previous_context()
    test_history_resumes_after_buffer_deletion()
    test_cross_buffer_history_ends_visual_selection()
    test_history_keeps_resume_in_temporary_oil()
    test_history_skips_suspended_document()
    test_quickfix_jump_returns_to_origin()
    test_make_quickfix_reveals_folded_diagnostic()
    print(f"{checks - len(failures)}/{checks} jumplist tests passed")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
