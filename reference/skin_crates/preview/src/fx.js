// Deterministic effects: every effect is a pure function of the scene time t (no stored state),
// so renderAt(t) can jump to any frame. Each effect = { update(t) }.
import * as THREE from "three";
import { rng } from "./skins.js";

export const clamp = (x, a = 0, b = 1) => Math.max(a, Math.min(b, x));
export const lerp = (a, b, k) => a + (b - a) * k;
export const easeOut = (k) => 1 - Math.pow(1 - clamp(k), 3);
export const easeIn = (k) => Math.pow(clamp(k), 2);
export const easeInOut = (k) => { k = clamp(k); return k < 0.5 ? 4 * k * k * k : 1 - Math.pow(-2 * k + 2, 3) / 2; };
export const backOut = (k, s = 1.9) => { k = clamp(k) - 1; return 1 + (s + 1) * k * k * k + s * k * k; };
export const elastic = (k) => { k = clamp(k); return k === 0 || k === 1 ? k : Math.pow(2, -10 * k) * Math.sin((k * 10 - 0.75) * (2 * Math.PI) / 3) + 1; };

const texCache = new Map();
function tex(key, size, draw) {
  if (texCache.has(key)) return texCache.get(key);
  const c = document.createElement("canvas"); c.width = c.height = size; draw(c.getContext("2d"), size);
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; texCache.set(key, t); return t;
}
export function splatTex(seed) {
  return tex("splat" + seed, 256, (g, n) => {
    const r = rng(seed * 7 + 3); g.fillStyle = "#fff"; g.translate(n / 2, n / 2);
    g.beginPath();
    const k = 18;
    for (let i = 0; i <= k; i++) { const a = i / k * Math.PI * 2, rr = n * (0.26 + r() * 0.1); g.lineTo(Math.cos(a) * rr, Math.sin(a) * rr); }
    g.fill();
    for (let i = 0; i < 9; i++) { const a = r() * 7, d = n * (0.3 + r() * 0.15), rr = n * (0.03 + r() * 0.05); g.beginPath(); g.arc(Math.cos(a) * d, Math.sin(a) * d, rr, 0, 7); g.fill(); }
    for (let i = 0; i < 5; i++) { const a = r() * 7; g.save(); g.rotate(a); g.beginPath(); g.roundRect(n * 0.2, -n * 0.025, n * (0.12 + r() * 0.12), n * 0.05, n * 0.025); g.fill(); g.restore(); }
  });
}
const sparkTex = () => tex("spark", 128, (g, n) => {
  const gr = g.createRadialGradient(n / 2, n / 2, 0, n / 2, n / 2, n / 2); gr.addColorStop(0, "rgba(255,255,255,1)"); gr.addColorStop(0.25, "rgba(255,255,255,0.5)"); gr.addColorStop(1, "rgba(255,255,255,0)");
  g.fillStyle = gr; g.fillRect(0, 0, n, n);
  g.fillStyle = "#fff"; g.translate(n / 2, n / 2);
  for (const rot of [0, Math.PI / 2]) { g.save(); g.rotate(rot); g.beginPath(); g.moveTo(0, -n / 2); g.lineTo(n * 0.05, 0); g.lineTo(0, n / 2); g.lineTo(-n * 0.05, 0); g.fill(); g.restore(); }
});
const softTex = () => tex("soft", 128, (g, n) => {
  const gr = g.createRadialGradient(n / 2, n / 2, 0, n / 2, n / 2, n / 2); gr.addColorStop(0, "rgba(255,255,255,1)"); gr.addColorStop(1, "rgba(255,255,255,0)"); g.fillStyle = gr; g.fillRect(0, 0, n, n);
});
const beamTex = () => tex("beam", 256, (g, n) => {
  const gr = g.createLinearGradient(0, n, 0, 0); gr.addColorStop(0, "rgba(255,255,255,1)"); gr.addColorStop(0.6, "rgba(255,255,255,0.45)"); gr.addColorStop(1, "rgba(255,255,255,0)");
  g.fillStyle = gr; g.fillRect(0, 0, n, n);
  const hg = g.createLinearGradient(0, 0, n, 0); hg.addColorStop(0, "rgba(0,0,0,1)"); hg.addColorStop(0.5, "rgba(0,0,0,0)"); hg.addColorStop(1, "rgba(0,0,0,1)");
  g.globalCompositeOperation = "destination-out"; g.globalAlpha = 0.55; g.fillStyle = hg; g.fillRect(0, 0, n, n);
});
const ringTex = () => tex("ring", 256, (g, n) => {
  const gr = g.createRadialGradient(n / 2, n / 2, n * 0.3, n / 2, n / 2, n / 2); gr.addColorStop(0, "rgba(255,255,255,0)"); gr.addColorStop(0.7, "rgba(255,255,255,1)"); gr.addColorStop(1, "rgba(255,255,255,0)");
  g.fillStyle = gr; g.fillRect(0, 0, n, n);
});

// Ground ink splat that grows in, then optionally fades.
export function InkSplat(parent, { pos, color, t0, radius = 3, seed = 1, fadeAt = 1e9, fadeLen = 0.6, y = 0.03, rot = 0 }) {
  const m = new THREE.Mesh(new THREE.PlaneGeometry(1, 1), new THREE.MeshStandardMaterial({ map: splatTex(seed), color, transparent: true, roughness: 0.25, metalness: 0, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -2 }));
  m.rotation.x = -Math.PI / 2; m.rotation.z = rot; m.position.set(pos.x, y, pos.z); m.receiveShadow = true; m.renderOrder = 1;
  parent.add(m);
  return { update(t) {
    const k = (t - t0) / 0.22; m.visible = k > 0;
    const s = radius * 2 * backOut(k, 1.4); m.scale.set(s, s, 1);
    m.material.opacity = 1 - clamp((t - fadeAt) / fadeLen);
    if (t > fadeAt + fadeLen) m.visible = false;
  } };
}

// Ballistic ink globs (spheres) with squash on the way.
export function Globs(parent, { pos, color, t0, count = 18, speed = 14, up = 10, size = 0.35, life = 1.0, seed = 1, spread = 1, emissive = 0 }) {
  const r = rng(seed * 13 + 1);
  const geo = new THREE.SphereGeometry(1, 12, 10);
  const mat = new THREE.MeshStandardMaterial({ color, roughness: 0.2, emissive: color, emissiveIntensity: emissive });
  const parts = [];
  for (let i = 0; i < count; i++) {
    const a = r() * Math.PI * 2, sp = speed * (0.4 + r() * 0.6) * spread;
    const v = new THREE.Vector3(Math.cos(a) * sp, up * (0.6 + r() * 0.8), Math.sin(a) * sp);
    const m = new THREE.Mesh(geo, mat); m.castShadow = true; parent.add(m);
    parts.push({ m, v, s: size * (0.5 + r() * 0.9), l: life * (0.7 + r() * 0.5) });
  }
  return { update(t) {
    const dt = t - t0;
    for (const p of parts) {
      const vis = dt > 0 && dt < p.l; p.m.visible = vis; if (!vis) continue;
      const y = pos.y + p.v.y * dt - 0.5 * 38 * dt * dt;
      p.m.position.set(pos.x + p.v.x * dt, Math.max(0.1, y), pos.z + p.v.z * dt);
      const k = 1 - clamp((dt - p.l * 0.6) / (p.l * 0.4));
      const vy = p.v.y - 38 * dt, st = clamp(Math.abs(vy) / 30, 0, 0.6);
      p.m.scale.set(p.s * k * (1 - st * 0.4), p.s * k * (1 + st), p.s * k * (1 - st * 0.4));
    }
  } };
}

// Twinkling additive sparkles in a sphere/column.
export function Sparkles(parent, { pos, color, t0, count = 24, radius = 3, height = 6, life = 1.6, size = 0.8, seed = 1, rise = 2, dur = 1e9 }) {
  const r = rng(seed * 17 + 5);
  const mat = new THREE.SpriteMaterial({ map: sparkTex(), color, blending: THREE.AdditiveBlending, transparent: true, depthWrite: false, toneMapped: false });
  const parts = [];
  for (let i = 0; i < count; i++) {
    const sp = new THREE.Sprite(mat.clone()); parent.add(sp);
    parts.push({ sp, a: r() * 7, d: r() * radius, h: r() * height, ph: r(), s: size * (0.5 + r()) });
  }
  return { update(t) {
    for (const p of parts) {
      const local = t - t0 - p.ph * life; const cyc = ((local % life) + life) % life / life;
      const vis = t - t0 > p.ph * life * 0.3 && t - t0 < dur;
      p.sp.visible = vis; if (!vis) continue;
      p.sp.position.set(pos.x + Math.cos(p.a + t * 0.6) * p.d, pos.y + p.h + cyc * rise, pos.z + Math.sin(p.a + t * 0.6) * p.d);
      const k = Math.sin(cyc * Math.PI); p.sp.scale.setScalar(p.s * k + 0.01); p.sp.material.opacity = k;
      p.sp.material.rotation = t * 2 + p.a;
    }
  } };
}

// Vertical light beam (rarity colour).
export function Beam(parent, { pos, color, t0, height = 26, radius = 1.6, t1 = 1e9, pulse = 1, opacity = 0.6 }) {
  const g = new THREE.CylinderGeometry(radius, radius * 1.15, height, 32, 1, true); g.translate(0, height / 2, 0);
  const mat = new THREE.MeshBasicMaterial({ map: beamTex(), color, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, side: THREE.DoubleSide, toneMapped: false });
  const m = new THREE.Mesh(g, mat); m.position.copy(pos); parent.add(m);
  const core = new THREE.Mesh(g.clone(), mat.clone()); core.scale.set(0.35, 1, 0.35); core.position.copy(pos); core.material.color = new THREE.Color("#ffffff"); parent.add(core);
  return { update(t) {
    const k = clamp((t - t0) / 0.25), out = 1 - clamp((t - t1) / 0.5);
    const vis = t > t0 && out > 0; m.visible = core.visible = vis; if (!vis) return;
    const w = easeOut(k) * (1 + 0.08 * Math.sin(t * 9) * pulse);
    m.scale.set(w, easeOut(k), w); core.scale.set(w * 0.35, easeOut(k), w * 0.35);
    mat.opacity = opacity * out; core.material.opacity = opacity * 0.55 * out;
    m.rotation.y = t * 0.8;
  } };
}

// Expanding flat shock ring on the ground.
export function Ring(parent, { pos, color, t0, r1 = 7, life = 0.55, y = 0.12, width = 1 }) {
  const m = new THREE.Mesh(new THREE.PlaneGeometry(1, 1), new THREE.MeshBasicMaterial({ map: ringTex(), color, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, toneMapped: false }));
  m.rotation.x = -Math.PI / 2; m.position.set(pos.x, y, pos.z); parent.add(m);
  return { update(t) {
    const k = (t - t0) / life; m.visible = k > 0 && k < 1; if (!m.visible) return;
    const s = r1 * 2 * easeOut(k); m.scale.set(s, s, 1); m.material.opacity = (1 - k) * width;
  } };
}

// Soft glow puff (flash) sprite.
export function Flash(parent, { pos, color, t0, size = 8, life = 0.35 }) {
  const sp = new THREE.Sprite(new THREE.SpriteMaterial({ map: softTex(), color, blending: THREE.AdditiveBlending, transparent: true, depthWrite: false, toneMapped: false }));
  sp.position.copy(pos); parent.add(sp);
  return { update(t) {
    const k = (t - t0) / life; sp.visible = k > 0 && k < 1; if (!sp.visible) return;
    sp.scale.setScalar(size * (0.4 + 0.6 * easeOut(k))); sp.material.opacity = 1 - k;
  } };
}

// Confetti rain (Legendary / Mythic).
export function Confetti(parent, { pos, t0, count = 80, radius = 5, colors, seed = 1, life = 2.6, up = 16 }) {
  const r = rng(seed * 29 + 7), geo = new THREE.PlaneGeometry(0.28, 0.16), parts = [];
  for (let i = 0; i < count; i++) {
    const m = new THREE.Mesh(geo, new THREE.MeshBasicMaterial({ color: colors[i % colors.length], side: THREE.DoubleSide, transparent: true, toneMapped: false }));
    parent.add(m);
    const a = r() * 7, sp = 2 + r() * radius;
    parts.push({ m, vx: Math.cos(a) * sp, vz: Math.sin(a) * sp, vy: up * (0.6 + r() * 0.6), ra: r() * 9, rb: r() * 9, d: r() * 0.25 });
  }
  return { update(t) {
    for (const p of parts) {
      const dt = t - t0 - p.d; const vis = dt > 0 && dt < life; p.m.visible = vis; if (!vis) continue;
      // fast rise, then drag-limited flutter down
      const yUp = p.vy * (1 - Math.exp(-dt * 3)) / 3, fall = Math.max(0, dt - 0.5) * 2.4;
      p.m.position.set(pos.x + p.vx * (1 - Math.exp(-dt * 2)) / 2 + Math.sin(dt * 5 + p.ra) * 0.3, pos.y + yUp - fall, pos.z + p.vz * (1 - Math.exp(-dt * 2)) / 2);
      p.m.rotation.set(dt * p.ra, dt * p.rb, dt * 2);
      p.m.material.opacity = 1 - clamp((dt - life + 0.5) / 0.5);
    }
  } };
}

// Falling streak (trail) behind the crate while it drops.
export function Streak(parent, { color, getPos, t0, t1, width = 1.6, len = 9 }) {
  const g = new THREE.CylinderGeometry(width * 0.15, width * 0.5, len, 16, 1, true); g.translate(0, len / 2, 0);
  const m = new THREE.Mesh(g, new THREE.MeshBasicMaterial({ map: beamTex(), color, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, side: THREE.DoubleSide, toneMapped: false }));
  m.rotation.x = Math.PI; // gradient fades upward
  parent.add(m);
  return { update(t) {
    const vis = t > t0 && t < t1 + 0.12; m.visible = vis; if (!vis) return;
    const p = getPos(t); m.position.set(p.x, p.y + len + 1, p.z);
    m.material.opacity = 0.75 * (1 - clamp((t - t1) / 0.12));
  } };
}

// Landing marker: ink ring + inner fill that tightens until impact.
export function Marker(parent, { pos, color, t0, t1 }) {
  const grp = new THREE.Group(); grp.position.set(pos.x, 0.06, pos.z); parent.add(grp);
  const ring = new THREE.Mesh(new THREE.RingGeometry(0.86, 1, 48), new THREE.MeshBasicMaterial({ color, transparent: true, toneMapped: false, depthWrite: false }));
  ring.rotation.x = -Math.PI / 2; grp.add(ring);
  const fill = new THREE.Mesh(new THREE.CircleGeometry(1, 48), new THREE.MeshBasicMaterial({ color, transparent: true, opacity: 0.25, depthWrite: false, toneMapped: false }));
  fill.rotation.x = -Math.PI / 2; grp.add(fill);
  return { update(t) {
    const k = (t - t0) / (t1 - t0); grp.visible = k > 0 && k < 1.05; if (!grp.visible) return;
    const s = lerp(4.2, 2.1, easeIn(k)); ring.scale.setScalar(s); fill.scale.setScalar(s * clamp(k));
    ring.material.opacity = 0.9 * clamp(k * 4); fill.material.opacity = 0.35 * clamp(k * 4);
    ring.rotation.z = t * 2;
  } };
}

export const softTexture = () => softTex();

export class FxList {
  constructor() { this.list = []; }
  add(e) { this.list.push(e); return e; }
  update(t) { for (const e of this.list) e.update(t); }
}
