// sfx_impacts.js: InkShot gameplay SFX plan video "Shot trails and impacts" (14 cues). Real ElevenLabs sounds over the
// in-game third-person still (mirrored so the player stands right of the sound pills), the live NewCrossHair and the live
// red "Ink" hit numbers. Gun sounds are left out on purpose so every impact is heard on its own. Pure function of t.
// Near-miss whizz streaks from tester_build combat.js, base-field panel after BaseFieldConfig.Build (white ForceField +
// stripes), ripple from tester_build world.js.
import * as M from "../mk.js";
import * as S from "../sfx.js";
import * as L from "./lib.js";
const { W, H, C, clamp, lerp, u01 } = M;
const K = M.K;
const oc = M.ease.outCubic, io = M.ease.inOutSine;

M.boot({ art: { a: "../art/bg_arena1.jpg" } });

// ---------- timeline ----------
const CH = ["Splats", "Hits", "Near misses", "Base field", "You're hit"];
const BADGE = ["1 · SPLATS", "2 · HITS", "3 · NEAR MISSES", "4 · BASE FIELD", "5 · YOU'RE HIT"];
const SC = [
  { id: "floor", a: 2.0, b: 5.4, ch: 0, title: "Rounds on the floor", sub: "Each round splats where it lands (gun sounds left out)" },
  { id: "big", a: 5.4, b: 8.6, ch: 0, title: "A big splat", sub: "A rocket lands: the big splat layer (its blast is in Guns)" },
  { id: "wall", a: 8.6, b: 11.8, ch: 0, title: "Rounds on a wall", sub: "Each round splats on the wall" },
  { id: "drip", a: 11.8, b: 15.0, ch: 0, title: "Ink drips", sub: "Fresh ink running down and dripping off the wall" },
  { id: "body", a: 15.0, b: 19.0, ch: 1, title: "Body hits", sub: "The body splat and the hit tick, at the same instant" },
  { id: "head", a: 19.0, b: 22.2, ch: 1, title: "Headshots", sub: "Gold crosshair flash, the headshot sound" },
  { id: "splat", a: 22.2, b: 25.4, ch: 1, title: "You splat an enemy", sub: "The last hit pops them" },
  { id: "immune", a: 25.4, b: 29.2, ch: 1, title: "Spawn-protected enemy", sub: "Blocked hits: grey sparks, grey tick, no damage" },
  { id: "whizz", a: 29.2, b: 33.4, ch: 2, title: "Rounds flying past", sub: "Enemy rounds passing your head (within 6 studs)" },
  { id: "snipe", a: 33.4, b: 37.0, ch: 2, title: "Sniper beam", sub: "An enemy sniper shot cracking past (within 10 studs)" },
  { id: "blocked", a: 37.0, b: 40.6, ch: 3, title: "Shots on the force field", sub: "Your rounds die on the enemy base's panel" },
  { id: "bump", a: 40.6, b: 44.0, ch: 3, title: "Bumping the field", sub: "Walking into the enemy base's force field" },
  { id: "hurt", a: 44.0, b: 48.6, ch: 4, title: "You take a hit", sub: "Enemy rounds hitting you" },
  { id: "end", a: 48.6, b: 50.4, ch: -1 },
];
const DUR = 50.4;
const sceneAt = (t) => SC.find((s) => t >= s.a && t < s.b) || SC[SC.length - 1];
const T = {
  floor: [3.0, 3.55, 4.1], big: 6.4, wall: [9.4, 9.95, 10.5], drip: [12.5, 13.25, 14.0],
  body: [15.8, 16.5, 17.2], head: [19.9, 20.9], hits: [22.65], kill: 23.25, immune: [26.2, 26.65, 27.1],
  whizz: [30.0, 30.5, 31.0, 31.5], snipe: [34.4, 35.8], blocked: [37.8, 38.25, 38.7], bump: [41.6, 42.9], hurt: [45.0, 45.55, 46.1],
};

// ---------- sound ----------
const CUES = [];
const cue = (t, name, o = {}) => CUES.push({ t: +t.toFixed(3), name, gain: 0.6, ...o });
cue(T.floor[0], "SplatSmall", { count: 3, every: 0.55, gain: 0.62 });
cue(T.big, "SplatBig", { gain: 0.68 });
cue(T.wall[0], "InkHitWall", { count: 3, every: 0.55, gain: 0.62 });
cue(T.drip[0], "InkDrip", { count: 3, every: 0.75, gain: 0.6, sub: "Ink running down off the wall" });
cue(T.body[0], "InkHitBody", { gain: 0.6, sub: "Your round hits the enemy: the body splat (with the tick)" });
cue(T.body[0], "HitMarker", { gain: 0.6, sub: "Your round hits an enemy: the hit tick (with the body splat)" });
T.body.slice(1).forEach((h) => { cue(h, "InkHitBody", { gain: 0.6, pill: false }); cue(h, "HitMarker", { gain: 0.6, pill: false }); });
T.head.forEach((h) => { cue(h, "Headshot", { gain: 0.66 }); cue(h, "InkHitBody", { gain: 0.55, pill: false }); });
T.hits.forEach((h) => { cue(h, "InkHitBody", { gain: 0.6, pill: false }); cue(h, "HitMarker", { gain: 0.6, pill: false }); });
cue(T.kill, "SplatEnemy", { gain: 0.7 });
cue(T.kill, "InkHitBody", { gain: 0.55, pill: false });
cue(T.immune[0], "HitImmune", { count: 3, every: 0.45, gain: 0.6 });
cue(T.whizz[0], "ShotWhizz", { count: 4, every: 0.5, gain: 0.64 });
cue(T.snipe[0], "SniperWhizz", { count: 2, every: T.snipe[1] - T.snipe[0], gain: 0.68 });
cue(T.blocked[0], "ShotBlocked", { count: 3, every: 0.45, gain: 0.62 });
cue(T.bump[0], "BaseFieldBump", { count: 2, every: T.bump[1] - T.bump[0], gain: 0.64 });
cue(T.hurt[0], "Hurt", { count: 3, every: 0.55, gain: 0.66 });
CUES.sort((p, q) => p.t - q.t);

// ---------- camera (mirrored bg_arena1; p() takes mirrored still coords) ----------
const GH = [972, 682], XH = [960, 540];
const PLAYER = [[728, 704], [895, 706], [898, 701], [930, 699], [932, 687], [936, 679], [948, 677], [955, 684], [956, 697], [964, 710], [971, 735], [973, 752], [966, 771], [959, 777], [902, 782], [897, 790], [895, 880], [906, 953], [770, 953], [767, 900], [754, 885], [755, 835], [709, 833], [709, 723]].map(([x, y]) => [W - x, y]);
function camParams(t) {
  const s = sceneAt(t), base = { key: "a", flip: true, z: 1.12, fx: 923, fy: 540, sx: 960, sy: 540, drift: 4, shake: [] };
  switch (s.id) {
    case "floor": return { ...base, z: 1.5, fx: 600, fy: 640, sx: 760, sy: 560 };
    case "big": return { ...base, shake: [{ t0: T.big, amp: 16, dur: 0.4 }] };
    case "wall": return { ...base, z: 1.4, fx: 250, fy: 420, sx: 700, sy: 460 };
    case "drip": return { ...base, z: 1.9, fx: 120, fy: 360, sx: 480, sy: 480, drift: 2 };
    case "splat": return { ...base, fy: lerp(540, B.y - 25 * B.sw, io(u01(t, 22.2, 22.5))), shake: [{ t0: T.kill, amp: 6, dur: 0.2 }] };
    case "bump": { let z = 1.12; for (const b of T.bump) { z += 0.045 * io(u01(t, b - 0.45, b)) - 0.045 * oc(u01(t, b, b + 0.22)); } return { ...base, z, shake: T.bump.map((b) => ({ t0: b, amp: 10, dur: 0.25 })) }; }
    case "hurt": return { ...base, shake: T.hurt.map((h) => ({ t0: h, amp: 9, dur: 0.25 })) };
    default: return base;
  }
}
const camAt = (t) => { const p = camParams(t); return L.camera(p.key, t, p); };
const gunHand = (c) => c.p(...GH);
const flashOf = (t, hits, d = 0.1) => { let f = 0; for (const h of hits) if (t >= h && t < h + d) f = Math.max(f, 1 - (t - h) / d); return f * 0.85; };
const hitAmt = (t, hits, d = 0.3) => { let f = 0; for (const h of hits) if (t >= h && t < h + d) f = Math.max(f, 1 - (t - h) / d); return f; };

// ---------- scenes ----------
// 1 floor: three rounds land on the floor
const FLOOR = [[520, 655], [612, 628], [700, 662]];
function sFloor(g, t, s, c) {
  const [gx, gy] = gunHand(c);
  T.floor.forEach((h, i) => { const [bx, by] = c.p(...FLOOR[i]); L.splat(g, t, h, bx, by, 42, { seed: 10 + i, squash: 0.42, drops: 5 }); L.round(g, t, h - 0.13, 0.13, gx, gy, bx, by, { width: 12 }); });
}
// 2 big splat: a rocket comes down on the floor
function rocketAt(g, x, y, a, sc) {
  g.save(); g.translate(x, y); g.rotate(a); g.scale(sc, sc);
  M.glow(g, -44, 0, 40, C.ally, 0.9); M.rrect(g, -40, -12, 52, 24, 8); g.fillStyle = "#eef0f7"; g.fill();
  g.beginPath(); g.moveTo(10, -14); g.lineTo(30, -14); g.lineTo(56, 0); g.lineTo(30, 14); g.lineTo(10, 14); g.closePath(); g.fillStyle = C.ally; g.fill();
  g.restore();
}
function sBig(g, t, s, c) {
  const [gx, gy] = gunHand(c), [bx, by] = c.p(690, 628), t0 = T.big - 0.75;
  if (t >= t0 && t < T.big) {
    const p = u01(t, t0, T.big), pos = (q) => [lerp(gx, bx, q), lerp(gy, by, q) - Math.sin(Math.PI * q) * 120];
    for (let k = 14; k >= 1; k--) { const q = p - k * 0.03; if (q <= 0) continue; const [x, y] = pos(q); M.dot(g, x, y, 10 + k * 1.2, "#dfe3ee", 0.3 * (1 - k / 15)); }
    const [x, y] = pos(p), [x2, y2] = pos(Math.min(1, p + 0.01)); rocketAt(g, x, y, Math.atan2(y2 - y, x2 - x), lerp(0.9, 0.5, p));
    L.muzzle(g, t, t0, gx, gy, C.ally, 2);
  }
  const d = t - T.big;
  if (d >= 0) {
    M.glow(g, bx, by, 300, C.ally, 0.8 * Math.max(0, 1 - d / 0.35)); M.glow(g, bx, by, 140, "#fff", 0.8 * Math.max(0, 1 - d / 0.15));
    M.ring(g, bx, by, 60 + 200 * oc(clamp(d / 0.45, 0, 1)), { lw: 9, color: "#fff", alpha: 0.75 * (1 - clamp(d / 0.45, 0, 1)) });
    M.inkSplat(g, bx, by, 150, C.ally, { seed: 21, grow: K.land(d, K.Presets.Splat, 1).s, squash: 0.42, drops: 9 });
    M.burst(g, t, T.big, bx, by - 10, { n: 30, speed: 760, life: 0.75, size: 13, color: C.ally, seed: 24, gravity: 1300 });
    L.chip(g, "big splat", bx, by - 140, { alpha: u01(t, T.big + 0.1, T.big + 0.25) * (1 - u01(t, s.b - 0.4, s.b - 0.15)) });
  }
}
// 3 wall: three rounds splat on the wall; 4 drip: the ink runs down and drips off
const WALL = [[82, 300], [168, 352], [104, 412]];
function wallSplats(g, t, c, scale = 1) {
  T.wall.forEach((h, i) => { const [bx, by] = c.p(...WALL[i]); L.splat(g, t, h, bx, by, 30 * c.z * scale, { seed: 30 + i, squash: 0.95, drops: 6, rot: i }); });
}
function sWall(g, t, s, c) {
  const [gx, gy] = gunHand(c);
  wallSplats(g, t, c);
  T.wall.forEach((h, i) => { const [bx, by] = c.p(...WALL[i]); L.round(g, t, h - 0.17, 0.17, gx, gy, bx, by, { width: 13 }); });
  if (t >= T.wall[0]) L.chip(g, "the wall", c.p(...WALL[1])[0] + 210, c.p(...WALL[1])[1] - 10, { alpha: u01(t, T.wall[0] + 0.1, T.wall[0] + 0.25) * (1 - u01(t, s.b - 0.4, s.b - 0.15)) });
}
function sDrip(g, t, s, c) {
  wallSplats(g, t, c);
  // each drip: a bead swells under a splat (0.35 s), lets go on the sound and runs down, leaving a thin trail
  T.drip.forEach((d, i) => {
    const [x0, y0] = c.p(WALL[i][0] + (i === 1 ? 6 : -4), WALL[i][1] + 22), run = 150 + i * 30;
    const sw = u01(t, d - 0.35, d), u = oc(clamp((t - d) / 0.7, 0, 1)), y = y0 + run * u;
    if (t < d - 0.35) return;
    const fade = 1 - u01(t, d + 1.6, d + 2.2);
    g.save(); g.globalAlpha = fade; g.strokeStyle = C.ally; g.lineCap = "round";
    if (t >= d) { g.lineWidth = 9; g.beginPath(); g.moveTo(x0, y0 - 6); g.lineTo(x0, y - 8); g.stroke(); }
    g.restore();
    M.dot(g, x0, y, (6 + 7 * sw) * (t >= d ? 1.1 : 1), C.ally, fade); M.dot(g, x0 - 3, y - 3, 3, "#fff", 0.5 * fade);
    if (t >= d && t < d + 0.6) M.glow(g, x0, y, 40, "#fff", 0.35 * (1 - (t - d) / 0.6));
  });
  if (t >= T.drip[0] - 0.4) { const [x, y] = c.p(...WALL[1]); L.chip(g, "drips run off", x + 260, y + 40, { alpha: u01(t, T.drip[0] - 0.3, T.drip[0]) * (1 - u01(t, s.b - 0.4, s.b - 0.15)) }); }
}
// 5-8 hits on enemies (world coords in the mirrored still; screen scale = sw * z)
const A = { x: 923, y: (540 + 25 * 1.05 + 64.8) / 1.12, sw: 1.05 / 1.12 };   // chest on the crosshair at the default camera
const B = { x: 923, y: (540 + 105 * 0.9 + 64.8) / 1.12, sw: 0.9 / 1.12 };   // head on the crosshair
const BODY_HITS = T.body.map((h) => ({ t: h, dmg: 20 }));
const B_HITS = [...T.head.map((h) => ({ t: h, dmg: 70, head: true })), { t: T.hits[0], dmg: 40 }, { t: T.kill, dmg: 40, kill: true }];
function shots(g, t, c, hits, to, { travel = 0.1 } = {}) {
  const [gx, gy] = gunHand(c);
  for (const h of hits) L.round(g, t, h - travel, travel, gx, gy, to[0], to[1], { width: 10 });
}
function drawEnemy(g, t, c, E, { dx = 0, alpha = 1, flash = 0, swell = 1, lean = 0, gun = false } = {}) {
  const [x, y] = c.p(E.x + dx, E.y), s = E.sw * c.z;
  L.enemy(g, x, y, s, { alpha, flash, swell, lean, gun });
  return { x, y, s };
}
function sBody(g, t, s, c) {
  const walk = t > 17.6 ? (t - 17.6) * 260 : 0;
  const e = drawEnemy(g, t, c, A, { dx: 8 * Math.sin(t * 2.4) + walk, flash: flashOf(t, T.body), alpha: 1 - u01(t, 18.4, 18.8) });
  const [cx, cy] = L.chestOf(e.x, e.y, e.s);
  shots(g, t, c, T.body, [cx, cy]);
  T.body.forEach((h, i) => { L.sparks(g, t, h, cx, cy, { seed: 50 + i }); M.burst(g, t, h, cx, cy, { n: 8, speed: 380, life: 0.4, size: 7, color: C.ally, seed: 60 + i, gravity: 1200 }); });
  const [sx, sy] = L.shoulderOf(e.x, e.y, e.s);
  L.hitNumber(g, t, BODY_HITS, sx - 4, sy, cx, cy, { seed: 3 });
  L.xhair(g, ...XH, { hit: hitAmt(t, T.body) });
  if (t >= T.body[0]) L.chip(g, "20 → 40 → 60", e.x + 150, e.y - 120 * e.s, { size: 22, h: 36, alpha: u01(t, T.body[0], T.body[0] + 0.15) * (1 - u01(t, 17.9, 18.2)) });
}
function sHeadSplat(g, t, s, c) {
  const walkIn = t < 19.7 ? -320 * (1 - oc(u01(t, 19.0, 19.7))) : 0;
  const killed = t >= T.kill + 0.08;
  const swell = t >= T.kill ? 1 + 0.18 * oc(u01(t, T.kill, T.kill + 0.08)) : 1;
  const lean = -0.18 * T.head.reduce((a, h) => a + M.pulse(t, h, 0.3), 0);
  let e;
  if (!killed) e = drawEnemy(g, t, c, B, { dx: walkIn, flash: flashOf(t, [...T.head, ...T.hits, T.kill]), swell, lean });
  else { const [x, y] = c.p(B.x, B.y); e = { x, y, s: B.sw * c.z }; }
  const [cx, cy] = L.chestOf(e.x, e.y, e.s), [hx, hy] = L.headOf(e.x, e.y, e.s);
  shots(g, t, c, T.head, [hx, hy]); shots(g, t, c, [...T.hits, T.kill], [cx, cy]);
  T.head.forEach((h, i) => { M.burst(g, t, h, hx, hy, { kind: "spark", n: 12, speed: 560, life: 0.32, size: 12, color: L.GOLD, seed: 70 + i, gravity: 300 }); M.burst(g, t, h, hx, hy, { n: 8, speed: 380, life: 0.4, size: 7, color: C.ally, seed: 75 + i, gravity: 1200 }); });
  T.hits.forEach((h, i) => L.sparks(g, t, h, cx, cy, { seed: 80 + i }));
  // the splat: swell and pop into your ink
  const kd = t - T.kill - 0.08;
  if (kd >= 0) {
    const [fx, fy] = [e.x, e.y + 58 * e.s];
    L.splat(g, t, T.kill + 0.08, fx, fy, 90 * e.s * 1.6, { seed: 91, squash: 0.36, drops: 7, burst: false });
    const L1 = K.land(kd, K.Presets.Splat, 1), dr = kd > 0.5 ? K.dry(kd - 0.5, 1) : { s: 1, a: 1 };
    M.inkSplat(g, cx, cy, 80 * e.s * 1.6, C.ally, { seed: 92, grow: L1.s * dr.s, alpha: dr.a, drops: 8 });
    M.burst(g, t, T.kill + 0.08, cx, cy, { n: 26, speed: 720, life: 0.7, size: 12, color: C.ally, seed: 93, gravity: 1200 });
    M.burst(g, t, T.kill + 0.08, cx, cy, { n: 12, speed: 620, life: 0.6, size: 9, color: C.enemy, seed: 94, gravity: 1200 });
  }
  const [sx, sy] = L.shoulderOf(e.x, e.y, e.s);
  const head = T.head.some((h) => t >= h && t < h + 0.35) ? hitAmt(t, T.head, 0.35) : 0;
  L.hitNumber(g, t, B_HITS, sx - 4, sy, T.head.some((h) => t >= h && t < h + 0.6) ? hx : cx, T.head.some((h) => t >= h && t < h + 0.6) ? hy : cy, { seed: 5 });
  const splatAmt = t >= T.kill ? 1 - u01(t, T.kill + 0.45, T.kill + 0.75) : 0;
  L.xhair(g, ...XH, { hit: hitAmt(t, T.hits), head, splat: splatAmt });
  if (t >= T.head[0] && t < 22.0) L.chip(g, "headshot", hx + 150, hy - 30, { size: 24, fill: L.GOLD, alpha: u01(t, T.head[0], T.head[0] + 0.12) * (1 - u01(t, 21.6, 21.9)) });
  if (t >= T.kill + 0.1) L.chip(g, "splatted", e.x + 170, e.y - 60, { size: 24, alpha: u01(t, T.kill + 0.1, T.kill + 0.25) * (1 - u01(t, s.b - 0.4, s.b - 0.15)) });
}
function sImmune(g, t, s, c) {
  const e = drawEnemy(g, t, c, A, { dx: 4 * Math.sin(t * 2), alpha: u01(t, 25.5, 25.8) });
  // spawn protection read: a soft white shimmer round the enemy
  const sh = 0.35 + 0.25 * Math.sin(t * 9);
  g.save(); g.globalAlpha = sh * u01(t, 25.6, 25.9) * (1 - u01(t, 28.6, 29.0)); g.strokeStyle = "#ffffff"; g.lineWidth = 4; g.setLineDash([10, 8]); g.lineDashOffset = -t * 40;
  g.beginPath(); g.ellipse(e.x, e.y - 40 * e.s, 70 * e.s, 125 * e.s, 0, 0, Math.PI * 2); g.stroke(); g.restore();
  const [cx, cy] = L.chestOf(e.x, e.y, e.s);
  shots(g, t, c, T.immune, [cx, cy]);
  T.immune.forEach((h, i) => L.sparks(g, t, h, cx, cy, { color: L.IMMUNE, seed: 100 + i, n: 11 }));
  L.xhair(g, ...XH, { immune: hitAmt(t, T.immune) });
  L.chip(g, "just respawned: spawn-protected", e.x + 40, e.y - 190 * e.s, { size: 22, h: 36, alpha: u01(t, 25.8, 26.0) * (1 - u01(t, s.b - 0.4, s.b - 0.15)) });
  if (t >= T.immune[0]) L.chip(g, "no damage, no number", e.x + 40, e.y + 100 * e.s, { size: 22, h: 36, fill: L.IMMUNE, alpha: u01(t, T.immune[0] + 0.1, T.immune[0] + 0.25) * (1 - u01(t, s.b - 0.4, s.b - 0.15)) });
}
// near misses (tester_build combat.js whiz): the round grows as it nears the camera, then streaks off past your head
function whiz(g, t, tf, sx, sy, ex, ey, dur = 0.36) {
  const dt = t - tf; if (dt < 0 || dt > dur + 0.75) return;
  const P = (u) => { const k = u * u; return [lerp(sx, ex, k), lerp(sy, ey, k)]; };
  const Wd = (u) => 4 + 56 * u * u;
  const u = dt / dur, len = Math.hypot(ex - sx, ey - sy), nx = -(ey - sy) / len, ny = (ex - sx) / len, N = 14;
  const seg = (a0, a1, wk, col, al) => { for (let i = 0; i < N; i++) { const a = lerp(a0, a1, i / N), b = lerp(a0, a1, (i + 1) / N), [x1, y1] = P(a), [x2, y2] = P(b); g.globalAlpha = al * ((i + 1) / N); g.strokeStyle = col; g.lineWidth = Wd(b) * wk; g.beginPath(); g.moveTo(x1, y1); g.lineTo(x2, y2); g.stroke(); } };
  g.save(); g.lineCap = "round";
  if (u <= 1) { const u0 = Math.max(0, u - 0.45); seg(u0, u, 1, C.enemy, 1); seg(u0, u, 0.28, "#e8efff", 0.95); const [hx, hy] = P(u); g.globalAlpha = 1; M.dot(g, hx, hy, Wd(u) * 0.55, "#e8efff"); }
  else { const ra = 1 - (dt - dur) / 0.45; if (ra > 0) seg(0.3, 1, 0.6, C.enemy, 0.45 * ra); }
  const la = u <= 1 ? clamp((u - 0.5) / 0.2, 0, 1) : 1 - (dt - dur) / 0.75;
  if (la > 0) { const [ax, ay] = P(0.55), [bx, by] = P(Math.min(u, 1)); [-46, -18, 16, 48].forEach((o, i) => { g.globalAlpha = la * (0.9 - i * 0.12); g.strokeStyle = "#fff"; g.lineWidth = 5 - i * 0.7; g.beginPath(); g.moveTo(ax + nx * o * 0.3, ay + ny * o * 0.3); g.lineTo(bx + nx * o, by + ny * o); g.stroke(); }); }
  g.restore();
}
function sideWash(g, side, a) {
  if (a <= 0) return; const x0 = side < 0 ? 0 : W, x1 = side < 0 ? 420 : W - 420;
  const lg = g.createLinearGradient(x0, 0, x1, 0); lg.addColorStop(0, `rgba(230,240,255,${0.35 * a})`); lg.addColorStop(1, "rgba(230,240,255,0)");
  g.fillStyle = lg; g.fillRect(Math.min(x0, x1), 0, 420, H);
}
const PASS = 0.3, WHIZ_END = [[2100, 640], [-160, 520], [2080, 420], [-140, 760]];
function sWhizz(g, t, s, c) {
  const e = drawEnemy(g, t, c, A, { dx: 30 + 6 * Math.sin(t * 2.2), gun: true });
  const tip = [e.x + 58 * e.s, e.y - 36 * e.s];
  T.whizz.forEach((p, i) => { const f = p - PASS; L.muzzle(g, t, f, tip[0], tip[1], C.enemy); whiz(g, t, f, tip[0], tip[1], ...WHIZ_END[i]); });
  T.whizz.forEach((p, i) => sideWash(g, WHIZ_END[i][0] < 0 ? -1 : 1, t >= p ? Math.max(0, 1 - (t - p) / 0.35) : 0));
  L.xhair(g, ...XH, {});
  L.chip(g, "enemy rounds just miss your head", 1150, 470, { size: 22, h: 36, alpha: u01(t, 29.9, 30.1) * (1 - u01(t, s.b - 0.4, s.b - 0.15)) });
}
// an enemy sniper far up the ramp: charge laser, then the beam cracks past the camera
const SNIPER = { x: 1330, y: 506 - 58 * 0.5 / 1.12, sw: 0.5 / 1.12 };
const SNIPE_END = [[-120, 700], [2060, 930]];
function sSnipe(g, t, s, c) {
  const e = drawEnemy(g, t, c, SNIPER, { gun: true });
  const tip = [e.x + 58 * e.s, e.y - 36 * e.s];
  T.snipe.forEach((h, i) => {
    const [ex, ey] = SNIPE_END[i], c0 = h - 0.75;
    if (t >= c0 && t < h) { const u = u01(t, c0, h); g.save(); g.globalAlpha = 0.25 + 0.5 * u; g.strokeStyle = C.enemy; g.lineWidth = 3; g.beginPath(); g.moveTo(tip[0], tip[1]); g.lineTo(lerp(tip[0], ex, 0.45), lerp(tip[1], ey, 0.45)); g.stroke(); g.restore(); M.glow(g, tip[0], tip[1], 14 + 30 * u, "#ffffff", 0.5 + 0.4 * u); M.glow(g, tip[0], tip[1], 40, C.enemy, 0.5); }
    const d = t - h;
    if (d >= -0.02 && d < 0.45) {
      const u = clamp(d / 0.45, 0, 1);
      g.save(); g.lineCap = "round"; g.globalAlpha = 1 - u;
      const lg = g.createLinearGradient(tip[0], tip[1], ex, ey); lg.addColorStop(0, M.hexA(C.enemy, 0.9)); lg.addColorStop(1, M.hexA(C.enemy, 1));
      const len = Math.hypot(ex - tip[0], ey - tip[1]), nx = -(ey - tip[1]) / len, ny = (ex - tip[0]) / len;
      const beam = (w0, w1, col) => { g.fillStyle = col; g.beginPath(); g.moveTo(tip[0] + nx * w0, tip[1] + ny * w0); g.lineTo(ex + nx * w1, ey + ny * w1); g.lineTo(ex - nx * w1, ey - ny * w1); g.lineTo(tip[0] - nx * w0, tip[1] - ny * w0); g.closePath(); g.fill(); };
      beam(3, 34 * (1 - u) + 6, lg); beam(1.2, 11 * (1 - u) + 2, "#ffffff"); g.restore();
      M.glow(g, tip[0], tip[1], 60, C.enemy, 0.8 * (1 - u));
      sideWash(g, ex < 0 ? -1 : 1, 1 - u);
    }
  });
  L.xhair(g, ...XH, {});
  L.chip(g, "enemy sniper", e.x + 40, e.y - 200 * e.s, { size: 22, h: 36, alpha: u01(t, 33.6, 33.8) * (1 - u01(t, s.b - 0.4, s.b - 0.15)) });
}
// the enemy base's force-field panel: white ForceField with slow stripes (BaseFieldConfig.Build), team-agnostic
function panel(g, t, c, R, { flash = 0, flashAt = null } = {}) {
  const [ax, ay] = c.p(R.x0, R.top), [bx, by] = c.p(R.x1, R.base), w = bx - ax, h = by - ay;
  g.save();
  let lg = g.createLinearGradient(0, ay, 0, by); lg.addColorStop(0, "rgba(236,244,255,0.16)"); lg.addColorStop(1, "rgba(236,244,255,0.32)");
  g.fillStyle = lg; g.fillRect(ax, ay, w, h);
  g.beginPath(); g.rect(ax, ay, w, h); g.clip();
  // shimmer cells
  const hs = 18 * c.z; g.strokeStyle = "rgba(255,255,255,0.22)"; g.lineWidth = 1.2; g.beginPath();
  for (let row = 0; row * hs * 1.5 < h + hs * 2; row++) for (let col = 0; col * hs * 1.732 < w + hs * 2; col++) {
    const cx = ax + col * hs * 1.732 + (row % 2) * hs * 0.866, cy = by - row * hs * 1.5;
    for (let k = 0; k < 6; k++) { const a0 = Math.PI / 6 + k * Math.PI / 3; const px = cx + Math.cos(a0) * hs, py = cy + Math.sin(a0) * hs; k ? g.lineTo(px, py) : g.moveTo(px, py); } g.closePath();
  }
  g.stroke();
  // slow diagonal stripes
  g.fillStyle = "rgba(255,255,255,0.16)"; const sp = 70 * c.z, off = (t * 0.1 * sp * 3) % sp;
  for (let x = ax - h - sp + off; x < bx + sp; x += sp) { g.beginPath(); g.moveTo(x, by); g.lineTo(x + 24 * c.z, by); g.lineTo(x + 24 * c.z + h, ay); g.lineTo(x + h, ay); g.closePath(); g.fill(); }
  if (flash > 0 && flashAt) { M.glow(g, flashAt[0], flashAt[1], 260 * c.z, "#ffffff", 0.55 * flash); }
  g.restore();
  g.save(); g.strokeStyle = "rgba(255,255,255,0.75)"; g.lineWidth = 3; g.strokeRect(ax, ay, w, h);
  g.fillStyle = "#e9edf4"; g.fillRect(ax - 7, ay - 8, 14, h + 8); g.fillRect(bx - 7, ay - 8, 14, h + 8); g.restore();
}
function ripple(g, dt, x, y, k = 1) {
  if (dt < 0 || dt > 0.9) return;
  for (let j = 0; j < 2; j++) { const u = (dt - j * 0.13) / 0.65; if (u < 0 || u > 1) continue; const r = (12 + 95 * oc(u)) * k; M.ring(g, x, y, r, { lw: 7 * (1 - u) + 1.5, color: "#ffffff", alpha: (1 - u) * 0.95 }); }
  M.glow(g, x, y, 80 * k, "#ffffff", 0.6 * (1 - u01(dt, 0, 0.25)));
}
const FAR = { x0: 600, x1: 1300, top: 330, base: 612 };
const NEAR = { x0: 470, x1: 1460, top: 250, base: 792 };
function sBlocked(g, t, s, c) {
  panel(g, t, c, FAR);
  const [gx, gy] = gunHand(c);
  T.blocked.forEach((h, i) => {
    const [jx, jy] = [[-30, 10], [20, -14], [-6, 22]][i], [bx, by] = [XH[0] + jx, XH[1] + jy];
    L.round(g, t, h - 0.1, 0.1, gx, gy, bx, by, { width: 11 });
    if (t >= h) { const d = t - h; M.inkSplat(g, bx, by + d * 14, 18, C.ally, { seed: 120 + i, grow: K.land(d, K.Presets.Dot, 1).s, drops: 4, alpha: 1 - u01(d, 0.5, 1.2) }); ripple(g, d, bx, by, 0.8); }
  });
  L.xhair(g, ...XH, {});
  const [lx, ly] = c.p(FAR.x1, FAR.top);
  L.chip(g, "enemy base: force field", lx - 120, ly - 40, { size: 22, h: 36, alpha: u01(t, 37.2, 37.4) * (1 - u01(t, s.b - 0.4, s.b - 0.15)) });
}
function sBump(g, t, s, c) {
  const contact = c.p(1030, 640);
  const fl = Math.max(...T.bump.map((b) => (t >= b ? Math.max(0, 1 - (t - b) / 0.5) : 0)));
  panel(g, t, c, NEAR, { flash: fl, flashAt: contact });
  T.bump.forEach((b) => ripple(g, t - b, contact[0], contact[1], 1.6));
  // you are in front of the panel: draw the player back on top
  g.save(); g.beginPath(); PLAYER.forEach(([x, y], i) => { const [px, py] = c.p(x, y); i ? g.lineTo(px, py) : g.moveTo(px, py); }); g.closePath(); g.clip(); c.draw(g); g.restore();
  L.xhair(g, ...XH, {});
  if (t >= T.bump[0]) L.chip(g, "stopped: can't go in", contact[0] - 60, contact[1] - 250, { size: 24, alpha: u01(t, T.bump[0], T.bump[0] + 0.15) * (1 - u01(t, s.b - 0.4, s.b - 0.15)) });
  L.keyHint(g, "W", "walk in", T.bump.some((b) => t >= b - 0.5 && t < b) ? 1 : 0, 1540, 150, { size: 56 });
}
const HURT_AT = [[1110, 760], [1160, 830], [1080, 870]];
function sHurt(g, t, s, c) {
  const e = drawEnemy(g, t, c, A, { dx: -40 + 6 * Math.sin(t * 2.2), gun: true });
  const tip = [e.x + 58 * e.s, e.y - 36 * e.s];
  T.hurt.forEach((h, i) => {
    const [px, py] = c.p(...HURT_AT[i]);
    L.round(g, t, h - 0.12, 0.12, tip[0], tip[1], px, py, { color: C.enemy, width: 11 });
    const d = t - h;
    if (d >= 0) { M.inkSplat(g, px, py, 30, C.enemy, { seed: 140 + i, grow: K.land(d, K.Presets.Splat, 1).s, alpha: 1 - u01(d, 1.6, 2.4), drops: 5 }); M.burst(g, t, h, px, py, { n: 10, speed: 420, life: 0.45, size: 8, color: C.enemy, seed: 150 + i, gravity: 1200 }); }
  });
  const hp = 200 - 20 * T.hurt.filter((h) => t >= h).length;
  L.xhair(g, ...XH, {});
  if (t >= T.hurt[0]) L.chip(g, `HP ${hp} / 200`, 1180, 560, { size: 26, fill: hp < 200 ? "#ffd2d2" : "#fff", alpha: u01(t, T.hurt[0], T.hurt[0] + 0.12) * (1 - u01(t, s.b - 0.4, s.b - 0.15)) });
}
function sEnd(g, t, s) {
  const a = u01(t, s.a, s.a + 0.3);
  g.save(); g.globalAlpha = a; g.fillStyle = "rgba(8,10,24,0.78)"; g.fillRect(0, 0, W, H); g.restore();
  M.text(g, "Shot trails and impacts", W / 2, 420, { size: 76, stroke: 10, alpha: a });
  M.text(g, "14 cues · splats · hits · near misses · base field · you're hit", W / 2, 510, { size: 30, font: M.BODY, weight: 800, color: "rgba(255,255,255,0.88)", alpha: a });
}

const DRAW = { floor: sFloor, big: sBig, wall: sWall, drip: sDrip, body: sBody, head: sHeadSplat, splat: sHeadSplat, immune: sImmune, whizz: sWhizz, snipe: sSnipe, blocked: sBlocked, bump: sBump, hurt: sHurt, end: sEnd };
const CUTS = [5.4, 8.6, 15.0, 40.6];

M.scene("sfx_impacts", DUR, (t, g) => {
  const s = sceneAt(t);
  const c = s.id === "end" ? camAt(SC[SC.length - 2].b - 0.01) : camAt(t);
  c.draw(g); M.vignette(g, 0.28);
  DRAW[s.id](g, t, s, c);
  L.dip(g, t, CUTS);
  if (s.ch >= 0) S.header(g, t, { badge: BADGE[s.ch], title: s.title, sub: s.sub, chapters: CH, at: s.ch, t0: s.a });
  S.feed(g, t, CUES);
  M.titleCard(g, t, { cat: "SFX", title: "Shot trails and impacts", sub: "Splats, hits, near misses, the base field, getting hit · gun sounds left out", dur: 2.0 });
}, { cues: CUES });
