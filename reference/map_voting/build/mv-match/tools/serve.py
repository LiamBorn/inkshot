#!/usr/bin/env python3
"""mv-match file server (port 8899): GET serves files under the mv-match folder; POST /save/<name> writes
the request body to pull/<name> (exact bytes). Used to pull live sources from Studio and to push checked
sources back (HttpService GetAsync / PostAsync from Edit mode)."""
import http.server
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PULL = os.path.join(ROOT, "pull")


class Handler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=ROOT, **kwargs)

    def do_POST(self):
        if not self.path.startswith("/save/"):
            self.send_response(404)
            self.end_headers()
            return
        name = os.path.basename(self.path[len("/save/"):])
        length = int(self.headers.get("Content-Length", "0"))
        body = self.rfile.read(length)
        os.makedirs(PULL, exist_ok=True)
        with open(os.path.join(PULL, name), "wb") as f:
            f.write(body)
        self.send_response(200)
        self.send_header("Content-Type", "text/plain")
        self.end_headers()
        self.wfile.write(("saved %s %d" % (name, len(body))).encode())

    def log_message(self, fmt, *args):
        sys.stderr.write("%s\n" % (fmt % args))


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8899
    http.server.ThreadingHTTPServer(("127.0.0.1", port), Handler).serve_forever()
