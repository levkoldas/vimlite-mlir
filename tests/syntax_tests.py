#!/usr/bin/env python3
"""PTY tests for Tree-sitter-driven live syntax highlighting."""

import os
import shutil
import sys
import tempfile
import time
from ctypes.util import find_library
from pathlib import Path

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run_tests as rt

failures = []
checks_run = 0


def open_and_capture(data, suffix=".c"):
    with tempfile.TemporaryDirectory() as directory:
        path = os.path.join(directory, "x" + suffix)
        with open(path, "wb") as handle:
            handle.write(data)
        session = rt.Session(path)
        try:
            session.drain(0.5)
            return bytes(session.output)
        finally:
            session.send(b":qa!\r")
            session.close()


def check(name, cond):
    global checks_run
    checks_run += 1
    if not cond:
        failures.append(name)
        print("FAIL", name)


def wait_for(session, needle, timeout=3.0):
    deadline = time.monotonic() + timeout
    while needle not in session.output and time.monotonic() < deadline:
        session.drain(0.05)


def test_live_rehighlight():
    with tempfile.TemporaryDirectory() as directory:
        path = os.path.join(directory, "live.c")
        with open(path, "wb") as handle:
            handle.write(b"\n")
        s = rt.Session(path)
        try:
            s.drain(0.3)
            s.output.clear()
            s.send(b'iint f(void) { const char *s = "ok"; return 42; }\x1b')
            wait_for(s, b"\x1b[33m")
            out = bytes(s.output)
            check("live-edit-type-cyan", b"\x1b[36m" in out)
            check("live-edit-keyword-blue", b"\x1b[34m" in out)
            check("live-edit-string-green", b"\x1b[32m" in out)
            check("live-edit-number-yellow", b"\x1b[33m" in out)
            check("live-edit-function-magenta", b"\x1b[35m" in out)
        finally:
            s.send(b":qa!\r")
            s.close()


def test_over_one_mib():
    with tempfile.TemporaryDirectory() as directory:
        path = os.path.join(directory, "big.c")
        # Build a >1.2 MiB C file with highlighted code at both top and bottom.
        padding = b"// " + (b"x" * 60) + b"\n"
        data = b"int top_var = 1;\n" + padding * 20000 + b'const char *bottom = "end";\n'
        assert len(data) > 1024 * 1024
        with open(path, "wb") as handle:
            handle.write(data)
        s = rt.Session(path)
        try:
            wait_for(s, b"\x1b[36m", timeout=4.0)
            top_out = bytes(s.output)
            check("over-1mib-top-highlighted", b"\x1b[36m" in top_out)
            s.output.clear()
            s.send(b"G")
            wait_for(s, b"bottom", timeout=4.0)
            s.drain(0.3)
            bot_out = bytes(s.output)
            check("over-1mib-bottom-highlighted",
                  b"bottom" in bot_out and b"\x1b[32m" in bot_out and b"\x1b[36m" in bot_out)
        finally:
            s.send(b":qa!\r")
            s.close()


def test_tall_inactive_pane():
    with tempfile.TemporaryDirectory() as directory:
        path = Path(directory) / "panes.c"
        marker = b'"tall pane syntax"'
        # Line 19 only fits in the full-height pane. The preceding long
        # lines put it well beyond the shorter pane's byte-range padding.
        padding = b"// " + b"x" * 3000 + b"\n"
        path.write_bytes(padding * 18 + b"const char *name = " + marker + b";\n")
        session = rt.Session(str(path), rows=24, cols=100)
        try:
            session.send(b":vsplit\r:split\ri")
            session.output.clear()
            # Edit the shared buffer in the short pane to invalidate syntax
            # spans warmed before the split.
            session.send(b" \x1b")
            wait_for(session, marker)
            check("inactive split highlights all its text rows",
                  b"\x1b[32m" + marker in session.output)
        finally:
            session.send(b":qa!\r")
            session.close()


def test_search_crosses_syntax_spans():
    with tempfile.TemporaryDirectory() as directory:
        path = Path(directory) / "overlap.c"
        path.write_text("int f(void) { return 42; }\n")
        session = rt.Session(str(path))
        try:
            wait_for(session, b"\x1b[34mreturn")
            check("search-overlay-fixture-has-syntax", b"\x1b[34mreturn" in session.output)
            session.output.clear()
            session.send(b":set hlsearch\r/turn 4\r")
            frame = session.output.rsplit(b"\x1b[H", 1)[-1]
            check("search-overlay-crosses-syntax-spans",
                  BLUE + b"re" + DEFAULT_FG + SEARCH_BG + b"turn 4" + DEFAULT_BG + YELLOW + b"2" in frame)
            session.send(b":nohlsearch\r")
            frame = session.output.rsplit(b"\x1b[H", 1)[-1]
            check("search-overlay-restores-syntax", b"\x1b[34mreturn" in frame
                  and b"\x1b[33m42" in frame and b"\x1b[43m" not in frame)
        finally:
            session.send(b":qa!\r")
            session.close()


def test_folded_viewport_boundaries():
    with tempfile.TemporaryDirectory() as directory:
        path = Path(directory) / "fold.c"
        path.write_bytes(b"int top;\nint second;\nint third;\nint fold_start;\n" +
                         b"int hidden;\n" * 512 + b"int after;\nint bottom;\n")
        session = rt.Session(str(path), rows=6, cols=80)
        try:
            cyan_type = CYAN + b"int" + DEFAULT_FG
            session.send(b"4G513zfggzt")
            frame = session.output.rsplit(b"\x1b[H", 1)[-1]
            header_visible = (cyan_type + b" fold_start;" in frame and b"+-- fold" in frame
                              and b"hidden;" not in frame)
            session.send(b"G")
            frame = session.output.rsplit(b"\x1b[H", 1)[-1]
            check("highlighting follows visible lines at both ends of a large closed fold",
                  header_visible and cyan_type + b" after;" in frame)
        finally:
            session.send(b":qa!\r")
            session.close()


def test_reopen_fold_restores_syntax():
    with tempfile.TemporaryDirectory() as directory:
        path = Path(directory) / "fold.c"
        path.write_bytes(b"int top;\n/* header marker\nhidden marker\n"
                         + b"padding bytes\n" * 512 + b"tail marker */\nint after = 42;\n")
        session = rt.Session(str(path), rows=6, cols=80)
        try:
            closed = redraw(session, b"2G514zfzt")
            opened = redraw(session, b"zo")
            check("reopening a large fold highlights newly visible lines inside a comment",
                  GRAY + b"/* header marker" in closed and GRAY + b"tail marker */" in closed
                  and YELLOW + b"42" in closed and b"hidden marker" not in closed
                  and GRAY + b"hidden marker" in opened)
        finally:
            session.send(b":qa!\r")
            session.close()


BLUE = b"\x1b[34m"
GREEN = b"\x1b[32m"
GRAY = b"\x1b[90m"
YELLOW = b"\x1b[33m"
CYAN = b"\x1b[36m"
MAGENTA = b"\x1b[35m"
RESET = b"\x1b[0m"
DEFAULT_FG = b"\x1b[39m"
SEARCH_BG = b"\x1b[43m"
DEFAULT_BG = b"\x1b[49m"


def redraw(session, keys):
    session.output.clear()
    session.send(keys)
    return bytes(session.output).rsplit(b"\x1b[H", 1)[-1]


def test_diagnostic_underline_survives_highlights():
    with tempfile.TemporaryDirectory() as directory:
        path = Path(directory) / "diagnostic.c"
        path.write_bytes(b"int value = 42;\nint ordinary;\n")
        server = Path(__file__).resolve().with_name("fake_lsp_server.py")
        env = {**os.environ, "VIMLITE_LSP_SERVER": str(server)}
        session = rt.Session(str(path), env=env)
        try:
            wait_for(session, b"oops")
            frame = redraw(session, b":set hlsearch\r/value\r")
            first, _, following = frame.partition(b"\n")
            second = following.partition(b"\n")[0]
            underline = b"\x1b[4m"
            diagnostic_text = first.partition(underline)[2].partition(b";")[0]
            check("syntax and search styles retain diagnostic underline through the entire line",
                  diagnostic_text.startswith(CYAN + b"int") and SEARCH_BG + b"value" in diagnostic_text
                  and YELLOW + b"42" in diagnostic_text and RESET not in diagnostic_text
                  and b"\x1b[24m" not in diagnostic_text and b"ordinary;" in second
                  and underline not in second)
        finally:
            session.send(b":qa!\r")
            session.close()


def test_standalone_after_chdir():
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        editor = root / "vimlite"
        shutil.copy2(rt.EDITOR, editor)
        (root / "work").mkdir()
        (root / "work" / "after.c").write_bytes(b"int target;\n")
        original = rt.EDITOR
        rt.EDITOR = str(editor)
        try:
            session = rt.Session()
        finally:
            rt.EDITOR = original
        try:
            frame = redraw(session, f":cd {root / 'work'}\r:e after.c\r")
            check("standalone executable highlights after changing directories", CYAN + b"int" in frame)
        finally:
            session.send(b":qa!\r")
            session.close()


def test_dynamic_grammar():
    candidates = [
        "/usr/lib/libtree-sitter-vim.so",
        "/usr/lib/x86_64-linux-gnu/libtree-sitter-vim.so",
        "/usr/local/lib/libtree-sitter-vim.so",
    ]
    if not any(os.path.exists(c) for c in candidates):
        return
    out = open_and_capture(b'" vim comment\nlet g:x = 42\n', ".vim")
    check("dynamic Vim grammar recognizes comments", GRAY + b'" vim comment' in out)


def test_query_grammar():
    if find_library("tree-sitter-query") is None:
        return
    out = open_and_capture(b"; query comment\n(identifier) @name\n", ".scm")
    check("installed Query grammar recognizes comments", GRAY + b"; query comment" in out)


def test_viewport_inside_multiline_comment():
    with tempfile.TemporaryDirectory() as directory:
        path = Path(directory) / "viewport.c"
        path.write_bytes(b"/* outside viewport\n" + b"padding bytes\n" * 512
                         + b"inside marker\nbottom */\nint after;\n")
        session = rt.Session(str(path), rows=6, cols=80)
        try:
            frame = redraw(session, b"514Gzt")
            check("viewport inside a long comment retains the comment style",
                  b"outside viewport" not in frame and GRAY + b"inside marker" in frame
                  and CYAN + b"int" + DEFAULT_FG + b" after;" in frame)
        finally:
            session.send(b":qa!\r")
            session.close()


def test_markdown_viewport_starts_in_blank_line():
    with tempfile.TemporaryDirectory() as directory:
        path = Path(directory) / "viewport.md"
        path.write_bytes(b"A\n===\n" + b" " * 4096 + b"\nB\n===\n# C\n")
        session = rt.Session(str(path), rows=6, cols=80)
        try:
            # The cached viewport starts in the long trivia gap before B.
            frame = redraw(session, b"4Gzt")
            check("viewport starting in Markdown trivia keeps the following headings",
                  MAGENTA + b"B" in frame and MAGENTA + b"# C" in frame)
        finally:
            session.send(b":qa!\r")
            session.close()


def test_markdown_truncate_code_fence():
    with tempfile.TemporaryDirectory() as directory:
        path = Path(directory) / "fence.md"
        path.write_bytes(b"```\n# Inside\n" + b"plain code\n" * 512 + b"```\n\n# Tail\n")
        session = rt.Session(str(path), rows=6, cols=80)
        try:
            original = redraw(session, b"G")
            truncated = redraw(session, b"3GdGgg")
            restored = redraw(session, b"uG")
            check("truncating and undoing a Markdown fence updates syntax",
                  MAGENTA + b"# Tail" in original and GREEN + b"# Inside" in truncated
                  and b"# Tail" not in truncated and MAGENTA + b"# Tail" in restored)
        finally:
            session.send(b":qa!\r")
            session.close()


def test_c_tokens():
    code = (b"#if defined(FEATURE) && 1\n#elif 0\n#elifdef FLAG\n#elifndef OTHER\n"
            b"#pragma once\n#undef X\n#error problem\n#endif\n"
            b"thread_local _Atomic int count;\nint alignment = _Alignof(int);\n"
            b"unsigned /* note */ long int value;\n")
    out = open_and_capture(code)
    directives = (b"#if", b"defined", b"#elif", b"#elifdef", b"#elifndef", b"#pragma",
                  b"#undef", b"#error")
    check("C directive tokens are blue without coloring their arguments",
          all(BLUE + token + DEFAULT_FG in out for token in directives)
          and BLUE + b"#endif" + RESET in out and YELLOW + b"1" in out and YELLOW + b"0" in out)
    check("C storage, qualifier, and alignment keywords have token-sized styles",
          all(BLUE + token + DEFAULT_FG in out for token in (b"thread_local", b"_Atomic", b"_Alignof"))
          and CYAN + b"int" in out)
    check("C comment inside a sized type keeps its own style",
          CYAN + b"unsigned" + DEFAULT_FG + b" " + GRAY + b"/* note */" + DEFAULT_FG + b" "
          + CYAN + b"long" in out)


def test_c_macro_name_edit():
    with tempfile.TemporaryDirectory() as directory:
        path = Path(directory) / "macro.c"
        path.write_bytes(b"#define APPLY (arg)\n")
        session = rt.Session(str(path))
        try:
            initial = bytes(session.output)
            callable_macro = redraw(session, b"0f(hx")
            object_macro = redraw(session, b"0f(i \x1b")
            check("only the function-like macro name is styled and updates across edits",
                  BLUE + b"#define" + DEFAULT_FG + b" APPLY (arg)" in initial
                  and MAGENTA + b"APPLY" + DEFAULT_FG + b"(arg)" in callable_macro
                  and BLUE + b"#define" + DEFAULT_FG + b" APPLY (arg)" in object_macro)
        finally:
            session.send(b":qa!\r")
            session.close()


def test_incremental_multiline_edits():
    with tempfile.TemporaryDirectory() as directory:
        path = Path(directory) / "incremental.c"
        # Large unchanged prefix with CRLF and multibyte text; local edits
        # relocate the cached spans without changing that prefix.
        path.write_bytes(b"int padding;\n" * 512 + "// π\r\n".encode()
                         + b"int middle = 10;\nint tail = 42;\n")
        session = rt.Session(str(path), rows=6, cols=80)
        try:
            initial = redraw(session, b"514Gzt")
            commented = redraw(session, b"0cc/* open\rint middle = 10; */\x1b")
            check("multiline insertions change the token style and preserve the shifted tail",
                  YELLOW + b"10" in initial and GRAY + b"int middle = 10; */" in commented
                  and YELLOW + b"42" in commented and YELLOW + b"10" not in commented)
            restored = redraw(session, b"u")
            redone = redraw(session, b"\x12")
            check("undo and redo restore syntax after an incremental multiline edit",
                  YELLOW + b"10" in restored and YELLOW + b"42" in restored
                  and GRAY + b"int middle = 10; */" in redone and YELLOW + b"42" in redone)
        finally:
            session.send(b":qa!\r")
            session.close()


def test_incremental_utf8_lookahead():
    # An overline cannot continue an identifier; an undertie can. Undo's
    # byte diff begins at the third byte, inside the shared UTF-8 prefix.
    with tempfile.TemporaryDirectory() as directory:
        path = Path(directory) / "utf8.c"
        path.write_text("void f(void) { return\u203e(42); }\n", encoding="utf-8")
        session = rt.Session(str(path))
        try:
            keyword = BLUE + b"return" + DEFAULT_FG
            call = MAGENTA + "return\u203f".encode() + DEFAULT_FG
            initial = bytes(session.output)
            changed = redraw(session, "021lr\u203f")
            restored = redraw(session, b"u")
            redone = redraw(session, b"\x12")
            check("UTF-8 replacements, undo, and redo invalidate lexical lookahead",
                  keyword in initial and call in changed and keyword in restored and call in redone)
        finally:
            session.send(b":qa!\r")
            session.close()


def test_highlight_cache_across_buffers():
    with tempfile.TemporaryDirectory() as directory:
        first = Path(directory) / "first.c"
        second = Path(directory) / "second.c"
        padding = b"// enough padding to leave the warmed viewport\n" * 128
        first.write_bytes(b"int first_top = 1;\n" + padding + b"int first_bottom = 41;\n")
        second.write_bytes(b"int second_top = 7;\n" + padding
                           + b'char *second_bottom = "second";\n')
        session = rt.Session(str(first), rows=6, cols=80)
        try:
            # G reaches the EOF sentinel in these terminated buffers.
            second_bottom = redraw(session, f":set hidden\r:e {second}\rGk")
            first_bottom = redraw(session, b":buffer 1\rGk")
            edited = redraw(session, b"0f4r9")
            second_again = redraw(session, b":buffer 2\r")
            second_top = redraw(session, b"gg")
            first_again = redraw(session, b":buffer 1\r")
            check("viewport misses and edits keep each buffer's syntax spans independent",
                  GREEN + b'"second"' in second_bottom
                  and YELLOW + b"41" in first_bottom and YELLOW + b"91" in edited
                  and GREEN + b'"second"' in second_again and YELLOW + b"7" in second_top
                  and b"first_bottom" in first_again and YELLOW + b"91" in first_again)
        finally:
            session.send(b":qa!\r")
            session.close()


def test_language_switch():
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        path = root / "initial.lua"
        path.write_bytes(b"local n = 1\n")
        session = rt.Session(str(path))
        try:
            initial = bytes(session.output)
            plain = redraw(session, f":saveas {root / 'plain.txt'}\r")
            lua = redraw(session, f":saveas {root / 'renamed.lua'}\r")
            check("changing a live buffer's suffix reinterprets its syntax",
                  BLUE + b"local" in initial and b"local n = 1" in plain and BLUE + b"local" in lua)
        finally:
            session.send(b":qa!\r")
            session.close()


def test_qualified_function_names():
    for suffix, code, styled, plain in (
        (".c", b"int ((grouped))(int param);\nint (*callback)(int);\n"
         b"int call(void) { return obj.items.invoke(arg) + obj.member; }\n",
         (b"grouped", b"invoke"), (b"param", b"callback", b"items", b"arg", b"member")),
        (".lua", b"local function alpha(arg) return arg end\n"
         b"function obj.items.run(param) return obj.items:invoke(arg) end\n"
         b"local value = obj.items.member\n",
         (b"alpha", b"run", b"invoke"), (b"items", b"param", b"arg", b"member")),
    ):
        frame = open_and_capture(code, suffix)
        check(f"{suffix} qualified calls and declarations style only the callable name",
              all(MAGENTA + token + DEFAULT_FG in frame for token in styled)
              and all(token in frame and MAGENTA + token not in frame for token in plain))


def test_c_attributed_function_edit():
    with tempfile.TemporaryDirectory() as directory:
        path = Path(directory) / "attribute.c"
        path.write_bytes(b"int ( /* gap */\n    transform)(void);\n")
        session = rt.Session(str(path))
        try:
            initial = bytes(session.output)
            attributed = redraw(session, b"2Gf)i [[nodiscard]]\x1b")
            pointer = redraw(session, b"2G^i*\x1b")
            restored = redraw(session, b"u")
            name = MAGENTA + b"transform" + DEFAULT_FG
            check("a C attribute preserves the callable name but does not style a pointer",
                  name in initial and name in attributed and MAGENTA + b"nodiscard" not in attributed
                  and b"*transform" in pointer and name not in pointer and name in restored)
        finally:
            session.send(b":qa!\r")
            session.close()


def test_edit_callable_member():
    with tempfile.TemporaryDirectory() as directory:
        path = Path(directory) / "member.lua"
        path.write_bytes(b"local value = obj.run\n")
        session = rt.Session(str(path))
        try:
            initial = bytes(session.output)
            call = redraw(session, b"A()\x1b")
            field = redraw(session, b"u")
            check("editing a Lua field access into a call updates the member's style",
                  b"obj.run" in initial and MAGENTA + b"run" + DEFAULT_FG + b"()" in call
                  and b"obj.run" in field and MAGENTA + b"run" not in field)
        finally:
            session.send(b":qa!\r")
            session.close()


def test_break_and_shebang():
    lua = open_and_capture(b"#!/usr/bin/env lua\nwhile true do break end\n", ".lua")
    c = open_and_capture(b"void loop(void) { while (1) break; }\n")
    check("Lua and C highlight break without coloring the terminator",
          BLUE + b"break" + DEFAULT_FG + b" " in lua and BLUE + b"break" + DEFAULT_FG + b";" in c)
    check("Lua shebang is a comment that stops before the next line",
          GRAY + b"#!/usr/bin/env lua" + RESET in lua and BLUE + b"while" in lua)


def main():
    rt.EDITOR = os.environ.get("VIMLITE_EDITOR", "./vimlite")
    out = open_and_capture(
        b'int main(void) { const char *s = "hi"; return 0; }\n'
    )
    check("keyword-blue", b"\x1b[34m" in out)
    check("type-cyan", b"\x1b[36m" in out)

    plain = open_and_capture(b"int main(void)\n", ".txt")
    check("unsupported-extension-no-syntax", b"\x1b[36m" not in plain)
    lua = open_and_capture(b"local n = 1\n", ".lua")
    check("lua-keyword-blue", b"\x1b[34m" in lua)
    markdown = open_and_capture(b"# Heading\n", ".md")
    check("markdown-heading-purple", b"\x1b[35m" in markdown)
    long_markdown = open_and_capture(b"# Heading\n", ".markdown")
    check("long-markdown-extension-uses-grammar", b"\x1b[35m" in long_markdown)
    unrelated = open_and_capture(b"# Heading\n", ".xmarkdown")
    check("longer-unsupported-extension-does-not-match-markdown", b"\x1b[35m" not in unrelated)
    larger = open_and_capture(b"int n;\n" + b"\n" * 5000)
    check("c-over-4k", b"\x1b[36m" in larger)

    test_live_rehighlight()
    test_over_one_mib()
    test_tall_inactive_pane()
    test_search_crosses_syntax_spans()
    test_diagnostic_underline_survives_highlights()
    test_viewport_inside_multiline_comment()
    test_markdown_viewport_starts_in_blank_line()
    test_markdown_truncate_code_fence()
    test_c_tokens()
    test_c_macro_name_edit()
    test_incremental_multiline_edits()
    test_incremental_utf8_lookahead()
    test_highlight_cache_across_buffers()
    test_language_switch()
    test_qualified_function_names()
    test_c_attributed_function_edit()
    test_edit_callable_member()
    test_break_and_shebang()
    test_standalone_after_chdir()
    test_folded_viewport_boundaries()
    test_reopen_fold_restores_syntax()
    test_dynamic_grammar()
    test_query_grammar()

    print(f"{checks_run - len(failures)}/{checks_run} syntax checks passed")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
