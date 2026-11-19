"""Local file server for Studio round trips (inventory v2 build).
GET  /<path>            serves files from reference/inventory_v2/build/ (push sources, plans)
POST /save?name=<file>  writes the request body to build/pull/<file> (pull sources out of Studio)
usage: python3 serve.py <port>"""
import http.server, os, sys, urllib.parse
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
class H(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a, **k):
        super().__init__(*a, directory=ROOT, **k)
    def do_POST(self):
        q = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query)
        name = os.path.basename(q.get("name", ["upload.bin"])[0])
        n = int(self.headers.get("Content-Length", 0))
        data = self.rfile.read(n)
        os.makedirs(os.path.join(ROOT, "pull"), exist_ok=True)
        open(os.path.join(ROOT, "pull", name), "wb").write(data)
        self.send_response(200); self.end_headers(); self.wfile.write(b"ok %d" % len(data))
    def log_message(self, *a):
        pass
http.server.ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1])), H).serve_forever()
