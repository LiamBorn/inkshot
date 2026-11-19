// Gamemode Selector preview engine (roblox-ui-motion-plan, 2026-11-13).
// Draws the user's Figma "GamemodeSelector" (Splatoon UI › InkShot): the "★ CLASSIC GAMEMODES ★" header, the Capture the
// Flag / Team Deathmatch / Free For All cards (ARCADE chips) and the two party squares, from the same layers' art
// (reference/gamemodes_figma_export, the 10-19 export of these cards) at the geometry measured from the user's 12:40
// screenshot (board ±2 px). Text is real text in the fonts Roblox draws (FredokaOne, Montserrat Black).
// Every motion of PLAN.md §5 (M#) and every effect (E#) is a call on the returned ui that schedules itself with K.at;
// the numbers are the plan's numbers. Switches: GS.FX (= the Roblox switches in PLAN §7).
(() => {
  const GS = (window.GS = {});
  const f2 = (v) => Math.round(v * 100) / 100;
  const ART = "art/cards/";

  GS.FX = {
    backdrop: "purple", // D1: "purple" (your 11-13 INSPECT-style ask) | "figma" (the frame: baseplate under black 80 %) | "dim" (the live lobby under black 80 %, blurred)
    edge: false,        // D2: the frame's rounded #BFBFBF 10 px edge
    copy: "fixed",      // D6: "fixed" | "figma" (subtitle copy)
    hoverStyle: "Outline", // D23 (your 11-13 ask): hover / focus = your white-outline Selected look (Inventory, GameLoadout, the HUD's held card); "Lift" = the first round's lift
    focusRing: false,   // M9: a separate pad ring (only with the Lift look; the Selected look IS the focus)
    innerHover: true,   // D8 (Lift look only): each card's own art moves on hover / focus
    shine: true,        // E3: one shine across a card when it is hovered / focused
    openShine: true,    // E4: one shine across the row at the end of the open
    raysSpin: true,     // E5: the rays turn while a card is hovered / focused
    ink: true,          // E6: click splat at the card's LEFT end, in the card's own colour (your 11-04 rule)
    fly: true,          // E7: the picked card flies into the Matching Bar
    searchChip: true,   // D13: the searched card wears SEARCHING
    closeX: "touch",    // D3: "touch" | "all" | "none"
    backdropInk: true,  // E1/E2: the backdrop's corner splats land and the glow comes up on open
  };
  GS.C = { top: "#382970", mid: "#251A4B", bot: "#140F2D", glow: "67,37,60", splat: "#372F52", lime: "#b2f02c", ink: "#141418", tile: "#262626" };

  // the three cards (10-19 card art; gradients = the Figma fills; ink = the card's own colour, sampled from its art)
  GS.MODES = [
    { key: "ctf", id: "CaptureTheFlag", queue: "QuickCaptureTheFlag", short: "CTF", title: "Capture the Flag", size: 36.5, cy: 69.4,
      sub: { figma: "Race to the final weapon to win!", fixed: "Steal the enemy flag to score!" },
      grad: ["#f2f4f8", "#aeb4c2", "#4a5262"], ink: "#aeb4c2", x: 354, w: 393 },
    { key: "tdm", id: "TeamDeathmatch", queue: "QuickTeamDeathmatch", short: "TDM", title: "Team Deathmatch", size: 29.5, cy: 75.8,
      sub: { figma: "The team with the most points wins!", fixed: "The team with the most points wins!" },
      grad: ["#6a7af2", "#3a3ac8", "#14146a"], ink: "#3a3ac8", x: 763, w: 394 },
    { key: "ffa", id: "FreeForAll", queue: "QuickFreeForAll", short: "FFA", title: "Free For All", size: 29.5, cy: 75.8,
      sub: { figma: "The player with the points wins", fixed: "The player with the most points wins!" },
      grad: ["#7accff", "#2e6ad8", "#0e1a5a"], ink: "#2e6ad8", x: 1173, w: 393 },
  ];

  // board geometry (Figma board px, measured from the 12:40 screenshot; the cards keep the 10-19 sizes, 185.5 px higher)
  const G = (GS.G = {
    cardY: 456, cardH: 210, subY: 104.8,
    head: { cy: 430.5, lineY: 428.5, l: [354, 795], r: [1127, 1566], starL: 815, starR: 1107, star: [17, 16], text: 21 },
    tiles: { y: 857, s: 96, gap: 12 },
    content: { cx: 960, cy: 685.5, w: 1212, h: 536 },
  });

  // ---------- a placed element with tweened dx, dy, s (uniform), sx, sy, a, r ----------
  const node = (GS.node = (parent, x, y, w, h, o = {}) => {
    const e = K.h(o.tag || "div", "pu-abs" + (o.cls ? " " + o.cls : ""), parent, o.html);
    K.box(e, x, y, w, h);
    const n = { e, x, y, w, h, dx: K.val(o.dx || 0), dy: K.val(o.dy || 0), s: K.val(o.s == null ? 1 : o.s), sx: K.val(o.sx == null ? 1 : o.sx), sy: K.val(1), a: K.val(o.a == null ? 1 : o.a), r: K.val(o.r || 0) };
    if (o.origin) e.style.transformOrigin = o.origin;
    if (o.z != null) e.style.zIndex = o.z;
    let shown = true;
    K.onRender(() => {
      const a = n.a.v;
      if (a < 0.003) { if (shown) { e.style.display = "none"; shown = false; } return; }
      if (!shown) { e.style.display = ""; shown = true; }
      e.style.opacity = a > 0.999 ? "1" : a.toFixed(3);
      let tf = `translate(${f2(n.dx.v)}px,${f2(n.dy.v)}px)`;
      const sv = n.sfn ? n.sfn() : n.s.v, sx = sv * n.sx.v, sy = sv * n.sy.v;
      if (Math.abs(sx - 1) > 1e-4 || Math.abs(sy - 1) > 1e-4) tf += ` scale(${sx.toFixed(4)},${sy.toFixed(4)})`;
      if (Math.abs(n.r.v) > 1e-3) tf += ` rotate(${n.r.v.toFixed(2)}deg)`;
      e.style.transform = tf;
    });
    n.move = (x2, y2) => { n.x = x2; n.y = y2; e.style.left = x2 + "px"; e.style.top = y2 + "px"; };
    return n;
  });
  // white art tinted (Roblox: ImageColor3 + ImageTransparency)
  const tint = (parent, src, x, y, w, h, color, alpha = 1, o = {}) => {
    const n = node(parent, x, y, w, h, o);
    const c = K.h("div", "gs-tint", n.e), u = `url(${src})`;
    Object.assign(c.style, { left: 0, top: 0, width: "100%", height: "100%", opacity: alpha, background: color, webkitMaskImage: u, maskImage: u });
    n.c = c; return n;
  };
  const pic = (parent, src, x, y, w, h, alpha = 1, o = {}) => {
    const n = node(parent, x, y, w, h, o);
    const i = K.h("img", "gs-img", n.e); i.src = src; if (alpha < 1) i.style.opacity = alpha;
    return n;
  };
  // FredokaOne text centred on (box), white with a dark outside stroke + a hard drop shadow (Roblox: UIStroke + Shadow label)
  const label = (parent, txt, x, y, w, h, size, o = {}) => {
    const n = node(parent, x, y, w, h, o);
    const e = K.h("div", o.mont ? "gs-mont" : "gs-title", n.e);
    Object.assign(e.style, { left: 0, top: 0, width: "100%", height: "100%", fontSize: f2(size) + "px", color: o.color || "#fff" });
    if (o.sw) { e.style.webkitTextStroke = `${f2(o.sw * 2)}px ${o.sc || "#0a0a14"}`; e.style.paintOrder = "stroke fill"; }
    if (o.shadow) e.style.textShadow = o.shadow;
    const sp = K.h("span", "", e); sp.textContent = txt;
    n.t = e; n.sp = sp; return n;
  };
  // a rough-edged square like the user's "AudioCategory › Panel" squares (jittered edges, as Figma's rough panels)
  const roughD = (w, h, seed) => {
    let s = seed; const r = () => ((s = (s * 16807) % 2147483647) / 2147483647 - 0.5);
    const p = [], st = 24, j = 0.9;
    for (let x = 0; x < w; x += st) p.push([x, r() * j]);
    for (let y = 0; y < h; y += st) p.push([w + r() * j, y]);
    for (let x = w; x > 0; x -= st) p.push([x, h + r() * j * 1.6]);
    for (let y = h; y > 0; y -= st) p.push([r() * j, y]);
    return "M" + p.map((q) => q.map((v) => v.toFixed(2)).join(" ")).join(" L") + " Z";
  };
  let uid = 0;
  const roughSquare = (parent, x, y, sz, o = {}) => {
    const n = node(parent, x, y, sz, sz, { origin: "50% 50%", ...o, cls: "gs-svg" });
    const id = "gsq" + uid++;
    n.e.innerHTML = `<svg viewBox="0 0 ${sz} ${sz}"><defs>
      <linearGradient id="${id}f" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#262626"/><stop offset="1" stop-color="#0b0b0b"/></linearGradient>
      <linearGradient id="${id}s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#666" stop-opacity=".18"/><stop offset=".55" stop-color="#666" stop-opacity=".85"/><stop offset="1" stop-color="#7a7a7a"/></linearGradient></defs>
      <path d="${roughD(sz, sz, 7 + (o.seed || 0))}" fill="url(#${id}f)" stroke="url(#${id}s)" stroke-width="3" style="filter:drop-shadow(0 3px 5px rgba(0,0,0,.45))"/></svg>`;
    return n;
  };
  GS.roughSquare = roughSquare;

  // ---------- device layout (PLAN §6) ----------
  GS.layout = (kind, W, H) => {
    const b = Math.min(W / 1920, H / 1080);
    let k = 1, sub = 1, showSub = true;
    if (kind === "phone") { k = Math.min((W - 2 * 61) / (G.content.w * b), (H - 70 - 27) / (G.content.h * b)); showSub = false; } // the ✕ row on top (70), the home-indicator inset below (27)
    else if (kind === "tablet") { k = Math.min((W * 0.9) / (G.content.w * b), (H * 0.84) / (G.content.h * b)); sub = 1.25; }
    else if (kind === "tv") { k = 0.9 * 1.12; sub = 1.2; } // 90 % title-safe x 1.12 (your lobby D14), subtitles a step bigger
    const cs = b * k;
    let ox, oy;
    if (kind === "phone") { ox = W / 2 - G.content.cx * cs; oy = 70 - 418 * cs; }
    else if (kind === "tablet") { ox = W / 2 - G.content.cx * cs; oy = H / 2 - G.content.cy * cs; }
    else { ox = W / 2 - 960 * cs; oy = H / 2 - 540 * cs; }
    return { b, k, cs, ox, oy, sub, showSub, kind, touch: kind === "phone" || kind === "tablet" };
  };
  GS.toCanvas = (lay, x, y) => [lay.ox + x * lay.cs, lay.oy + y * lay.cs];

  // ---------- the backdrop (D1) ----------
  const backdrop = (parent, W, H) => {
    const g = node(parent, 0, 0, W, H);
    const u = H / 1080, mode = GS.FX.backdrop;
    const bd = { g, splats: [], glow: null };
    if (mode === "purple") {
      const base = K.h("div", "pu-abs", g.e);
      Object.assign(base.style, { width: W + "px", height: H + "px", background: `linear-gradient(180deg, ${GS.C.top} 0%, ${GS.C.mid} 52%, ${GS.C.bot} 100%)` });
      bd.glow = node(g.e, 0, 0, W, H);
      bd.glow.e.style.background = `radial-gradient(ellipse ${f2(W * 0.5)}px ${f2(H * 0.55)}px at 50% 54%, rgba(${GS.C.glow},.95) 0%, rgba(${GS.C.glow},.5) 42%, rgba(${GS.C.glow},0) 100%)`;
      // the INSPECT picture's lighter splats in the bottom corners (the game's InkSplat art, tinted #372F52)
      [[-120 * u, H - 330 * u, 470 * u, 1, -18], [W - 560 * u, H - 470 * u, 660 * u, 4, 12]].forEach(([x, y, s, w, r]) => {
        const n = tint(g.e, `art/ink/splat${w}.webp`, x, y, s, s, GS.C.splat, 1, { origin: "50% 50%", r });
        bd.splats.push(n);
      });
    } else {
      const base = K.h("div", "pu-abs", g.e);
      if (mode === "figma") {
        const im = K.h("img", "gs-img", base); im.src = "art/bg/figma_baseplate.jpg"; im.style.objectFit = "cover";
        Object.assign(base.style, { width: W + "px", height: H + "px" });
      }
      const dim = K.h("div", "pu-abs", g.e); Object.assign(dim.style, { width: W + "px", height: H + "px", background: "rgba(0,0,0,.8)" });
      if (mode === "figma" && GS.FX.edge) {
        Object.assign(base.style, { borderRadius: 50 * u + "px", overflow: "hidden" });
        dim.style.borderRadius = 50 * u + "px";
        const ed = K.h("div", "pu-abs", g.e); Object.assign(ed.style, { width: W + "px", height: H + "px", borderRadius: 50 * u + "px", boxShadow: `inset 0 0 0 ${10 * u}px #bfbfbf` });
      }
    }
    return bd;
  };

  // ---------- the SPAWN splat wipe (UiScreens.OpenWipe, approximated) at the 11-06 menu speed (Speed 3, Hold 0.1: ≈ 0.8 s) ----------
  function splatD(n, seed) {
    let s = seed; const r = () => ((s = (s * 16807) % 2147483647) / 2147483647);
    const p = [];
    for (let i = 0; i < n; i++) { const a = (i / n) * Math.PI * 2; let rr = 0.8 + 0.16 * r(); if (i % 2 === 0) rr += 0.16 + 0.14 * r(); p.push([Math.cos(a) * rr, Math.sin(a) * rr]); }
    const m = (a, b) => [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2];
    let d = `M${m(p[n - 1], p[0]).map((v) => v.toFixed(4)).join(" ")}`;
    for (let i = 0; i < n; i++) { const q = p[i], nx = m(q, p[(i + 1) % n]); d += ` Q${q[0].toFixed(4)} ${q[1].toFixed(4)} ${nx[0].toFixed(4)} ${nx[1].toFixed(4)}`; }
    return d + " Z";
  }
  GS.wipe = (parent, W, H, t0, color = "#9be22d", opts = {}) => {
    const NS = "http://www.w3.org/2000/svg", id = "gswipe" + uid++;
    const sp = opts.speed || 3, hold = opts.hold != null ? opts.hold : 0.1, landMs = 450 / sp, holeMs = 650 / sp;
    const svg = document.createElementNS(NS, "svg");
    svg.setAttribute("width", W); svg.setAttribute("height", H); svg.style.position = "absolute"; svg.style.left = "0"; svg.style.top = "0"; svg.style.zIndex = 60; svg.style.opacity = 0;
    const Dd = splatD(26, 11), drops = [[0.62, -0.5, 0.09], [-0.7, 0.4, 0.07], [0.75, 0.45, 0.06], [-0.4, -0.72, 0.05], [0.1, 0.85, 0.06]];
    svg.innerHTML = `<defs><mask id="${id}"><rect width="${W}" height="${H}" fill="#fff"/><g id="${id}h"><path d="${Dd}" fill="#000"/></g></mask></defs>
      <g id="${id}l" fill="${color}"><path d="${Dd}"/>${drops.map((d) => `<circle cx="${d[0]}" cy="${d[1]}" r="${d[2]}"/>`).join("")}</g>
      <rect id="${id}r" width="${W}" height="${H}" fill="${color}" mask="url(#${id})"/>`;
    parent.appendChild(svg);
    const land = svg.querySelector(`#${id}l`), hole = svg.querySelector(`#${id}h`), rect = svg.querySelector(`#${id}r`);
    const cx = opts.cx != null ? opts.cx : W / 2, cy = opts.cy != null ? opts.cy : H / 2, R = Math.hypot(W, H) * 0.62;
    const Lv = K.val(0), Hh = K.val(0), on = K.val(0);
    K.onRender(() => {
      svg.style.opacity = on.v;
      land.setAttribute("transform", `translate(${cx} ${cy}) scale(${R * Lv.v}) rotate(${-14 + 14 * Lv.v})`);
      land.style.opacity = Hh.v > 0 ? 0 : 1; rect.style.opacity = Hh.v > 0 ? 1 : 0;
      hole.setAttribute("transform", `translate(${W / 2} ${H / 2}) scale(${R * 1.15 * Hh.v}) rotate(${20 * Hh.v})`);
    });
    K.at(t0, () => { on.set(1); Lv.set(0); Lv.to(1, landMs, "outCubic"); });
    K.at(t0 + landMs / 1000 + hold, () => { Hh.set(0.001); Hh.to(1, holeMs, "inCubic"); });
    K.at(t0 + landMs / 1000 + hold + holeMs / 1000, () => on.set(0));
    return { coverAt: t0 + landMs / 1000, revealAt: t0 + landMs / 1000 + hold, doneAt: t0 + landMs / 1000 + hold + holeMs / 1000 };
  };

  // ---------- your "selected" look (GameLoadout 11-08 Card2, Inventory 11-11 Selected, the HUD's held card 11-07):
  // the card leans into a quad with a white outline. Geometry from GameLoadout's hover plate (R24) on a 175 px card, scaled by
  // the card's height so wide cards lean by the same few pixels (k = h / 175).
  const leanQuad = (w, h) => { const k = h / 175; return [[-3.5 * k, 14 * k], [w + 1 * k, 1.5 * k], [w - 3.5 * k, h + 1.5 * k], [6.5 * k, h - 4 * k]]; };
  // move every edge of a convex quad inwards by d (edges offset, then neighbours intersected)
  const insetPoly = (pts, d) => {
    const n = pts.length, cx = pts.reduce((a, p) => a + p[0], 0) / n, cy = pts.reduce((a, p) => a + p[1], 0) / n;
    const lines = pts.map((p, i) => { const q = pts[(i + 1) % n]; let nx = q[1] - p[1], ny = p[0] - q[0]; const l = Math.hypot(nx, ny); nx /= l; ny /= l;
      const mx = (p[0] + q[0]) / 2, my = (p[1] + q[1]) / 2; if ((cx - mx) * nx + (cy - my) * ny < 0) { nx = -nx; ny = -ny; }
      return [p[0] + nx * d, p[1] + ny * d, q[0] + nx * d, q[1] + ny * d]; });
    return lines.map((L1, i) => { const L0 = lines[(i + n - 1) % n];
      const [x1, y1, x2, y2] = L0, [x3, y3, x4, y4] = L1; const den = (x1 - x2) * (y3 - y4) - (y1 - y2) * (x3 - x4);
      const a = x1 * y2 - y1 * x2, b = x3 * y4 - y3 * x4; return [(a * (x3 - x4) - (x1 - x2) * b) / den, (a * (y3 - y4) - (y1 - y2) * b) / den]; });
  };
  GS.leanQuad = leanQuad; GS.insetPoly = insetPoly;
  const ptsStr = (pts, ox = 0, oy = 0) => pts.map((p) => `${f2(p[0] + ox)},${f2(p[1] + oy)}`).join(" ");
  // Roblox's Back Out (overshoot 1.70158): the kit's outBack is milder (your Inventory's pop uses Roblox's)
  const robloxBackOut = (GS.robloxBackOut = (x) => { const s = 1.70158, t = x - 1; return 1 + (s + 1) * t * t * t + s * t * t; });
  GS.OUTLINE = { white: 4, ring: 2.5 }; // white outline px, then a dark ring inside it (GameLoadout's plate) before the face

  // the art of one card (rays, clouds, guns / splats / players, grain, shade, halftone, gloss); live = keep handles for motion
  const cardArt = (clip, m, w, h, c) => {
    const o = {};
    o.rays = tint(clip, ART + "rays.png", w / 2 - 334.05, 94.5 - 334.05, 668.1, 668.1, "#fff", 0.22, { origin: "50% 50%" });
    tint(clip, ART + (m.key === "tdm" ? "clouds_tdm.png" : "clouds.png"), 0, 0, w, h, "#fff", 0.12);
    if (m.key === "ctf") {
      o.sniper = pic(clip, ART + "sniper.png", 21.3, 25, 370, 97, 1, { origin: "60% 50%" });
      o.pistolR = pic(clip, ART + "pistol.png", 232, 99.05, 109, 69, 1, { origin: "40% 70%" });
      o.pistolL = pic(clip, ART + "pistol2.png", 22, 117, 89, 57, 1, { origin: "60% 70%" });
    } else if (m.key === "tdm") {
      o.splats = [tint(clip, ART + "splat_yellow.png", -24, -3, 192, 192, "rgb(232,232,58)", 0.95, { origin: "50% 50%" }),
        tint(clip, ART + "splat_purple.png", 236, 7, 192, 192, "rgb(176,32,216)", 0.95, { origin: "50% 50%" })];
      o.players = [[30.7, "yellow"], [72.7, "yellow"], [252.7, "purple"], [294.7, "purple"]].map(([px, col]) => pic(clip, ART + `tdm_player_${col}.png`, px, 129.8, 69, 82, 1, { origin: "50% 100%" }));
    } else {
      o.splats = [[16, 17, 72, "255,58,58", 1], [126, 57, 62, "255,138,30", 2], [266, 17, 82, "255,58,58", 3], [346, 97, 62, "255,74,200", 4]]
        .map(([sx, sy, sz, col, f]) => tint(clip, ART + `ffa_splat${f}.png`, sx, sy, sz, sz, `rgb(${col})`, 0.85, { origin: "50% 50%" }));
      o.players = [-0.3, 55.7, 271.7, 327.7].map((px, j) => pic(clip, ART + `ffa_player${j + 1}.png`, px, 132, 67, 80, 1, { origin: "50% 100%" }));
    }
    tint(clip, ART + (m.key === "tdm" ? "grain_tdm.png" : "grain.png"), 0, 0, w, h, "#fff", 0.06);
    const bs = K.h("div", "pu-abs", clip);
    Object.assign(bs.style, { left: 0, top: h - 126 + "px", width: w + "px", height: "126px", background: "linear-gradient(180deg, rgba(0,0,0,0), rgba(0,0,0,.62))" });
    tint(clip, ART + "halftone.png", (m.key === "tdm" ? 274 : 273), 0, 120, 120, "#fff", 0.12);
    const gl = K.h("div", "pu-abs", clip);
    Object.assign(gl.style, { left: 0, top: 0, width: w + "px", height: "73.5px", background: "linear-gradient(180deg, rgba(255,255,255,.16), rgba(255,255,255,0))" });
    return o;
  };

  // ---------- one card ----------
  // layers: body (face, art, border) → Selected (the leaning card + white outline, popping over it) → text (title, subtitle,
  // chips, upright and crisp) → the search ring
  const buildCard = (layer, m, i, lay) => {
    const x = m.x, y = G.cardY, w = m.w, h = G.cardH;
    const c = { m, i, x, y, w, h, hovered: false };
    const g = node(layer, x, y, w, h, { origin: "50% 50%" });
    c.g = g; c.lift = K.val(0); c.hs = K.val(1); c.ps = K.val(1); // hover scale, press scale (multiplied into g.s by render)
    c.body = node(g.e, 0, 0, w, h);
    const face = K.h("div", "gs-face", c.body.e);
    Object.assign(face.style, { width: w + "px", height: h + "px", background: `linear-gradient(180deg, ${m.grad[0]} 0%, ${m.grad[1]} 55%, ${m.grad[2]} 100%)` });
    K.onRender(() => {
      const l = c.lift.v;
      face.style.boxShadow = `0 ${f2(6 + 9 * l)}px ${f2(10 + 14 * l)}px rgba(0,0,0,${(0.45 + 0.12 * l).toFixed(3)}), inset 0 2px 0 rgba(255,255,255,.25), inset 0 -3px 0 rgba(0,0,0,.4)`;
    });
    const clip = K.h("div", "gs-clip", c.body.e);
    Object.assign(clip.style, { left: 0, top: 0, width: w + "px", height: h + "px", borderRadius: "8px" });
    Object.assign(c, cardArt(clip, m, w, h, c));
    // the shine band (E4 on open; E3 on hover only with the old Lift look)
    c.shineX = K.val(-200);
    const sh = K.h("div", "gs-shine", clip);
    K.onRender(() => { sh.style.transform = `translateX(${f2(c.shineX.v)}px) skewX(-18deg)`; sh.style.display = c.shineX.v < -150 || c.shineX.v > w + 40 ? "none" : ""; });
    // the border on top of the art (Figma draws a frame's stroke above its children)
    const bo = K.h("div", "pu-abs", c.body.e);
    Object.assign(bo.style, { left: 0, top: 0, width: w + "px", height: h + "px", borderRadius: "8px", boxShadow: "inset 0 0 0 3px rgba(0,0,0,.85)" });

    // ---- Selected: the leaning card with your white outline (a picture per card in Roblox, exported from Figma at 2×) ----
    const P = 16, outer = leanQuad(w, h), ring = insetPoly(outer, GS.OUTLINE.white), inner = insetPoly(outer, GS.OUTLINE.white + GS.OUTLINE.ring);
    c.sel = node(g.e, -P, -P, w + 2 * P, h + 2 * P, { a: 0, s: 0.85, origin: "50% 50%" });
    c.sel.e.style.filter = "drop-shadow(0 9px 12px rgba(0,0,0,.5))";
    const so = K.h("div", "gs-svg", c.sel.e); Object.assign(so.style, { left: 0, top: 0, width: w + 2 * P + "px", height: h + 2 * P + "px" });
    so.innerHTML = `<svg viewBox="0 0 ${w + 2 * P} ${h + 2 * P}"><polygon points="${ptsStr(outer, P, P)}" fill="#ffffff"/><polygon points="${ptsStr(ring, P, P)}" fill="rgba(10,10,20,.92)"/></svg>`;
    const sf = K.h("div", "pu-abs", c.sel.e);
    Object.assign(sf.style, { left: 0, top: 0, width: w + 2 * P + "px", height: h + 2 * P + "px", clipPath: `polygon(${inner.map((p) => `${f2(p[0] + P)}px ${f2(p[1] + P)}px`).join(", ")})` });
    const sface = K.h("div", "pu-abs", sf);
    Object.assign(sface.style, { left: P + "px", top: P + "px", width: w + "px", height: h + "px", background: `linear-gradient(180deg, ${m.grad[0]} 0%, ${m.grad[1]} 55%, ${m.grad[2]} 100%)`, boxShadow: "inset 0 2px 0 rgba(255,255,255,.25), inset 0 -3px 0 rgba(0,0,0,.4)" });
    const sclip = K.h("div", "gs-clip", sf); Object.assign(sclip.style, { left: P + "px", top: P + "px", width: w + "px", height: h + "px" });
    cardArt(sclip, m, w, h, null);

    // ---- text on top: title + subtitle (FredokaOne; Figma Fredoka Bold) + the chips ----
    c.text = node(g.e, 0, 0, w, h);
    const tl = c.text.e;
    const tsw = m.size >= 36 ? 3.2 : 2.7;
    c.title = label(tl, m.title, 0, m.cy - 30, w, 60, m.size, { sw: tsw, shadow: `0 ${f2(tsw)}px 0 rgba(0,0,0,.55)`, origin: "50% 50%" });
    const subTxt = m.sub[GS.FX.copy] || m.sub.fixed, subSize = 14.6 * lay.sub;
    c.sub = label(tl, subTxt, 0, G.subY - 15, w, 30, subSize, { sw: 1.5, sc: "rgba(0,0,0,.75)", shadow: `0 1.5px 0 rgba(0,0,0,.55)` });
    if (!lay.showSub) c.sub.a.set(0);
    c.noSub = !lay.showSub;
    c.chip = node(tl, w - 96, 12, 84, 22, { origin: "100% 50%" });
    c.chip.e.style.cssText += "border-radius:4px;background:linear-gradient(180deg,#ffffff,#dcdcdc);box-shadow:inset 0 0 0 1.5px rgba(0,0,0,.5),0 2px 0 rgba(0,0,0,.45);";
    const cl = K.h("div", "gs-mont", c.chip.e); Object.assign(cl.style, { left: 0, top: 0, width: "100%", height: "100%", fontSize: "13.2px", color: "#1a1a1a", paddingTop: "1px" }); cl.textContent = "ARCADE";
    // SEARCHING chip (M6, D13): lime, grows left from ARCADE's corner; the clock counts from the search start (m:ss, server time)
    const limeChip = (cw) => { const n = node(tl, w - 12 - cw, 12, cw, 22, { origin: "100% 50%", a: 0, s: 0 });
      n.e.style.cssText += `border-radius:4px;background:${GS.C.lime};box-shadow:inset 0 0 0 1.5px rgba(0,0,0,.5),0 2px 0 rgba(0,0,0,.45);`;
      const l = K.h("div", "gs-mont", n.e); Object.assign(l.style, { left: 0, top: 0, width: "100%", height: "100%", fontSize: "13.2px", color: "#141418", paddingTop: "1px", gap: "7px" }); n.l = l; return n; };
    c.schip = limeChip(140);
    const sT = K.h("span", "", c.schip.l); sT.textContent = "SEARCHING";
    const sC = K.h("span", "", c.schip.l); sC.style.fontVariantNumeric = "tabular-nums"; sC.textContent = "0:00";
    c.searchT0 = null;
    K.onRender((t) => { if (c.schip.a.v > 0.01 && c.searchT0 != null) { const q = Math.max(0, Math.floor(t - c.searchT0)); sC.textContent = `${Math.floor(q / 60)}:${String(q % 60).padStart(2, "0")}`; } });
    c.fchip = limeChip(116); c.fchip.l.textContent = "MATCH FOUND!";
    // E9 search glow: a lime ring around the card you're searching (the InkShot board's SearchGlow), on while searching
    c.glowA = K.val(0);
    const glow = K.h("div", "pu-abs", g.e);
    Object.assign(glow.style, { left: "-6px", top: "-6px", width: w + 12 + "px", height: h + 12 + "px", borderRadius: "13px", boxShadow: `0 0 0 3px ${GS.C.lime}, 0 0 20px rgba(178,240,44,.55)` });
    K.onRender(() => { const v = c.glowA.v; glow.style.opacity = v.toFixed(3); glow.style.display = v < 0.01 ? "none" : ""; });
    // scale = open scale x hover x press
    c.os = K.val(1);
    g.sfn = () => c.os.v * c.hs.v * c.ps.v;
    return c;
  };

  // ---------- the whole screen ----------
  GS.build = (parent, o = {}) => {
    const kind = o.kind || "pc", W = o.W || 1920, H = o.H || 1080, L = o.L || null;
    const lay = GS.layout(kind, W, H);
    const ui = { kind, W, H, L, lay, cards: [], tiles: [], focused: null, searching: null, open: false, inks: [] };
    const inksOut = (delay = 0) => { ui.inks.forEach((n) => n.a.to(0, 160, "inQuad", delay)); ui.inks = []; };
    const root = node(parent, 0, 0, W, H, { a: 0 }); root.e.style.zIndex = 20;
    ui.root = root;
    const bd = backdrop(root.e, W, H); ui.bd = bd;
    const content = K.h("div", "pu-abs", root.e);
    Object.assign(content.style, { width: "1920px", height: "1080px", transformOrigin: "0 0", transform: `translate(${f2(lay.ox)}px,${f2(lay.oy)}px) scale(${lay.cs.toFixed(5)})` });
    ui.content = content;

    // header: lines (left bright at its outer end, right brighter at its outer end: measured), stars, label
    const hd = node(content, 0, 0, 1920, 1080); ui.hd = hd;
    const hh = { ...G.head };
    if (kind === "phone") { // phones: the header label x1.15 (14 pt); the stars and line ends move out with it
      const half = 6.024 * hh.text * 1.15; hh.text *= 1.15;
      hh.starL = 960 - half - 18.5; hh.starR = 960 + half + 20.5; hh.l = [hh.l[0], hh.starL - 20]; hh.r = [hh.starR + 20, hh.r[1]];
    }
    const lineL = node(hd.e, hh.l[0], hh.lineY, hh.l[1] - hh.l[0], 3, { origin: "100% 50%" });
    Object.assign(lineL.e.style, { borderRadius: "2px", background: "linear-gradient(90deg, rgba(255,255,255,.78), rgba(255,255,255,.12))" });
    const lineR = node(hd.e, hh.r[0], hh.lineY, hh.r[1] - hh.r[0], 3, { origin: "0% 50%" });
    Object.assign(lineR.e.style, { borderRadius: "2px", background: "linear-gradient(90deg, rgba(255,255,255,.06), rgba(255,255,255,.42))" });
    const star = (cx) => tint(hd.e, ART + "header_star.png", cx - hh.star[0] / 2, hh.cy - hh.star[1] / 2, hh.star[0], hh.star[1], "#fff", 1, { origin: "50% 50%" });
    const starL = star(hh.starL), starR = star(hh.starR);
    const hText = label(hd.e, "CLASSIC GAMEMODES", 760, hh.cy - 15, 400, 30, hh.text, { mont: true, shadow: "0 2px 0 rgba(0,0,0,.45)" });
    ui.header = { lineL, lineR, starL, starR, hText };

    // cards (ink layer behind them: E6 splats sit under the card that was clicked)
    const cardsLayer = K.h("div", "pu-abs", content); ui.cardsLayer = cardsLayer;
    GS.MODES.forEach((m, i) => ui.cards.push(buildCard(cardsLayer, m, i, lay)));

    // party squares: you (+ members) then "+" while there is room; the row stays centred (D12 mirrors the lobby row)
    const tilesLayer = K.h("div", "pu-abs", content); ui.tilesLayer = tilesLayer;
    const T = G.tiles;
    const rowX = (n, j) => 960 - (n * T.s + (n - 1) * T.gap) / 2 + j * (T.s + T.gap);
    // a square's Selected look: the same lean + white outline, under its picture / "+" (GameLoadout's hovered slot)
    const squareSel = (sq) => {
      const P = 10, s0 = T.s, outer = leanQuad(s0, s0), ring = insetPoly(outer, 3);
      const n = node(sq.e, -P, -P, s0 + 2 * P, s0 + 2 * P, { a: 0, s: 0.85, origin: "50% 50%" });
      n.e.style.filter = "drop-shadow(0 6px 8px rgba(0,0,0,.5))";
      n.e.innerHTML = `<svg viewBox="0 0 ${s0 + 2 * P} ${s0 + 2 * P}" width="100%" height="100%"><polygon points="${ptsStr(outer, P, P)}" fill="#ffffff"/><polygon points="${ptsStr(ring, P, P)}" fill="#1a1a1a"/></svg>`;
      if (sq.e.children[1]) sq.e.insertBefore(n.e, sq.e.children[1]);
      return n;
    };
    const makeHead = (p, j, n) => {
      const sq = roughSquare(tilesLayer, rowX(n, j), T.y, T.s, { seed: j + 1 });
      const sel = squareSel(sq);
      PU.avatar(sq.e, p.av, 5, 5, T.s - 10, T.s - 10, { sw: 1.6, radius: "4px" });
      const cr = node(sq.e, T.s - 22, -12, 26, 18, { origin: "50% 100%", a: p.leader ? 1 : 0, s: p.leader ? 1 : 0 });
      cr.e.innerHTML = `<svg viewBox="0 0 19.6 13.07" width="100%" height="100%"><path d="${PU.P.crown.d}" fill="#ffd21f" stroke="#141418" stroke-width="1.6" paint-order="stroke"/></svg>`;
      return { g: sq, kind: "head", p, cr, sel };
    };
    const plusSq = roughSquare(tilesLayer, 0, T.y, T.s, { seed: 9 });
    const plusSel = squareSel(plusSq);
    const plusIcon = tint(plusSq.e, "art/party/plus.png", (T.s - 27) / 2, (T.s - 27) / 2, 27, 27, "#6a6a6a", 1, { origin: "50% 50%" });
    const plus = { g: plusSq, kind: "plus", icon: plusIcon, sel: plusSel };
    ui.party = { members: [], plus };
    ui.setParty = (members) => {
      for (const t of ui.tiles) if (t.kind === "head") t.g.e.remove();
      ui.party.members = members.slice();
      const n = members.length + (members.length < 4 ? 1 : 0);
      ui.tiles = members.map((p, j) => makeHead(p, j, n));
      plusSq.move(rowX(n, members.length), T.y); plusSq.a.set(members.length < 4 ? 1 : 0);
      if (members.length < 4) ui.tiles.push(plus);
    };
    ui.setParty(o.party || [{ ...PU.ME }]);
    // M10: a member joins: their square pops in (UIScale 0 -> 1, 0.28 s Back Out), the row re-centres (0.20 s Cubic Out),
    // "+" hides at 4; the crown pops onto the leader (0.25 s Back Out)
    ui.partyAdd = (t, p) => K.at(t, () => {
      const old = ui.tiles.map((tl) => ({ tl, x: tl.g.x }));
      const members = ui.party.members.concat([p]);
      const n = members.length + (members.length < 4 ? 1 : 0);
      const head = makeHead(p, members.length - 1, n);
      head.g.s.set(0); head.g.s.to(1, 280, "outBack");
      ui.party.members = members;
      const heads = ui.tiles.filter((tl) => tl.kind === "head");
      heads.forEach((tl, j) => { const nx = rowX(n, j); tl.g.dx.set(tl.g.x - nx + tl.g.dx.v); tl.g.move(nx, T.y); tl.g.dx.to(0, 200, "outCubic"); });
      ui.tiles = heads.concat([head]);
      if (members.length < 4) { const nx = rowX(n, members.length); plusSq.dx.set(plusSq.x - nx + plusSq.dx.v); plusSq.move(nx, T.y); plusSq.dx.to(0, 200, "outCubic"); ui.tiles.push(plus); }
      else { plusSq.s.to(0, 160, "inCubic"); plusSq.a.to(0, 160, "linear"); }
      void old;
    });
    ui.crown = (t, id) => K.at(t, () => {
      ui.tiles.forEach((tl) => { if (tl.kind !== "head") return; const on = tl.p.id === id && ui.party.members.length > 1; tl.cr.a.to(on ? 1 : 0, on ? 80 : 120, "linear"); tl.cr.s.to(on ? 1 : 0, on ? 250 : 150, on ? "outBack" : "inQuad"); });
    });

    // touch ✕ (D3): a rough square like the party squares, top-right inside the safe area
    const xs = kind === "phone" ? 60 : kind === "tablet" ? 64 : 64;
    const xNeeded = GS.FX.closeX === "all" || (GS.FX.closeX === "touch" && lay.touch);
    const safeR = kind === "phone" ? 61 : 24;
    const xb = roughSquare(root.e, W - safeR - xs, kind === "phone" ? 8 : 24, xs, { seed: 21, a: 0 });
    const xg = K.h("div", "pu-abs", xb.e); Object.assign(xg.style, { left: 0, top: 0, width: xs + "px", height: xs + "px" });
    xg.innerHTML = `<svg viewBox="0 0 24 24" width="100%" height="100%"><path d="M8 8 L16 16 M16 8 L8 16" stroke="#fff" stroke-width="2.6" stroke-linecap="round"/></svg>`;
    ui.closeBtn = xb; ui.closeNeeded = xNeeded;

    // pad focus ring (M9)
    const ring = node(content, 0, 0, 10, 10, { cls: "gs-ring", a: 0 });
    const rx = K.val(0), ry = K.val(0), rw = K.val(10), rh = K.val(10);
    K.onRender(() => { K.box(ring.e, f2(rx.v), f2(ry.v), f2(rw.v), f2(rh.v)); });
    ui.ring = ring;

    // ---------- helpers ----------
    const all = () => [hd, ...ui.cards.map((c) => c.g), ...ui.tiles.map((t) => t.g)];
    const restAll = () => {
      root.a.set(1); bd.g.a.set(1);
      if (bd.glow) bd.glow.a.set(1); bd.splats.forEach((s) => { s.s.set(1); s.a.set(1); });
      [lineL, lineR].forEach((l) => { l.sx.set(1); l.a.set(1); });
      [starL, starR].forEach((s) => { s.s.set(1); s.r.set(0); s.a.set(1); });
      hText.a.set(1); hText.dy.set(0); hd.a.set(1);
      ui.cards.forEach((c) => { c.g.a.set(1); c.g.dy.set(0); c.g.dx.set(0); c.os.set(1); c.title.a.set(1); c.title.s.set(1); if (!c.noSub) c.sub.a.set(1); c.chip.s.set(1); c.rays.r.set(0); });
      ui.tiles.forEach((t) => { t.g.a.set(1); t.g.dy.set(0); });
      if (ui.closeNeeded) { ui.closeBtn.a.set(1); ui.closeBtn.dx.set(0); }
    };

    // ---------- M1 open: at the wipe's reveal (the ScreenGui is already up under the ink at cover) ----------
    ui.present = (t) => K.at(t, () => {
      root.a.set(1); bd.g.a.set(1); ui.open = true;
      // everything waits for the reveal
      hd.a.set(1); [lineL, lineR].forEach((l) => l.sx.set(0)); [starL, starR].forEach((s) => { s.s.set(0); s.r.set(-120); }); hText.a.set(0);
      ui.cards.forEach((c) => { c.g.a.set(0); });
      ui.tiles.forEach((tl) => tl.g.a.set(0));
      if (bd.glow) bd.glow.a.set(GS.FX.backdropInk ? 0 : 1);
      bd.splats.forEach((s) => { if (GS.FX.backdropInk) { s.s.set(0.82); s.a.set(0); } });
      ui.closeBtn.a.set(0);
    });
    ui.reveal = (t, o2 = {}) => K.at(t, () => {
      // E1/E2: backdrop glow + corner splats land (ink pace: 0.30 s Back Out, 70 ms apart)
      if (GS.FX.backdropInk) {
        if (bd.glow) bd.glow.a.to(1, 300, "outQuad");
        bd.splats.forEach((s, j) => { s.a.to(1, 90, "linear", 1 + 70 * j); s.s.to(1, 300, "outBack", 1 + 70 * j); });
      }
      // header: label drops in (−10 px, 0.18 s Cubic Out), stars spin in (−120° → 0, UIScale 0 → 1, 0.26 s Back Out, +40 ms),
      // the lines draw outwards from the stars (0.28 s Cubic Out, +60 ms)
      hText.a.set(0); hText.dy.set(-10); hText.a.to(1, 150, "outQuad", 1); hText.dy.to(0, 180, "outCubic", 1);
      [starL, starR].forEach((s) => { s.s.to(1, 260, "outBack", 40); s.r.to(0, 260, "outCubic", 40); });
      [lineL, lineR].forEach((l) => { l.sx.set(0); l.sx.to(1, 280, "outCubic", 60); });
      // cards rise in 60 ms apart (Y +40 → 0, UIScale 0.94 → 1, 0.26 s Cubic Out; alpha 0.16 s), their art settles as they land
      ui.cards.forEach((c, j) => {
        const d = 100 + 60 * j;
        c.g.a.set(0); c.g.dy.set(40); c.os.set(0.94);
        c.g.a.to(1, 160, "outQuad", d); c.g.dy.to(0, 260, "outCubic", d); c.os.to(1, 260, "outCubic", d);
        c.rays.r.set(-15); c.rays.r.to(0, 420, "outCubic", d);
        if (c.sniper) { c.sniper.dx.set(-34); c.sniper.dx.to(0, 300, "outCubic", d + 40); c.pistolR.dy.set(14); c.pistolR.dy.to(0, 260, "outCubic", d + 80); c.pistolL.dy.set(14); c.pistolL.dy.to(0, 260, "outCubic", d + 100); }
        if (c.splats) c.splats.forEach((s, k) => { s.s.set(0.5); s.s.to(1, 260, "outBack", d + 40 + 30 * k); });
        if (c.players) c.players.forEach((p, k) => { p.dy.set(22); p.dy.to(0, 220, "outCubic", d + 80 + 40 * k); });
        c.title.a.set(0); c.title.s.set(1.18); c.title.a.to(1, 120, "outQuad", d + 120); c.title.s.to(1, 180, "outQuad", d + 120);
        if (!c.noSub) { c.sub.a.set(0); c.sub.a.to(1, 150, "outQuad", d + 170); }
        const ch = ui.searching === j ? c.schip : c.chip; ch.s.set(0); ch.s.to(1, 200, "outBack", d + 200);
      });
      // party squares rise in (Y +24 → 0, 0.22 s Cubic Out) 50 ms apart; the touch ✕ slides in from the right (0.20 s)
      ui.tiles.forEach((tl, j) => { const d = 340 + 50 * j; tl.g.a.set(0); tl.g.dy.set(24); tl.g.a.to(1, 150, "outQuad", d); tl.g.dy.to(0, 220, "outCubic", d); });
      if (ui.closeNeeded) { ui.closeBtn.a.set(0); ui.closeBtn.dx.set(30); ui.closeBtn.a.to(1, 150, "outQuad", 300); ui.closeBtn.dx.to(0, 200, "outCubic", 300); }
      // E4: one shine runs across the row when everything has landed (80 ms apart)
      if (GS.FX.openShine) ui.cards.forEach((c, j) => K.after(560 + 80 * j, () => shine(c)));
      if (o2.focus != null) ui.focus(K.t + 0.45, o2.focus);
    });
    ui.openWipe = (t, o2 = {}) => {
      const w = GS.wipe(parent, W, H, t, o2.color);
      ui.present(w.coverAt); if (L) L.dim(w.coverAt, true, 1);
      ui.reveal(w.revealAt + 0.05, o2);
      return w;
    };
    ui.openNow = (o2 = {}) => {
      restAll(); ui.open = true;
      if (L) { L.hud.a.set(0); if (PU.FX.blur && GS.FX.backdrop === "dim") L.blur.set(6 * (H / 1080)); }
      if (o2.focus != null) ui.focus(0, o2.focus, 0);
    };

    // ---------- M2 hover / pad focus on a card: lift 8 px, UIScale 1.035, deeper shadow (0.14 s Quad Out); E3 shine; E5 rays;
    // D8 its own art moves ----------
    function shine(c) { if (!c) return; c.shineX.set(-170); c.shineX.to(c.w + 60, 480, "outQuad"); }
    ui.hoverCard = (t, i, on = true) => K.at(t, () => {
      const c = ui.cards[i]; if (!c || c.hovered === on) return; c.hovered = on;
      if (GS.FX.hoverStyle === "Outline") {
        // M2 (D23): your Selected look pops up over the card: UIScale 0.85 → 1, 0.22 s Roblox Back Out, transparency 1 → 0 in
        // 0.08 s Quad Out; the card grows 4 % (0.10 s Quad Out) and its flat body fades under it. Leave: the look fades 0.10 s
        // Quad Out as it shrinks to 0.95 (0.10 s Quad In); the body comes back. No ink, no shine (your Inventory's numbers, 11-11)
        if (on) { c.sel.s.set(0.85); c.sel.a.to(1, 80, "outQuad"); c.sel.s.to(1, 220, robloxBackOut); c.body.a.to(0, 80, "outQuad", 40); c.hs.to(1.04, 100, "outQuad"); if (ui.searching === c.i) c.glowA.to(0, 80, "linear"); }
        else { c.sel.a.to(0, 100, "outQuad"); c.sel.s.to(0.95, 100, "inQuad"); c.body.a.to(1, 80, "outQuad"); c.hs.to(1, 100, "outQuad"); if (ui.searching === c.i) c.glowA.to(1, 120, "outQuad", 60); }
        return;
      }
      c.g.dy.to(on ? -8 : 0, 140, "outQuad"); c.hs.to(on ? 1.035 : 1, 140, "outQuad"); c.lift.to(on ? 1 : 0, 140, "outQuad");
      if (on && GS.FX.shine) shine(c);
      if (GS.FX.raysSpin) { if (on) c.rays.r.to(c.rays.r.v + 600, 60000, "linear"); else c.rays.r.to(c.rays.r.v + 4, 400, "outQuad"); }
      if (!GS.FX.innerHover) return;
      if (c.sniper) {
        c.sniper.dx.to(on ? 10 : 0, 220, on ? "outBack" : "outQuad"); c.sniper.r.to(on ? -2.5 : 0, 220, on ? "outBack" : "outQuad");
        c.pistolR.r.to(on ? 7 : 0, 220, on ? "outBack" : "outQuad"); c.pistolR.dy.to(on ? -4 : 0, 220, "outQuad");
        c.pistolL.r.to(on ? -7 : 0, 220, on ? "outBack" : "outQuad"); c.pistolL.dy.to(on ? -4 : 0, 220, "outQuad");
      }
      if (c.splats) c.splats.forEach((s, k) => { s.s.to(on ? (c.m.key === "ffa" ? 1.12 : 1.07) : 1, 240, on ? "outBack" : "outQuad", on ? 1 + 30 * k : 0); if (c.m.key === "ffa") s.r.to(on ? 10 * (k % 2 ? -1 : 1) : 0, 240, "outQuad"); });
      if (on && c.players) c.players.forEach((p, k) => { p.dy.to(-9, 110, "outQuad", 1 + 40 * k); p.dy.to(0, 150, "inQuad", 111 + 40 * k); });
    });
    // M3 press: UIScale 0.96 (0.06 s) → 1.05 (0.10 s) → 1 (0.10 s) + E6 the splat at its LEFT end in its own colour, behind it
    ui.pressCard = (t, i) => K.at(t, () => {
      const c = ui.cards[i];
      c.ps.to(0.96, 60, "outQuad"); c.ps.to(1.05, 100, "outQuad", 60); c.ps.to(1, 100, "outQuad", 160);
      if (GS.FX.ink && PU.FX.ink) { const n = PU.ink(cardsLayer, cardsLayer.firstChild, c.x + 0.1 * c.h, c.y + c.h / 2, 1.45 * c.h, c.m.ink, { which: 1 + (i % 5) }); if (n) ui.inks.push(n); }
    });
    // M4 pick: the press, then the search starts ON the card (your 10-29 G4: the screen stays open): SEARCHING + clock + glow
    ui.pick = (t, i) => { ui.pressCard(t, i); ui.setSearching(t + 0.12, i); };
    // M6b Match found: the chip turns MATCH FOUND! (pops 0 → 1, 0.22 s Back Out; the card bumps 1.06 → 1); 1.2 s later (your
    // 10-29 G5) the selector closes into the lobby and E7 flies the card into the Matching Bar
    ui.found = (t) => K.at(t, () => {
      const i = ui.searching; if (i == null) return; const c = ui.cards[i]; ui.isFound = true;
      c.schip.s.to(0, 120, "inQuad"); c.schip.a.to(0, 120, "linear");
      c.fchip.s.set(0); c.fchip.a.to(1, 80, "linear", 120); c.fchip.s.to(1, 220, "outBack", 120);
      c.ps.to(1.06, 100, "outQuad", 120); c.ps.to(1, 160, "outQuad", 220);
      K.after(1200, () => ui.close(K.t, "found"));
    });
    // M7 close (Backspace / pad B / the touch ✕ / a mouse click on the empty backdrop / 1.2 s after Match found): no wipe
    // (your 10-13 rule). With a search running, E7: the searched card flies into the Matching Bar's card (0.30 s Cubic In)
    // while the bar lands under it; otherwise the cards drop away (0.14 s Quad In, 30 ms apart, right to left)
    ui.close = (t, via = "key") => K.at(t, () => {
      if (!ui.open) return; ui.open = false;
      if (via === "x") { const b = ui.closeBtn; b.s.to(0.9, 60, "outQuad"); b.s.to(1, 120, "outQuad", 60); }
      ui.ring.a.to(0, 100, "linear"); ui.focused = null;
      const i = ui.searching, c = i != null ? ui.cards[i] : null;
      if (c && L) {
        const bar = L.matchBar({ mode: c.m.short, cancel: true, startedAt: c.searchT0 });
        const base = H / 1080, mf = 0.8 * base * (kind === "phone" ? 1.25 : 1), bw = 591.3 * mf;
        const bx = W / 2 - bw / 2 + (14 + 98) * mf, by = (kind === "phone" ? 10 : 26 * base) + (16 + 63) * mf;
        const [ccx, ccy] = GS.toCanvas(lay, c.x + c.w / 2, c.y + c.h / 2);
        if (GS.FX.fly) {
          c.g.e.style.zIndex = 5; c.glowA.to(0, 120, "linear");
          c.g.dx.to((bx - ccx) / lay.cs, 300, "inCubic"); c.g.dy.to((by - ccy) / lay.cs, 300, "inCubic");
          c.os.to((196 * mf) / (c.w * lay.cs), 300, "inCubic"); c.g.a.to(0, 80, "linear", 250);
        } else { c.g.a.to(0, 160, "inQuad"); }
        ui.cards.filter((x) => x !== c).forEach((x, j) => { x.g.dy.to(30, 160, "inQuad", 1 + 30 * j); x.g.a.to(0, 160, "inQuad", 1 + 30 * j); });
        bar.show(K.t + 0.04);
        if (ui.isFound) bar.found(K.t + 0.06);
        ui.bar = bar;
      } else {
        ui.cards.slice().reverse().forEach((x, j) => { x.g.dy.to(24, 140, "inQuad", 1 + 30 * j); x.g.a.to(0, 140, "inQuad", 1 + 30 * j); });
      }
      hd.a.to(0, 140, "inQuad", 40); ui.tiles.forEach((tl) => tl.g.a.to(0, 140, "inQuad", 40));
      ui.closeBtn.a.to(0, 120, "linear", 40); inksOut(40);
      bd.g.a.to(0, 180, "inQuad", 100);
      if (L) L.dim(K.t + (c ? 0.12 : 0.18), false, 150);
      K.after(c ? 420 : 320, () => resetHidden());
    });
    function resetHidden() {
      root.a.set(0); bd.g.a.set(1);
      if (ui.isFound) { ui.searching = null; ui.isFound = false; } // a closed screen keeps a running search (the bar shows it)
      ui.cards.forEach((c) => {
        c.g.e.style.zIndex = ""; c.g.dx.set(0); c.g.dy.set(0); c.os.set(1); c.hs.set(1); c.ps.set(1); c.lift.set(0); c.hovered = false;
        c.sel.a.set(0); c.sel.s.set(0.85); c.body.a.set(1);
        const on = ui.searching === c.i; c.glowA.set(on ? 1 : 0); c.fchip.a.set(0); c.schip.a.set(on ? 1 : 0); c.chip.a.set(on ? 0 : 1); c.chip.s.set(1);
        if (c.sniper) [c.sniper, c.pistolR, c.pistolL].forEach((n) => { n.dx.set(0); n.dy.set(0); n.r.set(0); });
        (c.splats || []).forEach((n) => { n.s.set(1); n.r.set(0); }); (c.players || []).forEach((n) => n.dy.set(0));
      });
      ui.tiles.forEach((tl) => { tl.g.s.set(1); tl.g.dy.set(0); if (tl.icon) tl.icon.r.set(0); if (tl.sel) { tl.sel.a.set(0); tl.sel.s.set(0.85); } });
    }

    // ---------- M5 party squares: hover grows 1.06 + lifts 3 px (0.12 s Quad Out), "+" turns a quarter (0.20 s Back Out);
    // press pops 0.92 → 1.05 → 1 with a centred splat in the square's own colour (#262626) ----------
    ui.hoverTile = (t, j, on = true) => K.at(t, () => {
      const tl = ui.tiles[j]; if (!tl) return;
      if (GS.FX.hoverStyle === "Outline" && tl.sel) {
        // the square's Selected look (lean + white outline) pops up the same way; the square grows 4 %
        if (on) { tl.sel.s.set(0.85); tl.sel.a.to(1, 80, "outQuad"); tl.sel.s.to(1, 220, robloxBackOut); tl.g.s.to(1.04, 100, "outQuad"); }
        else { tl.sel.a.to(0, 100, "outQuad"); tl.sel.s.to(0.95, 100, "inQuad"); tl.g.s.to(1, 100, "outQuad"); }
        if (tl.kind === "plus") tl.icon.r.to(on ? 90 : 0, 200, on ? "outBack" : "outQuad");
        return;
      }
      tl.g.s.to(on ? 1.06 : 1, 120, "outQuad"); tl.g.dy.to(on ? -3 : 0, 120, "outQuad");
      if (tl.kind === "plus") tl.icon.r.to(on ? 90 : 0, 200, on ? "outBack" : "outQuad");
    });
    ui.pressTile = (t, j) => K.at(t, () => {
      const tl = ui.tiles[j]; if (!tl) return;
      tl.g.s.to(0.92, 60, "outQuad"); tl.g.s.to(1.05, 100, "outQuad", 60); tl.g.s.to(1, 100, "outQuad", 160);
      if (GS.FX.ink && PU.FX.ink) { const n = PU.ink(tilesLayer, tilesLayer.firstChild, tl.g.x + G.tiles.s / 2, G.tiles.y + G.tiles.s / 2, 1.5 * G.tiles.s, GS.C.tile, { which: 3 }); if (n) ui.inks.push(n); }
    });

    // ---------- M9 pad focus: the ring glides (0.12 s Cubic Out) and the focused card gets M2 ----------
    const rectOf = (target) => {
      if (target.card != null) { const c = ui.cards[target.card]; return [c.x - 9, c.y - 8 - 9, c.w + 18, c.h + 18, c]; }
      const tl = ui.tiles[target.tile]; return [tl.g.x - 8, G.tiles.y - 3 - 8, G.tiles.s + 16, G.tiles.s + 16, null];
    };
    ui.focus = (t, target, ms = 120) => K.at(t, () => {
      if (typeof target === "number") target = { card: target };
      const [x, y, w, h, c] = rectOf(target);
      const prev = ui.focused;
      if (prev && prev.card != null && (target.card == null || prev.card !== target.card)) ui.hoverCard(K.t, prev.card, false);
      if (prev && prev.tile != null) ui.hoverTile(K.t, prev.tile, false);
      if (!GS.FX.focusRing) { /* the Selected look is the focus (D23) */ }
      else if (ms <= 0 || ring.a.v < 0.05) { rx.set(x); ry.set(y); rw.set(w); rh.set(h); ring.a.to(1, 100, "linear"); }
      else { rx.to(x, ms, "outCubic"); ry.to(y, ms, "outCubic"); rw.to(w, ms, "outCubic"); rh.to(h, ms, "outCubic"); }
      if (c) ui.hoverCard(K.t, target.card, true); else ui.hoverTile(K.t, target.tile, true);
      ui.focused = target;
    });

    // ---------- D13 searching: the searched card wears SEARCHING (the chip swaps 0.12 s / pops 0.20 s Back Out) ----------
    ui.setSearching = (t, i, startedAt) => K.at(t, () => {
      const prev = ui.searching; ui.searching = i; ui.isFound = false;
      if (prev != null && prev !== i) { const c = ui.cards[prev]; c.schip.s.to(0, 120, "inQuad"); c.schip.a.to(0, 120, "linear"); c.glowA.to(0, 120, "linear"); c.chip.a.to(1, 80, "linear", 120); c.chip.s.to(1, 200, "outBack", 120); }
      if (i != null) {
        const c = ui.cards[i]; c.searchT0 = startedAt != null ? startedAt : K.t;
        if (!GS.FX.searchChip) return;
        c.chip.s.to(0, 120, "inQuad"); c.chip.a.to(0, 120, "linear"); c.schip.a.to(1, 80, "linear", 120); c.schip.s.set(0); c.schip.s.to(1, 200, "outBack", 120);
        c.glowA.to(1, 160, "outQuad", 120);
      }
    });
    ui.searchingNow = (i, ago = 14) => { ui.searching = i; const c = ui.cards[i]; c.searchT0 = -ago; c.chip.a.set(0); c.chip.s.set(0); c.schip.a.set(1); c.schip.s.set(1); c.glowA.set(1); };

    // lookups for demos (canvas px)
    ui.cardAt = (i) => () => { const c = ui.cards[i]; return GS.toCanvas(lay, c.x + c.w * 0.5, c.y + c.h * 0.55); };
    ui.tileAt = (j) => () => K.centre(ui.tiles[j].g.e);
    ui.closeAt = () => K.centre(ui.closeBtn.e);
    return ui;
  };

  // ---------- a whole scene: device frame (touch / ultrawide), today's lobby (PLAY + party row), the selector (closed) ----------
  GS.scene = (stage, kind, o = {}) => {
    let parent = stage, W = 1920, H = 1080, dev = null;
    if (kind === "phone" || kind === "tablet" || kind === "ultrawide") { dev = PU.device(stage, kind, o.label); parent = dev.el; W = dev.W; H = dev.H; }
    const L = PU.lobby(parent, { kind: kind === "tv" ? "tv" : kind === "ultrawide" ? "pc" : kind, W, H, party: o.party });
    const ui = GS.build(parent, { kind: kind === "ultrawide" ? "pc" : kind, W, H, L, party: o.party });
    return { L, ui, dev, W, H, parent };
  };
})();
