// "world" mock-up video: Ink and the world. Items: V2 enemy ink at your feet, V8 fresh-ink glint, V5 jump pads,
// V7 water splash, V6 + S19 base force fields, V12 team spawn pads. Placeholder art over real in-game stills,
// placeholder sound (tools/sfx.py + tools/sfx_world.py). Every frame is a pure function of t.
import * as M from "../mk.js";
import * as F from "./wfx.js";
const K = M.K, C = M.C, W = M.W, H = M.H;

M.boot({ art: { a: "../art/bg_arena1.jpg", b: "../art/bg_arena2.jpg", t1: "../art/bg_tp1.jpg", t2: "../art/bg_tp2.jpg", sp: "../art/bg_spawn.jpg" } });

// segment starts (s)
const T = { v2: 0, v8: 9.6, v5: 15.0, v7: 21.8, v6: 28.4, v12: 36.2, end: 42.4 };
const DUR = 45.0;
const CUTS = [T.v8, T.v5, T.v7, T.v6, T.v12, T.end];

const CAPS = [
  { a: 2.7, b: 9.35, id: "V2", cat: "VFX", title: "Enemy ink at your feet", line: "Steam puffs, hissing bubbles and sticky strands where you stand", side: "left" },
  { a: 9.8, b: 14.75, id: "V8", cat: "VFX", title: "Fresh ink glint", line: "A new splat flashes a short white glint that fades in about 1 s", side: "left" },
  { a: 15.2, b: 21.55, id: "V5", cat: "VFX", title: "Jump pads", line: "Idle shimmer, an ink geyser launch, and a ring where you will land", side: "right" },
  { a: 22.0, b: 28.15, id: "V7", cat: "VFX", title: "Water splash", line: "Falling into the sea makes a white water column + ring, not goo", side: "left" },
  { a: 28.6, b: 35.95, id: "V6/S19", cat: "VFX", title: "Base force fields", line: "Panels in each team's ink; shots ripple, enemies get zapped + told", side: "right" },
  { a: 36.4, b: 42.15, id: "V12", cat: "VFX", title: "Team spawn pads", line: "A ring in your team ink; respawns bubble up and splash", side: "left" },
];

// sound tag stack in the top-right corner (row i)
const tag = (g, t, t0, name, row = 0, until) => M.soundTag(g, t, t0, name, { y: 70 + row * 74, dur: until ? until - t0 : 1.1 });
const TAG_X = 40, TAG_Y = 112;

// ======================================================================================================
// V2 Enemy ink at your feet (bg_spawn: the player's feet are already in a blue puddle)
// ======================================================================================================
const V2 = { border: 2.9, plan: 5.0 };
const V2_STRANDS = [ // shoe point -> ground point (source px), phase
  [717, 998, 690, 1038, 0.0],
  [742, 1018, 728, 1056, 0.45],
  [790, 1040, 786, 1066, 0.75],
  [826, 1044, 842, 1068, 0.2],
  [849, 1014, 884, 1046, 0.6],
];
// puddle zones around (not on) the shoes, for the hissing bubbles
const V2_ZONES = [[650, 712, 1020, 1050], [856, 915, 1030, 1058], [700, 860, 1058, 1074]];
const LOUPE = { x: 540, y: 470, r: 255, z: 3.6, fx: 785, fy: 1000 };
function segV2(g, t) {
  const cam = F.camera("sp", t, { z: 1.6, fx: 700, fy: 860, drift: 3 });
  cam.draw(g);
  const z = cam.z, P = cam.p;
  v2World(g, t, P, z, 1);
  // the existing screen-edge border (your own screen)
  const bA = M.u01(t, V2.border, V2.border + 0.3) * (0.6 + 0.08 * Math.sin(t * 4.2));
  F.edgeBorder(g, C.ally, bA, 140);
  // close-up of the feet
  const la = M.u01(t, 2.75, 3.1);
  if (la > 0) {
    const k = M.ease.outBack(la, 1.4), L = LOUPE, r = L.r * k;
    const [fx, fy] = P(L.fx, L.fy + 8);
    g.save(); g.globalAlpha = la;
    // ring around the feet + leader to the loupe
    M.ring(g, fx, fy, 112, { lw: 6, color: "#ffffff", alpha: 0.9 });
    const ang = Math.atan2(fy - L.y, fx - L.x);
    g.strokeStyle = "rgba(255,255,255,0.9)"; g.lineWidth = 5; g.beginPath(); g.moveTo(L.x + Math.cos(ang) * r, L.y + Math.sin(ang) * r); g.lineTo(fx - Math.cos(ang) * 112, fy - Math.sin(ang) * 112); g.stroke();
    // the close-up (drawn): your boots in the enemy puddle
    g.save(); g.beginPath(); g.arc(L.x, L.y, r, 0, Math.PI * 2); g.clip();
    g.translate(L.x, L.y); g.scale(k, k);
    feetCloseup(g, t, t >= V2.plan);
    g.restore();
    g.beginPath(); g.arc(L.x, L.y, r, 0, Math.PI * 2); g.lineWidth = 14; g.strokeStyle = "rgba(12,14,30,0.85)"; g.stroke(); g.lineWidth = 7; g.strokeStyle = "#ffffff"; g.stroke();
    g.restore();
    F.stateChipSmall(g, L.x, L.y - r - 2, "CLOSE-UP: YOUR FEET", la);
    if (t >= V2.plan) {
      const ca = M.u01(t, V2.plan + 0.5, V2.plan + 0.9) * (1 - M.u01(t, T.v8 - 0.5, T.v8 - 0.2));
      F.callout(g, "steam puffs", 262, 300, L.x - 120, L.y - 110, { alpha: ca, align: "right" });
      F.callout(g, "sticky strands", 262, 500, L.x - 105, L.y + 62, { alpha: ca, align: "right" });
      F.callout(g, "hissing bubbles", 262, 660, L.x - 150, L.y + 150, { alpha: ca, align: "right" });
    }
  }
  // TODAY / PLANNED
  if (t < V2.plan) F.stateTag(g, TAG_X, TAG_Y, "TODAY", "Only the orange edge border on your screen", { alpha: M.u01(t, 2.75, 3.0) });
  else F.stateTag(g, TAG_X, TAG_Y, "PLANNED", "+ steam, hissing bubbles, sticky strands at the feet", { alpha: M.u01(t, V2.plan, V2.plan + 0.2) });
  tag(g, t, V2.border, "enemy_ink_step", 0);
  tag(g, t, V2.plan, "enemy_ink_step", 0);
  tag(g, t, V2.plan + 0.15, "world_hiss (loop)", 1, T.v8 - 0.3);
}
// ---- the drawn close-up inside the loupe (origin = loupe centre, radius ~255) ----
const BOOTS = [{ x: -78, y: 64, ph: 0.0 }, { x: 82, y: 92, ph: 0.5 }];
const bootLift = (t, b) => { const u = (((t - 2.6) / 1.6 + b.ph) % 1 + 1) % 1; return { u, h: u < 0.5 ? 74 * Math.sin(Math.PI * u / 0.5) : 0 }; };
function feetCloseup(g, t, planned) {
  // floor + enemy puddle
  let lg = g.createLinearGradient(0, -260, 0, 260); lg.addColorStop(0, "#2c3156"); lg.addColorStop(1, "#191c36"); g.fillStyle = lg; g.fillRect(-300, -300, 600, 600);
  M.inkSplat(g, 0, 110, 240, C.enemy, { seed: 17, squash: 0.5, drops: 0 });
  M.inkSplat(g, -170, -40, 70, C.enemy, { seed: 19, squash: 0.5, drops: 2 });
  const R0 = M.rand(5); for (let i = 0; i < 5; i++) M.dot(g, -150 + R0() * 300, 150 + R0() * 60, 6 + R0() * 6, "rgba(255,255,255,0.25)");
  // bubbles (behind the boots)
  if (planned) closeBubbles(g, t);
  for (const b of BOOTS) {
    const { u, h } = bootLift(t, b);
    // shadow on the puddle
    g.save(); g.globalAlpha = 0.5 * (1 - h / 60); g.beginPath(); g.ellipse(b.x, b.y + 8, 66 - h * 0.5, 16 - h * 0.15, 0, 0, Math.PI * 2); g.fillStyle = C.enemyDeep; g.fill(); g.restore();
    // sticky strands from the sole to the puddle while the boot lifts
    if (planned && h > 1) {
      const snap = M.u01(u, 0.36, 0.46);
      for (let k = 0; k < 5; k++) {
        const sx = b.x - 48 + k * 24, sy = b.y - h, gx = b.x - 56 + k * 28 + (k - 2) * 6, gy = b.y + 8;
        const w = 9 + (k % 2) * 4, sag = 4 + k;
        F.strand(g, sx, sy, gx, gy, w + 4, C.enemyDeep, { sag, snap });
        F.strand(g, sx, sy, gx, gy, w, C.enemy, { sag, snap });
        F.strand(g, sx - 2, sy, gx - 2, gy, 2.5, "rgba(255,255,255,0.6)", { sag, snap });
      }
    }
    boot(g, b.x, b.y - h, planned);
  }
  if (planned) closeSteam(g, t);
}
function boot(g, x, y, planned) {
  // pant leg up out of the frame + boot (seen from behind)
  M.rrect(g, x - 50, y - 330, 100, 290, 12); g.fillStyle = "#eef0f6"; g.fill();
  M.rrect(g, x - 50, y - 330, 26, 290, 10); g.fillStyle = "rgba(0,0,0,0.08)"; g.fill();
  M.rrect(g, x - 62, y - 66, 124, 66, 18); g.fillStyle = "#23252f"; g.fill();
  M.rrect(g, x - 56, y - 62, 112, 14, 7); g.fillStyle = "rgba(255,255,255,0.18)"; g.fill();
  M.rrect(g, x - 62, y - 12, 124, 12, 6); g.fillStyle = "#101118"; g.fill();
  if (planned) { // goo creeping up the boot edges
    g.save(); g.globalAlpha = 0.95; for (const [dx, r] of [[-56, 13], [-20, 9], [30, 11], [58, 12]]) M.dot(g, x + dx, y - 6, r, C.enemy); g.restore();
  }
}
function closeBubbles(g, t) {
  const R = M.rand(303); const rate = 7;
  for (let i = 0; i < 36; i++) {
    const tb = V2.plan + i / rate + R() * 0.1, side = R() < 0.5 ? -1 : 1; const x = side * (130 + R() * 90), y = 120 + R() * 90, r = 14 + R() * 13, grow = 0.3 + R() * 0.3;
    const dt = t - tb; if (dt < 0 || dt > grow + 0.3) continue;
    if (dt < grow) {
      const rr = r * M.ease.outCubic(dt / grow);
      g.save(); g.beginPath(); g.arc(x, y - rr * 0.5, rr, 0, Math.PI * 2); g.fillStyle = "rgba(92,128,255,0.92)"; g.fill(); g.lineWidth = 3; g.strokeStyle = "rgba(225,235,255,0.95)"; g.stroke(); g.restore();
      M.dot(g, x - rr * 0.35, y - rr * 0.9, rr * 0.25, "#fff", 0.95);
    } else {
      const u = (dt - grow) / 0.3;
      M.ring(g, x, y - r * 0.5, r * (1 + u * 1.6), { lw: 4 * (1 - u) + 1, color: "#e4ecff", alpha: 1 - u });
      for (let k = 0; k < 3; k++) { const a = -Math.PI / 2 + (k - 1) * 0.8; M.dot(g, x + Math.cos(a) * r * (1 + u * 2.6), y - r * 0.5 + Math.sin(a) * r * (1 + u * 2.6) + u * u * 30, 4, C.enemy, 1 - u); }
    }
  }
}
function closeSteam(g, t) {
  const R = M.rand(707); const rate = 9;
  for (let i = 0; i < 50; i++) {
    const tb = V2.plan + i / rate; const x0 = (R() < 0.5 ? -1 : 1) * (60 + R() * 140), y0 = 70 + R() * 70, vy = 120 + R() * 80, life = 1.3 + R() * 0.7, r0 = 24 + R() * 10, r1 = 70 + R() * 35, ph = R() * 6;
    const dt = t - tb; if (dt < 0 || dt > life) continue;
    const u = dt / life; const x = x0 + Math.sin(ph + dt * 2) * 18, y = y0 - vy * dt;
    F.puff(g, x, y, M.lerp(r0, r1, u), 0.85 * Math.min(1, u / 0.12) * Math.pow(1 - u, 1.1), "250,252,255");
  }
}
// everything at the feet, drawn through a mapping P (main view or the loupe); ps scales the steam puffs
function v2World(g, t, P, z, ps) {
  for (const [x, y, r, seed] of [[666, 1036, 34, 3], [892, 1048, 30, 8], [770, 1072, 44, 5]]) {
    const [px, py] = P(x, y); M.inkSplat(g, px, py, r * z, C.enemy, { seed, squash: 0.32, drops: 3 });
  }
  if (t < V2.plan) return;
  const a = M.u01(t, V2.plan, V2.plan + 0.35);
  v2Strands(g, t, P, z, a);
  v2Bubbles(g, t, P, z);
  v2Steam(g, t, P, z, ps);
}
function v2Steam(g, t, P, z, ps = 1) {
  const R = M.rand(77); const rate = 11;
  for (let i = 0; i < 60; i++) {
    const tb = V2.plan + i / rate; const x0 = 680 + R() * 210, y0 = 1000 + R() * 45, vy = 60 + R() * 55, life = 1.3 + R() * 0.8;
    const r0 = 10 + R() * 8, r1 = 34 + R() * 26, ph = R() * 6, sway = 10 + R() * 14;
    const dt = t - tb; if (dt < 0 || dt > life) continue;
    const u = dt / life; const x = x0 + Math.sin(ph + dt * 2.2) * sway + (x0 - 780) * 0.35 * u, y = y0 - vy * dt;
    const a = 0.62 * Math.min(1, u / 0.15) * Math.pow(1 - u, 1.3);
    const [px, py] = P(x, y); F.puff(g, px, py, M.lerp(r0, r1, u) * z * ps, a);
  }
}
function v2Bubbles(g, t, P, z) {
  const R = M.rand(91); const rate = 8;
  for (let i = 0; i < 40; i++) {
    const zi = V2_ZONES[Math.floor(R() * V2_ZONES.length)];
    const tb = V2.plan + 0.1 + i / rate + R() * 0.1; const x = M.lerp(zi[0], zi[1], R()), y = M.lerp(zi[2], zi[3], R()), r = 5 + R() * 6, grow = 0.25 + R() * 0.3;
    const dt = t - tb; if (dt < 0 || dt > grow + 0.3) continue;
    const [px, py] = P(x, y);
    if (dt < grow) {
      const rr = r * M.ease.outCubic(dt / grow) * z;
      g.save(); g.beginPath(); g.arc(px, py - rr * 0.4, rr, 0, Math.PI * 2); g.fillStyle = "rgba(96,132,255,0.9)"; g.fill();
      g.lineWidth = 2; g.strokeStyle = "rgba(225,235,255,0.95)"; g.stroke(); g.restore();
      M.dot(g, px - rr * 0.35, py - rr * 0.8, rr * 0.25, "#fff", 0.9);
    } else {
      const u = (dt - grow) / 0.3;
      M.ring(g, px, py - r * z * 0.4, r * z * (1 + u * 1.5), { lw: 3 * (1 - u) + 1, color: "#e4ecff", alpha: 1 - u });
      for (let k = 0; k < 3; k++) { const ang = -Math.PI / 2 + (k - 1) * 0.8; M.dot(g, px + Math.cos(ang) * r * z * (1 + u * 2.4), py - r * z * 0.4 + Math.sin(ang) * r * z * (1 + u * 2.4) + u * u * 20, 3, C.enemy, 1 - u); }
    }
  }
}
function v2Strands(g, t, P, z, a) {
  V2_STRANDS.forEach(([x0, y0, x1, y1, ph], i) => {
    const per = 1.25 + i * 0.13; const u = (((t - V2.plan) / per + ph) % 1 + 1) % 1;
    const ext = u < 0.78 ? M.ease.inOutSine(u / 0.78) : 1;
    const gx = x1 + (x1 - x0) * 0.5 * ext, gy = y1 + (y1 - y0) * 0.3 * ext;
    const snap = u < 0.78 ? 0 : M.u01(u, 0.78, 0.95);
    const al = a * M.clamp(u / 0.08, 0, 1) * (u > 0.95 ? 0 : 1);
    const [ax, ay] = P(x0, y0), [bx, by] = P(gx, gy);
    F.strand(g, ax, ay, bx, by, 8 * z, C.enemyDeep, { sag: 7 * z * ext, snap, alpha: al });
    F.strand(g, ax, ay, bx, by, 5 * z, C.enemy, { sag: 7 * z * ext, snap, alpha: al });
    F.strand(g, ax - 1.5, ay, bx - 1.5, by, 1.8 * z, "rgba(255,255,255,0.55)", { sag: 7 * z * ext, snap, alpha: al });
  });
}

// ======================================================================================================
// V8 Fresh ink glint (bg_arena1 zoomed on the floor to the right of the player)
// ======================================================================================================
const V8S = [
  { t: 10.5, x: 1180, y: 738, r: 50, seed: 21, glint: false },
  { t: 12.05, x: 1432, y: 772, r: 54, seed: 22, glint: true },
  { t: 12.65, x: 1288, y: 694, r: 44, seed: 23, glint: true },
  { t: 13.25, x: 1545, y: 862, r: 60, seed: 24, glint: true },
];
const GUN_A = [948, 684];
const V8_PLAN = 11.7;
function segV8(g, t) {
  const cam = F.camera("a", t, { z: 1.9, fx: 1300, fy: 720, drift: 2 });
  cam.draw(g);
  const z = cam.z, P = cam.p;
  for (const s of V8S) {
    const sq = 0.3 + (s.y - 690) / 1100;
    const [gx, gy] = P(...GUN_A), [sx, sy] = P(s.x, s.y);
    M.shot(g, gx, gy, sx, sy, M.u01(t, s.t - 0.16, s.t), C.ally, { width: 14 });
    if (t >= s.t) {
      const gr = K.land(t - s.t, K.Presets.Splat, 1).s;
      M.inkSplat(g, sx, sy, s.r * z, C.ally, { seed: s.seed, grow: gr, squash: sq, drops: 5 });
      if (s.glint) glint(g, t - s.t - 0.04, sx, sy, s.r * z * gr, sq, s.seed);
    }
  }
  const s1 = V8S[1], [g1x, g1y] = P(s1.x, s1.y);
  F.callout(g, "glint fades in about 1 s", g1x + 40, g1y - 170, g1x - 10, g1y - 30, { alpha: M.u01(t, s1.t + 0.1, s1.t + 0.3) * (1 - M.u01(t, s1.t + 1.6, s1.t + 1.9)) });
  if (t < V8_PLAN) F.stateTag(g, TAG_X, TAG_Y, "TODAY", "A fresh splat lands plain", { alpha: M.u01(t, T.v8 + 0.1, T.v8 + 0.35) });
  else F.stateTag(g, TAG_X, TAG_Y, "PLANNED", "Fresh splats flash a short white glint", { alpha: M.u01(t, V8_PLAN, V8_PLAN + 0.2) });
  tag(g, t, V8S[1].t + 0.04, "world_glint", 0);
}
function glint(g, dt, x, y, r, sq, seed) {
  if (dt < 0 || dt > 1.1) return;
  const fl = 1 - M.u01(dt, 0, 0.3);
  g.save(); M.blobPath(g, x, y, r, { seed, squash: sq }); g.clip();
  if (fl > 0) { g.fillStyle = `rgba(255,255,255,${0.45 * fl})`; g.fillRect(x - r * 2, y - r * 2, r * 4, r * 4); }
  const u = M.u01(dt, 0.02, 0.55);
  if (u > 0 && u < 1) {
    const bx = x - r * 1.4 + u * r * 2.8; const lg = g.createLinearGradient(bx - r * 0.3, 0, bx + r * 0.3, 0);
    lg.addColorStop(0, "rgba(255,255,255,0)"); lg.addColorStop(0.5, `rgba(255,255,255,${0.8 * (1 - u * 0.5)})`); lg.addColorStop(1, "rgba(255,255,255,0)");
    g.fillStyle = lg; g.fillRect(bx - r * 0.3, y - r * 2, r * 0.6, r * 4);
  }
  g.restore();
  const k = dt < 0.14 ? M.ease.outBack(dt / 0.14, 2) : 1 - M.ease.inCubic(M.u01(dt, 0.14, 1.0));
  const sx = x - r * 0.3, sy = y - r * sq * 0.5;
  M.glow(g, sx, sy, r * 0.7 * k, "#ffffff", 0.55 * k);
  F.sparkle(g, sx, sy, r * 0.45 * k, 1, "#fff", dt * 1.2);
  const k2 = dt < 0.24 ? M.clamp((dt - 0.1) / 0.14, 0, 1) : 1 - M.ease.inCubic(M.u01(dt, 0.24, 0.9));
  F.sparkle(g, x + r * 0.42, y - r * sq * 0.2, r * 0.3 * k2, 1, "#fff", -dt);
  const k3 = dt < 0.32 ? M.clamp((dt - 0.18) / 0.14, 0, 1) : 1 - M.ease.inCubic(M.u01(dt, 0.32, 1.0));
  F.sparkle(g, x + r * 0.05, y + r * sq * 0.45, r * 0.22 * k3, 1, "#fff", dt * 2);
}

// ======================================================================================================
// V5 Jump pads (bg_tp1, the far arena; the stand-in uses the pad)
// ======================================================================================================
const V5 = { walk0: 16.2, walk1: 16.9, arc: 17.0, launch: 17.7, land: 19.2 };
const PAD = [1180, 612], LANDP = [866, 562], KID0 = [1270, 552];
const HPK = 330; // arc apex height (source px)
const kidScaleA = (gy, z) => 0.002125 * (gy - 375) * z; // stand-in scale on the arena stills (5.2 studs tall)
function segV5(g, t) {
  const cam = F.camera("t1", t, { z: 1.55, fx: 1240, fy: 300, drift: 3, shake: [{ t0: V5.launch, amp: 7, dur: 0.35 }] });
  cam.draw(g);
  const z = cam.z, P = cam.p;
  const [px, py] = P(...PAD); const prx = 80 * z, pry = prx * 0.24;
  const [lx, ly] = P(...LANDP);
  const arcPt = (u) => { const gx = M.lerp(PAD[0], LANDP[0], u), gy = M.lerp(PAD[1], LANDP[1], u); const [sx, sy] = P(gx, gy); return [sx, sy - HPK * z * 4 * u * (1 - u), gy]; };
  // pad + idle shimmer
  const charge = M.u01(t, V5.launch - 0.25, V5.launch) * (1 - M.u01(t, V5.launch, V5.launch + 0.1));
  jumpPad(g, t, px, py, prx, pry, charge);
  const idleA = t < V5.launch ? 1 : M.u01(t, V5.launch + 0.9, V5.launch + 1.5) * 0.9 + 0.1;
  padShimmer(g, t, px, py, prx, pry, idleA);
  // landing arc + ring (appear while standing on the pad)
  const arcA = M.u01(t, V5.arc, V5.arc + 0.3) * (1 - M.u01(t, V5.land + 0.2, V5.land + 0.7));
  if (arcA > 0) {
    for (let i = 1; i < 34; i++) { const [ax, ay] = arcPt(i / 34); M.dot(g, ax, ay, 5.5, "#ffffff", 0.5 * arcA); }
    const cu = ((t - V5.arc) * 0.7) % 1; const [cx, cy] = arcPt(cu); M.dot(g, cx, cy, 8, "#ffffff", 0.85 * arcA);
    const pul = 1 + 0.06 * Math.sin(t * 7);
    g.save(); g.globalAlpha = arcA; g.beginPath(); g.ellipse(lx, ly, 66 * pul, 18 * pul, 0, 0, Math.PI * 2); g.fillStyle = M.hexA(C.ally, 0.22); g.fill();
    g.lineWidth = 6; g.strokeStyle = "rgba(255,255,255,0.9)"; g.stroke(); g.lineWidth = 3; g.strokeStyle = C.ally; g.beginPath(); g.ellipse(lx, ly, 46 * pul, 12 * pul, 0, 0, Math.PI * 2); g.stroke(); g.restore();
  }
  // landing splat
  if (t >= V5.land) {
    M.inkSplat(g, lx, ly, 52, C.ally, { seed: 31, grow: K.land(t - V5.land, K.Presets.Splat, 1).s, squash: 0.28, drops: 6 });
    const u = M.u01(t, V5.land, V5.land + 0.5);
    if (u < 1) { g.save(); g.globalAlpha = 1 - u; g.beginPath(); g.ellipse(lx, ly, 66 + 90 * M.ease.outCubic(u), (66 + 90 * M.ease.outCubic(u)) * 0.27, 0, 0, Math.PI * 2); g.lineWidth = 6 * (1 - u) + 2; g.strokeStyle = "#fff"; g.stroke(); g.restore(); }
  }
  // geyser
  const geA = 1 - M.u01(t, V5.launch + 0.5, V5.launch + 0.9);
  if (t >= V5.launch && geA > 0) {
    g.save(); g.globalAlpha = geA; g.beginPath(); g.ellipse(px, py, prx * 0.85, pry * 1.1, 0, 0, Math.PI * 2); g.fillStyle = C.ally; g.fill(); g.restore();
    M.glow(g, px, py - 60, 220, "#ffffff", 0.5 * (1 - M.u01(t, V5.launch, V5.launch + 0.3)));
  }
  F.geyser(g, t, V5.launch, px, py - 4, C.ally, 1);
  // the stand-in jumper
  let kx, ky, ks, sq = 0, gyNow;
  if (t < V5.walk0) { [kx, ky] = P(...KID0); gyNow = KID0[1]; }
  else if (t < V5.walk1) { const u = M.ease.inOutSine(M.u01(t, V5.walk0, V5.walk1)); gyNow = M.lerp(KID0[1], PAD[1], u); [kx, ky] = P(M.lerp(KID0[0], PAD[0], u), gyNow); ky -= Math.abs(Math.sin(t * 16)) * 5; }
  else if (t < V5.launch) { [kx, ky] = [px, py]; gyNow = PAD[1]; sq = 0.14 * charge; }
  else if (t < V5.land) { const u = M.u01(t, V5.launch, V5.land); const r = arcPt(u); kx = r[0]; ky = r[1]; gyNow = r[2]; sq = u < 0.4 ? -0.12 * (1 - u / 0.4) : 0; }
  else { [kx, ky] = [lx, ly]; gyNow = LANDP[1]; sq = 0.18 * Math.sin(Math.PI * M.u01(t, V5.land, V5.land + 0.25)); }
  ks = kidScaleA(gyNow, z);
  // speed streaks + rush (while rising fast)
  const fu = M.u01(t, V5.launch, V5.land);
  const streakA = t >= V5.launch && t < V5.land ? (1 - M.u01(fu, 0.25, 0.5)) : 0;
  if (streakA > 0) {
    const R = M.rand(17); g.save(); g.lineCap = "round";
    for (let i = 0; i < 12; i++) { const ox = (R() - 0.5) * 220 * ks / 0.78, len = 60 + R() * 70, sp = R(); const yy = ky - 260 * ks + (((t - V5.launch) * 1500 + sp * 400) % 420); g.globalAlpha = 0.75 * streakA; g.strokeStyle = "#fff"; g.lineWidth = 4 + R() * 3; g.beginPath(); g.moveTo(kx + ox, yy); g.lineTo(kx + ox, yy + len); g.stroke(); }
    for (let k = 0; k < 2; k++) { const rot = (t - V5.launch) * 9 + k * Math.PI; g.globalAlpha = 0.6 * streakA; g.strokeStyle = "#fff"; g.lineWidth = 5; g.beginPath(); g.ellipse(kx, ky - 70 * ks * (1.2 + k * 0.9), 70 * ks, 20 * ks, 0, rot, rot + 2.2); g.stroke(); }
    g.restore();
  }
  F.kid(g, kx, ky, ks, C.ally, { squash: sq });
  // callouts
  F.callout(g, "idle shimmer", px + 150, py - 190, px + 40, py - 70, { alpha: M.u01(t, 15.35, 15.6) * (1 - M.u01(t, 16.7, 16.95)) });
  F.callout(g, "landing arc + ring", lx - 130, ly - 150, lx - 20, ly - 22, { alpha: M.u01(t, V5.arc + 0.1, V5.arc + 0.35) * (1 - M.u01(t, V5.launch + 0.9, V5.launch + 1.15)) });
  F.callout(g, "ink geyser + speed streaks", px + 150, py - 470, px + 20, py - 330, { alpha: M.u01(t, V5.launch + 0.05, V5.launch + 0.25) * (1 - M.u01(t, V5.launch + 1.2, V5.launch + 1.45)) });
  tag(g, t, V5.launch, "jump_pad", 0);
}
function jumpPad(g, t, x, y, rx, ry, charge = 0) {
  g.save();
  g.beginPath(); g.ellipse(x, y + ry * 0.35, rx * 1.06, ry * 1.12, 0, 0, Math.PI * 2); g.fillStyle = "rgba(10,12,28,0.45)"; g.fill();     // shadow
  g.beginPath(); g.ellipse(x, y + ry * 0.18, rx, ry, 0, 0, Math.PI * 2); g.fillStyle = "#8f98ab"; g.fill();                                 // rim side
  g.beginPath(); g.ellipse(x, y, rx, ry, 0, 0, Math.PI * 2); g.fillStyle = "#dfe5ee"; g.fill();                                                // rim top
  g.beginPath(); g.ellipse(x, y, rx * 0.8, ry * 0.8, 0, 0, Math.PI * 2); g.fillStyle = "#23273f"; g.fill();                                   // inner
  const gl = 0.55 + 0.25 * Math.sin(t * 3) + charge * 0.6;
  g.beginPath(); g.ellipse(x, y, rx * 0.55, ry * 0.55, 0, 0, Math.PI * 2); g.lineWidth = 5; g.strokeStyle = M.hexA(C.gold, M.clamp(gl, 0, 1)); g.stroke();
  g.beginPath(); g.ellipse(x, y, rx * 0.28, ry * 0.28, 0, 0, Math.PI * 2); g.fillStyle = M.hexA(C.gold, M.clamp(gl, 0, 1)); g.fill();
  g.restore();
  M.glow(g, x, y - ry, rx * 0.9, C.gold, 0.18 + 0.1 * Math.sin(t * 3) + charge * 0.3);
}
function padShimmer(g, t, x, y, rx, ry, a) {
  if (a <= 0) return;
  g.save();
  for (let k = 0; k < 3; k++) {
    const u = ((t * 0.9 + k / 3) % 1); const yy = y - 130 * M.ease.outCubic(u); const s = 0.82 - 0.18 * u;
    g.globalAlpha = a * 0.85 * Math.sin(Math.PI * u);
    g.beginPath(); g.ellipse(x, yy, rx * s, ry * s, 0, 0, Math.PI * 2); g.lineWidth = 4; g.strokeStyle = "#d3fbff"; g.stroke();
  }
  g.restore();
  const R = M.rand(44);
  for (let i = 0; i < 7; i++) { const ox = (R() - 0.5) * rx * 1.4, oy = -20 - R() * 130, per = 0.9 + R() * 0.7, ph = R(); const u = ((t / per + ph) % 1); F.sparkle(g, x + ox, y + oy, 9 * Math.sin(Math.PI * u), a, "#f2feff", 0); }
}

// ======================================================================================================
// V7 Water splash (drawn sea edge, TODAY goo burst vs PLANNED water column)
// ======================================================================================================
const V7 = { left: 22.35, right: 24.85 };
const PW = 880, PH = 540, PY = 205, HZN = 200;
const ENTRY = 1.2, E = [524, 470];
function segV7(g, t) {
  M.bg(g, "t2", t, { blur: 12, dark: 0.55 });
  seaPanel(g, t, 60, PY, t - V7.left, false, t < V7.right - 0.1 ? 0 : 0.42);
  seaPanel(g, t, 980, PY, t - V7.right, true, t < V7.right - 0.1 ? 0.42 : 0);
  F.stateTag(g, 60, PY - 40, "TODAY", "The normal goo burst", { alpha: M.u01(t, T.v7 + 0.15, T.v7 + 0.4) });
  F.stateTag(g, 980, PY - 40, "PLANNED", "White water column + ring", { alpha: M.u01(t, T.v7 + 0.3, T.v7 + 0.55) });
  tag(g, t, V7.left + ENTRY, "death_splat (today)", 0, V7.left + ENTRY + 1.3);
  tag(g, t, V7.right + ENTRY, "world_splash", 0, V7.right + ENTRY + 1.5);
}
function seaPanel(g, t, x0, y0, tau, planned, dim) {
  g.save(); g.translate(x0, y0);
  M.rrect(g, 0, 0, PW, PH, 24); g.save(); g.clip();
  // sky + sea
  let lg = g.createLinearGradient(0, 0, 0, HZN); lg.addColorStop(0, "#4f9fe3"); lg.addColorStop(1, "#bfe3f6"); g.fillStyle = lg; g.fillRect(0, 0, PW, HZN);
  lg = g.createLinearGradient(0, HZN, 0, PH); lg.addColorStop(0, "#5cc6d3"); lg.addColorStop(0.35, "#2a95b0"); lg.addColorStop(1, "#0b4f6e"); g.fillStyle = lg; g.fillRect(0, HZN, PW, PH - HZN);
  // far arena walls on the horizon
  g.fillStyle = "#dfe6ef"; g.fillRect(560, HZN - 46, 240, 46); g.fillStyle = "#c6cfdc"; g.fillRect(800, HZN - 30, 80, 30);
  g.fillStyle = M.hexA(C.ally, 0.85); M.blobPath(g, 640, HZN - 26, 16, { seed: 3, squash: 0.7 }); g.fill(); g.fillStyle = M.hexA(C.enemy, 0.85); M.blobPath(g, 730, HZN - 18, 13, { seed: 6, squash: 0.7 }); g.fill();
  // wave lines
  g.save(); g.strokeStyle = "rgba(255,255,255,0.22)"; g.lineCap = "round";
  for (let k = 0; k < 9; k++) {
    const yy = HZN + 10 + Math.pow(k / 8, 1.5) * (PH - HZN - 20), amp = 1.5 + k * 1.2, ph = t * (0.6 + k * 0.1) + k * 1.7;
    g.lineWidth = 1.5 + k * 0.4; g.beginPath();
    for (let xx = 0; xx <= PW; xx += 16) { const yv = yy + Math.sin(xx * (0.03 - k * 0.0022) + ph) * amp; xx ? g.lineTo(xx, yv) : g.moveTo(xx, yv); }
    g.stroke();
  }
  g.restore();
  // the stage edge (a block of the arena at the shore)
  g.beginPath(); g.moveTo(0, 300); g.lineTo(340, 300); g.lineTo(372, 362); g.lineTo(0, 362); g.closePath(); g.fillStyle = "#e6ebf2"; g.fill();
  g.save(); g.clip(); M.inkSplat(g, 120, 330, 70, C.ally, { seed: 12, squash: 0.35, drops: 4, gloss: false }); M.inkSplat(g, 290, 318, 40, C.enemy, { seed: 14, squash: 0.35, drops: 2, gloss: false }); g.restore();
  g.beginPath(); g.moveTo(0, 362); g.lineTo(372, 362); g.lineTo(372, 452); g.lineTo(0, 452); g.closePath(); g.fillStyle = "#aeb8c8"; g.fill();
  g.fillStyle = M.hexA(C.ally, 0.9); M.blobPath(g, 210, 372, 26, { seed: 9, squash: 0.8 }); g.fill();
  g.strokeStyle = "rgba(255,255,255,0.75)"; g.lineWidth = 4; g.beginPath(); g.moveTo(0, 452); for (let xx = 0; xx <= 380; xx += 20) g.lineTo(xx, 452 + Math.sin(xx * 0.08 + t * 3) * 2.5); g.stroke();
  // runner
  kidRun(g, t, tau);
  // effect
  const dt = tau - ENTRY;
  if (dt >= 0) (planned ? waterSplash : gooBurst)(g, t, dt);
  g.restore(); // clip
  if (dim > 0) { M.rrect(g, 0, 0, PW, PH, 24); g.fillStyle = `rgba(6,8,20,${dim})`; g.fill(); }
  M.rrect(g, 0, 0, PW, PH, 24); g.lineWidth = 3; g.strokeStyle = planned ? M.hexA(C.lime, 0.7) : "rgba(141,147,168,0.8)"; g.stroke();
  g.restore();
}
function kidRun(g, t, tau) {
  const s = 0.5;
  let x, y, lean = 0;
  if (tau < 0) { x = 90; y = 335; }
  else if (tau < 0.7) { x = M.lerp(90, 355, tau / 0.7); y = 335 - Math.abs(Math.sin(tau * 18)) * 5; lean = 0.08; }
  else { const u = (tau - 0.7) / 0.55; x = 355 + 185 * u; y = 335 - 200 * u + 380 * u * u; lean = 0.1 + u * 0.9; }
  if (tau > 1.6) return;
  g.save();
  if (tau > 0.95) { g.beginPath(); g.rect(0, 0, PW, E[1] - 2); g.clip(); }
  F.kid(g, x, y, s, C.ally, { lean });
  g.restore();
}
function gooBurst(g, t, dt) {
  const [ex, ey] = E;
  if (dt < 0.3) {
    const k = M.ease.outBack(M.clamp(dt / 0.2, 0, 1), 2.2); const r = 58 * k * (1 + 0.06 * Math.sin(dt * 60));
    g.save(); M.blobPath(g, ex, ey - r * 0.55, r, { seed: 4, lumps: 7, spike: 0.22 }); g.fillStyle = C.ally; g.fill(); g.lineWidth = 6; g.strokeStyle = C.allyDeep; g.stroke(); g.restore();
    M.dot(g, ex - r * 0.3, ey - r * 0.95, r * 0.18, "#fff", 0.6);
  }
  const gr = K.land(dt - 0.28, K.Presets.Splat, 1).s;
  M.inkSplat(g, ex, ey, 92, C.ally, { seed: 7, grow: gr, squash: 0.26, drops: 6, alpha: 1 - M.u01(dt, 2.6, 3.2) });
  M.burst(g, dt, 0.28, ex, ey - 40, { n: 26, speed: 620, life: 0.85, size: 14, color: C.ally, seed: 3, gravity: 1500, spread: 2.6 });
  M.burst(g, dt, 0.3, ex, ey - 40, { n: 14, speed: 420, life: 0.7, size: 10, color: C.allyDeep, seed: 8, gravity: 1300, spread: 2.2 });
}
function waterSplash(g, t, dt) {
  const [ex, ey] = E;
  // rings on the water
  for (let k = 0; k < 3; k++) {
    const u = (dt - k * 0.24) / 1.5; if (u < 0 || u > 1) continue;
    const rx = 30 + 320 * M.ease.outCubic(u);
    g.save(); g.globalAlpha = (1 - u) * 0.95; g.beginPath(); g.ellipse(ex, ey + 4, rx, rx * 0.2, 0, 0, Math.PI * 2); g.lineWidth = 7 * (1 - u) + 1.5; g.strokeStyle = SEAFOAM; g.stroke(); g.restore();
  }
  // foam patch
  const fa = 0.9 * (1 - M.u01(dt, 0.6, 2.4));
  if (fa > 0) { g.save(); g.globalAlpha = fa; M.blobPath(g, ex, ey + 4, 78 * M.ease.outCubic(M.clamp(dt / 0.25, 0, 1)), { seed: 21, squash: 0.24, spike: 0.2, lumps: 11 }); g.fillStyle = SEAFOAM; g.fill(); g.restore(); }
  // the column
  let hc = 260 * M.ease.outCubic(M.u01(dt, 0, 0.3));
  if (dt > 0.35) hc *= 1 - M.ease.inCubic(M.u01(dt, 0.35, 1.15));
  const ca = 1 - M.u01(dt, 0.95, 1.2);
  if (hc > 4 && ca > 0) {
    g.save(); g.globalAlpha = ca;
    const N = 16, L = [], R = [];
    for (let i = 0; i <= N; i++) {
      const u = i / N, yy = ey - hc * u; const w = 70 * (1.15 - 0.7 * u) * (1 + 0.12 * Math.sin(t * 25 + u * 9));
      L.push([ex - w / 2, yy]); R.push([ex + w / 2, yy]);
    }
    g.beginPath(); g.moveTo(L[0][0], L[0][1]); for (const p of L) g.lineTo(p[0], p[1]); for (let i = N; i >= 0; i--) g.lineTo(R[i][0], R[i][1]); g.closePath();
    const lg = g.createLinearGradient(ex - 40, 0, ex + 40, 0); lg.addColorStop(0, "#bfe9f4"); lg.addColorStop(0.45, "#ffffff"); lg.addColorStop(1, "#cdeef7"); g.fillStyle = lg; g.fill();
    // foamy crown
    const Rr = M.rand(5);
    for (let i = 0; i < 9; i++) { const a = -Math.PI / 2 + (Rr() - 0.5) * 2.4; const d = 18 + Rr() * 22; M.dot(g, ex + Math.cos(a) * d, ey - hc + Math.sin(a) * d * 0.7, 9 + Rr() * 9, "#ffffff"); }
    M.dot(g, ex, ey - hc, 24, "#ffffff");
    g.restore();
  }
  M.burst(g, dt, 0.04, ex, ey - 60, { n: 30, speed: 560, life: 0.95, size: 8, color: "#f2fbff", seed: 11, gravity: 1500, spread: 2.4 });
  M.burst(g, dt, 0.0, ex, ey - 6, { n: 16, speed: 360, life: 0.5, size: 6, color: "#ffffff", seed: 14, gravity: 1300, spread: 2.9 });
  M.glow(g, ex, ey - 60, 160, "#ffffff", 0.45 * (1 - M.u01(dt, 0, 0.3)));
}
const SEAFOAM = "#f4fbff";

// ======================================================================================================
// V6 + S19 Base force fields (bg_arena1: you stand on your base plate; an enemy tries it)
// ======================================================================================================
const V6 = { run0: 28.9, run1: 29.9, hits: [30.35, 30.8, 31.25], dash0: 31.6, bump: 32.15, toast: 32.35 };
const FIELD = { x0: 690, x1: 1335, base: 790, top: 528 };
const FAR = { x0: 470, x1: 735, base: 492, top: 432 };
const HITS = [[1150, 668], [1222, 610], [1096, 715]];
const ENEMY_A = [1250, 520], ENEMY_B = [1248, 640], ENEMY_C = [1232, 784], ENEMY_D = [1252, 700];
const PLAYER_POLY = [[728, 704], [895, 706], [898, 701], [930, 699], [932, 687], [936, 679], [948, 677], [955, 684], [956, 697], [964, 710], [971, 735], [973, 752], [966, 771], [959, 777], [902, 782], [897, 790], [895, 880], [906, 953], [770, 953], [767, 900], [754, 885], [755, 835], [709, 833], [709, 723]];
const kidScaleA6 = (gy, z) => 0.002125 * (gy - 375) * z;
function segV6(g, t) {
  const cam = F.camera("a", t, { z: 1.12, fx: 1010, fy: 640, drift: 3, shake: [{ t0: V6.bump, amp: 9, dur: 0.35 }] });
  cam.draw(g);
  const z = cam.z, P = cam.p;
  // their base, far away: blue panels
  forceField(g, t, P, FAR, C.enemy, { slim: true });
  // the enemy stand-in (behind your field)
  let gx, gy, flash = 0, lean = 0;
  if (t < V6.run0) [gx, gy] = ENEMY_A;
  else if (t < V6.run1) { const u = M.ease.inOutSine(M.u01(t, V6.run0, V6.run1)); gx = M.lerp(ENEMY_A[0], ENEMY_B[0], u); gy = M.lerp(ENEMY_A[1], ENEMY_B[1], u); }
  else if (t < V6.dash0) [gx, gy] = ENEMY_B;
  else if (t < V6.bump) { const u = M.ease.inCubic(M.u01(t, V6.dash0, V6.bump)); gx = M.lerp(ENEMY_B[0], ENEMY_C[0], u); gy = M.lerp(ENEMY_B[1], ENEMY_C[1], u); lean = -0.08; }
  else { const u = M.ease.outCubic(M.u01(t, V6.bump, V6.bump + 0.45)); gx = M.lerp(ENEMY_C[0], ENEMY_D[0], u); gy = M.lerp(ENEMY_C[1], ENEMY_D[1], u); flash = 1 - M.u01(t, V6.bump, V6.bump + 0.5); lean = 0.25 * Math.sin(Math.PI * u); }
  const [ex, ey] = P(gx, gy); let hop = 0; if (t > V6.bump && t < V6.bump + 0.45) hop = 40 * Math.sin(Math.PI * M.u01(t, V6.bump, V6.bump + 0.45));
  if (t > V6.run0 && t < V6.run1 || t > V6.dash0 && t < V6.bump) hop = Math.abs(Math.sin(t * 15)) * 6;
  const ks = kidScaleA6(gy, z);
  F.kid(g, ex, ey - hop, ks, C.enemy, { flash, flashColor: "#eaf6ff", lean });
  // enemy shots: die on your panel
  V6.hits.forEach((ht, i) => { const [hx, hy] = P(...HITS[i]); M.shot(g, ex + 30 * ks, ey - 110 * ks, hx, hy, M.u01(t, ht - 0.14, ht), C.enemy, { width: 11 }); });
  // your field
  const bumpFlash = Math.max(0, 1 - M.u01(t, V6.bump, V6.bump + 0.5));
  forceField(g, t, P, FIELD, C.ally, { flash: bumpFlash * 0.8 });
  V6.hits.forEach((ht, i) => ripple(g, t - ht, ...P(...HITS[i])));
  // zap at the contact point
  const [cx, cy] = P(ENEMY_C[0] - 6, ENEMY_C[1] - 120);
  const zu = M.u01(t, V6.bump, V6.bump + 0.55);
  if (t >= V6.bump && zu < 1) {
    for (let k = 0; k < 6; k++) { const a = (k / 6) * Math.PI * 2 + Math.floor(t * 30) * 0.7; const L = 70 + 50 * ((k * 37) % 5) / 5; F.bolt(g, cx, cy, cx + Math.cos(a) * L, cy + Math.sin(a) * L * 0.8, 100 + k + Math.floor(t * 30) * 7, { w: 4, color: "#ffffff", glowColor: "#ffd27a", alpha: 1 - zu, jag: 14 }); }
    M.glow(g, cx, cy, 170, "#fff2c4", 0.7 * (1 - zu));
    M.burst(g, t, V6.bump, cx, cy, { n: 20, speed: 640, life: 0.45, size: 9, color: "#fff4cc", seed: 9, gravity: 600, kind: "spark" });
  }
  // you are in front of your field: draw the player back on top
  cam.draw(g, { clip: PLAYER_POLY });
  // labels
  const la = M.u01(t, 28.65, 28.95) * (1 - M.u01(t, 30.1, 30.35));
  F.callout(g, "your base: panels in your ink", 1290, 360, ...P(1240, 600), { alpha: la });
  F.callout(g, "their base: panels in their ink", 330, 300, ...P(600, 452), { alpha: la, align: "left" });
  const [h0x, h0y] = P(...HITS[0]);
  F.callout(g, "a shot dies on the panel: ripple", 1290, 380, h0x + 30, h0y - 10, { alpha: M.u01(t, V6.hits[0] + 0.05, V6.hits[0] + 0.25) * (1 - M.u01(t, V6.dash0 - 0.1, V6.dash0 + 0.1)) });
  F.callout(g, "zap + knocked back", 1330, 400, cx + 40, cy - 20, { alpha: M.u01(t, V6.bump, V6.bump + 0.15) * (1 - M.u01(t, V6.bump + 1.4, V6.bump + 1.7)) });
  F.toast(g, t, V6.toast, 2.7, "ENEMY BASE", "You can't go into the other team's base", { y: 150, accent: C.red, kicker: "What the enemy sees" });
  tag(g, t, V6.hits[0], "world_ripple", 0);
  tag(g, t, V6.bump, "world_zap", 0, V6.bump + 1.3);
}
function forceField(g, t, P, f, color, { flash = 0, slim = false } = {}) {
  const [ax, ay] = P(f.x0, f.top), [bx, by] = P(f.x1, f.base); const w = bx - ax, h = by - ay;
  g.save();
  // field fill
  let lg = g.createLinearGradient(0, ay, 0, by); lg.addColorStop(0, M.hexA(color, slim ? 0.45 : 0.32)); lg.addColorStop(0.6, M.hexA(color, slim ? 0.55 : 0.46)); lg.addColorStop(1, M.hexA(color, 0.66));
  g.fillStyle = lg; g.fillRect(ax, ay, w, h);
  if (flash > 0) { g.fillStyle = `rgba(255,255,255,${0.25 * flash})`; g.fillRect(ax, ay, w, h); }
  // hex grid + moving scan band
  g.beginPath(); g.rect(ax, ay, w, h); g.clip();
  const hs = slim ? 9 : 22; g.strokeStyle = M.hexA(color, slim ? 0.6 : 0.55); g.lineWidth = slim ? 1 : 1.5; g.beginPath();
  for (let row = 0; row * hs * 1.5 < h + hs * 2; row++) for (let col = 0; col * hs * 1.732 < w + hs * 2; col++) {
    const cx = ax + col * hs * 1.732 + (row % 2) * hs * 0.866, cy = by - row * hs * 1.5;
    for (let k = 0; k < 6; k++) { const a0 = Math.PI / 6 + k * Math.PI / 3; const px = cx + Math.cos(a0) * hs, py = cy + Math.sin(a0) * hs; k ? g.lineTo(px, py) : g.moveTo(px, py); } g.closePath();
  }
  g.stroke();
  const sy = by - ((t * 0.45) % 1) * h * 1.2; lg = g.createLinearGradient(0, sy - 30, 0, sy + 30); lg.addColorStop(0, M.hexA(color, 0)); lg.addColorStop(0.5, `rgba(255,255,255,${slim ? 0.2 : 0.16})`); lg.addColorStop(1, M.hexA(color, 0)); g.fillStyle = lg; g.fillRect(ax, sy - 30, w, 60);
  g.restore();
  // top edge, emitter bar, posts
  g.save(); g.strokeStyle = M.hexA(M.C.white, 0.35); g.lineWidth = slim ? 1.5 : 2; g.beginPath(); g.moveTo(ax, ay); g.lineTo(bx, ay); g.stroke();
  g.shadowColor = color; g.shadowBlur = slim ? 8 : 18; g.fillStyle = color; g.fillRect(ax, by - (slim ? 4 : 9), w, slim ? 4 : 9); g.shadowBlur = 0;
  const n = slim ? 3 : 4, pw = slim ? 4 : 11;
  for (let i = 0; i < n; i++) { const px = M.lerp(ax, bx, i / (n - 1)); g.fillStyle = "#e9edf4"; g.fillRect(px - pw / 2, ay - 6, pw, h + 6); g.fillStyle = color; g.fillRect(px - pw / 2, ay - 6, pw, slim ? 5 : 12); }
  g.restore();
}
function ripple(g, dt, x, y) {
  if (dt < 0 || dt > 0.9) return;
  for (let k = 0; k < 2; k++) {
    const u = (dt - k * 0.13) / 0.65; if (u < 0 || u > 1) continue;
    const r = 12 + 95 * M.ease.outCubic(u);
    M.ring(g, x, y, r, { lw: 7 * (1 - u) + 1.5, color: "#ffffff", alpha: (1 - u) * 0.95 });
    M.ring(g, x, y, r * 0.86, { lw: 4 * (1 - u) + 1, color: C.ally, alpha: (1 - u) * 0.8 });
  }
  M.glow(g, x, y, 80, "#ffffff", 0.6 * (1 - M.u01(dt, 0, 0.25)));
  // the shot's ink smears and slides down the panel
  const sa = 1 - M.u01(dt, 0.35, 0.9);
  M.inkSplat(g, x, y + dt * 26, 15, C.enemy, { seed: 3 + Math.floor(x), grow: K.land(dt, K.Presets.Dot, 1).s, drops: 4, alpha: sa });
}

// ======================================================================================================
// V12 Team spawn pads (bg_arena2: the base plate next to the player)
// ======================================================================================================
const V12 = { ring: 37.25, bub: 38.4, pop: 39.0 };
const SPADS = [[1190, 955], [1440, 1008]];
function segV12(g, t) {
  const cam = F.camera("b", t, { z: 1.3, fx: 1150, fy: 900, drift: 3 });
  cam.draw(g);
  const z = cam.z, P = cam.p;
  const ringU = M.u01(t, V12.ring, V12.ring + 0.55);
  SPADS.forEach(([x, y], i) => { const [px, py] = P(x, y); spawnPad(g, t, px, py, 135 * z, 135 * z * 0.27, M.clamp(ringU * 1.2 - i * 0.2, 0, 1)); });
  const [px, py] = P(...SPADS[0]); const rx = 135 * z, ry = rx * 0.27;
  // bubbly rise
  if (t >= V12.bub && t < V12.pop + 0.6) {
    const R = M.rand(61); const rate = 70;
    for (let i = 0; i < 50; i++) {
      const tb = V12.bub + i / rate; const ox = (R() - 0.5) * rx * 1.2, oy = (R() - 0.5) * ry * 1.2, vy = 300 + R() * 300, life = 0.5 + R() * 0.4, r = 10 + R() * 16, ph = R() * 6;
      const dt = t - tb; if (dt < 0 || dt > life) continue;
      const u = dt / life; const bx = px + ox * (1 - u * 0.4) + Math.sin(ph + dt * 14) * 6, by = py + oy - vy * dt; const rr = r * (0.5 + u * 0.7);
      g.save(); g.globalAlpha = 1 - u * u; g.beginPath(); g.arc(bx, by, rr, 0, Math.PI * 2); g.fillStyle = M.hexA(C.ally, 0.85); g.fill(); g.lineWidth = 2.5; g.strokeStyle = "rgba(255,240,220,0.95)"; g.stroke(); g.restore();
      M.dot(g, bx - rr * 0.35, by - rr * 0.38, rr * 0.25, "#fff", 0.85 * (1 - u));
    }
    M.glow(g, px, py - 60, 190, C.ally, 0.45 * M.u01(t, V12.bub, V12.pop) * (1 - M.u01(t, V12.pop, V12.pop + 0.4)));
  }
  // splash + arrival
  if (t >= V12.pop) {
    const d = t - V12.pop;
    const dr = K.dry(Math.max(0, d - 1.4), 1);
    M.inkSplat(g, px, py, rx * 0.95 * dr.s, C.ally, { seed: 51, grow: K.land(d, K.Presets.Splat, 1).s, squash: 0.27, drops: 8, alpha: dr.a });
    const u = M.u01(d, 0, 0.55);
    if (u < 1) { g.save(); g.globalAlpha = 1 - u; g.beginPath(); g.ellipse(px, py, rx * (0.6 + 0.8 * M.ease.outCubic(u)), ry * (0.6 + 0.8 * M.ease.outCubic(u)), 0, 0, Math.PI * 2); g.lineWidth = 9 * (1 - u) + 2; g.strokeStyle = "#fff"; g.stroke(); g.restore(); }
    M.burst(g, t, V12.pop, px, py - 30, { n: 24, speed: 640, life: 0.6, size: 9, color: C.ally, seed: 4, gravity: 1700, spread: 1.6 });
    const k = M.ease.outBack(M.u01(d, 0.02, 0.32), 1.8);
    const sq = d < 0.45 ? 0.2 * Math.sin(Math.PI * M.u01(d, 0.2, 0.45)) : 0;
    F.kid(g, px, py, 1.25 * z * 0.86 * k, C.ally, { squash: sq, flash: 1 - M.u01(d, 0.05, 0.35) });
    M.glow(g, px, py - 120, 240, "#ffffff", 0.5 * (1 - M.u01(d, 0, 0.3)));
  }
  // labels
  if (t < V12.ring) F.stateTag(g, TAG_X, TAG_Y, "TODAY", "Plain spawn pads", { alpha: M.u01(t, T.v12 + 0.15, T.v12 + 0.4) });
  else F.stateTag(g, TAG_X, TAG_Y, "PLANNED", "A ring in your team ink + a bubbly respawn", { alpha: M.u01(t, V12.ring, V12.ring + 0.2) });
  F.callout(g, "ring in your team ink", px + 80, py - 250, px + rx * 0.55, py - ry * 0.6, { alpha: M.u01(t, V12.ring + 0.3, V12.ring + 0.55) * (1 - M.u01(t, V12.bub - 0.2, V12.bub)) });
  F.callout(g, "bubbly rise", px + 160, py - 330, px + 40, py - 160, { alpha: M.u01(t, V12.bub + 0.05, V12.bub + 0.2) * (1 - M.u01(t, V12.pop - 0.05, V12.pop + 0.1)) });
  F.callout(g, "+ splash", px + 200, py - 330, px + rx * 0.7, py - 20, { alpha: M.u01(t, V12.pop + 0.05, V12.pop + 0.2) * (1 - M.u01(t, V12.pop + 1.4, V12.pop + 1.7)) });
  tag(g, t, V12.bub, "respawn", 0, V12.bub + 1.4);
}
function spawnPad(g, t, x, y, rx, ry, ring) {
  g.save();
  g.beginPath(); g.ellipse(x, y + ry * 0.25, rx * 1.04, ry * 1.1, 0, 0, Math.PI * 2); g.fillStyle = "rgba(6,8,20,0.5)"; g.fill();
  g.beginPath(); g.ellipse(x, y + ry * 0.12, rx, ry, 0, 0, Math.PI * 2); g.fillStyle = "#59617a"; g.fill();
  g.beginPath(); g.ellipse(x, y, rx, ry, 0, 0, Math.PI * 2); g.fillStyle = "#9aa3b8"; g.fill();
  g.beginPath(); g.ellipse(x, y, rx * 0.86, ry * 0.86, 0, 0, Math.PI * 2); g.fillStyle = "#3a405a"; g.fill();
  if (ring > 0) {
    const pul = 0.85 + 0.15 * Math.sin(t * 3.2);
    g.shadowColor = C.ally; g.shadowBlur = 22 * pul;
    g.beginPath(); g.ellipse(x, y, rx * 0.72, ry * 0.72, 0, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * ring); g.lineWidth = Math.max(8, ry * 0.42); g.strokeStyle = C.ally; g.lineCap = "round"; g.stroke();
    g.shadowBlur = 0;
    g.beginPath(); g.ellipse(x, y - ry * 0.05, rx * 0.72, ry * 0.72, 0, -Math.PI * 0.95, -Math.PI * 0.95 + Math.PI * 1.9 * Math.min(1, ring * 1.05) * 0.4); g.lineWidth = Math.max(2, ry * 0.1); g.strokeStyle = "rgba(255,255,255,0.65)"; g.stroke();
  }
  g.restore();
}

// ======================================================================================================
// closing recap
// ======================================================================================================
const RECAP = [["V2", "Enemy ink at your feet"], ["V8", "Fresh ink glint"], ["V5", "Jump pads"], ["V7", "Water splash"], ["V6/S19", "Base force fields"], ["V12", "Team spawn pads"]];
function recap(g, t) {
  M.bg(g, "sp", t, { blur: 14, dark: 0.6 });
  const d = t - T.end; const L = K.land(d, K.Presets.Panel, 1);
  const w = 1240, h = 500, x = (W - w) / 2, y = 230;
  g.save(); g.globalAlpha = L.a; g.translate(W / 2, y + h / 2); g.scale(L.s, L.s); g.translate(-W / 2, -(y + h / 2));
  M.panel(g, x, y, w, h, { r: 30, fill: "rgba(14,16,34,0.92)", line: M.hexA(C.cat.VFX, 0.6), lw: 3 });
  M.text(g, "Ink and the world", W / 2, y + 66, { size: 58 });
  M.text(g, "6 VFX items in this mock-up", W / 2, y + 120, { size: 26, font: M.BODY, weight: 700, color: "rgba(255,255,255,0.75)" });
  RECAP.forEach(([id, title], i) => {
    const col = i % 2, row = Math.floor(i / 2); const cx = x + 70 + col * 570, cy = y + 200 + row * 92;
    const a = M.u01(d, 0.15 + i * 0.08, 0.35 + i * 0.08);
    g.save(); g.globalAlpha *= a;
    g.font = `26px ${M.FONT}`; const cw = Math.max(110, g.measureText(id).width + 34);
    M.rrect(g, cx, cy - 24, cw, 48, 14); g.fillStyle = C.cat.VFX; g.fill();
    M.text(g, id, cx + cw / 2, cy + 1, { size: 26, color: C.ink });
    M.text(g, title, cx + cw + 22, cy + 1, { size: 34, align: "left" });
    g.restore();
  });
  g.restore();
  M.text(g, "MOCK-UP for the tester build plan · placeholder art and sound", W / 2, H - 70, { size: 22, color: "rgba(255,255,255,0.6)", font: M.BODY, weight: 700, alpha: L.a });
}

// ======================================================================================================
const CUES = [
  { t: 0.0, name: "world_bed", gain: 0.22 },
  // V2
  { t: V2.border, name: "enemy_ink_step", gain: 0.8 },
  { t: V2.plan, name: "enemy_ink_step", gain: 0.8 },
  { t: V2.plan + 0.15, name: "world_hiss", gain: 0.5 },
  // V8
  ...V8S.map((s) => ({ t: s.t - 0.16, name: "shot_ak", gain: 0.55, pan: 0.15 })),
  ...V8S.filter((s) => s.glint).map((s) => ({ t: s.t + 0.04, name: "world_glint", gain: 0.5, pan: 0.2 })),
  // V5
  { t: T.v5 + 0.15, name: "world_pad_idle", gain: 0.3 },
  { t: V5.launch - 0.03, name: "jump_pad", gain: 0.9 },
  { t: V5.land, name: "land", gain: 0.65, pan: -0.3 },
  // V7
  { t: V7.left + 0.7, name: "jump", gain: 0.35, pan: -0.4 },
  { t: V7.left + ENTRY, name: "death_splat", gain: 0.8, pan: -0.4 },
  { t: V7.right + 0.7, name: "jump", gain: 0.35, pan: 0.4 },
  { t: V7.right + ENTRY, name: "world_splash", gain: 0.95, pan: 0.4 },
  // V6 + S19
  ...V6.hits.map((h) => ({ t: h - 0.14, name: "shot_ak", gain: 0.4, pan: 0.3 })),
  ...V6.hits.map((h) => ({ t: h, name: "world_ripple", gain: 0.6, pan: 0.2 })),
  { t: V6.bump, name: "world_zap", gain: 0.9, pan: 0.25 },
  { t: V6.toast, name: "ui_error", gain: 0.45 },
  // V12
  { t: V12.ring, name: "ability_ready", gain: 0.3 },
  { t: V12.bub, name: "respawn", gain: 0.9, pan: 0.2 },
  // recap
  { t: T.end + 0.05, name: "ui_panel_open", gain: 0.5 },
];

M.scene("world", DUR, (t, g, o) => {
  if (t < T.v8) segV2(g, t);
  else if (t < T.v5) segV8(g, t);
  else if (t < T.v7) segV5(g, t);
  else if (t < T.v6) segV7(g, t);
  else if (t < T.v12) segV6(g, t);
  else if (t < T.end) segV12(g, t);
  else recap(g, t);
  // quick dip at each cut
  for (const c of CUTS) { const a = 0.9 * (1 - Math.abs(t - c) / 0.2); if (a > 0) { g.fillStyle = `rgba(8,10,24,${a})`; g.fillRect(0, 0, W, H); } }
  M.mockBadge(g, "VFX");
  F.captions2(g, t, CAPS, o.captions);
  M.titleCard(g, t, { cat: "VFX", title: "Ink and the world", sub: "Feet in enemy ink, pads, water, bases" });
}, { cues: CUES });
