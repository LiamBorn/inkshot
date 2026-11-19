// sfx_guns.js: InkShot gameplay SFX plan video "Guns" (35 cues). Real ElevenLabs sounds (tools/soundtrack.py) over the
// in-game third-person stills (mirrored so the player stands right of the sound pills), the live NewCrossHair, a gun
// card in the sfx_guns sketch style (reference/tester_build/preview/sfx_guns) and the live first-person inspect capture
// (reference/gun_inspect/A_preview/first_person). Pure function of t.
import * as M from "../mk.js";
import * as S from "../sfx.js";
import * as L from "./lib.js";
import { drawGun, GSCALE } from "./guns.js";
const { W, H, C, clamp, lerp, u01 } = M;
const K = M.K;
const oc = M.ease.outCubic, io = M.ease.inOutSine;

const FP = [0, 1, 2, 3, 4, 5, 6, 7];
const art = { a: "../art/bg_arena1.jpg", b: "../art/bg_arena2.jpg" };
FP.forEach((i) => (art["fp" + i] = `fp/fp_${i}.jpg`));
M.boot({ art });

// ---------- timeline ----------
const CH = ["Loadout guns", "Handling", "Quick melee", "Gun Game guns"];
const BADGE = ["1 · LOADOUT GUNS", "2 · HANDLING", "3 · QUICK MELEE", "4 · GUN GAME"];
const SC = [
  { id: "ak", a: 2.2, b: 7.6, ch: 0, title: "Ink AK", sub: "Full auto: 10 rounds a second", gun: "ak", name: "Ink AK", mode: "Full auto", key: ["LMB", "hold"] },
  { id: "burst", a: 7.6, b: 11.6, ch: 0, title: "Ink Burst Rifle", sub: "3-round bursts, 0.07 s apart", gun: "burst", name: "Ink Burst Rifle", mode: "3 rounds per click", key: ["LMB", "click"] },
  { id: "shotgun", a: 11.6, b: 17.4, ch: 0, title: "Ink Shotgun", sub: "Blast, the pump 0.3 s later, its own reload", gun: "shotgun", name: "Ink Shotgun", mode: "Pump action · 8 pellets", key: ["LMB", "click"] },
  { id: "sniper", a: 17.4, b: 23.8, ch: 0, title: "Ink Sniper", sub: "Scope in, charge, full-charge ping, shot, bolt, reload", gun: "sniper", name: "Ink Sniper", mode: "Charge, then release", key: ["RMB", "scope"] },
  { id: "reload", a: 23.8, b: 27.4, ch: 1, title: "Reload", sub: "R on the Ink AK: mag out, mag in 1.6 s later", gun: "ak", name: "Ink AK", mode: "30 rounds · 1.6 s reload", key: ["R", "reload"] },
  { id: "switch", a: 27.4, b: 30.6, ch: 1, title: "Switch guns", sub: "Keys 1 / 2 or the mouse wheel", gun: "ak", name: "Ink AK", mode: "Slot 1", key: ["2", "next gun"] },
  { id: "zoom", a: 30.6, b: 34.0, ch: 1, title: "Aim down sights", sub: "Hold right mouse, then let go", gun: "ak", name: "Ink AK", mode: "Zoom: half the spread", key: ["RMB", "hold"] },
  { id: "empty", a: 34.0, b: 37.0, ch: 1, title: "Empty tank", sub: "Trigger pulled with no ink left", gun: "ak", name: "Ink AK", mode: "Ink arc empty", key: ["LMB", "click"] },
  { id: "inspect", a: 37.0, b: 41.0, ch: 1, title: "Inspect", sub: "V turns the gun over (live first-person capture)", key: ["V", "inspect"] },
  { id: "melee", a: 41.0, b: 47.0, ch: 2, title: "Quick melee", sub: "F: a swing, a hit on an enemy, a hit on a wall", gun: "ak", name: "Quick melee", mode: "Any gun", key: ["F", "melee"] },
  { id: "pistol", a: 47.0, b: 50.0, ch: 3, title: "Ink Pistol", sub: "One shot per click", gun: "pistol", name: "Ink Pistol", mode: "Semi-auto", key: ["LMB", "click"] },
  { id: "rpg", a: 50.0, b: 56.2, ch: 3, title: "Ink RPG", sub: "Launch (two layers), flight, explosion, mid-air burst", gun: "rpg", name: "Ink RPG", mode: "One rocket, 98 studs", key: ["LMB", "click"] },
  { id: "roller", a: 56.2, b: 61.0, ch: 3, title: "Swell Roller", sub: "A flick, then rolling along the ground", gun: "roller", name: "Swell Roller", mode: "Flick · hold to roll", key: ["LMB", "click"] },
  { id: "slosher", a: 61.0, b: 65.0, ch: 3, title: "Tidebucket Slosher", sub: "The throw, then the wave lands", gun: "slosher", name: "Tidebucket Slosher", mode: "Throw a wave", key: ["LMB", "click"] },
  { id: "splatling", a: 65.0, b: 71.4, ch: 3, title: "Gyre Splatling", sub: "Spin up, ready, the stream, wind down", gun: "splatling", name: "Gyre Splatling", mode: "Hold to spin, release", key: ["LMB", "hold"] },
  { id: "end", a: 71.4, b: 73.2, ch: -1 },
];
const DUR = 73.2;
const byId = Object.fromEntries(SC.map((s) => [s.id, s]));
const sceneAt = (t) => SC.find((s) => t >= s.a && t < s.b) || SC[SC.length - 1];

// event times
const T = {
  ak1: 3.0, ak2: 4.8,
  burst: [8.4, 9.1, 9.8, 10.5],
  sg: [12.4, 13.6], sgReload: 15.0,
  scope: 18.2, charge: 18.9, full: 19.45, snipe: 20.0, bolt: 20.22, unscope: 21.0, snReload: 21.7,
  rlStart: 24.4, rlEnd: 26.0,
  sw1: 28.2, sw2: 29.4,
  zIn: 31.3, zOut: 32.8,
  empty: [34.6, 35.1, 35.6],
  inspect: 37.6,
  swing0: 41.8, swing1: 43.3, hitBody: 43.42, swing2: 45.2, hitWall: 45.32,
  pistol: [47.7, 48.15, 48.6],
  rpg1: 50.7, boom1: 51.6, rpg2: 53.2, burst2: 54.4,
  flick: 56.9, roll: 58.0, rollEnd: 60.2,
  slosh: [61.7, 63.0], land: [62.3, 63.6],
  spin: 65.7, ready: 66.55, stream: 66.95, wind: 68.6,
};
const AK1 = [...Array(10)].map((_, k) => T.ak1 + k * 0.1);
const AK2 = [...Array(14)].map((_, k) => T.ak2 + k * 0.1);
const BURSTS = T.burst.flatMap((b) => [b, b + 0.07, b + 0.14]);
const STREAM = [...Array(24)].map((_, k) => T.stream + k * 0.066);

// ---------- sound ----------
const CUES = [];
const cue = (t, name, o = {}) => CUES.push({ t: +t.toFixed(3), name, gain: 0.8, ...o });
cue(T.ak1, "ShootShooter", { count: 10, every: 0.1, gain: 0.78 });
cue(T.ak2, "ShootShooter", { count: 14, every: 0.1, gain: 0.78, sub: "Ink AK full auto, sweeping across the ramp" });
T.burst.forEach((b) => cue(b, "ShootBurst", { count: 3, every: 0.07, gain: 0.8 }));
T.sg.forEach((b) => { cue(b, "ShootShotgun", { gain: 0.82 }); cue(b + 0.3, "BlasterPump", { gain: 0.75 }); });
cue(T.sgReload, "ShotgunReload", { gain: 0.78 });
cue(T.scope, "ScopeIn", { gain: 0.7 });
cue(T.charge, "ChargerCharge", { len: T.snipe - T.charge, gain: 0.55 });
cue(T.full, "ChargerFull", { gain: 0.72 });
cue(T.snipe, "ShootCharger", { gain: 0.85 });
cue(T.bolt, "SniperBolt", { gain: 0.78 });
cue(T.unscope, "ZoomOut", { gain: 0.62, sub: "Right mouse released: the sniper's scope comes down" });
cue(T.snReload, "SniperReload", { gain: 0.78 });
cue(T.rlStart, "ReloadStart", { gain: 0.72 });
cue(T.rlEnd, "ReloadEnd", { gain: 0.72 });
cue(T.sw1, "WeaponSwitch", { gain: 0.66, sub: "Key 2: Ink AK -> Ink Pistol" });
cue(T.sw2, "WeaponSwitch", { gain: 0.66, sub: "Key 1: back to the Ink AK" });
cue(T.zIn, "ZoomIn", { gain: 0.66 });
cue(T.zOut, "ZoomOut", { gain: 0.62 });
cue(T.empty[0], "EmptyClick", { count: 3, every: 0.5, gain: 0.66 });
cue(T.inspect, "InspectHandle", { gain: 0.7 });
cue(T.swing0, "MeleeSwing", { gain: 0.75, sub: "F: quick melee swing (a miss)" });
cue(T.swing1, "MeleeSwing", { gain: 0.75, pill: false });
cue(T.hitBody, "MeleeHitBody", { gain: 0.75 });
cue(T.swing2, "MeleeSwing", { gain: 0.75, pill: false });
cue(T.hitWall, "MeleeHitWall", { gain: 0.72 });
cue(T.pistol[0], "ShootPistol", { count: 3, every: 0.45, gain: 0.8 });
cue(T.rpg1, "ShootRocket", { gain: 0.82 });
cue(T.rpg1, "ShootBlaster", { gain: 0.72, pill: false });
cue(T.rpg1 + 0.05, "RocketFly", { len: T.boom1 - T.rpg1 - 0.05, gain: 0.55 });
cue(T.boom1, "RocketBoom", { gain: 0.84 });
cue(T.rpg2, "ShootRocket", { gain: 0.82, pill: false });
cue(T.rpg2, "ShootBlaster", { gain: 0.72, sub: "The RPG's second launch layer, with the launch" });
cue(T.rpg2 + 0.05, "RocketFly", { len: T.burst2 - T.rpg2 - 0.05, gain: 0.55, pill: false });
cue(T.burst2, "BlasterBoom", { gain: 0.8, sub: "The rocket reaches 98 studs and bursts in mid-air" });
cue(T.flick, "RollerFlick", { gain: 0.8 });
cue(T.roll, "RollLoop", { len: T.rollEnd - T.roll, gain: 0.55 });
T.slosh.forEach((s, i) => { cue(s, "SloshThrow", { gain: 0.78 }); cue(T.land[i], "SloshLand", { gain: 0.72 }); });
cue(T.spin, "SplatlingSpin", { len: T.ready - T.spin, gain: 0.55 });
cue(T.ready, "SplatlingReady", { gain: 0.72 });
cue(T.stream, "ShootSplatling", { count: 24, every: 0.066, gain: 0.66 });
cue(T.wind, "SplatlingWind", { gain: 0.72 });
CUES.sort((p, q) => p.t - q.t);

// ---------- world: the mirrored arena stills ----------
const GH_A = [972, 682], GH_B = [950, 786];            // gun hand / muzzle in the MIRRORED stills (arena1 / arena2)
const XH = [960, 540];
// the player in bg_arena1 (from tester_build world.js PLAYER_POLY), mirrored
const PLAYER_A = [[728, 704], [895, 706], [898, 701], [930, 699], [932, 687], [936, 679], [948, 677], [955, 684], [956, 697], [964, 710], [971, 735], [973, 752], [966, 771], [959, 777], [902, 782], [897, 790], [895, 880], [906, 953], [770, 953], [767, 900], [754, 885], [755, 835], [709, 833], [709, 723]].map(([x, y]) => [W - x, y]);
const ZOOM = (t, t0, t1, z0, z1, d = 0.22) => {   // zoom in at t0 over d, back out at t1 over 0.2
  if (t < t0) return z0; if (t1 !== undefined && t >= t1) return lerp(z1, z0, io(u01(t, t1, t1 + 0.2)));
  return lerp(z0, z1, io(u01(t, t0, t0 + d)));
};
function camParams(t) {
  const s = sceneAt(t), base = { key: "a", flip: true, z: 1.08, fx: 923, fy: 540, sx: 960, sy: 540, drift: 4, shake: [] };
  switch (s.id) {
    case "ak": return { ...base, z: 1.12, fx: 923 - 55 * io(u01(t, T.ak2, T.ak2 + 1.4)), shake: [...AK1, ...AK2].map((x) => ({ t0: x, amp: 2.5, dur: 0.08 })) };
    case "burst": { let fx = FXB[0]; for (let n = 1; n < 4; n++) fx = lerp(fx, FXB[n], io(u01(t, T.burst[n] - 0.4, T.burst[n] - 0.1)));
      return { ...base, z: 1.12, fx, shake: BURSTS.map((x) => ({ t0: x, amp: 3, dur: 0.08 })) }; }
    case "shotgun": return { ...base, z: 1.1, shake: T.sg.map((x) => ({ t0: x, amp: 10, dur: 0.22 })) };
    case "sniper": return { ...base, fy: 520, z: ZOOM(t, T.scope, T.unscope, 1.08, 1.8, 0.25), shake: [{ t0: T.snipe, amp: 12, dur: 0.25 }] };
    case "zoom": return { ...base, z: ZOOM(t, T.zIn, T.zOut, 1.08, 1.32, 0.2) };
    case "melee": if (t >= 44.4) return { ...base, key: "b", z: 1.1, fx: 960, fy: 560, shake: [{ t0: T.hitWall, amp: 9, dur: 0.22 }] };
      return { ...base, shake: [{ t0: T.hitBody, amp: 8, dur: 0.2 }] };
    case "pistol": return { ...base, z: 1.12, fx: 930 - 18 * io(u01(t, 47.2, 49.2)), shake: T.pistol.map((x) => ({ t0: x, amp: 4, dur: 0.1 })) };
    case "rpg": return { ...base, z: 1.12, fy: 520, shake: [{ t0: T.rpg1, amp: 7, dur: 0.2 }, { t0: T.boom1, amp: 16, dur: 0.4 }, { t0: T.rpg2, amp: 7, dur: 0.2 }, { t0: T.burst2, amp: 6, dur: 0.3 }] };
    case "roller": return { ...base, z: 1.08 + 0.1 * io(u01(t, T.roll, T.rollEnd)), shake: [{ t0: T.flick, amp: 6, dur: 0.2 }] };
    case "slosher": return { ...base, z: 1.1 };
    case "splatling": return { ...base, z: 1.12, fx: 923 - 40 * io(u01(t, T.stream, T.stream + 1.6)), shake: STREAM.map((x) => ({ t0: x, amp: 2, dur: 0.07 })) };
    default: return base;
  }
}
const FXB = [930, 885, 975, 905];
const camAt = (t) => { const p = camParams(t); return L.camera(p.key, t, p); };
// the world point under the crosshair at time ts (mirrored still coords) + a screen-px jitter
function aimAt(ts, jx = 0, jy = 0) { const c = camAt(ts); return [(XH[0] + jx - c.ox) / c.z, (XH[1] + jy - c.oy) / c.z]; }
const gunHand = (c, key) => c.p(...(key === "b" ? GH_B : GH_A));

// ---------- scene pieces ----------
const R = M.rand(77); const JIT = [...Array(64)].map(() => [R() - 0.5, R() - 0.5]);
// a list of rounds fired at times ts, each landing at aim(ts) + jitter, as streaks + splats
function rounds(g, t, c, key, list, { travel = 0.13, jit = 40, r = 26, squash = 0.55, width = 11, seed = 0, big = 1.2 } = {}) {
  const [gx, gy] = gunHand(c, key);
  list.forEach((ts, i) => {
    const [jx, jy] = JIT[(i + seed) % JIT.length];
    const [wx, wy] = aimAt(ts, jx * jit, jy * jit * 0.6); const [bx, by] = c.p(wx, wy);
    L.splat(g, t, ts + travel, bx, by, r * c.z, { seed: 100 + i + seed, squash, drops: 3 });
    L.round(g, t, ts, travel, gx, gy, bx, by, { width, big });
  });
}
function kickOf(t, list, amp = 1) { let k = 0; for (const s of list) { const d = t - s; if (d >= 0 && d < 0.5) k = Math.max(k, (d < 0.015 ? d / 0.015 : Math.exp(-(d - 0.015) / 0.07)) * amp); } return k; }
const pressed = (t, list, d = 0.14) => (list.some((s) => t >= s && t < s + d) ? 1 : 0);

// ---------- the gun card (top right) ----------
const CARD = { x: 1400, y: 92, w: 480, h: 322 };
function card(g, t, s, { gun = s.gun, name = s.name, mode = s.mode, key = s.key, press = 0, o = {}, slide = 0, alpha = 1 } = {}) {
  const inU = oc(u01(t, s.a, s.a + 0.3)); const a = alpha * inU * (1 - u01(t, s.b - 0.15, s.b));
  if (a <= 0) return;
  g.save(); g.globalAlpha *= a; g.translate((1 - inU) * 40, 0);
  const hh = gun ? CARD.h : 168;
  M.panel(g, CARD.x, CARD.y, CARD.w, hh, { r: 24, fill: "rgba(12,14,30,0.86)", line: "rgba(255,255,255,0.16)", lw: 2 });
  if (name) M.text(g, name, CARD.x + 26, CARD.y + 38, { size: 32, align: "left", maxW: CARD.w - 52 });
  if (mode) M.text(g, mode, CARD.x + 27, CARD.y + 74, { size: 21, align: "left", font: M.BODY, weight: 800, color: "rgba(200,208,224,0.9)" });
  if (gun) {
    g.save(); M.rrect(g, CARD.x + 8, CARD.y + 92, CARD.w - 16, 168, 16); g.clip();
    drawGun(g, gun, CARD.x + CARD.w / 2 + slide * 520, CARD.y + 178, GSCALE[gun] * 0.86, o);
    g.restore();
  }
  if (key) { M.keycap(g, key[0], CARD.x + 52, CARD.y + hh - 36, { size: 52, pressed: press });
    M.text(g, key[1], CARD.x + 92, CARD.y + hh - 32, { size: 26, align: "left", color: "#e4e8f2", font: M.BODY, weight: 800 }); }
  g.restore();
}

// ---------- scenes ----------
function sAK(g, t, s, c) {
  rounds(g, t, c, "a", AK1, { jit: 80, seed: 0 });
  rounds(g, t, c, "a", AK2, { jit: 80, seed: 20 });
  const all = [...AK1, ...AK2], fired = all.filter((x) => t >= x).length, firing = t >= T.ak1 - 0.03 && t < T.ak1 + 1.0 || t >= T.ak2 - 0.03 && t < T.ak2 + 1.4;
  L.xhair(g, ...XH, { spread: firing ? 1.5 : 1, ink: 1 - fired * 0.012 });
  card(g, t, s, { press: firing ? 1 : 0, o: { kick: kickOf(t, all, 0.8), rot: -0.04 } });
}
function sBurst(g, t, s, c) {
  rounds(g, t, c, "a", BURSTS, { jit: 26, seed: 5, travel: 0.08 });
  const fired = BURSTS.filter((x) => t >= x).length;
  L.xhair(g, ...XH, { spread: 1 + 0.4 * kickOf(t, BURSTS), ink: 1 - fired * 0.016 });
  card(g, t, s, { press: pressed(t, T.burst, 0.16), o: { kick: kickOf(t, BURSTS, 0.8), rot: -0.04 } });
}
function sShotgun(g, t, s, c) {
  const [gx, gy] = gunHand(c, "a");
  T.sg.forEach((ts, n) => {
    for (let i = 0; i < 8; i++) {
      const [jx, jy] = JIT[i + n * 8];
      const [wx, wy] = aimAt(ts, (i - 3.5) * 24 + jx * 26, jy * 44 + 12);
      const [bx, by] = c.p(wx, wy);
      L.splat(g, t, ts + 0.08, bx, by, 15 * c.z, { seed: 300 + i + n * 10, squash: 0.5, drops: 2, burst: i % 2 === 0 });
      if (t >= ts && t < ts + 0.1) L.streak(g, gx, gy, bx, by, (t - ts) / 0.08, C.ally, { width: 8, len: 0.7 });
    }
    L.muzzle(g, t, ts, gx, gy, C.ally, 1.6);
  });
  const fired = T.sg.filter((x) => t >= x).length, refill = u01(t, T.sgReload, T.sgReload + 2.2);
  L.xhair(g, ...XH, { spread: 1.7 + 0.6 * kickOf(t, T.sg), ink: t < T.sgReload ? 1 - fired * 0.17 : lerp(0.66, 1, refill) });
  const pumpE = T.sg.filter((x) => t >= x + 0.3).pop();
  const o = { kick: kickOf(t, T.sg, 1.3), rot: -0.04 };
  if (pumpE !== undefined) o.pump = Math.sin(Math.PI * u01(t, pumpE + 0.3, pumpE + 0.56));
  if (t >= T.sgReload - 0.2) o.shells = [0, 0.13, 0.26].map((d) => u01(t, T.sgReload + d - 0.12, T.sgReload + d + 0.04));
  const reloading = t >= T.sgReload - 0.1;
  card(g, t, s, { key: reloading ? ["R", "reload"] : s.key, press: reloading ? pressed(t, [T.sgReload]) : pressed(t, T.sg), mode: reloading ? "Reload: 6 shells, 2.2 s" : s.mode, o });
  if (t >= T.sg[0] + 0.28 && t < T.sg[1] + 1.0) L.chip(g, "pump", CARD.x + CARD.w / 2 + 40, CARD.y + 246, { size: 22, h: 34, alpha: (o.pump || 0) > 0.05 ? 1 : 0.0 });
}
function sSniper(g, t, s, c) {
  const [gx, gy] = gunHand(c, "a");
  const [wx, wy] = aimAt(T.snipe, 0, 0); const [bx, by] = c.p(wx, wy);
  const cu = t >= T.charge && t < T.snipe ? u01(t, T.charge, T.full) : -1;
  // charge laser in your ink
  if (cu >= 0) { g.save(); g.globalAlpha = 0.35 + 0.35 * cu + (cu >= 1 ? 0.2 * Math.sin(t * 40) : 0); g.strokeStyle = C.ally; g.lineWidth = 3; g.beginPath(); g.moveTo(gx, gy); g.lineTo(bx, by); g.stroke(); g.restore(); M.glow(g, gx, gy, 20 + 30 * cu, C.ally, 0.5); }
  // the shot: a thick beam, big splat
  L.splat(g, t, T.snipe + 0.05, bx, by, 34 * c.z / 1.3, { seed: 51, squash: 0.6, drops: 6 });
  if (t >= T.snipe && t < T.snipe + 0.3) { const u = u01(t, T.snipe, T.snipe + 0.3); g.save(); g.globalAlpha = 1 - u; g.strokeStyle = "#fff"; g.lineWidth = 16 * (1 - u) + 2; g.lineCap = "round"; g.beginPath(); g.moveTo(gx, gy); g.lineTo(bx, by); g.stroke(); g.strokeStyle = C.ally; g.lineWidth = 8 * (1 - u) + 1; g.stroke(); g.restore(); }
  L.muzzle(g, t, T.snipe, gx, gy, C.ally, 1.8);
  const full = t >= T.full && t < T.snipe;
  if (full) M.ring(g, ...XH, 30 + 30 * oc(u01(t, T.full, T.full + 0.35)), { lw: 4, color: "#fff", alpha: 1 - u01(t, T.full, T.full + 0.35) });
  const refill = u01(t, T.snReload, T.snReload + 2.4);
  L.xhair(g, ...XH, { spread: t >= T.scope && t < T.unscope ? 0.25 : 0.8, charge: cu >= 0 ? cu : -1, ink: t < T.snipe ? 1 : t < T.snReload ? 0.8 : lerp(0.8, 1, refill) });
  // card: key hint per phase, bolt + reload on the silhouette
  const o = { kick: kickOf(t, [T.snipe], 1.4), rot: -0.04 };
  o.bolt = clamp(u01(t, T.bolt, T.bolt + 0.08) - u01(t, T.bolt + 0.2, T.bolt + 0.3), 0, 1);
  if (t >= T.snReload) o.bolt = clamp(u01(t, T.snReload, T.snReload + 0.12) - u01(t, T.snReload + 0.55, T.snReload + 0.68), 0, 1);
  let key = s.key, press = pressed(t, [T.scope]), mode = s.mode;
  if (t >= T.charge - 0.2 && t < T.unscope - 0.2) { key = ["LMB", "hold, release"]; press = t >= T.charge && t < T.snipe ? 1 : 0; }
  if (t >= T.unscope - 0.2 && t < T.snReload - 0.15) { key = ["RMB", "let go"]; press = 0; }
  if (t >= T.snReload - 0.15) { key = ["R", "reload"]; press = pressed(t, [T.snReload]); mode = "5 rounds · 2.4 s reload"; }
  card(g, t, s, { key, press, mode, o });
  if (t >= T.bolt - 0.02 && t < T.bolt + 0.9) L.chip(g, "bolt", CARD.x + 190, CARD.y + 246, { size: 22, h: 34, alpha: 1 - u01(t, T.bolt + 0.6, T.bolt + 0.9) });
}
function sReload(g, t, s) {
  const ink = t < T.rlStart ? 0.12 : lerp(0.12, 1, u01(t, T.rlStart + 0.1, T.rlEnd));
  L.xhair(g, ...XH, { ink });
  const o = { rot: -0.04, mag: clamp(u01(t, T.rlStart, T.rlStart + 0.18) - u01(t, T.rlEnd - 0.14, T.rlEnd), 0, 1) };
  card(g, t, s, { press: pressed(t, [T.rlStart]), o });
  if (t >= T.rlStart) L.chip(g, t < T.rlEnd ? "mag out" : "mag in", CARD.x + 300, CARD.y + 290, { size: 22, h: 34, alpha: 1 - u01(t, T.rlEnd + 0.9, T.rlEnd + 1.2) });
}
function sSwitch(g, t, s) {
  // card slides the AK out and the pistol in (and back); the crosshair's lines shrink away and grow back
  const sw = (ts) => clamp((t - ts) / 0.28, 0, 1);
  const u1 = sw(T.sw1), u2 = sw(T.sw2);
  const linesOf = (ts) => { const d = t - ts; if (d < 0 || d > 0.4) return 1; return d < 0.12 ? 1 - d / 0.12 : oc((d - 0.12) / 0.28); };
  L.xhair(g, ...XH, { lines: Math.min(linesOf(T.sw1), linesOf(T.sw2)), spread: t >= T.sw1 + 0.12 && t < T.sw2 + 0.12 ? 0.7 : 1, ink: 1 });
  let gun = "ak", name = "Ink AK", mode = "Slot 1", slide = 0, key = ["2", "next gun"], press = pressed(t, [T.sw1]);
  if (t >= T.sw1) { const out = u1 < 0.5; gun = out ? "ak" : "pistol"; slide = out ? -oc(u1 * 2) : 1 - oc((u1 - 0.5) * 2); name = "Ink Pistol"; mode = "Slot 2"; key = ["1", "back"]; press = pressed(t, [T.sw2]); }
  if (t >= T.sw2) { const out = u2 < 0.5; gun = out ? "pistol" : "ak"; slide = out ? -oc(u2 * 2) : 1 - oc((u2 - 0.5) * 2); name = "Ink AK"; mode = "Slot 1"; }
  card(g, t, s, { gun, name, mode, key, press, slide, o: { rot: -0.04 } });
}
function sZoom(g, t, s) {
  const zu = t < T.zOut ? io(u01(t, T.zIn, T.zIn + 0.2)) : 1 - io(u01(t, T.zOut, T.zOut + 0.2));
  if (zu > 0) M.vignette(g, 0.25 * zu);
  L.xhair(g, ...XH, { spread: lerp(1, 0.5, zu), ink: 1 });
  card(g, t, s, { press: t >= T.zIn && t < T.zOut ? 1 : 0, mode: zu > 0.5 ? "Zoomed: half the spread" : "Zoom: hold right mouse", o: { rot: -0.04 } });
}
function sEmpty(g, t, s, c) {
  const [gx, gy] = gunHand(c, "a");
  T.empty.forEach((e, i) => M.burst(g, t, e, gx, gy, { n: 6, speed: 120, life: 0.35, size: 7, color: L.IMMUNE, seed: 70 + i, gravity: -60, kind: "bubble" }));
  L.xhair(g, ...XH, { ink: 0 });
  card(g, t, s, { press: pressed(t, T.empty, 0.12), o: { rot: -0.04, kick: kickOf(t, T.empty, 0.15) } });
  if (t >= T.empty[0]) L.chip(g, "no ink: a dry click", CARD.x + CARD.w / 2, CARD.y + CARD.h + 34, { size: 22, h: 36, alpha: 1 - u01(t, s.b - 0.4, s.b - 0.15) });
}
// first-person inspect: the live capture's 8 key poses, cross-faded at their capture times
const POSE_T = [0, 0.4, 1.0, 1.5, 1.6, 2.0, 2.4, 2.7, 3.0];
function sInspect(g, t, s) {
  const d = t - T.inspect;
  let i = 0; for (let k = 0; k < POSE_T.length; k++) if (d >= POSE_T[k]) i = k;
  const cur = i % 8, nxt = (i + 1) % 8, span = (POSE_T[i + 1] ?? 99) - POSE_T[i];
  const fade = d < 0 ? 0 : clamp((d - POSE_T[i] - (span - Math.min(0.22, span * 0.7))) / Math.min(0.22, span * 0.7), 0, 1);
  const z = 1.02 + 0.01 * Math.sin(t * 0.7);
  L.full(g, "fp" + (d < 0 ? 0 : cur), 1, { z }); if (fade > 0 && d < 3.0) L.full(g, "fp" + nxt, fade, { z });
  M.vignette(g, 0.3);
  card(g, t, s, { press: pressed(t, [T.inspect], 0.2), name: "Inspect", mode: "Live first-person capture" });
}
function swipe(g, t, t0, cx, cy, r, { from = -0.2, to = 2.6, dur = 0.2, color = "#ffffff", squash = 0.42 } = {}) {
  const d = t - t0; if (d < 0 || d > dur + 0.3) return;
  const u = clamp(d / dur, 0, 1), fade = 1 - u01(d, dur, dur + 0.3), head = lerp(from, to, oc(u)), tail = lerp(from, to, oc(clamp(u - 0.45, 0, 1)));
  g.save(); g.lineCap = "round"; g.translate(cx, cy); g.scale(1, squash); cx = 0; cy = 0;
  for (let k = 0; k < 10; k++) { const a0 = lerp(tail, head, k / 10), a1 = lerp(tail, head, (k + 1) / 10);
    g.globalAlpha = fade * (0.15 + 0.85 * (k + 1) / 10); g.strokeStyle = k > 6 ? color : M.hexA(C.ally, 0.9); g.lineWidth = 6 + 20 * (k + 1) / 10;
    g.beginPath(); g.arc(cx, cy, r, a0, a1, to < from); g.stroke(); }
  g.restore();
}
const MELEE_HIT = [{ t: T.hitBody, dmg: 50 }];
function sMelee(g, t, s, c) {
  if (t < 44.4) {
    // an enemy walks in from the left, gets hit, is knocked back
    const ex0 = 640, ex1 = 860;
    let ex = lerp(ex0, ex1, oc(u01(t, 42.1, 43.05))), lean = 0;
    if (t >= T.hitBody) { const k = oc(u01(t, T.hitBody, T.hitBody + 0.35)); ex = ex1 - 70 * k; lean = -0.35 * Math.sin(Math.PI * u01(t, T.hitBody, T.hitBody + 0.5)); }
    const [px, py] = c.p(ex, 760), s0 = 0.85 * c.z;
    const bob = t > 42.1 && t < 43.05 ? 6 * Math.abs(Math.sin(t * 13)) : 0;
    const flash = t >= T.hitBody && t < T.hitBody + 0.12 ? 1 - (t - T.hitBody) / 0.12 : 0;
    L.enemy(g, px, py - 58 * s0 - bob, s0, { alpha: u01(t, 41.9, 42.2), lean, flash });
    const [cx, cy] = L.chestOf(px, py - 58 * s0, s0);
    L.sparks(g, t, T.hitBody, cx + 10, cy, { seed: 41 });
    M.burst(g, t, T.hitBody, cx, cy, { n: 12, speed: 520, life: 0.45, size: 9, color: C.ally, seed: 42, gravity: 1200, dir: Math.PI, spread: 1.6 });
    const [sx, sy] = L.shoulderOf(px, py - 58 * s0, s0);
    L.hitNumber(g, t, MELEE_HIT, sx - 6, sy, cx, cy, { seed: 9 });
    const [hx, hy] = gunHand(c, "a");
    swipe(g, t, T.swing0, hx - 90, hy - 40, 250, { from: 0.25, to: -Math.PI - 0.25 });
    swipe(g, t, T.swing1, hx - 90, hy - 40, 250, { from: 0.25, to: -Math.PI - 0.25 });
    L.xhair(g, ...XH, { ink: 1 });
    if (t >= T.swing0 && t < T.swing0 + 1.0) L.chip(g, "a miss", hx - 120, hy - 190, { size: 24, alpha: 1 - u01(t, T.swing0 + 0.7, T.swing0 + 1.0) });
  } else {
    // the low wall on your right: the swing lands on it
    const [wx, wy] = c.p(1520, 590), [hx, hy] = gunHand(c, "b");
    swipe(g, t, T.swing2, hx + 200, hy - 40, 260, { from: Math.PI + 0.25, to: Math.PI * 2 + 0.35 });
    L.splat(g, t, T.hitWall, wx, wy, 46 * c.z, { seed: 61, squash: 0.85, drops: 6, rot: 0.3 });
    M.burst(g, t, T.hitWall, wx, wy, { n: 14, speed: 520, life: 0.4, size: 8, color: "#e9edf4", seed: 63, gravity: 1300, kind: "spark", dir: Math.PI, spread: 2.2 });
    L.xhair(g, ...XH, { ink: 1 });
    if (t >= T.hitWall) L.chip(g, "the wall", wx - 40, wy - 90, { size: 24, alpha: u01(t, T.hitWall, T.hitWall + 0.1) * (1 - u01(t, s.b - 0.5, s.b - 0.2)) });
  }
  const swings = [T.swing0, T.swing1, T.swing2];
  card(g, t, s, { press: pressed(t, swings, 0.14), o: { rot: -0.04 - 0.5 * Math.max(...swings.map((w) => M.pulse(t, w, 0.3))) } });
}
function sPistol(g, t, s, c) {
  rounds(g, t, c, "a", T.pistol, { jit: 20, seed: 40, travel: 0.09, r: 22 });
  L.xhair(g, ...XH, { spread: 0.8 + 0.6 * kickOf(t, T.pistol), ink: 1 - T.pistol.filter((x) => t >= x).length * 0.03 });
  card(g, t, s, { press: pressed(t, T.pistol, 0.1), o: { kick: kickOf(t, T.pistol, 0.9), rot: -0.04 } });
}
function rocketAt(g, x, y, a, sc) {
  g.save(); g.translate(x, y); g.rotate(a); g.scale(sc, sc);
  M.glow(g, -44, 0, 40, C.ally, 0.9);
  M.rrect(g, -40, -12, 52, 24, 8); g.fillStyle = "#eef0f7"; g.fill();
  g.beginPath(); g.moveTo(10, -14); g.lineTo(30, -14); g.lineTo(56, 0); g.lineTo(30, 14); g.lineTo(10, 14); g.closePath(); g.fillStyle = C.ally; g.fill();
  g.fillStyle = "#b6bbcf"; g.beginPath(); g.moveTo(-40, -12); g.lineTo(-54, -26); g.lineTo(-28, -12); g.fill(); g.beginPath(); g.moveTo(-40, 12); g.lineTo(-54, 26); g.lineTo(-28, 12); g.fill();
  g.restore();
}
function flight(g, t, ts, te, c, from, toW, { arc = 30 } = {}) {
  if (t < ts || t >= te) return null;
  const [bx, by] = c.p(...toW), p = Math.pow(u01(t, ts, te), 1.15);
  const pos = (q) => [lerp(from[0], bx, q), lerp(from[1], by, q) - Math.sin(Math.PI * q) * arc];
  for (let k = 16; k >= 1; k--) { const q = p - k * 0.025; if (q <= 0) continue; const [x, y] = pos(q); M.dot(g, x, y, lerp(13, 4, q) * (1 + k * 0.1), "#dfe3ee", 0.35 * (1 - k / 17)); }
  const [x, y] = pos(p), [x2, y2] = pos(Math.min(1, p + 0.01));
  rocketAt(g, x, y, Math.atan2(y2 - y, x2 - x), lerp(0.9, 0.3, p));
  return [x, y];
}
function boom(g, t, tb, x, y, r, { squash = 0.55, seed = 7, air = false } = {}) {
  const d = t - tb; if (d < 0) return;
  M.glow(g, x, y, r * 2.6, C.ally, 0.8 * Math.max(0, 1 - d / 0.35));
  M.glow(g, x, y, r * 1.2, "#ffffff", 0.8 * Math.max(0, 1 - d / 0.15));
  M.ring(g, x, y, r * 0.5 + r * 1.6 * oc(clamp(d / 0.45, 0, 1)), { lw: 8, color: "#fff", alpha: 0.75 * (1 - clamp(d / 0.45, 0, 1)) });
  if (air) {
    const fade = 1 - u01(d, 0.35, 0.9);
    M.inkSplat(g, x, y + d * 40, r, C.ally, { seed, grow: K.land(d, K.Presets.Splat, 1).s * (1 + 0.3 * u01(d, 0.1, 0.9)), alpha: fade, drops: 9 });
    M.burst(g, t, tb, x, y, { n: 26, speed: 520, life: 1.0, size: 10, color: C.ally, seed: seed + 3, gravity: 900 });
  } else {
    M.inkSplat(g, x, y, r, C.ally, { seed, grow: K.land(d, K.Presets.Splat, 1).s, squash, drops: 8 });
    M.burst(g, t, tb, x, y - 10, { n: 24, speed: 640, life: 0.7, size: 11, color: C.ally, seed: seed + 3, gravity: 1300 });
  }
}
function sRPG(g, t, s, c) {
  const [gx, gy] = gunHand(c, "a");
  const w1 = aimAt(T.rpg1), w2 = aimAt(T.rpg2, -230, -150);
  // rocket 1: hits the ramp
  const p1 = flight(g, t, T.rpg1, T.boom1, c, [gx, gy], w1, { arc: 20 });
  { const [bx, by] = c.p(...w1); boom(g, t, T.boom1, bx, by, 80 * c.z / 1.12, { seed: 11 }); }
  // rocket 2: aimed up, bursts in mid-air at the end of its 98 studs
  flight(g, t, T.rpg2, T.burst2, c, [gx, gy], w2, { arc: 0 });
  { const [bx, by] = c.p(...w2); boom(g, t, T.burst2, bx, by, 70, { seed: 13, air: true }); if (t >= T.burst2) L.chip(g, "mid-air burst", bx - 40, by + 150, { size: 24, alpha: u01(t, T.burst2, T.burst2 + 0.1) * (1 - u01(t, s.b - 0.4, s.b - 0.15)) }); }
  [T.rpg1, T.rpg2].forEach((ts, i) => { L.muzzle(g, t, ts, gx, gy, C.ally, 2.2); M.burst(g, t, ts, gx + 40, gy + 20, { n: 10, speed: 260, life: 0.6, size: 14, color: "#d9dde9", seed: 90 + i, gravity: -80, kind: "bubble", dir: 0.2, spread: 1.2 }); });
  const loaded = !(t >= T.rpg1 && t < 52.6) && !(t >= T.rpg2);
  L.xhair(g, ...XH, { ink: t < T.rpg1 ? 1 : t < 52.6 ? lerp(0.5, 1, u01(t, T.rpg1 + 0.3, 52.6)) : t < T.rpg2 ? 1 : 0.5 });
  card(g, t, s, { press: pressed(t, [T.rpg1, T.rpg2], 0.14), o: { kick: kickOf(t, [T.rpg1, T.rpg2], 1.4), rot: -0.04, fired: !loaded } });
  if (p1 && t >= T.rpg1 + 0.12) L.chip(g, "in flight", p1[0] - 110, p1[1] - 70, { size: 22, h: 36 });
}
function sRoller(g, t, s, c) {
  const [gx, gy] = gunHand(c, "a");
  // the flick: 9 drops in a flat fan, landing on the floor ahead
  for (let i = 0; i < 9; i++) {
    const [wx, wy] = aimAt(T.flick, (i - 4) * 70, 120 + Math.abs(i - 4) * 6), [bx, by] = c.p(wx, wy);
    const tl = T.flick + 0.22 + Math.abs(i - 4) * 0.012;
    if (t >= T.flick + 0.04 && t < tl) { const u = u01(t, T.flick + 0.04, tl); M.dot(g, lerp(gx, bx, u), lerp(gy, by, u) - Math.sin(Math.PI * u) * 60, 12 * (1 - u * 0.5), C.ally); }
    L.splat(g, t, tl, bx, by, 24 * c.z, { seed: 500 + i, squash: 0.4, drops: 2, burst: i % 3 === 0 });
  }
  // rolling: a fresh wet strip under the drum and back under you, spray off the drum; the player is redrawn on top
  if (t >= T.roll) {
    const ru = u01(t, T.roll, T.roll + 0.35), fade = 1 - u01(t, s.b - 0.3, s.b);
    const [lx, ly] = c.p(W - 900, 935), [rx, ry] = c.p(W - 690, 935);
    g.save(); g.globalAlpha = ru * fade;
    const sg = g.createLinearGradient(0, ly - 20, 0, H); sg.addColorStop(0, M.hexA(C.ally, 0.95)); sg.addColorStop(1, M.hexA(C.ally, 0.85));
    g.fillStyle = sg; g.beginPath(); g.moveTo(lx - 30, ly - 28); g.lineTo(rx + 30, ry - 28); g.lineTo(rx + 260, H + 10); g.lineTo(lx - 260, H + 10); g.closePath(); g.fill();
    g.fillStyle = "rgba(255,255,255,0.22)"; for (let k = 0; k < 5; k++) { const y = ly + ((k * 47 + (t - T.roll) * 420) % 160); g.fillRect(lerp(lx - 30, lx - 200, (y - ly) / 160), y, lerp(rx - lx + 60, rx - lx + 400, (y - ly) / 160) * 0.18, 4); }
    // the drum, just ahead of your feet
    M.rrect(g, lx - 40, ly - 60, rx - lx + 80, 44, 18); g.fillStyle = "#eef0f7"; g.fill();
    g.save(); M.rrect(g, lx - 40, ly - 60, rx - lx + 80, 44, 18); g.clip(); for (let k = -1; k < 4; k++) { const y = ly - 60 + ((k + (t * 3.2) % 1)) * 14; g.fillStyle = C.ally; g.fillRect(lx - 40, y, rx - lx + 80, 5); } g.restore();
    g.restore();
    for (let k = 0; k < 6; k++) M.burst(g, t, T.roll + 0.1 + k * 0.33, (lx + rx) / 2, ly - 50, { n: 8, speed: 380, life: 0.4, size: 7, color: C.ally, seed: 600 + k, gravity: 1300, dir: -Math.PI / 2, spread: 2.2 });
  }
  if (t >= T.roll) { g.save(); g.beginPath(); PLAYER_A.forEach(([x, y], i) => { const [px, py] = c.p(x, y); i ? g.lineTo(px, py) : g.moveTo(px, py); }); g.closePath(); g.clip(); c.draw(g); g.restore(); }
  L.muzzle(g, t, T.flick, gx, gy, C.ally, 1.2);
  L.xhair(g, ...XH, { ink: t < T.flick ? 1 : t < T.roll ? 0.92 : lerp(0.92, 0.6, u01(t, T.roll, T.rollEnd)) });
  const o = { rot: -0.04 + 0.6 * M.pulse(t, T.flick - 0.1, 0.35) * (t < T.flick ? -0.6 : 1), roll: t >= T.roll && t < T.rollEnd ? (t - T.roll) * 3 : 0 };
  card(g, t, s, { press: t >= T.flick && t < T.flick + 0.15 || t >= T.roll && t < T.rollEnd ? 1 : 0, key: t >= T.roll - 0.3 ? ["LMB", "hold to roll"] : s.key, o });
}
function sSlosher(g, t, s, c) {
  const [gx, gy] = gunHand(c, "a");
  T.slosh.forEach((ts, i) => {
    const tl = T.land[i], [wx, wy] = aimAt(ts, i ? -420 : -250, i ? 130 : 70), [bx, by] = c.p(wx, wy);
    const t0 = ts + 0.06;
    if (t >= t0 && t < tl) {
      const u = u01(t, t0, tl), x = lerp(gx, bx, u), y = lerp(gy, by, u) - Math.sin(Math.PI * u) * 240;
      for (let k = 1; k < 8; k++) { const q = u - k * 0.03; if (q <= 0) continue; M.dot(g, lerp(gx, bx, q), lerp(gy, by, q) - Math.sin(Math.PI * q) * 240, 16 - k * 1.6, C.ally, 0.9); }
      M.glow(g, x, y, 70, "#ffffff", 0.25); M.inkSplat(g, x, y, 44 * (1 - 0.35 * u), C.ally, { seed: 70 + i, grow: 1, drops: 3, rot: t * 4 });
    }
    L.splat(g, t, tl, bx, by, 70 * c.z, { seed: 700 + i, squash: 0.32, drops: 7 });
    M.burst(g, t, tl, bx, by, { n: 18, speed: 420, life: 0.5, size: 9, color: C.ally, seed: 710 + i, gravity: 1400, spread: 2.0 });
  });
  L.xhair(g, ...XH, { ink: 1 - T.slosh.filter((x) => t >= x).length * 0.12 });
  const heave = Math.max(...T.slosh.map((x) => M.pulse(t, x - 0.13, 0.45)));
  const empty = T.slosh.some((x) => t >= x + 0.05 && t < x + 0.5);
  card(g, t, s, { press: pressed(t, T.slosh, 0.14), o: { rot: -0.9 * heave, ink: empty ? 0 : 1 } });
}
function sSplatling(g, t, s, c) {
  rounds(g, t, c, "a", STREAM, { jit: 70, seed: 30, travel: 0.12, r: 22, width: 9 });
  const charging = t >= T.spin && t < T.stream, cu = charging ? u01(t, T.spin, T.ready) : -1;
  if (t >= T.ready && t < T.ready + 0.4) M.ring(g, ...XH, 30 + 34 * oc(u01(t, T.ready, T.ready + 0.4)), { lw: 4, color: "#fff", alpha: 1 - u01(t, T.ready, T.ready + 0.4) });
  const fired = STREAM.filter((x) => t >= x).length;
  L.xhair(g, ...XH, { spread: fired && t < T.wind ? 1.4 : 1, charge: cu, ink: 1 - fired * 0.012 });
  // barrel spin phase: accelerate through the spin-up, full speed in the stream, slow down after the wind-down
  const v = (tt) => (tt < T.spin ? 0 : tt < T.ready ? 9 * u01(tt, T.spin, T.ready) : tt < T.wind ? 9 : 9 * (1 - u01(tt, T.wind, T.wind + 0.7)));
  let ph = 0; for (let tt = T.spin; tt < t; tt += 1 / 60) ph += v(tt) / 60;
  card(g, t, s, { press: t >= T.spin && t < T.stream ? 1 : 0, key: t >= T.stream - 0.2 ? ["LMB", "release: stream"] : s.key, o: { spin: ph, kick: kickOf(t, STREAM, 0.35), rot: -0.04 } });
}
function sEnd(g, t, s) {
  const a = u01(t, s.a, s.a + 0.3);
  g.save(); g.globalAlpha = a; g.fillStyle = "rgba(8,10,24,0.78)"; g.fillRect(0, 0, W, H); g.restore();
  M.text(g, "Gun sounds", W / 2, 420, { size: 80, stroke: 10, alpha: a });
  M.text(g, "35 cues · loadout guns · handling · quick melee · Gun Game guns", W / 2, 510, { size: 30, font: M.BODY, weight: 800, color: "rgba(255,255,255,0.88)", alpha: a });
}

const DRAW = { ak: sAK, burst: sBurst, shotgun: sShotgun, sniper: sSniper, reload: sReload, switch: sSwitch, zoom: sZoom, empty: sEmpty, inspect: sInspect, melee: sMelee, pistol: sPistol, rpg: sRPG, roller: sRoller, slosher: sSlosher, splatling: sSplatling, end: sEnd };
const CUTS = [37.0, 41.0, 44.4, 47.0];

M.scene("sfx_guns", DUR, (t, g) => {
  const s = sceneAt(t);
  const c = s.id === "end" ? camAt(SC[SC.length - 2].b - 0.01) : camAt(t);
  if (s.id !== "inspect") { c.draw(g); M.vignette(g, 0.28); }
  DRAW[s.id](g, t, s, c);
  L.dip(g, t, CUTS);
  if (s.ch >= 0) S.header(g, t, { badge: BADGE[s.ch], title: s.title, sub: s.sub, chapters: CH, at: s.ch, t0: s.a });
  S.feed(g, t, CUES);
  M.titleCard(g, t, { cat: "SFX", title: "Gun sounds", sub: "The 4 loadout guns, handling, quick melee, the Gun Game guns", dur: 2.0 });
}, { cues: CUES });
