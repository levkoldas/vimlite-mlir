#!/usr/bin/env python3
"""Regression tests for yank, delete, and put registers."""

import os
import resource
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run_tests as rt

failures = []


def check(name, cond):
    if not cond:
        failures.append(name)
        print("FAIL", name)


def run(keys, initial):
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "registers.txt")
        rt.write_file(path, initial)
        session = rt.Session(path, rows=10, cols=72)
        try:
            session.send(keys + b":w\r")
            with open(path, "rb") as handle:
                return handle.read()
        finally:
            rt.finish_quit(session)


def edit_with_no_mapping_headroom(session, keys):
    limits = resource.prlimit(session.pid, resource.RLIMIT_AS)
    with open(f"/proc/{session.pid}/statm", encoding="ascii") as statm:
        ceiling = int(statm.read().split()[0]) * os.sysconf("SC_PAGE_SIZE")
    resource.prlimit(session.pid, resource.RLIMIT_AS, (ceiling, limits[1]))
    try:
        session.output.clear()
        session.send(keys)
        return b"Not enough memory" in session.output
    finally:
        resource.prlimit(session.pid, resource.RLIMIT_AS, limits)


def failed_put_preserves_undo(put, recover):
    prefix = b"a" * 3000 + b"\n"
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "registers.txt")
        rt.write_file(path, prefix + b"bc\n")
        session = rt.Session(path, rows=10, cols=72)
        try:
            # Warm the payload and capture mappings. The put under the limit
            # can stage all its bytes, but cannot grow the live document.
            session.send(b'"ayyjyyVpu0dl')
            refused = edit_with_no_mapping_headroom(session, put)
            session.send(recover + b"u0P:w\r")
            with open(path, "rb") as handle:
                return refused and handle.read() == prefix + b"bbc\n"
        finally:
            rt.finish_quit(session)


def failed_visual_repeat_preserves_undo_and_register():
    original = b"abc\nxyz\n"
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "registers.txt")
        rt.write_file(path, original)
        session = rt.Session(path, rows=10, cols=72)
        try:
            # Normal bracketed paste grows the live text without changing
            # the Visual repeat or growing the previous revision's mapping.
            session.send(b'vj0"Ad\x1b[200~' + b"q" * 5000 + b"\x1b[201~0")
            refused = edit_with_no_mapping_headroom(session, b".")
            session.send(b'u0"aP:w\r')
            with open(path, "rb") as handle:
                return refused and handle.read() == original
        finally:
            rt.finish_quit(session)


def failed_block_delete_preserves_undo_and_register():
    original = b"abc\nxyz\n"
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "registers.txt")
        rt.write_file(path, original)
        session = rt.Session(path, rows=10, cols=72)
        try:
            # Warm block capture and splice staging, then grow only the live
            # text. A delete on the first row needs room only for its undo.
            session.send(b'\x16"by\x16"by"aylv2Puj0\x1b[200~' + b"q" * 5000 + b"\x1b[201~gg0")
            refused = edit_with_no_mapping_headroom(session, b'\x16"Ad')
            session.send(b'ugg0"aP:w\r')
            with open(path, "rb") as handle:
                return refused and handle.read() == b"aabc\nxyz\n"
        finally:
            rt.finish_quit(session)


def block_black_hole_delete_without_capture_mapping():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "registers.txt")
        rt.write_file(path, b"abc\nxyz\n")
        session = rt.Session(path, rows=10, cols=72)
        try:
            # Warm the splice and undo mappings but never capture a block.
            session.send(b"ylv2Pu0")
            refused = edit_with_no_mapping_headroom(session, b'\x16j"_d')
            session.send(b"0P:w\r")
            with open(path, "rb") as handle:
                return not refused and handle.read() == b"abc\nyz\n"
        finally:
            rt.finish_quit(session)


def status_yanked():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "registers.txt")
        rt.write_file(path, b"one\n")
        session = rt.Session(path)
        try:
            session.send(b"yy")
            return b"yanked" in session.output
        finally:
            rt.finish_quit(session)


REPLACEMENTS = (
    ("anonymous-yank", b"one\ntwo\nthree\n", b"yyj0p", b"one\ntwo\none\nthree\n"),
    ("named-yank", b"one\ntwo\nthree\n", b'"ayyj0"ap', b"one\ntwo\none\nthree\n"),
    ("delete-register", b"one\ntwo\nthree\n", b"ddGp", b"two\nthree\none\n"),
    ("empty-named-register", b"one\ntwo\nthree\n", b'"bp', b"one\ntwo\nthree\n"),
    ("black-hole-delete-preserves-unnamed", b"one\ntwo\nthree\n", b'yyj"_ddP', b"one\none\nthree\n"),
    ("black-hole-put-is-empty", b"one\ntwo\nthree\n", b'yy"_p', b"one\ntwo\nthree\n"),
    ("visual-named-yank", b"one\ntwo\nthree\n", b'v"ayj0"ap', b"one\ntowo\nthree\n"),
    ("unsupported-numbered-put-does-not-use-unnamed", b"one\ntwo\n", b'yyj"2P', b"one\ntwo\n"),
    ("zero-register-is-empty-before-the-first-yank", b"one\ntwo\n", b'dd"0P', b"two\n"),
    ("zero-register-survives-delete", b"one\ntwo\n", b'yyjdd"0P', b"one\none\n"),
    ("zero-register-survives-named-yank", b"one\ntwo\nthree\n", b'yyj"ayyj"0P', b"one\ntwo\none\nthree\n"),
    ("zero-register-follows-explicit-unnamed-yank", b"one\ntwo\nthree\n", b'yyj""yyj"0P', b"one\ntwo\ntwo\nthree\n"),
    ("zero-register-can-be-written-explicitly", b"one\ntwo\nthree\n", b'yyj"0dd"0P', b"one\ntwo\nthree\n"),
    ("zero-register-keeps-blockwise-shape", b"ab\ncd\n00\n00\n",
     b'\x16jyjx3G0"0P', b"ab\nd\na00\nc00\n"),
    ("unsupported-numbered-delete-preserves-unnamed", b"one\ntwo\n", b'yyj"1ddP', b"one\none\ntwo\n"),
    ("unsupported-numbered-block-delete-preserves-unnamed", b"abc\nxyz\n", b'yl\x16j"9dgg0P',
     b"aabc\nxyz\n"),
    ("unsupported-register-aborts-replayed-line-yank", b"abc\ndef\n",
     b'qa"2yyxqu@a', b"abc\ndef\n"),
    ("unsupported-register-aborts-replayed-Y", b"abc\ndef\n",
     b'qa"2Yxqu@a', b"abc\ndef\n"),
    ("unsupported-register-aborts-replayed-character-yank", b"abc\ndef\n",
     b'qa"2ylxqu@a', b"abc\ndef\n"),
    ("unsupported-register-rejects-empty-visual-change", b"()\n", b'vi("2cZ\x1b', b"()\n"),
    ("unsupported-register-rejects-empty-object-change", b"()\n", b'"2ci(Z\x1b', b"()\n"),
    ("unsupported-register-rejects-empty-dollar-change", b"a\n\nb\n", b'j"2c$Z\x1b', b"a\n\nb\n"),
    ("unsupported-register-rejects-empty-word-change", b"a\n\nb\n", b'j"2cwZ\x1b', b"a\n\nb\n"),
    ("empty-visual-change-keeps-named-register", b"a\n()\n",
     b'"ayljvi("acZ\x1b0"aP', b"a\na(Z)\n"),
    ("visual-P-keeps-the-source", b"one\nother\n", b"vlyj0vlP0P", b"one\nononher\n"),
    ("visual-p-captures-displaced-bytes", b"one\nother\n", b"vlyj0vlp0P", b"one\notonher\n"),
    ("visual-p-with-nothing-displaced-keeps-register", "é ()!\n".encode(), b"yiwf(vi(p0P",
     "éé (é)!\n".encode()),
    ("visual-p-keeps-named-source", b"one\ntwo\n", b'v"ayj0vl"ap0"aP', b"one\nooo\n"),
    ("visual-linewise-replacement-undo", b"one\ntwo\nthree\n", b"yyjVPu", b"one\ntwo\nthree\n"),
    ("visual-put-undo-keeps-displaced-register", b"one\nother\n", b"vlyj0vlpu0P", b"one\notother\n"),
    ("empty-visual-put-keeps-prior-undo", b"\n", b"yyddVPu", b"\n"),
    ("visual-linewise-put-skips-eof-sentinel", b"one\n", b"yyiX\x1bjVPu", b"one\n"),
    ("empty-visual-register-does-not-leak-count", b"one\ntwo\nthree\n",
     b'yyjV2"bpP', b"one\none\nthree\n"),
    ("characterwise-yank-lands-at-start", b"abcd\n", b"vlyp", b"aabbcd\n"),
    ("reversed-characterwise-yank-lands-at-start", b"abcd\n", b"llvhhyp", b"aabcbcd\n"),
    ("linewise-yank-lands-on-first-row", b"one\ntwo\nthree\n", b"Vjyp", b"one\none\ntwo\ntwo\nthree\n"),
    ("reversed-block-yank-lands-at-top-left", b"abcd\nABCD\n", b"j0l\x16klyP", b"abcbcd\nABCBCD\n"),
    ("block-yank-excludes-eof-sentinel", b"abc\ndef\n", b"\x16Gygg0P", b"aabc\nddef\n"),
    ("block-yank-only-eof-sentinel-keeps-register", b"abc\ndef\n", b"ylG\x16ygg0P",
     b"aabc\ndef\n"),
    ("multiline-character-put-lands-at-start", b"abc\ndef\nend\n", b"vjy3G0px",
     b"abc\ndef\nebc\ndnd\n"),
    ("character-put-leading-lf-lands-before-line-end", b"\nlast\n", b"vy2G$px", b"\nlas\n\n"),
    ("utf8-put-lands-on-rejoined-scalar", b"\x82\n\xe2\xacX\n", b"yljpx", b"\x82\nX\n"),
    ("visual-counted-utf8-put-lands-at-end", "é界\nabcd\n".encode(), b"vlyj0v2Px",
     "é界\né界ébcd\n".encode()),
    ("visual-linewise-put-lands-on-first-nonblank", b"  one\ntwo\n", b"yyjVPx",
     b"  one\n  ne\n"),
    ("linewise-put-lands-on-last-blank", b"  \ntext\n", b"yyjPx", b"  \n \ntext\n"),
    ("visual-linewise-put-materializes-blank-at-eof", b"one\n\nlast", b"jyyGVP", b"one\n\n\n"),
    ("empty-block-register-replaces-last-line", b"\nlast", b"\x16yGVP", b"\n\n"),
    ("visual-empty-block-put-lands-before-line-end", b"\nlast\n", b"\x16y2G$vPx", b"\nla\n"),
    ("block-put-keeps-new-empty-final-row", b"ab\n\nxy", b"\x16jyGP", b"ab\n\naxy\n\n"),
    ("block-put-materializes-former-eof-sentinel", b"ab\n\nxy\n", b"\x16jy3GP", b"ab\n\naxy\n\n"),
    ("visual-linewise-put-reuses-existing-terminator", b"one\n\nx\ntail\n", b"jyyjvP", b"one\n\n\ntail\n"),
    ("linewise-put-materializes-blank-at-eof", b"one\n\nlast", b"jyyGpu\x12", b"one\n\nlast\n\n"),
    ("multiline-register-keeps-empty-last-record", b"one\n\nlast", b"2yyGp", b"one\n\nlast\none\n\n"),
    ("characterwise-put-keeps-empty-final-row", b"source\n\nx", b"jvyGpu\x12", b"source\n\nx\n\n"),
    ("linewise-put-below-sole-empty-row", b"one", b'yy"_ddpu\x12', b"\none"),
    ("linewise-put-above-sole-empty-row", b"one", b'yy"_ddPu\x12', b"one\n\n"),
    ("blank-register-put-keeps-sole-empty-row", b"\n", b'yy"_ddp', b"\n\n"),
    ("append-blockwise-into-unset-register", b"ab\ncd\n00\n00\n",
     b'\x16j"Ay3G0"aP', b"ab\ncd\na00\nc00\n"),
    ("linewise-register-splits-character-selection", b"one\ntwo\n", b"yyjlvP", b"one\nt\none\no\n"),
    ("visual-put-preserves-unterminated-eof", b"one\ntwo", b"yyjVP", b"one\none"),
    ("visual-counted-char-to-line", b"one\ntwo\nthree\n", b"vlyjV2P", b"one\nonon\nthree\n"),
    ("visual-block-p-replaces-and-captures", b"xy\nabcd\nABCD\ntail\n", b"vlyj0l\x16jlp4G0P",
     b"xy\naxyd\nAxyD\nbctail\nBC"),
    ("visual-block-put-excludes-eof-sentinel", b"a\nbc\n", b"\x16y2G0\x16Gp", b"a\nac\n"),
    ("visual-block-put-skips-eof-sentinel", b"abc\n", b"ylG\x16P", b"abc\n"),
    ("visual-block-p-with-nothing-displaced-keeps-register", b"xy\n\ntail\n",
     b"ylj\x16p0P", b"xy\nxx\ntail\n"),
    ("visual-block-p-preserves-empty-leading-capture-row", b"xy\n\nAB\n00\n00\n",
     b"ylj\x16jp4G0P", b"xy\nx\nxB\n00\nA00\n"),
    ("block-register-expands-rectangle", b"abcd\nABCD\nwxyz\n", b"l\x16jly3G0l\x16P", b"abcd\nABCD\nwbcyz\n BC"),
    ("short-block-register-clears-remaining-selected-rows", b"abcd\nABCD\nwxyz\nWXYZ\nmnop\n",
     b"l\x16jly3G0\x16jjP", b"abcd\nABCD\nbcxyz\nBCXYZ\nnop\n"),
    ("linewise-put-below-fold", b"before\nhead\nbody1\nbody2\nafter\n", b"j3zfggyyjp",
     b"before\nhead\nbody1\nbody2\nbefore\nafter\n"),
    ("visual-linewise-yank-includes-fold", b"before\nhead\nbody1\nbody2\nafter\n", b"j3zfVyGp",
     b"before\nhead\nbody1\nbody2\nafter\nhead\nbody1\nbody2\n"),
    ("visual-character-put-keeps-fold-header-fragments", b"a\nb\nheader\nbody\nout\n",
     b"vjy3G2zfzo3GvP3Gzcj0x", b"a\nb\na\nbeader\nbody\nut\n"),
    ("visual-character-put-keeps-fold-end-fragments", b"a\nb\nheader\nbody\nout\n",
     b"vjy3G2zfzo4GlvP3Gzcj0x", b"a\nb\nheader\nba\nbdy\nut\n"),
    ("counted-linewise-put-inserts-all-delimiters", b"one\ntwo\n", b"yyj5P",
     b"one\n" * 6 + b"two\n"),
    ("split-register-count-on-put", b"a\nz\n", b'"aylj02"a3p', b"a\nzaaaaaa\n"),
    ("split-register-count-on-visual-put", b"a\nz\n", b'"aylj0v2"a3P', b"a\naaaaaa\n"),
    ("split-register-count-on-delete", b"a\nb\nc\nd\ne\nf\ng\nh\n",
     b'2"a3dd"ap', b"g\na\nb\nc\nd\ne\nf\nh\n"),
    ("counted-x-stores-binary-and-utf8", b"\x00\xc3\xa9XYz\nend\n", b'2"a2xj0"aP',
     b"z\n\x00\xc3\xa9XYend\n"),
    ("X-stores-named-capture", b"abcd\n123\n", b'l"aXj0"aP', b"bcd\na123\n"),
    ("D-stores-named-capture", b"abcd\n123\n", b'l"aDj0"aP', b"a\nbcd123\n"),
    ("s-stores-named-capture", b"abcd\n123\n", b'"a2sZ\x1bj0"aP', b"Zcd\nab123\n"),
    ("C-stores-named-capture", b"abcd\n123\n", b'l"aCZ\x1bj0"aP', b"aZ\nbcd123\n"),
    ("S-stores-counted-linewise-capture", b"abc\ndef\n", b'"a2SZ\x1b"aP', b"abc\ndef\nZ\n"),
    ("dot-keeps-append-register", b"abc\nwxyz\ntail\n", b'"Axj0.3G0"aP', b"bc\nxyz\nawtail\n"),
    ("dot-visual-delete-lands-before-eol-and-keeps-append-register", b"abc\nwxyz\ntail\n",
     b'$v"Adj$h2.x3G0"aP', b"ab\nw\ncyztail\n"),
    ("dot-keeps-black-hole-register", b"abc\nwxyz\n", b'yl"_xj0.P', b"bc\naxyz\n"),
    ("insert-delete-leaves-register-alone", b"abc\nwxyz\n", b"ylj0i\x1b[3~\x1bP", b"abc\naxyz\n"),
    ("split-register-count-does-not-consume-leading-zero", b"a\nwxyz\n",
     b'"ayljl2"a0x', b"a\nxyz\n"),
    ("cancelled-register-name-clears-count", b"one\ntwo\n", b'yyj2"\x1bP', b"one\none\ntwo\n"),
    ("interrupt-while-awaiting-register-name", b"one\ntwo\n", b'yyj2"\x03P', b"one\none\ntwo\n"),
    ("interrupt-clears-explicit-unnamed-count", b"one\ntwo\n",
     b'yyj2""\x03P', b"one\none\ntwo\n"),
    ("cancelled-named-operator-does-not-affect-delete", b"one\ntwo\nthree\n",
     b'yyj"_d\x1bddPx', b"one\nwo\nthree\n"),
    ("escape-clears-register", b"one\ntwo\nthree\n", b'yyj"_\x1bddPx', b"one\nwo\nthree\n"),
    ("interrupt-clears-register-without-quitting", b"one\ntwo\nthree\n",
     b'yyj"_\x03ddPx', b"one\nwo\nthree\n"),
    ("completed-motion-clears-register", b"one\ntwo\nthree\n", b'yy"_1jddPx', b"one\nwo\nthree\n"),
    ("ex-delete-does-not-inherit-normal-register", b"one\ntwo\nthree\n",
     b'yy"_:g/two/d\rGP', b"one\ntwo\nthree\n"),
    ("two-block-captures-do-not-share-storage", b"ab\ncd\nef\ngh\n00\n00\n",
     b'\x16j"ay3G0\x16j"by5G0"aP', b"ab\ncd\nef\ngh\na00\nc00\n"),
    ("visual-motion-keeps-register", b"one\ntwo\n", b'v"alyj0"aP', b"one\nontwo\n"),
    ("append-characterwise-and-read-uppercase", b"abc\ndef\ntail\n",
     b'"aylj0"Aylj0"AP', b"abc\ndef\nadtail\n"),
    ("append-z-publishes-explicit-unnamed-without-changing-a", b"abc\ndef\ntail\nmore\n",
     b'"ayy"zylj0"Zyl3G0""P4G0"aP', b"abc\ndef\nadtail\nabc\nmore\n"),
    ("append-to-unset-and-then-empty-line", b"\ntwo\nthree\n",
     b'"Ayyj"AyyGP', b"\ntwo\n\ntwo\nthree\n"),
    ("append-linewise-to-characterwise", b"abc\ndef\ntail\n", b'"aylj"AyyGP',
     b"abc\ndef\na\ndef\ntail\n"),
    ("append-blockwise", b"ab\ncd\nef\ngh\n00\n00\n00\n00\n",
     b'\x16j"ay3G0\x16j"Ay5G0"aP', b"ab\ncd\nef\ngh\na00\nc00\ne00\ng00\n"),
    ("append-ragged-block-preserves-empty-rows-and-count", b"ab\n\ncd\nx\n\n00\n00\n00\n00\n00\n",
     b'\x16jj"ay4G0\x16j"Ay6G0"a2P', b"ab\n\ncd\nx\n\naa00\n00\ncc00\nxx00\n00\n"),
    ("append-linewise-to-blockwise", b"ab\ncd\nef\ntail\n",
     b'\x16j"ay3G"AyyGP', b"ab\ncd\nef\na\nc\nef\ntail\n"),
    ("append-characterwise-to-blockwise", b"ab\ncd\nef\n00\n00\n00\n",
     b'\x16j"ay3G"Ayl4G0"aP', b"ab\ncd\nef\na00\nc00\ne00\n"),
    ("append-blockwise-to-linewise", b"abc\ndef\nghi\ntail\n",
     b'"ayyj\x16j"AyGP', b"abc\ndef\nghi\nabc\nd\ng\ntail\n"),
    ("append-blockwise-to-characterwise", b"ab\ncd\nef\ntail\n",
     b'"aylj0\x16j"Ay4G0"aP', b"ab\ncd\nef\nac\netail\n"),
    ("append-grows-mapping-without-losing-previous-bytes",
     b"a" * 3000 + b"\n" + b"b" * 3000 + b"\ntail\n",
     b'"ayyj"AyyGP',
     b"a" * 3000 + b"\n" + b"b" * 3000 + b"\n" + b"a" * 3000 + b"\n" + b"b" * 3000 + b"\ntail\n"),
)


def main():
    rt.EDITOR = os.environ.get("VIMLITE_EDITOR", "./vimlite")
    scenarios = {name: (original, keys, expected) for name, original, keys, expected in REPLACEMENTS}
    checks = {
        "status-yanked": status_yanked,
        "failed-normal-put-preserves-undo-and-register": lambda: failed_put_preserves_undo(b'"ap', b""),
        "failed-visual-put-preserves-undo-and-register": lambda: failed_put_preserves_undo(b'v"ap', b"\x1b"),
        "failed-visual-repeat-preserves-undo-and-register": failed_visual_repeat_preserves_undo_and_register,
        "failed-block-delete-preserves-undo-and-register": failed_block_delete_preserves_undo_and_register,
        "block-black-hole-delete-without-capture-mapping": block_black_hole_delete_without_capture_mapping,
    }
    names = [*checks, *scenarios]
    selected = sys.argv[1:] or names
    for name in selected:
        if name not in checks and name not in scenarios:
            sys.exit(f"Unknown register test {name!r}; choose from {', '.join(names)}")
    for name in selected:
        if name in checks:
            check(name, checks[name]())
        else:
            original, keys, expected = scenarios[name]
            actual = run(keys, original)
            check(f"{name}: expected {expected!r}, got {actual!r}", actual == expected)
    total = len(selected)
    print(f"{total - len(failures)}/{total} register tests passed")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
