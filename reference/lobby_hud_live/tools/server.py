# GET serves files under the lobby_hud_live folder; POST /pull/<name> saves the body to code/base/<name> (Studio -> disk).
import http.server, os, sys
ROOT = os.path.abspath(sys.argv[1]); PORT = int(sys.argv[2])
class H(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a, **k): super().__init__(*a, directory=ROOT, **k)
    def do_POST(self):
        name = os.path.basename(self.path)
        sub = "base" if self.path.startswith("/pull/") else "captures"
        d = os.path.join(ROOT, "code", sub) if sub == "base" else os.path.join(ROOT, "captures")
        os.makedirs(d, exist_ok=True)
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        open(os.path.join(d, name), "wb").write(body)
        self.send_response(200); self.end_headers(); self.wfile.write(b"ok %d" % len(body))
    def log_message(self, *a): pass
http.server.ThreadingHTTPServer(("127.0.0.1", PORT), H).serve_forever()
