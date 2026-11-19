# Saves the body of each POST /<name> to the folder given as argv[1] (Studio -> disk, exact bytes).
import http.server, os, sys
DIR = os.path.abspath(sys.argv[1]); PORT = int(sys.argv[2])
os.makedirs(DIR, exist_ok=True)
class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        name = os.path.basename(self.path)
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        open(os.path.join(DIR, name), "wb").write(body)
        self.send_response(200); self.end_headers(); self.wfile.write(b"ok %d" % len(body))
    def log_message(self, *a): pass
http.server.HTTPServer(("127.0.0.1", PORT), H).serve_forever()
