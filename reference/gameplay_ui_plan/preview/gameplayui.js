// GameplayUI preview engine (roblox-ui-motion-plan): the GameplayShowcase board (Splatoon UI › NewInkShot 2214:2339) as the
// match HUD, with the motion measured frame by frame off the user's reference video (PLAN.md §1, §5) and the live game's
// rules (code_map/CODE_MAP.md): 200 HP with regen, AK 30 / 1.6 s, auto-reload 0.2 s, top-up, X / G / Z abilities, Duel rounds.
// GP.build(parent, { W, H, kind, board }) draws every part from the exported Figma art (art/) at its board coordinates,
// inside one section per part anchored like the live HUD (corners / centre). Every motion (PLAN §5 M#) and effect (E#) is
// a ui method that takes its start time and schedules itself with K.at. GP.FX holds the switches named in PLAN.md.
(() => {
  const GP = (window.GP = {});
  const ART = (f) => "art/" + f;
  let uid = 0;

  GP.C = {
    green: "#21f997", red: "#f83f54", flash: "#fff2f2", over: "#2dbcfd", outline: "#050505",
    ammo: "#f2f8ff", empty: "#f43476", low: "#ff6b7a", cyan: "#38d9ff", pink: "#ff3d6e", yellow: "#ffde36",
    numBody: "#e5e5e5", numHead: "#fdc02a", numKill: "#ff3b3b", hitGold: "#ffd23f", hitRed: "#ff3b3b",
    clockYellow: "#ffe240", clockRed: "#ff4b4b",
    // damage numbers, the video's colours (round 3): body = pink, headshot = cream -> yellow; fill light -> aged, edge, outline
    bodyLight: "#ffdceb", bodyAged: "#f25a8a", bodyDeep: "#d8336a", bodyLine: "#3a1519",
    headLight: "#fff8e0", headAged: "#f7e07a", headDeep: "#e8b83a", headLine: "#3a2a14",
  };
  // switches (PLAN §5 / §8). vignette = E1 (the video's red edge flash on a hit); wonFlash E3; streaks E4;
  // clockRoll = the live 22 px roll (the video ticks at once); ammoArc = the live ink arc; holsterReload = the video's rule
  // (a gun keeps reloading in the holster, spinner on its card) — off = the live rule (a switch cancels the reload);
  // xpGrow = the live x1.25 XP feed (11-06); overheal = the board's blue strip (no overheal exists in the game)
  GP.FX = { vignette: true, wonFlash: true, streaks: true, clockRoll: false, ammoArc: true, holsterReload: false, xpGrow: 1.25, topUp: true,
    // round 3 (2026-11-18, the user): the bottom-right ammo count + its divider + infinity and the card badges are off; the crosshair
    // bar is the ammo (one tick per round, D25) and stays on while a gun is held (D24)
    ammoCount: false, cardBadges: false, ammoTicks: true, arcAlways: true };
  // damage numbers: "Video" = round 3 (Luckiest Guy, running total, the video's colours and pop); "Pop" = the live look until now
  GP.DMG = { look: "Video" };
  // the live guns (BalanceConfig): magazine, reload s; the grenade has no magazine (its cooldown is the G ability card)
  GP.GUNS = {
    ak: { name: "ASSAULT RIFLE", mag: 30, reload: 1.6, icon: "thumb_ak.png", board: "icon_rifle.png" },
    pistol: { name: "PISTOL", mag: 12, reload: 1.1, icon: "thumb_pistol.png", board: "icon_pistol.png" },
    grenade: { name: "GRENADE", utility: true, icon: "thumb_grenade.png", board: "icon_bat.png" },
  };
  GP.RULES = { autoReloadDelay: 0.2, topUpDelay: 0.5, regenDelay: 1.3, regenRate: 44, maxHP: 200 };

  // ---------- helpers ----------
  const img = (parent, src, x, y, w, h) => { const e = K.h("img", "gp-img", parent); e.src = ART(src); K.box(e, x, y, w, h); return e; };
  const div = (parent, x, y, w, h, cls = "gp-abs") => K.box(K.h("div", cls, parent), x, y, w, h);
  const svg = (parent, x, y, w, h, inner) => { const d = div(parent, x, y, w, h); d.innerHTML = `<svg width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" style="overflow:visible;position:absolute;left:0;top:0">${inner}</svg>`; return d; };
  // text with an OUTSIDE stroke (two stacked layers) — o: x, y, text, cls, size, fill | grad, stroke, sw, shadow, align, rot, centre
  function T(parent, o) {
    const w = K.h("div", "gp-t " + (o.cls || "lg"), parent);
    w.style.left = o.x + "px"; w.style.top = o.y + "px"; w.style.fontSize = o.size + "px";
    const inner = K.h("div", "", w); inner.style.position = "relative"; inner.style.transformOrigin = o.origin || "50% 50%";
    const al = o.align || "left";
    const tx = al === "center" ? "-50%" : al === "right" ? "-100%" : "0";
    w.style.transform = o.centre ? `translate(-50%, -50%) rotate(${o.rot || 0}deg)` : `translateX(${tx})`;
    const st = o.stroke ? K.h("span", "st", inner) : null;
    const fi = K.h("span", "fi", inner);
    if (st) st.style.webkitTextStroke = `${o.sw * 2}px ${o.stroke}`;
    if (o.grad) { fi.style.backgroundImage = o.grad; fi.style.webkitBackgroundClip = "text"; fi.style.backgroundClip = "text"; fi.style.color = "transparent"; }
    else fi.style.color = o.fill || "#fff";
    if (o.shadow) w.style.filter = `drop-shadow(${o.shadow})`;
    if (o.op != null) w.style.opacity = o.op;
    const api = {
      el: w, inner, st, fi, text: null,
      set(s) { s = String(s); if (s === api.text) return; api.text = s; fi.textContent = s; if (st) st.textContent = s; },
      color(c) { if (!o.grad) fi.style.color = c; },
    };
    api.set(o.text == null ? "" : o.text);
    return api;
  }
  GP.T = T;

  // ---------- sections + device layouts (PLAN §6) ----------
  const SECTIONS = {
    map: [0, 0], status: [1920, 0], tag: [1920, 0], top: [960, 0], xhair: [960, 540],
    xp: [960, 1080], ab: [960, 1080], kf: [0, 1080], hb: [0, 1080], wp: [1920, 1080],
  };
  GP.layout = (W, H, kind = "pc") => {
    let k = Math.min(W / 1920, H / 1080), m = 0;
    if (kind === "console") { k *= 0.92; m = 0.04; }
    const mx = W * m, my = H * m;
    const scr = { TL: [mx, my], TC: [W / 2, my], TR: [W - mx, my], C: [W / 2, H / 2], BC: [W / 2, H - my], BL: [mx, H - my], BR: [W - mx, H - my] };
    const which = { map: "TL", status: "TR", tag: "TR", top: "TC", xhair: "C", xp: "BC", ab: "BC", kf: "BL", hb: "BL", wp: "BR" };
    const L = {};
    for (const [s, a] of Object.entries(SECTIONS)) L[s] = { at: scr[which[s]], a, k };
    if (kind === "phone") {
      // phone canvas 1097 x 507 (844 x 390 pt): the thumbstick owns the bottom-left and FIRE / JUMP the bottom-right, so the
      // health bar moves top-left beside the map (clears the live O2 stick overlap), the kill feed goes under the kill
      // counter (live TouchPosition), the gun cards become the bottom-centre row (live TouchSlots 0.5, 0.925) with the
      // ability cards above it (live 0.5, 0.79)
      Object.assign(L, {
        map: { at: [10, 34], a: [22, 20], k: 0.46 },
        status: { at: [W - 10, 4], a: [1855, 46], k: 0.5 },
        tag: { at: [W - 12, 26], a: [1856, 86], k: 0.5 },
        top: { at: [W / 2, 2], a: [960, 0], k: 0.52 },
        xhair: { at: [W / 2, H / 2], a: [960, 540], k: 0.62 },
        hb: { at: [130, 22], a: [25, 935], k: 0.5 },
        kf: { at: [W - 12, 76], a: [332, 762], k: 0.5 },
        xp: { at: [W / 2, H - 170], a: [960, 884], k: 0.5 },
        ab: { at: [W / 2, H - 96], a: [960, 1052], k: 0.42 },
        wp: { at: [W / 2 + 160, H - 6], a: [1866, 1040], k: 0.5 },
      });
    }
    return L;
  };
  function applyLayout(secs, L) {
    for (const [s, el] of Object.entries(secs)) {
      const p = L[s]; if (!p) continue;
      el.style.transform = `translate(${p.at[0] - p.a[0] * p.k}px, ${p.at[1] - p.a[1] * p.k}px) scale(${p.k})`;
    }
  }

  // ---------- the HUD ----------
  GP.build = (parent, opts = {}) => {
    const W = opts.W || K.W, H = opts.H || K.H, kind = opts.kind || "pc", board = !!opts.board;
    const id = ++uid;
    const root = div(parent, 0, 0, W, H); root.style.overflow = "hidden";

    // world: the board background (an InkShot test arena) with a slow camera sway, and a stand-in enemy (R6 dummy)
    const world = div(root, 0, 0, W, H); world.style.overflow = "hidden";
    const bgEl = img(world, "bg.png", 0, 0, W, H); bgEl.style.objectFit = "cover";
    const camX = K.val(0), camY = K.val(0), kick = K.val(0);
    const dummy = div(world, (W - 1920) / 2, (H - 1080) / 2, 1920, 1080, "gp-sec");
    const dm = div(dummy, 960 - 40, 486, 80, 160); dm.style.transformOrigin = "50% 100%";
    const part = (x, y, w, h, c) => { const p = div(dm, x, y, w, h); p.style.background = c; p.style.boxShadow = "inset 0 0 0 2px rgba(0,0,0,.35)"; return p; };
    part(22, 0, 36, 34, "#f2c9a0"); part(10, 34, 60, 58, "#ff3d6e"); part(-14, 34, 24, 58, "#f2c9a0"); part(70, 34, 24, 58, "#f2c9a0");
    part(10, 92, 30, 66, "#3a2d4d"); part(40, 92, 30, 66, "#3a2d4d");
    const dmFlash = div(dm, -14, 0, 108, 158); dmFlash.style.background = "#ff4057"; dmFlash.style.opacity = 0; dmFlash.style.mixBlendMode = "screen";
    const dmA = K.val(0), dmS = K.val(1), dmHit = K.val(0), dmX = K.val(0);

    const secs = {};
    const mk = (name) => (secs[name] = div(root, 0, 0, 1920, 1080, "gp-sec"));

    // full-screen effect layer under the HUD: ROUND WON flash (E3) + speed lines and streaks (E4)
    const fxU = div(root, 0, 0, W, H); fxU.style.pointerEvents = "none";
    const wonGlow = img(fxU, "won_glow.png", 0, 0, W, H), wonLines = img(fxU, "won_speedlines.png", 0, 0, W, H), wonStreaks = img(fxU, "won_streaks.png", 0, 0, W, H);
    for (const e of [wonGlow, wonLines, wonStreaks]) { e.style.opacity = 0; e.style.objectFit = "fill"; e.style.transformOrigin = "50% 50%"; }
    const glowA = K.val(0), linesA = K.val(0), streakA = K.val(0), streakS = K.val(1);

    // TL: map + M MAP; TR: server status + kill counter (clipped out of the static export)
    const sMap = mk("map");
    img(sMap, board ? "static_v1.png" : "static.png", 0, 0, 1920, 1080).style.clipPath = "inset(0 1620px 790px 0)";
    const sStat = mk("status");
    img(sStat, board ? "static_v1.png" : "static.png", 0, 0, 1920, 1080).style.clipPath = "inset(36px 0 1000px 1425px)";
    const sTag = mk("tag");
    img(sTag, "tag.png", 1604, 86, 256, 88);
    const tagN = T(sTag, { x: 1760, y: 107, text: "19", size: 39.7, fill: "#fff", stroke: "#0a0a12", sw: 1.5, shadow: "0 2.6px 0 rgba(10,10,18,.9)", align: "center" });
    const tagS = T(sTag, { x: 1760, y: 146, text: "2 Streak", size: 22.9, fill: GP.C.yellow, stroke: "#0a0a12", sw: 2.2, shadow: "0 1.7px 0 #0a0a12", align: "center" });
    const tagP = K.val(1), tagSP = K.val(1);

    // TC: clock + mode, team points (round wins in Duels), the announcement (ROUND WON / LOST / MATCH POINT)
    const sTop = mk("top");
    img(sTop, board ? "timer_panel.png" : "timer_panel_nomode.png", 822, 4, 276, 134);
    const modeT = board ? null : T(sTop, { x: 944.5, y: 96, text: opts.mode || "TDM", size: 25.4, fill: "#fff", align: "center" });
    const clockBox = div(sTop, 830, 18, 260, 76); clockBox.style.overflow = "hidden";
    const clockA = T(clockBox, { x: 130, y: 10, text: "", size: 62.7, fill: "#fff", stroke: "#0b2d55", sw: 2.5, shadow: "0 2px 2px rgba(5,33,63,.5)", align: "center" });
    const clockB = T(clockBox, { x: 130, y: 10, text: "1:23", size: 62.7, fill: "#fff", stroke: "#0b2d55", sw: 2.5, shadow: "0 2px 2px rgba(5,33,63,.5)", align: "center" });
    const roll = K.val(1);
    const ptsLImg = img(sTop, "points_l.png", 604, 8, 230, 162), ptsRImg = img(sTop, "points_r.png", 1087, 8, 230, 162);
    for (const e of [ptsLImg, ptsRImg]) e.style.transformOrigin = "50% 50%";
    const ptsL = T(sTop, { x: 722.2, y: 104.6, text: "75", size: 30, fill: "#fff", stroke: "#467e00", sw: 2.5, shadow: "0 2px 2px rgba(70,126,0,.5)", centre: true, rot: 7 });
    const ptsR = T(sTop, { x: 1204.2, y: 110.6, text: "75", size: 30, fill: "#fff", stroke: "#980084", sw: 2.5, shadow: "0 2px 2px rgba(152,0,132,.5)", centre: true, rot: -7 });
    const pL = K.val(1), pR = K.val(1), pLs = K.val(1), pRs = K.val(1), pLy = K.val(1), pRy = K.val(1);
    const ann = div(sTop, 0, 0, 1920, 1080);
    const annSmall = T(ann, { x: 960.5, y: 204, text: "ROUND", size: 41.6, fill: "rgba(61,49,65,.72)", align: "center" });
    const annBig = T(ann, { x: 960.5, y: 255, text: "WON", size: 89.1, grad: "linear-gradient(180deg, #5efbc2, #45d2f6)", stroke: "#0e4c4e", sw: 6.5, shadow: "1.5px 4.5px 0 #0e4c4e", align: "center" });
    const annA = K.val(1), annSmallA = K.val(1), annS = K.val(1);

    // C: NewCrossHair (live) + its ink arc (live, = the magazine) + damage numbers (live Pop)
    const sX = mk("xhair");
    const lineSvg = (d) => `<path d="${d}" stroke="white" stroke-width="5" stroke-linecap="round"/>`;
    const ring = svg(sX, 926.6, 506.6, 66.4, 66.4, `<circle cx="33.2" cy="33.2" r="29.2" stroke="white" stroke-opacity="0.48" stroke-width="2" fill="none"/>`);
    const ringC = ring.querySelector("circle"); ring.style.transformOrigin = "33.2px 33.2px"; ring.style.filter = "drop-shadow(0 0 1.5px rgba(255,255,255,.3))";
    const dot = svg(sX, 951.6, 531.6, 16.4, 16.4, `<circle cx="8.2" cy="8.2" r="4.2" fill="white"/>`);
    const dotC = dot.querySelector("circle"); dot.style.transformOrigin = "8.2px 8.2px"; dot.style.filter = "drop-shadow(0 0 2px rgba(255,255,255,.6))";
    const lines = [
      svg(sX, 768.5, 469.5, 28.68, 28.68, lineSvg("M5.5 23.18L23.18 5.5")), svg(sX, 1122.5, 469.5, 28.68, 28.68, lineSvg("M5.5 5.5L23.18 23.18")),
      svg(sX, 768.5, 581.5, 28.68, 28.68, lineSvg("M5.5 5.5L23.18 23.18")), svg(sX, 1122.5, 581.5, 28.68, 28.68, lineSvg("M5.5 23.18L23.18 5.5")),
    ];
    for (const l of lines) l.style.filter = "drop-shadow(0 0 1.5px rgba(255,255,255,.35)) drop-shadow(0 0 1.25px rgba(0,0,0,.22))";
    const LDIR = [[-177, -56], [177, -56], [-177, 56], [177, 56]];
    const bloom = K.val(0), pinch = K.val(0), tint = K.val(0), ringS = K.val(1), dotS = K.val(1), ringFlash = K.val(0); let tintCol = "#ffffff";
    const ARC_R = 60.6, ARC_L = Math.PI / 2 * ARC_R;
    const arcBox = svg(sX, 963, 541, 70, 70, `<path class="arc" d="M0 ${ARC_R} A ${ARC_R} ${ARC_R} 0 0 0 ${ARC_R} 0" stroke="#fff" stroke-opacity="0.95" stroke-width="8.4" fill="none"/>`);
    const arcPath = arcBox.querySelector(".arc");
    const arcF = K.val(1), arcA = K.val(board || GP.FX.arcAlways ? 1 : 0), arcLow = K.val(0);
    // the ammo bar (round 3, the user: "The ammo will be shown from the ammo bar within the crossair"): one tick per round of the
    // held gun on the board's quarter ring (centre 963, 541; r 56.4-64.8), lit from the bottom end; spent ticks stay dim; a reload
    // grows the drawn solid ring from the bottom over the reload time (the video 2:04.6-2:07.0), then the ticks light up again
    const ticksOn = !board && GP.FX.ammoTicks;
    const tickBox = svg(sX, 963, 541, 70, 70, ""); const tickSvg = tickBox.querySelector("svg"); tickBox.style.transformOrigin = "0 0";
    let tickEls = [], tickN = 0, litN = 0;
    const buildTicks = (n) => {
      tickSvg.innerHTML = ""; tickEls = []; tickN = n; if (!n) return;
      const step = 90 / n, tw = step * (n > 12 ? 0.7 : 0.8);
      const P = (r, a) => `${(r * Math.cos(a)).toFixed(2)} ${(r * Math.sin(a)).toFixed(2)}`;
      for (let i = 0; i < n; i++) {
        const a0 = (90 - i * step - (step - tw) / 2) * Math.PI / 180, a1 = a0 - tw * Math.PI / 180;
        const p = document.createElementNS("http://www.w3.org/2000/svg", "path");
        p.setAttribute("d", `M${P(64.8, a0)} L${P(64.8, a1)} L${P(56.4, a1)} L${P(56.4, a0)} Z`); p.setAttribute("fill", "#fff");
        tickSvg.appendChild(p); tickEls.push(p);
      }
    };
    const tickA = K.val(1), fillA = K.val(ticksOn ? 0 : 1), emptyFlash = K.val(0), tickPop = K.val(1);
    const nums = div(sX, 0, 0, 1920, 1080);

    // BC: XP feed (live, x1.25 since 11-06) + the ability cards (live liquid cooldown; live keys X / G / Z)
    const sXP = mk("xp");
    const xpWrap = div(sXP, 0, 0, 1920, 1080); xpWrap.style.transformOrigin = "960px 884px"; xpWrap.style.transform = `scale(${board ? 1 : GP.FX.xpGrow})`;
    const sAB = mk("ab");
    const AB_LIVE = [["X", "TIDAL SLAM"], ["G", "INK GRENADE"], ["Z", "RAIN CLOUD"]];
    const abCards = [0, 1, 2].map((i) => {
      const x0 = 770 + i * 127;
      const grp = div(sAB, 0, 0, 1920, 1080); grp.style.transformOrigin = `${x0 + 63}px 961px`;
      const card = img(grp, `ab${i + 1}.png`, x0, 900, 126, 156);
      if (!board) {   // live names + keys over the board's placeholders ("Assassin's Talon", 1 / 2 / 3)
        const nb = div(grp, x0 + 11, 983, 104, 21); nb.style.background = "linear-gradient(180deg,#141414,#101010)";
        T(grp, { x: x0 + 63, y: 986.5, text: AB_LIVE[i][1], size: 12.5, fill: "#d8dbe2", align: "center" });
        const kb = div(grp, x0 + 49, 1023, 28.8, 28.8, "gp-key"); T(kb, { x: 14.4, y: 4.6, text: AB_LIVE[i][0], size: 22, fill: "#fff", align: "center" });
        if (i === 2) T(grp, { x: x0 + 63, y: 949, text: "SOON", size: 26, fill: "#fff", align: "center" });   // live: Ability 2 is always SOON
      }
      const ov = div(grp, x0 + 8, 906, 110, 110); ov.style.background = "linear-gradient(180deg, rgba(0,0,0,.42), rgba(0,0,0,.55))"; ov.style.opacity = 0;
      const num = T(grp, { x: x0 + 63, y: 943, text: "", size: 35, fill: "#fff", align: "center" });
      const shine = div(grp, x0 + 8, 906, 110, 110); shine.style.overflow = "hidden";
      const band = div(shine, -60, -20, 40, 150); band.style.background = "linear-gradient(90deg, rgba(255,255,255,0), rgba(255,255,255,.55), rgba(255,255,255,0))"; band.style.transform = "rotate(20deg)";
      return { grp, card, ov, num, band, f: K.val(0), sh: K.val(-1), dip: K.val(1), numS: K.val(1), dimA: K.val(!board && i === 2 ? 1 : 0) };
    });

    // BL: kill feed (Luckiest Guy since 11-18) + the health bar
    const sKF = mk("kf");
    const kfBox = div(sKF, 0, 0, 1920, 1080);
    const sHB = mk("hb");
    const hbBox = div(sHB, 0, 0, 1920, 1080); hbBox.style.transformOrigin = "200px 1000px";
    svg(hbBox, 25, 961.2, 349.44, 82.56, `<path d="M0 0L349.44 25.92V68.16L0 82.56V0Z" fill="#050505"/>`);
    const clip = `hbclip${id}`, FW = 337.92, FH = 70.56;
    const hbFill = svg(hbBox, 30.8, 967.5, FW, FH, `<defs><clipPath id="${clip}"><path d="M0 0L337.92 24.96V56.16L0 70.56V0Z"/></clipPath></defs>
      <g clip-path="url(#${clip})"><rect x="0" y="0" width="${FW}" height="${FH}" fill="${GP.C.green}"/>
      <image href="${ART("health_dots.png")}" x="-2.8" y="-5.5" width="345" height="80"/>
      <rect class="red" x="${FW}" y="0" width="0" height="${FH}" fill="${GP.C.red}"/>
      <rect class="flash" x="${FW}" y="0" width="0" height="${FH}" fill="${GP.C.flash}" opacity="0"/>
      <rect class="over" x="${FW}" y="0" width="0" height="${FH}" fill="${GP.C.over}"/></g>`);
    const hbRed = hbFill.querySelector(".red"), hbFlash = hbFill.querySelector(".flash"), hbOver = hbFill.querySelector(".over");
    const hpText = T(hbBox, { x: 371.6, y: 935, text: "200", size: 42.6, fill: "#fff", stroke: GP.C.outline, sw: 4.5, align: "right" });
    hpText.inner.style.transformOrigin = "100% 70%";
    const hp = { v: 200, max: GP.RULES.maxHP, frac: K.val(1), over: K.val(0), flashA: K.val(0), flashL: 1, flashR: 1, pop: K.val(1), lastHit: -99, regenTag: 0 };

    // BR: weapon panel (ammo, name, bracket, three slots, the F pill)
    const sWP = mk("wp");
    const ammoT = T(sWP, { x: 1418.5, y: 917.5, text: "4", size: 52.9, fill: GP.C.ammo, shadow: "0 2px 2px rgba(10,16,48,.35)", align: "right" });
    const divider = div(sWP, 1427.8, 918.6, 2.9, 49); divider.style.background = "rgba(255,255,255,.55)";
    const inf = svg(sWP, 1441.5, 934.7, 42, 19, `<path d="M20.8427 9.36534C17.17 2.93806 13.4973 1.56079 9.82454 1.56079C5.23363 1.56079 1.56091 5.04988 1.56091 9.36534C1.56091 13.6808 5.23363 17.1699 9.82454 17.1699C13.4973 17.1699 17.17 15.7926 20.8427 9.36534ZM20.8427 9.36534C24.5155 2.93806 28.1882 1.56079 31.8609 1.56079C36.4518 1.56079 40.1245 5.04988 40.1245 9.36534C40.1245 13.6808 36.4518 17.1699 31.8609 17.1699C28.1882 17.1699 24.5155 15.7926 20.8427 9.36534Z" stroke="white" stroke-width="3.12182" fill="none"/>`);
    const nameT = T(sWP, { x: 1492.5, y: 966.6, text: "ASSAULT RIFLE", size: 20.8, fill: "rgba(255,255,255,.8)", align: "right" });
    svg(sWP, 1487, 895.2, 28, 112, `<defs><linearGradient id="br${id}" x1="8" y1="55.5" x2="19.5" y2="55.5" gradientUnits="userSpaceOnUse"><stop stop-color="white" stop-opacity="0.95"/><stop offset="1" stop-color="#DDE6FF" stop-opacity="0.75"/></linearGradient></defs><path d="M8 13.76L19.52 8V97.28L8 103.04V13.76Z" fill="url(#br${id})" style="filter:drop-shadow(0 0 4px rgba(255,255,255,.7))"/>`);
    const qu = div(sWP, 1720, 823, 152, 52); qu.style.transformOrigin = "50% 50%";
    img(qu, board ? "quick_utility.png" : "quick_pill.png", 0, 0, 152, 52);
    if (!board) T(qu, { x: 59, y: 20, text: opts.quickLabel || "Quick Melee", size: 12, fill: "#fff" });
    const quCd = div(qu, 15, 7, 31, 31); quCd.style.background = "rgba(0,0,0,.55)"; quCd.style.opacity = 0;
    const quP = K.val(1), quF = K.val(0), quC = K.val(0);
    const SLOT_C = [[1579.5, 944.5], [1697.9, 944.5], [1816.4, 944.5]];
    const SMALL = 0.82;
    const BOARD_ICON = [[-64.5, -82.95, 132, 124], [-46.2, -51.8, 102.4, 102.4], [-61.5, -39.6, 123, 75.6]];
    const LIVE_ICON = [[-62, -62, 124, 118], [-56, -58, 111, 112], [-58, -60, 113, 112]];
    const order = ["ak", "pistol", "grenade"];
    const slots = order.map((g, i) => {
      const [cx, cy] = SLOT_C[i];
      const G = GP.GUNS[g];
      const box = div(sWP, cx, cy, 0, 0, "gp-slot");
      const sel = div(box, 0, 0, 0, 0);
      const frameImg = img(sel, "slot_frame.png", -67.5, -64.5, 135, 130); img(sel, "slot_card_loaded.png", -67.5, -64.5, 135, 130);
      if (!board) frameImg.style.filter = "drop-shadow(0 0 7px rgba(255,255,255,.75))";   // the selected frame's white glow (on in the loaded state)
      const uns = div(box, -60.6, -61, 121.2, 121.7);
      uns.style.background = "linear-gradient(180deg, #f5f6f5, #c6c5c6)";
      div(uns, 0, 112.3, 121.2, 9.4).style.background = "#fff";
      const empty = img(box, "slot_card_empty.png", -67.5, -64.5, 135, 110); empty.style.opacity = 0;
      const [ix, iy, iw, ih] = board ? BOARD_ICON[i] : LIVE_ICON[i];
      const icon = img(box, board ? G.board : G.icon, ix, iy, iw, ih);
      const ghost = img(box, board ? G.board : G.icon, ix, iy, iw, ih); ghost.style.filter = "brightness(0) invert(0.84)"; ghost.style.opacity = 0;
      const badge = T(box, { x: 53, y: 28, text: G.utility ? "" : String(G.mag), cls: "mb", size: 24, fill: "#15161a", align: "right" });
      const spin = svg(box, -30, -36, 60, 60, `<g style="filter:drop-shadow(0 2px 2px rgba(0,0,0,.5))"><path d="M30 8 A22 22 0 1 1 9.2 22.6" stroke="#e9ecf2" stroke-width="7" fill="none" stroke-linecap="round"/><path d="M2 16 L12 30 L20 14 Z" fill="#e9ecf2"/><rect x="24" y="22" width="12" height="17" rx="3" fill="#e9ecf2"/></g>`);
      spin.style.opacity = 0; spin.firstChild.style.transformOrigin = "30px 30px";
      const key = div(sWP, [1565, 1684.2, 1801.3][i], 1008.8, 28.8, 28.8, "gp-key");
      T(key, { x: 14.4, y: 8.2, text: String(i + 1), size: 22, fill: "#fff", align: "center" });
      return {
        g, i, box, sel, uns, empty, icon, ghost, badge, spin,
        ammo: G.utility ? null : G.mag, reloading: false, reloadP: K.val(0), lastShot: -99, gen: 0,
        s: K.val(i === 0 ? 1 : SMALL), selA: K.val(i === 0 ? 1 : 0), emptyA: K.val(0), grey: K.val(0), ghostA: K.val(0), spinA: K.val(0),
      };
    });
    let cur = 0;

    // full-screen hit flash over everything (E1): red at the screen edges, 0.05 s in, 0.12 s hold, 0.26 s out (video 2:03.0)
    const vig = div(root, 0, 0, W, H, "gp-vig");
    const vigA = K.val(0); let vigCyan = false;
    // stand-in for the live SPAWN splat wipe between rounds (unchanged, PLAN §2)
    const wipe = div(root, 0, 0, W, H); wipe.style.background = "#7a1f8f"; wipe.style.opacity = 0;
    wipe.style.webkitMaskImage = `linear-gradient(#000,#000), url(${ART("ink/splat1.webp")})`;
    wipe.style.webkitMaskComposite = "xor"; wipe.style.webkitMaskRepeat = "no-repeat"; wipe.style.webkitMaskPosition = "center, center";
    const wipeA = K.val(0), wipeHole = K.val(0);

    // ---------- every frame ----------
    K.onRender((t) => {
      world.style.transform = `translate(${camX.v + Math.sin(t * 0.55) * 5}px, ${camY.v + Math.sin(t * 0.8) * 2.5 + kick.v}px) scale(1.04)`;
      dm.style.opacity = dmA.v; dm.style.transform = `translateX(${dmX.v}px) scale(${dmS.v})`; dmFlash.style.opacity = dmHit.v;
      wonGlow.style.opacity = GP.FX.wonFlash ? glowA.v : 0;
      wonLines.style.opacity = GP.FX.streaks ? linesA.v : 0;
      wonStreaks.style.opacity = GP.FX.streaks ? streakA.v : 0; wonStreaks.style.transform = `scale(${streakS.v})`;
      wonLines.style.transform = `scale(${1 + (streakS.v - 1) * 0.5})`;
      tagN.inner.style.transform = `scale(${tagP.v})`; tagS.inner.style.transform = `scale(${tagSP.v})`;
      clockB.el.style.top = 10 + 22 * (1 - roll.v) + "px"; clockB.el.style.opacity = GP.FX.clockRoll ? 1 - Math.pow(1 - roll.v, 2) : (roll.v >= 1 ? 1 : 0);
      clockA.el.style.top = 10 - 22 * roll.v + "px"; clockA.el.style.opacity = GP.FX.clockRoll ? Math.pow(1 - roll.v, 2) : (roll.v >= 1 ? 0 : 1);
      ptsL.inner.style.transform = `scale(${pL.v})`; ptsR.inner.style.transform = `scale(${pR.v})`;
      ptsLImg.style.transform = `scale(${pLs.v}, ${pLs.v * pLy.v})`; ptsRImg.style.transform = `scale(${pRs.v}, ${pRs.v * pRy.v})`;
      ann.style.opacity = annA.v; annBig.inner.style.transform = `scale(${annS.v})`; annSmall.el.style.opacity = annSmallA.v;
      // crosshair
      lines.forEach((l, i) => { const f = bloom.v - pinch.v; l.style.transform = `translate(${LDIR[i][0] * f}px, ${LDIR[i][1] * f}px)`; });
      const tc = tint.v > 0.01 ? K.mix("#ffffff", tintCol, tint.v) : "#ffffff";
      for (const l of lines) l.querySelector("path").setAttribute("stroke", tc);
      ringC.setAttribute("stroke", tc); ringC.setAttribute("stroke-opacity", 0.48 + 0.52 * ringFlash.v); dotC.setAttribute("fill", tc);
      ring.style.transform = `scale(${ringS.v})`; dot.style.transform = `scale(${dotS.v})`;
      arcPath.setAttribute("stroke-dasharray", `${ARC_L * K.clamp(arcF.v)} 999`);
      const lowCol = arcLow.v > 0.01 ? K.mix("#ffffff", GP.C.hitRed, arcLow.v * (0.55 + 0.45 * Math.sin(t * 9))) : "#ffffff";
      arcPath.setAttribute("stroke", ticksOn ? "#ffffff" : lowCol);
      arcBox.style.opacity = GP.FX.ammoArc ? arcA.v * fillA.v : 0;
      if (ticksOn) {
        const emptyCol = emptyFlash.v > 0.01 ? K.mix("#ffffff", GP.C.empty, emptyFlash.v) : "#ffffff";
        for (let i = 0; i < tickEls.length; i++) {
          const lit = i < litN;
          tickEls[i].setAttribute("fill", lit ? lowCol : emptyCol);
          tickEls[i].setAttribute("fill-opacity", lit ? 0.95 : 0.22 + 0.6 * emptyFlash.v);
        }
        tickBox.style.opacity = GP.FX.ammoArc ? arcA.v * tickA.v : 0; tickBox.style.transform = `scale(${tickPop.v})`;
      } else tickBox.style.opacity = 0;
      // abilities
      for (const c of abCards) {
        c.ov.style.opacity = c.f.v > 0.001 ? 1 : 0; c.ov.style.clipPath = `inset(${(1 - c.f.v) * 100}% 0 0 0)`;
        c.band.style.left = (-60 + c.sh.v * 200) + "px"; c.num.el.style.opacity = c.f.v > 0.001 ? 1 : 0; c.num.inner.style.transform = `scale(${c.numS.v})`;
        c.grp.style.transform = `scale(${c.dip.v})`; c.grp.style.opacity = 1 - 0.45 * c.dimA.v;
      }
      // health bar
      const fr = K.clamp(hp.frac.v), ov = K.clamp(hp.over.v);
      hbRed.setAttribute("x", FW * fr); hbRed.setAttribute("width", FW * (1 - fr));
      hbFlash.setAttribute("x", FW * hp.flashL); hbFlash.setAttribute("width", Math.max(0, FW * (hp.flashR - hp.flashL))); hbFlash.setAttribute("opacity", hp.flashA.v);
      hbOver.setAttribute("x", FW * (1 - ov)); hbOver.setAttribute("width", FW * ov);
      hpText.inner.style.transform = `scale(${hp.pop.v})`;
      // weapon panel
      qu.style.transform = `scale(${quP.v})`; qu.style.filter = quF.v > 0.01 ? `brightness(${1 + 0.6 * quF.v})` : "";
      quCd.style.opacity = quC.v > 0.001 ? 1 : 0; quCd.style.clipPath = `inset(${(1 - quC.v) * 100}% 0 0 0)`;
      const G = GP.GUNS[slots[cur].g];
      const showCount = board || GP.FX.ammoCount;
      ammoT.el.style.opacity = showCount ? 1 : 0;
      divider.style.opacity = inf.style.opacity = showCount && !G.utility ? 1 : 0;
      for (const s of slots) {
        s.box.style.transform = `scale(${s.s.v})`;
        s.sel.style.opacity = s.selA.v; s.uns.style.opacity = 1 - s.selA.v;
        s.empty.style.opacity = s.emptyA.v; s.empty.style.clipPath = `inset(0 0 ${s.reloadP.v * 100}% 0)`;
        const g = s.grey.v;
        s.icon.style.filter = g > 0.01 ? `grayscale(${g}) brightness(${1 + 0.6 * g}) blur(${3.5 * g}px)` : "";
        s.icon.style.opacity = 1 - 0.45 * g; s.ghost.style.opacity = s.ghostA.v;
        s.spin.style.opacity = s.spinA.v; s.spin.firstChild.style.transform = `rotate(${(t * 400) % 360}deg)`;
        s.badge.color(s.selA.v > 0.5 ? "#15161a" : "#ffffff");
        s.badge.el.style.filter = s.selA.v > 0.5 ? "" : "drop-shadow(0 1px 1px rgba(0,0,0,.45))";
        s.badge.el.style.opacity = board || GP.FX.cardBadges ? 1 : 0;
      }
      vig.style.opacity = GP.FX.vignette ? vigA.v : 0;
      vig.style.background = vigCyan
        ? "radial-gradient(ellipse 72% 70% at 50% 50%, rgba(40,220,255,0) 52%, rgba(40,220,255,.42) 78%, rgba(30,210,255,.78) 100%)"
        : "radial-gradient(ellipse 72% 70% at 50% 50%, rgba(255,40,60,0) 52%, rgba(255,40,60,.45) 78%, rgba(255,30,50,.82) 100%)";
      wipe.style.opacity = wipeA.v; wipe.style.webkitMaskSize = `100% 100%, ${wipeHole.v * 420}% ${wipeHole.v * 420 * W / H}%`;
    });
    applyLayout(secs, GP.layout(W, H, kind));

    // ---------- motions ----------
    const ui = { root, secs, slots, hp, W, H, kind };
    const at = K.at;
    const gun = () => slots[cur];
    const lowAt = (G) => Math.max(1, Math.floor(G.mag * 0.25));
    const setAmmoText = () => {
      const s = gun(), G = GP.GUNS[s.g];
      nameT.set(G.name);
      if (G.utility) { ammoT.set(""); return; }
      ammoT.set(String(s.ammo)); ammoT.color(s.ammo === 0 ? GP.C.empty : GP.C.ammo);
    };
    const showArc = () => { arcA.to(1, 120, "outQuad"); };
    const arcIdle = (s) => { const tag = ++s.gen; if (GP.FX.arcAlways && !board) return; K.after(2000, () => { if (tag === s.gen && !s.reloading) arcA.to(0, 300, "outQuad"); }); };
    const setArc = (ms = 60) => {
      const s = gun(), G = GP.GUNS[s.g];
      arcF.to(G.utility ? 1 : s.ammo / G.mag, ms, "outQuad");
      arcLow.to(!G.utility && s.ammo <= lowAt(G) ? 1 : 0, 120, "outQuad");
      if (ticksOn) {   // ticks for a gun with a magazine; the utility (grenade / RPG) keeps the live solid ink arc
        if (G.utility) { if (tickN) buildTicks(0); tickA.set(0); fillA.to(1, 100, "outQuad"); }
        else { if (tickN !== G.mag) buildTicks(G.mag); litN = s.ammo; if (!s.reloading) { tickA.set(1); fillA.set(0); } }
      }
    };

    // M1 clock: one tick a second, the new number replaces the old at once (like the video); ClockRoll = the live 0.2 s roll.
    // Live colours kept: yellow from 1:00, red from 0:10
    ui.clock = (t, text, secLeft) => at(t, () => {
      clockA.set(clockB.text || clockA.text); clockB.set(text);
      const col = secLeft == null ? "#fff" : secLeft <= 10 ? GP.C.clockRed : secLeft <= 60 ? GP.C.clockYellow : "#fff";
      clockA.color(col); clockB.color(col);
      if (GP.FX.clockRoll) { roll.set(0); roll.to(1, 200, "outCubic"); } else roll.set(1);
    });
    ui.clockRun = (t, fromSec, n) => { for (let i = 0; i <= n; i++) { const s = fromSec - i; ui.clock(t + i, `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`, s); } };
    ui.mode = (t, text) => at(t, () => { if (modeT) modeT.set(text); });
    // M2 team points (live S2: the number punches x1.38 with a wobble, the splat squashes and flashes)
    ui.points = (t, side, value) => at(t, () => {
      const [tx, pv, sv, sy] = side === "L" ? [ptsL, pL, pLs, pLy] : [ptsR, pR, pRs, pRy];
      tx.set(value); pv.set(1); pv.to(1.38, 120, "outQuad", 150); pv.to(1, 240, "outBack", 270);
      sv.set(1.08); sv.to(1, 300, "outBack"); sy.set(0.88); sy.to(1, 360, "outBack");
    });
    // M3 kill counter (live punch)
    ui.tag = (t, kills, streak) => at(t, () => {
      tagN.set(kills); tagP.set(1.25); tagP.to(1, 220, "outBack");
      if (streak != null) { tagS.set(`${streak} Streak`); tagSP.set(1.2); tagSP.to(1, 240, "outBack"); }
    });

    // M4 health: a hit changes the number at once; the lost part of the bar flashes white for 0.3 s, then shows the red
    // missing-health behind it (red stays until regen fills it back: 1.3 s after the last hit, 44 HP/s, live rules);
    // E1 = the red edge flash; the board's overheal (blue strip, cyan flash) only if overheal ever exists
    const hpFrac = (v) => Math.min(v, hp.max) / hp.max;
    const overFrac = (v) => (v > hp.max ? (v - hp.max) / v : 0);
    ui.hpSet = (t, v) => at(t, () => { hp.v = v; hpText.set(Math.round(v)); hp.frac.set(hpFrac(v)); hp.over.set(overFrac(v)); });
    const startRegen = () => {
      const tag = ++hp.regenTag;
      K.after(GP.RULES.regenDelay * 1000, () => {
        const tick = () => {
          if (tag !== hp.regenTag || hp.v >= hp.max || hp.v <= 0 || ui.noRegen) return;
          hp.v = Math.min(hp.max, hp.v + GP.RULES.regenRate * 0.1); hpText.set(Math.round(hp.v));
          hp.frac.to(hpFrac(hp.v), 100, "linear");
          K.after(100, tick);
        };
        tick();
      });
    };
    ui.damage = (t, dmg) => at(t, () => {
      const before = hp.v, after = Math.max(0, before - dmg);
      const onOver = before > hp.max;
      hp.v = after; hpText.set(Math.round(after)); hp.over.set(overFrac(after));
      const f0 = hpFrac(before), f1 = hpFrac(after);
      hp.frac.set(f1);
      if (f1 < f0) { hp.flashL = f1; hp.flashR = f0; hp.flashA.set(1); hp.flashA.to(1, 300, "linear"); hp.flashA.to(0, 110, "inQuad", 300); }
      vigCyan = onOver && after >= hp.max;
      vigA.to(1, 50, "outQuad"); vigA.to(1, 120, "linear", 50); vigA.to(0, 260, "outQuad", 170);
      kick.play((p) => Math.sin(p * Math.PI) * 4, 160);
      startRegen();
    });
    ui.heal = (t, amount) => at(t, () => {   // overheal from a buff (only if overheal is added: PLAN §8)
      const before = hp.v, after = before + amount; hp.v = after; hp.regenTag++;
      const cnt = K.val(before); cnt.to(after, 300, "outQuad");
      for (let i = 1; i <= 9; i++) K.after(i * 33, () => hpText.set(Math.round(cnt.v)));
      K.after(320, () => hpText.set(Math.round(after)));
      hp.frac.to(hpFrac(after), 300, "outQuad"); hp.over.to(overFrac(after), 300, "outQuad");
      hp.pop.set(1.12); hp.pop.to(1, 240, "outBack");
    });

    // M6 shot: the count and the card badge drop by one (no punch, like the video), the arc shortens, the lines bloom
    // M6b top-up (live): 0.5 s after the last shot the gun in hand gains a round every reload / magazine s
    const topUp = (s) => {
      const G = GP.GUNS[s.g], tag = s.gen;
      K.after(GP.RULES.topUpDelay * 1000, () => {
        const step = () => {
          if (!GP.FX.topUp || tag !== s.gen || s !== gun() || s.reloading || s.ammo <= 0 || s.ammo >= G.mag) return;
          s.ammo++; s.badge.set(s.ammo); setAmmoText(); setArc(40);
          K.after((G.reload / G.mag) * 1000, step);
        };
        step();
      });
    };
    ui.fire = (t, n, every = 0.1) => {
      for (let i = 0; i < n; i++) at(t + i * every, () => {
        const s = gun(), G = GP.GUNS[s.g];
        if (G.utility || s.reloading || s.ammo <= 0) return;
        s.ammo--; s.badge.set(s.ammo); setAmmoText(); setArc(); showArc();
        bloom.to(Math.min(0.12, bloom.v + 0.04), 40, "outQuad"); bloom.to(0, 260, "outQuad", 60);
        dotS.set(1.25); dotS.to(1, 80, "outQuad"); ringS.set(1.03); ringS.to(1, 100, "outQuad");
        kick.play((p) => Math.sin(p * Math.PI) * 1.6, 90);
        arcIdle(s);
        if (s.ammo === 0) ui._empty(); else topUp(s);
      });
    };
    // M7 empty: every tick of the bar dim, flashing pink once (0.45 s); the card goes dark, the icon greys; the auto reload starts
    // 0.2 s later (live AutoReloadDelay)
    ui._empty = () => {
      const s = gun(); s.emptyA.set(1); s.reloadP.set(0); s.grey.set(1);
      emptyFlash.set(1); emptyFlash.to(0, 450, "outQuad");
      if (ui.autoReload !== false) { const tag = s.gen; K.after(GP.RULES.autoReloadDelay * 1000, () => { if (tag === s.gen && s.ammo === 0 && s === gun()) ui._reload(s); }); }
    };
    // M8 reload: the dark card recedes from the bottom up over the gun's reload time (linear); the arc rises to 0.82 by the
    // end (live), M9 then the count is full at once and the icon flashes to a light silhouette that fades back in 0.5 s
    ui._reload = (s) => {
      if (s.reloading) return;
      const G = GP.GUNS[s.g]; s.reloading = true; const tag = ++s.gen;
      s.emptyA.set(1); s.grey.set(1);
      s.reloadP.set(0); s.reloadP.to(1, G.reload * 1000, "linear");
      if (s === gun()) { showArc(); if (ticksOn) { tickA.to(0, 80, "outQuad"); fillA.set(1); arcF.set(0); arcF.to(1, G.reload * 1000, "linear"); } else arcF.to(0.82, G.reload * 1000, "linear"); }
      if (s !== gun()) s.spinA.to(1, 120, "outQuad");
      K.after(G.reload * 1000, () => {
        if (tag !== s.gen) return;   // cancelled by a switch (live rule)
        s.reloading = false; s.ammo = G.mag; s.badge.set(G.mag);
        s.emptyA.set(0); s.reloadP.set(0); s.grey.set(0); s.spinA.to(0, 150, "outQuad");
        s.ghostA.set(1); s.ghostA.to(1, 120, "linear"); s.ghostA.to(0, 500, "outQuad", 120);
        if (s === gun()) { setAmmoText(); setArc(150); arcIdle(s); if (ticksOn) { tickPop.set(1.06); tickPop.to(1, 220, "outQuad"); } }
      });
    };
    ui.reload = (t) => at(t, () => { const s = gun(), G = GP.GUNS[s.g]; if (!G.utility && s.ammo < G.mag) ui._reload(s); });
    // M10 switch: name + count change at once; the new card grows to the selected size and the old one shrinks (0.12 s Quad
    // Out). Live rule: a switch cancels a running reload (the empty card stays dark until the gun is back in hand, then it
    // auto-reloads); GP.FX.holsterReload = the video's rule (keeps reloading, spinning badge on the card)
    ui.switchTo = (t, i) => at(t, () => {
      if (i === cur) return;
      const o = slots[cur], n = slots[i];
      o.s.to(SMALL, 120, "outQuad"); o.selA.to(0, 80, "outQuad");
      n.s.to(1, 120, "outQuad"); n.selA.to(1, 80, "outQuad");
      if (GP.FX.holsterReload) {
        if (!o.reloading && o.ammo === 0) ui._reload(o);
        if (o.reloading) o.spinA.to(1, 120, "outQuad");
      } else if (o.reloading) { o.reloading = false; o.gen++; o.reloadP.set(0); }
      o.gen++;
      cur = i; setAmmoText();
      if (n.reloading) {
        n.spinA.to(0, 100, "outQuad"); showArc();
        if (ticksOn) { if (tickN !== GP.GUNS[n.g].mag) buildTicks(GP.GUNS[n.g].mag); litN = 0; tickA.set(0); fillA.set(1); arcF.set(n.reloadP.v); arcF.to(1, (1 - n.reloadP.v) * GP.GUNS[n.g].reload * 1000, "linear"); }
        else arcF.set(n.reloadP.v * 0.82);
      }
      else { setArc(120); if (!GP.GUNS[n.g].utility) { showArc(); arcIdle(n); } else if (!(GP.FX.arcAlways && !board)) arcA.to(0, 150, "outQuad"); }
      if (!n.reloading && n.ammo === 0 && ui.autoReload !== false) { const tag = n.gen; K.after(GP.RULES.autoReloadDelay * 1000, () => { if (tag === n.gen && n === gun() && n.ammo === 0) ui._reload(n); }); }
    });
    // M11 the F pill (live F = Quick Melee): punches like the key pills (live H8) and refills over the 0.9 s melee cooldown
    ui.quick = (t, cd = 0.9) => at(t, () => { quP.set(1.1); quP.to(1, 220, "outBack"); quF.set(1); quF.to(0, 300, "outQuad"); quC.set(1); quC.to(0, cd * 1000, "linear"); });

    // M12 crosshair hit (live NewCrossHair): hit = lines pinch 14 % (0.05 in / 0.11 out), ring flashes, white;
    // headshot = gold, dot x1.7; splat = the lines close to a diamond (0.09 in, 0.22 hold, 0.33 back), ring x1.3, red
    ui.hitMarker = (t, kind = "hit") => at(t, () => {
      ringFlash.set(1); ringFlash.to(0, 200, "outQuad");
      if (kind === "splat") {
        pinch.to(0.7, 90, "outQuad"); pinch.to(0, 330, "outBack", 310); tintCol = GP.C.hitRed; tint.set(1); tint.to(1, 450, "linear"); tint.to(0, 250, "outQuad", 450);
        ringS.set(1.3); ringS.to(1, 300, "outQuad"); dotS.set(1.4); dotS.to(1, 300, "outQuad");
      } else {
        pinch.to(0.14, 50, "outQuad"); pinch.to(0, 110, "outQuad", 50);
        tintCol = kind === "head" ? GP.C.hitGold : "#ffffff"; tint.set(1); tint.to(1, kind === "head" ? 250 : 100, "linear"); tint.to(0, kind === "head" ? 200 : 150, "outQuad", kind === "head" ? 250 : 100);
        if (kind === "head") { dotS.set(1.7); dotS.to(1, 220, "outQuad"); }
      }
    });

    // damage numbers, round 3 (the user: "Change the damage for shooting an enemy to be the same font as everything within the
    // frame Lucky Guy (Have the animation and color be the same as within the video)"): ONE running total per enemy in Luckiest
    // Guy above-right of the head (pinned where it died), coloured by the latest hit: body = pink, headshot = cream -> yellow
    // (the video: +12 body hits pink, +24 headshots cream). Each hit pops it x1.25 (0.03 s up, 0.12 s back) with a white flash
    // (held 0.05 s, out 0.08 s); 0.15 s after the last hit it settles to x0.65 (0.25 s) while its fill deepens (0.35 s from
    // +0.12 s); it stays 1.5 s after the last hit, then fades 0.2 s. No tilt, no stack (video 2:01-2:35, PLAN §5c)
    const hx = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16));
    const mixH = (a, b, p) => { const A = hx(a), B = hx(b); return "#" + A.map((v, i) => Math.round(v + (B[i] - v) * K.clamp(p)).toString(16).padStart(2, "0")).join(""); };
    const DMGC = { body: [GP.C.bodyLight, GP.C.bodyAged, GP.C.bodyDeep, GP.C.bodyLine], head: [GP.C.headLight, GP.C.headAged, GP.C.headDeep, GP.C.headLine] };
    let run = null;
    const dmgVideo = (value, kind) => {
      if (!run || run.done || run.killed) {
        const n = T(nums, { x: 1006, y: 440, text: "", cls: "lg", size: 48, grad: "linear-gradient(#fff,#fff)", stroke: GP.C.bodyLine, sw: 3 });
        n.inner.style.transformOrigin = "0% 100%";
        const me = { n, total: 0, kind: "body", s: K.val(1), k: K.val(1), white: K.val(0), age: K.val(0), a: K.val(1), tag: 0, done: false, killed: false };
        K.onRender(() => {
          const c = DMGC[me.kind];
          const f1 = mixH(mixH(c[0], c[1], me.age.v), "#ffffff", me.white.v), f2 = mixH(c[2], "#ffffff", me.white.v * 0.6);
          me.n.fi.style.backgroundImage = `linear-gradient(225deg, ${f1} 42%, ${f2} 100%)`;
          me.n.st.style.webkitTextStroke = `6px ${c[3]}`;
          me.n.inner.style.transform = `scale(${me.s.v * me.k.v})`; me.n.el.style.opacity = me.a.v;
        });
        run = me;
      }
      const me = run;
      me.total += value; me.kind = kind === "head" || kind === "killHead" ? "head" : "body"; me.n.set(me.total);
      me.s.set(1); me.s.to(1.25, 30, "outQuad"); me.s.to(1, 120, "outQuad", 30);
      me.white.set(1); me.white.to(0, 80, "outQuad", 50);
      me.age.set(0); me.age.to(1, 350, "linear", 120);
      me.k.set(1); me.k.to(0.65, 250, "outQuad", 150);
      if (kind === "kill" || kind === "killHead") me.killed = true;
      const tag = ++me.tag;
      K.after(1500, () => { if (tag !== me.tag) return; me.a.to(0, 200, "outQuad"); me.done = true; });
    };
    ui.dmgNumber = (t, value, kind = "body") => at(t, () => { if ((opts.dmgLook || GP.DMG.look) === "Video") dmgVideo(value, kind); else dmgPop(value, kind === "killHead" ? "kill" : kind); });
    // the live "Pop" look until round 3 (rollback): stacked beside the enemy's shoulder (max 3), x1.2 pop, 2.4 s hold, rising fade
    let stack = [], stackTimer = 0;
    const dmgPop = (value, kind = "body") => {
      const col = kind === "head" ? GP.C.numHead : kind === "kill" ? GP.C.numKill : GP.C.numBody;
      const n = T(nums, { x: 1004, y: 470, text: value, cls: "fo", size: 58, fill: col, stroke: "rgba(0,0,0,.35)", sw: 1.5 });
      n.el.style.transform = "rotate(-8deg)"; n.inner.style.transformOrigin = "0% 100%";
      const st = { n, s: K.val(stack.length ? 1.15 : 1.2), up: K.val(0), a: K.val(1), rise: K.val(0) };
      st.s.to(1, 160, "outQuad");
      stack.forEach((o) => o.up.to(o.up.b + 1, 90, "outQuad"));
      stack.unshift(st); if (stack.length > 3) { const old = stack.pop(); old.a.to(0, 120, "outQuad"); }
      const tag = ++stackTimer;
      K.after(2400, () => { if (tag !== stackTimer) return; for (const o of stack) { o.a.to(0, 300, "outQuad"); o.rise.to(-30, 300, "outQuad"); } stack = []; });
      K.onRender(() => { n.inner.style.transform = `translate(${st.up.v * 0.55 * 46}px, ${-st.up.v * 1.15 * 46 + st.rise.v}px) scale(${st.s.v})`; n.el.style.opacity = st.a.v; });
    };
    ui.enemy = {
      show: (t) => at(t, () => { dmA.set(0); dmS.set(0.9); dmA.to(1, 200, "outQuad"); dmS.to(1, 220, "outQuad"); }),
      hit: (t) => at(t, () => { dmHit.set(0.7); dmHit.to(0, 200, "outQuad"); }),
      splat: (t) => at(t, () => { dmS.to(1.15, 90, "outQuad"); dmA.to(0, 200, "outQuad", 60); }),
    };
    // a burst at the enemy: shots + hit reactions + numbers (every hitEvery-th shot lands)
    ui.burst = (t, n, every, dmg, opts2 = {}) => {
      ui.fire(t, n, every);
      for (let i = 0; i < n; i++) {
        const tt = t + i * every + 0.03, last = i === n - 1;
        if (opts2.hitEvery && i % opts2.hitEvery !== 0 && !(last && opts2.kill)) continue;
        const kindN = last && opts2.kill ? (opts2.killHead ? "killHead" : "kill") : opts2.headAt === i ? "head" : "body";
        ui.enemy.hit(tt); ui.hitMarker(tt, last && opts2.kill ? "splat" : kindN === "head" ? "head" : "hit"); ui.dmgNumber(tt, last && opts2.kill ? (opts2.killDmg || dmg) : kindN === "head" ? Math.round(dmg * 1.5) : dmg, kindN);
      }
      if (opts2.kill) ui.enemy.splat(t + (n - 1) * every + 0.05);
    };

    // M13 abilities (live, unchanged): on use the liquid floods the card in 0.18 s, drains with the cooldown, the count
    // stamps x1.35 each second, the card dips 0.93 -> 1.06 -> 1 on the use; when ready a shine sweeps it
    ui.ability = (t, i, cd) => at(t, () => {
      const c = abCards[i];
      c.f.set(0); c.f.to(1, 180, "outCubic"); c.f.to(0, cd * 1000, "linear", 180);
      c.dip.set(0.93); c.dip.to(1.06, 120, "outQuad"); c.dip.to(1, 160, "outQuad", 120);
      for (let s = 0; s < cd; s++) K.after(180 + s * 1000, () => { c.num.set(cd - s); c.numS.set(1.35); c.numS.to(1, 200, "outQuad"); });
      K.after(180 + cd * 1000, () => { c.sh.set(0); c.sh.to(1, 420, "outQuad"); c.dip.set(1.06); c.dip.to(1, 260, "outBack"); });
    });

    // M15 kill feed row: the whole row slides in 40 px from the left + fades in, 0.3 s Cubic Out (the video's pill); older
    // rows step up one row (0.2 s); 4 rows (the board), a 5th pushes the oldest out; a row leaves after 8 s (live): slides
    // 40.5 px left and fades over 0.3 s
    const ROWT = {
      L: { src: "kill1.png", ix: 28, iw: 282, ih: 38, ax: 50.8, as: 21, vx: 212.9, vs: 17.6 },
      S: { src: "kill2.png", ix: 28, iw: 270, ih: 39, ax: 52.7, as: 19.6, vx: 173.7, vs: 19.9 },
      SL: { src: "kill4.png", ix: 27, iw: 297, ih: 39, ax: 51, as: 19.6, vx: 167.4, vs: 21.3 },
    };
    let rows = [];
    const leaveRow = (me) => { me.x.to(-40.5, 300, "inQuad"); me.al.to(0, 300, "outQuad"); };
    ui.killRow = (t, a, aCol, v, vCol, life = 8) => at(t, () => {
      const R = a.length > 9 ? ROWT.L : v.length > 9 ? ROWT.SL : ROWT.S;
      const r = div(kfBox, 0, 0, 1920, 1080); const y = K.val(0), x = K.val(-40), al = K.val(0);
      img(r, R.src, R.ix, 873, R.iw, R.ih);
      T(r, { x: R.ax, y: 886.7, text: a, size: R.as, fill: aCol });
      T(r, { x: R.vx, y: 886.6, text: v, size: R.vs, fill: vCol });
      rows.forEach((o) => o.y.to(o.y.b - 35.7, 200, "outCubic"));
      const me = { r, y, x, al }; rows.push(me);
      if (rows.length > 4) { const o = rows.shift(); leaveRow(o); }
      x.to(0, 300, "outCubic"); al.to(1, 300, "outCubic");
      K.after(life * 1000, () => { if (rows.includes(me)) { rows = rows.filter((o) => o !== me); leaveRow(me); } });
      K.onRender(() => { r.style.transform = `translate(${me.x.v}px, ${me.y.v}px)`; r.style.opacity = me.al.v; });
    });
    ui.killRowsStatic = () => {
      const data = [["kill1.png", 28, 766, 282, 38, "Eva_cookie24", GP.C.cyan, 50.8, 778.7, 21, "Ottolu12", "#ff3d6e", 212.9, 779.9, 17.6],
        ["kill2.png", 28, 801, 270, 39, "LiamBorn", GP.C.yellow, 52.7, 814.7, 19.6, "bot_jeams", GP.C.cyan, 173.7, 814.6, 19.9],
        ["kill3.png", 27, 837, 283, 39, "Eva_cookie24", GP.C.cyan, 49.8, 850.2, 21, "Ottolu12", "#ff3d6e", 212.3, 851.5, 17.4],
        ["kill4.png", 27, 873, 297, 39, "LiamBorn", GP.C.yellow, 51, 886.8, 19.6, "Eva_cookie24", GP.C.cyan, 167.4, 886, 21.3]];
      for (const d of data) {
        const r = div(kfBox, 0, 0, 1920, 1080); img(r, d[0], d[1], d[2], d[3], d[4]);
        T(r, { x: d[7], y: d[8], text: d[5], size: d[9], fill: d[6] }); T(r, { x: d[12], y: d[13], text: d[10], size: d[14], fill: d[11] });
        const me = { r, y: K.val(0), x: K.val(0), al: K.val(1) }; rows.push(me);
        K.onRender(() => { r.style.transform = `translate(${me.x.v}px, ${me.y.v}px)`; r.style.opacity = me.al.v; });
      }
    };
    ui.clearKillRows = (t) => at(t, () => { for (const o of rows) leaveRow(o); rows = []; });

    // XP feed line (live Final.XPFeed): pops in, the coin amount counts up in gold then turns white, older lines spring up
    // one line (0.12 s), each lives 3 s then fades 0.3 s; 4 lines at most
    let xps = [];
    ui.xpLine = (t, kind, amount, label) => at(t, () => {
      const r = div(xpWrap, 0, 0, 1920, 1080);
      const iconSrc = kind === "head" ? "xp_head_icon.png" : "xp_kill_icon.png";
      const text = `[+${amount} Coins] ${label}`;
      const textX = 960 + 18;
      const tx = T(r, { x: textX, y: 861, text, size: 21.6, grad: "linear-gradient(180deg,#fff,#f1e2d8)", stroke: "rgba(0,0,0,.28)", sw: 1, shadow: "0 1.8px 0 rgba(0,0,0,.42)", align: "center" });
      const ic = img(r, iconSrc, 0, 846, kind === "head" ? 42 : 46, 42);
      const me = { r, up: K.val(0), s: K.val(0.6), a: K.val(0), tx, ic, gold: K.val(1) };
      xps.forEach((o) => o.up.to(o.up.b + 1, 120, "outQuad"));
      xps.push(me); if (xps.length > 4) { const o = xps.shift(); o.a.to(0, 150, "outQuad"); }
      me.s.to(1, 200, "outBack"); me.a.to(1, 100, "outQuad"); me.gold.to(0, 200, "linear", 300);
      const cnt = K.val(0); cnt.to(amount, 300, "outQuad");
      for (let i = 1; i <= 9; i++) K.after(i * 33, () => tx.set(`[+${Math.round(cnt.v)} Coins] ${label}`));
      K.after(320, () => tx.set(text));
      K.after(3000, () => { me.a.to(0, 300, "outQuad"); xps = xps.filter((o) => o !== me); });
      K.onRender(() => {
        const w = tx.fi.offsetWidth; ic.style.left = (textX - w / 2 - 44) + "px";
        r.style.transform = `translateY(${-me.up.v * 35.5}px)`; r.style.opacity = me.a.v;
        tx.inner.style.transform = `scale(${me.s.v})`; ic.style.transform = `scale(${me.s.v})`;
        tx.fi.style.backgroundImage = me.gold.v > 0.02 ? `linear-gradient(180deg, ${K.mix("#ffffff", "#ffd43a", me.gold.v)}, ${K.mix("#f1e2d8", "#f5a623", me.gold.v)})` : "linear-gradient(180deg,#fff,#f1e2d8)";
      });
    });
    ui.xpStatic = () => {   // the two lines at rest: the board's copy before the picks, the live payouts after (+5 Kill, +3 Headshot)
      const a = div(xpWrap, 0, 0, 1920, 1080);
      const lines = [["xp_kill_icon.png", 46, 985, 825, 21.7, board ? "[+75 Coins] Kill" : "[+5 Coins] Kill", 47], ["xp_head_icon.png", 42, 981.5, 861, 21.4, board ? "[+25 Coins] Headshot" : "[+3 Coins] Headshot", 49]];
      for (const [src, iw, cx, ty, fs, text, back] of lines) {
        const ic = img(a, src, 0, ty - 15, iw, 42);
        const tx = T(a, { x: cx, y: ty, text, size: fs, grad: "linear-gradient(180deg,#fff,#f1e2d8)", stroke: "rgba(0,0,0,.28)", sw: 1, shadow: "0 1.8px 0 rgba(0,0,0,.42)", align: "center" });
        K.onRender(() => { ic.style.left = (cx - tx.fi.offsetWidth / 2 - back) + "px"; });
      }
    };

    // M16-M18 round end in Duels (video 2:41.93): everything lands on one frame; WON slams from x2.4 to x1 in 0.14 s (Quad In)
    // while ROUND fades in (0.1 s at +0.12 s); E3 the green edge glow holds 0.25 s then fades linearly over 1.4 s; E4 the
    // speed lines and streaks push outward (x1 -> x1.06) and fade in 0.6 s. LOST = the same slam in red, no flash
    const GRAD = { won: "linear-gradient(180deg, #5efbc2, #45d2f6)", lost: "linear-gradient(180deg, #ff9aa8, #f83f54)", draw: "linear-gradient(180deg, #f2f3f5, #a3a8b5)", point: "linear-gradient(180deg, #5efbc2, #45d2f6)" };
    const STROKE = { won: "#0e4c4e", lost: "#5c1322", draw: "#2b2f38", point: "#0e4c4e" };
    const styleBig = (k) => { annBig.fi.style.backgroundImage = GRAD[k]; annBig.st.style.webkitTextStroke = `13px ${STROKE[k]}`; annBig.el.style.filter = `drop-shadow(1.5px 4.5px 0 ${STROKE[k]})`; };
    ui.hideAnnounce = (t) => at(t, () => { annA.set(0); });
    ui.roundEnd = (t, result = "won", flash = true) => at(t, () => {
      annSmall.set("ROUND"); annBig.set(result === "won" ? "WON" : result === "lost" ? "LOST" : "DRAW"); styleBig(result);
      annA.set(1); annS.set(2.4); annS.to(1, 140, "inQuad"); annSmallA.set(0); annSmallA.to(1, 100, "outQuad", 120);
      if (flash && result === "won") {
        glowA.set(1); glowA.to(1, 250, "linear"); glowA.to(0, 1400, "linear", 250);
        linesA.set(0.9); linesA.to(0, 800, "outQuad", 100);
        streakA.set(1); streakS.set(1); streakS.to(1.06, 600, "outQuad"); streakA.to(0, 600, "inQuad", 80);
      }
    });
    ui.roundWon = (t, flash = true) => ui.roundEnd(t, "won", flash);
    // M19 match point: MATCH small + POINT big, x1.3 -> 1 in 0.15 s Back Out, holds, fades 0.3 s
    ui.matchPoint = (t, hold = 2.6) => at(t, () => {
      annSmall.set("MATCH"); annBig.set("POINT"); styleBig("point");
      annA.set(1); annS.set(1.3); annS.to(1, 150, "outBack"); annSmallA.set(0); annSmallA.to(1, 120, "outQuad");
      K.after(hold * 1000, () => annA.to(0, 300, "outQuad"));
    });
    ui.announceOut = (t, ms = 300) => at(t, () => annA.to(0, ms, "outQuad"));
    // between rounds: the live SPAWN splat wipe (stand-in)
    ui.wipeOpen = (t, open = 0.55) => {
      at(0, () => { wipeA.set(1); wipeHole.set(0); });
      at(t, () => { wipeHole.set(0.02); wipeHole.to(1, open * 1000, "inCubic"); });
      at(t + open, () => { wipeA.set(0); });
    };
    ui.wipe = (t, cover = 0.45, hold = 0.35, open = 0.55) => {
      at(t, () => { wipeHole.set(0); wipeA.set(0); wipeA.to(1, cover * 1000, "outQuad"); });
      at(t + cover + hold, () => { wipeHole.set(0.02); wipeHole.to(1, open * 1000, "inCubic"); });
      at(t + cover + hold + open, () => { wipeA.set(0); });
    };

    // the board exactly as drawn (Figma comparison): 4 in the count next to an empty card, 180 HP, cooldowns 7 / 10 / 4
    ui.boardState = () => {
      slots[0].ammo = 4; slots[0].badge.set(board ? 0 : 4); setAmmoText(); arcF.set(1);
      if (board) { slots[0].emptyA.set(1); slots[0].grey.set(1); }
      hp.v = 180; hpText.set(180); hp.frac.set(0.9);
      if (board) { hp.flashL = 0.9; hp.flashR = 0.936; hp.flashA.set(1); }
      abCards[0].f.set(0.74); abCards[0].num.set(7); abCards[1].f.set(1); abCards[1].num.set(10); if (board) { abCards[2].f.set(0.59); abCards[2].num.set(4); }
      ui.killRowsStatic(); ui.xpStatic();
    };
    ui.setAmmo = (n, slot = cur) => { const s = slots[slot]; s.gen++; s.reloading = false; s.ammo = n; s.badge.set(n); if (slot === cur) { setAmmoText(); setArc(0); } };
    ui.emptyNow = (t) => at(t, () => { const s = gun(); s.ammo = 0; s.badge.set(0); setAmmoText(); setArc(0); s.emptyA.set(1); s.grey.set(1); showArc(); });
    ui.cam = (t, dx, dy, ms) => at(t, () => { camX.to(dx, ms, "inOutCubic"); camY.to(dy, ms, "inOutCubic"); });
    setAmmoText(); setArc(0);   // the count starts as the held gun's magazine (the board's "4" is only boardState)
    return ui;
  };
})();
