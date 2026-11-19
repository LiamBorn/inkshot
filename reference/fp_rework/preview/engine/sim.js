// sim.js — the deterministic player sim of the preview engine: movement kit (run, slide+, slide-jump, jump, air strafe,
// mantle / vault, wall-run; squid swim = today's speed move), the first-person camera rig (eye springs, landing dip, slide drop,
// head bob, lean / roll, FOV springs, recoil), the 1st↔3rd blend, shots + ink + bot hits.
// Fixed 1/240 s steps from t = 0, so a frame at time t is identical however it is reached.
// Units: studs, seconds, degrees. T = every tunable; "now" = today's game value (PlayerConfig / SlideConfig /
// CameraConfig, mirrors of 2026-10-13..18), the rest are the plan's proposals (see notes/fp-engine-movement.md).
import { rng } from "./world.js";

export const STEP = 1 / 240;
const D2R = Math.PI / 180, R2D = 180 / Math.PI;
const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
const lerp = (a, b, u) => a + (b - a) * u;
const damp = (a, b, lambda, dt) => lerp(a, b, 1 - Math.exp(-lambda * dt));
const smooth = (u) => { u = clamp(u, 0, 1); return u * u * u * (u * (u * 6 - 15) + 10); };

export const T = {
  body: { radius: 1.52, height: 5.8, stepUp: 1.4, stepDown: 1.8, probe: 0.96 },             // now (PlayerConfig.Body)
  run: { top: 24, accel: 280, brake: 232 },                                                     // now (Movement.Run)
  // (2026-10-20, the user: "Remove these things 1. Sprinting (User will just be in squid mode)") no sprint: run 24 is the only
  // kid ground speed. runPose = the RIVALS run LOOK only (the gun swings into its run pose): full speed, ≥ 0.35 s forward, not firing
  runPose: { after: 0.35, minFwd: 0.7, fireDrop: 0.35, rateIn: 10, rateOut: 25 },
  air: { accel: 80, decel: 16, minTarget: 18.4, cap: 46, drag: 30 },                                     // now + cap (M5)
  gravity: { g: 100, fall: 1.2, apex: 0.82, band: 6.4, terminal: 160 },                        // now
  jump: { v: 33.6, coyote: 0.12 },                                                              // now
  slide: { dur: 0.85, peakScale: 1.4, minPeak: 38.4, maxPeak: 46, end: 26, power: 1.6, cooldown: 1.6, steer: 260, // M2 slide+ (now 0.45 s ×1.6; RIVALS 0.88 s)
           drop: 1.55, dropOmega: 22, jumpKeep: 1.0, jumpCap: 44, jumpV: 30 },                   // M3 slide-jump; drop: eye ≈ 1.9 studs (~half, RIVALS)
  mantle: { reach: 2.4, min: 2.0, max: 6.5, time: 0.34, vaultMax: 3.6, vaultTime: 0.3, vaultKeep: 0.85 }, // M6
  wallrun: { time: 1.0, speed: 28, gravity: 0.22, minSpeed: 18, jumpOut: 26, jumpUp: 30, reach: 3.6, stick: 6, cooldown: 0.4 }, // M7
  cam: {
    eye: 3.45, eyeForward: 0.35, vOmega: 26,                                                     // now (FirstPerson.EyeHeight / VerticalOmega)
    fovH: 112, fovMaxH: 125,                                                                     // C2 ★ 82 + 30 = 112° h = 80° v at 16:9 (RIVALS 80° v); now 120 (82 + FovExtra 38)
    fovKick: { slide: 0, air: 0, wallrun: 0 }, fovOmega: 9,               // C2 ★ none (neither ref zooms; speed lines carry speed)
    bob: { height: 0, side: 0, roll: 0, freq: 0.125, fullAt: 24, rate: 7 },    // C3 ★ no camera bob (refs: only the gun bobs); now 0.08 / 0.04 / 0.5°
    lean: { strafe: 1.5, turn: 0, turnRate: 5, max: 4, rate: 7,                                  // C4 ★ strafe 1.5°, turn 0 (refs ≤ 1–2° / ≈ 0); now 3 / 5 / max 8
            slide: 4, slideIn: 40, slideOut: 25,                                                  // C4b ★ the world rolls +4° (leans right) in a slide, back in ~0.12 s (RIVALS)
            tilt: 20, tiltIn: 40, tiltOut: 14,                                                    // ... while the gun + crosshair tilt 20° clockwise on screen (τ 0.07 s back)
            wallrun: 5 },                                                                         // C4c wall-run 5° away from the wall
    land: { from: 30, perSpeed: 0, max: 0, omega: 15, zeta: 0.7, pitch: 0 },                     // C5 ★ no camera landing dip (refs: none; the gun dips); TP keeps 0.045 / 1.8
    recoil: { omega: 32, zeta: 1.0 },                                                             // C8 no overshoot (ref1)
    third: { boom: 18, pivot: 7.4, lensLift: 0.6, shoulder: 0, fovH: 82 },                        // now (CameraConfig.Boom / Pivot)
    blend: { time: 0.34, bodyFrom: 0.3, bodyTo: 0.62, gunIn: 0.78 },                              // V1 switch (now: BlendRate 9 ≈ 0.35 s, HideAt 0.6)
    speedLines: { from: 42, full: 46 },                                                           // C6 only fast moments: pads, Super Jump, slide-jump starts, big drops (RIVALS)
  },
};

// today's first-person camera (CameraConfig.FirstPerson, 10-10 tune) — for "today vs new" moments (inp.camPreset = "today")
export const TODAY = { fovH: 120, bob: { height: 0.08, side: 0.04, roll: 0.5 }, lean: { strafe: 3, turn: 5, max: 8 } };
// horizontal → vertical FOV at 16:9
export const vfov = (h, aspect = 16 / 9) => 2 * Math.atan(Math.tan((h * D2R) / 2) / aspect) * R2D;

class Spring { // damped spring (critically damped at zeta 1)
  constructor(x = 0, omega = 10, zeta = 1) { this.x = x; this.v = 0; this.t = x; this.w = omega; this.z = zeta; }
  step(h) { const a = -this.w * this.w * (this.x - this.t) - 2 * this.z * this.w * this.v; this.v += a * h; this.x += this.v * h; return this.x; }
}

// camera recoil = TODAY's values (they move the real aim; the visible kick is on the gun only): CameraConfig recoil in
// radians → degrees (AK / Burst / Pistol 0, Shotgun 0.014, RPG 0.03, Sniper 0.005)
export const CAM_RECOIL = { InkAK: 0, InkBurstRifle: 0, InkPistol: 0, InkShotgun: 0.014 * 57.2958, InkRPG: 0.03 * 57.2958, InkSniper: 0.005 * 57.2958 };
// default per-gun firing (the weapons module may export META to override)
export const GUN_META = {
  InkAK: { mode: "auto", rpm: 600, spread: 2.2, recoil: 0.55, dmg: 28, ink: 1.2, range: 150, zoomH: 82 },
  InkBurstRifle: { mode: "burst", rpm: 900, burst: 3, burstGap: 0.42, spread: 1.4, recoil: 0.7, dmg: 30, ink: 1.6, range: 170, zoomH: 76 },
  InkShotgun: { mode: "semi", rpm: 75, pellets: 8, spread: 7, recoil: 3.2, dmg: 16, ink: 6, range: 70, zoomH: 92 },
  InkSniper: { mode: "charge", rpm: 60, charge: 0.85, spread: 0.2, recoil: 2.6, dmg: 160, ink: 14, range: 400, zoomH: 36 },
  InkRPG: { mode: "semi", rpm: 50, rocket: true, spread: 0.5, recoil: 4.0, dmg: 120, ink: 30, range: 220, zoomH: 86 },
  InkPistol: { mode: "semi", rpm: 300, spread: 1.6, recoil: 1.0, dmg: 34, ink: 2.2, range: 120, zoomH: 86 },
};

export function newSim(opts) {
  const { spawn = { pos: [0, 0, -100], yaw: 180 }, col, track, bots = [], meta = GUN_META } = opts;
  const p = [...spawn.pos];
  const s = {
    n: 0, t: 0,
    pos: p, vel: [0, 0, 0], grounded: true, groundY: p[1], airT: 0, landT: 9, landSpeed: 0, jumpT: 9,
    yaw: spawn.yaw ?? 0, pitch: 0, yawRate: 0, pitchRate: 0,
    move: [0, 0], speed: 0, speed01: 0, velLocal: [0, 0, 0],
    sprint: false, sprint01: 0, runPose: false, runPose01: 0, fwdHeld: 0,
    slide: false, slideT: 9, slide01: 0, slideDir: [0, 0], slidePeak: 0, lastSlide: -9,
    mantle: false, mantleT: 0, mantle01: 0, mantleFrom: null, mantleTo: null, mantleDur: 0, vault: false,
    wallrun: false, wallrunT: 0, wallSide: 0, wallNormal: [0, 0], lastWallrun: -9,
    gun: null, gunPrev: null, equipT: 9,
    view: "First", viewWant: "First", viewBlend: 1, forcedThird: false, form: "kid", squid01: 0,
    fire: false, fireT: -1, fireUpT: 9, ads: false, ads01: 0, reload: false, reloadT: 9, inspect: false, inspectT: 9,
    shots: [], shotCount: 0, lastShotT: 9, charge01: 0, burstLeft: 0, nextShot: 0, hitT: 9, hitCount: 0, killT: 9,
    ink: 100, inkUseT: 9,
    // camera rig
    eyeY: new Spring(p[1] + T.cam.eye, T.cam.vOmega, 1), dip: new Spring(0, T.cam.land.omega, T.cam.land.zeta), drop: new Spring(0, T.slide.dropOmega, 1),
    fovH: new Spring(T.cam.fovH, T.cam.fovKick ? T.cam.fovOmega : 9, 1), roll: 0, bobPhase: 0, bob01: 0, recoil: new Spring(0, T.cam.recoil.omega, T.cam.recoil.zeta),
    recoilYaw: new Spring(0, T.cam.recoil.omega, T.cam.recoil.zeta),
    camPos: [0, 0, 0], camYaw: 0, camPitch: 0, camRoll: 0, fov: 70, eyePos: [0, 0, 0], speedLines: 0,
    prevIn: {}, events: [], botHp: bots.map(() => 100), botDeadAt: bots.map(() => -99), botHitT: bots.map(() => -99),
    inp: {},
  };
  s.col = col; s.track = track; s.bots = bots; s.meta = meta; s.respawn = opts.respawn ?? 3;
  return s;
}

const fwdOf = (yaw) => [Math.sin(yaw * D2R), -Math.cos(yaw * D2R)];   // yaw 0 = −Z, +90 = +X
const rightOf = (yaw) => [Math.cos(yaw * D2R), Math.sin(yaw * D2R)];

export function lookDir(yaw, pitch) { const c = Math.cos(pitch * D2R); return [Math.sin(yaw * D2R) * c, Math.sin(pitch * D2R), -Math.cos(yaw * D2R) * c]; }

// one fixed step
export function step(s, h = STEP) {
  const t = s.n * h; const inp = s.track(t) || {}; const pin = s.prevIn; s.inp = inp;
  const col = s.col; const B = T.body;
  const pressed = (k) => !!inp[k] && !pin[k];
  // ---- look (raw mouse: the track's look is where the crosshair points)
  let look = inp.look || [s.yaw, s.pitch];
  // aim onto a bot (aimBot = index) or a point (aimAt), blended by aimMix: the scripted "player" tracks a target from
  // wherever the sim has carried the eye (moving shots stay on target); a small seeded wobble keeps it human
  const am = inp.aimMix ?? 1;
  if ((inp.aimBot != null || inp.aimAt) && am > 0) {
    let tp = inp.aimAt || null;
    const dead = inp.aimBot != null && s.botDeadAt[inp.aimBot] > t - s.respawn && s.botDeadAt[inp.aimBot] <= t;
    if (!tp && !dead) { const st = s.bots[inp.aimBot] && s.bots[inp.aimBot].at(t); if (st && !st.hidden) tp = [st.pos[0], st.pos[1] + (inp.aimH ?? 2.9), st.pos[2]]; }
    if (tp) {
      const ex = s.pos[0], ey = s.eyeY.x + s.drop.x, ez = s.pos[2]; const dx = tp[0] - ex, dy = tp[1] - ey, dz = tp[2] - ez;
      let ty = Math.atan2(dx, -dz) * R2D; while (ty - look[0] > 180) ty -= 360; while (ty - look[0] < -180) ty += 360;
      const tpp = Math.atan2(dy, Math.hypot(dx, dz)) * R2D;
      const wob = [Math.sin(t * 3.1) * 0.35 + Math.sin(t * 7.3) * 0.15, Math.sin(t * 2.3 + 1) * 0.25];
      look = [lerp(look[0], ty + wob[0], am), lerp(look[1], tpp + wob[1], am)];
    }
  }
  const ny = look[0], np = clamp(look[1], -80, 80);
  s.yawRate = (ny - s.yaw) / h; s.pitchRate = (np - s.pitch) / h; s.yaw = ny; s.pitch = np;
  // ---- gun / view / form
  const gun = inp.gun || s.gun || "InkAK"; if (gun !== s.gun) { s.gunPrev = s.gun; s.gun = gun; s.equipT = 0; s.nextShot = 0; s.burstLeft = 0; s.charge01 = 0; } else s.equipT += h;
  s.form = inp.form || "kid";
  const forced = s.form !== "kid" || !!inp.superjump || !!inp.forceThird;
  s.forcedThird = forced; s.viewWant = forced ? "Third" : (inp.view || "First");
  const wantB = s.viewWant === "First" ? 1 : 0;
  if (s.n === 0) { s.viewBlend = wantB; s.squid01 = (inp.form || "kid") === "squid" ? 1 : 0; s.gun = gun; s.equipT = 9; }
  const bstep = h / T.cam.blend.time; s.viewBlend = wantB > s.viewBlend ? Math.min(wantB, s.viewBlend + bstep) : Math.max(wantB, s.viewBlend - bstep);
  s.view = s.viewBlend > 0.5 ? "First" : "Third";
  s.squid01 = damp(s.squid01, s.form === "squid" ? 1 : 0, 18, h);
  // ---- move input (camera relative) → wish direction (world)
  const F = fwdOf(s.yaw), Rt = rightOf(s.yaw);
  let mv = inp.move || [0, 0];
  if (inp.goto) { // steer toward a point with camera-relative WASD (scripted routes keep their path while the look wanders)
    const dx = inp.goto[0] - s.pos[0], dz = inp.goto[1] - s.pos[2], dl = Math.hypot(dx, dz);
    if (dl < (inp.gotoStop ?? 0.6)) mv = [0, 0]; else { const wx = dx / dl, wz = dz / dl; mv = [wx * Rt[0] + wz * Rt[1], wx * F[0] + wz * F[1]]; }
  }
  let ml = Math.hypot(mv[0], mv[1]); if (ml > 1) mv = [mv[0] / ml, mv[1] / ml], ml = 1;
  s.move = mv;
  const wish = [F[0] * mv[1] + Rt[0] * mv[0], F[1] * mv[1] + Rt[1] * mv[0]];
  const v = s.vel; const hs = Math.hypot(v[0], v[2]);
  // ---- the RIVALS run look (no speed change): full speed, forward held, not firing / aiming / sliding
  const RP = T.runPose;
  s.fwdHeld = mv[1] > RP.minFwd ? s.fwdHeld + h : 0;
  const fireBlock = s.fireT >= 0 || s.fireUpT < RP.fireDrop || s.ads;
  s.runPose = s.form === "kid" && s.grounded && !s.slide && !s.mantle && s.fwdHeld > RP.after && !fireBlock && !inp.walk && hs > T.run.top * 0.9;
  s.runPose01 = damp(s.runPose01, s.runPose ? 1 : 0, s.runPose ? RP.rateIn : RP.rateOut, h);
  s.sprint = false; s.sprint01 = 0; // kept for older hooks (no sprint since 2026-10-20)
  // ---- fire / ADS / reload / inspect timers
  if (inp.fire) { s.fireT = s.fireT < 0 ? 0 : s.fireT + h; s.fireUpT = 0; } else { if (s.fireT >= 0) s.fireUpT = 0; s.fireT = -1; s.fireUpT += h; }
  s.ads = !!inp.ads; s.ads01 = damp(s.ads01, s.ads ? 1 : 0, 14, h);
  if (pressed("reload")) s.reloadT = 0; else s.reloadT += h; s.reload = s.reloadT < (inp.reloadTime || 1.6);
  if (pressed("inspect")) s.inspectT = 0; else s.inspectT += h; s.inspect = !!inp.inspect;
  // ---- mantle / vault in progress (M6)
  if (s.mantle) {
    s.mantleT += h; const u = clamp(s.mantleT / s.mantleDur, 0, 1); s.mantle01 = Math.sin(u * Math.PI);
    const up = smooth(clamp(u / 0.7, 0, 1)), fw = smooth(clamp((u - 0.25) / 0.75, 0, 1));
    const a = s.mantleFrom, b = s.mantleTo;
    s.pos[0] = lerp(a[0], b[0], fw); s.pos[2] = lerp(a[2], b[2], fw); s.pos[1] = lerp(a[1], b[1], up) + (s.vault ? Math.sin(u * Math.PI) * 0.6 : 0);
    if (u >= 1) {
      s.mantle = false; s.mantle01 = 0; s.grounded = true; s.groundY = b[1];
      const keep = s.vault ? s.mantleKeep : 12; const f2 = fwdOf(s.yaw); v[0] = f2[0] * keep; v[2] = f2[1] * keep; v[1] = 0;
    }
    finishStep(s, h, inp, t); return;
  }
  // ---- slide (M2) / slide-jump (M3)
  const S = T.slide;
  if (pressed("slide") && s.grounded && hs > 8 && t - s.lastSlide >= S.cooldown && s.form === "kid") {
    s.slide = true; s.slideT = 0; s.lastSlide = t;
    const dir = hs > 1 ? [v[0] / hs, v[2] / hs] : [F[0], F[1]];
    s.slideDir = dir; s.slidePeak = clamp(Math.max(hs * S.peakScale, S.minPeak), S.minPeak, S.maxPeak);
    s.events.push({ t, type: "slide" });
  }
  if (s.slide) {
    s.slideT += h;
    if (s.slideT >= S.dur || (!s.grounded && !pressed("jump")) || (mv[1] < -0.5)) s.slide = false;
  }
  s.slide01 = damp(s.slide01, s.slide ? 1 : 0, s.slide ? 22 : 8, h);
  // ---- launch (jump pad / Super Jump arc): an impulse [vx, vy, vz] on the rising edge
  if (inp.launch && !pin.launch) { v[0] = inp.launch[0]; v[1] = inp.launch[1]; v[2] = inp.launch[2]; s.grounded = false; s.airT = T.jump.coyote; s.slide = false; s.launched = true; s.events.push({ t, type: "launch" }); }
  if (s.grounded) s.launched = false;
  // ---- jump
  const canJump = s.grounded || s.airT < T.jump.coyote;
  if (pressed("jump") && canJump) {
    if (s.slide) { // slide-jump: keep the slide speed
      const sp = Math.min(S.jumpCap, Math.max(hs, 24) * S.jumpKeep); const d = hs > 1 ? [v[0] / hs, v[2] / hs] : s.slideDir;
      v[0] = d[0] * sp; v[2] = d[1] * sp; v[1] = S.jumpV; s.slide = false; s.events.push({ t, type: "slidejump" });
    } else { v[1] = T.jump.v; s.events.push({ t, type: "jump" }); }
    s.grounded = false; s.airT = T.jump.coyote; s.jumpT = 0;
  } else s.jumpT += h;
  // ---- wall-run (M7): airborne, fast, holding jump (or wallrun flag) beside a wall
  const WR = T.wallrun;
  if (!s.grounded && !s.wallrun && (inp.wallrun || (inp.jump && pin.jump && s.jumpT > 0.15)) && hs > WR.minSpeed && t - s.lastWallrun > WR.cooldown) {
    for (const side of [1, -1]) {
      const sx = s.pos[0] + Rt[0] * side * WR.reach, sz = s.pos[2] + Rt[1] * side * WR.reach;
      if (col.solidAt(sx, sz, s.pos[1] + 0.6, s.pos[1] + 3)) { s.wallrun = true; s.wallrunT = 0; s.wallSide = side; s.wallNormal = [-Rt[0] * side, -Rt[1] * side]; s.events.push({ t, type: "wallrun" }); break; }
    }
  }
  if (s.wallrun) {
    s.wallrunT += h;
    const sx = s.pos[0] - s.wallNormal[0] * WR.reach, sz = s.pos[2] - s.wallNormal[1] * WR.reach;
    const still = col.solidAt(sx, sz, s.pos[1] + 0.6, s.pos[1] + 3);
    // run along the wall: velocity projected on the wall plane, held at speed
    const along = [-s.wallNormal[1], s.wallNormal[0]]; const sg = Math.sign(along[0] * F[0] + along[1] * F[1]) || 1;
    v[0] = along[0] * sg * WR.speed - s.wallNormal[0] * WR.stick; v[2] = along[1] * sg * WR.speed - s.wallNormal[1] * WR.stick; // run along it, pressed lightly into it
    if (pressed("jump") && s.wallrunT > 0.08) { v[0] += s.wallNormal[0] * WR.jumpOut; v[2] += s.wallNormal[1] * WR.jumpOut; v[1] = WR.jumpUp; s.wallrun = false; s.lastWallrun = t; s.events.push({ t, type: "walljump" }); }
    else if (!still || s.wallrunT > WR.time || s.grounded) { s.wallrun = false; s.lastWallrun = t; }
  }
  // ---- horizontal velocity
  {
    if (s.slide) {
      const u = clamp(s.slideT / S.dur, 0, 1); const sp = lerp(S.end, s.slidePeak, Math.pow(1 - u, S.power));
      // steer toward the input a little
      if (ml > 0.2) { const a0 = Math.atan2(s.slideDir[1], s.slideDir[0]), a1 = Math.atan2(wish[1], wish[0]); let da = a1 - a0; while (da > Math.PI) da -= 2 * Math.PI; while (da < -Math.PI) da += 2 * Math.PI; const m = S.steer * D2R * h * 0.25; const a = a0 + clamp(da, -m, m); s.slideDir = [Math.cos(a), Math.sin(a)]; }
      v[0] = s.slideDir[0] * sp; v[2] = s.slideDir[1] * sp;
    } else if (s.wallrun) { /* set above */ }
    else if (s.grounded) {
      const top = (s.form === "squid" ? (inp.swim ? 47.2 : 11.6) : T.run.top) * (s.ads ? 0.7 : 1) * (inp.walk ? 0.5 : 1);
      const target = [wish[0] * top, wish[1] * top];
      const dx = target[0] - v[0], dz = target[1] - v[2]; const dl = Math.hypot(dx, dz);
      const rate = (ml > 0.01 ? (hs > top + 0.5 ? T.run.brake * 0.5 : T.run.accel) : T.run.brake) * h;
      if (dl > 1e-6) { const k = Math.min(1, rate / dl); v[0] += dx * k; v[2] += dz * k; }
    } else {
      const A = T.air; const keep = Math.max(A.minTarget, hs);
      const target = [wish[0] * keep, wish[1] * keep];
      if (s.launched) { /* ballistic: no steering, no drag */ }
      else if (ml > 0.01) { const dx = target[0] - v[0], dz = target[1] - v[2]; const dl = Math.hypot(dx, dz); const k = Math.min(1, (A.accel * h) / Math.max(dl, 1e-6)); v[0] += dx * k; v[2] += dz * k; }
      else { const k = Math.max(0, 1 - (A.decel * h) / Math.max(hs, 1e-6)); v[0] *= k; v[2] *= k; }
      const hs2 = Math.hypot(v[0], v[2]); if (hs2 > A.cap && !s.launched) { const k = Math.max(A.cap, hs2 - A.drag * h) / hs2; v[0] *= k; v[2] *= k; } // soft cap: grapple / launch momentum bleeds off
    }
  }
  // ---- gravity
  if (!s.grounded) {
    const g = T.gravity; let k = 1; if (Math.abs(v[1]) < g.band) k = g.apex; else if (v[1] < 0) k = g.fall;
    if (s.wallrun) k = WR.gravity * (v[1] > 0 ? 3 : 1);
    v[1] = Math.max(-g.terminal, v[1] - g.g * k * h);
    if (s.wallrun && v[1] < -4) v[1] = -4;
  }
  // ---- mantle / vault trigger: moving toward a ledge within reach
  const M = T.mantle;
  if (!s.slide && ml > 0.3 && mv[1] > 0.3 && (inp.jump || !s.grounded || hs > T.run.top - 2)) {
    const fx = s.pos[0] + F[0] * M.reach, fz = s.pos[2] + F[1] * M.reach;
    const top = col.groundAt(fx, fz, s.pos[1], M.max + 0.01);
    const rise = top - s.pos[1];
    if (rise > M.min && rise <= M.max && !col.solidAt(fx, fz, top + 0.05, top + B.height) && col.ceilingAt(s.pos[0], s.pos[2], s.pos[1] + 0.1) > top + B.height) {
      const low = rise <= M.vaultMax && s.grounded && hs > 20;
      // a vault clears thin cover when there is floor behind it at the start height
      let bx = 0, bz = 0, behind = -Infinity;
      if (low) for (let dd = M.reach + 0.5; dd <= M.reach + 4.5; dd += 0.25) { // the first spot past the cover where the body fits at the start height
        const x2 = s.pos[0] + F[0] * dd, z2 = s.pos[2] + F[1] * dd; const g2 = col.groundAt(x2, z2, s.pos[1] + 0.5, 1.2, 2.5);
        if (isFinite(g2) && g2 < top - 1 && !col.blocked(x2, z2, g2 + B.stepUp + 0.05, g2 + B.height, B.radius)) { bx = x2 + F[0] * 0.6; bz = z2 + F[1] * 0.6; behind = g2; break; }
      }
      const vault = low && isFinite(behind);
      s.mantle = true; s.mantleT = 0; s.vault = vault; s.mantleFrom = [...s.pos];
      s.mantleTo = vault ? [bx, behind, bz] : [fx + F[0] * 0.6, top, fz + F[1] * 0.6];
      s.mantleDur = vault ? M.vaultTime : M.time * (0.75 + 0.25 * rise / M.max); s.mantleKeep = hs * M.vaultKeep;
      s.slide = false; s.events.push({ t, type: vault ? "vault" : "mantle" });
      finishStep(s, h, inp, t); return;
    }
  }
  // ---- integrate with collision: horizontal (slide along walls), then vertical
  const r = B.radius; const y0 = s.pos[1] + B.stepUp + 0.05, y1 = s.pos[1] + B.height;
  let nx = s.pos[0] + v[0] * h, nz = s.pos[2] + v[2] * h;
  if (col.blocked(nx, nz, y0, y1, r)) {
    if (!col.blocked(nx, s.pos[2], y0, y1, r)) { nz = s.pos[2]; v[2] = 0; }
    else if (!col.blocked(s.pos[0], nz, y0, y1, r)) { nx = s.pos[0]; v[0] = 0; }
    else { nx = s.pos[0]; nz = s.pos[2]; v[0] = 0; v[2] = 0; }
    if (s.slide) s.slideDir = Math.hypot(v[0], v[2]) > 1 ? [v[0] / Math.hypot(v[0], v[2]), v[2] / Math.hypot(v[0], v[2])] : s.slideDir;
  }
  s.pos[0] = nx; s.pos[2] = nz;
  const wasGrounded = s.grounded; const ny2 = s.pos[1] + v[1] * h;
  if (s.grounded) {
    const g = col.groundRing(nx, nz, s.pos[1], B.stepUp, B.probe, B.stepDown);
    if (isFinite(g)) { s.pos[1] = g; v[1] = 0; s.groundY = g; }
    else { s.grounded = false; s.airT = 0; }
  } else {
    const ceil = col.ceilingAt(nx, nz, s.pos[1] + 0.2);
    if (v[1] > 0 && ny2 + B.height > ceil) { v[1] = 0; }
    const g = col.groundRing(nx, nz, Math.max(s.pos[1], ny2), 0.05 + Math.max(0, -v[1] * h), B.probe);
    if (v[1] <= 0 && isFinite(g) && ny2 <= g) {
      s.landSpeed = -v[1]; s.pos[1] = g; v[1] = 0; s.grounded = true; s.groundY = g; s.landT = 0; s.wallrun = false;
      const L = T.cam.land; if (s.landSpeed > L.from) s.dip.v -= clamp((s.landSpeed - L.from) * L.perSpeed * L.omega, 0, L.max * L.omega);
      s.events.push({ t, type: "land", speed: s.landSpeed });
    } else s.pos[1] = ny2;
  }
  if (!s.grounded) s.airT += h; else s.airT = 0;
  if (wasGrounded && s.grounded) s.landT += h; else if (!s.grounded) s.landT += h;
  finishStep(s, h, inp, t);
}

function finishStep(s, h, inp, t) {
  const v = s.vel; const hs = Math.hypot(v[0], v[2]); s.speed = hs; s.speed01 = clamp(hs / T.run.top, 0, 2);
  const F = fwdOf(s.yaw), Rt = rightOf(s.yaw);
  s.velLocal = [v[0] * Rt[0] + v[2] * Rt[1], v[1], v[0] * F[0] + v[2] * F[1]];
  if (s.mantle) s.landT += h;
  // ---- shots (engine-side gameplay; the weapons module draws them)
  fireStep(s, h, t);
  // ---- camera rig
  const C = T.cam;
  // eye height: feet + eye, smoothed vertically (steps, hops) + landing dip + slide drop + mantle nod
  s.eyeY.t = s.pos[1] + C.eye; s.eyeY.step(h);
  if (Math.abs(s.eyeY.x - s.eyeY.t) > 12) { s.eyeY.x = s.eyeY.t; s.eyeY.v = 0; }
  if (!s.grounded && !s.mantle) { s.eyeY.x = s.eyeY.t + clamp(s.eyeY.x - s.eyeY.t, -0.6, 0.6); }
  s.dip.step(h);
  s.drop.t = -T.slide.drop * (s.slide ? 1 : 0) - (s.mantle ? 0.5 * s.mantle01 : 0) - (s.squid01 * 1.8); s.drop.step(h);
  // head bob on the stride clock
  const bob = C.bob; const grounded = s.grounded && !s.slide && !s.mantle;
  const bobTarget = grounded ? clamp(hs / bob.fullAt, 0, 1.25) : 0;
  s.bob01 = damp(s.bob01, bobTarget, bob.rate, h);
  s.bobPhase += hs * bob.freq * Math.PI * h;
  // lean / roll
  // roll > 0 = the right side dips (lean right): into a strafe and into a turn, as today's LeanStrafe / LeanTurn
  const Ln = C.lean; const today = s.inp && s.inp.camPreset === "today"; const LT = today ? TODAY.lean : Ln;
  let roll = clamp(s.velLocal[0] / bob.fullAt, -1, 1) * LT.strafe + clamp((s.yawRate * D2R) / Ln.turnRate, -1, 1) * LT.turn;
  roll = clamp(roll, -LT.max, LT.max);
  if (s.wallrun) roll -= Ln.wallrun * s.wallSide;                 // tilt away from the wall
  s.rollBase = damp(s.rollBase || 0, roll, Ln.rate, h);
  // the slide (RIVALS, REF §4.2 re-measured): the world rolls +4° (the camera leans right) within a frame or two, held,
  // back in ~0.12 s; the gun + crosshair tilt 20° clockwise on screen (state.slideTilt, back with τ ≈ 0.07 s)
  s.slideRoll = damp(s.slideRoll || 0, s.slide ? 1 : 0, s.slide ? Ln.slideIn : Ln.slideOut, h);
  s.slideTilt01 = damp(s.slideTilt01 || 0, s.slide ? 1 : 0, s.slide ? Ln.tiltIn : Ln.tiltOut, h); s.slideTilt = s.slideTilt01 * Ln.tilt;
  s.roll = s.rollBase + s.slideRoll * Ln.slide;
  // FOV springs (horizontal degrees)
  const K = C.fovKick;
  const fk = K.slide * s.slide01 + (s.grounded ? 0 : K.air) + (s.wallrun ? K.wallrun : 0);
  const meta = s.meta[s.gun] || GUN_META.InkAK;
  const fp = Math.min(C.fovMaxH, (today ? TODAY.fovH : C.fovH) + fk); const zoom = lerp(fp, Math.min(fp, meta.zoomH || 80), s.ads01);
  s.fovH.t = lerp(C.third.fovH, zoom, s.viewBlend); if (s.n === 0) s.fovH.x = s.fovH.t; s.fovH.step(h);
  s.recoil.step(h); s.recoilYaw.step(h);
  s.speedLines = clamp((Math.hypot(hs, v[1]) - C.speedLines.from) / (C.speedLines.full - C.speedLines.from), 0, 1) * (s.viewBlend > 0.5 ? 1 : 0);
  s.prevIn = inp; s.n++; s.t = s.n * h;
}

// ---- shots: per-gun cadence (META), seeded spread, ray vs boxes + bots, ink splats, bot hp
function fireStep(s, h, t) {
  const m = s.meta[s.gun] || GUN_META.InkAK; const gap = 60 / m.rpm;
  s.lastShotT += h; s.hitT += h; s.killT += h; s.inkUseT += h;
  if (s.reload || s.equipT < 0.35 || s.mantle || s.inspect || s.form !== "kid" || s.viewWant === "Third" && s.forcedThird) { s.charge01 = 0; s.burstLeft = 0; s.ink = Math.min(100, s.ink + 9 * h); return; }
  if (m.mode === "charge") {
    if (s.fireT >= 0) s.charge01 = Math.min(1, s.charge01 + h / m.charge);
    else { if (s.charge01 > 0.2 && s.fireUpT <= h * 1.01) shoot(s, t, m, s.charge01); s.charge01 = 0; }
  } else if (m.mode === "burst") {
    if (s.fireT >= 0 && s.burstLeft === 0 && t >= s.nextShot) { s.burstLeft = m.burst; s.nextShot = t; }
    if (s.burstLeft > 0 && t >= s.nextShot) { shoot(s, t, m, 1); s.burstLeft--; s.nextShot = t + (s.burstLeft > 0 ? gap : m.burstGap); }
  } else if (m.mode === "semi") {
    if (s.fireT >= 0 && s.fireT < h * 1.01 && t >= s.nextShot) { shoot(s, t, m, 1); s.nextShot = t + gap; }
    else if (s.fireT >= 0 && t >= s.nextShot && s.inp.autoSemi) { shoot(s, t, m, 1); s.nextShot = t + gap; }
  } else if (s.fireT >= 0 && t >= s.nextShot) { shoot(s, t, m, 1); s.nextShot = t + gap; }
  if (s.inkUseT > 0.9) s.ink = Math.min(100, s.ink + 9 * h);
}

function shoot(s, t, m, power) {
  const R = rng(s.shotCount * 7919 + 13);
  const eye = [s.pos[0], s.eyeY.x + s.drop.x + s.dip.x, s.pos[2]];
  const n = m.pellets || 1;
  const moving = clamp(s.speed / 24, 0, 1.5), air = s.grounded ? 0 : 1;
  const spread = (m.spread * (1 + moving * 0.6 + air * 0.8) * (1 - 0.6 * s.ads01)) * (m.mode === "charge" ? (1 - power) * 3 + 0.1 : 1);
  const pellets = [];
  for (let i = 0; i < n; i++) {
    const a = R() * Math.PI * 2, r = Math.sqrt(R()) * spread;
    const yaw = s.yaw + Math.cos(a) * r + s.recoilYaw.x, pitch = s.pitch + Math.sin(a) * r + s.recoil.x;
    const d = lookDir(yaw, pitch);
    const hit = hitScan(s, eye, d, m.range, t);
    pellets.push({ dir: d, ...hit });
    if (hit.bot >= 0) { s.botHp[hit.bot] -= m.dmg * (m.mode === "charge" ? power : 1); s.botHitT[hit.bot] = t; s.hitT = 0; s.hitCount++;
      if (s.botHp[hit.bot] <= 0 && s.botDeadAt[hit.bot] < t - s.respawn) { s.botHp[hit.bot] = 100; s.botDeadAt[hit.bot] = t; s.killT = 0; s.events.push({ t, type: "splat", bot: hit.bot }); } }
  }
  const shot = { t, i: s.shotCount, gun: s.gun, eye, pellets, power };
  s.shots.push(shot); if (s.shots.length > 80) s.shots.shift();
  s.shotCount++; s.lastShotT = 0; s.ink = Math.max(0, s.ink - m.ink); s.inkUseT = 0;
  const kick = CAM_RECOIL[s.gun] ?? 0; s.recoil.v += kick * s.recoil.w * 2.7 * (1 - 0.4 * s.ads01); s.recoilYaw.v += (R() - 0.5) * kick * 0.5 * s.recoilYaw.w * 2.7; // peak ≈ kick (critically damped)
  s.events.push({ t, type: "shot", shot });
}

// bots are pure functions of t: bot.at(t) → { pos:[x,y,z], yaw, ... }; hit = ray vs a 3×5.8 box around the bot
function hitScan(s, o, d, range, t) {
  let best = { dist: range, point: [o[0] + d[0] * range, o[1] + d[1] * range, o[2] + d[2] * range], normal: [0, 1, 0], bot: -1, world: false };
  const w = s.col.raycast(o, d, range); if (w) best = { dist: w.dist, point: w.point, normal: w.normal, bot: -1, world: true };
  s.bots.forEach((b, i) => {
    if (s.botDeadAt[i] > t - s.respawn && s.botDeadAt[i] <= t) return;
    const st = b.at(t); if (!st || st.hidden) return; const c = [st.pos[0], st.pos[1] + 2.9, st.pos[2]]; const hx = 1.5, hy = 2.9;
    let t0 = 0, t1 = best.dist, ok = true;
    for (let k = 0; k < 3; k++) { const hh = k === 1 ? hy : hx; const p = o[k] - c[k]; if (Math.abs(d[k]) < 1e-9) { if (Math.abs(p) > hh) { ok = false; break; } continue; }
      let a = (-hh - p) / d[k], bb = (hh - p) / d[k]; if (a > bb) [a, bb] = [bb, a]; t0 = Math.max(t0, a); t1 = Math.min(t1, bb); if (t0 > t1) { ok = false; break; } }
    if (ok && t0 < best.dist) best = { dist: t0, point: [o[0] + d[0] * t0, o[1] + d[1] * t0, o[2] + d[2] * t0], normal: [-d[0], -d[1], -d[2]], bot: i, world: false };
  });
  return best;
}

// the camera pose for rendering: first-person eye, third-person boom, and the blend between them
export function cameraPose(s) {
  const C = T.cam; const bob = s.inp && s.inp.camPreset === "today" ? Object.assign({}, C.bob, TODAY.bob) : C.bob;
  const amp = s.bob01; const ph = s.bobPhase;
  const bobY = -Math.abs(Math.sin(ph)) * bob.height * amp * 1.0 + bob.height * 0.5 * amp;
  const bobX = Math.sin(ph) * bob.side * amp; // side sway on every other step (phase runs half speed for the side)
  const F = fwdOf(s.yaw), Rt = rightOf(s.yaw);
  const eye = [s.pos[0] + F[0] * C.eyeForward + Rt[0] * bobX, s.eyeY.x + s.dip.x + s.drop.x + bobY, s.pos[2] + F[1] * C.eyeForward + Rt[1] * bobX];
  const pitch = s.pitch + s.recoil.x - s.dip.x * C.land.pitch * 0.5 * 0, yaw = s.yaw + s.recoilYaw.x;
  const rollFP = s.roll + Math.sin(ph) * bob.roll * amp;
  // third person: pivot above the feet, boom straight back along the look
  const pivot = s.form === "squid" ? (s.inp && s.inp.swim ? 4.6 : 5.2) : C.third.pivot; // CameraConfig.Pivot Kid 7.4 / Squid 5.2 / Submerged 4.6
  const pv = [s.pos[0], s.pos[1] + pivot + C.third.lensLift + (s.form === "squid" ? 0 : s.drop.x * 0.4), s.pos[2]];
  const ld = lookDir(yaw, pitch);
  let boom = C.third.boom * (s.form === "squid" ? 16.4 / 18 : 1) + (s.inp && s.inp.superjump ? 4.8 : 0); // CameraConfig.Boom.Squid / FlightExtra
  const hit = s.col.raycast(pv, [-ld[0], -ld[1], -ld[2]], boom + 1.2); if (hit) boom = Math.max(1.8, hit.dist - 1.2);
  const tp = [pv[0] - ld[0] * boom, pv[1] - ld[1] * boom, pv[2] - ld[2] * boom];
  const u = smooth(s.viewBlend);
  const pos = [lerp(tp[0], eye[0], u), lerp(tp[1], eye[1], u), lerp(tp[2], eye[2], u)];
  return { pos, yaw, pitch, roll: rollFP * u, fovV: vfov(s.fovH.x), eye, tp, blend: u };
}
