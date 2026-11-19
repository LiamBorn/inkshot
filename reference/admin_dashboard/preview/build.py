# Builds the Admin Dashboard plan page.
#   index.local.html - for a local http.server (relative files, module script)
#   index.html       - the page published as an Artifact: one file (art + font as data: URIs, scripts inlined);
#                      the videos are published next to it as separate files (videos/*.mp4, posters)
#   check.html       - index.html wrapped in a skeleton, for one headless look before publishing
#   record.html      - the bare 1920x1080 stage for tools/record.mjs
# Run: python3 build.py
import base64, io, os, re
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
rd = lambda p: open(os.path.join(HERE, p), encoding="utf-8").read()

page = rd("page.html").replace("<!--PLAN-->", rd("plan.html"))
page_css, stage_css = rd("page.css"), rd("stage.css")
kit, app = rd("src/kit.js"), rd("src/admin.js")
TITLE = "InkShot Admin Dashboard"
FONTS = '<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Fredoka+One&family=Nunito:wght@400;600;700;800&family=JetBrains+Mono:wght@400;600&display=swap">'
HEAD = '<meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">'
LOCAL_FONT = '<style>@font-face { font-family: "FredokaLocal"; src: url("fonts/FredokaOne-Regular.ttf") format("truetype"); font-display: block; }</style>'

open(os.path.join(HERE, "index.local.html"), "w", encoding="utf-8").write(f"""<!doctype html>
<html lang="en"><head>{HEAD}
<title>{TITLE}</title>
{FONTS}
{LOCAL_FONT}
<link rel="stylesheet" href="page.css"><link rel="stylesheet" href="stage.css">
</head><body>
{page}
<script type="module" src="src/admin.js"></script>
</body></html>
""")

def data_uri(rel, max_w=None, jpeg_q=None):
    path = os.path.join(HERE, rel)
    ext = rel.rsplit(".", 1)[1].lower()
    if max_w or jpeg_q:
        im = Image.open(path)
        if max_w and im.width > max_w:
            im = im.resize((max_w, round(im.height * max_w / im.width)), Image.LANCZOS)
        buf = io.BytesIO()
        if ext == "png":
            im.save(buf, "PNG", optimize=True); mime = "image/png"
        else:
            im.convert("RGB").save(buf, "JPEG", quality=jpeg_q or 84); mime = "image/jpeg"
        return f"data:{mime};base64," + base64.b64encode(buf.getvalue()).decode("ascii")
    mime = {"png": "image/png", "jpg": "image/jpeg", "jpeg": "image/jpeg", "webp": "image/webp", "ttf": "font/ttf"}[ext]
    return f"data:{mime};base64," + base64.b64encode(open(path, "rb").read()).decode("ascii")

used = sorted(set(re.findall(r'"((?:guns/)?[A-Za-z0-9_]+\.(?:png|webp|jpg))"', app)))
missing = [u for u in used if not os.path.exists(os.path.join(HERE, "art", u))]
if missing:
    raise SystemExit("missing art: " + ", ".join(missing))
assets = ",\n".join(f'  "{u}": "{data_uri("art/" + u, max_w=160 if u.startswith("guns/") else None)}"' for u in used)
font = data_uri("fonts/FredokaOne-Regular.ttf")
figs = sorted(set(re.findall(r'src="(art/[A-Za-z0-9_./-]+\.(?:png|jpg|webp))"', page)))
page_pub = page
for f in figs:
    page_pub = page_pub.replace(f'src="{f}"', f'src="{data_uri(f, max_w=1280, jpeg_q=82)}"')
page_pub = page_pub.replace('src="../videos/', 'src="videos/').replace('poster="../videos/', 'poster="videos/')

kit_inline = re.sub(r"^export\s+", "", kit, flags=re.M)
app_inline = re.sub(r'^import \* as K from "\./kit\.js";\s*$', "", app, flags=re.M)
names = sorted(set(re.findall(r"^(?:export\s+)?(?:const|function|class)\s+([A-Za-z_][A-Za-z0-9_]*)", kit, flags=re.M)))
script = kit_inline + "\nconst K = { " + ", ".join(names) + " };\n" + app_inline

pub = f"""<title>{TITLE}</title>
{FONTS}
<style>
@font-face {{ font-family: "FredokaLocal"; src: url("{font}") format("truetype"); font-display: block; }}
{page_css}
{stage_css}
</style>
{page_pub}
<script>window.ADMIN_ASSETS = {{
{assets}
}};</script>
<script type="module">
{script}
</script>
"""
open(os.path.join(HERE, "index.html"), "w", encoding="utf-8").write(pub)
open(os.path.join(HERE, "check.html"), "w", encoding="utf-8").write(f'<!doctype html>\n<html lang="en"><head>{HEAD}</head><body>\n' + pub + "\n</body></html>\n")
print("index.html", round(len(pub) / 1e6, 2), "MB;", len(used), "pictures +", len(figs), "figures inlined")
