#!/usr/bin/env python3
"""Independent standard-library HTTP client; bounded, loopback-only real service VM."""
import http.client
import os
from pathlib import Path
import selectors
import subprocess

repo = Path(__file__).resolve().parents[1]
compiler = os.environ.get("WANG_GATE_COMPILER", "wang")
process = subprocess.Popen(
    [compiler, "run", "--service", str(repo / "integration/ServerResponsePeer.wang")],
    cwd=repo, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
)
try:
    assert process.stdout is not None
    with selectors.DefaultSelector() as reader:
        reader.register(process.stdout, selectors.EVENT_READ)
        assert reader.select(15), "service startup timeout"
        line = process.stdout.readline().strip()
    assert line.startswith("PORT="), line
    port = int(line.split("=", 1)[1])
    assert 1 <= port <= 65535

    def fetch(path, headers=None):
        client = http.client.HTTPConnection("127.0.0.1", port, timeout=3)
        try:
            client.request("GET", path, headers=headers or {})
            response = client.getresponse()
            return response.status, response.getheaders(), response.read(65537)
        finally:
            client.close()

    for path in ("/duplicate", "/framing", "/bodyless-file", "/ambiguous"):
        status, fields, body = fetch(path)
        assert status == 500 and body == b"Invalid response", (path, status, body)
        assert not any(k.lower() in ("transfer-encoding", "upgrade", "x-a") for k, _ in fields), fields
    for path, expected in (("/empty", 204), ("/reset", 205)):
        status, _, body = fetch(path)
        assert status == expected and body == b"", (path, status, body)
    status, fields, body = fetch("/conditional", {"If-None-Match": 'W/"comma,value"'})
    assert status == 304 and body == b"", (status, body)
    assert dict((k.lower(), v) for k, v in fields)["etag"] == '"comma,value"', fields
    status, fields, body = fetch("/exact")
    assert status == 200 and body == b"safe", (status, body)
    values = dict((k.lower(), v) for k, v in fields)
    assert values["x.one"] == "literal" and values["123"] == "number", fields
    assert fetch("/healthy")[0::2] == (200, b"safe")
    stdout, stderr = process.communicate(timeout=8)
    assert process.returncode == 0 and "9 replied exactly once" in stdout, (stdout, stderr)
    print("Independent HTTP service response policy: 9/9 actual requests")
finally:
    if process.poll() is None:
        process.terminate()
        try:
            process.communicate(timeout=2)
        except subprocess.TimeoutExpired:
            process.kill()
            process.communicate(timeout=2)
