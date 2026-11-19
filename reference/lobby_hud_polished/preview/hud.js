// LobbyHUDNewPolished motion preview. Draws the Figma group "LobbyHUDNewPolished" (Splatoon UI > InkShot, 1256:83) and
// the Leaderboard group over it (1443:69) from their own layer exports, at the frame's positions, in a viewport of any
// size and device (PC, TV, tablet, phone), with the motion PLAN.md §5 proposes. One LobbyHud per viewport, so the
// scaling video can show several devices at once. Everything is a pure function of the kit clock (K.t): the same frame
// number always draws the same picture.
(() => {
  "use strict";
  // ------------------------------------------------------------------ maths
  const lerp = (a, b, u) => a + (b - a) * u;
  const clamp = (x, a = 0, b = 1) => Math.max(a, Math.min(b, x));
  const outQuart = (u) => 1 - Math.pow(1 - u, 4);
  const outCubic = (u) => 1 - Math.pow(1 - u, 3);
  const inCubic = (u) => u * u * u;
  const inOutSine = (u) => -(Math.cos(Math.PI * u) - 1) / 2;
  const inOutCubic = (u) => (u < 0.5 ? 4 * u * u * u : 1 - Math.pow(-2 * u + 2, 3) / 2);
  const outBack = (u, s = 1.70158) => 1 + (s + 1) * Math.pow(u - 1, 3) + s * Math.pow(u - 1, 2);
  const u01 = (t, d) => clamp(t / d, 0, 1);
  const wob = (t, amp, hz = 5, decay = 6) => (t <= 0 ? 0 : amp * Math.exp(-decay * t) * Math.sin(2 * Math.PI * hz * t));
  const shake = (t, dur, amp, hz = 13) => (t <= 0 || t >= dur ? 0 : amp * (1 - t / dur) * Math.sin(2 * Math.PI * hz * t));
  function pop(t, dur = 0.3, from = 0, peak = 1.15) {
    if (t <= 0) return from;
    const u = t / dur;
    if (u >= 1) return 1;
    if (u < 0.55) return lerp(from, peak, outQuart(u / 0.55));
    return lerp(peak, 1, outCubic((u - 0.55) / 0.45));
  }
  // live LobbyScreen Motion.quick: back from a menu, 0.26 s outBack from x0.15
  const quick = (t) => (t <= 0 ? 0.15 : t >= 0.26 ? 1 : lerp(0.15, 1, outBack(t / 0.26, 1.6)));

  // ------------------------------------------------------------------ InkSplat (ports of Client.UI.InkSplat, ts 4 = the 1/4-speed ink look)
  const Presets = {
    Splat: { From: 0.2, Peak: 1.12, Hit: 0.09, Settle: 0.14, Turn: 24 },
    Dot: { From: 0, Peak: 1.15, Hit: 0.06, Settle: 0.08, Turn: 0 },
    Stamp: { From: 1.6, Peak: 0.96, Hit: 0.08, Settle: 0.1, Turn: 6 },
  };
  function land(t, p, ts = 4, sign = 1, turn) {
    const tp = t / ts, tr = -(turn === undefined ? p.Turn : turn) * sign;
    if (tp <= 0) return { s: p.From, r: tr, a: 0 };
    const a = clamp(tp / 0.04);
    if (tp < p.Hit) { const u = outQuart(tp / p.Hit); return { s: lerp(p.From, p.Peak, u), r: tr * (1 - 0.85 * u), a }; }
    const u = outCubic(clamp((tp - p.Hit) / p.Settle));
    return { s: lerp(p.Peak, 1, u), r: tr * 0.15 * (1 - u), a };
  }
  const NEVER = { s: 1, r: 0, a: 1 };
  function dry(t, ts = 4) { const tp = t / ts; if (tp <= 0) return { s: 1, a: 1 }; let u = clamp(tp / 0.16); u *= u; return { s: 1 - 0.15 * u, a: 1 - u }; }
  function punch(t, peak = 1.12, ts = 4) {
    const tp = t / ts;
    if (tp <= 0 || tp >= 0.22) return 1;
    if (tp < 0.06) return lerp(1, peak, outQuart(tp / 0.06));
    return lerp(peak, 1, outCubic((tp - 0.06) / 0.16));
  }
  function burst(t, ts = 4) {
    const tp = t / ts;
    if (tp <= 0 || tp >= 0.4) return { s: 1, a: 0 };
    if (tp < 0.08) return { s: lerp(0.35, 1, outQuart(tp / 0.08)), a: 0.9 * clamp(tp / 0.03) };
    const u = clamp((tp - 0.08) / 0.32);
    return { s: lerp(1, 1.12, outCubic(u)), a: 0.9 * (1 - u * u) };
  }
  function press(t) { // live HudMotion.press: 0.93 -> 1.06 -> 1 in 0.26 s
    if (t <= 0 || t >= 0.26) return 1;
    if (t < 0.05) return lerp(1, 0.93, outQuart(t / 0.05));
    if (t < 0.12) return lerp(0.93, 1.06, outQuart((t - 0.05) / 0.07));
    return lerp(1.06, 1, outCubic((t - 0.12) / 0.14));
  }
  function rng(seed) { let s = Math.floor(seed) % 2147483647; if (s <= 0) s += 2147483646; return () => { s = (s * 48271) % 2147483647; return s / 2147483647; }; }
  function drops(count, o = {}, seed = 1) {
    const next = rng(seed), arc = o.Arc || 2 * Math.PI, full = arc >= 2 * Math.PI - 1e-6, span = arc / Math.max(count, 1);
    const first = full ? next() * span : (o.Direction || 0) - arc / 2;
    const dist = o.Distance || [0.15, 0.55], size = o.Size || [12, 26], hold = o.Hold || 0.35, list = [];
    for (let i = 1; i <= count; i++) list.push({ Angle: first + span * (i - 0.5) + (next() - 0.5) * span * 0.7, Distance: lerp(dist[0], dist[1], next()), Size: lerp(size[0], size[1], next()), Delay: next() * 0.025, Hold: hold + next() * 0.2 });
    return list;
  }
  function drop(t, d, radius, o = {}, ts = 4) {
    const tp = t / ts - d.Delay, fade = o.Fade || 0.3;
    if (tp <= 0 || tp >= d.Hold + fade) return null;
    const slow = Math.exp(-(o.Drag || 14) * tp), r = radius * ((o.Start === undefined ? 0.9 : o.Start) + d.Distance * (1 - slow)), stretch = 1 + 1.4 * slow;
    let grow = tp < 0.05 ? lerp(0.5, 1, tp / 0.05) : 1, alpha = 1;
    if (tp > d.Hold) { const u = clamp((tp - d.Hold) / fade); alpha = 1 - u; grow *= 1 - 0.5 * u; }
    return { x: Math.cos(d.Angle) * r, y: Math.sin(d.Angle) * r * (o.Squash || 1) + (o.Gravity || 0) * tp * tp, w: d.Size * grow * stretch, h: (d.Size * grow) / Math.sqrt(stretch), rot: (d.Angle * 180) / Math.PI, a: alpha };
  }
  function blobPath(r, seed = 1, bumps = 7, wobble = 0.16, n = 28) {
    const next = rng(seed * 97 + 13), ph = next() * Math.PI * 2, ph2 = next() * Math.PI * 2, pts = [];
    for (let i = 0; i < n; i++) {
      const a = (i / n) * Math.PI * 2, k = 1 + wobble * Math.sin(a * bumps + ph) + wobble * 0.5 * Math.sin(a * (bumps + 3) + ph2) + (next() - 0.5) * wobble * 0.5;
      pts.push([Math.cos(a) * r * k, Math.sin(a) * r * k]);
    }
    let d = `M${pts[0][0].toFixed(1)},${pts[0][1].toFixed(1)}`;
    for (let i = 0; i < n; i++) {
      const p0 = pts[(i - 1 + n) % n], p1 = pts[i], p2 = pts[(i + 1) % n], p3 = pts[(i + 2) % n];
      d += `C${(p1[0] + (p2[0] - p0[0]) / 6).toFixed(1)},${(p1[1] + (p2[1] - p0[1]) / 6).toFixed(1)} ${(p2[0] - (p3[0] - p1[0]) / 6).toFixed(1)},${(p2[1] - (p3[1] - p1[1]) / 6).toFixed(1)} ${p2[0].toFixed(1)},${p2[1].toFixed(1)}`;
    }
    return d + "Z";
  }

  // ------------------------------------------------------------------ DOM helpers
  const NS = "http://www.w3.org/2000/svg";
  const el = (tag, cls, parent, html) => { const e = document.createElement(tag); if (cls) e.className = cls; if (html != null) e.innerHTML = html; if (parent) parent.appendChild(e); return e; };
  const sv = (tag, attrs, parent) => { const e = document.createElementNS(NS, tag); for (const k in attrs) e.setAttribute(k, attrs[k]); if (parent) parent.appendChild(e); return e; };
  const css = (e, o) => Object.assign(e.style, o);
  const f2 = (v) => (+v).toFixed(2);
  const hexRgb = (c) => { const n = parseInt(c.slice(1), 16); return [(n >> 16) & 255, (n >> 8) & 255, n & 255]; };
  const mix = (a, b, u) => { const A = hexRgb(a), B = hexRgb(b); return `rgb(${A.map((v, i) => Math.round(lerp(v, B[i], clamp(u)))).join(",")})`; };
  const ART = "art/parts/";
  function img(parent, file, r, extra) {
    const i = el("img", "hp-img", parent);
    i.src = file.includes("/") ? file : ART + file + ".png";
    css(i, { left: r[0] + "px", top: r[1] + "px", width: r[2] + "px", height: r[3] + "px" });
    if (extra) css(i, extra);
    return i;
  }
  // a full-frame group whose transforms pivot on a design point
  function grp(parent, ox = 960, oy = 540) { const g = el("div", "hp-g", parent); g.style.transformOrigin = `${ox}px ${oy}px`; return g; }
  const T = (tx = 0, ty = 0, s = 1, r = 0, sy) => `translate(${f2(tx)}px, ${f2(ty)}px) rotate(${f2(r)}deg) scale(${(+s).toFixed(4)}, ${(sy === undefined ? +s : +sy).toFixed(4)})`;

  // ------------------------------------------------------------------ text, placed where Figma draws the glyphs
  const mctx = document.createElement("canvas").getContext("2d");
  const FAM = { fred: '"FredokaOne"', luck: '"LuckiestGuy"', mont: '"MontserratX"' };
  function meas(fam, weight, size, text, ls = 0) { mctx.font = `${weight} ${size}px ${fam}`; mctx.letterSpacing = ls + "px"; return mctx.measureText(text); }
  class Txt {
    // o: { fam, weight, size, x, cy, align: left | center | right, ref (the Figma string), refW (its glyph width in Figma), color, stroke (outside px), shadow [dx, dy, colour], ls }
    constructor(parent, text, o) {
      this.o = Object.assign({ fam: FAM.fred, weight: 400, align: "left", ls: 0 }, o);
      this.e = el("div", "hp-txt", parent);
      const e = this.e;
      e.style.fontFamily = this.o.fam; e.style.fontWeight = this.o.weight;
      if (this.o.color) e.style.color = this.o.color;
      if (this.o.stroke) e.style.webkitTextStroke = `${this.o.stroke * 2}px ${this.o.strokeColor || "#0a0712"}`;
      if (this.o.shadow) e.style.textShadow = `${this.o.shadow[0]}px ${this.o.shadow[1]}px 0 ${this.o.shadow[2]}`;
      if (this.o.ls) e.style.letterSpacing = this.o.ls + "px";
      this.text = null; this.size = null; this.key = null;
      this.set(text);
    }
    set(text) { text = String(text); if (text === this.text) return this; this.text = text; this.e.textContent = text; return this; }
    layout() {
      if (!document.fonts.check(`${this.o.weight} 20px ${this.o.fam}`)) return;
      const o = this.o;
      if (this.size === null) {
        this.size = o.size;
        if (o.refW) { const m = meas(o.fam, o.weight, o.size, o.ref || this.text, o.ls); this.size = (o.size * o.refW) / (m.actualBoundingBoxLeft + m.actualBoundingBoxRight); }
        const r = meas(o.fam, o.weight, this.size, o.ref || this.text, o.ls);
        this.baseOff = (r.actualBoundingBoxAscent - r.actualBoundingBoxDescent) / 2; // baseline that centres the Figma string's glyphs on cy
        this.e.style.fontSize = this.size + "px";
      }
      const key = `${this.text}|${o.x}|${o.cy}|${o.align}`;
      if (this.key === key) return;
      this.key = key;
      const base = o.cy + this.baseOff;
      const m = meas(o.fam, o.weight, this.size, this.text, o.ls), L = Math.round(this.size * 1.3);
      const top = base - ((L - (m.fontBoundingBoxAscent + m.fontBoundingBoxDescent)) / 2 + m.fontBoundingBoxAscent);
      const gl = m.actualBoundingBoxLeft, gr = m.actualBoundingBoxRight;
      const left = o.align === "center" ? o.x - (gr - gl) / 2 : o.align === "right" ? o.x - gr : o.x + gl;
      this.w = gl + gr;
      css(this.e, { left: left + "px", top: top + "px", lineHeight: L + "px", height: L + "px" });
    }
  }

  let outlineN = 0;
  class OutlineText { // Figma's "1v1": black at 52 % with a 5 px white OUTSIDE stroke (an SVG mask keeps the stroke outside)
    constructor(parent, text, o) {
      this.o = o; this.n = ++outlineN; this.text = null; this.size = null;
      this.svg = sv("svg", { class: "hp-svg", width: 1920, height: 1080, viewBox: "0 0 1920 1080" }, parent);
      const defs = sv("defs", {}, this.svg);
      const mk = sv("mask", { id: "otm" + this.n, maskUnits: "userSpaceOnUse", x: 0, y: 0, width: 1920, height: 1080 }, defs);
      sv("rect", { x: 0, y: 0, width: 1920, height: 1080, fill: "black" }, mk);
      this.tStroke = sv("text", { fill: "white", stroke: "white", "stroke-width": o.stroke * 2, "stroke-linejoin": "round" }, mk);
      this.tCut = sv("text", { fill: "black" }, mk);
      sv("rect", { x: 0, y: 0, width: 1920, height: 1080, fill: "#fff", mask: `url(#otm${this.n})` }, this.svg);
      this.tFill = sv("text", { fill: "#000", "fill-opacity": 0.52 }, this.svg);
      this.set(text);
    }
    set(text) { text = String(text); if (text === this.text) return; this.text = text; for (const e of [this.tStroke, this.tCut, this.tFill]) e.textContent = text; this.placed = false; }
    layout() {
      if (!document.fonts.check('20px "FredokaOne"')) return;
      const o = this.o;
      if (this.size === null) {
        const m = meas(FAM.fred, 400, o.size, o.ref); this.size = (o.size * o.refW) / (m.actualBoundingBoxLeft + m.actualBoundingBoxRight);
        const r = meas(FAM.fred, 400, this.size, o.ref); this.baseOff = (r.actualBoundingBoxAscent - r.actualBoundingBoxDescent) / 2;
      }
      if (this.placed) return;
      this.placed = true;
      let size = this.size, m = meas(FAM.fred, 400, size, this.text);
      const w = m.actualBoundingBoxLeft + m.actualBoundingBoxRight;
      if (o.maxW && w > o.maxW) { size *= o.maxW / w; m = meas(FAM.fred, 400, size, this.text); } // longer mode names shrink to fit (D27)
      // centred on the card; a name wider than "1v1" keeps its left edge and grows right, clear of the character
      const gw = m.actualBoundingBoxLeft + m.actualBoundingBoxRight, left = Math.max(o.cx - gw / 2, o.cx - o.refW / 2);
      const x = left + m.actualBoundingBoxLeft, y = o.cy + this.baseOff * (size / this.size);
      for (const e of [this.tStroke, this.tCut, this.tFill]) { e.setAttribute("x", f2(x)); e.setAttribute("y", f2(y)); e.setAttribute("font-size", f2(size)); e.setAttribute("font-family", "FredokaOne"); }
    }
  }

  // ------------------------------------------------------------------ the design (frame px, from the Figma render bounds)
  const R = {
    mm_box: [649.48, 55.32, 624, 154], mm_halftone: [661, 109.13, 600, 84], mm_icon: [677, 90.05, 97, 78], mm_back: [1195.96, 101.01, 50, 50],
    bar_base: [633, 953.96, 656, 97], bar_halftone: [633, 953.96, 656, 97], bar_grain: [633, 953.96, 656, 97], bar_edge: [633, 1048, 656, 4],
    hl_glow: [583, 898, 273, 234], hl_shadow: [675, 958, 85, 89], hl_holder: [681, 946, 85, 89],
    spawn_b1: [834, 816, 24, 29], spawn_b2: [837.83, 848.41, 9, 11], spawn_b3: [1065.75, 891.75, 9, 11], spawn_b4: [1068.12, 845.76, 20, 25],
    spawn_b5: [1004.48, 906.34, 20, 25], spawn_b6: [878.98, 906.34, 20, 25],
    spawn_bodyA: [848.52, 820.83, 217, 98], spawn_bodyB: [852.02, 824.33, 210, 91], spawn_shade: [855.59, 824.44, 189, 91], spawn_swirls: [855.73, 829.9, 202, 81], spawn_shine: [855.49, 831.98, 200, 73],
    slot_me: [1092, 843, 60, 62], slot_inv: [1148, 843, 60, 62],
    coin_holder: [56, 902, 233, 52], coin_add: [242.18, 906.77, 42, 42], coin_icon: [25, 898, 60, 60],
    gem_holder: [56, 978, 233, 52], gem_add: [239.8, 982.57, 42, 42], gem_icon: [19, 967, 74, 74],
    pin: [1582.86, 30.02, 15, 21],
    lb_head_bar: [1581.16, 75.08, 264, 42], lb_trophy: [1784.14, 77, 34, 34], lb_arrow: [1539.3, 76.7, 35, 42],
  };
  const TABS = [
    { k: "loadout", label: "LOADOUT", ix: 662.88, iy: 948.18, lx: 730.9, bx: 764, by: 944, ink: "#258cf7" },
    { k: "inventory", label: "INVENTORY", ix: 792.54, iy: 946, lx: 858.66, bx: 896.57, by: 942.29, ink: "#f93e4c" },
    { k: "shop", label: "SHOP", ix: 901.37, iy: 950.62, lx: 960.94, bx: 996, by: 944, ink: "#fdcf3a" },
    { k: "gamemodes", label: "GAMEMODES", ix: 1017.61, iy: 950.62, lx: 1078.16, bx: 1113, by: 944, ink: "#ff9d48" },
    { k: "pass", label: "PASS", ix: 1137.73, iy: 946.74, lx: 1195.87, bx: 1233, by: 944, ink: "#b65cf6" },
  ];
  const ICON_W = 116.25, ICON_H = 78.2, LIFT = 24.5, LABEL_CY = 1038.6;
  TABS.forEach((d, i) => { d.i = i; d.cx = d.ix + ICON_W / 2; d.cy = d.iy + ICON_H / 2; d.dx = d.cx - (662.88 + ICON_W / 2); });
  const TAB = Object.fromEntries(TABS.map((d) => [d.k, d]));
  const SLOTS = [
    { bar: "lb_row1_bar", x: 1581.16, y: 117.08, w: 264, h: 42, cy: 136 },
    { bar: "lb_row2_bar", x: 1576.16, y: 160.08, w: 269, h: 42, cy: 179 },
    { bar: "lb_row2_bar", x: 1576.16, y: 203.08, w: 269, h: 42, cy: 222 },
    { bar: "lb_row4_bar", x: 1576.16, y: 246.08, w: 269, h: 42, cy: 265 },
    { bar: "lb_row5_bar", x: 1578.16, y: 287.08, w: 267, h: 42, cy: 306 },
  ];
  // the row right of SPAWN, 56 px apart: your headshot, invite +, then the ★ D5 / D6 squares (gear; admin for admins;
  // the bundle offer while a new bundle is on sale)
  const SQUARES = { me: { cx: 1122, cy: 868 }, invite: { cx: 1178, cy: 868 }, gear: { cx: 1234, cy: 868 }, admin: { cx: 1290, cy: 868 }, offer: { cx: 1346, cy: 868 } };
  let gradN = 0;
  const INK = { spawn: "#98e519", lobby: "#b2f02c", coin: "#ffc928", gem: "#3fd2ff", navy: "#1b2140", pale: "#c9d3ff", red: "#ff5040", lime: "#b2f02c", grey: "#8c8f9c" };
  const SPAWN_C = [956.55, 869.7], SPAWN_PIV = [956.55, 912];
  // the TopBar (Figma 1522:1791, on the page over the frame): slot 0 is the right end (the gear at rest, X when open),
  // then right to left Settings, News, Daily Rewards, Codes, Playtime Rewards; 32 px apart, centre line y 46
  const TB = [
    { k: "close", label: "See less" },
    { k: "settings", label: "Settings", icon: "tb_settings@4x", size: 30 },
    { k: "news", label: "News", icon: "tb_news@4x", size: 30 },
    { k: "daily", label: "Daily Rewards", icon: "tb_daily@4x", size: 30 },
    { k: "codes", label: "Codes", icon: "tb_codes@4x", size: 24 },
    { k: "playtime", label: "Playtime Rewards", icon: "tb_playtime@4x", size: 28 },
  ];
  const TB_X0 = 1824, TB_CY = 46;
  const BOX_C = [961, 128];
  const MM2_C = [961, 168], MM2_X = [1176.06, 168.18]; // the matching bar's centre and its cancel button's centre

  // per device: section scale multipliers, safe insets, what hides (PLAN.md §6)
  const DEVICES = {
    pc: { mult: { bottom: 1, currency: 1, banner: 1, status: 1, players: 1, topbar: 1 }, touch: false, tbStep: 32 },
    tv: { mult: { bottom: 1.12, currency: 1.12, banner: 1.12, status: 1.12, players: 1.12, topbar: 1.12 }, touch: false, safe: 0.05, tbStep: 32 },
    // touch: the top bar's icons ~26 pt with buttons 44 pt apart (51 design px at these scales)
    tablet: { mult: { bottom: 1, currency: 1, banner: 1, status: 1, players: 1, topbar: 1.22 }, touch: true, tbStep: 51 },
    phone: { mult: { bottom: 1.5, currency: 1.4, banner: 1.25, status: 1.5, players: 2, topbar: 2.4 }, touch: true, compactStatus: true, playersOut: true, tbStep: 51 },
  };

  // ------------------------------------------------------------------ the HUD
  class LobbyHud {
    // o: { x, y, W, H, device, pt (viewport px per point), bg, topbar, jump, rest (settled at t 0), roster, coins, gems, badges, mode }
    constructor(parent, o = {}) {
      this.o = o = Object.assign({ x: 0, y: 0, W: 1920, H: 1080, device: "pc", bg: "lobby", rest: true, coins: 143879, gems: 0, mode: "Matchmaking" }, o);
      this.W = o.W; this.H = o.H; this.dev = DEVICES[o.device]; this.device = o.device;
      this.s = o.H / 1080;
      this.pt = o.pt || o.H / 1080;
      if (o.topbar === undefined) o.topbar = o.device !== "tv";
      if (o.jump === undefined) o.jump = this.dev.touch;
      const pt = this.pt, safe = this.dev.safe || 0;
      this.inset = o.device === "phone" ? { l: 47 * pt, r: 47 * pt, t: 0, b: 21 * pt } : o.device === "tablet" ? { l: 0, r: 0, t: 0, b: 20 * pt } : { l: safe * o.W, r: safe * o.W, t: safe * o.H, b: safe * o.H };
      this.visible = true;
      this.view = el("div", "hp-view", parent);
      css(this.view, { left: o.x + "px", top: o.y + "px", width: o.W + "px", height: o.H + "px" });
      this.world = el("div", "hp-world", this.view);
      css(this.world, { width: o.W + "px", height: o.H + "px" });
      this.cam = { z: K.val(1), cx: K.val(o.W / 2), cy: K.val(o.H / 2) };
      // background (the lobby the HUD sits on), a blurred copy for menus / the Equip frame, the scrim
      this.bg = el("img", "hp-bg", this.world);
      this.bg.src = o.bg === "figma" ? "art/bg/figma_baseplate.jpg" : o.bg === "arena" ? "art/bg/arena.jpg" : "art/bg/lobby_fixed.jpg";
      if (o.bg === "none") this.bg.style.display = "none";
      this.bgBlur = el("img", "hp-bg", this.world); this.bgBlur.src = this.bg.src; css(this.bgBlur, { filter: "blur(14px) brightness(.8)", transform: "scale(1.04)", opacity: 0 });
      this.blurA = K.val(0);
      this.scrim = el("div", "hp-scrim", this.world); css(this.scrim, { height: 320 * this.s * (this.dev.mult.bottom) + "px" });
      if (o.jump) { this.jumpE = el("div", "hp-jump", this.world); const js = 92 * pt; css(this.jumpE, { left: 0.905 * o.W - js / 2 + "px", top: 0.7 * o.H - js / 2 + "px", width: js + "px", height: js + "px" }); this.jumpE.innerHTML = `<svg viewBox="0 0 92 92" width="100%" height="100%"><path d="M46 28 L62 48 H52 V64 H40 V48 H30 Z" fill="rgba(255,255,255,.85)"/></svg>`; }
      // sections
      this.sec = {};
      const mk = (name, dx, dy, ax, ay) => { const s = el("div", "hp-sec", this.world); this.sec[name] = { e: s, dx, dy, ax, ay, k: this.dev.mult[name] || 1 }; return s; };
      mk("currency", 0, 1080, 0, 1);
      this.sec.currency.k *= o.curScale === undefined ? 0.8 : o.curScale; // coins / gems bars x0.8 (user, 11-02; gui CurrencyScale)
      mk("bottom", 960, 1080, 0.5, 1);
      mk("status", 1920, 0, 1, 0);
      mk("players", 1920, 0, 1, 0);
      mk("topbar", 1920, 0, 1, 0);
      this.menuLayer = el("div", "hp-layer", this.world);
      mk("banner", 960, 0, 0.5, 0);
      this.wipeSvg = sv("svg", { class: "hp-svg", width: o.W, height: o.H, viewBox: `0 0 ${o.W} ${o.H}` }, this.world);
      this.overlay = el("div", "hp-layer", this.world);
      if (o.topbar) this.drawTopbar();
      this.placeSections();
      // fx and soon layers per section (design px)
      for (const k in this.sec) { const s = this.sec[k]; s.under = el("div", "hp-g", s.e); s.fx = sv("svg", { class: "hp-fx", viewBox: "0 0 1920 1080" }, s.e); }
      this.FX = []; this.fxNodes = []; this.WIPES = []; this.wipeNodes = []; this.SOON = [];
      this.buildBottom(); this.buildCurrency(); this.buildStatus(); this.buildPlayers(); this.buildTopbar(); this.buildBanner();
      for (const k in this.sec) { const s = this.sec[k]; s.e.appendChild(s.fx); s.soon = el("div", "hp-g", s.e); }
      this.hitLayer = el("div", "hp-layer", this.world); this.hitA = K.val(0);
      this.safeA = K.val(0);
      if (this.dev.safe) { this.safeE = el("div", "hp-safe", this.world); css(this.safeE, { left: this.inset.l + "px", top: this.inset.t + "px", width: o.W - this.inset.l - this.inset.r + "px", height: o.H - this.inset.t - this.inset.b + "px" }); }
      // state
      this.openAt = o.rest ? -100 : null; // null = not opened yet (nothing shows)
      this.quickAt = -100; this.exitAt = null; this.hudA = K.val(1); this.focus = K.val(0); this.stAt = -100; this.plAt = -100;
      this.menu = null; this.menuA = K.val(0);
      K.onRender((t) => this.render(t));
    }

    // ---------------------------------------------------------------- layout
    placeSections() {
      const o = this.o;
      for (const k in this.sec) {
        const s = this.sec[k];
        const sx = s.ax === 0 ? this.inset.l : s.ax === 1 ? o.W - this.inset.r : o.W / 2;
        const sy = s.ay === 0 ? this.inset.t : o.H - this.inset.b;
        const sc = this.s * s.k;
        s.e.style.transform = `translate(${f2(sx)}px, ${f2(sy)}px) scale(${sc.toFixed(5)}) translate(${-s.dx}px, ${-s.dy}px)`;
        s.sx = sx; s.sy = sy; s.sc = sc;
      }
    }
    // design point (in a section) -> stage px (for the demo cursor)
    pt2(secName, x, y) {
      const s = this.sec[secName], o = this.o;
      let px = s.sx + (x - s.dx) * s.sc, py = s.sy + (y - s.dy) * s.sc;
      const z = this.cam.z.v, cx = this.cam.cx.v, cy = this.cam.cy.v;
      px = o.W / 2 + (px - cx) * z; py = o.H / 2 + (py - cy) * z;
      return [o.x + px, o.y + py];
    }
    at(name) {
      if (TAB[name]) return this.pt2("bottom", TAB[name].cx, TAB[name].cy - LIFT * 0.5);
      if (name === "spawn") return this.pt2("bottom", SPAWN_C[0], SPAWN_C[1]);
      if (SQUARES[name]) return this.pt2("bottom", this.sqPos[name].cx, this.sqPos[name].cy);
      if (name === "coinsAdd") return this.pt2("currency", 263, 928 - this.coinShift);
      if (name === "gemsAdd") return this.pt2("currency", 261, 1003);
      if (name === "cancel") { const d = this.mmDockShift(); return this.pt2("banner", 961 + (MM2_X[0] - 961) * d.s, 77 + (MM2_X[1] - 77) * d.s - d.y); }
      if (name === "arrow") return this.pt2("players", this.arrowX(K.t) + 11.5, 94 + this.tbDrop.v);
      if (name.startsWith("tb_")) return this.pt2("topbar", this.tbX(name.slice(3), K.t), TB_CY);
      if (name === "away") return this.pt2("bottom", 960, 560);
      throw new Error("no point " + name);
    }
    drawTopbar() {
      const pt = this.pt, x0 = this.inset.l + 12 * pt, y0 = 12 * pt, h = 44 * pt;
      const a = el("div", "hp-rbx", this.overlay); this.rbx = [a]; css(a, { left: x0 + "px", top: y0 + "px", width: h + "px", height: h + "px", borderRadius: 12 * pt + "px" });
      a.innerHTML = `<svg viewBox="0 0 44 44"><rect x="13" y="13" width="18" height="18" rx="2.5" transform="rotate(15 22 22)" fill="none" stroke="#fff" stroke-width="3.2"/><rect x="19.5" y="19.5" width="5" height="5" transform="rotate(15 22 22)" fill="#fff"/></svg>`;
      const b = el("div", "hp-rbx", this.overlay); this.rbx.push(b); css(b, { left: x0 + h + 8 * pt + "px", top: y0 + "px", width: 88 * pt + "px", height: h + "px", borderRadius: 12 * pt + "px" });
      b.innerHTML = `<svg viewBox="0 0 88 44"><path d="M14 14 h18 a3 3 0 0 1 3 3 v9 a3 3 0 0 1 -3 3 h-9 l-6 5 v-5 h-3 a3 3 0 0 1 -3 -3 v-9 a3 3 0 0 1 3 -3z" fill="none" stroke="#fff" stroke-width="2.6"/><circle cx="56" cy="22" r="2.6" fill="#fff"/><circle cx="64" cy="22" r="2.6" fill="#fff"/><circle cx="72" cy="22" r="2.6" fill="#fff"/></svg>`;
    }

    // ---------------------------------------------------------------- bottom: bar, tabs, the lit splat, SPAWN, squares
    buildBottom() {
      const S = this.sec.bottom.e;
      this.dripLayer = el("div", "hp-g", S);
      this.gBar = grp(S, 961, 1050);
      ["bar_base", "bar_halftone", "bar_grain", "bar_edge"].forEach((k) => img(this.gBar, k, R[k]));
      // the lit splat: glow, shadow, holder in each tab's ink (D2), cross-faded by where the light is
      this.gLight = grp(this.gBar, 723.5, 990.5);
      this.lightImgs = { glow: [], shadow: [], holder: [] };
      const sfx = (k) => (k === "loadout" ? "" : "_" + k);
      for (const part of ["glow", "shadow", "holder"]) for (const d of TABS) {
        const r = R["hl_" + part];
        const i = img(this.gLight, "hl_" + part + sfx(d.k), r, { opacity: 0 });
        if (part === "shadow") i.style.opacity = 0;
        this.lightImgs[part].push(i);
      }
      this.light = { x: 0, from: 0, to: 0, at: -100, dur: 0.26, landAt: -100 };
      this.lightA = K.val(1);
      this.tabs = TABS.map((d) => {
        const g = grp(this.gBar, d.cx, d.cy + 20);
        const icon = img(g, "icon_" + d.k, [d.ix, d.iy, ICON_W, ICON_H], { objectFit: "contain", transformOrigin: "50% 60%" });
        if (d.k === "loadout") icon.style.filter = "drop-shadow(0 3px 2px rgba(0,0,0,.45))";
        const label = new Txt(g, d.label, { size: 18, x: d.lx, cy: LABEL_CY, align: "center", ls: 0.9, ref: "LOADOUT", refW: 90.11 * (18 / 18.6) });
        return { d, g, icon, label, lit: K.val(d.k === "loadout" ? 1 : 0), landAt: -100, pressAt: -100, dropAt: null, n: 0, text: null, bLandAt: -100, bBumpAt: -100, bHideAt: null, nudgeAt: -100 };
      });
      // badges above every icon (a lifted, lit icon must not cover its neighbour's badge)
      this.tabs.forEach((tb) => {
        const d = tb.d;
        tb.bg = grp(this.gBar, d.bx + 17.5, d.by + 17.5);
        img(tb.bg, "badge", [d.bx, d.by, 35, 35]);
        tb.count = new Txt(tb.bg, "2", { size: 20, x: d.bx + 17.7, cy: d.by + 18.1, align: "center", stroke: 1.5, ref: "2" });
      });
      this.litKey = "loadout";
      this.badgeDim = false; // ★ D3: badges stay at full strength on dimmed tabs (the frame's 27 % = true)
      // SPAWN
      this.gSpawn = grp(S, SPAWN_PIV[0], SPAWN_PIV[1]);
      this.gSpawnJelly = grp(this.gSpawn, SPAWN_PIV[0], SPAWN_PIV[1]);
      const J = this.gSpawnJelly;
      this.spDrips = ["spawn_b5", "spawn_b6"].map((k) => img(J, k, R[k], { transformOrigin: "50% 10%" }));
      this.spBubbles = ["spawn_b1", "spawn_b2", "spawn_b3", "spawn_b4"].map((k) => img(J, k, R[k]));
      ["spawn_bodyA", "spawn_bodyB", "spawn_shade", "spawn_swirls", "spawn_shine"].forEach((k) => img(J, k, R[k]));
      const b = R.spawn_bodyA;
      this.spShineBox = el("div", "hp-img", J);
      css(this.spShineBox, { left: b[0] + "px", top: b[1] + "px", width: b[2] + "px", height: b[3] + "px", overflow: "hidden", webkitMaskImage: `url(${ART}spawn_bodyA.png)`, webkitMaskSize: "100% 100%" });
      this.spBand = el("div", "hp-img", this.spShineBox);
      css(this.spBand, { top: "-30px", width: "62px", height: b[3] + 60 + "px", left: "-200px", background: "linear-gradient(90deg, rgba(255,255,255,0), rgba(255,255,255,.7) 45%, rgba(255,255,255,.85) 50%, rgba(255,255,255,.7) 55%, rgba(255,255,255,0))", transform: "skewX(-18deg)" });
      this.spTitle = new Txt(this.gSpawn, "SPAWN", { size: 40, x: 955.84, cy: 871.29, align: "center", stroke: 3, shadow: [0, 2, "#0a0712"], ref: "SPAWN", refW: 134.6 });
      this.spFalls = [0, 1].map(() => img(this.dripLayer, "spawn_b5", [0, 0, 20, 25], { opacity: 0 }));
      this.sp = { hov: K.val(0), landAt: -100, pressAt: -100, text: "SPAWN", textAt: -100, shineFrom: 0.4, dripFrom: null, dripStopN: 1e9, queued: false };
      // the party row: your headshot + invite (the user's 11-02 call: "limited to 2 ... this represents a party"). The gear,
      // admin and offer squares from the first round stay in the engine but are off unless asked for (o.gear / admin / offer)
      this.sq = {};
      const sqDef = { me: "slot_me", invite: "slot_inv", gear: null, admin: null, offer: null };
      const ptPerPx = (sc) => (this.s * sc) / this.pt; // design px -> points
      const shownSq = (k) => (k === "gear" || k === "admin" || k === "offer" ? this.o[k] === true : true);
      const actionable = Object.keys(sqDef).filter((k) => k !== "me" && shownSq(k)).length;
      // two or more tappable squares side by side spread on touch screens so their 44 pt touch areas never overlap
      const step = this.dev.touch && actionable >= 2 ? Math.max(56, Math.ceil(44 / ptPerPx(this.dev.mult.bottom))) : 56;
      this.sqPos = {};
      Object.keys(sqDef).forEach((k, i) => (this.sqPos[k] = { cx: 1122 + step * i, cy: 868 }));
      // coins + / gems + are 76 px apart; on touch screens the coins row moves up until their touch areas clear
      this.coinShift = this.dev.touch ? Math.max(0, Math.ceil(44 / ptPerPx(this.sec.currency.k)) - 76) : 0;
      for (const k in sqDef) {
        const c = this.sqPos[k], g = grp(S, c.cx, c.cy);
        const dxs = c.cx - SQUARES[k].cx;
        if (sqDef[k]) { const r = R[sqDef[k]]; img(g, sqDef[k], [r[0] + dxs, r[1], r[2], r[3]]); }
        else {
          const s = sv("svg", { class: "hp-svg", width: 60, height: 62, viewBox: "0 0 60 62", style: `left:${c.cx - 30}px;top:${c.cy - 25}px;filter:drop-shadow(0 7px 2.5px rgba(0,0,0,.35))` }, g);
          const dd = sv("defs", {}, s), lg = sv("linearGradient", { id: "gs" + ++gradN + "_" + Math.round(this.o.W), x1: 0, y1: 0, x2: 0, y2: 1 }, dd);
          sv("stop", { offset: 0, "stop-color": "#666", "stop-opacity": 0 }, lg); sv("stop", { offset: 1, "stop-color": "#666", "stop-opacity": 1 }, lg);
          sv("rect", { x: 6, y: 1, width: 48, height: 48, rx: 5, fill: "#1a1a1a", stroke: `url(#${lg.id})`, "stroke-width": 2 }, s);
          const grey = "#6a6a6a";
          if (k === "gear") sv("path", { d: gearPath(30, 25, 11.5, 8.6, 8, 3.6), fill: grey, "fill-rule": "evenodd" }, s);
          if (k === "admin") {
            sv("path", { d: "M30 12.5 L40.5 16.2 V24.5 C40.5 31.4 36 35.6 30 38.2 C24 35.6 19.5 31.4 19.5 24.5 V16.2 Z", fill: grey }, s);
            sv("path", { d: starPath(30, 25.2, 5.6, 2.4), fill: "#1a1a1a" }, s);
          }
          if (k === "offer") {
            sv("path", { d: "M18.5 22.5 V19.5 C18.5 16.3 20.6 14.5 24 14.5 H36 C39.4 14.5 41.5 16.3 41.5 19.5 V22.5 Z", fill: grey }, s);
            sv("rect", { x: 18.5, y: 23.8, width: 23, height: 12.2, rx: 2, fill: grey }, s);
            sv("rect", { x: 27.6, y: 19.5, width: 4.8, height: 7.4, rx: 1.2, fill: "#1a1a1a" }, s);
            const tag = sv("g", {}, s);
            sv("rect", { x: 35, y: -6.5, width: 27, height: 14, rx: 7, fill: "#b2f02c", stroke: "#0a0712", "stroke-width": 1.6 }, tag);
            const tx = sv("text", { x: 48.5, y: 4.3, "text-anchor": "middle", fill: "#0a0712", "font-size": 10.5, "font-family": "FredokaOne, Fredoka One, sans-serif" }, tag); tx.textContent = "NEW";
          }
        }
        const show = shownSq(k);
        this.sq[k] = { g, hov: K.val(0), landAt: -100, pressAt: -100, shakeAt: -100, show };
        if (!show) g.style.display = "none";
      }
    }

    // ---------------------------------------------------------------- coins / gems
    buildCurrency() {
      const S = this.sec.currency.e;
      this.cur = {};
      for (const [k, holder, icon, add, numC, val] of [["coins", "coin_holder", "coin_icon", "coin_add", [158.6, 931.5], this.o.coins], ["gems", "gem_holder", "gem_icon", "gem_add", [158.98, 1007.5], this.o.gems]]) {
        const g = grp(S, 150, numC[1]);
        img(g, holder, R[holder]);
        const ig = grp(g, R[icon][0] + R[icon][2] / 2, R[icon][1] + R[icon][3] / 2);
        img(ig, icon, R[icon]);
        const num = new Txt(g, K.fmt(val), { size: 38.58, x: numC[0], cy: numC[1], align: "center", ref: "999,999", refW: 128.21 });
        const ag = grp(g, R[add][0] + 21, R[add][1] + 21);
        img(ag, add, R[add]);
        const plusT = new Txt(g, "+0", { size: 30, x: 300, cy: numC[1], align: "left", stroke: 2.5, color: k === "coins" ? "#ffd84a" : "#7fe3ff", ref: "+250" });
        plusT.e.style.opacity = 0;
        this.cur[k] = { g, ig, num, ag, plusT, val: K.val(val), shown: val, landAt: -100, flipAt: -100, punchAt: -100, plusAt: -100, hov: K.val(0), pressAt: -100, shakeAt: -100, twinkleAt: -100, shineAt: -100 };
      }
      // gem twinkle (a four-point star)
      this.twinkle = sv("path", { d: "M0,-14 C2,-3 3,-2 14,0 C3,2 2,3 0,14 C-2,3 -3,2 -14,0 C-3,-2 -2,-3 0,-14Z", fill: "#fff", opacity: 0 }, sv("svg", { class: "hp-svg", width: 1920, height: 1080, viewBox: "0 0 1920 1080" }, this.cur.gems.g));
      this.curSlide = K.val(0);
    }

    // ---------------------------------------------------------------- server status (top right)
    buildStatus() {
      const S = this.sec.status.e;
      this.gStatus = grp(S, 1700, 39);
      // the frame's own look (the user's 11-02 call): #C9CBCF at 55 %, FPS at 75 %, no shadow. o.statusSolid = true gives
      // the first round's solid colours + hard shadow (gui StatusStyle = "Solid")
      this.statusSolid = this.o.statusSolid === true;
      const c55 = this.statusSolid ? "#dcdee2" : "rgba(201,203,207,.55)";
      const mo = this.statusSolid ? { fam: FAM.mont, weight: 800, shadow: [0, 1.6, "rgba(10,7,18,.6)"] } : { fam: FAM.mont, weight: 800 };
      this.stRegion = new Txt(this.gStatus, "Los Angeles", Object.assign({ size: 16.3, x: 1468.14, cy: 39.6, color: c55, ref: "Los Angeles", refW: 103.66 }, mo));
      this.stPin = img(this.gStatus, "pin", R.pin, { opacity: this.statusSolid ? 1 : 0.55, filter: this.statusSolid ? "drop-shadow(0 1.6px 0 rgba(10,7,18,.6))" : "none" });
      this.stPing = new Txt(this.gStatus, "62ms", Object.assign({ size: 21.1, x: 1621.74, cy: 39.6, color: c55, ref: "62ms", refW: 58.76 }, mo));
      this.stFps = new Txt(this.gStatus, "60 FPS", Object.assign({ size: 21.1, x: 1687.02, cy: 39.6, color: this.statusSolid ? "#3ccf63" : "rgba(31,178,74,.75)", ref: "60 FPS", refW: 75.87 }, mo));
      this.stVer = new Txt(this.gStatus, "Version 0.41", Object.assign({ size: 18.8, x: 1883.76, cy: 39.6, color: c55, align: "right", ref: "Version 0.41", refW: 118.28 }, mo));
      if (this.dev.compactStatus) { // phones: ping + FPS only, at the right edge
        this.stRegion.e.style.display = "none"; this.stPin.style.display = "none"; this.stVer.e.style.display = "none";
        this.stFps.o.align = "right"; this.stFps.o.x = 1883.76; this.stPing.o.align = "right"; this.stPing.o.x = 1883.76 - 75.87 - 12;
      }
      this.status = { fps: 60, ping: 62, at: -100 };
    }

    // ---------------------------------------------------------------- players list (the Leaderboard group)
    buildPlayers() {
      const S = this.sec.players.e;
      this.gPlayers = grp(S, 1700, 74);
      this.gHead = grp(this.gPlayers, 1713, 95);
      img(this.gHead, "lb_head_bar", R.lb_head_bar);
      this.headTxt = new Txt(this.gHead, "PLAYERS [25 / 25]", { size: 15, x: 1596.52, cy: 94.5, ref: "PLAYERS [25 / 25]", refW: 122.26 });
      img(this.gHead, "lb_trophy", R.lb_trophy);
      this.slotBars = SLOTS.map((s) => { const g = grp(this.gPlayers, s.x + s.w / 2, s.cy); img(g, s.bar, [s.x, s.y, s.w, s.h]); return g; });
      this.youBar = grp(this.gPlayers, 1719, 222);
      img(this.youBar, "lb_you_bar", [1548.16, 202.08, 342, 44]);
      this.rowLayer = grp(this.gPlayers, 1700, 200);
      this.gArrow = grp(S, 1557.5, 94);
      img(this.gArrow, "lb_arrow", R.lb_arrow);
      this.rows = new Map();
      this.roster = (this.o.roster || HP.ROSTER).map((r, i) => ({ id: r[0], name: r[0], wins: r[1], you: !!r[2], order: i }));
      this.maxPlayers = 25;
      this.countAt = -100;
      this.youSlot = { from: 2, to: 2, at: -100 };
      this.out = K.val(this.dev.playersOut ? 1 : 0); this.outAt = -100; this.outDir = 0;
      this.layoutRoster(-100, true);
    }
    shownRows() {
      const sorted = [...this.roster].filter((r) => !r.gone).sort((a, b) => b.wins - a.wins || a.order - b.order);
      const top = sorted.slice(0, 5);
      const me = sorted.find((r) => r.you);
      if (me && !top.includes(me)) { top.length = 4; top.push(me); }
      return top;
    }
    layoutRoster(t, instant = false) {
      const shown = this.shownRows();
      shown.forEach((r, slot) => {
        let row = this.rows.get(r.id);
        if (!row) {
          const g = grp(this.rowLayer, 1700, 200);
          row = { g, name: new Txt(g, r.name, { size: 15, x: 1596.75, cy: 136, ref: "LiamBorn", refW: 63.82 }), wins: new Txt(g, r.wins, { size: 15, x: 1801.15, cy: 136, align: "center", ref: "10", refW: 13.87 }), from: slot, to: slot, at: instant ? -100 : t, inAt: instant ? -100 : t, outAt: null, you: r.you, winsShown: r.wins, stampAt: -100 };
          this.rows.set(r.id, row);
        } else {
          if (row.outAt !== null) { row.outAt = null; row.inAt = t; }
          if (row.to !== slot) { row.from = this.rowSlot(row, t); row.to = slot; row.at = t; }
          if (row.winsShown !== r.wins) { row.winsShown = r.wins; row.stampAt = t; row.wins.set(r.wins); }
        }
        if (r.you && this.youSlot.to !== slot) { this.youSlot = { from: this.youSlotAt(t), to: slot, at: instant ? -100 : t }; }
      });
      for (const [id, row] of this.rows) if (!shown.find((r) => r.id === id) && row.outAt === null) row.outAt = t;
    }
    rowSlot(row, t) { const u = u01(t - row.at, 0.38); return lerp(row.from, row.to, outCubic(u)); }
    youSlotAt(t) { const y = this.youSlot; const u = u01(t - y.at, 0.42); return lerp(y.from, y.to, inOutSine(u)); }
    slotCy(s) { const i = clamp(Math.floor(s), 0, 3), f = s - i; return lerp(SLOTS[i].cy, SLOTS[Math.min(i + 1, 4)].cy, f); }
    arrowX(t) { return lerp(1546, 1863, this.out.v); }

    // ---------------------------------------------------------------- the top bar (Figma TopBar 1522:1791; motion from the
    // user's 11-02 recording: the gear alone at rest, a click opens the bar, each button's name drops below it on hover)
    buildTopbar() {
      const S = this.sec.topbar.e;
      this.tbStep = this.dev.tbStep || 32;
      this.gTb = grp(S, TB_X0, TB_CY);
      this.tbPill = el("div", "hp-img", this.gTb);
      css(this.tbPill, { top: "29px", height: "34px", borderRadius: "17px", background: "rgba(18,20,24,.95)", boxShadow: "0 2px 4px rgba(0,0,0,.4)" });
      this.tbSlots = TB.map((d, i) => {
        const c = el("div", "hp-img", this.gTb); css(c, { width: 0, height: 0, top: TB_CY + "px", overflow: "visible" });
        const hov = el("div", "hp-img", c); css(hov, { left: "-15px", top: "-15px", width: "30px", height: "30px", borderRadius: "15px", background: "rgba(201,201,201,.75)", opacity: 0 });
        let icon;
        if (d.icon) { icon = el("img", "hp-img", c); icon.src = ART + d.icon + ".png"; css(icon, { left: -d.size / 2 + "px", top: -d.size / 2 + "px", width: d.size + "px", height: d.size + "px" }); }
        else { icon = el("div", "hp-img", c, "X"); css(icon, { left: "-15px", top: "-15px", width: "30px", height: "30px", lineHeight: "30px", textAlign: "center", font: "20px FredokaOne", color: "#fff" }); }
        return { d, i, c, hov, icon, hv: K.val(0), pressAt: -100, shakeAt: -100 };
      });
      this.tbByKey = Object.fromEntries(this.tbSlots.map((sl) => [sl.d.k, sl]));
      // the name pill: white, radius 12, 24 px tall, a pointer up to the button (Fredoka Bold 15 -> FredokaOne)
      this.tip = { key: null, a: K.val(0), x: K.val(TB_X0), text: "" };
      this.tipE = el("div", "hp-tip", this.gTb);
      this.tipE.innerHTML = '<i></i><b></b>';
      this.tb = { open: false, at: -100, closeAt: null, landAt: -100 };
      this.tbDrop = K.val(0);
      // how far the players list drops so the pill (bottom at y 93) clears its header (top at y 77) by 8 px, per layout
      const tbS = this.sec.topbar, plS = this.sec.players;
      const tipBottom = tbS.sy + (93 + 8) * tbS.sc, headTop = plS.sy + 77 * plS.sc;
      this.tbNeed = Math.max(0, (tipBottom - headTop) / plS.sc);
    }
    tbX(key, t) { // a top bar button's centre x (design px) right now
      const sl = this.tbByKey[key === "gear" ? "settings" : key], xi = (i) => TB_X0 - i * this.tbStep;
      if (sl.d.k === "settings") return lerp(xi(0), xi(1), this.tbProgress(t));
      return xi(sl.i);
    }
    tbProgress(t) { // 0 = only the gear, 1 = the whole bar
      const tb = this.tb;
      if (tb.open) return outCubic(u01(t - tb.at, 0.16));
      if (tb.closeAt !== null) return 1 - inOutCubic(u01(t - tb.closeAt - 0.04, 0.14));
      return 0;
    }

    // ---------------------------------------------------------------- the matchmaking bar (Figma "Matching Bar" 1528:1946, 11-02:
    // a white capsule; the rank card with "1v1" and a character popping out of it; the dark status panel; the round cancel button)
    buildBanner() {
      const S = this.sec.banner.e;
      this.gDock = grp(S, 961, 77);
      this.gBanner = grp(this.gDock, MM2_C[0], MM2_C[1]);
      img(this.gBanner, "mm2_outline", [700.26, 104.95, 439, 127]);
      this.mmLime = img(this.gBanner, "mm2_outline_lime", [700.26, 104.95, 439, 127], { opacity: 0 });
      this.gCard = grp(this.gBanner, 795, 168);
      img(this.gCard, "mm2_card", [706.21, 111.03, 178, 116]);
      this.gRank = grp(this.gCard, 801.8, 170.7);
      this.mmMode = new OutlineText(this.gRank, "1v1", { size: 60, cx: 801.8, cy: 170.7, ref: "1v1", refW: 76.8, stroke: 5, maxW: 100 });
      this.gChar = grp(this.gBanner, 726, 197);
      img(this.gChar, "mm2_character", [661, 77, 131, 121]);
      this.gPanel = grp(this.gBanner, 988.8, 168.9);
      img(this.gPanel, "mm2_panel_all", [869.83, 112.69, 238, 113]);
      this.gStatusT = grp(this.gPanel, 990, 152);
      img(this.gStatusT, "mm2_hourglass", [903, 139, 17, 21]);
      this.mmStatus = new Txt(this.gStatusT, "Matching...", { size: 30, x: 928.84, cy: 152.38, ref: "Matching...", refW: 145.47, ls: 0.03 });
      this.gTimer = grp(this.gPanel, 989, 194.4);
      this.mmTimer = new Txt(this.gTimer, "0:45", { size: 40, x: 989.0, cy: 194.42, align: "center", ref: "0:45", refW: 74.54, ls: 0.33 });
      this.gBack = grp(this.gBanner, MM2_X[0], MM2_X[1]);
      img(this.gBack, "mm2_cancel_base", [1091.11, 83.23, 170, 170]);
      this.mmBackLime = img(this.gBack, "mm2_cancel_lime", [1091.11, 83.23, 170, 170], { opacity: 0 });
      this.gX = grp(this.gBack, 1176, 169);
      img(this.gX, "mm2_x", [1146, 139, 60, 60]);
      // Match found!: the button stays (it closes the pill's end), turns lime and shows a check; cancelling is over
      this.gCheck = grp(this.gBack, 1176, 169);
      sv("path", { d: "M1153 170 L1168.5 185.5 L1199 153", fill: "none", stroke: "#023846", "stroke-width": 14, "stroke-linecap": "round", "stroke-linejoin": "round" },
        sv("svg", { class: "hp-svg", width: 1920, height: 1080, viewBox: "0 0 1920 1080" }, this.gCheck));
      this.gCheck.style.opacity = 0;
      this.mm = { state: "hidden", landAt: -100, clock0: 0, offset: 0, frozen: null, foundAt: -100, teleAt: -100, cancelAt: -100, hov: K.val(0), dock: K.val(0), lastSec: -1, punchAt: -100, mode: "1v1" };
      this.gBanner.style.opacity = 0;
    }
    mmDockShift() { const d = this.mm.dock.v; return { s: 1 - 0.2 * d, y: 62 * d }; }

    // ================================================================= actions (the demos call these at event times)
    open(t0) { // M1 full opening
      this.openAt = t0; this.exitAt = null; this.quickAt = -100;
      const order = { shop: 0, inventory: 1, gamemodes: 1, loadout: 2, pass: 2 };
      this.tabs.forEach((tb) => {
        tb.landAt = t0 + 0.1 + 0.08 * order[tb.d.k]; tb.dropAt = null;
        const hit = tb.landAt + Presets.Splat.Hit * 4 * 0.75;
        this.fxRing("bottom", tb.d.cx, tb.d.cy, 56, tb.d.ink, hit, 1.4, 8); this.fxDrops("bottom", tb.d.cx, tb.d.cy, 52, tb.d.ink, hit, 5, 11 + tb.d.i, { ts: 1.4, Size: [7, 14] });
        if (tb.n > 0 || tb.text) tb.bLandAt = t0 + 1.1 + 0.06 * tb.d.i;
      });
      this.light.landAt = t0 + 0.42;
      this.sp.landAt = t0 + 0.42; this.sp.textAt = t0 + 0.86; this.sp.shineFrom = t0 + 2.0;
      const sh = this.sp.landAt + Presets.Splat.Hit * 4 * 0.75;
      this.fxRing("bottom", SPAWN_C[0], SPAWN_C[1], 118, INK.spawn, sh, 1.8, 12); this.fxDrops("bottom", SPAWN_C[0], SPAWN_C[1], 108, INK.spawn, sh, 8, 5, { ts: 1.8, Size: [10, 18] });
      this.sq.me.landAt = t0 + 0.62; this.sq.invite.landAt = t0 + 0.7; this.sq.gear.landAt = t0 + 0.78; this.sq.admin.landAt = t0 + 0.86; this.sq.offer.landAt = t0 + 0.94;
      for (const [k, d] of [["coins", 0.5], ["gems", 0.58]]) { const c = this.cur[k]; c.landAt = t0 + d; const v = c.val.b; c.val.set(0); c.val.to(v, 600, "outCubic", (d + 0.2) * 1000); }
      this.stAt = t0 + 0.55; this.plAt = t0 + 0.6; this.tb.landAt = t0 + 0.5;
      if (this.mm.state !== "hidden") this.mm.landAt = t0 + 0.2;
    }
    quickPop(t) { this.quickAt = t; this.exitAt = null; this.hudA.set(1); }
    reset() { // back in the lobby after a match: nothing shows until open()
      this.openAt = null; this.exitAt = null; this.quickAt = -100; this.focus.set(0); this.hudA.set(1);
      this.tabs.forEach((tb) => (tb.dropAt = null));
      Object.assign(this.sp, { text: "SPAWN", textAt: -100, pressAt: -100, dripFrom: null });
      this.sp.hov.set(0);
    }
    exit(t) { // M15 (deploy): tabs drop edges first, the bar follows, SPAWN dries last
      this.exitAt = t;
      const order = { loadout: 0, pass: 0, inventory: 1, gamemodes: 1, shop: 2 };
      this.tabs.forEach((tb) => (tb.dropAt = t + 0.05 * order[tb.d.k]));
    }
    hideHud(t) { this.hudA.set(0); }
    showMenu(t, name, quickBack = true) { this.menu = name; this.menuImg = this.menuImg || el("img", "hp-menu", this.menuLayer); this.menuImg.src = `art/menus/${name}.jpg`; this.menuA.set(0); this.menuA.to(1, 140, "outCubic"); this.hudA.set(0); if (this.mm.state !== "hidden") this.mm.dock.to(1, 320, (u) => outBack(u, 1.4)); }
    hideMenu(t) { this.menuA.to(0, 100, "inCubic"); this.menu = null; this.quickPop(t + 0.06); if (this.mm.state !== "hidden") this.mm.dock.to(0, 320, (u) => outBack(u, 1.4), 60); }
    // the lit splat follows hover / pad focus (D1) and glides like goo (D15)
    light2(k, t) {
      if (this.litKey === k) return;
      const L = this.light, cur = this.lightX(t);
      L.from = cur; L.to = TAB[k].dx; L.at = t; L.dur = 0.26;
      this.tabs.forEach((tb) => tb.lit.to(tb.d.k === k ? 1 : 0, 160, "outCubic"));
      this.litKey = k;
    }
    lightX(t) { const L = this.light, p = u01(t - L.at, L.dur); return lerp(L.from, L.to, outBack(p, 1.25)); }
    pressTab(k, t) { const tb = this.tabs[TAB[k].i]; tb.pressAt = t; this.light2(k, t); this.fxRing("bottom", tb.d.cx, tb.d.cy - LIFT, 64, tb.d.ink, t + 0.02, 1, 8); this.fxDrops("bottom", tb.d.cx, tb.d.cy - LIFT, 58, tb.d.ink, t + 0.02, 6, 31 + tb.d.i, { ts: 1, Size: [7, 13] }); }
    hoverSpawn(on, t) { this.sp.hov.to(on ? 1 : 0, on ? 180 : 160, "outCubic"); if (on) { if (this.sp.dripFrom === null) { this.sp.dripFrom = t; this.sp.dripStopN = 1e9; } } else if (this.sp.dripFrom !== null) { const c = t - this.sp.dripFrom; this.sp.dripStopN = Math.floor(c / 1.4) + 1; } }
    pressSpawn(t, title) {
      this.sp.pressAt = t;
      this.fxRing("bottom", SPAWN_C[0], SPAWN_C[1], 128, INK.spawn, t + 0.03, 1, 12); this.fxDrops("bottom", SPAWN_C[0], SPAWN_C[1], 118, INK.spawn, t + 0.03, 10, 77, { ts: 1, Size: [9, 17] });
      if (title) { this.sp.text = title; this.sp.textAt = t; }
    }
    hoverSquare(k, on) { this.sq[k].hov.to(on ? 1 : 0, on ? 160 : 140, "outCubic"); }
    pressSquare(k, t, soon) { const q = this.sq[k]; q.pressAt = t; if (soon) { q.shakeAt = t; this.soon("bottom", this.sqPos[k].cx, this.sqPos[k].cy - 34, t + 0.05); } }
    hoverAdd(k, on) { this.cur[k].hov.to(on ? 1 : 0, on ? 160 : 140, "outCubic"); }
    pressAdd(k, t) { const c = this.cur[k]; c.pressAt = t; c.shakeAt = t; if (k === "coins") this.soon("currency", 263, 896 - this.coinShift, t + 0.05); else this.soon("currency", 296, 1003, t + 0.05, "right"); }
    gain(k, n, t) { // M9: coins count up, the coin flips twice, "+N" floats
      const c = this.cur[k];
      c.val.to(c.val.b + n, 600, "outCubic"); c.plusAt = t; c.plusT.set("+" + K.fmt(n)); c.punchAt = t;
      if (k === "coins") { c.flipAt = t; this.fxRing("currency", 55, 928, 46, INK.coin, t + 0.02, 1.3, 8); this.fxDrops("currency", 55, 928, 40, INK.coin, t + 0.02, 7, 5, { ts: 1.3, Size: [7, 13] }); }
      else { c.twinkleAt = t; this.fxRing("currency", 56, 1004, 46, INK.gem, t + 0.02, 1.3, 8); }
    }
    badge(k, n, t, text) { // M10
      const tb = this.tabs[TAB[k].i];
      const was = tb.n > 0 || tb.text;
      tb.n = n; tb.text = text || null;
      const now = n > 0 || tb.text;
      if (!was && now) { tb.bLandAt = t; tb.bHideAt = null; }
      else if (was && !now) tb.bHideAt = t;
      else if (now) tb.bBumpAt = t;
      tb.count.set(tb.text || (n > 9 ? "9+" : n));
    }
    nudge(k, t) { this.tabs[TAB[k].i].nudgeAt = t; }
    setStatus(t, fps, ping) { this.status.fps = fps; this.status.ping = ping; this.status.at = t; }
    // players
    join(t, name, wins) { this.roster.push({ id: name, name, wins, you: false, order: this.roster.length }); this.countAt = t; this.layoutRoster(t); }
    leave(t, name) { const r = this.roster.find((x) => x.id === name); if (r) r.gone = true; this.countAt = t; this.layoutRoster(t); }
    setWins(t, name, wins) { const r = this.roster.find((x) => x.id === name); r.wins = wins; this.layoutRoster(t); }
    // top bar: open / close (the gear at rest and the X), hover (the name pill drops, the list moves down), press
    tbOpen(t) { const tb = this.tb; if (tb.open) return; tb.open = true; tb.at = t; tb.closeAt = null; this.tbHover(null, t); } // the pointer is now over the X
    tbClose(t) { const tb = this.tb; if (!tb.open) return; tb.open = false; tb.closeAt = t; }
    tbLabel(key) { if (key === "settings" && !this.tb.open) return "See more"; return this.tbByKey[key].d.label; }
    tbHover(key, t, force = false) {
      if (key === this.tip.key && !force) return;
      for (const sl of this.tbSlots) sl.hv.to(sl.d.k === key ? 1 : 0, sl.d.k === key ? 80 : 100, "outCubic");
      this.tip.key = key;
      if (key) {
        const text = this.tbLabel(key);
        this.tipE.lastChild.textContent = text; this.tipShown = text;
        if (this.tip.a.b < 0.5) this.tip.x.set(this.tbX(key, t)); else this.tip.x.to(this.tbX(key, t), 100, "outCubic");
        this.tip.a.to(1, 120, "outCubic"); this.tip.shownAt = t;
        this.tbDrop.to(this.tbNeed, 160, "outCubic");
      } else { this.tip.a.to(0, 100, "inCubic"); this.tbDrop.to(0, 180, "outCubic", 80); }
    }
    tbPress(key, t) {
      const sl = this.tbByKey[key]; sl.pressAt = t;
      if (key === "settings" && !this.tb.open) { this.tbOpen(t + 0.02); return "open"; }
      if (key === "close") { this.tbClose(t + 0.02); this.tbHover(null, t + 0.02); return "close"; }
      if (key === "settings") return "settings";
      // not built yet: the button shakes and its name pill reads "Soon!" for 1.35 s (a bubble below would sit on the list)
      sl.shakeAt = t; this.tip.soonKey = key; this.tip.soonAt = t + 0.05;
      return "soon";
    }
    toggleList(t) { const goingOut = this.out.b < 0.5; this.out.to(goingOut ? 1 : 0, 420, goingOut ? "inOutCubic" : "outCubic"); this.outAt = t; this.outDir = goingOut ? 1 : -1; }
    // banner (B1-B12 of the live MatchmakingScreen, restyled)
    search(t, mode = "1v1", offset = 0) { const m = this.mm; m.state = "search"; m.mode = mode.replace("V", "v"); m.landAt = t; m.clock0 = t + 0.42; m.offset = offset; m.frozen = null; m.lastSec = -1; m.cancelAt = -100; m.foundAt = -100; m.teleAt = -100; this.mmMode.set(m.mode); }
    setClock(t, seconds) { const m = this.mm; m.offset = seconds - (t - m.clock0); }
    found(t) { const m = this.mm; m.state = "found"; m.foundAt = t; m.frozen = this.mmSeconds(t); this.fxRing("banner", MM2_C[0], MM2_C[1], 330, INK.lime, t, 1.6, 16); this.fxDrops("banner", MM2_C[0], MM2_C[1], 300, INK.lime, t, 14, 41, { ts: 1.6, Size: [10, 20], Squash: 0.45 }); }
    teleport(t) { this.mm.state = "teleport"; this.mm.teleAt = t; }
    cancel(t) { const m = this.mm; m.state = "cancel"; m.cancelAt = t; m.frozen = this.mmSeconds(t); this.fxRing("banner", MM2_X[0], MM2_X[1], 96, "#ff2d95", t + 0.02, 1, 10); this.fxDrops("banner", MM2_X[0], MM2_X[1], 90, "#ff2d95", t + 0.02, 8, 9, { ts: 1, Size: [9, 16] }); }
    hoverCancel(on) { this.mm.hov.to(on ? 1 : 0, 150, "outCubic"); if (on) this.mm.hovAt = K.t; }
    mmSeconds(t) { const m = this.mm; return m.frozen !== null ? m.frozen : Math.max(0, Math.floor(t - m.clock0 + m.offset)); }
    wipe(t, x, y, color = INK.lobby, hold = 0.35, open = true) { this.WIPES.push({ at: t, x, y, color, hold, open }); }
    setFocus(on) { this.focus.to(on ? 1 : 0, on ? 300 : 250, "outCubic"); }
    soon(sec, x, y, t, side = "above") { const e = el("div", "hp-soon" + (side === "right" ? " right" : side === "below" ? " below" : ""), this.sec[sec].soon, "Soon!"); e.style.opacity = 0; this.SOON.push({ e, x, y, at: t, side }); }
    fxRing(sec, x, y, r, color, at, ts = 1.6, width = 10) { this.FX.push({ sec, kind: "ring", x, y, r, color, at, ts, width }); }
    fxDrops(sec, x, y, r, color, at, n = 10, seed = 1, o = {}) { this.FX.push({ sec, kind: "drops", x, y, r, color, at, list: drops(n, { Distance: [0.25, 0.9], Size: [9, 20], ...o }, seed), o: { Gravity: 0, ...o }, ts: o.ts || 1.6 }); }
    showHits(on) { this.hitA.to(on ? 1 : 0, 200); }
    showSafe(on) { this.safeA.to(on ? 1 : 0, 200); }

    // ================================================================= render
    render(t) {
      if (!this.visible) return;
      const o = this.o;
      // camera
      const z = this.cam.z.v;
      this.world.style.transform = `translate(${f2(o.W / 2)}px, ${f2(o.H / 2)}px) scale(${z.toFixed(4)}) translate(${f2(-this.cam.cx.v)}px, ${f2(-this.cam.cy.v)}px)`;
      const opened = this.openAt !== null;
      const ot = opened ? t - this.openAt : -1;
      const hudA = this.hudA.v * (opened ? 1 : 0);
      const f = this.focus.v;
      const qt = t - this.quickAt;
      this.bgBlur.style.opacity = this.blurA.v;
      this.scrim.style.opacity = (opened ? 1 : 0) * (1 - 0.5 * f) * this.hudA.v;
      if (this.menuImg) { this.menuImg.style.opacity = this.menuA.v; this.menuImg.style.display = this.menuA.v > 0.001 ? "block" : "none"; }
      if (this.jumpE) this.jumpE.style.opacity = this.menuA.v > 0.5 ? 0 : 1;
      if (this.rbx) for (const e of this.rbx) e.style.opacity = 1 - this.menuA.v;
      if (this.safeE) this.safeE.style.opacity = this.safeA.v;
      // ---------------- bottom section
      const bs = this.sec.bottom.e.style; bs.opacity = hudA; bs.display = hudA > 0.001 ? "block" : "none";
      if (hudA > 0.001) { this.renderBar(t, ot, qt, f); this.renderSpawn(t, ot, qt, f); this.renderSquares(t, ot, qt, f); }
      // ---------------- currency
      const cs = this.sec.currency.e.style; cs.opacity = hudA; cs.display = hudA > 0.001 ? "block" : "none";
      if (hudA > 0.001) this.renderCurrency(t, ot, qt, f);
      // ---------------- status + players
      for (const k of ["status", "players", "topbar"]) { const s = this.sec[k].e.style; s.opacity = hudA; s.display = hudA > 0.001 ? "block" : "none"; }
      if (hudA > 0.001) { this.renderTopbar(t, ot, qt, f); this.renderStatus(t, ot, qt, f); this.renderPlayers(t, ot, qt, f); }
      // ---------------- banner (above menus)
      this.renderBanner(t);
      this.renderFx(t); this.renderSoon(t); this.renderWipes(t);
      // touch areas
      if (this.hitA.v > 0.001 && !this.hitDrawn) this.drawHits();
      if (this.hitDrawn) this.hitLayer.style.opacity = this.hitA.v;
    }
    renderBar(t, ot, qt, f) {
      let y = 0, a = 1;
      if (ot >= 0) { const u = u01(ot, 0.45); y = 150 * (1 - outBack(u, 1.3)); a = u01(ot, 0.12); }
      if (this.exitAt !== null) { const u = u01(t - this.exitAt - 0.12, 0.35); y += 160 * inCubic(u); a *= 1 - u; }
      y += 170 * f; a *= 1 - f;
      this.gBar.style.transform = T(0, y, quick(qt));
      this.gBar.style.opacity = a;
      // light position + colour weights
      const lx = this.lightX(t), L = this.light;
      const p = u01(t - L.at, L.dur), dist = Math.abs(L.to - L.from);
      const stretch = 1 + 0.3 * Math.sin(Math.PI * p) * clamp(dist / 115) ;
      const settle = 1 + wob(t - L.at - L.dur, 0.07, 6, 7);
      const ll = land(t - L.landAt, Presets.Dot, 3);
      let la = this.lightA.v * ll.a;
      if (this.exitAt !== null) la *= 1 - u01(t - this.exitAt, 0.25);
      this.gLight.style.transform = T(lx, 0, ll.s * stretch * settle, 0, ll.s * (1 / Math.pow(stretch, 0.6)) * (2 - settle));
      // which tabs' inks show (cross-fade by position)
      const xs = TABS.map((d) => d.dx);
      const wts = TABS.map(() => 0);
      const cx = clamp(lx, xs[0], xs[4]);
      for (let i = 0; i < 4; i++) if (cx >= xs[i] && cx <= xs[i + 1]) { const w = (cx - xs[i]) / (xs[i + 1] - xs[i]); wts[i] = 1 - w; wts[i + 1] = w; break; }
      const gl = this.lightImgs;
      for (let i = 0; i < 5; i++) {
        gl.holder[i].style.opacity = (wts[i] * la).toFixed(3);
        gl.shadow[i].style.opacity = (wts[i] * la * 0.3).toFixed(3);
        gl.glow[i].style.opacity = (wts[i] * la * u01(t - L.landAt - 0.05, 0.4)).toFixed(3);
      }
      // tabs
      for (const tb of this.tabs) {
        const L2 = tb.lit.v;
        const ld = ot >= 0 ? land(t - tb.landAt, Presets.Splat, 4, tb.d.i % 2 ? 1 : -1) : NEVER;
        let ty = -LIFT * L2, ta = ld.a;
        if (tb.dropAt !== null) { const u = u01(t - tb.dropAt, 0.4); ty += 170 * inCubic(u); ta *= 1 - u; }
        const ps = press(t - tb.pressAt);
        tb.icon.style.transform = T(0, ty, ld.s * ps, ld.r);
        tb.icon.style.opacity = ((0.27 + 0.73 * L2) * ta).toFixed(3);
        const la2 = (ot >= 0 ? u01(t - tb.landAt - 0.25, 0.2) : 1) * (tb.dropAt !== null ? 1 - u01(t - tb.dropAt, 0.3) : 1);
        tb.label.layout();
        tb.label.e.style.color = mix("#6c6d73", "#e8f4ff", L2);
        tb.label.e.style.opacity = la2;
        // badge: real counts only; full strength on dim tabs (★ D3)
        const shown = tb.n > 0 || tb.text;
        let bsc = 1, ba = 1;
        if (!shown && tb.bHideAt === null) { ba = 0; }
        const BL = land(t - tb.bLandAt, Presets.Dot, 3); bsc *= BL.s; ba *= BL.a;
        bsc *= punch(t - tb.bBumpAt, 1.32, 2);
        if (tb.bHideAt !== null) { const D = dry(t - tb.bHideAt, 2); bsc *= D.s; ba *= D.a; }
        if (ot >= 0 && t < tb.bLandAt) ba = 0;
        if (this.badgeDim) ba *= 0.27 + 0.73 * L2;
        if (tb.dropAt !== null) ba *= 1 - u01(t - tb.dropAt, 0.25);
        const nr = wob(t - tb.nudgeAt, 9, 4.5, 4.5), ny = -5 * Math.sin(Math.PI * u01(t - tb.nudgeAt, 0.22));
        tb.bg.style.transform = T(0, ny + (tb.dropAt !== null ? 170 * inCubic(u01(t - tb.dropAt, 0.4)) : 0), bsc, nr);
        tb.bg.style.opacity = ba.toFixed(3);
        tb.count.layout();
      }
    }
    renderSpawn(t, ot, qt, f) {
      const sp = this.sp, h = sp.hov.v;
      let s = 1, r = 0, a = 1, ty = 0;
      if (ot >= 0) { const L = land(t - sp.landAt, Presets.Splat, 4, 1); s *= L.s; r += L.r; a *= L.a; }
      const pt = t - sp.pressAt;
      let sx = 1, sy = 1;
      if (pt > 0 && pt < 0.6) {
        if (pt < 0.07) { const u = outQuart(pt / 0.07); sx = lerp(1, 1.1, u); sy = lerp(1, 0.86, u); }
        else { const w = wob(pt - 0.07, 1, 4.2, 7); sx = 1 + 0.1 * w; sy = 1 - 0.14 * w; }
      }
      if (this.exitAt !== null) { const D = dry(t - this.exitAt - 0.25, 2); s *= D.s; a *= D.a; }
      s *= 1 + 0.06 * h; ty -= 4 * h;
      if (f > 0.5) s *= 1 + 0.035 * (0.5 - 0.5 * Math.cos((2 * Math.PI * t) / 0.9)); // focus: SPAWN is the confirm button
      s *= quick(qt - 0.04);
      const breath = (sp.queued ? 0.03 : 0.016) * Math.sin((2 * Math.PI * t) / (sp.queued ? 0.7 : 2.2));
      this.gSpawn.style.transform = T(0, ty, s, r);
      this.gSpawn.style.opacity = a;
      this.gSpawnJelly.style.transform = T(0, 0, sx * (1 + breath), sy * (1 - breath));
      this.spBubbles.forEach((b, i) => { const bob = (1.4 + 1.6 * h) * Math.sin(t * (2.4 + 0.5 * i) + i * 1.9); b.style.transform = `translate(${f2(0)}px, ${f2(bob)}px)`; });
      // shine every 2 s (0.8 s pass); off while the title is changed; faster when queued
      const per = sp.queued ? 0.9 : 2.0, pass = sp.queued ? 0.55 : 0.8, st = t - sp.shineFrom;
      const u = st < 0 || (sp.text !== "SPAWN" && !sp.queued) ? -1 : (st % per) / pass;
      this.spBand.style.left = (u >= 0 && u <= 1 ? lerp(-80, R.spawn_bodyA[2] + 20, u) : -200) + "px";
      // drips while hovered: x1.6 from the top, the drop lets go and falls behind the bar; the cycle finishes after the hover
      this.spDrips.forEach((d, i) => {
        let k = 1, fallT = -1;
        if (sp.dripFrom !== null) {
          const c = t - sp.dripFrom - i * 0.7;
          if (c > 0) {
            const ph = c % 1.4, n = Math.floor(c / 1.4);
            if (n < sp.dripStopN) {
              if (ph < 0.62) k = 1 + 0.6 * inOutSine(ph / 0.62);
              else if (ph < 0.74) k = lerp(1.6, 0.78, outQuart((ph - 0.62) / 0.12));
              else k = 1 - 0.22 * Math.exp(-7 * (ph - 0.74)) * Math.cos(2 * Math.PI * 3.2 * (ph - 0.74));
              if (ph >= 0.62) fallT = ph - 0.62;
            }
          }
        }
        d.style.transform = `scale(${(1 / Math.sqrt(k)).toFixed(3)}, ${k.toFixed(3)})`;
        const fl = this.spFalls[i], p = R[i === 0 ? "spawn_b5" : "spawn_b6"];
        if (fallT >= 0 && fallT < 0.5) {
          const x = p[0], y = p[1] + p[3] * 0.9 + 30 * fallT + 0.5 * 1100 * fallT * fallT;
          css(fl, { left: x + "px", top: y + "px", opacity: y > 960 ? 0 : 1 });
        } else fl.style.opacity = 0;
      });
      let txt = sp.text;
      if (txt === "SPAWNING") txt += ".".repeat(1 + (Math.floor((t - sp.textAt) * 3) % 3));
      this.spTitle.set(txt); this.spTitle.layout();
      const fit = txt.startsWith("SPAWNING") ? 0.72 : 1;
      const st2 = ot >= 0 && t < sp.textAt + 0.4 ? pop(t - sp.textAt, 0.3, 1.35, 0.95) : pop(t - sp.textAt, 0.3, 1.35, 0.95);
      this.spTitle.e.style.transform = `scale(${(st2 * fit).toFixed(3)})`;
      this.spTitle.e.style.transformOrigin = "50% 55%";
      this.spTitle.e.style.opacity = ot >= 0 && t < sp.textAt ? 0 : 1;
    }
    renderSquares(t, ot, qt, f) {
      for (const k in this.sq) {
        const q = this.sq[k]; if (!q.show) continue;
        let s = 1, a = 1;
        if (ot >= 0) { const L = land(t - q.landAt, Presets.Dot, 3); s *= L.s; a *= L.a; }
        if (this.exitAt !== null) { const D = dry(t - this.exitAt - 0.08, 2); s *= D.s; a *= D.a; }
        s *= (1 + 0.08 * q.hov.v) * press(t - q.pressAt) * quick(qt - 0.07);
        s *= 1 - 0.25 * f; a *= 1 - f;
        const r = shake(t - q.shakeAt, 0.45, 10, 6.5);
        q.g.style.transform = T(0, 0, s, r);
        q.g.style.opacity = a;
        q.g.style.filter = q.hov.v > 0.01 ? `brightness(${(1 + 0.35 * q.hov.v).toFixed(3)})` : "none";
      }
    }
    renderCurrency(t, ot, qt, f) {
      let i = 0;
      for (const k of ["coins", "gems"]) {
        const c = this.cur[k];
        let x = 0, a = 1;
        if (ot >= 0) { const u = u01(t - c.landAt, 0.35); x = -90 * (1 - outCubic(u)); a = u; }
        if (this.exitAt !== null) { const u = u01(t - this.exitAt - 0.05, 0.3); x -= 110 * inCubic(u); a *= 1 - u; }
        x -= 70 * f; a *= 1 - f;
        const q = quick(qt - 0.07);
        c.g.style.transform = T(x, k === "coins" ? -this.coinShift : 0, q);
        c.g.style.opacity = a;
        // number
        const v = Math.round(c.val.v);
        c.num.set(K.fmt(v)); c.num.layout();
        c.num.e.style.transform = `scale(${punch(t - c.punchAt, 1.1, 2).toFixed(3)})`;
        c.num.e.style.transformOrigin = "50% 55%";
        // icon: coin flips twice (0.7 s), gem punches
        const fu = u01(t - c.flipAt, 0.7);
        const flip = fu > 0 && fu < 1 ? Math.cos(2 * Math.PI * 2 * outCubic(fu)) : 1;
        const gp = k === "gems" ? punch(t - c.twinkleAt, 1.22, 2) : 1;
        c.ig.style.transform = T(0, 0, flip * gp, 0, gp);
        // "+N" floats up and fades
        const pu = u01(t - c.plusAt, 1.3);
        c.plusT.layout();
        c.plusT.e.style.opacity = pu > 0 && pu < 1 ? (pu < 0.15 ? pu / 0.15 : 1 - Math.max(0, (pu - 0.55) / 0.45)) : 0;
        c.plusT.e.style.transform = `translateY(${f2(-30 * outCubic(pu))}px)`;
        // + button: hover x1.1 + brighten, press shake (Soon)
        const as = (1 + 0.1 * c.hov.v) * press(t - c.pressAt);
        c.ag.style.transform = T(0, 0, as, shake(t - c.shakeAt, 0.45, 10, 6.5));
        c.ag.style.filter = c.hov.v > 0.01 ? `brightness(${(1 + 0.2 * c.hov.v).toFixed(3)})` : "none";
        i++;
      }
      // gem twinkle
      const tw = u01(t - this.cur.gems.twinkleAt, 0.6);
      this.twinkle.setAttribute("opacity", tw > 0 && tw < 1 ? Math.sin(Math.PI * tw).toFixed(3) : 0);
      this.twinkle.setAttribute("transform", `translate(80,982) rotate(${(90 * tw).toFixed(1)}) scale(${(0.4 + 0.8 * Math.sin(Math.PI * tw)).toFixed(3)})`);
    }
    renderTopbar(t, ot, qt, f) {
      const tb = this.tb, step = this.tbStep, xi = (i) => TB_X0 - i * step;
      let a = 1, s0 = 1;
      if (ot >= 0) { const L = land(t - tb.landAt, Presets.Dot, 3); s0 = L.s; a = L.a; }
      if (this.exitAt !== null) a *= 1 - u01(t - this.exitAt - 0.1, 0.25);
      a *= 1 - 0.7 * f;
      this.gTb.style.transform = T(0, 0, s0 * quick(qt - 0.09));
      this.gTb.style.opacity = a;
      const p = this.tbProgress(t);
      const left = lerp(xi(0) - 17, xi(5) - 17, p);
      this.tbLeft = left;
      css(this.tbPill, { left: f2(left) + "px", width: f2(xi(0) + 17 - left) + "px" });
      // buttons: the gear slides one slot left as the bar opens; the X and the rest pop in right to left (25-30 ms apart)
      const closing = !tb.open && tb.closeAt !== null, fade = closing ? 1 - u01(t - tb.closeAt, 0.08) : 0;
      for (const sl of this.tbSlots) {
        let x = xi(sl.i), sc = 1, al = 1;
        if (sl.d.k === "settings") x = lerp(xi(0), xi(1), p);
        else if (tb.open) { const u = u01(t - tb.at - (sl.i === 0 ? 0.04 : 0.02 + 0.03 * (sl.i - 1)), 0.14); al = u; sc = lerp(0.55, 1, outBack(u, 1.7)); }
        else { al = fade; sc = lerp(0.8, 1, fade); }
        sc *= press(t - sl.pressAt);
        const r = shake(t - sl.shakeAt, 0.45, 10, 6.5);
        css(sl.c, { left: f2(x) + "px", opacity: al.toFixed(3), transform: `rotate(${f2(r)}deg) scale(${sc.toFixed(4)})` });
        sl.hov.style.opacity = sl.hv.v.toFixed(3);
      }
      // the name pill under the hovered button
      const ta = this.tip.a.v;
      if (this.tip.key) { const tx = this.tbX(this.tip.key, t); if (Math.abs(this.tip.x.b - tx) > 0.5) this.tip.x.to(tx, 90, "outCubic"); }
      const su = t - (this.tip.soonAt === undefined ? -100 : this.tip.soonAt), soonOn = this.tip.key && this.tip.key === this.tip.soonKey && su >= 0 && su < 1.35;
      const text = soonOn ? "Soon!" : this.tip.key ? this.tbLabel(this.tip.key) : null;
      if (text && text !== this.tipShown) { this.tipE.lastChild.textContent = text; this.tipShown = text; }
      this.tipE.lastChild.style.transform = `translateX(-50%) scale(${(soonOn ? pop(su, 0.3, 0.8, 1.12) : 1).toFixed(3)})`;
      css(this.tipE, { left: f2(this.tip.x.v) + "px", top: f2(61 - 6 * (1 - ta)) + "px", opacity: ta.toFixed(3), display: ta > 0.002 ? "block" : "none" });
    }
    renderStatus(t, ot, qt, f) {
      let a = 1;
      if (ot >= 0) a = u01(t - this.stAt, 0.4);
      if (this.exitAt !== null) a *= 1 - u01(t - this.exitAt - 0.1, 0.25);
      a *= 1 - 0.7 * f;
      this.gStatus.style.opacity = a;
      const st = this.status;
      this.stPing.set(st.ping + "ms"); this.stFps.set(st.fps + " FPS");
      const solid = this.statusSolid;
      // thresholds (D11) keep the frame's transparency: FPS 75 %, ping 55 %
      const fc = st.fps >= 50 ? (solid ? "#3ccf63" : "rgba(31,178,74,.75)") : st.fps >= 30 ? (solid ? "#ffc428" : "rgba(255,196,40,.75)") : (solid ? "#ff5a48" : "rgba(255,90,72,.75)");
      const pc = st.ping < 150 ? (solid ? "#dcdee2" : "rgba(201,203,207,.55)") : st.ping < 250 ? (solid ? "#ffc428" : "rgba(255,196,40,.55)") : (solid ? "#ff5a48" : "rgba(255,90,72,.55)");
      this.stFps.e.style.color = fc; this.stPing.e.style.color = pc;
      // right-aligned row: Version | FPS | ping | pin | region, even gaps (the frame's FPS-Version gap was 2.6 px)
      const gap = { ver: 14, fps: 10, ping: 22, pin: 11 };
      // it sits left of the top bar (14 px gap) and on its centre line, so it slides left as the bar opens
      const tbS = this.sec.topbar, stS = this.sec.status;
      const barLeft = tbS.sx + ((this.tbLeft === undefined ? TB_X0 - 17 : this.tbLeft) - 1920) * tbS.sc;
      let right = 1920 + (barLeft - stS.sx) / stS.sc - 14;
      const cy = (tbS.sy + TB_CY * tbS.sc - stS.sy) / stS.sc;
      const place = (tx) => { tx.o.align = "right"; tx.o.x = right; tx.o.cy = cy; tx.layout(); right -= tx.w || 0; };
      this.stPin.style.top = f2(cy - 9.6) + "px";
      if (!this.dev.compactStatus) { place(this.stVer); right -= gap.ver; }
      place(this.stFps); right -= gap.fps; place(this.stPing);
      if (!this.dev.compactStatus) { right -= gap.ping; this.stPin.style.left = right - R.pin[2] + "px"; right -= R.pin[2] + gap.pin; place(this.stRegion); }
    }
    renderPlayers(t, ot, qt, f) {
      let a = 1, x = 0;
      if (ot >= 0) { const u = u01(t - this.plAt, 0.3); a = u; x = 40 * (1 - outCubic(u)); }
      if (this.exitAt !== null) { const u = u01(t - this.exitAt - 0.1, 0.3); x += 80 * inCubic(u); a *= 1 - u; }
      a *= 1 - 0.7 * f;
      const q = quick(qt - 0.09);
      this.gPlayers.style.opacity = a;
      this.gArrow.style.opacity = a;
      // slide out to the right edge (D8): header + rows staggered, the arrow travels to the edge and flips
      const out = this.out.v;
      const rowX = (i) => { const d = i * 0.08; return 480 * clamp((out - d) / (1 - 0.32)); };
      const dy = this.tbDrop.v;
      this.gHead.style.transform = T(x + rowX(0), dy, q);
      this.headTxt.set(`PLAYERS [${this.countOverride || this.roster.filter((r) => !r.gone).length} / ${this.maxPlayers}]`); this.headTxt.layout();
      this.headTxt.e.style.transform = `scale(${punch(t - this.countAt, 1.15, 2).toFixed(3)})`; this.headTxt.e.style.transformOrigin = "0 55%";
      const youS = this.youSlotAt(t);
      this.slotBars.forEach((g, i) => {
        const pl = ot >= 0 ? u01(t - this.plAt - 0.06 - 0.06 * i, 0.28) : 1;
        const covered = clamp(1 - Math.abs(youS - i) * 1.4);
        const shownN = Math.min(5, this.roster.filter((r) => !r.gone).length);
        g.style.opacity = (pl * (1 - covered) * (i < shownN ? 1 : 0)).toFixed(3);
        g.style.transform = T(x + rowX(i + 1) + 40 * (1 - outCubic(pl)), dy, q);
      });
      const yl = ot >= 0 ? u01(t - this.plAt - 0.36, 0.3) : 1;
      const yy = this.slotCy(youS) - 222;
      const ypop = ot >= 0 ? pop(t - this.plAt - 0.36, 0.32, 0.9, 1.04) : 1;
      this.youBar.style.transform = T(x + rowX(youS + 1) + 40 * (1 - outCubic(yl)), yy + dy, ypop * q);
      this.youBar.style.opacity = yl;
      for (const [id, row] of this.rows) {
        const s = this.rowSlot(row, t);
        const cy = this.slotCy(s);
        let ra = ot >= 0 ? u01(t - this.plAt - 0.06 - 0.06 * row.to, 0.28) : 1, rx = 0;
        const iu = u01(t - row.inAt, 0.3); ra *= iu; rx += 40 * (1 - outCubic(iu));
        if (row.outAt !== null) { const u = u01(t - row.outAt, 0.28); ra *= 1 - u; rx += 50 * outCubic(u); if (u >= 1) { row.g.style.display = "none"; continue; } }
        row.g.style.display = "block";
        const isYou = row.you;
        row.name.o.cy = cy; row.wins.o.cy = cy;
        row.name.layout(); row.wins.layout();
        const col = isYou ? "#141418" : "#ffffff";
        row.name.e.style.color = col;
        const stampU = t - row.stampAt;
        row.wins.e.style.color = stampU > 0 && stampU < 0.8 && !isYou ? mix("#b2f02c", "#ffffff", u01(stampU - 0.4, 0.4)) : col;
        row.wins.e.style.transform = `scale(${pop(stampU, 0.32, 1.45, 0.94).toFixed(3)})`;
        row.wins.e.style.transformOrigin = "50% 55%";
        row.g.style.opacity = (ra * a).toFixed(3);
        row.g.style.transform = T(x + rx + rowX(s + 1), dy, q);
      }
      this.gArrow.style.transform = T(this.arrowX(t) - 1546 + x, dy, q, 180 * clamp((out - 0.55) / 0.45));
    }
    renderBanner(t) {
      const m = this.mm, g = this.gBanner;
      if (m.state === "hidden") { g.style.opacity = 0; return; }
      const lt = t - m.landAt;
      const L = land(lt, Presets.Splat, 4, 1, 6);
      let s = L.s, r = L.r, a = L.a, tx = 0;
      if (lt < 0) a = 0;
      if (m.state === "found") s *= punch(t - m.foundAt, 1.05, 2);
      if (m.state === "cancel") { tx = shake(t - m.cancelAt, 0.4, 9, 13); const D = dry(t - m.cancelAt - 0.85, 2); s *= D.s; a *= D.a; if (t - m.cancelAt > 1.3) { m.state = "hidden"; } }
      if (this.exitAt !== null && m.state !== "teleport") { const D = dry(t - this.exitAt, 2); s *= D.s; a *= D.a; }
      g.style.transform = T(tx, 0, s, r);
      g.style.opacity = a.toFixed(3);
      const d = m.dock.v;
      this.gDock.style.transform = T(0, -62 * d, 1 - 0.2 * d);
      // a white ring and dark drops at the land
      if (!m.landFx || m.landFx !== m.landAt) { m.landFx = m.landAt; const hit = m.landAt + Presets.Splat.Hit * 4 * 0.75; this.fxRing("banner", MM2_C[0], MM2_C[1], 320, "#ffffff", hit, 1.4, 10); this.fxDrops("banner", MM2_C[0], MM2_C[1], 300, "#1e1e1e", hit, 9, 23, { ts: 1.4, Size: [10, 18], Squash: 0.45 }); }
      // the parts arrive in order: card slides in, the character pops out of it, "1v1" stamps, status slides, clock stamps, cancel pops
      const fade = (u) => (u <= 0 ? 0 : clamp(u / 0.08));
      let u = lt - 0.18; this.gCard.style.transform = T(-30 * (1 - outCubic(u01(u, 0.25))), 0, 1); this.gCard.style.opacity = fade(u);
      u = lt - 0.26; let hop = m.state === "found" || m.state === "teleport" ? -14 * Math.sin(Math.PI * u01(t - m.foundAt, 0.45)) : 0;
      this.gChar.style.transform = T(0, 26 * (1 - outBack(u01(u, 0.32), 1.8)) + hop, 1); this.gChar.style.opacity = fade(u);
      u = lt - 0.32; this.gRank.style.transform = T(0, 0, u <= 0 ? 0 : pop(u, 0.28, 1.5, 0.95)); this.gRank.style.opacity = fade(u);
      u = lt - 0.38; this.gStatusT.style.transform = T(-16 * (1 - outCubic(u01(u, 0.25))), 0, 1); this.gStatusT.style.opacity = fade(u);
      u = lt - 0.44; this.gTimer.style.transform = T(0, 0, u <= 0 ? 0 : pop(u, 0.28, 1.5, 0.95)); this.gTimer.style.opacity = fade(u);
      // status text + colour
      let status = "Matching" + ".".repeat(1 + (Math.floor(t * 3) % 3)), col = "#ffffff", stAt = -100;
      if (m.state === "found") { status = "Match found!"; col = INK.lime; stAt = m.foundAt; }
      if (m.state === "teleport") { status = "Teleporting..."; col = INK.lime; stAt = m.teleAt; }
      if (m.state === "cancel") { status = "Cancelled"; col = "#ff4f6d"; stAt = m.cancelAt; }
      this.mmStatus.set(status); this.mmStatus.layout(); this.mmStatus.e.style.color = col;
      const fit = this.mmStatus.w > 154 ? 154 / this.mmStatus.w : 1; // longer words shrink to stay clear of the button (Match found!, Teleporting...)
      this.mmStatus.e.style.transformOrigin = "0 55%";
      this.mmStatus.e.style.transform = `scale(${((stAt > 0 ? pop(t - stAt, 0.28, 1.18, 0.97) : 1) * fit).toFixed(3)})`;
      // the clock: m:ss from the server's start, a x1.12 punch each second
      const secs = this.mmSeconds(t);
      if (secs !== m.lastSec) { m.lastSec = secs; m.punchAt = t; }
      this.mmTimer.set(`${Math.floor(secs / 60)}:${String(secs % 60).padStart(2, "0")}`); this.mmTimer.layout();
      this.mmTimer.e.style.transform = `scale(${(m.frozen === null ? punch(t - m.punchAt, 1.12, 1.5) : 1).toFixed(3)})`; this.mmTimer.e.style.transformOrigin = "50% 55%";
      this.mmMode.set(m.mode); this.mmMode.layout();
      // the round cancel button: pops in (its X turning from -90), hover x1.06 + brighter + the X turns 90, gone once a match formed
      const bu = lt - 0.48;
      let bsc = bu <= 0 ? 0 : pop(bu, 0.3, 0, 1.15), ba = bu > 0 ? 1 : 0;
      bsc *= 1 + 0.06 * m.hov.v + wob(t - (m.hovAt || -100), 0.04, 5, 6);
      const won = m.state === "found" || m.state === "teleport", wu = won ? t - m.foundAt : -1;
      if (won) bsc *= punch(wu, 1.1, 2);
      if (m.state === "cancel") bsc *= press(t - m.cancelAt);
      this.gBack.style.transform = T(0, 0, bsc); this.gBack.style.opacity = ba; this.gBack.style.filter = m.hov.v > 0.01 && !won ? `brightness(${(1 + 0.12 * m.hov.v).toFixed(3)})` : "none";
      // the X spins in, turns 90 on hover; on Match found! it spins out, the face goes lime and a check pops in
      const xOut = won ? u01(wu, 0.16) : 0;
      this.gX.style.transform = T(0, 0, 1 - xOut, -90 * (1 - outBack(u01(bu, 0.3), 1.4)) + 90 * outBack(m.hov.v, 1.2) + 90 * xOut);
      this.gX.style.opacity = xOut < 1 ? 1 : 0;
      this.mmBackLime.style.opacity = won ? outCubic(u01(wu, 0.2)).toFixed(3) : 0;
      this.gCheck.style.opacity = won && wu > 0.1 ? 1 : 0;
      this.gCheck.style.transform = T(0, 0, won && wu > 0.1 ? pop(wu - 0.1, 0.3, 0, 1.2) : 0);
      // MATCH FOUND!: the capsule's white outline flashes lime
      const fu = u01(t - m.foundAt, 0.8);
      this.mmLime.style.opacity = fu > 0 && fu < 1 ? Math.sin(Math.PI * fu).toFixed(3) : 0;
    }
    renderFx(t) {
      this.fxNodes.forEach((n) => n.remove()); this.fxNodes = [];
      for (const fx of this.FX) {
        const lt = t - fx.at; if (lt < 0) continue;
        const svg = this.sec[fx.sec].fx;
        if (fx.kind === "ring") {
          const B = burst(lt, fx.ts); if (B.a <= 0.001) continue;
          this.fxNodes.push(sv("ellipse", { cx: fx.x, cy: fx.y, rx: f2(fx.r * B.s), ry: f2(fx.r * B.s * (fx.sec === "banner" ? 0.42 : 1)), fill: "none", stroke: fx.color, "stroke-width": f2(fx.width * (0.4 + 0.6 * B.a)), opacity: B.a.toFixed(3) }, svg));
        } else {
          for (const d of fx.list) {
            const q = drop(lt, d, fx.r, fx.o, fx.ts); if (!q) continue;
            const gg = sv("g", { transform: `translate(${f2(fx.x + q.x)},${f2(fx.y + q.y)}) rotate(${q.rot.toFixed(1)})`, opacity: q.a.toFixed(3) }, svg);
            sv("ellipse", { rx: f2(q.w / 2), ry: f2(q.h / 2), fill: fx.color, stroke: "#0a0712", "stroke-width": 2 }, gg);
            sv("ellipse", { cx: f2(-q.w * 0.12), cy: f2(-q.h * 0.18), rx: f2(q.w * 0.16), ry: f2(q.h * 0.14), fill: "rgba(255,255,255,0.7)" }, gg);
            this.fxNodes.push(gg);
          }
        }
      }
    }
    renderSoon(t) { // the shared SoonBubble: lands, holds, dries 1.35 s after the press
      for (const b of this.SOON) {
        const lt = t - b.at;
        if (lt < 0 || lt > 1.7) { b.e.style.opacity = 0; continue; }
        const L = land(lt, Presets.Dot, 3); let s = L.s, a = L.a;
        if (lt > 1.3) { const D = dry(lt - 1.3, 2); s *= D.s; a *= D.a; }
        const w = b.e.offsetWidth || 90, h = b.e.offsetHeight || 40;
        if (b.side === "below") css(b.e, { left: f2(b.x - w / 2) + "px", top: f2(b.y) + "px", opacity: a.toFixed(3), transform: `scale(${s.toFixed(3)})` });
        else if (b.side === "right") css(b.e, { left: f2(b.x + 8) + "px", top: f2(b.y - h / 2) + "px", opacity: a.toFixed(3), transform: `scale(${s.toFixed(3)})` });
        else css(b.e, { left: f2(b.x - w / 2) + "px", top: f2(b.y - h - 8) + "px", opacity: a.toFixed(3), transform: `scale(${s.toFixed(3)})` });
      }
    }
    renderWipes(t) { // SplatWipe: ink covers from a point, holds, a splat-shaped hole opens
      this.wipeNodes.forEach((n) => n.remove()); this.wipeNodes = [];
      const W = this.o.W, H = this.o.H, k = Math.hypot(W, H) / 2200;
      for (const w of this.WIPES) {
        const lt = t - w.at; if (lt < 0) continue;
        const coverT = 0.62, holeAt = coverT + w.hold;
        if (w.open && lt > holeAt + 1.2) continue;
        const g = sv("g", {}, this.wipeSvg); this.wipeNodes.push(g);
        if (lt >= holeAt && w.open) {
          const u = outCubic(u01(lt - holeAt, 0.95)), id = `m${Math.round(w.at * 1000)}_${Math.round(W)}`;
          const mk = sv("mask", { id }, g);
          sv("rect", { x: 0, y: 0, width: W, height: H, fill: "#fff" }, mk);
          sv("path", { d: WIPE_D, fill: "#000", transform: `translate(${W / 2},${H * 0.52}) rotate(${(-12 + 18 * u).toFixed(1)}) scale(${(1350 * k * u).toFixed(1)})` }, mk);
          sv("rect", { x: 0, y: 0, width: W, height: H, fill: w.color, mask: `url(#${id})` }, g);
        } else {
          const u = outQuart(u01(lt, coverT)), rr = lerp(40, 2400, u) * k;
          sv("path", { d: WIPE_D, fill: w.color, transform: `translate(${w.x},${w.y}) rotate(${(24 * (1 - u)).toFixed(1)}) scale(${rr.toFixed(1)})` }, g);
          if (lt < coverT) for (let i = 0; i < 9; i++) { const ang = i * 0.7 + 0.3, dd = rr * 0.55 + 60 * k; sv("circle", { cx: f2(w.x + Math.cos(ang) * dd), cy: f2(w.y + Math.sin(ang) * dd), r: f2((18 + 10 * Math.sin(i)) * k), fill: w.color }, g); }
        }
      }
    }
    drawHits() { // 44 pt touch areas (invisible in game)
      this.hitDrawn = true;
      const pts = ["loadout", "inventory", "shop", "gamemodes", "pass", "spawn", "invite", "gear", "admin", "offer", "coinsAdd", "gemsAdd", "arrow", "tb_gear"];
      const hp = 44 * this.pt, ox = this.o.x, oy = this.o.y;
      for (const n of pts) {
        if (this.sq[n] && !this.sq[n].show) continue;
        const [x, y] = this.at(n);
        let w = hp, h = hp;
        if (TAB[n]) { w = 124 * this.sec.bottom.sc; h = 98 * this.sec.bottom.sc; }
        if (n.startsWith("tb_")) { w = h = Math.max(hp, 34 * this.sec.topbar.sc); }
        if (n === "spawn") { w = 250 * this.sec.bottom.sc; h = 111 * this.sec.bottom.sc; }
        w = Math.max(w, hp); h = Math.max(h, hp);
        const e = el("div", "hp-hit", this.hitLayer); css(e, { left: x - ox - w / 2 + "px", top: y - oy - h / 2 + "px", width: w + "px", height: h + "px" });
      }
    }
  }
  const WIPE_D = blobPath(1, 3, 8, 0.12, 36);
  function starPath(cx, cy, ro, ri) {
    let d = "";
    for (let i = 0; i < 10; i++) { const a = -Math.PI / 2 + (i * Math.PI) / 5, r = i % 2 ? ri : ro; d += (i ? "L" : "M") + (cx + Math.cos(a) * r).toFixed(2) + "," + (cy + Math.sin(a) * r).toFixed(2); }
    return d + "Z";
  }
  function gearPath(cx, cy, ro, ri, n, hole) {
    let d = "";
    for (let i = 0; i < n * 2; i++) {
      const a0 = (i / (n * 2)) * Math.PI * 2, a1 = ((i + 1) / (n * 2)) * Math.PI * 2, r = i % 2 === 0 ? ro : ri, inset = i % 2 === 0 ? 0.12 : 0;
      const p0 = [cx + Math.cos(a0 + inset) * r, cy + Math.sin(a0 + inset) * r], p1 = [cx + Math.cos(a1 - inset) * r, cy + Math.sin(a1 - inset) * r];
      d += (i === 0 ? "M" : "L") + p0[0].toFixed(2) + "," + p0[1].toFixed(2) + "L" + p1[0].toFixed(2) + "," + p1[1].toFixed(2);
    }
    d += "Z";
    d += `M${cx + hole},${cy} A${hole},${hole} 0 1 0 ${cx - hole},${cy} A${hole},${hole} 0 1 0 ${cx + hole},${cy}Z`;
    return d;
  }

  window.LobbyHud = LobbyHud;
  window.HP = {
    TABS, TAB, INK, outBack, outCubic, lerp, clamp, u01,
    // 24 players in the server at the start (you = LiamBorn, the Figma name); the 25th joins in the players video
    ROSTER: [["InkDasher", 14], ["SquidKid_7", 12], ["LiamBorn", 10, true], ["TurfLord", 9], ["SplatQueen", 8], ["NeonNarwhal", 7], ["GooGoblin", 6],
      ["Blobby", 6], ["Kraken_Jr", 5], ["DripDrop", 5], ["PaintPal", 4], ["Sprinkle", 4], ["OctoPop", 3], ["RollerRex", 3], ["Squeegee", 3],
      ["MiloInk", 2], ["Zappy", 2], ["Bubbles99", 2], ["CoralCat", 1], ["Tidebot", 1], ["Glimmer", 1], ["Pebble", 0], ["Nori", 0], ["Wasabi", 0]],
  };
})();
