// Teleporting (InkShot) preview: the Super Jump map (Figma 994:3551).
// The stage is the real Tidewater Plaza layout (INKWAVE src/world/stages/tidewater, dumped by tools/dump_stage.mjs)
// drawn with three.js; the Figma layers (title, description, X well, markers, version line, Weapons frame) are DOM on
// top at Figma pixels. Two looks: A = today's real stage from above (sea + town around it, edge bands), B = a floating
// white miniature over the blurred match (the user's Splatoon 3 clip).
// A scripted clock drives the recordings (window.__gp.run(t), fixed 1/120 s sub-steps, so every frame is exact); the
// published page can also be driven live by the mouse / keys (window.__gp.live()).
import * as THREE from "three";
import * as K from "./kit.js";

const W = 1920, H = 1080, DEG = Math.PI / 180, STEP = 1 / 120;
const INK = "#2f6bf0", INK_HI = "#9ec0ff", INK_THEM = "#f0962a", RED = "#ff4b4b";
const asset = (p) => (window.GP_ASSETS && window.GP_ASSETS[p]) || "art/" + p;
const SVGNS = "http://www.w3.org/2000/svg";
const el = (tag, cls, parent, html) => { const e = document.createElement(tag); if (cls) e.className = cls; if (html !== undefined) e.innerHTML = html; if (parent) parent.appendChild(e); return e; };
const sv = (tag, attrs, parent) => { const e = document.createElementNS(SVGNS, tag); for (const k in attrs) e.setAttribute(k, attrs[k]); if (parent) parent.appendChild(e); return e; };
const f1 = (n) => n.toFixed(1);

const GUN = { InkAK: "Ink AK", InkSniper: "Ink Sniper", InkPistol: "Ink Pistol", InkGrenade: "Ink Grenade", InkShotgun: "Ink Shotgun", InkBurstRifle: "Burst Rifle", InkRPG: "Ink RPG" };
const SLOT = ["PRIMARY", "SECONDARY", "UTILITY"];
// Tidewater is 5 v 5: four teammates + Base (pin 0). Alpha looks +Z, so world -X is screen right.
const PINS = [
  { id: "T1", name: "theRealSanti", av: "av/av_theRealSanti.png", key: "1", pad: "L", at: [-22.5, -9], guns: ["InkAK", "InkPistol", "InkGrenade"], hp: 0.82, kda: "7 / 2" },
  { id: "T2", name: "cosmicfox", av: "av/av_cosmicfox.png", key: "2", pad: "U", at: [-4, 6], guns: ["InkSniper", "InkPistol", "InkGrenade"], hp: 1, kda: "4 / 3" },
  { id: "T3", name: "wild_spark", av: "av/av_wild_spark.png", key: "3", pad: "R", at: [21, -19], guns: ["InkShotgun", "InkBurstRifle", "InkGrenade"], hp: 0.46, kda: "9 / 5" },
  { id: "T4", name: "rainBanana16", av: "av/av_rainBanana16.png", key: "4", pad: "", at: [14, 24], guns: ["InkRPG", "InkPistol", "InkGrenade"], hp: 0.64, kda: "3 / 4" },
  { id: "B", name: "Base", base: true, key: "0", pad: "D", at: [0, -41.8] },
];
const BASE = PINS[PINS.length - 1];
const byId = (id) => PINS.find((p) => p.id === id);
const YOU = { at: [-12, -24], face: -25 * DEG };
const SHOW_CARD = false; // 16 Oct: the user removed the teammate card (the Weapons frame stays hidden, as live)
const PIN_SCALE = 0.8; // live MapView draws the designer marker at 0.8

// ---------------------------------------------------------------------------------------------------------------- stage
let S, renderer, scene, cam, restCam, T0 = new THREE.Vector3(), FIT = { d: 150, zShift: 0 }, U = {};
const DIO_PITCH = 55 * DEG, FOV = 30; // live: 63° (MapCamera); the plan lowers it a little so the walls read
function pose(c, T, d, yaw, pitch) {
  const cp = Math.cos(pitch);
  c.position.set(T.x - Math.sin(yaw) * cp * d, T.y + Math.sin(pitch) * d, T.z - Math.cos(yaw) * cp * d);
  c.up.set(0, 1, 0); c.lookAt(T); c.updateMatrixWorld(true);
}
// top of the walkable floor under (x, z): aligned and turned boxes (ramps, the crescent), roofs and tall tops skipped
function groundAt(x, z) {
  let best = -1.2;
  for (const b of S.blocks) {
    if (b.roof) continue;
    const a = b.ax || [1, 0, 0, 0, 1, 0, 0, 0, 1], [cx, cy, cz] = b.c, [hx, hy, hz] = b.h;
    if (a[4] < 0.5) continue;
    const tx = cx + a[3] * hy, ty = cy + a[4] * hy, tz = cz + a[5] * hy;
    const y = ty - ((x - tx) * a[3] + (z - tz) * a[5]) / a[4];
    const dx = x - cx, dy = y - cy, dz = z - cz;
    if (Math.abs(dx * a[0] + dy * a[1] + dz * a[2]) <= hx && Math.abs(dx * a[6] + dy * a[7] + dz * a[8]) <= hz && y < 6) best = Math.max(best, y);
  }
  return best;
}
function inkCanvas() {
  const b = S.bounds, cw = 512, ch = Math.round((cw * (b.maxZ - b.minZ)) / (b.maxX - b.minX));
  const cv = document.createElement("canvas"); cv.width = cw; cv.height = ch;
  const g = cv.getContext("2d"), s = cw / (b.maxX - b.minX), next = K.rng(11);
  const at = (x, z) => [(x - b.minX) * s, (z - b.minZ) * s];
  const splat = (x, z, r, col) => {
    g.fillStyle = col; const [px, py] = at(x, z);
    g.beginPath(); g.arc(px, py, r * s, 0, 7); g.fill();
    for (let i = 0; i < 7; i++) { const a = next() * 6.28, d = r * (0.6 + next() * 0.7), rr = r * (0.18 + next() * 0.38); g.beginPath(); g.arc(px + Math.cos(a) * d * s, py + Math.sin(a) * d * s, rr * s, 0, 7); g.fill(); }
  };
  for (let i = 0; i < 95; i++) splat(-27 + next() * 54, -47 + Math.pow(next(), 1.5) * 54, 1.0 + next() * 2.4, INK);
  for (let i = 0; i < 85; i++) splat(-27 + next() * 54, 47 - Math.pow(next(), 1.5) * 52, 1.0 + next() * 2.4, INK_THEM);
  for (let i = 0; i < 16; i++) splat(-20 + next() * 40, -8 + next() * 16, 0.8 + next() * 1.6, next() < 0.5 ? INK : INK_THEM);
  return cv;
}
function boxInto(out, c, h, a, col, paint) { // 6 faces (two triangles each) + 12 edges of an oriented box
  const AX = [[a[0], a[1], a[2]], [a[3], a[4], a[5]], [a[6], a[7], a[8]]];
  const P = (s) => [0, 1, 2].map((k) => c[k] + AX[0][k] * h[0] * s[0] + AX[1][k] * h[1] * s[1] + AX[2][k] * h[2] * s[2]);
  const rgb = { r: parseInt(col.slice(1, 3), 16) / 255, g: parseInt(col.slice(3, 5), 16) / 255, b: parseInt(col.slice(5, 7), 16) / 255 }; // raw sRGB, like the ink canvas
  for (let ai = 0; ai < 3; ai++) for (const sg of [1, -1]) {
    const u = (ai + 1) % 3, v = (ai + 2) % 3, n = AX[ai].map((x) => x * sg);
    const cs = [[-1, -1], [1, -1], [1, 1], [-1, 1]].map(([su, sv2]) => { const s = [0, 0, 0]; s[ai] = sg; s[u] = su; s[v] = sv2; return P(s); });
    for (const i of [0, 1, 2, 0, 2, 3]) { out.pos.push(...cs[i]); out.nor.push(...n); out.pnt.push(paint); out.col.push(rgb.r, rgb.g, rgb.b); }
  }
  if (!out.epos) return;
  const C = []; for (const sx of [-1, 1]) for (const sy of [-1, 1]) for (const sz of [-1, 1]) C.push({ s: [sx, sy, sz], p: P([sx, sy, sz]) });
  for (let i = 0; i < 8; i++) for (let j = i + 1; j < 8; j++) if (C[i].s.filter((v, k) => v !== C[j].s[k]).length === 1) out.epos.push(...C[i].p, ...C[j].p);
}
function geom(o) {
  const g = new THREE.BufferGeometry();
  g.setAttribute("position", new THREE.Float32BufferAttribute(o.pos, 3));
  g.setAttribute("normal", new THREE.Float32BufferAttribute(o.nor, 3));
  g.setAttribute("paint", new THREE.Float32BufferAttribute(o.pnt, 1));
  g.setAttribute("tint", new THREE.Float32BufferAttribute(o.col, 3));
  return g;
}
const VERT = `attribute float paint; attribute vec3 tint; varying vec3 vW; varying vec3 vN; varying float vP; varying vec3 vC;
  void main(){ vec4 w = modelMatrix * vec4(position, 1.0); vW = w.xyz; vN = normalize(mat3(modelMatrix) * normal); vP = paint; vC = tint; gl_Position = projectionMatrix * viewMatrix * w; }`;
function buildStage() {
  const bnd = S.bounds, st0 = { pos: [], nor: [], pnt: [], col: [], epos: [] };
  for (const b of S.blocks) boxInto(st0, b.c, b.h, b.ax || [1, 0, 0, 0, 1, 0, 0, 0, 1], b.col, b.p);
  const tex = new THREE.CanvasTexture(inkCanvas()); tex.flipY = false; tex.anisotropy = 4;
  U = { ink: { value: tex }, bMin: { value: new THREE.Vector2(bnd.minX, bnd.minZ) }, bSize: { value: new THREE.Vector2(bnd.maxX - bnd.minX, bnd.maxZ - bnd.minZ) }, look: { value: 0 }, time: { value: 0 } };
  const mat = new THREE.ShaderMaterial({
    side: THREE.DoubleSide, uniforms: U, vertexShader: VERT,
    fragmentShader: `uniform sampler2D ink; uniform vec2 bMin; uniform vec2 bSize; uniform float look; varying vec3 vW; varying vec3 vN; varying float vP; varying vec3 vC;
      void main(){
        vec3 n = normalize(vN);
        float top = smoothstep(0.55, 0.9, n.y);
        float h = clamp((vW.y + 1.2) / 9.0, 0.0, 1.0);
        float lam = 0.66 + 0.34 * max(dot(n, normalize(vec3(-0.35, 1.0, -0.55))), 0.0);
        vec3 real = vC * mix(0.74, 1.04, top) * mix(0.9, 1.06, h) * (0.82 + 0.18 * lam);
        vec3 white = mix(mix(vec3(0.30, 0.32, 0.40), vec3(0.56, 0.58, 0.67), h), mix(vec3(0.76, 0.78, 0.84), vec3(0.98, 0.98, 1.0), h), top) * (0.75 + 0.25 * lam);
        vec3 base = mix(real, white, look);
        vec4 k = texture2D(ink, (vW.xz - bMin) / bSize);
        float a = k.a * mix(0.6, 1.0, top) * vP;
        gl_FragColor = vec4(mix(base, k.rgb * (0.8 + 0.3 * lam), a), 1.0);
      }`,
  });
  const stage = new THREE.Mesh(geom(st0), mat);
  const eg = new THREE.BufferGeometry(); eg.setAttribute("position", new THREE.Float32BufferAttribute(st0.epos, 3));
  const edges = new THREE.LineSegments(eg, new THREE.LineBasicMaterial({ color: 0x1b1d2a, transparent: true, opacity: 0.28 }));
  // look A: the stage stands in the bay (the real map's own surroundings are not drawn in this mockup)
  const sea = new THREE.Mesh(new THREE.PlaneGeometry(900, 900), new THREE.ShaderMaterial({ transparent: true, depthWrite: false, uniforms: U,
    vertexShader: `varying vec3 vW; void main(){ vec4 w = modelMatrix * vec4(position, 1.0); vW = w.xyz; gl_Position = projectionMatrix * viewMatrix * w; }`,
    fragmentShader: `uniform float look; uniform float time; varying vec3 vW;
      void main(){ float r = 0.5 + 0.5 * sin(vW.x * 0.35 + time * 0.9) * sin(vW.z * 0.22 - time * 0.6);
        float r2 = 0.5 + 0.5 * sin((vW.x + vW.z) * 0.18 + time * 0.7);
        vec3 c = mix(vec3(0.06, 0.22, 0.30), vec3(0.075, 0.26, 0.34), 0.6 * r + 0.4 * r2) * mix(1.0, 0.72, smoothstep(60.0, 240.0, length(vW.xz)));
        gl_FragColor = vec4(c, 1.0 - look); }` }));
  sea.rotation.x = -Math.PI / 2; sea.position.set(-40, -1.9, 0); sea.renderOrder = -2;
  // look B: a soft shadow under the floating stage
  const sc = document.createElement("canvas"); sc.width = sc.height = 128; const sg = sc.getContext("2d");
  const gr = sg.createRadialGradient(64, 64, 8, 64, 64, 64); gr.addColorStop(0, "rgba(5,3,12,0.75)"); gr.addColorStop(0.55, "rgba(5,3,12,0.45)"); gr.addColorStop(1, "rgba(5,3,12,0)");
  sg.fillStyle = gr; sg.fillRect(0, 0, 128, 128);
  U.shadow = new THREE.MeshBasicMaterial({ map: new THREE.CanvasTexture(sc), transparent: true, depthWrite: false, opacity: 0 });
  const shadow = new THREE.Mesh(new THREE.PlaneGeometry((bnd.maxX - bnd.minX) * 1.7, (bnd.maxZ - bnd.minZ) * 1.35), U.shadow);
  shadow.rotation.x = -Math.PI / 2; shadow.position.set((bnd.minX + bnd.maxX) / 2, -6, (bnd.minZ + bnd.maxZ) / 2); shadow.renderOrder = -1;
  scene.add(sea, shadow, stage, edges);
}
function fit() {
  const b = S.bounds, pts = [], v = new THREE.Vector3(), c = restCam;
  for (const x of [b.minX, b.maxX]) for (const z of [b.minZ, b.maxZ]) for (const y of [-1.2, 8]) pts.push(new THREE.Vector3(x, y, z));
  const yLo = -0.84, yHi = 0.56, xLim = 0.56, cx = (b.minX + b.maxX) / 2, cz = (b.minZ + b.maxZ) / 2;
  const place = (d, zs) => { T0.set(cx, 0, cz + zs); pose(c, T0, d, 0, DIO_PITCH); };
  let zShift = 0, d = 150;
  for (let pass = 0; pass < 4; pass++) {
    let lo = 20, hi = 1500;
    for (let it = 0; it < 30; it++) {
      const mid = (lo + hi) / 2; place(mid, zShift); let ok = true;
      for (const p of pts) { v.copy(p).project(c); if (v.x < -xLim || v.x > xLim || v.y < yLo || v.y > yHi) { ok = false; break; } }
      if (ok) hi = mid; else lo = mid;
    }
    d = hi; place(d, zShift);
    let ymin = 9, ymax = -9; for (const p of pts) { v.copy(p).project(c); ymin = Math.min(ymin, v.y); ymax = Math.max(ymax, v.y); }
    zShift -= (((yLo + yHi) / 2 - (ymin + ymax) / 2) * d * Math.tan((FOV * DEG) / 2)) / Math.sin(DIO_PITCH);
  }
  FIT = { d, zShift }; place(d, zShift);
}

// ------------------------------------------------------------------------------------------------------------- DOM refs
const R = {};
function keyGlyph(k) {
  if (k === "L" || k === "U" || k === "R" || k === "D") {
    const rot = { U: 0, R: 90, D: 180, L: 270 }[k];
    return `<svg viewBox="0 0 32 32"><path d="M16 4 L28 18 H20 V28 H12 V18 H4 Z" fill="#1c1733" transform="rotate(${rot} 16 16)"/></svg>`;
  }
  return k;
}
const HOME = `<svg viewBox="0 0 100 100" style="position:absolute;inset:0"><circle cx="50" cy="50" r="50" fill="${INK}" opacity="0.35"/><path d="M50 22 L76 44 V76 H58 V58 H42 V76 H24 V44 Z" fill="#fff" stroke="#0a0712" stroke-width="5" stroke-linejoin="round"/></svg>`;
function buildDom(root) {
  root.innerHTML = "";
  R.stage = el("div", "tp-stage", root);
  R.stage.style.setProperty("--ink", INK); R.stage.style.setProperty("--ink2", INK_HI);
  R.bg = el("div", "tp-bg", R.stage); R.bg.style.backgroundImage = `url("${asset("bg_arena1.jpg")}")`;
  R.gl = el("canvas", "tp-gl", R.stage); R.gl.width = W; R.gl.height = H;
  R.vig = el("div", "tp-vig", R.stage);
  R.bandT = el("div", "tp-band tp-bandT", R.stage); R.bandB = el("div", "tp-band tp-bandB", R.stage);
  R.svg = sv("svg", { class: "tp-svg", viewBox: `0 0 ${W} ${H}` }, R.stage);
  R.gSplat = sv("g", {}, R.svg); R.gArc = sv("g", {}, R.svg);
  R.arcOut = sv("path", { fill: "none", stroke: "#0a0712", "stroke-width": 22, "stroke-linecap": "round", opacity: 0.55 }, R.gArc);
  R.arcInk = sv("path", { fill: "none", stroke: INK, "stroke-width": 14, "stroke-linecap": "round" }, R.gArc);
  R.arcDot = sv("path", { fill: "none", stroke: "#fff", "stroke-width": 8, "stroke-linecap": "round", "stroke-dasharray": "0.1 20" }, R.gArc);
  R.landOut = sv("ellipse", { fill: "none", stroke: "#fff", "stroke-width": 5 }, R.gArc);
  R.landIn = sv("ellipse", { fill: INK, opacity: 0.55 }, R.gArc);
  R.blobs = [0, 1, 2, 3, 4].map(() => sv("circle", { r: 10, fill: INK, stroke: "#0a0712", "stroke-width": 3 }, R.gArc));
  R.ui = el("div", "tp-ui", R.stage);
  R.you = el("div", "tp-you", R.ui);
  R.youArrow = el("div", "", R.you, `<svg viewBox="-34 -34 68 68"><circle r="20" fill="${INK}" stroke="#fff" stroke-width="5"/><path d="M0 -31 L13 -13 L-13 -13 Z" fill="#fff" stroke="#0a0712" stroke-width="3" stroke-linejoin="round"/></svg>`);
  R.youLabel = el("div", "tp-youlabel", R.you, "YOU");
  for (const p of PINS) {
    p.el = el("div", "tp-pin", R.ui);
    p.body = el("div", "tp-body", p.el);
    p.stem = el("div", "tp-stem", p.body);
    p.hring = el("div", "tp-hring", p.body);
    p.wellEl = el("div", "tp-well", p.body);
    if (p.base) p.wellEl.innerHTML = HOME; else { p.img = el("img", "", p.wellEl); p.img.src = asset(p.av); }
    p.liq = sv("svg", { class: "tp-liquid", viewBox: "0 0 100 100" }, p.body);
    p.liqPath = sv("path", { fill: INK, opacity: 0.92 }, p.liq);
    p.liqShine = sv("path", { fill: "none", stroke: "#fff", "stroke-width": 4, opacity: 0.55, "stroke-linecap": "round" }, p.liq);
    p.count = el("div", "tp-count", p.body, "");
    p.keyEl = el("div", "tp-key", p.body, p.key);
    p.nameEl = el("div", "tp-name", p.body, p.name);
    p.tag = el("div", "tp-tag", p.body, "ON RESPAWN");
    p.splat = sv("path", { d: K.blobPath(30, PINS.indexOf(p) + 3, 7, 0.2), fill: p.base ? "#ffffff" : INK, opacity: 0 }, R.gSplat);
    p.ring = sv("ellipse", { fill: "none", stroke: INK, "stroke-width": 5, opacity: 0 }, R.gSplat);
  }
  R.title = el("div", "tp-title", R.ui, "<span>Tidewater Plaza</span>");
  R.desc = el("div", "tp-desc", R.ui, "Team Deathmatch");
  R.close = el("div", "tp-close", R.ui);
  R.closeDrips = [0, 1].map(() => el("div", "tp-drip", R.close));
  R.closeWell = el("div", "tp-well", R.close);
  R.closeX = el("div", "tp-x", R.close, "X");
  R.badge = el("div", "tp-badge", R.close); R.badgeKey = el("div", "tp-key tp-wide", R.badge, "M");
  R.version = el("div", "tp-version", R.ui, "v12544 (BETA) • United States • 31ms");
  R.card = el("div", "tp-card", R.ui);
  R.slime = el("div", "tp-slime", R.card); R.slime.style.borderImageSource = `url("${asset("slime_us.png")}")`;
  R.cardInner = el("div", "tp-inner", R.card);
  R.drips = [64, 176, 236].map((x) => { const d = el("div", "tp-drip", R.card); d.dataset.x = x; return d; });
  R.dropsFall = [0, 1, 2].map(() => el("div", "tp-drip", R.card));
  R.toast = el("div", "tp-toast", R.ui, "");
  R.cursorSvg = sv("svg", { class: "tp-svg", viewBox: `0 0 ${W} ${H}` }, R.stage);
  R.trail = Array.from({ length: 10 }, () => sv("circle", { r: 8, fill: INK_HI }, R.cursorSvg));
  R.cur = sv("g", {}, R.cursorSvg);
  R.curOut = sv("circle", { r: 24, fill: "none", stroke: "#0a0712", "stroke-width": 11 }, R.cur);
  R.curRing = sv("circle", { r: 24, fill: "none", stroke: "#fff", "stroke-width": 6 }, R.cur);
  R.curDash = sv("circle", { r: 24, fill: "none", stroke: INK, "stroke-width": 6, "stroke-dasharray": "14 10", opacity: 0 }, R.cur);
  R.curDot = sv("circle", { r: 7, fill: INK, stroke: "#0a0712", "stroke-width": 3 }, R.cur);
  R.finger = el("div", "tp-finger", R.stage);
  R.cap = el("div", "tp-cap", R.stage);
  R.input = el("div", "tp-input", R.stage);
  R.lookTag = el("div", "tp-looktag", R.stage);
}

// ---------------------------------------------------------------------------------------------------------------- state
let st;
function fresh() {
  st = {
    t: 0, open: false, openAt: -99, closeAt: -99, vis: 0, visFrom: 0, closeFast: false,
    variant: "A", device: "kbm", look: "A", lookE: new K.Ease(0, 0.45, 0.45), capOn: true, lookTagOn: false,
    cx: new K.Spring(W / 2, 70, 16.5), cy: new K.Spring(H / 2, 70, 16.5), curVis: 0, curTarget: null, trail: [], trailAcc: 0, clickAt: -99,
    yaw: new K.Spring(0, 42, 12), pitch: new K.Spring(0, 42, 12), tx: new K.Spring(0, 42, 12), tz: new K.Spring(0, 42, 12), dist: new K.Spring(1, 42, 12),
    hov: null, hovSince: -99, card: null, cardPopAt: -99, cardSwapAt: -99, cardHideAt: -99,
    cardSX: new K.Spring(1, 260, 13), cardSY: new K.Spring(1, 260, 13), cardX: new K.Spring(0, 160, 18),
    pick: null, pickAt: -99, youDead: null, xHov: new K.Ease(0, 0.1, 0.14), xPressAt: -99, toastAt: -99, toastPin: null,
    touchDown: false, fingerA: 0, events: [], ev: 0, captions: [], inputs: [], demoName: null, forceHov: undefined,
  };
  for (const p of PINS) Object.assign(p, { landAt: -99, _landed: false, sq: new K.Spring(1, 380, 15), hovE: new K.Ease(0, 0.1, 0.14), shakeAt: -99, deadUntil: null, combat: false, planned: false, popAt: -99, dim: new K.Ease(0, 0.12, 0.2) });
}

// ------------------------------------------------------------------------------------------------------------- actions
const CHARGE = 0.75; // live SuperJump charge (PlayerConfig): vulnerable, then the flight
const A = {
  open() { if (st.open) return; st.open = true; st.openAt = st.t; st.visFrom = st.vis; st.card = null; st.cardHideAt = -99; st.pick = null; for (const [i, p] of PINS.entries()) p.landAt = st.t + 0.34 + i * 0.06; },
  close(fast) { if (!st.open) return; st.open = false; st.closeAt = st.t; st.visFrom = st.vis; st.closeFast = !!fast; st.hov = null; },
  toggle() { if (st.open) A.close(); else A.open(); },
  pick(p) {
    if (!st.open || st.pick) return;
    if (p.deadUntil !== null && p.deadUntil > st.t) { p.shakeAt = st.t; st.toastAt = st.t; st.toastPin = p; return; }
    if (st.youDead !== null) { if (p.base) { p.shakeAt = st.t; return; } for (const q2 of PINS) q2.planned = false; p.planned = true; p.sq.vel = -6; return; }
    st.pick = p; st.pickAt = st.t; p.sq.vel = -7;
  },
  clickX() { st.xPressAt = st.t; later(0.12, () => A.close()); },
};
function later(dt, fn) { st.events.push([st.t + dt, fn]); const done = st.events.slice(0, st.ev), rest = st.events.slice(st.ev).sort((a, b) => a[0] - b[0]); st.events = done.concat(rest); }

// ----------------------------------------------------------------------------------------------------------- projection
const _v = new THREE.Vector3(), _ray = new THREE.Raycaster(), _plane = new THREE.Plane(new THREE.Vector3(0, 1, 0), -1), _hit = new THREE.Vector3(), _n = new THREE.Vector2();
function project(x, y, z, out) { _v.set(x, y, z).project(cam); out.x = (_v.x * 0.5 + 0.5) * W; out.y = (-_v.y * 0.5 + 0.5) * H; return out; }
function groundUnder(px, py) { _n.set((px / W) * 2 - 1, -(py / H) * 2 + 1); _ray.setFromCamera(_n, restCam); return _ray.ray.intersectPlane(_plane, _hit) ? _hit : null; }
function lobCtl(x0, y0, x1, y1) { // INKWAVE src/ui/diorama.js lobCtl: a quadratic bowed out to the side facing up-screen
  const len = Math.hypot(x1 - x0, y1 - y0) || 1;
  let nx = -(y1 - y0) / len, ny = (x1 - x0) / len;
  if (ny > 0 || (ny === 0 && nx < 0)) { nx = -nx; ny = -ny; }
  const lift = Math.min(170, len * 0.4 + 30);
  return { x: (x0 + x1) / 2 + nx * lift, y: (y0 + y1) / 2 + ny * lift - lift * 0.25 };
}
const q = (a, c, b, u) => (1 - u) * (1 - u) * a + 2 * u * (1 - u) * c + u * u * b;
const wellY = (p, h = 0) => p.scr.y - 97 * PIN_SCALE * (1 + 0.13 * h);

// ----------------------------------------------------------------------------------------------------------------- step
function step(dt) {
  st.t += dt;
  while (st.ev < st.events.length && st.events[st.ev][0] <= st.t + 1e-9) st.events[st.ev++][1]();
  if (st.curTarget) { const tg = typeof st.curTarget === "function" ? st.curTarget() : st.curTarget; st.cx.target = tg.x; st.cy.target = tg.y; }
  st.cx.step(dt); st.cy.step(dt);
  st.trailAcc += dt; if (st.trailAcc >= 1 / 60) { st.trailAcc = 0; st.trail.unshift([st.cx.x, st.cy.x]); st.trail.length = Math.min(st.trail.length, 10); }
  st.lookE.target = st.look === "B" ? 1 : 0; st.lookE.step(dt);
  if (st.open) st.vis = K.lerp(st.visFrom, 1, K.outCubic(K.clamp((st.t - st.openAt) / 0.45, 0, 1)));
  else st.vis = K.lerp(st.visFrom, 0, K.inOutSine(K.clamp((st.t - st.closeAt) / (st.closeFast ? 0.32 : 0.4), 0, 1)));
  // the look follows the cursor (mouse / stick), the finger while it's down (touch), else the middle
  const src = st.device === "touch" ? (st.touchDown ? { x: st.cx.x, y: st.cy.x } : { x: W / 2, y: H / 2 }) : st.curVis > 0.01 ? { x: st.cx.x, y: st.cy.x } : { x: W / 2, y: H / 2 };
  let ncx = K.clamp((src.x - W / 2) / (W / 2), -1, 1), ncy = K.clamp(-(src.y - H / 2) / (H / 2), -1, 1);
  const frozen = !st.open || st.pick;
  if (frozen) { ncx = 0; ncy = 0; }
  const g = frozen ? null : groundUnder(src.x, src.y), dx = g ? g.x - T0.x : 0, dz = g ? g.z - T0.z : 0;
  const v = st.variant, mag = Math.min(1, Math.hypot(ncx, ncy));
  if (v === "A") { st.tx.target = 0.17 * dx; st.tz.target = 0.17 * dz; st.yaw.target = -11 * DEG * ncx; st.pitch.target = -5 * DEG * ncy; st.dist.target = 1 - 0.04 * mag; }
  else if (v === "B") { st.tx.target = -0.12 * dx; st.tz.target = -0.12 * dz; st.yaw.target = 8 * DEG * ncx; st.pitch.target = 5 * DEG * ncy; st.dist.target = 1; }
  else { st.tx.target = 0; st.tz.target = 0; st.yaw.target = 0.09 * ncx; st.pitch.target = -0.05 * ncy; st.dist.target = 1; }
  for (const k of ["yaw", "pitch", "tx", "tz", "dist"]) { const s = st[k]; if (v === "C") { s.x += (s.target - s.x) * (1 - Math.exp(-4 * dt)); s.vel = 0; } else s.step(dt); }
  // hover: snap to the nearest landed pin's well (72 px live, a little more here); none on touch, none during a pick
  let hov = null;
  if (st.open && !st.pick && st.vis > 0.7 && st.curVis > 0.5 && st.device !== "touch") {
    let best = 84;
    for (const p of PINS) { if (!p.scr || st.t < p.landAt + 0.15) continue; const d = Math.hypot(p.scr.x - st.cx.x, wellY(p) - st.cy.x); if (d < best) { best = d; hov = p; } }
  }
  if (st.forceHov !== undefined) hov = st.forceHov;
  if (hov !== st.hov) {
    if (hov) { if (!st.card) { st.cardPopAt = st.t; st.cardSX.set(0.3).target = 1; st.cardSY.set(1.55).target = 1; st.cardX.set(70).target = 0; } else if (st.card !== hov) st.cardSwapAt = st.t; st.card = hov; st.cardHideAt = -99; }
    else st.cardHideAt = st.t + 0.55;
    st.hov = hov; st.hovSince = st.t;
  }
  if (st.pick) st.card = st.pick;
  for (const p of PINS) {
    p.hovE.target = st.hov === p || st.pick === p ? 1 : 0; p.hovE.step(dt); p.sq.step(dt);
    p.dim.target = st.pick && st.pick !== p ? 1 : 0; p.dim.step(dt);
    if (p.deadUntil !== null && st.t >= p.deadUntil) { p.deadUntil = null; p.popAt = st.t; p.sq.vel = -8; }
  }
  if (st.cardHideAt > 0 && st.t >= st.cardHideAt && !st.hov && !st.pick) st.card = null;
  st.cardSX.step(dt); st.cardSY.step(dt); st.cardX.step(dt);
  st.xHov.target = st.open && st.device !== "touch" && st.curVis > 0.5 && Math.hypot(st.cx.x - 1768, st.cy.x - 153) < 62 ? 1 : 0; st.xHov.step(dt);
  // the pick: the well fills over the live 0.75 s charge, then the camera hands over to the flight
  if (st.pick && st.open && st.t - st.pickAt >= CHARGE) A.close(true);
}

// --------------------------------------------------------------------------------------------------------------- render
let cardShown = null, cardKey = "";
function setCard(p) {
  cardShown = p; const r = R.cardInner;
  if (!p) { r.innerHTML = ""; return; }
  const kg = st.device === "pad" ? p.pad : p.key;
  const key = st.device === "touch" || !kg ? "" : `<div class="tp-key">${keyGlyph(kg)}</div>`;
  const act = st.device === "touch" ? "Tap to Super Jump" : !kg ? "A · Super Jump" : "Super Jump";
  if (p.base) {
    r.innerHTML = `<div class="tp-well tp-av">${HOME}</div>
      <div class="tp-cname">Base</div><div class="tp-chip" style="background:#1f6b3a;color:#c8ffd9">SAFE</div>
      <div class="tp-sec" style="top:112px">YOUR TEAM'S SPAWN</div>
      <div class="tp-row" style="top:146px;font-size:22px;line-height:30px;color:#c9c3e8;white-space:normal;width:270px">Always open.<br>Lands you back on the<br>spawn balcony.</div>
      <div class="tp-foot">${key}<span>${act}</span></div>`;
    return;
  }
  const dead = p.deadUntil !== null && p.deadUntil > st.t;
  const chip = dead ? `<div class="tp-chip">SPLATTED</div>` : p.combat ? `<div class="tp-chip" style="background:#6b1f2a;color:#ffd0d6">IN COMBAT</div>` : `<div class="tp-chip" style="background:#1f6b3a;color:#c8ffd9">SAFE</div>`;
  const rows = p.guns.map((gname, i) => `<div class="tp-row" style="top:${152 + i * 64}px"><div class="tp-gun"><img src="${asset("guns/" + gname + ".png")}"></div><b>${GUN[gname]}</b><small>${SLOT[i]}</small></div>`).join("");
  const hpCol = p.hp > 0.5 ? "#54d66b" : p.hp > 0.25 ? "#ffc23d" : RED;
  r.innerHTML = `<div class="tp-well tp-av"><img src="${asset(p.av)}"${dead ? ' style="filter:grayscale(1) brightness(0.6)"' : ""}></div>
    <div class="tp-cname">${p.name}</div>${chip}<div class="tp-kda">${p.kda}</div>
    <div class="tp-hp"><i style="width:${dead ? 0 : Math.round(p.hp * 100)}%;background:${hpCol}"></i></div>
    <div class="tp-sec">LOADOUT</div>${rows}
    <div class="tp-foot"${dead ? ' style="opacity:0.45"' : ""}>${dead ? "" : key}<span>${dead ? "Respawning…" : act}</span></div>`;
}
function render() {
  const t = st.t, vis = st.vis, lk = st.lookE.v;
  let craneYaw = 0, cranePitch = 0, craneDist = 0, stageA = 1;
  if (st.open) {
    const u = K.clamp((t - st.openAt) / 0.85, 0, 1), e = 1 - K.outBack(u, 1.15);
    craneYaw = -24 * DEG * e; cranePitch = 18 * DEG * e; craneDist = 0.85 * e; stageA = st.visFrom > 0.5 ? 1 : K.clamp((t - st.openAt) / 0.2, 0, 1);
  } else {
    const u = K.clamp((t - st.closeAt) / (st.closeFast ? 0.32 : 0.4), 0, 1), e = K.inCubic(u);
    craneYaw = 14 * DEG * e; cranePitch = 16 * DEG * e; craneDist = 0.7 * e; stageA = 1 - u * u;
  }
  const T = new THREE.Vector3(T0.x + st.tx.x, 0, T0.z + st.tz.x);
  pose(cam, T, FIT.d * (st.dist.x + craneDist), st.yaw.x + craneYaw, DIO_PITCH + st.pitch.x + cranePitch);
  const shown = vis > 0.002;
  U.look.value = lk; U.time.value = t; U.shadow.opacity = lk * 0.9;
  R.gl.style.opacity = shown ? stageA.toFixed(3) : "0";
  if (shown) renderer.render(scene, cam);
  // backdrop: look A covers the match with the overhead view; look B blurs it behind the floating stage
  R.bg.style.filter = `blur(${f1(16 * vis * lk)}px) brightness(${(1 - 0.3 * vis * lk).toFixed(3)}) saturate(${(1 - 0.3 * vis * lk).toFixed(3)})`;
  R.bg.style.transform = `scale(${(1 + 0.05 * vis).toFixed(4)})`;
  R.vig.style.opacity = (vis * (0.55 + 0.45 * lk)).toFixed(3);
  const band = (vis * (1 - lk)).toFixed(3);
  R.bandT.style.opacity = band; R.bandB.style.opacity = band;
  R.ui.style.display = shown ? "" : "none"; R.svg.style.display = shown ? "" : "none";
  const ageO = st.open ? t - st.openAt : 99, ageC = st.open ? -1 : t - st.closeAt;
  const out = !st.open ? K.clamp(ageC / 0.22, 0, 1) : 0;
  // title stamp + description (the respawn line while you're splatted)
  {
    const L = K.land(ageO - 0.12, K.Presets.Stamp, 3);
    R.title.style.opacity = (L.a * (1 - out)).toFixed(3);
    R.title.style.transform = `translateY(${f1(-30 * out)}px) rotate(${f1(-7.54 + L.r)}deg) scale(${(L.s * (1 - 0.1 * out)).toFixed(3)})`;
    const d = K.outCubic(K.clamp((ageO - 0.3) / 0.28, 0, 1));
    R.desc.style.opacity = (d * (1 - out)).toFixed(3);
    R.desc.style.transform = `translateY(${f1(16 * (1 - d) - 20 * out)}px)`;
    const line = st.youDead !== null ? (st.youDead > t ? `Respawn in ${Math.ceil(st.youDead - t)}` : "Respawning...") : "Team Deathmatch";
    if (R.desc.textContent !== line) R.desc.textContent = line;
    R.version.style.opacity = (K.clamp((ageO - 0.2) / 0.3, 0, 1) * (1 - out)).toFixed(3);
  }
  // X well: pops in; hover = ink rim, tilt, two ooze drips; press = squash
  {
    const L = K.land(ageO - 0.24, K.Presets.Dot, 2.4), h = st.xHov.v, pr = K.press(t - st.xPressAt, 1);
    R.close.style.opacity = (L.a * (1 - out)).toFixed(3);
    R.close.style.transform = `rotate(${f1(-8 * h)}deg) scale(${(L.s * (1 + 0.08 * h) * pr * (1 - out)).toFixed(3)})`;
    R.closeWell.style.boxShadow = `0 0 0 3px #0a0712${h > 0.01 ? `, 0 0 0 ${f1(3 + 6 * h)}px ${INK}` : ""}`;
    R.closeDrips.forEach((d, i) => {
      const len = h * (i ? 24 : 36) * (0.85 + 0.15 * Math.sin(t * 5 + i * 2));
      d.style.left = `${i ? 60 : 28}px`; d.style.top = `${i ? 80 : 84}px`; d.style.width = `${i ? 14 : 17}px`; d.style.height = `${f1(18 + len)}px`;
      d.style.opacity = h > 0.02 ? "1" : "0";
    });
    const badge = st.device === "kbm" ? "M" : st.device === "pad" ? "VIEW" : "";
    R.badge.style.display = badge ? "" : "none";
    if (R.badgeKey.textContent !== badge) R.badgeKey.textContent = badge;
  }
  // YOU: an arrow on the stage (hidden while you're splatted: arcs start at Base then)
  const gy = groundAt(YOU.at[0], YOU.at[1]);
  const you = project(YOU.at[0], gy + 0.2, YOU.at[1], {});
  {
    const L = K.land(ageO - 0.3, K.Presets.Dot, 2.4);
    const ah = project(YOU.at[0] + Math.sin(YOU.face) * 3, gy + 0.2, YOU.at[1] + Math.cos(YOU.face) * 3, {});
    const ang = Math.atan2(ah.y - you.y, ah.x - you.x) * (180 / Math.PI) + 90;
    R.you.style.transform = `translate(${f1(you.x)}px, ${f1(you.y)}px)`;
    R.you.style.opacity = st.youDead !== null ? "0" : (L.a * (1 - out)).toFixed(3);
    R.youArrow.style.transform = `rotate(${f1(ang)}deg) scale(${(L.s * (1 - out)).toFixed(3)})`;
  }
  // markers
  for (const [i, p] of PINS.entries()) {
    const pg = groundAt(p.at[0], p.at[1]);
    p.scr = project(p.at[0], pg + 0.1, p.at[1], p.scr || {});
    const la = t - p.landAt;
    const fall = st.open ? K.clamp(la / 0.22, 0, 1) : 1;
    if (st.open && la >= 0 && !p._landed) { p._landed = true; if (la < 0.1) { p.sq.x = 0.7; p.sq.vel = 0; } }
    if (!st.open || la < 0) p._landed = false;
    const yDrop = st.open ? -150 * (1 - fall * fall) : 0;
    const vis0 = st.open ? K.clamp(la / 0.06, 0, 1) : 1;
    const outP = !st.open ? K.clamp((ageC - i * 0.03) / 0.18, 0, 1) : 0;
    const h = p.hovE.v, dead = p.deadUntil !== null && p.deadUntil > t;
    const sa = t - p.shakeAt, sh = sa < 0.34 ? 10 * Math.sin(sa * 62) * (1 - sa / 0.34) : 0;
    const pop = K.punch(t - p.popAt, 1.2, 1.4);
    const bob = st.open ? 3 * Math.sin(t * 2.2 + i * 1.7) : 0;
    const sqy = p.sq.x, sqx = 1 / Math.sqrt(Math.max(0.3, sqy));
    const s = PIN_SCALE * (1 + 0.13 * h) * pop * (1 - outP) * (outP > 0 ? 1 + 0.25 * Math.sin(outP * Math.PI) : 1);
    p.el.style.transform = `translate(${f1(p.scr.x + sh)}px, ${f1(p.scr.y)}px)`;
    p.el.style.opacity = (vis0 * (1 - outP) * (1 - 0.55 * p.dim.v) * (dead ? 0.85 : 1)).toFixed(3);
    p.el.style.zIndex = String(Math.round(p.scr.y) + (h > 0.5 ? 2000 : 0));
    p.body.style.transform = `translateY(${f1(yDrop + bob * (1 - h))}px) scale(${(s * sqx).toFixed(3)}, ${(s * sqy).toFixed(3)})`;
    p.stem.style.transform = `scaleY(${K.clamp(fall * 1.2 - 0.2, 0, 1).toFixed(3)})`;
    const kl = K.land(la - 0.05, K.Presets.Dot, 2);
    const kg = st.device === "touch" ? "" : st.device === "pad" ? p.pad : p.key;
    p.keyEl.style.display = kg ? "" : "none";
    if (p.keyEl.dataset.k !== kg) { p.keyEl.dataset.k = kg; p.keyEl.innerHTML = keyGlyph(kg); }
    p.keyEl.style.transform = `translateY(${f1(-7 * h)}px) scale(${(st.open ? kl.s : 1).toFixed(3)})`;
    p.keyEl.style.background = sa < 0.5 ? "linear-gradient(180deg,#ff8a8a,#e04848)" : "";
    p.nameEl.style.opacity = (st.open ? K.clamp((la - 0.1) / 0.2, 0, 1) : 1).toFixed(3);
    p.nameEl.style.transform = `translateY(${f1(-5 * h)}px) scale(${(1 + 0.05 * h).toFixed(3)})`;
    if (p.img) p.img.style.filter = dead ? "grayscale(1) brightness(0.55)" : "";
    p.count.style.opacity = dead ? "1" : "0";
    if (dead) { const c = String(Math.ceil(p.deadUntil - t)); if (p.count.textContent !== c) p.count.textContent = c; }
    const pulse = (t * 1.4) % 1;
    if (p.combat && !dead) { p.hring.style.opacity = (0.9 * (1 - pulse)).toFixed(3); p.hring.style.borderColor = RED; p.hring.style.transform = `scale(${(0.9 + 0.35 * pulse).toFixed(3)})`; }
    else { p.hring.style.opacity = (h * 0.95).toFixed(3); p.hring.style.borderColor = INK; p.hring.style.transform = `scale(${(0.92 + 0.08 * h).toFixed(3)})`; }
    p.tag.style.opacity = p.planned && st.youDead !== null ? "1" : "0";
    // pick: the well floods with team ink over the charge (the ability-cooldown liquid look)
    const pk = st.pick === p ? K.clamp((t - st.pickAt) / CHARGE, 0, 1) : 0;
    if (pk > 0) {
      const lvl = 100 - 104 * K.inOutSine(pk), ph = t * 9;
      let d = `M0 100 L0 ${f1(lvl)}`;
      for (let x = 0; x <= 100; x += 10) d += ` L${x} ${f1(lvl + 4 * Math.sin(ph + x * 0.09))}`;
      p.liqPath.setAttribute("d", d + " L100 100 Z"); p.liqShine.setAttribute("d", `M22 ${f1(lvl + 12)} q8 -4 16 0`);
      p.liq.style.display = "";
    } else p.liq.style.display = "none";
    // ground splat on landing, drying to a dot that stays (white for Base)
    const ga = t - p.landAt;
    let ss = 0, so = 0;
    if (st.open && ga >= 0) { const b = K.land(ga, K.Presets.Splat, 2.2); ss = b.s * (ga > 0.55 ? K.lerp(1, 0.42, K.outCubic(K.clamp((ga - 0.55) / 0.35, 0, 1))) : 1); so = b.a * 0.9; }
    else if (!st.open) { ss = 0.42 * (1 - outP); so = 0.9 * (1 - outP); }
    if (p.popAt > 0 && t - p.popAt < 0.6) { const b = K.burst(t - p.popAt, 1.6); ss = Math.max(ss, b.s * 1.1); so = Math.max(so, b.a); }
    p.splat.setAttribute("transform", `translate(${f1(p.scr.x)} ${f1(p.scr.y)}) scale(${(ss * PIN_SCALE).toFixed(3)} ${(ss * PIN_SCALE * 0.55).toFixed(3)})`);
    p.splat.setAttribute("opacity", (so * vis).toFixed(3));
    const rp = (t * 1.2) % 1;
    p.ring.setAttribute("cx", f1(p.scr.x)); p.ring.setAttribute("cy", f1(p.scr.y));
    p.ring.setAttribute("rx", f1((28 + 22 * rp) * PIN_SCALE * 1.2)); p.ring.setAttribute("ry", f1((28 + 22 * rp) * PIN_SCALE * 0.66));
    p.ring.setAttribute("opacity", (h * (1 - rp) * 0.9).toFixed(3));
  }
  // jump arc: YOU (or Base while you're splatted) -> the hovered / picked pin
  const tgt = st.pick || st.hov;
  const from = st.youDead !== null ? BASE.scr : you;
  if (tgt && !(st.youDead !== null && tgt.base) && st.open && !(tgt.deadUntil !== null && tgt.deadUntil > t)) {
    const x0 = from.x, y0 = from.y, x1 = tgt.scr.x, y1 = tgt.scr.y, c = lobCtl(x0, y0, x1, y1);
    const u = K.outCubic(K.clamp((t - st.hovSince) / 0.22, 0, 1));
    const ex = q(x0, c.x, x1, u), ey = q(y0, c.y, y1, u);
    const d = `M${f1(x0)},${f1(y0)} Q${f1(K.lerp(x0, c.x, u))},${f1(K.lerp(y0, c.y, u))} ${f1(ex)},${f1(ey)}`;
    for (const pth of [R.arcOut, R.arcInk, R.arcDot]) pth.setAttribute("d", d);
    const pk = st.pick ? K.clamp((t - st.pickAt) / CHARGE, 0, 1) : 0;
    R.arcInk.setAttribute("stroke-width", f1(10 + 8 * pk));
    R.arcInk.setAttribute("stroke", tgt.combat ? RED : INK);
    R.arcDot.setAttribute("stroke-dashoffset", f1(-t * 70));
    R.arcDot.setAttribute("opacity", (1 - pk).toFixed(3));
    R.gArc.style.display = "";
    const lp = (t * 1.6) % 1;
    R.landOut.setAttribute("cx", f1(x1)); R.landOut.setAttribute("cy", f1(y1)); R.landOut.setAttribute("rx", f1(30 + 16 * lp)); R.landOut.setAttribute("ry", f1((30 + 16 * lp) * 0.55)); R.landOut.setAttribute("opacity", (u * (1 - lp)).toFixed(3));
    R.landIn.setAttribute("cx", f1(x1)); R.landIn.setAttribute("cy", f1(y1)); R.landIn.setAttribute("rx", f1(22 + 20 * pk)); R.landIn.setAttribute("ry", f1((22 + 20 * pk) * 0.55)); R.landIn.setAttribute("opacity", (u * (0.45 + 0.4 * pk)).toFixed(3));
    R.landIn.setAttribute("fill", tgt.combat ? RED : INK);
    R.blobs.forEach((b, i) => {
      const bu = st.pick ? K.clamp((t - st.pickAt - 0.1 - i * 0.1) / 0.5, 0, 1) : 0;
      b.setAttribute("opacity", bu > 0 && bu < 1 ? "1" : "0");
      b.setAttribute("cx", f1(q(x0, c.x, x1, bu))); b.setAttribute("cy", f1(q(y0, c.y, y1, bu))); b.setAttribute("r", f1(9 + 5 * Math.sin(bu * Math.PI)));
    });
  } else R.gArc.style.display = "none";
  // teammate card in the Weapons frame: jelly pop, squash-swap, ooze drips, squash out
  {
    const p = st.card;
    const key = p ? st.device + (p.deadUntil !== null && p.deadUntil > t ? "d" : "") + (p.combat ? "c" : "") : "";
    if (p !== cardShown || key !== cardKey) { setCard(p); cardKey = key; }
    const hideU = st.cardHideAt > 0 && !st.hov && !st.pick ? K.clamp((t - st.cardHideAt + 0.2) / 0.2, 0, 1) : 0;
    const sw = K.press(t - st.cardSwapAt, 0.9);
    const outC = !st.open ? K.clamp(ageC / 0.2, 0, 1) : 0;
    const sx = st.cardSX.x * sw * (1 + 0.2 * hideU), sy = st.cardSY.x * sw * (1 - 0.8 * hideU) * (1 - 0.7 * outC);
    R.card.style.display = SHOW_CARD && p && (st.open || outC < 1) ? "" : "none";
    R.card.style.opacity = (K.clamp((t - st.cardPopAt) / 0.08, 0, 1) * (1 - hideU) * (1 - outC)).toFixed(3);
    R.card.style.transform = `translateX(${f1(st.cardX.x)}px) scale(${sx.toFixed(3)}, ${sy.toFixed(3)})`;
    R.cardInner.style.opacity = (t - st.cardSwapAt < 0.12 ? K.clamp((t - st.cardSwapAt) / 0.12, 0.25, 1) : 1).toFixed(3);
    R.drips.forEach((d, i) => {
      const per = 1.9, ph = (t - st.cardPopAt + i * 0.63) % per, x = +d.dataset.x;
      const len = ph < 1.1 ? 8 + 30 * K.outCubic(K.clamp(ph / 1.1, 0, 1)) : K.lerp(38, 10, K.clamp((ph - 1.1) / 0.25, 0, 1));
      d.style.left = `${x}px`; d.style.top = "404px"; d.style.height = `${f1(len)}px`; d.style.width = "18px";
      const f = R.dropsFall[i], fa = ph - 1.1;
      if (fa > 0 && fa < 0.5) { f.style.display = ""; f.style.left = `${x}px`; f.style.top = `${f1(404 + 30 + 1500 * fa * fa)}px`; f.style.width = "18px"; f.style.height = "18px"; f.style.borderRadius = "50%"; f.style.opacity = (1 - K.clamp((fa - 0.3) / 0.2, 0, 1)).toFixed(3); }
      else f.style.display = "none";
    });
  }
  // cursor ring + trail: locks onto the hovered marker's well (or the X) as a dashed team-ink ring
  {
    const lockP = st.hov, hk = lockP ? lockP.hovE.v : 0, xk = st.xHov.v, lkk = Math.max(hk, xk);
    const wx = lockP ? lockP.scr.x : xk > 0 ? 1768 : st.cx.x, wy = lockP ? wellY(lockP, hk) : xk > 0 ? 153 : st.cy.x;
    const x = K.lerp(st.cx.x, wx, lkk * 0.85), y = K.lerp(st.cy.x, wy, lkk * 0.85);
    const r = K.lerp(24, xk > hk ? 64 : 56, lkk) * K.press(t - st.clickAt, 0.8);
    const cv = st.curVis * vis * (st.device === "touch" ? 0 : 1);
    R.cur.setAttribute("transform", `translate(${f1(x)} ${f1(y)}) rotate(${f1(t * 60)})`);
    for (const c of [R.curOut, R.curRing, R.curDash]) c.setAttribute("r", f1(r));
    R.curOut.setAttribute("opacity", (1 - lkk * 0.6).toFixed(3));
    R.curRing.setAttribute("opacity", (1 - lkk).toFixed(3)); R.curDash.setAttribute("opacity", lkk.toFixed(3)); R.curDot.setAttribute("opacity", (1 - lkk).toFixed(3));
    R.cur.setAttribute("opacity", cv.toFixed(3));
    R.trail.forEach((c, i) => {
      const p = st.trail[i]; if (!p) { c.setAttribute("opacity", "0"); return; }
      const sp = Math.hypot(p[0] - st.cx.x, p[1] - st.cy.x);
      c.setAttribute("cx", f1(p[0])); c.setAttribute("cy", f1(p[1])); c.setAttribute("r", f1(11 - i * 0.9));
      c.setAttribute("opacity", (cv * (1 - lkk) * K.clamp(sp / 60, 0, 1) * 0.5 * (1 - i / 10)).toFixed(3));
    });
    R.finger.style.opacity = (st.device === "touch" ? st.fingerA * vis : 0).toFixed(3);
    R.finger.style.transform = `translate(${f1(st.cx.x)}px, ${f1(st.cy.x)}px) scale(${st.touchDown ? "0.9" : "1.1"})`;
  }
  // toast over a refused (splatted) pin
  {
    const a = t - st.toastAt, p = st.toastPin;
    if (p && a < 1.3) {
      R.toast.textContent = p.deadUntil !== null && p.deadUntil > t ? `Respawning in ${Math.ceil(p.deadUntil - t)}` : "Back in!";
      R.toast.style.opacity = (K.clamp(a / 0.1, 0, 1) * (1 - K.clamp((a - 1.0) / 0.3, 0, 1))).toFixed(3);
      R.toast.style.left = `${f1(p.scr.x)}px`; R.toast.style.top = `${f1(p.scr.y - 250 * PIN_SCALE - 12 * K.outCubic(K.clamp(a / 0.25, 0, 1)))}px`;
    } else R.toast.style.opacity = "0";
  }
  // captions, input chip, look tag (recordings)
  {
    const c = st.capOn ? st.captions.find((c2) => t >= c2[0] && t < c2[1]) : null;
    if (c) {
      if (R.cap.dataset.k !== c[2]) { R.cap.dataset.k = c[2]; R.cap.innerHTML = (c[3] ? `<span class="tp-n">${c[3]}</span>` : "") + `<span>${c[2]}</span>`; }
      R.cap.style.opacity = (K.clamp((t - c[0]) / 0.2, 0, 1) * K.clamp((c[1] - t) / 0.2, 0, 1)).toFixed(3);
    } else R.cap.style.opacity = "0";
    const ic = st.capOn ? st.inputs.find((c2) => t >= c2[0] && t < c2[1]) : null;
    if (ic) { if (R.input.dataset.k !== ic[2]) { R.input.dataset.k = ic[2]; R.input.innerHTML = ic[2]; } R.input.style.opacity = (K.clamp((t - ic[0]) / 0.12, 0, 1) * K.clamp((ic[1] - t) / 0.15, 0, 1)).toFixed(3); }
    else R.input.style.opacity = "0";
    const tag = st.lookTagOn ? (st.look === "A" ? "★ Look A · real stage" : "Look B · floating miniature") : "";
    if (R.lookTag.textContent !== tag) R.lookTag.textContent = tag;
    R.lookTag.style.opacity = tag ? "1" : "0";
  }
}

// ---------------------------------------------------------------------------------------------------------------- demos
const pinAt = (id, dx = 0, dy = 0) => () => { const p = byId(id); return { x: p.scr.x + dx, y: wellY(p) + dy }; };
const pt = (x, y) => ({ x, y });
const settled = () => { A.open(); st.openAt = -2; st.visFrom = 0; for (const p of PINS) p.landAt = -1; st.curVis = 1; };
const KEY = (k, extra = "") => `<div class="tp-key${k.length > 1 ? " tp-wide" : ""}">${keyGlyph(k)}</div>${extra}`;
const MOUSE = (txt) => `<svg width="34" height="46" viewBox="0 0 34 46"><rect x="3" y="3" width="28" height="40" rx="14" fill="#fff" stroke="#0a0712" stroke-width="3"/><path d="M3 18 H31 M17 3 V18" stroke="#0a0712" stroke-width="3"/><path d="M5 17 V12 a12 12 0 0 1 12 -9 V17 Z" fill="${INK}"/></svg>${txt}`;
const STICK = `<svg width="44" height="44" viewBox="0 0 44 44"><circle cx="22" cy="22" r="19" fill="#2b2547" stroke="#0a0712" stroke-width="3"/><circle cx="26" cy="18" r="11" fill="#fff" stroke="#0a0712" stroke-width="3"/></svg>`;
const DEMOS = {
  open: {
    dur: 9,
    setup() { st.curVis = 0; },
    ev: [[0.9, () => A.open()], [2.5, () => { st.curVis = 1; st.cx.set(1300); st.cy.set(720); st.curTarget = pt(1420, 430); }], [3.6, () => (st.curTarget = pt(1250, 290))], [4.7, () => (st.curTarget = pt(1768, 153))], [5.8, () => { st.clickAt = st.t; A.clickX(); }], [7.0, () => A.open()], [7.95, () => A.close()]],
    cap: [[0, 0.85, "In a match. <em>Tap M</em>: the map opens and stays open.", "1"], [0.9, 2.45, "The stage swings up, the title stamps in, the X pops, the markers drop onto their teammates with a small ink splat.", "1"], [2.5, 4.65, "Idle: markers bob gently. YOU shows where you stand and which way you face.", "1"], [4.7, 5.75, "Hover the <em>X</em>: an ink rim, a tilt and two ooze drips.", "2"], [5.8, 6.95, "Click X (or tap M / VIEW again): the markers pop off and the camera drops back.", "2"], [7.0, 9, "<em>Hold M</em> to peek, as today: letting go closes it.", "3"]],
    inp: [[0.75, 1.4, KEY("M", "Tap")], [5.7, 6.2, MOUSE("Click")], [6.9, 7.95, KEY("M", "Hold")]],
  },
  cursor: {
    dur: 12.5,
    setup() { settled(); st.cx.set(W / 2); st.cy.set(H / 2); },
    ev: [[0.3, () => (st.curTarget = pt(330, 260))], [1.5, () => (st.curTarget = pt(1540, 250))], [2.8, () => (st.curTarget = pt(1600, 900))], [4.1, () => (st.curTarget = pt(330, 880))], [5.3, () => (st.curTarget = () => ({ x: W / 2 + 420 * Math.cos((st.t - 5.3) * 2.4), y: H / 2 + 260 * Math.sin((st.t - 5.3) * 2.4) }))], [7.6, () => (st.curTarget = pt(W / 2, H / 2))],
      [8.0, () => { st.variant = "B"; st.curTarget = pt(360, 300); }], [8.9, () => (st.curTarget = pt(1560, 860))], [9.8, () => (st.curTarget = pt(W / 2, H / 2))],
      [10.2, () => { st.variant = "C"; st.curTarget = pt(360, 300); }], [11.1, () => (st.curTarget = pt(1560, 860))], [11.9, () => (st.curTarget = pt(W / 2, H / 2))]],
    cap: [[0, 7.9, "<em>★ A · Look-to</em> (like your clip): the stage turns toward the cursor and drifts so that spot comes toward the middle, with a soft spring lag.", "A"], [8.0, 10.1, "<em>B · Follow</em>: the stage slides along with the cursor instead (a card-tilt feel).", "B"], [10.2, 12.5, "<em>C · Today</em>: the live map only leans ±5°, no slide.", "C"]],
    inp: [[0.2, 7.8, MOUSE("Move")], [8.0, 12.3, MOUSE("Move")]],
  },
  pick: {
    dur: 10.6,
    setup() { settled(); st.cx.set(W / 2 - 100); st.cy.set(H / 2 + 120); byId("T3").combat = true; },
    ev: [[0.5, () => (st.curTarget = pinAt("T2", -30, 20))], [2.5, () => (st.curTarget = pinAt("T1", 30, 10))], [4.4, () => (st.curTarget = pinAt("T3", -20, 10))], [6.4, () => (st.curTarget = pinAt("T1", 0, 0))], [7.7, () => { st.clickAt = st.t; A.pick(byId("T1")); }]],
    cap: [[0, 2.4, "Hover a teammate: the marker grows, a ring locks on, and the ink jump arc draws from you.", "1"], [2.5, 4.3, "Another teammate: the arc swings over to them.", "1"], [4.4, 6.3, "wild_spark is <em>in combat</em>: red pulse, red arc and landing ring (a risky landing).", "2"], [6.4, 7.6, "Back to theRealSanti…", "3"], [7.7, 10.6, "Click or press <em>1</em>: the well fills with ink over the 0.75 s charge, ink runs down the arc, then the camera hands over to the flight.", "3"]],
    inp: [[7.6, 8.2, MOUSE("Click")]],
  },
  states: {
    dur: 12.4,
    setup() { settled(); st.cx.set(W / 2); st.cy.set(H / 2 + 100); byId("T2").deadUntil = 5.2; byId("T3").combat = true; },
    ev: [[0.4, () => (st.curTarget = pinAt("T2", 20, 20))], [2.0, () => { st.clickAt = st.t; A.pick(byId("T2")); }], [3.6, () => (st.curTarget = pinAt("T2", 0, 0))], [6.2, () => (st.curTarget = pinAt("B", 20, 10))], [7.6, () => { st.youDead = 12.2; st.curTarget = pinAt("T3", 10, 10); }], [8.8, () => { st.clickAt = st.t; A.pick(byId("T3")); }], [9.8, () => (st.curTarget = pinAt("T1", 10, 10))], [10.7, () => { st.clickAt = st.t; A.pick(byId("T1")); }]],
    cap: [[0, 1.95, "cosmicfox is <em>splatted</em>: greyed well with a countdown, no arc.", "1"], [2.0, 3.5, "Picking them is refused: the marker shakes and says when they're back.", "1"], [3.6, 6.1, "At 0 they pop back in with a small ink splat and can be picked again.", "1"], [6.2, 7.5, "<em>Base</em> (key 0) is always safe.", "2"], [7.6, 12.4, "When <em>you</em> are splatted the map plans your jump: the line counts down, arcs start at Base, the pick is tagged ON RESPAWN.", "3"]],
    inp: [[1.9, 2.5, MOUSE("Click")], [8.7, 9.3, MOUSE("Click")], [10.6, 11.2, MOUSE("Click")]],
  },
  devices: {
    dur: 11.6,
    setup() { settled(); st.cx.set(W * 0.5); st.cy.set(H * 0.62); st.device = "pad"; st.cx.k = st.cy.k = 30; st.cx.c = st.cy.c = 10.5; },
    ev: [[0.4, () => (st.curTarget = pinAt("T3", 0, 0))], [1.9, () => (st.curTarget = pinAt("T4", 0, 0))], [3.0, () => (st.curTarget = pinAt("T1", 0, 0))], [4.1, () => { st.clickAt = st.t; A.close(); }],
      [5.0, () => { st.device = "touch"; st.cx.k = st.cy.k = 70; st.cx.c = st.cy.c = 16.5; st.cx.set(1100); st.cy.set(560); A.open(); }],
      [6.1, () => { st.touchDown = true; st.fingerA = 1; st.curTarget = pt(1500, 420); }], [7.4, () => { st.curTarget = pt(520, 760); }], [8.6, () => { st.touchDown = false; st.fingerA = 0; }],
      [9.3, () => { st.fingerA = 1; st.curTarget = null; const p = byId("T2"); st.cx.set(p.scr.x); st.cy.set(wellY(p)); st.forceHov = p; }], [9.75, () => { st.fingerA = 0; A.pick(byId("T2")); }]],
    cap: [[0, 4.05, "<em>Gamepad</em>: the right stick moves the same cursor (it snaps to markers). Key caps turn into the d-pad (pins 4+ have none: stick + A). The X shows VIEW.", "1"], [4.1, 4.95, "VIEW again closes.", "1"], [5.0, 9.2, "<em>Touch</em>: no key caps or badge. Drag to swing the stage around; let go and it settles back.", "2"], [9.3, 11.6, "Tap a marker to Super Jump.", "2"]],
    inp: [[0.3, 4.0, `${STICK}Right stick`], [4.0, 4.7, `<div class="tp-key tp-wide">VIEW</div>Press`], [6.1, 8.6, "Drag"], [9.3, 9.9, "Tap"]],
  },
  looks: {
    dur: 11,
    setup() { settled(); st.lookTagOn = true; st.cx.set(W / 2); st.cy.set(H / 2); },
    ev: [[0.3, () => (st.curTarget = pt(420, 330))], [1.6, () => (st.curTarget = pinAt("T1", 10, 10))], [3.0, () => (st.curTarget = pt(1450, 860))], [4.3, () => (st.curTarget = pt(W / 2, H / 2))],
      [5.0, () => { st.look = "B"; }], [5.6, () => (st.curTarget = pt(420, 330))], [6.9, () => (st.curTarget = pinAt("T1", 10, 10))], [8.3, () => (st.curTarget = pt(1450, 860))], [9.6, () => (st.curTarget = pt(W / 2, H / 2))]],
    cap: [[0, 4.9, "<em>★ Look A</em>: today's real stage from above, with the real ink, teammates and landing columns. The edges darken (Roblox can't blur the world and keep the stage sharp).", "A"], [5.0, 11, "<em>Look B</em>, like your clip: a floating white miniature over the blurred match. It needs a copy of each map in a ViewportFrame, and its ink needs EditableImage (blocked in this place today).", "B"]],
    inp: [],
  },
};

// -------------------------------------------------------------------------------------------------------------- driving
let clockDemo = null;
function startDemo(name, captions) {
  fresh();
  clockDemo = DEMOS[name]; st.demoName = name; st.capOn = captions !== false;
  st.events = (clockDemo.ev || []).map((e) => [e[0], e[1]]); st.captions = clockDemo.cap || []; st.inputs = clockDemo.inp || [];
  if (clockDemo.setup) clockDemo.setup();
  render();
}
function runTo(t) {
  if (!clockDemo) return;
  if (t < st.t - 1e-9) startDemo(st.demoName, st.capOn);
  let n = 0;
  while (st.t < t - 1e-9) { step(Math.min(STEP, t - st.t)); if (++n % 4 === 0) render(); }
  render();
}

// live mode (the published page): mouse = cursor, M toggles (hold = peek), 1-4 / 0 pick, click picks or closes
let liveOn = false, lastNow = 0, liveToken = 0;
function live(wrap) {
  liveOn = true; clockDemo = null; const token = ++liveToken;
  const keep = st ? { variant: st.variant, look: st.look, device: st.device } : {};
  fresh(); Object.assign(st, keep, { capOn: false, curVis: 1 }); st.lookE.v = st.look === "B" ? 1 : 0;
  st.cx.k = st.cy.k = 900; st.cx.c = st.cy.c = 60;
  A.open();
  const pos = (e) => { const r = wrap.getBoundingClientRect(); return { x: ((e.clientX - r.left) / r.width) * W, y: ((e.clientY - r.top) / r.height) * H }; };
  let mDown = -1;
  wrap.onpointermove = (e) => { st.curTarget = pos(e); };
  wrap.onpointerleave = () => { st.curTarget = { x: W / 2, y: H / 2 }; st.touchDown = false; st.fingerA = 0; };
  wrap.onpointerdown = (e) => {
    const p = pos(e); st.curTarget = p; st.cx.set(p.x); st.cy.set(p.y); st.clickAt = st.t; st.touchDown = true; st.fingerA = 1;
    if (e.pointerType === "touch") st.device = "touch";
    if (!st.open) { A.open(); return; }
    if (Math.hypot(p.x - 1768, p.y - 153) < 62) { A.clickX(); return; }
    let best = null, bd = 95; for (const q2 of PINS) { const d = Math.hypot(q2.scr.x - p.x, wellY(q2) - p.y); if (d < bd) { bd = d; best = q2; } }
    if (best) { if (st.device === "touch") { st.forceHov = best; later(0.35, () => { st.forceHov = undefined; A.pick(best); }); } else A.pick(best); }
  };
  wrap.onpointerup = () => { st.touchDown = false; st.fingerA = 0; };
  wrap.onkeydown = (e) => {
    const k = e.key.toLowerCase();
    if (k === "m") { if (e.repeat) return; mDown = st.t; if (st.open) A.close(); else A.open(); e.preventDefault(); return; }
    const p = PINS.find((q2) => q2.key === k); if (p) { if (!st.open) A.open(); else A.pick(p); e.preventDefault(); }
  };
  wrap.onkeyup = (e) => { if (e.key.toLowerCase() === "m" && mDown >= 0 && st.t - mDown > 0.3 && st.open) A.close(); mDown = -1; };
  lastNow = performance.now();
  const loop = (now) => {
    if (!liveOn || token !== liveToken) return;
    const dt = Math.min(0.05, (now - lastNow) / 1000); lastNow = now;
    let r = dt; while (r > 1e-6) { const h = Math.min(STEP, r); step(h); r -= h; }
    if (!st.open && st.pick && st.t - st.closeAt > 1.0) { st.pick = null; A.open(); }
    render(); requestAnimationFrame(loop);
  };
  requestAnimationFrame(loop);
}

// -------------------------------------------------------------------------------------------------------------------- boot
async function boot() {
  const root = document.getElementById("stage");
  S = window.GP_STAGE || (await (await fetch("art/stage_tidewater.json")).json());
  buildDom(root);
  renderer = new THREE.WebGLRenderer({ canvas: R.gl, alpha: true, antialias: true, preserveDrawingBuffer: true });
  renderer.setPixelRatio(window.__gpRecord ? 1 : Math.min(2, window.devicePixelRatio || 1));
  renderer.setSize(W, H, false); renderer.setClearColor(0x000000, 0);
  scene = new THREE.Scene();
  cam = new THREE.PerspectiveCamera(FOV, W / H, 1, 4000); restCam = cam.clone();
  buildStage(); fit();
  fresh();
  const wrap = document.getElementById("stageWrap");
  const fitStage = () => {
    const k = wrap.clientWidth / W; R.stage.style.transform = `scale(${k})`;
    if (!window.__gpRecord && k > 0) { renderer.setPixelRatio(Math.max(0.5, Math.min(1.25, k * (window.devicePixelRatio || 1)))); renderer.setSize(W, H, false); }
  };
  new ResizeObserver(fitStage).observe(wrap); fitStage();
  await document.fonts.ready;
  await Promise.all([...document.images].map((im) => (im.complete ? 0 : new Promise((r) => { im.onload = im.onerror = r; }))));
  window.__gp = {
    demos: Object.keys(DEMOS), durations: Object.fromEntries(Object.entries(DEMOS).map(([k, v]) => [k, v.dur])),
    demo: (name, captions) => { liveOn = false; startDemo(name, captions); },
    run: (t) => runTo(t),
    still(scene2, t) {
      liveOn = false; startDemo("cursor", false); st.curVis = 0; st.curTarget = null;
      if (scene2 === "lookB") { st.look = "B"; st.lookE.v = 1; }
      runTo(t);
    },
    live: () => live(wrap),
    variant: (v) => { st.variant = v; }, look: (l) => { st.look = l; }, device: (d) => { st.device = d; cardKey = "?"; },
    state: () => ({ t: st.t, open: st.open, vis: st.vis, hov: st.hov && st.hov.id, fit: FIT, pins: PINS.map((p) => [p.id, Math.round(p.scr.x), Math.round(p.scr.y)]) }),
  };
  startDemo("cursor", false); runTo(0.01);
  window.isReady = true;
  document.dispatchEvent(new Event("tp-ready"));
}
boot();
