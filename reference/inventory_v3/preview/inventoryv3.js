// INVENTORY preview UI (roblox-ui-motion-plan). IV.build(parent, { mode, W, H, tab, sel, closed, figma })
// draws the user's Figma frame "Teleporting" 2214:1093 (Splatoon UI › NewInkShot 2214:918): its art as exported pictures
// (art/*.png, one export per layer), live Luckiest Guy / Builder Sans text, and a stand-in for the player's R6 avatar
// centre stage (a ViewportFrame in Roblox). Board layouts (pc / console / ultrawide / tablet) are the frame position for
// position; the phone re-flows the same groups (PLAN.md §6). Every motion of PLAN.md §5 is a method on the returned ui
// that schedules itself with K.at. No ink splats (the user's 11-17 rule on the sibling WEAPONS screen): IV.INK stays off.
(() => {
  const IV = (window.IV = {});
  const ART = "art/";
  const C = (IV.C = { white: "#ffffff", navy: "#080b4a", owned: "#2b3352", locked: "#8d909c", nums: "#dcdde2", teal: "#058a62",
    gold: "#c58c3c", badge: "#3cfd68", tabShadow: "#1b0b16", title: "#2a0c1a" });
  // the user's outline variants (Selected Outline (RaritiesBackground)): Common / Uncommon / Rare / Epic / Legendary
  const RAR = (IV.RAR = { common: "#4d4d4d", uncommon: "#44be5a", rare: "#4467be", epic: "#7844be", legendary: "#c58c3c" });
  // ---------- switches (Roblox: attributes on InventoryTabsMotion) ----------
  IV.INK = { on: false };              // InkFx: no ink on this screen (D3; the 11-17 removal on WEAPONS)
  IV.RARITY_OUTLINE = { on: false };   // OutlineByRarity: false = the gold Legendary look marks the selection (your frame)
  IV.STAGE = { on: true };             // AvatarStage: the player's avatar does the emote / wears the effect or tag
  IV.HITS = { on: false };             // draw the invisible touch hit frames (scaling demo only)
  IV.SELPOP = { on: true };            // SelectPop: hovering a card pops your outline over it (your 11-11 Pages pick)
  IV.SHINE = { on: true };             // CardShine: Legendary cards shine every 2 s (live since 11-08); NEW cards once
  IV.COUNTS = { on: true };            // CountOnAll: the green count splat on crates, boosts, skins and titles (your 11-11 ask)

  // ---------- data (code_map/CODE_MAP.md; names on EMOTES / EFFECTS are placeholders until those systems exist) ----------
  // art: sil = a silhouette mask (recoloured), pic = a picture, fx = an effect icon, tag = a name-tag plate
  const I = (IV.ITEMS = {
    // EMOTES — your frame's state. DEFAULT DANCE = the live "Dance" (EmoteConfig: Wave · Cheer · Dance · Point · Laugh · Salute,
    // everyone's, match-only). RATDANCE / 6-7 stand in for new emotes; owning / locking / equipping emotes is a new system (D15)
    default: { name: "DANCE", desc: "the classic",   // D20 (★ applied 11-17): your DEFAULT DANCE = the live "Dance"
      kind: "emote", art: { sil: "sil_default", rest: [25.6, 22.3, 100.8, 116], sel: [40.4, 36.5, 127.5, 146.8] }, owned: true, rar: "common", dance: "default" },
    ratdance: { name: "RATDANCE", desc: "Comes from the Koi Crate", kind: "emote", art: { sil: "sil_ratdance", rest: [20.3, 1.1, 120.8, 148.7] }, owned: false, rar: "rare", dance: "rat" },
    sixseven: { name: "6-7", desc: "A Missions reward", kind: "emote", art: { sil: "sil_67", rest: [50.8, 84.3, 53.6, 64.8], nums: true }, owned: false, rar: "uncommon", dance: "67" },
    // EFFECTS — nothing to own exists yet (D15): GOO BURST = today's death burst (everyone's); CONFETTI / GRAVESTONE stand in for new ones
    gooburst: { name: "GOO BURST", desc: "Your splats burst into ink", kind: "effect", art: { fx: "goo", color: "#9be22d" }, owned: true, rar: "common" },
    confetti: { name: "CONFETTI", desc: "Comes from the Neon Arcade Crate", kind: "effect", art: { fx: "confetti" }, owned: false, rar: "rare" },
    gravestone: { name: "GRAVESTONE", desc: "A Missions reward", kind: "effect", art: { fx: "grave" }, owned: false, rar: "epic" },
    // NAME TAG = your titles (TitleConfig; best rarity first; a title restyles YOUR NAME, so the card shows "Liam"). Locked = only titles
    // with an in-game source (D8): Tidal Wave is the Missions tier-16 reward (Fresh Ink is tier 10)
    t_toxicooze: { name: "TOXIC OOZE", desc: "Your name in dripping acid", kind: "tag", art: { tag: "LIAM", font: "LuckiestGuy", c0: "#d7ff3a", c1: "#3ccf2e", stroke: "#123d0c" }, owned: true, rar: "epic", count: 1 },
    t_frostglint: { name: "FROST GLINT", desc: "Your name in frost, with a shine", kind: "tag", art: { tag: "Liam", font: "MontserratX", c0: "#ffffff", c1: "#59e4ff", stroke: "#0b3a5a" }, owned: true, rar: "rare", count: 1 },
    t_freshink: { name: "FRESH INK", desc: "Your name, outlined in your team's ink", kind: "tag", art: { tag: "Liam", font: "FredokaOne", c0: "#ffffff", c1: "#ffffff", stroke: "#45b51f" }, owned: true, rar: "common", count: 1 },
    t_tidalwave: { name: "TIDAL WAVE", desc: "A Missions reward (tier 16)", kind: "tag", art: { tag: "Liam", font: "FredokaOne", c0: "#bff3ff", c1: "#2aa8ff", stroke: "#0b1e4a" }, owned: false, rar: "epic", count: 1 },
    // CRATES — CrateConfig in the live order (Value high → low), then the consumables (ConsumableConfig, all Rare); odds = per tier
    // [rarity, %, skins in the tier, skins you own] (CrateConfig.finalOdds; CONTENTS, the 11-12 audit D5)
    cosmic: { name: "COSMIC VAULT CRATE", desc: "12 weapon skins inside", kind: "crate", art: { pic: "item_cosmic.png" }, owned: true, count: 12, rar: "epic",
      odds: [["legendary", 6, 2, 0], ["epic", 11, 1, 0], ["rare", 18, 2, 1], ["uncommon", 30, 3, 1], ["common", 35, 4, 2]] },
    koi: { name: "KOI CRATE", desc: "12 weapon skins inside", kind: "crate", art: { pic: "crate_koi.png" }, owned: true, count: 7, rar: "legendary",
      odds: [["legendary", 6, 2, 1], ["epic", 11, 1, 0], ["rare", 18, 2, 1], ["uncommon", 30, 3, 2], ["common", 35, 4, 3]] },
    neon: { name: "NEON ARCADE CRATE", desc: "12 weapon skins inside", kind: "crate", art: { pic: "item_neon.png" }, owned: true, count: 3, rar: "uncommon",
      odds: [["legendary", 4, 2, 0], ["epic", 8, 1, 0], ["rare", 15, 2, 0], ["uncommon", 28, 3, 1], ["common", 45, 4, 2]] },
    street: { name: "STREET PAINT CRATE", desc: "12 weapon skins inside", kind: "crate", art: { pic: "item_street.png" }, owned: true, count: 1, rar: "common",
      odds: [["legendary", 2, 2, 0], ["epic", 6, 1, 0], ["rare", 13, 2, 0], ["uncommon", 27, 3, 1], ["common", 52, 4, 3]] },
    xpboost: { name: "2× XP BOOST", desc: "Double XP for 30 minutes", kind: "boost", art: { pic: "item_xp.png" }, owned: true, count: 2, rar: "rare", toast: "2× XP · 30 MIN" },
    coinboost: { name: "2× COIN BOOST", desc: "Double coins for 30 minutes", kind: "boost", art: { pic: "item_coin.png" }, owned: true, count: 5, rar: "rare", toast: "2× COINS · 30 MIN" },
    reroll: { name: "QUEST REROLL", desc: "Swap one weekly quest", kind: "boost", art: { pic: "item_reroll.png" }, owned: true, count: 1, rar: "rare", toast: "PICK A QUEST TO SWAP" },
    // SKINS — kept in ALL (your 11-11 pick: everything you own), newest first; EQUIP = RequestWearSkin, UNEQUIP = the Default skin
    s_koipond: { name: "KOI POND", desc: "Ink AK skin · from the Koi Crate", kind: "skin", gun: "InkAK", art: { skin: "skins/InkAK_KoiPond.png" }, owned: true, rar: "legendary", count: 1 },
    s_dragongate: { name: "DRAGON GATE", desc: "Ink Burst Rifle skin · from the Koi Crate", kind: "skin", gun: "InkBurstRifle", art: { skin: "skins/InkBurstRifle_DragonGate.png" }, owned: true, rar: "legendary", count: 1 },
    s_lotus: { name: "LOTUS", desc: "Ink Shotgun skin · from the Koi Crate", kind: "skin", gun: "InkShotgun", art: { skin: "skins/InkShotgun_Lotus.png" }, owned: true, rar: "rare", count: 1 },
  });
  // tab contents (D4–D6): ALL = what you own in the live Pages order (your 11-11 D3: crates, boosts, skins newest first, titles best
  // rarity first) + the new kinds; a category tab = owned first, then locked; each tab opens on its equipped item
  const TABS = (IV.TABS = [
    { key: "all", label: "ALL", items: ["cosmic", "koi", "neon", "street", "xpboost", "coinboost", "reroll", "s_koipond", "s_dragongate", "s_lotus", "t_toxicooze", "t_frostglint", "t_freshink", "default", "gooburst"] },
    { key: "crates", label: "CRATES", items: ["cosmic", "koi", "neon", "street", "xpboost", "coinboost", "reroll"] },
    { key: "effects", label: "EFFECTS", items: ["gooburst", "confetti", "gravestone"] },
    { key: "emotes", label: "EMOTES", items: ["default", "ratdance", "sixseven"] },
    { key: "tags", label: "NAME TAG", items: ["t_toxicooze", "t_frostglint", "t_freshink", "t_tidalwave"] },
  ]);
  const slotOf = (it) => (it.kind === "skin" ? "skin:" + it.gun : it.kind);
  const EQUIP0 = { emote: "default", effect: "gooburst", tag: "t_freshink", "skin:InkAK": "s_koipond" };
  const actionOf = (id, eq) => { const it = I[id]; if (!it.owned) return null;
    if (it.kind === "crate") return "OPEN"; if (it.kind === "boost") return "USE"; return eq[slotOf(it)] === id ? "UNEQUIP" : "EQUIP"; };
  // the usable amounts (InventoryModel.finalAmounts, your 11-04 D8): 1 → x1 · 3 → x1 x3 · 5 → x1 x5 · 7 → x1 x5 x7 · 10+ → x1 x5 x10
  const amountsFor = (n) => { if (!n || n < 2) return []; const a = [1]; if (n >= 5) a.push(5); const m = Math.min(n, 10); if (!a.includes(m)) a.push(m); return a; };
  const RCOL = { common: "#e9e9e9", uncommon: "#01f511", rare: "#0192f5", epic: "#bc01f5", legendary: "#f58f01" };   // card faces (one set game-wide)
  IV.WALLET = { on: true, coins: 143879, gems: 0 };   // the lobby's coin + gem pills, "+" → Shop packs (D23)

  // ---------- board geometry: the frame's boxes, board px (Figma read of 2026-11-17) ----------
  const G = (IV.GEO = {
    title: { cx: 963.9, y: 65.9, fs: 69 }, underline: [664.3, 129.6, 594, 22],
    closeRim: [1786.1, 42.2, 87, 81], closePlate: [1793.2, 49.5, 73, 66], closeX: { cx: 1828.8, y: 65.9, fs: 47.3 },
    tabs: { x: [448.3, 654.7, 860.2, 1065.6, 1272.0], y: 165.1, w: 202.6, h: 47, ly: 179, fs: 30 },
    slot: { x: [55, 227, 399], y0: 372, pitch: 188, w: 160, h: 176 }, selOff: [-40.6, -49.4], selW: 204.5, selH: 222.4,
    clip: [0, 312, 600, 436], track: [584.3, 362.2, 8.6, 367.7],
    info: { div1: [1377.6, 749.3, 482, 18], name: [1389.8, 788.2], nameFs: 56.2, nameMax: 470, desc: [1390.7, 850.4], descFs: 23.2, div2: [1377.6, 891.4, 482, 18] },
    btn: { rim: [1525.4, 937.9, 314, 95], plate: [1537.2, 947.5, 291, 76], label: { cx: 1684.6, y: 970.7, fs: 39.2 } },
    stage: { cx: 985, feet: 1012 },
  });
  // the selected card's shape: the user's loadout outline (2184:44) scaled to 204.5 x 222.4; the picture sits 3.15 px inside
  const OUT = [[0, 11.651], [119.529, 0], [124, 3.087], [119.882, 117.997], [11.167, 117.997], [6.776, 114.81]].map(([x, y]) => [x * 204.5 / 124, y * 222.4 / 117.997]);
  function inset(q, d) { const n = q.length, L = [];
    for (let i = 0; i < n; i++) { const a = q[i], b = q[(i + 1) % n], dx = b[0] - a[0], dy = b[1] - a[1], l = Math.hypot(dx, dy); L.push([[a[0] - dy / l * d, a[1] + dx / l * d], [dx, dy]]); }
    return L.map((_, i) => { const [p, r] = L[(i + n - 1) % n], [q2, s] = L[i]; const t = ((q2[0] - p[0]) * s[1] - (q2[1] - p[1]) * s[0]) / (r[0] * s[1] - r[1] * s[0]); return [p[0] + r[0] * t, p[1] + r[1] * t]; }); }
  const PIC = inset(OUT, 3.15);
  const PIC_CLIP = "polygon(" + PIC.map(([x, y]) => `${x.toFixed(2)}px ${y.toFixed(2)}px`).join(",") + ")";
  const SEL_STRIP = { y: 179.3, slant: 9.35, h: 48 }, REST_STRIP = { y: 146, slant: 2.07, h: 30 };

  // ---------- layouts per device ----------
  function layout(mode, W, H) {
    if (mode === "phone") {
      const P = (s, ax, ay, x, y) => ({ s, tx: x - ax * s, ty: y - ay * s });
      return { phone: true, k: 1, g: { title: P(0.5, 963.9, 65.9, 548, 10), close: P(0.62, 1829.5, 42.2, 1052, 10), tabs: P(0.72, 961.4, 165.1, 560, 74),
        grid: P(0.8, 14.4, 316, 20, 118), stage: P(0.5, 985, 1012, 645, 492), info: P(0.62, 1377.6, 749.3, 772, 150), btn: P(0.7, 1838.8, 1032.5, 1082, 497),
        amts: P(0.7, 1505, 959, 1082, 384), wallet: P(0.55, 18, 948, 790, 296) }, walletRow: true,
        clipH: 478, descFs: 30, nameMax: 470, glyphs: false, touch: true, topbar: { x: 77, y: 15, s: 0.76 } };
    }
    const safe = mode === "console" ? 0.92 : 1;
    const k = Math.min(W / 1920, H / 1080) * safe, ox = (W - 1920 * k) / 2, oy = (H - 1080 * k) / 2;
    const B = { s: k, tx: ox, ty: oy }, g = {};
    ["title", "close", "tabs", "grid", "stage", "info", "btn", "amts", "wallet"].forEach((n) => (g[n] = B));
    return { phone: false, k, ox, oy, g, clipH: G.clip[3], descFs: mode === "tablet" ? 27 : G.info.descFs, nameMax: G.info.nameMax,
      glyphs: mode === "console", touch: mode === "tablet", topbar: { x: 12, y: 10, s: Math.max(0.6, Math.min(1, H / 1080)) } };
  }
  IV.layout = layout;

  // ---------- DOM helpers (as the WEAPONS plan's engine) ----------
  const h = (tag, cls, parent) => K.h(tag, cls, parent);
  const place = (e, x, y, w, ht) => { if (x != null) e.style.left = x + "px"; if (y != null) e.style.top = y + "px"; if (w != null) e.style.width = w + "px"; if (ht != null) e.style.height = ht + "px"; return e; };
  const div = (parent, cls, x, y, w, ht) => place(h("div", cls || "iv-abs", parent), x, y, w, ht);
  const img = (parent, file, x, y, w, ht, cls = "iv-img") => { const e = h("img", cls, parent); e.src = ART + file; return place(e, x, y, w, ht); };
  const ring16 = (w, c) => { const s = []; for (let i = 0; i < 16; i++) { const a = (i / 16) * Math.PI * 2; s.push(`${(Math.cos(a) * w).toFixed(2)}px ${(Math.sin(a) * w).toFixed(2)}px 0 ${c}`); } return s; };
  function txt(parent, s, x, y, fs, color = "#fff", o = {}) {
    const e = div(parent, "iv-txt" + (o.align ? " " + o.align : "") + (o.sans ? " iv-sans" : ""));
    const w = o.w || 1200; e.style.width = w + "px";
    e.style.left = (o.align === "c" ? x - w / 2 : o.align === "r" ? x - w : x) + "px"; e.style.top = y + "px";
    e.style.fontSize = fs + "px"; e.style.color = color; e.textContent = s; e.style.height = fs * 1.05 + "px";
    const sh = []; if (o.outline) sh.push(...ring16(o.outline[0], o.outline[1])); if (o.shadow) sh.push(o.shadow);
    if (sh.length) e.style.textShadow = sh.join(",");
    return e;
  }
  const bump = (q) => Math.sin(Math.PI * K.clamp(q));
  const mctx = document.createElement("canvas").getContext("2d");
  // Roblox: FitLine (a fixed size per label, shrunk to its box): shrink a one-line label to maxW once its font has loaded
  function autoFit(e, maxW, fs, family = "LuckiestGuy") { K.onRender(() => { if (e._fitFor === e.textContent || !document.fonts.check(`${fs}px ${family}`)) return; e._fitFor = e.textContent; mctx.font = `${fs}px ${family}`; const w = mctx.measureText(e.textContent).width; e.style.fontSize = (w > maxW ? fs * maxW / w : fs).toFixed(2) + "px"; }); }
  // one animated thing: alpha, offset, scale, hover / press / pop / shake around its own centre
  function node(el, o = {}) {
    const n = { el, a: K.val(o.a != null ? o.a : 1), dx: K.val(0), dy: K.val(0), s: K.val(o.s != null ? o.s : 1), rot: K.val(0),
      hov: K.val(0), press: K.val(0), pop: K.val(0), shake: K.val(0), popK: o.popK || 0.08, grow: o.grow != null ? o.grow : 0.05, pk: o.pk || 0.06 };
    if (o.origin) el.style.transformOrigin = o.origin;
    K.onRender(() => {
      const sc = n.s.v * (1 + n.grow * n.hov.v - n.pk * n.press.v + n.popK * bump(n.pop.v));
      const sh = 7 * Math.sin(n.shake.v * Math.PI * 6) * (1 - n.shake.v);
      el.style.opacity = n.a.v;
      el.style.transform = `translate(${n.dx.v + sh}px, ${n.dy.v}px) rotate(${n.rot.v}deg) scale(${sc})`;
    });
    n.tap = () => { n.press.to(1, 60, "inQuad"); n.press.to(0, 140, "outBack", 60); };
    n.popIt = (ms = 200) => { n.pop.set(0); n.pop.to(1, ms, "outQuad"); };
    n.deny = () => { n.shake.set(0); n.shake.to(1, 250, "linear"); };
    return n;
  }
  const box = (parent, x, y, w, ht, cls = "iv-abs", o = {}) => { const e = div(parent, cls, x, y, w, ht); e.style.transformOrigin = o.origin || "50% 50%"; return node(e, o); };
  // a label that rolls (two texts in a clip: out up 0.09 Quad In, in from below 0.14 Cubic Out)
  function roller(e) { const v = K.val(1); let next = null;
    K.onRender(() => { const p = v.v; e.style.transform = `translateY(${p < 0.5 ? -18 * p * 2 : 18 * (1 - (p - 0.5) * 2)}px)`; e.style.opacity = p < 0.5 ? 1 - p * 2 : (p - 0.5) * 2; });
    return { roll(s, apply) { if (e.textContent === s && !apply) return; next = s; v.set(0); v.to(0.5, 90, "inQuad"); K.after(90, () => { if (apply) apply(next); else e.textContent = next; }); v.to(1, 140, "outCubic", 90); }, v }; }

  // ---------- the avatar stand-in: an R6 rig, front view (Roblox: the player's character in a ViewportFrame + WorldModel) ----------
  const SKIN = "#b58660", TORSO = "#2c2e3a", LEGS = "#d7d8df";
  function avatar(parent, cx, feet) {
    const root = div(parent, "iv-abs", 0, 0); const st = { dance: null, t0: 0, idleA: K.val(1) };
    const sh = div(root, "iv-shadow", cx - 160, feet - 26, 320, 52);
    const body = div(root, "iv-abs", 0, 0); body.style.transformOrigin = `${cx}px ${feet}px`;
    const legL = div(body, "iv-part", cx - 95, feet - 190, 94, 190), legR = div(body, "iv-part", cx + 1, feet - 190, 94, 190);
    [legL, legR].forEach((e) => (e.style.background = LEGS));
    const torso = div(body, "iv-part", cx - 95, feet - 384, 190, 192); torso.style.background = TORSO;
    const armL = div(body, "iv-part", cx - 191, feet - 384, 94, 190), armR = div(body, "iv-part", cx + 97, feet - 384, 94, 190);
    [armL, armR].forEach((e) => (e.style.background = SKIN));
    armL.style.transformOrigin = "70% 12%"; armR.style.transformOrigin = "30% 12%"; legL.style.transformOrigin = "50% 4%"; legR.style.transformOrigin = "50% 4%";
    const head = div(body, "iv-head", cx - 58, feet - 482, 116, 96); head.style.background = SKIN;
    div(head, "iv-eye", 34, 26); div(head, "iv-eye", 71, 26); div(head, "iv-mouth", 38, 52);
    const tagWrap = box(body, cx - 200, feet - 572, 400, 72, "iv-abs", { a: 0 });
    const tag = div(tagWrap.el, "iv-plate", 0, 0, 400, 72);
    const D = { // angles (deg; 0 = arm hanging; +L = out to the left) and body bob / tilt, per emote, at time u (s)
      idle: (u) => ({ aL: 4 + 2 * Math.sin(u * 2), aR: 4 + 2 * Math.sin(u * 2 + 1), lL: 0, lR: 0, bob: 2 * Math.sin(u * 2), tilt: 0 }),
      default: (u) => { const w = Math.sin(u * Math.PI * 2 * 1.6); return { aL: 95 + 65 * w, aR: 95 - 65 * w, lL: 8 * w, lR: -8 * w, bob: -10 * Math.abs(w), tilt: 3 * w }; },
      rat: (u) => { const w = Math.sin(u * Math.PI * 2 * 2.4); return { aL: -30 + 14 * w, aR: -30 - 14 * w, lL: 14, lR: -14, bob: 22 + 12 * Math.abs(w), tilt: 6 * w }; },
      "67": (u) => { const w = Math.sin(u * Math.PI * 2 * 1.8); return { aL: 70 + 28 * w, aR: 70 - 28 * w, lL: 0, lR: 0, bob: -4 * Math.abs(w), tilt: 0 }; },
    };
    K.onRender((t) => { const u = t - st.t0, f = (st.dance && D[st.dance]) || D.idle, p = f(u);
      armL.style.transform = `rotate(${p.aL}deg)`; armR.style.transform = `rotate(${-p.aR}deg)`;
      legL.style.transform = `rotate(${p.lL}deg)`; legR.style.transform = `rotate(${p.lR}deg)`;
      body.style.transform = `translateY(${p.bob}px) rotate(${p.tilt}deg)`; sh.style.transform = `scaleX(${1 - Math.abs(p.bob) / 200})`; });
    return { root, play(d) { st.dance = d; st.t0 = K.t; },
      tag(it) { if (!it) { tagWrap.a.to(0, 120, "inQuad"); tagWrap.s.to(0.8, 120, "inQuad"); return; }
        tag.textContent = it.art.tag; tag.style.fontSize = it.art.font === "MontserratX" ? "46px" : "52px"; tag.style.fontFamily = it.art.font || "LuckiestGuy"; tag.style.fontWeight = 800;
        tag.style.color = it.art.c1; tag.style.textShadow = ring16(4, it.art.stroke).join(",") + `, 0 -3px 0 ${it.art.c0}`;
        tag.style.background = "transparent"; tagWrap.a.set(0); tagWrap.s.set(0.6); tagWrap.a.to(1, 120, "outQuad"); tagWrap.s.to(1, 240, "outBack"); } };
  }
  IV.avatar = avatar;   // the Figma stage picture (★ D9) is cut from this stand-in
  // an effect preview at the avatar (GOO BURST: the game's death burst; others: placeholders)
  function burst(parent, cx, cy, it) {
    if (!it || it.kind !== "effect") return;
    const a = it.art, e = div(parent, "iv-abs", 0, 0); e.style.zIndex = 3;
    if (a.fx === "goo") {
      const s = div(e, "iv-art", cx - 170, cy - 170, 340, 340); s.style.background = a.color; s.style.webkitMaskImage = s.style.maskImage = `url(${ART}splat1.webp)`;
      const v = K.val(0); v.to(1, 260, "outBack"); v.to(0, 220, "inQuad", 700);
      K.onRender(() => { s.style.transform = `scale(${0.2 + 0.8 * v.v})`; s.style.opacity = Math.min(1, v.v * 1.4); });
    } else if (a.fx === "confetti") {
      const cols = ["#ff4d6d", "#ffd23f", "#2df5c8", "#7cf5ff", "#b06cff"];
      for (let i = 0; i < 26; i++) { const q = div(e, "iv-confetti", cx, cy, 14, 22); q.style.background = cols[i % 5];
        const ang = (i / 26) * Math.PI * 2, sp = 180 + 90 * ((i * 37) % 10) / 10, v = K.val(0); v.to(1, 900, "outCubic");
        K.onRender(() => { const p = v.v; q.style.transform = `translate(${Math.cos(ang) * sp * p}px, ${Math.sin(ang) * sp * p + 160 * p * p}px) rotate(${p * 540 + i * 20}deg)`; q.style.opacity = 1 - Math.max(0, p - 0.7) / 0.3; }); }
    } else if (a.fx === "grave") {
      const g = div(e, "iv-abs", cx - 70, cy - 40, 140, 170); g.style.background = "linear-gradient(#9aa0ae,#6a6c78)"; g.style.borderRadius = "70px 70px 10px 10px";
      txt(g, "RIP", 70, 50, 40, "#3b3d48", { align: "c", w: 140 }); const v = K.val(0); v.to(1, 240, "outBack"); v.to(0, 200, "inQuad", 900);
      K.onRender(() => { g.style.transform = `translateY(${(1 - v.v) * 80}px)`; g.style.opacity = v.v; });
    }
    K.after(1400, () => e.remove());
  }

  // ---------- card art (rest card 160 x 176 or the selected picture 204.5 x 222.4) ----------
  function cardArt(parent, it, sel, color) {
    const a = it.art;
    if (a.sil) { const b = sel ? (a.sel || [3.3 + a.rest[0] * 1.2375, 3.3 + a.rest[1] * 1.227, a.rest[2] * 1.2375, a.rest[3] * 1.227]) : a.rest;
      const e = div(parent, "iv-art", b[0], b[1], b[2], b[3]); e.style.background = color; e.style.webkitMaskImage = e.style.maskImage = `url(${ART}${a.sil}.png)`;
      if (a.nums) { const k = sel ? 1.2375 : 1, oy = sel ? 4.6 : 0; txt(parent, "6", (19.8 + 15.5) * k + (sel ? 3.3 : 0), 1.6 * k + oy, 53.4 * k, C.nums, { align: "c", w: 80 }); txt(parent, "7", (109.6 + 15.5) * k + (sel ? 3.3 : 0), 1.8 * k + oy, 59.9 * k, C.nums, { align: "c", w: 80 }); }
      return e; }
    const W = sel ? 198 : 160, Hh = sel ? 182 : 146, ox = sel ? 3.3 : 0, oy = sel ? 3.3 : 0;
    if (a.pic) return img(parent, a.pic, ox + W * 0.14, oy + Hh * 0.06, W * 0.72, Hh * 0.82, "iv-img iv-pic");
    if (a.skin) return img(parent, a.skin, ox + W * 0.03, oy + Hh * 0.16, W * 0.94, Hh * 0.6, "iv-img iv-pic");
    if (a.fx === "goo") { const e = div(parent, "iv-art", ox + W * 0.16, oy + Hh * 0.08, W * 0.68, W * 0.68); e.style.background = a.color; e.style.webkitMaskImage = e.style.maskImage = `url(${ART}splat1.webp)`; return e; }
    if (a.fx === "confetti") { const cols = ["#ff4d6d", "#ffd23f", "#2df5c8", "#7cf5ff", "#b06cff"]; const g = div(parent, "iv-abs", ox, oy, W, Hh);
      for (let i = 0; i < 14; i++) { const q = div(g, "iv-confetti", W * (0.2 + 0.6 * (((i * 53) % 17) / 17)), Hh * (0.12 + 0.68 * (((i * 31) % 13) / 13)), 12, 20); q.style.background = cols[i % 5]; q.style.transform = `rotate(${(i * 47) % 180}deg)`; } return g; }
    if (a.fx === "grave") { const g = div(parent, "iv-abs", ox + W / 2 - W * 0.24, oy + Hh * 0.18, W * 0.48, Hh * 0.62); g.style.background = "linear-gradient(#9aa0ae,#6a6c78)"; g.style.borderRadius = `${W * 0.24}px ${W * 0.24}px 6px 6px`; txt(g, "RIP", W * 0.24, Hh * 0.18, 26 * (sel ? 1.24 : 1), "#3b3d48", { align: "c", w: W * 0.48 }); return g; }
    if (a.tag) { const e = div(parent, "iv-plate", ox, oy + Hh * 0.3, W, Hh * 0.36); e.textContent = a.tag; e.style.fontSize = (a.font === "MontserratX" ? 34 : 40) * (sel ? 1.2 : 1) + "px";
      e.style.fontFamily = a.font || "LuckiestGuy"; e.style.fontWeight = 800; e.style.color = a.c1; e.style.textShadow = ring16(3, a.stroke).join(",") + `, 0 -2px 0 ${a.c0}`; return e; }
  }

  // ---------- the screen ----------
  IV.build = (parent, opts = {}) => {
    const mode = opts.mode || "pc", W = opts.W || K.W, H = opts.H || K.H, L = layout(mode, W, H);
    const root = div(parent, "iv-screen", 0, 0, W, H);
    // the world behind: the lobby, blurred (Lighting BlurEffect Size 12) + a 22 % scrim (E2); the Figma check uses the frame's Background
    const bgWrap = box(root, 0, 0, W, H, "iv-abs", { a: opts.closed ? 0 : 1 });
    img(bgWrap.el, opts.figma ? "bg_board.png" : mode === "phone" ? "lobby/lobby_blur_phone.jpg" : "lobby/lobby_blur.jpg", 0, 0, W, H, "iv-bg");
    if (!opts.figma) div(bgWrap.el, "iv-scrim", 0, 0, W, H);
    const GR = {};
    const group = (name, z) => { const xf = L.g[name]; const outer = div(root, "iv-grp"); outer.style.zIndex = z || 1;
      outer.style.transform = `translate(${xf.tx}px, ${xf.ty}px) scale(${xf.s})`;
      const e = div(outer, "iv-grp"); const n = node(e, { a: opts.closed ? 0 : 1, origin: "0 0", grow: 0 }); n.outer = outer; GR[name] = n; return n; };
    const gStage = group("stage", 2), gGrid = group("grid", 3), gInfo = group("info", 3), gBtn = group("btn", 4), gAmts = group("amts", 4), gTabs = group("tabs", 4), gTitle = group("title", 4), gClose = group("close", 5), gWallet = group("wallet", 4);
    const ui = { root, L, mode, G: GR, cards: [], tabs: [], glyph: {} };
    const st = (ui.st = { tab: opts.tab != null ? opts.tab : 3, sel: opts.sel, eq: Object.assign({}, EQUIP0), counts: {}, amount: 1, odds: false });
    Object.keys(I).forEach((id) => (st.counts[id] = I[id].count));
    // Roblox's own top bar (not ours; ScreenInsets keep the board clear of it)
    if (!opts.figma) { const tb = img(root, "topbar.png", L.g ? (L.topbar.x) : 12, L.topbar.y, 240 * L.topbar.s, 64 * L.topbar.s); tb.style.zIndex = 30; }

    // ----- title, underline, close -----
    const title = box(gTitle.el, G.title.cx - 300, G.title.y, 600, 80, "iv-abs", { a: opts.closed ? 0 : 1 });
    txt(title.el, "INVENTORY", 300, 0, G.title.fs, "#fff", { align: "c", w: 600, shadow: `3px 4px 0 rgba(42,12,26,.85)` });
    const under = box(gTitle.el, G.underline[0], G.underline[1], G.underline[2], G.underline[3], "iv-abs", { origin: "0% 50%" });
    img(under.el, "underline.png", 0, 0, G.underline[2], G.underline[3]);
    const bClose = box(gClose.el, G.closeRim[0], G.closeRim[1], G.closeRim[2], G.closeRim[3], "iv-abs", { grow: 0.07 });
    img(bClose.el, "close_rim.png", 0, 0, G.closeRim[2], G.closeRim[3]); img(bClose.el, "close_plate.png", G.closePlate[0] - G.closeRim[0], G.closePlate[1] - G.closeRim[1], G.closePlate[2], G.closePlate[3]);
    txt(bClose.el, "X", G.closeX.cx - G.closeRim[0], G.closeX.y - G.closeRim[1], G.closeX.fs, "#fff", { align: "c", w: 80 });

    // ----- tabs -----
    TABS.forEach((tb, i) => {
      const n = box(gTabs.el, G.tabs.x[i], G.tabs.y, G.tabs.w, G.tabs.h, "iv-abs", { grow: 0.06 });
      img(n.el, "tab_dark.png", 0, 0, 203, 48); const white = img(n.el, "tab_white.png", 0, 0, 203, 48);
      const on = K.val(i === st.tab ? 1 : 0);
      const lab = txt(n.el, tb.label, G.tabs.w / 2, G.tabs.ly - G.tabs.y, G.tabs.fs, "#fff", { align: "c", w: 260 });
      K.onRender(() => { white.style.opacity = on.v; lab.style.color = K.mix("#ffffff", C.navy, on.v); lab.style.textShadow = `2px 2px 0 rgba(27,11,22,${(0.8 * (1 - on.v)).toFixed(3)})`; });
      ui.tabs.push({ n, on, el: n.el });
      if (IV.HITS.on && L.touch) { const hf = div(n.el, "iv-hit", -6, (G.tabs.h - 80) / 2, G.tabs.w + 12, 80); hf.style.zIndex = 9; }
    });

    // ----- grid (a ScrollingFrame: the clip, the scroll value, the scroll bar) -----
    const clipH = L.clipH;
    const clip = div(gGrid.el, "iv-clip", G.clip[0], G.clip[1], G.clip[2], clipH);
    const inner = div(clip, "iv-abs", 0, -G.clip[1]); const scrollV = K.val(0);
    K.onRender(() => (inner.style.transform = `translateY(${-scrollV.v}px)`));
    const track = div(gGrid.el, "iv-abs", G.track[0], G.track[1], G.track[2], L.phone ? clipH - 60 : G.track[3]); track.style.background = "rgba(0,0,0,.18)";
    const thumb = div(gGrid.el, "iv-abs", G.track[0], G.track[1], G.track[2], 10); thumb.style.background = "rgba(0,0,0,.2)";
    const thumbH = K.val(241.9), thumbY = K.val(0);
    K.onRender(() => { thumb.style.height = thumbH.v + "px"; thumb.style.top = G.track[1] + thumbY.v + "px"; });
    const trackH = () => (L.phone ? clipH - 60 : G.track[3]);
    const slotXY = (i) => [G.slot.x[i % 3], G.slot.y0 + G.slot.pitch * Math.floor(i / 3)];
    const ON = (id) => I[id].owned;

    function makeCard(i, id) {
      const [sx, sy] = slotXY(i), it = id ? I[id] : null, owned = it ? it.owned : false;
      const n = box(inner, sx, sy, G.slot.w, G.slot.h, "iv-abs", { grow: 0.05 }); n.el.style.zIndex = 1;
      const sel = K.val(0), eqV = K.val(0);
      // rest look: Tile + Picture Clip + Bottom Strip + Name (+ Locked Shade)
      const rest = div(n.el, "iv-card", 0, 0, G.slot.w, G.slot.h);
      const tile = div(rest, "iv-tile", 0, 0, G.slot.w, G.slot.h); if (!owned) tile.style.opacity = 0.3;
      const pc = div(rest, "iv-clip", 0, 0, G.slot.w, G.slot.h);
      if (it) cardArt(pc, it, false, owned ? C.owned : C.locked);
      const strip = div(rest, "iv-strip", 0, REST_STRIP.y, G.slot.w, REST_STRIP.h); strip.style.clipPath = `polygon(0 ${REST_STRIP.slant}px, 100% 0, 100% 100%, 0 100%)`; if (!owned) strip.style.opacity = 0.6;
      let nameEl = null;
      if (it) { nameEl = txt(rest, it.name, 80, 154, 22.8, owned ? C.owned : C.locked, { align: "c", w: 200 }); autoFit(nameEl, 144, 22.8); }
      // the count splat (your 11-11 "Splat UI … showing off how many items"; the Map Voting splat, green) on crates, boosts, skins, titles
      const mkCount = (parent, x, y, k) => { const g = div(parent, "iv-abs", x, y, 72 * k, 62 * k); g.style.transform = "rotate(-10deg)"; g.style.zIndex = 3;
        div(g, "iv-count", 0, 0, 72 * k, 62 * k); return txt(g, "x" + st.counts[id], 36 * k, 18 * k, 25 * k, "#fff", { align: "c", w: 90 * k, outline: [2.5, "#0b2a10"] }); };
      const shine = (parent, w, h) => { const b = div(parent, "iv-shine", 0, -h * 0.3, 46, h * 1.6); const ph = ((i * 0.37) % 1) * 2;
        K.onRender((t) => { const q = ((t + ph) % 2) / 0.8; if (q > 1) { b.style.opacity = 0; return; } b.style.opacity = 1; b.style.transform = `translateX(${-80 + (w + 160) * q}px) rotate(20deg)`; }); };
      if (it && owned && it.rar === "legendary" && IV.SHINE.on) shine(pc, G.slot.w, G.slot.h);
      if (it && owned && it.count != null && IV.COUNTS.on) n.countEl = mkCount(rest, -14, -16, 1);   // none on locked cards (you own 0)
      if (!owned) { const sh = div(rest, "iv-shade", 0, 0, G.slot.w, G.slot.h); sh.style.opacity = 0.72; }
      // selected look: the user's gold outline + the picture inside it (+ a lighter shade when locked)
      const S = div(n.el, "iv-card", G.selOff[0], G.selOff[1], G.selW, G.selH); S.style.opacity = 0;
      let selNameEl = null, outlineEl = null;
      if (it) {
        outlineEl = img(S, "sel_outline.png", -3.25, -3.3, 211, 229);
        if (IV.RARITY_OUTLINE.on) { outlineEl.style.filter = "none"; }
        const pic = div(S, "iv-abs", 0, 0, G.selW, G.selH); pic.style.clipPath = PIC_CLIP;
        const t2 = div(pic, "iv-tile", 0, 0, G.selW, G.selH); if (!owned) t2.style.opacity = 0.3;
        cardArt(pic, it, true, owned ? C.owned : C.locked);
        const s2 = div(pic, "iv-strip", 0, SEL_STRIP.y, G.selW, SEL_STRIP.h); s2.style.clipPath = `polygon(0 ${SEL_STRIP.slant}px, 100% 0, 100% 100%, 0 100%)`; if (!owned) s2.style.opacity = 0.6;
        selNameEl = txt(pic, it.name, 102.25, 194.9, 26, owned ? C.owned : C.locked, { align: "c", w: 260 }); autoFit(selNameEl, 176, 26);
        if (owned && it.rar === "legendary" && IV.SHINE.on) shine(pic, G.selW, G.selH);
        if (!owned) { const sh = div(pic, "iv-shade", 0, 0, G.selW, G.selH); sh.style.opacity = 0.5; }
        if (owned && it.count != null && IV.COUNTS.on) n.selCountEl = mkCount(S, -16, -2, 1.15);
      }
      // the equipped check (rest: top-right of the tile; selected: the frame's spot)
      const badge = div(n.el, "iv-abs", 0, 0, 42.2, 40.3); img(badge, "badge.png", 0, 0, 43, 41); badge.style.zIndex = 4; badge.style.transformOrigin = "50% 50%";
      K.onRender(() => {
        const e = sel.v, rb = [0, 0, G.slot.w, G.slot.h], sb = [G.selOff[0], G.selOff[1], G.selW, G.selH];
        const bx = rb[0] + (sb[0] - rb[0]) * e, by = rb[1] + (sb[1] - rb[1]) * e, bw = rb[2] + (sb[2] - rb[2]) * e, bh = rb[3] + (sb[3] - rb[3]) * e;
        rest.style.transform = `translate(${bx}px, ${by}px) scale(${bw / rb[2]}, ${bh / rb[3]})`;
        S.style.transform = `translate(${bx - sb[0]}px, ${by - sb[1]}px) scale(${bw / sb[2]}, ${bh / sb[3]})`;
        const f = K.clamp(e * 1.8); rest.style.opacity = 1 - f; S.style.opacity = f;
        n.el.style.zIndex = e > 0.02 ? 5 : 1;
        const rbx = [G.slot.w - 42.2 - 8, 8], sbx = [G.selOff[0] + 135.4, G.selOff[1] + 30.7];
        badge.style.left = rbx[0] + (sbx[0] - rbx[0]) * K.clamp(e) + "px"; badge.style.top = rbx[1] + (sbx[1] - rbx[1]) * K.clamp(e) + "px";
        badge.style.transform = `scale(${eqV.v * (0.8 + 0.2 * K.clamp(e))})`; badge.style.opacity = K.clamp(eqV.v * 3);
      });
      const c = { i, id, it, n, sel, eqV, el: n.el, nameEl, selNameEl, empty: !it };
      return c;
    }
    const itemsOf = (tab) => TABS[tab].items;
    function slotsFor(tab) { const ids = itemsOf(tab); const n = Math.max(6, Math.ceil(ids.length / 3) * 3); const a = ids.slice(); while (a.length < n) a.push(null); return a; }
    function buildCards() { ui.cards.forEach((c) => c.el.remove()); ui.cards = slotsFor(st.tab).map((id, i) => makeCard(i, id)); markEquipped(false); fitScroll(); }
    function contentH() { const rows = Math.ceil(ui.cards.length / 3); return G.slot.y0 - G.clip[1] + G.slot.pitch * (rows - 1) + G.slot.h + 14; }
    function fitScroll() { const vis = clipH, full = contentH(), tH = trackH(); thumbH.set(Math.min(tH, Math.max(60, tH * vis / full))); thumbY.set(0); scrollV.set(0); }
    K.onRender(() => { const full = contentH(), vis = clipH, tH = trackH(); const max = Math.max(1, full - vis); thumbY.set((tH - thumbH.v) * K.clamp(scrollV.v / max)); });
    function markEquipped(animate) { ui.cards.forEach((c) => { const on = c.id && st.eq[slotOf(c.it)] === c.id; if (animate) { if (on && c.eqV.b < 0.5) { c.eqV.set(0); c.eqV.to(1, 240, "outBack"); } else if (!on && c.eqV.b > 0.5) c.eqV.to(0, 120, "inCubic"); } else c.eqV.set(on ? 1 : 0); }); }
    buildCards();

    // ----- the stage (the avatar, or the item's picture for crates / boosts) -----
    const av = avatar(gStage.el, G.stage.cx, G.stage.feet); const avN = node(av.root, { grow: 0, origin: `${G.stage.cx}px ${G.stage.feet}px` });
    const picN = box(gStage.el, G.stage.cx - 210, G.stage.feet - 470, 420, 420, "iv-abs", { a: 0 }); const bigPic = img(picN.el, "crate_koi.png", 0, 0, 420, 420, "iv-img iv-pic");
    const fxLayer = div(gStage.el, "iv-abs", 0, 0); fxLayer.style.zIndex = 6;
    if (!IV.STAGE.on) gStage.outer.style.display = "none";
    // M14 · CONTENTS: the crate's odds over the stage (your 11-12 audit D5: crates are sold for gems, so the odds stay on screen)
    const oddsN = box(gStage.el, G.stage.cx - 300, G.stage.feet - 600, 600, 400, "iv-abs", { a: 0 }); oddsN.el.style.zIndex = 5;
    const oddsBox = div(oddsN.el, "iv-odds", 0, 0, 600, 400);
    const oddsTitle = txt(oddsBox, "", 300, 22, 34, "#fff", { align: "c", w: 580 });
    const oddsRows = [0, 1, 2, 3, 4].map((j) => { const r = box(oddsBox, 26, 80 + 62 * j, 548, 54, "iv-abs", { origin: "0 50%" });
      const lab = txt(r.el, "", 0, 4, 26, "#fff", { w: 200 }); const sub = txt(r.el, "", 0, 34, 17, "#c9cbe0", { sans: true, w: 260 });
      const pct = txt(r.el, "", 548, 8, 30, "#fff", { align: "r", w: 120 });
      const tr = div(r.el, "iv-abs", 200, 18, 250, 16); tr.style.background = "rgba(255,255,255,.14)"; tr.style.borderRadius = "8px";
      const fill = div(tr, "iv-abs", 0, 0, 250, 16); fill.style.borderRadius = "8px"; fill.style.transformOrigin = "0 50%"; const fv = K.val(0);
      K.onRender(() => (fill.style.transform = `scaleX(${fv.v})`));
      return { r, lab, sub, pct, fill, fv }; });
    function oddsFill(it) { oddsTitle.textContent = it.name + " · ODDS"; const max = Math.max(...it.odds.map((o) => o[1]));
      it.odds.forEach(([rk, p, n, own], j) => { const R = oddsRows[j]; R.lab.textContent = rk.toUpperCase(); R.lab.style.color = RCOL[rk]; R.pct.textContent = p + "%";
        R.sub.textContent = `${n} skin${n > 1 ? "s" : ""} · ${own} owned`; R.fill.style.background = RCOL[rk]; R.share = p / max; }); }
    const oddsShow = (on) => { const it = I[ui.cards[st.selIdx].id]; st.odds = on;
      if (on) { oddsFill(it); picN.a.to(0, 120, "inQuad"); oddsN.a.set(0); oddsN.s.set(0.92); oddsN.a.to(1, 140, "outQuad", 60); oddsN.s.to(1, 200, "outBack", 60);
        oddsRows.forEach((R, j) => { R.r.a.set(0); R.r.dy.set(-10); R.r.a.to(1, 150, "outQuad", 120 + 35 * j); R.r.dy.to(0, 150, "outCubic", 120 + 35 * j); R.fv.set(0); R.fv.to(R.share, 300, "outQuad", 160 + 35 * j); }); }
      else { oddsN.a.to(0, 120, "inQuad"); oddsN.s.to(0.95, 120, "inQuad"); picN.a.to(1, 140, "outQuad", 80); } };
    function stageFor(id, animate) {
      const it = I[id]; const isPic = it.kind === "crate" || it.kind === "boost" || it.kind === "skin";
      if (st.odds) { st.odds = false; oddsN.a.to(0, 100, "inQuad"); }
      if (isPic) { const wide = it.kind === "skin", w = wide ? 640 : 420, hh = wide ? 360 : 420;
        place(picN.el, G.stage.cx - w / 2, G.stage.feet - (wide ? 420 : 470), w, hh); place(bigPic, 0, 0, w, hh); bigPic.src = ART + (it.art.pic || it.art.skin); if (animate) { avN.a.to(0, 120, "inQuad"); picN.a.set(0); picN.s.set(0.85); picN.a.to(1, 120, "outQuad", 60); picN.s.to(1, 240, "outBack", 60); } else { avN.a.set(0); picN.a.set(1); picN.s.set(1); } return; }
      if (animate) { picN.a.to(0, 120, "inQuad"); if (avN.a.b < 0.5) { avN.a.set(0); avN.s.set(0.9); avN.a.to(1, 120, "outQuad", 60); avN.s.to(1, 240, "outBack", 60); } } else { picN.a.set(0); avN.a.set(1); }
      if (it.kind === "emote") av.play(it.dance); else av.play(null);
      av.tag(it.kind === "tag" ? it : null);
      if (it.kind === "effect" && animate) burst(fxLayer, G.stage.cx, G.stage.feet - 240, it);
    }

    // ----- item info + the action button -----
    const info = box(gInfo.el, G.info.div1[0], G.info.div1[1], 482, 160, "iv-abs", { origin: "0 0" });
    const d1 = box(gInfo.el, G.info.div1[0], G.info.div1[1], 482, 18, "iv-abs", { origin: "0% 50%" }); img(d1.el, "div_top.png", 0, 0, 482, 18);
    const d2 = box(gInfo.el, G.info.div2[0], G.info.div2[1], 482, 18, "iv-abs", { origin: "0% 50%" }); img(d2.el, "div_bot.png", 0, 0, 482, 18);
    const nameClip = div(gInfo.el, "iv-clip", G.info.name[0] - 10, G.info.name[1] - 6, 520, 66);
    const nameT = txt(nameClip, "", 10, 6, G.info.nameFs, "#fff", { w: 520 }); autoFit(nameT, L.nameMax, G.info.nameFs); const nameR = roller(nameT);
    const descT = txt(gInfo.el, "", G.info.desc[0], G.info.desc[1], L.descFs, "#fff", { sans: true, w: 600 }); const descA = K.val(1); K.onRender(() => (descT.style.opacity = descA.v));
    const bn = box(gBtn.el, G.btn.rim[0], G.btn.rim[1], G.btn.rim[2], G.btn.rim[3], "iv-abs", { grow: 0.05 });
    img(bn.el, "btn_rim.png", 0, 0, G.btn.rim[2], G.btn.rim[3]); img(bn.el, "btn_plate.png", G.btn.plate[0] - G.btn.rim[0], G.btn.plate[1] - G.btn.rim[1], G.btn.plate[2], G.btn.plate[3]);
    const bClip = div(bn.el, "iv-clip", 30, 18, 260, 60);
    const bLab = txt(bClip, "", G.btn.label.cx - G.btn.rim[0] - 30, G.btn.label.y - G.btn.rim[1] - 18, G.btn.label.fs, "#fff", { align: "c", w: 260, outline: [4.5, C.teal] });
    const bRoll = roller(bLab); const bVis = K.val(1); K.onRender(() => { bn.el.style.visibility = bVis.v < 0.01 ? "hidden" : "visible"; });
    const showBtn = (label, animate) => { if (!label) { if (animate) { bn.a.to(0, 120, "inQuad"); bn.s.to(0.8, 120, "inQuad"); } else { bn.a.set(0); } bVis.to(0, 1, "linear", animate ? 125 : 0); return; }
      bVis.set(1); if (bn.a.b < 0.5) { bLab.textContent = label; if (animate) { bn.a.set(0); bn.s.set(0); bn.a.to(1, 120, "outQuad"); bn.s.to(1, 280, "outBack"); } else { bn.a.set(1); bn.s.set(1); } }
      else if (animate) { bRoll.roll(label); bn.popIt(160); } else bLab.textContent = label; };
    // CONTENTS (crates) sits at the info's right end; INSPECT (skins: your try-out room) and the amount chips sit left of the button
    const pill = (parent, x, y, w, hh, label, fs) => { const n = box(parent, x, y, w, hh, "iv-abs", { a: 0, grow: 0.06 }); const e = div(n.el, "iv-pill", 0, 0, w, hh);
      e.style.fontSize = fs + "px"; e.innerHTML = `<span style="padding-top:4px">${label}</span>`; n.face = e; return n; };
    const cPill = pill(gInfo.el, 1706, 844, 152, 42, "CONTENTS", 22);
    const iPill = pill(gAmts.el, 1325, 958, 180, 54, "INSPECT", 28);
    const chips = [0, 1, 2].map((k) => { const n = pill(gAmts.el, 1505 - 84 * (3 - k) - 10 * (2 - k), 958, 84, 54, "", 27); n.face.classList.add("iv-chip"); return n; });
    function popIn(n, on, animate, d = 0) { if (on) { if (n.a.b > 0.5) return; if (animate) { n.a.set(0); n.s.set(0); n.a.to(1, 120, "outQuad", d); n.s.to(1, 280, "outBack", d); } else { n.a.set(1); n.s.set(1); } }
      else if (n.a.b > 0.01) { if (animate) { n.a.to(0, 120, "inQuad"); n.s.to(0.8, 120, "inQuad"); } else n.a.set(0); } }
    function showChips(id, animate) { const it = I[id], am = it.owned && (it.kind === "crate" || it.kind === "boost") ? amountsFor(st.counts[id]) : [];
      if (!am.includes(st.amount)) st.amount = 1;
      chips.forEach((n, k) => { const j = k - (3 - am.length); const v = am[j]; if (v == null) { popIn(n, false, animate); return; }
        n.v = v; n.face.querySelector("span").textContent = "x" + v; n.face.classList.toggle("on", v === st.amount); popIn(n, true, animate, 40 * k); }); }
    // the wallet: the lobby's coin + gem pills (kept: D23), "+" → Shop packs
    const wal = IV.WALLET.on ? [["icon_coin.png", "plus_coin.png", IV.WALLET.coins], ["icon_gem.png", "plus_gem.png", IV.WALLET.gems]].map(([ic, pl, v], k) => {
      const x = L.walletRow ? 18 + 248 * k : 18, y = L.walletRow ? 948 : 948 + 62 * k;
      const n = box(gWallet.el, x, y, 236, 52, "iv-abs"); const pb = div(n.el, "iv-wallet", 0, 0, 236, 52); img(pb, ic, 6, 3, 46, 46);
      const t = txt(pb, K.fmt(v), 60, 11, 32, "#fff", { w: 140 }); img(pb, pl, 194, 8, 36, 36); return n; }) : [];
    function showInfo(id, animate) { const it = I[id]; const label = actionOf(id, st.eq);
      popIn(cPill, it.kind === "crate", animate, 120); cPill.face.classList.remove("on");
      popIn(iPill, it.kind === "skin", animate, 120); showChips(id, animate);
      if (animate) { nameR.roll(it.name); descA.set(0.1); descA.to(1, 120, "outQuad", 60); K.after(60, () => (descT.textContent = it.desc)); } else { nameT.textContent = it.name; descT.textContent = it.desc; }
      showBtn(label, animate); }

    // ----- console glyphs -----
    if (L.glyphs) {
      const gl = (parent, x, y, t, col, sq) => { const e = div(parent, "iv-glyph" + (sq ? " sq" : ""), x, y, sq ? 54 : 44, sq ? 36 : 44); e.style.background = col; e.style.fontSize = "18px"; e.textContent = t; return e; };
      ui.glyph.lb = gl(gTabs.el, 380, 171, "LB", "#2b2d36", true); ui.glyph.rb = gl(gTabs.el, 1486, 171, "RB", "#2b2d36", true);
      ui.glyph.x = gl(bn.el, 288, 6, "X", "#2f7cf6"); ui.glyph.b = gl(bClose.el, 66, -14, "B", "#e2434b");
      ui.glyph.y1 = gl(cPill.el, 132, -18, "Y", "#e5b80b"); ui.glyph.y2 = gl(iPill.el, 160, -16, "Y", "#e5b80b");
    }
    // focus ring (M12)
    const ring = div(root, "iv-focus", 0, 0, 10, 10); ring.style.zIndex = 20; ring.style.opacity = 0;
    const rx = K.val(0), ry = K.val(0), rw = K.val(10), rh = K.val(10), ra = K.val(0);
    K.onRender(() => { ring.style.left = rx.v + "px"; ring.style.top = ry.v + "px"; ring.style.width = rw.v + "px"; ring.style.height = rh.v + "px"; ring.style.opacity = ra.v; });
    const bx = (el) => { const R0 = root.getBoundingClientRect(), k = R0.width / W, r = el.getBoundingClientRect(); return { x: (r.left - R0.left) / k, y: (r.top - R0.top) / k, w: r.width / k, h: r.height / k }; };
    // toast (USE)
    const toastN = box(root, 0, 0, 10, 10, "iv-abs", { a: 0 }); toastN.el.style.zIndex = 40;
    ui.toast = (text) => { toastN.el.innerHTML = ""; const k = L.phone ? 0.62 : L.k; const w = Math.max(380, text.length * 25) * k, hh = 66 * k;
      const e = div(toastN.el, "iv-toast", 0, 0, w, hh); e.style.fontSize = 30 * k + "px"; e.innerHTML = `<span style="padding-top:${4 * k}px">${text}</span>`;
      place(toastN.el, (W - w) / 2, L.phone ? 118 : L.oy + 846 * L.k, w, hh); toastN.a.set(0); toastN.dy.set(-10); toastN.a.to(1, 180, "outQuad"); toastN.dy.to(0, 180, "outCubic"); toastN.a.to(0, 160, "inQuad", 180 + 2400); };

    // ======================= motions (PLAN.md §5) =======================
    function select(i, animate) { const c = ui.cards[i]; if (!c || c.empty) return; const old = ui.cards[st.selIdx];
      if (old && old !== c) old.sel.to(0, 140, "outCubic");
      st.selIdx = i; if (animate) { c.sel.set(Math.min(c.sel.v, 1)); c.sel.to(1, 180, "outBack"); } else c.sel.set(1);
      showInfo(c.id, animate); stageFor(c.id, animate); }
    // the frame's state: the tab's first item selected, the equipped look on
    // a category tab opens on its equipped item; ALL (and a tab with nothing equipped) on its first card
    const eqIndex = () => { if (TABS[st.tab].key === "all") return 0; const k = ui.cards.findIndex((c) => c.it && st.eq[slotOf(c.it)] === c.id); return k < 0 ? 0 : k; };
    st.selIdx = -1; select(st.sel != null ? Math.min(st.sel, ui.cards.length - 1) : eqIndex(), false);
    ui.selected = () => ui.cards[st.selIdx];

    // M1 · open (at the wipe's OnReveal + 0.05)
    ui.open = (t) => K.at(t, () => {
      bgWrap.a.set(0); bgWrap.a.to(1, 220, "outQuad");
      Object.values(GR).forEach((g) => g.a.set(1));
      title.a.set(0); title.dy.set(-14); title.a.to(1, 150, "outQuad", 50); title.dy.to(0, 150, "outCubic", 50);
      under.a.set(0); under.s.set(0.6); under.a.to(1, 180, "outQuad", 80); under.s.to(1, 180, "outCubic", 80);
      bClose.a.set(0); bClose.s.set(0.6); bClose.a.to(1, 120, "outQuad", 100); bClose.s.to(1, 180, "outBack", 100);
      ui.tabs.forEach((tb, i) => { tb.n.a.set(0); tb.n.dy.set(-12); tb.n.a.to(1, 150, "outQuad", 80 + 40 * i); tb.n.dy.to(0, 150, "outCubic", 80 + 40 * i); });
      ui.cards.forEach((c, i) => { const d = 180 + 35 * i; c.n.a.set(0); c.n.dy.set(16); c.n.a.to(1, 150, "outQuad", d); c.n.dy.to(0, 150, "outCubic", d);
        if (i === st.selIdx) { c.sel.set(0.7); c.sel.to(1, 180, "outBack", d + 60); }
        if (c.eqV.b > 0.5) { c.eqV.set(0); c.eqV.to(1, 240, "outBack", d + 120); } });
      [d1, d2].forEach((d, j) => { d.a.set(0); d.s.set(0.4); d.a.to(1, 160, "outQuad", 200 + 60 * j); d.s.to(1, 200, "outCubic", 200 + 60 * j); });
      nameT.style.opacity = 0; const nv = K.val(0); nv.to(1, 150, "outQuad", 240); K.onRender(() => { if (nv.segs.length || nv.v < 1) nameT.style.opacity = nv.v; });
      descA.set(0); descA.to(1, 150, "outQuad", 280);
      gInfo.dx.set(30); gInfo.dx.to(0, 180, "outCubic", 200);
      if (bVis.b > 0.5) { bn.a.set(0); bn.s.set(0.8); bn.a.to(1, 120, "outQuad", 340); bn.s.to(1, 180, "outBack", 340); }
      gStage.a.set(0); gStage.a.to(1, 160, "outQuad", 150); avN.s.set(0.9); avN.s.to(1, 240, "outBack", 150);
      wal.forEach((w, k) => { w.a.set(0); w.dy.set(18); w.a.to(1, 160, "outQuad", 100 + 40 * k); w.dy.to(0, 160, "outCubic", 100 + 40 * k); });
      [cPill, iPill, ...chips].forEach((n) => { if (n.a.b > 0.5) { n.a.set(0); n.s.set(0.8); n.a.to(1, 120, "outQuad", 360); n.s.to(1, 180, "outBack", 360); } });
    });
    // M11 · close: cards fold up bottom-first, then everything fades; no wipe
    ui.close = (t) => K.at(t, () => {
      const n = ui.cards.length; ui.cards.forEach((c, i) => { const d = 20 * (n - 1 - i); c.n.a.to(0, 90, "inQuad", d); c.n.dy.to(-10, 90, "inQuad", d); });
      const after = 20 * n + 40;
      Object.values(GR).forEach((g) => g.a.to(0, 200, "inCubic", after)); bgWrap.a.to(0, 220, "inQuad", after); ra.to(0, 120, "inQuad");
    });
    // M2 · tab switch: the white plate moves; cards fold out, the new tab's cards rise; its first item is selected
    ui.tabTo = (t, i) => K.at(t, () => { if (i === st.tab) return; const old = st.tab; st.tab = i;
      ui.tabs[i].n.tap(); ui.tabs[old].on.to(0, 120, "outQuad"); ui.tabs[i].on.to(1, 120, "outQuad");
      const oc = ui.cards, n = oc.length; oc.forEach((c, k) => { c.n.a.to(0, 90, "inQuad", 15 * k); c.n.dy.to(10, 90, "inQuad", 15 * k); });
      K.after(15 * n + 90, () => { oc.forEach((c) => c.el.remove()); ui.cards = slotsFor(i).map((id, k) => makeCard(k, id)); markEquipped(false); fitScroll();
        ui.cards.forEach((c, k) => { c.n.a.set(0); c.n.dy.set(16); c.n.a.to(1, 150, "outQuad", 35 * k); c.n.dy.to(0, 150, "outCubic", 35 * k);
          if (c.eqV.b > 0.5) { c.eqV.set(0); c.eqV.to(1, 240, "outBack", 35 * k + 120); } });
        st.selIdx = -1; select(eqIndex(), true); });
    });
    // M5 · select a card
    ui.select = (t, i) => K.at(t, () => { const c = ui.cards[i]; if (!c || c.empty) return; c.n.tap(); select(i, true); });
    // M6 / M7 · the action: EQUIP / UNEQUIP (emotes, effects, name tags), OPEN (crates), USE (boosts); locked = no button
    ui.action = (t) => K.at(t, () => { const c = ui.cards[st.selIdx]; if (!c) return; const it = c.it, label = actionOf(c.id, st.eq); if (!label) return;
      bn.tap();
      if (label === "EQUIP") { st.eq[it.kind] = c.id; K.after(80, () => markEquipped(true)); bRoll.roll("UNEQUIP"); bn.popIt(160);
        if (it.kind === "emote") av.play(it.dance); if (it.kind === "tag") av.tag(it); if (it.kind === "effect") burst(fxLayer, G.stage.cx, G.stage.feet - 240, it); }
      else if (label === "UNEQUIP") { st.eq[it.kind] = null; K.after(60, () => markEquipped(true)); bRoll.roll("EQUIP"); bn.popIt(160);
        if (it.kind === "emote") av.play(null); if (it.kind === "tag") av.tag(null); }
      else if (label === "USE" || label === "OPEN") { const left = (st.counts[c.id] || 1) - st.amount; st.counts[c.id] = left;
        K.after(label === "OPEN" ? 0 : 120, () => { [c.countEl, c.n.selCountEl].forEach((e) => e && (e.textContent = "x" + Math.max(0, left))); c.n.popIt(200); showChips(c.id, true); });
        if (label === "USE" && it.toast) K.after(200, () => ui.toast(it.toast)); }
    });
    ui.hover = (t, n, on = true) => K.at(t, () => n && n.hov.to(on ? 1 : 0, 100, "outQuad"));
    // M3 on a card: it grows 5 % and your selected outline pops over it (your 11-11 "Selected outline pops up … when a user is
    // hovering", switch SelectPop): the card leans 40 % of the way to the selected look, 0.22 s Back Out; leave 0.10 s Quad Out
    ui.hoverCard = (t, i, on = true) => K.at(t, () => { const c = ui.cards[i]; if (!c || c.empty) return; c.n.hov.to(on ? 1 : 0, 100, "outQuad");
      if (IV.SELPOP.on && i !== st.selIdx) c.sel.to(on ? 0.4 : 0, on ? 220 : 100, on ? "outBack" : "outQuad"); });
    ui.closePress = (t) => K.at(t, () => bClose.tap());
    ui.contents = (t) => K.at(t, () => { cPill.tap(); const on = !st.odds; cPill.face.classList.toggle("on", on); oddsShow(on); });
    ui.pickAmount = (t, k) => K.at(t, () => { const n = chips[k]; if (!n || n.a.b < 0.5) return; n.tap(); st.amount = n.v; chips.forEach((m) => m.face.classList.toggle("on", m === n)); });
    ui.inspectPress = (t) => K.at(t, () => iPill.tap());
    ui.contentsEl = cPill.el; ui.contentsN = cPill; ui.inspectEl = iPill.el; ui.inspectN = iPill; ui.chipEl = (k) => chips[k].el;
    ui.tapLocked = (t) => K.at(t, () => { const c = ui.cards[st.selIdx]; if (c) c.n.deny(); });
    // M12 · focus ring
    ui.focus = (t, el, pad = 8) => K.at(t, () => { const b = bx(typeof el === "function" ? el() : el); const first = ra.b < 0.5;
      const go = (v, x) => (first ? v.set(x) : v.to(x, 120, "outCubic")); go(rx, b.x - pad); go(ry, b.y - pad); go(rw, b.w + 2 * pad); go(rh, b.h + 2 * pad); ra.to(1, 120, "outQuad"); });
    ui.unfocus = (t) => K.at(t, () => ra.to(0, 120, "outQuad"));
    // M13 · scroll (momentum 0.45 s Cubic Out)
    ui.scrollTo = (t, y) => K.at(t, () => scrollV.to(y, 450, "outCubic"));
    ui.scrollMax = () => Math.max(0, contentH() - clipH);
    // lookups for demos
    ui.cardEl = (i) => () => (ui.cards[i] ? ui.cards[i].el : root);
    ui.cardPt = (i) => () => { const c = ui.cards[i]; const b = bx(c.el); return [b.x + b.w / 2, b.y + b.h * 0.45]; };
    ui.tabEl = (i) => ui.tabs[i].el; ui.btnEl = bn.el; ui.btnN = bn; ui.closeEl = bClose.el; ui.closeN = bClose;
    ui.tabN = (i) => ui.tabs[i].n;
    if (opts.closed) { bgWrap.a.set(0); Object.values(GR).forEach((g) => g.a.set(0)); }
    if (opts.figma) { root.querySelectorAll(".iv-img").forEach((e) => { if (e.src.includes("topbar")) e.style.display = "none"; }); gStage.outer.style.display = "none"; gWallet.outer.style.display = "none"; }   // the frame has no wallet / stage
    return ui;
  };

  // ---------- the lobby before / after (the lobby HUD capture; INVENTORY opens this screen) ----------
  IV.lobby = (parent, W, H, phone) => {
    const e = div(parent, "iv-abs", 0, 0, W, H); img(e, phone ? "lobby/lobby_polished_phone.jpg" : "lobby/lobby_polished.jpg", 0, 0, W, H, "iv-bg");
    const n = node(e, { grow: 0 });
    const btn = phone ? [475, 422] : [855, 995];
    const glow = div(e, "iv-abs", btn[0] - 70, btn[1] - 70, 140, 140); glow.style.borderRadius = "50%"; glow.style.background = "radial-gradient(circle, rgba(255,255,255,.35), rgba(255,255,255,0) 70%)"; glow.style.opacity = 0;
    const gv = K.val(0); K.onRender(() => (glow.style.opacity = gv.v));
    return { n, btn, glowV: gv };
  };

  // ---------- SPAWN splat wipe (UiScreens.OpenWipe at Speed 3, Hold 0.1: ≈ 0.8 s click to open) ----------
  let uid = 0;
  function splatD(n, seed) { let s = seed; const r = () => ((s = (s * 16807) % 2147483647) / 2147483647); const p = [];
    for (let i = 0; i < n; i++) { const a = (i / n) * Math.PI * 2; let rr = 0.8 + 0.16 * r(); if (i % 2 === 0) rr += 0.16 + 0.14 * r(); p.push([Math.cos(a) * rr, Math.sin(a) * rr]); }
    const m = (a, b) => [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2]; let d = `M${m(p[n - 1], p[0]).map((v) => v.toFixed(4)).join(" ")}`;
    for (let i = 0; i < n; i++) { const q = p[i], nx = m(q, p[(i + 1) % n]); d += ` Q${q[0].toFixed(4)} ${q[1].toFixed(4)} ${nx[0].toFixed(4)} ${nx[1].toFixed(4)}`; }
    return d + " Z"; }
  IV.wipe = (parent, W, H, t0, color = "#9be22d", opts = {}) => {
    const NS = "http://www.w3.org/2000/svg", id = "wipe" + uid++; const svg = document.createElementNS(NS, "svg");
    svg.setAttribute("width", W); svg.setAttribute("height", H); svg.style.position = "absolute"; svg.style.left = "0"; svg.style.top = "0"; svg.style.zIndex = 60;
    const Dd = splatD(26, 11), drops = [[0.62, -0.5, 0.09], [-0.7, 0.4, 0.07], [0.75, 0.45, 0.06], [-0.4, -0.72, 0.05], [0.1, 0.85, 0.06]];
    svg.innerHTML = `<defs><mask id="${id}"><rect width="${W}" height="${H}" fill="#fff"/><g id="${id}h"><path d="${Dd}" fill="#000"/></g></mask></defs>
      <g id="${id}l" fill="${color}"><path d="${Dd}"/>${drops.map((d) => `<circle cx="${d[0]}" cy="${d[1]}" r="${d[2]}"/>`).join("")}</g>
      <rect id="${id}r" width="${W}" height="${H}" fill="${color}" mask="url(#${id})"/>`;
    parent.appendChild(svg);
    const land = svg.querySelector(`#${id}l`), hole = svg.querySelector(`#${id}h`), rect = svg.querySelector(`#${id}r`);
    const cx = opts.cx != null ? opts.cx : W / 2, cy = opts.cy != null ? opts.cy : H / 2, Rr = Math.hypot(W, H) * 0.62;
    const Lv = K.val(0), Hh = K.val(0), on = K.val(0);
    K.onRender(() => { svg.style.opacity = on.v; land.setAttribute("transform", `translate(${cx} ${cy}) scale(${Rr * Lv.v}) rotate(${-14 + 14 * Lv.v})`);
      land.style.opacity = Hh.v > 0 ? 0 : 1; rect.style.opacity = Hh.v > 0 ? 1 : 0; hole.setAttribute("transform", `translate(${W / 2} ${H / 2}) scale(${Rr * 1.15 * Hh.v}) rotate(${20 * Hh.v})`); });
    const landMs = opts.land || 250, hold = opts.hold != null ? opts.hold : 0.1, holeMs = opts.hole || 300;
    K.at(t0, () => { on.set(1); Lv.set(0); Lv.to(1, landMs, "outCubic"); });
    if (!opts.coverOnly) { K.at(t0 + landMs / 1000 + hold, () => { Hh.set(0.001); Hh.to(1, holeMs, "inCubic"); }); K.at(t0 + landMs / 1000 + hold + holeMs / 1000, () => on.set(0)); }
    return { coverAt: t0 + landMs / 1000, revealAt: t0 + landMs / 1000 + hold, svg, off: () => on.set(0) };
  };

  // ---------- device frames (the screen is built at the device's logical size, then shown scaled) ----------
  IV.device = (stage, kind, label) => {
    const spec = { pc: { W: 1920, H: 1080, x: 0, y: 0, dw: 1920, dh: 1080 }, console: { W: 1920, H: 1080, x: 0, y: 0, dw: 1920, dh: 1080 },
      phone: { W: 1097, H: 507, dw: 1730, dh: 800, r: 70, b: 22 }, tablet: { W: 1067, H: 800, dw: 1160, dh: 870, r: 46, b: 26 },
      ultrawide: { W: 2520, H: 1080, dw: 1840, dh: 789, r: 16, b: 14 }, tv: { W: 1920, H: 1080, dw: 1600, dh: 900, r: 18, b: 16 } }[kind];
    if (spec.x == null) { spec.x = (1920 - spec.dw) / 2; spec.y = (1080 - spec.dh) / 2 + (label ? 10 : 0); }
    if (kind !== "pc" && kind !== "console") { div(stage, "iv-backdrop", 0, 0);
      const fr = div(stage, "iv-device", spec.x - spec.b, spec.y - spec.b, spec.dw + 2 * spec.b, spec.dh + 2 * spec.b); fr.style.borderRadius = spec.r + "px";
      if (label) { const l = K.h("div", "iv-devlabel", stage); l.textContent = label; place(l, spec.x, spec.y + spec.dh + spec.b + 14); l.style.width = spec.dw + "px"; l.style.textAlign = "center"; } }
    const el = div(stage, "iv-abs", spec.x, spec.y, spec.W, spec.H); el.style.transformOrigin = "0 0"; el.style.transform = `scale(${spec.dw / spec.W}, ${spec.dh / spec.H})`;
    if (kind !== "pc" && kind !== "console") { el.style.borderRadius = Math.max(0, spec.r - spec.b) + "px"; el.style.overflow = "hidden"; }
    return { el, W: spec.W, H: spec.H, zoom: spec.dw / spec.W, x: spec.x, y: spec.y };
  };
})();
