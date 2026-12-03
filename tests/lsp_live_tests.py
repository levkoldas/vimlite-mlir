#!/usr/bin/env python3
"""Optional live smoke test for the native clangd LSP client.

This is intentionally kept out of `make test`: clangd startup timing is
machine-dependent. The deterministic fake-server suite is the gate.
"""

import os
import shutil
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


def wait_for(session, text):
    deadline = time.monotonic() + 6
    while text not in session.output and time.monotonic() < deadline:
        session.drain(0.1)


def main():
    rt.EDITOR = os.environ.get("VIMLITE_EDITOR", "./vimlite")
    if shutil.which("clangd") is None:
        print("SKIP clangd live test: clangd unavailable")
        return 0
    os.environ.pop("VIMLITE_LSP_SERVER", None)

    with tempfile.TemporaryDirectory() as directory:
        path = os.path.join(directory, "live.c")
        with open(path, "wb") as handle:
            handle.write("/*🙂*/ int target = 42;\nint main(void) { return target; }\n".encode())

        s = rt.Session(path, rows=12, cols=100)
        try:
            s.send(b"/target\rK")
            wait_for(s, b"Value = 42")
            check("clangd-hover", b"Value = 42" in s.output)
            s.send(b"j/target\r")
            s.output.clear()
            s.send(b"gd")
            wait_for(s, b"LSP: definition")
            check("clangd-definition", b"LSP: definition" in s.output and s.cursor() == (1, 12))
        finally:
            s.send(b":q!\r")
            s.close()

    with tempfile.TemporaryDirectory() as directory:
        header = os.path.join(directory, "helper.h")
        main_c = os.path.join(directory, "main.c")
        with open(header, "wb") as handle:
            handle.write("/*🙂*/ int helper_fn(void) { return 7; }\n".encode())
        with open(main_c, "wb") as handle:
            handle.write(b'#include "helper.h"\nint main(void) { return helper_fn(); }\n')

        s = rt.Session(main_c, rows=12, cols=100)
        try:
            s.send(b"j/helper_fn\r")
            s.drain(0.3)
            s.output.clear()
            s.send(b"gd")
            wait_for(s, b"LSP: definition")
            out = bytes(s.output)
            check("clangd-cross-file-definition",
                  b"LSP: definition" in out and b"helper.h" in out and s.cursor() == (1, 12))
            s.output.clear()
            s.send(b"\x0f")
            s.drain(0.3)
            check("clangd-cross-file-ctrl-o", b"main.c" in s.output)
        finally:
            s.send(b":qa!\r")
            s.close()

    total = 4
    print(f"{total - len(failures)}/{total} clangd live tests passed")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
