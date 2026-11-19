# Studio <-> disk bridge for the Try-out session (127.0.0.1:8867).
# POST /save/<relpath>  body = file text  -> writes ../<relpath>
# GET  /get/<relpath>                     -> returns ../<relpath>
import http.server, os, sys
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
class H(http.server.BaseHTTPRequestHandler):
    def _path(self, prefix):
        rel = self.path[len(prefix):]
        p = os.path.abspath(os.path.join(ROOT, rel))
        if not p.startswith(ROOT):
            raise ValueError("outside root")
        return p
    def do_POST(self):
        if not self.path.startswith("/save/"):
            self.send_response(404); self.end_headers(); return
        n = int(self.headers.get("Content-Length", "0"))
        data = self.rfile.read(n)
        p = self._path("/save/")
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "wb") as f:
            f.write(data)
        self.send_response(200); self.end_headers(); self.wfile.write(b"ok %d" % len(data))
    def do_GET(self):
        if not self.path.startswith("/get/"):
            self.send_response(404); self.end_headers(); return
        p = self._path("/get/")
        if not os.path.exists(p):
            self.send_response(404); self.end_headers(); return
        with open(p, "rb") as f:
            data = f.read()
        self.send_response(200); self.send_header("Content-Length", str(len(data))); self.end_headers(); self.wfile.write(data)
    def log_message(self, *a):
        pass
http.server.ThreadingHTTPServer(("127.0.0.1", 8867), H).serve_forever()
