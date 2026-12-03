#!/usr/bin/env python3
"""Comprehensive regression tests for Vim keys, motions, operators, text objects, macros, and Ex commands."""

import os
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run_tests as rt

failures = []
checks_run = 0


def check(name, cond, detail=""):
    global checks_run
    checks_run += 1
    if not cond:
        failures.append(name)
        print(f"FAIL {name}" + (f": {detail}" if detail else ""))


def edit_file(initial, keys):
    with tempfile.TemporaryDirectory() as tmp:
        p = Path(tmp) / "doc.txt"
        p.write_text(initial)
        s = rt.Session(str(p))
        try:
            s.drain(0.2)
            s.send(keys)
            s.drain(0.2)
            s.send(b":wq\r")
            s.drain(0.2)
            s.close()
        finally:
            pass
        return p.read_text()


def test_find_failures_stop_only_scripted_keys():
    for keys, expected in (
        (b":normal fZx\r", "aXbb\n"),
        (b":normal d2fXx\r", "aXbb\n"),
        (b":normal ;x\r", "aXbb\n"),
        (b":normal fX;x\r", "aXbb\n"),
        (b":normal fX,x\r", "aXbb\n"),
        (b":normal tXx\r", "Xbb\n"),
        (b":normal f\rx", "Xbb\n"),
        (b"qaf\x1bxq:e!\r@a", "Xbb\n"),
        (b"qafZxq:e!\r@a", "aXbb\n"),
    ):
        actual = edit_file("aXbb\n", keys)
        check(f"find-replay-{keys!r}", actual == expected, repr(actual))


def test_motions_and_find_repeat():
    # WORD motions W, B, E, ge, gE
    out = edit_file("foo-bar baz.qux end\n", b"WrX")
    check("motion-W", out == "foo-bar Xaz.qux end\n", repr(out))

    out = edit_file("foo-bar baz.qux end\n", b"ErX")
    check("motion-E", out == "foo-baX baz.qux end\n", repr(out))

    out = edit_file("foo-bar baz.qux end\n", b"$2BrX")
    check("motion-B", out == "foo-bar Xaz.qux end\n", repr(out))

    out = edit_file("one two three\n", b"2wgerX")
    check("motion-ge", out == "one twX three\n", repr(out))

    out = edit_file("foo-bar baz\n", b"WgErX")
    check("motion-gE", out == "foo-baX baz\n", repr(out))

    # _ (first non-blank), g_ (last non-blank), {count}| (column), + (next line first non-blank)
    out = edit_file("   hello   \n  world\n", b"$_rX")
    check("motion-underscore", out == "   Xello   \n  world\n", repr(out))

    out = edit_file("   hello   \n", b"g_rX")
    check("motion-g-underscore", out == "   hellX   \n", repr(out))

    out = edit_file("abcdef\n", b"4|rX")
    check("motion-bar-column", out == "abcXef\n", repr(out))

    out = edit_file("  first\n   second\n", b"+rX")
    check("motion-plus", out == "  first\n   Xecond\n", repr(out))

    # % matching bracket (including nested)
    out = edit_file("a(b(c)d)e\n", b"f(%rX")
    check("motion-percent-nested", out == "a(b(c)dXe\n", repr(out))

    # { and } paragraph motions
    out = edit_file("p1\n\np2\np2b\n\np3\n", b"}jrX")
    check("motion-paragraph-forward", out == "p1\n\nX2\np2b\n\np3\n", repr(out))

    # Find repeat ; (same direction) and , (opposite direction)
    out = edit_file("axbxcxdx\n", b"fx;r1,r2")
    check("find-semicolon-comma", out == "a2b1cxdx\n", repr(out))

    # Backward F with ; (same = backward) and , (opposite = forward)
    out = edit_file("axbxcxdx\n", b"$Fx;r1,r2")
    check("find-F-semicolon-comma", out == "axb1c2dx\n", repr(out))

    # Ctrl-G reports file info in status
    with tempfile.TemporaryDirectory() as tmp:
        p = Path(tmp) / "info.txt"
        p.write_text("line1\nline2\n")
        s = rt.Session(str(p))
        try:
            s.drain(0.2)
            s.output.clear()
            s.send(b"\x07")
            s.drain(0.2)
            check("ctrl-g-status", b"info.txt" in s.output)
        finally:
            s.send(b":qa!\r")
            s.close()


def test_sentence_motion_boundaries():
    original = '("é!") Next.domain?  Last!\n'
    cases = (
        ("forward-skips-closing-quote-and-paren", b")rV", original.replace("Next", "Vext")),
        ("forward-from-closer-stays-in-current-sentence", b"f))rV", original.replace("Next", "Vext")),
        ("backwards-ignores-embedded-period", b"f?(rV", original.replace("Next", "Vext")),
        ("backwards-from-start-reaches-previous-sentence", b"fL(rV", original.replace("Next", "Vext")),
        ("sentence-delete-stops-before-next-text", b"d)", "Next.domain?  Last!\n"),
    )
    for name, keys, expected in cases:
        actual = edit_file(original, keys)
        check(name, actual == expected, repr(actual))
    actual = edit_file("word.ending界", b")rX")
    check("sentence-motion-at-eof-keeps-scalar-boundary", actual == "word.endingX", repr(actual))


def test_normal_replace_runs():
    cases = (
        ("whole-unicode-scalars-and-last-replacement-cursor", "é😀A\n", "2r界x", "界A\n"),
        ("same-width-utf8-overwrite", "éåZ\n", "2rß", "ßßZ\n"),
        ("shrinking-replacement-undo-redo", "😀界A\n", "2rZu\x12", "ZZA\n"),
        ("rejected-count-does-not-cross-row", "😀x\nnext\n", "3rZ", "😀x\nnext\n"),
        ("rejected-count-preserves-undo", "abcd\n", "iX\x1b9rZu", "abcd\n"),
        ("identical-replacement-preserves-undo", "aabc\n", "xrau", "aabc\n"),
        ("repeat-replacement-reuses-character-and-accepts-count", "abcdef\nuvwxyz\n12345\n",
         "2réj0.j01.", "éécdef\nééwxyz\né2345\n"),
        ("enter-replaces-counted-scalars-with-one-break-and-moves-to-suffix",
         "aé😀xY\n", "l3r\rx", "a\n\n"),
        ("newline-replacement-at-unterminated-eof", "aé", "$r\n", "a\n\n"),
        ("newline-replacement-undo-redo-in-one-step", "aé😀xY\n", "l3r\ru\x12", "a\nY\n"),
        ("newline-replacement-repeat-keeps-count", "abcdef\nuvwxyz\n12345\n",
         "l3r\r4G0.", "a\nef\nuvwxyz\n\n45\n"),
        ("newline-replacement-repeat-accepts-count-override", "abcdef\nuvwxyz\n12345\n",
         "l3r\r4G02.", "a\nef\nuvwxyz\n\n345\n"),
        ("newline-replacement-does-not-cross-a-line", "éx\nnext", "3r\r", "éx\nnext"),
    )
    for name, original, keys, expected in cases:
        actual = edit_file(original, keys.encode())
        check(name, actual == expected, repr(actual))


def test_undo_redo_reset_vertical_goal():
    original = "0123456789\nx\nABCDEFGHIJ\n"
    for name, keys, first in (
        ("undo-uses-restored-cursor-column", b"lx8|jujjrX", "0123456789"),
        ("redo-uses-restored-cursor-column", b"lxu8|j\x12jjrX", "023456789"),
    ):
        actual = edit_file(original, keys)
        check(name, actual == f"{first}\nx\nAXCDEFGHIJ\n", repr(actual))


def test_decimal_edits():
    cases = (
        ("decimal-increments-past-signed-limit", "9223372036854775807\n", b"\x01", "9223372036854775808\n"),
        ("decimal-decrements-past-signed-limit", "-9223372036854775808\n", b"$\x18", "-9223372036854775809\n"),
        ("entire-large-magnitude-carries", "9" * 96, b"\x01", "1" + "0" * 96),
        ("entire-large-magnitude-borrows", "1" + "0" * 96 + "\n", b"\x18", "9" * 96 + "\n"),
        ("decimal-retains-long-padding", "0" * 96 + "9\n", b"\x01", "0" * 95 + "10\n"),
        ("decimal-crosses-zero-with-padding", "-0001 0010\n", b"2\x01", "0001 0010\n"),
        ("decrement-zero-with-padding", "0000\n", b"\x18", "-0001\n"),
        ("counted-borrow-trims-one-leading-digit", "1000000\n", b"100000\x18", "900000\n"),
        ("number-edit-undo-and-redo", "id 099\nnext\n", b"\x01u\x12", "id 100\nnext\n"),
        ("dot-repeats-count-and-direction", "id 010\nid 009\nid 020\n",
         b"3\x18j0.j02.", "id 007\nid 006\nid 018\n"),
        ("no-number-keeps-dot-and-does-not-cross-row", "7\nnone\n9\n",
         b"\x18j0\x01j0.", "6\nnone\n8\n"),
    )
    for name, original, keys, expected in cases:
        actual = edit_file(original, keys)
        check(name, actual == expected, repr(actual))


def test_toggle_case_preserves_eol_scalar():
    for ending in ("", "\nother\n"):
        actual = edit_file("aé" + ending, b"2~rX")
        check("case-toggle-lands-at-start-of-utf8-scalar", actual == "AX" + ending, repr(actual))


def test_editing_and_operators():
    # Counted x, X, r
    out = edit_file("abcdef\n", b"3x")
    check("counted-x", out == "def\n", repr(out))

    out = edit_file("abcdef\n", b"$2X")
    check("counted-X", out == "abcf\n", repr(out))

    out = edit_file("abcdef\n", b"3rZ")
    check("counted-r", out == "ZZZdef\n", repr(out))

    # s, S, C, Y, P, ~, gJ, R (replace mode)
    out = edit_file("hello\n", b"2sXY\x1b")
    check("cmd-s", out == "XYllo\n", repr(out))

    out = edit_file("  hello\nworld\n", b"Snew\x1b")
    check("cmd-S", out == "new\nworld\n", repr(out))

    out = edit_file("hello world\n", b"wCthere\x1b")
    check("cmd-C", out == "hello there\n", repr(out))

    out = edit_file("abc\ndef\n", b"YjP")
    check("cmd-Y-P", out == "abc\nabc\ndef\n", repr(out))

    out = edit_file("aBc\n", b"3~")
    check("cmd-tilde", out == "AbC\n", repr(out))

    out = edit_file("foo\n  bar\n", b"gJ")
    check("cmd-gJ", out == "foo  bar\n", repr(out))

    out = edit_file("hello world\n", b"RHI!\x1b")
    check("replace-mode-R", out == "HI!lo world\n", repr(out))

    # Ctrl-A / Ctrl-X number increment/decrement (with counts and negatives)
    out = edit_file("n = 9\n", b"\x01")
    check("ctrl-a-inc", out == "n = 10\n", repr(out))

    out = edit_file("n = 10\n", b"15\x18")
    check("ctrl-x-counted-negative", out == "n = -5\n", repr(out))

    # Case operators gu, gU, g~, gUU, guu
    out = edit_file("hello world\n", b"gUw")
    check("op-gUw", out == "HELLO world\n", repr(out))

    out = edit_file("HELLO WORLD\n", b"guu")
    check("op-guu", out == "hello world\n", repr(out))

    out = edit_file("AbCd ef\n", b"g~w")
    check("op-g-tilde-w", out == "aBcD ef\n", repr(out))

    # Indent operators >>, <<, >j, <j
    out = edit_file("a\nb\n", b":set et\r:set sw=4\r>j")
    check("op-indent-gt-j", out == "    a\n    b\n", repr(out))

    out = edit_file("    a\n    b\n", b"<j")
    check("op-dedent-lt-j", out == "a\nb\n", repr(out))

    # Visual c, ~, U, u, >, <
    out = edit_file("hello world\n", b"vwcHI\x1b")
    check("visual-c", out == "HIorld\n", repr(out))

    out = edit_file("ab cd\n", b"veU")
    check("visual-U", out == "AB cd\n", repr(out))


def test_motion_operator_boundaries():
    rows = "  first\n  second\n  third\n  fourth\n"
    cases = (
        ("delete-down-lines", rows, b"ldj", "  third\n  fourth\n"),
        ("delete-up-lines", rows, b"2Gldk", "  third\n  fourth\n"),
        ("delete-minus-lines", rows, b"2Gld-", "  third\n  fourth\n"),
        ("delete-enter-lines", rows, b"ld\r", "  third\n  fourth\n"),
        ("delete-underscore-lines", rows, b"ld2_", "  third\n  fourth\n"),
        ("multiply-operator-counts", "a\nb\nc\nd\ne\nf\ng\n", b"2d2j", "f\ng\n"),
        ("operator-count-before-zero", "abcdef\n", b"2l2d0", "cdef\n"),
        ("delete-to-eof-lines", rows.rstrip("\n"), b"2GldG", "  first"),
        ("delete-to-counted-gg", rows, b"4Gld2gg", "  first\n"),
        ("delete-to-counted-G", rows, b"ld2G", "  third\n  fourth\n"),
        ("yank-linewise-put", rows, b"lyjP", "  first\n  second\n" + rows),
        ("yank-does-not-move-forward", rows, b"^lyGrX", rows.replace("first", "fXrst")),
        ("no-up-from-first-row", rows, b"dk", rows),
        ("no-down-from-last-row", rows, b"4Gdj", rows),
        ("dollar-count-normal", "abc\nxy😀\nlast\n", b"2$rX", "abc\nxyX\nlast\n"),
        ("dollar-count-delete", "abé\nxy😀\nlast\n", b"ld2$", "a\nlast\n"),
        ("dollar-empty-row", "abc\n\nlast\n", b"jd$", "abc\n\nlast\n"),
        ("change-empty-row-to-dollar", "abc\n\nlast\n", b"jc$X\x1b", "abc\nX\nlast\n"),
        ("word-end-inclusive-utf8", "aé😀 suffix\n", b"de", " suffix\n"),
        ("previous-word-end-inclusive-utf8", "aé 😀z\n", b"wdge", "az\n"),
        ("last-nonblank-inclusive-utf8", "zé😀 \t\n", b"dg_", " \t\n"),
        ("delete-right-at-eol", "aé😀\n", b"$dlrX", "aX\n"),
        ("delete-word-preserves-row-break", "aé😀\n  suffix\n", b"dw", "\n  suffix\n"),
        ("change-word-keeps-separator", "é two tail\n", b"c2wX\x1b", "X tail\n"),
        ("bracket-motion-failure", "é no brackets\n", b"d%", "é no brackets\n"),
        ("find-count-failure-is-atomic", "aéX tail\n", b"d2fXrZ", "ZéX tail\n"),
        ("till-normal-keeps-scalar-boundary", "abéx\n", b"txrZ", "abZx\n"),
        ("find-forward-utf8-target", "abé😀tail\n", "df😀".encode(), "tail\n"),
        ("find-backward-exclusive-origin", "aé🍎z\n", "$dFé".encode(), "az\n"),
        ("till-backward-exclusive-origin", "xab🍎q\n", b"$dTx", "xq\n"),
        ("stationary-till-resets-vertical-goal", "0123456789\néx\nABCDEFGHIJ\n",
         "$jTéjrQ".encode(), "0123456789\néx\nAQCDEFGHIJ\n"),
        ("find-reverse-repeat-operator", "aXé😀z\n", b"fX$d,", "az\n"),
        ("till-repeat-keeps-scalar-boundary", "aéX😀Xq\n", b"tX;rR", "aéXRXq\n"),
        ("counted-till-repeat-counts-adjacent", "a😀😀q\n", "t😀2;rZ".encode(), "aZ😀q\n"),
        ("counted-reverse-till-operator", "qX😀XqXz\n", b"tX$d2,", "qX😀Xz\n"),
        ("failed-find-updates-repeat-target", "abX\ncZq\n", b"fXfZj0;rR", "abX\ncRq\n"),
        ("cancelled-find-keeps-repeat-target", "aXbXq\n", b"fXdf\x1b;rR", "aXbRq\n"),
        ("backward-unicode-till-repeat-skips-adjacent", "q😀é😀z\n", "$T😀;rR".encode(), "q😀R😀z\n"),
        ("reverse-till-does-not-change-repeat-direction", "aX😀XéXqXz\n", b"tX;;,;rR", "aX😀XRXqXz\n"),
        ("missing-counted-repeat-does-not-move-or-forget-target", "aéX😀Xq\n", b"fX9;;rR", "aéX😀Rq\n"),
        ("find-does-not-cross-newline", "ab\nxq\n", b"dfxrR", "Rb\nxq\n"),
        ("column-clamps-to-scalar", "aé😀\n", b"99|rX", "aéX\n"),
        ("column-inside-wide-scalar", "a😀z\n", b"3|rX", "aXz\n"),
        ("sentence-at-eof-keeps-scalar-boundary", "one 😀", b")x", "one "),
        ("undo-restores-motion-origin", "aé😀 tail\n", b"ldeurX", "aX😀 tail\n"),
    )
    for name, initial, keys, expected in cases:
        out = edit_file(initial, keys)
        check(name, out == expected, repr(out))


def test_word_and_column_boundaries():
    cases = (
        ("dollar-lands-on-last-visible-base", "a界\u0301\n", b"$rX", "aX\u0301\n"),
        ("word-start-counts-punctuation-run", "é--bc tail\n", b"2wrX", "é--Xc tail\n"),
        ("word-end-finds-punctuation-run", "é--bc tail\n", b"erX", "é-Xbc tail\n"),
        ("word-backward-finds-punctuation-run", "é--bc tail\n", b"2wbrX", "éX-bc tail\n"),
        ("previous-word-end-finds-punctuation-run", "é--bc tail\n", b"2wgerX", "é-Xbc tail\n"),
        ("word-start-counts-empty-not-whitespace-only-rows", "one\n\n \t\ntwo\nthree\n",
         b"2wrX", "one\n\n \t\nXwo\nthree\n"),
        ("word-start-counts-distinct-empty-rows", "one\n\n\ntwo\nthree\n",
         b"3WrX", "one\n\n\nXwo\nthree\n"),
        ("word-backward-counts-empty-row", "one\n\n \t\ntwo\n", b"4G2BrX", "Xne\n\n \t\ntwo\n"),
        ("previous-word-end-counts-empty-row", "one\n\n \t\ntwo\n", b"4G2gErX", "onX\n\n \t\ntwo\n"),
        ("word-end-skips-empty-row", "one\n\n \t\ntwo\n", b"2ErX", "one\n\n \t\ntwX\n"),
        ("word-start-clamps-before-final-line-break", "one界\n", b"3wrX", "oneX\n"),
        ("word-start-clamps-to-final-unterminated-scalar", "one界", b"3WrX", "oneX"),
        ("word-end-reaches-trailing-whitespace-at-eof", "one   \n", b"2ErX", "one  X\n"),
        ("counted-delete-can-reach-the-exclusive-word-end", "one界\n", b"d3w", "\n"),
        ("delete-word-stops-at-punctuation", "é--bc tail\n", b"dw", "--bc tail\n"),
        ("change-word-count-skips-empty-rows", "aa\n\n\nbb cc dd\n", b"c3wX\x1b", "X dd\n"),
        ("change-word-on-empty-row-preserves-newline", "aa\n\nbb\n", b"jcwX\x1b", "aa\nX\nbb\n"),
        ("last-nonblank-lands-at-scalar-start", "aé😀 \t\n", b"g_rX", "aéX \t\n"),
        ("first-nonblank-clamps-whitespace-only-line", " \t \nnext\n", b"^rX", " \tX\nnext\n"),
        ("insert-at-first-nonblank-keeps-full-indent", " \t \nnext\n", b"IX\x1b", " \t X\nnext\n"),
        ("column-inside-tab-preserves-requested-vertical-cell", "a\tz\n0123456789\n",
         b"5|jrX", "a\tz\n0123X56789\n"),
    )
    for name, initial, keys, expected in cases:
        actual = edit_file(initial, keys)
        check(name, actual == expected, repr(actual))

    long_prefix = "a" * 100_000
    actual = edit_file(long_prefix + "bc\n", b"100001|rX")
    check("absolute-column-count-exceeds-repeat-cap", actual == long_prefix + "Xc\n", repr(actual[-12:]))
    actual = edit_file(long_prefix + "bc\n", b"2d50001|")
    check("operator-multiplies-unclamped-column-counts", actual == "c\n", repr(actual[-12:]))


def test_counted_char_delete_undo():
    for key, initial, keys, edited in (
        ("x", "aé中😀\nnext\n", b"l99x", "a\nnext\n"),
        ("X", "left\né中😀Z\n", b"j$99X", "left\nZ\n"),
        ("s", "aé😀中\nnext\n", b"l2sXY\x1b", "aXY中\nnext\n"),
        ("s-insert-Delete", "aé😀Z中\nnext\n", b"l2sX\x1b[3~Y\x1b", "aXY中\nnext\n"),
    ):
        out = edit_file(initial, keys)
        check(f"counted-{key}-utf8", out == edited, repr(out))
        out = edit_file(initial, keys + b"u")
        check(f"counted-{key}-undo", out == initial, repr(out))
        out = edit_file(initial, keys + b"u\x12")
        check(f"counted-{key}-redo", out == edited, repr(out))


def test_join_undo():
    for key, edited in ((b"J", "foo bar baz"), (b"gJ", "foo  barbaz")):
        name = key.decode()
        initial = "foo\n  bar\nbaz"
        out = edit_file(initial, b"3" + key + b"u")
        check(f"counted-{name}-undo", out == initial, repr(out))
        out = edit_file(initial, b"3" + key + b"u\x12")
        check(f"counted-{name}-redo", out == edited, repr(out))

        initial = "abc\nlast"
        out = edit_file(initial, b"xG" + key + b"u")
        check(f"last-line-{name}-keeps-undo", out == initial, repr(out))
        out = edit_file(initial, b"xuG" + key + b"\x12")
        check(f"last-line-{name}-keeps-redo", out == "bc\nlast", repr(out))

    for keys, initial, expected in (
        (b"3Jx", "one\n two\nthree\n", "one twothree\n"),
        (b"3gJx", "one\n two\nthree\n", "one twohree\n"),
        (b"Jx", "hellé\n \t\nnext\n", "hell\nnext\n"),
        (b"Jx", "\n\nnext\n", "\nnext\n"),
        (b"Jx", "é\n\t)\ntail", "é\ntail"),
        (b"Jx", "one\n  tail", "onetail"),
        (b":j 3\r", "a\n b\nc\nd\n", "a b c\nd\n"),
        (b":2,3join! 2\r", "a\nb\nc\n d\ne\n", "a\nb\nc d\ne\n"),
        (b":2join 1\r", "a\nb\nc\n", "a\nb\nc\n"),
        (b":2join\r", "a\nb\nc\n", "a\nb c\n"),
        (b":2,2join\r", "a\nb\nc\n", "a\nb\nc\n"),
        (b"2G:0join\r", "a\nb\nc\n", "a b\nc\n"),
        (b"2G:0,0join\r", "a\nb\nc\n", "a\nb\nc\n"),
        (b"2G:join 1\r", "a\nb\nc\n", "a\nb c\n"),
        (b":join 2extra\r", "a\nb\nc\n", "a\nb\nc\n"),
    ):
        actual = edit_file(initial, keys)
        check(f"join-cursor-at-last-seam-{keys!r}-{initial!r}", actual == expected, repr(actual))


def test_middle_edit_indexes():
    # Fill one page of newline offsets, then grow it by inserting in the
    # middle. Selecting the old penultimate line after redo needs the new index.
    initial = "top\n" + "x\n" * 510 + "tail\nend"
    keys = b":2\r0i" + "界".encode() + b"\rQ\x1bu\x12:513\r0rT"
    out = edit_file(initial, keys)
    expected = "top\n界\nQx\n" + "x\n" * 509 + "Tail\nend"
    check("middle-insert-index-growth-after-redo", out == expected, repr(out))

    # Removing several indexed newlines leaves both a prefix and a suffix.
    initial = "head\né😀 one\nremoveA\nremoveB\ntail\nend"
    out = edit_file(initial, b":3\r2ddu\x12:3\r0rT")
    check("middle-delete-index-after-redo", out == "head\né😀 one\nTail\nend", repr(out))


def test_text_objects():
    # Nested brackets di( and da{
    out = edit_file("f(a(b)c)x\n", b"f(ldi(")
    check("nested-di-paren", out == "f()x\n", repr(out))

    out = edit_file("x{a{b}c}y\n", b"f{lda{")
    check("nested-da-brace", out == "xy\n", repr(out))

    # ib / iB aliases
    out = edit_file("(hello)\n", b"ldib")
    check("textobj-ib", out == "()\n", repr(out))

    out = edit_file("{hello}\n", b"ldiB")
    check("textobj-iB", out == "{}\n", repr(out))

    # iW / aW
    out = edit_file("one foo-bar two\n", b"wdiW")
    check("textobj-iW", out == "one  two\n", repr(out))

    out = edit_file("one foo-bar two\n", b"wdaW")
    check("textobj-aW", out == "one two\n", repr(out))

    # is / as (sentence)
    out = edit_file("First sentence. Second one.\n", b"dis")
    check("textobj-is", out == " Second one.\n", repr(out))

    # it / at (HTML/XML tag)
    out = edit_file("<b>hello</b>\n", b"fhdit")
    check("textobj-it", out == "<b></b>\n", repr(out))

    out = edit_file("x<b>hello</b>y\n", b"fhdat")
    check("textobj-at", out == "xy\n", repr(out))

    deep_count = 190  # Cross both the inline and the first mapped stack capacities.
    deep_tags = "<x>" * deep_count
    deep_ends = "</x>" * deep_count
    cases = (
        ("word-punctuation-not-previous-keyword", "é--😀\n", b"f-diw", "é😀\n"),
        ("inner-word-whitespace", "é  \t😀\n", b"f diw", "é😀\n"),
        ("outer-word-from-whitespace", "é  😀! tail\n", b"f daw", "é! tail\n"),
        ("outer-word-keeps-neighboring-punctuation", "é +😀\n", b"f+daw", "é😀\n"),
        ("counted-inner-word-counts-intervening-space", "é \t😀 tail\n", b"2diw", "😀 tail\n"),
        ("counted-inner-word-multiplies-operator-count", "é \t😀 tail\n", b"2d2iw", "tail\n"),
        ("counted-inner-word-counts-punctuation-run", "é--😀 tail\n", b"d2iw", "😀 tail\n"),
        ("counted-around-WORD-counts-nonspace-runs", "é-one 😀-two tail\n", b"d2aW", "tail\n"),
        ("counted-around-word-from-space", "é  😀  å tail\n", b"f d2aw", "é tail\n"),
        ("counted-word-can-cross-rows", "é\n  😀 tail\n", b"d3iw", " tail\n"),
        ("counted-inner-word-keeps-indentation-after-empty-row", "é\n\n  😀 tail\n", b"d2iw", "  😀 tail\n"),
        ("counted-around-word-stops-at-next-empty-row", "é\n\n\n  😀 tail\n", b"d2aw", "  😀 tail\n"),
        ("missing-counted-word-leaves-buffer-unchanged", "é 😀\n", b"d4iw", "é 😀\n"),
        ("around-word-does-not-remove-indentation", " \té\n", b"^daw", " \t\n"),
        ("inner-paragraph-from-blank-row", "top\n\n \t\nlast\n", b"jdip", "top\nlast\n"),
        ("around-paragraph-from-blank-row", "top\n\n \t\nlast\n", b"jdap", "top\n"),
        ("around-final-paragraph-takes-leading-blanks", "top\n\n \t\nlast", b"Gdap", "top"),
        ("innermost-parens-on-closer", "x(a(é😀)b)y\n", b"f)di(", "x(a()b)y\n"),
        ("parens-can-start-ahead-on-row", "x [é😀] y\n", b"di]", "x [] y\n"),
        ("inner-multiline-parens-keep-delimiter-break", "x(\n  é😀\n)y\n", b"f(di(", "x(\n)y\n"),
        ("pair-ignores-escaped-closer", "x(é\\) 😀)y\n", "f😀di(".encode(), "x()y\n"),
        ("pair-ignores-escaped-opener", "x(é\\( 😀)y\n", "f😀di(".encode(), "x()y\n"),
        ("pair-even-backslash-run-does-not-escape", "x \\\\(é😀)y\n", b"di(", "x \\\\()y\n"),
        ("pair-lookahead-skips-escaped-opener", "x \\(odd\\) (é)y\n", b"di(", "x \\(odd\\) ()y\n"),
        ("change-empty-pair-enters-insert", "()y\n", b"ci(X\x1b", "(X)y\n"),
        ("closing-quote-selects-own-pair", '"é" + "😀"\n', b'f"di"', '"" + "😀"\n'),
        ("escaped-quote-is-not-a-delimiter", '"é\\"😀" tail\n', 'f😀di"'.encode(), '"" tail\n'),
        ("quotes-do-not-cross-rows", '"é\n😀" next\n', b'di"', '"é\n😀" next\n'),
        ("around-quote-prefers-trailing-space", 'pre "é" \tpost\n', b'f"da"', "pre post\n"),
        ("counted-inner-quote-includes-delimiters-not-space", 'pre "é😀" \tpost\n', b'f"2di"', "pre  \tpost\n"),
        ("sentence-punctuation-needs-boundary", "é.org?! Then.\n", b"dis", " Then.\n"),
        ("sentence-includes-closing-quote-and-bracket", '("é!") Then.\n', b"dis", " Then.\n"),
        ("sentence-stops-before-next-paragraph", "é words\n \t\n😀 next.\n", b"dis", "\n \t\n😀 next.\n"),
        ("final-sentence-keeps-file-newline", "é. 😀!\n", b"$das", "é.\n"),
        ("nested-same-name-tag", "<a>α<a>β</a>γ</a>\n", "fαdit".encode(), "<a></a>\n"),
        ("counted-tag-selects-enclosing-ancestor", "x<a><b>é</b><c/>😀</a>y\n", "féd2it".encode(), "x<a></a>y\n"),
        ("counted-around-tag-multiplies-counts", "x<a><b><c><d>é</d></c></b></a>y\n", "fé2d2at".encode(), "xy\n"),
        ("missing-tag-ancestor-does-not-select-a-sibling", "x<a>é</a><b>😀</b>y\n", "fé2dat".encode(), "x<a>é</a><b>😀</b>y\n"),
        ("tag-matches-ascii-case-with-unicode-name", "x<Ä-EM>é</Ä-em>y\n", "fédit".encode(), "x<Ä-EM></Ä-em>y\n"),
        ("tag-after-closed-child", "<a><b>α</b>β</a>\n", "fβdit".encode(), "<a></a>\n"),
        ("tag-from-closing-delimiter", "x<a><b>α</b></a>y\n", b"f/ldat", "x<a></a>y\n"),
        ("tag-skips-attributes-comments-and-self-closing", '<a key="> <x>">é<!-- </a> --><b/>😀</a>\n', "fédit".encode(), '<a key="> <x>"></a>\n'),
        ("tag-skips-cdata", "<a>é<![CDATA[</a><b>]]>😀</a>\n", "fédit".encode(), "<a></a>\n"),
        ("tag-section-end-skips-false-candidates", "<a>é<!-- " + ("-x" * 100) + " </a> --><?probe ?x </a> ?><![CDATA[]x]]x</a>]]></a>\n", "fédit".encode(), "<a></a>\n"),
        ("tag-section-truncated-at-eof", "<a>é<!-- unfinished-</a>-", "fédit".encode(), "<a>é<!-- unfinished-</a>-"),
        ("tag-mismatch-does-not-edit", "<a>é</b>\n", "fédat".encode(), "<a>é</b>\n"),
        ("tag-stack-grows-with-nesting", f"{deep_tags}é{deep_ends}\n", "fédit".encode(), f"{deep_tags}{deep_ends}\n"),
        ("change-empty-tag-enters-insert", "<a></a>\n", b"citX\x1b", "<a>X</a>\n"),
    )
    for name, initial, keys, expected in cases:
        out = edit_file(initial, keys)
        check(name, out == expected, repr(out))


def test_counted_pair_objects():
    original = "pre(a(b(c(d)e)f)g)post\n"
    cases = (
        ("nested-count-multiplies-operator-and-motion", b"fd2d2i(", "pre()post\n"),
        ("nested-around-count-removes-the-delimiters", b"fdd2a(", "pre(a(bf)g)post\n"),
        ("count-from-inner-closing-delimiter", b"f)2di(", "pre(a(b()f)g)post\n"),
        ("count-from-inner-opening-delimiter", b"4f(2di(", "pre(a(b()f)g)post\n"),
        ("missing-outer-level-is-not-a-partial-match", b"fd99di(", original),
    )
    for name, keys, expected in cases:
        actual = edit_file(original, keys)
        check(name, actual == expected, repr(actual))


def test_visual_nested_objects():
    pairs = "x(a(b(é😀z)f)g)y\n"
    tags = "x<a>a<b>b<c>é😀z</c>f</b>g</a>y\n"
    cases = (
        ("repeat-inner-pair-expands-to-parent", pairs, "févi(i(d", "x(a()g)y\n"),
        ("repeat-inner-pair-from-reversed-selection", pairs, "févi(oi(d", "x(a()g)y\n"),
        ("counted-repeat-pair-does-not-skip-parent", pairs, "févi(2i(d", "x(a()g)y\n"),
        ("repeat-pair-at-outermost-preserves-selection", pairs, "fév3i(i(d", "x()y\n"),
        ("repeat-inner-tag-includes-delimiters", tags, "févititd", "x<a>a<b>bf</b>g</a>y\n"),
        ("repeat-inner-tag-from-reversed-selection", tags, "févitoitd", "x<a>a<b>bf</b>g</a>y\n"),
        ("repeat-around-tag-expands-to-parent", tags, "févatatd", "x<a>ag</a>y\n"),
        ("repeat-around-tag-at-outermost-preserves-selection", tags, "fév3atatd", "xy\n"),
        ("repeat-empty-tag-includes-delimiters", "x<a><b></b></a>y\n", "fbvititd", "x<a></a>y\n"),
    )
    for name, initial, keys, expected in cases:
        actual = edit_file(initial, keys.encode())
        check(name, actual == expected, repr(actual))


def test_object_ranges():
    paragraphs = "α\n \t\nβ\n\nγ\n"
    sentences = "é. 😀! Å? Last.\n"
    cases = (
        ("around-word-starts-on-empty-row", "é\n\n😀 tail\n", b"jdaw", "é\n tail\n"),
        ("counted-inner-word-starts-on-empty-row", "é\n\n😀 tail\n", b"jd2iw", "é\n tail\n"),
        ("around-word-from-empty-row-stops-at-next-empty-row", "é\n\n\n  😀 tail\n", b"2Gdaw", "é\n  😀 tail\n"),
        ("counted-inner-word-from-empty-row-keeps-next-indentation", "é\n\n\n  😀 tail\n", b"2Gd2iw", "é\n  😀 tail\n"),
        ("counted-inner-paragraph-counts-blank-run", paragraphs, b"d2ip", "β\n\nγ\n"),
        ("counted-around-paragraph-counts-content-runs", paragraphs, b"d2ap", "γ\n"),
        ("counted-around-paragraph-from-blanks", paragraphs, b"jd2ap", "α\n"),
        ("counted-inner-sentence-counts-separators", sentences, b"2d2is", "Å? Last.\n"),
        ("counted-around-sentence-crosses-blank-row", "é.\n\n😀! γ?\n", b"d2as", "γ?\n"),
        ("inner-sentence-on-blank-rows-keeps-neighboring-content", "é fragment\n \t\n\n  😀 next.\n",
         b"jdis", "é fragment\n  😀 next.\n"),
        ("around-final-sentence-keeps-previous-sentence-row", "é.\n  😀!\n", b"2G^das", "é.\n\n"),
        ("inner-sentence-leading-space-keeps-previous-row", "é.\n  😀!\n", b"2G0dis", "é.\n😀!\n"),
        ("inner-sentence-finds-paragraph-start-across-rows", "é.\n\nα fragment\n  β fragment\n  γ! Next.\n",
         b"5G^dis", "é.\n\n Next.\n"),
        ("tag-skips-processing-instruction-with-delimiters",
         "x<a>é<?some > </a><b> ?>😀</a>y\n", "fédit".encode(), "x<a></a>y\n"),
        ("visual-counted-paragraph-is-linewise", paragraphs, b"v2ipd", "β\n\nγ\n"),
        ("visual-counted-pair-keeps-utf8-boundaries", "x(é(😀)ß)y\n", "f😀v2i(d".encode(), "x()y\n"),
        ("visual-inner-multiline-pair-keeps-delimiter-break", "x(\n  é😀\n)y\n", b"f(vi(d", "x(\n)y\n"),
        ("visual-empty-pair-delete-preserves-delimiters", "a()é\n", b"f(vi(d", "a()é\n"),
        ("visual-empty-pair-yank-keeps-register", "é ()!\n", b"yiwf(vi(yp", "é ()é!\n"),
        ("visual-empty-tag-change-inserts-inside", "x<a></a>é\n", "f<vitc😀\x1b".encode(), "x<a>😀</a>é\n"),
        ("visual-empty-pair-put-inserts-inside", "é ()!\n", b"yiwf(vi(P", "é (é)!\n"),
        ("visual-motion-replaces-empty-selection", "x()y\n", b"f(vi(hld", "x(y\n"),
        ("inner-line-keeps-indentation-and-terminator", "head\n \té😀 \t\nlast\n", b"jdil", "head\n \t \t\nlast\n"),
        ("inner-line-leaves-blank-line-alone", "head\n \t\nlast\n", b"jdil", "head\n \t\nlast\n"),
        ("inner-line-is-charwise-in-visual-mode", "head\n \té😀 \t", "GVilc界\x1b".encode(), "head\n \t界 \t"),
        ("all-lines-is-linewise-in-visual-mode", "head\n\nlast", b"jvalyggP", "head\n\nlast\nhead\n\nlast"),
        ("all-lines-deletes-unterminated-eof", "head\n\nlast", b"jdal", ""),
        ("all-lines-undo-restores-unterminated-eof", "head\n\nlast", b"jdalu", "head\n\nlast"),
    )
    for name, initial, keys, expected in cases:
        actual = edit_file(initial, keys)
        check(name, actual == expected, repr(actual))


def test_ex_commands_and_macros():
    # :{N}, :$, :1,2d, :1,2j, :g/pat/d, :v/pat/d, :sort, :r, :norm
    out = edit_file("a\nb\nc\nd\n", b":2,3d\r")
    check("ex-range-delete", out == "a\nd\n", repr(out))

    out = edit_file("a\nb\nc\n", b":1,2j\r")
    check("ex-range-join", out == "a b\nc\n", repr(out))

    out = edit_file("keep1\ndrop1\nkeep2\ndrop2\n", b":g/drop/d\r")
    check("ex-global-delete", out == "keep1\nkeep2\n", repr(out))

    out = edit_file("keep1\ndrop1\nkeep2\ndrop2\n", b":v/keep/d\r")
    check("ex-vglobal-delete", out == "keep1\nkeep2\n", repr(out))

    out = edit_file("cherry\napple\nbanana\n", b":sort\r")
    check("ex-sort", out == "apple\nbanana\ncherry\n", repr(out))

    out = edit_file("one two\nthree four\n", b":norm dw\r")
    check("ex-norm", out == "two\nthree four\n", repr(out))

    # :r <file> inserts file below current line
    with tempfile.TemporaryDirectory() as tmp:
        src = Path(tmp) / "inc.txt"
        src.write_text("inserted\n")
        dst = Path(tmp) / "dst.txt"
        dst.write_text("top\nbottom\n")
        s = rt.Session(str(dst))
        try:
            s.drain(0.2)
            s.send(f":r {src}\r:wq\r".encode())
            s.drain(0.25)
            s.close()
        finally:
            pass
        check("ex-read-file", dst.read_text() == "top\ninserted\nbottom\n", repr(dst.read_text()))

    # Macros: q{a-z} record, q stop, q{A-Z} append, {count}@a, @@, Q replay (NOT record)
    out = edit_file("a\nb\nc\nd\n", b"qaI-\x1bjq2@a@@")
    check("macro-q-count-at-at", out == "-a\n-b\n-c\n-d\n", repr(out))

    out = edit_file("x\ny\n", b"qaA1\x1bqqAA2\x1bjq@a")
    check("macro-uppercase-append", out == "x12\ny12\n", repr(out))

    out = edit_file("a\nb\nc\n", b"qaA!\x1bjqQQ")
    check("macro-Q-replays-not-records", out == "a!\nb!\nc!\n", repr(out))


def test_global_delete_runs():
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "global.txt"
        original = b"drop guard\n  drop one\n  drop two\nkeep\n  drop final\nsuffix\n"
        expected = b"drop guard\nkeep\nsuffix\n"
        path.write_bytes(original)
        session = rt.Session(str(path), rows=10, cols=70)
        try:
            session.send(b":2,5g/drop/delete\r:w\r")
            data = path.read_bytes()
            check("ex-global-batches-only-selected-range", data == expected, repr(data))
            check("ex-global-cursor-follows-last-match", session.cursor() == (3, 1))
            session.send(b"u:w\r")
            data = path.read_bytes()
            check("ex-global-runs-undo-together", data == original, repr(data))
            session.send(b"\x12p:w\r")
            data = path.read_bytes()
            check("ex-global-last-match-in-register", data == expected + b"  drop final\n", repr(data))
        finally:
            rt.finish_quit(session)

    out = edit_file("keep\n\n\ndrop", b":v/^keep$/d\r")
    check("ex-vglobal-blank-rows-before-unterminated-tail", out == "keep", repr(out))


def test_sort_ordered_range():
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "sort.txt"
        original = b"top\n  apple\n  apple-a\n  apricot\noutside"
        path.write_bytes(original)
        session = rt.Session(str(path), rows=10, cols=70)
        try:
            session.send(b"Gx:2,4sort\r")
            check("ex-sort-ordered-cursor-at-first-nonblank", session.cursor() == (2, 3))
            session.send(b"u:w\r")
            data = path.read_bytes()
            check("ex-sort-ordered-keeps-undo", data == original, repr(data))

            session.send(b":2,4sort!\r:w\r")
            data = path.read_bytes()
            check("ex-sort-reverse-prefix-order",
                  data == b"top\n  apricot\n  apple-a\n  apple\noutside", repr(data))
            session.send(b"G:2,4sort!\r")
            check("ex-sort-ordered-reverse-cursor", session.cursor() == (2, 3))
            session.send(b"u:w\r")
            data = path.read_bytes()
            check("ex-sort-ordered-reverse-keeps-undo", data == original, repr(data))
        finally:
            rt.finish_quit(session)


def test_history_wrap_and_drafts():
    prev, next_entry = b"\x10", b"\x0e"

    lines = [f"line {i}\n" for i in range(1, 67)]
    commands = b"".join(f":{i}\r".encode() for i in range(1, 67))
    out = edit_file(
        "".join(lines),
        commands + b"gg:" + prev + b"\rrN:" + prev * 65 + b"\rrO:2" + prev + next_entry * 2 + b"\rrD",
    )
    lines[65], lines[2], lines[1] = "Nine 66\n", "Oine 3\n", "Dine 2\n"
    check("command-history-wrap-boundaries-and-draft", out == "".join(lines), repr(out))

    lines = [f"token{i:02d}\n" for i in range(66)]
    searches = b"".join(f"/token{i:02d}\r".encode() for i in range(66))
    out = edit_file("".join(lines), searches + b"gg?" + prev + b"\rrN/" + prev * 65 + b"\rrO")
    lines[65], lines[2] = "Noken65\n", "Ooken02\n"
    check("search-history-wrap-and-shared-direction", out == "".join(lines), repr(out))

    # A recalled pattern keeps its suffix beyond the old 1023-byte limit.
    prefix = b"a" * 1023
    stem = prefix.decode()
    text = f"top\n{stem}z\n{stem}Q\nanchor\n"
    out = edit_file(text, b"/" + prefix + b"Q\r/anchor\rgg/" + prev * 2 + b"\rrZ")
    want = f"top\n{stem}z\nZ{stem[1:]}Q\nanchor\n"
    check("search-history-recalls-full-pattern", out == want)

    # The unsent draft survives a history walk with a much shorter entry.
    text = f"anchor\n{stem}x\n{stem}z\n"
    out = edit_file(text, b"/anchor\rgg/" + prefix + b"z" + prev + next_entry * 2 + b"\rrZ")
    check("search-history-restores-full-draft", out == f"anchor\n{stem}x\nZ{stem[1:]}z\n")


def main():
    rt.EDITOR = os.environ.get("VIMLITE_EDITOR", "./vimlite")
    test_motions_and_find_repeat()
    test_find_failures_stop_only_scripted_keys()
    test_sentence_motion_boundaries()
    test_editing_and_operators()
    test_normal_replace_runs()
    test_undo_redo_reset_vertical_goal()
    test_decimal_edits()
    test_toggle_case_preserves_eol_scalar()
    test_motion_operator_boundaries()
    test_word_and_column_boundaries()
    test_counted_char_delete_undo()
    test_join_undo()
    test_middle_edit_indexes()
    test_text_objects()
    test_counted_pair_objects()
    test_visual_nested_objects()
    test_object_ranges()
    test_ex_commands_and_macros()
    test_global_delete_runs()
    test_sort_ordered_range()
    test_history_wrap_and_drafts()
    print(f"{checks_run - len(failures)}/{checks_run} Vim keys/commands tests passed")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
