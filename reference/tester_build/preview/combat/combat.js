// combat.js — "Combat feel" mock-up video for the tester build plan (category VFX, audio on).
// Items: V3 headshot pop · S2 hit sounds that climb · V4 + S4 multi-splat escalation · V10 hit-stop + near-miss ·
//        V11 killer's view stays clear · V13 + S13 low health.
// Pure function of t (no clock, no Math.random). Extra sounds live in tools/sfx_combat.py (names start with combat_);
// the music bed timing there (BED_START, MUFFLE_AT, MUFFLE_END, END) must match the constants below.
import * as M from "../mk.js";
const K = M.K, C = M.C, W = M.W, H = M.H;
const { clamp, lerp, u01 } = M;
const oc = M.ease.outCubic, ic = M.ease.inCubic;

M.boot({ art: { tp1: "../art/bg_tp1.jpg", tp2: "../art/bg_tp2.jpg", arena: "../art/bg_arena1.jpg" } });

// ---------- timeline ----------
const DUR = 46.4;
const T = { v3: 0, s2: 8.8, v4: 13.6, v10: 21.6, v10b: 26.6, v11: 30.8, v13: 36.6, recap: 44.4 };
const BED_START = 0.3, MUFFLE_AT = 40.55;               // tools/sfx_combat.py uses the same numbers
const CUTS = [T.s2, T.v4, T.v10, T.v10b, T.v11, T.v13];
const XH = [960, 540];                                    // crosshair
const GUN1 = [944, 694], GUN2 = [962, 788];               // the player's gun hand in bg_tp1/bg_arena1 and bg_tp2 (image px)
const BODY = (s) => 540 + 25 * s;                          // squidkid origin y that puts its chest on the crosshair
const HEAD = (s) => 540 + 105 * s;                         // ... its head on the crosshair
const GOLD = C.gold, SFXC = C.cat.SFX;
const GREY = "#9aa0b4";

const CAPS = [
  { a: 2.7, b: 8.45, id: "V3", cat: "VFX", title: "Headshot pop", line: "Body: white sparks + white tick · Head: gold star, gold tick + ding" },
  { a: 8.95, b: 13.3, id: "S2", cat: "SFX", title: "Hit sounds that climb", line: "Each quick hit plays the hit tick 1.5 semitones higher" },
  { a: 13.75, b: 21.3, id: "V4 + S4", cat: "VFX", title: "Multi-splat escalation", line: "Each splat within 4 s flashes bigger, with a bigger stinger" },
  { a: 21.75, b: 26.35, id: "V10", cat: "VFX", title: "Hit-stop", line: "A melee or slam hit freezes the victim and camera for 60 ms" },
  { a: 26.75, b: 30.5, id: "V10", cat: "VFX", title: "Near-miss whiz", line: "An enemy round passing close draws a whiz streak + a crack" },
  { a: 30.95, b: 36.3, id: "V11", cat: "VFX", title: "Killer's view stays clear", line: "Point-blank splat goo stays in the world, off your lens" },
  { a: 36.75, b: 39.35, id: "V13", cat: "VFX", title: "Low health: hurt drips", line: "A damaged enemy drips your ink, so you can see who is hurt" },
  { a: 39.6, b: 44.1, id: "V13 + S13", cat: "VFX", title: "Low health: you", line: "Under 30 % HP: red edge pulse + heartbeat + slight muffle" },
];
const RECAP = [
  { id: "V3", cat: "VFX", title: "Headshot pop" },
  { id: "S2", cat: "SFX", title: "Hit sounds that climb" },
  { id: "V4 + S4", cat: "VFX", title: "Multi-splat escalation" },
  { id: "V10", cat: "VFX", title: "Hit-stop + near-miss" },
  { id: "V11", cat: "VFX", title: "Killer's view stays clear" },
  { id: "V13 + S13", cat: "VFX", title: "Low health" },
];

// ---------- events ----------
const V3 = { body: [3.5, 3.8, 4.1], head: [6.0, 7.3] };
const S2 = { b1: [0, 1, 2, 3, 4].map((k) => 9.6 + k * 0.18), b2: [0, 1, 2, 3, 4].map((k) => 11.5 + k * 0.18) };
const V4 = { hits: [[14.42, 14.54, 14.66], [16.17, 16.29, 16.41], [17.97, 18.09, 18.21]], land3: 17.7 };
V4.k = V4.hits.map((h) => h[2]);
const V10 = { HIT: 1.0, STOP: 0.06, fire: [T.v10 + 5.6, T.v10 + 7.0], travel: 0.36, pass: 0.3 };
const V11 = { hits: [31.41, 31.56] }; V11.kill = V11.hits[1];
const V13 = { hits: [37.21, 37.41], enemyShots: [39.85, 40.35], misses: [41.8, 41.93], hpHits: [39.95, 40.45] };
const BEATS = [3.95, 4.17, 4.85, 5.07, 5.75, 5.97, 6.65, 6.87].map((b) => T.v13 + b);

// ---------- sound ----------
const CUES = [];
const SFX_GAIN = 1.15;  // effects a touch louder; the bed keeps its own gain (<= 0.35)
const cue = (t, name, gain = 1, pan = 0) => CUES.push({ t: +t.toFixed(3), name, gain: +(name.startsWith("combat_bed") ? gain : gain * SFX_GAIN).toFixed(3), pan });
cue(0.12, "ui_panel_open", 0.45);
cue(BED_START, "combat_bed", 0.32);
cue(MUFFLE_AT, "combat_bed_muffled", 0.23);
for (const h of V3.body) { cue(h - 0.07, "shot_ak", 0.45); cue(h, "hitmarker", 0.75); }
for (const h of V3.head) { cue(h - 0.07, "shot_ak", 0.45); cue(h, "headshot", 0.9); }
for (const b of [S2.b1, S2.b2]) b.forEach((h, k) => { cue(h - 0.06, "shot_ak", 0.35); cue(h, "combat_tick" + k, 0.8); });
V4.hits.forEach((hs, i) => {
  hs.forEach((h, j) => { cue(h - 0.07, "shot_ak", 0.4); if (j < 2) cue(h, "hitmarker", 0.5); });
  if (i === 0) cue(V4.k[0], "kill_confirm", 0.9);
  else { cue(V4.k[i], "multi_kill", 0.8); cue(V4.k[i] + 0.1, i === 1 ? "combat_stinger2" : "combat_stinger3", i === 1 ? 0.7 : 0.8); }
});
cue(V4.land3, "land", 0.45, 0.3);
cue(T.v10 + 0.88, "melee_swing", 0.7); cue(T.v10 + 1.0, "melee_hit", 0.95);
cue(T.v10 + 1.82, "combat_replay", 0.45);
cue(T.v10 + 1.9 + 0.2, "combat_slowswing", 0.55); cue(T.v10 + 1.9 + 1.2, "combat_slowhit", 0.9);
V10.fire.forEach((f, i) => { cue(f, "shot_ak", 0.3, 0.45); cue(f + V10.pass, "combat_nearmiss", 0.95, i ? 0.8 : -0.8); });
for (const h of V11.hits) cue(h - 0.07, "shot_ak", 0.5);
cue(V11.kill, "kill_confirm", 0.8); cue(V11.kill + 0.2, "combat_lens_splat", 0.85, -0.55);
for (const h of V13.hits) { cue(h - 0.07, "shot_ak", 0.45); cue(h, "hitmarker", 0.7); }
for (const s of V13.enemyShots) cue(s, "shot_ak", 0.4, -0.15);
for (const h of V13.hpHits) cue(h, "hurt", 0.9);
cue(T.v13 + 3.95, "combat_heartbeat", 0.95); cue(T.v13 + 5.75, "combat_heartbeat", 0.95);
for (const s of V13.misses) cue(s, "combat_shot_muffled", 0.5, -0.15);
cue(T.recap + 0.05, "ui_notify", 0.5);

const TAGS = [
  [3.5, "hitmarker"], [6.0, "headshot"], [7.3, "headshot"],
  [9.6, "hit tick, rising"], [11.5, "hit tick, rising"],
  [V4.k[0], "kill_confirm"], [V4.k[1], "double stinger"], [V4.k[2], "triple stinger", 1.5],
  [T.v10 + 1.0, "melee_hit"], [T.v10 + 3.1, "slow-mo hit", 1.3],
  [V10.fire[0] + V10.pass, "near-miss crack"], [V10.fire[1] + V10.pass, "near-miss crack"],
  [V13.hpHits[0], "hurt", 0.8], [T.v13 + 3.95, "heartbeat", 1.6], [T.v13 + 5.75, "heartbeat", 1.6],
];

// ---------- helpers ----------
// where a point of the still lands on screen after M.bg's zoom/drift (so shots leave the baked-in gun hand)
function onBg(p, t, zoom, drift) {
  const z = zoom + 0.012 * Math.sin(t * 0.15);
  return [960 + (p[0] - 960) * z + Math.sin(t * 0.11) * drift, 540 + (p[1] - 540) * z + Math.cos(t * 0.09) * drift * 0.5];
}
function chip(g, s, x, y, { fill = GREY, color = C.ink, size = 24, alpha = 1, h = 42, align = "center" } = {}) {
  g.save(); g.font = `${size}px ${M.FONT}`; const w = g.measureText(s).width + 32; g.restore();
  const x0 = align === "center" ? x - w / 2 : align === "left" ? x : x - w;
  g.save(); g.globalAlpha *= alpha; M.rrect(g, x0, y - h / 2, w, h, 12); g.fillStyle = fill; g.fill(); g.restore();
  M.text(g, s, x0 + w / 2, y + 1, { size, color, alpha });
  return w;
}
// lower third (same look as M.label; the id chip grows to fit "V4 + S4" style ids)
function label2(g, t, { a, b, id, cat = "VFX", title, line }) {
  if (t < a - 0.01 || t > b + 0.35) return;
  const inU = M.ease.outBack(clamp((t - a) / 0.35, 0, 1), 1.2), outU = u01(t, b, b + 0.3), al = (1 - outU) * clamp((t - a) / 0.15, 0, 1);
  const col = C.cat[cat] || "#fff"; const w = 900, h = line ? 118 : 78; const x = 60 - (1 - inU) * 80, y = H - 60 - h;
  g.save(); g.globalAlpha = al;
  M.panel(g, x, y, w, h, { r: 20, fill: "rgba(12,14,30,0.88)", line: M.hexA(col, 0.65), lw: 3 });
  const s = `${cat} ${id}`; g.font = `24px ${M.FONT}`; const cw = Math.max(120, g.measureText(s).width + 30);
  M.rrect(g, x + 18, y + 18, cw, 42, 12); g.fillStyle = col; g.fill();
  M.text(g, s, x + 18 + cw / 2, y + 40, { size: 24, color: C.ink });
  M.text(g, title, x + 36 + cw, y + 40, { size: 34, align: "left", maxW: w - 56 - cw });
  if (line) M.text(g, line, x + 22, y + 88, { size: 24, align: "left", color: "rgba(255,255,255,0.86)", font: M.BODY, weight: 700, maxW: w - 44 });
  g.restore();
}
function starPath(g, x, y, R, r, n, rot) {
  g.beginPath();
  for (let i = 0; i < n * 2; i++) { const a = rot + (i * Math.PI) / n, rr = i % 2 ? r : R; i ? g.lineTo(x + Math.cos(a) * rr, y + Math.sin(a) * rr) : g.moveTo(x + Math.cos(a) * rr, y + Math.sin(a) * rr); }
  g.closePath();
}
// coloured wash in from the screen edges; reach 0..1 = how far in it comes (elliptical so all four edges get it)
function edgeFlash(g, color, a, reach) {
  if (a <= 0.003) return;
  g.save(); g.translate(W / 2, H / 2); g.scale(W / H, 1);
  const R = H / 2, r0 = R * (0.86 - 0.44 * reach), r1 = R * 1.45;
  const rg = g.createRadialGradient(0, 0, r0, 0, 0, r1);
  rg.addColorStop(0, M.hexA(color, 0)); rg.addColorStop(clamp((R - r0) / (r1 - r0), 0.05, 0.95), M.hexA(color, a * 0.85)); rg.addColorStop(1, M.hexA(color, a));
  g.fillStyle = rg; g.fillRect(-R * 1.6, -R * 1.6, R * 3.2, R * 3.2); g.restore();
}
const flashEnv = (t, t0, dur) => { const d = t - t0; if (d < 0) return 0; return d < 0.04 ? d / 0.04 : Math.pow(1 - clamp((d - 0.04) / dur, 0, 1), 2); };
function tickIcon(g, x, y, col, s = 1) {
  g.save(); g.strokeStyle = col; g.lineWidth = 5 * s; g.lineCap = "round"; g.shadowColor = "rgba(0,0,0,0.5)"; g.shadowBlur = 4;
  for (let i = 0; i < 4; i++) { const a = Math.PI / 4 + (i * Math.PI) / 2; g.beginPath(); g.moveTo(x + Math.cos(a) * 8 * s, y + Math.sin(a) * 8 * s); g.lineTo(x + Math.cos(a) * 20 * s, y + Math.sin(a) * 20 * s); g.stroke(); }
  g.restore();
}

// enemy: M.squidkid in the enemy ink plus a front-facing face (ink hair + eyes), optional gun and white hit flash
function enemy(g, x, y, s, { alpha = 1, lean = 0, flash = 0, gun = false } = {}) {
  if (alpha <= 0) return;
  g.save(); g.globalAlpha = alpha * 0.32; g.beginPath(); g.ellipse(x, y + 58 * s, 46 * s, 9 * s, 0, 0, Math.PI * 2); g.fillStyle = "#0b1033"; g.fill(); g.restore();
  M.squidkid(g, x, y, s, C.enemy, { alpha, lean });
  g.save(); g.globalAlpha *= alpha; g.translate(x, y); g.rotate(lean); g.scale(s, s);
  g.fillStyle = C.enemy;
  g.beginPath(); g.moveTo(-37, -114); g.bezierCurveTo(-44, -170, 44, -170, 37, -114); g.quadraticCurveTo(0, -134, -37, -114); g.fill();
  M.rrect(g, -46, -136, 15, 56, 7.5); g.fill(); M.rrect(g, 31, -136, 15, 56, 7.5); g.fill();
  g.fillStyle = "rgba(255,255,255,0.4)"; M.rrect(g, -18, -152, 20, 8, 4); g.fill();
  g.fillStyle = "#171a2e"; g.beginPath(); g.ellipse(-13, -95, 5.5, 8.5, 0, 0, Math.PI * 2); g.fill(); g.beginPath(); g.ellipse(13, -95, 5.5, 8.5, 0, 0, Math.PI * 2); g.fill();
  if (gun) { g.fillStyle = "#2a2d40"; M.rrect(g, 24, -46, 36, 20, 6); g.fill(); g.fillStyle = C.enemy; M.rrect(g, 52, -42, 12, 12, 4); g.fill(); }
  if (flash > 0) {
    g.globalAlpha *= clamp(flash, 0, 1); g.fillStyle = "#fff";
    M.rrect(g, -38, -166, 76, 108, 30); g.fill(); M.rrect(g, -40, -70, 80, 90, 22); g.fill(); M.rrect(g, -36, 18, 30, 40, 10); g.fill(); M.rrect(g, 6, 18, 30, 40, 10); g.fill();
  }
  g.restore();
}
function muzzle(g, t, ts, x, y, color = C.ally) { const d = t - ts; if (d < 0 || d > 0.06) return; M.glow(g, x, y, 48, color, 0.85 * (1 - d / 0.06)); M.dot(g, x, y, 10 * (1 - d / 0.06), "#fff", 0.9); }
function tracers(g, t, hits, gun, to = XH, travel = 0.07) {
  for (const h of hits) {
    const ts = h - travel; if (t < ts || t > h + 0.02) continue;
    muzzle(g, t, ts, gun[0], gun[1]);
    M.shot(g, gun[0], gun[1], to[0], to[1], (t - ts) / travel, C.ally, { width: 9, len: 0.7 });
  }
}
function xhHit(t, list) {
  let best = 0, col = "#fff";
  for (const [h, c] of list) { const d = t - h; if (d >= 0 && d < 0.32) { const v = 1 - d / 0.32; if (v > best) { best = v; col = c; } } }
  return { hit: best, hitColor: col };
}
const flashOf = (t, hits, d = 0.1) => { let f = 0; for (const h of hits) if (t >= h && t < h + d) f = Math.max(f, 1 - (t - h) / d); return f * 0.8; };
function bodySparks(g, t, h, x, y, seed) { M.burst(g, t, h, x, y, { kind: "spark", n: 9, speed: 480, life: 0.22, size: 8, color: "#fff", seed, gravity: 300 }); }
// V3 head hit: gold star pop + white-cored gold sparks
function headPop(g, t, h, x, y, seed) {
  const dt = t - h; if (dt < 0 || dt > 0.9) return;
  const grow = M.ease.outBack(clamp(dt / 0.15, 0, 1), 2.4), fade = 1 - u01(dt, 0.4, 0.85);
  const R = 50 * grow * (1 + 0.18 * u01(dt, 0.15, 0.85));
  M.glow(g, x, y, R * 2.4, GOLD, 0.55 * fade);
  M.ring(g, x, y, R * (1.1 + dt * 2.2), { lw: 6 * fade, color: GOLD, alpha: fade * 0.8 });
  g.save(); g.globalAlpha = fade;
  starPath(g, x, y, R, R * 0.46, 5, dt * 2.2 - Math.PI / 2); g.fillStyle = GOLD; g.fill(); g.lineWidth = 4; g.strokeStyle = "#fff"; g.lineJoin = "round"; g.stroke();
  starPath(g, x, y, R * 0.42, R * 0.2, 5, dt * 2.2 - Math.PI / 2); g.fillStyle = "#fff"; g.fill();
  g.restore();
  M.burst(g, t, h, x, y, { kind: "spark", n: 14, speed: 660, life: 0.4, size: 15, color: GOLD, seed, gravity: 380 });
  M.burst(g, t, h, x, y, { kind: "spark", n: 14, speed: 660, life: 0.4, size: 7, color: "#fff", seed, gravity: 380 });
}
// splat pop when an enemy is splatted (your ink)
function killPop(g, t, k, x, y, s, seed) {
  const dt = t - k; if (dt < 0 || dt > 1.4) return;
  const L = K.land(dt, K.Presets.Splat, 1), d = dt > 0.45 ? K.dry(dt - 0.45, 1) : { s: 1, a: 1 };
  M.inkSplat(g, x, y, 62 * s, C.ally, { seed, grow: L.s * d.s, alpha: d.a, drops: 6 });
  M.burst(g, t, k, x, y, { n: 18, speed: 720 * s, life: 0.6, size: 11 * s, color: C.ally, seed: seed + 1 });
}
function floorSplat(g, t, k, x, y, r, seed) {
  const dt = t - k; if (dt < 0.05) return;
  M.inkSplat(g, x, y, r, C.ally, { seed, grow: K.land(dt - 0.05, K.Presets.Splat, 1).s, squash: 0.3, drops: 4, alpha: 0.92 });
}
function stinger(g, t, t0, txt, size, hold, y = 330) {
  const dt = t - t0; if (dt < 0 || dt > hold + 0.4) return;
  const L = K.land(dt, K.Presets.Stamp, 1), out = u01(dt, hold, hold + 0.35), a = L.a * (1 - out);
  g.save(); g.translate(960, y); g.rotate((L.r * Math.PI) / 180); const sc = L.s * (1 + 0.2 * out); g.scale(sc, sc);
  M.text(g, txt, 0, 4, { size, color: "#fff", stroke: 24, strokeColor: "rgba(40,16,0,0.9)", alpha: a, shadow: 10 });
  M.text(g, txt, 0, 4, { size, color: "#fff", stroke: 11, strokeColor: C.ally, alpha: a });
  g.restore();
}
function dips(g, t) {
  let a = 0; for (const c of CUTS) a = Math.max(a, 1 - Math.abs(t - c) / 0.16);
  if (a > 0) { g.fillStyle = `rgba(4,6,16,${0.88 * a})`; g.fillRect(0, 0, W, H); }
}

// ---------- V3 headshot pop ----------
function legendV3(g, t) {
  if (t < 3.6 || t > 8.75) return;
  const a = clamp((t - 3.6) / 0.25, 0, 1) * (1 - u01(t, 8.45, 8.75)), r2 = clamp((t - 6.05) / 0.22, 0, 1);
  const x = 470, y = 92, w = 860, h = 88 + 58 * oc(r2), r2a = clamp((t - 6.2) / 0.15, 0, 1);
  M.panel(g, x, y, w, h, { alpha: a });
  const row = (i, col, name, desc, al) => {
    const yy = y + 44 + i * 58;
    g.save(); g.globalAlpha = al; tickIcon(g, x + 48, yy, col); g.restore();
    M.text(g, name, x + 92, yy + 1, { size: 30, align: "left", color: col, alpha: al });
    M.text(g, desc, x + 320, yy + 1, { size: 26, align: "left", font: M.BODY, weight: 700, color: "rgba(255,255,255,0.88)", alpha: al });
  };
  row(0, "#fff", "BODY HIT", "white sparks + white tick", a);
  if (r2a > 0) row(1, GOLD, "HEADSHOT", "gold star + gold tick + ding", a * r2a);
}
function drawV3(g, t) {
  const Z = 1.05, D = 8;
  M.bg(g, "tp1", t, { zoom: Z, drift: D });
  const gun = onBg(GUN1, t, Z, D);
  const As = 0.62, Ay = BODY(As), Bs = 0.92, By = HEAD(Bs);
  const Ax = t < 4.4 ? 948 + 23 * (t - 3.5) : 968.7 + 160 * (t - 4.4);
  const Abob = t > 4.4 ? 5 * Math.abs(Math.sin(t * 12)) : 0;
  enemy(g, Ax, Ay - Abob, As, { flash: flashOf(t, V3.body) });
  const Bx = t < 6.0 ? 960 + 70 * (t - 6.0) : t < 7.3 ? 960 + 12 * oc(clamp((t - 6) / 0.3, 0, 1)) : 972 + 10 * oc(clamp((t - 7.3) / 0.3, 0, 1));
  const Bbob = t < 6.0 ? 5 * Math.abs(Math.sin(t * 9)) : 0;
  const Blean = -0.2 * (M.pulse(t, 6.0, 0.32) + M.pulse(t, 7.3, 0.32));
  enemy(g, Bx, By - Bbob, Bs, { lean: Blean, flash: flashOf(t, V3.head) });
  tracers(g, t, [...V3.body, ...V3.head], gun);
  V3.body.forEach((h, i) => bodySparks(g, t, h, 958 + i * 3, 541, 11 + i));
  V3.head.forEach((h, i) => headPop(g, t, h, 960, 540, 31 + i));
  M.crosshair(g, 960, 540, xhHit(t, [...V3.body.map((h) => [h, "#fff"]), ...V3.head.map((h) => [h, GOLD])]));
  legendV3(g, t);
}

// ---------- S2 hit sounds that climb ----------
function ladder(g, t) {
  if (t < 9.15 || t > 13.5) return;
  const a = clamp((t - 9.15) / 0.3, 0, 1) * (1 - u01(t, 13.2, 13.5));
  const x = 1340, y = 230, w = 520, h = 420;
  M.panel(g, x, y, w, h, { alpha: a, fill: "rgba(16,18,36,0.94)" });
  M.text(g, "HIT TICK PITCH", x + w / 2, y + 44, { size: 30, alpha: a });
  const burst = t < 11.3 ? S2.b1 : S2.b2;
  for (let i = 0; i < 5; i++) {
    const bh = 70 + i * 48, bx = x + 40 + i * 92, by = y + 330;
    const on = t >= burst[i], fl = on ? Math.max(0, 1 - (t - burst[i]) / 0.3) : 0;
    g.save(); g.globalAlpha = a;
    if (fl > 0) { g.shadowColor = SFXC; g.shadowBlur = 30 * fl; }
    M.rrect(g, bx, by - bh - 8 * fl, 72, bh + 8 * fl, 12); g.fillStyle = on ? SFXC : "rgba(255,255,255,0.13)"; g.fill();
    g.restore();
    M.text(g, i ? `+${1.5 * i}` : "+0", bx + 36, by + 32, { size: 26, alpha: a, color: on ? "#fff" : "rgba(255,255,255,0.55)" });
  }
  M.text(g, "+1.5 semitones per hit", x + w / 2, y + h + 46, { size: 34, color: SFXC, stroke: 9, alpha: a });
}
function drawS2(g, t) {
  const Z = 1.12, D = 8;
  M.bg(g, "arena", t, { zoom: Z, drift: D });
  const gun = onBg(GUN1, t, Z, D);
  const s = 0.75, y = BODY(s);
  const c1x = t < 10.55 ? 960 + 6 * Math.sin(t * 3) : 960 + 6 * Math.sin(10.55 * 3) - 560 * ic(clamp((t - 10.55) / 0.6, 0, 1));
  enemy(g, c1x, y - (t > 10.55 ? 6 * Math.abs(Math.sin(t * 13)) : 0), s, { alpha: 1 - u01(t, 10.95, 11.15), flash: flashOf(t, S2.b1, 0.08) });
  const c2x = t < 10.7 ? 1600 : t < 11.4 ? lerp(1600, 960, oc((t - 10.7) / 0.7)) : 960 + 5 * Math.sin((t - 11.4) * 3);
  enemy(g, c2x, y - (t > 10.7 && t < 11.4 ? 6 * Math.abs(Math.sin(t * 13)) : 0), s, { flash: flashOf(t, S2.b2, 0.08) });
  const all = [...S2.b1, ...S2.b2];
  tracers(g, t, all, gun, XH, 0.06);
  all.forEach((h, i) => bodySparks(g, t, h, 957 + (i % 3) * 3, 539 + (i % 2) * 4, 51 + i));
  M.crosshair(g, 960, 540, xhHit(t, all.map((h) => [h, "#fff"])));
  ladder(g, t);
}

// ---------- V4 + S4 multi-splat escalation ----------
function chainPill(g, t) {
  let n = 0, last = -1; for (const k of V4.k) if (t >= k) { n++; last = k; }
  if (!n) return;
  const el = t - last, a = clamp((t - V4.k[0]) / 0.15, 0, 1) * (1 - u01(t, T.v10 - 0.35, T.v10 - 0.1));
  const x = 960, y = 150, w = 480, h = 64;
  g.save(); g.globalAlpha = a;
  const pop = K.punch(el, 1.1, 1);
  g.translate(x, y); g.scale(pop, pop); g.translate(-x, -y);
  M.panel(g, x - w / 2, y - h / 2, w, h, { r: 32, fill: "rgba(12,14,30,0.88)", line: M.hexA(C.ally, 0.75), lw: 3 });
  M.text(g, `SPLAT ×${n}`, x - w / 2 + 28, y + 1, { size: 30, align: "left", color: C.ally });
  const bx = x - w / 2 + 196, bw = 180, f = 1 - clamp(el / 4, 0, 1);
  M.rrect(g, bx, y - 9, bw, 18, 9); g.fillStyle = "rgba(255,255,255,0.15)"; g.fill();
  if (f > 0) { M.rrect(g, bx, y - 9, Math.max(18, bw * f), 18, 9); g.fillStyle = C.ally; g.fill(); }
  M.text(g, `${(4 * f).toFixed(1)} s`, bx + bw + 14, y + 1, { size: 26, align: "left" });
  g.restore();
  M.text(g, "next splat within 4 s keeps the chain", x, y + 56, { size: 24, font: M.BODY, weight: 700, color: "rgba(255,255,255,0.9)", stroke: 6, alpha: a });
}
function miniFlash(g, x, y, w, h, lvl, a) {
  g.save(); g.globalAlpha *= a; M.rrect(g, x, y, w, h, 6); g.fillStyle = "#1b2140"; g.fill(); g.clip();
  g.shadowColor = C.ally; g.shadowBlur = 26 * lvl; g.lineWidth = 3 + 16 * lvl; g.strokeStyle = M.hexA(C.ally, 0.45 + 0.55 * lvl);
  M.rrect(g, x, y, w, h, 6); g.stroke(); g.restore();
}
const ESC = [
  { n: "×1", txt: "edge flash in your ink", lvl: 0.25 },
  { n: "×2", txt: "bigger flash + DOUBLE SPLAT!", lvl: 0.6 },
  { n: "×3", txt: "bigger again + TRIPLE SPLAT!", lvl: 1 },
];
function escRows(g, t) {
  const out = 1 - u01(t, T.v10 - 0.35, T.v10 - 0.1);
  ESC.forEach((e, i) => {
    const t0 = V4.k[i] + 0.05; if (t < t0) return;
    const a = clamp((t - t0) / 0.2, 0, 1) * out, y = 640 + i * 80, x = 60 - (1 - oc(clamp((t - t0) / 0.25, 0, 1))) * 40;
    M.panel(g, x, y - 32, 620, 64, { r: 18, alpha: a });
    miniFlash(g, x + 16, y - 20, 72, 40, e.lvl, a);
    M.text(g, e.n, x + 124, y + 1, { size: 30, color: C.ally, alpha: a });
    M.text(g, e.txt, x + 166, y + 1, { size: 26, align: "left", alpha: a, maxW: 436 });
  });
}
function drawV4(g, t) {
  const Z = 1.07, D = 8;
  const sh = M.shakeOffset(t, [{ t0: V4.k[1], amp: 6, dur: 0.25 }, { t0: V4.k[2], amp: 12, dur: 0.35 }]);
  g.save(); g.translate(sh.x, sh.y);
  M.bg(g, "tp2", t, { zoom: Z, drift: D });
  const gun = onBg(GUN2, t, Z, D);
  const S = [0.62, 0.78, 0.85];
  V4.k.forEach((k, i) => floorSplat(g, t, k, 960, BODY(S[i]) + 58 * S[i], 70 + 18 * i, 60 + i));
  // E1: standing in the open
  if (t < V4.k[0]) enemy(g, 960 + 5 * Math.sin(t * 3), BODY(S[0]), S[0], { flash: flashOf(t, V4.hits[0]) });
  // E2: runs in from the left
  if (t < V4.k[1] && t > 14.9) {
    const u = clamp((t - 14.9) / 1.05, 0, 1), x = lerp(300, 960, oc(u)), bob = u < 1 ? 7 * Math.abs(Math.sin(t * 14)) : 0;
    enemy(g, x, BODY(S[1]) - bob, S[1], { flash: flashOf(t, V4.hits[1]), lean: u < 1 ? 0.12 * (1 - u) : 0 });
  }
  // E3: waits on the pillar, then jumps down in front of you
  if (t < V4.k[2]) {
    const u = clamp((t - 16.9) / 0.8, 0, 1), x = lerp(1395, 960, u), y = lerp(336, BODY(S[2]), u) - 210 * Math.sin(Math.PI * u);
    enemy(g, x, y, S[2], { flash: flashOf(t, V4.hits[2]) });
    if (t > V4.land3) M.burst(g, t, V4.land3, 960, BODY(S[2]) + 58 * S[2], { n: 10, speed: 260, life: 0.35, size: 7, color: C.ally, seed: 70, spread: 2.2, gravity: 900 });
  }
  V4.hits.forEach((hs, i) => { tracers(g, t, hs, gun); hs.slice(0, 2).forEach((h, j) => bodySparks(g, t, h, 958 + j * 4, 541, 80 + i * 3 + j)); });
  V4.k.forEach((k, i) => killPop(g, t, k, 960, 540, S[i] + 0.25 * i, 90 + i));
  g.restore();
  M.crosshair(g, 960, 540, xhHit(t, V4.hits.flat().map((h) => [h, "#fff"])));
  const LV = [[0.38, 0.12, 0.5], [0.56, 0.48, 0.7], [0.78, 0.85, 0.95]];
  V4.k.forEach((k, i) => edgeFlash(g, C.ally, LV[i][0] * flashEnv(t, k, LV[i][2]), LV[i][1]));
  stinger(g, t, V4.k[1], "DOUBLE SPLAT!", 92, 1.25);
  stinger(g, t, V4.k[2], "TRIPLE SPLAT!", 120, 2.4);
  chainPill(g, t);
  escRows(g, t);
}

// ---------- V10 hit-stop (part A) ----------
// act = action time (real pass, then a ×0.1 replay of the moment); ev = action time after the 60 ms hit-stop freeze
function actA(tau) { if (tau < 1.85) return tau; if (tau < 1.9) return 0.88; if (tau < 4.7) return 0.88 + (tau - 1.9) * 0.1; return 1.16 + (tau - 4.7); }
const evOf = (a) => (a < V10.HIT ? a : a < V10.HIT + V10.STOP ? V10.HIT : a - V10.STOP);
function swingArc(g, ev) {
  const p = (ev - (V10.HIT - 0.1)) / 0.2; if (p <= 0 || p > 1.5) return;
  const cx = 960, cy = 930, R = 420, A = (q) => lerp(-0.08 * Math.PI, -0.92 * Math.PI, q);
  const head = Math.min(p, 1), tail = clamp(p - 0.5, 0, 1); if (head - tail < 0.01) return;
  const N = 18;
  g.save(); g.lineCap = "round";
  for (let i = 0; i < N; i++) {
    const q0 = lerp(tail, head, i / N), q1 = lerp(tail, head, (i + 1) / N), k = (i + 1) / N;
    g.beginPath(); g.arc(cx, cy, R, A(q0), A(q1), true);
    g.lineWidth = 6 + 34 * k; g.strokeStyle = `rgba(255,255,255,${0.15 + 0.8 * k})`; g.stroke();
  }
  g.beginPath(); g.arc(cx, cy, R, A(Math.max(tail, head - 0.08)), A(head), true); g.lineWidth = 46; g.strokeStyle = M.hexA(C.ally, 0.35); g.stroke();
  g.restore();
}
function impactStar(g, ev, x, y) {
  const d = ev - V10.HIT; if (d < 0 || d > 0.25) return;
  const a = 1 - d / 0.25, R = 120 * (1 + d * 1.6);
  g.save(); g.globalAlpha = a; M.glow(g, x, y, R * 1.4, "#ffffff", 0.6);
  starPath(g, x, y, R, R * 0.28, 8, 0.2); g.fillStyle = "#fff"; g.fill();
  starPath(g, x, y, R * 0.55, R * 0.16, 8, 0.2); g.fillStyle = M.hexA(C.ally, 0.9); g.fill();
  g.restore();
}
function hitStopTag(g, x, y, a, big = 1) {
  if (a <= 0) return;
  g.save(); g.globalAlpha = a; g.translate(x, y); g.scale(big, big);
  M.panel(g, -170, -38, 340, 76, { r: 38, fill: "rgba(12,14,30,0.9)", line: GOLD, lw: 4 });
  g.fillStyle = GOLD; M.rrect(g, -140, -18, 11, 36, 4); g.fill(); M.rrect(g, -122, -18, 11, 36, 4); g.fill();
  M.text(g, "hit-stop 60 ms", 22, 2, { size: 32 });
  g.restore();
}
function replayBar(g, act, a) {
  if (a <= 0) return;
  const x0 = 610, x1 = 1310, y = 214, A0 = 0.88, A1 = 1.16, X = (v) => lerp(x0, x1, (v - A0) / (A1 - A0));
  g.save(); g.globalAlpha = a;
  M.panel(g, x0 - 30, y - 50, x1 - x0 + 60, 126, { r: 18 });
  M.rrect(g, x0, y - 8, x1 - x0, 16, 8); g.fillStyle = "rgba(255,255,255,0.18)"; g.fill();
  M.rrect(g, X(V10.HIT), y - 14, X(V10.HIT + V10.STOP) - X(V10.HIT), 28, 6); g.fillStyle = GOLD; g.fill();
  M.text(g, "hit-stop 60 ms", (X(V10.HIT) + X(V10.HIT + V10.STOP)) / 2, y - 30, { size: 24, color: GOLD });
  M.text(g, "swing", X(0.9), y + 38, { size: 24, color: "rgba(255,255,255,0.85)" });
  M.text(g, "hit", X(V10.HIT), y + 38, { size: 24, color: "rgba(255,255,255,0.85)" });
  M.text(g, "knock-back", X(1.11), y + 38, { size: 24, color: "rgba(255,255,255,0.85)" });
  const px = X(clamp(act, A0, A1)); g.fillStyle = "#fff"; M.rrect(g, px - 3, y - 22, 6, 44, 3); g.fill();
  g.restore();
}
function drawV10a(g, t) {
  const tau = t - T.v10, act = actA(tau), ev = evOf(act), frozen = act >= V10.HIT && act < V10.HIT + V10.STOP;
  const replay = tau >= 1.9 && tau < 4.7;
  const u = (ev - V10.HIT) / 0.35, amp = ev >= V10.HIT && u < 1 ? 22 * (1 - u) * (1 - u) : 0;
  g.save(); g.translate(Math.sin(ev * 97) * amp, Math.cos(ev * 83) * amp);
  M.bg(g, "arena", T.v10 + ev, { zoom: 1.1, drift: 6, dark: replay ? 0.12 : 0 });
  const s0 = 1.3, k = ev >= V10.HIT ? oc(clamp((ev - V10.HIT) / 0.3, 0, 1)) : 0;
  const vx = 960 + 5 * Math.sin(Math.min(ev, V10.HIT) * 4) + 120 * k, lean = -0.32 * Math.sin(Math.PI * clamp((ev - V10.HIT) / 0.5, 0, 1));
  const fl = frozen ? 1 : ev >= V10.HIT ? Math.max(0, 1 - (ev - V10.HIT) / 0.12) : 0;
  enemy(g, vx, BODY(s0) - 30 * k, s0 * (1 - 0.1 * k), { lean, flash: fl * 0.6 });
  impactStar(g, ev, 960, 540);
  M.burst(g, ev, V10.HIT, 960, 540, { n: 16, speed: 760, life: 0.5, size: 12, color: C.ally, seed: 5, gravity: 1300 });
  swingArc(g, ev);
  g.restore();
  M.crosshair(g, 960, 540, { alpha: 0.9 });
  // freeze-frame border while frozen
  if (frozen) { g.save(); g.strokeStyle = "rgba(255,255,255,0.9)"; g.lineWidth = 14; g.strokeRect(7, 7, W - 14, H - 14); g.restore(); }
  // tags
  const realTag = tau >= V10.HIT && tau < 1.85 ? clamp((tau - V10.HIT) / 0.08, 0, 1) * (1 - u01(tau, 1.6, 1.85)) : 0;
  const repT0 = 1.9 + (V10.HIT - 0.88) / 0.1, repT1 = repT0 + V10.STOP / 0.1;
  const repTag = tau >= repT0 ? clamp((tau - repT0) / 0.06, 0, 1) * (1 - u01(tau, repT1 + 0.25, repT1 + 0.5)) : 0;
  hitStopTag(g, 1290, 380, Math.max(realTag, repTag), repTag > 0 ? 1.12 : 1);
  if (frozen && replay) M.text(g, "victim + camera frozen", 1290, 452, { size: 26, color: GOLD, stroke: 7 });
  // speed chip + replay timeline
  const chipA = clamp(tau / 0.2, 0, 1) * (1 - u01(t, T.v10b - 0.25, T.v10b - 0.1));
  if (replay) chip(g, "REPLAY  ×0.1 speed", 960, 112, { fill: "#ffffff", size: 26, alpha: chipA });
  else chip(g, "REAL SPEED", 960, 112, { fill: GREY, size: 26, alpha: chipA });
  replayBar(g, act, replay ? clamp((tau - 1.9) / 0.2, 0, 1) * (1 - u01(tau, 4.5, 4.7)) : 0);
  // white cut into the replay
  const cut = 1 - Math.abs(tau - 1.875) / 0.08; if (cut > 0) { g.fillStyle = `rgba(255,255,255,${0.8 * cut})`; g.fillRect(0, 0, W, H); }
}

// ---------- V10 near-miss (part B) ----------
function whiz(g, t, tf, sx, sy, ex, ey) {
  const dur = V10.travel, dt = t - tf; if (dt < 0 || dt > dur + 0.75) return;
  const P = (u) => { const k = u * u; return [lerp(sx, ex, k), lerp(sy, ey, k)]; };
  const Wd = (u) => 4 + 56 * u * u;
  const u = dt / dur, len = Math.hypot(ex - sx, ey - sy), nx = -(ey - sy) / len, ny = (ex - sx) / len, N = 14;
  const seg = (a0, a1, wk, col, al) => {
    for (let i = 0; i < N; i++) {
      const a = lerp(a0, a1, i / N), b = lerp(a0, a1, (i + 1) / N), [x1, y1] = P(a), [x2, y2] = P(b);
      g.globalAlpha = al * ((i + 1) / N); g.strokeStyle = col; g.lineWidth = Wd(b) * wk;
      g.beginPath(); g.moveTo(x1, y1); g.lineTo(x2, y2); g.stroke();
    }
  };
  g.save(); g.lineCap = "round";
  if (u <= 1) {
    const u0 = Math.max(0, u - 0.45);
    seg(u0, u, 1, C.enemy, 1); seg(u0, u, 0.28, "#e8efff", 0.95);
    const [hx, hy] = P(u); g.globalAlpha = 1; M.dot(g, hx, hy, Wd(u) * 0.55, "#e8efff");
  } else {
    const ra = 1 - (dt - dur) / 0.45; if (ra > 0) seg(0.3, 1, 0.6, C.enemy, 0.45 * ra);
  }
  // whiz lines along the near end of the path, lingering a moment after the round has gone
  const la = u <= 1 ? clamp((u - 0.5) / 0.2, 0, 1) : 1 - (dt - dur) / 0.75;
  if (la > 0) {
    const [ax, ay] = P(0.55), [bx, by] = P(Math.min(u, 1));
    [-46, -18, 16, 48].forEach((o, i) => {
      g.globalAlpha = la * (0.9 - i * 0.12); g.strokeStyle = "#fff"; g.lineWidth = 5 - i * 0.7;
      g.beginPath(); g.moveTo(ax + nx * o * 0.3, ay + ny * o * 0.3); g.lineTo(bx + nx * o, by + ny * o); g.stroke();
    });
  }
  g.restore();
}
function sideWash(g, side, a) { // brief air-pressure wash on the side the round passed
  if (a <= 0) return; const x0 = side < 0 ? 0 : W, x1 = side < 0 ? 380 : W - 380;
  const lg = g.createLinearGradient(x0, 0, x1, 0); lg.addColorStop(0, `rgba(230,240,255,${0.32 * a})`); lg.addColorStop(1, "rgba(230,240,255,0)");
  g.fillStyle = lg; g.fillRect(Math.min(x0, x1), 0, 380, H);
}
function nearInset(g, t) {
  const t0 = T.v10b + 0.5; if (t < t0) return;
  const a = clamp((t - t0) / 0.3, 0, 1) * (1 - u01(t, T.v11 - 0.3, T.v11 - 0.1));
  const x = 1480, y = 160, w = 380, h = 270;
  M.panel(g, x, y, w, h, { alpha: a });
  M.text(g, "TOP VIEW", x + w / 2, y + 30, { size: 24, alpha: a, color: "rgba(255,255,255,0.8)" });
  const you = [x + 190, y + 190], foe = [x + 250, y + 70];
  g.save(); g.globalAlpha = a; g.setLineDash([8, 8]); g.strokeStyle = "rgba(255,255,255,0.7)"; g.lineWidth = 3;
  g.beginPath(); g.arc(you[0], you[1], 46, 0, Math.PI * 2); g.stroke(); g.setLineDash([]);
  // the two round paths, each grazing the zone
  const ends = [[x + 97, y + 250], [x + 222, y + 262]];
  V10.fire.forEach((f, i) => {
    const on = t >= f, p = clamp((t - f) / V10.travel, 0, 1);
    g.strokeStyle = on ? M.hexA(C.enemy, 0.95) : "rgba(255,255,255,0.15)"; g.lineWidth = 4;
    const [ex, ey] = ends[i]; g.beginPath(); g.moveTo(foe[0], foe[1]); g.lineTo(lerp(foe[0], ex, on ? p : 1), lerp(foe[1], ey, on ? p : 1)); g.stroke();
  });
  g.restore();
  M.dot(g, foe[0], foe[1], 12, C.enemy, a); M.dot(g, you[0], you[1], 13, C.ally, a);
  M.text(g, "near-miss zone", you[0] - 4, you[1] + 66, { size: 22, alpha: a, color: "rgba(255,255,255,0.85)" });
}
function drawV10b(g, t) {
  const Z = 1.06, D = 6;
  M.bg(g, "tp1", t, { zoom: Z, drift: D });
  const s = 0.6, nx = 1232, ny = BODY(s) + 18, tip = [nx + 58 * s, ny - 36 * s];
  enemy(g, nx + 4 * Math.sin(t * 2.2), ny, s, { gun: true });
  V10.fire.forEach((f) => muzzle(g, t, f, tip[0], tip[1], C.enemy));
  whiz(g, t, V10.fire[0], tip[0], tip[1], -170, 790);
  whiz(g, t, V10.fire[1], tip[0], tip[1], 2090, 860);
  M.crosshair(g, 960, 540, {});
  V10.fire.forEach((f, i) => {
    const p = f + V10.pass; sideWash(g, i ? 1 : -1, t >= p ? Math.max(0, 1 - (t - p) / 0.35) : 0);
    const a = t >= p ? clamp((t - p) / 0.08, 0, 1) * (1 - u01(t, p + 0.9, p + 1.15)) : 0;
    if (a > 0) chip(g, "NEAR MISS", i ? 1640 : 300, i ? 640 : 590, { fill: "#ffffff", size: 28, alpha: a, h: 48 });
  });
  nearInset(g, t);
}

// ---------- V11 killer's view stays clear (split screen) ----------
const LENS = [
  { x: 900, y: 500, r: 230, seed: 3 }, { x: 1185, y: 735, r: 150, seed: 5 }, { x: 650, y: 780, r: 125, seed: 7 },
  { x: 1260, y: 345, r: 92, seed: 9 }, { x: 610, y: 330, r: 72, seed: 11 },
];
function lensGoo(g, t, t0) {
  const dt = t - t0; if (dt < 0) return;
  const fade = 1 - u01(dt, 3.6, 4.2), slide = 80 * ic(u01(dt, 3.6, 4.2)); if (fade <= 0) return;
  LENS.forEach((b, i) => {
    const fly = clamp(dt / 0.2, 0, 1);
    if (fly < 1) { const k = ic(fly); M.inkSplat(g, lerp(960, b.x, k), lerp(540, b.y, k), b.r * (0.1 + 0.7 * k), C.ally, { seed: b.seed, drops: 0 }); return; }
    const L = K.land(dt - 0.2, K.Presets.Splat, 1), y = b.y + slide;
    // drips running down the glass
    g.save(); g.globalAlpha = fade * 0.95; g.fillStyle = C.ally;
    for (let j = 0; j < 2; j++) {
      const dx = (j ? 0.35 : -0.25) * b.r, len = (40 + 60 * j + b.r * 0.4) * oc(clamp((dt - 0.25) / 2.2, 0, 1)), w = b.r * (0.13 - j * 0.03);
      M.rrect(g, b.x + dx - w / 2, y + b.r * 0.55, w, len + b.r * 0.2, w / 2); g.fill(); M.dot(g, b.x + dx, y + b.r * 0.6 + len + b.r * 0.12, w * 0.8, C.ally, fade);
    }
    g.restore();
    M.inkSplat(g, b.x, y, b.r, C.ally, { seed: b.seed, grow: L.s, alpha: 0.95 * fade, drops: 3 });
    g.save(); g.globalAlpha = 0.5 * fade; g.beginPath(); g.ellipse(b.x - b.r * 0.3, y - b.r * 0.35, b.r * 0.28, b.r * 0.12, -0.5, 0, Math.PI * 2); g.fillStyle = "#fff"; g.fill(); g.restore();
  });
}
function world11(g, t, planned) {
  const Z = 1.04, D = 6;
  M.bg(g, "tp2", t, { zoom: Z, drift: D });
  const gun = onBg(GUN2, t, Z, D), tau = t - T.v11;
  // the next enemy steps out behind (from the pillar)
  const ns = 0.55, n2 = clamp((tau - 1.3) / 0.7, 0, 1), n2x = lerp(1330, 1060, oc(n2)), n2y = 520;
  if (tau > 1.3) enemy(g, n2x, n2y - (n2 < 1 ? 5 * Math.abs(Math.sin(t * 12)) : 0), ns, { alpha: clamp((tau - 1.3) / 0.15, 0, 1) });
  floorSplat(g, t, V11.kill, 960, BODY(2) + 116, 150, 41);
  if (t < V11.kill) enemy(g, 960 + 4 * Math.sin(t * 2.5), BODY(2), 2, { flash: flashOf(t, V11.hits) });
  tracers(g, t, V11.hits, gun);
  bodySparks(g, t, V11.hits[0], 958, 542, 44);
  // the splat itself
  const dt = t - V11.kill;
  if (dt >= 0 && dt < 1.2) {
    const L = K.land(dt, K.Presets.Splat, 1), d = dt > 0.4 ? K.dry(dt - 0.4, 1) : { s: 1, a: 1 };
    M.inkSplat(g, 960, 560, 120, C.ally, { seed: 43, grow: L.s * d.s, alpha: d.a, drops: 0 });
    if (planned) { // goo is thrown out sideways and down, never at the lens
      M.burst(g, t, V11.kill, 960, 560, { n: 14, speed: 900, life: 0.7, size: 16, color: C.ally, seed: 45, dir: 0, spread: 1.0, gravity: 1500 });
      M.burst(g, t, V11.kill, 960, 560, { n: 14, speed: 900, life: 0.7, size: 16, color: C.ally, seed: 46, dir: Math.PI, spread: 1.0, gravity: 1500 });
    } else M.burst(g, t, V11.kill, 960, 560, { n: 10, speed: 600, life: 0.5, size: 14, color: C.ally, seed: 47 });
  }
  M.crosshair(g, 960, 540, xhHit(t, V11.hits.map((h) => [h, "#fff"])));
  if (!planned) lensGoo(g, t, V11.kill);
  // notes about the next enemy
  const na = tau > 2.2 ? clamp((tau - 2.2) / 0.25, 0, 1) * (1 - u01(t, T.v13 - 0.35, T.v13 - 0.15)) : 0;
  if (na > 0) {
    const cx = n2x, cy = n2y - 25 * ns;
    if (planned) {
      M.ring(g, cx, cy, 78, { lw: 5, color: "#fff", alpha: na });
      M.text(g, "next target in view", cx, cy - 112, { size: 28, stroke: 8, alpha: na });
    } else {
      if (tau < 4.3) { // dashed ghost of the hidden enemy while the goo still covers it
        g.save(); g.globalAlpha = na * 0.85; g.setLineDash([10, 8]); g.strokeStyle = "#fff"; g.lineWidth = 4;
        M.rrect(g, cx - 32, cy - 72, 64, 140, 22); g.stroke(); g.restore();
      }
      M.text(g, "next target hidden", cx, cy - 112, { size: 28, stroke: 8, alpha: na * (1 - u01(tau, 4.3, 4.6)) });
    }
  }
}
function drawV11(g, t) {
  for (const side of [0, 1]) {
    g.save(); g.beginPath(); g.rect(side * 960, 0, 960, H); g.clip(); g.translate(side ? 480 : -480, 0);
    world11(g, t, side === 1);
    g.restore();
  }
  g.save(); g.fillStyle = "rgba(10,12,28,0.9)"; g.fillRect(956, 0, 8, H); g.restore();
  const a = clamp((t - T.v11 - 0.1) / 0.25, 0, 1) * (1 - u01(t, T.v13 - 0.3, T.v13 - 0.12));
  chip(g, "TODAY", 480, 150, { fill: GREY, size: 30, h: 50, alpha: a });
  chip(g, "PLANNED", 1440, 150, { fill: C.lime, size: 30, h: 50, alpha: a });
  M.text(g, "goo lands on your screen", 480, 208, { size: 28, stroke: 8, alpha: a });
  M.text(g, "goo stays off the lens", 1440, 208, { size: 28, stroke: 8, alpha: a });
}

// ---------- V13 + S13 low health ----------
function hurtDrips(g, t, t0, x, y, s, seed) {
  const dt = t - t0; if (dt < 0) return;
  const R = M.rand(seed), a = clamp(dt / 0.15, 0, 1);
  const spots = [[-20, -42], [20, -14], [-6, 8], [-22, -118]];
  g.save(); g.globalAlpha *= a; g.fillStyle = C.ally;
  spots.forEach(([ox, oy], i) => {
    const px = x + ox * s, py = y + oy * s, per = 0.75 + R() * 0.45, ph = R();
    M.blobPath(g, px, py, 14 * s, { seed: seed + i, lumps: 6, spike: 0.25 }); g.fillStyle = C.ally; g.fill();
    const u = (dt / per + ph) % 1, w = 10 * s;
    const len = 40 * s * (u < 0.65 ? oc(u / 0.65) : 1 - 0.75 * ((u - 0.65) / 0.35));
    M.rrect(g, px - w / 2, py, w, len + w, w / 2); g.fill();
    M.dot(g, px, py + len + w * 0.3, w * 0.8, C.ally);
    if (u > 0.65) { const f = (u - 0.65) / 0.35; M.dot(g, px, py + 40 * s + 10 + 240 * f * f * s, w * 0.7, C.ally, 1 - f); }
  });
  g.restore();
}
function hpBar(g, t, hp, low) {
  const x = 1290, y = 930, w = 570, h = 70, f = hp / 200;
  const pulse = low ? beatAmt(t) : 0;
  M.panel(g, x, y, w, h, { r: 22, line: low ? M.hexA(C.red, 0.5 + 0.5 * pulse) : C.panelLine, lw: 3 });
  M.text(g, "HP", x + 42, y + h / 2 + 1, { size: 30 });
  const bx = x + 84, bw = w - 250;
  M.rrect(g, bx, y + 24, bw, 22, 11); g.fillStyle = "rgba(255,255,255,0.14)"; g.fill();
  const col = f > 0.5 ? "#62e35b" : f > 0.3 ? "#ffcf3a" : C.red;
  M.rrect(g, bx, y + 24, Math.max(22, bw * f), 22, 11); g.fillStyle = col; g.fill();
  M.text(g, `${Math.round(hp)} / 200`, x + w - 24, y + h / 2 + 1, { size: 28, align: "right", color: low ? C.red : "#fff" });
}
function beatAmt(t) { let a = 0; BEATS.forEach((b, i) => { if (t >= b) a += (i % 2 ? 0.55 : 1) * Math.exp(-(t - b) / 0.2); }); return Math.min(1, a); }
function lowRows(g, t) {
  const t0 = T.v13 + 4.0; if (t < t0) return;
  const out = 1 - u01(t, T.recap - 0.2, T.recap);
  const x = 1330, y = 250, w = 530;
  const rows = [["TODAY", GREY, "red edge pulse"], ["PLANNED", C.lime, "heartbeat sound"], ["PLANNED", C.lime, "slight muffle"]];
  const pa = clamp((t - t0) / 0.25, 0, 1) * out;
  M.panel(g, x, y, w, 236, { alpha: pa });
  M.text(g, "UNDER 30 % HP", x + w / 2, y + 36, { size: 28, alpha: pa, color: C.red });
  rows.forEach(([tag, col, txt], i) => {
    const a = clamp((t - t0 - i * 0.35) / 0.2, 0, 1) * out; if (a <= 0) return;
    const yy = y + 92 + i * 58;
    chip(g, tag, x + 28, yy, { fill: col, size: 22, h: 38, align: "left", alpha: a });
    M.text(g, txt, x + 200, yy + 1, { size: 28, align: "left", alpha: a });
  });
}
function muffleTag(g, t) {
  const t0 = T.v13 + 4.0; if (t < t0) return;
  const a = clamp((t - t0) / 0.2, 0, 1) * (1 - u01(t, T.recap - 0.2, T.recap));
  const x = 960, y = 140, w = 300, h = 66;
  M.panel(g, x - w / 2, y - h / 2, w, h, { r: 33, alpha: a, line: M.hexA(C.lime, 0.8), lw: 3 });
  // low-pass curve icon
  g.save(); g.globalAlpha = a; g.strokeStyle = C.lime; g.lineWidth = 4; g.lineCap = "round"; g.lineJoin = "round";
  const ix = x - w / 2 + 28, iy = y - 12; g.beginPath(); g.moveTo(ix, iy); g.lineTo(ix + 34, iy); g.quadraticCurveTo(ix + 48, iy, ix + 56, iy + 26); g.stroke(); g.restore();
  M.text(g, "MUFFLE", x + 34, y + 2, { size: 32, alpha: a });
}
function drawV13(g, t, ui = true) {
  const tau = t - T.v13, Z = 1.05, D = 6;
  const low = tau >= 3.95;
  const dmg = V13.hpHits.map((h) => flashEnv(t, h, 0.35));
  const sh = M.shakeOffset(t, V13.hpHits.map((h) => ({ t0: h, amp: 9, dur: 0.25 })));
  g.save(); g.translate(sh.x, sh.y);
  M.bg(g, "arena", t, { zoom: Z, drift: D });
  const gun = onBg(GUN1, t, Z, D), me = onBg([858, 790], t, Z, D);
  const s = 1.0, dx = tau < 1.1 ? 960 + 4 * Math.sin(tau * 3) : tau < 2.3 ? lerp(960 + 4 * Math.sin(3.3), 800, oc((tau - 1.1) / 1.2)) : 800;
  const dy = BODY(s) - (tau > 1.1 && tau < 2.3 ? 6 * Math.abs(Math.sin(t * 12)) : 0);
  enemy(g, dx, dy, s, { gun: tau > 2.5, flash: flashOf(t, V13.hits) });
  hurtDrips(g, t, V13.hits[0], dx, dy, s, 120);
  tracers(g, t, V13.hits, gun);
  V13.hits.forEach((h, i) => bodySparks(g, t, h, 958, 541, 130 + i));
  // enemy fire at you
  const tip = [dx + 58 * s, dy - 36 * s];
  V13.enemyShots.forEach((f, i) => { muzzle(g, t, f, tip[0], tip[1], C.enemy); M.shot(g, tip[0], tip[1], me[0], me[1], (t - f) / 0.1, C.enemy, { width: 10, len: 0.6 }); });
  V13.hpHits.forEach((h, i) => {
    const d = t - h; if (d < 0 || d > 0.8) return;
    M.inkSplat(g, me[0] + (i ? 30 : -20), me[1] - 20, 46, C.enemy, { seed: 140 + i, grow: K.land(d, K.Presets.Splat, 1).s, alpha: 1 - u01(d, 0.4, 0.8), drops: 5 });
  });
  V13.misses.forEach((f) => { muzzle(g, t, f, tip[0], tip[1], C.enemy); M.shot(g, tip[0], tip[1], -120, 640, (t - f) / 0.16, C.enemy, { width: 8, len: 0.5 }); });
  g.restore();
  M.crosshair(g, 960, 540, xhHit(t, V13.hits.map((h) => [h, "#fff"])));
  dmg.forEach((a) => edgeFlash(g, C.enemy, 0.42 * a, 0.25));
  if (low) { M.vignette(g, 0.3); edgeFlash(g, C.red, 0.6 * beatAmt(t), 0.18); }
  if (!ui) return;
  // hurt-drips callout (part A)
  const ca = tau > 0.95 ? clamp((tau - 0.95) / 0.2, 0, 1) * (1 - u01(tau, 2.8, 3.0)) : 0;
  if (ca > 0) {
    const hx = dx, hy = dy - 168 * s;
    g.save(); g.globalAlpha = ca; g.strokeStyle = "#fff"; g.lineWidth = 3; g.beginPath(); g.moveTo(hx, hy - 30); g.lineTo(hx, hy - 6); g.stroke(); g.restore();
    chip(g, "hurt drips", hx, hy - 54, { fill: "#ffffff", size: 28, h: 48, alpha: ca });
  }
  if (tau >= 3.0) {
    let hp = 200; V13.hpHits.forEach((h, i) => { hp -= (i ? 70 : 80) * oc(clamp((t - h) / 0.2, 0, 1)); });
    hpBar(g, t, hp, low);
  }
  lowRows(g, t);
  muffleTag(g, t);
}

// ---------- recap ----------
function drawRecap(g, t) {
  const dt = t - T.recap; if (dt < 0) return;
  const a = clamp(dt / 0.3, 0, 1);
  g.fillStyle = `rgba(8,10,24,${0.8 * a})`; g.fillRect(0, 0, W, H);
  const x = 470, y = 170, w = 980, h = 680;
  const L = K.land(dt, K.Presets.Panel, 1);
  g.save(); g.translate(960, 540); g.scale(L.s, L.s); g.translate(-960, -540);
  M.panel(g, x, y, w, h, { alpha: a, r: 28 });
  M.text(g, "Combat feel: items shown", 960, y + 62, { size: 46, alpha: a });
  RECAP.forEach((r, i) => {
    const ra = clamp((dt - 0.15 - i * 0.07) / 0.2, 0, 1); const yy = y + 150 + i * 78;
    chip(g, `${r.cat} ${r.id}`, x + 70, yy, { fill: C.cat[r.cat], size: 26, h: 48, align: "left", alpha: ra });
    M.text(g, r.title, x + 340, yy + 1, { size: 34, align: "left", alpha: ra });
  });
  M.text(g, "MOCK-UP · placeholder art and sound", 960, y + h - 40, { size: 22, font: M.BODY, weight: 700, color: "rgba(255,255,255,0.6)", alpha: a });
  g.restore();
}

// ---------- scene ----------
M.scene("combat", DUR, (t, g, o) => {
  if (t < T.s2) drawV3(g, t);
  else if (t < T.v4) drawS2(g, t);
  else if (t < T.v10) drawV4(g, t);
  else if (t < T.v10b) drawV10a(g, t);
  else if (t < T.v11) drawV10b(g, t);
  else if (t < T.v13) drawV11(g, t);
  else drawV13(g, t, t < T.recap);
  dips(g, t);
  for (const [t0, name, dur] of TAGS) M.soundTag(g, t, t0, name, { dur: dur || 1.1 });
  if (o.captions) for (const c of CAPS) label2(g, t, c);
  drawRecap(g, t);
  M.mockBadge(g, "VFX");
  M.titleCard(g, t, { cat: "VFX", title: "Combat feel", sub: "Hits, headshots, multi-splats and danger you can read at a glance" });
}, { cues: CUES });
