#!/usr/bin/env python3
"""Regression tests for named macro recording and playback."""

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


def session_for(data):
    path = os.path.join(tempfile.mkdtemp(), "macro.txt")
    with open(path, "wb") as handle:
        handle.write(data)
    s = rt.Session(path)
    time.sleep(0.4)
    s.drain(0.3)
    return s, path


def save_and_read(s, path):
    s.send(b":w\r")
    time.sleep(0.3)
    s.drain(0.3)
    s.close()
    with open(path, "rb") as handle:
        return handle.read()


def check_empty_macro_playback():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "macro.txt")
        rt.write_file(path, b"abc\ndef\n")
        session = rt.Session(path)
        try:
            session.send(b"qa@b0xqj0")
            session.output.clear()
            session.send(b"2@a")
            check("missing-nested-macro-aborts-the-counted-parent",
                  b"macro register is empty" in session.output and
                  b"macro played" not in session.output)
            session.send(b"qbA!\x1bq0@@:w\r")
            with open(path, "rb") as handle:
                check("parent-macro-replays-once-the-missing-register-is-recorded",
                      handle.read() == b"bc\nef!!\n")
        finally:
            rt.finish_quit(session)


def check_failed_file_commands_stop_replay():
    with tempfile.TemporaryDirectory() as tmp:
        source = os.path.join(tmp, "source.txt")
        broken = os.path.join(tmp, "broken.txt")
        export = os.path.join(tmp, "occupied.txt")
        initial = b"first\nsecond\nthird\n"
        for command, message, dirty, changed in (
            (f":e {broken}".encode(), b"Could not open file", False, False),
            (b":e", b"No write since last change", True, False),
            (f":e {broken}".encode(), b"No write since last change", True, False),
            (b":e!", b"Could not open file", True, True),
            (b":saveas", b"No file name", False, False),
            (f":saveas {export}".encode(), b"File exists", False, False),
            (b":w", b"File changed on disk", True, True),
            (b":wq", b"File changed on disk", True, True),
            (b":x", b"File changed on disk", True, True),
            (b"ZZ", b"File changed on disk", True, True),
            (b":wall", b"Could not write all buffers", True, True),
            (b":wqall", b"Could not write all buffers", True, True),
        ):
            rt.write_file(source, initial)
            rt.write_file(export, b"keep\n")
            if not os.path.lexists(broken):
                os.symlink("broken.txt", broken)
            session = rt.Session(source, rows=8, cols=76)
            try:
                if dirty:
                    session.send(b"i+\x1b")
                if changed:
                    os.unlink(source)
                keys = command + (b"\r" if command.startswith(b":") else b"")
                session.send(b"qa" + keys + b"jqgg")
                session.output.clear()
                session.send(b"@a")
                check(f"failed file command stops playback: {command!r}",
                      message in session.output and session.cursor() == (1, 1)
                      and b"macro played" not in session.output)
                rt.check_file(export, b"keep\n", "failed save-as changed the destination")
            finally:
                rt.finish_quit(session)


def check_oil_write_replay_reaches_confirmation():
    with tempfile.TemporaryDirectory() as tmp:
        source = os.path.join(tmp, "source.txt")
        directory = os.path.join(tmp, "listing")
        os.mkdir(directory)
        rt.write_file(source, b"first\nsecond\n")
        rt.write_file(os.path.join(directory, "existing"), b"keep")
        session = rt.Session(source, rows=12, cols=80)
        try:
            session.send(b"qa:w\ryyqgg@a")
            check("successful-write-continues-macro",
                  b"macro played" in session.output and session.cursor() == (1, 1))
            session.send(f":Oil {directory}\rGoadded.txt\x1b")
            session.send(b"@a")
            rt.check_file(os.path.join(directory, "added.txt"), b"",
                          "Oil write replay stopped before confirming its plan")
        finally:
            rt.finish_quit(session)


def main():
    rt.EDITOR = os.environ.get("VIMLITE_EDITOR", "./vimlite")
    check_empty_macro_playback()
    check_failed_file_commands_stop_replay()
    check_oil_write_replay_reaches_confirmation()

    s, p = session_for(b"one\ntwo\nthree\n")
    # Q must NOT start macro recording (legacy Q{reg} removed; Vim q{reg} is used)
    s.send(b"Qa")
    time.sleep(0.2)
    s.drain(0.2)
    check("Q-does-not-record", b"recording" not in bytes(s.output))
    s.send(b"\x1bgg0")
    time.sleep(0.2)
    s.send(b"qa")
    time.sleep(0.2)
    s.send(b"dd")
    time.sleep(0.2)
    s.drain(0.3)
    check("recording-status", b"recording" in bytes(s.output))
    s.send(b"q")
    time.sleep(0.3)
    s.drain(0.3)
    check("saved-status", b"macro saved" in bytes(s.output))
    s.send(b"@a")
    time.sleep(0.4)
    s.drain(0.3)
    check("played-status", b"macro played" in bytes(s.output))
    check("normal-macro", save_and_read(s, p) == b"three\n")

    # Typing 'q' in insert mode during macro recording must NOT stop recording
    s2, p2 = session_for(b"abc\ndef\nghi\n")
    s2.send(b"qaiqXY\x1bq")
    time.sleep(0.4)
    s2.drain(0.3)
    s2.send(b"j0@a")
    time.sleep(0.4)
    s2.send(b"j0@@")
    time.sleep(0.4)
    s2.drain(0.3)
    check("insert-macro-with-q-and-repeat", save_and_read(s2, p2) == b"qXYabc\nqXYdef\nqXYghi\n")

    emoji = "😀".encode()
    s3, p3 = session_for(b"abcde\nfghij\n")
    s3.send(b"qaR" + emoji + b"\xffX\x1bqj0@a")
    check("macro-preserves-raw-replace-scalars-and-malformed-bytes",
          save_and_read(s3, p3) == emoji + b"\xffXde\n" + emoji + b"\xffXij\n")

    s4, p4 = session_for(b"a\nb\n")
    s4.send(b"qai\xff\x1bqj0@a")
    check("macro-preserves-literal-escape-byte",
          save_and_read(s4, p4) == b"\xffa\n\xffb\n")

    s5, p5 = session_for(b"abc\ndef\nghi\n")
    s5.send(b"qa@bq")
    s5.send(b"qb@aq")
    s5.send(b"qz@zq")
    for reg in (b"a", b"z"):
        mark = len(s5.output)
        s5.send(b"@" + reg)
        check(f"recursive-macro-{reg.decode()}-stops", b"recursive macro stopped" in s5.output[mark:])
    s5.send(b"qci!\x1bqj0qd@cA?\x1bq0@dj0@@")
    check("nested-macro-preserves-outer-register-for-repeat",
          save_and_read(s5, p5) == b"!abc\n!def??\n!ghi?\n")

    nested, path = session_for(b"a\nb\nc\n")
    nested.send(b"qaA!\x1bqqb@a@@qj0@bj0@@")
    check("nested-repeat-uses-the-child-inside-and-the-parent-outside",
          save_and_read(nested, path) == b"a!\nb!!\nc!!\n")

    limited, path = session_for(b"a\nb\n")
    limited.send(b"qz\x1bqqy100000@zqqx100000@yq")
    mark = len(limited.output)
    limited.send(b"@x")
    check("acyclic-counted-macros-stop-at-the-shared-replay-limit",
          b"macro replay limit reached" in limited.output[mark:])
    limited.send(b"qaA!\x1bqj0@a")
    check("a-new-macro-can-play-after-exhausting-the-replay-limit",
          save_and_read(limited, path) == b"a!\nb!\n")

    limited, path = session_for(b"aXb\n")
    limited.send(b"qzfX0q33334@z")
    # After 33,333 complete repetitions, the last budgeted event is 'f'.
    # Its operand must neither run nor masquerade as a truncated recording.
    replay = limited.output
    check("counted-macro-budget-includes-synchronous-operands",
          b"macro replay limit reached" in replay and
          b"Incomplete command in replay" not in replay and b"macro played" not in replay)
    limited.send(b"x")
    check("operand-replay-limit-does-not-move-the-cursor",
          save_and_read(limited, path) == b"Xb\n")

    s6, p6 = session_for(b"A\nB\n")
    paste = b"\t" + b"x" * 66_000 + b"\xff\r\n"
    keys = b"y" * 700
    s6.send(b":set expandtab\rqai\x1b[200~" + paste + b"\x1b[201~" + keys + b"\x1bq")
    s6.send(b"qAA!\x1bqj0@a")
    prefix = paste.replace(b"\r\n", b"\n") + keys
    check("large-macro-appends-and-replays-paste-as-literal-text",
          save_and_read(s6, p6) == prefix + b"A!\n" + prefix + b"B!\n")

    s7, p7 = session_for(b"abcde\nfghij\nklmno\n")
    partial = b"\xf0\x9fX"
    s7.send(b"qxR" + partial + b"\x1bqj0@xqzqj0@@")
    check("macro-keeps-interrupted-utf8-and-repeat-ignores-unplayed-recordings",
          save_and_read(s7, p7) == partial + b"de\n" + partial + b"ij\n" + partial + b"no\n")

    with tempfile.TemporaryDirectory() as tmp:
        root = os.path.join(tmp, "parent")
        child = os.path.join(root, "child")
        os.makedirs(child)
        open(os.path.join(root, "parent-marker"), "wb").close()
        path = os.path.join(tmp, "original.txt")
        with open(path, "wb") as handle:
            handle.write(b"original-marker\n")
        s = rt.Session(path, rows=14, cols=100)
        try:
            mark = len(s.output)
            s.send(f"qa:e {child}\r-q")
            check("stop-recording-does-not-close-oil",
                  b"parent-marker" in s.output[mark:] and b"macro saved" in s.output[mark:])
            s.send(f":e {path}\r")
            mark = len(s.output)
            s.send(b"@a")
            check("macro-replays-oil-navigation-in-oil-mode",
                  b"parent-marker" in s.output[mark:] and b"macro played" in s.output[mark:])
        finally:
            s.send(b":qa!\r")
            s.close()

    target = "💠"
    s8, p8 = session_for(f"skip {target} (one)\nskip {target} (two)\n".encode())
    s8.send(f"qaf{target}di(j0q@a")
    check("macro-replays-unicode-find-and-operator-object-operands",
          save_and_read(s8, p8) == f"skip {target} ()\nskip {target} ()\n".encode())

    s9, p9 = session_for(b"start q (one)\nstart q (two)\n")
    s9.send(b"qafqvi(dj0q@a")
    check("find-q-is-an-operand-and-visual-object-replays",
          save_and_read(s9, p9) == b"start q ()\nstart q ()\n")

    counted, path = session_for(b"abcdefghijkl\n")
    counted.send(b"qa2x3q2@aqAxq@a")
    check("recording-stop-cancels-count-before-each-repeat-and-append",
          save_and_read(counted, path) == b"kl\n")

    appended, path = session_for(b"one\ntwo\nthree\n")
    appended.send(b'"byyqa"bqqAddq@a"bP')
    check("recording-stop-cancels-register-selection-before-appending",
          save_and_read(appended, path) == b"one\nthree\n")

    focused, path = session_for(b"axbc\n")
    focused.send(b"qaf\x1b[O\x1b[Ixq0@a")
    check("focus-out-cancels-a-recorded-find-without-stealing-its-next-key",
          save_and_read(focused, path) == b"bc\n")

    focused_text, path = session_for(b"a\nb\n")
    focused_text.send("qai\x1b[Ou💠\x1b[200~paste\x1b[201~\x1b[I!\x1bqj0@a")
    check("unfocused-recording-ignores-typed-text-and-paste",
          save_and_read(focused_text, path) == b"!a\n!b\n")

    registers, path = session_for(b"one\ntwo\nthree\n")
    registers.send(b'"byyqaddq"bQ"bP')
    check("Q-does-not-pass-a-selected-register-into-playback",
          save_and_read(registers, path) == b"one\nthree\n")

    broken, path = session_for(b"a\nb\n")
    broken.send(b"qa:normal f\rA!\x1bqj0")
    mark = len(broken.output)
    broken.send(b"2@a")
    replay = broken.output[mark:]
    check("incomplete-nested-stream-reports-error-instead-of-macro-success",
          b"Incomplete command in replay" in replay and b"macro played" not in replay)
    broken.send(b"qb@bq:normal @bx\r")
    check("failed-replays-stop-the-rest-of-their-stream",
          save_and_read(broken, path) == b"a!\nb\n")

    incomplete, path = session_for(b"abc\n")
    incomplete.send(b":normal @\rx:normal q\rx")
    check("incomplete-macro-commands-do-not-consume-live-keys",
          save_and_read(incomplete, path) == b"c\n")

    pending, path = session_for(b"abcdefghi\n")
    for keys in (b"d", b"g", b"3", b'"', b"/pattern", b":command"):
        mark = len(pending.output)
        pending.send(b":normal " + keys + b"\r")
        check(f"incomplete-prefix-is-reported: {keys!r}",
              b"Incomplete command in replay" in pending.output[mark:])
        pending.send(b"x")
    check("incomplete-prefixes-do-not-consume-live-keys",
          save_and_read(pending, path) == b"ghi\n")

    pending, path = session_for(b"one\ntwo\nthree\n")
    pending.send(b'j"byygg:normal 2"b\rdd"bP')
    check("incomplete-normal-clears-the-register-and-its-saved-count",
          save_and_read(pending, path) == b"two\ntwo\nthree\n")

    pending, path = session_for(b"one\ntwo\nthree\n")
    pending.send(b'j"byygg:normal v"bi\ry"bP')
    check("failed-visual-operand-clears-the-register-without-leaving-visual",
          save_and_read(pending, path) == b"two\none\ntwo\nthree\n")

    nested, path = session_for(b"a\nb\n")
    nested.send(b"qa:normal d\ri!\x1bqj0@a")
    check("incomplete-prefix-in-nested-normal-aborts-its-caller",
          save_and_read(nested, path) == b"!a\nb\n")

    raw, path = session_for(b"one\ntwo\n")
    raw.send(b":normal \xfe\rj0:normal g" + target.encode() + b"gx\r")
    check("normal-keeps-raw-text-distinct-from-logical-command-keys",
          save_and_read(raw, path) == b"ne\ntwo\n")

    first = b"oken first\ntoken second\nlast\n"
    second = b"token first\noken second\nlast\n"
    for search, position, expected in (
        (b"/token\r", b"G0", second), (b"n", b"G0", second),
        (b"N", b"gg", first), (b"/[\r", b"G0", first),
    ):
        session, path = session_for(b"token first\ntoken second\nlast\n")
        try:
            session.send(b":set nowrapscan\r/token\rggqz" + search + b"xq" + position)
            session.output.clear()
            session.send(b"@z")
            message = b"Invalid pattern" if search == b"/[\r" else b"pattern not found"
            reported_failure = message in session.output and b"macro played" not in session.output
            session.send(b":w\r")
            with open(path, "rb") as handle:
                check(f"failed search stops macro: {search!r}",
                      handle.read() == expected and reported_failure)
        finally:
            rt.finish_quit(session)

    print(f"{checks - len(failures)}/{checks} macro tests passed")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
