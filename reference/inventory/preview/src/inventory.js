/* InkShot Inventory preview — the proposed StarterGui.UI.InventoryScreen, drawn in 1920x1080 design pixels.
   Look: the live menus' family (Loadouts / Settings title splat, Shop jelly panels + section rules, Settings tab pills,
   lime / blue glossy buttons, red jelly Back + Close) and the new Figma Shop's rarity-pattern cards (2026-10-13).
   Motion: the game's InkSplat kit (engine.js Kit, TimeScale 4) for entrances; feedback (hover, press, pop-up) at full
   speed, as in the HUD redesign. Every pose is a pure function of the state at time T (see scenes.js). */
"use strict";

const hex = (h) => [parseInt(h.slice(1, 3), 16), parseInt(h.slice(3, 5), 16), parseInt(h.slice(5, 7), 16)];
const LIME = [198, 255, 61];
const NAVY = [30, 30, 66];
const MUTED = [176, 172, 214];
const GOLD = [255, 209, 102];
const WIPE_INK = [150, 222, 32]; // the player's lobby ink (LobbyController inkColor); lime in this preview
const fmt = (n) => Math.round(n).toLocaleString("en-US");
const FAST = (t) => t * Kit.TimeScale; // feed a full-speed time into a TimeScale-4 kit curve
const pressFast = (age) => Kit.press(FAST(age));

// ---------------------------------------------------------------------------------------------- items
// Crates: the live CrateConfig ids / names / values (refund = half). Consumables are NEW (none exist in the game yet).
const CRATE_LOOK = {
  KoiCrate: { art: "crate_KoiCrate", top: [255, 96, 92], bottom: [128, 12, 32], rim: [255, 160, 150], value: 5000 },
  CosmicVault: { art: "crate_CosmicVault", top: [150, 104, 255], bottom: [36, 18, 104], rim: GOLD, value: 6000 },
  NeonArcade: { art: "crate_NeonArcade", top: [52, 214, 255], bottom: [52, 26, 150], rim: [255, 120, 230], value: 3000 },
  StreetPaint: { art: "crate_StreetPaint", top: [184, 240, 52], bottom: [40, 110, 14], rim: [236, 255, 170], value: 1500 },
};
const CONSUMABLE_LOOK = {
  XpBoost: { art: "icon_xp", top: [84, 226, 140], bottom: [12, 96, 60], rim: [190, 255, 210] },
  CoinBoost: { art: "icon_coins", top: [255, 206, 70], bottom: [176, 92, 8], rim: [255, 236, 170] },
  QuestReroll: { art: "dice", top: [196, 132, 255], bottom: [70, 26, 150], rim: [230, 200, 255] },
};
function makeItems() {
  return [
    { id: "KoiCrate", kind: "Crate", name: "Koi Crate", count: 7, isNew: true },
    { id: "CosmicVault", kind: "Crate", name: "Cosmic Vault Crate", short: "Cosmic Vault", count: 1 },
    { id: "NeonArcade", kind: "Crate", name: "Neon Arcade Crate", short: "Neon Arcade", count: 6 },
    { id: "StreetPaint", kind: "Crate", name: "Street Paint Crate", short: "Street Paint", count: 12 },
    { id: "XpBoost", kind: "Consumable", name: "2× XP Boost", count: 3, isNew: true, mins: 30,
      desc: "Double XP from every match you play for 30 minutes. Using another adds 30 more minutes." },
    { id: "CoinBoost", kind: "Consumable", name: "2× Coin Boost", count: 2, mins: 30,
      desc: "Double coins from every match (and every splat bonus) for 30 minutes." },
    { id: "QuestReroll", kind: "Consumable", name: "Quest Reroll", count: 1,
      desc: "Swap one of this week's quests for a brand new one. Your progress on it resets." },
  ];
}
const lookOf = (it) => (it.kind === "Crate" ? CRATE_LOOK[it.id] : CONSUMABLE_LOOK[it.id]);
const labelOf = (it) => it.short || it.name;

// ---------------------------------------------------------------------------------------------- layout
const PANEL = { x: 110, y: 252, w: 1700, h: 688 };
const TILE = { w: 206, h: 232, gap: 24, cols: 7 };
const TABS = [
  { id: "All", label: "ALL", w: 170 },
  { id: "Crate", label: "CRATES", w: 230 },
  { id: "Consumable", label: "CONSUMABLES", w: 318 },
];
const TAB_Y = 112, TAB_H = 66, TAB_X0 = 640, TAB_GAP = 22;
function tabBox(i) { let x = TAB_X0; for (let k = 0; k < i; k++) x += TABS[k].w + TAB_GAP; return { x, y: TAB_Y, w: TABS[i].w, h: TAB_H }; }
const BACK = { x: 34, y: 960, w: 300, h: 95 };

function layout(items, tab) {
  const gridW = TILE.cols * TILE.w + (TILE.cols - 1) * TILE.gap;
  const x0 = PANEL.x + (PANEL.w - gridW) / 2;
  const out = { sections: [], tiles: [], wells: [] };
  const groups = tab === "All" ? ["Crate", "Consumable"] : [tab];
  let y = PANEL.y + 30;
  let order = 0;
  for (const g of groups) {
    const list = items.filter((it) => it.kind === g && it.count > 0);
    out.sections.push({ kind: g, label: g === "Crate" ? "CRATES" : "CONSUMABLES", y, count: list.reduce((a, it) => a + it.count, 0) });
    y += 52;
    const rows = tab === "All" ? 1 : 2;
    const slots = Math.max(rows * TILE.cols, Math.ceil(list.length / TILE.cols) * TILE.cols);
    for (let i = 0; i < slots; i++) {
      const col = i % TILE.cols, row = Math.floor(i / TILE.cols);
      const box = { x: x0 + col * (TILE.w + TILE.gap), y: y + row * (TILE.h + 30), w: TILE.w, h: TILE.h, col, row, order: order++ };
      if (i < list.length) out.tiles.push(Object.assign(box, { key: "tile:" + list[i].id, item: list[i] }));
      else out.wells.push(box);
    }
    y += Math.ceil(slots / TILE.cols) * (TILE.h + 30) + 6;
  }
  return out;
}

// the pop-up card (crate) and its parts
const CARD = { x: 500, y: 196, w: 920, h: 684 };
const CARD_C = { x: CARD.x + CARD.w / 2, y: CARD.y + CARD.h / 2 };
const CARD_BTNS = {
  contents: { x: 536, y: 722, w: 252, h: 96 },
  open1: { x: 808, y: 722, w: 186, h: 96, n: 1 },
  open5: { x: 1007, y: 722, w: 186, h: 96, n: 5 },
  open10: { x: 1206, y: 722, w: 186, h: 96, n: 10 },
  close: { x: 1356, y: 160, w: 104, h: 110 },
  back: { x: 528, y: 208, w: 78, h: 78 },
  use: { x: 860, y: 722, w: 300, h: 96 },
};
// the consumable card reuses CARD; its body is laid out differently (see drawConsumableBody)

// ---------------------------------------------------------------------------------------------- generated art
const _gen = new Map();
function genArt(key, w, h, paint) {
  if (_gen.has(key)) return _gen.get(key);
  const c = canvasOf(w, h); paint(c.getContext("2d"), w, h); _gen.set(key, c); return c;
}
// a sticker outline (white then dark) around any art, like the game's icon set
function stickered(name, src, white = 9, dark = 7) {
  return genArt("stk|" + name, src.width + 2 * (white + dark) + 8, src.height + 2 * (white + dark) + 8, (g, w, h) => {
    const o = white + dark + 4;
    const ring = (r, color) => {
      const c = canvasOf(w, h), q = c.getContext("2d");
      for (let a = 0; a < 24; a++) { const k = (a / 24) * Math.PI * 2; q.drawImage(src, o + Math.cos(k) * r, o + Math.sin(k) * r); }
      q.globalCompositeOperation = "source-in"; q.fillStyle = color; q.fillRect(0, 0, w, h);
      return c;
    };
    g.drawImage(ring(white + dark, "#0e0a1a"), 0, 0);
    g.drawImage(ring(white, "#ffffff"), 0, 0);
    g.drawImage(src, o, o);
  });
}
// consumable icons (no art exists yet: drawn in the game's icon style — glossy, thick dark outline)
function xpFlask() {
  return genArt("xpflask", 300, 300, (g) => {
    g.lineJoin = "round";
    const body = () => { g.beginPath(); g.moveTo(122, 40); g.lineTo(178, 40); g.lineTo(178, 104); g.bezierCurveTo(250, 128, 266, 196, 236, 236); g.bezierCurveTo(206, 276, 94, 276, 64, 236); g.bezierCurveTo(34, 196, 50, 128, 122, 104); g.closePath(); };
    body(); g.lineWidth = 16; g.strokeStyle = "#0e0a1a"; g.stroke();
    body(); g.fillStyle = "rgba(220,240,255,0.9)"; g.fill();
    g.save(); body(); g.clip();
    const lg = g.createLinearGradient(0, 140, 0, 270); lg.addColorStop(0, "#9dff6a"); lg.addColorStop(1, "#1eaa3c");
    g.fillStyle = lg; g.beginPath(); g.moveTo(40, 160); g.bezierCurveTo(110, 140, 190, 182, 270, 150); g.lineTo(270, 290); g.lineTo(30, 290); g.fill();
    g.fillStyle = "rgba(255,255,255,0.55)"; for (const [x, y, r] of [[110, 210, 10], [150, 236, 7], [190, 200, 12], [130, 178, 6]]) { g.beginPath(); g.arc(x, y, r, 0, 7); g.fill(); }
    g.fillStyle = "rgba(255,255,255,0.6)"; g.beginPath(); g.ellipse(92, 160, 12, 34, 0.5, 0, 7); g.fill();
    g.restore();
    // cork
    g.fillStyle = "#c98a4b"; g.strokeStyle = "#0e0a1a"; g.lineWidth = 12; g.beginPath(); g.roundRect(110, 14, 80, 40, 10); g.stroke(); g.fill();
    g.fillStyle = "rgba(255,255,255,0.35)"; g.fillRect(118, 20, 64, 8);
    // "XP" label
    g.font = "64px FredokaOne"; g.textAlign = "center"; g.lineWidth = 12; g.strokeStyle = "#0e0a1a"; g.strokeText("XP", 150, 236); g.fillStyle = "#ffffff"; g.fillText("XP", 150, 236);
  });
}
function coinStack() {
  return genArt("coinstack", 300, 300, (g) => {
    const coin = IMG.coin;
    g.drawImage(coin, 104, 92, 176, 176); g.drawImage(coin, 24, 30, 206, 206);
    // a lime "up" arrow sticker (the boost)
    g.save(); g.translate(236, 70); g.lineJoin = "round";
    const arrow = () => { g.beginPath(); g.moveTo(0, -46); g.lineTo(40, 2); g.lineTo(16, 2); g.lineTo(16, 44); g.lineTo(-16, 44); g.lineTo(-16, 2); g.lineTo(-40, 2); g.closePath(); };
    arrow(); g.lineWidth = 14; g.strokeStyle = "#0e0a1a"; g.stroke();
    const ag = g.createLinearGradient(0, -46, 0, 44); ag.addColorStop(0, "#e2ff80"); ag.addColorStop(1, "#60be0c"); arrow(); g.fillStyle = ag; g.fill();
    g.restore();
  });
}
function iconFor(it) {
  if (it.kind === "Crate") return IMG[CRATE_LOOK[it.id].art];
  if (it.id === "XpBoost") return xpFlask();
  if (it.id === "CoinBoost") return coinStack();
  return stickered("dice", IMG.dice, 6, 5);
}
// skinned gun icons for the contents list (the crate preview's painter, skins.js)
function gunIcon(skin) {
  return genArt("gun|" + skin.gun + "|" + skin.name, 300, 160, (g, w, h) => {
    const im = IMG["gun_" + skin.gun];
    const k = Math.min((w - 16) / im.width, (h - 16) / im.height);
    const gw = Math.round(im.width * k) + 16, gh = Math.round(im.height * k) + 16;
    const c = canvasOf(gw, gh);
    paintGun(c.getContext("2d"), gw, gh, skin.look, im, 0);
    g.drawImage(c, (w - gw) / 2, (h - gh) / 2);
  });
}

// ---------------------------------------------------------------------------------------------- shared pieces
function drawBackdrop(a) {
  // the lobby behind, blurred and dimmed (like Settings), so the menu reads on any sky
  if (a <= 0) return;
  const bd = genArt("backdrop", W, H, (g) => {
    g.filter = "blur(7px)"; g.drawImage(IMG.bg_lobby, -20, -20, W + 40, H + 40); g.filter = "none";
    const lg = g.createLinearGradient(0, 0, 0, H);
    lg.addColorStop(0, "rgba(16,12,40,0.58)"); lg.addColorStop(1, "rgba(10,8,28,0.72)");
    g.fillStyle = lg; g.fillRect(0, 0, W, H);
  });
  img(bd, 0, 0, W, H, a);
}
function jellyFrame(x, y, w, h, r, light, deep, o = {}) {
  // the Shop's jelly border, drawn natively: dark outline, glossy rim, navy glass, pattern, bubbles
  const t = o.rim || 16;
  rr(x - t - 5, y - t - 5, w + 2 * t + 10, h + 2 * t + 10, r + t + 5); ctx.fillStyle = rgba(OUTLINE); ctx.fill();
  rr(x - t, y - t, w + 2 * t, h + 2 * t, r + t);
  ctx.fillStyle = vgrad(y - t, y + h + t, [[0, lighten(light, 0.35)], [0.45, light], [1, deep]]); ctx.fill();
  rr(x - t + 5, y - t + 4, w + 2 * t - 10, h + 2 * t - 8, r + t - 5);
  ctx.lineWidth = 3; ctx.strokeStyle = vgrad(y - t, y + h, [[0, WHITE, 0.75], [0.5, WHITE, 0.15], [1, WHITE, 0]]); ctx.stroke();
  rr(x - 3, y - 3, w + 6, h + 6, r + 3); ctx.fillStyle = rgba(darken(deep, 0.45)); ctx.fill();
  rr(x, y, w, h, r);
  ctx.fillStyle = o.fill || vgrad(y, y + h, [[0, [40, 40, 86]], [1, [24, 22, 56]]]); ctx.fill();
  ctx.save(); rr(x, y, w, h, r); ctx.clip();
  ctx.globalAlpha = 0.16; const pw = 720, ph = 352;
  for (let yy = y; yy < y + h; yy += ph) for (let xx = x; xx < x + w; xx += pw) ctx.drawImage(IMG.pattern, xx, yy, pw, ph);
  ctx.globalAlpha = 0.22; ctx.drawImage(IMG.dust, x, y, w, h * 0.6);
  ctx.globalAlpha = 1;
  const ig = ctx.createLinearGradient(0, y, 0, y + 40); ig.addColorStop(0, "rgba(0,0,0,0.35)"); ig.addColorStop(1, "rgba(0,0,0,0)");
  ctx.fillStyle = ig; ctx.fillRect(x, y, w, 40);
  ctx.restore();
  // bubbles on the rim (Shop panels: two top-left, a cluster on the right edge)
  for (const [bx, by, br] of o.bubbles || []) bubble(bx, by, br, light);
}
function bubble(x, y, r, color) {
  ctx.beginPath(); ctx.arc(x, y, r + 3, 0, Math.PI * 2); ctx.fillStyle = rgba(OUTLINE, 0.85); ctx.fill();
  const g = ctx.createRadialGradient(x - r * 0.3, y - r * 0.35, r * 0.1, x, y, r);
  g.addColorStop(0, rgba(lighten(color, 0.6))); g.addColorStop(0.6, rgba(color)); g.addColorStop(1, rgba(darken(color, 0.3)));
  ctx.beginPath(); ctx.arc(x, y, r, 0, Math.PI * 2); ctx.fillStyle = g; ctx.fill();
  ctx.beginPath(); ctx.ellipse(x - r * 0.32, y - r * 0.38, r * 0.3, r * 0.18, -0.6, 0, Math.PI * 2); ctx.fillStyle = "rgba(255,255,255,0.8)"; ctx.fill();
}
// the game's glossy button (Settings tab pills / EDIT / EQUIPPED family)
const BTN_STYLES = {
  lime: { stops: [[0, [226, 255, 128]], [0.5, [150, 230, 30]], [1, [86, 176, 10]]], edge: [44, 96, 4] },
  blue: { stops: [[0, [126, 206, 255]], [0.5, [44, 140, 250]], [1, [22, 86, 214]]], edge: [10, 40, 120] },
  dark: { stops: [[0, [64, 58, 112]], [1, [40, 35, 78]]], edge: [16, 12, 34] },
  grey: { stops: [[0, [150, 148, 172]], [1, [92, 90, 116]]], edge: [40, 38, 56] },
  red: { stops: [[0, [255, 120, 130]], [0.5, [236, 40, 64]], [1, [170, 14, 40]]], edge: [90, 0, 20] },
};
function glossButton(x, y, w, h, style, o = {}) {
  const S = BTN_STYLES[style];
  const r = o.r === undefined ? 18 : o.r;
  // drop shadow + outline
  rr(x - 4, y - 4 + 6, w + 8, h + 8, r + 4); ctx.fillStyle = rgba(BLACK, 0.35); ctx.fill();
  rr(x - 4, y - 4, w + 8, h + 8, r + 4); ctx.fillStyle = rgba(OUTLINE); ctx.fill();
  rr(x, y, w, h, r); ctx.fillStyle = vgrad(y, y + h, S.stops); ctx.fill();
  // bottom lip
  ctx.save(); rr(x, y, w, h, r); ctx.clip();
  ctx.fillStyle = rgba(S.edge, 0.45); ctx.fillRect(x, y + h - 8, w, 8);
  // gloss band + the two dots (the game's pills carry them bottom-left)
  rr(x + 8, y + 5, w - 16, h * 0.36, Math.min(r, h * 0.18)); ctx.fillStyle = "rgba(255,255,255,0.28)"; ctx.fill();
  ctx.fillStyle = "rgba(255,255,255,0.55)";
  ctx.beginPath(); ctx.arc(x + 18, y + h - 20, 5, 0, 7); ctx.fill();
  ctx.beginPath(); ctx.arc(x + 31, y + h - 15, 3, 0, 7); ctx.fill();
  rr(x + w - 58, y + 8, 40, 6, 3); ctx.fillStyle = "rgba(255,255,255,0.6)"; ctx.fill();
  ctx.restore();
  if (o.glow) { rr(x - 9, y - 9, w + 18, h + 18, r + 9); ctx.lineWidth = 5; ctx.strokeStyle = rgba(YELLOW, o.glow); ctx.stroke(); }
}
function closeButton(x, y, w, h) {
  img("close_jelly", x, y, w, h);
  img("close_x", x + w * 0.27, y + h * 0.24, w * 0.46, w * 0.46);
}
function arrowButton(x, y, w, h) {
  // round blue jelly with a white back arrow (the Loadouts page arrows' style)
  const cx = x + w / 2, cy = y + h / 2, r = w / 2;
  ctx.beginPath(); ctx.arc(cx, cy, r + 4, 0, 7); ctx.fillStyle = rgba(OUTLINE); ctx.fill();
  const g = ctx.createLinearGradient(0, y, 0, y + h); g.addColorStop(0, "#8fd0ff"); g.addColorStop(0.55, "#2c8cfa"); g.addColorStop(1, "#1656d6");
  ctx.beginPath(); ctx.arc(cx, cy, r, 0, 7); ctx.fillStyle = g; ctx.fill();
  ctx.beginPath(); ctx.ellipse(cx - r * 0.2, cy - r * 0.45, r * 0.55, r * 0.22, 0, 0, 7); ctx.fillStyle = "rgba(255,255,255,0.35)"; ctx.fill();
  ctx.save(); ctx.translate(cx, cy); ctx.lineCap = "round"; ctx.lineJoin = "round";
  const arrow = () => { ctx.beginPath(); ctx.moveTo(r * 0.42, 0); ctx.lineTo(-r * 0.36, 0); ctx.moveTo(-r * 0.05, -r * 0.34); ctx.lineTo(-r * 0.4, 0); ctx.lineTo(-r * 0.05, r * 0.34); };
  arrow(); ctx.lineWidth = 17; ctx.strokeStyle = rgba(OUTLINE); ctx.stroke();
  arrow(); ctx.lineWidth = 9; ctx.strokeStyle = "#fff"; ctx.stroke();
  ctx.restore();
}
function sectionRule(label, cx, y, w, count, a = 1) {
  ctx.save(); ctx.globalAlpha *= a;
  const tw = textWidth(label, 34) + (count !== undefined ? 70 : 0);
  ctx.fillStyle = "rgba(255,255,255,0.55)";
  rr(cx - w / 2, y + 21, (w - tw) / 2 - 26, 4, 2); ctx.fill();
  rr(cx + tw / 2 + 26, y + 21, (w - tw) / 2 - 26, 4, 2); ctx.fill();
  const r = text(label, cx - tw / 2, y, tw - (count !== undefined ? 70 : 0), 46, { em: 34, stroke: 3.5, align: "left" });
  if (count !== undefined) {
    const bx = r.x + r.w + 14;
    rr(bx, y + 6, 54, 34, 17); ctx.fillStyle = rgba([255, 51, 51]); ctx.fill();
    ctx.lineWidth = 3; ctx.strokeStyle = rgba(OUTLINE); ctx.stroke();
    text(String(count), bx, y + 6, 54, 34, { em: 24, stroke: 2.5 });
  }
  ctx.restore();
}
function wrapLines(str, em, w) {
  const words = str.split(" "), lines = []; let cur = "";
  for (const wd of words) { const nx = cur ? cur + " " + wd : wd; if (textWidth(nx, em) > w && cur) { lines.push(cur); cur = wd; } else cur = nx; }
  if (cur) lines.push(cur);
  return lines;
}

// ---------------------------------------------------------------------------------------------- tile
function tileArt(it) {
  // the card face: the Figma Shop's colour cards (gradient + sunburst + checker), coloured per crate / consumable
  const L = lookOf(it);
  return genArt("tile|" + it.id, TILE.w, TILE.h, (g, w, h) => {
    const r = 24;
    g.beginPath(); g.roundRect(0, 0, w, h, r); g.save(); g.clip();
    const lg = g.createLinearGradient(0, 0, 0, h); lg.addColorStop(0, rgba(L.top)); lg.addColorStop(1, rgba(L.bottom));
    g.fillStyle = lg; g.fillRect(0, 0, w, h);
    g.translate(w / 2, h * 0.42);
    for (let i = 0; i < 18; i++) { g.rotate(Math.PI / 9); g.beginPath(); g.moveTo(0, 0); g.lineTo(-30, -260); g.lineTo(30, -260); g.closePath(); g.fillStyle = i % 2 ? "rgba(255,255,255,0.10)" : "rgba(0,0,0,0.06)"; g.fill(); }
    g.setTransform(1, 0, 0, 1, 0, 0);
    g.globalAlpha = 0.18; g.drawImage(IMG.pattern, 0, 0, w * 2.2, h * 1.6); g.globalAlpha = 1;
    const sh = g.createRadialGradient(w / 2, h * 0.42, 10, w / 2, h * 0.42, w * 0.75); sh.addColorStop(0, "rgba(255,255,255,0.28)"); sh.addColorStop(1, "rgba(255,255,255,0)");
    g.fillStyle = sh; g.fillRect(0, 0, w, h);
    g.restore();
  });
}
function drawWell(b, a) {
  if (a <= 0) return;
  ctx.save(); ctx.globalAlpha *= a;
  rr(b.x, b.y, b.w, b.h, 24); ctx.fillStyle = "rgba(10,8,28,0.5)"; ctx.fill();
  ctx.lineWidth = 3; ctx.strokeStyle = "rgba(255,255,255,0.07)"; ctx.stroke();
  const g = ctx.createLinearGradient(0, b.y, 0, b.y + 30); g.addColorStop(0, "rgba(0,0,0,0.35)"); g.addColorStop(1, "rgba(0,0,0,0)");
  ctx.save(); rr(b.x, b.y, b.w, b.h, 24); ctx.clip(); ctx.fillStyle = g; ctx.fillRect(b.x, b.y, b.w, 30); ctx.restore();
  ctx.restore();
}
// one drip hanging from a tile's bottom edge (UiFx DripStyle "Ooze", 1.4 s cycle; the drop lets go at the end)
function drawOoze(x, y, color, phase, amt) {
  if (amt <= 0) return;
  const c = ((phase % 1) + 1) % 1;
  const grow = c < 0.7 ? smooth(c / 0.7) : 1;
  const len = (8 + 30 * grow) * amt;
  const fall = c >= 0.7 ? (c - 0.7) / 0.3 : -1;
  const r = 9 * amt;
  ctx.save();
  const stem = () => { ctx.beginPath(); ctx.moveTo(x - r * 0.75, y - 4); ctx.quadraticCurveTo(x - r * 0.45, y + len * 0.6, x - r * 0.8, y + len); ctx.arc(x, y + len, r * 0.85, Math.PI, 0, true); ctx.quadraticCurveTo(x + r * 0.45, y + len * 0.6, x + r * 0.75, y - 4); ctx.closePath(); };
  const short = fall >= 0;
  if (!short) {
    stem(); ctx.lineWidth = 7; ctx.strokeStyle = rgba(OUTLINE); ctx.stroke(); stem(); ctx.fillStyle = rgba(color); ctx.fill();
    ctx.beginPath(); ctx.ellipse(x - r * 0.25, y + len - r * 0.2, r * 0.22, r * 0.32, 0, 0, 7); ctx.fillStyle = "rgba(255,255,255,0.6)"; ctx.fill();
  } else {
    const dy = y + 30 * amt + 140 * fall * fall, a = 1 - fall;
    ctx.globalAlpha *= a;
    ctx.beginPath(); ctx.arc(x, dy, r * 0.85 + 3, 0, 7); ctx.fillStyle = rgba(OUTLINE); ctx.fill();
    ctx.beginPath(); ctx.arc(x, dy, r * 0.85, 0, 7); ctx.fillStyle = rgba(color); ctx.fill();
  }
  ctx.restore();
}
function drawTile(st, t, P) {
  const T = st.T, it = t.item, L = lookOf(it);
  const h = P.hover;
  const cx = t.x + t.w / 2, cy = t.y + t.h / 2;
  around(cx, cy + P.dy, P.s, P.r, P.a, () => {
    ctx.save(); ctx.translate(0, P.dy);
    // ooze drips under the hovered tile (drawn first, behind)
    if (h > 0.02) {
      drawOoze(t.x + t.w * 0.28, t.y + t.h - 4, L.bottom, (T - P.hoverFrom) / 1.4 + 0.15, Math.min(1, h));
      drawOoze(t.x + t.w * 0.7, t.y + t.h - 4, L.bottom, (T - P.hoverFrom) / 1.4 + 0.65, Math.min(1, h) * 0.85);
    }
    // outline + glow
    if (h > 0.02) { rr(t.x - 11, t.y - 11, t.w + 22, t.h + 22, 34); ctx.fillStyle = rgba(YELLOW, 0.95 * Math.min(1, h)); ctx.fill(); }
    rr(t.x - 5, t.y - 5, t.w + 10, t.h + 10, 29); ctx.fillStyle = rgba(OUTLINE); ctx.fill();
    ctx.drawImage(tileArt(it), t.x, t.y);
    rr(t.x + 3, t.y + 3, t.w - 6, t.h - 6, 21); ctx.lineWidth = 3; ctx.strokeStyle = rgba(L.rim, 0.55); ctx.stroke();
    // gloss
    ctx.save(); rr(t.x, t.y, t.w, t.h, 24); ctx.clip();
    const gg = ctx.createLinearGradient(0, t.y, 0, t.y + 70); gg.addColorStop(0, "rgba(255,255,255,0.32)"); gg.addColorStop(1, "rgba(255,255,255,0)");
    ctx.fillStyle = gg; ctx.fillRect(t.x, t.y, t.w, 70);
    ctx.restore();
    // icon (bobs and tilts while hovered; idles still)
    const ic = iconFor(it);
    const bob = h > 0 ? Math.sin((T - P.hoverFrom) * Math.PI * 2 * 1.1) * 5 * Math.min(1, h) : 0;
    const tilt = h > 0 ? Math.sin((T - P.hoverFrom) * Math.PI * 2 * 0.8) * 4 * Math.min(1, h) : 0;
    const ib = { x: t.x + 14, y: t.y + 14, w: t.w - 28, h: t.h - 84 };
    // floor shadow
    ctx.beginPath(); ctx.ellipse(cx, ib.y + ib.h - 2, ib.w * 0.34 * (1 - bob / 60), 10, 0, 0, 7); ctx.fillStyle = "rgba(0,0,0,0.28)"; ctx.fill();
    around(cx, ib.y + ib.h / 2 - bob, 1 + 0.05 * Math.min(1, h) + (P.iconPunch || 0), tilt, 1, () => imgFit(ic, ib.x, ib.y - bob, ib.w, ib.h));
    // shine sweep on hover-enter, and every 3 s on NEW tiles
    if (P.shine) drawShine(T, P.shine, tileArt(it), t.x, t.y, t.w, t.h);
    // name band
    rr(t.x + 9, t.y + t.h - 60, t.w - 18, 50, 16); ctx.fillStyle = "rgba(10,8,28,0.5)"; ctx.fill();
    text(labelOf(it), t.x + 18, t.y + t.h - 58, t.w - 36, 46, { maxEm: 27, stroke: 3, color: h > 0.5 ? YELLOW : WHITE });
    // count, RIVALS-style big ×N over the art's corner
    if (P.countA > 0) {
      around(t.x + t.w - 46, t.y + t.h - 92, P.countS, -7, P.countA, () =>
        text("×" + P.count, t.x + t.w - 128, t.y + t.h - 124, 120, 64, { em: 50, stroke: 5.5, align: "right", gradient: [[0, WHITE], [1, [222, 218, 240]]], shadow: 4 }));
    }
    // NEW sticker
    if (it.isNew && P.newA > 0) {
      around(t.x + 30, t.y + 6, P.newS, -12 + (P.newWob || 0), P.newA, () => {
        rr(t.x - 8, t.y - 12, 80, 38, 19); ctx.fillStyle = rgba(OUTLINE); ctx.fill();
        rr(t.x - 5, t.y - 9, 74, 32, 16); ctx.fillStyle = vgrad(t.y - 9, t.y + 23, [[0, [255, 110, 120]], [1, [226, 24, 52]]]); ctx.fill();
        rr(t.x + 2, t.y - 6, 50, 8, 4); ctx.fillStyle = "rgba(255,255,255,0.45)"; ctx.fill();
        text("NEW", t.x - 5, t.y - 9, 74, 32, { em: 23, stroke: 2.5 });
      });
    }
    // an active boost's timer (consumables)
    if (P.timer) {
      const tw = 108, tx = t.x + t.w - tw + 6, ty = t.y - 12;
      around(tx + tw / 2, ty + 18, P.timer.s, 0, P.timer.a, () => {
        rr(tx - 3, ty - 3, tw + 6, 42, 21); ctx.fillStyle = rgba(OUTLINE); ctx.fill();
        rr(tx, ty, tw, 36, 18); ctx.fillStyle = vgrad(ty, ty + 36, [[0, [226, 255, 128]], [1, [96, 190, 12]]]); ctx.fill();
        text(P.timer.label, tx, ty, tw, 36, { em: 24, stroke: 2.5 });
      });
    }
    ctx.restore();
  });
}

// ---------------------------------------------------------------------------------------------- the screen
function drawInventory(st) {
  const inv = st.inv, T = st.T;
  if (!inv.shown) return;
  const E = inv.enterAt; // entrance start (the wipe's reveal) — null = already at rest
  const land = (delay, preset, sign = 1, from) => (E === null ? { s: 1, r: 0, a: 1 } : Kit.land(T - E - delay, preset, sign, from));
  const exitA = inv.exitAt === null ? 1 : 1 - clamp((T - inv.exitAt) / 0.22, 0, 1);
  const exitS = inv.exitAt === null ? 1 : 1 - 0.08 * clamp((T - inv.exitAt) / 0.22, 0, 1);
  if (exitA <= 0) return;
  ctx.save(); ctx.globalAlpha *= exitA;
  drawBackdrop(1);
  around(960, 540, exitS, 0, 1, () => {
    // ---- title splat (Loadouts / Settings style)
    const tp = land(0.0, Kit.Presets.Splat, 1);
    pose(310, 138, tp, () => {
      img("title_splat", 52, 34, 536, 207);
      around(316, 132, 1, -4, 1, () => text("INVENTORY", 92, 80, 448, 104, { em: 86, stroke: 7, shadow: 6 }));
    });
    // ---- tabs
    TABS.forEach((tb, i) => {
      const b = tabBox(i);
      const p = land(0.1 + i * 0.05, Kit.Presets.Dot, i % 2 ? -1 : 1);
      const key = "tab:" + tb.id;
      const h = hoverAmount(inv.hovers, key, T);
      const pr = lastEvent(inv.presses, key, T);
      const sel = inv.tab === tb.id;
      const s = p.s * (1 + 0.05 * h) * (pr ? pressFast(T - pr.t) : 1);
      around(b.x + b.w / 2, b.y + b.h / 2, s, p.r, p.a, () => {
        glossButton(b.x, b.y - 3 * h, b.w, b.h, sel ? "lime" : "dark", { r: 20, glow: !sel && h > 0 ? 0.0 : 0 });
        text(tb.label, b.x + 10, b.y + 8 - 3 * h, b.w - 20, b.h - 16, { maxEm: 34, stroke: 3.5, color: h > 0.4 && !sel ? YELLOW : WHITE });
      });
    });
    // ---- currency (Shop / Loadouts top right)
    const cp = land(0.16, Kit.Presets.Panel, 1, 0.8);
    pose(1720, 160, { s: cp.s, r: 0, a: cp.a }, () => {
      currencyBar(1562, 92, "gem", 0, [17, 184, 249]);
      currencyBar(1562, 168, "coin", inv.coins, [247, 187, 16]);
    });
    // ---- grid panel
    const pp = land(0.04, Kit.Presets.Panel, 1, 0.94);
    pose(960, PANEL.y + PANEL.h / 2, { s: pp.s, r: 0, a: pp.a }, () => {
      jellyFrame(PANEL.x, PANEL.y, PANEL.w, PANEL.h, 34, [86, 186, 255], [20, 92, 230], {
        bubbles: [[PANEL.x - 6, PANEL.y - 8, 22], [PANEL.x + 34, PANEL.y - 22, 11], [PANEL.x + PANEL.w + 10, PANEL.y + 210, 16], [PANEL.x + PANEL.w + 2, PANEL.y + 252, 8], [PANEL.x + PANEL.w - 30, PANEL.y + PANEL.h + 14, 12]],
      });
    });
    // ---- sections + tiles (tab switches cross-fade the grid: old dries, new lands)
    for (const g of inv.grids) drawGrid(st, g, land);
    // ---- back button (Loadouts)
    const bp = land(0.24, Kit.Presets.Splat, -1);
    const bh = hoverAmount(inv.hovers, "back", T), bpr = lastEvent(inv.presses, "back", T);
    pose(BACK.x + BACK.w / 2, BACK.y + BACK.h / 2, { s: bp.s * (1 + 0.05 * bh) * (bpr ? pressFast(T - bpr.t) : 1), r: bp.r, a: bp.a }, () => {
      img("back_bar", BACK.x, BACK.y, BACK.w, BACK.h);
      text("BACK", BACK.x + 40, BACK.y + 16, BACK.w - 80, BACK.h - 30, { em: 54, stroke: 5, color: bh > 0.4 ? YELLOW : WHITE });
    });
    // ---- footer hint (where crates open)
    const fa = E === null ? 1 : clamp((T - E - 0.5) / 0.3, 0, 1);
    text("Crates open on the lobby plate — everyone nearby gets to watch!", 1000, 984, 800, 40, { em: 25, stroke: 2.5, color: MUTED, align: "right", alpha: fa });
  });
  for (const sp of inv.sprays) drawSpray(T, sp);
  ctx.restore();
}
function currencyBar(x, y, icon, value, rim) {
  const w = 318, h = 58;
  // plus button
  rr(x - 3, y - 3, 58, h + 6, 14); ctx.fillStyle = rgba(OUTLINE); ctx.fill();
  rr(x, y, 52, h, 12); ctx.fillStyle = vgrad(y, y + h, icon === "gem" ? [[0, [130, 220, 255]], [1, [20, 140, 230]]] : [[0, [255, 228, 120]], [1, [230, 160, 10]]]); ctx.fill();
  img("plus", x + 10, y + 13, 32, 32);
  // bar
  const bx = x + 66;
  rr(bx - 3, y - 3, w - 66 + 6, h + 6, h / 2 + 3); ctx.fillStyle = rgba(OUTLINE); ctx.fill();
  rr(bx, y, w - 66, h, h / 2); ctx.fillStyle = vgrad(y, y + h, [[0, [30, 26, 58]], [1, [16, 12, 34]]]); ctx.fill();
  ctx.lineWidth = 3; ctx.strokeStyle = rgba(rim, 0.9); rr(bx + 2, y + 2, w - 70, h - 4, h / 2 - 2); ctx.stroke();
  img(icon, bx - 8, y - 6, 70, 70);
  text(fmt(value), bx + 70, y + 8, w - 150, h - 16, { em: 36, stroke: 3, align: "left" });
}
function drawGrid(st, g, land) {
  const inv = st.inv, T = st.T;
  // g = { tab, at (when it landed; null = with the screen), goneAt (dry-out start) }
  const L = layout(inv.items, g.tab);
  const gl = (delay, preset, sign, from) => {
    if (g.at === null) return land(delay, preset, sign, from);
    return Kit.land(T - g.at - delay * 0.6, preset, sign, from);
  };
  let dry = 1, dryS = 1;
  if (g.goneAt !== null) { const d = Kit.dry(FAST(T - g.goneAt) * 0.5); dry = d.a; dryS = d.s; if (dry <= 0) return; }
  ctx.save(); ctx.globalAlpha *= dry;
  around(960, PANEL.y + PANEL.h / 2, dryS, 0, 1, () => {
    for (const sc of L.sections) {
      const p = gl(0.12, Kit.Presets.Panel, 1, 0.85);
      const n = inv.items.filter((x) => x.kind === sc.kind).reduce((a, x) => a + ownedNow(st, x.id), 0);
      pose(960, sc.y + 23, { s: p.s, r: 0, a: p.a }, () => sectionRule(sc.label, 960, sc.y, PANEL.w - 120, n));
    }
    for (const w of L.wells) { const p = gl(0.16 + (w.col + w.row) * 0.03, Kit.Presets.Dot, 1); drawWell(w, p.a); }
    for (const t of L.tiles) {
      const delay = 0.14 + (t.col + t.row) * 0.035 + (t.y > 600 ? 0.07 : 0);
      const p = gl(delay, Kit.Presets.Dot, t.col % 2 ? -1 : 1);
      const key = t.key, it = t.item;
      const hv = hoverAmount(inv.hovers, key, T) + hoverAmount(inv.selects, key, T);
      const enter = hoverEnterAge(inv.hovers, key, T) ?? hoverEnterAge(inv.selects, key, T);
      const pr = lastEvent(inv.presses, key, T);
      const P = { s: p.s * (1 + 0.06 * Math.min(1, hv)) * (pr ? pressFast(T - pr.t) : 1), r: p.r, a: p.a, dy: -8 * Math.min(1, hv), hover: hv, hoverFrom: enter === null ? T : T - enter };
      // count: stamps in after the tile; punches when it changes
      const cAt = (g.at === null ? (inv.enterAt === null ? -1e9 : inv.enterAt) : g.at) + delay + 0.16;
      const cl = Kit.land(T - cAt, Kit.Presets.Stamp, 1);
      P.countA = cl.a; P.countS = cl.s;
      const ch = inv.counts[it.id];
      P.count = it.count;
      if (ch && T >= ch.t) { P.count = ch.to; P.countS *= Kit.punch(FAST(T - ch.t) * 0.5, 1.35); }
      else if (ch) P.count = ch.from;
      // NEW sticker pops after the count; wobbles every 3 s
      const nl = Kit.land(T - cAt - 0.12, Kit.Presets.Dot, -1);
      P.newA = inv.seen[it.id] && T >= inv.seen[it.id] ? 1 - clamp((T - inv.seen[it.id]) / 0.25, 0, 1) : nl.a;
      P.newS = nl.s; P.newWob = wobble(((T - cAt) % 3), 9, 2.4, 3);
      // shines
      if (enter !== null && enter < 0.55) P.shine = { t0: T - enter, dur: 0.55, width: 0.2, strength: 0.55 };
      else if (it.isNew && !inv.seen[it.id] && hv < 0.05) { const k = (T - cAt - 1) % 3; if (k > 0 && k < 0.6) P.shine = { t0: T - k, dur: 0.6, width: 0.18, strength: 0.45 }; }
      // icon punch when an item is used / opened
      if (ch && T >= ch.t) P.iconPunch = (Kit.punch(FAST(T - ch.t) * 0.5, 1.2) - 1);
      // boost timer
      const boost = inv.boosts[it.id];
      if (boost && T >= boost.at) {
        const left = Math.max(0, boost.secs - (T - boost.at));
        const bl = Kit.land(T - boost.at, Kit.Presets.Stamp, 1);
        P.timer = { s: bl.s, a: bl.a, label: `${Math.floor(left / 60)}:${String(Math.floor(left % 60)).padStart(2, "0")}` };
      }
      for (const bu of inv.bursts) if (bu.at === key) drawBurst(T, bu);
      drawTile(st, t, P);
    }
  });
  ctx.restore();
}

// ---------------------------------------------------------------------------------------------- the pop-up
function modalPose(st) {
  const m = st.inv.modal, T = st.T;
  if (!m) return null;
  // grows out of the tile it came from (Panel preset at 2x speed: pop-ups are feedback), dries on close
  const age = T - m.at;
  const l = Kit.land(age * 2, Kit.Presets.Panel, 1, 0.5);
  const u = outCubic(clamp(age / 0.3, 0, 1));
  const cx = lerp(m.from.x, CARD_C.x, u), cy = lerp(m.from.y, CARD_C.y, u);
  let s = l.s, a = l.a;
  if (m.closeAt !== null && T >= m.closeAt) { const d = Kit.dry(FAST(T - m.closeAt) * 0.55); s *= d.s; a *= d.a; }
  return { cx, cy, s, a, r: l.r };
}
function drawModal(st) {
  const inv = st.inv, m = inv.modal, T = st.T;
  if (!m || !inv.shown) return;
  const P = modalPose(st);
  if (!P || P.a <= 0) return;
  // dim the inventory behind
  const dimA = (m.closeAt !== null && T >= m.closeAt ? 1 - clamp((T - m.closeAt) / 0.2, 0, 1) : clamp((T - m.at) / 0.18, 0, 1)) * 0.62;
  ctx.fillStyle = `rgba(8,6,22,${dimA})`; ctx.fillRect(0, 0, W, H);
  const it = inv.items.find((x) => x.id === m.id), L = lookOf(it);
  ctx.save();
  ctx.translate(P.cx, P.cy); ctx.rotate(P.r * Math.PI / 180); ctx.scale(P.s, P.s); ctx.translate(-CARD_C.x, -CARD_C.y);
  ctx.globalAlpha *= P.a;
  // the card shakes a little as an opening is sent
  if (m.throwAt !== null && T >= m.throwAt) { const k = T - m.throwAt; ctx.translate(Math.sin(k * 90) * 6 * Math.max(0, 1 - k / 0.25), 0); }
  jellyFrame(CARD.x, CARD.y, CARD.w, CARD.h, 36, L.top, L.bottom, {
    bubbles: [[CARD.x - 4, CARD.y + 40, 20], [CARD.x + 26, CARD.y + 12, 10], [CARD.x + CARD.w + 6, CARD.y + CARD.h - 120, 15], [CARD.x + CARD.w - 4, CARD.y + CARD.h - 82, 8]],
  });
  // which body: the crate card, the contents list, or a consumable card (views slide sideways)
  const v = m.view, vAge = T - m.viewAt;
  const slide = (sign) => (m.viewAt === m.at ? 0 : sign * 120 * Math.exp(-14 * vAge) * (1 + 14 * vAge));
  const prevA = m.prevView && vAge < 0.16 ? 1 - vAge / 0.16 : 0;
  ctx.save(); rr(CARD.x, CARD.y, CARD.w, CARD.h, 36); ctx.clip();
  if (prevA > 0) { ctx.save(); ctx.globalAlpha *= prevA; ctx.translate(-80 * (vAge / 0.16) * (m.prevView === "card" ? 1 : -1), 0); drawBody(st, m.prevView, it, L, -1e9); ctx.restore(); }
  ctx.save(); ctx.globalAlpha *= clamp(vAge / 0.12, 0, 1) || (m.viewAt === m.at ? 1 : 0);
  ctx.translate(slide(v === "contents" ? 1 : -1), 0);
  drawBody(st, v, it, L, m.viewAt === m.at ? m.at : m.viewAt);
  ctx.restore();
  ctx.restore();
  // header controls over the frame
  const ch = hoverAmount(inv.hovers, "close", T), cpr = lastEvent(inv.presses, "close", T);
  const cl = Kit.land((T - m.at) * 2 - 0.1, Kit.Presets.Dot, 1);
  const B = CARD_BTNS.close;
  around(B.x + B.w / 2, B.y + B.h / 2, cl.s * (1 + 0.08 * ch) * (cpr ? pressFast(T - cpr.t) : 1), cl.r + 8 * ch, cl.a, () => closeButton(B.x, B.y, B.w, B.h));
  ctx.restore();
}
function drawBody(st, view, it, L, at) {
  if (view === "card") drawCrateBody(st, it, L, at);
  else if (view === "contents") drawContentsBody(st, it, L, at);
  else drawConsumableBody(st, it, L, at);
}
// --- crate card
function drawCrateBody(st, it, L, at) {
  const inv = st.inv, T = st.T, m = inv.modal;
  const c = CRATES[it.id];
  const ld = (delay, preset, sign = 1, from) => Kit.land((T - at) * 2 - delay, preset, sign, from);
  // header
  const hp = ld(0.04, Kit.Presets.Stamp, 1);
  pose(960, 250, hp, () => text(it.name.toUpperCase(), CARD.x + 120, CARD.y + 18, CARD.w - 240, 82, { maxEm: 64, stroke: 6, shadow: 5 }));
  text("12 SKINS INSIDE  ·  OPENS ON THE LOBBY PLATE", CARD.x + 120, CARD.y + 98, CARD.w - 240, 30, { em: 22, stroke: 2.5, color: MUTED, alpha: clamp(((T - at) * 2 - 0.1) / 0.2, 0, 1) });
  // showcase: rays in the crate's colour, the crate (bobs), sparkles, YOU OWN
  const S = { x: 536, y: 334, w: 404, h: 362 };
  rr(S.x, S.y, S.w, S.h, 28); ctx.fillStyle = "rgba(8,6,24,0.55)"; ctx.fill();
  ctx.save(); rr(S.x, S.y, S.w, S.h, 28); ctx.clip();
  ctx.translate(S.x + S.w / 2, S.y + S.h * 0.46); ctx.rotate(T * 0.25);
  for (let i = 0; i < 16; i++) { ctx.rotate(Math.PI / 8); ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(-40, -330); ctx.lineTo(40, -330); ctx.closePath(); ctx.fillStyle = rgba(L.top, i % 2 ? 0.16 : 0.05); ctx.fill(); }
  ctx.setTransform(1, 0, 0, 1, 0, 0);
  ctx.restore();
  ctx.save(); rr(S.x, S.y, S.w, S.h, 28); ctx.clip();
  const glow = ctx.createRadialGradient(S.x + S.w / 2, S.y + S.h * 0.48, 10, S.x + S.w / 2, S.y + S.h * 0.48, 220);
  glow.addColorStop(0, rgba(L.top, 0.55 + 0.15 * Math.sin(T * 3))); glow.addColorStop(1, rgba(L.top, 0));
  ctx.fillStyle = glow; ctx.fillRect(S.x, S.y, S.w, S.h);
  ctx.restore();
  const cp = ld(0.08, Kit.Presets.Splat, 1);
  let bob = Math.sin(T * Math.PI * 2 * 0.55) * 7;
  let crS = 1, crDy = 0;
  if (m.throwAt !== null && T >= m.throwAt) {
    // anticipation squash, then the crate leaps out of the card
    const k = T - m.throwAt;
    if (k < 0.12) { crS = 1 - 0.12 * Math.sin(Math.PI * k / 0.12); }
    else { const u = clamp((k - 0.12) / 0.3, 0, 1); crDy = -360 * outCubic(u); crS = 1 + 0.3 * u; bob = 0; }
  }
  ctx.beginPath(); ctx.ellipse(S.x + S.w / 2, S.y + 302, 120 - bob, 16, 0, 0, 7); ctx.fillStyle = "rgba(0,0,0,0.35)"; ctx.fill();
  pose(S.x + S.w / 2, S.y + 180, { s: cp.s * crS, r: cp.r, a: cp.a }, () => imgFit(IMG[L.art], S.x + 40, S.y + 30 - bob + crDy, S.w - 80, 270));
  for (let i = 0; i < 5; i++) {
    const ph = (T * 0.7 + i * 0.37) % 1, a = Math.sin(ph * Math.PI);
    const sx = S.x + 50 + ((i * 97) % (S.w - 100)), sy = S.y + 40 + ((i * 61) % 180);
    around(sx, sy, 0.4 + 0.6 * a, ph * 90, a * 0.9, () => img("sparkle", sx - 18, sy - 18, 36, 36));
  }
  const op = ld(0.2, Kit.Presets.Dot, 1);
  pose(S.x + S.w / 2, S.y + S.h - 34, op, () => {
    rr(S.x + S.w / 2 - 120, S.y + S.h - 58, 240, 46, 23); ctx.fillStyle = "rgba(10,8,28,0.82)"; ctx.fill();
    ctx.lineWidth = 3; ctx.strokeStyle = rgba(L.rim, 0.8); ctx.stroke();
    const ch = inv.counts[it.id];
    const n = ch && T >= ch.t ? ch.to : (ch ? ch.from : it.count);
    text("YOU OWN ×" + n, S.x + S.w / 2 - 110, S.y + S.h - 56, 220, 42, { em: 26, stroke: 2.5 });
  });
  // drop odds (live CrateConfig, tier first, then a skin of that tier)
  const O = { x: 968, y: 334, w: 424 };
  text("DROP ODDS", O.x, O.y, O.w, 40, { em: 30, stroke: 3, align: "left" });
  const tiers = ["Common", "Uncommon", "Rare", "Epic", "Legendary"];
  const maxOdd = Math.max(...c.odds.slice(0, 5));
  tiers.forEach((tier, i) => {
    const y = O.y + 52 + i * 54, R = RARITY[tier], col = hex(R.color);
    const rp = ld(0.12 + i * 0.05, Kit.Presets.Dot, 1);
    const fill = clamp(((T - at) * 2 - 0.25 - i * 0.06) / 0.5, 0, 1);
    around(O.x + 80, y + 20, rp.s, 0, rp.a, () => {
      rr(O.x - 2, y + 2, 164, 38, 19); ctx.fillStyle = rgba(OUTLINE); ctx.fill();
      rr(O.x, y + 4, 160, 34, 17); ctx.fillStyle = vgrad(y + 4, y + 38, [[0, lighten(col, 0.25)], [1, darken(col, 0.1)]]); ctx.fill();
      text(R.label, O.x + 8, y + 6, 144, 30, { em: 21, color: [20, 14, 34] });
    });
    rr(O.x + 178, y + 13, 160, 16, 8); ctx.fillStyle = "rgba(0,0,0,0.45)"; ctx.fill();
    const fw = 160 * (c.odds[i] / maxOdd) * outCubic(fill);
    if (fw > 2) { rr(O.x + 178, y + 13, Math.max(16, fw), 16, 8); ctx.fillStyle = vgrad(y + 13, y + 29, [[0, lighten(col, 0.3)], [1, col]]); ctx.fill(); }
    text(c.odds[i] + "%", O.x + 344, y + 2, 80, 38, { em: 28, stroke: 3, align: "right" });
  });
  const ra = clamp(((T - at) * 2 - 0.5) / 0.3, 0, 1);
  img("coin", O.x - 4, 640, 40, 40, ra);
  text(`Already own the skin? +${fmt(CRATE_LOOK[it.id].value / 2)} coins`, O.x + 42, 640, O.w - 44, 40, { em: 22, stroke: 2.5, color: MUTED, align: "left", alpha: ra });
  // buttons: CONTENTS + OPEN ×1 / ×5 / ×10
  drawCardButton(st, "contents", at, 0.16);
  drawCardButton(st, "open1", at, 0.2);
  drawCardButton(st, "open5", at, 0.24);
  drawCardButton(st, "open10", at, 0.28);
}
function ownedNow(st, id) {
  const inv = st.inv, it = inv.items.find((x) => x.id === id), ch = inv.counts[id];
  return ch && st.T >= ch.t ? ch.to : (ch ? ch.from : it.count);
}
function drawCardButton(st, key, at, delay) {
  const inv = st.inv, T = st.T, B = CARD_BTNS[key];
  const l = Kit.land((T - at) * 2 - delay, Kit.Presets.Stamp, key === "open5" ? -1 : 1);
  const h = hoverAmount(inv.hovers, "btn:" + key, T), pr = lastEvent(inv.presses, "btn:" + key, T);
  const have = inv.modal ? ownedNow(st, inv.modal.id) : 0;
  const locked = B.n !== undefined && have < B.n;
  let dx = 0;
  const nope = lastEvent(inv.nopes, "btn:" + key, T);
  if (nope) dx = wobble(T - nope.t, 12, 7, 6);
  const s = l.s * (1 + (locked ? 0.02 : 0.06) * h) * (pr && !locked ? pressFast(T - pr.t) : 1);
  for (const bu of inv.bursts) if (bu.at === "btn:" + key) drawBurst(T, bu);
  around(B.x + B.w / 2 + dx, B.y + B.h / 2, s, l.r, l.a, () => {
    const y = B.y - (locked ? 0 : 4 * h);
    if (key === "contents") {
      glossButton(B.x, y, B.w, B.h, "blue", { r: 22 });
      img("magnifier", B.x + 18, y + 26, 50, 44);
      text("CONTENTS", B.x + 74, y + 12, B.w - 88, 34, { em: 22, stroke: 2.5 });
      text("VIEW", B.x + 74, y + 36, B.w - 88, 52, { em: 46, stroke: 4.5, color: h > 0.4 ? YELLOW : WHITE });
    } else if (key === "use") {
      glossButton(B.x, y, B.w, B.h, "lime", { r: 22 });
      text("USE", B.x + 16, y + 10, B.w - 32, 34, { em: 24, stroke: 2.5 });
      text("×1", B.x + 16, y + 34, B.w - 32, 54, { em: 50, stroke: 5, color: h > 0.4 ? YELLOW : WHITE });
    } else {
      glossButton(B.x, y, B.w, B.h, locked ? "grey" : "lime", { r: 22 });
      text("OPEN", B.x + 12, y + 10, B.w - 24, 32, { em: 24, stroke: 2.5, alpha: locked ? 0.75 : 1 });
      text("×" + B.n, B.x + 12, y + 34, B.w - 24, 54, { em: 50, stroke: 5, color: locked ? [214, 212, 230] : (h > 0.4 ? YELLOW : WHITE), alpha: locked ? 0.8 : 1 });
      if (locked) {
        img("lock", B.x + B.w - 40, y - 16, 48, 48);
        const need = B.n - have;
        rr(B.x + 20, y + B.h - 4, B.w - 40, 30, 15); ctx.fillStyle = rgba(OUTLINE, 0.9); ctx.fill();
        text(`NEED ${need} MORE`, B.x + 24, y + B.h - 3, B.w - 48, 28, { em: 18, color: [255, 160, 160] });
      }
    }
  });
}
// --- contents ("what's inside"): every skin and its own chance, best first (the RIVALS "Your Odds" list)
function contentsRows(id) {
  const c = CRATES[id];
  const list = skinsOf(id);
  const rows = [];
  for (const tier of ["Legendary", "Epic", "Rare", "Uncommon", "Common"]) {
    const ti = ["Common", "Uncommon", "Rare", "Epic", "Legendary"].indexOf(tier);
    const skins = list.filter((s) => s.rarity === tier);
    if (!skins.length) continue;
    rows.push({ kind: "tier", tier, pct: c.odds[ti], n: skins.length, h: 60 });
    for (const s of skins) rows.push({ kind: "skin", tier, skin: s, pct: c.odds[ti] / skins.length, h: 80 });
  }
  return rows;
}
const OWNED_DEMO = new Set(["Bamboo", "Lotus", "Rice Paper", "Chalk", "Moon Dust"]);
function drawContentsBody(st, it, L, at) {
  const inv = st.inv, T = st.T, m = inv.modal;
  const age = T - at;
  // header
  const hp = Kit.land(age * 2 - 0.02, Kit.Presets.Stamp, 1);
  pose(1000, 250, hp, () => text("WHAT'S INSIDE", CARD.x + 140, CARD.y + 18, CARD.w - 280, 80, { maxEm: 60, stroke: 6, shadow: 5 }));
  text(`${it.name}  ·  12 skins  ·  odds per crate`, CARD.x + 140, CARD.y + 96, CARD.w - 280, 30, { em: 22, stroke: 2.5, color: MUTED });
  const bh = hoverAmount(inv.hovers, "btn:back", T), bpr = lastEvent(inv.presses, "btn:back", T);
  const B = CARD_BTNS.back, bl = Kit.land(age * 2 - 0.06, Kit.Presets.Dot, -1);
  around(B.x + B.w / 2, B.y + B.h / 2, bl.s * (1 + 0.08 * bh) * (bpr ? pressFast(T - bpr.t) : 1), bl.r, bl.a, () => arrowButton(B.x, B.y, B.w, B.h));
  // list (clipped, scrolls)
  const Lx = 536, Ly = 330, Lw = 848, Lh = 486;
  const rows = contentsRows(it.id);
  const total = rows.reduce((a, r) => a + r.h, 0);
  let sy = 0;
  if (m.scroll) { const u = clamp((T - m.scroll.at) / m.scroll.dur, 0, 1); sy = lerp(m.scroll.from, m.scroll.to, inOutSine(u)); }
  sy = clamp(sy, 0, total - Lh);
  rr(Lx, Ly, Lw, Lh, 22); ctx.fillStyle = "rgba(8,6,24,0.5)"; ctx.fill();
  ctx.save(); rr(Lx, Ly, Lw, Lh, 22); ctx.clip();
  let y = Ly + 8 - sy;
  rows.forEach((r, i) => {
    const rl = Kit.land(age * 2 - 0.1 - Math.min(i, 8) * 0.04, Kit.Presets.Dot, 1, 0.6);
    const slideX = (1 - outCubic(clamp((age * 2 - 0.1 - Math.min(i, 8) * 0.04) / 0.3, 0, 1))) * 60;
    if (y + r.h > Ly - 10 && y < Ly + Lh + 10) {
      const R = RARITY[r.tier], col = hex(R.color);
      ctx.save(); ctx.globalAlpha *= rl.a; ctx.translate(slideX, 0);
      if (r.kind === "tier") {
        ctx.save(); ctx.translate(Lx + 34, y + 30); ctx.fillStyle = rgba(WHITE, 0.85);
        ctx.beginPath(); ctx.moveTo(-9, -5); ctx.lineTo(9, -5); ctx.lineTo(0, 7); ctx.closePath(); ctx.fill(); ctx.restore();
        rr(Lx + 54, y + 10, 204, 42, 21); ctx.fillStyle = rgba(OUTLINE); ctx.fill();
        rr(Lx + 57, y + 13, 198, 36, 18); ctx.fillStyle = vgrad(y + 13, y + 49, [[0, lighten(col, 0.25)], [1, darken(col, 0.1)]]); ctx.fill();
        text(R.label, Lx + 62, y + 14, 188, 34, { em: 23, color: [20, 14, 34] });
        text(`${r.pct}%  ·  ${r.n} skin${r.n > 1 ? "s" : ""}`, Lx + 274, y + 12, 320, 40, { em: 26, stroke: 2.5, align: "left", color: MUTED });
        for (let k = 0; k < R.order; k++) img("star", Lx + Lw - 60 - k * 30, y + 17, 28, 28);
      } else {
        const hv = hoverAmount(inv.hovers, "row:" + r.skin.name, T);
        if (hv > 0) { rr(Lx + 10, y + 3, Lw - 34, r.h - 6, 16); ctx.fillStyle = rgba(col, 0.14 * hv); ctx.fill(); }
        rr(Lx + 22, y + 6, 138, 68, 14); ctx.fillStyle = rgba(darken(col, 0.72), 0.95); ctx.fill();
        ctx.lineWidth = 3; ctx.strokeStyle = rgba(col, 0.75); ctx.stroke();
        imgFit(gunIcon(r.skin), Lx + 28, y + 9, 126, 62);
        text(r.skin.name, Lx + 178, y + 6, 420, 42, { em: 32, stroke: 3, align: "left", color: lighten(col, 0.2) });
        text(`${GUNS[r.skin.gun]} skin`, Lx + 178, y + 44, 420, 28, { em: 21, align: "left", color: MUTED });
        const pct = r.pct >= 1 ? +r.pct.toFixed(2) + "%" : r.pct.toFixed(2) + "%";
        text(pct, Lx + Lw - 214, y + 10, 180, 44, { em: 32, stroke: 3, align: "right" });
        if (OWNED_DEMO.has(r.skin.name)) {
          img("check", Lx + Lw - 240, y + 50, 22, 22);
          text(`OWNED · +${fmt(CRATE_LOOK[it.id].value / 2)}`, Lx + Lw - 214, y + 46, 180, 28, { em: 18, align: "right", color: [170, 240, 120] });
        }
      }
      ctx.restore();
    }
    y += r.h;
  });
  ctx.restore();
  // scrollbar
  const thumbH = Lh * Lh / total, thumbY = Ly + (Lh - thumbH) * (sy / (total - Lh));
  rr(Lx + Lw - 14, Ly + 10, 8, Lh - 20, 4); ctx.fillStyle = "rgba(255,255,255,0.12)"; ctx.fill();
  rr(Lx + Lw - 16, thumbY + 10, 12, thumbH - 20, 6); ctx.fillStyle = "rgba(255,255,255,0.9)"; ctx.fill();
  // fine print (the Roblox paid-random-item rule: odds before purchase; also explains duplicates)
  const fp = "A crate rolls a rarity first, then one skin of that rarity. A skin you already own pays " + fmt(CRATE_LOOK[it.id].value / 2) + " coins instead. Odds are the same for everyone.";
  wrapLines(fp, 19, Lw).forEach((ln, i) => text(ln, Lx, Ly + Lh + 10 + i * 24, Lw, 24, { em: 19, color: MUTED, align: "center" }));
}
// --- consumable card
function drawConsumableBody(st, it, L, at) {
  const inv = st.inv, T = st.T, m = inv.modal;
  const ld = (delay, preset, sign = 1, from) => Kit.land((T - at) * 2 - delay, preset, sign, from);
  const hp = ld(0.04, Kit.Presets.Stamp, 1);
  pose(960, 250, hp, () => text(it.name.toUpperCase(), CARD.x + 120, CARD.y + 18, CARD.w - 240, 82, { maxEm: 64, stroke: 6, shadow: 5 }));
  text(it.kind === "Consumable" && it.mins ? "BOOST  ·  WORKS IN EVERY MODE" : "QUEST ITEM", CARD.x + 120, CARD.y + 98, CARD.w - 240, 30, { em: 22, stroke: 2.5, color: MUTED });
  const S = { x: 536, y: 334, w: 404, h: 362 };
  rr(S.x, S.y, S.w, S.h, 28); ctx.fillStyle = "rgba(8,6,24,0.55)"; ctx.fill();
  ctx.save(); rr(S.x, S.y, S.w, S.h, 28); ctx.clip();
  const glow = ctx.createRadialGradient(S.x + S.w / 2, S.y + S.h * 0.46, 10, S.x + S.w / 2, S.y + S.h * 0.46, 220);
  glow.addColorStop(0, rgba(L.top, 0.6 + 0.15 * Math.sin(T * 3))); glow.addColorStop(1, rgba(L.top, 0));
  ctx.fillStyle = glow; ctx.fillRect(S.x, S.y, S.w, S.h);
  ctx.restore();
  const used = m.usedAt !== null && T >= m.usedAt ? T - m.usedAt : null;
  const cp = ld(0.08, Kit.Presets.Splat, 1);
  const bob = Math.sin(T * Math.PI * 2 * 0.55) * 7;
  const us = used !== null ? Kit.punch(FAST(used) * 0.5, 1.25) : 1;
  pose(S.x + S.w / 2, S.y + 170, { s: cp.s * us, r: cp.r, a: cp.a }, () => imgFit(iconFor(it), S.x + 70, S.y + 30 - bob, S.w - 140, 270));
  const n = ownedNow(st, it.id);
  text("YOU OWN ×" + n, S.x, S.y + S.h - 56, S.w, 42, { em: 26, stroke: 2.5 });
  // description + status
  const O = { x: 968, y: 334, w: 424 };
  text("WHAT IT DOES", O.x, O.y, O.w, 40, { em: 30, stroke: 3, align: "left" });
  wrapLines(it.desc, 27, O.w).forEach((ln, i) => text(ln, O.x, O.y + 52 + i * 36, O.w, 36, { em: 27, stroke: 2.5, align: "left", color: [230, 228, 250] }));
  const boost = inv.boosts[it.id];
  if (it.mins) {
    const y = 560;
    rr(O.x, y, O.w, 46, 23); ctx.fillStyle = "rgba(0,0,0,0.45)"; ctx.fill();
    if (boost && T >= boost.at) {
      const left = Math.max(0, boost.secs - (T - boost.at));
      const fill = clamp((T - boost.at) / 0.6, 0, 1) * left / (it.mins * 60);
      rr(O.x + 4, y + 4, Math.max(38, (O.w - 8) * fill), 38, 19); ctx.fillStyle = vgrad(y, y + 46, [[0, [226, 255, 128]], [1, [96, 190, 12]]]); ctx.fill();
      text(`ACTIVE  ·  ${Math.floor(left / 60)}:${String(Math.floor(left % 60)).padStart(2, "0")} LEFT`, O.x, y + 4, O.w, 38, { em: 24, stroke: 2.5 });
    } else {
      text(`LASTS ${it.mins}:00  ·  NOT ACTIVE`, O.x, y + 4, O.w, 38, { em: 24, stroke: 2.5, color: MUTED });
    }
  }
  if (used !== null) {
    // "ACTIVE!" stamp across the card
    const sl = Kit.land(used * 2, Kit.Presets.Stamp, -1);
    const fade = 1 - clamp((used - 1.1) / 0.3, 0, 1);
    pose(S.x + S.w / 2, S.y + 150, { s: sl.s, r: -10 + sl.r, a: sl.a * fade }, () => {
      rr(S.x + 70, S.y + 112, S.w - 140, 80, 22); ctx.fillStyle = rgba(OUTLINE); ctx.fill();
      rr(S.x + 74, S.y + 116, S.w - 148, 72, 19); ctx.fillStyle = vgrad(S.y + 116, S.y + 188, [[0, [226, 255, 128]], [1, [96, 190, 12]]]); ctx.fill();
      text(it.mins ? "ACTIVE!" : "REROLLED!", S.x + 80, S.y + 120, S.w - 160, 64, { em: 52, stroke: 5 });
    });
  }
  drawCardButton(st, "use", at, 0.2);
}
