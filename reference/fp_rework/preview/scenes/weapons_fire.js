// weapons_fire — every gun firing its ink in first person: per-class recoil + muzzle goo + the shot's goo + impact
// splats, a reload (R) on each, ADS (RMB) on the AK and the sniper's scope, then a grenade throw (G, hold to aim)
// and a quick melee (F). A practice wall on Tidewater's main deck, two enemy bots strafing in front of it.
// fp-weapon-anims, 2026-10-20. Pure in t.
import * as E from "../engine/engine.js";
import { keyRow } from "../weapons/keys.js";
const K = E.keys;
const P0 = [-4, 0, -112];
// beats (seconds)
const B = {
  ak: 2.4, burst: 7.15, shotgun: 10.8, sniper: 15.6, rpg: 21.75, pistol: 24.55, nade: 27.45, melee: 29.0, end: 31.6,
};
const gunAt = (t) => t < B.burst ? "InkAK" : t < B.shotgun ? "InkBurstRifle" : t < B.sniper ? "InkShotgun" : t < B.rpg ? "InkSniper" : t < B.pistol ? "InkRPG" : t < B.melee ? "InkPistol" : "InkAK";
const holsterAt = (t) => [B.burst, B.shotgun, B.sniper, B.rpg, B.pistol, B.melee].some((x) => t >= x - 0.15 && t < x);
const between = (t, a, b) => t >= a && t < b;
const taps = (t, list, d = 0.09) => list.some((x) => t >= x && t < x + d);
// bots: two strafing in front of the wall; one that rushes in for the melee
const botA = E.path([[0, -10, -71], [4, 0, -71], [8, -8, -70.5], [12, 1, -71], [16, -9, -71], [20, 0, -71], [24, -7, -71], [28, 1, -71], [32, -6, -71]]);
const botB = E.path([[0, 6, -73], [5, -2, -73], [10, 7, -73], [15, -1, -73], [20, 6, -73], [25, -2, -73], [32, 5, -73]]);
const botRush = E.path([[0, 4, -84], [B.melee - 0.6, 4, -84], [B.melee + 0.95, -2.5, -107.5], [B.end, -2.5, -107.5]]);
E.scene("weapons_fire", B.end, {
  spawn: { pos: P0, yaw: 180 },
  // camera = the engine defaults (lead calls 2026-10-20: 112° h ≈ 80° v, +4° world roll + state.slideTilt 20° on a slide, turn roll 0, strafe 1.5°)
  setup: (api) => {
    api.box([-4, 4.2, -66], [11, 4.2, 0.7], 0xe6e1d6);            // practice wall
    api.box([-16.5, 1.4, -78], [1.4, 1.4, 1.4], 0xc9a77a); api.box([9, 1.4, -80], [1.4, 1.4, 1.4], 0xc9a77a); // crates
  },
  bots: [
    { team: "enemy", gun: "InkAK", at: botA },
    { team: "enemy", gun: "InkShotgun", at: botB },
    { team: "enemy", gun: "InkPistol", at: (t) => (t < B.melee - 0.5 ? { pos: [40, -20, 0], yaw: 0, hidden: true } : Object.assign(botRush(t), { yaw: 0 })) },
  ],
  track: (t) => {
    const gun = gunAt(t);
    // aim: sweep across the wall / bots; the sniper and RPG aim at the wall centre; melee looks at the rushing bot
    let yaw = 180 + Math.sin(t * 0.9) * 5 + K(t, [[0, 0], [B.sniper, 0], [B.sniper + 0.4, -2], [B.rpg, 1], [B.pistol, 0], [B.nade, -2], [B.nade + 0.6, 2], [B.melee, 0]]);
    let pitch = -0.5 + Math.sin(t * 1.3) * 1.2 + (between(t, B.nade, B.melee) ? 6 : 0) + (t > B.melee + 0.3 ? -8 : 0);
    const fire =
      between(t, B.ak + 0.5, B.ak + 1.8) || between(t, B.ak + 2.0, B.ak + 2.8) ||                       // AK hip, then ADS
      between(t, B.burst + 0.45, B.burst + 1.6) ||                                                      // burst
      taps(t, [B.shotgun + 0.5, B.shotgun + 1.15, B.shotgun + 1.8]) ||                                 // shotgun pumps
      between(t, B.sniper + 0.5, B.sniper + 1.15) || between(t, B.sniper + 2.25, B.sniper + 2.9) ||   // charge → release (hip, then scoped)
      taps(t, [B.rpg + 0.45]) ||
      taps(t, [B.pistol + 0.4, B.pistol + 0.68, B.pistol + 0.96, B.pistol + 1.24, B.pistol + 1.52]);
    const ads = between(t, B.ak + 1.85, B.ak + 3.0) || between(t, B.sniper + 1.6, B.sniper + 3.25);
    const reloadTime = { InkAK: 1.6, InkBurstRifle: 1.8, InkShotgun: 2.2, InkSniper: 2.4, InkRPG: 2.0, InkPistol: 1.1 }[gun];
    const reload = taps(t, [B.ak + 3.15, B.burst + 1.8, B.shotgun + 2.4, B.sniper + 3.4, B.pistol + 1.75], 0.1);
    const throwAim = between(t, B.nade, B.nade + 0.65);
    const melee = taps(t, [B.melee + 0.72], 0.1);
    return { move: [0, 0], look: [yaw, pitch], gun, fire, ads, reload, reloadTime, throwAim, melee, holster: holsterAt(t) };
  },
  keys: false, readout: false,
  overlay: (g, t, s) => keyRow(g, s.inp, { gunKey: s.gun }),
  captions: [
    { a: B.ak + 0.35, b: B.ak + 1.9, id: "W9", cat: "WEAPON", title: "Ink AK · full auto", line: "10 shots/s · each round kicks 0.05 studs back + 1.8° up (≈ 20 % of a heavy kick, no overshoot) · a steady goo stream" },
    { a: B.ak + 1.95, b: B.ak + 3.05, id: "W8", cat: "WEAPON", title: "ADS (RMB) · lite aim", line: "sight just under the crosshair, a slight 3/4 view · motion ×0.15 · kick ×0.5 · the 3P zoom (×1.43)" },
    { a: B.ak + 3.1, b: B.burst - 0.1, id: "W7", cat: "WEAPON", title: "Reload (R) · ink tank refill", line: "the gun dips down-right and rolls 26° to show its tank, the hand stays low · vent, then team-ink refill · 1.6 s (game)" },
    { a: B.burst + 0.3, b: B.burst + 1.75, id: "W10", cat: "WEAPON", title: "Ink Burst Rifle · 3-round burst", line: "3 kicks 0.07 s apart, 0.3 s between bursts (game) · the kicks stack into one climb" },
    { a: B.burst + 1.8, b: B.shotgun - 0.1, id: "W7", cat: "WEAPON", title: "Reload · 1.8 s", line: "the drum and the top tank flood with fresh ink" },
    { a: B.shotgun + 0.35, b: B.shotgun + 2.35, id: "W11", cat: "WEAPON", title: "Ink Shotgun · kick + pump", line: "10° snap in 1 frame · hold 50 ms · home by 0.22 s (ref1) · pump 0.6 s · 8 pellet globs in a 7° cone" },
    { a: B.shotgun + 2.4, b: B.sniper - 0.1, id: "W7", cat: "WEAPON", title: "Reload · 2.2 s", line: "tank refill, then a closing pump" },
    { a: B.sniper + 0.4, b: B.sniper + 1.55, id: "W12", cat: "WEAPON", title: "Ink Sniper · charge → beam", line: "hold 0.55 s: the glow climbs the barrel · release = an ink beam + goo rain · 13° kick · bolt" },
    { a: B.sniper + 1.6, b: B.sniper + 3.3, id: "W12", cat: "WEAPON", title: "Scoped (RMB)", line: "the scope swings up in 0.17 s, then the HUD lens (20.1° v, X5) takes over · the beam fires from under the lens" },
    { a: B.sniper + 3.35, b: B.rpg - 0.1, id: "W7", cat: "WEAPON", title: "Reload · 2.4 s", line: "dip and roll, the lower tank refills under the scope" },
    { a: B.rpg + 0.3, b: B.pistol - 0.1, id: "W13", cat: "WEAPON", title: "Ink RPG · rocket", line: "15° shoulder kick + back-splash · 82 studs/s with a goo trail · ink blast · auto-reload 2.0 s: a new warhead slides in" },
    { a: B.pistol + 0.3, b: B.pistol + 1.7, id: "W14", cat: "WEAPON", title: "Ink Pistol · semi-auto", line: "one hand · a snappy 7° flick per click, home in 0.12 s · max 1 shot / 0.15 s (game)" },
    { a: B.pistol + 1.75, b: B.nade - 0.05, id: "W7", cat: "WEAPON", title: "Reload · 1.1 s", line: "one-hand flick: muzzle up 20°, the tank refills, snap back down" },
    { a: B.nade + 0.05, b: B.melee - 0.1, id: "W15", cat: "WEAPON", title: "Ink Grenade (G) · hold to aim", line: "the left hand winds back with it (HUD arc X9) · release throws: 72 studs/s +16°, fuse 0.95 s (game)" },
    { a: B.melee + 0.2, b: B.end, id: "W16", cat: "WEAPON", title: "Quick melee (F)", line: "wind-up 0.25 s → strike 0.07 → hold 0.08 → recover 0.28 (game) · an ink smear across the view" },
  ],
  title: { cat: "WEAPON", title: "Firing the ink", sub: "Recoil, gooey team ink, reloads, ADS, the grenade throw and melee — every gun in first person", dur: 2.3 },
});
