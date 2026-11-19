// weapons_run — every gun in first person (the RIVALS look): swap in (1-3) → idle + a quick turn → walk → run pose at full speed →
// slide (C, cant left) → slide-jump (gun lags) → landing dip. One lane on Tidewater (x ≈ −4, z −114 ↔ −28), up and back.
// fp-weapon-anims, 2026-10-20. Pure in t (the engine's fixed-step sim + preview/weapons vmStep springs).
import * as E from "../engine/engine.js";
import { keyRow } from "../weapons/keys.js";
const S = E.spline;
const GUNS = ["InkAK", "InkBurstRifle", "InkShotgun", "InkSniper", "InkRPG", "InkPistol"];
const NAME = { InkAK: "Ink AK", InkBurstRifle: "Ink Burst Rifle", InkShotgun: "Ink Shotgun", InkSniper: "Ink Sniper", InkRPG: "Ink RPG", InkPistol: "Ink Pistol" };
const HOLD = {
  InkAK: "big and close, the tip just right of the crosshair · bare hands, one thick forearm",
  InkBurstRifle: "left palm under the handguard ahead of the drum",
  InkShotgun: "left hand on the pump",
  InkSniper: "left palm under the fore-end · long and low",
  InkRPG: "shoulder carry · left hand on the front grip",
  InkPistol: "one hand, in the same RIVALS framing · the left arm stays down",
};
const SPRINT = {
  InkAK: "low left, side-on (ref2), in 0.2 s", InkBurstRifle: "low left, side-on, in 0.2 s", InkShotgun: "low left, side-on, in 0.2 s",
  InkSniper: "low left, side-on, in 0.2 s", InkRPG: "heavy: stays on the shoulder, dips 9°", InkPistol: "low left, muzzle down 30°",
};
const T0 = 2.6, SEG = 5.0, END = T0 + SEG * GUNS.length + 0.6;
const ZA = -114, ZB = -28, LANE = -4;
const segOf = (t) => Math.max(0, Math.min(GUNS.length - 1, Math.floor((t - T0) / SEG)));
// continuous yaw: even segments run +Z (yaw 180 + 360k), odd run −Z; the turn happens in the idle beat
function yawAt(t) {
  const k = [[0, 180], [T0 + 0.6, 180]];
  for (let i = 1; i < GUNS.length; i++) { const a = T0 + i * SEG; const to = i % 2 ? 360 : 180; const from = i % 2 ? 180 : 360; k.push([a + 0.55, from], [a + 1.35, to]); }
  k.push([END, GUNS.length % 2 ? 180 : 360]);
  return E.keys(t, k);
}
E.scene("weapons_run", END, {
  spawn: { pos: [LANE, 0, ZA], yaw: 180 },
  // camera = the engine defaults (lead calls 2026-10-20: 112° h ≈ 80° v, +4° world roll + state.slideTilt 20° on a slide, turn roll 0, strafe 1.5°)
  track: (t) => {
    const i = segOf(t), u = t - (T0 + i * SEG), gun = GUNS[i];
    const fwd = i % 2 === 0; const goal = [LANE, fwd ? ZB : ZA];
    const moving = t >= T0 && u >= 1.35 && u < 4.75;
    const walk = moving && u < 2.25;
    const look = [yawAt(t) + (t < T0 ? Math.sin(t * 1.3) * 6 : 0) + (u > 0.6 && u < 1.3 && i === 0 ? Math.sin((u - 0.6) * 5) * 14 : 0),
      S(t, [[0, -3], [T0, -3]]) + (u > 3.3 && u < 4.05 ? -4 : 0) * 1 + (u > 4.0 && u < 4.7 ? 3 : 0)];
    return {
      goto: moving ? goal : null, gotoStop: 1, walk, look, gun: t < T0 ? "InkAK" : gun,
      holster: i < GUNS.length - 1 && u > SEG - 0.15, slide: E.press(t, T0 + i * SEG + 3.3), jump: E.press(t, T0 + i * SEG + 4.0),
    };
  },
  keys: false, readout: true,
  overlay: (g, t, s) => keyRow(g, s.inp, { held: { W: !!(s.inp.goto) }, gunKey: s.gun }),
  captions: GUNS.flatMap((gun, i) => {
    const a = T0 + i * SEG;
    return [
      { a: a + 0.15, b: a + 2.2, id: i === 0 ? "W1" : "W6", cat: "WEAPON", title: `${NAME[gun]} · ${i === 0 ? "the hold" : "swap in (" + ({ InkPistol: "2", InkRPG: "3" }[gun] || "1") + ")"}`,
        line: `${HOLD[gun]} · ${i === 0 ? "idle drift 0.3–0.4 Hz · the gun carries the walk bob" : "lower 0.15 s → raise 0.1 s from the bottom right"}` },
      { a: a + 2.3, b: a + 4.9, id: "W3–W5", cat: "WEAPON", title: "Run pose · slide · slide-jump · land",
        line: `run pose (full speed ≥ 0.35 s): ${SPRINT[gun]} · slide: 20° cant · air lag · the gun takes the landing` },
    ];
  }),
  title: { cat: "WEAPON", title: "Running with every gun", sub: "The RIVALS look on the real Ivory Arsenal models · idle, walk, run pose, slide, jump and land, and the swap", dur: 2.4 },
});
