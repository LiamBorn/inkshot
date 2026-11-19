// dev scenes for checking hip poses / arms / fx on the real engine (not a video)
import * as E from "../../engine/engine.js";
const K = E.keys;
const GUNS = ["InkAK", "InkBurstRifle", "InkShotgun", "InkSniper", "InkRPG", "InkPistol"];
// "hip": each gun for 1 s, standing still, looking down the main deck
E.scene("hip", 6, {
  spawn: { pos: [0, 0, -70], yaw: 180 },
  track: (t) => ({ move: [0, 0], look: [180, -2], gun: GUNS[Math.min(5, Math.floor(t))] }),
  title: { cat: "WEAPON", title: "hip", sub: "", dur: 0.01 }, keys: false, readout: false,
});
E.scene("fire", 12, {
  spawn: { pos: [0, 0, -70], yaw: 180 },
  track: (t) => { const i = Math.min(5, Math.floor(t / 2)); const u = t - i * 2; const g = GUNS[i];
    return { move: [0, 0], look: [180 + Math.sin(t) * 3, -3], gun: g, fire: g === "InkSniper" ? (u > 0.4 && u < 1.1) : (u > 0.5 && u < (g === "InkShotgun" || g === "InkRPG" || g === "InkPistol" ? 0.6 : 1.4)) }; },
  title: { cat: "WEAPON", title: "fire", sub: "", dur: 0.01 }, keys: false, readout: false,
});
