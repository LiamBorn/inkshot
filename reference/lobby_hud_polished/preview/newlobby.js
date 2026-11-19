// New lobby preview engine (2026-11-18, PLAN.md §15). The user: "Redesign the HUD matching the new lobby design (See
// Image)" → the lobby HUD in the game, then "Show me the new plan within Claude with the new rendered videos".
// Figma: LobbyHUDNewPolished1 copy 2214:2094 on the NewInkShot page (design px below = that 1920 x 1080 frame):
// Quest Progress 2336:38, the green PLAY ("Unequip Button") 2336:78, Coin Counter 2368:245, Gem Counter 2356:223,
// Luckiest Guy on the bar labels, the Matching Bar, the leaderboard and the Settings tip.
// The lobby around it keeps today's live switches: bar x1.25 (BottomDrop 18), coins x0.8, players list x1.3, gear +
// status (TopBarSize 1.75 / StatusSize 1.25), nothing lit at rest (LitRest None), tabs at full strength (DimTabs false).
// Every number that moves is in NL.M (PLAN §15.6 copies it; HudQuests.Motion in the build). No CSS transitions:
// K.val() + render callbacks only.
(() => {
  const NL = (window.NL = {});
  const NS = "http://www.w3.org/2000/svg";
  const el = (tag, cls, parent, html) => { const e = document.createElement(tag); if (cls) e.className = cls; if (html != null) e.innerHTML = html; if (parent) parent.appendChild(e); return e; };
  const sv = (tag, attrs, parent) => { const e = document.createElementNS(NS, tag); for (const k in attrs) e.setAttribute(k, attrs[k]); if (parent) parent.appendChild(e); return e; };
  const css = (e, o) => Object.assign(e.style, o);
  const f2 = (v) => (+v).toFixed(2);
  const lerp = (a, b, u) => a + (b - a) * u;
  const clamp = (x, a = 0, b = 1) => Math.max(a, Math.min(b, x));
  const u01 = (x, d) => clamp(d <= 0 ? 1 : x / d);
  const E = Object.assign({}, K.ease, {
    outQuart: (x) => 1 - Math.pow(1 - x, 4),
    inQuart: (x) => x * x * x * x,
    outBack: (x) => { const c = 1.70158; return 1 + (c + 1) * Math.pow(x - 1, 3) + c * Math.pow(x - 1, 2); },
  });
  const A = "art/newlobby/", P = "art/parts/", BG = "art/bg/", MS = "art/missions/", MN = "art/menus/";
  const img = (parent, src, r, extra) => { const i = el("img", "nl-img", parent); i.src = src; css(i, { left: r[0] + "px", top: r[1] + "px", width: r[2] + "px", height: r[3] + "px" }); if (extra) css(i, extra); return i; };
  // a picture used as a mask (a white silhouette): the box shows `background` only inside it
  const masked = (parent, src, r, background) => { const d = el("div", "nl-mask", parent); css(d, { left: r[0] + "px", top: r[1] + "px", width: r[2] + "px", height: r[3] + "px", background, webkitMaskImage: `url(${src})`, maskImage: `url(${src})` }); return d; };
  // Luckiest Guy text in a Figma text box: the line box = the box height (Figma's auto line height), so the glyphs sit
  // where Figma draws them. align "left" (box x) | "center" (box centre) | "right" (box right)
  const LG = '"LuckiestGuy"';
  function txt(parent, s, box, size, color, o = {}) {
    const e = el("div", "nl-txt", parent);
    e.textContent = s;
    const al = o.align || "left";
    css(e, { top: box[1] + "px", height: box[3] + "px", lineHeight: box[3] + "px", fontSize: size + "px", color, fontFamily: o.fam || LG });
    if (al === "center") css(e, { left: box[0] + box[2] / 2 - 400 + "px", width: "800px", textAlign: "center" });
    else if (al === "right") css(e, { left: box[0] + box[2] - 800 + "px", width: "800px", textAlign: "right" });
    else css(e, { left: box[0] + "px" });
    if (o.ls) e.style.letterSpacing = o.ls + "px";
    if (o.shadow) e.style.textShadow = o.shadow;
    if (o.weight) e.style.fontWeight = o.weight;
    return e;
  }
  // white text with an OUTSIDE stroke: a stroked copy behind, the fill on top (Figma's "PLAY": #058A62 4.5 px)
  function strokedTxt(parent, s, box, size, fill, stroke, w, o = {}) {
    const g = el("div", "nl-sub", parent);
    const back = txt(g, s, box, size, stroke, o); back.style.webkitTextStroke = `${w * 2}px ${stroke}`;
    const front = txt(g, s, box, size, fill, o);
    return { g, back, front, set: (v) => { back.textContent = v; front.textContent = v; } };
  }
  // Figma's "1v1": black at 52 % with a 5 px white OUTSIDE stroke (an SVG mask keeps the stroke outside the glyphs)
  let outlineN = 0;
  function outlineTxt(parent, s, box, size, o = {}) {
    const n = ++outlineN;
    const svg = sv("svg", { class: "nl-svg", width: 1920, height: 1080, viewBox: "0 0 1920 1080" }, parent);
    const defs = sv("defs", {}, svg);
    const mk = sv("mask", { id: "nlo" + n, maskUnits: "userSpaceOnUse", x: 0, y: 0, width: 1920, height: 1080 }, defs);
    sv("rect", { x: 0, y: 0, width: 1920, height: 1080, fill: "black" }, mk);
    const base = { "font-family": "LuckiestGuy", "font-size": size, "letter-spacing": o.ls || 0 };
    const tS = sv("text", Object.assign({ fill: "white", stroke: "white", "stroke-width": 10, "stroke-linejoin": "round" }, base), mk);
    const tC = sv("text", Object.assign({ fill: "black" }, base), mk);
    sv("rect", { x: 0, y: 0, width: 1920, height: 1080, fill: "#fff", mask: `url(#nlo${n})` }, svg);
    const tF = sv("text", Object.assign({ fill: "#000", "fill-opacity": 0.52 }, base), svg);
    // the baseline of a box whose line height is the font's own (Figma auto): top + (box h - (asc + desc)) / 2 + asc
    const ctx = document.createElement("canvas").getContext("2d");
    const place = () => {
      ctx.font = `${size}px LuckiestGuy`;
      const m = ctx.measureText(s);
      const asc = m.fontBoundingBoxAscent, desc = m.fontBoundingBoxDescent;
      const y = box[1] + (box[3] - (asc + desc)) / 2 + asc;
      for (const t of [tS, tC, tF]) { t.textContent = s; t.setAttribute("x", f2(box[0])); t.setAttribute("y", f2(y)); }
    };
    place();
    document.fonts.ready.then(place);
    return svg;
  }
  const mctx = document.createElement("canvas").getContext("2d");
  const widthLG = (s, size) => { mctx.font = `${size}px LuckiestGuy`; return mctx.measureText(s).width; };

  // ---------------------------------------------------------------- ink helpers (from hud.js / missions.js)
  function rng(seed) { let s = Math.floor(seed) % 2147483647; if (s <= 0) s += 2147483646; return () => { s = (s * 48271) % 2147483647; return s / 2147483647; }; }
  function blobPath(r, seed = 1, bumps = 7, wobble = 0.16, n = 28) {
    const next = rng(seed * 97 + 13), ph = next() * Math.PI * 2, ph2 = next() * Math.PI * 2, pts = [];
    for (let i = 0; i < n; i++) { const a = (i / n) * Math.PI * 2, k = 1 + wobble * Math.sin(a * bumps + ph) + wobble * 0.5 * Math.sin(a * (bumps + 3) + ph2) + (next() - 0.5) * wobble * 0.5; pts.push([Math.cos(a) * r * k, Math.sin(a) * r * k]); }
    let d = `M${pts[0][0].toFixed(2)},${pts[0][1].toFixed(2)}`;
    for (let i = 0; i < n; i++) { const p0 = pts[(i - 1 + n) % n], p1 = pts[i], p2 = pts[(i + 1) % n], p3 = pts[(i + 2) % n]; d += `C${(p1[0] + (p2[0] - p0[0]) / 6).toFixed(2)},${(p1[1] + (p2[1] - p0[1]) / 6).toFixed(2)} ${(p2[0] - (p3[0] - p1[0]) / 6).toFixed(2)},${(p2[1] - (p3[1] - p1[1]) / 6).toFixed(2)} ${p2[0].toFixed(2)},${p2[1].toFixed(2)}`; }
    return d + "Z";
  }
  const WIPE_D = blobPath(1, 3, 8, 0.12, 36), SPLAT_D = blobPath(1, 5, 7, 0.2, 30);
  function dropsList(count, seed, o = {}) {
    const next = rng(seed), arc = o.arc || Math.PI * 2, span = arc / count, first = (o.dir || 0) - (arc < 6.2 ? arc / 2 : 0) + (arc < 6.2 ? 0 : next() * span), out = [];
    for (let i = 0; i < count; i++) out.push({ ang: first + span * (i + 0.5) + (next() - 0.5) * span * 0.6, dist: lerp(o.d0 || 0.6, o.d1 || 1.4, next()), size: lerp(o.s0 || 4, o.s1 || 9, next()), hold: 0.25 + next() * 0.2 });
    return out;
  }
  function dropAt(d, tt, R) {
    if (tt < 0 || tt > d.hold + 0.25) return null;
    const slow = Math.exp(-14 * tt), r = R * (0.5 + d.dist * (1 - slow)), st = 1 + 1.4 * slow;
    let a = 1, g = tt < 0.05 ? lerp(0.5, 1, tt / 0.05) : 1;
    if (tt > d.hold) { const q = clamp((tt - d.hold) / 0.25); a = 1 - q; g *= 1 - 0.5 * q; }
    return { x: Math.cos(d.ang) * r, y: Math.sin(d.ang) * r, w: d.size * g * st, h: (d.size * g) / Math.sqrt(st), rot: (d.ang * 180) / Math.PI, a };
  }
  function popScale(t) { // the press pop 0.93 -> 1.06 -> 1 in 0.26 s (PLAY's, HudMotion.press)
    if (t <= 0 || t >= 0.26) return 1;
    if (t < 0.05) return lerp(1, 0.93, E.outQuart(t / 0.05));
    if (t < 0.12) return lerp(0.93, 1.06, E.outQuart((t - 0.05) / 0.07));
    return lerp(1.06, 1, E.outCubic((t - 0.12) / 0.14));
  }
  // a band through a mask: background position for u (0 = off the left, 1 = off the right)
  const BAND = (a) => `linear-gradient(110deg, rgba(255,255,255,0) 0%, rgba(255,255,255,0) 40%, rgba(255,255,255,${a * 0.7}) 46%, rgba(255,255,255,${a}) 50%, rgba(255,255,255,${a * 0.7}) 54%, rgba(255,255,255,0) 60%, rgba(255,255,255,0) 100%)`;
  const bandAt = (e, u) => { e.style.backgroundPosition = `${f2(lerp(100, 0, u))}% 0`; };

  // ---------------------------------------------------------------- the motion numbers (PLAN §15.6)
  const M = (NL.M = {
    // Q1-Q7: the quest rows (HudQuests.Motion; the Missions Panel's pace)
    open: { delay: 0.55, slide: 0.30, from: -400, firstRow: 0.18, rowGap: 0.035, row: 0.16, rowDrop: 10, rowFrom: 0.85, bar: 0.40, barDelay: 0.10, gift: 0.24, giftAt: 0.10 },
    quick: { from: 0.15, d: 0.26 },
    exit: { d: 0.22, to: -400 },
    progress: { d: 0.45, flash: 0.30, pop: 1.2, popD: 0.20 },
    complete: { fill: 0.30, flashAt: 0.30, flash: 0.40, punchAt: 0.30, punch: 0.20, grow: 1.04, drops: 8, settle: 0.9, wiggle: 8, wiggleD: 0.45 },
    reorder: { glide: 0.38, out: 0.22, inDelay: 0.18, slideOut: -40 },
    reset: { dry: 0.22, gap: 0.04, shrink: 0.9, newAt: 0.40 },
    hover: { in: 0.18, out: 0.16, grow: 1.03, lift: 2, shine: 0.35, shineA: 0.4 },
    splat: { r: 26, hold: 0.9, dry: 0.4 },
    flash: 0.45,
    // the green PLAY (today's PLAY motion, Motion.Play): hover +6 % and 4 px up; a press pops 0.93 -> 1.06 -> 1; a breath
    // +1.2 % every 2.2 s; one shine pass (0.8 s, 28 %) every 2 s through the plate's own shape
    play: { grow: 1.06, lift: 4, hoverIn: 0.18, hoverOut: 0.16, breath: 0.012, breathPeriod: 2.2, shineEvery: 2.0, shineD: 0.8, shine: 0.28 },
    // the coins: count-up 0.6 s + x1.1 punch, the coin flips twice (0.7 s), "+N" rises 30 px (1.3 s); + tiles shine every 8 s
    coins: { count: 0.6, punch: 1.1, flip: 0.7, plusUp: 30, plusD: 1.3, shineEvery: 8, shineD: 0.6 },
    // UiScreens.OpenWipe at the menus' 3x (wipe-speed)
    wipe: { cover: 0.62 / 3, hold: 0.12, hole: 0.95 / 3 },
  });
  const C = (NL.C = {
    glow: "#FF4FA3", bar: "#7BE7F2", tag: "#AAA4AB", playInk: "#04FF98", coin: "#FFC928", gem: "#3FD2FF", label: "#E8F4FF", lime: "#B2F02C", pink: "#FE007F",
  });

  // ---------------------------------------------------------------- data (the Missions Panel's sample player)
  NL.sample = () => ({
    daily: [
      { id: "splat", text: "Splat 15 enemies", done: 15, goal: 15 },
      { id: "turf", text: "Ink 1,000p of turf", done: 135, goal: 1000 },
      { id: "head", text: "Get 5 head-hit splats", done: 4, goal: 5 },
      { id: "dmg", text: "Deal 2,500 damage", done: 63, goal: 2500 },
      { id: "coins", text: "Earn 500 coins from rounds", done: 120, goal: 500 },
      { id: "pad", text: "Bounce off a jump pad 10 times", done: 4, goal: 10 },
      { id: "d3", text: "Complete 3 daily challenges", done: 0, goal: 3 },
    ],
    weekly: [
      { id: "tdm", text: "Win 2 Team Deathmatch rounds", done: 2, goal: 2, claimed: true },
      { id: "wturf", text: "Ink 3,000p of turf", done: 1050, goal: 3000 },
      { id: "assist", text: "Get 20 assists", done: 3, goal: 20 },
      { id: "w3", text: "Complete all 3 weekly quests", done: 1, goal: 3 },
    ],
  });
  // a fresh start (the quests the Figma frame shows)
  NL.fresh = () => ({
    daily: [
      { id: "win15", text: "Get 15 wins", done: 1, goal: 15 },
      { id: "assist10", text: "Get 10 assists", done: 0, goal: 10 },
      { id: "d3", text: "Complete 3 daily challenges", done: 0, goal: 3 },
    ],
    weekly: [{ id: "wwin15", text: "Win 15 rounds", done: 1, goal: 15 }],
  });
  NL.newDailies = () => [
    { id: "n1", text: "Win 2 rounds", done: 0, goal: 2 },
    { id: "n2", text: "Swim 1,000 studs as a squid", done: 0, goal: 1000 },
    { id: "n3", text: "Use your special 5 times", done: 0, goal: 5 },
    { id: "n5", text: "Capture 2 flags", done: 0, goal: 2 },
    { id: "d3b", text: "Complete 3 daily challenges", done: 0, goal: 3 },
  ];
  const pct = (NL.pct = (q) => (q.goal > 0 ? clamp(q.done / q.goal) : 0));
  // ★ D28 / D29 (the Missions Panel's rule): finished on top (unclaimed before claimed), then %, fewest left, the page's order
  NL.rank = (list) => list.map((q, i) => ({ q, i })).sort((a, b) => {
    const pa = pct(a.q), pb = pct(b.q);
    if (pb !== pa) return pb - pa;
    if (pa >= 1 && !!a.q.claimed !== !!b.q.claimed) return a.q.claimed ? 1 : -1;
    const la = a.q.goal - a.q.done, lb = b.q.goal - b.q.done;
    return la !== lb ? la - lb : a.i - b.i;
  }).map((x) => x.q);
  // the three rows: the 2 best dailies, then the best weekly (a side with too few fills from the other)
  NL.pick = (data) => {
    const d = NL.rank(data.daily).map((q) => Object.assign({ kind: "DAILY" }, q)), w = NL.rank(data.weekly).map((q) => Object.assign({ kind: "WEEKLY" }, q));
    let nd = Math.min(2, d.length); const nw = Math.min(3 - nd, w.length); nd = Math.min(3 - nw, d.length);
    return d.slice(0, nd).concat(w.slice(0, nw));
  };
  const short = (n) => { n = Math.max(0, Math.floor(n + 1e-6)); if (n >= 1e6) return (n / 1e6).toFixed(1).replace(/\.0$/, "") + "M"; if (n >= 1e4) return (n / 1e3).toFixed(1).replace(/\.0$/, "") + "K"; return n.toLocaleString("en-US"); };
  NL.countText = (done, goal) => short(Math.min(done, goal)) + "/" + short(goal);

  // ---------------------------------------------------------------- quest geometry (design px of the frame)
  const ROW = { w: 315.84, h: 85.44, x: 42 };
  const ROW_CX = 42 + ROW.w / 2;
  const SLOTS = [417.5 + ROW.h / 2, 515 + ROW.h / 2, 612 + ROW.h / 2]; // row centres
  const slotY = (s) => { const i = clamp(Math.floor(s), 1, 3), j = clamp(i + 1, 1, 3), f = clamp(s - i); return lerp(SLOTS[i - 1], SLOTS[j - 1], f); };
  const BLOCK_TOP = 382, BLOCK_BOTTOM = 710, TEXT_ROOM = 255, COUNT_LEFT = 300, COUNT_RIGHT = 334, TRACK_X = 79;
  // HudQuests.place: the block's top on screen and its scale (px per design px)
  NL.placeQuests = (info) => {
    const { W, H, I, u, m, device, coinsTop, size = 1.25, phoneSize = 1.45 } = info;
    const phone = device === "phone", touch = device === "phone" || device === "tablet";
    let s = u * m * (phone ? phoneSize : size);
    if (touch) s = Math.max(s, (44 * info.pt) / ROW.h);
    const band0 = I.t + 64 * Math.max(1, u), band1 = coinsTop - 24 * u;
    let need = (BLOCK_BOTTOM - BLOCK_TOP) * s;
    if (band1 - band0 > 0 && need > band1 - band0) { s = (band1 - band0) / (BLOCK_BOTTOM - BLOCK_TOP); need = band1 - band0; }
    const mid = I.t + (H - I.t - I.b) / 2;
    let top = mid + (BLOCK_TOP - 540) * s;
    top = clamp(top, band0, Math.max(band0, band1 - need));
    return { s, top, bottom: top + need, x: I.l, phone };
  };

  // ================================================================ the Quest Progress (one per lobby)
  class QuestPanel {
    constructor(lobby, parent, data) {
      this.lobby = lobby;
      this.data = data;
      this.g = el("div", "nl-sub", parent); // motion group: slide / quick pop / exit about the panel centre
      this.g.style.transformOrigin = "200px 553px";
      this.slide = K.val(0); this.pop = K.val(1); this.a = K.val(1);
      this.rowLayer = el("div", "nl-sub", this.g);
      this.gift = img(this.g, A + "gift_icon.png", [19, 382, 61.5, 60]);
      this.gift.style.transformOrigin = `${19 + 30.72}px ${382 + 29.76}px`;
      this.fxSvg = sv("svg", { class: "nl-svg", width: 1920, height: 1080, viewBox: "0 0 1920 1080" }, this.g);
      this.giftAt = -100; this.wiggleAt = -100;
      this.rows = new Map(); this.dying = []; this.fx = [];
      this.hov = [K.val(0), K.val(0), K.val(0)]; this.hoverAt = [-100, -100, -100]; this.pressAt = [-100, -100, -100];
      this.seen = {}; this.opened = false; this.syncAt = null;
      this.placeAll();
    }
    makeRow(q, slot) {
      const r = { q, slot: K.val(slot), p: K.val(pct(q)), inAt: -100, outAt: null, dryAt: null, flashAt: -100, doneAt: -100, completing: false, burst: true, splatAt: -100 };
      const e = el("div", "nl-row", this.rowLayer); r.e = e;
      e.style.transformOrigin = `${ROW_CX}px ${SLOTS[0]}px`;
      // the click splat: behind the card, at its LEFT end, the row's own pink
      r.splatSvg = sv("svg", { class: "nl-svg", width: 1920, height: 1080, viewBox: "0 0 1920 1080" }, e);
      r.splat = sv("path", { d: SPLAT_D, fill: C.glow, opacity: 0 }, r.splatSvg);
      img(e, A + "quest_card.png", [14, 387.5, 372, 141.5]);
      r.shine = masked(e, A + "quest_shape_mask.png", [42, 417.5, 315.84, 85.44], BAND(1));
      css(r.shine, { backgroundSize: "300% 100%", opacity: M.hover.shineA, display: "none" });
      r.flash = masked(e, A + "quest_shape_mask.png", [42, 417.5, 315.84, 85.44], "#fff");
      css(r.flash, { opacity: 0 });
      // DAILY / WEEKLY: turned -90° on the strip, centred on the row
      r.tag = txt(e, q.kind, [60.5 - 40, SLOTS[0] - 7.5, 80, 15], 15, C.tag, { align: "center" });
      css(r.tag, { transform: "rotate(-90deg)", transformOrigin: `400px 7.5px` });
      r.text = txt(e, q.text, [77, 436.8, TEXT_ROOM, 20], 19.53, "#fff");
      css(r.text, { maxWidth: TEXT_ROOM + "px", overflow: "hidden", textOverflow: "ellipsis" });
      r.track = el("div", "", e); css(r.track, { position: "absolute", left: TRACK_X + "px", top: "467.4px", height: "8.6px", background: "#2E3034", borderRadius: "1px" });
      r.fill = el("div", "", e); css(r.fill, { position: "absolute", left: TRACK_X + "px", top: "467.4px", height: "8.6px", background: "linear-gradient(#E3FDFF, #7BE7F2)", borderRadius: "1px" });
      r.count = txt(e, "", [COUNT_LEFT, 468.3, 60, 16], 16.09, "#fff");
      this.setTexts(r, q);
      return r;
    }
    setTexts(r, q) {
      r.q = q;
      r.tag.textContent = q.kind;
      r.text.textContent = q.text;
      const w = widthLG(q.text, 19.53);
      r.text.style.fontSize = (w > TEXT_ROOM ? Math.max(13, (19.53 * TEXT_ROOM) / w) : 19.53) + "px";
      const ct = NL.countText(q.done, q.goal);
      if (r.ct !== ct) {
        r.ct = ct; r.count.textContent = ct;
        const cw = widthLG(ct, 16.09);
        const left = Math.min(COUNT_LEFT, COUNT_RIGHT - cw);
        r.count.style.left = left + "px";
        r.trackW = Math.max(40, left - 8.8 - TRACK_X);
        r.track.style.width = r.trackW + "px";
        r.count.style.transformOrigin = `${cw / 2}px 8px`;
      }
    }
    list() { return NL.pick(this.data); }
    placeAll() {
      const want = this.list(), keep = new Set();
      want.forEach((q, i) => {
        keep.add(q.id);
        let r = this.rows.get(q.id);
        if (!r) { r = this.makeRow(q, i + 1); this.rows.set(q.id, r); }
        this.setTexts(r, q); r.slot.set(i + 1); r.p.set(pct(q)); r.inAt = -100;
      });
      for (const [id, r] of this.rows) if (!keep.has(id)) { r.e.remove(); this.rows.delete(id); }
    }
    // Q1: the panel lands with the lobby's opening; the bars fill from what was last seen
    open(t) {
      K.at(t, () => {
        this.placeAll();
        const O = M.open, t0 = t + O.delay;
        this.slide.set(O.from); this.slide.to(0, O.slide * 1000, E.outQuart, O.delay * 1000);
        this.pop.set(1); this.a.set(1);
        const rows = [...this.rows.values()].sort((a, b) => a.slot.b - b.slot.b);
        rows.forEach((r, i) => {
          const at = t0 + O.firstRow + i * O.rowGap;
          r.inAt = at;
          const from = this.seen[r.q.id] || 0, p = pct(r.q);
          r.p.set(Math.min(from, p));
          if (p >= 1 && from < 1) { r.completing = true; r.doneAt = at + O.row; r.burst = false; K.at(at + O.row, () => r.p.to(1, M.complete.fill * 1000, "inOutCubic")); }
          else { r.completing = false; r.burst = true; K.at(at + O.barDelay, () => r.p.to(p, O.bar * 1000, "outCubic")); }
          this.seen[r.q.id] = p;
        });
        this.giftAt = t0 + O.firstRow + O.giftAt;
        this.opened = true;
      });
    }
    quick(t) {
      K.at(t, () => { this.slide.set(0); this.pop.set(M.quick.from); this.pop.to(1, M.quick.d * 1000, E.outBack); });
    }
    exit(t) { K.at(t, () => this.slide.to(M.exit.to, M.exit.d * 1000, "inCubic")); }
    find(id) { for (const sec of ["daily", "weekly"]) { const q = this.data[sec].find((x) => x.id === id); if (q) return q; } return null; }
    // Q4 / Q5 then Q6: a quest's progress changes while it shows
    setProgress(id, value, t) {
      K.at(t, () => {
        const q = this.find(id); if (!q) return;
        q.done = value;
        let wait = 0;
        for (const r of this.rows.values()) {
          const qq = this.find(r.q.id); if (!qq) continue;
          const old = this.seen[r.q.id] ?? r.p.v, nw = pct(qq);
          this.setTexts(r, Object.assign({ kind: r.q.kind }, qq));
          if (nw >= 1 && old < 1) { r.p.to(1, M.complete.fill * 1000, "inOutCubic"); r.completing = true; r.doneAt = t; r.burst = false; wait = Math.max(wait, M.complete.settle); }
          else if (nw < 1 && Math.abs(nw - old) > 1e-6) { r.p.to(nw, M.progress.d * 1000, "outCubic"); r.flashAt = t; wait = Math.max(wait, M.progress.d + 0.05); }
          this.seen[r.q.id] = nw;
        }
        this.syncAt = t + wait;
      });
    }
    sync(t) {
      const want = this.list(), keep = new Set(want.map((q) => q.id));
      let left = false;
      for (const [id, r] of this.rows) if (!keep.has(id)) { r.outAt = t; left = true; this.rows.delete(id); this.dying.push(r); }
      want.forEach((q, i) => {
        let r = this.rows.get(q.id);
        if (r) { this.setTexts(r, q); if (Math.abs(r.slot.b - (i + 1)) > 1e-6) r.slot.to(i + 1, M.reorder.glide * 1000, "outCubic"); }
        else {
          r = this.makeRow(q, i + 1); this.rows.set(q.id, r);
          const at = t + (left ? M.reorder.inDelay : 0);
          r.inAt = at; r.p.set(0);
          K.at(at + M.open.barDelay, () => r.p.to(pct(q), M.open.bar * 1000, "outCubic"));
          this.seen[q.id] = pct(q);
        }
      });
    }
    // Q7: a new day: the dailies dry, the new ones drop in with empty bars (the weekly glides to its slot)
    newDay(list, t) {
      K.at(t, () => {
        let i = 0;
        for (const [id, r] of this.rows) if (r.q.kind === "DAILY") { r.dryAt = t + i * M.reset.gap; i++; this.rows.delete(id); this.dying.push(r); }
        this.data.daily = list;
        this.list().forEach((q, k) => {
          let r = this.rows.get(q.id);
          if (r) { K.at(t + M.reset.newAt, () => r.slot.to(k + 1, M.reorder.glide * 1000, "outCubic")); return; }
          r = this.makeRow(q, k + 1); this.rows.set(q.id, r);
          const at = t + M.reset.newAt + 0.06 + k * M.open.rowGap;
          r.inAt = at; r.p.set(0);
          K.at(at + M.open.barDelay, () => r.p.to(pct(q), M.open.bar * 1000, "outCubic"));
          this.seen[q.id] = pct(q);
        });
      });
    }
    hover(slot, on, t) { K.at(t, () => { const v = this.hov[slot - 1]; if (on) { v.to(1, M.hover.in * 1000, "outCubic"); this.hoverAt[slot - 1] = t; } else v.to(0, M.hover.out * 1000, "outCubic"); }); }
    press(slot, t) { K.at(t, () => { this.pressAt[slot - 1] = t; for (const r of this.rows.values()) if (Math.round(r.slot.b) === slot) r.splatAt = t; }); }
    rowEl(slot) { for (const r of this.rows.values()) if (Math.round(r.slot.b) === slot) return r.e.querySelector(".nl-img"); return null; }
    burstAt(x, y, t) { this.fx.push({ at: t, x, y, drops: dropsList(M.complete.drops, Math.round(x * 7 + y * 3 + t * 13), { d0: 0.8, d1: 1.6 }) }); }
    renderRow(r, t) {
      const O = M.open, Cm = M.complete, H = M.hover;
      const it = t - r.inAt;
      if (it < 0) { r.e.style.display = "none"; return true; }
      // (as HudQuests: rows move by scale and position only; no transparency on the rows themselves)
      let sc = 1, dx = 0, dy = 0;
      const ia = E.outCubic(u01(it, O.row));
      sc *= lerp(O.rowFrom, 1, ia); dy -= O.rowDrop * (1 - ia);
      if (r.outAt !== null) { const q = u01(t - r.outAt, M.reorder.out); if (q >= 1) return false; dx += M.reorder.slideOut * E.inCubic(q); sc *= lerp(1, 0.6, E.inCubic(q)); }
      if (r.dryAt !== null && t >= r.dryAt) { const q = u01(t - r.dryAt, M.reset.dry); if (q >= 1) return false; sc *= lerp(1, M.reset.shrink, q) * (1 - 0.9 * E.inCubic(q)); }
      const slot = clamp(Math.round(r.slot.b), 1, 3);
      const h = r.outAt === null && r.dryAt === null ? this.hov[slot - 1].v : 0;
      sc *= (1 + (H.grow - 1) * h) * popScale(t - this.pressAt[slot - 1]);
      dy -= H.lift * h;
      let flash = 0;
      const ft = t - r.flashAt;
      if (ft >= 0 && ft < M.progress.flash) flash = 0.5 * (1 - ft / M.progress.flash);
      if (r.completing) {
        const d = t - r.doneAt, pt = d - Cm.punchAt;
        if (pt >= 0 && pt < Cm.punch) sc *= lerp(Cm.grow, 1, E.outCubic(pt / Cm.punch));
        const fl = d - Cm.flashAt;
        if (fl >= 0 && fl < Cm.flash) flash = Math.max(flash, 1 - fl / Cm.flash);
        if (pt >= 0 && !r.burst) { r.burst = true; this.wiggleAt = t; this.burstAt(TRACK_X + r.trackW, slotY(r.slot.v) + 54.2 - ROW.h / 2, t); }
        if (d > Cm.settle) r.completing = false;
      }
      const y = slotY(r.slot.v);
      r.e.style.display = "block";
      r.e.style.transform = `translate(${f2(dx)}px, ${f2(y - SLOTS[0] + dy)}px) scale(${Math.max(sc, 0.001).toFixed(4)})`;
      const p = clamp(r.p.v);
      r.fill.style.width = f2(r.trackW * p) + "px";
      r.fill.style.display = r.trackW * p > 0.3 ? "block" : "none";
      r.count.style.transform = ft >= 0 && ft < M.progress.popD ? `scale(${lerp(M.progress.pop, 1, E.outCubic(ft / M.progress.popD)).toFixed(3)})` : "none";
      // the shine: one pass per hover
      const st = t - this.hoverAt[slot - 1], su = u01(st, H.shine), on = h > 0 && st >= 0 && su < 1;
      r.shine.style.display = on ? "block" : "none";
      if (on) bandAt(r.shine, E.outQuad(su));
      r.flash.style.opacity = (M.flash * flash).toFixed(3);
      // the splat at the left end
      const lt = t - r.splatAt, shown = lt >= 0 && lt < M.splat.hold + M.splat.dry;
      if (shown) {
        let k = lt < 0.08 ? lerp(0, 1.15, E.outQuart(lt / 0.08)) : lt < 0.18 ? lerp(1.15, 1, E.outCubic((lt - 0.08) / 0.1)) : 1, a = 1;
        if (lt > M.splat.hold) { const q = u01(lt - M.splat.hold, M.splat.dry); a = 1 - q; k *= 1 - 0.15 * q; }
        r.splat.setAttribute("transform", `translate(${ROW.x},${SLOTS[0]}) rotate(-18) scale(${f2(M.splat.r * k)})`);
        r.splat.setAttribute("opacity", a.toFixed(3));
      } else r.splat.setAttribute("opacity", 0);
      return true;
    }
    render(t) {
      if (this.syncAt !== null && t >= this.syncAt) { this.syncAt = null; this.sync(t); }
      this.g.style.transform = `translate(${f2(this.slide.v)}px, 0px) scale(${this.pop.v.toFixed(4)})`;
      this.g.style.opacity = this.a.v.toFixed(3);
      this.g.style.display = this.slide.v > M.open.from + 1 ? "block" : "none";
      for (const [id, r] of this.rows) if (!this.renderRow(r, t)) { r.e.remove(); this.rows.delete(id); }
      this.dying = this.dying.filter((r) => { if (this.renderRow(r, t)) return true; r.e.remove(); return false; });
      // the gift: pops in after the first row, wiggles on a finish
      const gt = t - this.giftAt;
      const gs = gt < 0 ? 0 : E.outBack(u01(gt, M.open.gift));
      let rot = 0;
      const wt = t - this.wiggleAt;
      if (wt >= 0 && wt < M.complete.wiggleD) { const q = wt / M.complete.wiggleD; rot = M.complete.wiggle * Math.sin(q * Math.PI * 4) * (1 - q); }
      this.gift.style.transform = `rotate(${f2(rot)}deg) scale(${Math.max(gs, 0.001).toFixed(4)})`;
      this.gift.style.display = gt >= 0 && this.rows.size > 0 ? "block" : "none";
      // the finish drops (cyan, from the bar's end)
      this.fxSvg.replaceChildren();
      this.fx = this.fx.filter((f) => t - f.at < 0.8);
      for (const f of this.fx) for (const d of f.drops) {
        const q = dropAt(d, t - f.at, 22); if (!q) continue;
        sv("ellipse", { cx: 0, cy: 0, rx: f2(q.w / 2), ry: f2(q.h / 2), fill: C.bar, opacity: q.a.toFixed(3), transform: `translate(${f2(f.x + q.x)},${f2(f.y + q.y)}) rotate(${f2(q.rot)})` }, this.fxSvg);
      }
    }
  }

  // ================================================================ the Matching Bar (Luckiest Guy; B1 land, B2 search, B4 cancel)
  class Banner {
    constructor(parent) {
      this.g = el("div", "nl-sub", parent);
      this.g.style.transformOrigin = "961px 168px";
      this.k = K.val(0); this.a = K.val(0); this.shake = K.val(0);
      img(this.g, A + "matching_pill.png", [699.26, 103.95, 441, 129]);
      this.card = el("div", "nl-sub", this.g);
      img(this.card, P + "mm2_card.png", [706.2, 111, 177.5, 115.1]);
      outlineTxt(this.card, "1v1", [763, 144, 85, 60], 60, { ls: -0.58 });
      this.chr = img(this.g, P + "mm2_character.png", [661, 77, 130.6, 120.6]);
      img(this.g, A + "matching_panel_plate.png", [868.83, 111.28, 264, 114.5]);
      img(this.g, P + "mm2_hourglass.png", [903, 138.6, 17, 21]);
      this.status = txt(this.g, "Matching...", [928, 137, 159, 30], 30, "#fff", { ls: 0.1 });
      this.clock = txt(this.g, "0:00", [949, 177, 81, 40], 40, "#fff", { align: "center", ls: 0.82 });
      this.clock.style.transformOrigin = "400px 20px";
      this.cancel = el("div", "nl-sub", this.g);
      this.cancel.style.transformOrigin = "1168px 165px";
      img(this.cancel, A + "matching_cancel_base.png", [1092, 89, 152, 152]);
      this.x = txt(this.cancel, "X", [1141, 138, 53.1, 86.2], 85, "#fff", { shadow: "0 1.65px 0 rgba(90, 6, 32, .4)" });
      this.landAt = null; this.cancelAt = null; this.startAt = 0; this.hoverX = K.val(0);
    }
    land(t) { K.at(t, () => { this.landAt = t; this.cancelAt = null; this.startAt = t; this.k.set(0.2); this.k.to(1.12, 140, E.outQuart); this.k.to(1, 180, "outCubic", 140); this.a.set(0); this.a.to(1, 120, "linear"); }); }
    cancelPress(t) { K.at(t, () => { this.cancelAt = t; this.shake.play((p) => 9 * Math.sin(p * Math.PI * 2 * 5.2) * (1 - p), 400); this.k.to(0.8, 220, "inCubic", 850); this.a.to(0, 200, "linear", 850); }); }
    render(t) {
      if (this.landAt === null) { this.g.style.display = "none"; return; }
      this.g.style.display = this.a.v > 0.001 ? "block" : "none";
      this.g.style.transform = `translate(${f2(this.shake.v)}px, 0px) scale(${this.k.v.toFixed(4)})`;
      this.g.style.opacity = this.a.v.toFixed(3);
      const lt = t - this.landAt;
      // the character rises out of the card, the card slides in (B1)
      const cu = E.outCubic(u01(lt - 0.18, 0.25)), ch = E.outBack(u01(lt - 0.26, 0.32));
      this.card.style.transform = `translate(${f2(-30 * (1 - cu))}px, 0px)`;
      this.card.style.opacity = cu.toFixed(3);
      this.chr.style.transform = `translate(0px, ${f2(26 * (1 - ch))}px)`;
      this.chr.style.opacity = clamp(ch * 1.5).toFixed(3);
      const xs = E.outBack(u01(lt - 0.48, 0.3));
      this.cancel.style.transform = `scale(${Math.max(xs, 0.001).toFixed(4)})`;
      this.x.style.transform = `rotate(${f2(-90 * (1 - E.outBack(u01(lt - 0.48, 0.3))))}deg)`;
      this.x.style.transformOrigin = "26.5px 43px";
      // B2: "MATCHING" + 1-3 dots, the clock m:ss (a x1.12 punch each second); `fixed` = Figma's sample (the check)
      if (this.fixed) {
        this.status.textContent = "Matching...";
        this.clock.textContent = "0:45";
        this.clock.style.transform = "none";
      } else if (this.cancelAt === null) {
        const secs = Math.max(0, Math.floor(lt));
        this.status.textContent = "Matching" + ".".repeat(1 + (secs % 3));
        this.status.style.color = "#fff";
        this.clock.textContent = `${Math.floor(secs / 60)}:${String(secs % 60).padStart(2, "0")}`;
        const fr = lt - secs;
        this.clock.style.transform = `scale(${(fr < 0.15 && lt > 1 ? lerp(1.12, 1, E.outCubic(fr / 0.15)) : 1).toFixed(3)})`;
      } else {
        this.status.textContent = "Cancelled";
        this.status.style.color = "#FF4F6D";
      }
    }
  }

  // ================================================================ the lobby
  // o: { x, y, W, H, device: pc | tv | tablet | phone, pt (canvas px per point), bg, data, open (at rest), coins, gems }
  class Lobby {
    constructor(parent, o) {
      this.o = o = Object.assign({ x: 0, y: 0, W: 1920, H: 1080, device: "pc", pt: 1, bg: "lobby_fixed.jpg", open: true, coins: 14250, gems: 120, quests: true, party: true, figma: false }, o);
      const W = o.W, H = o.H, dev = o.device, pt = o.pt;
      this.root = el("div", "nl-root", parent);
      css(this.root, { left: o.x + "px", top: o.y + "px", width: W + "px", height: H + "px" });
      const bg = el("img", "nl-bg", this.root); bg.src = o.bg.includes("/") ? o.bg : BG + o.bg;
      if (!o.figma) { const scrim = el("div", "nl-scrim", this.root); scrim.style.height = H * 0.3 + "px"; }
      this.inset = dev === "phone" ? { l: 47 * pt, r: 47 * pt, t: 0, b: 21 * pt } : dev === "tablet" ? { l: 0, r: 0, t: 0, b: 20 * pt } : dev === "tv" ? { l: 0.05 * W, r: 0.05 * W, t: 0.05 * H, b: 0.05 * H } : { l: 0, r: 0, t: 0, b: 0 };
      const I = this.inset;
      this.u = (H - (dev === "tv" ? I.t + I.b : 0)) / 1080;
      this.m = dev === "tv" ? 1.12 : 1;
      const u = this.u, m = this.m;
      // Figma check: every size 1, no drop (the frame as drawn)
      const F = o.figma;
      const kBottom = F ? 1 : dev === "phone" ? 1.5 : 1.25, kCur = F ? 1 : 0.8 * (dev === "phone" ? 1.4 : 1), kTop = F ? 1 : 1;
      this.sec = {};
      const mk = (name, ax, ay, sx, sy, k, ox, oy) => {
        const g = el("div", "nl-g", this.root), s = u * k;
        g.style.transform = `translate(${f2(sx - ax * s)}px, ${f2(sy - ay * s)}px) scale(${s.toFixed(5)})`;
        const inner = el("div", "nl-sub", g);
        inner.style.transformOrigin = `${ox ?? ax}px ${oy ?? ay}px`;
        const sec = { g, inner, ax, ay, sx, sy, s, a: K.val(1), dx: K.val(0), dy: K.val(0), k: K.val(1) };
        this.sec[name] = sec; return sec;
      };
      const drop = F ? 0 : 14; // BottomDrop 18 at the bar's scale, as measured live
      const bot = H - I.b;
      // ---- the bottom row: the bar (x1.25 from the bottom centre), the green PLAY standing on it, the party beside it
      const bar = mk("bar", 960, 1080, W / 2, bot + drop * u * m, kBottom * m);
      masked(bar.inner, A + "hotbar_plate_white.png", [638.5, 953.96, 645.5, 97], "linear-gradient(rgba(23,27,45,0) 0%, rgba(23,27,45,.86) 42%, rgba(16,19,31,.97) 100%)");
      const TABS = [["icon_loadout", 648.9, "LOADOUT", [669, 1030, 76, 19]], ["icon_inventory", 773, "INVENTORY", [783, 1030, 96, 19]], ["icon_shop", 897, "SHOP", [933, 1030, 45, 19]], ["icon_gamemodes", 1021, "GAMEMODES", [1027, 1030, 104, 19]], ["icon_pass", 1145, "PASS", [1182, 1030, 42, 19]]];
      this.tabs = TABS.map(([icon, x, label, box]) => ({ icon: img(bar.inner, P + icon + ".png", [x, 956, 116.25, 78.2]), label: txt(bar.inner, label, box, 18.6, C.label, { align: "center" }) }));
      this.barFx = sv("svg", { class: "nl-svg", width: 1920, height: 1080, viewBox: "0 0 1920 1080" }, bar.inner);
      const play = mk("play", 960, 1080, W / 2, bot + drop * u * m, kBottom * m, 960.72, 880.28);
      this.playG = el("div", "nl-sub", play.inner); this.playG.style.transformOrigin = "960.72px 880.28px";
      this.playRim = img(this.playG, A + "play_rim.png", [804, 833, 313.5, 95]);
      img(this.playG, A + "play_plate.png", [815.7, 842.6, 290.5, 75.5]);
      this.playShine = masked(this.playG, A + "play_plate_mask.png", [815.7, 842.6, 290.5, 75.5], BAND(1));
      css(this.playShine, { backgroundSize: "300% 100%", opacity: M.play.shine, display: "none" });
      strokedTxt(this.playG, "PLAY", [911, 867, 100, 45], 45, "#fff", "#058A62", 4.5, { align: "center" });
      this.playH = K.val(0); this.playPressAt = -100; this.shineFrom = 0;
      if (o.party) {
        const party = mk("party", 960, 1080, W / 2, bot + drop * u * m, kBottom * m, 1185, 880);
        img(party.inner, P + "slot_me.png", [1127.44, 855.28, 60, 62]);
        img(party.inner, P + "slot_me_img.png", [1134.44, 857.28, 46, 46], { borderRadius: "6px" });
        this.invite = img(party.inner, P + "slot_inv.png", [1183.44, 855.28, 60, 62]);
      }
      // ---- coins / gems: x0.8 from the bottom-left (CurrencyScale; phones x1.4 of it)
      const cur = mk("currency", 0, 1080, I.l, bot, kCur * m, 170, 928);
      this.cur = {};
      const row = (name, y0, iconFile, iconBox, plusFile, amount) => {
        const g = el("div", "nl-sub", cur.inner);
        img(g, A + "pill.png", [64.3, y0 + 3.5, 172.5, 60]);
        const icon = img(g, P + iconFile, iconBox);
        icon.style.transformOrigin = `${iconBox[0] + iconBox[2] / 2}px ${iconBox[1] + iconBox[3] / 2}px`;
        const amt = txt(g, short(amount), [116, y0 + 15.9, 110, 35], 34.88, "#fff");
        amt.style.transformOrigin = `0px 17.5px`;
        const plus = img(g, A + plusFile, [252, y0 + 9, 54.5, 49]);
        const shine = masked(g, A + "plus_mask.png", [252, y0 + 9, 54.5, 49], BAND(0.9));
        css(shine, { backgroundSize: "300% 100%", display: "none" });
        const plusTxt = txt(g, "", [318, y0 + 15.9, 160, 35], 30, name === "coins" ? "#FFD84A" : "#7FE3FF");
        this.cur[name] = { g, icon, amt, plus, shine, plusTxt, value: amount, shown: K.val(amount), eventAt: -100, punchAt: -100, y0 };
      };
      row("coins", 856, "coin_icon.png", [41, 856, 60, 60], "coin_plus.png", o.coins);
      row("gems", 932, "gem_icon.png", [28, 926, 73.5, 73.5], "gem_plus.png", o.gems);
      this.coinsTop = bot - (1080 - 856) * u * m * kCur;
      // ---- top-right: status line + gear and the players list (x1.3), 1080p px
      const tr = mk("corner", 1920, 0, W - I.r, I.t, kTop * m);
      // the status line (StatusSize 1.25; Luckiest Guy since 2026-11-18, the user: "Change the fonts within the Lobby to be
      // Luckiest Guy"): Region · pin · ping · FPS · version, right-aligned where today's line ends (1745.4), Figma's gaps x1.25
      {
        const K5 = 1.25, CY = 81, grey = "rgba(201,203,207,.55)", green = "rgba(31,178,74,.75)";
        const parts = [["Version 0.41", 18.8, grey, 0], ["60 FPS", 21.1, green, 1.4], ["62ms", 21.1, grey, 5.3], [null, 0, 0, 24.7], ["Los Angeles", 16.3, grey, 10.8]];
        let right = 1745.4;
        parts.forEach(([s0, size, col, gap], i) => {
          right -= gap * K5;
          if (s0 === null) { const w = 12.5 * K5, h = 18.7 * K5; img(tr.inner, P + "pin.png", [right - w, CY - h / 2, w, h], { opacity: 0.55 }); right -= w; return; }
          const fs = size * K5, w = widthLG(s0, fs);
          txt(tr.inner, s0, [right - w, CY - fs / 2, w, fs], fs, col);
          right -= w;
          void i;
        });
      }
      const gear = el("div", "", tr.inner); css(gear, { position: "absolute", left: 1757.5 + "px", top: 50.5 + "px", width: "59px", height: "59px", borderRadius: "50%", background: "rgba(20,20,26,.9)", boxShadow: "0 2px 4px rgba(0,0,0,.35)" });
      img(gear, P + "tb_settings@4x.png", [11.5, 11.5, 36, 36]);
      const lb = el("div", "nl-sub", tr.inner); css(lb, { transformOrigin: "1920px 0px", transform: "translate(0px, 26px) scale(1.3)" });
      img(lb, P + "lb_head_bar.png", [1581.16, 75.08, 264, 42]);
      img(lb, P + "lb_trophy.png", [1784.14, 77, 34, 34]);
      img(lb, P + "lb_arrow.png", [1539.3, 76.7, 35, 42]);
      txt(lb, "PLAYERS [24 / 25]", [1596, 96 - 9, 200, 18], 18, "#fff");
      const ROWS = [["InkDasher", 14, "lb_row1_bar", 1581.16, 117.08, 264], ["SquidKid_7", 12, "lb_row2_bar", 1576.16, 160.08, 269], ["LiamBorn", 10, "you", 1548.16, 202.08, 342], ["TurfLord", 9, "lb_row4_bar", 1576.16, 246.08, 269], ["SplatQueen", 8, "lb_row5_bar", 1578.16, 287.08, 267]];
      const cys = [136, 179, 222, 265, 306];
      ROWS.forEach(([nm, w, bar2, x, y, wd], i) => {
        if (bar2 === "you") img(lb, P + "lb_you_bar.png", [x, y, wd, 44]); else img(lb, P + bar2 + ".png", [x, y, wd, 42]);
        const col = bar2 === "you" ? "#000" : "#fff";
        txt(lb, nm, [1596, cys[i] + 1 - 9, 200, 18], 18, col); txt(lb, String(w), [1791, cys[i] + 1 - 9, 20, 18], 18, col, { align: "center" });
      });
      // ---- the Matching Bar (top centre; shows while searching)
      const bn = mk("banner", 960, 0, W / 2, I.t, (dev === "phone" ? 1.25 : 1) * m);
      this.banner = new Banner(bn.inner);
      // ---- Roblox's own buttons (top-left, 44 pt)
      this.rbx = [];
      const x0 = I.l + 12 * pt, y0 = 12 * pt, hh = 44 * pt;
      if (!F) {
        const a1 = el("div", "nl-rbx", this.root); css(a1, { left: x0 + "px", top: y0 + "px", width: hh + "px", height: hh + "px", borderRadius: 12 * pt + "px" });
        a1.innerHTML = `<svg viewBox="0 0 44 44"><rect x="13" y="13" width="18" height="18" rx="2.5" transform="rotate(15 22 22)" fill="none" stroke="#fff" stroke-width="3.2"/><rect x="19.5" y="19.5" width="5" height="5" transform="rotate(15 22 22)" fill="#fff"/></svg>`;
        const a2 = el("div", "nl-rbx", this.root); css(a2, { left: x0 + hh + 8 * pt + "px", top: y0 + "px", width: 88 * pt + "px", height: hh + "px", borderRadius: 12 * pt + "px" });
        a2.innerHTML = `<svg viewBox="0 0 88 44"><path d="M14 14 h18 a3 3 0 0 1 3 3 v9 a3 3 0 0 1 -3 3 h-9 l-6 5 v-5 h-3 a3 3 0 0 1 -3 -3 v-9 a3 3 0 0 1 3 -3z" fill="none" stroke="#fff" stroke-width="2.6"/><circle cx="56" cy="22" r="2.6" fill="#fff"/><circle cx="64" cy="22" r="2.6" fill="#fff"/><circle cx="72" cy="22" r="2.6" fill="#fff"/></svg>`;
        this.rbx = [a1, a2];
      }
      // ---- the Quest Progress: left, QuestsSize 1.25 (phones 1.45, touch rows >= 44 pt), TV x1.12, clear of the coins
      if (o.quests) {
        const q = F ? { s: u, top: 382 * u, x: I.l } : NL.placeQuests({ W, H, I, u, m, device: dev, pt, coinsTop: this.coinsTop });
        this.questPlace = q;
        const qg = el("div", "nl-g", this.root);
        qg.style.transform = `translate(${f2(q.x)}px, ${f2(q.top - BLOCK_TOP * q.s)}px) scale(${q.s.toFixed(5)})`;
        this.sec.quests = { g: qg, inner: qg, s: q.s, a: K.val(1), dx: K.val(0), dy: K.val(0), k: K.val(1), panel: true };
        this.quests = new QuestPanel(this, qg, o.data || NL.sample());
      }
      // ---- overlays: a menu (stand-in still), the wipe, safe area, hit areas, focus ring
      this.page = el("img", "nl-page", this.root); this.pageA = K.val(0);
      this.wipeSvg = sv("svg", { class: "nl-svg", width: W, height: H, viewBox: `0 0 ${W} ${H}` }, this.root);
      this.WIPES = [];
      if (dev === "tv") { this.safe = el("div", "nl-safe", this.root); css(this.safe, { left: I.l + "px", top: I.t + "px", width: W - I.l - I.r + "px", height: H - I.t - I.b + "px" }); this.safeA = K.val(0); }
      this.hitLayer = el("div", "nl-sub", this.root); css(this.hitLayer, { width: W + "px", height: H + "px" }); this.hitA = K.val(0); this.hitDrawn = false;
      this.focusE = el("div", "nl-focus", this.root); this.focusA = K.val(0); this.focusOn = null; this.focusAt = -100;
      this.FX = [];
      this.visible = true;
      if (!o.open) { for (const k2 in this.sec) if (k2 !== "banner") this.sec[k2].a.set(0); if (this.quests) this.quests.slide.set(M.open.from); }
      else if (this.quests) { this.quests.placeAll(); this.quests.giftAt = -100; for (const r of this.quests.rows.values()) this.quests.seen[r.q.id] = pct(r.q); this.quests.opened = true; }
      K.onRender((t) => this.render(t));
    }
    // the full opening: the bar rises, PLAY stamps, the party and the coins slide in, the corner from the right; then the rows
    open(t) {
      for (const n of ["bar", "play", "party", "currency", "corner"]) if (this.sec[n]) this.sec[n].a.set(0);
      K.at(t, () => {
        const S = this.sec;
        S.bar.dy.set(40); S.bar.dy.to(0, 300, "outCubic"); S.bar.a.to(1, 200, "linear");
        if (S.party) { S.party.a.to(1, 200, "linear", 150); S.party.dy.set(24); S.party.dy.to(0, 300, "outCubic", 150); }
        S.play.k.set(1.2); S.play.k.to(1, 220, E.outBack, 150); S.play.a.to(1, 120, "linear", 150);
        S.currency.dx.set(-60); S.currency.dx.to(0, 300, "outCubic", 100); S.currency.a.to(1, 200, "linear", 100);
        S.corner.dx.set(60); S.corner.dx.to(0, 300, "outCubic", 100); S.corner.a.to(1, 200, "linear", 100);
        this.shineFrom = t + 1.2;
      });
      this.countFrom(t + 0.35);
      if (this.quests) this.quests.open(t);
    }
    // back from a menu: everything pops back (x0.15 -> 1, Back Out 0.26 s)
    quick(t) {
      K.at(t, () => { for (const n of ["bar", "play", "party", "currency", "corner"]) { const s = this.sec[n]; if (!s) continue; s.dx.set(0); s.dy.set(0); s.k.set(0.15); s.k.to(1, 260, E.outBack); s.a.set(0); s.a.to(1, 100, "linear"); } });
      if (this.quests) this.quests.quick(t);
    }
    exit(t) {
      K.at(t, () => {
        const S = this.sec;
        for (const n of ["bar", "play", "party"]) if (S[n]) { S[n].dy.to(60, 220, "inCubic"); S[n].a.to(0, 120, "linear", 100); }
        S.currency.dx.to(-80, 220, "inCubic"); S.currency.a.to(0, 120, "linear", 100);
        S.corner.dx.to(80, 220, "inCubic"); S.corner.a.to(0, 120, "linear", 100);
      });
      if (this.quests) this.quests.exit(t);
    }
    // coins count up from 0 on the opening
    countFrom(t) { K.at(t, () => { for (const k of ["coins", "gems"]) { const c = this.cur[k]; c.shown.set(0); c.shown.to(c.value, M.coins.count * 1000, "outCubic"); c.punchAt = t + M.coins.count; } }); }
    addCoins(n, t) { K.at(t, () => { const c = this.cur.coins; c.value += n; c.shown.to(c.value, M.coins.count * 1000, "outCubic"); c.eventAt = t; c.punchAt = t + M.coins.count; c.plusTxt.textContent = "+" + n.toLocaleString("en-US"); this.ring("currency", [71, 886], C.coin, t); }); }
    playHover(on, t) { K.at(t, () => this.playH.to(on ? 1 : 0, (on ? M.play.hoverIn : M.play.hoverOut) * 1000, "outCubic")); }
    playPress(t) { K.at(t, () => { this.playPressAt = t; this.ring("bar", [960.72, 880.28], C.playInk, t, 150, 12); }); }
    ring(sec, [x, y], color, t, R = 46, n = 8) { this.FX.push({ sec, x, y, color, at: t, R, drops: dropsList(n, Math.round(x + y + t * 100), { d0: 0.8, d1: 1.6 }) }); }
    // a menu opens over the lobby: the button's splat wipe (3x), the HUD leaves under it, the screen shows
    openMenu(src, t, fromEl, color = C.lime) {
      K.at(t, () => { this.page.src = src; });
      const w = M.wipe, at = t + 0.12;
      K.at(at, () => { const [x, y] = this.pointOf(fromEl); this.WIPES.push({ at, x, y, color }); });
      this.exit(at + w.cover * 0.6);
      K.at(at + w.cover, () => this.pageA.set(1));
      return at + w.cover + w.hold + w.hole;
    }
    closeMenu(t) { K.at(t, () => this.pageA.to(0, 150, "linear")); this.quick(t + 0.1); }
    focus(target, t) { K.at(t, () => { this.focusOn = target; this.focusAt = t; this.focusA.to(target ? 1 : 0, 120, "outCubic"); }); }
    showSafe(on, t) { K.at(t, () => this.safeA && this.safeA.to(on ? 1 : 0, 200)); }
    showHits(on, t) { K.at(t, () => this.hitA.to(on ? 1 : 0, 200)); }
    rectOf(e) {
      const r = e.getBoundingClientRect(), s = this.root.getBoundingClientRect(), kx = s.width / this.o.W, ky = s.height / this.o.H;
      return [(r.left - s.left) / kx, (r.top - s.top) / ky, r.width / kx, r.height / ky];
    }
    pointOf(e) { const [x, y, w, h] = this.rectOf(e); return [x + w / 2, y + h / 2]; }
    // named targets (elements) for the cursor, the focus ring and the hit areas
    el(name) {
      if (name === "play") return this.playRim;
      if (name === "coinsAdd") return this.cur.coins.plus;
      if (name === "gemsAdd") return this.cur.gems.plus;
      if (name === "invite") return this.invite;
      if (name === "cancel") return this.banner.cancel.firstChild;
      if (name.startsWith("slot")) return this.quests.rowEl(+name.slice(4));
      return null;
    }
    render(t) {
      this.root.style.display = this.visible ? "block" : "none";
      if (!this.visible) return;
      for (const n in this.sec) {
        const s = this.sec[n]; if (s.panel) continue;
        s.inner.style.transform = `translate(${f2(s.dx.v / s.s)}px, ${f2(s.dy.v / s.s)}px) scale(${s.k.v.toFixed(4)})`;
        s.inner.style.opacity = s.a.v.toFixed(3);
      }
      for (const e of this.rbx) e.style.opacity = (1 - this.pageA.v).toFixed(3);
      // the green PLAY: hover lift + grow, the press pop, the breath at rest, one shine pass every 2 s through its plate
      const P_ = M.play, h = this.playH.v;
      const breath = 1 + P_.breath * (0.5 - 0.5 * Math.cos((2 * Math.PI * t) / P_.breathPeriod));
      const k = (1 + (P_.grow - 1) * h) * popScale(t - this.playPressAt) * (h > 0.01 ? 1 : breath);
      this.playG.style.transform = `translate(0px, ${f2(-P_.lift * h)}px) scale(${k.toFixed(4)})`;
      const st = t - this.shineFrom, sp = st >= 0 ? (st % P_.shineEvery) / P_.shineD : 2;
      this.playShine.style.display = sp < 1 ? "block" : "none";
      if (sp < 1) bandAt(this.playShine, E.outQuad(sp));
      // coins: the count, the punch, the flip, "+N", the + tile shines (coins, then gems 4 s later)
      for (const name of ["coins", "gems"]) {
        const c = this.cur[name];
        c.amt.textContent = short(c.shown.v);
        const fit = Math.min(1, 110 / Math.max(1, widthLG(c.amt.textContent, 34.88)));
        const pt = t - c.punchAt, pk = pt >= 0 && pt < 0.2 ? lerp(M.coins.punch, 1, E.outCubic(pt / 0.2)) : 1;
        c.amt.style.transform = `scale(${(fit * pk).toFixed(4)})`;
        const et = t - c.eventAt;
        const flip = name === "coins" && et >= 0 && et < M.coins.flip ? Math.cos((et / M.coins.flip) * Math.PI * 4) : 1;
        c.icon.style.transform = `scaleX(${flip.toFixed(3)})`;
        const pu = u01(et, M.coins.plusD);
        c.plusTxt.style.opacity = et >= 0 && pu < 1 ? (1 - E.inCubic(pu)).toFixed(3) : 0;
        c.plusTxt.style.transform = `translate(${f2(0)}px, ${f2(-M.coins.plusUp * E.outCubic(pu))}px)`;
        const s0 = this.shineFrom + 1.5 + (name === "gems" ? M.coins.shineEvery / 2 : 0), ss = t - s0, su = ss >= 0 ? (ss % M.coins.shineEvery) / M.coins.shineD : 2;
        c.shine.style.display = su < 1 ? "block" : "none";
        if (su < 1) bandAt(c.shine, E.outQuad(su));
      }
      if (this.quests) this.quests.render(t);
      this.banner.render(t);
      this.page.style.opacity = this.pageA.v.toFixed(3);
      this.page.style.display = this.pageA.v > 0.001 ? "block" : "none";
      if (this.safe) this.safe.style.opacity = this.safeA.v;
      if (this.hitA.v > 0.001 && !this.hitDrawn) this.drawHits();
      this.hitLayer.style.opacity = this.hitA.v;
      if (this.focusOn) {
        const e = this.el(this.focusOn);
        if (e) {
          let [x, y, w, hh] = this.rectOf(e);
          if (this.focusOn.startsWith("slot")) { const sx = w / 372, sy = hh / 141.5; x += 28 * sx; y += 30 * sy; w = 315.84 * sx; hh = 85.44 * sy; }
          const g = 6 * this.u, q = E.outCubic(u01(t - this.focusAt, 0.12)), sc = lerp(1.15, 1, q);
          css(this.focusE, { left: f2(x - g) + "px", top: f2(y - g) + "px", width: f2(w + 2 * g) + "px", height: f2(hh + 2 * g) + "px", transform: `scale(${sc.toFixed(3)})` });
        }
      }
      this.focusE.style.opacity = this.focusA.v.toFixed(3);
      this.renderFx(t);
      this.renderWipes(t);
    }
    renderFx(t) {
      for (const s of Object.values(this.sec)) if (s.fx) s.fx.replaceChildren();
      this.FX = this.FX.filter((f) => t - f.at < 0.9);
      for (const f of this.FX) {
        const s = this.sec[f.sec]; if (!s) continue;
        if (!s.fx) s.fx = sv("svg", { class: "nl-svg", width: 1920, height: 1080, viewBox: "0 0 1920 1080" }, s.inner);
        const lt = t - f.at, ru = u01(lt, 0.35);
        if (ru < 1) sv("circle", { cx: f.x, cy: f.y, r: f2(10 + f.R * E.outCubic(ru)), fill: "none", stroke: f.color, "stroke-width": f2(6 * (1 - ru) + 0.5), opacity: f2(0.9 * (1 - ru)) }, s.fx);
        for (const d of f.drops) { const q = dropAt(d, lt, f.R * 0.6); if (!q) continue; sv("ellipse", { cx: 0, cy: 0, rx: f2(q.w / 2), ry: f2(q.h / 2), fill: f.color, opacity: q.a.toFixed(3), transform: `translate(${f2(f.x + q.x)},${f2(f.y + q.y)}) rotate(${f2(q.rot)})` }, s.fx); }
      }
    }
    drawHits() {
      this.hitDrawn = true;
      const hp = 44 * this.o.pt;
      const add = (e, slot) => {
        if (!e) return;
        let [x, y, w, h] = this.rectOf(e);
        if (slot) { const sx = w / 372, sy = h / 141.5; x += 28 * sx; y += 30 * sy; w = 315.84 * sx; h = 85.44 * sy; }
        const cx = x + w / 2, cy = y + h / 2; w = Math.max(w, hp); h = Math.max(h, hp);
        const d = el("div", "nl-hit", this.hitLayer); css(d, { left: f2(cx - w / 2) + "px", top: f2(cy - h / 2) + "px", width: f2(w) + "px", height: f2(h) + "px" });
      };
      for (const n of ["slot1", "slot2", "slot3"]) add(this.el(n), true);
      for (const n of ["play", "coinsAdd", "gemsAdd", "invite"]) add(this.el(n), false);
    }
    renderWipes(t) { // OpenWipe: ink covers from the button, holds, a splat-shaped hole opens (3x speed)
      this.wipeSvg.replaceChildren();
      const W = this.o.W, H = this.o.H, k = Math.hypot(W, H) / 2200, w0 = M.wipe;
      for (const w of this.WIPES) {
        const lt = t - w.at; if (lt < 0) continue;
        const holeAt = w0.cover + w0.hold;
        if (lt > holeAt + w0.hole + 0.05) continue;
        if (lt >= holeAt) {
          const uu = E.outCubic(u01(lt - holeAt, w0.hole)), id = `nw${Math.round(w.at * 1000)}_${Math.round(W)}`;
          const g = sv("g", {}, this.wipeSvg), mk = sv("mask", { id }, g);
          sv("rect", { x: 0, y: 0, width: W, height: H, fill: "#fff" }, mk);
          sv("path", { d: WIPE_D, fill: "#000", transform: `translate(${W / 2},${H * 0.52}) rotate(${f2(-12 + 18 * uu)}) scale(${f2(1350 * k * uu)})` }, mk);
          sv("rect", { x: 0, y: 0, width: W, height: H, fill: w.color, mask: `url(#${id})` }, g);
        } else {
          const uu = E.outQuart(u01(lt, w0.cover)), rr = lerp(40, 2400, uu) * k;
          sv("path", { d: WIPE_D, fill: w.color, transform: `translate(${f2(w.x)},${f2(w.y)}) rotate(${f2(24 * (1 - uu))}) scale(${f2(rr)})` }, this.wipeSvg);
        }
      }
    }
  }
  NL.Lobby = Lobby;
  NL.QuestPanel = QuestPanel;
  NL.E = E; NL.u01 = u01; NL.lerp = lerp; NL.clamp = clamp; NL.el = el; NL.css = css; NL.f2 = f2; NL.img = img; NL.txt = txt;
  NL.MN = MN; NL.MS = MS;
})();
