// Recorder entry: window.sceneInfo(), window.renderAt(scene, t), window.stills(). Driven by tools/record.mjs.
import { Pane } from "./lib.js";
import { SCENES } from "./scenes.js";

const L = new Pane(document.getElementById("L"));
const R = new Pane(document.getElementById("R"));
let current = null, state = null;

function beatsHtml(list, c) { return list.map((b) => `<div class="beat" style="--c:${c}"><div class="d"></div><div>${b[2]}</div></div>`).join(""); }
function setSide(id, side) {
  const el = document.getElementById(id);
  el.style.setProperty("--c", side.c); el.style.setProperty("--t", side.t);
  el.querySelector(".chip").textContent = side.label;
}
function load(name) {
  const sc = SCENES[name];
  L.reset(); R.reset();
  setSide("L", sc.left); setSide("R", sc.right);
  document.querySelector("#title .n").textContent = sc.n;
  document.getElementById("tt").textContent = sc.title;
  document.getElementById("tag").textContent = sc.tag;
  document.getElementById("foot").textContent = sc.foot;
  document.getElementById("BL").innerHTML = beatsHtml(sc.beatsL, sc.left.c);
  document.getElementById("BR").innerHTML = beatsHtml(sc.beatsR, sc.right.c);
  state = sc.build(L, R) || {};
  current = name;
}
function markBeats(id, list, t) {
  const rows = document.getElementById(id).children;
  for (let i = 0; i < list.length; i++) {
    const on = t >= list[i][0] && (t < list[i][1] || i === list.length - 1);
    rows[i].className = "beat" + (on ? " on" : t >= list[i][1] ? " done" : "");
  }
}
window.sceneInfo = () => Object.fromEntries(Object.entries(SCENES).map(([k, v]) => [k, v.dur]));
window.renderAt = (name, t) => {
  if (current !== name) load(name);
  const sc = SCENES[name];
  L.particles.begin(); R.particles.begin();
  sc.update(t, L, R, state);
  markBeats("BL", sc.beatsL, t); markBeats("BR", sc.beatsR, t);
  document.getElementById("prog").style.width = ((t / sc.dur) * 100).toFixed(2) + "%";
  L.render(t); R.render(t);
  return true;
};
window.stills = () => ({
  squid: { scene: "squid", t: 6.4 }, options: { scene: "options", t: 3.0 }, wall: { scene: "wall", t: 2.6 }, respawn: { scene: "respawn", t: 3.4 },
  paint: { scene: "paint", t: 8.2 }, hide: { scene: "hide", t: 6.2 }, words: { scene: "words", t: 3.6 }, gadgets: { scene: "gadgets", t: 3.2 },
});
document.fonts.load("40px Fredoka").then(() => { window.isReady = true; });
