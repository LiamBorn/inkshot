// SELECT A MODE preview engine (roblox-ui-motion-plan, 2026-11-17).
// Draws the user's Figma frame "SELECT A MODE" (Splatoon UI › NewInkShot › GROUP "Teleporting" 2242:3129) from its own
// geometry and art: the title + underline, the red X, the three tall cards in your two looks (the regular navy plate with
// its two cut corners = your "NonSelected · Common / Rare"; the tilted plate with the white outline = your "Selected ·
// Legendary"), the checker texture and shade, the party column (+ above you), and your white square overlay over the
// lobby. Text is real text in Luckiest Guy (a Roblox font, Enum.Font.LuckiestGuy).
// Every motion of PLAN.md §5 (M#) and every effect (E#) is a call on the returned ui that schedules itself with K.at;
// the numbers are the plan's numbers. Switches: SM.FX (= the Roblox switches in PLAN §7). Forked from the live
// GamemodeSelector's plan engine (reference/gamemode_selector/preview/gamemode.js, 11-13), which stays the source of
// the search / Matching Bar / party behaviour.
(() => {
  const SM = (window.SM = {});
  const f2 = (v) => Math.round(v * 100) / 100;

  SM.FX = {
    backdrop: "blur",   // D6 ★ "blur" (the lobby blurred + your square overlay) | "purple" (the live selector's 11-13 D1) | "none" (checks)
    sweep: true,        // E3: the square overlay sweeps in from the bottom-left corner on open
    labels: "modes",    // D3 ★ "modes" (the mode names on two lines) | "short" (CTF / TDM / FFA at your frame's size) | "figma" (1v1 / 2v2 / 4v4)
    art: "maps",        // D4 ★ "maps" (each mode's map picture from the game) | "figma" (the frame's placeholder art)
    selected: "hover",  // D5 ★ "hover" (your Selected plate on hover / pad focus) | "frame" (as drawn: the 3rd card always selected)
    avatar: "you",      // the square's picture: "you" (your headshot) | "sample" (the frame's sample picture)
    ink: false,         // D8 ★ no ink (your 11-17 "Remove the ink splats" on WEAPONS); true = the 11-13 left-end press splat
    fly: true,          // D10: the searched card flies into the Matching Bar
    searchChip: true,   // D11: SEARCHING m:ss on the card + the lime ring
    closeX: "all",      // D7 ★ your red X on every device | "touch" | "none"
    openShine: true,    // D16: one shine across the row at the end of the open
  };
  SM.C = { navy: "#00051a", plate: "#0c1832", lime: "#b2f02c", ink: "#141418", purpleTop: "#382970", purpleMid: "#251A4B", purpleBot: "#140F2D" };

  // the three cards (D2 ★ your three modes, 11-13 round 3; the frame's 1v1 / 2v2 / 4v4 are the other game's labels)
  SM.MODES = [
    { key: "ctf", id: "CaptureTheFlag", queue: "QuickCaptureTheFlag", short: "CTF", lines: ["CAPTURE", "THE FLAG"], figma: ["1", "v", "1"], pic: "art/maps/tide_ctf.jpg", ls: 8.96 },
    { key: "tdm", id: "TeamDeathmatch", queue: "QuickTeamDeathmatch", short: "TDM", lines: ["TEAM", "DEATHMATCH"], figma: ["2", "v", "2"], pic: "art/maps/tide_tdm.jpg", ls: 9.58 },
    { key: "ffa", id: "FreeForAll", queue: "QuickFreeForAll", short: "FFA", lines: ["FREE", "FOR ALL"], figma: ["4", "v", "4"], pic: "art/maps/test_ffa.jpg", ls: 9.34 },
  ];

  // ---------- geometry: your Figma frame, board px (2242:3129 relative to its 1920 x 1080 Background) ----------
  const CW = 393.6, CH = 536.2;
  const G = (SM.G = {
    cardX: [346.1, 765.6, 1186.1], cardY: 272.2, cw: CW, ch: CH, labelCy: 252.0, // the label's ink centre, card-local
    title: { cx: 960.5, top: 138, size: 67.89, inkTop: 145.4 }, underline: [659, 195.7, 593.3, 21.1], close: [1480.3, 163.8, 99.8, 91],
    plusSq: [52.2, 844.4, 85], meSq: [32.2, 938.4, 125], pitch: 94, plusIcon: [82.8, 875, 22.3],
    content: { x0: 346, y0: 138, x1: 1580.1, y1: 808.4 }, party: { x0: 32.2, y0: 844.4, x1: 157.2, y1: 1063.4 },
  });
  // your two plates (the Pick A Map cards' shapes re-drawn at this card's size on 11-16; corner cuts kept in px)
  const Wi = CW - 15.24, Hi = CH - 15.24;
  const REG = {
    outer: [[0, 0], [CW - 10.35, 0], [CW, 8.34], [CW, CH], [10.35, CH], [0, CH - 8.37]],
    inner: [[0, 0], [Wi - 7.62, 0], [Wi, 5.08], [Wi, Hi], [9.93, Hi], [0, Hi - 7.98]].map((p) => [p[0] + 7.62, p[1] + 7.62]),
  };
  const sTop = 43.48 / 424.43, lL = 15.87 / 253.97, lR = 9.65 / 297.31; // the Selected · Legendary tilt (top 5.85°, sides 3.58° / 1.86°)
  const xTR = CW - 10.47, yL = sTop * xTR, yBL = CH - 7.85, xBL = lL * (yBL - yL);
  const SEL = { outer: [[0, yL], [xTR, 0], [CW, 7.99], [CW - lR * (CH - 7.99), CH], [xBL + 10.29, CH], [xBL, yBL]] };
  // move every edge of a convex polygon inwards by d (negative = outwards); used for the inner plate, the outline, the ring
  const insetPoly = (SM.insetPoly = (pts, d) => {
    const n = pts.length; let a = 0; for (let i = 0; i < n; i++) { const p = pts[i], q = pts[(i + 1) % n]; a += p[0] * q[1] - q[0] * p[1]; }
    const sg = a > 0 ? 1 : -1; const L = [];
    for (let i = 0; i < n; i++) { const p = pts[i], q = pts[(i + 1) % n]; const dx = q[0] - p[0], dy = q[1] - p[1], l = Math.hypot(dx, dy);
      L.push({ px: p[0] - dy / l * sg * d, py: p[1] + dx / l * sg * d, dx, dy }); }
    return L.map((l2, i) => { const l1 = L[(i - 1 + n) % n]; const den = l1.dx * l2.dy - l1.dy * l2.dx;
      const t = ((l2.px - l1.px) * l2.dy - (l2.py - l1.py) * l2.dx) / den; return [l1.px + l1.dx * t, l1.py + l1.dy * t]; });
  });
  SEL.inner = insetPoly(SEL.outer, 7.3);
  SEL.white = insetPoly(SEL.outer, -7.26); // your 7.26 px white OUTSIDE stroke
  SM.REG = REG; SM.SEL = SEL;
  const pts = (p, ox = 0, oy = 0) => p.map((q) => `${f2(q[0] + ox)},${f2(q[1] + oy)}`).join(" ");
  const clipPoly = (p, ox = 0, oy = 0) => `polygon(${p.map((q) => `${f2(q[0] + ox)}px ${f2(q[1] + oy)}px`).join(", ")})`;
  const bbox = (p) => { const xs = p.map((q) => q[0]), ys = p.map((q) => q[1]); return [Math.min(...xs), Math.min(...ys), Math.max(...xs) - Math.min(...xs), Math.max(...ys) - Math.min(...ys)]; };

  // ---------- a placed element with tweened dx, dy, s (uniform), sx, sy, a, r (from the selector engine) ----------
  const node = (SM.node = (parent, x, y, w, h, o = {}) => {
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
  const pic = (parent, src, x, y, w, h, o = {}) => {
    const n = node(parent, x, y, w, h, o);
    const i = K.h("img", o.cover ? "sm-cover" : "sm-img", n.e); i.src = src; if (o.alpha != null) i.style.opacity = o.alpha;
    if (o.flip) i.style.transform = "scaleX(-1)";
    n.img = i; return n;
  };
  const tint = (parent, src, x, y, w, h, color, alpha = 1, o = {}) => {
    const n = node(parent, x, y, w, h, o);
    const c = K.h("div", "sm-tint", n.e), u = `url(${src})`;
    Object.assign(c.style, { left: 0, top: 0, width: "100%", height: "100%", opacity: alpha, background: color, webkitMaskImage: u, maskImage: u });
    return n;
  };
  // Roblox's Back Out (overshoot 1.70158): your Inventory's Selected pop (11-11) uses Roblox's, milder than the kit's outBack
  const robloxBackOut = (SM.robloxBackOut = (x) => { const s = 1.70158, t = x - 1; return 1 + (s + 1) * t * t * t + s * t * t; });

  // ---------- device layout (PLAN §6): the content block (title, cards, X) and the party column place separately ----------
  SM.layout = (kind, W, H) => {
    const b = Math.min(W / 1920, H / 1080), C = G.content, P = G.party;
    const ccx = (C.x0 + C.x1) / 2, ccy = (C.y0 + C.y1) / 2, cw = C.x1 - C.x0, ch = C.y1 - C.y0;
    const at = (cs, cxCanvas, cyCanvas, bx, by) => ({ cs, ox: cxCanvas - bx * cs, oy: cyCanvas - by * cs });
    let content, party, touch = kind === "phone" || kind === "tablet";
    if (kind === "phone") { // a party column in the left safe area, the content block beside it, filling the height
      const pcs = 0.67, left = 61, bottom = H - 27;
      party = at(pcs, left + (P.x1 - P.x0) * pcs / 2, bottom - (P.y1 - P.y0) * pcs / 2, (P.x0 + P.x1) / 2, (P.y0 + P.y1) / 2);
      const x0 = left + (P.x1 - P.x0) * pcs + 16, x1 = W - 61, y0 = 8, y1 = bottom;
      const cs = Math.min((x1 - x0) / cw, (y1 - y0) / ch);
      content = at(cs, (x0 + x1) / 2, (y0 + y1) / 2, ccx, ccy);
    } else if (kind === "tablet") { // content x1.40 of the board scale (≤ 90 % width), the party column under it, bottom-left
      const cs = b * Math.min((W * 0.9) / (cw * b), (H * 0.7) / (ch * b));
      content = at(cs, W / 2, H * 0.43, ccx, ccy);
      const pcs = b * 1.25;
      party = at(pcs, 24 + (P.x1 - P.x0) * pcs / 2, H - 24 - (P.y1 - P.y0) * pcs / 2, (P.x0 + P.x1) / 2, (P.y0 + P.y1) / 2);
    } else if (kind === "tv") { // the board in the 90 % title-safe area, the content x1.12 (your lobby D14)
      const bs = 0.9 * b;
      party = at(bs, W / 2, H / 2, 960, 540);
      content = at(bs * 1.12, W / 2 + (ccx - 960) * bs, H / 2 + (ccy - 540) * bs, ccx, ccy);
    } else {
      party = at(b, W / 2, H / 2, 960, 540); content = party;
    }
    return { b, content, party, kind, touch, W, H };
  };
  SM.toCanvas = (L, x, y, which = "content") => { const q = L[which]; return [q.ox + x * q.cs, q.oy + y * q.cs]; };

  // ---------- the backdrop: the lobby blurred (handled by the lobby, E2) + your white square overlay (E3) ----------
  const backdrop = (parent, W, H) => {
    const g = node(parent, 0, 0, W, H); const bd = { g };
    if (SM.FX.backdrop === "purple") {
      g.e.style.background = `linear-gradient(180deg, ${SM.C.purpleTop} 0%, ${SM.C.purpleMid} 52%, ${SM.C.purpleBot} 100%)`;
      return bd;
    }
    if (SM.FX.backdrop === "none") return bd;
    // your overlay (ui-resources grid, white fading from the bottom-left), exported frame-aligned from Figma; screens wider or
    // taller than 16:9 tile it (Roblox: a tiled ImageLabel rotated 11° under a UIGradient, so it always fills the screen)
    const ov = node(g.e, 0, 0, W, H);
    const k = Math.max(W / 1920, H / 1080), iw = 1920 * k, ih = 1080 * k;
    const im = K.h("img", "sm-img", ov.e); im.src = "art/frame/overlay.png";
    Object.assign(im.style, { left: f2((W - iw) / 2) + "px", top: f2(H - ih) + "px", width: f2(iw) + "px", height: f2(ih) + "px" });
    bd.ov = ov; bd.sweep = K.val(1); // 0 = hidden, 1 = fully in (E3: a soft diagonal edge travels from the bottom-left)
    K.onRender(() => {
      const p = bd.sweep.v;
      if (p >= 0.999) { ov.e.style.webkitMaskImage = ""; ov.e.style.maskImage = ""; return; }
      const edge = -30 + 160 * p; // % along the diagonal
      const m = `linear-gradient(45deg, #000 ${f2(edge - 30)}%, rgba(0,0,0,0) ${f2(edge)}%)`;
      ov.e.style.webkitMaskImage = m; ov.e.style.maskImage = m;
    });
    return bd;
  };

  // ---------- the SPAWN splat wipe (UiScreens.OpenWipe, approximated) at the 11-06 menu speed (Speed 3, Hold 0.1: ≈ 0.8 s) ----------
  let uid = 0;
  function splatD(n, seed) {
    let s = seed; const r = () => ((s = (s * 16807) % 2147483647) / 2147483647);
    const p = [];
    for (let i = 0; i < n; i++) { const a = (i / n) * Math.PI * 2; let rr = 0.8 + 0.16 * r(); if (i % 2 === 0) rr += 0.16 + 0.14 * r(); p.push([Math.cos(a) * rr, Math.sin(a) * rr]); }
    const m = (a, b) => [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2];
    let d = `M${m(p[n - 1], p[0]).map((v) => v.toFixed(4)).join(" ")}`;
    for (let i = 0; i < n; i++) { const q = p[i], nx = m(q, p[(i + 1) % n]); d += ` Q${q[0].toFixed(4)} ${q[1].toFixed(4)} ${nx[0].toFixed(4)} ${nx[1].toFixed(4)}`; }
    return d + " Z";
  }
  SM.wipe = (parent, W, H, t0, color = "#9be22d", opts = {}) => {
    const NS = "http://www.w3.org/2000/svg", id = "smwipe" + uid++;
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

  // ---------- the art inside a plate: the picture (zooms in on open), your shade, your ui-resources checker, the shine ----------
  const SHADE = "linear-gradient(180deg, rgba(21,21,21,0) 2.16%, rgba(21,21,21,.15) 17.37%, rgba(21,21,21,.429) 41.93%, rgba(21,21,21,.67) 61.81%, rgba(21,21,21,.99) 84.33%, rgba(21,21,21,1) 86.67%)";
  const plateArt = (parent, m, inner, ox, oy, sel, c) => {
    const [bx, by, bw, bh] = bbox(inner);
    const clip = K.h("div", "pu-abs", parent);
    Object.assign(clip.style, { left: 0, top: 0, width: CW + 2 * ox + "px", height: CH + 2 * oy + "px", clipPath: clipPoly(inner, ox, oy) });
    const src = SM.FX.art === "figma" ? "art/frame/key_art_placeholder.png" : m.pic;
    const p = pic(clip, src, bx + ox, by + oy, bw, bh, { cover: true, origin: "50% 50%" });
    const sh = K.h("div", "pu-abs", clip); Object.assign(sh.style, { left: bx + ox + "px", top: by + oy + "px", width: bw + "px", height: bh + "px", background: SHADE });
    // your checker (ui-resources, 13 %): a 264 px square at the top-left and a mirrored one at the right (the selected plate's
    // left square follows its 5.84° top edge); it fades downward on its own, so it covers the top of the card only
    const S = 264.16;
    if (!sel) {
      pic(clip, "art/frame/checker.png", bx + ox, by + oy, S, S, { alpha: 0.13 });
      pic(clip, "art/frame/checker.png", bx + bw - S + ox, by + oy, S, S, { alpha: 0.13, flip: true });
    } else {
      const tl = inner[0];
      const q = pic(clip, "art/frame/checker.png", tl[0] + ox, tl[1] + oy, 281.45, 281.19, { alpha: 0.13, origin: "0 0" });
      q.r.set(-5.84);
      pic(clip, "art/frame/checker.png", bx + bw + 2.7 - 264 + ox, by + oy, 264, 289, { alpha: 0.13, flip: true });
    }
    // the open shine (E4): a soft white band crossing the card once
    const shine = K.h("div", "sm-shine", clip);
    K.onRender(() => { const v = c.shineX.v; shine.style.transform = `translateX(${f2(v + ox)}px) skewX(-18deg)`; shine.style.display = v < -150 || v > CW + 40 ? "none" : ""; });
    return { clip, pic: p };
  };

  // ---------- one card: body (your regular plate) → sel (your Selected plate, popping over it) → ring → label → chips ----------
  const buildCard = (layer, m, i) => {
    const x = G.cardX[i], y = G.cardY;
    const c = { m, i, x, y, w: CW, h: CH, hovered: false };
    const g = node(layer, x, y, CW, CH, { origin: "50% 50%" });
    c.g = g; c.hs = K.val(1); c.ps = K.val(1); c.os = K.val(1); c.shineX = K.val(-200);
    g.sfn = () => c.os.v * c.hs.v * c.ps.v;
    // regular plate
    c.body = node(g.e, 0, 0, CW, CH);
    const bsvg = K.h("div", "sm-svg", c.body.e); Object.assign(bsvg.style, { left: 0, top: 0, width: CW + "px", height: CH + "px" });
    bsvg.innerHTML = `<svg viewBox="0 0 ${CW} ${CH}"><polygon points="${pts(REG.outer)}" fill="${SM.C.navy}"/>` +
      `<polygon points="${pts(REG.inner)}" fill="${SM.C.plate}" style="filter:drop-shadow(0 5px 7px rgba(0,0,0,.35))"/></svg>`;
    c.art = plateArt(c.body.e, m, REG.inner, 0, 0, false, c);
    // the Selected plate (a picture per card in Roblox: the tilted plate with your white outline)
    const P = 14;
    c.sel = node(g.e, -P, -P, CW + 2 * P, CH + 2 * P, { a: 0, s: 0.85, origin: "50% 50%" });
    c.sel.e.style.filter = "drop-shadow(0 9px 12px rgba(0,0,0,.45))";
    const ssvg = K.h("div", "sm-svg", c.sel.e); Object.assign(ssvg.style, { left: 0, top: 0, width: CW + 2 * P + "px", height: CH + 2 * P + "px" });
    ssvg.innerHTML = `<svg viewBox="0 0 ${CW + 2 * P} ${CH + 2 * P}"><polygon points="${pts(SEL.white, P, P)}" fill="#ffffff" stroke="#ffffff" stroke-width="0.6" stroke-linejoin="miter"/>` +
      `<polygon points="${pts(SEL.outer, P, P)}" fill="${SM.C.navy}"/><polygon points="${pts(SEL.inner, P, P)}" fill="${SM.C.plate}" fill-opacity=".94"/></svg>`;
    c.selArt = plateArt(c.sel.e, m, SEL.inner, P, P, true, c);
    // E9: the lime ring around the card you're searching (a still ring: no pulse)
    c.glowA = K.val(0);
    const ringPts = insetPoly(REG.outer, -7), RP = 16;
    const ring = node(g.e, -RP, -RP, CW + 2 * RP, CH + 2 * RP, { a: 0 });
    ring.e.innerHTML = `<svg viewBox="0 0 ${CW + 2 * RP} ${CH + 2 * RP}" width="100%" height="100%" style="overflow:visible"><polygon points="${pts(ringPts, RP, RP)}" fill="none" stroke="${SM.C.lime}" stroke-width="4" style="filter:drop-shadow(0 0 9px rgba(178,240,44,.75))"/></svg>`;
    ring.a = c.glowA; // the ring's transparency IS the glow value
    // the label: upright, on top of either plate (D3)
    c.text = node(g.e, 0, 0, CW, CH);
    c.label = node(c.text.e, 0, G.labelCy - 80, CW, 160, { origin: "50% 50%" });
    const lab = K.h("div", "sm-lg", c.label.e); Object.assign(lab.style, { left: 0, top: 0, width: "100%", height: "100%", textShadow: "3px 4px 0 rgba(0,0,0,.55)" });
    const mode = SM.FX.labels;
    if (mode === "figma") { // your frame: "1v1" with the v at 0.87 of the digits' size
      const sp = K.h("div", "", lab); Object.assign(sp.style, { fontSize: "98.2px", letterSpacing: m.ls + "px", marginTop: "30px", paddingLeft: m.ls + 4 + "px" });
      sp.innerHTML = `${m.figma[0]}<span style="font-size:85.4px">${m.figma[1]}</span>${m.figma[2]}`;
    } else if (mode === "short") {
      const sp = K.h("div", "", lab); Object.assign(sp.style, { fontSize: "98.2px", letterSpacing: "6px", marginTop: "30px", paddingLeft: "10px" }); sp.textContent = m.short;
    } else {
      m.lines.forEach((ln) => { const d = K.h("div", "", lab); Object.assign(d.style, { fontSize: "56px", lineHeight: "0.96", marginTop: "7px" }); d.textContent = ln; });
    }
    // SEARCHING m:ss and MATCH FOUND! pills (D11) in the dark bottom of the card
    const pill = (pw, txt) => { const n = node(c.text.e, CW / 2 - pw / 2, CH - 104, pw, 50, { a: 0, s: 0, origin: "50% 50%" });
      const d = K.h("div", "sm-pill", n.e); Object.assign(d.style, { left: 0, top: 0, width: "100%", height: "100%", background: SM.C.lime, fontSize: "27px", paddingTop: "5px",
        boxShadow: "inset 0 0 0 2.5px rgba(0,0,0,.55), 0 4px 0 rgba(0,0,0,.45)" }); n.d = d; if (txt) d.textContent = txt; return n; };
    c.schip = pill(268);
    const sT = K.h("span", "", c.schip.d); sT.textContent = "SEARCHING";
    const sC = K.h("span", "", c.schip.d); sC.style.fontVariantNumeric = "tabular-nums"; sC.textContent = "0:00";
    c.searchT0 = null;
    K.onRender((t) => { if (c.schip.a.v > 0.01 && c.searchT0 != null) { const q = Math.max(0, Math.floor(t - c.searchT0)); sC.textContent = `${Math.floor(q / 60)}:${String(q % 60).padStart(2, "0")}`; } });
    c.fchip = pill(256, "MATCH FOUND!");
    return c;
  };

  // ---------- the whole screen ----------
  SM.build = (parent, o = {}) => {
    const kind = o.kind || "pc", W = o.W || 1920, H = o.H || 1080, L = o.L || null;
    const lay = SM.layout(kind, W, H);
    const ui = { kind, W, H, L, lay, cards: [], tiles: [], focused: null, searching: null, open: false };
    const root = node(parent, 0, 0, W, H, { a: 0 }); root.e.style.zIndex = 20;
    ui.root = root;
    const bd = backdrop(root.e, W, H); ui.bd = bd;
    const layer = (q) => { const e = K.h("div", "pu-abs", root.e); Object.assign(e.style, { width: "1920px", height: "1080px", transformOrigin: "0 0", transform: `translate(${f2(q.ox)}px,${f2(q.oy)}px) scale(${q.cs.toFixed(5)})` }); return e; };
    const content = layer(lay.content), partyL = layer(lay.party);
    ui.content = content; ui.partyLayer = partyL;

    // title + underline (your frame: Luckiest Guy 67.9, a hard shadow 3 / 4 px; the underline a white 30 % wedge)
    const T = G.title;
    ui.title = node(content, T.cx - 400, T.top, 800, 68, { origin: "50% 50%" });
    const tt = K.h("div", "sm-lg", ui.title.e); Object.assign(tt.style, { left: 0, top: 0, width: "100%", height: "100%", fontSize: T.size + "px", paddingTop: "1px", textShadow: "3px 4px 0 rgba(0,0,0,.85)" });
    tt.textContent = "SELECT A MODE";
    const U = G.underline;
    ui.under = pic(content, "art/frame/underline.png", U[0], U[1], U[2] + 1, U[3] + 1, { origin: "50% 50%" });

    // the cards
    const cardsLayer = K.h("div", "pu-abs", content); ui.cardsLayer = cardsLayer;
    SM.MODES.forEach((m, i) => ui.cards.push(buildCard(cardsLayer, m, i)));
    if (SM.FX.selected === "frame") { const c = ui.cards[2]; c.sel.a.set(1); c.sel.s.set(1); c.body.a.set(0); }

    // your red X (D7 ★ on every device; the frame draws it)
    const X = G.close;
    const xNeeded = SM.FX.closeX === "all" || (SM.FX.closeX === "touch" && lay.touch);
    ui.closeBtn = pic(content, "art/frame/close.png", X[0], X[1], X[2] + 0.2, X[3] + 0.2, { origin: "50% 50%", a: xNeeded ? 1 : 0 });
    ui.closeNeeded = xNeeded;

    // the party column (D12): you at the bottom (125 px), your members' 85 px squares above, "+" on top while there's room
    const tilesLayer = K.h("div", "pu-abs", partyL); ui.tilesLayer = tilesLayer;
    const sq = (x, y, s, big) => { const n = node(tilesLayer, x, y, s, s, { origin: "50% 50%" });
      const im = K.h("img", "sm-img", n.e); im.src = big ? "art/frame/panel_big.png" : "art/frame/panel_small.png";
      Object.assign(im.style, { left: "-5px", top: 0, width: s + 10 + "px", height: s + 12 + "px" });
      return n; };
    // a square's Selected look: the lean + white outline (your D23 white outline on squares, 11-13), under its picture
    const squareSel = (n, s) => { const Pp = 10, k = s / 175, q = [[-3.5 * k, 14 * k], [s + 1 * k, 1.5 * k], [s - 3.5 * k, s + 1.5 * k], [6.5 * k, s - 4 * k]], rr = insetPoly(q, 3);
      const e = node(n.e, -Pp, -Pp, s + 2 * Pp, s + 2 * Pp, { a: 0, s: 0.85, origin: "50% 50%" });
      e.e.style.filter = "drop-shadow(0 6px 8px rgba(0,0,0,.5))";
      e.e.innerHTML = `<svg viewBox="0 0 ${s + 2 * Pp} ${s + 2 * Pp}" width="100%" height="100%"><polygon points="${pts(q, Pp, Pp)}" fill="#ffffff"/><polygon points="${pts(rr, Pp, Pp)}" fill="#1a1a1a"/></svg>`;
      n.e.insertBefore(e.e, n.e.children[1] || null); return e; };
    const crownOn = (n, s, show) => { const cr = node(n.e, -s * 0.05, -s * 0.2, s * 0.5, s * 0.34, { origin: "50% 100%", a: show ? 1 : 0, s: show ? 1 : 0, r: -18 });
      cr.e.innerHTML = `<svg viewBox="0 0 19.6 13.07" width="100%" height="100%"><path d="${PU.P.crown.d}" fill="#ffd21f" stroke="#141418" stroke-width="1.4" paint-order="stroke"/></svg>`; return cr; };
    const M = G.meSq;
    const meSq = sq(M[0], M[1], M[2], true);
    const meSel = squareSel(meSq, M[2]);
    if (SM.FX.avatar === "sample") pic(meSq.e, "art/frame/avatar_sample.png", 5, 2.5, 115, 115);
    else PU.avatar(meSq.e, PU.ME.av, 9, 7, 107, 107, { sw: 2, radius: "6px" });
    const meCrown = crownOn(meSq, M[2], false);
    const me = { g: meSq, kind: "head", p: PU.ME, cr: meCrown, sel: meSel, s: M[2] };
    const Pq = G.plusSq;
    const plusSq = sq(Pq[0], Pq[1], Pq[2], false);
    const plusSel = squareSel(plusSq, Pq[2]);
    const pi = G.plusIcon;
    const plusIcon = pic(plusSq.e, "art/frame/plus.png", pi[0] - Pq[0], pi[1] - Pq[1], pi[2] + 0.7, pi[2] + 0.7, { origin: "50% 50%" });
    const plus = { g: plusSq, kind: "plus", icon: plusIcon, sel: plusSel, s: Pq[2] };
    ui.party = { members: [PU.ME], plus, me };
    ui.tiles = [me, plus];
    const slotY = (k) => Pq[1] - G.pitch * k; // the k-th square above you (0 = right above)
    // M10: a member joins: their square pops in where "+" was (UIScale 0 → 1, 0.28 s Back Out), "+" moves up a slot (0.20 s Cubic
    // Out) and hides at 4; your crown pops on (0.25 s Back Out)
    ui.partyAdd = (t, p) => K.at(t, () => {
      const k = ui.party.members.length - 1; // 0 for the first friend
      const n = sq(Pq[0], slotY(k), Pq[2], false);
      const sel = squareSel(n, Pq[2]);
      PU.avatar(n.e, p.av, 7, 5, 71, 71, { sw: 1.6, radius: "5px" });
      n.s.set(0); n.s.to(1, 280, "outBack");
      const head = { g: n, kind: "head", p, sel, s: Pq[2] };
      ui.party.members.push(p);
      const heads = ui.tiles.filter((tl) => tl.kind === "head");
      ui.tiles = heads.concat([head]);
      if (ui.party.members.length < 4) { const ny = slotY(k + 1); plusSq.dy.set(plusSq.y - ny + plusSq.dy.v); plusSq.move(Pq[0], ny); plusSq.dy.to(0, 200, "outCubic"); ui.tiles.push(plus); }
      else { plusSq.s.to(0, 160, "inCubic"); plusSq.a.to(0, 160, "linear"); }
      if (ui.party.members.length === 2) { meCrown.a.to(1, 80, "linear", 120); meCrown.s.to(1, 250, "outBack", 120); }
    });

    // ---------- helpers ----------
    const restAll = () => {
      root.a.set(1); bd.g.a.set(1); if (bd.sweep) bd.sweep.set(1);
      ui.title.a.set(1); ui.title.dy.set(0); ui.under.a.set(1); ui.under.sx.set(1);
      ui.cards.forEach((c) => { c.g.a.set(1); c.g.dy.set(0); c.g.dx.set(0); c.os.set(1); c.label.a.set(1); c.label.s.set(1); c.art.pic.s.set(1); c.selArt.pic.s.set(1); });
      ui.tiles.forEach((tl) => { tl.g.a.set(1); tl.g.dy.set(0); });
      if (ui.closeNeeded) { ui.closeBtn.a.set(1); ui.closeBtn.s.set(1); }
    };

    // ---------- M1 open: at the wipe's reveal (the ScreenGui is already up under the ink at cover) ----------
    ui.present = (t) => K.at(t, () => {
      root.a.set(1); bd.g.a.set(1); ui.open = true;
      if (bd.sweep) bd.sweep.set(SM.FX.sweep ? 0 : 1);
      ui.title.a.set(0); ui.under.a.set(0); ui.closeBtn.a.set(0);
      ui.cards.forEach((c) => c.g.a.set(0));
      ui.tiles.forEach((tl) => tl.g.a.set(0));
    });
    ui.reveal = (t, o2 = {}) => K.at(t, () => {
      // E3: your square overlay sweeps in from the bottom-left (0.36 s Cubic Out) while the lobby blurs (E2, in L.dim)
      if (bd.sweep && SM.FX.sweep) { bd.sweep.set(0); bd.sweep.to(1, 360, "outCubic"); }
      // title drops in (Y −14 → 0, 0.15 s Cubic Out + fade, +0.05); the underline grows from its centre (×0.6 → 1, 0.18 s, +0.08)
      ui.title.dy.set(-14); ui.title.a.to(1, 150, "outQuad", 50); ui.title.dy.to(0, 150, "outCubic", 50);
      ui.under.sx.set(0.6); ui.under.a.to(1, 150, "outQuad", 80); ui.under.sx.to(1, 180, "outCubic", 80);
      // the X pops in (UIScale 0.6 → 1, 0.18 s Back Out + 0.12 s fade, +0.10)
      if (ui.closeNeeded) { ui.closeBtn.s.set(0.6); ui.closeBtn.a.to(1, 120, "outQuad", 100); ui.closeBtn.s.to(1, 180, "outBack", 100); }
      // cards rise in 60 ms apart (Y +40 → 0, UIScale 0.94 → 1, 0.26 s Cubic Out; fade 0.16 s), the picture settles (1.08 → 1,
      // 0.40 s Cubic Out), the label stamps (UIScale 1.18 → 1, 0.18 s Quad Out + 0.12 s fade, +0.12 after its card)
      ui.cards.forEach((c, j) => {
        const d = 100 + 60 * j;
        c.g.a.set(0); c.g.dy.set(40); c.os.set(0.94);
        c.g.a.to(1, 160, "outQuad", d); c.g.dy.to(0, 260, "outCubic", d); c.os.to(1, 260, "outCubic", d);
        [c.art.pic, c.selArt.pic].forEach((p) => { p.s.set(1.08); p.s.to(1, 400, "outCubic", d); });
        c.label.a.set(0); c.label.s.set(1.18); c.label.a.to(1, 120, "outQuad", d + 120); c.label.s.to(1, 180, "outQuad", d + 120);
        if (ui.searching === j) { c.schip.s.set(0); c.schip.s.to(1, 200, "outBack", d + 200); }
      });
      // the party squares rise (Y +24 → 0, 0.22 s Cubic Out + 0.15 s fade), you first, 50 ms apart, from +0.34
      ui.tiles.forEach((tl, j) => { const d = 340 + 50 * j; tl.g.a.set(0); tl.g.dy.set(24); tl.g.a.to(1, 150, "outQuad", d); tl.g.dy.to(0, 220, "outCubic", d); });
      // E4: one shine runs across the row when everything has landed (0.48 s Quad Out, 80 ms apart, from +0.56)
      if (SM.FX.openShine) ui.cards.forEach((c, j) => K.after(560 + 80 * j, () => shine(c)));
      if (o2.focus != null) ui.focus(K.t + 0.45, o2.focus);
    });
    ui.openWipe = (t, o2 = {}) => {
      const w = SM.wipe(parent, W, H, t, o2.color);
      ui.present(w.coverAt); if (L) L.dim(w.coverAt, true, 1);
      ui.reveal(w.revealAt + 0.05, o2);
      return w;
    };
    ui.openNow = (o2 = {}) => {
      restAll(); ui.open = true;
      if (L) { L.hud.a.set(0); if (PU.FX.blur) L.blur.set(8 * (H / 1080)); }
      if (o2.focus != null) ui.focus(0, o2.focus, 0);
    };

    // ---------- M2 hover / pad focus on a card: your Selected plate pops over it ----------
    function shine(c) { if (!c) return; c.shineX.set(-170); c.shineX.to(CW + 60, 480, "outQuad"); }
    ui.hoverCard = (t, i, on = true) => K.at(t, () => {
      const c = ui.cards[i]; if (!c || c.hovered === on) return; c.hovered = on;
      if (SM.FX.selected === "frame") { c.hs.to(on ? 1.04 : 1, 100, "outQuad"); return; }
      // the tilted plate with the white outline: UIScale 0.85 → 1 in 0.22 s (Roblox Back Out) + 0.08 s fade; the regular plate fades
      // under it (0.08 s, +0.04); the card grows 4 % (0.10 s Quad Out). Leave: the plate fades 0.10 s as it shrinks to 0.95 (Quad In)
      if (on) { c.sel.s.set(0.85); c.sel.a.to(1, 80, "outQuad"); c.sel.s.to(1, 220, robloxBackOut); c.body.a.to(0, 80, "outQuad", 40); c.hs.to(1.04, 100, "outQuad"); if (ui.searching === c.i) c.glowA.to(0, 80, "linear"); }
      else { c.sel.a.to(0, 100, "outQuad"); c.sel.s.to(0.95, 100, "inQuad"); c.body.a.to(1, 80, "outQuad"); c.hs.to(1, 100, "outQuad"); if (ui.searching === c.i) c.glowA.to(1, 120, "outQuad", 60); }
    });
    // M3 press: UIScale 0.96 (0.06 s) → 1.05 (0.10 s) → 1 (0.10 s), Quad Out; no ink (D8)
    ui.pressCard = (t, i) => K.at(t, () => {
      const c = ui.cards[i];
      c.ps.to(0.96, 60, "outQuad"); c.ps.to(1.05, 100, "outQuad", 60); c.ps.to(1, 100, "outQuad", 160);
    });
    // M4 pick: the press, then the search starts ON the card (your 10-29 G4: the screen stays open)
    ui.pick = (t, i) => { ui.pressCard(t, i); ui.setSearching(t + 0.12, i); };
    // M5 match found: SEARCHING → MATCH FOUND! (0.12 s out, 0.22 s Back Out in), the card bumps 1.06 → 1; 1.2 s later (your G5)
    // the screen closes and E7 flies the card into the Matching Bar
    ui.found = (t) => K.at(t, () => {
      const i = ui.searching; if (i == null) return; const c = ui.cards[i]; ui.isFound = true;
      c.schip.s.to(0, 120, "inQuad"); c.schip.a.to(0, 120, "linear");
      c.fchip.s.set(0); c.fchip.a.to(1, 80, "linear", 120); c.fchip.s.to(1, 220, "outBack", 120);
      c.ps.to(1.06, 100, "outQuad", 120); c.ps.to(1, 160, "outQuad", 220);
      K.after(1200, () => ui.close(K.t, "found"));
    });
    // M6 searching state (D11): SEARCHING m:ss pops at the card's bottom (0.20 s Back Out, +0.12) + the lime ring (0.16 s);
    // a second card moves it; the same card again (or C / pad X) stops it
    ui.setSearching = (t, i, startedAt) => K.at(t, () => {
      const prev = ui.searching; ui.searching = i; ui.isFound = false;
      if (prev != null && prev !== i) { const c = ui.cards[prev]; c.schip.s.to(0, 120, "inQuad"); c.schip.a.to(0, 120, "linear"); c.glowA.to(0, 120, "linear"); }
      if (i != null) {
        const c = ui.cards[i]; c.searchT0 = startedAt != null ? startedAt : K.t;
        if (!SM.FX.searchChip) return;
        c.schip.a.to(1, 80, "linear", 120); c.schip.s.set(0); c.schip.s.to(1, 200, "outBack", 120);
        if (!c.hovered) c.glowA.to(1, 160, "outQuad", 120);
      }
    });
    ui.searchingNow = (i, ago = 14) => { ui.searching = i; const c = ui.cards[i]; c.searchT0 = -ago; c.schip.a.set(1); c.schip.s.set(1); c.glowA.set(1); };
    // M7 close (X, Backspace, pad B, a mouse click on the empty backdrop, 1.2 s after Match found): no wipe (your 10-13 rule).
    // With a search running, E7: the searched card flies into the Matching Bar's card (0.30 s Cubic In) while the bar lands;
    // otherwise the cards drop away right to left (0.14 s Quad In, 30 ms apart)
    ui.close = (t, via = "key") => K.at(t, () => {
      if (!ui.open) return; ui.open = false;
      if (via === "x") { const b = ui.closeBtn; b.s.to(0.9, 60, "outQuad"); b.s.to(1, 120, "outQuad", 60); }
      if (ui.focused) { const f = ui.focused; if (f.card != null) ui.hoverCard(K.t, f.card, false); ui.focused = null; }
      const i = ui.searching, c = i != null ? ui.cards[i] : null;
      if (c && L) {
        const bar = L.matchBar({ mode: c.m.short, cancel: true, startedAt: c.searchT0 });
        const base = H / 1080, mf = 0.8 * base * (kind === "phone" ? 1.25 : 1), bw = 591.3 * mf;
        const bx = W / 2 - bw / 2 + (14 + 98) * mf, by = (kind === "phone" ? 10 : 26 * base) + (16 + 63) * mf;
        const q = lay.content, [ccx, ccy] = SM.toCanvas(lay, c.x + CW / 2, c.y + CH / 2);
        if (SM.FX.fly) {
          c.g.e.style.zIndex = 5; c.glowA.to(0, 120, "linear");
          c.g.dx.to((bx - ccx) / q.cs, 300, "inCubic"); c.g.dy.to((by - ccy) / q.cs, 300, "inCubic");
          c.os.to((126 * mf) / (CH * q.cs), 300, "inCubic"); c.g.a.to(0, 80, "linear", 250);
        } else { c.g.a.to(0, 160, "inQuad"); }
        ui.cards.filter((x2) => x2 !== c).forEach((x2, j) => { x2.g.dy.to(30, 160, "inQuad", 1 + 30 * j); x2.g.a.to(0, 160, "inQuad", 1 + 30 * j); });
        bar.show(K.t + 0.04);
        if (ui.isFound) bar.found(K.t + 0.06);
        ui.bar = bar;
      } else {
        ui.cards.slice().reverse().forEach((x2, j) => { x2.g.dy.to(24, 140, "inQuad", 1 + 30 * j); x2.g.a.to(0, 140, "inQuad", 1 + 30 * j); });
      }
      ui.title.a.to(0, 140, "inQuad", 40); ui.under.a.to(0, 140, "inQuad", 40);
      ui.tiles.forEach((tl) => tl.g.a.to(0, 140, "inQuad", 40));
      ui.closeBtn.a.to(0, 120, "linear", 40);
      bd.g.a.to(0, 180, "inQuad", 100);
      if (L) L.dim(K.t + (c ? 0.12 : 0.18), false, 150);
      K.after(c ? 420 : 320, () => resetHidden());
    });
    function resetHidden() {
      root.a.set(0); bd.g.a.set(1);
      if (ui.isFound) { ui.searching = null; ui.isFound = false; } // a closed screen keeps a running search (the bar shows it)
      ui.cards.forEach((c) => {
        c.g.e.style.zIndex = ""; c.g.dx.set(0); c.g.dy.set(0); c.os.set(1); c.hs.set(1); c.ps.set(1); c.hovered = false;
        if (SM.FX.selected !== "frame") { c.sel.a.set(0); c.sel.s.set(0.85); c.body.a.set(1); }
        const on = ui.searching === c.i; c.glowA.set(on ? 1 : 0); c.fchip.a.set(0); c.schip.a.set(on ? 1 : 0); c.schip.s.set(on ? 1 : 0);
      });
      ui.tiles.forEach((tl) => { tl.g.s.set(1); tl.g.dy.set(0); if (tl.icon) tl.icon.r.set(0); if (tl.sel) { tl.sel.a.set(0); tl.sel.s.set(0.85); } });
      ui.closeBtn.s.set(1);
    }

    // ---------- M8 the X: hover grows 8 % (0.10 s Quad Out); a press squashes 0.9 → 1 and closes (M7) ----------
    ui.hoverClose = (t, on = true) => K.at(t, () => ui.closeBtn.s.to(on ? 1.08 : 1, 100, "outQuad"));

    // ---------- M9 party squares: hover / focus pops the square's white outline (M2's numbers) and grows it 4 %; "+" turns a
    // quarter (0.20 s Back Out); press 0.92 → 1.05 → 1, then your Party screen ----------
    ui.hoverTile = (t, j, on = true) => K.at(t, () => {
      const tl = ui.tiles[j]; if (!tl) return;
      if (on) { tl.sel.s.set(0.85); tl.sel.a.to(1, 80, "outQuad"); tl.sel.s.to(1, 220, robloxBackOut); tl.g.s.to(1.04, 100, "outQuad"); }
      else { tl.sel.a.to(0, 100, "outQuad"); tl.sel.s.to(0.95, 100, "inQuad"); tl.g.s.to(1, 100, "outQuad"); }
      if (tl.kind === "plus") tl.icon.r.to(on ? 90 : 0, 200, on ? "outBack" : "outQuad");
    });
    ui.pressTile = (t, j) => K.at(t, () => {
      const tl = ui.tiles[j]; if (!tl) return;
      tl.g.s.to(0.92, 60, "outQuad"); tl.g.s.to(1.05, 100, "outQuad", 60); tl.g.s.to(1, 100, "outQuad", 160);
    });

    // ---------- M11 pad focus: no ring; the focused card or square wears its Selected look (M2 / M9) ----------
    ui.focus = (t, target, ms = 120) => K.at(t, () => {
      if (typeof target === "number") target = { card: target };
      const prev = ui.focused;
      if (prev && prev.card != null && (target.card == null || prev.card !== target.card)) ui.hoverCard(K.t, prev.card, false);
      if (prev && prev.tile != null && (target.tile == null || prev.tile !== target.tile)) ui.hoverTile(K.t, prev.tile, false);
      if (prev && prev.x && !target.x) ui.hoverClose(K.t, false);
      if (target.card != null) ui.hoverCard(K.t, target.card, true);
      else if (target.tile != null) ui.hoverTile(K.t, target.tile, true);
      else if (target.x) ui.hoverClose(K.t, true);
      ui.focused = target;
    });

    // lookups for demos (canvas px)
    ui.cardAt = (i) => () => { const c = ui.cards[i]; return SM.toCanvas(lay, c.x + CW * 0.5, c.y + CH * 0.55); };
    ui.tileAt = (j) => () => K.centre(ui.tiles[j].g.e);
    ui.closeAt = () => K.centre(ui.closeBtn.e);
    return ui;
  };

  // ---------- a whole scene: device frame (touch / ultrawide), today's lobby (PLAY + party row), the screen (closed) ----------
  SM.scene = (stage, kind, o = {}) => {
    let parent = stage, W = 1920, H = 1080, dev = null;
    if (kind === "phone" || kind === "tablet" || kind === "ultrawide") { dev = PU.device(stage, kind, o.label); parent = dev.el; W = dev.W; H = dev.H; }
    const L = PU.lobby(parent, { kind: kind === "tv" ? "tv" : kind === "ultrawide" ? "pc" : kind, W, H, party: o.party });
    const ui = SM.build(parent, { kind: kind === "ultrawide" ? "pc" : kind, W, H, L, party: o.party });
    return { L, ui, dev, W, H, parent };
  };
})();
