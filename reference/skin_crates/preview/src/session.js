// One crate-opening session (1–10 crates), exactly as the server would broadcast it:
// { origin, yaw, kind, startAt, results:[skin…] }. Every client plays it from the same numbers.
import * as THREE from "three";
import { buildCrate } from "./crate.js";
import { buildGun, buildCard } from "./gun.js";
import { RARITY, RARITY_ORDER, CRATES } from "./data.js";
import * as F from "./fx.js";
import { rng } from "./skins.js";

const { clamp, lerp, easeOut, easeIn, backOut, elastic } = F;

// Server-side layout (PLAN §5.3): 1–4 on one arc, 5–10 on two arcs, all in front of the opener.
export function layout(n, scale = 1) {
  const pts = [];
  const arc = (count, radius, spread) => { for (let i = 0; i < count; i++) { const a = count === 1 ? 0 : -spread / 2 + spread * i / (count - 1); pts.push({ a, r: radius * scale }); } };
  if (n === 1) pts.push({ a: 30 * Math.PI / 180, r: 12 * scale }); // front-right, clear of the shoulder camera
  else if (n <= 4) arc(n, 8.5, Math.min(100, 30 * (n - 1)) * Math.PI / 180);
  else { const front = Math.ceil(n / 2) - 1, back = n - front; arc(front, 10, (front - 1) * 22 * Math.PI / 180); arc(back, 15.5, (back - 1) * 20 * Math.PI / 180); }
  return pts;
}

export const TIMING = { stagger: 0.09, fall: 0.55, settle: 0.55, charge: 1.9, hold: 3.4, holdBig: 4.4 };

export class Session {
  constructor(scene, fx, { origin, yaw = 0, kind = "Demo", startAt = 0, results, crateSize, compact = false, cardMinTier = 1, opener = null, layoutScale = 1, collect = true, positions = null, accent = null, openAt = null, holdExtra = 0, gunLen = null, cardWidth = null }) {
    this.scene = scene; this.fx = fx; this.cardMinTier = compact ? Math.max(cardMinTier, 3) : cardMinTier; this.origin = origin.clone(); this.yaw = yaw; this.results = results; this.opener = opener; this.collect = collect;
    const n = results.length, look = CRATES[kind] || { accent: "#c6ff3d", accent2: "#ff4fa3" };
    this.accent = accent || (kind === "Demo" ? "#c6ff3d" : look.accent);
    const size = crateSize || (n === 1 ? 3.4 : n <= 4 ? 3.2 : 2.9);
    const pts = positions ? positions.map((v, i) => ({ a: (i - (positions.length - 1) / 2) * 0.1, r: 8 })) : layout(n, layoutScale);
    // drop order: middle first, then outwards (reads well and matches the server's index order)
    const order = pts.map((p, i) => i).sort((a, b) => Math.abs(pts[a].a) - Math.abs(pts[b].a) || pts[b].r - pts[a].r);
    this.S = startAt;
    this.items = [];
    let lastLand = 0;
    const fwd = new THREE.Vector3(Math.sin(yaw), 0, -Math.cos(yaw));
    order.forEach((idx, k) => {
      const p = pts[idx];
      const dir = fwd.clone().applyAxisAngle(new THREE.Vector3(0, 1, 0), -p.a);
      const pos = positions ? positions[idx].clone() : this.origin.clone().addScaledVector(dir, p.r); pos.y = 0;
      const crate = buildCrate(kind, size);
      const faceYaw = Math.atan2(this.origin.x - pos.x, this.origin.z - pos.z);
      crate.root.position.copy(pos); scene.add(crate.root);
      const d = startAt + k * TIMING.stagger, land = d + 0.1 + TIMING.fall;
      lastLand = Math.max(lastLand, land);
      this.items.push({ crate, pos, faceYaw, d, land, skin: results[idx], seed: idx * 7 + 3, idx });
    });
    this.C = lastLand + 0.55;
    this.O = this.C + TIMING.charge;
    if (openAt !== null) { this.O = Math.max(openAt, this.O); this.C = this.O - TIMING.charge; }
    this.gunLen = gunLen; this.cardWidth = cardWidth;
    this.best = Math.max(...results.map((r) => RARITY[r.rarity].order));
    this.H = this.O + (this.best >= 5 ? TIMING.holdBig : TIMING.hold) + holdExtra;
    this.End = this.H + 1.1;
    for (const it of this.items) this.#setupItem(it, n, compact);
  }

  #setupItem(it, n, compact) {
    const { scene, fx } = this; const { crate, pos, skin } = it;
    const rar = RARITY[skin.rarity], tier = rar.order, rc = rar.color;
    const r = rng(it.seed);
    it.fallFrom = 34 + r() * 6; it.spin = (r() < 0.5 ? -1 : 1) * (2.2 + r() * 1.5); it.tilt = (r() - 0.5) * 0.5;
    it.lidDir = new THREE.Vector3(Math.sin(it.faceYaw + Math.PI + (r() - 0.5)), 0, Math.cos(it.faceYaw + Math.PI + (r() - 0.5)));
    it.lidSpin = 7 + r() * 5;
    // landing (crate-type colour)
    fx.add(F.Marker(scene, { pos, color: this.accent, t0: it.d, t1: it.land }));
    fx.add(F.Streak(scene, { color: this.accent, t0: it.d + 0.1, t1: it.land, getPos: (t) => this.#dropPos(it, t) }));
    fx.add(F.InkSplat(scene, { pos, color: this.accent, t0: it.land, radius: crate.size * 0.95, seed: it.seed, fadeAt: this.End - 0.5, fadeLen: 0.5, rot: r() * 6 }));
    fx.add(F.Globs(scene, { pos: new THREE.Vector3(pos.x, 0.4, pos.z), color: this.accent, t0: it.land, count: 12, speed: 9, up: 9, size: 0.3, life: 0.8, seed: it.seed }));
    fx.add(F.Ring(scene, { pos, color: "#ffffff", t0: it.land, r1: crate.size * 1.4, life: 0.4, width: 0.7 }));
    // interior glow, seen once the lid is off
    const inner = new THREE.Mesh(new THREE.PlaneGeometry(crate.size * 0.86, crate.size * 0.86), new THREE.MeshBasicMaterial({ color: rc, toneMapped: false }));
    inner.rotation.x = -Math.PI / 2; inner.position.y = crate.height + 0.01; inner.visible = false; crate.body.add(inner); it.inner = inner;
    // charge glow (soft light on the seam, colour = the tier currently shown)
    it.glow = new THREE.Sprite(new THREE.SpriteMaterial({ map: F.softTexture(), color: "#ffffff", transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, toneMapped: false }));
    it.glow.visible = false; scene.add(it.glow);
    // open burst (rarity colour)
    const top = new THREE.Vector3(pos.x, crate.height + 0.6, pos.z);
    const O = this.O;
    fx.add(F.Flash(scene, { pos: top, color: rc, t0: O, size: 5 + tier * 1.6, life: 0.4 }));
    fx.add(F.Globs(scene, { pos: top, color: rc, t0: O, count: 8 + tier * 4, speed: 4 + tier, up: 11 + tier * 1.5, size: 0.32, life: 1.1, seed: it.seed + 50, emissive: 0.25 }));
    fx.add(F.Ring(scene, { pos, color: rc, t0: O, r1: 3.5 + tier * 1.1, life: 0.55 }));
    fx.add(F.InkSplat(scene, { pos, color: rc, t0: O + 0.04, radius: crate.size * (0.75 + tier * 0.12), seed: it.seed + 9, fadeAt: this.End - 0.5, fadeLen: 0.5, y: 0.035, rot: r() * 6 }));
    if (tier >= 3) fx.add(F.Beam(scene, { pos: new THREE.Vector3(pos.x, crate.height * 0.6, pos.z), color: rc, t0: O + 0.02, height: 12 + tier * 5, radius: 0.32 + tier * 0.12, t1: this.H, opacity: 0.5 }));
    if (tier >= 4) fx.add(F.Sparkles(scene, { pos: new THREE.Vector3(pos.x, crate.height, pos.z), color: rc, t0: O + 0.1, count: 8 + tier * 4, radius: 1.6 + tier * 0.2, height: 5, life: 1.4, size: 0.9, seed: it.seed, rise: 2.5, dur: this.H - O }));
    if (tier >= 5) fx.add(F.Confetti(scene, { pos: top, t0: O + 0.05, count: tier === 6 ? 120 : 70, colors: tier === 6 ? ["#ffc93d", "#ff6ad5", "#6af0ff", "#ffffff", "#70d678"] : [rc, "#ffffff", "#ffd3d6"], seed: it.seed, radius: 6 }));
    if (tier === 6) {
      fx.add(F.Ring(scene, { pos, color: "#ffffff", t0: O + 0.16, r1: 14, life: 0.8 }));
      fx.add(F.Ring(scene, { pos, color: "#ff6ad5", t0: O + 0.3, r1: 18, life: 0.9 }));
      fx.add(F.Beam(scene, { pos: new THREE.Vector3(pos.x, crate.height * 0.6, pos.z), color: "#ff6ad5", t0: O + 0.12, height: 34, radius: 1.05, t1: this.H, pulse: 2, opacity: 0.22 }));
      fx.add(F.Sparkles(scene, { pos: new THREE.Vector3(pos.x, 0.5, pos.z), color: "#ffffff", t0: O, count: 40, radius: 6, height: 9, life: 1.8, size: 1.1, seed: it.seed + 3, rise: 4, dur: this.H - O }));
    }
    // gun + card
    const gun = buildGun(skin, this.gunLen || (n === 1 ? 5.6 : 4.3)); scene.add(gun.group); gun.group.visible = false; it.gun = gun;
    const card = buildCard(skin, { width: this.cardWidth || (compact ? 6.6 : n === 1 ? 8.4 : 6.6) }); scene.add(card.sprite); card.sprite.visible = false; it.card = card;
    // charge "leaks" (Epic+): light spikes from the seam on the last thump
    if (tier >= 4) fx.add(F.Flash(scene, { pos: new THREE.Vector3(pos.x, crate.height, pos.z), color: rc, t0: this.C + 1.5, size: 4, life: 0.35 }));
  }

  #dropPos(it, t) {
    const k = clamp((t - it.d - 0.1) / TIMING.fall);
    return new THREE.Vector3(it.pos.x, it.fallFrom * (1 - easeIn(k)), it.pos.z);
  }

  // seam colour during the charge: climbs the tiers and stops at the result
  #seamTier(it, t) {
    const final = RARITY[it.skin.rarity].order, C = this.C;
    const steps = [C + 0.35, C + 0.95, C + 1.5];
    let shown = 1;
    if (t >= steps[1]) shown = Math.min(final, 3);
    if (t >= steps[2]) shown = final;
    return shown;
  }

  shake(t) { // opener-only camera shake (studs)
    let a = 0;
    for (const it of this.items) { const k = (t - it.land) / 0.28; if (k > 0 && k < 1) a += 0.16 * (1 - k); }
    const k = (t - this.O) / 0.5; if (k > 0 && k < 1) a += (0.2 + 0.08 * this.best) * (1 - k);
    return new THREE.Vector3(Math.sin(t * 91) * a, Math.sin(t * 73 + 1) * a * 0.7, Math.sin(t * 67 + 2) * a * 0.5);
  }

  update(t, camera) {
    const { O, C, H } = this;
    for (const it of this.items) {
      const { crate, pos } = it;
      const root = crate.root, body = crate.body, lid = crate.lid;
      root.visible = t >= it.d + 0.1 && t < this.End;
      if (!root.visible) { it.gun.group.visible = false; it.card.sprite.visible = false; continue; }
      // --- drop + bounce
      let y = 0, rx = 0, rz = 0, ry = it.faceYaw, sy = 1, sxz = 1;
      if (t < it.land) {
        const p = this.#dropPos(it, t); y = p.y; const k = clamp((t - it.d - 0.1) / TIMING.fall);
        ry += it.spin * (1 - k) * 1.2; rx = it.tilt * (1 - k); rz = -it.tilt * (1 - k);
        sy = 1 + 0.12 * k; sxz = 1 - 0.05 * k; // stretch while falling
      } else {
        const dt = t - it.land;
        const sq = Math.exp(-dt * 9) * Math.cos(dt * 26); sy = 1 - 0.26 * sq; sxz = 1 + 0.16 * sq;
        const hop = dt > 0.06 && dt < 0.46 ? Math.sin((dt - 0.06) / 0.4 * Math.PI) * 1.0 : 0; y = hop;
        rz = 0.22 * Math.exp(-dt * 5) * Math.sin(dt * 14) * Math.sign(it.tilt || 1);
        ry += 0.25 * Math.exp(-dt * 4) * Math.sin(dt * 9);
      }
      // --- charge shake + thumps
      if (t >= C && t < O) {
        const k = (t - C) / (O - C), a = 0.03 + 0.11 * k * k;
        const ph = it.seed;
        pos.x; // keep pos fixed; offset only the body
        root.position.set(pos.x + Math.sin(t * 47 + ph) * a, 0, pos.z + Math.sin(t * 53 + ph * 2) * a);
        rz += Math.sin(t * 61 + ph) * a * 0.35; rx += Math.sin(t * 57 + ph) * a * 0.3;
        for (const s of [C + 0.35, C + 0.95, C + 1.5]) { const kk = (t - s) / 0.22; if (kk > 0 && kk < 1) { y += Math.sin(kk * Math.PI) * 0.45; sy *= 1 + 0.08 * Math.sin(kk * Math.PI * 2); } }
      } else root.position.set(pos.x, 0, pos.z);
      // --- after open: little recoil, then melt at the end
      if (t >= O) { const dt = t - O; sy *= 1 - 0.2 * Math.exp(-dt * 10) * Math.cos(dt * 30); sxz *= 1 + 0.1 * Math.exp(-dt * 10) * Math.cos(dt * 30); }
      let melt = 0;
      if (this.collect && t >= H + 0.2) { melt = clamp((t - H - 0.2) / 0.6); sy *= 1 - easeIn(melt); sxz *= 1 + 0.25 * melt; }
      root.position.y = y; root.rotation.set(rx, ry, rz); root.scale.set(sxz, sy, sxz);
      // --- seam glow
      const tierShown = this.#seamTier(it, t);
      if (t >= C - 0.2 && t < O + 0.2) {
        const k = clamp((t - C + 0.2) / (O - C + 0.2));
        const col = RARITY[RARITY_ORDER[tierShown - 1]].color;
        crate.seamMat.color.set(col); crate.seamMat.opacity = 0.35 + 0.65 * k * (0.75 + 0.25 * Math.sin(t * 22));
        it.glow.visible = true; it.glow.material.color.set(col);
        let thump = 0; for (const s0 of [C + 0.35, C + 0.95, C + 1.5]) { const kk = (t - s0) / 0.3; if (kk > 0 && kk < 1) thump = Math.max(thump, 1 - kk); }
        it.glow.material.opacity = clamp(0.25 + 0.55 * k + 0.4 * thump);
        it.glow.scale.setScalar(crate.size * (1.6 + 0.8 * k + 0.8 * thump));
        it.glow.position.set(root.position.x, root.position.y + crate.height * sy, root.position.z);
      } else { crate.seamMat.opacity = 0; it.glow.visible = false; }
      for (const m of crate.glowMats) m.color.offsetHSL(0, 0, 0); // neon stays lit
      // --- lid
      if (t < O) { lid.position.set(0, crate.height + 0.2, 0); lid.rotation.set(0, 0, 0); lid.visible = true; it.inner.visible = false; }
      else {
        it.inner.visible = melt < 0.95;
        const dt = t - O, h0 = crate.height + 0.2, vy = 15, g = 38;
        const tLand = (vy + Math.sqrt(vy * vy + 2 * g * (h0 - 0.25))) / g;
        const local = new THREE.Vector3();
        const dirL = it.lidDir.clone().applyAxisAngle(new THREE.Vector3(0, 1, 0), -ry);
        if (dt < tLand) {
          local.set(dirL.x * 4.2 * dt, h0 + vy * dt - 0.5 * g * dt * dt, dirL.z * 4.2 * dt);
          lid.rotation.set(it.lidSpin * dt, 0, it.lidSpin * 0.4 * dt);
        } else {
          const bounce = Math.max(0, Math.sin((dt - tLand) / 0.25 * Math.PI)) * 0.5 * Math.exp(-(dt - tLand) * 4);
          local.set(dirL.x * 4.2 * tLand + dirL.x * 1.2 * (1 - Math.exp(-(dt - tLand) * 5)), 0.25 + bounce, dirL.z * 4.2 * tLand + dirL.z * 1.2 * (1 - Math.exp(-(dt - tLand) * 5)));
          lid.rotation.set(Math.PI, 0, 0.0);
        }
        // the lid is a child of the crate root; undo the crate's squash for it
        lid.position.copy(local); lid.scale.set(1 / sxz, 1 / Math.max(0.05, sy), 1 / sxz);
        lid.visible = melt < 0.9;
        lid.traverse((o) => { if (o.material) { o.material.transparent = true; o.material.opacity = 1 - melt; } });
      }
      // --- gun + card
      const R = O + 0.08, gun = it.gun.group, card = it.card.sprite;
      if (t >= R && t < this.End) {
        const k = clamp((t - R) / 0.55), top = crate.height + 2.7;
        let gp = new THREE.Vector3(pos.x, lerp(crate.height - 0.6, top, backOut(k, 1.5)) + (k >= 1 ? Math.sin((t - R) * 2.4) * 0.18 : 0), pos.z);
        let s = lerp(0.25, 1, easeOut(k));
        const camYaw = camera ? Math.atan2(camera.position.x - pos.x, camera.position.z - pos.z) : it.faceYaw;
        let yawG = camYaw + 4 * Math.PI * (1 - easeOut(clamp((t - R) / 1.15))) + Math.sin((t - R) * 1.3) * 0.35;
        if (this.collect && t >= H) { // fly to the opener and shrink
          const kk = easeIn(clamp((t - H) / 0.5));
          const to = this.origin.clone().add(new THREE.Vector3(0, 3.4, 0));
          const mid = gp.clone().lerp(to, 0.5).add(new THREE.Vector3(0, 3, 0));
          const a = gp.clone().lerp(mid, kk), b = mid.clone().lerp(to, kk); gp = a.lerp(b, kk);
          s *= 1 - 0.85 * kk; yawG += kk * 6;
          gun.visible = kk < 1;
        } else gun.visible = true;
        gun.position.copy(gp); gun.rotation.set(0, yawG, Math.sin((t - R) * 1.7) * 0.06); gun.scale.setScalar(s);
        it.gun.update(t);
        // card
        const kc = clamp((t - R - 0.22) / 0.4), fade = this.collect ? 1 - clamp((t - H) / 0.3) : 1;
        card.visible = kc > 0 && fade > 0 && RARITY[it.skin.rarity].order >= this.cardMinTier;
        const base = card.userData.base;
        const cs = base * backOut(kc, 2.2);
        card.scale.set(cs, cs * it.card.aspect, 1);
        card.position.set(pos.x, top + it.gun.height * 0.5 + 1.9 + (k >= 1 ? Math.sin((t - R) * 2.4) * 0.18 : 0), pos.z);
        card.material.opacity = fade;
        it.card.update(t);
      } else { gun.visible = false; card.visible = false; }
    }
  }
}
