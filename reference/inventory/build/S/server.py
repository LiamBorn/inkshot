# Inventory helper S bridge (2026-10-13): GET /<name> serves build/S/new/<name>; POST /save/<dir>/<name> writes the body to build/S/<dir>/<name>
import http.server, os
ROOT = os.path.dirname(os.path.abspath(__file__))
DIRS = ('before', 'after', 'tmp', 'pull', 'staged')
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        name = os.path.basename(self.path.lstrip('/'))
        p = os.path.join(ROOT, 'new', name)
        if not os.path.isfile(p):
            self.send_response(404); self.end_headers(); return
        data = open(p, 'rb').read()
        self.send_response(200); self.send_header('Content-Type', 'text/plain; charset=utf-8'); self.send_header('Content-Length', str(len(data))); self.end_headers(); self.wfile.write(data)
    def do_POST(self):
        parts = self.path.strip('/').split('/')
        if len(parts) != 3 or parts[0] != 'save' or parts[1] not in DIRS:
            self.send_response(400); self.end_headers(); return
        n = int(self.headers.get('Content-Length', '0'))
        body = self.rfile.read(n)
        os.makedirs(os.path.join(ROOT, parts[1]), exist_ok=True)
        open(os.path.join(ROOT, parts[1], os.path.basename(parts[2])), 'wb').write(body)
        self.send_response(200); self.end_headers(); self.wfile.write(b'ok')
    def log_message(self, *a): pass
http.server.ThreadingHTTPServer(('127.0.0.1', 8897), H).serve_forever()
