#!/usr/bin/env python3
"""Localhost bridge for the HUD redesign template scripts (Studio <-> this folder).

GET  /<name>        -> serves a file from this folder (build_draft.lua, probe.lua, preview.lua, spec_check.lua, ...)
POST /save?name=<n> -> writes the request body to ./probe/<n> (probe.lua's Out option)
Binds 127.0.0.1 only.   Run:  python3 -I bridge.py 8871      (8787 is taken by another app on this Mac)
"""
import os
import sys
import urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

HERE = os.path.dirname(os.path.abspath(__file__))
SAVE_DIR = os.path.join(HERE, "probe")
os.makedirs(SAVE_DIR, exist_ok=True)


class Handler(BaseHTTPRequestHandler):
    def _send(self, code, body):
        data = body if isinstance(body, bytes) else body.encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        name = os.path.basename(urllib.parse.urlparse(self.path).path)
        full = os.path.join(HERE, name)
        if not name or not os.path.isfile(full):
            self._send(404, "not found: " + name)
            return
        with open(full, "rb") as f:
            self._send(200, f.read())

    def do_POST(self):
        parsed = urllib.parse.urlparse(self.path)
        name = os.path.basename((urllib.parse.parse_qs(parsed.query).get("name") or [""])[0])
        if parsed.path != "/save" or not name:
            self._send(400, "bad request")
            return
        body = self.rfile.read(int(self.headers.get("Content-Length", "0")))
        with open(os.path.join(SAVE_DIR, name), "wb") as f:
            f.write(body)
        self._send(200, "saved %s (%d bytes)" % (name, len(body)))

    def log_message(self, fmt, *args):
        sys.stderr.write("[bridge] " + (fmt % args) + "\n")


if __name__ == "__main__":
    ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1]) if len(sys.argv) > 1 else 8871), Handler).serve_forever()
