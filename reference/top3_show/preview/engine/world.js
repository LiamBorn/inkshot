// world.js — the arena for the first-person preview engine: Tidewater (the real map, blender/export → GLB in studs),
// its collision blocks (the game's own resolved blocks from Tidewater_Setup.luau → arena/collision.json), sky, water,
// sun + shadows, and the team-ink layer (glossy raised splats on floors and walls).
// Everything here is deterministic: splats are added by the sim at fixed steps and cleared on a sim reset.
import * as THREE from "three";
import { GLTFLoader } from "three/addons/loaders/GLTFLoader.js";

export const INK = { ally: 0xff9f1c, enemy: 0x2f63ff, allyHex: "#ff9f1c", enemyHex: "#2f63ff" };

export function rng(seed) { let s = (Math.floor(seed) * 2654435761) >>> 0 || 1; return () => { s ^= s << 13; s >>>= 0; s ^= s >> 17; s ^= s << 5; s >>>= 0; return s / 4294967296; }; }

// ---------------------------------------------------------------- collision (oriented boxes, studs)
export class Collision {
  constructor(json) {
    this.waterY = json.water_y ?? -5.6;
    this.boxes = json.blocks.map((b) => {
      const ax = [b.x, b.y, b.z];
      let minX = Infinity, maxX = -Infinity, minZ = Infinity, maxZ = -Infinity, minY = Infinity, maxY = -Infinity;
      for (const sx of [-1, 1]) for (const sy of [-1, 1]) for (const sz of [-1, 1]) {
        const p = [0, 1, 2].map((k) => b.c[k] + ax[0][k] * b.h[0] * sx + ax[1][k] * b.h[1] * sy + ax[2][k] * b.h[2] * sz);
        minX = Math.min(minX, p[0]); maxX = Math.max(maxX, p[0]); minY = Math.min(minY, p[1]); maxY = Math.max(maxY, p[1]); minZ = Math.min(minZ, p[2]); maxZ = Math.max(maxZ, p[2]);
      }
      return { c: b.c, h: b.h, ax, minX, maxX, minY, maxY, minZ, maxZ, tag: b.tag, f: b.f };
    });
    this.extra = [];
    this.cell = 4; this.x0 = -120; this.z0 = -190; this.nx = 60; this.nz = 95;
    this.grid = Array.from({ length: this.nx * this.nz }, () => []);
    this.boxes.forEach((b) => this._index(b));
  }
  _index(b) {
    const i0 = Math.max(0, Math.floor((b.minX - this.x0) / this.cell)), i1 = Math.min(this.nx - 1, Math.floor((b.maxX - this.x0) / this.cell));
    const j0 = Math.max(0, Math.floor((b.minZ - this.z0) / this.cell)), j1 = Math.min(this.nz - 1, Math.floor((b.maxZ - this.z0) / this.cell));
    for (let i = i0; i <= i1; i++) for (let j = j0; j <= j1; j++) this.grid[j * this.nx + i].push(b);
  }
  // add an axis-aligned box (scene props: targets, walls) — centre + half size
  addBox(c, h, tag = "scene") { const b = { c, h, ax: [[1, 0, 0], [0, 1, 0], [0, 0, 1]], minX: c[0] - h[0], maxX: c[0] + h[0], minY: c[1] - h[1], maxY: c[1] + h[1], minZ: c[2] - h[2], maxZ: c[2] + h[2], tag, f: "" }; this.boxes.push(b); this._index(b); return b; }
  near(x, z) { const i = Math.floor((x - this.x0) / this.cell), j = Math.floor((z - this.z0) / this.cell); if (i < 0 || j < 0 || i >= this.nx || j >= this.nz) return []; return this.grid[j * this.nx + i]; }
  // the vertical line through (x, z) inside box b → [y0, y1] or null
  lineSpan(b, x, z) {
    let lo = -Infinity, hi = Infinity;
    for (let k = 0; k < 3; k++) {
      const a = b.ax[k]; const base = (x - b.c[0]) * a[0] + (-b.c[1]) * a[1] + (z - b.c[2]) * a[2]; const h = b.h[k];
      if (Math.abs(a[1]) < 1e-6) { if (Math.abs(base) > h) return null; continue; }
      let y0 = (-h - base) / a[1], y1 = (h - base) / a[1]; if (y0 > y1) [y0, y1] = [y1, y0];
      lo = Math.max(lo, y0); hi = Math.min(hi, y1); if (lo > hi) return null;
    }
    return [lo, hi];
  }
  spans(x, z) { const out = []; for (const b of this.near(x, z)) { const s = this.lineSpan(b, x, z); if (s) out.push(s); } return out; }
  // highest surface at (x, z) whose top is at most feetY + up (and not deeper than down below it, if given)
  groundAt(x, z, feetY, up, down = Infinity) {
    let best = -Infinity;
    for (const s of this.spans(x, z)) if (s[1] <= feetY + up && s[1] >= feetY - down && s[1] > best) best = s[1];
    return best;
  }
  // 9-sample ring (FootProbeRadius) ground probe
  groundRing(x, z, feetY, up, r, down = Infinity) {
    let best = this.groundAt(x, z, feetY, up, down);
    for (let i = 0; i < 8; i++) { const a = (i / 8) * Math.PI * 2; best = Math.max(best, this.groundAt(x + Math.cos(a) * r, z + Math.sin(a) * r, feetY, up, down)); }
    return best;
  }
  // anything solid overlapping the vertical range (y0, y1) at (x, z)?
  solidAt(x, z, y0, y1) { for (const s of this.spans(x, z)) if (s[1] > y0 && s[0] < y1) return true; return false; }
  // the body (radius r, from y0 to y1) overlaps a wall at (x, z)?
  blocked(x, z, y0, y1, r) {
    if (this.solidAt(x, z, y0, y1)) return true;
    for (let i = 0; i < 8; i++) { const a = (i / 8) * Math.PI * 2; if (this.solidAt(x + Math.cos(a) * r, z + Math.sin(a) * r, y0, y1)) return true; }
    return false;
  }
  // lowest ceiling above y at (x, z)
  ceilingAt(x, z, y) { let best = Infinity; for (const s of this.spans(x, z)) if (s[0] >= y && s[0] < best) best = s[0]; return best; }
  // ray vs every box (slab test in box space) → { dist, point, normal } | null
  raycast(o, d, maxDist = 600) {
    let best = null;
    for (const b of this.boxes) {
      const rel = [o[0] - b.c[0], o[1] - b.c[1], o[2] - b.c[2]];
      let t0 = 0, t1 = maxDist, nAxis = -1, nSign = 0;
      let ok = true;
      for (let k = 0; k < 3; k++) {
        const a = b.ax[k]; const p = rel[0] * a[0] + rel[1] * a[1] + rel[2] * a[2]; const v = d[0] * a[0] + d[1] * a[1] + d[2] * a[2]; const h = b.h[k];
        if (Math.abs(v) < 1e-9) { if (Math.abs(p) > h) { ok = false; break; } continue; }
        let ta = (-h - p) / v, tb = (h - p) / v, s = -1; if (ta > tb) { [ta, tb] = [tb, ta]; s = 1; }
        if (ta > t0) { t0 = ta; nAxis = k; nSign = s; }
        if (tb < t1) t1 = tb; if (t0 > t1) { ok = false; break; }
      }
      if (!ok || nAxis < 0) continue;
      if (!best || t0 < best.dist) { const a = b.ax[nAxis]; best = { dist: t0, normal: [a[0] * nSign, a[1] * nSign, a[2] * nSign], box: b }; }
    }
    if (best) best.point = [o[0] + d[0] * best.dist, o[1] + d[1] * best.dist, o[2] + d[2] * best.dist];
    return best;
  }
}

// ---------------------------------------------------------------- ink splat textures (blob alpha + raised normal map)
function blobCanvas(seed, size = 256) {
  const R = rng(seed * 31 + 7); const c = document.createElement("canvas"); c.width = c.height = size; const g = c.getContext("2d");
  g.fillStyle = "#000"; g.fillRect(0, 0, size, size); g.fillStyle = "#fff";
  const cx = size / 2, cy = size / 2, r = size * 0.3;
  const n = 22, ph = R() * 6.28, lumps = 5 + Math.floor(R() * 4);
  g.beginPath();
  for (let i = 0; i <= n; i++) { const a = (i / n) * Math.PI * 2; const k = 1 + 0.18 * Math.sin(a * lumps + ph) + (R() - 0.5) * 0.22; const x = cx + Math.cos(a) * r * k, y = cy + Math.sin(a) * r * k; i ? g.lineTo(x, y) : g.moveTo(x, y); }
  g.closePath(); g.fill();
  for (let i = 0; i < 9; i++) { const a = R() * Math.PI * 2, d = r * (1.05 + R() * 0.45), s = r * (0.08 + R() * 0.16); g.beginPath(); g.arc(cx + Math.cos(a) * d, cy + Math.sin(a) * d, s, 0, Math.PI * 2); g.fill(); }
  for (let i = 0; i < 4; i++) { const a = R() * Math.PI * 2, d0 = r * 0.8, d1 = r * (1.2 + R() * 0.25), w = r * (0.07 + R() * 0.06); g.lineWidth = w * 2; g.strokeStyle = "#fff"; g.lineCap = "round"; g.beginPath(); g.moveTo(cx + Math.cos(a) * d0, cy + Math.sin(a) * d0); g.lineTo(cx + Math.cos(a) * d1, cy + Math.sin(a) * d1); g.stroke(); }
  return c;
}
function inkTextures(seed) {
  const size = 256; const src = blobCanvas(seed, size);
  // blurred copy = height
  const hc = document.createElement("canvas"); hc.width = hc.height = size; const hg = hc.getContext("2d"); hg.filter = "blur(7px)"; hg.drawImage(src, 0, 0);
  const H = hg.getImageData(0, 0, size, size).data; const A = src.getContext("2d").getImageData(0, 0, size, size).data;
  const alpha = document.createElement("canvas"); alpha.width = alpha.height = size; const ag = alpha.getContext("2d"); const ai = ag.createImageData(size, size);
  const nrm = document.createElement("canvas"); nrm.width = nrm.height = size; const ng = nrm.getContext("2d"); const ni = ng.createImageData(size, size);
  const h = (x, y) => H[(Math.min(size - 1, Math.max(0, y)) * size + Math.min(size - 1, Math.max(0, x))) * 4] / 255;
  for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) {
    const i = (y * size + x) * 4; const a = A[i];
    ai.data[i] = ai.data[i + 1] = ai.data[i + 2] = 255; ai.data[i + 3] = a;
    const dx = (h(x + 1, y) - h(x - 1, y)) * 3.2, dy = (h(x, y + 1) - h(x, y - 1)) * 3.2; const l = Math.hypot(dx, dy, 1);
    ni.data[i] = (-dx / l * 0.5 + 0.5) * 255; ni.data[i + 1] = (dy / l * 0.5 + 0.5) * 255; ni.data[i + 2] = (1 / l * 0.5 + 0.5) * 255; ni.data[i + 3] = 255;
  }
  ag.putImageData(ai, 0, 0); ng.putImageData(ni, 0, 0);
  const tA = new THREE.CanvasTexture(alpha); tA.colorSpace = THREE.SRGBColorSpace; const tN = new THREE.CanvasTexture(nrm);
  return { alpha: tA, normal: tN };
}

export class InkLayer {
  constructor(scene, variants = 6) {
    this.root = new THREE.Group(); this.root.name = "ink"; scene.add(this.root);
    this.tex = Array.from({ length: variants }, (_, i) => inkTextures(i + 1));
    this.geo = new THREE.PlaneGeometry(1, 1);
    this.mats = {};
    this.list = []; this.static = 0;
  }
  mat(color, v) {
    const k = color + ":" + v; if (this.mats[k]) return this.mats[k];
    const t = this.tex[v % this.tex.length];
    const m = new THREE.MeshStandardMaterial({ color, map: t.alpha, alphaMap: t.alpha, normalMap: t.normal, normalScale: new THREE.Vector2(1.4, 1.4), roughness: 0.18, metalness: 0.0,
      transparent: false, alphaTest: 0.5, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2, envMapIntensity: 1.0 });
    return (this.mats[k] = m);
  }
  // point/normal in world space; size in studs; t0 = sim time it lands (grows in over 0.12 s)
  add(point, normal, color, size, seed = 1, t0 = -10) {
    const R = rng(seed); const m = new THREE.Mesh(this.geo, this.mat(color, Math.floor(R() * 97)));
    const n = new THREE.Vector3(...normal).normalize();
    m.position.set(point[0] + n.x * 0.03, point[1] + n.y * 0.03, point[2] + n.z * 0.03);
    m.quaternion.setFromUnitVectors(new THREE.Vector3(0, 0, 1), n);
    m.rotateZ(R() * Math.PI * 2);
    m.userData = { size, t0, layer: this.list.length };
    m.renderOrder = 1; m.receiveShadow = true;
    m.scale.setScalar(size); this.root.add(m); this.list.push(m);
    return m;
  }
  markStatic() { this.static = this.list.length; }
  // drop the splats added after markStatic (sim reset)
  reset() { while (this.list.length > this.static) { const m = this.list.pop(); this.root.remove(m); } }
  update(t) { for (let i = this.static; i < this.list.length; i++) { const m = this.list[i]; const u = Math.min(1, Math.max(0, (t - m.userData.t0) / 0.12)); const k = u <= 0 ? 0.001 : 0.35 + 0.65 * (1 - Math.pow(1 - u, 3)) + 0.08 * Math.sin(Math.min(1, u) * Math.PI); m.scale.setScalar(m.userData.size * k); m.visible = t >= m.userData.t0; } }
}

// ---------------------------------------------------------------- sky
function skyDome() {
  const g = new THREE.SphereGeometry(4000, 32, 16);
  const m = new THREE.ShaderMaterial({ side: THREE.BackSide, depthWrite: false, fog: false, toneMapped: false,
    uniforms: { top: { value: new THREE.Color("#4f9ff0") }, mid: { value: new THREE.Color("#86c0f4") }, hor: { value: new THREE.Color("#d9edff") } },
    vertexShader: "varying vec3 vP; void main(){ vP = normalize(position); gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.0); }",
    fragmentShader: `uniform vec3 top; uniform vec3 mid; uniform vec3 hor; varying vec3 vP;
      void main(){ float h = vP.y; vec3 c = h > 0.18 ? mix(mid, top, smoothstep(0.18, 0.75, h)) : mix(hor, mid, smoothstep(-0.02, 0.18, h));
      gl_FragColor = vec4(c, 1.0);
      #include <colorspace_fragment>
      }` });
  const s = new THREE.Mesh(g, m); s.renderOrder = -10; s.frustumCulled = false; return s;
}
function clouds(scene) {
  const R = rng(77); const mat = new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: 1, emissive: 0xdfeaff, emissiveIntensity: 0.55, fog: false });
  const geo = new THREE.SphereGeometry(1, 16, 12);
  for (let i = 0; i < 26; i++) {
    const a = R() * Math.PI * 2, d = 1300 + R() * 900, y = 260 + R() * 340; const grp = new THREE.Group();
    for (let k = 0; k < 6; k++) { const m = new THREE.Mesh(geo, mat); const s = 40 + R() * 70; m.scale.set(s * 1.5, s * 0.8, s); m.position.set((R() - 0.5) * 220, (R() - 0.5) * 40, (R() - 0.5) * 120); grp.add(m); }
    grp.position.set(Math.cos(a) * d, y, Math.sin(a) * d); scene.add(grp);
  }
}

// ---------------------------------------------------------------- world
export async function buildWorld(renderer, { props = true, backdrop = true, base } = {}) {
  const scene = new THREE.Scene();
  scene.fog = new THREE.Fog(0xcfe7ff, 260, 2600);
  scene.add(skyDome()); clouds(scene);
  const hemi = new THREE.HemisphereLight(0xdff0ff, 0x8a7a66, 1.15); scene.add(hemi);
  const sun = new THREE.DirectionalLight(0xfff3e0, 2.6); sun.position.set(60, 120, 40); sun.castShadow = true;
  sun.shadow.mapSize.set(4096, 4096); const sc = sun.shadow.camera; sc.left = -90; sc.right = 90; sc.top = 90; sc.bottom = -90; sc.near = 1; sc.far = 400;
  sun.shadow.bias = -0.0004; sun.shadow.normalBias = 0.05; scene.add(sun); scene.add(sun.target);
  // water
  const water = new THREE.Mesh(new THREE.PlaneGeometry(8000, 8000), new THREE.MeshStandardMaterial({ color: 0x2f9fd0, roughness: 0.15, metalness: 0.1 }));
  water.rotation.x = -Math.PI / 2; water.position.y = -5.6; scene.add(water);

  const loader = new GLTFLoader();
  const load = (f) => new Promise((res) => loader.load(new URL(f, base).href, (g) => res(g.scene), undefined, (e) => { console.error("arena load failed " + f + " " + e); res(null); }));
  const files = ["arena/Tidewater_Level.glb"]; if (props) files.push("arena/Tidewater_Props.glb"); if (backdrop) files.push("arena/Tidewater_Backdrop.glb");
  const sets = await Promise.all(files.map(load));
  const level = new THREE.Group(); level.name = "Tidewater"; scene.add(level);
  for (const s of sets) {
    if (!s) continue;
    s.traverse((o) => {
      if (!o.isMesh) return;
      o.castShadow = true; o.receiveShadow = true;
      const m = o.material; if (m) { m.roughness = Math.min(m.roughness ?? 1, 0.92); m.metalness = 0; if (o.name.includes("decal") || o.name.includes("mural")) { m.transparent = true; m.alphaTest = 0.4; o.castShadow = false; } }
      if (o.name.startsWith("B_")) { o.castShadow = false; o.receiveShadow = false; }
    });
    level.add(s);
  }
  const col = new Collision(await (await fetchJSON(new URL("arena/collision.json", base).href)));
  const ink = new InkLayer(scene);
  return { scene, sun, hemi, level, col, ink, water };
}
export function fetchJSON(url) { return new Promise((res, rej) => { const x = new XMLHttpRequest(); x.open("GET", url); x.onload = () => { try { res(JSON.parse(x.responseText)); } catch (e) { rej(e); } }; x.onerror = rej; x.send(); }); }

// pre-paint the map with seeded team ink: floor splats (raycast down) and wall splats (raycast sideways)
export function paintMap(world, { seed = 5, count = 220, region = [-80, 80, -150, 150], allyBias = 0.5, wallShare = 0.35, sizes = [3, 9] } = {}) {
  const R = rng(seed); const { col, ink } = world;
  for (let i = 0; i < count; i++) {
    const x = region[0] + R() * (region[1] - region[0]), z = region[2] + R() * (region[3] - region[2]);
    const team = R() < allyBias ? INK.ally : INK.enemy;
    const size = sizes[0] + R() * (sizes[1] - sizes[0]);
    if (R() < wallShare) {
      const a = R() * Math.PI * 2; const y = 1 + R() * 6; const hit = col.raycast([x, y, z], [Math.cos(a), 0, Math.sin(a)], 40);
      if (hit && Math.abs(hit.normal[1]) < 0.5) ink.add(hit.point, hit.normal, team, size * 0.8, i + 1000);
    } else {
      const hit = col.raycast([x, 40, z], [0, -1, 0], 80);
      if (hit && hit.normal[1] > 0.6) ink.add(hit.point, hit.normal, team, size, i + 1);
    }
  }
}
