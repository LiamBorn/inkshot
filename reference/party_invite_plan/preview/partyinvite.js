// PARTY INVITE preview engine (roblox-ui-motion-plan, 2026-11-17).
// Draws the user's Figma frame (Splatoon UI › NewInkShot › GROUP "LobbyHUDNewPolished1" 2292:3354, the restyled copy of
// "Party Invite" 2286:31) from its own geometry: YOUR PARTY + the dashed line, your card (avatar, name, device icon,
// @username), three empty slots, SEARCH, ALL / FRIENDS, the red X, the 3-column player grid with blue INVITE buttons,
// the server status line, and the square overlay over the lobby. No textures (you removed the dots 11-17), no ink.
// Text is real text in Luckiest Guy / Montserrat (Roblox fonts). Every motion of PLAN.md §5 (M#) and effect (E#) is a
// call on the returned ui that schedules itself with K.at; the numbers are the plan's numbers. Switches: PI.FX.
(() => {
  const PI = (window.PI = {});
  const f2 = (v) => Math.round(v * 100) / 100;
  PI.FX = {
    world: "lobby",     // "lobby" (today's lobby, blurred) | "figma" (your frame's background picture, for the Figma check)
    sweep: true,        // E2: the square overlay sweeps in from the bottom-left on open
    status: true,       // D4 ★ your server status line stays over this screen (PC / console)
    sheen: true,        // E3: a sheen crosses INVITE on hover / focus
    crown: true,        // D8 ★ the leader crown (live since 11-08) on the leader's avatar once the party has 2+
    devices: true,      // D9 ★ each member's device icon next to their name (your frame's PC icon)
    firstTab: "friends",// D6 ★ opens on FRIENDS (your 11-08 pick) | "all" (as drawn)
    glyphs: false,      // console pad glyphs (set by the console demo)
    ink: false,         // no ink (your 11-17 "Remove the ink splats" rule)
  };
  // the status line's sample words: your frame's ("Los Angeles", "Version 0.41") or the ★ picks' (D7 your country, D5 the place version)
  PI.COPY = { region: "Los Angeles", version: "Version 0.41" };
  const C = (PI.C = { navy: "#01041a", dark: "rgba(10,5,20,.42)", white: "#ffffff", grey: "#7c8291", tabNavy: "#080b4a", lime: "#b2f02c", red: "#ff3d5e", crown: "#ffd21f" });
  // INVITE states (M4 / E4 / E5): rim, face, label outline, words, size
  const ST = (PI.ST = {
    invite: { rim: "#3ec7fd", face: "#2b9dd7", stroke: "#0b3a66", text: "INVITE", size: 25.36 },
    sent: { rim: "#a9ffb6", face: "#37c955", stroke: "#0d4a1d", text: "SENT", size: 25.36 },
    declined: { rim: "#ff9aab", face: "#ff3d5e", stroke: "#6b0a1e", text: "DECLINED", size: 20.2 },
    noanswer: { rim: "#c3c7cf", face: "#7c8291", stroke: "#2c2f38", text: "NO ANSWER", size: 17.6 },
    joining: { rim: "#a9ffb6", face: "#37c955", stroke: "#0d4a1d", text: "JOINED!", size: 21.5 },
  });

  // ---------- your frame, board px (relative to the 1920 x 1080 Background of 2292:3354) ----------
  const CW = 275.4, CH = 152.54;
  const G = (PI.G = {
    title: { x: 378.9, y: 225.4, size: 43.94 },
    dash: { x: 349.42, y: 268.86, h: 7.2, segs: [[0, 16.32], [21.12, 52.8], [59.52, 91.2], [96.96, 128.64], [135.36, 167.04], [171.84, 203.52], [210.24, 241.92], [246.72, 279.36], [285.12, 301.44]] },
    leader: { x: 332.9, y: 292.7, quad: [[0, 14.2], [335.6, 0], [327.2, 123.9], [4, 127.5]], av: [9.8, 22.5, 78.7, 86.4], name: [98.6, 27.1, 33.41], icon: [197.0, 22.5], user: [98.6, 56.5, 15.56] },
    slots: [{ x: 332, y: 444.3, quad: [[0, 4.9], [333.5, 0], [329.9, 116.1], [5.1, 120.5]] }, { x: 332.5, y: 582.2, quad: [[0, 13.8], [335.2, 0], [328.6, 123.6], [4.4, 128]] }, { x: 332.1, y: 727.9, quad: [[0, 14], [330.7, 0], [328.9, 124.1], [5, 127.9]] }],
    search: { x: 699.3, y: 215.3, w: 382.6, h: 45.2, label: [16.4, 13.5, 30.44] },
    tabs: [{ x: 1152.9, y: 214.9, quad: [[5.8, 1.4], [98, 0], [93.2, 44.6], [0, 44.6]], label: [27.4, 12.6, 29.14], text: "ALL" },
      { x: 1253.7, y: 214.9, quad: [[5.8, 1.4], [187.2, 0], [181, 43.2], [0, 44.6]], label: [39.8, 12.2, 29.36], text: "FRIENDS" }],
    close: { x: 1455.3, y: 175, rim: [[0, 0], [95.1, 2.49], [91.34, 85.4], [0.98, 86.68]], face: [7.53, 7.54, [[0, 0], [80.04, 2.49], [76.28, 71.6], [0.98, 72.58]]], X: [32.1, 23.2, 54.02] },
    list: { x: 698.9, y: 290.8, PX: 290.85, PY: 166.55, clip: [-21.4, -20.1, 910, 800] },
    card: { quad: [[0, 12], [CW, 0], [261.7, 149.18], [0, CH]], av: [1.94, 14.7, 73, 82.6], name: [77.2, 26.2, 26.38], user: [78.2, 48.8, 12.02],
      btn: [139.8, 94.24, 121.6, 43.5], rim: [[0, 0], [121.6, 0], [117.6, 43.5], [3.5, 43.5]], face: [6.1, 5.3, [[0, 0.5], [107.7, 0], [106.3, 32.4], [2.5, 33]]], label: [23.6, 13.76] },
    status: { region: [1422, 37, 16.3], pin: [1537.3, 38.4], ping: [1576, 35, 21.1], fps: [1641.3, 35, 21.1], version: [1720.7, 38, 18.8] },
    party: { x0: 332, y0: 225.4, x1: 668.5, y1: 855.8 },
  });
  const pts = (p, ox = 0, oy = 0) => p.map((q) => `${f2(q[0] + ox)},${f2(q[1] + oy)}`).join(" ");
  const clipPoly = (p, ox = 0, oy = 0) => `polygon(${p.map((q) => `${f2(q[0] + ox)}px ${f2(q[1] + oy)}px`).join(", ")})`;
  const insetPoly = (PI.insetPoly = (P, d) => { // move every edge of a convex polygon inwards by d (negative = outwards)
    const n = P.length; let a = 0; for (let i = 0; i < n; i++) { const p = P[i], q = P[(i + 1) % n]; a += p[0] * q[1] - q[0] * p[1]; }
    const sg = a > 0 ? 1 : -1; const L = [];
    for (let i = 0; i < n; i++) { const p = P[i], q = P[(i + 1) % n]; const dx = q[0] - p[0], dy = q[1] - p[1], l = Math.hypot(dx, dy); L.push({ px: p[0] - dy / l * sg * d, py: p[1] + dx / l * sg * d, dx, dy }); }
    return L.map((l2, i) => { const l1 = L[(i - 1 + n) % n]; const den = l1.dx * l2.dy - l1.dy * l2.dx; const t = ((l2.px - l1.px) * l2.dy - (l2.py - l1.py) * l2.dx) / den; return [l1.px + l1.dx * t, l1.py + l1.dy * t]; });
  });
  const searchQuad = (w, h = 45.2) => [[3.9, 0], [w, 0], [w - 4.8, h], [0, h]];
  // Roblox's Back Out (overshoot 1.70158)
  const backOut = (PI.backOut = (x) => { const s = 1.70158, t = x - 1; return 1 + (s + 1) * t * t * t + s * t * t; });

  // ---------- a placed element: base position (move), tweened dx, dy, s, sx, sy, a, r ----------
  const node = (PI.node = (parent, x, y, w, h, o = {}) => {
    const e = K.h(o.tag || "div", "pu-abs" + (o.cls ? " " + o.cls : ""), parent, o.html);
    K.box(e, x, y, w, h);
    const n = { e, x, y, w, h, dx: K.val(o.dx || 0), dy: K.val(o.dy || 0), s: K.val(o.s == null ? 1 : o.s), sx: K.val(1), sy: K.val(1), a: K.val(o.a == null ? 1 : o.a), r: K.val(o.r || 0) };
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
  // a filled polygon (with optional drop shadow); returns the node + the polygon element for recolouring
  const poly = (parent, x, y, quad, fill, o = {}) => {
    const xs = quad.map((q) => q[0]), ys = quad.map((q) => q[1]); const w = Math.max(...xs), h = Math.max(...ys);
    const n = node(parent, x, y, w, h, { origin: o.origin || "50% 50%", a: o.a, s: o.s });
    n.e.className = "pu-abs pi-svg";
    n.e.innerHTML = `<svg viewBox="0 0 ${f2(w)} ${f2(h)}"><polygon points="${pts(quad)}" fill="${fill}"${o.stroke ? ` stroke="${o.stroke}" stroke-width="${o.sw || 3}" stroke-linejoin="miter"` : ""}/></svg>`;
    n.pg = n.e.querySelector("polygon");
    if (o.shadow) n.e.style.filter = o.shadow;
    return n;
  };
  // an outline (the white "selected" look of your other screens, 3 px, 4 px outside the shape)
  const outline = (parent, x, y, quad, o = {}) => {
    const q = insetPoly(quad, -(o.gap == null ? 4 : o.gap)); const P = 12;
    const xs = quad.map((p) => p[0]), ys = quad.map((p) => p[1]); const w = Math.max(...xs), h = Math.max(...ys);
    const n = node(parent, x - P, y - P, w + 2 * P, h + 2 * P, { a: 0, origin: "50% 50%" });
    n.e.className = "pu-abs pi-svg";
    n.e.innerHTML = `<svg viewBox="0 0 ${f2(w + 2 * P)} ${f2(h + 2 * P)}"><polygon points="${pts(q, P, P)}" fill="none" stroke="${o.color || "#fff"}" stroke-width="${o.sw || 3}" stroke-linejoin="miter" style="filter:drop-shadow(0 0 ${o.glow || 6}px rgba(255,255,255,.45))"/></svg>`;
    n.pg = n.e.querySelector("polygon");
    return n;
  };
  const lg = (parent, txt, x, y, size, color, o = {}) => {
    const n = node(parent, x, y, o.w, null, o); n.e.className = "pu-abs pi-lg";
    Object.assign(n.e.style, { fontSize: f2(size) + "px", color });
    if (o.center) Object.assign(n.e.style, { textAlign: "center" });
    if (o.shadow) n.e.style.textShadow = o.shadow;
    if (o.stroke) { n.e.style.webkitTextStroke = o.stroke; n.e.style.paintOrder = "stroke fill"; }
    n.e.textContent = txt; return n;
  };
  const mx = (parent, txt, x, y, size, color, o = {}) => { const n = node(parent, x, y, o.w, null, o); n.e.className = "pu-abs pi-mx"; Object.assign(n.e.style, { fontSize: f2(size) + "px", color }); n.e.textContent = txt; return n; };
  // headshots: the frame's placeholder pictures (another game's avatars) or made-up blocky heads for extra players
  const headshot = (parent, p, x, y, w, h) => {
    if (p.img) { const n = node(parent, x, y, w, h, { origin: "50% 60%" }); const i = K.h("img", "pi-img", n.e); i.src = p.img; i.style.objectFit = "contain"; return n; }
    const s = Math.min(w, h) * 0.86; const n = node(parent, x + (w - s) / 2, y + (h - s) / 2, s, s, { origin: "50% 60%" });
    PU.avatar(n.e, p.av, 0, 0, s, s, { sw: 2 }); return n;
  };
  // device icons (D9): PC (your frame's icon), console (a pad), phone
  const ICON = {
    pc: `<svg viewBox="0 0 26 23" width="100%" height="100%"><path d="M23.38 1.53H2.49C1.96 1.53 1.53 1.96 1.53 2.49V14.57C1.53 15.1 1.96 15.53 2.49 15.53H23.38C23.91 15.53 24.34 15.1 24.34 14.57V2.49C24.34 1.96 23.91 1.53 23.38 1.53Z" fill="none" stroke="#fff" stroke-width="3.07"/><path d="M14.57 16.67H11.31V20.12H14.57Z" fill="#fff"/><path d="M19.07 19.74H6.8C6.49 19.74 6.23 20 6.23 20.32V22.14C6.23 22.46 6.49 22.71 6.8 22.71H19.07C19.39 22.71 19.65 22.46 19.65 22.14V20.32C19.65 20 19.39 19.74 19.07 19.74Z" fill="#fff"/></svg>`,
    console: `<svg viewBox="0 0 26 23" width="100%" height="100%"><path d="M7 5H19C22.5 5 24.6 8 25 13L25.3 16.6C25.6 19.4 22.6 20.4 21 18.3L18.6 15.4H7.4L5 18.3C3.4 20.4 0.4 19.4 0.7 16.6L1 13C1.4 8 3.5 5 7 5Z" fill="#fff"/><rect x="5.4" y="9.4" width="6.2" height="2.2" fill="#01041a"/><rect x="7.4" y="7.4" width="2.2" height="6.2" fill="#01041a"/><circle cx="18.2" cy="9.6" r="1.4" fill="#01041a"/><circle cx="20.6" cy="12" r="1.4" fill="#01041a"/></svg>`,
    phone: `<svg viewBox="0 0 26 23" width="100%" height="100%"><rect x="7.2" y="1.5" width="11.6" height="20" rx="2.4" fill="none" stroke="#fff" stroke-width="3"/><rect x="11" y="17.2" width="4" height="1.8" rx=".9" fill="#fff"/></svg>`,
  };
  const deviceIcon = (parent, kind, x, y, s = 1) => { const n = node(parent, x, y, 26 * s, 23 * s); n.e.innerHTML = ICON[kind] || ICON.pc; return n; };
  const crown = (parent, x, y, w, show) => { const n = node(parent, x, y, w, w * 0.667, { origin: "50% 100%", a: show ? 1 : 0, s: show ? 1 : 0, r: -18 });
    n.e.innerHTML = `<svg viewBox="0 0 19.6 13.07" width="100%" height="100%"><path d="${PU.P.crown.d}" fill="${C.crown}" stroke="#141418" stroke-width="1.4" paint-order="stroke"/></svg>`; return n; };
  const glyph = (parent, txt, x, y, d, o = {}) => { const n = node(parent, x, y, d * (o.w || 1), d, { origin: "50% 50%" }); n.e.className = "pu-abs " + (o.w ? "pi-pill" : "pi-glyph");
    Object.assign(n.e.style, { fontSize: f2(d * (o.w ? 0.5 : 0.56)) + "px", background: o.bg || "#f2f2f2", color: o.fg || "#141418" }); n.e.textContent = txt; return n; };

  // ---------- players: your frame's 15 cards (placeholder names + pictures from the reference game) + a few more ----------
  const A = (bg, sk, hair, hc, sh, ex) => ({ bg, sk, hair, hc, sh, ex });
  const FR = [["Dar", "darmayo0", "pc"], ["Amr", "amR_RBxx", "phone"], ["M4lakuu", "M4lakuu", "pc"], ["Potato", "OccasionallyPotato", "console"], ["WoaBroHello", "WoaBroHello", "pc"],
    ["Hazu", "HazuDev", "phone"], ["Rodin", "rodinzx", "pc"], ["Toff", "toff", "pc"], ["Maciek_84", "Maciek_848484", "console"], ["Buildermen", "Falco202239", "pc"], ["Petcch", "georga123zxc", "phone"],
    ["Encryptal", "Encryptal", "pc"], ["Duck", "Duckitale", "pc"], ["Kali", "Dev_Kali", "phone"], ["Canard", "canardev", "pc"]];
  const FRIENDS = { Dar: 1, Potato: 1, Hazu: 1, Toff: 1, Buildermen: 1, Kali: 1 };
  PI.PLAYERS = FR.map(([name, user, dev], i) => ({ id: "f" + i, name, user, dev, img: i === 2 ? null : `art/avatars/avatar_${Math.floor(i / 3)}${i % 3}.png`, empty: i === 2, where: "here", friend: !!FRIENDS[name] }));
  PI.PLAYERS.push(
    { id: "x1", name: "TurfLord", user: "TurfLord99", dev: "pc", where: "here", av: A("#4c2a85", "#c98c5c", "cap", "#111", "#ffd21f") },
    { id: "x2", name: "Glimmer", user: "GlimmerGG", dev: "phone", where: "here", av: A("#c94ca4", "#f1c08f", "long", "#f4e04d", "#20202a") },
    { id: "x3", name: "RollerRiot", user: "RollerRiot", dev: "console", where: "here", av: A("#2a7ab8", "#f6d36b", "none", "#000", "#e94b3c", "shades") },
    { id: "x4", name: "Brine", user: "BrineTime", dev: "pc", where: "here", av: A("#1f5f5b", "#e2a978", "spiky", "#3ad1c4", "#2b2d38") },
    { id: "x5", name: "Cosmo", user: "CosmoChroma", dev: "pc", where: "here", av: A("#38207a", "#8d5a3b", "buzz", "#151515", "#b2f02c") },
    { id: "x6", name: "Dew", user: "DewDrop_7", dev: "phone", where: "here", av: A("#3a8f3f", "#f3c9a1", "bob", "#a35a2a", "#f4f4f4") },
    { id: "k1", name: "InkDasher", user: "InkDasher_YT", dev: "pc", where: "here", friend: true, av: A("#7a3fb8", "#f6d36b", "spiky", "#2a2a2a", "#e94f9a") },
    { id: "k2", name: "Kelpie", user: "KelpieKid", dev: "console", where: "match", friend: true, av: A("#2d6b3f", "#e2a978", "cap", "#2d7be8", "#f1f1f1") },
    { id: "k3", name: "Mango", user: "MangoMadness", dev: "phone", where: "roblox", friend: true, av: A("#e3a21a", "#c98c5c", "spiky", "#ff6a00", "#2a2a2a") });
  PI.ME = { id: "me", name: "night", user: "nightycode", dev: "pc", img: "art/avatars/avatar_leader.png", leader: true };
  // ALL = everyone in this lobby server, friends first; FRIENDS = friends here, then in a match, then elsewhere on Roblox
  PI.listFor = (tab, exclude = []) => {
    const pool = PI.PLAYERS.filter((p) => !exclude.includes(p.id));
    if (tab === 1) { const o = { here: 0, match: 1, roblox: 2 }; return pool.filter((p) => p.friend).sort((a, b) => o[a.where] - o[b.where]); }
    const here = pool.filter((p) => p.where === "here");
    return here.filter((p) => p.id[0] === "f").concat(here.filter((p) => p.id[0] !== "f"));  // the frame's order first
  };

  // ---------- device layout (PLAN §6): party column, top row and the grid place separately ----------
  PI.layout = (kind, W, H) => {
    const b = Math.min(W / 1920, H / 1080);
    const L = { kind, W, H, b, touch: kind === "phone" || kind === "tablet" };
    if (!L.touch) {
      const k = kind === "tv" ? 0.92 * b : b, ox = (W - 1920 * k) / 2, oy = (H - 1080 * k) / 2;
      L.party = L.top = L.status = { ox, oy, cs: k };
      L.list = { ox: ox + G.list.x * k, oy: oy + G.list.y * k, cs: k, cols: 3, PX: G.list.PX, PY: G.list.PY, clip: G.list.clip };
      L.top.custom = null; return L;
    }
    const P = G.party, ph = P.y1 - P.y0, pw = P.x1 - P.x0;
    const t = kind === "phone" ? { m: 61, top: 8, pcs: (H - 16) / ph, gcs: 1.2, tcs: 1.15, gap: 18, sw: 205, xs: 0.65 } : { m: 24, top: 26, pcs: 0.95, gcs: 1.18, tcs: 1.18, gap: 20, sw: 160, xs: 0.8 };
    L.party = { ox: t.m - P.x0 * t.pcs, oy: t.top - P.y0 * t.pcs, cs: t.pcs };
    const gx = t.m + pw * t.pcs + t.gap, topH = 46 * t.tcs, gy = t.top + topH + 22;
    const right = W - t.m;
    L.list = { ox: gx, oy: gy, cs: t.gcs, cols: 2, PX: CW + 16, PY: G.list.PY, clip: [-14, -18, (right - gx) / t.gcs + 14, (H - gy) / t.gcs + 18] };
    // top row: SEARCH, ALL, FRIENDS from the grid's left edge, the X at the right edge (local px at tcs)
    const tx = gx / t.tcs, ty = t.top / t.tcs;
    L.top = { ox: 0, oy: 0, cs: t.tcs, custom: { search: [tx, ty, t.sw], tab0: [tx + t.sw + 12, ty - 0.4], tab1: [tx + t.sw + 12 + 100.8, ty - 0.4], close: [right / t.tcs - 95.1 * t.xs, ty - 4, t.xs] } };
    L.status = null; return L;
  };
  const layerAt = (root, q) => { const e = K.h("div", "pu-abs", root); Object.assign(e.style, { width: "1920px", height: "1080px", transformOrigin: "0 0", transform: `translate(${f2(q.ox)}px,${f2(q.oy)}px) scale(${q.cs.toFixed(5)})` }); return e; };

  // ---------- the SPAWN splat wipe (UiScreens.OpenWipe) at the 11-06 menu speed (≈ 0.8 s): from the Select A Mode engine ----------
  let uid = 0;
  function splatD(n, seed) {
    let s = seed; const r = () => ((s = (s * 16807) % 2147483647) / 2147483647); const p = [];
    for (let i = 0; i < n; i++) { const a = (i / n) * Math.PI * 2; let rr = 0.8 + 0.16 * r(); if (i % 2 === 0) rr += 0.16 + 0.14 * r(); p.push([Math.cos(a) * rr, Math.sin(a) * rr]); }
    const m = (a, b) => [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2];
    let d = `M${m(p[n - 1], p[0]).map((v) => v.toFixed(4)).join(" ")}`;
    for (let i = 0; i < n; i++) { const q = p[i], nx = m(q, p[(i + 1) % n]); d += ` Q${q[0].toFixed(4)} ${q[1].toFixed(4)} ${nx[0].toFixed(4)} ${nx[1].toFixed(4)}`; }
    return d + " Z";
  }
  PI.wipe = (parent, W, H, t0, color = "#9be22d", opts = {}) => {
    const NS = "http://www.w3.org/2000/svg", id = "piwipe" + uid++;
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

  // ---------- one INVITE button (rim + face + label + timer line + sheen) ----------
  const buildButton = (parent, c) => {
    const B = G.card;
    const g = node(parent, B.btn[0], B.btn[1], B.btn[2], B.btn[3], { origin: "50% 50%" });
    const svg = K.h("div", "pi-svg", g.e); Object.assign(svg.style, { left: 0, top: 0, width: B.btn[2] + "px", height: B.btn[3] + "px" });
    svg.innerHTML = `<svg viewBox="0 0 ${B.btn[2]} ${B.btn[3]}"><polygon class="rim" points="${pts(B.rim)}" fill="${ST.invite.rim}"/><polygon class="face" points="${pts(B.face[2], B.face[0], B.face[1])}" fill="${ST.invite.face}"/></svg>`;
    const rim = svg.querySelector(".rim"), face = svg.querySelector(".face");
    // E3 sheen: a white band crossing the face once (clipped to the face)
    const clip = K.h("div", "pu-abs", g.e); Object.assign(clip.style, { left: 0, top: 0, width: B.btn[2] + "px", height: B.btn[3] + "px", clipPath: clipPoly(B.face[2], B.face[0], B.face[1]) });
    const sheen = K.h("div", "pi-sheen", clip); const shX = K.val(-80);
    K.onRender(() => { sheen.style.transform = `translateX(${f2(shX.v)}px) skewX(-20deg)`; sheen.style.display = shX.v < -60 || shX.v > 140 ? "none" : ""; });
    // the timer line of a sent invite (QueueConfig.Party.InviteTtl = 60 s, live)
    const line = node(g.e, B.face[0] + 6, B.face[1] + 28.6, 96, 3, { a: 0, origin: "0 50%" }); line.e.style.background = "rgba(255,255,255,.75)"; line.e.style.borderRadius = "2px";
    const label = lg(g.e, "INVITE", 0, B.label[1], ST.invite.size, "#fff", { w: 122.2, center: true, stroke: `4.4px ${ST.invite.stroke}`, origin: "50% 50%" });
    const b = { g, rim, face, label, line, shX, state: "invite", lineV: K.val(1) };
    K.onRender(() => { line.e.style.transform = `scaleX(${b.lineV.v.toFixed(4)})`; });
    b.paint = (st) => { const s = ST[st]; rim.setAttribute("fill", s.rim); face.setAttribute("fill", s.face); label.e.textContent = s.text; label.e.style.fontSize = s.size + "px";
      label.e.style.webkitTextStroke = `4.4px ${s.stroke}`; label.move(0, B.label[1] + (ST.invite.size - s.size) * 0.5); b.state = st; };
    b.sheen = () => { if (!PI.FX.sheen) return; shX.set(-60); shX.to(140, 320, "outQuad"); };
    // the console A glyph on the focused card's button
    b.glyphA = glyph(g.e, "A", -6, 9, 26, { bg: "#56c26a", fg: "#fff" }); b.glyphA.a.set(0);
    return b;
  };

  // ---------- one player card ----------
  const buildCard = (layer, p) => {
    const B = G.card;
    const c = { p, id: p.id, hovered: false, slot: -1 };
    const g = node(layer, 0, 0, CW, CH, { origin: "50% 50%", a: 0 });
    c.g = g; c.X = K.val(0); c.Y = K.val(0); c.rise = K.val(0); c.os = K.val(1); c.hs = K.val(1); c.ps = K.val(1);
    g.sfn = () => c.os.v * c.hs.v * c.ps.v;
    K.onRender(() => { g.e.style.left = f2(c.X.v) + "px"; g.e.style.top = f2(c.Y.v + c.rise.v) + "px"; });
    c.outline = outline(g.e, 0, 0, B.quad);
    c.plate = poly(g.e, 0, 0, B.quad, C.navy, { shadow: "drop-shadow(1px 5px 6px rgba(0,0,0,.3))" });
    c.av = p.empty ? node(g.e, 0, 0, 1, 1, { a: 0 }) : headshot(g.e, p, B.av[0], B.av[1], B.av[2], B.av[3]);
    c.name = lg(g.e, p.name, B.name[0], B.name[1], B.name[2], "#fff");
    c.user = mx(g.e, "@" + p.user, B.user[0], B.user[1], B.user[2], C.grey);
    if (p.where === "match" || p.where === "roblox") { // friends elsewhere: a small status under the name (D12)
      const t = mx(g.e, p.where === "match" ? "IN A MATCH" : "ON ROBLOX · not in this server", B.user[0], B.user[1] + 18, 11, p.where === "match" ? "#ffb02e" : "#9aa0ad"); c.where = t;
    }
    if (p.where === "match") { c.btn = null; } else c.btn = buildButton(g.e, c);
    return c;
  };

  // ---------- the whole screen ----------
  PI.build = (parent, o = {}) => {
    const kind = o.kind || "pc", W = o.W || 1920, H = o.H || 1080, Lb = o.L || null;
    const lay = PI.layout(kind, W, H);
    const ui = { kind, W, H, L: Lb, lay, open: false, tab: PI.FX.firstTab === "all" ? 0 : 1, query: "", members: [], cards: {}, list: [], focused: null, scroll: K.val(0) };
    const root = node(parent, 0, 0, W, H, { a: 0 }); root.e.style.zIndex = 20; ui.root = root;
    // world: your frame's picture (Figma check) or today's lobby behind (the lobby blurs: E1)
    if (PI.FX.world === "figma") { const bg = node(root.e, 0, 0, W, H); const i = K.h("img", "pi-img", bg.e); i.src = "art/frame/background.png"; i.style.objectFit = "cover"; ui.bgPic = bg; }
    if (PI.FX.world === "figmaPicks") { // ★ picks applied 11-17: your Background under the D20 World layer (the lobby blurred, radius 50, #BFBFBF 10 px)
      const bg = node(root.e, 0, 0, W, H); const i = K.h("img", "pi-img", bg.e); i.src = "art/frame/background.png"; i.style.objectFit = "cover";
      const wd = node(root.e, 0, 0, W, H); Object.assign(wd.e.style, { borderRadius: "50px", overflow: "hidden", boxShadow: "inset 0 0 0 10px #bfbfbf" });
      const j = K.h("img", "pi-img", wd.e); j.src = "art/frame/world_blur.png"; j.style.objectFit = "cover"; j.style.position = "absolute"; j.style.zIndex = -1; wd.e.style.zIndex = 0; ui.bgPic = wd; }
    // E2 the square overlay (your Board Clip: ui-resources grid, white, fading in from the bottom-left)
    const ov = node(root.e, 0, 0, W, H); ui.ov = ov; ui.sweep = K.val(1);
    { const k = Math.max(W / 1920, H / 1080), iw = 1920 * k, ih = 1080 * k; const im = K.h("img", "pi-img", ov.e); im.src = "art/frame/overlay.png";
      Object.assign(im.style, { left: f2((W - iw) / 2) + "px", top: f2(H - ih) + "px", width: f2(iw) + "px", height: f2(ih) + "px" }); }
    K.onRender(() => { const p = ui.sweep.v; if (p >= 0.999) { ov.e.style.webkitMaskImage = ""; ov.e.style.maskImage = ""; return; }
      const edge = -30 + 160 * p, m = `linear-gradient(45deg, #000 ${f2(edge - 30)}%, rgba(0,0,0,0) ${f2(edge)}%)`; ov.e.style.webkitMaskImage = m; ov.e.style.maskImage = m; });

    // ----- server status line (your frame; the lobby's live status line, D4) -----
    if (lay.status && PI.FX.status) {
      const sl = layerAt(root.e, lay.status), S2 = G.status;
      const st = node(sl, 0, 0, 1920, 1080); ui.status = st;
      const reg = mx(st.e, PI.COPY.region, S2.region[0], S2.region[1], S2.region[2], "rgba(201,203,207,.55)");
      if (PI.COPY.region !== "Los Angeles") { reg.e.style.left = "auto"; reg.e.style.right = (1920 - 1528) + "px"; } // right edge kept (your frame's 1528)
      const pin = node(st.e, S2.pin[0], S2.pin[1], 15, 21, { a: 0.55 });
      pin.e.innerHTML = `<svg viewBox="0 0 15 21" width="100%" height="100%"><path d="M2.4 19.68H12" stroke="#c9cbcf" stroke-width="1.92" stroke-linecap="round"/><circle cx="7.2" cy="7.2" r="2.3" fill="#c9cbcf"/><path d="M7.2 0.96C3.36 0.96 0.96 3.84 0.96 7.2C0.96 11.52 7.2 17.28 7.2 17.28C7.2 17.28 13.44 11.52 13.44 7.2C13.44 3.84 11.04 0.96 7.2 0.96Z" fill="none" stroke="#c9cbcf" stroke-width="1.92"/></svg>`;
      mx(st.e, "62ms", S2.ping[0], S2.ping[1], S2.ping[2], "rgba(201,203,207,.55)");
      mx(st.e, "60 FPS", S2.fps[0], S2.fps[1], S2.fps[2], "rgba(31,178,74,.75)");
      const ver = mx(st.e, PI.COPY.version, S2.version[0], S2.version[1], S2.version[2], "rgba(201,203,207,.55)");
      if (PI.COPY.version !== "Version 0.41") { ver.e.style.left = "auto"; ver.e.style.right = (1920 - 1840.7) + "px"; }
    }

    // ----- party column -----
    const pl = layerAt(root.e, lay.party); ui.partyLayer = pl;
    const T = G.title;
    ui.title = lg(pl, "YOUR PARTY", T.x, T.y, T.size, "#fff", { shadow: "2px 4px 2px rgba(0,0,0,.5)", origin: "50% 50%" });
    const D = G.dash; ui.dashes = D.segs.map(([a, b2]) => { const n = node(pl, D.x + a, D.y, b2 - a, D.h, { origin: "0 50%" }); n.e.style.background = "rgba(0,5,27,.22)"; return n; });
    // your card (the leader card) + the three slots; a slot fills when a friend joins (E6)
    const Ld = G.leader;
    const lead = { x: Ld.x, y: Ld.y, quad: Ld.quad };
    lead.g = node(pl, Ld.x, Ld.y, 335.6, 127.5, { origin: "50% 50%" }); lead.hs = K.val(1); lead.ps = K.val(1); lead.g.sfn = () => lead.hs.v * lead.ps.v;
    lead.outline = outline(lead.g.e, 0, 0, Ld.quad);
    lead.plate = poly(lead.g.e, 0, 0, Ld.quad, C.navy, { shadow: "drop-shadow(1px 5px 6px rgba(0,0,0,.3))" });
    lead.av = headshot(lead.g.e, PI.ME, Ld.av[0], Ld.av[1], Ld.av[2], Ld.av[3]);
    lead.name = lg(lead.g.e, PI.ME.name, Ld.name[0], Ld.name[1], Ld.name[2], "#fff");
    lead.icon = PI.FX.devices ? deviceIcon(lead.g.e, "pc", Ld.icon[0], Ld.icon[1]) : null;
    lead.user = mx(lead.g.e, "@" + PI.ME.user, Ld.user[0], Ld.user[1], Ld.user[2], C.grey);
    lead.crown = crown(lead.g.e, Ld.av[0] - 6, Ld.av[1] - 12, 34, false);
    ui.lead = lead;
    ui.slots = G.slots.map((S2, j) => {
      const s = { j, x: S2.x, y: S2.y, quad: S2.quad, member: null };
      const xs = S2.quad.map((q) => q[0]), ys = S2.quad.map((q) => q[1]); const w = Math.max(...xs), h = Math.max(...ys);
      s.g = node(pl, S2.x, S2.y, w, h, { origin: "50% 50%" }); s.hs = K.val(1); s.ps = K.val(1); s.g.sfn = () => s.hs.v * s.ps.v;
      s.outline = outline(s.g.e, 0, 0, S2.quad);
      s.plate = poly(s.g.e, 0, 0, S2.quad, C.navy); s.fill = K.val(0.3); // 30 % empty → 100 % filled
      K.onRender(() => { s.plate.e.style.opacity = s.fill.v.toFixed(3); s.plate.e.style.filter = s.fill.v > 0.9 ? "drop-shadow(1px 5px 6px rgba(0,0,0,.3))" : ""; });
      // empty: a faint "+" on hover / focus (M9)
      s.plus = lg(s.g.e, "+", w / 2 - 14, h / 2 - 24, 48, "rgba(255,255,255,.55)", { a: 0, origin: "50% 50%" });
      s.flash = outline(s.g.e, 0, 0, S2.quad, { gap: 1, sw: 4, glow: 10 });
      s.content = node(s.g.e, 0, 0, w, h, { a: 0 });
      s.w = w; s.h = h;
      return s;
    });
    // member options (M11): MAKE LEADER / REMOVE bars slide out beside a member's slot
    const optLayer = layerAt(root.e, lay.party); optLayer.style.zIndex = 5; // above the grid (the bars slide out over it)
    const opt = node(optLayer, 0, 0, 1, 1, { a: 0 }); ui.opt = opt;
    const optBar = (txt, col, fg, y) => { const n = node(opt.e, 0, y, 190, 40, { origin: "0 50%" });
      const sv = K.h("div", "pi-svg", n.e); Object.assign(sv.style, { left: 0, top: 0, width: "190px", height: "40px" });
      sv.innerHTML = `<svg viewBox="0 0 190 40"><polygon points="${pts([[4, 0], [190, 0], [186, 40], [0, 40]])}" fill="${col}"/></svg>`;
      lg(n.e, txt, 0, 9, 23, fg, { w: 190, center: true }); return n; };
    ui.optLead = optBar("MAKE LEADER", "#ffffff", C.tabNavy, 0); ui.optRemove = optBar("REMOVE", C.red, "#fff", 48);

    // ----- top row: SEARCH, ALL / FRIENDS, the X -----
    const tl = layerAt(root.e, lay.top); ui.topLayer = tl;
    const cu = lay.top.custom;
    const Sg = G.search, sw = cu ? cu.search[2] : Sg.w;
    const search = { w: sw };
    search.g = node(tl, cu ? cu.search[0] : Sg.x, cu ? cu.search[1] : Sg.y, sw, Sg.h, { origin: "50% 50%" }); search.hs = K.val(1); search.g.sfn = () => search.hs.v;
    search.outline = outline(search.g.e, 0, 0, searchQuad(sw));
    search.plate = poly(search.g.e, 0, 0, searchQuad(sw), C.dark);
    search.ph = lg(search.g.e, "SEARCH", Sg.label[0], Sg.label[1], Sg.label[2], "#fff", { shadow: "2px 2px 0 rgba(27,11,22,.8)" });
    search.txt = lg(search.g.e, "", Sg.label[0], Sg.label[1], Sg.label[2], "#fff", { shadow: "2px 2px 0 rgba(27,11,22,.8)" });
    search.caret = node(search.g.e, Sg.label[0], 9, 3, 28, { a: 0 }); search.caret.e.style.background = "#fff";
    search.clear = node(search.g.e, sw - 42, 7.6, 30, 30, { a: 0, s: 0, origin: "50% 50%" });
    search.clear.e.innerHTML = `<svg viewBox="0 0 30 30" width="100%" height="100%"><circle cx="15" cy="15" r="14" fill="rgba(255,255,255,.18)"/><path d="M10 10L20 20M20 10L10 20" stroke="#fff" stroke-width="3.4" stroke-linecap="round"/></svg>`;
    ui.search = search;
    // tabs: both dark plates, then one white selector that slides between them (M5)
    ui.tabs = G.tabs.map((Tb, i) => {
      const x = cu ? cu["tab" + i][0] : Tb.x, y = cu ? cu["tab" + i][1] : Tb.y;
      const t = { i, x, y, quad: Tb.quad };
      t.g = node(tl, x, y, Math.max(...Tb.quad.map((q) => q[0])), 44.6, { origin: "50% 50%" }); t.hs = K.val(1); t.ps = K.val(1); t.g.sfn = () => t.hs.v * t.ps.v;
      t.outline = outline(t.g.e, 0, 0, Tb.quad);
      t.plate = poly(t.g.e, 0, 0, Tb.quad, C.dark);
      return t;
    });
    // the white selector: interpolates between the two tab quads (with your ALL tab's shadow)
    const selV = (ui.selV = K.val(ui.tab));
    const sel = node(tl, 0, 0, 1920, 1080); sel.e.style.pointerEvents = "none";
    sel.e.innerHTML = `<svg viewBox="0 0 1920 1080" width="1920" height="1080" style="position:absolute;left:0;top:0;overflow:visible"><polygon fill="#ffffff" style="filter:drop-shadow(-2px 4px 3px rgba(0,0,0,.35))"/></svg>`;
    const selPg = sel.e.querySelector("polygon"); ui.sel = sel;
    ui.tabs.forEach((t, i) => { const Tb = G.tabs[i];
      t.label = lg(tl, Tb.text, t.x + Tb.label[0], t.y + Tb.label[1], Tb.label[2], "#fff", { origin: "50% 50%" }); });
    K.onRender(() => {
      const v = selV.v, A0 = ui.tabs[0], A1 = ui.tabs[1], q0 = A0.quad, q1 = A1.quad;
      const s0 = A0.hs.v * A0.ps.v, s1 = A1.hs.v * A1.ps.v, sc = s0 + (s1 - s0) * v;
      const P2 = q0.map((p, k) => { const a = [A0.x + p[0], A0.y + p[1]], b2 = [A1.x + q1[k][0], A1.y + q1[k][1]]; return [a[0] + (b2[0] - a[0]) * v, a[1] + (b2[1] - a[1]) * v]; });
      const cx = P2.reduce((s, p) => s + p[0], 0) / 4, cy = P2.reduce((s, p) => s + p[1], 0) / 4;
      selPg.setAttribute("points", P2.map((p) => `${f2(cx + (p[0] - cx) * sc)},${f2(cy + (p[1] - cy) * sc)}`).join(" "));
      ui.tabs.forEach((t, i) => { const on = i === 0 ? 1 - v : v; t.label.e.style.color = K.mix("#ffffff", C.tabNavy, K.clamp(on * 1.25 - 0.1));
        t.label.e.style.textShadow = on > 0.5 ? "" : "2px 2px 0 rgba(27,11,22,.8)"; t.label.s.set(t.hs.v * t.ps.v); });
    });
    // the X (your Close Button: rim, face, Luckiest Guy X, -1.4°)
    const Cl = G.close, xs = cu ? cu.close[2] : 1;
    const close = { };
    close.g = node(tl, cu ? cu.close[0] : Cl.x, cu ? cu.close[1] : Cl.y, 95.1, 86.68, { origin: cu ? "0 0" : "50% 50%" }); close.hs = K.val(1); close.ps = K.val(1); close.os = K.val(1);
    close.g.sfn = () => xs * close.hs.v * close.ps.v * close.os.v;
    close.outline = outline(close.g.e, 0, 0, Cl.rim);
    close.rim = poly(close.g.e, 0, 0, Cl.rim, "#f21b52");
    close.face = poly(close.g.e, Cl.face[0], Cl.face[1], Cl.face[2], "#c21143");
    close.X = lg(close.g.e, "X", Cl.X[0], Cl.X[1], Cl.X[2], "#fff", { r: -1.4, shadow: "0 1.57px 0 rgba(90,6,32,.4)" });
    ui.close = close;
    // console glyphs (D13): LB / RB beside the tabs, Y on SEARCH, B on the X
    if (PI.FX.glyphs) {
      const T0 = ui.tabs[0], T1 = ui.tabs[1];
      ui.gLB = glyph(tl, "LB", T0.x + 4, T0.y - 36, 28, { w: 1.45, bg: "#f2f2f2" });
      ui.gRB = glyph(tl, "RB", T1.x + 146, T1.y - 36, 28, { w: 1.45, bg: "#f2f2f2" });
      ui.gY = glyph(search.g.e, "Y", sw - 42, 7, 32, { bg: "#e8b818", fg: "#fff" });
      ui.gB = glyph(close.g.e, "B", -10, 64, 32, { bg: "#e04848", fg: "#fff" });
    }

    // ----- the grid (list layer: a clip, then the scrolled content) -----
    const LL = lay.list;
    const ll = K.h("div", "pu-abs", root.e); Object.assign(ll.style, { width: "1920px", height: "1080px", transformOrigin: "0 0", transform: `translate(${f2(LL.ox)}px,${f2(LL.oy)}px) scale(${LL.cs.toFixed(5)})` });
    const clipEl = K.h("div", "pi-clip", ll); K.box(clipEl, LL.clip[0], LL.clip[1], LL.clip[2], LL.clip[3]);
    const inner = K.h("div", "pu-abs", clipEl); Object.assign(inner.style, { left: -LL.clip[0] + "px", top: -LL.clip[1] + "px", width: "1px", height: "1px" });
    K.onRender(() => { inner.style.transform = `translateY(${f2(-ui.scroll.v * LL.PY)}px)`; });
    ui.listLayer = ll; ui.inner = inner;
    PI.PLAYERS.forEach((p) => { ui.cards[p.id] = buildCard(inner, p); });
    const slotXY = (i) => [(i % LL.cols) * LL.PX, Math.floor(i / LL.cols) * LL.PY];
    ui.slotXY = slotXY;
    const visibleRows = Math.floor((LL.clip[3] + LL.clip[1]) / LL.PY + 0.25);
    ui.maxScroll = () => Math.max(0, Math.ceil(ui.list.length / LL.cols) - visibleRows);
    const current = () => PI.listFor(ui.tab, ui.members.map((m) => m.id).concat(ui.removed || [])).filter((p) => !ui.query || (p.name + " " + p.user).toLowerCase().includes(ui.query.toLowerCase()));
    const placeNow = (list) => { Object.values(ui.cards).forEach((c) => { c.g.a.set(0); c.slot = -1; }); list.forEach((p, i) => { const c = ui.cards[p.id]; const [x, y] = slotXY(i); c.X.set(x); c.Y.set(y); c.g.a.set(1); c.slot = i; }); ui.list = list.map((p) => ui.cards[p.id]); };
    placeNow(current());

    // ---------- M1 open: at the wipe's reveal (the ScreenGui is already up under the ink at cover) ----------
    const groups = () => [ui.title, ...ui.dashes, lead.g, ...ui.slots.map((s) => s.g), search.g, ...ui.tabs.map((t) => t.g), ...ui.tabs.map((t) => t.label), sel, close.g];
    ui.present = (t) => K.at(t, () => { root.a.set(1); ui.open = true; ui.sweep.set(PI.FX.sweep ? 0 : 1); groups().forEach((n) => n.a.set(0)); ui.list.forEach((c) => c.g.a.set(0)); });
    ui.reveal = (t, o2 = {}) => K.at(t, () => {
      if (PI.FX.sweep) { ui.sweep.set(0); ui.sweep.to(1, 360, "outCubic"); }                       // E2 0.36 s Cubic Out
      ui.title.dy.set(-14); ui.title.a.to(1, 150, "outQuad", 50); ui.title.dy.to(0, 150, "outCubic", 50); // title drops in
      ui.dashes.forEach((d, k) => { d.sx.set(0); d.a.set(1); d.sx.to(1, 100, "outQuad", 90 + 18 * k); });  // dashes draw left → right
      lead.g.dx.set(-40); lead.g.a.to(1, 120, "outQuad", 80); lead.g.dx.to(0, 240, "outCubic", 80);         // your card slides in
      lead.av.s.set(0.85); lead.av.s.to(1, 220, backOut, 180);
      ui.slots.forEach((s, j) => { s.g.dy.set(16); s.g.a.to(1, 160, "outQuad", 150 + 50 * j); s.g.dy.to(0, 220, "outCubic", 150 + 50 * j); });
      search.g.dy.set(-16); search.g.a.to(1, 140, "outQuad", 60); search.g.dy.to(0, 200, "outCubic", 60);  // top row
      [...ui.tabs.map((t) => t.g), ...ui.tabs.map((t) => t.label), sel].forEach((n) => { n.a.to(1, 120, "outQuad", 100); });
      ui.tabs.forEach((tb, i) => { tb.hs.set(0.8); tb.hs.to(1, 200, backOut, 100 + 40 * i); });
      close.os.set(0.6); close.g.a.to(1, 120, "outQuad", 120); close.os.to(1, 180, backOut, 120);
      ui.list.forEach((c) => { const row = Math.floor(c.slot / LL.cols) - Math.round(ui.scroll.v), col = c.slot % LL.cols; const d = 140 + 45 * Math.max(0, row) + 30 * col;
        c.g.a.set(0); c.rise.set(30); c.g.a.to(1, 140, "outQuad", d); c.rise.to(0, 240, "outCubic", d);
        c.av.s.set(0.85); c.av.s.to(1, 200, backOut, d + 80);
        if (c.btn) { c.btn.g.dx.set(18); c.btn.g.dx.to(0, 200, "outCubic", d + 100); } });
      if (o2.focus) ui.focus(K.t + 0.5, o2.focus);
    });
    ui.openWipe = (t, o2 = {}) => { const w = PI.wipe(parent, W, H, t, o2.color); ui.present(w.coverAt); if (Lb) Lb.dim(w.coverAt, true, 1); ui.reveal(w.revealAt + 0.05, o2); return w; };
    ui.openNow = (o2 = {}) => { root.a.set(1); ui.open = true; ui.sweep.set(1); if (Lb) { Lb.hud.a.set(0); if (PU.FX.blur) Lb.blur.set((PU.FX.blurPx || 8) * (H / 1080)); } if (o2.focus) ui.focus(0, o2.focus, 0); };

    // ---------- M2 card hover / pad focus: lift 4 px + grow 3 % + your white outline; M3 INVITE hover ----------
    ui.hoverCard = (t, id, on = true) => K.at(t, () => { const c = ui.cards[id]; if (!c || c.hovered === on) return; c.hovered = on;
      c.hs.to(on ? 1.03 : 1, on ? 120 : 100, "outQuad"); c.g.dy.to(on ? -4 : 0, on ? 120 : 100, "outQuad");
      c.outline.a.to(on ? 1 : 0, on ? 100 : 90, "outQuad"); c.outline.s.set(on ? 0.96 : 1); if (on) c.outline.s.to(1, 160, backOut);
      c.av.s.to(on ? 1.06 : 1, 140, "outQuad"); });
    ui.hoverInvite = (t, id, on = true) => K.at(t, () => { const c = ui.cards[id]; if (!c || !c.btn) return; const b = c.btn;
      b.g.s.to(on ? 1.06 : 1, 100, "outQuad"); b.label.dy.to(on ? -2 : 0, 100, "outQuad"); if (on && b.state === "invite") b.sheen(); });
    const press = (v) => { v.to(0.92, 60, "outQuad"); v.to(1.06, 100, "outQuad", 60); v.to(1, 100, "outQuad", 160); };
    ui.press = press;
    // M4 INVITE press → SENT (E4: the label flips, a lime flash on the rim, the 60 s line starts draining)
    ui.invite = (t, id) => K.at(t, () => { const c = ui.cards[id]; if (!c || !c.btn) return; const b = c.btn; press(b.g.s);
      K.after(90, () => { b.label.sy.to(0, 80, "inQuad"); K.after(80, () => { b.paint("sent"); b.label.sy.to(1, 140, backOut); b.line.a.to(1, 120, "linear"); b.lineV.set(1); b.lineV.to(0, 60000, "linear"); }); }); });
    // the friend answers: accept → E6 (fly into your party), decline → E5 (shake + red 1.4 s), no answer after 60 s → grey 1.4 s
    ui.answer = (t, id, how) => K.at(t, () => { const c = ui.cards[id]; if (!c || !c.btn) return; const b = c.btn;
      if (how === "accept") { ui.join(K.t, id); return; }
      b.lineV.set(b.lineV.v); b.line.a.to(0, 100, "linear");
      b.label.sy.to(0, 70, "inQuad"); K.after(70, () => { b.paint(how === "decline" ? "declined" : "noanswer"); b.label.sy.to(1, 140, backOut); });
      if (how === "decline") b.g.dx.play((p) => Math.sin(p * Math.PI * 6) * 5 * (1 - p), 240);
      K.after(1400, () => { b.label.sy.to(0, 70, "inQuad"); K.after(70, () => { b.paint("invite"); b.label.sy.to(1, 140, backOut); }); }); });
    // E6 join: the button says JOINED!, the avatar flies into the next free slot, the slot fills, the grid closes the gap
    ui.join = (t, id) => K.at(t, () => {
      const c = ui.cards[id]; const s = ui.slots.find((q) => !q.member); if (!c || !s) return;
      const b = c.btn; if (b) { b.line.a.to(0, 80, "linear"); b.label.sy.to(0, 70, "inQuad"); K.after(70, () => { b.paint("joining"); b.label.sy.to(1, 140, backOut); }); }
      s.member = c.p; ui.members.push(c.p);
      // the flying avatar (root-level, canvas px): from the card's avatar to the slot's avatar box
      const a0 = c.av.e.getBoundingClientRect(), st = K.stage.getBoundingClientRect(), z = K.zoom || 1;
      const fx = (a0.left - st.left) / z, fy = (a0.top - st.top) / z, fw = a0.width / z, fh = a0.height / z;
      const P2 = lay.party, tx = P2.ox + (s.x + 9.8) * P2.cs, ty = P2.oy + (s.y + Math.max(8, s.h / 2 - 43)) * P2.cs, tw = 78.7 * 0.92 * P2.cs, th = 86.4 * 0.92 * P2.cs;
      const fl = headshot(parent, c.p, 0, 0, fw, fh); fl.e.style.zIndex = 40; fl.e.style.transformOrigin = "0 0";
      const pv = K.val(0); pv.to(1, 340, "inOutCubic", 260);
      K.onRender(() => { const p = pv.v, arc = Math.sin(p * Math.PI) * -60; fl.e.style.left = f2(fx + (tx - fx) * p) + "px"; fl.e.style.top = f2(fy + (ty - fy) * p + arc) + "px"; fl.e.style.transform = `scale(${(1 + (tw / fw - 1) * p).toFixed(4)})`; });
      K.after(600, () => { fl.a.set(0); fillSlot(s, c.p, true); ui.updateFull(K.t + 0.08); });
      // the card leaves its place (0.16 s) and the grid closes the gap (0.22 s Cubic Out, 25 ms apart)
      K.after(380, () => { c.os.to(0.8, 160, "inQuad"); c.g.a.to(0, 160, "inQuad"); K.after(170, () => ui.reflow(K.t)); });
      if (PI.FX.crown && ui.members.length === 1) { lead.crown.a.to(1, 80, "linear", 640); lead.crown.s.to(1, 250, "outBack", 640); }
    });
    const fillSlot = (s, p, anim) => {
      s.content.e.innerHTML = ""; const h = s.h, avH = 86.4 * 0.92, avY = Math.max(8, h / 2 - 43);
      const av = headshot(s.content.e, p, 9.8, avY, 78.7 * 0.92, avH);
      const nm = lg(s.content.e, p.name, 98.6, h / 2 - 32, 33.41, "#fff");
      const ic = PI.FX.devices ? deviceIcon(s.content.e, p.dev, 98.6 + nameW(p.name, 33.41) + 10, h / 2 - 35) : null;
      const us = mx(s.content.e, "@" + p.user, 98.6, h / 2 - 3, 15.56, C.grey);
      const cr = crown(s.content.e, 3.8, avY - 12, 34, false);
      s.parts = { av, nm, ic, us, cr };
      if (!anim) { s.content.a.set(1); s.fill.set(1); return; }
      s.content.a.set(1); s.fill.to(1, 180, "outQuad");
      s.flash.a.set(1); s.flash.s.set(1); s.flash.a.to(0, 250, "inQuad", 60); s.flash.s.to(1.06, 250, "outQuad");
      av.s.set(0.85); av.s.to(1, 220, backOut); nm.s.set(1.15); nm.a.set(0); nm.a.to(1, 100, "linear", 60); nm.s.to(1, 160, "outQuad", 60);
      us.a.set(0); us.a.to(1, 140, "linear", 120); if (ic) { ic.a.set(0); ic.a.to(1, 140, "linear", 140); }
    };
    let measureCtx = null;
    const nameW = (txt, size) => { measureCtx = measureCtx || document.createElement("canvas").getContext("2d"); measureCtx.font = `${size}px LuckiestGuy`; return measureCtx.measureText(txt).width; };
    ui.fillSlotNow = (j, id) => { const s = ui.slots[j], p = PI.PLAYERS.find((q) => q.id === id) || id; s.member = p; ui.members.push(p); fillSlot(s, p, false); if (PI.FX.crown) { lead.crown.a.set(1); lead.crown.s.set(1); } placeNow(current()); };
    // reflow after a join / remove / search: cards move to their new places, leavers fade, newcomers fade in
    ui.reflow = (t, o2 = {}) => K.at(t, () => {
      const list = current(); const ids = new Set(list.map((p) => p.id));
      ui.list.forEach((c) => { if (!ids.has(c.id)) { c.os.to(0.9, 120, "inQuad"); c.g.a.to(0, 120, "inQuad"); c.slot = -1; } });
      list.forEach((p, i) => { const c = ui.cards[p.id]; const [x, y] = slotXY(i); const was = c.slot >= 0 && c.g.a.b > 0.5;
        if (was) { c.X.to(x, 220, "outCubic", 25 * Math.min(i, 8)); c.Y.to(y, 220, "outCubic", 25 * Math.min(i, 8)); }
        else { c.X.set(x); c.Y.set(y); c.os.set(0.9); c.g.a.set(0); c.g.a.to(1, 140, "outQuad", 60 + 20 * Math.min(i, 8)); c.os.to(1, 180, "outCubic", 60 + 20 * Math.min(i, 8)); }
        c.slot = i; });
      ui.list = list.map((p) => ui.cards[p.id]);
      if (ui.scroll.b > ui.maxScroll()) ui.scroll.to(ui.maxScroll(), 200, "outQuad");
    });

    // ---------- M5 tabs: the white plate slides (0.18 s Cubic Out), labels swap colour, the grid swaps (content first) ----------
    ui.hoverTab = (t, i, on = true) => K.at(t, () => { const tb = ui.tabs[i]; tb.hs.to(on ? 1.05 : 1, 100, "outQuad"); tb.outline.a.to(on && i !== ui.tab ? 1 : 0, 100, "outQuad"); });
    ui.tabTo = (t, i) => K.at(t, () => { if (ui.tab === i) return; ui.tab = i; press(ui.tabs[i].ps); ui.tabs[i].outline.a.to(0, 80, "linear");
      selV.to(i, 180, "outCubic");
      ui.list.forEach((c) => { c.g.a.to(0, 100, "inQuad"); c.slot = -1; if (c.hovered) { c.hovered = false; c.hs.set(1); c.g.dy.set(0); c.outline.a.set(0); } });
      ui.scroll.to(0, 160, "outQuad");
      K.after(110, () => { const list = current(); list.forEach((p, k) => { const c = ui.cards[p.id]; const [x, y] = slotXY(k); c.X.set(x); c.Y.set(y); c.slot = k;
        const d = 25 * Math.min(k, 9); c.g.a.set(0); c.rise.set(18); c.os.set(1); c.g.a.to(1, 120, "outQuad", d); c.rise.to(0, 180, "outCubic", d); c.av.s.set(0.9); c.av.s.to(1, 180, backOut, d + 60); });
        ui.list = list.map((p) => ui.cards[p.id]); }); });

    // ---------- M6 search: focus (white outline, caret), typing filters as you type, ✕ clears ----------
    ui.hoverSearch = (t, on = true) => K.at(t, () => { search.hs.to(on ? 1.02 : 1, 100, "outQuad"); if (!ui.searching) search.outline.a.to(on ? 1 : 0, 100, "outQuad"); });
    ui.searchFocus = (t) => K.at(t, () => { ui.searching = true; search.outline.a.to(1, 100, "outQuad"); search.ph.a.to(ui.query ? 0 : 0.4, 120, "linear"); search.caret.a.set(1); });
    let blinkT = 0; K.onRender((tt) => { if (!ui.searching) { search.caret.e.style.visibility = "hidden"; return; } search.caret.e.style.visibility = Math.floor((tt - blinkT) / 0.5) % 2 === 0 ? "visible" : "hidden"; });
    const setQuery = (q) => { ui.query = q; search.txt.e.textContent = q; search.ph.a.to(q ? 0 : (ui.searching ? 0.4 : 1), 80, "linear");
      const w = q ? nameW(q, Sg.label[2]) : 0; search.caret.move(Sg.label[0] + w + 3, 9);
      if (q) { search.clear.a.to(1, 100, "linear"); search.clear.s.to(1, 200, backOut); } else { search.clear.a.to(0, 100, "linear"); search.clear.s.to(0, 120, "inQuad"); } };
    ui.type = (t, str, ms = 110) => { [...str].forEach((ch, k) => K.at(t + k * ms / 1000, () => { blinkT = K.t; setQuery(ui.query + ch); ui.reflow(K.t); })); return t + str.length * ms / 1000; };
    ui.searchClear = (t) => K.at(t, () => { press(search.clear.s); setQuery(""); ui.reflow(K.t + 0.05); });
    ui.searchBlur = (t) => K.at(t, () => { ui.searching = false; search.outline.a.to(0, 100, "outQuad"); search.ph.a.to(ui.query ? 0 : 1, 100, "linear"); });

    // ---------- M7 scroll: one card row per wheel tick (0.18 s Quad Out), a drag follows the finger ----------
    ui.scrollBy = (t, rows, ms = 180) => K.at(t, () => { const to = K.clamp(Math.round(ui.scroll.b) + rows, 0, ui.maxScroll()); ui.scroll.to(to, ms, "outQuad"); });
    ui.scrollTo = (t, row, ms = 180, ease = "outQuad") => K.at(t, () => ui.scroll.to(K.clamp(row, 0, ui.maxScroll()), ms, ease));

    // ---------- M8 the X: hover grows 8 % + outline; press squashes, then M10 close ----------
    ui.hoverClose = (t, on = true) => K.at(t, () => { close.hs.to(on ? 1.08 : 1, 100, "outQuad"); close.outline.a.to(on ? 1 : 0, 100, "outQuad"); close.rim.pg.setAttribute("fill", on ? "#ff4f7a" : "#f21b52"); });

    // ---------- M9 party slots: empty → a "+" (click = FRIENDS + search); a member → outline, click = options (M11) ----------
    ui.hoverSlot = (t, j, on = true) => K.at(t, () => { const s = j < 0 ? lead : ui.slots[j]; s.hs.to(on ? 1.03 : 1, 100, "outQuad"); s.outline.a.to(on ? 1 : 0, 100, "outQuad");
      if (j >= 0 && !s.member) { s.plus.a.to(on ? 1 : 0, 100, "linear"); s.plus.s.set(on ? 0.7 : 1); if (on) s.plus.s.to(1, 200, backOut); s.fill.to(on ? 0.42 : 0.3, 100, "linear"); } });
    ui.pressSlot = (t, j) => K.at(t, () => press((j < 0 ? lead : ui.slots[j]).ps));
    ui.options = (t, j, on = true) => K.at(t, () => {
      if (!on) { ui.optLead.dx.to(-30, 120, "inQuad"); ui.optRemove.dx.to(-30, 120, "inQuad", 30); opt.a.to(0, 120, "inQuad", 30); ui.optFor = null; return; }
      const s = ui.slots[j]; ui.optFor = j; opt.move(s.x + s.w + 12, s.y + s.h / 2 - 44); opt.a.set(1);
      [ui.optLead, ui.optRemove].forEach((b, k) => { b.dx.set(-30); b.a.set(0); b.a.to(1, 100, "linear", 40 * k); b.dx.to(0, 200, "outCubic", 40 * k); });
    });
    ui.hoverOpt = (t, which, on = true) => K.at(t, () => { const b = which === "remove" ? ui.optRemove : ui.optLead; b.s.to(on ? 1.05 : 1, 100, "outQuad"); });
    ui.removeMember = (t, j) => K.at(t, () => { const s = ui.slots[j]; if (!s.member) return; press(ui.optRemove.s); ui.options(K.t + 0.12, j, false);
      const p = s.member; s.member = null; ui.members = ui.members.filter((m) => m.id !== p.id);
      K.after(140, () => { s.content.a.to(0, 160, "inQuad"); s.fill.to(0.3, 180, "outQuad"); ui.reflow(K.t + 0.1); if (ui.members.length === 0) { lead.crown.s.to(0, 150, "inQuad"); lead.crown.a.to(0, 150, "linear"); } });
      const c = ui.cards[p.id]; if (c && c.btn) { c.btn.paint("invite"); c.os.set(1); c.btn.line.a.set(0); }
      ui.updateFull(K.t + 0.3); });
    // E7 a full party (you + 3): every INVITE pops away (0.16 s Quad In, 15 ms apart); a free slot brings them back (0.24 s Back Out)
    ui.full = false;
    ui.updateFull = (t) => K.at(t, () => { const full = ui.members.length >= 3; if (full === ui.full) return; ui.full = full;
      const vis = ui.list.filter((c) => c.btn && c.g.a.b > 0.5);
      vis.forEach((c, k) => { const b = c.btn; if (full) { b.g.s.to(0, 160, "inQuad", 1 + 15 * k); b.g.a.to(0, 160, "linear", 1 + 15 * k); } else { b.g.a.set(0); b.g.s.set(0.6); b.g.a.to(1, 100, "linear", 1 + 15 * k); b.g.s.to(1, 240, backOut, 1 + 15 * k); } });
      Object.values(ui.cards).forEach((c) => { if (c.btn && !vis.includes(c)) { c.btn.g.a.set(full ? 0 : 1); c.btn.g.s.set(full ? 0 : 1); } }); });
    // MAKE LEADER: the crown hops from your card to the member's (a 0.30 s arc, Cubic In-Out), then pops (0.25 s Back Out)
    ui.makeLeader = (t, j) => K.at(t, () => { const s = ui.slots[j]; if (!s.member || !s.parts) return; press(ui.optLead.s); ui.options(K.t + 0.12, j, false);
      const st = K.stage.getBoundingClientRect(), z = K.zoom || 1, r0 = lead.crown.e.getBoundingClientRect(), r1 = s.parts.cr.e.getBoundingClientRect();
      const c0 = [(r0.left - st.left) / z, (r0.top - st.top) / z], c1 = [(r1.left - st.left) / z + (r1.width ? 0 : -17 * lay.party.cs), (r1.top - st.top) / z + (r1.height ? 0 : -11 * lay.party.cs)];
      const w = 34 * lay.party.cs, fl = crown(parent, 0, 0, w, true); fl.e.style.zIndex = 41; const pv = K.val(0); pv.to(1, 300, "inOutCubic", 60);
      lead.crown.a.set(0);
      K.onRender(() => { const p = pv.v; fl.e.style.left = f2(c0[0] + (c1[0] - c0[0]) * p) + "px"; fl.e.style.top = f2(c0[1] + (c1[1] - c0[1]) * p - Math.sin(p * Math.PI) * 70) + "px"; });
      K.after(370, () => { fl.a.set(0); s.parts.cr.a.set(1); s.parts.cr.s.set(0.6); s.parts.cr.s.to(1, 250, "outBack"); });
      ui.leaderSlot = j; });

    // ---------- M10 close (X, Backspace, pad B): no wipe on the way out (your 10-13 rule) ----------
    ui.close = (t, via = "key") => K.at(t, () => { if (!ui.open) return; ui.open = false;
      if (via === "x") press(close.ps);
      if (ui.focused) { ui.focus(K.t, null); }
      const vis = ui.list.filter((c) => c.g.a.b > 0.5);
      vis.slice().reverse().forEach((c, k) => { c.rise.to(24, 140, "inQuad", 30 + 12 * k); c.g.a.to(0, 140, "inQuad", 30 + 12 * k); });
      [lead.g, ...ui.slots.map((s) => s.g)].forEach((n, k) => { n.dx.to(-30, 160, "inQuad", 40 + 30 * k); n.a.to(0, 160, "inQuad", 40 + 30 * k); });
      [ui.title, ...ui.dashes, search.g, sel, ...ui.tabs.map((x) => x.g), ...ui.tabs.map((x) => x.label), close.g, opt].forEach((n) => n.a.to(0, 140, "inQuad", 40));
      ui.ov.a.to(0, 180, "inQuad", 120);
      if (Lb) Lb.dim(K.t + 0.18, false, 150);
      K.after(380, () => { root.a.set(0); ui.ov.a.set(1); });
    });

    // ---------- M12 pad focus: no extra ring; the focused thing wears its hover look (+ the A glyph on a card's INVITE) ----------
    ui.focus = (t, target, ms = 120) => K.at(t, () => {
      const prev = ui.focused;
      const off = (f) => { if (!f) return; if (f.card) { ui.hoverCard(K.t, f.card, false); ui.hoverInvite(K.t, f.card, false); const c = ui.cards[f.card]; if (c && c.btn) c.btn.glyphA.a.to(0, 80, "linear"); }
        if (f.tab != null) ui.hoverTab(K.t, f.tab, false); if (f.search) ui.hoverSearch(K.t, false); if (f.x) ui.hoverClose(K.t, false); if (f.slot != null) ui.hoverSlot(K.t, f.slot, false); };
      const same = prev && target && JSON.stringify(prev) === JSON.stringify(target); if (same) return;
      off(prev);
      if (target) { if (target.card) { ui.hoverCard(K.t, target.card, true); ui.hoverInvite(K.t, target.card, true); const c = ui.cards[target.card]; if (PI.FX.glyphs && c && c.btn) { c.btn.glyphA.a.to(1, 100, "linear"); c.btn.glyphA.s.set(0.6); c.btn.glyphA.s.to(1, 180, backOut); } }
        if (target.tab != null) ui.hoverTab(K.t, target.tab, true); if (target.search) ui.hoverSearch(K.t, true); if (target.x) ui.hoverClose(K.t, true); if (target.slot != null) ui.hoverSlot(K.t, target.slot, true); }
      ui.focused = target;
    });

    // lookups for demos (stage px)
    ui.cardAt = (id) => () => K.centre(ui.cards[id].plate.e);
    ui.inviteAt = (id) => () => K.centre(ui.cards[id].btn.g.e);
    ui.tabAt = (i) => () => K.centre(ui.tabs[i].plate.e);
    ui.searchAt = () => K.centre(search.plate.e);
    ui.clearAt = () => K.centre(search.clear.e);
    ui.closeAt = () => K.centre(close.rim.e);
    ui.slotAt = (j) => () => K.centre((j < 0 ? lead : ui.slots[j]).plate.e);
    ui.optAt = (which) => () => K.centre((which === "remove" ? ui.optRemove : ui.optLead).e);
    ui.idOf = (name) => (PI.PLAYERS.find((p) => p.name === name) || {}).id;
    return ui;
  };

  // ---------- a whole scene: device frame (touch / ultrawide), today's lobby (PLAY + the party row), the screen (closed) ----------
  PI.scene = (stage, kind, o = {}) => {
    let parent = stage, W = 1920, H = 1080, dev = null;
    if (kind === "phone" || kind === "tablet" || kind === "ultrawide") { dev = PU.device(stage, kind, o.label); parent = dev.el; W = dev.W; H = dev.H; }
    let L = null;
    if (PI.FX.world === "lobby") L = PU.lobby(parent, { kind: kind === "tv" ? "tv" : kind === "ultrawide" ? "pc" : kind, W, H, party: o.party || [{ ...PI.ME }] });
    const ui = PI.build(parent, { kind: kind === "ultrawide" ? "pc" : kind, W, H, L });
    return { L, ui, dev, W, H, parent };
  };
})();
