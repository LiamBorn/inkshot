"""Local file server for the HUD cleanup (copy of roblox-ui-go-live/scripts/serve.py; `dir` may be a nested
relative path such as backup/scripts, normalised so it can never leave the root).

  python3 serve.py <port> <root>

  GET  /<path>                            serves <root>/<path> (Studio: HttpService:GetAsync)
  POST /save?name=<file>[&dir=<subdir>]   writes the body to <root>/<subdir or "pull">/<file>, answers "ok <bytes>"
"""
import http.server
import os
import sys
import urllib.parse

if len(sys.argv) < 3:
    sys.exit(__doc__)
PORT, ROOT = int(sys.argv[1]), os.path.abspath(sys.argv[2])


def safe_dir(sub):
    parts = [p for p in sub.replace("\\", "/").split("/") if p not in ("", ".", "..")]
    return os.path.join(ROOT, *parts) if parts else os.path.join(ROOT, "pull")


class Handler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a, **k):
        super().__init__(*a, directory=ROOT, **k)

    def do_POST(self):
        query = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query)
        name = os.path.basename(query.get("name", ["upload.bin"])[0]) or "upload.bin"
        folder = safe_dir(query.get("dir", ["pull"])[0])
        data = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        os.makedirs(folder, exist_ok=True)
        with open(os.path.join(folder, name), "wb") as f:
            f.write(data)
        self.send_response(200)
        self.end_headers()
        self.wfile.write(b"ok %d" % len(data))

    def end_headers(self):
        self.send_header("Cache-Control", "no-store")
        super().end_headers()

    def log_message(self, *a):
        pass


http.server.ThreadingHTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
