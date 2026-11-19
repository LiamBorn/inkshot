# POST /<name> saves the body to ../received/<name> (Studio -> disk, exact bytes);
# GET /<path> serves ../<path> (disk -> Studio). Port 8841.
import http.server, os
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RECV = os.path.join(ROOT, "received")
os.makedirs(RECV, exist_ok=True)
class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        name = os.path.basename(self.path)
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        open(os.path.join(RECV, name), "wb").write(body)
        self.send_response(200); self.end_headers(); self.wfile.write(b"ok %d" % len(body))
    def do_GET(self):
        p = os.path.normpath(os.path.join(ROOT, self.path.lstrip("/")))
        if not p.startswith(ROOT) or not os.path.isfile(p):
            self.send_response(404); self.end_headers(); return
        data = open(p, "rb").read()
        self.send_response(200); self.send_header("Content-Length", str(len(data))); self.end_headers(); self.wfile.write(data)
    def log_message(self, *a): pass
http.server.HTTPServer(("127.0.0.1", 8841), H).serve_forever()
