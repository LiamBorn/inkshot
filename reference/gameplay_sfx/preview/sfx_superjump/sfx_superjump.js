// sfx_superjump.js — gameplay SFX plan video: the Super Jump map, the jump to a teammate (charge, launch, flight,
// landing), the landing marker from an enemy's view, the respawn at base under the ink wipe, and the matchmaking
// server trip (TELEPORTING screen out, arrival on the new server).
// Map footage = the LIVE InkShot Teleporting screen (reference/teleport_inkshot/videos/tp_open, tp_pick), the trip =
// reference/matchmaking/videos/mm_teleport (frames in f_*/, captions removed by tools/clean_frames.py). The death
// screen + respawn wipe are the LIVE DeathScreenFinal renderer (../sfx_spectate/dsport.js). Pure function of t.
import * as M from "../mk.js";
import * as S from "../sfx.js";
import * as DS from "../sfx_spectate/dsport.js";
import * as X from "../sfx_spectate/shared.js";
const K = M.K, C = M.C, W = M.W, H = M.H;
const { u01, clamp, lerp, ease } = M;

await DS.load();
M.boot({
  art: { a1: "../art/bg_arena1.jpg", enemy: "bg_enemy2.jpg", death: "../sfx_spectate/ds_art/bg_death.jpg", spawn: "../sfx_spectate/ds_art/bg_spawn.jpg" },
  onReady: () => DS.ready(),
});

// ---------------------------------------------------------------- timeline
const FPS = 30;
const CLIP = { open: { dir: "f_open", n: 60 }, close: { dir: "f_close", n: 68 }, peek: { dir: "f_peek", n: 63 }, pick: { dir: "f_pick", n: 270 }, trip: { dir: "f_trip", n: 276 } };
// 1 MAP: tp_open 0.45-2.42 s (tap M, swing up), tp_open 4.6-6.83 (click X), tp_open 6.9-8.97 (hold M, let go)
const A0 = 2.55, A_CLOSE = A0 + 59 / FPS, A_PEEK = A_CLOSE + 67 / FPS, B0 = A_PEEK + 62 / FPS;
const T = { open1: A0 + 15 / FPS, close1: A_CLOSE + 41 / FPS, open2: A_PEEK + 4 / FPS, close2: A_PEEK + 32 / FPS, open3: B0 + 5 / FPS };
// 2 SUPER JUMP: tp_open 0.78-1.92 (tap M again), then tp_pick frames 1-40, 70-150, 186-232, a 0.4 s hold on the pick,
// then 232-269 (the 0.75 s charge = 23 frames, launch at frame 255). The hold separates MapLock from the charge.
const B2 = B0 + 34 / FPS, PSEG = [[1, 40], [70, 150], [186, 232]], HOLD = 0.4, XF = 0.15;
function pickFrame(t) { let s = t - B2; for (const [a, b] of PSEG) { const d = (b - a) / FPS; if (s < d) return a + s * FPS; s -= d; } return s < HOLD ? 232 : Math.min(269, 232 + (s - HOLD) * FPS); }
function pickTime(f) { let t = B2; for (const [a, b] of PSEG) { if (f >= a && f <= b) return t + (f - a) / FPS; t += (b - a) / FPS; } return t; }
const JOINS = [{ t: pickTime(70), from: 40 }, { t: pickTime(186), from: 150 }];
Object.assign(T, { hov1: pickTime(26), hov2: pickTime(82), hov3: pickTime(142), hov4: pickTime(202), lock: pickTime(232) });
T.charge = T.lock + HOLD;
const L = T.charge + 23 / FPS, FLY = 1.75;                     // flight 1.15 + min(0.6, d/320) s: a long jump
Object.assign(T, { launch: L, fly: L + 0.4, land: L + FLY });
// 3 LANDING MARKER (an enemy near theRealSanti): marker at the charge, the jumper lands 0.75 + FLY later
const C0 = L + 4.0;
T.marker = C0 + 1.4; T.land2 = T.marker + 0.75 + FLY;
// 4 RESPAWN: the death screen with SPAWN ready, pressed, the SplatWipe (cover 1.2 s, hold 0.12, reveal)
const D0 = T.land2 + 1.8;
const DEATH = DS.makeDeath({
  t0: D0 - 6.0, press: D0 + 1.3, ink: DS.INK.Cobalt, playerInk: DS.INK.Tangerine, killer: { ...DS.KILLER.cosmic },
  bg: { before: "-", death: "-", after: "-" }, hover: [[D0 + 0.95, D0 + 1.7]],
});
Object.assign(T, { press: D0 + 1.3, wipe: DEATH.wipeAt, clear: DEATH.releaseAt, respawn: DEATH.releaseAt + 0.45 });
// 5 SERVER TRIP: mm_teleport 2.2-10.7 s (lime wipe at frame 18, the TELEPORTING screen's hole at 43, logo at 160)
const E0 = T.respawn + 1.8, TRIP_END = 255;
Object.assign(T, { lime: E0 + 18 / FPS, tpOut: E0 + 43 / FPS, tpIn: E0 + 160 / FPS });
const DUR = E0 + TRIP_END / FPS + 0.5;

const CH = ["MAP", "SUPER JUMP", "LANDING MARKER", "RESPAWN", "SERVER TRIP"];
const SEG = [{ a: A0 - 0.1, b: B0 }, { a: B0, b: C0 }, { a: C0, b: D0 }, { a: D0, b: E0 }, { a: E0, b: DUR + 1 }];
const HEAD = [
  { badge: "1 · MAP", title: "Super Jump map", sub: "M opens it · X or letting go of M closes it", dy: 290 },
  { badge: "2 · SUPER JUMP", title: "Jump to a teammate", sub: "Hover, pick, charge, launch, fly, land", dy: 290 },
  { badge: "3 · LANDING MARKER", title: "Heard near the landing spot", sub: "An enemy's view of the same jump", dy: 0 },
  { badge: "4 · RESPAWN", title: "Respawn at base", sub: "SPAWN: the wipe covers, clears, you pop out", dy: 0 },
  { badge: "5 · SERVER TRIP", title: "Server trip", sub: "TELEPORTING out, then the arrival", dy: 0 },
];

// ---------------------------------------------------------------- footage
function footPlan(t) {
  const F = (clip, i, a = 1) => ({ clip, i, a });
  if (t < A0) return [F(CLIP.open, 0)];
  if (t < A_CLOSE) return [F(CLIP.open, (t - A0) * FPS)];
  if (t < A_PEEK) { const u = u01(t, A_CLOSE, A_CLOSE + 0.2), l = [F(CLIP.close, (t - A_CLOSE) * FPS, u)]; if (u < 1) l.unshift(F(CLIP.open, 59)); return l; }
  if (t < B0) return [F(CLIP.peek, (t - A_PEEK) * FPS)];
  if (t < B2) return [F(CLIP.open, 10 + (t - B0) * FPS)];
  if (t < L + 0.13) {
    const l = [F(CLIP.pick, pickFrame(t))];
    if (t < B2 + XF) { l[0].a = u01(t, B2, B2 + XF); l.unshift(F(CLIP.open, 44)); }
    for (const j of JOINS) if (t >= j.t && t < j.t + XF) { l[0].a = u01(t, j.t, j.t + XF); l.unshift(F(CLIP.pick, j.from)); }
    return l;
  }
  if (t >= E0 - 0.3) return [F(CLIP.trip, Math.min(TRIP_END + 20, Math.max(0, (t - E0) * FPS)))];
  return [];
}
const FOOT = X.footage(footPlan);

// ---------------------------------------------------------------- 2b: launch, flight, landing (bg_arena1 = the world under the map)
const SPOT = { x: 1180, y: 530 };            // the landing spot (image px of bg_arena1, mid-distance floor)
const BODY = { x: 830, y: 820 }, FEET = { x: 830, y: 945 };
const CAM = [[0.25, { z: 1, ox: 0, oy: 0 }], [0.85, { z: 1.55, ox: -528, oy: 0 }], [1.45, { z: 1.75, ox: -1065, oy: -150 }], [1.75, { z: 1.9, ox: -1282, oy: -255 }], [4.0, { z: 1.84, ox: -1220, oy: -225 }]];
const JUMPER = [[0, { x: 830, y: 790, s: 1.9 }], [0.25, { x: 880, y: 560, s: 2.1 }], [0.85, { x: 930, y: 430, s: 1.8 }], [1.45, { x: 990, y: 590, s: 1.2 }], [1.75, { x: 960, y: 752, s: 0.6 }]];
function flight(g, t) {
  const tau = t - L; if (tau < 0 || t > C0 + 0.3) return;
  const cam = X.keys(tau, CAM), sh = M.shakeOffset(t, [{ t0: T.land, amp: 14, dur: 0.35 }]);
  cam.ox += sh.x; cam.oy += sh.y;
  const a = u01(tau, 0, 0.12) * (1 - u01(t, C0 - 0.05, C0 + 0.3));
  g.save(); g.globalAlpha *= a;
  X.view(g, M.img("a1"), cam);
  const sp = X.at(cam, SPOT.x, SPOT.y);
  X.marker(g, t, sp.x, sp.y, 0.6 * cam.z, L - 0.75, T.land);
  // the landing: big splat + glob ring + ripple
  if (t >= T.land) {
    const dt = t - T.land, k = K.land(dt, K.Presets.Splat, 1);
    M.inkSplat(g, sp.x, sp.y, 160, C.ally, { seed: 12, grow: k.s, squash: 0.3, drops: 0 });
    M.ring(g, sp.x, sp.y, 40 + 260 * ease.outCubic(u01(dt, 0, 0.6)), { lw: 8, color: "#ffd27a", alpha: 0.8 * (1 - u01(dt, 0, 0.6)) });
    M.burst(g, t, T.land, sp.x, sp.y - 20, { color: C.ally, n: 16, speed: 760, size: 15, seed: 21, life: 0.75, spread: Math.PI * 1.2 });
  }
  g.restore();
  // the launch: splash up at your feet (drawn over the fading map footage)
  if (tau < 1.0) {
    const c0 = X.keys(tau, CAM), f = X.at(c0, FEET.x, FEET.y), b = X.at(c0, BODY.x, BODY.y), dt = tau, kk = K.land(dt, K.Presets.Splat, 1);
    M.inkSplat(g, f.x, f.y, 150 * c0.z, C.ally, { seed: 4, grow: kk.s, squash: 0.35, alpha: 1 - u01(dt, 0.6, 1.0), drops: 6 });
    M.inkSplat(g, b.x, b.y - 30, 150 * c0.z * (0.7 + 0.5 * u01(dt, 0, 0.5)), C.ally, { seed: 9, grow: 1, alpha: 1 - u01(dt, 0.45, 0.85), drops: 9 });
    M.burst(g, t, L, b.x, b.y, { color: C.ally, n: 24, speed: 900, size: 16, seed: 7, life: 0.7, spread: 1.2, dir: -Math.PI / 2, gravity: 900 });
    M.ring(g, f.x, f.y, 30 + 230 * ease.outCubic(u01(dt, 0, 0.5)), { lw: 7, color: "#ffd27a", alpha: 0.85 * (1 - u01(dt, 0, 0.5)) });
  }
  // the jumper (full alpha from the launch): squid in the air, kid form from 82 % of the flight
  g.save(); g.globalAlpha *= 1 - u01(t, C0 - 0.05, C0 + 0.3);
  const j = X.keys(tau, JUMPER);
  if (tau > 0.02 && tau < FLY * 0.82) {
    const pts = []; for (let k = 12; k >= 1; k--) { const q = X.keys(Math.max(0, tau - k * 0.035), JUMPER); pts.push(q); }
    X.trail(g, pts, C.ally, { size: 8 * j.s });
    const p = X.keys(Math.max(0, tau - 0.03), JUMPER), ang = Math.atan2(j.y - p.y, j.x - p.x);
    X.squid(g, j.x, j.y, j.s * 1.1, C.ally, ang);
  } else if (tau >= FLY * 0.82) {
    const drop = clamp((T.land - t) / (FLY * 0.18), 0, 1), bob = t > T.land ? 4 * Math.sin((t - T.land) * 3) * Math.exp(-(t - T.land) * 2) : 0;
    X.kidBack(g, j.x, j.y - 58 * 0.75 - drop * 60 + bob, 0.75, C.ally);
  }
  g.restore();
}

// ---------------------------------------------------------------- 3: the enemy's view of the marker + landing
const SPOT2 = { x: 1290, y: 770 }, MATE = { x: 1500, y: 738 };
const JUMPER2 = [[1.55, { x: 860, y: -110, s: 1.15 }], [1.95, { x: 1130, y: 300, s: 1.0 }], [2.5, { x: 1300, y: 770, s: 0.85 }]];
function enemyView(g, t) {
  if (t < C0 - 0.3 || t > D0 + 0.3) return;
  const a = u01(t, C0 - 0.3, C0) * (1 - u01(t, D0 - 0.05, D0 + 0.3)); if (a <= 0) return;
  const sh = M.shakeOffset(t, [{ t0: T.land2, amp: 8, dur: 0.3 }]);
  g.save(); g.globalAlpha *= a; g.translate(sh.x, sh.y);
  X.view(g, M.img("enemy"), { z: 1.04, ox: -38, oy: -30, t, sway: 10 });
  const tau = t - T.marker;
  // theRealSanti (the jump target) a few studs from the spot
  X.kidBack(g, MATE.x, MATE.y - 58 * 0.7, 0.7, C.ally, { lean: 0.05 * Math.sin(t * 1.3) });
  X.nameTag(g, "theRealSanti", MATE.x, MATE.y - 210 * 0.7 - 22, C.ally);
  X.marker(g, t, SPOT2.x, SPOT2.y, 1.0, T.marker, T.land2);
  if (t >= T.land2) {
    const dt = t - T.land2, k = K.land(dt, K.Presets.Splat, 1);
    M.inkSplat(g, SPOT2.x, SPOT2.y, 170, C.ally, { seed: 15, grow: k.s, squash: 0.3, drops: 0 });
    M.ring(g, SPOT2.x, SPOT2.y, 40 + 280 * ease.outCubic(u01(dt, 0, 0.6)), { lw: 8, color: "#ffd27a", alpha: 0.8 * (1 - u01(dt, 0, 0.6)) });
    M.burst(g, t, T.land2, SPOT2.x, SPOT2.y - 10, { color: C.ally, n: 18, speed: 760, size: 15, seed: 23, life: 0.75, spread: Math.PI * 1.2 });
  }
  if (tau >= 1.55 && tau < 2.5 * 0.94) {
    const j = X.keys(tau, JUMPER2), pts = [];
    for (let k = 10; k >= 1; k--) pts.push(X.keys(Math.max(1.55, tau - k * 0.035), JUMPER2));
    X.trail(g, pts, C.ally, { size: 9 * j.s });
    const p = X.keys(tau - 0.03, JUMPER2); X.squid(g, j.x, j.y, j.s, C.ally, Math.atan2(j.y - p.y, j.x - p.x));
  } else if (tau >= 2.5 * 0.94) {
    const drop = clamp((T.land2 - t) / 0.15, 0, 1);
    X.kidBack(g, SPOT2.x, SPOT2.y - 58 * 0.8 - drop * 70, 0.8, C.ally);
    X.nameTag(g, "You", SPOT2.x, SPOT2.y - 210 * 0.8 - 22 - drop * 70, C.ally, u01(t, T.land2 + 0.1, T.land2 + 0.4));
  }
  g.restore();
}

// ---------------------------------------------------------------- 4: respawn at base
const SPAWN_AT = { x: 898, y: 958 };
const CUR = [[D0 + 0.2, { x: 760, y: 1150 }], [D0 + 0.95, { x: SPAWN_AT.x, y: SPAWN_AT.y }], [D0 + 1.8, { x: SPAWN_AT.x, y: SPAWN_AT.y }], [D0 + 2.6, { x: 1000, y: 1180 }]];
function respawn(g, t) {
  if (t < D0 - 0.3 || t > E0 + 0.05) return;
  const a = u01(t, D0 - 0.3, D0); if (a <= 0) return;
  g.save(); g.globalAlpha *= a;
  const covered = t >= DEATH.coveredAt;
  if (!covered) X.view(g, M.img("death"), { z: 1.03, ox: -29, oy: -16, t, sway: 6, dark: 0.12 });
  else {
    X.view(g, M.img("spawn"), { z: 1.0, t: t * 0.5, sway: 4 });
    // the ink puddle you burst out of (covers you until Respawn)
    const dt = t - T.respawn;
    if (dt < 0) M.inkSplat(g, 800, 905, 205, C.ally, { seed: 33, grow: 1, drops: 0 });
    else {
      const k = 1 - ease.outCubic(u01(dt, 0, 0.35));
      M.inkSplat(g, 800, 905 - 60 * (1 - k), 205 * k, C.ally, { seed: 33, grow: 1, alpha: k, drops: 0 });
      M.inkSplat(g, 800, 1040, 170, C.ally, { seed: 34, grow: K.land(dt, K.Presets.Splat, 1).s, squash: 0.3, alpha: 1 - u01(dt, 1.0, 1.6), drops: 0 });
      M.burst(g, t, T.respawn, 800, 900, { color: C.ally, n: 22, speed: 820, size: 15, seed: 35, life: 0.75, spread: 1.6, gravity: 1500 });
      M.burst(g, t, T.respawn, 800, 860, { color: "rgba(255,255,255,0.9)", n: 10, speed: 260, size: 9, seed: 36, life: 0.7, kind: "bubble", gravity: -300 });
      M.ring(g, 800, 1000, 60 + 260 * ease.outCubic(u01(dt, 0, 0.5)), { lw: 7, color: "#fff3c4", alpha: 0.75 * (1 - u01(dt, 0, 0.5)) });
    }
  }
  DS.drawDeath(g, DEATH, t);
  if (t < D0 + 2.7) { const c = X.keys(t, CUR); X.cursor(g, c.x, c.y, Math.abs(t - T.press) < 0.12); X.clickRing(g, t, T.press, SPAWN_AT.x, SPAWN_AT.y); }
  g.restore();
}

// ---------------------------------------------------------------- overlay
function titlePanel(g, t, title, sub, t0, alpha) { // S.header's title panel (copied so it can move under the map title)
  const u = ease.outCubic(clamp((t - t0) / 0.35, 0, 1)) * alpha; if (u <= 0) return;
  g.save(); g.globalAlpha *= u;
  g.font = `48px ${M.FONT}`; const tw = g.measureText(title).width; g.font = `800 26px ${M.BODY}`; const sw = g.measureText(sub).width;
  const w = Math.max(tw, sw) + 56, h = 112, y = 86 - (1 - ease.outCubic(clamp((t - t0) / 0.35, 0, 1))) * 24;
  M.panel(g, 28, y, w, h, { r: 24, fill: "rgba(12,14,30,0.84)", line: "rgba(255,255,255,0.16)", lw: 2 });
  M.text(g, title, 54, y + 38, { size: 48, align: "left" });
  M.text(g, sub, 55, y + 84, { size: 26, align: "left", font: M.BODY, weight: 800, color: "rgba(210,220,236,0.92)" });
  g.restore();
}
function header(g, t) {
  const i = S.seg(t, SEG); if (i < 0) return;
  const h = HEAD[i], t0 = SEG[i].a;
  // the map scenes start low (under the map's title); the flight drops back to the usual spot
  const dy = h.dy && !(i === 1 && t > L + 0.2) ? h.dy : 0;
  g.save(); g.translate(0, dy); S.header(g, t, { badge: h.badge }); titlePanel(g, t, h.title, h.sub, i === 1 && t > L + 0.2 ? L + 0.2 : t0, 1); g.restore();
  S.header(g, t, { chapters: CH, at: i });
}

// ---------------------------------------------------------------- sounds
const CUES = [
  { t: T.open1, name: "MapOpen", gain: 0.6, sub: "Tap M: the Super Jump map swings up" },
  { t: T.close1, name: "MapClose", gain: 0.6, sub: "Click X: the map closes, no jump" },
  { t: T.open2, name: "MapOpen", gain: 0.6, sub: "Hold M: the map peeks open" },
  { t: T.close2, name: "MapClose", gain: 0.6, sub: "Let go of M: it closes again" },
  { t: T.open3, name: "MapOpen", gain: 0.6, sub: "Tap M again to pick a teammate" },
  { t: T.hov1, name: "MapHover", gain: 0.55, sub: "Cursor snaps to cosmicfox's marker" },
  { t: T.hov2, name: "MapHover", gain: 0.55, sub: "...to theRealSanti's marker" },
  { t: T.hov3, name: "MapHover", gain: 0.55, sub: "...to wild_spark's (in combat: red arc)" },
  { t: T.hov4, name: "MapHover", gain: 0.55, sub: "...back to theRealSanti" },
  { t: T.lock, name: "MapLock", gain: 0.65, sub: "Click: theRealSanti picked as the target" },
  { t: T.charge, name: "SuperJumpCharge", gain: 0.75, sub: "The well floods with ink (the 0.75 s charge)" },
  { t: T.launch, name: "SuperJump", gain: 0.8, sub: "Launch: up into the sky" },
  { t: T.fly, name: "SuperJumpFly", gain: 0.5, len: FLY - 0.4, sub: "Flight loop, held until the landing" },
  { t: T.land, name: "SuperJumpLand", gain: 0.7, sub: "Splashdown next to theRealSanti" },
  { t: T.marker, name: "SuperJumpMarker", gain: 0.7, sub: "Enemy view: the marker pops up where you'll land" },
  { t: T.land2, name: "SuperJumpLand", gain: 0.7, sub: "...and everyone near hears the splashdown" },
  { t: T.wipe, name: "UiSplatIn", gain: 0.6, sub: "SPAWN pressed: the ink wipe covers the screen" },
  { t: T.clear, name: "UiSplatClear", gain: 0.6, sub: "The wipe clears onto your base" },
  { t: T.respawn, name: "Respawn", gain: 0.7, sub: "You burst out of an ink puddle at base" },
  { t: T.lime, name: "UiSplatIn", gain: 0.6, sub: "Match found: the lime wipe covers the lobby" },
  { t: T.tpOut, name: "TeleportOut", gain: 0.75, sub: "TELEPORTING screen: off to the match server" },
  { t: T.tpIn, name: "TeleportIn", gain: 0.75, sub: "Arrived: the dots pop into the logo" },
];

M.scene("sfx_superjump", +DUR.toFixed(2), (t, g) => {
  if (t < E0 - 0.3) FOOT.draw(g);
  flight(g, t);
  enemyView(g, t);
  respawn(g, t);
  if (t >= E0 - 0.3) { g.save(); g.globalAlpha = u01(t, E0 - 0.3, E0); FOOT.draw(g); g.restore(); }   // the trip over the respawn
  if (t > DUR - 0.5) { g.fillStyle = `rgba(0,0,0,${u01(t, DUR - 0.5, DUR)})`; g.fillRect(0, 0, W, H); }
  header(g, t);
  S.feed(g, t, CUES);
  M.titleCard(g, t, { cat: "SFX", title: "Super Jump and teleports", sub: "Map, jump, landing marker, respawn, server trip" });
}, { cues: CUES, prepare: FOOT.prepare });
window.__T = T;
