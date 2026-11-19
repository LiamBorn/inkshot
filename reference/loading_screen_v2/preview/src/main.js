/* INKSHOT loading screen v2 — preview renderer (plan: reference/loading_screen_v2/PLAN.md).
   renderAt(scene, t) draws the loading screen exactly t seconds into a scene. Every motion is a pure function of
   time (the bar's paced fill is integrated from 0 on each call), so frames can be recorded in any order.
   Numbers are 1920x1080 design pixels and the plan's seconds (PLAN.md §4). */
"use strict";

const W = 1920, H = 1080;

// ------------------------------------------------------------------------------------------ maths
const clamp = (x, a = 0, b = 1) => Math.max(a, Math.min(b, x));
const lerp = (a, b, u) => a + (b - a) * u;
const outQuint = (u) => 1 - Math.pow(1 - u, 5);
const outQuart = (u) => 1 - Math.pow(1 - u, 4);
const outCubic = (u) => 1 - Math.pow(1 - u, 3);
const inCubic = (u) => u * u * u;
const inOutCubic = (u) => (u < 0.5 ? 4 * u * u * u : 1 - Math.pow(-2 * u + 2, 3) / 2);
const inBack = (u, s = 1.70158) => (s + 1) * u * u * u - s * u * u;
const smooth = (u) => u * u * (3 - 2 * u);
const rgba = (c, a = 1) => `rgba(${Math.round(c[0])},${Math.round(c[1])},${Math.round(c[2])},${a})`;
const mix = (c1, c2, u) => [lerp(c1[0], c2[0], u), lerp(c1[1], c2[1], u), lerp(c1[2], c2[2], u)];
// a landing: from -> peak at hit -> 1 at hit + settle (the game's InkSplat.land shape, 1x)
function land(t, from, peak, hit, settle) {
  if (t <= 0) return from;
  if (t < hit) return lerp(from, peak, outQuart(t / hit));
  return lerp(peak, 1, outCubic(clamp((t - hit) / settle)));
}
// a reaction 1 -> peak -> 1
function punch(t, peak, up = 0.06, down = 0.18) {
  if (t <= 0 || t >= up + down) return 1;
  if (t < up) return lerp(1, peak, outQuart(t / up));
  return lerp(peak, 1, outCubic((t - up) / down));
}
// 0 -> 1 -> 0 bump
function bump(t, up, down) {
  if (t <= 0 || t >= up + down) return 0;
  if (t < up) return outQuart(t / up);
  return 1 - outCubic((t - up) / down);
}
function rng(seed) {
  let s = Math.floor(seed) % 2147483647;
  if (s <= 0) s += 2147483646;
  return () => { s = (s * 48271) % 2147483647; return s / 2147483647; };
}

// ------------------------------------------------------------------------------------------ palette
const BLUE = [46, 150, 255];
const PURPLE = [196, 74, 255];
const SIL = [11, 9, 20];
const DEVS = {
  liam: { img: "dev_liam", name: "LIAM", rim: [70, 165, 255], h: 300, crop: 18 },
  night: { img: "dev_night", name: "NIGHT", rim: [196, 96, 255], h: 430, crop: 150 },
};

// ------------------------------------------------------------------------------------------ timeline (PLAN.md §4)
const T = {
  BackdropIn: 0.35,
  UiIn: 0.40, UiInDur: 0.6,
  // the studio card, from S0
  Fly: 0.72, SettleEnd: 1.0, FillStart: 0.86, FillEnd: 1.28, Tile: 1.28,
  ShineAt: 1.48, ShineDur: 0.62, CaptionIn: 1.38, CaptionOut: 2.02,
  ExitStart: 2.14, ExitDur: 0.52, CardEnd: 2.70,
  // the game logo, from G0 = S0 + GameAt
  GameAt: 2.74, MinAfterLogo: 1.2, ShineEvery: 3.5,
  // the reveal, from R (loading done)
  ReadyHold: 0.32, FadeDur: 0.5, BlurDur: 1.4, BlurMax: 28,
  FillRate: 0.55, TypeRate: 44,
};
const CARD = { x: 960, y: 452, logoW: 640 }; // the NL logo's drawn width (2026-10-11: the user's transparent logo, no tile)
const LOGO = { x: 960, y: 452, w: 960, h: 384 };
const BAR = { x: 1440, y: 982, w: 420, h: 24 };

// ------------------------------------------------------------------------------------------ assets
const IMG = {};
function loadAssets(map) {
  return Promise.all(Object.entries(map).map(([k, url]) => new Promise((res, rej) => {
    const im = new Image();
    im.onload = () => { IMG[k] = im; res(); };
    im.onerror = () => rej(new Error("asset " + k));
    im.src = url;
  })));
}
function canvasOf(w, h) { const c = document.createElement("canvas"); c.width = Math.max(1, Math.round(w)); c.height = Math.max(1, Math.round(h)); return c; }
const tintCache = new Map();
function tinted(name, color) {
  const key = name + color.join(",");
  if (tintCache.has(key)) return tintCache.get(key);
  const im = IMG[name];
  const c = canvasOf(im.width, im.height);
  const g = c.getContext("2d");
  g.drawImage(im, 0, 0);
  g.globalCompositeOperation = "source-in";
  g.fillStyle = rgba(color);
  g.fillRect(0, 0, c.width, c.height);
  tintCache.set(key, c);
  return c;
}
function drawCentered(ctx, img, x, y, w, h, rot = 0, alpha = 1, sx = 1, sy = 1) {
  if (alpha <= 0.001 || w <= 0 || h <= 0) return;
  ctx.save();
  ctx.globalAlpha *= alpha;
  ctx.translate(x, y);
  if (rot) ctx.rotate(rot * Math.PI / 180);
  ctx.scale(sx, sy);
  ctx.drawImage(img, -w / 2, -h / 2, w, h);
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
function font(size) { return `${size}px FredokaOne`; }

// ------------------------------------------------------------------------------------------ scenes
// progress: [t, target] steps (the real stages' completions); bubble: [t, who, text, kind]
const SCENES = {
  join: {
    dur: 11.4, s0: 0.35, dev: "liam",
    progress: [[0, 0], [0.7, 0.08], [1.6, 0.25], [2.4, 0.4], [3.9, 0.65], [6.0, 0.85], [7.5, 1]],
    bubble: [
      [0.95, "liam", "Hey! Welcome to INKSHOT. Grab a snack, we're almost in.", "dev"],
      [5.5, "liam", "Tip: splat enemies to drop coins. Assists pay too!", "tip"],
    ],
  },
  eggs: {
    dur: 9.2, s0: -30, dev: "liam", noReveal: true, uiShift: 30,
    progress: [[0, 0.62], [4.0, 0.66], [7.0, 0.7]], barPrefill: true,
    bubble: [
      [-4, "liam", "Tip: hold Right Mouse to zoom for steadier shots.", "tip"],
      [1.0, "liam", "Hey!", "tap"],
      [1.36, "liam", "Stop poking me!", "tap"],
      [1.72, "liam", "I'm loading as fast as I can!", "tap"],
      [2.08, "liam", "Okay, okay...", "tap"],
      [2.44, "liam", "You found me! I'm Liam, dev of INKSHOT. Thanks for playing!", "secret"],
      [5.1, "liam", "Psst... the crosshair in the logo does something.", "dev"],
      [6.62, "liam", "Nice shot!", "dev"],
    ],
    taps: [1.0, 1.36, 1.72, 2.08, 2.44],
    secret: [2.44, 4.95],
    shot: 6.5,
    cursor: [[0, 1180, 640], [0.85, 222, 905], [2.6, 222, 905], [3.4, 560, 760], [5.6, 900, 640], [6.4, 1207, 474], [7.3, 1207, 474], [8.4, 1420, 620]],
    clicks: [1.0, 1.36, 1.72, 2.08, 2.44, 6.5],
  },
  night: {
    dur: 6.0, s0: -30, dev: "night", noReveal: true, uiShift: 30,
    progress: [[0, 0.4], [3, 0.5]], barPrefill: true,
    bubble: [[-0.5, "night", "If you're reading this, you're early. Respect.", "dev"]],
  },
};

// ------------------------------------------------------------------------------------------ state from time
function targetAt(sc, t) {
  let v = 0;
  for (const [at, val] of sc.progress) if (at <= t) v = val;
  return v;
}
const BAR_IN = T.UiIn + T.UiInDur * 0.6;
// the bar: paced from 0 once it is in (FillRate a second at most), then a critically damped chase (never back)
function barAt(sc, t) {
  const dt = 1 / 120;
  let paced = 0, fill = 0, vel = 0, readyAt = null;
  const g0 = sc.s0 + T.GameAt;
  if (sc.barPrefill) { paced = fill = targetAt(sc, 0); }
  for (let s = 0; s <= t + 1e-9; s += dt) {
    const target = targetAt(sc, s);
    if (sc.barPrefill || s >= BAR_IN) paced = Math.min(target, paced + T.FillRate * dt);
    const w = 16;
    const acc = w * w * (paced - fill) - 2 * w * vel;
    vel += acc * dt;
    fill = clamp(fill + vel * dt, fill, Math.max(paced, fill));
    if (fill >= paced) vel = 0;
    if (readyAt === null && !sc.noReveal && fill >= 0.995 && s >= g0 + T.MinAfterLogo) readyAt = s;
  }
  return { fill, readyAt };
}

// ------------------------------------------------------------------------------------------ backdrop
const SPLATS = [
  { img: "splat2", x: 190, y: 930, size: 760, rot: -20, color: [43, 91, 215], a: 0.14, drift: [7.0, 0.05, 11.0, 5, 9.0, 14, 13.0, 16], phase: 0 },
  { img: "splat4", x: 1790, y: 210, size: 860, rot: 160, color: [138, 60, 224], a: 0.14, drift: [8.5, 0.06, 12.5, 6, 10.0, 18, 7.5, 13], phase: 1.9 },
];
function drawBackdrop(ctx, t, intro) {
  const g = ctx.createLinearGradient(0, 0, 0, H);
  g.addColorStop(0, "#0b0c1e");
  g.addColorStop(1, "#170e2c");
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, W, H);
  // slow ink glows (lava-lamp): blue left, purple right, violet low
  const blobs = [
    [430 + 70 * Math.sin(t / 5.1), 330 + 50 * Math.cos(t / 6.3), 720, BLUE, 0.30],
    [1500 + 80 * Math.cos(t / 6.6), 760 + 60 * Math.sin(t / 5.4), 680, PURPLE, 0.28],
    [960 + 140 * Math.sin(t / 7.3), 1060 + 30 * Math.cos(t / 4.8), 560, [92, 52, 255], 0.20],
  ];
  for (const [x, y, r, c, a] of blobs) {
    const rg = ctx.createRadialGradient(x, y, 0, x, y, r);
    rg.addColorStop(0, rgba(c, a));
    rg.addColorStop(0.55, rgba(c, a * 0.35));
    rg.addColorStop(1, rgba(c, 0));
    ctx.fillStyle = rg;
    ctx.fillRect(0, 0, W, H);
  }
  // the faint ink splats: land with the intro, then drift, turn and swell (LoadingScreen.Timeline.splat)
  SPLATS.forEach((s, i) => {
    const u = t - (0.15 + i * 0.08);
    if (u <= 0) return;
    const scale = land(u, 0.55, 1.05, 0.22, 0.35);
    const d = u - 0.57;
    let sw = 0, turn = 0, x = 0, y = 0;
    if (d > 0) {
      const k = smooth(clamp(d / 1.5));
      const wave = (period, size, off) => k * size * (Math.sin(2 * Math.PI * d / period + s.phase + off) - Math.sin(s.phase + off));
      sw = wave(s.drift[0], s.drift[1], 0);
      turn = wave(s.drift[2], s.drift[3], 1.1);
      x = wave(s.drift[4], s.drift[5], 2.3);
      y = wave(s.drift[6], s.drift[7], 3.7);
    }
    const sign = i % 2 === 0 ? 1 : -1;
    const turnIn = 12 * sign * (1 - outCubic(clamp(u / 0.57)));
    const sz = s.size * scale * (1 + sw);
    drawCentered(ctx, tinted(s.img, s.color), s.x + x, s.y + y, sz, sz, s.rot + turnIn + turn * sign, s.a * clamp(u / 0.15));
  });
  // vignette
  const vg = ctx.createRadialGradient(W / 2, H / 2, H * 0.35, W / 2, H / 2, H * 1.05);
  vg.addColorStop(0, "rgba(0,0,0,0)");
  vg.addColorStop(1, "rgba(0,0,0,0.62)");
  ctx.fillStyle = vg;
  ctx.fillRect(0, 0, W, H);
  if (intro < 1) {
    ctx.fillStyle = `rgba(0,0,0,${1 - intro})`;
    ctx.fillRect(0, 0, W, H);
  }
}

// ------------------------------------------------------------------------------------------ the studio card (NL)
let NL; // letter boxes in design px, filled at boot from the emblem layout
function nlLayout() {
  // source px -> design px, the logo's letters centred on the card
  const L = window.NL_LAYOUT.letters;
  const x0 = Math.min(L.N.x, L.L.x), x1 = Math.max(L.N.x + L.N.w, L.L.x + L.L.w);
  const y0 = Math.min(L.N.y, L.L.y), y1 = Math.max(L.N.y + L.N.h, L.L.y + L.L.h);
  const k = CARD.logoW / (x1 - x0), cx = (x0 + x1) / 2, cy = (y0 + y1) / 2;
  const box = (b) => ({ x: CARD.x + (b.x + b.w / 2 - cx) * k, y: CARD.y + (b.y + b.h / 2 - cy) * k, w: b.w * k, h: b.h * k });
  return { N: box(L.N), L: box(L.L) };
}
function bezier(p0, p1, p2, u) {
  const a = (1 - u) * (1 - u), b = 2 * (1 - u) * u, c = u * u;
  return [a * p0[0] + b * p1[0] + c * p2[0], a * p0[1] + b * p1[1] + c * p2[1]];
}
function letterPose(name, c) {
  const home = NL[name];
  const isN = name === "N";
  const from = isN ? [-280, 1340] : [2200, -260];
  const ctrl = isN ? [home.x - 520, home.y + 120] : [home.x + 560, home.y - 130];
  const r0 = isN ? -165 : 150, over = isN ? 7 : -6;
  const u = clamp(c / T.Fly);
  const p = bezier(from, ctrl, [home.x, home.y], outCubic(u));
  let rot = c < T.Fly ? lerp(r0, over, outCubic(u)) : lerp(over, 0, outCubic(clamp((c - T.Fly) / (T.SettleEnd - T.Fly))));
  let sx = 1, sy = 1;
  const thud = bump(c - T.Fly, 0.07, 0.2);
  sx += 0.07 * thud;
  sy -= 0.09 * thud;
  const pop = punch(c - T.Tile, 1.07, 0.07, 0.22);
  sx *= pop; sy *= pop;
  let x = p[0], y = p[1];
  const e = clamp((c - T.ExitStart) / T.ExitDur);
  if (e > 0) {
    const ee = inCubic(e);
    x += (isN ? -1550 : 1550) * ee;
    y += (isN ? 420 : -380) * ee;
    rot += (isN ? -235 : 215) * ee;
    sx *= 1 + 0.12 * e; sy *= 1 + 0.12 * e;
  }
  return { x, y, rot, sx, sy, w: home.w, h: home.h };
}
function drawLetter(ctx, name, pose, fillY, alpha = 1) {
  // the dark silhouette, then the real art revealed from the bottom up to fillY (screen space); "full" = art only
  if (fillY === "full") {
    drawCentered(ctx, IMG["nl_" + name], pose.x, pose.y, pose.w, pose.h, pose.rot, alpha, pose.sx, pose.sy);
    return;
  }
  drawCentered(ctx, tinted("nl_" + name + "_mask", [96, 84, 170]), pose.x - 3, pose.y - 3, pose.w, pose.h, pose.rot, alpha * 0.85, pose.sx, pose.sy);
  drawCentered(ctx, tinted("nl_" + name + "_mask", SIL), pose.x, pose.y, pose.w, pose.h, pose.rot, alpha, pose.sx, pose.sy);
  if (fillY !== null && fillY < pose.y + pose.h) {
    ctx.save();
    ctx.beginPath();
    ctx.rect(0, fillY, W, H - fillY);
    ctx.clip();
    drawCentered(ctx, IMG["nl_" + name], pose.x, pose.y, pose.w, pose.h, pose.rot, alpha, pose.sx, pose.sy);
    ctx.restore();
  }
}
function drawTile(ctx, x, y, size, rot, alpha) {
  if (alpha <= 0 || size <= 1) return;
  ctx.save();
  ctx.globalAlpha *= alpha;
  ctx.translate(x, y);
  ctx.rotate(rot * Math.PI / 180);
  const s = size, r = s * 0.2;
  ctx.shadowColor = "rgba(0,0,0,0.5)";
  ctx.shadowBlur = 44;
  ctx.shadowOffsetY = 18;
  roundRect(ctx, -s / 2, -s / 2, s, s, r);
  const g = ctx.createLinearGradient(0, -s / 2, 0, s / 2);
  g.addColorStop(0, "rgb(73,191,252)");
  g.addColorStop(0.42, "rgb(8,118,252)");
  g.addColorStop(1, "rgb(0,60,232)");
  ctx.fillStyle = g;
  ctx.fill();
  ctx.shadowColor = "transparent";
  ctx.save();
  roundRect(ctx, -s / 2, -s / 2, s, s, r);
  ctx.clip();
  const hg = ctx.createRadialGradient(0, -s * 0.42, 0, 0, -s * 0.42, s * 0.62);
  hg.addColorStop(0, "rgba(140,220,255,0.55)");
  hg.addColorStop(1, "rgba(140,220,255,0)");
  ctx.fillStyle = hg;
  ctx.fillRect(-s / 2, -s / 2, s, s);
  ctx.restore();
  ctx.lineWidth = 5;
  ctx.strokeStyle = "rgba(255,255,255,0.18)";
  roundRect(ctx, -s / 2 + 3, -s / 2 + 3, s - 6, s - 6, r - 3);
  ctx.stroke();
  ctx.restore();
}
function drops(count, seed, o) {
  const next = rng(seed);
  const list = [];
  for (let i = 0; i < count; i++) {
    const ang = (i + next() * 0.8) / count * Math.PI * 2;
    list.push({ ang, dist: lerp(o.dist[0], o.dist[1], next()), size: lerp(o.size[0], o.size[1], next()), delay: next() * 0.04, hold: 0.32 + next() * 0.18 });
  }
  return list;
}
function drawDrops(ctx, t, x, y, radius, list, colorFn, squash = 1, gravity = 0) {
  for (let i = 0; i < list.length; i++) {
    const d = list[i];
    const u = t - d.delay;
    if (u <= 0 || u > d.hold + 0.3) continue;
    const slow = Math.exp(-13 * u);
    const r = radius * (0.85 + d.dist * (1 - slow));
    const px = x + Math.cos(d.ang) * r;
    const py = y + Math.sin(d.ang) * r * squash + gravity * u * u;
    const stretch = 1 + 1.3 * slow;
    let a = 1, grow = u < 0.05 ? lerp(0.5, 1, u / 0.05) : 1;
    if (u > d.hold) { const k = clamp((u - d.hold) / 0.3); a = 1 - k; grow *= 1 - 0.5 * k; }
    const w = d.size * grow * stretch, h = d.size * grow / Math.sqrt(stretch);
    drawCentered(ctx, tinted("droplet", colorFn(i)), px, py, w, h, d.ang * 180 / Math.PI, a);
  }
}
const TILE_DROPS = drops(12, 7, { dist: [0.28, 0.62], size: [16, 30] });
function drawCard(ctx, c) {
  if (c < -0.05 || c > T.CardEnd + 0.05) return;
  const spot = clamp((c + 0.05) / 0.4) * (1 - clamp((c - T.ExitStart) / 0.5));
  if (spot > 0) {
    const rg = ctx.createRadialGradient(CARD.x, CARD.y, 0, CARD.x, CARD.y, 520);
    rg.addColorStop(0, `rgba(150,120,255,${0.26 * spot})`);
    rg.addColorStop(0.6, `rgba(110,80,230,${0.1 * spot})`);
    rg.addColorStop(1, "rgba(110,80,230,0)");
    ctx.fillStyle = rg;
    ctx.fillRect(0, 0, W, H);
  }
  const top = CARD.y - 205, bottom = CARD.y + 205;
  const fillU = inOutCubic(clamp((c - T.FillStart) / (T.FillEnd - T.FillStart)));
  const fillY = c < T.FillStart ? null : fillU >= 1 ? "full" : lerp(bottom, top, fillU);
  // the tile behind the letters
  const tt = c - T.Tile;
  if (tt > 0) {
    const glow = (tt < 0.12 ? tt / 0.12 : lerp(1, 0.45, outCubic(clamp((tt - 0.12) / 0.6)))) * (1 - clamp((c - T.ExitStart) / 0.3));
    const gg = ctx.createRadialGradient(CARD.x, CARD.y, 0, CARD.x, CARD.y, 430);
    gg.addColorStop(0, `rgba(170,215,255,${0.42 * glow})`);
    gg.addColorStop(0.5, `rgba(90,150,255,${0.16 * glow})`);
    gg.addColorStop(1, "rgba(90,150,255,0)");
    ctx.fillStyle = gg;
    ctx.fillRect(0, 0, W, H);
    // ring burst
    const ru = clamp(tt / 0.5);
    if (ru < 1) {
      ctx.save();
      ctx.strokeStyle = `rgba(255,255,255,${0.55 * (1 - ru)})`;
      ctx.lineWidth = 18 * (1 - ru) + 1;
      ctx.beginPath();
      ctx.arc(CARD.x, CARD.y, 250 * lerp(1.0, 1.75, outCubic(ru)), 0, Math.PI * 2);
      ctx.stroke();
      ctx.restore();
    }
    drawDrops(ctx, tt, CARD.x, CARD.y, 300, TILE_DROPS, (i) => (i % 3 === 0 ? [255, 255, 255] : [90, 185, 255]), 1, 120);
  }
  // ghost trail while flying in
  const trailFade = 1 - clamp((c - 0.42) / 0.22);
  if (trailFade > 0 && c > 0) {
    [[0.03, 0.22], [0.06, 0.13], [0.09, 0.07]].forEach(([lag, a]) => {
      const cc = c - lag;
      if (cc <= 0) return;
      for (const n of ["N", "L"]) {
        const p = letterPose(n, cc);
        drawCentered(ctx, tinted("nl_" + n + "_mask", [60, 50, 110]), p.x, p.y, p.w, p.h, p.rot, a * trailFade, p.sx, p.sy);
      }
    });
  }
  const nP = letterPose("N", c), lP = letterPose("L", c);
  // shine across the card while it holds: draw the card group into a layer, then a white band (source-atop)
  const shineU = (c - T.ShineAt) / T.ShineDur;
  if (shineU > 0 && shineU < 1) {
    const layer = canvasOf(W, H);
    const lc = layer.getContext("2d");
    drawLetter(lc, "N", nP, fillY);
    drawLetter(lc, "L", lP, fillY);
    lc.globalCompositeOperation = "source-atop";
    const bx = lerp(CARD.x - 380, CARD.x + 380, shineU);
    const bg = lc.createLinearGradient(bx - 90, 0, bx + 90, 0);
    bg.addColorStop(0, "rgba(255,255,255,0)");
    bg.addColorStop(0.5, "rgba(255,255,255,0.55)");
    bg.addColorStop(1, "rgba(255,255,255,0)");
    lc.fillStyle = bg;
    lc.fillRect(bx - 90, 0, 180, H);
    ctx.drawImage(layer, 0, 0);
  } else {
    drawLetter(ctx, "N", nP, fillY);
    drawLetter(ctx, "L", lP, fillY);
  }
  // caption
  const ci = clamp((c - T.CaptionIn) / 0.25) * (1 - clamp((c - T.CaptionOut) / 0.2));
  if (ci > 0) {
    ctx.save();
    ctx.globalAlpha *= ci;
    ctx.font = font(30);
    ctx.textAlign = "center";
    ctx.textBaseline = "middle";
    ctx.letterSpacing = "3px";
    ctx.fillStyle = "rgba(255,255,255,0.85)";
    ctx.fillText("NightKillerYT  ×  LiamBorn", CARD.x, CARD.y + 270 + 10 * (1 - outCubic(ci)));
    ctx.restore();
  }
}

// ------------------------------------------------------------------------------------------ the game logo
const LOGO_DROPS = drops(14, 11, { dist: [0.22, 0.5], size: [14, 28] });
function drawLogo(ctx, g, extraScale, shotKick) {
  if (g < 0) return;
  const a = clamp(g / 0.1);
  let s = g < 0.18 ? lerp(0.86, 1.035, outQuart(g / 0.18)) : lerp(1.035, 1, outCubic(clamp((g - 0.18) / 0.24)));
  s *= extraScale * shotKick;
  const float = 4 * Math.sin(2 * Math.PI * (g - 0.5) / 3.2) * smooth(clamp((g - 0.5) / 1.0));
  const x = LOGO.x, y = LOGO.y + float;
  // glow bloom behind
  const ga = g < 0.25 ? 0.55 * g / 0.25 : lerp(0.55, 0.3, outCubic(clamp((g - 0.25) / 0.6)));
  for (const [dx, c] of [[-250, BLUE], [250, PURPLE]]) {
    const rg = ctx.createRadialGradient(x + dx, y, 0, x + dx, y, 440 * s);
    rg.addColorStop(0, rgba(c, ga * a));
    rg.addColorStop(1, rgba(c, 0));
    ctx.fillStyle = rg;
    ctx.fillRect(0, 0, W, H);
  }
  drawDrops(ctx, g - 0.04, x, y, 420, LOGO_DROPS, (i) => (i % 2 === 0 ? [80, 170, 255] : [205, 110, 255]), 0.45, 90);
  const w = LOGO.w * s, h = LOGO.h * s;
  // shine sweep every ShineEvery s (the first at 1.0 s)
  const k = (g - 1.0) % T.ShineEvery;
  const shineU = g > 1.0 && k < 0.8 ? k / 0.8 : -1;
  if (shineU >= 0) {
    const layer = canvasOf(w + 4, h + 4);
    const lc = layer.getContext("2d");
    lc.drawImage(IMG.inkshot, 2, 2, w, h);
    lc.globalCompositeOperation = "source-atop";
    const bx = lerp(-0.15 * w, 1.15 * w, shineU);
    const bg = lc.createLinearGradient(bx - 80, 0, bx + 80, 0);
    bg.addColorStop(0, "rgba(255,255,255,0)");
    bg.addColorStop(0.5, "rgba(255,255,255,0.42)");
    bg.addColorStop(1, "rgba(255,255,255,0)");
    lc.fillStyle = bg;
    lc.fillRect(0, 0, w + 4, h + 4);
    drawCentered(ctx, layer, x, y, w + 4, h + 4, 0, a);
  } else {
    drawCentered(ctx, IMG.inkshot, x, y, w, h, 0, a);
  }
}
// the crosshair "O" in screen space
const O_POS = [LOGO.x + (1501 / 1983 - 0.5) * LOGO.w, LOGO.y + (405 / 793 - 0.5) * LOGO.h];

// ------------------------------------------------------------------------------------------ the dev + speech bubble
function devPose(sc, t) {
  const dev = DEVS[sc.dev];
  const k = outQuint(clamp((t + (sc.uiShift || 0) - T.UiIn) / T.UiInDur));
  let y = (1 - k) * (dev.h + 40);
  let sx = 1, sy = 1 + 0.012 * Math.sin(2 * Math.PI * t / 2.6);
  let rot = 0.8 * Math.sin(2 * Math.PI * t / 4.1);
  for (const tap of sc.taps || []) {
    const u = t - tap;
    if (u > 0 && u < 0.4) {
      y -= 24 * Math.sin(Math.PI * clamp(u / 0.3));
      const land = bump(u - 0.28, 0.04, 0.1);
      sx += 0.08 * land; sy -= 0.1 * land;
      rot += 6 * Math.sin(Math.PI * clamp(u / 0.3)) * (sc.taps.indexOf(tap) % 2 ? -1 : 1);
    }
  }
  let color = 0;
  if (sc.secret) {
    const [s0, s1] = sc.secret;
    color = clamp((t - s0) / 0.35) * (1 - clamp((t - s1) / 0.4));
  }
  return { y, sx, sy, rot, color };
}
function drawDev(ctx, sc, t) {
  const dev = DEVS[sc.dev];
  const im = IMG[dev.img];
  const h = dev.h, w = h * im.width / im.height;
  const p = devPose(sc, t);
  const cx = 196, bottom = H + dev.crop + p.y;
  ctx.save();
  ctx.translate(cx, bottom);
  ctx.rotate(p.rot * Math.PI / 180);
  ctx.scale(p.sx, p.sy);
  // glow behind, rim, silhouette, then the real colours for the secret
  const rg = ctx.createRadialGradient(0, -h * 0.55, 0, 0, -h * 0.55, h * 0.75);
  rg.addColorStop(0, rgba(dev.rim, 0.22));
  rg.addColorStop(1, rgba(dev.rim, 0));
  ctx.fillStyle = rg;
  ctx.fillRect(-h, -h * 1.4, h * 2, h * 1.4);
  ctx.drawImage(tinted(dev.img, dev.rim), -w / 2 - 5, -h - 4, w, h);
  ctx.drawImage(tinted(dev.img, SIL), -w / 2, -h, w, h);
  if (p.color > 0) {
    ctx.globalAlpha = p.color;
    ctx.drawImage(im, -w / 2, -h, w, h);
    ctx.globalAlpha = 1;
    const flash = sc.secret ? clamp(1 - (t - sc.secret[0]) / 0.3) : 0;
    if (flash > 0 && t >= sc.secret[0]) {
      ctx.globalAlpha = 0.8 * flash;
      ctx.drawImage(tinted(dev.img, [255, 255, 255]), -w / 2, -h, w, h);
      ctx.globalAlpha = 1;
    }
  }
  ctx.restore();
  if (sc.secret) drawDrops(ctx, t - sc.secret[0], cx, bottom - h * 0.55, 150, LOGO_DROPS, (i) => (i % 2 ? dev.rim : [255, 255, 255]), 1, 200);
}
function currentLine(sc, t) {
  let cur = null;
  for (const b of sc.bubble) if (b[0] <= t) cur = b;
  return cur;
}
function wrapLines(ctx, text, maxW) {
  const words = text.split(" ");
  const lines = [];
  let line = "";
  for (const w of words) {
    const test = line ? line + " " + w : w;
    if (ctx.measureText(test).width > maxW && line) { lines.push(line); line = w; } else line = test;
  }
  if (line) lines.push(line);
  return lines;
}
function drawBubble(ctx, sc, t) {
  const line = currentLine(sc, t);
  const enter = t + (sc.uiShift || 0) - (T.UiIn + 0.3);
  if (!line || enter <= 0) return;
  const dev = DEVS[line[1]];
  const age = t - line[0];
  const shown = Math.max(0, Math.floor((age - 0.1) * T.TypeRate));
  const full = line[2];
  const text = full.slice(0, shown);
  const typing = shown < full.length;
  ctx.save();
  ctx.font = font(30);
  const maxW = 820;
  const lines = wrapLines(ctx, full, maxW);
  const widest = Math.max(...lines.map((l) => ctx.measureText(l).width));
  const padX = 28, lineH = 38;
  const bw = widest + padX * 2, bh = lines.length * lineH + 26;
  const x0 = 344, yc = 1004 - (lines.length - 1) * lineH / 2;
  const y0 = yc - bh / 2;
  // pop on entry and on each new line (from the tail)
  const s = land(enter, 0.6, 1.05, 0.12, 0.2) * punch(age, line[3] === "tap" || line[3] === "secret" ? 1.08 : 1.04, 0.06, 0.18);
  const tailX = x0 - 2, tailY = y0 + bh * 0.62;
  ctx.translate(tailX, tailY);
  ctx.scale(s, s);
  ctx.translate(-tailX, -tailY);
  // name tag
  ctx.font = font(22);
  ctx.letterSpacing = "2px";
  ctx.fillStyle = rgba(dev.rim);
  ctx.textBaseline = "alphabetic";
  ctx.fillText(dev.name + "  •  DEV", x0 + 8, y0 - 12);
  ctx.letterSpacing = "0px";
  // bubble + tail
  ctx.shadowColor = "rgba(0,0,0,0.35)";
  ctx.shadowBlur = 18;
  ctx.shadowOffsetY = 6;
  ctx.fillStyle = line[3] === "secret" ? "#fff6c9" : "#ffffff";
  roundRect(ctx, x0, y0, bw, bh, 26);
  ctx.fill();
  ctx.beginPath();
  ctx.moveTo(x0 + 2, tailY - 16);
  ctx.lineTo(x0 - 20, tailY + 14);
  ctx.lineTo(x0 + 26, tailY + 6);
  ctx.closePath();
  ctx.fill();
  ctx.shadowColor = "transparent";
  // typed text (line by line)
  ctx.font = font(30);
  ctx.fillStyle = "#17142a";
  ctx.textBaseline = "middle";
  let left = shown;
  lines.forEach((l, i) => {
    const part = l.slice(0, Math.max(0, left));
    left -= l.length + 1;
    ctx.fillText(part, x0 + padX, y0 + 13 + lineH * (i + 0.5));
    if (typing && left < 0 && left > -l.length - 2 && Math.floor(t * 3) % 2 === 0) {
      const cw = ctx.measureText(part).width;
      ctx.fillRect(x0 + padX + cw + 3, y0 + 13 + lineH * i + 8, 3, lineH - 16);
    }
  });
  ctx.restore();
}

// ------------------------------------------------------------------------------------------ the loading block
const STATUS = [[0.25, "Joining the server..."], [0.4, "Starting up..."], [0.65, "Fetching your save..."], [0.85, "Loading the lobby..."], [1.01, "Loading pictures..."]];
function drawLoading(ctx, t, fill, readyAt, ut) {
  const k = outQuint(clamp((ut - T.UiIn) / T.UiInDur));
  if (k <= 0) return;
  ctx.save();
  ctx.globalAlpha *= k;
  ctx.translate(0, (1 - k) * 140);
  const ready = readyAt !== null && t >= readyAt;
  const rp = ready ? punch(t - readyAt, 1.18, 0.06, 0.22) : 1;
  // label + percentage
  ctx.textBaseline = "alphabetic";
  ctx.font = font(36);
  ctx.letterSpacing = "4px";
  ctx.fillStyle = "#ffffff";
  ctx.save();
  ctx.translate(BAR.x, 958);
  ctx.scale(rp, rp);
  ctx.fillText(ready ? "READY!" : "LOADING", 0, 0);
  ctx.restore();
  ctx.letterSpacing = "1px";
  ctx.font = font(36);
  ctx.textAlign = "right";
  ctx.fillText(Math.round(fill * 100) + "%", BAR.x + BAR.w, 958);
  ctx.textAlign = "left";
  // the bar
  const x = BAR.x, y = BAR.y, w = BAR.w, h = BAR.h;
  ctx.fillStyle = "rgba(9,10,26,0.92)";
  roundRect(ctx, x, y, w, h, h / 2);
  ctx.fill();
  const fw = (w - 8) * fill;
  if (fw > 2) {
    ctx.save();
    roundRect(ctx, x + 4, y + 4, Math.max(h - 8, fw), h - 8, (h - 8) / 2);
    ctx.clip();
    const fg = ctx.createLinearGradient(x + 4, 0, x + 4 + w - 8, 0);
    fg.addColorStop(0, rgba(BLUE));
    fg.addColorStop(1, rgba(PURPLE));
    ctx.fillStyle = fg;
    ctx.fillRect(x + 4, y + 4, fw, h - 8);
    // moving stripes + gloss
    ctx.fillStyle = "rgba(255,255,255,0.16)";
    const off = (t * 60) % 36;
    for (let sx = x - 40 + off; sx < x + fw + 40; sx += 36) {
      ctx.beginPath();
      ctx.moveTo(sx, y + h);
      ctx.lineTo(sx + 14, y + h);
      ctx.lineTo(sx + 14 + 16, y);
      ctx.lineTo(sx + 16, y);
      ctx.closePath();
      ctx.fill();
    }
    ctx.fillStyle = "rgba(255,255,255,0.28)";
    ctx.fillRect(x + 4, y + 6, fw, 4);
    if (ready) {
      ctx.fillStyle = `rgba(255,255,255,${0.7 * clamp(1 - (t - readyAt) / 0.35)})`;
      ctx.fillRect(x + 4, y + 4, fw, h - 8);
    }
    ctx.restore();
  }
  ctx.lineWidth = 3;
  ctx.strokeStyle = "rgba(255,255,255,0.95)";
  roundRect(ctx, x, y, w, h, h / 2);
  ctx.stroke();
  // the splat head riding the fill's edge
  if (fill > 0.01) {
    const hx = x + 4 + fw, hy = y + h / 2;
    drawCentered(ctx, tinted("splat1", [218, 120, 255]), hx, hy, 40, 40, fill * 260, 1);
  }
  // status
  ctx.font = font(23);
  ctx.letterSpacing = "0px";
  ctx.fillStyle = "rgba(255,255,255,0.66)";
  let status = "Let's go!";
  if (!ready) for (const [lim, s] of STATUS) { if (fill < lim) { status = s; break; } }
  ctx.fillText(status, x + 2, 1040);
  ctx.restore();
}

// ------------------------------------------------------------------------------------------ easter egg: the shot
function drawShotEgg(ctx, sc, t) {
  if (sc.shot === undefined) return;
  const u = t - sc.shot;
  if (u < 0 || u > 2.2) return;
  // lock-on ring snapping onto the O
  const ru = clamp(u / 0.18);
  if (u < 0.6) {
    ctx.save();
    ctx.globalAlpha = 1 - clamp((u - 0.35) / 0.25);
    ctx.strokeStyle = "#ffffff";
    ctx.lineWidth = 6;
    const rr = lerp(140, 70, outCubic(ru));
    ctx.beginPath();
    ctx.arc(O_POS[0], O_POS[1], rr, 0, Math.PI * 2);
    ctx.stroke();
    for (let i = 0; i < 4; i++) {
      const a = i * Math.PI / 2;
      ctx.beginPath();
      ctx.moveTo(O_POS[0] + Math.cos(a) * (rr - 22), O_POS[1] + Math.sin(a) * (rr - 22));
      ctx.lineTo(O_POS[0] + Math.cos(a) * (rr + 26), O_POS[1] + Math.sin(a) * (rr + 26));
      ctx.stroke();
    }
    ctx.restore();
  }
  // the ink splat hits the screen (top right) and drips down, then dries
  const hit = u - 0.1;
  if (hit > 0) {
    const sx = 1490, sy = 250;
    const s = land(hit, 0.2, 1.06, 0.08, 0.14);
    const dry = clamp((hit - 1.3) / 0.6);
    const a = 0.94 * (1 - dry * dry);
    drawCentered(ctx, tinted("splat3", [178, 70, 255]), sx, sy, 380 * s, 380 * s, 25, a);
    drawCentered(ctx, tinted("splat3", [235, 160, 255]), sx - 30, sy - 34, 110 * s, 110 * s, 25, a * 0.55);
    ctx.save();
    ctx.globalAlpha = a;
    ctx.fillStyle = rgba([178, 70, 255]);
    for (const [dx, len, wid] of [[-70, 170, 22], [20, 250, 26], [95, 120, 18]]) {
      const l = len * outCubic(clamp((hit - 0.12) / 1.2));
      roundRect(ctx, sx + dx - wid / 2, sy + 60, wid, l, wid / 2);
      ctx.fill();
      ctx.beginPath();
      ctx.arc(sx + dx, sy + 60 + l, wid * 0.62, 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.restore();
    drawDrops(ctx, hit, sx, sy, 170, LOGO_DROPS, (i) => (i % 2 ? [178, 70, 255] : [230, 150, 255]), 1, 260);
  }
}

// ------------------------------------------------------------------------------------------ cursor
function cursorAt(sc, t) {
  const path = sc.cursor;
  if (!path) return null;
  if (t <= path[0][0]) return [path[0][1], path[0][2]];
  for (let i = 1; i < path.length; i++) {
    if (t <= path[i][0]) {
      const [t0, x0, y0] = path[i - 1], [t1, x1, y1] = path[i];
      const u = inOutCubic(clamp((t - t0) / (t1 - t0)));
      return [lerp(x0, x1, u), lerp(y0, y1, u)];
    }
  }
  const last = path[path.length - 1];
  return [last[1], last[2]];
}
function drawCursor(ctx, sc, t) {
  const p = cursorAt(sc, t);
  if (!p) return;
  for (const c of sc.clicks || []) {
    const u = t - c;
    if (u > 0 && u < 0.4) {
      ctx.save();
      ctx.strokeStyle = `rgba(255,255,255,${0.8 * (1 - u / 0.4)})`;
      ctx.lineWidth = 4;
      ctx.beginPath();
      ctx.arc(p[0], p[1], 10 + 50 * outCubic(u / 0.4), 0, Math.PI * 2);
      ctx.stroke();
      ctx.restore();
    }
  }
  const press = (sc.clicks || []).some((c) => t - c > 0 && t - c < 0.1) ? 0.88 : 1;
  ctx.save();
  ctx.translate(p[0], p[1]);
  ctx.scale(1.35 * press, 1.35 * press);
  ctx.beginPath();
  ctx.moveTo(0, 0); ctx.lineTo(0, 26); ctx.lineTo(7, 20); ctx.lineTo(12, 31); ctx.lineTo(17, 29); ctx.lineTo(12, 18); ctx.lineTo(21, 18);
  ctx.closePath();
  ctx.fillStyle = "#ffffff";
  ctx.strokeStyle = "#000000";
  ctx.lineWidth = 2;
  ctx.fill();
  ctx.stroke();
  ctx.restore();
}

// ------------------------------------------------------------------------------------------ frame
const layerCanvas = typeof document !== "undefined" ? document.createElement("canvas") : null;
function renderFrame(ctx, sceneName, t) {
  const sc = SCENES[sceneName];
  const bar = barAt(sc, t);
  const R = bar.readyAt;
  const fadeStart = R !== null ? R + T.ReadyHold : Infinity;
  const fade = 1 - clamp((t - fadeStart) / T.FadeDur);
  ctx.save();
  ctx.clearRect(0, 0, W, H);
  // the lobby under the loading screen once it fades: the world blurred, the UI sharp
  if (t >= fadeStart) {
    const bu = clamp((t - fadeStart - T.FadeDur * 0.6) / T.BlurDur);
    const blur = T.BlurMax * (1 - outCubic(bu));
    ctx.save();
    if (blur > 0.3) ctx.filter = `blur(${blur.toFixed(2)}px)`;
    const m = 40; // overscan so the blur has no dark edges
    ctx.drawImage(IMG.lobby_world, -m, -m, W + 2 * m, H + 2 * m);
    ctx.restore();
    const ua = clamp((t - fadeStart - 0.12) / 0.35);
    ctx.save();
    ctx.globalAlpha = ua;
    ctx.drawImage(IMG.lobby_ui, 0, (1 - outCubic(ua)) * 14, W, H);
    ctx.restore();
  }
  if (fade > 0) {
    if (layerCanvas.width !== W || layerCanvas.height !== H) { layerCanvas.width = W; layerCanvas.height = H; }
    const lc = layerCanvas.getContext("2d");
    lc.save();
    lc.clearRect(0, 0, W, H);
    const ut = t + (sc.uiShift || 0);
    drawBackdrop(lc, ut, clamp(ut / T.BackdropIn));
    const c = t - sc.s0;
    drawCard(lc, c);
    const g = t - (sc.s0 + T.GameAt);
    const push = t >= fadeStart ? 1 + 0.12 * outCubic(clamp((t - fadeStart) / T.FadeDur)) : 1;
    const dip = R !== null ? 1 - 0.03 * Math.sin(Math.PI * clamp((t - R - 0.04) / 0.26)) : 1;
    const kick = sc.shot !== undefined ? 1 - 0.035 * bump(t - sc.shot, 0.04, 0.2) : 1;
    drawLogo(lc, g, push * dip, kick);
    drawDev(lc, sc, t);
    drawBubble(lc, sc, t);
    drawLoading(lc, t, bar.fill, R, ut);
    drawShotEgg(lc, sc, t);
    lc.restore();
    ctx.globalAlpha = fade;
    ctx.drawImage(layerCanvas, 0, 0);
    ctx.globalAlpha = 1;
  }
  drawCursor(ctx, sc, t);
  ctx.restore();
  return { fill: bar.fill, readyAt: R };
}

const STILLS = {
  s01_backdrop: { scene: "join", t: 0.32 },
  s02_flyin: { scene: "join", t: 0.35 + 0.22 },
  s03_landed: { scene: "join", t: 0.35 + 0.8 },
  s04_filling: { scene: "join", t: 0.35 + 1.08 },
  s05_tile: { scene: "join", t: 0.35 + 1.46 },
  s06_shine: { scene: "join", t: 0.35 + 1.78 },
  s07_exit: { scene: "join", t: 0.35 + 2.34 },
  s08_logo_pop: { scene: "join", t: 0.35 + 2.74 + 0.12 },
  s09_loading: { scene: "join", t: 6.6 },
  s10_ready: { scene: "join", t: 8.5 },
  s11_reveal: { scene: "join", t: 9.0 },
  s12_lobby: { scene: "join", t: 11.0 },
  s13_egg_taps: { scene: "eggs", t: 1.9 },
  s14_egg_secret: { scene: "eggs", t: 3.6 },
  s15_egg_shot: { scene: "eggs", t: 6.95 },
  s16_night: { scene: "night", t: 3.0 },
};

async function boot(canvas) {
  await loadAssets(ASSETS);
  await document.fonts.load("30px FredokaOne");
  NL = nlLayout();
  const ctx = canvas.getContext("2d");
  return ctx;
}
