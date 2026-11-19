# InkShot Settings build, settings-zoom session (2026-10-15). Studio <-> disk bridge on 127.0.0.1:8947.
# GET  /<file>   serves zoom/new/<file> (sources to push into Studio)
# POST /<name>   saves the body to zoom/received/<name> (exact bytes)
import http.server, os, urllib.parse
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RECV, NEW = os.path.join(ROOT, "received"), os.path.join(ROOT, "new")
for d in (RECV, NEW):
    os.makedirs(d, exist_ok=True)
class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        path = urllib.parse.unquote(self.path)
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        open(os.path.join(RECV, os.path.basename(path)), "wb").write(body)
        self.send_response(200); self.end_headers(); self.wfile.write(b"ok %d" % len(body))
    def do_GET(self):
        p = os.path.join(NEW, os.path.basename(urllib.parse.unquote(self.path)))
        if not os.path.isfile(p):
            self.send_response(404); self.end_headers(); return
        data = open(p, "rb").read()
        self.send_response(200); self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(data))); self.end_headers(); self.wfile.write(data)
    def log_message(self, *a): pass
http.server.ThreadingHTTPServer(("127.0.0.1", 8947), H).serve_forever()
