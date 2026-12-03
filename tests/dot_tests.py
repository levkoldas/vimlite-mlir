#!/usr/bin/env python3
"""PTY regressions for dot-repeat and edit history."""

import os
import sys
import tempfile
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run_tests as rt

failures = []


def check(name, cond):
    if not cond:
        failures.append(name)
        print("FAIL", name)


def edit(path, data, keys):
    rt.write_file(path, data)
    session = rt.Session(path)
    try:
        session.send(keys)
        output = bytes(session.output)
        session.send(b":wq\r")
        with open(path, "rb") as handle:
            return output, handle.read()
    finally:
        session.close()


def check_oil_paste_undo(directory):
    original = directory / "source.txt"
    duplicate = directory / "copied.txt"
    rt.write_file(original, b"source contents")
    session = rt.Session(str(directory), 14, 72)
    try:
        # Undo only the second staged copy; rename and apply the first.
        session.send(b"/source.txt\ryppu0Dicopied.txt\x1b:w\ry")
        check("undo-second-oil-paste-keeps-source-and-first-copy",
              all(path.is_file() and path.read_bytes() == b"source contents"
                  for path in (original, duplicate)))
    finally:
        session.close()


def check_oil_multiline_repeat(directory):
    original = directory / "source.txt"
    tail = directory / "tail.txt"
    created = directory / "fresh-dir"
    rt.write_file(original, b"source contents")
    rt.write_file(tail, b"tail contents")
    session = rt.Session(str(directory), 14, 72)
    try:
        # Repeat two row splits at the start, then use the redo snapshot.
        session.send(b"/source.txt\ri\r\r\x1bu.u\x12kifresh-dir/\x1b:w\ry")
        check("redo-of-multiline-oil-repeat-keeps-original-row-identities",
              created.is_dir() and original.is_file() and tail.is_file()
              and original.read_bytes() == b"source contents"
              and tail.read_bytes() == b"tail contents")
    finally:
        session.close()


def check_oil_multiline_delete_repeat(directory):
    for name in ("a", "b", "c", "d"):
        (directory / f"{name}.txt").write_text(name)
    session = rt.Session(str(directory), 14, 72)
    try:
        # Two visual-span deletions leave partial rows; renaming them must
        # retain the identities of the original first and third files.
        session.send(b"/a.txt\rvjdj0.k0Dia-kept.txt\x1bj0Dic-kept.txt\x1b:w\ry")
        expected = {"a-kept.txt": "a", "c-kept.txt": "c"}
        actual = {path.name: path.read_text() for path in directory.iterdir()}
        check("repeat-multiline-oil-delete-keeps-row-identities", actual == expected)
    finally:
        session.close()


def check_mouse_repeat(directory):
    path = os.path.join(directory, "mouse.c")
    with patch.dict(os.environ, {"VIMLITE_TERM_DISABLE": "", "VIMLITE_TERM_CAPS": "mouse"}):
        for motion, expected in (
            (b"\x1b[<0;1;2M", b"YXabc\nYdef\nghi\n"),
            (b"\x1b[<65;1;1M", b"YXabc\ndef\ngYhi\n"),
        ):
            _, actual = edit(path, b"abc\ndef\nghi\n", b"iX" + motion + b"Y\x1bgg0.")
            check(f"repeat-last-insert-segment-after-{motion!r}", actual == expected)


def check_replace_input(directory):
    path = os.path.join(directory, "replace.c")
    emoji = "😀".encode()
    paste = b"\x1b[200~\tP\r\nQ\x1b[201~"
    initial = "éabcd\n界uvwx\n".encode()
    cases = (
        ("replace-dot-overwrites-one-scalar-at-a-time", initial,
         b"R" + emoji + b"Z\x1bj0.", emoji + b"Zbcd\n" + emoji + b"Zvwx\n"),
        ("replace-dot-preserves-malformed-input-bytes", b"abcdef\nghijkl\n",
         b"R\xfe\xc3X\x1bj0.", b"\xfe\xc3Xdef\n\xfe\xc3Xjkl\n"),
        ("replace-backspace-restores-displaced-unicode", initial,
         b"R" + emoji + b"X\x7f\x7fZ\x1b", "Zabcd\n界uvwx\n".encode()),
        ("replace-backspace-removes-pasted-scalar-before-restoring-overwrite", b"abc\n",
         b"RX\x1b[200~" + emoji + b"\x1b[201~\x7f\x7fZ\x1b", b"Zbc\n"),
        ("replace-dot-excludes-corrected-overwrite", initial,
         b"R" + emoji + b"X\x7f\x1bj0.", emoji + b"abcd\n" + emoji + b"uvwx\n"),
        ("replace-dot-replays-literal-paste-and-overwrites-together", b"abc\nwxyz\n",
         b"RX" + paste + b"Y\x1b3G0.", b"X\tP\nQYc\nX\tP\nQYyz\n"),
        ("one-undo-reverts-replace-dot-with-literal-paste", b"abc\nwxyz\n",
         b"RX" + paste + b"Y\x1b3G0.u", b"X\tP\nQYc\nwxyz\n"),
        ("one-redo-replays-replace-dot-with-literal-paste", b"abc\nwxyz\n",
         b"RX" + paste + b"Y\x1b3G0.u\x12", b"X\tP\nQYc\nX\tP\nQYyz\n"),
        ("counted-replace-dot-keeps-literal-paste-separate-from-overwrites", b"abc\nwxyz\n",
         b"2RX" + paste + b"Y\x1b4G0.", b"X\tP\nQYX\tP\nQY\nX\tP\nQYX\tP\nQY\n"),
        ("one-undo-reverts-replace-session-with-literal-paste", b"abc\n",
         b"RX" + paste + b"Y\x1bu", b"abc\n"),
    )
    with patch.dict(os.environ, {"VIMLITE_TERM_DISABLE": "", "VIMLITE_TERM_CAPS": "paste"}):
        for name, data, keys, expected in cases:
            _, actual = edit(path, data, keys)
            check(f"{name}: expected {expected!r}, got {actual!r}", actual == expected)
    with patch.dict(os.environ, {"VIMLITE_TERM_DISABLE": "", "VIMLITE_TERM_CAPS": "kitty"}):
        _, actual = edit(path, initial, b"R\x1b[128512uZ\x1b")
        check("kitty-utf8-replaces-one-scalar", actual == emoji + b"Zbcd\n" + "界uvwx\n".encode())
    return len(cases) + 1


def check_history_cursor(directory):
    path = os.path.join(directory, "history-cursor.txt")
    for name, initial, keys, expected in (
        ("undo-append-lands-on-last-scalar-before-newline",
         "trailé\nnext\n".encode(), b"AX\x1bux", b"trail\nnext\n"),
        ("undo-append-lands-on-last-scalar-at-eof",
         "trail😀".encode(), b"AX\x1bux", b"trail"),
        ("redo-delete-lands-on-last-remaining-scalar",
         b"abc\nlast\n", b"llDu\x12x", b"a\nlast\n"),
        ("undo-append-on-empty-line-stays-on-that-line",
         b"first\n\nlast\n", b"jAX\x1bux", b"first\n\nlast\n"),
    ):
        _, actual = edit(path, initial, keys)
        check(f"{name}: expected {expected!r}, got {actual!r}", actual == expected)


def check_exhausted_history_stops_replay(directory):
    path = os.path.join(directory, "exhausted-history.txt")
    initial = b"abcd\nnext\n"
    cases = (
        (b":normal ux\r", b"Nothing to undo", initial),
        (b":normal xuux\r", b"Nothing to undo", initial),
        (b"qa\x12xq:e!\r@a", b"No redo available", initial),
        (b"qaxu\x12\x12xq:e!\r@a", b"No redo available", b"bcd\nnext\n"),
    )
    for keys, status, expected in cases:
        output, actual = edit(path, initial, keys)
        last_frame = output.rsplit(b"\x1b[H", 1)[-1]
        check(f"exhausted-history-stops-replay-{keys!r}", actual == expected and status in last_frame)
    for command, status in ((b":undo", b"Nothing to undo"), (b":redo", b"No redo available")):
        output, actual = edit(path, initial, b"qa" + command + b"\rjqgg@a")
        check(f"exhausted-history-stops-macro-{command!r}",
              actual == initial and status in output
              and rt.CURSOR_RE.findall(output)[-1:] == [(b"1", b"1")])
    return len(cases) + 2


def check_insert_position_repeat(directory):
    path = os.path.join(directory, "insert-position.txt")
    cases = (
        ("dot-append-advances-one-scalar-without-crossing-a-line", "éa\n😀bc\n\n".encode(),
         b"a!\x1bj0.j.", "é!a\n😀!bc\n!\n".encode()),
        ("dot-counted-line-append-keeps-the-destination-and-new-count", b"abc\ndef\nxyz\n",
         b"2A!\x1bj03.j0.", b"abc!!\ndef!!!\nxyz!!!\n"),
        ("dot-insert-repeats-after-the-destinations-indentation", b"  first\n  \tsecond\n   \n",
         b"I!\x1bj0.j0.", b"  !first\n  \t!second\n   !\n"),
        ("insert-motion-discards-the-original-append-position", b"abc\ndef\n",
         b"A!\x1b[DY\x1bj0.", b"abcY!\nYdef\n"),
    )
    for name, initial, keys, expected in cases:
        _, actual = edit(path, initial, keys)
        check(f"{name}: expected {expected!r}, got {actual!r}", actual == expected)
    return len(cases)


def check_legacy_insert_input(directory):
    path = os.path.join(directory, "raw-insert.txt")
    initial = b"abc\nuvw\n"
    text = b"\xfe\xc3X" + "😀".encode() + b"\xf5\xf6\xfd"
    command = b"i" + text + b"\x1b"
    with patch.dict(os.environ, {"VIMLITE_TERM_DISABLE": "", "VIMLITE_TERM_CAPS": "paste"}):
        _, repeated = edit(path, initial, command + b"j0.")
        check("insert-dot-keeps-legacy-text-with-bytes-that-match-special-keys",
              repeated == text + b"abc\n" + text + b"uvw\n")
        _, undone = edit(path, initial, command + b"u")
        check("legacy-utf8-input-undoes-with-the-rest-of-insert", undone == initial)
        _, via_normal = edit(path, initial, b":normal i" + text + b"\r\x1b")
        check("normal-command-insert-keeps-raw-text-distinct-from-special-keys",
              via_normal == text + initial)
    return 3


def main():
    rt.EDITOR = os.environ.get("VIMLITE_EDITOR", "./vimlite")

    with tempfile.TemporaryDirectory() as tmp:
        total = run_cases(tmp)
        check_mouse_repeat(tmp)
        total += check_insert_position_repeat(tmp)
        total += check_legacy_insert_input(tmp)
        total += check_replace_input(tmp)
        total += check_exhausted_history_stops_replay(tmp)
        check_history_cursor(tmp)
    total += 6
    with tempfile.TemporaryDirectory() as oil:
        check_oil_multiline_repeat(Path(oil))
    with tempfile.TemporaryDirectory() as oil, tempfile.TemporaryDirectory() as data_home:
        with patch.dict(os.environ, {"XDG_DATA_HOME": data_home}):
            check_oil_multiline_delete_repeat(Path(oil))
    with tempfile.TemporaryDirectory() as oil:
        check_oil_paste_undo(Path(oil))
    total += 3
    print(f"{total - len(failures)}/{total} dot/history tests passed")
    return 1 if failures else 0


def run_cases(directory):
    path = os.path.join(directory, "dot.c")
    output, observed = edit(path, b"abc\n", b"ixyz\x1bl.")
    check("repeat-status", b"repeat" in output)
    check("insert-repeat", observed == b"xyzxyzabc\n")

    cases = (
        ("delete-repeat", b"abcdef\n", b"x.", b"cdef\n"),
        ("empty-insert-preserves-repeat", b"abc\n", b"iX\x1bi\x1b0.", b"XXabc\n"),
        ("repeat-corrected-insert-with-tab", b"abc\n",
         b":set ts=4\riX!\x7f\tY\x1b0.", b"X   YX   Yabc\n"),
        ("repeat-last-insert-segment", b"abc\n", b"iX\x1b[CY\x1b0.", b"YXaYbc\n"),
        ("blocked-insert-motion-keeps-segment", b"abc\n",
         b"iX\x1b[AY\x1b0.", b"XYXYabc\n"),
        ("insert-dot-lands-on-last-inserted-scalar", b"a\nb\n",
         "iX😀\x1bj0.x".encode(), "X😀a\nXb\n".encode()),
        ("counted-insert-repeats-corrected-unicode-text-and-saves-count", b"a\nb\nc\nd\n",
         "2i😀X\x7f\x1bj0.j03.j0.".encode(), "😀😀a\n😀😀b\n😀😀😀c\n😀😀😀d\n".encode()),
        ("counted-dot-undo-reverts-all-copies-at-once", b"a\nb\n",
         b"2iX\x1bj03.u", b"XXa\nb\n"),
        ("counted-append-undo-and-redo-cover-all-copies", "trailé\n".encode(),
         "3A界\x1bu\x12".encode(), "trailé界界界\n".encode()),
        ("counted-append-undo-restores-original", "trailé\n".encode(),
         "3a界\x1bu".encode(), "trailé\n".encode()),
        ("insert-motion-cancels-pending-count", b"abc\n",
         b"3iX\x1b[CY\x1b0.", b"YXaYbc\n"),
        ("empty-counted-insert-preserves-repeat", b"a\nb\n",
         b"2iX\x1b9i\x1bj0.", b"XXa\nXXb\n"),
        ("counted-replace-consumes-scalars-and-stops-at-eol", "é😀z\n界é\nwxyz\n".encode(),
         "3RΩ\x1bj0.j02.".encode(), "ΩΩΩ\nΩΩΩ\nΩΩyz\n".encode()),
        ("counted-replace-undo-restores-all-displaced-scalars", "é😀z\n".encode(),
         "3RΩ\x1bu".encode(), "é😀z\n".encode()),
        ("replace-backspace-before-first-edit-does-not-delete", "éabc\n".encode(),
         b"lR\x7fX\x1b", b"Xabc\n"),
        ("replace-backspace-before-first-edit-preserves-redo", b"abc\n",
         b"lxuR\x7f\x1b\x12", b"ac\n"),
        ("fully-corrected-replace-keeps-prior-dot-repeat", b"abc\n",
         b"iQ\x1blRX\x7f\x1b0.", b"QQabc\n"),
        ("replace-tab-backspace-restores-displaced-scalar", "éabc\n".encode(),
         b":set ts=4\rR\t\x7fZ\x1b", b"Zabc\n"),
        ("replace-tab-overwrites-one-scalar", "éabc\n".encode(),
         b":set ts=4\rR\tZ\x1b", b"    Zbc\n"),
        ("replace-dot-overwrites-at-new-destination-even-after-extending-line", b"a\nwxyz\n",
         b"RXY\x1bj0.", b"XY\nXYyz\n"),
        ("replace-dot-extends-at-line-break-without-overwriting-next-line", b"ab\nw\nxyz\n",
         b"RXY\x1bj0.", b"XY\nXY\nxyz\n"),
        ("replace-dot-latest-motion-segment-undoes-with-original-session", b"abc\nwxyz\n",
         b"RX\x1b[CY\x1bu", b"abc\nwxyz\n"),
        ("replace-dot-latest-motion-segment-keeps-overwrite", b"abc\nwxyz\n",
         b"RX\x1b[CY\x1bj0.", b"XbY\nYxyz\n"),
        ("repeat-multiline-visual-delete-rounds-to-scalar", "a\ncd\n😀z\n".encode(),
         b"vj0dj.", b"d\nz\n"),
        ("repeat-counted-scalars", "abC\né😀z\n".encode(), b"2xj.", b"C\nz\n"),
        ("dot-count-overrides-and-updates-saved-forward-delete-count",
         "abC\né😀xyz\n界ab😀tail\n".encode(), b"2xj03.j0.", "C\nyz\n😀tail\n".encode()),
        ("repeat-visual-delete-measures-scalars", "é😀C\nabcde\n".encode(), b"vldj.", b"C\ncde\n"),
        ("repeat-visual-delete-stops-at-line-end", "é😀C\nx\nABC\n".encode(), b"vldj.", b"C\n\nABC\n"),
        ("repeat-backward-delete", "ab\néz\n".encode(), b"lXj$.", b"b\nz\n"),
        ("dot-count-overrides-saved-backward-delete-count",
         "abcZ\n界é😀wK\n".encode(), b"$2Xj$3.", "aZ\n界K\n".encode()),
        ("repeat-delete-to-eol", b"ab\nlonger\n", b"Dj.", b"\n\n"),
        ("counted-D-repeats-through-the-last-selected-row", b"abc\ndef\nxyz\nUVW\nend\n",
         b"l2Djl.", b"a\nx\nend\n"),
        ("counted-dot-overrides-D-and-clamps-at-the-last-row", b"abc\ndef\nxyz\nUVW\nend\n",
         b"lDj0999999999999999999.", b"a\n\n"),
        ("counted-C-keeps-the-last-terminator-and-is-one-undo", b"abc\ndef\nxyz\n",
         b"l2CX\x1bu\x12", b"aX\nxyz\n"),
        ("empty-dot-preserves-undo", b"ab\n\nlong\n", b"Dj.u", b"ab\n\nlong\n"),
        ("change-to-eol-undo", b"abc\ndef\n", b"lCX\x1bu", b"abc\ndef\n"),
        ("change-to-eol-redo", b"abc\ndef\n", b"lCX\x1bu\x12", b"aX\ndef\n"),
        ("change-line-undo", b"abc\ndef\n", b"SX\x1bu", b"abc\ndef\n"),
        ("change-line-redo", b"abc\ndef\n", b"SX\x1bu\x12", b"X\ndef\n"),
        ("undo-insert-after-saving-indent", b"abc\n",
         b":set et\r:set sw=2\r>>:w\riX\x1bu", b"  abc\n"),
        ("empty-insert-after-undo-preserves-redo", b"abc\n", b"xui\x1b\x12", b"bc\n"),
        ("insert-after-undo-discards-redo-branch", b"abc\n", b"xuiX\x1b\x12", b"Xabc\n"),
        ("no-op-unindent-preserves-redo", b"abc\n", b"xu<<\x12", b"bc\n"),
        ("missing-substitute-preserves-redo", b"abc\n",
         b"xu:s/missing/replacement/\r\x12", b"bc\n"),
        ("same-text-substitute-preserves-undo", b"abc\n",
         b"x:s/b/b/\ru", b"abc\n"),
        ("empty-block-delete-preserves-redo", b"abc\n\nlast\n",
         b"xuj\x16d\x12", b"bc\n\nlast\n"),
    )
    for name, initial, keys, expected in cases:
        _, observed = edit(path, initial, keys)
        check(f"{name}: expected {expected!r}, got {observed!r}", observed == expected)

    return 2 + len(cases)


if __name__ == "__main__":
    sys.exit(main())
