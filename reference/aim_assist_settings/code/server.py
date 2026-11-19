# Aim assist + settings visibility (2026-10-11). Studio <-> disk bridge on 127.0.0.1:8871.
# POST /before/<name> or /after/<name> saves the body (exact bytes) to code/before|after/<name>.
# GET  /new/<name> serves code/new/<name>.
import http.server, os, urllib.parse
ROOT = os.path.dirname(os.path.abspath(__file__))
for d in ("before", "after", "new"):
    os.makedirs(os.path.join(ROOT, d), exist_ok=True)
class H(http.server.BaseHTTPRequestHandler):
    def _target(self):
        parts = urllib.parse.unquote(self.path).strip("/").split("/", 1)
        if len(parts) != 2 or parts[0] not in ("before", "after", "new"):
            return None
        return os.path.join(ROOT, parts[0], os.path.basename(parts[1]))
    def do_POST(self):
        t = self._target()
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        if t is None:
            self.send_response(400); self.end_headers(); return
        open(t, "wb").write(body)
        self.send_response(200); self.end_headers(); self.wfile.write(b"ok %d" % len(body))
    def do_GET(self):
        t = self._target()
        if t is None or not os.path.isfile(t):
            self.send_response(404); self.end_headers(); return
        data = open(t, "rb").read()
        self.send_response(200); self.send_header("Content-Length", str(len(data))); self.end_headers(); self.wfile.write(data)
    def log_message(self, *a): pass
http.server.ThreadingHTTPServer(("127.0.0.1", 8871), H).serve_forever()
