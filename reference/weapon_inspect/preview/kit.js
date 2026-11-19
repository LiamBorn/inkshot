// Motion curves for the GameplayHUDNew preview (copied from the GameplayNew preview, plus Spring + blobPath).
// The InkSplat functions are straight ports of the game's StarterPlayerScripts.Client.UI.InkSplat (the same port the
// HUD redesign preview used, reference/hud_redesign/preview/src/engine.js). Every curve takes the time since its
// event and a time scale: 4 = the game's 1/4-speed ink look (InkSplat.TimeScale), 1 = full speed (feedback).
export const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
export const lerp = (a, b, u) => a + (b - a) * u;
export const outQuart = (u) => 1 - Math.pow(1 - u, 4);
export const outCubic = (u) => 1 - Math.pow(1 - u, 3);
export const inCubic = (u) => u * u * u;
export const inOutSine = (u) => -(Math.cos(Math.PI * u) - 1) / 2;
export const outBack = (u, s = 1.70158) => 1 + (s + 1) * Math.pow(u - 1, 3) + s * Math.pow(u - 1, 2);

export const Presets = {
  Splat: { From: 0.2, Peak: 1.12, Hit: 0.09, Settle: 0.14, Turn: 24 },
  Panel: { From: 0.6, Peak: 1.04, Hit: 0.1, Settle: 0.14, Turn: 4 },
  Stamp: { From: 1.6, Peak: 0.96, Hit: 0.08, Settle: 0.1, Turn: 6 },
  Dot: { From: 0, Peak: 1.15, Hit: 0.06, Settle: 0.08, Turn: 0 },
  Wipe: { From: 0.3, Peak: 1.06, Hit: 0.1, Settle: 0.1, Turn: 16 },
};

// land: a part splats on. Returns scale, rotation (degrees) and alpha.
export function land(t, p, ts = 4, sign = 1, from) {
  const tp = t / ts;
  const start = from !== undefined ? from : p.From;
  const turn = -p.Turn * sign;
  if (tp <= 0) return { s: start, r: turn, a: 0 };
  const a = clamp(tp / 0.04, 0, 1);
  if (tp < p.Hit) {
    const u = outQuart(tp / p.Hit);
    return { s: lerp(start, p.Peak, u), r: turn * (1 - 0.85 * u), a };
  }
  const u = outCubic(clamp((tp - p.Hit) / p.Settle, 0, 1));
  return { s: lerp(p.Peak, 1, u), r: turn * 0.15 * (1 - u), a };
}
export const landEnd = (p, ts = 4) => (p.Hit + p.Settle) * ts;

// dry: a part shrinks a little and fades away.
export function dry(t, ts = 4) {
  const tp = t / ts;
  if (tp <= 0) return { s: 1, a: 1 };
  let u = clamp(tp / 0.16, 0, 1);
  u *= u;
  return { s: 1 - 0.15 * u, a: 1 - u };
}
export const dryEnd = (ts = 4) => 0.16 * ts;

// punch: a quick swell and settle (scale only).
export function punch(t, peak = 1.12, ts = 4) {
  const tp = t / ts;
  if (tp <= 0 || tp >= 0.22) return 1;
  if (tp < 0.06) return lerp(1, peak, outQuart(tp / 0.06));
  return lerp(peak, 1, outCubic((tp - 0.06) / 0.16));
}

// burst: an ink ring that pops out and fades.
export function burst(t, ts = 4) {
  const tp = t / ts;
  if (tp <= 0 || tp >= 0.4) return { s: 1, a: 0 };
  if (tp < 0.08) return { s: lerp(0.35, 1, outQuart(tp / 0.08)), a: 0.9 * clamp(tp / 0.03, 0, 1) };
  const u = clamp((tp - 0.08) / 0.32, 0, 1);
  return { s: lerp(1, 1.12, outCubic(u)), a: 0.9 * (1 - u * u) };
}

// press: 0.93 -> 1.06 -> 1 (HudMotion.press).
export function press(t, ts = 1) {
  const tp = t / ts;
  if (tp <= 0 || tp >= 0.26) return 1;
  if (tp < 0.05) return lerp(1, 0.93, outQuart(tp / 0.05));
  if (tp < 0.12) return lerp(0.93, 1.06, outQuart((tp - 0.05) / 0.07));
  return lerp(1.06, 1, outCubic((tp - 0.12) / 0.14));
}

export function rng(seed) {
  let s = Math.floor(seed) % 2147483647;
  if (s <= 0) s += 2147483646;
  return () => { s = (s * 48271) % 2147483647; return s / 2147483647; };
}

// InkSplat.drops / drop: a spray of droplets thrown out from a centre.
export function drops(count, o = {}, seed = 1) {
  const next = rng(seed);
  const arc = o.Arc || 2 * Math.PI;
  const full = arc >= 2 * Math.PI - 1e-6;
  const span = arc / Math.max(count, 1);
  const first = full ? next() * span : (o.Direction || 0) - arc / 2;
  const dist = o.Distance || [0.15, 0.55], size = o.Size || [12, 26], hold = o.Hold || 0.35;
  const list = [];
  for (let i = 1; i <= count; i++) {
    list.push({
      Angle: first + span * (i - 0.5) + (next() - 0.5) * span * 0.7,
      Distance: lerp(dist[0], dist[1], next()),
      Size: lerp(size[0], size[1], next()),
      Delay: next() * 0.025,
      Hold: hold + next() * 0.2,
    });
  }
  return list;
}
export function drop(t, d, radius, o = {}, ts = 4) {
  const tp = t / ts - d.Delay;
  const fade = o.Fade || 0.3;
  if (tp <= 0 || tp >= d.Hold + fade) return null;
  const slow = Math.exp(-(o.Drag || 14) * tp);
  const r = radius * ((o.Start === undefined ? 0.9 : o.Start) + d.Distance * (1 - slow));
  const stretch = 1 + 1.4 * slow;
  let grow = tp < 0.05 ? lerp(0.5, 1, tp / 0.05) : 1;
  let alpha = 1;
  if (tp > d.Hold) { const u = clamp((tp - d.Hold) / fade, 0, 1); alpha = 1 - u; grow *= 1 - 0.5 * u; }
  return {
    x: Math.cos(d.Angle) * r,
    y: Math.sin(d.Angle) * r * (o.Squash || 1) + (o.Gravity || 0) * tp * tp,
    w: d.Size * grow * stretch, h: (d.Size * grow) / Math.sqrt(stretch), rot: (d.Angle * 180) / Math.PI, a: alpha,
  };
}
export const dropEnd = (ts = 4) => (0.35 + 0.2 + 0.3 + 0.025) * ts;

// A value that eases toward a target at a fixed time constant (hover / selection looks).
export class Ease {
  constructor(v = 0, inTime = 0.1, outTime = 0.12) { this.v = v; this.target = v; this.inTime = inTime; this.outTime = outTime; }
  step(dt) {
    const up = this.target > this.v;
    const tau = (up ? this.inTime : this.outTime) / 3;
    this.v += (this.target - this.v) * (1 - Math.exp(-dt / Math.max(tau, 1e-4)));
    if (Math.abs(this.target - this.v) < 1e-4) this.v = this.target;
    return this.v;
  }
}

// A damped spring (fixed 1/240 s sub-steps, so a recording steps it the same way every time).
export class Spring {
  constructor(v = 0, k = 300, c = 20) { this.x = v; this.vel = 0; this.target = v; this.k = k; this.c = c; }
  step(dt) {
    let r = dt;
    while (r > 1e-7) { const h = Math.min(r, 1 / 240); const a = -this.k * (this.x - this.target) - this.c * this.vel; this.vel += a * h; this.x += this.vel * h; r -= h; }
    return this.x;
  }
  set(v) { this.x = v; this.vel = 0; this.target = v; return this; }
}

// A closed slime blob outline (SVG path) around (0,0): radius r with soft bumps; seed picks the bumps.
export function blobPath(r, seed = 1, bumps = 7, wob = 0.16, n = 28) {
  const next = rng(seed * 97 + 13);
  const ph = next() * Math.PI * 2, ph2 = next() * Math.PI * 2;
  const pts = [];
  for (let i = 0; i < n; i++) {
    const a = (i / n) * Math.PI * 2;
    const k = 1 + wob * Math.sin(a * bumps + ph) + wob * 0.5 * Math.sin(a * (bumps + 3) + ph2) + (next() - 0.5) * wob * 0.5;
    pts.push([Math.cos(a) * r * k, Math.sin(a) * r * k]);
  }
  let d = `M${pts[0][0].toFixed(1)},${pts[0][1].toFixed(1)}`;
  for (let i = 0; i < n; i++) {
    const p0 = pts[(i - 1 + n) % n], p1 = pts[i], p2 = pts[(i + 1) % n], p3 = pts[(i + 2) % n];
    const c1 = [p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6], c2 = [p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6];
    d += `C${c1[0].toFixed(1)},${c1[1].toFixed(1)} ${c2[0].toFixed(1)},${c2[1].toFixed(1)} ${p2[0].toFixed(1)},${p2[1].toFixed(1)}`;
  }
  return d + "Z";
}
