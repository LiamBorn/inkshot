// preview/hud/index.js — the crosshair / scope / hit-marker / ink-arc overlay for the first-person rework mock-ups
// (fp-crosshairs session, 2026-10-20). Plain 2-D canvas, no three.js. Every size is a HUD design px of the 1920 x 1080
// frame; other canvas sizes scale by h / 1080.
//
// Start point = what is LIVE in WIP (never redesigned without a reason):
//   - the per-class CrosshairRig + CrosshairConfig (2026-10-12; look 2026-10-16 D23 "the video's look": pure white,
//     faint soft edge, sniper brackets 3.8; whole-rig hit colours D22; recharge bubbles D24), the squid tilt toward the
//     way you move (20 deg, 10-12; camera-turn side removed by the user 10-12), no RELOADING / LOW INK text (10-12);
//   - the Trythis ink arc (Figma 1059:1993, live 2026-10-19) in place of the pill gauge;
//   - RMB zoom on every gun (2026-10-07: Zoom blocks, spread x SpreadScale over InTime).
// New for first person (reference/fp_rework/notes/fp-crosshairs.md, X1-X12):
//   - X1 true-cone bloom: in first person the arms sit on the gun's real spread cone at the current FOV (the live
//     Rest size stays the minimum), so the crosshair shows where rounds can land;
//   - X2 slide tilt: the live squid tilt (20 deg toward the way you move) also plays on a slide, as in the RIVALS clip;
//   - X5 the Ink Sniper's full-screen scope on RMB in first person (black outside a lens, posts + hairlines), with the
//     charge filling the posts with ink and the live charge ring around the dot;
//   - X6 ADS on the other guns: zoom + raised gun, the crosshair stays and tightens to the zoomed cone, a light vignette;
//   - X8 splat marker: the live red ticks + a red ink burst; X9 grenade throw arc from the hand; X10 melee swipe;
//   - X11 run-pose cue (user 2026-10-20: no sprint; the gun swings into the RIVALS run pose after 0.35 s at full speed,
//     not firing): the crosshair "lowers" (dim, a little wider) until you fire.
//
// API (CONTRACT.md):
//   drawCrosshair(ctx, gunId, state, t, {w, h})   drawScope(ctx, state, t, {w, h})
//   drawHitMarker(ctx, state, t, {w, h})          drawInkArc(ctx, state, t, {w, h})
//   drawThrowArc(ctx, state, t, {w, h})           drawHud(ctx, state, t, {w, h})  (all of them in order)
// `state` is the engine's per-frame state. The HUD needs history (bloom, kicks, hits), so it replays its own simulation
// from 0 to t: pass the scene's track function as `state.track` (then every call is a pure function of t), or a
// ready simulation as `state.hud` (from hudAt(track, t)). Without either, a settled one-frame state is used.
// Track fields read (engine names in brackets are also accepted; see adapt()):
//   gun, view "First"|"Third", fire (trigger held), ads, air, slide, runPose or speed01, squid, lateral (-1..1 sideways move,
//   camera-relative), swim, hostile, reload (held = request), hit ("hit"|"head"|"kill" while true; a new value or a
//   rising edge = one hit; or hitId to count), melee, throwAim, fov (vertical degrees; else the default for the view +
//   zoom), ink ([r,g,b] or "#rrggbb", the team ink), refused, shots (optional shot counter from the engine).

export const DEG = Math.PI / 180;
export const DESIGN_H = 1080;

// ------------------------------------------------------------------------------------------------ the guns (WIP)
// WeaponConfig as of the 10-14 pull (= the 10-13 mirror; reference/admin_dashboard/build/agents/weapons/pull). Spread is
// a cone radius in degrees: cone = (grounded ? Ground : Air) * lerp(FirstShotScale, 1, bloom) (Shared.Weapons.Spread).
// Zoom = { FovKick (vertical deg x 0.8 at the default 82 setting), SpreadScale, InTime }.
export const GUNS = {
  InkAK: { name: "Ink AK", style: "Rifle", interval: 0.1, mag: 30, reload: 1.6,
    spread: { ground: 5.5, air: 11, first: 0.45, perShot: 0.3, recover: 0.28 }, zoom: { kick: -18, scale: 0.4, inTime: 0.2 } },
  InkBurstRifle: { name: "Ink Burst Rifle", style: "Rifle", interval: 0.3, mag: 24, reload: 1.8, burst: { shots: 3, gap: 0.07 },
    spread: { ground: 3.2, air: 8, first: 0.5, perShot: 0.2, recover: 0.28 }, zoom: { kick: -26, scale: 0.35, inTime: 0.22 } },
  InkPistol: { name: "Ink Pistol", style: "Pistol", interval: 0.15, mag: 12, reload: 1.1, semi: true,
    spread: { ground: 2, air: 6, first: 0.5, perShot: 0.35, recover: 0.3 }, zoom: { kick: -14, scale: 0.5, inTime: 0.15 } },
  InkShotgun: { name: "Ink Shotgun", style: "Shotgun", interval: 0.6, mag: 6, reload: 2.2, pellets: { count: 8, cone: 7, v: 0.7 },
    spread: { ground: 1, air: 3, first: 1, perShot: 0, recover: 0.28 }, zoom: { kick: -10, scale: 0.5, pellet: 0.7, inTime: 0.15 } },
  InkSniper: { name: "Ink Sniper", style: "Sniper", interval: 0.35, mag: 5, reload: 2.4,
    charger: { time: 0.55, tapPortion: 0.2, tapCharge: 0.25, min: 0.12, fovFull: -14, fovPer: -6 },
    spread: { ground: 0, air: 0, first: 1, perShot: 0, recover: 0.28 }, zoom: { kick: -40, scale: 1, inTime: 0.25 } },
  InkRPG: { name: "Ink RPG", style: "Explosive", interval: 1.4, mag: 1, reload: 2.0, rocket: true,
    spread: { ground: 0.6, air: 2.5, first: 1, perShot: 0, recover: 0.28 }, zoom: { kick: -16, scale: 0.3, inTime: 0.25 } },
  // Utility (G): thrown, no magazine; the crosshair is the default cross (live: CrosshairConfig.Default).
  InkGrenade: { name: "Ink Grenade", style: "Rifle", thrown: true, interval: 0.6, mag: 0, reload: 0,
    spread: { ground: 0, air: 0, first: 1, perShot: 0, recover: 0.28 }, zoom: null,
    throw: { speed: 72, pitchOffset: 0.28, minPitch: -0.3, maxPitch: 1.1, upBoost: 6, gravity: 96, blast: 12 } },
};
export const GUN_IDS = Object.keys(GUNS);
const AUTO_RELOAD_DELAY = 0.2; // an emptied magazine reloads itself 0.2 s after the last shot (live)
const TOPUP_DELAY = 0.5; // the live recharge (10-12): 0.5 s after the last shot, a round per ReloadTime / Size

// ------------------------------------------------------------------------------------------------ camera FOV
// The FOV setting is horizontal at 16:9: 82 -> 52.1 deg vertical in third person (measured live 10-07). First person
// today adds 38 deg horizontal (CameraConfig.FirstPerson) -> 120 h / 88.5 v (kept as the rollback, firstToday); the
// plan's first person (lead call 2026-10-20, RIVALS measured 80 v) adds 30 -> 112 h / 79.65 v.
export const FOV = { third: 52.1, first: 79.65, firstToday: 88.5 };
// Zoomed vertical FOV. Third person (live): base + 0.8 x FovKick. First person (X7, recommended): the same
// magnification as third person for every gun; the Ink Sniper's scope is an absolute 20.1 deg (the live scoped picture),
// so its scope is as strong in first person as it is today.
export function zoomedFov(view, gunId) {
  const g = GUNS[gunId]; if (!g || !g.zoom) return view === "First" ? FOV.first : FOV.third;
  const tpZ = FOV.third + 0.8 * g.zoom.kick;
  if (view !== "First") return tpZ;
  if (gunId === "InkSniper") return tpZ;
  const mag = Math.tan((FOV.third / 2) * DEG) / Math.tan((tpZ / 2) * DEG);
  return 2 * Math.atan(Math.tan((FOV.first / 2) * DEG) / mag) / DEG;
}
// focal length in design px per radian at the screen centre
export const focalPx = (vfovDeg, h = DESIGN_H) => (h / 2) / Math.tan((vfovDeg / 2) * DEG);
export const conePx = (coneDeg, vfovDeg) => Math.tan(Math.max(0, coneDeg) * DEG) * focalPx(vfovDeg);

// ------------------------------------------------------------------------------------------------ crosshair styles
// CrosshairConfig.Styles (live 10-19). rest: arm centre with no bloom; perDeg: px per degree above the first-shot cone
// (third person, live); kick: px per shot.
export const STYLES = {
  Rifle: { kind: "cross", len: 8, w: 2.7, dot: 2.7, rest: 25, kick: 5, perDeg: 4, max: 62 },
  SMG: { kind: "arcs", r: 17, arc: 48, w: 2.7, dot: 2.7, kick: 3, jitter: 1.4, perDeg: 3.4, max: 48 },
  Sniper: { kind: "brackets", h: 37, sag: 4, w: 3.8, dot: 3.4, rest: 97, zoomed: 70, charged: 24, kick: 62, ring: 11, ringW: 2.4 },
  Explosive: { kind: "blast", r: 19, w: 2.6, notch: 6, outer: 34, dashes: 8, dot: 2.7, kick: 0.6, perDeg: 3, max: 30 },
  Shotgun: { kind: "ring", r: 30, w: 2.3, tick: 7, dot: 2.7, kick: 0.24, perDeg: 3, max: 40 },
  Pistol: { kind: "cross", len: 6, w: 2.7, dot: 2.7, rest: 17, kick: 13, perDeg: 4, max: 44 },
};
export const STYLE_LABEL = { Rifle: "Rifle cross", SMG: "SMG arcs", Sniper: "Sniper ( · )", Explosive: "Blast ring", Shotgun: "Pellet ring", Pistol: "Compact cross" };

export const MOTION = {
  bloomOpen: 30, bloomClose: 14, kickClose: 14, sniperKickClose: 9,
  tilt: 20, tiltIn: 0.05, tiltOutTau: 0.075, squidPop: 27, squidHold: 12, squidSettle: 4, sideDead: 0.3, sidePop: 10,
  switchOut: 0.08, switchOutScale: 0.45, switchIn: 0.22, switchSpread: 34, switchTurn: 30,
  hitPop: 0.16, hitTicks: 0.16, killTicks: 0.36, tickR: 12, tickGrow: 6, tickLen: 8, killTickLen: 11, tickW: 2.6, killTickW: 3.2,
  reloadAlpha: 0.5, readyPop: 0.16, readyPopScale: 0.12, hostileRate: 25, fullFlash: 0.22, fullFlashGrow: 0.35,
};
// New first-person numbers (notes X1-X12).
export const FP = {
  coneMax: 150, // X1: px cap on the true-cone gap (an airborne shotgun stays on screen)
  slideHold: 12, // X2: arms px held while sliding (reference: +40 phys -> +27 design on entry, then shrinks with the slide)
  viewPop: 0.18, viewPopFrom: 0.86, // X12: a 1st <-> 3rd switch: the crosshair refocuses from x0.86 (outBack)
  runAlpha: 0.45, runGap: 10, runIn: 0.12, runOut: 0.1, runAfter: 0.35, runSpeed01: 0.9, // X11 run-pose cue (speed01 = speed / 24, the run top)
  adsVignette: 0.2, // X6: corner darkening at full zoom
  arcOut: 8, // X13: in first person the ink arc sits 8 px further out, clear of the true-cone rest cross (AK arm 28-36 px at 80° v)
  meleeSwipe: 0.18, meleeDip: 0.86, // X10
  splat: { life: 0.38, drops: 8, r0: 13, r1: 40, size: 3.4, ring: 0.26, ringR0: 9, ringR1: 30 }, // X8
};
// X5: the scope (measured on ref1_fp.mov 8.0 s, 2940 x 1670: lens d 1547 (0.926 H), posts 15 phys thick from the rim
// ring to 0.63 R, hairlines ~2 phys, a ~35 phys dark rim; it appears 0.2 s after the raise starts, cut in one frame).
export const SCOPE = {
  radius: 0.463, // x h
  rim: 24, ringInset: 22, ringW: 2, post: 10, postInner: 0.63, hair: 1.6,
  raise: 0.17, // s of gun raise before the lens shows (the reference: 0.17-0.2 s, then a cut)
  in: 0.07, out: 0.08, // X5: a short iris instead of the reference's hard cut (smooth, like the rest of the plan)
  chargeRing: 16, chargeRingW: 3, dot: 3.4,
  tint: "rgba(150,175,210,0.07)",
  postColor: [26, 28, 38], hairColor: "rgba(14,16,24,0.9)", black: "#05060a",
};
export const LOOK = {
  white: [255, 255, 255],
  edge: "rgba(10,14,24,0.26)", edgeW: 0.7, // 10-16 D23: a faint soft edge instead of the navy outline
  hostile: [255, 76, 86], red: [255, 58, 70], gold: [255, 208, 70],
  tint: { hit: { c: [255, 255, 255], hold: 0.1, fade: 0.15, p: 1 }, head: { c: [255, 210, 63], hold: 0.25, fade: 0.2, p: 2 }, kill: { c: [255, 59, 59], hold: 0.45, fade: 0.25, p: 3 } },
};
// The Trythis ink arc (CrosshairConfig.Arc, live 10-19): screen px of the 1920 x 1080 frame, centre (960, 540).
export const ARC = {
  path: [[981.2, 497.2, 988.881, 509.029, 992.969, 522.831, 992.969, 536.934], [992.969, 536.934, 992.969, 551.038, 988.881, 564.84, 981.2, 576.669]],
  outline: "#0a0712", outlineW: 11.52, track: "#2a2440", w: 6.72, hiW: 2.11, hiOff: [1.4, 0.6], hiInset: 2.5, hiLighten: 0.42,
  ghost: { hold: 0.18, drain: 1.6, max: 0.14, lighten: 0.7, opacity: 0.9 },
  menisc: { r: 2.6, opacity: 0.65, pulse: 0.3, period: 0.25 },
  full: { shine: 0.3, len: 14, lead: 8, opacity: 0.95, pop: 0.3, scale: 1.1 },
  low: { color: [255, 75, 75], mix: 0.6, rate: 9 },
  refused: { shake: 0.3, amp: 3.2, rate: 26, flash: 0.125 },
  fadeIn: 0.18, fadeOut: 0.45, idle: 2.0, follow: 12, lowShare: 0.25,
  bubbles: { rate: 15, r: [1.6, 3.4], rise: [10, 22], life: [0.5, 0.8], drift: 3.5, wobble: 1.1, pop: 0.12, behind: 0.3 },
};

// ------------------------------------------------------------------------------------------------ maths
export const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
export const lerp = (a, b, t) => a + (b - a) * t;
const smooth = (t) => { t = clamp(t, 0, 1); return t * t * (3 - 2 * t); };
const easeOut = (t) => 1 - Math.pow(1 - clamp(t, 0, 1), 3);
const backOut = (t, c = 1.9) => { t = clamp(t, 0, 1); return 1 + (c + 1) * Math.pow(t - 1, 3) + c * Math.pow(t - 1, 2); };
const approach = (v, target, rate, dt) => target + (v - target) * Math.exp(-rate * dt);
const mix = (a, b, t) => [lerp(a[0], b[0], t), lerp(a[1], b[1], t), lerp(a[2], b[2], t)];
const rgba = (c, a = 1) => `rgba(${c[0] | 0},${c[1] | 0},${c[2] | 0},${a})`;
const hash = (n) => { const s = Math.sin(n * 127.1 + 311.7) * 43758.5453; return s - Math.floor(s); };
export function toRgb(c) {
  if (Array.isArray(c)) return c;
  if (typeof c === "string" && c[0] === "#") { const n = parseInt(c.slice(1), 16); return [(n >> 16) & 255, (n >> 8) & 255, n & 255]; }
  return [255, 159, 28]; // ally orange (mk.js C.ally)
}

// ------------------------------------------------------------------------------------------------ input adapter
// Maps the engine's state names onto the HUD's (engine API.md may use other names; extend here, not in callers).
export function adapt(s) {
  s = s || {};
  const pick = (...k) => { for (const n of k) if (s[n] !== undefined) return s[n]; return undefined; };
  const mv = pick("move");
  return {
    gun: pick("gun", "weapon", "gunId") || "InkAK",
    view: pick("view", "camera") === "Third" ? "Third" : "First",
    fire: !!pick("fire", "firing", "trigger"),
    ads: !!pick("ads", "zoom", "aim"),
    air: !!pick("air", "airborne", "jumping", "inAir"),
    slide: !!pick("slide", "sliding"),
    runPose: pick("runPose") !== undefined ? !!pick("runPose") : pick("sprint", "sprinting") ? true : undefined,
    speed01: pick("speed01"),
    runPose01: typeof s.runPose01 === "number" ? s.runPose01 : undefined, // the engine's eased run pose (the gun uses it too)
    squid: !!pick("squid"),
    lateral: pick("lateral") != null ? pick("lateral") : Array.isArray(mv) ? mv[0] : 0,
    swim: pick("swim") != null ? pick("swim") : 1,
    hostile: !!pick("hostile", "enemyUnder"),
    reload: !!pick("reload", "reloadPress"),
    hit: pick("hit", "hitKind") || null,
    xhit: pick("xhit") || null,
    hitId: pick("hitId"),
    melee: !!pick("melee"),
    throwAim: !!pick("throwAim", "grenadeAim"),
    fov: pick("fov", "vfov", "fovV"),
    ink: toRgb(pick("teamInk", "inkColor") !== undefined ? pick("teamInk", "inkColor") : typeof s.ink !== "number" ? s.ink : undefined),
    charge: pick("charge", "charge01"),
    slideTilt: typeof s.slideTilt === "number" ? s.slideTilt : undefined, // degrees clockwise on screen (engine, X2)
    refused: !!pick("refused"),
    shots: Array.isArray(s.shots) ? pick("shotCount") : pick("shots", "shotCount"),
    hud: pick("hudOn") !== false,
    xhair: pick("xhairOn") !== false,
    throwPts: pick("throwPts"),
  };
}

// The preview engine's sim state (preview/engine/sim.js `s`) + its camera (`cam.fovV`) -> HUD input. Call it once per
// engine step: H.stepSim(hud, H.fromEngine(s, cam), STEP); then H.drawHud(g, hud, t) at render.
export function fromEngine(s, cam, extra = {}) {
  const hs = Math.hypot((s.vel || [0, 0, 0])[0], (s.vel || [0, 0, 0])[2]);
  return adapt(Object.assign({
    gun: s.gun, view: s.view, fire: s.fireT >= 0, ads: s.ads, air: !s.grounded && !s.wallrun, slide: s.slide, runPose: s.runPose, runPose01: s.runPose01, speed01: s.speed01,
    squid: s.form === "squid", lateral: clamp(((s.velLocal || [0])[0] || 0) / 24, -1, 1), swim: clamp(hs / 11.6, 0, 1),
    reload: s.reload, shotCount: s.shotCount, hitId: s.hitCount, hit: s.killT < 0.02 ? "kill" : s.hitHead ? "head" : "hit",
    charge01: s.charge01, fovV: (cam && cam.fovV) || s.fov, inspect: s.inspect, slideTilt: s.slideTilt,
  }, extra, HOOKS.extras ? HOOKS.extras(s.t != null ? s.t : 0) : {}));
}

// ------------------------------------------------------------------------------------------------ simulation
const NEVER = -99;
export function createSim(opts = {}) {
  const S = {
    __hud: true, t: 0,
    gun: null, style: "Rifle", prev: null, switchAt: NEVER, view: "First", viewAt: NEVER,
    gap: 0, kick: 0, shots: 0, shotAt: NEVER, engineShots: null,
    // weapon logic
    ammo: 0, mag: 1, bloom: 0, lastShot: NEVER, nextFire: 0, fireWas: false, burstLeft: 0, burstNext: 0,
    chargeStart: NEVER, charge: 0, fullAt: NEVER, chargeAllowedAt: 0,
    reloading: false, reloadAt: NEVER, reloadFrom: 0, readyAt: NEVER, usedSinceEquip: false, topNext: NEVER,
    loaded: true, armedAt: NEVER,
    // zoom
    adsSince: NEVER, zoom: 0, scope: 0, scopeShotAt: NEVER,
    // states
    squid: false, slide: false, tiltOn: false, tiltAt: NEVER, tiltFrom: 0, tilt: 0, pop: 0, side: 1, run: 0, fastT: 0,
    hostile: 0, hitAt: NEVER, hitKind: "hit", tintKind: null, tintAt: NEVER, hitWas: null, hitIdWas: undefined, killAt: NEVER,
    meleeAt: NEVER, meleeWas: false, throwAim: 0, throwPts: null,
    cone: 0, coneHoriz: 0, fov: FOV.first, fpArc: 0,
    // ink arc
    share: 1, shown: 1, ghost: 1, ghostAt: NEVER, gaugeAlpha: 0, usedAt: NEVER, fullShineAt: NEVER, rising: NEVER, prevShare: 1,
    refusedAt: NEVER, refusedWas: false, bubbles: [], bubbleAcc: 0, bubbleN: 0, ink: [255, 159, 28], low: false,
    reloadWas: false,
  };
  if (opts.gun) equip(S, opts.gun, true);
  return S;
}

function equip(S, gunId, first) {
  const g = GUNS[gunId] || GUNS.InkAK;
  if (!first && S.gun) {
    S.prev = { style: S.style, gap: S.gap, loaded: S.loaded };
    S.switchAt = S.t;
  }
  S.gun = gunId; S.style = g.style; S.kick = 0; S.charge = 0; S.chargeStart = NEVER; S.bloom = 0;
  S.mag = g.mag || 1; S.ammo = g.mag || 0; S.reloading = false; S.loaded = true; S.usedSinceEquip = false; S.topNext = NEVER;
  S.burstLeft = 0; S.adsSince = NEVER; S.zoom = 0;
  if (!first) S.ghostAt = NEVER;
}

function coneNow(S, g, air) {
  const sp = g.spread;
  const base = air ? sp.air : sp.ground;
  const idle = S.t - S.lastShot - g.interval;
  const bloom = idle > 0 ? Math.max(0, S.bloom - idle / sp.recover) : S.bloom;
  return base * lerp(sp.first, 1, clamp(bloom, 0, 1));
}

function fireShot(S, g) {
  const sp = g.spread;
  const idle = S.t - S.lastShot - g.interval;
  const before = idle > 0 ? Math.max(0, S.bloom - idle / sp.recover) : S.bloom;
  S.bloom = clamp(before + sp.perShot, 0, 1);
  S.lastShot = S.t; S.shots++; S.shotAt = S.t; S.usedAt = S.t; S.usedSinceEquip = true; S.topNext = NEVER;
  const st = STYLES[S.style];
  if (st.kind === "brackets") S.kick = st.kick; else S.kick += st.kick;
  if (g.mag) S.ammo = Math.max(0, S.ammo - 1);
  if (st.kind === "blast") S.loaded = false;
  S.ghostAt = S.t;
  if (S.scope > 0.5) S.scopeShotAt = S.t;
}

function chargeCurve(c, tp) { return tp < c.tapPortion ? tp * (c.tapCharge / c.tapPortion) : c.tapCharge + (1 - c.tapCharge) / (1 - c.tapPortion) * (tp - c.tapPortion); }

// One fixed step. `I` = adapt()ed input for this moment.
export function stepSim(S, I, dt) {
  S.t += dt;
  const t = S.t;
  if (I.gun !== S.gun) equip(S, I.gun, S.gun == null);
  const g = GUNS[S.gun];
  const st = STYLES[S.style];
  if (I.view !== S.view) { if (S.t > dt * 1.5) S.viewAt = t; S.view = I.view; }
  S.ink = I.ink || S.ink;
  S.throwPts = I.throwPts || null;

  // --- zoom (RMB): linear ramp over InTime (Shared.Weapons.Zoom.Factor); squid / switch end it (live)
  const canZoom = !!g.zoom && !I.squid && t - S.switchAt > 0.25;
  if (I.ads && canZoom) { if (S.adsSince === NEVER) S.adsSince = t; } else S.adsSince = NEVER;
  const zTarget = S.adsSince !== NEVER ? clamp((t - S.adsSince) / g.zoom.inTime, 0, 1) : 0;
  S.zoom = zTarget >= S.zoom ? zTarget : Math.max(0, S.zoom - dt / 0.12); // eases back out over 0.12 s
  // scope (sniper, first person): shows after the raise, irises in / out
  const wantScope = S.gun === "InkSniper" && I.view === "First" && S.adsSince !== NEVER && t - S.adsSince >= SCOPE.raise;
  S.scope = wantScope ? Math.min(1, S.scope + dt / SCOPE.in) : Math.max(0, S.scope - dt / SCOPE.out);

  // --- reload requests and the automatic reload / top-up (live rules)
  if (g.mag) {
    const wantReload = I.reload && !S.reloadWas;
    S.reloadWas = I.reload;
    if (!S.reloading && ((wantReload && S.ammo < S.mag) || (S.ammo === 0 && t - S.lastShot >= AUTO_RELOAD_DELAY))) {
      S.reloading = true; S.reloadAt = t; S.reloadFrom = S.ammo / S.mag; S.usedAt = t; S.chargeStart = NEVER; S.charge = 0;
    }
    if (S.reloading && t - S.reloadAt >= g.reload) {
      S.reloading = false; S.ammo = S.mag; S.readyAt = t; S.usedAt = t;
      if (st.kind === "blast") { S.loaded = true; S.armedAt = t; }
    }
    // top-up: 0.5 s after the last shot (once fired since in hand), a round every ReloadTime / Size
    if (!S.reloading && S.usedSinceEquip && S.ammo > 0 && S.ammo < S.mag && !I.fire && t - S.lastShot >= TOPUP_DELAY) {
      if (S.topNext === NEVER) S.topNext = t;
      while (S.topNext <= t && S.ammo < S.mag) { S.ammo++; S.topNext += g.reload / S.mag; S.usedAt = t; }
    } else if (I.fire) S.topNext = NEVER;
  }

  // --- firing (unless the engine counts shots itself)
  const blocked = I.squid || I.melee || I.throwAim || S.reloading || t - S.switchAt < 0.2 || g.thrown;
  if (I.shots != null) {
    if (S.engineShots == null) S.engineShots = I.shots;
    while (S.engineShots < I.shots) { S.engineShots++; fireShot(S, g); }
    const was = S.charge;
    if (I.charge != null) S.charge = clamp(I.charge, 0, 1);
    else if (g.charger) { // the engine fires; the charge is drawn on the game's real curve (ChargeTime 0.55 s)
      if (I.fire && !blocked && S.ammo > 0 && S.shotAt !== t) { if (S.chargeStart === NEVER) S.chargeStart = t; S.charge = clamp(chargeCurve(g.charger, (t - S.chargeStart) / g.charger.time), 0, 1); }
      else { S.chargeStart = NEVER; S.charge = 0; }
    }
    if (S.charge >= 0.999 && was < 0.999) S.fullAt = t;
  } else if (g.charger) {
    const c = g.charger;
    if (I.fire && !blocked && S.ammo > 0 && t >= S.nextFire) {
      if (S.chargeStart === NEVER) S.chargeStart = t;
      const was = S.charge;
      S.charge = clamp(chargeCurve(c, (t - S.chargeStart) / c.time), 0, 1);
      if (S.charge >= 0.999 && was < 0.999) S.fullAt = t;
    } else {
      if (S.chargeStart !== NEVER && !I.fire && S.charge >= c.min && S.ammo > 0 && !blocked) { fireShot(S, g); S.nextFire = t + g.interval; }
      S.chargeStart = NEVER; S.charge = 0;
    }
  } else if (!blocked && g.mag && S.ammo > 0) {
    const press = I.fire && !S.fireWas;
    if (g.burst) {
      if (S.burstLeft > 0) { if (t >= S.burstNext) { fireShot(S, g); S.burstLeft--; S.burstNext = t + g.burst.gap; if (S.burstLeft === 0) S.nextFire = t + g.interval; } }
      else if (I.fire && t >= S.nextFire) { fireShot(S, g); S.burstLeft = g.burst.shots - 1; S.burstNext = t + g.burst.gap; }
    } else if (g.semi) {
      if (press && t >= S.nextFire) { fireShot(S, g); S.nextFire = t + g.interval; }
    } else if (I.fire && t >= S.nextFire) { fireShot(S, g); S.nextFire = t - S.nextFire < g.interval ? S.nextFire + g.interval : t + g.interval; }
  } else if (g.burst && S.burstLeft > 0 && (S.ammo === 0 || blocked)) S.burstLeft = 0;
  S.fireWas = I.fire;

  // --- the cone and the crosshair's gap
  const zoomScale = g.zoom ? lerp(1, g.zoom.scale, S.zoom) : 1;
  S.cone = coneNow(S, g, I.air) * zoomScale;
  const pelletCone = g.pellets ? g.pellets.cone * (g.zoom ? lerp(1, g.zoom.pellet || 1, S.zoom) : 1) : 0;
  S.coneHoriz = S.cone + pelletCone; // where the outermost round can land (horizontal; vertical x0.55 / pellets x0.7)
  const baseFov = I.view === "First" ? FOV.first : FOV.third;
  let fov = I.fov != null ? I.fov : lerp(baseFov, zoomedFov(I.view, S.gun), S.zoom);
  if (I.fov == null && g.charger && S.charge > 0 && S.zoom < 0.01) fov += 0.8 * (c2fov(g.charger, S.charge));
  S.fov = fov;
  S.fpArc = approach(S.fpArc, I.view === "First" ? 1 : 0, 12, dt); // X13 eases with the 1st <-> 3rd switch
  let target = 0;
  if (st.kind !== "brackets") {
    if (I.view === "First") {
      // X1: the arms (or ring) sit on the real cone edge; the live rest size stays the minimum
      const px = Math.min(FP.coneMax, conePx(S.coneHoriz, fov));
      if (st.kind === "cross") target = Math.max(0, px - (st.rest - st.len / 2));
      else if (st.kind === "arcs") target = Math.max(0, px - st.r);
      else if (st.kind === "ring") target = Math.max(0, px - st.r);
      else if (st.kind === "blast") target = Math.max(0, px - st.r) * 2;
    } else {
      const min = g.spread.ground * g.spread.first; // live: the first-shot cone shows as the rest size
      target = Math.min(st.max || 0, Math.max(0, S.cone - min) * (st.perDeg || 0));
    }
  }
  S.gap = approach(S.gap, target, target > S.gap ? MOTION.bloomOpen : MOTION.bloomClose, dt);
  S.kick = approach(S.kick, 0, st.kind === "brackets" ? MOTION.sniperKickClose : MOTION.kickClose, dt);

  // --- tilt: the live squid tilt (toward the way you move), and X2 the same on a slide
  const lat = I.lateral || 0;
  let side = S.side;
  if (Math.abs(lat) > MOTION.sideDead) side = Math.sign(lat);
  // X2: when the engine drives the slide's tilt (state.slideTilt, degrees clockwise; older engines: slideRoll), the
  // slide's tilt comes from it (camSlide); the arms still pop
  if (typeof I.slideTilt === "number") { S.camSlide = true; S.slideTiltNow = I.slideTilt; }
  const slideTilt = I.slide && !S.camSlide;
  const on = I.squid || slideTilt;
  if (I.slide && S.camSlide) { if (!S.slidePopWas) S.pop = Math.max(S.pop, MOTION.squidPop); }
  S.slidePopWas = I.slide && S.camSlide;
  if (on && !S.tiltOn) { S.side = side; S.tiltAt = t; S.tiltFrom = S.tilt; S.pop = Math.max(S.pop, MOTION.squidPop); }
  else if (on && side !== S.side) { S.side = side; S.tiltAt = t; S.tiltFrom = S.tilt; S.pop = Math.min(MOTION.squidPop, S.pop + MOTION.sidePop); }
  else if (!on) S.side = side;
  S.tiltOn = on; S.squid = I.squid; S.slide = I.slide;
  if (on) {
    const p = (t - S.tiltAt) / MOTION.tiltIn;
    const to = MOTION.tilt * S.side;
    S.tilt = p < 1 ? lerp(S.tiltFrom, to, easeOut(p)) : to;
    S.pop = approach(S.pop, I.squid ? MOTION.squidHold * clamp(I.swim, 0, 1) : FP.slideHold, MOTION.squidSettle, dt);
  } else {
    S.tilt *= Math.exp(-dt / MOTION.tiltOutTau); if (Math.abs(S.tilt) < 1e-3) S.tilt = 0;
    S.pop = I.slide && S.camSlide ? approach(S.pop, FP.slideHold, MOTION.squidSettle, dt) : approach(S.pop, 0, MOTION.bloomClose, dt);
  }
  // --- X11 run-pose cue: the engine's runPose, or full speed on the ground for 0.35 s without firing / ADS / slide
  let runOn;
  if (I.runPose !== undefined) runOn = I.runPose;
  else {
    const fast = (I.speed01 || 0) >= FP.runSpeed01 && !I.air && !I.slide && !I.squid && !I.fire && !I.ads;
    S.fastT = fast ? S.fastT + dt : 0; runOn = S.fastT >= FP.runAfter;
  }
  S.run = typeof I.runPose01 === "number" ? clamp(I.runPose01, 0, 1) // follow the gun's own pose exactly
    : runOn ? Math.min(1, S.run + dt / FP.runIn) : Math.max(0, S.run - dt / FP.runOut);
  // --- hostile, melee, throw aim
  S.hostile = approach(S.hostile, I.hostile ? 1 : 0, MOTION.hostileRate, dt);
  if (I.melee && !S.meleeWas) S.meleeAt = t;
  S.meleeWas = I.melee;
  S.throwAim = I.throwAim ? Math.min(1, S.throwAim + dt / 0.12) : Math.max(0, S.throwAim - dt / 0.1);

  // --- hits (a rising edge or a new kind / id = one hit)
  let newHit = I.hitId !== undefined ? (I.hitId !== S.hitIdWas && S.hitIdWas !== undefined ? I.hit || "hit" : null) : (I.hit && I.hit !== S.hitWas ? I.hit : null);
  S.hitIdWas = I.hitId; S.hitWas = I.hit;
  if (I.xhit && I.xhit !== S.xhitWas) newHit = I.xhit; // a scripted hit (scene extras), e.g. a headshot the engine can't tell
  S.xhitWas = I.xhit;
  if (newHit) {
    const kind = newHit === "kill" || newHit === "head" ? newHit : "hit";
    S.hitAt = t; S.hitKind = kind;
    const cur = S.tintKind ? LOOK.tint[S.tintKind] : null, nw = LOOK.tint[kind];
    if (!cur || t - S.tintAt > cur.hold || nw.p >= cur.p) { S.tintKind = kind; S.tintAt = t; }
    if (kind === "kill") S.killAt = t;
  }
  if (I.refused && !S.refusedWas && t - S.refusedAt > 0.5) S.refusedAt = t;
  S.refusedWas = I.refused;

  // --- the ink arc's share: the magazine (live D12 A); a reload rises to 0.82 then tops off; the tank for no magazine
  let share = g.mag ? S.ammo / S.mag : 1;
  if (S.reloading) share = lerp(S.reloadFrom, 0.82, clamp((t - S.reloadAt) / g.reload, 0, 1));
  S.share = share;
  S.low = !S.reloading && g.mag > 0 && S.ammo >= 1 && share <= ARC.lowShare;
  const prevShown = S.shown;
  S.shown = approach(S.shown, share, ARC.follow, dt);
  if (t - S.switchAt < 0.5) S.ghost = S.shown;
  else if (S.shown > S.ghost) S.ghost = S.shown;
  else if (t - S.ghostAt > ARC.ghost.hold) S.ghost = Math.max(S.shown, S.ghost - ARC.ghost.drain * dt);
  S.ghost = Math.min(S.ghost, S.shown + ARC.ghost.max);
  if (S.shown > prevShown + 0.02 * dt) S.rising = t;
  if (S.shown >= 0.999 && prevShown < 0.999 && t - S.switchAt > 0.7) S.fullShineAt = t;
  const want = S.reloading || t - S.usedAt < ARC.idle || S.shown < 0.995;
  S.gaugeAlpha = want ? Math.min(1, S.gaugeAlpha + dt / ARC.fadeIn) : Math.max(0, S.gaugeAlpha - dt / ARC.fadeOut);
  // bubbles while the fill rises (deterministic: fixed cadence, seeded by their index)
  if (t - S.rising < 0.2 && S.shown < 0.995 && S.gaugeAlpha > 0.3 && t - S.switchAt > 0.35) {
    S.bubbleAcc += dt * ARC.bubbles.rate;
    while (S.bubbleAcc >= 1) {
      S.bubbleAcc -= 1; const n = S.bubbleN++;
      const life = lerp(ARC.bubbles.life[0], ARC.bubbles.life[1], hash(n * 3 + 1));
      S.bubbles.push({ n, t0: t, life, pos: clamp(S.shown - ARC.bubbles.behind * hash(n * 7 + 2), 0.02, 1), r: lerp(ARC.bubbles.r[0], ARC.bubbles.r[1], hash(n * 5 + 3)), rise: lerp(ARC.bubbles.rise[0], ARC.bubbles.rise[1], hash(n * 11 + 4)), drift: (hash(n * 13 + 5) - 0.5) * 2 * ARC.bubbles.drift });
    }
  }
  if (S.shotAt === t) S.bubbles.length = 0; // a shot clears them (live)
  S.bubbles = S.bubbles.filter((b) => t - b.t0 < b.life + ARC.bubbles.pop);
}
function c2fov(c, charge) { return charge >= 0.99 ? c.fovFull : c.fovPer * charge; }

// Deterministic replay of a track from 0 to t at a fixed step, with an incremental cache (frames rendered in order cost
// one step each; an earlier t restarts from 0). opts: { dt, key } — a scene with several HUDs passes its own key.
const CACHE = new WeakMap();
export function hudAt(track, t, opts = {}) {
  const dt = opts.dt || 1 / 240;
  let byKey = CACHE.get(track); if (!byKey) { byKey = new Map(); CACHE.set(track, byKey); }
  const key = opts.key || "main";
  let c = byKey.get(key);
  if (!c || c.t > t + 1e-9) { c = { S: createSim({ gun: adapt(track(0)).gun }), t: 0 }; c.S.camSlide = !!opts.camSlide; byKey.set(key, c); }
  while (c.t + dt <= t + 1e-9) { c.t += dt; stepSim(c.S, adapt(track(c.t)), dt); }
  return c.S;
}
// Scene hooks (a scene page imports this same module instance): extras(t) -> fields merged into every step's input
// (scripted head hits `xhit`, `hostile`, `melee`, `throwAim`...); frame(state, t) -> per-frame fields (`throwPts`).
const HOOKS = { extras: null, frame: null };
const WRAP = new WeakMap();
export function setSceneHooks(h) { HOOKS.extras = (h && h.extras) || null; HOOKS.frame = (h && h.frame) || null; }
function withExtras(track) {
  if (!HOOKS.extras) return track;
  let w = WRAP.get(track);
  if (!w || w.ex !== HOOKS.extras) { const ex = HOOKS.extras; w = { ex, fn: (tt) => Object.assign({}, track(tt), ex(tt)) }; WRAP.set(track, w); }
  return w.fn;
}
function resolve(state, t, gunId) {
  if (state && state.__hud) return state;
  if (state && state.hud && state.hud.__hud) return state.hud;
  if (state && typeof state.track === "function") return hudAt(withExtras(state.track), t, { key: state.hudKey, camSlide: typeof state.slideRoll === "number" || typeof state.slideTilt === "number" });
  // fallback: settle one state for 1 s of the same input (no history)
  const S = createSim({ gun: gunId || (state && state.gun) });
  const I = adapt(Object.assign({}, state, gunId ? { gun: gunId } : {}));
  for (let i = 0; i < 60; i++) stepSim(S, I, 1 / 60);
  return S;
}

// The rig's turn this frame: the sim's tilt (squid, or the slide when the engine doesn't drive it) + X2 the engine's
// slide tilt: state.slideTilt = degrees clockwise on screen (the gun and the crosshair turn together, as RIVALS draws
// it); an older engine's slideRoll 0..1 means 20° clockwise. The camera's own roll is ignored (the centre never moves).
function camTurn(x) {
  if (!x) return null;
  if (typeof x.slideTilt === "number") return x.slideTilt;
  if (typeof x.slideRoll === "number") return MOTION.tilt * x.slideRoll;
  return null;
}
function turnOf(S, state) {
  let c = state && state !== S ? camTurn(state) : null;
  if (c == null && S.frameState) c = camTurn(S.frameState);
  if (c == null && typeof S.slideTiltNow === "number") c = S.slideTiltNow;
  return S.tilt + (c || 0);
}

// ------------------------------------------------------------------------------------------------ drawing helpers
function strokeSoft(ctx, path, w, color, alpha) {
  if (alpha <= 0.002) return;
  ctx.lineCap = "round"; ctx.lineJoin = "round";
  ctx.globalAlpha = alpha; ctx.strokeStyle = LOOK.edge; ctx.lineWidth = w + LOOK.edgeW * 2; path(); ctx.stroke();
  ctx.strokeStyle = rgba(color); ctx.lineWidth = w; path(); ctx.stroke();
  ctx.globalAlpha = 1;
}
function dotSoft(ctx, x, y, d, color, alpha) {
  if (alpha <= 0.002) return;
  ctx.globalAlpha = alpha;
  ctx.fillStyle = LOOK.edge; ctx.beginPath(); ctx.arc(x, y, d / 2 + LOOK.edgeW, 0, Math.PI * 2); ctx.fill();
  ctx.fillStyle = rgba(color); ctx.beginPath(); ctx.arc(x, y, d / 2, 0, Math.PI * 2); ctx.fill();
  ctx.globalAlpha = 1;
}
const seg = (ctx, x1, y1, x2, y2) => () => { ctx.beginPath(); ctx.moveTo(x1, y1); ctx.lineTo(x2, y2); };
const arcP = (ctx, cx, cy, r, a0, a1) => () => { ctx.beginPath(); ctx.arc(cx, cy, r, a0, a1); };
function frame(ctx, view) {
  view = view || {};
  const w = view.w || ctx.canvas.width, h = view.h || ctx.canvas.height;
  // view.k / cx / cy: optional scale and centre (the 2-D test page draws zoomed tiles)
  return { w, h, k: view.k != null ? view.k : h / DESIGN_H, cx: view.cx != null ? view.cx : w / 2, cy: view.cy != null ? view.cy : h / 2 };
}
function tintColor(S) {
  const base = mix(LOOK.white, LOOK.hostile, S.hostile);
  if (!S.tintKind) return base;
  const T = LOOK.tint[S.tintKind], dt = S.t - S.tintAt;
  if (dt < 0 || dt > T.hold + T.fade) return base;
  const a = dt <= T.hold ? 1 : 1 - smooth((dt - T.hold) / T.fade);
  return mix(base, T.c, a);
}

// One crosshair style at the origin. k: { spread, kick, charge, zoom, loaded, armed, color, alpha, armAlpha, shots,
// jitter, fullFlash }
export function drawStyle(ctx, name, k) {
  const st = STYLES[name]; const c = k.color, a = k.alpha;
  if (a <= 0.002) return;
  switch (st.kind) {
    case "cross": {
      const d = st.rest + k.spread + k.kick, h = st.len / 2;
      for (let q = 0; q < 4; q++) { const ang = q * 90 * DEG, cx = Math.cos(ang), cy = Math.sin(ang); strokeSoft(ctx, seg(ctx, cx * (d - h), cy * (d - h), cx * (d + h), cy * (d + h)), st.w, c, a * k.armAlpha); }
      dotSoft(ctx, 0, 0, st.dot, c, a); break;
    }
    case "arcs": {
      const r = st.r + k.spread + k.kick, j = k.jitter || 0;
      for (let q = 0; q < 4; q++) { const mid = (45 + q * 90) * DEG, jr = r + (hash(k.shots * 4 + q) - 0.5) * 2 * j; strokeSoft(ctx, arcP(ctx, 0, 0, jr, mid - st.arc / 2 * DEG, mid + st.arc / 2 * DEG), st.w, c, a * k.armAlpha); }
      dotSoft(ctx, 0, 0, st.dot, c, a); break;
    }
    case "brackets": {
      const charge = easeOut(k.charge || 0);
      const gap = lerp(lerp(st.rest, st.zoomed, k.zoom || 0), st.charged, charge) + k.kick + k.spread;
      const R = (st.h * st.h) / (8 * st.sag) + st.sag / 2, half = Math.asin(clamp(st.h / 2 / R, 0, 1));
      for (const sd of [-1, 1]) { const cx = sd * (gap - R); const a0 = sd < 0 ? Math.PI - half : -half, a1 = sd < 0 ? Math.PI + half : half; strokeSoft(ctx, arcP(ctx, cx, 0, R, a0, a1), st.w, c, a * k.armAlpha); }
      if ((k.charge || 0) > 0.001) { const f = k.fullFlash || 0; strokeSoft(ctx, arcP(ctx, 0, 0, st.ring * (1 + MOTION.fullFlashGrow * f), -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * k.charge), st.ringW, mix(c, LOOK.gold, f), a); }
      dotSoft(ctx, 0, 0, st.dot, c, a); break;
    }
    case "blast": {
      const r = st.r * (1 + k.kick) + k.spread * 0.5, ra = k.loaded ? 1 : 0.45;
      strokeSoft(ctx, arcP(ctx, 0, 0, r, 0, Math.PI * 2), st.w, c, a * ra * k.armAlpha);
      for (let q = 0; q < 4; q++) { const ang = (45 + q * 90) * DEG; strokeSoft(ctx, seg(ctx, Math.cos(ang) * r, Math.sin(ang) * r, Math.cos(ang) * (r - st.notch), Math.sin(ang) * (r - st.notch)), st.w, c, a * ra * k.armAlpha); }
      const armed = k.armed == null ? 1 : k.armed;
      if (k.loaded) {
        const ro = Math.max(st.outer, r + 15) * lerp(0.6, 1, backOut(armed)), spin = (1 - easeOut(armed)) * 45 * DEG;
        for (let q = 0; q < st.dashes; q++) { const m = q * (360 / st.dashes) * DEG + spin + 22.5 * DEG; strokeSoft(ctx, arcP(ctx, 0, 0, ro, m - 9 * DEG, m + 9 * DEG), 2, c, a * 0.55 * smooth(armed * 1.5)); }
      }
      dotSoft(ctx, 0, 0, st.dot, c, a); break;
    }
    case "ring": {
      const r = st.r * (1 + k.kick) + k.spread;
      strokeSoft(ctx, arcP(ctx, 0, 0, r, 0, Math.PI * 2), st.w, c, a * k.armAlpha);
      for (let q = 0; q < 4; q++) { const ang = q * 90 * DEG; strokeSoft(ctx, seg(ctx, Math.cos(ang) * (r + 3), Math.sin(ang) * (r + 3), Math.cos(ang) * (r + 3 + st.tick), Math.sin(ang) * (r + 3 + st.tick)), st.w, c, a * k.armAlpha); }
      dotSoft(ctx, 0, 0, st.dot, c, a); break;
    }
  }
}

// ------------------------------------------------------------------------------------------------ public draws
export function drawCrosshair(ctx, gunId, state, t, view) {
  const S = resolve(state, t, gunId);
  const F = frame(ctx, view);
  const scopeHide = 1 - smooth(S.scope * 1.6); // the brackets give way to the scope's own reticle
  if (scopeHide <= 0.002) return S;
  ctx.save();
  ctx.translate(F.cx, F.cy); ctx.scale(F.k, F.k);
  ctx.rotate(turnOf(S, state) * DEG); // the whole rig turns about the centre (squid, X2 slide); the centre never moves
  const tt = S.t;
  let pop = 1;
  const hp = (tt - S.hitAt) / MOTION.hitPop; if (hp >= 0 && hp < 1) pop *= 1 + (S.hitKind === "hit" ? 0.16 : S.hitKind === "head" ? 0.22 : 0.26) * Math.sin(Math.PI * hp); // live x1.16 / 1.22 / 1.26
  const rp = (tt - S.readyAt) / MOTION.readyPop; if (rp >= 0 && rp < 1) pop *= 1 + MOTION.readyPopScale * Math.sin(Math.PI * rp);
  const vp = (tt - S.viewAt) / FP.viewPop; if (vp >= 0 && vp < 1) pop *= lerp(FP.viewPopFrom, 1, backOut(vp)); // X12
  const mp = (tt - S.meleeAt) / FP.meleeSwipe; if (mp >= 0 && mp < 1) pop *= lerp(FP.meleeDip, 1, smooth(mp)); // X10
  const color = tintColor(S);
  const throwDim = 1 - 0.5 * S.throwAim;
  const base = {
    spread: S.gap + S.pop + FP.runGap * S.run, kick: S.kick, charge: S.charge, zoom: S.zoom,
    loaded: S.loaded, armed: S.armedAt > NEVER ? clamp((tt - S.armedAt) / 0.3, 0, 1) : 1, shots: S.shots,
    jitter: tt - S.shotAt < 0.12 ? STYLES[S.style].jitter || 0 : 0,
    fullFlash: S.fullAt > NEVER ? Math.max(0, 1 - (tt - S.fullAt) / MOTION.fullFlash) : 0,
    color, armAlpha: (S.reloading ? MOTION.reloadAlpha : 1) * lerp(1, FP.runAlpha, S.run),
  };
  const sw = tt - S.switchAt;
  if (S.prev && sw >= 0 && sw < MOTION.switchOut) {
    const p = sw / MOTION.switchOut, sc = lerp(1, MOTION.switchOutScale, p);
    ctx.save(); ctx.scale(sc, sc);
    drawStyle(ctx, S.prev.style, Object.assign({}, base, { spread: S.prev.gap, kick: 0, charge: 0, loaded: S.prev.loaded, alpha: (1 - p) * scopeHide }));
    ctx.restore();
  }
  let alpha = 1;
  ctx.save();
  if (S.switchAt > NEVER && sw >= 0 && sw < MOTION.switchOut * 0.5 + MOTION.switchIn) {
    const p = clamp((sw - MOTION.switchOut * 0.5) / MOTION.switchIn, 0, 1);
    alpha = smooth(p * 1.6); ctx.rotate(-MOTION.switchTurn * (1 - easeOut(p)) * DEG); base.spread += MOTION.switchSpread * (1 - backOut(p));
  }
  ctx.scale(pop, pop);
  drawStyle(ctx, S.style, Object.assign({}, base, { alpha: alpha * scopeHide * throwDim }));
  ctx.restore();
  // X10 melee swipe: a quick white slash across the crosshair
  if (mp >= 0 && mp < 1) {
    const u = easeOut(mp), a0 = -2.2 + 1.6 * u, a1 = a0 - 0.9;
    ctx.save(); ctx.rotate(-0.35);
    strokeSoft(ctx, arcP(ctx, 0, 34, 52, a1, a0), 3.2 * (1 - mp * 0.6), LOOK.white, 0.9 * (1 - smooth(mp)));
    ctx.restore();
  }
  ctx.restore();
  return S;
}

// X5: the Ink Sniper's scope in first person.
export function drawScope(ctx, state, t, view) {
  const S = resolve(state, t);
  if (S.scope <= 0.001) return S;
  const F = frame(ctx, view);
  const p = S.scope, e = easeOut(p);
  const R = SCOPE.radius * DESIGN_H * F.k;
  const diag = Math.hypot(F.w, F.h) / 2 + 40;
  const kickU = (S.t - S.scopeShotAt) / 0.14;
  const thump = kickU >= 0 && kickU < 1 ? 1 + 0.014 * Math.sin(Math.PI * kickU) : 1;
  const r = lerp(diag, R, e) * thump;
  ctx.save();
  // black outside the lens
  ctx.globalAlpha = smooth(p * 1.4);
  ctx.fillStyle = SCOPE.black;
  ctx.beginPath(); ctx.rect(0, 0, F.w, F.h); ctx.arc(F.cx, F.cy, r, 0, Math.PI * 2, true); ctx.fill("evenodd");
  // dark rim inside the lens + glass tint
  const rim = SCOPE.rim * F.k;
  const rg = ctx.createRadialGradient(F.cx, F.cy, Math.max(0, r - rim * 1.6), F.cx, F.cy, r + 1);
  rg.addColorStop(0, "rgba(8,10,18,0)"); rg.addColorStop(0.55, "rgba(8,10,18,0.35)"); rg.addColorStop(1, "rgba(5,6,10,0.95)");
  ctx.fillStyle = rg; ctx.beginPath(); ctx.arc(F.cx, F.cy, r + 1, 0, Math.PI * 2); ctx.fill();
  ctx.fillStyle = SCOPE.tint; ctx.beginPath(); ctx.arc(F.cx, F.cy, r, 0, Math.PI * 2); ctx.fill();
  // a soft glint up-left
  ctx.globalAlpha = smooth(p) * 0.18;
  const gl = ctx.createRadialGradient(F.cx - r * 0.42, F.cy - r * 0.48, 0, F.cx - r * 0.42, F.cy - r * 0.48, r * 0.5);
  gl.addColorStop(0, "rgba(255,255,255,0.9)"); gl.addColorStop(1, "rgba(255,255,255,0)");
  ctx.fillStyle = gl; ctx.beginPath(); ctx.arc(F.cx, F.cy, r, 0, Math.PI * 2); ctx.fill();
  // the thin ring line near the edge
  ctx.globalAlpha = smooth(p);
  ctx.strokeStyle = "rgba(12,14,22,0.75)"; ctx.lineWidth = SCOPE.ringW * F.k;
  ctx.beginPath(); ctx.arc(F.cx, F.cy, r - SCOPE.ringInset * F.k, 0, Math.PI * 2); ctx.stroke();
  // hairlines through the lens
  const rr = r - SCOPE.ringInset * F.k;
  ctx.fillStyle = SCOPE.hairColor;
  const hw = SCOPE.hair * F.k;
  ctx.fillRect(F.cx - rr, F.cy - hw / 2, rr * 2, hw); ctx.fillRect(F.cx - hw / 2, F.cy - rr, hw, rr * 2);
  // posts (fill with the team ink from the rim inward as the charge builds; gold flash at full)
  const pw = SCOPE.post * F.k, inner = SCOPE.postInner * rr;
  const flash = S.fullAt > NEVER ? Math.max(0, 1 - (S.t - S.fullAt) / 0.3) : 0;
  const ch = S.charge;
  const inkC = mix(S.ink, LOOK.gold, flash);
  for (let q = 0; q < 4; q++) {
    ctx.save(); ctx.translate(F.cx, F.cy); ctx.rotate(q * Math.PI / 2);
    // post body: from inner to rr along +x
    ctx.fillStyle = rgba(SCOPE.postColor, 1);
    roundRect(ctx, inner, -pw / 2, rr - inner, pw, pw * 0.3); ctx.fill();
    if (ch > 0.001) {
      const len = (rr - inner) * ch;
      ctx.fillStyle = rgba(inkC, 1); roundRect(ctx, rr - len, -pw / 2, len, pw, pw * 0.3); ctx.fill();
      ctx.fillStyle = "rgba(255,255,255,0.35)"; ctx.fillRect(rr - len + 1, -pw / 2 + 1.5 * F.k, Math.max(0, len - 2), pw * 0.22);
      // meniscus bead at the ink's inner end
      ctx.fillStyle = rgba(mix(inkC, LOOK.white, 0.5), 0.9); ctx.beginPath(); ctx.arc(rr - len, 0, pw * 0.5, 0, Math.PI * 2); ctx.fill();
    }
    ctx.restore();
  }
  // centre dot + charge ring (the live sniper ring, scaled up for the scope)
  ctx.save(); ctx.translate(F.cx, F.cy); ctx.scale(F.k, F.k);
  if (ch > 0.001) {
    const rad = SCOPE.chargeRing * (1 + MOTION.fullFlashGrow * flash * 0.6);
    ctx.globalAlpha = 0.45 * smooth(p); ctx.strokeStyle = LOOK.edge; ctx.lineWidth = SCOPE.chargeRingW + 2; ctx.beginPath(); ctx.arc(0, 0, rad, 0, Math.PI * 2); ctx.stroke();
    strokeSoft(ctx, arcP(ctx, 0, 0, rad, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * ch), SCOPE.chargeRingW, mix(LOOK.white, LOOK.gold, flash), smooth(p));
  }
  dotSoft(ctx, 0, 0, SCOPE.dot, tintColor(S), smooth(p));
  ctx.restore();
  ctx.restore();
  return S;
}
function roundRect(ctx, x, y, w, h, r) { ctx.beginPath(); ctx.roundRect ? ctx.roundRect(x, y, w, h, r) : ctx.rect(x, y, w, h); }

// Hit ticks (live D7, 10-12) + X8 the splat marker's red ink burst. Drawn above the scope.
export function drawHitMarker(ctx, state, t, view) {
  const S = resolve(state, t);
  const F = frame(ctx, view);
  const tt = S.t;
  ctx.save(); ctx.translate(F.cx, F.cy); ctx.scale(F.k, F.k); ctx.rotate(turnOf(S, state) * DEG);
  // X8: red ink burst behind the kill ticks
  const ku = (tt - S.killAt) / FP.splat.life;
  if (ku >= 0 && ku < 1) {
    const sp = FP.splat;
    const ringU = (tt - S.killAt) / sp.ring;
    if (ringU < 1) strokeSoft(ctx, arcP(ctx, 0, 0, lerp(sp.ringR0, sp.ringR1, easeOut(ringU)), 0, Math.PI * 2), 3.2 * (1 - ringU), LOOK.tint.kill.c, 0.9 * (1 - ringU));
    for (let i = 0; i < sp.drops; i++) {
      const ang = (i / sp.drops) * Math.PI * 2 + 0.39 + (hash(S.killAt * 7 + i) - 0.5) * 0.5;
      const dist = lerp(sp.r0, sp.r1 * lerp(0.75, 1.1, hash(i * 3 + S.killAt)), easeOut(ku));
      const size = lerp(sp.size, 1.2, ku) * lerp(0.8, 1.2, hash(i + 11));
      const x = Math.cos(ang) * dist, y = Math.sin(ang) * dist + 14 * ku * ku; // they droop a little
      ctx.save(); ctx.translate(x, y); ctx.rotate(ang);
      ctx.globalAlpha = 1 - smooth(ku);
      ctx.fillStyle = LOOK.edge; teardrop(ctx, size + LOOK.edgeW); ctx.fill();
      ctx.fillStyle = rgba(LOOK.tint.kill.c); teardrop(ctx, size); ctx.fill();
      ctx.fillStyle = "rgba(255,255,255,0.55)"; ctx.beginPath(); ctx.arc(-size * 0.2, -size * 0.3, size * 0.3, 0, Math.PI * 2); ctx.fill();
      ctx.restore();
    }
  }
  const kill = S.hitKind === "kill";
  const tp = (tt - S.hitAt) / (kill ? MOTION.killTicks : MOTION.hitTicks);
  if (tp >= 0 && tp < 1) {
    const tc = kill ? LOOK.red : S.hitKind === "head" ? LOOK.gold : LOOK.white;
    const r0 = MOTION.tickR + MOTION.tickGrow * easeOut(tp) + (kill ? 4 : 0), len = kill ? MOTION.killTickLen : MOTION.tickLen;
    for (let q = 0; q < 4; q++) { const ang = (45 + q * 90) * DEG; strokeSoft(ctx, seg(ctx, Math.cos(ang) * r0, Math.sin(ang) * r0, Math.cos(ang) * (r0 + len), Math.sin(ang) * (r0 + len)), kill ? MOTION.killTickW : MOTION.tickW, tc, 1 - smooth(tp)); }
  }
  ctx.restore();
  return S;
}
function teardrop(ctx, s) { // points along +x
  ctx.beginPath(); ctx.moveTo(s * 2.2, 0); ctx.quadraticCurveTo(s * 0.6, -s * 1.05, 0, -s); ctx.arc(0, 0, s, -Math.PI / 2, Math.PI / 2, true); ctx.quadraticCurveTo(s * 0.6, s * 1.05, s * 2.2, 0); ctx.closePath();
}

// --- the ink arc (Trythis, live 10-19): length table of the Figma path, relative to the crosshair centre
const ARC_PTS = (() => {
  const pts = [];
  for (const c of ARC.path) for (let i = 0; i <= 64; i++) {
    const u = i / 64, v = 1 - u;
    const x = v * v * v * c[0] + 3 * v * v * u * c[2] + 3 * v * u * u * c[4] + u * u * u * c[6];
    const y = v * v * v * c[1] + 3 * v * v * u * c[3] + 3 * v * u * u * c[5] + u * u * u * c[7];
    if (!pts.length || Math.hypot(x - 960 - pts[pts.length - 1][0], y - 540 - pts[pts.length - 1][1]) > 1e-6) pts.push([x - 960, y - 540]);
  }
  pts.reverse(); // bottom end first: the fill rises from the bottom
  const L = [0]; for (let i = 1; i < pts.length; i++) L.push(L[i - 1] + Math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]));
  return { pts, L, len: L[L.length - 1] };
})();
export const ARC_LENGTH = ARC_PTS.len;
function arcAt(share) {
  const s = clamp(share, 0, 1) * ARC_PTS.len, L = ARC_PTS.L, P = ARC_PTS.pts;
  let i = 1; while (i < L.length - 1 && L[i] < s) i++;
  const u = (s - L[i - 1]) / Math.max(1e-6, L[i] - L[i - 1]);
  const x = lerp(P[i - 1][0], P[i][0], u), y = lerp(P[i - 1][1], P[i][1], u);
  const dx = P[i][0] - P[i - 1][0], dy = P[i][1] - P[i - 1][1], dl = Math.hypot(dx, dy) || 1;
  return { x, y, nx: dy / dl, ny: -dx / dl }; // outward normal (the arc bulges right)
}
function arcPath(ctx, a, b, off = [0, 0]) {
  a = clamp(a, 0, 1); b = clamp(b, 0, 1); if (b - a < 1e-4) return false;
  ctx.beginPath(); const p0 = arcAt(a); ctx.moveTo(p0.x + off[0], p0.y + off[1]);
  const s0 = a * ARC_PTS.len, s1 = b * ARC_PTS.len;
  for (let i = 0; i < ARC_PTS.pts.length; i++) if (ARC_PTS.L[i] > s0 && ARC_PTS.L[i] < s1) ctx.lineTo(ARC_PTS.pts[i][0] + off[0], ARC_PTS.pts[i][1] + off[1]);
  const p1 = arcAt(b); ctx.lineTo(p1.x + off[0], p1.y + off[1]);
  return true;
}
export function drawInkArc(ctx, state, t, view) {
  const S = resolve(state, t);
  const a = smooth(S.gaugeAlpha);
  if (a <= 0.002) return S;
  const F = frame(ctx, view);
  const tt = S.t;
  ctx.save(); ctx.translate(F.cx, F.cy); ctx.scale(F.k, F.k); ctx.rotate(turnOf(S, state) * DEG);
  // refused shake + full pop about the arc's middle (27, -3)
  const ru = (tt - S.refusedAt) / ARC.refused.shake;
  const shake = ru >= 0 && ru < 1 ? Math.sin(ru * ARC.refused.shake * ARC.refused.rate * Math.PI * 2) * ARC.refused.amp * (1 - ru) : 0;
  const fu = (tt - S.fullShineAt) / ARC.full.pop;
  const ps = fu >= 0 && fu < 1 ? 1 + (ARC.full.scale - 1) * Math.sin(Math.PI * fu) : 1;
  ctx.translate(shake + FP.arcOut * (S.fpArc || 0), 0); ctx.translate(27, -3); ctx.scale(ps, ps); ctx.translate(-27, 3);
  ctx.globalAlpha = a; ctx.lineCap = "round"; ctx.lineJoin = "round";
  // outline + track
  arcPath(ctx, 0, 1); ctx.strokeStyle = ARC.outline; ctx.lineWidth = ARC.outlineW; ctx.stroke();
  arcPath(ctx, 0, 1); ctx.strokeStyle = ARC.track; ctx.lineWidth = ARC.w; ctx.stroke();
  const lv = clamp(S.shown, 0, 1);
  // red flash on the empty part (refused)
  if (ru >= 0 && ru < 1 && Math.floor((tt - S.refusedAt) / ARC.refused.flash) % 2 === 0) { if (arcPath(ctx, lv, 1)) { ctx.strokeStyle = rgba(ARC.low.color, 0.95); ctx.lineWidth = ARC.w; ctx.stroke(); } }
  // ghost
  if (S.ghost > lv + 0.004 && arcPath(ctx, lv, S.ghost)) { ctx.strokeStyle = rgba(mix(S.ink, LOOK.white, ARC.ghost.lighten), ARC.ghost.opacity); ctx.lineWidth = ARC.w; ctx.stroke(); }
  // fill (low: pulses toward red)
  const lowK = S.low ? ARC.low.mix * (0.5 + 0.5 * Math.sin(tt * ARC.low.rate)) : 0;
  const fillC = mix(S.ink, ARC.low.color, lowK);
  if (lv > 0.002 && arcPath(ctx, 0, lv)) { ctx.strokeStyle = rgba(fillC); ctx.lineWidth = ARC.w; ctx.stroke(); }
  if (lv > 0.06) {
    const ins = ARC.hiInset / ARC_PTS.len;
    if (arcPath(ctx, ins, lv - ins, ARC.hiOff)) { ctx.strokeStyle = rgba(mix(fillC, LOOK.white, ARC.hiLighten)); ctx.lineWidth = ARC.hiW; ctx.stroke(); }
  }
  // full shine: a white band runs up the arc
  const su = (tt - S.fullShineAt) / ARC.full.shine;
  if (su > 0 && su < 1) {
    const L = ARC_PTS.len, head = su * (L + ARC.full.lead);
    if (arcPath(ctx, Math.max(0, head - ARC.full.len) / L, Math.min(L, head) / L)) { ctx.strokeStyle = `rgba(255,255,255,${ARC.full.opacity * (1 - su * su)})`; ctx.lineWidth = ARC.w + 0.9; ctx.stroke(); }
  }
  // meniscus while rising
  if (tt - S.rising < 0.2 && lv > 0.02 && lv < 0.995) {
    const m = arcAt(lv);
    ctx.fillStyle = `rgba(255,255,255,${ARC.menisc.opacity + ARC.menisc.pulse * Math.sin(2 * Math.PI * tt / ARC.menisc.period)})`;
    ctx.beginPath(); ctx.arc(m.x, m.y, ARC.menisc.r, 0, Math.PI * 2); ctx.fill();
  }
  // bubbles off the outer side
  for (const b of S.bubbles) {
    const u = (tt - b.t0) / b.life;
    const p = arcAt(b.pos);
    if (u < 1) {
      const e = easeOut(u), rr = b.r * lerp(0.6, 1.2, u);
      const x = p.x + p.nx * b.rise * e + Math.sin(u * 9 + b.n) * ARC.bubbles.wobble + b.drift * u * 0.3;
      const y = p.y + p.ny * b.rise * e - 8 * e;
      ctx.globalAlpha = a * clamp(u / 0.15, 0, 1) * 0.9;
      ctx.fillStyle = rgba(S.ink); ctx.beginPath(); ctx.arc(x, y, rr, 0, Math.PI * 2); ctx.fill();
      ctx.strokeStyle = "rgba(255,255,255,0.85)"; ctx.lineWidth = 0.7; ctx.stroke();
      ctx.fillStyle = "rgba(255,255,255,0.8)"; ctx.beginPath(); ctx.arc(x - rr * 0.35, y - rr * 0.35, rr * 0.3, 0, Math.PI * 2); ctx.fill();
    } else {
      const pu = (tt - b.t0 - b.life) / ARC.bubbles.pop;
      const x = p.x + p.nx * b.rise + b.drift * 0.3, y = p.y + p.ny * b.rise - 8;
      ctx.globalAlpha = a * (1 - pu); ctx.strokeStyle = "#fff"; ctx.lineWidth = 0.8;
      ctx.beginPath(); ctx.arc(x, y, b.r * lerp(1.2, 2, pu), 0, Math.PI * 2); ctx.stroke();
    }
  }
  ctx.restore();
  return S;
}

// X6: ADS vignette (first person, every gun but the scoped sniper)
export function drawAdsVignette(ctx, state, t, view) {
  const S = resolve(state, t);
  if (S.view !== "First" || S.zoom <= 0.001) return S;
  const a = FP.adsVignette * smooth(S.zoom) * (1 - S.scope);
  if (a <= 0.002) return S;
  const F = frame(ctx, view);
  const g = ctx.createRadialGradient(F.cx, F.cy, F.h * 0.42, F.cx, F.cy, Math.hypot(F.w, F.h) * 0.55);
  g.addColorStop(0, "rgba(6,8,16,0)"); g.addColorStop(1, `rgba(6,8,16,${a})`);
  ctx.save(); ctx.fillStyle = g; ctx.fillRect(0, 0, F.w, F.h); ctx.restore();
  return S;
}

// X9: the grenade's throw arc (hold G). The live game draws beads in the world (SubWeaponConfig Visual.ArcBead*); in first
// person they start at the hand (the first bead hidden, the next two fading in). `state.throwPts` = projected screen points
// [{x, y, s}] (s = perspective scale 0..1) ending at the landing point; or the 2-D test page's fake projection.
export function drawThrowArc(ctx, state, t, view) {
  const S = resolve(state, t);
  if (S.throwAim <= 0.002) return S;
  const F = frame(ctx, view);
  const pts = (state && state.throwPts) || S.throwPts || fakeThrow(F, t);
  const a = smooth(S.throwAim);
  ctx.save();
  const n = pts.length;
  for (let i = 1; i < n - 1; i++) {
    const p = pts[i];
    const r = clamp(p.r != null ? p.r : 20 * p.s, 2.2, 13) * F.k; // the live bead (0.35 studs) at its depth
    const flow = 0.5 + 0.5 * Math.sin(i * 0.8 - t * 10); // beads pulse along the path
    ctx.globalAlpha = a * lerp(0.55, 0.95, flow) * clamp(i / 3, 0, 1); // the bead at the hand is hidden, the next fade in
    ctx.fillStyle = LOOK.edge; ctx.beginPath(); ctx.arc(p.x, p.y, r + 1, 0, Math.PI * 2); ctx.fill();
    ctx.fillStyle = rgba(S.ink); ctx.beginPath(); ctx.arc(p.x, p.y, r, 0, Math.PI * 2); ctx.fill();
    ctx.fillStyle = "rgba(255,255,255,0.7)"; ctx.beginPath(); ctx.arc(p.x - r * 0.3, p.y - r * 0.3, r * 0.35, 0, Math.PI * 2); ctx.fill();
  }
  // the landing ring (the live DangerRing look): the blast radius on the ground, pulsing
  const L = pts[n - 1];
  if (L) {
    const rx = (L.rx || 90) * F.k, ry = (L.ry || 28) * F.k, pu = 0.5 + 0.5 * Math.sin(t * 6);
    ctx.globalAlpha = a * 0.28; ctx.fillStyle = rgba(S.ink); ctx.beginPath(); ctx.ellipse(L.x, L.y, rx, ry, 0, 0, Math.PI * 2); ctx.fill();
    ctx.globalAlpha = a * (0.7 + 0.3 * pu); ctx.strokeStyle = "#fff"; ctx.lineWidth = 2.4 * F.k; ctx.setLineDash([10 * F.k, 8 * F.k]); ctx.lineDashOffset = -t * 30;
    ctx.beginPath(); ctx.ellipse(L.x, L.y, rx * (0.96 + 0.04 * pu), ry * (0.96 + 0.04 * pu), 0, 0, Math.PI * 2); ctx.stroke(); ctx.setLineDash([]);
    ctx.globalAlpha = a; ctx.fillStyle = rgba(S.ink); ctx.beginPath(); ctx.arc(L.x, L.y, 5 * F.k, 0, Math.PI * 2); ctx.fill();
  }
  ctx.restore();
  return S;
}
// A plausible projected throw for the 2-D page (camera 1.6 studs above the hand, aim pitch slightly up).
function fakeThrow(F, t) {
  const g = GUNS.InkGrenade.throw, pitch = clamp(0.05 + g.pitchOffset, g.minPitch, g.maxPitch);
  const vz = Math.cos(pitch) * g.speed, vy = Math.sin(pitch) * g.speed + g.upBoost;
  const f = focalPx(FOV.first, F.h), pts = [];
  const hand = { x: 1.1, y: -1.2, z: 1.2 }; // studs: right, down, forward of the camera
  for (let i = 0; i <= 60; i++) {
    const s = i / 30; const z = hand.z + vz * s, y = hand.y + vy * s - 0.5 * g.gravity * s * s, x = hand.x * (1 - s * 0.9);
    if (y < -5.4 && i > 4) { pts.push({ x: F.cx + (x / z) * f, y: F.cy - (-5.4 / z) * f, s: 6 / z, rx: (12 / z) * f * 0.5, ry: (12 / z) * f * 0.5 * (5.4 / z) }); break; }
    pts.push({ x: F.cx + (x / z) * f, y: F.cy - (y / z) * f, s: Math.min(1, 6 / z), r: (0.2 / z) * f });
  }
  return pts;
}

// Everything in the right order: throw arc, ADS vignette, scope, crosshair, ink arc, hit marker.
export function drawHud(ctx, state, t, view) {
  const S = resolve(state, t, state && state.gun);
  if (HOOKS.frame) { const f = HOOKS.frame(state, t) || {}; if (f.throwPts !== undefined) S.throwPts = f.throwPts; }
  S.frameState = state && state !== S ? state : null; // the engine's state this frame, read by turnOf(S, S)
  drawThrowArc(ctx, S, t, view);
  drawAdsVignette(ctx, S, t, view);
  drawScope(ctx, S, t, view);
  drawCrosshair(ctx, S.gun, S, t, view);
  drawInkArc(ctx, S, t, view);
  drawHitMarker(ctx, S, t, view);
  return S;
}
