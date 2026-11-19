// Shared pieces for the redesign previs: panes (one WebGL renderer each), a blocky avatar, the current squid,
// a goo blob, ink splats, deterministic particles and timeline maths. Every scene is a pure function of t.
import * as THREE from "three";

export const LIME = 0xb8fa02;
export const MAGENTA = 0xfa02de;
export const RED = 0xff3b5c;
export const PANE_W = 900;
export const PANE_H = 506;

// ---------- maths ----------
export const clamp = (x, a, b) => Math.min(b, Math.max(a, x));
export const lerp = (a, b, k) => a + (b - a) * k;
export const smooth = (a, b, x) => { const k = clamp((x - a) / (b - a), 0, 1); return k * k * (3 - 2 * k); };
export const easeOut = (k) => 1 - Math.pow(1 - clamp(k, 0, 1), 3);
export function rng(seed) {
  let a = seed >>> 0;
  return () => { a |= 0; a = (a + 0x6d2b79f5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
}
// Piecewise motion: segs = [{t0, t1, v0, v1}] (speed ramps linearly inside a segment; 0 outside). Returns distance.
export function travel(segs, t) {
  let d = 0;
  for (const s of segs) {
    if (t <= s.t0) break;
    const e = Math.min(t, s.t1), dt = e - s.t0, T = s.t1 - s.t0;
    const vE = lerp(s.v0, s.v1, T > 0 ? dt / T : 0);
    d += (s.v0 + vE) * 0.5 * dt;
  }
  return d;
}
export function speedAt(segs, t) {
  for (const s of segs) if (t >= s.t0 && t < s.t1) return lerp(s.v0, s.v1, (t - s.t0) / (s.t1 - s.t0));
  return 0;
}
export function beat(list, t) { // list of [t0, t1, ...] -> index of the active entry (or -1)
  for (let i = 0; i < list.length; i++) if (t >= list[i][0] && t < list[i][1]) return i;
  return t >= list[list.length - 1][1] ? list.length - 1 : -1;
}

// ---------- textures ----------
let gridTex = null;
function groundTexture() {
  if (gridTex) return gridTex;
  const c = document.createElement("canvas"); c.width = c.height = 256;
  const g = c.getContext("2d");
  g.fillStyle = "#e4e9f0"; g.fillRect(0, 0, 256, 256);
  g.strokeStyle = "#d3dae4"; g.lineWidth = 2;
  for (let i = 0; i <= 256; i += 64) { g.beginPath(); g.moveTo(i, 0); g.lineTo(i, 256); g.stroke(); g.beginPath(); g.moveTo(0, i); g.lineTo(256, i); g.stroke(); }
  g.strokeStyle = "#c3ccd8"; g.lineWidth = 4; g.strokeRect(0, 0, 256, 256);
  gridTex = new THREE.CanvasTexture(c);
  gridTex.wrapS = gridTex.wrapT = THREE.RepeatWrapping; gridTex.colorSpace = THREE.SRGBColorSpace; gridTex.anisotropy = 8;
  return gridTex;
}

// ---------- pane ----------
export class Pane {
  constructor(host) {
    this.host = host;
    this.renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
    this.renderer.setPixelRatio(1);
    this.renderer.setSize(PANE_W, PANE_H);
    this.renderer.shadowMap.enabled = true;
    this.renderer.shadowMap.type = THREE.PCFSoftShadowMap;
    this.renderer.toneMapping = THREE.NeutralToneMapping;
    this.renderer.toneMappingExposure = 1.0;
    host.querySelector(".gl").appendChild(this.renderer.domElement);
    this.hud = host.querySelector(".hud");
    this.camera = new THREE.PerspectiveCamera(48, PANE_W / PANE_H, 0.1, 400);
    this.reset();
  }
  reset() {
    this.scene = new THREE.Scene();
    this.scene.background = new THREE.Color(0xa9d6ff);
    this.scene.fog = new THREE.Fog(0xa9d6ff, 45, 120);
    const hemi = new THREE.HemisphereLight(0xffffff, 0x7d8ea6, 1.7);
    this.scene.add(hemi);
    this.sun = new THREE.DirectionalLight(0xffffff, 2.3);
    this.sun.castShadow = true;
    this.sun.shadow.mapSize.set(2048, 2048);
    const sc = this.sun.shadow.camera; sc.left = -18; sc.right = 18; sc.top = 18; sc.bottom = -18; sc.near = 1; sc.far = 80;
    this.sun.shadow.bias = -0.0004;
    this.scene.add(this.sun, this.sun.target);
    this.particles = new Particles(this.scene);
    this.splats = [];
    this.hud.innerHTML = "";
    this.hudEls = {};
  }
  ground(w = 160, d = 60, x = 0, z = 0) {
    const tex = groundTexture().clone(); tex.needsUpdate = true; tex.repeat.set(w / 4, d / 4);
    const m = new THREE.Mesh(new THREE.PlaneGeometry(w, d), new THREE.MeshStandardMaterial({ map: tex, roughness: 0.9 }));
    m.rotation.x = -Math.PI / 2; m.position.set(x, 0, z); m.receiveShadow = true;
    this.scene.add(m);
    return m;
  }
  box(x, y, z, w, h, d, color = 0xeef1f6, opts = {}) { // y = bottom
    const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), new THREE.MeshStandardMaterial({ color, roughness: 0.75, ...opts }));
    m.position.set(x, y + h / 2, z); m.castShadow = true; m.receiveShadow = true;
    this.scene.add(m);
    return m;
  }
  follow(target, offset, look = new THREE.Vector3(0, 1, 0)) {
    this.camera.position.copy(target).add(offset);
    this.camera.lookAt(target.clone().add(look));
    this.sun.position.copy(target).add(new THREE.Vector3(-8, 16, 10));
    this.sun.target.position.copy(target);
  }
  fixed(pos, look, sunAt = look) {
    this.camera.position.copy(pos); this.camera.lookAt(look);
    this.sun.position.copy(sunAt).add(new THREE.Vector3(-8, 16, 10)); this.sun.target.position.copy(sunAt);
  }
  project(v) { // world -> pane pixels
    this.camera.updateMatrixWorld(); const p = v.clone().project(this.camera);
    return { x: (p.x * 0.5 + 0.5) * PANE_W, y: (-p.y * 0.5 + 0.5) * PANE_H, z: p.z };
  }
  el(key, cls, html) { // a persistent HUD element
    let e = this.hudEls[key];
    if (!e) { e = document.createElement("div"); e.className = cls; this.hud.appendChild(e); this.hudEls[key] = e; }
    if (html !== undefined && e._html !== html) { e.innerHTML = html; e._html = html; }
    return e;
  }
  render(t) { this.particles.flush(); this.renderer.render(this.scene, this.camera); }
}

// ---------- particles (rebuilt every frame from events: deterministic) ----------
class Particles {
  constructor(scene) {
    this.max = 900;
    this.mesh = new THREE.InstancedMesh(new THREE.SphereGeometry(1, 10, 8), new THREE.MeshStandardMaterial({ roughness: 0.25 }), this.max);
    this.mesh.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.mesh.setColorAt(0, new THREE.Color());
    this.mesh.castShadow = false; this.mesh.frustumCulled = false;
    scene.add(this.mesh);
    this.n = 0; this.m = new THREE.Matrix4(); this.c = new THREE.Color(); this.q = new THREE.Quaternion(); this.s = new THREE.Vector3(); this.p = new THREE.Vector3();
  }
  begin() { this.n = 0; }
  add(x, y, z, size, color, stretch = 1, dir = null) {
    if (this.n >= this.max || size <= 0.001) return;
    this.p.set(x, y, z); this.s.set(size, size, size * stretch);
    if (dir && stretch !== 1) this.q.setFromUnitVectors(new THREE.Vector3(0, 0, 1), dir.clone().normalize()); else this.q.identity();
    this.m.compose(this.p, this.q, this.s);
    this.mesh.setMatrixAt(this.n, this.m); this.mesh.setColorAt(this.n, this.c.set(color)); this.n++;
  }
  flush() { this.mesh.count = this.n; this.mesh.instanceMatrix.needsUpdate = true; if (this.mesh.instanceColor) this.mesh.instanceColor.needsUpdate = true; }
}
// A burst of ink droplets born at te. Velocities are seeded; gravity pulls them down; they die on the floor or at life.
export function burst(pane, t, te, origin, { n = 24, seed = 1, speed = 5, up = 4, color = LIME, size = 0.12, life = 0.9, spread = 1, dir = null, floor = 0 } = {}) {
  const age = t - te; if (age < 0 || age > life) return;
  const r = rng(seed);
  for (let i = 0; i < n; i++) {
    const a = r() * Math.PI * 2, s = speed * (0.4 + r() * 0.8);
    let vx = Math.cos(a) * s * spread, vz = Math.sin(a) * s * spread, vy = up * (0.5 + r());
    if (dir) { vx += dir.x * speed; vz += dir.z * speed; vy += dir.y * speed; }
    const y = origin.y + vy * age - 4.9 * 1.8 * age * age;
    if (y < floor) continue;
    const k = 1 - age / life;
    pane.particles.add(origin.x + vx * age, y, origin.z + vz * age, size * (0.6 + r() * 0.8) * (0.4 + 0.6 * k), color);
  }
}
// A continuous spray: emission every `every` seconds between t0 and t1 at pos(te); each emission is a tiny burst.
export function spray(pane, t, t0, t1, posAt, opts = {}) {
  const life = opts.life ?? 0.55, every = opts.every ?? 0.035;
  const first = Math.max(t0, Math.ceil((t - life - t0) / every) * every + t0);
  for (let te = first; te <= Math.min(t, t1); te += every) {
    const k = Math.round((te - t0) / every);
    burst(pane, t, te, posAt(te), { n: opts.n ?? 3, seed: (opts.seed ?? 7) * 1000 + k, speed: opts.speed ?? 2.2, up: opts.up ?? 2.4, color: opts.color ?? LIME, size: opts.size ?? 0.09, life, dir: opts.dir ? opts.dir(te) : null, spread: opts.spread ?? 0.6 });
  }
}

// ---------- ink splats ----------
const splatCache = new Map();
function splatShape(seed, kind) {
  const key = kind + ":" + seed;
  if (splatCache.has(key)) return splatCache.get(key);
  const r = rng(seed * 7919 + kind.length);
  const geos = [];
  const blob = (cx, cy, R, lobes, rough) => {
    const sh = new THREE.Shape(); const N = 48; const ph = r() * 6.28, ph2 = r() * 6.28;
    for (let i = 0; i <= N; i++) {
      const a = (i / N) * Math.PI * 2;
      const rr = R * (1 + rough * Math.sin(lobes * a + ph) * 0.5 + rough * 0.35 * Math.sin((lobes + 3) * a + ph2));
      const x = cx + Math.cos(a) * rr, y = cy + Math.sin(a) * rr;
      i === 0 ? sh.moveTo(x, y) : sh.lineTo(x, y);
    }
    geos.push(new THREE.ShapeGeometry(sh));
  };
  if (kind === "streak") { // long thin line (sniper)
    for (let i = 0; i < 9; i++) blob(-1.6 + i * 0.4, (r() - 0.5) * 0.06, 0.22 + r() * 0.06, 5, 0.25);
  } else if (kind === "cluster") { // pellet cluster (shotgun)
    for (let i = 0; i < 7; i++) blob((r() - 0.5) * 1.6, (r() - 0.5) * 1.2, 0.2 + r() * 0.1, 5, 0.3);
  } else { // round splat + droplets
    blob(0, 0, 1, 7, kind === "burst" ? 0.55 : 0.35);
    const drops = kind === "burst" ? 9 : 5;
    for (let i = 0; i < drops; i++) { const a = r() * 6.28, d = 1.25 + r() * 0.6; blob(Math.cos(a) * d, Math.sin(a) * d, 0.08 + r() * 0.12, 4, 0.2); }
  }
  const merged = mergeShapes(geos);
  splatCache.set(key, merged);
  return merged;
}
function mergeShapes(geos) {
  const pos = [], idx = []; let off = 0;
  for (const g of geos) {
    const p = g.attributes.position.array; for (let i = 0; i < p.length; i++) pos.push(p[i]);
    const ix = g.index.array; for (let i = 0; i < ix.length; i++) idx.push(ix[i] + off);
    off += p.length / 3;
  }
  const out = new THREE.BufferGeometry();
  out.setAttribute("position", new THREE.Float32BufferAttribute(pos, 3));
  out.setIndex(idx); out.computeVertexNormals();
  return out;
}
let splatOrder = 0;
// A splat on the floor (normal = up) or a wall (pass `normal`). Returns the mesh; set .material.opacity to fade.
export function splat(pane, x, y, z, size, color, { seed = 1, kind = "round", normal = null, rot = 0 } = {}) {
  const mat = new THREE.MeshStandardMaterial({ color, roughness: 0.22, metalness: 0, transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2 });
  const m = new THREE.Mesh(splatShape(seed, kind), mat);
  m.scale.setScalar(size);
  if (normal) { m.position.set(x, y, z); m.lookAt(x + normal.x, y + normal.y, z + normal.z); m.rotateZ(rot); }
  else { m.rotation.x = -Math.PI / 2; m.rotation.z = rot; m.position.set(x, 0.012 + (splatOrder++ % 50) * 0.0004, z); }
  m.receiveShadow = true; m.renderOrder = 1 + (splatOrder % 50);
  pane.scene.add(m); pane.splats.push(m);
  return m;
}
// A field of overlapping splats covering a rectangle (paint area).
export function paintArea(pane, x0, x1, z0, z1, color, seed = 3, density = 1) {
  const r = rng(seed); const out = [];
  const n = Math.round(((x1 - x0) * (z1 - z0)) / 2.2 * density);
  for (let i = 0; i < n; i++) out.push(splat(pane, lerp(x0, x1, r()), 0, lerp(z0, z1, r()), 0.9 + r() * 0.7, color, { seed: seed * 100 + i, rot: r() * 6.28 }));
  return out;
}

// ---------- avatar ----------
function part(geo, mat, x, y, z, parent) { const m = new THREE.Mesh(geo, mat); m.position.set(x, y, z); m.castShadow = true; parent.add(m); return m; }
export function makeAvatar(pane, { shirt = 0x3b82f6, pants = 0x2a2f3d, skin = 0xffcf3f, accent = LIME, gun = true } = {}) {
  const root = new THREE.Group(); pane.scene.add(root);
  const body = new THREE.Group(); root.add(body); // yaw lives on root, lean/roll on body
  const mats = {
    shirt: new THREE.MeshStandardMaterial({ color: shirt, roughness: 0.6 }),
    pants: new THREE.MeshStandardMaterial({ color: pants, roughness: 0.7 }),
    skin: new THREE.MeshStandardMaterial({ color: skin, roughness: 0.5 }),
    accent: new THREE.MeshStandardMaterial({ color: accent, roughness: 0.35, emissive: accent, emissiveIntensity: 0.15 }),
    dark: new THREE.MeshStandardMaterial({ color: 0x1d2230, roughness: 0.4 }),
    eye: new THREE.MeshBasicMaterial({ color: 0x1b1b22 }),
  };
  const all = Object.values(mats);
  const hips = new THREE.Group(); hips.position.y = 0.95; body.add(hips);
  const upper = new THREE.Group(); hips.add(upper);
  const torso = part(new THREE.BoxGeometry(0.82, 0.8, 0.42), mats.shirt, 0, 0.42, 0, upper);
  part(new THREE.BoxGeometry(0.84, 0.14, 0.44), mats.accent, 0, 0.12, 0, upper); // ink belt
  const head = part(new THREE.CapsuleGeometry(0.25, 0.1, 6, 16), mats.skin, 0, 1.12, 0, upper);
  part(new THREE.BoxGeometry(0.07, 0.11, 0.02), mats.eye, -0.09, 1.16, 0.245, upper);
  part(new THREE.BoxGeometry(0.07, 0.11, 0.02), mats.eye, 0.09, 1.16, 0.245, upper);
  const mkArm = (s) => { const g = new THREE.Group(); g.position.set(0.56 * s, 0.75, 0); upper.add(g); part(new THREE.BoxGeometry(0.3, 0.78, 0.3), mats.skin, 0, -0.36, 0, g); part(new THREE.BoxGeometry(0.31, 0.3, 0.31), mats.shirt, 0, -0.08, 0, g); return g; };
  const armL = mkArm(-1), armR = mkArm(1);
  const mkLeg = (s) => { const g = new THREE.Group(); g.position.set(0.21 * s, 0, 0); hips.add(g); part(new THREE.BoxGeometry(0.38, 0.92, 0.38), mats.pants, 0, -0.46, 0, g); return g; };
  const legL = mkLeg(-1), legR = mkLeg(1);
  let gunG = null;
  if (gun) {
    gunG = new THREE.Group(); gunG.position.set(0, -0.68, 0.18); armR.add(gunG);
    part(new THREE.BoxGeometry(0.16, 0.2, 0.78), mats.dark, 0, 0, 0.18, gunG);
    part(new THREE.BoxGeometry(0.17, 0.08, 0.5), mats.accent, 0, 0.12, 0.12, gunG);
  }
  // outline shell for camo shimmer
  const outlineMat = new THREE.MeshBasicMaterial({ color: 0xbff3ff, side: THREE.BackSide, transparent: true, opacity: 0, depthWrite: false });
  const meshes = []; root.traverse((o) => { if (o.isMesh) meshes.push(o); });
  for (const m of meshes) { const o = new THREE.Mesh(m.geometry, outlineMat); o.scale.setScalar(1.12); m.add(o); }
  const av = {
    root, body, hips, upper, head, armL, armR, legL, legR, gun: gunG, mats, all, outlineMat,
    pos: (x, y, z) => root.position.set(x, y, z),
    face(dx, dz) { root.rotation.y = Math.atan2(dx, dz); },
    visible(v) { root.visible = v; },
    pose(p = {}) { // p: run (0..1), phase, slide (0..1), air (0..1), aim (0..1), roll, lean, mantle (0..1)
      const run = p.run ?? 0, ph = p.phase ?? 0, slide = p.slide ?? 0, air = p.air ?? 0, aim = p.aim ?? 0;
      const sw = Math.sin(ph) * 0.95 * run * (1 - slide) * (1 - air * 0.6);
      legL.rotation.x = lerp(sw, -1.45, slide) + air * -0.5; legR.rotation.x = lerp(-sw, -1.25, slide) + air * 0.35;
      armL.rotation.x = lerp(-sw * 0.8, 0.6, slide) - (p.mantle ?? 0) * 2.6; armL.rotation.z = lerp(0, -0.5, slide);
      const aimX = -1.45 * aim;
      armR.rotation.x = lerp(lerp(sw * 0.8, aimX, aim), -1.2, slide) - (p.mantle ?? 0) * 2.6 * (1 - aim);
      upper.rotation.x = lerp(0.12 * run, -0.75, slide) + (p.lean ?? 0) + (p.mantle ?? 0) * 0.5;
      hips.position.y = lerp(0.95, 0.42, slide) - (p.crouch ?? 0) * 0.3;
      body.rotation.z = p.roll ?? 0;
      body.position.y = Math.abs(Math.cos(ph)) * 0.06 * run * (1 - slide) * (1 - air);
    },
    opacity(a) { for (const m of all) { m.transparent = a < 1; m.opacity = a; m.depthWrite = a >= 1; } },
    outline(a) { outlineMat.opacity = a; },
    flash(k, color = 0xff2040) { for (const m of [mats.shirt, mats.pants, mats.skin]) { m.emissive = m.emissive || new THREE.Color(); m.emissive.set(color); m.emissiveIntensity = k * 0.9; } },
  };
  av.pose({});
  return av;
}

// ---------- the current squid (today) ----------
export function makeSquid(pane, color = LIME) {
  const g = new THREE.Group(); pane.scene.add(g);
  const mat = new THREE.MeshStandardMaterial({ color, roughness: 0.3, emissive: color, emissiveIntensity: 0.12 });
  const body = new THREE.Group(); g.add(body);
  const mantle = part(new THREE.ConeGeometry(0.36, 1.0, 20), mat, 0, 0.32, 0.1, body); mantle.rotation.x = Math.PI / 2;
  const fin = part(new THREE.ConeGeometry(0.62, 0.5, 4), mat, 0, 0.32, 0.55, body); fin.rotation.x = Math.PI / 2; fin.scale.set(1, 1, 0.22); fin.rotation.z = Math.PI / 4;
  const white = new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: 0.3 }), black = new THREE.MeshBasicMaterial({ color: 0x15151b });
  for (const s of [-1, 1]) { part(new THREE.SphereGeometry(0.12, 12, 10), white, 0.24 * s, 0.4, -0.22, body); part(new THREE.SphereGeometry(0.06, 10, 8), black, 0.3 * s, 0.42, -0.25, body); }
  const tents = [];
  for (let i = 0; i < 4; i++) { const tg = new THREE.Group(); tg.position.set((i - 1.5) * 0.13, 0.25, -0.38); body.add(tg); const m = part(new THREE.CylinderGeometry(0.06, 0.03, 0.55, 8), mat, 0, 0, -0.27, tg); m.rotation.x = Math.PI / 2; tents.push(tg); }
  return {
    root: g, body, mat,
    pos: (x, y, z) => g.position.set(x, y, z),
    face(dx, dz) { g.rotation.y = Math.atan2(dx, dz); },
    wiggle(t, k = 1) { tents.forEach((tg, i) => { tg.rotation.y = Math.sin(t * 14 + i) * 0.35 * k; tg.rotation.x = Math.cos(t * 11 + i) * 0.2 * k; }); },
    visible(v) { g.visible = v; },
  };
}
// The swim mound: what you see of a submerged squid.
export function makeMound(pane, color = LIME) {
  const m = new THREE.Mesh(new THREE.SphereGeometry(0.42, 18, 10, 0, Math.PI * 2, 0, Math.PI / 2), new THREE.MeshStandardMaterial({ color, roughness: 0.15, transparent: true, opacity: 0.9 }));
  m.scale.set(1, 0.32, 1.4); pane.scene.add(m);
  return m;
}
// ---------- goo blob (Option B) ----------
export function makeBlob(pane, color = LIME) {
  const g = new THREE.Group(); pane.scene.add(g);
  const mat = new THREE.MeshPhysicalMaterial({ color, roughness: 0.12, clearcoat: 1, clearcoatRoughness: 0.08, emissive: color, emissiveIntensity: 0.12 });
  const b = part(new THREE.SphereGeometry(0.55, 32, 22), mat, 0, 0.5, 0, g);
  const hl = part(new THREE.SphereGeometry(0.12, 12, 10), new THREE.MeshBasicMaterial({ color: 0xffffff, transparent: true, opacity: 0.85 }), -0.18, 0.86, 0.22, g); hl.scale.set(1.4, 0.7, 1);
  return {
    root: g, blob: b,
    pos: (x, y, z) => g.position.set(x, y, z),
    squish(t, moving = 1, climb = 0) { const w = Math.sin(t * 13) * 0.08 * moving; b.scale.set(1.05 + w, 0.78 - w, 1.25 + w * 0.5); g.rotation.z = climb ? -Math.PI / 2 : 0; },
    face(dx, dz) { g.rotation.y = Math.atan2(dx, dz); },
    visible(v) { g.visible = v; },
  };
}
export function ring(pane, radius, color, thickness = 0.12, opacity = 0.9) {
  const m = new THREE.Mesh(new THREE.RingGeometry(radius - thickness, radius, 64), new THREE.MeshBasicMaterial({ color, transparent: true, opacity, side: THREE.DoubleSide, depthWrite: false }));
  m.rotation.x = -Math.PI / 2; m.renderOrder = 60; pane.scene.add(m);
  return m;
}
export function disc(pane, radius, color, opacity = 0.35) {
  const m = new THREE.Mesh(new THREE.CircleGeometry(radius, 64), new THREE.MeshBasicMaterial({ color, transparent: true, opacity, depthWrite: false }));
  m.rotation.x = -Math.PI / 2; m.renderOrder = 59; pane.scene.add(m);
  return m;
}
// ---------- HUD helpers (HTML inside a pane) ----------
export function hudBar(pane, key, x, y, label, value, max, color, text) {
  const pct = clamp(value / max, 0, 1) * 100;
  pane.el(key, "hbar", `<div class="hl">${label}</div><div class="ht"><div class="hf"></div></div><div class="hv"></div>`);
  const e = pane.hudEls[key]; e.style.left = x + "px"; e.style.top = y + "px";
  const f = e.querySelector(".hf"); f.style.width = pct.toFixed(1) + "%"; f.style.background = color;
  const v = e.querySelector(".hv"); if (v._t !== text) { v.textContent = text; v._t = text; }
  return e;
}
export function hudTag(pane, key, x, y, text, bg, fg = "#141218") {
  const e = pane.el(key, "htag"); e.style.left = x + "px"; e.style.top = y + "px"; e.style.background = bg; e.style.color = fg;
  if (e._t !== text) { e.textContent = text; e._t = text; }
  e.style.opacity = text ? 1 : 0;
  return e;
}
export function hudAt(pane, key, world, html, cls = "hpin", dy = 0) {
  const p = pane.project(world); const e = pane.el(key, cls, html);
  e.style.left = p.x + "px"; e.style.top = p.y + dy + "px"; e.style.display = p.z < 1 ? "" : "none";
  return e;
}
export function hudArc(pane, key, x, y, value, label, color) { // stamina arc
  const R = 30, C = 2 * Math.PI * R, v = clamp(value, 0, 1);
  pane.el(key, "harc", `<svg width="84" height="84" viewBox="0 0 84 84"><circle cx="42" cy="42" r="${R}" fill="rgba(10,10,20,.45)" stroke="rgba(255,255,255,.18)" stroke-width="8"/><circle class="fg" cx="42" cy="42" r="${R}" fill="none" stroke-width="8" stroke-linecap="round" transform="rotate(-90 42 42)"/></svg><div class="al">${label}</div>`);
  const e = pane.hudEls[key]; e.style.left = x + "px"; e.style.top = y + "px";
  const fg = e.querySelector(".fg"); fg.setAttribute("stroke", color); fg.setAttribute("stroke-dasharray", `${(C * v).toFixed(1)} ${C.toFixed(1)}`);
  return e;
}
