// A stand-in for an INKWAVE round: light arena floor with team ink, white walls, the navy spawn pad,
// sky gradient, one sun with shadows. Plus a blocky avatar with the ink tank.
import * as THREE from "three";
import { RoundedBoxGeometry } from "three/addons/geometries/RoundedBoxGeometry.js";
import { splatTex } from "./fx.js";
import { rng } from "./skins.js";

export const INK = { orange: "#f3a239", blue: "#2c5fe6" };

function skyTex() {
  const c = document.createElement("canvas"); c.width = 16; c.height = 512; const g = c.getContext("2d");
  const gr = g.createLinearGradient(0, 0, 0, 512); gr.addColorStop(0, "#4f9bea"); gr.addColorStop(0.55, "#9fd0ff"); gr.addColorStop(1, "#e9f5ff");
  g.fillStyle = gr; g.fillRect(0, 0, 16, 512);
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; return t;
}

export function buildWorld(scene, { seed = 3, padAt = new THREE.Vector3(0, 0, 0), splats = true, pad: withPad = true } = {}) {
  scene.background = skyTex();
  scene.fog = new THREE.Fog("#d9ecff", 120, 330);
  const hemi = new THREE.HemisphereLight("#eaf4ff", "#8d97a8", 1.35); scene.add(hemi);
  const sun = new THREE.DirectionalLight("#ffffff", 2.3);
  sun.position.set(-40, 80, 30); sun.castShadow = true;
  sun.shadow.mapSize.set(2048, 2048); sun.shadow.camera.left = -45; sun.shadow.camera.right = 45; sun.shadow.camera.top = 45; sun.shadow.camera.bottom = -45;
  sun.shadow.camera.near = 10; sun.shadow.camera.far = 220; sun.shadow.bias = -0.0006; sun.shadow.normalBias = 0.04; sun.shadow.radius = 3;
  scene.add(sun); scene.add(sun.target);

  const floor = new THREE.Mesh(new THREE.PlaneGeometry(600, 600), new THREE.MeshStandardMaterial({ color: "#e7ebf1", roughness: 0.9 }));
  floor.rotation.x = -Math.PI / 2; floor.receiveShadow = true; scene.add(floor);

  const r = rng(seed);
  const white = new THREE.MeshStandardMaterial({ color: "#eef1f6", roughness: 0.85 });
  const block = (x, y, z, w, h, d, mat = white) => { const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), mat); m.position.set(x, y + h / 2, z); m.castShadow = m.receiveShadow = true; scene.add(m); return m; };
  // arena walls / cover (kept clear of the crate area in front of the pad)
  block(-46, 0, -20, 14, 26, 120); block(46, 0, -20, 14, 26, 120);
  block(0, 0, -95, 110, 22, 12);
  block(-22, 0, -48, 18, 7, 10, new THREE.MeshStandardMaterial({ color: INK.orange, roughness: 0.8 }));
  block(24, 0, -42, 12, 5, 12, new THREE.MeshStandardMaterial({ color: "#c9d6ea", roughness: 0.8 }));
  block(-30, 0, 18, 10, 9, 10); block(32, 0, 22, 12, 6, 8);
  // spawn pad (navy) + faint barrier ring
  const pad = new THREE.Mesh(new RoundedBoxGeometry(22, 0.6, 22, 2, 0.2), new THREE.MeshStandardMaterial({ color: "#1c2342", roughness: 0.7 }));
  pad.position.set(padAt.x, 0.3, padAt.z + 6); pad.receiveShadow = true; if (withPad) scene.add(pad);
  const ringM = new THREE.Mesh(new THREE.RingGeometry(16.5, 16.8, 96), new THREE.MeshBasicMaterial({ color: "#7fb2ff", transparent: true, opacity: 0.35, depthWrite: false }));
  ringM.rotation.x = -Math.PI / 2; ringM.position.set(padAt.x, 0.05, padAt.z); if (withPad) scene.add(ringM);
  // team ink on floor + walls
  if (splats) {
    const decal = (x, z, s, col, y = 0.02) => {
      const m = new THREE.Mesh(new THREE.PlaneGeometry(s, s), new THREE.MeshStandardMaterial({ map: splatTex(Math.floor(r() * 40)), color: col, transparent: true, roughness: 0.35, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -1 }));
      m.rotation.x = -Math.PI / 2; m.rotation.z = r() * 6; m.position.set(x, y, z); m.receiveShadow = true; scene.add(m);
    };
    for (let i = 0; i < 70; i++) {
      const x = (r() - 0.5) * 90, z = -100 + r() * 130;
      if (Math.abs(x) < 26 && z > -26 && z < 30) continue; // keep the crate zone mostly clean
      decal(x, z, 6 + r() * 16, r() < 0.55 ? INK.orange : INK.blue);
    }
    for (let i = 0; i < 12; i++) decal((r() - 0.5) * 40, -22 + r() * 8, 3 + r() * 5, INK.blue, 0.025);
    const wall = (x, y, z, s, col, ry) => { const m = new THREE.Mesh(new THREE.PlaneGeometry(s, s), new THREE.MeshStandardMaterial({ map: splatTex(Math.floor(r() * 40)), color: col, transparent: true, roughness: 0.4, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -1 })); m.position.set(x, y, z); m.rotation.y = ry; scene.add(m); };
    for (let i = 0; i < 14; i++) wall(-38.9, 4 + r() * 16, -70 + r() * 90, 6 + r() * 8, r() < 0.5 ? INK.orange : INK.blue, Math.PI / 2);
    for (let i = 0; i < 14; i++) wall(38.9, 4 + r() * 16, -70 + r() * 90, 6 + r() * 8, r() < 0.5 ? INK.orange : INK.blue, -Math.PI / 2);
    for (let i = 0; i < 10; i++) wall(-40 + r() * 80, 4 + r() * 14, -88.9, 7 + r() * 8, r() < 0.5 ? INK.orange : INK.blue, 0);
  }
  return { sun, pad };
}

const nameCache = new Map();
export function nameTag(text, color = "#ffffff") {
  const key = text + color; if (nameCache.has(key)) return nameCache.get(key).clone();
  const c = document.createElement("canvas"); c.width = 512; c.height = 96; const g = c.getContext("2d");
  g.font = "56px RbxFredoka"; g.textAlign = "center"; g.textBaseline = "middle";
  g.lineWidth = 10; g.strokeStyle = "rgba(10,10,24,0.85)"; g.strokeText(text, 256, 50); g.fillStyle = color; g.fillText(text, 256, 50);
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace;
  const sp = new THREE.Sprite(new THREE.SpriteMaterial({ map: t, transparent: true, depthWrite: false, toneMapped: false }));
  sp.scale.set(4.2, 4.2 * 96 / 512, 1); nameCache.set(key, sp); return sp.clone();
}

// Blocky avatar facing -Z (back to the camera when the camera sits at +Z). Returns { root, rightArm, leftArm, head }.
export function buildAvatar({ skin = "#d8b48a", shirt = "#f4f4f4", pants = "#1a1a22", ink = INK.orange, name = null } = {}) {
  const root = new THREE.Group();
  const M = (c, o = {}) => new THREE.MeshStandardMaterial({ color: c, roughness: 0.7, ...o });
  const part = (w, h, d, mat, x, y, z, parent = root) => { const m = new THREE.Mesh(new RoundedBoxGeometry(w, h, d, 2, 0.08), mat); m.position.set(x, y, z); m.castShadow = true; m.receiveShadow = true; parent.add(m); return m; };
  part(0.95, 2, 1, M(pants), -0.5, 1, 0); part(0.95, 2, 1, M(pants), 0.5, 1, 0);
  part(2, 2, 1, M(shirt), 0, 3, 0);
  // straps (dark) on torso front/back
  part(0.22, 2.02, 1.04, M("#20202a"), -0.55, 3, 0); part(0.22, 2.02, 1.04, M("#20202a"), 0.55, 3, 0);
  const arm = (side) => { const g = new THREE.Group(); g.position.set(side * 1.5, 3.9, 0); root.add(g); part(0.95, 2, 1, M(skin), 0, -0.95, 0, g); return g; };
  const leftArm = arm(-1), rightArm = arm(1);
  const head = new THREE.Group(); head.position.set(0, 4.65, 0); root.add(head);
  const hm = new THREE.Mesh(new THREE.CylinderGeometry(0.62, 0.62, 1.2, 24), M(skin)); hm.castShadow = true; head.add(hm);
  // ink tank on the back (+Z side, facing the camera)
  const tank = new THREE.Group(); tank.position.set(0, 3.1, 0.95); root.add(tank);
  const glass = new THREE.Mesh(new THREE.CylinderGeometry(0.72, 0.72, 2.1, 24), new THREE.MeshStandardMaterial({ color: "#ffffff", roughness: 0.1, transparent: true, opacity: 0.35 }));
  tank.add(glass);
  const fill = new THREE.Mesh(new THREE.CylinderGeometry(0.62, 0.62, 1.5, 24), M(ink, { emissive: ink, emissiveIntensity: 0.15 })); fill.position.y = -0.2; tank.add(fill);
  for (const y of [1.1, -1.1]) { const cap = new THREE.Mesh(new THREE.CylinderGeometry(0.78, 0.78, 0.28, 24), M(y > 0 ? "#f2f2f2" : "#16161c")); cap.position.y = y; cap.castShadow = true; tank.add(cap); }
  if (name) { const tag = nameTag(name); tag.position.set(0, 6.2, 0); root.add(tag); }
  return { root, rightArm, leftArm, head };
}

// The shared lobby plate (LobbyPlateService / PlateBuilder, live 2026-10-12): a round dark plate (radius 48) with a
// lime rim, orange / lime / purple splats, a stair (+X), a ramp + ledge (-X) and two pillars with neon bands (-Z).
export function buildLobby(scene, { seed = 5 } = {}) {
  const c = document.createElement("canvas"); c.width = 16; c.height = 512; const g = c.getContext("2d");
  const gr = g.createLinearGradient(0, 0, 0, 512); gr.addColorStop(0, "#5ea9dc"); gr.addColorStop(0.6, "#8cc4ea"); gr.addColorStop(1, "#cfe6f5");
  g.fillStyle = gr; g.fillRect(0, 0, 16, 512);
  const sky = new THREE.CanvasTexture(c); sky.colorSpace = THREE.SRGBColorSpace; scene.background = sky;
  scene.fog = new THREE.Fog("#b9d9ef", 90, 260);
  scene.add(new THREE.HemisphereLight("#e8f2ff", "#3a3560", 1.25));
  const sun = new THREE.DirectionalLight("#ffffff", 2.0);
  sun.position.set(-30, 70, 25); sun.castShadow = true; sun.shadow.mapSize.set(2048, 2048);
  Object.assign(sun.shadow.camera, { left: -40, right: 40, top: 40, bottom: -40, near: 10, far: 200 }); sun.shadow.bias = -0.0006; sun.shadow.normalBias = 0.04;
  scene.add(sun); scene.add(sun.target);
  const M = (col, o = {}) => new THREE.MeshStandardMaterial({ color: col, roughness: 0.75, ...o });
  const floor = new THREE.Mesh(new THREE.CylinderGeometry(48, 48, 4, 96), M("#3b3e7a"));
  floor.position.y = -2; floor.receiveShadow = true; scene.add(floor);
  const under = new THREE.Mesh(new THREE.CylinderGeometry(48, 30, 14, 64), M("#18152a")); under.position.y = -11; scene.add(under);
  const curb = new THREE.Mesh(new THREE.TorusGeometry(47.3, 0.7, 10, 120), M("#40395c")); curb.rotation.x = Math.PI / 2; curb.position.y = 0.4; scene.add(curb);
  const rim = new THREE.Mesh(new THREE.RingGeometry(44.2, 45.4, 120), new THREE.MeshBasicMaterial({ color: "#d4ff3a", toneMapped: false }));
  rim.rotation.x = -Math.PI / 2; rim.position.y = 0.03; scene.add(rim);
  const pad = new THREE.Mesh(new THREE.CircleGeometry(9.6, 64), new THREE.MeshStandardMaterial({ color: "#2c2f63", roughness: 0.6 }));
  pad.rotation.x = -Math.PI / 2; pad.position.y = 0.02; scene.add(pad);
  const inks = ["#ff8e24", "#b2f02c", "#964eec"];
  const r = rng(seed);
  const splat = (x, z, s, col) => {
    const m = new THREE.Mesh(new THREE.PlaneGeometry(s, s), new THREE.MeshStandardMaterial({ map: splatTex(Math.floor(r() * 40)), color: col, transparent: true, roughness: 0.4, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -1 }));
    m.rotation.x = -Math.PI / 2; m.rotation.z = r() * 6; m.position.set(x, 0.035, z); m.receiveShadow = true; scene.add(m);
  };
  for (let i = 0; i < 16; i++) { const a = r() * Math.PI * 2, d = 14 + r() * 26; splat(Math.cos(a) * d, Math.sin(a) * d, 7 + r() * 9, inks[i % 3]); }
  const prop = M("#2a2f5e"), dark = M("#1e2246");
  for (let s = 1; s <= 3; s++) { const h = 2.5 * s, b = new THREE.Mesh(new THREE.BoxGeometry(8, h, 8), prop); b.position.set(27, h / 2, -10 + (s - 1) * 8); b.castShadow = b.receiveShadow = true; scene.add(b); }
  const ledge = new THREE.Mesh(new THREE.BoxGeometry(9, 5, 10), prop); ledge.position.set(-27, 2.5, -5); ledge.castShadow = ledge.receiveShadow = true; scene.add(ledge);
  for (const side of [-1, 1]) {
    const p = new THREE.Mesh(new THREE.CylinderGeometry(2.25, 2.25, 12, 32), prop); p.position.set(side * 13, 6, -35); p.castShadow = true; scene.add(p);
    for (const by of [7, 11]) { const b = new THREE.Mesh(new THREE.CylinderGeometry(2.4, 2.4, 0.8, 32), new THREE.MeshBasicMaterial({ color: side < 0 ? "#ffd23a" : "#d4ff3a", toneMapped: false })); b.position.set(side * 13, by, -35); scene.add(b); }
    const cap = new THREE.Mesh(new THREE.CylinderGeometry(2.8, 2.8, 0.6, 32), dark); cap.position.set(side * 13, 12.6, -35); scene.add(cap);
  }
  return { sun };
}
