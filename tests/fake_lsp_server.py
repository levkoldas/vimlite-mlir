#!/usr/bin/env python3
"""Deterministic JSON-RPC LSP server used by the PTY tests."""
import json
import os
import signal
import sys
import time
from pathlib import Path


def send(obj):
    send_body(json.dumps(obj).encode())


def send_body(data):
    frame = b"Content-Length: " + str(len(data)).encode() + b"\r\n\r\n" + data
    if os.environ.get("VIMLITE_TEST_SPLIT_LSP_FRAMES"):
        # Split inside both the header and the JSON body.
        for part in (frame[:8], frame[8:-4], frame[-4:]):
            sys.stdout.buffer.write(part)
            sys.stdout.buffer.flush()
            time.sleep(0.03)
    else:
        sys.stdout.buffer.write(frame)
        sys.stdout.buffer.flush()


def read_frame():
    length = None
    while True:
        line = sys.stdin.buffer.readline()
        if not line:
            return None
        if line in (b"\r\n", b"\n"):
            break
        if line.lower().startswith(b"content-length:"):
            length = int(line.split(b":", 1)[1])
    if length is None:
        return None
    body = sys.stdin.buffer.read(length)
    if not body:
        return None
    return json.loads(body.decode())


def diagnostic(line, message):
    return {
        "range": {"start": {"line": line, "character": 0},
                  "end": {"line": line, "character": 1}},
        "severity": 1,
        "message": message,
    }


def publish_diagnostics(uri, *diagnostics):
    send({"jsonrpc": "2.0", "method": "textDocument/publishDiagnostics",
          "params": {"uri": uri, "diagnostics": diagnostics}})


documents = {}


def capture_snapshot(doc, text):
    output = os.environ.get("VIMLITE_TEST_SYNC_SNAPSHOT")
    if output:
        documents[doc["uri"]] = text
        pending = output + ".pending"
        Path(pending).write_text(json.dumps(documents))
        os.replace(pending, output)


def handle(msg):
    method = msg.get("method")
    if method == "initialize":
        result = json.loads(os.environ.get("VIMLITE_TEST_DEF_RESULT", "[]"))
        if any("targetUri" in location for location in result):
            assert msg["params"]["capabilities"]["textDocument"]["definition"]["linkSupport"]
        if os.environ.get("VIMLITE_TEST_STALL_INITIALIZE"):
            signal.pause()
        gate = os.environ.get("VIMLITE_TEST_INITIALIZE_GATE")
        if gate:
            with open(gate, "rb") as initialize:
                initialize.read(1)
        root = (msg.get("params") or {}).get("rootUri", "file:///tmp")
        send({
            "jsonrpc": "2.0", "id": msg["id"],
            "result": {
                "capabilities": {
                    "positionEncoding": os.environ.get("VIMLITE_TEST_POSITION_ENCODING", "utf-16"),
                    "textDocumentSync": 2,
                    "definitionProvider": True,
                    "hoverProvider": True,
                    "completionProvider": {"resolveProvider": False},
                }
            },
        })
        globals()["root_uri"] = root
        return
    if method == "textDocument/didOpen":
        td = (msg.get("params") or {}).get("textDocument") or {}
        expected = os.environ.get("VIMLITE_TEST_EXPECT_URI")
        if expected is not None and "doc_uri" not in globals() and td.get("uri") != expected:
            raise SystemExit(f"didOpen URI mismatch: {td.get('uri')!r} != {expected!r}")
        languages = json.loads(os.environ.get("VIMLITE_TEST_DOCUMENT_LANGUAGES", "{}"))
        language = languages.get(td["uri"])
        if language is not None and td["languageId"] != language:
            raise SystemExit(f"didOpen language mismatch: {td['languageId']!r} != {language!r}")
        globals()["doc_uri"] = td["uri"]
        capture_snapshot(td, td["text"])
        output = os.environ.get("VIMLITE_TEST_DID_OPEN_PATH")
        if output:
            pending = output + ".pending"
            with open(pending, "wb") as captured:
                captured.write(td["text"].encode())
            os.replace(pending, output)
        background = os.environ.get("VIMLITE_TEST_DIAG_BACKGROUND_URI")
        if background and td["uri"] == background:
            publish_diagnostics(td["uri"], diagnostic(1.5, "non-integer diagnostic"),
                                diagnostic(0, "  first café 🙂\ncontinued"),
                                diagnostic(1, "secondary diagnostic"))
        else:
            publish_diagnostics(td["uri"], diagnostic(0, "oops"))
        return
    if method == "textDocument/didChange":
        params = msg["params"]
        change, = params["contentChanges"]
        capture_snapshot(params["textDocument"], change["text"])
        return
    if method in ("shutdown", "exit"):
        output = os.environ.get("VIMLITE_TEST_SHUTDOWN_PATH")
        if output:
            with open(output, "a") as lifecycle:
                lifecycle.write(method + "\n")
    if method == "shutdown":
        send({"jsonrpc": "2.0", "id": msg.get("id", 0), "result": None})
        return
    if method == "exit":
        raise SystemExit(0)
    if "id" not in msg:
        return
    mid = msg["id"]
    if method == "textDocument/definition":
        result = os.environ.get("VIMLITE_TEST_DEF_RESULT")
        if result is not None:
            send({"jsonrpc": "2.0", "id": mid, "result": json.loads(result)})
            return
        ext_uri = os.environ.get("VIMLITE_TEST_DEF_URI")
        req_uri = ((msg.get("params") or {}).get("textDocument") or {}).get("uri")
        uri = ext_uri or req_uri or globals().get("doc_uri") or (
            globals().get("root_uri", "file:///tmp") + "/vimlite_document.c"
        )
        line = int(os.environ.get("VIMLITE_TEST_DEF_LINE", "0"))
        char = int(os.environ.get("VIMLITE_TEST_DEF_CHAR", "0"))
        send({"jsonrpc": "2.0", "id": mid, "result": [{
            "uri": uri,
            "range": {"start": {"line": line, "character": char},
                      "end": {"line": line, "character": char}},
        }]})
    elif method == "textDocument/hover":
        stall = os.environ.get("VIMLITE_TEST_STALL_FIRST_HOVER")
        if stall:
            try:
                Path(stall).touch(exist_ok=False)
            except FileExistsError:
                pass
            else:
                signal.pause()
        params = msg["params"]
        uri = params["textDocument"]["uri"]
        if os.environ.get("VIMLITE_TEST_LONG_DIAGNOSTIC"):
            publish_diagnostics(uri, diagnostic(1, "long diagnostic: " + "x" * 150000))
        background = os.environ.get("VIMLITE_TEST_DIAG_BACKGROUND_URI")
        if background and uri != background:
            # Report on another open document using an equivalent local URI.
            alias = background.replace("file://", "file://localhost", 1)
            unrelated = background + ".unopened"
            if params["position"]["line"] == 0:
                line = int(os.environ.get("VIMLITE_TEST_DIAG_BACKGROUND_LINE", "1"))
                publish_diagnostics(alias, diagnostic(line, "background document only"))
                publish_diagnostics(unrelated, diagnostic(1, "unopened document"))
                publish_diagnostics(unrelated)
            else:
                publish_diagnostics(alias)
        if os.environ.get("VIMLITE_TEST_HOVER_POSITION"):
            position = params["position"]
            value = f'position {position["line"]}:{position["character"]}'
            send({"jsonrpc": "2.0", "id": mid, "result": {"contents": value}})
            return
        send({"jsonrpc": "2.0", "id": mid,
              "result": {"contents": {"kind": "markdown", "value": "hover-ok café 🙂"}}})
    elif method == "textDocument/completion":
        items = [
            {"data": {"label": "wrong", "insertText": "wrong"}, "label": "alpha"},
            {"label": "beta", "insertText": "beta(${1:argument})"},
        ]
        result = items if os.environ.get("VIMLITE_TEST_COMPLETION_ARRAY") else {"items": items}
        send({"jsonrpc": "2.0", "id": mid, "result": result})
    else:
        send({"jsonrpc": "2.0", "id": mid, "result": None})


def main():
    while True:
        msg = read_frame()
        if msg is None:
            return
        handle(msg)


if __name__ == "__main__":
    main()
