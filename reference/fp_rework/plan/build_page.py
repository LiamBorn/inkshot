# Builds the plan page from PLAN.md:  python3 plan/build_page.py
#   page/index.html  = the artifact page (videos as <video>, published with videos/*.mp4 + posters + page/art/*)
#   page/check.html  = a full HTML document with posters instead of videos, for tools/pageshot.mjs
# PLAN.md carries HTML-comment markers where media go: <!-- media:NAME -->, <!-- stills -->, <!-- img:KEY -->.
import html, json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(ROOT, "tools"))
import md2html  # noqa: E402

VIDEOS = {
    "fp_match": ("Everything together", "A short match on Tidewater with the whole rework on: RIVALS framing, slide and slide-jump, mantle, every gun's run and fire animations, the true-cone crosshair and the sniper scope."),
    "fp_overview": ("The new first-person camera", "Third → first person with P, the calmer 112° RIVALS-framed view against today's 120° view with head bob, then walk (only the gun bobs), the run pose, strafe, a big drop, and aim with recoil."),
    "fp_views": ("Switching views, and what others see", "The Settings row and P both ways, squid form and the Super Jump forcing third person and handing back, and spectator shots of other players running, sliding, mantling and wall-running."),
    "weapons_run": ("Running with every gun", "All seven guns on the real in-game models in the RIVALS framing (big gun, thick bare forearm): the hold, walk bob, the RIVALS run pose, the slide cant, slide-jump and landing, and a swap into each gun."),
    "weapons_fire": ("Firing every gun", "Each gun firing its gooey team ink with its own kick: AK stream, Burst triple kick, Shotgun pump, Sniper charge + ink beam + scope, RPG back-splash and blast, Pistol snap, the ink-tank refill reloads, the grenade throw and melee."),
    "fp_movement": ("Fast movement", "One take: vault, the longer slide with the half-height eye and tilted gun, slide-jump, mantle, a wall-run and wall-jump, a big drop, a slide chain, and squid mode (Shift) when you need raw speed. No sprint, no grapple."),
    "crosshairs": ("Crosshairs in first person", "Your per-class crosshairs on the real spread cone, the 20° slide tilt, hit / headshot / splat, aim zoom, every gun, the full-screen Ink Sniper scope with ink filling the posts, the ink arc, the grenade arc, then third person unchanged."),
}
STILLS = ["v1_01_blaster_rest.jpg", "v1_02_blaster_fire_orb.jpg", "v1_06_scope_overlay_shot.jpg", "v2_09_swap_equip_pose.jpg",
          "v2_10_distortion_ready.jpg", "v2_11_run_pose.jpg", "v2_12_slide_tilt.jpg", "v2_14_crosshairs.jpg"]
IMAGES = {
    "rivals": ("art/rivals_vs_new.jpg", "Your RIVALS video (left) next to the new first-person framing (right), at the same 80° view: the gun is big and comes up from the bottom centre-right toward the crosshair, with a thick bare forearm under it; running drops the gun low and sideways across the bottom.", "Side-by-side frames: RIVALS ready pose and run pose next to the new mock-up's Ink AK hold and run pose"),
    "guns": ("art/guns_side.jpg", "The seven guns in the preview are the real Ivory Arsenal meshes exported from Studio, straightened so the barrel runs true. Dots: lime = grip, pink = support hand, cyan = muzzle, yellow = aim-down-sights point. The orange window is the proposed ink-tank window (D11).", "Side views of the seven Ivory Arsenal guns with grip, support, muzzle and sight markers"),
    "hudsheet": ("art/hud_sheet.jpg", "Every gun's crosshair in every state (still, walk, air, firing, aiming, scoped) at the 80° first-person view: the shapes are your live ones; only the bloom size follows the real spread cone.", "A grid of crosshair states for every gun"),
}
SECTION_EYEBROW = {"0": "Overview", "1": "References", "2": "Today", "3": "Camera", "4": "Weapons", "5": "Movement",
                   "6": "Crosshairs", "7": "Your picks", "8": "Videos", "9": "Decisions", "10": "Build", "11": "Risks"}
SECTION_ID = {"0": "overview", "1": "references", "2": "today", "3": "camera", "4": "weapons", "5": "movement",
              "6": "crosshairs", "7": "picks", "8": "videos", "9": "decisions", "10": "build", "11": "risks"}


def stills_html():
    idx = {d["file"]: d for d in json.load(open(os.path.join(ROOT, "analysis/stills/index.json")))}
    out = ['<div class="stills">']
    for f in STILLS:
        d = idx.get(f, {"caption": "", "video": "", "time": ""})
        vid = "Video 1" if d["video"].startswith("ref1") else "Video 2 (RIVALS)"
        out.append(f'<figure class="still"><img src="art/{f}" alt="{html.escape(d["caption"])}" loading="lazy">'
                   f'<figcaption><span class="tag">{vid} · {html.escape(str(d["time"]))} s</span> {html.escape(d["caption"])}</figcaption></figure>')
    out.append("</div>")
    return "".join(out)


def video_html(name, check):
    title, cap = VIDEOS[name]
    exists = os.path.exists(os.path.join(ROOT, "videos", name + ".mp4"))
    if check or not exists:
        media = f'<img src="videos/{name}.jpg" alt="{html.escape(title)} (poster)">'
    else:
        media = (f'<video controls playsinline muted preload="metadata" poster="videos/{name}.jpg">'
                 f'<source src="videos/{name}.mp4" type="video/mp4"></video>')
    return (f'<figure class="video" id="v-{name}">{media}<figcaption><b>{html.escape(title)}</b> '
            f'<span class="file">{name}.mp4</span> — {html.escape(cap)}</figcaption></figure>')


def image_html(key):
    src, cap, alt = IMAGES[key]
    return f'<figure class="img"><img src="{src}" alt="{html.escape(alt)}" loading="lazy"><figcaption>{html.escape(cap)}</figcaption></figure>'


def polish(h):
    h = h.replace("★", '<span class="star">★</span>')
    # group rows in the decisions table: first cell bold, the rest empty
    h = re.sub(r"<tr><td><strong>([^<]+)</strong></td>(?:<td></td>)+</tr>",
               lambda m: f'<tr class="group"><td colspan="3">{m.group(1)}</td></tr>', h)
    # decision ids, item ids at the start of a cell
    h = re.sub(r"<td>(D\d+b?|[CVWMX]\d+[a-c]?|B\d)</td>", r'<td class="k">\1</td>', h)
    return h


def body(md_lines, check):
    out, chunk = [], []

    def flush():
        if chunk:
            out.append(polish(md2html.convert(chunk)))
            chunk.clear()
    quote = []
    for ln in md_lines + [""]:
        if ln.startswith("> "):
            flush(); quote.append(ln[2:]); continue
        if quote:
            out.append("<blockquote>" + md2html.inline(" ".join(quote)) + "</blockquote>"); quote.clear()
        m = re.match(r"^<!-- (media|img):(\w+) -->$", ln.strip()) or re.match(r"^<!-- (stills) -->$", ln.strip())
        if m:
            flush()
            if m.group(1) == "media":
                out.append(video_html(m.group(2), check))
            elif m.group(1) == "img":
                out.append(image_html(m.group(2)))
            else:
                out.append(stills_html())
            continue
        chunk.append(ln)
    flush()
    return "\n".join(out)


def build(check):
    lines = open(os.path.join(ROOT, "PLAN.md"), encoding="utf-8").read().split("\n")
    heads = [i for i, l in enumerate(lines) if l.startswith("## ")]
    sections = []
    for k, a in enumerate(heads):
        b = heads[k + 1] if k + 1 < len(heads) else len(lines)
        m = re.match(r"^## (\d+)\. (.*)$", lines[a])
        num, title = m.group(1), m.group(2)
        title = re.sub(r"\s+—\s+`[^`]+`$", "", title)  # drop the trailing notes path
        title = re.sub(r"\s+\(`[^`]+`.*\)$", "", title)
        sections.append((num, title, lines[a + 1:b]))
    toc = "".join(f'<a href="#{SECTION_ID[n]}">{html.escape(SECTION_EYEBROW[n])}</a>' for n, _, _ in sections if n != "0")
    secs = []
    for n, title, md in sections:
        secs.append(f'<section id="{SECTION_ID[n]}"><div class="sechead"><span class="eyebrow">{n:0>2} · {SECTION_EYEBROW[n]}</span>'
                    f'<h2>{md2html.inline(title)}</h2></div>{body(md, check)}</section>')
    page = TEMPLATE.replace("{{TOC}}", toc).replace("{{SECTIONS}}", "\n".join(secs))
    if check:
        page = '<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover"></head><body>' + page + "</body></html>"
    return page


TEMPLATE = r'''<title>First-Person Rework</title>
<meta name="claude:viewport-fit-sides" content="cover">
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Fredoka:wght@500;600;700&family=Nunito+Sans:opsz,wght@6..12,400;6..12,600;6..12,800&family=JetBrains+Mono:wght@500&display=swap">
<style>
/* Layout: one reading column; each part opens with its mock-up video, then its tables. Colours come from the game:
   your ink orange, their ink blue, the gun's ivory and charcoal, gold for the recommended pick. Dark-first. */
:root {
  --bg: #12111c; --panel: #1b1a29; --panel-2: #232136; --line: #322f4a; --fg: #f4f2ea; --muted: #a9a5bd;
  --ink: #ff8a2a; --ink-2: #ffb36b; --blue: #4d86ff; --gold: #ffd23f; --chip: #2a2740; --ivory: #f2eadf;
  --display: "Fredoka", "Trebuchet MS", system-ui, sans-serif;
  --body: "Nunito Sans", "Segoe UI", system-ui, sans-serif;
  --mono: "JetBrains Mono", ui-monospace, "SF Mono", Menlo, monospace;
  color-scheme: dark;
}
@media (prefers-color-scheme: light) { :root:not([data-theme="dark"]) {
  --bg: #f6f3ec; --panel: #ffffff; --panel-2: #f1ede4; --line: #ddd6c8; --fg: #1d1a26; --muted: #5d586e;
  --ink: #c25200; --ink-2: #9a4300; --blue: #1f54c9; --gold: #8a6100; --chip: #ece6da; --ivory: #3a3546; color-scheme: light; } }
:root[data-theme="light"] {
  --bg: #f6f3ec; --panel: #ffffff; --panel-2: #f1ede4; --line: #ddd6c8; --fg: #1d1a26; --muted: #5d586e;
  --ink: #c25200; --ink-2: #9a4300; --blue: #1f54c9; --gold: #8a6100; --chip: #ece6da; --ivory: #3a3546; color-scheme: light; }

* { box-sizing: border-box; }
body { background: var(--bg); color: var(--fg); font: 400 16px/1.6 var(--body); margin: 0; }
.wrap { max-width: 1140px; margin: 0 auto; padding-block: 40px 72px;
  padding-left: max(16px, env(safe-area-inset-left, 0px)); padding-right: max(16px, env(safe-area-inset-right, 0px));
  display: grid; gap: 60px; }
h1, h2, h3 { font-family: var(--display); font-weight: 600; line-height: 1.15; text-wrap: balance; margin: 0; }
h1 { font-size: clamp(36px, 5.4vw, 58px); letter-spacing: -0.01em; }
h2 { font-size: clamp(24px, 3vw, 32px); }
p { margin: 0; max-width: 72ch; }
blockquote { margin: 0; padding: 14px 18px; border-left: 3px solid var(--ink); background: var(--panel); border-radius: 0 12px 12px 0; color: var(--muted); }
a { color: var(--ink-2); }
code { font-family: var(--mono); font-size: 0.84em; background: var(--chip); padding: 1px 5px; border-radius: 5px; }
header { display: grid; gap: 18px; }
.eyebrow { font: 800 12px/1 var(--body); letter-spacing: 0.14em; text-transform: uppercase; color: var(--muted); }
.lede { font-size: 18.5px; color: var(--muted); max-width: 74ch; }
.lede b { color: var(--fg); }
.chips { display: flex; flex-wrap: wrap; gap: 8px; }
.chip { background: var(--chip); border-radius: 999px; padding: 4px 12px; font: 600 13px/1.6 var(--body); letter-spacing: 0.02em; }
.chip.ink { color: var(--ink); } .chip.blue { color: var(--blue); }
nav.toc { display: flex; flex-wrap: wrap; gap: 6px 14px; font: 700 14px/1.6 var(--body); }
nav.toc a { color: var(--muted); text-decoration: none; border-bottom: 2px solid transparent; }
nav.toc a:hover, nav.toc a:focus-visible { color: var(--fg); border-bottom-color: var(--ink); }
section { display: grid; gap: 20px; scroll-margin-top: 16px; }
section > * { min-width: 0; }
.sechead { display: grid; gap: 8px; border-top: 1px solid var(--line); padding-top: 26px; }
figure { margin: 0; display: grid; gap: 10px; min-width: 0; }
figure video, figure img { width: 100%; max-width: 100%; height: auto; display: block; border-radius: 14px; background: #0b0a12; border: 1px solid var(--line); }
figure.video video, figure.video img { aspect-ratio: 16 / 9; object-fit: cover; }
figcaption { font-size: 14.5px; color: var(--muted); max-width: 90ch; }
figcaption b { color: var(--fg); font-weight: 800; }
.file { font-family: var(--mono); font-size: 12px; color: var(--ink-2); }
.stills { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(100%, 320px), 1fr)); gap: 18px; }
.still figcaption { font-size: 13.5px; }
.tag { display: inline-block; font: 800 11px/1.6 var(--body); letter-spacing: 0.06em; text-transform: uppercase; color: var(--blue); margin-right: 4px; }
.tablewrap { overflow-x: auto; border: 1px solid var(--line); border-radius: 12px; background: var(--panel); }
table { width: 100%; border-collapse: collapse; font-size: 14.5px; }
th, td { text-align: left; vertical-align: top; padding: 10px 12px; border-bottom: 1px solid var(--line); }
tr:last-child td { border-bottom: 0; }
th { font: 800 12px/1.3 var(--body); letter-spacing: 0.08em; text-transform: uppercase; color: var(--muted); background: var(--panel-2); white-space: nowrap; }
td { min-width: 120px; }
td.k { font-family: var(--mono); font-size: 13px; color: var(--ink-2); white-space: nowrap; min-width: 0; width: 1%; }
tr.group td { background: var(--panel-2); font: 800 12px/1.3 var(--body); letter-spacing: 0.1em; text-transform: uppercase; color: var(--ink); }
td strong, p strong, li strong { font-weight: 800; }
.star { color: var(--gold); font-weight: 800; }
ul, ol { margin: 0; padding-left: 20px; display: grid; gap: 6px; }
li { max-width: 76ch; }
.note { background: var(--panel); border: 1px solid var(--line); border-radius: 14px; padding: 16px 20px; display: grid; gap: 8px; }
footer { font-size: 14px; color: var(--muted); display: grid; gap: 8px; border-top: 1px solid var(--line); padding-top: 24px; }
:focus-visible { outline: 3px solid var(--gold); outline-offset: 2px; border-radius: 6px; }
@media (prefers-reduced-motion: reduce) { html { scroll-behavior: auto; } }
</style>

<main class="wrap">
  <header>
    <span class="eyebrow">INKWAVE · camera · plan with mock-up videos · 2026-10-20</span>
    <h1>First-Person Rework</h1>
    <p class="lede">A plan to make first person a real, smooth way to play: <b>a calmer camera framed like your RIVALS video</b>, <b>RIVALS-style arms and run / fire animations for every gun</b> with gooey team ink, <b>RIVALS-style slides, slide-jumps, mantles and wall-runs</b> (squid mode stays your speed: no sprint, no grapple), crosshairs that tell the truth in first person, and a <b>1st / 3rd switch</b>. Every video is a 3D mock-up on the real Tidewater map with the real in-game gun models. <b>Nothing has been built in WIP yet</b>; the decisions at the end pick what gets built.</p>
    <div class="chips"><span class="chip">7 mock-up videos</span><span class="chip">28 decisions · ★ = recommended</span><span class="chip">Plan only · WIP unchanged</span><span class="chip ink">orange = your ink</span><span class="chip blue">blue = the other team</span></div>
    <nav class="toc" aria-label="Sections">{{TOC}}</nav>
  </header>
{{SECTIONS}}
  <footer>
    <p>Made by six parallel Claude sessions on 2026-10-20: reference analysis (both videos measured frame by frame), a code map of today's game (from local script copies dated 10-13 to 10-19; Studio was not connected), a three.js preview engine on Tidewater, weapon animations on the real Ivory Arsenal meshes, crosshairs, and this plan.</p>
    <p>Files: <code>reference/fp_rework/</code> — <code>PLAN.md</code>, <code>analysis/REF.md</code>, <code>code_map/MAP.md</code>, <code>notes/</code>, <code>videos/</code>, <code>preview/</code>. The previews have no sound, and the bots are keyframed stand-ins.</p>
  </footer>
</main>
'''

if __name__ == "__main__":
    os.makedirs(os.path.join(ROOT, "page"), exist_ok=True)
    open(os.path.join(ROOT, "page/index.html"), "w", encoding="utf-8").write(build(False))
    open(os.path.join(ROOT, "page/check.html"), "w", encoding="utf-8").write(build(True))
    print("wrote page/index.html + page/check.html")
