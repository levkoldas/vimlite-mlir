#!/usr/bin/env python3
"""PTY tests for modern terminal integrations.

Run as: python3 tests/terminal_integration_tests.py ./vimlite
"""

import base64
import fcntl
import os
import pty
import re
import resource
import signal
import struct
import subprocess
import sys
from pathlib import Path
import tempfile
import termios
import zlib
from contextlib import contextmanager
from urllib.parse import quote_from_bytes
from unittest.mock import patch

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from run_tests import Session, check  # noqa: E402

EDITOR = "./vimlite"
failures = []
tests_run = [0]


def session(caps="", path=None, preload=None, env=None, *, rows=24, cols=80):
    if caps:
        os.environ["VIMLITE_TERM_CAPS"] = caps
    else:
        os.environ.pop("VIMLITE_TERM_CAPS", None)
    if env:
        os.environ.update(env)
    return Session(path=path, rows=rows, cols=cols, preload=preload)


def quit_clean(s):
    s.send(b":q!\r")
    code = s.close()
    check(code == 0, f"editor exited with {code}")


def run(name, fn):
    tests_run[0] += 1
    try:
        fn()
        print(f"ok   {name}")
    except Exception as exc:
        failures.append((name, str(exc)))
        print(f"FAIL {name}: {exc}")


def test_negotiation(tmp):
    path = os.path.join(tmp, "negotiated.txt")
    replies = b"i\x1b[?1u\x1b[?1;2cA"
    s = session(path=path, preload=replies)
    out = bytes(s.output)
    for seq in (b"\x1b[?2004h", b"\x1b[?1006h", b"\x1b[?1004h",
                b"\x1b[>1u", b"\x1b[?2026h"):
        check(seq in out, f"negotiation did not enable {seq!r}")
    check(out.index(b"\x1b[?u") < out.index(b"\x1b[c"), "DA1 query did not follow the kitty query")
    check(b"\x1b[?1u" not in out, "kitty reply leaked into output")
    check(b"\x1b]52;c;?" not in out, "startup queried the system clipboard")
    s.send(b"BC\x1b:w\r")
    quit_clean(s)
    check(Path(path).read_bytes() == b"ABC", "negotiation changed queued keystrokes")


def test_late_device_attributes(tmp):
    s = session(path=os.path.join(tmp, "late-da.txt"))
    try:
        check(b"\x1b[?2004h" not in s.output, "paste was enabled before the terminal reply")
        s.send(b"\x1b[?1;2c")
        check(b"\x1b[?2004h" in s.output, "late device-attributes reply did not enable paste")
        s.send(b"\x1b[?1;2c")
        check(s.output.count(b"\x1b[?2004h") == 1, "a second reply enabled paste twice")
    finally:
        quit_clean(s)


def test_terminal_reply_validation(tmp):
    path = Path(tmp, "terminal-replies.txt")
    # A Kitty reply is one decimal value, not a semicolon-separated list.
    s = session(path=path, preload=b"\x1b[?1;;2c\x1b[?0;1u\x1b[?1;2c")
    try:
        check(b"\x1b[>1u" not in s.output, "malformed Kitty reply enabled keyboard mode")
        s.send(b"\x1b[?0;1u\x1b[?0u")
        check(s.output.count(b"\x1b[>1u") == 1, "valid late Kitty reply did not enable keyboard mode")
    finally:
        quit_clean(s)

    s = session(path=path)
    try:
        s.send(b"\x1b[?1;52;c")
        check(b"\x1b[?2004h" not in s.output, "malformed DA1 reply enabled paste")
        s.send(b"\x1b[?1;52c")
        check(b"\x1b[?2004h" in s.output, "valid DA1 reply did not enable paste")
    finally:
        quit_clean(s)


def test_negotiation_preserves_escape_lookahead_order(tmp):
    path = Path(tmp, "negotiated-escape.txt")
    s = session(path=path, preload=b"iABC\x1b:w\r\x1b[?1;2c")
    try:
        check(path.exists() and path.read_bytes() == b"ABC",
              "Escape lookahead reordered a buffered write command")
    finally:
        quit_clean(s)


def test_input_eof(tmp):
    path = Path(tmp, "eof.txt")
    env = dict(os.environ)
    env.pop("VIMLITE_TERM_CAPS", None)
    for data, status, saved, warning in (
        (b"x" + b"l" * 9000 + b":w\r", 0, b"bc\n", b""),
        (b"x", 1, b"abc\n", b"Input ended with unsaved changes\n"),
        (b"\x1b[200~incomplete paste", 0, b"abc\n", b""),
    ):
        path.write_bytes(b"abc\n")
        result = subprocess.run([EDITOR, path], input=data, env=env,
                                capture_output=True, timeout=3)
        check(result.returncode == status and result.stderr == warning,
              f"unexpected EOF status: {result.returncode}, {result.stderr!r}")
        check(path.read_bytes() == saved, "EOF lost complete input or saved an incomplete edit")
        check(b"\x1b[?25h" in result.stdout and b"\x1b[c" not in result.stdout,
              "nonterminal input ran capability negotiation or skipped teardown")

    empty = subprocess.run([EDITOR], stdin=subprocess.DEVNULL, env=env,
                           capture_output=True, timeout=3)
    check(empty.returncode == 0, "empty stdin did not exit normally")
    with open(os.devnull, "wb") as invalid:
        failed = subprocess.run([EDITOR], stdin=invalid, env=env,
                                capture_output=True, timeout=3)
    check(failed.returncode == 1 and failed.stderr == b"Could not read editor input\n",
          "an unusable input descriptor was treated as an idle terminal")


def test_capability_modes():
    s = session("paste,mouse,focus,kitty,sync")
    out = bytes(s.output)
    for seq in (b"\x1b[?2004h", b"\x1b[?1006h", b"\x1b[?1004h",
                b"\x1b[>1u", b"\x1b[?2026h"):
        check(seq in out, f"missing enable sequence {seq!r}")
    quit_clean(s)
    out = bytes(s.output)
    for seq in (b"\x1b[?2004l", b"\x1b[?1002l", b"\x1b[?1004l",
                b"\x1b[<u", b"\x1b[?2026l"):
        check(seq in out, f"missing disable sequence {seq!r}")


def test_alt_screen(tmp):
    path = Path(tmp, "alt.txt")
    path.write_bytes(b"x\n")
    with patch.dict(os.environ, {"VIMLITE_ALTSCREEN": "1"}):
        s = session(path=path, preload=b"\x1b[?0u\x1b[?1;2c")
    try:
        out = bytes(s.output)
        check(b"\x1b[?1049h" in out and b"\x1b[>1u" in out,
              "selecting the alternate screen suppressed keyboard negotiation")
        check(out.index(b"\x1b[?1049h") < out.index(b"\x1b[>1u"),
              "keyboard mode was pushed onto the main-screen stack")
    finally:
        quit_clean(s)
    out = bytes(s.output)
    check(b"\x1b[?1049l" in out and b"\x1b[<u" in out,
          "alternate screen or keyboard mode was not restored")
    check(out.index(b"\x1b[<u") < out.index(b"\x1b[?1049l"),
          "keyboard mode was popped from the main-screen stack")


def test_bracketed_paste(tmp):
    path = os.path.join(tmp, "paste.txt")
    s = session("paste", path)
    s.send(b"i")
    s.send(b"\x1b[200~hello\n:Cmd\x1b[201~")
    s.send(b"\x1b:w\r")
    quit_clean(s)
    data = open(path, "rb").read()
    check(data == b"hello\n:Cmd", f"pasted text was {data!r}")


def test_large_literal_paste(tmp):
    path = os.path.join(tmp, "paste-large.txt")
    payload = (b"\t" + b"a" * 239 + b"\r\n") * 276 + b"\rremaining\xff\xfe"
    expected = payload.replace(b"\r\n", b"\n").replace(b"\r", b"\n")
    s = session("paste", path)
    try:
        s.send(b":set expandtab\ri\x1b[200~" + payload + b"\x1b[201~\x1b:w\r")
        with open(path, "rb") as handle:
            check(handle.read() == expected, "large paste lost or changed literal text")
        s.send(b"u:w\r")
        with open(path, "rb") as handle:
            check(handle.read() == b"", "bulk paste did not undo as one insert")
    finally:
        quit_clean(s)


def test_fragmented_paste_end(tmp):
    path = os.path.join(tmp, "paste-fragmented.txt")
    s = session("paste", path)
    try:
        # Even after a transport gap, a new Escape ends the incomplete CSI.
        s.send(b"i\x1b[200~kept\x1b[97")
        s.send(b"\x1b[20")
        s.drain(0.30)
        s.send(b"1~!\x1b:w\r")
        with open(path, "rb") as handle:
            check(handle.read() == b"kept!", "fragmented paste swallowed the next keys")
    finally:
        quit_clean(s)


def test_paste_command_mode(tmp):
    path = os.path.join(tmp, "paste-cmd.txt")
    open(path, "wb").close()
    s = session("paste", path)
    s.send(b":")
    s.send(b"\x1b[200~q\x1b[201~")
    s.drain(0.2)
    s.send(b"\x1b")
    s.send(b"iHELLO\x1b:w\r")
    s.drain(0.2)
    s.send(b":q!\r")
    s.close()
    with open(path, "rb") as handle:
        check(handle.read() == b"HELLO", "pasted command text dispatched during paste")


def test_command_rejects_embedded_nul(tmp):
    path = Path(tmp, "ex-nul.txt")
    path.write_bytes(b"alpha\nbeta")
    s = session("paste", path)
    try:
        s.send(b":\x1b[200~set number\x00?\x1b[201~\t")
        check(b"NUL byte in Ex command" in s.output, "completion accepted a malformed command")
        s.send(b"\x1b")
        for padding in (b"", b" " * 31):
            s.output.clear()
            s.send(b":\x1b[200~" + padding + b"set number\x00?\x1b[201~\r")
            check(b"NUL byte in Ex command" in s.output, "Ex did not report an embedded NUL")
            check(s.cursor() == (1, 1), "Ex ran the prefix of an invalid command")
        s.send(b":  set number\r")
        check(s.cursor() == (1, 3), "a valid command could not run after the rejection")
    finally:
        quit_clean(s)


def test_oversized_csi_keeps_following_input(tmp):
    path = os.path.join(tmp, "oversized-csi.txt")
    initial = b"\x1b[" + b"1;" * 135
    s = session(path=path)
    try:
        s.send(b"i" + initial + b"99~A")
        s.send(initial + b"\x1b[1;2CB")
        s.send(initial)
        s.send(b"C\x1b:w\r")
        with open(path, "rb") as result:
            check(result.read() == b"ABC", "oversized CSI swallowed keys or left Insert mode")
        s.output.clear()
        s.send(b"A" + initial + b"\x03")
        check(b" NORMAL " in s.output.rsplit(b"\x1b[H", 1)[-1],
              "Ctrl-C was swallowed by an oversized CSI tail")
    finally:
        quit_clean(s)


def test_partial_terminal_frames(tmp):
    path = Path(tmp, "partial-frames.txt")
    s = session("kitty", path)
    try:
        s.send(b"iA\x1b[0;;")
        s.send(b"233uB")
        s.send(b"\xe4")
        s.send(b"\xb8\xad")
        # A fresh Escape must not become part of the abandoned CSI.
        s.send(b"\x1b[97;")
        os.write(s.master, b"\x1b]52;c;")
        s.drain(0.25)
        os.write(s.master, b"dGV4dA==\x1b")
        s.drain(0.25)
        s.send(b"\\C\x1b:w\r")
        check(path.read_bytes() == "AéB中C".encode(),
              "a partial CSI, OSC or UTF-8 frame changed the inserted text")
        s.send(b"0f\x1b[<0:5;3M\x1b[12;7R\x1b[57359uBx:w\r")
        check(path.read_bytes() == "Aé中C".encode(),
              "an ignored terminal report canceled the pending find argument")
    finally:
        quit_clean(s)


def test_csi_paste_and_insert_markers(tmp):
    path = Path(tmp, "csi-markers.txt")
    path.write_bytes(b"abc")
    s = session("paste", path)
    try:
        s.send(b"\x1b[2~iA\x1b[200;1~B\x1b[201~\x1b[27:5;99~C\x1b[27;5;99~:w\r")
        check(path.read_bytes() == b"ABCabc",
              "Insert or malformed CSI markers changed the editing state")
    finally:
        quit_clean(s)


def test_kitty_key_fields(tmp):
    path = os.path.join(tmp, "kitty.txt")
    s = session("kitty", path)
    s.send(b"i")
    s.send(b"\x1b[97:65:97;2:1;122:90u")
    s.send(b"\x1b:w\r")
    quit_clean(s)
    data = open(path, "rb").read()
    check(data == b"zZ", f"kitty associated text was not inserted: {data!r}")


def test_kitty_utf8_text(tmp):
    path = os.path.join(tmp, "kitty-utf8.txt")
    s = session("kitty", path)
    s.send(b"i")
    s.send(b"\x1b[0;;233:20013:128578u")
    s.send(b"\x1b:w\r")
    quit_clean(s)
    data = open(path, "rb").read()
    check(data == "é中🙂".encode(), f"UTF-8 associated text was mangled: {data!r}")


def test_kitty_invalid_text(tmp):
    path = Path(tmp, "kitty-invalid-text.txt")
    s = session("kitty", path)
    try:
        s.send(b"i\x1b[0;;88:27u\x1b[0;;159u\x1b[0;;55296u\x1b[0;;1114112u"
               b"\x1b[0;;88:u\x1b[18446744073709551713u\x1b[0;;18446744073709551704u"
               b"OK\x1b:w\r")
        check(path.read_bytes() == b"OK", "invalid CSI-u input inserted partial text or a wrapped scalar")
    finally:
        quit_clean(s)


def test_kitty_unicode_scalars(tmp):
    path = os.path.join(tmp, "kitty-scalars.txt")
    s = session("kitty", path)
    try:
        # CSI-u sends numeric scalar values without associated text.
        s.send(b"i\x1b[233u\x1b[20013u\x1b[128578u"
               b"\x1b[55296u\x1b[1114112u\xed\xa0\x80\xc3X\x1b:w\r")
        with open(path, "rb") as handle:
            check(handle.read() == "é中🙂X".encode(),
                  "incorrect CSI-u encoding or invalid UTF-8 key recovery")
    finally:
        quit_clean(s)


def test_search_raw_utf8_input(tmp):
    path = os.path.join(tmp, "search-raw-utf8.txt")
    with open(path, "wb") as handle:
        handle.write(b"start\nold\n\xff\xfe\xfd\xf8\n\xc3\n\xc3\xa9\n")
    for caps in ("", "kitty"):
        s = session(caps, path)
        try:
            s.send(b"/old\rgg/\xff\xfe\xfd\xf8\r")
            check(s.cursor() == (3, 1), "raw bytes acted as synthetic search keys")
            s.send(b"gg/\xc3\r")
            check(s.cursor() == (4, 1), "truncated UTF-8 swallowed Enter or searched a valid scalar")
            s.send(b"gg/zz\x15\xc3\xa9\r")
            check(s.cursor() == (5, 1), "valid UTF-8 was not accepted after clearing the prompt")
        finally:
            quit_clean(s)


def test_legacy_high_bytes_are_not_keys(tmp):
    path = Path(tmp, "legacy-high-bytes.txt")
    path.write_bytes(b"abc\ndef\nghi\n")
    s = session("", path)
    try:
        s.send(b"jl")
        for byte in range(245, 256):
            s.send(bytes((byte,)))
            check(s.cursor() == (2, 2), f"raw byte {byte:#x} moved the cursor")
        s.send(b"\x1b[B\x1b[C")
        check(s.cursor() == (3, 3), "ignoring high bytes also disabled real navigation keys")
        s.send(b"i\xff\xf5\xc3Q\x1b:w\r")
        check(path.read_bytes() == b"abc\ndef\ngh\xff\xf5\xc3Qi\n",
              "ignoring raw command bytes also discarded literal Insert input")
    finally:
        quit_clean(s)


def test_kitty_release(tmp):
    path = os.path.join(tmp, "release.txt")
    s = session("kitty", path)
    s.send(b"i")
    s.send(b"\x1b[97;1:3u")
    s.send(b"\x1b[97::97;1:3u\x1b[97:65;2:3;65u")
    s.send(b"\x1b:w\r")
    quit_clean(s)
    check(open(path, "rb").read() == b"", "kitty release event was inserted")


def test_kitty_control_keys(tmp):
    for seq in (b"\x1b[27u", b"\x1b[27;1:1u"):
        path = os.path.join(tmp, "kitty-esc.txt")
        with open(path, "wb") as handle:
            handle.write(b"abc\n")
        s = session("kitty", path)
        s.send(b"iX" + seq + b"x\x1b:w\r")
        quit_clean(s)
        check(open(path, "rb").read() == b"abc\n",
              f"kitty escape {seq!r} did not leave insert mode")
    for seq in (b"\x1b[127u", b"\x1b[8u"):
        path = os.path.join(tmp, "kitty-bs.txt")
        with open(path, "wb") as handle:
            handle.write(b"abc\n")
        s = session("kitty", path)
        s.send(b"iX" + seq + b"\x1b:w\r")
        quit_clean(s)
        check(open(path, "rb").read() == b"abc\n",
              f"kitty backspace {seq!r} was not mapped")

    path = os.path.join(tmp, "kitty-ctrlc.txt")
    with open(path, "wb") as handle:
        handle.write(b"abc\n")
    s = session("kitty", path)
    try:
        s.output.clear()
        s.send(b"iX\x1b[99;5u")
        screen = s.output.rsplit(b"\x1b[H", 1)[-1]
        check(b" NORMAL " in screen, "kitty Ctrl+C did not leave Insert mode")
        s.send(b":w\r")
        with open(path, "rb") as handle:
            check(handle.read() == b"Xabc\n", "kitty Ctrl+C did not preserve the Insert edit")
    finally:
        quit_clean(s)

    path = os.path.join(tmp, "kitty-f1.txt")
    with open(path, "wb") as handle:
        handle.write(b"abc\n")
    s = session("kitty", path)
    s.send(b"iX\x1b[1;1PY\x1b:w\r")
    quit_clean(s)
    check(open(path, "rb").read() == b"XYabc\n",
          "CSI F1 was not recognized as a function key")

    path = os.path.join(tmp, "kitty-nav.txt")
    with open(path, "wb") as handle:
        handle.write(b"".join(b"line%d\n" % i for i in range(50)))
    s = session("kitty", path)
    s.send(b"j$")
    s.drain(0.2)
    before = s.cursor()
    s.send(b"\x1b[1;1H")
    s.drain(0.2)
    after = s.cursor()
    check(after == (before[0], 1), f"kitty Home gave {after}, expected column 1")
    s.send(b"\x1b[5~")
    s.drain(0.2)
    check(s.cursor()[0] < after[0], "kitty PageUp did not move up a page")
    quit_clean(s)


def test_keypad_enter_and_navigation(tmp):
    path = Path(tmp, "keypad.txt")
    path.write_bytes(b"abcd\n" * 45)
    s = session("kitty", path)
    try:
        for key in (b"\x1bOM", b"\x1b[57414u"):
            s.output.clear()
            s.send(b":set number?" + key)
            check(b"number off" in s.output, "keypad Enter did not submit the prompt")
        for key, expected in ((b"\x1b[57420u", (2, 1)), (b"\x1b[57418u", (2, 2)),
                              (b"\x1b[57419u", (1, 2)), (b"\x1b[57417u", (1, 1)),
                              (b"\x1b[57424u", (1, 4)), (b"\x1b[57423u", (1, 1)),
                              (b"\x1b[8~", (1, 4))):
            s.send(key)
            check(s.cursor() == expected, f"keypad navigation {key!r} landed at {s.cursor()}")
        s.send(b"\x1b[57422u")
        down = s.cursor()[0]
        check(down > 1, "keypad Page Down did not advance")
        s.send(b"\x1b[57421u")
        check(s.cursor()[0] < down, "keypad Page Up did not go back")
        s.send(b"gg0\x1b[57426u:w\r")
        check(path.read_bytes() == b"bcd\n" + b"abcd\n" * 44, "keypad Delete did not delete")
    finally:
        quit_clean(s)


def test_vertical_goal_across_short_rows(tmp):
    path = Path(tmp, "vertical-goal.txt")
    original = "abcdefghij\n界\u0301\u0327\n\nA\t界xyz\nABCDEFGHIJKLMNOP\n"
    path.write_text(original)
    s = session("kitty", str(path))
    try:
        for keys, expected, message in (
            (b"6lj", (2, 1), "Normal motion must land on the short line's glyph"),
            (b"j", (3, 1), "empty rows use column one"),
            (b"j", (4, 2), "a goal inside a tab must land on the tab"),
            (b"j", (5, 7), "the original column must survive short rows and a tab"),
            (b"gg6ljh3j", (5, 7), "an unsuccessful horizontal motion must keep the goal"),
            (b"gg6lj03j", (5, 1), "an explicit line start must reset the goal"),
            (b"gg6lj10|3j", (5, 10), "absolute columns must preserve their requested cell"),
            (b"gg$4j", (5, 16), "end-of-line intent must follow unequal line lengths"),
            (b"gg6li\x1b[B", (2, 3), "Insert mode must allow the end-of-line boundary"),
            (b"\x1b[B\x1b[B\x1b[B", (5, 7), "Insert arrows must recover the original column"),
        ):
            s.send(keys)
            check(s.cursor() == expected, f"{message}: expected {expected}, got {s.cursor()}")
        s.send(b"\x1b")
        s.send(b"2G20|")
        check(s.cursor() == (2, 1), "a column past EOL must land on the glyph, not its marks")
        s.send(b"gg6ljrQ:w\r")
        check(path.read_text() == original.replace("界", "Q", 1),
              "replacing at a short-row landing changed bytes outside the visible glyph")
    finally:
        quit_clean(s)


def test_mouse_click(tmp):
    path = os.path.join(tmp, "mouse.txt")
    with open(path, "wb") as handle:
        handle.write(b"0\n1\n2\n3\n4\n5\n6\n7\n8\n9")
    s = session("mouse", path)
    try:
        s.send(b"\x1b[<0;5;3M")
        check(s.cursor() == (3, 2), f"mouse cursor was {s.cursor()}, expected 3,2")
        s.send(b"gg0\x1b[<0:5;3M\x1b[<0;5;3;9M")
        check(s.cursor() == (1, 1), "malformed reports moved the cursor or stalled redraw")
        s.send(b"\x1b[<0;5;3M")
        check(s.cursor() == (3, 2), f"mouse cursor was {s.cursor()}, expected 3,2")
    finally:
        quit_clean(s)


def test_mouse_unicode_cells(tmp):
    path = os.path.join(tmp, "mouse-unicode.txt")
    with open(path, "wb") as handle:
        handle.write("a界\tXYZ".encode())
    s = session("mouse", path)
    try:
        s.send(b":set number\r")
        s.send(b"\x1b[<0;5;1M")
        check(s.cursor() == (1, 4), "click on the second wide cell did not select its glyph")
        s.send(b"\x1b[<0;8;1M")
        check(s.cursor() == (1, 6), "click inside an expanded tab did not select the tab")
    finally:
        quit_clean(s)


def test_mouse_split_and_non_text_cells(tmp):
    left = Path(tmp, "mouse-left.txt")
    right = Path(tmp, "mouse-right.txt")
    left.write_bytes(b"left-one\nleft-two\nleft-three\n")
    right.write_bytes(b"right-one\nright-two\nright-three\n")
    s = session("mouse,pointer", str(left))
    try:
        s.send(f":vsplit {right}\r")
        s.send(b"\x1b[<0;3;2M")
        check(s.cursor() == (2, 3), "click did not place the cursor in the other split")
        for area, event in (
            ("unpressed motion", b"\x1b[<35;5;3M"),
            ("split separator", b"\x1b[<0;40;3M"),
            ("pane status", b"\x1b[<0;2;23M"),
            ("command row", b"\x1b[<0;2;24M"),
            ("horizontal wheel", b"\x1b[<67;3;2M"),
            ("wheel on split separator", b"\x1b[<65;40;3M"),
            ("wheel on inactive pane", b"\x1b[<65;43;3M"),
            ("wheel on pane status", b"\x1b[<65;2;23M"),
            ("wheel on command row", b"\x1b[<65;2;24M"),
            ("wheel outside the frame", b"\x1b[<65;81;3M"),
            ("extended button", b"\x1b[<128;5;3M"),
            ("cross-pane click during an operator", b"d\x1b[<0;43;3M\x1b"),
            ("same-pane click during an operator", b"d\x1b[<0;5;3M\x1b"),
            ("wheel during an operator", b"d\x1b[<65;3;2M\x1b"),
        ):
            s.send(event)
            check(s.cursor() == (2, 3), f"{area} moved the cursor to {s.cursor()}")
        s.send(b"rX:w\r")
        check(left.read_bytes() == b"left-one\nleXt-two\nleft-three\n"
              and right.read_bytes() == b"right-one\nright-two\nright-three\n",
              "mouse click did not switch the edited buffer")
        s.send(b"\x1b[<64;3;2M")
        check(s.cursor() == (1, 3), "vertical wheel over the active pane did not move its cursor")
        s.send(b"\x1b[<0;43;3M")
        check(s.cursor() == (3, 43), "click did not use the target split's screen origin")
        s.send(b":copen\r")
        s.send(b"\x1b[<0;12;2M")
        check(s.cursor() == (3, 43), "click passed through the Quickfix overlay")
        s.send(b":cclose\r")
        s.send(b"\x1b[<0;12;2M")
        check(s.cursor() == (2, 9), "closing Quickfix did not restore text hit-testing")
    finally:
        s.send(b":qa!\r")
        check(s.close() == 0, "editor did not exit after mouse split test")


def test_mouse_uses_painted_inactive_view(tmp):
    left = Path(tmp, "mouse-scrolled.txt")
    right = Path(tmp, "mouse-neighbor.txt")
    left.write_bytes(b"abcdefghijkl\nWXYZ\n")
    right.write_bytes(b"other\n")
    s = session("mouse", str(left), cols=17)
    try:
        s.send(f":vsplit {right}\r")
        s.send(b"\x1b[<0;1;1M$")
        s.send(b"\x1b[<0;1;2M")
        s.output.clear()
        s.send(b"\x17l")
        check(b"\x1b[1;1Hefghijkl" in s.output,
              "the inactive pane did not paint the horizontally scrolled text")
        s.send(b"\x1b[<0;1;1MrQ:w\r")
        check(left.read_bytes() == b"abcdQfghijkl\nWXYZ\n",
              "click used a refitted viewport instead of the displayed cell")
    finally:
        s.send(b":qa!\r")
        check(s.close() == 0, "editor did not exit after mouse viewport test")


def test_quickfix_click_and_index(tmp):
    root = Path(tmp, "quickfix-click")
    folder = root / ("界" * 52)
    folder.mkdir(parents=True)
    source = folder / "résumé.txt"
    source.write_text("".join(f"source-row-{i}\n" for i in range(1, 13)))
    origin = root / "origin.txt"
    origin.write_text("origin document\n")
    locations = " ".join(f"'{source}:{i}: diagnostic'" for i in (*range(1, 12), 99))
    (root / "Makefile").write_text(f"all:\n\t@printf '%s\\n' {locations}\n")
    s = session("mouse", str(origin), rows=18, cols=60)
    try:
        s.send(f":cd {root}\r:make\r:copen\r")
        check("résumé.txt:1".encode() in s.output, "overlay clipped away the filename and line")
        s.send(b"i!\x1b")
        s.output.clear()
        s.send(b"\x1b[<0;6;3M")
        check(b"No write since last change" in s.output, "click abandoned a modified buffer")
        s.send(b"u:cc 9\r")
        check(s.cursor() == (9, 1), "numbered quickfix jump missed the requested entry")
        for key in (b"\x1b[<0;6;2M", b"\x1b[<2;6;3M", b"d\x1b[<0;6;3M\x1b"):
            s.send(key)
            check(s.cursor() == (9, 1), "border, right click, or pending operator jumped")
        s.send(b"\x1b[<0;6;3M")
        check(s.cursor() == (5, 1), "click did not select the first row of the scrolled list")
        s.output.clear()
        s.send(b":cc 999\r")
        check(b"List entry out of range" in s.output and s.cursor() == (5, 1),
              "out-of-range index moved the quickfix selection")
        s.send(b":cc 12\r")
        check(s.cursor() == (12, 1), "stale diagnostic landed on the synthetic EOF row")
    finally:
        quit_clean(s)


def test_focus_events():
    s = session("focus")
    s.drain(0.2)
    before = len(bytes(s.output))
    s.send(b"\x1b[O")
    s.drain(0.3)
    during = len(bytes(s.output))
    s.send(b"\x1b[I")
    s.drain(0.3)
    after = len(bytes(s.output))
    check(after > during or during == before, "focus events produced no output")
    quit_clean(s)


def test_focus_macro_guard(tmp):
    path = os.path.join(tmp, "focus-macro.txt")
    open(path, "wb").close()
    s = session("focus", path)
    s.send(b"qa\x1b[Oix\x1b[Iq")
    s.drain(0.2)
    s.send(b"@a\x1b:w\r")
    s.drain(0.3)
    s.send(b":q!\r")
    s.close()
    with open(path, "rb") as handle:
        check(handle.read() == b"", "keys typed while unfocused were recorded in a macro")


def test_osc52_copy(tmp):
    directory = Path(tmp, "oil")
    directory.mkdir()
    entry = directory / "a %雪 #?.txt"
    entry.write_bytes(b"x")
    with patch.dict(os.environ, {"XDG_CURRENT_DESKTOP": "GNOME", "VIMLITE_TERM_DISABLE": ""}):
        s = session("osc52", directory)
    s.send(b":Oil\rggjgY")
    out = bytes(s.output)
    marker = out.rfind(b"\x1b]52;c;")
    check(marker >= 0, "OSC 52 copy sequence missing")
    payload = out[marker + len(b"\x1b]52;c;"):]
    end = payload.find(b"\x1b\\")
    check(end > 0, "OSC 52 terminator missing")
    decoded = base64.b64decode(payload[:end], validate=True)
    check(decoded == entry.as_uri().encode(), f"OSC 52 payload was {decoded!r}")
    quit_clean(s)


def test_osc8_link(tmp):
    path = os.path.join(tmp, "link.txt")
    uri = b"http://example.com/x"
    with open(path, "wb") as handle:
        handle.write(b"see " + uri + b" here\n")
    s = session("osc8", path)
    out = bytes(s.output)
    start = out.find(b"\x1b]8;id=")
    check(start > 0, "OSC 8 hyperlink start missing")
    close = out.find(b"\x1b]8;;\x1b\\", start)
    check(close > start, "OSC 8 close sequence missing")
    uri_at = out.find(uri, start)
    check(uri_at > start, "linked URI was not rendered")
    check(out[start:uri_at].endswith(b";"), "OSC 8 start is not immediately before the URI")
    check(out[uri_at + len(uri):close] == b"\x1b\\" + uri,
          "OSC 8 close is not immediately after the rendered URI")
    quit_clean(s)


def test_osc8_multiple_links(tmp):
    first = b"https://example.org/first"
    second = b"https://example.org/second"
    path = Path(tmp, "links.txt")
    path.write_bytes(first + b"   " + second + b"\nplain row\n")
    close = b"\x1b]8;;\x1b\\"
    start = b"\x1b]8;id="
    s = session("mouse,pointer,osc8", path)
    try:
        before, first_link, second_link = s.output.split(close, 2)
        check(start in before and b";" + first + b"\x1b\\" + first in before
              and start in first_link and b";" + second + b"\x1b\\" + second in first_link
              and b"plain row" in second_link,
              "the two links or their exact closing boundaries were lost")
        for col, row, shape in ((2, 1, b"text"), (26, 1, b"default"),
                                (30, 1, b"text"), (2, 2, b"default")):
            s.output.clear()
            s.send(f"\x1b[<35;{col};{row}M")
            check(b"\x1b]22;" + shape + b"\x1b\\" in s.output,
                  f"hover on row {row}, column {col} did not select the proper shape")
    finally:
        quit_clean(s)

    s = session("osc8", path, cols=28)
    try:
        check(b";" + first + b"\x1b\\" in s.output, "left viewport did not link its visible URL")
        s.output.clear()
        s.send(b"$")
        check(b";" + second + b"\x1b\\" in s.output and b";" + first + b"\x1b\\" not in s.output,
              "horizontal clipping emitted the wrong URL")
    finally:
        quit_clean(s)


def test_osc8_destination_length(tmp):
    prefix = b"https://example.org/"
    exact = prefix.ljust(2048, b"a")
    overlong = exact + b"x"
    short = prefix + b"valid"
    path = Path(tmp, "link-length.txt")
    path.write_bytes(b"\n".join((overlong, exact, b"https:// " + short)) + b"\n")
    s = session("osc8", path)
    try:
        destinations = re.findall(rb"\x1b\]8;id=\d+;([^\x1b]*)\x1b\\", s.output)
        check(destinations == [exact, short],
              "OSC 8 truncated a destination, discarded an exactly fitting URL, or linked a bare scheme")
    finally:
        quit_clean(s)


def test_title_and_cwd(tmp):
    root = Path(tmp)
    path = root / "title.txt"
    path.write_bytes(b"hi\n")
    first = root / "space # and %"
    first.mkdir()
    oil = root / "other directory"
    oil.mkdir()
    prefix = b"\x1b]7;file://vimlite-test.invalid"

    def hint(directory):
        return prefix + quote_from_bytes(os.fsencode(directory)).encode() + b"\x1b\\"

    with patch.dict(os.environ, {"HOSTNAME": "vimlite-test.invalid"}):
        s = session(path=path)
    try:
        check(b"\x1b]0;vimlite" in s.output, "OSC 0 title missing")
        check(hint(Path.cwd()) in s.output and hint(path) not in s.output,
              "startup advertised the document instead of the working directory")
        s.output.clear()
        s.send(f":cd {first}\r")
        check(hint(first) in s.output, ":cd did not advertise its encoded working directory")
        s.output.clear()
        s.send(f":cd {root / 'missing'}\r")
        check(prefix not in s.output, "failed :cd advertised a working directory")
        s.output.clear()
        s.send(f":Oil --float {oil}\r")
        check(prefix not in s.output, "browsing in Oil changed the working-directory hint")
        s.output.clear()
        s.send(b"`")
        check(hint(oil) in s.output, "Oil's global cwd change did not update the hint")
    finally:
        quit_clean(s)


def test_status_text_with_hostile_filename(tmp):
    name = "row\nbreak-" + "界" * 20 + ".txt"
    path = os.path.join(tmp, name)
    with open(path, "wb") as handle:
        handle.write(b"body\n")
    # Both panes must fit the path prefix through the control-byte marker.
    cols = 2 * (len(os.fsencode(tmp)) + 20)
    s = session(path=path, cols=cols)
    try:
        check(b"row?break-" in s.output, "control byte was not rendered as visible text")
        check(b"row\nbreak-" not in s.output, "file name emitted a raw line feed")
        s.output.decode("utf-8", errors="strict")

        s.output.clear()
        s.send(b":vsplit\r")
        panes = bytes(s.output)
        check(b"row?break" in panes, "split status did not sanitize its path")
        panes.decode("utf-8", errors="strict")

        s.output.clear()
        s.send(":界")
        check(s.cursor() == (24, 4), "command cursor did not use UTF-8 display cells")
        s.send(b"\x1b")
    finally:
        s.send(b":qa!\r")
        check(s.close() == 0, "editor did not exit cleanly")


def test_narrow_status_and_tabline(tmp):
    path = Path(tmp, "narrow-status.txt")
    path.write_text("abcdZ\nsecond line\n")
    s = session(path=str(path), rows=6, cols=4)
    try:
        check(b"\x1b[7m NOR\x1b[0m\x1b[E" in s.output,
              "mode label overflowed the narrow status row or erased its edge")
        s.output.clear()
        s.send(b":set number\r")
        check(b"numb\x1b[1;3H" in s.output, "redraw erased the last cell of a full-width message")
        s.output.clear()
        s.send(b"iA")
        check(b"\x1b[7m [+]\x1b[0m\x1b[E" in s.output,
              "dirty marker and mode label exceeded the narrow status row")
        fcntl.ioctl(s.master, termios.TIOCSWINSZ, struct.pack("HHHH", 6, 12, 0, 0))
        s.output.clear()
        s.send(b"\x1b:tabnew\r")
        check(b" 2:[No Name]" in s.output, "tabline did not show the active label before shrink")
        s.output.clear()
        fcntl.ioctl(s.master, termios.TIOCSWINSZ, struct.pack("HHHH", 6, 1, 0, 0))
        s.drain(0.6)
        check(b"\x1b[2J\x1b[1;1H\x1b[7m2\x1b[0m\x1b[2;1H" in s.output,
              "resize did not clear the old tabline or erased the active tab at the right margin")
    finally:
        s.send(b":qa!\r")
        check(s.close() == 0, "editor did not exit after the narrow layout test")


def test_idle_resize_preserves_prompt(tmp):
    path = Path(tmp, "idle-resize.txt")
    path.write_text("first\nsecond\nthird\n")
    s = session("focus", path=str(path), rows=12, cols=60)
    draft = b"x" * 30 + b"TAIL"
    try:
        s.send(b":vsplit\r:" + draft)
        check(s.cursor() == (12, 36), "split prompt did not start at the old dimensions")
        s.output.clear()
        fcntl.ioctl(s.master, termios.TIOCSWINSZ, struct.pack("HHHH", 8, 20, 0, 0))
        s.drain(0.6)
        check(s.cursor() == (8, 20) and b":<" in s.output and b"TAIL" in s.output,
              "idle resize did not reflow the split prompt or lost its draft")
        s.output.clear()
        s.drain(0.35)
        check(not s.output, "idle editor repainted without a change")

        s.send(b"\x1b[O")
        s.output.clear()
        fcntl.ioctl(s.master, termios.TIOCSWINSZ, struct.pack("HHHH", 9, 0, 0, 0))
        s.drain(0.35)
        check(not s.output, "idle resize repainted an unfocused editor")
        s.send(b"\x1b[I")
        check(s.cursor() == (9, 36) and b":" + draft in s.output,
              "focus-in did not restore the draft at the reported height")
        s.output.clear()
        fcntl.ioctl(s.master, termios.TIOCSWINSZ, struct.pack("HHHH", 0, 20, 0, 0))
        s.drain(0.6)
        check(s.cursor() == (24, 20), "zero height discarded the reported width")
        s.output.clear()
        s.send(b"\x15set number\r")
        check(b"number on" in s.output, "resized prompt stopped accepting commands")
    finally:
        s.send(b"\x1b:qa!\r")
        check(s.close() == 0, "idle resize session did not exit cleanly")


def test_prompt_viewport(tmp):
    path = os.path.join(tmp, "prompt-viewport.txt")
    draft = "x" * 40 + "界e\u0301TAIL"
    with open(path, "w", encoding="utf-8") as handle:
        handle.write("start\n" + draft + "\n")
    s = session(path=path, cols=14)
    try:
        for setup in (b"", b":vsplit\r"):
            if setup:
                s.send(setup)
            for prefix in (":", "/"):
                s.output.clear()
                s.send(prefix + draft)
                tail = (prefix + "<xxxxx界e\u0301TAIL").encode()
                check(tail + b"\x1b[" in s.output, "prompt hid the editing point")
                check(s.cursor() == (24, 14), "long prompt used bytes instead of cell positions")
                if prefix == "/":
                    s.send(b"\r")
                    check(s.cursor()[0] == 2, "clipping changed the submitted search")
                    s.send(b"gg")
                else:
                    s.send(b"\x03")

        for prefix in (":", "/"):
            s.output.clear()
            s.send(prefix + "\u0301Z")
            check((prefix + "Z").encode() + b"\x1b[24;3H" in s.output,
                  "a leading combining mark attached to the prompt prefix")
            s.send(b"\x03")

        s.output.clear()
        s.send("?" + "x" * 20 + "界\u0301" + "y" * 12)
        check(b"?<" + b"y" * 12 + b"\x1b[" in s.output,
              "clipping retained a combining mark without its wide base")
        s.send(b"\x03")
        s.send(b":only\r")
        for cols, tail in ((1, b":"), (2, b":Z")):
            fcntl.ioctl(s.master, termios.TIOCSWINSZ, struct.pack("HHHH", 24, cols, 0, 0))
            s.output.clear()
            s.send(b":abcZ")
            check(tail + f"\x1b[24;{cols}H".encode() in s.output,
                  "narrow prompt lost its prefix or spent the last cell on a marker")
            s.send(b"\x03")
        fcntl.ioctl(s.master, termios.TIOCSWINSZ, struct.pack("HHHH", 24, 3, 0, 0))
        for prefix in (":", "/"):
            s.output.clear()
            s.send(prefix + "x" * 12 + "界\u0301")
            check((prefix + "界\u0301").encode() + b"\x1b[24;3H" in s.output,
                  "prompt spent the only two text cells on a marker instead of the final wide glyph")
            s.send(b"\x03")
    finally:
        s.send(b":qa!\r")
        check(s.close() == 0, "editor did not exit cleanly")


def test_split_completion_notice(tmp):
    path = os.path.join(tmp, "split-completion.txt")
    with open(path, "wb") as handle:
        handle.write(b"body\n")
    s = session(path=path)
    try:
        s.send(f":cd {tmp}\r:vsplit\r")
        s.output.clear()
        prompt = b":e missing/part"
        s.send(prompt + b"\t")
        check(prompt + b"  Could not list directory" in s.output,
              "split view hid the completion failure notice")
        check(s.cursor() == (24, len(prompt) + 1), "notice moved the editing cursor")
        s.send(b"\x03")
    finally:
        s.send(b":qa!\r")
        check(s.close() == 0, "editor did not exit cleanly")


def test_malformed_document_utf8(tmp):
    path = os.path.join(tmp, "malformed-utf8.txt")
    first_line = b"A\xc3B\xc2\x85C\xe2\n"
    invalid_tail = b"\xe0\x80\xaf\xf4\x90\x80\x80\xed\xa0\x80\xe2\x82"
    with open(path, "wb") as handle:
        handle.write(first_line + b"D\x80E\n" + invalid_tail)
    s = session(path=path)
    try:
        check(b"A?B?C?\x1b[ED?E\x1b[E" in s.output,
              "bad UTF-8 swallowed text, a line ending, or a display cell")
        check(b"?" * len(invalid_tail) + b"\x1b[E" in s.output,
              "overlong, out-of-range, surrogate, or truncated scalar escaped replacement")
        bytes(s.output).decode("utf-8", errors="strict")
        s.send(b"ll")
        check(s.cursor() == (1, 3), "right motion skipped an ASCII byte after an invalid lead")
        s.send(b"j$h")
        check(s.cursor() == (2, 2), "left motion skipped a stray continuation byte")
        s.send(b"x:w\r")
        with open(path, "rb") as handle:
            check(handle.read() == first_line + b"DE\n" + invalid_tail,
                  "edit changed unrelated malformed bytes")
    finally:
        quit_clean(s)


def test_edits_repair_new_utf8_scalar_at_cursor(tmp):
    path = Path(tmp, "edit-utf8-seam.txt")
    for before, keys, after in (
        (b"A\xc3B\xa9C\n", b":normal 2lxx\r", b"AC\n"),
        (b"A\xa9C\n", b"li\x1b[200~\xc3\x1b[201~X\x1b", b"A\xc3\xa9XC\n"),
    ):
        path.write_bytes(before)
        s = session(path=path)
        try:
            s.send(keys + b":w\r")
            check(path.read_bytes() == after, f"{keys!r} split a newly joined UTF-8 scalar")
        finally:
            quit_clean(s)


def test_unicode_viewport_cells(tmp):
    path = os.path.join(tmp, "viewport-cells.txt")
    with open(path, "wb") as handle:
        handle.write("ab界\u0301Z\n日\u0301YZ\nabc\tY".encode())
    s = session(path=path, rows=6, cols=4)
    try:
        check("ab界\u0301".encode() + b"\x1b[E" in s.output,
              "a combining mark on the rightmost visible glyph was dropped")
        check(b"abc \x1b[E" in s.output, "tab was not clipped to the visible cells")
        s.send(b":set number\r")
        s.output.clear()
        s.send(b"ll")
        check(s.cursor() == (1, 3) and b"1 " + "界\u0301".encode() + b"\x1b[E" in s.output,
              "horizontal scrolling did not leave room for the gutter and full wide glyph")
        check(b"2 YZ\x1b[E" in s.output, "a hidden glyph's mark escaped the left viewport edge")
        s.output.clear()
        s.send(b"l")
        check(s.cursor() == (1, 3) and b"1 " + "界\u0301".encode() + b"\x1b[E" in s.output,
              "moving onto the combining mark scrolled away its wide base")
        s.send(b"h:split\r")
        s.output.clear()
        s.send(b"l")
        check(s.cursor()[1] == 3 and b"1 " + "界\u0301".encode() in s.output,
              "the split cursor did not stay on the wide base of the combining mark")
        s.send(b"x:w\r")
        check(Path(path).read_bytes() == "ab界Z\n日\u0301YZ\nabc\tY".encode(),
              "the drawn cursor moved the actual edit from the mark to its base")
    finally:
        s.send(b":qa!\r")
        check(s.close() == 0, "editor did not exit cleanly")


def test_wide_glyph_in_one_cell(tmp):
    path = Path(tmp, "one-cell.txt")
    path.write_text("界\u0301Z")
    s = session(path=path, rows=6, cols=3)
    try:
        check("界\u0301Z".encode() + b"\x1b[E" in s.output,
              "the full glyph did not fit without a gutter")
        s.output.clear()
        s.send(b":set number\r")
        check(s.cursor() == (1, 3) and b"1 ?\x1b[E" in s.output,
              "a wide glyph disappeared when the gutter left one text cell")
        s.output.clear()
        s.send(b"l")
        check(s.cursor() == (1, 3) and b"1 ?\x1b[E" in s.output,
              "a combining suffix escaped its clipped base")
        s.output.clear()
        s.send(b"l")
        check(s.cursor() == (1, 3) and b"1 Z\x1b[E" in s.output,
              "the placeholder changed the glyph's logical width")
    finally:
        quit_clean(s)


def test_combining_suffix_after_tab(tmp):
    path = Path(tmp, "tab-combining.txt")
    path.write_text("abc\t\u0301Z")
    s = session(path=path, rows=6, cols=12)
    try:
        s.send(b"4l")
        check(s.cursor() == (1, 8), "the cursor did not use the tab's final space")
        fcntl.ioctl(s.master, termios.TIOCSWINSZ, struct.pack("HHHH", 6, 4, 0, 0))
        s.send(b"03l")
        check(s.cursor() == (1, 4), "a bare tab cursor did not use the first tab cell")
        s.output.clear()
        s.send(b"l")
        check(s.cursor() == (1, 4) and "    \u0301".encode() + b"\x1b[E" in s.output,
              "the mark cursor did not scroll to the tab space displaying it")
        s.send(b"x:w\r")
        check(path.read_text() == "abc\tZ", "the displayed cursor changed the byte edited")
    finally:
        quit_clean(s)


def test_unicode_cell_columns(tmp):
    path = os.path.join(tmp, "unicode-columns.txt")
    with open(path, "wb") as handle:
        handle.write("א\u05b0𠀀\tX\nabc\u0301Z".encode())
    s = session(path=path)
    try:
        s.send(b"lll")
        check(s.cursor() == (1, 4), "Hebrew mark or supplementary CJK width was incorrect")
        s.send(b"j")
        check(s.cursor() == (2, 4), "vertical motion did not preserve the visual column")
        s.send(b"i!\x1b:w\r")
        with open(path, "rb") as handle:
            check(handle.read() == "א\u05b0𠀀\tX\nabc\u0301!Z".encode(),
                  "vertical motion split a combining mark from the preceding cell")
        s.send(b"kl")
        check(s.cursor() == (1, 9), "tab did not advance to the next stop")
        s.send(b":set ts=4\r")
        check(s.cursor() == (1, 5), "ts retained the old cursor column")
        s.send(b":set tabstop=6\r")
        check(s.cursor() == (1, 7), "tabstop retained the old cursor column")
    finally:
        quit_clean(s)


def test_synchronized_output(tmp):
    path = os.path.join(tmp, "sync.txt")
    with open(path, "wb") as handle:
        handle.write(b"x\n")
    s = session("sync", path)
    out = bytes(s.output)
    check(b"\x1b[?2026h" in out, "synchronised output start missing")
    check(b"\x1b[?2026l" in out, "synchronised output end missing")
    check(out.count(b"\x1b[?2026h") == out.count(b"\x1b[?2026l"),
          "synchronised output was enabled outside a frame")
    quit_clean(s)


@contextmanager
def no_address_space_growth(pid):
    limits = resource.prlimit(pid, resource.RLIMIT_AS)
    pages = int(Path(f"/proc/{pid}/statm").read_text().split()[0])
    ceiling = pages * os.sysconf("SC_PAGE_SIZE")
    resource.prlimit(pid, resource.RLIMIT_AS, (ceiling, limits[1]))
    try:
        yield
    finally:
        resource.prlimit(pid, resource.RLIMIT_AS, limits)


def test_join_long_final_row_without_scratch_growth(tmp):
    path = Path(tmp, "join-memory.txt")
    tail = b"x" * (4 * os.sysconf("SC_PAGE_SIZE"))
    original = b"left\n  " + tail + b"\n"
    path.write_bytes(original)
    s = session(path=path, rows=10, cols=56)
    try:
        s.send(b"xu")  # Reserve the undo snapshot before restricting growth.
        with no_address_space_growth(s.pid):
            s.send(b"J")
        s.send(b":w\r")
        check(path.read_bytes() == b"left " + tail + b"\n", "join tried to stage the final row")
        s.send(b"u:w\r")
        check(path.read_bytes() == original, "one undo did not restore the original rows")
    finally:
        quit_clean(s)


def test_indent_growth_failure_preserves_document(tmp):
    for operator in (b">>", b"=="):
        path = Path(tmp, "indent-memory.txt")
        original = b" a\n b\n" + b"x" * 4087
        path.write_bytes(original)
        s = session(path=path, rows=10, cols=56)
        try:
            s.send(b":set et sw=3\r" + operator + b"u")
            with no_address_space_growth(s.pid):
                s.output.clear()
                s.send(b"2" + operator)
                check(b"Not enough memory" in s.output, "indentation did not report a failed reservation")
            s.send(b":w\r")
            check(path.read_bytes() == original, "failed indentation changed part of the document")
            padding = b"   " if operator == b">>" else b"  "
            s.send(b"\x12:w\r")
            check(path.read_bytes() == padding + original, "failed indentation discarded prior redo")
        finally:
            quit_clean(s)


def test_redraw_recovers_after_allocation_failure(tmp):
    path = Path(tmp, "redraw-memory.txt")
    path.write_bytes(b"draft\n")
    s = session("sync", path)
    try:
        s.send(b":vsplit\r0x")
        with no_address_space_growth(s.pid):
            # Two panes pad every text row, exceeding the startup output mapping.
            fcntl.ioctl(s.master, termios.TIOCSWINSZ, struct.pack("HHHH", 1600, 120, 0, 0))
            s.output.clear()
            s.send(b"l")
            check(b"not enough memory to draw the terminal" in s.output,
                  "the failed redraw did not report its allocation error")
            check(b"\x1b[?2026h" not in s.output and b"\x1b[2J" not in s.output,
                  "the failed redraw sent a partial terminal frame")
            s.output.clear()
            s.send(b"h")
            check(not s.output, "repeated allocation failure emitted another partial frame or warning")
        fcntl.ioctl(s.master, termios.TIOCSWINSZ, struct.pack("HHHH", 24, 80, 0, 0))

        s.output.clear()
        s.send(b":w\r")
        check(path.read_bytes() == b"raft\n", "the failed redraw lost the unsaved edit")
        check(b"\x1b[?2026h" in s.output and b"\x1b[?2026l" in s.output,
              "redraw did not recover after shrinking the terminal")
    finally:
        quit_clean(s)


def test_insert_failure_keeps_undo(tmp):
    original = b"abc\n"
    growth = b"q" * 5000
    for name, keys in (
        ("insert", b"iX"),
        ("backspace", b"i\x7f"),
        ("delete", b"i\x1b[3~"),
        ("open-below", b"o"),
        ("open-above", b"O"),
    ):
        path = Path(tmp, name + "-history.txt")
        path.write_bytes(original)
        s = session(path=path)
        try:
            s.send(b"\x1b[200~" + growth + b"\x1b[201~gg0l")
            s.output.clear()
            with no_address_space_growth(s.pid):
                s.send(keys)
            check(b"Not enough memory" in s.output, f"{name} ignored an unavailable undo snapshot")
            if name.startswith("open-"):
                check(s.cursor() == (1, 2), f"{name} moved the cursor despite failing")
            s.send(b"\x1b:w\r")
            check(path.read_bytes() == growth + original, f"{name} changed bytes without an undo snapshot")
            s.send(b"u:w\r")
            check(path.read_bytes() == original, f"{name} discarded the previous undo point")
        finally:
            quit_clean(s)


def test_insert_growth_failure_keeps_undo(tmp):
    path = Path(tmp, "full-page-history.txt")
    original = b"x" * 4095 + b"\n"
    path.write_bytes(original)
    s = session(path=path)
    try:
        s.send(b"rY")
        s.output.clear()
        with no_address_space_growth(s.pid):
            s.send(b"iQ")
        check(b"Not enough memory" in s.output, "inserting into a full mapping did not fail")
        s.send(b"\x1b:w\r")
        check(path.read_bytes() == b"Y" + original[1:], "failed growth changed the document")
        s.send(b"u:w\r")
        check(path.read_bytes() == original, "failed growth replaced the earlier undo revision")
    finally:
        quit_clean(s)


def test_ex_growth_failure_preserves_redo(tmp):
    root = Path(tmp)
    original = b"a\n" * 320
    replacement = b"b" * 64
    expanded = (replacement + b"\n") * 320
    source = root / "source.txt"
    source.write_bytes(expanded)
    for name, command, expected in (
        ("substitute", b":%s/a/" + replacement + b"/g\r", expanded),
        ("read", b":0read " + os.fsencode(source) + b"\r", expanded + original),
    ):
        path = root / f"{name}-memory.txt"
        path.write_bytes(original)
        s = session(path=path)
        try:
            s.send(command + b":w\r")
            check(path.read_bytes() == expected, f"initial {name} did not grow the document")
            s.send(b"u:w\r")
            check(path.read_bytes() == original, f"undo of {name} did not restore the small document")
            # The staging area already fits; the live document still has to grow.
            with no_address_space_growth(s.pid):
                s.output.clear()
                s.send(command)
                check(b"Not enough memory" in s.output, f"{name} did not report the refused allocation")
            s.send(b":w\r")
            check(path.read_bytes() == original, f"failed {name} changed the live document")
            s.send(b"\x12:w\r")
            check(path.read_bytes() == expected, f"failed {name} discarded the available redo")
        finally:
            quit_clean(s)


def test_raw_input_ignores_inherited_translations(tmp):
    path = os.path.join(tmp, "raw-input.txt")
    master, slave = pty.openpty()
    try:
        original = termios.tcgetattr(slave)
        original[0] |= termios.IGNCR | termios.INLCR | termios.ISTRIP | termios.IUCLC
        termios.tcsetattr(slave, termios.TCSANOW, original)
    except OSError:
        os.close(master)
        os.close(slave)
        raise
    with patch("run_tests.pty.openpty", return_value=(master, slave)):
        s = Session(path, rows=12, cols=60)
    try:
        s.send("iÉA\rZ")
        s.send(b"\x1b")
        s.send(b":wq\r")
        check(Path(path).read_bytes() == "ÉA\nZ".encode(), "raw input was translated by the terminal")
        check(termios.tcgetattr(master) == original, "editor did not restore the original terminal settings")
    finally:
        code = s.close()
    check(code == 0, f"editor exited with status {code}")


def test_signal_teardown():
    for sig, expected in ((signal.SIGINT, 130), (signal.SIGTERM, 143)):
        s = session("paste,mouse,focus,kitty,sync")
        s.drain(0.2)
        os.kill(s.pid, sig)
        s.drain(0.5)
        out = bytes(s.output)
        for seq in (b"\x1b[?2004l", b"\x1b[?1002l", b"\x1b[?1004l",
                    b"\x1b[<u", b"\x1b[?2026l", b"\x1b[0m\x1b[?25h"):
            check(seq in out, f"missing {sig.name} teardown sequence {seq!r}")
        code = s.close()
        check(code == expected, f"{sig.name} exit code was {code}")


def preview_png(width, rows, metadata=b""):
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    header = struct.pack(">IIBBBBB", width, len(rows), 8, 2, 0, 0, 0)
    text = chunk(b"tEXt", b"Comment\0" + metadata) if metadata else b""
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + text +
            chunk(b"IDAT", zlib.compress(b"".join(b"\0" + row for row in rows))) +
            chunk(b"IEND", b""))


def test_image_protocols(tmp):
    png = preview_png(1, [bytes((255, 0, 0))], b"x" * 5000)
    replacement = preview_png(1, [bytes((0, 255, 0))], b"y" * 5000)
    directory = os.path.join(tmp, "images")
    os.makedirs(directory, exist_ok=True)
    with open(os.path.join(directory, "a.png"), "wb") as handle:
        handle.write(png)
    with open(os.path.join(directory, "b.png"), "wb") as handle:
        handle.write(replacement)
    with open(os.path.join(directory, "c.png"), "wb") as handle:
        handle.write(b"ordinary text\n")
    with open(os.path.join(directory, "d.png"), "wb") as handle:
        handle.write(preview_png(1, [bytes(3)], b"x" * 262144))
    os.mkfifo(os.path.join(directory, "e.png"))

    kitty_frame = re.compile(rb"\x1b\[(\d+);(\d+)H\x1b_G([^;]+);([A-Za-z0-9+/=]*)\x1b\\")
    kitty_chunk = re.compile(rb"\x1b_Gm=([01]);([A-Za-z0-9+/=]+)\x1b\\")
    iterm_frame = re.compile(rb"\x1b\[1;41H\x1b\]1337;File=inline=1;width=40;height=22:"
                             rb"([A-Za-z0-9+/=]+)\x1b\\")
    graphics = re.compile(rb"\x1b_G(?:f|m|a=p)|\x1b\]1337;File=|\x1bP[\d;]*q")

    def check_kitty(frame, origin, size, *, image=None, placement=None):
        start = kitty_frame.search(frame)
        check(start is not None, "missing Kitty placement at an explicit cursor position")
        check(tuple(map(int, start.group(1, 2))) == origin, "Kitty placement left the Oil pane")
        opts = dict(item.split(b"=") for item in start.group(3).split(b","))
        check((int(opts[b"c"]), int(opts[b"r"])) == size, "Kitty rectangle exceeds the preview")
        check(opts[b"q"] == b"2" and opts[b"C"] == b"1",
              "Kitty placement was not quiet and cursor-preserving")
        ident = (opts[b"I"], opts[b"p"])
        check(all(int(value) > 0 for value in ident), "Kitty image and placement need stable IDs")
        erase_display = b"\x1b[2J"
        if image is None:
            check(ident == placement and opts[b"a"] == b"p" and not start.group(4),
                  "redrawing moved or duplicated the cached image instead of replacing its placement")
            check(b"\x1b[H\x1b[0m\x1b[J" in frame[:start.start()] and erase_display not in frame,
                  "the cached redraw did not erase text without evicting the image")
            check(all(cmd not in frame for cmd in (b"\x1b_Ga=d", b"\x1b_Gf=", b"\x1b_Gm=")),
                  "the cached redraw deleted the image or retransmitted image data")
            return ident
        check(opts[b"f"] == b"100" and opts[b"a"] == b"T" and opts.get(b"t", b"d") == b"d",
              "Kitty image was not a direct PNG transfer")
        check(erase_display in frame[:start.start()], "Kitty was emitted before the redraw")
        check(erase_display not in frame[start.end():], "Kitty was erased by the same redraw")
        chunks = [start.group(4)]
        more, end = opts[b"m"], start.end()
        while more == b"1":
            check(len(chunks[-1]) <= 4096 and len(chunks[-1]) % 4 == 0,
                  "Kitty nonfinal chunk violated the payload size or alignment limit")
            chunk = kitty_chunk.match(frame, end)
            check(chunk is not None, "Kitty continuation was not contiguous")
            more, payload = chunk.groups()
            chunks.append(payload)
            end = chunk.end()
        check(len(chunks) > 1 and more == b"0" and len(chunks[-1]) <= 4096 and
              base64.b64decode(b"".join(chunks), validate=True) == image,
              "Kitty chunks did not reconstruct the selected image")
        return ident

    for caps in ("kittyimg", "iterm", "sixel"):
        s = session(caps)
        try:
            if caps == "kittyimg":
                s.send(b":vsplit\r:split\r")
            s.send(f":Oil {directory}\r")
            s.send(b"j")
            mark = len(s.output)
            s.send(b"\x10")
            frame = bytes(s.output[mark:])
            if caps == "kittyimg":
                placement = check_kitty(frame, (12, 61), (20, 11), image=png)
                delete = b"\x1b_Ga=d,d=N,q=2,I=" + placement[0] + b"\x1b\\"
                mark = len(s.output)
                s.send(b"\x06")
                check_kitty(bytes(s.output[mark:]), (12, 61), (20, 11), placement=placement)
                mark = len(s.output)
                fcntl.ioctl(s.master, termios.TIOCSWINSZ, struct.pack("HHHH", 16, 57, 0, 0))
                s.send(b"\x06")
                check_kitty(bytes(s.output[mark:]), (8, 44), (14, 7), placement=placement)
                mark = len(s.output)
                s.send(b"j")
                after = bytes(s.output[mark:])
                check_kitty(after, (8, 44), (14, 7), image=replacement)
                check(after.index(delete) < after.index(b"\x1b_Gf=100,"),
                      "switching to a different PNG did not release the previous payload")
                mark = len(s.output)
                s.send(b"j")
                after = bytes(s.output[mark:])
                check(delete in after and b"ordinary text" in after and not graphics.search(after),
                      "switching to a text file did not clear just the Kitty preview")
                mark = len(s.output)
                s.send(b"j")
                after = bytes(s.output[mark:])
                check(b"[Image preview" in after and not graphics.search(after),
                      "oversized PNG was transmitted as a truncated image")
            elif caps == "iterm":
                image = iterm_frame.search(frame)
                check(image is not None and base64.b64decode(image.group(1), validate=True) == png,
                      "iTerm image payload or bounded pane placement was wrong")
                check(b"\x1b[2J" in frame[:image.start()] and b"\x1b[2J" not in frame[image.end():],
                      "iTerm image was painted outside the redraw")
                mark = len(s.output)
                s.send(b"\x1b")
                after = bytes(s.output[mark:])
                check(b"\x1b[2J" in after and b"\x1b]1337;File=none" not in after and
                      not graphics.search(after), "iTerm preview was not erased by the repaint")
                s.send(b"\x10")
                mark = len(s.output)
                # Freeze the editor so the resize cannot repaint the old image
                # before we exercise the teardown path.
                os.kill(s.pid, signal.SIGSTOP)
                try:
                    _, stopped = os.waitpid(s.pid, os.WUNTRACED)
                    check(os.WIFSTOPPED(stopped), "editor exited before image teardown")
                    fcntl.ioctl(s.master, termios.TIOCSWINSZ, struct.pack("HHHH", 12, 57, 0, 0))
                    os.kill(s.pid, signal.SIGTERM)
                finally:
                    os.kill(s.pid, signal.SIGCONT)
                s.drain()
                erased = re.findall(rb"\x1b\[(\d+);(\d+)H\x1b\[(\d+)X", bytes(s.output[mark:]))
                check([tuple(map(int, e)) for e in erased] == [(r, 41, 17) for r in range(1, 13)],
                      "iTerm teardown did not clip its old placement to the resized screen")
            else:
                check(b"[Image preview unavailable]" in frame and not graphics.search(frame),
                      "sixel output escaped the preview split instead of falling back")
                s.send(b"\x1bjjjj")
                mark = len(s.output)
                s.send(b"\x10")
                check(b"No regular file under cursor to preview" in bytes(s.output[mark:]),
                      "preview attempted to read a FIFO")
        finally:
            s.close()


def test_oil_preview_scrolling(tmp):
    directory = Path(tmp, "preview-scroll")
    directory.mkdir()
    line = b"0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"
    content = [line] + [f"row-{n:02}".encode() for n in range(1, 30)]
    content[12] = content[12].ljust(35, b"x")
    content[14] = b""
    (directory / "scroll.txt").write_bytes(
        b"".join(row + (b"\n" if i % 2 else b"\r\n") for i, row in enumerate(content[:-1]))
        + content[-1]
    )
    s = session(path=directory, rows=8, cols=40)
    try:
        s.send(b"j\x10")
        s.output.clear()
        s.send(b"zL")
        check(b"|" + line[16:] in s.output, "preview did not scroll to the right-hand edge")
        fcntl.ioctl(s.master, termios.TIOCSWINSZ, struct.pack("HHHH", 8, 80, 0, 0))
        s.output.clear()
        s.send(b"\x02")
        check(b"|" + line in s.output, "widening the pane left the preview scrolled too far right")
        s.send(b"\x06\x06\x06")
        s.output.clear()
        s.send(b"\x02")
        check(b"|" + content[12] + b" " in s.output and b"|row-15" in s.output
              and b"|row-11" not in s.output,
              "backward paging lost a long CRLF row or an adjacent empty row")
        s.send(b"\x06" * 6)
        check(s.cursor()[0] == 6, "paging past EOF did not clamp the preview cursor")
        s.output.clear()
        s.send(b"\x06")
        check(b"|row-29" in s.output, "preview omitted the final unterminated line")
        s.send(b"\x10:q!\r")
    finally:
        code = s.close()
    check(code == 0, f"editor exited with {code}")


def test_oil_preview_bounds_and_errors(tmp):
    directory = Path(tmp, "preview-bounds")
    directory.mkdir()
    file = directory / "cap-file"
    cap = 256 * 1024
    body = b"bounded text\n"
    file.write_bytes(body.ljust(cap, b"x"))
    target = Path(tmp, "preview-target")
    target.mkdir()
    (directory / "linked-folder").symlink_to(target, target_is_directory=True)
    for i in range(cap // 256):
        (target / f"entry-{i:04}".ljust(255, "x")).touch()

    s = session(path=directory)
    try:
        s.output.clear()
        s.send(b"/cap-file\r\x10")
        check(b"|bounded text" in s.output and b"Preview truncated" not in s.output,
              "a complete file exactly at the cap was not previewed")
        s.send(b"\x10")
        with file.open("ab") as handle:
            handle.write(b"!")
        s.output.clear()
        s.send(b"\x10")
        check(b"|bounded text" in s.output and b"Preview truncated" in s.output,
              "an over-cap file did not show both its prefix and a truncation notice")
        s.send(b"\x10")
        s.send(b"/linked-folder\r")
        s.output.clear()
        s.send(b"\x10")
        check(b"|entry-" in s.output and b"Preview truncated" not in s.output,
              "a symlink to an exactly full directory did not show a complete preview")
        s.send(b"\x10")
        (target / "overflow").touch()
        s.output.clear()
        s.send(b"\x10")
        check(b"|entry-" in s.output and b"Preview truncated" in s.output,
              "an over-cap directory did not show entries and a truncation notice")
        target.rename(target.with_name("moved-preview-target"))
        s.output.clear()
        s.send(b"\x10\x10")
        check(b"Could not load preview" in s.output and b"|entry-" not in s.output,
              "a vanished directory target did not report the read failure")
        s.send(b":q!\r")
    finally:
        code = s.close()
    check(code == 0, f"editor exited with {code}")


def test_failed_redraw_keeps_displayed_image_state(tmp):
    image_dir = Path(tmp, "redraw-image")
    image_dir.mkdir()
    (image_dir / "image.png").write_bytes(preview_png(1, [bytes((255, 0, 0))]))
    s = session("sync,kittyimg,altscreen")
    try:
        s.send(f":vsplit\r:Oil {image_dir}\rj\x10")
        upload = b"\x1b_Gf=100,"
        place = b"\x1b_Ga=p,"
        enter, leave = b"\x1b[?1049h", b"\x1b[?1049l"
        check(enter in s.output and upload in s.output and s.output.index(enter) < s.output.index(upload),
              "the initial image was not drawn on the alternate screen")
        delete = b"\x1b_Ga=d,d=N,q=2,I=" + str(s.pid).encode() + b"\x1b\\"
        fcntl.ioctl(s.master, termios.TIOCSWINSZ, struct.pack("HHHH", 3, 80, 0, 0))
        s.output.clear()
        s.send(b"\x06")
        check(delete in s.output and place not in s.output and upload not in s.output,
              "shrinking the pane out of view did not remove its cached image")
        fcntl.ioctl(s.master, termios.TIOCSWINSZ, struct.pack("HHHH", 24, 80, 0, 0))
        s.output.clear()
        s.send(b"\x06")
        check(upload in s.output, "the image was not retransmitted when its pane returned")

        with no_address_space_growth(s.pid):
            fcntl.ioctl(s.master, termios.TIOCSWINSZ, struct.pack("HHHH", 1600, 120, 0, 0))
            s.output.clear()
            s.send(b"\x06")
            check(b"not enough memory to draw the terminal" in s.output and
                  all(cmd not in s.output for cmd in (place, upload, delete)),
                  "the failed frame sent staged Kitty output")
        fcntl.ioctl(s.master, termios.TIOCSWINSZ, struct.pack("HHHH", 24, 80, 0, 0))
        s.output.clear()
        s.send(b"\x06")
        check(place in s.output and upload not in s.output and delete not in s.output,
              "a discarded redraw invalidated the still-displayed image")

        with no_address_space_growth(s.pid):
            fcntl.ioctl(s.master, termios.TIOCSWINSZ, struct.pack("HHHH", 1600, 120, 0, 0))
            s.output.clear()
            s.send(b"\x10")
            check(b"not enough memory to draw the terminal" in s.output and delete not in s.output,
                  "the failed frame did not discard its staged image deletion")
        s.output.clear()
        s.send(b":qa!\r")
        check(s.output.count(delete) == 1 and leave in s.output and
              s.output.index(delete) < s.output.index(leave),
              "teardown did not delete the still-displayed image before leaving the alternate screen")
    finally:
        code = s.close()
    check(code == 0, f"editor exited with {code}")


def test_pointer_shape(tmp):
    path = os.path.join(tmp, "pointer.txt")
    with open(path, "wb") as handle:
        handle.write(b"see http://example.com/x here\n")
    other = Path(tmp, "pointer-neighbor.txt")
    other.write_bytes(b"no hyperlink here\n")
    s = session("mouse,pointer,osc8", path)
    try:
        for col, row, shape in (
            (10, 1, b"text"),
            (2, 1, b"default"),
            (12, 23, b"text"),
            (12, 24, b"default"),
            (12, 23, b"text"),
            (2, 23, b"default"),
        ):
            s.output.clear()
            s.send(f"\x1b[<35;{col};{row}M")
            check(b"\x1b]22;" + shape + b"\x1b\\" in s.output,
                  f"wrong pointer shape on row {row}, column {col}")
        s.send(f"\x1b[<35;10;1M:vsplit {other}\r")
        active_cursor = s.cursor()
        s.output.clear()
        s.send(b"\x1b[<35;12;23M")
        check(b"\x1b]22;default\x1b\\" in s.output,
              "a split reused the old single-window status path bounds")
        s.output.clear()
        s.send(b"\x1b[<35;10;1M")
        check(b"\x1b]22;text\x1b\\" in s.output and s.cursor() == active_cursor,
              "hover did not hit the inactive link without moving focus")
    finally:
        s.send(b":qa!\r")
        check(s.close() == 0, "editor did not exit after pointer shape test")


def test_pointer_shape_with_search_preview(tmp):
    path = Path(tmp, "pointer-search.txt")
    path.write_bytes(b"plain text\n" * 19 + b"needle https://example.org/search\n")
    s = session("mouse,pointer,osc8", path, rows=8)
    try:
        s.send(b":set incsearch\r")
        s.output.clear()
        s.send(b"/needle")
        check(b"https://example.org/search" in s.output, "incremental search did not draw the match")
        s.output.clear()
        s.send(b"\x1b[<35;10;6M")
        check(b"\x1b]22;text\x1b\\" in s.output,
              "hover over the search preview link used the saved viewport")
    finally:
        s.send(b"\x1b")
        quit_clean(s)


def test_disable_overrides():
    os.environ["VIMLITE_TERM_CAPS"] = "all"
    os.environ["VIMLITE_TERM_DISABLE"] = "mouse,osc52"
    s = Session(rows=24, cols=80)
    out = bytes(s.output)
    check(b"\x1b[?1006h" not in out, "disabled mouse was enabled")
    check(b"\x1b[?2004h" in out, "unrelated capability was disabled")
    quit_clean(s)
    os.environ.pop("VIMLITE_TERM_DISABLE", None)


def test_disable_without_caps():
    s = session("", preload=b"\x1b[?1;2c\x1b[?1u",
                env={"VIMLITE_TERM_DISABLE": "mouse,osc52"})
    out = bytes(s.output)
    check(b"\x1b[?2004h" in out, "negotiated paste should survive disable override")
    check(b"\x1b[?1006h" not in out, "disabled mouse was enabled after negotiation")
    quit_clean(s)
    os.environ.pop("VIMLITE_TERM_DISABLE", None)


def test_osc52_paste(tmp):
    root = Path(tmp)
    source = root / "external file.txt"
    source.write_bytes(b"clipboard file\n")
    payload = base64.b64encode(source.as_uri().encode())
    prefix = b"\x1b]52;c;"
    for i, (data, end, valid) in enumerate((
        (payload, b"\x1b\\", True),
        (payload, b"\x07", True),
        (payload + b"!!!!", b"\x1b\\", False),
    )):
        directory = root / f"paste-oil-{i}"
        directory.mkdir()
        with patch.dict(os.environ, {"OIL_CLIP_PASTE": "/dev/null"}):
            s = session("osc52", directory)
        try:
            s.output.clear()
            # Session.send spaces out lone Esc keys; OSC must arrive as wire bytes.
            os.write(s.master, b"gP" + prefix + data + end)
            s.drain(0.4)
            check(prefix + b"?" in s.output, "OSC 52 query was not emitted")
            if valid:
                check(b"Copy staged; edit its name before saving" in s.output,
                      "OSC 52 paste did not stage the URI")
                s.send(b":w\r")
                s.send(b"y")
                check((directory / source.name).read_bytes() == source.read_bytes(),
                      "OSC 52 staged a different file")
            else:
                check(b"System clipboard unavailable" in s.output and b"Copy staged" not in s.output,
                      "malformed clipboard data was partially accepted")
        finally:
            quit_clean(s)


def test_osc52_long_uri(tmp):
    root = Path(tmp)
    nested = root.joinpath(*(" " * 220 + str(i) for i in range(16)))
    nested.mkdir(parents=True)
    source = nested / "clipboard.txt"
    source.write_bytes(b"contents from a long URI\n")
    payload = base64.b64encode(source.as_uri().encode())
    destination = root / "paste-long-osc52"
    destination.mkdir()
    with patch.dict(os.environ, {"OIL_CLIP_PASTE": "/dev/null"}):
        s = session("osc52", destination)
    try:
        with os.fdopen(os.dup(s.master), "wb") as wire:
            wire.write(b"gP\x1b]52;c;" + payload + b"\x1b\\")
        s.drain(0.5)
        check(b"Copy staged" in s.output, "OSC 52 truncated a long encoded URI")
        s.send(b":w\r")
        s.send(b"y")
        check((destination / source.name).read_bytes() == source.read_bytes(),
              "OSC 52 changed the decoded path")
    finally:
        quit_clean(s)


def test_bracketed_paste_escapes(tmp):
    path = os.path.join(tmp, "paste-esc.txt")
    s = session("paste", path)
    s.send(b"i")
    s.send(b"a\x1b[200~b\x1b[97u:c\x1b[201~")
    s.send(b"\x1b:w\r")
    s.drain(0.2)
    s.send(b":q!\r")
    s.close()
    with open(path, "rb") as handle:
        check(handle.read() == b"ab:c", "pasted escape sequences were interpreted or leaked")

def test_float_render(tmp):
    directory = os.path.join(tmp, "float-term")
    os.makedirs(directory, exist_ok=True)
    with open(os.path.join(directory, "a.txt"), "wb") as handle:
        handle.write(b"x")
    for index in range(12):
        Path(directory, f"b{index:02}.txt").touch()
    Path(directory, "z" * 50 + "TAIL界").touch()
    s = session("", os.path.join(directory, "a.txt"))
    s.send((":Oil --float %s\r" % directory).encode())
    s.drain(0.4)
    out = bytes(s.output)
    check(b"\x1b[H\x1b[0m\x1b[2J" in out, "float repaint did not home the cursor")
    check(b"\x1b[23;1H OIL " in out, "float status label was truncated")
    s.output.clear()
    s.send(b"G$")
    check("TAIL界 |".encode() in s.output and s.cursor() == (12, 59),
          "floating Oil did not scroll to keep the last entry and its wide cell in the frame")
    s.output.clear()
    s.send(b"g?")
    check(b"Oil: Enter open" in s.output and s.cursor() == (12, 59),
          "Oil help replaced the floating pane's screen cursor")
    s.send(b"q")
    s.output.clear()
    s.send(":" + "x" * 100 + "TAIL")
    check(b":<" + b"x" * 74 + b"TAIL\x1b[" in s.output, "float prompt hid the editing point")
    s.send(b"\x03")
    s.send(b":q!\r")
    s.drain(0.2)
    s.send(b":q!\r")
    s.close()


def test_oil_help_small_terminal(tmp):
    directory = Path(tmp, "tiny-oil-help")
    directory.mkdir()
    Path(directory, "entry.txt").touch()
    s = session(path=str(directory), rows=3, cols=8)
    try:
        s.output.clear()
        s.send(b"g?")
        check(b"\x1b[1;1H+------+\x1b[2;1H|Oil: E|\x1b[3;1H+------+" in s.output,
              "Oil help failed to fit one content row between its borders")
        s.output.clear()
        fcntl.ioctl(s.master, termios.TIOCSWINSZ, struct.pack("HHHH", 3, 2, 0, 0))
        s.drain(0.6)
        check(b"\x1b[1;1HOi\x1b[2;1HCt\x1b[3;1HCt" in s.output,
              "Oil help discarded its content instead of its border on a two-column terminal")
        s.send(b"q")
    finally:
        quit_clean(s)


def test_pointer_teardown(tmp):
    path = os.path.join(tmp, "pointer-quit.txt")
    with open(path, "wb") as handle:
        handle.write(b"see http://example.com/x here\n")
    s = session("mouse,pointer,osc8", path)
    s.send(b"\x1b[<35;10;1M")
    s.drain(0.2)
    mark = len(bytes(s.output))
    s.send(b":q!\r")
    s.close()
    check(b"\x1b]22;default\x1b\\" in bytes(s.output)[mark:],
          "pointer shape was not restored on exit")


def test_disable_graphics_pointer(tmp):
    path = os.path.join(tmp, "disabled.txt")
    with open(path, "wb") as handle:
        handle.write(b"see http://example.com/x here\n")
    s = session("all", path, env={"VIMLITE_TERM_DISABLE": "pointer,kittyimg"})
    s.send(b"\x1b[<35;10;1M")
    s.drain(0.2)
    check(b"\x1b]22;" not in bytes(s.output), "disabled pointer was emitted")
    s.send(b":q!\r")
    s.close()
    os.environ.pop("VIMLITE_TERM_DISABLE", None)


def test_da1_osc52(tmp):
    directory = os.path.join(tmp, "da1-osc52")
    os.makedirs(directory, exist_ok=True)
    with open(os.path.join(directory, "a.txt"), "wb") as handle:
        handle.write(b"x")
    s = session("", directory, preload=b"\x1b[?1;52c")
    s.send(b":Oil\rjgY")
    s.drain(0.4)
    check(b"\x1b]52;c;" in bytes(s.output),
          "DA1 extension 52 did not enable OSC 52")
    quit_clean(s)

def test_oil_crossdir_copy(tmp):
    src = os.path.join(tmp, "copy-src")
    dst = os.path.join(tmp, "copy-dst")
    os.makedirs(src)
    os.makedirs(dst)
    with open(os.path.join(src, "bb.txt"), "wb") as handle:
        handle.write(b"BBBB")
    with open(os.path.join(dst, "dd.txt"), "wb") as handle:
        handle.write(b"DDDD")
    s = session("", src)
    s.send(b"/bb.txt\r")
    s.drain(0.1)
    s.send(b"y")
    s.drain(0.2)
    s.send((":Oil %s\r" % dst).encode())
    s.drain(0.4)
    s.send(b"p")
    s.drain(0.2)
    s.send(b"0Di")
    s.send(b"copied.txt")
    s.send(b"\x1b")
    s.send(b":w\r")
    s.drain(0.2)
    s.send(b"y")
    s.drain(0.4)
    s.close()
    with open(os.path.join(dst, "copied.txt"), "rb") as handle:
        check(handle.read() == b"BBBB",
              "cross-directory Oil copy used the wrong source file")

def test_oil_regressions(tmp):
    directory = os.path.join(tmp, "oil-regress")
    os.makedirs(directory, exist_ok=True)
    for name in ("a.txt", "b.txt", "c.txt"):
        with open(os.path.join(directory, name), "wb") as handle:
            handle.write(b"x")

    s = session("", directory)
    s.send(b"o staged.txt\x1b"); s.drain(0.2)
    mark = len(bytes(s.output))
    s.send(b"_"); s.drain(0.3)
    check(b"Write Oil changes" in bytes(s.output)[mark:],
          "Oil cwd navigation discarded staged changes")
    s.send(b":q!\r")
    s.close()

def main():
    global EDITOR
    if len(sys.argv) > 1:
        EDITOR = sys.argv[1]
    import run_tests
    run_tests.EDITOR = EDITOR
    with tempfile.TemporaryDirectory(prefix="vl-term-") as tmp:
        run("negotiation", lambda: test_negotiation(tmp))
        run("late device attributes", lambda: test_late_device_attributes(tmp))
        run("terminal reply validation", lambda: test_terminal_reply_validation(tmp))
        run("negotiated Escape lookahead", lambda: test_negotiation_preserves_escape_lookahead_order(tmp))
        run("input EOF and descriptor errors", lambda: test_input_eof(tmp))
        run("capability modes", test_capability_modes)
        run("alternate screen", lambda: test_alt_screen(tmp))
        run("bracketed paste", lambda: test_bracketed_paste(tmp))
        run("large literal paste", lambda: test_large_literal_paste(tmp))
        run("fragmented paste terminator", lambda: test_fragmented_paste_end(tmp))
        run("command-mode paste", lambda: test_paste_command_mode(tmp))
        run("embedded NUL in Ex command", lambda: test_command_rejects_embedded_nul(tmp))
        run("oversized CSI recovery", lambda: test_oversized_csi_keeps_following_input(tmp))
        run("partial terminal frames", lambda: test_partial_terminal_frames(tmp))
        run("CSI paste and Insert markers", lambda: test_csi_paste_and_insert_markers(tmp))
        run("kitty key fields", lambda: test_kitty_key_fields(tmp))
        run("kitty UTF-8 text", lambda: test_kitty_utf8_text(tmp))
        run("kitty Unicode scalars", lambda: test_kitty_unicode_scalars(tmp))
        run("invalid kitty associated text", lambda: test_kitty_invalid_text(tmp))
        run("search raw UTF-8 input", lambda: test_search_raw_utf8_input(tmp))
        run("legacy high bytes are not keys", lambda: test_legacy_high_bytes_are_not_keys(tmp))
        run("kitty release", lambda: test_kitty_release(tmp))
        run("kitty control keys", lambda: test_kitty_control_keys(tmp))
        run("keypad Enter and navigation", lambda: test_keypad_enter_and_navigation(tmp))
        run("vertical goal across short rows", lambda: test_vertical_goal_across_short_rows(tmp))
        run("mouse click", lambda: test_mouse_click(tmp))
        run("mouse Unicode cells", lambda: test_mouse_unicode_cells(tmp))
        run("mouse split and non-text cells", lambda: test_mouse_split_and_non_text_cells(tmp))
        run("mouse uses painted inactive view", lambda: test_mouse_uses_painted_inactive_view(tmp))
        run("quickfix click and index", lambda: test_quickfix_click_and_index(tmp))
        run("focus events", test_focus_events)
        run("focus macro guard", lambda: test_focus_macro_guard(tmp))
        run("OSC 52 clipboard", lambda: test_osc52_copy(tmp))
        run("OSC 8 hyperlinks", lambda: test_osc8_link(tmp))
        run("multiple and horizontally clipped OSC 8 hyperlinks", lambda: test_osc8_multiple_links(tmp))
        run("OSC 8 destination length", lambda: test_osc8_destination_length(tmp))
        run("title and cwd", lambda: test_title_and_cwd(tmp))
        run("status text with control and wide characters", lambda: test_status_text_with_hostile_filename(tmp))
        run("narrow status and tabline margins", lambda: test_narrow_status_and_tabline(tmp))
        run("idle resize preserves prompt", lambda: test_idle_resize_preserves_prompt(tmp))
        run("prompt viewport clipping", lambda: test_prompt_viewport(tmp))
        run("split completion notice", lambda: test_split_completion_notice(tmp))
        run("malformed document UTF-8", lambda: test_malformed_document_utf8(tmp))
        run("cursor at a UTF-8 edit seam", lambda: test_edits_repair_new_utf8_scalar_at_cursor(tmp))
        run("Unicode viewport cells", lambda: test_unicode_viewport_cells(tmp))
        run("wide glyph in one cell", lambda: test_wide_glyph_in_one_cell(tmp))
        run("combining suffix after a tab", lambda: test_combining_suffix_after_tab(tmp))
        run("Unicode cursor columns", lambda: test_unicode_cell_columns(tmp))
        run("synchronised output", lambda: test_synchronized_output(tmp))
        run("redraw memory recovery", lambda: test_redraw_recovers_after_allocation_failure(tmp))
        run("join long final row without scratch growth", lambda: test_join_long_final_row_without_scratch_growth(tmp))
        run("indent allocation failure preserves document", lambda: test_indent_growth_failure_preserves_document(tmp))
        run("Ex allocation failure preserves redo", lambda: test_ex_growth_failure_preserves_redo(tmp))
        run("insert undo allocation failure preserves edit history", lambda: test_insert_failure_keeps_undo(tmp))
        run("insert growth failure preserves edit history", lambda: test_insert_growth_failure_keeps_undo(tmp))
        run("signal teardown", test_signal_teardown)
        run("inherited terminal input flags", lambda: test_raw_input_ignores_inherited_translations(tmp))
        run("image protocols", lambda: test_image_protocols(tmp))
        run("Oil preview scrolling", lambda: test_oil_preview_scrolling(tmp))
        run("Oil preview bounds and errors", lambda: test_oil_preview_bounds_and_errors(tmp))
        run("image state after failed redraw", lambda: test_failed_redraw_keeps_displayed_image_state(tmp))
        run("pointer shape", lambda: test_pointer_shape(tmp))
        run("pointer shape with search preview", lambda: test_pointer_shape_with_search_preview(tmp))
        run("disable overrides", test_disable_overrides)
        run("disable after negotiation", test_disable_without_caps)
        run("OSC 52 paste", lambda: test_osc52_paste(tmp))
        run("OSC 52 long URI paste", lambda: test_osc52_long_uri(tmp))
        run("paste escape safety", lambda: test_bracketed_paste_escapes(tmp))
        run("float repaint", lambda: test_float_render(tmp))
        run("Oil help on a tiny terminal", lambda: test_oil_help_small_terminal(tmp))
        run("pointer teardown", lambda: test_pointer_teardown(tmp))
        run("disable graphics/pointer", lambda: test_disable_graphics_pointer(tmp))
        run("DA1 OSC 52", lambda: test_da1_osc52(tmp))
        run("oil regressions", lambda: test_oil_regressions(tmp))
        run("oil crossdir copy", lambda: test_oil_crossdir_copy(tmp))
    print(f"{tests_run[0]} terminal integration tests run, {len(failures)} failed")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
