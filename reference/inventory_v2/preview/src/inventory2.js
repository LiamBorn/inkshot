/* InkShot Inventory v2 preview — the user's Figma "Inventory" (797:159, imported as
   StarterGui.UI.Drafts.InventoryScreen_Import) made live with the RIVALS Backpack flow:
   Heading + 6×2 slot grid over the dimmed lobby; a slot pops its item card in the middle of the screen; Contents / VIEW
   swaps the card for "Your Odds"; Use ×1 / ×5 / ×max opens crates on the lobby plate (the live crate show).
   Geometry = the Figma plan (1920×1080 design px). Button faces are drawn the way the template builds them: Glow,
   OuterLine, native Main gradient, then the Figma InnerLine + Shine layers with a real OVERLAY blend, so a face in any
   colour (grey busy, rarity thumbs) looks like the baked Roblox pictures. Motion = the live InkSplat kit (engine.js). */
"use strict";

const hex = (h) => [parseInt(h.slice(1, 3), 16), parseInt(h.slice(3, 5), 16), parseInt(h.slice(5, 7), 16)];
const LIME = [198, 255, 61];
const GOLD = [255, 209, 102];
const GREEN_OK = [112, 214, 120];
const WIPE_INK = [150, 222, 32]; // the player's lobby ink (LobbyController inkColor); lime in this preview
const fmt = (n) => Math.round(n).toLocaleString("en-US");
const FAST = (t) => t * Kit.TimeScale; // feed a full-speed time into a TimeScale-4 kit curve
const pressFast = (age) => Kit.press(FAST(age));

// ---------------------------------------------------------------------------------------------- items
// Crates: live CrateConfig ids / values. Consumables: the 2026-10-13 build (ConsumableConfig).
const CRATE_LOOK = {
  KoiCrate: { art: "v2_koi", top: [255, 96, 92], bottom: [128, 12, 32], value: 5000 },
  CosmicVault: { art: "crate_CosmicVault", top: [150, 104, 255], bottom: [36, 18, 104], value: 6000 },
  NeonArcade: { art: "crate_NeonArcade", top: [52, 214, 255], bottom: [52, 26, 150], value: 3000 },
  StreetPaint: { art: "crate_StreetPaint", top: [184, 240, 52], bottom: [40, 110, 14], value: 1500 },
};
const CONSUMABLE_LOOK = {
  XpBoost: { top: [84, 226, 140], bottom: [12, 96, 60] },
  CoinBoost: { top: [255, 206, 70], bottom: [176, 92, 8] },
  QuestReroll: { top: [196, 132, 255], bottom: [70, 26, 150] },
};
function makeItems() {
  // order = the live InventoryModel: NEW first, then crates by value, then consumables
  return [
    { id: "KoiCrate", kind: "Crate", name: "Koi Crate", count: 7, isNew: true },
    { id: "CosmicVault", kind: "Crate", name: "Cosmic Vault Crate", short: "Cosmic Vault", count: 1 },
    { id: "NeonArcade", kind: "Crate", name: "Neon Arcade Crate", short: "Neon Arcade", count: 3 },
    { id: "StreetPaint", kind: "Crate", name: "Street Paint Crate", short: "Street Paint", count: 12 },
    { id: "XpBoost", kind: "Consumable", name: "2× XP Boost", short: "2× XP", count: 3, isNew: true, mins: 30,
      desc: "Double XP from every match you play for 30 minutes. Using another adds 30 more minutes." },
    { id: "CoinBoost", kind: "Consumable", name: "2× Coin Boost", short: "2× Coins", count: 2, mins: 30,
      desc: "Double coins from every match (and every splat bonus) for 30 minutes." },
    { id: "QuestReroll", kind: "Consumable", name: "Quest Reroll", short: "Reroll", count: 1,
      desc: "Swap one of this week's quests for a brand new one. Your progress on it resets." },
  ];
}
const lookOf = (it) => (it.kind === "Crate" ? CRATE_LOOK[it.id] : CONSUMABLE_LOOK[it.id]);
const labelOf = (it) => it.short || it.name;

// The user's rule (2026-10-14): crates open ×1, ×5 and ×10; if you own fewer than 10 the third button is your max.
// ×5 only shows while it is not your max and you own at least 5 (so no button is ever locked or doubled).
function useCounts(it, have) {
  if (it.kind !== "Crate") return have > 0 ? [1] : [];
  const max = Math.min(have, 10);
  const list = [1];
  if (have >= 5 && max !== 5) list.push(5);
  if (max > 1) list.push(max);
  return list;
}

// ---------------------------------------------------------------------------------------------- layout (Figma)
const HEAD = { x: 610, y: 118, w: 696, h: 155 };
const CLOSE_MAIN = { x: 1318, y: 148, w: 120, h: 60 };
const GRID = { x: 610, y: 288, cols: 6, rows: 2, px: 117, py: 127, w: 111, h: 112 };
const CARD = { x: 660, y: 340, w: 600, h: 400 }; // the pop-up: Figma's 600×400 card, centred under the heading
const CARD_C = { x: CARD.x + CARD.w / 2, y: CARD.y + CARD.h / 2 };
const CARD_CLOSE = { x: CARD.x + 468, y: CARD.y + 11, w: 120, h: 60 };
const LIST = { x: CARD.x + 25, y: CARD.y + 83, w: 563, h: 303 };
const ROW_H = 55, ROW_P = 62;
// Phone mode (screens shorter than 500 px): the Board still fits the height; the heading + grid get a UIScale 1.3 and
// the pop-up card 1.8 so slots are ~52 px and card buttons ~79×39 px on an 852×393 phone. Off on PC / console / tablet.
let PHONE = false;
let MODAL_DIM = 0;
const PHONE_GRID = { cx: 958, cy: 322, s: 1.3 };
const PHONE_CARD = { s: 1.8 };
function slotBox(i) {
  const col = i % GRID.cols, row = Math.floor(i / GRID.cols);
  return { x: GRID.x + GRID.px * col, y: GRID.y + GRID.py * row, w: GRID.w, h: GRID.h, col, row };
}
// Contents + one button per use count, centred on the card's button row (Figma: 120×60, 16 apart, centre y 332)
function cardButtons(it, have) {
  const keys = [];
  keys.push({ key: "contents", kind: "contents" });
  for (const n of useCounts(it, have)) keys.push({ key: "use" + n, kind: "use", n });
  const total = keys.length * 120 + (keys.length - 1) * 16;
  let x = CARD.x + 300 - total / 2;
  for (const k of keys) { k.x = x; k.y = CARD.y + 302; k.w = 120; k.h = 60; x += 136; }
  return keys;
}

// ---------------------------------------------------------------------------------------------- art helpers
const _gen = new Map();
function genArt(key, w, h, paint) {
  if (_gen.has(key)) return _gen.get(key);
  const c = canvasOf(w, h); paint(c.getContext("2d"), w, h); _gen.set(key, c); return c;
}
function rrg(g, x, y, w, h, r) { g.beginPath(); g.roundRect(x, y, w, h, Math.min(r, w / 2, h / 2)); }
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
    g.fillStyle = "#c98a4b"; g.strokeStyle = "#0e0a1a"; g.lineWidth = 12; g.beginPath(); g.roundRect(110, 14, 80, 40, 10); g.stroke(); g.fill();
    g.fillStyle = "rgba(255,255,255,0.35)"; g.fillRect(118, 20, 64, 8);
    g.font = "64px FredokaOne"; g.textAlign = "center"; g.lineWidth = 12; g.strokeStyle = "#0e0a1a"; g.strokeText("XP", 150, 236); g.fillStyle = "#ffffff"; g.fillText("XP", 150, 236);
  });
}
function coinStack() {
  return genArt("coinstack", 300, 300, (g) => {
    const coin = IMG.coin;
    g.drawImage(coin, 104, 92, 176, 176); g.drawImage(coin, 24, 30, 206, 206);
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
function wrapLines(str, em, w) {
  const words = str.split(" "), lines = []; let cur = "";
  for (const wd of words) { const nx = cur ? cur + " " + wd : wd; if (textWidth(nx, em) > w && cur) { lines.push(cur); cur = wd; } else cur = nx; }
  if (cur) lines.push(cur);
  return lines;
}
function drawBackdrop(a) {
  const bd = genArt("backdrop", W, H, (g) => {
    g.filter = "blur(7px)"; g.drawImage(IMG.bg_lobby, -20, -20, W + 40, H + 40); g.filter = "none";
    const lg = g.createLinearGradient(0, 0, 0, H);
    lg.addColorStop(0, "rgba(16,12,40,0.52)"); lg.addColorStop(1, "rgba(10,8,28,0.66)");
    g.fillStyle = lg; g.fillRect(0, 0, W, H);
  });
  if (a > 0) img(bd, 0, 0, W, H, a);
}

// The Figma "Base" button face (CloseBtn / ContentsBtn / Use…Btn / row thumbs): Glow, OuterLine, Main gradient,
// InnerLine + Shine as OVERLAY over Main (canvas 'overlay' = Figma's blend), clipped to Main's rounded box.
const FACES = {
  red: [[255, 124, 131], [217, 0, 12]],
  blue: [[124, 251, 255], [0, 72, 255]],
  green: [[133, 255, 124], [0, 137, 2]],
  grey: [[196, 196, 208], [92, 92, 112]],
};
function faceArt(w, h, top, bottom) {
  const big = w > 100;
  const key = ["face", w, h, top.map(Math.round).join(","), bottom.map(Math.round).join(",")].join("|");
  const M = 22;
  return genArt(key, (w + 2 * M) * 2, (h + 2 * M) * 2, (g) => {
    g.scale(2, 2); g.translate(M, M);
    // Glow: the "Blur" layer (radial light -> colour, layer blur 10) peeking out around the face
    g.filter = "blur(9px)";
    const rg = g.createRadialGradient(w / 2, h * 0.7, 2, w / 2, h * 0.7, w * 0.6);
    rg.addColorStop(0, rgba(lighten(top, 0.2))); rg.addColorStop(1, rgba(bottom));
    rrg(g, 0, 0, w, h, 4); g.fillStyle = rg; g.fill();
    g.filter = "none";
    // OuterLine: 2.5 px black, outside
    rrg(g, -2.5, -2.5, w + 5, h + 5, 6.5); g.fillStyle = "#000"; g.fill();
    // Main + overlays
    const m = canvasOf(w * 2, h * 2), q = m.getContext("2d");
    q.scale(2, 2);
    rrg(q, 0, 0, w, h, 4);
    const lg = q.createLinearGradient(0, 0, 0, h); lg.addColorStop(0, rgba(top)); lg.addColorStop(1, rgba(bottom));
    q.fillStyle = lg; q.fill();
    q.globalCompositeOperation = "overlay";
    q.drawImage(IMG[big ? "v2_inner120" : "v2_inner80"], -1, -1, w + 2, h + 2);
    q.drawImage(IMG[big ? "v2_shine120" : "v2_shine80"], -1, -1, w + 2, h + 2);
    q.globalCompositeOperation = "destination-in";
    rrg(q, 0, 0, w, h, 4); q.fillStyle = "#000"; q.fill();
    g.drawImage(m, 0, 0, w, h);
  });
}
function face(x, y, w, h, top, bottom) {
  const M = 22;
  ctx.drawImage(faceArt(w, h, top, bottom), x - M, y - M, w + 2 * M, h + 2 * M);
}
// a CloseBtn: red face + the Figma X glyph
function closeBtn(B, P) {
  around(B.x + B.w / 2, B.y + B.h / 2, P.s, P.r || 0, P.a, () => {
    face(B.x, B.y, B.w, B.h, ...FACES.red);
    img("v2_x", B.x + B.w / 2 - 25, B.y + B.h / 2 - 25, 50, 50);
  });
}
// the dark Figma plate (Rectangle 9764: black, 85-90 %, corner 20)
function plate(x, y, w, h, a = 0.9) { rr(x, y, w, h, 20); ctx.fillStyle = `rgba(0,0,0,${a})`; ctx.fill(); }

// ---------------------------------------------------------------------------------------------- the slot grid
function slotCard(x, y, a = 1) {
  // Rectangle 4: clear -> black gradient, 3 px inside stroke grey (clear at the top -> solid), corner 10
  ctx.save(); ctx.globalAlpha *= a;
  rr(x, y, 100, 100, 10);
  ctx.fillStyle = vgrad(y, y + 100, [[0, BLACK, 0], [1, BLACK, 1]]); ctx.fill();
  rr(x + 1.5, y + 1.5, 97, 97, 8.5);
  ctx.lineWidth = 3; ctx.strokeStyle = vgrad(y, y + 100, [[0, [110, 110, 110], 0], [1, [110, 110, 110], 1]]); ctx.stroke();
  ctx.restore();
}
function ownedNow(st, id) {
  const inv = st.inv, it = inv.items.find((x) => x.id === id), ch = inv.counts[id];
  if (!it) return 0;
  return ch && st.T >= ch.t ? ch.to : (ch ? ch.from : it.count);
}
function visibleItems(st) {
  // a crate opened down to 0 dries out of the grid; the rest close the gap
  return st.inv.items.filter((it) => { const ch = st.inv.counts[it.id]; return !(ch && ch.to <= 0 && st.T >= ch.t + 0.7); });
}
function drawSlot(st, it, b, land) {
  const inv = st.inv, T = st.T;
  const key = "slot:" + it.id;
  const h = hoverAmount(inv.hovers, key, T) + hoverAmount(inv.selects, key, T);
  const hFrom = (inv.hovers.filter((x) => x.path === key && x.from <= T).pop() || { from: T }).from;
  const pr = lastEvent(inv.presses, key, T);
  const ch = inv.counts[it.id];
  // gone (opened down to 0): dry out
  let goneA = 1, goneS = 1;
  if (ch && ch.to <= 0 && T >= ch.t) { const d = Kit.dry(FAST(T - ch.t) * 0.5); goneA = d.a; goneS = d.s; }
  // slots after a removed one slide left to close the gap (index changes are handled by the caller's slide)
  const l = land(0.14 + 0.035 * (b.col + b.row), Kit.Presets.Dot, (b.col + b.row) % 2 ? -1 : 1);
  const s = l.s * goneS * (1 + 0.06 * Math.min(1, h)) * (pr ? pressFast(T - pr.t) : 1);
  const lift = -6 * Math.min(1, h);
  const cx = b.x + 50, cy = b.y + 62;
  for (const bu of inv.bursts) if (bu.at === key) drawBurst(T, bu);
  around(cx, cy + lift, s, l.r, l.a * goneA, () => {
    ctx.save(); ctx.translate(0, lift);
    // hover outline (the gamepad-select look: yellow ring)
    if (h > 0.02) { rr(b.x - 5, b.y + 7, 110, 110, 14); ctx.lineWidth = 4; ctx.strokeStyle = rgba(YELLOW, 0.95 * Math.min(1, h)); ctx.stroke(); }
    slotCard(b.x, b.y + 12);
    // icon (bobs while hovered)
    const bob = h > 0 ? Math.sin((T - hFrom) * Math.PI * 2 * 1.1) * 4 * Math.min(1, h) : 0;
    const tilt = h > 0 ? Math.sin((T - hFrom) * Math.PI * 2 * 0.8) * 4 * Math.min(1, h) : 0;
    const punch = ch && T >= ch.t && ch.to > 0 ? Kit.punch(FAST(T - ch.t) * 0.5, 1.25) - 1 : 0;
    around(b.x + 50, b.y + 61 - bob, 1 + 0.05 * Math.min(1, h) + punch, tilt, 1, () => imgFit(iconFor(it), b.x + 2, b.y + 30 - bob, 96, 63));
    // name (left, black outline) and count (top right, right-aligned)
    text(labelOf(it), b.x + 6, b.y + 83.5, 96, 23.1, { maxEm: 19.1, align: "left", stroke: 2, color: h > 0.5 ? YELLOW : WHITE });
    const have = ownedNow(st, it.id);
    const cs = land(0.3 + 0.035 * (b.col + b.row), Kit.Presets.Stamp, 1);
    const cp = ch && T >= ch.t ? Kit.punch(FAST(T - ch.t) * 0.5, 1.35) : 1;
    around(b.x + 101, b.y + 12, cs.s * cp, cs.r, cs.a, () => text("x" + Math.max(have, 0), b.x + 65, b.y + 0.5, 48, 23.1, { maxEm: 19.1, align: "right", stroke: 2 }));
    // NEW sticker (cleared once you've looked at it), or a running boost's timer
    const boost = inv.boosts[it.id];
    if (boost && T >= boost.at) {
      const left = Math.max(0, boost.secs - (T - boost.at));
      const tl = Kit.land(FAST(T - boost.at) * 0.5, Kit.Presets.Stamp, 1);
      const label = Math.floor(left / 60) + ":" + String(Math.floor(left % 60)).padStart(2, "0");
      around(b.x + 34, b.y + 27, tl.s, tl.r, tl.a, () => {
        rr(b.x + 2, b.y + 16, 64, 22, 11); ctx.fillStyle = rgba(OUTLINE); ctx.fill();
        rr(b.x + 4, b.y + 18, 60, 18, 9); ctx.fillStyle = vgrad(b.y + 18, b.y + 36, [[0, [226, 255, 128]], [1, [96, 190, 12]]]); ctx.fill();
        text(label, b.x + 4, b.y + 18, 60, 18, { em: 14, stroke: 1.5 });
      });
    } else if (it.isNew && !(inv.seen[it.id] !== undefined && T >= inv.seen[it.id])) {
      const nl = land(0.42 + 0.035 * (b.col + b.row), Kit.Presets.Dot, 1);
      const wob = wobble((T % 3) - 0.05, 9, 2.4, 3);
      // inside the card's top-left corner, so it never reads as the neighbour's
      around(b.x + 27, b.y + 27, nl.s, -12 + wob, nl.a, () => {
        rr(b.x + 2, b.y + 16, 50, 22, 11); ctx.fillStyle = rgba(OUTLINE); ctx.fill();
        rr(b.x + 4, b.y + 18, 46, 18, 9); ctx.fillStyle = vgrad(b.y + 18, b.y + 36, [[0, [255, 110, 120]], [1, [226, 24, 52]]]); ctx.fill();
        text("NEW", b.x + 4, b.y + 18, 46, 18, { em: 14, stroke: 1.5 });
      });
    }
    ctx.restore();
  });
}
function drawEmptySlot(i, land) {
  const b = slotBox(i);
  const l = land(0.14 + 0.035 * (b.col + b.row), Kit.Presets.Dot, 1);
  if (l.a <= 0) return;
  around(b.x + 50, b.y + 62, l.s, 0, l.a * 0.55, () => slotCard(b.x, b.y + 12));
}

// ---------------------------------------------------------------------------------------------- the screen
function drawInventory(st) {
  const inv = st.inv, T = st.T;
  if (!inv.shown) return;
  const E = inv.enterAt;
  const land = (delay, preset, sign = 1, from) => (E === null ? { s: 1, r: 0, a: 1 } : Kit.land(T - E - delay, preset, sign, from));
  const exitA = inv.exitAt === null ? 1 : 1 - clamp((T - inv.exitAt) / 0.22, 0, 1);
  const exitS = inv.exitAt === null ? 1 : 1 - 0.08 * clamp((T - inv.exitAt) / 0.22, 0, 1);
  if (exitA <= 0) return;
  ctx.save(); ctx.globalAlpha *= exitA;
  if (!PHONE) drawBackdrop(1);
  around(960, 540, exitS, 0, 1, () => around(PHONE ? PHONE_GRID.cx : 960, PHONE ? PHONE_GRID.cy : 540, PHONE ? PHONE_GRID.s : 1, 0, 1, () => {
    // ---- heading (plate settles, crate splats in, title + description stamp)
    const hp = land(0, Kit.Presets.Panel, 1);
    pose(HEAD.x + HEAD.w / 2, HEAD.y + HEAD.h / 2, hp, () => {
      plate(HEAD.x, HEAD.y, HEAD.w, HEAD.h, 0.85);
      const ip = land(0.08, Kit.Presets.Splat, -1);
      pose(HEAD.x + 67.5, HEAD.y + 77.4, ip, () => img("v2_head_icon", HEAD.x, HEAD.y + 22.2, 135, 110.4));
      const tp = land(0.16, Kit.Presets.Stamp, 1);
      pose(HEAD.x + 200, HEAD.y + 30.3, tp, () => text("Inventory", HEAD.x + 134, HEAD.y + 1.4, 420, 57.8, { align: "left", maxEm: 47.8 }));
      const dp = land(0.24, Kit.Presets.Stamp, -1);
      pose(HEAD.x + 401, HEAD.y + 102, dp, () => {
        const em = 25 * 0.955;
        const lines = ["Extra cases, consumables, cosmetics, and", "etc are stored here to be redeem"];
        lines.forEach((ln, k) => text(ln, HEAD.x + 149, HEAD.y + 71 + k * 30.2, 504, 30.2, { em, color: [133, 133, 133] }));
      });
    });
    // ---- the big close (BACK)
    const cl = land(0.2, Kit.Presets.Stamp, -1);
    const ch = hoverAmount(inv.hovers, "back", T), cpr = lastEvent(inv.presses, "back", T);
    closeBtn(CLOSE_MAIN, { s: cl.s * (1 + 0.06 * ch) * (cpr ? pressFast(T - cpr.t) : 1), r: cl.r, a: cl.a });
    // ---- slots (a crate opened down to 0 dries out, then the slots after it slide left)
    const items = visibleItems(st);
    for (let i = items.length; i < GRID.cols * GRID.rows; i++) drawEmptySlot(i, land);
    for (const it of inv.items) {
      const ch2 = inv.counts[it.id];
      if (ch2 && ch2.to <= 0 && T >= ch2.t + 0.7) continue;
      drawSlot(st, it, slotPos(st, it.id), land);
    }
  }));
  ctx.restore();
}

// ---------------------------------------------------------------------------------------------- the pop-up card
function modalPose(st) {
  const m = st.inv.modal, T = st.T;
  if (!m) return null;
  const age = T - m.at;
  const u = outCubic(clamp(age / 0.3, 0, 1));
  const l = Kit.land(age * 2, Kit.Presets.Panel, 1, 0.55);
  let s = l.s, a = l.a, cx = lerp(m.from.x, CARD_C.x, u), cy = lerp(m.from.y, CARD_C.y, u);
  if (m.closeAt !== null && T >= m.closeAt) { const d = Kit.dry((T - m.closeAt) * 1.8); s *= d.s; a *= d.a; }
  return { s, a, cx, cy, r: l.r };
}
function drawModal(st) {
  const inv = st.inv, T = st.T, m = inv.modal;
  if (!m || !inv.shown) return;
  const P = modalPose(st);
  if (!P || P.a <= 0) return;
  // the backpack dims behind it (RIVALS)
  const dimA = 0.55 * clamp((T - m.at) / 0.2, 0, 1) * (m.closeAt !== null && T >= m.closeAt ? 1 - clamp((T - m.closeAt) / 0.2, 0, 1) : 1);
  MODAL_DIM = dimA; // (phone mock: the dim covers the whole phone screen, not just the 16:9 Board)
  if (!PHONE) { ctx.fillStyle = `rgba(4,3,12,${dimA})`; ctx.fillRect(0, 0, W, H); }
  const it = inv.items.find((x) => x.id === m.id);
  const sh = m.shakeAt !== undefined ? wobble(T - m.shakeAt, 10, 9, 7) : 0;
  const ps = PHONE ? PHONE_CARD.s : 1;
  // on a phone the card grows from the (scaled) slot
  const fx = PHONE ? lerp(PHONE_GRID.cx + (m.from.x - PHONE_GRID.cx) * PHONE_GRID.s, CARD_C.x, outCubic(clamp((T - m.at) / 0.3, 0, 1))) : P.cx;
  const fy = PHONE ? lerp(PHONE_GRID.cy + (m.from.y - PHONE_GRID.cy) * PHONE_GRID.s, CARD_C.y, outCubic(clamp((T - m.at) / 0.3, 0, 1))) : P.cy;
  around(fx + sh, fy, P.s * ps, P.r, P.a, () => {
    ctx.save();
    ctx.translate(fx - CARD_C.x, fy - CARD_C.y);
    plate(CARD.x, CARD.y, CARD.w, CARD.h, 0.92);
    // views slide on the live kill-feed spring: the old one out to the left, the new one in from the right
    const age = T - m.viewAt;
    ctx.save(); rr(CARD.x, CARD.y, CARD.w, CARD.h, 20); ctx.clip();
    if (m.prevView && age < 0) {
      // the press has landed but the swap hasn't started yet: the old view stays put
      drawView(st, m.prevView, it, m.prevAt, true);
    } else {
      if (m.prevView && age < 0.6) {
        ctx.save(); ctx.translate(springX(age, 0, -CARD.w * (m.back ? -1 : 1)), 0); drawView(st, m.prevView, it, m.prevAt, true); ctx.restore();
      }
      ctx.save(); ctx.translate(m.prevView ? springX(age, CARD.w * (m.back ? -1 : 1), 0) : 0, 0); drawView(st, m.view, it, m.viewAt, false); ctx.restore();
    }
    ctx.restore();
    // the card's own ✖
    const ch = hoverAmount(inv.hovers, "close", T), cpr = lastEvent(inv.presses, "close", T);
    const cl = Kit.land((T - m.at) * 2 - 0.12, Kit.Presets.Stamp, -1);
    closeBtn(CARD_CLOSE, { s: cl.s * (1 + 0.06 * ch) * (cpr ? pressFast(T - cpr.t) : 1), r: cl.r, a: cl.a });
    ctx.restore();
  });
}
function drawView(st, view, it, at, leaving) {
  if (view === "card") drawCardView(st, it, at);
  else if (view === "odds") drawOddsView(st, it, at, leaving);
  else if (view === "details") drawDetailsView(st, it, at);
}
function drawCardView(st, it, at) {
  const inv = st.inv, T = st.T, m = inv.modal;
  const k = (d, preset, sign = 1) => Kit.land((T - at) * 2 - d, preset, sign);
  const tl = k(0.04, Kit.Presets.Stamp, 1);
  pose(CARD_C.x, CARD.y + 30.3, tl, () => text(it.name, CARD.x + 120, CARD.y + 1.4, 330, 57.8, { maxEm: 47.8 }));
  // showcase: the item, bobbing gently; it leaps out when a Use is pressed
  const sp = k(0.1, Kit.Presets.Splat, -1);
  let dy = Math.sin((T - at) * 2.2) * 5, ds = 1, da = 1;
  if (m.throwAt !== null && T >= m.throwAt) {
    const u = T - m.throwAt;
    if (u < 0.12) { ds = 1 - 0.18 * (u / 0.12); dy += 10 * (u / 0.12); }
    else { const v = clamp((u - 0.12) / 0.4, 0, 1); dy -= 360 * outCubic(v); ds = 0.82 + 0.5 * v; da = 1 - v; }
  }
  const usedS = m.usedAt !== null && T >= m.usedAt ? Kit.punch(FAST(T - m.usedAt) * 0.5, 1.25) : 1;
  pose(CARD_C.x, CARD.y + 199.5 + dy, { s: sp.s * ds * usedS, r: sp.r, a: sp.a * da }, () => imgFit(iconFor(it), CARD.x + 175, CARD.y + 116 + dy, 250, 167));
  // count
  const have = ownedNow(st, it.id);
  const cs = k(0.18, Kit.Presets.Stamp, 1);
  const cp = inv.counts[it.id] && T >= inv.counts[it.id].t ? Kit.punch(FAST(T - inv.counts[it.id].t) * 0.5, 1.35) : 1;
  pose(CARD.x + 428, CARD.y + 116, { s: cs.s * cp, r: cs.r, a: cs.a }, () => text("x" + have, CARD.x + 400, CARD.y + 90, 100, 52, { align: "left", maxEm: 43, stroke: 2 }));
  // ACTIVE! stamp (a consumable just used)
  if (m.usedAt !== null && T >= m.usedAt + 0.05) {
    const sl = Kit.land(FAST(T - m.usedAt - 0.05) * 0.5, Kit.Presets.Stamp, 1);
    pose(CARD_C.x, CARD.y + 200, { s: sl.s, r: -10 + sl.r, a: sl.a }, () => {
      rr(CARD_C.x - 140, CARD.y + 168, 280, 66, 33); ctx.fillStyle = rgba(OUTLINE); ctx.fill();
      rr(CARD_C.x - 134, CARD.y + 174, 268, 54, 27); ctx.fillStyle = vgrad(CARD.y + 174, CARD.y + 228, [[0, [226, 255, 128]], [1, [96, 190, 12]]]); ctx.fill();
      text(it.id === "QuestReroll" ? "REROLLED!" : "ACTIVE!", CARD_C.x - 130, CARD.y + 174, 260, 54, { em: 40, stroke: 3.5 });
    });
  }
  // the buttons: Contents / VIEW, then Use ×1 / ×5 / ×max (stamped in left to right)
  const btns = cardButtons(it, m.btnHave !== undefined ? m.btnHave : have);
  btns.forEach((B, i) => drawCardButton(st, B, at, 0.22 + 0.06 * i));
}
function drawCardButton(st, B, at, delay) {
  const inv = st.inv, T = st.T, m = inv.modal;
  const l = Kit.land((T - at) * 2 - delay, Kit.Presets.Stamp, B.kind === "use" && B.n === 5 ? -1 : 1);
  const h = hoverAmount(inv.hovers, "btn:" + B.key, T), pr = lastEvent(inv.presses, "btn:" + B.key, T);
  const busy = m.busy && B.kind === "use";
  const s = l.s * (1 + 0.06 * h) * (pr ? pressFast(T - pr.t) : 1);
  for (const bu of inv.bursts) if (bu.at === "btn:" + B.key) drawBurst(T, bu);
  around(B.x + B.w / 2, B.y + B.h / 2, s, l.r, l.a, () => {
    const y = B.y - 3 * h;
    const [top, bottom] = busy ? FACES.grey : B.kind === "contents" ? FACES.blue : FACES.green;
    face(B.x, y, B.w, B.h, top, bottom);
    const small = B.kind === "contents" ? (inv.modal && inv.items.find((x) => x.id === inv.modal.id).kind === "Crate" ? "Contents" : "Details") : "Use";
    const big = B.kind === "contents" ? "View" : "x" + B.n;
    text(small, B.x + 10, y + 0.5, B.w - 20, 17.3, { em: 15 * 0.955, color: [97, 97, 97] });
    text(big, B.x + 10, y + 15.6, B.w - 20, 34.7, { em: 30 * 0.955, color: h > 0.4 ? YELLOW : WHITE });
  });
}

// ---------------------------------------------------------------------------------------------- Your Odds
function oddsRows(id) {
  const c = CRATES[id];
  const list = skinsOf(id);
  const rows = [];
  for (const tier of ["Legendary", "Epic", "Rare", "Uncommon", "Common"]) {
    const ti = ["Common", "Uncommon", "Rare", "Epic", "Legendary"].indexOf(tier);
    const skins = list.filter((s) => s.rarity === tier);
    for (const s of skins) rows.push({ tier, skin: s, pct: c.odds[ti] / skins.length });
  }
  return rows;
}
const OWNED_DEMO = new Set(["Bamboo", "Lotus", "Rice Paper", "Chalk", "Primer Grey"]);
const GUN_NAMES = { InkAK: "Ink AK", InkBurstRifle: "Ink Burst Rifle", InkShotgun: "Ink Shotgun", InkSniper: "Ink Sniper", InkPistol: "Ink Pistol", InkRPG: "Ink RPG" };
function drawOddsView(st, it, at, leaving) {
  const inv = st.inv, T = st.T, m = inv.modal;
  const k = (d, preset, sign = 1) => Kit.land((T - at) * 2 - d, preset, sign);
  const tl = k(0.04, Kit.Presets.Stamp, 1);
  pose(CARD.x + 160, CARD.y + 30.3, tl, () => text("Your Odds", CARD.x + 25, CARD.y + 1.4, 473.6, 57.8, { align: "left", maxEm: 47.8 }));
  const rows = oddsRows(it.id);
  const contentH = rows.length * ROW_P + 70;
  let scroll = 0;
  if (m.scroll) { const u = clamp((T - m.scroll.at) / m.scroll.dur, 0, 1); scroll = lerp(m.scroll.from, m.scroll.to, inOutSine(u)); }
  ctx.save(); ctx.beginPath(); ctx.rect(LIST.x - 4, LIST.y, LIST.w + 8, LIST.h); ctx.clip();
  rows.forEach((r, i) => {
    const y = LIST.y + i * ROW_P - scroll;
    if (y > LIST.y + LIST.h || y + ROW_H < LIST.y) return;
    const l = Kit.land((T - at) * 2 - 0.1 - 0.04 * Math.min(i, 6), Kit.Presets.Dot, i % 2 ? -1 : 1);
    pose(LIST.x + 269, y + 27.5, { s: l.s, r: 0, a: l.a }, () => drawOddsRow(st, r, LIST.x, y));
  });
  // fine print (bottom of the list, as in RIVALS): odds disclosure for paid random items
  const fy = LIST.y + rows.length * ROW_P - scroll + 6;
  const lines = wrapLines("A crate rolls a rarity first, then one skin of that rarity. A skin you already own pays " + fmt(CRATE_LOOK[it.id].value / 2) + " coins instead. Odds are the same for everyone.", 12.5, 520);
  lines.forEach((ln, i) => text(ln, LIST.x, fy + i * 17, 530, 17, { em: 12.5, align: "left", color: [120, 120, 130] }));
  ctx.restore();
  // scrollbar (the Figma white pill as the thumb)
  const thumbH = Math.max(40, LIST.h * LIST.h / contentH);
  const maxScroll = contentH - LIST.h;
  const ty = LIST.y + 6 + (LIST.h - 12 - thumbH) * clamp(scroll / maxScroll, 0, 1);
  rr(LIST.x + 548, LIST.y + 6, 15, LIST.h - 12, 7.5); ctx.fillStyle = "rgba(255,255,255,0.08)"; ctx.fill();
  rr(LIST.x + 548, ty, 15, thumbH, 7.5); ctx.fillStyle = "#fff"; ctx.fill();
}
function drawOddsRow(st, r, x, y) {
  const inv = st.inv, T = st.T;
  const R = RARITY[r.tier], col = hex(R.color);
  const key = "row:" + r.skin.name, h = hoverAmount(inv.hovers, key, T);
  // Plate: grey 74 on the right, fading out to the left (Figma Rectangle 9765)
  rr(x, y, 538, ROW_H, 5);
  const g = ctx.createLinearGradient(x + 538, 0, x, 0); g.addColorStop(0, `rgba(${h > 0.3 ? "96,96,104" : "74,74,74"},1)`); g.addColorStop(1, "rgba(176,176,176,0)");
  ctx.fillStyle = g; ctx.fill();
  // Thumb: the small button face in the skin's rarity colour + the skinned gun
  face(x + 18, y + 6, 80, 43, lighten(col, 0.35), darken(col, 0.35));
  imgFit(gunIcon(r.skin), x + 22, y + 9, 72, 37);
  // Info: highlight glow, name (rarity gradient, black outline), description, chance
  // the Figma "Highlight": a soft glow behind the name, in the skin's rarity colour
  const glow = genArt("glow|" + R.color, 140, 70, (g) => { g.filter = "blur(9px)"; g.fillStyle = R.color; g.fillRect(36, 30, 68, 9); });
  img(glow, x + 114 + 33 - 70, y + 6 + 11.5 - 35, 140, 70, 0.85);
  const light = lighten(col, 0.45);
  text(r.skin.name, x + 114, y + 6.6, 300, 23.1, { maxEm: 19.1, align: "left", stroke: 2, strokeColor: BLACK, gradient: [[0, light], [0.5, col], [1, light]] });
  const owned = OWNED_DEMO.has(r.skin.name);
  const gun = GUN_NAMES[r.skin.gun] || r.skin.gun;
  const res = text(`${r.tier} Skin for ${gun}`, x + 114, y + 31.6, 300, 23.1, { maxEm: 19.1, align: "left", color: [159, 159, 159] });
  if (owned) {
    const ox = x + 114 + textWidth(r.skin.name, 19.1) + 10;
    rr(ox, y + 9, 64, 18, 9); ctx.fillStyle = rgba(darken(GREEN_OK, 0.45)); ctx.fill();
    text("OWNED", ox, y + 9, 64, 18, { em: 12.5, color: GREEN_OK });
  }
  text(r.pct.toFixed(2) + "%", x + 337, y + 6.8, 200, 40.4, { maxEm: 33.4, align: "right" });
}

// ---------------------------------------------------------------------------------------------- consumable details
function drawDetailsView(st, it, at) {
  const inv = st.inv, T = st.T;
  const k = (d, preset, sign = 1) => Kit.land((T - at) * 2 - d, preset, sign);
  const tl = k(0.04, Kit.Presets.Stamp, 1);
  pose(CARD.x + 160, CARD.y + 30.3, tl, () => text("What it does", CARD.x + 25, CARD.y + 1.4, 420, 57.8, { align: "left", maxEm: 47.8 }));
  const dl = k(0.12, Kit.Presets.Stamp, -1);
  pose(CARD_C.x, CARD.y + 150, dl, () => {
    const lines = wrapLines(it.desc, 27, 540);
    lines.forEach((ln, i) => text(ln, CARD.x + 30, CARD.y + 92 + i * 36, 540, 36, { em: 27, align: "left", color: [225, 225, 232] }));
  });
  if (it.mins) {
    const boost = inv.boosts[it.id];
    const left = boost && T >= boost.at ? Math.max(0, boost.secs - (T - boost.at)) : 0;
    const bl = k(0.2, Kit.Presets.Stamp, 1);
    pose(CARD_C.x, CARD.y + 300, bl, () => {
      rr(CARD.x + 30, CARD.y + 275, 540, 50, 25); ctx.fillStyle = "rgba(255,255,255,0.08)"; ctx.fill();
      if (left > 0) {
        rr(CARD.x + 30, CARD.y + 275, 540 * clamp(left / (it.mins * 60 * 2), 0.08, 1), 50, 25);
        ctx.fillStyle = vgrad(CARD.y + 275, CARD.y + 325, [[0, [226, 255, 128]], [1, [96, 190, 12]]]); ctx.fill();
      }
      const label = left > 0 ? `ACTIVE · ${Math.floor(left / 60)}:${String(Math.floor(left % 60)).padStart(2, "0")} LEFT` : `LASTS ${it.mins}:00 · NOT ACTIVE`;
      text(label, CARD.x + 30, CARD.y + 275, 540, 50, { em: 26, stroke: left > 0 ? 2.5 : 0, color: left > 0 ? WHITE : [180, 180, 190] });
    });
  }
}
