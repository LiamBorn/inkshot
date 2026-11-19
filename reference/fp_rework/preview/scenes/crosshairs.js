// crosshairs.js — videos/crosshairs.mp4 (fp-crosshairs): every gun's crosshair in first person with movement / firing
// bloom, hits, the Ink Sniper's scope in and out, the grenade arc, then the same moments in third person.
// The HUD is preview/hud/index.js (drawn by the engine every frame); this scene adds the scripted bits the engine can't
// know (a headshot, the enemy-under-crosshair tint, the grenade's projected arc + throw) through H.setSceneHooks.
import * as E from "../engine/engine.js";
import * as H from "../hud/index.js";
const K = E.keys, B = E.between, P = E.press;
const D2R = Math.PI / 180;

// ---------------------------------------------------------------- the stage (Tidewater, Alpha side, looking at +Z)
const SPAWN = { pos: [0, 0, -100], yaw: 180 };
const botA = E.path([[0, 2, -40], [3, -3, -40], [6, 3, -40], [9, -2, -40], [12, 2, -40], [15, -1, -40], [18, 3, -40], [21, 0, -40], [24, 2, -40], [27, -2, -40], [30, 2, -40], [33, 0, -40]]);
const botB = E.path([[0, 12, -14], [6, 10, -14], [12, 13, -14], [18, 11, -14], [24, 12, -14], [33, 11, -14]]);
const chest = (b, t) => { const st = b(t); return [st.pos[0], st.pos[1] + 3.2, st.pos[2]]; };

// aim: a world point per time (blended), the camera locks onto it from the live sim position (deterministic: the sim
// replays from 0, so the feedback is the same every render)
function aimPoint(t) {
  const a = chest(botA, t), b = chest(botB, t);
  const besideA = [a[0] + 6, a[1] + 0.5, a[2]], besideB = [b[0] - 7, b[1] + 1, b[2]];
  const lob = [a[0] + 4, 10, a[2] + 12]; // aim ~10° up: a readable lob over bot A
  const keys = [
    [0, besideA], [7.55, besideA], [7.75, a], [9.2, a], [9.4, besideA], [10.8, besideA], [11.0, a], [14.4, a],
    [14.8, besideB], [16.0, besideB], [16.3, b], [18.6, b], [18.9, besideA], [20.7, a], [23.4, a], [23.8, lob], [26.7, lob],
    [27.1, a], [30.0, a], [30.4, b], [33, b],
  ];
  let i = 0; while (i < keys.length - 2 && t > keys[i + 1][0]) i++;
  const k0 = keys[i], k1 = keys[i + 1]; const u = k1[0] > k0[0] ? Math.min(1, Math.max(0, (t - k0[0]) / (k1[0] - k0[0]))) : 0;
  const s = u * u * u * (u * (u * 6 - 15) + 10);
  return [0, 1, 2].map((j) => k0[1][j] + (k1[1][j] - k0[1][j]) * s);
}
function look(t) {
  const s = E.API.sim;
  if (!s || !s.pos) return [SPAWN.yaw, -2];
  const p = aimPoint(t), eye = [s.pos[0], s.pos[1] + 3.45, s.pos[2]];
  const d = [p[0] - eye[0], p[1] - eye[1], p[2] - eye[2]];
  let yaw = Math.atan2(d[0], -d[2]) / D2R; if (yaw < 0) yaw += 360; // the targets are all toward +Z (yaw ~180): no wrap
  const pitch = Math.atan2(d[1], Math.hypot(d[0], d[2])) / D2R;
  return [yaw, pitch];
}

// ---------------------------------------------------------------- the input timeline
const GUN = (t) => t < 10.9 ? "InkAK" : t < 12.1 ? "InkBurstRifle" : t < 13.3 ? "InkPistol" : t < 14.5 ? "InkShotgun" : t < 20.6 ? "InkSniper" : t < 23.5 ? "InkRPG" : t < 30.2 ? "InkAK" : "InkSniper";
const track = (t) => {
  const strafe = B(t, 2.4, 3.5) ? 0.5 : B(t, 3.5, 4.6) ? -0.5 : 0;
  const run = B(t, 5.9, 7.5) ? [0.5, 0.85] : B(t, 27.0, 28.6) ? [K(t, [[27, 0.5], [28.6, -0.5]]), 0] : [strafe, 0];
  return {
    move: run, look: look(t), gun: GUN(t),
    jump: P(t, 4.75) || P(t, 28.9),
    slide: P(t, 6.75),
    fire: B(t, 2.6, 4.4) || B(t, 4.85, 5.45) || B(t, 6.9, 7.35) || P(t, 7.85, 0.05) || P(t, 8.2, 0.05) || P(t, 8.55, 0.05) || P(t, 8.9, 0.05) ||
      B(t, 9.75, 10.35) || B(t, 11.4, 11.9) || P(t, 12.55, 0.05) || P(t, 12.8, 0.05) || P(t, 13.05, 0.05) || P(t, 13.75, 0.05) ||
      B(t, 14.95, 15.75) || B(t, 16.75, 17.9) || P(t, 21.2, 0.05) || B(t, 27.4, 28.4) || B(t, 29.0, 29.6) || B(t, 31.0, 31.8),
    ads: B(t, 9.3, 10.75) || B(t, 16.2, 18.6) || B(t, 30.7, 32.4),
    throwAim: B(t, 23.9, 25.3),
    melee: P(t, 26.1, 0.1),
    view: t >= 26.7 ? "Third" : "First",
  };
};

// ---------------------------------------------------------------- HUD extras: the headshot, enemy-under-crosshair, the grenade arc
const THROW = H.GUNS.InkGrenade.throw;
let nade = null; // the throw, fixed at release: { start, vel, tLand, land }
function simulateThrow(s, cam) {
  const yaw = s.yaw * D2R, pitch = Math.min(THROW.maxPitch, Math.max(THROW.minPitch, s.pitch * D2R + THROW.pitchOffset));
  const fwd = [Math.sin(yaw), 0, -Math.cos(yaw)], right = [Math.cos(yaw), 0, Math.sin(yaw)];
  const eye = [s.pos[0], s.pos[1] + 3.45, s.pos[2]];
  const start = [eye[0] - right[0] * 0.85 + fwd[0] * 1.5, eye[1] - 0.3, eye[2] - right[2] * 0.85 + fwd[2] * 1.5]; // the LEFT hand holding the grenade (fp-weapon-anims)
  const vel = [fwd[0] * Math.cos(pitch) * THROW.speed, Math.sin(pitch) * THROW.speed + THROW.upBoost, fwd[2] * Math.cos(pitch) * THROW.speed];
  const pts = []; let p = [...start], v = [...vel], tt = 0, land = null;
  for (let i = 0; i < 240; i++) {
    pts.push({ p: [...p], t: tt });
    const np = [p[0] + v[0] / 60, p[1] + v[1] / 60, p[2] + v[2] / 60];
    const g = E.API.groundAt(np[0], np[2], np[1] + 4);
    if (isFinite(g) && np[1] <= g && i > 2) { land = [np[0], g, np[2]]; pts.push({ p: land, t: tt + 1 / 60 }); break; }
    p = np; v[1] -= THROW.gravity / 60; tt += 1 / 60;
  }
  return { start, vel, pts, land: land || p, flight: pts[pts.length - 1].t };
}
function project(cam, p) {
  const v = new E.THREE.Vector3(p[0], p[1], p[2]).applyMatrix4(cam.matrixWorldInverse);
  const depth = -v.z; if (depth < 0.3) return null;
  const n = new E.THREE.Vector3(p[0], p[1], p[2]).project(cam);
  return { x: (n.x + 1) / 2 * 1920, y: (1 - n.y) / 2 * 1080, depth };
}
H.setSceneHooks({
  extras: (t) => ({
    xhit: B(t, 8.2, 8.35) ? "head" : null,
    hostile: B(t, 7.75, 9.05) || B(t, 16.4, 17.95) || B(t, 21.0, 21.25) || B(t, 27.3, 27.6),
    teamInk: "#ff9f1c",
  }),
  frame: (state, t) => {
    if (!B(t, 23.85, 25.4)) return { throwPts: null };
    const cam = E.API.camera, s = E.API.sim; if (!cam || !s) return {};
    const tr = simulateThrow(s, cam);
    const f = 540 / Math.tan((cam.fov * D2R) / 2);
    const out = [];
    // dense near the hand, where the beads move fast on screen
    for (let i = 0; i < tr.pts.length; i += i < 10 ? 1 : 2) { const q = project(cam, tr.pts[i].p); if (q) out.push({ x: q.x, y: q.y, s: Math.min(1, 6 / q.depth), r: (0.175 * f) / q.depth }); }
    const L = project(cam, tr.land), Lx = project(cam, [tr.land[0] + 12, tr.land[1], tr.land[2]]), Lz = project(cam, [tr.land[0], tr.land[1], tr.land[2] - 12]);
    if (L) out.push({ x: L.x, y: L.y, s: 1, r: 4, rx: Lx ? Math.abs(Lx.x - L.x) : 80, ry: Lz ? Math.max(6, Math.abs(Lz.y - L.y)) : 20 });
    return { throwPts: out };
  },
});

// ---------------------------------------------------------------- the scene
let nadeMesh = null, splatDone = false;
const CAPS = [
  { a: 2.5, b: 4.55, id: "X1", cat: "CROSSHAIR", title: "True-cone bloom", line: "First person: the cross sits on the Ink AK's real spread at your FOV: 28 px fresh → 62 px bloomed" },
  { a: 4.6, b: 5.85, id: "X1", cat: "CROSSHAIR", title: "Airborne", line: "The air cone opens it (up to 126 px); it closes as you land" },
  { a: 5.9, b: 6.7, id: "X11", cat: "CROSSHAIR", title: "Run pose", line: "Full speed, not firing: the gun swings low and the crosshair dims; it's back the moment you fire" },
  { a: 6.75, b: 7.65, id: "X2", cat: "CROSSHAIR", title: "Slide tilt", line: "C: the gun, crosshair and ink arc turn 20° clockwise, like the RIVALS slide" },
  { a: 7.7, b: 9.25, id: "X8", cat: "CROSSHAIR", title: "Hit · headshot · splat", line: "Live white / gold / red ticks and tint; the splat adds a red ink burst" },
  { a: 9.3, b: 10.8, id: "X6", cat: "CROSSHAIR", title: "RMB zoom", line: "The crosshair stays and tightens to the zoomed cone, with a light vignette" },
  { a: 10.9, b: 12.05, id: "G2", cat: "CROSSHAIR", title: "Ink Burst Rifle", line: "Same rifle cross (your 10-12 pick); it kicks once per round" },
  { a: 12.1, b: 13.25, id: "G3", cat: "CROSSHAIR", title: "Ink Pistol", line: "Compact cross; each click kicks hard and snaps back" },
  { a: 13.3, b: 14.45, id: "G4", cat: "CROSSHAIR", title: "Ink Shotgun", line: "The ring is the real pellet pattern at your FOV (91 px)" },
  { a: 14.5, b: 16.15, id: "G5", cat: "CROSSHAIR", title: "Ink Sniper, hip", line: "Live ( · ): the brackets close as the charge ring fills" },
  { a: 16.2, b: 18.7, id: "X5", cat: "CROSSHAIR", title: "Full-screen scope", line: "RMB: it irises in after the raise; ink fills the posts as it charges, gold at full" },
  { a: 18.75, b: 20.55, id: "I1", cat: "CROSSHAIR", title: "Ink arc (live Trythis)", line: "The top-up refills it: meniscus, bubbles, a shine when full" },
  { a: 20.6, b: 23.45, id: "G6", cat: "CROSSHAIR", title: "Ink RPG", line: "The blast ring dims after the shot; the splash ring spins back on re-arm" },
  { a: 23.5, b: 25.95, id: "X9", cat: "CROSSHAIR", title: "Grenade arc", line: "Hold G: the live bead arc starts at your hand; the landing ring pulses" },
  { a: 26.0, b: 26.65, id: "X10", cat: "CROSSHAIR", title: "Melee", line: "F: a quick swipe across the crosshair" },
  { a: 26.7, b: 30.1, id: "X12", cat: "CROSSHAIR", title: "Third person", line: "Same rig and look; third person keeps today's bloom sizes" },
  { a: 30.2, b: 33, id: "X12", cat: "CROSSHAIR", title: "Third-person sniper", line: "No scope here: RMB closes the brackets to ±70, as today" },
];
for (let i = 0; i < CAPS.length - 1; i++) CAPS[i].b = Math.min(CAPS[i].b, CAPS[i + 1].a - 0.36); // no cross-fade overlap (labels fade 0.35 s)
E.scene("crosshairs", 33, {
  spawn: SPAWN,
  tuning: { cam: { fovH: 112 } }, // the plan's first person (lead call 2026-10-20): 82 + 30 = 112° h ≈ 80° v
  track,
  bots: [{ team: "enemy", gun: "InkAK", at: botA }, { team: "enemy", gun: "InkSniper", at: botB }],
  captions: CAPS,
  title: { cat: "CROSSHAIR", title: "Crosshairs in first person", sub: "Your per-gun crosshairs stay; first person adds true bloom, the sniper scope and the slide tilt", dur: 2.3 },
  keyExtra: (inp) => [["G", !!inp.throwAim, 54], ["F", !!inp.melee, 54]],
  hideGun: (t) => B(t, 16.4, 18.66), // the scope covers the gun (fp-weapon-anims hides it while hud.scope > 0.5)
  setup: (Eapi) => {
    nade = null; splatDone = false;
    // X5 / X7 (this page only): the scope at 20.1° vertical = 35° horizontal, today's third-person scoped picture. The
    // weapons table uses today's first-person code value (zoomH 77 = 48° v), a much weaker scope; DX9 decides.
    try { const m = Eapi.MOD.weapons && Eapi.MOD.weapons.META; if (m && m.InkSniper && m.InkSniper.zoomH !== 35) m.InkSniper = Object.assign({}, m.InkSniper, { zoomH: 35 }); } catch (e) { /* frozen: keep theirs */ }
    nadeMesh = new E.THREE.Mesh(new E.THREE.SphereGeometry(0.8, 20, 14), new E.THREE.MeshStandardMaterial({ color: 0xff9f1c, roughness: 0.25, metalness: 0.05 }));
    nadeMesh.visible = false; Eapi.scene.add(nadeMesh);
  },
  frame: (t, s, Eapi) => {
    // the throw: fixed at release (25.3 s), flown as a pure function of t, a splat where it lands
    if (t >= 25.3 && !nade && s) nade = simulateThrow(s, Eapi.camera);
    if (t < 25.3) { nade = null; }
    if (nadeMesh) {
      const ft = t - 25.3;
      if (nade && ft >= 0 && ft <= nade.flight) {
        const p = [nade.start[0] + nade.vel[0] * ft, nade.start[1] + nade.vel[1] * ft - 0.5 * THROW.gravity * ft * ft, nade.start[2] + nade.vel[2] * ft];
        nadeMesh.position.set(...p); nadeMesh.visible = true; nadeMesh.rotation.set(ft * 9, ft * 5, 0);
      } else nadeMesh.visible = false;
    }
    if (nade && !splatDone) { splatDone = true; Eapi.world.ink.add(nade.land, [0, 1, 0], E.INK.ally, 10.8, 77, 25.3 + nade.flight); }
  },
});
