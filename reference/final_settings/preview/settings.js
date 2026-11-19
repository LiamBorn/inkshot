// FinalSettings preview UI. FS.build() makes one settings screen (any page, any device layout) out of the exported
// Figma art + FredokaOne text, and exposes every motion in PLAN.md §5 as a call a demo schedules with K.at.
// Board layouts (PC / console / ultrawide) use FinalSettings 1467:618's Figma coordinates exactly; touch layouts
// (phone / tablet) re-flow the same art (PLAN.md §6).
(() => {
  const FS = (window.FS = {});
  const ART = "art/";
  const C = { green: "#49f365", row: "#262626", rowHi: "#303030", desc: "#bdbdbd", sub: "#c8c8c8", tab: "#c8c8c8",
    off: "#1a1a1a", ver: "#6a6a6a", ink: "#151515", red: "#ff3d5e", bg: "#2f8cdd" };
  FS.C = C;
  const fmt0 = (v) => String(Math.round(v)), fmt2 = (v) => (Math.round(v * 20) / 20).toFixed(2);

  // ---------- the four pages, with the game's defaults and units (PLAN.md §4) ----------
  // The ACCOUNT page was dropped on 2 Nov at the user's request: 4 tabs, and the rail ends after CONTROLS.
  const Q4 = ["AUTO", "LOW", "MEDIUM", "HIGH"];
  // ★ picks applied (PLAN.md §8): hidden until their systems exist = Language, Announcer; the live settings the Figma
  // pages left out come back as extra rows (D12); binds hide on touch (D15).
  const KEYS = [["SHOOT", "Fire the weapon in your hand", "LMB", "RT"], ["AIM", "Aim down the sights", "RMB", "L3"],
    ["RELOAD", "Refill the magazine from your ink tank", "R", "X"], ["MELEE", "A quick swing at close range", "F", "R3"],
    ["GRENADE", "Hold to aim, let go to throw", "G", "B"], ["INSPECT", "Show off the gun in your hand", "V", "▼"],
    ["SQUID FORM", "Hold to swim as a squid", "LSHIFT", "LT"], ["JUMP", "Jump", "SPACE", "A"], ["CROUCH / SLIDE", "Drop into a fast slide", "C", "LB"],
    ["PRIMARY", "Switch to your primary weapon", "1", "◀"], ["SECONDARY", "Switch to your secondary weapon", "2", "▲"],
    ["UTILITY", "Switch to your utility", "3", "▶"], ["SPECIAL", "Use your special once it is charged", "Q", "Y"],
    ["EMOTE", "Open the emote wheel", "B", "▼"], ["MAP", "Open the stage map", "M", "VIEW"], ["SCORE-BOARD", "Hold to show the score-board", "TAB", "—"],
    ["LOBBY", "Leave the round for the lobby", "L", "—"], ["FREE CURSOR", "Hold to free the mouse cursor", "LALT", "—"]]
    .map(([title, desc, key, pad]) => ({ t: "key", title, desc, key, pad, kb: true }));
  FS.PAGES = [
    { key: "GENERAL", sub: "Tune how InkShot looks, sounds and plays.", rows: [
      { t: "slider", title: "MUSIC", desc: "Background music volume", v: 60, min: 0, max: 100 },
      { t: "slider", title: "SOUND EFFECTS", desc: "Jumps, slides, pickups and UI sounds", v: 85, min: 0, max: 100 },
      { t: "toggle", title: "CAMERA SHAKE", desc: "Shake the camera on hits and landings", on: 1 },
      { t: "toggle", title: "SHOW FPS", desc: "Display your frame rate in the corner", on: 0 },
      { t: "picker", title: "GRAPHICS QUALITY", desc: "Lower it for smoother runs on older devices", opts: Q4, sel: 0 },
    ] },
    { key: "AUDIO", sub: "Set how loud the music, effects and voices are.", rows: [
      { t: "slider", title: "MASTER VOLUME", desc: "Turns every sound in the game up or down", v: 80, min: 0, max: 100 },
      { t: "slider", title: "MUSIC", desc: "Background music volume", v: 60, min: 0, max: 100 },
      { t: "slider", title: "SOUND EFFECTS", desc: "Jumps, slides, pickups and UI sounds", v: 85, min: 0, max: 100 },
      { t: "slider", title: "WEAPONS", desc: "Shots, reloads and hits", v: 100, min: 0, max: 100 },
      { t: "slider", title: "MOVEMENT", desc: "Footsteps, jumps, slides and swimming", v: 100, min: 0, max: 100 },
      { t: "slider", title: "UI SOUNDS", desc: "Clicks and menu sounds", v: 85, min: 0, max: 100 },
      { t: "toggle", title: "HIT SOUNDS", desc: "Play a sound when your shots land", on: 1 },
      { t: "toggle", title: "MUTE IN BACKGROUND", desc: "Silence the game when you tab out", on: 0 },
    ] },
    { key: "GRAPHICS", sub: "Choose between a sharper picture and smoother play.", rows: [
      { t: "picker", title: "GRAPHICS QUALITY", desc: "Lower it for smoother runs on older devices", opts: Q4, sel: 0 },
      { t: "slider", title: "FIELD OF VIEW", desc: "See more of the arena around you", v: 82, min: 65, max: 100 },
      { t: "toggle", title: "SHADOWS", desc: "Turn off for a big FPS boost", on: 1 },
      { t: "picker", title: "PARTICLES", desc: "Sparks, smoke and splash effects", opts: ["LOW", "MEDIUM", "HIGH"], sel: 2 },
      { t: "toggle", title: "COLORBLIND INKS", desc: "Swap team inks for ones that are easier to tell apart", on: 0 },
      { t: "slider", title: "UI SCALE", desc: "Make menus and the HUD bigger or smaller", v: 100, min: 80, max: 120 },
      { t: "header", title: "CROSSHAIR" },
      { t: "preview", title: "CROSSHAIR PREVIEW", desc: "Every change shows here right away" },
      { t: "slider", title: "DOT SIZE", desc: "The dot in the middle", v: 3, min: 0, max: 10, int: true, xh: "dot" },
      { t: "slider", title: "LINE WIDTH", desc: "How thick the four lines are", v: 3, min: 0, max: 10, int: true, xh: "width" },
      { t: "slider", title: "LINE LENGTH", desc: "How long the four lines are", v: 8, min: 0, max: 30, xh: "len" },
      { t: "slider", title: "RED", desc: "Crosshair color: red", v: 255, min: 0, max: 255, tint: "#ff5c6c", xh: "r" },
      { t: "slider", title: "GREEN", desc: "Crosshair color: green", v: 255, min: 0, max: 255, tint: "#49f365", xh: "g" },
      { t: "slider", title: "BLUE", desc: "Crosshair color: blue", v: 255, min: 0, max: 255, tint: "#4d8dff", xh: "b" },
      { t: "toggle", title: "OUTLINE", desc: "A dark edge so it shows on bright ink", on: 1, xh: "outline" },
      { t: "slider", title: "OUTLINE OPACITY", desc: "How dark the edge is", v: 80, min: 0, max: 100, xh: "oo" },
    ] },
    { key: "CONTROLS", sub: "Change how aiming feels and which keys do what.", rows: [
      { t: "slider", title: "SENSITIVITY", desc: "How fast the camera turns with your mouse", v: 1, min: 0.2, max: 3 },
      { t: "slider", title: "AIM SENSITIVITY", desc: "Camera speed while you are zoomed in", v: 1, min: 0.2, max: 3 },
      { t: "toggle", title: "INVERT CAMERA", desc: "Flip the up and down look", on: 0 },
      { t: "picker", title: "AIM MODE", desc: "Hold right click to zoom, or tap to switch", opts: ["HOLD", "TOGGLE"], sel: 0, pc: true },
      { t: "slider", title: "AIM ZOOM", desc: "How far the view zooms in when you aim", v: 1, min: 0, max: 1 },
      { t: "toggle", title: "TOGGLE SQUID", desc: "Tap to swim as a squid instead of holding", on: 0 },
      { t: "header", title: "KEY BINDS", hint: "Click a key, then press a new one", padHint: "Fixed on a controller", kb: true },
    ].concat(KEYS), pad: [3, { t: "toggle", title: "AIM ASSIST", desc: "Gently pulls your aim onto targets", on: 1 }] },
  ];
  const NT = FS.PAGES.length;   // tabs on the rail

  // ---------- geometry ----------
  // Board = FinalSettings 1467:618 in Figma px (relative to the 1920 x 1080 group). Texts are Figma text-box tops.
  const BOARD = {
    board: true,
    panel: { x: 505.54, y: 134, w: 1389.74, h: 806.68 },
    head: { tx: 537.94, ty: 158.68, ts: 49, sub: true, sx: 541.25, sy: 219.65, ss: 17, dx: 539.38, dy: 260.43, dw: 1322.55 },
    list: { x: 529.71, w: 1341.89, rowH: 76.8, tops: [285.68, 374.67, 463.68, 551.31, 639.63, 728.68], step: 88.6, clipTop: 272, clipBottom: 818 },
    rin: { tx: 22.8, ty: 14.2, ts: 24, dx: 24.68, dy: 46, ds: 15, right: 1311.2, k: 1, trackW: 445.12, stepper: false },
    foot: { ver: true, vx: 553.88, vy: 865.51, vs: 15, fs: 26, reset: { x: 1479.08, y: 846, w: 176.96, h: 55.68 }, save: { x: 1663.37, y: 846, w: 176.96, h: 55.68 } },
    // gap: the even gap of the five-tab rail (top 144.75, bottom 846.52); with four tabs the rail ends after CONTROLS
    rail: { x: 16.82, w: 401.41, top: 144.75, gap: 21.695, actH: 144.07, inH: 117.73, actS: 40, inS: 46, actLX: 27.45 },
    back: { x: 17, y: 970, w: 265.29, h: 83.47, s: 40 },
  };
  const railEnd = (r) => { r.bottom = r.top + r.actH + (NT - 1) * (r.inH + r.gap); return r; };
  railEnd(BOARD.rail);
  function touchGeom(W, H, kind) {
    const phone = kind === "phone";
    const safe = phone ? 57 : 30, railW = phone ? 208 : 290, kt = railW / 401.41, tabGap = phone ? 8 : 14;
    const panel = { x: safe + railW + (phone ? 18 : 20), y: phone ? 14 : 22 };
    panel.w = W - safe - panel.x; panel.h = H - 2 * panel.y;
    const list = phone
      ? { x: panel.x + 14, w: panel.w - 28, rowH: 72, gap: 8, top: panel.y + 70, clipTop: panel.y + 64, clipBottom: panel.y + panel.h - 68 }
      : { x: panel.x + 16, w: panel.w - 32, rowH: 76, gap: 10, top: panel.y + 116, clipTop: panel.y + 108, clipBottom: panel.y + panel.h - 80 };
    list.step = list.rowH + list.gap;
    const bk = phone ? { w: 141.6, h: 44.5, fs: 21 } : { w: 159, h: 50, fs: 23 };
    const by = panel.y + panel.h - (phone ? 13 : 20) - bk.h, sx = panel.x + panel.w - (phone ? 22 : 24) - bk.w;
    const railTop = phone ? 74 : 112;
    return {
      board: false, phone, panel,
      head: phone ? { tx: panel.x + 24, ty: panel.y + 14, ts: 30, sub: false, dx: panel.x + 22, dy: panel.y + 58, dw: panel.w - 44 }
        : { tx: panel.x + 26, ty: panel.y + 20, ts: 40, sub: true, sx: panel.x + 28, sy: panel.y + 70, ss: 16, dx: panel.x + 24, dy: panel.y + 100, dw: panel.w - 48 },
      list,
      rin: phone ? { tx: 18, ty: 10, ts: 22, dx: 19, dy: 39, ds: 18, right: list.w - 18, k: 0.82, trackW: 190, stepper: true }
        : { tx: 20, ty: 13, ts: 22, dx: 21, dy: 44, ds: 15, right: list.w - 18, k: 0.86, trackW: 190, stepper: true },
      foot: { ver: !phone, vx: panel.x + 28, vy: panel.y + panel.h - 44, vs: 14, fs: bk.fs,
        reset: { x: sx - (phone ? 8 : 10) - bk.w, y: by, w: bk.w, h: bk.h }, save: { x: sx, y: by, w: bk.w, h: bk.h } },
      rail: railEnd({ x: safe, w: railW, top: railTop, gap: tabGap, actH: 144.07 * kt, inH: 117.73 * kt,
        actS: 40 * kt, inS: 46 * kt, actLX: 27.45 * kt }),
      back: phone ? { x: safe, y: H - 14 - 52, w: 166, h: 52, s: 25 } : { x: safe, y: H - 24 - 62, w: 197, h: 62, s: 30 },
    };
  }

  // ---------- DOM helpers ----------
  const h = (tag, cls, parent) => K.h(tag, cls, parent);
  const place = (e, x, y, w, ht) => { e.style.left = x + "px"; e.style.top = y + "px"; if (w != null) e.style.width = w + "px"; if (ht != null) e.style.height = ht + "px"; return e; };
  const img = (parent, file, x = 0, y = 0, w = null, ht = null) => { const e = h("img", "fs-img", parent); e.src = ART + file; return place(e, x, y, w, ht); };
  const div = (parent, cls, x, y, w, ht) => place(h("div", cls || "fs-abs", parent), x, y, w, ht);
  // text at a Figma text-box top (AUTO line height 1.21): FredokaOne with line-height 1 sits 0.105 em lower
  const txt = (parent, s, x, y, size, color = "#fff") => {
    const e = h("div", "fs-txt", parent); e.textContent = s; e.style.fontSize = size + "px"; e.style.color = color;
    return place(e, x, y + 0.105 * size);
  };
  const w100 = (e) => (e.offsetWidth / parseFloat(e.style.fontSize)) * 100; // text width at 100 px
  const bump = (q) => Math.sin(Math.PI * q);
  let uid = 0;

  // ---------- textures (ui-resources.com, the user's 2 Nov ask): the same overlays as the Figma pages ----------
  // hf / hb = fine / bold halftone corners. (st = stripes and gr = grunge were removed from every frame at the user's
  // 2 Nov ask; their files stay in art/tex so they can come back.) clip = [art file, x, y, w, h]: the element's own art, placed in the layer's box, clips the layer to
  // its shape (the Figma "Shape" mask); fade = a CSS gradient that fades it (the Figma "Fade" mask).
  const TEX = (FS.TEX = { on: true });
  FS.SPLATS = { on: true };   // the corner splats round the frame (the user's 2 Nov ask, from Map Voting)
  const TEXF = { st: "tex_stripes.png", gr: "tex_grunge.png", hf: "tex_halftone_fine.png", hb: "tex_halftone_bold.png" };
  const texClip = (e, x, y, w, ht) => { if (!e) return; const s = e.style, f = e._fade ? ", 100% 100%" : "", f0 = e._fade ? ", 0 0" : "";
    s.webkitMaskSize = s.maskSize = `${w}px ${ht}px${f}`; s.webkitMaskPosition = s.maskPosition = `${x}px ${y}px${f0}`; };
  const tex = (parent, kind, x, y, w, ht, o, opt = {}) => {
    if (!TEX.on) return null;
    const e = div(parent, "fs-tex", x, y, w, ht), s = e.style;
    if (w == null) { s.width = "100%"; s.height = "100%"; }
    s.backgroundImage = `url(${ART}tex/${TEXF[kind]})`;
    s.backgroundSize = opt.tile ? `${opt.tile[0]}px ${opt.tile[1]}px` : "100% 100%";
    s.backgroundRepeat = opt.tile ? "repeat" : "no-repeat";
    if (opt.pos) s.backgroundPosition = opt.pos;
    if (opt.radius) s.borderRadius = opt.radius;
    s.opacity = e._o = o;
    const masks = [];
    if (opt.clip) masks.push(`url(${ART}${opt.clip[0]})`);
    if (opt.fade) { masks.push(opt.fade); e._fade = !!opt.clip; }
    if (masks.length) {
      s.webkitMaskImage = s.maskImage = masks.join(", "); s.webkitMaskRepeat = s.maskRepeat = "no-repeat";
      if (masks.length > 1) { s.webkitMaskComposite = "source-in"; s.maskComposite = "intersect"; }
      if (opt.clip) texClip(e, ...opt.clip.slice(1)); else s.webkitMaskSize = s.maskSize = "100% 100%";
    }
    return e;
  };


  // ---------- ink splats: the game's InkSplat language (reference/ui_motion/PLAN.md §2.2), switchable ----------
  // TS = the kit's TimeScale. The ink runs at your 10-09 quarter speed; buttons, knobs and pickers keep the fast pace.
  // size: one knob for how big every splat is (0.6 = scaled down at the user's request; 1 = the kit's full size)
  const INK = (FS.INK = { on: true, TS: 4, size: 0.6, green: "#49f365", dark: "#1f9c3c", red: "#ff3d5e", gold: "#ffc83d" });
  const PRE = { Splat: [0.2, 1.12, 0.09, 0.23, 24], Panel: [0.6, 1.04, 0.1, 0.24, 4], Stamp: [1.6, 0.96, 0.08, 0.18, 6], Dot: [0, 1.15, 0.06, 0.14, 0] };
  const q4 = (u) => 1 - Math.pow(1 - u, 4), c3 = (u) => 1 - Math.pow(1 - u, 3);
  FS.landS = (t, p) => { const [st, pk, pa, rest] = PRE[p]; if (t <= 0) return st; if (t < pa) return st + (pk - st) * q4(t / pa); if (t < rest) return pk + (1 - pk) * c3((t - pa) / (rest - pa)); return 1; };
  const landTurn = (t, p, sign) => sign * PRE[p][4] * (1 - q4(Math.min(1, Math.max(0, t) / PRE[p][3])));
  let inkSeed = 7;
  const rnd = () => ((inkSeed = (inkSeed * 16807) % 2147483647) / 2147483647);
  let CUR = { fx: null };   // the screen being built; controls keep a reference and call its fx later
  function makeFx(root, W, H) {
    const top = div(root, "fs-abs", 0, 0, W, H); top.style.pointerEvents = "none";   // droplets fly over everything
    const k0 = () => root.getBoundingClientRect().width / W;
    const box = (el) => { const R0 = root.getBoundingClientRect(), k = R0.width / W, r = el.getBoundingClientRect(); return { x: (r.left - R0.left) / k, y: (r.top - R0.top) / k, w: r.width / k, h: r.height / k }; };
    function drops(cx, cy, r, n, color, o = {}) {
      const S = INK.size; r *= S; n = Math.max(2, Math.round(n * (0.5 + 0.5 * S)));
      for (let i = 0; i < n; i++) {
        const a = (i / n) * Math.PI * 2 + (rnd() - 0.5) * 0.7, d0 = 0.9 * r, dist = (0.15 + 0.45 * rnd()) * r * (o.spread || 1);
        const size = (o.size || 10) * (0.4 + 0.6 * S) * (0.6 + 0.8 * rnd()), sit = 0.35 + 0.2 * rnd(), t0 = K.t + (o.delay || 0);
        const e = div(top, "fs-drop", 0, 0, size, size); e.style.background = color; e.style.opacity = 0;
        let gone = false;
        K.onRender((t) => {
          if (gone) return;
          const u = (t - t0) / INK.TS; if (u < 0) return;
          const end = 0.25 + sit + 0.3;
          if (u >= end) { gone = true; e.remove(); return; }
          const fly = 1 - Math.exp(-14 * u), x = cx + Math.cos(a) * (d0 + dist * fly), y = cy + Math.sin(a) * (d0 + dist * fly) + 14 * u * u;
          const str = 1 + 1.4 * Math.exp(-14 * u), dry = u > 0.25 + sit ? Math.min(1, (u - 0.25 - sit) / 0.3) : 0, sc = 1 - 0.6 * dry;
          e.style.transform = `translate(${x - size / 2}px, ${y - size / 2}px) rotate(${a}rad) scale(${str * sc}, ${sc})`;
          e.style.opacity = 1 - dry * dry;
        });
      }
    }
    // a splat picture behind `target` (in its parent, just under it). kind: burst (press) | land (lands, holds, fades)
    function splat(target, color, o = {}) {
      const parent = o.parent || target.parentNode, before = o.before || target, k = k0();
      const rp = parent.getBoundingClientRect(), rt = target.getBoundingClientRect();
      const cx = (rt.left + rt.width / 2 - rp.left) / k, cy = (rt.top + rt.height / 2 - rp.top) / k;
      // fit: stretch the splat to the target's own width and height (a wide panel gets a wide splat), no size knob
      const sw = o.fit ? (o.size * rt.width) / k : ((o.size || 1.5) * INK.size * Math.max(rt.width, rt.height)) / k;
      const sh = o.fit ? ((o.sizeH || o.size) * rt.height) / k : sw, size = Math.max(sw, sh);
      const e = document.createElement("div"); e.className = "fs-ink"; parent.insertBefore(e, before);
      e.style.left = cx - sw / 2 + "px"; e.style.top = cy - sh / 2 + "px"; e.style.width = sw + "px"; e.style.height = sh + "px";
      e.style.background = color; e.style.opacity = 0;
      const img = `url(${ART}ink/splat${1 + Math.floor(rnd() * 5)}.webp)`; e.style.webkitMaskImage = e.style.maskImage = img;
      // a fitted (stretched) splat keeps its orientation: turning a wide box would swing its lobes up and down
      const sign = o.fit ? 0 : rnd() < 0.5 ? -1 : 1, rot0 = o.fit ? (rnd() < 0.5 ? 0 : 180) : rnd() * 360, t0 = K.t + (o.delay || 0), kind = o.kind || "burst", pre = o.preset || "Splat";
      const hold = o.hold != null ? o.hold : 0.3, fade = o.fade != null ? o.fade : 0.35;
      let gone = false;
      K.onRender((t) => {
        if (gone) return;
        const u = (t - t0) / INK.TS; if (u < 0) return;
        let sc, al = 1, rot = rot0;
        if (kind === "burst") {
          if (u < 0.08) sc = 0.35 + 0.65 * q4(u / 0.08);
          else { const v = (u - 0.08) / 0.32; if (v >= 1) { gone = true; e.remove(); return; } sc = 1 + 0.12 * v; al = 1 - v * v; }
        } else {
          const rest = PRE[pre][3];
          sc = FS.landS(u, pre); rot += landTurn(u, pre, sign);
          if (u > rest + hold) { const v = (u - rest - hold) / fade; if (v >= 1) { gone = true; e.remove(); return; } al = 1 - v * v; }
        }
        e.style.opacity = al * (o.alpha || 1); e.style.transform = `rotate(${rot}deg) scale(${sc})`;
      });
      return { cx, cy, size };
    }
    const centre = (t) => { const b = box(t); return [b.x + b.w / 2, b.y + b.h / 2, Math.max(b.w, b.h) / 2]; };
    const live = (fn) => (...a) => { if (INK.on) fn(...a); };
    return {
      // Press: a splat bursts behind the button, 6-8 droplets
      press: live((target, color = INK.green, n = 7, size = 1.5) => { splat(target, color, { kind: "burst", size }); const [x, y, r] = centre(target); drops(x, y, r * size * 0.55, n, color); }),
      // Land: a splat lands behind (Splat preset), sits, fades; optional darker flash first (Flash reaction)
      land: live((target, color = INK.green, o = {}) => {
        if (o.flash) splat(target, INK.dark, Object.assign({}, o, { kind: "land" }));
        splat(target, color, Object.assign({}, o, { kind: "land", delay: o.flash ? 0.05 * INK.TS : 0, size: (o.size || 1.4) * (o.flash ? 0.97 : 1), sizeH: o.sizeH ? o.sizeH * (o.flash ? 0.97 : 1) : undefined }));
        if (o.drops) { const [x, y, r] = centre(target); drops(x, y, r * (o.size || 1.4) * 0.5, o.drops, color, { delay: 0.04 * INK.TS }); }
      }),
      // Hover / gamepad select: 2-3 small droplets flick off once
      flick: live((target, color = INK.green, n = 3) => { const [x, y, r] = centre(target); drops(x, y, Math.min(r, 70) * 0.9, n, color, { size: 7, spread: 0.6 }); }),
      // Dot: a small plop (slider release, stepper)
      dot: live((target, color = INK.green, n = 3) => { splat(target, color, { kind: "land", preset: "Dot", size: 2.2, hold: 0.15, fade: 0.3 }); const [x, y, r] = centre(target); drops(x, y, r * 1.6, n, color, { size: 7 }); }),
      // Spray: droplets only, from a point in root px (the selected-tab splat lands itself)
      spray: live((x, y, r, n, color = INK.green, delay = 0) => drops(x, y, r, n, color, { delay })),
    };
  }

  // ---------- row controls ----------
  function slider(el, s, R, h0) {
    const H = CUR, k = R.k, valX = R.right - 30.46 * k, trackX = valX - 47.1 * k - R.trackW, th = 10 * k, ty = h0 / 2 - 0.55 * k - th / 2;
    const track = div(el, "fs-track", trackX, ty, R.trackW, th), fill = div(el, "fs-fill", trackX, ty, th, th);
    track.style.borderRadius = fill.style.borderRadius = 4.8 * k + "px";
    const ks = 19.07 * k, knob = div(el, "fs-knob", 0, h0 / 2 - 0.6 * k - ks / 2, ks, ks);
    const fmt = s.max <= 10 && !s.int ? fmt2 : fmt0;
    if (s.tint) fill.style.background = s.tint;
    const value = txt(el, fmt(s.v), valX, h0 / 2 + (24.55 - 38.4) * k, 23 * k);
    const f = K.val((s.v - s.min) / (s.max - s.min)), hov = K.val(0), drag = K.val(0), tick = K.val(0);
    let driver = null;
    K.onRender(() => {
      if (driver) f.set(K.clamp(driver()));
      fill.style.width = Math.max(th, f.v * R.trackW) + "px";
      knob.style.left = trackX + f.v * R.trackW - ks / 2 + "px";
      const g = Math.max(hov.v, drag.v);
      knob.style.transform = `scale(${1 + 0.34 * g})`;
      knob.style.boxShadow = `0 0 ${12 * g}px rgba(73,243,101,${0.85 * g})`;
      value.textContent = fmt(s.min + f.v * (s.max - s.min));
      value.style.transform = `scale(${1 + 0.12 * tick.v})`;
    });
    return { kind: "slider", f, hov, drag, tick, knob, track,
      set(v, ms = 320) { f.to((v - s.min) / (s.max - s.min), ms, "outCubic"); },
      value: (fr) => s.min + fr * (s.max - s.min),
      drive(fn) { driver = fn; },
      plop() { H.fx && H.fx.dot(knob, INK.green, 3); } };
  }

  function toggle(el, s, R, h0) {
    const H = CUR, k = R.k, pw = 102.48 * k, ph = 41.28 * k, px = R.right - pw, py = h0 / 2 - ph / 2 - 0.5 * k;
    const pill = div(el, "fs-pill", px, py, pw, ph);
    const ks = 40 * k, knob = div(el, "fs-knob", px, py + (ph - ks) / 2, ks, ks);
    const onL = txt(el, "ON", px + 19.56 * k, py + 11.45 * k, 15 * k), offL = txt(el, "OFF", px + 51.36 * k, py + 11.86 * k, 15 * k, C.desc);
    const on = K.val(s.on), hov = K.val(0), sq = K.val(0), flash = K.val(0);
    K.onRender(() => {
      const p = on.v;
      pill.style.background = K.mix(C.off, C.green, p);
      pill.style.boxShadow = `0 0 ${11.52 * k * (1 + 0.8 * hov.v + 1.4 * flash.v)}px rgba(73,243,101,${Math.min(1, 0.55 * p + 0.5 * flash.v)})`;
      knob.style.left = px + 1 * k + p * (pw - ks - 2 * k) + "px";
      knob.style.transform = `scale(${1 + 0.06 * hov.v}) scaleX(${1 + 0.24 * sq.v})`;
      onL.style.opacity = p; offL.style.opacity = 1 - p;
    });
    return { kind: "toggle", on, hov, pill, knob,
      flip(to) { const t = to == null ? (on.b > 0.5 ? 0 : 1) : to; on.to(t, 240, "outCubic"); sq.play(bump, 240); if (t) { flash.play(bump, 420); K.after(130, () => H.fx && H.fx.press(knob, INK.green, 6, 2.0)); } } };
  }

  function picker(el, s, R, h0) {
    const H = CUR, k = R.k;
    const opts = s.opts.map((o, i) => {
      const g = div(el, "fs-abs", 0, 0);
      const a = img(g, "option.png"), b = img(g, "option_sel.png");
      const lab = txt(g, o, 0, 0, 17 * k, C.desc);
      const lw = w100(lab);
      return { g, a, b, lab, lw, sel: K.val(i === s.sel ? 1 : 0), hov: K.val(0), pop: K.val(0),
        wU: Math.max(112.15 * k, (lw * 17 * k) / 100 + 36 * k), wS: Math.max(140.99 * k, (lw * 26 * k) / 100 + 40 * k) };
    });
    K.onRender(() => {
      let right = R.right;
      for (let i = opts.length - 1; i >= 0; i--) {
        const o = opts[i], p = o.sel.v;
        const w = o.wU + (o.wS - o.wU) * p, hh = (45.12 + 10.88 * p) * k, x = right - w, y = h0 / 2 - hh / 2 - 0.5 * k;
        place(o.g, x, y, w, hh);
        o.g.style.transform = `scale(${1 + 0.05 * o.hov.v + 0.08 * o.pop.v})`;
        place(o.a, 0, 0, w, hh); o.a.style.opacity = 1 - p; o.a.style.filter = `brightness(${1 + 1.1 * o.hov.v * (1 - p)})`;
        const sx = w / 140.99, sy = hh / 56;
        place(o.b, -15 * sx, -15 * sy, 171 * sx, 86 * sy); o.b.style.opacity = p;
        o.b.style.filter = o.hov.v > 0.01 ? `drop-shadow(0 0 ${10 * o.hov.v}px rgba(73,243,101,.9))` : "none";
        const size = (17 + 9 * p) * k;
        o.lab.style.fontSize = size + "px";
        o.lab.style.left = (w - (o.lw * size) / 100) / 2 + "px";
        o.lab.style.top = (hh - size) / 2 + 0.06 * size + "px";
        o.lab.style.color = K.mix(C.desc, "#ffffff", Math.max(p, o.hov.v));
        right = x - 9.7 * k;
      }
    });
    return { kind: "picker", opts, cur: s.sel,
      select(i) { this.cur = i; opts.forEach((o, j) => o.sel.to(j === i ? 1 : 0, 230, "outCubic")); opts[i].pop.play(bump, 280);
        K.after(60, () => H.fx && H.fx.land(opts[i].g, INK.green, { size: 1.45, hold: 0.12, fade: 0.3, drops: 6 })); } };
  }

  // touch layouts: one wide button with arrows (thumb-sized) instead of 3-4 side-by-side options
  function stepper(el, s, R, h0) {
    const H = CUR, k = R.k, w = 232 * k, hh = 46 * k, x = R.right - w, y = h0 / 2 - hh / 2;
    const g = div(el, "fs-abs", x, y, w, hh);
    img(g, "option.png", 0, 0, w, hh);
    const clip = div(g, "fs-clip", 44 * k, 0, w - 88 * k, hh);
    const labs = s.opts.map((o) => { const l = txt(clip, o, 0, 0, 21 * k); return { l, lw: w100(l) }; });
    const arrow = (left) => { const a = img(g, "dropdown_arrow.png", left ? 14 * k : w - 34 * k, hh / 2 - 9 * k, 20 * k, 15 * k); a.style.filter = "invert(1)"; a.style.transform = `rotate(${left ? 90 : -90}deg)`; return a; };
    const aL = arrow(true), aR = arrow(false);
    const pos = K.val(s.sel), nudge = K.val(0), hov = K.val(0);
    K.onRender(() => {
      const cw = w - 88 * k;
      labs.forEach((o, i) => {
        const d = i - pos.v, size = 21 * k;
        o.l.style.left = (cw - (o.lw * size) / 100) / 2 + d * cw * 0.8 + "px";
        o.l.style.top = (hh - size) / 2 + 0.06 * size + "px";
        o.l.style.opacity = K.clamp(1 - Math.abs(d) * 1.5);
      });
      aL.style.opacity = pos.b <= 0.01 ? 0.3 : 1; aR.style.opacity = pos.b >= labs.length - 1.01 ? 0.3 : 1;
      g.style.transform = `scale(${1 - 0.04 * nudge.v + 0.03 * hov.v})`;
    });
    return { kind: "stepper", cur: s.sel, hov, g,
      select(i) { this.cur = i; pos.to(i, 240, "outCubic"); nudge.play(bump, 160); H.fx && H.fx.flick(g, INK.green, 3); } };
  }

  function dropdown(el, row, s, R, h0, up) {
    const k = R.k, w = 214.08 * k, hh = 45.84 * k, x = R.right - w - 0.83 * k, y = h0 / 2 - hh / 2 - 0.7 * k;
    const g = div(el, "fs-abs", x, y, w, hh);
    const itemH = 40 * k, listH = s.list.length * itemH + 16 * k;
    const list = div(g, "fs-clip", 0, hh - 8 * k, w, 0), inner = div(list, "fs-abs", 0, 0, w, listH);   // up: unrolls above the box
    img(inner, "dropdown.png", 0, 0, w, listH);
    const hl = div(inner, "fs-abs", 8 * k, 8 * k, w - 16 * k, itemH - 4 * k); hl.style.background = C.green; hl.style.borderRadius = 6 * k + "px";
    const items = s.list.map((o, i) => txt(inner, o, 22 * k, 8 * k + i * itemH + (itemH - 4 * k - 17 * k) / 2 - 0.105 * 17 * k + 1 * k, 17 * k, C.ink));
    const face = img(g, "dropdown.png", 0, 0, w, hh);
    const lab = txt(g, s.val, 0, 12.19 * k, 17 * k, C.ink);
    const arr = img(g, "dropdown_arrow.png", 169 * k, 11.9 * k, 29 * k, 22 * k);
    const open = K.val(0), hov = K.val(0), cur = K.val(s.list.indexOf(s.val)), pop = K.val(0);
    let shown = s.val;
    K.onRender(() => {
      const o = open.v, Hc = Math.max(0, (listH + 8 * k) * o);
      list.style.height = Hc + "px";
      list.style.top = (up ? 8 * k - Hc : hh - 8 * k) + "px"; inner.style.top = (up ? Hc - listH - 8 * k : 0) + "px";
      list.style.opacity = o > 0.01 ? 1 : 0;
      hl.style.top = 8 * k + cur.v * itemH + "px";
      items.forEach((t, i) => { t.style.opacity = K.clamp(o * (s.list.length + 1) - i); t.style.color = Math.abs(cur.v - i) < 0.5 ? "#fff" : C.ink; });
      arr.style.transform = `rotate(${180 * o}deg)`;
      lab.textContent = shown;
      lab.style.left = 57.5 * k - lab.offsetWidth / 2 + "px";
      g.style.transform = `scale(${1 + 0.04 * hov.v + 0.05 * pop.v})`;
      row.el.style.zIndex = o > 0.01 ? 40 : "";
    });
    return { kind: "dropdown", open, hov, g, items,
      show() { open.to(1, 200, "outCubic"); },
      hover(i) { cur.to(i, 140, "outCubic"); },
      pick(i) { cur.to(i, 120, "outCubic"); K.after(160, () => { open.to(0, 160, "inCubic"); shown = s.list[i]; pop.play(bump, 240); }); } };
  }

  function keycap(el, s, R, h0, pad) {
    const H = CUR, k = R.k;
    if (pad) { // controller: the fixed button glyph (pad binds aren't rebindable, PLAN.md §6.2)
      if (s.pad === "—") { const d = txt(el, "—", R.right - 34 * k, h0 / 2 - 13 * k, 24 * k, "#6a6a6a"); return { kind: "padglyph", g: d, listen() {}, bind() {}, deny() {} }; }
      const round = /^[ABXY]$/.test(s.pad), sz = 46 * k, w = round ? sz : Math.max(58 * k, (s.pad.length * 15 + 26) * k);
      const col = { A: "#3fb34f", B: "#e0473f", X: "#3d7fe0", Y: "#e6b621" }[s.pad] || "#2b2b2b";
      const gl = div(el, "fs-glyph" + (round ? "" : " sq"), R.right - w, h0 / 2 - sz / 2, w, sz);
      gl.style.background = col; gl.style.fontSize = (round ? 24 : 19) * k + "px"; gl.style.boxShadow = "0 3px 0 rgba(0,0,0,.45)"; gl.textContent = s.pad;
      return { kind: "padglyph", g: gl, listen() {}, bind() {}, deny() {} };
    }
    const w = 124 * k, fh = 45.84 * k, x = R.right - w, y = h0 / 2 - (fh + 4 * k) / 2;
    const g = div(el, "fs-abs", x, y, w, fh + 4 * k);
    const lip = img(g, "dropdown.png", 0, 4 * k, w, fh); lip.style.filter = "brightness(.55)";
    const faceWrap = div(g, "fs-abs", 0, 0, w, fh);
    img(faceWrap, "dropdown.png", 0, 0, w, fh);
    const lab = txt(faceWrap, s.key, 0, 0, 19 * k, C.ink), hint = txt(faceWrap, "PRESS A KEY", 0, 0, 14 * k, C.ink);
    const press = K.val(0), listen = K.val(0), pop = K.val(0), shake = K.val(0), red = K.val(0), hov = K.val(0);
    let key = s.key;
    K.onRender((t) => {
      faceWrap.style.top = 4 * k * press.v + "px";
      lab.textContent = key;
      lab.style.left = (w - lab.offsetWidth) / 2 + "px"; lab.style.top = (fh - 19 * k) / 2 + 1 * k + "px";
      hint.style.left = (w - hint.offsetWidth) / 2 + "px"; hint.style.top = (fh - 14 * k) / 2 + 1 * k + "px";
      const pulse = 0.55 + 0.45 * Math.cos(t * Math.PI * 2 * 1.4);
      lab.style.opacity = 1 - listen.v; hint.style.opacity = listen.v * pulse;
      const glow = Math.max(listen.v * (0.6 + 0.4 * pulse), hov.v * 0.6);
      g.style.filter = red.v > 0.01 ? `drop-shadow(0 0 ${14 * red.v}px rgba(255,61,94,.95))` : glow > 0.01 ? `drop-shadow(0 0 ${14 * glow}px rgba(73,243,101,.95))` : "none";
      g.style.transform = `translateX(${shake.v}px) scale(${1 + 0.15 * pop.v + 0.04 * hov.v})`;
    });
    return { kind: "key", g, press, listen, hov,
      listen() { press.to(1, 70, "outQuad"); press.to(0, 140, "outQuad", 70); listen.to(1, 160); },
      bind(nk) { listen.to(0, 100); key = nk; pop.play(bump, 260); H.fx && H.fx.land(g, INK.green, { size: 1.5, hold: 0.12, fade: 0.3, drops: 6 }); },
      deny() { shake.play((q) => Math.sin(q * Math.PI * 6) * 7 * (1 - q), 300); red.play(bump, 600); H.fx && H.fx.press(g, INK.red, 5, 1.3); } };
  }

  // ---------- one row ----------
  function buildRow(layer, s, y, G, mode, ctx, rh) {
    const L = G.list, R = G.rin, k = R.k;
    if (s.t === "header") {   // a section label + rule (+ a hint on the right); no background, not focusable
      const el = div(layer, "fs-abs", L.x, y, L.w, rh);
      const size = 20 * k, lab = txt(el, s.title, R.tx, (rh - size) / 2 - 0.105 * size, size, "#c8c8c8"); lab.style.letterSpacing = "0.06em";
      const hs = mode === "console" ? s.padHint : s.hint;
      const hint = hs ? txt(el, hs, 0, (rh - 15 * k) / 2 - 0.105 * 15 * k, 15 * k, "#8a8a8a") : null;
      const line = div(el, "fs-abs", 0, rh / 2 - 1, 10, 1.92); line.style.background = "#333";
      const row = { el, spec: s, y, h: rh, header: true, a: K.val(1), dy: K.val(0), hov: K.val(0), red: K.val(0), hide: K.val(0) };
      K.onRender(() => {
        const lx = R.tx + lab.offsetWidth + 16 * k, hx = hint ? L.w - 22 * k - hint.offsetWidth : L.w - 22 * k;
        if (hint) hint.style.left = hx + "px";
        line.style.left = lx + "px"; line.style.width = Math.max(10, hx - 16 * k - lx) + "px";
        el.style.opacity = row.a.v; el.style.transform = `translateY(${row.dy.v}px)`;
      });
      return row;
    }
    const el = div(layer, "fs-abs", L.x, y, L.w, rh);
    const bg = h("div", "fs-rowbg", el);
    const tShift = (rh - L.rowH) / 2;   // taller rows keep their title block centred
    const title = txt(el, s.title, R.tx, R.ty + tShift, R.ts), desc = txt(el, s.desc, R.dx, R.dy + tShift, R.ds, C.desc);
    const row = { el, bg, title, desc, spec: s, y, h: rh, a: K.val(1), dy: K.val(0), hov: K.val(0), red: K.val(0), hide: K.val(0) };
    const pad = mode === "console";
    if (s.t === "preview") {   // live crosshair preview: reads the crosshair rows of this page every frame
      const bw = 320 * k, bh = 118 * k, box = div(el, "fs-abs", R.right - bw, (rh - bh) / 2, bw, bh);
      box.style.borderRadius = 10 * k + "px"; box.style.background = "linear-gradient(180deg, #7cb6e2, #3a648c)"; box.style.boxShadow = "inset 0 0 0 1.5px rgba(255,255,255,.18)"; box.style.overflow = "hidden";
      const parts = ["l", "r", "t", "b", "d"].map(() => div(box, "fs-abs", 0, 0, 1, 1));
      const flash = K.val(0); row.flash = flash;
      K.onRender(() => {
        const v = (key, def) => (ctx[key] ? ctx[key].read() : def);
        const D = v("dot", 3), W = v("width", 3), Ln = v("len", 8), col = `rgb(${Math.round(v("r", 255))},${Math.round(v("g", 255))},${Math.round(v("b", 255))})`;
        const ol = v("outline", 1), oo = v("oo", 80) / 100, cx = bw / 2, cy = bh / 2, z = 2 * k, gp = 6 * k + W * k;
        const sh = ol > 0.5 ? `0 0 0 ${1.5 * k}px rgba(0,0,0,${(oo * ol).toFixed(3)})` : "none";
        const set = (e, x, y2, w2, h2, rad) => { place(e, x, y2, w2, h2); e.style.background = col; e.style.boxShadow = sh; e.style.borderRadius = rad; e.style.opacity = w2 > 0.2 && h2 > 0.2 ? 1 : 0; };
        const lw = Math.max(0, W * z * 0.5 + 1 * k), ll = Ln * z * 0.75;
        set(parts[0], cx - gp - ll, cy - lw / 2, ll, lw, "1px"); set(parts[1], cx + gp, cy - lw / 2, ll, lw, "1px");
        set(parts[2], cx - lw / 2, cy - gp - ll, lw, ll, "1px"); set(parts[3], cx - lw / 2, cy + gp, lw, ll, "1px");
        const dd = D * z; set(parts[4], cx - dd / 2, cy - dd / 2, dd, dd, "50%");
        box.style.transform = `scale(${1 + 0.03 * flash.v})`;
      });
    } else if (s.t === "slider") row.ctl = slider(el, s, R, rh);
    else if (s.t === "toggle") row.ctl = toggle(el, s, R, rh);
    else if (s.t === "picker") row.ctl = R.stepper ? stepper(el, s, R, rh) : picker(el, s, R, rh);
    else if (s.t === "dropdown") row.ctl = dropdown(el, row, s, R, rh, y + rh + s.list.length * 40 * k + 24 * k > L.clipBottom);
    else if (s.t === "key") row.ctl = keycap(el, s, R, rh, pad);
    if (s.xh && row.ctl) ctx[s.xh] = row.ctl.kind === "slider" ? { read: () => row.ctl.value(row.ctl.f.v) } : { read: () => row.ctl.on.v };
    K.onRender(() => {
      el.style.opacity = row.a.v * (1 - row.hide.v);
      el.style.transform = `translateY(${row.dy.v}px)`;
      bg.style.background = K.mix(C.row, C.rowHi, row.hov.v);
      desc.style.color = row.red.v > 0.001 ? K.mix(C.desc, "#ff6b7d", row.red.v) : C.desc;
    });
    return row;
  }

  // ---------- the screen ----------
  // opts: { mode: pc|console|phone|tablet, W, H, page, closed, safeScale }
  FS.build = (parent, opts) => {
    const mode = opts.mode || "pc", W = opts.W || 1920, H = opts.H || 1080, touch = mode === "phone" || mode === "tablet";
    const G = touch ? touchGeom(W, H, mode) : BOARD;
    const scr = div(parent, "fs-screen", 0, 0, W, H);
    const bg = img(scr, "bg_base.png", 0, 0, W, H); bg.style.objectFit = "cover";
    let root, bs = 1, bx = 0, by = 0;
    if (G.board) {
      bs = Math.min(W / 1920, H / 1080) * (opts.safeScale || 1);
      bx = (W - 1920 * bs) / 2; by = (H - 1080 * bs) / 2;
      root = div(scr, "fs-board", 0, 0, 1920, 1080);
      root.style.transform = `translate(${bx}px, ${by}px) scale(${bs})`;
    } else {
      // touch: the content gets its own layer over the background, so the close fades and dries all of it, the ink
      // included, the way the board does on PC (it used to stay over the lobby; fixed 2 Nov). It shrinks to the centre.
      root = div(scr, "fs-abs", 0, 0, W, H); root.style.transformOrigin = "50% 50%";
    }
    const ui = { mode, G, scr, root, W, H, bs, bx, by, cur: opts.page || 0 };
    const HOLD = (CUR = { fx: null });
    const A = { bg: K.val(1), fades: K.val(1), panelA: K.val(1), panelS: K.val(1), all: K.val(1), allS: K.val(1), backA: K.val(1), backX: K.val(0), footA: K.val(1), footS: K.val(1) };
    ui.A = A;

    // pattern fades + panel
    let fades;
    if (G.board) fades = img(root, "bg_fades.png", 0, 0, 1920, 1080);
    else {
      fades = div(root, "fs-abs", 0, 0, W, H);
      const f1 = div(fades, "fs-abs", G.panel.x - 8, G.panel.y - 8, G.panel.w + 16, G.panel.h + 16), f2 = div(fades, "fs-abs", G.rail.x - 10, G.rail.top - 10, G.rail.w + 20, G.rail.bottom - G.rail.top + 20);
      f1.style.background = f2.style.background = C.bg; f1.style.filter = "blur(26px)"; f2.style.filter = "blur(22px)";
    }
    const panel = div(root, "fs-abs", 0, 0, G.board ? 1920 : W, G.board ? 1080 : H);
    // corner splats: the Map Voting voter splat tinted the settings green, set round the frame like the Raid Shop and
    // Quest Giver references. Three peek out from behind the panel and one sits on its border. (The rail's splat now
    // rides the selected tab: see the rail below.)
    const SP = G.panel, spk = G.board ? 1 : Math.min(SP.w / 1389.74, SP.h / 806.68), SPR = SP.x + SP.w, SPB = SP.y + SP.h;
    const inkSplat = (x, y, size, deg) => { if (!FS.SPLATS.on) return null; const e = div(panel, "fs-splat", x - size / 2, y - size / 2, size, size); e.style.transform = `rotate(${-deg}deg)`; return e; };
    inkSplat(SP.x + 14.5 * spk, SP.y + 6 * spk, 190 * spk, -18);
    inkSplat(SPR - 255 * spk, SP.y - 6 * spk, 130 * spk, 75);
    inkSplat(SPR - 125 * spk, SPB + 7 * spk, 190 * spk, 32);
    if (G.board) img(panel, "panel.png", 0, 0, 1920, 1080);
    else { const p = G.panel, sx = p.w / 1389.74, sy = p.h / 806.68; img(panel, "panel.png", p.x - 505.54 * sx, p.y - 134 * sy, 1920 * sx, 1080 * sy); }
    { // panel texture: fine halftone in the top-right corner (the grunge and stripes were removed at the user's 2 Nov ask)
      const P = G.panel, sx = P.w / 1389.74, sy = P.h / 806.68, kp = G.board ? 1 : Math.min(sx, sy);
      const art = G.board ? [0, 0, 1920, 1080] : [P.x - 505.54 * sx, P.y - 134 * sy, 1920 * sx, 1080 * sy];
      const clipAt = (x, y) => ["panel.png", art[0] - x, art[1] - y, art[2], art[3]], hw = 420 * kp, hx = P.x + P.w - hw;
      tex(panel, "hf", hx, P.y, hw, 446 * kp, 0.1, { clip: clipAt(hx, P.y) });
    }
    inkSplat(SP.x + 1.5 * spk, SPB - 0.7 * spk, 120 * spk, -40);   // the one on the border, bottom-left
    const pcx = G.panel.x + G.panel.w / 2, pcy = G.panel.y + G.panel.h / 2;
    panel.style.transformOrigin = `${pcx}px ${pcy}px`;

    // header (one title + subtitle per page; they cross-fade on tab switch)
    const heads = FS.PAGES.map((pg, i) => {
      const hd = div(root, "fs-abs", 0, 0);
      txt(hd, pg.key, G.head.tx, G.head.ty, G.head.ts);
      if (G.head.sub) txt(hd, pg.sub, G.head.sx, G.head.sy, G.head.ss, C.sub);
      return { hd, a: K.val(i === ui.cur ? 1 : 0), dy: K.val(0) };
    });
    const divider = div(root, "fs-abs", G.head.dx, G.head.dy, G.head.dw, 1.92); divider.style.background = "#333";

    // rows: one layer per page inside a clip (the list scrolls when a page has more rows than fit)
    const L = G.list;
    const clip = div(root, "fs-clip", L.x - 14, L.clipTop, L.w + 28, L.clipBottom - L.clipTop);
    const layers = FS.PAGES.map((pg, pi) => {
      const lay = div(clip, "fs-abs", 14 - L.x, -L.clipTop);
      let rows = pg.rows.slice();
      if (mode !== "pc" && pg.pad && !touch) rows[pg.pad[0]] = pg.pad[1];                 // console: Aim Mode -> Aim Assist
      if (touch) rows = rows.filter((r) => !r.pc && !r.kb);                               // touch: no Aim Mode, no key binds (D15)
      const ctx = {}, gapY = G.board ? 11.8 : L.gap;
      let yCur = G.board ? L.tops[0] : L.top, allStd = true;
      const built = rows.map((s, i) => {
        const rh = s.t === "header" ? (G.board ? 44 : 40) : s.t === "preview" ? (G.board ? 150 : 120) : L.rowH;
        const std = rh === L.rowH, y = G.board && i < 6 && allStd && std ? L.tops[i] : yCur;
        if (!std) allStd = false;
        yCur = y + rh + gapY;
        return buildRow(lay, s, y, G, mode, ctx, rh);
      });
      const sc = K.val(0);
      const lastR = built[built.length - 1], max = Math.max(0, lastR.y + lastR.h + 12 - L.clipBottom);
      return { lay, rows: built, scroll: sc, max, a: K.val(pi === ui.cur ? 1 : 0) };
    });
    layers.forEach((ly, pi) => { if (pi !== ui.cur) ly.rows.forEach((r) => r.a.set(0)); });
    const bar = div(root, "fs-scrollbar", L.x + L.w + 6, L.clipTop, 6, 40);

    // footer + back
    const F = G.foot;
    const foot = div(root, "fs-abs", 0, 0);
    if (F.ver) txt(foot, "V0 (BETA) • UNITED STATES", F.vx, F.vy, F.vs, C.ver);
    const mk = (b, file, pad, label, color) => {
      const g = div(foot, "fs-abs", b.x, b.y, b.w, b.h);
      const sx = b.w / 176.96, sy = b.h / 55.68;
      const art = img(g, file, -pad[0] * sx, -pad[1] * sy, pad[2] * sx, pad[3] * sy);
      const lab = txt(g, label, 0, 0, F.fs, color);
      return { g, art, lab, hov: K.val(0), press: K.val(0), flash: K.val(0), text: label };
    };
    const reset = mk(F.reset, "footer_reset.png", [6, 2, 189, 68], "RESET", "#c8c8c8"), save = mk(F.save, "footer_save.png", [15, 15.16, 207, 86], "SAVE", "#fff");
    const sureArt = img(reset.g, "back.png", 0, 0, F.reset.w, F.reset.h); reset.sure = K.val(0);
    reset.g.appendChild(reset.lab);
    const back = div(root, "fs-abs", G.back.x, G.back.y, G.back.w, G.back.h);
    img(back, "back.png", 0, 0, G.back.w, G.back.h);
    const backLab = txt(back, "BACK", 0, 0, G.back.s);
    const backHov = K.val(0), backPress = K.val(0);

    // rail
    const R = G.rail, kt = R.w / 401.41;
    // the selected-tab splat (the user's 2 Nov ask): the same Map Voting splat on the left of the selected tab, 147 px,
    // Figma 9°, centre 8 / 66 px from the tab's top-left, behind the tabs and clipped to the board (Figma's "Board Clip").
    // It follows its tab as the rail restacks; a tab switch moves it to the new tab, where it lands (the kit's Stamp
    // preset + 6 droplets). It is I1's and I2's tab splat now, so they lay no second, transient splat (PLAN.md §5a / §5d).
    const SEL = { tab: ui.cur, t0: -1e9, sign: 1, on: K.val(1), size: 147 * kt, dx: 8 * kt, dy: 66 * kt, deg: 9 };
    if (FS.SPLATS.on) {
      const clipBox = div(root, "fs-clip", 0, 0, G.board ? 1920 : W, G.board ? 1080 : H); clipBox.style.pointerEvents = "none";
      SEL.el = div(clipBox, "fs-splat", 0, 0, SEL.size, SEL.size);
    }
    const tabs = FS.PAGES.map((pg, i) => {
      const el = div(root, "fs-abs", R.x, 0, R.w, R.inH);
      const inImg = img(el, "tab_inactive.png"), acImg = img(el, "tab_active.png");
      // green tab: bold halftone at its right end (placed each frame)
      const tAc = tex(el, "hb", 0, 0, 10, 10, 0.25, { clip: ["tab_active.png", 0, 0, 10, 10] });
      const lab = txt(el, pg.key, 0, 0, R.inS, C.tab);
      const arrow = img(el, "tab_arrow.png", 0, 0, 39 * kt, 46 * kt);
      return { el, inImg, acImg, tAc, lab, arrow, lw: w100(lab), act: K.val(i === ui.cur ? 1 : 0), hov: K.val(0), pop: K.val(0), a: K.val(1), dx: K.val(0), press: K.val(0) };
    });
    // console: LB / RB on the rail, B on BACK, X / Y on RESET / SAVE (PLAN.md §6.2)
    const glyphs = [];
    if (mode === "console") {
      const gly = (parent, t, x, y, sz, col, sq) => { const g = div(parent, "fs-glyph" + (sq ? " sq" : ""), x, y, sq ? sz * 1.5 : sz, sz); g.style.background = col; g.style.fontSize = sz * 0.5 + "px"; g.textContent = t; g.style.boxShadow = "0 3px 0 rgba(0,0,0,.45)"; glyphs.push(g); return g; };
      gly(root, "LB", R.x + R.w / 2 - 33, R.top - 58, 44, "#2b2b2b", true);
      gly(root, "RB", R.x + R.w / 2 - 33, R.bottom + 14, 44, "#2b2b2b", true);
      gly(back, "B", 18, (G.back.h - 44) / 2, 44, "#e0473f");
      gly(reset.g, "X", -22, -16, 38, "#3d7fe0"); gly(save.g, "Y", -22, -16, 38, "#e6b621");
    }
    const ring = div(root, "fs-ring", 0, 0, 10, 10);
    const RG = { x: K.val(0), y: K.val(0), w: K.val(10), h: K.val(10), a: K.val(0) };
    const tabY = (i) => { let y = R.top; for (let j = 0; j < i; j++) y += R.inH + (R.actH - R.inH) * tabs[j].act.b + R.gap; return y; };

    K.onRender(() => {
      bg.style.opacity = A.bg.v;
      fades.style.opacity = A.fades.v * A.all.v;
      panel.style.opacity = A.panelA.v * A.all.v; panel.style.transform = `scale(${A.panelS.v})`;
      root.style.opacity = A.all.v;
      if (G.board) root.style.transform = `translate(${bx}px, ${by}px) scale(${bs * A.allS.v})`;
      else root.style.transform = A.allS.v !== 1 ? `scale(${A.allS.v})` : "";
      heads.forEach((hd) => { hd.hd.style.opacity = hd.a.v * A.all.v * A.panelA.v; hd.hd.style.transform = `translateY(${hd.dy.v}px)`; });
      divider.style.opacity = A.panelA.v * A.all.v;
      layers.forEach((ly) => { ly.lay.style.transform = `translateY(${-ly.scroll.v}px)`; ly.lay.style.opacity = A.all.v; });
      const ly = layers[ui.cur], vis = L.clipBottom - L.clipTop;
      { const tf = ly.scroll.v > 2 ? 24 : 0, bf = ly.max > 0 && ly.scroll.v < ly.max - 2 ? 30 : 0;   // soft edges where more rows hide
        const m = tf || bf ? `linear-gradient(to bottom, transparent 0, #000 ${tf}px, #000 calc(100% - ${bf}px), transparent 100%)` : "none";
        clip.style.webkitMaskImage = m; clip.style.maskImage = m; }
      bar.style.opacity = ly.max > 0 ? 0.9 * A.panelA.v * A.all.v : 0;
      if (ly.max > 0) { const bh = Math.max(36, (vis * vis) / (vis + ly.max)); bar.style.height = bh + "px"; bar.style.top = L.clipTop + (ly.scroll.v / ly.max) * (vis - bh) + "px"; }
      foot.style.opacity = A.footA.v * A.all.v;
      for (const b of [reset, save]) {
        const bb = b === reset ? F.reset : F.save;
        b.g.style.transform = `scale(${A.footS.v * (1 + 0.05 * b.hov.v - 0.06 * b.press.v)})`;
        b.lab.textContent = b.text;
        b.lab.style.left = (bb.w - b.lab.offsetWidth) / 2 + "px"; b.lab.style.top = (bb.h - F.fs) / 2 + 0.06 * F.fs + "px";
        if (b === save) b.art.style.filter = `drop-shadow(0 0 ${12 * Math.max(b.hov.v, b.flash.v)}px rgba(73,243,101,.9))`;
        else { b.art.style.filter = `brightness(${1 + 1.1 * b.hov.v})`; sureArt.style.opacity = reset.sure.v; b.lab.style.color = K.mix("#c8c8c8", "#ffffff", Math.max(b.hov.v, reset.sure.v)); }
      }
      back.style.opacity = A.backA.v * A.all.v;
      back.style.transform = `translateX(${A.backX.v}px) scale(${1 + 0.05 * backHov.v - 0.06 * backPress.v})`;
      backLab.style.left = (G.back.w - backLab.offsetWidth) / 2 + (mode === "console" ? 22 : 0) + "px"; backLab.style.top = (G.back.h - G.back.s) / 2 + 0.06 * G.back.s + "px";
      // rail: stack with the live heights, so the active tab grows and the others make room
      let y = R.top;
      tabs.forEach((tb, j) => {
        const p = tb.act.v, ht = R.inH + (R.actH - R.inH) * p, hv = tb.hov.v * (1 - p), x = R.x + tb.dx.v + 8 * kt * hv;
        place(tb.el, x, y, R.w, ht);
        if (SEL.el && j === SEL.tab) {   // the selected-tab splat rides its tab; landing = the kit's Stamp curves
          const u = (K.t - SEL.t0) / INK.TS;
          place(SEL.el, x + SEL.dx - SEL.size / 2, y + SEL.dy - SEL.size / 2);
          SEL.el.style.transform = `rotate(${-SEL.deg + landTurn(u, "Stamp", SEL.sign)}deg) scale(${FS.landS(u, "Stamp")})`;
          SEL.el.style.opacity = SEL.on.v * A.all.v;
        }
        tb.el.style.opacity = tb.a.v * A.all.v;
        tb.el.style.transform = `scale(${1 + 0.05 * tb.pop.v - 0.04 * tb.press.v})`;
        const sx = R.w / 401.41, syI = ht / 117.73, syA = ht / 144.07;
        place(tb.inImg, -5 * sx, 0, 412 * sx, 130 * syI); tb.inImg.style.opacity = 1 - p; tb.inImg.style.filter = `brightness(${1 + 1.3 * hv})`;
        place(tb.acImg, -15.3 * sx, -15.47 * syA, 432 * sx, 175 * syA); tb.acImg.style.opacity = p;
        if (tb.tAc) { const hw = 143 * sx; place(tb.tAc, R.w - hw, 0, hw, ht); texClip(tb.tAc, -15.3 * sx - (R.w - hw), -15.47 * syA, 432 * sx, 175 * syA); tb.tAc.style.opacity = tb.tAc._o * p; }
        const size = R.inS + (R.actS - R.inS) * p, lw = (tb.lw * size) / 100;
        tb.lab.style.fontSize = size + "px";
        tb.lab.style.left = (R.w - lw) / 2 + (R.actLX - (R.w - lw) / 2) * p + "px";
        tb.lab.style.top = (ht - size) / 2 + 0.07 * size + "px";
        tb.lab.style.color = K.mix(C.tab, "#ffffff", Math.max(p, hv));
        tb.arrow.style.opacity = p; tb.arrow.style.left = 343.5 * kt - 16 * kt * (1 - p) + "px"; tb.arrow.style.top = (ht - 46 * kt) / 2 + 1 * kt + "px";
        y += ht + R.gap;
      });
      glyphs.forEach((g) => (g.style.opacity = A.all.v * tabs[0].a.v));
      place(ring, RG.x.v, RG.y.v, RG.w.v, RG.h.v); ring.style.opacity = RG.a.v * A.all.v;
    });

    // the ink layer goes on top of everything built so far; the panel marker gives splats the panel's own box
    const panelBox = div(root, "fs-abs", G.panel.x, G.panel.y, G.panel.w, G.panel.h); panelBox.style.pointerEvents = "none";
    const fx = (HOLD.fx = makeFx(root, G.board ? 1920 : W, G.board ? 1080 : H)); ui.fx = fx;
    // the selected-tab splat lands on tab i: the kit's Stamp preset (x1.6 -> x0.96 -> x1, turned up to 6° and settling)
    // + 6 droplets (8 at the kit's full size = 6 at InkFx.Size 0.6). With the ink off it just moves to the new tab.
    const landSel = (i) => {
      SEL.tab = i;
      if (!SEL.el) return;
      if (!INK.on) { SEL.t0 = -1e9; SEL.on.to(1, 160, "outCubic"); return; }
      SEL.on.set(1); SEL.t0 = K.t; SEL.sign = rnd() < 0.5 ? -1 : 1;
      fx.spray(R.x + tabs[i].dx.b + SEL.dx, tabY(i) + SEL.dy, 1.4 * SEL.size / 2, 8, INK.green, 0.04 * INK.TS);
    };
    ui.sel = SEL;
    // ---------- API used by the demos ----------
    ui.page = () => layers[ui.cur];
    ui.row = (i, p = ui.cur) => layers[p].rows[i];
    ui.tabEl = (i) => tabs[i].el;
    ui.tab = (i) => tabs[i];
    ui.saveEl = () => save.g; ui.resetEl = () => reset.g; ui.backEl = () => back;
    ui.hover = { save: (on) => { save.hov.to(on ? 1 : 0, 120, "outQuad"); if (on) fx.flick(save.g); }, reset: (on) => { reset.hov.to(on ? 1 : 0, 120, "outQuad"); if (on) fx.flick(reset.g); },
      back: (on) => { backHov.to(on ? 1 : 0, 120, "outQuad"); if (on) fx.flick(back, INK.red); }, tab: (i, on) => { tabs[i].hov.to(on ? 1 : 0, 120, "outQuad"); if (on) fx.flick(tabs[i].el); },
      row: (i, on) => layers[ui.cur].rows[i].hov.to(on ? 1 : 0, 120, "outQuad") };
    const tapV = (v) => { v.to(1, 70, "outQuad"); v.to(0, 170, "outBack", 70); };
    ui.press = { save: () => { tapV(save.press); fx.press(save.g, INK.green, 8); }, reset: () => { tapV(reset.press); fx.press(reset.g); },
      back: () => { tapV(backPress); fx.press(back, INK.red, 7); }, tab: (i) => tapV(tabs[i].press) };

    // everything hidden, ready for open()
    ui.hideAll = () => {
      A.bg.set(0); A.fades.set(0); A.panelA.set(0); A.panelS.set(0.97); A.footA.set(0); A.footS.set(0.9); A.backA.set(0); A.backX.set(-30);
      tabs.forEach((t) => { t.a.set(0); t.dx.set(-26); });
      heads.forEach((hd, i) => { hd.a.set(0); hd.dy.set(-10); });
      layers.forEach((ly) => ly.rows.forEach((r) => { r.a.set(0); r.dy.set(-16); }));
      SEL.on.set(0);   // the selected-tab splat lands again on open
    };
    if (opts.closed) ui.hideAll();

    // M1 open: background, tabs slide in one by one, panel fades up, the list drops in row by row (PLAN.md §5)
    ui.open = (t) => K.at(t, () => {
      A.all.set(1); A.allS.set(1);
      A.bg.to(1, 150, "outQuad"); A.fades.to(1, 220, "outCubic", 40);
      tabs.forEach((tb, i) => { tb.a.to(1, 160, "outCubic", 50 + 50 * i); tb.dx.to(0, 240, "outCubic", 50 + 50 * i); });
      A.panelA.to(1, 220, "outCubic", 80); A.panelS.to(1, 280, "outCubic", 80);
      heads[ui.cur].a.to(1, 180, "outCubic", 160); heads[ui.cur].dy.to(0, 240, "outCubic", 160);
      layers[ui.cur].rows.forEach((r, i) => { r.a.to(1, 170, "outCubic", 210 + 40 * i); r.dy.to(0, 240, "outCubic", 210 + 40 * i); });
      A.footA.to(1, 160, "outCubic", 470); A.footS.to(1, 260, "outBack", 470);
      A.backA.to(1, 180, "outCubic", 430); A.backX.to(0, 260, "outCubic", 430);
      // the panel flash only ever peeks out round the rim, so it ignores the size knob (1.06 of the panel)
      K.after(60, () => fx.land(panelBox, INK.green, { parent: root, before: panel, flash: true, fit: true, size: 1.3, sizeH: 1.36, preset: "Panel", hold: 0.3, fade: 0.35 }));
      K.after(120, () => landSel(ui.cur));   // I1: the selected-tab splat lands on the open tab and stays
    });
    // M11 close: the list folds up bottom-first, then the whole screen fades (no wipe on close)
    ui.close = (t) => K.at(t, () => {
      const rows = layers[ui.cur].rows, n = rows.length;
      rows.forEach((r, i) => { r.a.to(0, 110, "inCubic", 22 * (n - 1 - i)); r.dy.to(-12, 110, "inCubic", 22 * (n - 1 - i)); });
      const s = INK.on ? 0.85 : 0.985;   // ink on: the kit's Dry shrink
      A.all.to(0, 170, "inCubic", 120); A.allS.to(s, 170, "inCubic", 120); A.bg.to(0, 170, "inCubic", 120);
      RG.a.to(0, 100);
    });
    // M2 tab switch: banner grows on the new tab, rows swap (old out fast, new in from the travel direction)
    ui.tabTo = (t, i) => K.at(t, () => {
      const from = ui.cur; if (i === from) return;
      ui.cur = i; const dir = i > from ? 1 : -1;
      tabs.forEach((tb, j) => tb.act.to(j === i ? 1 : 0, 230, "outCubic"));
      tabs[i].pop.play(bump, 300);
      K.after(40, () => landSel(i));   // I2: the selected-tab splat jumps to the new tab and lands there
      heads[from].a.to(0, 90, "inQuad"); heads[from].dy.to(-8 * dir, 90, "inQuad");
      heads[i].a.set(0); heads[i].dy.set(10 * dir); heads[i].a.to(1, 170, "outCubic", 70); heads[i].dy.to(0, 230, "outCubic", 70);
      layers[from].rows.forEach((r) => { r.a.to(0, 90, "inQuad"); r.dy.to(-12 * dir, 90, "inQuad"); });
      layers[i].scroll.set(0);
      layers[i].rows.forEach((r, n) => { r.a.set(0); r.dy.set(16 * dir); r.a.to(1, 160, "outCubic", 90 + 35 * n); r.dy.to(0, 230, "outCubic", 90 + 35 * n); });
    });
    ui.scrollTo = (t, y, ms = 420, page) => K.at(t, () => { const ly = layers[page == null ? ui.cur : page]; ly.scroll.to(K.clamp(y, 0, ly.max), ms, "outCubic"); });
    ui.scrollBy = (t, dy, ms = 420) => K.at(t, () => { const ly = layers[ui.cur]; ly.scroll.to(K.clamp(ly.scroll.b + dy, 0, ly.max), ms, "outCubic"); });
    // RESET (D11 kept): first press arms "SURE?", the second resets this page's rows to their defaults
    ui.resetArm = (t) => K.at(t, () => { tapV(reset.press); reset.text = "SURE?"; reset.sure.to(1, 140, "outQuad"); fx.press(reset.g, INK.red, 6); });
    ui.resetDo = (t, defaults) => K.at(t, () => {
      tapV(reset.press); reset.text = "RESET"; reset.sure.to(0, 160, "outQuad"); fx.press(reset.g, INK.green, 8);
      layers[ui.cur].rows.forEach((r, n) => K.after(40 * n, () => { const d = defaults && defaults[n]; if (d == null || !r.ctl) return;
        if (r.ctl.kind === "slider") r.ctl.set(d, 380); else if (r.ctl.kind === "toggle") { if (Math.round(r.ctl.on.b) !== d) r.ctl.flip(d); } else if (r.ctl.select) { if (r.ctl.cur !== d) r.ctl.select(d); } }));
    });
    ui.saveFlash = () => { tapV(save.press); save.flash.play(bump, 520); fx.press(save.g, INK.green, 8); };

    // focus ring (gamepad): a rect in root px, tweened between targets
    ui.focusRect = (t, x, y, w, ht, ms = 150) => K.at(t, () => {
      const pad = 7; const first = RG.a.b < 0.5;
      const go = (v, val) => (first ? v.set(val) : v.to(val, ms, "outCubic"));
      go(RG.x, x - pad); go(RG.y, y - pad); go(RG.w, w + 2 * pad); go(RG.h, ht + 2 * pad); RG.a.to(1, 120);
    });
    ui.focusRow = (t, i) => K.at(t, () => { const r = layers[ui.cur].rows[i], ly = layers[ui.cur]; ui.focusRect(K.t, L.x, r.y - ly.scroll.b, L.w, r.h); });
    ui.focusTab = (t, i) => K.at(t, () => ui.focusRect(K.t, R.x, tabY(i), R.w, R.inH + (R.actH - R.inH) * tabs[i].act.b));
    ui.focusBtn = (t, which) => K.at(t, () => { const b = which === "save" ? F.save : which === "reset" ? F.reset : G.back; ui.focusRect(K.t, b.x, b.y, b.w, b.h); });
    ui.focusOff = (t) => K.at(t, () => RG.a.to(0, 120));

    // toast (save / redeem): a green banner rising from the bottom centre of the panel
    const toast = div(root, "fs-abs", 0, 0, 10, 10), tA = K.val(0), tY = K.val(24);
    const tw = G.board ? 470 : 330, th = G.board ? 62 : 48, ty0 = F.save.y + (F.save.h - th) / 2;
    const tx = G.board ? (F.vx + 220 + F.reset.x) / 2 - tw / 2 : G.panel.x + 22;
    place(toast, tx, ty0, tw, th);
    { const sx = tw / 140.99, sy = th / 56; img(toast, "option_sel.png", -15 * sx, -15 * sy, 171 * sx, 86 * sy); }
    const tLab = txt(toast, "", 0, 0, G.board ? 27 : 22);
    const tL = K.val(1), tD = K.val(0);   // ink: land progress (0..1 over the Splat preset) and dry
    K.onRender(() => {
      const inkOn = INK.on, u = tL.v * PRE.Splat[3], sc = inkOn ? FS.landS(u, "Splat") * (1 - 0.15 * tD.v) : 1;
      toast.style.opacity = tA.v * A.all.v; toast.style.transformOrigin = "50% 50%";
      toast.style.transform = inkOn ? `rotate(${-8 * (1 - q4(Math.min(1, tL.v)))}deg) scale(${sc})` : `translateY(${tY.v}px)`;
      tLab.style.left = (tw - tLab.offsetWidth) / 2 + "px"; tLab.style.top = (th - parseFloat(tLab.style.fontSize)) / 2 + 2 + "px";
    });
    ui.toast = (t, text, hold = 1.6) => {
      K.at(t, () => { tLab.textContent = text; tA.set(0); tY.set(24); tD.set(0);
        if (INK.on) { tA.to(1, 60); tL.set(0); tL.to(1, PRE.Splat[3] * 1000 * INK.TS, "linear"); fx.land(toast, INK.green, { parent: root, before: toast, flash: true, size: 0.92, hold: hold - 0.2, fade: 0.3, drops: 10 }); }
        else { tA.to(1, 200, "outCubic"); tY.to(0, 240, "outBack"); } });
      K.at(t + hold, () => { if (INK.on) { tD.to(1, 160, "inQuad"); tA.to(0, 160, "inQuad"); } else { tA.to(0, 200, "inCubic"); tY.to(-10, 200, "inCubic"); } });
    };
    ui.layers = layers; ui.tabs = tabs;
    return ui;
  };

  // ---------- SPAWN splat wipe (the existing UiScreens.OpenWipe, approximated): ink lands, holds, a splat hole opens ----------
  function splatD(n, seed) {
    let s = seed; const rnd = () => ((s = (s * 16807) % 2147483647) / 2147483647);
    const p = [];
    for (let i = 0; i < n; i++) { const a = (i / n) * Math.PI * 2; let r = 0.8 + 0.16 * rnd(); if (i % 2 === 0) r += 0.16 + 0.14 * rnd(); p.push([Math.cos(a) * r, Math.sin(a) * r]); }
    const m = (a, b) => [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2];
    let d = `M${m(p[n - 1], p[0]).map((v) => v.toFixed(4)).join(" ")}`;
    for (let i = 0; i < n; i++) { const q = p[i], nx = m(q, p[(i + 1) % n]); d += ` Q${q[0].toFixed(4)} ${q[1].toFixed(4)} ${nx[0].toFixed(4)} ${nx[1].toFixed(4)}`; }
    return d + " Z";
  }
  FS.wipe = (parent, W, H, t0, color = "#9be22d", opts = {}) => {
    const NS = "http://www.w3.org/2000/svg", id = "wipe" + uid++;
    const svg = document.createElementNS(NS, "svg");
    svg.setAttribute("width", W); svg.setAttribute("height", H); svg.style.position = "absolute"; svg.style.left = "0"; svg.style.top = "0"; svg.style.zIndex = 60;
    const D = splatD(26, 11), drops = [[0.62, -0.5, 0.09], [-0.7, 0.4, 0.07], [0.75, 0.45, 0.06], [-0.4, -0.72, 0.05], [0.1, 0.85, 0.06]];
    const dropsSvg = drops.map((d) => `<circle cx="${d[0]}" cy="${d[1]}" r="${d[2]}"/>`).join("");
    svg.innerHTML = `<defs><mask id="${id}"><rect width="${W}" height="${H}" fill="#fff"/><g id="${id}h"><path d="${D}" fill="#000"/></g></mask></defs>
      <g id="${id}l" fill="${color}"><path d="${D}"/>${dropsSvg}</g>
      <rect id="${id}r" width="${W}" height="${H}" fill="${color}" mask="url(#${id})"/>`;
    parent.appendChild(svg);
    const land = svg.querySelector(`#${id}l`), hole = svg.querySelector(`#${id}h`), rect = svg.querySelector(`#${id}r`);
    const cx = opts.cx != null ? opts.cx : W / 2, cy = opts.cy != null ? opts.cy : H / 2, R = Math.hypot(W, H) * 0.62;
    const L = K.val(0), Hh = K.val(0), on = K.val(0);
    K.onRender(() => {
      svg.style.opacity = on.v;
      land.setAttribute("transform", `translate(${cx} ${cy}) scale(${R * L.v}) rotate(${-14 + 14 * L.v})`);
      land.style.opacity = Hh.v > 0 ? 0 : 1;
      rect.style.opacity = Hh.v > 0 ? 1 : 0;
      hole.setAttribute("transform", `translate(${W / 2} ${H / 2}) scale(${R * 1.15 * Hh.v}) rotate(${20 * Hh.v})`);
    });
    const hold = opts.hold != null ? opts.hold : 0.35;
    K.at(t0, () => { on.set(1); L.set(0); L.to(1, 450, "outCubic"); });
    K.at(t0 + 0.45 + hold, () => { Hh.set(0.001); Hh.to(1, 650, "inCubic"); });
    K.at(t0 + 0.45 + hold + 0.65, () => on.set(0));
    return { coverAt: t0 + 0.45, revealAt: t0 + 0.45 + hold };
  };

  // ---------- device frames (the screen is built at the device's logical size, then shown scaled) ----------
  // kind: pc | console | phone | tablet | ultrawide.  Returns { el, W, H, zoom, x, y }
  FS.device = (stage, kind, label) => {
    const spec = {
      pc: { W: 1920, H: 1080, x: 0, y: 0, dw: 1920, dh: 1080 },
      console: { W: 1920, H: 1080, x: 0, y: 0, dw: 1920, dh: 1080 },
      phone: { W: 1097, H: 507, dw: 1730, dh: 800, r: 70, b: 22 },
      tablet: { W: 1067, H: 800, dw: 1160, dh: 870, r: 46, b: 26 },
      ultrawide: { W: 2520, H: 1080, dw: 1840, dh: 789, r: 16, b: 14 },
    }[kind];
    if (spec.x == null) { spec.x = (1920 - spec.dw) / 2; spec.y = (1080 - spec.dh) / 2 + (label ? 10 : 0); }
    if (kind !== "pc" && kind !== "console") {
      div(stage, "fs-backdrop", 0, 0);
      const fr = div(stage, "fs-device", spec.x - spec.b, spec.y - spec.b, spec.dw + 2 * spec.b, spec.dh + 2 * spec.b); fr.style.borderRadius = spec.r + "px";
      if (label) { const l = K.h("div", "fs-devlabel", stage); l.textContent = label; place(l, spec.x, spec.y + spec.dh + spec.b + 14); l.style.width = spec.dw + "px"; l.style.textAlign = "center"; }
    }
    const el = div(stage, "fs-abs", spec.x, spec.y, spec.W, spec.H);
    const zoom = spec.dw / spec.W;
    el.style.transformOrigin = "0 0"; el.style.transform = `scale(${zoom}, ${spec.dh / spec.H})`;
    if (kind === "phone" || kind === "tablet") { el.style.borderRadius = spec.r - spec.b + "px"; el.style.overflow = "hidden"; }
    return { el, W: spec.W, H: spec.H, zoom, x: spec.x, y: spec.y };
  };
})();
