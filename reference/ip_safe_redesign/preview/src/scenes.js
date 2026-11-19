// The eight redesign clips. Each: build(L, R) once, update(t, L, R, s) every frame (pure function of t).
import * as THREE from "three";
import {
  LIME, MAGENTA, RED, PANE_W, PANE_H, clamp, lerp, smooth, easeOut, rng, travel, speedAt,
  burst, spray, splat, paintArea, makeAvatar, makeSquid, makeMound, makeBlob, ring, disc, hudBar, hudTag, hudAt, hudArc,
} from "./lib.js";

const V = (x, y, z) => new THREE.Vector3(x, y, z);
const STUDS = 24 / 5.4; // preview units/s -> studs/s (run 5.4 u/s = 24 studs/s)
const CHASE = V(-3.6, 3.3, 8.6), LOOK = V(2.4, 0.9, 0);
const PLAYER = { shirt: 0x3b82f6, accent: LIME };
const MATE = { shirt: 0x14b8a6, accent: LIME };
const ENEMY = { shirt: 0x7c3aed, accent: MAGENTA, pants: 0x3a2350 };

function props(p, x0, x1, seed = 5) { // background crates and pillars for parallax
  const r = rng(seed);
  for (let x = x0; x < x1; x += 4 + r() * 3) {
    const h = 0.8 + r() * 2.6, w = 1 + r() * 1.6;
    p.box(x, 0, -5.5 - r() * 3, w, h, 1 + r(), [0xe9edf3, 0xdfe5ee, 0xcfd8e4, 0xf3f5f8][Math.floor(r() * 4)]);
  }
}
function scatter(p, x0, x1, seed, colors = [LIME, MAGENTA], density = 0.5, z = 2.4) {
  const r = rng(seed); const out = [];
  for (let x = x0; x < x1; x += 1 / density * (0.5 + r())) out.push(splat(p, x, 0, (r() - 0.5) * 2 * z, 0.4 + r() * 0.6, colors[Math.floor(r() * colors.length)], { seed: seed * 50 + out.length, rot: r() * 6.28 }));
  return out;
}
function speedHud(p, v, label = "SPEED") { hudBar(p, "spd", 18, 18, label, v * STUDS, 50, v * STUDS > 30 ? "#b8fa02" : v * STUDS > 14 ? "#ffd23f" : "#ff4d6d", `${Math.round(v * STUDS)} studs/s`); }
function shotBall(p, t, te, from, to, dur, color, size = 0.13, arc = 0.6) {
  const k = (t - te) / dur; if (k < 0 || k > 1) return k > 1;
  const x = lerp(from.x, to.x, k), z = lerp(from.z, to.z, k), y = lerp(from.y, to.y, k) + Math.sin(Math.PI * k) * arc;
  p.particles.add(x, y, z, size, color, 1.8, V(to.x - from.x, to.y - from.y, to.z - from.z));
  return false;
}
function arcY(tau, T, h0, h1, apex) { // a parabola from h0 to h1 over T with the given apex above the higher end
  const k = clamp(tau / T, 0, 1); const top = Math.max(h0, h1) + apex;
  return k < 0.5 ? lerp(h0, top, 1 - Math.pow(1 - k * 2, 2)) : lerp(top, h1, Math.pow((k - 0.5) * 2, 2));
}

export const SCENES = {
  // ---------------------------------------------------------------- 1 squid -> Ink Surge
  squid: {
    n: 1, title: "Squid → Ink Surge slide", tag: "D1 · recommended", dur: 9,
    left: { label: "TODAY", c: "#ff4d6d", t: "#fff" }, right: { label: "REDESIGN", c: "#b8fa02", t: "#15131d" },
    beatsL: [[0, 1, "Hold Shift: turn into a squid"], [1, 3.1, "Fast only on your own ink (47 studs/s)"], [3.1, 5.4, "Off your ink: slow (12 studs/s)"], [5.4, 9, "Enemy ink: slowed to 8 studs/s + 40 damage/s"]],
    beatsR: [[0, 1, "Hold Shift: Ink Surge slide"], [1, 3.4, "Same speed on any surface; paint doesn't matter"], [3.4, 5.4, "Slide-jump keeps your speed"], [5.4, 9, "Stamina, not ink colour, limits it"]],
    foot: "Clears US 10,500,492 · 11,471,767 · 11,771,986: movement and form tied to the colour under you",
    build(L, R) {
      const s = {};
      L.ground(220, 60, 30); props(L, -14, 60, 3);
      paintArea(L, -2, 20, -2.4, 2.4, LIME, 11, 1.5); paintArea(L, 26, 40, -2.4, 2.4, MAGENTA, 12, 1.5);
      s.kid = makeAvatar(L, PLAYER); s.squid = makeSquid(L); s.mound = makeMound(L);
      s.segL = [{ t0: 0, t1: 1, v0: 5.4, v1: 5.4 }, { t0: 1, t1: 1.25, v0: 5.4, v1: 10.5 }, { t0: 1.25, t1: 3.1, v0: 10.5, v1: 10.5 }, { t0: 3.1, t1: 3.35, v0: 10.5, v1: 2.6 }, { t0: 3.35, t1: 5.4, v0: 2.6, v1: 2.6 }, { t0: 5.4, t1: 5.6, v0: 2.6, v1: 1.7 }, { t0: 5.6, t1: 9.1, v0: 1.7, v1: 1.7 }];
      R.ground(220, 60, 30); props(R, -14, 70, 3);
      scatter(R, 0, 16, 21, [LIME], 0.9); scatter(R, 26, 46, 22, [MAGENTA], 0.9); scatter(R, 16, 60, 23, [LIME, MAGENTA], 0.35);
      R.box(18.6, 0, 0, 1.0, 0.9, 2.2, 0xd8c39a);
      s.av = makeAvatar(R, PLAYER);
      s.segR = [{ t0: 0, t1: 1, v0: 5.4, v1: 5.4 }, { t0: 1, t1: 1.8, v0: 9, v1: 7.2 }, { t0: 1.8, t1: 4.0, v0: 7.2, v1: 7.2 }, { t0: 4.0, t1: 4.3, v0: 7.2, v1: 5.4 }, { t0: 4.3, t1: 5.4, v0: 5.4, v1: 5.4 }, { t0: 5.4, t1: 6.2, v0: 9, v1: 7.2 }, { t0: 6.2, t1: 7.4, v0: 7.2, v1: 7.2 }, { t0: 7.4, t1: 7.7, v0: 7.2, v1: 5.4 }, { t0: 7.7, t1: 9.1, v0: 5.4, v1: 5.4 }];
      return s;
    },
    update(t, L, R, s) {
      // LEFT
      const x = -7 + travel(s.segL, t), v = speedAt(s.segL, t);
      const kid = t < 1;
      s.kid.visible(kid); s.kid.pos(x, 0, 0); s.kid.face(1, 0); s.kid.pose({ run: 1, phase: x * 2.4 });
      burst(L, t, 1.0, V(x, 0.8, 0), { n: 40, seed: 3, speed: 3.5, up: 4.5, color: LIME, size: 0.14 });
      const onOwn = x < 20, onEnemy = x > 26.2;
      s.squid.visible(!kid && !onOwn); s.mound.visible = !kid && onOwn;
      s.squid.face(1, 0); s.squid.wiggle(t, onOwn ? 1 : 0.5);
      s.squid.pos(x, onOwn ? -0.4 : Math.abs(Math.sin(t * 8)) * 0.28, 0);
      s.mound.position.set(x, 0.0, 0); s.mound.rotation.y = Math.PI / 2;
      if (!kid) spray(L, t, 1.0, 3.1, (te) => V(-7 + travel(s.segL, te) - 0.6, 0.05, 0), { color: LIME, n: 4, up: 2.6, speed: 1.6, seed: 9 });
      s.squid.mat.emissive.set(onEnemy ? 0xff2040 : LIME); s.squid.mat.emissiveIntensity = onEnemy ? 0.35 + 0.35 * Math.max(0, Math.sin(t * 18)) : 0.12;
      L.follow(V(x, 0, 0), CHASE, LOOK);
      speedHud(L, v);
      hudTag(L, "surf", 18, 92, kid ? "" : onOwn ? "ON YOUR INK" : onEnemy ? "ENEMY INK" : "DRY GROUND", onOwn ? "#b8fa02" : onEnemy ? "#fa02de" : "#e8e4f6", onEnemy ? "#fff" : "#15131d");
      const tE = 5.4, hp = 200 - Math.min(80, Math.max(0, t - tE) * 40);
      hudBar(L, "hp", 612, 18, "HEALTH", hp, 200, hp < 200 ? "#ff4d6d" : "#7ee081", `${Math.round(hp)}`);
      for (let k = 0; k < 4; k++) { const te = tE + 0.25 + k * 0.5; const a = t - te; const e = L.el("d" + k, "hpin dmg", "−20"); if (a >= 0 && a < 0.9) { const p = L.project(V(x, 1.4 + a * 1.4, 0)); e.style.left = p.x + 30 + "px"; e.style.top = p.y + "px"; e.style.opacity = 1 - a / 0.9; } else e.style.opacity = 0; }
      // RIGHT
      const xr = -7 + travel(s.segR, t), vr = speedAt(s.segR, t);
      const slideW = (a, b) => smooth(a, a + 0.12, t) * (1 - smooth(b - 0.08, b, t));
      const sl = Math.max(slideW(1, 3.4), slideW(5.4, 7.4));
      const air = t >= 3.4 && t < 4.0, tau = t - 3.4, yR = air ? 7.8 * tau - 13 * tau * tau : 0;
      s.av.pos(xr, Math.max(0, yR), 0); s.av.face(1, 0);
      s.av.pose({ run: 1, phase: xr * 2.4, slide: sl, air: air ? 1 : 0, aim: 0 });
      for (const [a, b, sd] of [[1, 3.4, 31], [5.4, 7.4, 32]]) spray(R, t, a, b, (te) => V(-7 + travel(s.segR, te) + 0.5, 0.08, 0), { color: LIME, n: 4, up: 2.2, speed: 2.4, seed: sd, dir: () => V(0.55, 0.2, 0) });
      R.follow(V(xr, 0, 0), CHASE, LOOK);
      speedHud(R, vr);
      const overEnemy = xr > 26 && xr < 46;
      hudTag(R, "surf", 18, 92, overEnemy ? "ENEMY PAINT: SAME SPEED" : "ANY SURFACE", overEnemy ? "#fa02de" : "#e8e4f6", overEnemy ? "#fff" : "#15131d");
      let st = 100;
      if (t >= 1) st = 100 - 30 * (Math.min(t, 3.4) - 1);
      if (t >= 4.0) st = 28 + 35 * (Math.min(t, 5.4) - 4.0);
      if (t >= 5.4) st = 77 - 30 * (Math.min(t, 7.4) - 5.4);
      if (t >= 8.0) st = 17 + 35 * (t - 8.0);
      hudArc(R, "st", 408, 330, st / 100, `SURGE ${Math.round(st)}`, st < 25 ? "#ff4d6d" : "#b8fa02");
    },
  },

  // ---------------------------------------------------------------- 2 option A vs option B
  options: {
    n: 2, title: "The two choices for D1: Ink Surge or Goo Form", tag: "D1 · pick one", dur: 8,
    left: { label: "OPTION A · INK SURGE", c: "#b8fa02", t: "#15131d" }, right: { label: "OPTION B · GOO FORM", c: "#ffb020", t: "#15131d" },
    beatsL: [[0, 0.6, "Stay your Roblox avatar"], [0.6, 2.4, "Slide anywhere"], [2.4, 4.4, "Wall-run any wall, jump off"], [4.4, 8, "Mantle ledges, slide again"]],
    beatsR: [[0, 0.6, "Hold Shift: become a goo blob"], [0.6, 2.9, "Same speed on every surface and colour"], [2.9, 4.7, "Climbs any wall for up to 1.5 s"], [4.7, 8, "Always visible; no squid features"]],
    foot: "A is furthest from the patents. B still has a form-change button: ask counsel about US 11,771,986 before choosing it",
    build(L, R) {
      const s = {};
      L.ground(200, 60, 20); props(L, -12, 50, 8);
      scatter(L, -2, 44, 41, [LIME, MAGENTA], 0.45);
      L.box(13.5, 0, -2.75, 8, 3.2, 0.6, 0xdde3ec); // wall for the wall-run (x 9.5..17.5)
      L.box(34, 0, 0, 20, 1.8, 6, 0xe4e9f0); // ledge platform x 24..44
      s.a = makeAvatar(L, PLAYER);
      s.segA = [{ t0: 0, t1: 0.6, v0: 5.4, v1: 5.4 }, { t0: 0.6, t1: 1.4, v0: 9, v1: 7.2 }, { t0: 1.4, t1: 2.2, v0: 7.2, v1: 7.2 }, { t0: 2.2, t1: 2.4, v0: 7.2, v1: 6.4 }, { t0: 2.4, t1: 4.0, v0: 6.4, v1: 6.4 }, { t0: 4.0, t1: 4.45, v0: 5.4, v1: 5.4 }, { t0: 4.45, t1: 5.0, v0: 1.8, v1: 1.8 }, { t0: 5.0, t1: 6.2, v0: 5.4, v1: 5.4 }, { t0: 6.2, t1: 7.0, v0: 9, v1: 7.2 }, { t0: 7.0, t1: 8.1, v0: 5.4, v1: 5.4 }];
      R.ground(200, 60, 20); props(R, -12, 50, 9);
      scatter(R, -2, 12, 42, [LIME, MAGENTA], 0.7);
      R.box(18.5, 0, 0, 11, 4.2, 7, 0xdfe5ee); // raised block, front face at x = 13
      s.b = makeBlob(R); s.k = makeAvatar(R, PLAYER);
      return s;
    },
    update(t, L, R, s) {
      // A
      const x = -6 + travel(s.segA, t);
      const slideW = (a, b) => smooth(a, a + 0.12, t) * (1 - smooth(b - 0.08, b, t));
      const sl = Math.max(slideW(0.6, 2.2), slideW(6.2, 7.0));
      let y = 0, z = 0, roll = 0, air = 0, mantle = 0;
      if (t >= 2.2 && t < 2.4) z = lerp(0, -1.75, (t - 2.2) / 0.2);
      if (t >= 2.4 && t < 3.4) { z = -1.75; y = 0.5 + Math.sin(Math.PI * (t - 2.4)) * 0.8; roll = 0.7; }
      if (t >= 3.4 && t < 4.0) { const k = (t - 3.4) / 0.6; z = lerp(-1.75, 0, k); y = arcY(t - 3.4, 0.6, 0.5, 0, 0.8); air = 1; roll = lerp(0.7, 0, k); }
      if (t >= 4.45 && t < 5.0) { const k = (t - 4.45) / 0.55; y = easeOut(k) * 1.8; mantle = 1 - k; }
      if (t >= 5.0) y = 1.8;
      s.a.pos(x, y, z); s.a.face(1, 0); s.a.pose({ run: t < 4.45 || t > 5 ? 1 : 0.2, phase: x * 2.4, slide: sl, air, roll, mantle, crouch: mantle * 0.6 });
      spray(L, t, 0.6, 2.2, (te) => V(-6 + travel(s.segA, te) + 0.5, 0.08, 0), { color: LIME, seed: 51, dir: () => V(0.55, 0.2, 0) });
      spray(L, t, 6.2, 7.0, (te) => V(-6 + travel(s.segA, te) + 0.5, 1.88, 0), { color: LIME, seed: 52, dir: () => V(0.55, 0.2, 0) });
      L.follow(V(x, y * 0.6, 0), V(-3.8, 3.6, 9.2), V(2.4, 0.9, 0));
      let st = 100; if (t >= 0.6) st = 100 - 30 * (Math.min(t, 2.2) - 0.6); if (t >= 2.8) st = 52 + 35 * (Math.min(t, 6.2) - 2.8); st = Math.min(st, 100); if (t >= 6.2) st = 100 - 30 * (Math.min(t, 7.0) - 6.2);
      hudArc(L, "st", 408, 330, st / 100, `SURGE ${Math.round(st)}`, "#b8fa02");
      hudTag(L, "f", 18, 18, "ALWAYS YOUR AVATAR", "#e8e4f6");
      // B
      const xb = t < 0.6 ? -6 + 5.4 * t : t < 2.9 ? -2.76 + 6.5 * (t - 0.6) : t < 4.3 ? 12.2 : t < 4.7 ? lerp(12.2, 13.9, (t - 4.3) / 0.4) : t < 6.2 ? 13.9 + 6.5 * (t - 4.7) : 23.65;
      const yb = t < 2.9 ? 0 : t < 4.3 ? Math.min(4.2, (t - 2.9) * 3.1) : t < 4.7 ? arcY(t - 4.3, 0.4, 4.2, 4.2, 0.6) : 4.2;
      const goo = t >= 0.6 && t < 6.3;
      s.k.visible(!goo); s.b.visible(goo);
      s.k.pos(t < 0.6 ? xb : 23.65, t < 0.6 ? 0 : 4.2, 0); s.k.face(1, 0); s.k.pose({ run: t < 0.6 ? 1 : 0, phase: xb * 2.4, aim: t > 6.6 ? 1 : 0 });
      s.b.pos(xb, yb, 0); s.b.face(1, 0); s.b.squish(t, 1, t >= 2.9 && t < 4.3 ? 1 : 0);
      if (t >= 2.9 && t < 4.3) s.b.root.position.x = 12.45 - 0.5;
      burst(R, t, 0.6, V(-2.76, 0.8, 0), { n: 40, seed: 61, speed: 3.5, up: 4.5, color: LIME, size: 0.14 });
      burst(R, t, 6.3, V(23.65, 5.0, 0), { n: 40, seed: 62, speed: 3.5, up: 4.5, color: LIME, size: 0.14, floor: 4.2 });
      if (goo) spray(R, t, 0.6, 6.2, (te) => V(te < 2.9 ? -2.76 + 6.5 * (te - 0.6) - 0.5 : 12.2, te < 2.9 ? 0.06 : Math.min(4.2, (te - 2.9) * 3.1), 0), { color: LIME, seed: 63, n: 2, up: 1.6, speed: 1.2 });
      R.follow(V(xb, yb * 0.75, 0), V(-4.2, 3.8, 9.6), V(2.2, 1.1, 0));
      const climb = t < 2.9 ? 0 : Math.min(1.4, t - 2.9);
      hudBar(R, "cl", 18, 18, "CLIMB (max 1.5 s)", 1.5 - climb, 1.5, "#ffb020", `${(1.5 - climb).toFixed(1)} s`);
      hudTag(R, "f", 18, 92, goo ? "GOO FORM: VISIBLE" : "", "#ffb020");
    },
  },

  // ---------------------------------------------------------------- 3 wall-swim -> wall-run + mantle
  wall: {
    n: 3, title: "Wall-swim → wall-run + mantle", tag: "D2 · recommended", dur: 8,
    left: { label: "TODAY", c: "#ff4d6d", t: "#fff" }, right: { label: "REDESIGN", c: "#b8fa02", t: "#15131d" },
    beatsL: [[0, 2, "Swim to the wall through your ink"], [2, 3.8, "Climb only where the wall is painted"], [3.8, 6, "Unpainted? Shoot it first"], [6, 8, "Then climb it"]],
    beatsR: [[0, 1.2, "Run at any wall"], [1.2, 2.2, "Wall-run up to 1 s; no paint needed"], [2.2, 3.1, "Jump off to keep moving"], [3.1, 8, "Mantle ledges up to 6 studs"]],
    foot: "Clears US 10,500,492 · 11,471,767 (climbing tied to your colour). No charged surge up walls (US 11,771,991 · 12,186,666)",
    build(L, R) {
      const s = {};
      L.ground(120, 60, 6); props(L, -12, 30, 12);
      L.box(12, 0, 0, 1, 6, 7, 0xdfe5ee);
      paintArea(L, -2, 11.4, -2.2, 2.2, LIME, 71, 1.5);
      const r = rng(72);
      for (let i = 0; i < 8; i++) splat(L, 11.48, 0.4 + i * 0.4, (r() - 0.5) * 1.2, 0.6 + r() * 0.3, LIME, { normal: V(-1, 0, 0), seed: 700 + i, rot: r() * 6 });
      s.later = [];
      for (let i = 0; i < 7; i++) { const m = splat(L, 11.47, 3.7 + i * 0.36, (r() - 0.5) * 1.1, 0.6 + r() * 0.3, LIME, { normal: V(-1, 0, 0), seed: 720 + i, rot: r() * 6 }); m.visible = false; s.later.push({ m, t: 4.45 + i * 0.22, y: 3.7 + i * 0.36, z: m.position.z }); }
      s.kid = makeAvatar(L, PLAYER); s.squid = makeSquid(L); s.mound = makeMound(L);
      R.ground(120, 60, 10); props(R, -12, 50, 13);
      R.box(7.5, 0, -2.75, 9, 3.4, 0.6, 0xdde3ec); // x 3..12 side wall, unpainted
      R.box(28, 0, 0, 25, 2.6, 7, 0xe4e9f0); // ledge front face at x 15.5
      s.av = makeAvatar(R, PLAYER);
      return s;
    },
    update(t, L, R, s) {
      // LEFT
      let x, y = 0, form = "kid";
      if (t < 0.8) { x = -6 + 5.4 * t; }
      else if (t < 2.0) { x = -1.68 + 10.5 * (t - 0.8); form = "swim"; }
      else if (t < 2.9) { x = 11.0; y = (t - 2.0) * 3.78; form = "wall"; }
      else if (t < 3.0) { x = 11.0; y = 3.4; form = "wall"; }
      else if (t < 3.6) { x = lerp(11.0, 10.2, (t - 3.0) / 0.6); y = Math.max(0, 3.4 - 9.4 * (t - 3.0) * (t - 3.0) * 1.6); form = "fall"; }
      else if (t < 6.0) { x = 9.6; form = "kid"; }
      else if (t < 6.2) { x = lerp(9.6, 11.0, (t - 6.0) / 0.2); form = "swim"; }
      else if (t < 7.6) { x = 11.0; y = (t - 6.2) * 4.3; form = "wall"; }
      else { x = lerp(11.0, 12.1, (t - 7.6) / 0.4); y = arcY(t - 7.6, 0.4, 6.0, 6.0, 0.7); form = "fall"; }
      s.kid.visible(form === "kid"); s.kid.pos(x, 0, 0); s.kid.face(1, 0);
      s.kid.pose({ run: t < 0.8 ? 1 : 0, phase: x * 2.4, aim: t >= 4.0 && t < 6.0 ? 1 : 0 });
      if (t >= 4.0 && t < 6.0) s.kid.armR.rotation.x = -1.45 - 0.5;
      s.mound.visible = form === "swim" || form === "wall";
      s.squid.visible(form === "fall");
      if (form === "wall") { s.mound.position.set(11.45, y + 0.3, 0); s.mound.quaternion.setFromEuler(new THREE.Euler(0, 0, Math.PI / 2)); }
      else { s.mound.position.set(x, 0, 0); s.mound.quaternion.setFromEuler(new THREE.Euler(0, Math.PI / 2, 0)); }
      s.squid.pos(x, y, 0); s.squid.face(1, 0); s.squid.root.rotation.x = -0.6; s.squid.wiggle(t);
      burst(L, t, 0.8, V(-1.68, 0.8, 0), { n: 36, seed: 81, color: LIME });
      burst(L, t, 3.6, V(9.6, 0.8, 0), { n: 30, seed: 82, color: LIME });
      burst(L, t, 6.0, V(9.8, 0.8, 0), { n: 30, seed: 83, color: LIME });
      if (form === "wall") spray(L, t, 2.0, 7.6, (te) => V(11.2, (te < 2.9 ? (te - 2.0) * 3.78 : te < 6.2 ? 3.4 : (te - 6.2) * 4.3) - 0.3, 0), { color: LIME, seed: 84, n: 2, up: 0.5, speed: 1.4 });
      if (form === "swim") spray(L, t, 0.8, 6.2, (te) => V(te < 2 ? -1.68 + 10.5 * (te - 0.8) - 0.6 : 10.4, 0.05, 0), { color: LIME, seed: 85 });
      for (let i = 0; i < 7; i++) { const sh = s.later[i]; shotBall(L, t, sh.t - 0.2, V(10.0, 1.35, 0.25), V(11.4, sh.y, sh.z), 0.2, LIME, 0.12, 0.2); sh.m.visible = t >= sh.t; }
      const cx = Math.min(x, 7.5);
      L.fixed(V(cx - 5.5, 4.2, 12.5), V(cx + 3.2, 2.6, 0), V(cx + 2, 0, 0));
      const climbing = form === "wall";
      hudTag(L, "w", 18, 18, climbing ? "CLIMBING: PAINTED WALL" : form === "fall" && t < 4 ? "NO PAINT: FALL OFF" : t >= 4 && t < 6 ? "PAINT THE WALL FIRST" : "", climbing ? "#b8fa02" : "#ff4d6d", climbing ? "#15131d" : "#fff");
      hudBar(L, "ink", 612, 18, "INK", t < 4 ? 100 : t < 6 ? 100 - (t - 4) * 30 : 40, 100, "#b8fa02", "");
      // RIGHT
      let xr, yr = 0, zr = 0, roll = 0, air = 0, mantle = 0;
      if (t < 1.2) { xr = -3 + 5.4 * t; zr = -1.55 * smooth(0.6, 1.2, t); }
      else if (t < 2.2) { xr = 3.48 + 6.2 * (t - 1.2); zr = -1.55; yr = 0.45 + Math.sin(Math.PI * (t - 1.2)) * 0.9; roll = 0.62; }
      else if (t < 2.8) { const k = (t - 2.2) / 0.6; xr = 9.68 + 6.2 * (t - 2.2) * 0.75; zr = lerp(-1.55, 0, k); yr = arcY(t - 2.2, 0.6, 0.45, 0, 0.8); air = 1; roll = lerp(0.62, 0, k); }
      else if (t < 3.15) { xr = 12.47 + 5.4 * (t - 2.8); }
      else if (t < 3.8) { const k = (t - 3.15) / 0.65; xr = lerp(14.36, 16.2, easeOut(k)); yr = easeOut(k) * 2.6; mantle = 1 - k; }
      else { xr = 16.2 + 5.4 * (t - 3.8); yr = 2.6; }
      s.av.pos(xr, yr, zr); s.av.face(1, 0);
      s.av.pose({ run: t < 3.15 || t >= 3.8 ? 1 : 0.2, phase: xr * 2.4, air, roll, mantle, crouch: mantle * 0.6 });
      R.follow(V(xr, yr * 0.6, 0), V(-4, 3.7, 9.6), V(2.4, 1.0, 0));
      hudTag(R, "w", 18, 18, t >= 1.2 && t < 2.2 ? "WALL-RUN: ANY WALL" : t >= 3.15 && t < 3.8 ? "MANTLE" : "", "#b8fa02");
      const wr = t < 1.2 ? 1 : t < 2.2 ? 1 - (t - 1.2) : t < 3.2 ? 0 : 1;
      hudBar(R, "wr", 612, 18, "WALL-RUN", wr, 1, "#b8fa02", `${wr.toFixed(1)} s`);
    },
  },

  // ---------------------------------------------------------------- 4 Super Jump -> launch pads
  respawn: {
    n: 4, title: "Super Jump → base respawn + launch pads", tag: "D6 · recommended", dur: 9,
    left: { label: "TODAY", c: "#ff4d6d", t: "#fff" }, right: { label: "REDESIGN", c: "#b8fa02", t: "#15131d" },
    beatsL: [[0, 1, "Splatted"], [1, 3.9, "Overhead map: pick a teammate"], [3.9, 6.6, "Super Jump there; a landing ring shows"], [6.6, 9, "You land next to them"]],
    beatsR: [[0, 1, "Splatted"], [1, 3, "Short timer, no map pick"], [3, 3.9, "Respawn at your base"], [3.9, 9, "Launch pads fling you back to the fight"]],
    foot: "Clears US 12,053,698 · 12,370,446 (pick where to land after a splat) and the 3D-map family. Launch pads are standard in shooters (Quake, Halo)",
    build(L, R) {
      const s = {};
      for (const [p, today] of [[L, true], [R, false]]) {
        p.ground(90, 50, 0);
        p.box(-1, 0, -6, 4, 2.2, 3); p.box(6, 0, 5.5, 3, 1.6, 4); p.box(10, 0, -5, 3, 3, 3); p.box(-8, 0, 5, 3, 1.4, 3); p.box(2, 0, 0.8, 1.2, 1.1, 5, 0xd8c39a);
        disc(p, 2.4, LIME, 0.45).position.set(-17, 0.03, 0); ring(p, 2.4, LIME, 0.2).position.set(-17, 0.04, 0);
        disc(p, 2.4, MAGENTA, 0.45).position.set(17, 0.03, 0); ring(p, 2.4, MAGENTA, 0.2).position.set(17, 0.04, 0);
        if (today) { paintArea(p, -19, 0, -7, 7, LIME, 91, 0.9); paintArea(p, 4, 19, -7, 7, MAGENTA, 92, 0.9); }
        else { scatter(p, -12, 12, 93, [LIME, MAGENTA], 0.5, 6); }
        const m1 = makeAvatar(p, MATE); m1.pos(8, 0, -2.2); m1.face(1, 0.2); m1.pose({ aim: 1 });
        const m2 = makeAvatar(p, { shirt: 0xf97316, accent: LIME }); m2.pos(-4, 0, 3.4); m2.face(1, -0.3); m2.pose({ aim: 1 });
        const e1 = makeAvatar(p, ENEMY); e1.pos(13, 0, 1.0); e1.face(-1, -0.1); e1.pose({ aim: 1 });
        p.userData = { m1, m2, e1, me: makeAvatar(p, PLAYER) };
      }
      s.squid = makeSquid(L); s.ringL = ring(L, 1.6, LIME, 0.22); s.ringL.position.set(6.6, 0.06, -2.2);
      s.pad = disc(R, 1.3, 0x22d3ee, 0.75); s.pad.position.set(-12, 0.05, 0); s.padRing = ring(R, 1.5, 0x22d3ee, 0.18); s.padRing.position.set(-12, 0.06, 0);
      for (let i = 0; i < 3; i++) { const c = new THREE.Mesh(new THREE.ConeGeometry(0.35, 0.5, 3), new THREE.MeshBasicMaterial({ color: 0xffffff })); c.rotation.z = -Math.PI / 2; c.position.set(-12.5 + i * 0.5, 0.1, 0); c.scale.set(1, 1, 0.1); R.scene.add(c); }
      return s;
    },
    update(t, L, R, s) {
      for (const [p, today] of [[L, true], [R, false]]) {
        const { me, e1 } = p.userData;
        const dead = t >= 0.6;
        if (t < 3) { me.pos(5.2, 0, 0.5); me.face(1, 0.05); me.pose({ aim: 1 }); }
        e1.pose({ aim: 1 });
        if (t < 0.6) for (let k = 0; k < 4; k++) shotBall(p, t, k * 0.14, V(12.4, 1.35, 1.0), V(5.4, 1.2, 0.5), 0.2, MAGENTA, 0.12, 0.1);
        burst(p, t, 0.6, V(5.2, 1.0, 0.5), { n: 60, seed: 101, speed: 4.5, up: 5, color: today ? MAGENTA : LIME, size: 0.16, life: 1.1 });
        if (today && t >= 0.75) { if (!s.burstSplat) s.burstSplat = splat(L, 5.2, 0, 0.5, 2.1, MAGENTA, { kind: "burst", seed: 7 }); s.burstSplat.visible = true; } else if (today && s.burstSplat) s.burstSplat.visible = false;
        if (dead && t < 3) me.visible(false);
      }
      // LEFT: overhead map, pick a teammate, Super Jump
      const { me } = L.userData;
      const up = smooth(1.0, 2.4, t) * (1 - smooth(6.2, 7.2, t));
      const chaseCam = V(5.2, 0, 0.5).add(V(-6.5, 4.2, 9.5));
      const over = V(0, 36, 13);
      const camPos = chaseCam.clone().lerp(over, up);
      const look = V(6, 0.8, 0).lerp(V(0, 0, 0), up);
      if (t >= 6.2) { const k = smooth(6.2, 7.2, t); camPos.copy(over.clone().lerp(V(6.6, 0, -2.2).add(V(-6.5, 4.6, 9.8)), k)); look.copy(V(0, 0, 0).lerp(V(8.5, 1.0, -2.2), k)); }
      L.fixed(camPos, look, V(0, 0, 0));
      const mapOn = t >= 1.8 && t < 6.4;
      const pin = (key, w, name) => { const e = hudAt(L, key, w, `<div class="pin">${name}</div>`); e.style.opacity = mapOn ? 1 : 0; return e; };
      const kelp = pin("p1", V(8, 2.4, -2.2), "Kelp"); pin("p2", V(-4, 2.4, 3.4), "Nori"); pin("p3", V(-17, 1.4, 0), "BASE");
      kelp.style.transform = `translate(-50%,-100%) scale(${t >= 3.6 && t < 4.0 ? 1.25 : 1})`;
      hudTag(L, "map", 18, 18, mapOn ? "MAP: PICK WHERE TO LAND" : "", "#e8e4f6");
      const pk = L.project(V(8, 2.4, -2.2));
      const cur = L.el("cur", "cursor"); const ck = smooth(2.4, 3.5, t);
      cur.style.left = lerp(PANE_W / 2, pk.x - 6, ck) + "px"; cur.style.top = lerp(PANE_H / 2 + 40, pk.y + 4, ck) + "px"; cur.style.opacity = t >= 2.2 && t < 4.2 ? 1 : 0;
      hudTag(L, "sj", 300, 440, t >= 3.6 && t < 6.4 ? "SUPER JUMP → KELP" : "", "#b8fa02");
      // jump: charge at base 4.0-4.6, fly 4.6-6.6
      const from = V(-17, 0, 0), to = V(6.6, 0, -2.2);
      const fly = t >= 4.6 && t < 6.6, k = (t - 4.6) / 2.0;
      s.squid.visible(t >= 4.0 && t < 6.6);
      if (t >= 4.0 && t < 4.6) { s.squid.pos(from.x, 0.2, from.z); s.squid.root.rotation.set(-Math.PI / 2, 0, 0); s.squid.wiggle(t, 1); }
      if (fly) { const px = lerp(from.x, to.x, k), pz = lerp(from.z, to.z, k), py = Math.sin(Math.PI * Math.pow(k, 0.86)) * 13; s.squid.pos(px, py, pz); s.squid.root.rotation.set(-0.4 + k * 0.8, Math.atan2(to.x - from.x, to.z - from.z), 0); s.squid.wiggle(t); }
      if (fly) spray(L, t, 4.6, 6.6, (te) => { const kk = (te - 4.6) / 2; return V(lerp(from.x, to.x, kk), Math.sin(Math.PI * Math.pow(kk, 0.86)) * 13, lerp(from.z, to.z, kk)); }, { color: LIME, seed: 111, n: 3, up: 0.3, speed: 0.8, life: 0.7 });
      s.ringL.visible = t >= 4.0 && t < 6.7; s.ringL.scale.setScalar(1 + 0.15 * Math.sin(t * 14));
      if (s.ringL.visible) hudAt(L, "rl", V(6.6, 0.2, -2.2), `<span class="htag" style="position:static;background:#ff4d6d;color:#fff">landing ring: enemies see it</span>`, "hpin", 40);
      else L.el("rl", "hpin", "").style.display = "none";
      burst(L, t, 6.6, V(6.6, 0.4, -2.2), { n: 40, seed: 112, color: LIME, speed: 4, up: 3.5 });
      me.visible(t >= 6.6); if (t >= 6.6) { me.pos(6.6, 0, -2.2 + 0.1); me.face(1, 0); me.pose({ aim: 1 }); }
      const dim = L.el("dim", "dim"); dim.style.opacity = t >= 0.6 && t < 1.2 ? 0.35 * Math.sin(Math.PI * (t - 0.6) / 0.6) : 0;
      // RIGHT: timer, base respawn, launch pad
      const rme = R.userData.me;
      const d2 = R.el("dim", "dim"); d2.style.opacity = t >= 0.8 && t < 3.0 ? 0.55 * smooth(0.8, 1.2, t) * (1 - smooth(2.7, 3.0, t)) : 0;
      const cnt = Math.ceil(3 - (t - 0.8) / 0.75);
      const big = R.el("cnt", "big", ""); big.style.top = "170px"; big.style.fontSize = "64px"; big.innerHTML = t >= 0.9 && t < 3.0 ? `Respawning in ${clamp(cnt, 1, 3)}` : "";
      let rx, ry = 0, rz = 0, air = 0;
      if (t < 3.0) { rx = -17; }
      else if (t < 3.9) { rx = -17 + (t - 3.0) / 0.9 * 5; }
      else if (t < 5.9) { const kk = (t - 3.9) / 2.0; rx = lerp(-12, 1.0, kk); ry = arcY(t - 3.9, 2.0, 0, 0, 7.5); air = 1; }
      else { rx = 1.0 + 5.0 * (t - 5.9) * smooth(5.9, 6.3, t); rz = 0; }
      if (t >= 3.0) { rme.visible(true); rme.pos(rx, ry, rz); rme.face(1, 0); rme.pose({ run: t < 3.9 || t > 6.0 ? 1 : 0, phase: rx * 2.4, air, aim: t > 7.4 ? 1 : 0 }); }
      burst(R, t, 3.0, V(-17, 1.0, 0), { n: 36, seed: 121, color: LIME, up: 5, speed: 2 });
      burst(R, t, 3.9, V(-12, 0.2, 0), { n: 30, seed: 122, color: 0x22d3ee, up: 4, speed: 2 });
      burst(R, t, 5.9, V(1.0, 0.3, 0), { n: 30, seed: 123, color: LIME, up: 3, speed: 3 });
      s.pad.scale.set(1, 1, 1); const sq = t >= 3.85 && t < 4.1 ? 1 - 0.35 * Math.sin(Math.PI * (t - 3.85) / 0.25) : 1; s.padRing.scale.setScalar(1 + 0.08 * Math.sin(t * 10)); s.pad.scale.setScalar(sq);
      if (t < 3.0) R.fixed(V(5.2, 0, 0.5).add(V(-6.5, 4.2, 9.5)), V(6, 0.8, 0), V(0, 0, 0));
      else R.follow(V(rx, ry * 0.55, rz), V(-5.2, 4.2, 10.5), V(3, 1, 0));
      if (t >= 3.0) hudAt(R, "padl", V(-12, 0.3, 0), `<span class="htag" style="position:static;background:#22d3ee;color:#15131d">launch pad</span>`, "hpin", 46);
      else R.el("padl", "hpin", "").style.display = "none";
    },
  },

  // ---------------------------------------------------------------- 5 permanent paint -> fading splats
  paint: {
    n: 5, title: "Permanent map paint → fading impact splats", tag: "D9 · recommended", dur: 9,
    left: { label: "TODAY", c: "#ff4d6d", t: "#fff" }, right: { label: "REDESIGN", c: "#b8fa02", t: "#15131d" },
    beatsL: [[0, 3.1, "Every shot paints the map, for the whole match"], [3.1, 6.9, "Each gun paints its own shape"], [6.9, 9, "A splat bursts your colour around the victim"]],
    beatsR: [[0, 3.1, "Hits leave splats that fade in about 6 s"], [3.1, 6.9, "One splat shape for every gun"], [6.9, 9, "A splat is a goo-burst effect; nothing is painted"]],
    foot: "Clears US 10,617,953 (ask counsel) · 12,048,879 · 12,397,230 · 12,482,186",
    build(L, R) {
      const s = { shots: [] };
      const r = rng(131);
      const add = (te, kind, to, size, dur = 0.2) => s.shots.push({ te, kind, to, size, dur });
      for (let i = 0; i < 20; i++) add(0.4 + i * 0.13, "round", V(1 + r() * 8, 0, (r() - 0.5) * 6), 0.42 + r() * 0.15);
      for (const te of [3.3, 4.0, 4.7]) add(te, "cluster", V(2 + r() * 6, 0, (r() - 0.5) * 5), 0.95, 0.16);
      for (const te of [5.5, 6.2]) add(te, "streak", V(4 + r() * 3, 0, (r() - 0.5) * 4), 1.5, 0.08);
      for (let i = 0; i < 3; i++) add(6.55 + i * 0.12, "round", V(7.0, 0, 0.5 + (r() - 0.5)), 0.45);
      for (const [p, today] of [[L, true], [R, false]]) {
        p.ground(80, 50, 0); p.box(-1, 0, -6.5, 3, 1.8, 2.5); p.box(10.5, 0, -5.5, 2.5, 2.6, 2.5); p.box(4, 0, 5.2, 3.5, 1.2, 2);
        const me = makeAvatar(p, PLAYER); me.pos(-8, 0, 1); me.face(1, -0.05); me.pose({ aim: 1 });
        const en = makeAvatar(p, ENEMY); en.face(-1, 0);
        const meshes = s.shots.map((sh, i) => {
          const kind = today ? sh.kind : "round", size = today ? sh.size : (sh.kind === "cluster" ? 0.8 : sh.kind === "streak" ? 0.6 : 0.45);
          const m = splat(p, sh.to.x, 0, sh.to.z, size, LIME, { kind, seed: 900 + i, rot: kind === "streak" ? 0 : r() * 6 }); m.visible = false; return m;
        });
        p.userData = { me, en, meshes, today };
        if (today) { const b = splat(p, 7.0, 0, 0.5, 2.3, LIME, { kind: "burst", seed: 77 }); b.visible = false; p.userData.burst = b; }
      }
      return s;
    },
    update(t, L, R, s) {
      for (const p of [L, R]) {
        const { me, en, meshes, today, burst: bs } = p.userData;
        const dead = t >= 6.95;
        const ez = Math.sin(t * 1.4) * 2.2;
        en.visible(!dead); en.pos(7.0, 0, ez); en.pose({ run: 0.6, phase: t * 9, aim: 1 }); en.face(-1, 0);
        const muzzle = V(-7.25, 1.35, 1.25);
        let area = 0;
        s.shots.forEach((sh, i) => {
          const hit = shotBall(p, t, sh.te, muzzle, V(sh.to.x, sh.kind === "streak" ? 1.0 : 0.05, sh.to.z), sh.dur, LIME, sh.kind === "cluster" ? 0.16 : 0.12, sh.kind === "streak" ? 0.05 : 0.5);
          const m = meshes[i]; const landed = t >= sh.te + sh.dur; m.visible = landed;
          if (landed && !today) { const age = t - sh.te - sh.dur; m.material.opacity = age < 1.5 ? 1 : clamp(1 - (age - 1.5) / 4.5, 0, 1); m.visible = m.material.opacity > 0.01; }
          if (landed) { area += m.scale.x * m.scale.x * (sh.kind === "streak" ? 0.6 : 1); burst(p, t, sh.te + sh.dur, V(sh.to.x, 0.1, sh.to.z), { n: 6, seed: 300 + i, color: LIME, speed: 1.6, up: 2, size: 0.08, life: 0.4 }); }
        });
        if (bs) { bs.visible = t >= 7.05; if (bs.visible) area += 6; }
        burst(p, t, 6.95, V(7.0, 1.0, Math.sin(6.95 * 1.4) * 2.2), { n: 70, seed: 141, speed: 5, up: 5, color: LIME, size: 0.17, life: 1.2 });
        burst(p, t, 6.95, V(7.0, 1.0, Math.sin(6.95 * 1.4) * 2.2), { n: 30, seed: 142, speed: 3, up: 6, color: MAGENTA, size: 0.13, life: 1.0 });
        me.pose({ aim: 1 });
        p.fixed(V(-4.5, 8.2, 11.5), V(1.5, 0, -0.3), V(0, 0, 0));
        if (today) hudBar(p, "turf", 612, 18, "MAP PAINTED (stays)", area, 60, "#b8fa02", `${Math.round(Math.min(area / 60, 1) * 100)}%`);
        else hudTag(p, "f", 18, 18, "SPLATS FADE · NOTHING STAYS", "#e8e4f6");
        const wpn = t < 3.2 ? "INK AK" : t < 5.3 ? "INK SHOTGUN" : "INK SNIPER";
        hudTag(p, "w", 18, today ? 18 : 64, wpn, "rgba(12,10,22,.7)", "#fff");
      }
    },
  },

  // ---------------------------------------------------------------- 6 hide + enemy ink -> Camo + Goo Mine
  hide: {
    n: 6, title: "Hiding + enemy-ink slow → Camo + Sticky Grenade", tag: "D3 · recommended", dur: 9,
    left: { label: "TODAY", c: "#ff4d6d", t: "#fff" }, right: { label: "REDESIGN", c: "#b8fa02", t: "#15131d" },
    beatsL: [[0, 4.5, "Hidden while swimming in your ink"], [4.5, 9, "Enemies on your ink: slowed + 40 damage/s"]],
    beatsR: [[0, 3.6, "Camo: 4 s of near-invisibility, anywhere"], [3.6, 4.5, "Shooting breaks it"], [4.5, 9, "Sticky Grenade: its own 3 s slow zone; paint never slows"]],
    foot: "Clears US 10,500,492 (hiding and slowing tied to your colour) · 11,471,767",
    build(L, R) {
      const s = {};
      for (const p of [L, R]) { p.ground(80, 50, 0); p.box(-2, 0, -6.5, 3, 1.6, 2.5); p.box(8, 0, -6, 2.5, 2.4, 2.5); }
      paintArea(L, -9, 8, -3.6, 3.6, LIME, 151, 1.4);
      s.mound = makeMound(L); s.enL = makeAvatar(L, ENEMY);
      scatter(R, -9, 9, 152, [LIME], 0.6, 3.2);
      s.me = makeAvatar(R, PLAYER); s.enR = makeAvatar(R, ENEMY);
      s.zone = disc(R, 2.3, LIME, 0.3); s.zone.position.set(4.6, 0.05, 0); s.zring = ring(R, 2.3, LIME, 0.16); s.zring.position.set(4.6, 0.06, 0);
      s.timer = ring(R, 0.9, 0xffffff, 0.14); s.timer.position.set(4.6, 0.07, 0);
      return s;
    },
    update(t, L, R, s) {
      // LEFT
      const a = t * 1.25; const mx = -2 + Math.cos(a) * 4.2, mz = Math.sin(a) * 2.4;
      s.mound.position.set(mx, 0, mz); s.mound.rotation.y = -a;
      spray(L, t, 0, 9, (te) => V(-2 + Math.cos(te * 1.25) * 4.2, 0.05, Math.sin(te * 1.25) * 2.4), { color: LIME, seed: 161, n: 2, up: 1.6, speed: 1.0 });
      const ev = t < 4.5 ? 0 : speedAt([{ t0: 4.5, t1: 5.0, v0: 5.4, v1: 5.4 }, { t0: 5.0, t1: 9.1, v0: 1.7, v1: 1.7 }], t);
      const ex = 11 - travel([{ t0: 4.5, t1: 5.0, v0: 5.4, v1: 5.4 }, { t0: 5.0, t1: 9.1, v0: 1.7, v1: 1.7 }], t);
      s.enL.pos(ex, 0, 1.0); s.enL.face(-1, 0); s.enL.pose({ run: t >= 4.5 ? 1 : 0, phase: ex * 2.4, aim: t < 4.5 ? 1 : 0 });
      s.enL.flash(t > 5.0 ? 0.4 + 0.4 * Math.max(0, Math.sin(t * 16)) : 0);
      L.fixed(V(0, 9.5, 13.5), V(1, 0, -0.5));
      const ret = L.el("ret", "hpin", `<div style="width:54px;height:54px;border:4px solid #ff4d6d;border-radius:50%;transform:translate(0,50%)"></div>`);
      const sweep = V(-2 + Math.cos(t * 0.9 + 1.5) * 5, 0.3, Math.sin(t * 0.7) * 2.5); const sp = L.project(sweep);
      ret.style.left = sp.x + "px"; ret.style.top = sp.y + "px"; ret.style.opacity = t < 4.5 ? 1 : 0;
      hudTag(L, "h", 18, 18, t < 4.5 ? "ENEMY VIEW: CAN'T FIND YOU" : "ENEMY ON YOUR INK", t < 4.5 ? "#e8e4f6" : "#ff4d6d", t < 4.5 ? "#15131d" : "#fff");
      if (t >= 4.5) hudBar(L, "es", 612, 18, "ENEMY SPEED", ev * STUDS, 30, ev * STUDS > 14 ? "#7ee081" : "#ff4d6d", `${Math.round(ev * STUDS)} studs/s`);
      else L.el("es", "hbar").style.opacity = 0;
      if (t >= 4.5) L.hudEls.es.style.opacity = 1;
      // RIGHT
      const camo = t >= 0.8 && t < 3.6;
      const mx2 = t < 0.8 ? -6 : t < 3.4 ? -6 + (t - 0.8) * 2.4 : 0.24;
      s.me.pos(mx2, 0, 1.2); s.me.face(1, -0.05); s.me.pose({ run: t >= 0.8 && t < 3.4 ? 0.7 : 0, phase: mx2 * 2.4, aim: t >= 3.5 ? 1 : 0 });
      s.me.opacity(camo ? 0.14 : 1); s.me.outline(camo ? 0.18 + 0.12 * Math.sin(t * 9) : 0);
      burst(R, t, 0.8, V(-6, 1.1, 1.2), { n: 30, seed: 171, color: 0xbff3ff, speed: 2.2, up: 2.5, size: 0.08 });
      burst(R, t, 3.6, V(0.24, 1.1, 1.2), { n: 40, seed: 172, color: 0xbff3ff, speed: 3.2, up: 3, size: 0.09 });
      for (let k = 0; k < 3; k++) shotBall(R, t, 3.6 + k * 0.13, V(0.95, 1.35, 1.45), V(8.5, 1.1, Math.sin((3.85 + k * 0.13) * 2.2) * 2.2), 0.25, LIME, 0.12, 0.1);
      // mine: thrown 4.5 -> lands 5.0 at (4.6, 0, 0); zone 5.0 .. 8.0
      shotBall(R, t, 4.5, V(0.6, 1.4, 1.2), V(4.6, 0.1, 0), 0.5, 0x7ee000, 0.2, 2.2);
      const zoneOn = t >= 5.0 && t < 8.0;
      s.zone.visible = s.zring.visible = s.timer.visible = zoneOn;
      if (zoneOn) { const k = (t - 5.0) / 3.0; s.timer.scale.setScalar(Math.max(0.05, 1 - k) * 2.4); s.zring.scale.setScalar(1 + 0.03 * Math.sin(t * 12)); }
      burst(R, t, 5.0, V(4.6, 0.2, 0), { n: 30, seed: 173, color: LIME, speed: 3, up: 2.5 });
      const segE = [{ t0: 4.4, t1: 5.0, v0: 5.4, v1: 5.4 }, { t0: 5.0, t1: 8.0, v0: 0.9, v1: 0.9 }, { t0: 8.0, t1: 9.1, v0: 5.4, v1: 5.4 }];
      const strafe = t < 4.4;
      const enx = strafe ? 8.5 : 8.5 - travel(segE, t), enz = strafe ? Math.sin(t * 2.2) * 2.2 : Math.sin(4.4 * 2.2) * 2.2 * (1 - smooth(4.4, 5.0, t));
      s.enR.pos(enx, 0, enz);
      if (strafe) s.enR.face(0.0001, Math.cos(t * 2.2)); else s.enR.face(-1, 0);
      s.enR.pose({ run: 1, phase: (strafe ? t * 5 : enx * 2.4) });
      s.enR.outline(0); s.enR.flash(0);
      R.fixed(V(0, 9.5, 13.5), V(1, 0, -0.5));
      hudArc(R, "cm", 408, 330, camo ? 1 - (t - 0.8) / 4 : t < 0.8 ? 1 : 0, camo ? `CAMO ${Math.max(0, 4 - (t - 0.8)).toFixed(1)} s` : t < 0.8 ? "CAMO READY" : "CAMO COOLDOWN", "#bff3ff");
      const inZone = zoneOn && Math.abs(enx - 4.6) < 2.3;
      const evr = inZone ? 0.9 : 5.4;
      hudBar(R, "es", 612, 18, "ENEMY SPEED", evr * STUDS, 30, inZone ? "#ff4d6d" : "#7ee081", `${Math.round(evr * STUDS)} studs/s`);
      hudTag(R, "h", 18, 18, inZone ? "IN STICKY ZONE: SLOWED" : t < 4.4 ? "ENEMY ON YOUR PAINT: FULL SPEED" : "", inZone ? "#ff4d6d" : "#e8e4f6", inZone ? "#fff" : "#15131d");
    },
  },

  // ---------------------------------------------------------------- 7 words
  words: {
    n: 7, title: "Splatoon words → InkShot words", tag: "D5 · D7", dur: 8,
    left: { label: "TODAY", c: "#ff4d6d", t: "#fff" }, right: { label: "REDESIGN", c: "#b8fa02", t: "#15131d" },
    beatsL: [[0, 2.6, "Death banner: SPLATTED!"], [2.6, 5, "Feats: Double Splat; \"splatted\" in the feed"], [5, 8, "Special gauge fills as you paint"]],
    beatsR: [[0, 2.6, "Death banner: INKED!"], [2.6, 5, "Feats: Double Ink; \"inked\" in the feed"], [5, 8, "Special gauge fills as you fight"]],
    foot: "About 90 player-facing lines change in Phase 0. Full list: strings_inventory.txt",
    build(L, R) {
      for (const [p, today] of [[L, true], [R, false]]) {
        p.ground(80, 50, 0); p.box(-3, 0, -5.5, 3, 2, 2.5); p.box(6, 0, -5, 2.5, 2.6, 2.5);
        if (today) paintArea(p, -8, 8, -3, 3, LIME, 181, 0.5); else scatter(p, -8, 8, 182, [LIME], 0.4, 3);
        const k = makeAvatar(p, MATE); k.pos(4, 0, -1.2); k.face(-1, 0.3); k.pose({ aim: 1 });
        const e = makeAvatar(p, ENEMY); e.pos(-3, 0, 1.2); e.face(1, -0.2); e.pose({ aim: 1 });
      }
      return {};
    },
    update(t, L, R) {
      for (const [p, today] of [[L, true], [R, false]]) {
        p.fixed(V(-4 + t * 0.25, 6.5, 11), V(1, 0.8, -0.5));
        const pop = (a) => { const k = clamp((t - a) / 0.25, 0, 1); return 0.6 + 0.4 * easeOut(k) + 0.08 * Math.sin(Math.min(1, (t - a) / 0.5) * Math.PI) * (k >= 1 ? 1 : 0); };
        const b = p.el("ban", "banner", today ? "SPLATTED!" : "INKED!"); b.style.background = "#fa02de"; b.style.opacity = t < 2.6 ? 1 : 0; b.style.transform = `translateX(-50%) rotate(-4deg) scale(${pop(0.2)})`;
        const sb = p.el("sub", "sub", "by Kelp · Ink AK"); sb.style.opacity = t >= 0.5 && t < 2.6 ? 1 : 0;
        const dim = p.el("dim", "dim"); dim.style.opacity = t < 2.6 ? 0.35 : 0;
        const fd = p.el("feed", "feed", today ? `Mira <span style="color:#b8fa02">splatted</span> Kelp` : `Mira <span style="color:#b8fa02">inked</span> Kelp`); fd.style.opacity = t >= 2.6 ? 1 : 0;
        const ft = p.el("feat", "feat", today ? "DOUBLE SPLAT" : "DOUBLE INK"); ft.style.background = "#b8fa02"; ft.style.color = "#15131d"; ft.style.opacity = t >= 2.9 && t < 5 ? 1 : 0; ft.style.transform = `translateX(-50%) scale(${pop(2.9)})`; ft.style.top = "300px";
        // special gauge
        const v = t < 5 ? 0.2 : today ? 0.2 + (t - 5) * 0.2 : 0.2 + [0.15, 0.3, 0.6].filter((x, i) => t >= 5.6 + i * 0.7).reduce((a, b) => Math.max(a, b), 0);
        const R0 = 46, C = 2 * Math.PI * R0;
        const g = p.el("g", "gauge", `<svg width="120" height="120" viewBox="0 0 120 120"><circle cx="60" cy="60" r="${R0}" fill="rgba(12,10,22,.6)" stroke="rgba(255,255,255,.18)" stroke-width="12"/><circle class="fg" cx="60" cy="60" r="${R0}" fill="none" stroke="#b8fa02" stroke-width="12" stroke-linecap="round" transform="rotate(-90 60 60)"/></svg><div class="lab"></div>`);
        g.querySelector(".fg").setAttribute("stroke-dasharray", `${(C * clamp(v, 0, 1)).toFixed(1)} ${C.toFixed(1)}`);
        g.querySelector(".lab").textContent = today ? "SPECIAL: paint to fill" : "SPECIAL: fight to fill";
        g.style.opacity = t >= 5 ? 1 : 0;
        const pops = today ? [[5.3, "+turf"], [5.9, "+turf"], [6.5, "+turf"], [7.1, "+turf"]] : [[5.6, "28"], [6.3, "28"], [7.0, "+15 KILL"]];
        pops.forEach(([a, txt], i) => { const e = p.el("pp" + i, "pop", txt); const k = t - a; e.style.left = 450 + (i - 1) * 90 + "px"; e.style.top = 300 - k * 60 + "px"; e.style.opacity = k >= 0 && k < 0.9 ? 1 - k / 0.9 : 0; e.style.color = today ? "#b8fa02" : txt.includes("KILL") ? "#ffd23f" : "#ffffff"; });
        p.el("tip", "tip", today ? "Tip: swim through your own ink to move fast and refill your tank." : "Tip: hold Shift to slide. Your special charges as you fight.");
        if (today && t >= 5) for (let i = 0; i < 4; i++) burst(p, t, 5.3 + i * 0.6, V(-1 + i * 1.6, 0.1, 1.5), { n: 10, seed: 190 + i, color: LIME, speed: 1.4, up: 2, size: 0.1, life: 0.5 });
      }
    },
  },

  // ---------------------------------------------------------------- 8 new ink gadgets
  gadgets: {
    n: 8, title: "New ink uses: Ink Wall + Goo Pad", tag: "D8 · optional", dur: 8,
    left: { label: "NEW · INK WALL", c: "#b8fa02", t: "#15131d" }, right: { label: "NEW · GOO PAD", c: "#b8fa02", t: "#15131d" },
    beatsL: [[0, 1.5, "Shoot a goo barricade"], [1.5, 6, "It hardens into cover for 6 s"], [6, 8, "Then it melts away"]],
    beatsR: [[0, 1.0, "Place a bounce pad"], [1.0, 3.6, "Bounce up to high ground"], [3.6, 8, "Anyone can use it, even enemies"]],
    foot: "Splatoon's Splash Wall is a thin ink curtain; keep Ink Wall a solid goo barricade, like cover walls in other shooters",
    build(L, R) {
      const s = {};
      L.ground(80, 50, 0); L.box(-1, 0, -6, 3, 1.8, 2.5); L.box(10, 0, -5.5, 2.5, 2.5, 2.5);
      s.me = makeAvatar(L, PLAYER); s.me.pos(-4, 0, 0.3); s.me.face(1, 0);
      s.en = makeAvatar(L, ENEMY); s.en.pos(9, 0, 0.2); s.en.face(-1, 0);
      s.balls = [];
      const r = rng(201);
      const mat = new THREE.MeshPhysicalMaterial({ color: LIME, roughness: 0.15, clearcoat: 1, clearcoatRoughness: 0.1, transparent: true });
      s.wallMat = mat;
      for (let i = 0; i < 6; i++) for (let j = 0; j < 4; j++) {
        const m = new THREE.Mesh(new THREE.SphereGeometry(0.62 + r() * 0.12, 20, 14), mat);
        m.position.set(1.2 + (r() - 0.5) * 0.3, 0.45 + j * 0.55, -2.0 + i * 0.8 + (r() - 0.5) * 0.2); m.castShadow = true; L.scene.add(m);
        s.balls.push({ m, base: m.position.clone(), d: j * 0.1 + Math.abs(i - 2.5) * 0.03 });
      }
      s.puddle = splat(L, 1.2, 0, 0, 2.0, LIME, { seed: 55 });
      R.ground(80, 50, 0); R.box(10, 0, 0, 7, 4.5, 7, 0xe4e9f0); R.box(-1, 0, -6, 3, 1.6, 2.5);
      s.pad = makeBlob(R); s.pad.root.scale.set(2.2, 0.35, 2.2);
      s.r1 = makeAvatar(R, PLAYER); s.r2 = makeAvatar(R, MATE); s.r3 = makeAvatar(R, ENEMY);
      return s;
    },
    update(t, L, R, s) {
      // LEFT: Ink Wall
      s.me.pose({ aim: t >= 0.3 && t < 1.0 ? 1 : 0.6 });
      shotBall(L, t, 0.5, V(-3.3, 1.35, 0.55), V(1.2, 0.2, 0), 0.35, LIME, 0.28, 1.4);
      const harden = smooth(1.5, 2.0, t), melt = smooth(6.0, 7.2, t);
      s.wallMat.color.set(LIME).lerp(new THREE.Color(0x6f9e00), harden * 0.75);
      s.wallMat.opacity = 1 - smooth(6.8, 7.4, t);
      for (const b of s.balls) {
        const g = easeOut((t - 0.85 - b.d) / 0.35);
        b.m.visible = t >= 0.85 + b.d && t < 7.5;
        b.m.scale.set(g, g * (1 - melt * 0.8), g);
        b.m.position.set(b.base.x + melt * 0.3, lerp(b.base.y, 0.1, melt), b.base.z);
      }
      s.puddle.visible = t >= 6.5; s.puddle.material.opacity = t < 7.2 ? smooth(6.5, 7.0, t) : 1 - smooth(7.4, 8.0, t);
      s.en.pose({ aim: 1 });
      for (let k = 0; k < 14; k++) { const te = 2.0 + k * 0.25; const hit = V(1.8, 0.6 + (k % 4) * 0.45, -1.2 + (k % 5) * 0.6); if (shotBall(L, t, te, V(8.3, 1.35, -0.05), hit, 0.22, MAGENTA, 0.12, 0.05)) burst(L, t, te + 0.22, hit, { n: 8, seed: 400 + k, color: MAGENTA, speed: 2, up: 1.5, size: 0.08, life: 0.4 }); }
      burst(L, t, 0.85, V(1.2, 0.3, 0), { n: 36, seed: 211, color: LIME, speed: 4, up: 4 });
      L.fixed(V(-6.5, 4.8, 11.5), V(2, 1.2, 0), V(0, 0, 0));
      const left = 6 * clamp(1 - (t - 1.5) / 4.5, 0, 1);
      hudTag(L, "c", 18, 18, t >= 1.5 && t < 6.0 ? `COVER: ${left.toFixed(1)} s (sped up)` : t >= 6 ? "MELTING" : "", "#e8e4f6");
      // RIGHT: Goo Pad
      shotBall(R, t, 0.4, V(-3.3, 1.35, 0.55), V(2, 0.1, 0), 0.4, LIME, 0.25, 1.6);
      s.pad.visible(t >= 0.8); s.pad.pos(2, 0, 0);
      const bounceAt = [1.6, 4.3, 6.6];
      let sq = 0; for (const b of bounceAt) if (t >= b - 0.05 && t < b + 0.25) sq = Math.sin(Math.PI * (t - b + 0.05) / 0.3);
      s.pad.root.scale.set(2.2 + sq * 0.4, 0.35 * (1 - sq * 0.5) * smooth(0.8, 0.95, t), 2.2 + sq * 0.4); s.pad.squish(0, 0);
      const jumper = (av, tRun, tB, x0, xLand, zl) => {
        let x, y = 0, air = 0, run = 1;
        if (t < tRun) { x = x0; run = 0; }
        else if (t < tB) { x = lerp(x0, 2, (t - tRun) / (tB - tRun)); }
        else if (t < tB + 1.3) { const k = (t - tB) / 1.3; x = lerp(2, xLand, k); y = arcY(t - tB, 1.3, 0, 4.5, 2.2); air = 1; }
        else { x = xLand; y = 4.5; run = 0; }
        av.pos(x, y, zl); av.face(1, 0); av.pose({ run, phase: x * 2.4, air, aim: run === 0 && t > tB ? 1 : 0 });
      };
      jumper(s.r1, 1.0, 1.6, -4, 8.2, 0.6); jumper(s.r2, 3.6, 4.3, -5.5, 9.6, -1.2); jumper(s.r3, 5.9, 6.6, -7.5, 8.5, 2.4);
      s.r3.face(t > 7.9 ? -1 : 1, 0);
      for (const b of bounceAt) burst(R, t, b, V(2, 0.4, 0), { n: 24, seed: 220 + b * 10, color: LIME, speed: 2.5, up: 3.5 });
      burst(R, t, 0.8, V(2, 0.2, 0), { n: 24, seed: 219, color: LIME, speed: 3, up: 3 });
      R.fixed(V(-4.5, 5.5, 14), V(3, 2.2, 0), V(2, 0, 0));
      hudTag(R, "c", 18, 18, t >= 6.4 ? "ENEMIES CAN USE IT TOO" : t >= 0.8 ? "GOO PAD" : "", t >= 6.4 ? "#fa02de" : "#e8e4f6", t >= 6.4 ? "#fff" : "#15131d");
    },
  },
};
