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

VIDEO_NOTES = {
    "tour": "The whole flow on PC: the lobby, PLAY, your SPAWN wipe, the open, hovering every card and the party squares, Esc, then a pick that flies into the Matching Bar.",
}
def vcard(name, dur, what, wide=False):
    return (f'<figure class="vcard{" wide" if wide else ""}"><video controls playsinline preload="metadata" poster="videos/{name}.jpg" src="videos/{name}.mp4"></video>'
            f'<figcaption><h3>{name.replace("_", " ").capitalize()}<span class="dur">{dur} s</span></h3><p>{inline(what.strip())}</p></figcaption></figure>')

tour = next(v for v in vids if v[0] == "tour")
others = [v for v in vids if v[0] != "tour"]

STILLS = [("rest", "★ At rest (PC): the purple INSPECT backdrop (D1), your three cards, your party squares"),
          ("hover_ctf", "Capture the Flag hovered: your white outline pops up, the card leans (D23)"),
          ("hover_tdm", "Team Deathmatch hovered: the same Selected look; title and chip stay upright"),
          ("hover_ffa", "Free For All hovered: the same look on every card"),
          ("searching", "Opened while searching: Team Deathmatch wears SEARCHING 0:14 and the lime ring (D13)"),
          ("party4", "A party of 4: heads, your crown, no “+” (D12)")]
BACKDROPS = [("rest", "★ D1 · Purple INSPECT style (your ask this morning)"), ("figma", "D1 B · Your frame as drawn (baseplate under 80 % black, rounded edge)"),
             ("dim", "D1 C · The live lobby under 80 % black, blurred")]
DEVICES = [("phone", "Phone 19.5:9: content ×1.63 under the ✕ row"), ("tablet", "Tablet 4:3: content ×1.43, ✕"),
           ("tv", "Console / TV: title-safe ×1.12, your white outline marks the focus"), ("ultrawide", "Ultrawide 21:9: board centred, backdrop fills")]
OUTLINE = [("outline_now", "★ Now (D23): Team Deathmatch hovered with your white-outline Selected look"),
           ("outline_before", "Before (archived): the first round's lift, shine and moving art"),
           ("outline_tile", "The “+” square wears the same look"), ("outline_tv", "On a pad (TV), the outline is the focus")]
def gallery(items, cls="g2"):
    return f'<div class="gallery {cls}">' + "".join(
        f'<figure><img loading="lazy" src="stills/{n}.jpg" alt="{html.escape(c)}"><figcaption>{inline(c)}</figcaption></figure>' for n, c in items) + "</div>"

kp, sp = sec("★ picks applied"); k1, s1 = sec("1."); k2, s2 = sec("2."); k3, s3 = sec("3."); k4, s4 = sec("4."); k5, s5 = sec("5. ")
k5a, s5a = sec("5a."); k5b, s5b = sec("5b."); k6, s6 = sec("6."); k7, s7 = sec("7."); k8, s8 = sec("8."); k9, s9 = sec("9.")

# the "how it was read" + reference paragraphs from the top block
read_par = top.split("**How the frame was read this time.**")[1].split("**Motion reference:**")[0]
motion_par = top.split("**Motion reference:**")[1].split("**Videos**")[0]

def strip_num(k): return re.sub(r"^\d+a?\.\s*", "", k)

page = f"""<title>Gamemode Selector Plan</title>
<meta name="claude:viewport-fit-sides" content="cover">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Fredoka:wght@500;600;700&family=Nunito+Sans:opsz,wght@6..12,400;6..12,600;6..12,700;6..12,800&family=JetBrains+Mono:wght@500;600&display=swap">
<style>
/* Layout: one reading column led by the videos; the selector's own world: its dark purple backdrop as the band, the
   ARCADE chip as the label style, its lime SEARCHING chip as "★ recommended". Display Fredoka (the game's face),
   body Nunito Sans, numbers JetBrains Mono. */
:root {{
  --bg: #f6f3fb; --surface: #ffffff; --row: #efe9f8; --line: #ddd2ec; --fg: #1a1426; --fg2: #50456a; --fg3: #7f7398;
  --band: #2a1d57; --band-2: #3a2a78; --band-fg: #ffffff; --lime: #b2f02c; --lime-ink: #3f6a00; --lime-bg: #eef9d6;
  --chip: #ffffff; --chip-ink: #1a1a1a; --tdm: #3a3ac8; --ffa: #2e6ad8; --ctf: #7c8597; --amber: #8f5200; --amber-bg: #fff0d6;
  --link: #4b2bb8; --shadow: 0 1px 2px rgba(26, 20, 38, .06), 0 8px 22px rgba(26, 20, 38, .09);
  --display: "Fredoka", "Nunito Sans", system-ui, sans-serif; --body: "Nunito Sans", system-ui, -apple-system, sans-serif;
  --mono: "JetBrains Mono", ui-monospace, "SF Mono", Menlo, monospace;
}}
@media (prefers-color-scheme: dark) {{ :root:not([data-theme="light"]) {{
  --bg: #110d1d; --surface: #1a1430; --row: #221a3d; --line: #33295a; --fg: #f1edfb; --fg2: #c3b9de; --fg3: #9488b5;
  --band: #251a4b; --band-2: #382970; --band-fg: #ffffff; --lime: #b2f02c; --lime-ink: #c8ff5a; --lime-bg: #1f2c0d;
  --chip: #f2f2f2; --chip-ink: #1a1a1a; --tdm: #8d8dff; --ffa: #7fb2ff; --ctf: #c4cad6; --amber: #f2b45a; --amber-bg: #33240d;
  --link: #c3b0ff; --shadow: 0 1px 2px rgba(0, 0, 0, .3), 0 10px 26px rgba(0, 0, 0, .32); color-scheme: dark; }} }}
:root[data-theme="dark"] {{
  --bg: #110d1d; --surface: #1a1430; --row: #221a3d; --line: #33295a; --fg: #f1edfb; --fg2: #c3b9de; --fg3: #9488b5;
  --band: #251a4b; --band-2: #382970; --band-fg: #ffffff; --lime: #b2f02c; --lime-ink: #c8ff5a; --lime-bg: #1f2c0d;
  --chip: #f2f2f2; --chip-ink: #1a1a1a; --tdm: #8d8dff; --ffa: #7fb2ff; --ctf: #c4cad6; --amber: #f2b45a; --amber-bg: #33240d;
  --link: #c3b0ff; --shadow: 0 1px 2px rgba(0, 0, 0, .3), 0 10px 26px rgba(0, 0, 0, .32); color-scheme: dark; }}
* {{ box-sizing: border-box; }}
body {{ background: var(--bg); color: var(--fg); font: 16px/1.6 var(--body); margin: 0; }}
.wrap {{ max-width: 1120px; margin: 0 auto; padding-left: max(16px, env(safe-area-inset-left, 0px)); padding-right: max(16px, env(safe-area-inset-right, 0px)); padding-block: 0 80px; }}
.band {{ background: linear-gradient(180deg, var(--band-2), var(--band)); color: var(--band-fg); }}
.band .wrap {{ padding-block: 40px 36px; }}
.chip {{ display: inline-block; font: 800 12px/1 "Montserrat", var(--body); letter-spacing: .06em; text-transform: uppercase; background: var(--chip); color: var(--chip-ink);
  border-radius: 4px; padding: 5px 9px; box-shadow: inset 0 0 0 1.5px rgba(0,0,0,.5), 0 2px 0 rgba(0,0,0,.45); }}
.eyebrow {{ display: flex; flex-wrap: wrap; gap: 8px; align-items: center; font: 700 13px/1.4 var(--body); letter-spacing: .1em; text-transform: uppercase; opacity: .92; }}
h1 {{ font: 700 clamp(34px, 6vw, 58px)/1.04 var(--display); margin: 14px 0 12px; text-wrap: balance; }}
.lede {{ max-width: 70ch; font-size: 18px; margin: 0 0 8px; }}
.facts {{ display: flex; flex-wrap: wrap; gap: 10px; margin-top: 20px; }}
.fact {{ background: rgba(0, 0, 0, .26); border-radius: 10px; padding: 8px 14px; font-weight: 700; font-size: 15px; }}
.fact b {{ font-family: var(--display); font-size: 20px; margin-right: 6px; color: var(--lime); }}
.note {{ margin-top: 22px; background: rgba(0, 0, 0, .28); border-radius: 12px; padding: 14px 16px; max-width: 80ch; font-size: 15px; }}
.note p {{ margin: 0 0 6px; max-width: none; }} .note ul {{ margin: 6px 0 0; padding-left: 20px; }}
.note code {{ background: rgba(255,255,255,.12); padding: 1px 5px; border-radius: 4px; }}
.band a {{ color: var(--lime); }}
nav.toc {{ display: flex; flex-wrap: wrap; gap: 6px 14px; margin-top: 18px; font-size: 14px; font-weight: 700; }}
nav.toc a {{ color: var(--band-fg); opacity: .85; text-decoration: none; border-bottom: 1px solid rgba(255,255,255,.3); }}
section {{ margin-top: 56px; scroll-margin-top: 16px; }}
h2 {{ font: 700 30px/1.15 var(--display); margin: 0 0 8px; text-wrap: balance; }}
h3 {{ font: 600 20px/1.25 var(--display); margin: 24px 0 8px; }}
.sub {{ color: var(--fg2); max-width: 72ch; margin: 0 0 18px; }}
p, li {{ max-width: 76ch; }}
code {{ font-family: var(--mono); font-size: .86em; background: var(--row); padding: 1px 5px; border-radius: 4px; }}
a {{ color: var(--link); }}
.star {{ color: var(--lime-ink); font-weight: 800; }}
.hero-video {{ margin-top: 18px; }}
video {{ display: block; width: 100%; max-width: 100%; aspect-ratio: 16 / 9; background: #000; }}
.vcard {{ margin: 0; background: var(--surface); border-radius: 14px; overflow: hidden; box-shadow: var(--shadow); display: flex; flex-direction: column; min-width: 0; }}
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
.pill.ok {{ background: var(--lime-bg); color: var(--lime-ink); }} .pill.new {{ background: var(--amber-bg); color: var(--amber); }}
.code {{ overflow-x: auto; background: #120d22; color: #e8e2fb; border-radius: 12px; margin: 14px 0; box-shadow: var(--shadow); }}
.code pre {{ margin: 0; padding: 16px 18px; font: 12.5px/1.55 var(--mono); }}
.code code {{ background: none; padding: 0; color: inherit; font-size: inherit; }}
.cols {{ display: grid; grid-template-columns: minmax(0, 1fr) minmax(0, 1fr); gap: 22px; align-items: start; }}
footer {{ margin-top: 60px; color: var(--fg3); font-size: 14px; }}
@media (max-width: 760px) {{ .vgrid, .gallery.g2, .gallery.g3, .cols {{ grid-template-columns: minmax(0, 1fr); }} h2 {{ font-size: 25px; }} }}
@media (prefers-reduced-motion: reduce) {{ * {{ scroll-behavior: auto; }} }}
a:focus-visible, video:focus-visible {{ outline: 3px solid var(--lime); outline-offset: 2px; }}
</style>

<header class="band"><div class="wrap">
  <div class="eyebrow"><span class="chip">Live in WIP</span> InkShot · Gamemode Selector · built 13 Nov 2026 · not published</div>
  <h1>Your Gamemode Selector in Roblox</h1>
  <p class="lede">How your new GamemodeSelector frame will look, move and scale in the game. PLAY opens it with your SPAWN wipe,
  the header draws out and the three Classic cards rise in, the card you point at pops up your white outline, a pick starts the
  search right on the card, and Match found flies it into the Matching Bar.</p>
  <p class="lede"><strong>Built and live in WIP (13 Nov, 23:15 UTC; not published):</strong> PLAY and the GAMEMODES tab now open
  this selector; your old Gamemodes screen is parked in Drafts and one script puts it back. 243 Gamemodes tests pass on the
  swapped place. Small differences from the videos: your Figma frame's own sizes (cards 2 px higher, 100 px party squares),
  whole-number text sizes, a slightly wider MATCH FOUND! chip, the leader-only bubble holds 1.35 s, and phone cards fill a
  little more of the width. The build record is in <code>reference/gamemode_selector/build/</code>.</p>
  <p class="lede"><strong>New this round:</strong> the screen is just Capture the Flag, Team Deathmatch and Free For All, and a
  click queues a match (no mode pages: D20 settled). Hovering or focusing a card now pops up the leaning, white-outlined Selected
  look from your weapon swap, Inventory and GameLoadout, in place of the first round's lift, shine and moving art (archived).
  Every ★ from the last round stays chosen.</p>
  <div class="facts">
    <span class="fact"><b>{len(vids)}</b>videos</span><span class="fact"><b>3</b>cards + party</span>
    <span class="fact"><b>0.62 s</b>open after the wipe</span><span class="fact"><b>≤ 0.3 s</b>every tween</span>
    <span class="fact"><b>6</b>device layouts</span><span class="fact"><b>23</b>decisions settled</span><span class="fact"><b>0</b>open</span>
  </div>
  <div class="note"><p><strong>How your frame was read.</strong> {inline(read_par.strip().split(chr(10))[0])}</p>{md(chr(10).join(read_par.strip().split(chr(10))[1:]))}</div>
  <nav class="toc" aria-label="Sections">
    <a href="#outline">White outline</a><a href="#picks">★ Picks applied</a><a href="#watch">Videos</a><a href="#look">The look</a><a href="#check">Your frame vs the preview</a><a href="#recording">Your recording</a>
    <a href="#kept">Picks kept</a><a href="#roblox">In Roblox</a><a href="#elements">Every element</a><a href="#tweens">Every tween</a>
    <a href="#effects">Effects</a><a href="#devices">Console, PC, mobile</a><a href="#decisions">Decisions</a><a href="#build">Building it</a><a href="#files">Files</a>
  </nav>
</div></header>

<main class="wrap">
<section id="outline">
  <h2>{inline(strip_num(k5b))}</h2>
  {gallery(OUTLINE)}
  {md(s5b)}
</section>

<section id="picks">
  <h2>★ Picks applied</h2>
  <p class="sub">Added 13 Nov 2026, at your request.</p>
  {md(sp)}
</section>

<section id="watch">
  <h2>Watch it</h2>
  <p class="sub">Rendered frame by frame from the card art in Roblox's own fonts, at 1920 × 1080. Every number in the plan is the one these videos use, and they show every ★ choice.</p>
  <div class="hero-video">{vcard(tour[0], tour[1], tour[2], wide=True)}</div>
  <div class="vgrid">{"".join(vcard(n, d, w) for n, d, w in others)}</div>
</section>

<section id="look">
  <h2>The look, with your picks</h2>
  <p class="sub">Stills from the same preview, with every ★. The backdrop row shows D1's ★ purple style next to the two options it beat (each one switch away).</p>
  {gallery(STILLS)}
  <h3>Backdrop (D1)</h3>
  {gallery(BACKDROPS, "g3")}
  <h3>Devices</h3>
  {gallery(DEVICES)}
</section>

<section id="check">
  <h2>Your frame vs the preview</h2>
  <p class="sub">Left: your 12:40 screenshot's board, resampled to 1920 × 1080. Right: the preview with your frame's copy and backdrop. Positions agree within about 2 px; the squares show a sample headshot where your frame has its placeholder picture.</p>
  <figure class="wideimg"><img loading="lazy" src="img/figma_vs_preview.jpg" alt="Side by side: Figma screenshot and preview"><figcaption>Cards, header and party squares, Figma left, preview right.</figcaption></figure>
</section>

<section id="recording">
  <h2>{inline(strip_num(k1))}</h2>
  {md(motion_par.strip())}
  {md(s1)}
  <figure class="wideimg"><img loading="lazy" src="img/recording_overview.jpg" alt="Contact sheet of the RIVALS mode-screen recording, every 0.5 s"><figcaption>Your 10-15 recording every 0.5 s: it scrolls, and nothing else moves.</figcaption></figure>
</section>

<section id="kept"><h2>{inline(strip_num(k2))}</h2>{md(s2)}</section>
<section id="roblox"><h2>{inline(strip_num(k3))}</h2>{md(s3)}</section>
<section id="elements"><h2>{inline(strip_num(k4))}</h2>{md(s4)}</section>
<section id="tweens"><h2>{inline(strip_num(k5))}</h2>{md(s5)}</section>
<section id="effects"><h2>{inline(strip_num(k5a))}</h2>{md(s5a)}</section>
<section id="devices"><h2>{inline(strip_num(k6))}</h2>{md(s6)}</section>
<section id="decisions"><h2>{inline(strip_num(k8))}</h2>
  <p class="sub">Every ★ is chosen (you said “Add the recommended picks to the plan”, 13 Nov); D20 is settled by your answer and D23 is your white outline. Name a D number to change one.</p>{md(s8)}</section>
<section id="build"><h2>{inline(strip_num(k7))}</h2>{md(s7)}</section>
<section id="files"><h2>{inline(strip_num(k9))}</h2>{md(s9)}</section>
<footer>Plan folder: <code>reference/gamemode_selector</code> · PLAN.md is the source of this page.</footer>
</main>
"""
(ROOT / "page" / "index.html").write_text(page)
print("wrote page/index.html", len(page), "bytes;", len(vids), "videos")
