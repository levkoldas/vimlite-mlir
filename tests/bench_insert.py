#!/usr/bin/env python3
"""Repeatable PTY benchmark: cost of typing 1 MiB into an empty document.

Reports child CPU time (user + system) measured with wait4, plus wall time.
The saved file is checked so a dropped keystroke cannot silently produce a
misleading number.  Used to check insert-performance regressions.
"""

import fcntl
import os
import pty
import select
import signal
import struct
import sys
import tempfile
import termios
import time

EDITOR = "./vimlite"
TOTAL = 1024 * 1024
CHUNK = 1024


def pump(master, timeout=0.0):
    """Read and discard whatever the editor has emitted."""
    deadline = time.time() + timeout
    while True:
        ready, _, _ = select.select([master], [], [], 0)
        if not ready:
            if time.time() < deadline:
                time.sleep(0.002)
                continue
            return
        try:
            if not os.read(master, 262144):
                return
        except OSError:
            return


def main():
    global EDITOR
    if len(sys.argv) > 1:
        EDITOR = sys.argv[1]
    fd, path = tempfile.mkstemp(prefix="vimlite-bench-")
    os.close(fd)
    master, slave = pty.openpty()
    fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 100, 200, 0, 0))
    pid = os.fork()
    if pid == 0:
        os.setsid()
        os.dup2(slave, 0)
        os.dup2(slave, 1)
        os.dup2(slave, 2)
        os.close(master)
        os.close(slave)
        os.execv(EDITOR, [EDITOR, path])
    os.close(slave)
    time.sleep(0.25)
    pump(master)

    start = time.time()
    os.write(master, b"i")
    payload = b"x" * CHUNK
    for _ in range(0, TOTAL, CHUNK):
        os.write(master, payload)
        pump(master)
    os.write(master, b"\x1b")
    time.sleep(0.15)
    os.write(master, b":w\r")
    deadline = time.time() + 30
    while time.time() < deadline:
        pump(master, 0.02)
        try:
            if os.path.getsize(path) == TOTAL:
                break
        except OSError:
            pass
    else:
        print("save did not complete", file=sys.stderr)
    os.write(master, b":q!\r")
    deadline = time.time() + 60
    while time.time() < deadline:
        pump(master, 0.02)
        done, status, rusage = os.wait4(pid, os.WNOHANG)
        if done:
            break
        time.sleep(0.01)
    else:
        os.kill(pid, signal.SIGKILL)
        _, status, rusage = os.wait4(pid, 0)
        print("benchmark timed out", file=sys.stderr)
    size = os.path.getsize(path)
    os.unlink(path)
    os.close(master)
    wall = time.time() - start
    cpu = rusage.ru_utime + rusage.ru_stime
    code = os.waitstatus_to_exitcode(status)
    if size != TOTAL:
        print(f"benchmark inserted {size} bytes, expected {TOTAL}", file=sys.stderr)
        return 1
    print(f"exit={code} wall={wall:.3f}s cpu={cpu:.3f}s bytes={size}")
    return 0 if code == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
