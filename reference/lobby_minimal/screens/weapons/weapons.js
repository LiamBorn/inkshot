// Weapons (lm-weapons): the minimal temp lobby screen. One page: slot tabs on top, the slot's weapons as a list on the
// left, the shown weapon on the right (Stats · Skins · Passives). No Equip button anywhere (user, 2026-10-29): the
// loadout is picked when you join a match, so "in your loadout" is shown, never set. Items, prices, stats, skins and
// passives are the game's (ItemCatalog, WeaponConfig, CrateConfig, PassiveConfig via weapons_inkshot/preview/src/
// data.js); coins (2,600), kills and what you own are an example profile.
(() => {
  const { h, val, onRender, mix } = K;
  const C = UI.C, RAR = UI.RARITY;
  const SLOTS = ["Primary", "Secondary", "Utility", "Abilities"];

  // ---------- data ----------
  const gun = (dps, dmg, head, rate, range, mode, dmgText, headText) => ({ kind: "gun", rows: [
    { k: "DPS", n: dps, max: 340 }, { k: "Damage", n: dmg, max: 150, text: dmgText }, { k: "Headshot", n: head, max: 210, text: headText },
    { k: "Fire rate", n: rate, max: 600, unit: " rpm" }, { k: "Range", n: range, max: 138, unit: " studs" }, { k: "Fire mode", text: mode },
  ] });
  const spec = (kind, pairs) => ({ kind, rows: pairs.map(([k, text]) => ({ k, text })) });
  const ITEMS = [
    { id: "InkAK", name: "Ink AK", slot: 0, cls: "Assault rifle", rar: "Common", img: "guns/InkAK.png", price: 0, ...gun(340, 34, 60, 600, 64, "Auto") },
    { id: "InkShotgun", name: "Ink Shotgun", slot: 0, cls: "Shotgun", rar: "Rare", img: "guns/InkShotgun.png", price: 2000, ...gun(213, 128, 192, 100, 36, "Pump", "16 ×8", "24 ×8") },
    { id: "InkBurstRifle", name: "Ink Burst Rifle", slot: 0, cls: "Burst rifle", rar: "Uncommon", img: "guns/InkBurstRifle.png", price: 1500, ...gun(273, 40, 70, 409, 77, "Burst") },
    { id: "InkSniper", name: "Ink Sniper", slot: 0, cls: "Sniper", rar: "Epic", img: "guns/InkSniper.png", price: 3000, ...gun(133, 120, 210, 67, 138, "Charge") },
    { id: "InkPistol", name: "Ink Pistol", slot: 1, cls: "Pistol", rar: "Common", img: "guns/InkPistol.png", price: 0, ...gun(213, 32, 56, 400, 59, "Semi") },
    { id: "InkGrenade", name: "Ink Grenade", slot: 2, cls: "Grenade", rar: "Common", img: "guns/InkGrenade.png", price: 0,
      ...spec("grenade", [["Damage", "140 → 40"], ["Blast radius", "12 studs"], ["Ink cost", "50 ink"], ["Throw speed", "72"], ["Fuse", "0.95 s"], ["Type", "Throw"]]) },
    { id: "InkRPG", name: "Ink RPG", slot: 2, cls: "Launcher", rar: "Legendary", img: "guns/InkRPG.png", price: 3500, ...gun(107, 150, 150, 43, 98, "Single") },
    { id: "InkTempest", name: "Ink Tempest", slot: 3, cls: "Ability", rar: "Epic", img: "ability_inktempest.png", price: 0, ability: true,
      ...spec("ability", [["Effect", "Storm cloud"], ["Damage", "68 / s"], ["Area", "13.6 studs"], ["Lasts", "6.5 s"], ["Lock after use", "10 s"], ["Key", "Q / 4"]]) },
    { id: "TidalSlam", name: "Tidal Slam", slot: 3, cls: "Ability", rar: "Rare", img: "ability_tidalslam.png", price: 0, ability: true,
      ...spec("ability", [["Effect", "Leap + slam"], ["Damage", "360 → 110"], ["Area", "20.8 studs"], ["Lasts", "Instant"], ["Lock after use", "10 s"], ["Key", "Q / 4"]]) },
    { id: "Soon2", name: "Ability slot 2", slot: 3, cls: "Coming soon", rar: null, img: "rain_cloud.png", price: 0, ability: true, soon: true, kind: "soon", rows: [] },
    { id: "Soon3", name: "Ability slot 3", slot: 3, cls: "Coming soon", rar: null, img: "splash.png", price: 0, ability: true, soon: true, kind: "soon", rows: [] },
  ];
  const BY = Object.fromEntries(ITEMS.map((it) => [it.id, it]));
  const SRC = { BUNDLE: "the Koi bundle", "STREET PAINT": "the Street Paint Crate", "NEON ARCADE": "the Neon Arcade Crate", "COSMIC VAULT": "the Cosmic Vault Crate", "KOI CRATE": "the Koi Crate" };
  const RANK = { Common: 1, Uncommon: 2, Rare: 3, Epic: 4, Legendary: 5 };
  const sk = (gunId, list) => list.map(([id, name, rar, src]) => ({ id: id === "Default" ? "Default" : `${gunId}_${id}`, name, rar, src: src ? SRC[src] : null,
    img: id === "Default" ? BY[gunId].img : `skins/${gunId}_${id}.webp` }));
  const SKINS = {
    InkAK: sk("InkAK", [["Default", "Default", "Common"], ["Koi", "Koi", "Legendary", "BUNDLE"], ["Chalk", "Chalk", "Common", "STREET PAINT"], ["DripStripes", "Drip Stripes", "Uncommon", "STREET PAINT"],
      ["Wildstyle", "Wildstyle", "Legendary", "STREET PAINT"], ["ButtonBlue", "Button Blue", "Common", "NEON ARCADE"], ["PixelCamo", "Pixel Camo", "Uncommon", "NEON ARCADE"], ["HiScore", "Hi-Score", "Legendary", "NEON ARCADE"],
      ["CometGrey", "Comet Grey", "Common", "COSMIC VAULT"], ["Meteorite", "Meteorite", "Rare", "COSMIC VAULT"], ["EventHorizon", "Event Horizon", "Legendary", "COSMIC VAULT"],
      ["RicePaper", "Rice Paper", "Common", "KOI CRATE"], ["TidePool", "Tide Pool", "Rare", "KOI CRATE"], ["KoiPond", "Koi Pond", "Legendary", "KOI CRATE"]]),
    InkBurstRifle: sk("InkBurstRifle", [["Default", "Default", "Common"], ["BrickRed", "Brick Red", "Common", "STREET PAINT"], ["ThrowUp", "Throw-Up", "Epic", "STREET PAINT"], ["Scanline", "Scanline", "Uncommon", "NEON ARCADE"],
      ["Overclock", "Overclock", "Legendary", "NEON ARCADE"], ["Starfield", "Starfield", "Uncommon", "COSMIC VAULT"], ["CherryBlossom", "Cherry Blossom", "Uncommon", "KOI CRATE"], ["DragonGate", "Dragon Gate", "Legendary", "KOI CRATE"]]),
    InkShotgun: sk("InkShotgun", [["Default", "Default", "Common"], ["TrafficCone", "Traffic Cone", "Common", "STREET PAINT"], ["BubbleLetters", "Bubble Letters", "Rare", "STREET PAINT"], ["JoystickRed", "Joystick Red", "Common", "NEON ARCADE"],
      ["NeonTube", "Neon Tube", "Rare", "NEON ARCADE"], ["NightSky", "Night Sky", "Common", "COSMIC VAULT"], ["GildedComet", "Gilded Comet", "Rare", "COSMIC VAULT"], ["Bamboo", "Bamboo", "Common", "KOI CRATE"], ["Lotus", "Lotus", "Rare", "KOI CRATE"]]),
    InkSniper: sk("InkSniper", [["Default", "Default", "Common"], ["CheckerTag", "Checker Tag", "Uncommon", "STREET PAINT"], ["Masterpiece", "Masterpiece", "Legendary", "STREET PAINT"], ["TokenGold", "Token Gold", "Common", "NEON ARCADE"],
      ["Synthwave", "Synthwave", "Epic", "NEON ARCADE"], ["OrbitRings", "Orbit Rings", "Uncommon", "COSMIC VAULT"], ["Nebula", "Nebula", "Legendary", "COSMIC VAULT"], ["Tide", "Tide", "Uncommon", "KOI CRATE"], ["GoldenCarp", "Golden Carp", "Epic", "KOI CRATE"]]),
    InkPistol: sk("InkPistol", [["Default", "Default", "Common"], ["Koi", "Koi", "Legendary", "BUNDLE"], ["PrimerGrey", "Primer Grey", "Common", "STREET PAINT"], ["Stencil", "Stencil", "Uncommon", "STREET PAINT"],
      ["CabinetBlack", "Cabinet Black", "Common", "NEON ARCADE"], ["HoloChip", "Holo Chip", "Rare", "NEON ARCADE"], ["MoonDust", "Moon Dust", "Common", "COSMIC VAULT"], ["Aurora", "Aurora", "Uncommon", "COSMIC VAULT"],
      ["Supernova", "Supernova", "Epic", "COSMIC VAULT"], ["RiverStone", "River Stone", "Common", "KOI CRATE"], ["PaperLantern", "Paper Lantern", "Uncommon", "KOI CRATE"]]),
    InkRPG: sk("InkRPG", [["Default", "Default", "Common"], ["HazardTape", "Hazard Tape", "Rare", "STREET PAINT"], ["GridRunner", "Grid Runner", "Uncommon", "NEON ARCADE"], ["Satellite", "Satellite", "Common", "COSMIC VAULT"], ["InkWash", "Ink Wash", "Common", "KOI CRATE"]]),
    InkGrenade: [],
  };
  const PASSIVES = {
    InkAK: [["QuickMag", "Quick Mag", "Reloads 15% faster", "Reload 1.6 s → 1.36 s"], ["SteadyGrip", "Steady Grip", "Spray stays tighter", "Bloom per shot −25%"], ["DeepMag", "Deep Mag", "+6 rounds per magazine", "Magazine 30 → 36"]],
    InkBurstRifle: [["SnapBurst", "Snap Burst", "10% less time between bursts", "Burst gap 0.3 s → 0.27 s"], ["TightGroup", "Tight Group", "Bursts land closer together", "Spread −25%"], ["QuickScope", "Quick Scope", "Zooms in 40% faster", "Zoom 0.22 s → 0.13 s"]],
    InkShotgun: [["Choke", "Choke", "Pellet cone 15% tighter", "Cone 7 → 6 degrees"], ["SlugReach", "Slug Reach", "Full damage 4 studs further", "Falloff 13 → 17 studs"], ["FastPump", "Fast Pump", "Reloads 15% faster", "Reload 2.2 s → 1.87 s"]],
    InkSniper: [["HairTrigger", "Hair Trigger", "Charges 10% faster", "Charge 0.55 s → 0.5 s"], ["FastScope", "Fast Scope", "Zooms in 40% faster", "Zoom 0.25 s → 0.15 s"], ["BoltOil", "Bolt Oil", "Reloads 15% faster", "Reload 2.4 s → 2.04 s"]],
    InkPistol: [["QuickDraw", "Quick Draw", "Pulls out twice as fast", "Switch 0.3 s → 0.15 s"], ["ExtendedClip", "Extended Clip", "+4 rounds per magazine", "Magazine 12 → 16"], ["SteadyAim", "Steady Aim", "Spread 30% tighter", "Spread 2 → 1.4 degrees"]],
    InkGrenade: [["LongThrow", "Long Throw", "Throws 12% further", "Throw speed 72 → 81"], ["ShortFuse", "Short Fuse", "Bursts 25% sooner", "Fuse 0.95 s → 0.71 s"], ["BigSplash", "Big Splash", "Blast 10% wider", "Blast radius 12 → 13.2 studs"]],
    InkRPG: [["BigBang", "Big Bang", "Blast 12% wider", "Splash 10 → 11.2 studs"], ["HotLoader", "Hot Loader", "Reloads 15% faster", "Reload 2.0 s → 1.7 s"], ["LongFlight", "Long Flight", "Rockets fly 20% further", "Range 98 → 118 studs"]],
  };
  const UNLOCKS = [10, 50, 150];
  const TIER = ["I", "II", "III"];

  // the example profile (fresh per demo)
  const profile = (o = {}) => ({
    coins: 2600,
    owned: new Set(["InkAK", "InkShotgun", "InkPistol", "InkGrenade", "InkTempest", "TidalSlam"]),
    loadout: ["InkAK", "InkPistol", "InkGrenade", "TidalSlam"],
    ownedSkins: new Set(["InkAK_Chalk", "InkAK_RicePaper", "InkShotgun_TrafficCone", "InkPistol_PrimerGrey", "InkPistol_Stencil"]),
    worn: { InkPistol: "InkPistol_Stencil" },
    kills: { InkAK: 38, InkShotgun: 12, InkPistol: 163, InkGrenade: 6 },
    pasOn: { InkAK: ["QuickMag"], InkPistol: ["QuickDraw", "ExtendedClip"], InkShotgun: [], InkGrenade: [] },
    fresh: new Set(["InkShotgun"]), // the lobby "!" (a new passive unlocked on the Shotgun)
    ...o,
  });

  // ---------- small helpers ----------
  const art = (p) => "art/" + p;
  const dot = (col) => `<span class="wp-dot" style="background:${col}"></span>`;
  // element box in canvas px (works under the viewing scale)
  const rectOf = (el) => {
    const s = K.stage.getBoundingClientRect(), r = el.getBoundingClientRect(), k = s.width / K.W;
    return { x: (r.left - s.left) / k, y: (r.top - s.top) / k, w: r.width / k, h: r.height / k };
  };

  // the lobby HUD's coin counter, patched to the example balance (fades with the HUD picture)
  function hudPatch(lobby, P) {
    const el = h("div", "wp-hudpatch");
    lobby.scrim.parentNode.insertBefore(el, lobby.scrim);
    K.box(el, 96, 904, 98, 50);
    el.style.background = `url(art/hud_coin_bg.png) 0 0 / 98px 50px no-repeat`;
    const tx = h("span", "", el, K.fmt(P.coins));
    onRender(() => { el.style.opacity = 1 - K.clamp(lobby.p.v * 1.6); });
    return { set: (n) => (tx.textContent = K.fmt(n)) };
  }

  // ---------- the screen ----------
  function screen(S, P, opt = {}) {
    const phone = K.phone;
    const lobby = UI.lobby(S.stage);
    const patch = hudPatch(lobby, P);
    const KEYS = [[["Q", "E"], "Slot"], [["↑", "↓"], "Browse"], ["Enter", "Select"], ["/", "Search"], ["Backspace", "Back"]];
    const PAD = [[["LB", "RB"], "Slot"], ["A", "Select"], ["Y", "View"], ["X", "Preview"], ["B", "Back"]];
    const sh = UI.shell(S.stage, { title: "Weapons", tabs: SLOTS, coins: P.coins, gems: 0, hints: KEYS, onTab: (i, dir) => showTab(i, dir) });
    const toast = UI.toast(S.stage, { bottom: phone ? 16 : 40 });
    const box = sh.box;

    // layout (relative to sh.content)
    const L = phone ? {
      list: [0, 0, 316, box.h], row: { x: 8, y0: 8, step: 80, w: 300, h: 72, pic: [10, 16, 80, 40], name: [100, 12], meta: null, status: "below" },
      det: [332, 0, box.w - 332, box.h], pad: 20, name: [20, 12], meta: null, chip: false,
      stage: [20, 46, box.w - 332 - 40, 116], imgH: 100, tabs: [20, 166], tabW: 132, line: 206,
      view: [20, 216, box.w - 332 - 40, 128], act: [20, 352, box.w - 332 - 40, 52],
      stat: { cols: 2, gap: 25, y0: 4, step: 40, bar: 28, delta: false, caption: false },
      skin: { cols: 5, w: 113, h: 58, gx: 11, gy: 10, picH: 34, name: false }, prow: { h: 58, step: 64 },
    } : {
      list: [0, 0, 560, 832], row: { x: 16, y0: 120, step: 112, w: 528, h: 104, pic: [16, 16, 144, 72], name: [176, 20], meta: [176, 56], status: "right" },
      det: [584, 0, 1208, 832], pad: 40, name: [40, 30], meta: [40, 72], chip: true,
      stage: [40, 108, 1128, 324], imgH: 270, tabs: [40, 444], tabW: 168, line: 492,
      view: [40, 512, 1128, 216], act: [40, 744, 1128, 56],
      stat: { cols: 2, gap: 40, y0: 36, step: 60, bar: 30, delta: true, caption: true },
      skin: { cols: 7, w: 152, h: 100, gx: 10, gy: 16, picH: 62, name: true }, prow: { h: 64, step: 76 },
    };

    // ===== list panel =====
    const listP = h("div", "lm-panel", sh.content); K.box(listP, ...L.list);
    let search = null, searchQ = null, caretEl = null, countEl = null, emptyEl = null;
    if (!phone) {
      search = h("div", "wp-search", listP); K.box(search, 24, 24, 512, 48);
      search.innerHTML = `${UI.icon("search", 20, C.t3)}<span class="ph" style="flex:1">Search all weapons</span><span class="lm-key">/</span>`;
      countEl = h("div", "wp-abs lm-label", listP); K.box(countEl, 24, 88, 512, 18);
      emptyEl = h("div", "wp-abs", listP); K.box(emptyEl, 24, 160, 512, 120);
      emptyEl.style.cssText += "display:none;flex-direction:column;align-items:center;gap:14px;text-align:center;";
      const note = h("div", "wp-abs lm-small", listP); K.box(note, 24, 776, 512, 40);
      note.style.cssText += "display:flex;align-items:center;gap:10px;";
      note.innerHTML = `${UI.icon("info", 20, C.t2)}<span>You pick your loadout when you join a match.</span>`;
    }
    const rowsWrap = h("div", "wp-abs", listP); K.box(rowsWrap, 0, 0, L.list[2], L.list[3]);
    const rowsA = val(1), rowsX = val(0);
    onRender(() => { rowsWrap.style.opacity = rowsA.v; rowsWrap.style.transform = `translateX(${rowsX.v}px)`; });

    const rows = {};
    ITEMS.forEach((it) => {
      const R = L.row;
      const card = UI.card(rowsWrap, { x: R.x, y: R.y0, w: R.w, h: R.h });
      const pic = h("img", "wp-abs", card.el); pic.src = art(it.img); K.box(pic, ...R.pic); pic.style.objectFit = "contain";
      if (it.soon) pic.style.opacity = 0.25;
      if (it.ability && !it.soon) { pic.style.height = R.pic[3] + "px"; }
      const nm = h("div", "wp-abs wp-row-name", card.el); K.box(nm, ...R.name);
      if (phone) nm.style.fontSize = "18px";
      nm.innerHTML = `${phone ? "" : ""}${it.name}`;
      const fresh = h("span", "wp-dot", nm); fresh.style.cssText += `background:${C.accent};margin-left:10px;vertical-align:4px;`;
      const freshA = val(P.fresh.has(it.id) ? 1 : 0);
      onRender(() => { fresh.style.opacity = freshA.v; });
      let meta = null;
      if (R.meta) { meta = h("div", "wp-abs wp-meta", card.el); K.box(meta, ...R.meta); }
      const st = h("div", phone ? "wp-abs" : "wp-status", card.el);
      if (phone) { K.box(st, 100, 40, 190, 24); st.style.cssText += "display:flex;align-items:center;gap:8px;font-size:18px;"; }
      rows[it.id] = { it, card, nm, meta, st, freshA, shown: false };
    });
    const inLoadout = (it) => P.loadout[it.slot] === it.id;
    const owns = (it) => P.owned.has(it.id);
    function paintRow(r, hit = false) {
      const it = r.it;
      if (r.meta) {
        const rar = it.rar ? `${dot(RAR[it.rar])}<span>${it.rar}</span><span class="t3">·</span>` : "";
        r.meta.innerHTML = (hit ? `<span class="lm-label" style="color:${C.t1}">${SLOTS[it.slot]}</span><span class="t3">·</span>` : "") + rar + `<span>${it.cls}</span>`;
      }
      let s;
      if (it.soon) s = `<span class="${phone ? "" : "lm-small"} t3" style="${phone ? "font-size:18px" : ""}">Soon</span>`;
      else if (inLoadout(it)) s = phone ? `${dot(C.accent)}<span style="font-size:18px;font-weight:700">In loadout</span>` : `<span class="lm-chip" style="color:${C.t1}">${dot(C.accent).replace("wp-dot", "dot")}In loadout</span>`;
      else if (owns(it)) s = `<span class="${phone ? "" : "lm-small"} t3" style="${phone ? "font-size:18px" : ""}">Owned</span>`;
      else s = `${UI.icon("lock", phone ? 18 : 18, C.t3)}${UI.price(h("span"), it.price, "coin", 18).outerHTML.replace('<span class="lm-num"', `<span class="lm-num" style="color:${C.coin}"`)}`;
      r.st.innerHTML = s;
    }

    // ===== details panel =====
    const detP = h("div", "lm-panel", sh.content); K.box(detP, ...L.det);
    const nameEl = h("div", "wp-abs " + (phone ? "lm-h3" : "lm-h2"), detP); K.box(nameEl, ...L.name);
    let metaEl = null;
    if (L.meta) { metaEl = h("div", "wp-abs wp-meta", detP); K.box(metaEl, ...L.meta); }
    let chipEl = null;
    if (L.chip) { chipEl = h("div", "wp-abs", detP); chipEl.style.right = L.pad + "px"; chipEl.style.top = "34px"; }
    const stage = h("div", "wp-abs wp-stage", detP); K.box(stage, ...L.stage);
    // one preloaded <img> per picture (guns, abilities, every skin), faded in and out: no src swaps, so no stale frame
    const pics = {};
    const pic = (src) => {
      if (pics[src]) return pics[src];
      const im = h("img", "", stage); im.src = art(src); im.style.height = L.imgH + "px";
      const a = val(0);
      onRender(() => { im.style.opacity = a.v; im.style.visibility = a.v < 0.005 ? "hidden" : "visible"; im.style.transform = `translate(-50%, -50%) translateY(${(1 - a.v) * 6}px)`; });
      return (pics[src] = { im, a });
    };
    ITEMS.forEach((it) => pic(it.img));
    Object.values(SKINS).forEach((l) => l.forEach((x) => pic(x.img)));
    let frontSrc = null;
    const dim = val(0);
    onRender(() => { const f = `saturate(${1 - 0.7 * dim.v}) brightness(${1 - 0.5 * dim.v})`; Object.values(pics).forEach((p) => (p.im.style.filter = f)); });
    const lock = h("div", "wp-lock", stage); const LS = phone ? 52 : 72;
    K.box(lock, L.stage[2] / 2 - LS / 2, L.stage[3] / 2 - LS / 2, LS, LS); lock.innerHTML = UI.icon("lock", phone ? 24 : 32, C.t1);
    const lockA = val(0);
    onRender(() => { lock.style.opacity = lockA.v; });
    let spin = null;
    if (!phone) { spin = h("div", "wp-abs lm-small t3", stage); spin.style.cssText += "right:0;bottom:0;display:flex;align-items:center;gap:6px;"; spin.innerHTML = `${UI.icon("refresh", 16, C.t3)}Drag to spin`; }

    const tabsWrap = h("div", "wp-abs", detP); K.box(tabsWrap, ...L.tabs);
    const vt = UI.tabs(tabsWrap, ["Stats", "Skins", "Passives"], { onChange: (i, dir) => showView(i, dir) });
    vt.items.forEach((it) => { it.style.width = L.tabW + "px"; it.style.justifyContent = "center"; it.style.padding = "0"; });
    const vline = h("div", "wp-abs", detP); K.box(vline, L.pad, L.line, L.view[2], 1); vline.style.background = "var(--line)";
    const viewWrap = h("div", "wp-abs", detP); K.box(viewWrap, ...L.view);
    const views = [0, 1, 2].map(() => { const v = h("div", "wp-abs", viewWrap); K.box(v, 0, 0, L.view[2], L.view[3]); return v; });
    const vA = [val(1), val(0), val(0)], vX = [val(0), val(0), val(0)];
    views.forEach((v, i) => onRender(() => { v.style.opacity = vA[i].v; v.style.transform = `translateX(${vX[i].v}px)`; v.style.visibility = vA[i].v < 0.01 ? "hidden" : "visible"; }));
    const soonEl = h("div", "wp-abs lm-body t2", viewWrap); K.box(soonEl, 0, 8, L.view[2], 60); soonEl.style.display = "none";

    // --- stats view ---
    const SV = views[0], ST = L.stat;
    let capEl = null;
    if (ST.caption) { capEl = h("div", "wp-abs wp-meta", SV); K.box(capEl, 0, 0, L.view[2], 20); }
    const colW = (L.view[2] - ST.gap) / 2;
    const statRows = [0, 1, 2, 3, 4, 5].map((i) => {
      const cx = (i < 3 ? 0 : colW + ST.gap), cy = ST.y0 + (i % 3) * ST.step;
      const el = h("div", "wp-abs wp-statrow", SV); K.box(el, cx, cy, colW, ST.step - 8);
      const lab = h("div", "wp-abs lm-label", el); K.box(lab, 0, 0);
      if (phone) { lab.style.fontSize = "18px"; lab.style.letterSpacing = "0"; lab.style.textTransform = "none"; lab.style.fontWeight = "500"; }
      const v = h("div", "val", el); v.style.right = (ST.delta ? 76 : 0) + "px"; if (phone) { v.style.fontSize = "18px"; v.style.top = "-2px"; }
      const d = h("div", "dlt", el); d.style.right = "0px"; d.style.width = "70px"; if (!ST.delta) d.style.display = "none";
      const bar = h("div", "wp-bar", el); K.box(bar, 0, ST.bar, colW, phone ? 4 : 6);
      const fill = h("div", "fill", bar), tick = h("div", "tick", bar);
      if (phone) { tick.style.top = "-4px"; tick.style.height = "12px"; }
      const R = { el, lab, v, d, bar, num: val(0), fill: val(0), tick: val(0), tickA: val(0), dA: val(0), text: null, unit: "" };
      onRender(() => {
        v.textContent = R.text != null ? R.text : K.fmt(R.num.v) + R.unit;
        fill.style.width = R.fill.v * 100 + "%"; tick.style.left = R.tick.v * 100 + "%"; tick.style.opacity = R.tickA.v; d.style.opacity = R.dA.v;
      });
      return R;
    });

    // --- skins view (one grid per gun, built on first use) ---
    const grids = {};
    function grid(id) {
      if (grids[id]) return grids[id];
      const g = h("div", "wp-abs", views[1]); K.box(g, 0, 0, L.view[2], L.view[3]);
      const list = order(SKINS[id] || []);
      const cards = {};
      const SK = L.skin;
      list.forEach((s, i) => {
        const cx = (i % SK.cols) * (SK.w + SK.gx), cy = Math.floor(i / SK.cols) * (SK.h + SK.gy);
        if (cy + SK.h > L.view[3] + 1) return; // more than fit: the grid scrolls (not shown)
        const c = UI.card(g, { x: cx, y: cy, w: SK.w, h: SK.h, rarity: s.rar });
        const pic = h("img", "wp-abs", c.el); pic.src = art(s.img); K.box(pic, 8, 8, SK.w - 16, SK.picH); pic.style.objectFit = "contain";
        const own = s.id === "Default" || P.ownedSkins.has(s.id);
        if (!own) pic.style.opacity = 0.35;
        if (SK.name) { const n = h("div", "wp-abs lm-small", c.el); K.box(n, 12, SK.h - 28, SK.w - 24, 20); n.textContent = s.name; n.style.color = own ? C.t1 : C.t3; n.style.whiteSpace = "nowrap"; n.style.overflow = "hidden"; }
        if (!own) { const lk = h("div", "wp-abs", c.el); lk.style.right = "8px"; lk.style.top = "8px"; lk.innerHTML = UI.icon("lock", 16, C.t3); }
        const chk = h("div", "wp-abs", c.el); chk.style.cssText += `right:8px;top:8px;width:22px;height:22px;border-radius:50%;background:${C.accent};display:flex;align-items:center;justify-content:center;`;
        chk.innerHTML = UI.icon("check", 14, C.onAccent, 3);
        const chkA = val(0); onRender(() => { chk.style.opacity = chkA.v; });
        cards[s.id] = { s, c, own, chkA };
      });
      const empty = h("div", "wp-abs lm-body t2", g); K.box(empty, 0, 8, L.view[2], 40);
      empty.textContent = list.length ? "" : `No skins for the ${BY[id].name} yet.`;
      grids[id] = { g, cards, list };
      return grids[id];
    }
    const order = (list) => {
      const own = (s) => s.id === "Default" || P.ownedSkins.has(s.id);
      return [...list].sort((a, b) => (a.id === "Default" ? -1 : b.id === "Default" ? 1 : 0) || (own(b) - own(a)) || (RANK[b.rar] - RANK[a.rar]));
    };
    const wornOf = (id) => P.worn[id] || "Default";

    // --- passives view (3 rows per gun) ---
    const prowsBy = {};
    function prows(id) {
      if (prowsBy[id]) return prowsBy[id];
      const g = h("div", "wp-abs", views[2]); K.box(g, 0, 0, L.view[2], L.view[3]);
      const kills = P.kills[id] || 0;
      const rowsP = (PASSIVES[id] || []).map(([pid, name, text, detail], i) => {
        const el = h("div", "wp-prow", g); K.box(el, 0, i * L.prow.step, L.view[2], L.prow.h);
        const tier = h("div", "wp-tier", el); const ts = phone ? 34 : 40; K.box(tier, 12, (L.prow.h - ts) / 2, ts, ts); tier.textContent = TIER[i];
        const nm = h("div", "wp-abs " + (phone ? "" : "lm-h3"), el); K.box(nm, ts + 26, phone ? 16 : 9);
        if (phone) { nm.style.fontSize = "18px"; nm.style.fontWeight = "700"; }
        nm.textContent = name;
        if (!phone) { const tx = h("div", "wp-abs lm-small", el); K.box(tx, ts + 26, 37); tx.textContent = `${text} · ${detail}`; }
        const unlocked = kills >= UNLOCKS[i];
        const R = { pid, name, text, detail, el, unlocked, on: val((P.pasOn[id] || []).includes(pid) ? 1 : 0) };
        if (unlocked) {
          const sw = h("div", "wp-switch", el); sw.style.right = "16px"; sw.style.top = (L.prow.h - 30) / 2 + "px";
          const kn = h("div", "knob", sw);
          onRender(() => { sw.style.background = mix(C.s3, C.accent, R.on.v); kn.style.left = 3 + 22 * R.on.v + "px"; kn.style.background = mix(C.t2, C.onAccent, R.on.v); });
          R.sw = sw;
        } else {
          const lk = h("div", "wp-abs", el); lk.style.cssText += `right:16px;top:0;height:${L.prow.h}px;display:flex;align-items:center;gap:10px;color:${C.t2};font-size:${phone ? 18 : 15}px;`;
          lk.innerHTML = `${UI.icon("lock", 16, C.t3)}<span>${phone ? `${kills} / ${UNLOCKS[i]} kills` : `Unlocks at ${UNLOCKS[i]} kills · ${kills} / ${UNLOCKS[i]}`}</span>`;
          if (!phone) { const b = h("div", "wp-bar", lk); b.style.position = "relative"; b.style.width = "96px"; b.style.height = "4px"; const f = h("div", "fill", b); f.style.width = (kills / UNLOCKS[i]) * 100 + "%"; f.style.background = C.t2; }
        }
        return R;
      });
      prowsBy[id] = { g, rows: rowsP };
      return prowsBy[id];
    }
    const pasCount = (id) => (P.pasOn[id] || []).length;

    // --- action row ---
    const act = h("div", "wp-abs", detP); K.box(act, ...L.act);
    const stateEl = h("div", "wp-abs " + (phone ? "" : "lm-body"), act); K.box(stateEl, 0, 0, phone ? 260 : 560, L.act[3]);
    stateEl.style.cssText += `display:flex;align-items:center;gap:10px;color:${C.t2};${phone ? "font-size:18px;font-weight:500;line-height:1.2;" : ""}`;
    const btns = h("div", "wp-abs", act); btns.style.cssText += `right:0;top:0;height:${L.act[3]}px;display:flex;align-items:center;gap:12px;`;
    const bPrev = UI.button(btns, { label: "Preview", icon: "eye", kind: "secondary" });
    const bGem = UI.button(btns, { label: `${UI.gemImg(22).replace("display:block", "display:inline-block;vertical-align:-4px;margin-right:8px")}Soon`, kind: "disabled" });
    const bBuy = UI.button(btns, { label: "", kind: "primary" });
    if (phone) [bPrev, bGem].forEach((b) => (b.el.style.height = "48px"));
    const deny = UI.deny(bBuy.el, stateEl);
    const spinEl = UI.spinner(null, 22, C.t3);
    const coinIn = (n) => `<span style="display:inline-flex;align-items:center;gap:6px;vertical-align:middle">${UI.coinImg(22)}<span class="lm-num">${K.fmt(n)}</span></span>`;

    // ===== state =====
    let tab = 0, cur = null, view = 0, buy = "idle", armT = 0, shownSkin = null, query = "";
    const rowOrder = (i) => ITEMS.filter((it) => it.slot === i);
    function layoutRows(list, hits = false) {
      Object.values(rows).forEach((r) => { r.card.el.style.display = "none"; r.shown = false; });
      list.forEach((it, n) => { const r = rows[it.id]; r.card.el.style.display = ""; r.card.el.style.top = L.row.y0 + n * L.row.step + "px"; r.shown = true; paintRow(r, hits && it.slot !== tab); });
      if (countEl) {
        const own = list.filter((it) => owns(it) && !it.soon).length, soon = list.filter((it) => it.soon).length;
        countEl.textContent = hits ? `${list.length} found` : tab === 3 ? `${list.length - soon} abilities · ${soon} coming soon` : `${list.length} ${list.length === 1 ? "weapon" : "weapons"} · ${own} owned`;
      }
      if (emptyEl) {
        emptyEl.style.display = hits && !list.length ? "flex" : "none";
        if (hits && !list.length) { emptyEl.innerHTML = `<div class="lm-body t2">Nothing matches “${query}”</div>`; const b = UI.button(emptyEl, { label: "Clear search", kind: "ghost" }); }
      }
    }
    function showTab(i, dir = 1, keepSel = false) {
      tab = i;
      if (query) setQuery("", true);
      layoutRows(rowOrder(i));
      rowsA.set(0); rowsX.set(12 * dir); rowsA.to(1, 150, "outCubic"); rowsX.to(0, 150, "outCubic"); // K3
      if (!keepSel) select(P.loadout[i], { dir, quiet: true });
    }
    function setQuery(q, silent = false) {
      query = q;
      if (search) {
        const ph = search.querySelector(".ph");
        ph.innerHTML = q ? `<span class="q">${q}</span><span class="wp-caret"></span>` : (silent ? "Search all weapons" : `<span class="wp-caret"></span><span style="margin-left:6px">Search all weapons</span>`);
      }
      if (!q) { if (!silent) layoutRows(rowOrder(tab)); return; }
      const ql = q.toLowerCase();
      const hitsHere = ITEMS.filter((it) => !it.soon && it.slot === tab && (it.name.toLowerCase().includes(ql) || it.cls.toLowerCase().includes(ql)));
      const hitsElse = ITEMS.filter((it) => !it.soon && it.slot !== tab && (it.name.toLowerCase().includes(ql) || it.cls.toLowerCase().includes(ql)));
      layoutRows(hitsHere.concat(hitsElse), true);
    }
    function compareBase(it) {
      const lo = BY[P.loadout[it.slot]];
      if (!lo || it.kind !== "gun") return { lo, base: null };
      return { lo, base: lo.id !== it.id && lo.kind === "gun" ? lo : null };
    }
    function paintStats(it, prevKind) {
      const { lo, base } = compareBase(it);
      if (capEl) {
        capEl.innerHTML = it.soon ? "" : it.ability ? `${dot(C.accent)}<span>In your loadout: ${lo.name}</span>`
          : lo.id === it.id ? `${dot(C.accent)}<span>This is the one in your loadout</span>`
          : base ? `${dot(C.accent)}<span>Compared with your ${lo.name} (in your loadout)</span>`
          : `${dot(C.accent)}<span>Your ${lo.name} is a different kind · nothing to compare</span>`;
      }
      statRows.forEach((R, i) => {
        const row = it.rows[i];
        R.el.style.display = row ? "" : "none";
        if (!row) return;
        R.lab.textContent = phone && row.k === "Lock after use" ? "Lock" : row.k;
        const isBar = row.n != null;
        R.bar.style.display = isBar ? "" : "none";
        if (isBar) {
          R.unit = row.unit || "";
          R.text = row.text || null;
          if (prevKind === "gun") R.num.to(row.n, 400, "outCubic"); else R.num.set(row.n);
          R.fill.to(row.n / row.max, 400, "outCubic");
          const bv = base && base.rows[i].n;
          if (base) { R.tick.to(bv / row.max, prevKind === "gun" ? 400 : 0, "outCubic"); R.tickA.to(1, 120); } else R.tickA.to(0, 120);
          const dlt = base ? row.n - bv : 0;
          R.d.textContent = !base ? "" : dlt === 0 ? "=" : `${dlt > 0 ? "▲" : "▼"} ${K.fmt(Math.abs(dlt))}`;
          R.dA.set(0); if (base) R.dA.to(1, 150, "outCubic", 120);
        } else { R.text = row.text; R.tickA.set(0); R.dA.set(0); R.d.textContent = ""; }
      });
    }
    function paintHeader(it) {
      nameEl.textContent = it.name;
      const k = P.kills[it.id];
      if (metaEl) {
        metaEl.innerHTML = it.soon ? `<span>Coming soon</span>` : (it.rar ? `${dot(RAR[it.rar])}<span>${it.rar}</span><span class="t3">·</span>` : "") + `<span>${it.cls}</span>` +
          (it.ability ? `<span class="t3">·</span><span>Owned from level 1</span>` : owns(it) ? `<span class="t3">·</span><span>${K.fmt(k || 0)} kills</span>` : "");
      }
      if (chipEl) {
        chipEl.innerHTML = it.soon ? `<span class="lm-chip">Soon</span>` : inLoadout(it) ? `<span class="lm-chip" style="color:${C.t1}"><span class="dot" style="background:${C.accent}"></span>In your loadout</span>`
          : owns(it) ? `<span class="lm-chip">Owned</span>` : `<span class="lm-chip">${UI.icon("lock", 14, C.t2, 2.4)}Locked</span>`;
      }
    }
    function setPicture(src, locked, soon) {
      if (src !== frontSrc) {
        if (frontSrc) pics[frontSrc].a.to(0, 150, "outCubic");
        const p = pic(src); p.a.set(0); p.a.to(soon ? 0.3 : 1, 150, "outCubic"); frontSrc = src;
      } else pics[src].a.to(soon ? 0.3 : 1, 150, "outCubic");
      dim.to(locked ? 1 : 0, 150); lockA.to(locked ? 1 : 0, 120, "outQuad");
    }
    function paintActions(it) {
      const loading = opt.loading;
      [bPrev, bGem, bBuy].forEach((b) => (b.el.style.display = "none"));
      stateEl.style.color = C.t2;
      let line = "";
      if (it.soon) line = "More abilities are on the way";
      else if (it.ability) line = inLoadout(it) ? "In your loadout · change it when you join a match" : "Owned · pick it when you join a match";
      else if (owns(it)) {
        line = inLoadout(it) ? (phone ? "In your loadout" : "In your loadout · change it when you join a match") : (phone ? "Owned" : "Owned · pick it when you join a match");
        bPrev.el.style.display = "";
      } else {
        bPrev.el.style.display = ""; bGem.el.style.display = ""; bBuy.el.style.display = "";
        const short = it.price - P.coins;
        if (buy === "armed") { bBuy.kind("primary"); bBuy.label(`Confirm · ${coinIn(it.price)}`); line = "Press again to buy"; }
        else if (buy === "buying") { bBuy.kind("disabled"); bBuy.label("Buying…"); bBuy.el.insertBefore(spinEl, bBuy.el.firstChild); line = "Buying…"; }
        else if (short > 0) { bBuy.kind("secondary"); bBuy.label(`Buy ${coinIn(it.price)}`); line = phone ? `Need ${K.fmt(short)} more` : `You need ${K.fmt(short)} more coins`; stateEl.style.color = C.danger; }
        else { bBuy.kind("primary"); bBuy.label(`Buy ${coinIn(it.price)}`); line = phone ? "" : "Buy it once, keep it for good"; }
      }
      if (view === 1 && SKINS[it.id] && !it.ability) {
        const s = shownSkin && SKINS[it.id].find((x) => x.id === shownSkin);
        const own = s && (s.id === "Default" || P.ownedSkins.has(s.id));
        if (s && !own) line = `${s.name} · ${s.src ? "drops from " + s.src : "not owned"}`.replace("drops from the Koi bundle", "comes with the Koi bundle");
        else if (owns(it) && SKINS[it.id].length) line = `Wearing ${SKINS[it.id].find((x) => x.id === wornOf(it.id)).name}` + (phone ? "" : " · press a skin you own to wear it");
        else if (!owns(it) && SKINS[it.id].length) line = `Buy the ${it.name} to wear its skins`;
        stateEl.style.color = C.t2;
      }
      if (view === 2 && PASSIVES[it.id]) {
        line = owns(it) ? `${pasCount(it.id)} of 2 on · they unlock with kills` : `Buy the ${it.name} to unlock its passives`;
        stateEl.style.color = C.t2;
      }
      if (loading) line = "Loading your profile…";
      stateEl.textContent = line;
    }
    function paintTabs(it) {
      const hasViews = !it.ability;
      tabsWrap.style.display = hasViews ? "" : "none"; vline.style.display = hasViews ? "" : "none";
      vt.items[1].textContent = `Skins ${(SKINS[it.id] || []).length}`;
      vt.items[2].textContent = `Passives ${owns(it) ? pasCount(it.id) + "/2" : ""}`.trim();
      if (!hasViews && view !== 0) { setView(0, 0, true); }
    }
    function showViewContent(it) {
      Object.values(grids).forEach((g) => (g.g.style.display = "none"));
      Object.values(prowsBy).forEach((g) => (g.g.style.display = "none"));
      soonEl.style.display = it.soon ? "" : "none"; views[0].style.display = it.soon ? "none" : "";
      if (it.soon) soonEl.textContent = "This slot opens when new abilities arrive. More abilities are on the way.";
      if (it.ability) return;
      const g = grid(it.id); g.g.style.display = "";
      Object.values(g.cards).forEach((c) => { const w = c.s.id === wornOf(it.id); c.c.select(w); c.chkA.set(w && owns(it) ? 1 : 0); c.c.hover(false); });
      const p = prows(it.id); p.g.style.display = "";
    }
    function select(id, { dir = 1, quiet = false } = {}) {
      const it = BY[id], prev = cur;
      if (prev && rows[prev.id]) rows[prev.id].card.select(false);
      cur = it; buy = "idle"; shownSkin = null;
      rows[id].card.select(true); rows[id].card.hover(false);
      if (P.fresh.has(id)) { P.fresh.delete(id); rows[id].freshA.to(0, 120, "outQuad"); freshTab(); } // MarkSeen
      paintHeader(it); paintTabs(it);
      const worn = it.ability || it.soon ? null : SKINS[it.id].find((s) => s.id === wornOf(it.id));
      setPicture(worn ? worn.img : it.img, !owns(it) && !it.soon && !it.ability, it.soon);
      paintStats(it, prev && prev.kind);
      showViewContent(it);
      paintActions(it);
      if (spin) spin.style.display = it.ability || it.soon ? "none" : "flex";
      // details content cross-fade (K3, 150 ms)
      if (!quiet || prev) { vA[view].set(0); vX[view].set(8 * dir); vA[view].to(1, 150, "outCubic"); vX[view].to(0, 150, "outCubic"); }
    }
    function setView(i, dir = 1, instant = false) {
      if (i === view) return;
      const old = view; view = i;
      if (old === 1 && shownSkin && cur && SKINS[cur.id]) { shownSkin = null; const w = SKINS[cur.id].find((x) => x.id === wornOf(cur.id)); if (w) setPicture(w.img, !owns(cur), false);
        const g = grids[cur.id]; if (g) Object.values(g.cards).forEach((o) => o.c.hover(false)); }
      vA[old].to(0, instant ? 0 : 100, "inCubic"); vX[old].to(-12 * dir, 100, "inCubic");
      vA[i].set(0); vX[i].set(12 * dir); vA[i].to(1, instant ? 0 : 150, "outCubic", instant ? 0 : 60); vX[i].to(0, 150, "outCubic", 60);
      if (instant && vt.index !== i) vt.set(i);
      if (cur) paintActions(cur);
    }
    function showView(i, dir) { setView(i, dir); }
    // NEW dot on the slot tab
    const tabDots = sh.tabs.items.map((tEl, i) => {
      const d = h("span", "wp-dot", tEl); d.style.cssText += `background:${C.accent};margin-left:8px;`;
      const a = val(ITEMS.some((it) => it.slot === i && P.fresh.has(it.id)) ? 1 : 0);
      onRender(() => (d.style.opacity = a.v));
      return a;
    });
    function freshTab() { tabDots.forEach((a, i) => { if (!ITEMS.some((it) => it.slot === i && P.fresh.has(it.id))) a.to(0, 120, "outQuad"); }); }

    // ===== actions the demo drives =====
    const W = {
      lobby, sh, toast, rows, bPrev, bGem, bBuy, vt, stage, patch, P, statRows,
      row: (id) => rows[id].card.el,
      tabEl: (i) => sh.tabs.items[i],
      viewTab: (i) => vt.items[i],
      skinEl: (gid, sid) => grid(gid).cards[sid].c.el,
      passiveSwitch: (gid, i) => prows(gid).rows[i].sw || prows(gid).rows[i].el,
      searchEl: () => search,
      get cur() { return cur; }, get view() { return view; },
      open() { sh.open(lobby); },
      close() { sh.close(lobby); },
      tab(i) { sh.tabs.set(i); },
      select(id) { rows[id].card.press(); select(id); },
      hoverRow(id, on = true) { if (cur && cur.id === id) return; rows[id].card.hover(on); },
      view(i) { vt.set(i); },
      // skins: a press on a skin you own wears it; a locked one shows on the gun with where it comes from
      skin(sid) {
        const it = cur, g = grid(it.id), c = g.cards[sid]; c.c.press();
        shownSkin = sid;
        setPicture(c.s.img, !owns(it) || !c.own, false);
        if (!owns(it)) { toast.show(`Buy the ${it.name} first to wear its skins`, { kind: "error" }); }
        else if (c.own) {
          Object.values(g.cards).forEach((o) => { o.c.select(o === c); o.chkA.to(o === c ? 1 : 0, 120, "outQuad"); });
          P.worn[it.id] = sid; shownSkin = null;
          toast.show(sid === "Default" ? `Default look on the ${it.name}` : `${c.s.name} on the ${it.name}`);
        } else {
          Object.values(g.cards).forEach((o) => o.c.hover(o === c));
          toast.show(c.s.src === "the Koi bundle" ? "Comes with the Koi bundle" : `Drops from ${c.s.src}`, { icon: "crate" });
        }
        paintActions(it);
      },
      passive(i) {
        const it = cur, p = prows(it.id).rows[i];
        const on = (P.pasOn[it.id] = P.pasOn[it.id] || []);
        if (!p.unlocked) { toast.show(`${p.name} unlocks at ${UNLOCKS[i]} kills with this gun`, { icon: "lock" }); return; }
        if (on.includes(p.pid)) { on.splice(on.indexOf(p.pid), 1); p.on.to(0, 120, "outQuad"); toast.show(`${p.name} off`); }
        else if (on.length >= 2) { const x = val(0); const el = p.el; onRender(() => (el.style.translate = `${x.v}px 0`)); x.play((q) => 6 * Math.sin(q * Math.PI * 6) * (1 - q), 240); toast.show("Two passives at a time: turn one off first", { kind: "error" }); return; }
        else { on.push(p.pid); p.on.to(1, 120, "outQuad"); toast.show(`${p.name} on · ${p.detail}`); }
        paintTabs(it); paintActions(it);
      },
      buy(opts = {}) {
        const it = cur; bBuy.press();
        if (buy === "idle") {
          if (it.price > P.coins) { deny(); toast.show(`Not enough coins · you need ${K.fmt(it.price - P.coins)} more`, { kind: "error" }); return; }
          buy = "armed"; paintActions(it); const my = ++armT;
          K.after(3000, () => { if (buy === "armed" && armT === my) { buy = "idle"; paintActions(it); } });
        } else if (buy === "armed") {
          buy = "buying"; paintActions(it);
          K.after(opts.ms || 700, () => {
            if (opts.refuse) { buy = "idle"; paintActions(it); toast.show(opts.refuse, { kind: "error" }); return; }
            buy = "idle"; P.owned.add(it.id); P.coins -= it.price; sh.cur.setCoins(P.coins); patch.set(P.coins);
            paintRow(rows[it.id]); if (!query) layoutRows(rowOrder(tab)); rows[it.id].card.select(true); paintHeader(it); paintTabs(it); setPicture(it.img, false, false); paintActions(it); showViewContent(it);
            toast.show(`${it.name} unlocked · pick it at match join`, { hold: 2800 });
          });
        }
      },
      gem() { bGem.press(); toast.show("Gems - coming soon", { icon: "sparkle" }); },
      typeSearch(q) { setQuery(q); },
      clearSearch() { setQuery("", false); if (search) search.querySelector(".ph").textContent = "Search all weapons"; },
      // try-out room: today's GunPreviewScreen, unchanged (the live capture of 2026-10-15)
      preview() {
        bPrev.press();
        K.after(120, () => { room.a.to(1, 220, "outCubic"); });
      },
      roomBack() { room.a.to(0, 180, "inCubic"); },
      pad(on = true) { sh.hint.set(on ? PAD : KEYS, on); },
      focus: null,
    };
    // the room overlay
    const roomEl = h("div", "wp-room", S.stage); const ri = h("img", "", roomEl); ri.src = art("tryout_room.jpg");
    const room = { a: val(0) }; onRender(() => { roomEl.style.opacity = room.a.v; roomEl.style.visibility = room.a.v < 0.01 ? "hidden" : "visible"; });
    W.roomBackEl = [235, 1012];

    // a floating focus ring (gamepad / keyboard focus, K6)
    const fr = h("div", "wp-focus", S.stage); const fx = val(0), fy = val(0), fw = val(0), fh = val(0), fa = val(0); let frR = 12;
    onRender(() => { K.box(fr, fx.v - 5, fy.v - 5, fw.v + 10, fh.v + 10); fr.style.opacity = fa.v; fr.style.borderRadius = frR + 4 + "px"; });
    W.focusRow = (id) => { fa.to(0, 120, "outQuad"); Object.values(rows).forEach((r) => r.card.hover(false)); if (!cur || cur.id !== id) W.select(id); else rows[id].card.select(true); };
    W.focus = (el, r = 12) => {
      if (!el) { fa.to(0, 120, "outQuad"); return; }
      const b = rectOf(typeof el === "function" ? el() : el); frR = r;
      if (fa.b < 0.5) { fx.set(b.x); fy.set(b.y); fw.set(b.w); fh.set(b.h); } else { fx.to(b.x, 120, "outQuad"); fy.to(b.y, 120, "outQuad"); fw.to(b.w, 120, "outQuad"); fh.to(b.h, 120, "outQuad"); }
      fa.to(1, 120, "outQuad");
    };

    // build every skin grid and passive list now, so their pictures are loaded before frame 0
    Object.keys(SKINS).forEach((id) => { grid(id).g.style.display = "none"; });
    Object.keys(PASSIVES).forEach((id) => { prows(id).g.style.display = "none"; });
    // first paint + open stagger groups
    showTab(opt.tab || 0, 1);
    if (opt.select) select(opt.select, { quiet: true });
    sh.stagger(listP); sh.stagger(detP);
    return W;
  }

  // ======================================================================================================
  // weapons_tour: the main video (lobby → Loadout → walkthrough → Back → lobby)
  K.demo("weapons_tour", 52, (S) => {
    const W = screen(S, profile());
    S.tag(1.4, "Mouse + keyboard", 47.8);
    S.cursor.show(0.2, 900, 700);
    S.tap(1.1, W.lobby.hotbar.Loadout, () => W.open());
    S.caption(1.4, "Weapons: one page, no Equip button", "Slot tabs on top · this slot's weapons on the left · the one you pick on the right", 3.4);
    // the parts
    S.hover(3.4, () => W.row("InkAK"));
    S.caption(5.0, "Every row says where it stands", "In loadout · Owned · 🔒 price", 2.8);
    S.hover(5.6, () => W.row("InkBurstRifle"), () => W.hoverRow("InkBurstRifle"));
    K.at(6.6, () => W.hoverRow("InkBurstRifle", false));
    S.caption(8.0, "You pick your loadout when you join a match", "This screen shows what's in it (●) but never changes it · example balance: 2,600 coins", 3.2);
    S.cursor.move(8.0, [330, 920], 600);
    // pick an owned gun
    S.hover(11.0, () => W.row("InkShotgun"), () => W.hoverRow("InkShotgun"));
    S.tap(11.6, () => W.row("InkShotgun"), () => W.select("InkShotgun"));
    S.caption(11.9, "Compared with what's in your loadout", "Bars + numbers vs your Ink AK; the lime tick is the AK", 3.2);
    S.hover(14.2, () => W.row("InkBurstRifle"), () => W.hoverRow("InkBurstRifle"));
    S.tap(14.8, () => W.row("InkBurstRifle"), () => W.select("InkBurstRifle"));
    S.caption(15.1, "Locked guns show the price, and the same compare", "Ink Burst Rifle: range ▲ 13, DPS ▼ 67", 2.8);
    // slots by key
    S.key(17.6, ["E"], "Next slot"); K.at(17.6, () => W.tab(1));
    S.key(18.8, ["E"], "Next slot"); K.at(18.8, () => W.tab(2));
    S.caption(18.0, "Q / E (LB / RB) switch slots", "Utility: the Grenade is in your loadout, the RPG is locked", 2.8);
    S.tap(21.0, () => W.tabEl(0), () => W.tab(0));
    // skins
    S.tap(22.4, () => W.viewTab(1), () => W.view(1));
    S.caption(22.7, "Skins: press one you own to wear it", "Kept per gun · no Equip button", 3.0);
    S.tap(24.2, () => W.skinEl("InkAK", "InkAK_RicePaper"), () => W.skin("InkAK_RicePaper"));
    S.tap(26.4, () => W.skinEl("InkAK", "InkAK_KoiPond"), () => W.skin("InkAK_KoiPond"));
    S.caption(26.7, "A locked skin says where it comes from", "Koi Pond · drops from the Koi Crate", 2.6);
    // passives
    S.tap(29.0, () => W.viewTab(2), () => W.view(2));
    S.caption(29.3, "Passives: what they do, when they unlock", "Two on at a time · unlocked at 10 / 50 / 150 kills", 2.8);
    S.hover(30.6, () => W.passiveSwitch("InkAK", 1));
    // buy
    S.tap(32.4, () => W.viewTab(0), () => W.view(0));
    S.tap(33.4, () => W.row("InkBurstRifle"), () => W.select("InkBurstRifle"));
    S.hover(34.3, () => W.bBuy.el, () => W.bBuy.hover(true));
    S.tap(34.8, () => W.bBuy.el, () => W.buy());
    S.caption(35.0, "Buy: two presses", "The first turns it into Confirm for 3 s", 2.4);
    S.tap(36.2, () => W.bBuy.el, () => W.buy());
    K.at(37.4, () => W.bBuy.hover(false));
    S.caption(37.4, "Bought: it's yours to pick when you join a match", "Coins count down · the row turns Owned", 2.6);
    // can't afford
    S.tap(40.0, () => W.row("InkSniper"), () => W.select("InkSniper"));
    S.caption(40.3, "Short of coins? It says so before you press", "Pressing anyway just shakes and tells you how many you need", 3.0);
    S.tap(41.8, () => W.bBuy.el, () => W.buy());
    S.tap(43.2, () => W.bGem.el, () => W.gem());
    // preview
    S.tap(45.0, () => W.row("InkShotgun"), () => W.select("InkShotgun"));
    S.tap(45.9, () => W.bPrev.el, () => W.preview());
    S.caption(46.2, "PREVIEW opens today's try-out room", "Unchanged; its Back returns here as you left it", 1.5);
    S.tap(48.0, W.roomBackEl, () => W.roomBack());
    // back to the lobby
    S.tap(49.6, () => W.sh.back.el, () => { W.sh.back.press(); W.close(); });
    S.cursor.move(50.4, [900, 720], 500);
    S.cursor.hide(51.2);
  });

  // weapons_states: the rest of the states (abilities, utility, search, passives, refusals)
  K.demo("weapons_states", 40, (S) => {
    const W = screen(S, profile());
    S.tag(0.2, "States");
    K.at(0.1, () => { W.lobby.set(1); W.sh.set(true); });
    S.cursor.show(0.3, 1100, 640);
    // abilities
    S.tap(1.0, () => W.tabEl(3), () => W.tab(3));
    S.caption(1.2, "Abilities: owned from level 1, nothing to buy", "Ability 1 = your Special; slots 2 and 3 say Soon", 3.0);
    S.tap(3.0, () => W.row("InkTempest"), () => W.select("InkTempest"));
    S.tap(4.6, () => W.row("Soon2"), () => W.select("Soon2"));
    // utility
    S.tap(6.4, () => W.tabEl(2), () => W.tab(2));
    S.tap(7.4, () => W.row("InkRPG"), () => W.select("InkRPG"));
    S.caption(7.7, "Different kinds don't compare", "The RPG is a launcher; your Grenade is a throwable · 900 short", 3.0);
    S.tap(10.0, () => W.row("InkGrenade"), () => W.select("InkGrenade"));
    S.tap(11.0, () => W.viewTab(1), () => W.view(1));
    S.caption(11.2, "No skins yet: one plain line", "", 1.8);
    S.tap(12.6, () => W.viewTab(0), () => W.view(0));
    // search
    S.tap(13.8, () => W.tabEl(0), () => W.tab(0));
    S.key(14.6, ["/"], "Search"); K.at(14.6, () => W.typeSearch(""));
    K.at(15.0, () => W.typeSearch("r")); K.at(15.15, () => W.typeSearch("rp")); K.at(15.3, () => W.typeSearch("rpg"));
    S.caption(15.0, "Search looks in every slot", "A hit from another slot names its slot; picking it switches the tab", 2.8);
    K.at(17.4, () => W.typeSearch("rpgx"));
    K.at(17.8, () => W.typeSearch("zzz"));
    S.caption(17.8, "Nothing found: one line + Clear search", "", 2.0);
    S.key(19.8, ["Backspace"], "Clear"); K.at(19.8, () => W.clearSearch());
    // passives: a third
    S.tap(21.0, () => W.tabEl(1), () => W.tab(1));
    S.tap(22.0, () => W.viewTab(2), () => W.view(2));
    S.caption(22.2, "Two passives at a time", "Ink Pistol: 163 kills, all three unlocked, two on", 2.8);
    S.tap(24.2, () => W.passiveSwitch("InkPistol", 2), () => W.passive(2));
    S.tap(26.0, () => W.passiveSwitch("InkPistol", 0), () => W.passive(0));
    S.tap(27.4, () => W.passiveSwitch("InkPistol", 2), () => W.passive(2));
    // skins of a locked gun + a server refusal
    S.tap(29.4, () => W.tabEl(0), () => W.tab(0));
    S.tap(30.4, () => W.row("InkBurstRifle"), () => W.select("InkBurstRifle"));
    S.tap(31.4, () => W.viewTab(1), () => W.view(1));
    S.tap(32.4, () => W.skinEl("InkBurstRifle", "InkBurstRifle_Overclock"), () => W.skin("InkBurstRifle_Overclock"));
    S.caption(32.6, "Skins of a gun you don't own", "You can look; wearing waits until you buy it", 2.4);
    S.tap(34.6, () => W.viewTab(0), () => W.view(0));
    S.tap(35.6, () => W.bBuy.el, () => W.buy());
    S.tap(36.6, () => W.bBuy.el, () => W.buy({ refuse: "The price changed - try again", ms: 900 }));
    S.caption(37.0, "A server refusal: its reason, nothing else changes", "Today's texts (PurchaseResult)", 2.6);
  });

  // weapons_gamepad: console focus graph
  K.demo("weapons_gamepad", 26, (S) => {
    const W = screen(S, profile());
    S.tag(0.2, "Gamepad");
    K.at(0.05, () => { W.lobby.set(1); W.sh.set(true); W.pad(true); });
    S.caption(0.4, "Gamepad: focus starts on your loadout's gun", "D-pad moves the lime ring · LB / RB slots · B steps back", 3.0);
    const fr = (t, el, r) => K.at(t, () => W.focus(el, r));
    
    S.key(1.6, ["↓"], "", true); K.at(1.6, () => W.focusRow("InkShotgun"));
    S.key(2.8, ["↓"], "", true); K.at(2.8, () => W.focusRow("InkBurstRifle"));
    S.key(4.2, ["→"], "", true); K.at(4.2, () => { W.rows.InkBurstRifle.card.select(false); W.rows.InkBurstRifle.card.hover(true); W.focus(W.viewTab(0), 8); });
    S.key(5.4, ["↓"], "", true); fr(5.4, () => W.bPrev.el, 10);
    S.key(6.4, ["→"], "", true); fr(6.4, () => W.bGem.el, 10);
    S.key(7.4, ["→"], "", true); fr(7.4, () => W.bBuy.el, 10);
    S.caption(5.6, "Into the details: views, then the buttons", "A presses · X = Preview from anywhere", 2.8);
    S.key(8.6, ["A"], "Buy", true); K.at(8.6, () => W.buy());
    S.key(9.6, ["A"], "Confirm", true); K.at(9.6, () => W.buy());
    S.key(11.4, ["B"], "Back", true); K.at(11.4, () => W.focusRow("InkBurstRifle"));
    S.caption(11.6, "B goes back a step: details → the list", "", 2.0);
    S.key(13.0, ["↑"], "", true); K.at(13.0, () => W.focusRow("InkShotgun"));
    S.key(14.0, ["↑"], "", true); K.at(14.0, () => W.focusRow("InkAK"));
    S.key(15.2, ["Y"], "Skins", true); K.at(15.2, () => W.view(1));
    S.key(16.2, ["→"], "", true); K.at(16.2, () => { W.rows.InkAK.card.select(false); W.rows.InkAK.card.hover(true); W.focus(W.viewTab(1), 8); });
    S.key(17.2, ["↓"], "", true); fr(17.2, () => W.skinEl("InkAK", "Default"), 12);
    S.key(18.0, ["→"], "", true); fr(18.0, () => W.skinEl("InkAK", "InkAK_RicePaper"), 12);
    S.key(18.8, ["→"], "", true); fr(18.8, () => W.skinEl("InkAK", "InkAK_Chalk"), 12);
    S.key(19.8, ["A"], "Wear", true); K.at(19.8, () => W.skin("InkAK_Chalk"));
    S.caption(18.0, "Skins by pad: move, then A to wear", "Moving only looks; A wears", 2.8);
    S.key(22.0, ["RB"], "Slot", true); K.at(22.0, () => { W.view(0); W.tab(1); W.focusRow("InkPistol"); });
    S.key(23.4, ["B"], "Back", true); K.at(23.4, () => { W.focus(null); W.close(); });
  });

  // stills
  K.demo("weapons_padstill", 3, (S) => {
    const W = screen(S, profile(), { select: "InkAK" });
    K.at(0.05, () => { W.lobby.set(1); W.sh.set(true); W.pad(true); W.view(1); });
    K.at(0.5, () => { W.rows.InkAK.card.select(false); W.rows.InkAK.card.hover(true); W.focus(W.skinEl("InkAK", "InkAK_RicePaper"), 12); });
  });
  K.demo("weapons_phone", 2, (S) => {
    const W = screen(S, profile(), { select: "InkSniper" });
    K.at(0.05, () => { W.lobby.set(1); W.sh.set(true); });
  });
  K.demo("weapons_phone_skins", 2, (S) => {
    const W = screen(S, profile(), { select: "InkAK" });
    K.at(0.05, () => { W.lobby.set(1); W.sh.set(true); W.view(1); });
  });
})();
