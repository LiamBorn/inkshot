# hudnew-callouts bridge on 127.0.0.1:8866 (2026-10-16)
# POST /<dir>/<name>  saves the body to callouts/<dir>/<name> (dir in pull, after, new, specs)
# GET  /<dir>/<name>  serves callouts/<dir>/<name>
import http.server, os, urllib.parse
ROOT = os.path.dirname(os.path.abspath(__file__))
OK = ("pull", "after", "new", "specs", "before", "results")
class H(http.server.BaseHTTPRequestHandler):
    def _p(self):
        parts = urllib.parse.unquote(urllib.parse.urlparse(self.path).path).strip("/").split("/")
        if len(parts) != 2 or parts[0] not in OK: return None
        return os.path.join(ROOT, parts[0], os.path.basename(parts[1]))
    def do_POST(self):
        p = self._p(); body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        if not p: self.send_response(400); self.end_headers(); return
        open(p, "wb").write(body); self.send_response(200); self.end_headers(); self.wfile.write(b"ok %d" % len(body))
    def do_GET(self):
        p = self._p()
        if not p or not os.path.isfile(p): self.send_response(404); self.end_headers(); return
        data = open(p, "rb").read(); self.send_response(200); self.send_header("Content-Length", str(len(data))); self.end_headers(); self.wfile.write(data)
    def log_message(self, *a): pass
http.server.ThreadingHTTPServer(("127.0.0.1", 8866), H).serve_forever()
