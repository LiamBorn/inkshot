// extras.js — the bits around the plates: the splat wipe (stand-in for the live SplatWipe), today's XP strip and LOBBY
// button (kept as they are, recreated from reference/match_end/captures/3_top5.jpg), the map-vote hand-off card, and the
// spot pins / formation gizmos for the "random place" video.
import { blobPath } from "./kit.js";
const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
const lerp = (a, b, u) => a + (b - a) * u;
const outCubic = (u) => 1 - Math.pow(1 - clamp(u, 0, 1), 3);
const inCubic = (u) => Math.pow(clamp(u, 0, 1), 3);
const outBack = (u, s = 1.7) => { u = clamp(u, 0, 1); return 1 + (s + 1) * Math.pow(u - 1, 3) + s * Math.pow(u - 1, 2); };
const NS = "http://www.w3.org/2000/svg";
function el(tag, cls, parent, txt) { const e = document.createElement(tag); if (cls) e.className = cls; if (txt !== undefined) e.textContent = txt; if (parent) parent.appendChild(e); return e; }
function sv(tag, attrs, parent) { const e = document.createElementNS(NS, tag); for (const k in attrs) e.setAttribute(k, attrs[k]); if (parent) parent.appendChild(e); return e; }

// ---- splat wipe: a big ink blob that swells over the screen and drains away (the live SplatWipe plays here)
export class Wipe {
  constructor(parent, color = "#a2f00c") {
    this.svg = sv("svg", { viewBox: "-960 -540 1920 1080", width: 1920, height: 1080, style: "position:absolute;left:0;top:0;overflow:visible;pointer-events:none" }, parent);
    this.g = sv("g", {}, this.svg);
    this.blob = sv("path", { d: blobPath(300, 7, 9, 0.18, 40), fill: color }, this.g);
    this.shade = sv("path", { d: blobPath(255, 8, 7, 0.14, 36), fill: "rgba(0,0,0,0.12)" }, this.g);
    this.drops = Array.from({ length: 9 }, (_, i) => sv("circle", { r: 26 + (i % 3) * 14, fill: color }, this.svg));
    this.svg.style.display = "none";
  }
  // k: 0 = gone, 1 = covering; coverT / openT drive it: cover swells in 0.35 s, open drains in 0.5 s
  set(t, { cover = -9, open = -9 } = {}) {
    // cover: the blob swells over the screen (0.35 s); open: it bursts past the edges and fades (0.4 s)
    let k = 0, burst = 0;
    if (t >= cover && (open < cover || t < open)) k = outCubic((t - cover) / 0.35);
    if (open >= cover && t >= open) { burst = clamp((t - open) / 0.3, 0, 1); k = burst >= 1 ? 0 : 1; }
    if (k <= 0.001) { this.svg.style.display = "none"; return; }
    this.svg.style.display = "block"; this.svg.style.opacity = (1 - burst * burst).toFixed(3);
    const s = lerp(0.05, 4.2, k) * (1 + 1.6 * outCubic(burst)); this.g.setAttribute("transform", `scale(${s.toFixed(4)}) rotate(${(k * 20 + burst * 8).toFixed(2)})`);
    this.drops.forEach((d, i) => {
      const a = (i / 9) * Math.PI * 2 + 0.4, r = lerp(80, 980, k) * (0.85 + (i % 4) * 0.08);
      d.setAttribute("cx", (Math.cos(a) * r).toFixed(1)); d.setAttribute("cy", (Math.sin(a) * r * 0.62).toFixed(1)); d.setAttribute("opacity", k < 0.95 ? 1 : 0);
    });
  }
}

// ---- today's XP strip and LOBBY button (unchanged; they come in after the plates, as today)
export class Keepers {
  constructor(parent) {
    this.xp = el("div", "f", parent); Object.assign(this.xp.style, { position: "absolute", left: "0px", top: "62px", width: "1920px", textAlign: "center", opacity: 0 });
    const l1 = el("div", "", this.xp, "+340 XP  +60 COINS"); Object.assign(l1.style, { fontSize: "44px", color: "#fff", WebkitTextStroke: "7px #0a0a12", paintOrder: "stroke fill", letterSpacing: "0.5px", filter: "drop-shadow(0 3px 0 rgba(10,10,18,0.8))" });
    const l2 = el("div", "", this.xp); Object.assign(l2.style, { marginTop: "6px", position: "relative", display: "inline-block", fontSize: "34px", letterSpacing: "0.5px", filter: "drop-shadow(0 3px 0 rgba(10,10,18,0.8))" });
    const o = el("span", "", l2, "LEVEL UP!"); Object.assign(o.style, { color: "#0a0a12", WebkitTextStroke: "7px #0a0a12" });
    const g = el("span", "", l2, "LEVEL UP!"); Object.assign(g.style, { position: "absolute", left: 0, top: 0, color: "transparent", WebkitBackgroundClip: "text", backgroundClip: "text", backgroundImage: "linear-gradient(180deg, #ffe100, #eda600)" });
    this.lobby = el("div", "f", parent, "LOBBY"); Object.assign(this.lobby.style, { position: "absolute", left: "1578px", top: "969px", width: "300px", height: "70px", boxSizing: "border-box",
      borderRadius: "16px", border: "4px solid #101018", background: "linear-gradient(180deg, #fbfbfb, #e2e2e8)", color: "#14141c", fontSize: "38px", lineHeight: "64px", textAlign: "center", opacity: 0,
      boxShadow: "0 5px 0 rgba(10,10,18,0.55)" });
  }
  set(t, at, gone) {
    const u = (t - at) / 0.35; const a = clamp(u * 2, 0, 1) * (gone !== undefined && t > gone ? 1 - clamp((t - gone) / 0.25, 0, 1) : 1);
    this.xp.style.opacity = a; this.xp.style.transform = `translateY(${lerp(-20, 0, outBack(u, 1.4)).toFixed(1)}px)`;
    this.lobby.style.opacity = a; this.lobby.style.transform = `translateY(${lerp(24, 0, outBack(u, 1.4)).toFixed(1)}px)`;
  }
}

// ---- the next screen (unchanged): the map vote
export class NextCard {
  constructor(parent, text = "Map vote (unchanged)") {
    this.e = el("div", "f", parent); Object.assign(this.e.style, { position: "absolute", left: 0, top: 0, width: "1920px", height: "1080px", background: "#15131f", opacity: 0 });
    const t = el("div", "", this.e, text); Object.assign(t.style, { position: "absolute", left: 0, width: "1920px", top: "500px", textAlign: "center", color: "rgba(255,255,255,0.85)", fontSize: "54px" });
    const s = el("div", "", this.e, "the vote and the next round start exactly as today"); Object.assign(s.style, { position: "absolute", left: 0, width: "1920px", top: "580px", textAlign: "center", color: "rgba(255,255,255,0.55)", font: "700 28px 'Avenir Next', system-ui" });
  }
  set(t, at) { this.e.style.opacity = clamp((t - at) / 0.2, 0, 1); }
}

// ---- spot pins on a top-down map + labels
export class Pins {
  constructor(parent) { this.root = el("div", "", parent); Object.assign(this.root.style, { position: "absolute", left: 0, top: 0, width: "1920px", height: "1080px" }); this.items = []; }
  clear() { this.root.innerHTML = ""; this.items = []; }
  add(label, color = "#ffcf3a") {
    const p = el("div", "f", this.root); Object.assign(p.style, { position: "absolute", width: "0px", height: "0px" });
    const dot = el("div", "", p); Object.assign(dot.style, { position: "absolute", left: "-22px", top: "-22px", width: "44px", height: "44px", borderRadius: "50%", background: color, boxShadow: "0 0 0 4px #0a0a12, 0 4px 0 4px rgba(0,0,0,0.35)" });
    const num = el("div", "", p, String(this.items.length + 1)); Object.assign(num.style, { position: "absolute", left: "-22px", top: "-22px", width: "44px", height: "44px", lineHeight: "46px", textAlign: "center", fontSize: "26px", color: "#16182a" });
    const lab = el("div", "", p, label); Object.assign(lab.style, { position: "absolute", left: "30px", top: "-19px", whiteSpace: "nowrap", fontSize: "24px", color: "#fff", WebkitTextStroke: "5px #0a0a12", paintOrder: "stroke fill" });
    const ring = el("div", "", p); Object.assign(ring.style, { position: "absolute", left: "-40px", top: "-40px", width: "80px", height: "80px", borderRadius: "50%", boxSizing: "border-box", border: "6px solid #fff", opacity: 0 });
    const it = { p, dot, num, lab, ring, color }; this.items.push(it); return it;
  }
}

// ---- the formation drawn over the view: stand points 1 / 2 / 3, the camera, sight lines (the "random place" video)
export class FormGizmo {
  constructor(parent) {
    this.svg = sv("svg", { viewBox: "0 0 1920 1080", width: 1920, height: 1080, style: "position:absolute;left:0;top:0;overflow:visible;pointer-events:none;opacity:0" }, parent);
    this.lines = [0, 1, 2].map(() => sv("line", { stroke: "#35d6ff", "stroke-width": 4, "stroke-dasharray": "10 8", "stroke-linecap": "round" }, this.svg));
    const cols = ["#ffd23f", "#e6e6f0", "#d8913a"];
    this.pts = cols.map((c, i) => { const g = sv("g", {}, this.svg); sv("circle", { r: 17, fill: c, stroke: "#0a0a12", "stroke-width": 4 }, g); const t = sv("text", { y: 7, "text-anchor": "middle", "font-size": 21, fill: "#16182a", "font-family": "FredokaLocal" }, g); t.textContent = String(i + 1); return g; });
    this.cam = sv("g", {}, this.svg);
    sv("rect", { x: -20, y: -14, width: 30, height: 28, rx: 6, fill: "#35d6ff", stroke: "#0a0a12", "stroke-width": 4 }, this.cam);
    sv("path", { d: "M10,-8 L24,-15 L24,15 L10,8 Z", fill: "#35d6ff", stroke: "#0a0a12", "stroke-width": 4, "stroke-linejoin": "round" }, this.cam);
  }
  // pts: [[x, y] x3] screen px, cam: [x, y], a: 0..1
  set(pts, cam, a) {
    this.svg.style.opacity = a.toFixed(3); if (a <= 0.001) return;
    pts.forEach((p, i) => { this.pts[i].setAttribute("transform", `translate(${p[0].toFixed(1)},${p[1].toFixed(1)})`);
      this.lines[i].setAttribute("x1", cam[0].toFixed(1)); this.lines[i].setAttribute("y1", cam[1].toFixed(1)); this.lines[i].setAttribute("x2", p[0].toFixed(1)); this.lines[i].setAttribute("y2", p[1].toFixed(1)); });
    const ang = Math.atan2((pts[0][1] - cam[1]), (pts[0][0] - cam[0])) * 180 / Math.PI;
    this.cam.setAttribute("transform", `translate(${cam[0].toFixed(1)},${cam[1].toFixed(1)}) rotate(${ang.toFixed(1)})`);
  }
}
