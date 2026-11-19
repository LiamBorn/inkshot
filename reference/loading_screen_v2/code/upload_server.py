# Saves the body of each POST /<name> to code/received/<name> (Studio -> disk, exact bytes).
# GET serves files from code/ (disk -> Studio).
import http.server, os
ROOT = os.path.dirname(os.path.abspath(__file__))
DIR = os.path.join(ROOT, "received")
os.makedirs(DIR, exist_ok=True)
class H(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a, **k):
        super().__init__(*a, directory=ROOT, **k)
    def do_POST(self):
        name = os.path.basename(self.path)
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        open(os.path.join(DIR, name), "wb").write(body)
        self.send_response(200); self.end_headers(); self.wfile.write(b"ok %d" % len(body))
    def log_message(self, *a): pass
http.server.ThreadingHTTPServer(("127.0.0.1", 8798), H).serve_forever()
