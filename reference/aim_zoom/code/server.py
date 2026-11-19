# GET /<file> serves code/new/<file>; POST /<name> saves the body to code/received/<name> (exact bytes).
# POST /mirror/<dotted.path>.lua saves into code/mirror/ (a read-only snapshot of the place's scripts).
import http.server, os, urllib.parse
ROOT = os.path.dirname(os.path.abspath(__file__))
RECV = os.path.join(ROOT, "received"); NEW = os.path.join(ROOT, "new"); MIRROR = os.path.join(ROOT, "mirror")
for d in (RECV, NEW, MIRROR):
    os.makedirs(d, exist_ok=True)
class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        path = urllib.parse.unquote(self.path)
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        if path.startswith("/mirror/"):
            target = os.path.join(MIRROR, os.path.basename(path))
        else:
            target = os.path.join(RECV, os.path.basename(path))
        open(target, "wb").write(body)
        self.send_response(200); self.end_headers(); self.wfile.write(b"ok %d" % len(body))
    def do_GET(self):
        p = os.path.join(NEW, os.path.basename(urllib.parse.unquote(self.path)))
        if not os.path.isfile(p):
            self.send_response(404); self.end_headers(); return
        data = open(p, "rb").read()
        self.send_response(200); self.send_header("Content-Type", "text/plain; charset=utf-8"); self.send_header("Content-Length", str(len(data))); self.end_headers(); self.wfile.write(data)
    def log_message(self, *a): pass
http.server.HTTPServer(("127.0.0.1", 8823), H).serve_forever()
