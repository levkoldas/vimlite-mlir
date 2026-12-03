"""Regression tests for characterwise, linewise, and blockwise Visual mode."""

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


def session_for(text):
    path = os.path.join(tempfile.mkdtemp(), "visual.c")
    with open(path, "wb") as handle:
        handle.write(text)
    session = rt.Session(path)
    time.sleep(0.4)
    session.drain(0.3)
    return session, path


def finish(session, path):
    session.send(b":w\r")
    time.sleep(0.3)
    session.drain(0.3)
    session.close()
    with open(path, "rb") as handle:
        return handle.read()



def test_visual_edits():
    cases = (
        ("diagonal-block-delete", b"abcdef\nABCDEF\n", b"lll\x16jhhd", b"aef\nAEF\n"),
        ("swapped-block-corners", b"abcdef\nABCDEF\n", b"lll\x16jhhod", b"aef\nAEF\n"),
        ("delete-puts-a-rectangle", b"abcdef\nABCDEF\n", b"l\x16jld0P", b"bcadef\nBCADEF\n"),
        ("named-block-put-pads-and-extends", b"abcd\nABCD\nxy", b'l\x16jl"ay3G0"a2p',
         b"abcd\nABCD\nxbcbcy\n BCBC"),
        ("block-put-lands-on-the-first-row-of-a-ragged-register", b"\nA\ntarget\nother\n",
         b"\x16jy3G0Px", b"\nA\narget\nAother\n"),
        ("insert-skips-short-rows", b"abcd\nx\nxyzw\n", b"ll\x163GllIQ\r",
         b"abQcd\nx\nxyQzw\n"),
        ("append-pads-to-the-block-edge", b"abcde\nx\nxyzwv\n", b"ll\x163GlllAQ\r",
         b"abcdQe\nx   Q\nxyzwQv\n"),
        ("block-insert-and-append-round-out-tab-and-wide-cells",
         "abcde\na\tZ\nab界\u0301Z\nABCDE\n".encode(),
         b":set ts=4\rll\x164GllAQ\rgg0ll\x164GllIR\r",
         "abRcQde\naR\tQZ\nabR界\u0301QZ\nABRCQDE\n".encode()),
        ("block-keeps-column-on-short-ending-row", b"abcd\nx\n", b"ll\x16jd", b"abd\nx\n"),
        ("swapped-block-corners-do-not-snap-rectangle-to-tabs", b"abcdef\na\txy\n",
         b":set ts=4\rll\x16jlOod", b"abf\nay\n"),
        ("block-delete-lands-before-line-terminator", b"abc\n12345\n",
         b"ll\x16jldx", b"a\n125\n"),
        ("block-delete-includes-combining-suffix", "a界\u0301x\nb界\u0301y\n".encode(),
         b"l\x16jd", b"ax\nby\n"),
        ("block-delete-anchored-on-a-combining-suffix-of-a-tab", "a\t\u0301x\n".encode(),
         b"ll\x16d", b"ax\n"),
        ("block-append-at-combining-endpoint", "a界\u0301x\n".encode(),
         b"ll\x16AQ\r", "a界\u0301Qx\n".encode()),
        ("block-put-after-combining-suffix", "X\na\t\u0301z\n".encode(),
         b"\x16y2Gllp", "X\na\t\u0301Xz\n".encode()),
        ("block-put-before-the-base-of-a-combining-suffix", "X\na\t\u0301z\n".encode(),
         b"\x16y2GllP", "X\naX\t\u0301z\n".encode()),
        ("empty-block-replacement-keeps-previous-undo", "\nbody\n\u0301\n".encode(),
         b"yy2GiX\x1b3G\x16Pu", "\nbody\n\u0301\n".encode()),
        ("block-case-keeps-the-cell-following-a-combining-suffix", "a界\u0301x\n".encode(),
         b"l\x16lU", "a界\u0301x\n".encode()),
        ("block-insert-is-one-undo-step", b"abcd\nABCD\n", b"l\x16jlAQ\ru", b"abcd\nABCD\n"),
        ("visual-o-keeps-document", b"abc\ndef\n", b"vo\x1b", b"abc\ndef\n"),
        ("visual-delete-saves-text-for-put-before", b"abc def", b"vlldP", b"abc def"),
        ("linewise-delete-removes-one-empty-row", b"\n\nx", b"Vd", b"\nx"),
        ("visual-cancel-drops-prefix", b"abcd\n", b"vg\x1bx", b"bcd\n"),
        ("visual-cancel-drops-count", b"abcd\n", b"v2\x1bx", b"bcd\n"),
        ("pending-mark-takes-precedence-over-yank", b"abcd\n", b"vmyld", b"cd\n"),
        ("switch-to-linewise-retains-range", b"abcd\nABCD\ntail\n", b"llvjlVd", b"tail\n"),
        ("switch-to-block-retains-anchor-column", b"abcd\nABCD\n", b"llvjh\x16d", b"ad\nAD\n"),
        ("switch-from-linewise-to-characterwise", b"AB\nCD\n", b"Vjvu", b"ab\ncD\n"),
        ("linewise-to-characterwise-object", "pre(😀)post\nother\n".encode(),
         b"Vi(d", b"pre()post\nother\n"),
        ("block-to-characterwise-object", b"pre(\n  content\n)post\nother\n",
         b"f(\x16i(d", b"pre(\n)post\nother\n"),
        ("block-to-linewise-object", b"one\ntwo\n\nthree\n",
         b"\x16ipd", b"\nthree\n"),
        ("counted-visual-object-consumes-count", b"x(a(b)c)y\n",
         b"fbv2i(ld", b"x(y\n"),
        ("press-active-block-key-to-cancel", b"abcd\nABCD\n", b"\x16j\x16x", b"abcd\nBCD\n"),
        ("press-active-line-key-to-cancel", b"abcd\nABCD\n", b"VjVx", b"abcd\nBCD\n"),
        ("visual-join-uses-reversed-range", b"A\n B\n  C\nD\n", b"3GVkkJ", b"A B C\nD\n"),
        ("visual-gJ-preserves-whitespace", b"A\n B\n  C\nD\n", b"VjjgJ", b"A B  C\nD\n"),
        ("block-horizontal-swap-and-uppercase", b"abcd\nabcd\n", b"\x16jllOlU", b"aBCd\naBCd\n"),
        ("prefixed-block-lowercase-redo-after-one-undo", b"ABCD\nABCD\n", b"l\x16jlguu\x12", b"AbcD\nAbcD\n"),
        ("linewise-case-includes-full-last-line", b"a\nlonger\n", b"VjU", b"A\nLONGER\n"),
        ("no-op-case-keeps-previous-undo", b"ABC\n", b"iX\x1bVUu", b"ABC\n"),
    )
    with tempfile.TemporaryDirectory() as root:
        path = os.path.join(root, "block.txt")
        for name, original, keys, expected in cases:
            rt.write_file(path, original)
            session = rt.Session(path, rows=10, cols=72)
            try:
                session.send(keys + b":w\r")
                with open(path, "rb") as handle:
                    actual = handle.read()
                if actual != expected:
                    print(f"expected {expected!r}, got {actual!r}")
                check(name, actual == expected)
            finally:
                rt.finish_quit(session)


def test_block_highlight():
    with tempfile.TemporaryDirectory() as root:
        path = os.path.join(root, "selection.txt")
        rt.write_file(path, b"abcdef\nABCDEF\n")
        session = rt.Session(path, rows=10, cols=72)
        try:
            session.output.clear()
            session.send(b"lll\x16jhh")
            frame = session.output
            check("block highlights only the same columns in each row",
                  b"a\x1b[7mbcd\x1b[27mef" in frame and b"A\x1b[7mBCD\x1b[27mEF" in frame)
            session.send(b"\x1b\x17v")
            session.output.clear()
            session.send(b"gg0lll\x16jhh")
            # The final frame has one highlighted rectangle and one plain view.
            frame = session.output.rsplit(b"\x1b[H", 1)[-1]
            check("visual block highlights only the active split",
                  frame.count(b"a\x1b[7mbcd\x1b[27mef") == 1 and b"abcdef" in frame)
        finally:
            session.send(b"\x1b:qa!\r")
            session.close()


def test_unicode_highlight_run():
    with tempfile.TemporaryDirectory() as root:
        path = os.path.join(root, "wide.txt")
        span = "界" * 12 + "海" + "界" * 11
        rt.write_file(path, (span + "end\n").encode())
        session = rt.Session(path, rows=8, cols=72)
        try:
            session.output.clear()
            session.send(b"v23l")
            check("unicode selection is one reverse-video run",
                  b"\x1b[7m" + span.encode() + b"\x1b[27mend" in session.output)
            session.send("\x1b:set hlsearch\r/海\r")
            session.output.clear()
            session.send(b"gg0v23l")
            highlighted = b"\x1b[43m" + "海".encode() + b"\x1b[49m"
            check("visual reverse survives the end of the search highlight",
                  highlighted + ("界" * 11).encode() + b"\x1b[27mend" in session.output)
        finally:
            session.send(b"\x1b")
            rt.finish_quit(session)


def test_case_preserves_closed_fold():
    with tempfile.TemporaryDirectory() as root:
        path = os.path.join(root, "folded.txt")
        rt.write_file(path, b"head\nhidden-a\nhidden-b\ntail\n")
        session = rt.Session(path, rows=8, cols=72)
        try:
            session.send(b"3zf")
            session.output.clear()
            session.send(b"VjU")
            check("linewise case does not discard closed folds",
                  b"HEAD" in session.output and b"TAIL" in session.output
                  and b"+-- fold" in session.output and b"HIDDEN" not in session.output)
            session.output.clear()
            session.send(b"zo")
            check("case conversion includes hidden lines in the selection",
                  b"HIDDEN-A" in session.output and b"HIDDEN-B" in session.output)
            session.send(b":w\r")
        finally:
            rt.finish_quit(session)


def main():
    rt.EDITOR = os.environ.get("VIMLITE_EDITOR", "./vimlite")

    s, p = session_for(b"hello world\n")
    s.send(b"vll")
    time.sleep(0.3)
    s.drain(0.5)
    out = bytes(s.output)
    check("visual-status", b"VISUAL" in out)
    check("selection-reverse-video", b"\x1b[7m" in out)
    s.send(b"y")
    time.sleep(0.3)
    s.drain(0.3)
    check("yank-status", b"yanked" in bytes(s.output))
    s.send(b"p")
    time.sleep(0.3)
    s.drain(0.3)
    check("paste-status", b"pasted" in bytes(s.output))
    finish(s, p)

    s2, p2 = session_for(b"hello world\n")
    s2.send(b"vll")
    time.sleep(0.3)
    s2.drain(0.3)
    s2.send(b"d")
    time.sleep(0.3)
    s2.drain(0.3)
    check("delete-status", b"deleted" in bytes(s2.output))
    saved = finish(s2, p2)
    check("delete-content", saved == b"lo world\n")
    s3, p3 = session_for(b"aaa\nbbb\nccc\n")
    s3.send(b"V")
    time.sleep(0.3)
    s3.drain(0.5)
    check("linewise-visual-status", b"VISUAL" in bytes(s3.output))
    s3.send(b"d")
    time.sleep(0.3)
    s3.drain(0.3)
    saved3 = finish(s3, p3)
    check("linewise-delete-content", saved3 == b"bbb\nccc\n")

    test_visual_edits()
    test_block_highlight()
    test_unicode_highlight_run()
    test_case_preserves_closed_fold()
    print(f"{checks - len(failures)}/{checks} visual tests passed")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
