# Builds the Weapons plan page.
#   index.html - the page published as an Artifact: one file (art, figures and font as data: URIs, scripts inlined);
#                the videos and their posters are published next to it as separate files (videos/*)
#   check.html - index.html wrapped in a skeleton, for one local look before publishing
# The plan text is PLAN.md itself, turned into HTML here (headings, paragraphs, nested lists, tables, `code`, **bold**),
# so the page and the document can't drift apart. <!--fig:name--> lines in PLAN.md place the figures.
# record.html (the bare stage for tools/record.mjs) is hand-written and loads src/weapons.js directly.
# Run: python3 preview/build.py
import base64, html, os, re

HERE = os.path.dirname(os.path.abspath(__file__))
rd = lambda p: open(os.path.join(HERE, p), encoding="utf-8").read()

VIDEOS = [  # file stem, title, length, what it shows
    ("open", "Opening", "13 s", "WEAPONS in the lobby, the slime pours in, the list drop, hovers, the idle drips"),
    ("browse", "Tabs, filters, search", "28 s", "cards (stats re-count, the gun swaps), the four tabs, RARITY, OWNED, search across tabs"),
    ("buy", "Buying", "17 s", "short of coins (shake), then SURE?, coins fly, the ink drains, the padlock pops, EQUIP"),
    ("skins", "Skins", "17.5 s", "the AK's 14 real skins, a NEW one, equip, scrolling, IN CRATES, IN BUNDLE"),
    ("passives", "Passives + ⓘ", "22.6 s", "tooltips, locked, two at a time, the gold pour, NEW dots, green passive numbers"),
    ("preview", "PREVIEW + close", "15.5 s", "the ink-splat wipe into the try-out room and back, coin +, ✕ closes"),
    ("edge", "Edge cases", "16.5 s", "an empty search, a server refusal, clicks while BUYING, SOON, Back in steps"),
    ("gamepad", "Console", "21 s", "the focus ring, LB / RB, A to the buttons, passives by pad, B back and close"),
    ("goo", "Goo, slow motion", "58 s at 0.4×", "every goo effect slowed down, with its timing"),
]

def inline(t):
    t = html.escape(t, quote=False)
    t = re.sub(r"`([^`]+)`", r"<code>\1</code>", t)
    t = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", t)
    return t.replace("★", '<span class="star">★</span>')

LIST = re.compile(r"( *)([-*]|\d+\.) (.*)")

def render_list(block):
    items = []
    for ln in block:
        m = LIST.match(ln)
        if m: items.append([len(m.group(1)), m.group(2).endswith("."), m.group(3)])
        else: items[-1][2] += " " + ln.strip()
    def build(i, indent):
        tag = "ol" if items[i][1] else "ul"
        parts = [f'<{tag} class="tight">']
        while i < len(items) and items[i][0] >= indent:
            if items[i][0] > indent:
                sub, i = build(i, items[i][0])
                parts[-1] = parts[-1][: -len("</li>")] + sub + "</li>"
                continue
            parts.append("<li>" + inline(items[i][2]) + "</li>"); i += 1
        parts.append(f"</{tag}>")
        return "".join(parts), i
    return build(0, items[0][0])[0]

def render_table(rows):
    cells = [[c.strip() for c in r.strip().strip("|").split("|")] for r in rows]
    head, body = cells[0], cells[2:]
    th = "".join(f"<th>{inline(c)}</th>" for c in head)
    tb = "".join("<tr>" + "".join(f"<td>{inline(c)}</td>" for c in row) + "</tr>" for row in body)
    return f'<div class="tablewrap"><table><thead><tr>{th}</tr></thead><tbody>{tb}</tbody></table></div>'

def md_to_html(md, figs):
    lines, out, i = md.split("\n"), [], 0
    while i < len(lines):
        ln = lines[i]
        if not ln.strip() or ln.startswith("---"): i += 1; continue
        f = re.match(r"<!--fig:(\w+)-->", ln.strip())
        if f: out.append(figs[f.group(1)]); i += 1; continue
        h = re.match(r"(#{1,3}) (.*)", ln)
        if h:
            level, text = len(h.group(1)), h.group(2)
            if level > 1:
                n = re.match(r"(\d+)\.", text)
                hid = f' id="s{n.group(1)}"' if n and level == 2 else ""
                out.append(f"<h{level}{hid}>{inline(text)}</h{level}>")
            i += 1; continue
        if ln.startswith("|"):
            rows = []
            while i < len(lines) and lines[i].startswith("|"): rows.append(lines[i]); i += 1
            out.append(render_table(rows)); continue
        if LIST.match(ln):
            block = []
            while i < len(lines) and lines[i].strip() and (LIST.match(lines[i]) or lines[i].startswith(" ")):
                block.append(lines[i]); i += 1
            out.append(render_list(block)); continue
        para = []
        while i < len(lines) and lines[i].strip() and not re.match(r"(#{1,3} |\||---|<!--fig)", lines[i]) and not LIST.match(lines[i]):
            para.append(lines[i].strip()); i += 1
        out.append("<p>" + inline(" ".join(para)) + "</p>")
    return "\n".join(out)

def data_uri(rel, base=HERE):
    ext = rel.rsplit(".", 1)[1].lower()
    mime = MIME[ext]
    return f"data:{mime};base64," + base64.b64encode(open(os.path.join(base, rel), "rb").read()).decode("ascii")

MIME = {"png": "image/png", "jpg": "image/jpeg", "jpeg": "image/jpeg", "svg": "image/svg+xml", "ttf": "font/ttf", "webp": "image/webp"}

videos = '<div class="videos">' + "".join(
    f'<div class="video"><video controls preload="metadata" playsinline poster="../videos/poster_{v}.jpg" src="../videos/weapons_{v}.mp4"></video>'
    f'<div class="cap"><b>{html.escape(t)}</b><span>{html.escape(n)} · {html.escape(d)}</span></div></div>' for v, t, n, d in VIDEOS) + "</div>"
FIGS = {
    "compare": '<figure class="figs one"><img src="figs/compare.jpg" alt="Left: the Weapons frame as Figma renders it. Right: the preview of the same screen at rest with the game\'s weapons, stats and coins." loading="lazy">'
               "<figcaption>Left: your frame in Figma (1404:444). Right: the preview at rest, rebuilt from your own layers with the game's data.</figcaption></figure>",
    "phone": '<div class="figs two"><figure><img src="figs/phone_list.jpg" alt="Phone mock-up, list view: tabs, filters and a three-column grid of large cards on the left, a dark quick panel with the selected Ink Shotgun, its gun and EQUIP and DETAILS buttons on the right." loading="lazy">'
             "<figcaption>List view: 3 columns of big cards, a quick panel (gun, name, EQUIP or the price, DETAILS).</figcaption></figure>"
             '<figure><img src="figs/phone_sheet.jpg" alt="Phone mock-up, details sheet: a dark sheet with a pink goo edge slid up over the grid, showing the name, tags, four stat bars, the level and passive badges, the gun and EQUIP, SKINS and PREVIEW buttons." loading="lazy">'
             "<figcaption>DETAILS slides the sheet up: stats, level and passives, SKINS, PREVIEW; drag down or ✕ closes it.</figcaption></figure></div>",
    "videos": "",
}

plan_md = open(os.path.join(HERE, "..", "PLAN.md"), encoding="utf-8").read()
plan_md = plan_md.split("\n", 1)[1]  # the page has its own title
plan_html = rd("plan.html").replace("<!--VIDEOS-->", videos) + '\n<h2 id="about">About this plan</h2>\n' + md_to_html(plan_md, FIGS)
page = rd("page.html").replace("<!--PLAN-->", plan_html)
page_css, stage_css = rd("page.css"), rd("stage.css")
data = re.sub(r"^export ", "", rd("src/data.js"), flags=re.M)
app = re.sub(r"^import .*?;\n", "", rd("src/weapons.js"), flags=re.M)
bundle = data + "\n" + app

FONTS = '<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Fredoka:wght@500;600&family=Nunito:wght@400;600;700;800&family=JetBrains+Mono:wght@400;600&display=swap">'
HEAD = '<meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">'

# every picture under art/ (the engine builds some names at run time: drip_${i}.svg, card_${rarity}.svg, pas/<icon>.svg)
art = sorted(os.path.relpath(os.path.join(d, f), os.path.join(HERE, "art"))
             for d, _, fs in os.walk(os.path.join(HERE, "art")) for f in fs if f.rsplit(".", 1)[-1].lower() in MIME)
named = set(re.findall(r'"([A-Za-z0-9_/.-]+\.(?:png|jpg|svg|webp))"', bundle))
missing = sorted(n for n in named if n not in art)
if missing:
    raise SystemExit("missing art: " + ", ".join(missing))
assets = ",\n".join(f'  "{u}": "{data_uri("art/" + u)}"' for u in art)
figs = sorted(set(re.findall(r'src="(figs/[A-Za-z0-9_./-]+\.(?:png|jpg))"', page)))
pub_page = page
for f in figs:
    pub_page = pub_page.replace(f'src="{f}"', f'src="{data_uri(f)}"')
pub_page = pub_page.replace('src="../videos/', 'src="videos/').replace('poster="../videos/', 'poster="videos/')
font = data_uri("fonts/FredokaOne-Regular.ttf")

pub = f"""<title>Weapons Screen Plan</title>
{FONTS}
<style>
@font-face {{ font-family: "FredokaLocal"; src: url("{font}") format("truetype"); font-display: block; }}
{page_css}
{stage_css}
</style>
{pub_page}
<script>window.LO_ASSETS = {{
{assets}
}};</script>
<script type="module">
{bundle}
</script>
"""
open(os.path.join(HERE, "index.html"), "w", encoding="utf-8").write(pub)
open(os.path.join(HERE, "check.html"), "w", encoding="utf-8").write(f'<!doctype html>\n<html lang="en"><head>{HEAD}</head><body>\n{pub}\n</body></html>\n')
print("index.html", round(len(pub) / 1e6, 2), "MB;", len(art), "pictures +", len(figs), "figures inlined;", len(VIDEOS), "videos linked")
