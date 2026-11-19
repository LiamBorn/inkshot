# Builds the published plan page: site/index.html (+ site/check.html, the same wrapped in a skeleton for a local look).
# The page links videos/<key>.mp4 and videos/<key>.jpg, published next to it as separate files.
#   python3 plan/build_page.py
import html, json, os, re, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
subprocess.run([sys.executable, os.path.join(HERE, "build_plan.py")], check=True, capture_output=True)
data = json.load(open(os.path.join(HERE, "items.json")))
items, sections = data["items"], data["sections"]
vids = json.load(open(os.path.join(HERE, "videos.json"))) if os.path.exists(os.path.join(HERE, "videos.json")) else []
md = lambda first, stop: subprocess.run([sys.executable, os.path.join(ROOT, "tools/md2html.py"), os.path.join(ROOT, "PLAN.md"), first, stop],
                                         capture_output=True, text=True, check=True).stdout
esc = lambda s: html.escape(str(s), quote=True)

n_gate = sum(1 for x in items if x["pri"] == "Gate")
n_p1 = sum(1 for x in items if x["pri"] == "P1")
n_dec = len(set(re.findall(r"\*\*D(\d+) ", open(os.path.join(ROOT, "PLAN.md")).read())))
CAT = {"FLOW": "flow", "UI": "ui", "VFX": "vfx", "SFX": "sfx", "MODEL": "model", "ANIM": "anim", "FIX": "fix"}

# ---------- gate checklist
gate = [x for x in items if x["pri"] == "Gate"]
gate_html = "".join(
    f'<li class="g"><span class="gid">{esc(x["id"])}</span><span class="gt">{esc(x["title"])}</span><span class="eff e{esc(x["eff"])}" title="effort">{esc(x["eff"])}</span></li>'
    for x in gate)

# ---------- video gallery
def fmt(t): return f"{int(t // 60)}:{int(t % 60):02d}"
vcards = []
for i, v in enumerate(vids, 1):
    chips = "".join(f'<button type="button" class="ch" data-v="{esc(v["key"])}" data-t="{c["t"]}"><span class="ct">{fmt(c["t"])}</span> <b>{esc(c["id"])}</b> {esc(c["title"])}</button>' for c in v.get("chapters", []))
    sound = '<span class="snd">sound on</span>' if v.get("has_audio") else ""
    vcards.append(f'''<article class="vc" id="video-{esc(v["key"])}">
  <div class="vhead"><span class="cat c-{CAT.get(v["cat"], "ui")}">{esc(v["cat"])}</span><h3>{i}. {esc(v["title"])}</h3>{sound}</div>
  <video id="v-{esc(v["key"])}" controls preload="none" playsinline poster="videos/{esc(v["key"])}.jpg" src="videos/{esc(v["key"])}.mp4"></video>
  <p class="vsub">{esc(v["sub"])} · {v["duration_s"]:.0f} s</p>
  <div class="chs">{chips}</div>
</article>''')
videos_html = "\n".join(vcards) if vcards else '<p class="muted">The videos are still rendering.</p>'

# ---------- item board data
SEC = {k: n for k, n in sections}
board = [dict(id=x["id"], sec=x["sec"], kind=x["kind"], pri=x["pri"], eff=x["eff"], title=x["title"], what=x["what"],
              src=x["src"], vid=x["vid"], dec=x["dec"]) for x in items]
vid_titles = {v["key"]: v["title"] for v in vids}

overview = md("## 1. Summary", "## 4. Gate")
later_parts = md("## 10. Build order", "## 15. How this plan was made") + md("## 15. How this plan was made", "zzzz-none")
decisions_html = md("## 12. Decisions for you", "## 13. Smoke tests")
rest_html = md("## 10. Build order", "## 12. Decisions for you") + md("## 13. Smoke tests", "zzzz-none")

CSS = r"""
/* Layout: one reading column, max 1180px; a gate checklist, the video wall, then an item board you filter, then the
   plan text. One deliberate dark look (the game's own menus): navy tiles, lime for "do this", tangerine team ink,
   the video categories' colours as labels, priority as coloured pills. */
:root {
  color-scheme: dark;
  --bg: #0a1220; --panel: #121c2e; --panel-2: #1a2740; --line: rgba(210,225,255,0.13); --line-2: rgba(210,225,255,0.24);
  --ink: #f2f6ff; --muted: #aebbd3; --accent: #9df05a; --accent-ink: #132000; --team: #ff9f1c;
  --gate: #ff7a66; --p1: #ffd24a; --p2: #7fb4ff; --later: #9aa3b5;
  --c-flow: #ffcf3a; --c-ui: #b6f23a; --c-vfx: #35d6ff; --c-sfx: #ff9f1c; --c-model: #b48bff; --c-anim: #ff6fd1; --c-fix: #ff6b6b;
  --display: "Fredoka", "Nunito", system-ui, sans-serif;
  --body: "Nunito", system-ui, -apple-system, "Segoe UI", sans-serif;
  --mono: "JetBrains Mono", ui-monospace, "SF Mono", Menlo, monospace;
}
html { background: var(--bg); }
body { background: var(--bg); color: var(--ink); font: 16px/1.6 var(--body); margin: 0; }
.page { max-width: 1180px; margin: 0 auto; padding-left: max(16px, env(safe-area-inset-left, 0px)); padding-right: max(16px, env(safe-area-inset-right, 0px)); padding-block: 28px 80px; }
a { color: var(--accent); }
h1, h2, h3 { font-family: var(--display); font-weight: 600; letter-spacing: 0.005em; text-wrap: balance; }
h1 { font-size: clamp(34px, 5.4vw, 58px); line-height: 1.02; margin: 8px 0 12px; }
h2 { font-size: clamp(24px, 3vw, 34px); margin: 60px 0 10px; }
h3 { font-size: 20px; margin: 0; }
p, li { max-width: 72ch; }
.eyebrow { font: 800 12.5px/1.4 var(--body); letter-spacing: 0.13em; text-transform: uppercase; color: var(--muted); margin: 0; }
.lede { font-size: 19px; max-width: 66ch; color: #e6ecfb; margin: 0; }
.muted { color: var(--muted); }
code { font-family: var(--mono); font-size: 0.86em; background: rgba(255,255,255,0.06); border-radius: 5px; padding: 1px 5px; overflow-wrap: anywhere; }
strong { color: #fff; }
:focus-visible { outline: 3px solid var(--accent); outline-offset: 2px; }

.facts { display: grid; grid-template-columns: repeat(auto-fit, minmax(150px, 1fr)); gap: 12px; margin: 26px 0 0; }
.fact { background: var(--panel); border: 1px solid var(--line); border-radius: 14px; padding: 14px 16px; min-width: 0; }
.fact .k { font: 800 11.5px/1.3 var(--body); letter-spacing: 0.12em; text-transform: uppercase; color: var(--muted); }
.fact .v { font: 600 30px/1.15 var(--display); font-variant-numeric: tabular-nums; margin-top: 4px; }
.fact .s { color: var(--muted); font-size: 13.5px; line-height: 1.4; margin-top: 2px; }

/* gate checklist */
.gate { list-style: none; padding: 0; margin: 14px 0 0; display: grid; grid-template-columns: repeat(auto-fill, minmax(330px, 1fr)); gap: 8px; }
.gate .g { display: grid; grid-template-columns: 52px 1fr auto; align-items: center; gap: 10px; background: var(--panel); border: 1px solid var(--line); border-radius: 12px; padding: 9px 12px; max-width: none; }
.gid { font: 700 13px/1 var(--mono); color: var(--gate); }
.gt { font-weight: 700; line-height: 1.35; min-width: 0; }
.eff { font: 700 12px/1 var(--mono); border: 1px solid var(--line-2); border-radius: 999px; padding: 4px 8px; color: var(--muted); }

/* videos */
.vgrid { display: grid; grid-template-columns: repeat(auto-fill, minmax(340px, 1fr)); gap: 18px; margin-top: 16px; }
.vc { background: var(--panel); border: 1px solid var(--line); border-radius: 16px; padding: 14px; display: flex; flex-direction: column; gap: 10px; min-width: 0; }
.vhead { display: flex; align-items: center; gap: 10px; flex-wrap: wrap; }
.vhead h3 { flex: 1 1 auto; min-width: 0; font-size: 19px; }
.cat { font: 800 11px/1 var(--body); letter-spacing: 0.1em; padding: 5px 8px; border-radius: 6px; color: #0a1220; }
.c-flow { background: var(--c-flow); } .c-ui { background: var(--c-ui); } .c-vfx { background: var(--c-vfx); } .c-sfx { background: var(--c-sfx); }
.c-model { background: var(--c-model); } .c-anim { background: var(--c-anim); } .c-fix { background: var(--c-fix); }
.snd { font: 700 12px/1 var(--body); color: var(--c-sfx); border: 1px solid currentColor; border-radius: 999px; padding: 4px 8px; }
video { width: 100%; max-width: 100%; aspect-ratio: 16 / 9; background: #000; border-radius: 10px; display: block; }
.vsub { margin: 0; color: var(--muted); font-size: 14.5px; }
.chs { display: flex; flex-wrap: wrap; gap: 6px; }
.ch { font: 600 12.5px/1.25 var(--body); color: var(--ink); background: var(--panel-2); border: 1px solid var(--line); border-radius: 8px; padding: 5px 8px; cursor: pointer; text-align: left; max-width: 100%; }
.ch:hover { border-color: var(--line-2); }
.ch .ct { font-family: var(--mono); color: var(--muted); font-variant-numeric: tabular-nums; }
.ch b { color: var(--accent); }

/* board */
.filters { display: flex; flex-wrap: wrap; gap: 10px; align-items: center; margin: 14px 0 12px; }
.seg { display: inline-flex; flex-wrap: wrap; background: var(--panel); border: 1px solid var(--line); border-radius: 999px; padding: 3px; }
.seg button { font: 700 14px/1 var(--body); color: var(--muted); background: transparent; border: 0; border-radius: 999px; padding: 8px 12px; cursor: pointer; }
.seg button[aria-pressed="true"] { background: var(--accent); color: var(--accent-ink); }
select, input[type="search"] { font: 600 14px/1 var(--body); color: var(--ink); background: var(--panel); border: 1px solid var(--line); border-radius: 999px; padding: 9px 12px; min-width: 0; }
input[type="search"] { flex: 1 1 200px; }
.count { color: var(--muted); font-size: 14px; font-variant-numeric: tabular-nums; }
.board { display: flex; flex-direction: column; gap: 8px; }
.row { display: grid; grid-template-columns: 64px minmax(0, 1fr) auto; gap: 12px; align-items: start; background: var(--panel); border: 1px solid var(--line); border-radius: 12px; padding: 12px 14px; }
.row .id { font: 700 14px/1.4 var(--mono); }
.row .t { font-weight: 800; }
.row .w { color: #d6def0; font-size: 15px; margin-top: 2px; }
.row .meta { display: flex; flex-wrap: wrap; gap: 6px; margin-top: 8px; font-size: 12.5px; color: var(--muted); }
.row .meta span { border: 1px solid var(--line); border-radius: 6px; padding: 2px 6px; }
.row .meta a { text-decoration: none; border: 1px solid var(--line-2); border-radius: 6px; padding: 2px 6px; }
.pills { display: flex; gap: 6px; flex-wrap: wrap; justify-content: flex-end; }
.pri { font: 800 12px/1 var(--body); border-radius: 999px; padding: 5px 9px; color: #0a1220; }
.pri.Gate { background: var(--gate); } .pri.P1 { background: var(--p1); } .pri.P2 { background: var(--p2); } .pri.Later { background: var(--later); }
.kind { font: 700 12px/1 var(--body); border: 1px solid var(--line-2); border-radius: 999px; padding: 4px 8px; color: var(--muted); }
.row .id.Gate { color: var(--gate); } .row .id.P1 { color: var(--p1); } .row .id.P2 { color: var(--p2); } .row .id.Later { color: var(--later); }

/* plan text */
.plan h2 { margin-top: 48px; } .plan h3 { margin-top: 26px; }
.tablewrap { overflow-x: auto; margin: 12px 0; border: 1px solid var(--line); border-radius: 12px; }
table { border-collapse: collapse; width: 100%; font-size: 14.5px; }
th, td { text-align: left; vertical-align: top; padding: 9px 11px; border-bottom: 1px solid var(--line); }
th { font: 800 12px/1.3 var(--body); letter-spacing: 0.08em; text-transform: uppercase; color: var(--muted); background: var(--panel); }
tr:last-child td { border-bottom: 0; }
td:first-child { white-space: nowrap; }
hr { border: 0; border-top: 1px solid var(--line); margin: 36px 0; }
details.more { margin-top: 18px; background: var(--panel); border: 1px solid var(--line); border-radius: 14px; padding: 4px 16px 10px; }
details.more summary { cursor: pointer; font: 600 18px/2.4 var(--display); }
@media (max-width: 560px) {
  .row { grid-template-columns: 52px minmax(0, 1fr); }
  .row .pills { grid-column: 1 / -1; justify-content: flex-start; }
  .gate { grid-template-columns: 1fr; }
  .vgrid { grid-template-columns: 1fr; }
}
@media (prefers-reduced-motion: reduce) { * { scroll-behavior: auto !important; } }
"""

JS = r"""
const ITEMS = __ITEMS__, SECTIONS = __SECTIONS__, VT = __VT__;
const secName = Object.fromEntries(SECTIONS);
const st = { pri: "All", sec: "all", kind: "all", vid: false, q: "" };
try { Object.assign(st, JSON.parse(localStorage.getItem("tb-board") || "{}")); } catch {}
const $ = (s) => document.querySelector(s);
const board = $("#board"), count = $("#count");
const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]));
function render() {
  const q = st.q.trim().toLowerCase();
  const rows = ITEMS.filter((x) => (st.pri === "All" || x.pri === st.pri) && (st.sec === "all" || x.sec === st.sec) &&
    (st.kind === "all" || x.kind === st.kind) && (!st.vid || x.vid.length) &&
    (!q || (x.id + " " + x.title + " " + x.what + " " + x.src.join(" ")).toLowerCase().includes(q)));
  count.textContent = rows.length + " of " + ITEMS.length + " items";
  board.innerHTML = rows.map((x) => `<div class="row"><div class="id ${x.pri}">${esc(x.id)}</div><div>
    <div class="t">${esc(x.title)}</div><div class="w">${esc(x.what)}</div>
    <div class="meta"><span>${esc(secName[x.sec])}</span>${x.vid.map((v) => `<a href="#video-${v}">▶ ${esc(VT[v] || v)}</a>`).join("")}
    ${x.dec.map((d) => `<a href="#decisions">${esc(d)}</a>`).join("")}${x.src.length ? `<span title="audit findings">${esc(x.src.join(", "))}</span>` : ""}</div></div>
    <div class="pills"><span class="pri ${x.pri}">${x.pri}</span><span class="kind">${x.kind} · ${x.eff}</span></div></div>`).join("") ||
    '<p class="muted">No items match these filters.</p>';
  document.querySelectorAll("#fpri button").forEach((b) => b.setAttribute("aria-pressed", String(b.dataset.p === st.pri)));
  $("#fsec").value = st.sec; $("#fkind").value = st.kind; $("#fvid").checked = st.vid; $("#fq").value = st.q;
  try { localStorage.setItem("tb-board", JSON.stringify(st)); } catch {}
}
document.querySelectorAll("#fpri button").forEach((b) => b.addEventListener("click", () => { st.pri = b.dataset.p; render(); }));
$("#fsec").addEventListener("change", (e) => { st.sec = e.target.value; render(); });
$("#fkind").addEventListener("change", (e) => { st.kind = e.target.value; render(); });
$("#fvid").addEventListener("change", (e) => { st.vid = e.target.checked; render(); });
$("#fq").addEventListener("input", (e) => { st.q = e.target.value; render(); });
document.querySelectorAll(".ch").forEach((b) => b.addEventListener("click", () => {
  const v = document.getElementById("v-" + b.dataset.v); if (!v) return;
  const go = () => { v.currentTime = +b.dataset.t; v.play().catch(() => {}); };
  if (v.readyState >= 1) go(); else { v.preload = "metadata"; v.addEventListener("loadedmetadata", go, { once: true }); v.load(); }
}));
render();
"""
sec_opts = "".join(f'<option value="{k}">{esc(n)}</option>' for k, n in sections)
js = JS.replace("__ITEMS__", json.dumps(board)).replace("__SECTIONS__", json.dumps(sections)).replace("__VT__", json.dumps(vid_titles))

PAGE = f"""<title>INKWAVE Tester Build</title>
<meta name="claude:viewport-fit-sides" content="cover">
<link rel="preconnect" href="https://fonts.googleapis.com"><link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Fredoka:wght@500;600;700&family=Nunito:wght@400;600;700;800&family=JetBrains+Mono:wght@400;700&display=swap">
<style>{CSS}</style>
<main class="page">
  <header>
    <p class="eyebrow">INKWAVE · WIP place · gameplay plan for game testers · plan + mock-up videos · nothing built yet · 2026-10-18</p>
    <h1>Tester Build</h1>
    <p class="lede">What to fix, polish and add so a first-time tester can join, learn, play several full matches on PC, phone or gamepad, and tell you what they think. Built from a read-only audit of the live code, with mock-up videos of the planned UI, VFX, sounds, models and animations.</p>
  </header>
  <div class="facts">
    <div class="fact"><div class="k">Plan items</div><div class="v">{len(items)}</div><div class="s">from 277 audit findings, 56 double-checked</div></div>
    <div class="fact"><div class="k">Before the first invite</div><div class="v">{n_gate}</div><div class="s">gate items, most under 2 hours</div></div>
    <div class="fact"><div class="k">Feel pass</div><div class="v">{n_p1}</div><div class="s">P1 items before testers</div></div>
    <div class="fact"><div class="k">Videos</div><div class="v">{len(vids) or 12}</div><div class="s">VFX, SFX (with sound), models, UI, animation</div></div>
    <div class="fact"><div class="k">Your decisions</div><div class="v">{n_dec}</div><div class="s">each with a recommended pick ★</div></div>
  </div>

  <section aria-labelledby="gate">
    <h2 id="gate">Before the first invite</h2>
    <p>These decide whether a tester session can happen at all. Effort: S under 2 h, M half a day to a day, L several days. Details for each are in the item board below.</p>
    <ul class="gate">{gate_html}</ul>
  </section>

  <section aria-labelledby="videos">
    <h2 id="videos">Videos</h2>
    <p>Mock-ups over real in-game stills, rendered frame by frame at 1920×1080. Captions name the plan item IDs; the chips under each video jump to that moment. Sounds are synthesized placeholders that show intent, not final audio.</p>
    <div class="vgrid">{videos_html}</div>
  </section>

  <section aria-labelledby="items">
    <h2 id="items">Every item</h2>
    <div class="filters">
      <div class="seg" id="fpri" role="group" aria-label="Priority">
        <button type="button" data-p="All">All</button><button type="button" data-p="Gate">Gate</button><button type="button" data-p="P1">P1</button><button type="button" data-p="P2">P2</button><button type="button" data-p="Later">Later</button>
      </div>
      <select id="fsec" aria-label="Area"><option value="all">All areas</option>{sec_opts}</select>
      <select id="fkind" aria-label="Kind"><option value="all">fix, polish, add, check</option><option value="fix">fix</option><option value="polish">polish</option><option value="add">add</option><option value="check">check</option></select>
      <label class="count" for="fvid"><input type="checkbox" id="fvid"> in a video</label>
      <input type="search" id="fq" placeholder="Search items, e.g. slide, CTF, HUD-1" aria-label="Search items">
      <span class="count" id="count"></span>
    </div>
    <div class="board" id="board"></div>
  </section>

  <section class="plan" aria-labelledby="overview">
    <h2 id="overview">The plan</h2>
    {overview}
    <div id="decisions">{decisions_html}</div>
    <details class="more"><summary>Build order, tester operations, smoke tests, risks, how this was made</summary>{rest_html}</details>
    <p class="muted">Source files: <code>reference/tester_build/PLAN.md</code>, <code>plan/items.json</code>, <code>audit/</code>.</p>
  </section>
</main>
<script>{js}</script>
"""
os.makedirs(os.path.join(ROOT, "site"), exist_ok=True)
open(os.path.join(ROOT, "site/index.html"), "w").write(PAGE)
open(os.path.join(ROOT, "site/check.html"), "w").write('<!doctype html>\n<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover"></head><body>\n' + PAGE + "\n</body></html>\n")
print("site/index.html", round(len(PAGE) / 1e3), "KB;", len(items), "items;", len(vids), "videos")
