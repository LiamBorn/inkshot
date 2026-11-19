// poses.js — the display puppets' animation clips for the Top 3 show (procedural, a pure function of the clip clock).
// Joint angles in degrees on preview/engine/body.js's rig (feet at the origin, facing −Z):
//   arm x: 0 hanging, 90 level forward, 160 up; arm z: + swings the RIGHT arm out (the left arm's out is −); y: + turns left
//   leg x: + swings the foot forward; torso x: − leans forward; head x: + looks up; gunX spins the gun round its grip axis
// In the game the same clips run on the puppet's Motor6D.Transform from a RenderStepped step (no uploaded animations).
const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
const lerp = (a, b, u) => a + (b - a) * u;
const smooth = (u) => { u = clamp(u, 0, 1); return u * u * (3 - 2 * u); };
const outBack = (u, s = 1.7) => { u = clamp(u, 0, 1); return 1 + (s + 1) * Math.pow(u - 1, 3) + s * Math.pow(u - 1, 2); };
const TAU = Math.PI * 2;

export const REST = {
  torso: [0, 0, 0], head: [0, 0, 0],
  armR: [62, 8, 4], armL: [58, -34, -4],
  legR: [0, 0, 1.5], legL: [0, 0, -1.5],
  hipsY: 0, hipsZ: 0, lift: 0, sx: 1, sy: 1, gunX: 0, gunZ: 0, turn: 0,
};
const KEYS = Object.keys(REST);
function blend(a, b, u) {
  const o = {};
  for (const k of KEYS) {
    const x = a[k] ?? REST[k], y = b[k] ?? REST[k];
    o[k] = Array.isArray(x) ? [lerp(x[0], y[0], u), lerp(x[1], y[1], u), lerp(x[2], y[2], u)] : lerp(x, y, u);
  }
  return o;
}
function full(p) { return blend(REST, p, 1); }
// keyframes: [[t, partialPose], ...]; smoothstep between keys
function track(u, frames) {
  if (u <= frames[0][0]) return full(frames[0][1]);
  for (let i = 0; i < frames.length - 1; i++) {
    const [t0, p0] = frames[i], [t1, p1] = frames[i + 1];
    if (u <= t1) return blend(full(p0), full(p1), smooth((u - t0) / (t1 - t0)));
  }
  return full(frames[frames.length - 1][1]);
}
const add3 = (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];

// breathing + weight shift on top of any held pose (phase = a per-player offset so three puppets never move in step)
function breathe(p, t, ph = 0, k = 1) {
  const b = Math.sin(t * TAU * 0.33 + ph), w = Math.sin(t * TAU * 0.17 + ph * 1.7);
  p.torso = add3(p.torso, [1.3 * b * k, 2.2 * w * k, 1.1 * w * k]);
  p.head = add3(p.head, [-0.8 * b * k, 5 * Math.sin(t * TAU * 0.11 + ph) * k, 0]);
  p.hipsY += 0.03 * b * k; p.hipsZ += 0.02 * w * k;
  p.legR = add3(p.legR, [0, 0, 1.2 * w * k]); p.legL = add3(p.legL, [0, 0, 1.2 * w * k]);
  p.armR = add3(p.armR, [1.5 * b * k, 0, 0]); p.armL = add3(p.armL, [1.5 * b * k, 0, 0]);
  return p;
}

// ------------------------------------------------------------------ clips
// fall: in the air on the way down (Super Jump drop-in): arms up and out, legs tucked, stretched
const FALL = { armR: [150, 0, 28], armL: [150, 0, -28], legR: [28, 0, 4], legL: [-8, 0, -4], torso: [6, 0, 0], head: [10, 0, 0], sy: 1.06, sx: 0.96 };
// land: the impact squash, back to rest by 0.5 s
function land(u) {
  return track(u, [
    [0, { sy: 0.74, sx: 1.16, hipsY: -0.55, armR: [38, 0, 48], armL: [38, 0, -48], legR: [-6, 0, 10], legL: [-6, 0, -10], torso: [-14, 0, 0], head: [12, 0, 0] }],
    [0.12, { sy: 1.07, sx: 0.96, hipsY: 0.12, armR: [70, 0, 14], armL: [66, -20, -14], torso: [4, 0, 0] }],
    [0.26, { sy: 0.98, sx: 1.01 }],
    [0.5, {}],
  ]);
}
// 1st: CHAMPION — crouch, jump with both arms up, land, three fist pumps with the gun high; then a proud hold
const CH_UP = { armR: [168, 0, 16], armL: [168, 0, -16], torso: [6, 0, 0], head: [16, 0, 0], gunX: -10 };
function champion(u) {
  if (u < 0.95) {
    const p = track(u, [
      [0, {}],
      [0.22, { hipsY: -0.45, torso: [-12, 0, 0], armR: [-25, 0, 10], armL: [-25, 0, -10], legR: [-10, 0, 3], legL: [-10, 0, -3], sy: 0.94, sx: 1.04 }],
      [0.36, { ...CH_UP, sy: 1.05, sx: 0.97, legR: [14, 0, 6], legL: [-6, 0, -6] }],
      [0.78, { ...CH_UP, legR: [10, 0, 6], legL: [-4, 0, -6] }],
      [0.95, { ...CH_UP, sy: 0.86, sx: 1.08, hipsY: -0.3 }],
    ]);
    const j = clamp((u - 0.3) / 0.55, 0, 1); p.lift = 2.6 * 4 * j * (1 - j);
    return p;
  }
  const v = u - 0.95;
  const p = full({ armR: [160, 0, 18], armL: [24, 0, -52], torso: [5, -8, 0], head: [12, -6, 0], gunX: -6, sy: 1, sx: 1 });
  if (v < 0.2) { const k = smooth(v / 0.2); p.sy = lerp(0.86, 1, k); p.sx = lerp(1.08, 1, k); p.hipsY = lerp(-0.3, 0, k); p.armL = [lerp(168, 24, k), 0, lerp(-16, -52, k)]; }
  if (v < 1.5) { const pump = Math.max(0, Math.sin((v / 0.5) * Math.PI)); p.armR = [160 + 16 * pump, 0, 18 - 10 * pump]; p.hipsY += -0.08 * pump; p.head = add3(p.head, [6 * pump, 0, 0]); }
  return breathe(p, u, 0.4, 0.8);
}
// 2nd: GUN TWIRL — raise the gun, spin it twice round the grip, rest it on the shoulder, thumbs-up, a nod
function twirl(u) {
  const p = track(u, [
    [0, {}],
    [0.28, { armR: [96, 10, 6], armL: [30, 0, -10], torso: [2, -6, 0] }],
    [1.25, { armR: [100, 10, 6], armL: [30, 0, -10], torso: [2, -6, 0] }],
    [1.55, { armR: [166, 34, 10], armL: [78, -6, -4], torso: [3, 8, 0], head: [6, 6, 0] }],
  ]);
  if (u > 0.25 && u < 1.3) { const s = smooth((u - 0.25) / 1.05); p.gunX = -720 * (s * 0.85 + 0.15 * Math.sin(s * Math.PI / 2)); }
  if (u >= 1.3) p.gunX = 0;
  if (u > 1.55) { const v = u - 1.55; p.head = add3(p.head, [v < 0.8 ? 9 * Math.sin((v / 0.4) * Math.PI) : 0, 0, 0]); }
  return breathe(p, u, 1.9, 0.9);
}
// 3rd: WAVE — the free hand waves at the camera, the gun hand stays low; a friendly sway
function wave(u) {
  const p = track(u, [
    [0, {}],
    [0.3, { armL: [150, 0, -30], armR: [36, 8, 6], torso: [2, 0, 0], head: [6, 0, 0] }],
  ]);
  const amp = u < 0.3 ? 0 : u < 2.2 ? 1 : Math.max(0, 1 - (u - 2.2) / 0.4);
  p.armL = add3(p.armL, [0, 0, 24 * amp * Math.sin((u - 0.3) * TAU * 2.4)]);
  p.torso = add3(p.torso, [0, 0, 3 * amp * Math.sin((u - 0.3) * TAU * 1.2)]);
  if (u > 2.2) { const k = smooth((u - 2.2) / 0.5); const q = blend(p, full({ armL: [44, -24, -8], armR: [52, 8, 6] }), k); Object.assign(p, q); }
  return breathe(p, u, 3.1, 1);
}
// idle: today's ready stance, breathing
function idle(u, ph = 0) { return breathe(full({}), u, ph, 1); }
// dance: an alternative "own emote" clip (D-alt): a side-step bounce with arm swings
function dance(u) {
  const b = Math.sin(u * TAU * 1.6), c = Math.cos(u * TAU * 1.6);
  return full({ hipsY: -0.12 + 0.12 * Math.abs(b), torso: [0, 10 * b, 4 * c], head: [4, -8 * b, 0], armR: [80 + 30 * c, 10, 20 + 10 * b], armL: [80 - 30 * c, -10, -20 + 10 * b],
    legR: [10 * b, 0, 4], legL: [-10 * b, 0, -4], turn: 6 * b });
}

const CLIPS = { rest: (u) => full({}), idle, land, fall: () => full(FALL), champion, twirl, wave, dance };
export const CLIP_LEN = { land: 0.5, champion: 2.6, twirl: 2.2, wave: 2.7, dance: 9 };
// a clip blended over the previous one for `mix` seconds (so the land squash flows into the celebration)
export function poseAt(name, u, st = {}) {
  const f = CLIPS[name] || CLIPS.rest;
  const p = f(Math.max(0, u), st.phase || 0);
  if (st.from && st.mixT !== undefined && st.mixT < (st.mix || 0.25)) {
    const q = (CLIPS[st.from] || CLIPS.rest)(st.fromT || 0, st.phase || 0);
    return blend(q, p, smooth(st.mixT / (st.mix || 0.25)));
  }
  return p;
}
// the timeline of one puppet in the show: hidden → falling → land → its rank clip → idle-in-clip
export function showState(t, { landT, clip, phase = 0, fallTime = 0.42 }) {
  if (t < landT - fallTime) return { hidden: true };
  if (t < landT) return { clip: "fall", clipT: 0, fall: (t - (landT - fallTime)) / fallTime, phase };
  const u = t - landT;
  if (u < 0.42) return { clip: "land", clipT: u, phase };
  return { clip, clipT: u - 0.42, phase, from: "land", fromT: 0.42, mixT: u - 0.42, mix: 0.2 };
}
export { outBack };
