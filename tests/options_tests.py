#!/usr/bin/env python3
"""PTY regressions for Ex option parsing and editor behavior."""

import os
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run_tests as rt


def test_line_numbers():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "options.txt")
        rt.write_file(path, b"alpha\nbeta\ngamma\n")
        s = rt.Session(path, rows=10, cols=40)
        try:
            rt.check(b"1 alpha" not in s.output, "number was on by default")
            s.output.clear()
            s.send(b":set number\r")
            rt.check(b"number on" in s.output, "number did not report being enabled")
            rt.check(b"1 alpha" in s.output and b"3 gamma" in s.output, "missing absolute numbers")
            rt.cursor_is(s, 1, 3, "number should shift the cursor past the gutter")
            s.send(b"G")
            rt.cursor_is(s, 4, 3, "the gutter should be accounted for after motion")

            s.output.clear()
            s.send(b":set nonumber\r")
            rt.check(b"number off" in s.output, "number did not report being disabled")
            rt.check(b"1 alpha" not in s.output and b"alpha" in s.output, "gutter was not removed")
            s.send(b"gg")
            s.output.clear()
            s.send(b":set relativenumber\r")
            rt.check(b"relativenumber on" in s.output, "relative numbering did not report being enabled")
            rt.check(b"0 alpha" in s.output and b"1 beta" in s.output and b"2 gamma" in s.output,
                     "relative numbering did not display distances from the first line")
            s.output.clear()
            s.send(b"j")
            rt.check(b"1 alpha" in s.output and b"0 beta" in s.output and b"1 gamma" in s.output,
                     "relative numbers did not follow the cursor")
            s.output.clear()
            s.send(b":set norelativenumber\r")
            rt.check(b"relativenumber off" in s.output, "relative numbering did not report being disabled")
            rt.cursor_is(s, 2, 1, "relative numbering enabled absolute numbering as a side effect")

            s.output.clear()
            s.send(b":set number rnu\r")
            rt.check(b"1 alpha" in s.output and b"2 beta" in s.output and b"1 gamma" in s.output,
                     "combined numbering did not use absolute numbering only on the current line")
            s.output.clear()
            s.send(b":set nornu\r")
            rt.check(b"3 gamma" in s.output, "disabling relative numbers disabled absolute numbers too")
        finally:
            rt.finish_quit(s)


def test_option_boundaries():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "boundary.txt")
        rt.write_file(path, b"alpha\n")
        s = rt.Session(path, rows=10, cols=56)
        try:
            for cmd, message in ((b"settings number", b"Unknown command"),
                                 (b"set! number", b"Unknown command"),
                                 (b"set numbered", b"Invalid option")):
                s.output.clear()
                s.send(b":" + cmd + b"\r")
                rt.check(message in s.output, f"{cmd!r} was not rejected")
                rt.cursor_is(s, 1, 1, f"{cmd!r} incorrectly enabled numbers")
            s.send(b":se nu!  \r")
            rt.cursor_is(s, 1, 3, "the short command and option did not toggle numbers on")
            for cmd in (b"nonumbered", b"nonu!"):
                s.output.clear()
                s.send(b":set " + cmd + b"\r")
                rt.check(b"Invalid option" in s.output, f"{cmd!r} was not rejected")
                rt.cursor_is(s, 1, 3, f"{cmd!r} changed numbers")
            s.send(b":set number!\r")
            rt.cursor_is(s, 1, 1, "the long option did not toggle numbers off")
        finally:
            rt.finish_quit(s)


def test_numeric_options():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "indent.txt")
        rt.write_file(path, b"\titem\nline\n")
        s = rt.Session(path, rows=10, cols=56)
        try:
            s.send(b"l:set tabstop=6  ts=4 et shiftwidth=5 sw=3  \r")
            rt.cursor_is(s, 1, 5, "tabstop assignments did not take effect in order")
            for opt in (b"tabstop", b"ts=", b"tabstop=letters", b"ts=3oops", b"tabstopx=2",
                        b"ts=-5", b"tabstop=18446744073709551616", b"shiftwidth=bad", b"sw=2x"):
                s.output.clear()
                s.send(b":set " + opt + b"\r")
                rt.check(b"Invalid option" in s.output, f"{opt!r} was not rejected")
                rt.cursor_is(s, 1, 5, f"{opt!r} changed tabstop")
            s.output.clear()
            s.send(b":set ts=7 numberish number\r")
            rt.check(b"Invalid option" in s.output, "the first invalid operand was ignored")
            rt.cursor_is(s, 1, 8, "an error rolled back an earlier operand or applied a later one")
            s.send(b":set tabstop=99\r")
            rt.cursor_is(s, 1, 17, "a valid large tabstop did not clamp to 16")
            s.send(b":set ts=0\r")
            rt.cursor_is(s, 1, 2, "zero tabstop did not clamp to 1")
            s.send(b">>:w\r")
            rt.check_file(path, b"   \titem\nline\n", "shiftwidth and expandtab disagreed with :set")
        finally:
            rt.finish_quit(s)


def test_queries_and_pasted_separators():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "query.txt")
        rt.write_file(path, b"\tAlpha\nAlpha\n")
        s = rt.Session(path, rows=10, cols=56)
        try:
            for command, message in ((b"nu?", b"number off"), (b"noic?", b"ignorecase off")):
                s.output.clear()
                s.send(b":set " + command + b"\r")
                rt.check(message in s.output, "query did not report the current boolean value")
            rt.cursor_is(s, 1, 1, "query enabled numbering")

            s.output.clear()
            s.send(b":\x1b[200~set\tts=4\t nu \tshiftwidth=6\tsw?\x1b[201~\r")
            rt.check(b"shiftwidth=6" in s.output, "tab-delimited options were not processed in order")
            s.output.clear()
            s.send(b"l:set ts?\r")
            rt.check(b"tabstop=4" in s.output, "numeric alias did not report the assigned value")
            rt.cursor_is(s, 1, 7, "query changed the tab geometry or numbering")

            s.send(b":set hlsearch\r/Alpha\r:nohlsearch\r")
            s.output.clear()
            s.send(b":set hls?\r")
            rt.check(b"hlsearch on" in s.output, "query did not report the enabled option")
            rt.check(b"\x1b[43mAlpha" not in s.output, "query restored suppressed highlighting")
            s.output.clear()
            s.send(b":set ts?garbage nonumber\r")
            rt.check(b"Invalid option" in s.output and b"1 " in s.output,
                     "invalid query did not prevent subsequent operands")
        finally:
            rt.finish_quit(s)


def test_search_options():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "ignorecase.txt")
        rt.write_file(path, b"Alpha beta ALPHA\naway")
        s = rt.Session(path, rows=10, cols=56)
        try:
            s.send(b":set ignorecase\r")
            rt.check(b"ignorecase on" in s.output, "ignorecase did not report being enabled")
            s.output.clear()
            s.send(b":set nows\rG$/alpha\r")
            rt.check(b"pattern not found" in s.output, "nows did not stop search at end of file")
            s.output.clear()
            s.send(b":set ws hlsearch\r/alpha\r")
            rt.cursor_is(s, 1, 1, "ws did not restore wrapping or the case-insensitive match failed")
            highlight = b"\x1b[43mAlpha"
            rt.check(highlight in s.output, "hlsearch did not highlight the match")
            s.send(b":nohlsearch\r")
            s.output.clear()
            s.send(b":set hls\r")
            rt.check(highlight in s.output.rsplit(b"\x1b[H", 1)[-1],
                     "setting hlsearch did not restore temporarily suppressed highlighting")
            s.output.clear()
            s.send(b":set hls!\r")
            rt.check(highlight not in s.output.rsplit(b"\x1b[H", 1)[-1],
                     "toggling hlsearch did not remove match highlighting")
            s.output.clear()
            s.send(b":set noignorecase\r")
            rt.check(b"ignorecase off" in s.output, "ignorecase did not report being disabled")
            s.output.clear()
            s.send(b"G$/alpha\r")
            rt.check(b"pattern not found" in s.output, "the search remained case-insensitive")
        finally:
            rt.finish_quit(s)


def test_hidden_option_aliases():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "first.txt")
        other = os.path.join(tmp, "other.txt")
        rt.write_file(path, b"first\n")
        rt.write_file(other, b"secondary buffer\n")
        s = rt.Session(path, rows=10, cols=56)
        try:
            s.send(f":e {other}\r:b 1\riDIRTY-\x1b")
            s.output.clear()
            s.send(b":set hid\r:b 2\r")
            rt.check(b"secondary buffer" in s.output, "hid did not allow leaving a modified buffer")
            s.output.clear()
            s.send(b":b 1\r:set nohid\r:b 2\r")
            rt.check(b"DIRTY-first" in s.output, "switching away with hid lost unsaved edits")
            rt.check(b"No write since last change" in s.output,
                     "nohid did not protect the modified buffer")
        finally:
            rt.finish_quit(s)


def main():
    rt.EDITOR = os.environ.get("VIMLITE_EDITOR", "./vimlite")
    tests = (test_line_numbers, test_option_boundaries, test_numeric_options,
             test_queries_and_pasted_separators, test_search_options, test_hidden_option_aliases)
    failed = 0
    for test in tests:
        try:
            test()
            print("ok  ", test.__name__)
        except AssertionError as error:
            failed += 1
            print("FAIL", test.__name__, error)
    print(f"{len(tests) - failed}/{len(tests)} option tests passed")
    return int(failed != 0)


if __name__ == "__main__":
    sys.exit(main())
