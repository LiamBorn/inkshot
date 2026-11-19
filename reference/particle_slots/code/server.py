# GET /<file> serves code/new/<file>; POST /<name> saves the body to code/received/<name> (exact bytes).
# Port 8841 (8812 = shot_vfx, 8827 = coin_assist, 8831 = weapon_showroom).
import http.server, os
ROOT = os.path.dirname(os.path.abspath(__file__))
RECV = os.path.join(ROOT, "received"); NEW = os.path.join(ROOT, "new")
os.makedirs(RECV, exist_ok=True); os.makedirs(NEW, exist_ok=True)
class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        name = os.path.basename(self.path)
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        open(os.path.join(RECV, name), "wb").write(body)
        self.send_response(200); self.end_headers(); self.wfile.write(b"ok %d" % len(body))
    def do_GET(self):
        p = os.path.join(NEW, os.path.basename(self.path))
        if not os.path.isfile(p):
            self.send_response(404); self.end_headers(); return
        data = open(p, "rb").read()
        self.send_response(200); self.send_header("Content-Type", "text/plain; charset=utf-8"); self.send_header("Content-Length", str(len(data))); self.end_headers(); self.wfile.write(data)
    def log_message(self, *a): pass
http.server.HTTPServer(("127.0.0.1", 8841), H).serve_forever()
