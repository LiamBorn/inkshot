# Local bridge for Studio <-> disk transfers (FPS template port).
# POST /save?path=rel/path  -> writes body under ROOT
# GET  /<rel/path>          -> serves files under ROOT
import http.server, os, sys, urllib.parse
ROOT = os.path.abspath(sys.argv[1])
PORT = int(sys.argv[2])
class H(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a, **k):
        super().__init__(*a, directory=ROOT, **k)
    def do_POST(self):
        u = urllib.parse.urlparse(self.path)
        q = urllib.parse.parse_qs(u.query)
        rel = q.get("path", [""])[0]
        n = int(self.headers.get("Content-Length", "0"))
        body = self.rfile.read(n)
        dest = os.path.abspath(os.path.join(ROOT, rel))
        if not dest.startswith(ROOT + os.sep) or not rel:
            self.send_response(400); self.end_headers(); return
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        with open(dest, "wb") as f:
            f.write(body)
        self.send_response(200); self.end_headers(); self.wfile.write(b"ok %d" % len(body))
    def log_message(self, *a):
        pass
http.server.ThreadingHTTPServer(("127.0.0.1", PORT), H).serve_forever()
