// sfx_movement — gameplay SFX plan video (agent B, 2026-10-30): squid form and movement sounds.
// Footsteps on dry ground / your ink / enemy ink, standing in enemy ink, a hop out (Jump, Land) · squid form (dive,
// swim, break the surface, climb a wall, pop out) · the ink tank running low and refilling (the live NewCrossHair ink
// arc) · a jump pad · falling into the sea · optional: low-health heartbeat (live HP bar) and map ambience.
// Stand-in kids over real in-game stills; every frame is a pure function of t.
import * as M from "../mk.js";
import * as S from "../sfx.js";
import * as F from "./fxb.js";
const K = M.K, C = M.C, W = M.W, H = M.H;
const { u01, lerp, clamp } = M;

M.boot({ art: { a1: "../art/bg_arena1.jpg", a2: "../art/bg_arena2.jpg" } });

// ---------------------------------------------------------------- timeline
const T = { foot: 2.0, squid: 10.8, tank: 17.4, pad: 24.2, water: 29.0, hp: 33.6, amb: 38.4, end: 44.0 };
const DUR = T.end;
const CHAPTERS = ["On foot", "Squid", "Ink tank", "Jump pad", "Water", "Optional"];
const SCENES = [
  { a: T.foot, b: T.squid, badge: "1 · ON FOOT", title: "Footsteps and enemy ink", sub: "Dry ground, your ink, enemy ink, then a hop out" },
  { a: T.squid, b: T.tank, badge: "2 · SQUID", title: "Squid form", sub: "Shift: dive, swim, break the surface, climb, pop out" },
  { a: T.tank, b: T.pad, badge: "3 · INK TANK", title: "Ink tank", sub: "Firing drains it, a dive into your ink refills it" },
  { a: T.pad, b: T.water, badge: "4 · JUMP PAD", title: "Jump pad", sub: "The pad launch, then the landing from high up" },
  { a: T.water, b: T.hp, badge: "5 · WATER", title: "Falling into the sea", sub: "Stepping off the edge: the plunge" },
  { a: T.hp, b: T.end, badge: "6 · OPTIONAL", title: "Optional extras", sub: "Both off by default: heartbeat, map ambience" },
];
const CUTS = [T.squid, T.tank, T.pad, T.water, T.hp, T.amb];

// A. on foot (screen coords; camera a1 z 2 on the navy platform, the real player out of frame)
const STEPS = [2.6, 2.94, 3.28, 3.62, 3.96, 4.30, 4.64, 4.98, 5.34, 5.78, 6.22];
const WALK = [[2.26, 750], [3.79, 935], [5.15, 1112], [6.3, 1222]];  // [t, x] knots; zones: dry < 980 < ink < 1210 < enemy
const FY = 820, ZONE_INK = { x: 1030, rx: 108 }, ZONE_EN = { x: 1220, rx: 118 };
const FT = { sizzle: 6.55, sizzleLen: 2.35, jump: 9.0, land: 9.55, jumpTo: 1035 };
// B. squid (camera a2 z 2 on the orange block)
const SQ = { press: 11.5, swim: 11.75, swimLen: 2.0, splash: 12.6, splashEnd: 12.95, climb: 13.85, climbLen: 1.7, out: 15.7 };
// C. ink tank
const TK = { shots: 17.95, every: 0.1, n: 6, low: 18.6, dive: 19.3, full: 21.1, out: 21.9 };
// D. jump pad
const JP = { walk0: 24.7, walk1: 25.3, launch: 25.7, land: 27.2 };
// E. water
const WA = { walk0: 29.4, edge: 30.05, plunge: 30.6 };
// F. optional
const HB = { t: 34.1, len: 4.0, loop: 2.21, beats: [0.44, 0.93] };
const AM = { t: 38.75, len: 4.8 };

// ---------------------------------------------------------------- the cue list (sound + pill)
const CUES = [
  { t: STEPS[0], name: "StepDry", gain: 0.45, count: 4, every: 0.34 },
  { t: STEPS[4], name: "StepInk", gain: 0.45, count: 4, every: 0.34 },
  { t: STEPS[8], name: "StepEnemy", gain: 0.48, count: 3, every: 0.44 },
  { t: FT.sizzle, name: "EnemyInkSizzle", gain: 0.5, len: FT.sizzleLen },
  { t: FT.jump, name: "Jump", gain: 0.6 },
  { t: FT.land, name: "Land", gain: 0.5, sub: "Landing (a small hop: quiet)" },
  { t: SQ.press, name: "SquidIn", gain: 0.65 },
  { t: SQ.swim, name: "SwimLoop", gain: 0.5, len: SQ.swimLen },
  { t: SQ.splash, name: "SwimSplash", gain: 0.6 },
  { t: SQ.climb, name: "ClimbLoop", gain: 0.5, len: SQ.climbLen },
  { t: SQ.out, name: "SquidOut", gain: 0.65 },
  { t: TK.shots, name: "ShootShooter", gain: 0.6, count: TK.n, every: TK.every, sub: "Firing (context: this drains the ink tank)" },
  { t: TK.low, name: "LowInk", gain: 0.62 },
  { t: TK.dive, name: "SquidIn", gain: 0.6, sub: "Shift: dive into your ink to refill" },
  { t: TK.full, name: "RefillFull", gain: 0.65 },
  { t: TK.out, name: "SquidOut", gain: 0.6 },
  { t: JP.launch, name: "JumpPad", gain: 0.72 },
  { t: JP.land, name: "Land", gain: 0.72, sub: "Landing from the pad jump (louder from higher)" },
  { t: +(WA.plunge - 0.1).toFixed(2), name: "FallInWater", gain: 0.72 },
  { t: HB.t, name: "LowHealth", gain: 0.55, len: HB.len },
  { t: AM.t, name: "MapAmbience", gain: 0.5, len: AM.len },
];

// ======================================================================================================
// A. On foot: dry -> your ink -> enemy ink (sticky, slower), standing in it (sizzle), a hop back out
// ======================================================================================================
function walkX(t) {
  if (t <= WALK[0][0]) return WALK[0][1];
  for (let i = 0; i < WALK.length - 1; i++) { const [ta, xa] = WALK[i], [tb, xb] = WALK[i + 1]; if (t <= tb) return lerp(xa, xb, (t - ta) / (tb - ta)); }
  return WALK[WALK.length - 1][1];
}
function walkPhase(t) { // a foot lands at every STEPS time (phase = k * PI)
  if (t < STEPS[0]) return Math.PI * (1 - (STEPS[0] - t) / 0.34);
  for (let k = 0; k < STEPS.length - 1; k++) if (t < STEPS[k + 1]) return Math.PI * (k + 1 + (t - STEPS[k]) / (STEPS[k + 1] - STEPS[k]));
  return Math.PI * STEPS.length;
}
function patch(g, x, rx, color, seed) {
  M.inkSplat(g, x, FY + 4, rx, color, { seed, squash: 0.27, drops: 6, gloss: true });
}
function sceneFoot(g, t) {
  const cam = F.camera("a1", t, { z: 1.3, fx: 1250, fy: 960, sx: 1180, sy: 820, drift: 2 });
  cam.draw(g);
  patch(g, ZONE_INK.x, ZONE_INK.rx, C.ally, 51); patch(g, ZONE_EN.x, ZONE_EN.rx, C.enemy, 53);
  // zone names on the floor
  const la = u01(t, T.foot + 0.3, T.foot + 0.7);
  M.text(g, "dry ground", 830, FY + 58, { size: 28, stroke: 7, alpha: la * 0.95 });
  M.text(g, "your ink", ZONE_INK.x, FY + 58, { size: 28, stroke: 7, alpha: la, color: "#ffd2a0" });
  M.text(g, "enemy ink", ZONE_EN.x, FY + 58, { size: 28, stroke: 7, alpha: la, color: "#a9c0ff" });
  // where the kid is
  let x = walkX(t), feet = FY, pose;
  const walking = t < STEPS[STEPS.length - 1] + 0.12;
  const s0 = 1.4;
  if (t < FT.jump) {
    pose = walking ? F.walkPose(walkPhase(t), t > STEPS[8] - 0.2 ? 0.75 : 1) : { ...F.REST };
    if (t > STEPS[8] - 0.1) feet += 6 * u01(t, STEPS[8] - 0.1, STEPS[8] + 0.2);   // sinks a little into enemy ink
  } else {
    const u = u01(t, FT.jump, FT.land);
    x = lerp(WALK[WALK.length - 1][1], FT.jumpTo, u);
    const hop = t < FT.land ? 120 * Math.sin(Math.PI * u) : 0;
    const sq = t >= FT.land ? 0.12 * Math.sin(Math.PI * u01(t, FT.land, FT.land + 0.22)) : M.pulse(t, FT.jump - 0.1, 0.16) * 0.1;
    pose = { hop: hop / s0, armL: t < FT.land ? [2.2, 0.4] : [0.15, 0.1], armR: t < FT.land ? [2.2, 0.4] : [0.15, 0.1], legL: t < FT.land ? 12 : 0, legR: t < FT.land ? 12 : 0, squashY: 1 - sq };
  }
  // enemy ink at the feet while standing in it: steam puffs + popping bubbles
  if (t >= FT.sizzle - 0.1 && t < FT.jump + 0.4) {
    const a = u01(t, FT.sizzle - 0.1, FT.sizzle + 0.25) * (1 - u01(t, FT.jump, FT.jump + 0.4));
    const R = M.rand(77);
    for (let i = 0; i < 40; i++) {
      const tb = FT.sizzle - 0.1 + i / 14, x0 = x + (R() - 0.5) * 170, y0 = FY - 4 + R() * 20, life = 0.9 + R() * 0.6, ph = R() * 6;
      const dt = t - tb; if (dt < 0 || dt > life) continue; const u = dt / life;
      F.puff(g, x0 + Math.sin(ph + dt * 3) * 12, y0 - 140 * dt, lerp(14, 46, u), 0.55 * a * Math.min(1, u / 0.15) * (1 - u));
    }
    const R2 = M.rand(91);
    for (let i = 0; i < 34; i++) {
      const tb = FT.sizzle + i / 12 + R2() * 0.05, bx = x + (R2() < 0.5 ? -1 : 1) * (45 + R2() * 70), by = FY + R2() * 14, r = 8 + R2() * 8, grow = 0.25 + R2() * 0.2;
      const dt = t - tb; if (dt < 0 || dt > grow + 0.25) continue;
      if (dt < grow) { const rr = r * M.ease.outCubic(dt / grow); g.save(); g.globalAlpha = a; g.beginPath(); g.arc(bx, by - rr * 0.4, rr, 0, Math.PI * 2); g.fillStyle = "rgba(96,132,255,0.92)"; g.fill(); g.lineWidth = 2; g.strokeStyle = "rgba(225,235,255,0.95)"; g.stroke(); g.restore(); }
      else M.ring(g, bx, by - r * 0.4, r * (1 + (dt - grow) / 0.25 * 1.4), { lw: 3, color: "#e4ecff", alpha: a * (1 - (dt - grow) / 0.25) });
    }
  }
  F.kid(g, x, feet, s0, C.ally, pose);
  // each foot that lands: dust on dry ground, a wet splash in your ink, a sticky blue splash in enemy ink
  STEPS.forEach((st, k) => {
    const dt = t - st; if (dt < 0 || dt > 0.6) return;
    const fx = walkX(st) + (k % 2 ? 1 : -1) * 21 * s0, kind = k < 4 ? 0 : k < 8 ? 1 : 2;
    if (kind === 0) { for (let i = 0; i < 4; i++) F.puff(g, fx + (i - 1.5) * 16, FY - 6 - dt * 40, 14 + dt * 50, 0.5 * (1 - dt / 0.6), "205,210,225"); }
    else {
      const col = kind === 1 ? C.ally : C.enemy;
      F.ripples(g, t, st, fx, FY + 4, { n: 1, dur: 0.45, r0: 12, r1: 70, sq: 0.3, color: kind === 1 ? "#ffd9a8" : "#b8c8ff", lw: 4, alpha: 0.9 });
      M.burst(g, t, st, fx, FY - 2, { n: kind === 1 ? 9 : 6, speed: kind === 1 ? 320 : 220, life: 0.45, size: 7, color: col, seed: 40 + k, gravity: 1500, spread: Math.PI * 0.8 });
    }
  });
  if (t >= FT.land) {
    M.burst(g, t, FT.land, FT.jumpTo, FY, { n: 14, speed: 380, life: 0.5, size: 8, color: C.ally, seed: 61, gravity: 1500, spread: Math.PI * 0.9 });
    F.ripples(g, t, FT.land, FT.jumpTo, FY + 4, { n: 2, dur: 0.5, r0: 20, r1: 120, sq: 0.3, color: "#ffd9a8", lw: 5 });
  }
  F.keyHint(g, t, "SPACE", "jump", [FT.jump], { a: u01(t, FT.jump - 0.6, FT.jump - 0.3) * (1 - u01(t, T.squid - 0.6, T.squid - 0.3)), wide: true });
  if (t < FT.jump - 0.3) F.keyHint(g, t, "W", "walk", [], { a: u01(t, T.foot + 0.3, T.foot + 0.6) * (1 - u01(t, FT.jump - 0.6, FT.jump - 0.3)) });
}

// ======================================================================================================
// B. Squid form on the orange block: dive, swim left along the floor, break the surface, climb the block, pop out on top
// ======================================================================================================
const SQ_START = [1555, 942], SQ_WALL = [1012, 928], SQ_TOP = [1012, 622];
function sceneSquid(g, t) {
  const cam = F.camera("a2", t, { z: 2.0, fx: 860, fy: 475, sx: 1250, sy: 540, drift: 2 });
  cam.draw(g);
  // your ink lane on the floor and up the block face (it is orange there already; the lane makes the path read)
  g.save(); g.globalAlpha = 0.95;
  M.inkSplat(g, 1290, 950, 300, C.ally, { seed: 71, squash: 0.2, drops: 5 });
  M.blobPath(g, SQ_WALL[0], 748, 62, { seed: 73, squash: 1.85, spike: 0.18 }); g.fillStyle = C.ally; g.fill();
  g.restore();
  const ks = 1.27, kTop = 1.1;
  // kid stands, dives
  if (t < SQ.press + 0.16) {
    const u = u01(t, SQ.press, SQ.press + 0.16);
    F.kid(g, SQ_START[0], SQ_START[1], ks, C.ally, { squashY: 1 - 0.85 * M.ease.inCubic(u), alpha: 1 - u * 0.6, armL: [0.3 + 2 * u, 0.2], armR: [0.3 + 2 * u, 0.2] });
  }
  if (t >= SQ.press) {
    M.burst(g, t, SQ.press, SQ_START[0], SQ_START[1] - 4, { n: 16, speed: 420, life: 0.5, size: 9, color: C.ally, seed: 81, gravity: 1500, spread: Math.PI * 0.8 });
    F.ripples(g, t, SQ.press, SQ_START[0], SQ_START[1] + 2, { n: 2, dur: 0.6, r0: 20, r1: 150, sq: 0.26, color: "#ffd9a8", lw: 5 });
  }
  // squid: a short pause in the ink, then swims left (wake), hops out once, then climbs, then pops out on top
  const swimEnd = SQ.climb - 0.05;
  if (t >= SQ.press + 0.08 && t < SQ.out) {
    let x, y, rot = 0, sub = 0.55, lift = 0;
    if (t < SQ.swim) { x = SQ_START[0]; y = SQ_START[1]; }
    else if (t < swimEnd) {
      const u = M.ease.inOutSine(u01(t, SQ.swim, swimEnd)); x = lerp(SQ_START[0], SQ_WALL[0], u); y = lerp(SQ_START[1], SQ_WALL[1], u) + Math.sin(t * 16) * 2;
      if (t >= SQ.splash && t < SQ.splashEnd) { const v = u01(t, SQ.splash, SQ.splashEnd); lift = 95 * Math.sin(Math.PI * v); rot = 0.5 - v * 1.0; sub = 0; }
    } else {
      const u = M.ease.inOutSine(u01(t, SQ.climb, SQ.climb + SQ.climbLen)); x = SQ_WALL[0]; y = lerp(SQ_WALL[1] - 30, SQ_TOP[1] + 40, u); rot = Math.PI / 2; sub = 0.35;
    }
    // wake behind it
    const R = M.rand(5);
    for (let i = 1; i <= 10; i++) {
      const tk = t - i * 0.06; if (tk < SQ.swim || tk > swimEnd) continue;
      const u = M.ease.inOutSine(u01(tk, SQ.swim, swimEnd)); const wx = lerp(SQ_START[0], SQ_WALL[0], u), wy = lerp(SQ_START[1], SQ_WALL[1], u);
      M.dot(g, wx + 30, wy - 2 + (R() - 0.5) * 10, 9 - i * 0.6, "#ffe1b8", 0.75 * (1 - i / 10));
    }
    if (t >= SQ.climb) for (let i = 1; i <= 8; i++) { const tk = t - i * 0.07; if (tk < SQ.climb) continue; const u = M.ease.inOutSine(u01(tk, SQ.climb, SQ.climb + SQ.climbLen)); M.dot(g, SQ_WALL[0] + (i % 2 ? 10 : -10), lerp(SQ_WALL[1] - 30, SQ_TOP[1] + 40, u) + 30, 8 - i * 0.7, "#ffe1b8", 0.7 * (1 - i / 8)); }
    // the squid, partly under the surface while it swims
    if (t < SQ.climb) {
      g.save(); if (sub > 0) { g.beginPath(); g.rect(0, 0, W, y + 8 - 22 * sub); g.clip(); }
      F.squid(g, x, y - lift - 8, 2.0, C.ally, { rot, flipX: true }); g.restore();
    } else F.squid(g, x, y, 2.0, C.ally, { rot: -Math.PI / 2 });
    if (sub > 0 && t < SQ.climb && t >= SQ.swim) { g.save(); g.beginPath(); g.ellipse(x, y + 4, 76, 15, 0, 0, Math.PI * 2); g.fillStyle = M.hexA(C.ally, 0.9); g.fill(); g.restore(); }
  }
  // breaking the surface: drops out and back in
  M.burst(g, t, SQ.splash, lerp(SQ_START[0], SQ_WALL[0], M.ease.inOutSine(u01(SQ.splash, SQ.swim, swimEnd))), 940, { n: 14, speed: 380, life: 0.5, size: 8, color: C.ally, seed: 91, gravity: 1500, spread: Math.PI * 0.7 });
  // pop out on top of the block
  if (t >= SQ.out) {
    const u = u01(t, SQ.out, SQ.out + 0.22);
    F.kid(g, SQ_TOP[0], SQ_TOP[1], kTop, C.ally, { squashY: lerp(0.35, 1, M.ease.outBack(u, 2)), hop: 16 * Math.sin(Math.PI * u), armL: [0.15 + 1.2 * (1 - u), 0.2], armR: [0.15 + 1.2 * (1 - u), 0.2] });
    M.burst(g, t, SQ.out, SQ_TOP[0], SQ_TOP[1] - 10, { n: 16, speed: 420, life: 0.55, size: 8, color: C.ally, seed: 95, gravity: 1500, spread: Math.PI * 0.9 });
  }
  const lab = (s, x, y, a0, a1) => M.text(g, s, x, y, { size: 30, stroke: 7, alpha: u01(t, a0, a0 + 0.2) * (1 - u01(t, a1, a1 + 0.25)) });
  lab("swim", 1330, 1028, SQ.swim, SQ.splash - 0.1);
  lab("break the surface", 1290, 780, SQ.splash, SQ.climb - 0.25);
  lab("climb", 1140, 760, SQ.climb, SQ.out - 0.2);
  lab("pop out", 1012, 360, SQ.out, T.tank - 0.6);
  F.keyHint(g, t, "SHIFT", t < SQ.out - 0.05 ? "hold: squid" : "release: kid", [SQ.press, SQ.out], { a: u01(t, T.squid + 0.2, T.squid + 0.5), wide: true });
}

// ======================================================================================================
// C. Ink tank: the live NewCrossHair ink arc drains while firing (LowInk), refills in your ink (RefillFull)
// ======================================================================================================
const YOU = [880, 1000], CROSS = [960, 540], AIM = [985, 560], KS_YOU = 2.0;
const HAND = [YOU[0] + 127 * KS_YOU, YOU[1] - 110 * KS_YOU];
function inkLevel(t) {
  const f0 = 0.42, f1 = 0.13;
  if (t < TK.shots) return f0;
  if (t < TK.dive + 0.25) { const k = clamp(Math.floor((t - TK.shots) / TK.every) + 1, 0, TK.n); return lerp(f0, f1, k / TK.n); }
  return lerp(f1, 1, M.ease.inOutSine(u01(t, TK.dive + 0.25, TK.full)));
}
function sceneTank(g, t) {
  const dip = M.ease.inOutSine(u01(t, TK.dive, TK.dive + 0.3)) * (1 - M.ease.inOutSine(u01(t, TK.out, TK.out + 0.3)));
  const cam = F.camera("a1", t, { z: 2.0 + 0.04 * dip, fx: 1440, fy: 640 - 24 * dip, drift: 2 });
  cam.draw(g);
  // your ink around your feet
  M.inkSplat(g, YOU[0] + 30, YOU[1] - 6, 300, C.ally, { seed: 101, squash: 0.2, drops: 6 });
  // shots
  for (let k = 0; k < TK.n; k++) {
    const t0 = TK.shots + k * TK.every, R = M.rand(200 + k), tx = AIM[0] + (R() - 0.5) * 60, ty = AIM[1] + (R() - 0.5) * 40;
    M.shot(g, HAND[0], HAND[1], tx, ty, u01(t, t0, t0 + 0.14), C.ally, { width: 13 });
    if (t >= t0 + 0.14) M.inkSplat(g, tx, ty, 16, C.ally, { seed: 210 + k, grow: K.land(t - t0 - 0.14, K.Presets.Dot, 1).s, drops: 3, squash: 0.6 });
  }
  // you: kid, then a squid in your ink while refilling, then kid again
  const inSquid = t >= TK.dive + 0.12 && t < TK.out;
  const firing = t >= TK.shots - 0.15 && t < TK.shots + TK.n * TK.every + 0.25;
  if (!inSquid) {
    const pu = t >= TK.out ? u01(t, TK.out, TK.out + 0.2) : 1;
    const du = u01(t, TK.dive, TK.dive + 0.12);
    const recoil = firing ? 0.06 * Math.abs(Math.sin((t - TK.shots) * Math.PI / TK.every)) : 0;
    F.kid(g, YOU[0], YOU[1], KS_YOU, C.ally, { armR: firing ? [1.35 - recoil, 0.2] : [0.15, 0.1], squashY: t >= TK.out ? lerp(0.35, 1, M.ease.outBack(pu, 2)) : 1 - 0.85 * M.ease.inCubic(du), alpha: t >= TK.out ? 1 : 1 - du * 0.6 });
  } else {
    const bob = Math.sin(t * 6) * 3;
    g.save(); g.beginPath(); g.rect(0, 0, W, YOU[1] + 2); g.clip(); F.squid(g, YOU[0], YOU[1] - 14 + bob, 2.4, C.ally, { rot: -0.15 }); g.restore();
    g.save(); g.beginPath(); g.ellipse(YOU[0], YOU[1] - 2, 110, 18, 0, 0, Math.PI * 2); g.fillStyle = M.hexA(C.ally, 0.9); g.fill(); g.restore();
    // refilling: bubbles rising out of your ink
    const R = M.rand(17);
    for (let i = 0; i < 30; i++) { const tb = TK.dive + 0.2 + i * 0.06, dt = t - tb; if (dt < 0 || dt > 0.7 || tb > TK.full) continue; M.ring(g, YOU[0] + (R() - 0.5) * 220, YOU[1] - 10 - dt * 160, 5 + R() * 6, { lw: 2.5, color: "#fff1dc", alpha: 0.8 * (1 - dt / 0.7) }); }
  }
  for (const s of [TK.dive, TK.out]) { M.burst(g, t, s, YOU[0], YOU[1] - 10, { n: 16, speed: 430, life: 0.5, size: 10, color: C.ally, seed: 120 + s, gravity: 1500, spread: Math.PI * 0.8 }); F.ripples(g, t, s, YOU[0], YOU[1], { n: 2, dur: 0.6, r0: 30, r1: 220, sq: 0.22, color: "#ffd9a8", lw: 6 }); }
  // the crosshair (live look): dims in squid form; the arc shows the tank
  F.inkCrosshair(g, CROSS[0], CROSS[1], { fill: inkLevel(t), dim: inSquid ? 1 : 0 });
  // what the arc is
  const ca = u01(t, T.tank + 0.3, T.tank + 0.6) * (1 - u01(t, T.pad - 0.5, T.pad - 0.25));
  if (ca > 0) {
    const lab = t < TK.low ? "your ink tank" : t < TK.dive ? "ink low" : t < TK.full ? "refilling" : "full";
    const col = t >= TK.low && t < TK.dive ? "#ffd27a" : "#ffffff";
    g.save(); g.globalAlpha = ca; g.strokeStyle = "rgba(255,255,255,0.9)"; g.lineWidth = 3; g.beginPath(); g.moveTo(CROSS[0] + 128, CROSS[1] - 20); g.lineTo(CROSS[0] + 200, CROSS[1] - 70); g.lineTo(CROSS[0] + 230, CROSS[1] - 70); g.stroke();
    M.text(g, lab, CROSS[0] + 240, CROSS[1] - 70, { size: 32, align: "left", stroke: 7, color: col }); g.restore();
  }
  F.keyHint(g, t, "SHIFT", t < TK.out - 0.05 ? (t < TK.dive - 0.05 ? "fire, then squid" : "hold: squid") : "release: kid", [TK.dive, TK.out], { a: u01(t, T.tank + 0.2, T.tank + 0.5), wide: true });
}

// ======================================================================================================
// D. Jump pad (world.js pad look): walk on, launch, a high arc, land
// ======================================================================================================
const PAD = [1180, 612], LANDP = [1480, 600], KID0 = [1300, 560];
function sceneJumpPad(g, t) {
  const cam = F.camera("a1", t, { z: 1.55, fx: 1240, fy: 300, drift: 3, shake: [{ t0: JP.launch, amp: 6, dur: 0.3 }, { t0: JP.land, amp: 7, dur: 0.3 }] });
  cam.draw(g);
  const z = cam.z, P = cam.p;
  const [px, py] = P(...PAD); const prx = 80 * z, pry = prx * 0.24;
  const [lx, ly] = P(...LANDP);
  const HPK = 360;
  const arcPt = (u) => { const gx = lerp(PAD[0], LANDP[0], u), gy = lerp(PAD[1], LANDP[1], u); const [sx, sy] = P(gx, gy); return [sx, sy - HPK * z * 4 * u * (1 - u), gy]; };
  const charge = u01(t, JP.launch - 0.25, JP.launch) * (1 - u01(t, JP.launch, JP.launch + 0.1));
  jumpPad(g, t, px, py, prx, pry, charge);
  if (t >= JP.launch) {
    M.burst(g, t, JP.launch, px, py - 6, { n: 22, speed: 620, life: 0.6, size: 9, color: C.ally, seed: 131, gravity: 1300, spread: Math.PI * 0.5 });
    F.ripples(g, t, JP.launch, px, py, { n: 2, dur: 0.5, r0: prx * 0.6, r1: prx * 2, sq: 0.24, color: "#ffffff", lw: 5 });
  }
  if (t >= JP.land) {
    M.burst(g, t, JP.land, lx, ly - 4, { n: 18, speed: 460, life: 0.55, size: 9, color: C.ally, seed: 141, gravity: 1500, spread: Math.PI * 0.9 });
    F.ripples(g, t, JP.land, lx, ly + 2, { n: 2, dur: 0.55, r0: 30, r1: 170, sq: 0.27, color: "#ffffff", lw: 6 });
  }
  let kx, ky, gyNow, pose = { ...F.REST };
  if (t < JP.walk0) { [kx, ky] = P(...KID0); gyNow = KID0[1]; }
  else if (t < JP.walk1) { const u = M.ease.inOutSine(u01(t, JP.walk0, JP.walk1)); gyNow = lerp(KID0[1], PAD[1], u); [kx, ky] = P(lerp(KID0[0], PAD[0], u), gyNow); pose = F.walkPose((t - JP.walk0) * Math.PI / 0.2, 0.8); }
  else if (t < JP.launch) { [kx, ky] = [px, py - pry * 0.2]; gyNow = PAD[1]; pose = { squashY: 1 - 0.14 * charge }; }
  else if (t < JP.land) { const u = u01(t, JP.launch, JP.land); const r = arcPt(u); kx = r[0]; ky = r[1]; gyNow = r[2]; pose = { armL: [2.5, 0.3], armR: [2.5, 0.3], legL: 12, legR: 12, shadow: 0 }; }
  else { [kx, ky] = [lx, ly]; gyNow = LANDP[1]; pose = { squashY: 1 - 0.2 * Math.sin(Math.PI * u01(t, JP.land, JP.land + 0.25)) }; }
  F.kid(g, kx, ky, F.kidScale(gyNow, z), C.ally, pose);
  if (t > JP.launch && t < JP.land) { // the dotted path it flew
    for (let i = 1; i < 30; i++) { const u = i / 30; if (u > u01(t, JP.launch, JP.land)) break; const [ax, ay] = arcPt(u); M.dot(g, ax, ay - 60, 4, "#ffffff", 0.45); }
  }
  M.text(g, "40 studs up", lerp(px, lx, 0.5) + 110, P(...PAD)[1] - HPK * z - 30, { size: 30, stroke: 7, alpha: u01(t, JP.launch + 0.4, JP.launch + 0.7) * (1 - u01(t, JP.land + 0.6, JP.land + 0.9)) });
}
function jumpPad(g, t, x, y, rx, ry, charge = 0) {
  g.save();
  g.beginPath(); g.ellipse(x, y + ry * 0.35, rx * 1.06, ry * 1.12, 0, 0, Math.PI * 2); g.fillStyle = "rgba(10,12,28,0.45)"; g.fill();
  g.beginPath(); g.ellipse(x, y + ry * 0.18, rx, ry, 0, 0, Math.PI * 2); g.fillStyle = "#8f98ab"; g.fill();
  g.beginPath(); g.ellipse(x, y, rx, ry, 0, 0, Math.PI * 2); g.fillStyle = "#dfe5ee"; g.fill();
  g.beginPath(); g.ellipse(x, y, rx * 0.8, ry * 0.8, 0, 0, Math.PI * 2); g.fillStyle = "#23273f"; g.fill();
  const gl = 0.55 + 0.25 * Math.sin(t * 3) + charge * 0.6;
  g.beginPath(); g.ellipse(x, y, rx * 0.55, ry * 0.55, 0, 0, Math.PI * 2); g.lineWidth = 5; g.strokeStyle = M.hexA(C.gold, clamp(gl, 0, 1)); g.stroke();
  g.beginPath(); g.ellipse(x, y, rx * 0.28, ry * 0.28, 0, 0, Math.PI * 2); g.fillStyle = M.hexA(C.gold, clamp(gl, 0, 1)); g.fill();
  g.restore();
}

// ======================================================================================================
// E. Falling into the sea (a drawn shore, as the tester plan's sea panel)
// ======================================================================================================
const SEA = { x: 760, y: 210, k: 1.25, w: 880, h: 540, hz: 200, entry: [524, 470] };
function sceneWater(g, t) {
  const cam = F.camera("a1", t, { z: 1.08, drift: 4 }); cam.draw(g, { blur: 12, dark: 0.55 });
  g.save(); g.translate(SEA.x, SEA.y); g.scale(SEA.k, SEA.k);
  const PW = SEA.w, PH = SEA.h, HZN = SEA.hz;
  g.save(); g.shadowColor = "rgba(0,0,0,0.5)"; g.shadowBlur = 30; M.rrect(g, 0, 0, PW, PH, 24); g.fillStyle = "#000"; g.fill(); g.restore();
  M.rrect(g, 0, 0, PW, PH, 24); g.save(); g.clip();
  let lg = g.createLinearGradient(0, 0, 0, HZN); lg.addColorStop(0, "#4f9fe3"); lg.addColorStop(1, "#bfe3f6"); g.fillStyle = lg; g.fillRect(0, 0, PW, HZN);
  lg = g.createLinearGradient(0, HZN, 0, PH); lg.addColorStop(0, "#5cc6d3"); lg.addColorStop(0.35, "#2a95b0"); lg.addColorStop(1, "#0b4f6e"); g.fillStyle = lg; g.fillRect(0, HZN, PW, PH - HZN);
  g.fillStyle = "#dfe6ef"; g.fillRect(560, HZN - 46, 240, 46); g.fillStyle = "#c6cfdc"; g.fillRect(800, HZN - 30, 80, 30);
  g.save(); g.strokeStyle = "rgba(255,255,255,0.22)"; g.lineCap = "round";
  for (let k = 0; k < 9; k++) {
    const yy = HZN + 10 + Math.pow(k / 8, 1.5) * (PH - HZN - 20), amp = 1.5 + k * 1.2, ph = t * (0.6 + k * 0.1) + k * 1.7;
    g.lineWidth = 1.5 + k * 0.4; g.beginPath();
    for (let xx = 0; xx <= PW; xx += 16) { const yv = yy + Math.sin(xx * (0.03 - k * 0.0022) + ph) * amp; xx ? g.lineTo(xx, yv) : g.moveTo(xx, yv); }
    g.stroke();
  }
  g.restore();
  // the stage edge
  g.beginPath(); g.moveTo(0, 300); g.lineTo(340, 300); g.lineTo(372, 362); g.lineTo(0, 362); g.closePath(); g.fillStyle = "#e6ebf2"; g.fill();
  g.save(); g.clip(); M.inkSplat(g, 120, 330, 70, C.ally, { seed: 12, squash: 0.35, drops: 4, gloss: false }); M.inkSplat(g, 290, 318, 40, C.enemy, { seed: 14, squash: 0.35, drops: 2, gloss: false }); g.restore();
  g.beginPath(); g.moveTo(0, 362); g.lineTo(372, 362); g.lineTo(372, 452); g.lineTo(0, 452); g.closePath(); g.fillStyle = "#aeb8c8"; g.fill();
  g.strokeStyle = "rgba(255,255,255,0.75)"; g.lineWidth = 4; g.beginPath(); g.moveTo(0, 452); for (let xx = 0; xx <= 380; xx += 20) g.lineTo(xx, 452 + Math.sin(xx * 0.08 + t * 3) * 2.5); g.stroke();
  // the kid walks to the edge, steps off, drops into the sea
  const [ex, ey] = SEA.entry; const s = 0.5;
  if (t < WA.plunge + 0.02) {
    let x, y, pose;
    if (t < WA.walk0) { x = 120; y = 335; pose = { ...F.REST }; }
    else if (t < WA.edge) { const u = u01(t, WA.walk0, WA.edge); x = lerp(120, 352, u); y = 335; pose = F.walkPose((t - WA.walk0) * Math.PI / 0.17, 1); }
    else { const u = u01(t, WA.edge, WA.plunge); x = lerp(352, ex, u); y = 335 + (ey + 30 - 335) * u * u; pose = { armL: [2.4, 0.3], armR: [2.4, 0.3], legL: 6, legR: 6, shadow: 0, lean: 0.25 * u }; }
    g.save(); if (t > WA.edge + 0.2) { g.beginPath(); g.rect(0, 0, PW, ey + 2); g.clip(); }
    F.kid(g, x, y, s, C.ally, { ...pose, shadow: t < WA.edge ? 1 : 0 }); g.restore();
  }
  if (t >= WA.plunge) {
    const dt = t - WA.plunge;
    for (let k = 0; k < 3; k++) { const u = (dt - k * 0.22) / 1.4; if (u < 0 || u > 1) continue; const rx = 30 + 300 * M.ease.outCubic(u); g.save(); g.globalAlpha = (1 - u) * 0.95; g.beginPath(); g.ellipse(ex, ey + 4, rx, rx * 0.2, 0, 0, Math.PI * 2); g.lineWidth = 7 * (1 - u) + 1.5; g.strokeStyle = "#f4fbff"; g.stroke(); g.restore(); }
    const fa = 0.9 * (1 - u01(dt, 0.5, 2.2));
    if (fa > 0) { g.save(); g.globalAlpha = fa; M.blobPath(g, ex, ey + 4, 70 * M.ease.outCubic(clamp(dt / 0.25, 0, 1)), { seed: 21, squash: 0.24, spike: 0.2, lumps: 11 }); g.fillStyle = "#f4fbff"; g.fill(); g.restore(); }
    M.burst(g, t, WA.plunge, ex, ey - 20, { n: 30, speed: 560, life: 0.95, size: 8, color: "#f2fbff", seed: 11, gravity: 1500, spread: 1.6 });
    M.burst(g, t, WA.plunge + 0.02, ex, ey - 10, { n: 12, speed: 380, life: 0.7, size: 9, color: C.ally, seed: 19, gravity: 1500, spread: 1.8 });
  }
  g.restore();
  M.rrect(g, 0, 0, PW, PH, 24); g.lineWidth = 3; g.strokeStyle = "rgba(255,255,255,0.4)"; g.stroke();
  g.restore();
  F.chip(g, SEA.x + 4, SEA.y - 30, "drawn shore: the sea past the stage edge", { color: "rgba(12,14,30,0.82)", ink: "#fff", size: 22, alpha: u01(t, T.water, T.water + 0.3) });
}

// ======================================================================================================
// F. Optional: the low-health heartbeat (live HP bar, its own low pulse), then quiet map ambience
// ======================================================================================================
function beatPulse(t) {
  let p = 0;
  for (let k = 0; k < 4; k++) for (const b of HB.beats) { const tb = HB.t + k * HB.loop + b; if (tb > HB.t + HB.len) continue; const dt = t - tb; if (dt >= 0 && dt < 0.3) p = Math.max(p, 1 - dt / 0.3); }
  return p;
}
function sceneHp(g, t) {
  const cam = F.camera("a1", t, { z: 1.06, drift: 6 }); cam.draw(g);
  const p = beatPulse(t);
  F.hpBar(g, 34, 200, { pulse: p });
  const a = u01(t, T.hp + 0.2, T.hp + 0.5);
  if (a > 0) { g.save(); g.globalAlpha = a; g.strokeStyle = "rgba(255,255,255,0.9)"; g.lineWidth = 3; g.beginPath(); g.moveTo(426, 996); g.lineTo(470, 996); g.stroke();
    M.text(g, "34 / 200 HP: under 20 %", 480, 997, { size: 30, align: "left", stroke: 7 }); g.restore(); }
}
function sceneAmb(g, t) {
  const u = M.ease.inOutSine(u01(t, T.amb, T.end));
  const cam = F.camera("a2", t, { z: 1.25, fx: lerp(700, 1300, u), fy: 500, drift: 2 }); cam.draw(g);
  const a = u01(t, T.amb + 0.4, T.amb + 0.8) * (1 - u01(t, T.end - 0.6, T.end - 0.2));
  M.text(g, "no fight nearby: just the map", 1300, 300, { size: 32, stroke: 8, alpha: a * 0.95 });
}

// ======================================================================================================
const DRAW = [sceneFoot, sceneSquid, sceneTank, sceneJumpPad, sceneWater, (g, t) => (t < T.amb ? sceneHp(g, t) : sceneAmb(g, t))];
M.scene("sfx_movement", DUR, (t, g) => {
  let i = S.seg(t, SCENES); if (i < 0) i = t < T.foot ? 0 : SCENES.length - 1;
  DRAW[i](g, t);
  F.dips(g, t, CUTS);
  const sc = SCENES[i];
  S.header(g, t, { badge: sc.badge, title: sc.title, sub: sc.sub, chapters: CHAPTERS, at: i, t0: sc.a });
  S.feed(g, t, CUES, t >= T.hp - 0.3 && t < T.amb ? { bottom: 950 } : {});
  M.titleCard(g, t, { cat: "SFX", title: "Squid form and movement", sub: "Footsteps, squid, ink tank, pads, water: the sound of each moment", dur: 2.0 });
}, { cues: CUES });
