// The weapon stage: the real WeaponModels meshes (exported from Studio) on an ink-puddle pedestal.
// Turntable like LobbyController.WeaponPreview + SpinMath (heading -28°, drag 0.011 rad/px, inertia 2.6/s,
// idle spin 0.55 rad/s after 2 s, ramped over 1.4 s), skins drawn like Shared.Weapons.SkinLook (the Ivory / Dark
// halves recoloured + material, optional Decor parts), the locked silhouette and the swap / unlock motion.
import * as THREE from "three";
import { RoomEnvironment } from "three/addons/environments/RoomEnvironment.js";
import { MESHES } from "../assets/meshes.js";
import { SKINS } from "./gamedata.js";

const INK = new THREE.Color().setRGB(178 / 255, 240 / 255, 44 / 255, THREE.SRGBColorSpace);
const SIL = new THREE.Color().setRGB(0.13, 0.11, 0.24, THREE.SRGBColorSpace);
const FIT = { InkPistol: 2.75, InkGrenade: 2.0 }; // bounding radius each model is scaled to (others 3.2)
const REST = -0.49; // the resting heading (WeaponPreview starts at -28 degrees)

const geoCache = {};
function geometry(gun, part) {
  const key = gun + "/" + part;
  if (geoCache[key]) return geoCache[key];
  const p = MESHES[gun][part];
  const bin = Uint8Array.from(atob(p.b), (c) => c.charCodeAt(0)).buffer;
  const v = p.v, n = p.i;
  const pos = new Float32Array(bin.slice(0, v * 12));
  const nrm = Float32Array.from(new Int8Array(bin, v * 12, v * 3), (x) => x / 127);
  const col8 = new Uint8Array(bin, v * 15, v * 3);
  const col = new Float32Array(v * 3);
  const c = new THREE.Color();
  for (let i = 0; i < v; i++) {
    c.setRGB(col8[i * 3] / 255, col8[i * 3 + 1] / 255, col8[i * 3 + 2] / 255, THREE.SRGBColorSpace);
    col[i * 3] = c.r; col[i * 3 + 1] = c.g; col[i * 3 + 2] = c.b;
  }
  const idx = new Uint16Array(bin.slice(v * 18, v * 18 + n * 2));
  const g = new THREE.BufferGeometry();
  g.setAttribute("position", new THREE.BufferAttribute(pos, 3));
  g.setAttribute("normal", new THREE.BufferAttribute(nrm, 3));
  g.setAttribute("color", new THREE.BufferAttribute(col, 3));
  g.setIndex(new THREE.BufferAttribute(idx, 1));
  g.computeBoundingBox();
  return (geoCache[key] = g);
}

// Roblox material -> PBR-ish look (approximation for the preview).
const MAT = {
  SmoothPlastic: { roughness: 0.4, metalness: 0 }, Plastic: { roughness: 0.62, metalness: 0 },
  Metal: { roughness: 0.3, metalness: 0.85 }, Foil: { roughness: 0.18, metalness: 0.95 },
  DiamondPlate: { roughness: 0.35, metalness: 0.75 }, Slate: { roughness: 0.92, metalness: 0 },
  Fabric: { roughness: 1, metalness: 0 }, Wood: { roughness: 0.82, metalness: 0 },
  Glass: { roughness: 0.04, metalness: 0.15, transparent: true, opacity: 0.72 },
  Neon: { roughness: 0.5, metalness: 0, neon: true },
};
const srgb = (rgb) => new THREE.Color().setRGB(rgb[0] / 255, rgb[1] / 255, rgb[2] / 255, THREE.SRGBColorSpace);
function lookMaterial(look) {
  const m = MAT[look.material] || MAT.SmoothPlastic;
  const color = srgb(look.color);
  const mat = new THREE.MeshStandardMaterial({
    color, roughness: m.roughness, metalness: Math.min(1, m.metalness + (look.reflectance || 0) * 1.5),
    transparent: !!m.transparent, opacity: m.opacity ?? 1,
  });
  if (m.neon) { mat.emissive = color.clone(); mat.emissiveIntensity = 1.25; }
  mat.userData.base = color.clone();
  return mat;
}
function defaultMaterial() {
  const mat = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.6, metalness: 0 });
  mat.userData.base = new THREE.Color(1, 1, 1);
  return mat;
}

// Builds a centred gun group (barrel to +X, up +Y) with its skin, scaled to its FIT radius.
export function buildGun(gunId, skinId) {
  const skin = skinId ? SKINS.find((s) => s.id === skinId) : null;
  const inner = new THREE.Group();
  const parts = MESHES[gunId];
  const box = new THREE.Box3();
  for (const part of Object.keys(parts)) {
    const g = geometry(gunId, part);
    const look = skin && skin.look[part];
    const mesh = new THREE.Mesh(g, look ? lookMaterial(look) : defaultMaterial());
    mesh.userData.part = part;
    inner.add(mesh);
    box.union(g.boundingBox);
  }
  if (skin && skin.decor) {
    for (const d of skin.decor) {
      const geo = d.shape === "Cylinder"
        ? new THREE.CylinderGeometry(d.size[1] / 2, d.size[1] / 2, d.size[0], 20).rotateZ(Math.PI / 2)
        : new THREE.BoxGeometry(...d.size);
      const mesh = new THREE.Mesh(geo, lookMaterial({ color: d.color, material: d.material }));
      const [x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22] = d.cf;
      mesh.matrixAutoUpdate = false;
      mesh.matrix.set(r00, r01, r02, x, r10, r11, r12, y, r20, r21, r22, z, 0, 0, 0, 1);
      inner.add(mesh);
    }
  }
  const centre = box.getCenter(new THREE.Vector3());
  const radius = box.getBoundingSphere(new THREE.Sphere()).radius;
  inner.position.copy(centre).multiplyScalar(-1);
  const holder = new THREE.Group();
  holder.add(inner);
  holder.rotation.y = -Math.PI / 2; // the model's -Z barrel to screen right
  const fit = new THREE.Group();
  fit.add(holder);
  fit.scale.setScalar((FIT[gunId] || 3.2) / radius);
  fit.userData = { gunId, skinId: skinId || "Default", meshes: inner.children };
  return fit;
}

function puddleTexture(color) {
  const cv = document.createElement("canvas"); cv.width = cv.height = 512;
  const g = cv.getContext("2d");
  const c = "#" + color.getHexString(THREE.SRGBColorSpace);
  const blob = (cx, cy, r, wob, seed, fill) => {
    g.beginPath();
    for (let i = 0; i <= 64; i++) {
      const a = (i / 64) * Math.PI * 2;
      const rr = r * (1 + wob * (Math.sin(a * 3 + seed) * 0.5 + Math.sin(a * 7 + seed * 2) * 0.3 + Math.sin(a * 11 + seed * 3) * 0.2));
      const x = cx + Math.cos(a) * rr, y = cy + Math.sin(a) * rr;
      i ? g.lineTo(x, y) : g.moveTo(x, y);
    }
    g.closePath(); g.fillStyle = fill; g.fill();
  };
  blob(256, 256, 214, 0.09, 1.3, "rgba(10,7,18,0.9)");
  blob(256, 256, 204, 0.09, 1.3, c);
  const grad = g.createRadialGradient(256, 236, 20, 256, 256, 210);
  grad.addColorStop(0, "rgba(255,255,255,0.28)"); grad.addColorStop(0.55, "rgba(255,255,255,0.05)"); grad.addColorStop(1, "rgba(0,0,0,0.28)");
  blob(256, 256, 204, 0.09, 1.3, grad);
  for (const [x, y, r] of [[470, 300, 16], [60, 210, 12], [420, 90, 10], [120, 430, 14], [490, 200, 8]]) { blob(x, y, r + 3, 0.15, x, "rgba(10,7,18,0.9)"); blob(x, y, r, 0.15, x, c); }
  g.fillStyle = "rgba(255,255,255,0.55)";
  g.beginPath(); g.ellipse(190, 150, 46, 13, -0.35, 0, Math.PI * 2); g.fill();
  g.beginPath(); g.ellipse(250, 136, 8, 6, 0, 0, Math.PI * 2); g.fill();
  const tex = new THREE.CanvasTexture(cv); tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}
function shadowTexture() {
  const cv = document.createElement("canvas"); cv.width = cv.height = 128;
  const g = cv.getContext("2d");
  const grad = g.createRadialGradient(64, 64, 2, 64, 64, 62);
  grad.addColorStop(0, "rgba(8,6,20,0.75)"); grad.addColorStop(1, "rgba(8,6,20,0)");
  g.fillStyle = grad; g.fillRect(0, 0, 128, 128);
  const t = new THREE.CanvasTexture(cv); t.colorSpace = THREE.SRGBColorSpace; return t;
}

export class Stage {
  constructor(canvas) {
    this.canvas = canvas;
    const r = (this.renderer = new THREE.WebGLRenderer({ canvas, antialias: true, alpha: true, preserveDrawingBuffer: true }));
    r.setPixelRatio(Math.min(2, window.devicePixelRatio || 1));
    r.setSize(canvas.clientWidth || canvas.width, canvas.clientHeight || canvas.height, false);
    r.toneMapping = THREE.ACESFilmicToneMapping; r.toneMappingExposure = 1.05;
    const scene = (this.scene = new THREE.Scene());
    const pm = new THREE.PMREMGenerator(r);
    scene.environment = pm.fromScene(new RoomEnvironment(), 0.04).texture;
    scene.environmentIntensity = 0.55;
    this.camera = new THREE.PerspectiveCamera(34, canvas.width / canvas.height, 0.1, 100);
    this.camera.position.set(0, 2.9, 15.5); this.camera.lookAt(0, 0.35, 0);
    scene.add(new THREE.HemisphereLight(0xdcecff, 0x3b2f6e, 1.2));
    const key = new THREE.DirectionalLight(0xffffff, 2.2); key.position.set(-4, 7, 8); scene.add(key);
    const rim = (this.rim = new THREE.DirectionalLight(INK, 2.2)); rim.position.set(5, 3, -6); scene.add(rim);
    const rim2 = new THREE.DirectionalLight(0x7fd3ff, 1.2); rim2.position.set(-6, 2, -5); scene.add(rim2);

    // pedestal: the ink puddle, its contact shadow and ripples
    this.puddle = new THREE.Mesh(new THREE.PlaneGeometry(7.4, 7.4), new THREE.MeshBasicMaterial({ map: puddleTexture(INK), transparent: true, depthWrite: false }));
    this.puddle.rotation.x = -Math.PI / 2; this.puddle.position.y = -2.15; scene.add(this.puddle);
    this.shadow = new THREE.Mesh(new THREE.PlaneGeometry(5, 2.2), new THREE.MeshBasicMaterial({ map: shadowTexture(), transparent: true, depthWrite: false }));
    this.shadow.rotation.x = -Math.PI / 2; this.shadow.position.y = -2.12; scene.add(this.shadow);
    this.ripples = [];
    this.drops = [];
    this.dropGeo = new THREE.SphereGeometry(0.11, 12, 10);
    this.dropMat = new THREE.MeshStandardMaterial({ color: INK, roughness: 0.25, emissive: INK, emissiveIntensity: 0.25 });

    // spin rig: pivot (heading, hop, squash) -> tilt -> gun
    this.pivot = new THREE.Group(); scene.add(this.pivot);
    this.tilt = new THREE.Group(); this.tilt.rotation.set(0.12, 0, 0.05); this.pivot.add(this.tilt);
    this.heading = REST; this.vel = 0; this.idle = 0; this.spin = 0; this.dragging = false;
    this.anim = null; this.silhouette = 0; this.silTarget = 0; this.gun = null;
    this.y = 0; this.sx = 1; this.sy = 1;
    this.rippleTimer = 0;
    this._bindInput();
    this._last = performance.now();
    const loop = (now) => { const dt = Math.min(0.05, (now - this._last) / 1000); this._last = now; this.step(dt); requestAnimationFrame(loop); };
    requestAnimationFrame(loop);
  }
  setInk(rgb) { const c = srgb(rgb); this.rim.color.copy(c); this.dropMat.color.copy(c); this.dropMat.emissive.copy(c); this.puddle.material.map = puddleTexture(c); this.puddle.material.needsUpdate = true; }
  _bindInput() {
    const c = this.canvas;
    let lastX = 0;
    c.addEventListener("pointerdown", (e) => { this.dragging = true; lastX = e.clientX; this.vel = 0; c.setPointerCapture(e.pointerId); this.onGrab?.(); });
    c.addEventListener("pointermove", (e) => {
      if (!this.dragging) return;
      const scale = c.getBoundingClientRect().width / c.width; // css px per design px
      const dx = (e.clientX - lastX) / Math.max(0.25, scale); lastX = e.clientX;
      this.heading += dx * 0.011; this.vel = dx * 0.011 * 60; this.idle = 0; this.spin = 0;
    });
    const up = () => { this.dragging = false; };
    c.addEventListener("pointerup", up); c.addEventListener("pointercancel", up);
  }
  // Show a gun. mode: "none" (instant), "swap" (dive into the ink, surface with a spin), "surface" (rise only).
  show(gunId, skinId, { locked = false, mode = "swap" } = {}) {
    const make = () => {
      if (this.gun) this.tilt.remove(this.gun);
      this.gun = gunId ? buildGun(gunId, skinId) : null;
      if (this.gun) this.tilt.add(this.gun);
      this.silTarget = locked ? 1 : 0; this.silhouette = this.silTarget; this._paint();
    };
    if (mode === "none" || !this.gun) {
      make();
      if (mode !== "none") this._surface();
      return;
    }
    this._dive(() => { make(); this._surface(); });
  }
  // Re-skin the current gun in place (the UI covers it with a paint splat first).
  reskin(skinId) {
    if (!this.gun) return;
    const { gunId } = this.gun.userData;
    const g = buildGun(gunId, skinId);
    this.tilt.remove(this.gun); this.gun = g; this.tilt.add(g); this._paint();
    this.splash(10, 0.6);
  }
  setLocked(locked, { flood = false } = {}) { this.silTarget = locked ? 1 : 0; if (!flood) { this.silhouette = this.silTarget; this._paint(); } }
  _paint() {
    if (!this.gun) return;
    const k = this.silhouette;
    this.gun.traverse((o) => {
      if (!o.isMesh) return;
      const m = o.material; const base = m.userData.base || new THREE.Color(1, 1, 1);
      m.color.copy(base).lerp(SIL, k);
      if (m.emissive && m.userData.neon !== false && m.emissiveIntensity > 0.9) m.emissiveIntensity = 1.25 * (1 - k);
    });
  }
  _dive(after) {
    this.anim = { kind: "dive", t: 0, after };
    this.splash(8, 0.7);
  }
  _surface() {
    this.anim = { kind: "surface", t: 0, h0: this.heading };
    this.ripple(); this.splash(14, 1.0);
  }
  hop() { this.anim = { kind: "hop", t: 0, h0: this.heading }; }
  ripple() { const m = new THREE.Mesh(new THREE.RingGeometry(0.9, 1.05, 48), new THREE.MeshBasicMaterial({ color: 0xffffff, transparent: true, opacity: 0.7, depthWrite: false })); m.rotation.x = -Math.PI / 2; m.position.y = -2.1; this.scene.add(m); this.ripples.push({ m, t: 0 }); }
  splash(count = 10, power = 1) {
    for (let i = 0; i < count; i++) {
      const m = new THREE.Mesh(this.dropGeo, this.dropMat);
      const a = Math.random() * Math.PI * 2, r = 0.6 + Math.random() * 1.6;
      m.position.set(Math.cos(a) * r * 0.6, -2.0, Math.sin(a) * r * 0.35);
      const s = 0.6 + Math.random() * 0.9; m.scale.setScalar(s);
      this.scene.add(m);
      this.drops.push({ m, v: new THREE.Vector3(Math.cos(a) * (1.5 + Math.random() * 2.5) * power, (5 + Math.random() * 5) * power, Math.sin(a) * 1.2 * power), t: 0, s });
    }
  }
  step(dt) {
    // turntable
    if (!this.dragging) {
      this.idle += dt;
      this.vel *= Math.exp(-2.6 * dt);
      this.heading += this.vel * dt;
      // idle: after 2 s untouched, ease back to a slow +-31 degree sway around the three-quarter rest pose (ramped over
      // 1.4 s like SpinMath) instead of a full spin, so the gun never shows end-on
      if (this.idle > 2) {
        this.spin = Math.min(1, this.spin + dt / 1.4);
        this.sway = (this.sway || 0) + dt * 0.9;
        const target = REST + 0.55 * Math.sin(this.sway);
        let d = target - this.heading;
        d = (((d + Math.PI) % (2 * Math.PI)) + 2 * Math.PI) % (2 * Math.PI) - Math.PI;
        this.heading += d * Math.min(1, dt * 1.6 * this.spin);
      }
    }
    // swap / hop animation
    let y = 0, sx = 1, sy = 1, extraH = 0;
    const a = this.anim;
    if (a) {
      a.t += dt;
      if (a.kind === "dive") {
        const u = Math.min(1, a.t / 0.22), e = u * u;
        y = -1.5 * e; sy = 1 - 0.45 * e; sx = 1 + 0.12 * e;
        if (u >= 1) { this.anim = null; a.after(); }
      } else if (a.kind === "surface") {
        const u = Math.min(1, a.t / 0.62);
        const back = 1 + 2.4 * Math.pow(u - 1, 3) + 1.4 * Math.pow(u - 1, 2); // outBack
        y = -1.9 * (1 - back);
        const k = Math.sin(Math.min(1, u * 1.6) * Math.PI);
        sy = 1 + 0.14 * k * (1 - u); sx = 1 - 0.07 * k * (1 - u);
        const s = 0.72 + 0.28 * Math.min(1, u * 1.8);
        sx *= s; sy *= s;
        extraH = (1 - (1 - Math.pow(1 - u, 3))) * -Math.PI * 2;
        if (u >= 1) { this.anim = null; }
      } else if (a.kind === "hop") {
        const u = Math.min(1, a.t / 0.85);
        y = 1.6 * Math.sin(Math.PI * Math.min(1, u / 0.8));
        extraH = -(1 - Math.pow(1 - u, 3)) * Math.PI * 2 + Math.PI * 2;
        if (u > 0.8) { const w = (u - 0.8) / 0.2; sy = 1 - 0.16 * Math.sin(w * Math.PI); sx = 1 + 0.08 * Math.sin(w * Math.PI); }
        if (!a.landed && u > 0.8) { a.landed = true; this.ripple(); this.splash(12, 0.9); }
        if (u >= 1) { this.anim = null; this.heading += 0; }
      }
    }
    // idle bob
    const bob = Math.sin(performance.now() / 1000 * 1.6) * 0.06;
    this.pivot.position.y = y + bob;
    this.pivot.rotation.y = this.heading + extraH;
    this.pivot.scale.set(sx, sy, sx);
    this.shadow.scale.setScalar(Math.max(0.35, 1 - Math.max(0, y) * 0.35) * (this.gun ? 1 : 0.0001));
    this.shadow.material.opacity = 1 - Math.min(0.7, Math.max(0, y) * 0.4);
    // silhouette flood (unlock)
    if (this.silhouette !== this.silTarget) {
      const d = this.silTarget - this.silhouette, stepK = dt / 0.7;
      this.silhouette = Math.abs(d) <= stepK ? this.silTarget : this.silhouette + Math.sign(d) * stepK;
      this._paint();
    }
    // ripples
    this.rippleTimer += dt;
    if (this.rippleTimer > 2.6) { this.rippleTimer = 0; if (this.gun) this.ripple(); }
    for (const r of [...this.ripples]) {
      r.t += dt; const u = r.t / 1.6;
      r.m.scale.setScalar(1 + u * 2.4); r.m.material.opacity = 0.55 * (1 - u);
      if (u >= 1) { this.scene.remove(r.m); r.m.geometry.dispose(); r.m.material.dispose(); this.ripples.splice(this.ripples.indexOf(r), 1); }
    }
    for (const d of [...this.drops]) {
      d.t += dt; d.v.y -= 22 * dt; d.m.position.addScaledVector(d.v, dt);
      const life = 0.95; d.m.scale.setScalar(d.s * Math.max(0, 1 - Math.pow(d.t / life, 3)));
      if (d.t > life || d.m.position.y < -2.2) { this.scene.remove(d.m); this.drops.splice(this.drops.indexOf(d), 1); }
    }
    this.renderer.render(this.scene, this.camera);
  }
  // Where the gun's centre sits on the canvas (0..1), for the 2D overlays.
  anchor() { const v = new THREE.Vector3(0, this.pivot.position.y, 0).project(this.camera); return { x: (v.x + 1) / 2, y: (1 - v.y) / 2 }; }
}

// Static thumbnails (WeaponModels.icon): one offscreen renderer, cached data URLs.
let thumbR, thumbScene, thumbCam;
const thumbCache = {};
export function thumb(gunId, skinId = null, { silhouette = false, w = 300, h = 170 } = {}) {
  const key = [gunId, skinId, silhouette, w, h].join("|");
  if (thumbCache[key]) return thumbCache[key];
  if (!thumbR) {
    const cv = document.createElement("canvas");
    thumbR = new THREE.WebGLRenderer({ canvas: cv, antialias: true, alpha: true, preserveDrawingBuffer: true });
    thumbR.toneMapping = THREE.ACESFilmicToneMapping;
    thumbScene = new THREE.Scene();
    thumbScene.environment = new THREE.PMREMGenerator(thumbR).fromScene(new RoomEnvironment(), 0.04).texture;
    thumbScene.environmentIntensity = 0.55;
    thumbScene.add(new THREE.HemisphereLight(0xdcecff, 0x3b2f6e, 1.3));
    const k = new THREE.DirectionalLight(0xffffff, 2.2); k.position.set(-4, 7, 8); thumbScene.add(k);
    const rr = new THREE.DirectionalLight(INK, 1.4); rr.position.set(5, 3, -6); thumbScene.add(rr);
    thumbCam = new THREE.PerspectiveCamera(26, 1, 0.1, 100);
  }
  thumbR.setSize(w, h, false);
  thumbCam.aspect = w / h; thumbCam.updateProjectionMatrix();
  thumbCam.position.set(0, 0.5, 14.5); thumbCam.lookAt(0, 0, 0);
  const gun = buildGun(gunId, skinId);
  const rig = new THREE.Group(); rig.rotation.set(0.1, -0.32, 0.08); rig.add(gun);
  const box = new THREE.Box3().setFromObject(rig); const size = box.getSize(new THREE.Vector3());
  const fitW = 2 * Math.tan((thumbCam.fov * Math.PI) / 360) * 14.5 * (w / h), fitH = 2 * Math.tan((thumbCam.fov * Math.PI) / 360) * 14.5;
  rig.scale.setScalar(Math.min(fitW * 0.9 / size.x, fitH * 0.86 / size.y));
  if (silhouette) gun.traverse((o) => { if (o.isMesh) { o.material.color.copy(SIL); o.material.emissiveIntensity = 0; } });
  thumbScene.add(rig);
  thumbR.render(thumbScene, thumbCam);
  thumbScene.remove(rig);
  return (thumbCache[key] = thumbR.domElement.toDataURL("image/png"));
}
