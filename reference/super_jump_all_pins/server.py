# GET /<path> serves this folder; POST /<name> saves the body (Studio -> disk, exact bytes) to before/<name>,
# or to after/<rest> when the name starts with "after_". Port 8873.
import http.server, os
ROOT = os.path.dirname(os.path.abspath(__file__))
for sub in ("before", "after"):
    os.makedirs(os.path.join(ROOT, sub), exist_ok=True)
class H(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a, **k):
        super().__init__(*a, directory=ROOT, **k)
    def do_POST(self):
        name = os.path.basename(self.path)
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        if name.startswith("after_"):
            path = os.path.join(ROOT, "after", name[len("after_"):])
        else:
            path = os.path.join(ROOT, "before", name)
        open(path, "wb").write(body)
        self.send_response(200); self.end_headers(); self.wfile.write(b"ok %d" % len(body))
    def log_message(self, *a): pass
http.server.ThreadingHTTPServer(("127.0.0.1", 8873), H).serve_forever()
