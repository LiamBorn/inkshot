# Titles build helper A: localhost:8861 file server.
# GET serves files under build/A; POST /save/<relpath> writes the body to build/A/<relpath>.
import http.server, os, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
class H(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a, **k):
        super().__init__(*a, directory=ROOT, **k)
    def do_POST(self):
        if not self.path.startswith('/save/'):
            self.send_response(404); self.end_headers(); return
        rel = self.path[len('/save/'):]
        rel = os.path.normpath(rel)
        if rel.startswith('..') or os.path.isabs(rel):
            self.send_response(400); self.end_headers(); return
        n = int(self.headers.get('Content-Length', 0))
        data = self.rfile.read(n)
        p = os.path.join(ROOT, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, 'wb') as f:
            f.write(data)
        self.send_response(200); self.end_headers(); self.wfile.write(b'ok')
    def log_message(self, *a):
        pass
http.server.ThreadingHTTPServer(('127.0.0.1', 8861), H).serve_forever()
