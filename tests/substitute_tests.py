#!/usr/bin/env python3
"""PTY regressions for :substitute."""

import os
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run_tests as rt


def run(data, command, after=b""):
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "sub.txt")
        rt.write_file(path, data)
        session = rt.Session(path)
        try:
            session.send(b":" + command + b"\r" + after + b":w\r")
        finally:
            rt.finish_quit(session)
        with open(path, "rb") as handle:
            return handle.read()


def test_first_match():
    data = run(b"foo foo\n", b"s/foo/bar/")
    rt.check(data == b"bar foo\n", "first match only")


def test_global_all_lines():
    data = run(b"foo foo\nbar foo\n", b"%s/foo/bar/g")
    rt.check(data == b"bar bar\nbar bar\n", "all matches on all lines")


def test_substitute_requires_exact_command_name():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "sub.txt")
        rt.write_file(path, b"foo\nfoo\nfoo\n")
        s = rt.Session(path, rows=8, cols=90)
        try:
            s.send(b":2\r:substitute/foo/bar/\r")
            s.output.clear()
            s.send(b":1substitute-extra/foo/wrong/\r")
            rt.check(b"Unknown command" in s.output, "ranged substitute accepted a misspelling")
            s.send(b":3substitute/foo/baz/\r:w\r")
            rt.check_file(path, b"foo\nbar\nbaz\n", "substitute used the wrong range")
        finally:
            rt.finish_quit(s)


def test_undo():
    original = b"foo foo\n"
    data = run(original, b"s/foo/bar/", after=b"u")
    rt.check(data == original, "u restores the buffer")


def test_escaped_delimiters_and_final_row():
    data = run(b"a/b\nb", rb"%s/a\/b/x\/y/")
    rt.check(data == b"x/y\nb", "escaped delimiter changes only its match")
    data = run(b"a\nb", b"%s/./long/g")
    rt.check(data == b"long\nlong", "substitution skipped the final unterminated byte")
    data = run(b"a/b\nab\n", rb"%s/a\/b")
    rt.check(data == b"\nab\n", "omitting the replacement should delete the whole pattern")


def test_alternate_delimiters():
    data = run(b"/old#name\n/old#name\n", rb"1substitute#/old\#name#/new\#name#",
               after=b":2&\r")
    rt.check(data == b"/new#name\n/new#name\n", "alternate delimiter broke literal escapes or repeat")
    data = run(b"a/b\n", b"s+/+//+")
    rt.check(data == b"a//b\n", "alternate delimiter did not preserve slashes")


def test_pattern_command_errors_stop_macro():
    original = b"abc\n"
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "macro.txt")
        rt.write_file(path, original)
        session = rt.Session(path)
        try:
            for command, message in (
                (b"g/abc/p", b"Use :g/pattern/d"),
                (b"1g/(/d", b"Invalid pattern"),
                (b"1,9g/abc/d", b"Invalid line range"),
                (b"s/(/X/", b"Invalid pattern"),
                (b"1s/missing/X/", b"pattern not found"),
            ):
                session.send(b"qa:" + command + b"\rxq:e!\r")
                session.output.clear()
                session.send(b"@a")
                rt.check(message in session.output and b"macro played" not in session.output,
                         f"{command!r} did not preserve its error during replay")
                session.send(b":w\r")
                rt.check_file(path, original, f"{command!r} did not stop the macro")
            for command in (b"g/missing/d", b"s/missing/X/e"):
                session.send(b"qa:" + command + b"\rxq:e!\r@a:w\r")
                rt.check_file(path, b"bc\n", f"{command!r} should let replay continue")
                session.send(b"u:w\r")
        finally:
            rt.finish_quit(session)


def test_global_substitute_preserves_cursor_context():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "cursor.txt")
        rt.write_file(path, b"one foo gap foo tail\nmiddle row\none foo tail\n")
        s = rt.Session(path, rows=8, cols=90)
        try:
            s.send(b"8l:%s/foo/longer/g\r")
            rt.cursor_is(s, 1, 12, "cursor on unchanged text between matches")
            s.send(b"u013l:%s/foo/longer/g\r")
            rt.cursor_is(s, 1, 16, "cursor inside the second match")
            s.send(b"u2G0w:%s/foo/longer/g\r")
            rt.cursor_is(s, 2, 8, "cursor on an unchanged row between matches")
        finally:
            rt.finish_quit(s)


def test_multiline_character_edit_preserves_closed_fold():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "fold.txt")
        rt.write_file(path, b"hit\nfold head\nconcealed-one\nconcealed-two\nhit\n")
        s = rt.Session(path, rows=8, cols=90)
        try:
            s.send(b":2\r3zf")
            s.output.clear()
            s.send(b":%s/hit/longer/\r")
            rt.check(b"concealed-one" not in s.output, "substitution opened an unrelated fold")
            s.send(b":w\r")
            rt.check_file(path, b"longer\nfold head\nconcealed-one\nconcealed-two\nlonger\n",
                          "substitution did not cross the closed fold")
        finally:
            rt.finish_quit(s)


def test_scalar_and_nullable_matches():
    original = "界🙂z\n".encode()
    data = run(original, b"s/./X/")
    rt.check(data == "X🙂z\n".encode(), "dot replaced part of a UTF-8 scalar")
    data = run(original, b"s/[^z]/X/g")
    rt.check(data == b"XXz\n", "negated class replaced part of a UTF-8 scalar")
    data = run(original, b"s/(a?)*/_/g")
    rt.check(data == "_界_🙂_z\n".encode(), "empty repeat did not advance by a scalar")
    data = run(b"b\n", rb"s/()\1b/X/")
    rt.check(data == b"X\n", "an empty participating capture failed as a backreference")
    data = run(b"aabb\n", rb"s/(a){2}(b)\2/\2\1/")
    rt.check(data == b"ba\n", "counted copies renumbered captures")
    data = run(b"bb\n", rb"s/(a){0}(b)\2/\2/")
    rt.check(data == b"b\n", "zero copies did not reserve the capture number")
    data = run("界界!\n".encode(), "s/界+/X/".encode())
    rt.check(data == b"X!\n", "plus repeated a UTF-8 byte instead of the literal scalar")
    data = run("🙂🙂!\n".encode(), r"s/\🙂{2}/X/".encode())
    rt.check(data == b"X!\n", "counted repeat did not consume the entire escaped scalar")


def test_character_classes_and_oil_rows():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "classes.txt")
        rt.write_file(path, "7z-a界\n")
        s = rt.Session(path)
        try:
            s.send(rb":s/[a-z]/&/" + b"\r" + rb":s/\d/D/g" + b"\r"
                   + rb":s/\S$/U/" + b"\r:s/[a-]/X/g\r:w\r")
            rt.check_file(path, b"DzXXU\n",
                          "class reuse, trailing dash, and Unicode shorthand")
        finally:
            rt.finish_quit(s)

        folder = os.path.join(tmp, "listing")
        os.mkdir(folder)
        rt.write_file(os.path.join(folder, "keep-me"), b"")
        s = rt.Session(folder)
        try:
            s.output.clear()
            s.send(rb":%s/keep-me/left\rright/" + b"\r")
            rt.check(b"Oil replacements cannot add LF" in s.output,
                     "substitution added Oil rows with no directory-entry origin")
            rt.check(b"keep-me" in s.output, "failed Oil substitution changed its listing")
            s.output.clear()
            s.send(b":s\r")
            rt.check(b"No previous substitute" in s.output, "rejected Oil substitution became repeatable")
            s.output.clear()
            s.send(rb":%s/^keep-me$/left\\rright/" + b"\r")
            rt.check(rb"left\rright" in s.output, "Oil did not substitute escaped backslash as text")
        finally:
            s.send(b":qa!\r")
            rt.check(s.close() == 0, "Oil session did not exit cleanly")


def test_bounded_repeat_does_not_retry_skipped_copies():
    nonmatch = b"a" * 24 + b"\n"
    data = run(nonmatch + b"aab\n", b"%s/^a{0,24}b$/X/")
    rt.check(data == nonmatch + b"X\n",
             "redundant bounded repeat paths exhausted the work limit on a nonmatch")


def test_counted_repeat_relocates_nested_program():
    first = b"ax" * 99 + b"bbc\n"
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "copies.txt")
        rt.write_file(path, first + b"axbbc\naxc\naxc\n")
        s = rt.Session(path)
        try:
            s.send(rb":1s/^(([ab]|x){1,2}){100}c$/<\1:\2>/" + b"\r"
                   + rb":2s/^(([ab]|x)+){2,}c$/<\1:\2>/" + b"\r"
                   + rb":3s/^([ab]|x){0,3}c$/<\1>/" + b"\r"
                   + rb":4s/^([ab]|x){0,}c$/<\1>/" + b"\r:w\r")
            rt.check_file(path, b"<bb:b>\n<b:b>\n<x>\n<x>\n",
                          "counted copies lost branch targets or capture slots")
        finally:
            rt.finish_quit(s)


def test_last_alternative_fits_program_limit():
    long_row = b"a" * (3 * 1024 + 1016) + b"\n"
    data = run(long_row + b"b\n", b"%s/^a{1024}a{1024}a{1024}a{1016}$|^b$/X/")
    rt.check(data == b"X\nX\n", "the final alternative did not fall through at the bytecode limit")


def test_long_greedy_repeat_keeps_depth_for_backtracking():
    nonmatch = b"a" * 3200 + b"c\n"
    data = run(nonmatch + b"a" * 3200 + b"b\n", rb"%s/^a*(a)b$/<\1>/")
    rt.check(data == nonmatch + b"<a>\n",
             "deterministic repeat instructions consumed the backtracking depth")


def test_nested_zero_bytecode_repeats():
    # Only the first nine groups produce capture instructions.
    zero = b"() " + b"()" * 8 + b"(((a{0}){1024}){1024}){1024}"
    data = run(b" b\n", b"s/^" + zero + rb"(b)$/<\1:&>/")
    rt.check(data == b"<: b>\n", "nested zero-width counted copies failed to compile")


def test_backreference_too_long_does_not_exhaust_work():
    long_row = b"a" * 520 + b"\n"
    data = run(long_row + b"aAB\n", rb"%s/^(a+)\1b$/X/i")
    rt.check(data == long_row + b"X\n", "impossible backreferences used up the work limit")


def test_backreference_does_not_split_utf8_scalar():
    protected = b"\xc3!\xc3\xa9\n"
    original = protected + b"\xc3!\xc3\n\xc3\xa9!\xc3\xa9\n"
    data = run(original, rb"%s/^(.)!\1/X/")
    rt.check(data == protected + b"X\nX\n",
             "a backreference matched part of a scalar or missed a complete input unit")


def test_invalid_quantifiers_and_class_ranges():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "invalid.txt")
        rt.write_file(path, b"+ a* 7-a\n")
        s = rt.Session(path)
        try:
            for pattern in (b"+", b"{2}a", b"a**", b"a{2}?", rb"[\d-a]", rb"[a-\d]"):
                s.output.clear()
                s.send(b":s/" + pattern + b"/WRONG/e\r")
                rt.check(b"Invalid pattern" in s.output, f"{pattern!r} was accepted")
            s.send(rb":s/\+/plus/" + b"\r" + rb":s/[\d\-]/X/g" + b"\r:w\r")
            rt.check_file(path, b"plus a* XXa\n", "escaped quantifier or dash stopped being literal")
        finally:
            rt.finish_quit(s)


def test_match_limit_keeps_document_and_history():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "limit.txt")
        original = b"keep\n" + b"a" * 26 + b"\nfoo\n"
        rt.write_file(path, original)
        session = rt.Session(path)
        try:
            session.send(b"i+\x1b")
            for keys in (b"/^(\\+keep|(a|aa)+b)\r", b":%s/^(\\+keep|(a|aa)+b)/X/\r",
                         b":g/^(\\+keep|(a|aa)+b)/d\r", b":v/^(foo|(a|aa)+b)/d\r"):
                session.output.clear()
                session.send(keys)
                rt.check(b"Pattern match limit exceeded" in session.output,
                         f"{keys!r} did not report the regex work limit")
                session.send(b":w\r")
                rt.check_file(path, b"+" + original, "failed regex command partially edited text")
            session.send(b"u:w\r")
            rt.check_file(path, original, "failed command replaced undo history")
            session.output.clear()
            session.send(b"/x{1024}x{1024}x{1024}x{1024}\r")
            rt.check(b"Invalid pattern" in session.output, "oversized bytecode was accepted")
        finally:
            rt.finish_quit(session)


def test_empty_ex_pattern_keeps_normal_search():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "pattern-history.txt")
        rt.write_file(path, b"near\naway one\naway two\nnear\n")
        session = rt.Session(path)
        try:
            session.send(b"/ne.r\r:1s//start/\r:2s/away/done/\r:3s//other/\rggn")
            rt.cursor_is(session, 4, 1, "Ex patterns do not replace the last normal search")
            session.send(b":w\r")
            rt.check_file(path, b"start\ndone one\nother two\nnear\n",
                          "empty Ex patterns prefer the last Ex pattern, then the normal one")
        finally:
            rt.finish_quit(session)


def test_unicode_class_literals_ranges_and_complements():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "classes.txt")
        rt.write_file(path, "ñàèéêë🙂界 \t7a\nñé\nz~é\n")
        s = rt.Session(path)
        try:
            s.send(":1s/[è-ê🙂]/X/g\r:1s/[^ñX\\s]/Y/g\r"
                   ":2s/[\\é]/Q/g\r:3s/[z-é]/Z/g\r:w\r".encode())
            rt.check_file(path, "ñYXXXYXY \tYY\nñQ\nZZZ\n".encode(),
                          "class literals, inclusive ranges, or negation used UTF-8 bytes")
        finally:
            rt.finish_quit(s)


def test_leading_close_bracket_in_classes():
    data = run(b"]|] [[X ^y]z\n", rb"s/([]|[])+/<&>/g")
    rt.check(data == b"<]|]> <[[>X ^y<]>z\n", "a leading ] ended a grouped class early")
    data = run(b"]aZ]\n", rb"s/[^]a]/X/g")
    rt.check(data == b"]aX]\n", "a leading ] ended a negated class early")
    data = run(b"abc]\n", rb"s/[]]/X/g")
    rt.check(data == b"abcX\n", "a singleton ] class did not match")


def test_word_boundaries_at_document_edges():
    data = run(b"one\n!two!\nthree", rb"%s/\b(three|one|two)\b/<&>/g")
    rt.check(data == b"<one>\n!<two>!\n<three>", "word boundaries failed at start, end, or punctuation")
    data = run(b"a\n\nb\n", rb"%s/^\B$/empty/")
    rt.check(data == b"a\nempty\nb\n", "the empty row incorrectly has a word boundary")


def test_substitute_case_override_is_local():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "case.txt")
        rt.write_file(path, b"token TOKEN UPPER upper\n")
        s = rt.Session(path)
        try:
            s.send(b":set ignorecase\r:%s/token/exact/gI\r:%s/token/folded/g\r"
                   b":set noignorecase\r:%s/upper/ci/gi\r:w\r")
            rt.check_file(path, b"exact folded ci ci\n", "case overrides leaked or were ignored")
        finally:
            rt.finish_quit(s)


def test_global_nullable_progress_at_row_edges():
    data = run(b"ab\naba\n\nab", b"%s/a*/X/g")
    rt.check(data == b"Xb\nXbX\nX\nXb", "null hits overlapped a consuming match or a row terminator")
    data = run(b"ab\na\n\nab", b"%s/(a|$)/X/g")
    rt.check(data == b"XbX\nX\nX\nXbX", "search skipped a distinct end-of-line or blank-row hit")


def test_substitute_count_and_error_flags():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "flags.txt")
        rt.write_file(path, b"xfoo foo\nfoo\n")
        s = rt.Session(path, rows=8, cols=90)
        try:
            s.send(b"xu")
            s.output.clear()
            s.send(b":1s/foo/WRONG/gn 2  \r")
            rt.check(b"3 matches on 2 lines" in s.output, "n did not count all matches and rows")
            s.output.clear()
            s.send(b":%s/missing/WRONG/e\r")
            rt.check(b"pattern not found" not in s.output, "e did not suppress a missing match")
            s.output.clear()
            s.send(b":%s/(/WRONG/e\r")
            rt.check(b"Invalid pattern" in s.output, "e suppressed a malformed pattern")
            s.send(b"\x12:w\r")
            rt.check_file(path, b"foo foo\nfoo\n", "count-only substitution changed text or redo")
            s.send(b":1s/foo/bar/gg  \r:2s/foo/end\r:w\r")
            rt.check_file(path, b"bar foo\nend\n", "g did not toggle or the optional slash was required")
        finally:
            rt.finish_quit(s)


def test_substitute_line_count_starts_at_last_address():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "count.txt")
        rt.write_file(path, b"foo foo\n" * 5 + b"foo foo")
        s = rt.Session(path, rows=8, cols=90)
        try:
            s.send(b":1,2s/foo/bar/g2\r")
            for suffix, error in ((b"0", b"Invalid substitution count"),
                                  (b"2147483648", b"Invalid substitution count"),
                                  (b"2z", b"Unknown command")):
                s.output.clear()
                s.send(b":4s/foo/WRONG/g" + suffix + b"\r")
                rt.check(error in s.output, f"invalid line count {suffix!r} was accepted")
            s.send(b":4&&2\r:6substitute2147483647\r:w\r")
            rt.check_file(path, b"foo foo\n" + b"bar bar\n" * 4 + b"bar foo",
                          "line count did not start at the last address, clip at EOF, or retain history")
        finally:
            rt.finish_quit(s)


def test_substitute_repeat_uses_its_own_history():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "repeat.txt")
        rt.write_file(path, b"foo FOO\nFOO foo\nFOO foo\nFOO foo\nremove\n")
        s = rt.Session(path, rows=8, cols=90)
        try:
            s.output.clear()
            s.send(b":s\r")
            rt.check(b"No previous substitute" in s.output, "bare s did not diagnose missing history")
            s.send(b"/f.o\r:1s//X/gi\r:5g/remove/d\r/FOO\r"
                   b":2s/remove/WRONG/z\r:2&&\r:3substitute\r:4&\r:w\r")
            rt.check_file(path, b"X X\nX X\nFOO X\nFOO X\n",
                          "repeat used the wrong pattern, replacement, range, or flags")
        finally:
            rt.finish_quit(s)


def test_aborted_substitute_keeps_ex_and_repeat_history():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "abort-repeat.txt")
        hard_row = b"a" * 26 + b"\n"
        rt.write_file(path, b"foo FOO\n" + hard_row + b"FOO foo\nFOO foo\nfoo\n")
        s = rt.Session(path, rows=8, cols=90)
        try:
            s.send(b":1s/foo|^(a|aa)+b/ok/gi\r")
            for command, repeat in ((b":%s/^(ok|(a|aa)+b)/WRONG/I\r", b":3&&\r"),
                                    (b":%&&gI\r", b":4&&\r")):
                s.output.clear()
                s.send(command)
                rt.check(b"Pattern match limit exceeded" in s.output, "substitution did not abort")
                s.send(repeat)
            s.send(b":5s//preserved/\r:w\r")
            rt.check_file(path, b"ok ok\n" + hard_row + b"ok ok\nok ok\npreserved\n",
                          "aborted substitution or repeat changed the saved command, flags, or Ex pattern")
        finally:
            rt.finish_quit(s)


def test_unchanged_match_does_not_move_cursor():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "cursor.txt")
        rt.write_file(path, b"long xx foo gap xx\n")
        s = rt.Session(path, rows=8, cols=90)
        try:
            s.send(b"9l:s/(xx|foo)/foo/g\r")
            rt.cursor_is(s, 1, 11, "cursor should stay inside the unchanged match")
            s.send(b":w\r")
            rt.check_file(path, b"long foo foo gap foo\n", "staging lost an unchanged gap")
        finally:
            rt.finish_quit(s)


def test_capture_expansion_across_large_gap():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "gap.txt")
        gap = b"-" * 9000 + b"\n"
        original = b"long xx foo gap\n" + gap + b"foo xx last\n"
        rt.write_file(path, original)
        s = rt.Session(path, rows=8, cols=90)
        try:
            s.send(rb"9l:%s/xx|f(oo)/f\1/g" + b"\r")
            rt.cursor_is(s, 1, 9, "cursor inside the unchanged capture after a shorter match")
            s.send(b":w\r")
            rt.check_file(path, b"long f foo gap\n" + gap + b"foo f last\n",
                          "staging changed bytes between distant expansions")
            s.send(b"u:w\r")
            rt.check_file(path, original, "substitution across the gap was not one undo step")
        finally:
            rt.finish_quit(s)


TESTS = [test_first_match, test_global_all_lines, test_substitute_requires_exact_command_name,
         test_undo, test_escaped_delimiters_and_final_row, test_scalar_and_nullable_matches,
         test_alternate_delimiters, test_pattern_command_errors_stop_macro,
         test_global_substitute_preserves_cursor_context,
         test_multiline_character_edit_preserves_closed_fold,
         test_character_classes_and_oil_rows, test_bounded_repeat_does_not_retry_skipped_copies,
         test_counted_repeat_relocates_nested_program, test_last_alternative_fits_program_limit,
         test_long_greedy_repeat_keeps_depth_for_backtracking, test_nested_zero_bytecode_repeats,
         test_backreference_too_long_does_not_exhaust_work,
         test_backreference_does_not_split_utf8_scalar, test_invalid_quantifiers_and_class_ranges,
         test_unicode_class_literals_ranges_and_complements, test_substitute_case_override_is_local,
         test_leading_close_bracket_in_classes, test_word_boundaries_at_document_edges,
         test_empty_ex_pattern_keeps_normal_search,
         test_match_limit_keeps_document_and_history, test_global_nullable_progress_at_row_edges,
         test_substitute_count_and_error_flags, test_substitute_repeat_uses_its_own_history,
         test_substitute_line_count_starts_at_last_address, test_aborted_substitute_keeps_ex_and_repeat_history,
         test_unchanged_match_does_not_move_cursor, test_capture_expansion_across_large_gap]


def main():
    rt.EDITOR = os.environ.get("VIMLITE_EDITOR", "./vimlite")
    for test in TESTS:
        try:
            test()
            print("ok  ", test.__name__)
        except Exception as error:
            print("FAIL", test.__name__, error)
            rt.failures.append(error)
    print(f"{len(TESTS) - len(rt.failures)}/{len(TESTS)} substitute tests passed")
    return 1 if rt.failures else 0


if __name__ == "__main__":
    sys.exit(main())
