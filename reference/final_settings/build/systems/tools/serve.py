#!/usr/bin/env python3
"""Systems session file server (port 8955): GET serves this systems/ folder (pushes),
POST /save?path=<relative path> writes the request body there (pulls of live sources)."""
import http.server, os, sys, urllib.parse

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 8955

class Handler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a, **k):
        super().__init__(*a, directory=ROOT, **k)

    def do_POST(self):
        query = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query)
        rel = (query.get("path") or [""])[0]
        target = os.path.normpath(os.path.join(ROOT, rel))
        if not rel or not target.startswith(ROOT + os.sep):
            self.send_response(400); self.end_headers(); return
        length = int(self.headers.get("Content-Length", "0"))
        body = self.rfile.read(length)
        os.makedirs(os.path.dirname(target), exist_ok=True)
        with open(target, "wb") as f:
            f.write(body)
        self.send_response(200); self.end_headers(); self.wfile.write(str(len(body)).encode())

    def log_message(self, *a):
        pass

http.server.ThreadingHTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
