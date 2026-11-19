// WEAPONS (Weapon Loadout) preview UI (roblox-ui-motion-plan). WL.build(parent, { mode, W, H, cat, sel, loadout, coins })
// draws the user's Figma frame "Teleporting" 2214:919 (Splatoon UI › NewInkShot 2214:918): its art as pictures cropped from
// frame-aligned Figma exports (art/*.png, boxes in art/boxes.json), the game's gun renders (art/guns, LoadoutStage
// pictures), and live Luckiest Guy / FredokaOne text. Board layouts (pc / console / ultrawide / tablet) are the frame
// position for position; the phone layout re-flows the same art group by group (PLAN.md §6). Every motion of PLAN.md §5
// is a method on the returned ui that schedules itself with K.at; effects sit behind switches named after their Roblox
// switches (WL.INK.on = WeaponLoadoutMotion.InkFx, WL.SPLATS.on = CornerSplats, WL.SELSPLAT.on = EquipSelectSplat, ...).
(() => {
  const WL = (window.WL = {});
  const ART = "art/";
  // ---------- colours (sampled from the frame) ----------
  const C = (WL.C = { white: "#ffffff", tabDark: "#100c18", tabNum: "#2b3352", label: "#a3a5ae", xp: "#d7d8e4", sub: "#7e7e82",
    rowName: "#a8a9b3", rowStroke: "#4c4d5a", selStroke: "#8d8e99", titleStroke: "#8a8a90", eqStroke: "#5a5b66", arc: "#25bcfa",
    track: "rgba(14,23,69,.85)", green: "#49f365", check: "#5cf294", yellow: "#ffd400", gold: "#c58c3c", buy: "#ffc83d", red: "#f61c51",
    grey: "#c8c8cc", ink: "#9be22d" });
  // the frame's four row colours are a rarity ramp (green, teal, purple, orange) = ItemRarity Uncommon / Rare / Epic /
  // Legendary; Common gets a slate grey in the same style (PLAN D3)
  const RAR = (WL.RAR = {
    common: { c0: "#6a6c78", c1: "#565864", hex: "#9aa0ae", label: "COMMON" },
    uncommon: { c0: "#2f8f50", c1: "#25813f", hex: "#44be5a", label: "UNCOMMON" },
    rare: { c0: "#1f7a92", c1: "#1a6b86", hex: "#4467be", label: "RARE" },
    epic: { c0: "#8a1d90", c1: "#771a86", hex: "#7844be", label: "EPIC" },
    legendary: { c0: "#8f6a20", c1: "#845c1a", hex: "#c58c3c", label: "LEGENDARY" },
  });
  // ---------- data: the game's items (code_map/CODE_MAP.md §1, §4); stats = BalanceConfig's live numbers ----------
  // the game's items (code_map/CODE_MAP.md §3-4): names IC:331-344, rarity IC:165-175, prices IC:147-155, stats = BalanceConfig /
  // WeaponConfig (DAMAGE HP · AMMO magazine · RANGE studs · FIRE RATE RPM · RELOAD TIME s), descriptions UIController.Catalog
  // (Burst and Pistol: "six" hits since the 11-03 rebalance, copy fix D8). kills = the demo profile's WeaponKills.
  const ITEMS = (WL.ITEMS = {
    InkAK: { row: "ASSAULT RIFLE", name: "INK AK", rar: "common", owned: true, price: 0, kills: 140,
      desc: "Full-auto, no recoil: six body hits\nsplat. Outrange shotguns; stay out\nof sniper lanes.", stats: [34, 30, 64, 600, 1.6] },
    InkBurstRifle: { row: "BURST RIFLE", name: "INK BURST RIFLE", rar: "uncommon", owned: true, price: 1500, kills: 36,
      desc: "Long-reaching 3-round bursts: six\nhits splat. Outrange the AK; back\noff when shotguns close in.", stats: [36, 24, 77, 409, 1.8] },
    InkShotgun: { row: "SHOTGUN", name: "INK SHOTGUN", rar: "rare", owned: false, price: 2000, kills: 0,
      desc: "Eight pellets a pump: two close\npumps splat. Ambush corners; never\nchase rifles in the open.", stats: [21, 6, 36, 133, 2.2], sfx: [" ×8"] },
    InkSniper: { row: "SNIPER", name: "INK SNIPER", rar: "epic", owned: false, price: 3000, kills: 0,
      desc: "Charge and release: a charged head\nshot splats. Hold long lanes; pull\nyour pistol up close.", stats: [120, 5, 138, 60, 2.4] },
    InkPistol: { row: "PISTOL", name: "INK PISTOL", rar: "common", owned: true, price: 0, kills: 22,
      desc: "Semi-auto: six body or four head hits\nsplat. Fastest to move with; finish\nwhat your main started.", stats: [35, 12, 59, 400, 1.1] },
    InkGrenade: { row: "GRENADE", name: "INK GRENADE", rar: "common", owned: true, price: 0, kills: 9,
      desc: "Bounces, then bursts a second after\nlanding (up to 140). Flush campers;\ncosts half your ink.", stats: [140, 2, 72, 10, 0.95],
      labels: ["DAMAGE", "Per Tank", "Throw", "Cooldown", "Fuse"], fmts: [null, null, null, (v) => Math.round(v) + " s", (v) => v.toFixed(2) + " s"] },
    InkRPG: { row: "ROCKET LAUNCHER", name: "INK RPG", rar: "legendary", owned: false, price: 3500, kills: 0,
      desc: "Slow rocket, big blast: a direct hit\nsplats. Aim at feet and walls; reload\nbehind cover.", stats: [140, 1, 98, 43, 2.0] },
  });
  Object.assign(ITEMS, {
    F_AR: { img: "InkAK", row: "ASSAULT RIFLE", name: "ASSAULT RIFLE", rar: "common", owned: true, kills: 40, desc: "A fully automatic assault rifle with\nconsistent damage and manageable\nrecoil.", stats: [12, 25, 450, 0.123, 3.3], fmts: [null, null, null, (v) => v.toFixed(3), null] },
    F_BR: { img: "InkBurstRifle", row: "BURST RIFLE", name: "BURST RIFLE", rar: "uncommon", owned: false, price: 1500, kills: 0, desc: "", stats: [10, 24, 400, 0.2, 2.8] },
    F_PS: { img: "InkShotgun", row: "PUMPSHOTGUN", name: "PUMPSHOTGUN", rar: "rare", owned: false, price: 2000, kills: 0, desc: "", stats: [60, 6, 120, 0.9, 3.0] },
    F_RL: { img: "InkRPG", row: "ROCKET LAUNCHER", name: "ROCKET LAUNCHER", rar: "epic", owned: false, price: 3000, kills: 0, desc: "", stats: [120, 1, 300, 1.5, 3.5] },
    F_SN: { img: "InkSniper", row: "SNIPER", name: "SNIPER", rar: "legendary", owned: false, price: 3500, kills: 0, desc: "", stats: [100, 5, 900, 1.2, 3.0] },
  });
  const CATS_F = [{ key: "primary", label: "PRIMARY", items: ["F_AR", "F_BR", "F_PS", "F_RL", "F_SN"] }, { key: "secondary", label: "SECONDARY", items: ["InkPistol"] }, { key: "utility", label: "UTILITY", items: ["InkGrenade", "InkRPG"] }];
  const gunOf = (id) => (ITEMS[id] && ITEMS[id].img) || id;
  WL.STATS = [{ label: "DAMAGE", fmt: (v) => K.fmt(v) }, { label: "Ammo", fmt: (v) => K.fmt(v) }, { label: "Range", fmt: (v) => K.fmt(v) },
    { label: "Fire Rate", fmt: (v) => (v < 10 ? v.toFixed(3) : K.fmt(v)) }, { label: "Reload Time", fmt: (v) => v.toFixed(1) + "s" }];
  const CATS = (WL.CATS = [{ key: "primary", label: "PRIMARY", items: ["InkAK", "InkBurstRifle", "InkShotgun", "InkSniper"] },
    { key: "secondary", label: "SECONDARY", items: ["InkPistol"] }, { key: "utility", label: "UTILITY", items: ["InkGrenade", "InkRPG"] }]);
  const LOADOUTS = (WL.LOADOUTS = [["InkAK", "InkPistol", "InkGrenade"], ["InkBurstRifle", "InkPistol", "InkGrenade"],
    ["InkAK", "InkPistol", "InkGrenade"], ["InkAK", "InkPistol", "InkGrenade"]]);
  const SKINS = (WL.SKINS = [{ row: "DEFAULT", rar: "common", owned: true }, { row: "KOI POND", rar: "legendary", owned: true, tint: ["#ffffff", "#f06a2c"] },
    { row: "NEON ARCADE", rar: "uncommon", owned: true, tint: ["#2df5c8", "#1b1b3a"] }, { row: "STREET PAINT", rar: "common", owned: false, tint: ["#ffd23f", "#2a2a2a"] }]);
  // the ring = the gun's MASTERY (PLAN D6): the number = tiers reached (passive tiers at 10 / 50 / 150 kills, BC:269-272),
  // the arc and "40 / 100" = kills toward the next tier (WeaponsModel already words it "38 / 50 kills", WM:281-302)
  WL.mastery = (k) => { k = k || 0; const T = [10, 50, 150]; let tier = 0; while (tier < 3 && k >= T[tier]) tier++; const goal = tier < 3 ? T[tier] : null; return { tier, now: k, goal, frac: goal ? k / goal : 1 }; };

  // ---------- switches (Roblox: attributes on WeaponLoadoutMotion) ----------
  // 2026-11-17: ink splats REMOVED at the user's request ("Remove the ink splats within the plan"): all three switches off,
  // droplets included (fx.spray checks INK.on). Kept as code so a later round can switch them back; don't, unless asked.
  const INK = (WL.INK = { on: false, TS: 4, size: 0.6 });  // InkFx: the game's InkSplat kit, Size 0.6, ink at TimeScale 4
  const SPLATS = (WL.SPLATS = { on: false });             // CornerSplats: four green corner splats behind the panels
  const SELSPLAT = (WL.SELSPLAT = { on: false });         // EquipSelectSplat: EQUIP (the main action) wears its splat while selected
  const TEX = (WL.TEX = { on: true });                     // the frame's own corner halftones (ui-resources, Akie)
  WL.GUN3D = { on: true }; WL.PREVIEW = { on: true }; WL.COINS = { on: true }; WL.FAV = { on: true };

  // ---------- board geometry: the frame's boxes, board px (art/boxes.json + the Figma read of 11-17) ----------
  const BX = { sel_frame: [40, 202, 131, 125], row_sel: [120, 436, 335, 110], title_card: [1471, 211, 417, 163], equip: [1563, 838, 272, 77],
    bar: [770, 972, 386, 98], close: [1794, 81, 87, 81], underline: [666, 150, 594, 22], pin: [1595, 40, 15, 21], lock: [346, 561, 61, 65],
    check: [405, 426, 69, 66], icon: [812, 946, 91, 72] };
  const ROW = { x: 72.2, w: 315.4, h: 74.9, slant: 22.6, top0: 455.6, pitch: 99.83, shift: 58,
    sel: [47.8, -19.6, 335, 110], pic: [45.1, -28.4, 118.1, 122.9], selName: [109.9, 22.9], restName: [154.2, 25.5], lock: [273.8, 5.6], check: [332.8, -29.6] };
  const THUMBS = [[52, 211.2, 111, 112], [174, 211.2, 111, 112], [296, 211.2, 113, 112]];
  const TABS = [99.1, 168.0, 236.9, 305.9];
  const STAT_LY = [587.9, 640.8, 693.6, 745.2, 798.5], STAT_VY = [589.3, 639.9, 691.6, 744.5, 796.8];
  const RING = { cx: 1699.55, cy: 448.95, R: 80.15, w: 19.2 };
  // the selected thumbnail's inner shape (the rarity card's main shape, Figma 1905:118, 113.98 x 113.96)
  const MAIN = [[0, 11.29], [57.46, 5.41], [85.77, 2.51], [99.92, 1.06], [107, 0.33], [110.24, 0], [112.11, 1.24], [113.98, 2.49], [113.96, 3.18], [113.83, 6.75],
    [113.59, 13.9], [113.1, 28.19], [112.13, 56.78], [110.18, 113.96], [58.3, 113.96], [10.32, 113.96], [8.27, 112.4], [6.22, 110.85], [5.62, 101.12], [4.81, 88.29], [3.21, 62.62]];
  const MAIN_CLIP = "polygon(" + MAIN.map(([x, y]) => `${(x / 113.98 * 100).toFixed(2)}% ${(y / 113.96 * 100).toFixed(2)}%`).join(",") + ")";
  // corner splats (I1): the Map Voting voter splat, green #49F365, behind the panels; board px centre, size, turn
  const CORNERS = [{ g: "list", cx: 404, cy: 343, s: 112, rot: 12 }, { g: "list", cx: 64, cy: 936, s: 124, rot: -18 },
    { g: "info", cx: 1512, cy: 384, s: 104, rot: -40 }, { g: "info", cx: 1866, cy: 938, s: 118, rot: 10 }];

  // per-device group placements: s = scale, [x, y] = where the group's natural anchor lands (canvas px)
  // board modes place the whole 1920 x 1080 board; the phone re-flows each group (PLAN.md §6)
  function layout(mode, W, H) {
    if (mode === "phone") {
      const P = (s, ax, ay, x, y) => ({ s, tx: x - ax * s, ty: y - ay * s });
      return { phone: true, k: 1, g: {
        title: P(0.62, 962.5, 125, 548, 30), close: P(0.72, 1794, 81, 994, 8), status: null, topbar: { x: 77, y: 15, s: 0.76 },
        tabs: P(1.04, 99.1, 143.8, 40, 74), thumbs: P(0.72, 40, 202, 40, 138), list: P(0.773, 44, 335, 40, 230),
        info: P(0.692, 1478.8, 211, 779, 74), bar: P(0.66, 770, 946, 421, 423), gun: P(0.5, 962, 548, 552, 240),
        preview: P(1.0, 962, 772, 552, 382), coins: P(0.6, 44, 980, 473, 66) },
        list: { header: false, headerY: 345, firstTop: 345, pitch: 85.4, panelH: 356, divider: false, clipH: 356 },
        info: { desc: false, cardSY: 0.62, ringS: 0.6, ringCY: 370, xpNow: [1540, 353], xpGoal: [1858, 353], divY: 436, statsDY: -130.1, equipY: 719.9, equipS: 1.2, pTop: 296, pBot: 832 },
        glyphs: false, touch: true };
    }
    const safe = mode === "console" ? 0.92 : 1;
    const k = Math.min(W / 1920, H / 1080) * safe, ox = (W - 1920 * k) / 2, oy = (H - 1080 * k) / 2;
    const B = { s: k, tx: ox, ty: oy };
    const g = {}; ["title", "close", "status", "tabs", "thumbs", "list", "info", "bar", "gun", "preview", "coins"].forEach((n) => (g[n] = B));
    g.topbar = { x: 12, y: 10, s: Math.max(0.6, Math.min(1, H / 1080)) };
    if (mode === "tablet") g.status = null;
    return { phone: false, k, ox, oy, g, list: { header: true, headerY: 354.5, firstTop: ROW.top0, pitch: ROW.pitch, panelH: 607, divider: true, clipH: null },
      info: { desc: mode !== "tablet", cardSY: 1, ringS: 1, ringCY: RING.cy, xpNow: [1527.7, 535.3], xpGoal: [1871.1, 535.1], divY: 566.1, statsDY: 0, equipY: 838, equipS: 1, pTop: 346.3, pBot: 941.5 },
      glyphs: mode === "console", touch: mode === "tablet" };
  }
  WL.layout = layout;

  // ---------- DOM helpers ----------
  const h = (tag, cls, parent) => K.h(tag, cls, parent);
  const place = (e, x, y, w, ht) => { if (x != null) e.style.left = x + "px"; if (y != null) e.style.top = y + "px"; if (w != null) e.style.width = w + "px"; if (ht != null) e.style.height = ht + "px"; return e; };
  const div = (parent, cls, x, y, w, ht) => place(h("div", cls || "wl-abs", parent), x, y, w, ht);
  const img = (parent, file, x, y, w, ht, cls = "wl-img") => { const e = h("img", cls, parent); e.src = ART + file; return place(e, x, y, w, ht); };
  const art = (parent, key) => { const b = BX[key]; return img(parent, key + ".png", b[0], b[1], b[2], b[3]); };
  const ring16 = (w, c) => { const s = []; for (let i = 0; i < 16; i++) { const a = (i / 16) * Math.PI * 2; s.push(`${(Math.cos(a) * w).toFixed(2)}px ${(Math.sin(a) * w).toFixed(2)}px 0 ${c}`); } return s; };
  // live text: align "" = left edge at x, "c" = centred on x, "r" = right edge at x; top at the Figma text box top
  function txt(parent, s, x, y, fs, color = "#fff", o = {}) {
    const e = div(parent, "wl-txt" + (o.align ? " " + o.align : "") + (o.fred ? " wl-fred" : ""));
    const w = o.w || 1200; e.style.width = w + "px";
    e.style.left = (o.align === "c" ? x - w / 2 : o.align === "r" ? x - w : x) + "px"; e.style.top = y + "px";
    e.style.fontSize = fs + "px"; e.style.color = color; e.textContent = s; e.style.height = fs * 1.05 + "px";
    const sh = [];
    if (o.outline) sh.push(...ring16(o.outline[0], o.outline[1]));
    if (o.shadow) sh.push(o.shadow);
    if (sh.length) e.style.textShadow = sh.join(",");
    if (o.lh) { e.style.lineHeight = o.lh + "px"; e.style.whiteSpace = "pre"; e.style.height = "auto"; }
    return e;
  }
  const bump = (q) => Math.sin(Math.PI * K.clamp(q));
  const mctx = document.createElement("canvas").getContext("2d");
  // shrink a one-line label to maxW (natural px) once its font has loaded; Roblox: TextScaled off, a fixed size per row from the longest name (PLAN §3)
  function autoFit(e, maxW, fs, family = "LuckiestGuy") { K.onRender(() => { if (e._fitFor === e.textContent || !document.fonts.check(`${fs}px ${family}`)) return; e._fitFor = e.textContent; mctx.font = `${fs}px ${family}`; const w = mctx.measureText(e.textContent).width; e.style.fontSize = (w > maxW ? fs * maxW / w : fs).toFixed(2) + "px"; }); }
  function fitLater(e, maxW, fs, family = "LuckiestGuy") { let done = false; K.onRender(() => { if (done || !document.fonts.check(`${fs}px ${family}`)) return; mctx.font = `${fs}px ${family}`; const w = mctx.measureText(e.textContent).width; if (w > maxW) e.style.fontSize = (fs * maxW / w).toFixed(2) + "px"; done = true; }); }
  let uid = 0;
  // one animated thing: alpha, offset, scale, hover / press / pop / shake. Origin = its own centre
  function node(el, o = {}) {
    const n = { el, a: K.val(o.a != null ? o.a : 1), dx: K.val(0), dy: K.val(0), s: K.val(o.s != null ? o.s : 1), rot: K.val(0), sx: K.val(1),
      hov: K.val(0), press: K.val(0), pop: K.val(0), shake: K.val(0), popK: o.popK || 0.08, grow: o.grow != null ? o.grow : 0.05, pk: o.pk || 0.06 };
    if (o.origin) el.style.transformOrigin = o.origin;
    K.onRender(() => {
      const sc = n.s.v * (1 + n.grow * n.hov.v - n.pk * n.press.v + n.popK * bump(n.pop.v));
      const sh = 7 * Math.sin(n.shake.v * Math.PI * 6) * (1 - n.shake.v);
      el.style.opacity = n.a.v;
      el.style.transform = `translate(${n.dx.v + sh}px, ${n.dy.v}px) rotate(${n.rot.v}deg) scale(${sc * n.sx.v}, ${sc})`;
    });
    n.tap = () => { n.press.to(1, 60, "inQuad"); n.press.to(0, 140, "outBack", 60); };
    n.popIt = (ms = 200) => { n.pop.set(0); n.pop.to(1, ms, "outQuad"); };
    n.deny = () => { n.shake.set(0); n.shake.to(1, 250, "linear"); };
    return n;
  }
  // a positioned wrapper (natural board px) that animates around its own centre
  const box = (parent, x, y, w, ht, cls = "wl-abs", o = {}) => { const e = div(parent, cls, x, y, w, ht); e.style.transformOrigin = o.origin || "50% 50%"; return node(e, o); };

  // ---------- ink: the game's InkSplat language (reference/ui_motion/PLAN.md §2.2), as FinalSettings / Missions / Weapons ----------
  const PRE = { Splat: [0.2, 1.12, 0.09, 0.23, 24], Panel: [0.6, 1.04, 0.1, 0.24, 4], Stamp: [1.6, 0.96, 0.08, 0.18, 6], Dot: [0, 1.15, 0.06, 0.14, 0] };
  const q4 = (u) => 1 - Math.pow(1 - u, 4), c3 = (u) => 1 - Math.pow(1 - u, 3);
  const landS = (t, p) => { const [st, pk, pa, rest] = PRE[p]; if (t <= 0) return st; if (t < pa) return st + (pk - st) * q4(t / pa); if (t < rest) return pk + (1 - pk) * c3((t - pa) / (rest - pa)); return 1; };
  const landTurn = (t, p, sign) => sign * PRE[p][4] * (1 - q4(Math.min(1, Math.max(0, t) / PRE[p][3])));
  let inkSeed = 7;
  const rnd = () => ((inkSeed = (inkSeed * 16807) % 2147483647) / 2147483647);
  function makeFx(root, W, H) {
    const top = div(root, "wl-abs", 0, 0, W, H); top.style.pointerEvents = "none"; top.style.zIndex = 40;
    const bx = (el) => { const R0 = root.getBoundingClientRect(), k = R0.width / W, r = el.getBoundingClientRect(); return { x: (r.left - R0.left) / k, y: (r.top - R0.top) / k, w: r.width / k, h: r.height / k }; };
    let fadeAll = () => 1;
    function drops(cx, cy, r, n, color, o = {}) {
      const S = INK.size; r *= S; n = Math.max(2, Math.round(n * (0.5 + 0.5 * S)));
      for (let i = 0; i < n; i++) {
        const a = (i / n) * Math.PI * 2 + (rnd() - 0.5) * 0.7, d0 = 0.9 * r, dist = (0.15 + 0.45 * rnd()) * r * (o.spread || 1);
        const size = (o.size || 11) * (0.4 + 0.6 * S) * (0.6 + 0.8 * rnd()) * (o.k || 1), sit = 0.35 + 0.2 * rnd(), t0 = K.t + (o.delay || 0);
        const e = div(top, "wl-drop", 0, 0, size, size); e.style.background = color; e.style.opacity = 0;
        if (color === "#ffffff") e.style.boxShadow = "0 0 0 1.5px rgba(0,0,0,.2)";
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
    return { top, box: bx, setFade: (fn) => (fadeAll = fn), spray: live((x, y, r, n, color = C.green, o = {}) => { if (!INK.on) return; drops(x, y, r, n, color, o); }) };
  }
  // a splat that lands (the kit's Stamp at the ink's quarter pace), holds, dries; inserted BEHIND `before` in its parent
  function inkSplat(parent, before, cx, cy, size, deg, color) {
    const e = div(parent, "wl-ink", cx - size / 2, cy - size / 2, size, size);
    if (before) parent.insertBefore(e, before);
    const n = 1 + Math.floor(rnd() * 5), m = `url(${ART}ink/splat${n}.webp)`;
    e.style.webkitMaskImage = e.style.maskImage = m; e.style.background = color; e.style.opacity = 0;
    const S = { el: e, a: K.val(0), dry: K.val(0), t0: -1e9, sign: 1, k: 0 };
    K.onRender((t) => { const u = (t - S.t0) / INK.TS, sc = u >= 0 ? landS(u, "Stamp") : 1, rot = u >= 0 ? landTurn(u, "Stamp", S.sign) : 0;
      e.style.transform = `rotate(${-deg + rot}deg) scale(${sc * (1 - 0.15 * S.dry.v)})`; e.style.opacity = INK.on ? S.a.v * (1 - S.dry.v) : 0; });
    S.land = (c) => { if (c) e.style.background = c; S.k += 1; S.t0 = K.t; S.sign = rnd() < 0.5 ? -1 : 1; S.a.set(1); S.dry.set(0); return S.k; };
    S.dryOut = (ms = 200) => S.dry.to(1, ms, "inQuad");
    S.click = (c, hold = 350) => { const k = S.land(c); K.after(hold, () => { if (S.k === k) S.dryOut(200); }); };
    S.hold = (c) => S.land(c);
    return S;
  }

  // ---------- the screen ----------
  WL.build = (parent, opts = {}) => {
    const mode = opts.mode || "pc", W = opts.W || K.W, H = opts.H || K.H, L = layout(mode, W, H);
    const CX = opts.figma ? CATS_F : CATS, LO = opts.figma ? [["F_AR", "InkPistol", "InkGrenade"], ["F_AR", "InkPistol", "InkGrenade"], ["F_AR", "InkPistol", "InkGrenade"], ["F_AR", "InkPistol", "InkGrenade"]] : LOADOUTS;
    const root = div(parent, "wl-screen", 0, 0, W, H);
    const fx = makeFx(root, W, H);
    // the lobby behind: blurred (Lighting BlurEffect Size 12) + the screen's scrim (E1)
    const bgWrap = box(root, 0, 0, W, H, "wl-abs", { a: opts.closed ? 0 : 1 });
    img(bgWrap.el, opts.figma ? "bg_board.jpg" : mode === "phone" ? "lobby/lobby_blur_phone.jpg" : "lobby/lobby_blur.jpg", 0, 0, W, H, "wl-bg");
    if (!opts.figma) div(bgWrap.el, "wl-scrim", 0, 0, W, H);
    // groups (natural board px inside; each placed by its layout transform)
    const G = {};
    // a group = a placed wrapper (the device transform) + an animated inner layer (alpha / offset), so neither overwrites the other
    const group = (name, z) => { const xf = L.g[name]; const outer = div(root, "wl-grp"); outer.style.zIndex = z || 1;
      if (!xf) { outer.style.display = "none"; } else outer.style.transform = `translate(${xf.tx}px, ${xf.ty}px) scale(${xf.s})`;
      const e = div(outer, "wl-grp"); const n = node(e, { a: opts.closed ? 0 : 1, origin: "0 0", grow: 0 }); n.outer = outer; G[name] = n; return n; };
    const gGun = group("gun", 2), gList = group("list", 3), gInfo = group("info", 3), gThumbs = group("thumbs", 4), gTabs = group("tabs", 4),
      gTitle = group("title", 4), gClose = group("close", 5), gStatus = group("status", 4), gBar = group("bar", 4), gPrev = group("preview", 4), gCoins = group("coins", 6);
    const ui = { root, fx, L, mode, G, rows: [], thumbs: [], tabs: [], stats: [], btn: {}, glyph: {} };
    const st = (ui.st = { cat: opts.cat || 0, loadout: opts.loadout || 0, sel: null, equipped: {}, coins: opts.coins != null ? opts.coins : 2400, view: "guns" });
    LO.forEach((lo, i) => (st.equipped[i] = lo.slice()));
    const eqOf = (cat) => st.equipped[st.loadout][cat];

    // Roblox core top bar (not ours: Roblox draws it; ScreenInsets keep our UI clear of it)
    const tb = img(root, "topbar.png", L.g.topbar.x, L.g.topbar.y, 240 * L.g.topbar.s, 64 * L.g.topbar.s); tb.style.zIndex = 30;
    if (opts.notop) tb.style.display = "none"; // the Figma frame has no Roblox top bar (figma_picks check)

    // ----- title, underline, close, server status -----
    const tUnder = box(gTitle.el, BX.underline[0], BX.underline[1], BX.underline[2], BX.underline[3]);
    img(tUnder.el, "underline.png", 0, 0, BX.underline[2], BX.underline[3]);
    const tTitle = box(gTitle.el, 808, 92, 309, 70);
    txt(tTitle.el, "WEAPONS", 154.5, 0, 69, "#fff", { align: "c", shadow: "0 4px 0 rgba(0,0,0,.28)" });
    const bClose = box(gClose.el, BX.close[0], BX.close[1], BX.close[2], BX.close[3], "wl-abs", { grow: 0.06 });
    img(bClose.el, "close.png", 0, 0, BX.close[2], BX.close[3]);
    txt(bClose.el, "X", 43.5, 23.7, 47.3, "#fff", { align: "c" });
    ui.btn.close = bClose;
    const sStatus = box(gStatus.el, 1481, 40, 410, 24);
    txt(sStatus.el, "Los Angeles", 0, 2, 16.3, "rgba(201,203,207,.55)");
    img(sStatus.el, "pin.png", 114, 0, 15, 21).style.opacity = 0.55;
    txt(sStatus.el, "62ms", 154, 2, 21.1, "rgba(201,203,207,.55)");
    txt(sStatus.el, "60 FPS", 219.3, 2, 21.1, "rgba(31,178,74,.75)");
    txt(sStatus.el, "Version 0.41", 299, 1, 18.8, "rgba(201,203,207,.55)");

    // ----- loadout tabs 1-4 (M2) -----
    TABS.forEach((x, i) => {
      const n = box(gTabs.el, x, 143.8, 55.7, 54.7, "wl-abs", { grow: 0.06 });
      const mark = inkSplat(gTabs.el, n.el, x + 8, 143.8 + 27, 78, 6, "#ffffff");
      const bg = div(n.el, "wl-tab", 0, 0, 55.7, 54.7);
      const num = txt(n.el, String(i + 1), 27.85, 11.5, 45.4, "#fff", { align: "c" });
      const on = K.val(i === st.loadout ? 1 : 0);
      K.onRender(() => { const p = on.v; bg.style.background = K.mix(C.tabDark, "#ffffff", p); bg.style.height = 54.7 - 2.9 * p + "px";
        num.style.color = K.mix("#ffffff", C.tabNum, p); num.style.textShadow = `2.4px 2.4px 0 ${K.mix("#5a5a6a", "#8c98b8", p)}`; });
      if (i === st.loadout) mark.hold("#ffffff");
      ui.tabs.push({ n, on, mark, el: n.el });
    });

    // ----- slot thumbnails (M3): rest tile + picture + strip; the selected look = your slanted gold card -----
    THUMBS.forEach((b, i) => {
      const [x, y, w, ht] = b, n = box(gThumbs.el, x, y, w, ht, "wl-abs", { grow: 0.05 });
      const rest = div(n.el, "wl-abs", 0, 0, w, ht);
      div(rest, "wl-tile", 0, 0, w, ht);
      const pic = img(rest, "guns/InkAK.png", 4, 2, w - 8, 96, "wl-img wl-fit");
      const strip = div(rest, "wl-strip", 0, ht - 12.4, w, 12.4); strip.style.clipPath = "polygon(0 12%, 100% 0, 100% 100%, 0 100%)";
      // the selected look (sel_frame.png: your Selected Outline + Tile + strip), centred 2 px left / 2.7 px up of the rest tile
      const sx = -(131 - w) / 2 - 2, sy = -(125 - ht) / 2 - 2.7;
      const selW = div(n.el, "wl-abs", sx, sy, 131, 125); selW.style.transformOrigin = "50% 50%";
      img(selW, "sel_frame.png", 0, 0, 131, 125);
      const clip = div(selW, "wl-abs", 7.2, 6.3, 117.8, 112.1); clip.style.clipPath = MAIN_CLIP; clip.style.overflow = "hidden";
      const spic = img(clip, "guns/InkAK.png", -2, -6, 122, 104, "wl-img wl-fit");
      const sstrip = div(clip, "wl-strip", -4, 94.2, 126, 30); sstrip.style.clipPath = "polygon(0 19%, 100% 0, 100% 100%, 0 100%)";
      const sel = K.val(i === st.cat ? 1 : 0);
      K.onRender(() => { const p = sel.v; rest.style.opacity = 1 - p; selW.style.opacity = p; selW.style.transform = `scale(${0.9 + 0.1 * p})`; });
      ui.thumbs.push({ n, sel, pic, spic, el: n.el, setItem: (id) => { pic.src = spic.src = ART + "guns/" + gunOf(id) + ".png"; } });
    });
    const syncThumbs = () => ui.thumbs.forEach((th, i) => th.setItem(eqOf(i)));
    syncThumbs();

    // ----- the weapon list panel (M1, M3, M5-M9) -----
    const LL = L.list;
    const panel = box(gList.el, 44, 335.2, 365, LL.panelH, "wl-panel");
    if (TEX.on) { const tc = div(panel.el, "wl-clip", 0, 0, 365, Math.min(596, LL.panelH)); div(tc, "wl-tex", 123.7, -1.2, 243.3, 259); }
    const headN = box(gList.el, 44, LL.headerY, 365, 46);
    const head = txt(headN.el, CX[st.cat].label, 184.7, 0, 44, "#fff", { align: "c", shadow: "0 3px 3px rgba(0,0,0,.35)" });
    if (!LL.header) headN.el.style.display = "none";
    const dashes = box(gList.el, 44, 415, 365, 4, "wl-abs", { origin: "0 50%" });
    if (LL.divider) [[0, 19.6], [32.8, 39.7], [85.8, 39.7], [138.8, 39.7], [191.8, 39.7], [244.7, 39.7], [297.7, 39.7], [350.7, 14.3]].forEach(([x, w]) => div(dashes.el, "wl-dash", x, 0, w, 4));
    else dashes.el.style.display = "none";
    const rowsWrap = div(gList.el, "wl-abs", 0, 0, 1920, 1080);
    const rowsInner = div(rowsWrap, "wl-abs", 0, 0, 1920, 1080);
    if (LL.clipH) { rowsWrap.style.clipPath = `inset(${LL.firstTop - 40}px 0 ${1080 - 335.2 - LL.panelH}px 0)`; }
    const scrollV = K.val(0);
    K.onRender(() => (rowsInner.style.transform = `translateY(${-scrollV.v}px)`));
    ui.scrollV = scrollV;
    const rowTop = (i) => LL.firstTop + i * LL.pitch;

    function makeRow(i, spec) {
      // spec: { id?, row, rar, owned, price?, kind: 'gun'|'skin' }
      const top = rowTop(i), R = RAR[spec.rar];
      const n = box(rowsInner, ROW.x, top, ROW.w + 90, ROW.h, "wl-abs", { grow: 0.03, origin: `${ROW.w / 2}px 50%` });
      let ink = null;   // a fresh splat per press, at the row's left end
      // rest look: the coloured slanted card, its shade band, the gun's silhouette (MULTIPLY), the lock
      const restW = div(n.el, "wl-abs", 0, 0, ROW.w, ROW.h);
      const card = div(restW, "wl-card", 0, 0, ROW.w, ROW.h);
      card.style.clipPath = `polygon(0 0, 100% 0, ${((ROW.w - ROW.slant) / ROW.w * 100).toFixed(2)}% 100%, 0 100%)`;
      card.style.background = `linear-gradient(${R.c0}, ${R.c1})`; card.style.overflow = "hidden";
      div(card, "wl-shine");
      const band = div(card, "wl-band", 223.7, 0, 91.7, ROW.h); band.style.clipPath = "polygon(24.6% 0, 100% 0, 75.4% 100%, 0 100%)";
      if (spec.id) { const a = img(card, "guns/" + gunOf(spec.id) + ".png", 51.95 - 95, 37.4 - 50, 190, 100, "wl-art"); a.style.transform = "rotate(-18deg)"; }
      if (spec.tint) { card.style.background = `linear-gradient(${R.c0}, ${R.c1})`; const sw = div(card, "wl-abs", 18, 18, 38, 38); sw.style.borderRadius = "50%"; sw.style.background = `linear-gradient(135deg, ${spec.tint[0]} 50%, ${spec.tint[1]} 50%)`; sw.style.boxShadow = "0 0 0 3px rgba(255,255,255,.75)"; }
      const nameRest = txt(restW, spec.row, ROW.restName[0], ROW.restName[1], 33.8, spec.owned ? "#ffffff" : C.rowName,
        { align: "c", outline: [3, spec.owned ? "#3a3c48" : C.rowStroke], shadow: "0 2px 2px rgba(0,0,0,.25)" });
      fitLater(nameRest, 236, 33.8);
      const lockN = box(restW, ROW.lock[0], ROW.lock[1], 61, 65, "wl-abs", { a: spec.owned ? 0 : 1 });
      img(lockN.el, "lock.png", 0, 0, 61, 65);
      // selected look: your white card with the yellow outline + glow, the picture popping out at the left end, the name
      const selW = div(n.el, "wl-abs", 0, 0, ROW.w + 90, ROW.h);
      img(selW, "row_sel.png", ROW.sel[0], ROW.sel[1], ROW.sel[2], ROW.sel[3]);
      const pic = spec.id ? img(selW, "guns/" + gunOf(spec.id) + ".png", ROW.pic[0] - 6, ROW.pic[1] + 8, 130, 108, "wl-img wl-fit") : null;
      if (pic) pic.style.transform = "rotate(-24deg)";
      if (spec.tint && !spec.id) { const sw = div(selW, "wl-abs", ROW.pic[0] + 34, 14, 46, 46); sw.style.borderRadius = "50%"; sw.style.background = `linear-gradient(135deg, ${spec.tint[0]} 50%, ${spec.tint[1]} 50%)`; sw.style.boxShadow = "0 0 0 3px #fff"; }
      const nameSel = txt(selW, spec.row, ROW.selName[0], ROW.selName[1], 33.9, "#fff", { outline: [3.2, C.selStroke], shadow: "0 2px 2px rgba(0,0,0,.18)" });
      fitLater(nameSel, 248, 33.9);
      // equipped check (your green badge)
      const chk = box(n.el, ROW.check[0], ROW.check[1], 69, 66, "wl-abs", { a: 0, s: 0 });
      img(chk.el, "check.png", 0, 0, 69, 66);
      const sel = K.val(0);
      K.onRender(() => { const p = sel.v, sh = ROW.shift;
        restW.style.opacity = 1 - p; restW.style.transform = `translateX(${sh * 0.35 * p}px)`;
        selW.style.opacity = p; selW.style.transform = `translateX(${-sh * (1 - p)}px)`; });
      const r = { i, n, spec, sel, chk, lockN, ink, nameRest, nameSel, el: n.el, restW, selW, card, top,
        leftEnd: () => [ROW.x + (sel.v > 0.5 ? ROW.shift + 6 : 6), top + ROW.h / 2] };
      return r;
    }

    // ----- the weapon info panel (M5) -----
    const LI = L.info;
    const pTop = LI.pTop, pBot = LI.pBot;
    const iPanel = box(gInfo.el, 1515.2, pTop, 365.8, pBot - pTop, "wl-panel");
    if (TEX.on) { const tc = div(iPanel.el, "wl-clip", 0, 0, 365.8, pBot - pTop); div(tc, "wl-tex", 121, 0, 244.8, 259.2); }
    // corner splats behind the panels (I1)
    const cornerEls = [];
    CORNERS.forEach((c, ci) => { if (!SPLATS.on) return; const g = c.g === "list" ? gList : gInfo;
      const cy = c.g === "info" ? (ci === 2 ? (L.phone ? pBot - 30 : c.cy - (346.3 - pTop)) : c.cy - (941.5 - pBot)) : (ci === 1 ? c.cy - (607 - LL.panelH) : c.cy);
      const e = div(g.el, "wl-splat", c.cx - c.s / 2, cy - c.s / 2, c.s, c.s); e.style.transform = `rotate(${-c.rot}deg)`; g.el.insertBefore(e, g.el.firstChild); cornerEls.push(e); });
    const card = box(gInfo.el, BX.title_card[0], BX.title_card[1], BX.title_card[2], BX.title_card[3] * LI.cardSY);
    img(card.el, "title_card.png", 0, 0, BX.title_card[2], BX.title_card[3] * LI.cardSY);
    const nameClip = div(card.el, "wl-clip", 30, 26, 360, 64);
    const nameA = txt(nameClip, "", 186, 6, 50.5, "#fff", { align: "c", outline: [3.4, C.titleStroke], shadow: "0 3px 3px rgba(0,0,0,.2)" });
    const nameB = txt(nameClip, "", 186, 6, 50.5, "#fff", { align: "c", outline: [3.4, C.titleStroke], shadow: "0 3px 3px rgba(0,0,0,.2)" });
    autoFit(nameA, 318, 50.5); autoFit(nameB, 318, 50.5);
    const nameRoll = K.val(1); let nameFlip = false;
    K.onRender(() => { const p = nameRoll.v; const [a, b] = nameFlip ? [nameA, nameB] : [nameB, nameA];
      a.style.transform = `translateY(${-58 * p}px)`; a.style.opacity = 1 - p; b.style.transform = `translateY(${58 * (1 - p)}px)`; b.style.opacity = p; });
    const desc = txt(card.el, "", 30.1, 87.9, 17, C.sub, { lh: 15.36 }); if (!LI.desc) desc.style.display = "none";
    const descA = K.val(1); K.onRender(() => (desc.style.opacity = descA.v));
    // FAVORITE (your 11-08 button, kept as a star on the card's corner, D12)
    const fav = box(card.el, 368, 14, 38, 38, "wl-abs", { grow: 0.1 }); if (!WL.FAV.on) fav.el.style.display = "none";
    fav.el.innerHTML = `<svg width="38" height="38" viewBox="0 0 24 24"><path d="M12 1.6l3.09 6.26 6.91 1-5 4.87 1.18 6.88L12 17.36l-6.18 3.25L7 13.73 2 8.86l6.91-1z" fill="rgba(255,255,255,.0)" stroke="#8a8a90" stroke-width="2" stroke-linejoin="round"/></svg>`;
    ui.btn.fav = fav;
    // level ring: track, the kills arc, the white tip (E11)
    const lv = box(gInfo.el, RING.cx - RING.R, LI.ringCY - RING.R, RING.R * 2, RING.R * 2, "wl-abs", { s: LI.ringS });
    const NS = "http://www.w3.org/2000/svg", rr = RING.R - RING.w / 2, circ = 2 * Math.PI * rr;
    lv.el.innerHTML = `<svg width="${RING.R * 2}" height="${RING.R * 2}" style="position:absolute;left:0;top:0;overflow:visible"><circle cx="${RING.R}" cy="${RING.R}" r="${rr}" fill="none" stroke="${C.track}" stroke-width="${RING.w}"/>
      <circle class="arc" cx="${RING.R}" cy="${RING.R}" r="${rr}" fill="none" stroke="${C.arc}" stroke-width="${RING.w}" stroke-dasharray="0 ${circ}" transform="rotate(-90 ${RING.R} ${RING.R})"/>
      <circle class="tip" cx="${RING.R}" cy="${RING.R}" r="${rr}" fill="none" stroke="#fff" stroke-width="${RING.w}" stroke-dasharray="0 ${circ}" transform="rotate(-90 ${RING.R} ${RING.R})"/></svg>`;
    const arcEl = lv.el.querySelector(".arc"), tipEl = lv.el.querySelector(".tip");
    const lvNum = txt(lv.el, "0", RING.R + 0.85, RING.R - 24.65 - 12, 87.3, "#fff", { align: "c" });
    const xpNow = txt(gInfo.el, "40", LI.xpNow[0], LI.xpNow[1], 34.4, C.xp), xpGoal = txt(gInfo.el, "100", LI.xpGoal[0], LI.xpGoal[1], 34.4, C.xp, { align: "r" });
    const arcV = K.val(0), lvlV = K.val(0), xpV = K.val(0);
    K.onRender(() => { const f = K.clamp(arcV.v), tipA = 0.0135;
      arcEl.setAttribute("stroke-dasharray", `${(f * circ).toFixed(2)} ${circ}`);
      const s0 = Math.max(0, f - tipA); tipEl.setAttribute("stroke-dasharray", `0 ${(s0 * circ).toFixed(2)} ${((f - s0) * circ).toFixed(2)} ${circ}`); tipEl.style.opacity = f > 0.02 ? 1 : 0;
      lvNum.textContent = String(Math.round(lvlV.v)); xpNow.textContent = String(Math.round(xpV.v)); });
    const div2 = box(gInfo.el, 1533, LI.divY, 331, 3.8, "wl-abs", { origin: "0 50%" });
    [[0, 17.8], [29.8, 36], [77.8, 36], [125.8, 36], [173.8, 36], [221.8, 36], [269.8, 36], [317.8, 13]].forEach(([x, w]) => div(div2.el, "wl-dash", x, 0, w, 3.8));
    // stats (E4: numbers count, words roll)
    WL.STATS.forEach((s, j) => {
      const n = box(gInfo.el, 1534.8, STAT_LY[j] + LI.statsDY, 330, 44);
      const lab = txt(n.el, s.label, 0, 0, 27, C.label);
      const val = txt(n.el, "0", 328.7, STAT_VY[j] - STAT_LY[j], 41.1, "#fff", { align: "r", shadow: "0 2px 2px rgba(0,0,0,.3)" });
      const v = K.val(0), b = K.val(0), la = K.val(1); const rec = { n, v, b, val, lab, la, fmt: s.fmt, sfx: "" };
      K.onRender(() => { val.textContent = rec.fmt(v.v) + rec.sfx; val.style.transform = `scale(${1 + 0.08 * bump(b.v)})`; val.style.transformOrigin = "100% 50%"; lab.style.opacity = la.v; });
      ui.stats.push(rec);
    });
    // the action button: EQUIPPED (your grey) / EQUIP (green) / BUY (yellow + coin + price) (M7)
    const eqb = BX.equip, eqY = LI.equipY, eq = box(gInfo.el, eqb[0], eqY, eqb[2], eqb[3], "wl-abs", { grow: 0.05, s: LI.equipS });
    if (LI.equipS !== 1) { eq.s.set(LI.equipS); }
    const eqSplat = inkSplat(eq.el.parentNode, eq.el, eqb[0] + 22, eqY + eqb[3] / 2, eqb[3] * 1.45, 9, C.green);
    img(eq.el, "equip.png", 0, 0, eqb[2], eqb[3]);
    const tint = div(eq.el, "wl-tint", 0, 0, eqb[2], eqb[3]); tint.style.webkitMaskImage = tint.style.maskImage = `url(${ART}equip.png)`; tint.style.mixBlendMode = "multiply";
    const eqLabelA = txt(eq.el, "EQUIPPED", 136, 13, 40, "#fff", { align: "c", fred: true, outline: [3.4, C.eqStroke] });
    const eqLabelB = txt(eq.el, "", 136, 13, 40, "#fff", { align: "c", fred: true, outline: [3.4, C.eqStroke] });
    autoFit(eqLabelA, 222, 40, "FredokaOne"); autoFit(eqLabelB, 222, 40, "FredokaOne");
    const eqRoll = K.val(1); let eqFlip = false;
    const tintC = { from: "#ffffff", to: "#ffffff" }, tintP = K.val(1);
    K.onRender(() => { const p = eqRoll.v; const [a, b] = eqFlip ? [eqLabelA, eqLabelB] : [eqLabelB, eqLabelA];
      a.style.transform = `translateY(${-30 * p}px)`; a.style.opacity = 1 - p; b.style.transform = `translateY(${30 * (1 - p)}px)`; b.style.opacity = p;
      tint.style.background = K.mix(tintC.from, tintC.to, tintP.v); });
    ui.btn.equip = eq;
    // the 3-D gun (E6: today's LoadoutStage ViewportFrame; still, no idle spin)
    const gunN = box(gGun.el, 962 - 330, 548 - 190, 660, 380); if (!WL.GUN3D.on) gunN.el.style.display = "none";
    const shadowE = div(gunN.el, "wl-abs", 130, 312, 400, 44); shadowE.style.background = "radial-gradient(ellipse at 50% 50%, rgba(0,0,0,.38), rgba(0,0,0,0) 70%)";
    const gunA = img(gunN.el, "guns/InkAK.png", 0, 0, 660, 380, "wl-img wl-fit"), gunB = img(gunN.el, "guns/InkAK.png", 0, 0, 660, 380, "wl-img wl-fit");
    const gunSw = K.val(1), gunIn = K.val(1); let gunFlip = false; gunB.style.opacity = 0;
    K.onRender(() => { const p = gunSw.v; const [a, b] = gunFlip ? [gunA, gunB] : [gunB, gunA];
      a.style.opacity = 1 - p; a.style.transform = `scale(${1 - 0.1 * p})`; b.style.opacity = Math.min(1, p * 2); b.style.transform = `scale(${0.85 + 0.15 * gunIn.v}) rotate(${-6 * (1 - gunIn.v)}deg)`; });
    // PREVIEW (your Test Range hand-off, kept: D11)
    const prev = box(gPrev.el, 962 - 112, 772 - 29, 224, 58, "wl-abs", { grow: 0.06 }); if (!WL.PREVIEW.on) prev.el.style.display = "none";
    const pv = div(prev.el, "wl-pill", 0, 0, 224, 58); pv.style.background = "#fff"; pv.style.color = "#05050c"; pv.style.fontSize = "30px";
    pv.style.boxShadow = "0 4px 0 rgba(0,0,0,.35)"; pv.innerHTML = `<svg width="22" height="24" viewBox="0 0 22 24"><path d="M3 2 L20 12 L3 22 Z" fill="#05050c"/></svg><span style="padding-top:4px">PREVIEW</span>`;
    const prevSplat = inkSplat(gPrev.el, prev.el, 962 - 112 + 16, 772, 58 * 1.45, 9, "#ffffff");
    ui.btn.preview = prev;
    // bottom bar: SKINS / CHARMS / WRAPS (M10)
    const barN = box(gBar.el, BX.bar[0], BX.bar[1], BX.bar[2], BX.bar[3]);
    img(barN.el, "bar.png", 0, 0, BX.bar[2], BX.bar[3]);
    const BAR = [["SKINS", 857.5, 0], ["Charms", 962.5, 102], ["WRAPS", 1076, 204]];
    ui.bar = BAR.map(([label, cx, dx], j) => {
      const n = box(gBar.el, BX.icon[0] + dx - 4, 940, 102, 122, "wl-abs", { grow: 0.07 });
      const sp = inkSplat(gBar.el, n.el, BX.icon[0] + dx + 45, 985, 104, 0, "#ffffff");
      img(n.el, "icon.png", 4, 6, BX.icon[2], BX.icon[3]);
      txt(n.el, label, cx - (BX.icon[0] + dx - 4), 87.8, 28, "#fff", { align: "c", outline: [3.4, "#05050c"] });
      const bub = box(gBar.el, cx - 54, 900, 108, 40, "wl-bubble", { a: 0, s: 0 }); bub.el.style.fontSize = "22px"; bub.el.innerHTML = '<span style="padding-top:3px">SOON!</span>';
      return { n, sp, bub, el: n.el, label };
    });
    // coins (the lobby's own counter, kept up while WEAPONS is open: D13)
    const coinsN = box(gCoins.el, 44, 980, 250, 62); if (!WL.COINS.on) coinsN.el.style.display = "none";
    const cp = div(coinsN.el, "wl-coins", 0, 0, null, 62); div(cp, "wl-coin"); const coinT = h("span", "", cp); coinT.style.paddingTop = "4px";
    const coinV = K.val(st.coins); K.onRender(() => (coinT.textContent = K.fmt(coinV.v)));
    ui.coinsEl = coinsN;

    // ----- console glyphs (D9): LT / RT tabs, LB / RB slots, X action, Y skins, B close -----
    if (L.glyphs) {
      const gl = (parent, x, y, t, col, sq) => { const e = div(parent, "wl-glyph" + (sq ? " sq" : ""), x, y, sq ? 50 : 40, 34); e.style.background = col; e.style.fontSize = "17px"; e.textContent = t; if (!sq) { e.style.width = "40px"; e.style.height = "40px"; } return e; };
      ui.glyph.lt = gl(gTabs.el, 40, 152, "LT", "#2b2d36", true); ui.glyph.rt = gl(gTabs.el, 370, 152, "RT", "#2b2d36", true);
      ui.glyph.lb = gl(gThumbs.el, -14, 200, "LB", "#2b2d36", true); ui.glyph.rb = gl(gThumbs.el, 416, 200, "RB", "#2b2d36", true);
      ui.glyph.x = gl(eq.el, 254, 18, "X", "#2f7cf6"); ui.glyph.y = gl(ui.bar[0].n.el, 72, -4, "Y", "#e5b80b"); ui.glyph.b = gl(bClose.el, 66, -14, "B", "#e2434b");
      ui.glyph.a = gl(prev.el, 196, -16, "A", "#3cb04a"); ui.glyph.a.style.display = "none";
    }
    // focus ring (M12)
    const ring = div(root, "wl-focus", 0, 0, 10, 10); ring.style.zIndex = 20; ring.style.opacity = 0;
    const rx = K.val(0), ry = K.val(0), rw = K.val(10), rh = K.val(10), ra = K.val(0);
    K.onRender(() => { ring.style.left = rx.v + "px"; ring.style.top = ry.v + "px"; ring.style.width = rw.v + "px"; ring.style.height = rh.v + "px"; ring.style.opacity = ra.v; });

    // ======================= state + motions =======================
    const S = (ui.S = {});
    const curItems = () => (st.view === "skins" ? SKINS.map((s) => Object.assign({ kind: "skin" }, s)) : CX[st.cat].items.map((id) => Object.assign({ id, kind: "gun" }, ITEMS[id])));
    function buildRows() { ui.rows.forEach((r) => r.el.remove()); ui.rows = curItems().map((spec, i) => makeRow(i, spec)); }
    buildRows();
    const eqIdx = () => (st.view === "skins" ? st.skinWorn || 0 : CX[st.cat].items.indexOf(eqOf(st.cat)));
    // the info panel shows item i of the current list
    function showInfo(i, animate) {
      const spec = curItems()[i], it = spec.kind === "gun" ? ITEMS[spec.id] : ITEMS[eqOf(st.cat)];
      const name = spec.kind === "gun" ? it.name : spec.row, d = spec.kind === "gun" ? it.desc : `A ${RAR[spec.rar].label.toLowerCase()} look for your ${it.name.toLowerCase()}.\n${spec.owned ? "Yours: wear it any time." : "Comes from skin crates."}`;
      const target = nameFlip ? nameA : nameB; target.textContent = name; nameFlip = !nameFlip;
      if (animate) { nameRoll.set(0); nameRoll.to(1, 160, "outCubic"); descA.set(0.15); descA.to(1, 120, "outQuad"); } else { nameRoll.set(1); descA.set(1); }
      desc.textContent = d;
      const m = WL.mastery(spec.kind === "gun" ? it.kills : ITEMS[eqOf(st.cat)].kills);
      xpGoal.textContent = m.goal ? String(m.goal) : "MAX";
      if (animate) { arcV.set(0); arcV.to(m.frac, 350, "outCubic"); lvlV.set(m.tier); xpV.set(0); xpV.to(m.now, 300, "outQuad"); } else { arcV.set(m.frac); lvlV.set(m.tier); xpV.set(m.now); }
      const stats = it.stats;
      ui.stats.forEach((s, j) => {
        const label = (it.labels && it.labels[j]) || WL.STATS[j].label, fmt = (it.fmts && it.fmts[j]) || WL.STATS[j].fmt, sfx = (it.sfx && it.sfx[j]) || "";
        const swapWords = () => { if (s.lab.textContent !== label) { s.lab.textContent = label; if (animate) { s.la.set(0); s.la.to(1, 140, "outQuad"); } } s.fmt = fmt; s.sfx = sfx; };
        if (animate) { K.after(35 * j, () => { swapWords(); s.v.set(0); s.v.to(stats[j], 300, "outQuad"); s.b.set(0); s.b.to(1, 160, "outQuad"); }); } else { swapWords(); s.v.set(stats[j]); } });
      setAction(spec, animate, i);
      if (spec.kind === "gun") swapGun(spec.id, animate);
      else { const tint = spec.tint; gunA.style.filter = gunB.style.filter = tint ? `drop-shadow(0 0 0 transparent) hue-rotate(${tint[1] === "#f06a2c" ? 150 : 60}deg) saturate(1.4)` : "none"; if (animate) { gunIn.set(0.6); gunIn.to(1, 240, "outBack"); } }
    }
    function swapGun(id, animate) {
      const target = gunFlip ? gunA : gunB; target.src = ART + "guns/" + gunOf(id) + ".png"; gunFlip = !gunFlip; gunA.style.filter = gunB.style.filter = "none";
      if (animate) { gunSw.set(0); gunSw.to(1, 120, "outQuad"); gunIn.set(0); gunIn.to(1, 240, "outBack", 60); } else { gunSw.set(1); gunIn.set(1); }
    }
    // M7: the action button follows the selected item (hidden until usable: no dark disabled copies)
    function setAction(spec, animate, idx) {
      let label, col, kind;
      const at = idx != null ? idx : ui.rows.indexOf(ui.rows.find((r) => r.spec === spec));
      const isEq = st.view === "skins" ? at === (st.skinWorn || 0) : spec.id === eqOf(st.cat);
      if (!spec.owned) { kind = "buy"; label = spec.kind === "skin" ? "IN CRATES" : "BUY  " + K.fmt(spec.price); col = spec.kind === "skin" ? "#9aa0ae" : C.buy; }
      else if (isEq) { kind = "equipped"; label = spec.kind === "skin" ? "WORN" : "EQUIPPED"; col = "#ffffff"; }
      else { kind = "equip"; label = spec.kind === "skin" ? "WEAR" : "EQUIP"; col = C.green; }
      st.action = kind;
      const tgt = eqFlip ? eqLabelA : eqLabelB; tgt.textContent = label; eqFlip = !eqFlip;
      tintC.from = tintC.to === undefined ? col : K.mix(tintC.from, tintC.to, tintP.v).replace(/rgb\((\d+),(\d+),(\d+)\)/, (m, r, g, b) => "#" + [r, g, b].map((v) => (+v).toString(16).padStart(2, "0")).join("")); tintC.to = col;
      if (animate) { eqRoll.set(0); eqRoll.to(1, 160, "outCubic"); tintP.set(0); tintP.to(1, 120, "outQuad"); eq.popIt(160); } else { eqRoll.set(1); tintP.set(1); tintC.from = col; }
      if (SELSPLAT.on && eq.hov.b > 0.5) eqSplat.hold(kind === "buy" ? C.buy : kind === "equip" ? C.green : "#ffffff");
    }
    function selectRow(i, animate = true) {
      const prev = st.sel; st.sel = i;
      ui.rows.forEach((r, k) => { const on = k === i ? 1 : 0; if (animate) r.sel.to(on, on ? 180 : 140, on ? "outBack" : "outCubic"); else r.sel.set(on); });
      if (animate && prev !== i && ui.rows[i]) { ui.rows[i].n.popIt(180); }
      showInfo(i, animate);
    }
    function markEquipped(animate) {
      const e = eqIdx();
      ui.rows.forEach((r, k) => { const on = k === e ? 1 : 0; if (animate) { r.chk.s.to(on, on ? 240 : 120, on ? "outBack" : "inCubic"); r.chk.a.to(on, 100, "outQuad"); } else { r.chk.s.set(on); r.chk.a.set(on); } });
    }
    selectRow(eqIdx() < 0 ? 0 : eqIdx(), false); markEquipped(false);

    // ---- press helpers: M4 squash + I3 the button's splat at its left end (bars) / centred (squares), in its own colour ----
    const press = (n, splat, color, drops = 6) => { n.tap(); if (splat) { splat.click(color); const c = fx.box(splat.el); fx.spray(c.x + c.w / 2, c.y + c.h / 2, Math.max(c.w, c.h) * 0.32, drops, color); } };
    ui.press = press;

    // M1 · open (at the wipe's OnReveal + 0.05 s)
    ui.open = (t) => K.at(t, () => {
      bgWrap.a.set(0); bgWrap.a.to(1, 220, "outQuad");
      Object.values(G).forEach((g) => g.a.set(1));
      const rise = (n, d, dy, ms = 150, from = 0) => { n.a.set(from); n.dy.set(dy); n.a.to(1, ms, "outQuad", d); n.dy.to(0, ms, "outCubic", d); };
      const slide = (n, d, dx, ms = 150) => { n.a.set(0); n.dx.set(dx); n.a.to(1, ms, "outQuad", d); n.dx.to(0, ms, "outCubic", d); };
      const pop = (n, d, from = 0.8, ms = 180) => { n.a.set(0); n.s.set(from * (n === eq ? LI.equipS : 1)); n.a.to(1, 120, "outQuad", d); n.s.to(n === eq ? LI.equipS : 1, ms, "outBack", d); };
      rise(tTitle, 50, -14); tUnder.a.set(0); tUnder.sx.set(0.6); tUnder.a.to(1, 180, "outQuad", 80); tUnder.sx.to(1, 180, "outCubic", 80);
      pop(bClose, 100, 0.6); sStatus.a.set(0); sStatus.a.to(1, 150, "outQuad", 50);
      ui.tabs.forEach((tb, i) => slide(tb.n, 80 + 40 * i, -24));
      ui.tabs.forEach((tb, i) => { if (i === st.loadout) K.after(80 + 40 * i + 120, () => tb.mark.hold("#ffffff")); else tb.mark.a.set(0); });
      ui.thumbs.forEach((th, i) => { rise(th.n, 140 + 35 * i, -14); if (th.sel.b > 0.5) { th.sel.set(0); th.sel.to(1, 180, "outBack", 140 + 35 * 3 + 40); } });
      slide(panel, 100, -30, 180); rise(headN, 160, -10); dashes.a.set(0); dashes.sx.set(0); dashes.a.to(1, 120, "outQuad", 180); dashes.sx.to(1, 200, "outCubic", 180);
      ui.rows.forEach((r, i) => { slide(r.n, 220 + 35 * i, -40); if (r.chk.s.b > 0.5) { r.chk.s.set(0); r.chk.s.to(1, 240, "outBack", 220 + 35 * i + 60); } if (r.lockN.a.b > 0.5) { r.lockN.s.set(0.6); r.lockN.s.to(1, 180, "outBack", 220 + 35 * i + 40); } });
      slide(iPanel, 120, 40, 180); rise(card, 160, -16, 160);
      lv.a.set(0); lv.a.to(1, 150, "outQuad", 240); lv.s.set(LI.ringS * 0.9); lv.s.to(LI.ringS, 200, "outBack", 240); { const f = arcV.b; arcV.set(0); arcV.to(f, 450, "outCubic", 300); const x = xpV.b; xpV.set(0); xpV.to(x, 300, "outQuad", 300); }
      div2.a.set(0); div2.sx.set(0); div2.a.to(1, 120, "outQuad", 260); div2.sx.to(1, 200, "outCubic", 260);
      ui.stats.forEach((s, j) => { slide(s.n, 280 + 35 * j, 20); const v = s.v.b; s.v.set(0); s.v.to(v, 300, "outQuad", 300 + 35 * j); });
      pop(eq, 340, 0.8);
      rise(barN, 200, 30, 180); ui.bar.forEach((b, j) => pop(b.n, 240 + 35 * j, 0.6));
      gunN.a.set(0); gunN.s.set(0.85); gunN.a.to(1, 120, "outQuad", 180); gunN.s.to(1, 240, "outBack", 180);
      pop(prev, 300, 0.8); rise(coinsN, 100, 18, 160);
      fx.setFade(() => 1);
    });
    // M11 · close (X, B, Backspace): rows fold up bottom-first, then everything fades and shrinks a touch; the ink dries with it
    ui.close = (t) => K.at(t, () => {
      const n = ui.rows.length;
      ui.rows.forEach((r, i) => { const d = 20 * (n - 1 - i); r.n.a.to(0, 90, "inQuad", d); r.n.dy.to(-10, 90, "inQuad", d); });
      const after = 20 * n + 40;
      Object.values(G).forEach((g) => { g.a.to(0, 200, "inCubic", after); });
      bgWrap.a.to(0, 220, "inCubic", after);
      toastN.a.to(0, 200, "inCubic", after); // a toast still up leaves with the screen
      ui.tabs.forEach((tb) => tb.mark.dryOut(200));
      const t0 = K.t + after / 1000; fx.setFade(() => 1 - K.clamp((K.t - t0) / 0.2));
      eqSplat.dryOut(150);
    });
    // M4 · hover / pad focus (no ink, except EQUIP: the main action wears its splat while selected, I5)
    ui.hover = (t, n, on = true) => K.at(t, () => { if (n === eq && st.action === "equipped") return; n.hov.to(on ? 1 : 0, 100, "outQuad");
      if (n === eq && SELSPLAT.on) { if (on) eqSplat.hold(st.action === "buy" ? C.buy : st.action === "equip" ? C.green : "#ffffff"); else eqSplat.dryOut(200); } });
    // M6 · select a row (click / tap / A)
    ui.selectRow = (t, i, viaPad) => K.at(t, () => { const r = ui.rows[i]; if (!r) return;
      const col = r.spec.owned ? "#ffd400" : RAR[r.spec.rar].hex;
      r.n.tap(); if (r.ink) r.ink.el.remove(); const [lx, ly] = [ROW.x + ROW.shift + 14, r.top + ROW.h / 2];
      r.ink = inkSplat(rowsInner, r.el, lx, ly, ROW.h * 1.43, 9, col); r.ink.click(col);
      const c = fx.box(r.ink.el); fx.spray(c.x + c.w / 2, c.y + c.h / 2, c.w * 0.32, 6, col);
      selectRow(i, true); });
    // M8 · equip (EQUIP / X): the check moves to the new row; the slot's thumbnail takes the gun
    ui.equip = (t) => K.at(t, () => {
      if (st.action !== "equip") { eq.deny(); return; }
      press(eq, eqSplat, C.green, 10);
      const spec = ui.rows[st.sel].spec;
      if (st.view === "skins") st.skinWorn = st.sel; else st.equipped[st.loadout][st.cat] = spec.id;
      K.after(80, () => { markEquipped(true); const r = ui.rows[st.sel]; const c = fx.box(r.chk.el); fx.spray(c.x + c.w / 2, c.y + c.h / 2, c.w * 0.5, 6, C.check);
        if (st.view !== "skins") { const th = ui.thumbs[st.cat]; th.setItem(spec.id); th.n.popIt(200); }
        setAction(spec, true); });
    });
    // M9 · buy (BUY / X on a locked gun): enough coins → the coins count down, the lock pops off, BUY becomes EQUIP
    ui.buy = (t) => K.at(t, () => {
      const r = ui.rows[st.sel], spec = r.spec;
      if (st.coins < spec.price) { eq.deny(); eqSplat.land("#9aa0ae"); K.after(250, () => eqSplat.dryOut(200)); const c = fx.box(eq.el); fx.spray(c.x + 40, c.y + c.h / 2, 30, 3, "#9aa0ae"); return; }
      press(eq, eqSplat, C.buy, 10);
      st.coins -= spec.price; coinV.to(st.coins, 600, "outCubic"); coinsN.popIt(220);
      const m = div(root, "wl-minus", 0, 0); m.textContent = "−" + K.fmt(spec.price); m.style.fontSize = 34 * (L.phone ? 0.8 : L.k) + "px"; m.style.zIndex = 41;
      const cb = fx.box(coinsN.el.firstChild), mv = K.val(0); K.onRender(() => { m.style.left = cb.x + cb.w + 8 + "px"; m.style.top = cb.y + 10 - 22 * mv.v + "px"; m.style.opacity = mv.v < 0.7 ? 1 : 1 - (mv.v - 0.7) / 0.3; }); mv.to(1, 900, "outQuad");
      K.after(250, () => {
        spec.owned = true; ITEMS[spec.id].owned = true;
        r.lockN.s.to(1.3, 220, "outCubic"); r.lockN.dy.to(-20, 220, "outCubic"); r.lockN.a.to(0, 220, "outCubic");
        const c = fx.box(r.lockN.el); fx.spray(c.x + c.w / 2, c.y + c.h / 2, c.w * 0.5, 8, RAR[spec.rar].hex);
        r.nameRest.style.color = "#fff"; setAction(spec, true);
      });
      K.after(420, () => ui.toast(spec.name + " IS YOURS"));
    });
    // E7 · toast
    const toastN = box(root, 0, 0, 10, 10, "wl-abs", { a: 0 }); toastN.el.style.zIndex = 42;
    ui.toast = (text) => { toastN.el.innerHTML = ""; const k = L.phone ? 0.62 : L.k; const w = Math.max(360, text.length * 24) * k, hh = 66 * k;
      const e = div(toastN.el, "wl-toast", 0, 0, w, hh); e.style.fontSize = 30 * k + "px"; e.innerHTML = `<span style="padding-top:${4 * k}px">${text}</span>`;
      place(toastN.el, (W - w) / 2, L.phone ? 118 : L.oy + 846 * L.k, w, hh); toastN.a.set(0); toastN.dy.set(-10); toastN.a.to(1, 180, "outQuad"); toastN.dy.to(0, 180, "outCubic");
      toastN.a.to(0, 160, "inQuad", 180 + 2600); };
    // M2 · loadout tab switch (1-4): the open tab's white splat moves; the thumbnails swap to that loadout
    ui.tabTo = (t, i) => K.at(t, () => { if (i === st.loadout) return; const old = st.loadout; st.loadout = i;
      const tb = ui.tabs[i]; tb.n.tap(); ui.tabs[old].on.to(0, 120, "outQuad"); tb.on.to(1, 120, "outQuad"); ui.tabs[old].mark.dryOut(200); tb.mark.hold("#ffffff");
      const c = fx.box(tb.el); fx.spray(c.x + c.w / 2, c.y + c.h / 2, c.w * 0.5, 6, "#ffffff");
      ui.thumbs.forEach((th, k) => { th.n.a.to(0, 90, "inQuad", 15 * k); th.n.dy.to(10, 90, "inQuad", 15 * k); K.after(100 + 35 * k, () => { th.setItem(eqOf(k)); th.n.dy.set(-14); th.n.a.to(1, 150, "outQuad"); th.n.dy.to(0, 150, "outCubic"); }); });
      K.after(120, () => { markEquipped(true); selectRow(eqIdx() < 0 ? 0 : eqIdx(), true); }); });
    // M3 · slot switch (thumbnail / LB RB): the Selected look moves; the header rolls; rows fold out and the new rows rise
    function swapList(after) {
      const old = ui.rows, n = old.length;
      old.forEach((r, i) => { r.n.a.to(0, 90, "inQuad", 15 * i); r.n.dx.to(-16, 90, "inQuad", 15 * i); });
      K.after(15 * n + 90, () => { old.forEach((r) => r.el.remove()); ui.rows = curItems().map((spec, i) => makeRow(i, spec)); scrollV.set(0);
        ui.rows.forEach((r, i) => { r.n.a.set(0); r.n.dx.set(-40); r.n.a.to(1, 150, "outQuad", 35 * i); r.n.dx.to(0, 150, "outCubic", 35 * i); });
        markEquipped(false); ui.rows.forEach((r) => { if (r.chk.s.b > 0.5) { r.chk.s.set(0); r.chk.s.to(1, 240, "outBack", 35 * ui.rows.length + 60); } });
        const e = eqIdx(); selectRow(e < 0 ? 0 : e, true); if (after) after(); });
    }
    const rollHeader = (label) => { const el = head; const v = K.val(0); el.style.opacity = 1;
      K.onRender(() => { el.style.transform = `translateY(${v.v < 0.5 ? -20 * v.v * 2 : 20 * (1 - (v.v - 0.5) * 2)}px)`; el.style.opacity = v.v < 0.5 ? 1 - v.v * 2 : (v.v - 0.5) * 2; });
      v.to(0.5, 90, "inQuad"); K.after(90, () => { el.textContent = label; }); v.to(1, 140, "outCubic", 90); };
    ui.slotTo = (t, i) => K.at(t, () => { if (i === st.cat && st.view === "guns") return; const old = st.cat; st.cat = i; st.view = "guns";
      const th = ui.thumbs[i]; th.n.tap(); ui.thumbs[old].sel.to(0, 140, "outCubic"); th.sel.set(0); th.sel.to(1, 180, "outBack");
      const c = fx.box(th.el); fx.spray(c.x + c.w / 2, c.y + c.h / 2, c.w * 0.45, 6, C.gold);
      rollHeader(CX[i].label); swapList(); });
    // M10 · SKINS (the gun's looks in the same list) / CHARMS / WRAPS (SOON until their systems exist)
    ui.barPress = (t, j) => K.at(t, () => { const b = ui.bar[j]; b.n.tap(); b.sp.click("#ffffff"); const c = fx.box(b.sp.el); fx.spray(c.x + c.w / 2, c.y + c.h / 2, c.w * 0.3, 6, "#ffffff");
      if (j === 0) { if (st.view === "skins") { st.view = "guns"; rollHeader(CX[st.cat].label); swapList(); } else { st.view = "skins"; st.skinWorn = st.skinWorn || 0; rollHeader("SKINS"); swapList(); } return; }
      b.bub.a.set(0); b.bub.s.set(0); b.bub.a.to(1, 120, "outQuad"); b.bub.s.to(1, 200, "outBack"); b.bub.a.to(0, 150, "inQuad", 1300); b.bub.s.to(0.8, 150, "inQuad", 1300); });
    ui.closePress = (t) => K.at(t, () => { press(bClose, null); const c = fx.box(bClose.el); fx.spray(c.x + c.w / 2, c.y + c.h / 2, c.w * 0.45, 6, C.red); });
    ui.previewPress = (t) => K.at(t, () => press(prev, prevSplat, "#ffffff", 10));
    ui.favPress = (t) => K.at(t, () => { fav.tap(); fav.popIt(220); const p = fav.el.querySelector("path"); const on = p.getAttribute("fill") !== "#ffd400"; p.setAttribute("fill", on ? "#ffd400" : "rgba(255,255,255,0)"); p.setAttribute("stroke", on ? "#c58c3c" : "#8a8a90"); const c = fx.box(fav.el); if (on) fx.spray(c.x + c.w / 2, c.y + c.h / 2, c.w * 0.6, 5, "#ffd400"); });
    // M12 · focus ring: glides 0.12 s Cubic Out to an element (pad)
    ui.focus = (t, el, pad = 8) => K.at(t, () => { const b = fx.box(typeof el === "function" ? el() : el); const first = ra.b < 0.5;
      const go = (v, x) => (first ? v.set(x) : v.to(x, 120, "outCubic")); go(rx, b.x - pad); go(ry, b.y - pad); go(rw, b.w + 2 * pad); go(rh, b.h + 2 * pad); ra.to(1, 120, "outQuad"); });
    ui.unfocus = (t) => K.at(t, () => ra.to(0, 120, "outQuad"));
    // M13 · scroll (touch / long lists): momentum 0.45 s Cubic Out
    ui.scrollTo = (t, y) => K.at(t, () => scrollV.to(y, 450, "outCubic"));
    ui.hoverRow = (t, i, on = true) => K.at(t, () => { const r = ui.rows[i]; if (r) r.n.hov.to(on ? 1 : 0, 100, "outQuad"); });
    ui.back = (t) => K.at(t, () => { if (st.view === "skins") { st.view = "guns"; rollHeader(CX[st.cat].label); swapList(); } });
    ui.rarityOf = () => { const sp = ui.rows[st.sel] && ui.rows[st.sel].spec; return sp ? RAR[sp.rar].hex : C.ink; };
    // lookups for demos
    ui.rowEl = (i) => () => (ui.rows[i] ? ui.rows[i].el : root);
    ui.rowLeft = (i) => () => { const r = ui.rows[i]; const b = fx.box(r.el); return [b.x + b.w * 0.33, b.y + b.h / 2]; };
    ui.thumbEl = (i) => ui.thumbs[i].el; ui.tabEl = (i) => ui.tabs[i].el; ui.barEl = (j) => ui.bar[j].el;
    ui.equipEl = eq.el; ui.closeEl = bClose.el; ui.previewEl = prev.el; ui.favEl = fav.el;
    ui.panelEl = panel.el; ui.infoEl = iPanel.el;
    if (opts.coins != null) { st.coins = opts.coins; coinV.set(opts.coins); }
    if (opts.figma) { [tb, gunN.el, prev.el, prevSplat.el, coinsN.el, fav.el].forEach((e) => (e.style.display = "none")); CORNERS.length && cornerEls.forEach((e) => (e.style.display = "none")); ui.tabs.forEach((t) => (t.mark.el.style.display = "none")); }
    if (opts.closed) { bgWrap.a.set(0); Object.values(G).forEach((g) => g.a.set(0)); ui.tabs.forEach((tb) => tb.mark.a.set(0)); }
    return ui;
  };

  // ---------- the lobby before / after (the lobby HUD capture; LOADOUT opens WEAPONS) ----------
  WL.lobby = (parent, W, H, phone) => {
    const e = div(parent, "wl-abs", 0, 0, W, H); img(e, phone ? "lobby/lobby_polished_phone.jpg" : "lobby/lobby_polished.jpg", 0, 0, W, H, "wl-bg");
    const n = node(e, { grow: 0 });
    const btn = phone ? [380, 455] : [725, 1000];
    const glow = div(e, "wl-abs", btn[0] - 70, btn[1] - 70, 140, 140); glow.style.borderRadius = "50%"; glow.style.background = "radial-gradient(circle, rgba(255,255,255,.35), rgba(255,255,255,0) 70%)"; glow.style.opacity = 0;
    const gv = K.val(0); K.onRender(() => (glow.style.opacity = gv.v));
    return { n, btn, glowV: gv };
  };

  // ---------- SPAWN splat wipe (the existing UiScreens.OpenWipe at Speed 3, Hold 0.1: about 0.8 s click to open) ----------
  function splatD(n, seed) {
    let s = seed; const r = () => ((s = (s * 16807) % 2147483647) / 2147483647);
    const p = [];
    for (let i = 0; i < n; i++) { const a = (i / n) * Math.PI * 2; let rr = 0.8 + 0.16 * r(); if (i % 2 === 0) rr += 0.16 + 0.14 * r(); p.push([Math.cos(a) * rr, Math.sin(a) * rr]); }
    const m = (a, b) => [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2];
    let d = `M${m(p[n - 1], p[0]).map((v) => v.toFixed(4)).join(" ")}`;
    for (let i = 0; i < n; i++) { const q = p[i], nx = m(q, p[(i + 1) % n]); d += ` Q${q[0].toFixed(4)} ${q[1].toFixed(4)} ${nx[0].toFixed(4)} ${nx[1].toFixed(4)}`; }
    return d + " Z";
  }
  WL.wipe = (parent, W, H, t0, color = C.ink, opts = {}) => {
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
  WL.device = (stage, kind, label) => {
    const spec = { pc: { W: 1920, H: 1080, x: 0, y: 0, dw: 1920, dh: 1080 }, console: { W: 1920, H: 1080, x: 0, y: 0, dw: 1920, dh: 1080 },
      phone: { W: 1097, H: 507, dw: 1730, dh: 800, r: 70, b: 22 }, tablet: { W: 1067, H: 800, dw: 1160, dh: 870, r: 46, b: 26 },
      ultrawide: { W: 2520, H: 1080, dw: 1840, dh: 789, r: 16, b: 14 }, tv: { W: 1920, H: 1080, dw: 1600, dh: 900, r: 18, b: 16 } }[kind];
    if (spec.x == null) { spec.x = (1920 - spec.dw) / 2; spec.y = (1080 - spec.dh) / 2 + (label ? 10 : 0); }
    if (kind !== "pc" && kind !== "console") {
      div(stage, "wl-backdrop", 0, 0);
      const fr = div(stage, "wl-device", spec.x - spec.b, spec.y - spec.b, spec.dw + 2 * spec.b, spec.dh + 2 * spec.b); fr.style.borderRadius = spec.r + "px";
      if (label) { const l = K.h("div", "wl-devlabel", stage); l.textContent = label; place(l, spec.x, spec.y + spec.dh + spec.b + 14); l.style.width = spec.dw + "px"; l.style.textAlign = "center"; }
    }
    const el = div(stage, "wl-abs", spec.x, spec.y, spec.W, spec.H);
    el.style.transformOrigin = "0 0"; el.style.transform = `scale(${spec.dw / spec.W}, ${spec.dh / spec.H})`;
    if (kind === "phone" || kind === "tablet" || kind === "ultrawide" || kind === "tv") { el.style.borderRadius = Math.max(0, spec.r - spec.b) + "px"; el.style.overflow = "hidden"; }
    return { el, W: spec.W, H: spec.H, zoom: spec.dw / spec.W, x: spec.x, y: spec.y };
  };
})();
