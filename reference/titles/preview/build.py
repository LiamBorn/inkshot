"""Builds record.html: a bare 1920x1080 canvas with the Roblox fonts and pictures inlined (one self-contained file).

  python3 build.py
"""
import base64, os, json

HERE = os.path.dirname(os.path.abspath(__file__))
RBX = "/Applications/RobloxStudio.app/Contents/Resources/content/fonts/"
FONTS = {
    "RbxFredoka": "FredokaOne-Regular.ttf",
    "RbxMontBold": "Montserrat-Bold.ttf",
    "RbxMontBlack": "Montserrat-Black.ttf",
    "RbxLuckiest": "LuckiestGuy-Regular.ttf",
    "RbxBangers": "Bangers-Regular.ttf",
    "RbxSarpanch": "Sarpanch-Bold.ttf",
    "RbxBuilderXB": "BuilderSans-ExtraBold.otf",
    "RbxBuilderB": "BuilderSans-Bold.otf",
    "RbxBuilderR": "BuilderSans-Regular.otf",
    "RbxBuilderExt": "BuilderExtended-Bold.otf",
    "RbxBuilderMono": "BuilderMono-Bold.otf",
    "RbxOswald": "Oswald-Bold.ttf",
    "RbxMerri": "Merriweather-Regular.ttf",
    "RbxTitillium": "TitilliumWeb-Bold.ttf",
    "RbxDenk": "DenkOne-Regular.ttf",
    "RbxGrenze": "GrenzeGotisch-Bold.ttf",
    "RbxArimo": "Arimo-Bold.ttf",
    "RbxMarker": "PermanentMarker-Regular.ttf",
    "RbxZekton": "zekton_rg.ttf",
    "RbxRoboto": "Roboto-Bold.ttf",
}


def b64(path):
    return base64.b64encode(open(path, "rb").read()).decode()


def font_faces():
    out = []
    for fam, file in FONTS.items():
        kind = "opentype" if file.endswith(".otf") else "truetype"
        mime = "font/otf" if file.endswith(".otf") else "font/ttf"
        out.append("@font-face{font-family:%s;src:url(data:%s;base64,%s) format('%s');}" % (fam, mime, b64(RBX + file), kind))
    return "\n".join(out)


def assets_js():
    out = {}
    folder = os.path.join(HERE, "assets")
    for name in sorted(os.listdir(folder)):
        stem, ext = os.path.splitext(name)
        mime = {".jpg": "image/jpeg", ".png": "image/png", ".webp": "image/webp"}.get(ext)
        if mime:
            out[stem] = "data:%s;base64,%s" % (mime, b64(os.path.join(folder, name)))
    return "const ASSETS = " + json.dumps(out) + ";"


def sources():
    return "\n".join(open(os.path.join(HERE, "src", n), encoding="utf-8").read() for n in ("engine.js", "tags.js", "tags2.js", "scenes.js", "main.js"))


def build_record():
    html = """<!doctype html><html><head><meta charset="utf-8"><title>Name tag recorder</title>
<style>%s html,body{margin:0;background:#000;overflow:hidden} canvas{display:block}</style></head>
<body><canvas id="c" width="1920" height="1080"></canvas>
<script>%s</script>
<script>%s
window.ready = boot(document.getElementById("c")).then(() => { window.isReady = true; });
window.renderAt = (scene, t) => { renderFrame(scene, t); return true; };
window.sceneInfo = () => Object.fromEntries(Object.entries(SCENES).map(([k, s]) => [k, s.dur]));
window.stills = () => STILLS;
</script></body></html>""" % (font_faces(), assets_js(), sources())
    open(os.path.join(HERE, "record.html"), "w", encoding="utf-8").write(html)
    return len(html)


if __name__ == "__main__":
    print("record.html", build_record() // 1024, "KB")
