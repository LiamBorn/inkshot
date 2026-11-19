// fp_match — a 30 s first-person match montage in one take on Tidewater, with the peers' guns (weapons/index.js) and
// crosshairs (hud/index.js): run + slide-shoot with the AK, a burst at a bot on a crate, up the ramp onto the tower,
// two scoped sniper splats, a drop + shotgun slide, the RPG and the pistol, and a slide-jump run-out (no sprint and no
// grapple since the user's 2026-10-20 call).
// fp-engine-movement, 2026-10-20. Yaw: 180 = +Z (from Alpha toward Bravo).
import * as E from "../engine/engine.js";
const S = E.spline, G = E.seg;
const B = { title: 2.4, go: 2.5, slide: 4.0, burst: 6.05, grapple: 8.8, release: 9.75, sniper: 10.6, scope: 11.6, shotgun: 15.2, edge: 16.05, slide2: 16.95,
  rpg: 19.1, pistol: 21.2, ak: 23.2, wall: 24.45, wjump: 25.5, end: 30 };
const between = (t, a, b) => t >= a && t < b;
const taps = (t, list, d = 0.09) => list.some((x) => t >= x && t < x + d);
const ramp = (t, a, b, rin = 0.25, rout = 0.3) => Math.min(Math.max(0, (t - a) / rin), 1, Math.max(0, (b - t) / rout)); // 0→1→0 aim mix

const bots = [
  { team: "enemy", gun: "InkAK", at: E.path([[0, -6, -38, 0], [3, -2, -39, 0], [5.5, -8, -38, 0], [9, -4, -39, 0]]) },                             // 0: beside the tower ramp
  { team: "enemy", gun: "InkBurstRifle", at: E.path([[0, 36, -59, -20], [6, 33, -58, -20], [8, 38, -60, -20]], { y: 3.15 }) },                 // 1: on the crate
  { team: "enemy", gun: "InkSniper", at: E.path([[0, -8, 74, 0], [12, -4, 74, 0], [13.6, -10, 75, 0], [16, -6, 74, 0]]) },                      // 2: far, Bravo side
  { team: "enemy", gun: "InkPistol", at: E.path([[0, 16, 84, 0], [13.6, 16, 84, 0], [15, 12, 83, 0], [17, 18, 84, 0]]) },                        // 3: far right
  { team: "enemy", gun: "InkShotgun", at: E.path([[0, 0, 69, 0], [16.8, 0, 69, 0], [18.2, -3, 68, 0], [20, -1, 69, 0]]) },                         // 4: close, after the drop
  { team: "enemy", gun: "InkRPG", at: E.path([[0, -16, 92, 0], [19, -16, 92, 0], [21, -12, 93, 0], [24, -15, 92, 0]]) },                          // 5: RPG target
  { team: "enemy", gun: "InkAK", at: E.path([[0, 16, 80, 0], [21, 16, 80, 0], [22.4, 12, 79, 0], [24, 15, 80, 0]]) },                              // 6: pistol target (right, out of the RPG's line)
];
const gunAt = (t) => t < B.burst ? "InkAK" : t < B.sniper ? "InkBurstRifle" : t < B.shotgun ? "InkSniper" : t < B.rpg ? "InkShotgun" : t < B.pistol ? "InkRPG" : t < B.ak ? "InkPistol" : "InkAK";
const holster = (t) => [B.burst, B.sniper, B.shotgun, B.rpg, B.pistol, B.ak].some((x) => t >= x - 0.16 && t < x);

E.scene("fp_match", B.end, {
  spawn: { pos: [8, 0, -112], yaw: 180 },
  bots, respawn: 99,
  track: (t) => {
    const goto = t < B.go ? null : G(t, [[5.6, [8, -58]], [B.grapple, [12, -62]], [9.75, [8, -42]], [10.9, [9, -8]], [B.shotgun, [9, -6]], [18.2, [6, 58]],
      [B.ak, [4, 58]], [B.end, [-26, 80]]]);
    const yaw = S(t, [[0, 180], [B.go, 180], [B.grapple, 182], [9.4, 178], [B.release, 180], [B.ak, 180], [23.9, 228], [25.0, 236], [26.2, 232], [27.4, 214], [B.end, 206]]);
    const pitch = S(t, [[0, -3], [B.go, -3], [B.grapple - 0.2, 4], [B.grapple + 0.4, 8], [B.release, -4], [B.edge, -8], [B.slide2, -4], [B.end, -3]]);
    // who we aim at, and how much (0 = free look)
    let aimBot = null, aimMix = 0;
    const lock = (i, a, b, rin, rout) => { const m = ramp(t, a, b, rin, rout); if (m > aimMix) { aimMix = m; aimBot = i; } };
    lock(0, 3.7, 5.5); lock(1, 6.2, 8.2); lock(2, 11.4, 13.95, 0.4, 0.25); lock(3, 13.95, 15.35, 0.3, 0.3); lock(4, 16.7, 18.6); lock(5, 19.3, 20.6); lock(6, 21.3, 23.15);
    const fire = between(t, 4.1, 5.2) || between(t, 6.75, 6.8) || between(t, 7.15, 7.2) ||            // AK hose while sliding; Burst: two bursts
      between(t, 12.75, 13.55) || between(t, 14.25, 14.9) ||                                             // sniper: charge → release (scoped)
      taps(t, [17.7]) || taps(t, [19.95]) || taps(t, [21.75, 22.05, 22.35, 22.65, 22.95]);              // shotgun, RPG, pistol
    const ads = between(t, B.scope, 15.0) || between(t, 6.55, 7.6);
    const jump = E.press(t, B.edge) || E.press(t, 24.6);
    return { goto, gotoStop: 1, look: [yaw, pitch], aimBot, aimMix, gun: gunAt(t), holster: holster(t), fire, ads, jump,
      slide: E.press(t, B.slide) || E.press(t, B.slide2) || E.press(t, 24.05) || E.press(t, 25.9),
      reload: E.press(t, 9.0) };
  },
  keyExtra: (inp, s) => [[{ InkAK: "1", InkBurstRifle: "1", InkShotgun: "1", InkSniper: "1", InkRPG: "3", InkPistol: "2" }[s.gun] || "1", s.equipT < 0.4, 54]],
  moveFeed: { hold: 2.4, skip: ["jump", "release", "land"] },
  overlay: (g, t, s, X) => splatCounter(g, t, X),
  title: { cat: "MATCH", title: "A match in first person", sub: "the camera, the movement kit, every gun and its crosshair together", dur: B.title },
  captions: [
    { a: 2.6, b: 5.9, id: "M2", cat: "MATCH", title: "Run, slide, shoot", line: "the AK keeps firing through the slide · gun + crosshair tilt 20°, the world 4°" },
    { a: 6.0, b: 8.6, id: "W · X", cat: "MATCH", title: "Burst Rifle on the crate", line: "swap (lower 0.15 s, raise) · 3-round bursts · hit marker + splat" },
    { a: 8.7, b: 10.5, id: "RUN", cat: "MOVEMENT", title: "Up the ramp onto the tower", line: "run 24 studs/s (the only ground speed) · reload on the move" },
    { a: 10.6, b: 15.1, id: "C7 · X5", cat: "CROSSHAIR", title: "Sniper: scope, charge, splat", line: "full-screen scope (RMB) · the charge fills the posts · two long shots" },
    { a: 15.2, b: 19.0, id: "C5 · M2", cat: "MATCH", title: "Drop + shotgun slide", line: "off the tower (soft landing), slide in, one pump blast up close" },
    { a: 19.1, b: 22.9, id: "W", cat: "WEAPON", title: "RPG, then the pistol", line: "one rocket (2 s reload) · finish with pistol taps" },
    { a: 23.2, b: 27.5, id: "M2 · M3", cat: "MOVEMENT", title: "Slide-jump out", line: "back to the AK · slide, slide-jump, slide — speed kept between moves" },
    { a: 27.6, b: 29.9, id: "PLAN", cat: "NOW", title: "1st or 3rd person — your choice", line: "P / Settings → Camera view · every move is server-checked" },
  ],
});

// a splat counter (top centre): the engine's own bot splats
function splatCounter(g, t, X) {
  const n = X.events.filter((e) => e.type === "splat" && e.t <= t).length; if (t < B.title) return;
  const M = E.O.M; const last = X.events.filter((e) => e.type === "splat" && e.t <= t).pop(); const pop = last ? 1 + 0.25 * Math.max(0, 1 - (t - last.t) / 0.25) : 1;
  g.save(); g.translate(1160, 44); g.scale(pop, pop);
  M.panel(g, -110, -26, 220, 52, { r: 26, fill: "rgba(12,14,30,0.78)", line: "rgba(255,159,28,0.8)", lw: 3 });
  M.inkSplat(g, -74, 0, 16, "#ff9f1c", { seed: 7, drops: 4 });
  M.text(g, `${n} SPLATS`, 12, 2, { size: 28 }); g.restore();
}
