// Pick A Map preview (roblox-ui-motion-plan, 2026-11-17). PM.build(parent, opts) draws the user's Figma frame
// "Pick A Map" (Splatoon UI › InkShot, GROUP 2198:574) from the exported art (art/) + Roblox's own fonts, at the Figma
// board coordinates, and exposes every motion of PLAN.md §5 (M1–M14) as a call a demo schedules with K.at.
// The numbers here are the plan's numbers. Effects sit behind switches named after their Roblox switches (PLAN §5a).
(() => {
  const PM = (window.PM = {});
  PM.INK = { on: false };     // D9 ★: no ink effects (the user's 11-17 "remove the ink splats" on Weapons); InkFx in Roblox
  PM.SHINE = { on: true };    // D18 ★: the Legendary card shine on the selected card (UI.CardShine)
  PM.HINTS = { on: true };    // D16 ★: pad glyph hints under the cards on a gamepad

  // ---------- board geometry (Figma 2198:574, px relative to the 1920 x 1080 group) ----------
  const SLOT = [302, 742.9, 1183.8];                     // each card plate's left edge
  const REST = { top: 398.5, w: 400.3, h: 279.4 };        // NonSelected plate (navy)
  const SEL = { top: 365, w: 434.9, h: 305.3 };           // Selected plate (white outline, slanted, x1.09)
  const IM = 40;                                          // export margin round each card picture
  const RB = REST.top + REST.h;                           // rest plate bottom 677.9
  // the plate morph rest -> selected: scale about the plate's bottom-left, then up by 7.6 (= the drawn selected box)
  const PL = { sx: SEL.w / REST.w, sy: SEL.h / REST.h, dy: (SEL.top + SEL.h) - RB };
  // the card's content (name, tags, voters) follows with one uniform scale about the same corner (name lands on Figma's)
  const CT = { s: 38.62 / 35.6, dy: -3.6 };
  const NAME = { size: 39.15, x: 26, y: 627 - REST.top };  // Luckiest Guy 39.15 = Figma (11-17: the user switched the font from Fredoka; same font file in Roblox, x1.0)
  const NAME_FIGMA_X = [26, 22.1, 26];                    // the user's own name offsets in Figma (card 2 sits 4 px further left)
  const UL = [[651.84, 353.72], [1273.92, 349.88], [1271.04, 355.64], [661.44, 371.96]];   // the Underline wedge
  const ULX = [651.84, 1273.92], ULC = (651.84 + 1273.92) / 2;
  const XP = [[1650.24, 39.36], [1913.28, 35.04], [1913.28, 53.28], [1650.24, 53.28]];        // LEVEL's XP track
  // the Figma's voter splats (centres, rest-plate coordinates); card 3 converted back from its selected look
  const FIG_VOTERS = [[[50.5, 104, 0], [168.45, 95.95, 3], [224.3, 46.8, -6]], [[71.6, 136, 0], [189.55, 127.95, 3], [245.4, 78.8, -6]], [[114.0, 107.2, 0], [222.8, 99.8, 3], [274.2, 54.5, -6]]];
  // spots for live ballots (rest-plate coords, upper two-thirds of the card, clear of the mode tag and the name)
  const SPOTS = [[168, 96], [62, 116], [246, 58], [312, 120], [120, 172], [228, 158], [344, 54], [40, 186], [150, 42], [300, 188], [92, 64], [262, 110], [186, 206], [356, 160]];

  // ---------- small helpers ----------
  const h = K.h, box = K.box;
  const img = (parent, src, x, y, w, hh, cls = "pm-img") => { const e = h("img", cls, parent); e.src = "art/" + src; box(e, x, y, w, hh); return e; };
  // text placed by its INK top-left (what Figma's render shows), size in CSS px; metrics measured from the Roblox fonts
  const FM = { fred: { base: 0.8675, cap: 0.745, left: 0.03 }, lg: { base: 0.7025, cap: 0.71, left: 0.025 }, mont: { base: 0.8575, cap: 0.75, left: 0.01 } };
  function text(parent, s, inkX, inkY, size, kind = "fred", cls = "") {
    const m = FM[kind], e = h("div", "pm-txt " + (kind === "lg" ? "pm-lg " : kind === "mont" ? "pm-mont " : "") + cls, parent);
    e.textContent = s; e.style.fontSize = size + "px";
    e.style.left = inkX - m.left * size + "px"; e.style.top = inkY - (m.base - m.cap) * size + "px";
    return e;
  }
  const svgNS = "http://www.w3.org/2000/svg";
  const sv = (tag, parent, attrs = {}) => { const e = document.createElementNS(svgNS, tag); for (const k in attrs) e.setAttribute(k, attrs[k]); parent.appendChild(e); return e; };
  const pts = (P, ox = 0, oy = 0) => P.map((p) => `${(p[0] - ox).toFixed(2)},${(p[1] - oy).toFixed(2)}`).join(" ");
  let uid = 0;

  // stand-in voter headshots (the game draws each voter's Roblox AvatarHeadShot); same faces every recording
  const SKIN = ["#f5cd30", "#f2c8a0", "#e0a87a", "#a86b45", "#7a4a2e", "#ffe0b8", "#d9a066"];
  const BACK = ["#3b6fd8", "#6a3ad8", "#1aa38a", "#d83a7a", "#e07a1a", "#2a8fd0", "#8a2ad0", "#3aa83a", "#c83a3a", "#264a8a"];
  const HAIR = ["#2a1a12", "#5a3a1a", "#e8c040", "#c83a1a", "#1a1a1a", "#7a7a8a", "#f0f0f0", "#3a2a8a"];
  const HAT = ["#e83a3a", "#3a8ae8", "#2ad07a", "#f0c020", "#a03ae8", "#1a1a2a", "#ff7ad0"];
  const heads = new Map();
  function rng(seed) { let s = seed >>> 0 || 1; return () => { s ^= s << 13; s >>>= 0; s ^= s >> 17; s ^= s << 5; s >>>= 0; return (s % 100000) / 100000; }; }
  function rr(g, x, y, w, hh, r) { g.beginPath(); g.moveTo(x + r, y); g.arcTo(x + w, y, x + w, y + hh, r); g.arcTo(x + w, y + hh, x, y + hh, r); g.arcTo(x, y + hh, x, y, r); g.arcTo(x, y, x + w, y, r); g.closePath(); }
  PM.head = (seed) => {
    if (seed === "you") return "art/avatar_you.png";
    if (heads.has(seed)) return heads.get(seed);
    const n = rng(seed * 7919 + 17), c = document.createElement("canvas"); c.width = c.height = 150; const g = c.getContext("2d");
    g.fillStyle = BACK[Math.floor(n() * BACK.length)]; g.fillRect(0, 0, 150, 150);
    const gr = g.createLinearGradient(0, 0, 0, 150); gr.addColorStop(0, "rgba(255,255,255,.18)"); gr.addColorStop(1, "rgba(0,0,0,.25)"); g.fillStyle = gr; g.fillRect(0, 0, 150, 150);
    const skin = SKIN[Math.floor(n() * SKIN.length)];
    g.fillStyle = HAT[Math.floor(n() * HAT.length)]; rr(g, 22, 118, 106, 60, 18); g.fill();
    g.fillStyle = skin; rr(g, 36, 34, 78, 76, 20); g.fill();
    g.fillStyle = "rgba(0,0,0,.10)"; rr(g, 36, 92, 78, 18, 10); g.fill();
    g.fillStyle = "#1a1a1a"; const ey = 66 + n() * 4, ew = 6 + n() * 2;
    g.beginPath(); g.ellipse(62, ey, ew * 0.55, ew, 0, 0, Math.PI * 2); g.fill(); g.beginPath(); g.ellipse(88, ey, ew * 0.55, ew, 0, 0, Math.PI * 2); g.fill();
    g.lineWidth = 4; g.strokeStyle = "#1a1a1a"; g.lineCap = "round"; g.beginPath(); if (n() < 0.7) g.arc(75, 80, 13, 0.18 * Math.PI, 0.82 * Math.PI); else { g.moveTo(66, 90); g.lineTo(84, 88); } g.stroke();
    const kind = n();
    if (kind < 0.35) { g.fillStyle = HAT[Math.floor(n() * HAT.length)]; rr(g, 32, 22, 86, 28, 12); g.fill(); rr(g, 70, 40, 60, 10, 5); g.fill(); }
    else if (kind < 0.7) { g.fillStyle = HAIR[Math.floor(n() * HAIR.length)]; g.beginPath(); g.moveTo(32, 54); g.quadraticCurveTo(40, 14, 76, 20); g.quadraticCurveTo(112, 16, 120, 54); g.quadraticCurveTo(104, 38, 92, 44); g.quadraticCurveTo(76, 32, 60, 44); g.quadraticCurveTo(46, 36, 32, 54); g.fill(); }
    const url = c.toDataURL("image/png"); heads.set(seed, url); return url;
  };

  // ---------- layouts (PLAN §6): where each group of the board lands on a W x H screen ----------
  // groups: bg (screen), top (Roblox bar, LEVEL), header, cards, hint, foot (version line)
  function layout(kind, W, H) {
    const L = {};
    if (kind === "phone") {
      // 19.5:9 phone (1097 x 507 canvas px = 844 x 390 pt): the card row fills ~94 % of the width, the title steps down
      const cs = (W * 0.94) / 1316.7;                       // cards: board px -> screen px
      const cx = W / 2, rowTop = 150;
      L.cards = { s: cs, tx: cx - 960.3 * cs, ty: rowTop - 365 * cs };
      const hs = 0.62;                                      // header (title + timer underline)
      L.header = { s: hs, tx: cx - 962.9 * hs, ty: 34 - 246 * hs };
      L.top = { s: 1.25, tx: 0, ty: 0 }; L.level = { s: 1, tx: 0, ty: 0, hide: true };
      L.hint = { s: cs, tx: cx - 960 * cs, ty: rowTop + 330 * cs - 724 * cs };
      L.foot = { hide: true };
      L.scale = cs;
    } else {
      // PC / console / tablet / ultrawide: the board sized by height (InkShot Scaler), centred; console keeps a 0.92 safe area
      const s = (H / 1080) * (kind === "console" ? 0.92 : 1);
      const g = { s, tx: (W - 1920 * s) / 2, ty: (H - 1080 * s) / 2 };
      L.cards = g; L.header = g; L.hint = g; L.scale = s;
      if (kind === "console") { L.top = { ...g, hideRoblox: true }; L.level = { ...g }; L.foot = { ...g }; }   // all inside the safe area
      else {
        // the corner pieces hug the screen's corners on wide screens: Roblox's bar top-left, LEVEL top-right, version bottom-right
        L.top = { s, tx: 0, ty: 0 }; L.level = { s, tx: W - 1920 * s, ty: 0 }; L.foot = { s, tx: W - 1920 * s, ty: H - 1080 * s };
      }
    }
    return L;
  }
  PM.layout = layout;

  // ---------- the screen ----------
  // opts: kind pc|console|tablet|ultrawide|phone, W, H, bg ("top3" | "world" | "lobby" | null), figma (draw the frame
  // exactly as drawn: no ★ additions), options [{ map, mode, replay }], level { n, xp, max, gain }, voters (figma check)
  PM.build = (parent, opts = {}) => {
    const kind = opts.kind || "pc", W = opts.W || K.W, H = opts.H || K.H, figma = !!opts.figma;
    const LAY = layout(kind, W, H);
    const root = box(h("div", "pm-screen", parent), 0, 0, W, H);
    const id = ++uid;

    // background: the podium (after a match) or the lobby, blurred 14 px + #0B0816 18 % tint (10-22 D6, live)
    const bgWrap = box(h("div", "pm-abs", root), 0, 0, W, H); bgWrap.style.overflow = "hidden";
    const BG = { blur: K.val(opts.blurAt0 ? 1 : 0), tint: K.val(opts.blurAt0 ? 1 : 0) };
    let bgImg = null;
    if (opts.bg) {
      const src = opts.bg === "top3" ? "bg_top3_end.jpg" : opts.bg === "lobby" ? "bg_lobby.jpg" : "bg_world_blur.png";
      const k = Math.max(W / 1920, H / 1080), bw = 1920 * k, bh = 1080 * k;
      bgImg = img(bgWrap, src, (W - bw) / 2, (H - bh) / 2, bw, bh);
    }
    const tint = box(h("div", "pm-abs", bgWrap), 0, 0, W, H); tint.style.background = "#0B0816";
    const extra = h("div", "pm-abs", root);    // demo layers between the background and the screen (Top 3 plates…)
    box(extra, 0, 0, W, H);

    const grp = (name, L) => { const g = box(h("div", "pm-abs", root), 0, 0, 1920, 1080); g.style.transformOrigin = "0 0"; g.style.transform = `translate(${L.tx}px, ${L.ty}px) scale(${L.s})`; g.dataset.g = name; return g; };
    const gHeader = grp("header", LAY.header), gCards = grp("cards", LAY.cards), gHint = grp("hint", LAY.hint);
    const gFoot = LAY.foot.hide ? null : grp("foot", LAY.foot), gTop = grp("top", LAY.top), gLevel = grp("level", LAY.level);

    // ---- header: PICK A MAP + the Underline (= the vote timer, D3 ★) ----
    const HD = { a: K.val(0), hide: K.val(1), y: K.val(-24), s: K.val(1), nextA: K.val(0), nextS: K.val(1.35), ulOpen: K.val(0), fill: K.val(0),
      shine: K.val(-1), pulse: K.val(0), flash: K.val(0), barA: K.val(1), lockPop: K.val(0) };
    const title = text(gHeader, "PICK A MAP", 742, 268, 87.56, "lg", "pm-title");   // Figma Title 2198:604, Luckiest Guy 87.56
    const next = text(gHeader, "NEXT!", 959.9 - (2.593 * 87.56) / 2, 268, 87.56, "lg", "pm-title");   // D12: the reveal word (Figma 2264:42)
    const ulSvg = sv("svg", gHeader, { width: 680, height: 60, viewBox: "0 0 680 60" });
    ulSvg.style.position = "absolute"; ulSvg.style.left = "632px"; ulSvg.style.top = "332px"; ulSvg.style.overflow = "visible";
    const OX = 632, OY = 332, defs = sv("defs", ulSvg);
    const cpOpen = sv("clipPath", defs, { id: `ulopen${id}` }), cpOpenR = sv("rect", cpOpen, { x: 0, y: -40, width: 680, height: 140 });
    const cpFill = sv("clipPath", defs, { id: `ulfill${id}` }), cpFillR = sv("rect", cpFill, { x: 0, y: -40, width: 0, height: 140 });
    const shGrad = sv("linearGradient", defs, { id: `ulsh${id}`, x1: 0, x2: 1, y1: 0, y2: 0 });
    sv("stop", shGrad, { offset: "0", "stop-color": "#fff", "stop-opacity": 0 }); sv("stop", shGrad, { offset: "0.5", "stop-color": "#fff", "stop-opacity": 1 }); sv("stop", shGrad, { offset: "1", "stop-color": "#fff", "stop-opacity": 0 });
    const ulG = sv("g", ulSvg, { "clip-path": `url(#ulopen${id})` });
    const ulPulse = sv("g", ulG);
    const track = sv("polygon", ulPulse, { points: pts(UL, OX, OY), fill: "#e8f4ff", "fill-opacity": 0.32 });
    const fillG = sv("g", ulPulse, { "clip-path": `url(#ulfill${id})` });
    const fillP = sv("polygon", fillG, { points: pts(UL, OX, OY), fill: "#ffffff", "fill-opacity": 0.92 });
    const shineR = sv("rect", fillG, { x: -130, y: 0, width: 120, height: 60, fill: `url(#ulsh${id})`, opacity: 0 });
    const flashP = sv("polygon", ulPulse, { points: pts(UL, OX, OY), fill: "#ffffff", "fill-opacity": 0 });
    if (figma && !opts.picks) { fillP.setAttribute("fill-opacity", 0); }

    // ---- cards ----
    const OPTS = opts.options || [{ map: "TIDEWATER PLAZA", mode: "CTF", replay: true }, { map: "TESTING MAP", mode: "TDM" }, { map: "TESTING MAP", mode: "FFA" }];
    const cards = OPTS.map((o, i) => {
      const L = SLOT[i], art = o.art || i + 1;
      const c = { i, L, o, sel: K.val(0), press: K.val(1), pop: K.val(1), lift: K.val(0), dim: K.val(0), rise: K.val(46), a: K.val(0), sIn: K.val(0.94),
        shine: K.val(-1), glint: K.val(-1), voters: [], glow: K.val(0), shake: K.val(0) };
      c.g = box(h("div", "pm-abs", gCards), 0, 0, 1920, 1080);          // the whole card (press, pop, open motion)
      c.glowEl = box(h("div", "pm-abs", c.g), L - 6, REST.top - 6, REST.w + 12, REST.h + 12);
      c.glowEl.style.borderRadius = "16px"; c.glowEl.style.boxShadow = "0 0 46px 14px rgba(255,255,255,.9)"; c.glowEl.style.opacity = 0;
      const artName = (look) => typeof art === "string" ? `card_${art}_${look}.png` : `card${art}_${look}.png`;   // "tide_ctf" -> the map + mode picture
      c.rest = img(c.g, artName("rest"), L - IM, REST.top - IM, REST.w + 2 * IM + 0.7, REST.h + 2 * IM + 0.6);
      c.selImg = img(c.g, artName("sel"), L - IM, SEL.top - IM, 515, 386);
      c.rest.style.transformOrigin = `${IM}px ${IM + REST.h}px`; c.selImg.style.transformOrigin = `${IM}px ${IM + SEL.h}px`;
      // the shine (E3): a white band sweeping the plate once, masked by the plate picture itself
      c.shineWrap = box(h("div", "pm-abs", c.g), L - IM, SEL.top - IM, 515, 386);
      c.shineWrap.style.webkitMaskImage = `url(art/${artName("sel")})`; c.shineWrap.style.webkitMaskSize = "515px 386px";
      c.shineWrap.style.transformOrigin = `${IM}px ${IM + SEL.h}px`;
      c.shineBand = box(h("div", "pm-abs", c.shineWrap), -200, -60, 120, 520);
      c.shineBand.style.background = "linear-gradient(90deg, rgba(255,255,255,0) 0%, rgba(255,255,255,.55) 50%, rgba(255,255,255,0) 100%)";
      c.shineBand.style.transform = "rotate(18deg)";
      // the idle glint (M15, 10-22 D16 kept) on the resting look: the same band, masked by the rest picture
      c.glintWrap = box(h("div", "pm-abs", c.g), L - IM, REST.top - IM, REST.w + 2 * IM + 0.7, REST.h + 2 * IM + 0.6);
      c.glintWrap.style.webkitMaskImage = `url(art/${artName("rest")})`; c.glintWrap.style.webkitMaskSize = "100% 100%";
      c.glintWrap.style.transformOrigin = `${IM}px ${IM + REST.h}px`;
      c.glintBand = box(h("div", "pm-abs", c.glintWrap), -200, -60, 120, 520);
      c.glintBand.style.background = "linear-gradient(90deg, rgba(255,255,255,0) 0%, rgba(255,255,255,.32) 50%, rgba(255,255,255,0) 100%)";
      c.glintBand.style.transform = "rotate(18deg)";
      // content: name, mode tag, REPLAY!, voter splats (scales with the selected look about the plate's bottom-left)
      c.ct = box(h("div", "pm-abs", c.g), 0, 0, 1920, 1080); c.ct.style.transformOrigin = `${L}px ${RB}px`;
      const nx = figma ? NAME_FIGMA_X[i] : NAME.x;
      c.name = text(c.ct, o.map, L + nx, REST.top + NAME.y, NAME.size, "lg", "pm-name");
      if ((!figma || opts.picks) && o.mode) {
        const tg = box(h("div", "pm-tag", c.ct), L + 16, REST.top + 14, 74, 36);
        const tt = h("div", "pm-txt pm-lg", tg); tt.textContent = o.mode; tt.style.position = "static"; tt.style.fontSize = "24px"; tt.style.marginTop = "8px";
        c.tag = tg;
      }
      if ((!figma || opts.picks) && o.replay) {
        c.replay = text(c.ct, "REPLAY!", L - 3, REST.top - 32.5, 32.8, "lg", "pm-replay");   // = Figma Replay 2265:47 (Luckiest Guy 32.8)
        c.replay.style.transformOrigin = "20% 80%";
      }
      c.voterLayer = box(h("div", "pm-abs", c.ct), 0, 0, 1920, 1080);
      c.hit = box(h("div", "pm-abs", c.g), L, REST.top, REST.w, REST.h);   // demo target (the Roblox card button)
      return c;
    });

    // voter splats ---------------------------------------------------------------------------------------------
    // a voter = a white splat (77 px) + a round headshot; lands with a pop (V2, no droplets), wanders gently (V3)
    function makeVoter(parentEl, seed, you, figmaLook) {
      const v = { seed, you, s: K.val(0), a: K.val(0), hs: K.val(0), rot0: 0, x: 0, y: 0, ph: (seed * 1.37) % 6.28, size: K.val(1), fade: K.val(1), fly: null };
      v.el = h("div", "pm-voter", parentEl); box(v.el, 0, 0, 77, 77);
      img(v.el, "voter_splat.png", 0, 0, 77, 77);
      const hd = figmaLook ? 23.1 : 44, cx = 38.5 + 1.65, cy = 38.5 - 2.75;
      v.head = h("div", "head", v.el); box(v.head, cx - hd / 2, cy - hd / 2, hd, hd);
      const hi = h("img", "", v.head); hi.src = figmaLook ? "art/avatar_you.png" : PM.head(you ? "you" : seed); hi.style.width = hi.style.height = "100%"; hi.style.display = "block";
      if (figmaLook) { v.head.style.borderRadius = "0"; }
      if (you && !figmaLook) { v.ring = h("div", "ring", v.el); box(v.ring, cx - hd / 2, cy - hd / 2, hd, hd); }
      return v;
    }
    function placeVoter(c, v, slot, rot) { const [sx, sy] = slot; v.x = c.L + sx - 38.5; v.y = REST.top + sy - 38.5; v.rot0 = rot; box(v.el, v.x, v.y); }

    // your splat lives above the cards so it can fly between them (B4)
    const youLayer = box(h("div", "pm-abs", gCards), 0, 0, 1920, 1080);
    const YOU = { card: -1, v: null, fly: K.val(1), from: null, to: null, squash: K.val(0) };

    // ---- level badge (D10 ★: the player's level + XP), Roblox top bar, version line (D11 ★) ----
    const XPMAX = (n) => 800 + 350 * n;   // ProgressionConfig.XpToNextLevel
    const LV = { a: K.val(0), x: K.val(30), fill: K.val(opts.level ? opts.level.xp / XPMAX(opts.level.n) : 0), stamp: K.val(1), num: opts.level ? opts.level.n : 1 };
    const lvG = box(h("div", "pm-abs", gLevel), 0, 0, 1920, 1080);
    if (LAY.level.hide) lvG.style.display = "none";
    const lvIcon = opts.figma && !opts.picks ? img(lvG, "level_icon.png", 1605.6, 18.2, 37.4, 36.5) : img(lvG, "avatar_you.png", 1624.3 - 18, 36.45 - 18, 36, 36);
    if (!(opts.figma && !opts.picks)) lvIcon.style.borderRadius = "50%";
    const lvLabel = text(lvG, `LEVEL ${LV.num}`, 1653, 15, 23.92, "lg", "pm-level");
    const xpSvg = sv("svg", lvG, { width: 280, height: 30, viewBox: "0 0 280 30" }); xpSvg.style.position = "absolute"; xpSvg.style.left = "1645px"; xpSvg.style.top = "30px"; xpSvg.style.overflow = "visible";
    sv("polygon", xpSvg, { points: pts(XP, 1645, 30), fill: "#0a1e3c", "fill-opacity": 0.6 });
    const xpCp = sv("clipPath", sv("defs", xpSvg), { id: `xpcp${id}` }), xpCpR = sv("rect", xpCp, { x: 0, y: 0, width: 0, height: 40 });
    const xpFill = sv("polygon", xpSvg, { points: pts(XP.map((p) => [p[0], p[1] + (p[1] < 45 ? 3 : -3)]), 1645 + 0, 30), fill: "#7ff0ff", "clip-path": `url(#xpcp${id})` });
    if ((figma && !opts.picks) || !opts.level) xpFill.style.display = "none";
    const rbx = img(gTop, "roblox_bar.png", 16.3, 12, 146.9, 43.2);
    if (LAY.top.hideRoblox) rbx.style.display = "none";
    const foot = { a: K.val(0) };
    let footEls = [];
    if (gFoot) {
      if (figma && !opts.picks) {
        footEls.push(text(gFoot, "feat(news): update newsfeed visuals and improve layout consistency", 1449, 1037.5, 13.3, "mont", "pm-ver"));
        footEls.push(text(gFoot, "feature/polish-up-game-loop (b9702591)", 1561, 1059, 17.3, "mont", "pm-ver"));
        footEls.push(text(gFoot, "27bc70cc-3707-4f95-8844-29ca912b7be6", 7, 1061.8, 14, "mont", "pm-ver"));
        // right-align the two right lines on the Figma's right edge
        for (const e of footEls.slice(0, 2)) { e.style.left = "auto"; e.style.right = 1920 - 1917.5 + "px"; }
      } else {
        const ver = text(gFoot, opts.version || "v12544 (BETA) • United States • 31ms", 0, 1059, 17.3, "mont", "pm-ver");
        ver.style.left = "auto"; ver.style.right = "2.5px"; footEls.push(ver);
      }
    }

    // ---- pad hints (D16 ★, gamepad only) ----
    const HINT = { a: K.val(0) };
    let hintEl = null;
    if (kind === "console" && PM.HINTS.on && !figma) {
      hintEl = box(h("div", "pm-hint", gHint), 0, 712, 1920, 44); hintEl.style.justifyContent = "center"; hintEl.style.fontSize = "28px";
      hintEl.innerHTML = `<span><span class="g" style="background:#2fb24c">A</span>VOTE</span><span><span class="g" style="background:#7a7f8c">◀ ▶</span>CHOOSE</span>` + (opts.lobby ? `<span><span class="g" style="background:#d83a3a">B</span>CLOSE</span>` : "");
      hintEl.querySelectorAll(".g")[1].classList.add("arrows"); hintEl.querySelectorAll(".g")[1].style.width = "62px"; hintEl.querySelectorAll(".g")[1].style.borderRadius = "19px"; hintEl.querySelectorAll(".g")[1].style.fontSize = "16px";
    }

    // ---------------------------------------------------------------------------------------------------------
    // render
    // ---------------------------------------------------------------------------------------------------------
    const ease = K.ease;
    K.onRender((t) => {
      if (bgImg) bgImg.style.filter = `blur(${(BG.blur.v * 10 * (opts.lobby ? 8 / 14 : 1)).toFixed(2)}px)`;
      tint.style.opacity = ((opts.lobby ? 0.12 : 0.18) * BG.tint.v).toFixed(3);
      // header
      title.style.opacity = HD.a.v * (1 - HD.nextA.v) * HD.hide.v;
      title.style.transform = `translateY(${HD.y.v}px) scale(${HD.s.v})`; title.style.transformOrigin = "50% 60%";
      next.style.opacity = HD.nextA.v * HD.hide.v; next.style.transform = `scale(${HD.nextS.v})`; next.style.transformOrigin = "50% 60%";
      const open = HD.ulOpen.v, fw = 680 * open;
      cpOpenR.setAttribute("x", (ULC - OX - fw / 2).toFixed(2)); cpOpenR.setAttribute("width", fw.toFixed(2));
      const span = (ULX[1] - ULX[0]) * HD.fill.v;
      cpFillR.setAttribute("x", (ULC - OX - span / 2).toFixed(2)); cpFillR.setAttribute("width", Math.max(0, span).toFixed(2));
      ulG.style.opacity = HD.barA.v;
      const pul = 1 + 0.3 * HD.pulse.v + 0.45 * HD.lockPop.v;
      ulPulse.setAttribute("transform", `translate(0 ${(361 - OY) * (1 - pul)}) scale(1 ${pul})`);
      flashP.setAttribute("fill-opacity", (0.35 * HD.flash.v).toFixed(3));
      if (HD.shine.v > -1 && HD.shine.v < 1) { shineR.setAttribute("opacity", 0.85); shineR.setAttribute("x", (ULC - OX - span / 2 + (span + 120) * HD.shine.v - 120).toFixed(2)); }
      else shineR.setAttribute("opacity", 0);
      // cards
      for (const c of cards) {
        const p = c.sel.v, pa = K.clamp(p * 1.35 - 0.1);
        const sx = 1 + (PL.sx - 1) * p, sy = 1 + (PL.sy - 1) * p, dy = PL.dy * p;
        c.rest.style.transform = `translateY(${dy}px) scale(${sx}, ${sy})`; c.rest.style.opacity = 1 - pa;
        const isx = 1 / PL.sx + (1 - 1 / PL.sx) * p, isy = 1 / PL.sy + (1 - 1 / PL.sy) * p;
        c.selImg.style.transform = `translateY(${-PL.dy * (1 - p)}px) scale(${isx}, ${isy})`; c.selImg.style.opacity = pa;
        c.shineWrap.style.transform = c.selImg.style.transform;
        // the select shine (E3) wins; otherwise the idle glint (M15) runs on whichever look shows
        const sh = c.shine.v > -1 && c.shine.v < 1 && PM.SHINE.on, gl = !sh && c.glint.v > -1 && c.glint.v < 1;
        c.shineWrap.style.opacity = sh ? 1 : gl ? pa : 0;
        c.shineBand.style.left = (-160 + 700 * Math.max(0, sh ? c.shine.v : c.glint.v)) + "px";
        c.shineBand.style.opacity = sh ? 1 : 0.6;
        c.glintWrap.style.transform = c.rest.style.transform;
        c.glintWrap.style.opacity = gl ? 1 - pa : 0;
        c.glintBand.style.left = (-160 + 660 * Math.max(0, c.glint.v)) + "px";
        const cs = 1 + (CT.s - 1) * p;
        c.ct.style.transform = `translateY(${CT.dy * p}px) scale(${cs})`;
        // whole card: open rise / fade, press squash, winner pop + lift, loser dim
        const sc = c.press.v * c.pop.v * c.sIn.v;
        const cx = c.L + REST.w / 2 + (SEL.w - REST.w) / 2 * p, cy = REST.top + REST.h / 2;
        c.g.style.transformOrigin = `${cx}px ${cy}px`;
        c.g.style.transform = `translate(${c.shake.v}px, ${c.rise.v + c.lift.v}px) scale(${sc})`;
        c.g.style.opacity = c.a.v;
        c.g.style.filter = c.dim.v > 0.001 ? `brightness(${1 - 0.55 * c.dim.v})` : "none";
        c.glowEl.style.opacity = (0.55 * c.glow.v).toFixed(3);
        c.glowEl.style.transform = `translateY(${PL.dy * p}px) scale(${sx}, ${sy})`; c.glowEl.style.transformOrigin = `0px ${REST.h + 6}px`;
        if (c.tag) { c.tag.style.transformOrigin = "50% 50%"; c.tag.style.transform = `translateY(${19.6 * p}px) rotate(${-5.85 * p}deg)`; }
        if (c.replay) { const wob = figma ? 0 : 1;   // the Figma check holds REPLAY! at its rest pose (-4 deg, x1) = Replay 2265:47
          c.replay.style.transform = `rotate(${-4 + 3 * wob * Math.sin(t * Math.PI)}deg) scale(${1 + 0.04 * wob * Math.sin(t * Math.PI + 1)})`; }
        // voters (V3: a slow wander + wobble, a pure function of time)
        for (const v of c.voters) drawVoter(v, t);
        if (c.plus) c.plus.el.style.transform = `rotate(-8deg) scale(${c.plus.s.v})`;
      }
      // your splat (sits on its card's content, flies on change)
      if (YOU.v) {
        const v = YOU.v, c = cards[YOU.card];
        const at = (card, slot) => {   // board position of a rest-coords spot under the card's current transform
          const p = card.sel.v, cs = 1 + (CT.s - 1) * p;
          const x = card.L + (slot[0]) * cs, y = RB + (REST.top + slot[1] - RB) * cs + CT.dy * p;
          const sc = card.press.v * card.pop.v * card.sIn.v, ccx = card.L + REST.w / 2 + (SEL.w - REST.w) / 2 * p, ccy = REST.top + REST.h / 2;
          return [ccx + (x - ccx) * sc, ccy + (y - ccy) * sc + card.rise.v + card.lift.v];
        };
        let [x, y] = at(c, YOU.slot);
        if (YOU.from && YOU.fly.v < 1) {
          const [x0, y0] = at(cards[YOU.from.card], YOU.from.slot), f = YOU.fly.v;
          x = x0 + (x - x0) * f; y = y0 + (y - y0) * f - 70 * Math.sin(Math.PI * f);
        }
        const cs = 1 + (CT.s - 1) * c.sel.v;
        const wob = drawWander(v, t);
        v.el.style.left = x - 38.5 + wob[0] + "px"; v.el.style.top = y - 38.5 + wob[1] + "px";
        const sq = YOU.squash.v;
        v.el.style.transform = `rotate(${v.rot0 + wob[2]}deg) scale(${1.15 * cs * v.s.v * (1 + 0.15 * sq)}, ${1.15 * cs * v.s.v * (1 - 0.12 * sq)})`;
        v.el.style.opacity = v.a.v * c.a.v;
        v.head.style.transform = `scale(${v.hs.v})`; if (v.ring) v.ring.style.transform = `scale(${v.hs.v})`;
      }
      // level badge, foot, hints
      lvG.style.opacity = LV.a.v; lvG.style.transform = `translateX(${LV.x.v}px)`;
      xpCpR.setAttribute("width", (5 + 263 * K.clamp(LV.fill.v)).toFixed(2));
      lvLabel.style.transform = `scale(${LV.stamp.v})`; lvLabel.style.transformOrigin = "0% 60%";
      for (const e of footEls) e.style.opacity = foot.a.v;
      if (hintEl) hintEl.style.opacity = HINT.a.v;
    });
    function drawWander(v, t) {
      if (v.still) return [0, 0, 0];
      const q = v.ph;
      return [3.5 * Math.sin(0.9 * t + q) + 1.6 * Math.sin(2.3 * t + 2 * q), 3 * Math.sin(1.1 * t + 1.7 * q) + 1.2 * Math.sin(2.6 * t + q), 6 * Math.sin(0.5 * t + q)];
    }
    function drawVoter(v, t) {
      const w = drawWander(v, t), k = (v.crowd || 1);
      v.el.style.transform = `translate(${w[0]}px, ${w[1]}px) rotate(${v.rot0 + w[2]}deg) scale(${v.s.v * k * v.size.v})`;
      v.el.style.opacity = v.a.v * v.fade.v;
      v.head.style.transform = `scale(${v.hs.v})`;
    }

    // ---------------------------------------------------------------------------------------------------------
    // motions (PLAN §5). Each takes its start time; demos call them at build time.
    // ---------------------------------------------------------------------------------------------------------
    const ui = { root, cards, gCards, extra, BG, HD, LV, YOU, opts, kind, LAY };
    // E1: the world blurs behind (0.4 s) — the podium stays behind the vote (10-22 D6)
    ui.blurIn = (t) => K.at(t, () => { BG.blur.to(1, 400, "outQuad"); BG.tint.to(1, 400, "outQuad"); });
    ui.blurOut = (t) => K.at(t, () => { BG.blur.to(0, 300, "inQuad"); BG.tint.to(0, 300, "inQuad"); });
    // M1 open: title drops in, the underline draws out from its centre, the cards rise in one by one, LEVEL slides in
    ui.open = (t) => {
      K.at(t, () => {
        HD.a.to(1, 200, "outQuad"); HD.y.to(0, 260, "outCubic");
        HD.ulOpen.to(1, 300, "outCubic", 120);
        cards.forEach((c, i) => { const d = 180 + 70 * i; c.a.to(1, 180, "outQuad", d); c.rise.to(0, 280, "outCubic", d); c.sIn.to(1, 280, "outCubic", d); });
        LV.a.to(1, 220, "outQuad", 250); LV.x.to(0, 260, "outCubic", 250);
        foot.a.to(1, 300, "linear", 300); HINT.a.to(1, 220, "outQuad", 420);
      });
    };
    // the screen at rest at once (stills of the Figma frame, late joins: E6)
    ui.atRest = () => { HD.a.set(1); HD.y.set(0); HD.ulOpen.set(1); for (const c of cards) { c.a.set(1); c.rise.set(0); c.sIn.set(1); } LV.a.set(1); LV.x.set(0); foot.a.set(1); HINT.a.set(1); };
    // M2 select (hover / pad focus / your vote when nothing is hovered): the card takes the Selected look
    let selected = -1;
    ui.select = (t, i) => K.at(t, () => {
      if (selected === i) return;
      if (selected >= 0) cards[selected].sel.to(0, 140, "outQuad");
      selected = i;
      if (i >= 0) { const c = cards[i]; c.sel.to(1, 160, "outCubic"); if (PM.SHINE.on) { c.shine.set(-0.05); c.shine.to(1.05, 520, "inOutCubic", 60); } }
    });
    ui.selected = () => selected;
    // M3 press: 0.93 -> 1.06 -> 1 in 0.26 s (the game's press, HudMotion.press / PLAY)
    ui.press = (t, i) => K.at(t, () => { const p = cards[i].press; p.to(0.93, 60, "outQuad"); p.to(1.06, 100, "outQuad", 60); p.to(1, 100, "outQuad", 160); });
    // M4 vote: your splat lands on the card (V2 pop, x1.15 with a white ring, V6); M5 change: it flies over on an arc
    ui.vote = (t, i, slot = [200, 120]) => K.at(t, () => {
      if (!YOU.v) {
        YOU.v = makeVoter(youLayer, 999, true, false); YOU.card = i; YOU.slot = slot; YOU.v.rot0 = -4;
        const v = YOU.v; v.a.to(1, 60, "linear"); v.s.set(0.2); v.s.to(1.12, 180, "outQuad"); v.s.to(1, 120, "inOutCubic", 180); v.hs.to(1.15, 150, "outQuad", 60); v.hs.to(1, 120, "inOutCubic", 210);
      } else if (YOU.card !== i) {
        YOU.from = { card: YOU.card, slot: YOU.slot }; YOU.card = i; YOU.slot = slot; YOU.fly.set(0); YOU.fly.to(1, 420, "inOutCubic");
        YOU.squash.to(1, 70, "outQuad", 400); YOU.squash.to(0, 150, "outQuad", 470);
      } else {   // pressing your own card again: your splat hops (B3b)
        const v = YOU.v; v.s.to(1.2, 90, "outQuad"); v.s.to(1, 160, "outBack", 90);
      }
    });
    // others' ballots land (V2) and wander (V3); crowd sizes (V5): <= 5 full, 6–8 at 86 %, 9–12 at 74 %, then "+N"
    ui.ballot = (t, i, seed, slotIdx) => K.at(t, () => {
      const c = cards[i], n = c.voters.length;
      const slot = SPOTS[(slotIdx != null ? slotIdx : n) % SPOTS.length];
      const v = makeVoter(c.voterLayer, seed, false, false); placeVoter(c, v, slot, ((seed * 37) % 15) - 7);
      c.voters.push(v); v.a.to(1, 60, "linear"); v.s.set(0.2); v.s.to(1.12, 180, "outQuad"); v.s.to(1, 120, "inOutCubic", 180);
      v.hs.to(1.15, 150, "outQuad", 60); v.hs.to(1, 120, "inOutCubic", 210);
      const live = c.voters.filter((x) => !x.gone).length, k = live <= 5 ? 1 : live <= 8 ? 0.86 : 0.74;
      for (const x of c.voters) x.size.to(k, 200, "outCubic");
    });
    ui.figmaVoters = (picks = false, youCard = 2) => { cards.forEach((c, i) => FIG_VOTERS[i].forEach(([x, y, r], j) => {
      const you = picks && i === youCard && j === 0;
      const v = makeVoter(c.voterLayer, 500 + j, false, !picks); placeVoter(c, v, [x, y], r); v.a.set(1); v.s.set(1); v.hs.set(1); v.still = true; c.voters.push(v);
      if (picks) { v.head.querySelector("img").src = "art/avatar_you.png"; }
      if (you) { v.size.set(1.15); const rg = h("div", "ring", v.el); rg.style.left = v.head.style.left; rg.style.top = v.head.style.top; rg.style.width = v.head.style.width; rg.style.height = v.head.style.height; }
    })); };
    // V5 a crowd: more ballots than fit -> a "+N" splat in the card's top-right corner
    ui.plus = (t, i, n) => K.at(t, () => {
      const c = cards[i];
      if (!c.plus) {
        const e = h("div", "pm-voter", c.voterLayer); box(e, c.L + 366 - 30, REST.top + 36 - 30, 60, 60);
        img(e, "voter_splat.png", 0, 0, 60, 60);
        const tx = h("div", "pm-plus", e); box(tx, 0, 0, 60, 60); tx.style.fontSize = "24px";
        c.plus = { el: e, tx, s: K.val(0) };
      }
      c.plus.tx.textContent = "+" + n; c.plus.s.set(0.3); c.plus.s.to(1.12, 160, "outQuad"); c.plus.s.to(1, 120, "inOutCubic", 160);
    });
    // a voter leaves or changes away (V4): the splat fades and shrinks (0.5 s, VoterField's dry; no ink)
    ui.leave = (t, i, idx) => K.at(t, () => { const v = cards[i].voters[idx]; if (!v) return; v.gone = true; v.fade.to(0, 500, "inQuad"); v.size.to(0.85, 500, "inQuad"); });
    // M7 timer: the underline fills from its centre out over the vote (10 s), a shine each second, last 3 s pulse
    // (elapsed > 0: the vote is already running, e.g. a late join or a demo that starts near the end)
    ui.timer = (t, dur = 10, elapsed = 0) => {
      K.at(t, () => { HD.fill.set(Math.max(0.02, elapsed / dur)); HD.fill.to(1, (dur - elapsed) * 1000, "linear"); });
      for (let s = Math.ceil(elapsed + 1e-6); s < dur; s++) K.at(t + s - elapsed, () => { HD.shine.set(-0.01); HD.shine.to(1.01, 250, "linear"); });
      for (let s = Math.max(dur - 3, Math.ceil(elapsed + 1e-6)); s < dur; s++) K.at(t + s - elapsed, () => { HD.pulse.set(0); HD.pulse.to(1, 90, "outQuad"); HD.pulse.to(0, 160, "inQuad", 90); HD.flash.set(1); HD.flash.to(0, 250, "outQuad"); });
      return t + dur - elapsed;
    };
    // M8 lock (0 s): the bar flashes white and pops x1.45 tall, then fades 1.2 s later; the cards stop reacting
    ui.lock = (t) => K.at(t, () => { HD.lockPop.to(1, 120, "outQuad"); HD.lockPop.to(0, 180, "inQuad", 120); HD.flash.set(1); HD.flash.to(0, 300, "outQuad"); HD.barA.to(0, 300, "inQuad", 1200); });
    // M9 roulette (ties / no votes): the Selected look hops between candidates, gaps 0.07 s x1.22 each, for ~1.15 s
    ui.roulette = (t, cand, winner) => {
      let at = t, gap = 0.07, k = 0, order = [];
      while (at - t < 1.15) { order.push([at, cand[k % cand.length]]); at += gap; gap *= 1.22; k++; }
      // make the last hop land on the server's pick
      const last = order.length - 1; let shift = (cand.indexOf(winner) - (last % cand.length) + cand.length) % cand.length;
      for (let j = 0; j < shift; j++) { order.push([at, cand[(last + 1 + j) % cand.length]]); at += gap; gap *= 1.22; }
      for (const [tt, i] of order) ui.select(tt, i);
      return at;
    };
    // M10 reveal: the winner pops (x1.06 + 8 px up, Back Out) with a white glow, the others shrink x0.94 + dim 55 %,
    // the winner's voters hop in turn, the title stamps PICK A MAP -> NEXT! (D12)
    ui.reveal = (t, w) => K.at(t, () => {
      ui.select(K.t, w);
      cards.forEach((c, i) => {
        if (i === w) { c.pop.to(1.06, 450, "outBack"); c.lift.to(-8, 450, "outBack"); c.glow.to(1, 160, "outQuad"); c.glow.to(0.45, 500, "inOutCubic", 160); c.voters.forEach((v, j) => { v.s.to(1.18, 90, "outQuad", 300 + 70 * j); v.s.to(1, 150, "outQuad", 390 + 70 * j); }); }
        else { c.pop.to(0.94, 300, "outCubic"); c.dim.to(1, 300, "outCubic"); c.voters.forEach((v) => v.fade.to(0.55, 300)); }
      });
      if (YOU.v && YOU.card !== w) YOU.v.a.to(0.55, 300);
      HD.s.to(0.8, 120, "inQuad"); HD.nextA.to(1, 100, "linear", 100); HD.nextS.to(0.97, 160, "outQuad", 100); HD.nextS.to(1, 100, "inOutCubic", 260);
    });
    // M11 close: when the next match's intro clears the vote — everything fades + UIScale 0.97 (0.2 s Cubic In), the blur lifts
    ui.close = (t) => K.at(t, () => {
      HD.hide.to(0, 200, "inCubic"); HD.barA.to(0, 200, "inCubic"); LV.a.to(0, 200, "inCubic"); foot.a.to(0, 200, "inCubic"); HINT.a.to(0, 150, "inCubic");
      cards.forEach((c) => { c.a.to(0, 200, "inCubic"); c.sIn.to(0.97, 200, "inCubic"); c.glow.to(0, 150); });
      if (YOU.v) YOU.v.a.to(0, 200, "inCubic");
      BG.blur.to(0, 300, "inQuad", 100); BG.tint.to(0, 300, "inQuad", 100);
    });
    // M12 a locked / refused press: UiError + a small shake (±6 px, 0.24 s)
    ui.refuse = (t, i) => K.at(t, () => { cards[i].shake.play((p) => 6 * Math.sin(p * Math.PI * 6) * (1 - p), 240); });
    // M13 LEVEL: this match's XP fills the bar (0.8 s Cubic Out); a new level stamps the number (x1.3 -> 1, Back Out)
    ui.levelGain = (t) => {
      const L0 = opts.level; if (!L0 || !L0.gain) return;
      K.at(t, () => {
        const max = XPMAX(L0.n), tot = L0.xp + L0.gain;
        if (tot < max) { LV.fill.to(tot / max, 800, "outCubic"); return; }
        LV.fill.to(1, 600, "inOutCubic");
        K.after(620, () => { LV.num += 1; lvLabel.textContent = `LEVEL ${LV.num}`; LV.stamp.set(1.3); LV.stamp.to(1, 260, "outBack"); LV.fill.set(0); LV.fill.to((tot - max) / XPMAX(L0.n + 1), 500, "outCubic"); });
      });
    };
    // M14 close from the lobby (Esc / B / tap outside, lobby servers only): a quick fade (0.17 s Cubic In)
    ui.dismiss = (t) => K.at(t, () => {
      HD.hide.to(0, 170, "inCubic"); HD.barA.to(0, 170, "inCubic"); LV.a.to(0, 170, "inCubic"); foot.a.to(0, 170, "inCubic"); HINT.a.to(0, 150, "inCubic");
      cards.forEach((c) => { c.a.to(0, 170, "inCubic"); c.sIn.to(0.985, 170, "inCubic"); }); if (YOU.v) YOU.v.a.to(0, 170, "inCubic");
      BG.blur.to(0, 250, "inQuad"); BG.tint.to(0, 250, "inQuad");
    });
    // M15 idle (10-22 D16, live): a glint crosses each card every 4.5 s, cards 0.6 s apart, 0.7 s a pass
    ui.idle = (t0, t1) => { cards.forEach((c, i) => { for (let tt = t0 + 0.6 * i; tt < t1; tt += 4.5) K.at(tt, () => { c.glint.set(-0.05); c.glint.to(1.05, 700, "inOutCubic"); }); }); };
    ui.card = (i) => cards[i].hit;
    return ui;
  };

  // ---------- device frame for the scaling / phone / console demos ----------
  PM.device = (stage, x, y, w, hh, label, bezel = 18) => {
    const d = box(h("div", "pm-device", stage), x, y, w + 2 * bezel, hh + 2 * bezel);
    const scr = box(h("div", "scr", d), bezel, bezel, w, hh);
    if (label) { const l = h("div", "pm-device-label", stage, label); box(l, x, y + hh + 2 * bezel + 10); }
    return scr;
  };
})();
