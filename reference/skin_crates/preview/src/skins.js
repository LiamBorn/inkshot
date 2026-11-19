// Paints a skin pattern into a 2D canvas, clipped to a gun silhouette. Deterministic in (look, t).
export function rng(seed) {
  let s = (seed >>> 0) || 1;
  return () => { s ^= s << 13; s >>>= 0; s ^= s >>> 17; s ^= s << 5; s >>>= 0; return s / 4294967296; };
}
export function hash(str) { let h = 2166136261; for (const c of str) { h ^= c.charCodeAt(0); h = Math.imul(h, 16777619); } return h >>> 0; }

function lin(ctx, w, h, stops, x0 = 0, y0 = 0, x1 = 0, y1 = null) {
  const g = ctx.createLinearGradient(x0, y0, x1, y1 === null ? h : y1);
  stops.forEach(([o, c]) => g.addColorStop(o, c));
  return g;
}

const P = {
  paint(ctx, w, h, t, [a, b]) {
    ctx.fillStyle = lin(ctx, w, h, [[0, a], [0.55, a], [1, b]]); ctx.fillRect(0, 0, w, h);
  },
  stripes(ctx, w, h, t, [a, b, n]) {
    ctx.fillStyle = a; ctx.fillRect(0, 0, w, h);
    const k = +n || 10, sw = w / k;
    ctx.save(); ctx.translate(w / 2, h / 2); ctx.rotate(-0.7); ctx.fillStyle = b;
    for (let i = -k * 2; i < k * 2; i += 2) ctx.fillRect(i * sw, -w, sw, w * 2);
    ctx.restore();
  },
  checker(ctx, w, h, t, [a, b]) {
    const s = h / 7; ctx.fillStyle = a; ctx.fillRect(0, 0, w, h); ctx.fillStyle = b;
    for (let y = 0; y < h / s + 1; y++) for (let x = 0; x < w / s + 1; x++) if ((x + y) % 2) ctx.fillRect(x * s, y * s, s, s);
    tag(ctx, w, h, "#ff4fa3", 1);
  },
  drips(ctx, w, h, t, [a, b], anim = 0) {
    ctx.fillStyle = a; ctx.fillRect(0, 0, w, h);
    const r = rng(7); ctx.fillStyle = b;
    ctx.fillRect(0, 0, w, h * 0.22);
    for (let i = 0; i < 26; i++) {
      const x = r() * w, ww = 6 + r() * 14, len = h * (0.15 + r() * 0.55) * (anim ? 0.6 + 0.4 * Math.sin(t * 2 + i) : 1);
      ctx.beginPath(); ctx.roundRect(x, h * 0.1, ww, len, ww / 2); ctx.fill();
      ctx.beginPath(); ctx.arc(x + ww / 2, h * 0.1 + len, ww * 0.62, 0, 7); ctx.fill();
    }
  },
  stencil(ctx, w, h, t, [a, b]) {
    ctx.fillStyle = a; ctx.fillRect(0, 0, w, h);
    ctx.fillStyle = b; ctx.font = `900 ${h * 0.42}px RbxLuckiest, sans-serif`; ctx.textBaseline = "middle";
    ctx.fillText("INK", w * 0.18, h * 0.55);
    const r = rng(3); ctx.globalAlpha = 0.5;
    for (let i = 0; i < 80; i++) { ctx.beginPath(); ctx.arc(r() * w, r() * h, r() * 3, 0, 7); ctx.fill(); }
    ctx.globalAlpha = 1;
  },
  bubbles(ctx, w, h, t, [a, b]) {
    ctx.fillStyle = "#ffffff"; ctx.fillRect(0, 0, w, h);
    const r = rng(11);
    for (let i = 0; i < 30; i++) {
      const x = r() * w, y = r() * h, rr = 12 + r() * 30;
      ctx.fillStyle = i % 2 ? a : b; ctx.beginPath(); ctx.arc(x, y, rr, 0, 7); ctx.fill();
      ctx.strokeStyle = "#151515"; ctx.lineWidth = 4; ctx.stroke();
    }
  },
  graffiti(ctx, w, h, t, [a, b], anim = 0) {
    ctx.fillStyle = lin(ctx, w, h, [[0, a], [1, "#16162a"]]); ctx.fillRect(0, 0, w, h);
    const r = rng(21);
    for (let i = 0; i < 9; i++) {
      ctx.strokeStyle = [b, "#ffffff", "#ff4fa3", "#ffd400"][i % 4]; ctx.lineWidth = 10 + r() * 12; ctx.lineCap = "round";
      ctx.beginPath();
      let x = r() * w, y = r() * h; ctx.moveTo(x, y);
      for (let k = 0; k < 4; k++) { const ph = anim ? Math.sin(t * 3 + i + k) * 18 : 0; ctx.quadraticCurveTo(x + r() * 160 - 80, y + r() * 120 - 60 + ph, x += r() * 120 - 40, y += r() * 80 - 40); }
      ctx.stroke();
    }
    if (anim) { // travelling shine
      const sx = ((t * 0.55) % 1.6 - 0.3) * w;
      ctx.fillStyle = lin(ctx, w, h, [[0, "rgba(255,255,255,0)"], [0.5, "rgba(255,255,255,0.75)"], [1, "rgba(255,255,255,0)"]], sx - 60, 0, sx + 60, 0);
      ctx.fillRect(0, 0, w, h);
    }
    tag(ctx, w, h, "#ffffff", 2);
  },
  rainbow_drip(ctx, w, h, t) {
    const off = (t * 120) % w;
    const g = ctx.createLinearGradient(-off, 0, w * 2 - off, 0);
    ["#ff3d6e", "#ffb21f", "#fff23d", "#4fe36b", "#3d9bff", "#b44bff", "#ff3d6e", "#ffb21f", "#fff23d", "#4fe36b", "#3d9bff", "#b44bff", "#ff3d6e"].forEach((c, i, arr) => g.addColorStop(i / (arr.length - 1), c));
    ctx.fillStyle = g; ctx.fillRect(0, 0, w, h);
    P.drips(ctx, w, h, t, ["rgba(0,0,0,0)", "#101018"], 1);
    sparkles(ctx, w, h, t, 18, "#ffffff");
  },
  scan(ctx, w, h, t, [a, b], anim = 0) {
    ctx.fillStyle = a; ctx.fillRect(0, 0, w, h);
    ctx.fillStyle = b; const off = anim ? (t * 40) % 12 : 0;
    for (let y = -12 + off; y < h; y += 12) { ctx.globalAlpha = 0.85; ctx.fillRect(0, y, w, 4); }
    ctx.globalAlpha = 1;
    if (anim) {
      ctx.fillStyle = "#ffffff"; ctx.font = `${h * 0.22}px RbxBuilderMono, monospace`;
      ctx.fillText(String(Math.floor(t * 731) % 99999).padStart(5, "0"), w * 0.35, h * 0.62);
    }
  },
  pixelcamo(ctx, w, h, t) {
    const s = 14, r = rng(5), cols = ["#2a1c4f", "#5b2bd6", "#2ef2ff", "#13131c"];
    for (let y = 0; y < h; y += s) for (let x = 0; x < w; x += s) { ctx.fillStyle = cols[Math.floor(r() * 4)]; ctx.fillRect(x, y, s, s); }
  },
  grid(ctx, w, h, t, [a, b]) {
    ctx.fillStyle = a; ctx.fillRect(0, 0, w, h); ctx.strokeStyle = b; ctx.lineWidth = 3;
    for (let x = 0; x < w; x += 22) { ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, h); ctx.stroke(); }
    for (let y = 0; y < h; y += 22) { ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(w, y); ctx.stroke(); }
  },
  neon(ctx, w, h, t, [a, b]) {
    ctx.fillStyle = a; ctx.fillRect(0, 0, w, h);
    ctx.strokeStyle = b; ctx.lineWidth = 7; ctx.shadowColor = b; ctx.shadowBlur = 18;
    for (let i = 0; i < 4; i++) { ctx.beginPath(); ctx.moveTo(0, h * (0.2 + i * 0.2)); ctx.lineTo(w, h * (0.25 + i * 0.2)); ctx.stroke(); }
    ctx.shadowBlur = 0;
  },
  holo(ctx, w, h, t) {
    const g = ctx.createLinearGradient(0, 0, w, h);
    ["#9ff7ff", "#e7a8ff", "#fff5a8", "#a8ffcf", "#9ff7ff"].forEach((c, i) => g.addColorStop(i / 4, c));
    ctx.fillStyle = g; ctx.fillRect(0, 0, w, h);
  },
  synth(ctx, w, h, t) {
    ctx.fillStyle = lin(ctx, w, h, [[0, "#ff38d1"], [0.5, "#ff9a3d"], [0.52, "#1a0b3a"], [1, "#0b0620"]]); ctx.fillRect(0, 0, w, h);
    ctx.strokeStyle = "#2ef2ff"; ctx.lineWidth = 2;
    for (let i = 0; i < 12; i++) { ctx.beginPath(); ctx.moveTo(w / 2, h * 0.52); ctx.lineTo(i / 11 * w * 2 - w / 2, h); ctx.stroke(); }
    for (let k = 0; k < 5; k++) { const y = h * 0.52 + (h * 0.48) * Math.pow(k / 5, 1.6); ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(w, y); ctx.stroke(); }
  },
  glitch_anim(ctx, w, h, t) {
    ctx.fillStyle = "#0b0b12"; ctx.fillRect(0, 0, w, h);
    const r = rng(Math.floor(t * 12) + 1);
    for (let i = 0; i < 22; i++) {
      ctx.fillStyle = ["#ff38d1", "#2ef2ff", "#ffffff", "#ff3d6e", "#4fe36b"][i % 5];
      ctx.globalAlpha = 0.9; ctx.fillRect(r() * w - 40, r() * h, 40 + r() * 220, 4 + r() * 16);
    }
    ctx.globalAlpha = 1; sparkles(ctx, w, h, t, 10, "#ffffff");
  },
  stars(ctx, w, h, t, [a]) {
    ctx.fillStyle = a; ctx.fillRect(0, 0, w, h); sparkles(ctx, w, h, 0, 60, "#ffffff", 0.6);
  },
  orbits(ctx, w, h, t, [a, b]) {
    ctx.fillStyle = a; ctx.fillRect(0, 0, w, h); ctx.strokeStyle = b; ctx.lineWidth = 4;
    for (let i = 1; i < 6; i++) { ctx.beginPath(); ctx.ellipse(w * 0.5, h * 0.5, i * 46, i * 16, -0.25, 0, 7); ctx.stroke(); }
    ctx.fillStyle = "#ffd166"; ctx.beginPath(); ctx.arc(w * 0.5, h * 0.5, 16, 0, 7); ctx.fill();
  },
  aurora(ctx, w, h, t) {
    ctx.fillStyle = lin(ctx, w, h, [[0, "#0b1a3a"], [1, "#06101f"]]); ctx.fillRect(0, 0, w, h);
    for (let i = 0; i < 3; i++) {
      ctx.fillStyle = ["rgba(79,227,107,0.55)", "rgba(46,242,255,0.45)", "rgba(180,75,255,0.45)"][i];
      ctx.beginPath(); ctx.moveTo(0, h * (0.3 + i * 0.15));
      for (let x = 0; x <= w; x += 20) ctx.lineTo(x, h * (0.3 + i * 0.15) + Math.sin(x / 50 + i) * 20);
      ctx.lineTo(w, h); ctx.lineTo(0, h); ctx.fill();
    }
  },
  rock(ctx, w, h, t) {
    ctx.fillStyle = "#3b3330"; ctx.fillRect(0, 0, w, h); const r = rng(9);
    for (let i = 0; i < 40; i++) { ctx.fillStyle = ["#57493f", "#2a2421", "#6b5a4b"][i % 3]; ctx.beginPath(); ctx.arc(r() * w, r() * h, 6 + r() * 20, 0, 7); ctx.fill(); }
    ctx.strokeStyle = "#ff7a1a"; ctx.lineWidth = 3; ctx.shadowColor = "#ff7a1a"; ctx.shadowBlur = 10;
    for (let i = 0; i < 6; i++) { ctx.beginPath(); let x = r() * w, y = r() * h; ctx.moveTo(x, y); for (let k = 0; k < 4; k++) ctx.lineTo(x += r() * 50 - 25, y += r() * 40 - 20); ctx.stroke(); }
    ctx.shadowBlur = 0;
  },
  gold(ctx, w, h, t) {
    ctx.fillStyle = lin(ctx, w, h, [[0, "#fff1b0"], [0.35, "#e0a92a"], [0.6, "#a8730f"], [1, "#ffdf73"]]); ctx.fillRect(0, 0, w, h);
    ctx.strokeStyle = "rgba(255,255,255,0.6)"; ctx.lineWidth = 3;
    for (let i = 0; i < 5; i++) { ctx.beginPath(); ctx.moveTo(0, h * i / 5); ctx.lineTo(w, h * i / 5 + 30); ctx.stroke(); }
  },
  nova(ctx, w, h, t) {
    const g = ctx.createRadialGradient(w * 0.45, h * 0.5, 4, w * 0.45, h * 0.5, w * 0.6);
    g.addColorStop(0, "#ffffff"); g.addColorStop(0.15, "#ffe066"); g.addColorStop(0.4, "#ff5ec4"); g.addColorStop(0.75, "#5a1a9e"); g.addColorStop(1, "#14082e");
    ctx.fillStyle = g; ctx.fillRect(0, 0, w, h); sparkles(ctx, w, h, t, 20, "#ffffff");
  },
  nebula_anim(ctx, w, h, t) {
    ctx.fillStyle = "#0a0820"; ctx.fillRect(0, 0, w, h);
    const r = rng(17);
    for (let i = 0; i < 9; i++) {
      const x = (r() * w + t * 30 * (i % 3 + 1)) % (w + 200) - 100, y = r() * h, rr = 60 + r() * 120;
      const g = ctx.createRadialGradient(x, y, 0, x, y, rr);
      const c = ["255,61,110", "138,92,255", "46,242,255"][i % 3];
      g.addColorStop(0, `rgba(${c},0.75)`); g.addColorStop(1, `rgba(${c},0)`); ctx.fillStyle = g; ctx.fillRect(0, 0, w, h);
    }
    sparkles(ctx, w, h, t, 40, "#ffffff");
  },
  horizon_anim(ctx, w, h, t) {
    ctx.fillStyle = "#05030c"; ctx.fillRect(0, 0, w, h);
    ctx.save(); ctx.translate(w * 0.42, h * 0.5);
    for (let i = 0; i < 14; i++) {
      ctx.rotate(0.45 + t * 0.6 * 0.07);
      ctx.strokeStyle = `hsla(${(i * 25 + t * 80) % 360},100%,65%,0.8)`; ctx.lineWidth = 5;
      ctx.beginPath(); ctx.ellipse(0, 0, 40 + i * 14, 14 + i * 5, 0, 0, 4.2); ctx.stroke();
    }
    ctx.fillStyle = "#000"; ctx.beginPath(); ctx.arc(0, 0, 34, 0, 7); ctx.fill();
    ctx.strokeStyle = "#ffd166"; ctx.lineWidth = 3; ctx.stroke();
    ctx.restore(); sparkles(ctx, w, h, t, 30, "#ffffff");
  },
};

function sparkles(ctx, w, h, t, n, color, a = 1) {
  const r = rng(99);
  ctx.fillStyle = color;
  for (let i = 0; i < n; i++) {
    const x = r() * w, y = r() * h, s = (1 + r() * 3) * (0.5 + 0.5 * Math.sin(t * 5 + i * 1.7));
    ctx.globalAlpha = a * Math.max(0, 0.3 + 0.7 * Math.sin(t * 4 + i));
    ctx.beginPath(); ctx.moveTo(x, y - s * 3); ctx.lineTo(x + s, y); ctx.lineTo(x, y + s * 3); ctx.lineTo(x - s, y); ctx.fill();
    ctx.beginPath(); ctx.moveTo(x - s * 3, y); ctx.lineTo(x, y + s); ctx.lineTo(x + s * 3, y); ctx.lineTo(x, y - s); ctx.fill();
  }
  ctx.globalAlpha = 1;
}
function tag(ctx, w, h, color, seed) {
  const r = rng(seed * 31 + 4);
  ctx.strokeStyle = color; ctx.lineWidth = 5; ctx.lineCap = "round";
  ctx.beginPath(); let x = w * 0.55, y = h * 0.62; ctx.moveTo(x, y);
  for (let i = 0; i < 6; i++) ctx.lineTo(x += 14 + r() * 16, y + (i % 2 ? -26 : 8));
  ctx.stroke();
}

export function isAnimated(look) { return /_anim|rainbow_drip/.test(look); }

// Draws `look` into ctx (size w×h) then keeps only the gun silhouette (img), with a dark rim + top light.
const PAD = 8;
export function paintGun(ctx, w, h, look, img, t = 0, opts = {}) {
  const [kind, ...args] = look.split(":");
  ctx.save(); ctx.clearRect(0, 0, w, h);
  const fn = P[kind] || P[kind.replace(/_anim$/, "")];
  const anim = /_anim$/.test(kind) ? 1 : 0;
  if (P[kind]) P[kind](ctx, w, h, t, args, anim); else fn(ctx, w, h, t, args, 1);
  // light from the top, dark at the bottom
  ctx.globalCompositeOperation = "source-atop";
  ctx.fillStyle = lin(ctx, w, h, [[0, "rgba(255,255,255,0.18)"], [0.5, "rgba(255,255,255,0)"], [1, "rgba(0,0,0,0.28)"]]);
  ctx.fillRect(0, 0, w, h);
  ctx.globalCompositeOperation = "destination-in";
  ctx.drawImage(img, PAD, PAD, w - 2 * PAD, h - 2 * PAD);
  ctx.globalCompositeOperation = "source-over";
  if (opts.rim !== false) { // dark outline drawn behind
    const tmp = document.createElement("canvas"); tmp.width = w; tmp.height = h;
    const tc = tmp.getContext("2d"); tc.drawImage(ctx.canvas, 0, 0);
    ctx.clearRect(0, 0, w, h);
    ctx.globalAlpha = 1;
    for (const [dx, dy] of [[-3, 0], [3, 0], [0, -3], [0, 3], [-2, -2], [2, 2], [-2, 2], [2, -2]]) {
      ctx.save(); ctx.translate(dx, dy); ctx.drawImage(img, PAD, PAD, w - 2 * PAD, h - 2 * PAD); ctx.restore();
    }
    ctx.globalCompositeOperation = "source-in"; ctx.fillStyle = opts.rimColor || "#101018"; ctx.fillRect(0, 0, w, h);
    ctx.globalCompositeOperation = "source-over"; ctx.drawImage(tmp, 0, 0);
  }
  ctx.restore();
}

// ---- Koi Garden looks (Koi Crate proposal, PLAN §14) ----
function koiFish(ctx, x, y, s, rot, body, spot) {
  ctx.save(); ctx.translate(x, y); ctx.rotate(rot);
  ctx.fillStyle = body; ctx.beginPath(); ctx.ellipse(0, 0, 26 * s, 11 * s, 0, 0, 7); ctx.fill();
  ctx.beginPath(); ctx.moveTo(22 * s, 0); ctx.lineTo(42 * s, -12 * s); ctx.lineTo(38 * s, 0); ctx.lineTo(42 * s, 12 * s); ctx.closePath(); ctx.fill();
  ctx.fillStyle = spot; ctx.beginPath(); ctx.ellipse(-6 * s, -2 * s, 9 * s, 6 * s, 0.4, 0, 7); ctx.fill();
  ctx.beginPath(); ctx.ellipse(10 * s, 3 * s, 6 * s, 4 * s, -0.3, 0, 7); ctx.fill();
  ctx.restore();
}
Object.assign(P, {
  koi(ctx, w, h, t, args, anim = 0) {
    ctx.fillStyle = "#151a33"; ctx.fillRect(0, 0, w, h);
    ctx.strokeStyle = "rgba(255,255,255,0.18)"; ctx.lineWidth = 3;
    for (let k = 0; k < 7; k++) { ctx.beginPath(); for (let x = 0; x <= w; x += 12) ctx.lineTo(x, k * h / 6 + Math.sin(x / 30 + k + t * 2 * anim) * 6); ctx.stroke(); }
    const r = rng(41);
    for (let i = 0; i < 6; i++) koiFish(ctx, ((r() * w + t * 40 * anim * (i % 2 ? 1 : -1)) % (w + 80)) - 40, r() * h, 0.9 + r() * 0.6, r() * 6, "#fff4e6", "#ff3b3b");
    if (anim) sparkles(ctx, w, h, t, 14, "#ffd9d9");
  },
  koi_anim(ctx, w, h, t) { P.koi(ctx, w, h, t, [], 1); },
  goldkoi(ctx, w, h, t) {
    ctx.fillStyle = lin(ctx, w, h, [[0, "#b3121c"], [1, "#5e0710"]]); ctx.fillRect(0, 0, w, h);
    const r = rng(43);
    for (let i = 0; i < 5; i++) koiFish(ctx, r() * w, r() * h, 1.1, r() * 6, "#ffcc4d", "#fff4e6");
  },
  sakura(ctx, w, h, t) {
    ctx.fillStyle = "#2a1b2e"; ctx.fillRect(0, 0, w, h); const r = rng(45);
    for (let i = 0; i < 40; i++) { ctx.fillStyle = i % 3 ? "#ffb7d5" : "#fff0f6"; ctx.save(); ctx.translate(r() * w, r() * h); ctx.rotate(r() * 6); ctx.beginPath(); ctx.ellipse(0, 0, 9, 5, 0, 0, 7); ctx.fill(); ctx.restore(); }
  },
  wave(ctx, w, h, t, [a, b]) {
    ctx.fillStyle = a || "#0f3a6b"; ctx.fillRect(0, 0, w, h); ctx.strokeStyle = b || "#e8f6ff"; ctx.lineWidth = 4;
    for (let y = 10; y < h + 30; y += 26) for (let x = -20; x < w + 30; x += 44) { ctx.beginPath(); ctx.arc(x + (y / 26 % 2) * 22, y, 18, Math.PI, 2 * Math.PI); ctx.stroke(); }
  },
  lantern(ctx, w, h, t) {
    ctx.fillStyle = lin(ctx, w, h, [[0, "#e8322c"], [1, "#8a0f12"]]); ctx.fillRect(0, 0, w, h);
    ctx.strokeStyle = "#ffcf4a"; ctx.lineWidth = 5; for (let x = 18; x < w; x += 36) { ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, h); ctx.stroke(); }
  },
  lotus(ctx, w, h, t) {
    const g = ctx.createRadialGradient(w * 0.5, h * 0.5, 4, w * 0.5, h * 0.5, w * 0.6); g.addColorStop(0, "#ffffff"); g.addColorStop(0.4, "#ffb3cf"); g.addColorStop(1, "#c2367a");
    ctx.fillStyle = g; ctx.fillRect(0, 0, w, h);
  },
  dragon_anim(ctx, w, h, t) {
    ctx.fillStyle = "#3d0508"; ctx.fillRect(0, 0, w, h);
    for (let y = 0; y < h + 20; y += 16) for (let x = 0; x < w + 20; x += 20) {
      const sh = 0.5 + 0.5 * Math.sin(t * 4 - x / 40 + y / 30);
      ctx.fillStyle = `rgba(${200 + 55 * sh | 0},${60 + 140 * sh | 0},30,1)`;
      ctx.beginPath(); ctx.arc(x + (y / 16 % 2) * 10, y, 9, 0, Math.PI); ctx.fill();
    }
    sparkles(ctx, w, h, t, 16, "#ffe9a8");
  },
});
