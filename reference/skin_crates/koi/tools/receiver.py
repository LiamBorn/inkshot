# Saves POST bodies to ../mesh/<path>. Run: python3 receiver.py  (127.0.0.1:8876)
import http.server, os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "mesh")
class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        n = int(self.headers.get("Content-Length", 0)); body = self.rfile.read(n)
        name = os.path.basename(self.path.strip("/")) or "post.bin"
        with open(os.path.join(OUT, name), "wb") as f: f.write(body)
        self.send_response(200); self.end_headers(); self.wfile.write(b"ok %d" % n)
    def log_message(self, *a): pass
http.server.ThreadingHTTPServer(("127.0.0.1", 8876), H).serve_forever()
