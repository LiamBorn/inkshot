// overlay.js — the 2-D layer drawn over the WebGL frame: speed lines, slide vignette, stub crosshair + ink arc, the
// key strip (which inputs are held), captions / title card / mock badge in the look of preview/mk.js.
import * as M from "../mk.js";
export const W = 1920, H = 1080;
export const CAT = { CAMERA: "#35d6ff", MOVEMENT: "#b6f23a", VIEW: "#ffcf3a", WEAPON: "#ff6fd1", CROSSHAIR: "#ff9f1c", MATCH: "#b48bff", NOW: "#cfd6e6" };
const { clamp, text, panel, rrect, hexA, inkSplat, dot, FONT, BODY } = M;
const u01 = (t, a, b) => clamp((t - a) / (b - a), 0, 1);
const outCubic = (u) => 1 - Math.pow(1 - u, 3);
const outBack = (u, s = 1.70158) => 1 + (s + 1) * Math.pow(u - 1, 3) + s * Math.pow(u - 1, 2);

function hash(i) { let s = (i * 2654435761) >>> 0; s ^= s << 13; s >>>= 0; s ^= s >> 17; s ^= s << 5; s >>>= 0; return s / 4294967296; }

// RIVALS-style speed lines (fp-ref-analysis REF.md §4.3): 10–14 white wedges radiating from the centre, starting at
// ~40–45 % of the half-diagonal and running off the edge, ≈ 0.5 % W thick at the outer end, tapering to a point inward and
// fading toward the tip; the set is re-drawn every ~0.08 s; on / off within a frame (a ≥ 0.5)
export function speedLines(g, t, a, { color = "255,255,255" } = {}) {
  if (a < 0.5) return;
  const cx = W / 2, cy = H / 2, R = Math.hypot(W, H) / 2; const cyc = Math.floor(t / 0.08);
  const n = 10 + Math.floor(hash(cyc * 17 + 3) * 5);
  g.save();
  for (let i = 0; i < n; i++) {
    const ang = hash(cyc * 131 + i * 977) * Math.PI * 2, r0 = R * (0.4 + 0.08 * hash(cyc * 7 + i * 31)), r1 = R * 1.05;
    const wOut = W * (0.0035 + 0.003 * hash(cyc * 11 + i * 5)); const ca = Math.cos(ang), sa = Math.sin(ang), px = -sa, py = ca;
    const gr = g.createLinearGradient(cx + ca * r0, cy + sa * r0, cx + ca * r1, cy + sa * r1);
    gr.addColorStop(0, `rgba(${color},0)`); gr.addColorStop(0.35, `rgba(${color},0.55)`); gr.addColorStop(1, `rgba(${color},0.95)`);
    g.fillStyle = gr; g.beginPath(); g.moveTo(cx + ca * r0, cy + sa * r0);
    g.lineTo(cx + ca * r1 + px * wOut, cy + sa * r1 + py * wOut); g.lineTo(cx + ca * r1 - px * wOut, cy + sa * r1 - py * wOut); g.closePath(); g.fill();
  }
  g.restore();
}
export function edgeDarken(g, a) { if (a <= 0.01) return; M.vignette(g, a, "6,8,20"); }

// stub crosshair (used until preview/hud/index.js exists): four ticks that spread with movement / firing
export function stubCrosshair(g, st) {
  const sp = 12 + st.speed * 0.5 + (st.grounded ? 0 : 14) + (st.lastShotT < 0.12 ? 10 * (1 - st.lastShotT / 0.12) : 0) - st.ads01 * 8;
  M.crosshair(g, W / 2, H / 2, { spread: sp, size: 12, alpha: 0.95 * (1 - st.ads01 * 0.3), hit: st.hitT < 0.25 ? 1 - st.hitT / 0.25 : 0 });
}
export function stubInkArc(g, st, color = "#b6f23a") {
  const r = 64, a0 = Math.PI * 0.62, a1 = Math.PI * 1.38; const u = st.ink / 100;
  g.save(); g.lineCap = "round"; g.lineWidth = 7;
  g.strokeStyle = "rgba(10,12,30,0.45)"; g.beginPath(); g.arc(W / 2, H / 2, r, a0, a1); g.stroke();
  g.strokeStyle = color; g.beginPath(); g.arc(W / 2, H / 2, r, a1 - (a1 - a0) * u, a1); g.stroke(); g.restore();
}

// which keys are held — so a silent viewer sees the input behind each move
const KEYS = [["W", 0, 0], ["A", -1, 1], ["S", 0, 1], ["D", 1, 1]];
export function keyStrip(g, st, inp, { x, y = H - 230, extra = [] } = {}) {
  const rowW = [120, 54, 70, 70, ...extra.map((e) => e[2])].reduce((a, b) => a + b + 10, -10);
  if (x == null) x = Math.min(W - 430, W - 40 - rowW + 10);
  const mv = inp.move || [0, 0];
  const on = { W: mv[1] > 0.2, S: mv[1] < -0.2, A: mv[0] < -0.2, D: mv[0] > 0.2 };
  g.save(); g.globalAlpha = 0.92;
  for (const [k, cx, cy] of KEYS) M.keycap(g, k, x + 70 + cx * 62, y + cy * 62, { size: 54, pressed: on[k] ? 1 : 0, color: on[k] ? "#b6f23a" : "rgba(255,255,255,0.85)" });
  const row = [["SPACE", !!inp.jump, 120], ["C", !!inp.slide, 54], ["LMB", !!inp.fire, 70], ["RMB", !!inp.ads, 70], ...extra];
  let xx = x - 10; const yy = y + 130;
  for (const [k, down, w] of row) { capW(g, k, xx + w / 2, yy, w, down); xx += w + 10; }
  g.restore();
}
export function keyStripWidth(extra = []) { return Math.max(170, 10 + [120, 54, 70, 70, ...extra.map((e) => e[2])].reduce((a, b) => a + b + 10, -10)); }
function capW(g, label, x, y, w, down) {
  const h = 50, d = down ? 0 : 6;
  rrect(g, x - w / 2, y - h / 2 + 6, w, h, 12); g.fillStyle = "rgba(0,0,0,0.45)"; g.fill();
  rrect(g, x - w / 2, y - h / 2 + (6 - d), w, h, 12); g.fillStyle = down ? "#b6f23a" : "rgba(255,255,255,0.85)"; g.fill();
  text(g, label, x, y + (6 - d) + 1, { size: label.length > 3 ? 18 : 22, color: "#16182a" });
}

// lower-third label naming the item on screen (mk.js label look, plan categories)
// top = true (default since the RIVALS look, 2026-10-20): top-left under the mock badge, clear of the gun + forearm
export function label(g, t, c, top = true) {
  const { a, b, id, cat = "CAMERA", title, line } = c; if (t < a - 0.01 || t > b + 0.35) return;
  const inU = outBack(clamp((t - a) / 0.35, 0, 1), 1.2), outU = u01(t, b, b + 0.3), al = (1 - outU) * clamp((t - a) / 0.15, 0, 1);
  const col = CAT[cat] || "#fff"; const w = 716; const lines = line ? M.wrap(g, line, w - 44, 21, BODY) : []; const h = 74 + lines.length * 28 + (lines.length ? 8 : 0);
  const x = 28 - (1 - inU) * 80, y = 952 - h;                                  // sits on top of the health bar's row, left of the ability cards
  g.save(); g.globalAlpha = al; g.font = `22px ${FONT}`; const chip = Math.max(74, g.measureText(id ? `${id}` : cat).width + 30);
  panel(g, x, y, w, h, { r: 20, fill: "rgba(12,14,30,0.88)", line: hexA(col, 0.65), lw: 3 });
  rrect(g, x + 16, y + 17, chip, 40, 12); g.fillStyle = col; g.fill();
  text(g, id || cat, x + 16 + chip / 2, y + 38, { size: 22, color: "#16182a" });
  text(g, title, x + 30 + chip, y + 38, { size: 29, align: "left", maxW: w - 46 - chip });
  lines.forEach((ln, i) => text(g, ln, x + 22, y + 84 + i * 28, { size: 21, align: "left", color: "rgba(255,255,255,0.9)", font: BODY, weight: 700 }));
  g.restore();
}
export function captions(g, t, caps, top = true) { for (const c of caps || []) label(g, t, c, top); }

export function titleCard(g, t, { cat = "CAMERA", title, sub, dur = 2.4 } = {}) {
  if (!title || t > dur + 0.5) return; const inU = outCubic(u01(t, 0, 0.45)), a = 1 - u01(t, dur, dur + 0.45); if (a <= 0) return;
  g.save(); g.fillStyle = `rgba(8,10,24,${0.7 * a})`; g.fillRect(0, 0, W, H);
  const y = H / 2 - 40 + (1 - inU) * 40, col = CAT[cat] || "#fff";
  g.font = `34px ${FONT}`; const cw = g.measureText(cat).width; const sr = Math.max(74, cw * 0.62 + 16);
  inkSplat(g, W / 2 - 540, y - 8, sr, col, { seed: 41, grow: M.K.land(t, M.K.Presets.Splat, 1).s, alpha: a, drops: 6 });
  text(g, cat, W / 2 - 540, y - 6, { size: 34, color: "#16182a", alpha: a, maxW: sr * 1.7 });
  text(g, title, W / 2 - 430, y - 22, { size: 74, align: "left", stroke: 10, alpha: a });
  if (sub) text(g, sub, W / 2 - 428, y + 48, { size: 30, align: "left", color: "rgba(255,255,255,0.86)", font: BODY, weight: 700, alpha: a, maxW: 1300 });
  text(g, "PREVIEW for the weapon inspect plan · rendered on Tidewater with the game's gun models and the live arm rig · no sound", W / 2, H - 70, { size: 22, color: "rgba(255,255,255,0.6)", font: BODY, weight: 700, alpha: a });
  g.restore();
}
export function mockBadge(g, cat = "CAMERA", extra = "") {
  const col = CAT[cat] || "#fff", s = `PREVIEW · ${cat}${extra ? " · " + extra : ""}`;
  g.save(); g.font = `20px ${FONT}`; const w = Math.max(214, 64 + g.measureText(s).width + 22);
  const bx = 280;                                                                // right of the minimap, left of the team points
  panel(g, bx, 22, w, 40, { r: 20, fill: "rgba(12,14,30,0.7)", line: hexA(col, 0.6), lw: 2 }); dot(g, bx + 24, 42, 8, col); text(g, s, bx + 40, 43, { size: 20, align: "left" }); g.restore();
}
// a small readout of the live numbers (speed, FOV, state) — top right
export function readout(g, rows, { x = W - 360, y = 22 } = {}) {
  g.save(); const h = 18 + rows.length * 30; panel(g, x, y, 336, h, { r: 16, fill: "rgba(12,14,30,0.7)", line: "rgba(255,255,255,0.16)", lw: 2 });
  rows.forEach(([k, v, col], i) => { text(g, k, x + 18, y + 24 + i * 30, { size: 20, align: "left", color: "rgba(255,255,255,0.7)", font: BODY, weight: 800 }); text(g, v, x + 318, y + 24 + i * 30, { size: 22, align: "right", color: col || "#fff" }); });
  g.restore();
}
// picture-in-picture frame (the render itself is a WebGL viewport)
export function pipFrame(g, r, title, col = "#ffcf3a") {
  const [x, y, w, h] = r; g.save(); g.lineWidth = 5; g.strokeStyle = col; rrect(g, x - 2, y - 2, w + 4, h + 4, 14); g.stroke();
  rrect(g, x + 12, y + 12, Math.min(w - 24, 18 + title.length * 12.5), 36, 10); g.fillStyle = "rgba(12,14,30,0.82)"; g.fill();
  text(g, title, x + 26, y + 31, { size: 20, align: "left", color: col }); g.restore();
}
// move feed: the last moves as they fire (top left) — names map event types to the plan's item ids
const MOVE_NAMES = { slide: ["M2", "SLIDE"], slidejump: ["M3", "SLIDE-JUMP"], jump: ["", "JUMP"], vault: ["M6", "VAULT"], mantle: ["M6", "MANTLE"],
  wallrun: ["M7", "WALL-RUN"], launch: ["", "LAUNCH"], walljump: ["M7", "WALL-JUMP"], land: ["C5", "LAND"] };
export function moveFeed(g, t, log, opts = {}) {
  const show = log.filter((e) => e.t <= t && t - e.t < (opts.hold || 2.6) && MOVE_NAMES[e.type] && !(opts.skip || []).includes(e.type) && !(e.type === "land" && (e.speed || 0) < (opts.landMin || 40)));
  const list = show.slice(-5); const x = 28, y0 = opts.y0 ?? 84;
  list.forEach((e, i) => {
    const age = t - e.t, a = clamp(age / 0.08, 0, 1) * (1 - u01(age, (opts.hold || 2.6) - 0.4, opts.hold || 2.6)); const [id, nm] = MOVE_NAMES[e.type];
    const extra = e.type === "slide" ? ` ${e.peak.toFixed(0)} studs/s` : e.type === "land" ? ` ${e.speed.toFixed(0)} studs/s` : "";
    const label = (id ? id + "  " : "") + nm + extra; const y = y0 + i * 46; const pop = 1 + 0.12 * Math.max(0, 1 - age / 0.15);
    g.save(); g.globalAlpha = a; g.translate(x, y); g.scale(pop, pop); g.font = `24px ${FONT}`; const w = g.measureText(label).width + 30;
    panel(g, 0, 0, w, 38, { r: 19, fill: "rgba(12,14,30,0.78)", line: hexA(CAT.MOVEMENT, 0.7), lw: 2 });
    text(g, label, 15, 20, { size: 24, align: "left", color: id ? CAT.MOVEMENT : "#fff" }); g.restore();
  });
}
export { M };
