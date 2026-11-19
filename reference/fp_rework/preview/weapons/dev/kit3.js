// kit3.js — a tiny three.js page kit for the weapons session's own check pages (still sheets, the pose harness).
// The real videos use the engine (preview/engine); this only exists so models / poses can be checked before it lands.
// Exposes window.__mk { demo, run, still, durations, cues } for tools/record.mjs, sets window.isReady.
import * as THREE from "three";
import { RoomEnvironment } from "three/addons/environments/RoomEnvironment.js";

export const W = 1920, H = 1080;
export const FONT = '"FredokaLocal", "Fredoka One", system-ui, sans-serif';
let renderer, overlay, ctx;
const scenes = {}; let current = null;

export function boot({ onReady } = {}) {
  const style = document.createElement("style");
  style.textContent = `@font-face { font-family: "FredokaLocal"; src: url("${new URL("../../fonts/FredokaOne-Regular.ttf", import.meta.url)}") format("truetype"); font-display: block; }
    html,body{margin:0;background:#000;overflow:hidden} canvas{display:block;position:absolute;left:0;top:0}`;
  document.head.appendChild(style);
  renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
  renderer.setPixelRatio(1); renderer.setSize(W, H);
  renderer.outputColorSpace = THREE.SRGBColorSpace; renderer.toneMapping = THREE.ACESFilmicToneMapping; renderer.toneMappingExposure = 1.0;
  renderer.shadowMap.enabled = true; renderer.shadowMap.type = THREE.PCFSoftShadowMap;
  document.body.appendChild(renderer.domElement);
  overlay = document.createElement("canvas"); overlay.width = W; overlay.height = H; document.body.appendChild(overlay); ctx = overlay.getContext("2d");
  const pm = new THREE.PMREMGenerator(renderer); const env = pm.fromScene(new RoomEnvironment(renderer), 0.04).texture;
  const ready = document.fonts.load(`40px "FredokaLocal"`).catch(() => {});
  Promise.resolve(ready).then(async () => { if (onReady) await onReady({ THREE, renderer, env }); window.isReady = true; const f = Object.keys(scenes)[0]; if (f) { current = scenes[f]; await run(0); } });
  return { THREE, renderer, env, ctx };
}
export const get = () => ({ renderer, ctx, overlay });
export function scene(name, duration, draw, opts = {}) { scenes[name] = { name, duration, draw, cues: opts.cues || [] }; }
function demo(name) { current = scenes[name]; if (!current) throw new Error("no scene " + name); }
async function run(t) { ctx.setTransform(1, 0, 0, 1, 0, 0); ctx.clearRect(0, 0, W, H); await current.draw(t, { renderer, ctx }); }
window.__mk = {
  demo, run, still: (n, t) => { demo(n); return run(t); },
  get durations() { const o = {}; for (const k in scenes) o[k] = scenes[k].duration; return o; },
  cues: (n) => ({ duration: scenes[n].duration, cues: scenes[n].cues }),
};
export function label(s, x, y, { size = 30, color = "#fff", align = "center", alpha = 1 } = {}) {
  ctx.save(); ctx.globalAlpha = alpha; ctx.font = `${size}px ${FONT}`; ctx.textAlign = align; ctx.textBaseline = "middle";
  ctx.lineJoin = "round"; ctx.lineWidth = size * 0.22; ctx.strokeStyle = "rgba(10,12,30,0.85)"; ctx.strokeText(s, x, y); ctx.fillStyle = color; ctx.fillText(s, x, y); ctx.restore();
}
