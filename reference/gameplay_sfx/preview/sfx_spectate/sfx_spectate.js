// sfx_spectate.js — gameplay SFX plan video: splatted -> the death cam (follows the killer under a muffled bed),
// the 3-2-1 respawn ticks, RESPAWN NOW, the killer splatted (the cam switches to an orbit), a teammate going down,
// SPAWN (the cam rushes back under the ink wipe) and the respawn; then a splat with no killer (orbit at once, the
// automatic respawn), and the admin `spectate <player>` power (on, switch player, off) from the lobby.
// The death screen is the LIVE DeathScreenFinal renderer (dsport.js, a copy of reference/deathscreen_final/preview/src/ds.js);
// the world views are in-game stills (the killer = bg_arena1 with the tank in the enemy's ink). Pure function of t.
import * as M from "../mk.js";
import * as S from "../sfx.js";
import * as DS from "./dsport.js";
import * as X from "./shared.js";
const K = M.K, C = M.C, W = M.W, H = M.H;
const { u01, clamp, lerp, ease } = M;

await DS.load();
M.boot({
  art: {
    alive: "ds_art/bg_alive.jpg", death: "ds_art/bg_death.jpg", spawn: "ds_art/bg_spawn.jpg", killer: "bg_killer.jpg",
    a1: "../art/bg_arena1.jpg", a2: "../art/bg_arena2.jpg", lobby: "bg_lobby_live.jpg",
  },
  onReady: () => DS.ready(),
});

// ---------------------------------------------------------------- timeline
const S1 = 2.4;                       // 1 SPLATTED: alive, the killer splats a teammate, then you
const T_ALLY1 = 3.8, T0 = 6.2;
// 2-3: the death (live numbers: ready 5 s after the splat, auto spawn at 10 s, the wipe 1.2 s to cover)
const D1 = DS.makeDeath({ t0: T0, press: T0 + 8.2, ink: DS.INK.Cobalt, playerInk: DS.INK.Tangerine, killer: { ...DS.KILLER.cosmic }, bg: { before: "-", death: "-", after: "-" }, hover: [[T0 + 7.85, T0 + 8.5]] });
const U = (u) => T0 + u;
const T = {
  self: T0, specIn: U(0.7), loop: U(1.15), tick: U(2.0), ready: U(5.0), killerHit: U(5.45), switch: U(5.85), ally2: U(6.85),
  press: U(8.2), wipe: D1.wipeAt, out: D1.wipeAt + 0.45, clear: D1.releaseAt, respawn: D1.releaseAt + 0.48,
};
// 4 NO KILLER: splatted by the sea; the orbit at once; nobody presses: the wipe starts 1.4 s before the auto spawn.
// Video time skips 2.4 s of waiting after RESPAWN NOW ("2.4 s later" chip).
const S3 = T.respawn + 1.15, T0b = S3 + 0.8, SKIP_AT = 5.8, SKIP = 2.4;
const D2 = DS.makeDeath({ t0: T0b, ink: DS.INK.Cobalt, playerInk: DS.INK.Tangerine, killer: null, bg: { before: "-", death: "-", after: "-" } });
const dT = (t) => (t - T0b < SKIP_AT ? t : t + SKIP);          // video time -> death-2 time
const vT = (d) => (d - T0b < SKIP_AT ? d : d - SKIP);          // death-2 time -> video time
const T2 = {
  self: T0b, specIn: T0b + 0.7, loop: T0b + 1.15, tick: T0b + 2.0, ready: T0b + 5.0,
  wipe: vT(D2.wipeAt), out: vT(D2.wipeAt + 0.45), clear: vT(D2.releaseAt), respawn: vT(D2.releaseAt + 0.48),
};
// 5 ADMIN: the `\` bar in the lobby
const S4 = T2.respawn + 1.15;
const A = {
  open1: S4 + 0.9, type1: S4 + 1.1, space1: S4 + 1.7, name1: S4 + 1.95, on: S4 + 2.6,
  open2: S4 + 6.0, type2: S4 + 6.2, space2: S4 + 6.8, name2: S4 + 7.05, sw: S4 + 7.7,
  open3: S4 + 11.1, type3: S4 + 11.3, off: S4 + 12.2,
};
const DUR = A.off + 2.3;

const CH = ["SPLATTED", "DEATH CAM", "RESPAWN", "NO KILLER", "ADMIN"];
const SEG = [{ a: S1, b: T.specIn }, { a: T.specIn, b: T.press }, { a: T.press, b: S3 }, { a: S3, b: S4 }, { a: S4, b: DUR + 1 }];
const HEAD = [
  { badge: "1 · SPLATTED", title: "Splatted", sub: "cosmicfox splats a teammate, then you" },
  { badge: "2 · DEATH CAM", title: "Death cam on the killer", sub: "Muffled bed · 3-2-1 · killer lost: orbit" },
  { badge: "3 · RESPAWN", title: "SPAWN: rush back", sub: "Wipe in, cam rushes home, wipe out" },
  { badge: "4 · NO KILLER", title: "Splatted by the sea", sub: "Orbit at once · no press: auto respawn" },
  { badge: "5 · ADMIN", title: "Admin spectate", sub: "\\ spectate <player>: on, switch, off" },
];

// ---------------------------------------------------------------- views
const MUFFLE = { dark: 0.22, blur: 1.6, sat: 0.72 };
// an ink shot with a pale rim so blue ink reads over the blue floor
function shotV(g, ax, ay, bx, by, u, color, rim, width) {
  M.shot(g, ax, ay, bx, by, u, rim, { width: width + 8, alpha: 0.7 });
  M.shot(g, ax, ay, bx, by, u, color, { width });
}
const KILLER_CAM = { z: 1.4, ox: -742, oy: -432 };           // bg_killer: the killer at screen x 266-574 (left of the card)
const kAt = (x, y) => X.at(KILLER_CAM, x, y);
function killerView(g, t, { muffled = true, cam = KILLER_CAM } = {}) {
  X.view(g, M.img("killer"), { ...cam, t, sway: 8, ...(muffled ? MUFFLE : {}) });
}
function orbitView(g, t, key, t0, { muffled = true, rush = null } = {}) {   // top-anchored (no body in frame), panning
  const z0 = 1.55, ox = -260 - 150 * (t - t0);                           // ~9°/s orbit
  let cam = { z: z0, ox: clamp(ox, W - W * z0, 0), oy: 0 };
  if (rush) { const k = ease.inCubic(u01(t, rush, rush + 0.7)); cam = { z: z0 * (1 + 0.8 * k), ox: lerp(cam.ox, cam.ox - 700 * k, 1), oy: -380 * k }; }
  X.view(g, M.img(key), { ...cam, t, sway: 6, ...(muffled ? MUFFLE : {}), blur: (muffled ? MUFFLE.blur : 0) + (rush ? 9 * u01(t, rush, rush + 0.5) : 0) });
  return cam;
}
// a whip pan between two views: p 0..1, dir 1 = the new view comes in from the right
function whip(g, p, drawA, drawB, dir = 1) {
  const e = ease.inOutSine(clamp(p, 0, 1)), bl = 14 * Math.sin(Math.PI * e);
  if (e < 1) { g.save(); g.translate(-e * W * 0.55 * dir, 0); g.globalAlpha *= 1 - e; if (bl > 1) g.filter = `blur(${bl}px)`; drawA(); g.restore(); }
  if (e > 0) { g.save(); g.translate((1 - e) * W * 0.55 * dir, 0); g.globalAlpha *= Math.min(1, e * 1.6); if (bl > 1) g.filter = `blur(${bl}px)`; drawB(); g.restore(); }
}

// ---------------------------------------------------------------- 1: alive
const MATE1 = { x: 985, y: 640, s: 0.55 }, KILL = { x: 1340, y: 610, s: 0.6 };
const SHOTS_MATE = [3.3, 3.42, 3.54, 3.66], SHOTS_YOU = [5.35, 5.5, 5.65, 5.8, 5.95, 6.1];
function alive(g, t) {
  X.view(g, M.img("alive"), { z: 1.02, ox: -19, oy: -11, t, sway: 8 });
  // rainBanana16 (teammate) ahead, cosmicfox (the killer) on the right
  if (t < T_ALLY1 + 0.02) { X.kidBack(g, MATE1.x, MATE1.y - 58 * MATE1.s, MATE1.s, C.ally, { lean: 0.04 * Math.sin(t * 2) }); X.nameTag(g, "rainBanana16", MATE1.x, MATE1.y - 210 * MATE1.s - 18, C.ally); }
  X.gooBurst(g, t, T_ALLY1, MATE1.x, MATE1.y - 60 * MATE1.s, MATE1.s, C.enemy, 41);
  const kx = KILL.x + 30 * Math.sin(t * 0.9);
  X.kidFront(g, kx, KILL.y - 58 * KILL.s, KILL.s, C.enemy, C.enemyDeep);
  X.nameTag(g, "cosmicfox", kx, KILL.y - 210 * KILL.s - 18, "#8fb0ff");
  const gun = { x: kx + 52 * KILL.s, y: KILL.y - 58 * KILL.s - 32 * KILL.s };
  for (const s of SHOTS_MATE) shotV(g, gun.x, gun.y, MATE1.x + 6, MATE1.y - 80 * MATE1.s, (t - s) / 0.12, C.enemy, "#cfe0ff", 10);
  for (const s of SHOTS_YOU) {
    const hx = 830 + ((s * 37) % 40) - 20, hy = 800;
    shotV(g, gun.x, gun.y, hx, hy, (t - s) / 0.13, C.enemy, "#cfe0ff", 16);
    const dt = t - s - 0.13; if (dt >= 0 && dt < 0.35) M.inkSplat(g, hx, hy, 34, C.enemy, { seed: 70 + Math.round(s * 10), grow: K.land(dt, K.Presets.Splat, 1).s, alpha: 1 - dt / 0.35, drops: 4 });
  }
  let glow = 0; for (const s of SHOTS_YOU) glow += M.pulse(t, s + 0.12, 0.3);
  M.edgeGlow(g, C.enemy, 0.45 * Math.min(1.4, glow));
}

// ---------------------------------------------------------------- 2-3: the death cam
const LABEL = { x: 960, y: 172 };
function deathOne(g, t) {
  const u = t - T0;
  // the view: the splat spot (hold 0.7 s), the swing to the killer, the follow, the killer splatted, the orbit
  const covered = t >= D1.coveredAt;
  if (covered) spawnView(g, t, T.respawn);
  else if (t < T.specIn) X.view(g, M.img("death"), { z: 1.03, ox: -29, oy: -16, t, sway: 6, ...MUFFLE, dark: 0.15 });
  else if (t < T.specIn + 0.75) whip(g, (t - T.specIn) / 0.75, () => X.view(g, M.img("death"), { z: 1.03, ox: -29, oy: -16, t, ...MUFFLE }), () => killerView(g, t));
  else if (t < T.switch) { killerView(g, t); killerAction(g, t); }
  else if (t < T.switch + 0.8) whip(g, (t - T.switch) / 0.8, () => { killerView(g, t); killerAction(g, t); }, () => { orbitView(g, t, "a2", T.switch); allyFar(g, t); }, -1);
  else { const cam = orbitView(g, t, "a2", T.switch, { rush: T.out }); allyFar(g, t, cam); }
  DS.drawDeath(g, D1, t);
  // whom the camera is watching (plan label)
  const la = u01(t, T.specIn + 0.5, T.specIn + 0.8) * (1 - u01(t, T.wipe, T.wipe + 0.3));
  if (t < T.switch + 0.3) X.specLabel(g, LABEL.x, LABEL.y, "SPECTATING", "cosmicfox", { alpha: la * (1 - u01(t, T.switch, T.switch + 0.25)) });
  else X.specLabel(g, LABEL.x, LABEL.y, "KILLER SPLATTED · ORBIT", "", { alpha: la * u01(t, T.switch + 0.3, T.switch + 0.55), color: "#ffd27a" });
  // SPAWN: the cursor
  const cur = X.keys(t, [[T.press - 0.85, { x: 700, y: 1160 }], [T.press - 0.35, { x: 898, y: 958 }], [T.press + 0.4, { x: 898, y: 958 }], [T.press + 1.1, { x: 1020, y: 1180 }]]);
  if (t > T.press - 0.85 && t < T.press + 1.1) { X.cursor(g, cur.x, cur.y, Math.abs(t - T.press) < 0.12); X.clickRing(g, t, T.press, 898, 958); }
}
const GUN_K = { x: 945, y: 690 };
const KSHOTS = [2.3, 2.42, 2.54, 3.6, 3.72, 3.84, 3.96, 4.7, 4.82];
function killerAction(g, t) {
  const gp = kAt(GUN_K.x, GUN_K.y);
  for (const s of KSHOTS) M.shot(g, gp.x, gp.y, 1040 + 60 * Math.sin(s * 7), 330 + 30 * Math.cos(s * 5), (t - U(s)) / 0.22, C.enemy, { width: 8, alpha: 0.85 });
  // the killer splatted by your teammate (shots from the right)
  for (const s of [5.1, 5.22, 5.34]) M.shot(g, 1930, 520, 430, 700, (t - U(s)) / 0.12, C.ally, { width: 13 });
  const body = kAt(820, 800);
  if (t >= T.killerHit) {
    const dt = t - T.killerHit;
    M.inkSplat(g, body.x, body.y - 40, 260 * (0.8 + 0.4 * u01(dt, 0, 0.3)), C.ally, { seed: 51, grow: K.land(dt, K.Presets.Splat, 1).s, drops: 10 });
    M.burst(g, t, T.killerHit, body.x, body.y - 60, { color: C.ally, n: 26, speed: 900, size: 20, seed: 52, life: 0.8 });
  }
}
// wild_spark goes down in the distance while you orbit (AllySplatted)
const ALLY2 = { x: 1310, y: 492 };                                      // bg_arena2 image px (mid floor, right)
function allyFar(g, t, cam) {
  cam = cam || { z: 1.55, ox: clamp(-260 - 150 * (t - T.switch), W - W * 1.55, 0), oy: 0 };
  const p = X.at(cam, ALLY2.x, ALLY2.y), s = 0.62;
  if (t < T.ally2 + 0.02) { X.kidBack(g, p.x, p.y - 58 * s, s, C.ally, { lean: 0.05 * Math.sin(t * 3) }); X.nameTag(g, "wild_spark", p.x, p.y - 210 * s - 18, C.ally); }
  for (const s0 of [-0.36, -0.24, -0.12]) M.shot(g, p.x - 420, p.y - 260, p.x, p.y - 70, (t - (T.ally2 + s0)) / 0.12, C.enemy, { width: 9 });
  X.gooBurst(g, t, T.ally2, p.x, p.y - 60 * s, s, C.enemy, 61);
  if (t > T.ally2) X.nameTag(g, "wild_spark", p.x, p.y - 210 * s - 18 - 40 * u01(t, T.ally2, T.ally2 + 1), C.ally, 1 - u01(t, T.ally2 + 0.6, T.ally2 + 1.2));
}
// back at base: bg_spawn, the ink puddle you burst out of on Respawn
function spawnView(g, t, tR) {
  X.view(g, M.img("spawn"), { z: 1.0, t: t * 0.5, sway: 4 });
  const dt = t - tR;
  if (dt < 0) M.inkSplat(g, 800, 905, 205, C.ally, { seed: 33, grow: 1, drops: 0 });
  else {
    const k = 1 - ease.outCubic(u01(dt, 0, 0.35));
    M.inkSplat(g, 800, 905 - 60 * (1 - k), 205 * k, C.ally, { seed: 33, grow: 1, alpha: k, drops: 0 });
    M.inkSplat(g, 800, 1040, 170, C.ally, { seed: 34, grow: K.land(dt, K.Presets.Splat, 1).s, squash: 0.3, alpha: 1 - u01(dt, 1.0, 1.6), drops: 0 });
    M.burst(g, t, tR, 800, 900, { color: C.ally, n: 22, speed: 820, size: 15, seed: 35, life: 0.75, spread: 1.6, gravity: 1500 });
    M.burst(g, t, tR, 800, 860, { color: "rgba(255,255,255,0.9)", n: 10, speed: 260, size: 9, seed: 36, life: 0.7, kind: "bubble", gravity: -300 });
    M.ring(g, 800, 1000, 60 + 260 * ease.outCubic(u01(dt, 0, 0.5)), { lw: 7, color: "#fff3c4", alpha: 0.75 * (1 - u01(dt, 0, 0.5)) });
  }
}

// ---------------------------------------------------------------- 4: no killer (the sea)
function deathTwo(g, t) {
  const d = dT(t);                                                       // the death's own clock
  if (t < T0b) {                                                          // you slip off the edge: the view drops
    const k = ease.inCubic(u01(t, S3, T0b));
    X.view(g, M.img("alive"), { z: 1.02 + 0.25 * k, ox: -19 - 240 * k, oy: -11 - 520 * k, t, sway: 8 });
    g.save(); const lg = g.createLinearGradient(0, H * (1 - 0.8 * k), 0, H); lg.addColorStop(0, "rgba(40,90,200,0)"); lg.addColorStop(1, `rgba(30,70,170,${0.9 * k})`); g.fillStyle = lg; g.fillRect(0, 0, W, H); g.restore();
    return;
  }
  const covered = d >= D2.coveredAt;
  if (covered) spawnView(g, t, T2.respawn);
  else if (t < T2.specIn) X.view(g, M.img("death"), { z: 1.03, ox: -29, oy: -16, t, ...MUFFLE });
  else if (t < T2.specIn + 0.75) whip(g, (t - T2.specIn) / 0.75, () => X.view(g, M.img("death"), { z: 1.03, ox: -29, oy: -16, t, ...MUFFLE }), () => orbitView(g, t, "a1", T2.specIn));
  else orbitView(g, t, "a1", T2.specIn, { rush: T2.out });
  DS.drawDeath(g, D2, d);
  const la = u01(t, T2.specIn + 0.5, T2.specIn + 0.8) * (1 - u01(t, T2.wipe, T2.wipe + 0.3));
  X.specLabel(g, LABEL.x, LABEL.y, "NO KILLER · ORBIT", "", { alpha: la, color: "#ffd27a" });
  // the time skip chip
  const sk = T0b + SKIP_AT, sa = u01(t, sk - 0.05, sk + 0.1) * (1 - u01(t, sk + 1.3, sk + 1.6));
  if (sa > 0) { g.save(); g.globalAlpha *= sa; M.panel(g, 1480, 250, 380, 58, { r: 29, fill: "rgba(10,12,28,0.85)", line: "rgba(255,255,255,0.3)", lw: 2 });
    M.text(g, "▶▶  2.4 s later", 1670, 280, { size: 28 }); g.restore(); }
}

// ---------------------------------------------------------------- 5: admin spectate from the lobby
const COMMANDS = ["spectate", "speed", "splat", "shutdown", "skip", "stats", "setlevel", "startround"];
const PLAYERS = ["cosmicfox", "wild_spark", "theRealSanti", "rainBanana16"];
function bar(g, t, t0, cmd, name, tEnter) { // open at t0, type the command (16 chars/s), Space, the player, Enter
  if (t < t0 || t > tEnter + 0.15) return;
  const tc = t0 + 0.2, ts = tc + cmd.length / 16 + 0.1, tn = ts + 0.25;
  const a = u01(t, t0, t0 + 0.1) * (1 - u01(t, tEnter + 0.02, tEnter + 0.15));
  let typed = X.typing(t, tc, cmd), list = [], sel = 0, hint = "";
  if (typed.length) list = COMMANDS.filter((c) => c.startsWith(typed)).slice(0, 5);
  if (t >= ts) {
    typed = cmd + " ";
    if (name) { const n = X.typing(t, tn, name.slice(0, 4), 10); typed += n; list = PLAYERS.filter((p) => p.startsWith(n)); hint = n.length ? "" : "‹player›"; }
    else { list = []; hint = "‹player› (none = off)"; }
  }
  X.commandBar(g, { top: 196, typed, hint, list, sel, alpha: a, caret: Math.floor(t * 3) % 2 === 0 });
  // keycaps under the bar
  const kx = W / 2 + 330;
  X.key(g, "\\", kx, 214, { press: X.pressAt(t, t0), alpha: a * (1 - u01(t, t0 + 0.6, t0 + 0.8)) });
  X.key(g, "Space", kx, 214, { press: X.pressAt(t, ts - 0.05), alpha: a * u01(t, ts - 0.15, ts - 0.05) * (1 - u01(t, ts + 0.35, ts + 0.5)) });
  X.key(g, "Enter", kx, 214, { press: X.pressAt(t, tEnter - 0.1), alpha: a * u01(t, tEnter - 0.35, tEnter - 0.2) });
}
function result(g, t, t0, text) { const a = u01(t, t0, t0 + 0.12) * (1 - u01(t, t0 + 2.0, t0 + 2.4)); if (a > 0) X.commandBar(g, { top: 196, alpha: 0, result: { ok: true, text }, resultA: a }); }
const ADMIN_K = { z: 1.0, ox: 0, oy: 0 };
function admin(g, t) {
  if (t < A.on || t >= A.off) X.view(g, M.img("lobby"), { z: 1.0, t: t * 0.4, sway: 5 });
  else if (t < A.sw) {
    X.view(g, M.img("killer"), { ...ADMIN_K, t, sway: 7 });
    for (const s of [1.0, 1.12, 1.24, 2.4, 2.52, 2.64]) shotV(g, GUN_K.x, GUN_K.y, 1380 + 60 * Math.sin(s * 9), 360, (t - (A.on + s)) / 0.25, C.enemy, "#cfe0ff", 11);
  } else X.view(g, M.img("a2"), { z: 1.0, t, sway: 7 });
  // the camera cut flash
  for (const c of [A.on, A.sw, A.off]) { const f = 1 - u01(t, c, c + 0.25); if (t >= c && f > 0) { g.fillStyle = `rgba(255,255,255,${0.35 * f})`; g.fillRect(0, 0, W, H); } }
  bar(g, t, A.open1, "spectate", "cosmicfox", A.on);
  bar(g, t, A.open2, "spectate", "wild_spark", A.sw);
  bar(g, t, A.open3, "spectate", null, A.off);
  result(g, t, A.on, "Spectating cosmicfox");
  result(g, t, A.sw, "Spectating wild_spark");
  result(g, t, A.off, "Spectate off: your own camera");
  const la1 = u01(t, A.on + 0.2, A.on + 0.45) * (1 - u01(t, A.sw - 0.05, A.sw));
  const la2 = u01(t, A.sw + 0.2, A.sw + 0.45) * (1 - u01(t, A.off - 0.05, A.off));
  X.specLabel(g, 860, 630, "ADMIN · SPECTATING", "cosmicfox", { alpha: la1, color: C.gold });
  X.specLabel(g, 820, 630, "ADMIN · SPECTATING", "wild_spark", { alpha: la2, color: C.gold });
}

// ---------------------------------------------------------------- overlay
function header(g, t) {
  const i = S.seg(t, SEG); if (i < 0) return;
  const h = HEAD[i];
  S.header(g, t, { badge: h.badge, title: h.title, sub: h.sub, chapters: CH, at: i, t0: SEG[i].a });
}

// ---------------------------------------------------------------- sounds
const CUES = [
  { t: T_ALLY1, name: "AllySplatted", gain: 0.6, sub: "rainBanana16 (your teammate) is splatted" },
  { t: T.self, name: "SplattedSelf", gain: 0.8, sub: "You are splatted: the killer's ink hits the screen" },
  { t: T.specIn, name: "SpectateIn", gain: 0.7, sub: "Death cam swings off your spot to the killer" },
  { t: T.loop, name: "SpectateLoop", gain: 0.5, len: T.out - T.loop, sub: "Muffled bed held while you watch" },
  { t: T.tick, name: "RespawnTick", gain: 0.6, count: 3, every: 1.0, sub: "3-2-1 on the SPAWN button" },
  { t: T.ready, name: "RespawnReady", gain: 0.65, sub: "SPAWN lights up: RESPAWN NOW" },
  { t: T.switch, name: "SpectateSwitch", gain: 0.6, sub: "Killer splatted: the cam switches to an orbit" },
  { t: T.ally2, name: "AllySplatted", gain: 0.6, sub: "wild_spark goes down while you watch" },
  { t: T.wipe, name: "UiSplatIn", gain: 0.6, sub: "SPAWN pressed: the ink wipe covers the screen" },
  { t: T.out, name: "SpectateOut", gain: 0.7, sub: "The cam rushes back to your body under the wipe" },
  { t: T.clear, name: "UiSplatClear", gain: 0.6, sub: "The wipe clears onto your base" },
  { t: T.respawn, name: "Respawn", gain: 0.7, sub: "You burst out of an ink puddle at base" },
  { t: T2.self, name: "SplattedSelf", gain: 0.8, sub: "Splatted by the sea: no one to follow" },
  { t: T2.specIn, name: "SpectateIn", gain: 0.7, sub: "Death cam goes straight to an orbit" },
  { t: T2.loop, name: "SpectateLoop", gain: 0.5, len: T2.out - T2.loop, sub: "Muffled bed (2.4 s of waiting skipped)" },
  { t: T2.tick, name: "RespawnTick", gain: 0.6, count: 3, every: 1.0, sub: "3-2-1" },
  { t: T2.ready, name: "RespawnReady", gain: 0.65, sub: "RESPAWN NOW (nobody presses it)" },
  { t: T2.wipe, name: "UiSplatIn", gain: 0.6, sub: "Auto spawn: the wipe starts on its own" },
  { t: T2.out, name: "SpectateOut", gain: 0.7, sub: "The cam rushes back under the wipe" },
  { t: T2.clear, name: "UiSplatClear", gain: 0.6, sub: "The wipe clears" },
  { t: T2.respawn, name: "Respawn", gain: 0.7, sub: "Back at base" },
  { t: A.on, name: "AdminSpectateOn", gain: 0.65, sub: "Admin: \\ spectate cosmicfox (from the lobby)" },
  { t: A.sw, name: "SpectateSwitch", gain: 0.6, sub: "Admin switches player: spectate wild_spark" },
  { t: A.off, name: "AdminSpectateOff", gain: 0.65, sub: "spectate with no player: back to your camera" },
];

M.scene("sfx_spectate", +DUR.toFixed(2), (t, g) => {
  if (t < T0) alive(g, t);
  else if (t < S3) deathOne(g, t);
  else if (t < S4) deathTwo(g, t);
  else admin(g, t);
  // short dips between the parts
  for (const c of [S3, S4]) { const k = 1 - Math.abs(t - c) / 0.18; if (k > 0) { g.fillStyle = `rgba(0,0,0,${k})`; g.fillRect(0, 0, W, H); } }
  if (t > DUR - 0.5) { g.fillStyle = `rgba(0,0,0,${u01(t, DUR - 0.5, DUR)})`; g.fillRect(0, 0, W, H); }
  header(g, t);
  S.feed(g, t, CUES);
  M.titleCard(g, t, { cat: "SFX", title: "Spectating", sub: "Death cam, respawn ticks, killer lost, admin spectate" });
}, { cues: CUES });
window.__T = { T, T2, A, DUR };
