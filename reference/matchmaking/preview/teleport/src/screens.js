// The Teleport screen and the arrival loading screen, drawn in the INKSHOT loading screen V2's own look
// (reference/loading_screen_v2: PLAN.md §3, preview/src/main.js): the navy -> plum ink backdrop, the INKSHOT logo pop,
// the developer silhouette with the typed tip bubble, the LOADING block with its ink bar. New for matchmaking:
// three gooey ink dots in a size wave (the teleport's "working" sign), labels TELEPORTING / LOADING / WAITING FOR
// PLAYERS, a status line with the mode and map, and the bar splitting into one segment per player for the roster.
// Everything is a pure function of the scene time t. The GUI's own clock g stops while the client is between servers
// (Roblox renders the SetTeleportGui copy, but no script runs), so the frozen frame is shown honestly.
const W = 1920, H = 1080;
const clamp = (x, a = 0, b = 1) => Math.max(a, Math.min(b, x));
const lerp = (a, b, u) => a + (b - a) * u;
const outQuint = (u) => 1 - Math.pow(1 - u, 5);
const outQuart = (u) => 1 - Math.pow(1 - u, 4);
const outCubic = (u) => 1 - Math.pow(1 - u, 3);
const smooth = (u) => u * u * (3 - 2 * u);
const rgba = (c, a = 1) => `rgba(${Math.round(c[0])},${Math.round(c[1])},${Math.round(c[2])},${a})`;
function land(t, from, peak, hit, settle) {
  if (t <= 0) return from;
  if (t < hit) return lerp(from, peak, outQuart(t / hit));
  return lerp(peak, 1, outCubic(clamp((t - hit) / settle)));
}
function punch(t, peak, up = 0.06, down = 0.18) {
  if (t <= 0 || t >= up + down) return 1;
  if (t < up) return lerp(1, peak, outQuart(t / up));
  return lerp(peak, 1, outCubic((t - up) / down));
}
function rng(seed) {
  let s = Math.floor(seed) % 2147483647;
  if (s <= 0) s += 2147483646;
  return () => { s = (s * 48271) % 2147483647; return s / 2147483647; };
}

export const BLUE = [46, 150, 255], PURPLE = [196, 74, 255], LIME = [178, 240, 44], SIL = [11, 9, 20];
export const TANGERINE = [255, 138, 20], COBALT = [47, 91, 255], BOT = [176, 182, 200];
const DEVS = {
  liam: { img: "dev_liam", name: "LIAM", rim: [70, 165, 255], h: 300, crop: 18 },
  night: { img: "dev_night", name: "NIGHT", rim: [196, 96, 255], h: 430, crop: 150 },
};
const LOGO = { x: 960, y: 452, w: 960, h: 384 };
const BAR = { x: 1440, y: 982, w: 420, h: 24 };
const DOTS = { x: 960, y: 548, gap: 66, r: 21, grow: 13, hop: 6 };
export const T = { ReadyHold: 0.32, FadeDur: 0.5, FillRate: 0.55, TypeRate: 44, UiInDur: 0.6 };

// ---------------------------------------------------------------- assets
const IMG = {};
export function loadScreenArt() {
  const names = ["inkshot", "dev_liam", "dev_night", "droplet", "splat1", "splat2", "splat3", "splat4"];
  return Promise.all(names.map((k) => new Promise((res, rej) => { const im = new Image(); im.onload = () => { IMG[k] = im; res(); }; im.onerror = () => rej(new Error("art " + k)); im.src = `art/ls/${k}.webp`; })));
}
const canvasOf = (w, h) => { const c = document.createElement("canvas"); c.width = Math.max(1, Math.round(w)); c.height = Math.max(1, Math.round(h)); return c; };
const tintCache = new Map();
function tinted(name, color) {
  const key = name + color.join(",");
  if (tintCache.has(key)) return tintCache.get(key);
  const im = IMG[name]; const c = canvasOf(im.width, im.height); const g = c.getContext("2d");
  g.drawImage(im, 0, 0); g.globalCompositeOperation = "source-in"; g.fillStyle = rgba(color); g.fillRect(0, 0, c.width, c.height);
  tintCache.set(key, c); return c;
}
function drawCentered(ctx, img, x, y, w, h, rot = 0, alpha = 1, sx = 1, sy = 1) {
  if (alpha <= 0.001 || w <= 0 || h <= 0) return;
  ctx.save(); ctx.globalAlpha *= alpha; ctx.translate(x, y); if (rot) ctx.rotate(rot * Math.PI / 180); ctx.scale(sx, sy);
  ctx.drawImage(img, -w / 2, -h / 2, w, h); ctx.restore();
}
export function roundRect(ctx, x, y, w, h, r) {
  r = Math.min(r, w / 2, h / 2);
  ctx.beginPath(); ctx.moveTo(x + r, y); ctx.arcTo(x + w, y, x + w, y + h, r); ctx.arcTo(x + w, y + h, x, y + h, r);
  ctx.arcTo(x, y + h, x, y, r); ctx.arcTo(x, y, x + w, y, r); ctx.closePath();
}
const font = (size) => `${size}px FredokaOne`;

// ---------------------------------------------------------------- droplets (V2)
function dropList(count, seed, o) {
  const next = rng(seed); const list = [];
  for (let i = 0; i < count; i++) {
    const ang = (i + next() * 0.8) / count * Math.PI * 2;
    list.push({ ang, dist: lerp(o.dist[0], o.dist[1], next()), size: lerp(o.size[0], o.size[1], next()), delay: next() * 0.04, hold: 0.32 + next() * 0.18 });
  }
  return list;
}
function drawDrops(ctx, t, x, y, radius, list, colorFn, squash = 1, gravity = 0) {
  for (let i = 0; i < list.length; i++) {
    const d = list[i]; const u = t - d.delay;
    if (u <= 0 || u > d.hold + 0.3) continue;
    const slow = Math.exp(-13 * u);
    const r = radius * (0.85 + d.dist * (1 - slow));
    const px = x + Math.cos(d.ang) * r, py = y + Math.sin(d.ang) * r * squash + gravity * u * u;
    const stretch = 1 + 1.3 * slow;
    let a = 1, grow = u < 0.05 ? lerp(0.5, 1, u / 0.05) : 1;
    if (u > d.hold) { const k = clamp((u - d.hold) / 0.3); a = 1 - k; grow *= 1 - 0.5 * k; }
    drawCentered(ctx, tinted("droplet", colorFn(i)), px, py, d.size * grow * stretch, d.size * grow / Math.sqrt(stretch), d.ang * 180 / Math.PI, a);
  }
}
const LOGO_DROPS = dropList(14, 11, { dist: [0.22, 0.5], size: [14, 28] });
const DOT_DROPS = [0, 1, 2].map((i) => dropList(7, 40 + i, { dist: [0.6, 1.6], size: [9, 17] }));
const SEG_DROPS = [0, 1, 2, 3, 4, 5].map((i) => dropList(6, 70 + i, { dist: [0.3, 0.9], size: [7, 12] }));

// ---------------------------------------------------------------- backdrop (V2), the over-the-world tint
const SPLATS = [
  { img: "splat2", x: 190, y: 930, size: 760, rot: -20, color: [43, 91, 215], a: 0.14 },
  { img: "splat4", x: 1790, y: 210, size: 860, rot: 160, color: [138, 60, 224], a: 0.14 },
];
function drawBackdrop(ctx, g, alpha) {
  if (alpha <= 0.001) return;
  ctx.save(); ctx.globalAlpha *= alpha;
  const gr = ctx.createLinearGradient(0, 0, 0, H); gr.addColorStop(0, "#0b0c1e"); gr.addColorStop(1, "#170e2c");
  ctx.fillStyle = gr; ctx.fillRect(0, 0, W, H);
  const blobs = [
    [430 + 70 * Math.sin(g / 5.1), 330 + 50 * Math.cos(g / 6.3), 720, BLUE, 0.30],
    [1500 + 80 * Math.cos(g / 6.6), 760 + 60 * Math.sin(g / 5.4), 680, PURPLE, 0.28],
    [960 + 140 * Math.sin(g / 7.3), 1060 + 30 * Math.cos(g / 4.8), 560, [92, 52, 255], 0.20],
  ];
  for (const [x, y, r, c, a] of blobs) {
    const rg = ctx.createRadialGradient(x, y, 0, x, y, r);
    rg.addColorStop(0, rgba(c, a)); rg.addColorStop(0.55, rgba(c, a * 0.35)); rg.addColorStop(1, rgba(c, 0));
    ctx.fillStyle = rg; ctx.fillRect(0, 0, W, H);
  }
  SPLATS.forEach((s, i) => {
    const sw = 0.04 * Math.sin(2 * Math.PI * g / 9 + i * 1.7), turn = 6 * Math.sin(2 * Math.PI * g / 12 + i);
    drawCentered(ctx, tinted(s.img, s.color), s.x + 8 * Math.sin(g / 4 + i), s.y + 10 * Math.cos(g / 5 + i), s.size * (1 + sw), s.size * (1 + sw), s.rot + turn, s.a);
  });
  const vg = ctx.createRadialGradient(W / 2, H / 2, H * 0.35, W / 2, H / 2, H * 1.05);
  vg.addColorStop(0, "rgba(0,0,0,0)"); vg.addColorStop(1, "rgba(0,0,0,0.62)");
  ctx.fillStyle = vg; ctx.fillRect(0, 0, W, H);
  ctx.restore();
}
// over the blurred world (still in the old server): the backdrop's navy -> plum at partial opacity
function drawTint(ctx, alpha) {
  if (alpha <= 0.001) return;
  ctx.save(); ctx.globalAlpha *= alpha;
  const gr = ctx.createLinearGradient(0, 0, 0, H); gr.addColorStop(0, "#0b0c1e"); gr.addColorStop(1, "#170e2c");
  ctx.fillStyle = gr; ctx.fillRect(0, 0, W, H);
  const vg = ctx.createRadialGradient(W / 2, H / 2, H * 0.3, W / 2, H / 2, H * 1.0);
  vg.addColorStop(0, "rgba(0,0,0,0)"); vg.addColorStop(1, "rgba(0,0,0,0.5)");
  ctx.fillStyle = vg; ctx.fillRect(0, 0, W, H);
  ctx.restore();
}

// ---------------------------------------------------------------- the three gooey ink dots
// A size wave: each dot swells 21 -> 34 px (radius) and hops 6 px in 0.6 s, one after another (0.2 s apart, 1.2 s cycle).
// Gooey: the dots are blurred together and cut at a threshold (metaballs), so a swelling dot pulls a neck of ink
// towards its neighbour; a dark outline and a gloss highlight make them the lobby's lime ink. (In Roblox: a 24-frame
// flipbook of this loop on one 1024 px sheet, stepped with ImageRectOffset; or three ImageLabels + UIScale tweens.)
const DOT_CYC = 1.2, DOT_BUMP = 0.6, DOT_OFF = 0.2;
export function dotBump(g, i) {
  const u = ((((g - i * DOT_OFF) % DOT_CYC) + DOT_CYC) % DOT_CYC) / DOT_BUMP;
  return u >= 1 ? 0 : Math.pow(Math.sin(Math.PI * u), 2);
}
const gooA = typeof document !== "undefined" ? canvasOf(720, 280) : null;
const gooB = typeof document !== "undefined" ? canvasOf(720, 280) : null;
function drawDots(ctx, sp, g, alpha, color = LIME) {
  if (!sp.dots || alpha <= 0.001) return;
  const d = sp.dots; const gin = g - d.gAt;
  if (gin <= 0) return;
  const ox = DOTS.x - 360, oy = DOTS.y - 150;
  const dots = [0, 1, 2].map((i) => {
    const b = dotBump(g, i);
    let s = land(gin - 0.07 * i, 0, 1.18, 0.12, 0.16);
    let gone = false, burstT = null;
    if (d.gBurst !== undefined) {
      burstT = g - d.gBurst - 0.07 * i;
      if (burstT > 0) { if (burstT < 0.07) s *= lerp(1, 1.32, outQuart(burstT / 0.07)); else gone = true; }
    }
    return { x: DOTS.x + (i - 1) * DOTS.gap, y: DOTS.y - DOTS.hop * b, r: (DOTS.r + DOTS.grow * b) * s, b, gone, burstT };
  });
  // metaball pass
  const a = gooA.getContext("2d"), bctx = gooB.getContext("2d");
  a.clearRect(0, 0, 720, 280); bctx.clearRect(0, 0, 720, 280);
  a.fillStyle = "#000";
  for (const p of dots) { if (p.gone || p.r < 0.5) continue; a.beginPath(); a.ellipse(p.x - ox, p.y - oy + 2, p.r * (1 + 0.06 * p.b), p.r * (1 - 0.05 * p.b), 0, 0, Math.PI * 2); a.fill(); }
  bctx.filter = "blur(9px)"; bctx.drawImage(gooA, 0, 0); bctx.filter = "none";
  const img = bctx.getImageData(0, 0, 720, 280), px = img.data;
  const ss = (e0, e1, v) => { const u = clamp((v - e0) / (e1 - e0)); return u * u * (3 - 2 * u); };
  for (let i = 0; i < px.length; i += 4) {
    const v = px[i + 3]; if (v < 40) { px[i + 3] = 0; continue; }
    const fill = ss(118, 150, v), line = ss(48, 76, v);
    px[i] = lerp(10, color[0], fill); px[i + 1] = lerp(7, color[1], fill); px[i + 2] = lerp(18, color[2], fill);
    px[i + 3] = 255 * Math.max(line, fill) * alpha;
  }
  bctx.putImageData(img, 0, 0);
  ctx.save();
  const A0 = ctx.globalAlpha;
  // a soft ink glow under the dots
  const glow = ctx.createRadialGradient(DOTS.x, DOTS.y, 0, DOTS.x, DOTS.y, 190);
  glow.addColorStop(0, rgba(color, 0.18 * alpha)); glow.addColorStop(1, rgba(color, 0));
  ctx.fillStyle = glow; ctx.fillRect(DOTS.x - 200, DOTS.y - 200, 400, 400);
  ctx.drawImage(gooB, ox, oy);
  // gloss + a darker underside, per dot
  for (const p of dots) {
    if (p.gone || p.r < 3) continue;
    ctx.globalAlpha = A0 * alpha * 0.9;
    ctx.fillStyle = "rgba(255,255,255,0.85)";
    ctx.beginPath(); ctx.ellipse(p.x - p.r * 0.32, p.y - p.r * 0.36 + 2, p.r * 0.26, p.r * 0.16, -0.55, 0, Math.PI * 2); ctx.fill();
    ctx.globalAlpha = A0 * alpha * 0.25; ctx.fillStyle = "rgba(20,60,0,1)";
    ctx.beginPath(); ctx.ellipse(p.x + p.r * 0.1, p.y + p.r * 0.5 + 2, p.r * 0.55, p.r * 0.2, 0, 0, Math.PI * 2); ctx.fill();
  }
  ctx.globalAlpha = A0;
  // the burst: each dot pops into droplets as the logo lands
  dots.forEach((p, i) => { if (p.burstT !== null && p.burstT > 0) drawDrops(ctx, p.burstT, p.x, p.y, 32, DOT_DROPS[i], (k) => (k % 3 === 0 ? [255, 255, 255] : color), 1, 260); });
  ctx.restore();
}

// ---------------------------------------------------------------- the INKSHOT logo (V2: pop 0.86 -> 1.035 -> 1)
function drawLogo(ctx, gl, extraScale, alpha = 1) {
  if (gl < 0) return;
  const a = clamp(gl / 0.1) * alpha;
  let s = gl < 0.18 ? lerp(0.86, 1.035, outQuart(gl / 0.18)) : lerp(1.035, 1, outCubic(clamp((gl - 0.18) / 0.24)));
  s *= extraScale;
  const float = 4 * Math.sin(2 * Math.PI * (gl - 0.5) / 3.2) * smooth(clamp((gl - 0.5) / 1.0));
  const x = LOGO.x, y = LOGO.y + float;
  const ga = gl < 0.25 ? 0.55 * gl / 0.25 : lerp(0.55, 0.3, outCubic(clamp((gl - 0.25) / 0.6)));
  for (const [dx, c] of [[-250, BLUE], [250, PURPLE]]) {
    const rg = ctx.createRadialGradient(x + dx, y, 0, x + dx, y, 440 * s);
    rg.addColorStop(0, rgba(c, ga * a)); rg.addColorStop(1, rgba(c, 0));
    ctx.fillStyle = rg; ctx.fillRect(0, 0, W, H);
  }
  drawDrops(ctx, gl - 0.04, x, y, 420, LOGO_DROPS, (i) => (i % 2 === 0 ? [80, 170, 255] : [205, 110, 255]), 0.45, 90);
  const w = LOGO.w * s, h = LOGO.h * s;
  const k = (gl - 1.0) % 3.5;
  const shineU = gl > 1.0 && k < 0.8 ? k / 0.8 : -1;
  if (shineU >= 0) {
    const layer = canvasOf(w + 4, h + 4), lc = layer.getContext("2d");
    lc.drawImage(IMG.inkshot, 2, 2, w, h); lc.globalCompositeOperation = "source-atop";
    const bx = lerp(-0.15 * w, 1.15 * w, shineU);
    const bg = lc.createLinearGradient(bx - 80, 0, bx + 80, 0);
    bg.addColorStop(0, "rgba(255,255,255,0)"); bg.addColorStop(0.5, "rgba(255,255,255,0.42)"); bg.addColorStop(1, "rgba(255,255,255,0)");
    lc.fillStyle = bg; lc.fillRect(0, 0, w + 4, h + 4);
    drawCentered(ctx, layer, x, y, w + 4, h + 4, 0, a);
  } else drawCentered(ctx, IMG.inkshot, x, y, w, h, 0, a);
}

// ---------------------------------------------------------------- the developer + the typed tip bubble (V2)
function drawDev(ctx, sp, g, alpha) {
  const dev = DEVS[sp.dev]; const im = IMG[dev.img];
  const h = dev.h, w = h * im.width / im.height;
  const k = outQuint(clamp((g - sp.gUi) / T.UiInDur));
  if (k <= 0) return;
  const y = (1 - k) * (h + 40);
  const sy = 1 + 0.012 * Math.sin(2 * Math.PI * g / 2.6), rot = 0.8 * Math.sin(2 * Math.PI * g / 4.1);
  const cx = 196, bottom = H + dev.crop + y;
  ctx.save(); ctx.globalAlpha *= alpha; ctx.translate(cx, bottom); ctx.rotate(rot * Math.PI / 180); ctx.scale(1, sy);
  const rg = ctx.createRadialGradient(0, -h * 0.55, 0, 0, -h * 0.55, h * 0.75);
  rg.addColorStop(0, rgba(dev.rim, 0.22)); rg.addColorStop(1, rgba(dev.rim, 0));
  ctx.fillStyle = rg; ctx.fillRect(-h, -h * 1.4, h * 2, h * 1.4);
  ctx.drawImage(tinted(dev.img, dev.rim), -w / 2 - 5, -h - 4, w, h);
  ctx.drawImage(tinted(dev.img, SIL), -w / 2, -h, w, h);
  ctx.restore();
}
function wrapLines(ctx, text, maxW) {
  const words = text.split(" "); const lines = []; let line = "";
  for (const w of words) { const test = line ? line + " " + w : w; if (ctx.measureText(test).width > maxW && line) { lines.push(line); line = w; } else line = test; }
  if (line) lines.push(line); return lines;
}
function drawBubble(ctx, sp, g, alpha) {
  let line = null;
  for (const b of sp.bubble) if (b.g <= g) line = b;
  const enter = g - (sp.gUi + 0.3);
  if (!line || enter <= 0) return;
  const dev = DEVS[line.who];
  const age = g - line.g;
  const shown = Math.max(0, Math.floor((age - 0.1) * T.TypeRate));
  const full = line.text, typing = shown < full.length;
  ctx.save(); ctx.globalAlpha *= alpha;
  ctx.font = font(30);
  const lines = wrapLines(ctx, full, 820);
  const widest = Math.max(...lines.map((l) => ctx.measureText(l).width));
  const padX = 28, lineH = 38, bw = widest + padX * 2, bh = lines.length * lineH + 26;
  const x0 = 344, yc = 1004 - (lines.length - 1) * lineH / 2, y0 = yc - bh / 2;
  const s = land(enter, 0.6, 1.05, 0.12, 0.2) * punch(age, 1.04, 0.06, 0.18);
  const tailX = x0 - 2, tailY = y0 + bh * 0.62;
  ctx.translate(tailX, tailY); ctx.scale(s, s); ctx.translate(-tailX, -tailY);
  ctx.font = font(22); ctx.letterSpacing = "2px"; ctx.fillStyle = rgba(dev.rim); ctx.textBaseline = "alphabetic";
  ctx.fillText(dev.name + "  •  DEV", x0 + 8, y0 - 12); ctx.letterSpacing = "0px";
  ctx.shadowColor = "rgba(0,0,0,0.35)"; ctx.shadowBlur = 18; ctx.shadowOffsetY = 6;
  ctx.fillStyle = "#ffffff"; roundRect(ctx, x0, y0, bw, bh, 26); ctx.fill();
  ctx.beginPath(); ctx.moveTo(x0 + 2, tailY - 16); ctx.lineTo(x0 - 20, tailY + 14); ctx.lineTo(x0 + 26, tailY + 6); ctx.closePath(); ctx.fill();
  ctx.shadowColor = "transparent";
  ctx.font = font(30); ctx.fillStyle = "#17142a"; ctx.textBaseline = "middle";
  let left = shown;
  lines.forEach((l, i) => {
    const part = l.slice(0, Math.max(0, left)); left -= l.length + 1;
    ctx.fillText(part, x0 + padX, y0 + 13 + lineH * (i + 0.5));
    if (typing && left < 0 && left > -l.length - 2 && Math.floor(g * 3) % 2 === 0) {
      const cw = ctx.measureText(part).width; ctx.fillRect(x0 + padX + cw + 3, y0 + 13 + lineH * i + 8, 3, lineH - 16);
    }
  });
  ctx.restore();
}

// ---------------------------------------------------------------- the block, bottom right: label, number, ink bar, status
function at(list, t) { let v = null; for (const e of list) if (e[0] <= t) v = e; return v; }
function fillAt(sp, t) {
  // the bar: paced from the screen's first frame (FillRate bar-widths a second at most), a critically damped chase,
  // never back; it stands still while the client is between servers
  const dt = 1 / 120; let paced = 0, fill = 0, vel = 0;
  const p0 = sp.progress[0][1]; paced = fill = p0;
  for (let s = sp.on; s <= t + 1e-9; s += dt) {
    if (sp.freeze && s >= sp.freeze[0] && s < sp.freeze[1]) continue;
    const target = at(sp.progress, s)[1];
    paced = Math.min(target, paced + T.FillRate * dt);
    const w = 16; vel += (w * w * (paced - fill) - 2 * w * vel) * dt;
    fill = clamp(fill + vel * dt, fill, Math.max(paced, fill)); if (fill >= paced) vel = 0;
  }
  return fill;
}
function drawBlock(ctx, sp, t, g, alpha) {
  const k = outQuint(clamp((g - sp.gUi) / T.UiInDur));
  if (k <= 0) return;
  const ready = sp.readyAt !== undefined && t >= sp.readyAt;
  const fill = ready ? 1 : fillAt(sp, t); // READY! always reads 100 % (the bar flashes white)
  ctx.save(); ctx.globalAlpha *= alpha * k; ctx.translate(0, (1 - k) * 140);
  // roster: how many are in
  const R = sp.roster; const inR = R && t >= R.from;
  const count = inR ? R.arrive.filter((a) => a <= t).length : 0;
  const lastIn = inR ? Math.max(...R.arrive.filter((a) => a <= t)) : -99;
  // label (stamps in on a change: 1.3 -> 0.96 -> 1)
  const L = at(sp.labels, t);
  const label = ready ? "READY!" : L[1];
  const labelAt = ready ? sp.readyAt : L[0];
  const rightKind = ready && !inR ? "%" : at(sp.right, t)[1];
  const right = rightKind === "%" ? Math.round(fill * 100) + "%" : rightKind === "roster" ? `${count}/${R.n}` : rightKind || "";
  ctx.textBaseline = "alphabetic"; ctx.fillStyle = "#ffffff";
  ctx.font = font(36); ctx.letterSpacing = "1px";
  const rw = right ? ctx.measureText(right).width : 0;
  const room = BAR.w - rw - (right ? 18 : 0);
  let size = 36, spacing = 4;
  ctx.font = font(size); ctx.letterSpacing = spacing + "px"; let lw = ctx.measureText(label).width;
  if (lw > room) { size = 30; spacing = 2; ctx.font = font(size); ctx.letterSpacing = spacing + "px"; lw = ctx.measureText(label).width; }
  const lx = Math.min(BAR.x, BAR.x + room - lw);
  const lp = (g < sp.gOf(labelAt) + 0.32 ? landStamp(g - sp.gOf(labelAt)) : 1) * (ready ? punch(t - sp.readyAt, 1.18, 0.06, 0.22) : 1);
  ctx.save(); ctx.translate(lx, 958); ctx.scale(lp, lp); ctx.font = font(size); ctx.letterSpacing = spacing + "px";
  ctx.fillText(label, 0, 0); ctx.restore();
  if (right) {
    const rp = rightKind === "roster" ? punch(t - lastIn, 1.3, 0.06, 0.2) : 1;
    ctx.save(); ctx.font = font(36); ctx.letterSpacing = "1px"; ctx.textAlign = "right";
    ctx.translate(BAR.x + BAR.w, 958); ctx.scale(rp, rp);
    if (rightKind === "roster" && count >= R.n) ctx.fillStyle = rgba(LIME); ctx.fillText(right, 0, 0); ctx.restore();
  }
  // the bar
  const x = BAR.x, y = BAR.y, w = BAR.w, h = BAR.h;
  ctx.fillStyle = "rgba(9,10,26,0.92)"; roundRect(ctx, x, y, w, h, h / 2); ctx.fill();
  const split = inR ? outCubic(clamp((t - R.from) / 0.3)) : 0;
  if (split < 1) {
    // the loading fill (fades out as the bar splits into segments)
    const fw = (w - 8) * fill;
    if (fw > 2) {
      ctx.save(); ctx.globalAlpha *= 1 - split;
      roundRect(ctx, x + 4, y + 4, Math.max(h - 8, fw), h - 8, (h - 8) / 2); ctx.clip();
      const fg = ctx.createLinearGradient(x + 4, 0, x + 4 + w - 8, 0); fg.addColorStop(0, rgba(BLUE)); fg.addColorStop(1, rgba(PURPLE));
      ctx.fillStyle = fg; ctx.fillRect(x + 4, y + 4, fw, h - 8);
      ctx.fillStyle = "rgba(255,255,255,0.16)";
      const off = (g * 60) % 36;
      for (let sx = x - 40 + off; sx < x + fw + 40; sx += 36) { ctx.beginPath(); ctx.moveTo(sx, y + h); ctx.lineTo(sx + 14, y + h); ctx.lineTo(sx + 30, y); ctx.lineTo(sx + 16, y); ctx.closePath(); ctx.fill(); }
      ctx.fillStyle = "rgba(255,255,255,0.28)"; ctx.fillRect(x + 4, y + 6, fw, 4);
      if (ready) { ctx.fillStyle = `rgba(255,255,255,${0.7 * clamp(1 - (t - sp.readyAt) / 0.35)})`; ctx.fillRect(x + 4, y + 4, fw, h - 8); }
      ctx.restore();
      if (fill > 0.01 && split < 0.5) drawCentered(ctx, tinted("splat1", [218, 120, 255]), x + 4 + fw, y + h / 2, 40, 40, fill * 260, 1 - split * 2);
    }
  }
  if (inR) {
    // one segment per player, in their team's ink, splatting in as each one arrives
    const gap = 6, n = R.n, sw = (w - 8 - gap * (n - 1)) / n;
    for (let i = 0; i < n; i++) {
      const sx = x + 4 + i * (sw + gap), cy = y + h / 2;
      const ta = R.arrive[i];
      ctx.save(); ctx.globalAlpha *= split;
      ctx.fillStyle = "rgba(255,255,255,0.08)"; roundRect(ctx, sx, y + 4, sw, h - 8, (h - 8) / 2); ctx.fill();
      if (t >= ta) {
        const lt = t - ta;
        const s = land(lt, 0.25, 1.12, 0.07, 0.14);
        ctx.translate(sx + sw / 2, cy); ctx.scale(s, s); ctx.translate(-(sx + sw / 2), -cy);
        const c = R.inks[i];
        const sg = ctx.createLinearGradient(0, y + 4, 0, y + h - 4); sg.addColorStop(0, rgba(c.map((v) => Math.min(255, v + 50)))); sg.addColorStop(1, rgba(c));
        ctx.fillStyle = sg; roundRect(ctx, sx, y + 4, sw, h - 8, (h - 8) / 2); ctx.fill();
        ctx.fillStyle = "rgba(255,255,255,0.3)"; ctx.fillRect(sx + 8, y + 6, sw - 16, 3);
        if (R.you === i) { ctx.font = font(15); ctx.letterSpacing = "1px"; ctx.fillStyle = "#ffffff"; ctx.textAlign = "center"; ctx.textBaseline = "middle"; ctx.fillText("YOU", sx + sw / 2, cy + 1); }
        if (ready) { ctx.fillStyle = `rgba(255,255,255,${0.7 * clamp(1 - (t - sp.readyAt) / 0.35)})`; roundRect(ctx, sx, y + 4, sw, h - 8, (h - 8) / 2); ctx.fill(); }
      }
      ctx.restore();
      if (t >= ta && ta > R.from + 0.01) drawDrops(ctx, t - ta, sx + sw / 2, cy, 26, SEG_DROPS[i % 6], () => R.inks[i], 0.6, 160);
    }
  }
  ctx.lineWidth = 3; ctx.strokeStyle = "rgba(255,255,255,0.95)"; roundRect(ctx, x, y, w, h, h / 2); ctx.stroke();
  // status: the mode (lime) and the map; shrinks to the bar's width (26 -> 20 px), then reaches left
  const S = at(sp.status, t);
  if (S) {
    let size = 26; ctx.letterSpacing = "1px"; ctx.textBaseline = "alphabetic"; ctx.textAlign = "left";
    const width = () => { ctx.font = font(size); return S[1].reduce((w, part) => w + ctx.measureText(part).width, 0); };
    while (size > 20 && width() > BAR.w) size -= 1;
    let sx = Math.min(x + 2, x + BAR.w - width()); const sy = 1042;
    S[1].forEach((part, i) => { ctx.fillStyle = i === 0 ? rgba(LIME) : "rgba(255,255,255,0.8)"; ctx.fillText(part, sx, sy); sx += ctx.measureText(part).width; });
  }
  ctx.restore();
}
function landStamp(u) { // a label stamp: 1.3 -> 0.96 -> 1 in 0.3 s
  if (u <= 0) return 1.3;
  if (u < 0.1) return lerp(1.3, 0.96, outQuart(u / 0.1));
  return lerp(0.96, 1, outCubic(clamp((u - 0.1) / 0.2)));
}

// ---------------------------------------------------------------- the whole screen at scene time t
// sp: { on, freeze:[a,b], tint, opaqueAt, opaqueDur, dots:{at, burstAt}, logoAt, dev, uiAt, bubble:[[t,who,text]],
//       labels:[[t,text]], right:[[t,kind]], progress:[[t,target]], roster:{from,n,arrive,inks,you}, status:[[t,[mode,rest]]],
//       readyAt, revealHidesWorld }
export function prepare(sp) {
  const f = sp.freeze;
  sp.gOf = (t) => (!f || t < f[0] ? t : t < f[1] ? f[0] : t - (f[1] - f[0]));
  sp.gUi = sp.gOf(sp.uiAt);
  if (sp.dots) { sp.dots.gAt = sp.gOf(sp.dots.at); if (sp.dots.burstAt !== undefined) sp.dots.gBurst = sp.gOf(sp.dots.burstAt); }
  sp.bubble = sp.bubbleRaw.map(([t, who, text]) => ({ g: sp.gOf(t), who, text }));
  return sp;
}
export function screenFade(sp, t) {
  if (sp.readyAt === undefined) return 1;
  return 1 - clamp((t - (sp.readyAt + T.ReadyHold)) / T.FadeDur);
}
export function drawScreen(ctx, sp, t) {
  ctx.clearRect(0, 0, W, H);
  if (t < sp.on) return;
  const fade = screenFade(sp, t);
  if (fade <= 0) return;
  const g = sp.gOf(t);
  ctx.save(); ctx.globalAlpha = fade;
  const opq = sp.opaqueAt === undefined ? 1 : clamp((t - sp.opaqueAt) / (sp.opaqueDur || 0.5));
  drawTint(ctx, sp.tint * (1 - opq));
  drawBackdrop(ctx, g, opq);
  const dotsA = 1;
  drawDots(ctx, sp, g, dotsA, sp.dotColor || LIME);
  if (sp.logoAt !== undefined) {
    const R = sp.readyAt;
    const fs = R !== undefined ? R + T.ReadyHold : Infinity;
    const push = t >= fs ? 1 + 0.12 * outCubic(clamp((t - fs) / T.FadeDur)) : 1;
    const dip = R !== undefined ? 1 - 0.03 * Math.sin(Math.PI * clamp((t - R - 0.04) / 0.26)) : 1;
    drawLogo(ctx, g - sp.gOf(sp.logoAt), push * dip);
  }
  drawDev(ctx, sp, g, 1);
  drawBubble(ctx, sp, g, 1);
  drawBlock(ctx, sp, t, g, 1);
  ctx.restore();
}
