import http.server, os, sys, json
ROOT = sys.argv[2]
class H(http.server.SimpleHTTPRequestHandler):
    def do_POST(self):
        n = int(self.headers.get('Content-Length', 0))
        body = self.rfile.read(n)
        name = self.path.strip('/').replace('/', '_')
        os.makedirs(ROOT, exist_ok=True)
        with open(os.path.join(ROOT, name), 'wb') as f:
            f.write(body)
        self.send_response(200); self.end_headers(); self.wfile.write(b'ok')
    def log_message(self, *a): pass
os.chdir(os.path.dirname(os.path.abspath(__file__)) + '/..')
http.server.ThreadingHTTPServer(('127.0.0.1', int(sys.argv[1])), H).serve_forever()
