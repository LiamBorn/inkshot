# Local transfer server between Studio (HttpService works against 127.0.0.1 in Edit mode) and disk.
#   python3 -I server.py <work dir> [port]      (default port 8812; pick a free one if a peer session uses it)
#   GET  /<file>   serves <work dir>/new/<file>   (sources to push, PNGs to upload with upload_image)
#   POST /<name>   saves the body to <work dir>/received/<name> (exact bytes: script sources pulled from Studio)
import http.server
import os
import sys

ROOT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
PORT = int(sys.argv[2]) if len(sys.argv) > 2 else 8812
RECV = os.path.join(ROOT, "received")
NEW = os.path.join(ROOT, "new")
os.makedirs(RECV, exist_ok=True)
os.makedirs(NEW, exist_ok=True)


class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        name = os.path.basename(self.path)
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        open(os.path.join(RECV, name), "wb").write(body)
        self.send_response(200)
        self.end_headers()
        self.wfile.write(b"ok %d" % len(body))

    def do_GET(self):
        path = os.path.join(NEW, os.path.basename(self.path))
        if not os.path.isfile(path):
            self.send_response(404)
            self.end_headers()
            return
        data = open(path, "rb").read()
        ctype = "image/png" if path.endswith(".png") else "text/plain; charset=utf-8"
        self.send_response(200)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *args):
        pass


print("serving", NEW, "and saving to", RECV, "on 127.0.0.1:%d" % PORT)
http.server.HTTPServer(("127.0.0.1", PORT), H).serve_forever()
