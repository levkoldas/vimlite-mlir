#!/usr/bin/env python3
"""Regression tests for command-line and search history navigation."""

import os
import sys
import tempfile
import time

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


def test_prompt_navigation(path):
    rt.write_file(path, b"alpha beta alpha\n")

    s = rt.Session(path)
    time.sleep(0.4)
    s.drain(0.3)
    for command in (b":w " + path.encode() + b"\r", b":e " + path.encode() + b"\r"):
        s.send(command)
        time.sleep(0.4)
        s.drain(0.3)

    s.send(b":pending-draft")
    time.sleep(0.2)
    s.drain(0.3)
    s.output.clear()
    s.send(b"\x10")
    time.sleep(0.3)
    s.drain(0.3)
    check("recall-latest", (b":e " + path.encode()) in bytes(s.output))

    s.output.clear()
    s.send(b"\x10")
    time.sleep(0.3)
    s.drain(0.3)
    check("recall-older", (b":w " + path.encode()) in bytes(s.output))

    s.output.clear()
    s.send(b"\x0e")
    time.sleep(0.3)
    s.drain(0.3)
    check("recall-forward", (b":e " + path.encode()) in bytes(s.output))

    s.output.clear()
    s.send(b"\x0e")
    check("recall-restores-command-draft", b":pending-draft" in s.output)

    s.send(b"\x1b")
    time.sleep(0.2)
    s.drain(0.3)
    for pattern in (b"alpha\r", b"beta\r"):
        s.send(b"/" + pattern)
        time.sleep(0.4)
        s.drain(0.3)

    s.send(b"/")
    time.sleep(0.2)
    s.drain(0.3)
    s.output.clear()
    s.send(b"\x10")
    time.sleep(0.3)
    s.drain(0.3)
    check("search-recall-latest", b"/beta" in bytes(s.output))

    s.output.clear()
    s.send(b"\x10")
    time.sleep(0.3)
    s.drain(0.3)
    check("search-recall-older", b"/alpha" in bytes(s.output))

    s.output.clear()
    s.send(b"\x0e")
    time.sleep(0.3)
    s.drain(0.3)
    check("search-recall-forward", b"/beta" in bytes(s.output))

    s.close()


def test_long_search_history(path):
    stem = b"a" * 4200
    older = stem + b"left"
    newer = stem + b"right"
    rt.write_file(path, b"\n".join((b"start", stem + b"decoy", older, newer, b"")))
    s = rt.Session(path)
    try:
        for pattern in (older, newer):
            s.send(b"/" + pattern[:1] + b"\x1b[200~" + pattern[1:] + b"\x1b[201~\r")

        # The common prefix alone would also match the decoy.
        s.send(b"gg/\x10\r")
        check("search-recall-retains-latest-long-pattern", s.cursor() == (4, 1))

        s.send(b"gg/\x10\x10\r")
        check("search-recall-retains-distinct-long-prefixes", s.cursor() == (3, 1))

        s.send(b"".join(f"/history-short-{i}\r".encode() for i in range(64)))
        s.send(b"/" + newer[:1] + b"\x1b[200~" + newer[1:] + b"\x1b[201~\r")
        s.send(b"gg/\x10\r")
        check("search-recall-reuses-evicted-overflow-slot", s.cursor() == (4, 1))
    finally:
        s.close()


def test_prompt_special_keys(path):
    rt.write_file(path, b"start\nneedle\nend")
    s = rt.Session(path)
    try:
        s.send(b":set nonumber\r:set nonu\x1b[A")
        check("up-recalls-ex-history", b":set nonumber" in s.output.rsplit(b"\x1b[H", 1)[-1])
        s.output.clear()
        s.send(b"\x1b[B")
        check("down-restores-ex-draft", b":set nonu\x1b[" in s.output.rsplit(b"\x1b[H", 1)[-1])
        # Right is not an input byte; it must not corrupt the recalled search.
        s.send(b"\x03/needle\rgg/\x1b[A\x1b[C\r")
        rt.cursor_is(s, 2, 1, "search history ignores unsupported navigation keys")
        s.send(b"gg/end\x1b[A\x1b[B\r")
        rt.cursor_is(s, 3, 1, "down restores a search draft")
        s.send(b"gg/does-not-exist\x03n")
        rt.cursor_is(s, 3, 1, "Ctrl-C cancels search without replacing its pattern")
        s.send(b"gg0\x16jIX\x10\x1b[A\x1b[5~\r:w\r")
        rt.check_file(path, b"Xstart\nXneedle\nend", "visual block input cannot recall an Ex command")
    finally:
        rt.finish_quit(s)


def test_clear_prompt(path):
    rt.write_file(path, b"start\nneedle\nend\n")
    s = rt.Session(path)
    try:
        s.send(":é🚀discard\x15set nonumber\r/é🚀discard\x15needle\r".encode())
        rt.cursor_is(s, 2, 1, "Ctrl-U clears a search draft without leaving its prompt")
        s.send(b"gg/\x10\r")
        rt.cursor_is(s, 2, 1, "search history contains only the replacement draft")
        s.output.clear()
        s.send(b":\x10")
        check("clear-ex-draft-preserves-only-replacement", b":set nonumber" in s.output)
        s.send(b"\x03")
    finally:
        rt.finish_quit(s)


def test_delete_prompt_word(path):
    rt.write_file(path, b"start\nneedle\nend\n")
    s = rt.Session(path)
    try:
        s.send(":set 界é \x17nonumber\r/needle++界é  \x17".encode())
        check("delete-prompt-word-keeps-punctuation",
              b"/needle++\x1b[" in s.output.rsplit(b"\x1b[H", 1)[-1])
        s.send(b"\x17\r")
        rt.cursor_is(s, 2, 1, "Ctrl-W removes the preceding punctuation run")
        s.send(b"/  \x17\x17end\r")
        rt.cursor_is(s, 3, 1, "Ctrl-W handles empty and all-whitespace input")
        s.output.clear()
        s.send(b":\x10")
        check("deleted-command-word-is-not-in-history", b":set nonumber" in s.output)
        s.send(b"\x03")
    finally:
        rt.finish_quit(s)


def test_prefix_history(path):
    rt.write_file(path, "start\néalpha\nbeta\néalpine\nend\n")
    s = rt.Session(path, rows=12, cols=80)
    up, down = b"\x1b[A", b"\x1b[B"
    page_up, page_down = b"\x1b[5~", b"\x1b[6~"

    def prompt(keys, expected):
        s.output.clear()
        s.send(keys)
        screen = s.output.rsplit(b"\x1b[H", 1)[-1]
        rt.check(expected + b"\x1b[" in screen, f"expected {expected!r} at the prompt")

    try:
        s.send(b":set number\r:set wrapscan\r:set nonumber\r:pwd\r")
        prompt(b":set n" + up, b":set nonumber")
        prompt(up, b":set number")
        prompt(up, b":set number")
        prompt(down, b":set nonumber")
        prompt(down, b":set n")
        prompt(b"\x15unseen" + up, b":unseen")
        prompt(page_up, b":pwd")
        prompt(page_down, b":unseen")
        prompt(b"\x10", b":pwd")
        prompt(down, b":unseen")
        prompt(b"\x15set n" + up, b":set nonumber")
        prompt(b"\x7f" + down, b":set nonumbe")
        prompt(up, b":set nonumber")
        prompt(down, b":set nonumbe")
        s.send(b"\x03:wri\r")
        prompt(b":other\x10\t" + down, b":write")
        s.send("\x03/éalpha\r/beta\r/éalpine\r/beta\r".encode())
        prompt("/éal".encode() + up, "/éalpine".encode())
        prompt(up, "/éalpha".encode())
        prompt(down, "/éalpine".encode())
        prompt(down + down, "/éal".encode())
        prompt(page_up, b"/beta")
        prompt(page_down, "/éal".encode())
        s.send(b"\x03")
    finally:
        rt.finish_quit(s)


def test_duplicate_history_wrap(path):
    rt.write_file(path, b"buffer\n")
    s = rt.Session(path, rows=10, cols=80)
    exact_inline = b"history-" + b"x" * 32
    overflow = b"history-" + b"y" * 33

    def recall(count, expected):
        s.output.clear()
        s.send(b"\x10" * count)
        screen = s.output.rsplit(b"\x1b[H", 1)[-1]
        rt.check(expected + b"\x1b[" in screen, f"history had the wrong entry at age {count}")

    try:
        # Wrap the ring once, then promote an entry across the physical end.
        entries = [f"history-{i:02d}".encode() for i in range(71)]
        entries[43], entries[70] = exact_inline, overflow
        s.send(b"".join(b":" + entry + b"\r" for entry in entries) + b":" + exact_inline + b"\r:")
        recall(1, b":" + exact_inline)
        recall(1, b":" + overflow)
        recall(62, b":history-07")
        recall(1, b":history-07")
        s.output.clear()
        s.send(b"\x0e" * 64)
        rt.check(b":\x1b[" in s.output.rsplit(b"\x1b[H", 1)[-1],
                 "the empty draft did not survive ring navigation")
        s.send(b"\x03")
    finally:
        rt.finish_quit(s)


def main():
    rt.EDITOR = os.environ.get("VIMLITE_EDITOR", "./vimlite")
    with tempfile.TemporaryDirectory() as tmp:
        test_prompt_navigation(os.path.join(tmp, "history.txt"))
        test_long_search_history(os.path.join(tmp, "long-history.txt"))
        test_prompt_special_keys(os.path.join(tmp, "special-keys.txt"))
        test_clear_prompt(os.path.join(tmp, "clear-prompt.txt"))
        test_delete_prompt_word(os.path.join(tmp, "delete-word.txt"))
        test_prefix_history(os.path.join(tmp, "prefix-history.txt"))
        test_duplicate_history_wrap(os.path.join(tmp, "history-wrap.txt"))
    print(f"{checks - len(failures)}/{checks} history tests passed")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
