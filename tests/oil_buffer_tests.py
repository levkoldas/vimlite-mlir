#!/usr/bin/env python3
"""Regression tests for Oil buffer identity and listing order."""

import os
from pathlib import Path
import sys
import tempfile
import time
from unittest.mock import patch

import run_tests as rt


def wait_for_output(session, ready):
    deadline = time.monotonic() + 5
    while not ready(session.output):
        if time.monotonic() >= deadline:
            return False
        session.drain(0.05)
    return True


def test_listing_identity(root):
    left = root / "left"
    right = root / "right"
    left.mkdir()
    right.mkdir()
    (left / "a.txt").write_bytes(b"content for A\n")
    (left / "b.txt").write_bytes(b"wrong file in left directory\n")
    (right / "b.txt").write_bytes(b"content for B\n")
    (right / "c-linked-dir.txt").touch()
    (left / "z-link").symlink_to(right, target_is_directory=True)
    s = rt.Session(str(left), rows=14, cols=80)
    try:
        s.send(f":tabnew {right}\rgT")
        s.output.clear()
        s.send(b"j\r")
        rt.check(b"content for A" in s.output, "left tab selected a file from the other listing")
        s.send(b"-G")
        s.output.clear()
        s.send(b"\r")
        rt.check(b"c-linked-dir.txt" in s.output,
                 "selecting a local symlink to a directory did not open its listing")
    finally:
        s.send(b":qa!\r")
        rt.check(s.close() == 0, "editor did not quit after testing separate Oil tabs")


def test_entry_open_reuses_file_buffer(root):
    source = root / "source.txt"
    source.write_text("source first\nsource mark\nsource end\n")
    listing = root / "listing"
    listing.mkdir()
    child = listing / "a-child.txt"
    child.write_text("child first\nchild mark\nchild end\n")
    stale = listing / "z-stale.txt"
    stale.touch()
    s = rt.Session(str(source), rows=14, cols=100)
    try:
        s.send(f"jllmA:set hidden\r:e {child}\riDRAFT-\x1b:b 1\r:Oil {listing}\rggjj")
        stale_cursor = s.cursor()
        stale.unlink()
        s.output.clear()
        s.send(b"\r")
        rt.check(b"Could not open file" in s.output and b" OIL " in s.output
                 and s.cursor() == stale_cursor,
                 "failed entry open changed the temporary listing or its cursor")

        s.output.clear()
        s.send(b"k\r")
        rt.check(b"DRAFT-child first" in s.output and b"source first" not in s.output,
                 "entering an existing file ignored its unsaved buffer")
        s.output.clear()
        s.send(b"gg0jllmB`A")
        rt.check(b"source mark" in s.output and s.cursor() == (2, 3),
                 "the source file mark resolved to the selected child")
        s.output.clear()
        s.send(b"\x0f")
        rt.check(b"DRAFT-child first" in s.output and s.cursor() == (2, 3),
                 "jump history lost the selected child or its exact position")

        s.output.clear()
        s.send(b"-")
        rt.check(b" OIL " in s.output and s.cursor()[0] == 2,
                 "returning from a dirty child did not select the original listing row")
        s.output.clear()
        s.send(b"\r0`B")
        rt.check(b"DRAFT-child first" in s.output and s.cursor() == (2, 3),
                 "repeated entry open lost the child's mark or unsaved contents")

        child.write_text("child reloaded\nchild mark\n")
        s.output.clear()
        s.send(b":e!\r")
        rt.check(b"child reloaded" in s.output, "reloading the child did not update its buffer")
        s.output.clear()
        s.send(b"-q")
        rt.check(b"source mark" in s.output and s.cursor() == (2, 3),
                 "closing a promoted listing did not restore the original view")
        s.output.clear()
        s.send(b":b #\r")
        rt.check(b"child reloaded" in s.output,
                 "closing Oil did not restore the source's previous alternate")
    finally:
        rt.finish_quit(s)


def test_entry_open_reuses_suspended_source(root):
    source = root / "z-source.txt"
    source.write_text("source disk text\nmarked row\n")
    alias = root / "a-alias.txt"
    os.link(source, alias)
    s = rt.Session(str(source), rows=14, cols=100)
    try:
        s.send(f"iDRAFT-\x1bjllma:Oil --float {root}\rggj")
        s.output.clear()
        s.send(b"\rgg0`a")
        rt.check(b"DRAFT-source disk text" in s.output and s.cursor()[0] == 2,
                 "selecting a hard link to the suspended source lost its dirty buffer or marks")
        s.send(b":w\r")
        rt.check_file(source, b"DRAFT-source disk text\nmarked row\n",
                      "selected source kept its own disk identity")
    finally:
        rt.finish_quit(s)


def test_remote_buffer_identity(root):
    commands = root / "bin"
    commands.mkdir()
    ssh = commands / "ssh"
    ssh.write_text('''#!/usr/bin/env python3
import os
from pathlib import Path
import shlex
import sys

if Path(sys.argv[0]).name == 'ssh':
    os.execl('/bin/sh', 'sh', '-c', sys.argv[-1])
verb, first, second = shlex.split(sys.stdin.read())
if verb != 'get':
    sys.exit(2)
Path(second).write_bytes(Path(first).read_bytes())
''')
    ssh.chmod(0o700)
    (commands / "sftp").symlink_to("ssh")

    remotes = root / "remotes"
    files = []
    for index, length in enumerate((127, 128, 255)):
        directory = remotes / str(index)
        directory.mkdir(parents=True)
        file = directory / ("f" * (length - 4) + ".txt")
        file.write_bytes(f"original {index}\n".encode())
        files.append(file)

    # Run the real remote commands against the temporary local fixture.
    url = f"oil-ssh://fixture.invalid{remotes}/"
    env = {"PATH": f"{commands}{os.pathsep}{os.environ['PATH']}"}
    with patch.dict(os.environ, env):
        qf = rt.Session(url + "0/", rows=14, cols=80)
    try:
        rt.check(wait_for_output(qf, lambda out: b" OIL " in out and b"../" in out),
                 "Oil did not render the remote listing before quickfix navigation")
        qf.send(b"-")
        check_listing_order(qf, ["0/", "1/", "2/"])
        qf.output.clear()
        qf.send(b"\r")
        rt.check(wait_for_output(qf, lambda out: b"../" in out),
                 "Oil did not return to the selected remote child")
        qf.send(b"gQ:cfirst\r")
        rt.check(wait_for_output(qf, lambda out: b"original 0" in out),
                 "quickfix did not open the remote file")
        qf.output.clear()
        qf.send(b":b #\r")
        rt.check(wait_for_output(qf, lambda out: b" OIL " in out and b"../" in out),
                 "quickfix navigation replaced the remote listing buffer")
    finally:
        rt.finish_quit(qf)
    with patch.dict(os.environ, env):
        s = rt.Session(url + "0/", rows=14, cols=80)
    try:
        for index in range(len(files)):
            if index:
                s.output.clear()
                s.send(f":tabnew {url}{index}/\r")
            rt.check(wait_for_output(s, lambda out: b" OIL " in out and b"../" in out),
                     f"Oil did not render listing {index}")
            open_keys = b"j\r"
            if index == 1:
                files[index].unlink()
                s.send(b"j")
                stale_cursor = s.cursor()
                s.output.clear()
                s.send(b"\r")
                rt.check(wait_for_output(s, lambda out: b"Could not read remote file" in out),
                         "failed remote entry open did not report the read failure")
                rt.check(s.cursor() == stale_cursor,
                         "failed remote entry open moved the selected row")
                files[index].write_bytes(b"original 1\n")
                open_keys = b"\r"
            s.output.clear()
            s.send(open_keys)
            expected = f"original {index}".encode()
            rt.check(wait_for_output(s, lambda out: expected in out),
                     f"could not open the remote name of length {len(files[index].name)}")
            if index == 0:
                s.output.clear()
                s.send(b":b #\r")
                rt.check(wait_for_output(s, lambda out: b" OIL " in out and b"../" in out),
                         "remote entry open did not retain the listing as its alternate")
                s.output.clear()
                s.send(b"\r")
                rt.check(wait_for_output(s, lambda out: b"original 0" in out),
                         "remote listing did not retain the selected file row")
                s.output.clear()
                s.send(b"iDRAFT-\x1b-\r")
                rt.check(wait_for_output(s, lambda out: b"DRAFT-original 0" in out),
                         "returning to Oil and reopening a remote file lost unsaved text")
                s.send(b"u")

        s.send(b"gTgTiupdated-\x1b:w\r")
        deadline = time.monotonic() + 5
        while files[0].read_bytes() != b"updated-original 0\n" and time.monotonic() < deadline:
            s.drain(0.05)
        rt.check_file(files[0], b"updated-original 0\n", "saved the active remote file")
        for index, file in enumerate(files[1:], 1):
            rt.check_file(file, f"original {index}\n".encode(), "left other remote files untouched")
    finally:
        s.send(b":qa!\r")
        s.drain(1)
        rt.check(s.close() == 0, "editor did not quit after testing remote buffers")


def test_escaped_listing_rows(root):
    keep = root / "a-keep.txt"
    source = root / "name\nwith\\escapes\t\r.txt"
    target = root / "renamed\nwith\\escapes\t\r.txt"
    keep.write_bytes(b"keep me\n")
    source.write_bytes(b"selected the original name\n")

    s = rt.Session(str(root), rows=14, cols=80)
    try:
        s.output.clear()
        s.send(b"G\r")
        rt.check(b"selected the original name" in s.output,
                 "escaped listing row did not open the original filename")
    finally:
        rt.finish_quit(s)

    s = rt.Session(str(root), rows=14, cols=80)
    try:
        s.send(b"ggjdd")
        for invalid in (b"bad\\q", b"x" * 1100):
            s.send(b"G0Di" + invalid + b"\x1b")
            s.output.clear()
            s.send(b":w\r")
            rt.check(b"Invalid or oversized Oil filename" in s.output,
                     "Oil did not reject an invalid edited filename")
            rt.check(b"Apply directory changes?" not in s.output,
                     "Oil offered to apply a plan containing an invalid filename")
            rt.check_file(keep, b"keep me\n", "kept an unrelated staged deletion unapplied")
            rt.check_file(source, b"selected the original name\n", "kept the invalid row's source")
    finally:
        rt.finish_quit(s)

    s = rt.Session(str(root), rows=14, cols=80)
    try:
        s.send(b"G0Direnamed\\nwith\\\\escapes\\t\\r.txt\x1b:w\ry")
        rt.check_file(target, b"selected the original name\n", "renamed using decoded Oil filename")
        rt.check(not source.exists(), "Oil did not rename the original escaped entry")
    finally:
        rt.finish_quit(s)


def test_completion_does_not_replace_oil_rows(root):
    listing = root / "listing"
    listing.mkdir()
    (listing / "visible.txt").write_bytes(b"Oil opened the listed file\n")
    candidates = root / "candidates"
    candidates.mkdir()
    (candidates / "unrelated.txt").touch()
    s = rt.Session(str(listing), rows=14, cols=100)
    try:
        s.send(f"G:e {candidates}/unr\t")
        rt.check(b"unrelated.txt" in s.output, "completion did not see the other directory")
        s.output.clear()
        s.send(b"\x1b\r")
        rt.check(b"Oil opened the listed file" in s.output,
                 "completion replaced the identity of the selected Oil row")
    finally:
        rt.finish_quit(s)


def test_refresh_retains_selection_and_draft(root):
    listing = root / "listing"
    listing.mkdir()
    (listing / "b.txt").write_bytes(b"selected before refresh\n")
    (listing / "c.txt").write_bytes(b"must not open\n")
    s = rt.Session(str(listing), rows=14, cols=80)
    try:
        s.send(b"ggj")
        (listing / "a.txt").touch()
        s.send(b":e\r")
        s.output.clear()
        s.send(b"\r")
        rt.check(b"selected before refresh" in s.output, "refresh selected a different entry")
    finally:
        rt.finish_quit(s)

    s = rt.Session(str(listing), rows=14, cols=80)
    try:
        s.send(b"G0Dikeep-this-draft.txt\x1b")
        moved = root / "moved"
        listing.rename(moved)
        s.output.clear()
        s.send(b":e!\r")
        rt.check(b"Could not open file" in s.output, "failed refresh did not report its error")
        rt.check(b"keep-this-draft.txt" in s.output, "failed refresh discarded the edited listing")
        moved.rename(listing)
        s.send(b":w\ry")
        rt.check_file(listing / "keep-this-draft.txt", b"must not open\n",
                      "failed refresh preserved the draft row identity")
    finally:
        rt.finish_quit(s)


def test_parent_roundtrip_retains_entry_after_sort(root):
    listing = root / "listing"
    listing.mkdir()
    (root / "sibling").mkdir()
    (listing / "a-file").write_bytes(b"selected across parent navigation\n")
    (listing / "z-file").write_bytes(b"wrong entry at the old row\n")
    s = rt.Session(str(listing), rows=14, cols=80)
    try:
        s.send(b"ggj-gsr\r")
        check_listing_order(s, ["../", "z-file", "a-file"])
        s.output.clear()
        s.send(b"\r")
        rt.check(b"selected across parent navigation" in s.output,
                 "returning to an Oil child selected the old row instead of the saved entry")
    finally:
        rt.finish_quit(s)


def test_size_sort_retains_selection(root):
    (root / "directory").mkdir()
    (root / "a-medium").write_bytes(b"a" * 20)
    large = root / "b-large"
    large.touch()
    os.truncate(large, (1 << 32) + 1)
    selected = b"selected by name\n"
    (root / "c-small").write_bytes(selected)
    (root / "d-medium").write_bytes(b"d" * 20)
    (root / "e-empty").touch()
    ascending = ["e-empty", "c-small", "a-medium", "d-medium", "b-large"]
    s = rt.Session(str(root), rows=14, cols=80)
    try:
        s.send(b"ggjjjj")
        s.output.clear()
        s.send(b"gsz")
        check_listing_order(s, ["../", "directory/", *ascending])
        s.output.clear()
        s.send(b"gsr")
        check_listing_order(s, ["../", "directory/", *reversed(ascending)])
        rt.check(s.cursor()[0] == 6, "size sort selected a different Oil entry")
        s.output.clear()
        s.send(b"\r")
        rt.check(selected.rstrip() in s.output, "size sort did not open the selected entry")
    finally:
        rt.finish_quit(s)


def test_reverse_sort_keeps_directories_first(root):
    (root / "a-directory").mkdir()
    (root / "z-file").touch()
    (root / "b-file").touch()
    s = rt.Session(str(root), rows=14, cols=80)
    try:
        s.send(b"gs")
        s.output.clear()
        s.send(b"r")
        directory, zfile, bfile = (s.output.find(name)
                                   for name in (b"a-directory/", b"z-file", b"b-file"))
        rt.check(0 <= directory < zfile < bfile, "reverse sort moved files above directories")
    finally:
        rt.finish_quit(s)


def check_listing_order(session, names):
    encoded = [name.encode() for name in names]

    def ordered(output):
        frame = output.rsplit(b"\x1b[H", 1)[-1]
        positions = [frame.find(name) for name in encoded]
        return positions == sorted(positions) and -1 not in positions

    rt.check(wait_for_output(session, ordered), f"Oil did not list entries in order: {names!r}")
    return session.output.rsplit(b"\x1b[H", 1)[-1]


def test_natural_sort_numeric_runs(root):
    expected = [
        "a!-text", "A000-tail", "a0-tail", "a00-z", "a1-a", "a01-b", "a1-x2", "a01-x10",
        "a02-k", "a9-Q", "a10-Q",
        "a" + "8" * 25, "a" + "8" * 24 + "9", "a1" + "0" * 25,
        "a:-text",
    ]
    for name in reversed(expected):
        (root / name).touch()

    s = rt.Session(str(root), rows=20, cols=80)
    try:
        s.send(b"gI")
        s.output.clear()
        s.send(b"gN")
        check_listing_order(s, expected)
        (root / "a00-z").unlink()
        (root / "A000-fresh").touch()
        expected.remove("a00-z")
        expected.insert(1, "A000-fresh")
        s.output.clear()
        s.send(b"\x0c")
        check_listing_order(s, expected)
        s.send(b"gs")
        s.output.clear()
        s.send(b"r")
        check_listing_order(s, list(reversed(expected)))
    finally:
        rt.finish_quit(s)


def test_trash_refresh_retains_payload(root):
    listing = root / "listing"
    listing.mkdir()
    data = root / "data"
    files = data / "Trash" / "files"
    info = data / "Trash" / "info"
    files.mkdir(parents=True)
    info.mkdir()
    (files / "retained.txt").write_text("selected Trash payload\n")
    (files / "z-last.txt").write_text("different Trash payload\n")
    with patch.dict(os.environ, {"XDG_DATA_HOME": str(data)}):
        s = rt.Session(str(listing), rows=14, cols=80)
    try:
        s.send(b":Oil --trash\r")
        check_listing_order(s, ["../", "retained.txt", "z-last.txt"])
        s.output.clear()
        s.send(b"j\x10")
        rt.check(wait_for_output(s, lambda out: b"selected Trash payload" in out),
                 "aggregate Trash did not preview the selected payload")
        s.send(b"\x10")

        # Inserting earlier entries changes the row without changing the identity.
        (files / "added-a.txt").write_text("new Trash payload\n")
        (files / "added-b.txt").write_text("another new Trash payload\n")
        s.output.clear()
        s.send(b"\x0c")
        check_listing_order(s, ["../", "added-a.txt", "added-b.txt", "retained.txt", "z-last.txt"])
        rt.check(s.cursor()[0] == 4, "refresh did not follow the selected Trash payload")
        s.output.clear()
        s.send(b"gsr")
        check_listing_order(s, ["../", "z-last.txt", "retained.txt", "added-b.txt", "added-a.txt"])
        rt.check(s.cursor()[0] == 3, "reverse sort did not follow the selected Trash payload")
        s.output.clear()
        s.send(b"\x10")
        rt.check(wait_for_output(s, lambda out: b"selected Trash payload" in out),
                 "refresh or reverse sort selected the wrong Trash payload")
        s.send(b"\x10")
    finally:
        rt.finish_quit(s)


def test_mtime_sort_across_epoch(root):
    # GNU find expresses -0.2 as a timespec: -1 seconds + 800000000 ns.
    entries = [("z-old", -2, 0), ("n-early", -2, 200_000_000),
               ("y-early", -2, 200_000_000), ("m-late", -1, 800_000_000),
               ("b-epoch", 0, 0), ("a-future", 0, 100_000_000)]
    listing = root / "listing"
    listing.mkdir()
    commands = root / "bin"
    commands.mkdir()
    records = []
    for name, sec, nsec in reversed(entries):
        file = listing / name
        file.touch()
        ns = sec * 1_000_000_000 + nsec
        os.utime(file, ns=(ns, ns))
        records.append(f"f\t0\t{sec}.{nsec:09d}0\t{name}\0".encode())

    ssh = commands / "ssh"
    records.append(b"f\t0\t-9223372036854775808.0000000000\tx-minimum\0")
    ssh.write_text(f"#!{sys.executable}\nimport shlex, sys\n"
                   "if shlex.split(sys.argv[-1])[:3] == ['find', '--', '/listing/']:\n"
                   f"    sys.stdout.buffer.write({b''.join(records)!r})\n"
                   "else:\n    sys.exit(2)\n")
    ssh.chmod(0o700)
    sftp = commands / "sftp"
    sftp.write_text(f"#!{sys.executable}\nimport sys\n"
                    "if sys.stdin.read().splitlines() != ['@cd /fallback/', '@ls -lan']:\n"
                    "    sys.exit(2)\n"
                    "print('-rw-r--r-- ? 1000 1000 0 Jan 02 1970 a-after')\n"
                    "print('-rw-r--r-- ? 1000 1000 0 Jan 01 1970 b-epoch')\n"
                    "print('-rw-r--r-- ? 1000 1000 0 Dec 31 1969 z-before')\n")
    sftp.chmod(0o700)

    expected = [name for name, _, _ in entries]
    fractional = b"-000000000.200000000"
    cases = ((str(listing), expected, fractional),
             ("oil-ssh://fixture.invalid/listing/", ["x-minimum", *expected], fractional),
             ("oil-ssh://fixture.invalid/fallback/", ["z-before", "b-epoch", "a-after"],
              b"-000086400.000000000"))
    with patch.dict(os.environ, {"PATH": f"{commands}{os.pathsep}{os.environ['PATH']}"}):
        for path, names, timestamp in cases:
            s = rt.Session(path, rows=14, cols=80)
            try:
                # Remote startup may still be loading when Session returns.
                rt.check(wait_for_output(s, lambda out: all(name.encode() in out for name in names)),
                         f"Oil did not load the listing for {path}")
                s.send(b"gCmac\x1b")
                s.output.clear()
                s.send(b"gM")
                frame = check_listing_order(s, names)
                rt.check(timestamp in frame,
                         f"Oil did not display the pre-epoch timestamp for {path}")
                if path.startswith("oil-ssh:"):
                    before_parent = frame.split(b"../", 1)[0]
                    rt.check(b"-------------------- " in before_parent and b"../" in frame,
                             "remote parent row inherited an entry's timestamp")
                    unknown = b"-------------------- "
                    rt.check(b"0000000000.000000000 " + unknown * 2 + b"b-epoch" in frame,
                             "Oil did not distinguish a known epoch mtime from absent ctime and atime")
            finally:
                rt.finish_quit(s)


def main():
    rt.EDITOR = os.environ.get("VIMLITE_EDITOR", "./vimlite")
    checks = (test_listing_identity, test_entry_open_reuses_file_buffer,
              test_entry_open_reuses_suspended_source, test_remote_buffer_identity,
              test_escaped_listing_rows,
              test_completion_does_not_replace_oil_rows, test_refresh_retains_selection_and_draft,
              test_parent_roundtrip_retains_entry_after_sort, test_reverse_sort_keeps_directories_first,
              test_size_sort_retains_selection, test_natural_sort_numeric_runs,
              test_trash_refresh_retains_payload, test_mtime_sort_across_epoch)
    for test in checks:
        with tempfile.TemporaryDirectory() as tmp:
            test(Path(tmp))
    if rt.failures:
        raise SystemExit(1)
    print(f"{len(checks)} Oil buffer tests passed")


if __name__ == "__main__":
    main()
