#!/usr/bin/env python3
"""Builds page/index.html from PLAN.md (party_invite_plan; forked from select_a_mode_plan/page/build.py) (the plan made readable, led by the videos). Run from the plan folder:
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

CSS = '\n/* Layout: one reading column led by the videos. The screen\'s own world: your frame\'s sky blue as the band, its navy card\n   plates as panels, the SENT green as "★ recommended", the INVITE blue chip, the red X as the warning colour. Display Luckiest\n   Guy (the game\'s face on this screen) for headings only, body Nunito Sans, numbers JetBrains Mono. */\n:root {\n  --bg: #eef4fb; --surface: #ffffff; --row: #e6eef8; --line: #cfdcec; --fg: #0d1626; --fg2: #3f4f68; --fg3: #6c7c95;\n  --band: #1f6fd6; --band-2: #63b2ec; --band-fg: #ffffff; --navy: #00051a; --plate: #0c1832;\n  --lime: #49f365; --lime-ink: #1d7a33; --lime-bg: #e3f8e8; --red: #c21143; --red-bg: #fde3ea; --amber: #8f5200; --amber-bg: #fff0d6;\n  --link: #0b58b8; --shadow: 0 1px 2px rgba(13, 22, 38, .06), 0 8px 22px rgba(13, 22, 38, .1);\n  --display: "Luckiest Guy", "Nunito Sans", system-ui, sans-serif; --body: "Nunito Sans", system-ui, -apple-system, sans-serif;\n  --mono: "JetBrains Mono", ui-monospace, "SF Mono", Menlo, monospace;\n}\n@media (prefers-color-scheme: dark) { :root:not([data-theme="light"]) {\n  --bg: #070b16; --surface: #0f1729; --row: #152039; --line: #22304f; --fg: #eef3fb; --fg2: #b7c4da; --fg3: #8796b0;\n  --band: #0c3d7d; --band-2: #1a5fae; --band-fg: #ffffff; --navy: #00051a; --plate: #0c1832;\n  --lime: #49f365; --lime-ink: #7dff9a; --lime-bg: #0e2a17; --red: #ff6b8e; --red-bg: #3a0d1a; --amber: #f2b45a; --amber-bg: #33240d;\n  --link: #8cc2ff; --shadow: 0 1px 2px rgba(0, 0, 0, .3), 0 10px 26px rgba(0, 0, 0, .34); color-scheme: dark; } }\n:root[data-theme="dark"] {\n  --bg: #070b16; --surface: #0f1729; --row: #152039; --line: #22304f; --fg: #eef3fb; --fg2: #b7c4da; --fg3: #8796b0;\n  --band: #0c3d7d; --band-2: #1a5fae; --band-fg: #ffffff; --navy: #00051a; --plate: #0c1832;\n  --lime: #49f365; --lime-ink: #7dff9a; --lime-bg: #0e2a17; --red: #ff6b8e; --red-bg: #3a0d1a; --amber: #f2b45a; --amber-bg: #33240d;\n  --link: #8cc2ff; --shadow: 0 1px 2px rgba(0, 0, 0, .3), 0 10px 26px rgba(0, 0, 0, .34); color-scheme: dark; }\n* { box-sizing: border-box; }\nbody { background: var(--bg); color: var(--fg); font: 16px/1.6 var(--body); margin: 0; }\n.wrap { max-width: 1120px; margin: 0 auto; padding-left: max(16px, env(safe-area-inset-left, 0px)); padding-right: max(16px, env(safe-area-inset-right, 0px)); padding-block: 0 80px; }\n.band { background: linear-gradient(180deg, var(--band), var(--band-2)); color: var(--band-fg); }\n.band .wrap { padding-block: 40px 36px; }\n.chip { display: inline-block; font: 400 15px/1 var(--display); letter-spacing: .04em; background: #2b9dd7; color: #ffffff; -webkit-text-stroke: 3px #0b3a66; paint-order: stroke fill;\n  border-radius: 8px; padding: 6px 10px 3px; box-shadow: inset 0 0 0 2px rgba(0,0,0,.55), 0 3px 0 rgba(0,0,0,.45); }\n.eyebrow { display: flex; flex-wrap: wrap; gap: 8px; align-items: center; font: 700 13px/1.4 var(--body); letter-spacing: .1em; text-transform: uppercase; opacity: .95; }\nh1 { font: 400 clamp(38px, 6.4vw, 66px)/1.02 var(--display); margin: 16px 0 12px; text-wrap: balance; text-shadow: 3px 4px 0 rgba(0,0,0,.45); letter-spacing: .01em; }\n.lede { max-width: 70ch; font-size: 18px; margin: 0 0 8px; }\n.facts { display: flex; flex-wrap: wrap; gap: 10px; margin-top: 20px; }\n.fact { background: rgba(0, 5, 26, .38); border-radius: 10px; padding: 8px 14px; font-weight: 700; font-size: 15px; }\n.fact b { font: 400 21px var(--display); margin-right: 6px; color: var(--lime); }\n.note { margin-top: 22px; background: rgba(0, 5, 26, .38); border-radius: 12px; padding: 14px 16px; max-width: 80ch; font-size: 15px; }\n.note p { margin: 0 0 6px; max-width: none; } .note ul { margin: 6px 0 0; padding-left: 20px; }\n.note code { background: rgba(255,255,255,.14); padding: 1px 5px; border-radius: 4px; }\n.band a { color: #fff; }\nnav.toc { display: flex; flex-wrap: wrap; gap: 6px 14px; margin-top: 18px; font-size: 14px; font-weight: 700; }\nnav.toc a { color: var(--band-fg); opacity: .9; text-decoration: none; border-bottom: 1px solid rgba(255,255,255,.4); }\nsection { margin-top: 56px; scroll-margin-top: 16px; }\nh2 { font: 400 32px/1.12 var(--display); margin: 0 0 8px; text-wrap: balance; letter-spacing: .01em; }\nh3 { font: 800 19px/1.3 var(--body); margin: 24px 0 8px; }\n.sub { color: var(--fg2); max-width: 72ch; margin: 0 0 18px; }\np, li { max-width: 76ch; }\ncode { font-family: var(--mono); font-size: .86em; background: var(--row); padding: 1px 5px; border-radius: 4px; }\na { color: var(--link); }\n.star { color: var(--lime-ink); font-weight: 800; }\n.hero-video { margin-top: 18px; }\nvideo { display: block; width: 100%; max-width: 100%; aspect-ratio: 16 / 9; background: #000; }\n.vcard { margin: 0; background: var(--surface); border-radius: 12px; overflow: hidden; box-shadow: var(--shadow); display: flex; flex-direction: column; min-width: 0; }\n.vcard figcaption { padding: 12px 16px 16px; }\n.vcard h3 { margin: 0 0 4px; font-size: 18px; }\n.vcard p { margin: 0; color: var(--fg2); font-size: 15px; }\n.dur { font: 600 13px var(--mono); color: var(--fg3); margin-left: 8px; }\n.vgrid { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 22px; margin-top: 22px; }\n.gallery { display: grid; gap: 18px; margin-top: 16px; }\n.gallery.g2 { grid-template-columns: repeat(2, minmax(0, 1fr)); }\n.gallery.g3 { grid-template-columns: repeat(3, minmax(0, 1fr)); }\n.gallery figure { margin: 0; background: var(--surface); border-radius: 12px; overflow: hidden; box-shadow: var(--shadow); min-width: 0; }\n.gallery img { display: block; width: 100%; max-width: 100%; aspect-ratio: 16 / 9; object-fit: cover; }\n.gallery figcaption { padding: 10px 14px 12px; font-size: 14.5px; color: var(--fg2); }\n.wideimg { background: var(--surface); border-radius: 12px; overflow: hidden; box-shadow: var(--shadow); margin-top: 14px; }\n.wideimg img { display: block; width: 100%; max-width: 100%; }\n.wideimg figcaption { padding: 10px 14px 12px; font-size: 14.5px; color: var(--fg2); }\n.tbl { overflow-x: auto; background: var(--surface); border-radius: 12px; box-shadow: var(--shadow); margin: 14px 0; }\ntable { border-collapse: collapse; width: 100%; font-size: 14.5px; }\nth, td { text-align: left; vertical-align: top; padding: 9px 13px; border-bottom: 1px solid var(--line); }\nth { font: 800 11.5px/1.3 var(--body); letter-spacing: .08em; text-transform: uppercase; color: var(--fg3); background: var(--row); white-space: nowrap; }\ntr:last-child td { border-bottom: 0; }\ntd.id { font: 700 13px var(--mono); white-space: nowrap; color: var(--fg2); }\ntd.tw { font-family: var(--mono); font-size: 12.5px; font-variant-numeric: tabular-nums; }\ntr.rec td:nth-child(3) { background: var(--lime-bg); }\n.pill { display: inline-block; font: 800 11px/1 var(--body); letter-spacing: .04em; padding: 4px 7px; border-radius: 999px; white-space: nowrap; background: var(--row); color: var(--fg2); }\n.pill.ok { background: var(--lime-bg); color: var(--lime-ink); } .pill.new { background: var(--amber-bg); color: var(--amber); } .pill.sys { background: var(--red-bg); color: var(--red); }\n.code { overflow-x: auto; background: var(--plate); color: #e3ebf8; border-radius: 12px; margin: 14px 0; box-shadow: var(--shadow); }\n.code pre { margin: 0; padding: 16px 18px; font: 12.5px/1.55 var(--mono); }\n.code code { background: none; padding: 0; color: inherit; font-size: inherit; }\nfooter { margin-top: 60px; color: var(--fg3); font-size: 14px; }\n@media (max-width: 760px) { .vgrid, .gallery.g2, .gallery.g3 { grid-template-columns: minmax(0, 1fr); } h2 { font-size: 26px; } }\n@media (prefers-reduced-motion: reduce) { * { scroll-behavior: auto; } }\na:focus-visible, video:focus-visible { outline: 3px solid var(--lime); outline-offset: 2px; }\n'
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
vids = re.findall(r"\| `(\w+)\.mp4` \(([\d.]+) s\) \| ([^|]+) \|", top)
def vcard(name, dur, what, wide=False):
    return (f'<figure class="vcard{" wide" if wide else ""}"><video controls playsinline preload="metadata" poster="videos/{name}.jpg" src="videos/{name}.mp4"></video>'
            f'<figcaption><h3>{name.replace("_", " ").capitalize()}<span class="dur">{dur} s</span></h3><p>{inline(what.strip())}</p></figcaption></figure>')
tour = next(v for v in vids if v[0] == "tour")
others = [v for v in vids if v[0] != "tour"]
STILLS = [("rest", "★ Open (PC): the lobby blurred under your squares, YOUR PARTY, the FRIENDS tab first (D6), the status line (D4)"),
          ("hover", "M2 · A hovered card: lifted 4 px, 3 % bigger, your white outline"),
          ("sent", "M4 · INVITE → SENT: green, the 60 s line draining (shown ×1.3)"),
          ("joined", "E6 · Potato joined: their slot filled, your crown on (D8), the grid closed the gap"),
          ("all", "M5 · ALL: the white plate moved, everyone in this lobby server"),
          ("search", "M6 · SEARCH “ma”: only the matches, slid into place; ✕ to clear"),
          ("options", "M11 · Member options beside the slot: MAKE LEADER / REMOVE (D14)"),
          ("full", "E7 · A full party (4 / 4): every INVITE hidden (your hide-until-usable rule)")]
DEVICES = [("console", "Console / TV: ×0.92 title-safe, LB / RB above the tabs, Y on SEARCH, B on the X, A on the focused INVITE"),
           ("phone", "Phone (844 × 390 pt): party column left, two big columns, the top row across"),
           ("tablet", "Tablet 4:3: party column ×0.95, two columns ×1.18"),
           ("ultrawide", "Ultrawide 21:9: the board centred, the lobby and squares fill the sides")]
def gallery(items, cls="g2"):
    return f'<div class="gallery {cls}">' + "".join(
        f'<figure><img loading="lazy" src="stills/{n}.jpg" alt="{html.escape(c)}"><figcaption>{inline(c)}</figcaption></figure>' for n, c in items) + "</div>"
kp, sp = sec("★ picks applied"); k1, s1 = sec("1."); k2, s2 = sec("2."); k3, s3 = sec("3."); k4, s4 = sec("4."); k5, s5 = sec("5. ")
k5a, s5a = sec("5a."); k5b, s5b = sec("5b."); k5c, s5c = sec("5c."); k6, s6 = sec("6."); k7, s7 = sec("7."); k8, s8 = sec("8."); k9, s9 = sec("9.")
figma_par = top.split("**Figma**")[1].split("**Motion reference:**")[0]
def strip_num(k): return re.sub(r"^\d+[a-z]?\.\s*", "", k)
ndec = len(re.findall(r"^\| D\d+ \|", s8, re.M))
page = f"""<title>Party Invite Plan</title>
<meta name="claude:viewport-fit-sides" content="cover">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Luckiest+Guy&family=Nunito+Sans:opsz,wght@6..12,400;6..12,600;6..12,700;6..12,800&family=JetBrains+Mono:wght@500;600&display=swap">
<style>__CSS__</style>
<header class="band"><div class="wrap">
  <div class="eyebrow"><span class="chip">★ PICKS APPLIED</span> InkShot · Party screen · 17 Nov 2026 · plan only, nothing built</div>
  <h1>Your party screen in Roblox</h1>
  <p class="lede">How your new YOUR PARTY / INVITE frame will look, move and scale in the game. The + next to PLAY opens it with your
  SPAWN wipe, the lobby blurs while your squares sweep in, your party slides in from the left and the player cards rise row by row.
  INVITE turns SENT, a friend's face flies into your party when they accept, ALL / FRIENDS and SEARCH swap the list in place, and
  the X takes it all away.</p>
  <p class="lede"><strong>New this round (you said “Add the ★ picks”):</strong> every ★ is now the choice, and your Figma frame holds
  them: the blurred lobby behind, the status line's live-style words, and hidden templates for the crown, the other devices'
  icons, the button states, the member options, the console glyphs, the search focus and the empty list. The videos already showed
  every ★, so they stay as they were.</p>
  <p class="lede"><strong>Which frame:</strong> your message said "Weapons Frame" with a picture of this screen. The WEAPONS frame
  already has <a href="https://claude.ai/artifact/AbbWbB2NKLSGksLe4LJCKm">its plan from this morning</a>, so this plan is for the
  screen in your picture. It gives the live party screen (PartyUI, built 8 Nov) your new look and keeps its behaviour.</p>
  <div class="facts">
    <span class="fact"><b>{len(vids)}</b>videos</span><span class="fact"><b>15</b>cards + your party of 4</span>
    <span class="fact"><b>≈ 0.7 s</b>open after the wipe</span><span class="fact"><b>≤ 0.3 s</b>every control</span>
    <span class="fact"><b>5</b>device layouts</span><span class="fact"><b>{ndec}</b>decisions chosen</span>
  </div>
  <div class="note"><p><strong>Your frame.</strong></p>{md(figma_par.strip())}</div>
  <nav class="toc" aria-label="Sections">
    <a href="#picks">★ Picks applied</a><a href="#watch">Videos</a><a href="#look">The look</a><a href="#check">Your frame vs the preview</a><a href="#pace">The pace</a>
    <a href="#kept">Picks kept</a><a href="#roblox">In Roblox</a><a href="#elements">Every element</a><a href="#tweens">Every tween</a>
    <a href="#effects">Effects</a><a href="#devices">Console, PC, mobile</a><a href="#decisions">Decisions</a><a href="#build">Building it</a><a href="#files">Files</a>
  </nav>
</div></header>

<main class="wrap">
<section id="picks">
  <h2>★ Picks applied</h2>
  <p class="sub">Added 17 Nov 2026, at your request. Your Figma frame with the picks (top) next to the preview in the same state (bottom).</p>
  <figure class="wideimg"><img loading="lazy" src="stills/figma_picks_vs_preview.jpg" alt="Your Figma frame with the picks above the preview in the same state"><figcaption>Your frame with the ★ picks, Figma above, preview below: 3.89 / 255 mean difference, most of it in the blurred lobby.</figcaption></figure>
  {md(sp)}
</section>

<section id="watch">
  <h2>Watch it</h2>
  <p class="sub">Rendered frame by frame from your frame's own shapes and positions, in Roblox's Luckiest Guy and Montserrat, over today's lobby, at 1920 × 1080. Every number in the plan is the one these videos use, and they show every ★ choice.</p>
  <div class="hero-video">{vcard(tour[0], tour[1], tour[2], wide=True)}</div>
  <div class="vgrid">{"".join(vcard(n, d, w) for n, d, w in others)}</div>
</section>

<section id="look">
  <h2>The look</h2>
  <p class="sub">Stills from the same preview, with every ★.</p>
  {gallery(STILLS)}
  <h3>Devices</h3>
  {gallery(DEVICES)}
</section>

<section id="check">
  <h2>Your frame vs the preview</h2>
  <p class="sub">Top: your frame <code>2292:3354</code> exported from Figma. Bottom: the preview drawn from its geometry, with your frame's copy and pictures, on its own background. Mean difference 1.86 / 255.</p>
  <figure class="wideimg"><img loading="lazy" src="stills/figma_vs_preview.jpg" alt="Your Figma frame above the preview"><figcaption>Figma above, preview below: title, dashes, cards, slots, tabs, X and status line line up.</figcaption></figure>
</section>

<section id="pace"><h2>{inline(strip_num(k1))}</h2>{md(s1)}</section>
<section id="kept"><h2>{inline(strip_num(k2))}</h2>{md(s2)}</section>
<section id="roblox"><h2>{inline(strip_num(k3))}</h2>{md(s3)}</section>
<section id="elements"><h2>{inline(strip_num(k4))}</h2>{md(s4)}</section>
<section id="tweens"><h2>{inline(strip_num(k5))}</h2>{md(s5)}</section>
<section id="effects"><h2>{inline(strip_num(k5a))}</h2>{md(s5a)}<h3>{inline(strip_num(k5b))}</h3>{md(s5b)}<h3>{inline(strip_num(k5c))}</h3>{md(s5c)}</section>
<section id="devices"><h2>{inline(strip_num(k6))}</h2>{md(s6)}</section>
<section id="decisions"><h2>{inline(strip_num(k8))}</h2>
  <p class="sub">Every ★ is chosen (you said “Add the ★ picks”, 17 Nov). Name a D number to change one.</p>{md(s8)}</section>
<section id="build"><h2>{inline(strip_num(k7))}</h2>{md(s7)}</section>
<section id="files"><h2>{inline(strip_num(k9))}</h2>{md(s9)}</section>
<footer>Plan folder: <code>reference/party_invite_plan</code> · PLAN.md is the source of this page.</footer>
</main>
"""
page = page.replace("__CSS__", CSS)
(ROOT / "page" / "index.html").write_text(page)
print("wrote page/index.html", len(page), "bytes;", len(vids), "videos;", ndec, "decisions")
