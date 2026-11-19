// "abilities" mock-up video: Abilities you can read and counter (telegraphs, ready cues, finished moves).
// Items: V1 Tidal Slam telegraph, V1 Ink Tempest danger zone, U5/S10 ready cues (G greys out + drains below 50 ink, no
// text), S9 grenade + rocket you can hear, C3/V9 melee, C4/V16 slide finished (no C cap on the HUD: owner's D14).
// Placeholder art over real in-game stills; placeholder sound (tools/sfx.py +
// tools/sfx_abilities.py). Every frame is a pure function of t.
import * as M from "../mk.js";
import * as F from "./fx.js";
const K = M.K, C = M.C, W = M.W, H = M.H;
const { DANGER, GREY } = F;

M.boot({ art: { a1: "../art/bg_arena1.jpg", a2: "../art/bg_arena2.jpg", t1: "../art/bg_tp1.jpg", t2: "../art/bg_tp2.jpg", hud: "../art/bg_hud.jpg" } });

// segment starts (s)
const T = { slam: 2.4, tempest: 9.2, ready: 15.0, grenade: 22.4, rocket: 28.2, melee: 34.0, slide: 41.0, end: 47.6 };
const DUR = 50;
const CUTS = [T.tempest, T.ready, T.grenade, T.rocket, T.melee, T.slide, T.end];

const CAPS = [
  { a: 2.7, b: 9.0, id: "V1", cat: "VFX", title: "Tidal Slam telegraph", line: "Armor glow + a 12.8-stud danger ring; shake only on landing" },
  { a: 9.4, b: 14.8, id: "V1", cat: "VFX", title: "Ink Tempest danger zone", line: "A dashed circle marks the rain area before rain falls" },
  { a: 15.2, b: 22.2, id: "U5/S10", cat: "UI", title: "Ready cues", line: "The slot greys out below 50 ink; no text, a soft refusal sound" },
  { a: 22.6, b: 28.0, id: "S9", cat: "SFX", title: "Grenade you can hear", line: "Throw swish, two rubbery bounces, faster fuse ticks, blast" },
  { a: 28.4, b: 33.8, id: "S9", cat: "SFX", title: "Rocket you can hear", line: "Launch, a hiss that pans with the rocket, then the boom" },
  { a: 34.2, b: 40.8, id: "C3/V9", cat: "VFX", title: "Melee", line: "Ink swing arc, smack splat on hit, reach 2.6 → 5 studs" },
  { a: 41.2, b: 47.4, id: "C4/V16", cat: "VFX", title: "Slide finished", line: "Skid trail others can see, a slide sound, a soft tick when refused", side: "right" },
];

// sound tag stack in the top-right corner (row i)
const tag = (g, t, t0, name, row = 0, until) => M.soundTag(g, t, t0, name, { y: 70 + row * 74, dur: until ? until - t0 : 1.1 });

// ======================================================================================================
// A. V1 Tidal Slam telegraph
// ======================================================================================================
const SL = { up: 3.0, top: 4.8, drop: 5.3, hit: 5.55 };
const SLAM_FROM = [1440, 655], SLAM_TO = [1300, 690];
function slam(g, t) {
  const cam = F.camera("a1", t, { z: 1.06, drift: 5, shake: [{ t0: SL.hit, amp: 20, dur: 0.55 }] });
  cam.draw(g);
  const ring = F.ground(cam, SLAM_TO[0], SLAM_TO[1], 12.8);
  // where on the ground the slammer is (moves a little toward the landing spot while rising)
  const mv = M.ease.inOutSine(M.u01(t, SL.up, SL.top));
  const gx = M.lerp(SLAM_FROM[0], SLAM_TO[0], mv), gy = M.lerp(SLAM_FROM[1], SLAM_TO[1], mv);
  const [px, py] = cam.p(gx, gy); const pps = F.ppsAt(cam, gy);
  let hStud = 0;
  if (t >= SL.up && t < SL.top) hStud = 9 * M.ease.outCubic(M.u01(t, SL.up, SL.top));
  else if (t >= SL.top && t < SL.drop) hStud = 9 + 0.35 * Math.sin((t - SL.top) * 9);
  else if (t >= SL.drop && t < SL.hit) hStud = 9 * (1 - M.ease.inCubic(M.u01(t, SL.drop, SL.hit)));
  const feetY = py - hStud * pps;
  const s = pps * 5.2 / 208 * 1.25;

  // danger ring: appears as they leave the ground, fills like a timer until the landing
  const reveal = M.u01(t, SL.up + 0.1, SL.up + 0.55);
  const fill = M.u01(t, SL.up + 0.1, SL.hit);
  const ringOut = 1 - M.u01(t, SL.hit + 0.05, SL.hit + 0.35);
  const flash = t > SL.hit - 0.5 && t < SL.hit ? 0.5 + 0.5 * Math.sin(t * 40) : 0;
  F.dangerZone(g, t, ring, { reveal, fill, alpha: ringOut, flash: flash * 0.6 });
  if (reveal > 0.5 && ringOut > 0) {
    const a = M.u01(t, SL.up + 0.3, SL.up + 0.6) * ringOut;
    M.text(g, "12.8 studs", ring.cx + ring.rx * 0.62, ring.cy + ring.ry * 0.86 + 26, { size: 28, stroke: 7, alpha: a });
  }
  // impact: ground splat + shockwave + splash
  const [hx, hy] = cam.p(SLAM_TO[0], SLAM_TO[1]);
  if (t >= SL.hit) {
    const grow = K.land(t - SL.hit, K.Presets.Splat, 1).s;
    M.inkSplat(g, hx, hy, ring.rx * 0.42, C.enemy, { seed: 12, grow, squash: ring.sq * 1.15, drops: 9 });
    F.shockwave(g, t, SL.hit, ring, C.enemy, { dur: 0.6, lw: 30 });
    F.shockwave(g, t, SL.hit + 0.12, ring, M.shade(C.enemy, 0.35), { dur: 0.55, lw: 16 });
    M.burst(g, t, SL.hit, hx, hy - 10, { n: 26, speed: 700, life: 0.75, size: 11, color: C.enemy, seed: 7, gravity: 1700, spread: Math.PI * 0.9 });
    M.glow(g, hx, hy - 20, 260, "#ffffff", 0.55 * (1 - M.u01(t, SL.hit, SL.hit + 0.25)));
  }
  // ink jet under them while rising
  const jetA = t < SL.up ? 0 : t < SL.top + 0.3 ? M.u01(t, SL.up, SL.up + 0.15) : 1 - M.u01(t, SL.top + 0.3, SL.drop);
  if (jetA > 0) {
    F.inkJet(g, t, px, feetY + 6, py, pps * 2.1, C.enemy, jetA);
    F.spray(g, t, SL.up, SL.drop, 34, (tb, j) => [px + (j - 0.5) * pps, M.lerp(py, feetY, j)], { seed: 4, life: 0.55, speed: 220, gravity: 1300, size: pps * 0.16, color: C.enemy, spread: Math.PI * 1.1, dir: -Math.PI / 2, alpha: jetA });
  }
  // the slammer: armor outline glows from take-off until a beat after landing
  const armor = M.u01(t, SL.up - 0.1, SL.up + 0.2) * (1 - M.u01(t, SL.hit + 0.6, SL.hit + 1.0));
  const squash = t >= SL.hit && t < SL.hit + 0.25 ? 0.12 * Math.sin(M.u01(t, SL.hit, SL.hit + 0.25) * Math.PI) : 0;
  F.kid(g, t, px, feetY, s * (1 + squash * 0.2), C.enemy, { armor });
  if (armor > 0.2 && t < SL.hit) M.text(g, "ARMOR", px, feetY - s * 236, { size: 26, stroke: 6, alpha: armor * 0.95, color: "#e8f6ff" });

  shakeStrip(g, t);
}
// TODAY vs PLANNED camera shake timeline (F10: the boom + shake fires mid-air today)
function shakeStrip(g, t) {
  const a = M.u01(t, 2.9, 3.2) * (1 - M.u01(t, 8.8, 9.05)); if (a <= 0) return;
  const x0 = 60, y0 = 92, w = 800, h = 204;
  g.save(); g.globalAlpha = a;
  M.panel(g, x0, y0, w, h, { r: 20 });
  M.text(g, "Camera shake + boom", x0 + 24, y0 + 36, { size: 30, align: "left" });
  const tx0 = x0 + 190, tx1 = x0 + 540, tA = 2.8, tB = 6.0;
  const X = (tt) => M.lerp(tx0, tx1, M.clamp((tt - tA) / (tB - tA), 0, 1));
  const rows = [{ y: y0 + 90, lab: "TODAY", col: GREY, at: SL.top, note: "mid-air boom (F10)", ncol: "#c7cbd8" },
    { y: y0 + 142, lab: "PLANNED", col: C.lime, at: SL.hit, note: "boom on landing", ncol: C.lime }];
  for (const r of rows) {
    F.chip(g, x0 + 24, r.y, r.lab, { color: r.col, size: 22 });
    g.strokeStyle = "rgba(255,255,255,0.3)"; g.lineWidth = 4; g.lineCap = "round"; g.beginPath(); g.moveTo(tx0, r.y); g.lineTo(tx1, r.y); g.stroke();
    const hit = t >= r.at ? Math.max(0, 1 - (t - r.at) / 0.5) : 0;
    boomIcon(g, X(r.at), r.y, 17 * (1 + 0.7 * hit), r.col);
    M.text(g, r.note, tx1 + 26, r.y + 1, { size: 24, align: "left", color: r.ncol });
  }
  M.text(g, "take-off", X(SL.up), y0 + 182, { size: 22, color: "rgba(255,255,255,0.7)" });
  M.text(g, "landing", X(SL.hit), y0 + 182, { size: 22, color: "rgba(255,255,255,0.7)" });
  if (t >= tA && t <= tB + 0.3) { const px = X(t); g.strokeStyle = "#fff"; g.lineWidth = 3; g.beginPath(); g.moveTo(px, y0 + 66); g.lineTo(px, y0 + 162); g.stroke(); M.dot(g, px, y0 + 66, 6, "#fff"); }
  g.restore();
}
function boomIcon(g, x, y, r, color) {
  g.save(); g.beginPath();
  for (let i = 0; i < 16; i++) { const a = (i / 16) * Math.PI * 2 - Math.PI / 2, k = i % 2 ? 0.5 : 1; g.lineTo(x + Math.cos(a) * r * k, y + Math.sin(a) * r * k); }
  g.closePath(); g.fillStyle = color; g.fill(); g.lineWidth = 2; g.strokeStyle = "rgba(10,12,30,0.8)"; g.stroke(); g.restore();
}

// ======================================================================================================
// B. V1 Ink Tempest danger zone
// ======================================================================================================
const TP = { form: 9.6, zone: 10.4, rain: 11.8, stop: 14.5 };
const TZ = [1450, 692];
function tempest(g, t) {
  const cam = F.camera("t2", t, { z: 1.3, fx: 1380, fy: 560, sx: 1150, sy: 520, drift: 4 });
  cam.draw(g);
  const zone = F.ground(cam, TZ[0], TZ[1], 8);
  const [zx, zy] = cam.p(TZ[0], TZ[1]);
  const cy = zy - 330 * cam.z; // cloud height above the zone
  const form = M.u01(t, TP.form, TP.form + 1.0);
  // ink that landed (drawn first, under the zone edge)
  rainSplats(g, t, zone);
  const reveal = M.u01(t, TP.zone, TP.zone + 0.45);
  const fill = M.u01(t, TP.zone + 0.1, TP.rain);
  const out = 1 - M.u01(t, TP.stop, TP.stop + 0.4);
  F.dangerZone(g, t, zone, { reveal, fill: t < TP.rain ? fill : 0, alpha: out * (t < TP.rain ? 1 : 0.75), dashed: true });
  if (reveal > 0) {
    const a = M.u01(t, TP.zone + 0.2, TP.zone + 0.5) * (1 - M.u01(t, TP.rain + 0.6, TP.rain + 1.0));
    M.text(g, "rain area", zone.cx + zone.rx + 22, zone.cy - 8, { size: 32, align: "left", stroke: 7, alpha: a });
    M.text(g, "rain in " + Math.max(0, TP.rain - t).toFixed(1) + " s", zone.cx + zone.rx + 22, zone.cy + 30, { size: 26, align: "left", stroke: 6, alpha: a * (t < TP.rain ? 1 : 0), color: "#ffd9cc" });
  }
  rain(g, t, zone, zx, cy + 30 * cam.z);
  if (form > 0) {
    F.cloud(g, t, zx, cy, 0.85 * cam.z, C.enemy, form);
  }
  // dim the cloud as it ends
}
function rainDrops() { // fixed list: birth time, target in zone (unit coords)
  const R = M.rand(77), list = [];
  for (let i = 0; i < 240; i++) { const tb = TP.rain - 0.35 + i * ((TP.stop - TP.rain) / 240); const r = Math.sqrt(R()) * 0.95, a = R() * Math.PI * 2; list.push({ tb, ux: Math.cos(a) * r, uy: Math.sin(a) * r, j: R() }); }
  return list;
}
const DROPS = rainDrops();
function rain(g, t, zone, cx, cloudY) {
  g.save(); g.lineCap = "round";
  for (const d of DROPS) {
    const fall = 0.35, dt = t - d.tb; if (dt < 0 || dt > fall) continue;
    const gx = zone.cx + d.ux * zone.rx, gy = zone.cy + d.uy * zone.ry;
    const sx = M.lerp(cx, gx, 0.7) + (d.j - 0.5) * 40, sy = cloudY + d.j * 20;
    const u = dt / fall, x = M.lerp(sx, gx, u), y = M.lerp(sy, gy, u * u);
    const lx = M.lerp(sx, gx, Math.max(0, u - 0.08)), ly = M.lerp(sy, gy, Math.max(0, u - 0.08) ** 2);
    g.strokeStyle = M.shade(C.enemy, -0.1); g.lineWidth = 9; g.beginPath(); g.moveTo(lx, ly); g.lineTo(x, y); g.stroke();
    g.strokeStyle = "rgba(255,255,255,0.55)"; g.lineWidth = 3; g.beginPath(); g.moveTo(lx - 2, ly); g.lineTo(x - 2, y); g.stroke();
  }
  g.restore();
}
function rainSplats(g, t, zone) {
  for (const d of DROPS) {
    const land = d.tb + 0.35; if (t < land) continue;
    const gx = zone.cx + d.ux * zone.rx, gy = zone.cy + d.uy * zone.ry;
    const grow = K.land(t - land, K.Presets.Dot, 1).s; const r = (12 + d.j * 14) * (zone.rx / 220);
    M.inkSplat(g, gx, gy, r, C.enemy, { seed: Math.floor(d.j * 1000), grow, squash: zone.sq * 1.4, drops: 2 });
  }
}

// ======================================================================================================
// C. U5/S10 ready cues on the live HUD (X / G / Z slots, bottom centre of bg_hud)
// ======================================================================================================
const SLOT = { X: [779, 912, 108, 106], G: [906, 912, 108, 106], Z: [1033, 912, 108, 106] };
const RC = { zoom0: 15.0, zoom1: 15.8, fill0: 15.8, ready: 18.2, cd0: 15.8, tick: 18.9, step3: 19.4, inkA: 19.5, inkB: 19.94, press: 20.8 };
// U5: ink falls 66 -> 22 (a burst of shots); the moment it drops under the grenade's 50 the G slot greys out and drains
const INK0 = 0.66, INK1 = 0.22, COST = 0.5;
RC.grey = RC.inkA + (RC.inkB - RC.inkA) * (INK0 - COST) / (INK0 - INK1);
const inkAt = (t) => M.lerp(INK0, INK1, M.u01(t, RC.inkA, RC.inkB));
function ready(g, t) {
  const u = M.ease.inOutSine(M.u01(t, RC.zoom0, RC.zoom1));
  const cam = F.camera("hud", t, { z: M.lerp(1, 2.0, u), fx: 960, fy: 965, sx: M.lerp(960, 1290, u), sy: M.lerp(965, 860, u), drift: 0 });
  cam.draw(g);
  const rect = (k) => { const [x, y, w, h] = SLOT[k]; const [sx, sy] = cam.p(x, y); return { x: sx, y: sy, w: w * cam.z, h: h * cam.z, r: 8 * cam.z }; };
  // keep the rest of the HUD quiet so the slots read (spotlight on the slot row)
  { const a = rect("X"), z = rect("Z"); g.save(); g.beginPath(); g.rect(0, 0, W, H);
    F.rrPath(g, a.x - 14 * cam.z, a.y - 36 * cam.z, z.x + z.w - a.x + 28 * cam.z, a.h + 64 * cam.z, 14 * cam.z);
    g.filter = "blur(14px)"; g.fillStyle = `rgba(6,8,20,${0.55 * u})`; g.fill("evenodd"); g.filter = "none";
    const lg = g.createRadialGradient(80, 960, 40, 80, 960, 620); lg.addColorStop(0, `rgba(6,8,20,${0.88 * u})`); lg.addColorStop(1, "rgba(6,8,20,0)");
    g.fillStyle = lg; g.fillRect(0, 300, 760, 780); g.restore(); }

  // --- X: liquid fill, then a soft sparkle + chime
  const X = rect("X");
  const lvl = M.u01(t, RC.fill0, RC.ready);
  if (t < RC.ready) {
    g.save(); M.rrect(g, X.x, X.y, X.w, X.h, X.r); g.clip();
    const top = X.y + X.h * (1 - lvl);
    g.fillStyle = "rgba(8,10,24,0.66)"; g.fillRect(X.x, X.y, X.w, top - X.y + 2);
    g.beginPath(); g.moveTo(X.x, X.y + X.h);
    for (let i = 0; i <= 24; i++) { const xx = X.x + (i / 24) * X.w; g.lineTo(xx, top + Math.sin(t * 7 + i * 0.7) * 5 * (cam.z / 2)); }
    g.lineTo(X.x + X.w, X.y + X.h); g.closePath(); g.fillStyle = M.hexA(C.lime, 0.42); g.fill();
    g.strokeStyle = M.hexA(C.lime, 0.95); g.lineWidth = 4; g.beginPath();
    for (let i = 0; i <= 24; i++) { const xx = X.x + (i / 24) * X.w; const yy = top + Math.sin(t * 7 + i * 0.7) * 5 * (cam.z / 2); i ? g.lineTo(xx, yy) : g.moveTo(xx, yy); } g.stroke();
    g.restore();
    if (t > RC.fill0) M.text(g, Math.floor(lvl * 100) + "%", X.x + X.w / 2, X.y + X.h + 34, { size: 30, stroke: 6, color: C.lime });
  } else {
    const k = M.u01(t, RC.ready, RC.ready + 0.9);
    M.glow(g, X.x + X.w / 2, X.y + X.h / 2, X.w * 0.9, C.lime, 0.5 * (1 - k));
    g.save(); g.globalAlpha = 1 - M.u01(t, RC.ready + 1.2, RC.ready + 2.2);
    M.rrect(g, X.x - 4, X.y - 4, X.w + 8, X.h + 8, X.r + 4); g.lineWidth = 6; g.strokeStyle = C.lime; g.stroke(); g.restore();
    const R = M.rand(5);
    for (let i = 0; i < 6; i++) {
      const a = R() * Math.PI * 2, d = X.w * (0.35 + R() * 0.3), d0 = R() * 0.25;
      const kk = M.u01(t, RC.ready + d0, RC.ready + d0 + 0.6); if (kk <= 0 || kk >= 1) continue;
      F.sparkle(g, X.x + X.w / 2 + Math.cos(a) * d, X.y + X.h * 0.45 + Math.sin(a) * d * 0.8, (16 + R() * 16) * Math.sin(kk * Math.PI) * (cam.z / 2), 0.95);
    }
    M.text(g, "READY", X.x + X.w / 2, X.y + X.h + 34, { size: 30, stroke: 6, color: C.lime, alpha: 1 - M.u01(t, RC.ready + 2.0, RC.ready + 2.6) });
  }

  // --- G: cooldown sweep with seconds, ends with a small tick; then ink drops under 50 -> the slot greys out and its
  //     liquid drains (no text); pressed while short -> it shakes + ability_denied (no red, no NEEDS INK)
  const shakeU = M.u01(t, RC.press, RC.press + 0.45);
  const shx = shakeU > 0 && shakeU < 1 ? Math.sin(shakeU * Math.PI * 9) * 6 * (1 - shakeU) : 0;
  if (shx) drawSlotCrop(g, cam, "G", shx);
  const G = rect("G"); G.x += shx * cam.z;
  if (t < RC.tick) {
    const rem = 1 - M.u01(t, RC.cd0, RC.tick);
    g.save(); M.rrect(g, G.x, G.y, G.w, G.h, G.r); g.clip();
    g.beginPath(); g.moveTo(G.x + G.w / 2, G.y + G.h / 2); g.arc(G.x + G.w / 2, G.y + G.h / 2, G.w, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * rem); g.closePath();
    g.fillStyle = "rgba(8,10,24,0.7)"; g.fill(); g.restore();
    if (t > RC.cd0) M.text(g, String(Math.ceil((RC.tick - t) - 1e-6)), G.x + G.w / 2, G.y + G.h / 2, { size: 30 * cam.z, stroke: 8, color: "#fff" });
  } else {
    const k = M.u01(t, RC.tick, RC.tick + 0.45);
    if (k < 1) { g.save(); g.globalAlpha = 1 - k; M.rrect(g, G.x - 6 * k * 4, G.y - 6 * k * 4, G.w + 48 * k, G.h + 48 * k, G.r + 6); g.lineWidth = 5; g.strokeStyle = "#fff"; g.stroke(); g.restore(); }
  }
  if (t >= RC.grey) greyDrain(g, t, cam, G);
  // step list (left)
  stepPanel(g, t, u);
  tag(g, t, RC.ready, "ability_ready", 0, 21.9);
  tag(g, t, RC.tick, "cooldown tick", 1, 21.9);
  tag(g, t, RC.press, "ability_denied", 2, 21.9);
}
function drawSlotCrop(g, cam, k, dx) {
  // copy the slot as it is already drawn on screen (spotlight dim included) and redraw it shifted, so no lighter
  // rectangle shows around the shaking slot
  const m = 14; const [x, y, w, h] = SLOT[k];
  const [px, py] = cam.p(x - m, y - SLOT_TOP); const sw = (w + 2 * m) * cam.z, sh = (h + SLOT_TOP + 8) * cam.z;
  g.save(); g.setTransform(1, 0, 0, 1, 0, 0);
  g.drawImage(g.canvas, px, py, sw, sh, px + dx * cam.z, py, sw, sh); g.restore();
}
const SLOT_TOP = 34; // source px of icon that pokes out above a slot (kept inside the spotlight cut-out)
// U5: the G slot greys out like the HUD's own SOON slot (icon faded toward the slot body / HUD navy) and its liquid drains
function greyDrain(g, t, cam, G) {
  const k = M.ease.outCubic(M.u01(t, RC.grey, RC.grey + 0.35));
  const top = SLOT_TOP * cam.z;
  g.save();
  g.fillStyle = `rgba(35,43,83,${0.64 * k})`; g.fillRect(G.x, G.y - top, G.w, top);
  M.rrect(g, G.x, G.y, G.w, G.h, G.r); g.clip();
  const lg = g.createLinearGradient(0, G.y, 0, G.y + G.h); lg.addColorStop(0, `rgba(41,44,53,${0.64 * k})`); lg.addColorStop(1, `rgba(20,21,26,${0.64 * k})`);
  g.fillStyle = lg; g.fillRect(G.x, G.y, G.w, G.h);
  const d = M.u01(t, RC.grey, RC.grey + 0.7);
  if (d < 1) {
    const level = 1 - M.ease.inOutSine(d), top2 = G.y + G.h * (1 - level);
    const wave = (i) => top2 + Math.sin(t * 9 + i * 0.7) * 5 * (cam.z / 2) * (0.3 + level);
    g.globalAlpha = M.u01(t, RC.grey, RC.grey + 0.06) * (1 - M.u01(d, 0.8, 1));
    const col = F.mixHex(C.lime, "#9aa0b4", M.clamp(d * 1.4, 0, 1));
    g.beginPath(); g.moveTo(G.x, G.y + G.h);
    for (let i = 0; i <= 24; i++) g.lineTo(G.x + (i / 24) * G.w, wave(i));
    g.lineTo(G.x + G.w, G.y + G.h); g.closePath(); g.save(); g.globalAlpha *= 0.42; g.fillStyle = col; g.fill(); g.restore();
    g.strokeStyle = col; g.lineWidth = 4; g.beginPath();
    for (let i = 0; i <= 24; i++) { const xx = G.x + (i / 24) * G.w; i ? g.lineTo(xx, wave(i)) : g.moveTo(xx, wave(i)); } g.stroke();
  }
  g.restore();
}
function stepPanel(g, t, u) {
  const a = M.u01(t, RC.zoom1 - 0.2, RC.zoom1 + 0.2) * (1 - M.u01(t, 22.1, 22.4)); if (a <= 0) return;
  const x0 = 70, y0 = 150, w = 760, h = 420;
  g.save(); g.globalAlpha = a; M.panel(g, x0, y0, w, h, { r: 22 });
  M.text(g, "Ability slots", x0 + 28, y0 + 42, { size: 32, align: "left" });
  const steps = [
    { a: RC.fill0, b: RC.ready + 0.6, k: "X", txt: "fills up, then a soft sparkle + chime" },
    { a: RC.cd0, b: RC.tick + 0.5, k: "G", txt: "cooldown ends with a small tick" },
    { a: RC.step3, b: 22.4, k: "G", txt: "under 50 ink: greys out, shakes on press" },
  ];
  steps.forEach((s, i) => {
    const y = y0 + 106 + i * 76; const on = t >= s.a && t < s.b; const done = t >= s.b;
    const col = on ? C.lime : done ? "rgba(255,255,255,0.55)" : "rgba(255,255,255,0.35)";
    M.dot(g, x0 + 50, y, 22, on ? C.lime : "rgba(255,255,255,0.14)");
    M.text(g, String(i + 1), x0 + 50, y + 1, { size: 26, color: on ? C.ink : "#fff" });
    M.keycap(g, s.k, x0 + 112, y - 2, { size: 46, alpha: on ? 1 : 0.55 });
    M.text(g, s.txt, x0 + 152, y, { size: 27, align: "left", color: on ? "#fff" : col, maxW: w - 175 });
  });
  // ink tank for step 3
  const ia = M.u01(t, RC.step3, RC.step3 + 0.3);
  if (ia > 0) {
    const y = y0 + 352, bx = x0 + 152, bw = 500, bh = 34;
    g.globalAlpha = a * ia;
    M.text(g, "INK", x0 + 70, y + 1, { size: 28, color: "#fff" });
    M.rrect(g, bx, y - bh / 2, bw, bh, bh / 2); g.fillStyle = "rgba(255,255,255,0.12)"; g.fill();
    const blink = t > RC.press && t < RC.press + 1.2 ? 0.5 + 0.5 * Math.sin((t - RC.press) * 22) : 0;
    M.rrect(g, bx, y - bh / 2, bw * inkAt(t), bh, bh / 2); g.fillStyle = blink ? F.mixHex(C.ally, "#ff3b3b", blink) : C.ally; g.fill();
    const cx = bx + bw * COST; g.strokeStyle = "#fff"; g.lineWidth = 4; g.beginPath(); g.moveTo(cx, y - bh / 2 - 8); g.lineTo(cx, y + bh / 2 + 8); g.stroke();
    M.text(g, "grenade needs 50", cx + 12, y - 36, { size: 22, align: "left", color: "rgba(255,255,255,0.85)" });
    M.keycap(g, "G", x0 + w - 60, y - 2, { size: 50, pressed: t >= RC.press && t < RC.press + 0.25 ? 1 : 0 });
  }
  g.restore();
}

// ======================================================================================================
// D. S9 grenade you can hear
// ======================================================================================================
const GR = { throw: 22.9, b1: 23.6, b2: 24.0, rest: 24.3, stop: 24.5, fuse: 24.6, boom: 25.55 };
const FUSE_TICKS = [0, 0.22, 0.40, 0.54, 0.65, 0.74, 0.81, 0.87];
const GP = { hand: [960, 688], b1: [1170, 640], b2: [1236, 624], rest: [1270, 616], stop: [1282, 614] };
function grenadePos(t) {
  const arc = (A, B, u, hgt) => [M.lerp(A[0], B[0], u), M.lerp(A[1], B[1], u) - Math.sin(Math.PI * u) * hgt];
  if (t < GR.b1) return arc(GP.hand, GP.b1, M.u01(t, GR.throw, GR.b1), 165);
  if (t < GR.b2) return arc(GP.b1, GP.b2, M.u01(t, GR.b1, GR.b2), 42);
  if (t < GR.rest) return arc(GP.b2, GP.rest, M.u01(t, GR.b2, GR.rest), 16);
  const u = M.ease.outCubic(M.u01(t, GR.rest, GR.stop)); return [M.lerp(GP.rest[0], GP.stop[0], u), M.lerp(GP.rest[1], GP.stop[1], u)];
}
function grenadeScene(g, t) {
  const cam = F.camera("t1", t, { z: 1.12, fx: 1150, fy: 640, sx: 1060, sy: 600, drift: 4, shake: [{ t0: GR.boom, amp: 12, dur: 0.45 }] });
  cam.draw(g);
  const [gx, gy] = grenadePos(t);
  const pos = cam.p(gx, gy);
  // the boom: splat on the ground + ring + drops
  const blastE = F.ground(cam, GP.stop[0], GP.stop[1], 6);
  if (t >= GR.boom) {
    const grow = K.land(t - GR.boom, K.Presets.Splat, 1).s;
    M.inkSplat(g, blastE.cx, blastE.cy, blastE.rx, C.ally, { seed: 23, grow, squash: blastE.sq * 1.3, drops: 10 });
    F.shockwave(g, t, GR.boom, F.ground(cam, GP.stop[0], GP.stop[1], 10), C.ally, { dur: 0.5, lw: 22 });
    M.burst(g, t, GR.boom, blastE.cx, blastE.cy - 8, { n: 30, speed: 800, life: 0.75, size: 13, color: C.ally, seed: 9, gravity: 1600, spread: Math.PI * 0.95 });
    M.glow(g, blastE.cx, blastE.cy - 20, 220, "#fff4d0", 0.8 * (1 - M.u01(t, GR.boom, GR.boom + 0.22)));
  }
  if (t > GR.throw && t < GR.b1 + 0.3) { // dotted throw path
    for (let k = 1; k <= 12; k++) { const tk = t - k * 0.045; if (tk < GR.throw || tk > GR.b1) continue; const q = grenadePos(tk), qp = cam.p(q[0], q[1]); M.dot(g, qp[0], qp[1] - 14, 5, "#fff", 0.7 * (1 - k / 12) * (1 - M.u01(t, GR.b1, GR.b1 + 0.3))); }
  }
  if (t >= GR.throw && t < GR.boom) {
    // tiny squash on each bounce
    const pps = F.ppsAt(cam, Math.min(gy + 40, 700));
    const s = pps * 2.3;
    const spin = t < GR.stop ? (t - GR.throw) * 11 : (GR.stop - GR.throw) * 11;
    let light = 0;
    for (const k of FUSE_TICKS) { const dt = t - (GR.fuse + k); if (dt >= 0 && dt < 0.07) light = 1; }
    // shadow on the ground
    const sh = cam.p(gx, Math.max(gy, gy)); M.dot(g, sh[0], sh[1] + s * 0.45, s * 0.45, "rgba(0,0,0,0.25)");
    F.grenade(g, pos[0], pos[1] - s * 0.4, s, spin % (Math.PI * 2), C.ally, light);
    // a thin ring each fuse tick so the speed-up is visible too
    for (const k of FUSE_TICKS) { const dt = t - (GR.fuse + k); if (dt >= 0 && dt < 0.3) M.ring(g, pos[0], pos[1] - s * 0.4, s * (0.8 + dt * 4), { lw: 3, color: "#fff", alpha: 1 - dt / 0.3 }); }
  }
  tag(g, t, GR.throw, "grenade_throw", 0, 27.8);
  tag(g, t, GR.b1, "grenade_bounce", 1, 27.8);
  tag(g, t, GR.b2, "grenade_bounce", 2, 27.8);
  tag(g, t, GR.fuse, "grenade_fuse", 3, 27.8);
  tag(g, t, GR.boom, "rpg_boom", 4, 27.8);
}

// ======================================================================================================
// E. S9 rocket you can hear (hiss pans left -> right)
// ======================================================================================================
const RK = { launch: 28.7, fly0: 28.85, hit: 31.2 };
const RFROM = [-70, 470], RTO = [1680, 590];
function rocketPos(t) { const u = M.u01(t, RK.fly0, RK.hit); return [M.lerp(RFROM[0], RTO[0], u), M.lerp(RFROM[1], RTO[1], u) - Math.sin(Math.PI * u) * 50, u]; }
const RCAM = { z: 1.08, drift: 4, shake: [{ t0: RK.hit, amp: 10, dur: 0.4 }] };
function rocketScene(g, t) {
  const cam = F.camera("a2", t, RCAM);
  cam.draw(g);
  const s = 42 * cam.z;
  // smoke puffs behind
  if (t > RK.fly0) {
    for (let k = 1; k <= 40; k++) {
      const tk = t - k * 0.04; if (tk < RK.fly0 || tk > RK.hit) continue;
      const [x, y] = rocketPos(tk); const p = cam.p(x, y); const age = k * 0.04;
      M.dot(g, p[0] - 36 * cam.z, p[1] + Math.sin(k * 1.7) * 4, s * (0.16 + age * 0.55), "#e8eef8", 0.5 * (1 - age / 1.6));
    }
  }
  // launch flash at the left edge
  const lf = 1 - M.u01(t, RK.launch, RK.launch + 0.35);
  if (t >= RK.launch && lf > 0) { const p = cam.p(RFROM[0] + 60, RFROM[1]); M.glow(g, p[0], p[1], 220, "#ffe2a0", 0.9 * lf); }
  if (t >= RK.fly0 && t < RK.hit) {
    const [x, y] = rocketPos(t), [x2, y2] = rocketPos(t + 0.02); const p = cam.p(x, y), p2 = cam.p(x2, y2);
    F.rocket(g, t, p[0], p[1], Math.atan2(p2[1] - p[1], p2[0] - p[0]), s, C.enemy);
  }
  const hp = cam.p(RTO[0], RTO[1]);
  if (t >= RK.hit) {
    const grow = K.land(t - RK.hit, K.Presets.Splat, 1).s;
    M.inkSplat(g, hp[0], hp[1], 120, C.enemy, { seed: 31, grow, drops: 10 });
    M.burst(g, t, RK.hit, hp[0], hp[1], { n: 24, speed: 700, life: 0.75, size: 11, color: C.enemy, seed: 13, gravity: 1500, dir: Math.PI, spread: Math.PI * 1.2 });
    M.glow(g, hp[0], hp[1], 260, "#fff4d0", 0.85 * (1 - M.u01(t, RK.hit, RK.hit + 0.25)));
  }
  panMeter(g, t);
  tag(g, t, RK.launch, "rpg_launch", 0, 33.6);
  tag(g, t, RK.fly0, "rocket hiss (moving)", 1, 33.6);
  tag(g, t, RK.hit, "rpg_boom", 2, 33.6);
}
function rocketPan(t) { const [x, y] = rocketPos(t); const sx = F.camera("a2", t, RCAM).p(x, y)[0]; return M.clamp(sx / W * 2 - 1, -0.95, 0.95); }
function panMeter(g, t) {
  const a = M.u01(t, 28.5, 28.8) * (1 - M.u01(t, 33.5, 33.8)); if (a <= 0) return;
  const x0 = 640, y0 = 96, w = 640, h = 112;
  g.save(); g.globalAlpha = a; M.panel(g, x0, y0, w, h, { r: 20 });
  M.text(g, "Where you hear it", x0 + w / 2, y0 + 32, { size: 26 });
  const tx0 = x0 + 80, tx1 = x0 + w - 80, ty = y0 + 76;
  M.text(g, "L", x0 + 44, ty + 1, { size: 30 }); M.text(g, "R", x0 + w - 44, ty + 1, { size: 30 });
  g.strokeStyle = "rgba(255,255,255,0.3)"; g.lineWidth = 6; g.lineCap = "round"; g.beginPath(); g.moveTo(tx0, ty); g.lineTo(tx1, ty); g.stroke();
  for (let i = 0; i <= 8; i++) { const x = M.lerp(tx0, tx1, i / 8); g.fillStyle = "rgba(255,255,255,0.35)"; g.fillRect(x - 1.5, ty - 10, 3, 20); }
  let pan = null;
  if (t >= RK.launch && t < RK.fly0) pan = -0.95; else if (t >= RK.fly0 && t < RK.hit) pan = rocketPan(t); else if (t >= RK.hit && t < RK.hit + 1.2) pan = rocketPan(RK.hit - 0.01);
  if (pan !== null) { const x = M.lerp(tx0, tx1, (pan + 1) / 2); M.glow(g, x, ty, 40, C.cat.SFX, 0.6); M.dot(g, x, ty, 14, C.cat.SFX); M.dot(g, x, ty, 6, "#fff"); }
  g.restore();
}

// ======================================================================================================
// F. C3/V9 melee: swing arc, smack splat, reach ring 2.6 (TODAY) -> 5 studs (PLANNED)
// ======================================================================================================
const ME = { today: 34.4, swing0: 35.1, grow: 36.0, grown: 36.6, swing1: 37.0, swing2: 38.6, hit: 0.2, sw: 0.24 };
const ME_FEET = [830, 945];
function melee(g, t) {
  const cam = F.camera("a1", t, { flip: true, z: 1.1, fx: ME_FEET[0], fy: ME_FEET[1], sx: 1199, sy: 932, drift: 3, shake: [{ t0: ME.swing1 + ME.hit, amp: 5, dur: 0.2 }, { t0: ME.swing2 + ME.hit, amp: 5, dur: 0.2 }] });
  cam.draw(g);
  const base = F.ground(cam, ME_FEET[0], ME_FEET[1], 1);
  const studs = M.lerp(2.6, 5, M.ease.outBack(M.u01(t, ME.grow, ME.grown), 1.3));
  const planned = t >= ME.grow;
  const ringE = { ...base, rx: base.rx * studs, ry: base.ry * studs };
  // reach ring on the ground
  const ra = M.u01(t, ME.today, ME.today + 0.3) * (1 - M.u01(t, 40.7, 41.0));
  if (ra > 0) {
    g.save(); g.globalAlpha = ra; const col = planned ? C.lime : "#c9cdd9";
    F.ellipsePath(g, ringE); g.fillStyle = M.hexA(planned ? C.lime : "#ffffff", planned ? 0.14 : 0.1); g.fill();
    g.setLineDash([22, 14]); g.lineDashOffset = -t * 30; g.lineWidth = 9; g.strokeStyle = "rgba(10,12,30,0.55)"; g.stroke();
    g.lineWidth = 5; g.strokeStyle = col; g.stroke(); g.restore();
    M.text(g, (planned ? studs.toFixed(1).replace(".0", "") : "2.6") + " studs", ringE.cx + ringE.rx + 14, ringE.cy - 4, { size: 30, align: "left", stroke: 7, color: planned ? C.lime : "#e2e5ee", alpha: ra });
  }
  // the enemy dummy (front-right, about 4.4 studs away)
  const ex = base.cx + 3.8 * base.pps, ey = base.cy - 2.7 * base.pps * base.sq;
  const epps = base.pps * 0.89;
  let knock = 0, flash = 0;
  for (const s0 of [ME.swing1, ME.swing2]) { const dt = t - (s0 + ME.hit); if (dt >= 0 && dt < 0.35) { knock = Math.sin(Math.min(1, dt / 0.35) * Math.PI) * 14; flash = Math.max(flash, 1 - dt / 0.18); } }
  F.kid(g, t, ex + knock, ey - knock * 0.3, epps * 5.2 / 208, C.enemy, { flash: Math.max(0, flash) * 0.8 });
  // smack splats that stay on the dummy a moment
  const chest = [ex + 4, ey - epps * 3.0];
  for (const [i, s0] of [ME.swing1, ME.swing2].entries()) {
    const hit = s0 + ME.hit; if (t < hit) continue;
    const grow = K.land(t - hit, K.Presets.Splat, 1).s, a = 1 - M.u01(t, hit + 1.4, hit + 1.9);
    M.inkSplat(g, chest[0] + (i ? -18 : 14), chest[1] + (i ? 22 : -10), 34 + i * 4, C.ally, { seed: 50 + i, grow, alpha: a, drops: 6 });
    M.burst(g, t, hit, chest[0], chest[1], { n: 14, speed: 520, life: 0.5, size: 8, color: C.ally, seed: 60 + i, gravity: 1400, dir: i ? -Math.PI * 0.75 : -Math.PI * 0.25, spread: Math.PI * 0.8 });
  }
  // swing arcs (chest height, around the player)
  const chestP = [base.cx, base.cy - base.pps * 2.5];
  const arc = (s0, studsR, col, dir, alpha) => {
    const p = M.u01(t, s0, s0 + ME.sw), fade = 1 - M.u01(t, s0 + ME.sw + 0.05, s0 + ME.sw + 0.3); if (p <= 0 || fade <= 0) return;
    const rx = base.pps * studsR, ry = rx * base.sq * 1.15;
    const [a0, a1] = dir > 0 ? [-Math.PI * 1.02, -Math.PI * 0.02] : [-Math.PI * 0.02, -Math.PI * 1.02];
    F.swingArc(g, chestP[0], chestP[1], rx, ry, a0, a1, p, col, { alpha: alpha * fade, tail: 2.1, inner: 0.5 });
  };
  arc(ME.swing0, 2.6, "#e8ebf2", 1, 0.8);
  arc(ME.swing1, 5, C.ally, 1, 1);
  arc(ME.swing2, 5, C.ally, 1, 1);
  if (t > ME.swing0 + ME.hit && t < ME.swing0 + 1.0) M.text(g, "out of reach", ex, ey - epps * 6.4, { size: 30, stroke: 7, color: "#e2e5ee", alpha: 1 - M.u01(t, ME.swing0 + 0.7, ME.swing0 + 1.0) });
  // TODAY / PLANNED tag
  const ta = M.u01(t, ME.today, ME.today + 0.25) * (1 - M.u01(t, 40.6, 40.9));
  if (ta > 0) {
    g.save(); g.globalAlpha = ta;
    M.panel(g, 60, 96, 600, 76, { r: 18 });
    if (!planned) { F.chip(g, 84, 134, "TODAY", { color: GREY, size: 26 }); M.text(g, "reach 2.6 studs", 250, 134, { size: 30, align: "left" }); }
    else { F.chip(g, 84, 134, "PLANNED", { color: C.lime, size: 26 }); M.text(g, "reach 5 studs + ink arc", 290, 134, { size: 30, align: "left" }); }
    g.restore();
  }
  tag(g, t, ME.swing0, "melee_swing", 0, 36.0);
  tag(g, t, ME.swing1, "melee_swing", 0, 38.4);
  tag(g, t, ME.swing1 + ME.hit, "melee_hit", 1, 38.4);
  tag(g, t, ME.swing2, "melee_swing", 0, 40.6);
  tag(g, t, ME.swing2 + ME.hit, "melee_hit", 1, 40.6);
}

// ======================================================================================================
// G. C4/V16 slide finished: skid trail others can see, slide sound, a soft deny tick when a slide is refused.
//    No C keycap / cooldown on the HUD (owner's GameplayHUDNew D14): the press is shown in the annotation panel only.
// ======================================================================================================
const SD = { run: 41.4, slide: 41.8, end: 42.6, up: 42.9, you: 44.4, deny: [45.8, 46.45] };
const SP = { a: [1120, 640], b: [1215, 652], c: [1530, 700] }; // source coords on the arena still (clean blue floor, right)
const SCAM = (t) => { const punch = t >= SD.you ? Math.sin(M.u01(t, SD.you, SD.you + 0.5) * Math.PI) * 0.045 : 0; return F.camera("t1", t, { z: 1.08 + punch, fx: 900, fy: 900, sx: 900, sy: 900, drift: 3 }); };
function sliderPos(t) {
  if (t < SD.slide) { const u = M.u01(t, SD.run, SD.slide); return { p: [M.lerp(SP.a[0], SP.b[0], u), M.lerp(SP.a[1], SP.b[1], u)], lean: 0.04 * Math.sin(t * 22), crouch: 0 }; }
  const u = M.ease.outCubic(M.u01(t, SD.slide, SD.end));
  const crouch = t < SD.end ? 1 : 1 - M.u01(t, SD.end, SD.up);
  return { p: [M.lerp(SP.b[0], SP.c[0], u), M.lerp(SP.b[1], SP.c[1], u)], lean: -0.34 * crouch, crouch };
}
function slide(g, t) {
  const cam = SCAM(t);
  cam.draw(g);
  // skid trail: ink dabs laid while sliding; each fades about 1.5 s after it was laid (short, readable, not permanent)
  const N = 34, R = M.rand(808);
  for (let i = 0; i <= N; i++) {
    const tb = M.lerp(SD.slide + 0.04, SD.end, i / N); const j1 = R(), j2 = R(), j3 = R(); if (t < tb) continue;
    const a = 1 - M.u01(t - tb, 0.9, 1.6); if (a <= 0) continue;
    const q = sliderPos(tb).p; const P = cam.p(q[0], q[1]); const pps = F.ppsAt(cam, q[1]); const sq = (q[1] - 375) / 1100;
    const rx = pps * (0.55 + 0.35 * j1) * (1 - 0.35 * i / N), ry = rx * sq * 2.2;
    g.save(); g.globalAlpha = a * 0.95; g.beginPath(); g.ellipse(P[0] + (j2 - 0.5) * pps * 0.3, P[1] + (j3 - 0.5) * pps * 0.12, rx, ry, 0, 0, Math.PI * 2); g.fillStyle = C.ally; g.fill(); g.restore();
  }
  // the slider (a teammate here; anyone sees it)
  const sp = sliderPos(t); const P = cam.p(sp.p[0], sp.p[1]); const pps = F.ppsAt(cam, sp.p[1]);
  if (t >= SD.run - 0.4) {
    const s = pps * 5.2 / 208 * 1.15 * (1 - 0.2 * sp.crouch);
    F.kid(g, t, P[0], P[1], s, C.ally, { lean: sp.lean, alpha: M.u01(t, SD.run - 0.4, SD.run - 0.1) });
    F.spray(g, t, SD.slide, SD.end, 36, (tb) => { const q = sliderPos(tb).p; return cam.p(q[0], q[1]); }, { seed: 3, life: 0.35, speed: 240, gravity: 1400, size: pps * 0.13, color: C.ally, dir: -Math.PI * 0.62, spread: Math.PI * 0.5 });
  }
  // your own slide: two short ink skids under you
  if (t >= SD.you) {
    const a = 1 - M.u01(t, SD.you + 1.5, SD.you + 2.2);
    const feet = cam.p(838, 948); const pps2 = F.ppsAt(cam, 948);
    const len = M.ease.outCubic(M.u01(t, SD.you, SD.you + 0.35));
    const y0 = feet[1] - 4, y1 = feet[1] + 160 * len, w0 = pps2 * 0.8, w1 = pps2 * (0.8 + 0.7 * len);
    if (len > 0.02) {
      g.save(); g.globalAlpha = a;
      g.beginPath(); g.moveTo(feet[0] - w0, y0); g.quadraticCurveTo(feet[0] - w0 * 1.15, (y0 + y1) / 2, feet[0] - w1, y1);
      g.lineTo(feet[0] + w1, y1); g.quadraticCurveTo(feet[0] + w0 * 1.15, (y0 + y1) / 2, feet[0] + w0, y0); g.closePath();
      const lg = g.createLinearGradient(0, y0, 0, y1); lg.addColorStop(0, M.hexA(C.ally, 0.95)); lg.addColorStop(1, M.hexA(C.ally, 0.15));
      g.fillStyle = lg; g.fill();
      g.strokeStyle = M.hexA(C.allyDeep, 0.6); g.lineWidth = 4; g.lineCap = "round";
      for (const k of [-0.45, 0.45]) { g.beginPath(); g.moveTo(feet[0] + k * w0, y0 + 6); g.lineTo(feet[0] + k * w1, y1 - 8); g.stroke(); }
      g.restore();
    }
  }
  // who sees what
  const others = M.u01(t, 41.3, 41.6) * (1 - M.u01(t, 43.9, 44.2)), you = M.u01(t, 44.1, 44.4) * (1 - M.u01(t, 47.2, 47.5));
  if (others > 0) { g.save(); g.globalAlpha = others; M.panel(g, 60, 96, 540, 76, { r: 18 }); F.chip(g, 84, 134, "OTHERS", { color: "#ffffff", size: 26 }); M.text(g, "see a short skid trail", 236, 134, { size: 30, align: "left" }); g.restore(); }
  if (you > 0) youPanel(g, t, you);
  tag(g, t, SD.slide, "slide", 0, 43.9);
  tag(g, t, SD.you, "slide", 0, 47.3);
  tag(g, t, SD.deny[0], "soft deny tick", 1, SD.deny[1] - 0.3);
  tag(g, t, SD.deny[1], "soft deny tick", 1, 47.3);
}
// YOU: slide (skid under you + slide sound), then C pressed again too soon: refused with one soft tick, nothing on the HUD
function youPanel(g, t, a) {
  const refused = t >= SD.deny[0] - 0.12;
  const presses = [SD.you, ...SD.deny];
  const pressed = presses.some((p) => t >= p && t < p + 0.2) ? 1 : 0;
  g.save(); g.globalAlpha = a;
  M.panel(g, 60, 96, 800, 76, { r: 18 });
  F.chip(g, 84, 134, "YOU", { color: "#ffffff", size: 26 });
  M.keycap(g, "C", 222, 131, { size: 46, pressed });
  M.text(g, refused ? "again too soon: a soft tick, no slide" : "slide: a skid under you + a slide sound", 262, 134, { size: 30, align: "left", maxW: 578 });
  g.restore();
}

// ======================================================================================================
// closing recap
// ======================================================================================================
function recap(g, t) {
  M.bg(g, "a1", t, { dark: 0.62, blur: 6 });
  const a = M.u01(t, T.end, T.end + 0.3);
  g.save(); g.globalAlpha = a;
  const w = 900, h = 560, x0 = (W - w) / 2, y0 = (H - h) / 2 - 10;
  M.panel(g, x0, y0, w, h, { r: 28 });
  M.text(g, "Shown in this mock-up", W / 2, y0 + 62, { size: 46 });
  const rows = [["V1", "VFX", "Tidal Slam telegraph"], ["V1", "VFX", "Ink Tempest danger zone"], ["U5/S10", "UI", "Ready cues: fill, tick, G greys out"],
    ["S9", "SFX", "Grenade + rocket you can hear"], ["C3/V9", "VFX", "Melee arc + splat, reach 2.6 → 5 studs"], ["C4/V16", "VFX", "Slide skid trail + soft refusal tick"]];
  rows.forEach(([id, cat, title], i) => {
    const y = y0 + 140 + i * 66; const k = M.ease.outBack(M.u01(t, T.end + 0.15 + i * 0.08, T.end + 0.45 + i * 0.08), 1.4);
    g.save(); g.globalAlpha = a * M.clamp(k, 0, 1); g.translate((1 - k) * 40, 0);
    F.chip(g, x0 + 70, y, id, { color: C.cat[cat], size: 26 });
    M.text(g, title, x0 + 240, y + 1, { size: 32, align: "left" });
    g.restore();
  });
  g.restore();
}

// ======================================================================================================
const SEGS = [[0, slam], [T.tempest, tempest], [T.ready, ready], [T.grenade, grenadeScene], [T.rocket, rocketScene], [T.melee, melee], [T.slide, slide], [T.end, recap]];
M.scene("abilities", DUR, (t, g, o) => {
  let seg = SEGS[0][1]; for (const [s, f] of SEGS) if (t >= s) seg = f;
  seg(g, t);
  // short dip between items
  let dip = 0; for (const c of CUTS) dip = Math.max(dip, 1 - Math.abs(t - c) / 0.22);
  if (dip > 0) { g.fillStyle = `rgba(6,8,20,${0.9 * dip})`; g.fillRect(0, 0, W, H); }
  M.mockBadge(g, "VFX");
  F.captions2(g, t, CAPS, o.captions);
  M.titleCard(g, t, { cat: "VFX", title: "Abilities you can read and counter", sub: "Telegraphs, ready cues and finished moves" });
}, { cues: buildCues() });

function buildCues() {
  const c = [];
  // A. Tidal Slam
  c.push({ t: SL.up - 0.05, name: "abilities_jet", gain: 0.7, pan: 0.35 });
  c.push({ t: SL.up + 0.15, name: "abilities_warn", gain: 0.45, pan: 0.3 });
  c.push({ t: SL.hit - 0.5, name: "special_tidal", gain: 1.0, pan: 0.3 });
  // B. Ink Tempest
  c.push({ t: TP.form, name: "abilities_cloud", gain: 0.7, pan: 0.05 });
  c.push({ t: TP.zone, name: "abilities_warn", gain: 0.45, pan: 0.05 });
  c.push({ t: TP.rain - 0.3, name: "special_tempest", gain: 0.85, pan: 0.05 });
  c.push({ t: TP.rain + 1.4, name: "abilities_rain", gain: 0.55, pan: 0.05 });
  // C. ready cues
  c.push({ t: 16.3, name: "recharge_loop", gain: 0.22, pan: -0.1 });   // quiet liquid bubbling while X fills
  c.push({ t: RC.ready, name: "ability_ready", gain: 0.85, pan: -0.1 });
  c.push({ t: RC.tick, name: "abilities_cd_tick", gain: 0.6, pan: 0 });
  c.push({ t: RC.press, name: "ability_denied", gain: 0.8, pan: 0 });
  // D. grenade
  c.push({ t: GR.throw, name: "grenade_throw", gain: 0.8, pan: 0.1 });
  c.push({ t: GR.b1, name: "grenade_bounce", gain: 0.9, pan: 0.3 });
  c.push({ t: GR.b2, name: "grenade_bounce", gain: 0.65, pan: 0.35 });
  c.push({ t: GR.fuse, name: "grenade_fuse", gain: 0.8, pan: 0.35 });
  c.push({ t: GR.boom, name: "rpg_boom", gain: 1.0, pan: 0.35 });
  // E. rocket: launch at the left, hiss grains that follow it, boom at the right
  c.push({ t: RK.launch, name: "rpg_launch", gain: 0.85, pan: -0.95 });
  const grains = ["abilities_hiss", "abilities_hiss_b", "abilities_hiss_c"];
  for (let i = 0, tt = RK.fly0; tt < RK.hit - 0.1; i++, tt = RK.fly0 + i * 0.15) {
    const u = M.u01(tt, RK.fly0, RK.hit); const near = Math.sin(Math.PI * u);
    c.push({ t: +tt.toFixed(3), name: grains[i % 3], gain: +(0.32 + 0.3 * near).toFixed(3), pan: +rocketPan(tt + 0.15).toFixed(3) });
  }
  c.push({ t: RK.hit, name: "rpg_boom", gain: 1.0, pan: 0.8 });
  // F. melee
  c.push({ t: ME.swing0, name: "melee_swing", gain: 0.55, pan: 0.15 });
  c.push({ t: ME.swing1, name: "melee_swing", gain: 0.8, pan: 0.15 });
  c.push({ t: ME.swing1 + ME.hit, name: "melee_hit", gain: 0.85, pan: 0.3 });
  c.push({ t: ME.swing2, name: "melee_swing", gain: 0.8, pan: 0.15 });
  c.push({ t: ME.swing2 + ME.hit, name: "melee_hit", gain: 0.85, pan: 0.3 });
  // G. slide
  c.push({ t: SD.slide, name: "slide", gain: 0.75, pan: 0.45 });
  c.push({ t: SD.you, name: "slide", gain: 0.85, pan: 0.1 });
  for (const d of SD.deny) c.push({ t: d, name: "abilities_deny_tick", gain: 0.55, pan: 0 });   // refused slide: soft tick
  return c;
}
