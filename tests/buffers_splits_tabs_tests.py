#!/usr/bin/env python3
"""Regression tests for Vim buffers, splits (windows), and tabs."""

import fcntl
import os
import struct
import sys
import tempfile
import termios
import time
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


def run_edit_check(s, keys, delay=0.15):
    s.output.clear()
    s.send(keys)
    s.drain(delay)
    return bytes(s.output)


def test_buffers_and_hidden():
    with tempfile.TemporaryDirectory() as tmp:
        f1 = Path(tmp) / "alpha.txt"
        f2 = Path(tmp) / "beta.txt"
        f3 = Path(tmp) / "gamma.txt"
        f1.write_text("alpha-1\n")
        f2.write_text("beta-2\n")
        f3.write_text("gamma-3\n")

        s = rt.Session(str(f1))
        try:
            s.drain(0.25)
            # Load f2 and f3 into the buffer list.
            run_edit_check(s, f":e {f2}\r".encode())
            run_edit_check(s, f":e {f3}\r".encode())

            # :ls lists all 3 buffers
            ls_out = run_edit_check(s, b":ls\r")
            check("ls-shows-buffers",
                  b"alpha.txt" in ls_out and b"beta.txt" in ls_out and b"gamma.txt" in ls_out)

            # :bp / :bn / :bfirst / :blast / :b <nr> / :b <substr> / Ctrl-^
            out = run_edit_check(s, b":bp\r")
            check("bprev-to-beta", b"beta-2" in out)

            for command in (b"bfirst junk", b"bf! junk", b"blast 1", b"bl! 1"):
                out = run_edit_check(s, b":" + command + b"\r")
                check(f"invalid buffer endpoint: {command!r}",
                      b"Unknown command" in out and b"beta-2" in out)

            out = run_edit_check(s, b":bfirst\r")
            check("bfirst-to-alpha", b"alpha-1" in out)

            out = run_edit_check(s, b":blast\r")
            check("blast-to-gamma", b"gamma-3" in out)

            out = run_edit_check(s, b":b 2\r")
            check("b-number-2", b"beta-2" in out)

            out = run_edit_check(s, b":b alpha\r")
            check("b-substring", b"alpha-1" in out)

            # Alternate buffer Ctrl-^ (0x1e) returns to beta
            out = run_edit_check(s, b"\x1e")
            check("ctrl-caret-alternate", b"beta-2" in out)

            # :b # switches back to alpha
            out = run_edit_check(s, b":b #\r")
            check("b-hash-alternate", b"alpha-1" in out)

            # Default nohidden refuses switching away from a dirty buffer; :set hidden allows it and preserves edits!
            run_edit_check(s, b"iDIRTY-\x1b")
            out = run_edit_check(s, b":b 1\r")
            check("b-current-does-not-abandon-dirty-buffer",
                  b"DIRTY-alpha-1" in out and b"No write since last change" not in out)
            out = run_edit_check(s, b":bn\r")
            check("nohidden-default-refuses-dirty-switch", b"DIRTY-alpha-1" in out)
            run_edit_check(s, b":set hidden\r")
            out = run_edit_check(s, b":bn\r")
            check("dirty-buffer-switch-with-hidden", b"beta-2" in out)
            out = run_edit_check(s, b":bp\r")
            check("dirty-buffer-preserved-on-return", b"DIRTY-alpha-1" in out)

            # :bd refuses dirty buffer without !
            out = run_edit_check(s, b":bd\r")
            check("bd-refuses-dirty", b"DIRTY-alpha-1" in out)

            # :bd! deletes dirty buffer
            out = run_edit_check(s, b":bd!\r")
            check("bd-bang-deletes-dirty", b"DIRTY-alpha-1" not in out)

            # :enew creates fresh empty buffer
            out = run_edit_check(s, b":enew\r")
            run_edit_check(s, b"ifresh-enew\x1b")
            out = run_edit_check(s, b":ls\r")
            check("enew-creates-buffer", b"4" in out or b"[No Name]" in out or b"+" in out)

            # :set nohidden refuses switching away from dirty buffer
            run_edit_check(s, b":set nohidden\r")
            out = run_edit_check(s, b":bn\r")
            check("nohidden-refuses-dirty-switch", b"fresh-enew" in out)
        finally:
            s.send(b":qa!\r")
            s.close()


def test_undo_save_point_across_buffers():
    with tempfile.TemporaryDirectory() as tmp:
        first = Path(tmp) / "history.txt"
        other = Path(tmp) / "other.txt"
        original = "remove at first\nsecond line\nthird line\n"
        edited = "second line\nthird line\n"
        first.write_text(original)
        other.write_text("unmodified buffer\n")
        s = rt.Session(str(first))
        try:
            run_edit_check(s, f":e {other}\r:bp\r".encode())
            run_edit_check(s, b"ddu")
            out = run_edit_check(s, b":bn\r")
            check("undo-to-loaded-text-allows-buffer-switch",
                  b"unmodified buffer" in out, repr(out))
            out = run_edit_check(s, b":bp\r")
            check("undo-restores-multiline-text-after-buffer-switch",
                  all(line.encode() in out for line in original.splitlines()), repr(out))

            run_edit_check(s, b"\x12:w\r")
            check("redo-after-buffer-switch-saves-edited-text", first.read_text() == edited)
            run_edit_check(s, b"u")
            out = run_edit_check(s, b":bn\r")
            check("undo-before-last-save-is-modified", b"No write since last change" in out, repr(out))

            run_edit_check(s, b"\x12")
            out = run_edit_check(s, b":bn\r")
            check("redo-to-last-save-allows-buffer-switch", b"unmodified buffer" in out, repr(out))
            run_edit_check(s, b":bp\ru")
            out = run_edit_check(s, b":e!\ru")
            check("forced-reload-discards-undo-and-restores-saved-text",
                  b"Nothing to undo" in out and b"second line" in out and b"remove at first" not in out,
                  repr(out))
            out = run_edit_check(s, b"\x12")
            check("forced-reload-discards-redo", b"No redo available" in out, repr(out))
        finally:
            s.send(b":qa!\r")
            s.close()


def test_failed_reload_preserves_undo():
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "reload.txt"
        path.write_text("saved version\n")
        s = rt.Session(str(path))
        try:
            run_edit_check(s, b"iedited \x1b")
            path.unlink()
            path.symlink_to(path.name)
            out = run_edit_check(s, b":e!\r")
            check("failed-reload-retains-edited-text",
                  b"Could not open file" in out and b"edited saved version" in out, repr(out))
            out = run_edit_check(s, b"u")
            check("failed-reload-retains-undo",
                  b"saved version" in out and b"edited saved version" not in out, repr(out))
            out = run_edit_check(s, b"\x12")
            check("failed-reload-retains-redo", b"edited saved version" in out, repr(out))
        finally:
            s.send(b":qa!\r")
            s.close()


def test_oil_return_preserves_history():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        first = root / "folded.txt"
        other = root / "other.txt"
        listing = root / "listing"
        listing.mkdir()
        (listing / "entry.txt").touch()
        first.write_text("delete this line\nfold heading\nhidden body\nlast line\n")
        other.write_text("previous alternate\n")
        s = rt.Session(str(first), rows=14, cols=72)
        try:
            run_edit_check(s, f":e {other}\r:b #\rj2zfggdd".encode())
            out = run_edit_check(s, f":Oil {listing}\r".encode())
            check("oil-return-opens-listing", b"entry.txt" in out, repr(out))
            out = run_edit_check(s, b"iDRAFT\x1buq")
            check("oil-return-restores-dirty-folded-document",
                  b"fold heading" in out and b"+-- fold" in out and b"hidden body" not in out
                  and b"delete this line" not in out, repr(out))
            out = run_edit_check(s, b":b #\r")
            check("oil-return-preserves-dirty-guard", b"No write since last change" in out, repr(out))
            out = run_edit_check(s, b"u")
            check("oil-return-preserves-text-and-fold-undo",
                  b"delete this line" in out and b"+-- fold" in out and b"hidden body" not in out,
                  repr(out))

            out = run_edit_check(s, f":Oil --float {listing}\r".encode())
            check("oil-float-keeps-document-behind-listing",
                  b"delete this line" in out and b"entry.txt" in out, repr(out))
            s.send(b"\x03")
            out = run_edit_check(s, b"\x12")
            check("oil-return-preserves-redo-through-float",
                  b"delete this line" not in out and b"+-- fold" in out and b"hidden body" not in out,
                  repr(out))
            out = run_edit_check(s, b"u:b #\r")
            check("oil-return-preserves-alternate-buffer", b"previous alternate" in out, repr(out))
        finally:
            s.send(b":qa!\r")
            s.close()


def test_oil_entry_preserves_shared_views():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        source = root / "source.txt"
        source.write_text("source line\nsource mark\n")
        listing = root / "listing"
        listing.mkdir()
        (listing / "entry.txt").write_text("child contents\n")

        for split_before_listing in (True, False):
            s = rt.Session(str(source), rows=18, cols=100)
            try:
                run_edit_check(s, b"iLIVE-\x1bj0mA")
                if split_before_listing:
                    run_edit_check(s, b"\x17v")
                out = run_edit_check(s, f":Oil {listing}\r".encode())
                if split_before_listing:
                    check("oil-leaves-shared-source-in-other-pane",
                          b"LIVE-source line" in out and b"entry.txt" in out, repr(out))
                else:
                    run_edit_check(s, b":vsplit\r")
                out = run_edit_check(s, b"ggj\r")
                sibling = b"LIVE-source line" if split_before_listing else b"entry.txt"
                check(f"oil-enter-keeps-sibling-buffer-{split_before_listing}",
                      b"child contents" in out and sibling in out, repr(out))
                out = run_edit_check(s, b"`A")
                check(f"oil-enter-keeps-source-marks-{split_before_listing}",
                      b"LIVE-source line" in out and s.cursor()[0] == 2, repr(out))
            finally:
                s.send(b":qa!\r")
                s.close()


def test_tabs_preserve_unsaved_edits():
    with tempfile.TemporaryDirectory() as tmp:
        f1 = Path(tmp) / "tab1.txt"
        f2 = Path(tmp) / "tab2.txt"
        f1.write_text("one\n")
        f2.write_text("two\n")

        s = rt.Session(str(f1))
        try:
            s.drain(0.25)
            # Modify tab 1 WITHOUT saving!
            run_edit_check(s, b"A-EDITED1\x1b")

            # Open tab 2 while tab 1 is dirty (must NOT be refused!)
            out = run_edit_check(s, f":tabnew {f2}\r".encode())
            check("tabnew-with-dirty-tab1", b"two" in out)

            # Modify tab 2 WITHOUT saving!
            run_edit_check(s, b"A-EDITED2\x1b")

            # Switch back to tab 1 with gT while tab 2 is dirty!
            out = run_edit_check(s, b"gT")
            check("gT-preserves-dirty-tab1", b"one-EDITED1" in out)

            # Switch forward to tab 2 with gt while tab 1 is dirty!
            out = run_edit_check(s, b"gt")
            check("gt-preserves-dirty-tab2", b"two-EDITED2" in out)

            # {count}gt jumps directly to tab 1
            out = run_edit_check(s, b"1gt")
            check("count-gt-tab1", b"one-EDITED1" in out)
            out = run_edit_check(s, b"2gT")
            check("count-gT-wraps-a-full-turn", b"one-EDITED1" in out)
            out = run_edit_check(s, b"3gT")
            check("count-gT-wraps-backward-past-first-tab", b"two-EDITED2" in out)

            # :tabnext / :tabprev / :tablast / :tabfirst
            out = run_edit_check(s, b":tablast\r")
            check("tablast-dirty", b"two-EDITED2" in out)
            out = run_edit_check(s, b":tabfirst\r")
            check("tabfirst-dirty", b"one-EDITED1" in out)

            # :wa writes all dirty buffers!
            run_edit_check(s, b":wa\r", delay=0.25)
            check("wa-writes-both-tabs",
                  f1.read_text() == "one-EDITED1\n" and f2.read_text() == "two-EDITED2\n",
                  f"{f1.read_text()!r} / {f2.read_text()!r}")

            run_edit_check(s, b"gtu")
            out = run_edit_check(s, b":q\r")
            check("undo-after-wall-is-dirty-in-the-other-tab",
                  b"No write since last change" in out and f2.read_text() == "two-EDITED2\n")
            run_edit_check(s, b"\x121gt")

            # :tabonly closes other tabs
            run_edit_check(s, b":tabonly\r")
            out = run_edit_check(s, b"gt")
            check("tabonly-leaves-one-tab", b"one-EDITED1" in out)
        finally:
            s.send(b":qa!\r")
            s.close()


def test_splits_live_shared_buffer():
    with tempfile.TemporaryDirectory() as tmp:
        f1 = Path(tmp) / "shared.txt"
        f2 = Path(tmp) / "other.txt"
        f1.write_text("line1\nline2\n")
        f2.write_text("other-file\n")

        s = rt.Session(str(f1), rows=24, cols=80)
        try:
            s.drain(0.25)
            # Vertical split viewing the SAME buffer
            out = run_edit_check(s, b"\x17v")
            # Edit in right split; both panes should render the updated text!
            out = run_edit_check(s, b"iLIVE-\x1b")
            check("vsplit-live-shared-edit", out.count(b"LIVE-line1") >= 2,
                  f"count={out.count(b'LIVE-line1')}")

            # Horizontal split viewing the SAME buffer
            out = run_edit_check(s, b"\x17s")
            out = run_edit_check(s, b"jASPLIT\x1b")
            check("hsplit-live-shared-edit", out.count(b"line2SPLIT") >= 3,
                  f"count={out.count(b'line2SPLIT')}")

            # Navigate windows with Ctrl-W h / l / k / j / w and open another file in one pane
            run_edit_check(s, b"\x17w")
            out = run_edit_check(s, f":e {f2}\r".encode())
            check("split-independent-buffer", b"other-file" in out and b"LIVE-line1" in out)

            out = run_edit_check(s, b":qa\r")
            check("qall-refuses-other-dirty-buffer", b"No write since last change" in out)
            out = run_edit_check(s, b"\x17o")
            check("ctrl-w-only-refuses-to-hide-dirty-shared-buffer",
                  b"No write since last change" in out and b"LIVE-line1" in out)
            out = run_edit_check(s, b":only!\r")
            check("only-bang-keeps-active-window", b"other-file" in out and b"LIVE-line1" not in out)

            # Switch back to shared buffer and save it
            run_edit_check(s, b":b shared\r")
            run_edit_check(s, b":w\r", delay=0.25)
            check("shared-buffer-saved", f1.read_text() == "LIVE-line1\nline2SPLIT\n",
                  repr(f1.read_text()))
        finally:
            s.send(b":qa!\r")
            s.close()


def test_split_view_survives_a_shorter_reload():
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "shorter.txt"
        path.write_text(("long document " + "x" * 80 + "\n") * 40)
        s = rt.Session(str(path), rows=12, cols=80)
        try:
            run_edit_check(s, b":vsplit\r40G$")
            run_edit_check(s, b"\x17h")
            path.write_text("reloaded body\n")
            out = run_edit_check(s, b":e!\r")
            check("both-panes-render-after-shared-reload",
                  b"\x1b[1;1Hreloaded body" in out and b"\x1b[1;41Hreloaded body" in out)
        finally:
            s.send(b":qa!\r")
            s.close()


def test_inactive_pane_fits_shrunken_viewport():
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp, "view.txt")
        other = Path(tmp, "other.txt")
        path.write_text("0123456789ABCDE界\n" + "".join(f"line-{i:02d}\n" for i in range(2, 11)),
                        encoding="utf-8")
        other.write_text("other-content\n")

        for split, motion, focus, marker, cursor in (
            ("split", b"9G", b"\x17k", b"\x1b[4;1Hline-09", (4, 1)),
            ("vsplit", b"$", b"\x17h", "\x1b[1;1H89ABCDE界|".encode(), (1, 8)),
        ):
            s = rt.Session(str(path), rows=12, cols=20)
            try:
                run_edit_check(s, motion)
                out = run_edit_check(s, f":{split} {other}\r".encode())
                check(f"inactive-{split}-keeps-saved-cursor-content-visible", marker in out)
                run_edit_check(s, focus)
                check(f"focus-{split}-keeps-drawn-viewport", s.cursor() == cursor, repr(s.cursor()))
            finally:
                s.send(b":qa!\r")
                s.close()


def test_cramped_split_layout_keeps_active_pane_visible():
    with tempfile.TemporaryDirectory() as tmp:
        first = Path(tmp, "first.txt")
        second = Path(tmp, "second.txt")
        first.write_text("alpha\n")
        second.write_text("bravo\n")

        for split, toward_first, (rows, cols) in (
            ("split", b"\x17k", (4, 32)),
            ("vsplit", b"\x17h", (10, 2)),
        ):
            s = rt.Session(str(first), rows=10, cols=32)
            try:
                run_edit_check(s, f":{split} {second}\r".encode())
                fcntl.ioctl(s.master, termios.TIOCSWINSZ, struct.pack("HHHH", rows, cols, 0, 0))
                out = run_edit_check(s, b"0")
                active = b"\x1b[1;1H" + b"bravo"[:cols]
                positions = [(int(row), int(col)) for row, col in rt.CURSOR_RE.findall(out)]
                check(f"{split}-shrink-keeps-active-view-onscreen",
                      active in out and s.cursor() == (1, 1)
                      and all(1 <= row <= rows and 1 <= col <= cols for row, col in positions),
                      repr(positions))
                out = run_edit_check(s, toward_first)
                check(f"{split}-directional-focus-skips-hidden-pane", active in out)
                out = run_edit_check(s, b"\x17w")
                check(f"{split}-cycle-can-focus-hidden-pane",
                      b"\x1b[1;1H" + b"alpha"[:cols] in out and active not in out)

                fcntl.ioctl(s.master, termios.TIOCSWINSZ, struct.pack("HHHH", 10, 32, 0, 0))
                out = run_edit_check(s, b"0")
                other_origin = b"\x1b[5;1H" if split == "split" else b"\x1b[1;17H"
                check(f"{split}-growth-restores-both-views",
                      b"\x1b[1;1Halpha" in out and other_origin + b"bravo" in out)
            finally:
                s.send(b":qa!\r")
                s.close()


def test_nested_splits_use_available_space():
    with tempfile.TemporaryDirectory() as tmp:
        paths = [Path(tmp, name + ".txt") for name in ("a", "b", "c", "d")]
        first, second, third, fourth = paths
        for path in paths:
            path.write_text(path.stem.upper() + "\n")

        for split, back, forward, (rows, cols), positions in (
            ("split", b"\x17k", b"\x17j", (7, 32), ((1, 1), (3, 1), (5, 1))),
            ("vsplit", b"\x17h", b"\x17l", (10, 5), ((1, 1), (1, 3), (1, 5))),
        ):
            s = rt.Session(str(first), rows=10, cols=32)
            try:
                run_edit_check(s, f":{split} {second}\r:{split} {third}\r:{split} {fourth}\r".encode())
                fcntl.ioctl(s.master, termios.TIOCSWINSZ, struct.pack("HHHH", rows, cols, 0, 0))
                out = run_edit_check(s, b"0")
                check(f"nested-{split}-compact-uses-room-for-a-third-pane",
                      all(f"\x1b[{row};{col}H{label}".encode() in out
                          for (row, col), label in zip(positions, "ABD")))

                # Removing a deeper split must release its reserved space.
                out = run_edit_check(s, b":close\r")
                check(f"nested-{split}-shows-all-panes-when-they-fit",
                      all(f"\x1b[{row};{col}H{label}".encode() in out
                          for (row, col), label in zip(positions, "ABC")))
                run_edit_check(s, back)
                check(f"nested-{split}-directional-focus-reaches-middle-pane",
                      s.cursor() == positions[1], repr(s.cursor()))

                run_edit_check(s, forward + b":close\r")
                expected = (4, 1) if split == "split" else (1, 4)
                check(f"nested-{split}-close-restores-balanced-layout",
                      s.cursor() == expected, repr(s.cursor()))
            finally:
                s.send(b":qa!\r")
                s.close()


def test_collapsed_split_releases_perpendicular_space():
    with tempfile.TemporaryDirectory() as tmp:
        a, b, c, d, e, f, g = (Path(tmp, f"{name}.txt") for name in "ABCDEFG")
        for path in (a, b, c, d, e, f, g):
            path.write_text(path.stem + "\n")

        s = rt.Session(str(a), rows=12, cols=80)
        try:
            run_edit_check(s, f":vsplit {e}\r\x17h:split {b}\r:vsplit {c}\r:vsplit {d}\r"
                              f"\x17b:vsplit {f}\r:vsplit {g}\r".encode())
            # The bottom-left branch cannot be shown at all in three rows.
            # Its three columns of panes must not crowd out the right branch.
            fcntl.ioctl(s.master, termios.TIOCSWINSZ, struct.pack("HHHH", 3, 7, 0, 0))
            out = run_edit_check(s, b"0")
            check("collapsed-branch-releases-cross-axis-space",
                  all(f"\x1b[1;{col}H{label}".encode() in out
                      for col, label in zip((1, 3, 5, 7), "AEFG"))
                  and s.cursor() == (1, 7), repr(s.cursor()))
        finally:
            s.send(b":qa!\r")
            s.close()


def test_hidden_split_restores_view_after_shorter_reload():
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp, "shorter.txt")
        path.write_text("long document\n" * 40)
        s = rt.Session(str(path), rows=8, cols=32)
        try:
            run_edit_check(s, b":vsplit\rG")
            run_edit_check(s, b"\x17h")
            fcntl.ioctl(s.master, termios.TIOCSWINSZ, struct.pack("HHHH", 8, 2, 0, 0))
            run_edit_check(s, b"0")
            path.write_text("A\nB\nC\n")
            run_edit_check(s, b":e!\r")

            out = run_edit_check(s, b"\x17w")
            check("revealed-split-uses-new-height-to-fit-shorter-buffer",
                  all(f"\x1b[{row};1H{line}".encode() in out
                      for row, line in enumerate("ABC", 1)))
        finally:
            s.send(b":qa!\r")
            s.close()


def test_tabline_keeps_active_tab_and_command_row_visible():
    with tempfile.TemporaryDirectory() as tmp:
        first = Path(tmp, "long-inactive-tab-filename.txt")
        second = Path(tmp, "active.txt")
        first.write_text("first tab\n")
        second.write_text("second tab\n")
        s = rt.Session(str(first), rows=8, cols=16)
        try:
            run_edit_check(s, f":tabnew {second}\r".encode())
            out = run_edit_check(s, b"0")
            check("narrow-tabline-shows-active-tab", b"\x1b[7m 2:active.txt " in out)

            fcntl.ioctl(s.master, termios.TIOCSWINSZ, struct.pack("HHHH", 8, 1, 0, 0))
            out = run_edit_check(s, b"0")
            check("one-column-tabline-shows-active-tab-number",
                  b"\x1b[1;1H\x1b[7m2\x1b[0m" in out
                  and b"\x1b[2;1Hs" in out and s.cursor() == (2, 1))

            fcntl.ioctl(s.master, termios.TIOCSWINSZ, struct.pack("HHHH", 3, 16, 0, 0))
            out = run_edit_check(s, b"0")
            check("short-tab-layout-leaves-room-for-text-and-command-line",
                  b"\x1b[1;1Hsecond tab" in out and s.cursor() == (1, 1))
        finally:
            s.send(b":qa!\r")
            s.close()


def test_split_cursor_uses_active_gutter():
    with tempfile.TemporaryDirectory() as tmp:
        short = Path(tmp) / "short.txt"
        long = Path(tmp) / "long.txt"
        short.write_text("a\n")
        long.write_text("b\n" * 12)

        s = rt.Session(str(short), rows=24, cols=80)
        try:
            run_edit_check(s, b":set number\r")
            run_edit_check(s, f":vsplit {long}\r".encode())
            run_edit_check(s, b"\x17h")
            cursor = s.cursor()
            check("split-cursor-uses-active-number-gutter", cursor == (1, 3), repr(cursor))
        finally:
            s.send(b":qa!\r")
            s.close()


def test_tabclose_checks_every_closing_view():
    with tempfile.TemporaryDirectory() as tmp:
        survivor = Path(tmp) / "survivor.txt"
        changed = Path(tmp) / "changed.txt"
        clean = Path(tmp) / "clean.txt"
        survivor.write_text("surviving-tab\n")
        changed.write_text("changed-line\n")
        clean.write_text("clean-pane\n")

        s = rt.Session(str(survivor), rows=24, cols=100)
        try:
            run_edit_check(s, f":set nohidden\r:tabnew {changed}\r".encode())
            run_edit_check(s, b"iUNSAVED-\x1b")
            run_edit_check(s, f":split\r:vsplit {clean}\r".encode())
            out = run_edit_check(s, b":tabclose\r")
            check("tabclose-refuses-dirty-inactive-panes",
                  b"No write since last change" in out
                  and b"UNSAVED-changed-line" in out and b"clean-pane" in out)

            run_edit_check(s, b":tabclose!\r")
            out = run_edit_check(s, b"0")
            check("tabclose-bang-closes-tab", b"surviving-tab" in out and b"clean-pane" not in out)
            out = run_edit_check(s, b":b changed\r")
            check("tabclose-bang-keeps-dirty-buffer",
                  b"UNSAVED-changed-line" in out and changed.read_text() == "changed-line\n")
        finally:
            s.send(b":qa!\r")
            s.close()


def test_tabonly_checks_all_closing_tabs():
    with tempfile.TemporaryDirectory() as tmp:
        survivor = Path(tmp) / "survivor.txt"
        changed = Path(tmp) / "changed.txt"
        survivor.write_text("staying-tab\n")
        changed.write_text("changed-tab\n")

        s = rt.Session(str(survivor), rows=20, cols=100)
        try:
            run_edit_check(s, f":set nohidden\r:tabnew {changed}\riUNSAVED-\x1b".encode())
            run_edit_check(s, f":tabnew {changed}\r1gt".encode())
            out = run_edit_check(s, b":tabonly\r")
            check("tabonly-refuses-two-closing-views-of-one-dirty-buffer",
                  b"No write since last change" in out and b"staying-tab" in out)
            out = run_edit_check(s, b"gt")
            check("tabonly-refusal-preserves-the-other-tabs", b"UNSAVED-changed-tab" in out)

            run_edit_check(s, b"1gt:tabonly!\r")
            out = run_edit_check(s, b"gt")
            check("tabonly-bang-keeps-the-current-tab",
                  b"staying-tab" in out and b"UNSAVED-changed-tab" not in out)
            out = run_edit_check(s, b":b changed\r")
            check("tabonly-bang-hides-the-dirty-buffer",
                  b"UNSAVED-changed-tab" in out and changed.read_text() == "changed-tab\n")
        finally:
            s.send(b":qa!\r")
            s.close()


def test_tab_addresses_and_counts():
    with tempfile.TemporaryDirectory() as tmp:
        first, second, third = (Path(tmp, name + ".txt") for name in ("first", "second", "third"))
        for path in (first, second, third):
            path.write_text(path.stem + "-body")

        s = rt.Session(str(first), rows=10, cols=80)
        try:
            run_edit_check(s, f":tabnew {second}\r:tabnew {third}\r".encode())
            for keys, body in (
                (b":2tabn\r", b"second"),
                (b":+tabnext\r", b"third"),
                (b":tabnext 1\r", b"first"),
                (b":tabprevious 2\r", b"second"),
                (b":5tabp\r", b"third"),
                (b"2gT", b"first"),
                (b":tabnext $\r", b"third"),
                (b":tabnext\r", b"first"),
            ):
                out = run_edit_check(s, keys)
                check(f"tab-count-{keys!r}", b"\x1b[2;1H" + body + b"-body" in out)

            # No malformed argument, out-of-range absolute ordinal, or bang
            # should change the selected view or fall back to a movement.
            run_edit_check(s, b"2gt4l")
            cursor = s.cursor()
            for keys in (b":tabfirst junk\r", b":tabl!\r", b":tabprev 0\r",
                         b":tabprev 2junk\r", b":tabnext!\r", b":tabnext 4\r",
                         b":0tabn\r", b":2tabn 1\r", b":tabclose 4\r",
                         b":tabonly! junk\r", b"99gt"):
                out = run_edit_check(s, keys)
                check(f"invalid-tab-target-{keys!r}-preserves-focus",
                      s.cursor() == cursor and b"\x1b[2;1Hsecond-body" in out,
                      repr(s.cursor()))
        finally:
            s.send(b":qa!\r")
            s.close()


def test_addressed_tab_closes_preserve_surviving_views():
    with tempfile.TemporaryDirectory() as tmp:
        first = Path(tmp, "first.txt")
        second = Path(tmp, "second.txt")
        third = Path(tmp, "third.txt")
        first.write_text("first-body\n")
        second.write_text("second-body\n")
        third.write_text("third-view\n" * 20)

        s = rt.Session(str(first), rows=14, cols=80)
        try:
            run_edit_check(s, f":set nohidden\r:tabnew {second}\riUNSAVED-\x1b".encode())
            run_edit_check(s, f":tabnew {third}\r5G6l".encode())
            cursor = s.cursor()
            out = run_edit_check(s, b":2tabc\r")
            check("addressed-tabclose-refuses-dirty-inactive-tab",
                  b"No write since last change" in out and s.cursor() == cursor)

            out = run_edit_check(s, b":1tabclose\r")
            check("addressed-tabclose-renumbers-active-tab-without-changing-view",
                  b"\x1b[7m 2:third.txt " in out and s.cursor() == cursor)

            out = run_edit_check(s, b":tabclose! 1\r")
            check("addressed-tabclose-bang-accepts-ordinal",
                  b"third-view" in out and s.cursor() == (cursor[0] - 1, cursor[1]))

            run_edit_check(s, f":tabnew {first}\r:tabnew {second}\r".encode())
            out = run_edit_check(s, b":tabonly 1\r")
            check("addressed-tabonly-refuses-to-close-dirty-current-tab",
                  b"No write since last change" in out and b"UNSAVED-second-body" in out)

            run_edit_check(s, b":tabo! 1\r")
            out = run_edit_check(s, b"gt")
            check("addressed-tabonly-restores-the-kept-tabs-view",
                  b"third-view" in out and s.cursor() == (cursor[0] - 1, cursor[1]))
            out = run_edit_check(s, b":b second\r")
            check("addressed-tab-close-keeps-forced-dirty-buffer",
                  b"UNSAVED-second-body" in out and second.read_text() == "second-body\n")
        finally:
            s.send(b":qa!\r")
            s.close()


def test_quit_last_window_of_tab():
    with tempfile.TemporaryDirectory() as tmp:
        survivor = Path(tmp) / "survivor.txt"
        changed = Path(tmp) / "changed.txt"
        survivor.write_text("surviving-tab\n")
        changed.write_text("original-line\n")

        s = rt.Session(str(survivor), rows=24, cols=100)
        try:
            run_edit_check(s, f":set nohidden\r:tabnew {changed}\r".encode())
            run_edit_check(s, b"iUNSAVED-\x1b")
            out = run_edit_check(s, b":q\r")
            check("quit-refuses-last-dirty-view-in-tab",
                  b"No write since last change" in out and b"UNSAVED-original-line" in out)

            run_edit_check(s, f":tabnew {changed}\r:q\r".encode())
            out = run_edit_check(s, b"0")
            check("quit-allows-dirty-buffer-with-surviving-tab", b"UNSAVED-original-line" in out)
            run_edit_check(s, f":tabnew {changed}\r:q!\r".encode())
            out = run_edit_check(s, b"0")
            check("quit-bang-keeps-buffer-with-surviving-tab", b"UNSAVED-original-line" in out)

            run_edit_check(s, b":q!\r")
            out = run_edit_check(s, b"0")
            check("quit-bang-closes-last-dirty-view",
                  b"surviving-tab" in out and b"UNSAVED-original-line" not in out)
            out = run_edit_check(s, f":e {changed}\r".encode())
            check("quit-bang-discards-last-dirty-view",
                  b"original-line" in out and b"UNSAVED-original-line" not in out
                  and changed.read_text() == "original-line\n")
        finally:
            s.send(b":qa!\r")
            s.close()


def test_quit_and_close_final_window():
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "last.txt"
        path.write_text("final-window\n")
        s = rt.Session(str(path), rows=12, cols=80)
        try:
            for key in (b":close!\r", b"\x17c"):
                out = run_edit_check(s, key)
                check(f"cannot-close-final-window-{key!r}",
                      b"Cannot close last window" in out and b"final-window" in out)
            run_edit_check(s, b"iUNSAVED-\x1b")
            out = run_edit_check(s, b"\x17q")
            check("ctrl-w-quit-checks-final-dirty-buffer", b"No write since last change" in out)
            run_edit_check(s, b":w\r\x17q")
            result = os.waitid(os.P_PID, s.pid, os.WEXITED | os.WNOHANG | os.WNOWAIT)
            check("ctrl-w-quit-exits-when-final-buffer-is-clean",
                  result is not None and result.si_code == os.CLD_EXITED and result.si_status == 0)
        finally:
            s.close()


def test_window_cycle_follows_layout_order():
    with tempfile.TemporaryDirectory() as tmp:
        left = Path(tmp) / "left.txt"
        right = Path(tmp) / "right.txt"
        bottom = Path(tmp) / "bottom.txt"
        left.write_text("left-pane\n")
        right.write_text("right-pane\n" * 22)
        bottom.write_text("bottom-pane\n")

        s = rt.Session(str(left), rows=24, cols=100)
        try:
            run_edit_check(s, f":vsplit {right}\r".encode())
            right_cursor = s.cursor()
            run_edit_check(s, f"\x17h:split {bottom}\r".encode())
            bottom_cursor = s.cursor()
            run_edit_check(s, b"\x17w")
            check("ctrl-w-next-follows-layout-not-creation-order",
                  s.cursor() == right_cursor, repr(s.cursor()))
            run_edit_check(s, b"\x17W")
            check("ctrl-w-previous-follows-layout-not-creation-order",
                  s.cursor() == bottom_cursor, repr(s.cursor()))

            run_edit_check(s, b"1\x17w")
            check("leading-window-count-selects-layout-ordinal", s.cursor() == (1, 1))
            run_edit_check(s, b"\x172W")
            check("trailing-window-count-selects-same-ordinal-for-reverse-key",
                  s.cursor() == bottom_cursor)
            run_edit_check(s, b"2\x172\x17")
            check("combined-window-count-selects-last-pane-when-too-large",
                  s.cursor() == right_cursor)

            run_edit_check(s, b"\x17t")
            check("ctrl-w-top-selects-first-pane", s.cursor() == (1, 1))
            run_edit_check(s, b"\x17\x02")
            check("ctrl-w-control-b-selects-last-pane", s.cursor() == right_cursor)
            run_edit_check(s, b"\x17\x14")
            check("ctrl-w-control-t-selects-first-pane", s.cursor() == (1, 1))
            run_edit_check(s, b"\x17b")
            check("ctrl-w-bottom-selects-last-pane", s.cursor() == right_cursor)

            # The right window spans both left panes. Moving left from a row
            # aligned with the lower pane must not prefer the older top pane.
            run_edit_check(s, b"\x17l16G\x17h")
            check("ctrl-w-left-selects-pane-aligned-with-cursor",
                  s.cursor() == bottom_cursor, repr(s.cursor()))

            # Closed folds make the same buffer line appear above the split.
            run_edit_check(s, b"\x17lgg14zf16G")
            folded_cursor = s.cursor()
            check("folded-right-cursor-is-visually-above-split", folded_cursor[0] < bottom_cursor[0])
            run_edit_check(s, b"\x17h")
            check("ctrl-w-left-aligns-with-folded-screen-row",
                  s.cursor() == (1, 1), repr(s.cursor()))
        finally:
            s.send(b":qa!\r")
            s.close()


def test_window_and_tab_keep_independent_views():
    with tempfile.TemporaryDirectory() as tmp:
        shared = Path(tmp) / "shared.txt"
        alternate = Path(tmp) / "alternate.txt"
        shared.write_text("".join(f"row-{i:02d}-" + "x" * 70 + f"-end-{i:02d}\n" for i in range(1, 91)))
        alternate.write_text("alternate-text\n")
        s = rt.Session(str(shared), rows=12, cols=64)
        try:
            run_edit_check(s, b"\x17v70G$8h8k")
            right_cursor = s.cursor()
            run_edit_check(s, b"\x17h")
            check("split-left-cursor-did-not-follow-right-scroll", s.cursor() == (1, 1))
            run_edit_check(s, b"\x17l")
            check("split-restores-own-cursor-and-scroll", s.cursor() == right_cursor, repr(s.cursor()))

            run_edit_check(s, f":e {alternate}\r".encode())
            run_edit_check(s, b":b shared\r")
            check("inactive-pane-cannot-overwrite-last-active-view",
                  s.cursor() == right_cursor, repr(s.cursor()))

            # Render at EOFward position first so the following motions move
            # inside a scrolled viewport instead of establishing its edge.
            run_edit_check(s, b":only\r70G$")
            run_edit_check(s, b"8h8k")
            first_tab_cursor = s.cursor()
            run_edit_check(s, f":tabnew {shared}\r".encode())
            new_tab_cursor = s.cursor()
            check("new-tab-uses-saved-viewport-not-just-cursor",
                  new_tab_cursor == (first_tab_cursor[0] + 1, first_tab_cursor[1]),
                  f"{first_tab_cursor} before, {new_tab_cursor} after")
            run_edit_check(s, b"gg01gt")
            check("same-buffer-tabs-restore-separate-views", s.cursor() == new_tab_cursor, repr(s.cursor()))
            run_edit_check(s, b"2gt")
            check("second-tab-keeps-own-cursor", s.cursor() == (2, 1), repr(s.cursor()))
        finally:
            s.send(b":qa!\r")
            s.close()


def test_vertical_goals_are_window_local():
    with tempfile.TemporaryDirectory() as tmp:
        file = Path(tmp, "vertical-split.txt")
        file.write_text("abcdefghij\nx\nABCDEFGHIJKLMNOP\n")
        s = rt.Session(str(file), rows=24, cols=80)
        try:
            s.send(b"6lj:vsplit\r")
            s.send(b"j")
            check("new-split-inherits-vertical-column", s.cursor() == (3, 47), repr(s.cursor()))
            s.send(b"gg3lj")
            s.send(b"\x17hj")
            check("left-split-keeps-own-vertical-column", s.cursor() == (3, 7), repr(s.cursor()))
            s.send(b"\x17lj")
            check("right-split-keeps-own-vertical-column", s.cursor() == (3, 44), repr(s.cursor()))
        finally:
            s.send(b":qa!\r")
            s.close()


def test_named_split_sets_source_alternate():
    with tempfile.TemporaryDirectory() as tmp:
        source, other, target = (Path(tmp) / name for name in ("source", "other", "target"))
        for path in (source, other, target):
            path.write_text(f"{path.name}-content\n")
        s = rt.Session(str(source), rows=12, cols=80)
        try:
            run_edit_check(s, f":e {other}\r:b 1\r:vsplit {target}\r".encode())
            run_edit_check(s, b":b #\r0iChild-\x1b:w\r")
            check("named-split-keeps-source-as-child-alternate",
                  source.read_text() == "Child-source-content\n")
            run_edit_check(s, b"\x17h:b #\r0iParent-\x1b:w\r")
            check("named-split-sets-target-as-source-alternate",
                  target.read_text() == "Parent-target-content\n"
                  and other.read_text() == "other-content\n")
            run_edit_check(s, f":vsplit {target}\r\x17t:b #\r0iSame-\x1b:w\r".encode())
            check("same-buffer-split-does-not-install-self-as-alternate",
                  source.read_text() == "Same-Child-source-content\n"
                  and target.read_text() == "Parent-target-content\n")
        finally:
            s.send(b":qa!\r")
            s.close()


def test_new_tabs_keep_alternate_buffers():
    with tempfile.TemporaryDirectory() as tmp:
        source = Path(tmp, "source.txt")
        previous = Path(tmp, "previous.txt")
        target = Path(tmp, "target.txt")
        source.write_text("source-content\n")
        previous.write_text("previous-content\n")
        target.write_text("target-content\n")
        s = rt.Session(str(source), rows=10, cols=80)
        try:
            run_edit_check(s, f":e {previous}\r:b 1\r:tabnew {source}\r".encode())
            out = run_edit_check(s, b":b #\r")
            check("same-buffer-tab-inherits-sources-alternate", b"previous-content" in out)

            run_edit_check(s, f":tabclose\r:tabnew {target}\r".encode())
            out = run_edit_check(s, b":b #\r")
            check("different-buffer-tab-uses-source-as-alternate", b"source-content" in out)
        finally:
            s.send(b":qa!\r")
            s.close()


def test_failed_layout_opens_leave_current_view_and_alternate():
    with tempfile.TemporaryDirectory() as tmp:
        first = Path(tmp) / "first.txt"
        alternate = Path(tmp) / "alternate.txt"
        broken = Path(tmp) / "broken.txt"
        first.write_text("focus-stays-here\n" * 20)
        alternate.write_text("alternate-on-return\n")
        broken.symlink_to(broken.name)

        s = rt.Session(str(first), rows=10, cols=80)
        try:
            run_edit_check(s, f":e {alternate}\r:b 1\r15G7l".encode())
            original_cursor = s.cursor()
            for command in ("split", "vsplit", "tabnew"):
                out = run_edit_check(s, f":{command} {broken}\r".encode())
                check(f"failed-{command}-leaves-view",
                      b"Could not open file" in out and s.cursor() == original_cursor
                      and b"focus-stays-here" in out, repr(s.cursor()))
            out = run_edit_check(s, b":b #\r")
            check("failed-layout-open-preserves-alternate", b"alternate-on-return" in out)
        finally:
            s.send(b":qa!\r")
            s.close()


def test_buffer_cycle_and_alternate_after_slot_reuse():
    with tempfile.TemporaryDirectory() as tmp:
        first, second, third, fourth = (
            Path(tmp) / f"{n}.txt" for n in ("first", "second", "third", "fourth")
        )
        first.write_text("first-number\n")
        second.write_text("second-number\n")
        third.write_text("third-number\n")
        fourth.write_text("fourth-number\n")

        s = rt.Session(str(first))
        try:
            run_edit_check(s, f":e {second}\r:bd 1\r:e {third}\r".encode())
            out = run_edit_check(s, b":bfirst\r")
            check("bfirst-follows-buffer-number-after-slot-reuse", b"second-number" in out)
            out = run_edit_check(s, b":bn\r")
            check("bnext-follows-buffer-number-after-slot-reuse", b"third-number" in out)
            out = run_edit_check(s, b":b #\r")
            check("alternate-still-points-to-the-last-buffer", b"second-number" in out)
            out = run_edit_check(s, b":blast\r")
            check("blast-follows-buffer-number-after-slot-reuse", b"third-number" in out)
            run_edit_check(s, f":bd 2\r:tabnew {fourth}\r1gt".encode())
            out = run_edit_check(s, b":b #\r")
            check("deleted-alternate-does-not-select-a-recycled-slot",
                  b"buffer not found" in out and b"third-number" in out and b"fourth-number" not in out)
            out = run_edit_check(s, b":bp\r")
            check("bprevious-wraps-by-buffer-number", b"fourth-number" in out)
        finally:
            s.send(b":qa!\r")
            s.close()


def test_buffer_selector_uses_complete_arguments():
    with tempfile.TemporaryDirectory() as tmp:
        first = Path(tmp) / "initial.txt"
        numbered = Path(tmp) / "1-notes.txt"
        hashed = Path(tmp) / "#notes.txt"
        first.write_text("initial buffer\n")
        numbered.write_text("numbered name\n")
        hashed.write_text("hash name\n")
        s = rt.Session(str(first))
        try:
            run_edit_check(s, f":e {numbered}\r:e {hashed}\r:b 1\r".encode())
            out = run_edit_check(s, b":b 1-notes\r")
            check("digit-prefix-is-part-of-buffer-name", b"numbered name" in out)
            out = run_edit_check(s, b":b #notes\r")
            check("hash-prefix-is-part-of-buffer-name", b"hash name" in out)
            out = run_edit_check(s, b":b #\r")
            check("bare-hash-selects-alternate-buffer", b"numbered name" in out)
            out = run_edit_check(s, b":b 18446744073709551617\r")
            check("overflowing-buffer-number-does-not-wrap",
                  b"buffer not found" in out and b"numbered name" in out)
        finally:
            s.send(b":qa!\r")
            s.close()


def test_buffer_selector_prioritizes_exact_names():
    with tempfile.TemporaryDirectory() as tmp:
        similar = Path(tmp, "report.txt.bak")
        report = Path(tmp, "report.txt")
        landing = Path(tmp, "landing.txt")
        similar.write_text("backup body\n")
        report.write_text("report body\n")
        landing.write_text("landing body\n")
        s = rt.Session(str(similar))
        try:
            run_edit_check(s, f":e {report}\r:e {landing}\r".encode())
            out = run_edit_check(s, b":b report\r")
            check("ambiguous-buffer-name-leaves-current-view",
                  b"multiple buffers match" in out and b"landing body" in out)
            out = run_edit_check(s, b":b #\r")
            check("ambiguous-buffer-name-preserves-alternate", b"report body" in out)
            run_edit_check(s, b":b 1\r")
            out = run_edit_check(s, b":b report.txt\r")
            check("exact-buffer-name-beats-earlier-partial-match", b"report body" in out)
        finally:
            s.send(b":qa!\r")
            s.close()


def test_split_reuses_slots_after_window_limit():
    with tempfile.TemporaryDirectory() as tmp:
        first = Path(tmp) / "first.txt"
        other_tab = Path(tmp) / "other-tab.txt"
        recovery = Path(tmp) / "recovery.txt"
        first.write_text("initial-window\n")
        other_tab.write_text("other-tab-window\n")
        recovery.write_text("recovered-split\n")

        s = rt.Session(str(first), rows=8, cols=48)
        try:
            run_edit_check(s, f":tabnew {other_tab}\r1gt".encode())
            # 63 windows in tab one, one in tab two. The overflow split
            # must not reserve nodes that the next split will need.
            out = run_edit_check(s, b"\x17s" * 63, delay=0.5)
            check("split-reports-window-exhaustion", b"Too many windows" in out)
            run_edit_check(s, b"2gt:tabclose\r")
            run_edit_check(s, f":split {recovery}\r\x17o".encode())
            out = run_edit_check(s, b"0")
            check("split-recovers-after-window-exhaustion", b"recovered-split" in out)
        finally:
            s.send(b":qa!\r")
            s.close()


def test_tabnew_reuses_slots_after_buffer_limit():
    with tempfile.TemporaryDirectory() as tmp:
        existing = Path(tmp) / "existing.txt"
        recovery = Path(tmp) / "recovery.txt"
        existing.write_text("already-open-buffer\n")
        recovery.write_text("recovered-tab\n")

        s = rt.Session(str(existing), rows=8, cols=80)
        try:
            run_edit_check(s, b":enew\r" * 63, delay=0.5)
            out = run_edit_check(s, f":tabnew {existing}\r".encode())
            check("tabnew-reuses-existing-buffer-at-capacity", b"already-open-buffer" in out)
            run_edit_check(s, b":tabclose\r")

            # Failed tab creation must not fill the tab table. Free one
            # buffer, then check that a tab can use it without restarting.
            out = run_edit_check(s, b":tabnew\r" * 32, delay=0.5)
            check("tabnew-reports-buffer-exhaustion", b"Too many buffers" in out)
            run_edit_check(s, b":bd\r")
            out = run_edit_check(s, f":tabnew {recovery}\r".encode())
            check("tabnew-recovers-after-buffer-exhaustion", b"recovered-tab" in out)
        finally:
            s.send(b":qa!\r")
            s.close()


def test_oil_working_directory_follows_tab_lifetime():
    with tempfile.TemporaryDirectory() as tmp:
        process_dir, first, second = (Path(tmp, name) for name in ("process", "first", "second"))
        for directory in (process_dir, first, second):
            directory.mkdir()
            (directory / f"{directory.name}-marker.txt").touch()

        s = rt.Session(str(first), rows=16, cols=90)
        try:
            run_edit_check(s, f":cd {process_dir}\rg~".encode())
            out = run_edit_check(s, b":pwd\r")
            check("oil-tab-cwd-does-not-change-process-cwd", os.fsencode(process_dir) in out)

            open_second = f":tabnew {second}\r".encode()
            run_edit_check(s, open_second)
            out = run_edit_check(s, b"_")
            check("oil-new-tab-falls-back-to-process-cwd", b"process-marker.txt" in out)
            run_edit_check(s, f":Oil {second}\rg~".encode())

            run_edit_check(s, b"gT-")
            out = run_edit_check(s, b"_")
            check("oil-first-tab-keeps-its-own-cwd", b"first-marker.txt" in out)
            run_edit_check(s, b"gt-")
            out = run_edit_check(s, b"_")
            check("oil-second-tab-keeps-its-own-cwd", b"second-marker.txt" in out)

            run_edit_check(s, b":tabclose\r" + open_second)
            out = run_edit_check(s, b"_")
            check("oil-tabclose-clears-recycled-tab-cwd", b"process-marker.txt" in out)

            run_edit_check(s, f":Oil {second}\rg~:1tabonly\r-".encode())
            out = run_edit_check(s, b"_")
            check("oil-tabonly-preserves-surviving-tab-cwd", b"first-marker.txt" in out)
            run_edit_check(s, open_second)
            out = run_edit_check(s, b"_")
            check("oil-tabonly-clears-recycled-tab-cwd", b"process-marker.txt" in out)
        finally:
            s.send(b":qa!\r")
            s.close()


def test_oil_preview_and_columns_with_tabs():
    with tempfile.TemporaryDirectory() as tmp:
        directory = Path(tmp) / "listing"
        directory.mkdir()
        entry = directory / "e.txt"
        neighbor = Path(tmp) / "neighbor.txt"
        entry.write_bytes(b"preview-body-marker\tclipped-tail\ncontrol-left\rcontrol-right\n")
        entry.chmod(0o640)
        neighbor.write_text("neighbor-pane\n")

        s = rt.Session(str(neighbor), rows=16, cols=82)
        try:
            run_edit_check(s, f":tabnew {directory}\r".encode())
            out = run_edit_check(s, b"gCp\x1b")
            check("oil-tab-shows-permissions-column", b"rw-r----- e.txt" in out)

            out = run_edit_check(s, b"ggj\x10")
            check("oil-tab-shows-text-preview",
                  b"preview-body-marker" in out and b"control-left?control-right" in out)
            cursor = s.cursor()
            check("oil-tab-preview-cursor-includes-tabline", cursor == (2, 42), repr(cursor))

            run_edit_check(s, b"\x1b")
            run_edit_check(s, f":vsplit {neighbor}\r\x17h".encode())
            out = run_edit_check(s, b"ggj\x10")
            check("oil-split-clips-preview-at-pane-edge",
                  b"preview-body-marker |" in out and b"clipped-tail" not in out
                  and b"\x1b[2;42H" in out and b"neighbor-pane" in out)
            cursor = s.cursor()
            check("oil-split-preview-cursor-stays-in-its-pane", cursor == (2, 21), repr(cursor))
            s.send(b"\x1b")
        finally:
            s.send(b":qa!\r")
            s.close()


def test_oil_preview_text_scrolling():
    with tempfile.TemporaryDirectory() as tmp:
        first = Path(tmp) / "a.txt"
        second = Path(tmp) / "b.txt"
        first.write_bytes(b"0123456789abcdefghij\r\n" +
                          b"".join(f"line-{i:02}\r\n".encode() for i in range(1, 25)))
        second.write_bytes(b"fresh\rtarget")
        s = rt.Session(tmp, rows=12, cols=33)
        try:
            out = run_edit_check(s, b"ggj\x10")
            check("oil-preview-crlf-has-no-extra-cell",
                  b"|line-01 " in out and b"|line-01?" not in out)
            out = run_edit_check(s, b"zL")
            check("oil-preview-horizontal-scroll-clamps-to-text-width",
                  b"|456789abcdefghij" in out)
            run_edit_check(s, b"zH")
            out = run_edit_check(s, b"\x06\x06")
            check("oil-preview-page-forward-shows-later-lines", b"|line-20 " in out)
            out = run_edit_check(s, b"\x02\x02")
            check("oil-preview-page-back-restores-first-line", b"|0123456789abcdef" in out)
            run_edit_check(s, b"\x06zL")
            out = run_edit_check(s, b"j")
            check("oil-preview-selection-clears-scroll-and-preserves-bare-cr",
                  b"|fresh?target " in out)
        finally:
            s.send(b"\x1b:qa!\r")
            s.close()


def test_oil_split_and_tab_require_a_listed_file():
    with tempfile.TemporaryDirectory() as tmp:
        entry = Path(tmp) / "listed.txt"
        entry.write_text("listed contents\n")
        s = rt.Session(tmp, rows=14, cols=80)
        try:
            run_edit_check(s, b"ggjo staged.txt\x1b")
            staged_cursor = s.cursor()
            for key in (b"\x13", b"\x14"):
                out = run_edit_check(s, key)
                check(f"oil-staged-row-does-not-open-{key!r}",
                      b"staged.txt" in out and b"listed contents" not in out
                      and s.cursor() == staged_cursor)

            entry.unlink()
            run_edit_check(s, b"ggj")
            listed_cursor = s.cursor()
            for key in (b"\x13", b"\x14"):
                out = run_edit_check(s, key)
                check(f"oil-stale-row-stays-in-listing-{key!r}",
                      b"Could not open file" in out and b"staged.txt" in out
                      and s.cursor() == listed_cursor)

            entry.write_text("restored contents\n")
            out = run_edit_check(s, b"\x14")
            check("oil-opens-existing-file-in-tab", b"restored contents" in out)
            out = run_edit_check(s, b"gT")
            check("oil-staged-edits-survive-file-tab", b"staged.txt" in out)
        finally:
            s.send(b":qa!\r")
            s.close()


def test_document_displays_bare_carriage_return():
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "control.txt"
        path.write_bytes(b"control-left\rcontrol-right\n")
        s = rt.Session(str(path))
        try:
            check("document-displays-bare-cr-as-one-cell",
                  b"control-left?control-right" in s.output and b"control-left\rcontrol-right" not in s.output)
        finally:
            s.send(b":qa!\r")
            s.close()


def main():
    rt.EDITOR = os.environ.get("VIMLITE_EDITOR", "./vimlite")
    test_buffers_and_hidden()
    test_undo_save_point_across_buffers()
    test_failed_reload_preserves_undo()
    test_oil_return_preserves_history()
    test_oil_entry_preserves_shared_views()
    test_tabs_preserve_unsaved_edits()
    test_splits_live_shared_buffer()
    test_split_view_survives_a_shorter_reload()
    test_inactive_pane_fits_shrunken_viewport()
    test_cramped_split_layout_keeps_active_pane_visible()
    test_nested_splits_use_available_space()
    test_collapsed_split_releases_perpendicular_space()
    test_hidden_split_restores_view_after_shorter_reload()
    test_tabline_keeps_active_tab_and_command_row_visible()
    test_split_cursor_uses_active_gutter()
    test_tabclose_checks_every_closing_view()
    test_tabonly_checks_all_closing_tabs()
    test_tab_addresses_and_counts()
    test_addressed_tab_closes_preserve_surviving_views()
    test_quit_last_window_of_tab()
    test_quit_and_close_final_window()
    test_window_cycle_follows_layout_order()
    test_window_and_tab_keep_independent_views()
    test_vertical_goals_are_window_local()
    test_named_split_sets_source_alternate()
    test_new_tabs_keep_alternate_buffers()
    test_failed_layout_opens_leave_current_view_and_alternate()
    test_buffer_cycle_and_alternate_after_slot_reuse()
    test_buffer_selector_uses_complete_arguments()
    test_buffer_selector_prioritizes_exact_names()
    test_split_reuses_slots_after_window_limit()
    test_tabnew_reuses_slots_after_buffer_limit()
    test_oil_working_directory_follows_tab_lifetime()
    test_oil_preview_and_columns_with_tabs()
    test_oil_preview_text_scrolling()
    test_oil_split_and_tab_require_a_listed_file()
    test_document_displays_bare_carriage_return()
    print(f"{checks_run - len(failures)}/{checks_run} buffer/split/tab tests passed")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
