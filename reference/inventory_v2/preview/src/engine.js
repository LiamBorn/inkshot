/* INKWAVE Lobby HUD motion preview — core engine (copied from reference/hud_redesign/preview/src/engine.js).
   A deterministic canvas renderer: renderAt(scene, t) draws the HUD exactly as it would look `t` seconds into a
   scene. Every animation is a pure function of time, so the same frame can be recorded to video, shown live, or
   frozen for a still. The motion curves are straight ports of the game's InkSplat kit
   (StarterPlayerScripts.Client.UI.InkSplat, TimeScale 4 = the 1/4 speed you picked on 2026-10-09). */
"use strict";

const W = 1920, H = 1080;
const OUTLINE = [10, 7, 18];
const WHITE = [255, 255, 255];
const BLACK = [0, 0, 0];
const YELLOW = [255, 226, 64];
const RED = [238, 42, 70];
const INK = { mine: [255, 138, 20], enemy: [47, 91, 255] }; // Tangerine vs Cobalt (TeamConfig palette 1)

// ---------------------------------------------------------------------------------------------- maths
const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
const lerp = (a, b, u) => a + (b - a) * u;
const outQuart = (u) => 1 - Math.pow(1 - u, 4);
const outCubic = (u) => 1 - Math.pow(1 - u, 3);
const outQuint = (u) => 1 - Math.pow(1 - u, 5);
const inOutSine = (u) => -(Math.cos(Math.PI * u) - 1) / 2;
const outBack = (u, s = 1.70158) => 1 + (s + 1) * Math.pow(u - 1, 3) + s * Math.pow(u - 1, 2);
const smooth = (u) => u * u * (3 - 2 * u);
const mix = (c1, c2, u) => [lerp(c1[0], c2[0], u), lerp(c1[1], c2[1], u), lerp(c1[2], c2[2], u)];
const lighten = (c, a) => mix(c, WHITE, a);
const darken = (c, a) => mix(c, BLACK, a);
const rgba = (c, a = 1) => `rgba(${Math.round(c[0])},${Math.round(c[1])},${Math.round(c[2])},${a})`;

// ---------------------------------------------------------------------------------------------- InkSplat kit
// Exact ports of InkSplat.lua (reference/ui_motion/build/new/InkSplat.lua, checksum 477999377).
const Kit = {
  TimeScale: 4,
  Presets: {
    Splat: { From: 0.2, Peak: 1.12, Hit: 0.09, Settle: 0.14, Turn: 24 },
    Panel: { From: 0.6, Peak: 1.04, Hit: 0.1, Settle: 0.14, Turn: 4 },
    Stamp: { From: 1.6, Peak: 0.96, Hit: 0.08, Settle: 0.1, Turn: 6 },
    Dot: { From: 0, Peak: 1.15, Hit: 0.06, Settle: 0.08, Turn: 0 },
    Wipe: { From: 0.3, Peak: 1.06, Hit: 0.1, Settle: 0.1, Turn: 16 },
  },
  land(t, p, sign = 1, from) {
    const tp = t / Kit.TimeScale;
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
  },
  landEnd: (p) => (p.Hit + p.Settle) * Kit.TimeScale,
  dry(t) {
    const tp = t / Kit.TimeScale;
    if (tp <= 0) return { s: 1, r: 0, a: 1 };
    let u = clamp(tp / 0.16, 0, 1);
    u *= u;
    return { s: 1 - 0.15 * u, r: 0, a: 1 - u };
  },
  dryEnd: () => 0.16 * Kit.TimeScale,
  punch(t, peak = 1.12) {
    const tp = t / Kit.TimeScale;
    if (tp <= 0 || tp >= 0.22) return 1;
    if (tp < 0.06) return lerp(1, peak, outQuart(tp / 0.06));
    return lerp(peak, 1, outCubic((tp - 0.06) / 0.16));
  },
  punchEnd: () => 0.22 * Kit.TimeScale,
  burst(t) {
    const tp = t / Kit.TimeScale;
    if (tp <= 0 || tp >= 0.4) return { s: 1, a: 0 };
    if (tp < 0.08) return { s: lerp(0.35, 1, outQuart(tp / 0.08)), a: 0.9 * clamp(tp / 0.03, 0, 1) };
    const u = clamp((tp - 0.08) / 0.32, 0, 1);
    return { s: lerp(1, 1.12, outCubic(u)), a: 0.9 * (1 - u * u) };
  },
  // plan PLAN.md §2.2 "Press": 0.93 -> 1.06 -> 1 (not built in the kit yet; same curve family)
  press(t) {
    const tp = t / Kit.TimeScale;
    if (tp <= 0 || tp >= 0.26) return 1;
    if (tp < 0.05) return lerp(1, 0.93, outQuart(tp / 0.05));
    if (tp < 0.12) return lerp(0.93, 1.06, outQuart((tp - 0.05) / 0.07));
    return lerp(1.06, 1, outCubic((tp - 0.12) / 0.14));
  },
  rng(seed) {
    let s = Math.floor(seed) % 2147483647;
    if (s <= 0) s += 2147483646;
    return () => { s = (s * 48271) % 2147483647; return s / 2147483647; };
  },
  drops(count, o = {}, seed = 1) {
    const next = Kit.rng(seed);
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
  },
  drop(t, d, radius, o = {}) {
    const tp = t / Kit.TimeScale - d.Delay;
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
      w: d.Size * grow * stretch, h: d.Size * grow / Math.sqrt(stretch), rot: d.Angle, a: alpha,
    };
  },
};
// spring used by the live kill feed (GameplayScreen._stepFeed): critically damped, 14/s
const springX = (age, from, to, w = 14) => to + (from - to) * (1 + w * age) * Math.exp(-w * age);

// ---------------------------------------------------------------------------------------------- assets
const IMG = {};
const _tintCache = new Map();
function loadAssets(map) {
  return Promise.all(Object.entries(map).map(([k, url]) => new Promise((res, rej) => {
    const im = new Image();
    im.onload = () => { IMG[k] = im; res(); };
    im.onerror = () => rej(new Error("asset " + k));
    im.src = url;
  })));
}
function canvasOf(w, h) { const c = document.createElement("canvas"); c.width = Math.max(1, Math.round(w)); c.height = Math.max(1, Math.round(h)); return c; }
// White art coloured like UiFx.Gradient (a vertical light -> colour -> dark shade, multiplied).
function shade(name, color, amount = 0.18) {
  const key = name + "|s|" + color.map(Math.round).join(",") + "|" + amount;
  if (_tintCache.has(key)) return _tintCache.get(key);
  const im = IMG[name];
  const c = canvasOf(im.width, im.height), g = c.getContext("2d");
  g.drawImage(im, 0, 0);
  g.globalCompositeOperation = "multiply";
  const gr = g.createLinearGradient(0, 0, 0, c.height);
  gr.addColorStop(0, rgba(lighten(color, amount)));
  gr.addColorStop(0.5, rgba(color));
  gr.addColorStop(1, rgba(darken(color, amount)));
  g.fillStyle = gr; g.fillRect(0, 0, c.width, c.height);
  g.globalCompositeOperation = "destination-in";
  g.drawImage(im, 0, 0);
  _tintCache.set(key, c);
  return c;
}
// White art times one colour (ImageColor3).
function flat(name, color) {
  const key = name + "|f|" + color.map(Math.round).join(",");
  if (_tintCache.has(key)) return _tintCache.get(key);
  const im = IMG[name];
  const c = canvasOf(im.width, im.height), g = c.getContext("2d");
  g.drawImage(im, 0, 0);
  g.globalCompositeOperation = "multiply";
  g.fillStyle = rgba(color); g.fillRect(0, 0, c.width, c.height);
  g.globalCompositeOperation = "destination-in";
  g.drawImage(im, 0, 0);
  _tintCache.set(key, c);
  return c;
}
// A solid silhouette of the art (for shades, shadows and masks).
function silhouette(name, color) {
  const key = name + "|sil|" + color.map(Math.round).join(",");
  if (_tintCache.has(key)) return _tintCache.get(key);
  const im = IMG[name];
  const c = canvasOf(im.width, im.height), g = c.getContext("2d");
  g.drawImage(im, 0, 0);
  g.globalCompositeOperation = "source-in";
  g.fillStyle = rgba(color); g.fillRect(0, 0, c.width, c.height);
  _tintCache.set(key, c);
  return c;
}

// ---------------------------------------------------------------------------------------------- drawing
let ctx = null;
const FONT = "FredokaOne";
function setCtx(c) { ctx = c; }
// Draw `fn` scaled / turned / faded about (cx, cy) — like a Roblox part with AnchorPoint 0.5 and a UIScale.
function around(cx, cy, scale, rotDeg, alpha, fn) {
  if (alpha <= 0.001 || scale <= 0.001) return;
  ctx.save();
  ctx.translate(cx, cy);
  if (rotDeg) ctx.rotate(rotDeg * Math.PI / 180);
  if (scale !== 1) ctx.scale(scale, scale);
  ctx.translate(-cx, -cy);
  ctx.globalAlpha *= alpha;
  fn();
  ctx.restore();
}
function pose(cx, cy, p, fn) { around(cx, cy, p.s === undefined ? 1 : p.s, p.r || 0, p.a === undefined ? 1 : p.a, fn); }
function img(src, x, y, w, h, alpha = 1) {
  if (alpha <= 0.001) return;
  const s = typeof src === "string" ? IMG[src] : src;
  if (!s) return;
  const a = ctx.globalAlpha; ctx.globalAlpha = a * alpha;
  ctx.drawImage(s, x, y, w, h);
  ctx.globalAlpha = a;
}
// Fit art into a box keeping its aspect (ScaleType Fit), centred.
function imgFit(src, x, y, w, h, alpha = 1) {
  const s = typeof src === "string" ? IMG[src] : src;
  if (!s) return;
  const k = Math.min(w / s.width, h / s.height);
  const dw = s.width * k, dh = s.height * k;
  img(s, x + (w - dw) / 2, y + (h - dh) / 2, dw, dh, alpha);
}
function rr(x, y, w, h, r) {
  r = Math.min(r, w / 2, h / 2);
  ctx.beginPath();
  ctx.moveTo(x + r, y);
  ctx.arcTo(x + w, y, x + w, y + h, r);
  ctx.arcTo(x + w, y + h, x, y + h, r);
  ctx.arcTo(x, y + h, x, y, r);
  ctx.arcTo(x, y, x + w, y, r);
  ctx.closePath();
}
function vgrad(y0, y1, stops) {
  const g = ctx.createLinearGradient(0, y0, 0, y1);
  for (const [at, c, a] of stops) g.addColorStop(at, rgba(c, a === undefined ? 1 : a));
  return g;
}
// A native rounded frame: fill gradient, outer UIStroke, flat UIShadow (offset, spread), inner white outline.
function panel(x, y, w, h, o = {}) {
  const r = o.r === undefined ? h / 2 : o.r;
  if (o.shadow) {
    const sp = o.shadow.spread || 0;
    rr(x - sp / 2, y - sp / 2 + (o.shadow.dy || 0), w + sp, h + sp, r + sp / 2);
    ctx.fillStyle = rgba(o.shadow.color || BLACK, o.shadow.a === undefined ? 0.5 : o.shadow.a);
    ctx.fill();
  }
  if (o.stroke) {
    const t = o.stroke.w;
    rr(x - t, y - t, w + 2 * t, h + 2 * t, r + t);
    ctx.fillStyle = rgba(o.stroke.color || OUTLINE, o.stroke.a === undefined ? 1 : o.stroke.a);
    ctx.fill();
  }
  rr(x, y, w, h, r);
  ctx.fillStyle = o.fill || vgrad(y, y + h, [[0, [42, 34, 70], 0.5], [1, [21, 16, 41], 0.5]]);
  ctx.fill();
  if (o.inner) {
    const t = o.inner.w || 2;
    rr(x + t / 2 + (o.inner.inset || 0), y + t / 2 + (o.inner.inset || 0), w - t - 2 * (o.inner.inset || 0), h - t - 2 * (o.inner.inset || 0), Math.max(0, r - t / 2 - (o.inner.inset || 0)));
    ctx.lineWidth = t;
    ctx.strokeStyle = rgba(o.inner.color || WHITE, o.inner.a === undefined ? 0.5 : o.inner.a);
    ctx.stroke();
  }
}
// The keycap look (Controls / KeyBar / abilities): white-to-lavender gradient, dark outline, purple drop shadow.
function keycap(x, y, w, h, label, o = {}) {
  const press = o.press || 0; // 0 .. 1 (the cap sinks into its shadow)
  const sh = (o.shadowDy === undefined ? 3 : o.shadowDy);
  const dy = sh * press;
  const r = o.r === undefined ? Math.min(w, h) * 0.22 : o.r;
  // shadow
  rr(x - 3, y - 3 + sh, w + 6, h + 6, r + 3);
  ctx.fillStyle = rgba([93, 86, 126], 1);
  ctx.fill();
  ctx.save();
  ctx.translate(0, dy);
  rr(x - 3, y - 3, w + 6, h + 6, r + 3);
  ctx.fillStyle = rgba(OUTLINE); ctx.fill();
  rr(x, y, w, h, r);
  ctx.fillStyle = vgrad(y, y + h, [[0, press > 0 ? [236, 233, 248] : WHITE], [1, press > 0 ? [205, 200, 228] : [222, 218, 240]]]);
  ctx.fill();
  text(label, x + w * 0.06, y + h * 0.17, w * 0.88, h * 0.66, { color: [28, 23, 51], align: "center", fit: true });
  ctx.restore();
}

// ---------------------------------------------------------------------------------------------- text
// Roblox TextScaled with FredokaOne: TextSize is the line height (1.21 em), ascent 0.974 em.
const _measure = new Map();
function textWidth(str, em) {
  const key = str;
  let w1 = _measure.get(key);
  if (w1 === undefined) { ctx.save(); ctx.font = `100px ${FONT}`; w1 = ctx.measureText(str).width / 100; ctx.restore(); _measure.set(key, w1); }
  return w1 * em;
}
function fitEm(str, w, h, maxEm) {
  let em = h / 1.21;
  const tw = textWidth(str, em);
  if (tw > w) em *= w / tw;
  if (maxEm) em = Math.min(em, maxEm);
  return em;
}
/* text(str, x, y, w, h, o): o.color | o.gradient [[at,color],...], o.stroke (UIStroke thickness), o.strokeColor,
   o.shadow (dy of the designer's dark Shadow copy), o.align left|center|right, o.alpha, o.em (fixed em size),
   o.reveal (0..1 decode: characters ahead drawn dark). */
function text(str, x, y, w, h, o = {}) {
  if (!str) return;
  const a0 = o.alpha === undefined ? 1 : o.alpha;
  if (a0 <= 0.001) return;
  const em = o.em || fitEm(str, w, h, o.maxEm);
  const tw = textWidth(str, em);
  let tx = x;
  if (o.align === "center" || o.align === undefined) tx = x + (w - tw) / 2;
  else if (o.align === "right") tx = x + w - tw;
  const lineH = em * 1.21;
  const base = y + (h - lineH) / 2 + em * 0.974 + (o.dy || 0);
  ctx.save();
  ctx.globalAlpha *= a0;
  ctx.font = `${em}px ${FONT}`;
  ctx.textBaseline = "alphabetic";
  ctx.lineJoin = "round";
  ctx.miterLimit = 2;
  const stroke = o.stroke || 0;
  const sc = o.strokeColor || OUTLINE;
  if (o.shadow) {
    if (stroke) { ctx.lineWidth = stroke * 2; ctx.strokeStyle = rgba(sc); ctx.strokeText(str, tx, base + o.shadow); }
    ctx.fillStyle = rgba(sc); ctx.fillText(str, tx, base + o.shadow);
  }
  if (stroke) { ctx.lineWidth = stroke * 2; ctx.strokeStyle = rgba(sc); ctx.strokeText(str, tx, base); }
  let fill;
  if (o.gradient) {
    const g = ctx.createLinearGradient(0, base - em * 0.8, 0, base + em * 0.1);
    for (const [at, c] of o.gradient) g.addColorStop(at, rgba(c));
    fill = g;
  } else fill = rgba(o.color || WHITE, o.colorAlpha === undefined ? 1 : o.colorAlpha);
  if (o.reveal !== undefined && o.reveal < 1) {
    // the points feed's decode: letters ahead of the cursor are drawn dark, then turn into the real fill
    const n = str.length, k = Math.floor(n * clamp(o.reveal, 0, 1));
    const head = str.slice(0, k);
    ctx.fillStyle = fill; ctx.fillText(head, tx, base);
    ctx.fillStyle = rgba([60, 48, 90]); ctx.fillText(str.slice(k), tx + textWidth(head, em), base);
  } else {
    ctx.fillStyle = fill; ctx.fillText(str, tx, base);
  }
  ctx.restore();
  return { x: tx, w: tw, em };
}

// ---------------------------------------------------------------------------------------------- droplets & bursts
// A spray as the kit throws it: round ink drops flying out from a splat's edge, stopping, then drying.
function drawSpray(T, sp) {
  const age = T - sp.t0;
  if (age < 0 || age > 3.5) return;
  const drops = sp._drops || (sp._drops = Kit.drops(sp.count, sp.o || {}, sp.seed || 7));
  for (const d of drops) {
    const p = Kit.drop(age, d, sp.radius, sp.o || {});
    if (!p) continue;
    ctx.save();
    ctx.globalAlpha *= p.a;
    ctx.translate(sp.cx + p.x, sp.cy + p.y);
    ctx.rotate(p.rot);
    ctx.beginPath();
    ctx.ellipse(0, 0, p.w / 2 + 1.5, p.h / 2 + 1.5, 0, 0, Math.PI * 2);
    ctx.fillStyle = rgba(darken(sp.color, 0.55), 0.55); ctx.fill();
    ctx.beginPath();
    ctx.ellipse(0, 0, p.w / 2, p.h / 2, 0, 0, Math.PI * 2);
    ctx.fillStyle = rgba(sp.color); ctx.fill();
    ctx.beginPath();
    ctx.ellipse(-p.w * 0.14, -p.h * 0.18, p.w * 0.16, p.h * 0.14, 0, 0, Math.PI * 2);
    ctx.fillStyle = rgba(WHITE, 0.55); ctx.fill();
    ctx.restore();
  }
}
// Ink bursting behind a reacting part (the kit's burst on one of the five white splats).
function drawBurst(T, b) {
  const p = Kit.burst(T - b.t0);
  if (p.a <= 0.002) return;
  const art = shade(b.art || "splat3", b.color, 0.12);
  around(b.cx, b.cy, p.s, b.rot || 0, p.a, () => img(art, b.cx - b.size / 2, b.cy - b.size / 2, b.size, b.size));
}
// One white band sweeping across art (UiFx.Shine: a copy of the image under a moving gradient).
function drawShine(T, s, artName, x, y, w, h) {
  const age = T - s.t0;
  const dur = s.dur || 0.5;
  if (age < 0 || age > dur) return;
  const u = inOutSine(age / dur);
  const c = canvasOf(w, h), g = c.getContext("2d");
  const src = typeof artName === "string" ? IMG[artName] : artName;
  g.drawImage(src, 0, 0, w, h);
  g.globalCompositeOperation = "source-in";
  const band = w * (s.width || 0.16);
  const cx = lerp(-band * 2, w + band * 2, u);
  const gr = g.createLinearGradient(cx - band, 0, cx + band, h * 0.35);
  gr.addColorStop(0, "rgba(255,255,255,0)");
  gr.addColorStop(0.5, `rgba(255,255,255,${s.strength || 0.75})`);
  gr.addColorStop(1, "rgba(255,255,255,0)");
  g.fillStyle = gr; g.fillRect(0, 0, w, h);
  ctx.drawImage(c, x, y);
}
