#!/usr/bin/env python3
"""Regression tests for command-line completion."""

import os
import sys
import tempfile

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


def test_command_names(_directory):
    s = rt.Session()
    try:
        s.send(b":c\t")
        check("prefix-completion", b":cfirst" in s.output)
        s.send(b"\x1b:  cf\t")
        check("leading-space-command-completion", b":  cfirst" in s.output)
        s.send(b"\x1b:q")
        s.output.clear()
        s.send(b"\t")
        check("first-match-q", b":q\x1b[" in s.output)
        s.send(b"\t")
        check("cycle-to-qbang", b":q!" in s.output)
        s.output.clear()
        s.send(b"\x1b[Z")
        check("command-cycle-steps-back-to-short-quit", b":q\x1b[" in s.output)
        s.output.clear()
        s.send(b"\x1b:wri\t")
        check("write-command-completion", b":write\x1b[" in s.output)
        s.output.clear()
        s.send(b"\x1b:se\t")
        check("set-command-completion", b":set\x1b[" in s.output)
        s.send(b" number\r")
        check("completed-set-command-executes", b"number on" in s.output)

        for prefix, name in ((b"qui", b"quit"), (b"pw", b"pwd"), (b"bne", b"bnext"),
                             (b"tabnex", b"tabnext"), (b"clea", b"clearjumps"),
                             (b"nohls", b"nohlsearch"), (b"und", b"undo")):
            s.output.clear()
            s.send(b"\x1b:" + prefix + b"\t")
            check(f"completes-ex-command-{name.decode()}", b":" + name + b"\x1b[" in s.output)
    finally:
        s.close()


def test_quickfix_completion(directory):
    path = os.path.join(directory, "one-line.txt")
    rt.write_file(path, b"one line\n")
    s = rt.Session(path)
    try:
        s.send(b":  999  cn\t")
        check("counted-quickfix-completion-preserves-whitespace-and-large-count",
              b":  999  cnext\x1b[" in s.output and b"Invalid line range" not in s.output)
        s.output.clear()
        s.send(b"\r")
        check("completed-counted-quickfix-command-executes", b"The quickfix list is empty" in s.output)

        for keys, expected in ((b":999l\t", b":999lnext"),
                               (b"\t", b":999lprev"),
                               (b"\t", b":999ll"),
                               (b"\t", b":999lnext"),
                               (b"\x1b:lfi\t", b":lfirst")):
            s.output.clear()
            s.send(keys)
            check(f"navigation-completion-{keys!r}-{expected!r}", expected + b"\x1b[" in s.output)

        for prefix in (b"0cn", b"1,1cn", b"1cfi"):
            s.output.clear()
            s.send(b"\x1b:" + prefix + b"\t")
            check(f"navigation-completion-rejects-unsupported-count-{prefix!r}",
                  b"no match" in s.output)
    finally:
        s.close()


def test_addressed_tab_completion(directory):
    paths = [os.path.join(directory, name + ".txt") for name in ("first", "second", "third")]
    for path in paths:
        rt.write_file(path, os.path.basename(path) + "-body\n")
    s = rt.Session(paths[0], rows=10, cols=80)
    try:
        s.send(f":tabnew {paths[1]}\r:tabnew {paths[2]}\r")
        for partial, completed, marker in (
            (b":  2  tabnex", b":  2  tabnext", b"second"),
            (b":+tabnex", b":+tabnext", b"third"),
            (b":5tabprevi", b":5tabprevious", b"first"),
        ):
            s.output.clear()
            s.send(partial + b"\t")
            check(f"completes-tab-address-{partial!r}", completed + b"\x1b[" in s.output)
            s.output.clear()
            s.send(b"\r")
            check(f"completed-tab-address-executes-{partial!r}",
                  b"\x1b[2;1H" + marker + b".txt-body" in s.output)

        for partial in (b":2tabfir", b":99tabnex", b":%tabnex"):
            s.output.clear()
            s.send(partial + b"\t")
            check(f"unsupported-tab-address-does-not-complete-{partial!r}", b"no match" in s.output)
            s.send(b"\x1b")
    finally:
        s.close()


def paste(session, data):
    for i in range(0, len(data), 1024):
        chunk = data[i:i + 1024]
        if i == 0:
            chunk = b"\x1b[200~" + chunk
        if i + 1024 >= len(data):
            chunk += b"\x1b[201~"
        session.send(chunk)


def test_path_completion(root):
    with tempfile.TemporaryDirectory(dir=root) as directory:
        for name in ("alpha.txt", "alpine.md", ".hidden.txt", "force me.txt",
                     "editme-é", "editme-ok.txt", "raw-A-ok.txt", "pasted.txt"):
            rt.write_file(os.path.join(directory, name), f"opened {name}\n")
        rt.write_file(os.path.join(os.fsencode(directory), b"raw-A\x80"), b"raw name\n")
        destination = os.path.join(directory, "write target.txt")
        rt.write_file(destination, "old contents\n")
        s3 = rt.Session()
        try:
            s3.send(f":cd {directory}\r:e alp\t")
            first = next((name for name in (b"alpha.txt", b"alpine.md")
                          if b":e " + name in s3.output), None)
            check("relative-path-completion", first is not None)

            other = b"alpha.txt" if first == b"alpine.md" else b"alpine.md"
            s3.output.clear()
            s3.send(b"\t")
            check("path-completion-cycles", b":e " + other in s3.output)
            s3.output.clear()
            s3.send(b"\r")
            check("completed-path-opens-from-cwd", b"opened " + other in s3.output)

            s3.output.clear()
            s3.send(b":e .hid\t\r")
            check("explicit-dot-completes-hidden-file", b"opened .hidden.txt" in s3.output)

            s3.output.clear()
            s3.send(b":  edit!force m\t\r")
            check("forced-path-with-leading-spaces", b"opened force me.txt" in s3.output)
            s3.send(b":write!write t\t\r")
            with open(destination, "rb") as handle:
                check("forced-write-completion", handle.read() == b"opened force me.txt\n")

            s3.output.clear()
            s3.send(":e editme-é\t\x7fo\t\r")
            check("multibyte-backspace-restarts-completion", b"opened editme-ok.txt" in s3.output)

            s3.output.clear()
            s3.send(b":")
            paste(s3, b"e raw-A\x80")
            s3.send(b"\t\x7f-o\t\r")
            check("malformed-path-byte-backspace", b"opened raw-A-ok.txt" in s3.output)

            s3.output.clear()
            s3.send(b":e raw-A\x80\r")
            check("typed-malformed-filename-remains-addressable", b"raw name" in s3.output)

            s3.output.clear()
            s3.send(b":ed\t")
            paste(s3, b" paste")
            s3.send(b"\t\r")
            check("paste-restarts-completion", b"opened pasted.txt" in s3.output)

            literal_dir = os.path.join(directory, "'dir with a back\\slash")
            os.mkdir(literal_dir)
            rt.write_file(os.path.join(literal_dir, '"literal name" '), "opened literal path\n")
            s3.output.clear()
            s3.send(b":e 'dir with a back\\slash/\"lit\t\r")
            check("completion-preserves-literal-quotes-backslash-and-trailing-space",
                  b"opened literal path" in s3.output)

            rt.write_file(os.path.join(directory, "lit-control-\t\r.txt"), "opened control bytes\n")
            s3.output.clear()
            s3.send(b":e lit-control-\t")
            check("completed-control-bytes-are-safe-prompt-text",
                  b":e lit-control-??.txt" in s3.output)
            s3.output.clear()
            s3.send(b"\r")
            check("completed-control-bytes-remain-literal-on-enter", b"opened control bytes" in s3.output)

            forced = os.path.join(directory, "force-empty")
            os.mkdir(forced)
            rt.write_file(os.path.join(forced, "!fresh.txt"), "opened the force-only match\n")
            s3.output.clear()
            s3.send(f":cd {forced}\r:e!\t\r")
            check("empty-forced-argument-completes-literal-bang-name",
                  b"opened the force-only match" in s3.output)

            padded = os.path.join(directory, "padded")
            os.mkdir(padded)
            rt.write_file(os.path.join(padded, " padded.txt"), "opened the padded file\n")
            rt.write_file(os.path.join(padded, ".ignored"), "hidden file\n")
            s3.output.clear()
            s3.send(f":cd {padded}\r:e \t\r")
            check("bare-completion-opens-leading-space-name", b"opened the padded file" in s3.output)

            nested = directory
            for i in range(6):
                nested = os.path.join(nested, f"{i:02d}" + "d" * 178)
                os.mkdir(nested)
            rt.write_file(os.path.join(nested, "candidate.txt"), "opened a deep path\n")
            s3.output.clear()
            command = os.fsencode(f":e {nested}/cand")
            for i in range(0, len(command), 128):
                s3.send(command[i:i + 128])
            s3.send(b"\t\r")
            check("long-directory-completion", b"opened a deep path" in s3.output)
        finally:
            s3.close()


def test_directory_completion(directory):
    root = os.path.join(directory, "directory-completion")
    target = os.path.join(root, "-destination")
    os.makedirs(target)
    rt.write_file(os.path.join(target, "unique-child"), "from completed directory\n")
    rt.write_file(os.path.join(root, "dest-file"), "regular file\n")
    rt.write_file(os.path.join(root, "-dest-file"), "another regular file\n")
    os.symlink(target, os.path.join(root, "dest-link"))
    os.symlink("missing", os.path.join(root, "dest-dangling"))
    s = rt.Session()
    try:
        s.send(f":cd {root}/dest-dang\t")
        check("directory-completion-skips-a-dangling-symlink",
              b"no match" in s.output and b"dest-dangling" not in s.output)
        s.send(b"\x1b")
        s.send(f":cd {root}/dest\t\t\r")
        s.output.clear()
        s.send(b":read unique-c\t\r")
        check("cd-completion-skips-files-and-follows-directory-links",
              b"from completed directory" in s.output)

        s.output.clear()
        s.send(f":e {root}/dest-li\t")
        check("directory-link-completion-appends-separator",
              b"dest-link/\x1b[" in s.output)
        s.output.clear()
        s.send(b"unique-c\t\r")
        check("completion-descends-without-typing-a-separator",
              b"from completed directory" in s.output)

        s.send(f":cd {root}\r:Oil ")
        s.output.clear()
        s.send(b"\t\t\t")
        check("oil-completion-protects-dash-directory-from-option-parsing",
              b":Oil ./-destination" in s.output)
        check("oil-completion-omits-regular-file-candidates",
              b"dest-file" not in s.output)

        s.send(b"\x1b:Oil --")
        for key, option in ((b"\x1b[Z", b"--trash"), (b"\t", b"--float"), (b"\t", b"--toggle-float")):
            s.output.clear()
            s.send(key)
            check(f"oil-option-cycle-{option.decode()}", b":Oil " + option + b"\x1b[" in s.output)

        s.send(b"\x1b")
        s.output.clear()
        s.send(b":Oil --fl\t")
        check("oil-float-option-completes", b":Oil --float\x1b[" in s.output)
        s.output.clear()
        s.send(f" {root}/-dest\t\t\r")
        check("oil-float-completion-preserves-option-and-path-span",
              b"unique-child" in s.output)
    finally:
        s.close()


def test_remote_path_prefixes(directory):
    root = os.path.join(directory, "scheme-prefixes")
    ssh_path = os.path.join(root, "oil-ssh:", "host")
    s3_path = os.path.join(root, "oil-s3:", "bucket", "dir-local")
    os.makedirs(ssh_path)
    os.makedirs(s3_path)
    rt.write_file(os.path.join(ssh_path, "item-local.txt"), b"read a local file\n")
    rt.write_file(os.path.join(s3_path, "marker.txt"), b"opened from a local directory\n")
    s = rt.Session()
    try:
        s.send(f":cd {root}\r")
        for prefix in (b":e!oil-ssh://host/item-",
                       b":Oil oil-s3://bucket/dir-",
                       b":Oil --float oil-s3://bucket/dir-"):
            s.output.clear()
            s.send(prefix + b"\t")
            check(f"no-local-completion-for-remote-path-{prefix!r}",
                  b"no match" in s.output and prefix + b"local" not in s.output)
            s.send(b"\x1b")

        s.output.clear()
        s.send(b":0read oil-ssh://host/item-\t\r")
        check("read-completes-local-path-with-scheme-spelling", b"read a local file" in s.output)
        s.output.clear()
        s.send(b":cd oil-s3://bucket/dir-\t\r:e! mark\t\r")
        check("cd-completes-local-directory-with-scheme-spelling",
              b"opened from a local directory" in s.output)
    finally:
        s.close()


def test_block_insert_tab(directory):
    path = os.path.join(directory, "block-insert.txt")
    rt.write_file(path, b"abcd\nABCD\n")
    s = rt.Session(path)
    try:
        s.send(b"\x16jIc\t\r:w\r")
        with open(path, "rb") as handle:
            check("block-insert-tab-is-literal-not-command-completion",
                  handle.read() == b"c\tabcd\nc\tABCD\n")
    finally:
        s.close()


def test_prompt_capacity(directory):
    for name in ("clip-paste", "clip-key", "clip-large"):
        rt.write_file(os.path.join(directory, name), f"opened {name}\n")
    s = rt.Session()
    try:
        s.send(f":cd {directory}\r")
        for name, scalar, pasted in ((b"clip-paste", "é".encode(), True),
                                     (b"clip-key", "😀".encode(), False)):
            room = len(scalar) - 1
            head, tail = name[:-room], name[-room:]
            prefix = b"e " + b" " * (4095 - room - len(head) - 2) + head
            s.output.clear()
            s.send(b":")
            paste(s, prefix + scalar if pasted else prefix)
            if not pasted:
                s.send(scalar)
            s.send(tail + b"\r")
            check(f"{name.decode()}-does-not-insert-partial-scalar", b"opened " + name in s.output)

        s.output.clear()
        s.send(b":")
        head = b"clip-larg"
        prefix = b"e " + b" " * (4094 - len(head) - 2) + head
        with os.fdopen(os.dup(s.master), "wb") as terminal:
            terminal.write(b"\x1b[200~" + prefix + "😀".encode() + b"x" * 131072 + b"\x1b[201~")
        s.send(b"e\r")
        check("oversized-command-paste-retains-utf8-boundary-and-next-key",
              b"opened clip-large" in s.output)

        fits = "fit-é".encode()
        too_long = "fit-😀".encode()
        rt.write_file(os.path.join(os.fsencode(directory), fits), b"opened an exact-fit path\n")
        rt.write_file(os.path.join(os.fsencode(directory), too_long), b"opened an oversized path\n")
        prefix = b"e " + b" " * (4095 - len(fits) - 2)
        s.send(b":")
        paste(s, prefix + b"fit-")
        for step in ("initial", "wrap"):
            s.output.clear()
            s.send(b"\t")
            check(f"{step}-completion-keeps-only-the-fitting-unicode-path",
                  fits in s.output and too_long not in s.output)
        s.output.clear()
        s.send(b"X\r")
        check("exact-capacity-completion-opens-the-whole-filename",
              b"opened an exact-fit path" in s.output)

        shorter = b"cycle-fit"
        longer = b"cycle-fit-long"
        for candidate in (shorter, longer):
            rt.write_file(os.path.join(os.fsencode(directory), candidate), candidate + b"\n")
        prefix = b"e " + b" " * (4095 - len(longer) - 2)
        s.send(b":")
        paste(s, prefix + shorter)
        for _ in (shorter, longer):
            s.output.clear()
            s.send(b"\t")
            if longer + b"\x1b[" in s.output:
                break
        check("completion-cycle-reaches-full-prompt", longer + b"\x1b[" in s.output)
        for source, rejected in (("key", b"X"), ("paste", b"\x1b[200~X\x1b[201~")):
            s.send(rejected)
            s.output.clear()
            s.send(b"\t")
            check(f"full-prompt-rejected-{source}-preserves-completion-cycle",
                  shorter + b"\x1b[" in s.output)
            s.send(b"\x1b[Z")
        s.send(b"\x1b")

        root = os.path.join(directory, "escaped-capacity")
        os.mkdir(root)
        ordinary = b"plain.txt"
        escaped = b" trim.txt"
        rt.write_file(os.path.join(os.fsencode(root), ordinary), b"opened ordinary path\n")
        rt.write_file(os.path.join(os.fsencode(root), escaped), b"opened padded path\n")
        s.send(f":cd {root}\r:")
        paste(s, b"e" + b" " * (4094 - len(ordinary)))
        s.output.clear()
        s.send(b"\t\t\r")
        check("completion-reserves-room-for-literal-path-prefix",
              b"opened ordinary path" in s.output and b"./ trim.txt" not in s.output)

        os.mkdir(os.path.join(root, "nested"))
        rt.write_file(os.path.join(root, "nested", "child"), "opened exact-fit directory\n")
        s.send(b":")
        paste(s, b"cd" + b" " * (4095 - len(b"cd") - len(b"nested")) + b"nest")
        s.output.clear()
        s.send(b"\t\r:e child\r")
        check("directory-completion-does-not-require-room-for-separator",
              b"opened exact-fit directory" in s.output)
    finally:
        s.close()


def test_anchored_path_capacity(directory):
    root = os.path.join(os.path.realpath(directory), "anchored-capacity")
    os.mkdir(root)
    anchor = len(os.fsencode(root)) + 1
    fits = b"anchor-ok"
    if (4095 - anchor - len(fits)) % 2:
        fits += b"k"
    oversized = fits + b"-overflow"
    prefix = b"./" * ((4095 - anchor - len(fits)) // 2)
    rt.write_file(os.path.join(os.fsencode(root), fits), b"opened the exact anchored path\n")
    rt.write_file(os.path.join(os.fsencode(root), oversized), b"read the unanchored path\n")
    s = rt.Session()
    try:
        s.send(f":cd {root}\r:")
        paste(s, b"e " + prefix + b"anchor-")
        for key in (b"\x1b[Z", b"\t"):
            s.output.clear()
            s.send(key)
            check(f"only-the-anchored-path-that-fits-completes-{key!r}",
                  fits + b"\x1b[" in s.output and oversized not in s.output)
        s.output.clear()
        s.send(b"\r")
        check("exact-fit-anchored-path-executes", b"opened the exact anchored path" in s.output)

        s.send(b":")
        paste(s, b"0read " + prefix + fits + b"-over")
        s.output.clear()
        s.send(b"\t\r")
        check("raw-read-path-is-not-limited-by-cwd-length", b"read the unanchored path" in s.output)
    finally:
        s.close()


def test_addressed_read_completion(directory):
    path = os.path.join(directory, "addressed.txt")
    rt.write_file(path, b"existing\n")
    rt.write_file(os.path.join(directory, "input source.txt"), b"inserted\n")
    s = rt.Session(path)
    try:
        s.send(f":cd {directory}\r:0r input\t\r:write\r")
        with open(path, "rb") as result:
            check("addressed-read-completes-and-inserts-at-zero",
                  result.read() == b"inserted\nexisting\n")
        s.output.clear()
        s.send(b":  0  rea\t input\t\r:write\r")
        with open(path, "rb") as result:
            check("addressed-name-completion-preserves-range-and-accepts-path",
                  result.read() == b"inserted\ninserted\nexisting\n")
        s.output.clear()
        s.send(b":%s\t\t")
        check("addressed-name-cycle-includes-substitute", b":%substitute" in s.output)
        s.output.clear()
        s.send(b"\t")
        check("addressed-name-cycle-includes-sort", b":%sort" in s.output)
        s.output.clear()
        s.send(b"\t")
        check("addressed-name-cycle-excludes-non-range-commands",
              b":%s\x1b[" in s.output)
        s.send(b"\x1b")
        s.output.clear()
        s.send(b":0e input\t")
        check("unsupported-addressed-command-does-not-complete-path",
              b"no match" in s.output and b":0e input source.txt" not in s.output)
        s.send(b"\x1b")
        s.output.clear()
        s.send(b":999read input\t")
        check("addressed-completion-reports-invalid-range", b"Invalid line range" in s.output)
        for prefix, name in ((b"de", b"delete"), (b"ya", b"yank"), (b"joi", b"join")):
            s.output.clear()
            s.send(b"\x1b:1,2 " + prefix + b"\t")
            check(f"addressed-completion-keeps-range-for-{name.decode()}",
                  b":1,2 " + name + b"\x1b[" in s.output)
        s.send(b"\r:write\r")
        with open(path, "rb") as result:
            check("completed-addressed-join-executes",
                  result.read() == b"inserted inserted\nexisting\n")
    finally:
        s.close()


def test_completion_cycle_keeps_snapshot(directory):
    root = os.path.join(directory, "snapshot")
    os.mkdir(root)
    names = ("match-one", "match-two")
    for name in names:
        rt.write_file(os.path.join(root, name), b"file contents after returning to Normal\n")
    s = rt.Session()
    try:
        s.send(f":cd {root}\r:e match\t")
        first = next((name for name in names if os.fsencode(":e " + name) + b"\x1b[" in s.output), None)
        check("initial-completion", first in names)
        other = next(name for name in names if name != first)
        os.rename(os.path.join(root, names[0]), os.path.join(root, "match-new"))
        os.unlink(os.path.join(root, names[1]))
        for key, expected in ((b"\t", other), (b"\x1b[Z", first)):
            s.output.clear()
            s.send(key)
            check(f"active-cycle-is-not-rescanned-{key!r}",
                  expected is not None and os.fsencode(":e " + expected) + b"\x1b[" in s.output)
        s.output.clear()
        s.send(b"\x1b:e match\t\r")
        check("new-command-refreshes-directory-contents",
              b"file contents after returning to Normal" in s.output)
        s.output.clear()
        s.send(b":e absent/path\t")
        check("directory-scan-error-is-distinct-from-no-match",
              b"Could not list directory" in s.output)
        os.mkdir(os.path.join(root, "absent"))
        rt.write_file(os.path.join(root, "absent", "path-fresh"),
                      b"opened after retrying a failed directory scan\n")
        s.output.clear()
        s.send(b"\t\r")
        check("failed-directory-scan-keeps-the-typed-basename-for-retry",
              b"opened after retrying a failed directory scan" in s.output)

        for keys, notice in ((b":e match\t", None),
                             (b":e not-present\t", b"no match"),
                             (b":e missing/path\t", b"Could not list directory"),
                             (b":999read input\t", b"Invalid line range")):
            s.send(b":pwd\r")
            s.output.clear()
            s.send(keys)
            if notice is not None:
                check(f"completion-notice-{keys!r}", notice in s.output)
            s.output.clear()
            s.send(b"\x1b")
            check(f"cancelled-completion-preserves-editor-status-{keys!r}",
                  os.fsencode(root) in s.output and (notice is None or notice not in s.output))
    finally:
        s.close()


def test_completion_spans_directory_batches(directory):
    root = os.path.join(directory, "many-matches")
    os.mkdir(root)
    suffix = "x" * 80
    # A prime count rules out a truncated cycle that wraps at a divisor.
    names = [f"match-{i:03d}-{suffix}" for i in range(241)]
    for name in names:
        rt.write_file(os.path.join(root, name), name + "\n")
    s = rt.Session(rows=10, cols=120)
    try:
        s.send(f":cd {root}\r:e match-\t")
        first = next((name for name in names if os.fsencode(":e " + name) in s.output), None)
        check("large-directory-has-initial-match", first is not None)
        if first is not None:
            s.output.clear()
            s.send(b"\t" * (len(names) - 1))
            check("cycle-reaches-a-distinct-last-match-across-directory-batches",
                  any(os.fsencode(":e " + name) in s.output for name in names if name != first))
            result = os.path.join(directory, "completed-copy")
            s.send(b"\t\r:write " + os.fsencode(result) + b"\r")
            with open(result, "r", encoding="utf-8") as handle:
                chosen = handle.read().removesuffix("\n")
            check("cycle-wraps-to-first-match-across-directory-batches", chosen == first)
    finally:
        s.close()


def test_backward_completion(directory):
    root = os.path.join(directory, "backward")
    os.mkdir(root)
    names = ("pick-a", "pick-élong", "pick-z")
    for name in names:
        rt.write_file(os.path.join(root, name), name + "\n")
    back = b"\x1b[Z"
    kitty_back = b"\x1b[9;2u"
    s = rt.Session()
    try:
        for keys, expected in (
            (b":s" + back, b":set"),
            (kitty_back, b":split"),
            (b"\x1b[9;2:3u\t", b":set"),  # Key release must not step the cycle.
            (b"\t", b":s"),
        ):
            s.output.clear()
            s.send(keys)
            check(f"command-completion-backward-{keys!r}", expected + b"\x1b[" in s.output)
        s.send(f"\x1b:cd {root}\r")

        def selected(keys):
            s.output.clear()
            s.send(keys)
            return next((name for name in names if os.fsencode(":e " + name) + b"\x1b[" in s.output), None)

        first = selected(b":e pick-\t")
        last = selected(back)
        check("path-completion-backtab-wraps-to-last", first in names and last in names and last != first)
        check("path-completion-forward-returns-to-first", selected(b"\t") == first)
        check("path-completion-backtab-wraps-again-after-changing-direction", selected(back) == last)
        middle = selected(back)
        check("path-completion-steps-back-across-variable-length-record", {first, last, middle} == set(names))
        s.send(b"\x1b")
        check("path-completion-can-start-backward", selected(b":e pick-" + back) == last)
        s.send(b"\x1b")

        s.send(b"iX" + back + b"Y\x1b:w backward.txt\r")
        with open(os.path.join(root, "backward.txt"), "rb") as output:
            check("backtab-does-not-insert-a-byte-outside-the-prompt", output.read() == b"XY")
    finally:
        rt.finish_quit(s)


def test_completion_history(_directory):
    s = rt.Session()
    try:
        s.send(b":cfirst\r:cfi\r:start\x10\t")
        s.output.clear()
        s.send(b"\x0eX")
        check("changed-completion-detaches-from-history", b":cfirstX" in s.output)

        s.send(b"\x1b:cfirst\r:draft\x10\t")
        s.output.clear()
        s.send(b"\x0eX")
        check("unchanged-completion-preserves-history-navigation",
              b":draftX" in s.output)
    finally:
        s.close()


def main():
    rt.EDITOR = os.environ.get("VIMLITE_EDITOR", "./vimlite")
    registry = {test.__name__.removeprefix("test_"): test for test in (
        test_command_names,
        test_quickfix_completion,
        test_addressed_tab_completion,
        test_path_completion,
        test_directory_completion,
        test_remote_path_prefixes,
        test_block_insert_tab,
        test_prompt_capacity,
        test_anchored_path_capacity,
        test_addressed_read_completion,
        test_completion_cycle_keeps_snapshot,
        test_completion_spans_directory_batches,
        test_backward_completion,
        test_completion_history,
    )}
    selected = sys.argv[1:] or registry
    for name in selected:
        if name not in registry:
            sys.exit(f"Unknown completion test {name!r}; choose from {', '.join(registry)}")
    with tempfile.TemporaryDirectory() as directory:
        for name in selected:
            registry[name](directory)
    print(f"{checks - len(failures)}/{checks} completion tests passed")
    return 1 if failures else 0

if __name__ == "__main__":
    sys.exit(main())
