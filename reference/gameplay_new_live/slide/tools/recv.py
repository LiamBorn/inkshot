# Tiny local receiver: Studio POSTs script sources here (path = target file name, ?dir=before|after).
# GET serves files from the serve dir (pushing new sources into Studio).
import http.server, os, sys, urllib.parse
ROOT = sys.argv[1]
SERVE = sys.argv[2]
PORT = int(sys.argv[3])
class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        u = urllib.parse.urlparse(self.path)
        q = urllib.parse.parse_qs(u.query)
        d = q.get("dir", ["pull"])[0]
        name = os.path.basename(u.path)
        n = int(self.headers.get("Content-Length", 0))
        data = self.rfile.read(n)
        os.makedirs(os.path.join(ROOT, d), exist_ok=True)
        with open(os.path.join(ROOT, d, name), "wb") as f:
            f.write(data)
        self.send_response(200); self.end_headers(); self.wfile.write(b"ok")
    def do_GET(self):
        name = os.path.basename(urllib.parse.urlparse(self.path).path)
        p = os.path.join(SERVE, name)
        if not os.path.isfile(p):
            self.send_response(404); self.end_headers(); return
        data = open(p, "rb").read()
        self.send_response(200); self.send_header("Content-Length", str(len(data))); self.end_headers(); self.wfile.write(data)
    def log_message(self, *a): pass
http.server.HTTPServer(("127.0.0.1", PORT), H).serve_forever()
