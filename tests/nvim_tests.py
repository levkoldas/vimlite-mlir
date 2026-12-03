#!/usr/bin/env python3
"""Regression tests for Neovim-style motions added to the editor."""

import os
import sys
import tempfile
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run_tests as rt

failures = []


def check(name, cond):
    if not cond:
        failures.append(name)
        print("FAIL", name)


def main():
    rt.EDITOR = os.environ.get("VIMLITE_EDITOR", "./vimlite")
    path = os.path.join(tempfile.mkdtemp(), "x.c")
    with open(path, "wb") as handle:
        handle.write(b"foo bar foo\n")

    session = rt.Session(path)
    time.sleep(0.4)
    session.drain(0.3)
    check("initial-cursor", session.cursor() == (1, 1))

    session.send(b"*")
    time.sleep(0.4)
    session.drain(0.3)
    check("star-jumps-to-next-occurrence", session.cursor() == (1, 9))
    check("star-reports-match", b"match" in bytes(session.output))

    session.send(b"#")
    time.sleep(0.4)
    session.drain(0.3)
    check("hash-jumps-to-previous-occurrence", session.cursor() == (1, 1))

    session.close()
    total = 4
    print(f"{total - len(failures)}/{total} nvim tests passed")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
