// FinalInventory preview UI (roblox-ui-motion-plan). FI.build(parent, { mode, W, H, closed, safeScale, frame, popup, counts })
// draws the user's Figma frame "FInalInventory" (Splatoon UI › InkShot, GROUP 1606:1144) from its vector shapes (the cards,
// the crate pop-up's Box, the buttons, BACK: the Figma paths as SVG), its exported pictures (art/: the background, the Koi
// Crate, the Roblox top bar) and FredokaOne text (what the import turns Fredoka into). Board layouts (pc / console /
// ultrawide) are the frame position for position, measured from its Base Color corner (the board origin); touch layouts
// (phone / tablet) re-flow the same art (PLAN.md §6). Every motion of PLAN.md §5 is a call on the returned ui that a demo
// schedules with K.at; its numbers are the plan's numbers. Effects sit behind switches named after their Roblox switches
// (FI.INK.on = InventoryMotion.InkFx, FI.TEX.on = Textures, FI.SPLATS.on = CornerSplats, FI.CLICK.left = ClickSplatSide,
// FI.SELECT.mode = SelectSplat, FI.POP.from = PopFrom, FI.HIDE.on = HideUnusable). Worked examples:
// reference/shop/preview/shop.js, reference/missions/preview/missions.js, reference/final_settings/preview/settings.js
(() => {
  const FI = (window.FI = {});
  const ART = "fi/art/";   // (crate_opening copy of reference/final_inventory/preview, 2026-11-11: art lives in preview/fi/art)
  const C = (FI.C = { bg: "#ff5c5c", box: "#212121", contents: "#5ab2ff", buy: "#49f365", red: "#ff3d5e", x: "#f34949",
    sub: "#cfcfcf", green: "#49f365", dark: "#1f9c3c", gold: "#fcc604", blue: "#2e95fa", track: "#2e2e2e", owned: "#1b1b1b" });
  // the frame's five card colours (Rectangle 10895 face / Rectangle 10894 plate); the contents list uses the same five (★ D4)
  const RANK = (FI.RANK = [
    { key: "common", face: "#e9e9e9", plate: "#4d4d4d", label: "COMMON" },
    { key: "uncommon", face: "#01f511", plate: "#44be5a", label: "UNCOMMON" },
    { key: "rare", face: "#0192f5", plate: "#4467be", label: "RARE" },
    { key: "epic", face: "#bc01f5", plate: "#7844be", label: "EPIC" },
    { key: "legendary", face: "#f58f01", plate: "#c58c3c", label: "LEGENDARY" },
  ]);

  // ---------- the data: the frame's own copy (10 Koi Crate cards, PLAN.md §3 lists what the build changes) ----------
  // ★ picks applied 2026-11-04 (PLAN.md "★ picks applied"): D2 one card per item type you own, crates by value (Cosmic Vault
  // 6,000, Koi 5,000, Neon Arcade 3,000, Street Paint 1,500) then consumables; D4 each in one of your five colours (col = RANK
  // index); D5 live counts (a demo profile). odds = CrateConfig's tiers best first: [rank, %, skins, owned]; 12 skins = 4/3/2/1/2.
  const D = (FI.DATA = {
    coins: 143879, gems: 0,
    cards: [
      { key: "cosmic", name: "Cosmic Vault Crate", sub: "Weapon Skin Crate", art: "item_cosmic.png", col: 3, kind: "crate", count: 12,
        odds: [[4, 6, 2, 1], [3, 11, 1, 0], [2, 18, 2, 1], [1, 30, 3, 2], [0, 35, 4, 3]] },
      { key: "koi", name: "Koi Crate", sub: "Weapon Skin Crate", art: "crate_koi.png", col: 4, kind: "crate", count: 7,
        odds: [[4, 6, 2, 0], [3, 11, 1, 0], [2, 18, 2, 1], [1, 30, 3, 1], [0, 35, 4, 2]] },
      { key: "neon", name: "Neon Arcade Crate", sub: "Weapon Skin Crate", art: "item_neon.png", col: 1, kind: "crate", count: 3,
        odds: [[4, 4, 2, 0], [3, 8, 1, 0], [2, 15, 2, 0], [1, 28, 3, 1], [0, 45, 4, 2]] },
      { key: "street", name: "Street Paint Crate", sub: "Weapon Skin Crate", art: "item_street.png", col: 0, kind: "crate", count: 1,
        odds: [[4, 2, 2, 0], [3, 6, 1, 0], [2, 13, 2, 0], [1, 27, 3, 1], [0, 52, 4, 3]] },
      { key: "xp", name: "2× XP Boost", sub: "Doubles XP for 30 min", art: "item_xp.png", col: 2, kind: "use", count: 2, desc: ["Doubles XP", "30 min each use"] },
      { key: "coin", name: "2× Coin Boost", sub: "Doubles coins for 30 min", art: "item_coin.png", col: 2, kind: "use", count: 5, desc: ["Doubles coins", "30 min each use"] },
      { key: "reroll", name: "Quest Reroll", sub: "Swaps a weekly quest", art: "item_reroll.png", col: 2, kind: "use", count: 1, desc: ["Swaps one", "weekly quest"] },
    ],
  });
  D.demo = D.cards.map((c) => c.count);
  // today's InventoryModel.useCounts: x1, x5 once you own 5, and your max (up to 10) as the last button; never a button you can't use
  FI.useCounts = (n) => { if (n < 1) return []; const out = [1]; if (n >= 5) out.push(5); const m = Math.min(n, 10); if (m > 1 && m !== 5) out.push(m); return out; };

  // ---------- switches (PLAN.md §5a-§5d, §8) ----------
  const INK = (FI.INK = { on: true, TS: 4, size: 0.6, green: "#49f365", dark: "#1f9c3c", red: "#ff3d5e", gold: "#fcc604", blue: "#2e95fa" });
  const TEX = (FI.TEX = { on: true });        // InventoryMotion.Textures: the bold halftone on the selected card + the selected pop-up buttons
  FI.SPLATS = { on: true };                   // InventoryMotion.CornerSplats: corner splats + the pop-up's border splat
  FI.CLICK = { left: true };                  // ClickSplatSide = "Left": a click's splat sits at the button's left end (the user, 11-04)
  FI.SELECT = { mode: "click" };              // SelectSplat = "Click": a button's splat lands only when clicked (the user, 11-04); "hover" = the Shop's D7 look
  FI.POP = { from: "card" };                  // ★ D6: the pop-up grows out of the card you clicked; "centre" = it drops in at the centre
  FI.HIDE = { on: true };                     // ★ D8: only the amounts you can open show (today's useCounts); false = x1 x5 x10 always, unusable ones dark
  FI.DIM = { on: false };                     // ★ D28: no dim behind the pop-up (your frame has none)

  // ---------- the Figma shapes (SVG exports of FInalInventory's vectors; ox / oy = the shape's corner inside the SVG) ----------
  const SHAPES = {
    plate: { w: 270, h: 335, vw: 270, vh: 335, ox: 0, oy: 0, d: "M0 0H260L265 5L270 10V335H10L5 330L0 324.959V0Z" },
    face: { w: 262, h: 327, vw: 262, vh: 327, ox: 0, oy: 0, d: "M0 0H252.15L262 9.93921V327H9.84962L4.92481 322.06L0 317.121V0Z" },
    box: { w: 635.52, h: 308.16, vw: 659, vh: 332, ox: 11.52, oy: 7.68, d: "M11.52 7.67969H647.04L616.32 38.3997L647.04 17.2797V209.28L637.44 218.88L647.04 229.44V306.24L616.32 285.12L647.04 315.84H11.52L42.24 285.12L11.52 306.24V118.08L21.12 106.56L11.52 95.9997V17.2797L42.24 38.3997L11.52 7.67969Z" },
    b159: { w: 159, h: 50, vw: 171, vh: 62, ox: 6, oy: 2, d: "M6.65839 2L18.1667 2.99308L29.675 2.17691L41.1834 2.2734L52.6917 3.03329L64.2 2.59907L75.7083 3.4836L87.2212 2.90865L98.7295 2.92473L110.238 3.0936L121.746 3.05741L133.254 2.61113L144.763 2.977L156.271 3.08958L163.94 2.78803L164.869 13.0486L164.567 23.3091L164.089 33.5696L165 43.8342L163.798 51.0753L152.289 51.0954L140.781 51.7025L129.273 51.7708L117.764 51.5014L106.251 52L94.7431 51.3929L83.2347 51.8673L71.7264 50.6652L60.2181 51.0471L48.7098 50.5807L37.2014 50.8662L25.6886 50.9265L14.1803 50.9345L7.45207 51.3326L7.05072 41.0721L6.77113 30.8075L6.92896 20.547L6 10.2864L6.65839 2Z" },
    b75: { w: 75, h: 50, vw: 87, vh: 62, ox: 6, oy: 2, d: "M6.31056 2L11.739 2.99308L17.1675 2.17691L22.5959 2.2734L28.0244 3.03329L33.4528 2.59907L38.8813 3.4836L44.3119 2.90865L49.7403 2.92473L55.1688 3.0936L60.5972 3.05741L66.0257 2.61113L71.4541 2.977L76.8826 3.08958L80.5001 2.78803L80.9383 13.0486L80.7958 23.3091L80.5703 33.5696L81 43.8342L80.4328 51.0753L75.0043 51.0954L69.5759 51.7025L64.1474 51.7708L58.719 51.5014L53.2884 52L47.8599 51.3929L42.4315 51.8673L37.003 50.6652L31.5746 51.0471L26.1461 50.5807L20.7177 50.8662L15.2871 50.9265L9.85863 50.9345L6.68494 51.3326L6.49562 41.0721L6.36374 30.8075L6.43819 20.547L6 10.2864L6.31056 2Z" },
    back: { w: 265.29, h: 83.47, vw: 266, vh: 84, ox: 0, oy: 0, d: "M1.09854 0L20.3004 1.65793L39.5022 0.29534L58.7041 0.456435L77.9059 1.72506L97.1078 1.00013L116.31 2.47683L135.519 1.51698L154.721 1.54382L173.923 1.82574L193.125 1.76533L212.326 1.02027L231.528 1.63108L250.73 1.81903L263.526 1.31561L265.076 18.4454L264.572 35.5751L263.775 52.7048L265.294 69.8413L263.288 81.9301L244.086 81.9637L224.884 82.9772L205.682 83.0913L186.481 82.6416L167.271 83.4739L148.069 82.4604L128.868 83.2524L109.666 81.2455L90.4639 81.8831L71.262 81.1045L52.0602 81.5811L32.8508 81.6818L13.649 81.6952L2.4228 82.3597L1.75315 65.23L1.28664 48.0935L1.54999 30.9638L0 13.834L1.09854 0Z" },
  };
  const maskURL = (S) => `url("data:image/svg+xml;utf8,${encodeURIComponent(`<svg xmlns='http://www.w3.org/2000/svg' width='${S.vw}' height='${S.vh}' viewBox='0 0 ${S.vw} ${S.vh}'><path d='${S.d}' fill='white'/></svg>`)}")`;

  // ---------- geometry ----------
  // BOARD = the Figma frame in px from its Base Color corner. Card insides are in card px (the 270 x 335 plate at k = 1);
  // pop-up insides are in Box px (its 635.52 x 308.16 Box at k = 1). Splats are [cx, cy, w, h, Figma turn].
  const BOARD = {
    board: true, kind: "pc",
    // Splats Behind 1637:47: [w, h, turn]; centres = your spots (1700, 213), (1702, 913), (262, 896), kept relative to the grid's
    // corner cards (top-right of row 1's last, bottom-right of the last, bottom-left of the last row's first) so they follow a smaller grid
    behind: [[120, 120, 12], [159, 150, 10], [130, 130, -18]], perRow: 5,
    slot: (i) => [260 + 294 * (i % 5), 205 + 381 * Math.floor(i / 5)],
    card: { k: 1 }, nameFs: 20.6, subFs: 15.1, cntFs: 25,
    pop: { x: 656, y: 395, k: 1 },
    cur: {
      coin: { hold: [1439.6, 34.3, 192.4, 42.9], plus: [1593.3, 38.2, 34.7, 34.7], num: [1463.4, 34.3, 121.9, 42.8, 30], icon: [1414, 31, 49.5, 49.5, "icon_coin.png"] },
      gem: { hold: [1670.7, 33.1, 193.3, 43.1], plus: [1823.2, 36.9, 34.4, 34.4], num: [1705.2, 36.1, 101, 36, 30], icon: [1640, 24, 61, 61, "icon_gem.png"] },
    },
    back: { box: [17, 970, 265.29, 83.47], fs: 40 },
    topbar: [0, 0, 240, 64],
    empty: [260, 420, 1446, 200],
  };

  // touch layouts (PLAN.md §6): phone 1097 x 507 shown x1.75 (844 x 390 pt: 1 px = 0.77 pt); tablet 1067 x 800 (~ iPad, 1 px = 0.96 pt).
  // Phone: one row that scrolls sideways; tablet: your 2 x 5 grid at x0.7. Text >= 14 pt, buttons >= 44 pt.
  function touchGeom(W, H, kind, n = 10) {
    const ph = kind === "phone", u = ph ? 1 : 1.3;
    const cs = (ph ? 36 : 44) / 43, curH = ph ? 36 : 44, gemR = W - 10 * u, gemL = gemR - 180 * cs, coinR = gemL - 30 * u, coinL = coinR - 236 * cs, cy0 = ph ? 8 : 12;
    const cur = {
      coin: { hold: [coinL + 24 * cs, cy0, 212 * cs, curH], plus: [coinR - 40 * cs, cy0 + 4 * cs, 35 * cs, 35 * cs], num: [coinL + 50 * cs, cy0, 236 * cs - 96 * cs, curH, 26 * cs], icon: [coinL, cy0 - 2 * cs, 50 * cs, 50 * cs, "icon_coin.png"] },
      gem: { hold: [gemL + 26 * cs, cy0, 154 * cs, curH], plus: [gemR - 40 * cs, cy0 + 4 * cs, 35 * cs, 35 * cs], num: [gemL + 50 * cs, cy0, 180 * cs - 96 * cs, curH, 26 * cs], icon: [gemL - 12 * cs, cy0 - 10 * cs, 61 * cs, 61 * cs, "icon_gem.png"] },
    };
    if (ph) {
      const k = 0.9, step = 270 * k + 20, x0 = 44, y0 = 106, contentW = x0 + Math.max(4, n) * step - 20 + 30;
      return { board: false, kind, u, strip: true, stripY: [56, 432], contentW, maxScroll: Math.max(0, contentW - W),
        behind: [[80, 80, 12], [100, 94, 10], [86, 86, -18]], perRow: 999,
        slot: (i) => [x0 + i * step, y0], card: { k }, nameFs: 20, subFs: 18.2, cntFs: 23,
        pop: { k: 1.14, x: (W - 635.52 * 1.14) / 2, y: 110 }, cur, back: { box: [14, H - 70, 176, 58], fs: 27.7 }, topbar: [0, 0, 192, 51.2],
        empty: [40, 170, W - 80, 160] };
    }
    const k = 0.7, sx = 294 * k, sy = 381 * k, x0 = (W - (4 * sx + 270 * k)) / 2, y0 = 112;
    return { board: false, kind, u, strip: false,
      behind: [[90, 90, 12], [118, 111, 10], [98, 98, -18]], perRow: 5,
      slot: (i) => [x0 + sx * (i % 5), y0 + sy * Math.floor(i / 5)], card: { k }, nameFs: 15, subFs: 14.6, cntFs: 18,
      pop: { k: 1.1, x: (W - 635.52 * 1.1) / 2, y: (H - 308.16 * 1.1) / 2 + 6 }, cur, back: { box: [14 * u, H - 70 * u, 176 * u, 58 * u], fs: 27.7 * u }, topbar: [0, 0, 216, 57.6],
      empty: [60, 260, W - 120, 200] };
  }
  FI.touchGeom = touchGeom;

  // ---------- DOM helpers ----------
  const h = (tag, cls, parent) => K.h(tag, cls, parent);
  const place = (e, x, y, w, ht) => { e.style.left = x + "px"; e.style.top = y + "px"; if (w != null) e.style.width = w + "px"; if (ht != null) e.style.height = ht + "px"; return e; };
  const img = (parent, file, x = 0, y = 0, w = null, ht = null) => { const e = h("img", "fi-img", parent); e.src = ART + file; return place(e, x, y, w, ht); };
  const div = (parent, cls, x, y, w, ht) => place(h("div", cls || "fi-abs", parent), x, y, w, ht);
  const txt = (parent, s, box, fs, color = "#fff", align = "") => {
    const e = div(parent, "fi-txt" + (align ? " " + align : ""), box[0], box[1], box[2], box[3]);
    e.textContent = s; e.style.fontSize = fs + "px"; e.style.color = color; return e;
  };
  const bump = (q) => Math.sin(Math.PI * K.clamp(q));
  let uid = 0;
  // a Figma vector as SVG at (x, y) in its parent, scaled to (w, h); shadow = [dy, Figma radius, colour]
  function shape(parent, key, x, y, w, ht, fill, shadow) {
    const S = SHAPES[key], kx = w / S.w, ky = ht / S.h;
    const e = div(parent, "fi-shape", x, y, w, ht);
    e.innerHTML = `<svg width="${S.vw * kx}" height="${S.vh * ky}" viewBox="0 0 ${S.vw} ${S.vh}" preserveAspectRatio="none" style="position:absolute;left:${-S.ox * kx}px;top:${-S.oy * ky}px;overflow:visible"><path d="${S.d}" fill="${fill}"/></svg>`;
    if (shadow) e.firstChild.style.filter = `drop-shadow(0 ${shadow[0] * ky}px ${shadow[1] * 0.55 * ky}px ${shadow[2]})`;
    e.setFill = (c) => e.querySelector("path").setAttribute("fill", c);
    return e;
  }
  // the card's Shade: #151515 from clear at the top to solid at the bottom (the Figma gradient's stops)
  function shade(parent, x, y, w, ht) {
    const S = SHAPES.face, id = "shd" + uid++;
    const e = div(parent, "fi-shape", x, y, w, ht);
    const st = [[0.022, 0], [0.174, 0.15], [0.419, 0.43], [0.618, 0.67], [0.843, 0.99], [0.867, 1]].map(([p, a]) => `<stop offset="${p}" stop-color="#151515" stop-opacity="${a}"/>`).join("");
    e.innerHTML = `<svg width="${w}" height="${ht}" viewBox="0 0 ${S.vw} ${S.vh}" preserveAspectRatio="none" style="position:absolute;left:0;top:0"><defs><linearGradient id="${id}" x1="0" y1="0" x2="0" y2="1">${st}</linearGradient></defs><path d="${S.d}" fill="url(#${id})"/></svg>`;
    return e;
  }
  // the bold halftone (25 %, white) at the top-right of a shape, clipped by it: Card Texture / Buy Texture (§5c)
  function halftone(parent, key, w, ht, tw, th) {
    if (!TEX.on) return null;
    const S = SHAPES[key], kx = w / S.w, ky = ht / S.h;
    const e = div(parent, "fi-tex", w - tw, 0, tw, th), s = e.style;
    s.backgroundImage = `url(${ART}tex/tex_halftone_bold.png)`; s.backgroundSize = "cover"; s.backgroundPosition = "50% 50%"; s.backgroundRepeat = "no-repeat"; s.opacity = 0;
    s.webkitMaskImage = s.maskImage = maskURL(S); s.webkitMaskRepeat = s.maskRepeat = "no-repeat";
    s.webkitMaskSize = s.maskSize = `${S.vw * kx}px ${S.vh * ky}px`; s.webkitMaskPosition = s.maskPosition = `${-(w - tw) - S.ox * kx}px ${-S.oy * ky}px`;
    return e;
  }
  // one of your Map Voting splats (Splat Shape mask + Ink), centred at (cx, cy) in its parent, turned deg (Figma sign)
  const splatEl = (parent, cx, cy, w, ht, deg, color) => { const e = div(parent, "fi-splat", cx - w / 2, cy - ht / 2, w, ht); e.style.transform = `rotate(${-deg}deg)`; if (color) e.style.background = color; return e; };

  // one animated thing: alpha, offset, scale, turn (SelectedBuy's 2°), hover / press / pop
  function node(el, o = {}) {
    const n = { el, a: K.val(o.a != null ? o.a : 1), dx: K.val(0), dy: K.val(0), s: K.val(1), rot: o.rot || K.val(0), hov: K.val(0), press: K.val(0), pop: K.val(0), dim: K.val(0), popK: o.popK || 0.08, grow: o.grow != null ? o.grow : 0.05, sx: K.val(1), pk: o.pk || 0.06 };
    if (o.origin) el.style.transformOrigin = o.origin;
    K.onRender(() => {
      const sc = n.s.v * (1 + n.grow * n.hov.v - n.pk * n.press.v + n.popK * bump(n.pop.v));
      el.style.opacity = n.a.v * (1 - 0.45 * n.dim.v);
      el.style.transform = `translate(${n.dx.v}px, ${n.dy.v}px) rotate(${-n.rot.v}deg) scale(${sc * n.sx.v}, ${sc})`;
    });
    n.tap = () => { n.press.to(1, 60, "inQuad"); n.press.to(0, 140, "outBack", 60); };
    n.popIt = (ms = 220) => { n.pop.set(0); n.pop.to(1, ms, "outQuad"); };
    return n;
  }

  // ---------- ink: the game's InkSplat language (reference/ui_motion/PLAN.md §2.2), as FinalSettings, Missions and Shop ----------
  const PRE = { Splat: [0.2, 1.12, 0.09, 0.23, 24], Panel: [0.6, 1.04, 0.1, 0.24, 4], Stamp: [1.6, 0.96, 0.08, 0.18, 6], Dot: [0, 1.15, 0.06, 0.14, 0] };
  const q4 = (u) => 1 - Math.pow(1 - u, 4), c3 = (u) => 1 - Math.pow(1 - u, 3);
  FI.landS = (t, p) => { const [st, pk, pa, rest] = PRE[p]; if (t <= 0) return st; if (t < pa) return st + (pk - st) * q4(t / pa); if (t < rest) return pk + (1 - pk) * c3((t - pa) / (rest - pa)); return 1; };
  const landTurn = (t, p, sign) => sign * PRE[p][4] * (1 - q4(Math.min(1, Math.max(0, t) / PRE[p][3])));
  let inkSeed = 7;
  const rnd = () => ((inkSeed = (inkSeed * 16807) % 2147483647) / 2147483647);
  function makeFx(root, W, H) {
    const top = div(root, "fi-abs", 0, 0, W, H); top.style.pointerEvents = "none"; top.style.zIndex = 40;
    const k0 = () => root.getBoundingClientRect().width / W;
    const box = (el) => { const R0 = root.getBoundingClientRect(), k = R0.width / W, r = el.getBoundingClientRect(); return { x: (r.left - R0.left) / k, y: (r.top - R0.top) / k, w: r.width / k, h: r.height / k }; };
    function drops(cx, cy, r, n, color, o = {}) {
      const S = INK.size; r *= S; n = Math.max(2, Math.round(n * (0.5 + 0.5 * S)));
      for (let i = 0; i < n; i++) {
        const a = (i / n) * Math.PI * 2 + (rnd() - 0.5) * 0.7, d0 = 0.9 * r, dist = (0.15 + 0.45 * rnd()) * r * (o.spread || 1);
        const size = (o.size || 10) * (0.4 + 0.6 * S) * (0.6 + 0.8 * rnd()), sit = 0.35 + 0.2 * rnd(), t0 = K.t + (o.delay || 0);
        const e = div(top, "fi-drop", 0, 0, size, size); e.style.background = color; e.style.opacity = 0;
        let gone = false;
        K.onRender((t) => {
          if (gone) return;
          const u = (t - t0) / INK.TS; if (u < 0) return;
          if (u >= 0.25 + sit + 0.3) { gone = true; e.remove(); return; }
          const fly = 1 - Math.exp(-14 * u), x = cx + Math.cos(a) * (d0 + dist * fly), y = cy + Math.sin(a) * (d0 + dist * fly) + 14 * u * u;
          const str = 1 + 1.4 * Math.exp(-14 * u), dry = u > 0.25 + sit ? Math.min(1, (u - 0.25 - sit) / 0.3) : 0, sc = 1 - 0.6 * dry;
          e.style.transform = `translate(${x - size / 2}px, ${y - size / 2}px) rotate(${a}rad) scale(${str * sc}, ${sc})`;
          e.style.opacity = (1 - dry * dry) * fadeAll();
        });
      }
    }
    let fadeAll = () => 1;
    // a splat picture behind `target` (in its parent, just under it). kind: burst (press) | land (lands, holds, fades)
    function splat(target, color, o = {}) {
      const parent = o.parent || target.parentNode, before = o.before || target, k = k0();
      const rp = parent.getBoundingClientRect(), rt = target.getBoundingClientRect();
      const left = o.anchor === "left";
      const cx = (left ? rt.left + 0.12 * rt.height - rp.left : rt.left + rt.width / 2 - rp.left) / k, cy = (rt.top + rt.height / 2 - rp.top) / k;
      const sw = left ? ((o.size || 1.5) * (INK.size / 0.6) * rt.height) / k : ((o.size || 1.5) * INK.size * Math.max(rt.width, rt.height)) / k;
      const e = document.createElement("div"); e.className = "fi-ink"; parent.insertBefore(e, before);
      e.style.left = cx - sw / 2 + "px"; e.style.top = cy - sw / 2 + "px"; e.style.width = sw + "px"; e.style.height = sw + "px";
      e.style.background = color; e.style.opacity = 0;
      e.style.webkitMaskImage = e.style.maskImage = `url(${ART}ink/splat${1 + Math.floor(rnd() * 5)}.webp)`;
      const rot0 = rnd() * 360, t0 = K.t + (o.delay || 0);
      let gone = false;
      K.onRender((t) => {
        if (gone) return;
        const u = (t - t0) / INK.TS; if (u < 0) return;
        let sc, al = 1;
        if (u < 0.08) sc = 0.35 + 0.65 * q4(u / 0.08);
        else { const v = (u - 0.08) / 0.32; if (v >= 1) { gone = true; e.remove(); return; } sc = 1 + 0.12 * v; al = 1 - v * v; }
        e.style.opacity = al * (o.alpha || 1); e.style.transform = `rotate(${rot0}deg) scale(${sc})`;
      });
    }
    const centre = (t) => { const b = box(t); return [b.x + b.w / 2, b.y + b.h / 2, Math.max(b.w, b.h) / 2]; };
    const leftEnd = (t) => { const b = box(t); return [b.x + 0.12 * b.h, b.y + b.h / 2, b.h / 2]; };
    const pt = (t, anchor) => (anchor === "left" ? leftEnd(t) : centre(t));
    const live = (fn) => (...a) => { if (INK.on) fn(...a); };
    return {
      top, box, centre, setFade: (fn) => (fadeAll = fn),
      press: live((target, color = INK.green, n = 7, size = 1.5, anchor) => { const L = anchor === "left";
        splat(target, color, { size: L ? size * 1.15 : size, anchor }); const [x, y, r] = pt(target, anchor); drops(x, y, r * size * (L ? 1 : 0.55), n, color); }),
      flick: live((target, color = INK.green, n = 3, anchor) => { const [x, y, r] = pt(target, anchor); drops(x, y, Math.min(r, 70) * 0.9, n, color, { size: 7, spread: 0.6 }); }),
      spray: live((x, y, r, n, color = INK.green, delay = 0) => drops(x, y, r, n, color, { delay })),
    };
  }

  // a splat that lands (the kit's Stamp, at the ink's quarter pace) and stays, then dries when told: the count splats,
  // the X, the selected states' splats (click only), BACK's click splat
  function stayingSplat(el, deg, a0 = 0) {
    const S = { el, deg, a: K.val(a0), dry: K.val(0), t0: -1e9, sign: 1, k: 0, bumpV: K.val(0) };
    K.onRender((t) => { const u = (t - S.t0) / INK.TS, sc = INK.on && u >= 0 ? FI.landS(u, "Stamp") : 1, rot = INK.on && u >= 0 ? landTurn(u, "Stamp", S.sign) : 0;
      el.style.transform = `rotate(${-deg + rot}deg) scale(${sc * (1 - 0.15 * S.dry.v) * (1 + 0.15 * bump(S.bumpV.v))})`; el.style.opacity = S.a.v * (1 - S.dry.v); });
    // land in `color` (the button's own colour, the user's 11-04 rule), with `drops` droplets of the same colour
    S.land = (fx, drops = 3, color) => { if (color) el.style.background = color; S.k += 1; S.t0 = K.t; S.sign = rnd() < 0.5 ? -1 : 1; S.a.set(1); S.dry.set(0);
      if (drops && fx) { const c = fx.box(el); fx.spray(c.x + c.w / 2, c.y + c.h / 2, Math.max(c.w, c.h) * 0.32, drops, color || el.style.background || INK.green); } return S.k; };
    S.show = () => { S.t0 = -1e9; S.a.set(1); S.dry.set(0); };
    S.dryOut = (ms = 200) => S.dry.to(1, ms, "inQuad");
    // a click: land, hold, dry (Missions D24 / D26: 0.35 s, then 0.20 s Quad In)
    S.click = (fx, color, drops = 6, hold = 350) => { const k = S.land(fx, drops, color); K.after(hold, () => { if (S.k === k) S.dryOut(200); }); };
    S.bump = () => { S.bumpV.set(0); S.bumpV.to(1, 200, "outQuad"); };
    return S;
  }

  // a splat picture from the InkSplat kit at known parent-local coordinates (the pop-up's landing ink: it rides the
  // pop-up's own grow, so it is sized from the Box, not from a bounding box)
  function inkPic(parent, before, x, y, w, ht, color, o = {}) {
    if (!INK.on) return null;
    const e = document.createElement("div"); e.className = "fi-ink"; parent.insertBefore(e, before);
    place(e, x, y, w, ht); e.style.background = color; e.style.opacity = 0;
    e.style.webkitMaskImage = e.style.maskImage = `url(${ART}ink/splat${o.pic || 1 + Math.floor(rnd() * 5)}.webp)`;
    const rot0 = o.rot != null ? o.rot : 0, t0 = K.t + (o.delay || 0), pre = o.preset || "Panel", hold = o.hold != null ? o.hold : 0.25, fade = o.fade != null ? o.fade : 0.4;
    const S = { el: e, gone: false, dry: K.val(0) };
    K.onRender((t) => {
      if (S.gone) return;
      const u = (t - t0) / INK.TS; if (u < 0) return;
      const rest = PRE[pre][3]; let al = 1;
      const sc = FI.landS(u, pre);
      if (u > rest + hold) { const v = (u - rest - hold) / fade; if (v >= 1) { S.gone = true; e.remove(); return; } al = 1 - v * v; }
      e.style.opacity = al * (1 - S.dry.v) * (o.alpha || 1); e.style.transform = `rotate(${rot0}deg) scale(${sc})`;
    });
    return S;
  }

  // ---------- a crate card: plate + face (your five colours), Shade, the Selected look's halftone (Card Texture), the
  // crate picture, its name and subtitle, and your green count splat on the top-left corner ----------
  function buildCard(layer, i, G, count) {
    const d = D.cards[i], R = RANK[d.col], k = G.card.k, w = 270 * k, ht = 335 * k;
    const el = div(layer, "fi-abs", 0, 0, w, ht);
    shape(el, "plate", 0, 0, w, ht, R.plate, null);
    const face = shape(el, "face", 4 * k, 4 * k, 262 * k, 327 * k, R.face, [2, 6, "rgba(0,0,0,.35)"]);
    shade(el, 4 * k, 4 * k, 262 * k, 327 * k);
    const texHold = div(el, "fi-abs", 4 * k, 4 * k, 262 * k, 327 * k);
    const tex = halftone(texHold, "face", 262 * k, 327 * k, 143 * k, 144.5 * k);
    const artG = div(el, "fi-abs", 61 * k, 96 * k, 147.84 * k, 144.96 * k);
    img(artG, d.art, 0, 0, 147.84 * k, 144.96 * k);
    const name = txt(el, d.name, [0, 253 * k, w, 25 * k], G.nameFs, "#fff", "c");
    const sub = txt(el, d.sub, [0, 278 * k, w, 18 * k], G.subFs, C.sub, "c");
    // the count (your "Splat Bottom Right" + "x1"): it lands like a stamp on open, rolls when the count changes
    const cs = splatEl(el, 4.6 * k, 3.9 * k, 87.17 * k, 85.45 * k, 10.41, C.green);
    const cnt = stayingSplat(cs, 10.41, 1);
    const cg = div(el, "fi-abs", 4.5 * k - 45 * k, 4 * k - 18 * k, 90 * k, 36 * k);
    const cA = txt(cg, "x" + count, [0, 0, 90 * k, 36 * k], G.cntFs, "#fff", "c"), cB = txt(cg, "", [0, 0, 90 * k, 36 * k], G.cntFs, "#fff", "c"); cB.style.opacity = 0;
    const cN = node(cg, { origin: "50% 50%", popK: 0.15 });
    const n = node(el, { origin: "50% 50%", grow: 0.04, pk: 0.04 });
    const px = K.val(0), py = K.val(0), lift = K.val(0), sel = K.val(0), roll = K.val(0);
    K.onRender(() => {
      el.style.left = px.v + "px"; el.style.top = py.v + "px";
      artG.style.transform = `translateY(${-8 * k * lift.v}px)`;
      if (tex) tex.style.opacity = 0.25 * sel.v;
      face.firstChild.style.filter = `drop-shadow(0 ${(2 + 6 * lift.v) * k}px ${(3.3 + 6 * lift.v) * k}px rgba(0,0,0,${0.35 + 0.15 * lift.v}))`;
      const r = roll.v, hh = 20 * k; cA.style.opacity = 1 - r; cA.style.transform = `translateY(${-r * hh}px)`; cB.style.opacity = r; cB.style.transform = `translateY(${(1 - r) * hh}px)`;
    });
    Object.assign(n, { i, d, R, px, py, lift, sel, cnt, cN, count, name, sub, art: artG, w, h: ht, k, alive: true });
    n.setCount = (c) => { n.count = c; cB.textContent = "x" + c; roll.set(0); roll.to(1, 180, "outCubic"); cnt.bump(); K.after(200, () => { cA.textContent = "x" + c; roll.set(0); }); };
    n.setCountNow = (c) => { n.count = c; cA.textContent = "x" + c; };
    return n;
  }

  // ---------- a pop-up button: your flat Buy and its SelectedBuy (turned 2°, the halftone, your splat on its left end),
  // plus the WAIT state (today's spinner while the server answers) ----------
  function popBtn(parent, kind, label, fill, k, spl, color) {
    const w = (kind === "b159" ? 159 : 75) * k, ht = 50 * k;
    const g = div(parent, "fi-abs", 0, 229.48 * k, w, ht);
    const art = shape(g, kind, 0, 0, w, ht, fill, [4, 6, "rgba(0,0,0,.35)"]);
    const tex = halftone(g, kind, w, ht, 55.39 * k, 69.9 * k);
    const se = splatEl(g, spl[0] * k, spl[1] * k, spl[2] * k, spl[3] * k, spl[4], color);
    const sp = stayingSplat(se, spl[4], 0);
    const lA = txt(g, label, [0, 0, w, ht], 25 * k, "#fff", "c"), lB = txt(g, "", [0, 0, w, ht], 25 * k, "#fff", "c"); lB.style.opacity = 0;
    const spin = div(g, "fi-abs", w / 2 - 12 * k, ht / 2 - 12 * k, 24 * k, 24 * k);
    spin.style.border = `${3.5 * k}px solid rgba(255,255,255,.35)`; spin.style.borderTopColor = "#fff"; spin.style.borderRadius = "50%"; spin.style.boxSizing = "border-box"; spin.style.opacity = 0;
    const selV = K.val(0), wait = K.val(0), roll = K.val(0), rotV = K.val(0), px = K.val(0), dark = K.val(0);
    K.onRender((t) => {
      rotV.set(2 * selV.v * (1 - dark.v));
      if (tex) tex.style.opacity = 0.25 * selV.v * (1 - dark.v);
      const r = roll.v, hh = 22 * k;
      lA.style.opacity = (1 - r) * (1 - wait.v); lA.style.transform = `translateY(${-r * hh}px)`;
      lB.style.opacity = r * (1 - wait.v); lB.style.transform = `translateY(${(1 - r) * hh}px)`;
      lA.style.color = lB.style.color = K.mix("#ffffff", "#8f8f8f", dark.v);
      spin.style.opacity = wait.v; spin.style.transform = `rotate(${t * 540}deg)`;
      art.setFill(K.mix(fill, C.owned, dark.v));
      g.style.left = px.v + "px";
    });
    const n = node(g, { origin: "50% 50%", rot: rotV });
    Object.assign(n, { kind, w, h: ht, sp, selV, wait, roll, px, dark, color, label, isSel: false, on: false, shown: true });
    // select (hover / pad focus) = your SelectedBuy without its splat: turn 2° (0.14 s Back Out), halftone in (0.10 s), grow 5 %
    n.select = (on) => {
      if (n.on) on = true;   // CONTENTS stays selected while its list shows
      if (on === n.isSel) return; n.isSel = on;
      n.selV.to(on ? 1 : 0, on ? 140 : 100, on ? "outBack" : "outQuad"); n.hov.to(on ? 1 : 0, 100, "outQuad");
      if (FI.SELECT.mode === "hover") { if (on) sp.land(null, 0, color); else sp.dryOut(200); }
    };
    n.setLabel = (s, now) => { n.label = s; if (now) { lA.textContent = s; return; } lB.textContent = s; roll.set(0); roll.to(1, 180, "outCubic"); K.after(200, () => { lA.textContent = s; roll.set(0); }); };
    return n;
  }

  // ---------- the crate pop-up (your CrateOpening group): Box, the border splat, the red X, title, crate, owned count,
  // CONTENTS / x1 / x5 / x10, and the contents list (a stand-in in the same style, ★ D10) ----------
  function buildPop(root, G, fx) {
    const P = G.pop, k = P.k, W0 = 635.52 * k, H0 = 308.16 * k;
    const g = div(root, "fi-abs", P.x, P.y, W0, H0);
    const box = shape(g, "box", 0, 0, W0, H0, C.box, [3.84, 11.52, "rgba(0,0,0,.35)"]);
    const onB = FI.SPLATS.on ? splatEl(g, 8 * k, 295 * k, 104 * k, 104 * k, -40, C.green) : null;   // Splats On Border 1637:51
    const titleG = div(g, "fi-abs", 0, 0); const title = txt(titleG, "Koi Crate", [127.5 * k, 15 * k, 400 * k, 48 * k], 40 * k, "#fff", "c");
    const artL = div(g, "fi-abs", 0, 0, W0, H0);
    const artG = div(artL, "fi-abs", 253 * k, 73 * k, 147.84 * k, 144.96 * k); const artImg = img(artG, "crate_koi.png", 0, 0, 147.84 * k, 144.96 * k);
    const cntG = div(artL, "fi-abs", 227.5 * k, 170 * k, 200 * k, 42 * k); const cnt = txt(cntG, "x1", [0, 0, 200 * k, 42 * k], 35 * k, C.sub, "c");
    // the contents list: YOUR ODDS, best first (today's Minimal odds rows: tier, skins, owned, %), bars relative to the commonest
    const listL = div(g, "fi-abs", 0, 0, W0, H0);
    const artA = K.val(1), listA = K.val(0);
    K.onRender(() => { artL.style.opacity = artA.v; listL.style.opacity = listA.v; });
    const rows = D.cards[1].odds.map(([rk, pct, skins, owned], j) => {
      const R = RANK[rk], hR = 26 * k, rg = div(listL, "fi-abs", 44 * k, (72 + j * 29.5) * k, 548 * k, hR);
      const bar = div(rg, "fi-abs", 0, 2 * k, 7 * k, hR - 4 * k); bar.style.background = R.face; bar.style.borderRadius = 3 * k + "px";
      txt(rg, R.label, [18 * k, 0, 150 * k, hR], 20 * k, R.face);
      const sk = txt(rg, "", [172 * k, 1 * k, 190 * k, hR], 16 * k, C.sub);
      const tr = div(rg, "fi-track", 362 * k, 8 * k, 118 * k, 10 * k);
      const fill = div(tr, "fi-fill", 0, 0, 118 * k, 10 * k); fill.style.background = R.face; fill.style.right = "auto";
      const pc = txt(rg, "", [486 * k, 0, 62 * k, hR], 20 * k, "#fff", "r");
      const rn = node(rg); const fv = K.val(0);
      K.onRender(() => { fill.style.transform = `scaleX(${fv.v * rn.share})`; });
      // a crate's own odds: bars relative to its commonest tier
      rn.setOdds = (o, max) => { const [, p2, s2, ow] = o; sk.textContent = `${s2} skin${s2 > 1 ? "s" : ""} · ${ow} owned`; pc.textContent = p2 + "%"; rn.share = p2 / max; };
      rn.share = pct / 35;
      return Object.assign(rn, { fv });
    });
    rows.fill = (odds) => { const max = Math.max(...odds.map((o) => o[1])); odds.forEach((o, j) => rows[j].setOdds(o, max)); };
    rows.fill(D.cards[1].odds);
    // the buttons, with your drawn selected-state splats: CONTENTS's (60 x 57, 31°) and x1's (81 x 80, 32.5°)
    const btns = {
      contents: popBtn(g, "b159", "CONTENTS", C.contents, k, [-5.3, 30.9, 60.31, 57.18, 31], C.contents),
      b0: popBtn(g, "b75", "x1", C.buy, k, [-8.7, 28, 81.33, 79.73, 32.5], C.buy),
      b1: popBtn(g, "b75", "x5", C.buy, k, [-8.7, 28, 81.33, 79.73, 32.5], C.buy),
      b2: popBtn(g, "b75", "x10", C.buy, k, [-8.7, 28, 81.33, 79.73, 32.5], C.buy),
    };
    // a consumable's description, where CONTENTS is (your hidden "Description (consumable state)", ★ D3)
    const descG = div(g, "fi-abs", 56 * k, 229.48 * k, 159 * k, 50 * k);
    shape(descG, "b159", 0, 0, 159 * k, 50 * k, "#2e2e2e", null);
    const d1 = txt(descG, "", [0, 6 * k, 159 * k, 19 * k], 16 * k, C.sub, "c"), d2 = txt(descG, "", [0, 25 * k, 159 * k, 19 * k], 16 * k, C.sub, "c");
    const descN = node(descG, { origin: "50% 50%" }); descN.a.set(0);
    K.onRender(() => { descG.style.left = btns.contents.px.v + "px"; });   // it rides CONTENTS' spot, so the row's slide carries it
    descN.setText = (a, b) => { d1.textContent = a; d2.textContent = b; };
    // the red X (your Splat Bottom Right with its X, on the Box's top-right corner)
    const xg = div(g, "fi-abs", 637.3 * k - 60 * k, -0.6 * k - 60 * k, 120 * k, 120 * k);
    const xs = splatEl(xg, 60 * k, 60 * k, 117.68 * k, 115.36 * k, 10.41, C.x);
    const xSpl = stayingSplat(xs, 10.41, 1);
    txt(xg, "X", [0, 0, 120 * k, 120 * k], 35 * k, "#fff", "c");
    const xN = node(xg, { origin: "50% 50%" });
    const n = node(g, { origin: "50% 50%" });
    Object.assign(n, { g, box, onB, title, titleN: node(titleG), artL, artN: node(artG, { origin: "50% 50%" }), artImg, cnt, cntN: node(cntG, { origin: "50% 50%", popK: 0.12 }), listL, rows, xN, xSpl, btns, descN, W0, H0, k, P, artA, listA, open: false, card: -1, list: false });
    return n;
  }

  // the row of buttons: CONTENTS, then the amounts, centred on your row's centre (Box x 304), your gaps (64 after CONTENTS, 24 between)
  function rowLayout(k, amounts) {
    const n = amounts.length, total = 159 + (n ? 64 + n * 75 + (n - 1) * 24 : 0), x0 = 304 - total / 2;
    const xs = { contents: x0 * k };
    amounts.forEach((a, j) => (xs["b" + j] = (x0 + 159 + 64 + j * 99) * k));
    return xs;
  }

  // ---------- the screen ----------
  // opts: { mode: pc|console|ultrawide|phone|tablet, W, H, closed, safeScale, frame (your frame as drawn), counts, popup (card index open at build), empty }
  FI.build = (parent, opts) => {
    const mode = opts.mode || "pc", W = opts.W || 1920, H = opts.H || 1080, touch = mode === "phone" || mode === "tablet";
    const G = touch ? touchGeom(W, H, mode, opts.empty ? 0 : (opts.counts || D.demo).length) : BOARD;
    const frame = !!opts.frame;
    const counts = (opts.counts || D.demo).slice();   // frame: your frame with the picks (the same counts, 999,999 on the bars)
    const scr = div(parent, "fi-screen", 0, 0, W, H);
    const bgImg = img(scr, "bg_inv.jpg", 0, 0, W, H); bgImg.style.objectFit = "cover";   // Base Color #FF5C5C + Pattern (FInalInventory)
    let root, bs = 1, bx = 0, by = 0, ext = 0;
    if (G.board) {
      bs = Math.min(W / 1920, H / 1080) * (opts.safeScale || 1);
      bx = (W - 1920 * bs) / 2; by = (H - 1080 * bs) / 2; ext = bx / bs;
      root = div(scr, "fi-board", 0, 0, 1920, 1080);
      root.style.transform = `translate(${bx}px, ${by}px) scale(${bs})`;
    } else { root = div(scr, "fi-abs", 0, 0, W, H); root.style.transformOrigin = "50% 50%"; }
    const ui = { mode, G, scr, root, W, H, bs, touch, counts };
    const RW = G.board ? 1920 : W, RH = G.board ? 1080 : H;
    const fx = makeFx(root, RW, RH); ui.fx = fx;
    const A = (ui.A = { all: K.val(1), allS: K.val(1), bg: K.val(1) });
    fx.setFade(() => A.all.v);
    // edge pins (★ D16, as Missions D11 / Shop D13): on 21:9 BACK + the top bar stick left, the coins / gems right
    const pinL = opts.safeScale ? 0 : -ext, pinR = opts.safeScale ? 0 : ext;
    // touch (phone): the cards sit in one strip that scrolls sideways (M14), with soft ends (E8)
    let strip = root, stripClip = null;
    const scrollV = K.val(0);
    if (G.strip) {
      stripClip = div(root, "fi-clip", 0, G.stripY[0], W, G.stripY[1] - G.stripY[0]);
      const m = "linear-gradient(90deg, transparent 0, #000 22px, #000 calc(100% - 30px), transparent 100%)";
      stripClip.style.webkitMaskImage = stripClip.style.maskImage = m;
      strip = div(stripClip, "fi-abs", 0, -G.stripY[0], G.contentW, H);
      K.onRender(() => { strip.style.transform = `translateX(${-scrollV.v}px)`; });
    }
    const layer = (p, x = 0) => div(p, "fi-abs", x, 0);
    const behindL = layer(strip), gridL = layer(strip), leftL = layer(root, pinL), rightL = layer(root, pinR);
    // the corner splats: still, they arrive with the background; they frame the cards you have (none = nothing to frame)
    const behindN = [];
    if (FI.SPLATS.on && !opts.empty) G.behind.forEach(([w2, h2, deg]) => { const e = splatEl(behindL, 0, 0, w2, h2, deg, C.green); const px = K.val(0), py = K.val(0);
      K.onRender(() => { e.style.left = px.v - w2 / 2 + "px"; e.style.top = py.v - h2 / 2 + "px"; }); behindN.push({ e, px, py }); });
    const OFF = [[-6, 8], [-4, -8], [2, -25]];
    const spots = (n) => { const k = G.card.k, cw = 270 * k, ch = 335 * k, per = G.perRow || 5, last = n - 1, r0 = per * Math.floor(last / per);
      const tr = G.slot(Math.min(per - 1, last)), br = G.slot(last), bl = G.slot(r0);
      return [[tr[0] + cw + OFF[0][0] * k, tr[1] + OFF[0][1] * k], [br[0] + cw + OFF[1][0] * k, br[1] + ch + OFF[1][1] * k], [bl[0] + OFF[2][0] * k, bl[1] + ch + OFF[2][1] * k]]; };
    const placeSplats = (n, ms, delay = 0) => { if (!n) { behindN.forEach((b) => (b.e.style.display = "none")); return; }
      spots(n).forEach(([x, y], j) => { const b = behindN[j]; if (!b) return; if (ms) { b.px.to(x, ms, "outCubic", delay); b.py.to(y, ms, "outCubic", delay); } else { b.px.set(x); b.py.set(y); } }); };
    const tb = G.topbar, tbImg = img(touch ? root : leftL, "topbar.png", tb[0], tb[1], tb[2], tb[3]);   // Roblox draws its own top bar here

    // the cards
    const cards = (opts.empty ? [] : counts).map((c, i) => buildCard(gridL, i, G, c));
    const placeAt = (cd, j) => { const [x, y] = G.slot(j); cd.px.set(x); cd.py.set(y); cd.slot = j; };
    cards.forEach((cd, i) => placeAt(cd, i));
    placeSplats(cards.length);
    ui.cards = cards;
    let emptyN = null;
    if (opts.empty) {
      const E = G.empty, eg = div(gridL, "fi-abs", E[0], E[1], E[2], E[3]);
      const l1 = txt(eg, "No crates yet", [0, 0, E[2], E[3] * 0.32], (G.board ? 46 : 30), "#fff", "c");
      txt(eg, "They'll be in the Shop when it opens", [0, E[3] * 0.34, E[2], E[3] * 0.18], (G.board ? 24 : 18.2), "#ffe3e3", "c");
      const bw = 159 * (G.board ? 1.25 : 1), bh = 50 * (G.board ? 1.25 : 1.16), sb = div(eg, "fi-abs", E[2] / 2 - bw / 2, E[3] * 0.62, bw, bh);
      shape(sb, "b159", 0, 0, bw, bh, C.buy, [4, 6, "rgba(0,0,0,.35)"]); txt(sb, "SHOP", [0, 0, bw, bh], 25 * bh / 50, "#fff", "c");
      emptyN = node(eg); l1.style.textShadow = "0 4px 0 rgba(0,0,0,.25)";
    }

    // currency (coins + gems, each with its "+"), as LobbyHUDNewPolished / Missions / Shop
    const curs = {};
    for (const [kk, Cg] of Object.entries(G.cur)) {
      const g = div(rightL, "fi-abs", 0, 0);
      div(g, "fi-holder", ...Cg.hold);
      const ic = img(g, Cg.icon[4], Cg.icon[0], Cg.icon[1], Cg.icon[2], Cg.icon[3]);
      const num = txt(g, "", [Cg.num[0], Cg.num[1], Cg.num[2], Cg.num[3]], Cg.num[4], "#fff", "c");
      const pg = div(g, "fi-abs", ...Cg.plus); img(pg, kk === "coin" ? "plus_coin.png" : "plus_gem.png", 0, 0, Cg.plus[2], Cg.plus[3]);
      const plus = node(pg, { origin: "50% 50%" });
      const v = K.val(frame ? 999999 : kk === "coin" ? (opts.coins != null ? opts.coins : D.coins) : D.gems);
      const plusTxt = div(g, "fi-plus", Cg.icon[0] + Cg.icon[2] * 0.2, Cg.hold[1] + Cg.hold[3] + 6); plusTxt.style.fontSize = Cg.num[4] * 0.9 + "px"; plusTxt.style.opacity = 0;
      curs[kk] = Object.assign(node(g), { icon: ic, num, plus, v, bumpV: K.val(0), plusTxt, pt: K.val(0) });
      ic.style.transformOrigin = "50% 50%";
      K.onRender(() => { num.textContent = K.fmt(v.v); ic.style.transform = `scale(${1 + 0.18 * bump(curs[kk].bumpV.v)})`; num.style.transform = `scale(${1 + 0.08 * bump(curs[kk].bumpV.v)})`;
        const p = curs[kk].pt.v; plusTxt.style.opacity = p > 0 && p < 1 ? Math.min(1, p * 6) * (1 - Math.max(0, (p - 0.6) / 0.4)) : 0; plusTxt.style.transform = `translateY(${-22 * c3(p)}px)`; });
    }

    // BACK (your "Mechanic's Shack"), with its red click splat at the left end
    const BK = G.back.box, backG = div(leftL, "fi-abs", BK[0], BK[1], BK[2], BK[3]);
    const backSplat = FI.SPLATS.on ? stayingSplat(splatEl(backG, 0.075 * BK[3], BK[3] / 2, 1.43 * BK[3], 1.43 * BK[3], 9, C.red), 9) : null;
    shape(backG, "back", 0, 0, BK[2], BK[3], C.red, null);
    txt(backG, "BACK", [0, 0, BK[2], BK[3]], G.back.fs, "#fff", "c");
    const back = node(backG, { origin: "50% 50%" });

    // the pop-up (on top of the grid; its own dim switch, ★ D28 none)
    const dim = div(root, "fi-abs", -2000, -2000, RW + 4000, RH + 4000); dim.style.background = "#000"; dim.style.opacity = 0;
    const dimV = K.val(0);
    const pop = buildPop(root, G, fx); ui.pop = pop;
    pop.a.set(0); pop.g.style.pointerEvents = "none"; pop.g.style.zIndex = 30; dim.style.zIndex = 29;   // above the grid, the bars and the scroll bar
    let flash = [];

    // touch scroll bar under the strip
    if (G.strip) {
      const bar = div(root, "fi-scrollbar", 0, G.stripY[1] + 2, 40, 6);
      K.onRender(() => { const vis = W, tot = G.contentW, ww = Math.max(40, (vis * vis) / tot) - 20;
        bar.style.width = ww + "px"; bar.style.left = 10 + (G.maxScroll ? (scrollV.v / G.maxScroll) * (W - ww - 20) : 0) + "px"; bar.style.opacity = G.maxScroll ? 0.8 * A.all.v : 0; });
    }

    // console glyphs: B on BACK; A on the focused thing follows the ring
    const glyphs = [];
    if (mode === "console") {
      const gly = (p, t, x, y, sz, col) => { const g2 = div(p, "fi-glyph", x, y, sz, sz); g2.style.background = col; g2.style.fontSize = sz * 0.5 + "px"; g2.textContent = t; glyphs.push(g2); return g2; };
      gly(leftL, "B", BK[0] + BK[2] + 14, BK[1] + 20, 44, "#d8344e");
      const xg = gly(root, "X", 0, 0, 34, "#2f7de1"); xg.style.display = "none"; ui.xGlyph = xg;
    }
    const ring = div(root, "fi-ring", 0, 0, 10, 10); ring.style.opacity = 0; ring.style.zIndex = 50;
    const FR = { x: K.val(0), y: K.val(0), w: K.val(10), h: K.val(10), a: K.val(0) };
    K.onRender(() => { place(ring, FR.x.v - 8, FR.y.v - 8, FR.w.v + 16, FR.h.v + 16); ring.style.opacity = FR.a.v * A.all.v; });

    // the whole screen (close and hand-off fade everything, the ink included)
    K.onRender(() => {
      root.style.opacity = A.all.v;
      bgImg.style.opacity = A.bg.v;
      root.style.transform = G.board ? `translate(${bx + bs * 960 * (1 - A.allS.v)}px, ${by + bs * 540 * (1 - A.allS.v)}px) scale(${bs * A.allS.v})` : `scale(${A.allS.v})`;
      behindL.style.opacity = A.bg.v;
      fx.top.style.opacity = A.all.v;
      dim.style.opacity = dimV.v;
      for (const g2 of glyphs) g2.style.opacity = A.all.v * A.bg.v;
    });

    // ---------- lookups for demos ----------
    const rootXY = (el) => { const b = fx.box(el); return [b.x, b.y, b.w, b.h]; };
    ui.rootXY = rootXY;
    ui.el = { back: backG, coinPlus: curs.coin.plus.el, gemPlus: curs.gem.plus.el, coin: curs.coin.icon, gem: curs.gem.icon,
      card: (i) => cards[i].el, btn: (key) => pop.btns[key].el, x: pop.xN.el, box: pop.box };
    ui.nodes = { back, curs, cards, pop };

    // ---------- the pop-up's content for a card (title, art, count, the amounts you can open) ----------
    const amountsFor = (c) => (FI.HIDE.on ? FI.useCounts(c) : [1, 5, 10]);
    function fillPop(i, now = true) {
      const cd = cards[i]; pop.card = i; pop.title.textContent = cd.d.name; pop.artImg.src = ART + cd.d.art; pop.cnt.textContent = "x" + cd.count;
      const am = amountsFor(cd.count), xs = rowLayout(pop.k, am);
      pop.btns.contents.px.set(xs.contents);
      const use = cd.d.kind === "use"; pop.use = use;
      pop.btns.contents.shown = !use; pop.btns.contents.a.set(use ? 0 : 1); pop.descN.a.set(use ? 1 : 0);
      if (use) pop.descN.setText(cd.d.desc[0], cd.d.desc[1]); else pop.rows.fill(cd.d.odds);
      ["b0", "b1", "b2"].forEach((key, j) => {
        const b = pop.btns[key], show = j < am.length;
        b.shown = show; b.a.set(show ? 1 : 0); b.s.set(1); b.selV.set(0); b.isSel = false; b.hov.set(0); b.wait.set(0); b.sp.a.set(0);
        b.dark.set(!FI.HIDE.on && am[j] > cd.count ? 1 : 0);
        if (show) { b.setLabel("x" + am[j], true); b.px.set(xs[key]); }
      });
      pop.btns.contents.on = false; pop.btns.contents.selV.set(0); pop.btns.contents.isSel = false; pop.btns.contents.sp.a.set(0);
      pop.list = false; pop.listA.set(0); pop.artA.set(1); pop.rows.forEach((r) => r.a.set(0));
      return am;
    }
    // re-lay the buttons after the count changed (M12): labels roll, a button that is no longer usable shrinks out, the
    // row slides to its new centre (0.22 s Cubic Out), a new one pops in (UIScale 0 -> 1, 0.28 s Back Out + fade 0.12)
    function relayPop(c) {
      const am = amountsFor(c), xs = rowLayout(pop.k, am);
      pop.btns.contents.px.to(xs.contents, 220, "outCubic");
      ["b0", "b1", "b2"].forEach((key, j) => {
        const b = pop.btns[key], show = j < am.length;
        if (show && b.shown) { if (b.label !== "x" + am[j]) b.setLabel("x" + am[j]); b.px.to(xs[key], 220, "outCubic"); }
        else if (show && !b.shown) { b.shown = true; b.setLabel("x" + am[j], true); b.px.set(xs[key]); b.s.set(0); b.a.set(0); K.after(160, () => { b.s.to(1, 280, "outBack"); b.a.to(1, 120, "outQuad"); }); }
        else if (!show && b.shown) { b.shown = false; b.s.to(0.6, 160, "inCubic"); b.a.to(0, 160, "inCubic"); }
      });
    }

    // ---------- initial state ----------
    if (opts.closed) {
      cards.forEach((cd) => { cd.a.set(0); cd.dy.set(-14); cd.cnt.a.set(0); cd.cN.s.set(0.6); cd.cN.a.set(0); });
      if (emptyN) { emptyN.a.set(0); emptyN.dy.set(-14); }
      Object.values(curs).forEach((c) => { c.a.set(0); c.dy.set(-18); });
      back.a.set(0); back.dx.set(-46);
      A.all.set(1); A.bg.set(0);
    }
    if (opts.hidden) { A.all.set(0); A.bg.set(0); }
    if (opts.popup != null && cards[opts.popup]) {
      fillPop(opts.popup); pop.a.set(1); pop.open = true; cards[opts.popup].sel.set(1); dimV.set(FI.DIM.on ? 0.35 : 0);
    }

    // ---------- M1 open (after the SPAWN wipe reveals): the Mamba pace, cards 35 ms apart, done ≈ 0.6 s ----------
    ui.open = (t) => {
      K.at(t, () => {
        cards.forEach((cd, i) => {
          const d = 100 + 35 * i;
          cd.a.to(1, 150, "outQuad", d); cd.dy.to(0, 150, "outCubic", d);
          K.after(d + 80, () => cd.cnt.land(fx, 0, C.green));                               // I2: your count splat stamps in
          cd.cN.a.to(1, 100, "outQuad", d + 100); cd.cN.s.to(1, 180, "outBack", d + 100);  // its number pops
        });
        if (emptyN) { emptyN.a.to(1, 180, "outQuad", 120); emptyN.dy.to(0, 180, "outCubic", 120); }
        Object.values(curs).forEach((c, i) => { c.a.to(1, 160, "outQuad", 100 + 50 * i); c.dy.to(0, 160, "outCubic", 100 + 50 * i); });
        back.a.to(1, 150, "outQuad", 300); back.dx.to(0, 150, "outCubic", 300);
      });
    };

    // ---------- M2 hover / pad focus on a card: it grows 4 %, the crate lifts 8 px, your Selected look (the halftone) fades in ----------
    let hovered = null;
    const cardSel = (cd, on) => { if (!cd || !cd.alive) return; const keep = pop.open && pop.card === cd.i; cd.hov.to(on ? 1 : 0, 100, "outQuad"); cd.lift.to(on ? 1 : 0, on ? 120 : 100, on ? "outCubic" : "outQuad"); cd.sel.to(on || keep ? 1 : 0, 100, "outQuad"); };
    ui.hoverCard = (t, i) => K.at(t, () => { const cd = i == null ? null : cards[i]; if (hovered && hovered !== cd) cardSel(hovered, false); if (cd) cardSel(cd, true); hovered = cd; });

    // ---------- M3 press (every button): squash 0.94 (0.06 s) then back (0.14 s Back Out); its splat lands at its left end in its colour ----------
    ui.press = {
      back: () => { back.tap(); if (backSplat) backSplat.click(fx, C.red, 6); },
      plus: (kk) => { curs[kk].plus.tap(); fx.press(curs[kk].plus.el, kk === "coin" ? INK.gold : INK.blue, 6, 2.2); },
      btn: (key, drops = 6, hold = 350) => { const b = pop.btns[key]; b.tap(); if (FI.SPLATS.on) b.sp.click(fx, b.color, drops, hold); },
    };

    // ---------- M5 a card is clicked: its pop-up grows out of it (0.24 s Cubic Out) and lands on ink in the card's colours (I1) ----------
    const popTarget = (i) => { const cd = cards[i], b = fx.box(cd.el), P = pop.P; return [b.x + b.w / 2 - (P.x + pop.W0 / 2), b.y + b.h / 2 - (P.y + pop.H0 / 2)]; };
    ui.popOpen = (t, i) => {
      K.at(t, () => {
        const cd = cards[i]; cd.tap(); cardSel(cd, true); cd.sel.to(1, 100, "outQuad");
        const am = fillPop(i);
        pop.open = true; pop.g.style.pointerEvents = "auto";
        if (FI.POP.from === "card") { const [ox, oy] = popTarget(i); pop.dx.set(ox); pop.dy.set(oy); pop.s.set(0.4); pop.dx.to(0, 240, "outCubic"); pop.dy.to(0, 240, "outCubic"); pop.s.to(1, 240, "outCubic"); }
        else { pop.dx.set(0); pop.dy.set(-14); pop.s.set(0.94); pop.dy.to(0, 220, "outCubic"); pop.s.to(1, 220, "outCubic"); }
        pop.a.set(0); pop.a.to(1, 100, "outQuad");
        if (FI.DIM.on) dimV.to(0.35, 200, "outQuad");
        // the insides stack in: title, crate (a small pop), count, then the buttons 35 ms apart
        [[pop.titleN, 100], [pop.cntN, 160]].forEach(([p, d]) => { p.a.set(0); p.dy.set(-10); p.a.to(1, 150, "outQuad", d); p.dy.to(0, 150, "outCubic", d); });
        pop.artN.a.set(0); pop.artN.s.set(0.9); pop.artN.a.to(1, 120, "outQuad", 130); pop.artN.s.to(1, 200, "outBack", 130);
        const keys = (pop.use ? [] : ["contents"]).concat(am.map((_, j) => "b" + j));
        if (pop.use) { pop.descN.a.set(0); pop.descN.s.set(0.8); pop.descN.a.to(1, 120, "outQuad", 200); pop.descN.s.to(1, 180, "outBack", 200); }
        keys.forEach((key, j) => { const b = pop.btns[key]; const jj = j + (pop.use ? 1 : 0); b.a.set(0); b.s.set(0.8); b.a.to(1, 120, "outQuad", 200 + 35 * jj); b.s.to(1, 180, "outBack", 200 + 35 * jj); });
        // I1: the pop-up lands on two splats in the crate's colours (plate, then face) behind the Box; the splat's body sits
        // under the Box and its lobes peek out of the edges (1 + 0.6 x InkFx.Size wide, 1 + 0.8 x Size tall: 1.36 x 1.48 at 0.6)
        flash.forEach((f) => f && (f.gone = true, f.el.remove())); flash = [];
        const W0 = pop.W0, H0 = pop.H0, R = cd.R, fw = W0 * (1 + 0.6 * INK.size), fh = H0 * (1 + 0.8 * INK.size);
        flash.push(inkPic(pop.g, pop.box, (W0 - fw) / 2, (H0 - fh) / 2, fw, fh, R.plate, { rot: 0, pic: 2, delay: 0.02 }));
        flash.push(inkPic(pop.g, pop.box, (W0 - fw * 0.94) / 2, (H0 - fh * 0.94) / 2, fw * 0.94, fh * 0.94, R.face, { rot: 180, pic: 4, delay: 0.02 + 0.05 * INK.TS }));
        K.after(120, () => pop.xSpl.land(fx, 4, C.x));   // the X stamps in
      });
    };
    // ---------- M8 close the pop-up (X, B, Backspace): the X's splat re-lands, then the pop-up shrinks back into its card (0.18 s Cubic In) ----------
    ui.popClose = (t, viaX = true) => {
      K.at(t, () => { if (viaX) { pop.xN.tap(); pop.xSpl.land(fx, 6, C.x); } });
      K.at(t + (viaX ? 0.06 : 0), () => {
        const i = pop.card, cd = cards[i];
        if (FI.POP.from === "card" && cd && cd.alive) { const [ox, oy] = popTarget(i); pop.dx.to(ox, 180, "inCubic"); pop.dy.to(oy, 180, "inCubic"); pop.s.to(0.4, 180, "inCubic"); }
        else { pop.dy.to(-10, 160, "inCubic"); pop.s.to(0.96, 160, "inCubic"); }
        pop.a.to(0, 180, "inCubic"); dimV.to(0, 180, "inQuad");
        flash.forEach((f) => f && f.dry.to(1, 200, "inQuad"));
        Object.values(pop.btns).forEach((b) => { b.select(false); });
        pop.open = false; pop.g.style.pointerEvents = "none";
        if (cd && cd.alive && hovered !== cd) cd.sel.to(0, 100, "outQuad");
      });
    };
    // ---------- M6 select a pop-up button (hover / pad focus) = your SelectedBuy: turn 2°, halftone, grow 5 %; no ink ----------
    let selBtn = null;
    ui.selectBtn = (t, key) => K.at(t, () => { const b = key ? pop.btns[key] : null; if (selBtn && selBtn !== b) selBtn.select(false); if (b) b.select(true); selBtn = b; });
    // ---------- M7 CONTENTS (a toggle): the crate gives way to its odds list, rows 35 ms apart, the bars fill; again = back ----------
    ui.contents = (t) => K.at(t, () => {
      const b = pop.btns.contents; ui.press.btn("contents");
      pop.list = !pop.list; b.on = pop.list;
      if (pop.list) {
        b.select(true);
        pop.artA.to(0, 80, "linear"); pop.listA.set(1);
        pop.rows.forEach((r, j) => { r.a.set(0); r.dy.set(-14); r.fv.set(0); r.a.to(1, 150, "outQuad", 60 + 35 * j); r.dy.to(0, 150, "outCubic", 60 + 35 * j); r.fv.to(1, 300, "outCubic", 140 + 35 * j); });
      } else {
        if (selBtn !== b) b.select(false);
        pop.rows.forEach((r) => r.a.to(0, 80, "linear"));
        pop.artA.to(1, 120, "outQuad", 60);
        pop.artN.s.set(0.9); pop.artN.s.to(1, 200, "outBack", 60);
      }
    });
    // ---------- M9 open N: the button squashes, its green splat lands with 10 drops and holds, the spinner while the
    // server answers; at CrateResult Ok the Inventory hands off to today's crate frame (it fades, 0.20 s Cubic In) ----------
    ui.openCrates = (t, key, okAfter = 0.25) => {
      K.at(t, () => { const b = pop.btns[key]; ui.press.btn(key, 10, 1200); b.wait.to(1, 120, "outQuad", 60); });
      K.at(t + okAfter, () => { A.all.to(0, 200, "inCubic"); A.allS.to(0.985, 200, "inCubic"); A.bg.to(0, 220, "inCubic"); });
    };
    // ---------- M10 back from the crate frame (Done): no wipe (today's); the Inventory fades in with the pop-up still on
    // that crate; +0.25 the counts roll, the buttons re-lay, the refund counts up; none left: the pop-up closes, the card leaves ----------
    ui.returnFrom = (t, i, newCount, refund = 0) => {
      K.at(t, () => { A.all.set(0); A.allS.set(0.985); A.bg.set(0); A.all.to(1, 200, "outQuad"); A.allS.to(1, 220, "outCubic"); A.bg.to(1, 200, "outQuad");
        Object.values(pop.btns).forEach((b) => { b.wait.set(0); b.sp.a.set(0); b.selV.set(0); b.isSel = false; b.hov.set(0); b.press.set(0); }); selBtn = null; });
      K.at(t + 0.25, () => {
        const cd = cards[i];
        if (newCount > 0) { cd.setCount(newCount); pop.cnt.textContent = "x" + newCount; pop.cntN.popIt(200); relayPop(newCount); }
        else { cd.setCount(0); pop.cnt.textContent = "x0"; relayPop(0); }
        if (refund) ui.coinsUp(0.1, refund, true);
      });
      if (newCount <= 0) { ui.popClose(t + 0.75, false); ui.removeCard(t + 0.98, i); }
    };
    // ---------- M11 a stack runs out: the card shrinks and fades (0.18 s Cubic In), its splat dries; the cards after it slide back one place ----------
    ui.removeCard = (t, i) => K.at(t, () => {
      const cd = cards[i]; cd.alive = false; cd.s.to(0.85, 180, "inCubic"); cd.a.to(0, 180, "inCubic"); cd.cnt.dryOut(300); cd.cN.a.to(0, 150, "inQuad");
      let n = 0;
      cards.filter((c) => c.alive && c.slot > cd.slot).sort((a, b) => a.slot - b.slot).forEach((c) => {
        const j = c.slot - 1, [x, y] = G.slot(j); c.slot = j;
        c.px.to(x, 220, "outCubic", 120 + 30 * n); c.py.to(y, 220, "outCubic", 120 + 30 * n); n++;
      });
      placeSplats(cards.filter((c) => c.alive).length, 220, 120 + 30 * Math.max(0, n - 1));   // the corner splats follow the last card
    });
    // ---------- M12 crates arrive (a reward, a purchase): the count rolls up, the splat bumps, a green dot; an open pop-up re-lays ----------
    ui.gain = (t, i, newCount) => K.at(t, () => {
      const cd = cards[i]; cd.setCount(newCount); const c = fx.box(cd.cnt.el); fx.spray(c.x + c.w / 2, c.y + c.h / 2, c.w * 0.35, 3, C.green);
      if (pop.open && pop.card === i) { pop.cnt.textContent = "x" + newCount; pop.cntN.popIt(200); relayPop(newCount); }
    });
    // coins count up (a duplicate's refund): +N, the icon bumps, a gold dot (E7, I9)
    ui.coinsUp = (delayS, amount, inEvent) => {
      const go = () => { const c = curs.coin; c.plusTxt.textContent = "+" + K.fmt(amount); c.pt.set(0); c.pt.to(1, 900, "linear");
        c.v.to(c.v.b + amount, 600, "outCubic"); c.bumpV.set(0); c.bumpV.to(1, 160, "outQuad"); K.after(450, () => { c.bumpV.set(0); c.bumpV.to(1, 160, "outQuad"); });
        if (INK.on) { const b = fx.box(c.icon); fx.spray(b.x + b.w / 2, b.y + b.h / 2, b.w * 0.6, 3, INK.gold); } };
      if (inEvent) K.after(delayS * 1000, go); else K.at(delayS, go);
    };

    // ---------- M13 close (BACK, B, Backspace): the cards fold up from the bottom (20 ms apart), then everything fades ----------
    ui.close = (t) => {
      K.at(t, () => {
        const its = cards.filter((c) => c.alive).slice().reverse();
        its.forEach((r, i) => { r.a.to(0, 90, "inQuad", 20 * i); r.dy.to(-10, 90, "inQuad", 20 * i); });
        const d = 20 * its.length + 40;
        A.all.to(0, 200, "inCubic", d); A.allS.to(0.985, 200, "inCubic", d); A.bg.to(0, 220, "inCubic", d);
      });
    };
    ui.hover = { back: (on) => back.hov.to(on ? 1 : 0, 100, "outQuad"), plus: (kk, on) => curs[kk].plus.hov.to(on ? 1 : 0, 100, "outQuad"), x: (on) => pop.xN.hov.to(on ? 1 : 0, 100, "outQuad") };
    // ---------- M14 touch scroll ----------
    ui.scrollTo = (t, x, ms = 520) => K.at(t, () => scrollV.to(K.clamp(x, 0, G.maxScroll || 0), ms, "outCubic"));
    ui.maxScroll = () => G.maxScroll || 0;
    // ---------- E9 gamepad focus ring (glides 120 ms); a focused pop-up button is selected (SelectedBuy) ----------
    ui.focus = (t, target, sel, show = true) => K.at(t, () => {
      const el = typeof target === "function" ? target() : target, [x, y, w, hh] = rootXY(el);
      const first = FR.a.v < 0.05, ms = first ? 0 : 120;
      FR.x.to(x, ms, "outCubic"); FR.y.to(y, ms, "outCubic"); FR.w.to(w, ms, "outCubic"); FR.h.to(hh, ms, "outCubic"); FR.a.to(show ? 1 : 0, 120);
      if (sel && sel.card != null) { const cd = cards[sel.card]; if (hovered && hovered !== cd) cardSel(hovered, false); cardSel(cd, true); hovered = cd; }
      if (sel && sel.btn !== undefined) { const b = sel.btn ? pop.btns[sel.btn] : null; if (selBtn && selBtn !== b) selBtn.select(false); if (b) b.select(true); selBtn = b; }
    });
    ui.glyphs = glyphs; ui.scrollV = scrollV; ui.fillPop = fillPop;
    return ui;
  };

  // ---------- SPAWN splat wipe (the existing UiScreens.OpenWipe, approximated): ink lands, holds, a splat hole opens ----------
  function splatD(n, seed) {
    let s = seed; const r = () => ((s = (s * 16807) % 2147483647) / 2147483647);
    const p = [];
    for (let i = 0; i < n; i++) { const a = (i / n) * Math.PI * 2; let rr = 0.8 + 0.16 * r(); if (i % 2 === 0) rr += 0.16 + 0.14 * r(); p.push([Math.cos(a) * rr, Math.sin(a) * rr]); }
    const m = (a, b) => [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2];
    let d = `M${m(p[n - 1], p[0]).map((v) => v.toFixed(4)).join(" ")}`;
    for (let i = 0; i < n; i++) { const q = p[i], nx = m(q, p[(i + 1) % n]); d += ` Q${q[0].toFixed(4)} ${q[1].toFixed(4)} ${nx[0].toFixed(4)} ${nx[1].toFixed(4)}`; }
    return d + " Z";
  }
  FI.wipe = (parent, W, H, t0, color = "#9be22d", opts = {}) => {
    const NS = "http://www.w3.org/2000/svg", id = "wipe" + uid++;
    const svg = document.createElementNS(NS, "svg");
    svg.setAttribute("width", W); svg.setAttribute("height", H); svg.style.position = "absolute"; svg.style.left = "0"; svg.style.top = "0"; svg.style.zIndex = 60;
    const Dd = splatD(26, 11), drops = [[0.62, -0.5, 0.09], [-0.7, 0.4, 0.07], [0.75, 0.45, 0.06], [-0.4, -0.72, 0.05], [0.1, 0.85, 0.06]];
    svg.innerHTML = `<defs><mask id="${id}"><rect width="${W}" height="${H}" fill="#fff"/><g id="${id}h"><path d="${Dd}" fill="#000"/></g></mask></defs>
      <g id="${id}l" fill="${color}"><path d="${Dd}"/>${drops.map((d) => `<circle cx="${d[0]}" cy="${d[1]}" r="${d[2]}"/>`).join("")}</g>
      <rect id="${id}r" width="${W}" height="${H}" fill="${color}" mask="url(#${id})"/>`;
    parent.appendChild(svg);
    const land = svg.querySelector(`#${id}l`), hole = svg.querySelector(`#${id}h`), rect = svg.querySelector(`#${id}r`);
    const cx = opts.cx != null ? opts.cx : W / 2, cy = opts.cy != null ? opts.cy : H / 2, R = Math.hypot(W, H) * 0.62;
    const L = K.val(0), Hh = K.val(0), on = K.val(0);
    K.onRender(() => {
      svg.style.opacity = on.v;
      land.setAttribute("transform", `translate(${cx} ${cy}) scale(${R * L.v}) rotate(${-14 + 14 * L.v})`);
      land.style.opacity = Hh.v > 0 ? 0 : 1; rect.style.opacity = Hh.v > 0 ? 1 : 0;
      hole.setAttribute("transform", `translate(${W / 2} ${H / 2}) scale(${R * 1.15 * Hh.v}) rotate(${20 * Hh.v})`);
    });
    const hold = opts.hold != null ? opts.hold : 0.35;
    K.at(t0, () => { on.set(1); L.set(0); L.to(1, 450, "outCubic"); });
    K.at(t0 + 0.45 + hold, () => { Hh.set(0.001); Hh.to(1, 650, "inCubic"); });
    K.at(t0 + 0.45 + hold + 0.65, () => on.set(0));
    return { coverAt: t0 + 0.45, revealAt: t0 + 0.45 + hold };
  };

  // ---------- device frames (the screen is built at the device's logical size, then shown scaled) ----------
  FI.device = (stage, kind, label) => {
    const spec = {
      pc: { W: 1920, H: 1080, x: 0, y: 0, dw: 1920, dh: 1080 },
      console: { W: 1920, H: 1080, x: 0, y: 0, dw: 1920, dh: 1080 },
      phone: { W: 1097, H: 507, dw: 1730, dh: 800, r: 70, b: 22 },
      tablet: { W: 1067, H: 800, dw: 1160, dh: 870, r: 46, b: 26 },
      ultrawide: { W: 2520, H: 1080, dw: 1840, dh: 789, r: 16, b: 14 },
    }[kind];
    if (spec.x == null) { spec.x = (1920 - spec.dw) / 2; spec.y = (1080 - spec.dh) / 2 + (label ? 10 : 0); }
    if (kind !== "pc" && kind !== "console") {
      div(stage, "fi-backdrop", 0, 0);
      const fr = div(stage, "fi-device", spec.x - spec.b, spec.y - spec.b, spec.dw + 2 * spec.b, spec.dh + 2 * spec.b); fr.style.borderRadius = spec.r + "px";
      if (label) { const l = K.h("div", "fi-devlabel", stage); l.textContent = label; place(l, spec.x, spec.y + spec.dh + spec.b + 14); l.style.width = spec.dw + "px"; l.style.textAlign = "center"; }
    }
    const el = div(stage, "fi-abs", spec.x, spec.y, spec.W, spec.H);
    el.style.transformOrigin = "0 0"; el.style.transform = `scale(${spec.dw / spec.W}, ${spec.dh / spec.H})`;
    if (kind === "phone" || kind === "tablet") { el.style.borderRadius = spec.r - spec.b + "px"; el.style.overflow = "hidden"; }
    return { el, W: spec.W, H: spec.H, zoom: spec.dw / spec.W, x: spec.x, y: spec.y };
  };
})();
