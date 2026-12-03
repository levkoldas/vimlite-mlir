#!/usr/bin/env python3
"""Regression tests for :undo, :redo, and :wq command aliases."""

import os
import sys
import tempfile
import time
from pathlib import Path
from unittest.mock import patch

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


def test_write_quit():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "source.txt")
        parent = os.path.join(tmp, "missing")
        dest = os.path.join(parent, "failed.txt")
        with open(path, "wb") as handle:
            handle.write(b"original\n")

        s = rt.Session(path)
        try:
            s.send(f":set hidden\r:e {dest}\r")
            s.output.clear()
            s.send(b":wq\r")
            check("wq reports even a clean buffer's write failure",
                  b"Could not write file" in s.output)
            s.send(b"iunsaved\x1b")
            s.output.clear()
            s.send(b"ZZ")
            check("ZZ reports write failure", b"Could not write file" in s.output)
            s.send(f":e {path}\r".encode() + b"iupdated-\x1b")
            s.output.clear()
            s.send(b":wqa\r")
            check("wqa reports a failed buffer", b"Could not write all buffers" in s.output)
            with open(path, "rb") as handle:
                check("wqa still writes other files", handle.read() == b"updated-original\n")
            os.mkdir(parent)
            s.output.clear()
            s.send(b":wqa\r")
            check("wqa refuses a parent it did not observe",
                  b"Could not write all buffers" in s.output and not os.path.lexists(dest))
            s.send(b":wqa!\r")
            with open(dest, "rb") as handle:
                check("failed edits survive until forced retry", handle.read() == b"unsaved")
        finally:
            code = s.close()
        check("forced wqa exits after saving all buffers", code == 0)


def test_unnamed_write_all():
    s = rt.Session()
    try:
        s.send(b"iunsaved\x1b")
        s.output.clear()
        s.send(b":wa\r")
        check("wall reports an unsaved unnamed buffer", b"Could not write all buffers" in s.output)
    finally:
        rt.finish_quit(s)


def test_clean_exit_does_not_write():
    for command in (b":x\r", b"ZZ"):
        with tempfile.TemporaryDirectory() as tmp:
            path = os.path.join(tmp, "untouched.txt")
            s = rt.Session(path)
            s.send(command)
            check(f"{command!r} clean exit leaves an unopened file absent",
                  s.close() == 0 and not os.path.exists(path))


def test_invalid_ex_arguments_preserve_unsaved_buffer():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "source.txt")
        rt.write_file(path, b"original\n")
        s = rt.Session(path, rows=8, cols=90)
        try:
            s.send(b"iunsaved-\x1b")
            for command, message in (
                (b"bd! 999999", b"buffer not found"),
                (b"bwipeout! 1suffix", b"Unknown command"),
                (b"bd! 18446744073709551617", b"Unknown command"),
                (b"enew! extra", b"Unknown command"),
                (b"undo extra", b"Unknown command"),
                (b"Oil-extra", b"Unknown command"),
                (b"Oil --toggle-floatextra", b"Unknown command"),
                (b"q! extra", b"Unknown command"),
            ):
                s.output.clear()
                s.send(b":" + command + b"\r")
                rt.check(message in s.output and b"unsaved-original" in s.output,
                         f":{command.decode()} did not reject its argument without editing or closing")
            s.send(b":w\r")
            rt.check_file(path, b"unsaved-original\n", "invalid commands discarded pending changes")
        finally:
            rt.finish_quit(s)


def test_working_directory_commands():
    with tempfile.TemporaryDirectory() as tmp:
        home = Path(tmp)
        deep = home.joinpath(*("p" * 180 for _ in range(6)))
        deep.mkdir(parents=True)
        gone = home / "disappears"
        gone.mkdir()
        with patch.dict(os.environ, {"HOME": str(home)}):
            session = rt.Session(rows=8, cols=1320)
        try:
            session.send(f":cd {deep}\r")
            session.output.clear()
            session.send(b":pwd\r")
            check("pwd reports working directories longer than one KiB",
                  os.fsencode(deep) in session.output)

            session.send(f":cd {gone}\r")
            gone.rmdir()
            session.output.clear()
            session.send(b":pwd\r")
            check("pwd reports a deleted working directory instead of stale text",
                  b"Could not get working directory" in session.output and os.fsencode(gone) not in session.output)

            session.output.clear()
            session.send(b":cd\r:pwd\r")
            check("bare cd recovers to the configured home directory",
                  os.fsencode(home) + b"\x1b[" in session.output)
        finally:
            rt.finish_quit(session)

        for value in (None, ""):
            with patch.dict(os.environ, {"HOME": ""}):
                if value is None:
                    del os.environ["HOME"]
                session = rt.Session(rows=8, cols=120)
            try:
                session.send(f":cd {home}\r")
                session.output.clear()
                session.send(b":cd\r")
                check("bare cd reports missing or empty HOME", b"HOME is not set" in session.output)
                session.output.clear()
                session.send(b":pwd\r")
                check("failed bare cd preserves the current directory", os.fsencode(home) in session.output)
            finally:
                rt.finish_quit(session)


def main():
    rt.EDITOR = os.environ.get("VIMLITE_EDITOR", "./vimlite")
    path = os.path.join(tempfile.mkdtemp(), "aliases.txt")
    with open(path, "wb") as handle:
        handle.write(b"abc\n")

    s = rt.Session(path)
    time.sleep(0.4)
    s.drain(0.3)
    s.send(b"iX\x1b")
    time.sleep(0.4)
    s.drain(0.3)

    s.output.clear()
    s.send(b":undo\r")
    time.sleep(0.4)
    s.drain(0.3)
    check("undo-status", b"undo" in bytes(s.output))
    s.send(b":w\r")
    time.sleep(0.3)
    s.drain(0.3)
    check("undo-applied", open(path, "rb").read() == b"abc\n")

    s.output.clear()
    s.send(b":redo\r")
    time.sleep(0.4)
    s.drain(0.3)
    check("redo-status", b"redo" in bytes(s.output))
    s.send(b":wq\r")
    time.sleep(0.5)
    s.drain(0.3)
    check("wq-exit", s.close() == 0)
    check("wq-saved", open(path, "rb").read() == b"Xabc\n")

    zzpath = os.path.join(tempfile.mkdtemp(), "zz.txt")
    with open(zzpath, "wb") as handle:
        handle.write(b"abc\n")
    zz = rt.Session(zzpath)
    time.sleep(0.4)
    zz.send(b"iX\x1bZZ")
    time.sleep(0.6)
    zz.drain(0.3)
    check("ZZ-exit", zz.close() == 0)
    check("ZZ-saved", open(zzpath, "rb").read() == b"Xabc\n")

    zqpath = os.path.join(tempfile.mkdtemp(), "zq.txt")
    with open(zqpath, "wb") as handle:
        handle.write(b"abc\n")
    zq = rt.Session(zqpath)
    time.sleep(0.4)
    zq.send(b"iX\x1bZQ")
    time.sleep(0.6)
    zq.drain(0.3)
    check("ZQ-exit", zq.close() == 0)
    check("ZQ-discards", open(zqpath, "rb").read() == b"abc\n")
    test_write_quit()
    test_clean_exit_does_not_write()
    test_unnamed_write_all()
    test_invalid_ex_arguments_preserve_unsaved_buffer()
    test_working_directory_commands()
    print(f"{checks - len(failures)}/{checks} command alias checks passed")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
