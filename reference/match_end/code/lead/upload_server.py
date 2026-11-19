# Saves the body of each POST /<name> to code/lead/before/<name> (Studio -> disk, exact bytes). Port 8826.
import http.server, os
DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "before")
os.makedirs(DIR, exist_ok=True)
class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        name = os.path.basename(self.path)
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        open(os.path.join(DIR, name), "wb").write(body)
        self.send_response(200); self.end_headers(); self.wfile.write(b"ok %d" % len(body))
    def log_message(self, *a): pass
http.server.HTTPServer(("127.0.0.1", 8826), H).serve_forever()
