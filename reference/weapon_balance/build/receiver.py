#!/usr/bin/env python3
"""POST /save?name=<file> with the body = a script's source -> build/after/<file> (exact bytes)."""
import os, sys
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.parse import urlparse, parse_qs
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "after")
class H(BaseHTTPRequestHandler):
    def do_POST(self):
        name = parse_qs(urlparse(self.path).query).get("name", [""])[0]
        if not name or "/" in name or name.startswith("."):
            self.send_response(400); self.end_headers(); return
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        with open(os.path.join(OUT, name), "wb") as f:
            f.write(body)
        self.send_response(200); self.end_headers(); self.wfile.write(b"ok")
    def log_message(self, *a):
        pass
HTTPServer(("127.0.0.1", int(sys.argv[1])), H).serve_forever()
