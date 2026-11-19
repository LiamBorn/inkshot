"""Tiny localhost file exchange for Studio (HttpService) — python3 receiver.py <port> <dir>

POST /put?name=<file>  saves the body to <dir>/<file>   (Studio -> disk: exact source pulls)
GET  /get?name=<file>  serves <dir>/<file>              (disk -> Studio: whole new scripts)
Only plain file names (no slashes) are accepted. Bound to 127.0.0.1.
"""
import os
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.parse import parse_qs, urlparse

PORT = int(sys.argv[1])
ROOT = os.path.abspath(sys.argv[2])


def target(path: str):
    query = parse_qs(urlparse(path).query)
    name = (query.get("name") or [""])[0]
    if not name or "/" in name or "\\" in name or name.startswith("."):
        return None
    return os.path.join(ROOT, name)


class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        file = target(self.path)
        length = int(self.headers.get("Content-Length", "0"))
        body = self.rfile.read(length)
        if file is None:
            self.send_response(400)
            self.end_headers()
            return
        with open(file, "wb") as out:
            out.write(body)
        self.send_response(200)
        self.end_headers()
        self.wfile.write(str(len(body)).encode())

    def do_GET(self):
        file = target(self.path)
        if file is None or not os.path.isfile(file):
            self.send_response(404)
            self.end_headers()
            return
        data = open(file, "rb").read()
        self.send_response(200)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *args):
        pass


HTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
