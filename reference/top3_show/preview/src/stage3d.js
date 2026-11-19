// stage3d.js — the 3-D half of the Top 3 show mock-up: Tidewater (the real map, from the fp_rework preview: blender/export
// → GLB in studs, Roblox axes: +Y up, Alpha base at −Z), the camera rig, the three display puppets and the landing ink.
// Everything is a pure function of the scene clock (set(t)), so a recording is exact frame by frame.
import * as THREE from "three";
import { buildWorld, rng } from "../engine/world.js";
import { buildBody } from "../engine/body.js";
import { buildGun } from "../weapons/guns.js";
import { poseAt } from "./poses.js";

export { THREE };
export const W = 1920, H = 1080;
const D2R = Math.PI / 180;
const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
const lerp = (a, b, u) => a + (b - a) * u;
const outCubic = (u) => 1 - Math.pow(1 - clamp(u, 0, 1), 3);
const inCubic = (u) => Math.pow(clamp(u, 0, 1), 3);
const smooth = (u) => { u = clamp(u, 0, 1); return u * u * (3 - 2 * u); };

export let R, world, cam, scene;
export const fx = new THREE.Group();

export async function init() {
  const canvas = document.getElementById("gl");
  R = new THREE.WebGLRenderer({ canvas, antialias: true, preserveDrawingBuffer: true, powerPreference: "high-performance" });
  R.setPixelRatio(1); R.setSize(W, H, false); R.shadowMap.enabled = true; R.shadowMap.type = THREE.PCFSoftShadowMap;
  R.toneMapping = THREE.ACESFilmicToneMapping; R.toneMappingExposure = 1.05; R.outputColorSpace = THREE.SRGBColorSpace;
  world = await buildWorld(R, { props: true, backdrop: true, base: new URL("../", import.meta.url).href });
  scene = world.scene; scene.add(fx);
  cam = new THREE.PerspectiveCamera(50, W / H, 0.1, 6000); cam.rotation.order = "YXZ";
  world.ink.markStatic();
}

// ------------------------------------------------------------------ the formation (the Figma layout, solved once)
// The camera's end pose sits CAM_H studs up and looks PITCH degrees down; the three stand points are where the rays through
// the plates' anchor points hit the floor, so at 16:9 every plate sits exactly where the Figma frame draws it.
// Anchor = the plate's centre x and 40 px below its top (the feet stand just behind the plate's bar).
export const CAMERA = { fov: 50, h: 7.2, pitch: 9 };
export const ANCHORS = { first: [790 + 183.6, 791 + 40], second: [1277 + 183.6, 669 + 40], third: [303 + 183.6, 669 + 40] };
export const FEET_IN_PLATE = [183.6, 40];
function rayGround(px, py, fov, h, pitch) {
  // camera at (0, h, 0) looking along −Z, pitched down; returns the floor point (x, z) or null
  const f = (H / 2) / Math.tan((fov / 2) * D2R);
  const d = new THREE.Vector3((px - W / 2) / f, -(py - H / 2) / f, -1).normalize();
  d.applyAxisAngle(new THREE.Vector3(1, 0, 0), -pitch * D2R);
  if (d.y >= -1e-6) return null;
  const k = h / -d.y; return [d.x * k, d.z * k];
}
export const FORMATION = (() => {
  const { fov, h, pitch } = CAMERA;
  const p1 = rayGround(...ANCHORS.first, fov, h, pitch), p2 = rayGround(...ANCHORS.second, fov, h, pitch), p3 = rayGround(...ANCHORS.third, fov, h, pitch);
  // spot space: origin = 1st's feet, +Z = toward the camera (the way the players face), +X = screen right (the players' left)
  const rel = (p) => [p[0] - p1[0], p[1] - p1[1]];
  return { first: [0, 0], second: rel(p2), third: rel(p3), camera: [-p1[0], h, -p1[1]], local: (a) => rel(rayGround(a[0], a[1], fov, h, pitch)) };
})();
// stand points for any screen anchors (e.g. the 1- and 2-player layouts) with the same camera
export function standPointsAt(spot, anchors) {
  const F = spotFrame(spot);
  return anchors.map((a) => { const l = FORMATION.local(a); const w = F.toWorld(l[0], 0, l[1]); return [w[0], groundY(w[0], w[2], spot.pos[1]), w[2]]; });
}

// a spot: { pos: [x, y, z] = 1st's feet on the floor, yaw: degrees, the direction the players face (0 = +Z) }
export function spotFrame(spot) {
  const yaw = spot.yaw * D2R, c = Math.cos(yaw), s = Math.sin(yaw);
  // local (x right-of-screen, z toward camera) → world
  const toWorld = (lx, ly, lz) => [spot.pos[0] + lx * c + lz * s, spot.pos[1] + ly, spot.pos[2] - lx * s + lz * c];
  return { toWorld, yaw };
}
export function standPoints(spot) {
  const F = spotFrame(spot);
  const g = (p) => { const w = F.toWorld(p[0], 0, p[1]); const y = groundY(w[0], w[2], spot.pos[1]); return [w[0], y, w[2]]; };
  return { first: g(FORMATION.first), second: g(FORMATION.second), third: g(FORMATION.third) };
}
export function groundY(x, z, near) {
  const y = world.col.groundAt(x, z, near + 3, 6, 6);
  return Number.isFinite(y) ? Math.max(y, 0) : near;
}
// the camera in a spot: k = 0 the end pose; offsets push it back / up / round for the fly-in
export function spotCamera(spot, { back = 0, up = 0, orbit = 0, fov = CAMERA.fov, pitchAdd = 0, side = 0, lookUp = 0 } = {}) {
  const F = spotFrame(spot);
  const [cx, cy, cz] = FORMATION.camera;
  const o = orbit * D2R; const rx = cx * Math.cos(o) + (cz + back) * Math.sin(o) + side, rz = -cx * Math.sin(o) + (cz + back) * Math.cos(o);
  const pos = F.toWorld(rx, cy + up, rz);
  return { pos, yaw: spot.yaw + orbit, pitch: -(CAMERA.pitch + pitchAdd) + lookUp, fov };
}
// an optional sub-viewport [x, y, w, h] (CSS px, top-left origin) to show other screen shapes (phone, tablet) letterboxed
let VP = null;
export function setViewport(vp) { VP = vp; }
export function viewport() { return VP || [0, 0, W, H]; }
export function setCamera(c) {
  const [, , vw, vh] = viewport();
  cam.fov = c.fov; cam.aspect = vw / vh; cam.updateProjectionMatrix();
  cam.position.set(...c.pos); cam.rotation.set(c.pitch * D2R, c.yaw * D2R, (c.roll || 0) * D2R);
  cam.updateMatrixWorld(true);
}
// a camera at pos looking at target
export function lookCam(pos, target, fov = 50, roll = 0) {
  const dx = target[0] - pos[0], dy = target[1] - pos[1], dz = target[2] - pos[2];
  const yaw = Math.atan2(-dx, -dz) / D2R, pitch = Math.atan2(dy, Math.hypot(dx, dz)) / D2R;
  return { pos, yaw, pitch, fov, roll };
}
export function project(p) {
  const [x0, y0, w, h] = viewport();
  const v = new THREE.Vector3(...p).project(cam);
  return [x0 + (v.x * 0.5 + 0.5) * w, y0 + (-v.y * 0.5 + 0.5) * h, v.z];
}

// ------------------------------------------------------------------ puppets
const LOOKS = [
  { suit: 0xeef0f4, dark: 0x2a2d3a, skin: 0xe0ac7e, hair: 0x3a2a22 },
  { suit: 0xf1efe8, dark: 0x3a2f4a, skin: 0x8d5a3b, hair: 0x15121a },
  { suit: 0xeef2f6, dark: 0x25303a, skin: 0xf0c8a0, hair: 0xd8a94a },
  { suit: 0xf0f0f0, dark: 0x30262a, skin: 0xc68a5e, hair: 0x6a3a1e },
  { suit: 0xedf0f5, dark: 0x203040, skin: 0xe8b890, hair: 0xb03a2e },
];
export class Puppet {
  constructor({ ink = "#a2f00c", gun = "InkAK", look = 0 } = {}) {
    this.ink = new THREE.Color(ink);
    this.gunObj = gun ? buildGun(THREE, gun, { ink: this.ink }) : null;
    this.body = buildBody({ ink: this.ink.getHex(), ...LOOKS[look % LOOKS.length], gun: this.gunObj });
    this.body.root.traverse((o) => { if (o.isMesh) { o.castShadow = true; o.receiveShadow = true; } });
    scene.add(this.body.root);
    // the gun hangs from the hand along −Y; turn it so the barrel follows the forearm
    this.trail = new THREE.Mesh(new THREE.CylinderGeometry(0.55, 0.05, 1, 16, 1, true),
      new THREE.MeshBasicMaterial({ color: this.ink, transparent: true, opacity: 0, depthWrite: false }));
    this.trail.renderOrder = 3; fx.add(this.trail);
    this.visible = true;
  }
  // st: { pos, yaw, clip, clipT, drop (0..1 of the fall, 1 = on the ground), hidden }
  set(st) {
    const b = this.body; const root = b.root;
    root.visible = !st.hidden;
    if (st.hidden) { this.trail.material.opacity = 0; return; }
    const P = poseAt(st.clip || "rest", st.clipT || 0, st);
    root.position.set(st.pos[0], st.pos[1] + (P.lift || 0), st.pos[2]);
    root.rotation.set(0, (st.yaw + (P.turn || 0)) * D2R, 0);
    b.hips.position.y = 2.0 + (P.hipsY || 0); b.hips.position.z = P.hipsZ || 0;
    b.torso.rotation.set((P.torso[0]) * D2R, P.torso[1] * D2R, P.torso[2] * D2R);
    b.head.rotation.set(P.head[0] * D2R, P.head[1] * D2R, P.head[2] * D2R);
    b.armR.rotation.set(P.armR[0] * D2R, P.armR[1] * D2R, P.armR[2] * D2R);
    b.armL.rotation.set(P.armL[0] * D2R, P.armL[1] * D2R, P.armL[2] * D2R);
    b.legR.rotation.set(P.legR[0] * D2R, P.legR[1] * D2R, P.legR[2] * D2R);
    b.legL.rotation.set(P.legL[0] * D2R, P.legL[1] * D2R, P.legL[2] * D2R);
    b.kid.scale.set(P.sx || 1, P.sy || 1, P.sx || 1);
    b.gunMount.rotation.set(-Math.PI / 2 + (P.gunX || 0) * D2R, (P.gunSpin || 0) * D2R, (P.gunZ || 0) * D2R);
    b.kid.visible = true; b.blob.visible = false;
    // the fall streak (Super Jump trail) while dropping in
    const fall = st.fall || 0; // 0..1 while in the air
    if (fall > 0 && fall < 1) {
      const len = 10 * (1 - fall) + 2; this.trail.visible = true; this.trail.material.opacity = 0.55 * (1 - fall * 0.6);
      this.trail.scale.set(1, len, 1); this.trail.position.set(st.pos[0], st.pos[1] + (P.lift || 0) + 3 + len / 2, st.pos[2]);
    } else { this.trail.material.opacity = 0; this.trail.visible = false; }
  }
}

// ------------------------------------------------------------------ landing ink (marker, splash, ground splat)
const ringGeo = new THREE.RingGeometry(0.82, 1, 48);
const colGeo = new THREE.CylinderGeometry(1, 1, 1, 32, 1, true);
const dropGeo = new THREE.SphereGeometry(1, 12, 8);
function inkMat(c, op = 1, add = false) {
  return new THREE.MeshBasicMaterial({ color: c, transparent: true, opacity: op, depthWrite: false, side: THREE.DoubleSide, blending: add ? THREE.AdditiveBlending : THREE.NormalBlending });
}
export class LandingFx {
  // at: [x,y,z] floor point; t0: landing time; big: 1st place
  constructor(at, color, t0, { big = false, seed = 1 } = {}) {
    this.at = at; this.t0 = t0; this.big = big; this.c = new THREE.Color(color);
    this.g = new THREE.Group(); fx.add(this.g);
    this.marker = new THREE.Mesh(ringGeo, inkMat(this.c, 0)); this.marker.rotation.x = -Math.PI / 2; this.g.add(this.marker);
    this.markerFill = new THREE.Mesh(new THREE.CircleGeometry(0.82, 40), inkMat(this.c, 0)); this.markerFill.rotation.x = -Math.PI / 2; this.g.add(this.markerFill);
    this.column = new THREE.Mesh(colGeo, inkMat(this.c.clone().lerp(new THREE.Color(1, 1, 1), 0.1), 0, false)); this.g.add(this.column);
    this.wave = new THREE.Mesh(ringGeo, inkMat(this.c, 0)); this.wave.rotation.x = -Math.PI / 2; this.g.add(this.wave);
    const R0 = rng(seed * 13 + 5); const n = big ? 18 : 12;
    this.drops = Array.from({ length: n }, () => {
      const a = R0() * Math.PI * 2, sp = (big ? 17 : 13) * (0.55 + R0() * 0.6), up = (big ? 16 : 12) * (0.6 + R0() * 0.5), s = (big ? 0.2 : 0.16) * (0.6 + R0() * 0.7);
      const m = new THREE.Mesh(dropGeo, new THREE.MeshStandardMaterial({ color: this.c.clone().multiplyScalar(0.8), roughness: 0.12, emissive: this.c, emissiveIntensity: 0.08, transparent: true, opacity: 1 }));
      m.visible = false; this.g.add(m); return { m, a, sp, up, s, d: R0() * 0.05 };
    });
    this.g.position.set(at[0], at[1] + 0.06, at[2]);
    this.splat = null; this.seed = seed;
  }
  set(t) {
    const u = t - this.t0; const big = this.big ? 1.35 : 1;
    // marker: shows 0.55 s before the landing, pulses, then sinks into the splat
    const mIn = clamp((u + 0.55) / 0.15, 0, 1), mOut = clamp((u - 0.05) / 0.25, 0, 1);
    const pulse = 1 + 0.08 * Math.sin((u + 0.55) * 18);
    const r = 3.2 * big * pulse * lerp(1, 0.6, mOut);
    this.marker.scale.set(r, r, r); this.marker.material.opacity = 0.9 * mIn * (1 - mOut);
    this.markerFill.scale.set(r, r, r); this.markerFill.material.opacity = 0.25 * mIn * (1 - mOut);
    const colH = 30; this.column.scale.set(0.7 * big * lerp(1, 0.4, mOut), colH, 0.7 * big * lerp(1, 0.4, mOut)); this.column.position.y = colH / 2;
    this.column.material.opacity = 0.32 * mIn * (1 - mOut);
    // shock ring
    const w = clamp(u / 0.4, 0, 1); const wr = lerp(1.5, 6 * big, outCubic(w));
    this.wave.scale.set(wr, wr, wr); this.wave.material.opacity = u > 0 ? 0.65 * (1 - w) : 0;
    // droplets: ballistic, shrink as they land
    for (const d of this.drops) {
      const tt = u - d.d; if (tt <= 0 || tt > 0.9) { d.m.visible = false; continue; }
      d.m.visible = true; const x = Math.cos(d.a) * d.sp * tt, z = Math.sin(d.a) * d.sp * tt, y = 0.6 + d.up * tt - 0.5 * 52 * tt * tt;
      if (y < 0) { d.m.visible = false; continue; }
      d.m.position.set(x, y, z); const sc = d.s * (tt < 0.05 ? tt / 0.05 : 1) * (1 - Math.max(0, tt - 0.6) / 0.3);
      const vy = d.up - 52 * tt; const st = 1 + clamp(Math.abs(vy) / 20, 0, 0.9);
      d.m.scale.set(sc / Math.sqrt(st), sc * st, sc / Math.sqrt(st));
    }
    // the ground splat (InkLayer grows it in over 0.12 s from its t0)
    if (!this.splat && world) {
      this.splat = world.ink.add([this.at[0], this.at[1], this.at[2]], [0, 1, 0], this.c.getHex(), 7.5 * big, this.seed * 7 + 3, this.t0);
      world.ink.markStatic();
    }
  }
}

export function render() {
  if (!VP) { R.setScissorTest(false); R.setViewport(0, 0, W, H); R.render(scene, cam); return; }
  const [x, y, w, h] = VP;
  R.setScissorTest(false); R.setViewport(0, 0, W, H); R.setClearColor(0x0b0b12, 1); R.clear();
  R.setScissorTest(true); R.setViewport(x, H - y - h, w, h); R.setScissor(x, H - y - h, w, h); R.render(scene, cam); R.setScissorTest(false);
}
// formation gizmos for the "random place" video: a ring + number at each stand point, the camera, sight lines
export class Gizmo {
  constructor() {
    this.g = new THREE.Group(); fx.add(this.g);
    const mk = (c) => { const m = new THREE.Mesh(new THREE.RingGeometry(1.6, 2.0, 40), new THREE.MeshBasicMaterial({ color: c, transparent: true, opacity: 0.95, depthWrite: false, depthTest: false, side: THREE.DoubleSide })); m.rotation.x = -Math.PI / 2; m.renderOrder = 9; this.g.add(m); return m; };
    this.rings = [mk(0xffd23f), mk(0xe6e6f0), mk(0xd8913a)];
    this.camMark = new THREE.Mesh(new THREE.ConeGeometry(1.1, 2.4, 4), new THREE.MeshBasicMaterial({ color: 0x35d6ff, depthTest: false, transparent: true, opacity: 0.95 })); this.camMark.renderOrder = 9; this.g.add(this.camMark);
    this.lines = [0, 1, 2].map(() => { const geo = new THREE.BufferGeometry().setFromPoints([new THREE.Vector3(), new THREE.Vector3()]); const l = new THREE.Line(geo, new THREE.LineBasicMaterial({ color: 0x35d6ff, transparent: true, opacity: 0.9, depthTest: false })); l.renderOrder = 9; this.g.add(l); return l; });
    this.g.visible = false;
  }
  set(spot, on = true, a = 1) {
    this.g.visible = on && a > 0.01; if (!this.g.visible) return;
    const sp = standPoints(spot); const pts = [sp.first, sp.second, sp.third];
    const c = spotCamera(spot);
    pts.forEach((p, i) => { this.rings[i].position.set(p[0], p[1] + 0.08, p[2]); this.rings[i].material.opacity = 0.95 * a; });
    this.camMark.position.set(...c.pos); this.camMark.rotation.set(0, 0, 0); this.camMark.material.opacity = 0.95 * a;
    this.lines.forEach((l, i) => { const p = pts[i]; l.geometry.setFromPoints([new THREE.Vector3(...c.pos), new THREE.Vector3(p[0], p[1] + 4.5, p[2])]); l.material.opacity = 0.9 * a; });
  }
}
export function inkUpdate(t) { world.ink.update(t); const L = world.ink.list; for (const m of L) { const u = Math.min(1, Math.max(0, (t - m.userData.t0) / 0.12)); const k = u <= 0 ? 0.001 : 0.35 + 0.65 * (1 - Math.pow(1 - u, 3)) + 0.08 * Math.sin(Math.min(1, u) * Math.PI); m.scale.setScalar(m.userData.size * k); m.visible = t >= m.userData.t0; } }
export function clearFx() { while (fx.children.length) fx.remove(fx.children[0]); for (const m of world.ink.list) world.ink.root.remove(m); world.ink.list.length = 0; world.ink.static = 0; }
