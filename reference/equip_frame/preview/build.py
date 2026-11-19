# Builds the Equip frame preview page.
#   index.local.html  - for a local http.server (relative files, module script)
#   index.html        - the page published as an Artifact: one self-contained file (art + font as data: URIs,
#                       scripts inlined; the publish step adds the doctype/head/body skeleton)
#   check.html        - index.html wrapped in a skeleton, for one headless look before publishing
# Run: python3 build.py   (plain python3: PIL is not needed here)
import base64, os, re

HERE = os.path.dirname(os.path.abspath(__file__))
rd = lambda p: open(os.path.join(HERE, p), encoding="utf-8").read()

page = rd("page.html")
plan = rd("plan.html") if os.path.exists(os.path.join(HERE, "plan.html")) else ""
page = page.replace("<!--PLAN-->", plan)
page_css, stage_css = rd("page.css"), rd("stage.css")
kit, app = rd("src/kit.js"), rd("src/equip.js")

FONTS = '<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Fredoka+One&family=Nunito:wght@400;600;700;800&family=JetBrains+Mono:wght@400;600&display=swap">'

# ---- local page
local = f"""<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>InkShot Equip Frame</title>
{FONTS}
<style>@font-face {{ font-family: "FredokaLocal"; src: url("fonts/FredokaOne-Regular.ttf") format("truetype"); font-display: block; }}</style>
<link rel="stylesheet" href="page.css"><link rel="stylesheet" href="stage.css">
</head><body>
{page}
<script type="module" src="src/equip.js"></script>
</body></html>
"""
open(os.path.join(HERE, "index.local.html"), "w", encoding="utf-8").write(local)

# ---- published page
def data_uri(rel):
    ext = rel.rsplit(".", 1)[1].lower()
    mime = {"png": "image/png", "jpg": "image/jpeg", "jpeg": "image/jpeg", "webp": "image/webp", "ttf": "font/ttf"}[ext]
    b = open(os.path.join(HERE, rel), "rb").read()
    return f"data:{mime};base64," + base64.b64encode(b).decode("ascii")

used = set(re.findall(r'"((?:guns/)?[A-Za-z0-9_]+\.(?:png|webp|jpg))"', app))
used |= {"card_shine.webp"}
missing = [u for u in used if not os.path.exists(os.path.join(HERE, "art", u))]
if missing:
    raise SystemExit("missing art: " + ", ".join(sorted(missing)))
assets = ",\n".join(f'  "{u}": "{data_uri("art/" + u)}"' for u in sorted(used))
font = data_uri("fonts/FredokaOne-Regular.ttf")

kit_inline = re.sub(r"^export\s+", "", kit, flags=re.M)
app_inline = re.sub(r'^import \* as K from "\./kit\.js";\s*$', "", app, flags=re.M)
names = sorted(set(re.findall(r"^(?:export\s+)?(?:const|function|class)\s+([A-Za-z_][A-Za-z0-9_]*)", kit, flags=re.M)))
shim = "const K = { " + ", ".join(names) + " };"
script = kit_inline + "\n" + shim + "\n" + app_inline

pub = f"""<title>InkShot Equip Frame</title>
{FONTS}
<style>
@font-face {{ font-family: "FredokaLocal"; src: url("{font}") format("truetype"); font-display: block; }}
{page_css}
{stage_css}
</style>
{page}
<script>window.EQUIP_ASSETS = {{
{assets}
}};</script>
<script type="module">
{script}
</script>
"""
open(os.path.join(HERE, "index.html"), "w", encoding="utf-8").write(pub)
check = '<!doctype html>\n<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover"></head><body>\n' + pub + "\n</body></html>\n"
open(os.path.join(HERE, "check.html"), "w", encoding="utf-8").write(check)
print("index.html", round(len(pub) / 1e6, 2), "MB;", len(used), "pictures inlined;", "plan section", "yes" if plan else "no")
