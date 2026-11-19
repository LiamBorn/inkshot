// SettingsNew preview engine (roblox-ui-motion-plan, 2026-11-18). Draws the user's five NewInkShot Settings boards
// (Splatoon UI › NewInkShot: General 2400:367, Visuals 2400:728, Keybinds 2400:1131, Crosshair 2400:1386, Audio 2400:1602)
// from their own geometry (preview/boards.js, window-relative px), the exported Figma art (close X, trash, squares, status
// line, baseplate) and Roblox's fonts. SN.build(parent, { kind, W, H, tab }) returns a ui; every motion of PLAN.md §5 (M#)
// is a call on it that schedules itself with K.at, and its numbers are the plan's numbers. Switches: SN.FX.
(() => {
  const SN = (window.SN = {});
  const B = window.SNB, CM = B.common;
  const C = (SN.C = Object.assign({}, CM.colors, { tabOff: "#0A0514", tabOffA: 0.42, tabShadow: "#1C0A17", white: "#FFFFFF",
    rimHover: "#FFFFFF", reset: "#353545", sure: "#F5017C", thumb: "#ADACB3" }));
  // effect switches = the Roblox switches in PLAN.md (§5a): ink is OFF on this screen (D4, the 11-17 NewInkShot rule)
  SN.FX = { ink: false, blur: true, squares: true, wipe: true, reset: true, dots: false, grain: false, hideSystems: true }; // dots + grain: removed in your 11-18 copies
  // ★ D14 (chosen 11-18): rows whose system doesn't exist yet stay hidden (kept in Figma with visible = false)
  SN.HIDE = new Set(["AUTO FIRE", "SAFE AREA", "SHOW VERIFIED BADGE", "VISUALIZE SOUND EFFECTS"]);
  // ★ D1 one window spot for every tab (centred), ★ D2 General's divider / info panel spacing for every tab
  SN.L = { divX: 581.4, infoX: 589.1, specInfoX: 581.09, firstRowTop: 145.44, rowPitch: 84.48 };
  const WIN = { w: 1148.83, h: 819.84 };
  const TABKEYS = ["general", "visuals", "keybinds", "crosshair", "audio"];
  SN.TABKEYS = TABKEYS;

  // ---------- live values (PLAN §4, source/code_map.md: the game's fields, ranges, defaults and units, FinalSettings D3) ----------
  const pct = (v) => Math.round(v) + "%";
  SN.VAL = {
    "FIELD OF VIEW": { min: 65, max: 100, step: 1, def: 82, fmt: (v) => String(Math.round(v)) },            // FieldOfView, horizontal °
    "CONTROLLER SENSITIVITY": { min: 0.2, max: 3, step: 0.05, def: 1, fmt: (v) => v.toFixed(2) },            // GamepadSensitivity
    "CONTROLLER DEADZONE": { min: 0, max: 0.5, step: 0.01, def: 0.11, fmt: (v) => v.toFixed(2) },           // 🆕 (today's LookDeadZone)
    "MOUSE SENSITIVITY": { min: 0.2, max: 3, step: 0.05, def: 1, fmt: (v) => v.toFixed(2) },
    "TOUCH SENSITIVITY": { min: 0.2, max: 3, step: 0.05, def: 1, fmt: (v) => v.toFixed(2) },
    "AIM SENSITIVITY": { min: 0.2, max: 3, step: 0.05, def: 1, fmt: (v) => v.toFixed(2) },
    "AIM ZOOM": { min: 0, max: 1, step: 0.05, def: 1, fmt: (v) => v.toFixed(2) },
    "UI SCALE": { min: 80, max: 120, step: 5, def: 100, fmt: pct },
    "DOT SIZE": { min: 0, max: 10, step: 1, def: 3, fmt: (v) => String(Math.round(v)) },
    "LINE WIDTH": { min: 0, max: 10, step: 1, def: 3, fmt: (v) => String(Math.round(v)) },
    "LINE LENGTH": { min: 0, max: 30, step: 1, def: 8, fmt: (v) => String(Math.round(v)) },
    "OUTLINE OPACITY": { min: 0, max: 100, step: 5, def: 80, fmt: pct },
    "MASTER VOLUME": { min: 0, max: 100, step: 5, def: 80, fmt: pct },
    "MUSIC VOLUME": { min: 0, max: 100, step: 5, def: 60, fmt: pct },
    "SOUND EFFECTS VOLUME": { min: 0, max: 100, step: 5, def: 85, fmt: pct },
    "WEAPONS VOLUME": { min: 0, max: 100, step: 5, def: 100, fmt: pct },
    "MOVEMENT VOLUME": { min: 0, max: 100, step: 5, def: 100, fmt: pct },
    "UI SOUNDS": { min: 0, max: 100, step: 5, def: 85, fmt: pct },
  };
  // dropdown options; the first value listed in DEF is the default the videos start from
  SN.DROPS = {
    "SAFE AREA": ["TV ONLY", "CONTROLLER", "ALWAYS"],
    "PREFERRED TEAM COLOR": ["DYNAMIC", "COLOR-BLIND"],
    "DAMAGE MARKER TYPE": ["STACKED", "STATIC", "OFF"],
    "AIM MODE": ["HOLD", "TOGGLE"],
    "CAMERA VIEW": ["1ST PERSON", "3RD PERSON"],
    "PARTY INVITES": ["EVERYONE", "FRIENDS", "NOBODY"],
    "GRAPHICS QUALITY": ["AUTO", "LOW", "MEDIUM", "HIGH"],
    "PARTICLES": ["LOW", "MEDIUM", "HIGH"],
  };
  SN.DEF = { "SAFE AREA": "TV ONLY", "PREFERRED TEAM COLOR": "DYNAMIC", "DAMAGE MARKER TYPE": "STACKED", "AIM MODE": "HOLD",
    "CAMERA VIEW": "1ST PERSON", "PARTY INVITES": "EVERYONE", "GRAPHICS QUALITY": "AUTO", "PARTICLES": "HIGH" };
  // toggles at the game's defaults (frame states where the field is new)
  SN.TOG = { "AUTO FIRE": false, "SCROLL WHEEL EQUIP": true, "TOGGLE MATCH INFO": false, "SHADOWS": true, "REDUCED VIGNETTES": false,
    "SHOW DEATH EFFECTS": true, "SHOW NAMETAGS": true, "SHOW VERIFIED BADGE": true, "OVERRIDE SPECIAL": false, "VISUALIZE SOUND EFFECTS": false,
    "INVERT CAMERA": false, "AIM ASSIST": true, "TOGGLE SQUID": false, "CAMERA SHAKE": true, "SHOW FPS": false, "OUTLINE": true,
    "HIT SOUNDS": true, "MUTE IN BACKGROUND": false };
  // the live rows your frames drop, kept as extra rows below each tab's own rows (FinalSettings D12): [type, title, caption, device]
  SN.EXTRA = {
    general: [["slider", "MOUSE SENSITIVITY", "HOW FAST THE CAMERA TURNS WITH THE MOUSE", "kbm"], ["slider", "TOUCH SENSITIVITY", "HOW FAST THE CAMERA TURNS WHEN YOU DRAG", "touch"],
      ["slider", "AIM SENSITIVITY", "CAMERA SPEED WHILE AIMING"], ["slider", "AIM ZOOM", "HOW FAR AIMING ZOOMS IN"], ["toggle", "INVERT CAMERA", "FLIP UP AND DOWN"],
      ["dropdown", "AIM MODE", "HOLD OR TAP TO AIM", "kbm"], ["toggle", "AIM ASSIST", "HELPS YOUR AIM ON A PAD OR A SCREEN", "padtouch"], ["toggle", "TOGGLE SQUID", "TAP TO SWIM INSTEAD OF HOLDING"],
      ["dropdown", "CAMERA VIEW", "FIRST OR THIRD PERSON IN MATCHES"], ["slider", "UI SCALE", "MAKE THE MENUS AND HUD BIGGER OR SMALLER"], ["dropdown", "PARTY INVITES", "WHO CAN INVITE YOU"]],
    visuals: [["dropdown", "GRAPHICS QUALITY", "AUTO PICKS FOR YOUR DEVICE"], ["dropdown", "PARTICLES", "HOW MANY EFFECT PARTICLES PLAY"], ["toggle", "CAMERA SHAKE", "SHAKE ON HITS AND BLASTS"], ["toggle", "SHOW FPS", "FRAME RATE IN MATCHES"]],
    crosshair: [["slider", "DOT SIZE", "THE CENTRE DOT"], ["slider", "LINE WIDTH", "HOW THICK THE LINES ARE"], ["slider", "LINE LENGTH", "HOW LONG THE LINES ARE"], ["toggle", "OUTLINE", "A DARK EDGE AROUND THE CROSSHAIR"], ["slider", "OUTLINE OPACITY", "HOW STRONG THE EDGE IS"]],
    audio: [["slider", "WEAPONS VOLUME", "SHOTS AND RELOADS"], ["slider", "MOVEMENT VOLUME", "STEPS, JUMPS AND SWIMMING"], ["slider", "UI SOUNDS", "MENU CLICKS AND POP-UPS"], ["toggle", "HIT SOUNDS", "THE DING WHEN YOU HIT SOMEONE"], ["toggle", "MUTE IN BACKGROUND", "SILENT WHEN ROBLOX ISN'T IN FRONT"]],
  };
  SN.DESC = {
    "FIELD OF VIEW": "See more of the arena around you.\nIn first person the game adds 30°.",
    "CONTROLLER SENSITIVITY": "How fast the camera turns with\nthe right stick.",
    "CONTROLLER DEADZONE": "How far the stick moves before\nthe camera turns. Raise it if your\ncamera drifts.",
    "AUTO FIRE": "Your weapon fires on its own while\nyour crosshair is on an enemy.",
    "SCROLL WHEEL EQUIP": "Roll the mouse wheel to switch\nbetween your weapon slots.",
    "TOGGLE MATCH INFO": "When enabled, pressing the Match\nInfo bind toggles the screen. When\ndisabled, hold the bind to keep it\nopen.",
    "SAFE AREA": "When the HUD and menus stay\ninside the TV-safe area: on a TV\nonly, with any controller, or always.",
    "SHADOWS": "Turn off for a big FPS boost.",
    "REDUCED VIGNETTES": "Softens the dark and red edges\nthat show when you're hurt or\nstanding in enemy ink.",
    "SHOW DEATH EFFECTS": "Plays the ink burst when a player\nis splatted.",
    "PREFERRED TEAM COLOR": "Dynamic uses the match's colours.\nColor-blind shows your ink yellow\nand everyone else's blue.",
    "SHOW NAMETAGS": "Names above other players.",
    "SHOW VERIFIED BADGE": "Toggle the visibility of your\nverification badge.",
    "DAMAGE MARKER TYPE": "Stacked shows every hit; Static\nkeeps one running total.",
    "AIM DOWN SIGHTS": "Zoom in for a steadier shot.",
    "JUMP": "Propel your character into the air to\nnavigate obstacles or dodge attacks.",
    "SHOOT": "Fire your weapon.",
    "INSPECT ITEM": "Take a closer look at the weapon\nin your hands.",
    "RELOAD": "Refill your ink tank.",
    "SLIDE": "Slide along the ground while\nrunning.",
    "SLOT 1": "Equip your primary.", "SLOT 2": "Equip your secondary.", "SLOT 3": "Equip your utility.",
    "GRENADE": "Throw your grenade.", "MELEE": "Swing at close range.", "SQUID FORM": "Dive into your ink and swim.",
    "SPECIAL": "Use your special when it's\ncharged.", "EMOTE": "Open the emote wheel.", "MAP": "Open the map.",
    "MATCH INFO": "The scoreboard. Hold it, or tap\nit with TOGGLE MATCH INFO on.", "LOBBY": "Back to the lobby when you're\nsplatted.", "FREE CURSOR": "Free the mouse in a match.",
    "COLOR": "The colour of your crosshair.",
    "OVERRIDE SPECIAL": "When enabled, the special\ncrosshairs will be overridden with\nthe default one.",
    "VISUALIZE SOUND EFFECTS": "Shows markers for footsteps and\nshots you can hear nearby.",
    "MASTER VOLUME": "How loud everything is.",
    "MUSIC VOLUME": "Change how loud the lobby music\nand other songs are",
    "SOUND EFFECTS VOLUME": "How loud shots, splats and the\nmenus are.",
    "MOUSE SENSITIVITY": "How fast the camera turns with\nthe mouse.", "TOUCH SENSITIVITY": "How fast the camera turns when\nyou drag.",
    "AIM SENSITIVITY": "Camera speed while you aim.", "AIM ZOOM": "How far aiming zooms in.", "INVERT CAMERA": "Flip the camera's up and down.",
    "AIM MODE": "Hold to aim, or tap to aim and\ntap again to stop.", "AIM ASSIST": "Slows the crosshair over enemies\non a pad or a touch screen.",
    "TOGGLE SQUID": "Tap to dive and swim instead of\nholding the key.", "CAMERA VIEW": "First or third person in matches.",
    "UI SCALE": "Make the menus and HUD bigger\nor smaller.", "PARTY INVITES": "Who can invite you to a party.",
    "GRAPHICS QUALITY": "Auto picks the best look your\ndevice can run.", "PARTICLES": "How many effect particles play.",
    "CAMERA SHAKE": "Shake the camera on hits and\nblasts.", "SHOW FPS": "Your frame rate, in matches.",
    "DOT SIZE": "The crosshair's centre dot.", "LINE WIDTH": "How thick the crosshair lines are.", "LINE LENGTH": "How long the crosshair lines are.",
    "OUTLINE": "A dark edge around the crosshair.", "OUTLINE OPACITY": "How strong the dark edge is.",
    "WEAPONS VOLUME": "Shots and reloads.", "MOVEMENT VOLUME": "Steps, jumps and swimming.", "UI SOUNDS": "Menu clicks and pop-ups.",
    "HIT SOUNDS": "The ding when you hit someone.", "MUTE IN BACKGROUND": "Silent while Roblox isn't the\nwindow in front.",
    "FIXED ON A CONTROLLER": "Your controller's buttons are set\nby the game. Plug in a keyboard to\nchange key binds.",
  };
  // KEYBINDS: the frame's 8 rows with the live keys (USE ITEM → SHOOT, CTR → LCTRL: copy fixes D10), then the 10 live actions
  // the frame doesn't show; every action keeps its two slots (main / spare)
  SN.KEYS = { "AIM DOWN SIGHTS": ["RMB"], "JUMP": ["SPACE"], "SHOOT": ["LMB"], "INSPECT ITEM": ["V"], "RELOAD": ["R"], "SLIDE": ["C", "LCTRL"], "SLOT 1": ["1"], "SLOT 2": ["2"] };
  SN.RENAME = { "USE ITEM": "SHOOT" };
  SN.MORE_KEYS = [["SLOT 3", ["3"]], ["GRENADE", ["G"]], ["MELEE", ["F"]], ["SQUID FORM", ["LSHIFT", "RSHIFT"]], ["SPECIAL", ["X"]], ["EMOTE", ["B"]],
    ["MAP", ["M"]], ["MATCH INFO", ["TAB"]], ["LOBBY", ["L"]], ["FREE CURSOR", ["LALT"]]];
  SN.PAD = { "AIM DOWN SIGHTS": "L3", "JUMP": "A", "SHOOT": "RT", "INSPECT ITEM": "▼", "RELOAD": "X", "SLIDE": "LB", "SLOT 1": "◀", "SLOT 2": "▲",
    "SLOT 3": "▶", "GRENADE": "B", "MELEE": "R3", "SQUID FORM": "LT", "SPECIAL": "Y", "EMOTE": "▼ HOLD", "MAP": "VIEW", "MATCH INFO": "—", "LOBBY": "—", "FREE CURSOR": "—" };
  SN.SWATCHES = ["#FFFFFF", "#49F365", "#02C3FE", "#FFD21F", "#F5017C", "#FF8A1F", "#B07CFF", "#000000"];

  // ---------- small helpers ----------
  const f2 = (v) => Math.round(v * 100) / 100;
  const pts = (q) => q.map((p) => f2(p[0]) + "," + f2(p[1])).join(" ");
  const bbox = (q) => { const xs = q.map((p) => p[0]), ys = q.map((p) => p[1]); return [Math.min(...xs), Math.min(...ys), Math.max(...xs), Math.max(...ys)]; };
  const shift = (q, dx, dy) => q.map((p) => [p[0] + dx, p[1] + dy]);
  const lerpQ = (a, b, p) => a.map((v, i) => [v[0] + (b[i][0] - v[0]) * p, v[1] + (b[i][1] - v[1]) * p]);
  const N = (parent, x, y, w, h, o) => PU.N(parent, x, y, w, h, o || {});
  let uid = 0;
  const NS = "http://www.w3.org/2000/svg";
  // an <svg> laid over box (window px) whose viewBox is the box, so shapes use window coordinates
  const svgIn = (parent, box, inner) => {
    const d = K.h("div", "sn-svg", parent);
    K.box(d, box[0], box[1], box[2] - box[0], box[3] - box[1]);
    d.innerHTML = `<svg viewBox="${f2(box[0])} ${f2(box[1])} ${f2(box[2] - box[0])} ${f2(box[3] - box[1])}" xmlns="${NS}">${inner}</svg>`;
    return d;
  };
  // ---------- text placed by its INK box (the boards' text boxes are measured glyph boxes) ----------
  const cv = document.createElement("canvas").getContext("2d");
  const FONT = { lg: [400, "LuckiestGuy"], cap: [700, "Builder Sans"], val: [800, "MontserratX"], desc: [400, "MontserratSB"] };
  const fstr = (kind, size) => `${FONT[kind][0]} ${size}px "${FONT[kind][1]}"`;
  const meas = (str, kind, size) => { cv.font = fstr(kind, size); return cv.measureText(str); };
  const inkW = (m) => m.actualBoundingBoxLeft + m.actualBoundingBoxRight;
  // size for a given ink width ("w") or cap height ("h")
  const fitSize = (str, kind, box, mode) => {
    const m = meas(str, kind, 100);
    return mode === "h" ? (100 * (box[3] - box[1])) / (m.actualBoundingBoxAscent + m.actualBoundingBoxDescent) : (100 * (box[2] - box[0])) / inkW(m);
  };
  // place a one-line text so its ink starts at (inkL, inkT); align "c" centres the ink on box's centre
  const T = (parent, str, kind, size, color, box, o = {}) => {
    const n = N(parent, 0, 0, null, null, { cls: "sn-t sn-" + kind, a: o.a == null ? 1 : o.a, origin: o.origin || "0 0" });
    n.e.style.fontSize = size + "px"; n.e.style.color = color;
    if (o.shadow) n.e.style.textShadow = o.shadow;
    n.kind = kind; n.size = size; n.box = box; n.align = o.align || "l";
    n.set = (s, size2) => {
      if (size2) { n.size = size2; n.e.style.fontSize = size2 + "px"; }
      n.e.textContent = s; n.str = s;
      const m = meas(s || "M", kind, n.size), fA = m.fontBoundingBoxAscent, fD = m.fontBoundingBoxDescent;
      const base = (n.size - (fA + fD)) / 2 + fA;
      const iw = inkW(m), ih = m.actualBoundingBoxAscent;
      let L = n.box[0];
      if (n.align === "c") L = (n.box[0] + n.box[2]) / 2 - iw / 2;
      else if (n.align === "r") L = n.box[2] - iw;
      let top = n.box[1];
      if (n.valign === "m") top = (n.box[1] + n.box[3]) / 2 - (m.actualBoundingBoxAscent + m.actualBoundingBoxDescent) / 2;
      n.move(f2(L + m.actualBoundingBoxLeft), f2(top - (base - ih)));
      n.inkW = iw;
      if (o.originCentre) n.e.style.transformOrigin = `${f2(iw / 2 - m.actualBoundingBoxLeft)}px ${f2(base - ih / 2)}px`;
    };
    if (o.valign) n.valign = o.valign;
    n.set(str);
    return n;
  };
  // multi-line description: the frame's line breaks, line height 22.08 at 19.2 px (Montserrat SemiBold)
  const descBlock = (parent, str, size, x, y, color) => {
    const n = N(parent, 0, 0, null, null, { cls: "sn-t sn-desc" });
    n.e.style.fontSize = size + "px"; n.e.style.lineHeight = f2(size * 1.15) + "px"; n.e.style.color = color;
    n.set = (s) => {
      n.e.textContent = s;
      const m = meas("When", "desc", size), lh = size * 1.15, fA = m.fontBoundingBoxAscent, fD = m.fontBoundingBoxDescent;
      const base = (lh - (fA + fD)) / 2 + fA;
      n.move(f2(x + m.actualBoundingBoxLeft), f2(y - (base - m.actualBoundingBoxAscent)));
    };
    n.set(str);
    return n;
  };

  // ---------- the SPAWN splat wipe (UiScreens.OpenWipe) at the 11-06 menu speed (≈ 0.8 s): from the Party Invite engine ----------
  function splatD(n, seed) {
    let s = seed; const r = () => ((s = (s * 16807) % 2147483647) / 2147483647); const p = [];
    for (let i = 0; i < n; i++) { const a = (i / n) * Math.PI * 2; let rr = 0.8 + 0.16 * r(); if (i % 2 === 0) rr += 0.16 + 0.14 * r(); p.push([Math.cos(a) * rr, Math.sin(a) * rr]); }
    const m = (a, b) => [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2];
    let d = `M${m(p[n - 1], p[0]).map((v) => v.toFixed(4)).join(" ")}`;
    for (let i = 0; i < n; i++) { const q = p[i], nx = m(q, p[(i + 1) % n]); d += ` Q${q[0].toFixed(4)} ${q[1].toFixed(4)} ${nx[0].toFixed(4)} ${nx[1].toFixed(4)}`; }
    return d + " Z";
  }
  SN.wipe = (parent, W, H, t0, color = "#9be22d", opts = {}) => {
    const id = "snwipe" + uid++;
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

  // ---------- geometry per device (PLAN §6) ----------
  // returns { k (window scale), x, y (window top-left on the canvas), panelH (rel), phone, touch, pad, closeAt, captions }
  SN.geom = (kind, W, H) => {
    const g = { kind, W, H, touch: kind === "phone" || kind === "tablet", pad: kind === "console", captions: kind !== "phone", panelBottom: WIN.h, closeAt: null };
    if (kind === "phone") {
      // ×0.95, the X beside the tabs, panels cut to the screen height (PLAN §6, D13)
      g.k = 0.95; g.x = (W - 1120.3 * g.k) / 2; g.y = 8 - 61.15 * g.k;
      g.panelBottom = (H - 8 - g.y) / g.k; g.closeAt = [1039.3, (4 - g.y) / g.k];
    } else if (kind === "tablet") {
      g.k = Math.min((W * 0.96) / WIN.w, (H * 0.96) / WIN.h); g.x = (W - WIN.w * g.k) / 2; g.y = (H - WIN.h * g.k) / 2;
    } else if (kind === "console") {
      const base = Math.min(W / 1920, H / 1080); g.k = base * 0.92; g.x = (W - WIN.w * g.k) / 2; g.y = (H - WIN.h * g.k) / 2;
    } else {
      const base = Math.min(W / 1920, H / 1080); g.k = base; g.x = (W - WIN.w * g.k) / 2; g.y = (H - WIN.h * g.k) / 2;
    }
    return g;
  };

  // ---------- one screen ----------
  SN.build = (parent, o = {}) => {
    const kind = o.kind || "pc", W = o.W || K.W, H = o.H || K.H;
    const g = SN.geom(kind, W, H);
    const figma = o.figma ? TABKEYS[o.tab || 0] : null; // compare mode: the board's own window spot + spacing
    const divX = SN.L.divX, infoX = SN.L.infoX;
    const infoDX = infoX - SN.L.specInfoX;
    const ui = { kind, g, W, H, tab: o.tab || 0, rows: [], hover: -1, scroll: K.val(0), map: o.map || ((p) => p) };
    const root = N(parent, 0, 0, W, H); root.e.style.overflow = "hidden"; ui.root = root;
    // world (preview only): the frame's baseplate picture unless a lobby is drawn under us
    if (!o.noWorld) {
      const w = K.h("img", "sn-img", root.e); w.src = "art/background_baseplate.png"; K.box(w, 0, 0, W, H); w.style.objectFit = "cover"; ui.world = w;
      if (SN.FX.blur) { const wb = K.h("img", "sn-img", root.e); wb.src = "art/background_baseplate.png"; K.box(wb, 0, 0, W, H); wb.style.objectFit = "cover"; wb.style.filter = `blur(${f2(6 * Math.min(W / 1920, H / 1080))}px)`; }
    }
    // E1 the squares (your ui-resources overlay): full screen, fades with the screen
    const sq = N(root.e, 0, 0, W, H, { a: o.atRest ? 1 : 0 });
    { const im = K.h("img", "sn-img", sq.e); im.src = "art/overlay_squares.png"; K.box(im, 0, 0, W, H); im.style.objectFit = "cover"; im.style.objectPosition = "100% 100%"; }
    ui.sq = sq;
    // the status line (the match HUD's ServerStatus module, PC / console only: D9)
    const stScale = Math.min(W / 1920, H / 1080);
    const st = N(root.e, W - (1920 - 1462) * stScale, 37 * stScale, 379 * stScale, 22.5 * stScale, { a: o.atRest ? 1 : 0 });
    { const im = K.h("img", "sn-img", st.e); im.src = "art/server_status_2x.png"; K.box(im, 0, 0, 379 * stScale, 22.5 * stScale); }
    if (g.touch) st.e.style.display = "none";
    ui.st = st;
    // the window (scaled as one, AnchorPoint 0.5 / 0.5 in Roblox)
    const winE = N(root.e, f2(g.x), f2(g.y), WIN.w, WIN.h, { origin: "0 0" });
    winE.e.style.transform = `scale(${g.k})`; ui.win = winE;
    const wk = K.val(1), wa = K.val(o.atRest ? 1 : 0);
    K.onRender(() => { winE.e.style.transform = `scale(${(g.k * wk.v).toFixed(5)})`; winE.e.style.opacity = wa.v.toFixed(3); winE.e.style.display = wa.v < 0.003 ? "none" : ""; });
    ui.wk = wk; ui.wa = wa;
    // window scale about its centre (close shrink): keep the centre fixed
    K.onRender(() => { const s = g.k * wk.v; winE.e.style.left = f2(g.x + (WIN.w * (g.k - s)) / 2) + "px"; winE.e.style.top = f2(g.y + (WIN.h * (g.k - s)) / 2) + "px"; });
    const WE = winE.e;
    // shared SVG filters (drop shadows from the boards: value boxes 3.5/3.5 r1 45 %, selected tab 3.8/4.8 r1 45 %)
    const fid = "snf" + uid++;
    { const d = K.h("div", "", WE); d.style.cssText = "position:absolute;width:0;height:0;overflow:hidden";
      d.innerHTML = `<svg width="0" height="0"><defs>
        <filter id="${fid}b" x="-20%" y="-30%" width="150%" height="190%"><feDropShadow dx="3.5" dy="3.5" stdDeviation="0.5" flood-color="#000" flood-opacity="0.45"/></filter>
        <filter id="${fid}t" x="-10%" y="-30%" width="130%" height="190%"><feDropShadow dx="3.8" dy="4.8" stdDeviation="0.5" flood-color="#000" flood-opacity="0.45"/></filter>
        <linearGradient id="${fid}g" x1="0" y1="1" x2="1" y2="0"><stop offset="0" stop-color="${C.greenA}"/><stop offset="1" stop-color="${C.greenB}"/></linearGradient>
      </defs></svg>`; }
    const bs = `url(#${fid}b)`, ts = `url(#${fid}t)`, green = `url(#${fid}g)`;

    // ---------- tab bar ----------
    const tabs = [];
    const tabLayer = N(WE, 0, 0, WIN.w, WIN.h);
    CM.tabs.forEach((T0, i) => {
      // ★ D15: touch has no key binds today, so KEYBINDS leaves the bar there and CROSSHAIR / AUDIO move up one tab (206.4 px)
      if (g.touch && i === 2) { const z = { set() {}, to() {} }; tabs.push({ hidden: true, sel: K.val(0), hs: K.val(1), ps: K.val(1), g: { a: z, dy: z, s: z }, cx: 0, cy: 0, name: T0.name }); return; }
      if (g.touch && i > 2) T0 = { name: T0.name, quad: shift(T0.quad, -206.4, 0), label: [T0.label[0] - 206.4, T0.label[1], T0.label[2] - 206.4, T0.label[3]] };
      const bb = bbox(T0.quad), cx = (bb[0] + bb[2]) / 2, cy = (bb[1] + bb[3]) / 2;
      const tgo = N(tabLayer.e, 0, 0, WIN.w, WIN.h, { origin: `${f2(cx)}px ${f2(cy)}px`, a: o.atRest ? 1 : 0 });
      const tg = N(tgo.e, 0, 0, WIN.w, WIN.h, { origin: `${f2(cx)}px ${f2(cy)}px` });
      const sel = K.val(i === ui.tab ? 1 : 0);
      const off = svgIn(tg.e, [bb[0] - 2, bb[1] - 2, bb[2] + 8, bb[3] + 8], `<polygon points="${pts(T0.quad)}" fill="${C.tabOff}" fill-opacity="${C.tabOffA}"/>`);
      const on = svgIn(tg.e, [bb[0] - 2, bb[1] - 2, bb[2] + 8, bb[3] + 8], `<polygon points="${pts(T0.quad)}" fill="#FFFFFF" filter="${ts}"/>`);
      // dots (ui-resources halftone by Niki): TILE 0.3627 of a 1152 x 288 tile, lattice anchored like the boards
      const ax = T0.quad[0][0] + 24.1, ay = 72.72;
      const ox = ax - 26.1 - 52.2 * Math.ceil((ax - 26.1 - bb[0]) / 52.2), oy = ay - 6.5 - 26.1 * Math.ceil((ay - 6.5 - bb[1]) / 26.1);
      const clipPoly = `polygon(${T0.quad.map((p) => f2(p[0] - bb[0]) + "px " + f2(p[1] - bb[1]) + "px").join(",")})`;
      const dots = (src, alpha) => {
        const d = N(tg.e, bb[0], bb[1], bb[2] - bb[0], bb[3] - bb[1], { a: alpha });
        d.e.style.clipPath = clipPoly; d.e.style.backgroundImage = `url(art/tex/${src})`; d.e.style.backgroundSize = "417.8px 104.5px";
        d.e.style.backgroundPosition = `${f2(ox - bb[0])}px ${f2(oy - bb[1])}px`; d.e.style.backgroundRepeat = "repeat"; return d;
      };
      const dDark = SN.FX.dots ? dots("tex_tab_dots_dark.png", 0.35) : { a: { set() {} } }, dLight = SN.FX.dots ? dots("tex_tab_dots_light.png", 1) : { a: { set() {} } };
      const lab = T0.label;
      const labOff = T(tg.e, T0.name, "lg", fitSize(T0.name, "lg", lab, "w"), "#FFFFFF", lab, { shadow: `2px 2px 0 rgba(28,10,23,.8)` });
      const labOn = T(tg.e, T0.name, "lg", labOff.size, C.navyText, lab, { a: i === ui.tab ? 1 : 0 });
      labOff.a.set(i === ui.tab ? 0 : 1);
      K.onRender(() => {
        const p = sel.v; off.style.opacity = (1 - p).toFixed(3); on.style.opacity = p.toFixed(3);
        dDark.a.set(0.35 * (1 - p)); dLight.a.set(p);
      });
      tabs.push({ g: tgo, sel, bb, cx, cy, name: T0.name, hs: tgo.s, ps: tg.s, labOn, labOff });
    });
    ui.tabs = tabs;
    ui.tabCentre = (i) => () => { const t = tabs[i]; return ui.map([g.x + t.cx * g.k, g.y + t.cy * g.k]); };

    // ---------- panels ----------
    const panelH = g.panelBottom - CM.left[1];
    const leftP = N(WE, CM.left[0], CM.left[1], CM.left[2] - CM.left[0], panelH, { a: o.atRest ? 1 : 0 });
    leftP.e.style.background = "rgba(0,5,27,.45)";
    if (SN.FX.grain) { const gr = K.h("div", "sn-tex", leftP.e); K.box(gr, 0, 0, CM.left[2] - CM.left[0], panelH); gr.style.backgroundImage = "url(art/tex/tex_grain.png)"; gr.style.backgroundSize = "405px 720px"; gr.style.opacity = 0.04; }
    const div = N(WE, divX, CM.divider[1], CM.divider[2] - CM.divider[0], panelH, { a: o.atRest ? 1 : 0 }); div.e.style.background = "rgba(255,255,255,.45)";
    const rightP = N(WE, infoX, CM.right[1], CM.right[2] - CM.right[0], panelH, { a: o.atRest ? 1 : 0 });
    rightP.e.style.background = "rgba(0,5,27,.45)";
    if (SN.FX.grain) { const gr = K.h("div", "sn-tex", rightP.e); K.box(gr, 0, 0, CM.right[2] - CM.right[0], panelH); gr.style.backgroundImage = "url(art/tex/tex_grain.png)"; gr.style.backgroundSize = "405px 720px"; gr.style.opacity = 0.04; }
    ui.leftP = leftP; ui.div = div; ui.rightP = rightP;
    // the list viewport (clips the rows)
    const clipH = g.panelBottom - CM.clip[1];
    const clip = K.h("div", "sn-clip", WE); K.box(clip, CM.clip[0], CM.clip[1], CM.clip[2] - CM.clip[0], clipH);
    const content = N(clip, -CM.clip[0], -CM.clip[1], WIN.w, 2000);
    K.onRender(() => { content.e.style.transform = `translate(0px, ${f2(-ui.scroll.v)}px)`; });
    // the scroll thumb (#ADACB3) when the page is taller than the viewport
    const thumb = N(leftP.e, CM.left[2] - CM.left[0] - 7.68, 0, 7.68, 100); thumb.e.style.background = C.thumb;
    ui.thumb = thumb;

    // ---------- rows ----------
    const KNOB_ON = [[60.96, 0.48], [104.16, -2.88], [98.88, 34.08], [56.88, 34.08]], KNOB_OFF = [[6.0, 4.32], [50.16, 0.48], [53.76, 34.32], [11.28, 34.32]];
    const HOV = [[-4.61, -4.32], [2.4, -4.32], [5.76, 6.72], [-6.24, 6.72]];
    const pages = [];
    // deep copy with every y moved by dy (quads, boxes and points of a row)
    const shiftDeep = (v, dy, key) => {
      if (Array.isArray(v)) {
        if (v.length && Array.isArray(v[0]) && v[0].length === 2 && typeof v[0][0] === "number") return v.map((q) => [q[0], q[1] + dy]);
        if (v.length === 4 && v.every((n) => typeof n === "number")) return [v[0], v[1] + dy, v[2], v[3] + dy];
        if (v.length === 2 && v.every((n) => typeof n === "number")) return [v[0], v[1] + dy];
        return v.map((x) => shiftDeep(x, dy));
      }
      if (v && typeof v === "object") { const o = {}; for (const k in v) o[k] = k === "opt" ? JSON.parse(JSON.stringify(v[k])) : shiftDeep(v[k], dy, k); return o; }
      return v;
    };
    const devOK = (d) => !d || (d === "kbm" ? !g.touch && !g.pad : d === "touch" ? g.touch : d === "padtouch" ? g.touch || g.pad : true);
    const TPL = { slider: B.pages[0].rows[0], toggle: B.pages[0].rows[3], dropdown: B.pages[0].rows[6] };
    const buildPage = (pi) => {
      const P0 = B.pages[pi];
      const layer = N(content.e, 0, 0, WIN.w, WIN.h, { a: pi === ui.tab ? 1 : 0 });
      let rowsSrc = P0.rows.map((r) => Object.assign({}, r, { title: SN.RENAME[r.title] || r.title }));
      if (SN.FX.hideSystems) {
        const gapOf = new Map(); rowsSrc.forEach((r, i) => { if (i) gapOf.set(r, r.face[0][1] - bbox(rowsSrc[i - 1].face)[3]); });
        const vis = rowsSrc.filter((r) => !SN.HIDE.has(r.title));
        let prevB = null;
        rowsSrc = vis.map((r) => { const top = prevB === null ? SN.L.firstRowTop : prevB + gapOf.get(r); const r2 = shiftDeep(r, top - r.face[0][1]); r2.title = r.title; r2.opt = r.opt; prevB = bbox(r2.face)[3]; return r2; });
      }
      {
        if (P0.key === "keybinds") {
          const last = P0.rows[P0.rows.length - 1];
          SN.MORE_KEYS.forEach(([title, keys], j) => {
            const r = shiftDeep(last, SN.L.rowPitch * (j + 1)); r.title = title; r.opt = { keys }; r.extra = true; rowsSrc.push(r);
          });
        } else (SN.EXTRA[P0.key] || []).filter((e) => devOK(e[3])).forEach(([type, title, caption]) => {
          const prev = rowsSrc[rowsSrc.length - 1], tpl = TPL[type];
          const top = bbox(prev.face)[3] + 12.48, dy = top - tpl.face[0][1];
          const r = shiftDeep(tpl, dy); r.title = title; r.caption = caption; r.extra = true; delete r.hover;
          r.opt = type === "toggle" ? { on: !!SN.TOG[title] } : type === "dropdown" ? { value: SN.DEF[title] } : {};
          rowsSrc.push(r);
        });
      }
      // every page starts its first row at the same spot (General's frame shows its list scrolled 25.9 px)
      const off = SN.L.firstRowTop - rowsSrc[0].face[0][1];
      const rows = rowsSrc.map((r0, ri) => buildRow(layer.e, r0, off, pi, ri));
      const lastB = bbox(rows[rows.length - 1].face)[3];
      const contentH = lastB + 17.76 - CM.clip[1];
      pages.push({ layer, rows, key: P0.key, info: P0.info, preview: P0.preview, previewCenter: P0.previewCenter, contentH, off });
    };
    const buildRow = (parent, r0, off, pi, ri) => {
      r0 = Object.assign({}, r0);
      const r = { title: r0.title, type: r0.type, pi, ri };
      const face = shift(r0.face, 0, off), rim = shift(r0.rim, 0, off);
      r.face = face;
      const fb = bbox(face);
      r.g = N(parent, 0, 0, WIN.w, WIN.h, { a: 1 });
      const hov = face.map((p, i) => [p[0] + HOV[i][0], p[1] + HOV[i][1]]);
      let inner = `<polygon points="${pts(face)}" fill="${C.face}"/><polygon points="${pts(rim)}" fill="none" stroke="${C.rim}" stroke-width="2"/>`;
      const box = [fb[0] - 10, fb[1] - 10, fb[2] + 12, fb[3] + 12];
      const sv = svgIn(r.g.e, box, inner);
      const svg = sv.querySelector("svg");
      const add = (html) => { svg.insertAdjacentHTML("beforeend", html); return svg.lastElementChild; };
      // title + caption
      const capOn = g.captions && r0.caption;
      const tb = [r0.titleBox[0], r0.titleBox[1] + off, r0.titleBox[2], r0.titleBox[3] + off];
      const capH0 = tb[3] - tb[1];
      let tSize = fitSize(r0.title, "lg", tb, "w");
      if (r0.extra || SN.RENAME[r0.title] || r0.title !== B.pages[pi].rows[Math.min(ri, B.pages[pi].rows.length - 1)].title) {
        tSize = Math.min(r0.type === "key" ? 26 : 27, fitSize(r0.title, "lg", [0, 0, 300, 0], "w"));
        const ch = meas(r0.title, "lg", tSize).actualBoundingBoxAscent; tb[1] += (capH0 - ch) / 2; tb[3] = tb[1] + ch;
      }
      if (!capOn && r0.caption && r0.type !== "slider") { const h = tb[3] - tb[1], cyF = (fb[1] + fb[3]) / 2; tb[1] = cyF - h / 2; tb[3] = cyF + h / 2; } // phone: titles centred
      if (!capOn && r0.caption && r0.type === "slider") { tb[1] += 8; tb[3] += 8; } // phone: the slider title drops into the caption's room
      r.titleT = T(r.g.e, r0.title, "lg", tSize, "#FFFFFF", tb, { shadow: "0 1.5px 0 rgba(0,0,0,.35)" });
      if (capOn) {
        const cb = [r0.captionBox[0], r0.captionBox[1] + off, r0.captionBox[2], r0.captionBox[3] + off];
        const cs = r0.extra ? Math.min(14.5, fitSize(r0.caption, "cap", [0, 0, 345, 0], "w")) : fitSize(r0.caption, "cap", cb, "w");
        r.capT = T(r.g.e, r0.caption, "cap", cs, C.caption, cb);
      }
      // the control
      if (r0.type === "slider") {
        const s = r0.slider, V = SN.VAL[r0.title];
        const tr = shift(s.track, 0, off), mn = shift(s.minus, 0, off), pl = shift(s.plus, 0, off), vq = shift(s.value, 0, off);
        const mg = [s.minusGlyph[0], s.minusGlyph[1] + off, s.minusGlyph[2], s.minusGlyph[3] + off];
        const [pcx, pcy] = [s.plusC[0], s.plusC[1] + off], a = 7.4, w = 2.45;
        const plusPts = [[pcx - w, pcy - a], [pcx + w, pcy - a], [pcx + w, pcy - w], [pcx + a, pcy - w], [pcx + a, pcy + w], [pcx + w, pcy + w], [pcx + w, pcy + a], [pcx - w, pcy + a], [pcx - w, pcy + w], [pcx - a, pcy + w], [pcx - a, pcy - w], [pcx - w, pcy - w]];
        const gid = fid + "f" + pi + "_" + ri;
        add(`<defs><linearGradient id="${gid}" gradientUnits="userSpaceOnUse" x1="${tr[0][0]}" y1="0" x2="${tr[1][0]}" y2="0"><stop offset="0" stop-color="${C.cyan}"/><stop class="mid" offset="0.9" stop-color="${C.cyan}"/><stop offset="1" stop-color="${C.cyanEnd}"/></linearGradient></defs>`);
        const mBtn = add(`<g><polygon points="${pts(mn)}" fill="${C.white}"/><rect x="${mg[0]}" y="${mg[1]}" width="${f2(mg[2] - mg[0])}" height="${f2(mg[3] - mg[1])}" rx="1.2" fill="${C.glyph}"/></g>`);
        add(`<polygon points="${pts(tr)}" fill="${C.track}"/>`);
        const fill = add(`<polygon fill="url(#${gid})"/>`);
        const pBtn = add(`<g><polygon points="${pts(pl)}" fill="${C.white}"/><polygon points="${pts(plusPts)}" fill="${C.glyph}"/></g>`);
        add(`<polygon points="${pts(vq)}" fill="#FFFFFF" filter="${bs}"/>`);
        const grad = svg.querySelector(`#${gid}`), mid = grad.querySelector(".mid");
        // fill polygon for a fraction p of the track: the track's slanted top edge, right edge leaning 1.68 px
        const fillAt = (p) => {
          const xr = tr[0][0] + (tr[1][0] - tr[0][0]) * p, yr = tr[0][1] + (tr[1][1] - tr[0][1]) * p;
          return [tr[0], [xr, yr], [Math.max(tr[3][0], xr - 1.68), tr[2][1]], tr[3]];
        };
        // (the Figma compare draws the frame's own fill and value; everything else uses the game's value and range)
        const frameFrac = (s.fill[1][0] - s.track[0][0]) / (s.track[1][0] - s.track[0][0]);
        const fr = K.val((V.def - V.min) / (V.max - V.min));
        r.frac = fr; r.V = V; r.value = V.def;
        r.mBtn = mBtn; r.pBtn = pBtn; r.mCentre = [(bbox(mn)[0] + bbox(mn)[2]) / 2, (bbox(mn)[1] + bbox(mn)[3]) / 2]; r.pCentre = [pcx, pcy];
        r.track = tr; r.mS = K.val(1); r.pS = K.val(1);
        let lastP = -1;
        K.onRender(() => {
          const p = K.clamp(fr.v);
          if (Math.abs(p - lastP) > 1e-5) {
            lastP = p; const q = fillAt(p); fill.setAttribute("points", pts(q));
            const L = Math.max(1, q[1][0] - tr[0][0]);
            grad.setAttribute("x2", f2(q[1][0])); mid.setAttribute("offset", Math.max(0, 1 - 21 / L).toFixed(4));
            fill.style.display = p < 0.002 ? "none" : "";
          }
          const ms = r.mS.v, ps = r.pS.v;
          mBtn.setAttribute("transform", ms === 1 ? "" : `translate(${r.mCentre[0]} ${r.mCentre[1]}) scale(${ms}) translate(${-r.mCentre[0]} ${-r.mCentre[1]})`);
          pBtn.setAttribute("transform", ps === 1 ? "" : `translate(${pcx} ${pcy}) scale(${ps}) translate(${-pcx} ${-pcy})`);
        });
        const vb = bbox(vq), vInk = r0.valueBox ? [r0.valueBox[0], r0.valueBox[1] + off, r0.valueBox[2], r0.valueBox[3] + off] : vb;
        // the value text: Montserrat ExtraBold at the frame's digit height, centred on the frame's ink box (preview: Black stand-in)
        const vSize = fitSize("85.0", "val", vInk, "h");
        const vcx = (vInk[0] + vInk[2]) / 2, vbox = [vcx, vInk[1], vcx, vInk[3]];
        r.valT = T(r.g.e, V.fmt(V.def), "val", vSize, C.valueText, vbox, { align: "c", originCentre: true });
        r.valBox = vb; r.vbox = vbox;
        r.setValue = (v) => { r.value = v; r.valT.set(V.fmt(v)); };
      } else if (r0.type === "toggle") {
        const pill = shift(r0.toggle.pill, 0, off), p0 = pill[0];
        const kOn = KNOB_ON.map((p) => [p0[0] + p[0], p0[1] + p[1]]), kOff = KNOB_OFF.map((p) => [p0[0] + p[0], p0[1] + p[1]]);
        add(`<polygon points="${pts(pill)}" fill="${C.pill}"/>`);
        const kp = add(`<polygon fill="${C.pink}"/>`), kg = add(`<polygon fill="${green}"/>`);
        const st0 = SN.TOG[r0.title] != null ? SN.TOG[r0.title] : !!r0.opt.on;
        const on = K.val(st0 ? 1 : 0); r.on = on; r.isOn = st0; r.pill = pill; r.pS = K.val(1); r.ksq = K.val(1);
        const pc = [(bbox(pill)[0] + bbox(pill)[2]) / 2, (bbox(pill)[1] + bbox(pill)[3]) / 2];
        const pillEl = svg.children[svg.children.length - 3];
        K.onRender(() => {
          let qq = lerpQ(kOff, kOn, on.v);
          if (r.ksq.v !== 1) { const kc = qq.reduce((acc, p) => acc + p[0], 0) / 4; qq = qq.map((p) => [kc + (p[0] - kc) * r.ksq.v, p[1]]); }
          const q = pts(qq); kp.setAttribute("points", q); kg.setAttribute("points", q);
          kg.style.opacity = K.clamp((on.v - 0.25) / 0.5).toFixed(3);
          const s = r.pS.v, tf = s === 1 ? "" : `translate(${pc[0]} ${pc[1]}) scale(${s}) translate(${-pc[0]} ${-pc[1]})`;
          pillEl.setAttribute("transform", tf); kp.setAttribute("transform", tf); kg.setAttribute("transform", tf);
        });
        r.ctrlCentre = pc;
      } else if (r0.type === "dropdown") {
        const bq = shift(r0.dropdown.box, 0, off), tri = shift(r0.dropdown.tri, 0, off);
        add(`<polygon points="${pts(bq)}" fill="#FFFFFF" filter="${bs}"/>`);
        const triEl = add(`<polygon points="${pts(tri)}" fill="${C.ddText}"/>`);
        const tb2 = [r0.ddTextBox[0], r0.ddTextBox[1] + off, r0.ddTextBox[2], r0.ddTextBox[3] + off];
        // ★ D7 copy fix: the value fits its box (your frame clips "CONTROLLER" to "CONTROLL", copied from the other game)
        const avail = tri[0][0] - 6 - tb2[0];
        const sz = 21; // the frame's dropdown text size (Luckiest Guy 20.1–21)
        const dv = SN.DEF[r0.title] || r0.opt.value; r0 = Object.assign({}, r0, { opt: { value: dv } });
        const fitTo = (s) => Math.min(sz, (sz * avail) / inkW(meas(s, "lg", sz)));
        r.ddT = T(r.g.e, r0.opt.value, "lg", fitTo(r0.opt.value), C.ddText, [tb2[0], tb2[1], tb2[2], tb2[3]], { valign: "m" });
        r.ddT.box = [tb2[0], tb2[1], tb2[2], tb2[3]];
        r.ddSet = (s) => { r.ddT.set(s, fitTo(s)); };
        r.ddBox = bbox(bq); r.tri = tri; r.triEl = triEl; r.triR = K.val(0);
        const tc = [(bbox(tri)[0] + bbox(tri)[2]) / 2, (bbox(tri)[1] + bbox(tri)[3]) / 2];
        K.onRender(() => { triEl.setAttribute("transform", r.triR.v ? `rotate(${f2(r.triR.v)} ${tc[0]} ${tc[1]})` : ""); });
        r.value = r0.opt.value; r.ctrlCentre = [(r.ddBox[0] + r.ddBox[2]) / 2, (r.ddBox[1] + r.ddBox[3]) / 2];
      } else if (r0.type === "key") {
        const keys = g.pad ? [SN.PAD[r0.title] || ""] : (SN.KEYS[r0.title] || r0.opt.keys || []);
        // key slots: the frame's two key columns (centres 128.9 and 57.3 px left of the trash), ink 21.1 px tall under the title top
        const kx = [r0.trash[0] - 128.86, r0.trash[0] - 57.31];
        const ky = [r0.titleBox[1] + off + 1.92, r0.titleBox[1] + off + 23.04];
        r.keyT = []; r.keySize = fitSize("V", "lg", [0, ky[0], 1, ky[1]], "h");
        // a key fits its slot: one key may use 110 px; two keys share the 71.6 px between the slot centres (≤ 62 px each)
        r.keyFit = (str, k) => { if (!str) return r.keySize; const two = (r.keys || keys).filter(Boolean).length > 1; const mx = two ? 62 : k === 0 ? 110 : 80;
          const w = inkW(meas(str, "lg", r.keySize)); return w > mx ? (r.keySize * mx) / w : r.keySize; };
        r.keySlots = kx.map((x) => [x - 34, ky[0] - 9, x + 34, ky[1] + 9]);
        for (let k = 0; k < 2; k++) {
          const s = keys[k] || "";
          const t = T(r.g.e, s, "lg", r.keyFit(s, k), "#FFFFFF", [kx[k], ky[0], kx[k], ky[1]], { align: "c", shadow: "0 1.5px 0 rgba(0,0,0,.35)", originCentre: true });
          if (!s) t.a.set(0);
          r.keyT.push(t);
        }
        const tbx = [r0.trash[0], r0.trash[1] + off, r0.trash[2], r0.trash[3] + off];
        const tr = K.h("img", "sn-img", r.g.e); tr.src = "art/trash_2x.png"; K.box(tr, f2(tbx[0] - 0.4), f2(tbx[1] - 0.3), f2(tbx[2] - tbx[0] + 0.8), f2(tbx[3] - tbx[1] + 0.9));
        r.trashBox = tbx; r.keys = keys.slice();
        // the console glyph for this action (shown on a gamepad instead of the keys)
        r.padT = null;
      } else if (r0.type === "swatch") {
        const sq2 = shift(r0.swatch, 0, off);
        r.swEl = add(`<polygon points="${pts(sq2)}" fill="#FFFFFF" filter="${bs}"/>`);
        r.swBox = bbox(sq2); r.ctrlCentre = [(r.swBox[0] + r.swBox[2]) / 2, (r.swBox[1] + r.swBox[3]) / 2]; r.colour = "#FFFFFF";
      }
      // the hover / focus outline (your frame's TOGGLE MATCH INFO look: 3 px white)
      r.hov = add(`<polygon points="${pts(hov)}" fill="none" stroke="#FFFFFF" stroke-width="3" opacity="0"/>`);
      r.hovA = K.val(0);
      K.onRender(() => { r.hov.setAttribute("opacity", r.hovA.v.toFixed(3)); });
      r.dy = r.g.dy;
      return r;
    };
    for (let i = 0; i < B.pages.length; i++) buildPage(i);
    ui.pages = pages;
    ui.row = (ri, pi = ui.tab) => pages[pi].rows[ri];
    // a point of a row in canvas px (for the demo cursor), honouring scroll
    ui.at = (wx, wy) => [g.x + wx * g.k, g.y + (wy - (wy > CM.clip[1] ? ui.scroll.v : 0)) * g.k];
    ui.rowPt = (ri, where = "ctrl", pi) => () => {
      const r = ui.row(ri, pi == null ? ui.tab : pi); const fb = bbox(r.face);
      let p = [(fb[0] + fb[2]) / 2 - 120, (fb[1] + fb[3]) / 2];
      if (where === "ctrl" && r.ctrlCentre) p = r.ctrlCentre;
      if (where === "minus") p = r.mCentre; if (where === "plus") p = r.pCentre;
      if (where === "key0") p = [(r.keySlots[0][0] + r.keySlots[0][2]) / 2, (r.keySlots[0][1] + r.keySlots[0][3]) / 2];
      if (where === "trash") p = [(r.trashBox[0] + r.trashBox[2]) / 2, (r.trashBox[1] + r.trashBox[3]) / 2];
      if (where === "track") p = [r.track[0][0] + (r.track[1][0] - r.track[0][0]) * r.frac.v, (r.track[0][1] + r.track[2][1]) / 2];
      return ui.map([g.x + p[0] * g.k, g.y + (p[1] - ui.scroll.v) * g.k]);
    };
    const thumbFor = (pi) => {
      const P = pages[pi], vh = clipH;
      if (P.contentH <= vh + 1) return null;
      const th = (vh * vh) / P.contentH, range = P.contentH - vh;
      return { th, range };
    };
    K.onRender(() => {
      const tf = thumbFor(ui.tab);
      if (!tf) { thumb.e.style.visibility = "hidden"; return; }
      thumb.e.style.visibility = "";
      thumb.e.style.height = f2(tf.th) + "px";
      thumb.e.style.top = f2((clipH - tf.th) * K.clamp(ui.scroll.v / tf.range)) + "px";
    });

    // ---------- the info panel (title = Luckiest Guy ★ D8, underline, description; Crosshair: the preview box) ----------
    const infoL = N(WE, 0, 0, WIN.w, WIN.h, { a: o.atRest ? 1 : 0 });
    const infoBody = N(infoL.e, 0, 0, WIN.w, WIN.h);
    const pv = N(infoL.e, 0, 0, WIN.w, WIN.h, { a: 0 });
    ui.infoL = infoL; ui.infoBody = infoBody;
    // crosshair preview (Crosshair tab): white box r3 + outside stroke + the 4-tick crosshair in the chosen colour
    const PB = B.pages[3].preview, PC = B.pages[3].previewCenter;
    const pvb = [PB[0] + infoDX, PB[1], PB[2] + infoDX, PB[3]], cxp = PC[0] + infoDX, cyp = PC[1];
    const pvSvg = svgIn(pv.e, [pvb[0] - 4, pvb[1] - 4, pvb[2] + 4, pvb[3] + 4],
      `<rect x="${pvb[0]}" y="${pvb[1]}" width="${f2(pvb[2] - pvb[0])}" height="${f2(pvb[3] - pvb[1])}" rx="3" fill="#FFFFFF" stroke="#15161F" stroke-opacity="0.7" stroke-width="1.5"/>
       <g class="xh" fill="#D9D9DC" stroke="#9C9CA2" stroke-width="1">
        <rect x="${f2(cxp - 15.9)}" y="${f2(cyp - 1.7)}" width="13.5" height="3.4" rx="1.2"/><rect x="${f2(cxp + 3.4)}" y="${f2(cyp - 1.7)}" width="12.9" height="3.4" rx="1.2"/>
        <rect x="${f2(cxp - 1.7)}" y="${f2(cyp - 15.4)}" width="3.4" height="12" rx="1.2"/><rect x="${f2(cxp - 1.7)}" y="${f2(cyp + 4.8)}" width="3.4" height="12" rx="1.2"/></g>`);
    ui.xh = pvSvg.querySelector(".xh"); ui.pv = pv;
    let infoNodes = [];
    const drawInfo = (pi, row) => {
      infoNodes.forEach((n) => n.e.remove()); infoNodes = [];
      const P = B.pages[pi], hasPv = !!P.preview;
      const padKeys = g.pad && P.key === "keybinds";
      const title = padKeys ? "FIXED ON A CONTROLLER" : row ? row.title : figma === "general" && pi === 0 ? P.info.title : pages[pi].rows[0].title, desc = SN.DESC[title] || "";
      const tb = P.info.titleBox, ul = P.info.underline, dl = P.info.descLines[0];
      const top = tb[1];
      // ★ D8 Luckiest Guy at the frame's cap height (24 px ink), left-aligned; shrinks if it would pass the panel's edge
      const capBox = [tb[0] + infoDX, top, tb[2] + infoDX, top + 24];
      let sz = fitSize(title, "lg", capBox, "h");
      const maxW = ul[2] - ul[0];
      const w0 = inkW(meas(title, "lg", sz)); if (w0 > maxW) sz *= maxW / w0;
      const t = T(infoBody.e, title, "lg", sz, "#FFFFFF", capBox); infoNodes.push(t);
      const u = N(infoBody.e, ul[0] + infoDX, ul[1], ul[2] - ul[0], ul[3] - ul[1]); u.e.style.background = "rgba(255,255,255,.29)"; infoNodes.push(u);
      const d = descBlock(infoBody.e, desc, 19.2, dl[0] + infoDX, dl[1], C.desc); infoNodes.push(d);
      ui.infoTitle = title;
    };
    drawInfo(ui.tab, null);
    if (pages[ui.tab].preview) pv.a.set(1);
    ui.drawInfo = drawInfo;

    // ---------- the info panel's foot: LOBBY (only in a match you can leave, D11) + RESET TAB (only when the tab differs
    // from its defaults, D12). Both hidden until usable (your 11-04 rule); each pops in like the live LOBBY (0.28 s Back Out).
    const footY0 = g.panelBottom - 74, footY1 = g.panelBottom - 24, half = (403.2 - 36 - 12) / 2;
    const plate = (x0, x1, label) => {
      const rb = [x0, footY0, x1, footY1];
      const rq = [[rb[0] + 4, rb[1]], [rb[2], rb[1]], [rb[2] - 8, rb[3]], [rb[0], rb[3]]];
      const rim = [[rq[0][0] + 3.5, rq[0][1] + 3.4], [rq[1][0] - 3.5, rq[1][1] + 3.4], [rq[2][0] - 3, rq[2][1] - 3.4], [rq[3][0] + 3, rq[3][1] - 3.4]];
      const org = `${f2((rb[0] + rb[2]) / 2)}px ${f2((rb[1] + rb[3]) / 2)}px`;
      const gN = N(WE, 0, 0, WIN.w, WIN.h, { a: 0, origin: org, s: 0.0001 }), gI = N(gN.e, 0, 0, WIN.w, WIN.h, { origin: org });
      const sv = svgIn(gI.e, [rb[0] - 4, rb[1] - 4, rb[2] + 6, rb[3] + 6], `<polygon class="f" points="${pts(rq)}" fill="${C.face}"/><polygon points="${pts(rim)}" fill="none" stroke="${C.rim}" stroke-width="2"/>`);
      const t = T(gI.e, label, "lg", 23, "#FFFFFF", rb, { align: "c", valign: "m", shadow: "0 1.5px 0 rgba(0,0,0,.35)" });
      return { g: gN, t, face: sv.querySelector(".f"), box: rb, armed: false, label, ps: gI.s, os: gN.s, shown: false };
    };
    const lobbyP = plate(infoX + 18, infoX + 18 + half, "LOBBY"), resetP = plate(infoX + 18 + half + 12, infoX + 403.2 - 18, "RESET TAB");
    ui.reset = resetP; ui.lobby = lobbyP;
    if (!SN.FX.reset) resetP.g.e.style.display = "none";
    const showPlate = (P, on, instant) => {
      if (P.shown === on && !instant) return; P.shown = on;
      if (instant) { P.g.a.set(on ? 1 : 0); P.os.set(on ? 1 : 0.0001); return; }
      if (on) { P.g.a.set(0); P.os.set(0.0001); P.g.a.to(1, 120, "outQuad"); P.os.to(1, 280, "outBack"); }
      else { P.g.a.to(0, 110, "inCubic"); P.os.to(0.9, 110, "inCubic"); }
      if (!on) K.after(120, () => disarm(P));
    };
    const arm = (P, word) => { P.armed = true; P.t.set(word); P.face.setAttribute("fill", C.sure); P.armT = K.t; };
    const disarm = (P) => { P.armed = false; P.t.set(P.label); P.face.setAttribute("fill", C.face); };
    const press = (P) => { P.ps.to(0.94, 70, "outQuad"); P.ps.to(1, 170, "outBack", 70); };
    // the armed word (SURE? / LEAVE?) goes back after 3 s (the live Disarm)
    K.onRender((tt) => { [lobbyP, resetP].forEach((P) => { if (P.armed && tt - P.armT > 3) disarm(P); }); });
    ui.pointOf = (P) => () => ui.map([g.x + ((P.box[0] + P.box[2]) / 2) * g.k, g.y + ((P.box[1] + P.box[3]) / 2) * g.k]);
    ui.resetPt = () => ui.pointOf(resetP)(); ui.lobbyPt = () => ui.pointOf(lobbyP)();

    // ---------- the close X (SELECT A MODE's, your pink square) ----------
    const cb = bbox(CM.close);
    const cpos = g.closeAt ? [g.closeAt[0], g.closeAt[1], g.closeAt[0] + (cb[2] - cb[0]), g.closeAt[1] + (cb[3] - cb[1])] : cb;
    const close = N(WE, cpos[0], cpos[1], cb[2] - cb[0], cb[3] - cb[1], { a: o.atRest ? 1 : 0, origin: "50% 50%", s: o.atRest ? 1 : 0.9 });
    const closeH = N(close.e, 0, 0, cb[2] - cb[0], cb[3] - cb[1], { origin: "50% 50%" }), closeP = N(closeH.e, 0, 0, cb[2] - cb[0], cb[3] - cb[1], { origin: "50% 50%" });
    { const im = K.h("img", "sn-img", closeP.e); im.src = "art/close_2x.png"; K.box(im, -0.4, -0.2, 81.5, 74); }
    ui.close = close; ui.closeHs = closeH.s; ui.closePs = closeP.s; ui.closeOs = close.s;
    ui.closeCentre = () => ui.map([g.x + ((cpos[0] + cpos[2]) / 2) * g.k, g.y + ((cpos[1] + cpos[3]) / 2) * g.k]);

    // ---------- console: pad glyphs (LB / RB at the tab bar's ends, the hint line under the panels) ----------
    if (g.pad) {
      const gl = (txt, x, y, s = 40) => { const e = K.h("div", "sn-glyph" + (txt.length > 1 ? " wide" : ""), WE, txt); K.box(e, x - s / 2, y - s / 2, txt.length > 1 ? s * 1.3 : s, s); e.style.fontSize = (s * 0.42) + "px"; return e; };
      ui.lb = gl("LB", -40, 85.3); ui.rb = gl("RB", 1066, 85.3);
      const hint = K.h("div", "sn-hint", WE); K.box(hint, CM.left[0], g.panelBottom + 18); hint.style.fontSize = "24px";
      hint.innerHTML = `<span><span class="g" style="width:34px;height:34px;font-size:15px">A</span>SELECT</span><span><span class="g" style="width:34px;height:34px;font-size:15px">B</span>BACK</span><span class="yr" style="opacity:0"><span class="g" style="width:34px;height:34px;font-size:15px">X</span>RESET TAB</span>`;
      ui.hint = hint;
    }

    // =================== motions (PLAN §5): your live Settings' numbers (Menus.Model.SettingsMotion, 11-02) wherever the moment
    // exists, so the build keeps that module (★ D3); the top tabs, the info panel, − / +, dropdowns and the swatch are new ===================
    const curRows = () => pages[ui.tab].rows;
    const pop = (v, peak, ms) => v.play((p) => (peak - 1) * Math.sin(Math.PI * p), ms); // 1 → peak → 1 (Sine InOut)
    // M1 open, at the wipe's reveal (OnReveal): Background 0.15 Quad Out · Fades 0.22 (+0.04) · tabs 0.16 fade + 0.24 slide from −26 px,
    // +0.05, 50 ms apart · panels 0.22 fade + 0.28 scale 0.97 → 1 (+0.08) · info header 0.18 + slide −10 (+0.16) · rows 0.17 fade +
    // 0.24 slide from −16 (+0.21, 40 ms apart) · the X 0.18 fade + 0.26 Back Out from 0.9 (+0.43) · the foot (+0.47) · focus (+0.21)
    ui.reveal = (t) => K.at(t, () => {
      sq.a.set(0); sq.a.to(1, 150, "outQuad");
      st.a.set(0); st.a.to(1, 220, "outCubic", 40);
      wa.set(1); wk.set(1);
      tabs.forEach((tb, i) => { if (tb.hidden) return; tb.g.a.set(0); tb.g.dy.set(-26); tb.g.a.to(1, 160, "outQuad", 50 + 50 * i); tb.g.dy.to(0, 240, "outCubic", 50 + 50 * i); });
      [leftP, div, rightP].forEach((p) => { p.e.style.transformOrigin = "50% 0"; p.a.set(0); p.s.set(0.97); p.a.to(1, 220, "outCubic", 80); p.s.to(1, 280, "outCubic", 80); });
      infoL.a.set(0); infoL.dy.set(-10); infoL.a.to(1, 180, "outQuad", 160); infoL.dy.to(0, 240, "outCubic", 160);
      curRows().forEach((r, i) => { r.g.a.set(0); r.dy.set(-16); r.g.a.to(1, 170, "outQuad", 210 + 40 * i); r.dy.to(0, 240, "outCubic", 210 + 40 * i); });
      close.a.set(0); ui.closeOs.set(0.9); close.a.to(1, 180, "outQuad", 430); ui.closeOs.to(1, 260, "outBack", 430);
      [lobbyP, resetP].forEach((P) => { if (P.shown) { P.g.a.set(0); P.os.set(0.9); P.g.a.to(1, 160, "outQuad", 470); P.os.to(1, 260, "outBack", 470); } });
      if (ui.hint) { ui.hint.style.opacity = 0; K.after(470, () => { ui.hint.style.opacity = 1; }); }
    });
    // the screen goes up under the ink at the cover (UiScreens:Show OnPresent), everything hidden until the reveal
    ui.present = (t) => K.at(t, () => { wa.set(1); tabs.forEach((tb) => tb.g.a.set(0)); [leftP, div, rightP, infoL, close].forEach((p) => p.a.set(0)); curRows().forEach((r) => r.g.a.set(0)); });
    ui.openWipe = (t, L) => {
      const w = SN.wipe(root.e.parentNode, W, H, t);
      ui.present(w.coverAt);
      if (L) L.dim(w.coverAt, true, 1);
      ui.reveal(w.revealAt);
      return w;
    };
    // M12 close (X, Backspace, K, pad B), no wipe (your 10-13 rule): rows fold bottom-first (0.11 Cubic In, 22 ms apart, to −12),
    // then the window fades + UIScale 1 → 0.985 (0.17 s Cubic In, +0.12), the squares and the status line with it; the lobby returns
    ui.closeScreen = (t, L) => K.at(t, () => {
      const vis = curRows().filter((r) => { const fb = bbox(r.face); return fb[3] - ui.scroll.v > CM.clip[1] && fb[1] - ui.scroll.v < CM.clip[1] + clipH; }).reverse();
      vis.forEach((r, k) => { r.g.a.to(0, 110, "inCubic", 22 * k); r.dy.to(-12, 110, "inCubic", 22 * k); });
      wa.to(0, 170, "inCubic", 120); wk.to(0.985, 170, "inCubic", 120);
      sq.a.to(0, 170, "inCubic", 120); st.a.to(0, 170, "inCubic", 120);
      if (L) L.dim(t + 0.17, false, 150);
    });
    // M2 tab switch: the plates swap white ↔ dark (0.23 s Cubic Out, the live Grow time) and the new tab pops 1 → 1.05 → 1
    // (0.30 s Sine InOut) · the old rows leave (0.09 s Quad In, to −12) · the new rows rise from +16 (0.16 fade / 0.23 slide,
    // +0.09, 35 ms apart) · the info panel's header swaps (out 0.09 s; in 0.17 fade + 0.23 slide from +10, +0.07)
    ui.tabTo = (t, i) => K.at(t, () => {
      if (i === ui.tab || tabs[i].hidden) return;
      const old = ui.tab, OP = pages[old], P = pages[i];
      tabs[old].sel.to(0, 230, "outCubic"); tabs[i].sel.to(1, 230, "outCubic"); pop(tabs[i].ps, 1.05, 300);
      tabs[old].labOn.a.to(0, 230, "outCubic"); tabs[old].labOff.a.to(1, 230, "outCubic"); tabs[i].labOn.a.to(1, 230, "outCubic"); tabs[i].labOff.a.to(0, 230, "outCubic");
      OP.rows.forEach((r) => { r.g.a.to(0, 90, "inQuad"); r.dy.to(-12, 90, "inQuad"); r.hovA.to(0, 90); });
      infoBody.a.to(0, 90, "inQuad"); infoBody.dy.to(-8, 90, "inQuad");
      ui.hover = -1;
      ui.tab = i; ui.scroll.set(0); P.layer.a.set(1);
      P.rows.forEach((r, j) => { r.g.a.set(0); r.dy.set(16); r.g.a.to(1, 160, "outQuad", 90 + 35 * j); r.dy.to(0, 230, "outCubic", 90 + 35 * j); });
      pv.a.to(P.preview ? 1 : 0, 170, "outQuad", 70);
      K.after(90, () => {
        OP.layer.a.set(0); OP.rows.forEach((r) => { r.g.a.set(1); r.dy.set(0); });
        drawInfo(i, null); infoBody.a.set(0); infoBody.dy.set(10); infoBody.a.to(1, 170, "outQuad"); infoBody.dy.to(0, 230, "outCubic");
      });
      showPlate(resetP, isDirty(i));
      if (ui.hint) ui.hint.querySelector(".yr").style.opacity = isDirty(i) ? 1 : 0;
    });
    // M4 tab hover: UIScale peak 1.05 (0.12 s Quad Out, the live Hover); no recolour (your hover rule)
    ui.hoverTab = (t, i, on = true) => K.at(t, () => { tabs[i].hs.to(on ? 1.05 : 1, 120, "outQuad"); });
    // M3 row hover / M14 pad focus: your frame's white outline (0.12 s Quad Out; focus 0.15 s Cubic Out) · the info panel's
    // header swaps to that setting (out 0.09 s Quad In; in 0.17 s fade + 0.23 s slide from +10)
    const swapInfo = (row) => {
      infoBody.a.to(0, 90, "inQuad");
      K.after(90, () => { drawInfo(ui.tab, row); infoBody.a.set(0); infoBody.dy.set(10); infoBody.a.to(1, 170, "outQuad"); infoBody.dy.to(0, 230, "outCubic"); });
    };
    ui.hoverRow = (t, ri, opts = {}) => K.at(t, () => {
      const rows = curRows();
      if (ui.hover >= 0 && rows[ui.hover] && ui.hover !== ri) rows[ui.hover].hovA.to(0, 120, "outQuad");
      if (ri < 0) { ui.hover = -1; return; }
      rows[ri].hovA.to(1, opts.focus ? 150 : 120, opts.focus ? "outCubic" : "outQuad");
      if (ui.hover !== ri && !opts.keepInfo) swapInfo(rows[ri]);
      ui.hover = ri;
    });
    ui.leaveRow = (t) => K.at(t, () => { const rows = curRows(); if (ui.hover >= 0 && rows[ui.hover]) rows[ui.hover].hovA.to(0, 120, "outQuad"); ui.hover = -1; });
    // M5 buttons: hover peak 1.05 (0.12 s Quad Out) · press 0.94 (0.07 s Quad Out), back 0.17 s Back Out (the live Press)
    ui.hoverClose = (t, on = true) => K.at(t, () => ui.closeHs.to(on ? 1.05 : 1, 120, "outQuad"));
    ui.pressClose = (t) => K.at(t, () => { ui.closePs.to(0.94, 70, "outQuad"); ui.closePs.to(1, 170, "outBack", 70); });
    // M6 toggle: the knob slides across (0.24 s Cubic Out, the live Flip) and stretches to 1.24 wide mid-way; green ↔ pink cross
    // at the middle; the pill presses 0.94 → 1
    ui.toggle = (t, ri) => K.at(t, () => {
      const r = curRows()[ri]; r.isOn = !r.isOn; r.on.to(r.isOn ? 1 : 0, 240, "outCubic"); r.ksq.play((p) => 0.24 * Math.sin(Math.PI * p), 240);
      r.pS.to(0.94, 70, "outQuad"); r.pS.to(1, 170, "outBack", 70); ui.updateReset();
    });
    // M7 slider − / +: the button presses (0.94, 0.07 / 0.17 s Back Out) · the fill eases (0.16 s Cubic Out, the live Nudge) ·
    // the value pops 1 → 1.12 → 1 (0.16 s Sine InOut, the live ValuePop) · held: repeats after 0.4 s, every 0.08 s
    ui.step = (t, ri, dir) => K.at(t, () => {
      const r = curRows()[ri], V = r.V;
      const v = K.clamp(Math.round((r.value + dir * V.step) / V.step) * V.step, V.min, V.max);
      const b = dir < 0 ? r.mS : r.pS; b.to(0.94, 70, "outQuad"); b.to(1, 170, "outBack", 70);
      r.frac.to((v - V.min) / (V.max - V.min), 160, "outCubic");
      r.setValue(v); pop(r.valT.s, 1.12, 160); ui.updateReset();
    });
    // drag: the fill follows the pointer at once (no tween), the value prints live; release pops the value
    ui.setFrac = (t, ri, p, ms = 0) => K.at(t, () => {
      const r = curRows()[ri], V = r.V;
      const v = K.clamp(Math.round((V.min + p * (V.max - V.min)) / V.step) * V.step, V.min, V.max);
      if (ms) r.frac.to((v - V.min) / (V.max - V.min), ms, "outCubic"); else r.frac.set(K.clamp(p));
      r.setValue(v); ui.updateReset();
    });
    ui.release = (t, ri) => K.at(t, () => { const r = curRows()[ri], V = r.V; r.frac.to((r.value - V.min) / (V.max - V.min), 100, "outQuad"); pop(r.valT.s, 1.12, 160); });
    // M9 dropdown (new; the live Picker numbers): the list grows from the box (Y-scale 0.92 → 1 + fade, 0.23 s Cubic Out), options
    // fade in 35 ms apart, ▼ turns 180° · a pick: the list folds (0.11 s Cubic In), the value swaps and pops 1.08 (0.28 s);
    // the last rows open upward (their list would leave the panel)
    let dd = null;
    ui.dropdown = (t, ri) => K.at(t, () => {
      const r = curRows()[ri], opts = SN.DROPS[r.title] || [r.value];
      const bx = r.ddBox, oh = 40, up = bx[3] + opts.length * oh + 10 > CM.clip[1] + clipH + ui.scroll.v - 4;
      const lay = N(content.e, bx[0], up ? bx[1] - 6 - opts.length * oh : bx[3] + 6, bx[2] - bx[0] + 6, opts.length * oh, { a: 0, origin: up ? "50% 100%" : "50% 0" });
      lay.e.style.background = "#FFFFFF"; lay.e.style.boxShadow = "3.5px 3.5px 1px rgba(0,0,0,.45)"; lay.e.style.zIndex = 5;
      lay.e.style.clipPath = "polygon(4px 0, 100% 0, calc(100% - 4px) 100%, 0 100%)";
      const items = opts.map((s2, k) => {
        const it = N(lay.e, 0, k * oh, bx[2] - bx[0] + 6, oh, { a: 0 });
        if (s2 === r.value) it.e.style.background = "rgba(4,5,25,.12)";
        const tt = T(it.e, s2, "lg", Math.min(19, (19 * (bx[2] - bx[0] - 22)) / inkW(meas(s2, "lg", 19))), C.ddText, [12, 0, 200, oh], { valign: "m" });
        return { it, s: s2, tt };
      });
      dd = { r, lay, items, up };
      lay.a.to(1, 230, "outCubic"); lay.s.set(0.92); lay.s.to(1, 230, "outCubic");
      items.forEach((x, k) => x.it.a.to(1, 160, "outQuad", 35 * k));
      r.triR.to(180, 230, "outCubic");
    });
    ui.ddItemPt = (k) => () => { const bx = dd.r.ddBox, y = (dd.up ? bx[1] - 6 - dd.items.length * 40 : bx[3] + 6) + k * 40 + 20; return ui.map([g.x + (bx[0] + 60) * g.k, g.y + (y - ui.scroll.v) * g.k]); };
    ui.pick = (t, k) => K.at(t, () => {
      if (!dd) return; const { r, lay, items } = dd;
      items.forEach((x, j) => (x.it.e.style.background = j === k ? "rgba(4,5,25,.12)" : ""));
      K.after(90, () => { lay.a.to(0, 110, "inCubic"); lay.s.to(0.96, 110, "inCubic"); r.triR.to(0, 230, "outCubic"); r.ddSet(items[k].s); r.value = items[k].s; pop(r.ddT.s, 1.08, 280); ui.updateReset(); });
      dd = null;
    });
    ui.closeDropdown = (t) => K.at(t, () => { if (!dd) return; dd.lay.a.to(0, 110, "inCubic"); dd.r.triR.to(0, 230, "outCubic"); dd = null; });
    // M10 rebind (the live Rebind numbers): the key sinks 4 px (0.07 s) and rises (0.14 s) · "PRESS A KEY" pulses 1.4 times a
    // second for up to 5 s · the new key pops 1.15 (0.26 s) · a key another action held moves here: that row shakes (7 px, 3
    // swings, 0.30 s) and shows its spare, its default if that is free again, or "—" · Esc / B cancel
    let waiting = null;
    ui.rebind = (t, ri, slot = 0) => K.at(t, () => {
      const r = curRows()[ri], kt = r.keyT[slot];
      kt.dy.to(4, 70, "outQuad"); kt.dy.to(0, 140, "outQuad", 70);
      K.after(70, () => { kt.set("PRESS A KEY", 17); kt.a.set(1); kt.s.set(1); });
      const t0 = K.t; waiting = { r, slot, t0 };
      K.onRender((tt) => { if (!waiting || waiting.r !== r) return; kt.e.style.opacity = (0.72 + 0.28 * Math.cos(2 * Math.PI * 1.4 * (tt - t0))).toFixed(3); });
    });
    ui.bindKey = (t, ri, slot, key) => K.at(t, () => {
      const r = curRows()[ri], kt = r.keyT[slot]; waiting = null;
      kt.set(key, r.keyFit(key, slot)); kt.e.style.opacity = 1; kt.a.set(1); kt.s.set(1); pop(kt.s, 1.15, 260); r.keys[slot] = key; ui.updateReset();
    });
    ui.cancelRebind = (t) => K.at(t, () => { if (!waiting) return; const { r, slot } = waiting; waiting = null; const kt = r.keyT[slot]; const s0 = r.keys[slot] || ""; kt.set(s0, r.keyFit(s0, slot)); kt.e.style.opacity = 1; kt.a.set(s0 ? 1 : 0); kt.s.set(1); pop(kt.s, 1.08, 200); });
    // the moved key's old row: shake, then its default (when free) or "—"
    ui.moveAway = (t, ri, slot, shows) => K.at(t, () => {
      const r = curRows()[ri], kt = r.keyT[slot];
      kt.dx.play((p) => Math.sin(p * Math.PI * 6) * 7 * (1 - p), 300);
      K.after(300, () => { kt.set(shows || "—", r.keyFit(shows || "—", slot)); kt.a.set(1); pop(kt.s, 1.15, 260); r.keys[slot] = shows || ""; ui.updateReset(); });
    });
    // the trash = unbind (🆕): the keys shrink away (0.12 s Quad In), "—" fades in (0.17 s)
    ui.unbind = (t, ri) => K.at(t, () => {
      const r = curRows()[ri]; r.keyT.forEach((kt, k) => { if (!r.keys[k]) return; kt.s.to(0, 120, "inQuad"); });
      K.after(130, () => { r.keyT.forEach((kt, k) => { kt.set(k === 0 ? "—" : "", r.keySize); kt.s.set(1); kt.a.set(k === 0 ? 0 : 0); if (k === 0) kt.a.to(1, 170, "outQuad"); }); r.keys = []; ui.updateReset(); });
    });
    // M11 scroll: a wheel notch moves 90 px (0.42 s Cubic Out, the live Scroll); the bar shows only when the tab is longer than the panel
    const maxScroll = () => Math.max(0, pages[ui.tab].contentH - clipH);
    ui.scrollTo = (t, y, ms = 420) => K.at(t, () => ui.scroll.to(K.clamp(y, 0, maxScroll()), ms, "outCubic"));
    ui.scrollBy = (t, notches, ms = 420) => K.at(t, () => ui.scroll.to(K.clamp(ui.scroll.b + notches * 90, 0, maxScroll()), ms, "outCubic"));
    // M13 the COLOR swatch (new): a palette pops out under it (0.28 s Back Out from 0.9); a pick recolours the swatch and the
    // preview crosshair (0.12 s) and folds the palette (0.11 s Cubic In)
    let pal = null;
    ui.palette = (t, ri) => K.at(t, () => {
      const r = curRows()[ri], sb = r.swBox;
      const lay = N(content.e, sb[2] - (8 * 34 + 12), sb[3] + 10, 8 * 34 + 12, 46, { a: 0, origin: "100% 0" });
      lay.e.style.background = "#00051A"; lay.e.style.clipPath = "polygon(4px 0, 100% 0, calc(100% - 4px) 100%, 0 100%)"; lay.e.style.zIndex = 5;
      SN.SWATCHES.forEach((c, k) => { const ch = N(lay.e, 8 + k * 34, 8, 28, 30); ch.e.style.background = c; ch.e.style.clipPath = "polygon(3px 0, 100% 0, calc(100% - 3px) 100%, 0 100%)"; if (c === r.colour) ch.e.style.boxShadow = "inset 0 0 0 3px #fff"; });
      pal = { r, lay }; lay.a.to(1, 120, "outQuad"); lay.s.set(0.9); lay.s.to(1, 280, "outBack");
    });
    ui.chipPt = (k) => () => { const sb = pal.r.swBox; return ui.map([g.x + (sb[2] - (8 * 34 + 12) + 8 + k * 34 + 14) * g.k, g.y + (sb[3] + 10 + 23 - ui.scroll.v) * g.k]); };
    ui.pickColour = (t, k) => K.at(t, () => {
      if (!pal) return; const { r, lay } = pal, c = SN.SWATCHES[k];
      r.colour = c; r.swEl.setAttribute("fill", c); ui.xh.setAttribute("fill", c);
      K.after(80, () => { lay.a.to(0, 110, "inCubic"); }); pal = null; ui.updateReset();
    });
    // RESET TAB + LOBBY
    const isDirty = (pi) => pages[pi].rows.some((r) => (r.type === "slider" && Math.abs(r.value - r.V.def) > 1e-6) || (r.type === "toggle" && r.isOn !== r.defOn)
      || (r.type === "dropdown" && r.value !== r.defVal) || (r.type === "key" && r.keys.join("|") !== (r.defKeys || []).join("|")) || (r.type === "swatch" && r.colour !== "#FFFFFF"));
    ui.isDirty = isDirty;
    ui.updateReset = () => { if (!SN.FX.reset) return; const want = isDirty(ui.tab); showPlate(resetP, want); if (ui.hint) ui.hint.querySelector(".yr").style.opacity = want ? 1 : 0; };
    // the first press arms SURE? (your frame's pink, 0.14 s Quad Out; back after 3 s) · the second resets this tab: every control
    // glides back 40 ms apart (sliders 0.38 s Cubic Out), then RESET TAB leaves
    ui.pressReset = (t) => K.at(t, () => {
      press(resetP);
      if (!resetP.armed) { arm(resetP, "SURE?"); return; }
      disarm(resetP);
      curRows().forEach((r, j) => K.after(40 * j, () => {
        if (r.type === "slider") { r.frac.to((r.V.def - r.V.min) / (r.V.max - r.V.min), 380, "outCubic"); r.setValue(r.V.def); }
        if (r.type === "toggle" && r.isOn !== r.defOn) { r.isOn = r.defOn; r.on.to(r.isOn ? 1 : 0, 240, "outCubic"); }
        if (r.type === "dropdown" && r.value !== r.defVal) { r.ddSet(r.defVal); r.value = r.defVal; pop(r.ddT.s, 1.08, 280); }
        if (r.type === "key" && r.keys.join("|") !== r.defKeys.join("|")) { r.keyT.forEach((kt, k) => { const s2 = r.defKeys[k] || ""; kt.set(s2, r.keyFit(s2, k)); kt.a.set(s2 ? 1 : 0); kt.s.set(1); if (s2) pop(kt.s, 1.15, 260); }); r.keys = r.defKeys.slice(); }
        if (r.type === "swatch" && r.colour !== "#FFFFFF") { r.colour = "#FFFFFF"; r.swEl.setAttribute("fill", "#FFFFFF"); ui.xh.setAttribute("fill", "#D9D9DC"); }
      }));
      K.after(40 * curRows().length + 120, () => ui.updateReset());
    });
    // LOBBY (in a match you can leave): pops in with the screen; LEAVE? first, the second press leaves the match (App.QuitMatch)
    ui.setMatch = (t, on) => K.at(t, () => showPlate(lobbyP, on));
    ui.pressLobby = (t) => K.at(t, () => { press(lobbyP); if (!lobbyP.armed) arm(lobbyP, "LEAVE?"); else disarm(lobbyP); });
    // remember the defaults (for RESET)
    pages.forEach((P) => P.rows.forEach((r) => { if (r.type === "toggle") r.defOn = r.isOn; if (r.type === "dropdown") r.defVal = r.value; if (r.type === "key") r.defKeys = r.keys.slice(); }));
    // M14 pad focus = your frame's hover outline (0.15 s Cubic Out) + keeps the row in view (0.42 s Cubic Out); key rows can't
    // take the focus on a pad (their buttons are fixed, as today)
    ui.focus = (t, ri) => { ui.hoverRow(t, ri, { focus: true }); K.at(t, () => {
      const r = curRows()[ri], fb = bbox(r.face);
      const top = fb[1] - ui.scroll.b, bot = fb[3] - ui.scroll.b;
      if (bot > CM.clip[1] + clipH - 10) ui.scroll.to(K.clamp(fb[3] - (CM.clip[1] + clipH - 18), 0, maxScroll()), 420, "outCubic");
      if (top < CM.clip[1] + 6) ui.scroll.to(K.clamp(fb[1] - CM.clip[1] - 18, 0, maxScroll()), 420, "outCubic");
    }); };
    // figma compare mode: show the board's own state (General scrolled 25.9 px, its hovered row)
    if (figma === "general") { const hr = pages[0].rows.find((r) => r.title === "TOGGLE MATCH INFO"); if (hr) hr.hovA.set(1); } // your General board's hovered row
    return ui;
  };

  // ---------- a device frame for the scaling demo: a dark bezel, a canvas of W x H scaled into (x, y, w) ----------
  SN.device = (stage, x, y, w, W, H, label, sub) => {
    const s = w / W, h = H * s;
    const d = N(stage, x - 14, y - 14, w + 28, h + 28); d.e.className = "pu-abs sn-device";
    const inner = N(stage, x, y, W, H, { origin: "0 0", s }); inner.e.style.overflow = "hidden";
    const lb = K.h("div", "sn-device-label", stage, label); K.box(lb, x, y + h + 24, w);
    if (sub) { const sb = K.h("div", "sn-device-sub", stage, sub); K.box(sb, x, y + h + 56, w); }
    return { frame: d, inner: inner.e, s, h };
  };
})();
