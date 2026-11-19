// inspect.js — the Showcase inspect as DATA (weapon_inspect plan, 2026-11-10). Everything the videos show is sampled
// from these tables, and PLAN.md §5 lists the same numbers, so the Studio build can copy them into InspectMotion.
//
// The gun leads: each key gives the gun's CENTRE in camera space and four angles; the arms follow their hand points.
//   C    = [x, y, z] studs, camera space (x right, y up, -z forward): where the gun's box centre goes
//   yaw  = turn about the camera's up axis.   0 = barrel straight ahead, +90 = barrel LEFT (left side faces you),
//          -90 = barrel RIGHT (right side faces you)
//   pitch = barrel up (+) / down (-) while it points ahead
//   tip  = turn in the screen plane, applied last (+ = counter-clockwise as you see it): lifts the barrel end
//   tilt = roll about the gun's own barrel: + leans the top toward the gun's LEFT side (toward you while the left side
//          faces you, away from you while the right side faces you)
//   L    = left hand: 1 = on the gun's support point, 0 = off the gun at Lfree (camera space)
//   R    = right hand stays on the grip (always 1) except the pistol's catch
// Interpolation: one monotone cubic (Fritsch-Carlson) per channel through the keys = today's InspectMotion curve
// (C1, never overshoots a key), so the existing "no dead stop / peak speed / speed jump" specs keep their meaning.

const D2R = Math.PI / 180;
const clamp = (x, a, b) => Math.max(a, Math.min(b, x));

// ---------------------------------------------------------------- monotone cubic through [[t, v], ...]
function tangents(k) {
  const n = k.length, d = [], m = new Array(n).fill(0);
  for (let i = 0; i < n - 1; i++) d.push((k[i + 1][1] - k[i][1]) / (k[i + 1][0] - k[i][0]));
  for (let i = 1; i < n - 1; i++) {
    if (d[i - 1] * d[i] <= 0) m[i] = 0;
    else { const h0 = k[i][0] - k[i - 1][0], h1 = k[i + 1][0] - k[i][0]; const w1 = 2 * h1 + h0, w2 = h1 + 2 * h0; m[i] = (w1 + w2) / (w1 / d[i - 1] + w2 / d[i]); }
  }
  return m;   // ends 0: eases out of the hold and into it
}
const curveCache = new WeakMap();
export function mono(k, t) {
  if (t <= k[0][0]) return k[0][1]; const n = k.length; if (t >= k[n - 1][0]) return k[n - 1][1];
  let m = curveCache.get(k); if (!m) { m = tangents(k); curveCache.set(k, m); }
  let i = 0; while (t > k[i + 1][0]) i++;
  const h = k[i + 1][0] - k[i][0], u = (t - k[i][0]) / h, u2 = u * u, u3 = u2 * u;
  return (2 * u3 - 3 * u2 + 1) * k[i][1] + (u3 - 2 * u2 + u) * h * m[i] + (-2 * u3 + 3 * u2) * k[i + 1][1] + (u3 - u2) * h * m[i + 1];
}

export const LIFE = { tip: 1.6, tilt: 2.2, yaw: 1.2 };   // degrees

// ---------------------------------------------------------------- the presets
// key(t, C, yaw, pitch, tip, tilt, L, Lfree)
const key = (t, C, yaw, pitch, tip, tilt, L = 1, Lfree = null) => ({ t, C, yaw, pitch, tip, tilt, L, Lfree });

// RIFLE (two hands): Ink AK, Burst Rifle, Shotgun, and the new SMG / Shotgun.  4.8 s
//   B1 lift + LEFT side (the user's reference frame: barrel up-left at 10 o'clock, left side to the eye)
//   B2 a slow look along that side (it never stops: drifts 6-8 degrees and comes 0.15 studs closer)
//   B3 the wrist rolls the TOP toward you (sights and the ink tank from above); the left hand lets go
//   B4 turn round to the RIGHT side (barrel up-right at 2 o'clock); the left hand comes back under the receiver
//   B5 roll it over: the UNDERSIDE and the magazine
//   B6 back to the hip; the left hand lands on the handguard with a small tap
const RIFLE = {
  id: "Rifle", duration: 4.8,
  beats: { Lift: 0, LeftSide: 0.55, LeftLook: 1.45, Top: 1.95, Turn: 2.28, RightSide: 2.6, RightLook: 3.4, Under: 3.9, Return: 4.25, Settle: 4.8 },
  keys: [
    key(0.00, null, 0, 0, 0, 0, 1),
    key(0.55, [-0.16, -0.24, -1.68], 74, 0, -22, 10, 1),
    key(1.45, [-0.10, -0.18, -1.52], 82, 0, -30, 20, 1),
    key(1.95, [0.04, -0.32, -1.50], 60, 0, -14, 58, 0, [-0.95, -1.05, -1.75]),
    key(2.28, [0.10, -0.36, -2.15], -8, 6, 4, 22, 0, [-0.8, -1.0, -1.9]),
    key(2.60, [0.24, -0.24, -1.66], -76, 0, 24, -10, 0.1, [-0.55, -0.95, -1.9]),
    key(3.40, [0.18, -0.18, -1.50], -84, 0, 31, -20, 1),
    key(3.90, [0.14, -0.16, -1.56], -74, 0, 22, 52, 0, [-0.75, -1.0, -1.7]),
    key(4.25, [0.40, -0.52, -1.95], -28, 4, 8, 16, 0.3, [-0.5, -1.1, -1.9]),
    key(4.80, null, 0, 0, 0, 0, 1),
  ],
  // the left hand's point on the gun per stretch: "support" = the handguard point, "under" = under the receiver
  leftAt: [[0, "support"], [2.2, "under"], [3.95, "support"]],
  sounds: [[0.02, "InspectLift"], [1.62, "InspectFlip"], [2.2, "InspectFlip"], [3.55, "InspectRoll"], [4.52, "InspectGrab"]],
};

// LONG (the sniper, the new sniper): same story, held further out so the long barrel stays inside the frame. 5.0 s
const LONG = {
  id: "Long", duration: 5.0,
  beats: { Lift: 0, LeftSide: 0.6, LeftLook: 1.55, Top: 2.05, Turn: 2.4, RightSide: 2.75, RightLook: 3.55, Under: 4.05, Return: 4.4, Settle: 5.0 },
  keys: [
    key(0.00, null, 0, 0, 0, 0, 1),
    key(0.60, [-0.10, -0.21, -2.13], 72, 0, -18, 10, 1),
    key(1.55, [-0.04, -0.15, -1.96], 80, 0, -25, 20, 1),
    key(2.05, [0.02, -0.31, -1.92], 60, 0, -12, 56, 0, [-1.0, -1.05, -1.8]),
    key(2.40, [0.06, -0.36, -2.75], -8, 6, 4, 22, 0, [-0.85, -1.0, -1.95]),
    key(2.75, [0.06, -0.23, -2.10], -74, 0, 19, -10, 0.1, [-0.6, -0.95, -1.95]),
    key(3.55, [0.02, -0.17, -1.94], -82, 0, 26, -20, 1),
    key(4.05, [0.02, -0.15, -1.98], -72, 0, 18, 50, 0, [-0.75, -1.0, -1.75]),
    key(4.40, [0.36, -0.5, -2.15], -28, 4, 7, 16, 0.3, [-0.5, -1.1, -1.9]),
    key(5.00, null, 0, 0, 0, 0, 1),
  ],
  leftAt: [[0, "support"], [2.3, "under"], [4.1, "support"]],
  sounds: [[0.02, "InspectLift"], [1.72, "InspectFlip"], [2.32, "InspectFlip"], [3.7, "InspectRoll"], [4.7, "InspectGrab"]],
};

// HEAVY (Ink RPG, the new launcher / minigun / grenade launcher): slower and lower, it reads as weight. 5.4 s
//   left side -> the business end (the bell swings past, muzzle up) -> right side -> a short heft -> down
const HEAVY = {
  id: "Heavy", duration: 5.4,
  beats: { Lift: 0, LeftSide: 0.7, LeftLook: 1.7, Top: 2.3, Turn: 2.68, RightSide: 3.05, RightLook: 3.9, Under: 4.4, Return: 4.75, Settle: 5.4 },
  keys: [
    key(0.00, null, 0, 0, 0, 0, 1),
    key(0.70, [-0.12, -0.28, -2.09], 70, 0, -15, 8, 1),
    key(1.70, [-0.06, -0.23, -1.94], 78, 0, -21, 16, 1),
    key(2.30, [0.02, -0.38, -1.9], 56, 0, -10, 50, 0.1, [-1.0, -1.1, -1.8]),
    key(2.68, [0.06, -0.42, -2.7], -8, 5, 3, 18, 0, [-0.85, -1.05, -1.95]),
    key(3.05, [0.08, -0.30, -2.08], -72, 0, 15, -8, 0.1, [-0.6, -1.0, -1.95]),
    key(3.90, [0.04, -0.25, -1.94], -80, 0, 21, -16, 1),
    key(4.40, [0.04, -0.22, -1.98], -70, 0, 15, 44, 0, [-0.75, -1.05, -1.75]),
    key(4.75, [0.36, -0.52, -2.15], -28, 3, 6, 14, 0.3, [-0.5, -1.1, -1.9]),
    key(5.40, null, 0, 0, 0, 0, 1),
  ],
  leftAt: [[0, "support"], [2.6, "under"], [4.45, "support"]],
  sounds: [[0.02, "InspectLift"], [1.9, "InspectFlip"], [2.62, "InspectFlip"], [4.05, "InspectRoll"], [5.05, "InspectGrab"]],
};

// PISTOL (one hand does the work): left side -> right side with a wrist turn -> a finger spin round the trigger guard
// (one full turn in the screen plane, 0.62 s) -> caught -> down. 4.2 s. The left arm stays low, off the gun.
const PISTOL = {
  id: "Pistol", duration: 4.2,
  beats: { Lift: 0, LeftSide: 0.5, LeftLook: 1.25, RightSide: 1.8, RightLook: 2.45, Spin: 2.6, Catch: 3.22, Return: 3.6, Settle: 4.2 },
  keys: [
    key(0.00, null, 0, 0, 0, 0, 0, [-0.55, -1.15, -1.55]),
    key(0.50, [-0.04, -0.14, -1.62], 72, 0, -24, 12, 0, [-0.6, -1.15, -1.6]),
    key(1.25, [0.00, -0.10, -1.52], 80, 0, -32, 22, 0, [-0.6, -1.15, -1.6]),
    key(1.80, [0.08, -0.12, -1.60], -74, 0, 26, -12, 0, [-0.6, -1.1, -1.6]),
    key(2.45, [0.04, -0.08, -1.52], -82, 0, 33, -20, 0, [-0.6, -1.1, -1.6]),
    key(2.60, [0.04, 0.10, -1.66], -86, 0, 20, -4, 0, [-0.55, -1.05, -1.6]),
    key(3.22, [0.04, 0.08, -1.66], -84, 0, 18, -4, 0, [-0.5, -1.0, -1.6]),
    key(3.60, [0.40, -0.50, -1.75], -30, 2, 6, -2, 0, [-0.5, -1.05, -1.6]),
    key(4.20, null, 0, 0, 0, 0, 0, [-0.55, -1.15, -1.55]),
  ],
  // the spin: one full turn in the screen plane (about the trigger guard) while the right side faces you, 2.6 -> 3.22 s
  spin: [[2.6, 0], [2.74, 60], [2.91, 180], [3.08, 300], [3.22, 360]],
  leftAt: [[0, "free"]],
  sounds: [[0.02, "InspectLift"], [1.42, "InspectFlip"], [2.62, "InspectSpin"], [3.24, "InspectGrab"]],
};

export const PRESETS = { Rifle: RIFLE, Long: LONG, Heavy: HEAVY, Pistol: PISTOL };

// per-channel key lists, built once per preset (hip values fill the null C keys)
const built = new WeakMap();
function channels(P, hipC) {
  const cacheKey = hipC.join(",");
  let m = built.get(P); if (!m) { m = new Map(); built.set(P, m); }
  if (m.has(cacheKey)) return m.get(cacheKey);
  const ch = { x: [], y: [], z: [], yaw: [], pitch: [], tip: [], tilt: [], L: [], lx: [], ly: [], lz: [] };
  let lastFree = [-0.6, -1.1, -1.8];
  for (const k of P.keys) {
    const C = k.C || hipC; const f = k.Lfree || lastFree; lastFree = f;
    ch.x.push([k.t, C[0]]); ch.y.push([k.t, C[1]]); ch.z.push([k.t, C[2]]);
    ch.yaw.push([k.t, k.yaw]); ch.pitch.push([k.t, k.pitch]); ch.tip.push([k.t, k.tip]); ch.tilt.push([k.t, k.tilt]);
    ch.L.push([k.t, k.L]); ch.lx.push([k.t, f[0]]); ch.ly.push([k.t, f[1]]); ch.lz.push([k.t, f[2]]);
  }
  m.set(cacheKey, ch); return ch;
}

// sample(preset, t, hipC) -> the pose at t seconds into the inspect. hipC = the gun centre's camera-space spot at the hip.
export function sample(P, t, hipC) {
  t = clamp(t, 0, P.duration); const ch = channels(P, hipC);
  const o = {
    C: [mono(ch.x, t), mono(ch.y, t), mono(ch.z, t)],
    yaw: mono(ch.yaw, t), pitch: mono(ch.pitch, t), tip: mono(ch.tip, t), tilt: mono(ch.tilt, t),
    L: clamp(mono(ch.L, t), 0, 1), Lfree: [mono(ch.lx, t), mono(ch.ly, t), mono(ch.lz, t)],
    spin: P.spin ? mono(P.spin, t) : 0,
    leftAt: "support",
  };
  for (const [at, name] of P.leftAt) if (t >= at) o.leftAt = name;
  // LIFE: a small drift that is always on (in over the first 0.5 s, out over the last 0.5 s), so the gun never comes to
  // a dead stop on a key: +-1.6 deg of tip, +-2.2 deg of tilt, +-1.2 deg of yaw at three different paces
  const env = Math.min(1, t / 0.5, (P.duration - t) / 0.5), ev = env <= 0 ? 0 : env * env * (3 - 2 * env);
  o.tip += LIFE.tip * ev * Math.sin(t * 2.6 + 0.4); o.tilt += LIFE.tilt * ev * Math.sin(t * 1.9 + 1.7); o.yaw += LIFE.yaw * ev * Math.sin(t * 2.2 + 2.9);
  // a small settle after the return: the gun dips 0.03 studs and rocks 1.2 degrees, gone in 0.3 s (never past the hold)
  const ts = t - (P.duration - 0.34);
  o.settle = ts > 0 ? Math.sin(Math.min(1, ts / 0.34) * Math.PI) * (1 - ts / 0.34) : 0;
  return o;
}

// which beat is on screen (for captions and the HUD pill)
export function beatAt(P, t) {
  let name = "Lift"; for (const [n, at] of Object.entries(P.beats)) if (t >= at) name = n; return name;
}

// angular speed of the gun (deg/s) at t, by finite differences on the composed rotation: used by the speed graph
export function composeQuat(THREE, o, withSpin = true) {
  const q = new THREE.Quaternion();
  const qz = new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 0, 1), o.tip * D2R);
  const qx = new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(1, 0, 0), o.pitch * D2R);
  const qy = new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 1, 0), o.yaw * D2R);
  const qt = new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 0, 1), o.tilt * D2R);
  const qs = new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(1, 0, 0), -(withSpin ? o.spin || 0 : 0) * D2R);
  return q.copy(qz).multiply(qx).multiply(qy).multiply(qt).multiply(qs);
}
export function speedAt(THREE, P, t, hipC, h = 1 / 240) {
  const a = composeQuat(THREE, sample(P, Math.max(0, t - h), hipC)), b = composeQuat(THREE, sample(P, Math.min(P.duration, t + h), hipC));
  return (a.angleTo(b) / D2R) / (2 * h);
}
