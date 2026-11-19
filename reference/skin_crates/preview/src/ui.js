// 2D overlay (the opener's ScreenGui): crate panel, results strip, slam text, admin bar, feed pill, labels.
import { RARITY, CRATES, GUNS } from "./data.js";
import { paintGun } from "./skins.js";
import { IMAGES } from "./gun.js";
import { clamp, easeOut, backOut, easeInOut } from "./fx.js";

export const THUMBS = {}; // crate kind -> canvas (filled by main.js)
const FONT = "RbxFredoka";

function rr(g, x, y, w, h, r) { g.beginPath(); g.roundRect(x, y, w, h, r); }
function text(g, s, x, y, size, color = "#fff", { align = "center", font = FONT, stroke = 0, strokeColor = "#101018", maxW } = {}) {
  g.font = `${size}px ${font}`; g.textAlign = align; g.textBaseline = "middle";
  if (stroke) { g.lineJoin = "round"; g.lineWidth = stroke; g.strokeStyle = strokeColor; g.strokeText(s, x, y, maxW); }
  g.fillStyle = color; g.fillText(s, x, y, maxW);
}
function button(g, x, y, w, h, label, fill, { press = 0, size = 34, textColor = "#101018" } = {}) {
  const dy = press * 5;
  g.fillStyle = "#101018"; rr(g, x, y + 7, w, h, h / 2); g.fill();
  g.fillStyle = fill; rr(g, x, y + dy, w, h, h / 2); g.fill();
  g.lineWidth = 5; g.strokeStyle = "#101018"; rr(g, x, y + dy, w, h, h / 2); g.stroke();
  g.fillStyle = "rgba(255,255,255,0.35)"; rr(g, x + 10, y + dy + 6, w - 20, h * 0.28, h * 0.14); g.fill();
  text(g, label, x + w / 2, y + dy + h / 2 + 2, size, textColor);
}

// ---------- Crates panel (placeholder screen until a Figma frame exists) ----------
export function cratePanel(g, W, H, { k = 1, counts = {}, hover = null, press = 0, selected = "CosmicVault", openN = 10 } = {}) {
  if (k <= 0) return;
  g.save();
  g.globalAlpha = clamp(k * 1.4);
  g.fillStyle = "rgba(8,8,20,0.45)"; g.fillRect(0, 0, W, H);
  const pw = 1180, ph = 560, s = 0.85 + 0.15 * backOut(k, 1.6);
  g.translate(W / 2, H / 2); g.scale(s, s); g.translate(-pw / 2, -ph / 2);
  g.fillStyle = "#16162a"; rr(g, 0, 0, pw, ph, 40); g.fill();
  g.lineWidth = 7; g.strokeStyle = "#101018"; g.stroke();
  g.fillStyle = "#c6ff3d"; rr(g, pw / 2 - 170, -34, 340, 72, 36); g.fill(); g.lineWidth = 6; g.strokeStyle = "#101018"; g.stroke();
  text(g, "CRATES", pw / 2, 4, 48, "#101018");
  const kinds = ["StreetPaint", "NeonArcade", "CosmicVault"];
  kinds.forEach((kind, i) => {
    const cx = 40 + i * 375, cy = 70, cw = 350, ch = 450, c = CRATES[kind], sel = kind === selected;
    g.fillStyle = sel ? "#24244a" : "#1d1d36"; rr(g, cx, cy, cw, ch, 28); g.fill();
    g.lineWidth = sel ? 7 : 4; g.strokeStyle = sel ? c.accent : "#34345a"; rr(g, cx, cy, cw, ch, 28); g.stroke();
    if (THUMBS[kind]) g.drawImage(THUMBS[kind], cx + 45, cy + 20, 260, 260);
    text(g, c.name.toUpperCase(), cx + cw / 2, cy + 292, 30, "#ffffff", { maxW: cw - 30 });
    const n = counts[kind] || 0;
    g.fillStyle = n ? c.accent : "#44445e"; rr(g, cx + cw - 96, cy + 18, 78, 46, 23); g.fill();
    text(g, `×${n}`, cx + cw - 57, cy + 42, 30, "#101018");
    button(g, cx + 20, cy + 330, 130, 64, "VIEW", "#3df0ff", { size: 30 });
    const label = sel ? `OPEN ×${Math.min(openN, Math.max(1, n))}` : "OPEN ×1";
    button(g, cx + 160, cy + 330, 170, 64, label, n ? "#c6ff3d" : "#55556e", { press: sel ? press : 0, size: 30 });
    // odds line
    g.font = `20px ${FONT}`;
    const tiers = ["Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic"];
    let x = cx + 20; const bw = cw - 40;
    tiers.forEach((t, j) => { const w = bw * c.odds[j] / 100; g.fillStyle = RARITY[t].color; g.fillRect(x, cy + 414, Math.max(w, 3), 14); x += Math.max(w, 3); });
  });
  g.restore();
}

// ---------- results strip after a multi-open ----------
const iconCache = new Map();
function gunIcon(skin, t) {
  const key = skin.crate + skin.name;
  let c = iconCache.get(key);
  const img = IMAGES[skin.gun];
  if (!c) { c = document.createElement("canvas"); c.width = 300; c.height = Math.round(300 * img.height / img.width) + 16; iconCache.set(key, c); }
  paintGun(c.getContext("2d"), c.width, c.height, skin.look, img, t);
  return c;
}
export function resultsStrip(g, W, H, results, { k = 1, t = 0, title = "UNBOXED" } = {}) {
  if (k <= 0) return;
  const sorted = results.map((r, i) => ({ ...r, i })).sort((a, b) => RARITY[b.rarity].order - RARITY[a.rarity].order);
  const n = sorted.length, cw = 160, ch = 190, gap = 14, total = n * cw + (n - 1) * gap;
  const x0 = (W - total) / 2, y0 = H - ch - 46 + (1 - easeOut(k)) * 260;
  g.save();
  g.fillStyle = "rgba(8,8,20,0.6)"; rr(g, x0 - 26, y0 - 70, total + 52, ch + 96, 30); g.fill();
  text(g, `${title} ×${n}`, W / 2, y0 - 36, 40, "#ffffff", { stroke: 8 });
  sorted.forEach((s, j) => {
    const kk = clamp(k * 1.6 - j * 0.06), x = x0 + j * (cw + gap), y = y0 + (1 - backOut(kk, 1.8)) * 40;
    if (kk <= 0) return;
    g.globalAlpha = clamp(kk * 2);
    const rar = RARITY[s.rarity];
    g.fillStyle = "#1a1a30"; rr(g, x, y, cw, ch, 20); g.fill();
    const grd = g.createLinearGradient(0, y, 0, y + ch); grd.addColorStop(0, rar.color + "55"); grd.addColorStop(1, rar.color + "00"); g.fillStyle = grd; rr(g, x, y, cw, ch, 20); g.fill();
    g.lineWidth = j === 0 ? 7 : 5; g.strokeStyle = rar.color; rr(g, x, y, cw, ch, 20); g.stroke();
    const ic = gunIcon(s, t), iw = cw - 24, ih = iw * ic.height / ic.width;
    g.drawImage(ic, x + 12, y + 62 - ih / 2, iw, ih);
    g.fillStyle = rar.color; rr(g, x + 10, y + ch - 66, cw - 20, 28, 14); g.fill();
    text(g, rar.label, x + cw / 2, y + ch - 51, 20, "#101018");
    text(g, s.name, x + cw / 2, y + ch - 20, 22, "#ffffff", { maxW: cw - 16 });
    text(g, GUNS[s.gun].replace("Ink ", ""), x + cw / 2, y + 112, 17, "rgba(255,255,255,0.7)");
    if (s.dupe) { g.fillStyle = "#ffd447"; rr(g, x + cw - 82, y - 12, 92, 30, 15); g.fill(); g.lineWidth = 3; g.strokeStyle = "#101018"; g.stroke(); text(g, `+${s.dupe}`, x + cw - 36, y + 4, 20, "#101018"); }
    g.globalAlpha = 1;
  });
  g.restore();
}

// ---------- slam text (opener only, Epic+) ----------
export function slam(g, W, H, rarity, k, t) {
  if (k <= 0 || k >= 1) return;
  const rar = RARITY[rarity];
  const inK = clamp(k / 0.18), outK = clamp((k - 0.75) / 0.25);
  const s = (2.2 - 1.2 * backOut(inK, 2.4)) * (1 - 0.15 * outK);
  g.save(); g.globalAlpha = 1 - outK;
  g.translate(W / 2, H * 0.13); g.rotate(-0.04); g.scale(s, s);
  let fill = rar.color;
  if (rarity === "Mythic") { const gr = g.createLinearGradient(-300 + ((t * 600) % 600), 0, 300 + ((t * 600) % 600), 0); ["#ffc93d", "#ff6ad5", "#6af0ff", "#ffc93d"].forEach((c, i) => gr.addColorStop(i / 3, c)); fill = gr; }
  g.font = `120px ${FONT}`; g.textAlign = "center"; g.textBaseline = "middle";
  g.lineJoin = "round"; g.lineWidth = 22; g.strokeStyle = "#101018"; g.strokeText(rar.label + "!", 0, 0);
  g.fillStyle = fill; g.fillText(rar.label + "!", 0, 0);
  g.restore();
}

// screen-edge ink burst (Legendary / Mythic, opener only)
export function edgeBurst(g, W, H, color, k) {
  if (k <= 0 || k >= 1) return;
  const a = (1 - easeOut(k)) * 0.7, grow = easeOut(clamp(k / 0.25));
  g.save(); g.globalAlpha = a;
  // soft vignette in the rarity colour
  const v = g.createRadialGradient(W / 2, H / 2, H * 0.35, W / 2, H / 2, H * 0.95);
  v.addColorStop(0, "rgba(0,0,0,0)"); v.addColorStop(1, color); g.fillStyle = v; g.fillRect(0, 0, W, H);
  // ink blobs + drips from the top edge and corners
  g.fillStyle = color;
  const blobs = [[0, 0, 210], [W, 0, 240], [0, H, 200], [W, H, 220], [W * 0.3, 0, 130], [W * 0.68, 0, 150]];
  blobs.forEach(([x, y, R0], i) => {
    const R = R0 * grow; g.beginPath();
    for (let j = 0; j <= 28; j++) { const ang = j / 28 * Math.PI * 2, r = R * (0.82 + 0.18 * Math.sin(j * 3.1 + i * 2) + 0.08 * Math.sin(j * 7.3 + i)); g.lineTo(x + Math.cos(ang) * r, y + Math.sin(ang) * r); }
    g.fill();
    if (y === 0) for (let d = 0; d < 3; d++) { const dx = x + (d - 1) * R * 0.45, len = R * (0.5 + 0.35 * ((i + d) % 3)) * clamp(k * 3); g.beginPath(); g.roundRect(dx - 9, 0, 18, len + R * 0.6, 9); g.fill(); g.beginPath(); g.arc(dx, len + R * 0.6, 14, 0, 7); g.fill(); }
  });
  g.restore();
}

// ---------- feed pill ("X unboxed …"), top centre ----------
export function feedPill(g, W, H, name, skin, k) {
  if (k <= 0 || k >= 1) return;
  const rar = RARITY[skin.rarity], inK = easeOut(clamp(k / 0.12)), outK = clamp((k - 0.85) / 0.15);
  const msg1 = name + " unboxed ", msg2 = `${GUNS[skin.gun]} | ${skin.name}`;
  g.save(); g.globalAlpha = 1 - outK;
  g.font = `34px ${FONT}`; const w1 = g.measureText(msg1).width, w2 = g.measureText(msg2).width;
  g.font = `18px ${FONT}`; const w3 = g.measureText(rar.label).width; g.font = `34px ${FONT}`;
  const w = w1 + w2 + w3 + 130, x = (W - w) / 2, y = 120 - (1 - inK) * 80;
  g.fillStyle = "rgba(10,10,24,0.85)"; rr(g, x, y, w, 66, 33); g.fill(); g.lineWidth = 5; g.strokeStyle = rar.color; g.stroke();
  g.fillStyle = rar.color; rr(g, x + 10, y + 10, 46, 46, 23); g.fill();
  text(g, "★", x + 33, y + 34, 30, "#101018");
  text(g, msg1, x + 70, y + 35, 34, "#ffffff", { align: "left" });
  text(g, msg2, x + 70 + w1, y + 35, 34, rar.color, { align: "left" });
  text(g, rar.label, x + w - 24, y + 35, 18, rar.color, { align: "right" });
  g.restore();
}

// ---------- admin bar (matches reference/admin_panel: narrow black column, best match on a white row) ----------
export function adminBar(g, W, H, { k = 1, typed = "", prompt = "", list = [], sel = 0, result = null, resultK = 0 } = {}) {
  if (k <= 0 && resultK <= 0) return;
  const cx = W / 2, y = 150;
  g.save();
  if (k > 0) {
    g.globalAlpha = clamp(k * 2);
    const bw = 520;
    g.fillStyle = "rgba(0,0,0,0.6)"; rr(g, cx - bw / 2, y, bw, 58, 29); g.fill();
    g.strokeStyle = "rgba(255,255,255,0.85)"; g.lineWidth = 2; g.stroke();
    text(g, prompt ? `${prompt}` : "\\", cx - bw / 2 + 26, y + 30, 26, "rgba(255,255,255,0.6)", { align: "left", font: "RbxBuilderB" });
    const pw = prompt ? g.measureText(prompt).width + 14 : 24;
    text(g, typed + "|", cx - bw / 2 + 26 + pw, y + 30, 28, "#ffffff", { align: "left", font: "RbxBuilderB" });
    const colW = 300;
    list.forEach((it, i) => {
      const ry = y + 70 + i * 40;
      g.fillStyle = i === sel ? "#ffffff" : "rgba(0,0,0,0.4)"; g.fillRect(cx - colW / 2, ry, colW, 40);
      text(g, it, cx, ry + 21, 24, i === sel ? "#000000" : "#ffffff", { font: i === sel ? "RbxBuilderXB" : "RbxBuilderR" });
    });
  }
  if (result && resultK > 0 && resultK < 1) {
    g.globalAlpha = 1 - clamp((resultK - 0.8) / 0.2);
    g.font = `26px RbxBuilderB`; const w = g.measureText(result).width + 70;
    g.fillStyle = "rgba(0,0,0,0.6)"; rr(g, cx - w / 2, y + 2, w, 54, 27); g.fill();
    g.fillStyle = "#4fe36b"; g.beginPath(); g.arc(cx - w / 2 + 30, y + 29, 9, 0, 7); g.fill();
    text(g, result, cx - w / 2 + 50, y + 30, 26, "#ffffff", { align: "left", font: "RbxBuilderB" });
  }
  g.restore();
}

// ---------- captions / labels ----------
export function caption(g, W, H, title, sub = "", k = 1) {
  if (k <= 0) return;
  g.save(); g.globalAlpha = clamp(k);
  g.fillStyle = "rgba(10,10,24,0.7)"; g.font = `34px ${FONT}`; const w = Math.max(g.measureText(title).width, sub ? (g.font = `24px RbxBuilderB`, g.measureText(sub).width) : 0) + 60;
  rr(g, 36, 34, w, sub ? 98 : 64, 22); g.fill();
  text(g, title, 66, 67, 34, "#ffffff", { align: "left" });
  if (sub) text(g, sub, 66, 108, 24, "rgba(255,255,255,0.75)", { align: "left", font: "RbxBuilderB" });
  g.restore();
}
export function worldLabel(g, x, y, s, color = "#ffffff", size = 30, k = 1) {
  if (k <= 0) return;
  g.save(); g.globalAlpha = clamp(k); text(g, s, x, y, size, color, { stroke: 8 }); g.restore();
}
export function oddsCard(g, x, y, kind, k = 1) {
  if (k <= 0) return;
  const c = CRATES[kind], tiers = ["Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic"];
  g.save(); g.globalAlpha = clamp(k * 1.5);
  const w = 360, h = 300;
  g.fillStyle = "rgba(14,14,30,0.86)"; rr(g, x - w / 2, y, w, h, 24); g.fill(); g.lineWidth = 5; g.strokeStyle = c.accent; g.stroke();
  text(g, c.name.toUpperCase(), x, y + 34, 28, c.accent, { maxW: w - 30 });
  tiers.forEach((t, j) => {
    const yy = y + 72 + j * 36, p = c.odds[j];
    text(g, RARITY[t].label, x - w / 2 + 22, yy, 20, RARITY[t].color, { align: "left" });
    g.fillStyle = "rgba(255,255,255,0.12)"; rr(g, x - 40, yy - 9, 150, 18, 9); g.fill();
    g.fillStyle = RARITY[t].color; rr(g, x - 40, yy - 9, Math.max(6, 150 * Math.min(1, p / 55) * easeInOut(clamp(k * 1.2))), 18, 9); g.fill();
    text(g, (p < 1 ? p.toFixed(1) : p % 1 ? p.toFixed(1) : p.toFixed(0)) + "%", x + w / 2 - 22, yy, 20, "#ffffff", { align: "right" });
  });
  g.restore();
}
export function cursor(g, x, y, down = 0) {
  g.save(); g.translate(x, y); g.scale(1.4 - down * 0.15, 1.4 - down * 0.15);
  g.fillStyle = "#ffffff"; g.strokeStyle = "#000000"; g.lineWidth = 1.5;
  g.beginPath(); g.moveTo(0, 0); g.lineTo(0, 22); g.lineTo(6, 16); g.lineTo(10, 25); g.lineTo(14, 23); g.lineTo(10, 15); g.lineTo(17, 15); g.closePath(); g.fill(); g.stroke();
  g.restore();
}

// phase timeline along the bottom (close-up video)
export function phaseBar(g, W, H, phases, t) {
  const n = phases.length, w = 150, gap = 8, total = n * w + (n - 1) * gap, x0 = (W - total) / 2, y = H - 92;
  let cur = -1; phases.forEach(([, at], i) => { if (t >= at) cur = i; });
  g.save();
  phases.forEach(([name], i) => {
    const x = x0 + i * (w + gap), on = i === cur, past = i < cur;
    g.fillStyle = on ? "#c6ff3d" : past ? "rgba(22,22,42,0.85)" : "rgba(22,22,42,0.55)";
    rr(g, x, y, w, 52, 26); g.fill();
    if (on) { g.lineWidth = 4; g.strokeStyle = "#101018"; rr(g, x, y, w, 52, 26); g.stroke(); }
    text(g, name, x + w / 2, y + 28, 24, on ? "#101018" : past ? "#c6ff3d" : "rgba(255,255,255,0.6)");
  });
  g.restore();
}
