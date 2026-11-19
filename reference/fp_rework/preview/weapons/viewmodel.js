// viewmodel.js — the first-person gun animation sets (fp-weapon-anims, 2026-10-20).
// gunPose(gunId, s, t) -> { pos, rot, arms, gunFx } in CAMERA space (studs; x right, y up, -z forward;
// rot = [pitch, yaw, roll] deg, Euler "YXZ"; +pitch = barrel up, +yaw = barrel turned left, +roll = top leans left).
// vmStep(s, h) runs inside the engine's fixed 1/240 s loop and keeps this module's own springs in s.vm, so every
// frame is a pure function of t. Layers, in order: hip -> idle breath -> stride bob -> move lag -> look sway ->
// air / landing -> sprint -> slide -> ADS -> equip / holster -> reload -> fire (per class) -> grenade -> melee.
//
// Numbers marked "game" are today's WeaponConfig / SubWeaponConfig / MeleeConfig (mirrors 2026-10-13..16, matched to
// code_map/MAP.md); "ref1" / "ref2" are measured in analysis/REF.md; everything else is this plan's proposal.
import { SPEC } from "./guns.js";
import { T as ENGINE_T } from "../engine/sim.js";

const D2R = Math.PI / 180;
const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
const lerp = (a, b, u) => a + (b - a) * u;
const sm = (u) => { u = clamp(u, 0, 1); return u * u * u * (u * (u * 6 - 15) + 10); };   // smootherstep
const outCubic = (u) => 1 - Math.pow(1 - clamp(u, 0, 1), 3);
const win = (x, a, b) => clamp((x - a) / (b - a), 0, 1);
// a critically damped spring's response to a hit at tau = 0, peak 1 at tau = tp (no overshoot)
const kick = (tau, tp) => (tau <= 0 ? 0 : (tau / tp) * Math.exp(1 - tau / tp));
// ref1's heavy-shot shape: snap up over tr, hold th, ease home over td (smootherstep, no overshoot)
const heavy = (tau, tr, th, td) => (tau <= 0 ? 0 : tau < tr ? outCubic(tau / tr) : tau < tr + th ? 1 : 1 - sm((tau - tr - th) / td));
function rng(seed) { let s = (Math.floor(seed) * 2654435761) >>> 0 || 1; return () => { s ^= s << 13; s >>>= 0; s ^= s >> 17; s ^= s << 5; s >>>= 0; return s / 4294967296; }; }

// ------------------------------------------------------------------ firing table for the engine (sim.js GUN_META)
// game: FireInterval, Burst.ShotInterval, Pellets, ChargeTime, Magazine.ReloadTime / Size / InkPerRound, Zoom.FovKick
// (zoomH = the FP 88.5° v FOV + FovKick, as horizontal degrees at 16:9), landing range of a level shot (straight-shots).
const R2D = 180 / Math.PI;
const vOf = (h) => 2 * Math.atan(Math.tan((h * D2R) / 2) / (16 / 9)) * R2D, hOf = (v) => 2 * Math.atan(Math.tan((v * D2R) / 2) * (16 / 9)) * R2D;
// ADS zoom (lead DX9 ★ A, same formula as hud/index.js zoomedFov): first person keeps each gun's THIRD-PERSON
// magnification (3P base 52.1° v, zoomed 52.1 + 0.8 × Zoom.FovKick), applied to the live FP base FOV (engine T.cam.fovH);
// the Ink Sniper's scope is an absolute 20.1° v (today's 3P scoped picture).
const TP_BASE = 52.1;
const zoomH = (kick) => {
  const base = vOf((ENGINE_T && ENGINE_T.cam && ENGINE_T.cam.fovH) || 112); const tpZ = TP_BASE + 0.8 * kick;
  if (kick <= -40) return hOf(tpZ);
  const mag = Math.tan((TP_BASE / 2) * D2R) / Math.tan((tpZ / 2) * D2R);
  return hOf(2 * Math.atan(Math.tan((base / 2) * D2R) / mag) * R2D);
};
const gun = (o, kick) => Object.defineProperty(o, "zoomH", { get: () => zoomH(kick), enumerable: true });
// recoil = the CAMERA kick (the engine's spring, ζ 1, peaks at recoil / e): today's AddRecoil only — AK / Burst / Pistol 0,
// Shotgun 0.014 (≈ 0.74° peak), RPG 0.03 (≈ 1.58°), Sniper 0.005 (≈ 0.26°). The visible kick is on the gun (ANIM.recoil).
export const META = {
  InkAK:         gun({ mode: "auto",   rpm: 600, spread: 2.2, recoil: 0, dmg: 34, ink: 1,    range: 109, reload: 1.6, mag: 30, speed: 160, fovKick: -18 }, -18),
  InkBurstRifle: gun({ mode: "burst",  rpm: 857, burst: 3, burstGap: 0.3, spread: 1.4, recoil: 0, dmg: 40, ink: 1.25, range: 128, reload: 1.8, mag: 24, speed: 184, fovKick: -26 }, -26),
  InkShotgun:    gun({ mode: "semi",   rpm: 100, pellets: 8, spread: 7, recoil: 2.0, dmg: 16, ink: 5,  range: 52, reload: 2.2, mag: 6, speed: 165, fovKick: -10 }, -10),
  InkSniper:     gun({ mode: "charge", rpm: 171, charge: 0.55, spread: 0.2, recoil: 0.7, dmg: 120, ink: 6, range: 138, reload: 2.4, mag: 5, speed: 0, fovKick: -40 }, -40),
  InkRPG:        gun({ mode: "semi",   rpm: 27,  rocket: true, spread: 0.5, recoil: 4.3, dmg: 150, ink: 25, range: 98, reload: 2.0, mag: 1, speed: 82, autoReloadDelay: 0.2, fovKick: -16 }, -16),
  InkPistol:     gun({ mode: "semi",   rpm: 400, spread: 1.6, recoil: 0, dmg: 32, ink: 1.5,  range: 100, reload: 1.1, mag: 12, speed: 154, fovKick: -14 }, -14),
};
// viewmodel FOV lock: every pose is authored at 88.5° v (today's FP FOV); at another FOV the pose's DEPTH (z) scales by
// k = tan(44.25°)/tan(fov/2): x / (−k·z·tan(fov/2)) = x / (−z·tan(44.25°)), so the grip keeps its spot on screen and the
// gun keeps its size (ADS zoom and a narrower base FOV don't balloon it). In Roblox: ViewGun.Offset.Z × k every frame.
export const FOV_REF = 88.5;
export const fovLock = (fovV) => Math.tan((FOV_REF * D2R) / 2) / Math.tan(((fovV || FOV_REF) * D2R) / 2);
export const GRENADE = { speed: 72, pitchOffset: 16, upBoost: 6, inherit: 0.4, gravity: 96, fuse: 0.95, restitution: 1.35, floorDamp: 0.45, wallDamp: 0.6, splat: 10.8, spawnH: 5.4 }; // game (SubWeaponConfig)
export const MELEE = { windUp: 0.25, strike: 0.07, hold: 0.08, recover: 0.28, range: 2.6, splat: 1.1, globs: 5 };              // game (MeleeConfig)
export const THROW = { windUp: 0.3, release: 0.34, recover: 0.62 };                                                           // proposal (FP left-hand quick throw)

// ------------------------------------------------------------------ per-gun animation numbers (proposal)
// hip: solved so the grip sits low right and the muzzle points in just right of / below the crosshair, as in ref1
// (muzzle ≈ (0.58, 0.55) of the frame) and ref2 (Distortion tip ≈ (0.53, 0.55)), at the game's FP FOV (88.5° v).
const DEF = {
  // RIVALS look (user 2026-10-20 "1st person view to look more like this video"): big and close, the near end off the bottom-right
  // edge, the tip just right of / below the crosshair (ref2 Distortion ≈ +3–4 % W, +8 % H), the top of the gun in view
  // matched to analysis/RIVALS_LOOK.md with a mesh-projection check (80° v): muzzle (+0.055, +0.045) H, top at the crosshair,
  // area 16 %, right-edge contact +0.30 H, yaw-in 21°, pitch 12°, the near end at the lens
  hip: { pos: [0.958, -1.062, -0.701], rot: [12, 21, 4] },
  L: { p: [0, -0.311, -0.939], kind: "under" },  // support hand under the magazine front: one vertical forearm, top hidden under the gun
  shoulderMode: "below",
  adsAt: [0.1, -0.27, -2.3], adsRot: [0, 2.5, -4],   // lite ADS: sight just under the crosshair, a slight 3/4 view so the body doesn't block the bottom centre          // the sight point's camera-space spot in ADS (lite ADS: gun centred, sight just below the crosshair)
  sprint: { pos: [-1.458, -0.188, -0.349], rot: [-8, -117, -12] },   // → absolute (−0.5, −1.25, −1.05) (4°, −96°, −8°): spec box x −0.62…edge, top +0.18 H   // RUN POSE (ref2): low left, side-on, barrel right ~10° up — plays at full run speed (sprint removed)
  slide: { pos: [-0.35, -0.06, 0.1], rot: [4, -6, -20] },   // ref2 (re-measured): the gun cants 20° clockwise on screen, more upright, centred under the crosshair
  equip: 0.1, equipFrom: { pos: [0.3, -1.05, 0.3], rot: [-48, -12, 32] },     // lead call: lower 0.15 s → raise 0.1 s from the bottom right, no show pose
  breath: { y: 0.019, pitch: 0.4, x: 0.017, hz: 0.4, hzX: 0.3 },                // lead: idle drift ±0.3 % W / ±0.6 % H at 0.3–0.5 Hz (game breath 0.22 Hz)
  bob: { x: 0.026, y: 0.02, roll: 1.2, yaw: 0.6, pitch: 0.6, sprint: 1.5 },    // ref2: gun-only bob ±0.35 % H
  recoil: { style: "auto", z: 0.05, tp: 0.028, pitch: 1.8, tpp: 0.04, roll: 0.8, x: 0.008, y: 0.006, sustainPitch: 1.4, sustainZ: 0.03 },
  reload: { style: "tank", roll: 30, pitch: 10, drop: 0.08 },
  shoulderR: [1.55, -2.3, 0.6], shoulderL: [-1.1, -2.4, -0.5],
  rake: 22,
};
export const ANIM = {
  InkAK: { ...DEF, rake: 24 },
  InkBurstRifle: { ...DEF, hip: { pos: [0.878, -1.302, -0.943], rot: [16, 22, 4] }, L: { p: [0, -0.322, -1.097], kind: "under" }, rake: 28,
    recoil: { style: "burst", z: 0.055, tp: 0.026, pitch: 2.1, tpp: 0.04, roll: 0.6, x: 0.006, y: 0.006, sustainPitch: 0, sustainZ: 0 } },
  InkShotgun: { ...DEF, hip: { pos: [0.906, -1.481, -0.9], rot: [16, 22, 4] }, L: { p: [0, -0.116, -1.32], kind: "pump" }, rake: 25,
    recoil: { style: "heavy", z: 0.17, pitch: 10, y: 0.03, roll: 2.5, tr: 0.017, th: 0.05, td: 0.15 },
    pump: { at: 0.22, back: 0.13, fwd: 0.15 } },
  InkSniper: { ...DEF, hip: { pos: [1.054, -1.216, -0.392], rot: [12, 18, 4] }, L: { p: [0, 0.027, -1.175], kind: "under" }, rake: 20, sprint: { pos: [-1.754, -0.084, -0.808], rot: [-8, -114, -12] }, adsAt: [0, -0.02, -0.34], adsRot: [0, 0, 0],
    recoil: { style: "heavy", z: 0.24, pitch: 13, y: 0.02, roll: -2, tr: 0.017, th: 0.05, td: 0.15 },
    bolt: { at: 0.12, dur: 0.22 } },
  InkRPG: { ...DEF, hip: { pos: [1.05, -1.638, -0.602], rot: [16, 22, 4] }, L: { p: [0, -0.287, -1.705], kind: "under" }, rake: 30, adsAt: [0, -0.2, -1.05],
    sprint: { pos: [0.06, -0.32, -0.05], rot: [-9, 14, -6] }, slide: { pos: [-0.3, 0.08, 0.05], rot: [3, -3, -14] },   // heavy: stays on the shoulder, dipped into the bottom band
    recoil: { style: "heavy", z: 0.34, pitch: 15, y: 0.05, roll: -4, tr: 0.02, th: 0.05, td: 0.16 },
    reload: { style: "rocket", roll: 10, pitch: -16, drop: 0.16 }, shoulderL: [-1.1, -2.4, -0.7] },
  InkPistol: { ...DEF, hip: { pos: [0.784, -1.397, -1.169], rot: [16, 22, 4] }, L: null, rake: 14, adsAt: [0.08, -0.24, -1.9],
    sprint: { pos: [-1.134, 0.047, -0.031], rot: [-22, -92, -14] }, slide: { pos: [-0.28, -0.04, 0.08], rot: [4, -6, -20] },
    recoil: { style: "heavy", z: 0.08, pitch: 7, y: 0.012, roll: 1.5, tr: 0.017, th: 0.03, td: 0.12 },
    reload: { style: "flick", roll: 18, pitch: 38, drop: 0.02 } },
};

// ------------------------------------------------------------------ springs (state lives in s.vm)
class Sp { constructor() { this.x = 0; this.v = 0; } step(target, w, z, h) { const a = -w * w * (this.x - target) - 2 * z * w * this.v; this.v += a * h; this.x += this.v * h; return this.x; } }
const SPRINGS = ["swX", "swY", "swYaw", "swPitch", "swRoll", "mvX", "mvZ", "mvRoll", "airY", "airPitch", "spr", "sld", "hol", "lean", "fireLean", "grp", "wall", "mnt"];
export function vmReset(s) {
  const vm = { sp: {}, wasGrounded: true, mag: {}, magT: {}, lastShotI: -1, shotCam: {}, reloadStart: {}, grenades: [], melees: [], throws: [], prevInp: {}, impacts: [] };
  for (const k of SPRINGS) vm.sp[k] = new Sp();
  for (const g in META) vm.mag[g] = 1;
  s.vm = vm;
}
// called by the engine at every fixed step
const t0s = (s, h) => s.n * h;
export function vmStep(s, h) {
  if (!s.vm) vmReset(s);
  const vm = s.vm, S = vm.sp, inp = s.inp || {}, pin = vm.prevInp;
  const pressed = (k) => !!inp[k] && !pin[k];
  // look sway: the gun lags the turn (raw yawRate: + = turning right)
  const yr = clamp(s.yawRate || 0, -900, 900), pr = clamp(s.pitchRate || 0, -600, 600);
  S.swX.step(clamp(-yr * 0.00045, -0.09, 0.09), 13, 1, h);
  S.swYaw.step(clamp(yr * 0.011, -6, 6), 13, 1, h);
  S.swRoll.step(clamp(-yr * 0.008, -6, 6), 12, 1, h);
  S.swY.step(clamp(-pr * 0.0004, -0.07, 0.07), 13, 1, h);
  S.swPitch.step(clamp(-pr * 0.009, -5, 5), 13, 1, h);
  // move lag (look-space velocity: x right, z forward)
  const vl = s.velLocal || [0, 0, 0];
  S.mvX.step(clamp(-vl[0] * 0.0028, -0.08, 0.08), 7, 1, h);
  S.mvZ.step(clamp(vl[2] * 0.0016, -0.04, 0.06), 7, 1, h);
  S.mvRoll.step(clamp(-vl[0] * 0.12, -3, 3), 7, 1, h);
  // air: rising -> the gun sinks and tips down, falling -> it floats up; landing hits the spring
  const vy = s.vel ? s.vel[1] : 0; const air = !s.grounded && !s.mantle;
  S.airY.step(air ? clamp(-vy * 0.0032, -0.11, 0.13) : 0, 9, 0.9, h);
  S.airPitch.step(air ? clamp(-vy * 0.07, -4, 4) : 0, 9, 0.9, h);
  // the camera barely dips now (engine: ≤ 0.25 studs), so the gun takes the landing
  if (s.grounded && !vm.wasGrounded) { const ls = clamp(s.landSpeed || 0, 0, 90); S.airY.v -= ls * 0.06; S.airPitch.v -= ls * 0.9; }
  vm.wasGrounded = !!s.grounded;
  // pose blends (second-order on top of the sim's eased values: no corners)
  // RUN POSE (sprint removed by the user, 2026-10-20): full run speed forward for ≥ 0.35 s, grounded, not firing / ADS / sliding
  const fast = s.grounded && !s.slide && !s.mantle && (s.velLocal ? s.velLocal[2] : 0) > 0.9 * ((ENGINE_T && ENGINE_T.run && ENGINE_T.run.top) || 24) && s.fireT < 0 && (s.fireUpT ?? 9) > 0.12 && !(s.ads01 > 0.2);
  vm.runT = fast ? (vm.runT || 0) + h : 0;
  const sprWant = vm.runT >= 0.35 ? 1 : 0;
  S.spr.step(sprWant, sprWant > S.spr.x ? 17 : 30, 1, h);
  S.sld.step(s.slide ? 1 : 0, s.slide ? 60 : 17, 1, h);   // ref2: the slide cant is in within a frame, held, eased back in ≈ 0.22 s
  S.grp.step(s.grapple && s.grappleAttached ? 1 : 0, 14, 1, h); S.wall.step(s.wallrun ? (s.wallSide || 1) : 0, 12, 1, h); S.mnt.step(s.mantle ? 1 : 0, 20, 1, h);
  S.hol.step(inp.holster ? 1 : 0, 30, 1, h);
  if (inp.ads && !pin.ads) vm.adsSince = t0s(s, h); if (!inp.ads) vm.adsSince = null;
  const m = META[s.gun] || META.InkAK;
  S.fireLean.step(s.fireT >= 0 && m.mode === "auto" ? 1 : 0, 9, 1, h);
  // magazine per gun (the ink tank window shows it), reload start times, auto-reload of an emptied RPG
  const t = s.n * h;
  for (const sh of s.shots || []) {
    if (sh.i <= vm.lastShotI) continue; vm.lastShotI = sh.i;
    const mm = META[sh.gun] || META.InkAK; vm.mag[sh.gun] = Math.max(0, (vm.mag[sh.gun] ?? 1) - 1 / mm.mag);
    vm.shotCam[sh.i] = { yaw: s.yaw, pitch: s.pitch, eye: sh.eye, vel: s.vel ? [...s.vel] : [0, 0, 0], k: fovLock(s.fov) };
    if (vm.mag[sh.gun] <= 1e-6 && mm.autoReloadDelay != null) vm.reloadStart[sh.gun] = sh.t + mm.autoReloadDelay;
    onShot(s, sh);
  }
  if (pressed("reload")) vm.reloadStart[s.gun] = t;
  for (const g in vm.reloadStart) { const r0 = vm.reloadStart[g]; if (r0 != null && t >= r0 + (META[g] || META.InkAK).reload) { vm.mag[g] = 1; vm.reloadStart[g] = null; vm.lastReload = { gun: g, t: r0 }; } }
  // grenade (G) — left-hand quick throw; melee (F)
  const aim = !!(inp.grenade || inp.throwAim), aimWas = !!(pin.grenade || pin.throwAim);
  if (aim && !aimWas) vm.throws.push({ t0: t, tr: null, released: false });
  const th0 = vm.throws[vm.throws.length - 1];
  if (th0 && th0.tr == null && !aim) th0.tr = Math.max(t, th0.t0 + THROW.windUp);
  for (const th of vm.throws) if (!th.released && th.tr != null && t >= th.tr + (THROW.release - THROW.windUp)) { th.released = true; releaseGrenade(s, th, t); }
  if (pressed("melee")) { const mel = { t0: t, done: false }; vm.melees.push(mel); }
  for (const mel of vm.melees) if (!mel.done && t >= mel.t0 + MELEE.windUp) { mel.done = true; meleeHit(s, mel, t); }
  vm.prevInp = inp;
}

// hooks the fx module installs (paints impacts at event time so the engine's ink layer resets with the sim)
export const HOOKS = { onShot: null, onGrenade: null, onMelee: null };
function onShot(s, sh) { if (HOOKS.onShot) HOOKS.onShot(s, sh); }
function look(yaw, pitch) { const c = Math.cos(pitch * D2R); return [Math.sin(yaw * D2R) * c, Math.sin(pitch * D2R), -Math.cos(yaw * D2R) * c]; }
function releaseGrenade(s, th, t) {
  const G = GRENADE; const fwd = look(s.yaw, 0), right = [Math.cos(s.yaw * D2R), 0, Math.sin(s.yaw * D2R)];
  const pitch = clamp(s.pitch + G.pitchOffset, -17.2, 63);
  const dir = look(s.yaw, pitch);
  const v = [dir[0] * G.speed + G.inherit * (s.vel ? s.vel[0] : 0), dir[1] * G.speed + G.upBoost, dir[2] * G.speed + G.inherit * (s.vel ? s.vel[2] : 0)];
  const eyeY = s.cam ? s.cam.pos[1] : s.pos[1] + 3.45;
  // from the left hand in front of the face (FP) — the game spawns at SpawnHeight 5.4 above the feet
  const p0 = [s.pos[0] + fwd[0] * 1.9 - right[0] * 0.6, Math.max(eyeY - 0.3, s.pos[1] + 3.0), s.pos[2] + fwd[2] * 1.9 - right[2] * 0.6];
  // integrate the bounce path once (deterministic: fixed 1/120 s steps, the game's restitution / damping)
  const path = []; let p = [...p0], vv = [...v], armT = null, k = 0; const dt = 1 / 120;
  for (; k < 600; k++) {
    const tt = k * dt; path.push([tt, ...p]);
    if (armT != null && tt >= armT + G.fuse) break;
    const np = [p[0] + vv[0] * dt, p[1] + vv[1] * dt - 0.5 * G.gravity * dt * dt, p[2] + vv[2] * dt]; vv[1] -= G.gravity * dt;
    const d = [np[0] - p[0], np[1] - p[1], np[2] - p[2]]; const L = Math.hypot(...d);
    const hit = s.col && L > 1e-6 ? s.col.raycast(p, [d[0] / L, d[1] / L, d[2] / L], L + 0.42) : null;
    if (hit && hit.dist <= L + 0.42) {
      const n = hit.normal; const vn = vv[0] * n[0] + vv[1] * n[1] + vv[2] * n[2];
      if (vn < 0) { for (let i = 0; i < 3; i++) vv[i] -= n[i] * G.restitution * vn; const floor = n[1] > 0.6; const damp = floor ? G.floorDamp : G.wallDamp; vv = vv.map((x) => x * damp); if (floor && armT == null) armT = tt; }
      p = [hit.point[0] + n[0] * 0.42, hit.point[1] + n[1] * 0.42, hit.point[2] + n[2] * 0.42];
    } else p = np;
    if (p[1] < -40) break;
  }
  const end = path[path.length - 1];
  const nade = { t0: t, path, explodeT: t + end[0], at: [end[1], end[2], end[3]], seed: s.vm.grenades.length * 97 + 5 };
  s.vm.grenades.push(nade); th.nade = nade;
  if (HOOKS.onGrenade) HOOKS.onGrenade(s, nade);
}
function meleeHit(s, mel, t) {
  const eye = s.cam ? s.cam.pos : [s.pos[0], s.pos[1] + 3.45, s.pos[2]]; const d = look(s.yaw, s.pitch);
  const hit = s.col ? s.col.raycast(eye, d, MELEE.range + 0.6 + 1.2) : null;
  mel.hit = hit ? { point: hit.point, normal: hit.normal } : null; mel.dir = d; mel.eye = eye;
  // bots inside the swing (range from the chest to the hurtbox, ±60° around the aim — game MeleeConfig)
  (s.bots || []).forEach((bt, i) => { const st = bt.at && bt.at(t); if (!st || st.hidden) return; const c = [st.pos[0], st.pos[1] + 2.9, st.pos[2]];
    const v = [c[0] - eye[0], c[1] - eye[1], c[2] - eye[2]]; const L = Math.hypot(...v); const cosA = (v[0] * d[0] + v[1] * d[1] + v[2] * d[2]) / Math.max(1e-6, L);
    if (L < MELEE.range + 2.2 && cosA > Math.cos(60 * D2R) && !mel.botHit) { const p = [c[0] - v[0] / L * 1.4, c[1] - 0.4, c[2] - v[2] / L * 1.4]; mel.botHit = { i, point: p, normal: [-v[0] / L, 0, -v[2] / L] }; } });
  if (!mel.hit && mel.botHit) mel.hit = { point: mel.botHit.point, normal: mel.botHit.normal, bot: true };
  if (HOOKS.onMelee) HOOKS.onMelee(s, mel);
}

// ------------------------------------------------------------------ the pose
const add3 = (a, b, k = 1) => { a[0] += b[0] * k; a[1] += b[1] * k; a[2] += b[2] * k; };
export function gunPose(gunId, s, t) {
  if (!s.vm) vmReset(s);
  const A = ANIM[gunId] || ANIM.InkAK, spec = SPEC[gunId] || SPEC.InkAK, M = META[gunId] || META.InkAK, vm = s.vm, S = vm.sp;
  const pos = [...A.hip.pos], rot = [...A.hip.rot];
  const ads = sm(s.ads01 || 0); const calm = 1 - 0.85 * ads;            // ADS damps the motion layers
  const gunFx = {}; const Ls = A.L !== undefined ? A.L : spec.L;
  const arms = { R: { kind: "pistol", p: [0, 0, 0], rake: A.rake }, L: Ls ? { kind: Ls.kind, p: [...Ls.p] } : null, Lw: Ls ? 1 : 0, Loff: null, shoulderR: A.shoulderR, shoulderL: A.shoulderL, shoulderMode: A.shoulderMode };

  // idle breath (game 0.22 Hz)
  const B = A.breath, w = 2 * Math.PI * B.hz, still = 1 - 0.7 * clamp((s.bob01 || 0), 0, 1);
  pos[1] += Math.sin(w * t) * B.y * calm * still; rot[0] += Math.sin(w * t + 0.7) * B.pitch * calm * still; pos[0] += Math.sin(2 * Math.PI * (B.hzX || B.hz * 0.5) * t + 1.3) * B.x * calm * still;
  // stride bob on the engine's stride clock (π per step): side sway per stride, a dip per step, lagging the camera a touch
  const b = clamp(s.bob01 || 0, 0, 1.25) * (1 + (A.bob.sprint - 1) * S.spr.x) * calm, ph = s.bobPhase || 0, Bb = A.bob;
  const st = Math.abs(Math.sin(ph - 0.35));
  pos[0] += Math.sin(ph - 0.25) * Bb.x * b; pos[1] += (0.5 - st) * Bb.y * b;
  rot[2] += Math.sin(ph - 0.2) * Bb.roll * b; rot[1] += Math.sin(ph - 0.3) * Bb.yaw * b; rot[0] += (st - 0.5) * Bb.pitch * b;
  // move lag + look sway + air (springs)
  const lag = 0.35 + 0.65 * calm;
  pos[0] += (S.mvX.x + S.swX.x) * lag; pos[1] += (S.swY.x + S.airY.x) * lag; pos[2] += S.mvZ.x * lag;
  rot[0] += (S.swPitch.x + S.airPitch.x) * lag; rot[1] += S.swYaw.x * lag; rot[2] += (S.mvRoll.x + S.swRoll.x) * lag;
  // sprint tuck / slide cant (ref2 18-20 s: the gun cants left, the camera drops)
  // slide cant: the engine's state.slideTilt (the gun's clockwise on-screen tilt, 0 → 20°, shared with the crosshair) when present
  const sldRaw = s.slideTilt != null ? clamp(s.slideTilt / 20, 0, 1.25) : S.sld.x;
  // run pose blend: the engine's state.runPose01 when present (shared with the crosshair's run dim), else this module's own detector
  const spr = sm(s.runPose01 != null ? s.runPose01 : S.spr.x) * (1 - ads), sld = sm(sldRaw);
  add3(pos, A.sprint.pos, spr * (1 - sld)); add3(rot, A.sprint.rot, spr * (1 - sld));
  add3(pos, A.slide.pos, sld); add3(rot, A.slide.rot, sld);
  if (sld > 0.01) { pos[1] += 0.004 * Math.sin(t * 2 * Math.PI * 19) * sld; pos[0] += 0.003 * Math.sin(t * 2 * Math.PI * 23 + 1) * sld; }
  // grapple pull: the gun drops to the bottom-right corner (ref2), the ink line runs from the muzzle; wall-run: lean off the wall
  const grp = sm(S.grp.x); if (grp > 0.001) { pos[0] += 0.3 * grp; pos[1] -= 0.42 * grp; pos[2] += 0.12 * grp; rot[0] += 8 * grp; rot[2] -= 14 * grp; }
  const wl = S.wall.x; if (Math.abs(wl) > 0.001) { pos[0] -= 0.1 * wl; rot[2] += 7 * wl; pos[1] += 0.03 * Math.abs(wl); }
  // mantle / vault: the gun dips out of the way and the free hand plants on the ledge
  const mnt = sm(S.mnt.x); if (mnt > 0.001) { pos[1] -= 0.5 * mnt; rot[0] -= 26 * mnt; rot[2] -= 10 * mnt; pos[0] += 0.1 * mnt; }
  // ADS: the sight point to A.adsAt, barrel straight
  if (ads > 0.001) {
    const sg = spec.sight || [0, 0.9, -1]; const at = A.adsAt;
    const ap = [at[0] - sg[0], at[1] - sg[1], at[2] - sg[2]];
    const ar = A.adsRot || [0, 0, 0];
    for (let i = 0; i < 3; i++) { pos[i] = lerp(pos[i], ap[i] + (pos[i] - A.hip.pos[i]) * 0.3, ads); rot[i] = lerp(rot[i], ar[i] + (rot[i] - A.hip.rot[i]) * 0.3, ads); }
  }
  // equip (keys 1-3): the new gun rises in from the bottom right (ref2 9.25 s); holster = the same pose, back down
  const eq = 1 - outCubic((s.equipT ?? 9) / A.equip); const hol = sm(S.hol.x); const down = Math.max(eq * eq * (3 - 2 * eq), hol);
  if (down > 0) { add3(pos, A.equipFrom.pos, down); add3(rot, A.equipFrom.rot, down); }
  // ---- reload (R): tilt to show the tank, left hand to the tank, vent + refill, settle
  const t0 = vm.reloadStart[gunId]; let fill = clamp(vm.mag[gunId] ?? 1, 0, 1);
  const rel = t0 != null && t >= t0 ? (t - t0) / M.reload : (vm.lastReload && vm.lastReload.gun === gunId ? (t - vm.lastReload.t) / M.reload : 9);
  if (rel >= 0 && rel < 1.25) {
    const R = A.reload; const inA = sm(win(rel, 0, 0.18)), outA = sm(win(rel, 0.78, 1.0)), wgt = inA * (1 - outA);
    const settle = rel > 0.8 ? kick(rel - 0.86, 0.05) : 0;
    if (R.style === "tank") {
      // RIVALS-safe reload (lead 2026-10-20): the gun is at the lens now, so the hand never rises to the camera. The gun dips
      // DOWN-RIGHT and rolls to show its tank; the left hand stays low on its support point and gives the gun a slap upward
      // at the refill (0.3-0.42), then a small push at the settle.
      rot[2] += 26 * wgt; rot[0] -= 14 * wgt; pos[1] -= 0.22 * wgt; pos[0] += 0.14 * wgt; pos[2] += 0.04 * wgt; rot[0] += 3 * settle; pos[2] += 0.02 * settle;
      const slap = Math.sin(win(rel, 0.3, 0.42) * Math.PI); rot[0] += 4 * slap; pos[1] += 0.03 * slap;
      if (arms.L) { arms.L.p = [arms.L.p[0], arms.L.p[1] - 0.06 * slap, arms.L.p[2] + 0.05 * slap]; }
      // vent the old ink (0.2-0.32), refill (0.36-0.8) — the window drains then floods with fresh team ink
      fill = rel < 0.2 ? fill : rel < 0.32 ? lerp(fill, 0.04, sm(win(rel, 0.2, 0.32))) : rel < 0.36 ? 0.04 : lerp(0.04, 1, sm(win(rel, 0.36, 0.8)));
      gunFx.setGlow = 1.6 * Math.sin(win(rel, 0.36, 0.86) * Math.PI);
      if (gunId === "InkShotgun" && rel > 0.84) gunFx.setPump = Math.sin(win(rel, 0.86, 1.06) * Math.PI);
    } else if (R.style === "flick") { // pistol, one hand: flick the muzzle up, the tank refills, snap down
      rot[0] += 20 * wgt; rot[2] += R.roll * wgt; pos[0] += 0.1 * wgt; pos[1] -= 0.06 * wgt; pos[2] += 0.04 * wgt; rot[0] -= 4 * settle; // smaller flick: the pistol stays right of centre
      fill = rel < 0.15 ? fill : rel < 0.25 ? lerp(fill, 0.04, sm(win(rel, 0.15, 0.25))) : lerp(0.04, 1, sm(win(rel, 0.3, 0.78)));
      gunFx.setGlow = 1.6 * Math.sin(win(rel, 0.3, 0.84) * Math.PI);
    } else if (R.style === "rocket") { // RPG: dip the bell, a fresh warhead slides up the tube, clunk
      rot[0] += R.pitch * wgt; rot[2] += R.roll * wgt; pos[1] -= R.drop * wgt; pos[0] -= 0.04 * wgt; rot[0] -= 2.5 * kick(rel - 0.7, 0.04);
      gunFx.setWarhead = sm(win(rel, 0.3, 0.7));
      fill = rel < 0.2 ? fill : lerp(0.04, 1, sm(win(rel, 0.25, 0.75)));
      gunFx.setGlow = 1.2 * Math.sin(win(rel, 0.3, 0.8) * Math.PI);
      // the left hand stays on the gun (no reach to the bell): the warhead slides in on its own, the hand braces the clunk
      pos[0] += 0.1 * wgt;
    }
  } else if (gunId === "InkRPG") gunFx.setWarhead = (vm.mag[gunId] ?? 1) > 0.5 ? 1 : 0;
  gunFx.setFill = fill;

  // ---- fire (per class) from state.shots — sums of kick responses, pure in t
  const R = A.recoil; let flash = 0;
  const shots = s.shots || [];
  for (let i = shots.length - 1; i >= 0; i--) {
    const sh = shots[i]; if (sh.gun !== gunId) continue; const tau = t - sh.t; if (tau < 0) continue; if (tau > 1.6) break;
    const r = rng(sh.i * 31 + 7); const sx = r() - 0.5, sr = r() - 0.5;
    flash = Math.max(flash, tau < 0.09 ? 1 - tau / 0.09 : 0);
    if (R.style === "auto" || R.style === "burst") {
      const kz = kick(tau, R.tp), kp = kick(tau, R.tpp);
      pos[2] += R.z * kz * (1 - 0.5 * ads); rot[0] += R.pitch * kp * (1 - 0.55 * ads); rot[2] += R.roll * sr * 2 * kp; pos[0] += R.x * sx * 2 * kz; pos[1] += R.y * kp;
    } else {
      const p = sh.power ?? 1; const hv = heavy(tau, R.tr, R.th, R.td) * (gunId === "InkSniper" ? 0.5 + 0.5 * p : 1);
      pos[2] += R.z * hv * (1 - 0.4 * ads); rot[0] += R.pitch * hv * (1 - 0.45 * ads); pos[1] += R.y * hv; rot[2] += R.roll * hv * (gunId === "InkPistol" ? sr * 2 : 1);
      if (gunId === "InkShotgun" && A.pump) { // pump: back then forward, the left hand rides it, the gun rocks
        const P = A.pump; const u1 = win(tau, P.at, P.at + P.back), u2 = win(tau, P.at + P.back, P.at + P.back + P.fwd);
        const pk = sm(u1) * (1 - sm(u2)); gunFx.setPump = Math.max(gunFx.setPump || 0, pk); rot[2] += 6 * pk; rot[0] -= 3 * pk; pos[1] -= 0.02 * pk;
      }
      if (gunId === "InkSniper" && A.bolt) { const u = win(tau, A.bolt.at, A.bolt.at + A.bolt.dur); const bk = Math.sin(u * Math.PI); rot[2] -= 8 * bk; pos[0] += 0.03 * bk; rot[1] -= 3 * bk; }
    }
  }
  // auto guns: a steady lean into the stream while the trigger is held
  pos[2] += (R.sustainZ || 0) * S.fireLean.x; rot[0] += (R.sustainPitch || 0) * S.fireLean.x;
  gunFx.setFlash = flash;
  // sniper charge: pull in, glow builds up the barrel, a tremble near full (game ChargeTime 0.55 s)
  if (gunId === "InkSniper") {
    const c = s.charge01 || 0; pos[2] += 0.05 * sm(c); rot[0] -= 0.8 * c; pos[1] += 0.01 * c;
    if (c > 0.85) { const q = (c - 0.85) / 0.15; pos[0] += 0.0025 * q * Math.sin(t * 71); pos[1] += 0.002 * q * Math.sin(t * 83); }
    let after = 0; for (let i = shots.length - 1; i >= 0; i--) { const sh = shots[i]; if (sh.gun !== gunId) continue; const tau = t - sh.t; if (tau >= 0 && tau < 0.35) after = Math.max(after, (sh.power ?? 1) * (1 - tau / 0.35) * (1 - tau / 0.35)); break; }
    gunFx.setCharge = Math.max(sm(c), after);
  }

  // ---- grenade (G): the gun dips right, the LEFT hand comes up with the grenade, winds back, throws; gun returns
  for (const th of vm.throws) {
    const raw = t - th.t0; if (raw < 0) continue; // hold-to-aim: the clock waits at the wound-back pose until release
    const tau = raw < THROW.windUp ? raw : (th.tr == null || t < th.tr) ? THROW.windUp : THROW.windUp + (t - th.tr);
    if (tau > THROW.release + THROW.recover + 0.1) continue;
    const dipIn = sm(win(tau, 0, 0.16)), dipOut = sm(win(tau, THROW.release + 0.12, THROW.release + THROW.recover));
    const dip = dipIn * (1 - dipOut);
    pos[0] += 0.12 * dip; pos[1] -= 0.22 * dip; rot[0] -= 12 * dip; rot[2] -= 10 * dip; rot[1] -= 6 * dip;
    // left hand path (camera space): up from below-left, back by the ear, then forward and away
    const up = sm(win(tau, 0, 0.2)), back = sm(win(tau, 0.12, THROW.windUp)), fwd = sm(win(tau, THROW.windUp, THROW.release + 0.08)), gone = sm(win(tau, THROW.release + 0.05, THROW.release + 0.3));
    // left hand: up from below-left into view, wound back beside the face while aiming, then a fast forward throw
    const hp = [lerp(-1.25, -0.95, up) + 0.12 * back + 0.75 * fwd, lerp(-1.75, -0.62, up) + 0.16 * back + 0.12 * fwd - 1.0 * gone, lerp(-1.0, -1.45, up) + 0.18 * back - 0.9 * fwd + 0.2 * gone];
    const hr = [lerp(-60, 15, up) + 10 * back - 55 * fwd, lerp(30, 20, up) - 25 * fwd, lerp(-30, -5, up) + 18 * back - 30 * fwd];
    arms.Lw = Math.min(arms.Lw, 1 - sm(win(tau, 0, 0.1)) * (1 - sm(win(tau, THROW.release + 0.3, THROW.release + 0.55))));
    arms.Loff = { pos: hp, rot: hr, grenade: tau < THROW.release, w: 1 - arms.Lw };
    if (!arms.L) arms.Lshow = tau < THROW.release + 0.32;
  }
  // ---- quick melee (F): wind-up right, swipe across to the left with the gun, hold, recover (game MeleeConfig)
  for (const mel of vm.melees) {
    const tau = t - mel.t0; const Mm = MELEE; const tot = Mm.windUp + Mm.strike + Mm.hold + Mm.recover; if (tau < 0 || tau > tot + 0.05) continue;
    const wu = sm(win(tau, 0, Mm.windUp)), sk = outCubic(win(tau, Mm.windUp, Mm.windUp + Mm.strike)), rc = sm(win(tau, Mm.windUp + Mm.strike + Mm.hold, tot));
    const wind = wu * (1 - sk), strike = sk * (1 - rc);
    pos[0] += 0.22 * wind - 0.62 * strike; pos[1] += 0.06 * wind + 0.12 * strike; pos[2] += 0.18 * wind - 0.3 * strike;
    rot[1] += -28 * wind + 58 * strike; rot[2] += 18 * wind - 42 * strike; rot[0] += 6 * wind - 6 * strike;
  }
  // sniper ADS in first person: the scope swings up (0.12-0.17 s, ref1) and the HUD's lens takes over (hud SCOPE.raise 0.17 + iris 0.07)
  if (gunId === "InkSniper" && vm.adsSince != null && t - vm.adsSince > 0.205 && (s.viewBlend ?? 1) > 0.5) pos[1] -= 8;
  if (mnt > 0.02) { const w = mnt * (1 - (arms.Loff ? arms.Loff.w : 0)); arms.Loff = { pos: [-0.62, -0.95 + 0.25 * Math.sin((s.mantle01 || 0) * Math.PI), -1.35], rot: [-85, 15, 0], w, grenade: false }; arms.Lw = Math.min(arms.Lw, 1 - w); if (!arms.L) arms.Lshow = true; }
  // FOV lock (see fovLock): scale the camera-space pose and the arm anchors together
  const k = fovLock(s.fov); pos[2] *= k; const zk = (v) => [v[0], v[1], v[2] * k];
  arms.shoulderR = zk(A.shoulderR); arms.shoulderL = zk(A.shoulderL); arms.k = k;
  if (arms.Loff) arms.Loff.pos = zk(arms.Loff.pos);
  return { pos, rot, arms, gunFx, k };
}
