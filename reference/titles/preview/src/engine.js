// Name tag preview engine: deterministic (every frame is a pure function of time t), so the recorder can
// render any frame in any order. Only effects Roblox UI can reproduce are used: uniform scale, rotation,
// position, transparency, UIGradient colour / offset / rotation, UIStroke, stacked strokes for glow,
// ImageLabels (stars, drops, bubbles, flames), thin rotated Frames (bolts), per-letter TextLabels, clipped
// copies (glitch slices) and 3-D ParticleEmitters (embers).

const TAU = Math.PI * 2;

// ---------- random / easing ----------
function hash(a, b = 0, c = 0, d = 0) {
  let h = 2166136261 ^ Math.imul(a | 0, 374761393) ^ Math.imul(b | 0, 668265263) ^ Math.imul(c | 0, 2246822519) ^ Math.imul(d | 0, 3266489917);
  h = Math.imul(h ^ (h >>> 15), 2246822507);
  h = Math.imul(h ^ (h >>> 13), 3266489909);
  h ^= h >>> 16;
  return (h >>> 0) / 4294967296;
}
const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
const clamp01 = (v) => clamp(v, 0, 1);
const lerp = (a, b, t) => a + (b - a) * t;
const inv = (a, b, v) => clamp01((v - a) / (b - a));
const E = {
  linear: (t) => t,
  outQuad: (t) => 1 - (1 - t) * (1 - t),
  inQuad: (t) => t * t,
  outCubic: (t) => 1 - Math.pow(1 - t, 3),
  inCubic: (t) => t * t * t,
  inOutCubic: (t) => (t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2),
  inOutSine: (t) => -(Math.cos(Math.PI * t) - 1) / 2,
  outBack: (t, s = 1.70158) => 1 + (s + 1) * Math.pow(t - 1, 3) + s * Math.pow(t - 1, 2),
  outElastic: (t) => (t === 0 || t === 1 ? t : Math.pow(2, -10 * t) * Math.sin((t * 10 - 0.75) * (TAU / 3)) + 1),
  smooth: (t) => t * t * (3 - 2 * t),
};
// Damped spring response to a unit kick at time 0 (0 before it): what a critically-under-damped tween looks like.
function springKick(t, freq = 3, damp = 5) {
  if (t < 0) return 0;
  return Math.exp(-damp * t) * Math.sin(TAU * freq * t);
}
// Events that repeat every `period` seconds with a jitter: calls fn(k, age) for every event alive at t.
function eachEvent(t, seed, period, life, jitter, fn, start = 0) {
  const tt = t - start;
  if (tt < 0) return;
  const k0 = Math.max(0, Math.floor((tt - life) / period) - 1);
  const k1 = Math.floor(tt / period) + 1;
  for (let k = k0; k <= k1; k++) {
    const t0 = k * period + hash(seed, k, 7) * jitter * period;
    const age = tt - t0;
    if (age >= 0 && age < life) fn(k, age / life, age);
  }
}

// ---------- colour ----------
function hex(c) {
  if (Array.isArray(c)) return c;
  const n = parseInt(c.slice(1), 16);
  return [(n >> 16) & 255, (n >> 8) & 255, n & 255];
}
function mix(a, b, t) {
  a = hex(a); b = hex(b);
  return [lerp(a[0], b[0], t), lerp(a[1], b[1], t), lerp(a[2], b[2], t)];
}
function rgba(c, a = 1) {
  c = hex(c);
  return `rgba(${c[0] | 0},${c[1] | 0},${c[2] | 0},${a})`;
}
// Roblox ColorSequence sample (stops = [[pos, colour], ...], clamped at the ends).
function sampleSeq(stops, p) {
  if (p <= stops[0][0]) return hex(stops[0][1]);
  for (let i = 1; i < stops.length; i++) {
    if (p <= stops[i][0]) {
      const [p0, c0] = stops[i - 1];
      const [p1, c1] = stops[i];
      return mix(c0, c1, (p - p0) / Math.max(1e-6, p1 - p0));
    }
  }
  return hex(stops[stops.length - 1][1]);
}
// A periodic sequence shifted by `shift` (what a looping UIGradient.Offset scroll looks like).
function periodic(stops, shift, n = 24) {
  const out = [];
  for (let i = 0; i <= n; i++) {
    const p = i / n;
    out.push([p, sampleSeq(stops, (((p - shift) % 1) + 1) % 1)]);
  }
  return out;
}
const HSV = (h, s, v) => {
  h = ((h % 1) + 1) % 1;
  const i = Math.floor(h * 6), f = h * 6 - i;
  const p = v * (1 - s), q = v * (1 - f * s), u = v * (1 - (1 - f) * s);
  const [r, g, b] = [[v, u, p], [q, v, p], [p, v, u], [p, q, v], [u, p, v], [v, p, q]][i % 6];
  return [r * 255, g * 255, b * 255];
};

// ---------- gradients (UIGradient-like: Rotation in degrees, 0 = left->right, 90 = top->bottom; Offset along the axis) ----------
function makeGradient(ctx, box, stops, rotation = 90, offset = 0, alphaStops = null) {
  const a = (rotation * Math.PI) / 180;
  const dx = Math.cos(a), dy = Math.sin(a);
  const L = Math.abs(box.w * dx) + Math.abs(box.h * dy);
  const cx = box.x + box.w / 2 + dx * offset * L, cy = box.y + box.h / 2 + dy * offset * L;
  const g = ctx.createLinearGradient(cx - (dx * L) / 2, cy - (dy * L) / 2, cx + (dx * L) / 2, cy + (dy * L) / 2);
  if (alphaStops) {
    for (const [p, al] of alphaStops) g.addColorStop(clamp01(p), rgba(sampleSeq(stops, p), al));
  } else {
    for (const [p, c] of stops) g.addColorStop(clamp01(p), rgba(c, 1));
  }
  return g;
}

// ---------- text ----------
const FONTS = {
  fredoka: "RbxFredoka", montserrat: "RbxMontBold", montBlack: "RbxMontBlack", luckiest: "RbxLuckiest",
  bangers: "RbxBangers", sarpanch: "RbxSarpanch", builderXB: "RbxBuilderXB", builderB: "RbxBuilderB",
  builderR: "RbxBuilderR", builderExt: "RbxBuilderExt", mono: "RbxBuilderMono",
};
const _layouts = new Map();
// Per-letter layout (x of each glyph centre from measured prefixes, so kerning survives the split into letters).
function layout(ctx, text, family, size, tracking = 0) {
  const key = text + "|" + family + "|" + size + "|" + tracking;
  let L = _layouts.get(key);
  if (L) return L;
  ctx.save();
  ctx.font = `${size}px ${family}`;
  const chars = [];
  let prev = 0;
  for (let i = 0; i < text.length; i++) {
    const w = ctx.measureText(text.slice(0, i + 1)).width + tracking * i;
    chars.push({ ch: text[i], x0: prev, w: w - prev });
    prev = w + tracking;
  }
  const width = prev - tracking;
  const m = ctx.measureText("Hg");
  ctx.restore();
  for (const c of chars) c.cx = c.x0 + c.w / 2 - width / 2;
  L = { text, family, size, chars, width, asc: m.actualBoundingBoxAscent, desc: m.actualBoundingBoxDescent };
  _layouts.set(key, L);
  return L;
}

// Draws a name. style: { family, size, tracking, fill, stroke, glow, shadow, letters(i, n) -> {dx, dy, s, r, a, ch} }
// fill: colour | { stops, rotation, offset, span: "word"|"letter", periodic }
// stroke: { width, color | stops/rotation/offset }   glow: [{ width, color, alpha }]   shadow: { dx, dy, color, alpha }
function drawName(ctx, text, style) {
  const L = layout(ctx, text, style.family, style.size, style.tracking || 0);
  const n = L.chars.length;
  const top = -L.size * 0.5, h = L.size;
  const word = { x: -L.width / 2, y: top, w: L.width, h };
  const per = L.chars.map((c, i) => Object.assign({ dx: 0, dy: 0, s: 1, r: 0, a: 1, ch: c.ch }, style.letters ? style.letters(i, n, c, L) : null));
  ctx.save();
  ctx.font = `${L.size}px ${L.family}`;
  ctx.textAlign = "center";
  ctx.textBaseline = "middle";
  ctx.lineJoin = "round";
  ctx.miterLimit = 2;
  const each = (fn) => {
    for (let i = 0; i < n; i++) {
      const c = L.chars[i], p = per[i];
      if (p.a <= 0.003 || p.s <= 0.003) continue;
      ctx.save();
      ctx.translate(c.cx + p.dx, p.dy);
      if (p.r) ctx.rotate(p.r);
      if (p.s !== 1) ctx.scale(p.s, p.s);
      ctx.globalAlpha *= p.a;
      fn(c, p, i);
      ctx.restore();
    }
  };
  const paint = (spec, c, p) => {
    if (typeof spec === "string") return spec[0] === "#" ? rgba(spec, 1) : spec;
    if (Array.isArray(spec)) return rgba(spec, 1);
    const box = spec.span === "letter" ? { x: -c.w / 2, y: top, w: c.w, h } : { x: word.x - c.cx - p.dx, y: top - p.dy * (spec.follow ? 0 : 1), w: word.w, h };
    const stops = spec.periodic ? periodic(spec.stops, spec.shift || 0) : spec.stops;
    return makeGradient(ctx, box, stops, spec.rotation ?? 90, spec.offset || 0, spec.alpha || null);
  };
  if (style.glow) {
    for (const g of style.glow) {
      each((c, p) => {
        ctx.globalAlpha *= g.alpha;
        ctx.lineWidth = g.width * 2;
        ctx.strokeStyle = paint(g.color, c, p);
        ctx.strokeText(p.ch, 0, 0);
      });
    }
  }
  if (style.shadow) {
    const s = style.shadow;
    each((c, p) => {
      ctx.globalAlpha *= s.alpha ?? 0.6;
      ctx.translate(s.dx, s.dy);
      if (style.stroke) {
        ctx.lineWidth = style.stroke.width * 2;
        ctx.strokeStyle = rgba(s.color, 1);
        ctx.strokeText(p.ch, 0, 0);
      }
      ctx.fillStyle = rgba(s.color, 1);
      ctx.fillText(p.ch, 0, 0);
    });
  }
  if (style.stroke && style.stroke.width > 0) {
    each((c, p) => {
      ctx.lineWidth = style.stroke.width * 2;
      ctx.strokeStyle = paint(style.stroke.color, c, p);
      ctx.strokeText(p.ch, 0, 0);
    });
  }
  each((c, p) => {
    ctx.fillStyle = paint(p.fill || style.fill, c, p);
    ctx.fillText(p.ch, 0, 0);
  });
  if (style.shine) {
    // A copy of the text with a moving see-through band (UiFx.Shine: the band is a UIGradient Transparency sequence).
    const sh = style.shine;
    if (sh.alpha > 0.001) {
      each((c, p) => {
        const box = { x: word.x - c.cx - p.dx, y: top - p.dy, w: word.w, h };
        const w = sh.width ?? 0.18;
        const pos = sh.pos;
        const stops = [[0, sh.color || "#ffffff"], [1, sh.color || "#ffffff"]];
        const alpha = [[0, 0], [clamp01(pos - w), 0], [clamp01(pos), sh.alpha], [clamp01(pos + w), 0], [1, 0]];
        ctx.fillStyle = makeGradient(ctx, box, stops, sh.rotation ?? 20, 0, alpha);
        ctx.fillText(p.ch, 0, 0);
      });
    }
  }
  ctx.restore();
  return { L, per, word };
}

// ---------- shapes ----------
function star4(ctx, x, y, r, rot, color, alpha, glow = true) {
  if (alpha <= 0.002 || r <= 0.05) return;
  ctx.save();
  ctx.translate(x, y);
  ctx.rotate(rot);
  if (glow) {
    const g = ctx.createRadialGradient(0, 0, 0, 0, 0, r * 1.25);
    g.addColorStop(0, rgba(color, 0.55 * alpha));
    g.addColorStop(1, rgba(color, 0));
    ctx.fillStyle = g;
    ctx.beginPath();
    ctx.arc(0, 0, r * 1.25, 0, TAU);
    ctx.fill();
  }
  ctx.fillStyle = rgba("#ffffff", alpha);
  const k = r * 0.16;
  ctx.beginPath();
  ctx.moveTo(0, -r);
  ctx.quadraticCurveTo(k, -k, r, 0);
  ctx.quadraticCurveTo(k, k, 0, r);
  ctx.quadraticCurveTo(-k, k, -r, 0);
  ctx.quadraticCurveTo(-k, -k, 0, -r);
  ctx.fill();
  ctx.restore();
}
function softDot(ctx, x, y, r, color, alpha) {
  if (alpha <= 0.002 || r <= 0.05) return;
  const g = ctx.createRadialGradient(x, y, 0, x, y, r);
  g.addColorStop(0, rgba(color, alpha));
  g.addColorStop(0.35, rgba(color, alpha * 0.6));
  g.addColorStop(1, rgba(color, 0));
  ctx.fillStyle = g;
  ctx.beginPath();
  ctx.arc(x, y, r, 0, TAU);
  ctx.fill();
}
function dot(ctx, x, y, r, color, alpha) {
  if (alpha <= 0.002 || r <= 0.05) return;
  ctx.fillStyle = rgba(color, alpha);
  ctx.beginPath();
  ctx.arc(x, y, r, 0, TAU);
  ctx.fill();
}
// A falling drop: round bottom, pointed top (stretch > 1 pulls the tip up).
function drop(ctx, x, y, r, stretch, color, alpha, shine = true) {
  if (alpha <= 0.002 || r <= 0.05) return;
  ctx.save();
  ctx.translate(x, y);
  ctx.fillStyle = rgba(color, alpha);
  ctx.beginPath();
  ctx.moveTo(0, -r * stretch * 1.6);
  ctx.bezierCurveTo(r * 0.55, -r * stretch * 0.9, r, -r * 0.2, r, r * 0.15);
  ctx.arc(0, r * 0.15, r, 0, Math.PI);
  ctx.bezierCurveTo(-r, -r * 0.2, -r * 0.55, -r * stretch * 0.9, 0, -r * stretch * 1.6);
  ctx.fill();
  if (shine) dot(ctx, -r * 0.35, -r * 0.05, r * 0.28, "#ffffff", alpha * 0.8);
  ctx.restore();
}
// A drip hanging from (x, y): stem of length len, bulb radius r.
function drip(ctx, x, y, len, r, color, alpha, highlight = true) {
  if (alpha <= 0.002) return;
  ctx.save();
  ctx.fillStyle = rgba(color, alpha);
  const w = r * 0.85;
  ctx.beginPath();
  ctx.moveTo(x - w * 1.2, y - 1);
  ctx.quadraticCurveTo(x - w * 0.55, y + len * 0.25, x - w * 0.55, y + len * 0.7);
  ctx.lineTo(x - r, y + len);
  ctx.arc(x, y + len, r, Math.PI, 0, true);
  ctx.lineTo(x + w * 0.55, y + len * 0.7);
  ctx.quadraticCurveTo(x + w * 0.55, y + len * 0.25, x + w * 1.2, y - 1);
  ctx.closePath();
  ctx.fill();
  if (highlight) dot(ctx, x - r * 0.35, y + len - r * 0.2, r * 0.3, "#ffffff", alpha * 0.7);
  ctx.restore();
}
function bubble(ctx, x, y, r, tint, alpha) {
  if (alpha <= 0.002 || r <= 0.1) return;
  ctx.save();
  const g = ctx.createRadialGradient(x - r * 0.3, y - r * 0.35, r * 0.1, x, y, r);
  g.addColorStop(0, rgba("#ffffff", 0.35 * alpha));
  g.addColorStop(0.7, rgba(tint, 0.12 * alpha));
  g.addColorStop(1, rgba(tint, 0.5 * alpha));
  ctx.fillStyle = g;
  ctx.beginPath();
  ctx.arc(x, y, r, 0, TAU);
  ctx.fill();
  ctx.lineWidth = Math.max(0.8, r * 0.14);
  ctx.strokeStyle = rgba("#ffffff", 0.75 * alpha);
  ctx.stroke();
  dot(ctx, x - r * 0.38, y - r * 0.4, r * 0.22, "#ffffff", 0.9 * alpha);
  ctx.restore();
}
function ring(ctx, x, y, r, width, color, alpha) {
  if (alpha <= 0.002 || r <= 0.1) return;
  ctx.save();
  ctx.lineWidth = width;
  ctx.strokeStyle = rgba(color, alpha);
  ctx.beginPath();
  ctx.arc(x, y, r, 0, TAU);
  ctx.stroke();
  ctx.restore();
}
// A flame lick (ImageLabel flipbook stand-in): teardrop pointing up with a hot core.
function flame(ctx, x, y, h, w, sway, alpha) {
  if (alpha <= 0.002 || h <= 0.2) return;
  ctx.save();
  ctx.translate(x, y);
  const tipX = sway * w;
  const g = ctx.createLinearGradient(0, 0, 0, -h);
  g.addColorStop(0, rgba("#ff3a12", 0.0));
  g.addColorStop(0.18, rgba("#ff5a1a", 0.85 * alpha));
  g.addColorStop(0.55, rgba("#ffa21e", 0.75 * alpha));
  g.addColorStop(1, rgba("#fff09a", 0));
  ctx.fillStyle = g;
  ctx.beginPath();
  ctx.moveTo(-w / 2, 0);
  ctx.bezierCurveTo(-w * 0.6, -h * 0.45, tipX - w * 0.15, -h * 0.7, tipX, -h);
  ctx.bezierCurveTo(tipX + w * 0.15, -h * 0.7, w * 0.6, -h * 0.45, w / 2, 0);
  ctx.closePath();
  ctx.fill();
  const g2 = ctx.createLinearGradient(0, 0, 0, -h * 0.6);
  g2.addColorStop(0, rgba("#fff6c0", 0));
  g2.addColorStop(0.3, rgba("#fff6c0", 0.75 * alpha));
  g2.addColorStop(1, rgba("#ffe070", 0));
  ctx.fillStyle = g2;
  ctx.beginPath();
  ctx.moveTo(-w * 0.22, 0);
  ctx.quadraticCurveTo(tipX * 0.5, -h * 0.5, tipX * 0.6, -h * 0.6);
  ctx.quadraticCurveTo(tipX * 0.5 + w * 0.05, -h * 0.4, w * 0.22, 0);
  ctx.fill();
  ctx.restore();
}
function diamond(ctx, x, y, r, rot, color, alpha) {
  if (alpha <= 0.002 || r <= 0.05) return;
  ctx.save();
  ctx.translate(x, y);
  ctx.rotate(rot);
  softDot(ctx, 0, 0, r * 1.6, color, alpha * 0.45);
  ctx.fillStyle = rgba(color, alpha);
  ctx.beginPath();
  ctx.moveTo(0, -r);
  ctx.lineTo(r * 0.55, 0);
  ctx.lineTo(0, r);
  ctx.lineTo(-r * 0.55, 0);
  ctx.closePath();
  ctx.fill();
  ctx.fillStyle = rgba("#ffffff", alpha * 0.85);
  ctx.beginPath();
  ctx.moveTo(0, -r * 0.6);
  ctx.lineTo(r * 0.22, 0);
  ctx.lineTo(0, r * 0.6);
  ctx.lineTo(-r * 0.22, 0);
  ctx.closePath();
  ctx.fill();
  ctx.restore();
}
// An ink splat blob (the game's splat ImageLabels): bumpy circle + a few satellite drops.
function splat(ctx, x, y, r, seed, color, alpha) {
  if (alpha <= 0.002 || r <= 0.1) return;
  ctx.save();
  ctx.translate(x, y);
  ctx.fillStyle = rgba(color, alpha);
  ctx.beginPath();
  const n = 9;
  for (let i = 0; i <= n; i++) {
    const a = (i / n) * TAU;
    const rr = r * (0.78 + 0.32 * hash(seed, i, 3));
    const a2 = a + TAU / n / 2;
    const rr2 = r * (0.62 + 0.2 * hash(seed, i, 5));
    if (i === 0) ctx.moveTo(Math.cos(a) * rr, Math.sin(a) * rr);
    else ctx.quadraticCurveTo(Math.cos(a - TAU / n / 2) * rr2 * 1.25, Math.sin(a - TAU / n / 2) * rr2 * 1.25, Math.cos(a) * rr, Math.sin(a) * rr);
    void a2;
  }
  ctx.fill();
  for (let i = 0; i < 4; i++) {
    const a = hash(seed, i, 11) * TAU;
    const d = r * (1.25 + 0.5 * hash(seed, i, 13));
    dot(ctx, Math.cos(a) * d, Math.sin(a) * d, r * (0.12 + 0.1 * hash(seed, i, 17)), color, alpha);
  }
  ctx.restore();
}
// A lightning bolt between two points: midpoint displacement, re-jittered by `jit` (an integer that changes ~20x/s).
function boltPoints(x0, y0, x1, y1, seed, jit, rough = 0.32, depth = 4) {
  let pts = [[x0, y0], [x1, y1]];
  let amp = Math.hypot(x1 - x0, y1 - y0) * rough;
  for (let d = 0; d < depth; d++) {
    const next = [pts[0]];
    for (let i = 0; i < pts.length - 1; i++) {
      const [ax, ay] = pts[i], [bx, by] = pts[i + 1];
      const mx = (ax + bx) / 2, my = (ay + by) / 2;
      const nx = -(by - ay), ny = bx - ax;
      const nl = Math.hypot(nx, ny) || 1;
      const off = (hash(seed, jit, d * 31 + i, 5) - 0.5) * amp;
      next.push([mx + (nx / nl) * off, my + (ny / nl) * off], pts[i + 1]);
    }
    pts = next;
    amp *= 0.55;
  }
  return pts;
}
function strokePath(ctx, pts, width, color, alpha) {
  if (alpha <= 0.002) return;
  ctx.save();
  ctx.lineJoin = "round";
  ctx.lineCap = "round";
  ctx.lineWidth = width;
  ctx.strokeStyle = rgba(color, alpha);
  ctx.beginPath();
  ctx.moveTo(pts[0][0], pts[0][1]);
  for (let i = 1; i < pts.length; i++) ctx.lineTo(pts[i][0], pts[i][1]);
  ctx.stroke();
  ctx.restore();
}
function roundRect(ctx, x, y, w, h, r) {
  r = Math.min(r, w / 2, h / 2);
  ctx.beginPath();
  ctx.moveTo(x + r, y);
  ctx.arcTo(x + w, y, x + w, y + h, r);
  ctx.arcTo(x + w, y + h, x, y + h, r);
  ctx.arcTo(x, y + h, x, y, r);
  ctx.arcTo(x, y, x + w, y, r);
  ctx.closePath();
}

// ---------- plain game text (FredokaOne with a dark stroke + shadow, like the live leaderboard cells) ----------
function gameText(ctx, text, x, y, size, opts = {}) {
  ctx.save();
  ctx.font = `${size}px ${opts.family || FONTS.fredoka}`;
  ctx.textAlign = opts.align || "left";
  ctx.textBaseline = "middle";
  ctx.lineJoin = "round";
  const sw = opts.stroke ?? size * 0.08;
  if (opts.shadow !== false) {
    ctx.fillStyle = rgba("#0b0a18", 0.55);
    ctx.lineWidth = sw * 2;
    ctx.strokeStyle = rgba("#0b0a18", 0.55);
    ctx.strokeText(text, x, y + size * 0.06);
    ctx.fillText(text, x, y + size * 0.06);
  }
  if (sw > 0) {
    ctx.lineWidth = sw * 2;
    ctx.strokeStyle = rgba(opts.strokeColor || "#16142a", opts.alpha ?? 1);
    ctx.strokeText(text, x, y);
  }
  ctx.fillStyle = rgba(opts.color || "#ffffff", opts.alpha ?? 1);
  ctx.fillText(text, x, y);
  ctx.restore();
}

// ---------- set 2 helpers: smoke puffs, stars, cards, ribbons, fireworks, shards, beams ----------
// Smoke puff textures (what a smoke ImageLabel / ParticleEmitter texture would be): fbm value noise x radial falloff.
const SMOKE = [];
function valueNoise(seed, x, y) {
  const xi = Math.floor(x), yi = Math.floor(y), xf = x - xi, yf = y - yi;
  const s = (a, b) => hash(seed, a, b, 3);
  const u = xf * xf * (3 - 2 * xf), v = yf * yf * (3 - 2 * yf);
  return lerp(lerp(s(xi, yi), s(xi + 1, yi), u), lerp(s(xi, yi + 1), s(xi + 1, yi + 1), u), v);
}
function makeSmoke(seed, n = 128) {
  const c = document.createElement("canvas");
  c.width = c.height = n;
  const g = c.getContext("2d");
  const img = g.createImageData(n, n);
  for (let y = 0; y < n; y++) {
    for (let x = 0; x < n; x++) {
      let f = 0, amp = 0.55, fr = 4 / n;
      for (let o = 0; o < 5; o++) { f += amp * valueNoise(seed + o * 17, x * fr, y * fr); amp *= 0.5; fr *= 2; }
      const dx = (x - n / 2) / (n / 2), dy = (y - n / 2) / (n / 2);
      const r = Math.sqrt(dx * dx + dy * dy);
      const fall = clamp01(1 - r);
      const a = clamp01((f - 0.32) * 2.2) * Math.pow(fall, 1.3);
      const i = (y * n + x) * 4;
      img.data[i] = img.data[i + 1] = img.data[i + 2] = 255;
      img.data[i + 3] = Math.round(a * 255);
    }
  }
  g.putImageData(img, 0, 0);
  return c;
}
const _tints = new Map();
function smokeTex(variant, color) {
  if (!SMOKE.length) for (let i = 0; i < 4; i++) SMOKE.push(makeSmoke(500 + i * 31));
  const key = variant + "|" + color;
  let c = _tints.get(key);
  if (c) return c;
  const src = SMOKE[variant % SMOKE.length];
  c = document.createElement("canvas");
  c.width = src.width; c.height = src.height;
  const g = c.getContext("2d");
  g.drawImage(src, 0, 0);
  g.globalCompositeOperation = "source-in";
  g.fillStyle = rgba(color, 1);
  g.fillRect(0, 0, c.width, c.height);
  _tints.set(key, c);
  return c;
}
// A cloud of rotating, breathing smoke puffs. opts: { seed, n, rx, ry, cx, cy, size: [min,max], colors, alpha, spin, add, grow (0..1) }
function puffCloud(ctx, t, o) {
  const n = o.n || 9;
  ctx.save();
  if (o.add) ctx.globalCompositeOperation = "lighter";
  for (let i = 0; i < n; i++) {
    const a = hash(o.seed, i, 1) * TAU, d = Math.sqrt(hash(o.seed, i, 2));
    const x = (o.cx || 0) + Math.cos(a) * d * o.rx + Math.sin(t * 0.35 + i * 1.7) * o.rx * 0.08;
    const y = (o.cy || 0) + Math.sin(a) * d * o.ry + Math.cos(t * 0.3 + i * 2.3) * o.ry * 0.08;
    const r = lerp(o.size[0], o.size[1], hash(o.seed, i, 4)) * (1 + 0.08 * Math.sin(t * 0.9 + i)) * (o.grow ?? 1);
    if (r <= 0.5) continue;
    const rot = hash(o.seed, i, 5) * TAU + t * (o.spin ?? 0.25) * (hash(o.seed, i, 6) < 0.5 ? -1 : 1);
    const col = o.colors[i % o.colors.length];
    const al = (o.alpha ?? 0.4) * (0.75 + 0.25 * Math.sin(t * 0.7 + i * 3.1));
    ctx.save();
    ctx.globalAlpha *= al;
    ctx.translate(x, y);
    ctx.rotate(rot);
    ctx.drawImage(smokeTex(i, col), -r, -r, r * 2, r * 2);
    ctx.restore();
  }
  ctx.restore();
}
function star5(ctx, x, y, r, rot, color, alpha) {
  if (alpha <= 0.002 || r <= 0.1) return;
  ctx.save();
  ctx.translate(x, y);
  ctx.rotate(rot);
  softDot(ctx, 0, 0, r * 1.8, color, 0.45 * alpha);
  ctx.fillStyle = rgba("#ffffff", alpha);
  ctx.beginPath();
  for (let i = 0; i < 10; i++) {
    const rr = i % 2 ? r * 0.45 : r;
    const a = -Math.PI / 2 + (i * Math.PI) / 5;
    i ? ctx.lineTo(Math.cos(a) * rr, Math.sin(a) * rr) : ctx.moveTo(Math.cos(a) * rr, Math.sin(a) * rr);
  }
  ctx.closePath();
  ctx.fill();
  ctx.restore();
}
// A playing card (an ImageLabel; the flip is its Size.X going through cos, which images can do).
function card(ctx, x, y, w, rot, flip, suit, alpha) {
  if (alpha <= 0.002) return;
  const h = w * 1.4;
  ctx.save();
  ctx.translate(x, y);
  ctx.rotate(rot);
  ctx.scale(Math.max(0.06, Math.abs(flip)), 1);
  ctx.globalAlpha *= alpha;
  roundRect(ctx, -w / 2, -h / 2, w, h, w * 0.12);
  ctx.fillStyle = flip >= 0 ? "#fff7f0" : "#b3121a";
  ctx.fill();
  ctx.lineWidth = Math.max(0.8, w * 0.07);
  ctx.strokeStyle = "#d8141e";
  ctx.stroke();
  if (flip >= 0) {
    ctx.fillStyle = "#d8141e";
    ctx.beginPath();
    if (suit === 0) { ctx.moveTo(0, -h * 0.22); ctx.lineTo(w * 0.2, 0); ctx.lineTo(0, h * 0.22); ctx.lineTo(-w * 0.2, 0); }
    else {
      const s = w * 0.17;
      ctx.moveTo(0, s * 1.3);
      ctx.bezierCurveTo(-s * 2, -s * 0.2, -s * 0.9, -s * 1.7, 0, -s * 0.6);
      ctx.bezierCurveTo(s * 0.9, -s * 1.7, s * 2, -s * 0.2, 0, s * 1.3);
    }
    ctx.closePath();
    ctx.fill();
    ctx.fillRect(-w * 0.36, -h * 0.4, w * 0.12, w * 0.12);
    ctx.fillRect(w * 0.24, h * 0.32, w * 0.12, w * 0.12);
  }
  ctx.restore();
}
// A tapered ribbon along a cubic bezier, revealed up to `upto` (0..1).
function ribbon(ctx, p0, p1, p2, p3, maxW, upto, stops, alpha) {
  if (alpha <= 0.002 || upto <= 0) return;
  const N = 40;
  const pt = (u) => {
    const v = 1 - u;
    return [v * v * v * p0[0] + 3 * v * v * u * p1[0] + 3 * v * u * u * p2[0] + u * u * u * p3[0], v * v * v * p0[1] + 3 * v * v * u * p1[1] + 3 * v * u * u * p2[1] + u * u * u * p3[1]];
  };
  ctx.save();
  ctx.globalAlpha *= alpha;
  for (let i = 0; i < N; i++) {
    const u0 = i / N, u1 = (i + 1) / N;
    if (u0 > upto) break;
    const a = pt(u0), b = pt(Math.min(u1, upto));
    ctx.strokeStyle = rgba(sampleSeq(stops, u0), 1);
    ctx.lineWidth = Math.max(0.6, maxW * Math.sin(Math.PI * clamp01(u0 * 0.95 + 0.025)));
    ctx.lineCap = "round";
    ctx.beginPath();
    ctx.moveTo(a[0], a[1]);
    ctx.lineTo(b[0], b[1]);
    ctx.stroke();
  }
  ctx.restore();
}
function firework(ctx, x, y, R, u, color, seed) {
  if (u <= 0 || u >= 1) return;
  ctx.save();
  ctx.globalCompositeOperation = "lighter";
  const n = 16;
  const e = E.outCubic(u);
  for (let i = 0; i < n; i++) {
    const a = (i / n) * TAU + hash(seed, i) * 0.2;
    const r2 = R * e * (0.8 + 0.3 * hash(seed, i, 2)), r1 = r2 * lerp(0.2, 0.75, u);
    ctx.strokeStyle = rgba(i % 3 ? color : "#ffffff", (1 - u) * 0.95);
    ctx.lineWidth = Math.max(0.8, R * 0.05 * (1 - u * 0.6));
    ctx.lineCap = "round";
    ctx.beginPath();
    ctx.moveTo(x + Math.cos(a) * r1, y + Math.sin(a) * r1);
    ctx.lineTo(x + Math.cos(a) * r2, y + Math.sin(a) * r2 + R * 0.25 * u * u);
    ctx.stroke();
  }
  softDot(ctx, x, y, R * 0.6 * (1 - u), "#fff3c0", 1 - u);
  ctx.restore();
}
function shard(ctx, x, y, s, rot, alpha, c0 = "#d9a6ff", c1 = "#5a1aa8") {
  if (alpha <= 0.002 || s <= 0.2) return;
  ctx.save();
  ctx.translate(x, y);
  ctx.rotate(rot);
  ctx.globalAlpha *= alpha;
  const g = ctx.createLinearGradient(0, -s, 0, s);
  g.addColorStop(0, c0);
  g.addColorStop(1, c1);
  ctx.fillStyle = g;
  ctx.beginPath();
  ctx.moveTo(0, -s);
  ctx.lineTo(s * 0.62, s * 0.7);
  ctx.lineTo(-s * 0.55, s * 0.55);
  ctx.closePath();
  ctx.fill();
  ctx.lineWidth = Math.max(0.6, s * 0.07);
  ctx.strokeStyle = "rgba(255,255,255,0.65)";
  ctx.stroke();
  ctx.restore();
}
// A tapered, wavering light beam (a Beam / trail stand-in) from (x0,y0) down to (x1,y1).
function beam(ctx, x0, y0, x1, y1, w0, w1, color, alpha, t, seed) {
  if (alpha <= 0.002) return;
  ctx.save();
  ctx.globalCompositeOperation = "lighter";
  const N = 14;
  const g = ctx.createLinearGradient(0, y0, 0, y1);
  g.addColorStop(0, rgba(color, 0.0));
  g.addColorStop(0.15, rgba(color, 0.55 * alpha));
  g.addColorStop(1, rgba(color, 0));
  ctx.fillStyle = g;
  ctx.beginPath();
  const L = [], R = [];
  for (let i = 0; i <= N; i++) {
    const u = i / N;
    const x = lerp(x0, x1, u) + Math.sin(t * 3 + u * 6 + seed) * w0 * 0.25 * u;
    const y = lerp(y0, y1, u);
    const w = lerp(w0, w1, u) * (0.85 + 0.15 * Math.sin(t * 7 + u * 9 + seed));
    L.push([x - w / 2, y]);
    R.push([x + w / 2, y]);
  }
  ctx.moveTo(L[0][0], L[0][1]);
  for (const p of L) ctx.lineTo(p[0], p[1]);
  for (const p of R.reverse()) ctx.lineTo(p[0], p[1]);
  ctx.closePath();
  ctx.fill();
  ctx.restore();
}
// flame() with a palette: [base, mid, tip, core]
function flameC(ctx, x, y, h, w, sway, alpha, pal) {
  if (alpha <= 0.002 || h <= 0.2) return;
  ctx.save();
  ctx.translate(x, y);
  const tipX = sway * w;
  const g = ctx.createLinearGradient(0, 0, 0, -h);
  g.addColorStop(0, rgba(pal[0], 0));
  g.addColorStop(0.18, rgba(pal[0], 0.85 * alpha));
  g.addColorStop(0.55, rgba(pal[1], 0.75 * alpha));
  g.addColorStop(1, rgba(pal[2], 0));
  ctx.fillStyle = g;
  ctx.beginPath();
  ctx.moveTo(-w / 2, 0);
  ctx.bezierCurveTo(-w * 0.6, -h * 0.45, tipX - w * 0.15, -h * 0.7, tipX, -h);
  ctx.bezierCurveTo(tipX + w * 0.15, -h * 0.7, w * 0.6, -h * 0.45, w / 2, 0);
  ctx.closePath();
  ctx.fill();
  const g2 = ctx.createLinearGradient(0, 0, 0, -h * 0.6);
  g2.addColorStop(0, rgba(pal[3], 0));
  g2.addColorStop(0.3, rgba(pal[3], 0.75 * alpha));
  g2.addColorStop(1, rgba(pal[3], 0));
  ctx.fillStyle = g2;
  ctx.beginPath();
  ctx.moveTo(-w * 0.22, 0);
  ctx.quadraticCurveTo(tipX * 0.5, -h * 0.5, tipX * 0.6, -h * 0.6);
  ctx.quadraticCurveTo(tipX * 0.5 + w * 0.05, -h * 0.4, w * 0.22, 0);
  ctx.fill();
  ctx.restore();
}
