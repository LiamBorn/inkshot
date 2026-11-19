// engine.js — the three.js first-person preview engine for the fp_rework plan videos (fp-engine-movement, 2026-10-20).
// A scene file registers scenes; tools/record.mjs steps window.__mk.run(t) frame by frame in headless Chrome.
//   import * as E from "../engine/engine.js";
//   E.scene("fp_movement", 24, { spawn, track: (t) => ({ move, look, jump, slide, fire, ads, gun, view, ... }), captions, title });
// Everything is a pure function of t: the sim integrates at fixed 1/240 s steps from 0 (sim.js); a frame earlier than the
// last one re-runs the sim from 0. Full API: preview/engine/API.md.
import * as THREE from "three";
import * as WORLD from "./world.js";
import { buildBody } from "./body.js";
import * as SIM from "./sim.js";
import * as O from "./overlay.js";
import { RoomEnvironment } from "three/addons/environments/RoomEnvironment.js";

export { THREE, SIM, WORLD, O };
export const T = SIM.T;
export const INK = WORLD.INK;
export const W = 1920, H = 1080;
const D2R = Math.PI / 180;
const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
const lerp = (a, b, u) => a + (b - a) * u;
const smooth = (u) => { u = clamp(u, 0, 1); return u * u * (3 - 2 * u); };
const BASE = new URL("./", import.meta.url);
const PREVIEW = new URL("../", import.meta.url);

const scenes = {};
let booted = false, bootOpts = {};
const BROWSER = typeof document !== "undefined";
export function scene(name, duration, def = {}) { scenes[name] = { name, duration, ...def }; if (!booted && BROWSER) { booted = true; setTimeout(() => boot(bootOpts), 0); } return scenes[name]; }
// node tools (tools/trace.mjs): the registered scenes + a collision-only world, no rendering
export const _scenes = scenes;
export function _headless(col) { world = { col }; }
export function options(o) { Object.assign(bootOpts, o); }

// ------------------------------------------------------------------ optional modules (weapons, hud): probe the folder
// listing first so a missing file never logs a page error (record.mjs fails a render on any page error).
function listing(dir) { try { const x = new XMLHttpRequest(); x.open("GET", new URL(dir, PREVIEW).href, false); x.send(); return x.responseText || ""; } catch { return ""; } }
const has = (txt, f) => txt.includes(`addRow("${f}"`) || txt.includes(`"${f}"`);
export const MOD = { weapons: null, guns: null, hud: null, stubs: [] };
async function loadModules() {
  const wl = listing("weapons/"), hl = listing("hud/");
  if (has(wl, "index.js")) { try { MOD.weapons = await import("../weapons/index.js"); } catch (e) { console.warn("weapons/index.js failed: " + e.message); } }
  if (!MOD.weapons && has(wl, "guns.js")) { try { MOD.guns = await import("../weapons/guns.js"); } catch (e) { console.warn("weapons/guns.js failed: " + e.message); } }
  if (has(hl, "index.js")) { try { MOD.hud = await import("../hud/index.js"); } catch (e) { console.warn("hud/index.js failed: " + e.message); } }
  if (!MOD.weapons && !MOD.guns) MOD.stubs.push("gun");
  if (!MOD.hud) MOD.stubs.push("crosshair");
}
function buildGunAny(gunId, ink) {
  const f = (MOD.weapons && MOD.weapons.buildGun) || (MOD.guns && MOD.guns.buildGun);
  if (f) { try { const g = f(THREE, gunId, { ink }); if (g) return g; } catch (e) { console.warn("buildGun " + gunId + ": " + e.message); } }
  return stubGun(gunId, ink);
}
function stubGun(gunId, ink = "#ff9f1c") {
  const g = new THREE.Group(); const iv = new THREE.MeshStandardMaterial({ color: 0xf1ede2, roughness: 0.45 }), dk = new THREE.MeshStandardMaterial({ color: 0x2b2d36, roughness: 0.5 });
  const inkM = new THREE.MeshStandardMaterial({ color: ink, roughness: 0.15, emissive: ink, emissiveIntensity: 0.3 });
  const L = { InkSniper: 3.4, InkRPG: 3.2, InkShotgun: 2.5, InkPistol: 1.3 }[gunId] || 2.6;
  const box = (w, h, d, m, x, y, z) => { const b = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), m); b.position.set(x, y, z); g.add(b); return b; };
  box(0.32, 0.42, L, iv, 0, 0.3, -L / 2 + 0.3); box(0.22, 0.6, 0.3, dk, 0, -0.1, 0.05); box(0.26, 0.26, L * 0.4, inkM, 0, 0.62, -L * 0.35);
  const m = new THREE.Object3D(); m.name = "muzzle"; m.position.set(0, 0.3, -L + 0.3); g.add(m); return g;
}

// ------------------------------------------------------------------ boot
let R, vmScene, vmCam, cam, overlay, g, world, body, playerGun, viewRoot, vmGun, vmArms, fx, stubFx, curGunId;
const actorBodies = []; let sceneRoot;
export async function boot(opts = {}) {
  const style = document.createElement("style");
  style.textContent = `@font-face { font-family: "FredokaLocal"; src: url("${new URL("fonts/FredokaOne-Regular.ttf", PREVIEW)}") format("truetype"); font-display: block; }
    html,body{margin:0;background:#000;overflow:hidden} canvas{display:block;position:absolute;left:0;top:0}`;
  document.head.appendChild(style);
  R = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true, powerPreference: "high-performance" });
  R.setPixelRatio(1); R.setSize(W, H); R.shadowMap.enabled = true; R.shadowMap.type = THREE.PCFSoftShadowMap;
  R.toneMapping = THREE.ACESFilmicToneMapping; R.toneMappingExposure = 1.05; R.outputColorSpace = THREE.SRGBColorSpace; R.autoClear = false;
  document.body.appendChild(R.domElement);
  overlay = document.createElement("canvas"); overlay.width = W; overlay.height = H; document.body.appendChild(overlay); g = overlay.getContext("2d");
  await loadModules();
  world = await WORLD.buildWorld(R, { base: BASE, props: opts.props !== false, backdrop: true });
  WORLD.paintMap(world, { seed: 11, count: 340 });
  world.ink.markStatic();
  sceneRoot = new THREE.Group(); world.scene.add(sceneRoot);
  cam = new THREE.PerspectiveCamera(70, W / H, 0.08, 6000); cam.rotation.order = "YXZ";
  // the viewmodel draws in its own pass (same projection, depth cleared) so it never clips into walls
  vmScene = new THREE.Scene(); vmCam = new THREE.PerspectiveCamera(70, W / H, 0.02, 60);
  vmScene.add(new THREE.HemisphereLight(0xe6f2ff, 0x8a7a66, 1.25)); const vs = new THREE.DirectionalLight(0xfff3e0, 2.2); vs.name = "vmSun"; vmScene.add(vs); vmScene.add(vs.target);
  viewRoot = new THREE.Group(); vmScene.add(viewRoot);
  { const pm = new THREE.PMREMGenerator(R); vmScene.environment = pm.fromScene(new RoomEnvironment(), 0.04).texture; pm.dispose(); }   // soft reflections for the textured models
  body = buildBody({ ink: INK.ally }); world.scene.add(body.root);
  if (MOD.weapons && (MOD.weapons.fireFx || MOD.weapons.createFx)) { try { fx = (MOD.weapons.createFx || MOD.weapons.fireFx)(THREE, fxCtx()); } catch (e) { console.warn("fireFx: " + e.message); fx = null; } }
  if (!fx) stubFx = makeStubFx();
  await document.fonts.load(`40px "FredokaLocal"`).catch(() => {});
  window.__engine = { MOD, T, world, cam, R, API };
  const first = Object.keys(scenes)[0]; if (first) { demo(first, true); await run(0); }
  window.isReady = true;
}
function fxCtx() {
  return { THREE, scene: world.scene, viewRoot, camera: cam, vmCamera: vmCam, ink: INK,
    raycast: (o, d, max) => world.col.raycast(o, d, max), addSplat: (p, n, color, size, seed, t0) => world.ink.add(p, n, color, size, seed, t0),
    muzzleWorld: () => muzzleWorld(), engine: API };
}

// ------------------------------------------------------------------ scenes
let cur = null, captionsOn = true, sim = null, actors = [], hist = [], hudTrack = null, hudSim = null; const evLog = [];
function demo(name, captions = true) {
  cur = scenes[name]; if (!cur) throw new Error("no scene " + name); captionsOn = captions !== false;
  sceneRoot.clear(); for (const b of actorBodies) world.scene.remove(b.root); actorBodies.length = 0;
  if (cur.tuning) applyTuning(cur.tuning);
  if (cur.setup) cur.setup(API);
  if (cur.paint) WORLD.paintMap(world, cur.paint);
  world.ink.markStatic();
  resetSim();
}
let tuningBackup = null;
function applyTuning(over) { if (!tuningBackup) tuningBackup = JSON.parse(JSON.stringify(T)); const restore = (dst, src) => { for (const k in src) { if (src[k] && typeof src[k] === "object" && !Array.isArray(src[k])) restore(dst[k], src[k]); else dst[k] = src[k]; } }; restore(T, tuningBackup); restore(T, over); }
function resetSim() {
  world.ink.reset();
  const meta = Object.assign({}, SIM.GUN_META, (MOD.weapons && MOD.weapons.META) || {});
  actors = (cur.actors || []).map((a, i) => {
    const s = SIM.newSim({ spawn: a.spawn, col: world.col, track: a.track, bots: [], meta });
    let b = actorBodies[i]; if (!b) { b = buildBody({ ink: a.team === "ally" ? INK.ally : INK.enemy }); b.setGun(buildGunAny(a.gun || "InkAK", a.team === "ally" ? INK.allyHex : INK.enemyHex)); world.scene.add(b.root); actorBodies[i] = b; }
    return { def: a, s, body: b };
  });
  const bots = [...(cur.bots || []).map((b) => ({ at: b.at, team: b.team || "enemy" })), ...actors.map((a) => ({ at: () => ({ pos: a.s.pos, yaw: a.s.yaw }), team: a.def.team || "enemy" }))];
  sim = SIM.newSim({ spawn: cur.spawn, col: world.col, track: cur.track, bots, meta, respawn: cur.respawn });
  hist = []; record(sim); evLog.length = 0;
  hudSim = MOD.hud && MOD.hud.createSim && MOD.hud.stepSim && MOD.hud.fromEngine ? MOD.hud.createSim({ gun: sim.gun || "InkAK" }) : null;
  hudTrack = (t) => hist[Math.min(hist.length - 1, Math.max(0, Math.round(t / SIM.STEP)))];
  if (MOD.weapons && MOD.weapons.vmReset) { MOD.weapons.vmReset(sim); for (const a of actors) MOD.weapons.vmReset(a.s); }
  ensureBots();
}
function record(s) { // the HUD module replays these per-step records (its own bloom / kick / hit history)
  hist[s.n] = { gun: s.gun, view: s.viewBlend > 0.5 ? "First" : "Third", fire: s.fireT >= 0, ads: s.ads, air: !s.grounded, slide: s.slide, sprint: s.sprint,
    squid: s.form === "squid", lateral: s.move[0], reload: s.reloadT < 0.02, hit: s.killT < 0.06 ? "kill" : s.hitT < 0.06 ? "hit" : null, hitId: s.hitCount,
    fov: s.fov || 70, shots: s.shotCount, ink: INK.allyHex, hudOn: true, melee: !!(s.inp && s.inp.melee), throwAim: !!(s.inp && s.inp.throwAim) };
}
function stepTo(n) {
  if (n < sim.n) resetSim();
  while (sim.n < n) {
    const t = sim.n * SIM.STEP;
    for (const a of actors) { SIM.step(a.s); if (MOD.weapons && MOD.weapons.vmStep) MOD.weapons.vmStep(a.s, SIM.STEP); }
    SIM.step(sim);
    if (MOD.weapons && MOD.weapons.vmStep) MOD.weapons.vmStep(sim, SIM.STEP);
    for (const e of sim.events) onEvent(e);
    sim.events.length = 0; for (const a of actors) a.s.events.length = 0;
    const cp = SIM.cameraPose(sim); sim.fov = cp.fovV; record(sim);
    if (hudSim) { try { MOD.hud.stepSim(hudSim, MOD.hud.fromEngine(sim, cp, { teamInk: INK.allyHex, throwAim: !!(sim.inp && sim.inp.throwAim), melee: !!(sim.inp && sim.inp.melee) }), SIM.STEP); } catch (e) { console.warn("hud.stepSim: " + e.message); hudSim = null; } }
  }
}
const PROJ_SPEED = { InkSniper: 900, InkRPG: 140, InkShotgun: 320 };
function onEvent(e) {
  if (e.type === "shot" && !(MOD.weapons && MOD.weapons.paintsImpacts)) {
    const sp = PROJ_SPEED[e.shot.gun] || 300;
    e.shot.pellets.forEach((p, i) => {
      if (!p.world && p.bot < 0) return; const tl = e.t + p.dist / sp;
      const size = e.shot.gun === "InkRPG" ? 9 : e.shot.gun === "InkShotgun" ? 1.4 : e.shot.gun === "InkSniper" ? 2.6 : 2.0;
      if (p.world) world.ink.add(p.point, p.normal, INK.ally, size * (0.8 + 0.4 * ((e.shot.i * 7 + i) % 5) / 5), e.shot.i * 31 + i, tl);
    });
  }
  if (e.type === "splat") { const st = sim.bots[e.bot].at(e.t); if (st) { const hit = world.col.raycast([st.pos[0], st.pos[1] + 2, st.pos[2]], [0, -1, 0], 10); if (hit) world.ink.add(hit.point, hit.normal, INK.ally, 9, e.bot * 13 + 5, e.t + 0.05); } }
  if (e.type !== "shot") evLog.push(Object.assign({ speed2: sim.speed, peak: sim.slidePeak }, e));
  if (cur.onEvent) cur.onEvent(e, API);
}

// ------------------------------------------------------------------ bots (pure functions of t) + their bodies
const botBodies = [];
function ensureBots() {
  for (const b of botBodies) world.scene.remove(b.root); botBodies.length = 0;
  (cur.bots || []).forEach((b) => { const bb = buildBody({ ink: b.team === "ally" ? INK.ally : INK.enemy }); bb.setGun(buildGunAny(b.gun || "InkAK", b.team === "ally" ? INK.allyHex : INK.enemyHex)); world.scene.add(bb.root); botBodies.push(bb); });
}
// keyframed path helper: keys = [[t, x, z, yaw?], ...] → at(t) with ground snap, facing, stride
export function path(keys, { y = null, face = null, pose = {} } = {}) {
  const col = () => world.col;
  return (t) => {
    let i = 0; while (i < keys.length - 2 && t > keys[i + 1][0]) i++;
    const a = keys[i], b = keys[Math.min(i + 1, keys.length - 1)]; const u = b[0] > a[0] ? clamp((t - a[0]) / (b[0] - a[0]), 0, 1) : 0; const us = smooth(u);
    const x = lerp(a[1], b[1], us), z = lerp(a[2], b[2], us); const dx = b[1] - a[1], dz = b[2] - a[2]; const L = Math.hypot(dx, dz);
    const sp = b[0] > a[0] ? (L / (b[0] - a[0])) * 6 * u * (1 - u) * 1.0 : 0;
    const gy = y != null ? y : col().groundAt(x, z, 40, 0);
    const yaw = face != null ? (typeof face === "function" ? face(t) : face) : (a[3] != null ? lerp(a[3], b[3] ?? a[3], us) : (L > 0.01 ? Math.atan2(dx, -dz) / D2R : 0));
    return { pos: [x, isFinite(gy) ? gy : 0, z], yaw, speed: sp, pose: typeof pose === "function" ? pose(t) : pose };
  };
}

// ------------------------------------------------------------------ the viewmodel: real module pose, or today's ViewGun layers
function stubPose(s, t) {
  const Gc = { off: [1.05, -1.15, -1.75], zoom: [0, -1.25, -2.9], hip: [2, 6, 7] };
  const a = s.ads01, run = clamp(s.speed / 24, 0, 1.2) * (s.grounded ? 1 : 0.3), spr = s.runPose01 || 0;
  const ph = s.bobPhase - 30 * D2R; const bx = Math.sin(ph) * 0.075 * run * (1 - 0.85 * a), by = -Math.abs(Math.cos(ph)) * 0.05 * run * (1 - 0.85 * a);
  const kick = Math.exp(-s.lastShotT * 18) * (s.lastShotT < 0.3 ? 1 : 0);
  const eq = 1 - smooth(clamp(s.equipT / 0.35, 0, 1));
  const land = Math.exp(-s.landT * 9) * clamp(s.landSpeed / 60, 0, 1);
  const pos = [lerp(Gc.off[0], Gc.zoom[0], a) + bx + spr * 0.1 - s.velLocal[0] * 0.003, lerp(Gc.off[1], Gc.zoom[1], a) + by - spr * 0.12 - eq * 1.2 - land * 0.25 - s.slide01 * 0.1 + clamp(-s.vel[1] * 0.002, -0.1, 0.1), lerp(Gc.off[2], Gc.zoom[2], a) + kick * 0.18];
  const rot = [lerp(Gc.hip[0], 0, a) - spr * 9 + kick * 6 - eq * 40 - land * 6, lerp(Gc.hip[1], 0, a) + spr * 6 + s.yawRate * -0.006, lerp(Gc.hip[2], 0, a) + spr * 10 + s.slide01 * 18 + Math.sin(ph) * 2 * run];
  return { pos, rot };
}
function poseViewmodel(s, t, vis) {
  if (curGunId !== s.gun) { // swap meshes on equip
    viewRoot.clear(); vmGun = buildGunAny(s.gun, INK.allyHex); viewRoot.add(vmGun); curGunId = s.gun;
    if (MOD.weapons && MOD.weapons.buildArms && !vmArms) { try { vmArms = MOD.weapons.buildArms(THREE, { ink: INK.allyHex }); } catch (e) { vmArms = null; } }
    if (vmArms) viewRoot.add(vmArms);
    body.setGun(buildGunAny(s.gun, INK.allyHex)); placeBody(body, s, t);   // re-pose: the new gun may belong in the inspect holder
  }
  let p = null;
  if (MOD.weapons && MOD.weapons.gunPose) { try { p = MOD.weapons.gunPose(s.gun, s, t); } catch (e) { console.warn("gunPose: " + e.message); } }
  if (!p) p = stubPose(s, t);
  vmGun.position.set(...p.pos); vmGun.rotation.set(p.rot[0] * D2R, p.rot[1] * D2R, p.rot[2] * D2R, "YXZ");
  if (vmArms && vmArms.userData && vmArms.userData.update) vmArms.userData.update(p.arms, s, t, vmGun);
  if (vmGun.userData && vmGun.userData.gun && p.gunFx) for (const k in p.gunFx) { const f = vmGun.userData.gun[k]; if (typeof f === "function") f(p.gunFx[k]); }
  viewRoot.visible = vis;
  return p;
}
const _v = new THREE.Vector3();
function muzzleWorld() { // where the visible muzzle is, in world space (first person: through the camera; third: the body's gun)
  if (!vmGun) return null; const m = vmGun.getObjectByName("muzzle"); if (!m) return null;
  vmScene.updateMatrixWorld(true); m.getWorldPosition(_v); // in camera space (viewRoot at the vm camera origin)
  const p = _v.clone().applyQuaternion(cam.quaternion).add(cam.position); return [p.x, p.y, p.z];
}

// ------------------------------------------------------------------ stub fx: ink tracers + muzzle blobs (until fireFx lands)
function makeStubFx() {
  const geo = new THREE.SphereGeometry(1, 12, 8); const mat = new THREE.MeshStandardMaterial({ color: INK.ally, roughness: 0.12, emissive: INK.ally, emissiveIntensity: 0.4 });
  const pool = Array.from({ length: 90 }, () => { const m = new THREE.Mesh(geo, mat); m.visible = false; world.scene.add(m); return m; });
  return { update(s, t) {
    let k = 0; const mz = muzzleWorld() || [s.pos[0], s.pos[1] + 3, s.pos[2]];
    for (const sh of s.shots) { const sp = PROJ_SPEED[sh.gun] || 300;
      for (const p of sh.pellets) { const age = t - sh.t; const L = p.dist; const tl = L / sp; if (age < 0 || age > tl || k >= pool.length - 2) continue;
        const u = age / tl; const a = sh.eye; const q = [lerp(a[0], p.point[0], u), lerp(a[1], p.point[1], u) - 0.4 * (1 - u), lerp(a[2], p.point[2], u)];
        for (let j = 0; j < 2 && k < pool.length; j++) { const m = pool[k++]; const uu = Math.max(0, u - j * 0.02); m.position.set(lerp(a[0], p.point[0], uu), lerp(a[1], p.point[1], uu) - 0.4 * (1 - uu), lerp(a[2], p.point[2], uu)); m.scale.setScalar(0.32 - j * 0.1); m.visible = true; }
        void q; } }
    for (; k < pool.length; k++) pool[k].visible = false;
  } };
}

// ------------------------------------------------------------------ render one frame
async function run(vt) {
  const t = cur.warp ? cur.warp(vt) : vt;                 // a scene may slow or replay the sim (video time -> sim time)
  stepTo(Math.round(t / SIM.STEP));
  const s = sim; s.t = t; s.vt = vt;
  world.ink.update(t);
  // camera
  const cp = SIM.cameraPose(s);
  let over = cur.cam ? cur.cam(t, s, API) : null;
  const camPose = over ? camFromSpec(over, cp, s) : cp;
  cam.position.set(...camPose.pos); cam.rotation.set(camPose.pitch * D2R, -camPose.yaw * D2R, -(camPose.roll || 0) * D2R, "YXZ");
  cam.fov = camPose.fovV; cam.updateProjectionMatrix(); cam.updateMatrixWorld();
  if (!over && MOD.weapons && MOD.weapons.fovKick) { camPose.fovV += 0.8 * MOD.weapons.fovKick(s); cam.fov = camPose.fovV; cam.updateProjectionMatrix(); }   // the inspect's small push-in
  s.cam = camPose; s.fov = camPose.fovV;
  // sun + shadow follow the player
  const sun = world.sun; sun.position.set(s.pos[0] + 60, s.pos[1] + 120, s.pos[2] + 40); sun.target.position.set(s.pos[0], s.pos[1], s.pos[2]); sun.target.updateMatrixWorld();
  // player body (third person / the blend); hidden from the eye in first person
  const Bl = T.cam.blend; const bodyA = over && over.showBody ? 1 : 1 - smooth((cp.blend - Bl.bodyFrom) / (Bl.bodyTo - Bl.bodyFrom));
  placeBody(body, s, t); body.setOpacity(bodyA);
  // actors (other players running the movement kit) + bots
  actors.forEach((a) => { placeBody(a.body, a.s, t); a.body.setOpacity(1); });
  (cur.bots || []).forEach((b, i) => placeBot(botBodies[i], b, i, t));
  // viewmodel
  const vis = cp.blend > Bl.gunIn && !over && !(cur.hideGun && cur.hideGun(t)) && !(hudSim && hudSim.scope > 0.5);
  const vmT = smooth((cp.blend - Bl.gunIn) / (1 - Bl.gunIn));
  const pose = poseViewmodel(s, t, vis);
  vmCam.fov = cam.fov; vmCam.updateProjectionMatrix();
  viewRoot.position.set(0, -(1 - vmT) * 1.4, 0); viewRoot.rotation.set(-(1 - vmT) * 0.5, 0, 0);
  const vsun = vmScene.getObjectByName("vmSun"); const sd = new THREE.Vector3(60, 120, 40).normalize().applyQuaternion(cam.quaternion.clone().invert()); vsun.position.copy(sd.multiplyScalar(10)); vsun.target.position.set(0, 0, 0); vsun.target.updateMatrixWorld();
  if (fx) { try { fx.update(s, t, { pose, cam: camPose, vis }); } catch (e) { console.warn("fx.update: " + e.message); fx = null; } }
  else if (stubFx) stubFx.update(s, t);
  if (cur.frame) cur.frame(t, s, API, vt);
  // passes: world, viewmodel (depth cleared), picture-in-picture
  R.setViewport(0, 0, W, H); R.setScissorTest(false); R.clear(); R.render(world.scene, cam);
  if (vis) { R.clearDepth(); R.render(vmScene, vmCam); }
  const pip = cur.pip ? cur.pip(t, s, API) : null;
  if (pip) renderPip(pip, s, t);
  // overlay
  g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha = 1; g.clearRect(0, 0, W, H);
  drawOverlay(vt, s, cp, pip, over);
}
function camFromSpec(o, cp, s) {
  const from = o.pos, at = o.at === "player" || !o.at ? [s.pos[0], s.pos[1] + 3.2, s.pos[2]] : o.at;
  const d = [at[0] - from[0], at[1] - from[1], at[2] - from[2]]; const L = Math.hypot(...d);
  const yaw = Math.atan2(d[0], -d[2]) / D2R, pitch = Math.asin(d[1] / L) / D2R;
  let pose = { pos: from, yaw, pitch, roll: 0, fovV: o.fovV || 50, blend: 0 };
  if (o.mix != null) { const u = smooth(o.mix); pose = { pos: [lerp(from[0], cp.pos[0], u), lerp(from[1], cp.pos[1], u), lerp(from[2], cp.pos[2], u)], yaw: lerpAng(yaw, cp.yaw, u), pitch: lerp(pitch, cp.pitch, u), roll: cp.roll * u, fovV: lerp(pose.fovV, cp.fovV, u), blend: 0 }; }
  return pose;
}
function lerpAng(a, b, u) { let d = ((b - a + 540) % 360) - 180; return a + d * u; }
function placeBody(b, s, t) {
  b.root.position.set(s.pos[0], s.pos[1], s.pos[2]); b.root.rotation.set(0, -s.yaw * D2R + Math.PI * 0, 0);
  b.root.rotation.y = -s.yaw * D2R; // body faces the look (−Z forward at yaw 0)
  const run01 = clamp(s.speed / 24, 0, 1.3) * (s.grounded ? 1 : 0.4);
  b.pose({ phase: s.bobPhase, run01, sprint01: 0, slide01: s.slide01, air01: s.grounded || s.mantle ? 0 : 1, mantle01: s.mantle01,
    aimPitch: s.pitch, squid01: s.squid01, wave: t, roll: s.wallrun ? s.wallSide * -12 : 0,
    inspect: MOD.weapons && MOD.weapons.bodyInspect ? MOD.weapons.bodyInspect(s, t) : null });
}
function placeBot(bb, b, i, t) {
  const st = b.at(t); if (!st || st.hidden) { bb.root.visible = false; return; }
  const dead = sim.botDeadAt[i]; const sinceDeath = t - dead;
  if (sinceDeath >= 0 && sinceDeath < (cur.respawn ?? 3)) { bb.root.visible = sinceDeath < 0.12; bb.root.scale.setScalar(1 + sinceDeath * 3); return; }
  bb.root.visible = true; bb.root.scale.setScalar(1); bb.setOpacity(1);
  bb.root.position.set(...st.pos); bb.root.rotation.y = -(st.yaw || 0) * D2R;
  const hit = t - sim.botHitT[i]; const flash = hit >= 0 && hit < 0.12 ? 1 - hit / 0.12 : 0;
  bb.mats.suit.emissive.setRGB(flash * 0.9, flash * 0.5, flash * 0.1);
  const sp = st.speed || 0; bb.pose(Object.assign({ phase: t * (sp > 1 ? 9 : 0), run01: clamp(sp / 20, 0, 1.2), aimPitch: 0 }, st.pose || {}));
}
function renderPip(p, s, t) {
  const [x, y, w, h] = p.rect; const pc = new THREE.PerspectiveCamera(p.fovV || 45, w / h, 0.1, 6000);
  const at = p.at === "player" || !p.at ? [s.pos[0], s.pos[1] + 2.8, s.pos[2]] : p.at;
  let from = p.from;
  if (p.from === "chase") { const yaw = (p.yaw ?? s.yaw + 135) * D2R; from = [s.pos[0] - Math.sin(yaw) * 16, s.pos[1] + 7, s.pos[2] + Math.cos(yaw) * 16]; }
  pc.position.set(...from); pc.lookAt(new THREE.Vector3(...at)); pc.updateMatrixWorld();
  body.setOpacity(1); // the others see the body
  R.setViewport(x, H - y - h, w, h); R.setScissor(x, H - y - h, w, h); R.setScissorTest(true); R.clear(); R.render(world.scene, pc); R.setScissorTest(false); R.setViewport(0, 0, W, H);
}

// ------------------------------------------------------------------ overlay (HUD, speed lines, captions)
function drawOverlay(t, s, cp, pip, over) {
  const fpA = over ? 0 : smooth((cp.blend - 0.6) / 0.4);
  const hudOn = cur.hud !== false;
  if (!over) O.speedLines(g, t, s.speedLines * (cur.speedLines === false ? 0 : 1));
  if (!over && s.slide01 > 0.02) O.edgeDarken(g, 0.28 * s.slide01);
  if (hudOn && !over) {
    if (MOD.hud && hudSim) { try { MOD.hud.drawHud(g, hudSim, t, { w: W, h: H }); } catch (e) { console.warn("hud: " + e.message); MOD.hud = null; } }
    else if (MOD.hud) {
      const hs = Object.assign({}, s, { track: hudTrack, hudKey: cur.name + ":" + (cur.version || 0), view: cp.blend > 0.5 ? "First" : "Third", fov: cp.fovV });
      try { if (MOD.hud.drawHud) MOD.hud.drawHud(g, hs, t, { w: W, h: H }); else { MOD.hud.drawScope?.(g, hs, t, { w: W, h: H }); MOD.hud.drawCrosshair?.(g, s.gun, hs, t, { w: W, h: H }); MOD.hud.drawInkArc?.(g, hs, t, { w: W, h: H }); MOD.hud.drawHitMarker?.(g, hs, t, { w: W, h: H }); } }
      catch (e) { console.warn("hud: " + e.message); MOD.hud = null; }
    } else if (fpA > 0 || cp.blend < 0.5) { O.stubCrosshair(g, s); O.stubInkArc(g, s); }
  }
  if (pip) O.pipFrame(g, pip.rect, pip.title || "WHAT OTHERS SEE", pip.color);
  // RIVALS-look layout (analysis/RIVALS_LOOK.md §4): the bottom of the frame belongs to the gun + forearm, so the readout
  // and the key strip sit small at the top right, captions top-left, the move feed under them
  if (cur.readout !== false) { const rs = cur.readoutOf ? cur.readoutOf(t, s, API) : null; g.save(); g.translate(W - 28 - 336 * 0.78, 22); g.scale(0.78, 0.78);
    O.readout(g, rs ? readoutRows(rs, { blend: 1, fovV: cp.fovV }, "WATCHING") : readoutRows(s, cp), { x: 0, y: 0 }); g.restore(); }
  if (cur.keys !== false && !over) { const extra = cur.keyExtra ? cur.keyExtra(s.inp, s) : []; const kw = O.keyStripWidth(extra), k = 0.6;
    g.save(); g.translate(W - 28 - kw * k, 22 + 130 * 0.78 + 14); g.scale(k, k); O.keyStrip(g, s, s.inp, { extra, x: 19, y: 33 }); g.restore(); }
  if (cur.moveFeed) O.moveFeed(g, t, evLog, Object.assign({ y0: 208 }, cur.moveFeed));
  if (cur.overlay) cur.overlay(g, t, s, API);
  O.mockBadge(g, (cur.title && cur.title.cat) || "CAMERA", MOD.stubs.length ? "stub " + MOD.stubs.join("+") : "");
  if (captionsOn) O.captions(g, t, cur.captions, cur.captionsTop !== false);
  O.titleCard(g, t, cur.title || {});
}
function stateName(s) {
  if (s.form === "squid") return ["INK FORM", "#ff9f1c"]; if (s.inp && s.inp.superjump) return ["SUPER JUMP", "#ff9f1c"];
  if (s.mantle) return [s.vault ? "VAULT" : "MANTLE", "#ffcf3a"]; if (s.wallrun) return ["WALL-RUN", "#ffcf3a"];
  if (s.slide) return ["SLIDE", "#b6f23a"]; if (!s.grounded) return ["AIR", "#ff6fd1"]; if (s.speed > 2) return ["RUN", "#fff"]; return ["IDLE", "rgba(255,255,255,0.7)"];
}
function readoutRows(s, cp, who) {
  const [nm, c] = stateName(s); const hf = 2 * Math.atan(Math.tan(cp.fovV * D2R / 2) * 16 / 9) / D2R;
  if (who) return [[who, "BLUE ENEMY", "#5f8bff"], ["STATE", nm, c], ["SPEED", `${s.speed.toFixed(1)} studs/s`], ["VIEW", "spectator cam"]];
  return [["STATE", nm, c], ["SPEED", `${s.speed.toFixed(1)} studs/s`], ["FOV", `${hf.toFixed(0)}° h / ${cp.fovV.toFixed(0)}° v`], ["VIEW", cp.blend > 0.98 ? "1st person" : cp.blend < 0.02 ? "3rd person" : `blend ${(cp.blend * 100).toFixed(0)}%`]];
}

// ------------------------------------------------------------------ API for scene files
export const API = {
  get events() { return evLog; },
  get actors() { return actors.map((a) => a.s); },
  get world() { return world; }, get sim() { return sim; }, get camera() { return cam; }, get scene() { return sceneRoot; }, get body() { return body; }, MOD, T, INK, THREE,
  // scene props: an AABB box that also collides (c = centre, h = half size)
  box(c, h, color = 0xe9e4da) { const m = new THREE.Mesh(new THREE.BoxGeometry(h[0] * 2, h[1] * 2, h[2] * 2), new THREE.MeshStandardMaterial({ color, roughness: 0.6 })); m.position.set(...c); m.castShadow = m.receiveShadow = true; sceneRoot.add(m); world.col.addBox(c, h); return m; },
  splat(p, n, team = "ally", size = 4, seed = 1) { world.ink.add(p, n, team === "ally" ? INK.ally : INK.enemy, size, seed); },
  groundAt(x, z, from = 60) { return world.col.groundAt(x, z, from, 0); },
  raycast(o, d, max) { return world.col.raycast(o, d, max); },
  buildBody, buildGun: buildGunAny,
};

// ------------------------------------------------------------------ record.mjs hooks
if (BROWSER) window.__mk = {
  demo, run,
  still: async (name, t) => { demo(name, true); await run(t); },
  get durations() { const o = {}; for (const k in scenes) o[k] = scenes[k].duration; return o; },
  cues: (name) => ({ duration: scenes[name].duration, cues: scenes[name].cues || [] }),
};

// ------------------------------------------------------------------ track helpers (keyframes → smooth curves, pure in t)
// keys(t, [[t0, v0], [t1, v1], ...]) — smootherstep between keys; values may be numbers or arrays
export function keys(t, k, ease = "smooth") {
  if (t <= k[0][0]) return k[0][1]; if (t >= k[k.length - 1][0]) return k[k.length - 1][1];
  let i = 0; while (t > k[i + 1][0]) i++;
  const a = k[i], b = k[i + 1]; let u = (t - a[0]) / (b[0] - a[0]);
  u = ease === "linear" ? u : ease === "in" ? u * u : ease === "out" ? 1 - (1 - u) * (1 - u) : u * u * u * (u * (u * 6 - 15) + 10);
  return Array.isArray(a[1]) ? a[1].map((v, j) => lerp(v, b[1][j], u)) : lerp(a[1], b[1], u);
}
export const between = (t, a, b) => t >= a && t < b;
// press(t, at, dur): true for dur seconds from `at` (an edge for slide / jump / reload)
export const press = (t, at, dur = 0.1) => t >= at && t < at + dur;

// spline(t, [[t0, v0], [t1, v1], ...]) — Catmull-Rom through the keys (mouse-like look curves that flow through each
// key instead of stopping at it); values may be numbers or arrays; clamped at the ends
export function spline(t, k) {
  if (t <= k[0][0]) return k[0][1]; const n = k.length; if (t >= k[n - 1][0]) return k[n - 1][1];
  let i = 0; while (t > k[i + 1][0]) i++;
  const p0 = k[Math.max(0, i - 1)], p1 = k[i], p2 = k[i + 1], p3 = k[Math.min(n - 1, i + 2)];
  const u = (t - p1[0]) / (p2[0] - p1[0]); const dt = p2[0] - p1[0];
  const f = (a, b, c, d) => { const m1 = p0 === p1 ? 0 : ((c - a) / (p2[0] - p0[0])) * dt, m2 = p3 === p2 ? 0 : ((d - b) / (p3[0] - p1[0])) * dt;
    const u2 = u * u, u3 = u2 * u; return (2 * u3 - 3 * u2 + 1) * b + (u3 - 2 * u2 + u) * m1 + (-2 * u3 + 3 * u2) * c + (u3 - u2) * m2; };
  return Array.isArray(p1[1]) ? p1[1].map((_, j) => f(p0[1][j], p1[1][j], p2[1][j], p3[1][j])) : f(p0[1], p1[1], p2[1], p3[1]);
}
// seg(t, list): the first entry of [[tEnd, value], ...] whose tEnd > t (step input timelines: move keys)
export function seg(t, list) { for (const [e, v] of list) if (t < e) return v; return list[list.length - 1][1]; }
