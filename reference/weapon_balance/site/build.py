#!/usr/bin/env python3
"""Build site/index.html: page.html with the style, the model, the sheet, the live data and the app inlined."""
import json, os
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
def read(*p):
    with open(os.path.join(*p), encoding="utf-8") as f:
        return f.read()
page = read(HERE, "src", "page.html")
data = json.loads(read(ROOT, "audit", "current.json"))
data.pop("Xp", None)
parts = {
    "/*@@STYLE@@*/": read(HERE, "src", "style.css"),
    "/*@@MODEL@@*/": read(ROOT, "model", "balance.cjs"),
    "/*@@SHEET@@*/": read(ROOT, "model", "sheet.cjs"),
    "/*@@DATA@@*/": json.dumps(data, separators=(",", ":")),
    "/*@@APP@@*/": read(HERE, "src", "app.js"),
}
for k, v in parts.items():
    assert k in page, k
    if "</script" in v.lower() and k != "/*@@STYLE@@*/":
        raise SystemExit(f"{k} contains </script")
    page = page.replace(k, v)
out = os.path.join(HERE, "index.html")
with open(out, "w", encoding="utf-8") as f:
    f.write(page)
print("wrote", out, len(page.encode("utf-8")), "bytes")
