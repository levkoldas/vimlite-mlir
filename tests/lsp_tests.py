#!/usr/bin/env python3
"""Deterministic editor LSP tests using the fake server."""

import json
import os
import select
import signal
import sys
import tempfile
import time
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fake_lsp_server as fake
import run_tests as rt

failures = []
checks_run = 0
PROTOCOL_SERVER = "python3 tests/lsp_tests.py --protocol-fixture"


def run(keys, wait=2.5):
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "x.c"
        path.write_bytes(b"int target;\n")
        session = rt.Session(str(path))
        try:
            session.send(keys)
            time.sleep(wait)
            session.drain(0.5)
            return bytes(session.output)
        finally:
            rt.finish_quit(session)


def children(pid):
    task = Path(f"/proc/{pid}/task/{pid}")
    return [int(p) for p in (task / "children").read_text().split()]


def language_server(session):
    deadline = time.monotonic() + 2
    while time.monotonic() < deadline:
        for pid in children(session.pid):
            try:
                argv = Path(f"/proc/{pid}/cmdline").read_bytes().split(b"\0")
            except FileNotFoundError:
                continue
            if any(arg.endswith(b"/fake_lsp_server.py") for arg in argv):
                return pid
        session.drain(0.03)
    raise AssertionError("could not find the editor's direct language server")


def shutdown_stalled_server(sig):
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "stalled.c"
        path.write_bytes(b"int target;\n")
        os.environ["VIMLITE_TEST_STALL_INITIALIZE"] = "1"
        try:
            session = rt.Session(str(path))
        finally:
            del os.environ["VIMLITE_TEST_STALL_INITIALIZE"]
        closed = False
        fds = []
        try:
            pid = language_server(session)
            pids = [pid, *children(pid)]
            assert len(pids) == 1, "expected only the direct language server"
            for child in pids:
                fds.append(os.pidfd_open(child))
            os.kill(session.pid, sig)
            session.drain(0.3)
            exit_status = session.close()
            closed = True
            all_exited = all(select.select([fd], [], [], 2)[0] for fd in fds)
            check(f"{sig.name} stops editor and its direct language server",
                  exit_status == (143 if sig == signal.SIGTERM else -sig) and all_exited)
        finally:
            if not closed:
                session.close()
            for fd in reversed(fds):
                if not select.select([fd], [], [], 0)[0]:
                    signal.pidfd_send_signal(fd, signal.SIGKILL)
                os.close(fd)


def sync_large_startup_document():
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "large.c"
        gate = Path(tmp) / "initialize"
        received = Path(tmp) / "did-open"
        text = b"int target;\n" + b"".join(
            f"// line {i:05d}: {'0123456789' * 7}\n".encode() for i in range(16000)
        ) + b"// embedded controls \x00\x1b at end of document\n"
        path.write_bytes(text)
        os.mkfifo(gate)
        gate_fd = os.open(gate, os.O_RDWR | os.O_CLOEXEC)
        try:
            os.environ["VIMLITE_TEST_INITIALIZE_GATE"] = str(gate)
            os.environ["VIMLITE_TEST_DID_OPEN_PATH"] = str(received)
            try:
                session = rt.Session(str(path))
            finally:
                del os.environ["VIMLITE_TEST_INITIALIZE_GATE"]
                del os.environ["VIMLITE_TEST_DID_OPEN_PATH"]
            try:
                session.send(b"l")
                cursor = [(b"1", b"2")]
                deadline = time.monotonic() + 2.0
                while time.monotonic() < deadline and rt.CURSOR_RE.findall(session.output)[-1:] != cursor:
                    session.drain(0.1)
                check("startup handles input while LSP initialization is blocked",
                      rt.CURSOR_RE.findall(session.output)[-1:] == cursor)
                os.write(gate_fd, b"1")
                deadline = time.monotonic() + 3.0
                while time.monotonic() < deadline and not received.exists():
                    session.drain(0.1)
                check("delayed LSP receives the entire startup document without a request",
                      received.exists() and received.read_bytes() == text)
                session.send(b"K")
                deadline = time.monotonic() + 4.0
                while time.monotonic() < deadline and b"hover-ok" not in session.output:
                    session.drain(0.1)
                check("LSP responds to hover after large startup sync",
                      b"hover-ok" in session.output)
            finally:
                session.send(b":q!\r")
                session.close()
        finally:
            os.close(gate_fd)

def transport_recovers_after_timeout():
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "recover.c"
        path.write_bytes(b"int target;\n")
        stalled = Path(tmp) / "first-hover"
        os.environ["VIMLITE_TEST_STALL_FIRST_HOVER"] = str(stalled)
        os.environ["VIMLITE_TEST_LONG_DIAGNOSTIC"] = "1"
        try:
            session = rt.Session(str(path))
            try:
                first = language_server(session)
                session.send(b"K")
                deadline = time.monotonic() + 6.0
                while time.monotonic() < deadline and b"LSP: request timed out" not in session.output:
                    session.drain(0.1)
                check("a stalled hover times out and reaps its server",
                      stalled.exists() and b"LSP: request timed out" in session.output
                      and not Path(f"/proc/{first}").exists())
                session.output.clear()
                session.send(b"K")
                deadline = time.monotonic() + 4.0
                while time.monotonic() < deadline and b"hover-ok" not in session.output:
                    session.drain(0.1)
                check("a restarted server returns its hover after a multi-read diagnostic",
                      b"hover-ok" in session.output)
            finally:
                session.send(b":qa!\r")
                session.close()
        finally:
            del os.environ["VIMLITE_TEST_STALL_FIRST_HOVER"]
            del os.environ["VIMLITE_TEST_LONG_DIAGNOSTIC"]


def wait_output(session, marker):
    deadline = time.monotonic() + 2.0
    while time.monotonic() < deadline and marker not in session.output:
        session.drain(0.1)


def screen_after(session, keys, marker):
    session.output.clear()
    session.send(keys)
    wait_output(session, marker)
    return bytes(session.output).rsplit(b"\x1b[H", 1)[-1]


def sync_documents_while_idle():
    with tempfile.TemporaryDirectory() as tmp:
        first = Path(tmp) / "first.c"
        second = Path(tmp) / "second.c"
        renamed = Path(tmp) / "renamed.c"
        snapshot = Path(tmp) / "snapshot"
        first.write_text("first\n")
        second.write_text("second\n")
        with_env = "VIMLITE_TEST_SYNC_SNAPSHOT"
        os.environ[with_env] = str(snapshot)
        try:
            session = rt.Session(str(first))
        finally:
            del os.environ[with_env]

        def received(path, text):
            deadline = time.monotonic() + 2.0
            while time.monotonic() < deadline:
                if snapshot.exists() and json.loads(snapshot.read_text()).get(path.as_uri()) == text:
                    return True
                session.drain(0.05)
            return False

        try:
            session.send(b":set hidden\ri\x1b[O\x1b[200~pasted \x1b[201~\x1b")
            check("a completed paste syncs while the editor is unfocused",
                  received(first, "pasted first\n"))
            session.send(f"\x1b[I:e {second}\r")
            check("switching documents sends the new document while idle",
                  received(second, "second\n"))
            session.send(b":b 1\ru")
            check("undo after switching back syncs the restored text",
                  received(first, "first\n"))
            session.send(f":saveas {renamed}\r")
            check("save-as syncs the unchanged text under its new URI",
                  received(renamed, "first\n"))
        finally:
            session.send(b":qa!\r")
            session.close()


def startup_errors_are_visible():
    old_server = os.environ["VIMLITE_LSP_SERVER"]
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "start.c"
        path.write_text("int x;\n")
        os.environ["VIMLITE_LSP_SERVER"] = str(Path(tmp) / "missing-server")
        try:
            session = rt.Session(str(path))
        finally:
            os.environ["VIMLITE_LSP_SERVER"] = old_server
        try:
            message = b"cannot start language server:"
            wait_output(session, message)
            check("an idle editor displays the reason its language server could not start",
                  message in session.output)
        finally:
            session.send(b":qa!\r")
            session.close()


def quit_shuts_down_server():
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "quit.c"
        lifecycle = Path(tmp) / "lifecycle"
        path.write_text("int x;\n")
        env = "VIMLITE_TEST_SHUTDOWN_PATH"
        os.environ[env] = str(lifecycle)
        try:
            session = rt.Session(str(path))
        finally:
            del os.environ[env]
        try:
            wait_output(session, b"oops")
        finally:
            session.send(b":qa!\r")
            code = session.close()
        check("quitting a responsive editor sends shutdown and exit to its server",
              code == 0 and lifecycle.exists() and lifecycle.read_text() == "shutdown\nexit\n")


def language_ids_follow_file_extensions():
    with tempfile.TemporaryDirectory() as tmp:
        languages = [("jsx", "javascriptreact"), ("tsx", "typescriptreact"),
                     ("cjs", "javascript"), ("mts", "typescript"),
                     ("cts", "typescript"), ("hh", "cpp"), ("hxx", "cpp")]
        paths = [Path(tmp) / f"example.{ext}" for ext, _ in languages]
        for path in paths:
            path.write_bytes(b"// example\n")
        expected = {path.as_uri(): language for path, (_, language) in zip(paths, languages)}
        with patch.dict(os.environ, {"VIMLITE_TEST_DOCUMENT_LANGUAGES": json.dumps(expected)}):
            session = rt.Session(str(paths[0]))
        try:
            wait_output(session, b"oops")
            check(".jsx uses the JSX language ID on startup", b"oops" in session.output)
            for path in paths[1:]:
                screen = screen_after(session, f":e {path}\r".encode(), b"oops")
                check(f"{path.suffix} uses the correct language ID after switching files",
                      b"oops" in screen and os.fsencode(path.name) in screen)
        finally:
            rt.finish_quit(session)


def definition_finds_unnamed_document():
    with tempfile.TemporaryDirectory() as tmp:
        caller = Path(tmp) / "caller.c"
        caller.write_text("int caller;\n")
        fixtures = {
            "VIMLITE_TEST_DEF_URI": (Path.cwd() / ".vimlite-unnamed-1.c").as_uri(),
            "VIMLITE_TEST_DEF_CHAR": "2",
        }
        os.environ.update(fixtures)
        try:
            session = rt.Session()
        finally:
            for key in fixtures:
                del os.environ[key]
        try:
            session.send(f"iunnamed target\x1b:set hidden\r:e {caller}\r")
            result = screen_after(session, b"gd", b"LSP: definition")
            check("a cross-buffer definition can land in an unnamed document",
                  b"LSP: definition" in result and b"unnamed target" in result
                  and session.cursor() == (1, 3))
        finally:
            session.send(b":qa!\r")
            session.close()


def definition_links_and_candidates():
    with tempfile.TemporaryDirectory() as tmp:
        caller = Path(tmp) / "caller.c"
        target = Path(tmp) / "definition # é.c"
        caller.write_text("int caller;\n")
        target.write_text("α😀target;\n")
        uri = target.as_uri().replace("file:///", "file://localhost/", 1)

        def point(column):
            position = {"line": 0, "character": column}
            return {"start": position, "end": position}

        declaration = {"start": {"line": 0, "character": 0}, "end": {"line": 0, "character": 13}}
        for link in (False, True):
            def location(path, column):
                if link:
                    return {"targetUri": path, "targetRange": declaration,
                            "targetSelectionRange": point(column)}
                return {"uri": path, "range": point(column)}

            fixtures = {
                "VIMLITE_TEST_POSITION_ENCODING": "utf-8",
                "VIMLITE_TEST_DEF_RESULT": json.dumps([
                    location("https://example.invalid/symbol", 0),
                    location(uri, -1),
                    location(uri, 2**31),
                    location(uri, 6),
                ]),
            }
            with patch.dict(os.environ, fixtures):
                session = rt.Session(str(caller))
            try:
                wait_output(session, b"oops")
                target_label = os.fsencode(target.name)
                screen = screen_after(session, b"gd", target_label)
                check(f"{'LocationLink' if link else 'Location'} skips unusable definition candidates",
                      target_label in screen and session.cursor() == (1, 4))
            finally:
                session.send(b":qa!\r")
                session.close()


def definition_reveals_folded_target():
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "folded.c"
        path.write_text("int start;\nint middle;\nint target;\nint last;\n")
        point = {"line": 2, "character": 4}
        result = {"uri": path.as_uri(), "range": {"start": point, "end": point}}
        with patch.dict(os.environ, {"VIMLITE_TEST_DEF_RESULT": json.dumps(result)}):
            session = rt.Session(str(path), rows=12, cols=100)
        try:
            wait_output(session, b"oops")
            session.output.clear()
            session.send(b"3zf")
            check("creation hides the definition behind a fold", b"target" not in session.output)
            frame = screen_after(session, b"gd", b"LSP: definition")
            check("definition opens the enclosing fold and reaches the requested column",
                  b"target" in frame and session.cursor() == (3, 5))
        finally:
            rt.finish_quit(session)


def definition_rejects_directory_target():
    with tempfile.TemporaryDirectory() as tmp:
        caller = Path(tmp) / "caller.c"
        stale = Path(tmp) / "replaced.c"
        caller.write_text("int caller;\n")
        stale.mkdir()
        (stale / "not-a-source.txt").touch()
        with patch.dict(os.environ, {"VIMLITE_TEST_DEF_URI": stale.as_uri()}):
            session = rt.Session(str(caller))
        try:
            wait_output(session, b"oops")
            screen = screen_after(session, b"3lgd", b"LSP: no definition found")
            check("a directory definition does not switch buffers or move the cursor",
                  b"LSP: no definition found" in screen and b"/caller.c " in screen
                  and b"not-a-source.txt" not in screen and session.cursor() == (1, 4))
        finally:
            session.send(b":qa!\r")
            session.close()


def diagnostics_follow_documents():
    with tempfile.TemporaryDirectory() as tmp:
        background = Path(tmp) / "background % # é\n.txt"
        foreground = Path(tmp) / "foreground.txt"
        background.write_bytes(b"background row one\rcontinuation\nbackground row two\n")
        foreground.write_bytes(b"foreground row one\nforeground row two\n")
        env = "VIMLITE_TEST_DIAG_BACKGROUND_URI"
        os.environ[env] = background.as_uri()
        os.environ["VIMLITE_TEST_DIAG_BACKGROUND_LINE"] = "2"
        try:
            session = rt.Session(str(background))
        finally:
            del os.environ[env]
            del os.environ["VIMLITE_TEST_DIAG_BACKGROUND_LINE"]

        underline = b"\x1b[4m"
        first = "  first café 🙂\\ncontinued".encode()
        try:
            wait_output(session, first)
            check("a diagnostic displays only its first valid message with escapes decoded",
                  first in session.output and b"secondary diagnostic" not in session.output
                  and b"non-integer diagnostic" not in session.output)

            front = screen_after(session, f":e {foreground}\r", b"foreground row two")
            check("a diagnostic status message does not follow a buffer switch",
                  b"foreground row two" in front and first not in front)

            front = screen_after(session, b"K", b"hover-ok")
            check("foreign diagnostics cannot replace or clear the current highlight",
                  b"hover-ok" in front and underline + b"foreground row one" in front
                  and underline + b"foreground row two" not in front)

            back = screen_after(session, b":b 1\r", b"background row two")
            check("a background diagnostic updates the line in its own open buffer",
                  underline + b"background row two" in back
                  and underline + b"background row one" not in back)

            session.send(b":b 2\r")
            front = screen_after(session, b"jK", b"hover-ok")
            check("an empty background diagnostic does not clear the foreground",
                  b"hover-ok" in front and underline + b"foreground row one" in front)

            back = screen_after(session, b":b 1\r", b"background row two")
            check("an empty diagnostic clears its own background buffer",
                  b"background row two" in back and underline not in back)
        finally:
            session.send(b":qa!\r")
            session.close()


def diagnostics_distinguish_unnamed_documents():
    session = rt.Session()
    try:
        underline = b"\x1b[4m"
        wait_output(session, b"oops")
        first = screen_after(session, b"ifirst unnamed row\x1b", b"first unnamed row")
        session.send(b":set hidden\r:enew\riother unnamed row\x1b")
        second = screen_after(session, b"K", b"hover-ok")
        back = screen_after(session, b":b 1\r", b"first unnamed row")
        check("separate unnamed documents receive independent diagnostics",
              underline + b"first unnamed row" in first
              and underline + b"other unnamed row" in second
              and underline + b"first unnamed row" in back)
    finally:
        session.send(b":qa!\r")
        session.close()


def diagnostics_for_new_relative_document():
    with tempfile.TemporaryDirectory(dir=".") as tmp:
        session = rt.Session(str(Path(tmp) / "new.txt"))
        try:
            wait_output(session, b"oops")
            check("a not-yet-saved relative file receives its own diagnostics",
                  b"oops" in session.output)
        finally:
            session.send(b":qa!\r")
            session.close()


def unicode_position_boundaries():
    raw = b"head\n\x80\xf0\x9fX" + "😀Y".encode() + b"\nNEXT\n"
    normalized = "head\n���X😀Y\nNEXT\n".encode()
    for encoding, hover_col, at_emoji in (("utf-16", 6, 5), ("utf-8", 14, 12), ("utf-32", 5, 4)):
        for definition_col, marker in ((at_emoji, b"X!"), (100, b"Y!")):
            with tempfile.TemporaryDirectory() as tmp:
                path = Path(tmp) / "unicode.c"
                capture = Path(tmp) / "synced"
                path.write_bytes(raw)
                env = {
                    "VIMLITE_TEST_POSITION_ENCODING": encoding,
                    "VIMLITE_TEST_DEF_LINE": "1",
                    "VIMLITE_TEST_DEF_CHAR": str(definition_col),
                    "VIMLITE_TEST_DID_OPEN_PATH": str(capture),
                    "VIMLITE_TEST_HOVER_POSITION": "1",
                }
                os.environ.update(env)
                try:
                    session = rt.Session(str(path))
                    try:
                        wait_output(session, b"oops")
                        if definition_col == at_emoji:
                            hover = f"position 1:{hover_col}".encode()
                            screen_after(session, b"j0fYK", hover)
                            check(f"{encoding} sync and hover agree on malformed bytes",
                                  capture.exists() and capture.read_bytes() == normalized
                                  and hover in session.output)
                        screen_after(session, b"gd", b"LSP: definition")
                        session.send(b"i!\x1b:wq\r")
                    finally:
                        session.close()
                    expected = raw.replace(marker[:1], marker, 1)
                    check(f"{encoding} definition column {definition_col} stays on a scalar boundary",
                          path.read_bytes() == expected)
                finally:
                    for key in env:
                        os.environ.pop(key)


def mixed_line_endings():
    raw = b"head\r\nprefix\r" + "😀Y".encode() + b"\r\r\nTAIL\r"
    loaded = raw.replace(b"\r\n", b"\n")
    for encoding, emoji_width in (("utf-16", 2), ("utf-8", 4), ("utf-32", 1)):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "mixed.c"
            capture = Path(tmp) / "synced"
            path.write_bytes(raw)
            fixtures = {
                "VIMLITE_TEST_POSITION_ENCODING": encoding,
                "VIMLITE_TEST_DEF_LINE": "2",
                "VIMLITE_TEST_DEF_CHAR": str(emoji_width),
                "VIMLITE_TEST_DID_OPEN_PATH": str(capture),
                "VIMLITE_TEST_HOVER_POSITION": "1",
            }
            os.environ.update(fixtures)
            try:
                session = rt.Session(str(path))
                try:
                    wait_output(session, b"oops")
                    hover = f"position 2:{emoji_width}".encode()
                    screen = screen_after(session, b"j0fYK", hover)
                    check(f"{encoding} finds a cursor after bare CR and preserves loaded text",
                          hover in screen and capture.read_bytes() == loaded)
                    screen_after(session, b"gd", b"LSP: definition")
                    session.send(b"rZ:w\r")
                    check(f"{encoding} definitions use the bare-CR logical row",
                          path.read_bytes() == loaded.replace(b"Y", b"Z", 1))
                    joined = f"position 1:{6 + emoji_width}".encode()
                    screen = screen_after(session, b"gg0j06lxfZK", joined)
                    check(f"{encoding} geometry follows an edited delimiter", joined in screen)
                    screen = screen_after(session, b"ufZK", hover)
                    check(f"{encoding} geometry follows undo", hover in screen)
                    last = b"position 3:4"
                    screen = screen_after(session, b"G$K", last)
                    check(f"{encoding} trailing CR is a delimiter, not a column", last in screen)
                finally:
                    session.send(b":qa!\r")
                    session.close()
            finally:
                for key in fixtures:
                    os.environ.pop(key)


def check(name, condition):
    global checks_run
    checks_run += 1
    if not condition:
        failures.append(name)
        print(f"FAIL {name}")


def protocol_fixture(mode):
    if mode == "argv":
        assert sys.argv[3:] == [str(i) for i in range(32)]
    hover = completion = 0
    previous_hover = None
    open_names = set()
    closed_names = []
    while (msg := fake.read_frame()) is not None:
        method = msg.get("method")
        reply = {"jsonrpc": "2.0", "id": msg.get("id")}
        if method == "initialize":
            if mode == "reject":
                fake.send(dict(reply, error={
                    "code": -32603, "message": "initialization unavailable\ncheck configuration",
                }))
                assert fake.read_frame() is None, "client continued after initialization failed"
                return
            initialize_id = msg["id"]
            root_uri = msg["params"]["rootUri"]
            capabilities = {"hoverProvider": True, "completionProvider": {}, "textDocumentSync": 1}
            bad_encoding = mode in ("unsupported-encoding", "null-encoding")
            if bad_encoding:
                capabilities["positionEncoding"] = None if mode == "null-encoding" else "utf-7"
            fake.send(dict(reply, result={"capabilities": capabilities}))
            if bad_encoding:
                assert fake.read_frame() is None, "client continued with an unoffered encoding"
                return
        elif mode == "document-lifecycle" and method in (
            "textDocument/didOpen", "textDocument/didClose", "textDocument/hover",
        ):
            doc = msg["params"]["textDocument"]
            name = doc["uri"].rsplit("/", 1)[-1]
            if method == "textDocument/didOpen":
                assert name not in open_names and doc["version"] == 1, doc
                open_names.add(name)
                if name == "first.c":
                    fake.publish_diagnostics(doc["uri"], fake.diagnostic(0, "first file diagnostic"))
            elif method == "textDocument/didClose":
                open_names.remove(name)
                closed_names.append(name)
            else:
                assert name in open_names, doc
                fake.send(dict(reply, result={"contents":
                          f"open {','.join(sorted(open_names))}; closed {','.join(closed_names) or '-'}"}))
        elif method == "textDocument/didOpen" and mode == "default-server":
            opened = msg["params"]["textDocument"]
        elif method == "textDocument/hover" and mode == "default-server":
            assert msg["params"]["textDocument"]["uri"] == opened["uri"]
            fake.send(dict(reply, result={"contents":
                      f"{opened['languageId']} {opened['uri']} {opened['text']}"}))
        elif method == "textDocument/hover" and mode == "workspace-root":
            fake.send(dict(reply, result={"contents": root_uri}))
        elif method == "textDocument/didOpen" and mode == "closed-output":
            uri = msg["params"]["textDocument"]["uri"]
            fake.publish_diagnostics(uri, fake.diagnostic(0, "disconnected diagnostic"))
        elif method == "textDocument/hover" and mode == "closed-output":
            fake.send(dict(reply, result={"contents": "last hover before disconnect"}))
            os.close(sys.stdout.fileno())
            signal.pause()
        elif method == "textDocument/hover" and mode == "stalled-subprocess":
            child = os.fork()
            if child == 0:
                signal.pause()
                os._exit(0)
            Path(os.environ["VIMLITE_TEST_SERVER_CHILD"]).write_text(str(child))
            signal.pause()
        elif method == "textDocument/hover" and mode in ("coalesced-replies", "duplicate-length"):
            reply["result"] = {"contents": "framed hover"}
            body = json.dumps(reply).encode()
            if mode == "duplicate-length":
                header = b"Content-Length: %d\r\ncontent-length: 1\r\n\r\n" % len(body)
                sys.stdout.buffer.write(header + body)
            else:
                header = (b"Content-Type: application/vscode-jsonrpc; charset=utf-8\r\n"
                          b"content-length:\t%d \t\r\n\r\n" % len(body))
                diag = json.dumps({
                    "jsonrpc": "2.0", "method": "textDocument/publishDiagnostics",
                    "params": {"uri": msg["params"]["textDocument"]["uri"],
                               "diagnostics": [fake.diagnostic(0, "coalesced diagnostic")]},
                }).encode()
                sys.stdout.buffer.write(
                    header + body + b"Content-Length: %d\r\n\r\n" % len(diag) + diag
                )
            sys.stdout.buffer.flush()
        elif method == "textDocument/hover" and mode == "argv":
            fake.send(dict(reply, result={"contents": "configured argv received"}))
        elif method == "textDocument/hover" and mode in (
            "stalled-shutdown", "stalled-exit", "invalid-shutdown-result",
            "shutdown-error", "exit-on-eof", "exit-after-output-close",
        ):
            fake.send(dict(reply, result={"contents": "server ready for shutdown"}))
        elif mode == "malformed-json" and method == "textDocument/hover":
            bad_result = (
                b'"result":{"contents":"missing comma" "extra":true}',
                b'"result" {"contents":"missing colon"}',
                b'"result":{"contents":"trailing comma",}',
                b'"result":{"contents":"invalid primitive","extra":nul}',
                b'"result":{"contents":"raw\nnewline"}',
                b'"result":{"contents":"invalid UTF-8 \xff"}',
                b'"result":{"contents":"first result"},"res\\u0075lt":{"contents":"second result"}',
                b'"\\u0069d":1,"result":{"contents":"ambiguous request ID"}',
                b'"method":null,"result":{"contents":"invalid response envelope"}',
                b'"result":{"contents":"NUL before the frame boundary"}',
            )[hover]
            suffix = b"}\x00extra" if hover == 9 else b"}"
            fake.send_body(b'{"jsonrpc":"2.0","id":%d,' % msg["id"] + bad_result + suffix)
            fake.send_body(
                b' \n{"jsonrpc":"2.0","id":%d,"result":{"contents":"valid reply %d",'
                b'"extra":[[],{},{"nested":[-1.25e+02,0,false,null]}]}}\t' % (msg["id"], hover)
            )
            hover += 1
        elif method == "textDocument/hover":
            if hover == 0:
                fake.send({"jsonrpc": "2.0", "id": initialize_id,
                           "result": {"contents": "late initialize"}})
                for request_id in (msg["id"], 'server "request"'):
                    fake.send({"jsonrpc": "2.0", "id": request_id,
                               "method": "window/workDoneProgress/create", "params": {"token": "step"}})
                    answer = fake.read_frame()
                    assert answer["id"] == request_id and answer["error"]["code"] == -32601
                for error in (None, {"code": "not a number", "message": "wrong"},
                              {"code": -32603, "data": {"message": "nested"}}):
                    fake.send(dict(reply, error=error))
                fake.send_body(
                    b'{"jsonrpc":"2.0","id":%d,"result":{"\\u0063ontents":'
                    b'["",{"language":"c","value":"int target"},"symbol documentation"]}}'
                    % msg["id"]
                )
                previous_hover = dict(reply, result={"contents": "late hover"})
            elif hover == 1:
                fake.send(previous_hover)
                fake.send(dict(reply, error={"code": -32603, "message": "cannot infer type\nretry"}))
            elif hover == 2:
                fake.send(dict(reply, error={"code": -32801, "message": "stale project context"}))
            else:
                fake.send(dict(reply, result={"contents": "hover after project change"}))
            hover += 1
        elif method == "textDocument/completion":
            items = [{"label": f"candidate{i:04}"} for i in range(1500)] if completion == 0 else []
            fake.send(dict(reply, result={"items": items}))
            completion += 1
        elif method == "textDocument/definition":
            raise AssertionError("client requested a capability the server did not advertise")
        elif method == "shutdown" and mode == "stalled-shutdown":
            assert fake.read_frame() is None, "client sent exit without a shutdown response"
            return
        elif method == "shutdown" and mode == "shutdown-error":
            fake.send(dict(reply, error={"code": -32603, "message": "cannot finish\ncleanup"}))
        elif method == "shutdown" and mode == "invalid-shutdown-result":
            fake.send(dict(reply, result=False))
            request_id = "before-valid-shutdown"
            fake.send({"jsonrpc": "2.0", "id": request_id, "method": "window/workDoneProgress/create",
                       "params": {"token": "shutdown"}})
            answer = fake.read_frame()
            assert answer["id"] == request_id and answer["error"]["code"] == -32601
            fake.send(dict(reply, result=None))
            assert fake.read_frame() == {"jsonrpc": "2.0", "method": "exit"}
            Path(os.environ["VIMLITE_TEST_SHUTDOWN_MARKER"]).touch()
            return
        elif method == "shutdown" and mode == "exit-after-output-close":
            fake.send(dict(reply, result=None))
            os.close(sys.stdout.fileno())
            assert fake.read_frame() == {"jsonrpc": "2.0", "method": "exit"}
            assert fake.read_frame() is None, "client continued sending messages after exit"
            return
        elif method == "exit" and mode == "stalled-exit":
            signal.pause()
        elif method == "exit" and mode == "exit-on-eof":
            assert fake.read_frame() is None, "client continued sending messages after exit"
            return
        elif method in ("shutdown", "exit"):
            fake.handle(msg)


def protocol_responses():
    previous = os.environ.get("VIMLITE_LSP_SERVER")
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "protocol.c"
        path.write_bytes(b"int target;\n")
        os.environ["VIMLITE_LSP_SERVER"] = PROTOCOL_SERVER
        try:
            session = rt.Session(str(path))
        finally:
            if previous is None:
                del os.environ["VIMLITE_LSP_SERVER"]
            else:
                os.environ["VIMLITE_LSP_SERVER"] = previous
        try:
            for keys, message, marker in (
                (b"gd", "an unadvertised feature stays local", b"LSP: definition not supported"),
                (b"K", "server requests with colliding and string IDs do not consume the hover reply",
                 b"int target\\nsymbol documentation"),
                (b"K", "JSON-RPC request errors are shown as escaped LSP status",
                 b"LSP: cannot infer type\\nretry"),
                (b"\x1b[20~", "completion parses responses with more than 4096 tokens", b"candidate0000"),
                (b"\x1b[20~", "empty completion shows a status message", b"LSP: no completion items"),
            ):
                screen = screen_after(session, keys, marker)
                check(message, marker in screen and b"ERR LSP:" not in screen)
            marker = b"hover after project change"
            screen = screen_after(session, b"KK", marker)
            check("ContentModified completes a request without surfacing a transient LSP error",
                  marker in screen and b"stale project context" not in session.output)
        finally:
            session.send(b":qa!\r")
            session.close()


def document_fixture(encoding, *, change_kind=2, open_close=True):
    documents = {}
    while (msg := fake.read_frame()) is not None:
        method = msg["method"]
        params = msg.get("params", {})
        reply = {"jsonrpc": "2.0", "id": msg.get("id")}
        if method == "initialize":
            assert params["capabilities"]["textDocument"]["publishDiagnostics"]["versionSupport"]
            assert encoding in params["capabilities"]["general"]["positionEncodings"]
            sync = {"change": change_kind}
            if open_close:
                sync["openClose"] = True
            fake.send(dict(reply, result={"capabilities": {
                "hoverProvider": True, "positionEncoding": encoding,
                "textDocumentSync": sync,
            }}))
        elif method == "textDocument/didOpen":
            doc = params["textDocument"]
            assert open_close and doc["uri"] not in documents and doc["version"] == 1, doc
            documents[doc["uri"]] = (1, doc["text"])
            fake.publish_diagnostics(doc["uri"], fake.diagnostic(0, "initial document received"))
        elif method == "textDocument/didChange":
            doc = params["textDocument"]
            uri, version = doc["uri"], doc["version"]
            old_version, old = documents.get(uri, (0, None))
            assert old is not None or not open_close, doc
            assert version == old_version + 1, doc
            change, = params["contentChanges"]
            if change_kind == 2 and old is not None:
                lines = old.splitlines()
                if old.endswith(("\r", "\n")) or not lines:
                    lines.append("")
                col = (len(lines[-1].encode()) if encoding == "utf-8"
                       else len(lines[-1].encode("utf-16-le")) // 2 if encoding == "utf-16"
                       else len(lines[-1]))
                assert change["range"] == {
                    "start": {"line": 0, "character": 0},
                    "end": {"line": len(lines) - 1, "character": col},
                }, change
            else:
                assert "range" not in change, change
            documents[uri] = (version, change["text"])
            if version == 1:
                fake.publish_diagnostics(uri, fake.diagnostic(0, "initial document received"))
            if version == 2:
                alias = uri.replace("file:///", "file://localhost/", 1).replace("doc-", "doc%2D")
                for target, v, diagnostics in (
                    (alias, version, [fake.diagnostic(0, "current diagnostic")]),
                    (uri, old_version, [fake.diagnostic(0, "stale diagnostic")]),
                    (alias, old_version, []),
                    (uri, version + 1, [fake.diagnostic(0, "future diagnostic")]),
                    (uri, None, []),
                ):
                    fake.send({"jsonrpc": "2.0", "method": "textDocument/publishDiagnostics",
                               "params": {"uri": target, "version": v, "diagnostics": diagnostics}})
        elif method == "textDocument/hover":
            uri = params["textDocument"]["uri"]
            version, text = documents[uri]
            first = next(iter(documents))
            assert documents[first] == (2, "first updated"), documents[first]
            line = params["position"]["line"]
            col = params["position"]["character"]
            if uri == first and (line, col) == (0, 6):
                fake.publish_diagnostics(uri, fake.diagnostic(10, "diagnostic outside the buffer"))
            fake.send(dict(reply, result={"contents":
                      f"{len(documents)} documents, version {version}, {text!r}, position {line}:{col}"}))
        elif method in ("shutdown", "exit"):
            fake.handle(msg)


def save_fixture(mode):
    option = {"save-boolean": True, "save-with-text": {"includeText": True},
              "save-disabled": False}[mode]
    documents = {}
    saves = []
    save_reports = 0
    while (msg := fake.read_frame()) is not None:
        method = msg["method"]
        params = msg.get("params", {})
        reply = {"jsonrpc": "2.0", "id": msg.get("id")}
        if method == "initialize":
            assert params["capabilities"]["textDocument"]["synchronization"]["didSave"]
            fake.send(dict(reply, result={"capabilities": {
                "hoverProvider": True,
                "textDocumentSync": {"openClose": True, "change": 1, "save": option},
            }}))
        elif method == "textDocument/didOpen":
            doc = params["textDocument"]
            assert doc["uri"] not in documents
            documents[doc["uri"]] = doc["text"]
        elif method == "textDocument/didChange":
            uri = params["textDocument"]["uri"]
            assert uri in documents
            change, = params["contentChanges"]
            documents[uri] = change["text"]
        elif method == "textDocument/didClose":
            del documents[params["textDocument"]["uri"]]
        elif method == "textDocument/didSave":
            assert option and "id" not in msg
            doc = params["textDocument"]
            uri = doc["uri"]
            text = documents[uri]
            assert doc == {"uri": uri}
            if mode == "save-with-text":
                assert params["text"] == text
            else:
                assert "text" not in params
            saves.append(f"{uri.rsplit('/', 1)[-1]}: {text.strip()}")
        elif method == "textDocument/hover":
            assert params["textDocument"]["uri"] in documents
            save_reports += 1
            report = ", ".join(saves) or "-"
            fake.send(dict(reply, result={"contents": f"save report {save_reports}: [{report}]"}))
        elif method in ("shutdown", "exit"):
            fake.handle(msg)


def protocol_session(path, mode, *, command=None):
    server = f"{PROTOCOL_SERVER} {mode}" if command is None else command
    with patch.dict(os.environ, {"VIMLITE_LSP_SERVER": server}):
        return rt.Session(str(path), rows=12, cols=140)


def protocol_initialization():
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "protocol.c"
        path.write_text("int test;\n")
        for mode, marker in (
            ("reject", b"initialization unavailable\\ncheck configuration"),
            ("unsupported-encoding", b"unsupported server capabilities"),
            ("null-encoding", b"unsupported server capabilities"),
        ):
            session = protocol_session(path, mode)
            try:
                wait_output(session, marker)
                check(f"{mode} reports a useful editor status", marker in session.output)
            finally:
                rt.finish_quit(session)

        session = protocol_session(path, "argv " + " ".join(map(str, range(32))))
        try:
            marker = b"configured argv received"
            check("the server receives all configured command arguments",
                  marker in screen_after(session, b"K", marker))
        finally:
            rt.finish_quit(session)


def protocol_workspace_root():
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp) / "workspace # é"
        folder.mkdir()
        path = folder / "main.c"
        path.touch()
        session = protocol_session(path, "workspace-root")
        try:
            marker = folder.as_uri().encode()
            check("workspace root uses the encoded directory of the active file",
                  marker in screen_after(session, b"K", marker))
        finally:
            rt.finish_quit(session)


def protocol_default_servers():
    with tempfile.TemporaryDirectory() as tmp:
        for command in ("pyright-langserver", "typescript-language-server"):
            server = Path(tmp) / command
            server.write_text('#!/bin/sh\n[ "$#" = 1 ] && [ "$1" = --stdio ] || exit 1\n'
                              f"exec {PROTOCOL_SERVER} default-server\n")
            server.chmod(0o755)
        with patch.dict(os.environ, {"PATH": tmp + os.pathsep + os.environ["PATH"]}):
            for language, extension in (("python", "py"), ("javascriptreact", "jsx"),
                                        ("typescriptreact", "tsx")):
                path = Path(tmp) / f"main.{extension}"
                path.write_text("x")
                session = protocol_session(path, "", command="")
                try:
                    marker = f"{language} {path.as_uri()} x".encode()
                    check(f"default {language} server receives stdio and the document",
                          marker in screen_after(session, b"K", marker))
                finally:
                    rt.finish_quit(session)


def protocol_documents():
    modes = ("utf-8", "utf-16", "utf-32", "change-only-full", "change-only-incremental")
    for mode in modes:
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "doc-0.c"
            path.write_bytes("x\r😀".encode())
            other = Path(tmp) / "doc-1.c"
            other.write_bytes("z😀".encode())
            session = protocol_session(path, mode)
            try:
                wait_output(session, b"initial document received")
                marker = b"current diagnostic"
                screen = screen_after(session, b"gg0Cfirst updated\x1b", marker)
                check(f"{mode} diagnostics ignore stale and future document versions",
                      marker in screen and b"stale diagnostic" not in screen
                      and b"future diagnostic" not in screen)
                marker = b"1 documents, version 2, 'first updated', position 0:5"
                screen = screen_after(session, b"05lK", marker)
                check(f"{mode} sync tracks previous range and per-document version", marker in screen)
                check(f"{mode} an explicit null diagnostic version cannot clear the line",
                      b"\x1b[4m" in screen)
                marker = b"1 documents, version 2, 'first updated', position 0:6"
                screen = screen_after(session, b"lK", marker)
                check(f"{mode} a replacement diagnostic set cannot retain an old highlight",
                      marker in screen and b"\x1b[4m" not in screen)
                if mode in ("utf-8", "utf-16", "utf-32"):
                    session.send(f":e! {other}\r")
                    marker = b"2 documents, version 1,"
                    check(f"{mode} switches documents without losing their sync history",
                          marker in screen_after(session, b"K", marker))
                    session.send(b":b 1\r")
                    marker = b"2 documents, version 2,"
                    check(f"{mode} revisits an unchanged document without resyncing it",
                          marker in screen_after(session, b"K", marker))
            finally:
                rt.finish_quit(session)


def protocol_malformed_json():
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "malformed.c"
        path.touch()
        session = protocol_session(path, "malformed-json")
        try:
            for index in range(10):
                marker = f"valid reply {index}".encode()
                check(f"malformed JSON case {index + 1} cannot consume the valid reply",
                      marker in screen_after(session, b"K", marker))
        finally:
            rt.finish_quit(session)


def protocol_framing():
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "framing.c"
        path.write_text("int x;\n")
        session = protocol_session(path, "coalesced-replies")
        try:
            session.send(b"K")
            wait_output(session, b"coalesced diagnostic")
            check("mixed-case headers with optional whitespace preserve a buffered next frame",
                  b"framed hover" in session.output and b"coalesced diagnostic" in session.output)
        finally:
            rt.finish_quit(session)
        session = protocol_session(path, "duplicate-length")
        try:
            marker = b"LSP: transport unavailable"
            screen = screen_after(session, b"K", marker)
            check("conflicting Content-Length fields close the stream before displaying a reply",
                  marker in screen and b"framed hover" not in session.output and not children(session.pid))
        finally:
            rt.finish_quit(session)


def protocol_document_lifecycle():
    with tempfile.TemporaryDirectory() as tmp:
        first = Path(tmp) / "first.c"
        other = Path(tmp) / "other.c"
        renamed = Path(tmp) / "renamed.c"
        first.write_text("int first;\n")
        other.write_text("int other;\n")
        session = protocol_session(first, "document-lifecycle")
        try:
            wait_output(session, b"first file diagnostic")
            underline = b"\x1b[4m"
            marker = b"open first.c; closed -"
            check("the first document is open before a rename",
                  marker in screen_after(session, b"K", marker))
            screen = screen_after(session, f":saveas {other}\rK", marker)
            check("a failed save-as keeps the original document and diagnostic",
                  marker in screen and underline in screen)
            marker = b"open renamed.c; closed first.c"
            screen = screen_after(session, f":saveas {renamed}\rK", marker)
            check("save-as closes the old URI, clears its diagnostic and opens the renamed document",
                  marker in screen and underline not in screen)
            marker = b"open other.c,renamed.c; closed first.c"
            check("switching documents keeps the hidden buffer open",
                  marker in screen_after(session, f":e {other}\rK", marker))
            marker = b"open other.c; closed first.c,renamed.c"
            check("deleting a hidden buffer closes only its document",
                  marker in screen_after(session, b":bd 1\rK", marker))
            marker = b"open other.c,renamed.c; closed first.c,renamed.c"
            check("reopening a deleted buffer restarts its document lifecycle",
                  marker in screen_after(session, f":e {renamed}\rK", marker))
        finally:
            rt.finish_quit(session)


def protocol_document_saves():
    for mode in ("save-boolean", "save-with-text", "save-disabled"):
        with tempfile.TemporaryDirectory() as tmp:
            first = Path(tmp) / "first.c"
            existing = Path(tmp) / "exists.c"
            exported = Path(tmp) / "export.c"
            renamed = Path(tmp) / "renamed.c"
            first.write_text("int before;\n")
            existing.write_text("int existing;\n")
            session = protocol_session(first, mode)
            try:
                session.send(b"K")
                wait_output(session, b"save report 1: [-]")
                enabled = mode != "save-disabled"
                saved = b"first.c: int after;" if enabled else b"-"
                marker = b"save report 2: [" + saved + b"]"
                screen = screen_after(session, b"gg0Cint after;\x1b:w\rK", marker)
                check(f"{mode} saving synchronizes the edited document before notifying",
                      marker in screen and first.read_text() == "int after;\n")

                marker = b"save report 3: [" + saved + b"]"
                screen = screen_after(session, f":saveas {existing}\r:w {exported}\rK", marker)
                check(f"{mode} a failed save and export do not notify for any URI",
                      marker in screen and existing.read_text() == "int existing;\n"
                      and exported.is_file() and exported.read_text() == "int after;\n")

                renamed_saves = saved + b", renamed.c: int after;" if enabled else saved
                marker = b"save report 4: [" + renamed_saves + b"]"
                screen = screen_after(session, f":saveas {renamed}\rK", marker)
                check(f"{mode} save-as notifies only after opening the new URI",
                      marker in screen and renamed.is_file() and renamed.read_text() == "int after;\n")
            finally:
                rt.finish_quit(session)


def protocol_lifecycle():
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "lifecycle.c"
        path.touch()
        shutdown_marker = Path(tmp) / "shutdown-reply"
        for mode in ("stalled-shutdown", "stalled-exit", "invalid-shutdown-result",
                     "shutdown-error", "exit-on-eof", "exit-after-output-close"):
            with patch.dict(os.environ, {"VIMLITE_TEST_SHUTDOWN_MARKER": str(shutdown_marker)}):
                session = protocol_session(path, mode)
            marker = b"server ready for shutdown"
            screen = screen_after(session, b"K", marker)
            processes = children(session.pid)
            started = time.monotonic()
            session.send(b":q!\r")
            if len(processes) == 1:
                while Path(f"/proc/{processes[0]}").exists() and time.monotonic() - started < 2:
                    session.drain(0.05)
            code = session.close()
            check(f"{mode} leaves no direct server and does not hang on editor quit",
                  marker in screen and len(processes) == 1 and time.monotonic() - started < 2
                  and code == 0 and not Path(f"/proc/{processes[0]}").exists())
            if mode == "invalid-shutdown-result":
                check("shutdown ignores a non-null result and waits for a valid reply",
                      shutdown_marker.exists())


def protocol_transport_disconnect():
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "disconnect.c"
        path.write_text("int x;\n")
        session = protocol_session(path, "closed-output")
        try:
            diagnosis = b"disconnected diagnostic"
            wait_output(session, diagnosis)
            before = bytes(session.output).rsplit(b"\x1b[H", 1)[-1]
            session.send(b"K")
            marker = b"LSP: transport unavailable"
            wait_output(session, marker)
            check("server stdout EOF is visible and reaps a server still holding stdin",
                  marker in session.output and not children(session.pid))
            screen = bytes(session.output).rsplit(b"\x1b[H", 1)[-1]
            check("server disconnect invalidates the document's diagnostic",
                  diagnosis in before and b"\x1b[4m" in before
                  and marker in screen and b"\x1b[4m" not in screen)
        finally:
            rt.finish_quit(session)


def protocol_server_subprocess():
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "process-group.c"
        path.touch()
        child_file = Path(tmp) / "child"
        with patch.dict(os.environ, {"VIMLITE_TEST_SERVER_CHILD": str(child_file)}):
            session = protocol_session(path, "stalled-subprocess")
        pidfd = None
        try:
            session.send(b"K")
            deadline = time.monotonic() + 2
            while not child_file.exists() and time.monotonic() < deadline:
                session.drain(0.05)
            if child_file.exists():
                pidfd = os.pidfd_open(int(child_file.read_text()))
            deadline = time.monotonic() + 5
            marker = b"LSP: request timed out"
            while marker not in session.output and time.monotonic() < deadline:
                session.drain(0.1)
            check("a request timeout also stops a subprocess holding the server streams",
                  marker in session.output and pidfd is not None
                  and bool(select.select([pidfd], [], [], 1)[0]))
        finally:
            rt.finish_quit(session)
            if pidfd is not None:
                if not select.select([pidfd], [], [], 0)[0]:
                    signal.pidfd_send_signal(pidfd, signal.SIGKILL)
                os.close(pidfd)


def main():
    rt.EDITOR = os.environ.get("VIMLITE_EDITOR", "./vimlite")
    os.environ["VIMLITE_LSP_SERVER"] = os.path.join(
        os.path.dirname(os.path.abspath(__file__)), "fake_lsp_server.py"
    )

    hover = run(b"K")
    check("hover decodes JSON escapes as UTF-8", "hover-ok café 🙂".encode() in hover)
    sync_large_startup_document()
    transport_recovers_after_timeout()
    sync_documents_while_idle()
    startup_errors_are_visible()
    quit_shuts_down_server()
    language_ids_follow_file_extensions()
    definition_finds_unnamed_document()
    definition_links_and_candidates()
    definition_reveals_folded_target()
    definition_rejects_directory_target()
    diagnostics_follow_documents()
    diagnostics_distinguish_unnamed_documents()
    diagnostics_for_new_relative_document()
    unicode_position_boundaries()
    mixed_line_endings()
    protocol_responses()
    protocol_initialization()
    protocol_workspace_root()
    protocol_default_servers()
    protocol_documents()
    protocol_document_lifecycle()
    protocol_document_saves()
    protocol_malformed_json()
    protocol_framing()
    protocol_lifecycle()
    protocol_transport_disconnect()
    protocol_server_subprocess()

    defn = run(b"4lgd")
    check("definition request", b"LSP: definition" in defn)
    check("definition line", b"x.c" in defn)
    check("definition jump returns to the declared position",
          rt.CURSOR_RE.findall(defn)[-1:] == [(b"1", b"1")])

    comp = run(b"\x1b[20~")
    check("completion shows labels rather than duplicate or snippet insertion text",
          b"alpha, beta" in comp and b"${1:argument}" not in comp)

    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "async.c"
        path.write_bytes(b"int target;\n")
        first = rt.Session(str(path))
        second = rt.Session(str(path))
        try:
            for session in (first, second):
                deadline = time.monotonic() + 3.0
                while time.monotonic() < deadline and b"oops" not in session.output:
                    session.drain(0.1)
            check("async-diagnostic", all(b"oops" in s.output for s in (first, second)))
            processes = [language_server(s) for s in (first, second)]
            check("concurrent editors have independent direct language servers",
                  len(set(processes)) == 2)
        finally:
            for session in (first, second):
                session.send(b":q!\r")
                session.close()
        check("quit reaps both direct language servers",
              len(processes) == 2 and not any(Path(f"/proc/{p}").exists() for p in processes))

    shutdown_stalled_server(signal.SIGTERM)
    shutdown_stalled_server(signal.SIGKILL)

    # Cross-file LSP definition jump with dirty buffer & Ctrl-O / Ctrl-I return.
    with tempfile.TemporaryDirectory() as tmp:
        caller = Path(tmp) / "caller with % # é\n.c"
        target = Path(tmp) / "target HOVER # %é\nfile.c"
        caller.write_bytes(b"int call_it(void) { return target_fn(); }\n")
        target.write_bytes(b"int a;\nint b;\n    int target_fn(void) { return 7; }\n")
        os.environ["VIMLITE_TEST_EXPECT_URI"] = caller.as_uri()
        os.environ["VIMLITE_TEST_DEF_URI"] = target.as_uri().replace("file://", "file://localhost", 1)
        os.environ["VIMLITE_TEST_DEF_LINE"] = "2"
        os.environ["VIMLITE_TEST_DEF_CHAR"] = "4"
        try:
            s = rt.Session(str(caller))
            try:
                s.drain(0.3)
                # Make caller dirty before jumping across files.
                s.send(b"O// dirty-origin\x1b")
                s.drain(0.2)
                s.output.clear()
                s.send(b"jgd")
                deadline = time.monotonic() + 3.0
                while time.monotonic() < deadline and b"LSP: definition" not in s.output:
                    s.drain(0.1)
                out = bytes(s.output)
                check("cross-file gd status", b"LSP: definition" in out and b"another file" not in out)
                check("cross-file gd opens target at line/col",
                      b"target HOVER" in out and b"target_fn" in out and s.cursor() == (3, 5))

                # Jump back with Ctrl-O and verify unsaved edits in caller are preserved.
                s.output.clear()
                s.send(b"\x0f")
                s.drain(0.3)
                back_out = bytes(s.output)
                check("cross-file Ctrl-O returns to dirty caller",
                      b"caller with" in back_out and b"dirty-origin" in back_out)

                # Jump forward with Ctrl-I back into target.c.
                s.output.clear()
                s.send(b"\x09")
                s.drain(0.3)
                fwd_out = bytes(s.output)
                check("cross-file Ctrl-I returns to target",
                      b"target HOVER" in fwd_out and b"target_fn" in fwd_out)
            finally:
                s.send(b":qa!\r")
                s.close()
        finally:
            os.environ.pop("VIMLITE_TEST_EXPECT_URI", None)
            os.environ.pop("VIMLITE_TEST_DEF_URI", None)
            os.environ.pop("VIMLITE_TEST_DEF_LINE", None)
            os.environ.pop("VIMLITE_TEST_DEF_CHAR", None)

    # Cross-file gd reuses an already-open modified buffer without discarding edits.
    with tempfile.TemporaryDirectory() as tmp:
        caller = Path(tmp) / "caller.c"
        target = Path(tmp) / "target.c"
        alias = Path(tmp) / "target-alias.c"
        alias.symlink_to(target)
        caller.write_bytes(b"int call_it(void) { return target_fn(); }\n")
        target.write_bytes(b"int target_fn(void) { return 7; }\n")
        os.environ["VIMLITE_TEST_DEF_URI"] = target.as_uri()
        os.environ["VIMLITE_TEST_DEF_LINE"] = "0"
        os.environ["VIMLITE_TEST_DEF_CHAR"] = "4"
        os.environ["VIMLITE_TEST_POSITION_ENCODING"] = "utf-8"
        try:
            s = rt.Session(str(alias))
            try:
                s.drain(0.3)
                s.send("I😀\x1b")
                s.send(b"o// keep-target-edit\x1b")
                s.drain(0.2)
                s.send(f":set hidden\r:e {caller}\r".encode())
                s.drain(0.3)
                s.output.clear()
                s.send(b"gd")
                deadline = time.monotonic() + 3.0
                while time.monotonic() < deadline and b"LSP: definition" not in s.output:
                    s.drain(0.1)
                out = bytes(s.output)
                check("cross-file UTF-8 definition uses the modified open buffer under its alias",
                      b"LSP: definition" in out and b"target-alias.c" in out
                      and b"keep-target-edit" in out and s.cursor() == (1, 3))
            finally:
                s.send(b":qa!\r")
                s.close()
        finally:
            os.environ.pop("VIMLITE_TEST_DEF_URI", None)
            os.environ.pop("VIMLITE_TEST_DEF_LINE", None)
            os.environ.pop("VIMLITE_TEST_DEF_CHAR", None)
            os.environ.pop("VIMLITE_TEST_POSITION_ENCODING", None)

    print(f"{checks_run - len(failures)}/{checks_run} LSP tests passed")
    return 1 if failures else 0
if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "--protocol-fixture":
        mode = sys.argv[2] if len(sys.argv) > 2 else ""
        if mode in ("utf-8", "utf-16", "utf-32"):
            document_fixture(mode)
        elif mode in ("change-only-full", "change-only-incremental"):
            document_fixture("utf-8", change_kind=1 if mode == "change-only-full" else 2,
                             open_close=False)
        elif mode in ("save-boolean", "save-with-text", "save-disabled"):
            save_fixture(mode)
        else:
            protocol_fixture(mode)
        sys.exit(0)
    sys.exit(main())
