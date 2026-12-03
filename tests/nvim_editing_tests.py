#!/usr/bin/env python3
"""PTY regressions for count-aware motions, operators and find motions."""

import os
import sys
import tempfile
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run_tests as rt


def session_with(data):
    path = os.path.join(tempfile.mkdtemp(), "editing.txt")
    rt.write_file(path, data)
    session = rt.Session(path)
    time.sleep(0.2)
    return session, path


def save(session, path):
    session.send(b":w\r")
    time.sleep(0.35)
    session.drain(0.2)


def test_counts():
    session, path = session_with(b"foo bar foo\n")
    session.send(b"2w")
    time.sleep(0.2)
    rt.cursor_is(session, 1, 9, "2w moves two words")
    rt.finish_quit(session)

    session, path = session_with(b"0\n1\n2\n3\n4\n")
    session.send(b"2j")
    time.sleep(0.2)
    rt.cursor_is(session, 3, 1, "2j moves two lines")
    rt.finish_quit(session)


def test_operators():
    session, path = session_with(b"one two three\n")
    session.send(b"dw")
    save(session, path)
    rt.check_file(path, b"two three\n", "dw deletes a word")
    rt.finish_quit(session)

    session, path = session_with(b"a\nb\nc\nd\ne\nf\n")
    session.send(b"3dd")
    save(session, path)
    rt.check_file(path, b"d\ne\nf\n", "3dd deletes three lines")
    rt.finish_quit(session)

    session, path = session_with(b"foo bar\n")
    session.send(b"ciwX\x1b")
    save(session, path)
    rt.check_file(path, b"X bar\n", "ciw changes inner word")
    rt.finish_quit(session)

def test_find_motions():
    session, path = session_with(b"foo\n")
    session.send(b"fo")
    time.sleep(0.2)
    rt.cursor_is(session, 1, 2, "f finds target")
    session.send(b";")
    time.sleep(0.2)
    rt.cursor_is(session, 1, 3, "semicolon repeats find in same direction")
    session.send(b",")
    time.sleep(0.2)
    rt.cursor_is(session, 1, 2, "comma repeats find in opposite direction")
    rt.finish_quit(session)


def test_scripted_motion_operands():
    session, path = session_with("prefix 💠 rest\nkeep tail   \nabcde\n".encode())
    try:
        session.send(":normal df💠\r")
        mark = len(session.output)
        session.send(b":normal f\r")
        rt.check(b"Incomplete command in replay" in session.output[mark:],
                 "incomplete :normal find took input from the live terminal")
        session.send(b"xj0:normal dg_\r")
        session.send("j0:normal R💠Z\r\x1b")
        save(session, path)
        rt.check_file(path, "rest\n   \n💠Zcde\n".encode(), "scripted character operands and scalar replacement")
    finally:
        rt.finish_quit(session)


def test_scripted_normal_replacement():
    session, path = session_with("é😀R\nxyR\nABCD\nqR\nzR\n".encode())
    try:
        session.send(b":normal r\r")
        rt.check(b"Incomplete command in replay" in session.output,
                 "incomplete :normal replace did not stop at the script boundary")
        session.send(":normal 2r界\rj0qa2rßqj0@a".encode())
        session.send(b"j0qbrqqj0@b")
        save(session, path)
        rt.check_file(path, "界界R\nßßR\nßßCD\nqR\nqR\n".encode(),
                      "scripted replace must read one scalar or a literal q operand")
    finally:
        rt.finish_quit(session)


def test_terminal_event_interrupts_find():
    session, path = session_with(b"tail\n")
    try:
        session.send(b"f\x1b[200~literal-\x1b[201~")
        session.send(b"0f\xc2\x1b[200~more-\x1b[201~")
        save(session, path)
        rt.check_file(path, b"more-literal-tail\n",
                      "find redispatches paste, including after a malformed UTF-8 lead")
    finally:
        rt.finish_quit(session)


def test_paragraph_object():
    original = b"one two\nthree four\n\nfive six\n"
    for keys in (b"yapp", b"vapyggp"):
        s, path = session_with(original)
        try:
            s.send(keys)
            save(s, path)
            rt.check_file(path, b"one two\none two\nthree four\n\nthree four\n\nfive six\n",
                          "around-paragraph put inserts whole lines below the cursor")
        finally:
            rt.finish_quit(s)
    s, path = session_with(original)
    try:
        s.send(b"dip")
        save(s, path)
        rt.check_file(path, b"\nfive six\n",
                      "inner-paragraph delete preserves the blank separator")
    finally:
        rt.finish_quit(s)
    s, path = session_with(original)
    try:
        s.send(b":set expandtab\r:set sw=2\r>ip")
        save(s, path)
        rt.check_file(path, b"  one two\n  three four\n\nfive six\n",
                      "paragraph indentation changes only the selected rows")
    finally:
        rt.finish_quit(s)


def test_regex_search():
    session, path = session_with(b"abc\nazc\n")
    session.send(b"/az.\r")
    time.sleep(0.3)
    rt.cursor_is(session, 2, 1, "regex . matches")
    rt.check(b"match" in bytes(session.output), "regex reports match")
    rt.finish_quit(session)

    session, path = session_with(b"abc\nazc\n")
    session.send(b"/a.c\r")
    time.sleep(0.3)
    rt.cursor_is(session, 2, 1, "regex dot match wraps to next line")
    rt.finish_quit(session)


def test_reverse_regex_search_with_brackets():
    session, _ = session_with("界]a\né]b\nend".encode())
    try:
        session.send(b"G?[]][ab]\\b\r")
        rt.cursor_is(session, 2, 2, "reverse regex finds the closest class match")
        session.send(b"n")
        rt.cursor_is(session, 1, 3, "reverse regex repeat steps across whole UTF-8 scalars")
    finally:
        rt.finish_quit(session)


def test_search_wrap_and_repeat_state():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "search.txt")
        rt.write_file(path, b"token first\naway\nitem token\ntoken last")
        s = rt.Session(path)
        try:
            s.send(b"ggll/to.en\r")
            rt.cursor_is(s, 3, 6, "search initially moves forward")
            s.send(b"\x0f")
            rt.cursor_is(s, 1, 3, "search records where the jump began")
            s.send(b"G$/to.en\r")
            rt.cursor_is(s, 1, 1, "forward regex wraps to the first candidate")
            s.send(b"n")
            rt.cursor_is(s, 3, 6, "repeat moves to the next match")
            s.send(b"?away\x1b")
            rt.cursor_is(s, 3, 6, "cancel leaves the cursor in place")
            s.send(b"n")
            rt.cursor_is(s, 4, 1, "cancel retains the committed direction")
            s.output.clear()
            s.send(b"?token)ignored\r")
            rt.check(b"Invalid pattern" in s.output, "literal fast path accepted an unmatched )")
            s.send(b"n")
            rt.cursor_is(s, 1, 1, "invalid regex did not replace the last pattern")
            s.send(b"#")
            rt.cursor_is(s, 4, 1, "# searches backward")
            s.send(b"n")
            rt.cursor_is(s, 3, 6, "n retains the direction set by #")
        finally:
            rt.finish_quit(s)

    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "overlap.txt")
        rt.write_file(path, b"token first\naway\nend")
        s = rt.Session(path)
        try:
            s.send(b"ll/to.en\r")
            rt.cursor_is(s, 1, 1, "wrapped match may cross the original cursor")
            s.send(b"?token\r")
            rt.check(b"pattern not found" not in s.output,
                     "reverse literal wrap excluded the only match at the cursor")
            s.output.clear()
            s.send(b"jl/aw$\r")
            rt.check(b"pattern not found" in s.output,
                     "wrap boundary was treated as an artificial end of text")
        finally:
            rt.finish_quit(s)


def test_search_without_wrap():
    s, _ = session_with(b"anchor token\nmiddle token\nlast")
    try:
        s.send(b":set nowrapscan\r:set incsearch\rG$")
        s.output.clear()
        s.send(b"/to.en")
        rt.check(b"\x1b[43mtoken" not in s.output, "nowrap preview crossed the end of the file")
        s.send(b"\r")
        rt.cursor_is(s, 3, 4, "nowrap regex search stops at EOF")
        s.send(b"gg0?token\r")
        rt.cursor_is(s, 1, 1, "nowrap reverse search stops at BOF")
        s.send(b"2/token\r2n")
        rt.cursor_is(s, 2, 8, "nowrap counted repeat does not commit partial movement")
        s.send(b":set wrapscan\rn")
        rt.cursor_is(s, 1, 8, "reenabling wrapscan restores wraparound")
    finally:
        rt.finish_quit(s)


def test_byte_find_and_search_at_chunk_boundaries():
    original = "a💠1234qq56789012q\n"
    s, path = session_with(original.encode())
    try:
        # The first 'q' is at byte offset 9; the second is adjacent.
        s.send(b"tq;rA02fqrB/q\rx")
        save(s, path)
        rt.check_file(path, "a💠1234A56789012B\n".encode(),
                      "counted byte scanning respects till endpoints and a final partial chunk")
    finally:
        rt.finish_quit(s)


def test_backward_find_respects_chunk_and_line_boundaries():
    original = "q above\nq💠" + "a" * 20 + "qéqqz\n"
    s, path = session_with(original.encode())
    try:
        # A single repeat skips the adjacent target, but a count can use it.
        # The final miss must not borrow the q on the first line.
        s.send(b"2G$Tq;rR$3FqrX$3FqrZ")
        save(s, path)
        expected = "q above\nX💠" + "a" * 20 + "qéqRZ\n"
        rt.check_file(path, expected.encode(), "backward find loses position across vector chunks")
    finally:
        rt.finish_quit(s)


def test_backward_byte_search_keeps_nearest_match_and_wrap_bounds():
    s, _ = session_with(b"x\n" + b"a" * 31 + b"x\n" + b"a" * 15 + b"xx\nlast\n")
    try:
        s.send(b"G?x\r")
        rt.cursor_is(s, 3, 17, "reverse scan takes the rightmost match in a block")
        for row, column in ((3, 16), (2, 32), (1, 1), (3, 17)):
            s.send(b"n")
            rt.cursor_is(s, row, column, "reverse scan preserves match order across block boundaries")
        s.send(b":set nowrapscan\rgg0n")
        rt.cursor_is(s, 1, 1, "reverse scan does not read before BOF with nowrapscan")
        s.send(b":set wrapscan\rn")
        rt.cursor_is(s, 3, 17, "reverse scan wraps to the last match")
    finally:
        rt.finish_quit(s)


def test_folded_single_byte_search_keeps_order_and_punctuation():
    data = b"q\n@" + b"-" * 14 + b"Qq" + b"-" * 14 + b"Q`\n"
    s, _ = session_with(data)
    try:
        s.send(b":set ignorecase\r2G$?q\r")
        rt.cursor_is(s, 2, 32, "reverse ignorecase search takes the rightmost letter")
        s.send(b"2n")
        rt.cursor_is(s, 2, 16, "counted reverse search includes both cases in order")
        s.send(b"N")
        rt.cursor_is(s, 2, 17, "forward repeat also includes both cases")
        s.send(b":set noignorecase\r2G$?q\r")
        rt.cursor_is(s, 2, 17, "disabling ignorecase reuses the exact-byte lookup")
        s.send(b":set ignorecase\r2G0/@\r")
        rt.cursor_is(s, 2, 1, "case folding does not conflate @ with backtick")
    finally:
        rt.finish_quit(s)


def test_empty_prompt_backspace_cancels_only_command_and_search():
    s, path = session_with(b"first\nlast\n")
    try:
        for prompt in (b":", b"/", b"?"):
            s.send(b"gg" + prompt + b"\x7f2G")
            rt.cursor_is(s, 2, 1, "backspace on an empty prompt returns to Normal mode")
        s.send(b"gg/x\x08last\r")
        rt.cursor_is(s, 2, 1, "deleting the last prompt byte does not cancel the prompt")
        s.send(b"gg0\x16jI\x7fQ\r")
        save(s, path)
        rt.check_file(path, b"Qfirst\nQlast\n", "empty backspace preserves block insert")
    finally:
        rt.finish_quit(s)


def test_search_malformed_bytes_do_not_split_scalars():
    s, path = session_with(b"anchor\n\xc3\xa9\n\xa9\n\xc3\n")
    try:
        s.send(b"/\x1b[200~\xa9\x1b[201~\r")
        rt.cursor_is(s, 3, 1, "literal search ignores continuation bytes in valid text")
        s.send(b"G?\x1b[200~\xc3\x1b[201~\r")
        rt.cursor_is(s, 4, 1, "reverse literal search ignores incomplete scalar prefixes")
        s.send(b"gg/\x1b[200~(\xc3)\x1b[201~\r")
        rt.cursor_is(s, 4, 1, "regex matches a malformed lead only as a standalone byte")
        s.send(b"x:w\r")
        rt.check_file(path, b"anchor\n\xc3\xa9\n\xa9\n\n", "search left valid UTF-8 intact")
    finally:
        rt.finish_quit(s)


def test_keyword_and_substring_search():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "word-search.txt")
        rt.write_file(path, b"token first\npretoken\nitem token\ntokenized\nTOKEN last\n")
        s = rt.Session(path)
        try:
            s.send(b":set ignorecase\rggll*")
            rt.cursor_is(s, 3, 6, "* skips a containing keyword and the current word")
            s.send(b"n")
            rt.cursor_is(s, 5, 1, "keyword repeat retains case-insensitive matching")
            s.send(b"ll#")
            rt.cursor_is(s, 3, 6, "# starts before the current keyword, not inside it")
            s.send(b"g#")
            rt.cursor_is(s, 2, 4, "g# can match inside a larger keyword")
            s.send(b"ggg*")
            rt.cursor_is(s, 2, 4, "g* searches forward for a substring")
            s.send(b"3G04l*")
            rt.cursor_is(s, 5, 1, "* on whitespace uses the next keyword on the line")
            s.send(b"\x0f")
            rt.cursor_is(s, 3, 5, "jump history remembers the actual cursor before *")
        finally:
            rt.finish_quit(s)


def test_literal_preview_isolated_from_last_search():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "literal-preview.txt")
        rt.write_file(path, b"near first\nOTHER first\nnear middle\nOther second\nnear last\n")
        s = rt.Session(path)
        highlight = b"\x1b[43m"
        try:
            s.send(b"/near\rG:set incsearch\r:set ignorecase\r")
            s.output.clear()
            s.send(b"2?other")
            rt.check(highlight + b"OTHER\x1b[49m first" in s.output,
                     "backward counted preview ignored the literal case mode or count")
            s.send(b"\x1b")
            s.send(b"n")
            rt.cursor_is(s, 1, 1, "canceled literal preview did not replace the last search")
            s.output.clear()
            s.send(b"/other")
            rt.check(highlight + b"OTHER\x1b[49m first" in s.output,
                     "forward literal preview did not select the next match")
            s.send(b"\r")
            rt.cursor_is(s, 2, 1, "committed search lands on the literal preview")
        finally:
            rt.finish_quit(s)


def test_counted_search_preview_and_repeats():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "counted-search.txt")
        rt.write_file(path, b"near first\naway\nnear second\nnear third")
        s = rt.Session(path)
        try:
            s.send(b":set incsearch\r")
            s.output.clear()
            s.send(b"2/ne.r")
            rt.check(b"\x1b[43mnear\x1b[49m third" in s.output,
                     "counted preview did not highlight the second match")
            s.send(b"\r")
            rt.cursor_is(s, 4, 1, "counted regex search")
            s.send(b"\x0f")
            rt.cursor_is(s, 1, 1, "counted search recorded a single jump")
            s.send(b"/near\r2n")
            rt.cursor_is(s, 1, 1, "literal repeat count wraps to the first match")
            s.send(b"2N")
            rt.cursor_is(s, 3, 1, "counted reverse repeat")
            s.send(b"n")
            rt.cursor_is(s, 4, 1, "reverse repeat did not change the saved direction")
            s.send(b"999999999999999998n")
            rt.cursor_is(s, 3, 1, "large repeat count skips whole search cycles")
            s.send(b"?ne.r\r")
            rt.cursor_is(s, 1, 1, "Enter commits a search typed in the same input batch")
        finally:
            rt.finish_quit(s)


def test_search_preview_and_regex_highlight():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "highlight.txt")
        rt.write_file(path, b"near first\naway\nnear last")
        s = rt.Session(path)
        highlight = b"\x1b[43m"
        try:
            s.send(b":set incsearch\r")
            s.output.clear()
            s.send(b"/\x1b[200~ne.r\x1b[201~")
            rt.check(highlight + b"near" in s.output and s.output.count(highlight) == 1,
                     "pasted pattern did not preview exactly one match")
            rt.check(highlight + b"near\x1b[49m last" in s.output,
                     "preview did not select the same match as Enter")
            s.send(b"\r")
            rt.cursor_is(s, 3, 1, "forward preview commits the highlighted match")
            s.output.clear()
            s.send(b"?ne.r")
            rt.check(highlight + b"near\x1b[49m first" in s.output,
                     "backward preview selected the wrong match")
            s.output.clear()
            s.send(b"\x1b")
            rt.check(highlight not in s.output, "incsearch styled normal-mode text")
            s.send(b":set hlsearch\r")
            s.output.clear()
            s.send(b":2s/away/other/\r")
            rt.check(s.output.count(highlight) == 2 and highlight + b"other" not in s.output,
                     "substitute's compiled program replaced the search highlighter")
            s.output.clear()
            s.send(b":noh\r")
            rt.check(highlight not in s.output, ":noh failed to suppress highlighting")
            s.output.clear()
            s.send(b"n")
            rt.check(s.output.count(highlight) == 2, "n did not restore highlighting")
        finally:
            s.send(b":qa!\r")
            rt.check(s.close() == 0, "highlight session did not exit cleanly")


def test_incremental_search_extends_draft():
    s, _ = session_with("needle.a\nnear.界!\nnear界!\nnear".encode())
    try:
        s.send(b":set incsearch\r")
        s.output.clear()
        s.send(b"/ne.r\x0c\x0c")
        rt.check("/ne.r\\.界".encode() in s.output,
                 "Ctrl-L did not escape a regexp metacharacter and add a complete Unicode scalar")
        s.send(b"\r")
        rt.cursor_is(s, 2, 1, "Enter did not commit the extended search")
        s.send(b"$?near\x0c\x0c\x1b")
        rt.cursor_is(s, 2, 8, "cancelling extension changed the cursor")
        s.send(b"n")
        rt.cursor_is(s, 2, 1, "cancelling extension replaced the committed pattern")
        for keys, draft in ((b"G$?near$", b"?near$"), (b"gg/absent", b"/absent")):
            s.send(keys)
            s.output.clear()
            s.send(b"\x0c")
            rt.check(draft + b"\x1b" in s.output, "Ctrl-L changed an unextendable draft")
            s.send(b"\x1b")
        s.output.clear()
        s.send(b":set noincsearch\rgg/near\x0c")
        rt.check(b"/near\x1b" in s.output, "Ctrl-L extended the draft with incsearch disabled")
    finally:
        s.send(b"\x1b:qa!\r")
        rt.check(s.close() == 0, "search completion session did not exit cleanly")


def test_regex_search_extends_across_nul():
    scalar = "界".encode()
    matching_row = b"near\x00" + scalar + b"\n"
    s, _ = session_with(b"start\n" + matching_row * 2 + b"near\x00!\nnear!\n")
    try:
        s.send(b":set incsearch\r2/ne.r\x0c\x0c\r")
        rt.cursor_is(s, 3, 1, "counted regex extension can include NUL and the next scalar")
        s.send(b"n")
        rt.cursor_is(s, 2, 1, "the extended regex skips both shorter matches and wraps")
        s.send(b"N")
        rt.cursor_is(s, 3, 1, "reverse repeat finds the same extended regex")
        s.send(b"gg/\x1b[200~([\x00]|!)" + scalar + b"\x1b[201~\r")
        rt.cursor_is(s, 2, 5, "a NUL class member survives group and alternation parsing")
    finally:
        rt.finish_quit(s)


def test_literal_highlight_tracks_document_changes():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "literal-highlight.txt")
        rt.write_file(path, b"near first\naway\nNEAR last")
        s = rt.Session(path)
        highlight = b"\x1b[43m"
        try:
            s.send(b":set hlsearch\r:set ignorecase\r")
            s.output.clear()
            s.send(b"/near\r")
            rt.check(highlight + b"near" in s.output and highlight + b"NEAR" in s.output,
                     "plain hlsearch only highlighted the accepted match")
            s.output.clear()
            s.send(b":3s/NEAR/other/\r")
            rt.check(highlight + b"near" in s.output and highlight + b"othe" not in s.output,
                     "plain hlsearch kept stale match offsets after a replacement")
        finally:
            s.send(b":qa!\r")
            rt.check(s.close() == 0, "literal highlight session did not exit cleanly")


def test_offscreen_counted_search_preview_restores_view():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "offscreen.txt")
        rt.write_file(path, b"original top\nfiller\nfiller\nanchor text\nneedle first\n"
                      + b"filler\n" * 16 + b"x" * 96 + b"NEEDLE\n")
        s = rt.Session(path, rows=8, cols=32)
        try:
            s.send(b":set incsearch\r:set ignorecase\r4G4l")
            s.output.clear()
            s.send(b"2/needle")
            rt.check(b"\x1b[43mNEEDLE" in s.output,
                     "counted preview did not reveal the offscreen match and its columns")
            s.output.clear()
            s.send(b"\x1b")
            rt.check(b"original top" in s.output, "cancel did not restore the top visible row")
            rt.cursor_is(s, 4, 5, "cancel restores the original cursor and viewport")
        finally:
            s.send(b"\x1b:qa!\r")
            rt.check(s.close() == 0, "offscreen search session did not exit cleanly")


def test_search_prompt_preview_isolated_to_split_buffer():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "left.txt")
        other = os.path.join(tmp, "right.txt")
        rt.write_file(path, b"aaaa\nbbbb\n")
        rt.write_file(other, b"xxxx\nyyyy\n" + b"filler\n" * 32 + b"x" * 96 + b"zzzz\n")
        s = rt.Session(path)
        highlight = b"\x1b[43m"
        try:
            s.send(f":set incsearch\r:vsplit {other}\r")
            s.output.clear()
            s.send(b"?yyyy")
            rt.check(b"?yyyy" in s.output, "split prompt showed the previous search direction")
            rt.check(highlight + b"yyyy" in s.output and highlight + b"bbbb" not in s.output,
                     "incsearch applied the preview span to another buffer")
            s.send(b"\x1b")
            s.output.clear()
            s.send(b"?z.zz")
            rt.check(highlight + b"zzzz" in s.output and b"aaaa" in s.output,
                     "backward regex preview did not scroll only the active pane")
            s.output.clear()
            s.send(b"\x1b")
            rt.check(b"xxxx" in s.output, "split search cancel left the preview viewport saved")
        finally:
            s.send(b"\x1b:qa!\r")
            rt.check(s.close() == 0, "split search session did not exit cleanly")


def test_regex_alternation_after_program_growth():
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "alternation.txt")
        rt.write_file(path, b"start\nneedle\nend nn")
        s = rt.Session(path)
        try:
            long_branch = b"x" * 200
            s.send(b"/(absent|missing|" + long_branch + b"|needle)\\b\r")
            rt.cursor_is(s, 2, 1, "nested fourth branch survives bytecode growth")
            s.send(b"gg")
            s.output.clear()
            s.send(b"/x{18446744073709551616}\r")
            rt.check(b"Invalid pattern" in s.output, "repeat limit wrapped around")
            s.output.clear()
            s.send(b"/((n)x|n)\\2\r")
            rt.check(b"pattern not found" in s.output,
                     "a failed alternative leaked a capture to its sibling")
        finally:
            rt.finish_quit(s)


TESTS = [test_counts, test_operators, test_find_motions,
         test_scripted_motion_operands, test_terminal_event_interrupts_find,
         test_scripted_normal_replacement,
         test_paragraph_object, test_regex_search, test_search_wrap_and_repeat_state,
         test_reverse_regex_search_with_brackets,
         test_search_without_wrap, test_byte_find_and_search_at_chunk_boundaries,
         test_backward_find_respects_chunk_and_line_boundaries,
         test_backward_byte_search_keeps_nearest_match_and_wrap_bounds,
         test_folded_single_byte_search_keeps_order_and_punctuation,
         test_empty_prompt_backspace_cancels_only_command_and_search,
         test_search_malformed_bytes_do_not_split_scalars,
         test_keyword_and_substring_search, test_literal_preview_isolated_from_last_search,
         test_counted_search_preview_and_repeats, test_search_preview_and_regex_highlight,
         test_incremental_search_extends_draft, test_regex_search_extends_across_nul,
         test_offscreen_counted_search_preview_restores_view,
         test_literal_highlight_tracks_document_changes, test_search_prompt_preview_isolated_to_split_buffer,
         test_regex_alternation_after_program_growth]


def main():
    rt.EDITOR = os.environ.get("VIMLITE_EDITOR", "./vimlite")
    for test in TESTS:
        try:
            test()
            print("ok  ", test.__name__)
        except Exception as error:
            print("FAIL", test.__name__, error)
            rt.failures.append(error)
    print(f"{len(TESTS) - len(rt.failures)}/{len(TESTS)} native editing tests passed")
    return 1 if rt.failures else 0


if __name__ == "__main__":
    sys.exit(main())
