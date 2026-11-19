#!/usr/bin/env python3
"""Localhost receiver: POST /<name> saves the body as <dir>/<name> (Studio's HttpService:PostAsync pulls exact sources)."""
import http.server, os, sys
DIR = sys.argv[2]
class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        name = os.path.basename(self.path.strip("/"))
        body = self.rfile.read(int(self.headers["Content-Length"]))
        with open(os.path.join(DIR, name), "wb") as f:
            f.write(body)
        self.send_response(200); self.end_headers(); self.wfile.write(b"ok")
    def log_message(self, *a): pass
http.server.HTTPServer(("127.0.0.1", int(sys.argv[1])), H).serve_forever()
