// Missions Panel preview engine (2026-11-12, PLAN.md §14). The user: "add to the plan the Missions Frame … the Missions
// sidebar will show … daily & weekly … the 3 most completed missions … scaled for all devices … Animations, Tweens, and
// effects … 'View All Missions' … the whole mission page".
// Figma: LobbyHUDNewPolished1 copy 2062:38, "Missions Panel" 2062:140 (design px below = that 1920 x 1080 frame).
// The lobby around it is the LIVE lobby (11-06): bar x1.25, PLAY x1.55, party x1.25, coins x1, players list x1.3,
// gear + status (TopBarSize 1.75 / StatusSize 1.25), measured from build/play/captures/preview_rest.jpg.
// Every number that moves is in MP.M (PLAN §14 copies it). No CSS transitions: K.val() + render callbacks only.
(() => {
  const MP = (window.MP = {});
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
  const ART = "art/missions/", PARTS = "art/parts/", BG = "art/bg/";
  const img = (parent, src, r, extra) => { const i = el("img", "mp-img", parent); i.src = src; css(i, { left: r[0] + "px", top: r[1] + "px", width: r[2] + "px", height: r[3] + "px" }); if (extra) css(i, extra); return i; };
  // a window onto part of a picture: src drawn at (ix, iy, iw, ih) design px, only the box (bx, by, bw, bh) shows
  const crop = (parent, src, pic, box) => { const c = el("div", "mp-crop", parent); css(c, { left: box[0] + "px", top: box[1] + "px", width: box[2] + "px", height: box[3] + "px" }); const i = el("img", "", c); i.src = src; css(i, { left: pic[0] - box[0] + "px", top: pic[1] - box[1] + "px", width: pic[2] + "px", height: pic[3] + "px" }); return c; };
  const txt = (parent, s, x, cy, size, color, align = "center") => { const e = el("div", "mp-txt", parent, s); css(e, { fontSize: size + "px", color, top: cy - size * 0.5 + "px" }); if (align === "center") css(e, { left: x + "px", transform: "translateX(-50%)" }); else if (align === "right") css(e, { right: 1920 - x + "px" }); else css(e, { left: x + "px" }); return e; };

  // ---------------------------------------------------------------- ink helpers (from hud.js)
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
  // a drop at time tt (s) after launch: flies out fast, stretched, then rounds off and fades
  function dropAt(d, tt, R) {
    if (tt < 0 || tt > d.hold + 0.25) return null;
    const slow = Math.exp(-14 * tt), r = R * (0.5 + d.dist * (1 - slow)), st = 1 + 1.4 * slow;
    let a = 1, g = tt < 0.05 ? lerp(0.5, 1, tt / 0.05) : 1;
    if (tt > d.hold) { const q = clamp((tt - d.hold) / 0.25); a = 1 - q; g *= 1 - 0.5 * q; }
    return { x: Math.cos(d.ang) * r, y: Math.sin(d.ang) * r, w: d.size * g * st, h: (d.size * g) / Math.sqrt(st), rot: (d.ang * 180) / Math.PI, a };
  }
  function popScale(t) { // press pop 0.93 -> 1.06 -> 1 in 0.26 s (PLAY's)
    if (t <= 0 || t >= 0.26) return 1;
    if (t < 0.05) return lerp(1, 0.93, E.outQuart(t / 0.05));
    if (t < 0.12) return lerp(0.93, 1.06, E.outQuart((t - 0.05) / 0.07));
    return lerp(1.06, 1, E.outCubic((t - 0.12) / 0.14));
  }

  // ---------------------------------------------------------------- the motion numbers (PLAN §14.5)
  const M = (MP.M = {
    open: { delay: 0.55, slide: 0.30, from: -380, fade: 0.12, head: 0.16, headFrom: 1.12, firstRow: 0.18, rowGap: 0.035, row: 0.16, rowDrop: 10, ring: 0.40, ringDelay: 0.10, stripe: 0.20, check: 0.22 },
    quick: { from: 0.15, d: 0.26, fade: 0.10 },
    exit: { d: 0.22, to: -380 },
    progress: { d: 0.45, flash: 0.30, pop: 1.2, popD: 0.20 },
    complete: { fill: 0.30, popOut: [0.30, 0.15], flood: [0.40, 0.30], stripe: [0.62, 0.22], check: [0.74, 0.25], punch: [0.95, 0.20], grow: 1.04, drops: 8, settle: 1.25 },
    reorder: { glide: 0.38, out: 0.22, inDelay: 0.18, slideOut: -40 },
    reset: { dry: 0.22, gap: 0.04, shrink: 0.9, newAt: 0.40 },
    view: { hoverIn: 0.18, hoverOut: 0.16, grow: 1.04, lift: 2, shine: 0.35, pop: 0.26, splat: 26 },
    wipe: { cover: 0.62 / 3, hold: 0.12, hole: 0.95 / 3 }, // UiScreens.OpenWipe at the menus' 3x (wipe-speed)
    drawer: { k: 1.75 },
    // M26 your [Arrow] 2079:337: like the players list ▶ (D8): 0.42 s, Cubic InOut away / Cubic Out back; the arrow
    // travels to the edge and flips over the last 45 %
    toggle: { d: 0.42, slide: -380, arrowTo: 10, flipFrom: 0.55, hover: 1.12, hoverMs: 120 },
  });

  // ---------------------------------------------------------------- data: the real mission copy (QuestCatalog / Missions)
  const C = (MP.C = {
    daily: { fill: "#3FE0DC", strip: "#30BBB8", arc: "#3FE0DC", tag: "DAILY", stripe: "stripe_daily.png", check: "check_daily.png", stripeBox: [252.48, 0, 80.48, 48.01], checkBox: [273.68, 2.69, 58.64, 41.64] },
    weekly: { fill: "#C952F8", strip: "#AC3EDB", arc: "#A354C1", tag: "WEEK", stripe: "stripe_weekly.png", check: "check_weekly.png", stripeBox: [252, 0, 81, 49], checkBox: [273.68, 2.68, 58.64, 42.64] },
    dark: "#16343A", view: "#F25A7A", lime: "#B2F02C",
  });
  // sample player: the same numbers the Missions page still shows (art/missions/missions_page.jpg)
  MP.sample = () => ({
    daily: [
      { id: "splat", text: "SPLAT 15 ENEMIES", done: 15, goal: 15 },
      { id: "turf", text: "INK 1,000P OF TURF", done: 135, goal: 1000 },
      { id: "head", text: "GET 5 HEAD-HIT SPLATS", done: 4, goal: 5 },
      { id: "dmg", text: "DEAL 2,500 DAMAGE", done: 63, goal: 2500 },
      { id: "coins", text: "EARN 500 COINS FROM ROUNDS", done: 120, goal: 500 },
      { id: "pad", text: "BOUNCE OFF A JUMP PAD 10 TIMES", done: 4, goal: 10 },
      { id: "d3", text: "COMPLETE 3 DAILY CHALLENGES", done: 0, goal: 3, special: true },
    ],
    weekly: [
      { id: "tdm", text: "WIN 2 TEAM DEATHMATCH ROUNDS", done: 2, goal: 2 },
      { id: "wturf", text: "INK 3,000P OF TURF", done: 1050, goal: 3000 },
      { id: "assist", text: "GET 20 ASSISTS", done: 3, goal: 20 },
      { id: "w3", text: "COMPLETE ALL 3 WEEKLY QUESTS", done: 1, goal: 3, special: true },
    ],
  });
  MP.newDailies = () => [
    { id: "n1", text: "WIN 2 ROUNDS", done: 0, goal: 2 },
    { id: "n2", text: "SWIM 1,000 STUDS AS A SQUID", done: 0, goal: 1000 },
    { id: "n3", text: "USE YOUR SPECIAL 5 TIMES", done: 0, goal: 5 },
    { id: "n4", text: "GET 10 ASSISTS", done: 0, goal: 10 },
    { id: "n5", text: "CAPTURE 2 FLAGS", done: 0, goal: 2 },
    { id: "n6", text: "SPLAT 20 ENEMIES", done: 0, goal: 20 },
    { id: "d3b", text: "COMPLETE 3 DAILY CHALLENGES", done: 0, goal: 3, special: true },
  ];
  const pct = (MP.pct = (m) => (m.goal > 0 ? clamp(m.done / m.goal) : 0));
  // ★ D28/D29: the 3 most complete; finished on top (unclaimed before claimed), ties: fewer left, then catalogue order
  MP.top = (list, n = 3) => list.map((m, i) => ({ m, i })).sort((a, b) => {
    const pa = pct(a.m), pb = pct(b.m);
    if (pb !== pa) return pb - pa;
    if (pa >= 1 && !!a.m.claimed !== !!b.m.claimed) return a.m.claimed ? 1 : -1;
    const la = a.m.goal - a.m.done, lb = b.m.goal - b.m.done;
    return la !== lb ? la - lb : a.i - b.i;
  }).slice(0, n).map((x) => x.m);

  // ---------------------------------------------------------------- panel geometry (design px)
  const SLOTS = { daily: [[363, 48], [415, 49], [468, 48]], weekly: [[564, 49], [617, 48], [669, 48]] };
  const slotY = (sec, s) => { const L = SLOTS[sec], i = clamp(Math.floor(s), 0, 2), j = clamp(i + 1, 0, 2), f = clamp(s - i); return [lerp(L[i][0], L[j][0], f), lerp(L[i][1], L[j][1], f)]; };
  const PANEL = (MP.PANEL = { x: 36, y: 316, w: 300, h: 448, cx: 186, cy: 540 });
  const VIEW = { x: 39, y: 721, w: 294, h: 40, cx: 186, cy: 741 };

  // ================================================================ the Missions Panel (one per lobby)
  class Panel {
    constructor(lobby, parent, data) {
      this.lobby = lobby;
      this.data = data;
      this.g = el("div", "mp-sub", parent); // motion group: slide / quick pop / exit about the panel centre
      this.g.style.transformOrigin = `${PANEL.cx}px ${PANEL.cy}px`;
      this.slide = K.val(0); this.a = K.val(1); this.s = K.val(1);
      this.out = K.val(0); this.arrowH = K.val(0); this.arrowPressAt = -100; // M26: 0 = open, 1 = tucked away
      this.body = el("div", "mp-sub", this.g);
      img(this.body, ART + "backing.png", [28.32, 312.16, 315.36, 463.36]);
      this.heads = {
        daily: this.head(ART + "daily_header.png", [39, 319, 294.1, 40], "DAILY", 339),
        weekly: this.head(ART + "weekly_header.png", [39, 520, 294, 40], "WEEKLY", 540),
      };
      this.rowLayer = el("div", "mp-sub", this.body);
      // VIEW ALL MISSIONS: splat under the bar (E17), the bar + its notch, one shine pass on hover (E18), the label
      this.view = el("div", "mp-sub", this.body);
      this.view.style.transformOrigin = `${VIEW.cx}px ${VIEW.cy}px`;
      this.splatSvg = sv("svg", { class: "mp-svg", width: 1920, height: 1080, viewBox: "0 0 1920 1080" }, this.view);
      this.viewBar = img(this.view, ART + "viewall_bar.png", [39, 721, 294, 42.91]);
      const sh = el("div", "mp-shine", this.view); this.shineBand = el("div", "", sh);
      this.viewLabel = txt(this.view, "VIEW ALL MISSIONS", 186.5, 741.5, 21.8, "#fff"); // Figma 23.3
      this.fxSvg = sv("svg", { class: "mp-svg", width: 1920, height: 1080, viewBox: "0 0 1920 1080" }, this.body);
      // your [Arrow] (2079:337): white rounded triangle, drop shadow 0 / 3.35 / r 6.7 / 50 % that stays below it while the
      // triangle turns (◀ open, ▶ tucked away); centred on the node's box (343, 323, 23, 34)
      const fid = "mpArrowShadow" + (MP._ids = (MP._ids || 0) + 1);
      this.arrowG = el("div", "mp-sub", this.g);
      this.arrowG.style.transformOrigin = "354.5px 338px";
      this.arrowSvg = sv("svg", { class: "mp-svg", width: 34.28, height: 41.3, viewBox: "0 0 34.28 41.3" }, this.arrowG);
      css(this.arrowSvg, { left: "337.36px", top: "320.7px" }); // 2 px up: level with the DAILY header as drawn
      const fl = sv("filter", { id: fid, x: -0.5, y: -0.5, width: 2, height: 2 }, sv("defs", {}, this.arrowSvg));
      sv("feDropShadow", { dx: 0, dy: 3.35, stdDeviation: 3.35, "flood-color": "#000", "flood-opacity": 0.5 }, fl);
      const og = sv("g", { filter: `url(#${fid})` }, this.arrowSvg);
      this.arrowRot = sv("g", { transform: "rotate(180 17.14 17.3)" }, og);
      sv("path", { d: "M6.70127 6.46682C6.70127 3.91357 9.6075 2.44773 11.6608 3.96536L26.3169 14.7982C27.9992 16.0416 27.9992 18.5577 26.3169 19.8011L11.6608 30.6339C9.60749 32.1516 6.70127 30.6857 6.70127 28.1325V6.46682Z", fill: "#fff" }, this.arrowRot);
      this.viewIn = -100; this.viewH = K.val(0); this.hoverAt = -100; this.pressAt = -100; this.splatAt = -100; this.splatLeave = 1e9;
      this.rows = { daily: new Map(), weekly: new Map() };
      this.dying = [];
      this.fx = [];
      for (const sec of ["daily", "weekly"]) this.place(sec, -100, true);
    }
    head(src, r, word, cy) {
      const h = el("div", "mp-head", this.body);
      h.style.transformOrigin = `186px ${cy}px`;
      img(h, src, r);
      txt(h, word, 186, cy + 0.6, 23.5, "#141418"); // Figma Fredoka Bold 24.7 = FredokaOne 23.5 (5 % wider glyphs)
      return { e: h, at: -100 };
    }
    // ---------------------------------------------------------- rows
    makeRow(sec, m, slot) {
      const c = C[sec], e = el("div", "mp-row", this.rowLayer);
      const r = { sec, m, e, slot: K.val(slot), p: K.val(pct(m)), inAt: -100, outAt: null, dryAt: null, flashAt: -100, doneAt: -100, doneMode: pct(m) >= 1 ? "full" : null };
      const bg = el("div", "bg", e);
      el("div", "strip", bg);
      el("div", "tag", bg, `<span>${c.tag}</span>`);
      el("div", "txt", bg, `<div>${m.text}</div>`);
      r.ring = el("div", "mp-ring", e);
      const s = sv("svg", { width: 30, height: 30, viewBox: "0 0 30 30" }, r.ring);
      sv("circle", { cx: 15, cy: 15, r: 15, fill: "#18191B" }, s);
      r.glow = sv("circle", { cx: 15, cy: 15, r: 13.35, fill: "none", stroke: "#fff", "stroke-width": 3.3, opacity: 0 }, s);
      r.arc = sv("circle", { cx: 15, cy: 15, r: 13.35, fill: "none", stroke: c.arc, "stroke-width": 3.3, "stroke-dasharray": (2 * Math.PI * 13.35).toFixed(3), transform: "rotate(-90 15 15)" }, s);
      r.ring.style.filter = "drop-shadow(0 1.5px 1.5px rgba(0,0,0,.45))";
      r.n = el("div", "n", r.ring);
      r.flood = el("div", "flood", e);
      css(r.flood, { background: c.fill });
      const fs = el("div", "strip", r.flood); css(fs, { background: c.strip });
      el("div", "tag", r.flood, `<span>${c.tag}</span>`);
      el("div", "txt", r.flood, `<div>${m.text}</div>`);
      r.stripeC = el("div", "stripeC", e);
      r.stripe = img(r.stripeC, ART + c.stripe, [0, 0, c.stripeBox[2], c.stripeBox[3]]);
      r.chk = img(e, ART + c.check, [c.checkBox[0] - 39, c.checkBox[1], c.checkBox[2], c.checkBox[3]]);
      r.chk.className = "mp-img chk";
      return r;
    }
    // lay a section's top 3 out (instant: no motion), returns the rows
    place(sec, t, instant) {
      const want = MP.top(this.data[sec]);
      for (const [id, r] of this.rows[sec]) if (!want.includes(r.m)) { r.e.remove(); this.rows[sec].delete(id); }
      want.forEach((m, i) => {
        let r = this.rows[sec].get(m.id);
        if (!r) { r = this.makeRow(sec, m, i); this.rows[sec].set(m.id, r); }
        r.slot.set(i); r.p.set(pct(m)); r.inAt = instant ? -100 : t; r.doneMode = pct(m) >= 1 ? "full" : null;
      });
    }
    // M18: the panel opens with the lobby
    open(t) {
      const o = M.open, t0 = t + o.delay;
      this.slide.set(o.from); this.a.set(0); this.s.set(1);
      K.at(t0, () => { this.slide.to(0, o.slide * 1000, E.outQuart); this.a.to(1, o.fade * 1000, "linear"); });
      let i = 0;
      for (const sec of ["daily", "weekly"]) {
        this.heads[sec].at = t0 + o.firstRow - 0.06 + i * o.rowGap;
        for (const r of this.sorted(sec)) {
          const at = t0 + o.firstRow + i * o.rowGap;
          r.inAt = at;
          if (pct(r.m) >= 1) { r.doneMode = "land"; r.doneAt = at + o.row; }
          else { r.p.set(0); K.at(at + o.ringDelay, () => r.p.to(pct(r.m), o.ring * 1000, "outCubic")); }
          i++;
        }
      }
      this.viewIn = t0 + o.firstRow + i * o.rowGap;
    }
    sorted(sec) { return [...this.rows[sec].values()].sort((a, b) => a.slot.b - b.slot.b); }
    // M19: back from a menu: the whole panel pops from x0.15 (rows as they are)
    quick(t) {
      const q = M.quick;
      K.at(t, () => { this.slide.set(0); this.s.set(q.from); this.s.to(1, q.d * 1000, E.outBack); this.a.set(0); this.a.to(1, q.fade * 1000, "linear"); });
    }
    // M20: leaves with the HUD (PLAY, a menu, deploy)
    exit(t) { K.at(t, () => { this.slide.to(M.exit.to, M.exit.d * 1000, "inCubic"); this.a.to(0, 120, "linear", 100); }); }
    // M21 / M22 / M23: progress changes (from a match), the panel animates what changed
    setProgress(sec, id, value, t) {
      const m = this.data[sec].find((x) => x.id === id);
      const r = this.rows[sec].get(id);
      m.done = Math.min(value, m.goal);
      if (r && r.outAt === null) {
        if (m.done >= m.goal) {
          r.p.to(1, M.complete.fill * 1000, "inOutCubic"); r.doneMode = "complete"; r.doneAt = t;
          K.at(t + M.complete.settle, () => this.sync(sec, t + M.complete.settle));
          return M.complete.settle + M.reorder.glide;
        }
        r.p.to(pct(m), M.progress.d * 1000, "outCubic"); r.flashAt = t;
        K.at(t + M.progress.d + 0.05, () => this.sync(sec, t + M.progress.d + 0.05));
        return M.progress.d + M.reorder.glide;
      }
      this.sync(sec, t);
      return M.reorder.inDelay + M.open.ring;
    }
    // the top 3 changed: rows glide to their new order, a row that drops out slides away, a new one drops in (M23)
    sync(sec, t) {
      const want = MP.top(this.data[sec]), rows = this.rows[sec], R = M.reorder;
      let left = false;
      for (const [id, r] of rows) if (!want.includes(r.m)) { r.outAt = t; left = true; rows.delete(id); this.dying.push(r); }
      want.forEach((m, i) => {
        let r = rows.get(m.id);
        if (r) { if (Math.abs(r.slot.b - i) > 1e-6) r.slot.to(i, R.glide * 1000, "outCubic"); return; }
        r = this.makeRow(sec, m, i); rows.set(m.id, r);
        const at = t + (left ? R.inDelay : 0);
        r.inAt = at;
        if (pct(m) >= 1) { r.doneMode = "land"; r.doneAt = at + M.open.row; }
        else { r.p.set(0); K.at(at + M.open.ringDelay, () => r.p.to(pct(m), M.open.ring * 1000, "outCubic")); }
      });
    }
    // M24: the daily (or weekly) reset: the rows dry, the new ones drop in with empty rings
    reset(sec, list, t) {
      const Rs = M.reset;
      this.sorted(sec).forEach((r, i) => { r.dryAt = t + i * Rs.gap; this.rows[sec].delete(r.m.id); this.dying.push(r); });
      K.at(t + Rs.newAt, () => {
        this.data[sec] = list;
        this.heads[sec].at = t + Rs.newAt;
        MP.top(list).forEach((m, i) => {
          const r = this.makeRow(sec, m, i); this.rows[sec].set(m.id, r);
          const at = t + Rs.newAt + 0.06 + i * M.open.rowGap;
          r.inAt = at; r.p.set(0);
          K.at(at + M.open.ringDelay, () => r.p.to(pct(m), M.open.ring * 1000, "outCubic"));
        });
      });
    }
    // M26: your arrow tucks the panel away (◀) / brings it back (▶)
    setOpen(open, t) { const g = M.toggle; this.out.to(open ? 0 : 1, g.d * 1000, open ? "outCubic" : "inOutCubic"); this.arrowPressAt = t; }
    arrowHover(on) { this.arrowH.to(on ? 1 : 0, M.toggle.hoverMs, "outCubic"); }
    // M25: VIEW ALL MISSIONS
    hover(on, t) { const v = M.view; this.viewH.to(on ? 1 : 0, (on ? v.hoverIn : v.hoverOut) * 1000, "outCubic"); if (on) this.hoverAt = t; }
    press(t) { this.pressAt = t; this.splatAt = t; this.splatLeave = t + 0.9; this.splatDrops = dropsList(6, 31, { arc: 2.2, dir: Math.PI, d0: 0.9, d1: 1.7, s0: 5, s1: 10 }); }
    // ---------------------------------------------------------- render (t = demo seconds)
    render(t) {
      const sl = this.slide.v, s = this.s.v;
      this.g.style.transform = `translate(${f2(sl)}px, 0) scale(${s.toFixed(4)})`;
      this.g.style.opacity = this.a.v.toFixed(3);
      if (this.a.v < 0.001) return;
      const tg = M.toggle, ov = this.out.v;
      this.body.style.transform = `translate(${f2(tg.slide * ov)}px, 0)`;
      this.body.style.display = ov > 0.999 ? "none" : "block";
      const flip = clamp((ov - tg.flipFrom) / (1 - tg.flipFrom));
      const ah = 1 + (tg.hover - 1) * this.arrowH.v, ap = popScale(t - this.arrowPressAt);
      this.arrowG.style.transform = `translate(${f2((tg.arrowTo - 343) * ov)}px, 0) scale(${(ah * ap).toFixed(4)})`;
      this.arrowRot.setAttribute("transform", `rotate(${f2(180 - 180 * flip)} 17.14 17.3)`);
      const o = M.open;
      for (const sec of ["daily", "weekly"]) {
        const h = this.heads[sec], ht = t - h.at;
        const hs = ht < 0 ? 0 : lerp(o.headFrom, 1, E.outBack(u01(ht, o.head)));
        h.e.style.transform = `scale(${hs.toFixed(4)})`; h.e.style.opacity = ht < 0 ? 0 : u01(ht, 0.08).toFixed(3);
        for (const r of this.rows[sec].values()) this.renderRow(r, t);
      }
      this.dying = this.dying.filter((r) => { const gone = (r.outAt !== null && t - r.outAt > M.reorder.out + 0.05) || (r.dryAt !== null && t - r.dryAt > M.reset.dry + 0.05); if (gone) r.e.remove(); else this.renderRow(r, t); return !gone; });
      // VIEW ALL
      const vt = t - this.viewIn, va = vt < 0 ? 0 : E.outCubic(u01(vt, o.row));
      const h = this.viewH.v, ps = popScale(t - this.pressAt);
      this.view.style.opacity = va.toFixed(3);
      this.view.style.transform = `translate(0, ${f2(-o.rowDrop * (1 - va) - M.view.lift * h)}px) scale(${((1 + (M.view.grow - 1) * h) * ps).toFixed(4)})`;
      const st = t - this.hoverAt, su = u01(st, M.view.shine);
      this.shineBand.style.left = f2(lerp(-70, 330, E.outQuad(su))) + "px";
      this.shineBand.style.opacity = st >= 0 && su < 1 ? 1 : 0;
      this.renderSplat(t);
      this.renderFx(t);
    }
    renderRow(r, t) {
      const [y, hgt] = slotY(r.sec, r.slot.v);
      const o = M.open, cm = M.complete;
      let a = 1, dx = 0, dy = 0, sc = 1;
      const it = t - r.inAt;
      if (it < 0) { r.e.style.opacity = 0; return; }
      const ia = E.outCubic(u01(it, o.row)); a *= ia; dy -= o.rowDrop * (1 - ia);
      if (r.outAt !== null) { const q = u01(t - r.outAt, M.reorder.out); a *= 1 - E.inCubic(q); dx += M.reorder.slideOut * E.inCubic(q); }
      if (r.dryAt !== null) { const q = u01(t - r.dryAt, M.reset.dry); if (t >= r.dryAt) { a *= 1 - E.inCubic(q); sc *= lerp(1, M.reset.shrink, q); } }
      // done look: "full" = drawn done; "land" = done already, stripe + check arrive after the row lands; "complete" = M22
      let flood = 0, ringA = 1, ringS = 1, stripeU = 0, checkU = 0;
      const dt = t - r.doneAt;
      if (r.doneMode === "full") { flood = 1; ringA = 0; stripeU = 1; checkU = 1; }
      else if (r.doneMode === "land") { flood = 1; ringA = 0; stripeU = E.outCubic(u01(dt, o.stripe)); checkU = E.outCubic(u01(dt - 0.08, o.check)); }
      else if (r.doneMode === "complete") {
        const [p0, pd] = cm.popOut, q = u01(dt - p0, pd);
        ringA = 1 - q; ringS = 1 + 0.25 * E.outCubic(q);
        flood = E.inOutCubic(u01(dt - cm.flood[0], cm.flood[1]));
        stripeU = E.outCubic(u01(dt - cm.stripe[0], cm.stripe[1]));
        checkU = E.outCubic(u01(dt - cm.check[0], cm.check[1]));
        const pt = dt - cm.punch[0];
        if (pt >= 0 && pt < cm.punch[1]) sc *= lerp(cm.grow, 1, E.outCubic(pt / cm.punch[1]));
        if (pt >= 0 && !r.splashed) { r.splashed = true; this.burst(303, y + hgt / 2, C[r.sec].fill, t, 9 + Math.round(r.slot.b * 3)); }
        if (dt > cm.settle + 0.1) { r.doneMode = "full"; }
      }
      r.e.style.top = f2(y) + "px"; r.e.style.height = f2(hgt) + "px";
      r.e.style.transformOrigin = `147px ${f2(hgt / 2)}px`;
      r.e.style.transform = `translate(${f2(dx)}px, ${f2(dy)}px) scale(${sc.toFixed(4)})`;
      r.e.style.opacity = a.toFixed(3);
      // ring
      const p = clamp(r.p.v), circ = 2 * Math.PI * 13.35;
      r.ring.style.left = "242px"; r.ring.style.top = f2(hgt / 2 - 15) + "px";
      r.ring.style.opacity = ringA.toFixed(3); r.ring.style.display = ringA < 0.001 ? "none" : "block";
      const ft = t - r.flashAt, fu = u01(ft, M.progress.flash);
      const fl = ft >= 0 && fu < 1 ? 1 - fu : 0;
      const ps = ft >= 0 && ft < M.progress.popD ? lerp(M.progress.pop, 1, E.outCubic(ft / M.progress.popD)) : 1;
      r.ring.style.transform = `scale(${(ringS * (1 + 0.08 * fl)).toFixed(4)})`;
      r.arc.setAttribute("stroke-dashoffset", (circ * (1 - p)).toFixed(3));
      r.arc.setAttribute("opacity", p > 0.002 ? 1 : 0);
      r.glow.setAttribute("opacity", (0.7 * fl).toFixed(3)); r.glow.setAttribute("stroke-width", (3.3 + 4 * fl).toFixed(2));
      const n = Math.floor(p * 100 + 1e-6);
      if (r.nShown !== n) { r.n.textContent = n; r.nShown = n; }
      r.n.style.transform = `scale(${ps.toFixed(4)})`;
      // flood (E14): the done colour sweeps left -> right, the dark text copy inside it follows the edge exactly
      r.flood.style.clipPath = `inset(0 ${f2((1 - flood) * 100)}% 0 0)`;
      r.flood.style.display = flood < 0.001 ? "none" : "block";
      const c = C[r.sec];
      css(r.stripeC, { left: c.stripeBox[0] - 39 + "px", top: "0px", width: c.stripeBox[2] + "px", height: f2(hgt) + "px", display: stripeU < 0.001 ? "none" : "block" });
      r.stripe.style.height = f2(hgt) + "px";
      r.stripe.style.transform = `translateX(${f2((1 - stripeU) * c.stripeBox[2])}px)`;
      r.chk.style.clipPath = `inset(0 ${f2((1 - checkU) * 100)}% 0 0)`;
      r.chk.style.display = checkU < 0.001 ? "none" : "block";
      r.chk.style.top = f2((hgt - c.checkBox[3]) / 2) + "px";
    }
    // E16: a finished mission splashes ink in its colour from the check
    burst(x, y, color, t, seed) { this.fx.push({ kind: "burst", x, y, color, at: t, list: dropsList(M.complete.drops, seed, { d0: 0.8, d1: 1.6, s0: 4, s1: 9 }) }); }
    renderFx(t) {
      this.fxSvg.replaceChildren();
      this.fx = this.fx.filter((f) => t - f.at < 0.8);
      for (const f of this.fx) {
        const lt = t - f.at; if (lt < 0) continue;
        const ru = u01(lt, 0.35);
        if (ru < 1) sv("circle", { cx: f2(f.x), cy: f2(f.y), r: f2(10 + 30 * E.outCubic(ru)), fill: "none", stroke: f.color, "stroke-width": f2(6 * (1 - ru) + 0.5), opacity: f2(0.9 * (1 - ru)) }, this.fxSvg);
        for (const d of f.list) { const q = dropAt(d, lt, 26); if (!q) continue; sv("ellipse", { cx: 0, cy: 0, rx: f2(q.w / 2), ry: f2(q.h / 2), fill: f.color, opacity: f2(q.a), transform: `translate(${f2(f.x + q.x)},${f2(f.y + q.y)}) rotate(${f2(q.rot)})` }, this.fxSvg); }
      }
    }
    // E17: the click splat at the bar's LEFT end, in the button's own colour (ui-splat-left-side), under the bar
    renderSplat(t) {
      this.splatSvg.replaceChildren();
      const lt = t - this.splatAt; if (lt < 0 || lt > 1.6) return;
      let s = lt < 0.08 ? lerp(0, 1.15, E.outQuart(lt / 0.08)) : lt < 0.18 ? lerp(1.15, 1, E.outCubic((lt - 0.08) / 0.1)) : 1;
      let a = 1; const lv = t - this.splatLeave; if (lv > 0) { a = 1 - u01(lv, 0.4); s *= 1 - 0.15 * u01(lv, 0.4); }
      if (a <= 0) return;
      const R = M.view.splat;
      sv("path", { d: SPLAT_D, fill: C.view, opacity: f2(a), transform: `translate(44,741) rotate(-18) scale(${f2(R * s)})` }, this.splatSvg);
      for (const d of this.splatDrops) { const q = dropAt(d, lt, R); if (!q) continue; sv("ellipse", { cx: 0, cy: 0, rx: f2(q.w / 2), ry: f2(q.h / 2), fill: C.view, opacity: f2(q.a * a), transform: `translate(${f2(44 + q.x)},${f2(741 + q.y)}) rotate(${f2(q.rot)})` }, this.splatSvg); }
    }
  }

  // ================================================================ the lobby (live layout around the panel)
  // o: { x, y, W, H, device: pc | tv | tablet | phone, pt (canvas px per point), size (MissionsSize), bg, data, open (at rest) }
  class Lobby {
    constructor(parent, o) {
      this.o = o = Object.assign({ x: 0, y: 0, W: 1920, H: 1080, device: "pc", pt: 1, size: 1.25, bg: "lobby_fixed.jpg", open: true }, o);
      const W = o.W, H = o.H, dev = o.device, pt = o.pt;
      this.root = el("div", "mp-root", parent);
      css(this.root, { left: o.x + "px", top: o.y + "px", width: W + "px", height: H + "px" });
      const bg = el("img", "mp-bg", this.root); bg.src = o.bg.includes("/") ? o.bg : BG + o.bg;
      const scrim = el("div", "mp-scrim", this.root); scrim.style.height = H * 0.3 + "px";
      this.inset = dev === "phone" ? { l: 47 * pt, r: 47 * pt, t: 0, b: 21 * pt } : dev === "tablet" ? { l: 0, r: 0, t: 0, b: 20 * pt } : dev === "tv" ? { l: 0.05 * W, r: 0.05 * W, t: 0.05 * H, b: 0.05 * H } : { l: 0, r: 0, t: 0, b: 0 };
      this.u = Math.min(W / 1920, H / 1080);
      this.m = dev === "tv" ? 1.12 : 1;
      const u = this.u, m = this.m, I = this.inset;
      this.sec = {};
      // a section = a design-space group placed by (design anchor -> screen point, scale); its inner group moves
      const mk = (name, ax, ay, sx, sy, k) => {
        const g = el("div", "mp-g", this.root), s = u * k;
        g.style.transform = `translate(${f2(sx - ax * s)}px, ${f2(sy - ay * s)}px) scale(${s.toFixed(5)})`;
        const inner = el("div", "mp-sub", g);
        const sec = { g, inner, ax, ay, sx, sy, s, a: K.val(1), dx: K.val(0), dy: K.val(0), k: K.val(1) };
        this.sec[name] = sec; return sec;
      };
      const drop = 14; // BottomDrop 18 at the bar's scale, as measured live
      const bot = H - I.b;
      // bottom row: bar x1.25 (bottom centre), PLAY x1.55 (its pivot), party x1.25 (left edge, beside PLAY)
      const bar = mk("bar", 960, 1080, W / 2, bot + drop * u * m, 1.25 * m);
      // (two windows: the LOADOUT gun's tip rises to y 930 left of PLAY, PLAY's shadow reaches y 936)
      crop(bar.inner, ART + "hud_bottom.png", [569, 857.04, 720, 277.96], [569, 929, 292, 206]);
      crop(bar.inner, ART + "hud_bottom.png", [569, 857.04, 720, 277.96], [861, 937, 428, 198]);
      const play = mk("play", 960, 932, W / 2, bot - 166 * u * m + drop * u * m * 0, 1.55 * m);
      crop(play.inner, ART + "hud_bottom.png", [569, 857.04, 720, 277.96], [858, 857.04, 204, 84]);
      const party = mk("party", 1071, 895, W / 2 + 173 * u * m, bot - 219 * u * m, 1.25 * m);
      crop(party.inner, ART + "hud_bottom.png", [569, 857.04, 720, 277.96], [1068, 857.04, 115, 76]);
      // coins / gems (bottom-left, CurrencyScale 0.8 from the 11-02 corrections, BottomDrop 18)
      const cur = mk("currency", 0, 1080, I.l, bot, 0.8 * m);
      img(cur.inner, ART + "hud_currency.png", [19, 916, 270, 142.49]);
      this.coinsTop = bot - (1080 - 916) * u * m * 0.8;
      // top-right: status line + gear (TopBarSize 1.75 / StatusSize 1.25) and the players list (PlayersSize 1.3), 1080p px
      const tr = mk("corner", 1920, 0, W - I.r, I.t, 1 * m);
      img(tr.inner, ART + "hud_status.png", [1222, 64.7, 523.4, 32.6]);
      const gear = el("div", "", tr.inner); css(gear, { position: "absolute", left: 1757.5 + "px", top: 50.5 + "px", width: "59px", height: "59px", borderRadius: "50%", background: "rgba(20,20,26,.9)", boxShadow: "0 2px 4px rgba(0,0,0,.35)" });
      img(gear, PARTS + "tb_settings@4x.png", [11.5, 11.5, 36, 36]);
      const lb = el("div", "mp-sub", tr.inner); css(lb, { transformOrigin: "1920px 0px", transform: "translate(0px, 26px) scale(1.3)" });
      img(lb, PARTS + "lb_head_bar.png", [1581.16, 75.08, 264, 42]);
      img(lb, PARTS + "lb_trophy.png", [1784.14, 77, 34, 34]);
      img(lb, PARTS + "lb_arrow.png", [1539.3, 76.7, 35, 42]);
      txt(lb, "PLAYERS [24 / 25]", 1596.5, 96, 17, "#fff", "left");
      const ROWS = [["InkDasher", 14, "lb_row1_bar", 1581.16, 117.08, 264], ["SquidKid_7", 12, "lb_row2_bar", 1576.16, 160.08, 269], ["LiamBorn", 10, "you", 1548.16, 202.08, 342], ["TurfLord", 9, "lb_row4_bar", 1576.16, 246.08, 269], ["SplatQueen", 8, "lb_row5_bar", 1578.16, 287.08, 267]];
      const cys = [136, 179, 222, 265, 306];
      ROWS.forEach(([nm, w, bar2, x, y, wd], i) => {
        if (bar2 === "you") img(lb, PARTS + "lb_you_bar.png", [x, y, wd, 44]); else img(lb, PARTS + bar2 + ".png", [x, y, wd, 42]);
        const col = bar2 === "you" ? "#141418" : "#fff";
        txt(lb, nm, 1596.75, cys[i] + 1, 17.5, col, "left"); txt(lb, String(w), 1801.15, cys[i] + 1, 17.5, col);
      });
      // Roblox's own buttons (top-left, 44 pt)
      this.rbx = [];
      const x0 = I.l + 12 * pt, y0 = 12 * pt, hh = 44 * pt;
      const a1 = el("div", "mp-rbx", this.root); css(a1, { left: x0 + "px", top: y0 + "px", width: hh + "px", height: hh + "px", borderRadius: 12 * pt + "px" });
      a1.innerHTML = `<svg viewBox="0 0 44 44"><rect x="13" y="13" width="18" height="18" rx="2.5" transform="rotate(15 22 22)" fill="none" stroke="#fff" stroke-width="3.2"/><rect x="19.5" y="19.5" width="5" height="5" transform="rotate(15 22 22)" fill="#fff"/></svg>`;
      const a2 = el("div", "mp-rbx", this.root); css(a2, { left: x0 + hh + 8 * pt + "px", top: y0 + "px", width: 88 * pt + "px", height: hh + "px", borderRadius: 12 * pt + "px" });
      a2.innerHTML = `<svg viewBox="0 0 88 44"><path d="M14 14 h18 a3 3 0 0 1 3 3 v9 a3 3 0 0 1 -3 3 h-9 l-6 5 v-5 h-3 a3 3 0 0 1 -3 -3 v-9 a3 3 0 0 1 3 -3z" fill="none" stroke="#fff" stroke-width="2.6"/><circle cx="56" cy="22" r="2.6" fill="#fff"/><circle cx="64" cy="22" r="2.6" fill="#fff"/><circle cx="72" cy="22" r="2.6" fill="#fff"/></svg>`;
      this.rbx = [a1, a2];
      this.topLimit = y0 + hh + 8 * pt;
      // phone: a dim behind the open drawer
      this.dim = el("div", "mp-dim", this.root); this.dimA = K.val(0);
      // the Missions Panel: left-centre, MissionsSize (★ 1.25); TV x1.12; never within 24 px of the coins
      this.phone = dev === "phone";
      const k = this.phone ? M.drawer.k : o.size * m;
      let s = u * k;
      const band0 = this.topLimit, band1 = (this.phone ? H - I.b : this.coinsTop - 24 * u);
      if (448 * s > band1 - band0) s = (band1 - band0) / 448;
      let cy = this.phone ? (band0 + band1) / 2 : I.t + (H - I.t - I.b) / 2;
      cy = clamp(cy, band0 + 224 * s, band1 - 224 * s);
      this.panelScale = s; this.panelCy = cy;
      // phone: the drawer slides inside a clip that starts at the safe edge (Roblox: a ClipsDescendants frame), so the tucked
      // panel never shows in the notch strip
      let host = this.root, hx = I.l;
      if (this.phone) { host = el("div", "", this.root); css(host, { position: "absolute", left: I.l + "px", top: 0, width: W - I.l + "px", height: H + "px", overflow: "hidden" }); hx = 0; }
      const pg = el("div", "mp-g", host);
      pg.style.transform = `translate(${f2(hx)}px, ${f2(cy - 540 * s)}px) scale(${s.toFixed(5)})`;
      this.sec.missions = { g: pg, s, a: K.val(1), dx: K.val(0), dy: K.val(0), k: K.val(1), ax: 0, ay: 540, inner: pg, panel: true };
      this.panel = new Panel(this, pg, o.data || MP.sample());
      // phone (★ D37, revised 11-12): starts tucked away; your arrow at the safe edge opens the drawer x1.75 over a dim
      if (this.phone || o.closed) this.panel.out.set(1);
      // overlays: missions page (stand-in), wipe, safe area, hit areas, focus ring
      this.page = el("img", "mp-page", this.root); this.page.src = ART + "missions_page.jpg"; this.pageA = K.val(0);
      this.wipeSvg = sv("svg", { class: "mp-svg", width: W, height: H, viewBox: `0 0 ${W} ${H}` }, this.root);
      this.WIPES = [];
      if (dev === "tv") { this.safe = el("div", "mp-safe", this.root); css(this.safe, { left: I.l + "px", top: I.t + "px", width: W - I.l - I.r + "px", height: H - I.t - I.b + "px" }); this.safeA = K.val(0); }
      this.hitLayer = el("div", "mp-sub", this.root); css(this.hitLayer, { width: W + "px", height: H + "px" }); this.hitA = K.val(0); this.hitDrawn = false;
      this.focusE = el("div", "mp-focus", this.root); this.focusA = K.val(0); this.focusOn = null; this.focusAt = -100;
      this.visible = true;
      this.hudOpen = o.open;
      if (!o.open) for (const k2 in this.sec) { this.sec[k2].a.set(0); }
      if (!o.open) this.panel.a.set(0);
      K.onRender((t) => this.render(t));
    }
    // the lobby HUD lands (sections), then the panel (M18)
    open(t) {
      const ctx = ["bar", "play", "party", "currency", "corner"];
      for (const n of ctx) { const s = this.sec[n]; s.a.set(0); }
      K.at(t, () => {
        const S = this.sec;
        S.bar.dy.set(40); S.bar.dy.to(0, 300, "outCubic"); S.bar.a.to(1, 200, "linear");
        S.party.a.to(1, 200, "linear", 150); S.party.dy.set(24); S.party.dy.to(0, 300, "outCubic", 150);
        S.play.k.set(1.2); S.play.k.to(1, 220, E.outBack, 150); S.play.a.to(1, 120, "linear", 150);
        S.currency.dx.set(-60); S.currency.dx.to(0, 300, "outCubic", 100); S.currency.a.to(1, 200, "linear", 100);
        S.corner.dx.set(60); S.corner.dx.to(0, 300, "outCubic", 100); S.corner.a.to(1, 200, "linear", 100);
      });
      this.panel.open(t);
    }
    // M19 quick pop of the whole HUD (back from a menu)
    quick(t) {
      K.at(t, () => {
        for (const n of ["bar", "play", "party", "currency", "corner"]) { const s = this.sec[n]; s.dx.set(0); s.dy.set(0); s.k.set(0.15); s.k.to(1, 260, E.outBack); s.a.set(0); s.a.to(1, 100, "linear"); }
      });
      this.panel.quick(t);
    }
    exit(t) {
      K.at(t, () => {
        const S = this.sec;
        S.bar.dy.to(60, 220, "inCubic"); S.bar.a.to(0, 120, "linear", 100);
        S.play.dy.to(60, 220, "inCubic"); S.play.a.to(0, 120, "linear", 100);
        S.party.dy.to(60, 220, "inCubic"); S.party.a.to(0, 120, "linear", 100);
        S.currency.dx.to(-80, 220, "inCubic"); S.currency.a.to(0, 120, "linear", 100);
        S.corner.dx.to(80, 220, "inCubic"); S.corner.a.to(0, 120, "linear", 100);
      });
      this.panel.exit(t);
    }
    // VIEW ALL MISSIONS pressed: pop + splat (E17), the open wipe (lime), the HUD leaves under it, the page shows
    openPage(t) {
      K.at(t, () => this.panel.press(t));
      const w = M.wipe, at = t + 0.12;
      K.at(at, () => { const [x, y] = this.pointOf(this.panel.viewBar); this.WIPES.push({ at, x, y, color: C.lime }); });
      this.exit(at + w.cover * 0.6);
      K.at(at + w.cover, () => { this.pageA.set(1); this.dimA.set(0); if (this.phone) this.panel.out.set(1); });
      return at + w.cover + w.hold + w.hole;
    }
    closePage(t) { K.at(t, () => this.pageA.to(0, 150, "linear")); this.quick(t + 0.1); }
    // M26: your arrow opens / tucks the panel away; on a phone it is a drawer over a dim (tap outside closes it too)
    toggleMissions(t, open) { K.at(t, () => { this.panel.setOpen(open, t); if (this.phone) this.dimA.to(open ? 1 : 0, 200, "linear"); }); }
    toggleDrawer(t, open) { this.toggleMissions(t, open); }
    focus(target, t) { K.at(t, () => { this.focusOn = target; this.focusAt = t; this.focusA.to(target ? 1 : 0, 120, "outCubic"); }); }
    showSafe(on, t) { K.at(t, () => this.safeA && this.safeA.to(on ? 1 : 0, 200)); }
    showHits(on, t) { K.at(t, () => this.hitA.to(on ? 1 : 0, 200)); }
    // stage-free helpers: a design element's rect in this lobby's px
    rectOf(e) {
      const r = e.getBoundingClientRect(), s = this.root.getBoundingClientRect(), kx = s.width / this.o.W, ky = s.height / this.o.H;
      return [(r.left - s.left) / kx, (r.top - s.top) / ky, r.width / kx, r.height / ky];
    }
    pointOf(e) { const [x, y, w, h] = this.rectOf(e); return [x + w / 2, y + h / 2]; }
    // stage px (for the demo cursor)
    stageCentre(e) { return K.centre(e); }
    render(t) {
      this.root.style.display = this.visible ? "block" : "none";
      if (!this.visible) return;
      for (const n of ["bar", "play", "party", "currency", "corner"]) {
        const s = this.sec[n], k = s.k.v;
        s.inner.style.transformOrigin = `${s.ax}px ${s.ay}px`;
        s.inner.style.transform = `translate(${f2(s.dx.v / s.s)}px, ${f2(s.dy.v / s.s)}px) scale(${k.toFixed(4)})`;
        s.inner.style.opacity = s.a.v.toFixed(3);
      }
      for (const e of this.rbx) e.style.opacity = (1 - this.pageA.v).toFixed(3);
      this.panel.render(t);
      this.dim.style.opacity = (this.dimA.v * 1).toFixed(3);
      this.dim.style.display = this.dimA.v > 0.001 ? "block" : "none";
      this.page.style.opacity = this.pageA.v.toFixed(3);
      this.page.style.display = this.pageA.v > 0.001 ? "block" : "none";
      if (this.safe) this.safe.style.opacity = this.safeA.v;
      if (this.hitA.v > 0.001 && !this.hitDrawn) this.drawHits();
      this.hitLayer.style.opacity = this.hitA.v;
      // focus ring around the focused control
      if (this.focusOn) {
        const e = this.focusOn === "view" ? this.panel.viewBar : this.focusOn === "arrow" ? this.panel.arrowSvg : this.focusOn === "play" ? this.sec.play.inner.firstChild : this.focusOn;
        let [x, y, w, h] = this.rectOf(e);
        if (this.focusOn === "view") h *= 40 / 42.91;
        const g = 6 * this.u, q = E.outCubic(u01(t - this.focusAt, 0.12)), sc = lerp(1.15, 1, q);
        css(this.focusE, { left: f2(x - g) + "px", top: f2(y - g) + "px", width: f2(w + 2 * g) + "px", height: f2(h + 2 * g) + "px", transform: `scale(${sc.toFixed(3)})` });
      }
      this.focusE.style.opacity = this.focusA.v.toFixed(3);
      this.renderWipes(t);
    }
    drawHits() {
      this.hitDrawn = true;
      const hp = 44 * this.o.pt;
      const add = (e, pad) => { let [x, y, w, h] = this.rectOf(e); const cx = x + w / 2, cy = y + h / 2; w = Math.max(w, hp); h = Math.max(h, hp); const d = el("div", "mp-hit", this.hitLayer); css(d, { left: f2(cx - w / 2) + "px", top: f2(cy - h / 2) + "px", width: f2(w) + "px", height: f2(h) + "px" }); };
      add(this.panel.viewBar);
      add(this.panel.arrowSvg);
    }
    renderWipes(t) { // OpenWipe: ink covers from the button, holds, a splat-shaped hole opens (3x speed)
      this.wipeSvg.replaceChildren();
      const W = this.o.W, H = this.o.H, k = Math.hypot(W, H) / 2200, w0 = M.wipe;
      for (const w of this.WIPES) {
        const lt = t - w.at; if (lt < 0) continue;
        const holeAt = w0.cover + w0.hold;
        if (lt > holeAt + w0.hole + 0.05) continue;
        if (lt >= holeAt) {
          const u = E.outCubic(u01(lt - holeAt, w0.hole)), id = `mw${Math.round(w.at * 1000)}_${Math.round(W)}`;
          const g = sv("g", {}, this.wipeSvg), mk = sv("mask", { id }, g);
          sv("rect", { x: 0, y: 0, width: W, height: H, fill: "#fff" }, mk);
          sv("path", { d: WIPE_D, fill: "#000", transform: `translate(${W / 2},${H * 0.52}) rotate(${f2(-12 + 18 * u)}) scale(${f2(1350 * k * u)})` }, mk);
          sv("rect", { x: 0, y: 0, width: W, height: H, fill: w.color, mask: `url(#${id})` }, g);
        } else {
          const u = E.outQuart(u01(lt, w0.cover)), rr = lerp(40, 2400, u) * k;
          sv("path", { d: WIPE_D, fill: w.color, transform: `translate(${f2(w.x)},${f2(w.y)}) rotate(${f2(24 * (1 - u))}) scale(${f2(rr)})` }, this.wipeSvg);
          if (lt < w0.cover) for (let i = 0; i < 9; i++) { const ang = i * 0.7 + 0.3, dd = rr * 0.55 + 60 * k; sv("circle", { cx: f2(w.x + Math.cos(ang) * dd), cy: f2(w.y + Math.sin(ang) * dd), r: f2((18 + 10 * Math.sin(i)) * k), fill: w.color }, this.wipeSvg); }
        }
      }
    }
  }
  MP.Lobby = Lobby;
  MP.Panel = Panel;
  MP.E = E; MP.u01 = u01; MP.lerp = lerp; MP.clamp = clamp; MP.el = el; MP.css = css; MP.f2 = f2;
})();
