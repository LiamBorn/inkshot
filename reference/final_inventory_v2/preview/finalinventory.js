// FinalInventory v2 preview engine (roblox-ui-motion-plan, 2026-11-11). FI.build(parent, opts) draws the user's Figma frame
// "FInalInventory" (Splatoon UI › InkShot, GROUP 1606:1144) as it is today: the rarity cards (card art exported from the frame:
// art/inv/card_<Rarity>.png, the user's Selected look art/inv/sel_<Rarity>.png), the 5 x 3 grid of 15 slots with a card well
// (the frame's "Empty Slots" silhouette) under every slot, the pager (‹ 1/3 ›, drawn at 35 % as in the frame), BACK, the coin /
// gem bars, Roblox's top bar, and the crate pop-up (CrateOpening 1633:1803). Text is FredokaOne at the Figma size (Roblox's
// TextSize is 1.155 x that size; the two look the same). Board layouts (pc / console / ultrawide) are the frame px for px from
// its Base Color corner; touch layouts (phone / tablet) re-flow the same art (PLAN.md §6). Every motion of PLAN.md §5 is a
// call on the returned ui that a demo schedules with K.at; its numbers are the plan's numbers. Switches are named after the
// Roblox switches of PLAN.md §7. Built from reference/final_inventory/preview/finalinventory.js (the 11-04 plan, live 11-05).
(() => {
  const FI = (window.FI = {});
  const ART = "art/";
  const C = (FI.C = { bg: "#ff5c5c", box: "#212121", contents: "#5ab2ff", buy: "#49f365", red: "#ff3d5e", x: "#f34949",
    sub: "#cfcfcf", green: "#49f365", dark: "#1f9c3c", gold: "#fcc604", blue: "#2e95fa", track: "#2e2e2e", owned: "#1b1b1b",
    pager: "#f4b4b4", pagerTxt: "#7a3a3a", equipped: "#2e2e2e" });
  // the five rarities: the cards' RaritiesBackground (plate) / RaritiesMain (face) colours; the contents list uses the same five
  const RANK = (FI.RANK = [
    { key: "common", name: "Common", face: "#e9e9e9", plate: "#4d4d4d", label: "COMMON" },
    { key: "uncommon", name: "Uncommon", face: "#01f511", plate: "#44be5a", label: "UNCOMMON" },
    { key: "rare", name: "Rare", face: "#0192f5", plate: "#4467be", label: "RARE" },
    { key: "epic", name: "Epic", face: "#bc01f5", plate: "#7844be", label: "EPIC" },
    { key: "legendary", name: "Legendary", face: "#f58f01", plate: "#c58c3c", label: "LEGENDARY" },
  ]);
  // FredokaOne advance widths (em) for ' '..'~' (from reference/crate_opening: kit/fonts/FredokaOne-Regular.ttf); in Roblox: TextService:GetTextSize
  const FW = [0.253,0.267,0.429,0.749,0.475,0.838,0.748,0.208,0.384,0.384,0.503,0.527,0.238,0.433,0.237,0.526,0.608,0.407,0.609,0.608,0.592,0.530,0.560,0.561,0.582,0.560,0.238,0.237,0.627,0.478,0.627,0.512,0.908,0.765,0.646,0.679,0.704,0.638,0.637,0.714,0.699,0.257,0.549,0.639,0.587,0.870,0.720,0.775,0.632,0.830,0.631,0.583,0.731,0.726,0.783,0.999,0.741,0.686,0.643,0.348,0.528,0.348,0.526,0.826,0.482,0.596,0.592,0.517,0.598,0.573,0.450,0.585,0.605,0.255,0.252,0.536,0.327,0.851,0.606,0.600,0.582,0.582,0.457,0.489,0.449,0.606,0.638,0.793,0.567,0.604,0.586,0.381,0.217,0.381,0.651];
  const textW = (FI.textW = (t, fs) => { let w = 0; for (const ch of t) { const k = ch.charCodeAt(0) - 32; w += k >= 0 && k < FW.length ? FW[k] : 0.6; } return w * fs; });

  // ---------- the items (PLAN.md §4): crates + consumables (the 11-04 picks), weapon skins (CrateConfig, 11-11), titles ----------
  const GUNS = (FI.GUNS = { InkAK: "Ink AK", InkBurstRifle: "Ink Burst Rifle", InkShotgun: "Ink Shotgun", InkRPG: "Ink RPG", InkSniper: "Ink Sniper", InkPistol: "Ink Pistol" });
  const STACKS = [
    { key: "cosmic", kind: "crate", name: "Cosmic Vault Crate", sub: "Weapon Skin Crate", art: "item_cosmic.png", rar: 3, count: 12, value: 6000,
      odds: [[4, 6, 2, 1], [3, 11, 1, 0], [2, 18, 2, 1], [1, 30, 3, 2], [0, 35, 4, 3]] },
    { key: "koi", kind: "crate", name: "Koi Crate", sub: "Weapon Skin Crate", art: "crate_koi.png", rar: 4, count: 7, value: 5000,
      odds: [[4, 6, 2, 0], [3, 11, 1, 0], [2, 18, 2, 1], [1, 30, 3, 1], [0, 35, 4, 2]] },
    { key: "neon", kind: "crate", name: "Neon Arcade Crate", sub: "Weapon Skin Crate", art: "item_neon.png", rar: 1, count: 3, value: 3000,
      odds: [[4, 4, 2, 0], [3, 8, 1, 0], [2, 15, 2, 0], [1, 28, 3, 1], [0, 45, 4, 2]] },
    { key: "street", kind: "crate", name: "Street Paint Crate", sub: "Weapon Skin Crate", art: "item_street.png", rar: 0, count: 1, value: 1500,
      odds: [[4, 2, 2, 0], [3, 6, 1, 0], [2, 13, 2, 0], [1, 27, 3, 1], [0, 52, 4, 3]] },
    { key: "xp", kind: "use", name: "2× XP Boost", sub: "Doubles XP for 30 min", art: "item_xp.png", rar: 2, count: 2, desc: ["Doubles XP", "30 min each use"] },
    { key: "coin", kind: "use", name: "2× Coin Boost", sub: "Doubles coins for 30 min", art: "item_coin.png", rar: 2, count: 5, desc: ["Doubles coins", "30 min each use"] },
    { key: "reroll", kind: "use", name: "Quest Reroll", sub: "Swaps a weekly quest", art: "item_reroll.png", rar: 2, count: 1, desc: ["Swaps one", "weekly quest"] },
  ];
  // [gun, skin, rarity index, crate] (CrateConfig skin pools, WIP 11-11: each crate 4 Common, 3 Uncommon, 2 Rare, 1 Epic, 2 Legendary;
  // the Street Paint + Koi pools have preview pictures; the Neon Arcade + Cosmic Vault pools are the same shape)
  const SKINS = (FI.SKINS = {});
  [["InkAK", "Wildstyle", 4, "street"], ["InkBurstRifle", "Throw-Up", 3, "street"], ["InkShotgun", "Bubble Letters", 2, "street"],
   ["InkRPG", "Hazard Tape", 2, "street"], ["InkAK", "Drip Stripes", 1, "street"], ["InkSniper", "Checker Tag", 1, "street"],
   ["InkPistol", "Stencil", 1, "street"], ["InkSniper", "Masterpiece", 4, "street"], ["InkPistol", "Primer Grey", 0, "street"], ["InkShotgun", "Traffic Cone", 0, "street"],
   ["InkBurstRifle", "Brick Red", 0, "street"], ["InkAK", "Chalk", 0, "street"],
   ["InkAK", "Koi Pond", 4, "koi"], ["InkBurstRifle", "Dragon Gate", 4, "koi"], ["InkSniper", "Golden Carp", 3, "koi"],
   ["InkAK", "Tide Pool", 2, "koi"], ["InkShotgun", "Lotus", 2, "koi"], ["InkBurstRifle", "Cherry Blossom", 1, "koi"],
   ["InkSniper", "Tide", 1, "koi"], ["InkPistol", "Paper Lantern", 1, "koi"], ["InkPistol", "River Stone", 0, "koi"],
   ["InkShotgun", "Bamboo", 0, "koi"], ["InkAK", "Rice Paper", 0, "koi"], ["InkRPG", "Ink Wash", 0, "koi"],
  ].forEach(([gun, skin, rar, crate]) => { const id = gun + "_" + skin.replace(/[\s\-]/g, "");
    SKINS[skin] = { key: id, kind: "skin", name: skin, sub: GUNS[gun] + " skin", gun, art: "skins/" + id + ".png", rar, count: 1, crate }; });
  // titles (reference/titles: the 23 + DEV, OwnedCosmetics / EquippedTitle): a stand-in of each look on its card
  const TITLES = (FI.TITLES = {
    FreshInk: { name: "Fresh Ink", rar: 0, fill: "linear-gradient(180deg,#ffffff,#e9fff0)", stroke: "#1f9c3c" },
    TidalWave: { name: "Tidal Wave", rar: 3, fill: "linear-gradient(180deg,#bff7ff 0%,#3df0ff 45%,#0b5bd3 100%)", stroke: "#0a2c66" },
    ToxicOoze: { name: "Toxic Ooze", rar: 3, fill: "linear-gradient(180deg,#e9ff8a,#c6ff3d 40%,#2fbf3a)", stroke: "#123d12" },
    Inferno: { name: "Inferno", rar: 3, fill: "linear-gradient(180deg,#ffe36b,#ff8a1f 50%,#d6202e)", stroke: "#3d0808" },
    GoldVolt: { name: "Gold Volt", rar: 4, fill: "linear-gradient(180deg,#fff4c9,#ffd84a 45%,#f5a201)", stroke: "#4a2a00" },
    Glitch: { name: "Glitch", rar: 4, fill: "linear-gradient(90deg,#4ff7ff,#ffffff 50%,#ff4fd8)", stroke: "#15121f" },
  });
  Object.entries(TITLES).forEach(([id, T]) => Object.assign(T, { key: "title_" + id, kind: "title", sub: "Title", count: 1 }));
  const mk = (o, extra) => Object.assign({}, o, extra || {});
  // profiles for the demos (PLAN.md §4: crates by value, consumables, then skins and titles newest first)
  FI.PROFILE = {
    // 33 things: 3 pages on PC (15 + 15 + 3), 4 on a tablet, 7 on a phone
    big: () => [...STACKS.map((s) => mk(s)),
      ...["Dragon Gate", "Wildstyle", "Throw-Up", "Tide Pool", "Bubble Letters", "Hazard Tape", "Cherry Blossom", "Tide", "Paper Lantern",
        "Drip Stripes", "Checker Tag", "Stencil", "Masterpiece", "River Stone", "Bamboo", "Rice Paper", "Primer Grey", "Traffic Cone", "Brick Red", "Chalk"]
        .map((n) => mk(SKINS[n], { equipped: n === "Wildstyle" || n === "Throw-Up" })),
      ...["GoldVolt", "Inferno", "TidalWave", "ToxicOoze", "Glitch", "FreshInk"].map((n) => mk(TITLES[n], { equipped: n === "GoldVolt" }))],
    // 13 things: one page (two wells left); the Koi x5 opening fills it and opens page 2
    small: () => [...STACKS.map((s) => mk(s)),
      ...["Throw-Up", "Hazard Tape", "Checker Tag", "Stencil", "Bamboo", "Chalk"].map((n) => mk(SKINS[n], { equipped: n === "Throw-Up" }))],
    // the frame as drawn: the seven stacks
    frame: () => STACKS.map((s) => mk(s)),
  };
  // compatibility with the crate-opening engine (co/crateopening.js): DATA.cards / DATA.demo = the default list and its counts
  const D = (FI.DATA = { coins: 143879, gems: 0, cards: FI.PROFILE.big() });
  D.demo = D.cards.map((c) => c.count);
  // today's InventoryModel.useCounts: x1, x5 once you own 5, and your max (up to 10) as the last button; never a button you can't use
  FI.useCounts = (n) => { if (n < 1) return []; const out = [1]; if (n >= 5) out.push(5); const m = Math.min(n, 10); if (m > 1 && m !== 5) out.push(m); return out; };

  // ---------- switches (PLAN.md §5, §8; the Roblox switch in brackets) ----------
  const INK = (FI.INK = { on: true, TS: 4, size: 0.6, green: "#49f365", dark: "#1f9c3c", red: "#ff3d5e", gold: "#fcc604", blue: "#2e95fa" });   // [InventoryMotion.InkFx]
  const TEX = (FI.TEX = { on: true });        // [Textures] the bold halftone on the pop-up's selected buttons (your BuySelected / SelectedBuy)
  FI.SPLATS = { on: false };                  // [CornerSplats] 11-04's corner + border splats: removed by you from the frame (11-11), off
  FI.CLICK = { left: true };                  // [ClickSplatSide] a click's splat sits at a bar's left end (your 11-04 rule)
  FI.SELECT = { mode: "click" };              // [SelectSplat] a button's splat lands only when clicked (your 11-04 rule)
  FI.POP = { from: "card" };                  // [PopFrom] the pop-up grows out of the card you clicked (11-04 D6)
  FI.HIDE = { on: true };                     // [HideUnusable] only the amounts you can open (11-04 D8)
  FI.DIM = { on: false };                     // [PopupDim] no dim behind the pop-up (11-04 D28)
  const PAGE = (FI.PAGE = { wrap: true, turnMs: 300, flickMs: 260, backMs: 220, wheelGap: 0.18 });   // [Pages.Circular, TweenTime …] ★ D10–D13
  const SHINE = (FI.SHINE = { legendary: true, fresh: true });   // [CardShine on Legendary (live 11-08)], [NewShine] ★ D16
  FI.CONTENTS = { on: false };                // [Contents] the user, 11-11: "Remove this pop up frame where it shows what consists within a crate":
                                              // no CONTENTS button or odds list on a crate's pop-up | true = the 11-04 toggle (live today)
  FI.SELPOP = { on: true };                   // [SelectPop] the user, 11-11: "Have Selected outline pops up over a Frame when a user is hovering
                                              // over the frame": the Selected look pops up (0.85 -> 1, 0.22 s Back Out) | false = the 0.10 s cross-fade
  // Roblox's EasingStyle.Back, Out (overshoot 1.70158: peaks ≈ 10 % past the target), for the Selected pop
  const robloxBackOut = (x) => { const s = 1.70158, u = x - 1; return 1 + (s + 1) * u * u * u + s * u * u; };
  FI.COUNTS = { all: true };                  // [CountOnAll] the user, 11-11: "Add the Splat UI to all the different frames showing off how many
                                              // items these things have": the green count splat on every card (skins, titles: x1) | false = stacks only (first D5)
  FI.ARROWS = { hideOnOnePage: true };        // [PagerArrows = "Auto"] ★ D9: with one page only "1/1" shows; the arrows pop in when page 2 opens

  // ---------- the Figma shapes (SVG exports; ox / oy = the shape's corner inside the SVG) ----------
  const SHAPES = {
    box: { w: 635.52, h: 308.16, vw: 659, vh: 332, ox: 11.52, oy: 7.68, d: "M11.52 7.67969H647.04L616.32 38.3997L647.04 17.2797V209.28L637.44 218.88L647.04 229.44V306.24L616.32 285.12L647.04 315.84H11.52L42.24 285.12L11.52 306.24V118.08L21.12 106.56L11.52 95.9997V17.2797L42.24 38.3997L11.52 7.67969Z" },
    b159: { w: 159, h: 50, vw: 171, vh: 62, ox: 6, oy: 2, d: "M6.65839 2L18.1667 2.99308L29.675 2.17691L41.1834 2.2734L52.6917 3.03329L64.2 2.59907L75.7083 3.4836L87.2212 2.90865L98.7295 2.92473L110.238 3.0936L121.746 3.05741L133.254 2.61113L144.763 2.977L156.271 3.08958L163.94 2.78803L164.869 13.0486L164.567 23.3091L164.089 33.5696L165 43.8342L163.798 51.0753L152.289 51.0954L140.781 51.7025L129.273 51.7708L117.764 51.5014L106.251 52L94.7431 51.3929L83.2347 51.8673L71.7264 50.6652L60.2181 51.0471L48.7098 50.5807L37.2014 50.8662L25.6886 50.9265L14.1803 50.9345L7.45207 51.3326L7.05072 41.0721L6.77113 30.8075L6.92896 20.547L6 10.2864L6.65839 2Z" },
    b75: { w: 75, h: 50, vw: 87, vh: 62, ox: 6, oy: 2, d: "M6.31056 2L11.739 2.99308L17.1675 2.17691L22.5959 2.2734L28.0244 3.03329L33.4528 2.59907L38.8813 3.4836L44.3119 2.90865L49.7403 2.92473L55.1688 3.0936L60.5972 3.05741L66.0257 2.61113L71.4541 2.977L76.8826 3.08958L80.5001 2.78803L80.9383 13.0486L80.7958 23.3091L80.5703 33.5696L81 43.8342L80.4328 51.0753L75.0043 51.0954L69.5759 51.7025L64.1474 51.7708L58.719 51.5014L53.2884 52L47.8599 51.3929L42.4315 51.8673L37.003 50.6652L31.5746 51.0471L26.1461 50.5807L20.7177 50.8662L15.2871 50.9265L9.85863 50.9345L6.68494 51.3326L6.49562 41.0721L6.36374 30.8075L6.43819 20.547L6 10.2864L6.31056 2Z" },
    back: { w: 265.29, h: 83.47, vw: 266, vh: 84, ox: 0, oy: 0, d: "M1.09854 0L20.3004 1.65793L39.5022 0.29534L58.7041 0.456435L77.9059 1.72506L97.1078 1.00013L116.31 2.47683L135.519 1.51698L154.721 1.54382L173.923 1.82574L193.125 1.76533L212.326 1.02027L231.528 1.63108L250.73 1.81903L263.526 1.31561L265.076 18.4454L264.572 35.5751L263.775 52.7048L265.294 69.8413L263.288 81.9301L244.086 81.9637L224.884 82.9772L205.682 83.0913L186.481 82.6416L167.271 83.4739L148.069 82.4604L128.868 83.2524L109.666 81.2455L90.4639 81.8831L71.262 81.1045L52.0602 81.5811L32.8508 81.6818L13.649 81.6952L2.4228 82.3597L1.75315 65.23L1.28664 48.0935L1.54999 30.9638L0 13.834L1.09854 0Z" },
    // the Pager's Page Count pill (1972:100) and an Empty Slot (1987:38): the card well
    pill: { w: 186.944, h: 76.162, vw: 187, vh: 77, ox: 0, oy: 0, d: "M0 0H186.944L177.018 38.9274L186.944 76.1624H0L10.3858 38.0812L0 0Z" },
    well: { w: 194.4, h: 241.2, vw: 195, vh: 242, ox: 0, oy: 0, d: "M0 0H187.2L190.8 2.90149L194.4 5.80299V241.2H7.2L3.6 238.299L0 235.373V0Z" },
  };
  const maskURL = (S) => `url("data:image/svg+xml;utf8,${encodeURIComponent(`<svg xmlns='http://www.w3.org/2000/svg' width='${S.vw}' height='${S.vh}' viewBox='0 0 ${S.vw} ${S.vh}'><path d='${S.d}' fill='white'/></svg>`)}")`;

  // ---------- geometry ----------
  // BOARD = the Figma frame in px from its Base Color corner. Card insides are in card px (the 194.4 x 241.2 plate at k = 1);
  // pop-up insides are in Box px (its 635.52 x 308.16 Box at k = 1).
  const CW = 194.4, CH = 241.2;
  const BOARD = {
    board: true, kind: "pc", k: 1, cols: 5, rows: 3, per: 15,
    slot: (j) => [439.4 + 211.68 * (j % 5), 148 + 274.32 * Math.floor(j / 5)],
    // the page strip: page p sits p x 1200 px to the right (a card pitch of 211.68 would put the next page's count splats on
    // this page's last column); cards fade in the band's edges (centre x 360 -> 470 and 1450 -> 1560), so they never show
    // outside the grid and nothing has to be clipped hard
    pitch: 1200, fade: [360, 470, 1450, 1560],
    nameFs: 14.832, subFs: 10.872, cntFs: 21.6, showSub: true, nameLines: 1,
    pager: { x: 785, y: 972, k: 1 },
    pop: { x: 656, y: 395, k: 1 },
    cur: {
      coin: { hold: [1439.6, 34.3, 192.4, 42.9], plus: [1593.3, 38.2, 34.7, 34.7], num: [1463.4, 34.3, 121.9, 42.8, 30], icon: [1414, 31, 49.5, 49.5, "icon_coin.png"] },
      gem: { hold: [1670.7, 33.1, 193.3, 43.1], plus: [1823.2, 36.9, 34.4, 34.4], num: [1705.2, 36.1, 101, 36, 30], icon: [1640, 24, 61, 61, "icon_gem.png"] },
    },
    back: { box: [17, 970, 265.29, 83.47], fs: 40 },
    topbar: [0, 0, 240, 64],
    empty: { x: 606, y: 424, w: 754, s: 1 },   // your Empty (state), centred at x 983 as you placed it
  };
  // touch layouts (PLAN.md §6): phone 1097 x 507 shown x1.75 (844 x 390 pt: 1 px = 0.77 pt), one row of 5 per page;
  // tablet 1067 x 800 (~ iPad, 1 px = 0.96 pt), 5 x 2 per page. Names >= 14 pt (two lines allowed), no subtitle, taps >= 44 pt.
  function touchGeom(W, H, kind) {
    const ph = kind === "phone", u = ph ? 1 : 1.3;
    const cs = (ph ? 36 : 44) / 43, curH = ph ? 36 : 44, gemR = W - 10 * u, gemL = gemR - 180 * cs, coinR = gemL - 30 * u, coinL = coinR - 236 * cs, cy0 = ph ? 8 : 12;
    const cur = {
      coin: { hold: [coinL + 24 * cs, cy0, 212 * cs, curH], plus: [coinR - 40 * cs, cy0 + 4 * cs, 35 * cs, 35 * cs], num: [coinL + 50 * cs, cy0, 236 * cs - 96 * cs, curH, 26 * cs], icon: [coinL, cy0 - 2 * cs, 50 * cs, 50 * cs, "icon_coin.png"] },
      gem: { hold: [gemL + 26 * cs, cy0, 154 * cs, curH], plus: [gemR - 40 * cs, cy0 + 4 * cs, 35 * cs, 35 * cs], num: [gemL + 50 * cs, cy0, 180 * cs - 96 * cs, curH, 26 * cs], icon: [gemL - 12 * cs, cy0 - 10 * cs, 61 * cs, 61 * cs, "icon_gem.png"] },
    };
    if (ph) {
      const k = 0.95, px = 211.68 * k, x0 = (W - (CW * k + 4 * px)) / 2, y0 = 96;
      return { board: false, kind, u, k, cols: 5, rows: 1, per: 5, slot: (j) => [x0 + px * (j % 5), y0],
        pitch: 1160, fade: [-60, 30, W - 30, W + 60],
        nameFs: 18.4, subFs: 0, cntFs: 20.5, showSub: false, nameLines: 2,
        pager: { x: (W - 350 * 0.78) / 2, y: y0 + CH * k + 26, k: 0.78 },
        pop: { k: 1.14, x: (W - 635.52 * 1.14) / 2, y: 110 }, cur, back: { box: [14, H - 70, 176, 58], fs: 27.7 }, topbar: [0, 0, 192, 51.2],
        empty: { x: (W - 754 * 0.8) / 2, y: 150, w: 754, s: 0.8 } };
    }
    const k = 0.9, px = 211.68 * k, py = 274.32 * k, x0 = (W - (CW * k + 4 * px)) / 2, y0 = 112;
    return { board: false, kind, u, k, cols: 5, rows: 2, per: 10, slot: (j) => [x0 + px * (j % 5), y0 + py * Math.floor(j / 5)],
      pitch: 1100, fade: [-50, 40, W - 40, W + 50],
      nameFs: 15.4, subFs: 0, cntFs: 19.4, showSub: false, nameLines: 2,
      pager: { x: (W - 350 * 0.85) / 2, y: y0 + py + CH * k + 34, k: 0.85 },
      pop: { k: 1.1, x: (W - 635.52 * 1.1) / 2, y: (H - 308.16 * 1.1) / 2 + 6 }, cur, back: { box: [14 * u, H - 70 * u, 176 * u, 58 * u], fs: 27.7 * u }, topbar: [0, 0, 216, 57.6],
      empty: { x: (W - 754) / 2, y: 250, w: 754, s: 1 } };
  }
  FI.touchGeom = touchGeom;
  FI.BOARD = BOARD;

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
  const sstep = (x) => { x = K.clamp(x); return x * x * (3 - 2 * x); };
  const mod = (a, n) => ((a % n) + n) % n;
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
  // the bold halftone (25 %, white) at the top-right of a shape, clipped by it: your Buy Texture on the selected buttons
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

  // one animated thing: alpha, offset, scale, turn, hover / press / pop; o.mul() multiplies its alpha (the page edge fade)
  function node(el, o = {}) {
    const n = { el, a: K.val(o.a != null ? o.a : 1), dx: K.val(0), dy: K.val(0), s: K.val(1), rot: o.rot || K.val(0), hov: K.val(0), press: K.val(0), pop: K.val(0), dim: K.val(0), popK: o.popK || 0.08, grow: o.grow != null ? o.grow : 0.05, sx: K.val(1), pk: o.pk || 0.06 };
    if (o.origin) el.style.transformOrigin = o.origin;
    K.onRender(() => {
      const sc = n.s.v * (1 + n.grow * n.hov.v - n.pk * n.press.v + n.popK * bump(n.pop.v));
      const op = n.a.v * (1 - 0.45 * n.dim.v) * (o.mul ? o.mul() : 1);
      el.style.opacity = op; el.style.visibility = op < 0.003 ? "hidden" : "visible";
      el.style.transform = `translate(${n.dx.v}px, ${n.dy.v}px) rotate(${-n.rot.v}deg) scale(${sc * n.sx.v}, ${sc})`;
    });
    n.tap = () => { n.press.to(1, 60, "inQuad"); n.press.to(0, 140, "outBack", 60); };
    n.popIt = (ms = 220) => { n.pop.set(0); n.pop.to(1, ms, "outQuad"); };
    return n;
  }

  // ---------- ink: the game's InkSplat language (reference/ui_motion/PLAN.md §2.2), as FinalSettings, Missions, Shop, Inventory ----------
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
    const live = (fn) => (...a) => { if (INK.on) fn(...a); };
    const centre = (t) => { const b = box(t); return [b.x + b.w / 2, b.y + b.h / 2, Math.max(b.w, b.h) / 2]; };
    return {
      top, box, centre, setFade: (fn) => (fadeAll = fn),
      spray: live((x, y, r, n, color = INK.green, delay = 0) => drops(x, y, r, n, color, { delay })),
    };
  }
  // a splat that lands (the kit's Stamp, at the ink's quarter pace) and stays, then dries when told: the count splats, the X,
  // the selected states' splats (click only), BACK's and the pager arrows' click splats
  function stayingSplat(el, deg, a0 = 0) {
    const S = { el, deg, a: K.val(a0), dry: K.val(0), t0: -1e9, sign: 1, k: 0, bumpV: K.val(0) };
    K.onRender((t) => { const u = (t - S.t0) / INK.TS, sc = INK.on && u >= 0 ? FI.landS(u, "Stamp") : 1, rot = INK.on && u >= 0 ? landTurn(u, "Stamp", S.sign) : 0;
      el.style.transform = `rotate(${-deg + rot}deg) scale(${sc * (1 - 0.15 * S.dry.v) * (1 + 0.15 * bump(S.bumpV.v))})`; el.style.opacity = S.a.v * (1 - S.dry.v); });
    S.land = (fx, drops = 3, color) => { if (color) el.style.background = color; S.k += 1; S.t0 = K.t; S.sign = rnd() < 0.5 ? -1 : 1; S.a.set(1); S.dry.set(0);
      if (drops && fx) { const c = fx.box(el); fx.spray(c.x + c.w / 2, c.y + c.h / 2, Math.max(c.w, c.h) * 0.32, drops, color || el.style.background || INK.green); } return S.k; };
    S.show = () => { S.t0 = -1e9; S.a.set(1); S.dry.set(0); };
    S.dryOut = (ms = 200) => S.dry.to(1, ms, "inQuad");
    S.click = (fx, color, drops = 6, hold = 350) => { const k = S.land(fx, drops, color); K.after(hold, () => { if (S.k === k) S.dryOut(200); }); };
    S.bump = () => { S.bumpV.set(0); S.bumpV.to(1, 200, "outQuad"); };
    return S;
  }
  // a splat picture from the InkSplat kit at known parent-local coordinates (the pop-up's landing ink rides the pop-up's grow)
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

  // ---------- a pop-up button: your flat Buy and its SelectedBuy (turned 2°, the halftone, your splat on its left end), the
  // WAIT state (today's spinner while the server answers) and a dark "done" state (EQUIPPED) ----------
  function popBtn(parent, kind, label, fill, k, spl, color, doneFill = C.owned) {
    const w = (kind === "b159" ? 159 : 75) * k, ht = 50 * k;
    const g = div(parent, "fi-abs", 0, 229.48 * k, w, ht);
    const art = shape(g, kind, 0, 0, w, ht, fill, [4, 6, "rgba(0,0,0,.35)"]);
    const tex = halftone(g, kind, w, ht, 55.39 * k, 69.9 * k);
    const se = splatEl(g, spl[0] * k, spl[1] * k, spl[2] * k, spl[3] * k, spl[4], color);
    g.insertBefore(se, art);   // your drawn splats sit behind the button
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
      lA.style.color = lB.style.color = K.mix("#ffffff", "#bdbdbd", dark.v);
      spin.style.opacity = wait.v; spin.style.transform = `rotate(${t * 540}deg)`;
      art.setFill(K.mix(fill, doneFill, dark.v));
      g.style.left = px.v + "px";
    });
    const n = node(g, { origin: "50% 50%", rot: rotV });
    Object.assign(n, { kind, w, h: ht, sp, selV, wait, roll, px, dark, color, label, isSel: false, on: false, shown: true });
    n.select = (on) => {
      if (n.on) on = true;   // CONTENTS stays selected while its list shows
      if (n.dark.b > 0.5) on = false;   // EQUIPPED is a state, not a button
      if (on === n.isSel) return; n.isSel = on;
      n.selV.to(on ? 1 : 0, on ? 140 : 100, on ? "outBack" : "outQuad"); n.hov.to(on ? 1 : 0, 100, "outQuad");
      if (FI.SELECT.mode === "hover") { if (on) sp.land(null, 0, color); else sp.dryOut(200); }
    };
    n.setLabel = (s, now) => { n.label = s; if (now) { lA.textContent = s; lB.textContent = ""; roll.set(0); return; } lB.textContent = s; roll.set(0); roll.to(1, 180, "outCubic"); K.after(200, () => { lA.textContent = s; roll.set(0); }); };
    return n;
  }

  // the row of pop-up buttons: CONTENTS then the amounts, centred on your row's centre (Box x 304), your gaps (64, 24);
  // skins / titles: INSPECT (or PREVIEW) then EQUIP, both 159 wide, 64 apart
  function rowLayout(k, amounts, lead = true) {
    const n = amounts.length;
    if (!lead) {   // a crate since 11-11 (CONTENTS removed at your request): only the amounts, centred on Box x 304
      const total = n ? n * 75 + (n - 1) * 24 : 0, x0 = 304 - total / 2, xs = { contents: (x0 - 223) * k };
      amounts.forEach((a, j) => (xs["b" + j] = (x0 + j * 99) * k));
      return xs;
    }
    const total = 159 + (n ? 64 + n * 75 + (n - 1) * 24 : 0), x0 = 304 - total / 2;
    const xs = { contents: x0 * k };
    amounts.forEach((a, j) => (xs["b" + j] = (x0 + 159 + 64 + j * 99) * k));
    return xs;
  }
  const rowLayout2 = (k) => ({ contents: (304 - 191) * k, equip: (304 - 191 + 223) * k });

  // ---------- the crate pop-up (your CrateOpening group): Box, the red X, title, picture, owned count, CONTENTS / x1 / x5 / x10,
  // the contents list (a stand-in in the same style), and for skins / titles INSPECT + EQUIP (a stand-in, ★ D17) ----------
  function buildPop(root, G) {
    const P = G.pop, k = P.k, W0 = 635.52 * k, H0 = 308.16 * k;
    const g = div(root, "fi-abs", P.x, P.y, W0, H0);
    const box = shape(g, "box", 0, 0, W0, H0, C.box, [3.84, 11.52, "rgba(0,0,0,.35)"]);
    const titleG = div(g, "fi-abs", 0, 0); const title = txt(titleG, "Koi Crate", [77.5 * k, 15 * k, 480 * k, 48 * k], 40 * k, "#fff", "c");
    const artL = div(g, "fi-abs", 0, 0, W0, H0);
    const artG = div(artL, "fi-abs", 253 * k, 73 * k, 147.84 * k, 144.96 * k); const artImg = img(artG, "crate_koi.png", 0, 0, 147.84 * k, 144.96 * k);
    artImg.classList.add("contain");
    const titleArt = div(artG, "fi-title", -70 * k, 0, 288 * k, 96 * k); titleArt.style.display = "none";
    const cntG = div(artL, "fi-abs", 167.5 * k, 170 * k, 320 * k, 42 * k); const cnt = txt(cntG, "x1", [0, 0, 320 * k, 42 * k], 35 * k, C.sub, "c");
    const listL = div(g, "fi-abs", 0, 0, W0, H0);
    const artA = K.val(1), listA = K.val(0);
    K.onRender(() => { artL.style.opacity = artA.v; listL.style.opacity = listA.v; });
    const rows = STACKS[1].odds.map(([rk, pct], j) => {
      const R = RANK[rk], hR = 26 * k, rg = div(listL, "fi-abs", 44 * k, (72 + j * 29.5) * k, 548 * k, hR);
      const bar = div(rg, "fi-abs", 0, 2 * k, 7 * k, hR - 4 * k); bar.style.background = R.face; bar.style.borderRadius = 3 * k + "px";
      txt(rg, R.label, [18 * k, 0, 150 * k, hR], 20 * k, R.face);
      const sk = txt(rg, "", [172 * k, 1 * k, 190 * k, hR], 16 * k, C.sub);
      const tr = div(rg, "fi-track", 362 * k, 8 * k, 118 * k, 10 * k);
      const fill = div(tr, "fi-fill", 0, 0, 118 * k, 10 * k); fill.style.background = R.face; fill.style.right = "auto";
      const pc = txt(rg, "", [486 * k, 0, 62 * k, hR], 20 * k, "#fff", "r");
      const rn = node(rg); const fv = K.val(0);
      K.onRender(() => { fill.style.transform = `scaleX(${fv.v * rn.share})`; });
      rn.setOdds = (o, max) => { const [, p2, s2, ow] = o; sk.textContent = `${s2} skin${s2 > 1 ? "s" : ""} · ${ow} owned`; pc.textContent = p2 + "%"; rn.share = p2 / max; };
      rn.share = pct / 35;
      return Object.assign(rn, { fv });
    });
    rows.fill = (odds) => { const max = Math.max(...odds.map((o) => o[1])); odds.forEach((o, j) => rows[j].setOdds(o, max)); };
    rows.fill(STACKS[1].odds);
    // the buttons, with your drawn selected-state splats: CONTENTS's (60 x 57, 31°) and x1's (81 x 80, 32.5°)
    const btns = {
      contents: popBtn(g, "b159", "CONTENTS", C.contents, k, [-5.3, 30.9, 60.31, 57.18, 31], C.contents),
      b0: popBtn(g, "b75", "x1", C.buy, k, [-8.7, 28, 81.33, 79.73, 32.5], C.buy),
      b1: popBtn(g, "b75", "x5", C.buy, k, [-8.7, 28, 81.33, 79.73, 32.5], C.buy),
      b2: popBtn(g, "b75", "x10", C.buy, k, [-8.7, 28, 81.33, 79.73, 32.5], C.buy),
      equip: popBtn(g, "b159", "EQUIP", C.buy, k, [-5.3, 30.9, 60.31, 57.18, 31], C.buy, C.equipped),
    };
    // a consumable's description, where CONTENTS is (your hidden "Description (consumable state)")
    const descG = div(g, "fi-abs", 56 * k, 229.48 * k, 159 * k, 50 * k);
    shape(descG, "b159", 0, 0, 159 * k, 50 * k, "#2e2e2e", null);
    const d1 = txt(descG, "", [0, 6 * k, 159 * k, 19 * k], 16 * k, C.sub, "c"), d2 = txt(descG, "", [0, 25 * k, 159 * k, 19 * k], 16 * k, C.sub, "c");
    const descN = node(descG, { origin: "50% 50%" }); descN.a.set(0);
    K.onRender(() => { descG.style.left = btns.contents.px.v + "px"; });
    descN.setText = (a, b) => { d1.textContent = a; d2.textContent = b; };
    // the red X (your Splat Bottom Right with its X, on the Box's top-right corner)
    const xg = div(g, "fi-abs", 637.3 * k - 60 * k, -0.6 * k - 60 * k, 120 * k, 120 * k);
    const xs = splatEl(xg, 60 * k, 60 * k, 117.68 * k, 115.36 * k, 10.41, C.x);
    const xSpl = stayingSplat(xs, 10.41, 1);
    txt(xg, "X", [0, 0, 120 * k, 120 * k], 35 * k, "#fff", "c");
    const xN = node(xg, { origin: "50% 50%" });
    const n = node(g, { origin: "50% 50%" });
    Object.assign(n, { g, box, title, titleN: node(titleG), artL, artG, artN: node(artG, { origin: "50% 50%" }), artImg, titleArt, cnt, cntN: node(cntG, { origin: "50% 50%", popK: 0.12 }),
      listL, rows, xN, xSpl, btns, descN, W0, H0, k, P, artA, listA, open: false, card: -1, list: false, mode: "crate" });
    return n;
  }

  // a title's nameplate (stand-in for the live Titles look: its colours on two lines)
  function titlePlate(el, T, fs) {
    el.innerHTML = `<span>${T.name.toUpperCase()}</span>`; const s = el.firstChild.style;
    el.style.fontSize = fs + "px"; s.backgroundImage = T.fill;
    const o = (fs * 0.045).toFixed(2), d = (fs * 0.09).toFixed(2);   // a dark outline + under-shadow in the title's own colour
    el.style.filter = `drop-shadow(${o}px 0 0 ${T.stroke}) drop-shadow(-${o}px 0 0 ${T.stroke}) drop-shadow(0 ${o}px 0 ${T.stroke}) drop-shadow(0 -${o}px 0 ${T.stroke}) drop-shadow(0 ${d}px 0 ${T.stroke})`;
  }

  // ---------- the screen ----------
  // opts: { mode: pc|console|ultrawide|phone|tablet, W, H, closed, hidden, safeScale, frame (999,999 on the bars), coins, gems,
  //         items (an item list) | profile ("big" | "small" | "frame") | counts (the default list's counts), page, popup (item index), empty }
  FI.build = (parent, opts = {}) => {
    const mode = opts.mode || "pc", W = opts.W || 1920, H = opts.H || 1080, touch = mode === "phone" || mode === "tablet";
    const G = touch ? touchGeom(W, H, mode) : BOARD, k = G.k, cw = CW * k, ch = CH * k;
    const frame = !!opts.frame;
    let list = opts.items ? opts.items.map((x) => mk(x)) : opts.profile ? FI.PROFILE[opts.profile]() : FI.PROFILE.big();
    if (opts.counts) opts.counts.forEach((c, i) => { if (list[i]) list[i].count = c; });
    if (opts.empty) list = [];
    const scr = div(parent, "fi-screen", 0, 0, W, H);
    const bgImg = img(scr, "bg_inv.jpg", 0, 0, W, H); bgImg.style.objectFit = "cover";   // Base Color #FF5C5C + Pattern
    let root, bs = 1, bx = 0, by = 0, ext = 0;
    if (G.board) {
      bs = Math.min(W / 1920, H / 1080) * (opts.safeScale || 1);
      bx = (W - 1920 * bs) / 2; by = (H - 1080 * bs) / 2; ext = bx / bs;
      root = div(scr, "fi-board", 0, 0, 1920, 1080);
      root.style.transform = `translate(${bx}px, ${by}px) scale(${bs})`;
    } else { root = div(scr, "fi-abs", 0, 0, W, H); root.style.transformOrigin = "50% 50%"; }
    const ui = { mode, G, scr, root, W, H, bs, touch };
    const RW = G.board ? 1920 : W, RH = G.board ? 1080 : H;
    const fx = makeFx(root, RW, RH); ui.fx = fx;
    const A = (ui.A = { all: K.val(1), allS: K.val(1), bg: K.val(1), pager: K.val(1) });
    fx.setFade(() => A.all.v);
    // edge pins (11-04 D16): on 21:9 BACK + the top bar stick left, the coins / gems right; the grid and the pager stay centred
    const pinL = opts.safeScale ? 0 : -ext, pinR = opts.safeScale ? 0 : ext;
    const layer = (p, x = 0) => div(p, "fi-abs", x, 0);
    const wellL = layer(root), gridL = layer(root), leftL = layer(root, pinL), rightL = layer(root, pinR), pagerL = layer(root);
    const tb = G.topbar; img(touch ? root : leftL, "topbar.png", tb[0], tb[1], tb[2], tb[3]);   // Roblox draws its own top bar here

    // ---------- the page strip (★ D10): page p sits at rel(p) x pitch; rel wraps when there are 2+ pages (★ D11) ----------
    const pos = K.val(opts.page || 0), drag = K.val(0);
    let target = opts.page || 0;
    const cards = [];
    const live = () => cards.filter((c) => c.alive);
    const nPages = () => Math.max(1, Math.ceil(live().length / G.per));
    let pagesShown = 1;                 // what the pager says (rolls when it changes)
    const relOf = (p) => { let r = p - (pos.v - drag.v / G.pitch); const n = nPages(); if (n > 1) { r = mod(r, n); if (r >= n / 2) r -= n; } return r; };
    const fadeX = (cx) => { const [L0, L1, R1, R0] = G.fade; if (cx <= L0 || cx >= R0) return 0; if (cx < L1) return sstep((cx - L0) / (L1 - L0)); if (cx > R1) return sstep((R0 - cx) / (R0 - R1)); return 1; };
    const curPage = () => mod(Math.round(target), nPages());
    ui.page = () => curPage(); ui.pages = () => nPages();

    // ---------- the wells: your "Empty Slots" silhouette (black 16 %) under every slot of every page ----------
    const wells = [];
    const ensureWells = (n) => {
      for (let p = 0; p < n; p++) {
        if (wells[p]) continue;
        wells[p] = [];
        for (let j = 0; j < G.per; j++) {
          const [sx, sy] = G.slot(j), e = shape(wellL, "well", sx, sy, cw, ch, "#000", null);
          const w = { e, p, j }; wells[p].push(w);
          K.onRender(() => { const x = relOf(p) * G.pitch + sx; e.style.left = x + "px"; const f = p < pagesShown || p < nPages() ? fadeX(x + cw / 2) : 0; e.style.opacity = 0.16 * f; e.style.visibility = f > 0.003 ? "visible" : "hidden"; });
        }
      }
    };

    // ---------- a card: your rarity card (plate + face + Shade + sunburst / checker / corner accent / sparkles, exported),
    // your Selected look (the slanted card with the white outline) on top, the item, name, subtitle, the green count splat ----------
    function buildCard(it) {
      const R = RANK[it.rar], el = div(gridL, "fi-abs", 0, 0, cw, ch);
      img(el, "inv/card_" + R.name + ".png", -20 * k, -20 * k, 240 * k, 290 * k);
      const selImg = img(el, "inv/sel_" + R.name + ".png", -20 * k, -20 * k, 240 * k, 290 * k); selImg.style.opacity = 0;
      selImg.style.transformOrigin = `${117.2 * k}px ${140.6 * k}px`;   // the card's centre (the picture has a 20 px margin)
      // the shine band (CardShine, live 11-08): Legendary cards loop it; a new card plays it once (★ D16)
      const sh = div(el, "fi-shine", 5.3 * k, 5.3 * k, 183.8 * k, 230.6 * k); sh.style.clipPath = "polygon(0 0, 96.3% 0, 100% 2.4%, 100% 100%, 3.7% 100%, 0 97.6%)";
      const band = h("div", "", sh); band.style.width = 0.22 * 183.8 * k + "px"; band.style.left = "-200px";
      let artG;
      if (it.kind === "skin") { artG = div(el, "fi-abs", 10 * k, 72 * k, 174.4 * k, 100 * k); const im = img(artG, it.art, 0, 0, 174.4 * k, 100 * k); im.classList.add("contain"); }
      else if (it.kind === "title") { artG = div(el, "fi-title", 8 * k, 70 * k, 178.4 * k, 104 * k); titlePlate(artG, it, 31 * k); }
      else { artG = div(el, "fi-abs", 43.9 * k, 69.1 * k, 106.4 * k, 104.4 * k); const im = img(artG, it.art, 0, 0, 106.4 * k, 104.4 * k); im.classList.add("contain"); }
      // name + subtitle: centred on the card (Figma: Name at y 182.2, Subtitle at y 200.2, auto width)
      const two = G.nameLines > 1, nfs = G.nameFs * (G.board ? k : 1);
      let nfit = nfs; const maxW = 176 * k;
      if (!two) { const tw = textW(it.name, nfs); if (tw > maxW) nfit = nfs * maxW / tw; }   // the build: TextScaled within the box
      const name = txt(el, it.name, [9 * k, (two ? 176 : 182.2) * k, 176.4 * k, two ? nfs * 2.1 : 18 * k], nfit, "#fff", two ? "c wrap" : "c");
      if (two) { const tw = textW(it.name, nfs); if (tw <= maxW) name.style.alignItems = "center"; }
      const subColor = it.equipped ? C.green : C.sub;
      const sub = txt(el, it.equipped ? "Equipped" : it.sub, [9 * k, 200.2 * k, 176.4 * k, 13 * k], G.subFs * (G.board ? k : 1), subColor, "c");
      if (!G.showSub) sub.style.display = "none";
      // the count (your "Count Splat" + "x7"): on every card since 11-11 (FI.COUNTS.all; skins and titles read x1), only on stacks
      // before that (the first D5); it lands like a stamp on open, rolls when the count changes
      let cnt = null, cN = null, cA = null, cB = null;
      if (FI.COUNTS.all || it.kind === "crate" || it.kind === "use") {
        const cs = splatEl(el, 2.9 * k, 2.9 * k, 72 * k, 72 * k, 10.41, C.green);
        cnt = stayingSplat(cs, 10.41, 1);
        const cg = div(el, "fi-abs", 2.9 * k - 40 * k, 2.9 * k - 16 * k, 80 * k, 32 * k);
        cA = txt(cg, "x" + it.count, [0, 0, 80 * k, 32 * k], G.cntFs * (G.board ? k : 1), "#fff", "c"); cB = txt(cg, "", [0, 0, 80 * k, 32 * k], G.cntFs * (G.board ? k : 1), "#fff", "c"); cB.style.opacity = 0;
        cN = node(cg, { origin: "50% 50%", popK: 0.15 });
      }
      const n = node(el, { origin: "50% 50%", grow: 0.04, pk: 0.04, mul: () => fadeX(cardX(n) + cw / 2) });
      const lx = K.val(0), ly = K.val(0), lift = K.val(0), sel = K.val(0), roll = K.val(0), selS = K.val(1);
      Object.assign(n, { it, R, lx, ly, pg: 0, slot: 0, lift, sel, cnt, cN, count: it.count, name, sub, art: artG, w: cw, h: ch, k, alive: true, isNew: !!it.isNew, shineAt: -1e9, shinePhase: rnd() * 2 });
      K.onRender((t) => {
        el.style.left = cardX(n) + "px"; el.style.top = ly.v + "px";
        artG.style.transform = `translateY(${-8 * k * lift.v}px)`;
        selImg.style.opacity = sel.v; selImg.style.transform = `scale(${selS.v})`;
        if (cA) { const r = roll.v, hh = 18 * k; cA.style.opacity = 1 - r; cA.style.transform = `translateY(${-r * hh}px)`; cB.style.opacity = r; cB.style.transform = `translateY(${(1 - r) * hh}px)`; }
        // the shine: one pass of 0.8 s (linear), 20° band, 0.9 white; Legendary repeats it every 2 s
        let p = -1; const once = t - n.shineAt;
        if (once >= 0 && once < 0.8) p = once / 0.8;
        else if (SHINE.legendary && it.rar === 4) { const ph = mod(t + n.shinePhase, 2); if (ph < 0.8) p = ph / 0.8; }
        band.style.left = p < 0 ? "-200px" : (-0.45 + 1.6 * p) * 183.8 * k + "px";
      });
      n.setCount = (c) => { n.count = c; if (!cA) return; cB.textContent = "x" + c; roll.set(0); roll.to(1, 180, "outCubic"); cnt.bump(); K.after(200, () => { cA.textContent = "x" + c; roll.set(0); }); };
      n.setSub = (s, color) => { sub.textContent = s; sub.style.color = color || C.sub; };
      n.shine = () => { n.shineAt = K.t; n.isNew = false; };
      // M2b your Selected outline pops up over the card (the user, 11-11): UIScale 0.85 -> 1, 0.22 s Back Out (Roblox's overshoot), fading
      // in over 0.08 s; it leaves with a 0.10 s fade and UIScale 0.95. FI.SELPOP.on = false brings back the 0.10 s cross-fade
      n.selOn = () => { if (n.sel.b > 0.5) return; if (FI.SELPOP.on) { selS.set(0.85); selS.to(1, 220, robloxBackOut); sel.set(0); sel.to(1, 80, "outQuad"); } else sel.to(1, 100, "outQuad"); };
      n.selOff = () => { if (n.sel.b < 0.5) return; sel.to(0, 100, "outQuad"); if (FI.SELPOP.on) selS.to(0.95, 100, "inQuad"); };
      return n;
    }
    const cardX = (n) => relOf(n.pg) * G.pitch + n.lx.v;
    // put a card at slot s (page floor(s / per), place s % per), now or with a tween; crossing pages, its position is first
    // re-expressed on the new page (one pitch over), so it slides in from the strip's edge
    const placeAt = (cd, s) => { const p = Math.floor(s / G.per), [x, y] = G.slot(s % G.per); cd.slot = s; cd.pg = p; cd.lx.set(x); cd.ly.set(y); };
    const moveTo = (cd, s, ms, delay) => {
      const p = Math.floor(s / G.per), [x, y] = G.slot(s % G.per);
      if (p !== cd.pg) { cd.lx.set(cd.lx.v + (cd.pg - p) * G.pitch); cd.pg = p; }
      cd.slot = s; cd.lx.to(x, ms, "outCubic", delay); cd.ly.to(y, ms, "outCubic", delay);
    };
    list.forEach((it) => { const cd = buildCard(it); cards.push(cd); });
    live().forEach((cd, s) => placeAt(cd, s));
    pagesShown = nPages(); ensureWells(pagesShown);
    ui.cards = cards;

    // the empty state (your hidden "Empty (state)"): one line + SHOP. ★ D21 copy (11-11); its "Nothing here yet" title was removed at
    // your request (11-11), so the line and the button moved up 33.75 px to stay centred where the group was
    let emptyN = null;
    if (opts.empty) {
      const E = G.empty, s = E.s, eg = div(gridL, "fi-abs", E.x, E.y, E.w * s, 190 * s);
      const l1 = txt(eg, "Open crates and play Missions to fill it", [0, 33.75 * s, E.w * s, 29 * s], 24 * s, "#ffe3e3", "c"); l1.style.textShadow = "0 3px 0 rgba(0,0,0,.2)";
      const bw = 198.8 * s, bh = 62.5 * s, sb = div(eg, "fi-abs", E.w * s / 2 - bw / 2, 86.25 * s, bw, bh);
      shape(sb, "b159", 0, 0, bw, bh, C.buy, [4, 6, "rgba(0,0,0,.35)"]); txt(sb, "SHOP", [0, 0, bw, bh], 31 * s, "#fff", "c");
      emptyN = node(eg);
    }

    // ---------- the pager (your Pager 1972:98, drawn at 35 %): ‹ (the ">" turned 180°), the Page Count pill, › ----------
    const PG = G.pager, pk = PG.k;
    const pagerG = div(pagerL, "fi-abs", PG.x, PG.y, 350 * pk, 76.16 * pk);
    const pagerN = node(pagerG, { origin: "50% 50%" });
    const arrowsV = K.val(1);
    const mkArrow = (x, flip) => {
      const g = div(pagerG, "fi-abs", x * pk, 0, 75 * pk, 76 * pk);
      const se = splatEl(g, 37.5 * pk, 38 * pk, 108 * pk, 108 * pk, flip ? -14 : 14, C.pager);
      const spl = stayingSplat(se, flip ? -14 : 14, 0);
      const bx2 = div(g, "fi-abs", 0, 0, 75 * pk, 76 * pk); bx2.style.background = C.pager;
      const lb = txt(g, ">", [0, 0, 75 * pk, 76 * pk], 40 * pk, C.pagerTxt, "c"); if (flip) lb.style.transform = "rotate(180deg)";
      const n = node(g, { origin: "50% 50%", grow: 0.06, mul: () => arrowsV.v });
      n.s.set(1);
      K.onRender(() => { const o = 0.35 + 0.65 * n.hov.v; bx2.style.opacity = o; lb.style.opacity = o; });
      return Object.assign(n, { spl, g });
    };
    const prevA = mkArrow(0, true), nextA = mkArrow(275, false);
    const pillG = div(pagerG, "fi-abs", 81.4 * pk, 0, 186.94 * pk, 76.16 * pk);
    const pillS = shape(pillG, "pill", 0, 0, 186.94 * pk, 76.16 * pk, C.pager, null);
    const clip = div(pillG, "fi-clip", 0, 0, 186.94 * pk, 76.16 * pk);
    const pA = txt(clip, "1/1", [0, 0, 186.94 * pk, 76.16 * pk], 40 * pk, C.pagerTxt, "c"), pB = txt(clip, "", [0, 0, 186.94 * pk, 76.16 * pk], 40 * pk, C.pagerTxt, "c");
    const pillN = node(pillG, { origin: "50% 50%", popK: 0.1 });
    const pRoll = K.val(0); let pDir = 1;
    K.onRender(() => { pillS.style.opacity = 0.35; const r = pRoll.v, hh = 30 * pk;
      pA.style.opacity = 0.35 * (1 - r); pA.style.transform = `translateY(${-pDir * r * hh}px)`; pB.style.opacity = 0.35 * r; pB.style.transform = `translateY(${pDir * (1 - r) * hh}px)`; });
    // the label: "page / pages" (★ D7); dir +1 rolls up (next), -1 rolls down (previous)
    const setCount = (p, n, dir = 1, now) => { const s = `${p}/${n}`; if (now) { pA.textContent = s; pB.textContent = ""; pRoll.set(0); return; }
      pDir = dir >= 0 ? 1 : -1; pB.textContent = s; pRoll.set(0); pRoll.to(1, 180, "outCubic"); K.after(200, () => { pA.textContent = s; pRoll.set(0); }); };
    // the arrows show only when there is somewhere to go (★ D9): one page = "1/1" alone; page 2 opening pops them in
    const arrowsFor = (n) => (FI.ARROWS.hideOnOnePage ? (n > 1 ? 1 : 0) : 1);
    arrowsV.set(arrowsFor(pagesShown)); setCount(curPage() + 1, pagesShown, 1, true);
    if (opts.pagerText) { pA.textContent = opts.pagerText; arrowsV.set(1); }   // the frame as drawn ("30/50", both arrows)
    const popArrows = (on, delay = 0) => {
      [prevA, nextA].forEach((a, j) => { if (on) { a.s.set(0); arrowsV.set(1); a.s.to(1, 280, "outBack", delay + 40 * j); a.pop.set(0); }
        else { a.s.to(0.6, 160, "inCubic", delay); } });
      if (!on) arrowsV.to(0, 160, "inCubic", delay);
    };
    // the page count changed (items came or went): roll it, pop the arrows in / out
    const refreshPages = (delay = 0) => {
      const n = nPages(); ensureWells(n);
      if (n === pagesShown) return;
      const was = pagesShown; pagesShown = n;
      if (target > n - 1 && !PAGE.wrap) target = n - 1;
      K.after(delay * 1000, () => { setCount(curPage() + 1, n, n > was ? 1 : -1); pillN.popIt(200);
        if (FI.ARROWS.hideOnOnePage && was === 1 && n > 1) popArrows(true, 120);
        if (FI.ARROWS.hideOnOnePage && was > 1 && n === 1) popArrows(false, 0); });
    };

    // currency (coins + gems, each with its "+"), as LobbyHUDNewPolished / Missions / Shop
    const curs = {};
    for (const [kk, Cg] of Object.entries(G.cur)) {
      const g = div(rightL, "fi-abs", 0, 0);
      div(g, "fi-holder", ...Cg.hold);
      const ic = img(g, Cg.icon[4], Cg.icon[0], Cg.icon[1], Cg.icon[2], Cg.icon[3]);
      const num = txt(g, "", [Cg.num[0], Cg.num[1], Cg.num[2], Cg.num[3]], Cg.num[4], "#fff", "c");
      const pg = div(g, "fi-abs", ...Cg.plus); img(pg, kk === "coin" ? "plus_coin.png" : "plus_gem.png", 0, 0, Cg.plus[2], Cg.plus[3]);
      const plus = node(pg, { origin: "50% 50%" });
      const v = K.val(frame ? 999999 : kk === "coin" ? (opts.coins != null ? opts.coins : D.coins) : opts.gems != null ? opts.gems : D.gems);
      const plusTxt = div(g, "fi-plus", Cg.icon[0] + Cg.icon[2] * 0.2, Cg.hold[1] + Cg.hold[3] + 6); plusTxt.style.fontSize = Cg.num[4] * 0.9 + "px"; plusTxt.style.opacity = 0;
      curs[kk] = Object.assign(node(g), { icon: ic, num, plus, v, bumpV: K.val(0), plusTxt, pt: K.val(0) });
      ic.style.transformOrigin = "50% 50%";
      K.onRender(() => { num.textContent = K.fmt(v.v); ic.style.transform = `scale(${1 + 0.18 * bump(curs[kk].bumpV.v)})`; num.style.transform = `scale(${1 + 0.08 * bump(curs[kk].bumpV.v)})`;
        const p = curs[kk].pt.v; plusTxt.style.opacity = p > 0 && p < 1 ? Math.min(1, p * 6) * (1 - Math.max(0, (p - 0.6) / 0.4)) : 0; plusTxt.style.transform = `translateY(${-22 * c3(p)}px)`; });
    }

    // BACK (your "Mechanic's Shack"), with its red click splat at the left end
    const BK = G.back.box, backG = div(leftL, "fi-abs", BK[0], BK[1], BK[2], BK[3]);
    const backSplat = stayingSplat(splatEl(backG, 0.075 * BK[3], BK[3] / 2, 1.43 * BK[3], 1.43 * BK[3], 9, C.red), 9);
    shape(backG, "back", 0, 0, BK[2], BK[3], C.red, null);
    txt(backG, "BACK", [0, 0, BK[2], BK[3]], G.back.fs, "#fff", "c");
    const back = node(backG, { origin: "50% 50%" });

    // the pop-up (above the grid; no dim, 11-04 D28)
    const dim = div(root, "fi-abs", -2000, -2000, RW + 4000, RH + 4000); dim.style.background = "#000"; dim.style.opacity = 0;
    const dimV = K.val(0);
    const pop = buildPop(root, G); ui.pop = pop;
    pop.a.set(0); pop.g.style.pointerEvents = "none"; pop.g.style.zIndex = 30; dim.style.zIndex = 29;
    let flash = [];

    // console glyphs: B on BACK, LB / RB beside the pager's arrows (★ D13), X on CONTENTS while a pop-up is open
    const glyphs = [];
    if (mode === "console") {
      const gly = (p, t, x, y, w2, h2, col, cls) => { const g2 = div(p, "fi-glyph" + (cls ? " " + cls : ""), x, y, w2, h2); g2.style.background = col; g2.style.fontSize = h2 * 0.48 + "px"; g2.textContent = t; glyphs.push(g2); return g2; };
      gly(leftL, "B", BK[0] + BK[2] + 14, BK[1] + 20, 44, 44, "#d8344e");
      const lb = gly(pagerL, "LB", PG.x - 78, PG.y + 18, 64, 40, "#3a3f4b", "bumper"), rb = gly(pagerL, "RB", PG.x + 350 * pk + 14, PG.y + 18, 64, 40, "#3a3f4b", "bumper");
      ui.bumpers = [lb, rb];
      K.onRender(() => { lb.style.opacity = rb.style.opacity = A.all.v * A.pager.v * arrowsV.v; });
    }
    const ring = div(root, "fi-ring", 0, 0, 10, 10); ring.style.opacity = 0; ring.style.zIndex = 50;
    const FR = { x: K.val(0), y: K.val(0), w: K.val(10), h: K.val(10), a: K.val(0) };
    K.onRender(() => { place(ring, FR.x.v - 8, FR.y.v - 8, FR.w.v + 16, FR.h.v + 16); ring.style.opacity = FR.a.v * A.all.v; });

    // the whole screen (close and hand-off fade everything, the ink included)
    K.onRender(() => {
      root.style.opacity = A.all.v;
      bgImg.style.opacity = A.bg.v;
      root.style.transform = G.board ? `translate(${bx + bs * 960 * (1 - A.allS.v)}px, ${by + bs * 540 * (1 - A.allS.v)}px) scale(${bs * A.allS.v})` : `scale(${A.allS.v})`;
      wellL.style.opacity = A.bg.v;
      pagerL.style.opacity = A.pager.v;
      fx.top.style.opacity = A.all.v;
      dim.style.opacity = dimV.v;
      for (const g2 of glyphs) if (!ui.bumpers || !ui.bumpers.includes(g2)) g2.style.opacity = A.all.v * A.bg.v;
    });

    // ---------- lookups for demos ----------
    const rootXY = (el) => { const b = fx.box(el); return [b.x, b.y, b.w, b.h]; };
    ui.rootXY = rootXY;
    // a card's rest box on its page as seen when that page is shown (for the focus ring and the demo cursor)
    ui.restXY = (i) => { const cd = cards[i], [x, y] = G.slot(cd.slot % G.per); return [x, y, cw, ch]; };
    ui.el = { back: backG, coinPlus: curs.coin.plus.el, gemPlus: curs.gem.plus.el, coin: curs.coin.icon, gem: curs.gem.icon,
      card: (i) => cards[i].el, btn: (key) => pop.btns[key].el, x: pop.xN.el, box: pop.box, prev: prevA.g, next: nextA.g, pill: pillG };
    ui.nodes = { back, curs, cards, pop, prevA, nextA, pillN };
    ui.find = (name) => cards.findIndex((c) => c.it.name === name);

    // ---------- the pop-up's content for a card ----------
    const amountsFor = (c) => (FI.HIDE.on ? FI.useCounts(c) : [1, 5, 10]);
    function fillPop(i) {
      const cd = cards[i], it = cd.it; pop.card = i; pop.title.textContent = it.name;
      const stack = it.kind === "crate" || it.kind === "use", own = it.kind === "skin" || it.kind === "title";
      pop.mode = it.kind;
      // the picture: a crate / boost picture, a gun in its skin, or a title's plate
      pop.titleArt.style.display = it.kind === "title" ? "flex" : "none"; pop.artImg.style.display = it.kind === "title" ? "none" : "block";
      if (it.kind === "skin") { place(pop.artImg, -80 * pop.k, -2 * pop.k, 308 * pop.k, 106 * pop.k); pop.artImg.src = ART + it.art; }
      else if (it.kind !== "title") { place(pop.artImg, 0, 0, 147.84 * pop.k, 144.96 * pop.k); pop.artImg.src = ART + it.art; }
      else titlePlate(pop.titleArt, it, 40 * pop.k);
      pop.cnt.textContent = stack ? "x" + cd.count : `${cd.R.label.charAt(0) + cd.R.label.slice(1).toLowerCase()} · ${it.kind === "skin" ? GUNS[it.gun] : "Title"}`;
      pop.cnt.style.color = stack ? C.sub : cd.R.face; pop.cnt.style.fontSize = (stack ? 35 : 27) * pop.k + "px";
      const lead = it.kind === "use" || (it.kind === "crate" && FI.CONTENTS.on);   // a boost's description, or CONTENTS (off since 11-11)
      const am = stack ? amountsFor(cd.count) : [], xs = own ? rowLayout2(pop.k) : rowLayout(pop.k, am, lead);
      const b = pop.btns;
      b.contents.px.set(xs.contents);
      const use = it.kind === "use"; pop.use = use;
      const noC = use || (it.kind === "crate" && !FI.CONTENTS.on);
      b.contents.shown = !noC; b.contents.a.set(noC ? 0 : 1); pop.descN.a.set(use ? 1 : 0);
      b.contents.setLabel(own ? (it.kind === "skin" ? "INSPECT" : "PREVIEW") : "CONTENTS", true);
      if (use) pop.descN.setText(it.desc[0], it.desc[1]); else if (it.kind === "crate") pop.rows.fill(it.odds);
      ["b0", "b1", "b2"].forEach((key, j) => {
        const bb = b[key], show = j < am.length;
        bb.shown = show; bb.a.set(show ? 1 : 0); bb.s.set(1); bb.selV.set(0); bb.isSel = false; bb.hov.set(0); bb.wait.set(0); bb.sp.a.set(0);
        bb.dark.set(!FI.HIDE.on && am[j] > cd.count ? 1 : 0);
        if (show) { bb.setLabel("x" + am[j], true); bb.px.set(xs[key]); }
      });
      b.equip.shown = own; b.equip.a.set(own ? 1 : 0); b.equip.px.set(xs.equip || 0); b.equip.sp.a.set(0); b.equip.selV.set(0); b.equip.isSel = false; b.equip.hov.set(0);
      b.equip.dark.set(it.equipped ? 1 : 0); b.equip.setLabel(it.equipped ? "EQUIPPED" : "EQUIP", true);
      b.contents.on = false; b.contents.selV.set(0); b.contents.isSel = false; b.contents.sp.a.set(0);
      pop.list = false; pop.listA.set(0); pop.artA.set(1); pop.rows.forEach((r) => r.a.set(0));
      return am;
    }
    // re-lay the amounts after the count changed: labels roll, an unusable one shrinks out, the row slides, a new one pops in
    function relayPop(c) {
      const am = amountsFor(c), xs = rowLayout(pop.k, am, pop.mode === "use" || FI.CONTENTS.on);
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
      cards.forEach((cd) => { cd.a.set(0); cd.dy.set(-14); if (cd.cnt) { cd.cnt.a.set(0); cd.cN.s.set(0.6); cd.cN.a.set(0); } });
      if (emptyN) { emptyN.a.set(0); emptyN.dy.set(-14); }
      Object.values(curs).forEach((c) => { c.a.set(0); c.dy.set(-18); });
      back.a.set(0); back.dx.set(-46);
      pagerN.a.set(0); pagerN.dy.set(18);
      A.all.set(1); A.bg.set(0);
    }
    if (opts.hidden) { A.all.set(0); A.bg.set(0); }
    if (opts.popup != null && cards[opts.popup]) {
      fillPop(opts.popup); pop.a.set(1); pop.open = true; cards[opts.popup].sel.set(1); dimV.set(FI.DIM.on ? 0.35 : 0);
    }

    // ---------- M1 open (at the SPAWN wipe's reveal): this page's cards drop in 35 ms apart, the pager with BACK (≈ 0.6 s) ----------
    ui.open = (t) => {
      K.at(t, () => {
        const pg = curPage();
        cards.forEach((cd) => {
          if (cd.pg !== pg) { cd.a.set(1); cd.dy.set(0); if (cd.cnt) { cd.cnt.show(); cd.cN.a.set(1); cd.cN.s.set(1); } return; }
          const d = 100 + 35 * (cd.slot % G.per);
          cd.a.to(1, 150, "outQuad", d); cd.dy.to(0, 150, "outCubic", d);
          if (cd.cnt) { K.after(d + 80, () => cd.cnt.land(fx, 0, C.green)); cd.cN.a.to(1, 100, "outQuad", d + 100); cd.cN.s.to(1, 180, "outBack", d + 100); }
        });
        if (emptyN) { emptyN.a.to(1, 180, "outQuad", 120); emptyN.dy.to(0, 180, "outCubic", 120); }
        Object.values(curs).forEach((c, i) => { c.a.to(1, 160, "outQuad", 100 + 50 * i); c.dy.to(0, 160, "outCubic", 100 + 50 * i); });
        back.a.to(1, 150, "outQuad", 300); back.dx.to(0, 150, "outCubic", 300);
        pagerN.a.to(1, 150, "outQuad", 300); pagerN.dy.to(0, 150, "outCubic", 300);
      });
    };

    // ---------- M2 hover / pad focus on a card: it grows 4 %, the item lifts 8 px, your Selected outline pops up over it (no ink) ----------
    let hovered = null;
    const cardSel = (cd, on) => { if (!cd || !cd.alive) return; const keep = pop.open && pop.card === cards.indexOf(cd); cd.hov.to(on ? 1 : 0, 100, "outQuad"); cd.lift.to(on ? 1 : 0, on ? 120 : 100, on ? "outCubic" : "outQuad"); if (on || keep) cd.selOn(); else cd.selOff(); };
    ui.hoverCard = (t, i) => K.at(t, () => { const cd = i == null ? null : cards[i]; if (hovered && hovered !== cd) cardSel(hovered, false); if (cd) cardSel(cd, true); hovered = cd; });

    // ---------- M3 press: squash 0.94 (0.06 s), back (0.14 s Back Out); its splat lands at its left end in its own colour ----------
    const lightArrow = (a, ms = 220) => { a.hov.to(1, 80, "outQuad"); K.after(ms, () => a.hov.to(0, 160, "outQuad")); };
    ui.press = {
      back: () => { back.tap(); backSplat.click(fx, C.red, 6); },
      plus: (kk) => { curs[kk].plus.tap(); const b = fx.box(curs[kk].plus.el); fx.spray(b.x + b.w / 2, b.y + b.h / 2, b.w * 0.8, 6, kk === "coin" ? INK.gold : INK.blue); },
      btn: (key, drops = 6, hold = 350) => { const b = pop.btns[key]; b.tap(); b.sp.click(fx, b.color, drops, hold); },
      // a pager arrow: a small square, so its splat lands centred (your 11-04 rule for small squares), in its own colour
      arrow: (dir) => { const a = dir > 0 ? nextA : prevA; a.tap(); a.hov.to(1, 60, "outQuad"); a.spl.click(fx, C.pager, 6); },
    };

    // ---------- M16 turn a page (★ D10): the strip slides one page in 0.30 s Cubic Out; cards fade in the band's edges; the count
    // rolls; a click lands the arrow's splat; the wheel / LB / RB light the arrow on that side for a moment ----------
    let lastWheel = -1e9;
    const shineNewOn = (p, delay) => { if (!SHINE.fresh) return; let j = 0; cards.filter((c) => c.alive && c.isNew && c.pg === p).sort((a, b) => a.slot - b.slot)
      .forEach((c) => { c.isNew = false; K.after(delay + 80 * j++, () => c.shine()); }); };
    const turnNow = (dir, via, ms = PAGE.turnMs) => {
      const n = nPages();
      if (n < 2) { pillN.popIt(160); return false; }   // nothing to turn to: the pill bumps
      if (!PAGE.wrap && (target + dir < 0 || target + dir > n - 1)) { pillN.popIt(160); return false; }
      target += dir; pos.to(target, ms, "outCubic");
      const p = mod(target, n); setCount(p + 1, n, dir);
      if (via === "click") ui.press.arrow(dir); else if (via) lightArrow(dir > 0 ? nextA : prevA);
      if (!(pop.open)) shineNewOn(p, ms + 40);
      return true;
    };
    ui.turn = (t, dir, via = "click") => K.at(t, () => turnNow(dir, via));
    // M17 the mouse wheel: one notch = one page (down / toward you = next), at most one page per 0.18 s; not while a pop-up is open
    ui.wheel = (t, dir) => K.at(t, () => { if (pop.open || K.t - lastWheel < PAGE.wheelGap) return; lastWheel = K.t; turnNow(dir, "wheel"); });
    // M18 touch: the strip follows the finger 1 : 1; let go past 18 % of a page (or a flick) and it turns (0.26 s Cubic Out from
    // where it is), else it settles back (0.22 s Cubic Out)
    ui.drag = (t, dx, ms) => K.at(t, () => drag.to(dx, ms, "linear"));
    ui.release = (t, flick = 0) => K.at(t, () => {
      const p0 = pos.v - drag.v / G.pitch, moved = -drag.v / G.pitch; drag.set(0); pos.set(p0);
      const dir = flick || (Math.abs(moved) > 0.18 ? Math.sign(moved) : 0);
      if (dir && nPages() > 1) { target += dir; pos.to(target, PAGE.flickMs, "outCubic"); const n = nPages(); setCount(mod(target, n) + 1, n, dir); shineNewOn(mod(target, n), PAGE.flickMs + 40); }
      else pos.to(target, PAGE.backMs, "outCubic");
    });
    ui.goPage = (t, p, now) => K.at(t, () => { const n = nPages(), d = mod(p - mod(target, n), n); if (!d) return; if (now) { target += d; pos.set(target); setCount(mod(target, n) + 1, n, 1, true); } else turnNow(d <= n / 2 ? d : d - n, "pad"); });

    // ---------- M5 a card is clicked: its pop-up grows out of it (0.24 s Cubic Out) and lands on ink in the card's colours ----------
    const popTarget = (i) => { const cd = cards[i], b = fx.box(cd.el), P = pop.P; return [b.x + b.w / 2 - (P.x + pop.W0 / 2), b.y + b.h / 2 - (P.y + pop.H0 / 2)]; };
    ui.popOpen = (t, i) => {
      K.at(t, () => {
        const cd = cards[i]; cd.tap(); cardSel(cd, true);
        const am = fillPop(i);
        pop.open = true; pop.g.style.pointerEvents = "auto";
        if (FI.POP.from === "card") { const [ox, oy] = popTarget(i); pop.dx.set(ox); pop.dy.set(oy); pop.s.set(0.4); pop.dx.to(0, 240, "outCubic"); pop.dy.to(0, 240, "outCubic"); pop.s.to(1, 240, "outCubic"); }
        else { pop.dx.set(0); pop.dy.set(-14); pop.s.set(0.94); pop.dy.to(0, 220, "outCubic"); pop.s.to(1, 220, "outCubic"); }
        pop.a.set(0); pop.a.to(1, 100, "outQuad");
        if (FI.DIM.on) dimV.to(0.35, 200, "outQuad");
        [[pop.titleN, 100], [pop.cntN, 160]].forEach(([p, d]) => { p.a.set(0); p.dy.set(-10); p.a.to(1, 150, "outQuad", d); p.dy.to(0, 150, "outCubic", d); });
        pop.artN.a.set(0); pop.artN.s.set(0.9); pop.artN.a.to(1, 120, "outQuad", 130); pop.artN.s.to(1, 200, "outBack", 130);
        const own = pop.mode === "skin" || pop.mode === "title";
        const keys = own ? ["contents", "equip"] : (pop.use || !FI.CONTENTS.on ? [] : ["contents"]).concat(am.map((_, j) => "b" + j));
        if (pop.use) { pop.descN.a.set(0); pop.descN.s.set(0.8); pop.descN.a.to(1, 120, "outQuad", 200); pop.descN.s.to(1, 180, "outBack", 200); }
        keys.forEach((key, j) => { const b = pop.btns[key]; const jj = j + (pop.use ? 1 : 0); b.a.set(0); b.s.set(0.8); b.a.to(1, 120, "outQuad", 200 + 35 * jj); b.s.to(1, 180, "outBack", 200 + 35 * jj); });
        // I1: two splats in the card's rarity colours (plate, then face) under the Box; their lobes peek out of its edges
        flash.forEach((f) => f && (f.gone = true, f.el.remove())); flash = [];
        const W0 = pop.W0, H0 = pop.H0, R = cd.R, fw = W0 * (1 + 0.6 * INK.size), fh = H0 * (1 + 0.8 * INK.size);
        flash.push(inkPic(pop.g, pop.box, (W0 - fw) / 2, (H0 - fh) / 2, fw, fh, R.plate, { rot: 0, pic: 2, delay: 0.02 }));
        flash.push(inkPic(pop.g, pop.box, (W0 - fw * 0.94) / 2, (H0 - fh * 0.94) / 2, fw * 0.94, fh * 0.94, R.face, { rot: 180, pic: 4, delay: 0.02 + 0.05 * INK.TS }));
        K.after(120, () => pop.xSpl.land(fx, 4, C.x));   // the X stamps in
      });
    };
    // ---------- M8 close the pop-up (X, B, Backspace, a tap outside): the X re-lands, the pop-up shrinks into its card (0.18 s Cubic In) ----------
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
        if (cd && cd.alive && hovered !== cd) cd.selOff();
        shineNewOn(curPage(), 260);   // new cards that were under the pop-up shine once it's gone
      });
    };
    // ---------- M6 select a pop-up button (hover / pad focus) = your SelectedBuy: turn 2°, halftone, grow 5 %; no ink ----------
    let selBtn = null;
    ui.selectBtn = (t, key) => K.at(t, () => { const b = key ? pop.btns[key] : null; if (selBtn && selBtn !== b) selBtn.select(false); if (b) b.select(true); selBtn = b; });
    // ---------- M7 CONTENTS (a toggle): the crate gives way to its odds list, rows 35 ms apart, the bars fill; again = back ----------
    ui.contents = (t) => K.at(t, () => {
      if (pop.mode === "crate" && !FI.CONTENTS.on) return;   // CONTENTS removed at your request (11-11)
      const b = pop.btns.contents; ui.press.btn("contents");
      if (pop.mode !== "crate") return;   // INSPECT / PREVIEW: the press only (the game opens the 11-10 weapon inspect)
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
    // ---------- M19 EQUIP (skins, titles): its green splat lands at its left end, the label rolls to EQUIPPED as it darkens;
    // the card's subtitle reads "Equipped" (green) and the skin it replaces on that gun goes back to its gun name ----------
    ui.equip = (t) => K.at(t, () => {
      const b = pop.btns.equip, cd = cards[pop.card]; if (!cd || cd.it.equipped) return;
      b.select(false); b.tap(); b.sp.click(fx, C.buy, 6); b.setLabel("EQUIPPED"); b.dark.to(1, 180, "outQuad", 120);
      cards.filter((c) => c !== cd && c.it.kind === cd.it.kind && c.it.equipped && (cd.it.kind === "title" || c.it.gun === cd.it.gun)).forEach((c) => { c.it.equipped = false; c.setSub(c.it.sub); });
      cd.it.equipped = true; cd.setSub("Equipped", C.green);
    });
    // ---------- M9 open N: the button squashes, its green splat lands with 10 drops and holds, today's spinner until the server
    // answers; at CrateResult Ok the Inventory hands off to the crate opening (it fades, 0.20 s Cubic In) ----------
    ui.openCrates = (t, key, okAfter = 0.25) => {
      K.at(t, () => { const b = pop.btns[key]; ui.press.btn(key, 10, 1200); b.wait.to(1, 120, "outQuad", 60); });
      K.at(t + okAfter, () => { A.all.to(0, 200, "inCubic"); A.allS.to(0.985, 200, "inCubic"); A.bg.to(0, 220, "inCubic"); });
    };
    // where new things go (★ D18): skins and titles newest first, right after the consumables
    const insertAt = () => { const ls = live(); let s = 0; while (s < ls.length && (ls[s].it.kind === "crate" || ls[s].it.kind === "use")) s++; return s; };
    const addItems = (items, now) => {
      const at = insertAt(), ls = live(), made = items.map((it) => { const cd = buildCard(mk(it, { isNew: true })); cd.isNew = true; return cd; });
      const order = ls.slice(0, at).concat(made, ls.slice(at));
      cards.splice(0, cards.length, ...order, ...cards.filter((c) => !c.alive));
      order.forEach((cd, s) => (now ? placeAt(cd, s) : moveTo(cd, s, 220, 0)));
      return made;
    };
    // ---------- M10 back from the crate opening: no wipe; the Inventory fades in with the pop-up still on that crate; +0.25 the
    // counts roll, the buttons re-lay, a refund counts up, the new things are already in the grid (newest first) and the page count
    // rolls if a page was added; none left: the pop-up closes and the card leaves ----------
    ui.returnFrom = (t, i, newCount, refund = 0, add = null) => {
      K.at(t, () => {
        if (add && add.length) addItems(add, true);
        ensureWells(nPages());
        A.all.set(0); A.allS.set(0.985); A.bg.set(0); A.all.to(1, 200, "outQuad"); A.allS.to(1, 220, "outCubic"); A.bg.to(1, 200, "outQuad");
        Object.values(pop.btns).forEach((b) => { b.wait.set(0); b.sp.a.set(0); b.selV.set(0); b.isSel = false; b.hov.set(0); b.press.set(0); }); selBtn = null;
      });
      K.at(t + 0.25, () => {
        const cd = cards[i];
        if (newCount > 0) { cd.setCount(newCount); pop.cnt.textContent = "x" + newCount; pop.cntN.popIt(200); relayPop(newCount); }
        else { cd.setCount(0); pop.cnt.textContent = "x0"; relayPop(0); }
        if (refund) ui.coinsUp(0.1, refund, true);
        refreshPages(0.15);
      });
      if (newCount <= 0) { ui.popClose(t + 0.75, false); ui.removeCard(t + 0.98, i); }
    };
    // ---------- M11 a stack runs out: the card shrinks and fades (0.18 s Cubic In), its splat dries; everything after it moves back
    // one slot (0.22 s Cubic Out, 30 ms apart); the first card of the next page slides in from the right edge ----------
    ui.removeCard = (t, i) => K.at(t, () => {
      const cd = cards[i]; cd.alive = false; cd.s.to(0.85, 180, "inCubic"); cd.a.to(0, 180, "inCubic"); if (cd.cnt) { cd.cnt.dryOut(300); cd.cN.a.to(0, 150, "inQuad"); }
      let n = 0;
      live().filter((c) => c.slot > cd.slot).sort((a, b) => a.slot - b.slot).forEach((c) => { moveTo(c, c.slot - 1, 220, 120 + 30 * n); n++; });
      refreshPages(0.3);
    });
    // ---------- M12 things arrive (a reward, a purchase): the count rolls up, the splat bumps, a green dot; an open pop-up re-lays ----------
    ui.gain = (t, i, newCount) => K.at(t, () => {
      const cd = cards[i]; cd.setCount(newCount); if (cd.cnt) { const c = fx.box(cd.cnt.el); fx.spray(c.x + c.w / 2, c.y + c.h / 2, c.w * 0.35, 3, C.green); }
      if (pop.open && pop.card === i) { pop.cnt.textContent = "x" + newCount; pop.cntN.popIt(200); relayPop(newCount); }
    });
    // new things while the screen is open (a quest reward, a purchase): they slide in at the front of the skins, newest first
    ui.add = (t, items) => K.at(t, () => { addItems(items, false); refreshPages(0.25); shineNewOn(curPage(), 300); });
    // coins count up (a duplicate's refund): +N, the icon bumps, a gold dot
    ui.coinsUp = (delayS, amount, inEvent) => {
      const go = () => { const c = curs.coin; c.plusTxt.textContent = "+" + K.fmt(amount); c.pt.set(0); c.pt.to(1, 900, "linear");
        c.v.to(c.v.b + amount, 600, "outCubic"); c.bumpV.set(0); c.bumpV.to(1, 160, "outQuad"); K.after(450, () => { c.bumpV.set(0); c.bumpV.to(1, 160, "outQuad"); });
        if (INK.on) { const b = fx.box(c.icon); fx.spray(b.x + b.w / 2, b.y + b.h / 2, b.w * 0.6, 3, INK.gold); } };
      if (inEvent) K.after(delayS * 1000, go); else K.at(delayS, go);
    };

    // ---------- M13 close (BACK, B, Backspace): this page's cards fold up from the bottom (20 ms apart), then everything fades ----------
    ui.close = (t) => {
      K.at(t, () => {
        const pg = curPage(), its = live().filter((c) => c.pg === pg).sort((a, b) => b.slot - a.slot);
        its.forEach((r, i) => { r.a.to(0, 90, "inQuad", 20 * i); r.dy.to(-10, 90, "inQuad", 20 * i); });
        const d = 20 * its.length + 40;
        A.all.to(0, 200, "inCubic", d); A.allS.to(0.985, 200, "inCubic", d); A.bg.to(0, 220, "inCubic", d);
      });
    };
    ui.hover = { back: (on) => back.hov.to(on ? 1 : 0, 100, "outQuad"), plus: (kk, on) => curs[kk].plus.hov.to(on ? 1 : 0, 100, "outQuad"), x: (on) => pop.xN.hov.to(on ? 1 : 0, 100, "outQuad"),
      arrow: (dir, on) => (dir > 0 ? nextA : prevA).hov.to(on ? 1 : 0, 100, "outQuad") };
    // ---------- M15 gamepad focus ring (glides 120 ms; 300 ms when it rides a page turn); a focused pop-up button is selected ----------
    const ringTo = (x, y, w, hh, ms, show = true) => { const first = FR.a.v < 0.05; ms = first ? 0 : ms;
      FR.x.to(x, ms, "outCubic"); FR.y.to(y, ms, "outCubic"); FR.w.to(w, ms, "outCubic"); FR.h.to(hh, ms, "outCubic"); FR.a.to(show ? 1 : 0, 120); };
    // a pop-up button's rest box from the layout (not the DOM, so a still or a skipped frame reads it right)
    ui.btnXY = (key) => { const b = pop.btns[key], P = pop.P; return [P.x + b.px.b, P.y + 229.48 * pop.k, b.w, b.h]; };
    ui.focus = (t, target, sel, show = true) => K.at(t, () => {
      const el = typeof target === "function" ? target() : target, [x, y, w, hh] = Array.isArray(el) ? el : rootXY(el);
      ringTo(x, y, w, hh, 120, show);
      if (sel && sel.btn !== undefined) { const b = sel.btn ? pop.btns[sel.btn] : null; if (selBtn && selBtn !== b) selBtn.select(false); if (b) b.select(true); selBtn = b; }
    });
    ui.focusCard = (t, i, ms = 120) => K.at(t, () => { const [x, y, w, hh] = ui.restXY(i); ringTo(x, y, w, hh, ms);
      const cd = cards[i]; if (hovered && hovered !== cd) cardSel(hovered, false); cardSel(cd, true); hovered = cd; });
    ui.ring = (t, show) => K.at(t, () => FR.a.to(show ? 1 : 0, 120));
    ui.glyphs = glyphs; ui.fillPop = fillPop; ui.pos = pos;
    return ui;
  };

  // ---------- SPAWN splat wipe (UiScreens.OpenWipe, approximated), at the 11-06 menu speed (Speed 3, Hold 0.1: ≈ 0.8 s) ----------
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
    const sp = opts.speed || 3, hold = opts.hold != null ? opts.hold : 0.1, landMs = 450 / sp, holeMs = 650 / sp;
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
    K.at(t0, () => { on.set(1); L.set(0); L.to(1, landMs, "outCubic"); });
    K.at(t0 + landMs / 1000 + hold, () => { Hh.set(0.001); Hh.to(1, holeMs, "inCubic"); });
    K.at(t0 + landMs / 1000 + hold + holeMs / 1000, () => on.set(0));
    return { coverAt: t0 + landMs / 1000, revealAt: t0 + landMs / 1000 + hold };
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
