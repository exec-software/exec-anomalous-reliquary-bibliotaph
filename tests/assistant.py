# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT

"""Exercise the actual NIL client against a synthetic loopback HTTP peer."""

import http.server
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import threading
import time

ROOT = Path(__file__).resolve().parents[1]
SDK = Path(sys.argv[1] if len(sys.argv) > 1 else os.environ["NIL_SDK"]).resolve()
MODEL = 'local-"fixture"'
SELECTION = 'An "example"\n★ \\ end'
REPLY = 'First line\n"Second" ♫'


def response(content):
    return json.dumps({"choices": [{"message": {"content": content}}]},
                      ensure_ascii=False).encode()


class Service(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_POST(self):
        data = self.rfile.read(int(self.headers["Content-Length"]))
        self.server.turns.append((self.path, self.headers, json.loads(data)))
        status, body, extra = self.server.answer
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body) + extra))
        self.end_headers()
        # Give the event loop an empty read queue and split UTF-8 across reads.
        cut = body.index("♫".encode()) + 1 if "♫".encode() in body else len(body) // 2
        self.wfile.write(body[:cut])
        self.wfile.flush()
        time.sleep(0.018)
        self.wfile.write(body[cut:])


def check(artifact):
    with http.server.HTTPServer(("127.0.0.1", 0), Service) as service:
        service.turns = []
        port = str(service.server_port)
        worker = threading.Thread(target=service.serve_forever, daemon=True)
        worker.start()

        def run(mode, setting=port):
            env = dict(os.environ, BIBLIOTAPH_MODEL=MODEL, BIBLIOTAPH_PORT=setting)
            reply = subprocess.run(
                [SDK / "nilinterpreter", "--no-ai", artifact, "--", mode],
                cwd=artifact.parent, env=env, capture_output=True, text=True,
                timeout=10, check=True,
            )
            return reply.stdout.rstrip("\n")

        try:
            for mode in ("bounds", "cancel", "timeout"):
                assert run(mode) == mode
            assert run("reject", "65536") == "error Invalid BIBLIOTAPH_PORT."
            assert not service.turns
            cases = [
                (200, response(REPLY), 0, "reply " + REPLY),
                (302, response("redirect"), 0, "error Beholdd refused"),
                (503, b"untrusted", 0, "error Beholdd refused"),
                (200, b"bad JSON", 0, "error Invalid Beholdd JSON."),
                (200, b'{"choices":[]}', 0, "error No Beholdd reply."),
                (200, b'{}', 0, "error No Beholdd reply."),
                (200, response(14), 0, "error No text"),
                (200, response(""), 0, "error No text"),
                (200, response("truncated"), 3, "error Incomplete"),
                (200, response("x" * 66000), 0, "error Beholdd reply exceeds"),
            ]
            for status, body, extra, expected in cases:
                service.answer = (status, body, extra)
                actual = run("send")
                if status == 200 and expected.startswith("reply"):
                    assert actual == expected, (expected, actual)
                else:
                    assert actual.startswith(expected), (expected, actual[:128])
            assert len(service.turns) == len(cases)
            for path, headers, data in service.turns:
                assert path == "/v1/chat/completions"
                assert headers["Host"] == "127.0.0.1:" + port
                assert headers["Content-Type"] == "application/json"
                assert "Authorization" not in headers
                assert data["model"] == MODEL and data["stream"] is False
                assert data["max_tokens"] == 384 and data["temperature"] == 0
                system, user = data["messages"]
                assert system["role"] == "system" and "Atoma" in system["content"]
                assert user == {"role": "user", "content": SELECTION}
                assert set(data) == {"model", "messages", "max_tokens", "temperature", "stream"}
        finally:
            service.shutdown()
            worker.join()


with tempfile.TemporaryDirectory(prefix="bibliotaph-assistant-") as scratch:
    output = Path(scratch) / "probe.nil"
    subprocess.run([SDK / "nilcompiler", "-q", "--no-bundle", "-I", SDK, "-I", ROOT / "code",
                    ROOT / "tests" / "assistant_probe.ny", "-o", output],
                   check=True, cwd=scratch)
    check(output)
print("Assistant checks passed on synthetic loopback requests.")
