// TASKS preview UI · round 3 (2026-11-18): your rebuilt TASKS frame, every text in Luckiest Guy.
// TS.build(parent, { mode, W, H, figma, closed, sel, scroll, data }) draws the Figma frame "Teleporting" 2226:2698
// (Splatoon UI › NewInkShot 2214:918) the way Roblox will draw it: the frame's shapes as SVG polygons in the frame's own
// coordinates and colours (unchanged since the 11-16 board: every card, banner and button lands on its Figma box), the
// frame's own 2× pictures for the stopwatches and the placeholder crystal / XP book (art/figma2x, exported 11-18), the
// square overlay and the banner stripes, and live text in Roblox's own Luckiest Guy file at your frame's sizes (it measures
// the same in Roblox as in Figma, so Roblox TextSize = the Figma size, rounded). Each text keeps its own case: Luckiest Guy
// draws lowercase as small capitals ("Get 15 wins"). Board layouts (pc / console / ultrawide / tablet) are the frame
// position for position; the phone re-flows the list, the task card and the X (PLAN §6). Every motion of PLAN §5 is a
// method on the returned ui that schedules itself with K.at; effects sit behind switches named after their Roblox switches.
// Round 2 (the ★ picks in FredokaOne, 11-17) is tasksscreen_v2_picks_fredoka.js (record_v2_picks_fredoka.html).
(() => {
  const TS = (window.TS = {});
  const ART = "art/";
  // the frame was drawn from a 2000 x 1301 capture (game view y 161..1212): board px = this mapping of capture px
  const MX = (x) => x * 0.96, MY = (y) => (y - 161) * 1010 / 1051 + 35;
  const M = (x, y) => [MX(x), MY(y)];
  const TOP = (yb) => MY(yb - 10.5) + 0.3;          // a card's frame top (board px): 369.24 / 656.58 / 839.17 in your frame
  const ROW = (y) => MY(y) + 0.31;                  // a timer / header row's top (board px): 301.5 / 545.6 / 593.63 / 776.22
  const C = (TS.C = { blue0: "#35b1fa", blue1: "#2396ee", navy: "#134b7c", navyShadow: "rgba(11,46,77,.6)",
    frame0: "#c3c3c0", frame1: "#959796", body: "#fefefe", task: "#5c5c5c", count: "#8a8a8a", track: "#5a5a5a", track2: "#383838",
    fill0: "#7fe3f7", fill1: "#c4f6fc", yellow: "#f8d019", white: "#ffffff", gem0: "#f646ff", gem1: "#e23af2", xp0: "#4edfff", xp1: "#2fcdf5",
    amountStroke: "#262626", green: "#27c142", green0: "#52f066", green1: "#36d84f", greenStroke: "#16692a", red: "#f21b52", redFace: "#c21143",
    rim0: "#e6e6e6", rim1: "#bdbdbd", face0: "#cfcfcf", face1: "#b9b9b9", refreshStroke: "#8e8e8e", sure0: "#ffc04a", sure1: "#f2901e",
    sureStroke: "#8a4a06", warn: "#ffb23f", done: "#3bbf4f", greyText: "#a9a9a9", detailCount: "#9c9c9c", xpText: "#7ee6ff" });

  // ---------- switches (Roblox: attributes on TasksMotion) ----------
  TS.INK = { on: false };        // no ink on this screen (D13: your 11-17 WEAPONS removal, on every new menu since)
  TS.SHINE = { on: true };       // E5 the CardShine sweep over a newly selected card (UI.CardShine)
  TS.OVERLAY = { on: true };     // the frame's square overlay (Board Clip kept in your 11-18 frame); E3 = it sweeps in on open
  TS.WARN = { on: true };        // E7 a day timer under one hour turns orange
  TS.EDGES = { on: true };       // E8 the list's top / bottom edges fade while there is more to scroll
  TS.PASSLIST = { on: true };    // D12 ★ 11-18: the 19 season tiers are the list's last section (your frame has no PASS panel)
  // Off since your 11-18 frame (they are not in it; the 11-17 look = videos/v2_picks_fredoka + tasksscreen_v2_picks_fredoka.js):
  // the panels' 4 % grain (D26), the PASS panel (D12), the coins / gems counters (D14), the ×N reroll badge (D9).

  // ---------- data: what the rows show (code_map/CODE_MAP.md §2; the demo profile, in step with the new lobby's sample) ----------
  // weekly  = QuestService's 3 quests (slot 1 / 2 / 3 = Easy / Medium / Hard; paid the moment they finish: coins + the slot's item)
  // daily   = MissionsService's 6 dailies (250 coins + 10 gems + 50 PASS XP, paid on CLAIM)
  // special = SPECIAL (Daily3: 500 coins + 100 XP; Weekly3: 1,000 coins + 25 gems + 100 XP; CLAIM)
  // track   = the season's 19 tiers × 200 XP (tiers pay on CLAIM)
  // tiles (PLAN D6): coins (orange tile, the game's coin) · gems (your pink tile, the game's gem) · xp (your cyan tile + its XP
  //   book = PASS XP) · item (purple tile + the item's picture) · crystal / book = your frame's placeholders (the Figma check only)
  const DT = () => [{ k: "coins", n: 250 }, { k: "gems", n: 10 }];
  TS.ITEM = { XpBoost: { name: "2× XP Boost", art: "items/item_xp.png" }, CoinBoost: { name: "2× Coin Boost", art: "items/item_coin.png" },
    QuestReroll: { name: "Quest Reroll", art: "items/item_reroll.png" }, StreetPaint: { name: "Street Paint Crate", art: "items/item_street.png" },
    KoiCrate: { name: "Koi Crate", art: "items/portrait_koi.png" }, FreshInk: { name: "Fresh Ink title", art: null }, TidalWave: { name: "Tidal Wave title", art: null } };
  TS.TRACK = [[ "coins", 100 ], [ "gems", 5 ], [ "item", 1, "XpBoost" ], [ "coins", 150 ], [ "item", 1, "QuestReroll" ], [ "gems", 10 ], [ "coins", 200 ],
    [ "item", 1, "CoinBoost" ], [ "gems", 10 ], [ "title", 1, "FreshInk" ], [ "coins", 250 ], [ "item", 1, "StreetPaint" ], [ "coins", 300 ],
    [ "item", 1, "CoinBoost" ], [ "gems", 15 ], [ "title", 1, "TidalWave" ], [ "coins", 500 ], [ "gems", 25 ], [ "item", 1, "KoiCrate" ]];
  const tierName = (k, n, id) => k === "coins" ? `${K.fmt(n)} coins` : k === "gems" ? `${n} gems` : TS.ITEM[id].name;
  TS.DATA = () => ({
    weekLeft: 128 * 3600 + 22 * 60 + 46, dayLeft: 8 * 3600 + 22 * 60 + 47, rerolls: 2,
    pass: { tier: 4, tiers: 19, xp: 120, tierXp: 200, claimed: 2 },
    weekly: [
      { n: "Win 15 rounds", have: 6, need: 15, tiles: [{ k: "coins", n: 250 }, { k: "item", id: "XpBoost", n: 1 }] },
      { n: "Get 20 assists", have: 3, need: 20, tiles: [{ k: "coins", n: 500 }, { k: "item", id: "CoinBoost", n: 1 }] },
      { n: "Ink 6,000p of turf", have: 3100, need: 6000, tiles: [{ k: "coins", n: 1000 }, { k: "item", id: "QuestReroll", n: 1 }] },
    ],
    daily: [
      { n: "Splat 20 enemies", have: 12, need: 20, tiles: DT(), xp: 50 },
      { n: "Ink 1,000p of turf", have: 450, need: 1000, tiles: DT(), xp: 50 },
      { n: "Get 5 head-hit splats", have: 4, need: 5, tiles: DT(), xp: 50 },
      { n: "Bounce off a jump pad 10 times", have: 10, need: 10, tiles: DT(), xp: 50, state: "done" },
      { n: "Play 2 rounds", have: 2, need: 2, tiles: DT(), xp: 50, state: "claimed" },
      { n: "Use your special 5 times", have: 2, need: 5, tiles: DT(), xp: 50 },
    ],
    special: [
      { n: "Complete 3 daily challenges", have: 1, need: 3, tiles: [{ k: "coins", n: 500 }, { k: "xp", n: 100 }], xp: 100, per: "day", key: "Daily3" },
      { n: "Complete all 3 weekly quests", have: 0, need: 3, tiles: [{ k: "coins", n: 1000 }, { k: "gems", n: 25 }], xp: 100, per: "week", key: "Weekly3" },
    ],
    // the demo server's answers: SKIP TASK draws a quest of the same tier (the slot keeps its reward); Refresh redraws
    rerollTo: { n: "Win 3 Capture the Flag rounds", have: 0, need: 3 },
    refreshTo: [{ n: "Get 8 assists", have: 0, need: 8 }, { n: "Deal 2,500 damage", have: 0, need: 2500 }, { n: "Super Jump to a teammate 3 times", have: 0, need: 3 }],
  });
  // your frame exactly (the pixel check against the Figma export): one weekly card, the cut row at the top, two dailies + a
  // third timer, the placeholder tiles, the hover look on the first daily; every text at its own node's size and spacing
  // (fig = the node's exact numbers; the 3 Titan One leftovers are drawn in Luckiest Guy like their twins: PLAN D25)
  TS.FIGMA_DATA = () => ({ weekLeft: 128 * 3600 + 22 * 60 + 46, dayLeft: 8 * 3600 + 22 * 60 + 47, rerolls: 5, figma: true,
    weekly: [{ n: "Get 15 wins", title: "Win 15 Rounds", line: "Get 15 wins", have: 1, need: 15, tiles: [{ k: "crystal", n: 60 }, { k: "book", n: 100 }],
      fig: { task: { fs: 30.41, dBase: 37.75, ls: 1.15, x: 304.59 }, count: { fs: 21.33, dBase: 59.78, x: 310.94 },
        amt: [{ fs: 24.48, xfs: 17.63, x: 765.94, dBase: 88.37 }, { fs: 24.41, xfs: 17.57, x: 872.9, dBase: 88.37 }] } }],
    daily: [{ n: "Get 3 wins", have: 0, need: 3, tiles: [{ k: "crystal", n: 8 }, { k: "book", n: 50 }], hover: true,
        fig: { task: { fs: 31.63, dBase: 38.92, ls: 0.49 }, count: { fs: 22.38, dBase: 59.41, ls: -1.34 },
          amt: [{ fs: 28.44, xfs: 20.47, x: 763.52, dBase: 87.14 }, { fs: 25.17, xfs: 18.12, x: 872.49, dBase: 88.0 }] } },
      { n: "Get 30 kills", have: 0, need: 30, tiles: [{ k: "crystal", n: 8 }, { k: "book", n: 50 }],
        fig: { task: { fs: 31.23, dBase: 40.02 }, count: { fs: 22.38, dBase: 59.45 },
          amt: [{ fs: 28.44, xfs: 20.47, x: 763.52, dBase: 87.14 }, { fs: 25.17, xfs: 18.12, x: 872.49, dBase: 88.0 }] } },
      { timerOnly: true }],
    special: [] });
  // what a task pays, in words (the task card's line under the divider, PLAN D5)
  TS.pays = (q) => { const p = (q.tiles || []).map((t) => t.k === "coins" ? `+${K.fmt(t.n)} coins` : t.k === "gems" ? `+${K.fmt(t.n)} gems` : t.k === "xp" ? null : t.k === "item" || t.k === "title" ? `+${TS.ITEM[t.id].name}` : null).filter(Boolean);
    const xp = q.xp || ((q.tiles || []).find((t) => t.k === "xp") || {}).n; if (xp) p.push(`+${xp} PASS XP`); return p.join(" · "); };

  // ---------- DOM helpers ----------
  const h = (tag, cls, parent) => K.h(tag, cls, parent);
  const place = (e, x, y, w, ht) => { if (x != null) e.style.left = x + "px"; if (y != null) e.style.top = y + "px"; if (w != null) e.style.width = w + "px"; if (ht != null) e.style.height = ht + "px"; return e; };
  const div = (parent, cls, x, y, w, ht) => place(h("div", cls || "ts-abs", parent), x, y, w, ht);
  const img = (parent, file, x, y, w, ht, cls = "ts-img") => { const e = h("img", cls, parent); e.src = ART + file; return place(e, x, y, w, ht); };
  const bump = (q) => Math.sin(Math.PI * K.clamp(q));
  let uid = 0;
  // one animated thing: alpha, offset, scale, hover / press / pop / shake around its transform origin
  function node(el, o = {}) {
    const n = { el, a: K.val(o.a != null ? o.a : 1), dx: K.val(0), dy: K.val(0), s: K.val(o.s != null ? o.s : 1), sy: K.val(1),
      hov: K.val(0), press: K.val(0), pop: K.val(0), shake: K.val(0), grow: o.grow != null ? o.grow : 0.05, pk: o.pk || 0.06, popK: o.popK || 0.1 };
    if (o.origin) el.style.transformOrigin = o.origin;
    K.onRender(() => {
      const sc = n.s.v * (1 + n.grow * n.hov.v - n.pk * n.press.v + n.popK * bump(n.pop.v));
      const sh = 7 * Math.sin(n.shake.v * Math.PI * 6) * (1 - n.shake.v);
      el.style.opacity = n.a.v;
      el.style.transform = `translate(${n.dx.v + sh}px, ${n.dy.v}px) scale(${sc}, ${sc * n.sy.v})`;
    });
    n.tap = () => { n.press.to(1, 60, "inQuad"); n.press.to(0, 140, "outBack", 60); };
    n.popIt = (ms = 200) => { n.pop.set(0); n.pop.to(1, ms, "outQuad"); };
    n.deny = () => { n.shake.set(0); n.shake.to(1, 250, "linear"); };
    return n;
  }
  // a group whose transform origin is a board point (px inside its parent)
  const grp = (parent, ox, oy, o = {}) => { const e = div(parent, "ts-grp", 0, 0, 1, 1); e.style.transformOrigin = `${ox}px ${oy}px`; e.style.overflow = "visible"; return node(e, o); };

  // an SVG polygon in board px (pts), with a fill (colour or [top, bottom] / {h:[left,right]}) and an optional stroke
  function poly(parent, pts, fill, o = {}) {
    const pad = (o.sw || 0) + (o.pad || 0);
    const xs = pts.map((p) => p[0]), ys = pts.map((p) => p[1]);
    const x0 = Math.min(...xs) - pad, y0 = Math.min(...ys) - pad, w = Math.max(...xs) + pad - x0, ht = Math.max(...ys) + pad - y0;
    const e = div(parent, "ts-abs", x0, y0, w, ht), id = "tsg" + uid++;
    let defs = "", f = fill;
    if (Array.isArray(fill)) { defs = `<linearGradient id="${id}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${fill[0]}"/><stop offset="1" stop-color="${fill[1]}"/></linearGradient>`; f = `url(#${id})`; }
    else if (fill && fill.h) { defs = `<linearGradient id="${id}" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="${fill.h[0]}"/><stop offset="1" stop-color="${fill.h[1]}"/></linearGradient>`; f = `url(#${id})`; }
    const P = (q) => q.map(([x, y]) => `${(x - x0).toFixed(2)},${(y - y0).toFixed(2)}`).join(" ");
    e.innerHTML = `<svg class="ts-svg" width="${w.toFixed(2)}" height="${ht.toFixed(2)}"><defs>${defs}</defs><polygon points="${P(pts)}" fill="${f || "none"}"${o.stroke ? ` stroke="${o.stroke}" stroke-width="${o.sw}" stroke-linejoin="miter"` : ""}/></svg>`;
    if (o.shadow) e.style.filter = `drop-shadow(${o.shadow})`;
    const pg = e.querySelector("polygon");
    e.setPts = (q) => pg.setAttribute("points", P(q));      // move the polygon's points later (progress fills)
    e.box = { x0, y0, w, h: ht };
    return e;
  }
  const mapPts = (q) => q.map(([x, y]) => M(x, y));
  // your frame's own pictures (2× exports, art/figma2x), placed at their Figma render bounds (shadows baked in)
  // x / w / h board px; dy from the row's or card's top (ROW / TOP)
  const PIC = {
    stopwatch_timer: { f: "figma2x/stopwatch_timer.png", x: 184.66, dy: -2.0, w: 67.92, h: 72.95 },
    stopwatch_week: { f: "figma2x/stopwatch_timer.png", x: 184.14, dy: -2.03, w: 68.92, h: 74.06 },   // 2408:1816 is 1.5 % bigger
    stopwatch_card: { f: "figma2x/stopwatch_card.png", x: 189.61, dy: 22.59, w: 78.18, h: 84.24 },
    crystal: { f: "figma2x/crystal.png", x: 688.42, dy: 17.78, w: 52.08, h: 77.04 },
    book: { f: "figma2x/xp_book.png", x: 786.34, dy: 21.62, w: 71.28, h: 71.28 },
  };
  const pic = (parent, key, top, o = {}) => { const p = PIC[key]; return img(parent, p.f, p.x + (o.dx || 0), top + p.dy, p.w, p.h); };
  const CHECK_SVG = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 40 40"><path d="M6 21 L16 31 L34 9" fill="none" stroke="#3BBF4F" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/></svg>`;
  function svgIn(parent, svg, x0, y0, x1, y1, shadow) {
    const e = div(parent, "ts-abs", x0, y0, x1 - x0, y1 - y0);
    e.innerHTML = svg.replace("<svg ", `<svg class="ts-svg" width="${(x1 - x0).toFixed(2)}" height="${(y1 - y0).toFixed(2)}" `);
    if (shadow) e.style.filter = `drop-shadow(${shadow})`;
    return e;
  }

  // ---------- text: Luckiest Guy at your frame's text nodes (PLAN §3) ----------
  // Luckiest Guy's line box is exactly 1 em (hhea 1440 / −608 of 2048), so an auto-size Figma text's baseline sits at
  // y + (h − fs) / 2 + 0.703 fs. Roles carry each node's baseline: absolute (base) or from its row / card top (dBase).
  const LG = { asc: 1440 / 2048 };
  const F = (TS.F = {
    title:    { x: 149.22, base: 249.29, fs: 73.82, al: "l" },                 // TASKS 2408:2026 (letter spacing 0 since 11-18)
    weekTime: { x: 264.04, dBase: 48.98, fs: 38.18, al: "l" },                 // "5 DAYS 8 HOURS" 2408:1832 (row 301.5)
    time:     { x: 272.48, dBase: 47.77, fs: 44.76, al: "l" },                 // "8:22:47" 2408:1900 (row 593.63)
    task:     { x: 304.56, dBase: 38.92, fs: 31.0, al: "l", maxW: 360 },       // a card's task (your 30.41 / 31.63 / 31.23 → 31)
    count:    { x: 311.55, dBase: 59.42, fs: 22.38, al: "l" },                 // "0/3" 2408:1921
    amt1:     { x: 764.5, dBase: 88.0, fs: 25.17, xfs: 18.12, al: "r" },       // "x8" (right edge; the x at 72 %)
    amt2:     { x: 872.6, dBase: 88.0, fs: 25.17, xfs: 18.12, al: "r" },       // "x50"
    daily:    { x: 177.96, dBase: 25.05, fs: 44.6, al: "l" },                  // DAILY 2408:1877 (row 545.6)
    refresh:  { x: 400.72, dBase: 30.89, fs: 25.55, al: "c" },                 // "Refresh" 2408:1881
    headInfo: { x: 330, dBase: 25.05, fs: 38.18, al: "l" },                    // the PASS header's "TIER 4/19" (weekTime's style)
    dBanner:  { x: 1242.22, base: 641.61, fs: 53.25, al: "l" },               // WEEKLY 2408:2048
    dTime:    { x: 1751.22, base: 643.64, fs: 46.01, al: "r" },               // "128:22:46" 2408:2049 (right edge)
    dTitle:   { x: 1480.7, base: 738.43, fs: 58.46, al: "c", maxW: 513 },     // "Win 15 Rounds" 2408:2032 (its centre)
    dTask:    { x: 1490.65, base: 837.55, fs: 29.19, al: "c", maxW: 513 },    // "Get 15 wins" 2408:2034
    dCount:   { x: 1350.58, base: 876.7, fs: 23.99, al: "l" },                // "1/15" 2408:2035
    skip:     { x: 1502.22, base: 949.46, fs: 30.32, al: "c" },               // SKIP TASK 2408:2042
  });
  const at = (role, top, over) => { const r = Object.assign({}, role, over || {}); r.base = top + (over && over.dBase != null ? over.dBase : role.dBase); return r; };
  const mctx = document.createElement("canvas").getContext("2d");
  const inkOf = (s) => { mctx.font = '100px "LuckiestGuy"'; const m = mctx.measureText(s); return { a: m.actualBoundingBoxAscent / 100, d: m.actualBoundingBoxDescent / 100 }; };
  const capH = () => (capH.v = capH.v || inkOf("H").a);
  const ring16 = (w, c) => { const s = []; for (let i = 0; i < 16; i++) { const a = (i / 16) * Math.PI * 2; s.push(`${(Math.cos(a) * w).toFixed(2)}px ${(Math.sin(a) * w).toFixed(2)}px 0 ${c}`); } return s; };
  // a live text: sp = { x (left | centre | right anchor), base, fs, al, ls?, maxW?, xfs? }; o = { outline: [w, c], shadow, dy,
  // scale (touch bump: keeps the ink top), exact (Figma's fractional size + its letter spacing: the Figma check only) }.
  // Roblox: TextSize = round(fs), no letter spacing; maxW = TextScaled + UITextSizeConstraint MaxTextSize = that size.
  function ltext(parent, sp, s, color, o = {}) {
    const exact = !!(o.exact || sp.exact), sc = o.scale || 1;
    const fs0 = exact ? sp.fs : Math.round(sp.fs), fs = fs0 * sc, al = o.al || sp.al || "l", ax = o.x != null ? o.x : sp.x;
    const base = sp.base + (o.dy || 0) + (sc !== 1 ? capH() * (fs - fs0) : 0);
    const ls = exact && sp.ls ? sp.ls * sc : 0;
    const e = div(parent, "ts-txt"); const W = 1600;
    e.style.width = W + "px"; e.style.color = color;
    e.style.left = (al === "l" ? ax : al === "r" ? ax - W : ax - W / 2) + "px";
    e.style.textAlign = al === "l" ? "left" : al === "r" ? "right" : "center";
    if (ls) e.style.letterSpacing = ls.toFixed(2) + "px";
    const sh = []; if (o.outline) sh.push(...ring16(o.outline[0], o.outline[1])); if (o.shadow) sh.push(o.shadow);
    if (sh.length) e.style.textShadow = sh.join(",");
    let cur = fs;
    const set = (str) => {
      str = String(str);
      if (sp.xfs && /^x\d/.test(str)) e.innerHTML = `<span style="font-size:${(100 * sp.xfs / sp.fs).toFixed(1)}%">x</span>${str.slice(1)}`; else e.textContent = str;
      let f = fs;
      if (sp.maxW) { mctx.font = `${fs}px "LuckiestGuy"`; const w = mctx.measureText(str).width + ls * str.length; if (w > sp.maxW * sc) f = fs * sp.maxW * sc / w; }
      cur = f; e.style.fontSize = f + "px"; e.style.height = f + "px"; e.style.top = base - LG.asc * f + "px";
    };
    set(s); e.set = set;
    e.anchor = () => { mctx.font = `${cur}px "LuckiestGuy"`; const w = mctx.measureText(e.textContent).width; return [al === "l" ? ax + w / 2 : al === "r" ? ax - w / 2 : ax, base - cur * capH() / 2]; };
    e.style.transformOrigin = al === "l" ? "0 60%" : al === "r" ? "100% 60%" : "50% 60%";
    return e;
  }
  // a text whose ink is centred on a point (buttons the frame doesn't label: CLAIM, CLAIMED; the X)
  const inkCentre = (parent, s, cx, cy, fs, color, o = {}) => { const k = inkOf(s); return ltext(parent, { x: cx, base: cy + (k.a - k.d) * fs / 2, fs, al: o.al || "c", exact: true }, s, color, o); };
  const fmtHMS = (s) => { s = Math.max(0, Math.ceil(s - 1e-6)); const hh = Math.floor(s / 3600), mm = Math.floor((s % 3600) / 60), ss = s % 60; return `${hh}:${String(mm).padStart(2, "0")}:${String(ss).padStart(2, "0")}`; };
  const fmtDays = (s) => { s = Math.max(0, Math.ceil(s - 1e-6)); const d = Math.floor(s / 86400), hh = Math.floor((s % 86400) / 3600); return d > 0 ? `${d} DAY${d === 1 ? "" : "S"} ${hh} HOUR${hh === 1 ? "" : "S"}` : fmtHMS(s); };
  const fmtCount = (a, b) => `${K.fmt(a)}/${K.fmt(b)}`;
  TS.fmtHMS = fmtHMS; TS.fmtDays = fmtDays;

  // ---------- list layout (capture px, the frame's own rhythm) ----------
  // weekly: timer row 438, cards every 123 from 519; a divider 125.5 below a section's last card; a header 47.5 below it;
  // a daily row = its timer (+50) and its card (+76 below the timer), every 190; SPECIAL and PASS like DAILY, cards every 123
  function layoutList(D) {
    const it = [], sec = {};
    if (D.figma) it.push({ k: "cut" });
    sec.weekly = 438; it.push({ k: "weekTimer", y: 438 });
    D.weekly.forEach((q, i) => it.push({ k: "card", sec: "weekly", i, yb: 519 + 123 * i }));
    let lastYb = 519 + 123 * (D.weekly.length - 1);
    const head = (name, label) => { const dv = lastYb + 125.5; it.push({ k: "divider", y: dv }); const st = dv + 47.5; sec[name] = st; it.push({ k: "head", sec: name, label, y: st }); return st; };
    const dTop = head("daily", "DAILY");
    D.daily.forEach((q, i) => { const ty = dTop + 50 + 190 * i; it.push({ k: "timer", sec: "daily", i, y: ty }); if (!q.timerOnly) { it.push({ k: "card", sec: "daily", i, yb: ty + 76 }); lastYb = ty + 76; } });
    let end = dTop + 50 + 190 * D.daily.length;
    const block = (name, label, list) => { const st = head(name, label); list.forEach((q, i) => it.push({ k: "card", sec: name, i, yb: st + 76 + 123 * i })); lastYb = st + 76 + 123 * (list.length - 1); end = lastYb + 125; };
    if (D.special && D.special.length) block("special", "SPECIAL", D.special);
    if (D.track && D.track.length) block("track", "PASS", D.track);
    return { items: it, endY: end, sec };
  }

  // per-device group placements: { s, tx, ty } maps board px -> canvas px for each group
  function layout(mode, W, H) {
    if (mode === "phone") {
      // the list on the left at 0.6, the task card on the right at 0.8 (centred), the X top-right (PLAN §6); counts a step bigger
      const P = (s, ax, ay, x, y) => ({ s, tx: x - ax * s, ty: y - ay * s });
      const [lx, ly] = M(139, 302);
      return { phone: true, list: P(0.6, lx, ly, 44, 8), listBottom: (H - 10 - 8) / 0.6 + ly, detail: P(0.8, 1210, 579, 556, 92),
        close: P(0.62, MX(1828), MY(274), W - 18, 10), overlay: { s: Math.max(W / 1920, H / 1080), tx: 0, ty: 0 }, textScale: { count: 1.35, amount: 1.3, dCount: 1.25 }, touch: true, glyphs: false };
    }
    const safe = mode === "console" || mode === "tv" ? 0.92 : 1;
    const k = Math.min(W / 1920, H / 1080) * safe, ox = (W - 1920 * k) / 2, oy = (H - 1080 * k) / 2, B = { s: k, tx: ox, ty: oy };
    const big = mode === "tablet" ? { count: 1.2, amount: 1.15, dCount: 1.15 } : mode === "console" || mode === "tv" ? { count: 1.15, amount: 1.1, dCount: 1.1 } : {};
    const ks = Math.max(W / 1920, H / 1080), OV = { s: ks, tx: (W - 1920 * ks) / 2, ty: (H - 1080 * ks) / 2 };
    return { phone: false, list: B, detail: B, close: B, overlay: OV, listBottom: null, textScale: big, touch: mode === "tablet", glyphs: mode === "console" || mode === "tv" };
  }
  TS.layout = layout;

  // ---------- the screen ----------
  TS.build = (parent, opts = {}) => {
    const mode = opts.mode || "pc", W = opts.W || K.W, H = opts.H || K.H, L = layout(mode, W, H);
    const D = opts.data || (opts.figma ? TS.FIGMA_DATA() : TS.DATA());
    const EX = !!D.figma;                                    // the Figma check draws your sizes exactly
    const TSC = L.textScale || {};
    // the season's tiers as the list's last section (D12 ★ 11-18)
    if (!D.figma && TS.PASSLIST.on && D.pass && !D.track) {
      const PS = D.pass;
      D.track = TS.TRACK.map(([k, n, id], i) => { const tier = i + 1, cur = tier === PS.tier + 1;
        return { n: tierName(k, n, id), tier, tiles: [{ k, n, id }], have: cur ? PS.xp : 1, need: cur ? PS.tierXp : 1,
          countText: cur ? `TIER ${tier} · ${PS.xp}/${PS.tierXp} XP` : `TIER ${tier}`, state: tier <= PS.claimed ? "claimed" : tier <= PS.tier ? "done" : cur ? "open" : "locked", noBar: !cur && tier > PS.tier }; });
    }
    const root = div(parent, "ts-screen", 0, 0, W, H);
    const ui = { root, D, mode, L, cards: [], timers: [], heads: {}, sel: null, hover: null };
    const T0 = { t: 0 };                                     // the countdown's zero (demo seconds)
    const elapsed = () => K.t - T0.t;
    // --- the world behind ---
    const bgN = node(div(root, "ts-abs", 0, 0, W, H));
    if (opts.figma) { img(bgN.el, "figma1x/world.png", L.overlay.tx, L.overlay.ty, 1920 * L.overlay.s, 1080 * L.overlay.s); }
    else { img(bgN.el, mode === "phone" ? "lobby/lobby_blur_phone.jpg" : "lobby/lobby_blur.jpg", 0, 0, W, H, "ts-bg"); div(bgN.el, "ts-scrim", 0, 0); }
    // --- the square overlay (E3) ---
    const ovG = div(root, "ts-grp", L.overlay.tx, L.overlay.ty); ovG.style.transform = `scale(${L.overlay.s})`;
    const ovN = node(img(ovG, "overlay.png", 0, 0, 1920, 1080));
    if (!TS.OVERLAY.on) ovN.a.set(0);

    // ================= the TASKS panel =================
    const lg = div(root, "ts-grp"); lg.style.transform = `translate(${L.list.tx}px, ${L.list.ty}px) scale(${L.list.s})`;
    const listN = grp(lg, MX(155), MY(700));
    const panelBottom = L.listBottom != null ? L.listBottom : 977.07;
    div(listN.el, "ts-panel", 149.02, 226.54, 772.8, panelBottom - 226.54);   // Panel 2408:1806 (#303034 at 60 %)
    // the scroll area (the frame's List Mask 2408:1811) with a content layer that scrolls
    const clipTop = 290.92, clip = div(listN.el, "ts-clip", 149.02, clipTop, 772.8, panelBottom - clipTop);
    const content = div(clip, "ts-abs", -149.02, -clipTop);
    const scroll = K.val(0), sbarA = K.val(0);
    const lay = layoutList(D), contentEnd = MY(lay.endY), viewH = panelBottom - clipTop, maxScroll = Math.max(0, contentEnd - clipTop - viewH);
    ui.maxScroll = maxScroll; ui.sections = lay.sec;
    const sbar = div(listN.el, "ts-sbar", 149.02 + 772.8 - 12, clipTop + 6, null, 60); sbar.style.opacity = 0;
    K.onRender(() => {
      content.style.transform = `translateY(${-scroll.v}px)`;
      if (TS.EDGES.on && maxScroll > 0) {
        const top = scroll.v > 2 ? 28 : 0, bot = scroll.v < maxScroll - 2 ? 28 : 0;
        const g = `linear-gradient(to bottom, rgba(0,0,0,${top ? 0 : 1}) 0px, #000 ${top}px, #000 calc(100% - ${bot}px), rgba(0,0,0,${bot ? 0 : 1}) 100%)`;
        clip.style.webkitMaskImage = clip.style.maskImage = g;
      }
      const trackH = viewH - 12, barH = Math.max(40, trackH * viewH / (viewH + maxScroll));
      sbar.style.height = barH + "px"; sbar.style.top = clipTop + 6 + (maxScroll ? (trackH - barH) * scroll.v / maxScroll : 0) + "px"; sbar.style.opacity = sbarA.v * 0.9;
    });
    const rows = [];                                         // every row node, in list order (open stagger, M6)
    const rowNode = (y0) => { const e = div(content, "ts-grp"); e.style.transformOrigin = `${MX(560)}px ${MY(y0)}px`; const n = node(e, { grow: 0 }); n.y0 = y0; rows.push(n); return n; };

    // --- a reward tile (PLAN D6): the tile, the reward's picture, the amount (right-aligned like your frame's "x50") ---
    const TILE = { coins: ["#ffa53a", "#e4741a"], gems: [C.gem0, C.gem1], xp: [C.xp0, C.xp1], item: ["#c08cff", "#7d3fe0"], title: ["#8a93a3", "#4a5262"],
      crystal: [C.gem0, C.gem1], book: [C.xp0, C.xp1] };
    function tile(parentEl, td, j, yb, top, amtSpec, scaleAmt) {
      const x0 = [702, 814][j], x1 = [786, 900][j];
      const bg = poly(parentEl, mapPts([[x0, yb + 3], [x1, yb + 3], [x1, yb + 87], [x0, yb + 87]]), TILE[td.k]);
      let icon;
      if (td.k === "crystal") icon = pic(parentEl, "crystal", top);
      else if (td.k === "book" || td.k === "xp") icon = pic(parentEl, "book", top, { dx: j === 0 ? -107.52 : 0 });
      else if (td.k === "title") { const [a, b] = M(x0, yb + 3), [c, d] = M(x1, yb + 87); icon = inkCentre(parentEl, "TITLE", (a + c) / 2, (b + d) / 2 - 6, 19, "#fff", { outline: [2, "#2a2f3a"] }); }
      else {
        const [a, b] = M(x0, yb + 3), [c, d] = M(x1, yb + 87), pad = (c - a) * (td.k === "coins" || td.k === "gems" ? 0.18 : 0.08);
        const file = td.k === "coins" ? "items/icon_coin.png" : td.k === "gems" ? "items/icon_gem.png" : TS.ITEM[td.id].art;
        icon = img(parentEl, file, a + pad, b + pad * 0.7, c - a - 2 * pad, d - b - 2 * pad); icon.style.objectFit = "contain";
        icon.style.filter = "drop-shadow(0 2px 3px rgba(0,0,0,.35))"; if (td.id === "KoiCrate") icon.style.borderRadius = "8px";
      }
      const am = ltext(parentEl, amtSpec, "x" + K.fmt(td.n), "#fff", { outline: [2.2, C.amountStroke], scale: scaleAmt, exact: EX });
      return { bg, icon, am, def: td };
    }
    // the tier number in a white ring (PASS rows, in place of the stopwatch)
    function tierIcon(parentEl, n, top) {
      const sz = 66, cx = 228.7, cy = top + 60.3;                // the card stopwatch's centre (2408:1904)
      const e = div(parentEl, "ts-abs", cx - sz / 2, cy - sz / 2, sz, sz);
      e.style.borderRadius = "50%"; e.style.border = "7px solid #fff"; e.style.boxSizing = "border-box"; e.style.filter = "drop-shadow(0 2px 3px rgba(107,107,107,.45))";
      inkCentre(parentEl, String(n), cx, cy, 30, "#fff", { shadow: "0 2px 3px rgba(107,107,107,.45)" });
      return e;
    }
    // --- a task card (Card Frame, outlines, Card Body, icon, texts, bar, rewards, CLAIM, CLAIMED) ---
    // q: n, have, need, tiles, state ("open" | "done" | "claimed" | "locked"), tier? (PASS rows), countText?, noBar?, fig? (exact)
    function card(parentEl, q, yb, sec, i) {
      const P = (x, y) => M(x, y + yb), top = TOP(yb), fx = q.fig || {};
      const rn = rowNode(yb - 10.5); const R = rn.el;
      const cx = (MX(195) + MX(914.2)) / 2, cy = MY(yb + 44);
      const cardG = div(R, "ts-grp"); cardG.style.transformOrigin = `${cx}px ${cy}px`;
      const cn = node(cardG, { grow: 0.015, pk: 0.03, popK: 0.02 });
      const fpts = [[195, -10.5], [938.4, -10.5], [914.2, 98.5], [175, 98.5]].map(([x, y]) => P(x, y));
      const frameEl = poly(cardG, fpts, [C.frame0, C.frame1]);
      const yel = poly(cardG, fpts, null, { stroke: C.yellow, sw: 3.84, pad: 2 }); yel.style.filter = `drop-shadow(0 0 7px rgba(248,208,25,.75))`;
      const wht = poly(cardG, fpts, null, { stroke: C.white, sw: 3.84, pad: 2 }); wht.style.filter = `drop-shadow(0 0 7px rgba(255,255,255,.75))`;
      const selA = K.val(0), hovA = K.val(0), doneT = K.val(0), lockT = K.val(0);
      const bodyPts = [[311, 0], [926, 0], [884, 88], [281.7, 88]].map(([x, y]) => P(x, y));
      poly(cardG, bodyPts, C.body);
      const bodyDone = poly(cardG, bodyPts, "#e6e7e3"); bodyDone.style.opacity = 0;
      if (q.tier) tierIcon(cardG, q.tier, top); else pic(cardG, "stopwatch_card", top);
      const tt = ltext(cardG, at(F.task, top, fx.task), q.n, C.task, { exact: !!fx.task });
      const ct = ltext(cardG, at(F.count, top, fx.count), "", C.count, { scale: TSC.count, exact: !!fx.count });
      // the progress bar: track + a fill whose right edge follows prog (the frame's 4 px slant)
      const track = poly(cardG, [[319, 58], [638, 58], [635, 77], [315, 77]].map(([x, y]) => P(x, y)), C.track);
      const fill = poly(cardG, [[317, 57], [638, 57], [634, 78], [313, 78]].map(([x, y]) => P(x, y)), { h: [C.fill0, C.fill1] });
      const prog = K.val(0);
      const fillPts = (f) => { const w = f <= 0.0005 ? 0 : Math.max(14, f * (638 - 317)); return [[317, 57], [317 + w, 57], [313 + w, 78], [313, 78]].map(([x, y]) => P(x, y)); };
      // rewards: one or two tiles in the frame's two slots (a single tile takes the right slot)
      const tilesG = div(cardG, "ts-abs");
      const tl = (q.tiles || []).slice(0, 2);
      const tObjs = tl.map((td, k) => { const j = tl.length === 1 ? 1 : k; const amt = fx.amt ? at(F[j ? "amt2" : "amt1"], top, fx.amt[j]) : at(F[j ? "amt2" : "amt1"], top); return tile(tilesG, td, j, yb, top, amt, TSC.amount); });
      // CLAIM (hidden until the task is done, then it pops up over the bar: your 11-04 Missions rule, D7)
      const clG = div(cardG, "ts-grp"); const [cbx, cby] = M(410, yb + 68); clG.style.transformOrigin = `${cbx}px ${cby}px`;
      const clN = node(clG, { a: 0, s: 0, grow: 0.06 });
      const clRim = poly(clG, [[312, 50], [512, 50], [505, 86], [306, 86]].map(([x, y]) => P(x, y)), C.green, { shadow: "0 3px 0 rgba(0,0,0,.25)" });
      poly(clG, [[317, 54], [506, 54], [500, 82], [311, 82]].map(([x, y]) => P(x, y)), [C.green0, C.green1]);
      inkCentre(clG, "CLAIM", cbx, cby, 30, "#fff", { outline: [2.5, C.greenStroke] });
      // CLAIMED / COMPLETE: a check and the word, where CLAIM was
      const cdG = div(cardG, "ts-grp"); cdG.style.transformOrigin = `${cbx}px ${cby}px`;
      const cdN = node(cdG, { a: 0 });
      const [k0x, k0y] = M(318, yb + 50), [k1x, k1y] = M(352, yb + 86);
      svgIn(cdG, CHECK_SVG, k0x, k0y, k1x, k1y);
      inkCentre(cdG, sec === "weekly" ? "COMPLETE" : "CLAIMED", MX(358), cby, 28, C.done, { al: "l" });
      // the shine (E5): a light band that crosses the card once, clipped to the card frame
      const shClip = div(cardG, "ts-abs", 0, 0, 1, 1); shClip.style.clipPath = `polygon(${fpts.map(([x, y]) => `${x}px ${y}px`).join(",")})`; shClip.style.width = MX(960) + "px"; shClip.style.height = MY(yb + 110) + "px";
      const shine = div(shClip, "ts-shine", MX(175), MY(yb - 10.5), MX(938) - MX(175), MY(yb + 98.5) - MY(yb - 10.5)); const shX = K.val(-1); shine.style.opacity = 0;
      const st = { state: q.state || (q.have >= q.need ? "done" : "open") };
      const ctPop = K.val(0);
      K.onRender(() => {
        yel.style.opacity = selA.v; wht.style.opacity = hovA.v * (1 - selA.v);
        fill.setPts(fillPts(prog.v));
        ct.style.transform = `scale(${1 + 0.18 * bump(ctPop.v)})`;
        const dim = Math.max(doneT.v, lockT.v);
        bodyDone.style.opacity = dim; tt.style.color = K.mix(C.task, C.greyText, dim);
        tilesG.style.filter = dim > 0.01 ? `saturate(${1 - 0.65 * dim}) brightness(${1 - 0.04 * dim})` : "";
        const fade = st.state === "claimed" || (sec === "weekly" && st.state === "done");
        const barOn = !c.q.noBar && st.state !== "locked";
        track.style.opacity = fill.style.opacity = barOn ? (fade ? 1 - doneT.v : 1) : 0;
        ct.style.opacity = fade ? 1 - doneT.v : 1;
        shine.style.opacity = shX.v > -1 && shX.v < 1 ? 1 : 0; shine.style.transform = `translateX(${shX.v * (MX(938) - MX(175))}px)`;
      });
      const c = { sec, i, q, rn, cn, el: cardG, selA, hovA, prog, clN, cdN, st, tt, ct, doneT, lockT, fill, shX, yb, tObjs,
        clEl: clG, ctPop, hit: frameEl, clHit: clRim, centreY: () => MY(yb + 44), frac: () => Math.min(1, c.q.have / c.q.need) };
      c.countStr = () => c.q.countText || fmtCount(c.q.have, c.q.need);
      ct.set(c.countStr());
      // rest state
      prog.set(c.frac());
      if (st.state === "done" && sec !== "weekly") { clN.a.set(1); clN.s.set(1); }
      if (st.state === "claimed" || (sec === "weekly" && st.state === "done")) { doneT.set(1); cdN.a.set(1); }
      if (st.state === "locked") lockT.set(1);
      if (q.hover) hovA.set(1);
      c.setTexts = (nq) => { c.q = nq; tt.set(nq.n); ct.set(c.countStr()); };
      return c;
    }

    // --- a timer row (stopwatch + live countdown) ---
    function timerRow(y, kind) {
      const rn = rowNode(y); const R = rn.el, top = ROW(y);
      pic(R, kind === "week" ? "stopwatch_week" : "stopwatch_timer", top);
      const e = ltext(R, at(kind === "week" ? F.weekTime : F.time, top), "", "#fff", { shadow: "0 2px 4px rgba(0,0,0,.35)", exact: EX });
      ui.timers.push({ e, kind });
      return rn;
    }

    // build the list content
    for (const it of lay.items) {
      if (it.k === "cut") {   // your frame's "Scrolled-Out Row (edges)" 2408:1812 (the Figma check only: the list opens at its top)
        const rn = rowNode(428); div(rn.el, "ts-abs", 179.74, 291.88, 166.08, 8.65).style.background = "#1e1e1e"; div(rn.el, "ts-abs", 381.34, 295.73, 154.56, 5.77).style.background = "#d2d2d2";
      }
      else if (it.k === "weekTimer") timerRow(438, "week");
      else if (it.k === "timer") timerRow(it.y, "day");
      else if (it.k === "card") { const q = D[it.sec][it.i]; ui.cards.push(card(content, q, it.yb, it.sec, it.i)); }
      else if (it.k === "divider") {
        const rn = rowNode(it.y); const yy = MY(it.y);
        const segs = [[178, 199], ...Array.from({ length: 15 }, (_, k) => [210 + 52 * k, Math.min(250 + 52 * k, 947)])].filter((s) => s[0] < 947);
        segs.forEach(([a, b]) => div(rn.el, "ts-abs", MX(a), yy - 2.9, MX(b) - MX(a), 5.8).style.background = "rgba(255,255,255,.5)");
      }
      else if (it.k === "head") {
        const rn = rowNode(it.y); const top = ROW(it.y);
        const hd = ltext(rn.el, at(F.daily, top), it.label, "#fff", { outline: [4, "#111111"], shadow: "3px 3px 0 #111111", exact: EX });
        const H0 = { n: rn, label: hd, y: it.y, hn: node(hd, { grow: 0, popK: 0.06 }) };
        ui.heads[it.sec] = H0;
        if (it.label === "DAILY") {
          const P = (x, y) => M(x, y - 692 + it.y);
          const [bx, by] = P(422.5, 714.5);
          const bG = div(rn.el, "ts-grp"); bG.style.transformOrigin = `${bx}px ${by}px`;
          const bN = node(bG, { grow: 0.05 });
          const rim = poly(bG, [[337, 692], [508, 692], [502, 737], [340, 735]].map(([x, y]) => P(x, y)), [C.rim0, C.rim1]);
          poly(bG, [[345, 699], [497, 699], [492, 729], [347, 728]].map(([x, y]) => P(x, y)), [C.face0, C.face1]);
          const sureFace = poly(bG, [[345, 699], [497, 699], [492, 729], [347, 728]].map(([x, y]) => P(x, y)), [C.sure0, C.sure1]); sureFace.style.opacity = 0;
          const lab = ltext(bG, at(F.refresh, top), "Refresh", "#fff", { outline: [2.5, C.refreshStroke], exact: EX });
          const sure = K.val(0);
          K.onRender(() => { sureFace.style.opacity = sure.v; lab.style.textShadow = ring16(2.5, K.mix(C.refreshStroke, C.sureStroke, sure.v)).join(","); });
          ui.refresh = { n: bN, el: bG, hit: rim, lab, sure, center: () => [bx, by], armed: false };
        }
        if (it.label === "PASS" && D.pass) H0.info = ltext(rn.el, at(F.headInfo, top), `TIER ${D.pass.tier}/${D.pass.tiers}`, "#fff", { shadow: "0 2px 4px rgba(0,0,0,.35)" });
      }
    }
    // the list's banner (on top of the scroll area): Banner Shape 2408:2022 + Stripes 2408:2023 + Title 2408:2026
    const bPts = mapPts([[139, 304], [985, 302], [985, 380], [139, 407]]);
    const banN = grp(listN.el, MX(560), MY(350));
    poly(banN.el, bPts, [C.blue0, C.blue1], { shadow: "0 4px 8px rgba(0,0,0,.3)" });
    function stripes(parentEl, pts) {
      const xs = pts.map((p) => p[0]), ys = pts.map((p) => p[1]);
      const cl = div(parentEl, "ts-abs", 0, 0, 1920, 1080); cl.style.clipPath = `polygon(${pts.map(([x, y]) => `${x}px ${y}px`).join(",")})`;
      const cx = xs.reduce((a, b) => a + b, 0) / xs.length, cy = ys.reduce((a, b) => a + b, 0) / ys.length, S = 1078;
      const st = div(cl, "ts-stripes", cx - S / 2, cy - S / 2, S, S);
      const off = K.val(0);
      K.onRender(() => (st.style.transform = `translate(${off.v}px, 0) rotate(67deg)`));
      return off;
    }
    const banOff = stripes(banN.el, bPts);
    const title = ltext(banN.el, F.title, "TASKS", "#fff", { outline: [3.5, C.navy], shadow: `0 3px 0 ${C.navyShadow}`, exact: EX });
    const titleN = node(title, { grow: 0, popK: 0.08 });

    // ================= the task card (the selected task: Weekly Card 2408:2027) =================
    const dg = div(root, "ts-grp"); dg.style.transform = `translate(${L.detail.tx}px, ${L.detail.ty}px) scale(${L.detail.s})`;
    const detN = grp(dg, MX(1562), MY(930));
    div(detN.el, "ts-panel", 1227.1, 639.76, 547.2, 339.23);              // Panel 2408:2028
    const dBody = grp(detN.el, MX(1562), MY(980), { grow: 0 });          // the swapping content
    const dTitle = ltext(dBody.el, F.dTitle, "", "#fff", { shadow: "0 2px 4px rgba(0,0,0,.35)", exact: EX });
    const dSegs = [[1292, 1309], ...Array.from({ length: 12 }, (_, k) => [1319 + 45 * k, Math.min(1355 + 45 * k, 1832)])].filter((s) => s[0] < 1832);
    dSegs.forEach(([a, b]) => div(detN.el, "ts-abs", MX(a), MY(952.5) - 2.4, MX(b) - MX(a), 4.8).style.background = "rgba(255,255,255,.25)");
    const dTask = ltext(dBody.el, F.dTask, "", "#fff", { exact: EX });
    const dCount = ltext(dBody.el, F.dCount, "", C.detailCount, { scale: TSC.dCount, exact: EX });
    poly(dBody.el, mapPts([[1395, 1044], [1732, 1044], [1729, 1062], [1391, 1062]]), C.track2);
    const dFill = poly(dBody.el, mapPts([[1397, 1043], [1732, 1043], [1729, 1061], [1394, 1061]]), { h: [C.fill0, C.fill1] });
    const dProg = K.val(0);
    const dFillPts = (f) => { const w = f <= 0.0005 ? 0 : Math.max(12, f * (1732 - 1397)); return mapPts([[1397, 1043], [1397 + w, 1043], [1394 + w, 1061], [1394, 1061]]); };
    // the action button: SKIP TASK (a weekly, while you have a Quest Reroll) or CLAIM (a finished daily / special / tier);
    // hidden otherwise (hide-until-usable, 11-04)
    const [sbx, sby] = M(1564.5, 1100);
    const sG = div(detN.el, "ts-grp"); sG.style.transformOrigin = `${sbx}px ${sby}px`;
    const sN = node(sG, { grow: 0.05 });
    const sRim = poly(sG, mapPts([[1457, 1073], [1672, 1073], [1663, 1127], [1458, 1127]]), C.green);
    poly(sG, mapPts([[1463, 1078], [1665, 1078], [1658, 1121], [1463, 1121]]), [C.green0, C.green1]);
    const sSure = poly(sG, mapPts([[1463, 1078], [1665, 1078], [1658, 1121], [1463, 1121]]), [C.sure0, C.sure1]); sSure.style.opacity = 0;
    const sLab = ltext(sG, F.skip, "SKIP TASK", "#fff", { outline: [2.5, C.greenStroke], exact: EX });
    const sure2 = K.val(0);
    K.onRender(() => { sSure.style.opacity = sure2.v; sLab.style.textShadow = ring16(2.5, K.mix(C.greenStroke, C.sureStroke, sure2.v)).join(","); dFill.setPts(dFillPts(dProg.v)); });
    // the task card's banner: WEEKLY Banner 2408:2043
    const dbPts = mapPts([[1269, 731], [1857, 739], [1852, 818], [1275, 829]]);
    const dBan = grp(detN.el, MX(1562), MY(780), { popK: 0.04 });
    poly(dBan.el, dbPts, [C.blue0, C.blue1], { shadow: "0 4px 8px rgba(0,0,0,.3)" });
    const dBanOff = stripes(dBan.el, dbPts);
    const dBanText = ltext(dBan.el, F.dBanner, "WEEKLY", "#fff", { outline: [3.5, C.navy], shadow: `0 3px 0 ${C.navyShadow}`, exact: EX });
    const dBanTime = ltext(dBan.el, F.dTime, "", "#fff", { outline: [3.5, C.navy], shadow: `0 3px 0 ${C.navyShadow}`, exact: EX });
    ui.detail = { n: detN, body: dBody, title: dTitle, task: dTask, count: dCount, prog: dProg, btn: { n: sN, el: sG, hit: sRim, lab: sLab, sure: sure2, kind: null }, banText: dBanText, banTime: dBanTime };

    // ================= the close X (Close Button 2408:2050; the X in Luckiest Guy, PLAN D25) =================
    const cg = div(root, "ts-grp"); cg.style.transform = `translate(${L.close.tx}px, ${L.close.ty}px) scale(${L.close.s})`;
    const [xx, xy] = [1694.5, 199.5];
    const xG = div(cg, "ts-grp"); xG.style.transformOrigin = `${xx}px ${xy}px`;
    const xN = node(xG, { grow: 0.06 });
    const xRim = poly(xG, mapPts([[1701.7, 273.7], [1828, 277], [1823, 387], [1703, 388.7]]), C.red);
    poly(xG, mapPts([[1711.7, 283.7], [1818, 287], [1813, 378.7], [1713, 380]]), C.redFace);
    const xk = inkOf("X"), xfs = 50 / (xk.a + xk.d);                     // the X's ink 50 px tall, centred where yours is
    inkCentre(xG, "X", 1696, 198.5, EX ? xfs : Math.round(xfs), "#fff", { shadow: "0 2px 0 rgba(90,6,32,.4)" });
    ui.close = { n: xN, el: xG, hit: xRim, fs: xfs };

    // ================= PASS: the season's tiers as the list's last section (D12 ★ 11-18) =================
    let pass = null;
    const trackCards = ui.cards.filter((c) => c.sec === "track");
    if (D.pass && trackCards.length) {
      const PS = D.pass, head = ui.heads.track;
      const claimable = K.val(PS.tier - PS.claimed);
      pass = { claimable,
        addXp: (x) => {
          PS.xp += x; let up = false;
          if (PS.xp >= PS.tierXp) { PS.xp -= PS.tierXp; PS.tier += 1; claimable.set(claimable.b + 1); up = true; }
          if (head && head.info) { head.info.set(`TIER ${PS.tier}/${PS.tiers}`); if (up) head.hn.popIt(200); }
          const cur = trackCards[PS.tier];
          if (cur) { cur.q.have = PS.xp; cur.q.countText = `TIER ${PS.tier + 1} · ${PS.xp}/${PS.tierXp} XP`; cur.ct.set(cur.countStr()); cur.prog.to(cur.frac(), 300, "outCubic"); }
        },
        claimed: () => claimable.set(Math.max(0, claimable.b - 1)) };
    }
    ui.pass = pass; ui.trackCards = trackCards;

    // ================= console glyphs (pad buttons on the actions) =================
    const glyphs = [];
    if (L.glyphs) {
      const gl = (parentEl, x, y, ch, col) => { const e = div(parentEl, "ts-glyph", x - 19, y - 19); e.textContent = ch; e.style.background = col; glyphs.push(e); return e; };
      gl(xG, 1640, 248, "B", "#d2343f");
      if (ui.refresh) gl(ui.refresh.el, MX(512), ui.refresh.center()[1] - 22, "X", "#2f7de1");
      gl(sG, MX(1676), MY(1120), "Y", "#e3a51a");
      // LB / RB: jump between WEEKLY, DAILY, SPECIAL and PASS (M14)
      const lbrb = div(banN.el, "ts-abs", MX(760), MY(318), 200, 44); lbrb.innerHTML = `<span class="lm-key pad" style="min-width:44px;border-radius:8px">LB</span> <span class="lm-key pad" style="min-width:44px;border-radius:8px">RB</span>`;
      lbrb.style.display = "flex"; lbrb.style.gap = "8px";
    }
    // the pad focus ring for buttons (cards use their white outline)
    const ring = div(root, "ts-abs", 0, 0, 10, 10); ring.style.border = "4px solid #fff"; ring.style.borderRadius = "10px"; ring.style.boxShadow = "0 0 18px rgba(255,255,255,.8)"; ring.style.opacity = 0; ring.style.pointerEvents = "none";
    const ringA = K.val(0); let ringEl = null;
    K.onRenderLate(() => {
      ring.style.opacity = ringA.v;
      if (ringEl && ringA.v > 0) { const R0 = root.getBoundingClientRect(), k = R0.width / W, r = ringEl.getBoundingClientRect(); place(ring, (r.left - R0.left) / k - 8, (r.top - R0.top) / k - 8, r.width / k + 16 - 8, r.height / k + 16 - 8); }
    });

    // ================= fx layer (E6: what a CLAIM pays rises from its tiles) =================
    const fx = div(root, "ts-abs", 0, 0, W, H); fx.style.pointerEvents = "none"; fx.style.zIndex = 40;
    const toCanvas = (el) => { const R0 = root.getBoundingClientRect(), k = R0.width / W, r = el.getBoundingClientRect(); return [(r.left - R0.left + r.width / 2) / k, (r.top - R0.top + r.height / 2) / k]; };
    // a word that rises 60 px and fades in 0.9 s (an icon in front for coins / gems / items)
    function floater(x, y, text, color, size = 32, icon = null, delay = 0) {
      const e = div(fx, "ts-float"); e.style.fontSize = size + "px"; e.style.color = color; e.style.textShadow = ring16(2.5, "#1b1b1b").join(",");
      if (icon) { const im = h("img", "", e); im.src = ART + icon; }
      const sp = h("span", "", e); sp.textContent = text;
      const t0 = K.t + delay; e.style.left = x - 250 + "px"; e.style.width = "500px"; e.style.opacity = 0;
      K.onRender((t) => { const u = (t - t0) / 0.9; if (u < 0 || u > 1) { e.style.opacity = 0; return; } e.style.top = y - 20 - 60 * K.ease.outCubic(u) + "px"; e.style.opacity = u < 0.7 ? 1 : 1 - (u - 0.7) / 0.3; e.style.transform = `scale(${0.6 + 0.4 * K.ease.outBack(Math.min(1, u * 3))})`; });
    }
    // a claim / a finished weekly pays: the coins, gems and items rise from their tiles; the XP goes to the PASS tiers
    // a tile's centre on the canvas, from the layout and the scroll value (not the DOM: a still or a skipped frame reads a stale DOM)
    const tilePt = (to) => { const b = to.bg.box, x = b.x0 + b.w / 2, y = b.y0 + b.h / 2 - scroll.v; return [L.list.tx + L.list.s * x, L.list.ty + L.list.s * y]; };
    function payOut(c) {
      // each rises from its own tile, the next one 34 px higher and 0.12 s later, so long words never overlap
      let n = 0;
      (c.tObjs || []).forEach((to) => { const [x, y] = tilePt(to), d = to.def, dy = -34 * n, dl = 0.12 * n;
        if (d.k === "coins") { floater(x, y + dy, `+${K.fmt(d.n)}`, "#ffe08a", 32, "items/icon_coin.png", dl); n++; }
        else if (d.k === "gems") { floater(x, y + dy, `+${K.fmt(d.n)}`, "#ffb3ff", 32, "items/icon_gem.png", dl); n++; }
        else if (d.k === "item" || d.k === "title") { floater(x - 40, y + dy, `+${TS.ITEM[d.id].name}`, "#e2c8ff", 26, null, dl); n++; }
      });
      const xp = c.q.xp || ((c.q.tiles || []).find((t) => t.k === "xp") || {}).n;
      if (xp) { const to = c.tObjs[c.tObjs.length - 1]; const [x, y] = tilePt(to); floater(x - 40, y - 34 * n, `+${xp} PASS XP`, C.xpText, 24, null, 0.12 * n); if (pass) K.after(500, () => pass.addXp(xp)); }
    }

    // ================= state helpers =================
    const cardAt = (sec, i) => ui.cards.find((c) => c.sec === sec && c.i === i);
    ui.card = cardAt;
    const kindOf = (c) => c.sec;
    function detailButtonFor(c) {
      if (!c) return null;
      if (c.sec === "weekly") return c.st.state === "open" && D.rerolls > 0 ? "skip" : null;
      return c.st.state === "done" ? "claim" : null;
    }
    function fillDetail(c, animate) {
      const q = c.q, kind = kindOf(c);
      ui.detail.banText.set(kind === "weekly" ? "WEEKLY" : kind === "daily" ? "DAILY" : kind === "special" ? "SPECIAL" : "PASS");
      ui.detail.title.set(q.title || q.n); ui.detail.task.set(q.line || (kind === "track" ? `+${q.n}` : TS.pays(q))); ui.detail.count.set(c.countStr());
      if (animate) { dProg.set(0); dProg.to(Math.min(1, q.have / q.need), 300, "outCubic", 60); } else dProg.set(Math.min(1, q.have / q.need));
      const b = detailButtonFor(c); const bt = ui.detail.btn;
      bt.kind = b;
      bt.lab.set(b === "claim" ? "CLAIM" : "SKIP TASK");
      return b;
    }
    // the countdowns tick once a second (TasksController: TextLabel.Text from the server clock; no motion at rest)
    K.onRender(() => {
      const e = elapsed();
      for (const tm of ui.timers) {
        const left = (tm.kind === "week" ? D.weekLeft : D.dayLeft) - e;
        tm.e.set(tm.kind === "week" ? fmtDays(left) : fmtHMS(left));
        tm.e.style.color = TS.WARN.on && tm.kind === "day" && Math.ceil(left - 1e-6) < 3600 ? C.warn : "#fff";   // as it reads 0:59:59
      }
      const sc = ui.sel;
      if (sc) { const wk = sc.sec === "weekly" || sc.q.per === "week"; const txt = sc.sec === "track" ? `TIER ${sc.q.tier}/19` : fmtHMS((wk ? D.weekLeft : D.dayLeft) - e); if (dBanTime.textContent !== txt) dBanTime.set(txt); }
    });

    // ================= motions (PLAN §5) =================
    const firstView = () => rows.filter((r) => MY(r.y0) - scroll.b < clipTop + viewH + 20 && MY(r.y0) + 115 - scroll.b > clipTop);
    // M1 · open (at the wipe's OnReveal + 0.05 s)
    ui.open = (t) => {
      K.at(t, () => {
        T0.t = T0.t || 0;
        bgN.a.set(0); bgN.a.to(1, 220, "outQuad");
        if (TS.OVERLAY.on) { ovN.a.set(0); ovN.a.to(1, 300, "outQuad"); ovN.dx.set(-24); ovN.dx.to(0, 400, "outCubic"); ovN.dy.set(14); ovN.dy.to(0, 400, "outCubic"); }
        listN.a.set(0); listN.a.to(1, 200, "outQuad"); listN.dx.set(-60); listN.dx.to(0, 280, "outCubic");
        banOff.set(60); banOff.to(0, 420, "outCubic");
        const fv = firstView();
        rows.forEach((r) => { r.a.set(fv.includes(r) ? 0 : 1); r.dx.set(0); });
        fv.forEach((r, k) => { r.dx.set(24); r.a.to(1, 220, "outCubic", 100 + 40 * k); r.dx.to(0, 220, "outCubic", 100 + 40 * k); });
        ui.cards.forEach((c) => { if (fv.includes(c.rn)) { const k = fv.indexOf(c.rn); c.prog.set(0); c.prog.to(c.frac(), 400, "outCubic", 220 + 40 * k); } });
        detN.a.set(0); detN.a.to(1, 200, "outQuad", 60); detN.dx.set(60); detN.dx.to(0, 280, "outCubic", 60); dBanOff.set(60); dBanOff.to(0, 420, "outCubic", 60);
        dBody.a.set(0); dBody.a.to(1, 220, "outCubic", 180); dBody.dy.set(10); dBody.dy.to(0, 220, "outCubic", 180);
        dProg.set(0); if (ui.sel) dProg.to(ui.sel.frac(), 400, "outCubic", 260);
        sN.s.set(ui.detail.btn.kind ? 0.6 : 0); sN.a.set(0);
        if (ui.detail.btn.kind) { sN.a.to(1, 120, "outQuad", 240); sN.s.to(1, 240, "outBack", 240); }
        xN.a.set(0); xN.a.to(1, 120, "outQuad", 120); xN.s.set(0.6); xN.s.to(1, 240, "outBack", 120);
      });
      if (TS.SHINE.on) K.at(t + 0.45, () => { if (ui.sel) { ui.sel.shX.set(-0.6); ui.sel.shX.to(1, 450, "inOutCubic"); } });
    };
    // M12 · close (X / B / Backspace / Esc): no wipe on the way out
    ui.close.go = (t) => K.at(t, () => {
      [listN, detN].forEach((n, k) => { n.a.to(0, 200, "inCubic"); n.dx.to(k ? 40 : -40, 200, "inCubic"); });
      xN.a.to(0, 160, "inCubic"); xN.s.to(0.8, 160, "inCubic");
      ovN.a.to(0, 200, "inCubic"); bgN.a.to(0, 220, "outQuad");
      fx.style.opacity = 0; sbarA.to(0, 120);
    });
    // M2 · hover / pad focus on a card: the white outline + 1.5 % grow (not on the selected card: it keeps its yellow)
    ui.hoverCard = (t, c, on) => K.at(t, () => { c.hovA.to(on ? 1 : 0, 120, "outQuad"); c.cn.hov.to(on ? 1 : 0, 120, "outQuad"); });
    // M3 · select a card: the yellow outline moves, the shine crosses, the task card swaps its content
    ui.select = (t, c, o = {}) => K.at(t, () => {
      const old = ui.sel; if (old === c) return;
      if (old) old.selA.to(0, 120, "outQuad");
      c.selA.set(0); c.selA.to(1, 150, "outQuad"); c.cn.popIt(220);
      if (TS.SHINE.on && !o.noShine) { c.shX.set(-0.6); c.shX.to(1, 450, "inOutCubic", 60); }
      ui.sel = c;
      const prevKind = old ? kindOf(old) : null;
      dBody.a.to(0, 120, "inQuad"); dBody.dy.to(-12, 120, "inQuad");
      const hadBtn = !!ui.detail.btn.kind;
      if (hadBtn) { sN.a.to(0, 100, "inQuad"); sN.s.to(0.8, 100, "inQuad"); }
      K.after(130, () => {
        const b = fillDetail(c, true);
        dBody.dy.set(12); dBody.a.to(1, 180, "outCubic"); dBody.dy.to(0, 180, "outCubic");
        if (prevKind !== kindOf(c)) dBan.popIt(200);
        if (b) { sN.s.set(0.6); sN.a.set(0); sN.a.to(1, 120, "outQuad", 40); sN.s.to(1, 240, "outBack", 40); }
      });
    });
    // select at build (no motion)
    ui.setSel = (c) => { ui.sel = c; c.selA.set(1); fillDetail(c, false); const b = ui.detail.btn.kind; sN.s.set(b ? 1 : 0); sN.a.set(b ? 1 : 0); };
    // M4 · press a button: 0.94 in 0.06 s, back 0.14 s Back Out; M5 · hover a button: grow 5 %, 0.12 s Quad Out
    ui.press = (t, n) => K.at(t, () => n.tap());
    ui.hoverBtn = (t, n, on) => K.at(t, () => n.hov.to(on ? 1 : 0, 120, "outQuad"));
    // M10 · scroll the list (wheel step / drag / right stick): 0.30 s Cubic Out; the bar shows while it moves
    ui.scrollTo = (t, y, ms = 300) => K.at(t, () => { const v = K.clamp(y, 0, maxScroll); scroll.to(v, ms, "outCubic"); sbarA.to(1, 120); K.after(ms + 700, () => { if (Math.abs(scroll.b - v) < 1) sbarA.to(0, 400); }); });
    ui.scrollToCard = (t, c, ms) => ui.scrollTo(t, MY(c.yb + 44) - clipTop - viewH / 2, ms);
    // M14 · jump to a section (LB / RB, Q / E): the list scrolls so the section's first row sits at the top; its header pops
    // (the header lands 36 px below the list's top edge, clear of the E8 edge fade)
    ui.sectionScroll = (name) => K.clamp(ROW(lay.sec[name]) - 36 - clipTop, 0, maxScroll);
    ui.jump = (t, name, ms = 350) => { ui.scrollTo(t, ui.sectionScroll(name), ms); K.at(t + ms / 1000 * 0.6, () => { const hd = ui.heads[name]; if (hd) hd.hn.popIt(200); }); };
    ui.scroll = scroll;
    // M8 · progress while open: the count ticks, the bar fills; a finished daily / special pops CLAIM (11-04 rule)
    ui.progress = (t, c, have) => K.at(t, () => {
      c.q.have = have; c.ct.set(c.countStr());
      c.ctPop.set(0); c.ctPop.to(1, 180, "outQuad");
      c.prog.to(c.frac(), 300, "outCubic");
      if (ui.sel === c) { ui.detail.count.set(c.countStr()); dProg.to(c.frac(), 300, "outCubic"); }
      if (have >= c.q.need && c.st.state === "open") {
        c.st.state = "done";
        K.after(300, () => {
          c.cn.popIt(220);
          if (c.sec === "weekly") {          // weekly quests pay the moment they finish (QuestService): rewards rise, COMPLETE
            c.doneT.to(1, 250, "outQuad"); c.cdN.a.to(1, 160, "outQuad"); c.cdN.s.set(0.6); c.cdN.s.to(1, 240, "outBack");
            payOut(c);
            const sp = ui.cards.find((x) => x.q.key === "Weekly3"); if (sp && sp.st.state === "open") ui.progress(K.t + 0.7, sp, sp.q.have + 1);
          } else {
            c.clN.a.set(0); c.clN.s.set(0); c.clN.a.to(1, 120, "outQuad", 80); c.clN.s.to(1, 280, "outBack", 80);
          }
          if (ui.sel === c) { const b = fillDetail(c, false); if (b) { sN.s.set(0); sN.a.set(0); sN.a.to(1, 120, "outQuad", 80); sN.s.to(1, 280, "outBack", 80); } else { sN.a.to(0, 120, "inQuad"); } }
        });
      }
    });
    // M9 · CLAIM: press, what it pays rises from the tiles, CLAIM pops out, CLAIMED + the card greys
    ui.claim = (t, c) => K.at(t, () => {
      c.clN.tap();
      K.after(160, () => {
        payOut(c);
        if (c.sec === "daily") { const sp = ui.cards.find((x) => x.q.key === "Daily3"); if (sp && sp.st.state === "open") ui.progress(K.t + 0.9, sp, sp.q.have + 1); }
        if (c.sec === "track" && pass) pass.claimed();
        c.clN.a.to(0, 120, "inQuad"); c.clN.s.to(0.7, 120, "inQuad");
        c.st.state = "claimed"; c.doneT.to(1, 250, "outQuad");
        c.cdN.a.set(0); c.cdN.a.to(1, 160, "outQuad", 100); c.cdN.s.set(0.6); c.cdN.s.to(1, 240, "outBack", 100);
        if (ui.sel === c) { sN.a.to(0, 120, "inQuad"); sN.s.to(0.8, 120, "inQuad"); ui.detail.btn.kind = null; }
      });
    });
    // the task card's CLAIM (same as the card's)
    ui.detailPress = (t) => K.at(t, () => { sN.tap(); });
    // M7 · SKIP TASK: first press arms SURE? (2 s, as the live RESET), the second spends a Quest Reroll: the card flips to a new quest
    ui.skip = (t, nq) => K.at(t, () => {
      const bt = ui.detail.btn; sN.tap();
      if (!bt.armed) { bt.armed = true; bt.sure.to(1, 150, "outQuad"); bt.lab.set("SURE?"); K.after(2000, () => { if (bt.armed) { bt.armed = false; bt.sure.to(0, 150, "outQuad"); bt.lab.set("SKIP TASK"); } }); return; }
      bt.armed = false; bt.sure.to(0, 150, "outQuad");
      const c = ui.sel; D.rerolls -= 1;
      // the card folds (scale Y 1 -> 0, 0.16 s Quad In), swaps, unfolds (0.20 s Back Out)
      c.cn.sy.to(0, 160, "inQuad");
      dBody.a.to(0, 120, "inQuad");
      K.after(170, () => {
        Object.assign(c.q, nq); c.setTexts(c.q); c.prog.set(0); c.st.state = "open";
        c.cn.sy.to(1, 200, "outBack"); c.prog.to(c.frac(), 300, "outCubic", 120);
        fillDetail(c, true); dBody.a.to(1, 180, "outCubic");
        if (TS.SHINE.on) { c.shX.set(-0.6); c.shX.to(1, 450, "inOutCubic", 120); }
        if (D.rerolls <= 0) { sN.a.to(0, 120, "inQuad"); sN.s.to(0.8, 120, "inQuad"); ui.detail.btn.kind = null; }   // hidden when none are left
      });
    });
    // M6 · Refresh (today's RESET): first press arms SURE? (2 s, live), the second redraws the unfinished dailies, 40 ms apart;
    // then Refresh hides until the next day (hide-until-usable)
    ui.refreshGo = (t, fresh) => K.at(t, () => {
      const R = ui.refresh; R.n.tap();
      if (!R.armed) { R.armed = true; R.sure.to(1, 150, "outQuad"); R.lab.set("SURE?"); K.after(2000, () => { if (R.armed) { R.armed = false; R.sure.to(0, 150, "outQuad"); R.lab.set("Refresh"); } }); return; }
      R.armed = false; R.sure.to(0, 150, "outQuad");
      const open = ui.cards.filter((c) => c.sec === "daily" && c.st.state === "open");
      open.forEach((c, k) => {
        c.cn.sy.to(0, 160, "inQuad", 40 * k);
        K.after(40 * k + 170, () => {
          const nq = fresh[k % fresh.length]; Object.assign(c.q, nq); c.setTexts(c.q); c.prog.set(0); c.prog.to(c.frac(), 300, "outCubic");
          c.cn.sy.to(1, 200, "outBack");
          if (ui.sel === c) fillDetail(c, true);
        });
      });
      K.after(220, () => { R.n.a.to(0, 160, "inQuad"); R.n.s.to(0.6, 160, "inQuad"); });
    });
    // pad focus ring on a button (cards use their white outline: ui.hoverCard)
    ui.ring = (t, el) => K.at(t, () => { ringEl = el; ringA.to(el ? 1 : 0, 120, "outQuad"); });
    ui.deny = (t, n) => K.at(t, () => n.deny());
    ui.glyphs = glyphs;
    ui.lists = { listN, detN, xN, bgN, ovN };
    ui.rows = rows;
    // demo cursor targets in STAGE px (works inside a device frame too)
    const stagePt = (el, fx0 = 0.5, fy = 0.5) => () => { const s = K.stage.getBoundingClientRect(), r = el.getBoundingClientRect(), kx = s.width / K.W, ky = s.height / K.H; return [(r.left - s.left + r.width * fx0) / kx, (r.top - s.top + r.height * fy) / ky]; };
    ui.cardEl = (c) => stagePt(c.hit, 0.42, 0.5);
    ui.btnEl = (el) => stagePt(el);

    // rest state: the first weekly card selected (the frame), or opts.sel
    const s0 = opts.sel ? cardAt(opts.sel[0], opts.sel[1]) : ui.cards[0];
    if (s0) ui.setSel(s0);
    if (opts.scroll) scroll.set(K.clamp(opts.scroll, 0, maxScroll));
    if (opts.closed) { bgN.a.set(0); ovN.a.set(0); listN.a.set(0); detN.a.set(0); xN.a.set(0); }
    return ui;
  };

  // ---------- the lobby before / after: your new lobby (lobby plan §15, planned 11-18) rendered from its own preview ----------
  // PASS on the bar opens TASKS (D1); the new lobby's quest rows open it too (Q-D2), with that quest selected (D28)
  TS.lobby = (parent, W, H, phone) => {
    const e = div(parent, "ts-abs", 0, 0, W, H); img(e, phone ? "lobby/lobby_polished_phone.jpg" : "lobby/newlobby_rest.jpg", 0, 0, W, H, "ts-bg");
    const n = node(e, { grow: 0 });
    const btn = phone ? [714, 425] : [1275, 985], row = [240, 680];
    const glow = div(e, "ts-abs", btn[0] - 70, btn[1] - 70, 140, 140); glow.style.borderRadius = "50%"; glow.style.background = "radial-gradient(circle, rgba(255,255,255,.35), rgba(255,255,255,0) 70%)"; glow.style.opacity = 0;
    const gv = K.val(0); K.onRender(() => (glow.style.opacity = gv.v));
    return { n, btn, row, glowV: gv };
  };

  // ---------- SPAWN splat wipe (UiScreens.OpenWipe at Speed 3, Hold 0.1: about 0.8 s click to open; your 10-13 pick) ----------
  function splatD(n, seed) {
    let s = seed; const r = () => ((s = (s * 16807) % 2147483647) / 2147483647);
    const p = [];
    for (let i = 0; i < n; i++) { const a = (i / n) * Math.PI * 2; let rr = 0.8 + 0.16 * r(); if (i % 2 === 0) rr += 0.16 + 0.14 * r(); p.push([Math.cos(a) * rr, Math.sin(a) * rr]); }
    const m = (a, b) => [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2];
    let d = `M${m(p[n - 1], p[0]).map((v) => v.toFixed(4)).join(" ")}`;
    for (let i = 0; i < n; i++) { const q = p[i], nx = m(q, p[(i + 1) % n]); d += ` Q${q[0].toFixed(4)} ${q[1].toFixed(4)} ${nx[0].toFixed(4)} ${nx[1].toFixed(4)}`; }
    return d + " Z";
  }
  TS.wipe = (parent, W, H, t0, color = "#9be22d", opts = {}) => {
    const NS = "http://www.w3.org/2000/svg", id = "wipe" + uid++;
    const svg = document.createElementNS(NS, "svg");
    svg.setAttribute("width", W); svg.setAttribute("height", H); svg.style.position = "absolute"; svg.style.left = "0"; svg.style.top = "0"; svg.style.zIndex = 60;
    const Dd = splatD(26, 11), drops = [[0.62, -0.5, 0.09], [-0.7, 0.4, 0.07], [0.75, 0.45, 0.06], [-0.4, -0.72, 0.05], [0.1, 0.85, 0.06]];
    svg.innerHTML = `<defs><mask id="${id}"><rect width="${W}" height="${H}" fill="#fff"/><g id="${id}h"><path d="${Dd}" fill="#000"/></g></mask></defs>
      <g id="${id}l" fill="${color}"><path d="${Dd}"/>${drops.map((d) => `<circle cx="${d[0]}" cy="${d[1]}" r="${d[2]}"/>`).join("")}</g>
      <rect id="${id}r" width="${W}" height="${H}" fill="${color}" mask="url(#${id})"/>`;
    parent.appendChild(svg);
    const land = svg.querySelector(`#${id}l`), hole = svg.querySelector(`#${id}h`), rect = svg.querySelector(`#${id}r`);
    const cx = opts.cx != null ? opts.cx : W / 2, cy = opts.cy != null ? opts.cy : H / 2, Rr = Math.hypot(W, H) * 0.62;
    const Lv = K.val(0), Hh = K.val(0), on = K.val(0);
    K.onRender(() => { svg.style.opacity = on.v;
      land.setAttribute("transform", `translate(${cx} ${cy}) scale(${Rr * Lv.v}) rotate(${-14 + 14 * Lv.v})`);
      land.style.opacity = Hh.v > 0 ? 0 : 1; rect.style.opacity = Hh.v > 0 ? 1 : 0;
      hole.setAttribute("transform", `translate(${W / 2} ${H / 2}) scale(${Rr * 1.15 * Hh.v}) rotate(${20 * Hh.v})`); });
    const landMs = opts.land || 250, hold = opts.hold != null ? opts.hold : 0.1, holeMs = opts.hole || 300;
    K.at(t0, () => { on.set(1); Lv.set(0); Lv.to(1, landMs, "outCubic"); });
    K.at(t0 + landMs / 1000 + hold, () => { Hh.set(0.001); Hh.to(1, holeMs, "inCubic"); });
    K.at(t0 + landMs / 1000 + hold + holeMs / 1000, () => on.set(0));
    return { coverAt: t0 + landMs / 1000, revealAt: t0 + landMs / 1000 + hold, svg };
  };

  // ---------- device frames (the screen is built at the device's logical size, then shown scaled) ----------
  TS.device = (stage, kind, label) => {
    const spec = { pc: { W: 1920, H: 1080, x: 0, y: 0, dw: 1920, dh: 1080 }, console: { W: 1920, H: 1080, x: 0, y: 0, dw: 1920, dh: 1080 },
      phone: { W: 1097, H: 507, dw: 1730, dh: 800, r: 70, b: 22 }, tablet: { W: 1067, H: 800, dw: 1160, dh: 870, r: 46, b: 26 },
      ultrawide: { W: 2520, H: 1080, dw: 1840, dh: 789, r: 16, b: 14 }, tv: { W: 1920, H: 1080, dw: 1600, dh: 900, r: 18, b: 16 } }[kind];
    if (spec.x == null) { spec.x = (1920 - spec.dw) / 2; spec.y = (1080 - spec.dh) / 2 + (label ? 10 : 0); }
    if (kind !== "pc" && kind !== "console") {
      div(stage, "ts-backdrop", 0, 0);
      const fr = div(stage, "ts-device", spec.x - spec.b, spec.y - spec.b, spec.dw + 2 * spec.b, spec.dh + 2 * spec.b); fr.style.borderRadius = spec.r + "px";
      if (label) { const l = K.h("div", "ts-devlabel", stage); l.textContent = label; place(l, spec.x, spec.y + spec.dh + spec.b + 14); l.style.width = spec.dw + "px"; l.style.textAlign = "center"; }
    }
    const el = div(stage, "ts-abs", spec.x, spec.y, spec.W, spec.H);
    el.style.transformOrigin = "0 0"; el.style.transform = `scale(${spec.dw / spec.W}, ${spec.dh / spec.H})`;
    if (kind !== "pc" && kind !== "console") { el.style.borderRadius = Math.max(0, spec.r - spec.b) + "px"; el.style.overflow = "hidden"; }
    return { el, W: spec.W, H: spec.H, zoom: spec.dw / spec.W, x: spec.x, y: spec.y };
  };
})();
