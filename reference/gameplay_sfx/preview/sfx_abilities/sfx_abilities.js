// sfx_abilities — gameplay SFX plan video (agent B, 2026-10-30): which sound plays at each ability moment.
// Ink Grenade (throw, 2 bounces, soft fuse ticks speeding up, burst) · the live HUD (G pressed while cooling, the
// Tidal Slam ready! / Ink Grenade ready! banners, footage of reference/final_gameplay_hud/videos/final_abilities.mp4) ·
// Tidal Slam · Ink Tempest · Slide (+ a refused slide) · the emote wheel and all six emotes.
// The special is shown on X: the live binding since 2026-10-16 (InputConfig, GameplayHUDNew D8), as the HUD slot shows.
// Stand-in kids over real in-game stills; every frame is a pure function of t.
import * as M from "../mk.js";
import * as S from "../sfx.js";
import * as F from "./fxb.js";
const K = M.K, C = M.C, W = M.W, H = M.H;
const { u01, lerp, clamp } = M;

M.boot({ art: { a1: "../art/bg_arena1.jpg", a2: "../art/bg_arena2.jpg" } });

// ---------------------------------------------------------------- timeline
const T = { gren: 2.0, ready: 8.6, slam: 14.8, temp: 20.2, slide: 31.4, emote: 35.6, end: 53.0 };
const DUR = T.end;
const CHAPTERS = ["Grenade", "Ready", "Tidal Slam", "Ink Tempest", "Slide", "Emotes"];
const SCENES = [
  { a: T.gren, b: T.ready, badge: "1 · GRENADE", title: "Ink Grenade", sub: "G: throw, two bounces, soft fuse ticks, the burst" },
  { a: T.ready, b: T.slam, badge: "2 · READY", title: "Not ready, then ready", sub: "Live HUD: G pressed while cooling, then the ready banners" },
  { a: T.slam, b: T.temp, badge: "3 · TIDAL SLAM", title: "Tidal Slam", sub: "X: activate, the jump up, the slam" },
  { a: T.temp, b: T.slide, badge: "4 · INK TEMPEST", title: "Ink Tempest", sub: "X: throw, the cloud, 6.5 s of rain + thunder, the end" },
  { a: T.slide, b: T.emote, badge: "5 · SLIDE", title: "Slide", sub: "C: a slide, then C again too soon" },
  { a: T.emote, b: T.end, badge: "6 · EMOTES", title: "Emotes", sub: "B: the wheel, a pick, then all six emotes" },
];
const CUTS = [T.ready, T.slam, T.temp, T.slide, T.emote];

// A. grenade
const GR = { press: 2.72, throw: 2.8, b1: 3.5, b2: 3.9, rest: 4.2, stop: 4.4, fuse: 4.6, boom: 6.55 };
const FUSE = [0, 0.4, 0.74, 1.02, 1.26, 1.46, 1.62, 1.75];
const GP = { hand: [960, 688], b1: [1170, 640], b2: [1236, 624], rest: [1270, 616], stop: [1282, 614] };
// B. the live HUD footage: hudA = final_abilities.mp4 6.9-8.6 s, hudB = 14.4-18.4 s (30 fps, cropped to x180-1140, y190-1030)
const RD = { a0: 8.8, b0: 10.7, deny: 9.5, special: 10.7 + 20 / 30, grenade: 10.7 + 70 / 30 };
const HUD_A = M.seq("hudA", 30, 51, { seg: (t) => Math.floor((t - RD.a0) * 30 + 1e-4) });
const HUD_B = M.seq("hudB", 30, 120, { seg: (t) => Math.floor((t - RD.b0) * 30 + 1e-4) });
// C. Tidal Slam
const SL = { press: 15.4, up: 16.0, top: 17.1, drop: 17.45, hit: 17.7 };
const SLAM_FROM = [1440, 655], SLAM_TO = [1300, 690];
// D. Ink Tempest
const TP = { press: 20.8, throw: 21.2, cloud: 21.95, rain: 23.0, rainLen: 6.5, thunder: [24.6, 27.3], end: 29.6 };
const TZ = [1600, 730], HAND2 = [930, 790];
// E. Slide
const SD = { press: 32.0, deny: 33.3 };
// F. Emotes
const EM = { open: 36.2, pick: 36.95, close: 37.3 };
const EMO = [
  { name: "Wave", t: 37.35, d: 1.9 }, { name: "Cheer", t: 39.4, d: 1.9 }, { name: "Dance", t: 41.5, d: 4.6 },
  { name: "Point", t: 46.3, d: 1.7 }, { name: "Laugh", t: 48.2, d: 2.0 }, { name: "Salute", t: 50.4, d: 2.0 },
];

// ---------------------------------------------------------------- the cue list (sound + pill)
const CUES = [
  { t: GR.throw, name: "BombThrow", gain: 0.72 },
  { t: GR.b1, name: "GrenadeBounce", gain: 0.6, count: 2, every: GR.b2 - GR.b1 },
  ...FUSE.map((o, i) => (i === 0
    ? { t: GR.fuse, name: "BombBeep", gain: 0.5, label: "BombBeep  ×8", hold: 2.3, sub: "Fuse: 8 soft wet ticks, closer together toward the burst" }
    : { t: +(GR.fuse + o).toFixed(3), name: "BombBeep", gain: 0.5 + 0.03 * i, pill: false })),
  { t: GR.boom, name: "BombExplode", gain: 0.7 },
  { t: RD.deny, name: "AbilityDenied", gain: 0.62, sub: "G pressed while the grenade still cools down (slot shakes)" },
  { t: +RD.special.toFixed(3), name: "SpecialReady", gain: 0.78, sub: "Special ready: the Tidal Slam ready! banner lands" },
  { t: +RD.grenade.toFixed(3), name: "GrenadeReady", gain: 0.65 },
  { t: SL.press, name: "SpecialActivate", gain: 0.75, sub: "X: special activated (Tidal Slam)" },
  { t: SL.up, name: "SlamRise", gain: 0.72 },
  { t: SL.hit, name: "SpecialSlam", gain: 0.72 },
  { t: TP.press, name: "SpecialActivate", gain: 0.75, sub: "X: special activated (Ink Tempest)" },
  { t: TP.throw, name: "TempestThrow", gain: 0.72 },
  { t: TP.cloud, name: "TempestCloud", gain: 0.62 },
  { t: TP.rain, name: "StormRain", gain: 0.58, len: TP.rainLen },
  ...TP.thunder.map((s) => ({ t: s, name: "StormThunder", gain: 0.7 })),
  { t: TP.end, name: "TempestEnd", gain: 0.62 },
  { t: SD.press, name: "SlideStart", gain: 0.68 },
  { t: SD.deny, name: "AbilityDenied", gain: 0.62, sub: "C pressed again too soon: no slide" },
  { t: EM.open, name: "EmoteWheelOpen", gain: 0.62 },
  { t: EM.pick, name: "EmoteSelect", gain: 0.62 },
  ...EMO.map((e) => ({ t: e.t, name: "Emote" + e.name, gain: 0.7 })),
];

// ======================================================================================================
// A. Ink Grenade
// ======================================================================================================
function grenadePos(t) {
  const arc = (A, B, u, hgt) => [lerp(A[0], B[0], u), lerp(A[1], B[1], u) - Math.sin(Math.PI * u) * hgt];
  if (t < GR.b1) return arc(GP.hand, GP.b1, u01(t, GR.throw, GR.b1), 165);
  if (t < GR.b2) return arc(GP.b1, GP.b2, u01(t, GR.b1, GR.b2), 42);
  if (t < GR.rest) return arc(GP.b2, GP.rest, u01(t, GR.b2, GR.rest), 16);
  const u = M.ease.outCubic(u01(t, GR.rest, GR.stop)); return [lerp(GP.rest[0], GP.stop[0], u), lerp(GP.rest[1], GP.stop[1], u)];
}
function sceneGrenade(g, t) {
  const pu = M.ease.inOutSine(u01(t, 3.9, 4.9));
  const cam = F.camera("a1", t, { z: 1.12 + 0.38 * pu, fx: lerp(1150, 1282, pu), fy: lerp(640, 614, pu), sx: lerp(1060, 1150, pu), sy: lerp(600, 560, pu), drift: 4, shake: [{ t0: GR.boom, amp: 12, dur: 0.45 }] });
  cam.draw(g);
  const [gx, gy] = grenadePos(t);
  const pos = cam.p(gx, gy);
  if (t >= GR.boom) {
    const blastE = F.ground(cam, GP.stop[0], GP.stop[1], 6);
    const grow = K.land(t - GR.boom, K.Presets.Splat, 1).s;
    M.inkSplat(g, blastE.cx, blastE.cy, blastE.rx, C.ally, { seed: 23, grow, squash: blastE.sq * 1.3, drops: 10 });
    F.shockwave(g, t, GR.boom, F.ground(cam, GP.stop[0], GP.stop[1], 10), C.ally, { dur: 0.5, lw: 22 });
    M.burst(g, t, GR.boom, blastE.cx, blastE.cy - 8, { n: 30, speed: 800, life: 0.75, size: 13, color: C.ally, seed: 9, gravity: 1600, spread: Math.PI * 0.95 });
    M.glow(g, blastE.cx, blastE.cy - 20, 220, "#fff4d0", 0.8 * (1 - u01(t, GR.boom, GR.boom + 0.22)));
  }
  // small splats where it bounced
  for (const [bt, bp, sd] of [[GR.b1, GP.b1, 41], [GR.b2, GP.b2, 42]]) {
    if (t < bt || t > GR.boom) continue;
    const e = F.ground(cam, bp[0], bp[1], 0.9); const gr = K.land(t - bt, K.Presets.Dot, 1).s;
    M.inkSplat(g, e.cx, e.cy, e.rx, C.ally, { seed: sd, grow: gr, squash: e.sq * 1.4, drops: 3 });
    F.ripples(g, t, bt, e.cx, e.cy, { n: 1, dur: 0.4, r0: 6, r1: e.rx * 2.4, sq: e.sq * 1.4, color: "#fff", lw: 4, alpha: 0.8 });
  }
  if (t > GR.throw && t < GR.b1 + 0.3) { // a short dotted trail behind it in the air
    for (let k = 1; k <= 12; k++) { const tk = t - k * 0.045; if (tk < GR.throw || tk > GR.b1) continue; const q = grenadePos(tk), qp = cam.p(q[0], q[1]); M.dot(g, qp[0], qp[1] - 14, 5, "#fff", 0.6 * (1 - k / 12) * (1 - u01(t, GR.b1, GR.b1 + 0.3))); }
  }
  if (t >= GR.throw && t < GR.boom) {
    const pps = F.ppsAt(cam, Math.min(gy + 40, 700)); const s = pps * 2.3;
    const spin = t < GR.stop ? (t - GR.throw) * 11 : (GR.stop - GR.throw) * 11;
    let pulse = 0; for (const k of FUSE) { const dt = t - (GR.fuse + k); if (dt >= 0 && dt < 0.2) pulse = Math.max(pulse, 1 - dt / 0.2); }
    const bounceSq = Math.max(M.pulse(t, GR.b1, 0.12), M.pulse(t, GR.b2, 0.1)) * 0.25;
    M.dot(g, pos[0], pos[1] + s * 0.05, s * 0.45, "rgba(0,0,0,0.25)");
    g.save(); g.translate(pos[0], pos[1]); g.scale(1 + bounceSq, 1 - bounceSq); g.translate(-pos[0], -pos[1]);
    F.grenade(g, pos[0], pos[1] - s * 0.4, s, spin % (Math.PI * 2), C.ally, pulse);
    g.restore();
    // each soft tick: a small wet ripple on the ground around it (no light, no beep look)
    for (const k of FUSE) F.ripples(g, t, GR.fuse + k, pos[0], pos[1] + 2, { n: 1, dur: 0.32, r0: s * 0.5, r1: s * 1.35, sq: 0.32, color: M.shade(C.ally, 0.45), lw: 4, alpha: 0.85 });
  }
  F.keyHint(g, t, "G", "Ink Grenade", [GR.press], { a: u01(t, T.gren + 0.3, T.gren + 0.6) });
}

// ======================================================================================================
// B. The live HUD (footage): pressed while cooling, then the ready banners
// ======================================================================================================
const CARD = { x: 900, y: 215, w: 960, h: 840 };
function sceneReady(g, t) {
  const cam = F.camera("a1", t, { z: 1.08, drift: 4 });
  cam.draw(g, { blur: 10, dark: 0.58 });
  const seq = t < (RD.a0 + 1.8 + RD.b0) / 2 ? HUD_A : HUD_B;
  const { x, y, w, h } = CARD;
  const inU = M.ease.outBack(u01(t, T.ready, T.ready + 0.35), 1.2);
  g.save(); g.globalAlpha = u01(t, T.ready - 0.05, T.ready + 0.15); g.translate(x + w / 2, y + h / 2); g.scale(0.94 + 0.06 * inU, 0.94 + 0.06 * inU); g.translate(-x - w / 2, -y - h / 2);
  g.save(); g.shadowColor = "rgba(0,0,0,0.55)"; g.shadowBlur = 36; M.rrect(g, x, y, w, h, 26); g.fillStyle = "#000"; g.fill(); g.restore();
  g.save(); M.rrect(g, x, y, w, h, 26); g.clip(); seq.draw(g, t, { x, y, w, h }); g.restore();
  M.rrect(g, x, y, w, h, 26); g.lineWidth = 3; g.strokeStyle = "rgba(255,255,255,0.4)"; g.stroke();
  g.restore();
  F.chip(g, x + 4, y - 30, "LIVE HUD · final_abilities footage", { color: "rgba(12,14,30,0.82)", ink: "#fff", size: 22, alpha: u01(t, T.ready, T.ready + 0.2) });
  // jump in time between the two clips
  const ja = u01(t, RD.b0 - 0.15, RD.b0 + 0.1) * (1 - u01(t, RD.b0 + 0.9, RD.b0 + 1.2));
  if (ja > 0) F.chip(g, x + w / 2, y + 330, "9 s later", { color: C.gold, size: 30, alpha: ja, align: "center" });
  F.keyHint(g, t, "G", "Ink Grenade", [RD.deny], { a: u01(t, T.ready + 0.2, T.ready + 0.5) * (1 - u01(t, RD.b0 - 0.3, RD.b0)) });
  // the clip-cut dip
  const dip = 1 - Math.abs(t - (RD.b0 - 0.1)) / 0.18; if (dip > 0) { g.save(); M.rrect(g, x, y, w, h, 26); g.fillStyle = `rgba(6,8,20,${0.9 * dip})`; g.fill(); g.restore(); }
}

// ======================================================================================================
// C. Tidal Slam (a stand-in kid on your team's ink)
// ======================================================================================================
function sceneSlam(g, t) {
  const cam = F.camera("a1", t, { z: 1.06, drift: 5, shake: [{ t0: SL.hit, amp: 20, dur: 0.55 }] });
  cam.draw(g);
  const mv = M.ease.inOutSine(u01(t, SL.up, SL.top));
  const gx = lerp(SLAM_FROM[0], SLAM_TO[0], mv), gy = lerp(SLAM_FROM[1], SLAM_TO[1], mv);
  const [px, py] = cam.p(gx, gy); const pps = F.ppsAt(cam, gy);
  let hStud = 0;
  if (t >= SL.up && t < SL.top) hStud = 9 * M.ease.outCubic(u01(t, SL.up, SL.top));
  else if (t >= SL.top && t < SL.drop) hStud = 9 + 0.35 * Math.sin((t - SL.top) * 9);
  else if (t >= SL.drop && t < SL.hit) hStud = 9 * (1 - M.ease.inCubic(u01(t, SL.drop, SL.hit)));
  const feetY = py - hStud * pps;
  const s = pps * 5.2 / 208 * 1.25;
  const ring = F.ground(cam, SLAM_TO[0], SLAM_TO[1], 12.8);
  const [hx, hy] = cam.p(SLAM_TO[0], SLAM_TO[1]);
  if (t >= SL.hit) {
    const grow = K.land(t - SL.hit, K.Presets.Splat, 1).s;
    M.inkSplat(g, hx, hy, ring.rx * 0.42, C.ally, { seed: 12, grow, squash: ring.sq * 1.15, drops: 9 });
    F.shockwave(g, t, SL.hit, ring, C.ally, { dur: 0.6, lw: 30 });
    F.shockwave(g, t, SL.hit + 0.12, ring, M.shade(C.ally, 0.35), { dur: 0.55, lw: 16 });
    M.burst(g, t, SL.hit, hx, hy - 10, { n: 26, speed: 700, life: 0.75, size: 11, color: C.ally, seed: 7, gravity: 1700, spread: Math.PI * 0.9 });
    M.glow(g, hx, hy - 20, 260, "#ffffff", 0.55 * (1 - u01(t, SL.hit, SL.hit + 0.25)));
  }
  // activation: a quick flash + a splash ring at the feet
  if (t >= SL.press && t < SL.up + 0.2) {
    const e = F.ground(cam, SLAM_FROM[0], SLAM_FROM[1], 2.2);
    F.shockwave(g, t, SL.press, e, M.shade(C.ally, 0.2), { dur: 0.45, lw: 12 });
    M.burst(g, t, SL.press, px, py - 6, { n: 12, speed: 380, life: 0.5, size: 7, color: C.ally, seed: 17, gravity: 1400, spread: Math.PI * 0.8 });
  }
  const jetA = t < SL.up ? 0 : t < SL.top + 0.3 ? u01(t, SL.up, SL.up + 0.15) : 1 - u01(t, SL.top + 0.3, SL.drop);
  if (jetA > 0) {
    F.inkJet(g, t, px, feetY + 6, py, pps * 2.1, C.ally, jetA);
    F.spray(g, t, SL.up, SL.drop, 34, (tb, j) => [px + (j - 0.5) * pps, lerp(py, feetY, j)], { seed: 4, life: 0.55, speed: 220, gravity: 1300, size: pps * 0.16, color: C.ally, spread: Math.PI * 1.1, alpha: jetA });
  }
  const crouch = M.pulse(t, SL.press, 0.45) * 0.12 + (t >= SL.hit && t < SL.hit + 0.25 ? 0.14 * Math.sin(u01(t, SL.hit, SL.hit + 0.25) * Math.PI) : 0);
  const airborne = t >= SL.up && t < SL.hit;
  const flash = 0.85 * (1 - u01(t, SL.press, SL.press + 0.35)) * (t >= SL.press ? 1 : 0);
  F.kid(g, px, feetY, s, C.ally, {
    squashY: 1 - crouch, flash,
    armL: airborne ? [2.4, 0.5] : [0.15, 0.1], armR: airborne ? [2.4, 0.5] : [0.15, 0.1],
    legL: airborne ? 10 : 0, legR: airborne ? 10 : 0, shadow: t >= SL.up && t < SL.hit ? 0 : 1,
  });
  F.keyHint(g, t, "X", "special", [SL.press], { a: u01(t, T.slam + 0.2, T.slam + 0.5) });
}

// ======================================================================================================
// D. Ink Tempest (your team's ink)
// ======================================================================================================
const DROPS = (() => {
  const R = M.rand(77), list = [], n = 420, t0 = TP.rain - 0.3, t1 = TP.rain + TP.rainLen - 0.45;
  for (let i = 0; i < n; i++) { const tb = t0 + i * ((t1 - t0) / n); const r = Math.sqrt(R()) * 0.95, a = R() * Math.PI * 2; list.push({ tb, ux: Math.cos(a) * r, uy: Math.sin(a) * r, j: R() }); }
  return list;
})();
function sceneTempest(g, t) {
  const cam = F.camera("a2", t, { z: 1.3, fx: 1380, fy: 560, sx: 1150, sy: 520, drift: 4 });
  cam.draw(g);
  const zone = F.ground(cam, TZ[0], TZ[1], 8);
  const [zx, zy] = cam.p(TZ[0], TZ[1]);
  const cy = zy - 330 * cam.z;
  // ink that landed
  for (const d of DROPS) {
    const land = d.tb + 0.35; if (t < land) continue;
    const gx = zone.cx + d.ux * zone.rx, gy = zone.cy + d.uy * zone.ry;
    const r = (12 + d.j * 14) * (zone.rx / 220);
    M.inkSplat(g, gx, gy, r, C.ally, { seed: Math.floor(d.j * 1000), grow: K.land(t - land, K.Presets.Dot, 1).s, squash: zone.sq * 1.4, drops: 2 });
  }
  // falling rain
  g.save(); g.lineCap = "round";
  for (const d of DROPS) {
    const fall = 0.35, dt = t - d.tb; if (dt < 0 || dt > fall) continue;
    const gx = zone.cx + d.ux * zone.rx, gy = zone.cy + d.uy * zone.ry;
    const sx = lerp(zx, gx, 0.7) + (d.j - 0.5) * 40, sy = cy + 30 * cam.z + d.j * 20;
    const u = dt / fall, x = lerp(sx, gx, u), y = lerp(sy, gy, u * u);
    const lx = lerp(sx, gx, Math.max(0, u - 0.08)), ly = lerp(sy, gy, Math.max(0, u - 0.08) ** 2);
    g.strokeStyle = "rgba(20,14,10,0.35)"; g.lineWidth = 15; g.beginPath(); g.moveTo(lx, ly); g.lineTo(x, y); g.stroke();
    g.strokeStyle = M.shade(C.ally, -0.05); g.lineWidth = 11; g.beginPath(); g.moveTo(lx, ly); g.lineTo(x, y); g.stroke();
    g.strokeStyle = "rgba(255,255,255,0.55)"; g.lineWidth = 3; g.beginPath(); g.moveTo(lx - 2, ly); g.lineTo(x - 2, y); g.stroke();
  }
  g.restore();
  // the canister: from your hand up to where the cloud forms
  const [hx, hy] = cam.p(HAND2[0], HAND2[1]);
  if (t >= TP.throw && t < TP.cloud) {
    const u = u01(t, TP.throw, TP.cloud);
    const x = lerp(hx, zx, u), y = lerp(hy, cy + 20, u) - Math.sin(Math.PI * u) * 170;
    for (let k = 1; k <= 10; k++) { const uk = u - k * 0.03; if (uk < 0) break; M.dot(g, lerp(hx, zx, uk), lerp(hy, cy + 20, uk) - Math.sin(Math.PI * uk) * 170, 5, "#fff", 0.55 * (1 - k / 10)); }
    g.save(); g.translate(x, y); g.rotate((t - TP.throw) * 9);
    M.rrect(g, -16, -24, 32, 48, 10); g.fillStyle = "#2b2e44"; g.fill(); g.lineWidth = 3; g.strokeStyle = "#fff"; g.stroke();
    M.rrect(g, -16, -8, 32, 16, 4); g.fillStyle = C.ally; g.fill(); M.rrect(g, -9, -32, 18, 10, 4); g.fillStyle = "#e9ebf3"; g.fill();
    g.restore();
  }
  // the cloud: forms on TempestCloud, flashes on each thunder, shrinks away on TempestEnd
  let form = u01(t, TP.cloud, TP.cloud + 1.0);
  const endU = u01(t, TP.end, TP.end + 1.0);
  if (endU > 0) form = 1 - endU;
  if (t >= TP.cloud && form > 0) {
    let fl = 0; for (const s of TP.thunder) { const dt = t - s; if (dt >= 0 && dt < 0.45) fl = Math.max(fl, (dt < 0.06 ? 1 : 0.6 * (1 - (dt - 0.06) / 0.39)) * (Math.sin(dt * 70) > -0.3 ? 1 : 0.4)); }
    g.save(); g.globalAlpha = 1 - 0.6 * endU;
    F.cloud(g, t, zx, cy, 0.85 * cam.z * (1 - 0.25 * endU), C.ally, form, fl);
    g.restore();
    M.burst(g, t, TP.cloud, zx, cy, { n: 18, speed: 420, life: 0.6, size: 10, color: C.ally, seed: 33, gravity: 600, kind: "drop" });
    if (endU > 0) M.burst(g, t, TP.end, zx, cy + 30, { n: 14, speed: 260, life: 0.9, size: 9, color: C.ally, seed: 35, gravity: 900 });
    for (const s of TP.thunder) { const dt = t - s; if (dt >= 0 && dt < 0.25) { g.fillStyle = `rgba(255,252,235,${0.16 * (1 - dt / 0.25)})`; g.fillRect(0, 0, W, H); } }
  }
  F.keyHint(g, t, "X", "special", [TP.press], { a: u01(t, T.temp + 0.2, T.temp + 0.5) });
}

// ======================================================================================================
// E. Slide (your slide: the camera lunges, a skid of your ink under you; then C again too soon)
// ======================================================================================================
function sceneSlide(g, t) {
  const lunge = Math.sin(u01(t, SD.press, SD.press + 0.6) * Math.PI);
  const cam = F.camera("a1", t, { z: 1.08 + 0.05 * lunge, fx: 900, fy: 900 - 30 * lunge, sx: 900, sy: 900, drift: 3 });
  cam.draw(g);
  if (t >= SD.press) {
    const a = 1 - u01(t, SD.press + 1.5, SD.press + 2.2);
    const feet = cam.p(838, 948); const pps2 = F.ppsAt(cam, 948);
    const len = M.ease.outCubic(u01(t, SD.press, SD.press + 0.35));
    const y0 = feet[1] - 4, y1 = feet[1] + 160 * len, w0 = pps2 * 0.8, w1 = pps2 * (0.8 + 0.7 * len);
    if (len > 0.02 && a > 0) {
      g.save(); g.globalAlpha = a;
      g.beginPath(); g.moveTo(feet[0] - w0, y0); g.quadraticCurveTo(feet[0] - w0 * 1.15, (y0 + y1) / 2, feet[0] - w1, y1);
      g.lineTo(feet[0] + w1, y1); g.quadraticCurveTo(feet[0] + w0 * 1.15, (y0 + y1) / 2, feet[0] + w0, y0); g.closePath();
      const lg = g.createLinearGradient(0, y0, 0, y1); lg.addColorStop(0, M.hexA(C.ally, 0.95)); lg.addColorStop(1, M.hexA(C.ally, 0.15));
      g.fillStyle = lg; g.fill();
      g.strokeStyle = M.hexA(C.allyDeep, 0.6); g.lineWidth = 4; g.lineCap = "round";
      for (const k of [-0.45, 0.45]) { g.beginPath(); g.moveTo(feet[0] + k * w0, y0 + 6); g.lineTo(feet[0] + k * w1, y1 - 8); g.stroke(); }
      g.restore();
    }
    F.spray(g, t, SD.press, SD.press + 0.55, 40, () => [feet[0] + (Math.sin(t * 50) * 0.5) * w0, feet[1]], { seed: 3, life: 0.4, speed: 260, gravity: 1400, size: pps2 * 0.16, color: C.ally, dir: -Math.PI / 2, spread: Math.PI * 0.9 });
  }
  // speed streaks at the screen edges while you slide
  const sa = lunge * (1 - u01(t, SD.press + 0.35, SD.press + 0.6));
  if (sa > 0) {
    const R = M.rand(91); g.save(); g.lineCap = "round"; g.strokeStyle = "rgba(255,255,255,0.75)";
    for (let i = 0; i < 16; i++) { const side = i % 2 ? 1 : -1, yy = 160 + R() * 760, xx = side > 0 ? 1500 + R() * 380 : 40 + R() * 380; const L = 80 + R() * 120; g.globalAlpha = sa * (0.4 + 0.5 * R()); g.lineWidth = 3 + R() * 4; g.beginPath(); g.moveTo(xx, yy); g.lineTo(xx + side * L * 0.25, yy + L * 0.08); g.stroke(); }
    g.restore();
  }
  F.keyHint(g, t, "C", t >= SD.deny - 0.05 ? "slide · again too soon" : "slide", [SD.press, SD.deny], { a: u01(t, T.slide + 0.2, T.slide + 0.5) });
}

// ======================================================================================================
// F. Emotes: the live wheel (EmoteConfig.Wheel), a pick, then the six emotes (EmotePoser, seen from behind)
// ======================================================================================================
const KX = 1000, KY = 1012, KS = 1.5;
function emotePose(name, tau) {
  const sn = Math.sin;
  switch (name) {
    case "Wave": return { armR: [2.75, 0.3 + 0.5 * sn(tau * 11)], lean: -0.03 };
    case "Cheer": { const hop = Math.abs(sn(Math.PI * tau / 0.45)); return { armL: [2.85 + 0.15 * sn(tau * 13), 0.12], armR: [2.85 + 0.15 * sn(tau * 13 + 1.3), 0.12], hop: 26 * hop, legL: 9 * hop, legR: 9 * hop }; }
    case "Dance": { const b = sn(Math.PI * tau); const bounce = Math.abs(sn(2 * Math.PI * tau)); return { lean: 0.13 * b, hop: 9 * bounce, squashY: 1 - 0.05 * (1 - bounce), armL: [1.1 + 1.0 * Math.max(0, b), 1.25], armR: [1.1 + 1.0 * Math.max(0, -b), 1.25], legL: 13 * Math.max(0, b), legR: 13 * Math.max(0, -b) }; }
    case "Point": { const jab = M.pulse(tau, 0.12, 0.28) + M.pulse(tau, 0.55, 0.28); return { armR: [1.5, 0.05], reach: 1 + 0.18 * jab, lean: 0.05 + 0.03 * jab }; }
    case "Laugh": return { armL: [0.6, -1.75], squashY: 0.98, hop: 4 * Math.abs(sn(tau * 24)), lean: -0.04 + 0.02 * sn(tau * 12) };
    case "Salute": return { armR: [2.3, 1.5], squashY: 1.02 };
  }
  return {};
}
function sceneEmotes(g, t) {
  const cam = F.camera("a1", t, { z: 1.6, fx: 1350, fy: 337, drift: 3 });
  cam.draw(g);
  // the live emote: pose eases in 0.2 s, out 0.25 s (EmoteConfig FadeIn / FadeOut)
  let pose = { ...F.REST }; let cur = null;
  for (const e of EMO) {
    const tau = t - e.t; if (tau < 0 || tau > e.d) continue;
    const w = u01(tau, 0, 0.2) * (1 - u01(tau, e.d - 0.25, e.d));
    pose = F.blendPose(F.REST, emotePose(e.name, tau), w); cur = { e, tau };
  }
  F.kid(g, KX, KY, KS, C.ally, pose);
  // the emote's name, in the wheel's option look, over the kid
  if (cur) {
    const i = F.EMOTES.indexOf(cur.e.name); const k = M.ease.outBack(u01(cur.tau, 0, 0.25), 1.6); const a = 1 - u01(cur.tau, cur.e.d - 0.2, cur.e.d);
    g.save(); g.globalAlpha = clamp(k, 0, 1) * a; g.translate(KX, KY - 208 * KS - 70); g.scale(k, k);
    F.emoteOption(g, 0, 0, i, { picked: 1, k: 1.35 }); g.restore();
  }
  // the wheel: pops ×0.7 -> 1 on a back ease over 0.16 s; the picked option rings white; closes 0.35 s after the pick
  if (t >= EM.open && t < EM.close + 0.2) {
    const op = M.ease.outBack(u01(t, EM.open, EM.open + 0.16), 1.7), cl = u01(t, EM.close, EM.close + 0.16);
    const s = lerp(0.7, 1, op) * lerp(1, 0.7, cl), a = u01(t, EM.open, EM.open + 0.1) * (1 - cl);
    const target = [960, 540 - 175];
    const cu = M.ease.inOutSine(u01(t, EM.open + 0.18, EM.pick - 0.12));
    const cx = lerp(1010, target[0] + 26, cu), cy = lerp(560, target[1] + 6, cu);
    F.emoteWheel(g, 960, 540, { s, a, picked: t >= EM.pick ? 0 : -1, pickedA: u01(t, EM.pick, EM.pick + 0.06), focus: cu > 0.85 && t < EM.pick ? 0 : -1 });
    F.cursor(g, cx, cy, M.pulse(t, EM.pick - 0.03, 0.18), a);
  }
  F.keyHint(g, t, "B", "emote wheel", [EM.open], { a: u01(t, T.emote + 0.2, T.emote + 0.5) });
}

// ======================================================================================================
const DRAW = [sceneGrenade, sceneReady, sceneSlam, sceneTempest, sceneSlide, sceneEmotes];
M.scene("sfx_abilities", DUR, (t, g) => {
  let i = S.seg(t, SCENES); if (i < 0) i = t < T.gren ? 0 : SCENES.length - 1;
  DRAW[i](g, t);
  F.dips(g, t, CUTS);
  const sc = SCENES[i];
  S.header(g, t, { badge: sc.badge, title: sc.title, sub: sc.sub, chapters: CHAPTERS, at: i, t0: sc.a });
  S.feed(g, t, CUES);
  M.titleCard(g, t, { cat: "SFX", title: "Abilities", sub: "Grenade, specials, slide and emotes: the sound of each moment", dur: 2.0 });
}, {
  cues: CUES,
  prepare: async (t) => { if (t >= T.ready - 0.3 && t < T.slam + 0.3) { await HUD_A.prepare(t); await HUD_B.prepare(t); } },
});
