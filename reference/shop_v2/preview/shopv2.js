// Shop v2 preview (roblox-ui-motion-plan). SH.build(parent, { mode, W, H, closed, safeScale, scroll }) draws the user's reworked
// Figma "FinalShop" (Splatoon UI › InkShot, GROUP 1598:738, a two-screen 1920 x 2160 scroll page since 2026-11-11) from its
// exported art: the background, the Featured base (border + Legendary rarity panel + the splat on its border), one plate and
// one face picture per card colour (small and wide), the item pictures and gem / coin piles, the gift button. Text is
// FredokaOne / Montserrat Black (what the import turns Fredoka / Montserrat into); panel shapes are the Figma vectors as SVG.
// PC / console / ultrawide = the board, position for position, measured from Base Color's corner, with the content in a
// vertical scroll (the second screen = GEM PACKS + COIN PACKS); phone / tablet = one row that scrolls sideways (the user's
// D12 of 11-04, extended with the new sections). Every motion in PLAN.md §5 is a call on the returned ui that a demo
// schedules with K.at; its numbers are the plan's numbers. Effects sit behind switches named after their Roblox switches.
// Built from reference/shop/preview/shop.js (the 11-04 Shop plan, BUILT 11-05).
(() => {
  const SH = (window.SH = {});
  const ART = "art/";
  const C = (SH.C = { purple: "#c05cff", yellow: "#ffc25a", pink: "#f3496e", legend: "#ffc12a", hdr: "#191919", hdrLab: "#ffc24a",
    refresh: "#e2ccff", sub: "#cfcfcf", incl: "#b4b4b4", old: "#8a8a8a", gold: "#f2b24a", epic: "#e81ad8", red: "#ff3d5e",
    green: "#49f365", owned: "#1b1b1b", ownedLab: "#8f8f8f", tagYellow: "#ffc24a", gift: "#bc01f5", panel: "#191919" });
  const RAR = { Common: "#9aa0ae", Uncommon: "#44be5a", Rare: "#4467be", Epic: "#7844be", Legendary: "#c58c3c" };   // plate colours (rarity row 1898:162)
  const RARF = { Common: "#e9e9e9", Uncommon: "#01f511", Rare: "#0192f5", Epic: "#bc01f5", Legendary: "#f58f01" };  // face colours

  // ---------- switches (PLAN.md §5, §8) ----------
  const TEX = (SH.TEX = { on: true });        // ShopMotion.Textures: the bold halftone on a clicked (SelectedBuy) price
  SH.SPLATS = { on: true };                   // ShopMotion.CornerSplats: the corner splats + the price splats
  SH.CLICK = { left: true };                  // ShopMotion.ClickSplatSide = "Left" (Missions D23, 11-04)
  SH.SELECT = { on: true };                   // the clicked price wears its splat (your click rule, 11-04)
  SH.OLDTAG = { tilt: 8 };                    // D29 (11-04): the old price on the price's top-right corner, turned 8°
  SH.SHINE = { on: true, period: 2.0, pass: 0.8, tilt: 20, stagger: 0.12 };   // ★ D38: Client.UI.CardShine on the orange (Legendary-colour) cards
  SH.REVEAL = { on: true };                   // ★ D33: the second screen's cards drop in the first time they scroll into view
  SH.GIFT = { on: true };                     // ★ D34: gift buttons (your Figma, 11-11)
  const INK = (SH.INK = { on: true, TS: 4, size: 0.6, green: "#49f365", dark: "#1f9c3c", red: "#ff3d5e", gold: "#ffc83d", pink: "#f3496e",
    blue: "#3aa8ff", yellow: "#ffc25a", purple: "#bc01f5" });

  // ---------- the data: your frame's copy (11-11) ----------
  const D = (SH.DATA = {
    coins: 143879, gems: 900,
    featured: { name: "KOI", sub: "SKIN BUNDLE", rarity: "LEGENDARY", incl: "INCLUDES INK AK • INK PISTOL SKINS", ends: "ENDS IN 2D 14H",
      old: "1,149", off: "-30%", price: "R$ 799", robux: "799", thumb: "items/koi_AK.png", full: "KOI SKIN BUNDLE" },
    refresh: "REFRESH IN 5H 12M",
    players: [["SplatQueen", "@splatqueen", "#ff5ca8"], ["InkMaster", "@ink_master", "#3aa8ff"], ["Mochi", "@mochi_42", "#49f365"], ["RexTheRoller", "@rexroller", "#ffc25a"]],
  });
  const ODDS = { neon: [["Common", 45], ["Uncommon", 28], ["Rare", 15], ["Epic", 8], ["Legendary", 4]],
    cosmic: [["Common", 35], ["Uncommon", 30], ["Rare", 18], ["Epic", 11], ["Legendary", 6]] };   // CrateConfig (skin_crates PLAN)

  // the four sections. Plate boxes are the Figma plates (board px from Base Color's corner); everything else in a card is relative
  // to its plate. item = [x, y, w, h] (board px); pile pictures carry a 20 px margin; tag = [x, y] board px.
  const SECTIONS = [
    { key: "deals", label: "DAILY DEALS", head: [1013.7, 100.7, 289, 40.06], cards: [
      { key: "d0", kind: "skin", name: "Golden Carp", sub: "Ink Sniper skin", rarity: "Epic", art: "items/skin_GoldenCarp.png", item: [1027.8, 241, 238, 88.1], price: "R$ 349", robux: "349", tag: ["epic", 1036.7, 165], plate: [1017.6, 153] },
      { key: "d1", kind: "skin", name: "Lotus", sub: "Ink Shotgun skin", rarity: "Rare", art: "items/skin_Lotus.png", item: [1321.8, 213.4, 238, 143.3], price: "R$ 279", robux: "279", plate: [1311.6, 153] },
      { key: "d2", kind: "skin", name: "Stencil", sub: "Ink Pistol skin", rarity: "Uncommon", art: "items/skin_Stencil.png", item: [1651.3, 210.1, 167.1, 150], price: "R$ 199", robux: "199", tag: ["new", 1618.7, 165], plate: [1605.6, 153] } ] },
    { key: "crates", label: "CRATES & BOOSTS", head: [1013.7, 522.7, 289, 40.06], cards: [
      { key: "c0", kind: "crate", name: "Neon Arcade Crate", sub: "Weapon Skin Crate", rarity: "Uncommon", art: "items/item_neon.png", item: [1067.8, 636.6, 150, 147], gems: 300, odds: "neon", plate: [1013.6, 578] },
      { key: "c1", kind: "crate", name: "Cosmic Vault Crate", sub: "Weapon Skin Crate", rarity: "Epic", art: "items/item_cosmic.png", item: [1361.5, 636.5, 150, 147], gems: 600, odds: "cosmic", tag: ["popular", 1322, 589], plate: [1307.6, 578] },
      { key: "c2", kind: "boost", name: "Quest Reroll", sub: "Swaps a weekly quest", rarity: "Rare", art: "items/item_reroll.png", item: [1655.8, 636.6, 150, 147], gems: 250, count: "x5", qty: 5, tag: ["best", 1657.6, 589], plate: [1601.6, 578] } ] },
    { key: "gems", label: "GEM PACKS", head: [132, 1181, 289, 40.06], second: true, cards: [
      { key: "g0", kind: "gempack", name: "500 Gems", sub: "Gem Pack", rarity: "Rare", pile: ["items/pile_gem_1.png", 204.8, 1305.1], price: "R$ 99", robux: "99", amount: 500, plate: [135.6, 1233] },
      { key: "g1", kind: "gempack", name: "1,200 Gems", sub: "+8% Bonus", rarity: "Rare", pile: ["items/pile_gem_2.png", 456.3, 1283.4], price: "R$ 219", robux: "219", amount: 1200, plate: [429.6, 1233] },
      { key: "g2", kind: "gempack", name: "3,000 Gems", sub: "+24% Bonus", rarity: "Rare", pile: ["items/pile_gem_3.png", 740.6, 1285.5], price: "R$ 479", robux: "479", amount: 3000, tag: ["popular", 738, 1244], plate: [723.6, 1233] },
      { key: "g3", kind: "gempack", name: "6,500 Gems", sub: "+43% Bonus", rarity: "Rare", pile: ["items/pile_gem_4.png", 1028.4, 1286.8], price: "R$ 899", robux: "899", amount: 6500, plate: [1017.6, 1233] },
      { key: "g4", kind: "gempack", wide: true, name: "15,000 Gems", sub: "+65% Bonus", rarity: "Rare", pile: ["items/pile_gem_5.png", 1334.6, 1294.1], price: "R$ 1,799", robux: "1,799", amount: 15000, tag: ["best", 1326, 1244], plate: [1311.6, 1233] } ] },
    { key: "coins", label: "COIN PACKS", head: [132, 1603, 289, 40.06], second: true, cards: [
      { key: "k0", kind: "coinpack", name: "5,000 Coins", sub: "Coin Pack", rarity: "Legendary", pile: ["items/pile_coin_1.png", 204.8, 1730.1], price: "R$ 99", robux: "99", amount: 5000, plate: [135.6, 1658] },
      { key: "k1", kind: "coinpack", name: "12,000 Coins", sub: "+8% Bonus", rarity: "Legendary", pile: ["items/pile_coin_2.png", 456.3, 1708.4], price: "R$ 219", robux: "219", amount: 12000, plate: [429.6, 1658] },
      { key: "k2", kind: "coinpack", name: "30,000 Coins", sub: "+24% Bonus", rarity: "Legendary", pile: ["items/pile_coin_3.png", 740.6, 1710.5], price: "R$ 479", robux: "479", amount: 30000, tag: ["popular", 738, 1669], plate: [723.6, 1658] },
      { key: "k3", kind: "coinpack", name: "65,000 Coins", sub: "+43% Bonus", rarity: "Legendary", pile: ["items/pile_coin_4.png", 1028.4, 1711.8], price: "R$ 899", robux: "899", amount: 65000, plate: [1017.6, 1658] },
      { key: "k4", kind: "coinpack", wide: true, name: "150,000 Coins", sub: "+65% Bonus", rarity: "Legendary", pile: ["items/pile_coin_5.png", 1334.6, 1719.1], price: "R$ 1,799", robux: "1,799", amount: 150000, tag: ["best", 1326, 1669], plate: [1311.6, 1658] } ] },
  ];
  SH.SECTIONS = SECTIONS;
  const TAGS = { epic: ["EPIC", "t105", C.epic, "#fff"], new: ["NEW", "t105", C.tagYellow, "#000"], popular: ["POPULAR", "t105b", C.pink, "#fff"],
    best: ["BEST VALUE", "t119", C.tagYellow, "#000"] };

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
    disc: { w: 80, h: 32, vw: 80, vh: 32, ox: 0, oy: 0, d: "M0.153938 2.24741L5.86969 2.64175L11.5477 1.95534L17.2447 1.8141L22.9556 2.06914L28.6416 1.61089L34.3551 1.94038L40.0404 1.39799L45.7357 1.20872L51.4343 1.11072L57.1286 0.890228L62.8143 0.424766L68.5169 0.444444L74.2143 0.312816L78.0032 0.000159711L78.6769 6.11321L78.7414 12.2475L78.7189 18.3849L79.3838 24.5006L78.9398 28.8469L73.2452 29.0577L67.5628 29.6193L61.8692 29.859L56.1686 29.8969L50.4817 30.3937L44.774 30.2299L39.0889 30.7122L33.3688 30.193L27.6817 30.62L21.977 30.5403L16.2879 30.9097L10.5919 31.1447L4.89701 31.3483L1.57577 31.7024L1.16312 25.5802L0.810647 19.4535L0.67472 13.3217L0.000978343 7.20866L0.153938 2.24741Z" },
  };
  const maskURL = (S) => `url("data:image/svg+xml;utf8,${encodeURIComponent(`<svg xmlns='http://www.w3.org/2000/svg' width='${S.vw}' height='${S.vh}' viewBox='0 0 ${S.vw} ${S.vh}'><path d='${S.d}' fill='white'/></svg>`)}")`;

  // ---------- geometry: the board (Figma, 1920 x 2160 content; the viewport is the first 1080) ----------
  // a card's parts relative to its plate (Figma): face (3.8, 4.1); name / sub rows; price 163.2 x 51.5 at (17.9, 266) and the
  // gift 51.5 at (189.1, 266) (11-11, the gift buttons); wide cards: price at (312.5, 266), gift at (483.7, 266), name 34 / sub 22
  const CARD = { face: [3.8, 4.1, 250.73, 336.88], name: [3.8, 212.2, 250.7, 25], sub: [3.8, 242.1, 250.7, 18], nameFs: 20.6, subFs: 15.1,
    buy: { box: [17.9, 266, 163.2, 51.5], shape: "b200", fs: 30, tilt: 2.15, splat: [-6.87, 25.05, 70, 73.02, 33.57], tex: [66.44, 72.01, 0.25] },
    gift: [189.1, 266, 51.5], gem: [36.1, 9.1, 34], gemLab: [43.4, 9.6, 116.3, 33],
    wide: { name: [293.8, 154.1, 260, 41], sub: [323.8, 197.1, 200, 27], nameFs: 34, subFs: 22, buy: [312.5, 266], gift: [483.7, 266] } };
  const BOARD = {
    board: true, contentH: 2160,
    behind: [[1006, 141, 190, 190, -18], [1866, 200, 104, 104, 0], [1828, 912, 159, 150, 10], [124, 1221, 190, 190, -18], [1866, 1280, 104, 104, 0], [1828, 1992, 159, 150, 10]],
    F: { base: [60, 80, 960, 850], box: [81, 97, 871.7, 814.1],
      guns: [["items/koi_AK.png", 690, 345, 480, 241.6, 8], ["items/koi_Pistol.png", 640, 625, 300, 268.5, -4]],
      // the Legendary panel's diagonal (Rarity Panel · Legendary: x = 518 − 0.2746·(y − 110)), clipped by the card's art mask
      panel: [[521.6, 101], [948, 101], [901, 907], [298, 907]],
      tag: [112.7, 137.7, 176, 40.06], name: [117.3, 201.8, 340, 86, 71.3], sub: [117.7, 286.9, 260, 37, 30.2],
      rarity: [115.7, 336.7, 176, 40.06], incl: [118.2, 391.3, 300, 21, 17.1], inclWrap: false,
      timer: { pill: [119.4, 817, 215.04, 45.12], clock: [137.4, 829.2, 19.76], lab: [168.2, 827.8, 133, 23, 19.2] },
      buy: { box: [528, 804.7, 255, 70], shape: "b255", fs: 40, tilt: 2, splat: [-3.89, 36.51, 97.83, 95.69, 41.39], tex: [97.18, 97.86, 0.25] },
      gift: [823, 804.7, 70],
      oldTag: { c: [791.3, 792], w: 55, h: 25, text: [0, 0, 55, 25], fs: 20.6, strike: [1, 11.2, 53.2, 2.88] },
      disc: { box: [476, 785.7, 80, 32], fs: 20, lab: [40, 16.5] } },
    refresh: [1671, 111.2, 175, 24, 20],
    cur: {
      coin: { hold: [1439.6, 34.3, 192.4, 42.9], plus: [1593.3, 38.2, 34.7, 34.7], num: [1463.4, 34.3, 121.9, 42.8, 30], icon: [1414, 31, 49.5, 49.5, "icon_coin.png"] },
      gem: { hold: [1670.7, 33.1, 193.3, 43.1], plus: [1823.2, 36.9, 34.4, 34.4], num: [1705.2, 36.1, 101, 36, 30], icon: [1640, 24, 61, 61, "icon_gem.png"] },
    },
    back: { box: [17, 970, 265.3, 83.5], fs: 40 },
    bar: { x: 1893, y0: 112, y1: 1050, w: 10 },
  };

  // touch (★ D12 kept from 11-04, extended): phone 1097 x 507 shown x1.75 (844 x 390 pt), tablet 1067 x 800. One row that scrolls
  // sideways: the Featured card, DAILY DEALS, CRATES & BOOSTS, GEM PACKS, COIN PACKS. Cards are drawn at board size and scaled by
  // k = ch / 345.12; their text and buttons use a touch layout inside (names 19.5 px, subs 18.2 px ≈ 14 pt, buttons 58 px ≈ 44 pt).
  function touchGeom(W, H, kind) {
    const ph = kind === "phone", u = ph ? 1 : 1.3, y0 = ph ? 62 : 118, X = (v) => v * u, Y = (v) => y0 + (v - 62) * u;
    const fw = 392 * u, fh = 366 * u, ch = 300 * u, k = ch / 345.12, gap = 12 * u, sgap = 30 * u;
    const fx0 = X(14), cardsTop = Y(104);
    let x = fx0 + fw + sgap;
    const heads = {}, slots = {};
    for (const S of SECTIONS) {
      const x0 = x; slots[S.key] = [];
      for (const c of S.cards) { const w = (c.wide ? 552.4 : 258.39) * k; slots[S.key].push([x, cardsTop]); x += w + gap; }
      heads[S.key] = [x0, Y(62), 236 * u, 32 * u];
      x += sgap - gap;
    }
    const contentW = x + 14 * u;
    const cs = (ph ? 36 : 44) / 43, curH = ph ? 36 : 44, gemR = W - 10 * u, gemL = gemR - 180 * cs, coinR = gemL - 30 * u, coinL = coinR - 236 * cs, cy0 = ph ? 8 : 12;
    const fk = fw / 871.7;
    return {
      board: false, kind, u, k, contentW, maxScroll: Math.max(0, contentW - W), stripY: [Y(52), Y(418)], heads, slots,
      ft: { box: [fx0, Y(62), fw, fh], fk,
        tag: [12 * u, 16 * u, 132 * u, 30 * u, 18.2 * u], name: [14 * u, 52 * u, 240 * u, 40 * u, 34 * u], sub: [14 * u, 94 * u, 240 * u, 22 * u, 18.2 * u],
        rarity: [12 * u, 122 * u, 132 * u, 30 * u, 18.2 * u], incl: [14 * u, 158 * u, 128 * u, 70 * u, 18.2 * u],
        timer: { pill: [12 * u, 318 * u, 168 * u, 38 * u], clock: [24 * u, 328 * u, 18 * u], lab: [48 * u, 318 * u, 130 * u, 38 * u, 18.2 * u] },
        buy: { box: [190 * u, 296 * u, 132 * u, 58 * u], shape: "b255", fs: 27 * u, tilt: 2, splat: [-3.89 * 0.83 * u, 36.51 * 0.83 * u, 97.83 * 0.83 * u, 95.69 * 0.83 * u, 41.39], tex: [97.18 * 0.83 * u, 97.86 * 0.83 * u, 0.25] },
        gift: [328 * u, 296 * u, 58 * u],
        oldTag: { c: [330 * u, 282 * u], w: 55 * 0.9 * u, h: 25 * 0.9 * u, text: [0, 0, 55 * 0.9 * u, 25 * 0.9 * u], fs: 18.6 * u, strike: [1, 10.1 * u, 48 * u, 2.6 * u] },
        disc: { box: [160 * u, 280 * u, 70 * u, 28 * u], fs: 18.2 * u, lab: [35 * u, 14 * u] } },
      // the card's touch layout, in board units (inside the k-scaled card)
      card: { itemDy: -26, name: [3.8, 190, 250.7, 28], sub: [3.8, 219, 250.7, 25], nameFs: 19.5 / k, subFs: 18.2 / k,
        buy: { box: [6.4, 252, 172, 66.7], fs: 26 * u / k }, gift: [185.4, 252, 66.7],
        wide: { name: [293.8, 140, 260, 41], sub: [323.8, 186, 200, 27], buy: [301, 252], gift: [480, 252] } },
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
  const bump = (q) => Math.sin(Math.PI * K.clamp(q));
  let uid = 0;
  function shape(parent, key, x, y, w, ht, fill, shadow) {
    const S = SHAPES[key], kx = w / S.w, ky = ht / S.h;
    const e = div(parent, "sh-shape", x, y, w, ht);
    e.innerHTML = `<svg width="${S.vw * kx}" height="${S.vh * ky}" viewBox="0 0 ${S.vw} ${S.vh}" preserveAspectRatio="none" style="position:absolute;left:${-S.ox * kx}px;top:${-S.oy * ky}px;overflow:visible"><path d="${S.d}" fill="${fill}"/></svg>`;
    if (shadow) e.firstChild.style.filter = `drop-shadow(0 ${4 * ky}px ${3.5 * ky}px ${shadow})`;
    e.setFill = (c) => e.querySelector("path").setAttribute("fill", c);
    return e;
  }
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
  const splatEl = (parent, cx, cy, w, ht, deg, color) => { const e = div(parent, "sh-splat", cx - w / 2, cy - ht / 2, w, ht); e.style.transform = `rotate(${-deg}deg)`; if (color) e.style.background = color; return e; };
  // a rough #191919 panel (the BACK button's vector stretched), for the game's own pop-ups and toasts
  const panel = (parent, x, y, w, ht, fill = "#191919", shadow = "rgba(0,0,0,.45)") => shape(parent, "back", x, y, w, ht, fill, shadow);

  // one animated thing: alpha, offset, scale, turn, hover / press / pop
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
    // E5 deny: ±7 px, 3 swings, 0.25 s
    n.shake = () => n.dx.play((p) => 7 * Math.sin(p * Math.PI * 6) * (1 - p), 250);
    return n;
  }

  // ---------- ink: the game's InkSplat language (reference/ui_motion/PLAN.md §2.2), as FinalSettings, Missions and the 11-04 Shop ----------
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
    function splat(target, color, o = {}) {
      const parent = o.parent || target.parentNode, before = o.before || target, k = k0();
      const rp = parent.getBoundingClientRect(), rt = target.getBoundingClientRect();
      const left = o.anchor === "left";
      const cx = (left ? rt.left + 0.12 * rt.height - rp.left : rt.left + rt.width / 2 - rp.left) / k, cy = (rt.top + rt.height / 2 - rp.top) / k;
      const pk = parent.getBoundingClientRect().width / (parent.offsetWidth || 1) / k || 1;   // the parent's own scale (touch cards)
      const sw = (o.fit ? (o.size * rt.width) / k : left ? ((o.size || 1.5) * (INK.size / 0.6) * rt.height) / k : ((o.size || 1.5) * INK.size * Math.max(rt.width, rt.height)) / k) / pk;
      const sh = (o.fit ? ((o.sizeH || o.size) * rt.height) / k : sw * pk) / pk;
      const e = document.createElement("div"); e.className = "sh-ink"; parent.insertBefore(e, before);
      const cxl = cx / pk, cyl = cy / pk;
      e.style.left = cxl - sw / 2 + "px"; e.style.top = cyl - sh / 2 + "px"; e.style.width = sw + "px"; e.style.height = sh + "px";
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
  function stayingSplat(el, deg) {
    const S = { el, deg, a: K.val(0), dry: K.val(0), t0: -1e9, sign: 1 };
    K.onRender((t) => { const u = (t - S.t0) / INK.TS, sc = INK.on && u >= 0 ? SH.landS(u, "Stamp") : 1, rot = INK.on && u >= 0 ? landTurn(u, "Stamp", S.sign) : 0;
      el.style.transform = `rotate(${-deg + rot}deg) scale(${sc * (1 - 0.15 * S.dry.v)})`; el.style.opacity = S.a.v * (1 - S.dry.v); });
    S.land = (fx, drops = 3) => { S.t0 = K.t; S.sign = rnd() < 0.5 ? -1 : 1; S.a.set(1); S.dry.set(0); const c = fx.box(el); fx.spray(c.x + c.w / 2, c.y + c.h / 2, Math.max(c.w, c.h) * 0.5, drops); };
    S.show = () => { S.t0 = -1e9; S.a.set(1); S.dry.set(0); };
    S.dryOut = (ms = 200) => S.dry.to(1, ms, "inQuad");
    return S;
  }

  // ---------- a price: the flat Buy and its SelectedBuy state (turned 2-2.15°, the halftone, the yellow splat on its left end),
  // the OWNED state (★ D9) and the WAIT state (a prompt open); gem prices carry the gem icon (11-11, ★ D31) ----------
  function buyBtn(parent, B, label, fx, gem) {
    const [x, y, w, ht] = B.box, tilt = B.tilt || 2;
    const g = div(parent, "sh-abs", x, y, w, ht);
    const art = shape(g, B.shape, 0, 0, w, ht, C.yellow, "rgba(0,0,0,.3)");
    const tex = halftone(g, B.shape, w, ht, B.tex);
    const ownedArt = shape(g, B.shape, 0, 0, w, ht, C.owned, null); ownedArt.style.opacity = 0;
    let sp = null;
    if (SH.SPLATS.on && B.splat) { const [scx, scy, sw, sh2, sdeg] = B.splat; const se = splatEl(g, scx, scy, sw, sh2, sdeg, INK.yellow); sp = stayingSplat(se, sdeg); }
    let lab, icon = null;
    if (gem) {   // the gem icon + the number, centred as a pair (Figma: icon 34 px at (36.1, 9.1), label box (43.4, 9.6))
      const kk = ht / 51.5, wk = w / 163.2;
      icon = img(g, "icon_gem.png", (CARD.gem[0] - 2) * wk, CARD.gem[1] * kk - 2 * kk, CARD.gem[2] * kk * 1.12, CARD.gem[2] * kk * 1.12);
      lab = txt(g, label, [CARD.gemLab[0] * wk, CARD.gemLab[1] * kk, CARD.gemLab[2] * wk, CARD.gemLab[3] * kk], B.fs, "#000", "c");
    } else lab = txt(g, label, [0, 0, w, ht], B.fs, "#000", "c");
    const done = txt(g, "✓ OWNED", [0, 0, w, ht], B.fs * 0.72, C.ownedLab, "c"); done.style.opacity = 0;
    const selV = K.val(0), owned = K.val(0), wait = K.val(0), rotV = K.val(0), boost = K.val(0);
    K.onRender(() => {
      const s = selV.v, o = owned.v;
      rotV.set(tilt * s * (1 - o));
      if (tex) tex.style.opacity = (tex.alpha0 + 0.15 * boost.v) * s * (1 - o);
      ownedArt.style.opacity = o; art.style.opacity = 1 - o; lab.style.opacity = (1 - o) * (1 - 0.55 * wait.v); done.style.opacity = o;
      if (icon) icon.style.opacity = (1 - o) * (1 - 0.55 * wait.v);
    });
    const n = node(g, { origin: "50% 50%", rot: rotV, grow: 0.06 });
    Object.assign(n, { art, tex, ownedArt, sp, lab, done, selV, owned, wait, boostV: boost, isSel: false, B, icon });
    n.boost = (on) => { if (owned.b > 0.5) on = false; n.hov.to(on ? 1 : 0, 100, "outQuad"); boost.to(on ? 1 : 0, 100, "outQuad"); };
    n.select = (on, quiet) => {
      if (n.owned.b > 0.5) on = false;
      if (on === n.isSel) return; n.isSel = on;
      if (on) { n.selV.to(1, 140, "outBack"); if (sp && SH.SELECT.on) { if (quiet) sp.show(); else sp.land(fx, 3); } }
      else { n.selV.to(0, 100, "outQuad"); if (sp) sp.dryOut(200); }
    };
    return n;
  }
  // the gift button (your Figma, 11-11): the price's brush panel squeezed to a square, purple #BC01F5, the white gift icon
  function giftBtn(parent, x, y, s) {
    const k = s / 51.5, g = div(parent, "sh-abs", x, y, s, s);
    img(g, "gift.png", -20 * k, -20 * k, 100 * k, 100 * k);
    return node(g, { origin: "50% 50%", grow: 0.08 });
  }
  function tagEl(parent, key, x, y, fs, kk = 1) {
    const [label, shp, fill, col] = TAGS[key], S = SHAPES[shp];
    const g = div(parent, "sh-abs", x, y, S.w * kk, S.h * kk);
    shape(g, shp, 0, 0, S.w * kk, S.h * kk, fill, fill === C.tagYellow ? "rgba(255,194,74,.35)" : fill === C.pink ? "rgba(243,73,110,.35)" : "rgba(232,26,216,.35)");
    txt(g, label, [0, 0, S.w * kk, S.h * kk], fs, col, "c");
    return node(g, { origin: "0% 50%", popK: 0.12 });
  }
  // the Legendary shine (★ D38, Client.UI.CardShine): a narrow white band tilted 20°, a 0.8 s linear pass every 2 s
  function shineOn(clip, w, ht, phase = 0) {
    if (!SH.SHINE.on) return;
    const band = div(clip, "sh-shine", 0, 0, 46, ht * 1.8); band.style.top = -ht * 0.4 + "px";
    K.onRender((t) => { const P = SH.SHINE.period, u = ((t - phase) % P + P) % P / SH.SHINE.pass; const on = u < 1 ? 1 : 0;
      band.style.opacity = on * 0.9; band.style.transform = `translateX(${-80 + (w + 160) * Math.min(1, u)}px) rotate(${SH.SHINE.tilt}deg)`; });
  }

  // ---------- one card: plate picture, face group (face picture + shine + item), tag, name, sub, price, gift, count splat ----------
  function buildCard(layer, d, G, fx, at, sc) {
    const wide = !!d.wide, pw = wide ? 552.4 : 258.39, ph = 345.12, T = G.board ? null : G.card;
    const el = div(layer, "sh-abs", at[0], at[1], pw * sc, ph * sc);
    const inner = div(el, "sh-abs", 0, 0, pw, ph);   // scaled on touch
    if (sc !== 1) { inner.style.transformOrigin = "0 0"; inner.style.transform = `scale(${sc})`; }
    const nm = d.rarity + (wide ? "Wide" : "");
    img(inner, `plate_${nm}.png`, -24, -24, wide ? 600 : 310, 400);
    const fg = div(inner, "sh-abs", 0, 0, pw, ph);
    img(fg, `face_${nm}.png`, -24, -24, wide ? 600 : 310, 400);
    if (d.rarity === "Legendary") { const clip = div(fg, "sh-clip", 3.8, 4.1, pw - 7.6, ph - 8.2); shineOn(clip, pw - 7.6, ph - 8.2, (d.shineIx || 0) * SH.SHINE.stagger); }
    // the item: a picture (skins, crates, boosts) or a pile (packs); touch moves it up (itemDy)
    const dy0 = T ? T.itemDy : 0;
    let itemG, itemImg;
    if (d.pile) { const [file, bx, by] = d.pile; itemG = div(fg, "sh-abs", bx - 20 - d.plate[0], by - 20 - d.plate[1] + dy0, 380, 300); itemImg = img(itemG, file, 0, 0, 380, 300); }
    else { const [ix, iy, iw, ih] = d.item; itemG = div(fg, "sh-abs", ix - d.plate[0], iy - d.plate[1] + dy0, iw, ih); itemImg = img(itemG, d.art, 0, 0, iw, ih); }
    const item = node(itemG, { origin: "50% 100%", popK: 0.1 });
    const face = node(fg);
    // tag
    let tagN = null;
    if (d.tag) { const [key, tx, ty] = d.tag; tagN = tagEl(inner, key, tx - d.plate[0], ty - d.plate[1], 20, 1); }
    // name + sub
    const NB = wide ? (T ? T.wide : CARD.wide) : (T || CARD);
    const nameFs = wide ? CARD.wide.nameFs : T ? T.nameFs : CARD.nameFs, subFs = wide ? CARD.wide.subFs : T ? T.subFs : CARD.subFs;
    const name = txt(inner, d.name, NB.name, nameFs, "#fff", "c"), sub = txt(inner, d.sub, NB.sub, subFs, wide ? C.yellow : C.sub, "c");
    // price + gift
    const bb = T ? T.buy.box : CARD.buy.box, bxy = wide ? (T ? T.wide.buy : CARD.wide.buy) : [bb[0], bb[1]];
    const B = Object.assign({}, CARD.buy, { box: [bxy[0], bxy[1], bb[2], bb[3]], fs: T ? T.buy.fs : CARD.buy.fs });
    if (T) { const kk = bb[3] / 51.5; B.splat = CARD.buy.splat.map((v, i) => (i < 4 ? v * kk : v)); B.tex = [CARD.buy.tex[0] * kk, CARD.buy.tex[1] * kk, 0.25]; }
    const buy = buyBtn(inner, B, d.gems ? K.fmt(d.gems) : d.price, fx, !!d.gems);
    let gift = null;
    if (SH.GIFT.on) { const gs = T ? T.gift[2] : CARD.gift[2], gxy = wide ? (T ? T.wide.gift : CARD.wide.gift) : T ? [T.gift[0], T.gift[1]] : [CARD.gift[0], CARD.gift[1]]; gift = giftBtn(inner, gxy[0], gxy[1], gs); }
    // the x5 count splat (Quest Reroll): the Inventory's green splat, 95.7 px, turned 10.41°
    let count = null;
    if (d.count) { const cg = div(inner, "sh-abs", -44.9, -44.9, 95.7, 95.7); splatEl(cg, 47.85, 47.85, 83.4, 81.8, 10.41, C.green); txt(cg, d.count, [0, 0, 95.7, 95.7], 28.7, "#fff", "c"); count = node(cg, { origin: "50% 50%", popK: 0.15 }); }
    const n = node(el, { origin: "50% 50%" });
    Object.assign(n, { d, item, itemEl: itemG, art: itemImg, face, name, sub, buy, gift, tagN, count, inner, sc });
    n.hoverOn = (on) => { if (buy.owned.b > 0.5) { face.dx.to(0, 120, "outQuad"); face.dy.to(0, 120, "outQuad"); return; }
      face.dx.to(on ? -3 : 0, 120, "outQuad"); face.dy.to(on ? -3 : 0, 120, "outQuad"); item.dy.to(on ? -6 : 0, 120, "outQuad"); item.s.to(on ? 1.04 : 1, 120, "outQuad"); buy.boost(on); };
    n.pressIn = () => { const lx = face.dx.b, ly = face.dy.b; face.dx.to(3, 60, "inQuad"); face.dy.to(3, 60, "inQuad"); face.dx.to(lx, 140, "outBack", 60); face.dy.to(ly, 140, "outBack", 60); item.tap(); };
    return n;
  }

  // ---------- the Featured card: the base picture, the two Koi skins, the shine, texts, price, gift ----------
  function buildFeatured(layer, G, fx) {
    const d = D.featured, board = G.board, FB = BOARD.F;
    let g, partsParent, fk = 1, T;
    if (board) { g = div(layer, "sh-abs", 0, 0, 1920, 1080); partsParent = g; }
    else { T = G.ft; fk = T.fk; g = div(layer, "sh-abs", T.box[0] - 81 * fk, T.box[1] - 97 * fk, 1920, 1080); g.style.transformOrigin = "0 0"; partsParent = div(layer, "sh-abs", T.box[0], T.box[1]); }
    const artG = div(g, "sh-abs", 0, 0, 1920, 1080);
    if (!board) { artG.style.transformOrigin = "0 0"; artG.style.transform = `scale(${fk})`; }
    const cardBox = div(artG, "sh-abs", FB.box[0], FB.box[1], FB.box[2], FB.box[3]);   // the card's box: the I1 splat lands behind it
    const baseImg = img(artG, "featured_base.png", FB.base[0], FB.base[1], FB.base[2], FB.base[3]);
    // the shine runs over the Legendary panel only (clipped to its diagonal), behind the guns
    const pclip = div(artG, "sh-clip", 0, 0, 1920, 1080); pclip.style.clipPath = `polygon(${FB.panel.map(([x, y]) => x + "px " + y + "px").join(",")})`;
    const sw = div(pclip, "sh-abs", 298, 101, 650, 806); shineOn(sw, 650, 806, 0.3);
    const guns = FB.guns.map(([file, cx, cy, w, ht, deg]) => { const gg = div(artG, "sh-abs", cx - w / 2, cy - ht / 2, w, ht); img(gg, file, 0, 0, w, ht); const n = node(gg, { origin: "50% 50%", popK: 0.08 }); n.base = -deg; return n; });
    K.onRender(() => guns.forEach((n) => { n.el.style.transform += ` rotate(${n.base}deg)`; }));
    const P = board ? null : partsParent, parts = {};
    const B = (bx) => (board ? bx : null);
    // texts (board: Figma boxes; touch: the touch layout, relative to the card)
    const tagBox = board ? FB.tag : T.tag, tg = div(board ? g : P, "sh-abs", tagBox[0], tagBox[1], tagBox[2], tagBox[3]);
    shape(tg, "t176", 0, 0, tagBox[2], tagBox[3], C.pink, "rgba(243,73,110,.35)"); txt(tg, "FEATURED", [0, 0, tagBox[2], tagBox[3]], board ? 20 : tagBox[4], "#fff", "c");
    parts.tag = node(tg, { origin: "0% 50%", popK: 0.12 });
    const nb = board ? FB.name : T.name, title = div(board ? g : P, "sh-abs", 0, 0); txt(title, d.name, nb, nb[4], "#fff", "l"); parts.title = node(title);
    const sb = board ? FB.sub : T.sub, subG = div(board ? g : P, "sh-abs", 0, 0); txt(subG, d.sub, sb, sb[4], C.gold, "l"); parts.sub = node(subG);
    const rb = board ? FB.rarity : T.rarity, rg = div(board ? g : P, "sh-abs", rb[0], rb[1], rb[2], rb[3]);
    shape(rg, "t176", 0, 0, rb[2], rb[3], C.legend, "rgba(255,193,42,.35)"); txt(rg, d.rarity, [0, 0, rb[2], rb[3]], board ? 20 : rb[4], "#fff", "c");
    parts.rarity = node(rg, { origin: "0% 50%", popK: 0.12 });
    const ib = board ? FB.incl : T.incl, inclG = div(board ? g : P, "sh-abs", 0, 0); txt(inclG, d.incl, ib, ib[4], C.incl, board ? "l" : "wrap"); parts.incl = node(inclG);
    const TM = board ? FB.timer : T.timer, tmG = div(board ? g : P, "sh-abs", 0, 0);
    div(tmG, "sh-pill", TM.pill[0], TM.pill[1], TM.pill[2], TM.pill[3]);
    const ck = div(tmG, "sh-abs", TM.clock[0] - 1.35 * TM.clock[2] / 19.76, TM.clock[1] - 1.35 * TM.clock[2] / 19.76, 23 * TM.clock[2] / 19.76, 23 * TM.clock[2] / 19.76);
    ck.innerHTML = `<svg width="100%" height="100%" viewBox="0 0 23 23"><path d="M11.2316 21.1116C16.6881 21.1116 21.1116 16.6881 21.1116 11.2316C21.1116 5.77499 16.6881 1.35156 11.2316 1.35156C5.77499 1.35156 1.35156 5.77499 1.35156 11.2316C1.35156 16.6881 5.77499 21.1116 11.2316 21.1116Z" fill="none" stroke="#F5B83A" stroke-width="2.704"/><path d="M11.2266 5.51172V11.7517L14.8666 13.8317" fill="none" stroke="#F5B83A" stroke-width="2.704"/></svg>`;
    const endsA = txt(tmG, d.ends, TM.lab, TM.lab[4], "#fff", "l"), endsB = txt(tmG, "", TM.lab, TM.lab[4], "#fff", "l"); endsB.style.opacity = 0;
    parts.timer = node(tmG); parts.ends = { A: endsA, B: endsB, roll: K.val(0) };
    const buyB = board ? FB.buy : T.buy;
    const buy = buyBtn(board ? g : P, buyB, d.price, fx, false);
    const gb = board ? FB.gift : T.gift;
    const gift = SH.GIFT.on ? giftBtn(board ? g : P, gb[0], gb[1], gb[2]) : null;
    const OT = board ? FB.oldTag : T.oldTag, priceG = div(board ? g : P, "sh-abs", OT.c[0] - OT.w / 2, OT.c[1] - OT.h / 2, OT.w, OT.h);
    const old = div(priceG, "sh-old", OT.text[0], OT.text[1], OT.text[2], OT.text[3]); old.textContent = d.old; old.style.fontSize = OT.fs + "px";
    const strike = div(priceG, "sh-abs", OT.strike[0], OT.strike[1], OT.strike[2], OT.strike[3]); strike.style.background = C.old; strike.style.transformOrigin = "0 50%";
    parts.price = node(priceG, { origin: "50% 50%", rot: K.val(SH.OLDTAG.tilt), popK: 0.14 }); parts.strikeV = K.val(1);
    K.onRender(() => { strike.style.transform = `scaleX(${parts.strikeV.v})`; });
    const DS = board ? FB.disc : T.disc, dg = div(board ? g : P, "sh-abs", DS.box[0], DS.box[1], DS.box[2], DS.box[3]);
    shape(dg, "disc", 0, 0, DS.box[2], DS.box[3], C.pink, null);
    const dl = txt(dg, d.off, [DS.lab[0] - 30, DS.lab[1] - 13, 60, 26], DS.fs, "#fff", "c"); dl.style.transform = "rotate(-2deg)";
    parts.disc = node(dg, { origin: "50% 50%", popK: 0.14 });
    const n = node(g); if (!board) { n.pp = node(P); }
    Object.assign(n, { parts, buy, gift, guns, artG, cardBox, baseImg });
    return n;
  }

  // ---------- the screen ----------
  // opts: { mode: pc|console|ultrawide|phone|tablet, W, H, closed, safeScale, scroll }
  SH.build = (parent, opts) => {
    const mode = opts.mode || "pc", W = opts.W || 1920, H = opts.H || 1080, touch = mode === "phone" || mode === "tablet";
    const G = touch ? touchGeom(W, H, mode) : BOARD;
    const scr = div(parent, "sh-screen", 0, 0, W, H);
    const bgImg = img(scr, "bg_fixed.jpg", 0, 0, W, H); bgImg.style.objectFit = "cover";   // ★ D32: the background stays put; the content scrolls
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
    const pinL = opts.safeScale ? 0 : -ext, pinR = opts.safeScale ? 0 : ext;
    // the scroll (PC: down; touch: sideways), with its own clip so the pinned BACK / counters can sit outside it
    const scrollV = K.val(opts.scroll || 0);
    let view, content;
    if (G.board) {
      view = div(root, "sh-clip", -ext, 0, 1920 + 2 * ext, 1080);
      content = div(view, "sh-abs", ext, 0, 1920, G.contentH);
      K.onRender(() => { content.style.transform = `translateY(${-scrollV.v}px)`; });
    } else {
      view = div(root, "sh-clip", 0, G.stripY[0], W, G.stripY[1] - G.stripY[0]);
      const m = "linear-gradient(90deg, transparent 0, #000 22px, #000 calc(100% - 30px), transparent 100%)";
      view.style.webkitMaskImage = view.style.maskImage = m;
      content = div(view, "sh-abs", 0, -G.stripY[0], G.contentW, H);
      K.onRender(() => { content.style.transform = `translateX(${-scrollV.v}px)`; });
    }
    const layer = (parent, x = 0) => div(parent, "sh-abs", x, 0);
    const behindL = layer(content), mainL = layer(content), leftL = layer(root, pinL), rightL = layer(root, pinR);
    if (SH.SPLATS.on && G.board) G.behind.forEach(([cx, cy, w, h2, deg]) => splatEl(behindL, cx, cy, w, h2, deg));

    // the Featured card
    const feat = buildFeatured(mainL, G, fx); ui.feat = feat;

    // sections: headers, REFRESH IN, cards
    const heads = {}, secCards = {}, cards = [], byKey = {};
    let shineIx = 0;
    for (const S of SECTIONS) {
      const hb = G.board ? S.head : G.heads[S.key];
      const g = div(mainL, "sh-abs", hb[0], hb[1], hb[2], hb[3]);
      const hs = SH.SPLATS.on ? stayingSplat(splatEl(g, 0.075 * hb[3] + 4, hb[3] / 2, 1.43 * hb[3], 1.43 * hb[3], 9), 9) : null;
      shape(g, "h289", 0, 0, hb[2], hb[3], C.hdr, "rgba(0,0,0,.35)");
      txt(g, S.label, [0, 0, hb[2], hb[3]], G.board ? 20 : 18.2 * G.u, C.hdrLab, "c");
      heads[S.key] = Object.assign(node(g, { origin: "0% 50%", popK: 0.1 }), { splat: hs });
      secCards[S.key] = S.cards.map((d, i) => {
        if (d.rarity === "Legendary") d.shineIx = shineIx++;
        const at = G.board ? d.plate : G.slots[S.key][i];
        const c = buildCard(mainL, d, G, fx, at, G.board ? 1 : G.k);
        cards.push(c); byKey[d.key] = c; c.sec = S.key; return c;
      });
    }
    const rf = G.board ? G.refresh : [G.heads.deals[0] + 3 * 224.6 * G.u - 236 * G.u, G.heads.deals[1], 236 * G.u, 32 * G.u, 18.2 * G.u];
    const rfX = 80, rfG = div(mainL, "sh-clip", rf[0] - rfX, rf[1] - 4, rf[2] + rfX, rf[3] + 8);
    const rfA = txt(rfG, D.refresh, [0, 4, rf[2] + rfX, rf[3]], rf[4], C.refresh, "r");
    const rfB = txt(rfG, "", [0, 4, rf[2] + rfX, rf[3]], rf[4], C.refresh, "r"); rfB.style.opacity = 0;
    const refresh = Object.assign(node(rfG), { A: rfA, B: rfB, roll: K.val(0) });
    K.onRender(() => {
      for (const R of [refresh, feat.parts.ends]) { const r = R.roll.v, hh = 26; R.A.style.transform = `translateY(${-r * hh}px)`; R.A.style.opacity = 1 - r; R.B.style.transform = `translateY(${(1 - r) * hh}px)`; R.B.style.opacity = r; }
    });
    ui.cards = cards; ui.byKey = byKey; ui.secCards = secCards; ui.heads = heads;

    // currency (coins + gems, each with its "+") and BACK: fixed over the scroll
    const curs = {};
    for (const [k, Cg] of Object.entries(G.cur)) {
      const g = div(rightL, "sh-abs", 0, 0);
      div(g, "sh-holder", ...Cg.hold);
      const ic = img(g, Cg.icon[4], Cg.icon[0], Cg.icon[1], Cg.icon[2], Cg.icon[3]);
      const num = txt(g, "", [Cg.num[0], Cg.num[1], Cg.num[2], Cg.num[3]], Cg.num[4], "#fff", "c");
      const pg = div(g, "sh-abs", ...Cg.plus); img(pg, k === "coin" ? "plus_coin.png" : "plus_gem.png", 0, 0, Cg.plus[2], Cg.plus[3]);
      const plus = node(pg, { origin: "50% 50%" });
      const v = K.val(k === "coin" ? D.coins : D.gems);
      const plusTxt = div(g, "sh-plus", Cg.icon[0] + Cg.icon[2] * 0.2, Cg.hold[1] + Cg.hold[3] + 6); plusTxt.style.fontSize = Cg.num[4] * 0.9 + "px"; plusTxt.style.opacity = 0;
      curs[k] = Object.assign(node(g), { icon: ic, num, plus, v, bumpV: K.val(0), plusTxt, pt: K.val(0) });
      ic.style.transformOrigin = "50% 50%";
      K.onRender(() => { num.textContent = K.fmt(Math.round(v.v)); ic.style.transform = `scale(${1 + 0.18 * bump(curs[k].bumpV.v)})`; num.style.transform = `scale(${1 + 0.08 * bump(curs[k].bumpV.v)})`;
        const p = curs[k].pt.v; plusTxt.style.opacity = p > 0 && p < 1 ? Math.min(1, p * 6) * (1 - Math.max(0, (p - 0.6) / 0.4)) : 0; plusTxt.style.transform = `translateY(${-22 * c3(p)}px)`; });
    }
    const BK = G.back.box, backG = div(leftL, "sh-abs", BK[0], BK[1], BK[2], BK[3]);
    shape(backG, "back", 0, 0, BK[2], BK[3], C.red, null);
    txt(backG, "BACK", [0, 0, BK[2], BK[3]], G.back.fs, "#fff", "c");
    const back = node(backG, { origin: "50% 50%" });

    // the scroll bar: PC = a slim bar on the right edge (★ D35), touch = under the row
    let bar = null;
    const maxScroll = G.board ? G.contentH - 1080 : G.maxScroll;
    ui.maxScroll = () => maxScroll;
    if (G.board) {
      const Bb = G.bar, trackH = Bb.y1 - Bb.y0, thumbH = trackH * 1080 / G.contentH;
      const track = div(rightL, "sh-scrolltrack", Bb.x, Bb.y0, Bb.w, trackH);
      bar = div(rightL, "sh-scrollbar", Bb.x, Bb.y0, Bb.w, thumbH);
      K.onRender(() => { bar.style.top = Bb.y0 + (trackH - thumbH) * (scrollV.v / maxScroll) + "px"; bar.style.opacity = A.all.v; track.style.opacity = A.all.v; });
    } else {
      bar = div(root, "sh-scrollbar", 0, G.stripY[1] + 2, 40, 6 * G.u);
      K.onRender(() => { const ww = Math.max(40, (W * W) / G.contentW) - 20;
        bar.style.width = ww + "px"; bar.style.left = 10 + (maxScroll ? (scrollV.v / maxScroll) * (W - ww - 20) : 0) + "px"; bar.style.opacity = maxScroll ? 0.8 * A.all.v : 0; });
    }

    // console glyphs: B on BACK (others follow the focus ring)
    const glyphs = [];
    const gly = (parent, t, x, y, sz, col) => { const g = div(parent, "sh-glyph", x, y, sz, sz); g.style.background = col; g.style.fontSize = sz * 0.5 + "px"; g.textContent = t; glyphs.push(g); return g; };
    if (mode === "console") gly(leftL, "B", BK[0] + BK[2] + 14, BK[1] + 20, 44, "#d8344e");
    const ring2 = div(root, "sh-ring", 0, 0, 10, 10); ring2.style.opacity = 0; ring2.style.zIndex = 50;
    const FR = { x: K.val(0), y: K.val(0), w: K.val(10), h: K.val(10), a: K.val(0) };
    K.onRender(() => { place(ring2, FR.x.v - 8, FR.y.v - 8, FR.w.v + 16, FR.h.v + 16); ring2.style.opacity = FR.a.v * A.all.v; });
    // the pad's helper glyphs next to the ring: A buy, X gift, Y inspect (skins, the bundle)
    const padG = div(root, "sh-abs", 0, 0); padG.style.zIndex = 51; padG.style.opacity = 0;
    const gA = gly(padG, "A", 0, 0, 40, "#3fb34f"), gX = gly(padG, "X", 0, 0, 40, "#3a7bd5"), gY = gly(padG, "Y", 0, 0, 40, "#e2b100");
    const PG = { a: K.val(0), y: K.val(false) };

    // ---------- the game's own pop-ups (★ D36 gem confirm with odds, ★ D37 gift picker) and toasts ----------
    const popL = div(scr, "sh-abs", 0, 0, W, H); popL.style.zIndex = 66;
    const pk = Math.min(W / 1920, H / 1080) * (touch ? (mode === "phone" ? 1.55 : 1.15) : 1);
    const pdim = div(popL, "rbx-dim", 0, 0, W, H); pdim.style.background = "rgba(10, 4, 24, .45)";
    const POP = { a: K.val(0), s: K.val(0.9), which: null, rows: [], hot: K.val(-1), bPress: K.val(0), cPress: K.val(0) };
    const popBox = div(popL, "sh-pop", 0, 0, 10, 10);
    K.onRender(() => { const a = POP.a.v; pdim.style.opacity = a; popBox.style.opacity = a; popBox.style.transform = `scale(${POP.s.v})`; popL.style.display = a < 0.01 ? "none" : "block";
      POP.rows.forEach((r, i) => r.classList.toggle("hot", Math.round(POP.hot.v) === i)); });
    const btnRow = (parent, items, w0, y0) => items.map(([label, x, w, fill, col, gemPrice], i) => {
      const g = div(parent, "sh-abs", x, y0, w, 60 * pk); shape(g, "b255", 0, 0, w, 60 * pk, fill, "rgba(0,0,0,.35)");
      if (gemPrice) { img(g, "icon_gem.png", w / 2 - 70 * pk, 13 * pk, 36 * pk, 36 * pk); txt(g, label, [w / 2 - 28 * pk, 0, 110 * pk, 60 * pk], 30 * pk, col, "l"); }
      else txt(g, label, [0, 0, w, 60 * pk], 28 * pk, col, "c");
      return node(g, { origin: "50% 50%" });
    });
    ui.popEl = {};
    function openPop(kind, d) {
      popBox.innerHTML = ""; POP.rows = []; POP.which = kind;
      const pw = (kind === "gift" ? 620 : 640) * pk, ph = (kind === "gift" ? 660 : d.odds ? 560 : 430) * pk;
      place(popBox, (W - pw) / 2, (H - ph) / 2, pw, ph);
      panel(popBox, 0, 0, pw, ph, "#191919");
      if (kind === "gems") {
        txt(popBox, "BUY WITH GEMS", [0, 26 * pk, pw, 36 * pk], 30 * pk, C.hdrLab, "c");
        const th = div(popBox, "sh-abs", 34 * pk, 86 * pk, 150 * pk, 150 * pk); th.style.borderRadius = 16 * pk + "px"; th.style.background = RARF[d.rarity]; th.style.overflow = "hidden";
        img(th, d.art, 10 * pk, 10 * pk, 130 * pk, 130 * pk).style.objectFit = "contain";
        txt(popBox, (d.qty ? d.qty + " × " : "") + d.name, [206 * pk, 104 * pk, pw - 230 * pk, 40 * pk], 32 * pk, "#fff", "l");
        txt(popBox, d.rarity + " · " + d.sub, [206 * pk, 150 * pk, pw - 230 * pk, 28 * pk], 22 * pk, C.sub, "l");
        const pr = div(popBox, "sh-abs", 206 * pk, 188 * pk, 300 * pk, 40 * pk); img(pr, "icon_gem.png", 0, 0, 40 * pk, 40 * pk); txt(pr, K.fmt(d.gems), [48 * pk, 0, 200 * pk, 40 * pk], 32 * pk, C.yellow, "l");
        if (d.odds) {
          txt(popBox, "ODDS", [34 * pk, 258 * pk, 200 * pk, 26 * pk], 22 * pk, C.hdrLab, "l");
          ODDS[d.odds].forEach(([r, p], i) => {
            const y = 296 * pk + i * 30 * pk, x = 34 * pk;
            const dot = div(popBox, "sh-dot", x, y + 5 * pk, 18 * pk, 18 * pk); dot.style.background = RARF[r];
            txt(popBox, r, [x + 30 * pk, y, 220 * pk, 28 * pk], 22 * pk, "#fff", "l");
            txt(popBox, p + "%", [x + 250 * pk, y, 90 * pk, 28 * pk], 22 * pk, "#fff", "r");
            const bar = div(popBox, "sh-abs", x + 360 * pk, y + 9 * pk, 200 * pk * p / 52, 10 * pk); bar.style.background = RARF[r]; bar.style.borderRadius = 5 * pk + "px";
          });
        }
        const [cancel, buy] = btnRow(popBox, [["CANCEL", 34 * pk, 250 * pk, "#2c2c2c", "#fff"], [K.fmt(d.gems), pw - 284 * pk, 250 * pk, C.yellow, "#000", true]], pw, ph - 92 * pk);
        ui.popEl.cancel = cancel.el; ui.popEl.buy = buy.el; POP.btn = { cancel, buy };
      } else {
        txt(popBox, "SEND A GIFT", [0, 26 * pk, pw, 36 * pk], 30 * pk, C.hdrLab, "c");
        txt(popBox, d.full + " · " + d.price, [0, 68 * pk, pw, 28 * pk], 22 * pk, C.sub, "c");
        const srch = div(popBox, "sh-row", 30 * pk, 108 * pk, pw - 60 * pk, 52 * pk); srch.style.background = "#0e0e0e";
        srch.innerHTML = `<svg style="position:absolute;left:${16 * pk}px;top:${13 * pk}px" width="${26 * pk}" height="${26 * pk}" viewBox="0 0 24 24"><circle cx="10" cy="10" r="6.5" fill="none" stroke="#8a8a8a" stroke-width="2.6"/><path d="M15 15l5 5" stroke="#8a8a8a" stroke-width="2.6" stroke-linecap="round"/></svg>`;
        const st = txt(srch, "Search any username", [54 * pk, 0, 400 * pk, 52 * pk], 21 * pk, "#8a8a8a", "l"); st.classList.add("bs");
        D.players.forEach(([nm, un, col], i) => {
          const y = 176 * pk + i * 86 * pk, r = div(popBox, "sh-row", 30 * pk, y, pw - 60 * pk, 74 * pk);
          const av = div(r, "sh-ava", 12 * pk, 10 * pk, 54 * pk, 54 * pk); av.style.background = col; av.style.fontSize = 28 * pk + "px"; av.textContent = nm[0];
          txt(r, nm, [82 * pk, 12 * pk, 300 * pk, 30 * pk], 26 * pk, "#fff", "l");
          const s = txt(r, un + "  ·  in this server", [82 * pk, 42 * pk, 360 * pk, 22 * pk], 17 * pk, "#9a9a9a", "l"); s.classList.add("bs");
          if (i === 3) { r.style.opacity = 0.5; txt(r, "OWNED", [pw - 60 * pk - 150 * pk, 14 * pk, 132 * pk, 46 * pk], 22 * pk, "#9a9a9a", "r"); }   // ★ D41: they own it, so they can't be picked
          else { const gb2 = div(r, "sh-abs", pw - 60 * pk - 132 * pk, 14 * pk, 116 * pk, 46 * pk); shape(gb2, "b200", 0, 0, 116 * pk, 46 * pk, C.yellow, null); txt(gb2, "GIFT", [0, 0, 116 * pk, 46 * pk], 24 * pk, "#000", "c"); }
          POP.rows.push(r);
        });
        const [cancel] = btnRow(popBox, [["CANCEL", (pw - 250 * pk) / 2, 250 * pk, "#2c2c2c", "#fff"]], pw, ph - 92 * pk);
        ui.popEl.cancel = cancel.el; ui.popEl.row = (i) => POP.rows[i]; POP.btn = { cancel };
      }
    }
    ui.popOpen = (t, kind, key) => K.at(t, () => { const d = key === "feat" ? Object.assign({}, D.featured) : Object.assign({}, byKey[key].d, { full: byKey[key].d.name }); openPop(kind, d);
      POP.hot.set(-1); POP.a.set(0); POP.s.set(0.9); POP.a.to(1, 140, "outQuad"); POP.s.to(1, 220, "outBack"); });
    ui.popHot = (t, i) => K.at(t, () => POP.hot.set(i));
    ui.popPress = (t, which) => K.at(t, () => { const b = POP.btn[which]; if (b) b.tap(); });
    ui.popClose = (t) => K.at(t, () => { POP.a.to(0, 120, "inQuad"); POP.s.to(0.96, 120, "inQuad"); });
    // toasts (bottom-centre on PC, over the row on touch): an icon, a line, an optional OPEN button (★ D39)
    const toastL = div(scr, "sh-abs", 0, 0, W, H); toastL.style.zIndex = 65; toastL.style.pointerEvents = "none";
    const TO = { a: K.val(0), dy: K.val(30) }, tw = 760 * pk, tht = 86 * pk;
    const toast = div(toastL, "sh-pop", (W - tw) / 2, touch ? H - 150 * pk : H - 200, tw, tht);
    K.onRender(() => { toast.style.opacity = TO.a.v * A.all.v; toast.style.transform = `translateY(${TO.dy.v}px)`; });
    ui.toast = (t, o) => { K.at(t, () => { toast.innerHTML = ""; panel(toast, 0, 0, tw, tht, "#191919");
        const ic = div(toast, "sh-abs", 14 * pk, 9 * pk, 68 * pk, 68 * pk); if (o.icon) { const im = img(ic, o.icon, 0, 0, 68 * pk, 68 * pk); im.style.objectFit = "contain"; } else if (o.gift) { img(ic, "gift.png", -26 * pk, -26 * pk, 120 * pk, 120 * pk); }
        txt(toast, o.text, [96 * pk, 12 * pk, tw - (o.open ? 270 : 110) * pk, 34 * pk], 27 * pk, "#fff", "l");
        txt(toast, o.sub || "", [96 * pk, 48 * pk, tw - (o.open ? 270 : 110) * pk, 26 * pk], 19 * pk, C.sub, "l");
        if (o.open) { const ob = div(toast, "sh-abs", tw - 160 * pk, 17 * pk, 140 * pk, 52 * pk); shape(ob, "b200", 0, 0, 140 * pk, 52 * pk, C.yellow, null); txt(ob, o.open, [0, 0, 140 * pk, 52 * pk], 26 * pk, "#000", "c"); }
        TO.a.set(0); TO.dy.set(30); TO.a.to(1, 160, "outQuad"); TO.dy.to(0, 220, "outBack"); });
      K.at(t + (o.hold || 2.6), () => { TO.a.to(0, 200, "inQuad"); TO.dy.to(16, 200, "inQuad"); }); };
    // a little bubble over a price (not enough gems)
    const bub = div(root, "sh-bubble", 0, 0, 300, 50); bub.style.zIndex = 45; bub.style.opacity = 0; bub.style.fontSize = "24px";
    const BU = { a: K.val(0), s: K.val(0.8) };
    K.onRender(() => { bub.style.opacity = BU.a.v * A.all.v; bub.style.transform = `scale(${BU.s.v})`; });
    ui.bubble = (t, el, text, hold = 1.2) => { K.at(t, () => { const b = fx.box(typeof el === "function" ? el() : el); bub.textContent = typeof text === "function" ? text() : text; place(bub, b.x + b.w / 2 - 150, b.y - 62, 300, 50); BU.a.set(0); BU.s.set(0.8); BU.a.to(1, 120, "outQuad"); BU.s.to(1, 200, "outBack"); });
      K.at(t + hold, () => { BU.a.to(0, 160, "inQuad"); }); };

    // ---------- Roblox's own purchase prompt (Roblox draws it; centred, its own quick fade + scale) ----------
    const pkR = Math.min(W / 1920, H / 1080) * (touch ? (mode === "phone" ? 1.62 : 1.18) : 1);
    const dim = div(scr, "rbx-dim", 0, 0, W, H); dim.style.zIndex = 70;
    const pw = 470 * pkR, phh = 360 * pkR, pr = div(scr, "rbx-prompt", (W - pw) / 2, (H - phh) / 2, pw, phh); pr.style.zIndex = 71;
    const prT = div(pr, "rbx-title", 0, 24 * pkR); prT.style.fontSize = 28 * pkR + "px"; prT.textContent = "Buy item";
    const thumb = div(pr, "rbx-thumb", pw / 2 - 64 * pkR, 72 * pkR, 128 * pkR, 128 * pkR);
    const thumbImg = img(thumb, "items/koi_AK.png", 0, 0, 128 * pkR, 128 * pkR); thumbImg.style.objectFit = "contain";
    const prN = div(pr, "rbx-name", 0, 212 * pkR); prN.style.fontSize = 21 * pkR + "px";
    const prP = div(pr, "rbx-price", 0, 244 * pkR); prP.style.fontSize = 22 * pkR + "px";
    const ROBUX = (s) => `<svg width="${s}" height="${s}" viewBox="0 0 24 24"><path d="M12 1.5 21.1 6.75v10.5L12 22.5 2.9 17.25V6.75Z" fill="none" stroke="#fff" stroke-width="2.6" stroke-linejoin="round"/><rect x="8.4" y="8.4" width="7.2" height="7.2" rx="1.2" fill="none" stroke="#fff" stroke-width="2.4"/></svg>`;
    const bC = div(pr, "rbx-btn cancel", 24 * pkR, phh - 78 * pkR, pw / 2 - 32 * pkR, 54 * pkR); bC.style.fontSize = 21 * pkR + "px"; bC.textContent = "Cancel";
    const bB = div(pr, "rbx-btn buy", pw / 2 + 8 * pkR, phh - 78 * pkR, pw / 2 - 32 * pkR, 54 * pkR); bB.style.fontSize = 21 * pkR + "px"; bB.textContent = "Buy";
    const spin = div(pr, "rbx-spin", pw / 2 - 18 * pkR, 270 * pkR, 36 * pkR, 36 * pkR); spin.style.opacity = 0;
    const PR = { a: K.val(0), s: K.val(0.95), spin: K.val(0), bPress: K.val(0), cPress: K.val(0) };
    K.onRender((t) => { dim.style.opacity = PR.a.v; pr.style.opacity = PR.a.v; pr.style.transform = `scale(${PR.s.v})`; dim.style.display = pr.style.display = PR.a.v < 0.01 ? "none" : "block";
      spin.style.opacity = PR.spin.v; spin.style.transform = `rotate(${t * 540}deg)`; bB.style.opacity = bC.style.opacity = 1 - PR.spin.v;
      bB.style.transform = `scale(${1 - 0.06 * PR.bPress.v})`; bC.style.transform = `scale(${1 - 0.06 * PR.cPress.v})`; prP.style.opacity = 1 - PR.spin.v; });
    ui.promptEl = { buy: bB, cancel: bC };

    // the whole screen (close fades and dries everything, the ink included)
    K.onRender(() => {
      root.style.opacity = A.all.v;
      bgImg.style.opacity = A.bg.v;
      root.style.transform = G.board ? `translate(${bx + bs * 960 * (1 - A.allS.v)}px, ${by + bs * 540 * (1 - A.allS.v)}px) scale(${bs * A.allS.v})` : `scale(${A.allS.v})`;
      behindL.style.opacity = A.bg.v;
      fx.top.style.opacity = A.all.v;
      for (const g of glyphs) if (g.parentNode !== padG) g.style.opacity = A.all.v * A.bg.v;
    });

    // ---------- lookups for demos ----------
    const keyBuy = (key) => (key === "feat" ? feat.buy : byKey[key].buy);
    const keyGift = (key) => (key === "feat" ? feat.gift : byKey[key].gift);
    ui.el = { back: backG, coinPlus: curs.coin.plus.el, gemPlus: curs.gem.plus.el, coin: curs.coin.icon, gem: curs.gem.icon,
      card: (key) => (key === "feat" ? feat.buy.el : byKey[key].el), buy: (key) => keyBuy(key).el, gift: (key) => keyGift(key).el, head: (k) => heads[k].el };
    ui.nodes = { back, curs, feat, heads, refresh };
    ui.rootXY = (el) => { const b = fx.box(el); return [b.x, b.y, b.w, b.h]; };

    // ---------- M1 open (after the SPAWN wipe reveals) and M14 the lower sections' reveal ----------
    const FP = feat.parts;
    const lower = cards.filter((c) => SECTIONS.find((S) => S.key === c.sec).second);
    const hideCard = (c) => { c.a.set(0); c.dy.set(-14); c.buy.s.set(0.8); if (c.gift) c.gift.s.set(0.6); c.item.a.set(0); c.item.s.set(0.8); c.face.dx.set(-4); c.face.dy.set(-4); if (c.tagN) { c.tagN.s.set(0.8); c.tagN.a.set(0); } if (c.count) { c.count.s.set(0.4); c.count.a.set(0); } };
    const showCard = (c, d) => { c.a.to(1, 150, "outQuad", d); c.dy.to(0, 150, "outCubic", d);
      c.face.dx.to(0, 160, "outCubic", d + 40); c.face.dy.to(0, 160, "outCubic", d + 40);
      c.item.a.to(1, 120, "outQuad", d + 80); c.item.s.to(1, 200, "outBack", d + 80);
      if (c.tagN) { c.tagN.a.to(1, 100, "outQuad", d + 100); c.tagN.s.to(1, 180, "outBack", d + 100); }
      if (c.count) { c.count.a.to(1, 100, "outQuad", d + 110); c.count.s.to(1, 240, "outBack", d + 110); }
      c.buy.s.to(1, 180, "outBack", d + 120); if (c.gift) c.gift.s.to(1, 200, "outBack", d + 150); };
    const revealed = {};
    if (opts.closed) {
      feat.dx.set(-70); feat.a.set(0); if (feat.pp) { feat.pp.dx.set(-70); feat.pp.a.set(0); }
      [FP.tag, FP.title, FP.sub, FP.rarity, FP.incl, FP.timer, FP.price].forEach((p) => { p.a.set(0); p.dy.set(-10); });
      FP.tag.s.set(0.8); FP.rarity.s.set(0.8); FP.disc.a.set(0); FP.disc.s.set(0.6); FP.strikeV.set(0); FP.price.rot.set(0); feat.buy.s.set(0.8); feat.buy.a.set(0);
      if (feat.gift) { feat.gift.s.set(0.6); feat.gift.a.set(0); }
      feat.guns.forEach((g) => { g.a.set(0); g.s.set(0.85); });
      Object.values(heads).forEach((hd) => { hd.a.set(0); hd.dx.set(-30); });
      refresh.a.set(0);
      cards.forEach(hideCard);
      Object.values(curs).forEach((c) => { c.a.set(0); c.dy.set(-18); });
      back.a.set(0); back.dx.set(-46);
      A.all.set(1); A.bg.set(0);
    } else if (SH.REVEAL.on && G.board && !(opts.scroll > 0)) {
      lower.forEach(hideCard); ["gems", "coins"].forEach((k) => { heads[k].a.set(0); heads[k].dx.set(-30); });
    } else { revealed.gems = revealed.coins = true; }
    ui.open = (t) => {
      K.at(t, () => {
        feat.dx.to(0, 220, "outCubic"); feat.a.to(1, 160, "outQuad"); if (feat.pp) { feat.pp.dx.to(0, 220, "outCubic"); feat.pp.a.to(1, 160, "outQuad"); }
        feat.guns.forEach((g, i) => { g.a.to(1, 140, "outQuad", 120 + 60 * i); g.s.to(1, 260, "outBack", 120 + 60 * i); });
        FP.tag.a.to(1, 120, "outQuad", 100); FP.tag.dy.to(0, 150, "outCubic", 100); FP.tag.s.to(1, 180, "outBack", 100);
        [[FP.title, 130], [FP.sub, 160], [FP.incl, 220], [FP.timer, 250], [FP.price, 280]].forEach(([p, d]) => { p.a.to(1, 150, "outQuad", d); p.dy.to(0, 150, "outCubic", d); });
        FP.rarity.a.to(1, 120, "outQuad", 190); FP.rarity.dy.to(0, 150, "outCubic", 190); FP.rarity.s.to(1, 180, "outBack", 190);
        FP.price.rot.to(SH.OLDTAG.tilt, 220, "outBack", 280);
        FP.strikeV.to(1, 180, "outCubic", 330);
        FP.disc.a.to(1, 100, "outQuad", 380); FP.disc.s.to(1, 220, "outBack", 380);
        feat.buy.a.to(1, 120, "outQuad", 300); feat.buy.s.to(1, 220, "outBack", 300);
        if (feat.gift) { feat.gift.a.to(1, 100, "outQuad", 340); feat.gift.s.to(1, 220, "outBack", 340); }
        // the first screen's sections: headers slide in, the cards drop in 35 ms apart (your 10-15 "list dropdown")
        heads.deals.a.to(1, 150, "outQuad", 80); heads.deals.dx.to(0, 150, "outCubic", 80);
        heads.crates.a.to(1, 150, "outQuad", 200); heads.crates.dx.to(0, 150, "outCubic", 200);
        refresh.a.to(1, 150, "outQuad", 200);
        secCards.deals.forEach((c, i) => showCard(c, 120 + 35 * i));
        secCards.crates.forEach((c, i) => showCard(c, 240 + 35 * i));
        if (!SH.REVEAL.on || !G.board) { ["gems", "coins"].forEach((k, j) => { heads[k].a.to(1, 150, "outQuad", 300 + 120 * j); heads[k].dx.to(0, 150, "outCubic", 300 + 120 * j); secCards[k].forEach((c, i) => showCard(c, 340 + 120 * j + 35 * i)); }); revealed.gems = revealed.coins = true; }
        Object.values(curs).forEach((c, i) => { c.a.to(1, 160, "outQuad", 100 + 50 * i); c.dy.to(0, 160, "outCubic", 100 + 50 * i); });
        back.a.to(1, 150, "outQuad", 300); back.dx.to(0, 150, "outCubic", 300);
      });
      K.at(t + 0.02, () => { fx.land(feat.cardBox, INK.green, { fit: true, size: 1.07, sizeH: 1.06, flash: true, preset: "Panel", hold: 0.25, fade: 0.4, parent: feat.artG, before: feat.baseImg }); });
      K.at(t + 0.44, () => { if (INK.on) fx.land(FP.disc.el, INK.pink, { preset: "Stamp", size: 1.2, hold: 0.15, fade: 0.3, drops: 5 }); });
    };
    // M14 (★ D33): a lower section drops in the first time it scrolls into view (header, then the cards 35 ms apart)
    ui.reveal = (t, key) => K.at(t, () => { if (revealed[key]) return; revealed[key] = true;
      heads[key].a.to(1, 150, "outQuad"); heads[key].dx.to(0, 150, "outCubic"); secCards[key].forEach((c, i) => showCard(c, 60 + 35 * i)); });
    // ---------- M9 close ----------
    ui.close = (t) => {
      K.at(t, () => {
        const vis = cards.filter((c) => { const b = fx.box(c.el); return b.y < 1080 && b.y + b.h > 0 && c.a.b > 0.5; }).reverse().concat([feat]);
        vis.forEach((r, i) => { r.a.to(0, 90, "inQuad", 20 * i); r.dy.to(-10, 90, "inQuad", 20 * i); });
        if (feat.pp) { feat.pp.a.to(0, 90, "inQuad", 20 * (vis.length - 1)); }
        const d = 20 * vis.length + 40;
        A.all.to(0, 200, "inCubic", d); A.allS.to(0.985, 200, "inCubic", d); A.bg.to(0, 220, "inCubic", d);
      });
    };

    // ---------- M2 hover / pad focus ----------
    let hovered = null;
    const cardOf = (key) => (!key || key === "feat" ? null : byKey[key]);
    const setHover = (key) => {
      if (hovered === key) return;
      if (hovered) { const c = cardOf(hovered); if (c) c.hoverOn(false); else feat.buy.boost(false); }
      if (key) { const c = cardOf(key); if (c) c.hoverOn(true); else feat.buy.boost(true); }
      hovered = key;
    };
    ui.select = (t, key) => K.at(t, () => setHover(key));
    const side = () => (SH.CLICK.left ? "left" : undefined);
    ui.hover = {
      back: (on) => { back.hov.to(on ? 1 : 0, 100, "outQuad"); },
      plus: (k, on) => { curs[k].plus.hov.to(on ? 1 : 0, 100, "outQuad"); },
      gift: (key, on) => { const g = keyGift(key); if (g) g.hov.to(on ? 1 : 0, 100, "outQuad"); },
    };
    // M3 press: squash, the click splat in the button's own colour (yellow prices, purple gift, red BACK)
    ui.press = {
      back: () => { back.tap(); fx.press(backG, INK.red, 7, 1.5, side()); },
      buy: (key) => { const b = keyBuy(key), c = cardOf(key); if (c) c.pressIn(); b.tap(); fx.press(b.el, INK.yellow, 7, 1.5, side()); },
      gift: (key) => { const g = keyGift(key); g.tap(); fx.press(g.el, INK.purple, 7, 1.7); },
      plus: (k) => { curs[k].plus.tap(); fx.press(curs[k].plus.el, k === "coin" ? INK.gold : INK.blue, 6, 2.2); },
    };

    // ---------- M4 buy (Robux): press -> SelectedBuy -> Roblox's prompt -> granted ----------
    const itemOf = (key) => { if (key === "feat") return { name: "KOI SKIN BUNDLE", art: D.featured.thumb, price: D.featured.robux, bg: RARF.Legendary };
      const c = cardOf(key), d = c.d; return { name: d.name, art: d.pile ? d.pile[0] : d.art, price: d.robux, bg: RARF[d.rarity], pile: !!d.pile }; };
    ui.buyPress = (t, key) => K.at(t, () => { ui.press.buy(key); keyBuy(key).wait.to(1, 120, "outQuad"); keyBuy(key).select(true, !INK.on); });
    const unclick = (key) => keyBuy(key).select(false);
    ui.promptOpen = (t, key, o = {}) => K.at(t, () => { const it = itemOf(key); thumbImg.src = ART + it.art; thumb.style.background = it.bg; prN.textContent = it.name + (o.gift ? " (gift)" : "");
      prP.innerHTML = ROBUX(22 * pkR) + `<span>${it.price}</span>`; PR.spin.set(0); PR.a.set(0); PR.s.set(0.95); PR.a.to(1, 150, "outQuad"); PR.s.to(1, 180, "outCubic"); });
    ui.promptBuy = (t) => { K.at(t, () => { PR.bPress.to(1, 60, "inQuad"); PR.bPress.to(0, 140, "outQuad", 60); PR.spin.to(1, 120, "outQuad", 100); }); };
    ui.promptCancel = (t, key) => { K.at(t, () => { PR.cPress.to(1, 60, "inQuad"); PR.cPress.to(0, 140, "outQuad", 60); PR.a.to(0, 150, "inQuad", 120); if (key) keyBuy(key).wait.to(0, 150, "outQuad", 150); });
      if (key) K.at(t + 0.27, () => unclick(key)); };
    ui.promptClose = (t) => K.at(t, () => { PR.a.to(0, 150, "inQuad"); });
    // granted: a big burst; packs send gems / coins to the counter (E6 + E7); skins and the bundle turn ✓ OWNED (★ D9)
    ui.granted = (t, key) => {
      K.at(t, () => { const b = keyBuy(key); b.wait.to(0, 120, "outQuad"); fx.press(b.el, INK.yellow, 10, 1.8, side()); fx.dot(b.el, INK.green, 4, 1.4, side()); });
      const c = cardOf(key);
      if (c && (c.d.kind === "gempack" || c.d.kind === "coinpack")) K.at(t + 0.08, () => { c.item.popIt(240); fly(c, c.d.kind === "gempack" ? "gem" : "coin"); unclick(key); });
      else K.at(t + 0.08, () => { const b = keyBuy(key); if (c) { c.hoverOn(false); c.item.popIt(260); } b.boost(false); b.owned.to(1, 140, "outQuad"); if (b.sp) b.sp.dryOut(300); b.isSel = false; b.selV.to(0, 120, "outQuad"); });
    };
    // E6: 5 icons fly from the card's art to the counter on a curve (40 ms apart, 0.52 s InOut Cubic), each adds a fifth
    function fly(card, kind) {
      const [sx, sy, sw, sh] = ui.rootXY(card.itemEl), target = curs[kind], [tx, ty, tw, th] = ui.rootXY(target.icon);
      const n = 5, per = card.d.amount / n;
      target.plusTxt.textContent = "+" + K.fmt(card.d.amount); target.plusTxt.classList.remove("sh-minus");
      for (let k = 0; k < n; k++) {
        const e = img(fx.top, kind === "gem" ? "rw_gem.png" : "rw_coin.png", 0, 0, 34, 34); e.style.opacity = 0;
        const p = K.val(0), t0d = 40 * k, ox = (k - 2) * 30, oy = -70 - 20 * (k % 2);
        K.after(t0d, () => { e.style.opacity = 1; p.to(1, 520, "inOutCubic"); });
        K.after(t0d + 520, () => { e.remove(); target.v.to(target.v.b + per, 160, "outQuad"); target.bumpV.set(0); target.bumpV.to(1, 160, "outQuad");
          if (k === 0) { target.pt.set(0); target.pt.to(1, 900, "linear"); }
          if (k === n - 1) fx.dot(target.icon, kind === "gem" ? INK.blue : INK.gold, 3, 1.6); });
        K.onRender(() => { if (!e.parentNode) return; const u = p.v, ax = sx + sw / 2, ay = sy + sh * 0.45;
          const bx2 = tx + tw / 2, by2 = ty + th / 2, mx = (ax + bx2) / 2 + ox, my = Math.min(ay, by2) + oy - 120;
          const x = (1 - u) * (1 - u) * ax + 2 * (1 - u) * u * mx + u * u * bx2, y = (1 - u) * (1 - u) * ay + 2 * (1 - u) * u * my + u * u * by2;
          const s = 1 + 0.35 * Math.sin(Math.PI * u); e.style.transform = `translate(${x - 17}px, ${y - 17}px) scale(${s})`; });
      }
    }
    // M16 (★ D36): buying with gems: the click selects the price, our confirm (with the odds for crates) opens; BUY spends:
    // 5 gems fly from the counter into the card (the counter counts down, "−600"), the item pops, a toast says where it went
    ui.gemPress = (t, key) => K.at(t, () => { ui.press.buy(key); keyBuy(key).select(true, !INK.on); });
    ui.gemSpend = (t, key) => {
      const c = cardOf(key), d = c.d, target = curs.gem;
      K.at(t, () => { const [sx, sy, sw, sh] = ui.rootXY(target.icon), [tx, ty, tw, th] = ui.rootXY(c.itemEl);
        target.plusTxt.textContent = "−" + K.fmt(d.gems); target.plusTxt.classList.add("sh-minus"); target.pt.set(0); target.pt.to(1, 900, "linear");
        target.v.to(target.v.b - d.gems, 400, "outQuad"); target.bumpV.set(0); target.bumpV.to(1, 160, "outQuad");
        for (let k = 0; k < 5; k++) {
          const e = img(fx.top, "rw_gem.png", 0, 0, 30, 30); e.style.opacity = 0;
          const p = K.val(0), ox = (k - 2) * 26;
          K.after(40 * k, () => { e.style.opacity = 1; p.to(1, 480, "inOutCubic"); });
          K.after(40 * k + 480, () => { e.remove(); if (k === 4) { c.item.popIt(260); fx.dot(c.itemEl, INK.blue, 4, 1.0); } });
          K.onRender(() => { if (!e.parentNode) return; const u = p.v, ax = sx + sw / 2, ay = sy + sh / 2, bx2 = tx + tw / 2 + ox * 0.3, by2 = ty + th * 0.5;
            const mx = (ax + bx2) / 2 + ox, my = Math.min(ay, by2) - 90, x = (1 - u) * (1 - u) * ax + 2 * (1 - u) * u * mx + u * u * bx2, y = (1 - u) * (1 - u) * ay + 2 * (1 - u) * u * my + u * u * by2;
            e.style.transform = `translate(${x - 15}px, ${y - 15}px) scale(${1 - 0.4 * u})`; });
        }
      });
      K.at(t + 0.75, () => { unclick(key); if (c.count) c.count.popIt(260); });
    };
    // M17 (★ D40): not enough gems: the price shakes, a bubble says how many are missing, the page scrolls to GEM PACKS
    ui.notEnough = (t, key) => {
      const c = cardOf(key);
      K.at(t, () => { const b = keyBuy(key); b.tap(); b.shake(); fx.flick(b.el, "#8a8a8a", 3, side()); });
      ui.bubble(t + 0.05, () => keyBuy(key).el, () => `Need ${K.fmt(c.d.gems - Math.round(curs.gem.v.b))} more gems`, 1.4);
      ui.pointAt(t + 0.9, "gems");
    };
    // ★ D11 kept: "+" (and M17) point at the packs: the page scrolls there, the header pops and wears its splat, the prices pulse
    ui.pointAt = (t, key, viaPlus) => {
      if (viaPlus) K.at(t, () => ui.press.plus(key === "gems" ? "gem" : "coin"));
      const t1 = t + (viaPlus ? 0.08 : 0);
      if (G.board) { const y = Math.min(maxScroll, Math.max(0, SECTIONS.find((S) => S.key === key).head[1] - 80)); ui.scrollTo(t1, y, 520);
        if (SH.REVEAL.on) SECTIONS.filter((S) => S.second && S.head[1] >= y && S.head[1] < y + 1000).forEach((S, j) => ui.reveal(t1 + 0.24 + 0.12 * j, S.key)); }   // every section that comes into view drops in
      else { const x = Math.min(maxScroll, Math.max(0, G.heads[key][0] - 14 * G.u)); ui.scrollTo(t1, x, 560); }
      const t2 = t1 + (G.board ? 0.5 : 0.56);
      K.at(t2, () => { heads[key].popIt(240); if (heads[key].splat) heads[key].splat.land(fx, 6); });
      secCards[key].forEach((c, i) => K.at(t2 + 0.1 + 0.05 * i, () => c.buy.popIt(240)));
      K.at(t2 + 2.2, () => { if (heads[key].splat) heads[key].splat.dryOut(300); });
    };
    // ---------- M15 gift (★ D37): the gift button -> our player picker -> Roblox's prompt -> "Gift sent!" ----------
    ui.giftPress = (t, key) => K.at(t, () => ui.press.gift(key));
    ui.giftSent = (t, key, who) => { K.at(t, () => { const g = keyGift(key); fx.press(g.el, INK.purple, 10, 2.0); fx.dot(g.el, INK.yellow, 4, 1.2); g.popIt(260); });
      ui.toast(t + 0.1, { gift: true, text: `Gift sent to ${who}!`, sub: "if they're offline, it waits in their gift inbox", hold: 2.4 }); };
    // ---------- M6 timers, M13 scroll ----------
    ui.tick = (t, which, text) => K.at(t, () => { const R = which === "ends" ? feat.parts.ends : refresh; R.B.textContent = text; R.roll.set(0); R.roll.to(1, 180, "outCubic"); K.after(200, () => { R.A.textContent = text; R.roll.set(0); }); });
    ui.scrollTo = (t, v, ms = 520, ease = "outCubic") => K.at(t, () => scrollV.to(K.clamp(v, 0, maxScroll), ms, ease));
    ui.wheel = (t, notches, step = 180) => { for (let i = 0; i < Math.abs(notches); i++) K.at(t + i * 0.09, () => scrollV.to(K.clamp(scrollV.b + Math.sign(notches) * step, 0, maxScroll), 180, "outCubic")); };
    ui.scrollV = scrollV;
    // ---------- E9 gamepad focus ring (glides 120 ms) + A / X / Y glyphs beside it ----------
    ui.focus = (t, target, key, o = {}) => K.at(t, () => { const el = typeof target === "function" ? target() : target, [x, y, w, hh] = ui.rootXY(el);
      const first = FR.a.v < 0.05, ms = first ? 0 : 120;
      FR.x.to(x, ms, "outCubic"); FR.y.to(y, ms, "outCubic"); FR.w.to(w, ms, "outCubic"); FR.h.to(hh, ms, "outCubic"); FR.a.to(o.hide ? 0 : 1, 120);
      if (key !== undefined) setHover(key);
      if (mode === "console") { const gx = x + w + 18, gy = y - 6; place(gA, gx, gy, 40, 40); place(gX, gx, gy + 46, 40, 40); place(gY, gx, gy + 92, 40, 40);
        gY.style.display = o.inspect ? "flex" : "none"; gX.style.display = o.gift === false ? "none" : "flex"; padG.style.opacity = o.hide ? 0 : 1; } });
    ui.glyphs = glyphs;
    return ui;
  };

  // ---------- SPAWN splat wipe (the existing UiScreens.OpenWipe at Speed 3, Hold 0.1 since 11-06) ----------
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
    // Speed 3 / Hold 0.1 (wipe-speed, 11-06): the ink lands in 0.15 s, holds 0.1 s, the hole opens in 0.22 s (≈ 0.8 s from the click)
    const landS = 0.15, hold = opts.hold != null ? opts.hold : 0.1, openS = 0.22;
    K.at(t0, () => { on.set(1); L.set(0); L.to(1, landS * 1000, "outCubic"); });
    K.at(t0 + landS + hold, () => { Hh.set(0.001); Hh.to(1, openS * 1000, "inCubic"); });
    K.at(t0 + landS + hold + openS, () => on.set(0));
    return { coverAt: t0 + landS, revealAt: t0 + landS + hold };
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
