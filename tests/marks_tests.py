#!/usr/bin/env python3
"""Regression tests for named marks."""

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


def test_buffer_marks():
    with tempfile.TemporaryDirectory() as tmp:
        original, other, replacement = (os.path.join(tmp, name) for name in ("original.txt", "other.txt", "new.txt"))
        for path, text in ((original, b"first buffer\n  target word\n"),
                           (other, b"other buffer\nanother line\n"),
                           (replacement, b"recycled slot\n")):
            rt.write_file(path, text)
        s = rt.Session(original)
        try:
            s.send(f"jlllmamA:e {other}\r")
            s.output.clear()
            s.send(b":'Adelete\r")
            check("Ex refuses a mark in another buffer",
                  b"Invalid line range" in s.output and s.cursor() == (1, 1))
            s.output.clear()
            s.send(b"`a")
            check("lowercase mark is local to its buffer",
                  b"Mark not set" in s.output and s.cursor() == (1, 1))
            s.send(b"`A")
            check("uppercase exact mark crosses buffers", s.cursor() == (2, 4))
            s.send(b"\x0f")
            check("Ctrl-O undoes an uppercase mark jump", s.cursor() == (1, 1))
            s.send(b"'A")
            check("linewise mark reaches first nonblank", s.cursor() == (2, 3))
            s.send(f":b 2\r:bwipeout 1\r:e {replacement}\r")
            s.output.clear()
            s.send(b"`A")
            check("uppercase mark does not follow a recycled slot",
                  b"Mark not set" in s.output and b"recycled slot" in s.output)
        finally:
            rt.finish_quit(s)


def test_file_mark_respects_dirty_buffer():
    with tempfile.TemporaryDirectory() as tmp:
        first, other = (os.path.join(tmp, name) for name in ("first.txt", "other.txt"))
        rt.write_file(first, b"first buffer\nmarked line\n")
        rt.write_file(other, b"other buffer\n")
        s = rt.Session(first, rows=12, cols=80)
        try:
            s.send(f"jllmA:e {other}\riDIRTY-\x1b")
            s.output.clear()
            s.send(b"`A")
            check("file mark does not abandon the only view of a dirty buffer",
                  s.cursor() == (1, 6) and b"No write since last change" in s.output)
            s.output.clear()
            s.send(b":normal 'Ax\r")
            check("a dirty-buffer refusal stops the remaining replay keys",
                  s.cursor() == (1, 6) and b"No write since last change" in s.output)
            s.send(b":vsplit\r")
            s.output.clear()
            s.send(b"`A")
            check("file mark can leave a dirty buffer still shown in another split",
                  s.cursor() == (2, 43) and b"first.txt" in s.output)
            s.output.clear()
            s.send(b"\x17h")
            check("the other split retains the dirty text and its own cursor",
                  s.cursor() == (1, 6) and b"DIRTY-other buffer" in s.output)
        finally:
            s.send(b":qa!\r")
            check("dirty mark test exits cleanly", s.close() == 0)


def test_utf8_after_shared_buffer_edit():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "shared.txt")
        original = b"aBx\n"
        rt.write_file(path, original)
        s = rt.Session(path, rows=12, cols=80)
        try:
            # The other view's saved cursor and this buffer's mark both
            # name byte 1, now a continuation byte of the inserted scalar.
            s.send("lma:vsplit\r0ié\x1b")
            s.send(b"\x17hx:w\r")
            with open(path, "rb") as handle:
                check("shared view restores at a scalar boundary", handle.read() == original)
            s.send("0ié\x1b`ax:w\r")
            with open(path, "rb") as handle:
                check("exact mark after an edit lands at a scalar boundary", handle.read() == original)
        finally:
            s.send(b":qa!\r")
            check("shared mark test exits cleanly", s.close() == 0)


def test_shared_view_restores_after_shortening():
    with tempfile.TemporaryDirectory() as tmp:
        for suffix, boundary in ((b"\nnext\n", "newline"), (b"", "EOF")):
            path = os.path.join(tmp, boundary + ".txt")
            rt.write_file(path, "aéc".encode() + suffix)
            s = rt.Session(path, rows=12, cols=80)
            try:
                # Removing c leaves the other pane's saved offset at EOL.
                s.send(b"ll:vsplit\rx\x17hx:w\r")
                with open(path, "rb") as handle:
                    check(f"restored view at stale {boundary} can edit the last scalar",
                          handle.read() == b"a" + suffix)
            finally:
                s.send(b":qa!\r")
                check("shortened shared view test exits cleanly", s.close() == 0)


def test_shortened_buffer_mark():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "shorten.txt")
        rt.write_file(path, b"one\ntwo\nthree\n")
        s = rt.Session(path)
        try:
            s.send(b"3Gllma:2,3d\r`a")
            check("exact mark clamps after text is removed", s.cursor() == (2, 1))
        finally:
            rt.finish_quit(s)


def test_reloaded_unterminated_mark():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "reload.txt")
        rt.write_file(path, b"header\noriginal target\n")
        s = rt.Session(path)
        try:
            s.send(b"lllmbjllma")
            for keys, case in ((b"`a", "past"), (b"`b", "exactly at")):
                rt.write_file(path, "aé")
                s.send(b":e!\r" + keys + b"x:w\r")
                with open(path, "rb") as handle:
                    check(f"stale offset {case} EOF lands on the last scalar",
                          handle.read() == b"a")
        finally:
            rt.finish_quit(s)


def test_mark_recovers_after_undo_and_redo():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "undo.txt")
        rt.write_file(path, "abéc\nnext\n")
        s = rt.Session(path)
        try:
            # Removing 'a' leaves the stored byte offset on the newline.
            s.send(b"lllma0x`a")
            check("exact mark on a stale newline lands on the last scalar", s.cursor() == (1, 3))
            s.send(b"u`a")
            check("undo restores the original exact position", s.cursor() == (1, 4))
            s.send(b"\x12`ax:w\r")
            with open(path, "rb") as handle:
                check("redo lets the mark edit on the shortened line", handle.read() == "bé\nnext\n".encode())
        finally:
            rt.finish_quit(s)


def test_linewise_mark_on_whitespace_only_lines():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "blank.txt")
        rt.write_file(path, b"first\n   \n   ")
        s = rt.Session(path)
        try:
            s.send(b"jmajmbgg'ax'bx:w\r")
            with open(path, "rb") as handle:
                check("linewise marks land on editable whitespace before newline and EOF",
                      handle.read() == b"first\n  \n  ")
        finally:
            rt.finish_quit(s)


def test_previous_context_mark():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "context.txt")
        rt.write_file(path, b"first\n  second\n  third\nfourth\n")
        s = rt.Session(path)
        try:
            s.send(b"jlllm'j\x0f")
            check("setting previous context adds a jump origin", s.cursor() == (2, 4))
            s.send(b"\x09m`j'`")
            check("apostrophe-backtick jumps to the first nonblank of previous context",
                  s.cursor() == (3, 3))
            s.send(b"`'")
            check("backtick-apostrophe jumps to the exact previous context", s.cursor() == (4, 4))
            s.send(b":''d\r:w\r")
            with open(path, "rb") as handle:
                check("Ex can address the previous-context line",
                      handle.read() == b"first\n  second\nfourth\n")
        finally:
            rt.finish_quit(s)


def test_previous_context_is_window_local():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "split-context.txt")
        rt.write_file(path, b"first\nsecond\nthird\nfourth\n")
        s = rt.Session(path, rows=12, cols=80)
        try:
            s.send(b"jllm':vsplit\rj0``")
            check("a split inherits the source's exact previous context", s.cursor() == (2, 43))
            s.send(b"jj0m`k``")
            check("the new split can set its own previous context", s.cursor() == (4, 41))
            s.send(b"\x17hk0``")
            check("the other split still has its own previous context", s.cursor() == (2, 3))
        finally:
            s.send(b":qa!\r")
            check("split context test exits cleanly", s.close() == 0)


def test_replayed_mark_jump_reveals_fold():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "folded.txt")
        rt.write_file(path, b"head\nfirst body\nsecond body\noutside\n")
        s = rt.Session(path)
        try:
            s.send(b"jmagg3zf")
            s.output.clear()
            s.send(b":normal `aj\r")
            check("movement after a replayed mark jump starts inside the opened fold",
                  s.cursor() == (3, 1) and b"second body" in s.output)
        finally:
            rt.finish_quit(s)


def test_failed_mark_stops_replay():
    with tempfile.TemporaryDirectory() as tmp:
        first, other = (os.path.join(tmp, name) for name in ("first.txt", "other.txt"))
        rt.write_file(first, b"first line\nmarked line\n")
        original = b"other buffer\n"
        rt.write_file(other, original)
        s = rt.Session(first)
        try:
            # Record while a is set, then replay somewhere without that local mark.
            s.send(f"jmaqb`axqu:e {other}\r")
            s.output.clear()
            s.send(b"'\x1b")
            check("escaping a pending mark does not report an unset mark",
                  b"Mark not set" not in s.output)
            for keys, mode in ((b":normal `ax\r", "Normal"),
                               (b":normal v'zx\r", "Visual"),
                               (b"@b", "macro")):
                s.output.clear()
                s.send(keys)
                check(f"an unset mark reports failure during {mode} replay",
                      b"Mark not set" in s.output and b"macro played" not in s.output)
                if mode == "Visual":
                    s.send(b"\x1b")
            s.send(b":w\r")
            with open(other, "rb") as handle:
                check("failed mark replays never execute the following edit",
                      handle.read() == original)
        finally:
            rt.finish_quit(s)


def test_failed_mark_stops_oil_replay():
    with tempfile.TemporaryDirectory() as tmp:
        for name in ("a.txt", "b.txt"):
            rt.write_file(os.path.join(tmp, name), b"entry")
        s = rt.Session(tmp, rows=12, cols=80)
        try:
            s.send(b"gg")
            origin = s.cursor()
            s.output.clear()
            s.send(b":normal 'zj\r")
            check("an unset mark in Oil stops replay before moving to another entry",
                  b"Mark not set" in s.output and s.cursor() == origin)
        finally:
            rt.finish_quit(s)


def test_local_marks_survive_oil_roundtrip():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "document.txt")
        listing = os.path.join(tmp, "listing")
        os.mkdir(listing)
        rt.write_file(path, b"first\nsecond\nmarked\n")
        rt.write_file(os.path.join(listing, "entry.txt"), b"entry\n")
        s = rt.Session(path)
        try:
            s.send(f"jjllma:Oil {listing}\r")
            s.output.clear()
            s.send(b"'a")
            check("Oil cannot see a mark in the suspended document",
                  b"Mark not set" in s.output and b"entry.txt" in s.output)
            s.send(b"maq0`a")
            check("Oil's lowercase mark does not overwrite the document mark",
                  s.cursor() == (3, 3))
            s.send(f":Oil {listing}\r")
            s.output.clear()
            s.send(b"'a")
            check("reopening Oil does not reuse the old listing's marks",
                  b"Mark not set" in s.output and b"entry.txt" in s.output)
        finally:
            s.send(b":qa!\r")
            s.close()


def test_document_marks_are_blocked_in_temporary_oil():
    with tempfile.TemporaryDirectory() as tmp:
        first, other, listing = (os.path.join(tmp, name) for name in ("first.txt", "other.txt", "listing"))
        rt.write_file(first, b"first buffer\nmarked line\n")
        rt.write_file(other, b"background buffer\nresume here\n")
        os.mkdir(listing)
        rt.write_file(os.path.join(listing, "entry.txt"), b"entry\n")
        for option, message in (("", b"Close Oil before jumping"),
                                ("--float ", b"Close floating Oil before jumping")):
            s = rt.Session(first, rows=14, cols=100)
            try:
                s.send(f"jllmA:e {other}\rjlmB:Oil {option}{listing}\r")
                for keys in (b"'A", b"'B", b"mB"):
                    s.output.clear()
                    s.send(keys)
                    check(f"{keys!r} cannot access a file mark in Oil {option}",
                          message in s.output and b"entry.txt" in s.output)
                s.send(b"q")
                check("the refused mark jump preserves the suspended cursor", s.cursor() == (2, 2))
                s.send(b"0`B")
                check("the listing did not overwrite the suspended buffer's mark", s.cursor() == (2, 2))
                s.output.clear()
                s.send(b"`A")
                check("the file mark still jumps after closing Oil",
                      s.cursor() == (2, 3) and b"marked line" in s.output)
            finally:
                rt.finish_quit(s)


def test_file_mark_ends_visual_selection():
    with tempfile.TemporaryDirectory() as tmp:
        first, other = (os.path.join(tmp, name) for name in ("first.txt", "other.txt"))
        rt.write_file(first, b"first buffer\nmarked line\n")
        rt.write_file(other, b"other buffer\n")
        s = rt.Session(first)
        try:
            s.send(f"jlmA:e {other}\rvl")
            s.output.clear()
            s.send(b"`A")
            check("a cross-buffer mark jumps without highlighting the old selection",
                  s.cursor() == (2, 2) and b"marked line" in s.output)
        finally:
            rt.finish_quit(s)


def test_relative_ex_addresses():
    original = b"alpha\nbeta\ngamma\ndelta\nepsilon\n"
    cases = (
        ("semicolon rebases offsets", b"3G:2;+d\r", b"alpha\ndelta\nepsilon\n"),
        ("comma preserves the current base", b"3G:2,+d\r", b"alpha\nepsilon\n"),
        ("repeated signed offsets", b"3G:- -,+ +0d\r", b"epsilon\n"),
        ("omitted endpoint uses current line", b"3G:2,d\r", b"alpha\ndelta\nepsilon\n"),
        ("additional addresses leave the final pair", b":1,2,3d\r", b"alpha\ndelta\nepsilon\n"),
        ("named mark and offset", b"2Gllma4GmA:'a+,'Adelete\r", b"alpha\nbeta\nepsilon\n"),
        ("dollar targets the last real line", b":$d\r", b"alpha\nbeta\ngamma\ndelta\n"),
    )
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "addresses.txt")
        for name, keys, expected in cases:
            rt.write_file(path, original)
            s = rt.Session(path)
            try:
                s.send(keys + b":w\r")
                with open(path, "rb") as handle:
                    check(name, handle.read() == expected)
            finally:
                rt.finish_quit(s)

        rt.write_file(path, original)
        s = rt.Session(path)
        try:
            s.send(b"3G")
            for command in (b":2,99d\r", b":2,0d\r", b":2;-99d\r", b":+9223372036854775808d\r",
                            b":'zd\r", b":999\r"):
                s.output.clear()
                s.send(command)
                check("invalid address preserves cursor: " + repr(command),
                      b"Invalid line range" in s.output and s.cursor() == (3, 1))
            s.send(b":w\r")
            with open(path, "rb") as handle:
                check("rejected ranges do not modify the file", handle.read() == original)
        finally:
            rt.finish_quit(s)


def test_ex_pattern_reuse():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "patterns.txt")
        original = b"keep1\ndrop-one\nkeep2\ndrop-two\nkeep3\n"
        rt.write_file(path, original)
        s = rt.Session(path)
        try:
            for command in (b":g//d\r", b":%s//changed/g\r", b":v//d\r"):
                s.output.clear()
                s.send(command)
                check("missing pattern is diagnosed: " + repr(command),
                      b"No previous search pattern" in s.output and s.cursor() == (1, 1))
            s.send(b":w\r")
            with open(path, "rb") as handle:
                check("missing pattern does not edit", handle.read() == original)
            # The normal search will match the text introduced by the second
            # substitution, while the separate Ex regex still matches keep3.
            s.send(b"/drop\r:g//d\r/T2\r:1s/k[e]ep/S/\r:2s//T/\rggn")
            check("normal repeat retains its own pattern", s.cursor() == (2, 1))
            s.send(b":%s//L/\r:w\r")
            with open(path, "rb") as handle:
                check("empty Ex patterns reuse only the previous pattern",
                      handle.read() == b"S1\nT2\nL3\n")
        finally:
            rt.finish_quit(s)


def main():
    rt.EDITOR = os.environ.get("VIMLITE_EDITOR", "./vimlite")
    path = os.path.join(tempfile.mkdtemp(), "marks.c")
    with open(path, "wb") as handle:
        handle.write(b"alpha beta\ngamma delta\nsecond line\n")

    s = rt.Session(path)
    time.sleep(0.4)
    s.drain(0.3)
    check("initial-cursor", s.cursor() == (1, 1))

    s.send(b"ll")
    time.sleep(0.2)
    s.drain(0.2)
    check("moved-before-mark", s.cursor() == (1, 3))

    s.send(b"m")
    time.sleep(0.2)
    s.send(b"a")
    time.sleep(0.2)
    s.send(b"jj")
    time.sleep(0.3)
    s.drain(0.3)
    check("moved-after-mark", s.cursor() == (3, 3))

    s.send(b"'")
    time.sleep(0.2)
    s.send(b"a")
    time.sleep(0.3)
    s.drain(0.3)
    check("linewise-mark-jump", s.cursor() == (1, 1))

    s.send(b"jj")
    time.sleep(0.2)
    s.drain(0.2)
    s.send(b"`")
    time.sleep(0.2)
    s.send(b"a")
    time.sleep(0.3)
    s.drain(0.3)
    time.sleep(0.3)
    s.drain(0.3)
    check("exact-mark-jump", s.cursor() == (1, 3))

    s.close()
    test_buffer_marks()
    test_file_mark_respects_dirty_buffer()
    test_utf8_after_shared_buffer_edit()
    test_shared_view_restores_after_shortening()
    test_shortened_buffer_mark()
    test_reloaded_unterminated_mark()
    test_mark_recovers_after_undo_and_redo()
    test_linewise_mark_on_whitespace_only_lines()
    test_previous_context_mark()
    test_previous_context_is_window_local()
    test_replayed_mark_jump_reveals_fold()
    test_failed_mark_stops_replay()
    test_failed_mark_stops_oil_replay()
    test_local_marks_survive_oil_roundtrip()
    test_document_marks_are_blocked_in_temporary_oil()
    test_file_mark_ends_visual_selection()
    test_relative_ex_addresses()
    test_ex_pattern_reuse()
    print(f"{checks - len(failures)}/{checks} mark and Ex address tests passed")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
