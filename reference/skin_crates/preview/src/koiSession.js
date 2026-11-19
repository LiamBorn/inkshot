// The Koi Crate's own opening (PLAN §14). Same broadcast + timing skeleton as every crate (CrateMath), but the
// crate is the user's 3-part model and opens like a treasure chest:
//   drop (heavier, no tumble) → land (lid chatter, ripple) → charge (3 thumps: the lid CRACKS open and light leaks
//   out in the climbing tier colour) → unlock (the latch flips down on its bottom hinge, sparks) → open (the lid swings
//   back on its rear hinge with overshoot; two koi spirits leap out) → reveal (the gun rises out of the chest) →
//   collect (gun flies to the opener, the lid slams shut, the latch snaps back) → sink (the crate sinks into a ripple).
import * as THREE from "three";
import { buildKoi, KOI } from "./koi.js";
import { buildGun, buildCard } from "./gun.js";
import { RARITY, RARITY_ORDER } from "./data.js";
import * as F from "./fx.js";
import { rng } from "./skins.js";
import { layout } from "./session.js";

const { clamp, lerp, easeOut, easeIn, easeInOut, backOut } = F;

export const KOI_T = { stagger: 0.12, fall: 0.65, settle: 0.6, charge: 2.0, unlock: 0.2, hold: 3.6, holdBig: 4.6, slam: 0.28, sink: 0.8 };
const RED = "#ff3b3b", PEARL = "#fff3e2", GOLD = "#ffc93d";
let _dot = null;
function dotTex() { // a solid round dot with a soft rim (koi body segment)
  if (_dot) return _dot;
  const c = document.createElement("canvas"); c.width = c.height = 64; const g = c.getContext("2d");
  const gr = g.createRadialGradient(32, 32, 0, 32, 32, 32); gr.addColorStop(0, "rgba(255,255,255,1)"); gr.addColorStop(0.7, "rgba(255,255,255,1)"); gr.addColorStop(1, "rgba(255,255,255,0)");
  g.fillStyle = gr; g.fillRect(0, 0, 64, 64);
  _dot = new THREE.CanvasTexture(c); _dot.colorSpace = THREE.SRGBColorSpace; return _dot;
}

// a damped spring from 0 toward `to`, overshooting by `over` (radians) — the lid swing
function swing(dt, to, over, dur = 0.85) {
  if (dt <= 0) return 0;
  const k = dt / dur;
  if (k < 0.3) return (to + over) * easeOut(k / 0.3);
  const s = (k - 0.3) / 0.7;
  return to + over * Math.exp(-s * 5) * Math.cos(s * 11);
}

export class KoiSession {
  constructor(scene, fx, { origin, yaw = 0, startAt = 0, results, scale = null, positions = null, collect = true, gunLen = null, cardWidth = null, compact = false, layoutScale = null }) {
    this.scene = scene; this.fx = fx; this.origin = origin.clone(); this.results = results; this.collect = collect;
    const n = results.length;
    this.scale = scale || (n === 1 ? 0.78 : n <= 3 ? 0.62 : 0.5);
    const pts = positions ? positions.map(() => ({ a: 0, r: 0 })) : layout(n, layoutScale || (n === 1 ? 0.9 : 1.35));
    const fwd = new THREE.Vector3(Math.sin(yaw), 0, -Math.cos(yaw));
    const order = pts.map((p, i) => i).sort((a, b) => Math.abs(pts[a].a) - Math.abs(pts[b].a) || pts[b].r - pts[a].r);
    this.items = [];
    let lastLand = 0;
    order.forEach((idx, k) => {
      const p = pts[idx];
      const dir = fwd.clone().applyAxisAngle(new THREE.Vector3(0, 1, 0), -p.a);
      const pos = positions ? positions[idx].clone() : this.origin.clone().addScaledVector(dir, p.r); pos.y = 0;
      const crate = buildKoi(this.scale);
      // the crate's FRONT (-Z, latch side) faces the opener
      const faceYaw = Math.atan2(-(this.origin.x - pos.x), -(this.origin.z - pos.z));
      crate.root.position.copy(pos); scene.add(crate.root);
      const d = startAt + k * KOI_T.stagger, land = d + 0.1 + KOI_T.fall;
      lastLand = Math.max(lastLand, land);
      this.items.push({ crate, pos, faceYaw, d, land, skin: results[idx], seed: idx * 11 + 5, k });
    });
    this.C = lastLand + KOI_T.settle;
    this.U = this.C + KOI_T.charge;
    this.O = this.U + KOI_T.unlock;
    this.best = Math.max(...results.map((r) => RARITY[r.rarity].order));
    this.H = this.O + (this.best >= 5 ? KOI_T.holdBig : KOI_T.hold);
    this.End = this.H + KOI_T.slam + 0.25 + KOI_T.sink + 0.3;
    this.thumps = [this.C + 0.35, this.C + 0.95, this.C + 1.5];
    for (const it of this.items) this.#setup(it, n, compact, gunLen, cardWidth);
  }

  #setup(it, n, compact, gunLen, cardWidth) {
    const { scene, fx } = this; const { crate, pos } = it;
    const rar = RARITY[it.skin.rarity], tier = rar.order, rc = rar.color;
    const r = rng(it.seed); const s = crate.scale;
    it.fallFrom = 30 + r() * 6; it.spin = (r() < 0.5 ? -1 : 1) * (0.8 + r() * 0.5);
    // landing: koi-pond ripple (pearl + red rings) + a red/pearl ink splat
    fx.add(F.Marker(scene, { pos, color: RED, t0: it.d, t1: it.land }));
    fx.add(F.Streak(scene, { color: RED, t0: it.d + 0.1, t1: it.land, getPos: (t) => this.#dropPos(it, t), width: 2.2 * s }));
    fx.add(F.InkSplat(scene, { pos, color: "#1b1f3a", t0: it.land, radius: 5.2 * s, seed: it.seed, fadeAt: this.End - 0.6, fadeLen: 0.6, rot: r() * 6 }));
    fx.add(F.InkSplat(scene, { pos, color: RED, t0: it.land + 0.03, radius: 3.2 * s, seed: it.seed + 1, fadeAt: this.End - 0.6, fadeLen: 0.6, y: 0.04, rot: r() * 6 }));
    for (let i = 0; i < 3; i++) fx.add(F.Ring(scene, { pos, color: i === 1 ? RED : PEARL, t0: it.land + i * 0.12, r1: (6 + i * 3) * s * 1.2, life: 0.7, width: 0.8 }));
    fx.add(F.Globs(scene, { pos: new THREE.Vector3(pos.x, 0.4, pos.z), color: PEARL, t0: it.land, count: 10, speed: 8, up: 7, size: 0.26, life: 0.7, seed: it.seed }));
    // latch sparks at unlock
    const latchWorld = (t) => new THREE.Vector3(...KOI.Latch.hinge).multiplyScalar(s).applyAxisAngle(new THREE.Vector3(0, 1, 0), it.faceYaw).add(pos).add(new THREE.Vector3(0, 0.6 * s, 0));
    it.latchWorld = latchWorld;
    fx.add(F.Sparkles(scene, { pos: latchWorld(0), color: GOLD, t0: this.U, count: 14, radius: 0.8 * s, height: 0.4, life: 0.45, size: 0.55, seed: it.seed + 2, rise: 1.2, dur: 0.5 }));
    fx.add(F.Flash(scene, { pos: latchWorld(0), color: GOLD, t0: this.U + 0.05, size: 3.2 * s, life: 0.25 }));
    // open burst in the rarity colour, from the chest's mouth
    const top = new THREE.Vector3(pos.x, 2.4 * s, pos.z);
    fx.add(F.Flash(scene, { pos: top, color: rc, t0: this.O + 0.05, size: (5 + tier * 1.5) * s * 1.3, life: 0.45 }));
    fx.add(F.Globs(scene, { pos: top, color: rc, t0: this.O + 0.05, count: 5 + tier * 3, speed: 3 + tier, up: 10 + tier * 1.5, size: 0.2, life: 1.0, seed: it.seed + 50, emissive: 0.25 }));
    fx.add(F.Ring(scene, { pos, color: rc, t0: this.O + 0.05, r1: (4 + tier) * s * 1.4, life: 0.6 }));
    if (tier >= 3) fx.add(F.Beam(scene, { pos: new THREE.Vector3(pos.x, 1.8 * s, pos.z), color: rc, t0: this.O + 0.08, height: 12 + tier * 5, radius: (0.35 + tier * 0.1) * s * 1.6, t1: this.H, opacity: 0.3 }));
    if (tier >= 4) fx.add(F.Sparkles(scene, { pos: new THREE.Vector3(pos.x, 2 * s, pos.z), color: rc, t0: this.O + 0.15, count: 8 + tier * 4, radius: 2.4 * s, height: 5, life: 1.4, size: 0.9, seed: it.seed, rise: 2.5, dur: this.H - this.O }));
    if (tier >= 5) fx.add(F.Confetti(scene, { pos: top, t0: this.O + 0.1, count: 60, colors: [RED, PEARL, GOLD, rc], seed: it.seed, radius: 6 * s }));
    // koi spirits: two glowing fish (a head + a tapering tail of sprites) leap out and circle the gun
    it.koi = [this.#koiSpirit(RED, 0, it), this.#koiSpirit(PEARL, Math.PI, it)];
    // reveal gun + card
    const gun = buildGun(it.skin, gunLen || (n === 1 ? 5.4 : 4.0)); scene.add(gun.group); gun.group.visible = false; it.gun = gun;
    const card = buildCard(it.skin, { width: cardWidth || (n === 1 ? 7.6 : compact ? 5.0 : 5.6) }); scene.add(card.sprite); card.sprite.visible = false; it.card = card;
    // sink ripples
    for (let i = 0; i < 3; i++) fx.add(F.Ring(scene, { pos, color: i % 2 ? RED : PEARL, t0: this.H + KOI_T.slam + 0.25 + i * 0.16, r1: (7 + i * 2.5) * s, life: 0.9, width: 0.7 }));
    fx.add(F.Sparkles(scene, { pos: new THREE.Vector3(pos.x, 0.3, pos.z), color: PEARL, t0: this.H + KOI_T.slam + 0.3, count: 16, radius: 3.5 * s, height: 1.2, life: 0.9, size: 0.6, seed: it.seed + 7, rise: 1.6, dur: 1.0 }));
  }

  #koiSpirit(color, phase, it) {
    const N = 22, sprites = [];
    const tex = F.softTexture();
    const spot = color === RED ? PEARL : RED;
    for (let i = 0; i < N; i++) {
      // solid body dots (normal blending) with a few patches in the other koi colour; a soft glow sprite under the head
      const c = (i === 3 || i === 4 || i === 9 || i === 10) ? spot : color;
      const sp = new THREE.Sprite(new THREE.SpriteMaterial({ map: dotTex(), color: c, transparent: true, depthWrite: false, toneMapped: false }));
      sp.visible = false; sp.renderOrder = 20; this.scene.add(sp); sprites.push(sp);
    }
    const glow = new THREE.Sprite(new THREE.SpriteMaterial({ map: tex, color, blending: THREE.AdditiveBlending, transparent: true, depthWrite: false, toneMapped: false }));
    glow.visible = false; this.scene.add(glow); sprites.glow = glow;
    // fins: two small sprites near the head
    return { color, phase, sprites };
  }

  #koiPath(it, phase, u) { // u: 0..1 along the leap; returns a world point
    const s = it.crate.scale, top = it.gunTop || 4;
    const a = phase + u * Math.PI * 2.6;
    const rad = lerp(0.4, 2.8, Math.min(1, u * 2.2)) * Math.max(0.8, s * 1.4) * (1 - 0.35 * Math.max(0, u - 0.75) * 4);
    const y = lerp(1.8 * s, top + 1.2, Math.sin(Math.min(1, u * 1.35) * Math.PI / 2)) + Math.max(0, u - 0.8) * 25;
    return new THREE.Vector3(it.pos.x + Math.cos(a) * rad, y, it.pos.z + Math.sin(a) * rad);
  }

  #dropPos(it, t) {
    const k = clamp((t - it.d - 0.1) / KOI_T.fall);
    return new THREE.Vector3(it.pos.x, it.fallFrom * (1 - easeIn(k)), it.pos.z);
  }

  #tierShown(it, t) {
    const final = RARITY[it.skin.rarity].order;
    if (t >= this.thumps[2]) return final;
    if (t >= this.thumps[1]) return Math.min(final, 3);
    return 1;
  }

  shake(t) {
    let a = 0;
    for (const it of this.items) { const k = (t - it.land) / 0.3; if (k > 0 && k < 1) a += 0.22 * (1 - k); }
    for (const at of [this.U, this.O]) { const k = (t - at) / 0.4; if (k > 0 && k < 1) a += (at === this.O ? 0.3 + 0.07 * this.best : 0.12) * (1 - k); }
    return new THREE.Vector3(Math.sin(t * 91) * a, Math.sin(t * 73 + 1) * a * 0.7, Math.sin(t * 67 + 2) * a * 0.5);
  }

  phases() {
    const it = this.items[0];
    return [["DROP", it.d], ["LAND", it.land], ["CHARGE", this.C], ["UNLOCK", this.U], ["OPEN", this.O], ["REVEAL", this.O + 0.12], ["HOLD", this.O + 0.9], ["COLLECT", this.H], ["SINK", this.H + KOI_T.slam + 0.25]];
  }

  update(t, camera) {
    const { C, U, O, H } = this;
    for (const it of this.items) {
      const { crate, pos } = it; const s = crate.scale;
      const root = crate.root;
      root.visible = t >= it.d + 0.1 && t < this.End;
      const hideAll = () => { it.gun.group.visible = false; it.card.sprite.visible = false; for (const k of it.koi) for (const sp of k.sprites) sp.visible = false; };
      if (!root.visible) { hideAll(); continue; }
      // ---- body: fall (no tumble, slow yaw into place), heavy land, charge hops, sink
      let y = 0, yaw = it.faceYaw, sy = 1, sxz = 1, rz = 0, rx = 0;
      if (t < it.land) {
        const p = this.#dropPos(it, t), k = clamp((t - it.d - 0.1) / KOI_T.fall);
        y = p.y; yaw += it.spin * (1 - easeOut(k)); sy = 1 + 0.08 * k; sxz = 1 - 0.03 * k;
      } else {
        const dt = t - it.land;
        const sq = Math.exp(-dt * 10) * Math.cos(dt * 24); sy = 1 - 0.18 * sq; sxz = 1 + 0.1 * sq;
        y = dt > 0.06 && dt < 0.36 ? Math.sin((dt - 0.06) / 0.3 * Math.PI) * 0.45 * s * 1.4 : 0;
        rz = 0.06 * Math.exp(-dt * 6) * Math.sin(dt * 16);
      }
      let lidCrack = 0, latch = 0, leak = 0;
      // landing chatter: the lid bounces up a little and the latch rattles
      { const dt = t - it.land; if (dt > 0 && dt < 0.4) { lidCrack = Math.max(lidCrack, 0.14 * Math.sin(dt / 0.4 * Math.PI) * Math.exp(-dt * 3)); latch = 0.2 * Math.exp(-dt * 8) * Math.sin(dt * 40); } }
      // charge: shake + 3 thumps that crack the lid wider each time, with light leaking from the gap
      if (t >= C && t < U) {
        const k = (t - C) / (U - C), a = (0.02 + 0.07 * k * k) * s * 1.6;
        root.position.set(pos.x + Math.sin(t * 47 + it.seed) * a, 0, pos.z + Math.sin(t * 53 + it.seed * 2) * a);
        rz += Math.sin(t * 61 + it.seed) * a * 0.12;
        this.thumps.forEach((at, i) => {
          const kk = (t - at) / 0.42;
          if (kk > 0 && kk < 1) {
            y += Math.sin(Math.min(1, kk * 1.6) * Math.PI) * (0.18 + i * 0.08) * s * 1.6 * (kk < 0.62 ? 1 : 0);
            const crack = [0.12, 0.2, 0.3][i] * Math.sin(Math.min(1, kk * 1.25) * Math.PI);
            lidCrack = Math.max(lidCrack, crack); leak = Math.max(leak, Math.sin(kk * Math.PI));
            latch = Math.max(latch, 0.25 * Math.sin(kk * Math.PI)) * (i % 2 ? -1 : 1);
          }
        });
        leak = Math.max(leak, 0.15 + 0.25 * k);
      } else root.position.set(pos.x, 0, pos.z);
      // unlock: the latch flips down (−X rotation about its bottom hinge) with a little bounce
      if (t >= U) latch = -1.95 * backOut(clamp((t - U) / KOI_T.unlock), 1.7);
      // open: the lid swings back on its hinge, overshoots, settles at ~106°
      let lidAngle = lidCrack;
      if (t >= O) lidAngle = swing(t - O, 1.85, 0.2);
      // collect: lid slams shut, latch snaps back; then sink into a ripple
      const slamAt = H + 0.15;
      if (this.collect && t >= slamAt) {
        const k = clamp((t - slamAt) / KOI_T.slam);
        lidAngle = lerp(1.85, 0, easeIn(k)) + (k >= 1 ? 0.06 * Math.exp(-(t - slamAt - KOI_T.slam) * 12) * Math.sin((t - slamAt) * 40) : 0);
        const lk = clamp((t - slamAt - KOI_T.slam) / 0.15);
        latch = lerp(-1.95, 0, easeOut(lk));
        if (k >= 1 && t - slamAt - KOI_T.slam < 0.12) { sy *= 1 - 0.08 * Math.sin((t - slamAt - KOI_T.slam) / 0.12 * Math.PI); }
      }
      let sink = 0;
      const sinkAt = H + 0.15 + KOI_T.slam + 0.25;
      if (this.collect && t >= sinkAt) { sink = easeIn(clamp((t - sinkAt) / KOI_T.sink)); y -= sink * 3.2 * s; sxz *= 1 - 0.15 * sink; }
      root.position.y = y; root.rotation.set(rx, yaw, rz); root.scale.set(sxz, sy, sxz);
      crate.lidPivot.rotation.x = lidAngle; crate.latchPivot.rotation.x = latch;
      root.visible = sink < 0.98;
      // ---- light: leaks during the charge in the climbing tier colour, floods out on open
      const shown = RARITY[RARITY_ORDER[this.#tierShown(it, t) - 1]].color;
      const rc = RARITY[it.skin.rarity].color;
      let glow = 0, col = shown;
      if (t >= C - 0.1 && t < O) glow = leak * 0.9;
      if (t >= O) { col = rc; glow = Math.max(0.28, 0.85 - (t - O) * 0.8) * (this.collect && t > slamAt ? 1 - clamp((t - slamAt) / 0.2) : 1); }
      crate.glowMat.color.set(col); crate.glowMat.opacity = clamp(glow);
      crate.light.color.set(col); crate.light.intensity = glow * (t >= O ? 40 : 18) * s;
      const lamp = t >= C ? 0.4 + 0.6 * leak + (t >= O ? 0.6 : 0) : 0.25;
      for (const m of crate.mats) m.emissiveIntensity = lamp * (0.8 + 0.2 * Math.sin(t * 9));
      // ---- gun rises out of the chest, spins to face the viewer, bobs; card pops
      const R = O + 0.12, gun = it.gun.group, card = it.card.sprite;
      const topY = 2.5 * s + 2.6; it.gunTop = topY;
      if (t >= R && t < this.End) {
        const k = clamp((t - R) / 0.65);
        const front = new THREE.Vector3(Math.sin(yaw) * -1, 0, Math.cos(yaw) * -1).multiplyScalar(1.1 * s * easeOut(k));
        let gp = new THREE.Vector3(pos.x, lerp(1.6 * s, topY, backOut(k, 1.4)) + (k >= 1 ? Math.sin((t - R) * 2.2) * 0.16 : 0), pos.z).add(front);
        let sc = lerp(0.3, 1, easeOut(k));
        const camYaw = camera ? Math.atan2(camera.position.x - pos.x, camera.position.z - pos.z) : yaw + Math.PI;
        // starts lying in the chest along its length, tilts up while spinning once to face the camera
        let gy = lerp(yaw + Math.PI / 2, camYaw, easeInOut(clamp((t - R) / 1.0))) + 2 * Math.PI * (1 - easeOut(clamp((t - R) / 1.2)));
        let gx = lerp(-Math.PI / 2, 0, easeOut(clamp((t - R) / 0.5)));
        if (this.collect && t >= H) {
          const kk = easeIn(clamp((t - H) / 0.5));
          const to = this.origin.clone().add(new THREE.Vector3(0, 3.4, 0));
          const mid = gp.clone().lerp(to, 0.5).add(new THREE.Vector3(0, 3, 0));
          const a = gp.clone().lerp(mid, kk), b = mid.clone().lerp(to, kk); gp = a.lerp(b, kk);
          sc *= 1 - 0.85 * kk; gy += kk * 6; gun.visible = kk < 1;
        } else gun.visible = true;
        gun.position.copy(gp); gun.rotation.set(gx, gy, Math.sin((t - R) * 1.7) * 0.05); gun.scale.setScalar(sc);
        it.gun.update(t);
        const kc = clamp((t - R - 0.3) / 0.4), fade = this.collect ? 1 - clamp((t - H) / 0.3) : 1;
        card.visible = kc > 0 && fade > 0;
        const cs = card.userData.base * backOut(kc, 2.2);
        card.scale.set(cs, cs * it.card.aspect, 1);
        card.position.set(pos.x, topY + it.gun.height * 0.5 + 1.8 + (it.k % 2 && this.items.length > 1 ? 1.4 : 0), pos.z);
        card.material.opacity = fade; it.card.update(t);
      } else { gun.visible = false; card.visible = false; }
      // ---- koi spirits: leap out on open, circle up around the gun, then dart up and dissolve
      const kd = 1.9;
      for (const koi of it.koi) {
        const u0 = (t - O - 0.06) / kd;
        const alive = u0 > 0 && u0 < 1;
        koi.sprites.forEach((sp, i) => {
          const u = u0 - i * 0.0075;
          sp.visible = alive && u > 0;
          if (!sp.visible) return;
          sp.position.copy(this.#koiPath(it, koi.phase, u));
          const fadeOut = 1 - clamp((u0 - 0.82) / 0.18);
          const f = i / (koi.sprites.length - 1);
          const w = (f < 0.2 ? lerp(0.7, 0.95, f / 0.2) : f < 0.8 ? lerp(0.95, 0.35, (f - 0.2) / 0.6) : lerp(0.35, 0.75, (f - 0.8) / 0.2)) * Math.max(0.8, s * 1.6);
          sp.scale.set(w, w, 1); sp.material.opacity = fadeOut;
          if (i === 0) { const gl = koi.sprites.glow; gl.visible = true; gl.position.copy(sp.position); gl.scale.setScalar(w * 3.2); gl.material.opacity = 0.55 * fadeOut; }
        });
        if (!(u0 > 0 && u0 < 1)) koi.sprites.glow.visible = false;
      }
    }
  }
}
