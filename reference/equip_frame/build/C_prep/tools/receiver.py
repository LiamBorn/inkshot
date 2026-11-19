# C_prep snapshot receiver (2026-10-13). POST /<name> saves the body to ../snapshots/<name> (exact bytes).
import http.server, os, sys, urllib.parse
PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 8894
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "snapshots")
class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        name = os.path.basename(urllib.parse.unquote(self.path))
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        open(os.path.join(OUT, name), "wb").write(body)
        self.send_response(200); self.end_headers(); self.wfile.write(b"ok %d" % len(body))
    def log_message(self, *a): pass
http.server.ThreadingHTTPServer(("127.0.0.1", PORT), H).serve_forever()
