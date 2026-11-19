// weapons/index.js — the first-person gun + arms for the weapon_inspect plan videos (2026-11-10).
// Hooks for engine.js: buildGun, buildArms, gunPose, vmStep, vmReset, META, plus bodyInspect (third person) and
// inspectInfo (HUD / captions). Numbers marked LIVE were read from the WIP place on 2026-11-10 (CameraConfig.
// FirstPerson.ViewModel, FPSViewModels rigs, InspectMotion / InspectConfig); the rest is this plan's proposal.
import * as THREE from "three";
import { FBXLoader } from "three/addons/loaders/FBXLoader.js";
import { buildGun as buildIvory, SPEC as IVORY } from "./guns_ivory.js";
import { buildArms as buildArmsOne, ARM } from "./arms.js";
import { PRESETS, sample, beatAt, composeQuat, speedAt, mono } from "./inspect.js";

const D2R = Math.PI / 180;
const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
const lerp = (a, b, u) => a + (b - a) * u;
const smooth = (u) => { u = clamp(u, 0, 1); return u * u * (3 - 2 * u); };
const V = (a) => new THREE.Vector3(a[0], a[1], a[2]);

// ---------------------------------------------------------------- the guns
// LIVE: Rigs (which arm rig carries which gun) and the hip spot. The rig's Root sits at camera * hip, hip =
// (Offset + BodyRest) * s - BodyRest with Offset (0.9, -1.3, -1.3), s = tan(35 deg) / tan(fov / 2) = 0.8345 at the live
// 80 deg vertical FOV; the game's gun Grip = Body * (0, -0.35, 0.85) (rifle rig) / (0, -0.35, 0.6) (pistol rig), turned
// so the barrel lies along the view (AimAtCrosshair). In this preview a gun's origin is on its barrel line.
const HIP = { Rifle: [0.99, -1.27, -1.24], Pistol: [0.94, -1.23, -1.4] };
export const GUNS = {
  InkAK: { name: "Ink AK", preset: "Rifle", rig: "Rifle" },
  InkBurstRifle: { name: "Ink Burst Rifle", preset: "Rifle", rig: "Rifle" },
  InkShotgun: { name: "Ink Shotgun", preset: "Rifle", rig: "Rifle", pump: true },
  InkSniper: { name: "Ink Sniper", preset: "Long", rig: "Rifle" },
  InkRPG: { name: "Ink RPG", preset: "Heavy", rig: "Rifle" },
  InkPistol: { name: "Ink Pistol", preset: "Pistol", rig: "Pistol" },
  // the user's new Blender models (blender/*/export, FBX + 4 maps; not in Studio yet)
  NewSMG: { name: "SMG (new model)", preset: "Rifle", rig: "Rifle", dir: "SMG" },
  NewShotgun: { name: "Shotgun (new model)", preset: "Rifle", rig: "Rifle", dir: "Shotgun", pump: true },
  NewSniper: { name: "Sniper (new model)", preset: "Long", rig: "Rifle", dir: "Sniper" },
  NewLauncher: { name: "Launcher (new model)", preset: "Heavy", rig: "Rifle", dir: "Launcher" },
  NewMinigun: { name: "Minigun (new model)", preset: "Heavy", rig: "Rifle", dir: "Minigun" },
  NewGrenadeLauncher: { name: "Grenade Launcher (new model)", preset: "Heavy", rig: "Rifle", dir: "GrenadeLauncher" },
};

// firing table for the sim (LIVE WeaponConfig numbers, mirrors of 2026-10; the new models borrow their class's)
const M = (o) => o;
export const META = {
  InkAK: M({ mode: "auto", rpm: 600, spread: 2.2, recoil: 0, dmg: 34, ink: 1, range: 109, zoomH: 96 }),
  InkBurstRifle: M({ mode: "burst", rpm: 857, burst: 3, burstGap: 0.3, spread: 1.4, recoil: 0, dmg: 40, ink: 1.25, range: 128, zoomH: 90 }),
  InkShotgun: M({ mode: "semi", rpm: 100, pellets: 8, spread: 7, recoil: 2.0, dmg: 16, ink: 5, range: 52, zoomH: 102 }),
  InkSniper: M({ mode: "charge", rpm: 171, charge: 0.55, spread: 0.2, recoil: 0.7, dmg: 120, ink: 6, range: 138, zoomH: 40 }),
  InkRPG: M({ mode: "semi", rpm: 27, rocket: true, spread: 0.5, recoil: 4.3, dmg: 150, ink: 25, range: 98, zoomH: 98 }),
  InkPistol: M({ mode: "semi", rpm: 400, spread: 1.6, recoil: 0, dmg: 32, ink: 1.5, range: 100, zoomH: 100 }),
};
for (const [id, like] of [["NewSMG", "InkAK"], ["NewShotgun", "InkShotgun"], ["NewSniper", "InkSniper"], ["NewLauncher", "InkRPG"], ["NewMinigun", "InkAK"], ["NewGrenadeLauncher", "InkRPG"]]) META[id] = META[like];

// ---------------------------------------------------------------- the new models: FBX + colour / metalness / roughness / normal
const NEW = {};
async function loadNew(id) {
  const d = GUNS[id].dir, base = new URL(`./assets/new/${d}/`, import.meta.url);
  const man = await (await fetch(new URL("manifest.json", base))).json();
  const mgr = new THREE.LoadingManager(); mgr.setURLModifier((u) => u.replace(/[^/]+\.fbm\//, ""));   // the FBX names its maps in a .fbm folder: they sit beside it here
  const fbx = await new FBXLoader(mgr).loadAsync(new URL(`${d}.fbx`, base).href);
  const tl = new THREE.TextureLoader(); const tex = (n, srgb) => new Promise((res) => tl.load(new URL(`${d}_${n}.png`, base).href, (t) => { t.colorSpace = srgb ? THREE.SRGBColorSpace : THREE.NoColorSpace; t.anisotropy = 8; res(t); }, undefined, () => res(null)));
  const [map, metalnessMap, roughnessMap, normalMap] = await Promise.all([tex("ColorMap", true), tex("MetalnessMap", false), tex("RoughnessMap", false), tex("NormalMap", false)]);
  const mat = new THREE.MeshStandardMaterial({ map, metalnessMap, roughnessMap, normalMap, metalness: 1, roughness: 1, envMapIntensity: 1.0 });
  const holder = new THREE.Group(); holder.add(fbx);
  fbx.traverse((o) => { if (o.isMesh) { o.material = mat; o.castShadow = true; } });
  // size it from the manifest: the FBX's own unit scale is not trusted
  holder.updateMatrixWorld(true); let box = new THREE.Box3().setFromObject(holder); const size = box.getSize(new THREE.Vector3());
  const dims = [size.x, size.y, size.z], longest = dims.indexOf(Math.max(...dims));
  NEW[id] = { holder, man, raw: { size: dims, longest, min: box.min.toArray(), max: box.max.toArray() } };
  const k = man.size_studs.length / dims[longest]; fbx.scale.multiplyScalar(k);
  // the barrel must run along -Z with +Y up: if the model's long axis came in as X or Y, turn it (reported in __dbg)
  if (longest === 0) fbx.rotation.y += Math.PI / 2; else if (longest === 1) fbx.rotation.x += -Math.PI / 2;
  holder.updateMatrixWorld(true); box = new THREE.Box3().setFromObject(holder);
  // origin = the palm on the grip (the manifest's pivot); the muzzle must be at -Z: flip if the box says otherwise
  if (Math.abs(box.max.z) > Math.abs(box.min.z) * 1.15) { fbx.rotation.y += Math.PI; holder.updateMatrixWorld(true); box = new THREE.Box3().setFromObject(holder); }
  NEW[id].box = box; NEW[id].mat = mat;
}
await Promise.all(Object.keys(GUNS).filter((id) => GUNS[id].dir).map((id) => loadNew(id).catch((e) => { console.warn("new model " + id + ": " + e.message); })));

// spec per gun: box centre, hand points (gun space: origin = grip, -Z barrel, +Y up)
const specCache = {};
function specOf(id) {
  if (!GUNS[id]) id = "InkAK";                                 // nothing equipped yet (the sim's first frame)
  if (specCache[id]) return specCache[id];
  const G = GUNS[id] || GUNS.InkAK; let box, L = null;
  if (G.dir && NEW[id]) { box = NEW[id].box.clone(); const a = NEW[id].man.attachments_studs || {}; if (a.SupportGrip) L = [0, a.SupportGrip[1], a.SupportGrip[2]]; }
  else { const g = buildIvory(THREE, id, { ink: "#19d3c5", tank: false, extras: false }); box = g.userData.gun.box.clone(); L = IVORY[id].L ? IVORY[id].L.p.slice() : null; }
  const c = box.getCenter(new THREE.Vector3()), size = box.getSize(new THREE.Vector3());
  const topHandle = !!(L && L[1] > c.y + size.y * 0.2);        // the minigun: carried by a handle above the barrels
  const s = {
    id, G, P: PRESETS[G.preset], box, center: c, size,
    hip: HIP[G.rig].slice(),
    rest: ARM.rest[G.rig],                                                       // LIVE: where the rig holds the arms
    hands: {
      grip: [0, -0.36, 0.14],                                                    // the right hand's block wraps the grip
      support: L ? (topHandle ? [0, box.min.y - 0.22, L[2]] : [0, L[1] - 0.34, L[2]]) : [0, c.y - size.y * 0.5 - 0.2, c.z - size.z * 0.18],   // under the handguard / foregrip (under the barrels of a top-handle gun)
      under: [0, box.min.y + size.y * 0.22 - 0.3, c.z + size.z * 0.08],          // cradling under the receiver
    },
  };
  // the rest points are given for the rig's Grip; this preview's origin sits on the barrel line (0.19-0.29 right of it)
  const side = G.rig === "Pistol" ? 0.19 : 0.24;
  s.restR = [s.rest.R[0] - side, s.rest.R[1], s.rest.R[2]]; s.restL = [s.rest.L[0] - side, s.rest.L[1], s.rest.L[2]];
  specCache[id] = s; return s;
}

export function buildGun(_T, gunId, opts = {}) {
  const G = GUNS[gunId];
  if (G && G.dir && NEW[gunId]) {
    const root = new THREE.Group(); root.name = gunId; const m = NEW[gunId].holder.clone(true); root.add(m);
    const mz = new THREE.Object3D(); mz.name = "muzzle"; const a = NEW[gunId].man.attachments_studs || {}; mz.position.set(0, a.Muzzle ? a.Muzzle[1] : 0.3, a.Muzzle ? a.Muzzle[2] : NEW[gunId].box.min.z); root.add(mz);
    root.userData.gun = { gunId, box: NEW[gunId].box.clone(), setFill() {}, setFlash() {}, setCharge() {}, setPump() {}, setWarhead() {}, setGlow() {} };
    return root;
  }
  // the live Ivory models as they are in the game: no ink window, no muzzle ring (those were another plan's proposal)
  return buildIvory(THREE, IVORY[gunId] ? gunId : "InkAK", { ink: opts.ink, tank: false, extras: false });
}

// both arm looks are built once; the track picks one per frame (inp.arms = "grey" | "glove")
export function buildArms(_T, opts = {}) {
  const root = new THREE.Group(); root.name = "armsBoth";
  const grey = buildArmsOne(THREE, { look: "grey", ink: opts.ink }), glove = buildArmsOne(THREE, { look: "glove", ink: opts.ink });
  root.add(grey); root.add(glove);
  root.userData.update = (arms, s) => {
    const look = (s.inp && s.inp.arms) || "glove";
    grey.visible = look === "grey"; glove.visible = look !== "grey";
    if (!arms) { root.visible = false; return; } root.visible = true;
    for (const set of [grey, glove]) { const A = set.userData.arms; A.place(A.R, arms.R.P, arms.R.dir, arms.R.up); A.place(A.L, arms.L.P, arms.L.dir, arms.L.up); A.L.visible = arms.L.show !== false; }
  };
  return root;
}

// ---------------------------------------------------------------- TODAY's first-person inspect (LIVE InspectMotion.ViewKeys)
// the whole rig (gun + both arms) turns as one rigid piece about the gun's box centre; 3.0 s
const TODAY = { duration: 3.0, keys: [
  [0, [0, 0, 0], 0, 0, 0], [0.40, [-0.72, 0.34, -0.12], 44, 18, -48], [1.38, [-0.76, 0.38, -0.14], 36, 22, -58],
  [1.68, [-1.15, 0.4, -0.16], -44, 24, 48], [2.55, [-1.05, 0.44, -0.18], -50, 28, 56], [2.92, [-0.03, 0.02, -0.01], -1, 1, 3], [3.0, [0, 0, 0], 0, 0, 0]] };
const todayCh = { x: [], y: [], z: [], yaw: [], pitch: [], roll: [] };
for (const k of TODAY.keys) { todayCh.x.push([k[0], k[1][0]]); todayCh.y.push([k[0], k[1][1]]); todayCh.z.push([k[0], k[1][2]]); todayCh.yaw.push([k[0], k[2]]); todayCh.pitch.push([k[0], k[3]]); todayCh.roll.push([k[0], k[4]]); }
function todayTurn(t) { // the Grip-frame offset CFrame.new(Move) * fromOrientation(pitch, yaw, roll)
  const e = new THREE.Euler(mono(todayCh.pitch, t) * D2R, mono(todayCh.yaw, t) * D2R, mono(todayCh.roll, t) * D2R, "YXZ");
  return { move: new THREE.Vector3(mono(todayCh.x, t), mono(todayCh.y, t), mono(todayCh.z, t)), q: new THREE.Quaternion().setFromEuler(e) };
}

// ---------------------------------------------------------------- the inspect state (fixed 1/240 s steps, pure in t)
// rules shown (PLAN section 6): V starts it; V again while it plays restarts it from the pose on screen (0.5 s apart);
// holding V on a side freezes the clock there (a slow sway carries on) up to HOLD_MAX; fire / zoom put the gun back in
// FAST_RETURN (the shot is never delayed); reload, a gun swap, the grenade, ink form and a hit blend out in BLEND_RETURN.
const SPIN_PIVOT = [0, 0.02, -0.2];   // the trigger guard, gun space: the pistol's finger spin turns about it
export const RULES = { RestartSpacing: 0.5, HoldAfter: 0.22, HoldMax: 8, FastReturn: 0.10, BlendReturn: 0.16, Engage: 0.3, FovKick: -4, FovIn: 0.45, FovOut: 0.4 };
function freshVm() { return { active: false, t: 0, style: "new", out: null, vHeld: 0, heldFromStart: false, holdT: 0, holding: false, rate: 1, lastStart: -9, fov01: 0, done: 0, free: [0, 0], cancel: null, cancelT: 9, startCount: 0, glide: null, pin: {} }; }
export function vmReset(s) { s.vm = freshVm(); }
export function vmStep(s, h) {
  const vm = s.vm || (s.vm = freshVm()); const inp = s.inp || {}; const t = s.n * h; const pin = vm.pin;
  const down = !!inp.inspect, pressed = down && !pin.inspect, released = !down && pin.inspect;
  const sp = specOf(s.gun); const P = sp.P; const dur = vm.style === "today" ? TODAY.duration : P.duration;
  // blockers: what refuses a start and what ends a running inspect
  const firing = s.fireT >= 0, blockFast = firing || s.ads, blockBlend = s.reload || s.equipT < 0.3 || s.form !== "kid" || s.slide || !!inp.grenade || !!inp.hurt;
  const start = () => {
    if (vm.active || vm.out) vm.glide = { from: snapshot(s, vm, t), t: 0 };      // a restart glides from the pose on screen
    vm.active = true; vm.t = 0; vm.style = inp.inspectStyle || "new"; vm.out = null; vm.lastStart = t; vm.holdT = 0; vm.holding = false; vm.rate = 1; vm.startCount++; vm.cancel = null;
  };
  const allowed = !blockFast && !blockBlend && t - vm.lastStart >= RULES.RestartSpacing;
  if (pressed) { vm.vHeld = 0; vm.heldFromStart = !vm.active; if (!vm.active && allowed) start(); else if (!vm.active && (blockFast || blockBlend)) vm.refusedAt = t; }
  // a short tap WHILE it plays restarts it (decided on release, so a held V can mean "keep looking" instead)
  if (released && vm.active && !vm.heldFromStart && vm.vHeld < RULES.HoldAfter && allowed) start();
  if (down) vm.vHeld += h;
  if (vm.active) {
    // hold V = the clock eases to a stop (0.15 s) wherever it is; held from the first press it waits for the first side
    const sideReached = vm.style !== "today" && vm.t >= P.beats.LeftSide;
    const wantHold = vm.style !== "today" && down && vm.vHeld > RULES.HoldAfter && (sideReached || !vm.heldFromStart) && vm.holdT < RULES.HoldMax && vm.t < P.beats.Return && inp.hold !== false;
    vm.holding = wantHold; vm.rate += clamp((wantHold ? 0 : 1) - vm.rate, -h / 0.15, h / 0.15);
    if (wantHold) vm.holdT += h;
    vm.t += h * smooth(vm.rate);
    if (inp.free) { vm.free[0] += (inp.free[0] - vm.free[0]) * (1 - Math.exp(-14 * h)); vm.free[1] += (inp.free[1] - vm.free[1]) * (1 - Math.exp(-14 * h)); }
    else { vm.free[0] *= Math.exp(-8 * h); vm.free[1] *= Math.exp(-8 * h); }
    if (blockFast || blockBlend) { vm.out = { from: snapshot(s, vm, t), t: 0, dur: blockFast ? RULES.FastReturn : RULES.BlendReturn }; vm.active = false; vm.cancel = firing ? "Fire" : s.ads ? "Zoom" : s.reload ? "Reload" : inp.hurt ? "Hit" : inp.grenade ? "Grenade" : s.form !== "kid" ? "Ink form" : s.slide ? "Slide" : "Swap"; vm.cancelT = 0; }
    else if (vm.t >= dur) { vm.active = false; vm.done++; }
  }
  if (vm.out) { vm.out.t += h; if (vm.out.t >= vm.out.dur) vm.out = null; }
  if (vm.glide) { vm.glide.t += h; if (vm.glide.t >= 0.28) vm.glide = null; }
  vm.cancelT += h;
  // the camera's small push-in: eases in from the start, out from the Return beat (or at once on a cancel)
  const want = vm.active && (vm.style === "today" ? vm.t < 2.55 : vm.t < P.beats.Return) ? 1 : 0;
  vm.fov01 += clamp(want - vm.fov01, -h / RULES.FovOut, h / RULES.FovIn);
  vm.pin = { inspect: down };
}

// ---------------------------------------------------------------- composing a frame
const _q = new THREE.Quaternion(), _qi = new THREE.Quaternion(), _v = new THREE.Vector3();
// full pose of gun + arms in camera space for the inspect at the vm clock: { C, q, R:{P,dir,up}, L:{...} }
function inspectPose(s, vm) {
  const sp = specOf(s.gun), P = sp.P; const hipC = new THREE.Vector3(sp.hip[0] + sp.center.x, sp.hip[1] + sp.center.y, sp.hip[2] + sp.center.z);
  if (vm.style === "today") {
    // LIVE: Grip frame * (T(move + centre) * R * T(-centre)): rigid, the arms keep their rest spots ON the gun
    const tr = todayTurn(clamp(vm.t, 0, TODAY.duration)); const q = tr.q.clone();
    const C = hipC.clone().add(tr.move);                    // the centre moves by Move, the gun turns about it
    const armAt = (p) => C.clone().add(_v.set(p[0] - sp.center.x, p[1] - sp.center.y, p[2] - sp.center.z).applyQuaternion(q));
    const back = new THREE.Vector3(0, 0, 1).applyQuaternion(q), up = new THREE.Vector3(0, 1, 0).applyQuaternion(q);
    return { C, q, R: { P: armAt(sp.restR), dir: back.clone(), up: up.clone() }, L: { P: armAt(sp.restL), dir: back.clone(), up: up.clone() }, style: "today" };
  }
  const o = sample(P, vm.t, hipC.toArray());
  // while V is held on a side the clock stands still; a slow sway keeps the gun alive (never a dead stop)
  const sway = 1 - smooth(vm.rate); const ht = vm.holdT;
  o.yaw += sway * 3.2 * Math.sin(ht * 1.9) + vm.free[0]; o.tilt += sway * 4.5 * Math.sin(ht * 1.3 + 0.6) + vm.free[1]; o.tip += sway * 1.6 * Math.sin(ht * 1.1 + 1.4);
  // the settle: a 0.03 stud dip and a 1.2 degree nod as the gun lands in the hip hold
  o.pitch += -1.2 * o.settle; const C = V(o.C); C.y -= 0.03 * o.settle;
  // the Shotgun's pump: the left hand racks it once on the right side (0.24 studs back and forward)
  // the hands live in the gun's frame WITHOUT the pistol's finger spin: the gun turns round the trigger guard (SPIN_PIVOT)
  // while the hand stays where it is, and the grip comes back into it at the catch
  const q0 = composeQuat(THREE, o, false), q = composeQuat(THREE, o);
  if (o.spin) { const piv = V(SPIN_PIVOT).sub(sp.center); C.add(piv.clone().applyQuaternion(q0)).sub(piv.applyQuaternion(q)); }
  // engage: the hands move from the rig's rest spots to their inspect spots over the first / last 0.3 s
  const e = smooth(vm.t / RULES.Engage) * smooth((P.duration - vm.t) / RULES.Engage);
  const C0 = V(o.C); C0.y -= 0.03 * o.settle;
  const at = (p) => C0.clone().add(_v.set(p[0] - sp.center.x, p[1] - sp.center.y, p[2] - sp.center.z).applyQuaternion(q0));
  const mix = (a, b, u) => [lerp(a[0], b[0], u), lerp(a[1], b[1], u), lerp(a[2], b[2], u)];
  const gunUp = new THREE.Vector3(0, 1, 0).applyQuaternion(q0), camUp = new THREE.Vector3(0, 1, 0);
  const back = new THREE.Vector3(0, 0, 1).applyQuaternion(q0);
  // right hand: the grip (it slips 0.3 under the grip while the pistol spins above it)
  const sw = o.spin ? Math.sin(Math.PI * clamp(o.spin / 360, 0, 1)) ** 0.5 : 0;
  const RP = at(mix(sp.restR, [sp.hands.grip[0], sp.hands.grip[1] - 0.3 * sw, sp.hands.grip[2] + 0.12 * sw], e));
  const Rdir = back.clone().lerp(V(ARM.shoulderR).sub(RP).normalize(), e).normalize();
  // left hand: its point on the gun (support / under) or free in camera space
  let lp = sp.hands[o.leftAt] || sp.hands.support;
  let pumpZ = 0; if (sp.G.pump && P.id === "Rifle") { const a = P.beats.RightLook - 0.62; const u = clamp((vm.t - a) / 0.5, 0, 1); pumpZ = 0.24 * Math.sin(u * Math.PI) * (u > 0 && u < 1 ? 1 : 0); }
  const onGun = at(mix(sp.restL, [lp[0], lp[1], lp[2] + pumpZ], e));
  const Lw = 1 - (1 - o.L) * e;                                                  // 1 = on the gun
  const LP = onGun.clone().lerp(V(o.Lfree), 1 - smooth(Lw));
  const Ldir = back.clone().lerp(V(ARM.shoulderL).sub(LP).normalize(), e).normalize();
  const upR = camUp.clone().lerp(gunUp, 0.35 * e + (1 - e)).normalize(), upL = camUp.clone().lerp(gunUp, 0.35 * e * Lw + (1 - e)).normalize();
  return { C, q, R: { P: RP, dir: Rdir, up: upR }, L: { P: LP, dir: Ldir, up: upL }, o, e, Lw, pump: pumpZ, style: "new" };
}
function snapshot(s, vm, t) { const p = currentPose(s, vm, t); return { C: p.C.clone(), q: p.q.clone(), R: { P: p.R.P.clone(), dir: p.R.dir.clone(), up: p.R.up.clone() }, L: { P: p.L.P.clone(), dir: p.L.dir.clone(), up: p.L.up.clone() } }; }
function hipPose(s, t) {
  const sp = specOf(s.gun); const inp = s.inp || {};
  // LIVE layers kept small: the template's bob (BobAmount 0.05, zoom cut), an idle breath, the equip raise, a shot kick, a reload dip
  const run = clamp(s.speed / 26.4, 0, 1.1) * (s.grounded ? 1 : 0.3); const ph = s.bobPhase;
  const bx = Math.sin(ph) * 0.05 * run, by = -Math.abs(Math.cos(ph)) * 0.05 * run + 0.012 * Math.sin(t * 1.38);
  const kick = s.lastShotT < 0.3 ? Math.exp(-s.lastShotT * 20) : 0;
  const eq = 1 - smooth(clamp(s.equipT / 0.32, 0, 1));
  const rl = s.reload ? Math.sin(clamp(s.reloadT / (inp.reloadTime || 1.6), 0, 1) * Math.PI) : 0;
  const land = Math.exp(-s.landT * 9) * clamp(s.landSpeed / 60, 0, 1);
  const C = new THREE.Vector3(sp.hip[0] + sp.center.x + bx - s.velLocal[0] * 0.002, sp.hip[1] + sp.center.y + by - eq * 1.1 - rl * 0.22 - land * 0.2, sp.hip[2] + sp.center.z + kick * 0.12);
  const e = new THREE.Euler((kick * 3.2 - eq * 34 - rl * 16 - land * 5) * D2R, (s.yawRate * -0.004) * D2R, (rl * 14 + Math.sin(ph) * 1.2 * run) * D2R, "YXZ");
  const q = new THREE.Quaternion().setFromEuler(e);
  const at = (p) => C.clone().add(_v.set(p[0] - sp.center.x, p[1] - sp.center.y, p[2] - sp.center.z).applyQuaternion(q));
  const back = new THREE.Vector3(0, 0, 1).applyQuaternion(q), up = new THREE.Vector3(0, 1, 0).applyQuaternion(q);
  return { C, q, R: { P: at(sp.restR), dir: back.clone(), up: up.clone() }, L: { P: at(sp.restL), dir: back.clone(), up: up.clone() } };
}
function blendPose(a, b, u) { // a -> b
  const arm = (x, y) => ({ P: x.P.clone().lerp(y.P, u), dir: x.dir.clone().lerp(y.dir, u).normalize(), up: x.up.clone().lerp(y.up, u).normalize() });
  return { C: a.C.clone().lerp(b.C, u), q: a.q.clone().slerp(b.q, u), R: arm(a.R, b.R), L: arm(a.L, b.L) };
}
function currentPose(s, vm, t = s.t) {
  const hip = hipPose(s, t);
  let p = hip;
  if (vm.active) { const ip = inspectPose(s, vm); p = ip; p.info = ip;
    // the hip's own motion (bob, breath) rides along at 40 %
    const base = hipPose({ ...s, speed: 0, lastShotT: 9, equipT: 9, reload: false, landT: 9, velLocal: [0, 0, 0], yawRate: 0, bobPhase: 0 }, t);
    const d = hip.C.clone().sub(base.C).multiplyScalar(0.4); p.C.add(d); p.R.P.add(d); p.L.P.add(d);
    if (vm.glide) p = Object.assign(blendPose(vm.glide.from, p, smooth(vm.glide.t / 0.28)), { info: ip }); }
  else if (vm.out) p = blendPose(vm.out.from, hip, smooth(vm.out.t / vm.out.dur));
  return p;
}

export function gunPose(gunId, s, t) {
  const vm = s.vm || (s.vm = freshVm()); const sp = specOf(gunId);
  const p = currentPose(s, vm, t);
  // gun origin = centre - R * centreLocal
  const pos = p.C.clone().sub(sp.center.clone().applyQuaternion(p.q));
  const e = new THREE.Euler().setFromQuaternion(p.q, "YXZ");
  s.inspectView = p;                                                              // read by the HUD / captions / the third-person body
  return { pos: pos.toArray(), rot: [e.x / D2R, e.y / D2R, e.z / D2R], arms: { R: p.R, L: p.L } };
}

// ---------------------------------------------------------------- third person: what the other players see
// The same clock drives the body: the gun comes up in front of the chest and turns through the same sides on the same
// beats, both hands follow their points (an R6 arm is one piece: it is aimed, like AvatarRig.reachArm does), the head
// tips down to look. Returned in the body's TORSO frame (x right, y up, -z forward, origin at the hips).
const CHEST = new THREE.Vector3(0.12, 1.42, -1.62);       // where the gun's centre is held (torso frame)
export function bodyInspect(s, t) {
  const vm = s.vm; if (!vm || (!vm.active && !vm.out)) return null;
  const sp = specOf(s.gun);
  let w = 1, o = null, e = 1, Lw = 1, q, leftAt = "support";
  if (vm.active && vm.style !== "today") {
    const ip = inspectPose(s, vm); o = ip.o; e = ip.e; Lw = ip.Lw; q = ip.q.clone(); leftAt = o.leftAt;
    w = smooth(vm.t / 0.35) * smooth((sp.P.duration - vm.t) / 0.4);
  } else if (vm.active) { const tr = todayTurn(vm.t); q = tr.q.clone(); w = smooth(vm.t / 0.4) * smooth((3 - vm.t) / 0.4); }
  else { w = 1 - smooth(vm.out.t / vm.out.dur); q = vm.out.from.q.clone(); e = 1; }
  // the first-person centre offset from its first-side spot, scaled down, moves the gun a little in the hands
  const d = o ? new THREE.Vector3(o.C[0] + 0.1, o.C[1] + 0.3, o.C[2] + 2.2).multiplyScalar(0.45) : new THREE.Vector3();
  const C = CHEST.clone().add(d);
  const at = (p) => C.clone().add(new THREE.Vector3(p[0] - sp.center.x, p[1] - sp.center.y, p[2] - sp.center.z).applyQuaternion(q));
  const lp = sp.hands[leftAt] || sp.hands.support;
  return { w, C, q, origin: at([0, 0, 0]), handR: at(sp.hands.grip), handL: at(lp), Lw: Lw, head: -16 * w, yawHead: o ? clamp(o.yaw, -90, 90) * -0.06 * w : 0 };
}

// ---------------------------------------------------------------- facts for the HUD pill, captions and graphs
export function inspectInfo(s) {
  const vm = s.vm || freshVm(); const sp = specOf(s.gun);
  const dur = vm.style === "today" ? TODAY.duration : sp.P.duration;
  return { active: vm.active, t: vm.t, dur, style: vm.style, beat: vm.active && vm.style !== "today" ? beatAt(sp.P, vm.t) : null, holding: vm.holding, holdT: vm.holdT, returning: !!vm.out, cancel: vm.cancel, cancelT: vm.cancelT, fov01: smooth(vm.fov01), preset: sp.P, name: sp.G.name, starts: vm.startCount };
}
export function fovKick(s) { const vm = s.vm; return vm ? RULES.FovKick * smooth(vm.fov01) : 0; }
export function gunSpeed(gunId, t) { const sp = specOf(gunId); const hipC = [sp.hip[0] + sp.center.x, sp.hip[1] + sp.center.y, sp.hip[2] + sp.center.z]; return speedAt(THREE, sp.P, t, hipC); }
export function todaySpeed(t, h = 1 / 240) { const a = todayTurn(Math.max(0, t - h)).q, b = todayTurn(Math.min(3, t + h)).q; return (a.angleTo(b) / D2R) / (2 * h); }
export { PRESETS, specOf, TODAY };

// debugging aid for tools/record3d.mjs eval
if (typeof window !== "undefined") window.__dbg = { NEW: () => Object.fromEntries(Object.entries(NEW).map(([k, v]) => [k, { raw: v.raw, box: [v.box.min.toArray(), v.box.max.toArray()], att: v.man.attachments_studs }])), spec: (id) => { const s = specOf(id); return { center: s.center.toArray(), size: s.size.toArray(), hands: s.hands, restR: s.restR, restL: s.restL, hip: s.hip }; } };
