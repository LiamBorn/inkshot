"""Builds the loading screen v2 preview page with every picture, the letter layout and the game font inlined.

  python3 build.py   -> record.html (a bare 1920x1080 canvas the recorder drives)
"""
import base64, json, os

HERE = os.path.dirname(os.path.abspath(__file__))
FONT = "/Applications/RobloxStudio.app/Contents/Resources/content/fonts/FredokaOne-Regular.ttf"
LAYOUT = os.path.join(HERE, "..", "art", "nl_layout.json")


def b64(path):
    return base64.b64encode(open(path, "rb").read()).decode()


def assets_js():
    out = {}
    folder = os.path.join(HERE, "assets")
    for name in sorted(os.listdir(folder)):
        stem, ext = os.path.splitext(name)
        mime = {".webp": "image/webp", ".jpg": "image/jpeg", ".png": "image/png"}.get(ext)
        if mime:
            out[stem] = "data:%s;base64,%s" % (mime, b64(os.path.join(folder, name)))
    layout = json.load(open(LAYOUT))
    return "const ASSETS = " + json.dumps(out) + ";\nwindow.NL_LAYOUT = " + json.dumps(layout) + ";"


def main():
    src = open(os.path.join(HERE, "src", "main.js"), encoding="utf-8").read()
    face = "@font-face{font-family:FredokaOne;src:url(data:font/ttf;base64,%s) format('truetype');}" % b64(FONT)
    html = """<!doctype html><html><head><meta charset="utf-8"><title>Loading v2 recorder</title>
<style>%s html,body{margin:0;background:#000;overflow:hidden} canvas{display:block}</style></head>
<body><canvas id="c" width="1920" height="1080"></canvas>
<script>%s</script>
<script>%s
let CTX = null;
window.ready = boot(document.getElementById("c")).then((ctx) => { CTX = ctx; window.isReady = true; });
window.renderAt = (scene, t) => { renderFrame(CTX, scene, t); return true; };
window.sceneInfo = () => Object.fromEntries(Object.entries(SCENES).map(([k, s]) => [k, s.dur]));
window.stills = () => STILLS;
</script></body></html>""" % (face, assets_js(), src)
    open(os.path.join(HERE, "record.html"), "w", encoding="utf-8").write(html)
    print("record.html", len(html) // 1024, "KB")


main()
