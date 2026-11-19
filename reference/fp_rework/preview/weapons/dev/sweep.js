// dev: sweep hip-pose variants (the track sets ANIM[gun].hip for the time slot; dev only)
import * as E from "../../engine/engine.js";
import { ANIM } from "../viewmodel.js";
const V = window.VARIANTS = [
  ["InkAK", [1.45, -1.32, -1.6], [3, 8, 4]],
  ["InkAK", [1.35, -1.25, -1.5], [3, 9, 5]],
  ["InkAK", [1.25, -1.2, -1.75], [2.5, 8, 4]],
  ["InkAK", [1.5, -1.25, -1.9], [2.5, 7, 4]],
];
E.scene("sweep", V.length, {
  spawn: { pos: [0, 0, -70], yaw: 180 },
  track: (t) => { const k = Math.min(V.length - 1, Math.floor(t)); const [g, p, r] = V[k]; ANIM[g].hip = { pos: p, rot: r }; return { move: [0, 0], look: [180, -2], gun: g }; },
  title: { cat: "WEAPON", title: "sweep", sub: "", dur: 0.01 }, keys: false, readout: false,
  overlay: (g, t) => { const k = Math.min(V.length - 1, Math.floor(t)); g.font = "28px sans-serif"; g.fillStyle = "#fff"; g.fillText(JSON.stringify(V[k]), 40, 1040); },
});
