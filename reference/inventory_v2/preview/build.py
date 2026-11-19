"""Builds the Inventory v2 preview pages with every picture and the game font inlined (one self-contained file each).

  python3 build.py   -> record.html (bare 1920x1080 canvas for the recorder) and index.html (src/page_head.html + page_body.html)
"""
import base64, os, json

HERE = os.path.dirname(os.path.abspath(__file__))
FONT = "/Applications/RobloxStudio.app/Contents/Resources/content/fonts/FredokaOne-Regular.ttf"
SOURCES = ("engine.js", "parts.js", "inks.js", "lobby.js", "lobby_scenes.js", "data.js", "skins.js", "inventory2.js", "scenes2.js", "main.js")


def b64(path):
    return base64.b64encode(open(path, "rb").read()).decode()


def assets_js():
    out = {}
    folder = os.path.join(HERE, "assets")
    for name in sorted(os.listdir(folder)):
        stem, ext = os.path.splitext(name)
        if ext == ".webp":
            out[stem] = "data:image/webp;base64," + b64(os.path.join(folder, name))
        elif ext == ".jpg":
            out[stem] = "data:image/jpeg;base64," + b64(os.path.join(folder, name))
    return "const ASSETS = " + json.dumps(out) + ";"


def sources():
    return "\n".join(open(os.path.join(HERE, "src", n), encoding="utf-8").read() for n in SOURCES)


def font_face():
    return "@font-face{font-family:FredokaOne;src:url(data:font/ttf;base64,%s) format('truetype');}" % b64(FONT)


def build_record():
    html = """<!doctype html><html><head><meta charset="utf-8"><title>Inventory recorder</title>
<style>%s html,body{margin:0;background:transparent;overflow:hidden} canvas{display:block}</style></head>
<body><canvas id="c" width="1920" height="1080"></canvas>
<script>%s</script>
<script>%s
window.ready = boot(document.getElementById("c")).then(() => { window.isReady = true; }).catch((e) => { window.loadError = String(e && e.stack || e); });
window.renderAt = (scene, t, opts) => { const r = renderFrame(scene, t, opts || {}); return { overlay: r.overlay, clip: r.clip, clipT: r.clipT }; };
window.sceneInfo = () => Object.fromEntries(Object.entries(SCENES).map(([k, s]) => [k, s.dur]));
window.stills = () => STILLS;
</script></body></html>""" % (font_face(), assets_js(), sources())
    open(os.path.join(HERE, "record.html"), "w", encoding="utf-8").write(html)
    return len(html)


def build_page():
    parts = [os.path.join(HERE, "src", n) for n in ("page_head.html", "page_body.html")]
    if not all(os.path.exists(p) for p in parts):
        return 0
    tpl = "".join(open(p, encoding="utf-8").read() for p in parts)
    html = (tpl.replace("/*FONTFACE*/", font_face())
               .replace("/*ASSETS*/", assets_js())
               .replace("/*SOURCES*/", sources()))
    open(os.path.join(HERE, "index.html"), "w", encoding="utf-8").write(html)
    return len(html)


if __name__ == "__main__":
    print("record.html", build_record() // 1024, "KB")
    n = build_page()
    if n:
        print("index.html", n // 1024, "KB")
