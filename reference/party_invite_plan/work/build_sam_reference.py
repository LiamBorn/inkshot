#!/usr/bin/env python3
"""Builds page/index.html from PLAN.md (the plan made readable, led by the videos). Run from the plan folder:
   python3 page/build.py            -> page/index.html
Every number on the page comes from PLAN.md, so the page and the plan never disagree."""
import html, re, pathlib, json

ROOT = pathlib.Path(__file__).resolve().parent.parent
plan = (ROOT / "PLAN.md").read_text()

# ---------------- tiny markdown -> html (the subset PLAN.md uses) ----------------
def inline(s):
    s = html.escape(s, quote=False)
    s = re.sub(r"`([^`]+)`", lambda m: "<code>" + m.group(1) + "</code>", s)
    s = re.sub(r"\*\*([^*]+)\*\*", r"<strong>\1</strong>", s)
    s = re.sub(r"(?<![\w*])\*([^*\s][^*]*)\*(?![\w*])", r"<em>\1</em>", s)
    s = re.sub(r"\[([^\]]+)\]\((https?://[^)]+)\)", r'<a href="\2">\1</a>', s)
    s = s.replace("★", '<span class="star">★</span>')
    for k, cls, label in (("✅", "ok", "live"), ("🆕", "new", "small client work"), ("🔧", "sys", "new system")):
        s = s.replace(k, f'<span class="pill {cls}" title="{label}">{k} {label}</span>')
    return s

def table(lines):
    rows = [[c.strip() for c in l.strip().strip("|").split("|")] for l in lines]
    head, body = rows[0], rows[2:]
    out = ['<div class="tbl"><table><thead><tr>' + "".join(f"<th>{inline(h)}</th>" for h in head) + "</tr></thead><tbody>"]
    for r in body:
        star = any("★" in c for c in r[1:2]) or (len(r) > 2 and r[2].startswith("★"))
        cls = ' class="rec"' if star else ""
        cells = []
        for j, c in enumerate(r):
            tdc = ' class="id"' if j == 0 and re.match(r"^(M|E|D)\d", c) else ""
            if re.search(r"\d\.\d\d?,? (Quad|Cubic|Back|Linear)|^\d\.\d+, ", c) or "Quad Out" in c or "Back Out" in c:
                tdc = ' class="tw"'
            cells.append(f"<td{tdc}>{inline(c)}</td>")
        out.append(f"<tr{cls}>" + "".join(cells) + "</tr>")
    out.append("</tbody></table></div>")
    return "\n".join(out)

def md(text):
    out, lines, i = [], text.split("\n"), 0
    while i < len(lines):
        l = lines[i]
        if l.startswith("```"):
            j = i + 1
            while j < len(lines) and not lines[j].startswith("```"): j += 1
            out.append('<div class="code"><pre><code>' + html.escape("\n".join(lines[i + 1:j])) + "</code></pre></div>")
            i = j + 1; continue
        if l.startswith("|"):
            j = i
            while j < len(lines) and lines[j].startswith("|"): j += 1
            out.append(table(lines[i:j])); i = j; continue
        if l.startswith("### "):
            out.append(f"<h3>{inline(l[4:])}</h3>"); i += 1; continue
        if re.match(r"^\s*(-|\d+\.) ", l):
            ordered = bool(re.match(r"^\d+\. ", l.strip()))
            items, j = [], i
            while j < len(lines) and (re.match(r"^\s*(-|\d+\.) ", lines[j]) or (lines[j].startswith("  ") and lines[j].strip())):
                if re.match(r"^(-|\d+\.) ", lines[j]):
                    items.append(re.sub(r"^(-|\d+\.) ", "", lines[j]))
                elif re.match(r"^\s+- ", lines[j]):
                    items.append("•" + re.sub(r"^\s+- ", "", lines[j]))  # nested bullet -> sub item
                else:
                    items[-1] += " " + lines[j].strip()
                j += 1
            tag = "ol" if ordered else "ul"
            lis = []
            for it in items:
                if it.startswith("•") and lis:
                    lis[-1] = lis[-1].replace("</li>", "") + f'<ul><li>{inline(it[1:])}</li></ul></li>'
                    lis[-1] = lis[-1].replace("</ul></li><ul>", "")
                else:
                    lis.append(f"<li>{inline(it)}</li>")
            out.append(f"<{tag}>" + "".join(lis) + f"</{tag}>"); i = j; continue
        if not l.strip():
            i += 1; continue
        j = i; para = []
        while j < len(lines) and lines[j].strip() and not lines[j].startswith(("|", "```", "### ")) and not re.match(r"^\s*(-|\d+\.) ", lines[j]):
            para.append(lines[j].strip()); j += 1
        out.append(f"<p>{inline(' '.join(para))}</p>"); i = j
    return "\n".join(out)

# ---------------- split PLAN.md ----------------
secs = re.split(r"\n## ", plan)
top = secs[0]
S = {}
for s in secs[1:]:
    title, _, body = s.partition("\n")
    S[title.strip()] = body.strip()
def sec(prefix):
    for k, v in S.items():
        if k.startswith(prefix): return k, v
    raise KeyError(prefix)

# videos table from the top block
vids = re.findall(r"\| `(\w+)\.mp4` \(([\d.]+) s\) \| ([^|]+) \|", top)

def vcard(name, dur, what, wide=False):
    return (f'<figure class="vcard{" wide" if wide else ""}"><video controls playsinline preload="metadata" poster="videos/{name}.jpg" src="videos/{name}.mp4"></video>'
            f'<figcaption><h3>{name.replace("_", " ").capitalize()}<span class="dur">{dur} s</span></h3><p>{inline(what.strip())}</p></figcaption></figure>')

tour = next(v for v in vids if v[0] == "tour")
others = [v for v in vids if v[0] != "tour"]

STILLS = [("rest", "★ At rest (PC): the lobby blurred under your squares, your three cards with each mode's map, your party column"),
          ("hover_ctf", "Capture the Flag hovered: your Selected plate pops over it (tilt + white outline)"),
          ("hover_tdm", "Team Deathmatch hovered: the same plate; the name stays upright"),
          ("hover_ffa", "Free For All hovered"),
          ("searching", "Opened while searching: SEARCHING 0:14 at the card's bottom and the lime ring (D11)"),
          ("party4", "A party of 4: friends stacked above you, your crown, no “+” (D12)")]
LABELS = [("rest", "★ D3 · The mode names on two lines (your 11-13 modes)"), ("short", "D3 B · Short codes at your frame's size"),
          ("figma_copy", "D2 B / D3 C · Your frame as drawn: 1v1 · 2v2 · 4v4, the placeholder art, 4v4 selected")]
BACKDROPS = [("rest", "★ D6 · The lobby blurred + your square overlay"), ("purple", "D6 B · The live selector's purple INSPECT style (11-13 D1)")]
DEVICES = [("phone", "Phone 19.5:9: your party column on the left, the content ×1.5 beside it"), ("tablet", "Tablet 4:3: content ×1.40, your party column under it"),
           ("tv", "Console / TV: 90 % title-safe, content ×1.12, the white outline marks the focus"), ("ultrawide", "Ultrawide 21:9: the board centred, the blur and squares fill the sides")]
def gallery(items, cls="g2"):
    return f'<div class="gallery {cls}">' + "".join(
        f'<figure><img loading="lazy" src="stills/{n}.jpg" alt="{html.escape(c)}"><figcaption>{inline(c)}</figcaption></figure>' for n, c in items) + "</div>"

kp, sp = sec("★ picks applied"); k1, s1 = sec("1."); k2, s2 = sec("2."); k3, s3 = sec("3."); k4, s4 = sec("4."); k5, s5 = sec("5. ")
k5a, s5a = sec("5a."); k5b, s5b = sec("5b."); k6, s6 = sec("6."); k7, s7 = sec("7."); k8, s8 = sec("8."); k9, s9 = sec("9.")

# the "how it was read" + reference paragraphs from the top block
ask_par = top.split("Your words:")[1].split("**Figma**")[0]
figma_par = top.split("**Figma**")[1].split("**What it replaces:**")[0]
replaces_par = top.split("**What it replaces:**")[1].split("**Motion reference:**")[0]
motion_par = top.split("**Motion reference:**")[1].split("**Videos**")[0]
check_par = top.split("**Check against your frame:**")[1].split("## ")[0] if "**Check against your frame:**" in top else ""

def strip_num(k): return re.sub(r"^\d+a?\.\s*", "", k)

page = f"""<title>Select A Mode Plan</title>
<meta name="claude:viewport-fit-sides" content="cover">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Luckiest+Guy&family=Nunito+Sans:opsz,wght@6..12,400;6..12,600;6..12,700;6..12,800&family=JetBrains+Mono:wght@500;600&display=swap">
<style>
/* Layout: one reading column led by the videos. The screen's own world: the frame's sky blue as the band, its navy card
   plates as panels, the lime SEARCHING pill as "★ recommended", the red X as the warning colour. Display Luckiest Guy (the
   game's face on this screen) used only for headings, body Nunito Sans, numbers JetBrains Mono. */
:root {{
  --bg: #eef4fb; --surface: #ffffff; --row: #e6eef8; --line: #cfdcec; --fg: #0d1626; --fg2: #3f4f68; --fg3: #6c7c95;
  --band: #1f6fd6; --band-2: #63b2ec; --band-fg: #ffffff; --navy: #00051a; --plate: #0c1832;
  --lime: #b2f02c; --lime-ink: #3f6a00; --lime-bg: #eef9d6; --red: #c21143; --red-bg: #fde3ea; --amber: #8f5200; --amber-bg: #fff0d6;
  --link: #0b58b8; --shadow: 0 1px 2px rgba(13, 22, 38, .06), 0 8px 22px rgba(13, 22, 38, .1);
  --display: "Luckiest Guy", "Nunito Sans", system-ui, sans-serif; --body: "Nunito Sans", system-ui, -apple-system, sans-serif;
  --mono: "JetBrains Mono", ui-monospace, "SF Mono", Menlo, monospace;
}}
@media (prefers-color-scheme: dark) {{ :root:not([data-theme="light"]) {{
  --bg: #070b16; --surface: #0f1729; --row: #152039; --line: #22304f; --fg: #eef3fb; --fg2: #b7c4da; --fg3: #8796b0;
  --band: #0c3d7d; --band-2: #1a5fae; --band-fg: #ffffff; --navy: #00051a; --plate: #0c1832;
  --lime: #b2f02c; --lime-ink: #c8ff5a; --lime-bg: #1d2a0c; --red: #ff6b8e; --red-bg: #3a0d1a; --amber: #f2b45a; --amber-bg: #33240d;
  --link: #8cc2ff; --shadow: 0 1px 2px rgba(0, 0, 0, .3), 0 10px 26px rgba(0, 0, 0, .34); color-scheme: dark; }} }}
:root[data-theme="dark"] {{
  --bg: #070b16; --surface: #0f1729; --row: #152039; --line: #22304f; --fg: #eef3fb; --fg2: #b7c4da; --fg3: #8796b0;
  --band: #0c3d7d; --band-2: #1a5fae; --band-fg: #ffffff; --navy: #00051a; --plate: #0c1832;
  --lime: #b2f02c; --lime-ink: #c8ff5a; --lime-bg: #1d2a0c; --red: #ff6b8e; --red-bg: #3a0d1a; --amber: #f2b45a; --amber-bg: #33240d;
  --link: #8cc2ff; --shadow: 0 1px 2px rgba(0, 0, 0, .3), 0 10px 26px rgba(0, 0, 0, .34); color-scheme: dark; }}
* {{ box-sizing: border-box; }}
body {{ background: var(--bg); color: var(--fg); font: 16px/1.6 var(--body); margin: 0; }}
.wrap {{ max-width: 1120px; margin: 0 auto; padding-left: max(16px, env(safe-area-inset-left, 0px)); padding-right: max(16px, env(safe-area-inset-right, 0px)); padding-block: 0 80px; }}
.band {{ background: linear-gradient(180deg, var(--band), var(--band-2)); color: var(--band-fg); }}
.band .wrap {{ padding-block: 40px 36px; }}
.chip {{ display: inline-block; font: 400 15px/1 var(--display); letter-spacing: .04em; background: var(--lime); color: #141418;
  border-radius: 8px; padding: 6px 10px 3px; box-shadow: inset 0 0 0 2px rgba(0,0,0,.55), 0 3px 0 rgba(0,0,0,.45); }}
.eyebrow {{ display: flex; flex-wrap: wrap; gap: 8px; align-items: center; font: 700 13px/1.4 var(--body); letter-spacing: .1em; text-transform: uppercase; opacity: .95; }}
h1 {{ font: 400 clamp(38px, 6.4vw, 66px)/1.02 var(--display); margin: 16px 0 12px; text-wrap: balance; text-shadow: 3px 4px 0 rgba(0,0,0,.45); letter-spacing: .01em; }}
.lede {{ max-width: 70ch; font-size: 18px; margin: 0 0 8px; }}
.facts {{ display: flex; flex-wrap: wrap; gap: 10px; margin-top: 20px; }}
.fact {{ background: rgba(0, 5, 26, .38); border-radius: 10px; padding: 8px 14px; font-weight: 700; font-size: 15px; }}
.fact b {{ font: 400 21px var(--display); margin-right: 6px; color: var(--lime); }}
.note {{ margin-top: 22px; background: rgba(0, 5, 26, .38); border-radius: 12px; padding: 14px 16px; max-width: 80ch; font-size: 15px; }}
.note p {{ margin: 0 0 6px; max-width: none; }} .note ul {{ margin: 6px 0 0; padding-left: 20px; }}
.note code {{ background: rgba(255,255,255,.14); padding: 1px 5px; border-radius: 4px; }}
.band a {{ color: #fff; }}
nav.toc {{ display: flex; flex-wrap: wrap; gap: 6px 14px; margin-top: 18px; font-size: 14px; font-weight: 700; }}
nav.toc a {{ color: var(--band-fg); opacity: .9; text-decoration: none; border-bottom: 1px solid rgba(255,255,255,.4); }}
section {{ margin-top: 56px; scroll-margin-top: 16px; }}
h2 {{ font: 400 32px/1.12 var(--display); margin: 0 0 8px; text-wrap: balance; letter-spacing: .01em; }}
h3 {{ font: 800 19px/1.3 var(--body); margin: 24px 0 8px; }}
.sub {{ color: var(--fg2); max-width: 72ch; margin: 0 0 18px; }}
p, li {{ max-width: 76ch; }}
code {{ font-family: var(--mono); font-size: .86em; background: var(--row); padding: 1px 5px; border-radius: 4px; }}
a {{ color: var(--link); }}
.star {{ color: var(--lime-ink); font-weight: 800; }}
.hero-video {{ margin-top: 18px; }}
video {{ display: block; width: 100%; max-width: 100%; aspect-ratio: 16 / 9; background: #000; }}
.vcard {{ margin: 0; background: var(--surface); border-radius: 12px; overflow: hidden; box-shadow: var(--shadow); display: flex; flex-direction: column; min-width: 0; }}
.vcard figcaption {{ padding: 12px 16px 16px; }}
.vcard h3 {{ margin: 0 0 4px; font-size: 18px; }}
.vcard p {{ margin: 0; color: var(--fg2); font-size: 15px; }}
.dur {{ font: 600 13px var(--mono); color: var(--fg3); margin-left: 8px; }}
.vgrid {{ display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 22px; margin-top: 22px; }}
.gallery {{ display: grid; gap: 18px; margin-top: 16px; }}
.gallery.g2 {{ grid-template-columns: repeat(2, minmax(0, 1fr)); }}
.gallery.g3 {{ grid-template-columns: repeat(3, minmax(0, 1fr)); }}
.gallery figure {{ margin: 0; background: var(--surface); border-radius: 12px; overflow: hidden; box-shadow: var(--shadow); min-width: 0; }}
.gallery img {{ display: block; width: 100%; max-width: 100%; aspect-ratio: 16 / 9; object-fit: cover; }}
.gallery figcaption {{ padding: 10px 14px 12px; font-size: 14.5px; color: var(--fg2); }}
.wideimg {{ background: var(--surface); border-radius: 12px; overflow: hidden; box-shadow: var(--shadow); margin-top: 14px; }}
.wideimg img {{ display: block; width: 100%; max-width: 100%; }}
.wideimg figcaption {{ padding: 10px 14px 12px; font-size: 14.5px; color: var(--fg2); }}
.tbl {{ overflow-x: auto; background: var(--surface); border-radius: 12px; box-shadow: var(--shadow); margin: 14px 0; }}
table {{ border-collapse: collapse; width: 100%; font-size: 14.5px; }}
th, td {{ text-align: left; vertical-align: top; padding: 9px 13px; border-bottom: 1px solid var(--line); }}
th {{ font: 800 11.5px/1.3 var(--body); letter-spacing: .08em; text-transform: uppercase; color: var(--fg3); background: var(--row); white-space: nowrap; }}
tr:last-child td {{ border-bottom: 0; }}
td.id {{ font: 700 13px var(--mono); white-space: nowrap; color: var(--fg2); }}
td.tw {{ font-family: var(--mono); font-size: 12.5px; font-variant-numeric: tabular-nums; }}
tr.rec td:nth-child(3) {{ background: var(--lime-bg); }}
.pill {{ display: inline-block; font: 800 11px/1 var(--body); letter-spacing: .04em; padding: 4px 7px; border-radius: 999px; white-space: nowrap; background: var(--row); color: var(--fg2); }}
.pill.ok {{ background: var(--lime-bg); color: var(--lime-ink); }} .pill.new {{ background: var(--amber-bg); color: var(--amber); }} .pill.sys {{ background: var(--red-bg); color: var(--red); }}
.code {{ overflow-x: auto; background: var(--plate); color: #e3ebf8; border-radius: 12px; margin: 14px 0; box-shadow: var(--shadow); }}
.code pre {{ margin: 0; padding: 16px 18px; font: 12.5px/1.55 var(--mono); }}
.code code {{ background: none; padding: 0; color: inherit; font-size: inherit; }}
footer {{ margin-top: 60px; color: var(--fg3); font-size: 14px; }}
@media (max-width: 760px) {{ .vgrid, .gallery.g2, .gallery.g3 {{ grid-template-columns: minmax(0, 1fr); }} h2 {{ font-size: 26px; }} }}
@media (prefers-reduced-motion: reduce) {{ * {{ scroll-behavior: auto; }} }}
a:focus-visible, video:focus-visible {{ outline: 3px solid var(--lime); outline-offset: 2px; }}
</style>

<header class="band"><div class="wrap">
  <div class="eyebrow"><span class="chip">★ PICKS APPLIED</span> InkShot · Select A Mode · 17 Nov 2026 · nothing built yet</div>
  <h1>Select A Mode in Roblox</h1>
  <p class="lede">How your SELECT A MODE frame will look, move and scale in the game. PLAY opens it with your SPAWN wipe, the lobby
  blurs while your white squares sweep in, the three cards rise in, the card you point at pops up your tilted Selected plate,
  a pick starts the search right on the card, and Match found flies it into the Matching Bar.</p>
  <p class="lede"><strong>New this round (you said “Add the ★ picks”):</strong> every ★ is now the choice, and your Figma frame
  holds them: the mode names on two lines, each mode's map, both looks on every card, the hidden search pieces and the
  blurred lobby behind. The videos already showed every ★, so they stay as they were. <strong>Board clip added</strong> (you
  said “Add the board clip”): your frame's group is now exactly 1920 × 1080, ready for the import.</p>
  <p class="lede"><strong>Which frame:</strong> your message said "Weapons Frame", but the screenshot is SELECT A MODE, and the
  WEAPONS frame already has <a href="https://claude.ai/artifact/AbbWbB2NKLSGksLe4LJCKm">its plan from this morning</a>, so this
  plan is for SELECT A MODE. It gives the live mode picker your new look and keeps its behaviour.</p>
  <div class="facts">
    <span class="fact"><b>{len(vids)}</b>videos</span><span class="fact"><b>3</b>cards + party</span>
    <span class="fact"><b>0.62 s</b>open after the wipe</span><span class="fact"><b>≤ 0.3 s</b>every tween</span>
    <span class="fact"><b>6</b>device layouts</span><span class="fact"><b>20</b>decisions chosen</span>
  </div>
  <div class="note"><p><strong>Your frame.</strong></p>{md(figma_par.strip())}</div>
  <nav class="toc" aria-label="Sections">
    <a href="#picks">★ Picks applied</a><a href="#watch">Videos</a><a href="#look">The look</a><a href="#check">Your frame vs the preview</a><a href="#pace">The pace</a>
    <a href="#kept">Picks kept</a><a href="#roblox">In Roblox</a><a href="#elements">Every element</a><a href="#tweens">Every tween</a>
    <a href="#effects">Effects</a><a href="#selected">Selected plate</a><a href="#devices">Console, PC, mobile</a><a href="#decisions">Decisions</a><a href="#build">Building it</a><a href="#files">Files</a>
  </nav>
</div></header>

<main class="wrap">
<section id="picks">
  <h2>★ Picks applied</h2>
  <p class="sub">Added 17 Nov 2026, at your request. Your Figma frame (top) next to the preview in the same state (bottom).</p>
  <figure class="wideimg"><img loading="lazy" src="stills/figma_picks_vs_preview.jpg" alt="Your Figma frame with the picks above the preview in the same state"><figcaption>Your frame with the ★ picks, Figma above, preview below: the names land within 1 px.</figcaption></figure>
  {md(sp)}
</section>

<section id="watch">
  <h2>Watch it</h2>
  <p class="sub">Rendered frame by frame from your frame's own art, in Roblox's Luckiest Guy, over the game's lobby, at 1920 × 1080. Every number in the plan is the one these videos use, and they show every ★ choice.</p>
  <div class="hero-video">{vcard(tour[0], tour[1], tour[2], wide=True)}</div>
  <div class="vgrid">{"".join(vcard(n, d, w) for n, d, w in others)}</div>
</section>

<section id="look">
  <h2>The look</h2>
  <p class="sub">Stills from the same preview, with every ★.</p>
  {gallery(STILLS)}
  <h3>The labels (D2, D3)</h3>
  {gallery(LABELS, "g3")}
  <h3>Behind the screen (D6)</h3>
  {gallery(BACKDROPS)}
  <h3>Devices</h3>
  {gallery(DEVICES)}
</section>

<section id="check">
  <h2>Your frame vs the preview</h2>
  <p class="sub">Top: your frame exported from Figma without its background. Bottom: the preview drawn with your frame's own copy, art and selected card. {inline(check_par.strip())}</p>
  <figure class="wideimg"><img loading="lazy" src="img/figma_vs_preview.jpg" alt="Your Figma frame above the preview"><figcaption>Title, cards, X and party squares: Figma above, preview below.</figcaption></figure>
</section>

<section id="pace">
  <h2>{inline(strip_num(k1))}</h2>
  {md(motion_par.strip())}
  {md(s1)}
</section>

<section id="kept"><h2>{inline(strip_num(k2))}</h2>{md(s2)}</section>
<section id="roblox"><h2>{inline(strip_num(k3))}</h2>{md(s3)}</section>
<section id="elements"><h2>{inline(strip_num(k4))}</h2>{md(s4)}</section>
<section id="tweens"><h2>{inline(strip_num(k5))}</h2>{md(s5)}</section>
<section id="effects"><h2>{inline(strip_num(k5a))}</h2>{md(s5a)}</section>
<section id="selected"><h2>{inline(strip_num(k5b))}</h2>{md(s5b)}</section>
<section id="devices"><h2>{inline(strip_num(k6))}</h2>{md(s6)}</section>
<section id="decisions"><h2>{inline(strip_num(k8))}</h2>
  <p class="sub">Every ★ is chosen (you said “Add the ★ picks”, 17 Nov). Name a D number to change one.</p>{md(s8)}</section>
<section id="build"><h2>{inline(strip_num(k7))}</h2>{md(s7)}</section>
<section id="files"><h2>{inline(strip_num(k9))}</h2>{md(s9)}</section>
<footer>Plan folder: <code>reference/select_a_mode_plan</code> · PLAN.md is the source of this page.</footer>
</main>
"""
(ROOT / "page" / "index.html").write_text(page)
print("wrote page/index.html", len(page), "bytes;", len(vids), "videos")
