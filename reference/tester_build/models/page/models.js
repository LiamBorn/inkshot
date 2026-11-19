// models.js: "Models for the test" mock-up video (tester build plan MD1-MD6, plus MD7 = a decision preview for D22).
// Plays the Blender turntables (models/frames/<name>/f00000-f00044.jpg: 15 fps, one full turn = 3 s) with M.seq,
// a TODAY card (what the game uses now), a spec card (size in studs + triangles, measured in Blender by build.py,
// see stats.js) and a lower-third label per model. Pure function of t; no audio.
import * as M from "../../preview/mk.js";
import { STATS } from "./stats.js";
const C = M.C, W = M.W, H = M.H, clamp = M.clamp, u01 = M.u01;
M.boot({ art: { arena: "../../preview/art/bg_arena1.jpg" } });

const FPS = 15, NF = 45;          // turntable frames: 45 per turn, played at 15 fps
const T0 = 2.3, SEG = 6.5, XF = 0.35;
const GREY = "#a3a9bd", OPTION = C.gold;

const ITEMS = [
  { key: "md1_flag", id: "MD1", title: "CTF flag + stand", pri: "P1", sketch: "flag",
    line: "Team-ink banner that waves, round stand, capture disc", today: "A grey-box pole with a neon block" },
  { key: "md2_jumppad", id: "MD2", title: "Jump pad", pri: "P2", sketch: "jump",
    line: "Glowing chevron ring and core, launch rings: reads from afar", today: "A cyan part with a Beam" },
  { key: "md3_spawnpad", id: "MD3", title: "Team spawn pad", pri: "P2", sketch: "spawn",
    line: "Wide disc, team-ink ring, arrows pointing out of spawn", today: "Dark slabs (invisible on TestingMap)" },
  { key: "md4_gate", id: "MD4", title: "Base gate panel", pri: "P2", sketch: "gate",
    line: "Frame, see-through field panel, team-ink trims (blue shown)", today: "White ForceField parts" },
  { key: "md5_canister", id: "MD5", title: "Ink Tempest canister", pri: "P2", sketch: "ball",
    line: "Thrown canister with fins and a glowing ink window", today: "A placeholder part" },
  { key: "md6_dummy", id: "MD6", title: "Practice dummy", pri: "Later", sketch: "none",
    line: "Spring-base dummy, team-ink bullseye, for a practice area", today: "Nothing yet (only with a practice area, D16)" },
  { key: "md7_goo", id: "MD7", title: "Goo form (D22 option)", pri: "Later", sketch: "warn", option: true,
    line: "Option for decision D22, not a plan item: a blob, not a squid", today: "The squid form: the plan's top IP risk (I3)" },
];
ITEMS.forEach((it, i) => { it.a = T0 + i * SEG; it.i = i; });
const REC = T0 + ITEMS.length * SEG;   // recap start
const DUR = +(REC + 3.0).toFixed(2);

const CAPS = ITEMS.map((it) => ({ a: it.a + 0.35, b: it.a + SEG - 0.35, id: it.id, cat: "MODEL", title: it.title, line: it.line }));

// ---------- turntable sequences (one M.seq per model) ----------
function frameAt(it, t) {
  if (t >= REC) return (Math.floor((t - REC) * FPS) + 4 + it.i * 3) % NF;   // recap tiles keep turning
  if (t < it.a) return 0;
  return Math.floor((t - it.a) * FPS) % NF;
}
const SEQ = ITEMS.map((it) => M.seq(`../frames/${it.key}`, FPS, NF, { seg: (t) => frameAt(it, t) }));
const live = (it, t) => t >= it.a && t < it.a + SEG + XF;
async function prepare(t) {
  await Promise.all(ITEMS.filter((it) => t >= REC || live(it, t)).map((it) => SEQ[it.i].prepare(t)));
}

// ---------- small helpers ----------
const fmt = (n) => n.toLocaleString("en-US");
function tag(g, kind, x, y, fill) {
  g.save(); g.font = `24px ${M.FONT}`; const w = g.measureText(kind).width + 36; g.restore();
  M.panel(g, x, y, w, 42, { r: 21, fill, line: "rgba(10,12,30,0.5)", lw: 2 });
  M.text(g, kind, x + w / 2, y + 22, { size: 24, color: C.ink });
  return w;
}
const cardAlpha = (L) => clamp((L - 0.45) / 0.25, 0, 1) * (1 - u01(L, SEG - 0.45, SEG - 0.15));

// isometric box for the TODAY sketches: x to the right-down, y to the left-down, z up; (ox, oy, oz) = corner offset
const C30 = Math.cos(Math.PI / 6);
function isoBox(g, cx, cy, sx, sy, sz, col, { ox = -sx / 2, oy = -sy / 2, oz = 0, alpha = 1, dashed = false } = {}) {
  const P = (x, y, z) => [cx + (x - y) * C30, cy + (x + y) * 0.5 - z];
  const x0 = ox, x1 = ox + sx, y0 = oy, y1 = oy + sy, z0 = oz, z1 = oz + sz;
  const faces = [
    { pts: [P(x0, y0, z1), P(x1, y0, z1), P(x1, y1, z1), P(x0, y1, z1)], f: M.shade(col, 0.28) },   // top
    { pts: [P(x1, y0, z0), P(x1, y1, z0), P(x1, y1, z1), P(x1, y0, z1)], f: M.shade(col, -0.28) },  // right
    { pts: [P(x0, y1, z0), P(x1, y1, z0), P(x1, y1, z1), P(x0, y1, z1)], f: col },                  // left
  ];
  g.save(); g.globalAlpha *= alpha;
  for (const fc of faces) {
    g.beginPath(); fc.pts.forEach((p, i) => (i ? g.lineTo(p[0], p[1]) : g.moveTo(p[0], p[1]))); g.closePath();
    if (dashed) { g.setLineDash([10, 8]); g.lineWidth = 3; g.strokeStyle = GREY; g.stroke(); }
    else { g.fillStyle = fc.f; g.fill(); g.lineWidth = 1.5; g.strokeStyle = "rgba(0,0,0,0.25)"; g.stroke(); }
  }
  g.restore();
}
function sketch(g, kind, cx, cy, L) {
  const floor = () => { g.save(); g.globalAlpha *= 0.5; M.blobPath(g, cx, cy + 6, 120, { seed: 3, lumps: 1, spike: 0, squash: 0.36 }); g.fillStyle = "rgba(255,255,255,0.08)"; g.fill(); g.restore(); };
  if (kind === "flag") {
    floor(); isoBox(g, cx, cy + 10, 44, 44, 8, "#8d93a6");
    isoBox(g, cx, cy + 10, 8, 8, 112, "#b9bfcc");
    M.glow(g, cx + 38, cy - 78, 54, C.ally, 0.5);
    isoBox(g, cx, cy + 10, 52, 8, 30, "#ffb347", { ox: 4, oy: -4, oz: 80 });
  } else if (kind === "jump") {
    floor(); isoBox(g, cx, cy + 8, 104, 104, 12, "#35d6e8");
    const pul = 0.6 + 0.4 * Math.sin(L * 6);
    g.save(); g.globalAlpha = 0.55 * pul; g.strokeStyle = "#7ff3ff"; g.lineWidth = 14; g.lineCap = "round"; g.beginPath(); g.moveTo(cx, cy - 10); g.lineTo(cx, cy - 104); g.stroke();
    g.globalAlpha = 1; g.lineWidth = 4; g.strokeStyle = "#e9feff"; g.stroke(); g.restore();
  } else if (kind === "spawn") {
    floor(); isoBox(g, cx, cy - 6, 120, 120, 10, "#2b2e3d");
  } else if (kind === "gate") {
    floor(); isoBox(g, cx, cy + 20, 124, 8, 80, "#f4f6ff", { alpha: 0.55 });
    g.save(); g.strokeStyle = "rgba(255,255,255,0.8)"; g.lineWidth = 3; g.beginPath(); g.moveTo(cx - 34, cy - 18); g.lineTo(cx - 4, cy - 56); g.moveTo(cx - 6, cy - 2); g.lineTo(cx + 20, cy - 36); g.stroke(); g.restore();
  } else if (kind === "ball") {
    floor(); const rg = g.createRadialGradient(cx - 14, cy - 50, 6, cx, cy - 34, 44); rg.addColorStop(0, "#d6d9e3"); rg.addColorStop(1, "#6d7284");
    g.save(); g.beginPath(); g.arc(cx, cy - 34, 40, 0, Math.PI * 2); g.fillStyle = rg; g.fill(); g.restore();
  } else if (kind === "none") {
    isoBox(g, cx, cy + 10, 70, 70, 90, "#000", { dashed: true });
  } else if (kind === "warn") {
    g.save(); g.lineJoin = "round"; g.lineWidth = 8; g.strokeStyle = GREY; g.beginPath(); g.moveTo(cx, cy - 98); g.lineTo(cx + 66, cy + 16); g.lineTo(cx - 66, cy + 16); g.closePath(); g.stroke(); g.restore();
    M.text(g, "IP", cx, cy - 22, { size: 40, color: GREY });
  }
}

// ---------- overlays ----------
function todayCard(g, it, L) {
  const a = cardAlpha(L); if (a <= 0) return;
  const x = 24 - (1 - M.ease.outCubic(clamp((L - 0.45) / 0.3, 0, 1))) * 40, y = 82, w = 420, h = 310;
  g.save(); g.globalAlpha = a;
  M.panel(g, x, y, w, h, { r: 20, fill: "rgba(12,14,30,0.84)", line: "rgba(255,255,255,0.16)", lw: 2 });
  tag(g, "TODAY", x + 18, y + 16, GREY);
  M.text(g, "in the game now", x + 166, y + 38, { size: 22, align: "left", color: C.dim, font: M.BODY, weight: 700 });
  sketch(g, it.sketch, x + w / 2, y + 166, L);
  const lines = M.wrap(g, it.today, w - 64, 24).slice(0, 2);
  lines.forEach((s, k) => M.text(g, s, x + w / 2, y + h - 34 - (lines.length - 1 - k) * 30, { size: 24, font: M.BODY, weight: 700, color: "#fff" }));
  g.restore();
}
function specCard(g, it, L) {
  const a = cardAlpha(L - 0.1); if (a <= 0) return;
  const st = STATS[it.key]; const w = 430, h = 310, x = W - 24 - w + (1 - M.ease.outCubic(clamp((L - 0.55) / 0.3, 0, 1))) * 40, y = 82;
  const col = it.option ? OPTION : C.cat.MODEL;
  g.save(); g.globalAlpha = a;
  M.panel(g, x, y, w, h, { r: 20, fill: "rgba(12,14,30,0.84)", line: M.hexA(col, 0.6), lw: 2 });
  const tw = tag(g, it.option ? "OPTION" : "PLANNED", x + 18, y + 16, it.option ? OPTION : C.lime);
  M.text(g, it.id, x + 18 + tw + 14, y + 38, { size: 34, align: "left" });
  M.text(g, it.option ? "not in the plan" : `priority ${it.pri}`, x + w - 20, y + 38, { size: 22, align: "right", color: C.dim, font: M.BODY, weight: 700 });
  const row = (k, lab, val) => {
    const yy = y + 108 + k * 56;
    M.text(g, lab, x + 20, yy, { size: 22, align: "left", color: C.dim, font: M.BODY, weight: 700 });
    M.text(g, val, x + w - 20, yy, { size: 30, align: "right" });
    if (k < 2) { g.fillStyle = "rgba(255,255,255,0.08)"; g.fillRect(x + 20, yy + 26, w - 40, 2); }
  };
  row(0, "SIZE (studs)", st.size.map((v) => v.toFixed(1)).join(" × "));
  row(1, "TRIANGLES", fmt(st.tris));
  row(2, "EXPORT", "FBX + OBJ, scale 1");
  M.text(g, "A player is about 5 studs tall", x + w / 2, y + h - 30, { size: 22, color: C.dim, font: M.BODY, weight: 700 });
  g.restore();
}
// bottom-right card beside the lower-third (same height and bottom edge), so the goo model's tip is never covered
function optionBanner(g, L) {
  const a = clamp((L - 0.2) / 0.25, 0, 1) * (1 - u01(L, SEG - 0.45, SEG - 0.15)); if (a <= 0) return;
  const head = "DECISION PREVIEW", line = "Option for decision D22, not a plan item";
  g.save(); g.font = `34px ${M.FONT}`; const hw = g.measureText(head).width; g.font = `700 24px ${M.BODY}`; const lw = g.measureText(line).width; g.restore();
  const w = Math.ceil(Math.max(hw, lw) + 48), h = 118, slide = (1 - M.ease.outCubic(clamp((L - 0.2) / 0.35, 0, 1))) * 60;
  const x = W - 60 - w + slide, y = H - 60 - h;
  g.save(); g.globalAlpha = a;
  M.panel(g, x, y, w, h, { r: 20, fill: "rgba(12,14,30,0.88)", line: M.hexA(OPTION, 0.9), lw: 3 });
  M.text(g, head, x + 24, y + 40, { size: 34, align: "left", color: OPTION });
  M.text(g, line, x + 24, y + 88, { size: 24, align: "left", color: "rgba(255,255,255,0.86)", font: M.BODY, weight: 700 });
  g.restore();
}

// lower-third: same look and timing as M.label, but the chip grows to fit "MODEL MD1" (M.label's chip is 120 px wide)
function label(g, t, { a, b, id, cat = "MODEL", title, line }) {
  if (t < a - 0.01 || t > b + 0.35) return;
  const inU = M.ease.outBack(clamp((t - a) / 0.35, 0, 1), 1.2), outU = u01(t, b, b + 0.3), al = (1 - outU) * clamp((t - a) / 0.15, 0, 1);
  const col = C.cat[cat] || "#fff", w = 820, h = line ? 118 : 78, x = 60 - (1 - inU) * 80, y = H - 60 - h;
  const chipS = id ? `${cat} ${id}` : cat;
  g.save(); g.font = `24px ${M.FONT}`; const cw = Math.max(120, g.measureText(chipS).width + 30); g.restore();
  g.save(); g.globalAlpha = al;
  M.panel(g, x, y, w, h, { r: 20, fill: "rgba(12,14,30,0.88)", line: M.hexA(col, 0.65), lw: 3 });
  M.rrect(g, x + 18, y + 18, cw, 42, 12); g.fillStyle = col; g.fill();
  M.text(g, chipS, x + 18 + cw / 2, y + 40, { size: 24, color: C.ink });
  M.text(g, title, x + 36 + cw, y + 40, { size: 34, align: "left", maxW: w - 56 - cw });
  if (line) M.text(g, line, x + 22, y + 88, { size: 24, align: "left", color: "rgba(255,255,255,0.86)", font: M.BODY, weight: 700, maxW: w - 44 });
  g.restore();
}
const captions = (g, t, caps, on = true) => { if (on) for (const c of caps) label(g, t, c); };

// ---------- closing recap ----------
const CROP = { x: 186 / 1286, y: 40 / 723, w: 1100 / 1286, h: 619 / 723 };
function recap(g, t) {
  const L = t - REC;
  const bgG = g.createLinearGradient(0, 0, 0, H); bgG.addColorStop(0, "#14172b"); bgG.addColorStop(1, "#0b0d1c");
  g.fillStyle = bgG; g.fillRect(0, 0, W, H);
  const ta = clamp(L / 0.3, 0, 1);
  M.text(g, "Models for the test", W / 2, 122, { size: 58, stroke: 8, alpha: ta });
  M.text(g, "6 plan items (MD1-MD6) + 1 option for decision D22 (MD7)", W / 2, 184, { size: 28, font: M.BODY, weight: 700, color: C.dim, alpha: ta });
  const tw = 400, th = 225, gap = 28;
  ITEMS.forEach((it, i) => {
    const row = i < 4 ? 0 : 1, n = row ? 3 : 4, k = row ? i - 4 : i;
    const x0 = (W - (n * tw + (n - 1) * gap)) / 2, x = x0 + k * (tw + gap), y = row ? 576 : 250;
    const u = clamp((L - 0.12 - i * 0.07) / 0.35, 0, 1); if (u <= 0) return;
    const s = M.ease.outBack(u, 1.4), col = it.option ? OPTION : C.cat.MODEL;
    g.save(); g.globalAlpha = clamp(u * 2, 0, 1);
    g.translate(x + tw / 2, y + th / 2); g.scale(s, s); g.translate(-(x + tw / 2), -(y + th / 2));
    g.save(); M.rrect(g, x, y, tw, th, 18); g.clip();
    const dw = tw / CROP.w, dh = th / CROP.h; SEQ[i].draw(g, t, { x: x - CROP.x * dw, y: y - CROP.y * dh, w: dw, h: dh });
    g.restore();
    M.rrect(g, x, y, tw, th, 18); g.lineWidth = 3; g.strokeStyle = M.hexA(col, 0.8); g.stroke();
    M.panel(g, x + 12, y + 12, 92, 38, { r: 12, fill: col, line: null });
    M.text(g, it.id, x + 58, y + 32, { size: 24, color: C.ink });
    M.text(g, it.title, x + tw / 2, y + th + 30, { size: 26, maxW: tw });
    g.restore();
  });
  M.text(g, "Exported as FBX + OBJ at scale 1 (1 unit = 1 stud) · every model under 5k triangles", W / 2, 1000,
    { size: 24, font: M.BODY, weight: 700, color: C.dim, alpha: clamp((L - 0.8) / 0.3, 0, 1) });
}

// ---------- scene ----------
M.scene("models", DUR, (t, g, o) => {
  if (t < REC) {
    if (t < T0 + XF) M.bg(g, "arena", t, { blur: 3, dark: 0.2 });
    for (const it of ITEMS) {
      if (!live(it, t)) continue;
      g.save(); g.globalAlpha = clamp((t - it.a) / XF, 0, 1); SEQ[it.i].draw(g, t); g.restore();
    }
    const cur = ITEMS.filter((it) => t >= it.a && t < it.a + SEG).pop();
    if (cur) {
      const L = t - cur.a;
      todayCard(g, cur, L); specCard(g, cur, L);
      if (cur.option) optionBanner(g, L);
    }
    const fd = u01(t, REC - 0.35, REC); if (fd > 0) { g.fillStyle = `rgba(11,13,28,${fd})`; g.fillRect(0, 0, W, H); }
  } else {
    recap(g, t);
  }
  M.mockBadge(g, "MODEL");
  captions(g, t, CAPS, o.captions);
  M.titleCard(g, t, { cat: "MODEL", title: "Models for the test", sub: "Placeholder props to replace grey boxes — Blender mock-ups" });
}, { prepare });

// chapters for the structured result (start second, plan id, short title)
window.__chapters = ITEMS.map((it) => ({ t: it.a, id: it.id, title: it.title }));
