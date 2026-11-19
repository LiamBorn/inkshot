// Shop preview UI (roblox-ui-motion-plan). SH.build(parent, { mode, W, H, closed, safeScale }) draws the user's Figma frame
// "FinalShop" (Splatoon UI › InkShot, GROUP 1598:738) from its exported art (art/: the background, the Featured card and
// the six card pictures), its panel shapes (the Figma vectors as SVG paths) and FredokaOne / Montserrat Black text (what the
// import turns Fredoka / Montserrat into). Board layouts (pc / console / ultrawide) are the frame position for position,
// measured from its Base Color corner (the board origin); touch layouts (phone / tablet) re-flow the same art into one row
// that scrolls sideways (PLAN.md §6). Every motion in PLAN.md §5 is a call on the returned ui that a demo schedules with
// K.at; its numbers are the plan's numbers. Effects sit behind switches named after their Roblox switches (SH.INK.on =
// ShopMotion.InkFx, SH.TEX.on = Textures, SH.SPLATS.on = CornerSplats, SH.CLICK.left = ClickSplatSide, SH.SELECT.on =
// SelectSplat). Worked examples: reference/missions/preview/missions.js, reference/final_settings/preview/settings.js
(() => {
  const SH = (window.SH = {});
  const ART = "art/";
  const C = (SH.C = { purple: "#c05cff", yellow: "#ffc25a", pink: "#f3496e", legend: "#ffc12a", hdr: "#191919", hdrLab: "#ffc24a",
    refresh: "#e2ccff", sub: "#cfcfcf", incl: "#b4b4b4", old: "#8a8a8a", gold: "#f2b24a", epic: "#e81ad8", red: "#ff3d5e",
    green: "#49f365", owned: "#1b1b1b", ownedLab: "#8f8f8f", tagYellow: "#ffc24a" });

  // ---------- the data: the frame's own copy (PLAN.md §3 lists what the build should change, ★ D2-D6) ----------
  const TAGS = { epic: ["EPIC", "t105", C.epic, "#fff"], new: ["NEW", "t105", C.tagYellow, "#000"], popular: ["POPULAR", "t105b", C.pink, "#fff"],
    best: ["BEST VALUE", "t119", C.tagYellow, "#000"] };
  const D = (SH.DATA = {
    coins: 143879, gems: 0,
    featured: { name: "CHRONOS", sub: "DARK EVO. SKIN", rarity: "LEGENDARY", incl: "INCLUDES SKIN • TRAIL • EMOTE", ends: "ENDS IN 2D 14H",
      old: "3,600", off: "-30%", price: "R$ 2,500", art: "featured_card.png" },
    refresh: "REFRESH IN 5H 12M",
    // the user's 11-04 rework: every card is layered (plate, face, shade, item art); all six show the Sandino Beanie art
    // as a placeholder; the deals all read CACTUS GUN, the packs 500 Gems (their adoption of ★ D4)
    deals: [
      { key: "d0", art: "item_beanie.png", name: "CACTUS GUN", sub: "WEAPON SKIN", tag: "epic", price: "R$ 2,500", col: 0 },
      { key: "d1", art: "item_beanie.png", name: "CACTUS GUN", sub: "WEAPON SKIN", tag: null, price: "R$ 2,500", col: 1 },
      { key: "d2", art: "item_beanie.png", name: "CACTUS GUN", sub: "WEAPON SKIN", tag: "new", price: "R$ 2,500", col: 2 },
    ],
    // M7 refresh: tomorrow's deals. Stand-in names on the frame's placeholder art (the game's own items need renders, ★ D3)
    nextDeals: [
      { art: "item_beanie.png", name: "SANDINO BEANIE", sub: "LEGENDARY HAT", tag: "new" },
      { art: "item_beanie.png", name: "BUB. GUM BOB", sub: "BUNDLE", tag: null },
      { art: "item_beanie.png", name: "INK AK · KOI", sub: "WEAPON SKIN", tag: "epic" },
    ],
    packs: [
      { key: "p0", art: "item_beanie.png", name: "500 Gems", sub: "Currency", tag: null, price: "R$ 2,500", gems: 500, col: 0 },
      { key: "p1", art: "item_beanie.png", name: "500 Gems", sub: "Currency", tag: "popular", price: "R$ 2,500", gems: 500, col: 1 },
      { key: "p2", art: "item_beanie.png", name: "500 Gems", sub: "Currency", tag: "best", price: "R$ 2,500", gems: 500, col: 2 },
    ],
  });
  // the card colours, left to right in both rows: [plate (the darker back), face]
  const CARDCOL = [["#44be5a", "#01f511"], ["#4467be", "#0192f5"], ["#7844be", "#bc01f5"]];

  // ---------- switches (PLAN.md §5a-§5d, D7) ----------
  const TEX = (SH.TEX = { on: true });        // ShopMotion.Textures: the bold halftone on FEATURED + the selected yellow buy buttons
  SH.SPLATS = { on: true };                   // ShopMotion.CornerSplats: corner splats, the FEATURED splat, the buy-button splats
  SH.CLICK = { left: true };                  // ShopMotion.ClickSplatSide = "Left" (as Missions, the user 11-04): click splats start at the left end
  SH.SELECT = { on: true };                   // ShopMotion.SelectSplat: a selected button (hover / pad focus) wears its splat
  SH.REST = { all: false };                   // D7, the user's call (11-04, later): prices rest flat; true = every price rests in its SelectedBuy look (round 2)
  SH.CLICKSEL = { on: true };                 // ShopMotion.SelectOn = "Click": the SelectedBuy look appears when the price is clicked / tapped / A, while Roblox's prompt is open
  SH.OLDTAG = { tilt: 8 };                   // the 3,600 tag on the price's top-right corner (11-04, round 5), turned 8° the same way as the -30% sticker (Figma +8); 0 = flat
  SH.TAGFX = { on: false };                   // the FEATURED tag's splat + halftone: removed by the user in Figma (11-04); true brings them back
  const INK = (SH.INK = { on: true, TS: 4, size: 0.6, green: "#49f365", dark: "#1f9c3c", red: "#ff3d5e", gold: "#ffc83d", pink: "#f3496e",
    blue: "#3aa8ff", yellow: "#ffc25a" });

  // ---------- the Figma panel shapes (SVG exports of FinalShop's vectors; ox / oy = the panel corner inside the SVG) ----------
  const P176 = "M6.72879 2L19.4676 2.79575L32.2063 2.14175L44.9451 2.21907L57.6839 2.82796L70.4227 2.48003L83.1614 3.18879L95.9052 2.72809L108.644 2.74098L121.383 2.87629L134.122 2.84729L146.86 2.48969L159.599 2.78286L172.338 2.87307L180.827 2.63144L181.855 10.8531L181.521 19.0747L180.992 27.2964L182 35.5213L180.669 41.3235L167.93 41.3396L155.191 41.826L142.453 41.8808L129.714 41.665L116.97 42.0644L104.231 41.578L91.4926 41.9581L78.7538 40.9949L66.015 41.3009L53.2762 40.9272L40.5375 41.1559L27.7937 41.2043L15.0549 41.2107L7.60732 41.5297L7.16306 33.308L6.85358 25.0831L7.02829 16.8615L6 8.63982L6.72879 2Z";
  const SHAPES = {
    t176: { w: 176, h: 40.06, vw: 188, vh: 53, ox: 6, oy: 2, d: P176 },
    t105: { w: 105, h: 31, vw: 117, vh: 43, ox: 6, oy: 2, d: "M6.43479 2L14.0346 2.61571L21.6345 2.10968L29.2343 2.16951L36.8341 2.64064L44.434 2.37142L52.0338 2.91983L59.6366 2.56336L67.2365 2.57334L74.8363 2.67803L82.4361 2.6556L90.036 2.3789L97.6358 2.60574L105.236 2.67554L110.3 2.48858L110.914 8.85011L110.714 15.2116L110.398 21.5732L111 27.9372L110.206 32.4267L102.606 32.4391L95.0062 32.8155L87.4064 32.8579L79.8066 32.6909L72.2038 33L64.6039 32.6236L57.0041 32.9177L49.4042 32.1724L41.8044 32.4092L34.2046 32.1201L26.6047 32.297L19.0019 32.3344L11.4021 32.3394L6.95891 32.5862L6.69387 26.2247L6.50924 19.8606L6.61347 13.4991L6 7.13758L6.43479 2Z" },
    t105b: { w: 105, h: 32, vw: 117, vh: 44, ox: 6, oy: 2, d: "M6.43479 2L14.0346 2.63557L21.6345 2.11322L29.2343 2.17498L36.8341 2.66131L44.434 2.3834L52.0338 2.9495L59.6366 2.58154L67.2365 2.59183L74.8363 2.6999L82.4361 2.67674L90.036 2.39112L97.6358 2.62528L105.236 2.69733L110.3 2.50434L110.914 9.07108L110.714 15.6378L110.398 22.2046L111 28.7739L110.206 33.4082L102.606 33.421L95.0062 33.8096L87.4064 33.8533L79.8066 33.6809L72.2038 34L64.6039 33.6115L57.0041 33.9151L49.4042 33.1457L41.8044 33.3902L34.2046 33.0917L26.6047 33.2744L19.0019 33.313L11.4021 33.3181L6.95891 33.5729L6.69387 27.0061L6.50924 20.4368L6.61347 13.8701L6 7.30331L6.43479 2Z" },
    t119: { w: 119, h: 31, vw: 131, vh: 43, ox: 6, oy: 2, d: "M6.49276 2L15.1059 2.61571L23.7191 2.10968L32.3322 2.16951L40.9454 2.64064L49.5585 2.37142L58.1716 2.91983L66.7882 2.56336L75.4013 2.57334L84.0145 2.67803L92.6276 2.6556L101.241 2.3789L109.854 2.60574L118.467 2.67554L124.207 2.48858L124.902 8.85011L124.676 15.2116L124.318 21.5732L125 27.9372L124.1 32.4267L115.487 32.4391L106.874 32.8155L98.2606 32.8579L89.6474 32.6909L81.0309 33L72.4178 32.6236L63.8046 32.9177L55.1915 32.1724L46.5783 32.4092L37.9652 32.1201L29.352 32.297L20.7355 32.3344L12.1224 32.3394L7.08677 32.5862L6.78639 26.2247L6.57713 19.8606L6.69526 13.4991L6 7.13758L6.49276 2Z" },
    h289: { w: 289, h: 40.06, vw: 301, vh: 53, ox: 6, oy: 2, d: "M7.1967 2L28.1143 2.79575L49.032 2.14175L69.9496 2.21907L90.8673 2.82796L111.785 2.48003L132.703 3.18879L153.628 2.72809L174.546 2.74098L195.464 2.87629L216.381 2.84729L237.299 2.48969L258.217 2.78286L279.134 2.87307L293.074 2.63144L294.762 10.8531L294.213 19.0747L293.344 27.2964L295 35.5213L292.814 41.3235L271.897 41.3396L250.979 41.826L230.061 41.8808L209.144 41.665L188.218 42.0644L167.3 41.578L146.383 41.9581L125.465 40.9949L104.547 41.3009L83.6297 40.9272L62.7121 41.1559L41.7862 41.2043L20.8686 41.2107L8.6393 41.5297L7.9098 33.308L7.40161 25.0831L7.68849 16.8615L6 8.63982L7.1967 2Z" },
    b255: { w: 255, h: 70, vw: 267, vh: 82, ox: 6, oy: 2, d: "M7.05591 2L25.5127 3.39032L43.9694 2.24767L62.4261 2.38276L80.8829 3.44661L99.3396 2.83869L117.796 4.07703L136.26 3.27211L154.717 3.29463L173.174 3.53104L191.631 3.48038L210.087 2.85558L228.544 3.3678L247.001 3.52541L259.3 3.10325L260.79 17.468L260.306 31.8327L259.539 46.1975L261 60.5679L259.072 70.7054L240.615 70.7335L222.158 71.5835L203.701 71.6792L185.245 71.302L166.781 72L148.324 71.15L129.867 71.8142L111.41 70.1312L92.9536 70.666L74.4968 70.013L56.0401 70.4127L37.5761 70.4971L19.1193 70.5084L8.32879 71.0656L7.68512 56.7009L7.23672 42.3305L7.48985 27.9657L6 13.601L7.05591 2Z" },
    b200: { w: 200, h: 50, vw: 212, vh: 62, ox: 6, oy: 2, d: "M6.82817 2L21.304 2.99308L35.7799 2.17691L50.2558 2.2734L64.7317 3.03329L79.2076 2.59907L93.6834 3.4836L108.165 2.90865L122.641 2.92473L137.117 3.0936L151.593 3.05741L166.069 2.61113L180.544 2.977L195.02 3.08958L204.667 2.78803L205.836 13.0486L205.455 23.3091L204.854 33.5696L206 43.8342L204.487 51.0753L190.012 51.0954L175.536 51.7025L161.06 51.7708L146.584 51.5014L132.102 52L117.627 51.3929L103.151 51.8673L88.6748 50.6652L74.1989 51.0471L59.723 50.5807L45.2471 50.8662L30.7656 50.9265L16.2897 50.9345L7.8265 51.3326L7.32166 41.0721L6.96997 30.8075L7.16851 20.547L6 10.2864L6.82817 2Z" },
    back: { w: 265.29, h: 83.47, vw: 266, vh: 84, ox: 0, oy: 0, d: "M1.09854 0L20.3004 1.65793L39.5022 0.29534L58.7041 0.456435L77.9059 1.72506L97.1078 1.00013L116.31 2.47683L135.519 1.51698L154.721 1.54382L173.923 1.82574L193.125 1.76533L212.326 1.02027L231.528 1.63108L250.73 1.81903L263.526 1.31561L265.076 18.4454L264.572 35.5751L263.775 52.7048L265.294 69.8413L263.288 81.9301L244.086 81.9637L224.884 82.9772L205.682 83.0913L186.481 82.6416L167.271 83.4739L148.069 82.4604L128.868 83.2524L109.666 81.2455L90.4639 81.8831L71.262 81.1045L52.0602 81.5811L32.8508 81.6818L13.649 81.6952L2.4228 82.3597L1.75315 65.23L1.28664 48.0935L1.54999 30.9638L0 13.834L1.09854 0Z" },
    // the layered cards (11-04): the plate (the darker back), the face (its colour + a 2 px drop shadow) and the shade (a #151515 fade)
    plate: { w: 258.39, h: 345.12, vw: 259, vh: 346, ox: 0, oy: 0, d: "M0 0H130.151H194.269H226.328H242.358H248.817L253.602 5.15106L258.387 10.3021V10.785V21.5701V43.1401V86.2802V172.56V345.121H129.194H64.5968H32.2984H9.56989L4.78495 339.97L0 334.777V301.981V258.841V172.56V0Z" },
    face: { w: 250.73, h: 336.88, vw: 263, vh: 349, ox: 6, oy: 4, d: "M6 4H132.294H194.513H225.622H241.177H247.305L252.088 9.02805L256.731 14.1776V14.5275V25.055V46.1099V88.2198V172.44V340.879H131.366H68.6828H37.3414H15.426L10.713 335.79L6 330.702V298.769V256.659V172.44V4Z" },
    shade: { w: 250.73, h: 336.88, vw: 251, vh: 337, ox: 0, oy: 0, d: "M0 0H241.305L250.731 10.2395V336.879H9.42598L4.71299 331.79L0 326.702V319.046V0Z" },
    // the -30% sticker is drawn turned 2° in the frame; this is its turned outline inside its 80 x 32 box
    disc: { w: 80, h: 32, vw: 80, vh: 32, ox: 0, oy: 0, d: "M0.153938 2.24741L5.86969 2.64175L11.5477 1.95534L17.2447 1.8141L22.9556 2.06914L28.6416 1.61089L34.3551 1.94038L40.0404 1.39799L45.7357 1.20872L51.4343 1.11072L57.1286 0.890228L62.8143 0.424766L68.5169 0.444444L74.2143 0.312816L78.0032 0.000159711L78.6769 6.11321L78.7414 12.2475L78.7189 18.3849L79.3838 24.5006L78.9398 28.8469L73.2452 29.0577L67.5628 29.6193L61.8692 29.859L56.1686 29.8969L50.4817 30.3937L44.774 30.2299L39.0889 30.7122L33.3688 30.193L27.6817 30.62L21.977 30.5403L16.2879 30.9097L10.5919 31.1447L4.89701 31.3483L1.57577 31.7024L1.16312 25.5802L0.810647 19.4535L0.67472 13.3217L0.000978343 7.20866L0.153938 2.24741Z" },
  };
  const maskURL = (S) => `url("data:image/svg+xml;utf8,${encodeURIComponent(`<svg xmlns='http://www.w3.org/2000/svg' width='${S.vw}' height='${S.vh}' viewBox='0 0 ${S.vw} ${S.vh}'><path d='${S.d}' fill='white'/></svg>`)}")`;

  // ---------- geometry ----------
  // BOARD = the Figma frame in px from its Base Color corner. Featured parts are relative to the card's box (81, 97).
  // Text boxes are Figma text boxes [x, y, w, h, Figma size]. Splats are [cx, cy, w, h, Figma turn].
  const XS = [1014.1, 1302.1, 1590.1];
  const BOARD = {
    board: true,
    behind: [[1006, 141, 190, 190, -18], [1866, 200, 104, 104, 0], [1828, 912, 159, 150, 10]],   // Splats Behind 1613:47
    F: {
      box: [81, 97, 871.7, 814.1], art: [-16, -6, 903, 846],
      tag: { box: [31.7, 40.7, 176, 40.06], fs: 20, shape: "t176", splat: [8.3, 20.3, 64, 9] },   // splat + halftone off since 11-04 (SH.TAGFX)
      name: [36.3, 104.8, 323, 86, 71.3], sub: [36.7, 189.9, 220, 37, 30.2],
      rarity: { box: [34.7, 239.7, 176, 40.06], fs: 20, shape: "t176" },
      incl: [37.2, 294.3, 248, 21, 17.1], inclWrap: false,
      timer: { pill: [38.4, 720, 215.04, 45.12], clock: [56.4, 732.2, 19.76], lab: [87.2, 730.8, 133, 23, 19.2] },
      // the old price (round 5, 11-04): "3,600" + its strike as one tag, centred c on the price's top-right corner and turned
      // SH.OLDTAG.tilt (the user: "on the right corner of the R$ 2500 … turned a little"); before it sat left of the price at 444.2, 729.3
      oldTag: { c: [788, 695], w: 62.4, h: 25, text: [0.71, 0, 61, 25], fs: 20.6, strike: [0, 11.83, 62.4, 2.88] },
      // the Featured price (11-04): turned 2°, the halftone tile 97.2 x 97.9 at 25 %, the user's yellow splat 97.8 x 95.7 on its left end
      buy: { box: [524.7, 707.7, 255, 70], shape: "b255", fs: 40, tilt: 2, splat: [-3.89, 36.51, 97.83, 95.69, 41.39], tex: [97.18, 97.86, 0.25] },
      disc: { box: [472.7, 688.7, 80, 32], fs: 20, lab: [512.55 - 472.7, 705.2 - 688.7] },
      onBorder: [844, 603, 120, 120, -40],   // Splats On Border 1613:51 (on the card's right border, over the art, under the text)
    },
    heads: { deals: { box: [1013.7, 100.7, 289, 40.06], fs: 20, label: "DAILY DEALS" }, packs: { box: [1013.7, 522.7, 289, 40.06], fs: 20, label: "CURRENCY PACKS" } },
    refresh: [1671, 111.2, 175, 24, 20],
    // the layered cards (11-04): each box is the card's plate; everything else is relative to it (Figma, measured)
    cards: {
      deals: [[1017.6, 153], [1311.6, 153], [1605.6, 153]].map(([x, y], i) => ({ box: [x, y, 258.39, 345.12], col: i,
        name: [67.7, 212.2, 126, 25], sub: [80.7, 242.1, 99, 18], tag: [[19.1, 12], null, [13.1, 12]][i] })),
      packs: [[1013.6, 578], [1307.6, 578], [1601.6, 578]].map(([x, y], i) => ({ box: [x, y, 258.39, 345.12], col: i,
        name: [84.4, 212, 90, 25], sub: [97.4, 237, 64, 18], tag: [null, [14.4, 11], [12.1, 11]][i] })),
    },
    card: { face: [3.8, 4.1, 250.73, 336.88], item: [58.4, 98.9, 141.48, 149.34],
      // the price: flat box, turned 2.15°; the yellow splat [cx, cy, w, h, turn] on its left end; the halftone tile [w, h, alpha]
      buy: { box: [44.9, 266, 191.4, 51.5], shape: "b200", tilt: 2.15, splat: [-6.87, 25.05, 70, 73.02, 33.57], tex: [66.44, 72.01, 0.25] } },
    nameFs: 20.6, subFs: 15.1, buyFs: 30, tagFs: 20, tagScale: 1,
    cur: {
      coin: { hold: [1439.6, 34.3, 192.4, 42.9], plus: [1593.3, 38.2, 34.7, 34.7], num: [1463.4, 34.3, 121.9, 42.8, 30], icon: [1414, 31, 49.5, 49.5, "icon_coin.png"] },
      gem: { hold: [1670.7, 33.1, 193.3, 43.1], plus: [1823.2, 36.9, 34.4, 34.4], num: [1705.2, 36.1, 101, 36, 30], icon: [1640, 24, 61, 61, "icon_gem.png"] },
    },
    back: { box: [17, 970, 265.3, 83.5], fs: 40 },
  };

  // touch layouts (PLAN.md §6): phone 1097 x 507 shown x1.75 (= 844 x 390 pt: 1 px = 0.77 pt); tablet 1067 x 800 (~ iPad, 1 px = 0.96 pt).
  // One row that scrolls sideways: the Featured card, DAILY DEALS, CURRENCY PACKS. Text >= 18.2 px (14 pt), buttons >= 58 px tall (44 pt).
  function touchGeom(W, H, kind) {
    const ph = kind === "phone", u = ph ? 1 : 1.3, y0 = ph ? 62 : 118, X = (v) => v * u, Y = (v) => y0 + (v - 62) * u;
    const fw = 392 * u, fh = 366 * u, fk = fw / 871.7, cw = 220 * u, ch = 300 * u, ck = cw / 267.8, gap = 12 * u;
    const fx0 = X(14), dx0 = fx0 + fw + 26 * u, blockW = 3 * cw + 2 * gap, px0 = dx0 + blockW + 26 * u, contentW = px0 + blockW + 14 * u;
    const cardsTop = Y(104);
    // a layered card at touch size: the plate stretched to cw x ch, the item centred higher, the text and price at the bottom
    const card = (bx, i) => ({ box: [bx + i * (cw + gap), cardsTop, cw, ch], col: i, name: [0, 183 * u, cw, 24 * u], sub: [0, 207 * u, cw, 21 * u], tag: [8 * u, 9 * u] });
    const kx = cw / 258.39, ky = ch / 345.12, bs = (58 * u) / 51.5, fs2 = (58 * u) / 70, ok = (18.2 * u) / 20.6;
    const cs = (ph ? 36 : 44) / 43, curH = ph ? 36 : 44, gemR = W - 10 * u, gemL = gemR - 180 * cs, coinR = gemL - 30 * u, coinL = coinR - 236 * cs, cy0 = ph ? 8 : 12;
    return {
      board: false, kind, u, contentW, maxScroll: Math.max(0, contentW - W), stripY: [Y(58), Y(434)],
      behind: [[dx0 - 6 * u, Y(98), 110 * u, 110 * u, -18], [px0 + blockW - 4 * u, Y(118), 76 * u, 76 * u, 0], [px0 + blockW - 18 * u, Y(400), 100 * u, 94 * u, 10]],
      F: {
        box: [fx0, Y(62), fw, fh], art: [-16 * fk, -6 * fk, 903 * fk, 846 * fk],
        tag: { box: [12 * u, 16 * u, 132 * u, 30 * u], fs: 18.2 * u, shape: "t176", splat: [6 * u, 15 * u, 48 * u, 9] },
        name: [14 * u, 52 * u, 240 * u, 40 * u, 34 * u], sub: [14 * u, 94 * u, 240 * u, 22 * u, 18.2 * u],
        rarity: { box: [12 * u, 122 * u, 132 * u, 30 * u], fs: 18.2 * u, shape: "t176" },
        incl: [14 * u, 160 * u, 190 * u, 46 * u, 18.2 * u], inclWrap: true,
        timer: { pill: [12 * u, 318 * u, 176 * u, 38 * u], clock: [24 * u, 328 * u, 18 * u], lab: [48 * u, 318 * u, 136 * u, 38 * u, 18.2 * u] },
        oldTag: { c: [340 * u, 283 * u], w: 62.4 * ok, h: 25 * ok, text: [0.71 * ok, 0, 61 * ok, 25 * ok], fs: 18.2 * u, strike: [0, 11.83 * ok, 62.4 * ok, 2.88 * ok] },
        buy: { box: [212 * u, 296 * u, 168 * u, 58 * u], shape: "b255", fs: 27 * u, tilt: 2,
          splat: [-3.89 * fs2, 36.51 * fs2, 97.83 * fs2, 95.69 * fs2, 41.39], tex: [97.18 * fs2, 97.86 * fs2, 0.25] },
        disc: { box: [167 * u, 279.6 * u, 70 * u, 28 * u], fs: 18.2 * u, lab: [35 * u, 14 * u] },   // top-left corner of the price (was above its middle)
        onBorder: [844 * fk, 603 * fk - 40 * u, 120 * fk * 1.2, 120 * fk * 1.2, -40],   // round 5: 40 up the border, clear of the 3,600 tag
      },
      heads: { deals: { box: [dx0, Y(62), 220 * u, 32 * u], fs: 18.2 * u, label: "DAILY DEALS" }, packs: { box: [px0, Y(62), 220 * u, 32 * u], fs: 18.2 * u, label: "CURRENCY PACKS" } },
      refresh: [dx0 + blockW - 230 * u, Y(62), 230 * u, 32 * u, 18.2 * u],
      cards: { deals: [0, 1, 2].map((i) => card(dx0, i)), packs: [0, 1, 2].map((i) => card(px0, i)) },
      card: { face: [3.8 * kx, 4.1 * ky, 250.73 * kx, 336.88 * ky], item: [(cw - 141.48 * kx) / 2, 52 * u, 141.48 * kx, 149.34 * kx],
        buy: { box: [22 * u, 228 * u, 176 * u, 58 * u], shape: "b200", tilt: 2.15, splat: [-6.87 * bs, 25.05 * bs, 70 * bs, 73.02 * bs, 33.57], tex: [66.44 * bs, 72.01 * bs, 0.25] } },
      nameFs: 19.5 * u, subFs: 18.2 * u, buyFs: 26 * u, tagFs: 18.2 * u, tagScale: 1.12 * u,
      cur: {
        coin: { hold: [coinL + 24 * cs, cy0, 212 * cs, curH], plus: [coinR - 40 * cs, cy0 + 4 * cs, 35 * cs, 35 * cs], num: [coinL + 50 * cs, cy0, 236 * cs - 96 * cs, curH, 26 * cs], icon: [coinL, cy0 - 2 * cs, 50 * cs, 50 * cs, "icon_coin.png"] },
        gem: { hold: [gemL + 26 * cs, cy0, 154 * cs, curH], plus: [gemR - 40 * cs, cy0 + 4 * cs, 35 * cs, 35 * cs], num: [gemL + 50 * cs, cy0, 180 * cs - 96 * cs, curH, 26 * cs], icon: [gemL - 12 * cs, cy0 - 10 * cs, 61 * cs, 61 * cs, "icon_gem.png"] },
      },
      back: { box: [X(14), H - 70 * u, 176 * u, 58 * u], fs: 27.7 * u },
    };
  }
  SH.touchGeom = touchGeom;

  // ---------- DOM helpers ----------
  const h = (tag, cls, parent) => K.h(tag, cls, parent);
  const place = (e, x, y, w, ht) => { e.style.left = x + "px"; e.style.top = y + "px"; if (w != null) e.style.width = w + "px"; if (ht != null) e.style.height = ht + "px"; return e; };
  const img = (parent, file, x = 0, y = 0, w = null, ht = null) => { const e = h("img", "sh-img", parent); e.src = ART + file; return place(e, x, y, w, ht); };
  const div = (parent, cls, x, y, w, ht) => place(h("div", cls || "sh-abs", parent), x, y, w, ht);
  const txt = (parent, s, box, fs, color = "#fff", align = "") => {
    const e = div(parent, "sh-txt" + (align ? " " + align : ""), box[0], box[1], box[2], box[3]);
    e.textContent = s; e.style.fontSize = fs + "px"; e.style.color = color; return e;
  };
  const fitW = (e, maxW) => { const w = e.scrollWidth; if (w > maxW) e.style.fontSize = (parseFloat(e.style.fontSize) * maxW) / w + "px"; return e; };
  const bump = (q) => Math.sin(Math.PI * K.clamp(q));
  let uid = 0;
  // a Figma panel as SVG, at (x, y) in its parent, scaled to (w, h); the drop shadow is the Figma one (0, 4, r 6)
  function shape(parent, key, x, y, w, ht, fill, shadow) {
    const S = SHAPES[key], kx = w / S.w, ky = ht / S.h;
    const e = div(parent, "sh-shape", x, y, w, ht);
    e.innerHTML = `<svg width="${S.vw * kx}" height="${S.vh * ky}" viewBox="0 0 ${S.vw} ${S.vh}" preserveAspectRatio="none" style="position:absolute;left:${-S.ox * kx}px;top:${-S.oy * ky}px;overflow:visible"><path d="${S.d}" fill="${fill}"/></svg>`;
    if (shadow) e.firstChild.style.filter = `drop-shadow(0 ${4 * ky}px ${3.5 * ky}px ${shadow})`;
    e.setFill = (c) => e.querySelector("path").setAttribute("fill", c);
    return e;
  }
  // the bold halftone (25 %, white) on a panel's right end, top-aligned, clipped to the panel's shape (Tag / Buy Texture)
  // tile = [w, h, alpha] as measured in Figma (default: Missions' rule, the 143 x 144 tile at the panel's height / 103, 25 %)
  function halftone(parent, key, w, ht, tile) {
    if (!TEX.on) return null;
    const S = SHAPES[key], kx = w / S.w, ky = ht / S.h, tw = tile ? tile[0] : ht * 143 / 103, th = tile ? tile[1] : ht * 144 / 103;
    const e = div(parent, "sh-tex", w - tw, 0, tw, th), s = e.style;
    s.backgroundImage = `url(${ART}tex/tex_halftone_bold.png)`; s.backgroundSize = "100% 100%"; s.backgroundRepeat = "no-repeat"; s.opacity = tile ? tile[2] : 0.25;
    e.alpha0 = tile ? tile[2] : 0.25;
    s.webkitMaskImage = s.maskImage = maskURL(S); s.webkitMaskRepeat = s.maskRepeat = "no-repeat";
    s.webkitMaskSize = s.maskSize = `${S.vw * kx}px ${S.vh * ky}px`; s.webkitMaskPosition = s.maskPosition = `${-(w - tw) - S.ox * kx}px ${-S.oy * ky}px`;
    return e;
  }
  const splatEl = (parent, cx, cy, w, ht, deg) => { const e = div(parent, "sh-splat", cx - w / 2, cy - ht / 2, w, ht); e.style.transform = `rotate(${-deg}deg)`; return e; };

  // one animated thing: alpha, offset, scale, turn (SelectedBuy's 2°), hover / press / pop
  function node(el, o = {}) {
    const n = { el, a: K.val(o.a != null ? o.a : 1), dx: K.val(0), dy: K.val(0), s: K.val(1), rot: o.rot || K.val(0), hov: K.val(0), press: K.val(0), pop: K.val(0), dim: K.val(0), popK: o.popK || 0.08, grow: o.grow != null ? o.grow : 0.05, sx: K.val(1) };
    if (o.origin) el.style.transformOrigin = o.origin;
    K.onRender(() => {
      const sc = n.s.v * (1 + n.grow * n.hov.v - 0.06 * n.press.v + n.popK * bump(n.pop.v));
      el.style.opacity = n.a.v * (1 - 0.45 * n.dim.v);
      el.style.transform = `translate(${n.dx.v}px, ${n.dy.v}px) rotate(${-n.rot.v}deg) scale(${sc * n.sx.v}, ${sc})`;
    });
    n.tap = () => { n.press.to(1, 60, "inQuad"); n.press.to(0, 140, "outBack", 60); };
    n.popIt = (ms = 220) => { n.pop.set(0); n.pop.to(1, ms, "outQuad"); };
    return n;
  }

  // ---------- ink: the game's InkSplat language (reference/ui_motion/PLAN.md §2.2), as FinalSettings and Missions ----------
  const PRE = { Splat: [0.2, 1.12, 0.09, 0.23, 24], Panel: [0.6, 1.04, 0.1, 0.24, 4], Stamp: [1.6, 0.96, 0.08, 0.18, 6], Dot: [0, 1.15, 0.06, 0.14, 0] };
  const q4 = (u) => 1 - Math.pow(1 - u, 4), c3 = (u) => 1 - Math.pow(1 - u, 3);
  SH.landS = (t, p) => { const [st, pk, pa, rest] = PRE[p]; if (t <= 0) return st; if (t < pa) return st + (pk - st) * q4(t / pa); if (t < rest) return pk + (1 - pk) * c3((t - pa) / (rest - pa)); return 1; };
  const landTurn = (t, p, sign) => sign * PRE[p][4] * (1 - q4(Math.min(1, Math.max(0, t) / PRE[p][3])));
  let inkSeed = 7;
  const rnd = () => ((inkSeed = (inkSeed * 16807) % 2147483647) / 2147483647);
  function makeFx(root, W, H) {
    const top = div(root, "sh-abs", 0, 0, W, H); top.style.pointerEvents = "none"; top.style.zIndex = 40;
    const k0 = () => root.getBoundingClientRect().width / W;
    const box = (el) => { const R0 = root.getBoundingClientRect(), k = R0.width / W, r = el.getBoundingClientRect(); return { x: (r.left - R0.left) / k, y: (r.top - R0.top) / k, w: r.width / k, h: r.height / k }; };
    function drops(cx, cy, r, n, color, o = {}) {
      const S = INK.size; r *= S; n = Math.max(2, Math.round(n * (0.5 + 0.5 * S)));
      for (let i = 0; i < n; i++) {
        const a = (i / n) * Math.PI * 2 + (rnd() - 0.5) * 0.7, d0 = 0.9 * r, dist = (0.15 + 0.45 * rnd()) * r * (o.spread || 1);
        const size = (o.size || 10) * (0.4 + 0.6 * S) * (0.6 + 0.8 * rnd()), sit = 0.35 + 0.2 * rnd(), t0 = K.t + (o.delay || 0);
        const e = div(top, "sh-drop", 0, 0, size, size); e.style.background = color; e.style.opacity = 0;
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
      const left = o.anchor === "left";
      const cx = (left ? rt.left + 0.12 * rt.height - rp.left : rt.left + rt.width / 2 - rp.left) / k, cy = (rt.top + rt.height / 2 - rp.top) / k;
      const sw = o.fit ? (o.size * rt.width) / k : left ? ((o.size || 1.5) * (INK.size / 0.6) * rt.height) / k : ((o.size || 1.5) * INK.size * Math.max(rt.width, rt.height)) / k;
      const sh = o.fit ? ((o.sizeH || o.size) * rt.height) / k : sw;
      const e = document.createElement("div"); e.className = "sh-ink"; parent.insertBefore(e, before);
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
          sc = SH.landS(u, pre); rot += landTurn(u, pre, sign);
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
      press: live((target, color = INK.green, n = 7, size = 1.5, anchor, o = {}) => { const L = anchor === "left";
        splat(target, color, Object.assign({ kind: "burst", size: L ? size * 1.15 : size, anchor }, o)); const [x, y, r] = pt(target, anchor); drops(x, y, r * size * (L ? 1 : 0.55), n, color); }),
      land: live((target, color = INK.green, o = {}) => {
        if (o.flash) splat(target, o.flashColor || INK.dark, Object.assign({}, o, { kind: "land" }));
        splat(target, color, Object.assign({}, o, { kind: "land", delay: o.flash ? 0.05 * INK.TS : 0, size: (o.size || 1.4) * (o.flash ? 0.97 : 1), sizeH: o.sizeH ? o.sizeH * (o.flash ? 0.97 : 1) : undefined }));
        if (o.drops) { const [x, y, r] = centre(target); drops(x, y, r * (o.size || 1.4) * 0.5, o.drops, color, { delay: 0.04 * INK.TS }); }
      }),
      flick: live((target, color = INK.green, n = 3, anchor) => { const [x, y, r] = pt(target, anchor); drops(x, y, Math.min(r, 70) * 0.9, n, color, { size: 7, spread: 0.6 }); }),
      dot: live((target, color = INK.green, n = 3, size = 2.2, anchor) => { splat(target, color, { kind: "land", preset: "Dot", size, hold: 0.15, fade: 0.3, anchor }); const [x, y, r] = pt(target, anchor); drops(x, y, r * 1.6, n, color, { size: 7 }); }),
      spray: live((x, y, r, n, color = INK.green, delay = 0) => drops(x, y, r, n, color, { delay })),
    };
  }

  // a splat that lands (Stamp) and stays, then dries when told: the FEATURED tag's splat, the buy buttons' selection splats
  function stayingSplat(el, deg) {
    const S = { el, deg, a: K.val(0), dry: K.val(0), t0: -1e9, sign: 1 };
    K.onRender((t) => { const u = (t - S.t0) / INK.TS, sc = INK.on && u >= 0 ? SH.landS(u, "Stamp") : 1, rot = INK.on && u >= 0 ? landTurn(u, "Stamp", S.sign) : 0;
      el.style.transform = `rotate(${-deg + rot}deg) scale(${sc * (1 - 0.15 * S.dry.v)})`; el.style.opacity = S.a.v * (1 - S.dry.v); });
    S.land = (fx, drops = 3) => { S.t0 = K.t; S.sign = rnd() < 0.5 ? -1 : 1; S.a.set(1); S.dry.set(0); const c = fx.box(el); fx.spray(c.x + c.w / 2, c.y + c.h / 2, Math.max(c.w, c.h) * 0.5, drops); };
    S.show = () => { S.t0 = -1e9; S.a.set(1); S.dry.set(0); };
    S.dryOut = (ms = 200) => S.dry.to(1, ms, "inQuad");
    return S;
  }

  // ---------- a buy button: the frame's flat Buy and its SelectedBuy state (turned 2°, the halftone on yellow ones, the
  // CLAIM-style splat on its left end), plus the OWNED state (★ D9, as Missions' CLAIMED) and the WAIT state (prompt open) ----------
  function buyBtn(parent, B, label, white, fx) {
    const [x, y, w, ht] = B.box, tilt = B.tilt || 2;
    const g = div(parent, "sh-abs", x, y, w, ht);
    const art = shape(g, B.shape, 0, 0, w, ht, white ? "#ffffff" : C.yellow, "rgba(0,0,0,.3)");
    const tex = white ? null : halftone(g, B.shape, w, ht, B.tex);
    const ownedArt = shape(g, B.shape, 0, 0, w, ht, C.owned, null); ownedArt.style.opacity = 0;
    let sp = null;
    // the user's 11-04 splat: the price's own yellow, ~1.37 x its height, centred on its left edge, over the art, under the label
    if (SH.SPLATS.on && B.splat) { const [scx, scy, sw, sh2, sdeg] = B.splat; const se = splatEl(g, scx, scy, sw, sh2, sdeg); se.style.background = INK.yellow; sp = stayingSplat(se, sdeg); }
    const lab = txt(g, label, [0, 0, w, ht], B.fs, "#000", "c");
    const done = txt(g, "✓ OWNED", [0, 0, w, ht], B.fs * 0.72, C.ownedLab, "c"); done.style.opacity = 0;
    const selV = K.val(0), owned = K.val(0), wait = K.val(0), rotV = K.val(0), boost = K.val(0);
    K.onRender(() => {   // registered before the node's own render, so the turn is never a frame late
      const s = selV.v, o = owned.v;
      rotV.set(tilt * s * (1 - o));                                 // SelectedBuy: the panel turned 2-2.15° (Figma + = CSS -)
      if (tex) tex.style.opacity = (tex.alpha0 + 0.15 * boost.v) * s * (1 - o);   // Buy Texture: 25 %, 40 % while hovered
      ownedArt.style.opacity = o; art.style.opacity = 1 - o; lab.style.opacity = (1 - o) * (1 - 0.55 * wait.v); done.style.opacity = o;
    });
    const n = node(g, { origin: "50% 50%", rot: rotV, grow: 0.06 });
    Object.assign(n, { art, tex, ownedArt, sp, lab, done, white, selV, owned, wait, boostV: boost, isSel: false, B });
    // M2 hover / pad focus (11-04): every price already rests selected, so a hover boosts it: +6 %, the halftone 25 -> 40 %,
    // and its yellow splat stamps again with 3 droplets
    n.boost = (on) => { if (owned.b > 0.5) on = false; n.hov.to(on ? 1 : 0, 100, "outQuad"); boost.to(on ? 1 : 0, 100, "outQuad"); if (on && sp && SH.SELECT.on && n.isSel) sp.land(fx, 3); };
    // select / deselect (hover, pad focus, ★ D7 rest): turn 0.14 s Back Out, halftone 0.10 s, splat lands (Stamp + 3 drops) / dries 0.20 s
    n.select = (on, quiet) => {
      if (n.owned.b > 0.5) on = false;
      if (on === n.isSel) return; n.isSel = on;
      if (on) { n.selV.to(1, 140, "outBack"); if (sp && SH.SELECT.on) { if (quiet) sp.show(); else sp.land(fx, 3); } }
      else { n.selV.to(0, 100, "outQuad"); if (sp) sp.dryOut(200); }
    };
    return n;
  }

  // a tag (EPIC / NEW / POPULAR / BEST VALUE / FEATURED / LEGENDARY / the section headers): its shape + its label
  function tagEl(parent, key, x, y, fs, kk = 1) {
    const [label, shp, fill, col] = TAGS[key], S = SHAPES[shp];
    const g = div(parent, "sh-abs", x, y, S.w * kk, S.h * kk);
    shape(g, shp, 0, 0, S.w * kk, S.h * kk, fill, fill === C.tagYellow ? "rgba(255,194,74,.35)" : fill === C.pink ? "rgba(243,73,110,.35)" : "rgba(232,26,216,.35)");
    txt(g, label, [0, 0, S.w * kk, S.h * kk], fs, col, "c");
    return node(g, { origin: "0% 50%", popK: 0.12 });
  }

  // ---------- one card (DAILY DEALS / CURRENCY PACKS): the card picture, its tag, name, subtitle and buy button ----------
  // the user's layered card (11-04): plate (the darker back), then the face group (face colour + its 2 px shadow, the #151515
  // shade fading in towards the bottom, the item art), then tag, name, subtitle and the price. The face group can lift off the
  // plate (hover) and press into it (click): the plate's edge is what shows the depth.
  function buildCard(layer, d, slot, G, fx, isPack) {
    const [x, y, w, ht] = slot.box, CG = G.card, [plateC, faceC] = CARDCOL[slot.col];
    const el = div(layer, "sh-abs", x, y, w, ht);
    shape(el, "plate", 0, 0, w, ht, plateC, null);
    const fg = div(el, "sh-abs", 0, 0, w, ht);
    const [fx0, fy0, fw, fh] = CG.face;
    shape(fg, "face", fx0, fy0, fw, fh, faceC, "rgba(0,0,0,.3)");
    const shade = div(fg, "sh-abs", fx0, fy0, fw, fh), SS = SHAPES.shade, ss = shade.style;
    ss.background = "linear-gradient(180deg, rgba(21,21,21,0) 2%, rgba(21,21,21,.15) 17%, rgba(21,21,21,.43) 42%, rgba(21,21,21,.67) 62%, rgba(21,21,21,.99) 84%, #151515 87%)";
    ss.webkitMaskImage = ss.maskImage = maskURL(SS); ss.webkitMaskRepeat = ss.maskRepeat = "no-repeat";
    ss.webkitMaskSize = ss.maskSize = `${(SS.vw * fw) / SS.w}px ${(SS.vh * fh) / SS.h}px`;
    const itemG = div(fg, "sh-abs", CG.item[0], CG.item[1], CG.item[2], CG.item[3]);
    const itemImg = img(itemG, d.art, 0, 0, CG.item[2], CG.item[3]);
    const item = node(itemG, { origin: "50% 100%", popK: 0.1 });
    const face = node(fg);
    const tagHold = div(el, "sh-abs", 0, 0);
    const tag0 = G.board ? [19.1, 12] : [8 * G.u, 9 * G.u];
    const mkTag = (key) => { tagHold.innerHTML = ""; if (!key) return null; const [tx, ty] = slot.tag || tag0; return tagEl(tagHold, key, tx, ty, G.tagFs, G.board ? 1 : G.tagScale); };
    const tagN = mkTag(d.tag);
    const name = txt(el, d.name, slot.name, G.nameFs, "#fff", "c"), sub = txt(el, d.sub, slot.sub, G.subFs, C.sub, "c");
    const buy = buyBtn(el, Object.assign({ fs: G.buyFs }, CG.buy), d.price, false, fx);
    const n = node(el, { origin: "50% 50%" });
    Object.assign(n, { d, art: itemImg, itemEl: itemG, item, face, name, sub, buy, tagN, x, y, w, h: ht, isPack });
    n.setContent = (nd) => { itemImg.src = ART + nd.art; name.textContent = nd.name; sub.textContent = nd.sub; n.tagN = mkTag(nd.tag); n.d = Object.assign({}, n.d, nd); };
    // M2 hover / pad focus: the face lifts off its plate (-3, -3), the item rises 6 px and grows 4 %, the price boosts; 0.12 s Quad Out
    n.hoverOn = (on) => { if (buy.owned.b > 0.5) { face.dx.to(0, 120, "outQuad"); face.dy.to(0, 120, "outQuad"); return; }
      face.dx.to(on ? -3 : 0, 120, "outQuad"); face.dy.to(on ? -3 : 0, 120, "outQuad"); item.dy.to(on ? -6 : 0, 120, "outQuad"); item.s.to(on ? 1.04 : 1, 120, "outQuad"); buy.boost(on); };
    // M3 press: the face presses into the plate (+3, +3; 0.06 s Quad In, then back 0.14 s Back Out) and the item squashes
    n.pressIn = () => { const lx = face.dx.b, ly = face.dy.b; face.dx.to(3, 60, "inQuad"); face.dy.to(3, 60, "inQuad"); face.dx.to(lx, 140, "outBack", 60); face.dy.to(ly, 140, "outBack", 60); item.tap(); };
    return n;
  }

  // ---------- the Featured card ----------
  function buildFeatured(layer, G, fx) {
    const F = G.F, [x, y, w, ht] = F.box, d = D.featured;
    const g = div(layer, "sh-abs", x, y, w, ht);
    const art = img(g, d.art, F.art[0], F.art[1], F.art[2], F.art[3]);
    const onBorder = SH.SPLATS.on ? splatEl(g, F.onBorder[0], F.onBorder[1], F.onBorder[2], F.onBorder[3], F.onBorder[4]) : null;
    const parts = {};
    // FEATURED tag: its splat behind its left end (Splat Tag 1613:54), the halftone on its right end (Tag Texture 1613:57)
    const T = F.tag, tg = div(g, "sh-abs", T.box[0], T.box[1], T.box[2], T.box[3]);
    const tagSplat = SH.SPLATS.on && SH.TAGFX.on ? stayingSplat(splatEl(tg, T.splat[0], T.splat[1], T.splat[2], T.splat[2], T.splat[3]), T.splat[3]) : null;
    shape(tg, "t176", 0, 0, T.box[2], T.box[3], C.pink, "rgba(243,73,110,.35)");
    if (SH.TAGFX.on) halftone(tg, "t176", T.box[2], T.box[3]);
    txt(tg, "FEATURED", [0, 0, T.box[2], T.box[3]], T.fs, "#fff", "c");
    parts.tag = node(tg, { origin: "0% 50%", popK: 0.12 }); parts.tagSplat = tagSplat;
    const title = div(g, "sh-abs", 0, 0);
    txt(title, d.name, F.name, F.name[4], "#fff");
    parts.title = node(title);
    const subG = div(g, "sh-abs", 0, 0); txt(subG, d.sub, F.sub, F.sub[4], C.gold); parts.sub = node(subG);
    const R = F.rarity, rg = div(g, "sh-abs", R.box[0], R.box[1], R.box[2], R.box[3]);
    shape(rg, "t176", 0, 0, R.box[2], R.box[3], C.legend, "rgba(255,193,42,.35)");
    txt(rg, d.rarity, [0, 0, R.box[2], R.box[3]], R.fs, "#fff", "c");
    parts.rarity = node(rg, { origin: "0% 50%", popK: 0.12 });
    const inclG = div(g, "sh-abs", 0, 0);
    const incl = txt(inclG, d.incl, F.incl, F.incl[4], C.incl, F.inclWrap ? "wrap" : "");
    parts.incl = node(inclG);
    // the timer pill (ENDS IN …) and the price block (3,600 struck through, the -30% sticker, the buy button)
    const TM = F.timer, tmG = div(g, "sh-abs", 0, 0);
    const pill = div(tmG, "sh-pill", TM.pill[0], TM.pill[1], TM.pill[2], TM.pill[3]);
    const ck = div(tmG, "sh-abs", TM.clock[0] - 1.35 * TM.clock[2] / 19.76, TM.clock[1] - 1.35 * TM.clock[2] / 19.76, 23 * TM.clock[2] / 19.76, 23 * TM.clock[2] / 19.76);
    ck.innerHTML = `<svg width="100%" height="100%" viewBox="0 0 23 23"><path d="M11.2316 21.1116C16.6881 21.1116 21.1116 16.6881 21.1116 11.2316C21.1116 5.77499 16.6881 1.35156 11.2316 1.35156C5.77499 1.35156 1.35156 5.77499 1.35156 11.2316C1.35156 16.6881 5.77499 21.1116 11.2316 21.1116Z" fill="none" stroke="#F5B83A" stroke-width="2.704"/><path d="M11.2266 5.51172V11.7517L14.8666 13.8317" fill="none" stroke="#F5B83A" stroke-width="2.704"/></svg>`;
    const endsA = txt(tmG, d.ends, TM.lab, TM.lab[4], "#fff"), endsB = txt(tmG, "", TM.lab, TM.lab[4], "#fff"); endsB.style.opacity = 0;
    parts.timer = node(tmG); parts.ends = { A: endsA, B: endsB, roll: K.val(0) };
    // round 5 (11-04): the buy button, then the old price as one tag (3,600 + strike) on its top-right corner, turned
    // SH.OLDTAG.tilt about its centre and drawn over the button; the -30% sticker stays on the top-left corner, on top
    const buy = buyBtn(g, F.buy, d.price, false, fx);
    const OT = F.oldTag, priceG = div(g, "sh-abs", OT.c[0] - OT.w / 2, OT.c[1] - OT.h / 2, OT.w, OT.h);
    const old = div(priceG, "sh-old", OT.text[0], OT.text[1], OT.text[2], OT.text[3]); old.textContent = d.old; old.style.fontSize = OT.fs + "px";
    const strike = div(priceG, "sh-abs", OT.strike[0], OT.strike[1], OT.strike[2], OT.strike[3]); strike.style.background = C.old; strike.style.transformOrigin = "0 50%";
    parts.price = node(priceG, { origin: "50% 50%", rot: K.val(SH.OLDTAG.tilt), popK: 0.14 }); parts.strikeV = K.val(1);
    K.onRender(() => { strike.style.transform = `scaleX(${parts.strikeV.v})`; });
    const DS = F.disc, dg = div(g, "sh-abs", DS.box[0], DS.box[1], DS.box[2], DS.box[3]);
    shape(dg, "disc", 0, 0, DS.box[2], DS.box[3], C.pink, null);
    const dl = txt(dg, d.off, [DS.lab[0] - 30, DS.lab[1] - 13, 60, 26], DS.fs, "#fff", "c"); dl.style.transform = "rotate(-2deg)";
    parts.disc = node(dg, { origin: "50% 50%", popK: 0.14 });
    const n = node(g); Object.assign(n, { art, parts, buy, onBorder, incl, x, y, w, h: ht });
    return n;
  }

  // ---------- the screen ----------
  // opts: { mode: pc|console|ultrawide|phone|tablet, W, H, closed, safeScale }
  SH.build = (parent, opts) => {
    const mode = opts.mode || "pc", W = opts.W || 1920, H = opts.H || 1080, touch = mode === "phone" || mode === "tablet";
    const G = touch ? touchGeom(W, H, mode) : BOARD;
    const scr = div(parent, "sh-screen", 0, 0, W, H);
    const bgImg = img(scr, "bg_shop.jpg", 0, 0, W, H); bgImg.style.objectFit = "cover";   // Base Color #C05CFF + Pattern (FinalShop)
    let root, bs = 1, bx = 0, by = 0, ext = 0;
    if (G.board) {
      bs = Math.min(W / 1920, H / 1080) * (opts.safeScale || 1);
      bx = (W - 1920 * bs) / 2; by = (H - 1080 * bs) / 2; ext = bx / bs;
      root = div(scr, "sh-board", 0, 0, 1920, 1080);
      root.style.transform = `translate(${bx}px, ${by}px) scale(${bs})`;
    } else { root = div(scr, "sh-abs", 0, 0, W, H); root.style.transformOrigin = "50% 50%"; }
    const ui = { mode, G, scr, root, W, H, bs, touch };
    const fx = makeFx(root, G.board ? 1920 : W, G.board ? 1080 : H); ui.fx = fx;
    const A = (ui.A = { all: K.val(1), allS: K.val(1), bg: K.val(1) });
    // edge pins (★ D13, as Missions D11): on 21:9 BACK sticks to the left edge and the coins / gems to the right; the shop stays centred
    const pinL = opts.safeScale ? 0 : -ext, pinR = opts.safeScale ? 0 : ext;
    // touch: everything between the counters and BACK sits in one strip that scrolls sideways (M11), with soft ends (E8)
    let strip = root, stripClip = null;
    const scrollV = K.val(0);
    if (!G.board) {
      stripClip = div(root, "sh-clip", 0, G.stripY[0], W, G.stripY[1] - G.stripY[0]);
      const m = "linear-gradient(90deg, transparent 0, #000 22px, #000 calc(100% - 30px), transparent 100%)";
      stripClip.style.webkitMaskImage = stripClip.style.maskImage = m;
      strip = div(stripClip, "sh-abs", 0, -G.stripY[0], G.contentW, H);
      K.onRender(() => { strip.style.transform = `translateX(${-scrollV.v}px)`; });
    }
    const layer = (parent, x = 0) => div(parent, "sh-abs", x, 0);
    const behindL = layer(strip), mainL = layer(strip), leftL = layer(root, pinL), rightL = layer(root, pinR);
    // corner splats behind the deals grid (§5d: Splats Behind 1613:47), still: they arrive with the background
    if (SH.SPLATS.on) G.behind.forEach(([cx, cy, w, h2, deg]) => splatEl(behindL, cx, cy, w, h2, deg));

    // the Featured card
    const feat = buildFeatured(mainL, G, fx); ui.feat = feat;

    // section headers + REFRESH IN
    const heads = {};
    for (const [k, Hd] of Object.entries(G.heads)) {
      const g = div(mainL, "sh-abs", Hd.box[0], Hd.box[1], Hd.box[2], Hd.box[3]);
      const hs = SH.SPLATS.on ? stayingSplat(splatEl(g, 0.075 * Hd.box[3] * 1.0 + 4, Hd.box[3] / 2, 1.43 * Hd.box[3], 1.43 * Hd.box[3], 9), 9) : null;   // the "+" point (★ D11)
      shape(g, "h289", 0, 0, Hd.box[2], Hd.box[3], C.hdr, "rgba(0,0,0,.35)");
      txt(g, Hd.label, [0, 0, Hd.box[2], Hd.box[3]], Hd.fs, C.hdrLab, "c");
      heads[k] = Object.assign(node(g, { origin: "0% 50%", popK: 0.1 }), { splat: hs });
    }
    const rfX = 80;   // FredokaOne is ~6 % wider than Fredoka Bold: the right-aligned line grows to the left
    const rfG = div(mainL, "sh-clip", G.refresh[0] - rfX, G.refresh[1] - 4, G.refresh[2] + rfX, G.refresh[3] + 8);
    const rfA = txt(rfG, D.refresh, [0, 4, G.refresh[2] + rfX, G.refresh[3]], G.refresh[4], C.refresh, "r");
    const rfB = txt(rfG, "", [0, 4, G.refresh[2] + rfX, G.refresh[3]], G.refresh[4], C.refresh, "r"); rfB.style.opacity = 0;
    const refresh = Object.assign(node(rfG), { A: rfA, B: rfB, roll: K.val(0) });
    K.onRender(() => {
      for (const R of [refresh, feat.parts.ends]) { const r = R.roll.v, hh = 26; R.A.style.transform = `translateY(${-r * hh}px)`; R.A.style.opacity = 1 - r; R.B.style.transform = `translateY(${(1 - r) * hh}px)`; R.B.style.opacity = r; }
    });

    // the cards
    const deals = D.deals.map((d, i) => buildCard(mainL, d, G.cards.deals[i], G, fx, false));
    const packs = D.packs.map((d, i) => buildCard(mainL, d, G.cards.packs[i], G, fx, true));
    const cards = deals.concat(packs);
    ui.deals = deals; ui.packs = packs;

    // currency (coins + gems, each with its "+"), as LobbyHUDNewPolished / Missions
    const curs = {};
    for (const [k, Cg] of Object.entries(G.cur)) {
      const g = div(rightL, "sh-abs", 0, 0);
      div(g, "sh-holder", ...Cg.hold);
      const ic = img(g, Cg.icon[4], Cg.icon[0], Cg.icon[1], Cg.icon[2], Cg.icon[3]);
      const num = txt(g, "", [Cg.num[0], Cg.num[1], Cg.num[2], Cg.num[3]], Cg.num[4], "#fff", "c");
      const pg = div(g, "sh-abs", ...Cg.plus); img(pg, k === "coin" ? "plus_coin.png" : "plus_gem.png", 0, 0, Cg.plus[2], Cg.plus[3]);
      const plus = node(pg, { origin: "50% 50%" });
      const pS = SH.SPLATS.on ? stayingSplat(splatEl(pg, Cg.plus[2] / 2, Cg.plus[3] / 2, 1.6 * Cg.plus[3], 1.6 * Cg.plus[3], 9), 9) : null;
      if (pS) pg.insertBefore(pS.el, pg.firstChild);
      const v = K.val(k === "coin" ? D.coins : D.gems);
      const plusTxt = div(g, "sh-plus", Cg.icon[0] + Cg.icon[2] * 0.2, Cg.hold[1] + Cg.hold[3] + 6); plusTxt.style.fontSize = Cg.num[4] * 0.9 + "px"; plusTxt.style.opacity = 0;
      curs[k] = Object.assign(node(g), { icon: ic, num, plus, plusSplat: pS, v, bumpV: K.val(0), plusTxt, pt: K.val(0) });
      ic.style.transformOrigin = "50% 50%";
      K.onRender(() => { num.textContent = K.fmt(v.v); ic.style.transform = `scale(${1 + 0.18 * bump(curs[k].bumpV.v)})`; num.style.transform = `scale(${1 + 0.08 * bump(curs[k].bumpV.v)})`;
        const p = curs[k].pt.v; plusTxt.style.opacity = p > 0 && p < 1 ? Math.min(1, p * 6) * (1 - Math.max(0, (p - 0.6) / 0.4)) : 0; plusTxt.style.transform = `translateY(${-22 * c3(p)}px)`; });
    }

    // BACK
    const BK = G.back.box, backG = div(leftL, "sh-abs", BK[0], BK[1], BK[2], BK[3]);
    const backSplat = SH.SPLATS.on ? stayingSplat(splatEl(backG, 0.075 * BK[3], BK[3] / 2, 1.43 * BK[3], 1.43 * BK[3], 9), 9) : null;
    shape(backG, "back", 0, 0, BK[2], BK[3], C.red, null);
    txt(backG, "BACK", [0, 0, BK[2], BK[3]], G.back.fs, "#fff", "c");
    const back = node(backG, { origin: "50% 50%" });

    // touch scroll bar under the strip
    let bar = null;
    if (!G.board) {
      bar = div(root, "sh-scrollbar", 0, G.stripY[1] + 2, 40, 6 * G.u);
      K.onRender(() => { const vis = W, tot = G.contentW, ww = Math.max(40, (vis * vis) / tot) - 20;
        bar.style.width = ww + "px"; bar.style.left = 10 + (G.maxScroll ? (scrollV.v / G.maxScroll) * (W - ww - 20) : 0) + "px"; bar.style.opacity = G.maxScroll ? 0.8 * A.all.v : 0; });
    }

    // console glyphs: B on BACK, Y on the Featured card (Inspect, ★ D8); A follows the focus ring
    const glyphs = [];
    if (mode === "console") {
      const gly = (parent, t, x, y, sz, col) => { const g = div(parent, "sh-glyph", x, y, sz, sz); g.style.background = col; g.style.fontSize = sz * 0.5 + "px"; g.textContent = t; glyphs.push(g); return g; };
      gly(leftL, "B", BK[0] + BK[2] + 14, BK[1] + 20, 44, "#d8344e");
    }
    const ring2 = div(root, "sh-ring", 0, 0, 10, 10); ring2.style.opacity = 0; ring2.style.zIndex = 50;
    const FR = { x: K.val(0), y: K.val(0), w: K.val(10), h: K.val(10), a: K.val(0) };
    K.onRender(() => { place(ring2, FR.x.v - 8, FR.y.v - 8, FR.w.v + 16, FR.h.v + 16); ring2.style.opacity = FR.a.v * A.all.v; });

    // Roblox's own purchase prompt (Roblox draws it; centred on the screen, its own quick fade + scale)
    const pk = Math.min(W / 1920, H / 1080) * (touch ? (mode === "phone" ? 1.62 : 1.18) : 1);
    const dim = div(scr, "rbx-dim", 0, 0, W, H); dim.style.zIndex = 70;
    const pw = 470 * pk, phh = 360 * pk, pr = div(scr, "rbx-prompt", (W - pw) / 2, (H - phh) / 2, pw, phh); pr.style.zIndex = 71;
    const prT = div(pr, "rbx-title", 0, 24 * pk); prT.style.fontSize = 28 * pk + "px"; prT.textContent = "Buy item";
    const thumb = div(pr, "rbx-thumb", pw / 2 - 64 * pk, 72 * pk, 128 * pk, 128 * pk);
    const thumbImg = img(thumb, "pack_500.png", 0, 0, 128 * pk, 128 * pk); thumbImg.style.objectFit = "cover"; thumbImg.style.objectPosition = "50% 20%";
    const prN = div(pr, "rbx-name", 0, 212 * pk); prN.style.fontSize = 21 * pk + "px";
    const prP = div(pr, "rbx-price", 0, 244 * pk); prP.style.fontSize = 22 * pk + "px";
    const ROBUX = (s) => `<svg width="${s}" height="${s}" viewBox="0 0 24 24"><path d="M12 1.5 21.1 6.75v10.5L12 22.5 2.9 17.25V6.75Z" fill="none" stroke="#fff" stroke-width="2.6" stroke-linejoin="round"/><rect x="8.4" y="8.4" width="7.2" height="7.2" rx="1.2" fill="none" stroke="#fff" stroke-width="2.4"/></svg>`;
    const bC = div(pr, "rbx-btn cancel", 24 * pk, phh - 78 * pk, pw / 2 - 32 * pk, 54 * pk); bC.style.fontSize = 21 * pk + "px"; bC.textContent = "Cancel";
    const bB = div(pr, "rbx-btn buy", pw / 2 + 8 * pk, phh - 78 * pk, pw / 2 - 32 * pk, 54 * pk); bB.style.fontSize = 21 * pk + "px"; bB.textContent = "Buy";
    const spin = div(pr, "rbx-spin", pw / 2 - 18 * pk, 270 * pk, 36 * pk, 36 * pk); spin.style.opacity = 0;
    const PR = { a: K.val(0), s: K.val(0.95), spin: K.val(0), bPress: K.val(0), cPress: K.val(0) };
    K.onRender((t) => { dim.style.opacity = PR.a.v; pr.style.opacity = PR.a.v; pr.style.transform = `scale(${PR.s.v})`; dim.style.display = pr.style.display = PR.a.v < 0.01 ? "none" : "block";
      spin.style.opacity = PR.spin.v; spin.style.transform = `rotate(${t * 540}deg)`; bB.style.opacity = bC.style.opacity = 1 - PR.spin.v;
      bB.style.transform = `scale(${1 - 0.06 * PR.bPress.v})`; bC.style.transform = `scale(${1 - 0.06 * PR.cPress.v})`; prP.style.opacity = 1 - PR.spin.v; });
    ui.promptEl = { buy: bB, cancel: bC };

    // the whole screen (close fades and dries everything, the ink included)
    K.onRender(() => {
      root.style.opacity = A.all.v; scr.style.opacity = 1;
      bgImg.style.opacity = A.bg.v;
      root.style.transform = G.board ? `translate(${bx + bs * 960 * (1 - A.allS.v)}px, ${by + bs * 540 * (1 - A.allS.v)}px) scale(${bs * A.allS.v})` : `scale(${A.allS.v})`;
      behindL.style.opacity = A.bg.v;
      fx.top.style.opacity = A.all.v;
      for (const g of glyphs) g.style.opacity = A.all.v * A.bg.v;
    });

    // ---------- lookups for demos ----------
    ui.el = { back: backG, coinPlus: curs.coin.plus.el, gemPlus: curs.gem.plus.el, coin: curs.coin.icon, gem: curs.gem.icon, featBuy: feat.buy.el, feat: feat.el,
      deal: (i) => deals[i].el, dealBuy: (i) => deals[i].buy.el, pack: (i) => packs[i].el, packBuy: (i) => packs[i].buy.el, head: (k) => heads[k].el };
    ui.nodes = { back, curs, feat, deals, packs, heads, refresh };
    const rootXY = (el) => { const b = fx.box(el); return [b.x, b.y, b.w, b.h]; };
    ui.rootXY = rootXY;
    // ★ D7 (11-04): every price rests in its SelectedBuy look, as the user's frame shows; SH.REST.all = false keeps only the Featured one
    const restSel = (quiet = true) => { if (SH.REST.all) { feat.buy.select(true, quiet); cards.forEach((c) => c.buy.select(true, quiet)); } };

    // ---------- M1 open (after the SPAWN wipe reveals): the Mamba pace, 35-50 ms steps, ~0.75 s in all ----------
    const FP = feat.parts;
    if (opts.closed) {
      feat.dx.set(-70); feat.a.set(0);
      [FP.tag, FP.title, FP.sub, FP.rarity, FP.incl, FP.timer, FP.price].forEach((p) => { p.a.set(0); p.dy.set(-10); });
      FP.tag.s.set(0.8); FP.rarity.s.set(0.8); FP.disc.a.set(0); FP.disc.s.set(0.6); FP.strikeV.set(0); FP.price.rot.set(0); feat.buy.s.set(0.8); feat.buy.a.set(0);
      if (FP.tagSplat) FP.tagSplat.a.set(0);
      Object.values(heads).forEach((hd) => { hd.a.set(0); hd.dx.set(-30); });
      refresh.a.set(0);
      cards.forEach((c) => { c.a.set(0); c.dy.set(-14); c.buy.s.set(0.8); c.item.a.set(0); c.item.s.set(0.8); c.face.dx.set(-4); c.face.dy.set(-4); if (c.tagN) { c.tagN.s.set(0.8); c.tagN.a.set(0); } });
      Object.values(curs).forEach((c) => { c.a.set(0); c.dy.set(-18); });
      back.a.set(0); back.dx.set(-46);
      A.all.set(1); A.bg.set(0);
    } else {
      if (FP.tagSplat) FP.tagSplat.show();
      restSel();
    }
    ui.open = (t) => {
      K.at(t, () => {
        // the Featured card slides in from the left; its texts stack in 30 ms apart; the price comes last
        feat.dx.to(0, 220, "outCubic"); feat.a.to(1, 160, "outQuad");
        FP.tag.a.to(1, 120, "outQuad", 100); FP.tag.dy.to(0, 150, "outCubic", 100); FP.tag.s.to(1, 180, "outBack", 100);
        [[FP.title, 130], [FP.sub, 160], [FP.incl, 220], [FP.timer, 250], [FP.price, 280]].forEach(([p, d]) => { p.a.to(1, 150, "outQuad", d); p.dy.to(0, 150, "outCubic", d); });
        FP.rarity.a.to(1, 120, "outQuad", 190); FP.rarity.dy.to(0, 150, "outCubic", 190); FP.rarity.s.to(1, 180, "outBack", 190);
        FP.price.rot.to(SH.OLDTAG.tilt, 220, "outBack", 280);                              // E13 (round 5): the 3,600 tag tips onto the price's corner
        FP.strikeV.to(1, 180, "outCubic", 330);                                            // E4: the strike draws across 3,600
        FP.disc.a.to(1, 100, "outQuad", 380); FP.disc.s.to(1, 220, "outBack", 380);        // the -30% sticker stamps (I9)
        feat.buy.a.to(1, 120, "outQuad", 300); feat.buy.s.to(1, 220, "outBack", 300);
        // sections: headers slide in, then the cards drop in 35 ms apart (your 10-15 "list dropdown"), tags + buttons pop after each
        heads.deals.a.to(1, 150, "outQuad", 80); heads.deals.dx.to(0, 150, "outCubic", 80);
        heads.packs.a.to(1, 150, "outQuad", 200); heads.packs.dx.to(0, 150, "outCubic", 200);
        refresh.a.to(1, 150, "outQuad", 200);
        // each card (11-04 layers): it drops in; its face settles onto the plate (-4, -4 -> 0); the item pops; the tag, then the
        // price pops and turns into its SelectedBuy look as its yellow splat lands (Stamp + 3 droplets)
        cards.forEach((c, i) => {
          const d = (i < 3 ? 120 : 240) + 35 * (i % 3);
          c.a.to(1, 150, "outQuad", d); c.dy.to(0, 150, "outCubic", d);
          c.face.dx.to(0, 160, "outCubic", d + 40); c.face.dy.to(0, 160, "outCubic", d + 40);
          c.item.a.to(1, 120, "outQuad", d + 80); c.item.s.to(1, 200, "outBack", d + 80);
          if (c.tagN) { c.tagN.a.to(1, 100, "outQuad", d + 100); c.tagN.s.to(1, 180, "outBack", d + 100); }
          c.buy.s.to(1, 180, "outBack", d + 120);
          if (SH.REST.all) K.after(d + 160, () => c.buy.select(true, !INK.on));
        });
        Object.values(curs).forEach((c, i) => { c.a.to(1, 160, "outQuad", 100 + 50 * i); c.dy.to(0, 160, "outCubic", 100 + 50 * i); });
        back.a.to(1, 150, "outQuad", 300); back.dx.to(0, 150, "outCubic", 300);
      });
      // I1: two splats land behind the Featured card (darker green, then green) and peek out of its edges; the FEATURED tag's
      // splat lands with the tag; the Featured buy (★ D7: it rests selected) lands its splat as it pops in (as Missions' I11)
      K.at(t + 0.02, () => { fx.land(feat.art, INK.green, { fit: true, size: 1.07, sizeH: 1.06, flash: true, preset: "Panel", hold: 0.25, fade: 0.4, parent: feat.el, before: feat.art }); });
      K.at(t + 0.12, () => { if (FP.tagSplat) FP.tagSplat.land(fx, 6); });
      if (SH.REST.all) K.at(t + 0.36, () => feat.buy.select(true, !INK.on));   // round 2 only: the Featured price turned in on open
      K.at(t + 0.44, () => { if (INK.on) fx.land(FP.disc.el, INK.pink, { preset: "Stamp", size: 1.2, hold: 0.15, fade: 0.3, drops: 5 }); });
    };

    // ---------- M9 close: the cards fold up from the bottom (20 ms apart), then everything fades + shrinks, the ink dries ----------
    ui.close = (t) => {
      K.at(t, () => {
        const its = cards.slice().reverse().concat([feat]);
        its.forEach((r, i) => { r.a.to(0, 90, "inQuad", 20 * i); r.dy.to(-10, 90, "inQuad", 20 * i); });
        const d = 20 * its.length + 40;
        A.all.to(0, 200, "inCubic", d); A.allS.to(0.985, 200, "inCubic", d); A.bg.to(0, 220, "inCubic", d);
      });
    };

    // ---------- M4 select (hover / pad focus): the buy turns 2°, its halftone fades in, its splat lands (I2) ----------
    const all = { feat: feat.buy };
    deals.forEach((c, i) => (all["d" + i] = c.buy)); packs.forEach((c, i) => (all["p" + i] = c.buy));
    // M2 hover / pad focus (11-04): the card lifts off its plate, its item rises, its price boosts (the Featured: its price boosts)
    let hovered = null;
    const cardOf = (key) => (!key || key === "feat" ? null : key[0] === "d" ? deals[+key[1]] : packs[+key[1]]);
    const setHover = (key) => {
      if (hovered === key) return;
      if (hovered) { const c = cardOf(hovered); if (c) c.hoverOn(false); else feat.buy.boost(false); }
      if (key) { const c = cardOf(key); if (c) c.hoverOn(true); else feat.buy.boost(true); }
      hovered = key;
    };
    ui.select = (t, key) => K.at(t, () => setHover(key));
    const side = () => (SH.CLICK.left ? "left" : undefined);
    // hover on the other buttons (BACK, "+"): grow 5 %, their selection splat lands at the left end ("+" centred), as Missions
    ui.hover = {
      back: (on) => { back.hov.to(on ? 1 : 0, 100, "outQuad"); if (backSplat && SH.SELECT.on) { if (on) backSplat.land(fx, 3); else backSplat.dryOut(); } },
      plus: (k, on) => { const c = curs[k]; c.plus.hov.to(on ? 1 : 0, 100, "outQuad"); if (c.plusSplat && SH.SELECT.on) { if (on) c.plusSplat.land(fx, 3); else c.plusSplat.dryOut(); } },
    };
    // M3 press: squash 0.94 (0.06 s) then back (0.14 s Back Out), the click splat bursts from the left end (I3)
    ui.press = {
      back: () => { back.tap(); fx.press(backG, INK.red, 7, 1.5, side()); },
      buy: (key) => { const b = all[key], c = cardOf(key); if (c) c.pressIn(); b.tap(); fx.press(b.el, INK.yellow, 7, 1.5, side()); },
      plus: (k) => { curs[k].plus.tap(); fx.press(curs[k].plus.el, k === "coin" ? INK.gold : INK.blue, 6, 2.2); },
    };

    // ---------- M5 buy: press -> Roblox's prompt -> Buy (or Cancel) -> granted: burst, gems fly / OWNED ----------
    const itemOf = (key) => { if (key === "feat") return { name: "CHRONOS · DARK EVO. SKIN", art: D.featured.art, price: "2,500", pos: "68% 45%", fit: "cover", bg: "#393b3d" };
      const c = cardOf(key); return { name: c.d.name, art: c.d.art, price: "2,500", pos: "50% 50%", fit: "contain", bg: CARDCOL[c.d.col != null ? c.d.col : 0][1] }; };
    // the click (11-04, the user): the price squashes and bursts, then turns into its SelectedBuy look (tilt, halftone, its yellow
    // splat stamps with 3 droplets: I14) and stays so while Roblox's prompt is open
    ui.buyPress = (t, key) => K.at(t, () => { ui.press.buy(key); all[key].wait.to(1, 120, "outQuad"); if (SH.CLICKSEL.on) all[key].select(true, !INK.on); });
    const unclick = (key) => { if (SH.CLICKSEL.on && !SH.REST.all) all[key].select(false); };
    ui.promptOpen = (t, key) => K.at(t, () => { const it = itemOf(key); thumbImg.src = ART + it.art; thumbImg.style.objectPosition = it.pos; thumbImg.style.objectFit = it.fit; thumb.style.background = it.bg; prN.textContent = it.name;
      prP.innerHTML = ROBUX(22 * pk) + `<span>${it.price}</span>`; PR.spin.set(0); PR.a.set(0); PR.s.set(0.95); PR.a.to(1, 150, "outQuad"); PR.s.to(1, 180, "outCubic"); });
    ui.promptBuy = (t) => { K.at(t, () => { PR.bPress.to(1, 60, "inQuad"); PR.bPress.to(0, 140, "outQuad", 60); PR.spin.to(1, 120, "outQuad", 100); }); };
    ui.promptCancel = (t, key) => { K.at(t, () => { PR.cPress.to(1, 60, "inQuad"); PR.cPress.to(0, 140, "outQuad", 60); PR.a.to(0, 150, "inQuad", 120); all[key].wait.to(0, 150, "outQuad", 150); });
      K.at(t + 0.27, () => unclick(key)); };   // cancelled: back to flat (0.10 s Quad Out), the splat dries (0.20 s Quad In)
    ui.promptClose = (t) => K.at(t, () => { PR.a.to(0, 150, "inQuad"); });
    // granted (ProcessReceipt done): I5 big burst; packs send gems to the counter (E6 + E7); items turn ✓ OWNED (★ D9)
    ui.granted = (t, key) => {
      K.at(t, () => { const b = all[key]; b.wait.to(0, 120, "outQuad"); fx.press(b.el, INK.yellow, 10, 1.8, side()); fx.dot(b.el, INK.green, 4, 1.4, side()); });
      if (key[0] === "p") { const c = packs[+key[1]]; K.at(t + 0.08, () => { c.item.popIt(240); flyGems(c); unclick(key); }); }   // a pack can be bought again: back to flat
      else K.at(t + 0.08, () => { const b = all[key], c = cardOf(key); if (c) { c.hoverOn(false); c.item.popIt(260); } b.boost(false); b.owned.to(1, 140, "outQuad"); if (b.sp) b.sp.dryOut(300); b.isSel = false; b.selV.to(0, 120, "outQuad"); });
    };
    function flyGems(card) {
      const [sx, sy, sw, sh] = rootXY(card.art), target = curs.gem, [tx, ty, tw, th] = rootXY(target.icon);
      const n = 5, per = card.d.gems / n;
      target.plusTxt.textContent = "+" + K.fmt(card.d.gems);
      for (let k = 0; k < n; k++) {
        const e = img(fx.top, "rw_gem.png", 0, 0, 34, 34); e.style.opacity = 0;
        const p = K.val(0), t0d = 40 * k, ox = (k - 2) * 30, oy = -70 - 20 * (k % 2);
        K.after(t0d, () => { e.style.opacity = 1; p.to(1, 520, "inOutCubic"); });
        K.after(t0d + 520, () => { e.remove(); target.v.to(target.v.b + per, 160, "outQuad"); target.bumpV.set(0); target.bumpV.to(1, 160, "outQuad");
          if (k === 0) { target.pt.set(0); target.pt.to(1, 900, "linear"); }
          if (k === n - 1) fx.dot(target.icon, INK.blue, 3, 1.6); });
        K.onRender(() => { if (!e.parentNode) return; const u = p.v, ax = sx + sw / 2, ay = sy + sh * 0.35;
          const bx2 = tx + tw / 2, by2 = ty + th / 2, mx = (ax + bx2) / 2 + ox, my = Math.min(ay, by2) + oy - 120;
          const x = (1 - u) * (1 - u) * ax + 2 * (1 - u) * u * mx + u * u * bx2, y = (1 - u) * (1 - u) * ay + 2 * (1 - u) * u * my + u * u * by2;
          const s = 1 + 0.35 * Math.sin(Math.PI * u); e.style.transform = `translate(${x - 17}px, ${y - 17}px) scale(${s})`; });
      }
    }

    // ---------- M6 the timers roll (REFRESH IN each minute, ENDS IN each hour) ----------
    ui.tick = (t, which, text) => K.at(t, () => { const R = which === "ends" ? feat.parts.ends : refresh; R.B.textContent = text; R.roll.set(0); R.roll.to(1, 180, "outCubic"); K.after(200, () => { R.A.textContent = text; R.roll.set(0); }); });
    // ---------- M7 refresh: REFRESH IN reaches 0, the three deals flip to the new day's (60 ms apart) with an ink dot each (I8) ----------
    ui.refreshDeals = (t, list = D.nextDeals) => {
      deals.forEach((c, i) => {
        K.at(t + 0.06 * i, () => { c.buy.select(false); c.sx.to(0, 90, "inQuad"); });
        K.at(t + 0.06 * i + 0.09, () => { c.setContent(list[i]); c.buy.owned.set(0); c.sx.to(1, 160, "outBack"); fx.dot(c.name, INK.green, 3, 0.9); if (c.tagN) c.tagN.popIt(200); c.item.popIt(240); });
        K.at(t + 0.06 * i + 0.28, () => { if (SH.REST.all) c.buy.select(true, !INK.on); });   // the new price turns and stamps its splat
      });
    };
    // ---------- ★ D11: a "+" points at CURRENCY PACKS: the header pops and wears the green splat, the packs' buttons pulse; touch scrolls there ----------
    ui.plusPoint = (t, k = "gem") => {
      K.at(t, () => { ui.press.plus(k); });
      if (!G.board) K.at(t + 0.05, () => scrollV.to(G.maxScroll, 520, "outCubic"));
      const t2 = t + (G.board ? 0.12 : 0.5);
      K.at(t2, () => { heads.packs.popIt(240); if (heads.packs.splat) heads.packs.splat.land(fx, 6); });
      packs.forEach((c, i) => K.at(t2 + 0.1 + 0.05 * i, () => c.buy.popIt(240)));
      K.at(t2 + 2.2, () => { if (heads.packs.splat) heads.packs.splat.dryOut(300); });
    };
    // ---------- M11 touch scroll ----------
    ui.scrollTo = (t, x, ms = 520) => K.at(t, () => scrollV.to(K.clamp(x, 0, G.maxScroll || 0), ms, "outCubic"));
    ui.maxScroll = () => G.maxScroll || 0;
    // ---------- E9 gamepad focus ring (glides 120 ms); the focused card's buy is selected ----------
    ui.focus = (t, target, key, show = true) => K.at(t, () => { const el = typeof target === "function" ? target() : target, [x, y, w, hh] = rootXY(el);
      const first = FR.a.v < 0.05, ms = first ? 0 : 120;
      FR.x.to(x, ms, "outCubic"); FR.y.to(y, ms, "outCubic"); FR.w.to(w, ms, "outCubic"); FR.h.to(hh, ms, "outCubic"); FR.a.to(show ? 1 : 0, 120);
      if (key !== undefined) setHover(key); });
    ui.glyphs = glyphs; ui.all = all; ui.scrollV = scrollV;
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
  SH.wipe = (parent, W, H, t0, color = "#9be22d", opts = {}) => {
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
  SH.device = (stage, kind, label) => {
    const spec = {
      pc: { W: 1920, H: 1080, x: 0, y: 0, dw: 1920, dh: 1080 },
      console: { W: 1920, H: 1080, x: 0, y: 0, dw: 1920, dh: 1080 },
      phone: { W: 1097, H: 507, dw: 1730, dh: 800, r: 70, b: 22 },
      tablet: { W: 1067, H: 800, dw: 1160, dh: 870, r: 46, b: 26 },
      ultrawide: { W: 2520, H: 1080, dw: 1840, dh: 789, r: 16, b: 14 },
    }[kind];
    if (spec.x == null) { spec.x = (1920 - spec.dw) / 2; spec.y = (1080 - spec.dh) / 2 + (label ? 10 : 0); }
    if (kind !== "pc" && kind !== "console") {
      div(stage, "sh-backdrop", 0, 0);
      const fr = div(stage, "sh-device", spec.x - spec.b, spec.y - spec.b, spec.dw + 2 * spec.b, spec.dh + 2 * spec.b); fr.style.borderRadius = spec.r + "px";
      if (label) { const l = K.h("div", "sh-devlabel", stage); l.textContent = label; place(l, spec.x, spec.y + spec.dh + spec.b + 14); l.style.width = spec.dw + "px"; l.style.textAlign = "center"; }
    }
    const el = div(stage, "sh-abs", spec.x, spec.y, spec.W, spec.H);
    el.style.transformOrigin = "0 0"; el.style.transform = `scale(${spec.dw / spec.W}, ${spec.dh / spec.H})`;
    if (kind === "phone" || kind === "tablet") { el.style.borderRadius = spec.r - spec.b + "px"; el.style.overflow = "hidden"; }
    return { el, W: spec.W, H: spec.H, zoom: spec.dw / spec.W, x: spec.x, y: spec.y };
  };
})();
