# Weapons redesign (2026-10-13). Studio <-> disk bridge on 127.0.0.1:8871.
# GET  /<file>          serves code/new/<file> (sources to push into Studio)
# GET  /before/<file>   serves code/before/<file> (the pulled originals; rollback.lua)
# POST /mirror_batch    JSON {"<dotted.path>": "<source>", ...} -> code/mirror/<dotted.path>.lua (read-only snapshot)
# POST /<name>          saves the body to code/received/<name> (exact bytes)
import http.server, json, os, urllib.parse
ROOT = os.path.dirname(os.path.abspath(__file__))
RECV, NEW, MIRROR, BEFORE = (os.path.join(ROOT, d) for d in ("received", "new", "mirror", "before"))
for d in (RECV, NEW, MIRROR):
    os.makedirs(d, exist_ok=True)
class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        path = urllib.parse.unquote(self.path.split("?")[0])
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        if path == "/mirror_batch":
            batch = json.loads(body.decode("utf-8"))
            for name, src in batch.items():
                open(os.path.join(MIRROR, os.path.basename(name) + ".lua"), "w", encoding="utf-8", newline="").write(src)
            msg = b"ok %d" % len(batch)
        else:
            open(os.path.join(RECV, os.path.basename(path)), "wb").write(body)
            msg = b"ok %d" % len(body)
        self.send_response(200); self.end_headers(); self.wfile.write(msg)
    def do_GET(self):
        path = urllib.parse.unquote(self.path.split("?")[0])
        p = os.path.join(BEFORE if path.startswith("/before/") else NEW, os.path.basename(path))
        if not os.path.isfile(p):
            self.send_response(404); self.end_headers(); return
        data = open(p, "rb").read()
        self.send_response(200); self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(data))); self.end_headers(); self.wfile.write(data)
    def log_message(self, *a): pass
http.server.ThreadingHTTPServer(("127.0.0.1", 8871), H).serve_forever()
