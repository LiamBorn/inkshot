// FinalWeapons preview UI (roblox-ui-motion-plan). FW.build(parent, { mode, W, H, closed, hidden, safeScale, frame, tab, sel, coins })
// draws the user's Figma frame "FinalWeapons" (Splatoon UI › InkShot, GROUP 1639:2455) from its vector shapes (cards, tabs,
// TEST, BACK, the stat panels, the ribbons, the name tag: the Figma paths as SVG), its exported pictures (art/: the
// background, the Ink Blaster render, the Roblox top bar), the game's own gun renders (art/guns, LoadoutStage pictures from
// reference/loadout_inkshot) and FredokaOne text. Board layouts (pc / console / ultrawide) are the frame position for
// position, measured from its Base Color corner (the board origin, 1639:2456); touch layouts (phone / tablet) re-flow the
// same art (PLAN.md §6). Every motion of PLAN.md §5 is a call on the returned ui that a demo schedules with K.at; its numbers
// are the plan's numbers. Effects sit behind switches named after their Roblox switches (FW.INK.on = WeaponsMotion.InkFx,
// FW.TEX.on = Textures, FW.SPLATS.on = CornerSplats, FW.SHEEN.on = RaritySheen, FW.TESTSPLAT.mode = TestSplat).
// Worked examples: reference/final_inventory/preview/finalinventory.js, reference/shop/preview/shop.js.
(() => {
  const FW = (window.FW = {});
  const ART = "art/";
  const C = (FW.C = { bg: "#2fdd78", tab: "#171513", red: "#ff3d5e", ribbon: "#ef4a6b", panel: "#151515", tag: "#232323", name: "#3adcd8",
    green: "#49f365", gold: "#fcc604", blue: "#2e95fa", sub: "#cfcfcf", white: "#ffffff", dark: "#151515" });
  // the frame's five card colours = the game's item rarities (ItemRarity: Common, Uncommon, Rare, Epic, Legendary), exactly
  const RANK = (FW.RANK = [
    { key: "common", face: "#e9e9e9", plate: "#4d4d4d", label: "COMMON", stars: 1 },
    { key: "uncommon", face: "#01f511", plate: "#44be5a", label: "UNCOMMON", stars: 2 },
    { key: "rare", face: "#0192f5", plate: "#4467be", label: "RARE", stars: 3 },
    { key: "epic", face: "#bc01f5", plate: "#7844be", label: "EPIC", stars: 4 },
    { key: "legendary", face: "#f58f01", plate: "#c58c3c", label: "LEGENDARY", stars: 5 },
  ]);
  const R = { C: 0, U: 1, Ra: 2, E: 3, L: 4 };

  // ---------- the data: the game's own items (ItemCatalog + BalanceConfig, code_map/CODE_MAP.md §1, §5) and a demo profile ----------
  // stats: [left panel x3, right panel x3] = [value, label, short label (phone)]. Lvl = 1 + floor(kills / 5), max 50 (★ D6).
  const GUNROWS = [["DAMAGE PER SECOND", "DPS"], ["DAMAGE", "DAMAGE"], ["HEADSHOT DAMAGE", "HEADSHOT"], ["FIRE RATE · RPM", "RPM"], ["RANGE · STUDS", "RANGE"], ["FIRE MODE", "MODE"]];
  const g = (vals, rows = GUNROWS) => vals.map((v, i) => [v, rows[i][0], rows[i][1]]);
  const D = (FW.DATA = {
    coins: 3620, gems: 0,
    tabs: [
      { key: "primary", label: "PRIMARY", items: [
        { id: "InkAK", name: "Ink AK", art: "guns_fit/InkAK.png", rank: R.C, owned: true, kills: 196, stats: g(["340", "34", "60", "600", "64", "AUTO"]), skins: "InkAK", passives: "InkAK" },
        { id: "InkBurstRifle", name: "Ink Burst Rifle", art: "guns_fit/InkBurstRifle.png", rank: R.U, owned: true, kills: 38, stats: g(["245.5", "36", "63", "409", "77", "BURST"]), skins: 7 },
        { id: "InkShotgun", name: "Ink Shotgun", art: "guns_fit/InkShotgun.png", rank: R.Ra, owned: false, price: 2000, kills: 0, stats: g(["373.3", "21×8", "25×8", "133", "36", "PUMP"]), skins: 8 },
        { id: "InkSniper", name: "Ink Sniper", art: "guns_fit/InkSniper.png", rank: R.E, owned: false, price: 3000, kills: 0, stats: g(["120", "120", "210", "60", "138", "CHARGE"]), skins: 8 },
      ] },
      { key: "secondary", label: "SECONDARY", items: [
        { id: "InkPistol", name: "Ink Pistol", art: "guns_fit/InkPistol.png", rank: R.C, owned: true, kills: 61, stats: g(["233.3", "35", "61", "400", "59", "SEMI"]), skins: 10 },
      ] },
      { key: "utility", label: "UTILITY", items: [
        { id: "InkGrenade", name: "Ink Grenade", art: "guns_fit/InkGrenade.png", rank: R.C, owned: true, kills: 17,
          stats: g(["140", "12", "50", "72", "0.95s", "THROW"], [["MAX DAMAGE", "DAMAGE"], ["BLAST RADIUS", "RADIUS"], ["INK COST", "INK"], ["THROW SPEED", "SPEED"], ["FUSE", "FUSE"], ["TYPE", "TYPE"]]) },
        { id: "InkRPG", name: "Ink RPG", art: "guns_fit/InkRPG.png", rank: R.L, owned: false, price: 3500, kills: 0,
          stats: g(["17.5", "140", "140", "8s", "98", "ROCKET"], [["DAMAGE PER SECOND", "DPS"], ["DAMAGE", "DAMAGE"], ["HEADSHOT DAMAGE", "HEADSHOT"], ["COOLDOWN", "COOLDOWN"], ["RANGE · STUDS", "RANGE"], ["FIRE MODE", "MODE"]]), skins: 4 },
      ] },
      { key: "ability", label: "ABILITY", items: [
        { id: "TidalSlam", name: "Tidal Slam", art: "guns/ability_tidalslam.png", rank: R.Ra, owned: true, kills: 9, icon: true,
          stats: g(["220", "16", "INSTANT", "20s", "SLAM", "X"], [["MAX DAMAGE", "DAMAGE"], ["AREA · STUDS", "AREA"], ["LASTS", "LASTS"], ["COOLDOWN", "COOLDOWN"], ["EFFECT", "EFFECT"], ["KEY", "KEY"]]) },
        { id: "InkTempest", name: "Ink Tempest", art: "guns/ability_inktempest.png", rank: R.E, owned: true, kills: 4, icon: true,
          stats: g(["76/s", "13.6", "6.5s", "16s", "STORM", "X"], [["DAMAGE", "DAMAGE"], ["AREA · STUDS", "AREA"], ["LASTS", "LASTS"], ["COOLDOWN", "COOLDOWN"], ["EFFECT", "EFFECT"], ["KEY", "KEY"]]) },
        { id: "Soon1", name: "Rain Cloud", art: "guns/ability_raincloud.png", rank: R.C, soon: true, icon: true },
        { id: "Soon2", name: "Splash", art: "guns/ability_splash.png", rank: R.C, soon: true, icon: true },
      ] },
    ],
    // the Ink AK's 14 looks in today's order (WeaponsModel.skins): Default, owned rarest first, locked rarest first
    // [name, rank, ivory, dark, owned, source]; looks = CrateConfig's two-colour placeholders (SkinLook)
    skins: { InkAK: [
      ["Default", R.C, null, null, true],
      ["Wildstyle", R.L, "#FF4FA3", "#3DF0FF", true],
      ["Koi Pond", R.L, "#151A33", "#FF3B3B", true],
      ["Meteorite", R.Ra, "#3B3330", "#FF7A1A", true],
      ["Drip Stripes", R.U, "#1F2430", "#C6FF3D", true],
      ["Chalk", R.C, "#ECEBE4", "#A9A79C", true],
      ["Hi-Score", R.L, "#0B0B12", "#FF38D1", false, "NEON ARCADE CRATE"],
      ["Event Horizon", R.L, "#05030C", "#FFD166", false, "COSMIC VAULT CRATE"],
      ["Koi", R.L, "#F2F2F2", "#FF5A36", false, "TEST BUNDLE"],
      ["Tide Pool", R.Ra, "#0A5C6B", "#BFF7FF", false, "KOI CRATE"],
      ["Pixel Camo", R.U, "#5B2BD6", "#2EF2FF", false, "NEON ARCADE CRATE"],
      ["Button Blue", R.C, "#2F6DFF", "#16348A", false, "NEON ARCADE CRATE"],
      ["Comet Grey", R.C, "#7D8597", "#40465A", false, "COSMIC VAULT CRATE"],
      ["Rice Paper", R.C, "#EFE6D2", "#B9AB8C", false, "KOI CRATE"],
    ] },
    worn: { InkAK: 1 },
    // PassiveConfig.Weapons.InkAK (unlock at 10 / 50 / 150 kills, 2 on per gun)
    passives: { InkAK: [["Quick Mag", "Reloads 15% faster", 10, true], ["Steady Grip", "Spray stays tighter", 50, false], ["Deep Mag", "+6 rounds per magazine", 150, true]] },
  });
  FW.lvl = (kills) => Math.min(50, 1 + Math.floor((kills || 0) / 5));
  // the frame as you drew it (frame: true): 9 cards with your colours and copy
  const FRAME = { title: "INK BLASTER", kills: 50, tag: "InkSniper", cols: [R.L, R.L, R.L, R.L, R.C, R.U, R.E, R.Ra, R.L], locked: 2, price: "$1,500,000" };

  // ---------- switches (PLAN.md §5a-§5e, §8) ----------
  const INK = (FW.INK = { on: true, TS: 4, size: 0.6 });
  const TEX = (FW.TEX = { on: true });           // WeaponsMotion.Textures: halftone on the selected card, the open tab and TEST
  FW.SPLATS = { on: true };                      // WeaponsMotion.CornerSplats: the white corner splats + the stat panel's border splat
  FW.SHEEN = { on: true };                       // RaritySheen: one sheen sweep when an Epic / Legendary card is selected (no idle loop)
  FW.TESTSPLAT = { mode: "select" };             // TestSplat: "select" = TEST (the main action) wears its splat while selected + lands on click (CLAIM's rule); "rest" = as drawn
  FW.SIDE = { on: true };                        // ★ D9 / D10: SKINS + PASSIVES (owned) or BUY (locked) pop in right of TEST

  // ---------- the Figma shapes (SVG exports of FinalWeapons' vectors; ox / oy = the shape's corner inside the SVG) ----------
  const SHAPES = (FW.SHAPES = {
    plate: { w: 175, h: 198, vw: 175, vh: 198, ox: 0, oy: 0, d: "M0 0H88.1481H131.574H153.287H164.144H168.519L171.759 2.95522L175 5.91045V6.1875V12.375V24.75V49.5V99V198H87.5H43.75H21.875H6.48148L3.24074 195.045L0 192.065V173.25V148.5V99V0Z" },
    face: { w: 169.8148, h: 193.2716, vw: 182, vh: 206, ox: 6, oy: 4, d: "M6 4H91.5363H133.676H154.745H165.28H169.431L172.67 6.88465L175.815 9.83902V10.0397V16.0795V28.159V52.3179V100.636V197.272H90.9074H48.4537H27.2269H12.384L9.19201 194.352L6 191.433V173.113V148.954V100.636V4Z" },
    shade: { w: 169.8148, h: 193.2716, vw: 170, vh: 194, ox: 0, oy: 0, d: "M0 0H163.431L169.815 5.87452V193.272H6.38402L3.19201 190.352L0 187.433V183.041V0Z" },
    tag: { w: 91.875, h: 29.198, vw: 104, vh: 42, ox: 6, oy: 2, d: "M6.38044 2L13.0303 2.57992L19.6802 2.10331L26.33 2.15966L32.9799 2.6034L39.6297 2.34983L46.2796 2.86637L52.932 2.53062L59.5819 2.54001L66.2318 2.63862L72.8816 2.61749L79.5315 2.35688L86.1813 2.57053L92.8312 2.63627L97.2627 2.46018L97.7994 8.45196L97.6248 14.4437L97.3486 20.4355L97.875 26.4296L97.1802 30.6581L90.5303 30.6699L83.8805 31.0244L77.2306 31.0643L70.5807 30.907L63.9283 31.1982L57.2784 30.8436L50.6286 31.1207L43.9787 30.4187L37.3289 30.6417L30.679 30.3694L24.0291 30.5361L17.3767 30.5713L10.7268 30.576L6.83905 30.8084L6.60714 24.8166L6.44558 18.8225L6.53678 12.8307L6 6.83897L6.38044 2Z" },
    nameTag: { w: 172.4, h: 76.68, vw: 191, vh: 96, ox: 9.18, oy: 5.34, d: "M9.18018 43.7398H138.38L151.82 30.2998L143.18 5.33984L181.58 25.4998L171.98 46.6198L169.1 82.0198H24.1802L9.18018 43.7398Z" },
    lock: { w: 53.708, h: 62.66, vw: 54, vh: 63, ox: 0, oy: 0, d: "M26.8541 0C31.6022 0 36.1559 1.88618 39.5133 5.2436C42.8707 8.60102 44.7569 13.1547 44.7569 17.9028V26.8541L45.6699 26.8989C47.8747 27.125 49.9172 28.1609 51.4021 29.8062C52.887 31.4515 53.7088 33.5892 53.7083 35.8055V53.7083C53.7083 56.0823 52.7652 58.3591 51.0865 60.0379C49.4078 61.7166 47.131 62.6597 44.7569 62.6597H8.95138C6.57733 62.6597 4.30051 61.7166 2.6218 60.0379C0.943089 58.3591 0 56.0823 0 53.7083V35.8055C0 33.4315 0.943089 31.1546 2.6218 29.4759C4.30051 27.7972 6.57733 26.8541 8.95138 26.8541V17.9028C8.95138 13.1547 10.8376 8.60102 14.195 5.2436C17.5524 1.88618 22.106 0 26.8541 0ZM26.8541 35.8055C25.6671 35.8055 24.5287 36.2771 23.6894 37.1164C22.85 37.9558 22.3784 39.0942 22.3784 40.2812V49.2326C22.3784 50.4196 22.85 51.558 23.6894 52.3974C24.5287 53.2367 25.6671 53.7083 26.8541 53.7083C28.0412 53.7083 29.1796 53.2367 30.0189 52.3974C30.8583 51.558 31.3298 50.4196 31.3298 49.2326V40.2812C31.3298 39.0942 30.8583 37.9558 30.0189 37.1164C29.1796 36.2771 28.0412 35.8055 26.8541 35.8055ZM26.8541 8.95138C24.4801 8.95138 22.2033 9.89447 20.5246 11.5732C18.8458 13.2519 17.9028 15.5287 17.9028 17.9028V26.8541H35.8055V17.9028C35.8055 15.5287 34.8624 13.2519 33.1837 11.5732C31.505 9.89447 29.2282 8.95138 26.8541 8.95138Z" },
    tab: { w: 144, h: 46, vw: 144, vh: 46, ox: 0, oy: 0, d: "M0.596279 0L11.0189 0.913638L21.4415 0.162753L31.8642 0.251528L42.2868 0.950627L52.7094 0.551142L63.1321 1.36491L73.5588 0.83596L83.9814 0.850756L94.4041 1.00611L104.827 0.972821L115.249 0.562239L125.672 0.898842L136.095 1.00241L143.04 0.724992L143.882 10.1647L143.608 19.6044L143.175 29.0441L144 38.4875L142.911 45.1492L132.488 45.1677L122.066 45.7263L111.643 45.7892L101.22 45.5413L90.7937 46L80.3711 45.4415L69.9484 45.8779L59.5258 44.7719L49.1032 45.1233L38.6805 44.6943L28.2579 44.9569L17.8312 45.0124L7.40856 45.0198L1.31508 45.386L0.951596 35.9463L0.698382 26.5029L0.841325 17.0632L0 7.62351L0.596279 0Z" },
    test: { w: 254, h: 81, vw: 254, vh: 81, ox: 0, oy: 0, d: "M1.05177 0L19.4361 1.6088L37.8205 0.286587L56.2049 0.442908L74.5892 1.67393L92.9736 0.970489L111.358 2.40343L129.75 1.47202L148.134 1.49807L166.518 1.77163L184.903 1.71301L203.287 0.990029L221.671 1.58274L240.056 1.76512L252.307 1.27662L253.791 17.8987L253.308 34.5207L252.545 51.1428L254 67.7714L252.079 79.5019L233.695 79.5345L215.31 80.518L196.926 80.6287L178.542 80.1923L160.15 81L141.766 80.0165L123.381 80.7851L104.997 78.8376L86.6126 79.4563L68.2282 78.7008L49.8438 79.1632L31.4523 79.2609L13.0679 79.274L2.31966 79.9188L1.67851 63.2967L1.23187 46.6681L1.484 30.0461L0 13.424L1.05177 0Z" },
    back: { w: 265.2944, h: 83.474, vw: 266, vh: 84, ox: 0, oy: 0, d: "M1.09854 0L20.3004 1.65793L39.5022 0.29534L58.7041 0.456435L77.9059 1.72506L97.1078 1.00013L116.31 2.47683L135.519 1.51698L154.721 1.54382L173.923 1.82574L193.125 1.76533L212.326 1.02027L231.528 1.63108L250.73 1.81903L263.526 1.31561L265.076 18.4454L264.572 35.5751L263.775 52.7048L265.294 69.8413L263.288 81.9301L244.086 81.9637L224.884 82.9772L205.682 83.0913L186.481 82.6416L167.271 83.4739L148.069 82.4604L128.868 83.2524L109.666 81.2455L90.4639 81.8831L71.262 81.1045L52.0602 81.5811L32.8508 81.6818L13.649 81.6952L2.4228 82.3597L1.75315 65.23L1.28664 48.0935L1.54999 30.9638L0 13.834L1.09854 0Z" },
    kills: { w: 250, h: 50, vw: 250, vh: 50, ox: 0, oy: 0, d: "M1.03521 0L19.1301 0.993085L37.2249 0.176906L55.3198 0.2734L73.4146 1.03329L91.5095 0.599067L109.604 1.4836L127.706 0.908652L145.801 0.924735L163.896 1.0936L181.991 1.05741L200.086 0.611129L218.18 0.977002L236.275 1.08958L248.334 0.788035L249.794 11.0486L249.319 21.3091L248.568 31.5696L250 41.8342L248.109 49.0753L230.014 49.0954L211.92 49.7025L193.825 49.7708L175.73 49.5014L157.628 50L139.533 49.3929L121.438 49.8673L103.343 48.6652L85.2486 49.0471L67.1537 48.5807L49.0589 48.8662L30.9569 48.9265L12.8621 48.9345L2.28313 49.3326L1.65208 39.0721L1.21247 28.8075L1.46063 18.547L0 8.28643L1.03521 0Z" },
    panelL: { w: 278, h: 383, vw: 305, vh: 410, ox: 13.44, oy: 5.76, d: "M13.4399 7.38265L217.626 5.75977L237.757 38.2174L232.005 224.849L251.178 238.643L241.592 267.044L291.44 374.154L47.9503 388.76L23.0263 258.625V217.63L23.0261 177.785L13.4399 7.38265Z" },
    panelR: { w: 230, h: 371, vw: 257, vh: 398, ox: 13.44, oy: 5.76, d: "M15.4399 10.62L243.44 5.75977V376.76H38.4399L21.4399 261.734L41.4399 229.332L13.4399 164.528L31.4399 67.3231L15.4399 10.62Z" },
    ribbon: { w: 197, h: 50, vw: 210, vh: 63, ox: 6.24, oy: 3.36, d: "M6.23975 11.7494L198.567 3.36035L191.926 24.5585L203.24 44.9713L10.9124 53.3604L17.5531 32.1622L6.23975 11.7494Z" },
  });
  const maskURL = (S) => `url("data:image/svg+xml;utf8,${encodeURIComponent(`<svg xmlns='http://www.w3.org/2000/svg' width='${S.vw}' height='${S.vh}' viewBox='0 0 ${S.vw} ${S.vh}'><path d='${S.d}' fill='white'/></svg>`)}")`;

  // ---------- geometry ----------
  // BOARD = the Figma frame in px from its Base Color corner. Card insides are in card px: REST = a 175 x 198 card, SEL = your
  // Selected card (200 x 217, 11 px left of its slot), both measured from the slot's corner, so sel 0 -> 1 is your frame both ends.
  const REST = { plate: [0, 0, 175, 198], face: [2.6, 2.4, 169.8, 193.3], art: [2, 19, 170, 160], tag: [12.3, 10, 91.9, 29.2] };
  const SEL = { plate: [-11, 0, 200, 217], face: [-8, 2.6, 194.1, 211.8], art: [-8, 17, 194, 183], tag: [3, 11, 105, 32], name: [46, 180, 172.4, 76.7] };
  const BOARD = (FW.BOARD = {
    board: true, kind: "pc", k: 1,
    slots: [[72, 287], [272, 287], [478, 290], [72, 509], [273, 508], [477, 508], [72, 727], [274, 727], [477, 727]], perRow: 3,
    rowStep: 220, gridClip: [40, 268, 640, 690],
    title: [51, 144, 383, 62, 50.9],
    tabs: [[72, 218], [233, 217], [394, 218], [555, 218]], tabSize: [144, 46], tabFs: 20,
    tabSplat: [50.7, 241.6, 110, 5.2],              // your PRIMARY splat (Splats On Border 1646:3258): centre, size, turn
    name: [817, 58, 448, 91, 75], kills: [916, 150, 250, 50], killsFs: [20, 30],
    art: [791, 327, 500, 472],
    test: [908, 843.8, 254, 81, 45], testSplat: [870.3, 885.2, 194, 5.2],
    side: [1178, 838, 172, 42, 92],                  // the SKINS / PASSIVES pair (42 tall, 8 apart) or BUY (92 tall) right of TEST
    panels: [["panelL", 1366, 670, 278, 383], ["panelR", 1634.2, 667, 230, 371]],
    // [ribbon x, y, value centre x, value top] per stat (left panel, then right), as your Tile Aerial groups
    rows: [[1378.2, 743, 1474.2, 682], [1378.2, 860, 1474.2, 799], [1407.2, 977, 1503.2, 916], [1662.2, 733, 1758.5, 673.7], [1662.2, 850, 1758.2, 789], [1662.2, 967, 1758.2, 906]],
    ribFs: 15, valFs: 50, shortLabels: false,
    cur: {
      coin: { hold: [1439.6, 34.3, 192.4, 42.9], plus: [1593.3, 38.2, 34.7, 34.7], num: [1463.4, 34.3, 121.9, 42.8, 30], icon: [1414, 31, 49.5, 49.5, "icon_coin.png"] },
      gem: { hold: [1670.7, 33.1, 193.3, 43.1], plus: [1823.2, 36.9, 34.4, 34.4], num: [1705.2, 36.1, 101, 36, 30], icon: [1640, 24, 61, 61, "icon_gem.png"] },
    },
    back: { box: [17, 970, 265.29, 83.47], fs: 40 },
    topbar: [0, 0, 240, 64],
    // your corner splats (Splats Behind 1655:47) keep these offsets from the grid's corner cards (they follow the cards you have)
    behind: [[110, 110, 12, [15, 8]], [159, 150, 10, [3, -4]], [130, 130, -18, [16, -20]]],   // your spots: TR (668, 298), BR (655, 921), BL (88, 905) for 9 cards
    border: [1846, 668, 104, -40],                   // Splats On Border 1655:51, behind Panel Right's top-right corner
    toast: [660, 970, 760, 64, 30],
    pas: [1350, 648, 526, 414],
  });

  // touch layouts (PLAN.md §6): phone 1097 x 507 shown x1.75 (844 x 390 pt: 1 px = 0.77 pt); tablet 1067 x 800 (1 px = 0.96 pt).
  // Three columns: the cards (3 across, they scroll), the gun + TEST, the stats (short labels). Text >= 14 pt, buttons >= 44 pt.
  function touchGeom(W, H, kind) {
    const ph = kind === "phone";
    const k = ph ? 0.6 : 0.72, cw = 175 * k, chh = 198 * k, gx = ph ? 12 : 14, gy = ph ? 12 : 16, x0 = 20, y0 = ph ? 122 : 176, rowsVis = ph ? 2 : 3;
    const cs = (ph ? 36 : 40) / 43, curH = ph ? 36 : 40, gemR = W - 10, gemL = gemR - 180 * cs, coinR = gemL - 22, coinL = coinR - 236 * cs, cy0 = ph ? 8 : 12;
    const cur = {
      coin: { hold: [coinL + 24 * cs, cy0, 212 * cs, curH], plus: [coinR - 40 * cs, cy0 + 4 * cs, 35 * cs, 35 * cs], num: [coinL + 50 * cs, cy0, 236 * cs - 96 * cs, curH, 26 * cs], icon: [coinL, cy0 - 2 * cs, 50 * cs, 50 * cs, "icon_coin.png"] },
      gem: { hold: [gemL + 26 * cs, cy0, 154 * cs, curH], plus: [gemR - 40 * cs, cy0 + 4 * cs, 35 * cs, 35 * cs], num: [gemL + 50 * cs, cy0, 180 * cs - 96 * cs, curH, 26 * cs], icon: [gemL - 12 * cs, cy0 - 10 * cs, 61 * cs, 61 * cs, "icon_gem.png"] },
    };
    const slots = []; for (let i = 0; i < 15; i++) slots.push([x0 + (i % 3) * (cw + gx) + 11 * k, y0 + Math.floor(i / 3) * (chh + gy) + 4]);
    const gridH = rowsVis * (chh + gy) + 30;
    const cx = ph ? 610 : 585, sk = 0.6;   // the centre column's centre, the stat panels' scale
    const py = ph ? 140 : 200;
    const pl = [["panelL", W - 14 - (278 + 230 - 9.8) * sk, py + 3 * sk, 278 * sk, 383 * sk], ["panelR", W - 14 - 230 * sk, py, 230 * sk, 371 * sk]];
    const rowsB = BOARD.rows.map(([rx, ry, vx, vt]) => { const P = rx < 1600 ? 0 : 1, [, px2, py2] = pl[P], [, bx, by] = BOARD.panels[P];
      return [px2 + (rx - bx) * sk, py2 + (ry - by) * sk, px2 + (vx - bx) * sk, py2 + (vt - by) * sk]; });
    const tW = ph ? 98 : 104, tY = ph ? 62 : 108, testY = ph ? 392 : 560;
    return { board: false, kind, k, slots, perRow: 3, rowStep: chh + gy, gridClip: [6, y0 - 16, x0 + 3 * cw + 2 * gx + 30, gridH], scroll: true,
      title: ph ? null : [20, 50, 420, 44, 40],                     // ★ D15: the phone drops "CUSTOMIZATION" (the open tab says where you are)
      tabs: [0, 1, 2, 3].map((i) => [x0 + i * (tW + 6), tY]), tabSize: [tW, ph ? 44 : 46], tabFs: ph ? 18.5 : 19,
      tabSplat: null,
      name: [cx - 200, ph ? 66 : 110, 400, 50, ph ? 40 : 46], kills: [cx - 100, ph ? 118 : 168, 200, 40], killsFs: [17, 24],
      art: ph ? [cx - 165, 160, 330, 220] : [cx - 145, 216, 290, 300],
      test: [cx - 105, testY, 210, 64, 36], testSplat: [cx - 120, testY + 32, 140, 5.2],
      side: [W - 14 - 300, testY + 4, 300, 56, 56, "row"],
      panels: pl, rows: rowsB, ribFs: 18.5, valFs: 50 * sk * 1.1, shortLabels: true, ribK: sk,
      cur, back: { box: [14, H - (ph ? 70 : 74), 176, 58], fs: 27.7 }, topbar: [0, 0, 192, 51.2],
      behind: [[70, 70, 12, [-4, 5]], [92, 87, 10, [2, -3]], [80, 80, -18, [10, -12]]],
      border: null, toast: [cx - 280, H - (ph ? 70 : 76), 560, 56, 22], pas: [W - 14 - 380, ph ? 120 : 190, 380, 260] };
  }
  FW.touchGeom = touchGeom;

  // ---------- DOM helpers ----------
  const h = (tag, cls, parent) => K.h(tag, cls, parent);
  const place = (e, x, y, w, ht) => { e.style.left = x + "px"; e.style.top = y + "px"; if (w != null) e.style.width = w + "px"; if (ht != null) e.style.height = ht + "px"; return e; };
  const img = (parent, file, x = 0, y = 0, w = null, ht = null) => { const e = h("img", "fw-img", parent); e.src = ART + file; return place(e, x, y, w, ht); };
  const div = (parent, cls, x, y, w, ht) => place(h("div", cls || "fw-abs", parent), x, y, w, ht);
  const txt = (parent, s, box, fs, color = "#fff", align = "") => {
    const e = div(parent, "fw-txt" + (align ? " " + align : ""), box[0], box[1], box[2], box[3]);
    e.textContent = s; e.style.fontSize = fs + "px"; e.style.color = color; return e;
  };
  // fit a label into maxW: FredokaOne's average advance is ~0.6 em for caps, ~0.53 em for mixed case
  const fitFs = (s, fs, maxW, min = 12) => { const em = /[a-z]/.test(s) ? 0.53 : 0.62; return Math.max(min, Math.min(fs, maxW / (s.length * em))); };
  const bump = (q) => Math.sin(Math.PI * K.clamp(q));
  let uid = 0;
  function shape(parent, key, x, y, w, ht, fill, shadow, stroke) {
    const S = SHAPES[key], kx = w / S.w, ky = ht / S.h;
    const e = div(parent, "fw-shape", x, y, w, ht);
    const st = stroke ? ` stroke="${stroke[0]}" stroke-width="${stroke[1] / Math.min(kx, ky)}" stroke-linejoin="round"` : "";
    e.innerHTML = `<svg width="${S.vw * kx}" height="${S.vh * ky}" viewBox="0 0 ${S.vw} ${S.vh}" preserveAspectRatio="none" style="position:absolute;left:${-S.ox * kx}px;top:${-S.oy * ky}px;overflow:visible"><path d="${S.d}" fill="${fill}"${st}/></svg>`;
    if (shadow) e.firstChild.style.filter = `drop-shadow(0 ${shadow[0] * ky}px ${shadow[1] * 0.55 * ky}px ${shadow[2]})`;
    e.path = e.querySelector("path");
    e.setFill = (c) => e.path.setAttribute("fill", c);
    e.setStroke = (a) => { e.path.setAttribute("stroke-opacity", a); };
    e.fit = (w2, h2) => { const kx2 = w2 / S.w, ky2 = h2 / S.h, sv = e.firstChild; place(e, null, null, w2, h2); e.style.left = e.style.left; sv.setAttribute("width", S.vw * kx2); sv.setAttribute("height", S.vh * ky2); sv.style.left = -S.ox * kx2 + "px"; sv.style.top = -S.oy * ky2 + "px"; };
    return e;
  }
  // the card's Shade: #151515 from clear at the top to solid at the bottom (your gradient's stops); `full` = the locked card's 175 x 198 one
  function shadeSvg(parent, x, y, w, ht, full) {
    const S = SHAPES.shade, id = "shd" + uid++;
    const e = div(parent, "fw-shape", x, y, w, ht);
    const st = [[0.022, 0], [0.174, 0.15], [0.419, 0.43], [0.618, 0.67], [0.843, 0.99], [0.867, 1]].map(([p, a]) => `<stop offset="${p}" stop-color="#151515" stop-opacity="${full ? Math.min(1, a + 0.3) : a}"/>`).join("");
    e.innerHTML = `<svg width="100%" height="100%" viewBox="0 0 ${S.vw} ${S.vh}" preserveAspectRatio="none" style="position:absolute;left:0;top:0"><defs><linearGradient id="${id}" x1="0" y1="0" x2="0" y2="1">${st}</linearGradient></defs><path d="${S.d}" fill="url(#${id})"/></svg>`;
    return e;
  }
  // the bold halftone at the top-right of a shape, clipped by it: white at 25 % on colour (Card Texture), dark #151515 at 20 % on white (Tab / Test Texture)
  function halftone(parent, key, w, ht, tw, th, dark) {
    if (!TEX.on) return null;
    const S = SHAPES[key], kx = w / S.w, ky = ht / S.h;
    const e = div(parent, "fw-tex", w - tw, 0, tw, th), s = e.style;
    if (dark) { s.background = "#151515"; const dots = `url(${ART}tex/tex_halftone_bold.png)`, sh = maskURL(S);
      s.webkitMaskImage = s.maskImage = `${dots}, ${sh}`; s.webkitMaskComposite = "source-in"; s.maskComposite = "intersect";
      s.webkitMaskRepeat = s.maskRepeat = "no-repeat"; s.webkitMaskSize = s.maskSize = `${tw}px ${th}px, ${S.vw * kx}px ${S.vh * ky}px`;
      s.webkitMaskPosition = s.maskPosition = `0 0, ${-(w - tw) - S.ox * kx}px ${-S.oy * ky}px`; }
    else { s.backgroundImage = `url(${ART}tex/tex_halftone_bold.png)`; s.backgroundSize = "cover"; s.backgroundRepeat = "no-repeat";
      s.webkitMaskImage = s.maskImage = maskURL(S); s.webkitMaskRepeat = s.maskRepeat = "no-repeat";
      s.webkitMaskSize = s.maskSize = `${S.vw * kx}px ${S.vh * ky}px`; s.webkitMaskPosition = s.maskPosition = `${-(w - tw) - S.ox * kx}px ${-S.oy * ky}px`; }
    e.base = dark ? 0.2 : 0.25; s.opacity = 0;
    return e;
  }
  // one of your Map Voting splats (Splat Shape mask + Ink), centred at (cx, cy), turned deg (Figma sign)
  const splatEl = (parent, cx, cy, w, ht, deg, color) => { const e = div(parent, "fw-splat", cx - w / 2, cy - ht / 2, w, ht); e.style.transform = `rotate(${-deg}deg)`; if (color) e.style.background = color; return e; };
  // a skin's two-colour placeholder look (SkinLook: the Ivory parts take one colour, the Dark parts the other) as an SVG filter
  let filterRoot = null;
  const skinFilter = (ivory, dark) => {
    if (!ivory) return "none";
    if (!filterRoot) { filterRoot = document.createElementNS("http://www.w3.org/2000/svg", "svg"); filterRoot.setAttribute("width", 0); filterRoot.setAttribute("height", 0); filterRoot.style.position = "absolute"; document.body.appendChild(filterRoot); }
    const id = "skin" + uid++, hx = (c) => [1, 3, 5].map((i) => parseInt(c.slice(i, i + 2), 16) / 255);
    const a = hx(dark), b = hx(ivory);
    filterRoot.insertAdjacentHTML("beforeend", `<filter id="${id}" color-interpolation-filters="sRGB"><feColorMatrix type="saturate" values="0"/><feComponentTransfer>${["R", "G", "B"].map((c, i) => `<feFunc${c} type="table" tableValues="${a[i]} ${(a[i] + b[i]) / 2} ${b[i]} ${b[i]}"/>`).join("")}</feComponentTransfer></filter>`);
    return `url(#${id})`;
  };
  FW.skinFilter = skinFilter;

  // one animated thing: alpha, offset, scale, turn, hover / press / pop
  function node(el, o = {}) {
    const n = { el, a: K.val(o.a != null ? o.a : 1), dx: K.val(0), dy: K.val(0), s: K.val(1), rot: o.rot || K.val(0), hov: K.val(0), press: K.val(0), pop: K.val(0), shake: K.val(0), popK: o.popK || 0.08, grow: o.grow != null ? o.grow : 0.05, pk: o.pk || 0.06 };
    if (o.origin) el.style.transformOrigin = o.origin;
    K.onRender(() => {
      const sc = n.s.v * (1 + n.grow * n.hov.v - n.pk * n.press.v + n.popK * bump(n.pop.v));
      const sx = 7 * Math.sin(n.shake.v * Math.PI * 6) * (1 - n.shake.v);
      el.style.opacity = n.a.v;
      el.style.transform = `translate(${n.dx.v + sx}px, ${n.dy.v}px) rotate(${-n.rot.v}deg) scale(${sc})`;
    });
    n.tap = () => { n.press.to(1, 60, "inQuad"); n.press.to(0, 140, "outBack", 60); };
    n.popIt = (ms = 220) => { n.pop.set(0); n.pop.to(1, ms, "outQuad"); };
    n.deny = () => { n.shake.set(0); n.shake.to(1, 250, "linear"); };
    return n;
  }

  // ---------- ink: the game's InkSplat language (reference/ui_motion/PLAN.md §2.2), as FinalSettings, Missions, Shop, Inventory ----------
  const PRE = { Splat: [0.2, 1.12, 0.09, 0.23, 24], Panel: [0.6, 1.04, 0.1, 0.24, 4], Stamp: [1.6, 0.96, 0.08, 0.18, 6], Dot: [0, 1.15, 0.06, 0.14, 0] };
  const q4 = (u) => 1 - Math.pow(1 - u, 4), c3 = (u) => 1 - Math.pow(1 - u, 3);
  FW.landS = (t, p) => { const [st, pk, pa, rest] = PRE[p]; if (t <= 0) return st; if (t < pa) return st + (pk - st) * q4(t / pa); if (t < rest) return pk + (1 - pk) * c3((t - pa) / (rest - pa)); return 1; };
  const landTurn = (t, p, sign) => sign * PRE[p][4] * (1 - q4(Math.min(1, Math.max(0, t) / PRE[p][3])));
  let inkSeed = 7;
  const rnd = () => ((inkSeed = (inkSeed * 16807) % 2147483647) / 2147483647);
  function makeFx(root, W, H) {
    const top = div(root, "fw-abs", 0, 0, W, H); top.style.pointerEvents = "none"; top.style.zIndex = 40;
    const box = (el) => { const R0 = root.getBoundingClientRect(), k = R0.width / W, r = el.getBoundingClientRect(); return { x: (r.left - R0.left) / k, y: (r.top - R0.top) / k, w: r.width / k, h: r.height / k }; };
    let fadeAll = () => 1;
    function drops(cx, cy, r, n, color, o = {}) {
      const S = INK.size; r *= S; n = Math.max(2, Math.round(n * (0.5 + 0.5 * S)));
      for (let i = 0; i < n; i++) {
        const a = (i / n) * Math.PI * 2 + (rnd() - 0.5) * 0.7, d0 = 0.9 * r, dist = (0.15 + 0.45 * rnd()) * r * (o.spread || 1);
        const size = (o.size || 10) * (0.4 + 0.6 * S) * (0.6 + 0.8 * rnd()), sit = 0.35 + 0.2 * rnd(), t0 = K.t + (o.delay || 0);
        const e = div(top, "fw-drop", 0, 0, size, size); e.style.background = color; e.style.opacity = 0;
        if (color === "#ffffff" || color === "#fff") e.style.boxShadow = "0 0 0 1.5px rgba(0,0,0,.18)";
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
    const live = (fn) => (...a) => { if (INK.on) fn(...a); };
    return { top, box, setFade: (fn) => (fadeAll = fn), spray: live((x, y, r, n, color = C.green, delay = 0) => drops(x, y, r, n, color, { delay })) };
  }
  // a splat that lands (the kit's Stamp, at the ink's quarter pace) and stays, then dries when told
  function stayingSplat(el, deg, a0 = 0) {
    const S = { el, deg, a: K.val(a0), dry: K.val(0), t0: -1e9, sign: 1, k: 0, bumpV: K.val(0) };
    K.onRender((t) => { const u = (t - S.t0) / INK.TS, sc = INK.on && u >= 0 ? FW.landS(u, "Stamp") : 1, rot = INK.on && u >= 0 ? landTurn(u, "Stamp", S.sign) : 0;
      el.style.transform = `rotate(${-deg + rot}deg) scale(${sc * (1 - 0.15 * S.dry.v) * (1 + 0.15 * bump(S.bumpV.v))})`; el.style.opacity = S.a.v * (1 - S.dry.v); });
    S.land = (fx, drops = 3, color) => { if (color) el.style.background = color; S.k += 1; S.t0 = K.t; S.sign = rnd() < 0.5 ? -1 : 1; S.a.set(1); S.dry.set(0);
      if (drops && fx) { const c = fx.box(el); fx.spray(c.x + c.w / 2, c.y + c.h / 2, Math.max(c.w, c.h) * 0.32, drops, color || el.style.background || C.green); } return S.k; };
    S.show = () => { S.t0 = -1e9; S.a.set(1); S.dry.set(0); };
    S.dryOut = (ms = 200) => S.dry.to(1, ms, "inQuad");
    S.click = (fx, color, drops = 6, hold = 350) => { const k = S.land(fx, drops, color); K.after(hold, () => { if (S.k === k) S.dryOut(200); }); };
    S.bump = () => { S.bumpV.set(0); S.bumpV.to(1, 200, "outQuad"); };
    return S;
  }
  // five small stars (Rarity.lua's 1-5), drawn (FredokaOne has no star glyph)
  const STAR = "M12 1.6l3.09 6.26 6.91 1-5 4.87 1.18 6.88L12 17.36l-6.18 3.25L7 13.73 2 8.86l6.91-1z";
  const stars = (parent, n, box, size) => { const e = div(parent, "fw-abs", box[0], box[1], box[2], box[3]); const gap = size * 0.06, tot = n * size + (n - 1) * gap;
    e.innerHTML = Array.from({ length: n }, (_, i) => `<svg width="${size}" height="${size}" viewBox="0 0 24 24" style="position:absolute;left:${(box[2] - tot) / 2 + i * (size + gap)}px;top:${(box[3] - size) / 2}px"><path d="${STAR}" fill="#ffd84a" stroke="#151515" stroke-width="1.6" stroke-linejoin="round"/></svg>`).join(""); return e; };

  // ---------- a card: plate + face (the item's rarity colour), Shade, Card Texture, the picture, the "Lvl" tag (stars on a skin),
  // a locked card's shade + lock + price (or a skin's source), SOON, and the Selected look (bigger, white edge, your cyan name tag) ----------
  function buildCard(layer, G, it, o = {}) {
    const k = G.k, Rk = it.soon ? { face: "#5b5b5b", plate: "#3a3a3a", label: "SOON" } : RANK[it.rank];
    const el = div(layer, "fw-abs", 0, 0, 175 * k, 198 * k);   // the card's rest box: hover / press scale about its centre, the ring and cursor find it
    const sel = K.val(0), lift = K.val(0), px = K.val(0), py = K.val(0), lockV = K.val(it.locked ? 1 : 0), sheen = K.val(0), nameV = K.val(0);
    const plate = shape(el, "plate", 0, 0, 175 * k, 198 * k, Rk.plate, null, ["#ffffff", 3 * k]);
    const face = shape(el, "face", 0, 0, 169.8 * k, 193.3 * k, Rk.face, [2, 6, "rgba(0,0,0,.35)"]);
    const faceSh = shadeSvg(el, 0, 0, 169.8 * k, 193.3 * k);
    const texHold = div(el, "fw-abs", 0, 0, 194.1 * k, 211.8 * k);
    const tex = halftone(texHold, "face", 194.1 * k, 211.8 * k, 143 * k, 144.5 * k);
    const artBox = div(el, "fw-abs", 0, 0, 0, 0);
    const pic = img(artBox, it.art, 0, 0, 1, 1); pic.style.objectFit = "contain"; pic.style.width = "100%"; pic.style.height = "100%";
    if (it.filter) pic.style.filter = it.filter;
    if (it.icon) pic.style.transform = "scale(.78)";
    if (it.soon) pic.style.opacity = 0.35;
    const sh = FW.SHEEN.on && it.rank >= R.E ? div(el, "fw-sheen", 0, 0, 0, 0) : null;
    // the locked look: your Shade over the whole card, the lock, the price (a skin: where it drops)
    const lockG = div(el, "fw-abs", 0, 0, 175 * k, 198 * k);
    shadeSvg(lockG, 0, 0, 175 * k, 198 * k, true);
    const lockIc = div(lockG, "fw-abs", (531.3 + 9 - 478) * k, (347.5 - 290) * k, 53.7 * k, 62.7 * k);
    shape(lockIc, "lock", 0, 0, 53.7 * k, 62.7 * k, "#000");
    const lockN = node(lockIc, { origin: "50% 50%" });
    const priceS = it.price != null ? (o.frame ? it.price : K.fmt(it.price)) : it.source || "";
    const pfs = it.price != null ? 30 : fitFs(priceS, 17, 160, 11);
    const price = txt(lockG, priceS, [0, (394 - 290) * k, 175 * k, 36 * k], pfs * k, "#fff", "c o");
    if (it.price != null && !o.frame) { const ci = h("img", "fw-img", price); ci.src = ART + "icon_coin.png"; ci.style.position = "static"; ci.style.width = ci.style.height = 30 * k + "px"; ci.style.marginRight = 5 * k + "px"; price.prepend(ci); }
    if (!it.locked) lockG.style.display = "none";
    // the tag: "Lvl: N" (a gun), stars (a skin), SOON
    const tagG = div(el, "fw-abs", 0, 0, 0, 0);
    const tagS = shape(tagG, "tag", 0, 0, 91.9 * k, 29.2 * k, C.tag, [4, 6, "rgba(0,0,0,.35)"]);
    const tagT = it.stars ? null : txt(tagG, it.soon ? "SOON" : it.tagText || "Lvl: " + FW.lvl(it.kills), [0, 0, 91.9 * k, 29.2 * k], 20 * k, "#fff", "c");
    const tagStars = it.stars ? stars(tagG, it.stars, [0, 0, 91.9 * k, 29.2 * k], 15 * k) : null;
    // the Selected look's name tag (your cyan "Okay Button" with its arrow)
    const nameG = div(el, "fw-abs", 0, 0, 172.4 * k, 76.7 * k);
    const nm = it.label || it.name, nfs = fitFs(nm, 28, 126 + 20, 17), nw = Math.max(172.4, nm.length * nfs * 0.53 + 52);
    const nameS = shape(nameG, "nameTag", 0, 0, nw * k, 76.7 * k, C.name, [3.84, 7.68, "rgba(0,0,0,.4)"], ["#ffffff", 3 * k]);
    const nameT = txt(nameG, nm, [10 * k, 38 * k, (nw - 18) * k, 35 * k], nfs * k, "#151515", "c");
    const nameN = node(nameG, { origin: "30% 70%" });
    const n = node(el, { origin: "50% 50%", grow: 0.04, pk: 0.04 });
    const lerp = (a, b, p) => a.map((v, i) => v + (b[i] - v) * p);
    const set = (e, b) => { e.style.left = b[0] * k + "px"; e.style.top = b[1] * k + "px"; e.style.width = b[2] * k + "px"; e.style.height = b[3] * k + "px"; };
    K.onRender(() => {
      const s = sel.v;
      el.style.left = px.v + "px"; el.style.top = py.v + "px";
      const P = lerp(REST.plate, SEL.plate, s), F = lerp(REST.face, SEL.face, s), A = lerp(REST.art, SEL.art, s), T = lerp(REST.tag, SEL.tag, s);
      set(plate, P); plate.fit(P[2] * k, P[3] * k); plate.setStroke(K.clamp(s));
      set(face, F); face.fit(F[2] * k, F[3] * k); set(faceSh, F); set(texHold, F);
      if (tex) { tex.style.left = (F[2] - 143) * k + "px"; tex.style.opacity = tex.base * K.clamp(s); }
      set(artBox, A); artBox.style.transform = `translateY(${-8 * k * lift.v}px)`;
      set(tagG, T); tagG.style.transform = `scale(${T[3] / 29.2})`; tagG.style.transformOrigin = "0 0"; tagG.style.width = 91.9 * k + "px"; tagG.style.height = 29.2 * k + "px";
      set(lockG, [0, 0, 175, 198]); lockG.style.opacity = lockV.v;
      nameG.style.left = (SEL.name[0] - (nw - 172.4) * 0.15) * k + "px"; nameG.style.top = SEL.name[1] * k + "px";
      face.firstChild.style.filter = `drop-shadow(0 ${(2 + 6 * lift.v) * k}px ${(3.3 + 6 * lift.v) * k}px rgba(0,0,0,${0.35 + 0.15 * lift.v}))`;
      if (sh) { set(sh, F); const p = sheen.v; sh.style.opacity = p > 0 && p < 1 ? 1 : 0; sh.style.backgroundPosition = `${-160 + 320 * p}% 0`; sh.style.backgroundSize = "200% 100%";
        sh.style.webkitMaskImage = sh.style.maskImage = maskURL(SHAPES.face); sh.style.webkitMaskSize = sh.style.maskSize = "100% 100%"; }
    });
    nameN.a.set(0); nameN.s.set(0);
    Object.assign(n, { it, Rk, sel, lift, px, py, lockV, lockN, lockG, sheen, nameN, nameG, nameT, tagG, tagT, price, w: 175 * k, h: 198 * k, k, alive: true, isSel: false, pic });
    // M5: the Selected look (0.18 s Back Out; back 0.14 s Cubic Out), the name tag pops (UIScale 0 -> 1, 0.24 s Back Out + fade 0.10)
    n.select = (on, now) => {
      if (on === n.isSel && !now) return; n.isSel = on;
      if (now) { sel.set(on ? 1 : 0); nameN.s.set(on ? 1 : 0); nameN.a.set(on ? 1 : 0); return; }
      if (on) { sel.to(1, 180, "outBack"); nameN.s.set(0); nameN.a.set(0); nameN.s.to(1, 240, "outBack", 60); nameN.a.to(1, 100, "outQuad", 60);
        if (sh) { sheen.set(0); sheen.to(1, 450, "linear", 120); } }
      else { sel.to(0, 140, "outCubic"); nameN.s.to(0.6, 120, "inCubic"); nameN.a.to(0, 120, "inCubic"); }
    };
    return n;
  }

  // a bar button in your rough style (the TEST / BACK / tab outline): BUY (green, coin + price), SKINS / PASSIVES (dark, tab style)
  function sideBtn(parent, key, label, fill, color, w, ht, fs, icon) {
    const gE = div(parent, "fw-abs", 0, 0, w, ht);
    const sp = stayingSplat(splatEl(gE, 0.075 * ht, ht / 2, 1.43 * ht, 1.43 * ht, 9, color), 9);
    const art = shape(gE, key === "buy" ? "test" : "tab", 0, 0, w, ht, fill, [4, 6, "rgba(0,0,0,.35)"]);
    const lab = txt(gE, label, [0, 0, w, ht], fs, "#fff", "c");
    if (icon) { const ci = h("img", "fw-img", lab); ci.src = ART + icon; ci.style.position = "static"; ci.style.width = ci.style.height = fs * 1.1 + "px"; ci.style.marginRight = fs * 0.25 + "px"; lab.prepend(ci); }
    const n = node(gE, { origin: "50% 50%" });
    return Object.assign(n, { key, sp, art, lab, color, w, h: ht, shown: false });
  }

  // ---------- the screen ----------
  // opts: { mode: pc|console|ultrawide|phone|tablet, W, H, closed, hidden, safeScale, frame (your frame as drawn), tab, sel, coins }
  FW.build = (parent, opts) => {
    const mode = opts.mode || "pc", W = opts.W || 1920, H = opts.H || 1080, touch = mode === "phone" || mode === "tablet";
    const G = touch ? touchGeom(W, H, mode) : BOARD;
    const frame = !!opts.frame;
    const scr = div(parent, "fw-screen", 0, 0, W, H);
    const bgImg = img(scr, "bg_weapons.jpg", 0, 0, W, H); bgImg.style.objectFit = "cover";   // Base Color #2FDD78 + Pattern
    let root, bs = 1, bx = 0, by = 0, ext = 0;
    if (G.board) {
      bs = Math.min(W / 1920, H / 1080) * (opts.safeScale || 1);
      bx = (W - 1920 * bs) / 2; by = (H - 1080 * bs) / 2; ext = bx / bs;
      root = div(scr, "fw-board", 0, 0, 1920, 1080);
      root.style.transform = `translate(${bx}px, ${by}px) scale(${bs})`;
    } else { root = div(scr, "fw-abs", 0, 0, W, H); root.style.transformOrigin = "50% 50%"; }
    const ui = { mode, G, scr, root, W, H, bs, touch, frame };
    const RW = G.board ? 1920 : W, RH = G.board ? 1080 : H;
    const fx = makeFx(root, RW, RH); ui.fx = fx;
    const A = (ui.A = { all: K.val(1), allS: K.val(1), bg: K.val(1) });
    fx.setFade(() => A.all.v);
    const pinL = opts.safeScale ? 0 : -ext, pinR = opts.safeScale ? 0 : ext;     // ★ D16: edge pins on 21:9
    const layer = (p, x = 0) => div(p, "fw-abs", x, 0);
    const leftL = layer(root, pinL), rightL = layer(root, pinR);
    const tb = G.topbar; img(touch ? root : leftL, "topbar.png", tb[0], tb[1], tb[2], tb[3]);

    // the card grid: clipped (it scrolls when a tab has more than fits: the Ink AK's 14 skins), your corner splats behind
    const GC = G.gridClip, clip = div(root, "fw-clip", GC[0], GC[1], GC[2], GC[3]);
    if (G.scroll || true) { const m = "linear-gradient(180deg, transparent 0, #000 16px, #000 calc(100% - 26px), transparent 100%)"; clip.style.webkitMaskImage = clip.style.maskImage = m; }
    const grid = div(clip, "fw-abs", -GC[0], -GC[1]);
    const scrollV = K.val(0);
    const behindL = layer(grid), cardL = layer(grid);
    K.onRender(() => { grid.style.transform = `translateY(${-scrollV.v}px)`; });
    const behindN = [];
    if (FW.SPLATS.on) G.behind.forEach(([w2, h2, deg]) => { const e = splatEl(behindL, 0, 0, w2, h2, deg, "#fff"); const sx = K.val(0), sy = K.val(0), a = K.val(1);
      K.onRender(() => { e.style.left = sx.v - w2 / 2 + "px"; e.style.top = sy.v - h2 / 2 + "px"; e.style.opacity = a.v * A.bg.v; }); behindN.push({ e, sx, sy, a }); });
    const slotOf = (i) => { if (i < G.slots.length) return G.slots[i]; const p = G.slots[i % G.perRow]; return [p[0], p[1] + Math.floor(i / G.perRow) * G.rowStep]; };
    const spots = (n) => { const k = G.k, cw = 175 * k, chh = 198 * k, per = G.perRow, last = n - 1, r0 = per * Math.floor(last / per);
      const tr = slotOf(Math.min(per - 1, last)), br = slotOf(last), bl = slotOf(r0), O = G.behind.map((b) => b[3]);
      return [[tr[0] + cw + O[0][0] * k, tr[1] + O[0][1] * k], [br[0] + cw + O[1][0] * k, br[1] + chh + O[1][1] * k], [bl[0] + O[2][0] * k, bl[1] + chh + O[2][1] * k]]; };
    const placeSplats = (n, ms = 0) => behindN.forEach((b, j) => { if (!n) { b.a.to(0, 120); return; } const [x, y] = spots(n)[j]; b.a.to(1, 120); if (ms) { b.sx.to(x, ms, "outCubic"); b.sy.to(y, ms, "outCubic"); } else { b.sx.set(x); b.sy.set(y); } });

    // the title ("CUSTOMIZATION"; in the skins view "INK AK SKINS"), rolls on change
    const T0 = G.title || [-2000, -2000, 400, 40, 30], titleG = div(root, "fw-clip", T0[0], T0[1] - 8, T0[2] + 300, T0[3] + 16);
    const tA = txt(titleG, "CUSTOMIZATION", [0, 8, T0[2] + 300, T0[3]], T0[4]), tB = txt(titleG, "", [0, 8, T0[2] + 300, T0[3]], T0[4]);
    tA.style.textShadow = tB.style.textShadow = "0 4px 0 rgba(0,0,0,.18)";
    const titleN = node(titleG), tRoll = K.val(0);
    K.onRender(() => { const r = tRoll.v, hh = T0[3]; tA.style.transform = `translateY(${-r * hh}px)`; tA.style.opacity = 1 - r; tB.style.transform = `translateY(${(1 - r) * hh}px)`; tB.style.opacity = r; });
    const setTitle = (s) => { tB.textContent = s; tRoll.set(0); tRoll.to(1, 180, "outCubic"); K.after(200, () => { tA.textContent = s; tRoll.set(0); }); };

    // the tabs (your Mechanic's Shack groups): the open one white with a black label, your white splat at its left end and the dark halftone
    const [tw, th] = G.tabSize;
    const tabSplatL = layer(root);   // every tab's splat sits under all the tabs (a splat must not cover its neighbour)
    const tabs = D.tabs.map((tb2, i) => {
      const [x, y] = G.tabs[i], gE = div(root, "fw-abs", x, y, tw, th);
      // your PRIMARY splat keeps its spot relative to its tab (21 px left of it, mid-height); touch: 1.6 x the tab's height at its left end
      const TSp = G.tabSplat, spE = TSp ? splatEl(tabSplatL, x + TSp[0] - G.tabs[0][0], y + TSp[1] - G.tabs[0][1], TSp[2], TSp[2], TSp[3], "#fff") : splatEl(tabSplatL, x + 0.075 * th, y + th / 2, 1.6 * th, 1.6 * th, 5.2, "#fff");
      const sp = stayingSplat(spE, TSp ? TSp[3] : 5.2);
      const art = shape(gE, "tab", 0, 0, tw, th, C.tab);
      const tex = halftone(gE, "tab", tw, th, 143 * th / 103, 144 * th / 103, true);
      const lab = txt(gE, tb2.label, [0, 0, tw, th], fitFs(tb2.label, G.tabFs, tw - 14), "#fff", "c");
      const on = K.val(0);
      K.onRender(() => { art.setFill(K.mix(C.tab, "#ffffff", on.v)); lab.style.color = K.mix("#ffffff", "#000000", on.v); if (tex) tex.style.opacity = tex.base * on.v; });
      return Object.assign(node(gE, { origin: "50% 50%" }), { on, sp, lab });
    });

    // the centre: the item's name, Total Kills, the picture, TEST (+ its splat and halftone), and the side buttons
    const N0 = G.name, nameG = div(root, "fw-clip", N0[0] - 200, N0[1] - 10, N0[2] + 400, N0[3] + 20);
    const nA = txt(nameG, "", [0, 10, N0[2] + 400, N0[3]], N0[4], "#fff", "c"), nB = txt(nameG, "", [0, 10, N0[2] + 400, N0[3]], N0[4], "#fff", "c");
    nA.style.textShadow = nB.style.textShadow = "0 5px 0 rgba(0,0,0,.18)";
    const nRoll = K.val(0), nameN = node(nameG);
    K.onRender(() => { const r = nRoll.v, hh = 22; nA.style.transform = `translateY(${-r * hh}px)`; nA.style.opacity = 1 - r; nB.style.transform = `translateY(${(1 - r) * hh}px)`; nB.style.opacity = r; });
    const KL = G.kills, killsG = div(root, "fw-abs", KL[0], KL[1], KL[2], KL[3]);
    shape(killsG, "kills", 0, 0, KL[2], KL[3], C.tab);
    const kLab = txt(killsG, "Total Kills:", [KL[2] * 0.124, 0, KL[2] * 0.5, KL[3]], G.killsFs[0]);
    const killsV = K.val(0), kNum = txt(killsG, "0", [KL[2] * 0.6, 0, KL[2] * 0.33, KL[3]], G.killsFs[1], "#fff", "c");
    const killsN = node(killsG, { origin: "50% 50%" });
    let killsFixed = null;
    K.onRender(() => { kNum.textContent = killsFixed != null ? killsFixed : K.fmt(Math.round(killsV.v)); });
    const AR = G.art, artG = div(root, "fw-abs", AR[0], AR[1], AR[2], AR[3]);
    const mkArt = () => { const e = div(artG, "fw-abs", 0, 0, AR[2], AR[3]); const im = img(e, "gun_blaster.png", 0, 0, AR[2], AR[3]); im.style.objectFit = "contain"; e.im = im; return Object.assign(node(e, { origin: "50% 55%" }), { im }); };
    const arts = [mkArt(), mkArt()]; let artCur = 0; arts[1].a.set(0);
    const TS0 = G.test, testG = div(root, "fw-abs", TS0[0], TS0[1], TS0[2], TS0[3]);
    const TSp = G.testSplat, tSplatEl = splatEl(testG, TSp[0] - TS0[0], TSp[1] - TS0[1], TSp[2], TSp[2], TSp[3], "#fff");
    const testSp = stayingSplat(tSplatEl, TSp[3], frame || FW.TESTSPLAT.mode === "rest" ? 1 : 0);
    const testArt = shape(testG, "test", 0, 0, TS0[2], TS0[3], "#fff");
    const testTex = halftone(testG, "test", TS0[2], TS0[3], 143 * TS0[3] / 103, 144 * TS0[3] / 103, true);
    if (testTex) testTex.style.opacity = testTex.base;
    txt(testG, "TEST", [0, 0, TS0[2], TS0[3]], TS0[4], "#000", "c");
    const test = node(testG, { origin: "50% 50%" });
    // side buttons: SKINS / PASSIVES (an owned gun with skins), BUY (a locked gun) — hidden until usable (your 11-04 rule)
    const SD = G.side, sideG = div(root, "fw-abs", SD[0], SD[1], SD[2], SD[4]);
    const rowSide = SD[5] === "row";
    const sw2 = rowSide ? (SD[2] - 10) / 2 : SD[2];
    const side = {
      skins: sideBtn(sideG, "skins", "SKINS", C.tab, C.tab, sw2, SD[3], rowSide ? 21 : 20),
      passives: sideBtn(sideG, "passives", "PASSIVES", C.tab, C.tab, sw2, SD[3], rowSide ? 21 : 20),
      buy: sideBtn(sideG, "buy", "0", C.green, C.green, SD[2], SD[4], rowSide ? 30 : 36, "icon_coin.png"),
    };
    if (rowSide) { side.passives.el.style.left = sw2 + 10 + "px"; } else { side.passives.el.style.top = SD[3] + 8 + "px"; }
    const msgG = div(root, "fw-abs", SD[0] - 20, SD[1] + SD[4] + 6, SD[2] + 40, 26);
    const msg = txt(msgG, "Not enough coins", [0, 0, SD[2] + 40, 26], rowSide ? 17 : 20, "#fff", "c"); msg.style.textShadow = "0 2px 0 rgba(0,0,0,.4)";
    const msgN = node(msgG); msgN.a.set(0);
    Object.values(side).forEach((b) => { b.a.set(0); b.s.set(0); });

    // the stats: your two dark panels (Panel Left / Right), six ribbons, six values (count up / roll on change)
    const panelsN = G.panels.map(([key, x, y, w, ht], i) => { const gE = div(rightL === root ? root : root, "fw-abs", x, y, w, ht);
      shape(gE, key, 0, 0, w, ht, C.panel, [7.68, 13.44, "rgba(0,0,0,.35)"]); return node(gE, { origin: "50% 50%" }); });
    let borderS = null;
    if (FW.SPLATS.on && G.border) { const B = G.border; borderS = splatEl(root, B[0], B[1], B[2], B[2], B[3], "#fff"); root.insertBefore(borderS, panelsN[0].el); }
    const rk = G.ribK || 1;
    const rows = G.rows.map(([rx, ry, vx, vt], i) => {
      const rg = div(root, "fw-abs", rx, ry, 197 * rk, 50 * rk);
      shape(rg, "ribbon", 0, 0, 197 * rk, 50 * rk, C.ribbon, [2.88, 4.8, "rgba(0,0,0,.35)"], ["#ffffff", 2.88 * rk]);
      const lab = txt(rg, "", [0, 0, 197 * rk, 50 * rk], G.ribFs, "#fff", "c"); lab.style.transform = "rotate(-2.5deg)";
      const vg = div(root, "fw-clip", vx - 130 * rk, vt, 260 * rk, 61 * rk);
      const vA = txt(vg, "", [0, 0, 260 * rk, 61 * rk], G.valFs, "#fff", "c"), vB = txt(vg, "", [0, 0, 260 * rk, 61 * rk], G.valFs, "#fff", "c");
      const roll = K.val(0), num = K.val(0); let numeric = null, dec = 0;
      K.onRender(() => { const r = roll.v; if (numeric != null) { vA.textContent = (dec ? num.v.toFixed(dec) : K.fmt(Math.round(num.v))) + numeric; vA.style.opacity = 1; vA.style.transform = ""; vB.style.opacity = 0; return; }
        vA.style.transform = `translateY(${-r * 40}px)`; vA.style.opacity = 1 - r; vB.style.transform = `translateY(${(1 - r) * 40}px)`; vB.style.opacity = r; });
      const n = Object.assign(node(rg, { origin: "50% 50%", popK: 0.06 }), { lab, vA, vB, vg, vN: node(vg, { origin: "50% 50%" }), roll, num });
      // a value: numbers count (0.30 s Quad Out), words roll (0.18 s Cubic Out)
      n.setVal = (s, now, from) => {
        const m = /^([0-9.,]+)(.*)$/.exec(s);
        if (m && !/×/.test(s)) { const v = parseFloat(m[1].replace(/,/g, "")); dec = (m[1].split(".")[1] || "").length; numeric = m[2];
          if (now) num.set(v); else { if (from != null) num.set(from); num.to(v, 300, "outQuad"); } }
        else { numeric = null; if (now) { vA.textContent = s; roll.set(0); } else { vB.textContent = s; roll.set(0); roll.to(1, 180, "outCubic"); K.after(200, () => { vA.textContent = s; roll.set(0); }); } }
      };
      n.setLab = (s) => { lab.textContent = s; lab.style.fontSize = Math.min(G.ribFs, (150 * rk) / (s.length * 0.6)) + "px"; };
      return n;
    });

    // currency (coins + gems, each with its "+"), as LobbyHUDNewPolished / Missions / Shop / Inventory
    const curs = {};
    for (const [kk, Cg] of Object.entries(G.cur)) {
      const gE = div(rightL, "fw-abs", 0, 0);
      div(gE, "fw-holder", ...Cg.hold);
      const ic = img(gE, Cg.icon[4], Cg.icon[0], Cg.icon[1], Cg.icon[2], Cg.icon[3]);
      const num = txt(gE, "", [Cg.num[0], Cg.num[1], Cg.num[2], Cg.num[3]], Cg.num[4], "#fff", "c");
      const pg = div(gE, "fw-abs", ...Cg.plus); img(pg, kk === "coin" ? "plus_coin.png" : "plus_gem.png", 0, 0, Cg.plus[2], Cg.plus[3]);
      const plus = node(pg, { origin: "50% 50%" });
      const v = K.val(frame || opts.wide ? 999999 : kk === "coin" ? (opts.coins != null ? opts.coins : D.coins) : D.gems);   // wide = the widest value, as your frame keeps it
      const pt = div(gE, "fw-plus", Cg.icon[0] + Cg.icon[2] * 0.2, Cg.hold[1] + Cg.hold[3] + 6); pt.style.fontSize = Cg.num[4] * 0.9 + "px"; pt.style.opacity = 0;
      curs[kk] = Object.assign(node(gE), { icon: ic, num, plus, v, bumpV: K.val(0), pt, ptV: K.val(0) });
      ic.style.transformOrigin = "50% 50%";
      K.onRender(() => { num.textContent = K.fmt(Math.round(v.v)); ic.style.transform = `scale(${1 + 0.18 * bump(curs[kk].bumpV.v)})`; num.style.transform = `scale(${1 + 0.08 * bump(curs[kk].bumpV.v)})`;
        const p = curs[kk].ptV.v; pt.style.opacity = p > 0 && p < 1 ? Math.min(1, p * 6) * (1 - Math.max(0, (p - 0.6) / 0.4)) : 0; pt.style.transform = `translateY(${-22 * c3(p)}px)`; });
    }

    // BACK (your red "Mechanic's Shack"), with its red click splat at the left end
    const BK = G.back.box, backG = div(leftL, "fw-abs", BK[0], BK[1], BK[2], BK[3]);
    const backSplat = stayingSplat(splatEl(backG, 0.075 * BK[3], BK[3] / 2, 1.43 * BK[3], 1.43 * BK[3], 9, C.red), 9);
    shape(backG, "back", 0, 0, BK[2], BK[3], C.red);
    txt(backG, "BACK", [0, 0, BK[2], BK[3]], G.back.fs, "#fff", "c");
    const back = node(backG, { origin: "50% 50%" });

    // the toast ("Ink Sniper is yours …", your no-Equip rule of 10-29) in the dark tab style
    const TT = G.toast, toastG = div(root, "fw-abs", TT[0], TT[1], TT[2], TT[3]);
    shape(toastG, "kills", 0, 0, TT[2], TT[3], C.tab, [4, 8, "rgba(0,0,0,.4)"]);
    const toastT = txt(toastG, "", [0, 0, TT[2], TT[3]], TT[4], "#fff", "c");
    const toast = node(toastG, { origin: "50% 50%" }); toast.a.set(0); toastG.style.zIndex = 35;

    // the PASSIVES pop-up (a stand-in in the frame's style: ★ D11 design it in Figma first): 3 rows, 2 on, unlocked at 10 / 50 / 150 kills
    const PS = G.pas, pasG = div(root, "fw-abs", PS[0], PS[1], PS[2], PS[3]); pasG.style.zIndex = 30;
    shape(pasG, "panelR", 0, 0, PS[2], PS[3], C.panel, [7.68, 13.44, "rgba(0,0,0,.45)"]);
    const pasT = txt(pasG, "PASSIVES · 2 ON", [0, PS[3] * 0.06, PS[2], PS[3] * 0.14], touch ? 22 : 30, "#fff", "c");
    const pasRows = [0, 1, 2].map((j) => { const ry = PS[3] * (0.25 + j * 0.24), rg = div(pasG, "fw-abs", PS[2] * 0.08, ry, PS[2] * 0.84, PS[3] * 0.2);
      const nm = txt(rg, "", [0, 0, PS[2] * 0.6, PS[3] * 0.1], touch ? 19 : 26, "#fff"), ds = txt(rg, "", [0, PS[3] * 0.1, PS[2] * 0.62, PS[3] * 0.08], touch ? 15 : 19, C.sub);
      const tg = div(rg, "fw-abs", PS[2] * 0.6, PS[3] * 0.02, PS[2] * 0.24, PS[3] * 0.14); const tgS = shape(tg, "tab", 0, 0, PS[2] * 0.24, PS[3] * 0.14, C.green); const tgT = txt(tg, "ON", [0, 0, PS[2] * 0.24, PS[3] * 0.14], touch ? 17 : 22, "#fff", "c");
      return Object.assign(node(rg), { nm, ds, tgS, tgT, tgN: node(tg, { origin: "50% 50%" }) }); });
    const pas = node(pasG, { origin: "100% 100%" }); pas.a.set(0); pas.open = false;

    // console glyphs: LB / RB on the tabs, B on BACK, Y on TEST, X on SKINS
    const glyphs = [];
    if (mode === "console") {
      const gly = (p, t, x, y, sz, col) => { const g2 = div(p, "fw-glyph", x, y, sz, sz); g2.style.background = col; g2.style.fontSize = sz * 0.42 + "px"; g2.textContent = t; glyphs.push(g2); return g2; };
      gly(root, "LB", G.tabs[0][0] - 52, G.tabs[0][1] + 2, 42, "#3a3f4b"); gly(root, "RB", G.tabs[3][0] + tw + 10, G.tabs[3][1] + 2, 42, "#3a3f4b");
      gly(leftL, "B", BK[0] + BK[2] + 14, BK[1] + 20, 44, "#d8344e"); gly(testG, "Y", TS0[2] - 26, -18, 40, "#e0b320");
      const xg = gly(sideG, "X", -20, -16, 34, "#2f7de1"); ui.xGlyph = xg;
    }
    const ring = div(root, "fw-ring", 0, 0, 10, 10); ring.style.opacity = 0; ring.style.zIndex = 50;
    const FR = { x: K.val(0), y: K.val(0), w: K.val(10), h: K.val(10), a: K.val(0) };
    K.onRender(() => { place(ring, FR.x.v - 8, FR.y.v - 8, FR.w.v + 16, FR.h.v + 16); ring.style.opacity = FR.a.v * A.all.v; });

    // the whole screen (close and the TEST hand-off fade everything, the ink included)
    K.onRender(() => {
      root.style.opacity = A.all.v; bgImg.style.opacity = A.bg.v;
      root.style.transform = G.board ? `translate(${bx + bs * 960 * (1 - A.allS.v)}px, ${by + bs * 540 * (1 - A.allS.v)}px) scale(${bs * A.allS.v})` : `scale(${A.allS.v})`;
      if (borderS) borderS.style.opacity = A.bg.v;
      fx.top.style.opacity = A.all.v;
      for (const g2 of glyphs) g2.style.opacity = A.all.v;
    });

    // ---------- state: the open tab, the cards, the selected item, the skins view ----------
    const S = (ui.state = { tab: opts.tab || 0, view: "items", sel: opts.sel || 0, cards: [], coins: curs.coin.v });
    const itemsOf = (ti) => D.tabs[ti].items.map((it) => Object.assign({}, it, { locked: !it.owned && !it.soon && it.price != null }));
    const skinsOf = (id) => (D.skins[id] || []).map(([name, rank, iv, dk, owned, source]) => ({ id: name, name, label: name, art: D.tabs[0].items.find((x) => x.id === id).art, rank, stars: RANK[rank].stars,
      owned, locked: !owned, source, filter: skinFilter(iv, dk), skin: true, tagText: name === "Default" ? "DEFAULT" : null, stars2: name === "Default" ? null : RANK[rank].stars }))
      .map((s) => (s.name === "Default" ? Object.assign(s, { stars: null }) : s));
    const frameItems = () => FRAME.cols.map((rk, i) => ({ id: "f" + i, name: FRAME.tag, art: "gun_blaster.png", rank: rk, owned: i !== FRAME.locked, kills: 196, locked: i === FRAME.locked, price: i === FRAME.locked ? FRAME.price : null }));
    function makeCards(list) {
      S.cards.forEach((c) => { c.alive = false; c.el.remove(); });
      S.cards = list.map((it, i) => { const cd = buildCard(cardL, G, it, { frame }); const [x, y] = slotOf(i); cd.px.set(x); cd.py.set(y); cd.i = i; return cd; });
      // the selected card is drawn last of its row so its bigger look and name tag sit on top
      placeSplats(S.cards.length);
      return S.cards;
    }
    ui.cards = () => S.cards;
    const cur = () => S.list[S.sel];
    // the centre and the stats for an item (now = no motion)
    function showItem(it, now) {
      const nm = (frame ? FRAME.title : S.view === "skins" ? S.gun.name : it.name).toUpperCase();
      if (now) { nA.textContent = nm; } else if (nA.textContent !== nm) { nB.textContent = nm; nRoll.set(0); nRoll.to(1, 160, "outCubic"); K.after(180, () => { nA.textContent = nm; nRoll.set(0); }); }
      const kills = frame ? FRAME.kills : S.view === "skins" ? S.gun.kills : it.kills || 0;
      killsFixed = it.soon ? "–" : null;
      if (now) killsV.set(kills); else killsV.to(kills, 300, "outQuad");
      // the picture: the old one shrinks and fades (0.10 s Quad In), the new one pops from 0.85 and -6° (0.24 s Back Out + fade 0.12)
      const art = frame ? "gun_blaster.png" : it.art, filt = it.filter || "none";
      if (now) { const a = arts[artCur]; a.im.src = ART + art; a.im.style.filter = filt; a.im.style.transform = it.icon ? "scale(.7)" : ""; }
      else { const old = arts[artCur]; artCur = 1 - artCur; const nw = arts[artCur];
        old.s.to(0.9, 100, "inQuad"); old.a.to(0, 100, "inQuad");
        nw.im.src = ART + art; nw.im.style.filter = filt; nw.im.style.transform = it.icon ? "scale(.7)" : "";
        nw.s.set(0.85); nw.rot.set(-6); nw.a.set(0); nw.s.to(1, 240, "outBack", 60); nw.rot.to(0, 240, "outBack", 60); nw.a.to(1, 120, "outQuad", 60); }
      // stats: labels for this kind of item, values count / roll, the ribbons bump
      const st = frame ? D.tabs[0].items[0].stats : S.view === "skins" ? S.gun.stats : it.stats;
      rows.forEach((r, j) => { if (!st) { r.setVal("–", now); return; } const [v, lab, short] = st[j]; r.setLab(G.shortLabels ? short : lab); if (frame) { r.setVal("500", true); return; }
        if (now) r.setVal(v, true); else { K.after(35 * j, () => { r.setVal(v, false); r.popIt(160); }); } });
      // the side buttons: BUY for a locked gun, SKINS + PASSIVES for an owned gun with them (hidden until usable)
      if (!frame && FW.SIDE.on) layoutSide(it, now);
    }
    function layoutSide(it, now) {
      const want = { buy: !!(it.locked && !it.skin && it.price != null), skins: !!(it.owned && !it.skin && (D.skins[it.id] || it.skins)) && S.view === "items", passives: !!(it.owned && !it.skin && (it.passives || it.skins)) && S.view === "items" };
      if (S.view === "skins") { want.skins = true; }
      side.skins.lab.textContent = S.view === "skins" ? "◀ GUNS" : "SKINS";
      if (S.view === "skins") side.skins.lab.textContent = "ALL GUNS";
      if (want.buy) { side.buy.lab.lastChild.textContent = K.fmt(it.price); }
      const passOn = want.passives;
      Object.entries(side).forEach(([key, b], j) => { const on = want[key];
        if (now) { b.shown = on; b.s.set(on ? 1 : 0); b.a.set(on ? 1 : 0); return; }
        if (on && !b.shown) { b.shown = true; b.s.set(0); b.a.set(0); b.s.to(1, 280, "outBack", 160 + 35 * j); b.a.to(1, 120, "outQuad", 160 + 35 * j); }
        else if (!on && b.shown) { b.shown = false; b.s.to(0.6, 160, "inCubic"); b.a.to(0, 160, "inCubic"); } });
      if (!passOn && pas.open) ui.passives(K.t, false);
    }
    function loadTab(ti, now) {
      S.tab = ti; S.view = "items";
      S.list = frame ? frameItems() : itemsOf(ti);
      makeCards(S.list);
      tabs.forEach((tb2, i) => { tb2.on.set(i === ti ? 1 : 0); if (tb2.sp) { if (i === ti) tb2.sp.show(); else tb2.sp.a.set(0); } });
    }
    loadTab(S.tab, true);
    if (!frame && S.sel >= S.list.length) S.sel = 0;
    S.cards[S.sel].select(true, true); S.cards[S.sel].el.style.zIndex = 5;
    showItem(cur(), true);

    // ---------- initial state ----------
    if (opts.closed) {
      S.cards.forEach((cd) => { cd.a.set(0); cd.dy.set(-14); }); S.cards[S.sel].select(false, true);
      tabs.forEach((tb2) => { tb2.a.set(0); tb2.dx.set(-24); if (tb2.sp) tb2.sp.a.set(0); });
      titleN.a.set(0); titleN.dy.set(-14); nameN.a.set(0); nameN.dy.set(-16); killsN.a.set(0); killsN.dy.set(-10);
      arts.forEach((a) => a.a.set(0)); test.a.set(0); test.s.set(0.8); testSp.a.set(0);
      panelsN.forEach((p) => { p.a.set(0); p.dx.set(40); }); rows.forEach((r) => { r.a.set(0); r.s.set(0.6); r.vN.a.set(0); });
      Object.values(side).forEach((b) => { b.a.set(0); b.s.set(0); b.shown = false; });
      Object.values(curs).forEach((c) => { c.a.set(0); c.dy.set(-18); });
      back.a.set(0); back.dx.set(-46); A.bg.set(0);
    }
    if (opts.hidden) { A.all.set(0); A.bg.set(0); }

    // ---------- M1 open (after the SPAWN wipe reveals): ≈ 0.65 s; the Mamba pace, cards 35 ms apart ----------
    ui.open = (t) => K.at(t, () => {
      titleN.a.to(1, 150, "outQuad", 50); titleN.dy.to(0, 150, "outCubic", 50);
      tabs.forEach((tb2, i) => { const d = 80 + 50 * i; tb2.a.to(1, 150, "outQuad", d); tb2.dx.to(0, 150, "outCubic", d); if (i === S.tab && tb2.sp) K.after(d + 120, () => tb2.sp.land(fx, 0, "#fff")); });
      S.cards.forEach((cd, i) => { const d = 200 + 35 * i; cd.a.to(1, 150, "outQuad", d); cd.dy.to(0, 150, "outCubic", d); });
      K.after(200 + 35 * S.cards.length + 40, () => S.cards[S.sel].select(true));
      nameN.a.to(1, 160, "outQuad", 150); nameN.dy.to(0, 160, "outCubic", 150);
      killsN.a.to(1, 150, "outQuad", 200); killsN.dy.to(0, 150, "outCubic", 200); killsV.set(0); killsV.to(cur().kills || 0, 300, "outQuad", 220);
      const a = arts[artCur]; a.s.set(0.85); a.a.to(1, 120, "outQuad", 180); a.s.to(1, 240, "outBack", 180);
      test.a.to(1, 120, "outQuad", 300); test.s.to(1, 180, "outBack", 300);
      if (FW.TESTSPLAT.mode === "rest") K.after(340, () => testSp.land(fx, 0, "#fff"));
      panelsN.forEach((p, i) => { p.a.to(1, 180, "outQuad", 220 + 50 * i); p.dx.to(0, 180, "outCubic", 220 + 50 * i); });
      rows.forEach((r, j) => { const d = 300 + 35 * j; r.a.to(1, 120, "outQuad", d); r.s.to(1, 180, "outBack", d); r.vN.a.to(1, 120, "outQuad", d + 20); });
      const st = cur().stats; if (st) rows.forEach((r, j) => K.after(320 + 35 * j, () => r.setVal(st[j][0], false, 0)));
      Object.values(curs).forEach((c, i) => { c.a.to(1, 160, "outQuad", 100 + 50 * i); c.dy.to(0, 160, "outCubic", 100 + 50 * i); });
      back.a.to(1, 150, "outQuad", 300); back.dx.to(0, 150, "outCubic", 300);
      if (!frame && FW.SIDE.on) K.after(260, () => layoutSide(cur(), false));
    });

    // ---------- M3 hover / pad focus on a card: +4 %, the picture lifts 8 px, the shadow deepens; no ink ----------
    let hovered = null;
    const cardHover = (cd, on) => { if (!cd || !cd.alive) return; cd.hov.to(on ? 1 : 0, 100, "outQuad"); cd.lift.to(on ? 1 : 0, on ? 120 : 100, on ? "outCubic" : "outQuad"); };
    ui.hoverCard = (t, i) => K.at(t, () => { const cd = i == null ? null : S.cards[i]; if (hovered && hovered !== cd) cardHover(hovered, false); if (cd) cardHover(cd, true); hovered = cd; });
    ui.hover = { back: (on) => back.hov.to(on ? 1 : 0, 100, "outQuad"), plus: (kk, on) => curs[kk].plus.hov.to(on ? 1 : 0, 100, "outQuad"),
      tab: (i, on) => tabs[i].hov.to(on ? 1 : 0, 100, "outQuad"), side: (key, on) => side[key].hov.to(on ? 1 : 0, 100, "outQuad"),
      // TEST, the main action: it grows 5 % and wears its white splat while selected (CLAIM's rule, ★ D13)
      test: (on) => { test.hov.to(on ? 1 : 0, 100, "outQuad"); if (FW.TESTSPLAT.mode === "select") { if (on) testSp.land(null, 0, "#fff"); else testSp.dryOut(200); } } };

    // ---------- M4 press (every button): squash 0.94 (0.06 s) then back (0.14 s Back Out); its splat lands at its left end in its own colour ----------
    ui.press = {
      back: () => { back.tap(); backSplat.click(fx, C.red, 6); },
      plus: (kk) => { curs[kk].plus.tap(); const b = fx.box(curs[kk].plus.el); fx.spray(b.x + b.w / 2, b.y + b.h / 2, b.w * 0.7, 6, kk === "coin" ? C.gold : C.blue); },
      side: (key, drops = 6, hold = 350) => { const b = side[key]; b.tap(); b.sp.click(fx, b.color, drops, hold); },
      test: () => { test.tap(); testSp.click(fx, "#fff", 10, 900); },
    };

    // ---------- M5 select a card (click / tap / A): the old one goes back, the new one takes your Selected look; the centre swaps ----------
    ui.select = (t, i, via = "click") => K.at(t, () => {
      const cd = S.cards[i]; if (!cd) return;
      const it = S.list[i];
      if (it.soon) { cd.tap(); cd.deny(); toastSay("Rain Cloud and Splash are on their way", 1.6); return; }
      if (via !== "focus") cd.tap();
      if (via !== "focus" && INK.on) { const b = fx.box(cd.el); fx.spray(b.x + b.w * 0.5, b.y + b.h * 0.5, Math.max(b.w, b.h) * 0.45, 6, cd.Rk.face); }   // I4: a click sprays the card's rarity colour
      if (i === S.sel) { if (S.view === "items" && it.owned && D.skins[it.id] && via === "click") ui.skins(K.t + 0.02, true); return; }
      const old = S.cards[S.sel]; old.select(false); old.el.style.zIndex = "";
      S.sel = i; cd.select(true); cd.el.style.zIndex = 5;
      if (S.view === "skins") { if (it.owned) { D.worn[S.gun.id] = i; toastSay(`${S.gun.name} now wears ${it.name}`, 1.6); } }
      showItem(it, false);
    });
    // ---------- M2 tab switch: the open-tab splat moves, the cards fold out (15 ms apart) and the tab's cards rise (35 ms apart) ----------
    ui.tabTo = (t, ti) => K.at(t, () => {
      const oldT = tabs[S.tab], nt = tabs[ti];
      nt.tap(); oldT.on.to(0, 120, "outQuad"); nt.on.to(1, 120, "outQuad");
      if (oldT.sp) oldT.sp.dryOut(200); if (nt.sp) nt.sp.land(fx, 6, "#fff");
      const olds = S.cards.slice(); olds.forEach((c, j) => { c.a.to(0, 90, "inQuad", 15 * j); c.dy.to(10, 90, "inQuad", 15 * j); });
      if (S.view === "skins") setTitle("CUSTOMIZATION");
      scrollV.to(0, 200, "outCubic");
      K.after(100 + 15 * olds.length, () => {
        S.tab = ti; S.view = "items"; S.list = itemsOf(ti); S.sel = 0;
        makeCards(S.list).forEach((c, j) => { c.a.set(0); c.dy.set(-14); c.a.to(1, 150, "outQuad", 35 * j); c.dy.to(0, 150, "outCubic", 35 * j); });
        K.after(35 * S.list.length + 60, () => { S.cards[0].select(true); S.cards[0].el.style.zIndex = 5; });
        showItem(S.list[0], false);
      });
    });
    // ---------- M9 SKINS: the cards flip to the selected gun's looks (rarest owned first); the title rolls; again = back to the guns ----------
    ui.skins = (t, on) => K.at(t, () => {
      if (on === (S.view === "skins")) return;
      const gun = on ? S.list[S.sel] : S.gun;
      ui.press.side("skins");
      const olds = S.cards.slice(); olds.forEach((c, j) => { c.a.to(0, 90, "inQuad", 15 * j); c.s.to(0.9, 90, "inQuad", 15 * j); });
      scrollV.to(0, 200, "outCubic");
      setTitle(on ? `${gun.name.toUpperCase()} SKINS` : "CUSTOMIZATION");
      K.after(100 + 15 * olds.length, () => {
        if (on) { S.gun = gun; S.view = "skins"; S.list = skinsOf(gun.id); S.sel = D.worn[gun.id] || 0; }
        else { S.view = "items"; S.list = itemsOf(S.tab); S.sel = S.list.findIndex((x) => x.id === S.gun.id); }
        makeCards(S.list).forEach((c, j) => { c.a.set(0); c.s.set(0.9); c.a.to(1, 150, "outQuad", 30 * j); c.s.to(1, 180, "outBack", 30 * j); });
        K.after(30 * Math.min(9, S.list.length) + 60, () => { S.cards[S.sel].select(true); S.cards[S.sel].el.style.zIndex = 5; });
        showItem(S.list[S.sel], false);
      });
    });
    // ---------- M10 scroll the grid (the skins view has 14; touch drags it) ----------
    ui.scrollTo = (t, rowsDown, ms = 450) => K.at(t, () => scrollV.to(Math.max(0, rowsDown * G.rowStep), ms, "outCubic"));
    // ---------- M6 / M7 BUY: hidden until a locked gun is selected (pops in after TEST's neighbours make room); a buy you can't afford shakes ----------
    ui.buy = (t, ok = true) => K.at(t, () => {
      const it = S.list[S.sel], cd = S.cards[S.sel], b = side.buy, c = curs.coin;
      if (!ok || c.v.b < it.price) { b.tap(); b.deny(); if (INK.on) { const bb = fx.box(b.el); fx.spray(bb.x + 20, bb.y + bb.h / 2, bb.h * 0.5, 3, "#9a9a9a"); }
        msgN.a.set(0); msgN.a.to(1, 120, "outQuad"); msgN.a.to(0, 200, "inQuad", 1600); c.plus.popIt(220); K.after(300, () => c.plus.popIt(220)); return; }
      ui.press.side("buy", 10, 700);
      c.ptV.set(0); c.pt.textContent = "−" + K.fmt(it.price); c.ptV.to(1, 900, "linear"); c.v.to(c.v.b - it.price, 600, "outCubic"); c.bumpV.set(0); c.bumpV.to(1, 160, "outQuad");
      K.after(250, () => { it.owned = true; it.locked = false; it.kills = 0;
        cd.lockN.s.to(1.3, 220, "outCubic"); cd.lockN.dy.to(-20, 220, "outCubic"); cd.lockN.a.to(0, 220, "outCubic"); cd.lockV.to(0, 240, "outQuad", 60);
        if (INK.on) { const bb = fx.box(cd.el); fx.spray(bb.x + bb.w / 2, bb.y + bb.h / 2, bb.w * 0.55, 8, cd.Rk.face); }
        const src = D.tabs[S.tab].items.find((x) => x.id === it.id); if (src) src.owned = true;
        layoutSide(it, false); });
      K.after(420, () => toastSay(`${it.name.toUpperCase()} IS YOURS · pick it in your loadout when you join a match`, 2.6));
    });
    function toastSay(s, dur = 2.2) { toastT.textContent = s; toastT.style.fontSize = fitFs(s, TT[4], TT[2] - 40, 14) + "px"; toast.a.set(0); toast.dy.set(14); toast.a.to(1, 180, "outQuad"); toast.dy.to(0, 180, "outCubic"); toast.a.to(0, 160, "inQuad", dur * 1000); }
    ui.toast = (t, s, d) => K.at(t, () => toastSay(s, d));
    // ---------- M8 PASSIVES (a stand-in pop-up, ★ D11): grows out of the button (0.22 s Cubic Out); a press turns one on / off ----------
    ui.passives = (t, on = true) => K.at(t, () => {
      const it = S.list[S.sel], P = D.passives[it.id] || D.passives.InkAK;
      if (on) { ui.press.side("passives"); pas.open = true; pasRows.forEach((r, j) => { const [nm, ds, need, onq] = P[j]; r.nm.textContent = nm; r.ds.textContent = (it.kills || 0) >= need ? ds : `Unlocks at ${need} kills`;
          r.tgT.textContent = (it.kills || 0) < need ? "🔒" : onq ? "ON" : "OFF"; r.tgS.setFill((it.kills || 0) < need ? "#3a3a3a" : onq ? C.green : "#3a3a3a"); r.a.set(0); r.dy.set(-10); r.a.to(1, 150, "outQuad", 80 + 35 * j); r.dy.to(0, 150, "outCubic", 80 + 35 * j); });
        pas.s.set(0.4); pas.a.set(0); pas.s.to(1, 220, "outCubic"); pas.a.to(1, 100, "outQuad"); }
      else { pas.open = false; pas.s.to(0.4, 160, "inCubic"); pas.a.to(0, 160, "inCubic"); }
    });
    ui.togglePassive = (t, j, on) => K.at(t, () => { const r = pasRows[j]; r.tgN.tap(); r.tgT.textContent = on ? "ON" : "OFF"; r.tgS.setFill(on ? C.green : "#3a3a3a");
      if (INK.on) { const b = fx.box(r.tgN.el); fx.spray(b.x + 16, b.y + b.h / 2, b.h * 0.6, 4, on ? C.green : "#9a9a9a"); } });
    // ---------- M11 TEST: the button squashes, its white splat lands with 10 drops; +0.10 the screen hands off to the Test Range (wipe) ----------
    ui.test = (t) => K.at(t, () => { ui.press.test(); });
    ui.handOff = (t) => K.at(t, () => { A.all.to(0, 200, "inCubic"); A.allS.to(0.985, 200, "inCubic"); A.bg.to(0, 220, "inCubic"); });
    ui.returnTo = (t) => K.at(t, () => { A.all.set(0); A.allS.set(0.985); A.bg.set(0); A.all.to(1, 200, "outQuad"); A.allS.to(1, 220, "outCubic"); A.bg.to(1, 200, "outQuad"); testSp.a.set(0); test.press.set(0); });
    // ---------- M12 close (BACK, B, Backspace; in the skins view BACK goes back to the guns first) ----------
    ui.close = (t) => K.at(t, () => {
      const its = S.cards.slice().reverse();
      its.forEach((r, i) => { r.a.to(0, 90, "inQuad", 20 * i); r.dy.to(-10, 90, "inQuad", 20 * i); });
      const d = 20 * its.length + 40;
      A.all.to(0, 200, "inCubic", d); A.allS.to(0.985, 200, "inCubic", d); A.bg.to(0, 220, "inCubic", d);
    });
    // ---------- M13 gamepad focus ring (glides 120 ms) ----------
    ui.focus = (t, target, show = true) => K.at(t, () => {
      const el = typeof target === "function" ? target() : target, b = fx.box(el);
      const first = FR.a.v < 0.05, ms = first ? 0 : 120;
      FR.x.to(b.x, ms, "outCubic"); FR.y.to(b.y, ms, "outCubic"); FR.w.to(b.w, ms, "outCubic"); FR.h.to(b.h, ms, "outCubic"); FR.a.to(show ? 1 : 0, 120);
    });
    // ---------- lookups for demos ----------
    ui.el = { back: backG, test: testG, tab: (i) => tabs[i].el, card: (i) => S.cards[i] && S.cards[i].el, side: (key) => side[key].el, coinPlus: curs.coin.plus.el,
      passive: (j) => pasRows[j].tgN.el, art: artG, kills: killsG, stats: panelsN[0].el };
    ui.nodes = { back, curs, tabs, side, test, rows, pas };
    ui.coins = () => curs.coin.v.b;
    ui.reset = () => { A.all.set(1); A.allS.set(1); A.bg.set(1); };
    return ui;
  };

  FW.card = (parent, it, k = 1) => buildCard(parent, Object.assign({}, BOARD, { k }), it, {});
  FW.lib = { shape, splatEl, stayingSplat, node, txt, div, img, fitFs, makeFx, halftone, maskURL, place };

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
  FW.wipe = (parent, W, H, t0, color = "#9be22d", opts = {}) => {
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
    const L = K.val(0), Hh = K.val(0), on = K.val(0);
    K.onRender(() => {
      svg.style.opacity = on.v;
      land.setAttribute("transform", `translate(${cx} ${cy}) scale(${Rr * L.v}) rotate(${-14 + 14 * L.v})`);
      land.style.opacity = Hh.v > 0 ? 0 : 1; rect.style.opacity = Hh.v > 0 ? 1 : 0;
      hole.setAttribute("transform", `translate(${W / 2} ${H / 2}) scale(${Rr * 1.15 * Hh.v}) rotate(${20 * Hh.v})`);
    });
    const hold = opts.hold != null ? opts.hold : 0.35;
    K.at(t0, () => { on.set(1); L.set(0); L.to(1, 450, "outCubic"); });
    K.at(t0 + 0.45 + hold, () => { Hh.set(0.001); Hh.to(1, 650, "inCubic"); });
    K.at(t0 + 0.45 + hold + 0.65, () => on.set(0));
    return { coverAt: t0 + 0.45, revealAt: t0 + 0.45 + hold, svg };
  };

  // ---------- device frames (the screen is built at the device's logical size, then shown scaled) ----------
  FW.device = (stage, kind, label) => {
    const spec = {
      pc: { W: 1920, H: 1080, x: 0, y: 0, dw: 1920, dh: 1080 },
      console: { W: 1920, H: 1080, x: 0, y: 0, dw: 1920, dh: 1080 },
      phone: { W: 1097, H: 507, dw: 1730, dh: 800, r: 70, b: 22 },
      tablet: { W: 1067, H: 800, dw: 1160, dh: 870, r: 46, b: 26 },
      ultrawide: { W: 2520, H: 1080, dw: 1840, dh: 789, r: 16, b: 14 },
    }[kind];
    if (spec.x == null) { spec.x = (1920 - spec.dw) / 2; spec.y = (1080 - spec.dh) / 2 + (label ? 10 : 0); }
    if (kind !== "pc" && kind !== "console") {
      div(stage, "fw-backdrop", 0, 0);
      const fr = div(stage, "fw-device", spec.x - spec.b, spec.y - spec.b, spec.dw + 2 * spec.b, spec.dh + 2 * spec.b); fr.style.borderRadius = spec.r + "px";
      if (label) { const l = K.h("div", "fw-devlabel", stage); l.textContent = label; place(l, spec.x, spec.y + spec.dh + spec.b + 14); l.style.width = spec.dw + "px"; l.style.textAlign = "center"; }
    }
    const el = div(stage, "fw-abs", spec.x, spec.y, spec.W, spec.H);
    el.style.transformOrigin = "0 0"; el.style.transform = `scale(${spec.dw / spec.W}, ${spec.dh / spec.H})`;
    if (kind === "phone" || kind === "tablet") { el.style.borderRadius = spec.r - spec.b + "px"; el.style.overflow = "hidden"; }
    return { el, W: spec.W, H: spec.H, zoom: spec.dw / spec.W, x: spec.x, y: spec.y };
  };
})();
