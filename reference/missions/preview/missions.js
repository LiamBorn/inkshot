// Missions preview UI (roblox-ui-motion-plan). MS.build(parent, { mode, page }) makes the Missions screen out of the
// exported Figma art (art/) + FredokaOne text. Board layouts (pc / console / ultrawide) use the user's Figma frame
// "FinalChallanges" (Splatoon UI › InkShot, GROUP 1598:407; since 2026-11-04, replacing "Challenges" 1572:2115) exactly,
// measured from its Base Color corner (the board origin); touch layouts (phone / tablet) re-flow the
// same art (PLAN.md §6). Every motion in PLAN.md §5 is a call on the returned ui that a demo schedules with K.at, and
// its numbers are the plan's numbers. Effects sit behind switches named after their Roblox switches (MS.INK.on = InkFx,
// MS.TEX.on = Textures, MS.SPLATS.on = CornerSplats). Worked example: reference/final_settings/preview/settings.js
(() => {
  const MS = (window.MS = {});
  const ART = "art/";
  const FK = 1;   // CSS px = Figma px (Roblox TextSize is 1.155 x this: TextSize measures the line, not the em; PLAN §3)
  const C = (MS.C = { green: "#49f365", gold: "#ffc24a", red: "#ff3d5e", pink: "#f3496e", card: "#282828", cardHi: "#343434",
    dark: "#262626", grey: "#9a9a9a", tabGrey: "#c8c8c8", gem: "#3aa8ff" });

  // ---------- the data: the game's real quest lines in place of the reference game's copy (PLAN.md §4) ----------
  // Daily rows = QuestCatalog templates at their Easy targets; the bar fractions are the Figma frame's.
  const D = (MS.DATA = {
    coins: 143879, gems: 0, next: "KOI CRATE", tier: 18, tiers: 19, claimable: 2, dailyLeft: "19H 14M", resetLeft: "19H 14M",
    special: [
      // SPECIAL bars are green like the DAILY ones (the user, 11-04: "replace the yellow with green"; Figma Fill 1598:584 / 1598:595)
      { title: "COMPLETE 3 DAILY CHALLENGES", cur: 0, max: 3, fill: "green", rewards: [["coin", 500]] },
      { title: "COMPLETE ALL 3 WEEKLY QUESTS", cur: 1, max: 3, fill: "green", rewards: [["gem", 25], ["coin", 1000]] },
    ],
    daily: [
      { title: "SPLAT 15 ENEMIES", cur: 15, max: 15, fill: "green", rewards: [["gem", 10], ["coin", 250]], state: "claimable" },
      { title: "INK 1,000P OF TURF", cur: 135, max: 1000, fill: "green", rewards: [["gem", 10], ["coin", 250]] },
      { title: "GET 5 HEAD-HIT SPLATS", cur: 4, max: 5, fill: "green", rewards: [["gem", 10], ["coin", 250]] },
      { title: "DEAL 2,500 DAMAGE", cur: 63, max: 2500, fill: "green", rewards: [["gem", 10], ["coin", 250]] },
      { title: "EARN 500 COINS FROM ROUNDS", cur: 120, max: 500, fill: "green", rewards: [["gem", 10], ["coin", 250]] },
      { title: "BOUNCE OFF A JUMP PAD 10 TIMES", cur: 4, max: 10, fill: "green", rewards: [["gem", 10], ["coin", 250]] },
    ],
    // RESET (★ D4): the unfinished rows are redrawn from the same catalog
    reroll: [
      null,
      { title: "GET 8 ASSISTS", cur: 0, max: 8 },
      { title: "USE YOUR SPECIAL 5 TIMES", cur: 0, max: 5 },
      { title: "SUPER JUMP TO A TEAMMATE 3 TIMES", cur: 0, max: 3 },
      { title: "WIN A ROUND", cur: 0, max: 1 },
      { title: "SPLAT 10 ENEMIES WITH THE INK AK", cur: 0, max: 10 },
    ],
    // REWARDS (★ D6): not designed in Figma yet; this stand-in uses the challenge row style
    track: [
      { title: "TIER 13 · 300 COINS", cur: 1, max: 1, fill: "gold", rewards: [["coin", 300]], state: "claimed" },
      { title: "TIER 14 · 2× COIN BOOST", cur: 1, max: 1, fill: "gold", rewards: [["coin", 0]], state: "claimed", item: "2× COINS" },
      { title: "TIER 15 · 15 GEMS", cur: 1, max: 1, fill: "gold", rewards: [["gem", 15]], state: "claimed" },
      { title: "TIER 16 · TITLE: INK MASTER", cur: 1, max: 1, fill: "gold", rewards: [], state: "claimed", item: "TITLE" },
      { title: "TIER 17 · 500 COINS", cur: 1, max: 1, fill: "gold", rewards: [["coin", 500]], state: "claimable" },
      { title: "TIER 18 · 25 GEMS", cur: 1, max: 1, fill: "gold", rewards: [["gem", 25]], state: "claimable" },
      { title: "TIER 19 · KOI CRATE", cur: 140, max: 200, fill: "gold", rewards: [], item: "CRATE" },
    ],
  });
  const fmtK = (n) => (n >= 1000 ? (n % 1000 === 0 ? n / 1000 + "K" : (n / 1000).toFixed(1).replace(/\.0$/, "") + "K") : String(n));

  // ---------- switches (PLAN.md §5a-§5d) ----------
  const TEX = (MS.TEX = { on: true });        // MissionsMotion.Textures: the two halftones
  MS.SPLATS = { on: true };                   // MissionsMotion.CornerSplats: corner splats + selected-tab splats
  MS.CLICK = { left: true, burst: false };    // MissionsMotion.ClickSplatSide = "Left": a click's splat starts at the bar's left end (the user, 11-04);
                                              // ClickBurst = false: the 11-04 ink burst is folded into the button's own click splat
  MS.SELECT = { on: true, mode: "click" };    // MissionsMotion.SelectSplat = "Click": a button's splat appears only when it's clicked (the user,
                                              // 11-04 latest); "Hover" = earlier 11-04: it showed while the button was hovered / pad-focused
  MS.CLAIMSELECT = { on: true };              // MissionsMotion.ClaimSelectSplat = true: CLAIM buttons wear a green splat behind their left end while
                                              // selected (mouse over / pad focus), the one exception to click-only (the user, 11-04: "Make it so that
                                              // the Claim buttons get a splat effect when selected"); false = click-only like every other button
  MS.CLAIMSPLAT = { rest: false };            // MissionsMotion.ClaimSplat = "OnClick": the splat drawn on CLAIM shows only when CLAIM is clicked
                                              // (the user, 11-04: "The splat should only appear when clicked"); "Rest" = on the button at rest (D22 before)
  const INK = (MS.INK = { on: true, TS: 4, size: 0.6, green: "#49f365", dark: "#1f9c3c", red: "#ff3d5e", gold: "#ffc83d", pink: "#f3496e", blue: "#3aa8ff" });
  // each button's own colour, read from its Figma art (preview/art): a click's splat is the button's colour (the user, 11-04:
  // "make the splat match the same color as the Button"). green = CLAIM, DAILY, an open tab; red = BACK and RESET's SURE?;
  // dark = RESET (and a closed tab); coin / gem = the "+" squares' main tones (their art is a streaked gradient)
  const BC = (MS.BC = { green: "#49f365", red: "#ff3d5e", dark: "#262626", coin: "#fcc604", gem: "#2e95fa" });

  // ---------- geometry ----------
  // BOARD = the Figma frame in px (relative to the 1920 x 1080 group). Text boxes are Figma text boxes; fs = Figma size.
  const BOARD = {
    board: true,
    panel: [[-2, -5], [325.4, -5], [476.1, 569.1], [406, 516.3], [564.4, 1100.9], [-2, 1100.9]],
    panelTex: null,   // the Reward Panel's fine halftone: removed by the user in FinalChallanges (11-04)
    // splats [cx, cy, w, h, Figma turn, layer]: FinalChallanges' four corner splats all sit behind the card list now
    behind: [[674.7, 252.7, 190, 190, -18, "C"], [1650, 246, 130, 130, 75, "C"], [1806.5, 981, 159.1, 149.9, 28.6, "C"], [675.5, 983.5, 120, 120, -40, "C"]],
    claimSplat: [2.8, 28.1, 59.9, 57.1, 29.2],   // the CLAIM button's own splat, in 128 x 46 button px (centre, size, turn), on top
    nextLab: [93, 125, 156, 21, 19.2], nextRew: [0, 150, 342, 41, 35.7],
    ring: { cx: 171, cy: 351, r: 140 },
    pill: [96, 503, 150, 46, 35], tag: [35, 564, 272, 46, 25],
    daily: { box: [26.3, 730, 400, 103], lab: [37, 753, 156, 57.3, 50], pill: [226, 760, 153.6, 43.2], clock: [242, 772, 20], time: [272, 769.3, 73, 25, 20.6] },
    reset: { box: [27, 849, 350, 78], lab: [27, 866, 155.4, 43.4, 40], pill: [212, 866, 153.6, 43.2], clock: [228, 878, 20], time: [258, 875.3, 73, 25, 20.6] },
    sel: [34, 781, 147, 9],                   // the selected-tab splat on DAILY (behind it, clipped to the board)
    back: { box: [17, 970, 265.3, 83.5], fs: 40 },
    topbar: null,     // FinalChallanges draws no Roblox top bar (Roblox draws its own in the game)
    cur: {
      coin: { hold: [1397, 28, 192, 43], plus: [1550, 32, 35, 35], num: [1420, 28, 122, 43, 30], icon: [1371, 25, 50, 50, "icon_coin.png"] },
      gem: { hold: [1628, 27, 193, 43], plus: [1780, 31, 35, 35], num: [1662, 30, 101, 36, 30], icon: [1597, 18, 61, 61, "icon_gem.png"] },
    },
    sub: { xs: [916, 1244], act: [95, 306, 75], inact: [100, 306, 70], fs: 40, splat: [8, 34, 120, 9] },
    list: { x: 676, w: 1145, clipTop: 190, clipBottom: 1080, rowH: 77, heads: { special: [671, 289, 40, 20], daily: [673, 287, 38, 20], track: [671, 289, 40, 20] } },
    slots: { challenges: [["H", "special", 199], ["R", 0, 250], ["R", 1, 340], ["H", "daily", 452], ["D", 0, 503], ["D", 1, 592], ["D", 2, 681], ["D", 3, 770], ["D", 4, 860], ["D", 5, 949]],
      rewards: [["H", "track", 199], ["T", 0, 250], ["T", 1, 339.5], ["T", 2, 429], ["T", 3, 518.5], ["T", 4, 608], ["T", 5, 697.5], ["T", 6, 787]] },
    row: { title: [28, 16, 18.5], track: [29, 49, 575, 10], count: [616, 44, 15.8], chipFs: 20, chipRight: 35, claim: [128, 46, 15, 30, 20], gap: 27 },
    // reward chips exactly where FinalChallanges puts them: [kind, icon x, icon y, amount x, amount y] in board px.
    // chipPos = a bar whose mission isn't done (its CLAIM is hidden, the chips sit at the right end, as the user drew them);
    // chipPosReady = once its CLAIM is up (left of CLAIM, where the user put the finished bar's). M11 slides them over.
    chipPos: (() => {
      const P = { R0: [["coin", 1717, 278, 1744.3, 278.2]], R1: [["gem", 1648, 366, 1672.2, 368.6], ["coin", 1735, 368.4, 1762.3, 368.6]] };
      [591.8, 681.1, 770.4, 859.7, 949].forEach((y, i) => { P["D" + (i + 1)] = [["gem", 1655, y + 22.1, 1679.2, y + 24.7], ["coin", 1726, y + 24.5, 1753.3, y + 24.7]]; });
      return P;
    })(),
    chipPosReady: (() => {
      const P = { R0: [["coin", 1550, 276.9, 1577.3, 277.1]], R1: [["gem", 1479, 364.7, 1503.2, 367.3], ["coin", 1550, 367.1, 1577.3, 367.3]],
        D0: [["gem", 1479, 527, 1503.2, 529.6], ["coin", 1550, 529.4, 1577.3, 529.6]] };
      [591.8, 681.1, 770.4, 859.7, 949].forEach((y, i) => { P["D" + (i + 1)] = [["gem", 1479, y + 24.4, 1503.2, y + 27], ["coin", 1550, y + 26.8, 1577.3, y + 27]]; });
      return P;
    })(),
  };

  // touch layouts (phone 1097 x 507 shown x1.75 = 844 x 390 pt; tablet 1067 x 800 ~ iPad 1024 x 768 pt), PLAN.md §6.3
  function touchGeom(W, H, kind) {
    const ph = kind === "phone", u = ph ? 1 : 1.3, Pw = ph ? 330 : 430, cx = 0.43 * Pw;
    const Y = ph ? { lab: 60, rew: 82, ringTop: 114, r: 52, pill: 204, tag: 248, daily: 296, reset: 364, back: 437 }
                 : { lab: 78, rew: 106, ringTop: 152, r: 84, pill: 302, tag: 358, daily: 430, reset: 524, back: 690 };
    const dW = ph ? 276 : 356, dH = ph ? 60 : 80, rW = ph ? 248 : 316, rH = ph ? 57 : 70;
    const pillW = ph ? 118 : 150, pillH = ph ? 36 : 42, tfs = ph ? 15.6 : 18.2;   // timer text >= 14 pt
    const ix = 14 * u;   // FinalChallanges insets DAILY / RESET from the screen edge (27 px on the board)
    const tab = (y, w, h, lfs, lw) => ({ box: [ix, y, w, h], lab: [ix + 12 * u, y, lw, h, lfs], pill: [ix + w - pillW - 14 * u, y + (h - pillH) / 2, pillW, pillH],
      clock: [ix + w - pillW - 2 * u, y + h / 2 - 9 * u, 18 * u], time: [ix + w - pillW + 20 * u, y + (h - 22 * u) / 2, pillW - 40 * u, 22 * u, tfs] });
    const lx = Pw + (ph ? 22 : 16), lw = W - lx - (ph ? 10 : 12);
    const ks = ph ? 0.75 : 0.9, subW = 306 * ks, subY = ph ? 58 : 76, subCx = lx + lw / 2;
    const curH = ph ? 36 : 44, cs = curH / 43, gemR = W - 10 * u, gemL = gemR - 180 * cs, coinR = gemL - 30 * u, coinL = coinR - 236 * cs, cy0 = ph ? 8 : 12;
    const rowH = ph ? 82 : 92, rk = ph ? 1 : 1.12;
    return {
      board: false, kind, u,
      panel: [[-2, -5], [0.76 * Pw, -5], [0.93 * Pw, 0.52 * H], [0.85 * Pw, 0.47 * H], [Pw, H + 5], [-2, H + 5]],
      panelTex: null,
      behind: [[lx + 6 * u, subY + 75 * ks + 44 * u, 130 * u, 130 * u, -18, "C"], [W - 70 * u, Y.lab + 40 * u, 90 * u, 90 * u, 75, "C"],
        [W - 34 * u, H - 30 * u, 110 * u, 104 * u, 28.6, "C"], [lx + 4 * u, H - 34 * u, 84 * u, 84 * u, -40, "C"]],
      claimSplat: [2.8, 28.1, 59.9, 57.1, 29.2],
      nextLab: [cx - 120 * u, Y.lab, 240 * u, 20 * u, ph ? 15.6 : 17.3], nextRew: [cx - 140 * u, Y.rew, 280 * u, 30 * u, ph ? 22.5 : 27.7],
      ring: { cx, cy: Y.ringTop + Y.r, r: Y.r },
      pill: [cx - (ph ? 50 : 64), Y.pill, ph ? 100 : 128, ph ? 36 : 44, ph ? 22.5 : 27.7], tag: [cx - (ph ? 113 : 140), Y.tag, ph ? 226 : 280, ph ? 36 : 44, ph ? 16.5 : 20.8],
      daily: tab(Y.daily, dW, dH, ph ? 29.4 : 38, 130 * u), reset: tab(Y.reset, rW, rH, ph ? 26 : 33, 120 * u),
      sel: [ix + 8 * u, Y.daily + dH * 0.5, 110 * u, 9],
      back: { box: [14 * u, Y.back, ph ? 176 : 220, ph ? 58 : 70], fs: ph ? 27.7 : 33 },
      topbar: null,   // phones and tablets draw Roblox's own top bar; nothing of ours sits under it (y < 56)
      cur: {
        coin: { hold: [coinL + 24 * cs, cy0, 212 * cs, curH], plus: [coinR - 40 * cs, cy0 + 4 * cs, 35 * cs, 35 * cs], num: [coinL + 50 * cs, cy0, 236 * cs - 96 * cs, curH, 26 * cs], icon: [coinL, cy0 - 2 * cs, 50 * cs, 50 * cs, "icon_coin.png"] },
        gem: { hold: [gemL + 26 * cs, cy0, 154 * cs, curH], plus: [gemR - 40 * cs, cy0 + 4 * cs, 35 * cs, 35 * cs], num: [gemL + 50 * cs, cy0, 180 * cs - 96 * cs, curH, 26 * cs], icon: [gemL - 12 * cs, cy0 - 10 * cs, 61 * cs, 61 * cs, "icon_gem.png"] },
      },
      sub: { xs: [subCx - subW - 4.5, subCx + 4.5], act: [subY, subW, 75 * ks], inact: [subY + 5 * ks, subW, 70 * ks], fs: 40 * ks, splat: [8 * ks, 34 * ks, 120 * ks, 9] },
      list: { x: lx, w: lw, clipTop: subY + 75 * ks + 10, clipBottom: H, rowH, gap: ph ? 10 : 12, headH: 38 * u, heads: { special: [lx - 4, 260 * u, 36 * u, 18 * u], daily: [lx - 2, 250 * u, 34 * u, 18 * u], track: [lx - 4, 230 * u, 36 * u, 18 * u] } },
      row: { title: [16 * rk, 12 * rk, ph ? 16.5 : 18.5], track: [16 * rk, rowH - 26 * rk, lw * (ph ? 0.4 : 0.38), 10 * rk], count: [0, rowH - 33 * rk, ph ? 15.6 : 16.5], chipFs: ph ? 18 : 19,
        chipRight: 18 * rk, claim: [ph ? 118 : 132, ph ? 56 : 62, (rowH - (ph ? 56 : 62)) / 2, 14 * rk, ph ? 20 : 22], gap: 18 * rk },
    };
  }
  MS.touchGeom = touchGeom;

  // ---------- DOM helpers ----------
  const h = (tag, cls, parent) => K.h(tag, cls, parent);
  const place = (e, x, y, w, ht) => { e.style.left = x + "px"; e.style.top = y + "px"; if (w != null) e.style.width = w + "px"; if (ht != null) e.style.height = ht + "px"; return e; };
  const img = (parent, file, x = 0, y = 0, w = null, ht = null) => { const e = h("img", "ms-img", parent); e.src = ART + file; return place(e, x, y, w, ht); };
  const div = (parent, cls, x, y, w, ht) => place(h("div", cls || "ms-abs", parent), x, y, w, ht);
  // text in a Figma text box: FredokaOne at FK x the Figma size, centred vertically in the box
  let FKc = FK;   // touch layouts: their sizes are Figma-style (x1.155 in CSS px) so phone text stays >= 14 pt
  const txt = (parent, s, box, fs, color = "#fff", align = "") => {
    const e = div(parent, "ms-txt" + (align ? " " + align : ""), box[0], box[1], box[2], box[3]);
    e.textContent = s; e.style.fontSize = fs * FKc + "px"; e.style.color = color; return e;
  };
  // shrink a left-aligned single-line text until it fits maxW (Roblox: TextScaled + UITextSizeConstraint)
  const fit = (e, maxW) => { e.style.width = "auto"; const w = e.offsetWidth; if (w > maxW) e.style.fontSize = (parseFloat(e.style.fontSize) * maxW) / w + "px"; return e; };
  const bump = (q) => Math.sin(Math.PI * K.clamp(q));
  const rgba = (hex, a) => { const c = hex.replace("#", ""); return `rgba(${parseInt(c.slice(0, 2), 16)},${parseInt(c.slice(2, 4), 16)},${parseInt(c.slice(4, 6), 16)},${a})`; };
  let uid = 0;

  // one animated thing: alpha, offset, scale, plus hover / press / pop for buttons. glowEl gets the green glow.
  function node(el, o = {}) {
    const n = { el, a: K.val(o.a != null ? o.a : 1), dx: K.val(0), dy: K.val(0), s: K.val(1), hov: K.val(0), press: K.val(0), pop: K.val(0), dim: K.val(0), glow: o.glow, glowEl: o.glowEl || null, popK: o.popK || 0.08 };
    if (o.origin) el.style.transformOrigin = o.origin;
    K.onRender(() => {
      const sc = n.s.v * (1 + 0.05 * n.hov.v - 0.06 * n.press.v + n.popK * bump(n.pop.v));
      el.style.opacity = n.a.v * (1 - 0.45 * n.dim.v);
      el.style.transform = `translate(${n.dx.v}px, ${n.dy.v}px) scale(${sc})`;
      if (n.glow && n.glowEl) n.glowEl.style.filter = `drop-shadow(0 0 ${15 + 8 * n.hov.v}px ${rgba(n.glow, 0.39 + 0.4 * n.hov.v)})`;
    });
    // M4 hover: grow 5 %, glow brightens (0.10 s Quad Out); M5 press: squash 0.94 (0.06 s) then back (0.14 s Back Out)
    n.hover = (on) => { n.hov.to(on ? 1 : 0, 100, "outQuad"); if (n.select) n.select(on); };   // + its splat only in the "Hover" look
    n.tap = () => { n.press.to(1, 60, "inQuad"); n.press.to(0, 140, "outBack", 60); };
    n.popIt = (ms = 220) => { n.pop.set(0); n.pop.to(1, ms, "outQuad"); };
    return n;
  }

  // ---------- button splats (the user, 11-04) ----------
  // Latest (11-04: "Have the splat on the left of the buttons only appear when a user click on it, and make the splat match
  // the same color as the Button"): a button's splat lands at its left end only when it's CLICKED (mouse, tap, or the pad's
  // A / B / X / LB / RB), in the button's own colour (BC), holds 0.35 s and dries (x0.85 + fade, 0.20 s Quad In). Hover and
  // pad focus show no ink. It is the Map Voting splat: 1.43 x the button's height, 7.5 % of its height in, mid-height,
  // turned 9°, behind its art (its first child, so it rides the button's scale, squash, shake and dim). It lands with the
  // kit's Stamp preset + droplets in the same colour. "+" squares wear it centred. MS.SELECT.mode "hover" = the earlier 11-04
  // look (the splat showed while the button was hovered / focused). o.skip: buttons whose own drawn splat answers the click
  // instead (the open tab, CLAIM).
  const BTN = new WeakMap();   // element -> its node, so the gamepad focus can find it
  function selectable(n, fx, color, o = {}) {
    BTN.set(n.el, n);
    if (!MS.SPLATS.on || !MS.SELECT.on) return n;
    const g = n.el, w = parseFloat(g.style.width), h = parseFloat(g.style.height);
    const size = (o.centre ? 1.6 : 1.43) * h, cx = o.centre ? w / 2 : 0.075 * h, cy = h / 2;
    const e = document.createElement("div"); e.className = "ms-splat"; g.insertBefore(e, g.firstChild);
    place(e, cx - size / 2, cy - size / 2, size, size); e.style.background = color; e.style.opacity = 0;
    const S = { on: 0, t0: -1e9, sign: 1, dry: K.val(1), k: 0 };
    K.onRender((t) => { const u = (t - S.t0) / INK.TS, sc = INK.on && u >= 0 ? MS.landS(u, "Stamp") : 1, rot = INK.on && u >= 0 ? landTurn(u, "Stamp", S.sign) : 0;
      e.style.opacity = 1 - S.dry.v; e.style.transform = `rotate(${-9 + rot}deg) scale(${sc * (1 - 0.15 * S.dry.v)})`; });
    const land = (col, drops) => { e.style.background = col; S.on = 1; S.k += 1; S.t0 = K.t; S.sign = rnd() < 0.5 ? -1 : 1; S.dry.set(0);
      const c = fx.box(e); fx.spray(c.x + c.w / 2, c.y + c.h / 2, size * 0.32, drops, col); return S.k; };
    const dry = () => { S.on = 0; S.dry.to(1, 200, "inQuad"); };
    if (MS.SELECT.mode === "hover" || (o.select && o.select())) n.select = (on) => {   // o.select: this button keeps its selected splat (CLAIM)
      if (on && o.skip && o.skip()) on = false;
      if (on && !S.on) land(color, 3); else if (!on && S.on) dry();
    };
    // a click: lands in col (the colour the click leaves the button: RESET's first press turns it red, SURE?), holds, dries
    n.clickSplat = (col = color, drops = 6, hold = 350) => { if (o.skip && o.skip()) return false; const k = land(col, drops); K.after(hold, () => { if (S.k === k) dry(); }); return true; };
    n.selSplat = e; return n;
  }

  // ---------- textures: the same halftones as FinalSettings (ui-resources.com; credits in textures/SOURCES.md) ----------
  const TEXF = { hf: "tex_halftone_fine.png", hb: "tex_halftone_bold.png" };
  const tex = (parent, kind, x, y, w, ht, o, mask) => {
    if (!TEX.on) return null;
    const e = div(parent, "ms-tex", x, y, w, ht), s = e.style;
    s.backgroundImage = `url(${ART}tex/${TEXF[kind]})`; s.backgroundSize = "100% 100%"; s.backgroundRepeat = "no-repeat"; s.opacity = o;
    if (mask) { s.webkitMaskImage = s.maskImage = `url(${ART}${mask[0]})`; s.webkitMaskRepeat = s.maskRepeat = "no-repeat";
      s.webkitMaskSize = s.maskSize = `${mask[3]}px ${mask[4]}px`; s.webkitMaskPosition = s.maskPosition = `${mask[1]}px ${mask[2]}px`; }
    return e;
  };

  // ---------- ink splats: the game's InkSplat language (reference/ui_motion/PLAN.md §2.2), as FinalSettings ----------
  const PRE = { Splat: [0.2, 1.12, 0.09, 0.23, 24], Panel: [0.6, 1.04, 0.1, 0.24, 4], Stamp: [1.6, 0.96, 0.08, 0.18, 6], Dot: [0, 1.15, 0.06, 0.14, 0] };
  const q4 = (u) => 1 - Math.pow(1 - u, 4), c3 = (u) => 1 - Math.pow(1 - u, 3);
  MS.landS = (t, p) => { const [st, pk, pa, rest] = PRE[p]; if (t <= 0) return st; if (t < pa) return st + (pk - st) * q4(t / pa); if (t < rest) return pk + (1 - pk) * c3((t - pa) / (rest - pa)); return 1; };
  const landTurn = (t, p, sign) => sign * PRE[p][4] * (1 - q4(Math.min(1, Math.max(0, t) / PRE[p][3])));
  let inkSeed = 7;
  const rnd = () => ((inkSeed = (inkSeed * 16807) % 2147483647) / 2147483647);
  function makeFx(root, W, H) {
    const top = div(root, "ms-abs", 0, 0, W, H); top.style.pointerEvents = "none"; top.style.zIndex = 40;
    const k0 = () => root.getBoundingClientRect().width / W;
    const box = (el) => { const R0 = root.getBoundingClientRect(), k = R0.width / W, r = el.getBoundingClientRect(); return { x: (r.left - R0.left) / k, y: (r.top - R0.top) / k, w: r.width / k, h: r.height / k }; };
    function drops(cx, cy, r, n, color, o = {}) {
      const S = INK.size; r *= S; n = Math.max(2, Math.round(n * (0.5 + 0.5 * S)));
      for (let i = 0; i < n; i++) {
        const a = (i / n) * Math.PI * 2 + (rnd() - 0.5) * 0.7, d0 = 0.9 * r, dist = (0.15 + 0.45 * rnd()) * r * (o.spread || 1);
        const size = (o.size || 10) * (0.4 + 0.6 * S) * (0.6 + 0.8 * rnd()), sit = 0.35 + 0.2 * rnd(), t0 = K.t + (o.delay || 0);
        const e = div(top, "ms-drop", 0, 0, size, size); e.style.background = color; e.style.opacity = 0;
        let gone = false;
        K.onRender((t) => {
          if (gone) return;
          const u = (t - t0) / INK.TS; if (u < 0) return;
          if (u >= 0.25 + sit + 0.3) { gone = true; e.remove(); return; }
          const fly = 1 - Math.exp(-14 * u), x = cx + Math.cos(a) * (d0 + dist * fly), y = cy + Math.sin(a) * (d0 + dist * fly) + 14 * u * u;
          const str = 1 + 1.4 * Math.exp(-14 * u), dry = u > 0.25 + sit ? Math.min(1, (u - 0.25 - sit) / 0.3) : 0, sc = 1 - 0.6 * dry;
          e.style.transform = `translate(${x - size / 2}px, ${y - size / 2}px) rotate(${a}rad) scale(${str * sc}, ${sc})`;
          e.style.opacity = 1 - dry * dry;
        });
      }
    }
    // a splat picture behind `target` (in its parent, just under it). kind: burst (press) | land (lands, holds, fades)
    function splat(target, color, o = {}) {
      const parent = o.parent || target.parentNode, before = o.before || target, k = k0();
      const rp = parent.getBoundingClientRect(), rt = target.getBoundingClientRect();
      const left = o.anchor === "left";   // a click on a bar: the splat sits just inside its left end, sized from its height
      const cx = (left ? rt.left + 0.12 * rt.height - rp.left : rt.left + rt.width / 2 - rp.left) / k, cy = (rt.top + rt.height / 2 - rp.top) / k;
      const sw = o.fit ? (o.size * rt.width) / k : left ? ((o.size || 1.5) * (INK.size / 0.6) * rt.height) / k : ((o.size || 1.5) * INK.size * Math.max(rt.width, rt.height)) / k;
      const sh = o.fit ? ((o.sizeH || o.size) * rt.height) / k : sw;
      const e = document.createElement("div"); e.className = "ms-ink"; parent.insertBefore(e, before);
      e.style.left = cx - sw / 2 + "px"; e.style.top = cy - sh / 2 + "px"; e.style.width = sw + "px"; e.style.height = sh + "px";
      e.style.background = color; e.style.opacity = 0;
      e.style.webkitMaskImage = e.style.maskImage = `url(${ART}ink/splat${1 + Math.floor(rnd() * 5)}.webp)`;
      const sign = o.fit ? 0 : rnd() < 0.5 ? -1 : 1, rot0 = o.fit ? (rnd() < 0.5 ? 0 : 180) : rnd() * 360, t0 = K.t + (o.delay || 0), kind = o.kind || "burst", pre = o.preset || "Splat";
      const hold = o.hold != null ? o.hold : 0.3, fade = o.fade != null ? o.fade : 0.35;
      let gone = false;
      K.onRender((t) => {
        if (gone) return;
        const u = (t - t0) / INK.TS; if (u < 0) return;
        let sc, al = 1, rot = rot0;
        if (kind === "burst") {
          if (u < 0.08) sc = 0.35 + 0.65 * q4(u / 0.08);
          else { const v = (u - 0.08) / 0.32; if (v >= 1) { gone = true; e.remove(); return; } sc = 1 + 0.12 * v; al = 1 - v * v; }
        } else {
          const rest = PRE[pre][3];
          sc = MS.landS(u, pre); rot += landTurn(u, pre, sign);
          if (u > rest + hold) { const v = (u - rest - hold) / fade; if (v >= 1) { gone = true; e.remove(); return; } al = 1 - v * v; }
        }
        e.style.opacity = al * (o.alpha || 1); e.style.transform = `rotate(${rot}deg) scale(${sc})`;
      });
    }
    const centre = (t) => { const b = box(t); return [b.x + b.w / 2, b.y + b.h / 2, Math.max(b.w, b.h) / 2]; };
    const leftEnd = (t) => { const b = box(t); return [b.x + 0.12 * b.h, b.y + b.h / 2, b.h / 2]; };
    const pt = (t, anchor) => (anchor === "left" ? leftEnd(t) : centre(t));
    const live = (fn) => (...a) => { if (INK.on) fn(...a); };
    return {
      top, box, centre,
      // Press: a splat bursts behind the button, 6-8 droplets (I3)
      // anchor "left": the burst starts at the button's left end (1.15 x the size, from its height) and the drops fly from there
      press: live((target, color = INK.green, n = 7, size = 1.5, anchor, o = {}) => { const L = anchor === "left";
        splat(target, color, Object.assign({ kind: "burst", size: L ? size * 1.15 : size, anchor }, o)); const [x, y, r] = pt(target, anchor); drops(x, y, r * size * (L ? 1 : 0.55), n, color); }),
      // Land: lands behind (Splat preset), sits, fades; optional darker flash first (I1 / I9)
      land: live((target, color = INK.green, o = {}) => {
        if (o.flash) splat(target, o.flashColor || INK.dark, Object.assign({}, o, { kind: "land" }));
        splat(target, color, Object.assign({}, o, { kind: "land", delay: o.flash ? 0.05 * INK.TS : 0, size: (o.size || 1.4) * (o.flash ? 0.97 : 1), sizeH: o.sizeH ? o.sizeH * (o.flash ? 0.97 : 1) : undefined }));
        if (o.drops) { const [x, y, r] = centre(target); drops(x, y, r * (o.size || 1.4) * 0.5, o.drops, color, { delay: 0.04 * INK.TS }); }
      }),
      // Hover / gamepad select: 2-3 small droplets flick off once (I4)
      flick: live((target, color = INK.green, n = 3, anchor) => { const [x, y, r] = pt(target, anchor); drops(x, y, Math.min(r, 70) * 0.9, n, color, { size: 7, spread: 0.6 }); }),
      // Dot: a small plop (I7 coins landing, the bar end on claim)
      dot: live((target, color = INK.green, n = 3, size = 2.2, anchor) => { splat(target, color, { kind: "land", preset: "Dot", size, hold: 0.15, fade: 0.3, anchor }); const [x, y, r] = pt(target, anchor); drops(x, y, r * 1.6, n, color, { size: 7 }); }),
      spray: live((x, y, r, n, color = INK.green, delay = 0) => drops(x, y, r, n, color, { delay })),
    };
  }

  // ---------- the Reward Panel ring (Figma: Track disc #2A2A2A, Progress arc 140 -> 111.3 px, #FF6A88 -> #E8264E, glow) ----------
  function ring(parent, R) {
    const NS = "http://www.w3.org/2000/svg", id = "rg" + uid++, r = R.r, k = r / 140;
    const g = div(parent, "ms-abs", R.cx - r, R.cy - r, 2 * r, 2 * r);
    const track = div(g, "ms-abs", 0, 0, 2 * r, 2 * r); track.style.borderRadius = "50%"; track.style.background = "#2a2a2a";
    const svg = document.createElementNS(NS, "svg"); svg.setAttribute("width", 2 * r); svg.setAttribute("height", 2 * r); svg.style.position = "absolute"; svg.style.left = svg.style.top = "0"; svg.style.overflow = "visible";
    const mid = r * (1 + 0.795) / 2, sw = r * (1 - 0.795), L = 2 * Math.PI * mid;
    svg.innerHTML = `<defs><linearGradient id="${id}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ff6a88"/><stop offset="1" stop-color="#e8264e"/></linearGradient></defs>
      <circle cx="${r}" cy="${r}" r="${mid}" fill="none" stroke="url(#${id})" stroke-width="${sw}" stroke-dasharray="0 ${L}" transform="rotate(-90 ${r} ${r})"/>`;
    g.appendChild(svg);
    const arc = svg.querySelector("circle"); svg.style.filter = `drop-shadow(0 0 ${17 * k}px rgba(243,73,110,.55))`;
    const pr = 100 * k, pg = div(g, "ms-abs", r - pr, r - pr, 2 * pr, 2 * pr); pg.style.borderRadius = "50%"; pg.style.background = "radial-gradient(circle at 50% 40%, #3a2a3a, #151515 72%)"; pg.style.overflow = "hidden";
    const crate = img(pg, "reward_koi_crate.png", pr * 0.16, pr * 0.5, pr * 1.68, pr * 1.07);
    const pring = div(g, "ms-abs", r - pr, r - pr, 2 * pr, 2 * pr); pring.style.borderRadius = "50%"; pring.style.boxShadow = `inset 0 0 0 ${3.84 * k}px #fff`;
    const f = K.val(0), port = node(pg, { origin: "50% 50%" });
    K.onRender(() => arc.setAttribute("stroke-dasharray", `${K.clamp(f.v) * L} ${L}`));
    return { g, f, port, crate };
  }

  // ---------- one card row (Figma: Card #282828 with the clipped corner, title, track + fill, count, reward chips, CLAIM) ----------
  function buildRow(layer, d, x, y, G, fx, key) {
    const R = G.row, w = G.list.w, ht = G.list.rowH;
    const el = div(layer, "ms-abs", x, y, w, ht);
    div(el, "ms-cardsh"); const card = div(el, "ms-card");
    const stripe = div(el, "ms-abs", 0, 0, 7 * (G.board ? 1 : G.u), ht); stripe.style.background = C.green; stripe.style.transformOrigin = "50% 0";
    const body = div(el, "ms-abs", 0, 0, w, ht);
    const title = txt(body, d.title, [R.title[0], R.title[1], null, 22 * (G.board ? 1 : G.u)], R.title[2]);
    const track = div(body, "ms-track", R.track[0], R.track[1], R.track[2], R.track[3]);
    const fill = div(track, "ms-fill " + (d.fill || "green")); if (d.fill === "green") fill.style.boxShadow = "none";
    const cx0 = R.track[0] + R.track[2] + (G.board ? 12 : 10 * G.u);
    const count = txt(body, "", [G.board ? R.count[0] : cx0, R.count[1], null, 19], R.count[2]);
    // chips (right to left), CLAIM / CLAIMED at the right end
    const st = { state: d.state || "open", f: K.val(0), n: K.val(0), max: d.max };
    let right = w - R.chipRight;
    let claim = null, rightReady = right;
    // every CHALLENGES bar carries a CLAIM, hidden until its mission is done; then it pops up (the user, 11-04: M11).
    // (A dark "non-selected" CLAIM on unfinished bars was tried earlier that day and replaced at the user's request.)
    const ready0 = st.state === "claimable" || st.state === "claimed" ? 1 : 0;
    if (st.state === "claimable" || st.state === "claimed" || (key && /^[RD]/.test(key))) {
      const [cw, chh, cy, cr, cfs] = R.claim;
      const cg = div(body, "ms-abs", w - cr - cw, cy, cw, chh);
      const art = img(cg, "claim.png", 0, 0, cw, chh);
      const dark = div(cg, "ms-abs", 0, 0, cw, chh); dark.style.background = "#1b1b1b"; dark.style.borderRadius = "6px"; dark.style.opacity = 0;
      const lab = txt(cg, "CLAIM", [0, 0, cw, chh], cfs, "#fff", "c");
      const done = txt(cg, "✓ CLAIMED", [0, 0, cw, chh], cfs * 0.72, "#8f8f8f", "c"); done.style.opacity = 0;
      // FinalChallanges' splat on the CLAIM button (on top of its left end): lands with the button (I11), dries on claim (D22)
      let sp = null;
      if (MS.SPLATS.on && G.claimSplat) {
        const [sx, sy, sw, sh, sdeg] = G.claimSplat, kk = chh / 46;
        const se = div(cg, "ms-splat", sx * kk - (sw * kk) / 2, sy * kk - (sh * kk) / 2, sw * kk, sh * kk);
        sp = { el: se, deg: sdeg, a: K.val(MS.CLAIMSPLAT.rest ? ready0 : 0), dry: K.val(st.state === "claimed" ? 1 : 0), t0: -1e9, sign: 1 };   // hidden until a click
        K.onRender((t) => { const u = (t - sp.t0) / INK.TS, sc = INK.on && u >= 0 ? MS.landS(u, "Stamp") : 1, rot = INK.on && u >= 0 ? landTurn(u, "Stamp", sp.sign) : 0;
          se.style.transform = `rotate(${-sp.deg + rot}deg) scale(${sc * (1 - 0.15 * sp.dry.v)})`; se.style.opacity = sp.a.v * (1 - sp.dry.v); });
      }
      claim = node(cg, { glow: C.green, glowEl: art, origin: "50% 50%", a: ready0 });   // hidden (alpha 0) until the mission is done
      Object.assign(claim, { art, dark, lab, done, sp, on: K.val(st.state === "claimed" ? 1 : 0), ready: K.val(ready0) });
      const live = () => claim.ready.b > 0.5 && claim.on.b < 0.5;   // a hidden (not done) or claimed CLAIM isn't selectable
      selectable(claim, fx, BC.green, { skip: () => !live(), select: () => MS.CLAIMSELECT.on });   // selected (hover / pad focus) = its splat lands
      const hover0 = claim.hover; claim.hover = (on) => { if (on && !live()) return; hover0(on); };
      K.onRender(() => { const v = claim.on.v; art.style.opacity = 1 - v; dark.style.opacity = v; lab.style.opacity = 1 - v; done.style.opacity = v; claim.glowEl.style.visibility = v > 0.99 ? "hidden" : "visible";
        if (sp && MS.SELECT.mode === "click") sp.el.style.background = K.mix(BC.green, "#1b1b1b", v); });   // its splat follows the button: green, then CLAIMED's dark as it dries
      rightReady = w - cr - cw - (G.board ? 14 : 12 * G.u + (G.claimSplat ? (G.claimSplat[2] / 2) * (chh / 46) : 0));   // touch: room for the CLAIM splat
      if (ready0) right = rightReady;
    }
    const chips = [];
    // board: the chips sit exactly where the Figma frame puts them (chipPos while the CLAIM is hidden, chipPosReady once it's
    // up); touch: right-aligned, then left of CLAIM. dx / dy = how far M11 slides each chip when its CLAIM pops up.
    const pos = G.board && G.chipPos && key ? G.chipPos[key] : null, posR = G.board && G.chipPosReady && key ? G.chipPosReady[key] : null;
    let rOpen = right, rReady = rightReady, leftMost = right;
    for (let i = d.rewards.length - 1; i >= 0; i--) {
      const [kind, amt] = d.rewards[i];
      if (!amt) continue;
      const fs = R.chipFs, iz = 23 * fs / 20, gp = div(body, "ms-abs", 0, 0, 10, iz);
      const p = pos && pos.find((c) => c[0] === kind), pr = posR && posR.find((c) => c[0] === kind), p0 = (ready0 || !p) && pr ? pr : p;
      const ic = img(gp, kind === "gem" ? "rw_gem.png" : "rw_coin.png", kind === "gem" ? -3 : 0, kind === "gem" ? -3 : 0, kind === "gem" ? iz * 29 / 23 : iz, kind === "gem" ? iz * 29 / 23 : iz);
      const tx0 = p0 ? p0[3] - p0[1] : iz + 4, t = txt(gp, fmtK(amt), [tx0, p0 ? p0[4] - p0[2] : 0, null, p0 ? 24 : iz], fs);
      const tw = t.offsetWidth, cw = tx0 + tw;
      let dx = 0, dy = 0;
      if (p0) { place(gp, p0[1] - x, p0[2] - y, cw, iz); if (pr && p0 !== pr) { dx = pr[1] - p0[1]; dy = pr[2] - p0[2]; } leftMost = Math.min(leftMost, Math.min(p0[1], (pr || p0)[1]) - x - R.gap); }
      else { place(gp, (ready0 ? rReady : rOpen) - cw, (ht - iz) / 2, cw, iz); if (!ready0 && claim) dx = rReady - rOpen; rOpen -= cw + R.gap; rReady -= cw + R.gap; leftMost = Math.min(leftMost, rOpen, claim ? rReady : rOpen); }
      chips.unshift({ kind, amt, el: gp, icon: ic, dx, dy });
    }
    right = leftMost;
    if (d.item) { const t = txt(body, d.item, [0, 0, null, ht], R.chipFs * 0.85, C.gold); place(t, right - t.offsetWidth, 0); right -= t.offsetWidth + R.gap; }
    const titleMax = right - R.title[0] - 14; fit(title, titleMax);
    if (!G.board) place(count, cx0, R.count[1]);
    const n = node(el);
    n.titleMax = titleMax; n.titleFs = R.title[2] * FKc; n.card = card; n.stripe = stripe; n.title = title; n.fill = fill; n.count = count; n.claim = claim; n.chips = chips; n.st = st; n.d = d; n.body = body; n.x = x; n.y = y;
    n.stripeS = K.val(st.state === "claimable" ? 1 : 0); n.chipShift = K.val(0);
    st.f.set(d.cur / d.max); st.n.set(d.cur);
    K.onRender(() => {
      card.style.background = K.mix(C.card, C.cardHi, n.hov.v);
      fill.style.width = Math.max(st.f.v > 0 ? 10 : 0, K.clamp(st.f.v) * R.track[2]) + "px";
      if (d.fill === "green" && st.f.v >= 0.999) fill.style.boxShadow = "0 0 7.7px rgba(73,243,101,.5)"; else fill.style.boxShadow = "none";
      count.textContent = K.fmt(st.n.v) + "/" + K.fmt(st.max);
      for (const c of chips) if (c.dx || c.dy) c.el.style.transform = `translate(${c.dx * n.chipShift.v}px, ${c.dy * n.chipShift.v}px)`;
      stripe.style.transform = `scaleY(${n.stripeS.v})`;
      body.style.opacity = st.state === "claimed" || st.state === "used" ? 0.55 : 1;
      el.style.transform = `translate(${n.dx.v}px, ${n.dy.v}px) scale(1, ${n.s.v})`;   // rows don't grow on hover; they lighten (s = the RESET flip)
    });
    return n;
  }

  // ---------- the screen ----------
  // opts: { mode: pc|console|ultrawide|phone|tablet, W, H, page: 0 rewards | 1 challenges, closed, safeScale }
  MS.build = (parent, opts) => {
    const mode = opts.mode || "pc", W = opts.W || 1920, H = opts.H || 1080, touch = mode === "phone" || mode === "tablet";
    const G = touch ? touchGeom(W, H, mode) : BOARD;
    FKc = touch ? 1.155 : FK;
    const scr = div(parent, "ms-screen", 0, 0, W, H);
    const bgImg = img(scr, "bg_final.png", 0, 0, W, H); bgImg.style.objectFit = "cover";   // Base Color #FFC85C + Pattern (FinalChallanges)
    let root, bs = 1, bx = 0, by = 0, ext = 0, extY = 0;
    if (G.board) {
      bs = Math.min(W / 1920, H / 1080) * (opts.safeScale || 1);
      bx = (W - 1920 * bs) / 2; by = (H - 1080 * bs) / 2; ext = bx / bs; extY = by / bs;
      root = div(scr, "ms-board", 0, 0, 1920, 1080);
      root.style.transform = `translate(${bx}px, ${by}px) scale(${bs})`;
    } else { root = div(scr, "ms-abs", 0, 0, W, H); root.style.transformOrigin = "50% 50%"; }
    const ui = { mode, G, scr, root, W, H, bs, cur: opts.page != null ? opts.page : 1 };
    const fx = makeFx(root, G.board ? 1920 : W, G.board ? 1080 : H); ui.fx = fx;
    const A = (ui.A = { all: K.val(1), allS: K.val(1), bg: K.val(1) });
    // edge pins (★ D11): the left column sticks to the screen's left edge and the coins to the top-right corner on wide
    // screens (21:9); the list stays centred. On a TV (safe scale) everything stays inside the safe area.
    const pinL = opts.safeScale ? 0 : -ext, pinR = opts.safeScale ? 0 : ext;
    const layer = (x = 0) => { const e = div(root, "ms-abs", x, 0); return e; };
    const behindL = layer(pinL), behindC = layer(0);
    const leftL = layer(pinL), centreL = layer(0), rightL = layer(pinR);
    const ink = MS.SPLATS.on;
    const inkSplat = (parent, cx, cy, w, h, deg) => { if (!ink) return null; const e = div(parent, "ms-splat", cx - w / 2, cy - h / 2, w, h); e.style.transform = `rotate(${-deg}deg)`; return e; };
    // corner splats behind the card list (§5d; FinalChallanges moved all four round the list)
    G.behind.forEach(([cx, cy, w, h, deg, lay]) => inkSplat(lay === "L" ? behindL : behindC, cx, cy, w, h, deg));

    // the Reward Panel: the Figma polygon, stretched to the screen's top, bottom and left edges (D11)
    const NS = "http://www.w3.org/2000/svg";
    const pts = G.panel.map(([x, y], i) => [i === 0 || i === 5 ? x - ext - 40 : x, y < 0 ? y - extY - 20 : y > 1000 || (!G.board && y > H) ? y + extY + 20 : y]);
    const pBox = { x: Math.min(...pts.map((p) => p[0])), y: Math.min(...pts.map((p) => p[1])) }, pW = Math.max(...pts.map((p) => p[0])) - pBox.x, pH = Math.max(...pts.map((p) => p[1])) - pBox.y;
    const panelG = div(leftL, "ms-abs", 0, 0);
    const psvg = document.createElementNS(NS, "svg"); psvg.setAttribute("width", pW); psvg.setAttribute("height", pH);
    psvg.style.position = "absolute"; psvg.style.left = pBox.x + "px"; psvg.style.top = pBox.y + "px"; psvg.style.overflow = "visible";
    psvg.style.filter = "drop-shadow(0 5.76px 7.7px rgba(0,0,0,.35))";
    const poly = pts.map(([x, y]) => `${x - pBox.x},${y - pBox.y}`).join(" ");
    psvg.innerHTML = `<polygon points="${poly}" fill="#151515"/>`; panelG.appendChild(psvg);
    // panel texture: the fine halftone in its top-right corner, 10 %, clipped to the panel (§5c)
    if (TEX.on && G.panelTex) { const [tx, ty, tw, th] = G.panelTex, t = tex(panelG, "hf", tx, ty, tw, th, 0.1); t.style.clipPath = `polygon(${pts.map(([x, y]) => `${x - tx}px ${y - ty}px`).join(", ")})`; }
    const pnl = node(panelG); ui.panel = pnl; ui.panelSvg = psvg;
    // the selected-tab splat behind DAILY, clipped at the screen's left edge
    const scx = G.board ? -ext - pinL : 0, scy = -extY - 20;
    const selClip = div(leftL, "ms-clip", scx, scy, 700 + ext, (G.board ? 1080 : H) + 2 * extY + 40);
    const selSplat = inkSplat(selClip, G.sel[0] - scx, G.sel[1] - scy, G.sel[2], G.sel[2], G.sel[3]);
    const selN = selSplat ? node(selSplat) : null; if (selN) selSplat.style.transformOrigin = "50% 50%";

    // next reward + ring + pill + claimable tag
    const nextG = div(leftL, "ms-abs", 0, 0);
    const nextLab = txt(nextG, "NEXT REWARD", G.nextLab, G.nextLab[4], C.grey, "c");
    const nextRew = txt(nextG, D.next, G.nextRew, G.nextRew[4], "#fff", "c");
    const nextN = node(nextG);
    const rg = ring(leftL, G.ring); const ringN = node(rg.g, { origin: "50% 50%" });
    const pillG = div(leftL, "ms-abs", G.pill[0], G.pill[1], G.pill[2], G.pill[3]);
    img(pillG, "pill_count.png", 0, 0, G.pill[2], G.pill[3]);
    const pillT = txt(pillG, D.tier + "/" + D.tiers, [0, 0, G.pill[2], G.pill[3]], G.pill[4], "#000", "c");
    const pillN = node(pillG, { origin: "50% 50%", popK: 0.14 });
    const tagG = div(leftL, "ms-abs", G.tag[0], G.tag[1], G.tag[2], G.tag[3]);
    const tagArt = img(tagG, "tag_claimable.png", 0, 0, G.tag[2], G.tag[3]);
    const tagT = txt(tagG, D.claimable + " Rewards Claimable!", [0, 0, G.tag[2], G.tag[3]], G.tag[4], "#fff", "c");
    const tagN = node(tagG, { origin: "50% 50%", glow: C.green, glowEl: tagArt, popK: 0.12 });

    // DAILY (the open list, with its timer) and RESET (★ D4: redraws the unfinished daily challenges, once a day)
    const mkTab = (T, active, label) => {
      const g = div(leftL, "ms-abs", T.box[0], T.box[1], T.box[2], T.box[3]);
      const art = img(g, active ? "tab_active.png" : "tab_inactive.png", 0, 0, T.box[2], T.box[3]);
      const sure = img(g, "back.png", 0, 0, T.box[2], T.box[3]); sure.style.opacity = 0;
      let tx = null;
      if (active) tx = tex(g, "hb", T.box[2] - 143 * (T.box[3] / 103), 0, 143 * (T.box[3] / 103), 144 * (T.box[3] / 103), 0.25, ["tab_active.png", -(T.box[2] - 143 * (T.box[3] / 103)), 0, T.box[2], T.box[3]]);
      const lab = txt(g, label, [T.lab[0] - T.box[0], T.lab[1] - T.box[1], T.lab[2], T.lab[3]], T.lab[4], active ? "#fff" : C.tabGrey, "c");
      const sureLab = txt(g, "SURE?", [T.lab[0] - T.box[0], T.lab[1] - T.box[1], T.lab[2], T.lab[3]], T.lab[4], "#fff", "c"); sureLab.style.opacity = 0;
      const pill = div(g, "ms-pill", T.pill[0] - T.box[0], T.pill[1] - T.box[1], T.pill[2], T.pill[3]);
      img(pill, "clock.png", T.clock[0] - T.pill[0], T.clock[1] - T.pill[1], T.clock[2], T.clock[2]);
      const tA = txt(pill, active ? D.dailyLeft : D.resetLeft, [T.time[0] - T.pill[0], T.time[1] - T.pill[1], T.time[2] + 10, T.time[3]], T.time[4], "#fff");
      const tB = txt(pill, "", [T.time[0] - T.pill[0], T.time[1] - T.pill[1], T.time[2] + 10, T.time[3]], T.time[4], "#fff"); tB.style.opacity = 0;
      pill.style.overflow = "hidden";
      const n = node(g, { origin: "50% 50%", glow: active ? C.green : null, glowEl: art });
      return Object.assign(n, { art, sure, lab, sureLab, pill, tA, tB, roll: K.val(0), sureV: K.val(0), used: K.val(0), T });
    };
    const daily = mkTab(G.daily, true, "DAILY"), reset = mkTab(G.reset, false, "RESET");
    selectable(daily, fx, BC.green, { skip: () => true });   // DAILY already wears its selected-tab splat: a click lands that one again
    selectable(reset, fx, BC.dark);   // RESET is dark (#262626); its first press turns it red (SURE?), so that splat is red
    K.onRender(() => {
      for (const tb of [daily, reset]) {
        const r = tb.roll.v, hgt = tb.T.time[3];
        tb.tA.style.transform = `translateY(${-r * hgt}px)`; tb.tA.style.opacity = 1 - r; tb.tB.style.transform = `translateY(${(1 - r) * hgt}px)`; tb.tB.style.opacity = r;
      }
      reset.sure.style.opacity = reset.sureV.v; reset.sureLab.style.opacity = reset.sureV.v; reset.lab.style.opacity = 1 - reset.sureV.v;
      reset.art.style.opacity = 1 - reset.sureV.v;
      reset.dim.set(reset.used.v);
    });

    // BACK
    const BK = G.back.box, backG = div(leftL, "ms-abs", BK[0], BK[1], BK[2], BK[3]);
    const backArt = img(backG, "back.png", 0, 0, BK[2], BK[3]);
    txt(backG, "BACK", [0, 0, BK[2], BK[3]], G.back.fs, "#fff", "c");
    const back = node(backG, { origin: "50% 50%", glow: C.red, glowEl: backArt });
    selectable(back, fx, BC.red);

    // sub tabs REWARDS / CHALLENGES (the open one is green, with the bold halftone and the selected-tab splat behind it)
    const SB = G.sub, subL = div(centreL, "ms-abs", 0, 0);
    const subSplat = ink ? div(subL, "ms-splat", 0, 0, SB.splat[2], SB.splat[2]) : null;
    const subs = ["REWARDS", "CHALLENGES"].map((name, i) => {
      const x = SB.xs[i], g = div(subL, "ms-abs", x, 0, SB.act[1], SB.act[2]);
      const inA = img(g, "sub_inactive.png", 0, SB.inact[0] - SB.act[0], SB.inact[1], SB.inact[2]);
      const acA = img(g, "sub_active.png", 0, 0, SB.act[1], SB.act[2]);
      const tx = tex(g, "hb", SB.act[1] - 143 * (SB.act[2] / 75), 0, 143 * (SB.act[2] / 75), 144 * (SB.act[2] / 75), 0.25, ["sub_active.png", -(SB.act[1] - 143 * (SB.act[2] / 75)), 0, SB.act[1], SB.act[2]]);
      const lab = txt(g, name, [0, 0, SB.act[1], SB.act[2]], SB.fs, "#fff", "c");
      const n = node(g, { origin: "50% 60%", glow: C.green, glowEl: acA });
      g.style.top = SB.act[0] + "px";
      const nn = Object.assign(n, { inA, acA, tx, lab, act: K.val(i === ui.cur ? 1 : 0) });
      return selectable(nn, fx, BC.green, { skip: () => nn.act.b > 0.5 });   // the open tab already wears its selected-tab splat
    });
    const SEL2 = { tab: ui.cur, t0: -1e9, sign: 1 }, subN = { a: K.val(1) };
    K.onRender((t) => {
      subs.forEach((s) => {
        const v = s.act.v;
        s.acA.style.opacity = v; if (s.tx) s.tx.style.opacity = 0.25 * v; s.inA.style.opacity = 1 - v;
        s.lab.style.color = K.mix(C.tabGrey, "#ffffff", v);
        s.lab.style.transform = `translateY(${(1 - v) * (SB.inact[0] - SB.act[0]) * 0.5}px)`;
        s.glowEl = v > 0.5 ? s.acA : s.inA; s.glow = v > 0.5 ? C.green : null;
        if (v <= 0.5) s.acA.style.filter = "none";
      });
      if (subSplat) {
        const x = SB.xs[SEL2.tab] + SB.splat[0], y = SB.act[0] + SB.splat[1], u = (t - SEL2.t0) / INK.TS;
        const sc = INK.on && u >= 0 ? MS.landS(u, "Stamp") : 1, rot = INK.on && u >= 0 ? landTurn(u, "Stamp", SEL2.sign) : 0;
        place(subSplat, x - SB.splat[2] / 2, y - SB.splat[2] / 2);
        subSplat.style.transform = `rotate(${-SB.splat[3] + rot}deg) scale(${sc})`;
        subSplat.style.opacity = subN.a.v;
      }
    });

    // currency (coins + gems, each with its "+")
    const curs = {};
    for (const [k, Cg] of Object.entries(G.cur)) {
      const g = div(rightL, "ms-abs", 0, 0);
      const hold = div(g, "ms-holder", ...Cg.hold);
      const ic = img(g, Cg.icon[4], Cg.icon[0], Cg.icon[1], Cg.icon[2], Cg.icon[3]);
      const num = txt(g, "", [Cg.num[0], Cg.num[1], Cg.num[2], Cg.num[3]], Cg.num[4], "#fff", "c");
      const pg = div(g, "ms-abs", ...Cg.plus); img(pg, k === "coin" ? "plus_coin.png" : "plus_gem.png", 0, 0, Cg.plus[2], Cg.plus[3]);
      const plus = selectable(node(pg, { origin: "50% 50%" }), fx, BC[k], { centre: true });
      const v = K.val(k === "coin" ? D.coins : D.gems);
      curs[k] = Object.assign(node(g), { icon: ic, num, plus, v, bumpV: K.val(0) });
      ic.style.transformOrigin = "50% 50%";
      K.onRender(() => { num.textContent = K.fmt(v.v); ic.style.transform = `scale(${1 + 0.18 * bump(curs[k].bumpV.v)})`; num.style.transform = `scale(${1 + 0.08 * bump(curs[k].bumpV.v)})`; });
    }

    // the list: one layer per tab (REWARDS stand-in, CHALLENGES), clipped; on touch it scrolls with soft edges (E8)
    const Lg = G.list;
    const clip = div(centreL, "ms-clip", Lg.x - 30, Lg.clipTop, Lg.w + 60, Lg.clipBottom - Lg.clipTop);
    if (!G.board) { const m = "linear-gradient(180deg, transparent 0, #000 18px, #000 calc(100% - 26px), transparent 100%)"; clip.style.webkitMaskImage = clip.style.maskImage = m; }
    const heads = { special: ["SPECIAL CHALLENGES", "tag_special.png", C.gold], daily: ["DAILY CHALLENGES", "tag_daily.png", "#fff"], track: ["REWARD TRACK · SEASON 1", "tag_special.png", C.gold] };
    const pages = ["rewards", "challenges"].map((pk, pi) => {
      const lay = div(clip, "ms-abs", 30 - Lg.x, -Lg.clipTop);
      const items = [];
      let y = Lg.clipTop + 8;
      const seq = (BOARD.slots[pk]).map((s) => s.slice());
      seq.forEach(([t, a]) => {
        if (t === "H") {
          const hd = G.list.heads[a], [label, art, col] = heads[a];
          const yy = G.board ? seq.find((s) => s[0] === "H" && s[1] === a)[2] : y;
          const g = div(lay, "ms-abs", hd[0], yy, hd[1], hd[2]);
          img(g, art, 0, 0, hd[1], hd[2]);
          txt(g, label, [0, 0, hd[1], hd[2]], hd[3], col, "c");
          const n = node(g); n.kind = "head"; n.y = yy; n.h = hd[2]; items.push(n);
          y = yy + hd[2] + (G.board ? 13 : 10 * G.u);
        } else {
          const d = t === "R" ? D.special[a] : t === "D" ? D.daily[a] : D.track[a];
          const yy = G.board ? seq.find((s) => s[0] === t && s[1] === a)[2] : y;
          const r = buildRow(lay, d, Lg.x, yy, G, fx, t + a); r.kind = t; r.idx = a; r.h = Lg.rowH; items.push(r);
          y = yy + Lg.rowH + (G.board ? 13 : Lg.gap);
          if (!G.board && t === "R" && a === 1) y += 12 * G.u;
        }
      });
      const last = items[items.length - 1], max = Math.max(0, last.y + last.h + 16 - Lg.clipBottom);
      const sc = K.val(0);
      const pa = K.val(pi === ui.cur ? 1 : 0);
      K.onRender(() => { lay.style.transform = `translateY(${-sc.v}px)`; lay.style.opacity = pa.v; lay.style.visibility = pa.v < 0.01 ? "hidden" : "visible"; });
      return { lay, items, rows: items.filter((r) => r.kind !== "head"), scroll: sc, max, a: pa };
    });
    let bar = null;
    if (!G.board) {
      bar = div(centreL, "ms-scrollbar", Lg.x + Lg.w + 3, Lg.clipTop + 6, 5, 40);
      K.onRender(() => { const p = pages[ui.cur], vis = Lg.clipBottom - Lg.clipTop, tot = vis + p.max, hh = Math.max(30, (vis * vis) / tot) - 12;
        bar.style.height = hh + "px"; bar.style.top = Lg.clipTop + 6 + (p.max ? (p.scroll.v / p.max) * (vis - hh - 12) : 0) + "px"; bar.style.opacity = p.max ? 0.8 * A.all.v : 0; });
    }

    // Roblox's own top bar (Core UI: never moves with the screen; drawn on board layouts only)
    const topbarEl = G.topbar ? img(leftL, "topbar.png", ...G.topbar) : null;

    // console glyphs (§6.2): LB / RB on the sub tabs, B on BACK, X on RESET, A follows the focus ring
    const glyphs = [];
    if (mode === "console") {
      const gly = (parent, t, x, y, sz, col, sq) => { const g = div(parent, "ms-glyph" + (sq ? " sq" : ""), x, y, sq ? sz * 1.5 : sz, sz); g.style.background = col; g.style.fontSize = sz * 0.5 + "px"; g.textContent = t; glyphs.push(g); return g; };
      gly(centreL, "LB", SB.xs[0] - 82, SB.act[0] + 12, 44, "#2b2b2b", true);
      gly(centreL, "RB", SB.xs[1] + SB.act[1] + 16, SB.act[0] + 12, 44, "#2b2b2b", true);
      gly(leftL, "B", BK[0] + BK[2] + 14, BK[1] + 20, 44, "#d8344e");
      gly(leftL, "X", G.reset.box[0] + G.reset.box[2] + 14, G.reset.box[1] + 17, 44, "#2f6fe0");
    }
    const ring2 = div(root, "ms-ring", 0, 0, 10, 10); ring2.style.opacity = 0; ring2.style.zIndex = 50;
    const FR = { x: K.val(0), y: K.val(0), w: K.val(10), h: K.val(10), a: K.val(0) };
    K.onRender(() => { place(ring2, FR.x.v - 8, FR.y.v - 8, FR.w.v + 16, FR.h.v + 16); ring2.style.opacity = FR.a.v * A.all.v; });

    // the whole screen (close fades and dries everything, the ink included)
    K.onRender(() => {
      root.style.opacity = A.all.v; scr.style.opacity = 1;
      bgImg.style.opacity = A.bg.v;
      root.style.transform = G.board ? `translate(${bx + bs * 960 * (1 - A.allS.v)}px, ${by + bs * 540 * (1 - A.allS.v)}px) scale(${bs * A.allS.v})` : `scale(${A.allS.v})`;
      behindL.style.opacity = behindC.style.opacity = A.bg.v; if (topbarEl) topbarEl.style.opacity = A.bg.v;
      fx.top.style.opacity = A.all.v;
      for (const g of glyphs) g.style.opacity = A.all.v * A.bg.v;   // glyphs belong to the screen: hidden until it opens
    });

    // ---------- lookups for demos ----------
    const P = () => pages[ui.cur];
    ui.page = (i) => pages[i == null ? ui.cur : i];
    ui.row = (i, p) => pages[p == null ? ui.cur : p].rows[i];
    ui.el = { back: backG, reset: reset.el, daily: daily.el, sub: (i) => subs[i].el, coinPlus: curs.coin.plus.el, gemPlus: curs.gem.plus.el, coin: curs.coin.icon, gem: curs.gem.icon, tag: tagG, ring: rg.g, pill: pillG };
    ui.nodes = { back, reset, daily, subs, curs, tag: tagN, pill: pillN, ring: ringN, next: nextN, panel: pnl };
    const rootXY = (el) => { const b = fx.box(el); return [b.x, b.y, b.w, b.h]; };
    ui.rootXY = rootXY;

    // ---------- M1 open (after the SPAWN wipe reveals): the Mamba pace, 50 ms steps, ~0.75 s in all ----------
    const allItems = () => pages[ui.cur].items;
    if (opts.closed) {
      pnl.dx.set(-70); pnl.a.set(0); nextN.a.set(0); ringN.a.set(0); ringN.s.set(0.86); rg.f.set(0); pillN.a.set(0); tagN.a.set(0);
      [daily, reset].forEach((tb) => { tb.a.set(0); tb.dx.set(-46); }); back.a.set(0); back.dx.set(-46);
      subs.forEach((s) => { s.a.set(0); s.dy.set(-18); }); subN.a.set(0);
      Object.values(curs).forEach((c) => { c.a.set(0); c.dy.set(-18); });
      pages.forEach((p) => p.items.forEach((r) => { r.a.set(0); r.dy.set(-14); if (r.st) { r.st.f.set(0); r.st.n.set(0); } if (r.claim) r.claim.s.set(0); if (r.claim && r.claim.sp) r.claim.sp.a.set(0); if (r.stripeS) r.stripeS.set(0); }));
      if (selN) selN.a.set(0);
      A.all.set(1); A.bg.set(0);
    } else {
      rg.f.set(D.tier / D.tiers);
    }
    ui.open = (t) => {
      K.at(t, () => {
        pnl.dx.to(0, 220, "outCubic"); pnl.a.to(1, 160, "outQuad");
        nextN.a.to(1, 150, "outQuad", 60); nextN.dy.set(-10); nextN.dy.to(0, 150, "outCubic", 60);
        ringN.a.to(1, 180, "outQuad", 100); ringN.s.to(1, 220, "outBack", 100);
        rg.f.to(D.tier / D.tiers, 450, "outCubic", 140);
        pillN.a.to(1, 120, "outQuad", 220); pillN.s.set(0.8); pillN.s.to(1, 180, "outBack", 220);
        tagN.a.to(1, 120, "outQuad", 270); tagN.s.set(0.8); tagN.s.to(1, 200, "outBack", 270);
        daily.a.to(1, 150, "outQuad", 160); daily.dx.to(0, 150, "outCubic", 160);
        reset.a.to(1, 150, "outQuad", 210); reset.dx.to(0, 150, "outCubic", 210);
        back.a.to(1, 150, "outQuad", 300); back.dx.to(0, 150, "outCubic", 300);
        subs.forEach((s, i) => { s.a.to(1, 160, "outQuad", 80 + 50 * i); s.dy.to(0, 160, "outCubic", 80 + 50 * i); });
        subN.a.to(1, 160, "outQuad", 120);
        Object.values(curs).forEach((c, i) => { c.a.to(1, 160, "outQuad", 100 + 50 * i); c.dy.to(0, 160, "outCubic", 100 + 50 * i); });
        // the list drops in (your 10-15 "list dropdown"), 35 ms apart; bars fill 80 ms after each row lands
        let d0 = 180;
        allItems().forEach((r, i) => {
          const d = d0 + 35 * i;
          r.a.to(1, 150, "outQuad", d); r.dy.to(0, 150, "outCubic", d);
          if (r.st) { r.st.f.to(r.d.cur / r.d.max, 300, "outCubic", d + 80); r.st.n.to(r.d.cur, 300, "outCubic", d + 80); }
          if (r.claim) { r.claim.s.to(1, 280, "outBack", d + 160); if (r.st.state === "claimable") r.stripeS.to(1, 150, "outCubic", d + 120); }   // CLAIM pops up
          if (r.claim && r.claim.sp && r.st.state === "claimable" && MS.CLAIMSPLAT.rest) K.after(d + 200, () => landClaimSplat(r));   // I11 (only in the "Rest" look)
        });
        if (selN) { selN.a.set(1); }
      });
      // I1: the panel flash behind the Reward Panel's edge + the selected-tab splats land on DAILY and CHALLENGES
      K.at(t + 0.02, () => { fx.land(psvg, INK.green, { fit: true, size: 1.12, sizeH: 1.04, flash: true, preset: "Panel", hold: 0.25, fade: 0.4, parent: panelG, before: psvg }); });
      K.at(t + 0.12, () => { landSel(); if (selN) landSelDaily(); });
    };
    function landClaimSplat(r, drops = 4) { const sp = r.claim.sp; sp.t0 = K.t; sp.sign = rnd() < 0.5 ? -1 : 1; sp.a.set(1); const c = fx.box(sp.el); fx.spray(c.x + c.w / 2, c.y + c.h / 2, 40, drops, BC.green); }
    const landSel = () => { SEL2.t0 = K.t; SEL2.sign = rnd() < 0.5 ? -1 : 1; if (subSplat) { const c = fx.box(subSplat); fx.spray(c.x + c.w / 2, c.y + c.h / 2, SB.splat[2] * 0.6, 6); } };
    const SEL1 = { t0: -1e9, sign: 1 };
    const landSelDaily = () => { SEL1.t0 = K.t; SEL1.sign = rnd() < 0.5 ? -1 : 1; const c = fx.box(selSplat); fx.spray(Math.max(10, c.x + c.w / 2), c.y + c.h / 2, G.sel[2] * 0.6, 6); };
    if (selSplat) K.onRender((t) => { const u = (t - SEL1.t0) / INK.TS, sc = INK.on && u >= 0 ? MS.landS(u, "Stamp") : 1, rot = INK.on && u >= 0 ? landTurn(u, "Stamp", SEL1.sign) : 0;
      selSplat.style.transform = `translate(${selN.dx.v}px, 0) rotate(${-G.sel[3] + rot}deg) scale(${sc})`; selSplat.style.opacity = selN.a.v; });

    // ---------- M9 close: the list folds up from the bottom (20 ms apart), then everything fades + shrinks, the ink dries ----------
    ui.close = (t) => {
      K.at(t, () => {
        const its = allItems().slice().reverse();
        its.forEach((r, i) => { r.a.to(0, 90, "inQuad", 20 * i); r.dy.to(-10, 90, "inQuad", 20 * i); });
        const d = 20 * its.length + 40;
        A.all.to(0, 200, "inCubic", d); A.allS.to(0.985, 200, "inCubic", d); A.bg.to(0, 220, "inCubic", d);
      });
    };

    // ---------- M2 sub-tab switch: the content swaps at once (the reference), the new rows drop in 35 ms apart ----------
    ui.subTo = (t, i) => K.at(t, () => {
      if (i === ui.cur) return;
      const old = pages[ui.cur], nw = pages[i];
      old.a.to(0, 80, "linear");
      subs[ui.cur].act.to(0, 120, "outQuad"); subs[i].act.to(1, 120, "outQuad"); subs[i].popIt(160);
      ui.cur = i; SEL2.tab = i; if (subs[i].select) subs[i].select(false);   // its selected-tab splat takes over
      nw.a.set(1); nw.scroll.set(0);
      nw.items.forEach((r, k) => { r.a.set(0); r.dy.set(-14); r.a.to(1, 150, "outQuad", 60 + 35 * k); r.dy.to(0, 150, "outCubic", 60 + 35 * k);
        if (r.st) { r.st.f.set(0); r.st.n.set(0); r.st.f.to(r.d.cur / r.d.max, 300, "outCubic", 140 + 35 * k); r.st.n.to(r.d.cur, 300, "outCubic", 140 + 35 * k); }
        if (r.claim) { r.claim.s.set(0); r.claim.s.to(1, 280, "outBack", 220 + 35 * k); }
        if (r.claim && r.claim.sp && r.st.state === "claimable") { r.claim.sp.a.set(0); if (MS.CLAIMSPLAT.rest) K.after(260 + 35 * k, () => landClaimSplat(r)); } });
      K.after(40, () => landSel());   // I2: the selected-tab splat jumps to the new tab and lands (Stamp + 6 droplets)
    });

    const side = () => (MS.CLICK.left ? "left" : undefined);
    // the latest look: ink only on a click, in the button's colour (MS.SELECT.mode "click"); the old hover flicks (I4) come
    // back only with button splats off
    const clickMode = () => MS.SPLATS.on && MS.SELECT.on && MS.SELECT.mode === "click";
    const oldFlick = () => !MS.SPLATS.on || !MS.SELECT.on;
    // a click's ink: the button's own splat (click mode) and/or the 11-04 ink burst (MS.CLICK.burst, or the hover look)
    const clickInk = (n, el, col, drops, size, o = {}) => { const done = clickMode() && n.clickSplat ? n.clickSplat(col, drops) : false;
      if (!done || MS.CLICK.burst) fx.press(el, col, drops, size, o.centre ? undefined : side(), o.burst); };
    // CLAIM answers a click with the splat you drew on it (I11): it lands again with 10 drops, then dries with CLAIMED (D22)
    // (with ClaimSplat "OnClick" that splat is hidden until this moment, in every look)
    const claimInk = (r) => { const land = r.claim.sp && (clickMode() || !MS.CLAIMSPLAT.rest);
      if (land) landClaimSplat(r, 10);
      if (!land || !clickMode() || MS.CLICK.burst) fx.press(r.claim.el, clickMode() ? BC.green : INK.green, 10, 1.8, side()); };
    // hover / press for demos
    ui.hover = {
      sub: (i, on) => { subs[i].hover(on); if (on && oldFlick()) fx.flick(subs[i].el); },
      back: (on) => { back.hover(on); if (on && oldFlick()) fx.flick(backG, INK.red, 2); },
      reset: (on) => { reset.hover(on); if (on && oldFlick()) fx.flick(reset.el, INK.green, 2); },
      daily: (on) => daily.hover(on),
      row: (i, on, p) => { const r = ui.row(i, p); r.hov.to(on ? 1 : 0, 100, "outQuad"); },
      claim: (i, on, p) => { const r = ui.row(i, p); if (r.claim) { r.claim.hover(on); if (on && oldFlick()) fx.flick(r.claim.el, INK.green, 3); } },
      plus: (k, on) => { curs[k].plus.hover(on); },
    };
    ui.press = {
      // a tab: the open tab's splat answers (it lands on a newly opened tab via subTo, I2, or lands again on the open one)
      sub: (i) => { subs[i].tap(); if (clickMode()) { if (subs[i].act.b > 0.5) landSel(); } else fx.press(subs[i].el, INK.green, 7, 1.3, side(), { parent: subL, before: subL.firstChild }); },
      back: () => { back.tap(); clickInk(back, backG, BC.red, 7, 1.5); },
      plus: (k) => { curs[k].plus.tap(); clickInk(curs[k].plus, curs[k].plus.el, BC[k], 6, 2.2, { centre: true }); },
      daily: () => { daily.tap(); if (clickMode()) landSelDaily(); else fx.press(daily.el, INK.green, 6, 1.1, side()); },
      reset: () => { reset.tap(); clickInk(reset, reset.el, BC.dark, 6, 1.2); },
      claim: (i, p) => { const r = ui.row(i, p); if (r.claim) { r.claim.tap(); claimInk(r); } },
    };

    // ---------- M6 claim: CLAIM squashes + bursts, rewards fly to the counters, the counters count up, the track moves ----------
    // o.track: a REWARDS-tab tier (the claimable count goes down; the ring and the special row don't move)
    let claimable = D.claimable, tier = D.tier;
    const tagText = (n) => n + (n === 1 ? " Reward" : " Rewards") + " Claimable!";
    ui.claim = (t, i, p, o = {}) => {
      const r = () => ui.row(i, p);
      K.at(t, () => { const rr = r(); rr.claim.tap(); claimInk(rr); rr.claim.hover(false); });
      // its splat dries with CLAIMED (D22); in the click look it holds 0.22 s more so the click's splat reads first
      K.at(t + 0.08, () => { const rr = r(); rr.claim.on.to(1, 140, "outQuad"); rr.stripeS.to(0, 160, "inCubic"); rr.st.state = "claimed"; if (rr.claim.sp) rr.claim.sp.dry.to(1, 300, "inQuad", clickMode() ? 220 : 0);
        const ch = rr.chips; if (!clickMode()) fx.dot(rr.claim.el, INK.green, 4, 1.4, side());
        ch.forEach((c, ci) => fly(c, ci)); });
      if (o.track) { K.at(t + 0.9, () => { claimable -= 1; tagT.textContent = tagText(claimable); tagN.popIt(260); fx.land(tagG, INK.green, { preset: "Stamp", size: 1.1, hold: 0.2, drops: 6 }); }); return; }
      // the left panel: the ring sweeps to the next tier, the pill counts up, the claimable tag gains one (I6 / I9)
      K.at(t + 0.75, () => { tier += 1; rg.f.to(Math.min(1, tier / D.tiers), 300, "outCubic"); fx.land(rg.g, INK.pink, { size: 1.05, preset: "Splat", hold: 0.2, fade: 0.35, drops: 6 }); });
      K.at(t + 1.0, () => { pillT.textContent = tier + "/" + D.tiers; pillN.popIt(240); claimable += 1; tagT.textContent = tagText(claimable); tagN.popIt(260); fx.land(tagG, INK.green, { preset: "Stamp", size: 1.1, hold: 0.2, drops: 6 }); });
      // the special "Complete 3 daily challenges" moves 0/3 -> 1/3 (it counts claims, as your frame shows 0/3 beside a 10/10)
      K.at(t + 1.15, () => { const sp = pages[1].rows[0]; sp.d = Object.assign({}, sp.d, { cur: sp.d.cur + 1 }); sp.st.f.to(sp.d.cur / sp.d.max, 300, "outCubic"); sp.st.n.to(sp.d.cur, 300, "outCubic"); });
    };
    // E6: each chip sends 5 icons on a curve to its counter, 40 ms apart; each arrival bumps the counter (E7)
    function fly(chip, ci) {
      const [sx, sy, sw, sh] = rootXY(chip.icon), target = chip.kind === "gem" ? curs.gem : curs.coin, [tx, ty, tw, th] = rootXY(target.icon);
      const n = 5, per = chip.amt / n;
      for (let k = 0; k < n; k++) {
        const e = img(fx.top, chip.kind === "gem" ? "rw_gem.png" : "rw_coin.png", 0, 0, 30, 30); e.style.opacity = 0;
        const p = K.val(0), t0d = 40 * k + 60 * ci, ox = (k - 2) * 26, oy = -60 - 20 * (k % 2);
        K.after(t0d, () => { e.style.opacity = 1; p.to(1, 520, "inOutCubic"); });
        K.after(t0d + 520, () => { e.remove(); target.v.to(target.v.b + per, 160, "outQuad"); target.bumpV.set(0); target.bumpV.to(1, 160, "outQuad"); if (k === n - 1) fx.dot(target.icon, chip.kind === "gem" ? INK.blue : INK.gold, 3, 1.6); });
        K.onRender(() => { if (!e.parentNode) return; const u = p.v, ax = sx + sw / 2 + ox * Math.sin(Math.PI * u) , ay = sy + sh / 2;
          const bx2 = tx + tw / 2, by2 = ty + th / 2, mx = (ax + bx2) / 2 + ox, my = Math.min(ay, by2) + oy - 120;
          const x = (1 - u) * (1 - u) * ax + 2 * (1 - u) * u * mx + u * u * bx2, y = (1 - u) * (1 - u) * ay + 2 * (1 - u) * u * my + u * u * by2;
          const s = 1 + 0.35 * Math.sin(Math.PI * u); e.style.transform = `translate(${x - 15}px, ${y - 15}px) scale(${s})`; });
      }
    }

    // ---------- RESET (★ D4): first press arms it (SURE?, 2 s), the second redraws the unfinished daily rows ----------
    ui.resetArm = (t) => K.at(t, () => { reset.tap(); reset.sureV.to(1, 120, "outQuad"); reset.popIt(180); clickInk(reset, reset.el, BC.red, 5, 1.1); });   // it turns red (SURE?), so does its splat
    ui.resetGo = (t) => {
      K.at(t, () => { reset.tap(); clickInk(reset, reset.el, clickMode() ? BC.dark : INK.red, 6, 1.4); reset.sureV.to(0, 160, "outQuad", 120); reset.used.to(1, 200, "outQuad", 300); });   // back to its dark
      // the bars to redraw are picked at the press, so one that finished meanwhile (M11) keeps its CLAIM
      K.at(t + 0.1, () => pages[1].rows.filter((r) => r.kind === "D" && r.st.state === "open").forEach((r, k) => {
        const nd = D.reroll[r.idx];
        K.after(35 * k, () => { r.s.to(0.0, 90, "inQuad"); });
        K.after(35 * k + 90, () => { r.title.textContent = nd.title; r.title.style.fontSize = r.titleFs + "px"; fit(r.title, r.titleMax); r.d = Object.assign({}, r.d, nd); r.st.max = nd.max; r.st.f.set(0); r.st.n.set(0);
          r.s.to(1, 160, "outBack"); fx.dot(r.title, INK.green, 3, 0.9); });
      }));
    };
    // M11: a mission is done while the screen is open: the bar fills (0.30 s), its chips slide left to make room (0.22 s Cubic
    // Out), its CLAIM pops up (UIScale 0 -> 1, 0.28 s Back Out, + fade 0.12) with its splat landing (I11) and the ready stripe
    // grows (0.15 s). The "Rewards Claimable!" tag stays: it counts track tiers, which only a CLAIM press moves.
    ui.complete = (t, i, p) => {
      const r = () => ui.row(i, p);
      K.at(t, () => { const rr = r(); rr.st.f.to(1, 300, "outCubic"); rr.st.n.to(rr.st.max, 300, "outCubic"); rr.d = Object.assign({}, rr.d, { cur: rr.st.max }); rr.st.state = "claimable"; });
      K.at(t + 0.3, () => { const rr = r(); rr.chipShift.to(1, 220, "outCubic"); rr.stripeS.to(1, 150, "outCubic", 60); });
      K.at(t + 0.38, () => { const c = r().claim; c.ready.set(1); c.a.set(0); c.a.to(1, 120, "outQuad"); c.s.set(0); c.s.to(1, 280, "outBack"); });
      K.at(t + 0.42, () => { const rr = r(); if (rr.claim.sp && MS.CLAIMSPLAT.rest) landClaimSplat(rr); });   // its splat waits for a click (ClaimSplat "OnClick")
    };
    // E5 deny: RESET is already used today, so it shakes (±7 px, 3 swings, 0.25 s) and splats in its own dark (the earlier looks flicked red)
    ui.resetDeny = (t) => K.at(t, () => { reset.tap(); reset.dx.play((p) => 7 * Math.sin(p * Math.PI * 6) * (1 - p), 250);
      if (clickMode()) reset.clickSplat(BC.dark, 3); else fx.flick(reset.el, INK.red, 3, side()); });
    // ★ D16: a "+" tile shakes and shows today's "Soon!" bubble (HudPolished's), held 1.2 s
    const soon = {};
    for (const k of Object.keys(curs)) {
      const pl = curs[k].plus.el, b = div(rightL, "ms-soon", 0, 0); b.textContent = "Soon!"; b.style.opacity = 0;
      const bs2 = K.val(0), ba = K.val(0); soon[k] = { b, bs2, ba };
      K.onRender(() => { const x = parseFloat(pl.style.left) + parseFloat(pl.style.width) / 2, y = parseFloat(pl.style.top) + parseFloat(pl.style.height) + 12;
        b.style.left = x + "px"; b.style.top = y + "px"; b.style.opacity = ba.v * A.all.v; b.style.transform = `translate(-50%, 0) scale(${0.6 + 0.4 * bs2.v})`; });
    }
    ui.soon = (t, k) => K.at(t, () => { const c = curs[k], S2 = soon[k]; c.plus.tap(); c.plus.dx.play((p) => 4 * Math.sin(p * Math.PI * 6) * (1 - p), 250); if (clickMode() && c.plus.clickSplat) c.plus.clickSplat(BC[k], 6);
      S2.bs2.set(0); S2.bs2.to(1, 180, "outBack"); S2.ba.set(0); S2.ba.to(1, 120, "outQuad"); S2.ba.to(0, 150, "inQuad", 1320); });
    // M7 the timer rolls to the next minute
    ui.tick = (t, which, text) => K.at(t, () => { const tb = which === "reset" ? reset : daily; tb.tB.textContent = text; tb.roll.set(0); tb.roll.to(1, 180, "outCubic"); K.after(200, () => { tb.tA.textContent = text; tb.roll.set(0); }); });
    // touch scroll (M12)
    ui.scrollTo = (t, y, ms = 450, p) => K.at(t, () => { const pg = pages[p == null ? ui.cur : p]; pg.scroll.to(K.clamp(y, 0, pg.max), ms, "outCubic"); });
    ui.maxScroll = (p) => pages[p == null ? ui.cur : p].max;
    // E9 gamepad focus ring (glides 120 ms between targets)
    let focusBtn = null;
    ui.focus = (t, target, show = true) => K.at(t, () => { const el = typeof target === "function" ? target() : target, [x, y, w, hh] = rootXY(el);
      const first = FR.a.v < 0.05; const ms = first ? 0 : 120, nb = show ? BTN.get(el) : null;
      FR.x.to(x, ms, "outCubic"); FR.y.to(y, ms, "outCubic"); FR.w.to(w, ms, "outCubic"); FR.h.to(hh, ms, "outCubic"); FR.a.to(show ? 1 : 0, 120);
      if (focusBtn && focusBtn !== nb) focusBtn.hover(false);
      if (nb) nb.hover(true); else if (show && !first && !clickMode()) fx.flick(el, INK.green, 2);   // cards (not buttons) flick, except in the click look
      focusBtn = nb; });
    ui.glyphs = glyphs;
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
  MS.wipe = (parent, W, H, t0, color = "#9be22d", opts = {}) => {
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
  MS.device = (stage, kind, label) => {
    const spec = {
      pc: { W: 1920, H: 1080, x: 0, y: 0, dw: 1920, dh: 1080 },
      console: { W: 1920, H: 1080, x: 0, y: 0, dw: 1920, dh: 1080 },
      phone: { W: 1097, H: 507, dw: 1730, dh: 800, r: 70, b: 22 },
      tablet: { W: 1067, H: 800, dw: 1160, dh: 870, r: 46, b: 26 },
      ultrawide: { W: 2520, H: 1080, dw: 1840, dh: 789, r: 16, b: 14 },
    }[kind];
    if (spec.x == null) { spec.x = (1920 - spec.dw) / 2; spec.y = (1080 - spec.dh) / 2 + (label ? 10 : 0); }
    if (kind !== "pc" && kind !== "console") {
      div(stage, "ms-backdrop", 0, 0);
      const fr = div(stage, "ms-device", spec.x - spec.b, spec.y - spec.b, spec.dw + 2 * spec.b, spec.dh + 2 * spec.b); fr.style.borderRadius = spec.r + "px";
      if (label) { const l = K.h("div", "ms-devlabel", stage); l.textContent = label; place(l, spec.x, spec.y + spec.dh + spec.b + 14); l.style.width = spec.dw + "px"; l.style.textAlign = "center"; }
    }
    const el = div(stage, "ms-abs", spec.x, spec.y, spec.W, spec.H);
    el.style.transformOrigin = "0 0"; el.style.transform = `scale(${spec.dw / spec.W}, ${spec.dh / spec.H})`;
    if (kind === "phone" || kind === "tablet") { el.style.borderRadius = spec.r - spec.b + "px"; el.style.overflow = "hidden"; }
    return { el, W: spec.W, H: spec.H, zoom: spec.dw / spec.W, x: spec.x, y: spec.y };
  };
})();
