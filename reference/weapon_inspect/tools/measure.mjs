// measure.mjs — the smoothness numbers of each preset (the same checks the game's InspectMotion.spec runs today):
// sampled at 240 Hz: peak turn speed, slowest moment (deg/s + 30 x studs/s, 0.02 s in from each end), the biggest speed
// change from one 60 fps frame to the next, total turn.
import * as THREE from "../preview/node_modules/three/build/three.module.js";
import { PRESETS, sample, composeQuat } from "../preview/weapons/inspect.js";
const hipC = [0.99, -1.043, -1.972];
const D = 180 / Math.PI;
for (const [name, P] of Object.entries(PRESETS)) {
  const h = 1 / 240, n = Math.round(P.duration / h); const q = [], c = [];
  for (let i = 0; i <= n; i++) { const o = sample(P, i * h, hipC); q.push(composeQuat(THREE, o)); c.push(new THREE.Vector3(...o.C)); }
  const ang = [], lin = [];
  for (let i = 1; i <= n; i++) { ang.push(q[i - 1].angleTo(q[i]) * D / h); lin.push(c[i - 1].distanceTo(c[i]) / h); }
  const comb = ang.map((a, i) => a + 30 * lin[i]);
  const a0 = Math.round(0.02 / h), a1 = n - Math.round(0.02 / h);
  let minC = 1e9, minAt = 0; for (let i = a0; i < a1; i++) if (comb[i] < minC) { minC = comb[i]; minAt = i * h; }
  let jump = 0, jumpAt = 0; for (let i = 4; i < n; i++) { const d = Math.abs(ang[i] - ang[i - 4]); if (d > jump) { jump = d; jumpAt = i * h; } }
  const total = ang.reduce((s, a) => s + a * h, 0);
  console.log(`${name.padEnd(7)} ${P.duration.toFixed(1)} s | peak ${Math.max(...ang).toFixed(0)} deg/s at ${(ang.indexOf(Math.max(...ang)) * h).toFixed(2)} s | slowest ${minC.toFixed(1)} at ${minAt.toFixed(2)} s | biggest change per 60 fps frame ${jump.toFixed(0)} deg/s at ${jumpAt.toFixed(2)} s | total turn ${total.toFixed(0)} deg | peak move ${Math.max(...lin).toFixed(2)} studs/s | first/last step ${ang[0].toFixed(1)} / ${ang[n - 1].toFixed(1)} deg/s`);
}
