// Motion kit for the preview: a port of the game's UI motion so the mockup moves like InkShot.
//  * InkSplat presets (Client.UI.InkSplat): Splat / Panel / Stamp / Dot / Wipe, TimeScale 4 — entrances land fast,
//    overshoot once, throw droplets, then sit still; exits "dry" (scale 1 -> 0.85, alpha -> 0, ease-in).
//  * Feedback runs at full speed (UiFx buttons 1.04 / 0.95, Lobby Hud.Motion press 0.93 -> 1.06 -> 1).
//  * Spray droplets, ink bursts, count-ups, shines and the "soon" wobble.
export const TIME_SCALE = 4;

export const PRESETS = {
  Splat: { from: 0.2, peak: 1.12, hit: 0.09, settle: 0.14, turn: 24 },
  Panel: { from: 0.6, peak: 1.04, hit: 0.1, settle: 0.14, turn: 4 },
  Stamp: { from: 1.6, peak: 0.96, hit: 0.08, settle: 0.1, turn: 6 },
  Dot: { from: 0, peak: 1.15, hit: 0.06, settle: 0.08, turn: 0 },
  Wipe: { from: 0.3, peak: 1.06, hit: 0.1, settle: 0.1, turn: 16 },
};

export const ease = {
  linear: (t) => t,
  inQuad: (t) => t * t,
  outQuad: (t) => 1 - (1 - t) * (1 - t),
  outCubic: (t) => 1 - Math.pow(1 - t, 3),
  outQuart: (t) => 1 - Math.pow(1 - t, 4),
  inOutSine: (t) => -(Math.cos(Math.PI * t) - 1) / 2,
  outBack: (s = 1.70158) => (t) => 1 + (s + 1) * Math.pow(t - 1, 3) + s * Math.pow(t - 1, 2),
};
const clamp01 = (x) => Math.max(0, Math.min(1, x));
const lerp = (a, b, t) => a + (b - a) * t;

// ---- scheduler ------------------------------------------------------------------------------------------
const jobs = new Set();
let last = performance.now();
export let SPEED = 1; // global multiplier for "slow-mo" in the preview controls
export function setSpeed(s) { SPEED = s; }
function frame(now) {
  const dt = Math.min(0.1, (now - last) / 1000) * SPEED;
  last = now;
  for (const j of [...jobs]) {
    j.t += dt;
    if (j.t < 0) continue;
    const done = j.step(j.t, dt) === true;
    if (done) { jobs.delete(j); j.resolve(); }
  }
  requestAnimationFrame(frame);
}
requestAnimationFrame(frame);

// run(step, delay): step(t, dt) returns true when finished. Returns a promise.
export function run(step, delay = 0) {
  let resolve; const p = new Promise((r) => (resolve = r));
  const j = { t: -delay, step, resolve };
  jobs.add(j);
  p.cancel = () => { jobs.delete(j); resolve(); };
  return p;
}
export const wait = (s) => run((t) => t >= s);
export function tween(dur, fn, { delay = 0, ease: e = ease.outQuad } = {}) {
  return run((t) => { const u = clamp01(t / dur); fn(e(u), u); return u >= 1; }, delay);
}

// ---- per-element pose (one transform per element, like "one UIScale per object") --------------------------
const poses = new WeakMap();
function pose(el) {
  let p = poses.get(el);
  if (!p) { p = { s: 1, sx: 1, sy: 1, r: 0, x: 0, y: 0, o: 1, base: el.dataset.base || "" }; poses.set(el, p); }
  return p;
}
export function apply(el) {
  const p = pose(el);
  el.style.transform = `${p.base} translate(${p.x}px, ${p.y}px) rotate(${p.r}deg) scale(${p.s * p.sx}, ${p.s * p.sy})`;
  el.style.opacity = p.o;
}
export function set(el, values) { Object.assign(pose(el), values); apply(el); }
export function get(el) { return pose(el); }

// InkSplat.land: From -> Peak by Hit (outQuart, rotation -Turn*sign -> 15 %), then Peak -> 1 (outCubic, rotation -> 0).
export function land(el, preset = "Panel", { delay = 0, sign = 1, from, scale = 1 } = {}) {
  const P = PRESETS[preset];
  const f = from ?? P.from;
  const hit = P.hit * TIME_SCALE, settle = P.settle * TIME_SCALE, fade = 0.04 * TIME_SCALE / scale;
  const h = hit / scale, st = settle / scale;
  set(el, { s: f, r: -P.turn * sign, o: 0 });
  el.style.visibility = "visible";
  return run((t) => {
    const p = pose(el);
    if (t < h) { const u = ease.outQuart(t / h); p.s = lerp(f, P.peak, u); p.r = lerp(-P.turn * sign, -P.turn * sign * 0.15, u); }
    else { const u = ease.outCubic(clamp01((t - h) / st)); p.s = lerp(P.peak, 1, u); p.r = lerp(-P.turn * sign * 0.15, 0, u); }
    p.o = clamp01(t / fade);
    apply(el);
    return t >= h + st;
  }, delay);
}
// InkSplat.dry: 0.16 plan seconds; scale 1 -> 0.85, alpha 1 -> 0 on u^2.
export function dry(el, { delay = 0, scale = 1, hide = true } = {}) {
  const dur = 0.16 * TIME_SCALE / scale;
  const s0 = pose(el).s;
  return run((t) => {
    const u = clamp01(t / dur), e = u * u, p = pose(el);
    p.s = lerp(s0, 0.85 * s0, e); p.o = 1 - e; apply(el);
    if (u >= 1 && hide) el.style.visibility = "hidden";
    return u >= 1;
  }, delay);
}
// InkSplat.punch (kit speed by default; scale = speed-up factor for feedback)
export function punch(el, peak = 1.12, { scale = 1, delay = 0 } = {}) {
  const up = 0.06 * TIME_SCALE / scale, down = 0.16 * TIME_SCALE / scale;
  return run((t) => {
    const p = pose(el);
    p.s = t < up ? lerp(1, peak, ease.outQuart(t / up)) : lerp(peak, 1, ease.outCubic(clamp01((t - up) / down)));
    apply(el);
    return t >= up + down;
  }, delay);
}
// Lobby Hud.Motion press: 0.93 (0.05 s outQuart) -> 1.06 (0.07 s) -> 1 (0.14 s outCubic), full speed.
export function press(el) {
  return run((t) => {
    const p = pose(el);
    if (t < 0.05) p.s = lerp(1, 0.93, ease.outQuart(t / 0.05));
    else if (t < 0.12) p.s = lerp(0.93, 1.06, ease.outQuad((t - 0.05) / 0.07));
    else p.s = lerp(1.06, 1, ease.outCubic(clamp01((t - 0.12) / 0.14)));
    apply(el);
    return t >= 0.26;
  });
}
// Common.wobble ("soon" / refusal): rotation 7, -6, 4, -2, 0 degrees, 0.06 s each, sine out.
export function wobble(el) {
  const keys = [0, 7, -6, 4, -2, 0];
  return run((t) => {
    const i = Math.min(keys.length - 2, Math.floor(t / 0.06)), u = clamp01((t - i * 0.06) / 0.06);
    pose(el).r = lerp(keys[i], keys[i + 1], Math.sin((u * Math.PI) / 2)); apply(el);
    return t >= 0.3;
  });
}
// UiFx hover scale (1.04 in 0.16 s Quad Out, back in 0.14 s)
export function hoverable(el, { scale = 1.04 } = {}) {
  let job;
  const to = (target, dur) => { job?.cancel?.(); const s0 = pose(el).s; job = tween(dur, (e) => { pose(el).s = lerp(s0, target, e); apply(el); }); };
  el.addEventListener("pointerenter", () => to(scale, 0.16));
  el.addEventListener("pointerleave", () => to(1, 0.14));
}

// Count a number up/down into a text node (coins 0.6 s Quad Out; StatsCard 0.35 s cubic out).
export function count(el, from, to, dur = 0.6, f = (v) => Math.round(v).toLocaleString("en-US"), e = ease.outQuad) {
  el.textContent = f(from);
  return tween(dur, (k) => { el.textContent = f(lerp(from, to, k)); }, { ease: e });
}

// ---- ink FX on an overlay layer -----------------------------------------------------------------------------
let FX; export function fxLayer(el) { FX = el; }
const SPLAT_PATHS = [
  "M50 8c9 0 10 14 18 13s12-9 17-2-4 15 2 21 16 3 15 13-14 7-15 15 9 15 1 20-14-6-20 1-6 15-17 15-9-12-17-13-13 9-19 3 3-14-3-19-17-3-17-13 13-10 13-17-13-11-6-18 15 1 18-6-1-14 5-17 9 6 13 0 3-15 11-15z",
  "M52 6c7 1 6 15 14 16s15-11 21-5-6 14 0 20 18 5 17 14-16 6-16 13 12 17 3 21-12-9-19-3-4 18-16 17-6-13-15-14-15 10-20 3 7-13 1-18-19 1-19-9 15-9 14-16-15-13-7-19 15 4 19-3-3-15 4-18 10 8 16 3 5-16 13-16z",
];
// Ink burst behind a reacting part: 0.35 -> 1 in 0.08 (outQuart, alpha 0.9), then -> 1.12 while fading (kit speed).
export function burst(x, y, size, color, { delay = 0, alpha = 0.9 } = {}) {
  const el = document.createElement("div");
  el.className = "fx-burst";
  el.innerHTML = `<svg viewBox="0 0 100 100"><path d="${SPLAT_PATHS[(Math.random() * 2) | 0]}" fill="${color}"/></svg>`;
  Object.assign(el.style, { left: x - size / 2 + "px", top: y - size / 2 + "px", width: size + "px", height: size + "px" });
  FX.appendChild(el);
  const rot = Math.random() * 360;
  const a = 0.08 * TIME_SCALE, b = 0.32 * TIME_SCALE;
  return run((t) => {
    let s, o;
    if (t < a) { const u = ease.outQuart(t / a); s = lerp(0.35, 1, u); o = alpha * u; }
    else { const u = clamp01((t - a) / b); s = lerp(1, 1.12, ease.outCubic(u)); o = alpha * (1 - u); }
    el.style.transform = `rotate(${rot}deg) scale(${s})`; el.style.opacity = o;
    if (t >= a + b) { el.remove(); return true; }
  }, delay);
}
// Spray:Launch — droplets from a point: Count 8, Distance 0.15-0.55 (of `radius`), Size 12-26 px, drag 14,
// hold 0.35 (+0-0.2), fade 0.3; stretched along their flight.
export function spray(x, y, color, { count = 8, radius = 120, size = [12, 26], dist = [0.45, 1.25], gravity = 0, delay = 0, up = false } = {}) {
  for (let i = 0; i < count; i++) {
    const el = document.createElement("div");
    el.className = "fx-drop";
    const d = lerp(size[0], size[1], Math.random());
    Object.assign(el.style, { width: d + "px", height: d + "px", background: color, left: x - d / 2 + "px", top: y - d / 2 + "px", opacity: 0 });
    FX.appendChild(el);
    let ang = (i / count) * Math.PI * 2 + Math.random() * 0.6;
    if (up) ang = -Math.PI / 2 + (Math.random() - 0.5) * 2.2;
    const speed = radius * lerp(dist[0], dist[1], Math.random()) * 14 / 2.2;
    let vx = Math.cos(ang) * speed, vy = Math.sin(ang) * speed, px = 0, py = 0;
    const hold = 0.35 + Math.random() * 0.2, fade = 0.3;
    run((t, dt) => {
      vx *= Math.exp(-14 * dt * 0.55); vy = vy * Math.exp(-14 * dt * 0.55) + gravity * dt;
      px += vx * dt; py += vy * dt;
      const sp = Math.hypot(vx, vy), stretch = 1 + Math.min(1.4, sp / 900);
      const o = t < hold ? 1 : 1 - clamp01((t - hold) / fade);
      el.style.opacity = o;
      el.style.transform = `translate(${px}px, ${py}px) rotate(${Math.atan2(vy, vx)}rad) scale(${stretch}, ${1 / Math.sqrt(stretch)})`;
      if (t > hold + fade) { el.remove(); return true; }
    }, delay + Math.random() * 0.03);
  }
}
// A big centred stamp word ("UNLOCKED!", "EQUIPPED!") that lands with Stamp and dries after `hold`.
export async function stampWord(text, x, y, { color = "#aeee22", size = 120, rot = -6, hold = 1.0 } = {}) {
  const el = document.createElement("div");
  el.className = "fx-stamp t-stroke";
  el.textContent = text;
  Object.assign(el.style, { left: x + "px", top: y + "px", fontSize: size + "px", color });
  el.dataset.base = `translate(-50%, -50%) rotate(${rot}deg)`;
  FX.appendChild(el);
  await land(el, "Stamp", { from: 1.8, scale: 1.6 });
  await wait(hold);
  await dry(el, { scale: 1.6 });
  el.remove();
}
// One white shine pass across an element (HudMotion.Shine: 0.5-0.55 s, width 0.16-0.2, in-out sine).
export function shine(el, { dur = 0.55, strength = 0.6 } = {}) {
  let s = el.querySelector(":scope > .fx-shine");
  if (!s) { s = document.createElement("div"); s.className = "fx-shine"; el.appendChild(s); }
  s.style.setProperty("--a", strength);
  return tween(dur, (e) => { s.style.setProperty("--p", lerp(-60, 160, e) + "%"); }, { ease: ease.inOutSine });
}
// Coins flying from one point to another along an arc (a coin spend / gain).
export function coinFlight(fromX, fromY, toX, toY, { count = 9, img = "art/coin.webp", size = 44 } = {}) {
  const ps = [];
  for (let i = 0; i < count; i++) {
    const el = document.createElement("img");
    el.src = img; el.className = "fx-coin";
    Object.assign(el.style, { width: size + "px", height: size + "px", left: fromX - size / 2 + "px", top: fromY - size / 2 + "px" });
    FX.appendChild(el);
    const lift = 120 + Math.random() * 160, side = (Math.random() - 0.5) * 220, dur = 0.55 + Math.random() * 0.2;
    ps.push(run((t) => {
      const u = clamp01(t / dur), e = ease.inOutSine(u);
      const x = lerp(0, toX - fromX, e) + side * Math.sin(Math.PI * u);
      const y = lerp(0, toY - fromY, e) - lift * Math.sin(Math.PI * u);
      el.style.transform = `translate(${x}px, ${y}px) rotate(${u * 540}deg) scale(${1 - 0.35 * u})`;
      el.style.opacity = u > 0.9 ? 1 - (u - 0.9) * 10 : 1;
      if (u >= 1) { el.remove(); return true; }
    }, i * 0.045));
  }
  return Promise.all(ps);
}
