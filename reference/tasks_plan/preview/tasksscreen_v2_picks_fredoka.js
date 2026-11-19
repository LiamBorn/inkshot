// TASKS preview UI (roblox-ui-motion-plan). TS.build(parent, { mode, W, H, figma, closed, sel, data })
// draws the user's Figma frame "Teleporting" 2226:2698 (Splatoon UI › NewInkShot 2214:918) the way Roblox will draw it:
// the frame's shapes as SVG polygons in the frame's own coordinates and colours (the frame was built from these numbers,
// reference/tasks_screen), the frame's ui-resources textures (square grid, banner stripes, grain), the stopwatch / reward
// icons from the same SVG source, and live text in FredokaOne fitted to the frame's text boxes (Roblox has no Titan One:
// PLAN D2). Board layouts (pc / console / ultrawide / tablet) are the frame position for position; the phone re-flows the
// list, the detail card and the X (PLAN §6). Every motion of PLAN §5 is a method on the returned ui that schedules itself
// with K.at; effects sit behind switches named after their Roblox switches.
(() => {
  const TS = (window.TS = {});
  const ART = "art/";
  // the frame was drawn from a 2000 x 1301 capture (game view y 161..1212): board px = this mapping of capture px
  const MX = (x) => x * 0.96, MY = (y) => (y - 161) * 1010 / 1051 + 35;
  const M = (x, y) => [MX(x), MY(y)];
  const C = (TS.C = { panel: "rgba(48,48,52,.6)", blue0: "#35b1fa", blue1: "#2396ee", navy: "#134b7c", navyShadow: "rgba(11,46,77,.6)",
    frame0: "#c3c3c0", frame1: "#959796", body: "#fefefe", task: "#5c5c5c", count: "#8a8a8a", track: "#5a5a5a", track2: "#383838",
    fill0: "#7fe3f7", fill1: "#c4f6fc", yellow: "#f8d019", white: "#ffffff", gem0: "#f646ff", gem1: "#e23af2", xp0: "#4edfff", xp1: "#2fcdf5",
    amountStroke: "#262626", green: "#27c142", green0: "#52f066", green1: "#36d84f", greenStroke: "#16692a", red: "#f21b52", redFace: "#c21143",
    rim0: "#e6e6e6", rim1: "#bdbdbd", face0: "#cfcfcf", face1: "#b9b9b9", refreshStroke: "#8e8e8e", sure0: "#ffc04a", sure1: "#f2901e",
    sureStroke: "#8a4a06", warn: "#ffb23f", done: "#3bbf4f", greyText: "#a9a9a9", detailCount: "#9c9c9c" });

  // ---------- switches (Roblox: attributes on TasksMotion) ----------
  TS.INK = { on: false };        // no ink on this screen (the 11-17 WEAPONS removal, applied to every new menu since: D13)
  TS.SHINE = { on: true };       // E5 the CardShine sweep over a newly selected card (UI.CardShine)
  TS.OVERLAY = { on: true };     // the frame's square overlay; E3 = it sweeps in on open
  TS.GRAIN = { on: true };       // the frame's 4 % scratch grain on both panels
  TS.WARN = { on: true };        // E7 a timer under one hour turns orange
  TS.EDGES = { on: true };       // E8 the list's top / bottom edges fade while there is more to scroll

  // ---------- data: what the rows show (code_map/CODE_MAP.md §2; the demo profile) ----------
  // weekly  = QuestService's 3 quests (Easy / Medium / Hard; paid the moment they finish: coins + the slot's consumable)
  // daily   = MissionsService's 6 dailies (Easy targets; 250 coins + 10 gems + 50 PASS XP, paid on CLAIM)
  // special = SPECIAL (Daily3: 500 coins + 100 XP; Weekly3: 1,000 coins + 25 gems + 100 XP; CLAIM)
  // n = the card's line (the template's sentence-case Text); tiles = the two reward tiles (PLAN D6):
  //   coins (gold tile, the game's coin) · gems (the frame's pink tile, the game's gem) · xp (the frame's cyan tile + its XP
  //   book = PASS XP) · item (purple tile + the item's picture) · crystal / book = the frame's placeholders (pixel check only)
  const DT = () => [{ k: "coins", n: 250 }, { k: "gems", n: 10 }];
  TS.ITEM = { XpBoost: { name: "2× XP Boost", art: "items/item_xp.png" }, CoinBoost: { name: "2× Coin Boost", art: "items/item_coin.png" },
    QuestReroll: { name: "Quest Reroll", art: "items/item_reroll.png" }, StreetPaint: { name: "Street Paint Crate", art: "items/item_street.png" },
    KoiCrate: { name: "Koi Crate", art: "items/portrait_koi.png" }, FreshInk: { name: "Fresh Ink title", art: null }, TidalWave: { name: "Tidal Wave title", art: null } };
  // the season track (MissionsConfig.Track: 19 tiers × 200 XP; tiers pay on CLAIM)
  TS.TRACK = [[ "coins", 100 ], [ "gems", 5 ], [ "item", 1, "XpBoost" ], [ "coins", 150 ], [ "item", 1, "QuestReroll" ], [ "gems", 10 ], [ "coins", 200 ],
    [ "item", 1, "CoinBoost" ], [ "gems", 10 ], [ "title", 1, "FreshInk" ], [ "coins", 250 ], [ "item", 1, "StreetPaint" ], [ "coins", 300 ],
    [ "item", 1, "CoinBoost" ], [ "gems", 15 ], [ "title", 1, "TidalWave" ], [ "coins", 500 ], [ "gems", 25 ], [ "item", 1, "KoiCrate" ]];
  TS.DATA = () => ({
    weekLeft: 128 * 3600 + 22 * 60 + 46, dayLeft: 8 * 3600 + 22 * 60 + 47, rerolls: 2, coins: 143879, gems: 0,
    pass: { tier: 4, tiers: 19, xp: 120, tierXp: 200, claimed: 2 },
    weekly: [
      { n: "Get 8 assists", have: 3, need: 8, tiles: [{ k: "coins", n: 250 }, { k: "item", id: "XpBoost", n: 1 }] },
      { n: "Splat 40 enemies", have: 22, need: 40, tiles: [{ k: "coins", n: 500 }, { k: "item", id: "CoinBoost", n: 1 }] },
      { n: "Ink 6,000p of turf", have: 3100, need: 6000, tiles: [{ k: "coins", n: 1000 }, { k: "item", id: "QuestReroll", n: 1 }] },
    ],
    daily: [
      { n: "Win a round", have: 0, need: 1, tiles: DT(), xp: 50 },
      { n: "Splat 15 enemies", have: 0, need: 15, tiles: DT(), xp: 50 },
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
  // the frame exactly (the pixel check against the Figma export): one weekly card, the cut row at the top, two dailies + a third timer
  TS.FIGMA_DATA = () => ({ weekLeft: 128 * 3600 + 22 * 60 + 46, dayLeft: 8 * 3600 + 22 * 60 + 47, rerolls: 5, figma: true,
    weekly: [{ n: "Get 15 wins", title: "Win 15 Rounds", line: "Get 15 wins", have: 1, need: 15, tiles: [{ k: "crystal", n: 60 }, { k: "book", n: 100 }] }],
    daily: [{ n: "Get 3 wins", have: 0, need: 3, tiles: [{ k: "crystal", n: 8 }, { k: "book", n: 50 }], hover: true },
      { n: "Get 30 kills", have: 0, need: 30, tiles: [{ k: "crystal", n: 8 }, { k: "book", n: 50 }] }, { timerOnly: true }],
    special: [] });
  // what a task pays, in words (the detail card's line under the divider, PLAN D5)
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
    // move the polygon's points later (progress fills); same bounding origin
    e.setPts = (q) => pg.setAttribute("points", P(q));
    e.box = { x0, y0, w, h: ht };
    return e;
  }
  const mapPts = (q) => q.map(([x, y]) => M(x, y));
  // an SVG drawn into a board box (icons): the frame's own SVG source
  function svgIn(parent, svg, x0, y0, x1, y1, shadow) {
    const [a, b] = M(x0, y0), [c, d] = M(x1, y1);
    const e = div(parent, "ts-abs", a, b, c - a, d - b);
    e.innerHTML = svg.replace("<svg ", `<svg class="ts-svg" width="${(c - a).toFixed(2)}" height="${(d - b).toFixed(2)}" `);
    if (shadow) e.style.filter = `drop-shadow(${shadow})`;
    return e;
  }
  const SW_SVG = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 82 82"><rect x="34" y="6" width="14" height="10" fill="#FFFFFF"/><rect x="27" y="0" width="28" height="9" rx="3" fill="#FFFFFF"/><rect x="4" y="16" width="17" height="12" rx="3" fill="#FFFFFF" transform="rotate(-42 12.5 22)"/><rect x="61" y="16" width="17" height="12" rx="3" fill="#FFFFFF" transform="rotate(42 69.5 22)"/><circle cx="41" cy="50" r="26.5" fill="none" stroke="#FFFFFF" stroke-width="10"/>${[0, 1, 2, 3, 4, 5, 6, 7].map((k) => `<rect x="39.5" y="30" width="3" height="5.5" fill="#FFFFFF" transform="rotate(${k * 45} 41 50)"/>`).join("")}<path d="M41 50 L53 41" stroke="#FFFFFF" stroke-width="5" stroke-linecap="round"/><circle cx="41" cy="50" r="4.5" fill="#FFFFFF"/></svg>`;
  const CRYSTAL_SVG = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 84 84"><polygon points="44,6 66,30 44,80 18,44" fill="#A8E8FF"/><polygon points="44,6 50,40 44,80 30,42" fill="#62B6F2"/><polygon points="44,6 66,30 50,40" fill="#E2FAFF"/><polygon points="18,44 30,42 44,80" fill="#6A78D6"/><polygon points="66,30 50,40 44,80" fill="#8BD0F6"/></svg>`;
  const BOOK_SVG = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 86 84"><rect x="8" y="22" width="68" height="56" rx="6" fill="#D9A23A"/><rect x="12" y="58" width="60" height="14" rx="3" fill="#F2F2F2"/><rect x="12" y="10" width="62" height="50" rx="6" fill="#F0C24E"/><rect x="19" y="16" width="48" height="38" rx="4" fill="#7A2FE0"/><path d="M43 20 L55 34 L47 34 L47 46 L39 46 L39 34 L31 34 Z" fill="#FFFFFF"/></svg>`;
  const CHECK_SVG = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 40 40"><path d="M6 21 L16 31 L34 9" fill="none" stroke="#3BBF4F" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/></svg>`;

  // ---------- text: FredokaOne fitted to the frame's text boxes (PLAN §3) ----------
  // A role is sized once from the frame's own string (ink height = the frame's text box), then every string of that role
  // uses the same size and baseline; a longer string shrinks only if it would pass its max width (Roblox: TextScaled with a
  // UITextSizeConstraint MaxTextSize = the role's size).
  const mctx = document.createElement("canvas").getContext("2d");
  const ROLES = {
    // ★ 11-17: TASKS is your own Luckiest Guy (node 2226:3016: 73.8 px, letter spacing −4.43, auto line height), placed at
    // the node's own box (board px), not fitted: Roblox has Enum.Font.LuckiestGuy, TextSize 74 (its line box is 1.00 em)
    title: { ref: "TASKS", font: "LuckiestGuy", fig: { x: 149.22, y: 189.3, w: 187, h: 74, fs: 73.82, ls: -4.43 }, al: "l" }, weekTime: { ref: "5 DAYS 8 HOURS", box: [276, 471, 605, 499], al: "l" },
    task: { ref: "Get 15 wins", box: [318, 525, 515, 549], al: "l" }, count: { ref: "1/15", box: [324, 553, 365, 568], al: "l" },
    daily: { ref: "DAILY", box: [187, 697, 304, 729], al: "l" }, refresh: { ref: "Refresh", box: [365, 704, 481, 724], al: "c" },
    time: { ref: "8:22:47", box: [285, 770, 430, 803], al: "l" }, amount: { ref: "60", box: [774, 588, 801, 607], al: "r" },
    dBanner: { ref: "WEEKLY", box: [1295, 759, 1517, 801], al: "l" }, dTime: { ref: "128:22:46", box: [1626, 763, 1824, 797], al: "r" },
    dTitle: { ref: "Win 15 Rounds", box: [1336, 862, 1788, 909], al: "c" }, dTask: { ref: "Get 15 wins", box: [1470, 980, 1656, 1003], al: "c" },
    dCount: { ref: "1/15", box: [1407, 1021, 1443, 1038], al: "l" }, skip: { ref: "SKIP TASK", box: [1488, 1088, 1640, 1110], al: "c" },
    x: { ref: "X", box: [1741, 305, 1786, 357], al: "c" },
  };
  const fontOf = (r) => r.font || "FredokaOne";
  function roleMetrics(name) {
    const r = ROLES[name];
    if (r.m && r.m.ok) return r.m;
    const fam = fontOf(r), ok = document.fonts.check(`20px "${fam}"`);
    mctx.font = `100px "${fam}"`;
    const m = mctx.measureText(r.ref);
    if (r.fig) {                                                     // a Figma text node's own box: its line box sits centred in it
      const f = r.fig, k = f.fs / 100, fA = m.fontBoundingBoxAscent * k, fD = m.fontBoundingBoxDescent * k;
      const base = f.y + (f.h - (fA + fD)) / 2 + fA, top = base - ((f.fs - (fA + fD)) / 2 + fA);
      r.m = { ok, fs: f.fs, top, x0: f.x, x1: f.x + f.w, cx: f.x + f.w / 2, base, fam, ls: f.ls, roblox: Math.round((fA + fD)) };
      return r.m;
    }
    const [x0, y0] = M(r.box[0], r.box[1]), [x1, y1] = M(r.box[2] + 1, r.box[3] + 1);
    const fs = 100 * (y1 - y0) / (m.actualBoundingBoxAscent + m.actualBoundingBoxDescent);
    const k = fs / 100, fA = m.fontBoundingBoxAscent * k, fD = m.fontBoundingBoxDescent * k;
    const base = y0 + m.actualBoundingBoxAscent * k;                // the reference string's baseline (board px)
    const top = base - ((fs - (fA + fD)) / 2 + fA);                  // the CSS box top that puts the baseline there
    r.m = { ok, fs, top, x0, x1, cx: (x0 + x1) / 2, base, fam, roblox: Math.round(fs * 1.21) };
    return r.m;
  }
  TS.roles = () => Object.fromEntries(Object.keys(ROLES).map((k) => [k, roleMetrics(k)]));
  const ring16 = (w, c) => { const s = []; for (let i = 0; i < 16; i++) { const a = (i / 16) * Math.PI * 2; s.push(`${(Math.cos(a) * w).toFixed(2)}px ${(Math.sin(a) * w).toFixed(2)}px 0 ${c}`); } return s; };
  // live text of a role; o.dy shifts it (rows), o.maxW caps the width, o.scale bumps small text on touch devices
  function rtext(parent, role, s, color, o = {}) {
    const m = roleMetrics(role), al = o.al || ROLES[role].al, fs = m.fs * (o.scale || 1);
    const e = div(parent, "ts-txt"); e.style.fontFamily = `"${m.fam}"`;
    const W = 1400; e.style.width = W + "px"; e.style.height = fs + "px";
    const ax = o.x != null ? o.x : al === "l" ? m.x0 : al === "r" ? m.x1 : m.cx;
    // a bumped (scaled) text keeps its ink TOP and grows down; unscaled text sits on the frame's baseline
    const sc = o.scale || 1, inkTop = ROLES[role].fig ? m.top : M(0, ROLES[role].box[1])[1];
    const top = inkTop + (o.dy || 0) + (m.base - inkTop) * sc - (m.base - m.top) * sc;
    e.style.left = (al === "l" ? ax : al === "r" ? ax - W : ax - W / 2) + "px"; e.style.top = top + "px";
    e.style.textAlign = al === "l" ? "left" : al === "r" ? "right" : "center";
    e.style.fontSize = fs + "px"; e.style.color = color;
    if (m.ls) e.style.letterSpacing = (m.ls * (o.scale || 1)).toFixed(2) + "px";
    const sh = []; if (o.outline) sh.push(...ring16(o.outline[0], o.outline[1])); if (o.shadow) sh.push(o.shadow);
    if (sh.length) e.style.textShadow = sh.join(",");
    const set = (str) => {
      e.textContent = str; e.style.fontSize = fs + "px";
      if (o.maxW) { mctx.font = `${fs}px "${m.fam}"`; const w = mctx.measureText(str).width; if (w > o.maxW) e.style.fontSize = (fs * o.maxW / w).toFixed(2) + "px"; }
    };
    set(s); e.set = set;
    // the anchor point (for floaters and pops): the text's visual centre
    e.anchor = () => { mctx.font = `${parseFloat(e.style.fontSize)}px "${m.fam}"`; const w = mctx.measureText(e.textContent).width; return [al === "l" ? ax + w / 2 : al === "r" ? ax - w / 2 : ax, m.base + (o.dy || 0) - fs * 0.35]; };
    e.style.transformOrigin = al === "l" ? "0 50%" : al === "r" ? "100% 50%" : "50% 50%";
    return e;
  }
  // a reward amount: "x" at 72 % + the digits, right-aligned at the frame's spot (the frame: Titan One, small x)
  function amount(parent, n, right, dy, scale = 1) {
    const m = roleMetrics("amount"), fs = m.fs * scale;
    const e = div(parent, "ts-txt"); const W = 300; e.style.width = W + "px"; e.style.left = MX(right) - W + "px";
    e.style.top = m.base + dy - (m.base - m.top) * scale + "px"; e.style.textAlign = "right"; e.style.fontSize = fs + "px";
    e.innerHTML = `<span style="font-size:${(fs * 0.72).toFixed(2)}px">x</span>${n}`;
    e.style.textShadow = ring16(2.2, C.amountStroke).join(",");
    return e;
  }
  const fmtHMS = (s) => { s = Math.max(0, Math.ceil(s - 1e-6)); const hh = Math.floor(s / 3600), mm = Math.floor((s % 3600) / 60), ss = s % 60; return `${hh}:${String(mm).padStart(2, "0")}:${String(ss).padStart(2, "0")}`; };
  const fmtDays = (s) => { s = Math.max(0, Math.ceil(s - 1e-6)); const d = Math.floor(s / 86400), hh = Math.floor((s % 86400) / 3600); return d > 0 ? `${d} DAY${d === 1 ? "" : "S"} ${hh} HOUR${hh === 1 ? "" : "S"}` : fmtHMS(s); };
  const fmtCount = (a, b) => `${K.fmt(a)}/${K.fmt(b)}`;

  // ---------- list layout (capture px, the frame's own rhythm) ----------
  // weekly: timer row 438, cards every 123 from 519; divider 125.5 below the last card; DAILY 47.5 below it; a daily row =
  // its timer (+50) and its card (+76 below the timer), every 190; SPECIAL like DAILY, cards every 123 (no timers)
  function layoutList(D) {
    const it = [];
    if (D.figma) it.push({ k: "cut", y: 428 });
    it.push({ k: "weekTimer", y: 438 });
    D.weekly.forEach((q, i) => it.push({ k: "card", sec: "weekly", i, yb: 519 + 123 * i }));
    let y = 519 + 123 * (D.weekly.length - 1) + 125.5;
    it.push({ k: "divider", y });
    const dailyTop = y + 47.5;
    it.push({ k: "dailyHead", y: dailyTop });
    D.daily.forEach((q, i) => { const ty = dailyTop + 50 + 190 * i; it.push({ k: "timer", sec: "daily", i, y: ty }); if (!q.timerOnly) it.push({ k: "card", sec: "daily", i, yb: ty + 76 }); });
    let end = dailyTop + 50 + 190 * D.daily.length;
    if (D.special.length) {
      const dv = end - 190 + 76 + 125.5; it.push({ k: "divider", y: dv });
      const st = dv + 47.5; it.push({ k: "specialHead", y: st });
      D.special.forEach((q, i) => it.push({ k: "card", sec: "special", i, yb: st + 76 + 123 * i }));
      end = st + 76 + 123 * (D.special.length - 1) + 125;
    }
    return { items: it, endY: end };
  }

  // per-device group placements: { s, tx, ty } maps board px -> canvas px for each group
  function layout(mode, W, H) {
    if (mode === "phone") {
      // the list on the left at 0.6, the detail card on the right at 0.8, the X top-right (PLAN §6); counts one step bigger
      const P = (s, ax, ay, x, y) => ({ s, tx: x - ax * s, ty: y - ay * s });
      const [lx, ly] = M(139, 302);
      return { phone: true, list: P(0.6, lx, ly, 44, 8), listBottom: (H - 10 - 8) / 0.6 + ly, detail: P(0.8, MX(1269), MY(731), 562, 118), pass: P(0.62, 1218, 286, 566, 447),
        close: P(0.62, MX(1828), MY(274), W - 18, 10), overlay: { s: Math.max(W / 1920, H / 1080), tx: 0, ty: 0 }, textScale: { count: 1.35, amount: 1.3, dCount: 1.25 }, touch: true, glyphs: false };
    }
    const safe = mode === "console" || mode === "tv" ? 0.92 : 1;
    const k = Math.min(W / 1920, H / 1080) * safe, ox = (W - 1920 * k) / 2, oy = (H - 1080 * k) / 2, B = { s: k, tx: ox, ty: oy };
    const big = mode === "tablet" ? { count: 1.2, amount: 1.15, dCount: 1.15 } : mode === "console" || mode === "tv" ? { count: 1.15, amount: 1.1, dCount: 1.1 } : {};
    const ks = Math.max(W / 1920, H / 1080), OV = { s: ks, tx: (W - 1920 * ks) / 2, ty: (H - 1080 * ks) / 2 };
    return { phone: false, list: B, detail: B, pass: B, close: B, overlay: OV, listBottom: null, textScale: big, touch: mode === "tablet", glyphs: mode === "console" || mode === "tv" };
  }
  TS.layout = layout;

  // ---------- the screen ----------
  TS.build = (parent, opts = {}) => {
    const mode = opts.mode || "pc", W = opts.W || K.W, H = opts.H || K.H, L = layout(mode, W, H);
    const D = opts.data || (opts.figma ? TS.FIGMA_DATA() : TS.DATA());
    const TSC = L.textScale || {};
    const root = div(parent, "ts-screen", 0, 0, W, H);
    const ui = { root, D, mode, L, cards: [], timers: [], sel: null, hover: null };
    const T0 = { t: 0 };                                     // the countdown's zero (demo seconds)
    const elapsed = () => K.t - T0.t;
    // --- the world behind ---
    const bgN = node(div(root, "ts-abs", 0, 0, W, H));
    if (opts.figma) { img(bgN.el, "bg_window.png", L.overlay.tx, L.overlay.ty, 1920 * L.overlay.s, 1080 * L.overlay.s); }
    else { img(bgN.el, mode === "phone" ? "lobby/lobby_blur_phone.jpg" : "lobby/lobby_blur.jpg", 0, 0, W, H, "ts-bg"); div(bgN.el, "ts-scrim", 0, 0); }
    // --- the square overlay (E3) ---
    const ovG = div(root, "ts-grp", L.overlay.tx, L.overlay.ty); ovG.style.transform = `scale(${L.overlay.s})`;
    const ovN = node(img(ovG, "overlay.png", 0, 0, 1920, 1080));
    if (!TS.OVERLAY.on) ovN.a.set(0);

    // ================= the TASKS panel =================
    const lg = div(root, "ts-grp"); lg.style.transform = `translate(${L.list.tx}px, ${L.list.ty}px) scale(${L.list.s})`;
    const listN = grp(lg, MX(155), MY(700));
    const panelBottom = L.listBottom != null ? L.listBottom : MY(1141);
    const pnl = div(listN.el, "ts-panel", MX(155), MY(360), MX(960) - MX(155), panelBottom - MY(360));
    if (TS.GRAIN.on) div(listN.el, "ts-grain", MX(155), MY(360), MX(960) - MX(155), panelBottom - MY(360));
    // the scroll area (the frame's List Mask) with a content layer that scrolls
    const clipTop = MY(427), clip = div(listN.el, "ts-clip", MX(155), clipTop, MX(960) - MX(155), panelBottom - clipTop);
    const content = div(clip, "ts-abs", -MX(155), -clipTop);
    const scroll = K.val(0), scroll2 = K.val(0), sbarA = K.val(0); let view = "list";
    const trackHost = { el: div(clip, "ts-abs", -MX(155), -clipTop), rows: [] }; trackHost.el.style.opacity = 0;
    const lay = layoutList(D), contentEnd = MY(lay.endY), viewH = panelBottom - clipTop, maxScroll = Math.max(0, contentEnd - clipTop - viewH);
    ui.maxScroll = maxScroll;
    const maxScroll2 = Math.max(0, MY(452 + 123 * 18 + 110) - clipTop - viewH);
    const act = () => (view === "list" ? { v: scroll.v, b: scroll.b, max: maxScroll, val: scroll } : { v: scroll2.v, b: scroll2.b, max: maxScroll2, val: scroll2 });
    const sbar = div(listN.el, "ts-sbar", MX(960) - 12, clipTop + 6, null, 60); sbar.style.opacity = 0;
    K.onRender(() => {
      content.style.transform = `translateY(${-scroll.v}px)`; trackHost.el.style.transform = `translateY(${-scroll2.v}px)`;
      const A = act();
      if (TS.EDGES.on && A.max > 0) {
        const top = A.v > 2 ? 28 : 0, bot = A.v < A.max - 2 ? 28 : 0;
        const g = `linear-gradient(to bottom, rgba(0,0,0,${top ? 0 : 1}) 0px, #000 ${top}px, #000 calc(100% - ${bot}px), rgba(0,0,0,${bot ? 0 : 1}) 100%)`;
        clip.style.webkitMaskImage = clip.style.maskImage = g;
      }
      const trackH = viewH - 12, barH = Math.max(40, trackH * viewH / (viewH + A.max));
      sbar.style.height = barH + "px"; sbar.style.top = clipTop + 6 + (A.max ? (trackH - barH) * A.v / A.max : 0) + "px"; sbar.style.opacity = sbarA.v * 0.9;
    });
    const rows = [];                                         // every row node, in list order (open stagger, M6)
    const rowNode = (y0, host) => { const e = div(host ? host.el : content, "ts-grp"); e.style.transformOrigin = `${MX(560)}px ${MY(y0)}px`; const n = node(e, { grow: 0 }); n.y0 = y0; (host ? host.rows : rows).push(n); return n; };

    // --- a reward tile (PLAN D6): the tile, the reward's picture, the amount (right-aligned like the frame's "x60") ---
    const TILE = { coins: ["#ffa53a", "#e4741a"], gems: [C.gem0, C.gem1], xp: [C.xp0, C.xp1], item: ["#c08cff", "#7d3fe0"], title: ["#8a93a3", "#4a5262"],
      crystal: [C.gem0, C.gem1], book: [C.xp0, C.xp1] };
    function tile(parentEl, td, x0, y0, x1, y1, right, dy, scaleAmt) {
      const bg = poly(parentEl, mapPts([[x0, y0], [x1, y0], [x1, y1], [x0, y1]]), TILE[td.k]);
      let icon;
      if (td.k === "crystal") icon = svgIn(parentEl, CRYSTAL_SVG, x0, y0, x1, y1, "0 2px 3px rgba(58,16,96,.35)");
      else if (td.k === "book" || td.k === "xp") icon = svgIn(parentEl, BOOK_SVG, x0, y0, x1, y1, "0 2px 3px rgba(11,58,85,.35)");
      else if (td.k === "title") { const [a, b] = M(x0, y0), [c, d] = M(x1, y1); icon = div(parentEl, "ts-txt", a, b + (d - b) * 0.3, c - a); icon.style.textAlign = "center"; icon.style.fontSize = "17px"; icon.style.color = "#fff"; icon.textContent = "TITLE"; icon.style.textShadow = ring16(2, "#2a2f3a").join(","); }
      else {
        const [a, b] = M(x0, y0), [c, d] = M(x1, y1), pad = (c - a) * (td.k === "coins" || td.k === "gems" ? 0.18 : 0.08);
        const file = td.k === "coins" ? "items/icon_coin.png" : td.k === "gems" ? "items/icon_gem.png" : TS.ITEM[td.id].art;
        icon = img(parentEl, file, a + pad, b + pad * 0.7, c - a - 2 * pad, d - b - 2 * pad); icon.style.objectFit = "contain";
        icon.style.filter = "drop-shadow(0 2px 3px rgba(0,0,0,.35))"; if (td.id === "KoiCrate") icon.style.borderRadius = "8px";
      }
      const am = amount(parentEl, K.fmt(td.n), right, dy, scaleAmt);
      return { bg, icon, am, def: td };
    }
    // the tier number in a ring (track rows, in place of the stopwatch)
    function tierIcon(parentEl, n, x0, y0, x1, y1) {
      const [a, b] = M(x0, y0), [c, d] = M(x1, y1), sz = Math.min(c - a, d - b) * 0.86;
      const e = div(parentEl, "ts-abs", (a + c) / 2 - sz / 2, (b + d) / 2 - sz / 2, sz, sz);
      e.style.borderRadius = "50%"; e.style.border = "7px solid #fff"; e.style.boxSizing = "border-box"; e.style.filter = "drop-shadow(0 2px 3px rgba(107,107,107,.45))";
      const t = div(e, "ts-txt", 0, sz * 0.18, sz - 14); t.style.textAlign = "center"; t.style.fontSize = sz * 0.46 + "px"; t.textContent = n;
      return e;
    }
    // --- a task card (Card Frame, outlines, Card Body, icon, texts, bar, rewards, CLAIM, CLAIMED) ---
    // q: n, have, need, tiles, state ("open" | "done" | "claimed" | "locked"), tier? (track rows), countText?, noBar?
    function card(parentEl, q, yb, sec, i, host) {
      const P = (x, y) => M(x, y + yb);
      const rn = rowNode(yb - 10.5, host); const R = rn.el;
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
      if (q.tier) tierIcon(cardG, q.tier, 197, yb + 14, 279, yb + 96); else svgIn(cardG, SW_SVG, 197, yb + 14, 279, yb + 96, "0 2px 3px rgba(107,107,107,.45)");
      const dy = MY(yb) - MY(519);
      const tt = rtext(cardG, "task", q.n, C.task, { dy, maxW: MX(668) - MX(318) });
      const ct = rtext(cardG, "count", "", C.count, { dy, scale: TSC.count });
      // the progress bar: track + a fill whose right edge follows prog (the frame's 4 px slant)
      const track = poly(cardG, [[319, 58], [638, 58], [635, 77], [315, 77]].map(([x, y]) => P(x, y)), C.track);
      const fill = poly(cardG, [[317, 57], [638, 57], [634, 78], [313, 78]].map(([x, y]) => P(x, y)), { h: [C.fill0, C.fill1] });
      const prog = K.val(0);
      const fillPts = (f) => { const w = f <= 0.0005 ? 0 : Math.max(14, f * (638 - 317)); return [[317, 57], [317 + w, 57], [313 + w, 78], [313, 78]].map(([x, y]) => P(x, y)); };
      // rewards: one or two tiles in the frame's two slots (a single tile takes the right slot)
      const tilesG = div(cardG, "ts-abs");
      const TB = [[702, 786, sec === "weekly" ? 801 : 797], [814, 900, sec === "weekly" ? 915 : 912]];
      const tl = (q.tiles || []).slice(0, 2);
      const tObjs = tl.map((td, k) => { const j = tl.length === 1 ? 1 : k; return tile(tilesG, td, TB[j][0], yb + 3, TB[j][1], yb + 87, TB[j][2], dy, TSC.amount); });
      // CLAIM (hidden until the task is done, then it pops up over the bar: your 11-04 Missions rule, D7)
      const clG = div(cardG, "ts-grp"); const [cbx, cby] = M(410, yb + 67.5); clG.style.transformOrigin = `${cbx}px ${cby}px`;
      const clN = node(clG, { a: 0, s: 0, grow: 0.06 });
      const clRim = poly(clG, [[312, 50], [512, 50], [505, 86], [306, 86]].map(([x, y]) => P(x, y)), C.green, { shadow: "0 3px 0 rgba(0,0,0,.25)" });
      poly(clG, [[317, 54], [506, 54], [500, 82], [311, 82]].map(([x, y]) => P(x, y)), [C.green0, C.green1]);
      rtext(clG, "skip", "CLAIM", "#fff", { x: cbx, al: "c", dy: MY(yb + 67.5) - MY(1099), outline: [2.5, C.greenStroke] });
      // CLAIMED / COMPLETE: a check and the word, where CLAIM was
      const cdG = div(cardG, "ts-grp"); cdG.style.transformOrigin = `${cbx}px ${cby}px`;
      const cdN = node(cdG, { a: 0 });
      svgIn(cdG, CHECK_SVG, 318, yb + 50, 352, yb + 86);
      rtext(cdG, "skip", sec === "weekly" ? "COMPLETE" : "CLAIMED", C.done, { x: MX(358), al: "l", dy: MY(yb + 67.5) - MY(1099) });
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
      c.countStr = () => c.q.countText || (c.q.unit === "xp" ? `${K.fmt(c.q.have)}/${K.fmt(c.q.need)} XP` : fmtCount(c.q.have, c.q.need));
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
      const rn = rowNode(y); const R = rn.el;
      svgIn(R, SW_SVG, 192, y, 263, y + 68, "0 2px 4px rgba(0,0,0,.3)");
      const role = kind === "week" ? "weekTime" : "time", dy = kind === "week" ? 0 : MY(y) - MY(742);
      const e = rtext(R, role, "", "#fff", { dy, shadow: "0 2px 4px rgba(0,0,0,.35)" });
      ui.timers.push({ e, kind });
      return rn;
    }

    // build the list content
    for (const it of lay.items) {
      if (it.k === "cut") { const rn = rowNode(428); div(rn.el, "ts-abs", MX(187), MY(428), MX(360) - MX(187), MY(437) - MY(428)).style.background = "#1e1e1e"; div(rn.el, "ts-abs", MX(397), MY(432), MX(558) - MX(397), MY(438) - MY(432)).style.background = "#d2d2d2"; }
      else if (it.k === "weekTimer") timerRow(438, "week");
      else if (it.k === "timer") timerRow(it.y, "day");
      else if (it.k === "card") { const q = D[it.sec][it.i]; ui.cards.push(card(content, q, it.yb, it.sec, it.i)); }
      else if (it.k === "divider") {
        const rn = rowNode(it.y); const yy = MY(it.y);
        const segs = [[178, 199], ...Array.from({ length: 15 }, (_, k) => [210 + 52 * k, Math.min(250 + 52 * k, 947)])].filter((s) => s[0] < 947);
        segs.forEach(([a, b]) => div(rn.el, "ts-abs", MX(a), yy - 2.9, MX(b) - MX(a), 5.8).style.background = "rgba(255,255,255,.5)");
      }
      else if (it.k === "dailyHead" || it.k === "specialHead") {
        const rn = rowNode(it.y); const dy = MY(it.y) - MY(692);
        rtext(rn.el, "daily", it.k === "dailyHead" ? "DAILY" : "SPECIAL", "#fff", { dy, outline: [4, "#111111"], shadow: "3px 3px 0 #111111" });
        if (it.k === "dailyHead") {
          const P = (x, y) => M(x, y - 692 + it.y);
          const [bx, by] = P(422.5, 714.5);
          const bG = div(rn.el, "ts-grp"); bG.style.transformOrigin = `${bx}px ${by}px`;
          const bN = node(bG, { grow: 0.05 });
          const rim = poly(bG, [[337, 692], [508, 692], [502, 737], [340, 735]].map(([x, y]) => P(x, y)), [C.rim0, C.rim1]);
          const face = poly(bG, [[345, 699], [497, 699], [492, 729], [347, 728]].map(([x, y]) => P(x, y)), [C.face0, C.face1]);
          const sureFace = poly(bG, [[345, 699], [497, 699], [492, 729], [347, 728]].map(([x, y]) => P(x, y)), [C.sure0, C.sure1]); sureFace.style.opacity = 0;
          const lab = rtext(bG, "refresh", "Refresh", "#fff", { dy, outline: [2.5, C.refreshStroke] });
          const sure = K.val(0);
          K.onRender(() => { sureFace.style.opacity = sure.v; lab.style.textShadow = ring16(2.5, K.mix(C.refreshStroke, C.sureStroke, sure.v)).join(","); });
          ui.refresh = { n: bN, el: bG, hit: rim, lab, sure, center: () => [bx, by], armed: false };
        }
      }
    }
    // the list's banner (on top of the scroll area)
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
    const title = rtext(banN.el, "title", "TASKS", "#fff", { outline: [3.5, C.navy], shadow: `0 3px 0 ${C.navyShadow}` });
    const titleN = node(title, { grow: 0, popK: 0.08 });

    // ================= the detail card (the selected task) =================
    const dg = div(root, "ts-grp"); dg.style.transform = `translate(${L.detail.tx}px, ${L.detail.ty}px) scale(${L.detail.s})`;
    const detN = grp(dg, MX(1562), MY(930));
    div(detN.el, "ts-panel", MX(1278), MY(790), MX(1848) - MX(1278), MY(1143) - MY(790));
    if (TS.GRAIN.on) div(detN.el, "ts-grain", MX(1278), MY(790), MX(1848) - MX(1278), MY(1143) - MY(790));
    const dBody = grp(detN.el, MX(1562), MY(980), { grow: 0 });       // the swapping content
    const dTitle = rtext(dBody.el, "dTitle", "", "#fff", { shadow: "0 2px 4px rgba(0,0,0,.35)", maxW: MX(1830) - MX(1295) });
    const dSegs = [[1292, 1309], ...Array.from({ length: 12 }, (_, k) => [1319 + 45 * k, Math.min(1355 + 45 * k, 1832)])].filter((s) => s[0] < 1832);
    dSegs.forEach(([a, b]) => div(detN.el, "ts-abs", MX(a), MY(952.5) - 2.4, MX(b) - MX(a), 4.8).style.background = "rgba(255,255,255,.25)");
    const dTask = rtext(dBody.el, "dTask", "", "#fff", { maxW: MX(1830) - MX(1295) });
    const dCount = rtext(dBody.el, "dCount", "", C.detailCount, { scale: TSC.dCount });
    poly(dBody.el, mapPts([[1395, 1044], [1732, 1044], [1729, 1062], [1391, 1062]]), C.track2);
    const dFill = poly(dBody.el, mapPts([[1397, 1043], [1732, 1043], [1729, 1061], [1394, 1061]]), { h: [C.fill0, C.fill1] });
    const dProg = K.val(0);
    const dFillPts = (f) => { const w = f <= 0.0005 ? 0 : Math.max(12, f * (1732 - 1397)); return mapPts([[1397, 1043], [1397 + w, 1043], [1394 + w, 1061], [1394, 1061]]); };
    // the action button: SKIP TASK (a weekly with rerolls) or CLAIM (a finished daily / special); hidden otherwise (11-04)
    const [sbx, sby] = M(1564.5, 1100);
    const sG = div(detN.el, "ts-grp"); sG.style.transformOrigin = `${sbx}px ${sby}px`;
    const sN = node(sG, { grow: 0.05 });
    const sRim = poly(sG, mapPts([[1457, 1073], [1672, 1073], [1663, 1127], [1458, 1127]]), C.green);
    poly(sG, mapPts([[1463, 1078], [1665, 1078], [1658, 1121], [1463, 1121]]), [C.green0, C.green1]);
    const sSure = poly(sG, mapPts([[1463, 1078], [1665, 1078], [1658, 1121], [1463, 1121]]), [C.sure0, C.sure1]); sSure.style.opacity = 0;
    const sLab = rtext(sG, "skip", "SKIP TASK", "#fff", { outline: [2.5, C.greenStroke] });
    const sure2 = K.val(0);
    // the reroll count badge on SKIP TASK (D9)
    const badge = div(sG, "ts-badge", MX(1640), MY(1060), 52, 30); badge.style.background = "#1d1f27"; badge.style.border = "2px solid #fff"; badge.style.fontSize = "20px"; badge.style.lineHeight = "26px";
    K.onRender(() => { sSure.style.opacity = sure2.v; sLab.style.textShadow = ring16(2.5, K.mix(C.greenStroke, C.sureStroke, sure2.v)).join(","); dFill.setPts(dFillPts(dProg.v)); });
    // the detail banner
    const dbPts = mapPts([[1269, 731], [1857, 739], [1852, 818], [1275, 829]]);
    const dBan = grp(detN.el, MX(1562), MY(780), { popK: 0.04 });
    poly(dBan.el, dbPts, [C.blue0, C.blue1], { shadow: "0 4px 8px rgba(0,0,0,.3)" });
    const dBanOff = stripes(dBan.el, dbPts);
    const dBanText = rtext(dBan.el, "dBanner", "WEEKLY", "#fff", { outline: [3.5, C.navy], shadow: `0 3px 0 ${C.navyShadow}` });
    const dBanTime = rtext(dBan.el, "dTime", "", "#fff", { outline: [3.5, C.navy], shadow: `0 3px 0 ${C.navyShadow}` });
    ui.detail = { n: detN, body: dBody, title: dTitle, task: dTask, count: dCount, prog: dProg, btn: { n: sN, el: sG, hit: sRim, lab: sLab, sure: sure2, badge, kind: null }, banText: dBanText, banTime: dBanTime };

    // ================= the close X =================
    const cg = div(root, "ts-grp"); cg.style.transform = `translate(${L.close.tx}px, ${L.close.ty}px) scale(${L.close.s})`;
    const [xx, xy] = M(1765, 331);
    const xG = div(cg, "ts-grp"); xG.style.transformOrigin = `${xx}px ${xy}px`;
    const xN = node(xG, { grow: 0.06 });
    const xRim = poly(xG, mapPts([[1701.7, 273.7], [1828, 277], [1823, 387], [1703, 388.7]]), C.red);
    poly(xG, mapPts([[1711.7, 283.7], [1818, 287], [1813, 378.7], [1713, 380]]), C.redFace);
    rtext(xG, "x", "X", "#fff", { shadow: "0 2px 0 rgba(90,6,32,.4)" });
    ui.close = { n: xN, el: xG, hit: xRim };

    // ================= coins + gems (the page's balances, the lobby's look; rewards fly into them: live E6 / E7, PLAN D14) =================
    const counters = {};
    if (!D.figma) {
      const pill = (key, x, icon, plus, val) => {
        const g = div(cg, "ts-grp"); g.style.transformOrigin = `${x + 104}px 196px`;
        const n = node(g, { grow: 0.04, popK: 0.12 });
        const p = div(g, "ts-abs", x, 170, 208, 52); p.style.borderRadius = "26px"; p.style.background = "rgba(20,22,30,.86)"; p.style.border = "2px solid rgba(255,255,255,.22)"; p.style.boxSizing = "border-box";
        const ic = img(g, icon, x + 5, 172, 48, 48); ic.style.objectFit = "contain";
        const num = div(g, "ts-txt", x + 58, 181, 112, 32); num.style.fontSize = "28px";
        img(g, plus, x + 167, 178, 34, 34);
        const v = K.val(val);
        K.onRender(() => (num.textContent = K.fmt(v.v)));
        counters[key] = { n, ic, num, v, el: g, hit: p };
      };
      pill("coins", 1196, "items/icon_coin.png", "items/plus_coin.png", D.coins);
      pill("gems", 1414, "items/icon_gem.png", "items/plus_gem.png", D.gems);
    }

    // ================= PASS: the season track (tier, XP, next reward; VIEW ALL opens the 19 tiers: PLAN D12) =================
    let pass = null;
    const trackCards = [];
    if (!D.figma && D.pass) {
      const PS = D.pass, PL = L.pass, compact = L.phone;
      const pg = div(root, "ts-grp"); pg.style.transform = `translate(${PL.tx}px, ${PL.ty}px) scale(${PL.s})`;
      const pN = grp(pg, 1500, 420, { popK: 0.03 });
      // ★ 11-17: the WEEKLY banner's twin, 297 px higher (Figma PASS Banner 2291:157 = WEEKLY Banner 2226:3033 − 297)
      const bpts = mapPts([[1269, 731], [1857, 739], [1852, 818], [1275, 829]]).map(([x, y]) => [x, y - 297]);
      if (!compact) {
        div(pN.el, "ts-panel", 1227, 345, 547, 203);
        if (TS.GRAIN.on) div(pN.el, "ts-grain", 1227, 345, 547, 203);
      }
      poly(pN.el, bpts, [C.blue0, C.blue1], { shadow: "0 4px 8px rgba(0,0,0,.3)" });
      const pOff = stripes(pN.el, bpts);
      rtext(pN.el, "dBanner", "PASS", "#fff", { dy: -297, outline: [3.5, C.navy], shadow: `0 3px 0 ${C.navyShadow}` });
      const tierT = rtext(pN.el, "dTime", "", "#fff", { dy: compact ? -292 : -297, outline: [3.5, C.navy], shadow: `0 3px 0 ${C.navyShadow}`, x: compact ? 1596 : null, scale: compact ? 0.72 : 1 });
      const xpF = K.val(PS.xp / PS.tierXp);
      let xpFill, xpLab, tag = null, tagN = null, view;
      if (!compact) {
        const port = img(pN.el, "items/portrait_koi.png", 1247, 381, 142, 142); port.style.borderRadius = "14px"; port.style.border = "3px solid rgba(255,255,255,.9)"; port.style.boxSizing = "border-box"; port.style.objectFit = "cover";
        const lab1 = div(pN.el, "ts-txt", 1410, 381, 340, 24); lab1.style.fontSize = "21px"; lab1.style.color = "#c9cbd6"; lab1.textContent = `NEXT REWARD · TIER ${PS.tier + 1}`;
        const nx = TS.TRACK[PS.tier], nm = nx[0] === "coins" ? `${K.fmt(nx[1])} coins` : nx[0] === "gems" ? `${nx[1]} gems` : TS.ITEM[nx[2]].name;
        const lab2 = div(pN.el, "ts-txt", 1410, 405, 345, 40); lab2.style.fontSize = "34px"; lab2.textContent = nm; lab2.style.textShadow = "0 2px 4px rgba(0,0,0,.35)";
        poly(pN.el, [[1413, 462], [1752, 462], [1749, 480], [1410, 480]], C.track2);
        xpFill = poly(pN.el, [[1413, 462], [1752, 462], [1749, 480], [1410, 480]], { h: [C.fill0, C.fill1] });
        xpLab = div(pN.el, "ts-txt", 1450, 438, 302, 22); xpLab.style.fontSize = "20px"; xpLab.style.color = "#9c9c9c"; xpLab.style.textAlign = "right";
        const tg = div(pN.el, "ts-grp"); tg.style.transformOrigin = "1492px 512px"; tagN = node(tg, { popK: 0.15 });
        tag = div(tg, "ts-badge", 1410, 492, 164, 40); tag.style.background = "#ffc83d"; tag.style.color = "#3a2a00"; tag.style.fontSize = "22px"; tag.style.lineHeight = "40px"; tag.style.boxShadow = "0 3px 0 rgba(0,0,0,.25)";
        // VIEW ALL (the frame's grey Refresh style)
        const vG = div(pN.el, "ts-grp"); vG.style.transformOrigin = "1677px 511px"; const vN = node(vG, { grow: 0.05 });
        const vRim = poly(vG, [[1598, 489], [1756, 489], [1751, 534], [1601, 532]], [C.rim0, C.rim1]);
        poly(vG, [[1605, 496], [1746, 496], [1742, 526], [1607, 525]], [C.face0, C.face1]);
        const vLab = div(vG, "ts-txt", 1598, 499, 158, 26); vLab.style.textAlign = "center"; vLab.style.fontSize = "24px"; vLab.textContent = "VIEW ALL"; vLab.style.textShadow = ring16(2.5, C.refreshStroke).join(",");
        view = { n: vN, hit: vRim, lab: vLab };
      } else {
        poly(pN.el, [[1243, 346], [1757, 349], [1757, 357], [1243, 354]], C.track2);
        xpFill = poly(pN.el, [[1243, 346], [1757, 349], [1757, 357], [1243, 354]], { h: [C.fill0, C.fill1] });
        const vG = div(pN.el, "ts-grp"); vG.style.transformOrigin = "1700px 326px"; const vN = node(vG, { grow: 0.05 });
        const vRim = poly(vG, [[1620, 303], [1770, 306], [1767, 344], [1622, 342]], [C.rim0, C.rim1]);
        const vLab = div(vG, "ts-txt", 1620, 311, 150, 26); vLab.style.textAlign = "center"; vLab.style.fontSize = "24px"; vLab.textContent = "VIEW ALL"; vLab.style.textShadow = ring16(2.5, C.refreshStroke).join(",");
        view = { n: vN, hit: vRim, lab: vLab };
      }
      const wFill = compact ? (f) => [[1243, 346], [1243 + 514 * f, 346 + 3 * f], [1243 + 514 * f, 354 + 3 * f], [1243, 354]] : (f) => [[1413, 462], [1413 + 339 * f, 462], [1410 + 339 * f, 480], [1410, 480]];
      const claimable = K.val(PS.tier - PS.claimed);
      K.onRender(() => {
        xpFill.setPts(wFill(Math.max(0.001, xpF.v)));
        tierT.textContent = `TIER ${PS.tier}/${PS.tiers}`;
        if (xpLab) xpLab.textContent = `${PS.xp} / ${PS.tierXp} XP`;
        if (tag) { const n = Math.round(claimable.b); tag.textContent = `${n} TO CLAIM`; }
      });
      if (tagN && PS.tier - PS.claimed <= 0) tagN.a.set(0);
      pass = { n: pN, off: pOff, view, xpF, claimable, tagN, compact,
        addXp: (x) => { PS.xp += x; if (PS.xp >= PS.tierXp) { PS.xp -= PS.tierXp; PS.tier += 1; claimable.set(claimable.b + 1); if (tagN) { tagN.a.to(1, 120); tagN.popIt(200); } }
          xpF.to(PS.xp / PS.tierXp, 400, "outCubic"); pN.popIt(200);
          const cur = trackCards[PS.tier]; if (cur) { cur.q.have = PS.xp; cur.q.countText = `TIER ${PS.tier + 1} · ${PS.xp}/${PS.tierXp} XP`; cur.ct.set(cur.countStr()); cur.prog.to(cur.frac(), 300, "outCubic"); } },
        claimed: () => { claimable.set(Math.max(0, claimable.b - 1)); if (tagN) { if (claimable.b <= 0) tagN.a.to(0, 160); else tagN.popIt(180); } } };
      // the 19 tiers, in the same cards, in the left panel's second view (VIEW ALL)
      TS.TRACK.forEach(([k, n, id], i) => {
        const tier = i + 1, yb = 452 + 123 * i;
        const name = k === "coins" ? `${K.fmt(n)} coins` : k === "gems" ? `${n} gems` : TS.ITEM[id].name;
        const cur = tier === PS.tier + 1;
        const q = { n: name, tier, tiles: [{ k, n, id }], have: cur ? PS.xp : 1, need: cur ? PS.tierXp : 1, countText: cur ? `TIER ${tier} · ${PS.xp}/${PS.tierXp} XP` : `TIER ${tier}`,
          state: tier <= PS.claimed ? "claimed" : tier <= PS.tier ? "done" : cur ? "open" : "locked", noBar: !cur && tier > PS.tier };
        trackCards.push(card(null, q, yb, "track", i, trackHost));
      });
    }
    ui.counters = counters; ui.pass = pass; ui.trackCards = trackCards;

    // ================= console glyphs (pad buttons on the actions) =================
    const glyphs = [];
    if (L.glyphs) {
      const gl = (parentEl, x, y, ch, col) => { const e = div(parentEl, "ts-glyph", x - 19, y - 19); e.textContent = ch; e.style.background = col; glyphs.push(e); return e; };
      gl(xG, MX(1700), MY(380), "B", "#d2343f");
      if (ui.refresh) gl(ui.refresh.el, MX(512), ui.refresh.center()[1] - 22, "X", "#2f7de1");
      gl(sG, MX(1676), MY(1120), "Y", "#e3a51a");
      if (pass && pass.view) { const e = div(pass.view.n.el, "ts-glyph", 1748, 478, null, null); e.textContent = "RT"; e.style.background = "#555b6e"; e.style.fontSize = "16px"; glyphs.push(e); }
      // LB / RB: jump between WEEKLY, DAILY and SPECIAL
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

    // ================= fx layer (floaters) =================
    const fx = div(root, "ts-abs", 0, 0, W, H); fx.style.pointerEvents = "none"; fx.style.zIndex = 40;
    const toCanvas = (el) => { const R0 = root.getBoundingClientRect(), k = R0.width / W, r = el.getBoundingClientRect(); return [(r.left - R0.left + r.width / 2) / k, (r.top - R0.top + r.height / 2) / k]; };
    function floater(x, y, text, color, size = 34) {
      const e = div(fx, "ts-float"); e.textContent = text; e.style.fontSize = size + "px"; e.style.color = color; e.style.textShadow = ring16(2.5, "#1b1b1b").join(",");
      const t0 = K.t; e.style.left = x - 200 + "px"; e.style.width = "400px"; e.style.textAlign = "center";
      K.onRender((t) => { const u = (t - t0) / 0.9; if (u < 0 || u > 1) { e.style.opacity = 0; return; } e.style.top = y - 20 - 60 * K.ease.outCubic(u) + "px"; e.style.opacity = u < 0.7 ? 1 : 1 - (u - 0.7) / 0.3; e.style.transform = `scale(${0.6 + 0.4 * K.ease.outBack(Math.min(1, u * 3))})`; });
    }

    function flyTo(x, y, file, ctr, amount) {
      if (!ctr) { floater(x, y, `+${K.fmt(amount)}`, "#ffffff"); return; }
      const [tx, ty] = toCanvas(ctr.ic), t0 = K.t, N = 4, from = ctr.v.b;
      for (let k = 0; k < N; k++) {
        const e = img(fx, file, x - 22, y - 22, 44, 44); e.style.opacity = 0;
        const d = 0.07 * k, dur = 0.55, mx = (x + tx) / 2 + (k - 1.5) * 30, my = Math.min(y, ty) - 120;
        K.onRender((t) => { const u = (t - t0 - d) / dur; if (u < 0 || u > 1) { e.style.opacity = 0; return; } const v = K.ease.inOutCubic(u);
          const px = (1 - v) * (1 - v) * x + 2 * (1 - v) * v * mx + v * v * tx, py = (1 - v) * (1 - v) * y + 2 * (1 - v) * v * my + v * v * ty;
          e.style.opacity = 1; e.style.transform = `translate(${px - x}px, ${py - y}px) scale(${1 - 0.35 * v})`; });
      }
      K.after(550, () => { ctr.n.popIt(200); ctr.v.set(from); ctr.v.to(from + amount, 450, "outCubic"); });
    }
    // a claim / a finished weekly pays: coins and gems fly into their counters, an item floats, the XP goes to PASS
    function payOut(c) {
      (c.tObjs || []).forEach((to) => { const [x, y] = toCanvas(to.bg), d = to.def;
        if (d.k === "coins") flyTo(x, y, "items/icon_coin.png", counters.coins, d.n);
        else if (d.k === "gems") flyTo(x, y, "items/icon_gem.png", counters.gems, d.n);
        else if (d.k === "item" || d.k === "title") floater(x, y, `+${TS.ITEM[d.id].name}`, "#e2c8ff", 28);
      });
      const xp = c.q.xp || ((c.q.tiles || []).find((t) => t.k === "xp") || {}).n;
      if (xp && pass) { const to = c.tObjs[c.tObjs.length - 1]; const [x, y] = toCanvas(to.bg); floater(x, y - 30, `+${xp} PASS XP`, "#7ee6ff", 28); K.after(500, () => pass.addXp(xp)); }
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
      ui.detail.banText.set(kind === "weekly" ? "WEEKLY" : kind === "daily" ? "DAILY" : "SPECIAL");
      ui.detail.title.set(q.title || q.n); ui.detail.task.set(q.line || TS.pays(q)); ui.detail.count.set(c.countStr());
      if (animate) { dProg.set(0); dProg.to(Math.min(1, q.have / q.need), 300, "outCubic", 60); } else dProg.set(Math.min(1, q.have / q.need));
      const b = detailButtonFor(c); const bt = ui.detail.btn;
      bt.kind = b;
      bt.lab.set(b === "claim" ? "CLAIM" : "SKIP TASK"); badge.style.display = b === "skip" && !D.figma ? "block" : "none"; badge.textContent = "x" + D.rerolls;
      return b;
    }
    // the countdowns tick once a second (TasksController: TextLabel.Text from the server clock; no motion at rest)
    K.onRender(() => {
      const e = elapsed();
      for (const tm of ui.timers) {
        const left = (tm.kind === "week" ? D.weekLeft : D.dayLeft) - e;
        tm.e.textContent = tm.kind === "week" ? fmtDays(left) : fmtHMS(left);
        tm.e.style.color = TS.WARN.on && tm.kind === "day" && left < 3600 ? C.warn : "#fff";
      }
      const sc = ui.sel;
      if (sc) { const wk = sc.sec === "weekly" || sc.q.per === "week"; dBanTime.textContent = fmtHMS((wk ? D.weekLeft : D.dayLeft) - e); }
    });

    // ================= motions (PLAN §5) =================
    const firstView = () => rows.filter((r) => MY(r.y0) - scroll.b < clipTop + viewH + 20);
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
        if (pass) { pass.n.a.set(0); pass.n.a.to(1, 200, "outQuad", 30); pass.n.dx.set(60); pass.n.dx.to(0, 280, "outCubic", 30); pass.off.set(60); pass.off.to(0, 420, "outCubic", 30); }
        Object.values(counters).forEach((ct, k) => { ct.n.a.set(0); ct.n.a.to(1, 160, "outQuad", 140 + 40 * k); ct.n.dy.set(-16); ct.n.dy.to(0, 220, "outCubic", 140 + 40 * k); });
      });
      if (TS.SHINE.on) K.at(t + 0.45, () => { if (ui.sel) { ui.sel.shX.set(-0.6); ui.sel.shX.to(1, 450, "inOutCubic"); } });
    };
    // M12 · close (X / B / Backspace / Esc): no wipe on the way out
    ui.close.go = (t) => K.at(t, () => {
      [listN, detN].forEach((n, k) => { n.a.to(0, 200, "inCubic"); n.dx.to(k ? 40 : -40, 200, "inCubic"); });
      xN.a.to(0, 160, "inCubic"); xN.s.to(0.8, 160, "inCubic");
      ovN.a.to(0, 200, "inCubic"); bgN.a.to(0, 220, "outQuad");
      if (pass) { pass.n.a.to(0, 200, "inCubic"); pass.n.dx.to(40, 200, "inCubic"); }
      Object.values(counters).forEach((ct) => ct.n.a.to(0, 160, "inCubic"));
      sbarA.to(0, 120);
    });
    // M2 · hover / pad focus on a card: the white outline + 1.5 % grow (not on the selected card: it keeps its yellow)
    ui.hoverCard = (t, c, on) => K.at(t, () => { c.hovA.to(on ? 1 : 0, 120, "outQuad"); c.cn.hov.to(on ? 1 : 0, 120, "outQuad"); });
    // M3 · select a card: the yellow outline moves, the shine crosses, the detail card swaps its content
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
    ui.scrollTo = (t, y, ms = 300) => K.at(t, () => { const A = act(), v = K.clamp(y, 0, A.max); A.val.to(v, ms, "outCubic"); sbarA.to(1, 120); K.after(ms + 700, () => { if (Math.abs(A.val.b - v) < 1) sbarA.to(0, 400); }); });
    // M13 · VIEW ALL: the list's rows fold away 20 ms apart, the title becomes REWARDS, the 19 tiers rise 30 ms apart (and back)
    ui.viewTrack = (t, on) => K.at(t, () => {
      if (!pass || (view === "track") === on) return;
      const outRows = on ? rows : trackHost.rows, inRows = on ? trackHost.rows : rows, outHost = on ? content : trackHost.el, inHost = on ? trackHost.el : content;
      const vis = (rs, sc) => rs.filter((r) => MY(r.y0) - sc < clipTop + viewH + 10 && MY(r.y0) + 115 - sc > clipTop);
      const ov = vis(outRows, on ? scroll.v : scroll2.v);
      ov.forEach((r, k) => { r.a.to(0, 120, "inQuad", 20 * k); r.dx.to(-20, 120, "inQuad", 20 * k); });
      if (pass.view) pass.view.n.tap();
      K.after(130 + 20 * ov.length, () => {
        outHost.style.opacity = 0; inHost.style.opacity = 1; view = on ? "track" : "list";
        outRows.forEach((r) => { r.a.set(1); r.dx.set(0); });
        const iv = vis(inRows, on ? scroll2.v : scroll.v);
        inRows.forEach((r) => r.a.set(iv.includes(r) ? 0 : 1));
        iv.forEach((r, k) => { r.dx.set(20); r.a.to(1, 200, "outCubic", 30 * k); r.dx.to(0, 200, "outCubic", 30 * k); });
        title.set(on ? "REWARDS" : "TASKS"); titleN.popIt(200);
        if (pass.view) pass.view.lab.textContent = on ? "TASKS" : "VIEW ALL";
        if (ui.refresh) ui.refresh.el.style.visibility = "visible";
      });
    });
    ui.scrollToCard = (t, c, ms) => ui.scrollTo(t, MY(c.yb + 44) - clipTop - viewH / 2, ms);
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
          if (c.sec === "weekly") {          // weekly quests pay the moment they finish (QuestService): rewards float, COMPLETE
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
    // M9 · CLAIM: press, rewards float up from the tiles, CLAIM pops out, CLAIMED + the card greys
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
    // the detail card's CLAIM (same as the card's)
    ui.detailPress = (t) => K.at(t, () => { sN.tap(); });
    // M7 · SKIP TASK: first press arms SURE? (2 s, as the live RESET), the second spends a Quest Reroll: the card flips to a new quest
    ui.skip = (t, nq) => K.at(t, () => {
      const bt = ui.detail.btn; sN.tap();
      if (!bt.armed) { bt.armed = true; bt.sure.to(1, 150, "outQuad"); bt.lab.set("SURE?"); badge.style.display = "none"; K.after(2000, () => { if (bt.armed) { bt.armed = false; bt.sure.to(0, 150, "outQuad"); bt.lab.set("SKIP TASK"); badge.style.display = "block"; } }); return; }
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
        else { badge.textContent = "x" + D.rerolls; const bn = badge._n || (badge._n = node(badge, { grow: 0, popK: 0.3 })); bn.popIt(200); }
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
          const nq = fresh[k % fresh.length]; Object.assign(c.q, nq); c.setTexts(c.q); c.prog.set(0);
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
    // targets for the demo cursor
    // demo cursor targets in STAGE px (works inside a device frame too)
    const stagePt = (el, fx = 0.5, fy = 0.5) => () => { const s = K.stage.getBoundingClientRect(), r = el.getBoundingClientRect(), kx = s.width / K.W, ky = s.height / K.H; return [(r.left - s.left + r.width * fx) / kx, (r.top - s.top + r.height * fy) / ky]; };
    ui.cardEl = (c) => stagePt(c.hit, 0.42, 0.5);
    ui.btnEl = (el) => stagePt(el);

    // rest state: the first weekly card selected (the frame), or opts.sel
    const s0 = opts.sel ? cardAt(opts.sel[0], opts.sel[1]) : ui.cards[0];
    if (s0) ui.setSel(s0);
    if (opts.scroll) scroll.set(K.clamp(opts.scroll, 0, maxScroll));
    if (opts.closed) { bgN.a.set(0); ovN.a.set(0); listN.a.set(0); detN.a.set(0); xN.a.set(0); if (pass) pass.n.a.set(0); Object.values(counters).forEach((ct) => ct.n.a.set(0)); }
    return ui;
  };

  // ---------- the lobby before / after (the lobby HUD capture; the PASS tab opens Missions = TASKS, D1) ----------
  TS.lobby = (parent, W, H, phone) => {
    const e = div(parent, "ts-abs", 0, 0, W, H); img(e, phone ? "lobby/lobby_polished_phone.jpg" : "lobby/lobby_polished.jpg", 0, 0, W, H, "ts-bg");
    const n = node(e, { grow: 0 });
    const btn = phone ? [714, 425] : [1198, 985];
    const glow = div(e, "ts-abs", btn[0] - 70, btn[1] - 70, 140, 140); glow.style.borderRadius = "50%"; glow.style.background = "radial-gradient(circle, rgba(255,255,255,.35), rgba(255,255,255,0) 70%)"; glow.style.opacity = 0;
    const gv = K.val(0); K.onRender(() => (glow.style.opacity = gv.v));
    return { n, btn, glowV: gv };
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
