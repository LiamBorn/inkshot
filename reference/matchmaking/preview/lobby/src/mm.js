// Matchmaking, lobby side: a motion preview of LobbyHUDNew (Figma Splatoon UI > InkShot 1049:606) with its Matchmaking
// Banner (1160:242) and the InkShot Gamemodes screen (962:26), drawn from their own layer exports at the frame's exact
// positions over the real lobby capture, with the motion notes/mm-lobby.md proposes (beats B1-B12, G1-G6).
// The lobby half is a copy of reference/lobby_hud_new/preview/src/lobbynew.js (its motion M1-M15, unchanged).
// The scene clock is stepped by hand (window.__gp.run(t)) in fixed 1/240 s steps, so every recorded frame is exact.
import * as K from "./kit.js";
import { PARTS } from "./parts.js";
const { clamp, lerp, outCubic, outQuart, inCubic, inOutSine } = K;

// ------------------------------------------------------------------ helpers
const NS = "http://www.w3.org/2000/svg";
function el(tag, cls, parent, html) { const e = document.createElement(tag); if (cls) e.className = cls; if (html != null) e.innerHTML = html; if (parent) parent.appendChild(e); return e; }
function sv(tag, attrs, parent) { const e = document.createElementNS(NS, tag); for (const k in attrs) e.setAttribute(k, attrs[k]); if (parent) parent.appendChild(e); return e; }
const css = (e, o) => Object.assign(e.style, o);
const px = (v) => `${(+v).toFixed(2)}px`;
const u01 = (t, d) => clamp(t / d, 0, 1);
const shake = (t, dur, amp, hz = 14) => (t <= 0 || t >= dur ? 0 : amp * (1 - t / dur) * Math.sin(2 * Math.PI * hz * t));
const hexRgb = (c) => { const n = parseInt(c.slice(1), 16); return [(n >> 16) & 255, (n >> 8) & 255, n & 255]; };
const mix = (a, b, u) => { const A = hexRgb(a), B = hexRgb(b); return `rgb(${A.map((v, i) => Math.round(lerp(v, B[i], u))).join(",")})`; };
const fmt = (n) => Math.round(n).toLocaleString("en-US");
const clock = (s) => `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, "0")}`;
const approach = (v, target, dt, rate) => { const n = v + (target - v) * (1 - Math.exp(-rate * dt)); return Math.abs(target - n) < 1e-4 ? target : n; };
const DT = 1 / 240;
function pop(t, dur = 0.3, from = 0, peak = 1.15) {
  if (t <= 0) return from;
  const u = t / dur;
  if (u >= 1) return 1;
  if (u < 0.55) return lerp(from, peak, outQuart(u / 0.55));
  return lerp(peak, 1, outCubic((u - 0.55) / 0.45));
}
const wob = (t, amp, hz = 5, decay = 6) => (t <= 0 ? 0 : amp * Math.exp(-decay * t) * Math.sin(2 * Math.PI * hz * t));
// quick pop back from a menu (live Motion.quick: 0.26 s outBack from x0.15)
const quick = (t) => (t <= 0 ? 0.15 : t >= 0.26 ? 1 : lerp(0.15, 1, K.outBack(t / 0.26, 1.6)));

// ------------------------------------------------------------------ design data (Figma LobbyHUDNew, 1920 x 1080 px)
const INK = {
  loadout: { ink: "#258cf7", light: "#4baffc", dark: "#097ae9" },
  inventory: { ink: "#f93e4c", light: "#fc6c76", dark: "#f30f20" },
  shop: { ink: "#fed95b", light: "#ffe37f", dark: "#fad345" },
  gamemodes: { ink: "#feab60", light: "#ffba7c", dark: "#faa04b" },
  pass: { ink: "#cb75fe", light: "#d899ff", dark: "#b130fa" },
  spawn: { ink: "#98e519", light: "#e3f825", dark: "#57ce10" },
  coin: { ink: "#ffc928", light: "#fff27a", dark: "#e79a10" },
  gem: { ink: "#3fd2ff", light: "#b9f4ff", dark: "#1588e0" },
};
const LOBBY_INK = "#b2f02c"; // LobbyController inkColor() in the lobby = Common.LobbyInk (178, 240, 44)
const LIME = LOBBY_INK, RED = "#f53b30", CANCEL_RED = "#ff5040", GREY = "#8c8f9c";
const BTNS = [
  { k: "loadout", name: "Loadout", x: 526, title: 604.5, count: 643 },
  { k: "inventory", name: "Inventory", x: 704, title: 782.5, count: 821 },
  { k: "shop", name: "Shop", x: 882, title: 960, count: 999 },
  { k: "gamemodes", name: "Gamemodes", x: 1060, title: 1138.5, count: 1177 },
  { k: "pass", name: "Pass", x: 1238, title: 1316.5, count: 1355 },
];
const BTN_Y = 906, BTN_W = 156, BTN_H = 160;
const YELLOW = "#ffe240";
const GEAR = { cx: 1836, cy: 110, w: 84.5, h: 87.2 }; // kept from today's template, moved to the corner (D3)

// the Matchmaking Banner (Figma 1160:242 inside LobbyHUDNew; Group 501 at 658, 60; 604.57 x 110.29)
const BN = { x: 658, y: 60, pw: 596.5535, ph: 102.2663 };
const BN_CX = BN.pw / 2, BN_CY = BN.ph / 2; // the panel's centre in banner space (298.28, 51.13)
const X_C = [561, 51]; // the Back (cancel) button's centre in banner space (536 + 25, 26 + 25)
const BANNER_LAND = { ...K.Presets.Splat, Turn: 6 }; // the jelly buttons' Splat land, with a 6 deg turn for a 600 px wide panel
const FK = 0.925; // FredokaOne draws ~8 % bigger than Figma's Fredoka Bold at the same px: sized to match the Figma glyphs
const STATUS = { search: "MATCHMAKING...", bots: "ADDING BOTS...", found: "MATCH FOUND!", tp: "TELEPORTING...", cancel: "CANCELLED", start: "STARTING..." };
const STATUS_COLOR = { search: GREY, bots: GREY, found: LIME, tp: LIME, cancel: CANCEL_RED, start: GREY };

// ------------------------------------------------------------------ stage
const stage = document.getElementById("stage");
const view = el("div", "", stage); view.id = "view";
// the lobby capture, plus a strip of the same sky above it for the banner close-up (zoomed views look above y 0)
const skyE = el("div", "abs", view);
css(skyE, { left: 0, top: "-600px", width: "1920px", height: "601px", background: "linear-gradient(rgba(40,110,190,0.18), rgba(40,110,190,0)), linear-gradient(90deg, rgb(116,185,218), rgb(103,178,218) 25%, rgb(96,175,218) 50%, rgb(103,178,218) 75%, rgb(116,185,218))" });
const bgE = el("div", "abs", view); css(bgE, { left: 0, top: 0, width: "1920px", height: "1080px", background: "url(art/bg_lobby_clean.jpg) center / 1920px 1080px no-repeat" });
const hud = el("div", "abs", view); css(hud, { left: 0, top: 0, width: "1920px", height: "1080px" });
const scrim = el("div", "abs", hud); css(scrim, { left: 0, top: "760px", width: "1920px", height: "320px", background: "linear-gradient(rgba(10,7,18,0), rgba(10,7,18,0.32))" });
const dripLayer = el("div", "abs", hud); css(dripLayer, { left: 0, top: 0, width: "1920px", height: "1080px" });
const W = {}; // section wrappers (quick pop / phone layout act on these)
for (const [k, ox, oy] of [["hotbar", 960, 990], ["spawn", 959, 830], ["party", 1000, 712], ["currency", 150, 950], ["gear", GEAR.cx, GEAR.cy], ["version", 960, 1055]]) {
  W[k] = el("div", "abs", hud); css(W[k], { left: 0, top: 0, width: "1920px", height: "1080px", transformOrigin: `${ox}px ${oy}px` }); W[k].dataset.ox = ox; W[k].dataset.oy = oy;
}
const barLayer = el("div", "abs", W.hotbar);
const trailLayer = el("div", "abs", W.hotbar); css(trailLayer, { left: 0, top: 0, width: "1920px", height: "1080px" });
const btnLayer = el("div", "abs", W.hotbar);
const GM = el("div", "abs", view); css(GM, { left: 0, top: 0, width: "1920px", height: "1080px", display: "none", transformOrigin: "960px 540px" });
// PLAN D8 ★: the banner is its own screen above the menus (so it stays while you shop), under the wipes
const bannerLayer = el("div", "abs", view); css(bannerLayer, { left: 0, top: 0, width: "1920px", height: "1080px" });
W.banner = el("div", "abs", bannerLayer); css(W.banner, { left: 0, top: 0, width: "1920px", height: "1080px", transformOrigin: `${BN.x + BN_CX}px ${BN.y + BN_CY}px` });
W.banner.dataset.ox = BN.x + BN_CX; W.banner.dataset.oy = BN.y + BN_CY;
// B11 dock: while a menu is open the banner rises to the top edge at x0.8 (clears the Gamemodes header at y 117)
const dockE = el("div", "abs", W.banner); css(dockE, { left: 0, top: 0, width: "1920px", height: "1080px", transformOrigin: `${BN.x + BN_CX}px ${BN.y + BN_CY}px` });
const DOCK = { s: 0.8, top: 10 }; const DOCK_DY = DOCK.top + BN_CY * DOCK.s - (BN.y + BN_CY);
const sheetE = el("div", "abs", view); css(sheetE, { left: 0, top: 0, width: "1920px", height: "1080px", display: "none" });
const fxSvg = sv("svg", { id: "fx", width: 1920, height: 1080, viewBox: "0 0 1920 1080" }, view);
const wipeSvg = sv("svg", { id: "wipe", width: 1920, height: 1080, viewBox: "0 0 1920 1080" }, view);
const rbxE = el("div", "abs", stage); css(rbxE, { left: 0, top: 0, width: "1920px", height: "200px", display: "none", zIndex: 40 });
const capE = el("div", "cap", stage); capE.style.display = "none";
// centred with margins (not left 50 % + translate) so a caption can use the full 1500 px before it wraps
css(capE, { left: "0px", right: "0px", marginLeft: "auto", marginRight: "auto", width: "fit-content", transform: "none" });
const tagE = el("div", "tag", stage); tagE.style.display = "none";
const skipE = el("div", "skip", stage); skipE.style.display = "none";
const endE = el("div", "endcard", stage); endE.style.display = "none";
const cursorE = el("div", "cursor", stage, `<svg width="38" height="50" viewBox="0 0 38 50"><path d="M3 3 L3 40 L12.5 31 L19 46 L25.5 43 L19 28.5 L32 28.5 Z" fill="#fff" stroke="#111" stroke-width="3" stroke-linejoin="round"/></svg>`);
cursorE.style.display = "none";
const clickSvg = sv("svg", { width: 1920, height: 1080, viewBox: "0 0 1920 1080" }, stage); css(clickSvg, { position: "absolute", left: 0, top: 0, pointerEvents: "none", zIndex: 49 });
const clickRing = sv("circle", { r: 0, fill: "none", stroke: "#fff", "stroke-width": 4, opacity: 0 }, clickSvg);

function partImg(key, parent, ox, oy) {
  const p = PARTS[key];
  const im = el("img", "", parent);
  im.src = `art/parts/${key}.png`;
  css(im, { left: px(p.x - ox), top: px(p.y - oy), width: px(p.w), height: px(p.h) });
  im.dataset.cx = p.x - ox + p.w / 2; im.dataset.cy = p.y - oy + p.h / 2;
  return im;
}

// ------------------------------------------------------------------ bottom bar (Figma "Bottom Menu" 1050:723)
const bar = el("div", "abs", barLayer); css(bar, { left: 0, top: 0, width: "1920px", height: "1080px" });
["bar", "bar_halftone", "bar_grain", "bar_edge"].forEach((k) => partImg(k, bar, 0, 0));

// ------------------------------------------------------------------ the five jelly buttons (FavoriteBtn), as lobbynew.js
class Btn {
  constructor(d) {
    this.d = d; this.ink = INK[d.k];
    const ox = d.x, oy = BTN_Y;
    this.root = el("div", "abs", btnLayer); css(this.root, { left: px(ox), top: px(oy), width: px(BTN_W), height: px(BTN_H) });
    const body = PARTS[`${d.k}_bodyA`];
    this.pivot = [body.x - ox + body.w / 2, body.y - oy + body.h - 6];
    this.center = [body.x - ox + body.w / 2, body.y - oy + body.h / 2];
    this.root.style.transformOrigin = `${px(this.pivot[0])} ${px(this.pivot[1])}`;
    this.jelly = el("div", "abs", this.root); css(this.jelly, { left: 0, top: 0, width: px(BTN_W), height: px(BTN_H), transformOrigin: `${px(this.pivot[0])} ${px(this.pivot[1])}` });
    this.bubbles = [1, 2, 3, 4].map((i) => partImg(`${d.k}_bubble${i}`, this.jelly, ox, oy));
    ["bodyA", "bodyB", "shade", "swirls"].forEach((k) => partImg(`${d.k}_${k}`, this.jelly, ox, oy));
    const b = PARTS[`${d.k}_bodyA`];
    this.shineBox = el("div", "abs", this.jelly);
    css(this.shineBox, { left: px(b.x - ox), top: px(b.y - oy), width: px(b.w), height: px(b.h), overflow: "hidden",
      webkitMaskImage: `url(art/parts/${d.k}_bodyA.png)`, webkitMaskSize: "100% 100%", maskImage: `url(art/parts/${d.k}_bodyA.png)`, maskSize: "100% 100%" });
    this.band = el("div", "abs", this.shineBox);
    css(this.band, { top: "-20px", width: "46px", height: px(b.h + 40), background: "linear-gradient(90deg, rgba(255,255,255,0), rgba(255,255,255,0.65) 50%, rgba(255,255,255,0))", transform: "skewX(-18deg)", left: "-200px" });
    this.icon = partImg(`${d.k}_icon`, this.jelly, ox, oy); this.icon.style.transformOrigin = "50% 70%";
    this.title = el("div", "ot f title", this.root, d.name);
    css(this.title, { left: px(d.title - ox), top: px(1021 - oy), transform: "translate(-50%, -50%)" });
    this.badge = el("div", "abs", this.root); const bp = PARTS[`${d.k}_badge`];
    css(this.badge, { left: px(bp.x - ox), top: px(bp.y - oy), width: px(bp.w), height: px(bp.h), transformOrigin: "50% 50%" });
    const bi = el("img", "", this.badge); bi.src = `art/parts/${d.k}_badge.png`; css(bi, { left: 0, top: 0, width: "100%", height: "100%" });
    this.countE = el("div", "ot f count", this.badge, "2"); css(this.countE, { left: px(d.count - bp.x), top: px(918 - bp.y), transform: "translate(-50%, -50%)" });
    this.reset();
  }
  reset() {
    this.hov = new K.Ease(0, 0.18, 0.15); this.sq = new K.Spring(0, 320, 9);
    this.landAt = -100; this.pressAt = -100; this.exitAt = null; this.badgeN = 0; this.hoverAt = -100;
  }
  hover(on) { if (on && this.hov.target === 0) { this.sq.vel += 2.4; this.hoverAt = G.t; } if (!on && this.hov.target === 1) this.sq.vel -= 1.2; this.hov.target = on ? 1 : 0; }
  step(dt) { this.hov.step(dt); this.sq.step(dt); }
  render(t) {
    const h = this.hov.v;
    let s = 1, r = 0, a = 1, ty = 0;
    const L = K.land(t - this.landAt, K.Presets.Splat, 4, this.d.k.length % 2 ? 1 : -1);
    s *= L.s; r += L.r; a *= L.a;
    s *= K.press(t - this.pressAt, 1);
    s *= 1 + 0.1 * h; ty -= 8 * h;
    css(this.root, { opacity: a.toFixed(3), transform: `translate(0px, ${px(ty)}) rotate(${r.toFixed(2)}deg) scale(${s.toFixed(4)})` });
    const sq = clamp(this.sq.x * 0.11, -0.16, 0.16);
    this.jelly.style.transform = `scale(${(1 + sq).toFixed(4)}, ${(1 - sq).toFixed(4)})`;
    this.bubbles.forEach((b, i) => {
      const dx = (+b.dataset.cx - this.center[0]) * 0.28 * h, dy = (+b.dataset.cy - this.center[1]) * 0.28 * h;
      const bob = h * 2.2 * Math.sin(t * 5.2 + i * 1.7);
      b.style.transform = `translate(${px(dx)}, ${px(dy + bob)}) scale(${(1 + 0.18 * h).toFixed(3)})`;
    });
    this.icon.style.transform = `rotate(${(-7 * h).toFixed(2)}deg) scale(${(1 + 0.04 * h).toFixed(3)})`;
    const hs = t - this.hoverAt; this.band.style.left = px(hs > 0 && hs < 0.55 ? lerp(-60, PARTS[`${this.d.k}_bodyA`].w + 20, hs / 0.55) : -200);
    this.title.style.color = mix("#ffffff", YELLOW, h);
    const shown = this.badgeN > 0;
    const BL = K.land(t - this.landAt - 0.62, K.Presets.Dot, 3);
    this.countE.textContent = this.badgeN > 9 ? "9+" : String(this.badgeN);
    css(this.badge, { transform: `scale(${(shown ? BL.s : 0).toFixed(3)})`, opacity: (shown ? BL.a : 0).toFixed(3) });
  }
  get screenCenter() { return [this.d.x + this.center[0], BTN_Y + this.center[1]]; }
}
const btns = Object.fromEntries(BTNS.map((d) => [d.k, new Btn(d)]));

// ------------------------------------------------------------------ SPAWN (Group 440 > Group 368), as lobbynew.js
const SP = PARTS.spawn_all;
class Spawn {
  constructor() {
    const ox = SP.x, oy = SP.y;
    this.root = el("div", "abs", W.spawn); css(this.root, { left: px(ox), top: px(oy), width: px(SP.w), height: px(SP.h) });
    const body = PARTS.spawn_bodyA;
    this.center = [body.x - ox + body.w / 2, body.y - oy + body.h / 2];
    this.pivot = [this.center[0], body.y - oy + body.h - 8];
    this.root.style.transformOrigin = `${px(this.pivot[0])} ${px(this.pivot[1])}`;
    this.jelly = el("div", "abs", this.root); css(this.jelly, { left: 0, top: 0, width: px(SP.w), height: px(SP.h), transformOrigin: `${px(this.pivot[0])} ${px(this.pivot[1])}` });
    this.bubbles = [1, 2, 3, 4].map((i) => partImg(`spawn_bubble${i}`, this.jelly, ox, oy));
    this.drips = [5, 6].map((i) => { const im = partImg(`spawn_bubble${i}`, this.jelly, ox, oy); im.style.transformOrigin = "50% 8%"; return im; });
    this.drips.forEach((d) => this.jelly.insertBefore(d, this.jelly.firstChild));
    ["bodyA", "bodyB", "shade", "swirls", "shine"].forEach((k) => partImg(`spawn_${k}`, this.jelly, ox, oy));
    const b = PARTS.spawn_bodyA;
    this.shineBox = el("div", "abs", this.jelly);
    css(this.shineBox, { left: px(b.x - ox), top: px(b.y - oy), width: px(b.w), height: px(b.h), overflow: "hidden",
      webkitMaskImage: "url(art/parts/spawn_bodyA.png)", webkitMaskSize: "100% 100%", maskImage: "url(art/parts/spawn_bodyA.png)", maskSize: "100% 100%" });
    this.band = el("div", "abs", this.shineBox);
    css(this.band, { top: "-30px", width: "70px", height: px(b.h + 60), background: "linear-gradient(90deg, rgba(255,255,255,0), rgba(255,255,255,0.7) 45%, rgba(255,255,255,0.85) 50%, rgba(255,255,255,0.7) 55%, rgba(255,255,255,0))", transform: "skewX(-18deg)" });
    this.title = el("div", "ot f spawnT", this.root, "SPAWN");
    css(this.title, { left: px(954.5 - ox), top: px(823.5 - oy), transform: "translate(-50%, -50%)" });
    this.falls = [0, 1].map(() => { const im = el("img", "", dripLayer); im.src = "art/parts/spawn_bubble5.png"; css(im, { width: "22px", height: "27px", opacity: 0 }); return im; });
    this.reset();
  }
  reset() {
    this.hov = new K.Ease(0, 0.18, 0.16); this.sq = new K.Spring(0, 260, 7); this.landAt = -100; this.pressAt = -100;
    this.text = "SPAWN"; this.textAt = -100; this.shineFrom = 0.4; this.dripFrom = null; this.dripStopN = 1e9;
  }
  hover(on) { if (on && this.hov.target === 0) this.sq.vel += 2.2; if (!on && this.hov.target === 1) this.sq.vel -= 1; this.hov.target = on ? 1 : 0; }
  step(dt) { this.hov.step(dt); this.sq.step(dt); }
  render(t) {
    const h = this.hov.v;
    let s = 1, r = 0, a = 1, ty = 0;
    const L = K.land(t - this.landAt, K.Presets.Splat, 4, 1); s *= L.s; r += L.r; a *= L.a;
    const pt = t - this.pressAt;
    let sx = 1, sy = 1;
    if (pt > 0 && pt < 0.6) {
      if (pt < 0.07) { const u = outQuart(pt / 0.07); sx = lerp(1, 1.1, u); sy = lerp(1, 0.86, u); }
      else { const w = wob(pt - 0.07, 1, 4.2, 7); sx = 1 + 0.1 * w; sy = 1 - 0.14 * w; }
    }
    s *= 1 + 0.06 * h; ty -= 4 * h;
    const breath = 0.016 * Math.sin((2 * Math.PI * t) / 2.2);
    const sq = clamp(this.sq.x * 0.1, -0.15, 0.15);
    css(this.root, { opacity: a.toFixed(3), transform: `translate(0px, ${px(ty)}) rotate(${r.toFixed(2)}deg) scale(${s.toFixed(4)})` });
    this.jelly.style.transform = `scale(${(sx * (1 + sq + breath)).toFixed(4)}, ${(sy * (1 - sq - breath)).toFixed(4)})`;
    this.bubbles.forEach((b, i) => {
      const dx = (+b.dataset.cx - this.center[0]) * 0.12 * h, dy = (+b.dataset.cy - this.center[1]) * 0.12 * h;
      const bob = (1.4 + 1.6 * h) * Math.sin(t * (2.4 + 0.5 * i) + i * 1.9);
      b.style.transform = `translate(${px(dx)}, ${px(dy + bob)})`;
    });
    // shine: every 2 s a 0.8 s linear pass (live UiFx.Shine)
    const st = t - this.shineFrom;
    const u = st < 0 ? -1 : (st % 2.0) / 0.8;
    const bw = PARTS.spawn_bodyA.w;
    this.band.style.left = px(u >= 0 && u <= 1 ? lerp(-90, bw + 30, u) : -200);
    // drips while hovered (M6): 1.4 s cycle, half a cycle apart, the current cycle finishes after the hover
    this.drips.forEach((d, i) => {
      let k = 1, fallT = -1;
      if (this.dripFrom !== null) {
        const c = t - this.dripFrom - i * 0.7;
        if (c > 0) {
          const ph = c % 1.4, n = Math.floor(c / 1.4);
          if (n < this.dripStopN) {
            if (ph < 0.62) k = 1 + 0.6 * inOutSine(ph / 0.62);
            else if (ph < 0.74) k = lerp(1.6, 0.78, outQuart((ph - 0.62) / 0.12));
            else k = 1 - 0.22 * Math.exp(-7 * (ph - 0.74)) * Math.cos(2 * Math.PI * 3.2 * (ph - 0.74));
            if (ph >= 0.62) fallT = ph - 0.62;
          }
        }
      }
      d.style.transform = `scale(${(1 / Math.sqrt(k)).toFixed(3)}, ${k.toFixed(3)})`;
      const f = this.falls[i];
      if (fallT >= 0 && fallT < 0.6) {
        const p = PARTS[`spawn_bubble${5 + i}`];
        const x = p.x + p.w / 2 - 11, y0 = p.y + p.h * 1.25;
        const y = y0 + 40 * fallT + 0.5 * 1100 * fallT * fallT;
        css(f, { left: px(x), top: px(y), opacity: y > 935 ? 0 : 1, transform: `scale(${(0.8 + 0.2 * Math.min(1, fallT * 6)).toFixed(3)}, ${(1.15 - 0.15 * Math.min(1, fallT * 6)).toFixed(3)})` });
      } else f.style.opacity = 0;
    });
    this.title.textContent = this.text;
    this.title.style.transform = `translate(-50%, -50%) scale(${pop(t - this.textAt, 0.3, 1.35, 0.95).toFixed(3)})`;
    this.title.style.color = mix("#ffffff", "#fffbd0", h * 0.6);
  }
  get screenCenter() { return [SP.x + this.center[0], SP.y + this.center[1]]; }
}
const spawn = new Spawn();

// ------------------------------------------------------------------ party (your slot + invite), currency, version, gear
const party = {};
{
  const me = el("div", "slot", W.party); css(me, { left: "923px", top: "675px", width: "75px", height: "75px", transformOrigin: "50% 100%" });
  el("img", "", me).src = "art/av_Liam.png";
  const inv = el("div", "abs", W.party); css(inv, { left: "1002px", top: "674px", width: "77px", height: "77px", transformOrigin: "50% 50%" });
  const ii = el("img", "", inv); ii.src = "art/parts/party_invite.png"; css(ii, { left: 0, top: 0, width: "77px", height: "77px" });
  party.me = { e: me }; party.inv = { e: inv };
}
const money = {};
for (const [k, y, iconKey, addKey] of [["coins", 911, "coin_icon", "coin_add"], ["gems", 991, "gem_icon", "gem_add"]]) {
  const row = el("div", "abs", W.currency); css(row, { left: 0, top: 0, width: "420px", height: "1080px" });
  partImg(iconKey, row, 0, 0);
  const text = el("div", "ot f money", row, "0"); css(text, { left: "98px", top: px(y), transform: "translate(0, -50%)" });
  const addW = el("div", "abs", row); const ap = PARTS[addKey]; css(addW, { left: px(ap.x), top: px(ap.y), width: px(ap.w), height: px(ap.h) });
  const ai = el("img", "", addW); ai.src = `art/parts/${addKey}.png`; css(ai, { left: 0, top: 0, width: "100%", height: "100%" });
  money[k] = { row, text, add: addW, ap, value: 0 };
}
const verE = el("div", "ot f ver light", W.version, "v12544 (BETA) • United States • 31ms"); css(verE, { left: "960px", top: "1055px", transform: "translate(-50%, -50%)" });
const gearE = el("div", "abs", W.gear); css(gearE, { left: px(GEAR.cx - GEAR.w / 2), top: px(GEAR.cy - GEAR.h / 2), width: px(GEAR.w), height: px(GEAR.h), transformOrigin: "50% 50%" });
{
  const w = GEAR.w, h = GEAR.h;
  const dr = el("img", "", gearE); dr.src = "art/gear_drip.png"; css(dr, { left: px(w / 2 + 0.148 * w - 0.661 * w / 2), top: px(h / 2 + 0.343 * h - 0.703 * h / 2), width: px(0.661 * w), height: px(0.703 * h) });
  const fc = el("img", "", gearE); fc.src = "art/gear_face.png"; css(fc, { left: px(w / 2 - 0.004 * w - 1.427 * w / 2), top: px(h / 2 + 0.023 * h - 1.437 * h / 2), width: px(1.427 * w), height: px(1.437 * h) });
  const kh = el("div", "ot f", gearE, "K"); css(kh, { left: px(w / 2), top: px(h / 2 + 64), transform: "translate(-50%, -50%)", fontSize: "24px", WebkitTextStroke: "5px #0a0712", textShadow: "0 1.5px 0 #0a0712" });
}
// goo trail (M5)
const trail = el("div", "abs", trailLayer);
css(trail, { top: "952px", height: "66px", borderRadius: "33px", filter: "blur(4px)", opacity: 0 });

// ------------------------------------------------------------------ FX (splat rings, droplets) in screen space
// ring: a circle (r) or an ellipse (rx, ry); drops: InkSplat.drops (Squash flattens the spray into an ellipse)
function renderFxList(list, svg, t, nodes) {
  nodes.forEach((n) => n.remove()); nodes.length = 0;
  for (const f of list) {
    const lt = t - f.at; if (lt < 0) continue;
    if (f.kind === "ring") {
      const B = K.burst(lt, f.ts); if (B.a <= 0.001) continue;
      const w = (f.width * (0.4 + 0.6 * B.a)).toFixed(2);
      if (f.rx) nodes.push(sv("ellipse", { cx: f.x, cy: f.y, rx: (f.rx * B.s).toFixed(2), ry: (f.ry * B.s).toFixed(2), fill: "none", stroke: f.color, "stroke-width": w, opacity: B.a.toFixed(3) }, svg));
      else nodes.push(sv("circle", { cx: f.x, cy: f.y, r: (f.r * B.s).toFixed(2), fill: "none", stroke: f.color, "stroke-width": w, opacity: B.a.toFixed(3) }, svg));
    } else if (f.kind === "drops") {
      for (const d of f.list) {
        const q = K.drop(lt, d, f.r, f.o, f.ts); if (!q) continue;
        const g = sv("g", { transform: `translate(${(f.x + q.x).toFixed(2)},${(f.y + q.y).toFixed(2)}) rotate(${q.rot.toFixed(1)})`, opacity: q.a.toFixed(3) }, svg);
        sv("ellipse", { rx: (q.w / 2).toFixed(2), ry: (q.h / 2).toFixed(2), fill: f.color, stroke: "#0a0712", "stroke-width": 2.2 }, g);
        sv("ellipse", { cx: (-q.w * 0.12).toFixed(2), cy: (-q.h * 0.18).toFixed(2), rx: (q.w * 0.16).toFixed(2), ry: (q.h * 0.14).toFixed(2), fill: "rgba(255,255,255,0.75)" }, g);
        nodes.push(g);
      }
    }
  }
}
const FX = []; const fxNodes = [];
function fxRing(x, y, r, color, at, ts = 1.6, width = 12) { FX.push({ kind: "ring", x, y, r, color, at, ts, width }); }
function fxDrops(x, y, r, color, at, n = 10, seed = 1, o = {}) { FX.push({ kind: "drops", x, y, r, color, at, list: K.drops(n, { Distance: [0.25, 0.9], Size: [9, 20], ...o }, seed), o: { Gravity: 0, ...o }, ts: o.ts || 1.6 }); }
// SplatWipe (the live SPAWN / menu-open wipe): ink covers the screen from a point, holds, a splat hole opens
const WIPES = [];
let wipeNodes = [];
// built at radius 100 and scaled by size / 100: blobPath rounds to 0.1, which at radius 1 x1300 made flat steps on the
// hole's edge (found by mm-teleport, 2026-10-20; the LobbyHUDNew engine has the same flaw)
const WIPE_D = K.blobPath(100, 3, 8, 0.12, 36);
function renderWipes(t) {
  wipeNodes.forEach((n) => n.remove()); wipeNodes = [];
  for (const w of WIPES) {
    const lt = t - w.at; if (lt < 0) continue;
    const coverT = 0.62, holeAt = coverT + w.hold;
    if (lt > holeAt + 1.2) continue;
    const g = sv("g", {}, wipeSvg); wipeNodes.push(g);
    const id = `m${Math.round(w.at * 1000)}`;
    if (lt >= holeAt) {
      const u = outCubic(u01(lt - holeAt, 0.95));
      const m = sv("mask", { id }, g);
      sv("rect", { x: 0, y: 0, width: 1920, height: 1080, fill: "#fff" }, m);
      sv("path", { d: WIPE_D, fill: "#000", transform: `translate(960,560) rotate(${(-12 + 18 * u).toFixed(1)}) scale(${(13 * u).toFixed(4)})` }, m);
      sv("rect", { x: 0, y: 0, width: 1920, height: 1080, fill: w.color, mask: `url(#${id})` }, g);
    } else {
      const u = outQuart(u01(lt, coverT));
      const rr = lerp(40, 2300, u);
      sv("path", { d: WIPE_D, fill: w.color, transform: `translate(${w.x},${w.y}) rotate(${(24 * (1 - u)).toFixed(1)}) scale(${(rr / 100).toFixed(4)})` }, g);
      if (lt < coverT) for (let i = 0; i < 9; i++) {
        const ang = i * 0.7 + 0.3, dd = rr * 0.55 + 60;
        sv("circle", { cx: (w.x + Math.cos(ang) * dd).toFixed(1), cy: (w.y + Math.sin(ang) * dd).toFixed(1), r: (18 + 10 * Math.sin(i)).toFixed(1), fill: w.color }, g);
      }
    }
  }
}

// ------------------------------------------------------------------ the Matchmaking Banner (Figma 1160:242)
// Built from its own layers (text tops + 2-3 px: FredokaOne's baseline vs Fredoka Bold's, measured): Offset Shadow (rgba 228,228,228 .44, offset 8,9), Panel #030919 (Halftone 9 %, Grain 8 % in
// 128 px tiles, Top Edge white 6 %), Mode Icon (white vector, drop shadow 0 2 black 40 %), Mode / Status / Timer texts
// (Fredoka Bold 37 / 29.3 / 41.8 px), Back (50 x 50, #F53B30 -> #A20E0A, r 5, "X" Fredoka Bold 40, shadow 0 2).
// Additions (notes §5): the lime Top Edge flash + glow (MATCH FOUND!), the status colours (lime / red), the ✖ hover tint.
class Banner {
  constructor(parent, x = BN.x, y = BN.y) {
    this.x = x; this.y = y;
    this.fxSvg = sv("svg", { width: 1400, height: 760, viewBox: "-400 -330 1400 760" }, parent); // its splashes, drawn behind the panel
    css(this.fxSvg, { position: "absolute", left: px(x - 400), top: px(y - 330), overflow: "visible", pointerEvents: "none" });
    this.fxNodes = [];
    const r = this.root = el("div", "abs", parent);
    css(r, { left: px(x), top: px(y), width: "605px", height: "111px", transformOrigin: `${px(BN_CX)} ${px(BN_CY)}` });
    const sh = el("div", "abs", r); css(sh, { left: "8.02px", top: "9.02px", width: "595.55px", height: "100.26px", background: "rgba(228,228,228,0.44)" });
    this.panel = el("div", "abs", r); css(this.panel, { left: 0, top: 0, width: px(BN.pw), height: px(BN.ph), background: "#030919", overflow: "hidden" });
    const ht = el("img", "", this.panel); ht.src = "art/banner/halftone_src.png";
    css(ht, { position: "absolute", left: 0, top: "36.09px", width: px(BN.pw), height: "66.17px", objectFit: "cover", opacity: 0.09 });
    const gr = el("div", "abs", this.panel); css(gr, { left: 0, top: 0, width: "100%", height: "100%", background: "url(art/banner/grain_tile.png) top left / 128px 128px", opacity: 0.08 });
    this.glow = el("div", "abs", this.panel); css(this.glow, { left: 0, top: 0, width: "100%", height: "30px", background: "linear-gradient(rgba(178,240,44,0.5), rgba(178,240,44,0))", opacity: 0 });
    this.edge = el("div", "abs", this.panel); css(this.edge, { left: 0, top: 0, width: "100%", height: "2.005px", background: "rgba(255,255,255,0.06)" });
    this.band = el("div", "abs", this.panel);
    css(this.band, { left: "-200px", top: "-1px", width: "190px", height: "6px", borderRadius: "3px", background: "linear-gradient(90deg, rgba(178,240,44,0), #f4ffc4 60%, #b2f02c 85%, rgba(178,240,44,0))", boxShadow: "0 0 16px 5px rgba(178,240,44,0.65)", opacity: 0 });
    this.icon = el("img", "", r); this.icon.src = "art/banner/mode_icon.svg";
    css(this.icon, { position: "absolute", left: "17.045px", top: "15.039px", width: "96.25px", height: "77.196px", transformOrigin: "50% 55%" });
    this.modeE = el("div", "bt", r, "1V1"); css(this.modeE, { left: "129.78px", top: "17.99px", fontSize: px(37 * FK), color: "#fff", transformOrigin: "0% 60%" });
    this.statusE = el("div", "bt", r, STATUS.search); css(this.statusE, { left: "133.89px", top: "54.92px", fontSize: px(29.3 * FK), color: GREY, transformOrigin: "0% 60%" });
    this.timerE = el("div", "bt", r, "0:00"); css(this.timerE, { left: "396.57px", top: "29.76px", fontSize: px(41.8 * FK), color: "#fff", transformOrigin: "50% 60%" });
    this.xW = el("div", "abs", r); css(this.xW, { left: "536px", top: "26px", width: "50px", height: "50px", transformOrigin: "50% 50%" });
    this.xJ = el("div", "abs", this.xW); css(this.xJ, { left: 0, top: 0, width: "50px", height: "50px", borderRadius: "5px", overflow: "hidden", background: "linear-gradient(#f53b30, #a20e0a)", transformOrigin: "50% 85%" });
    this.xHi = el("div", "abs", this.xJ); css(this.xHi, { left: 0, top: 0, width: "100%", height: "100%", background: "#fff", opacity: 0 });
    this.xL = el("div", "bt", this.xJ, "X"); css(this.xL, { left: "25px", top: "27px", fontSize: px(40 * FK), color: "#fff", textShadow: "0 2px 0 rgba(0,0,0,0.45)", lineHeight: "50px", transform: "translate(-50%, -50%)" });
    this.reset();
  }
  reset() {
    this.shown = false; this.landAt = -100; this.hideAt = null; this.fx = [];
    this.mode = "1V1"; this.prevMode = null; this.modeAt = -100;
    this.st = "search"; this.statusAt = -100; this.statusSlide = true; this.staticDots = false;
    this.searchAt = 0; this.frozen = null; this.skip = 0; this.skipAt = -100;
    this.xHov = new K.Ease(0, 0.12, 0.15); this.xSq = new K.Spring(0, 320, 9); this.xPressAt = -100; this.xGoneAt = null;
    this.shakeAt = -100; this.punchAt = -100; this.foundAt = -100;
  }
  get center() { return [this.x + BN_CX, this.y + BN_CY]; }
  get xCenter() { return [this.x + X_C[0], this.y + X_C[1]]; }
  secs(t) { return this.frozen !== null ? this.frozen : Math.max(0, Math.floor(t - this.searchAt + this.skip + 1e-6)); }
  // B1: lands like the lobby's jelly buttons (Splat land at 1/4 speed), a pale ring and navy drops at the hit
  land(t, mode) {
    const keep = this.fx; this.reset(); this.fx = keep;
    this.shown = true; this.landAt = t; this.mode = mode; this.statusAt = t + 0.36; this.searchAt = t;
    const hit = t + BANNER_LAND.Hit * 4 * 0.75;
    this.fx.push({ kind: "ring", x: BN_CX, y: BN_CY, rx: 330, ry: 84, color: "rgba(236,234,255,0.95)", at: hit, ts: 1.6, width: 10 });
    this.fx.push({ kind: "drops", x: BN_CX, y: BN_CY, r: 300, color: "#1d2550", at: hit, list: K.drops(9, { Distance: [0.12, 0.42], Size: [11, 19] }, 17), o: { Squash: 0.32, Gravity: 0 }, ts: 1.6 });
  }
  setStatus(t, key) { this.st = key; this.statusAt = t; this.statusSlide = false; }
  // B6 (D4): nobody found by 0:20 -> ADDING BOTS...
  bots(t) { this.setStatus(t, "bots"); }
  // B7: MATCH FOUND! timer stops, lime flash along the Top Edge, a lime ring and drops, a punch; the ✖ dries away
  // (the matchmaker has claimed you: a cancel could not undo the match)
  found(t) {
    this.frozen = this.secs(t); this.setStatus(t, "found"); this.foundAt = t; this.punchAt = t; this.xGoneAt = t + 0.12;
    this.fx.push({ kind: "ring", x: BN_CX, y: BN_CY, rx: 345, ry: 96, color: LIME, at: t, ts: 1.5, width: 14 });
    this.fx.push({ kind: "drops", x: BN_CX, y: BN_CY, r: 300, color: LIME, at: t, list: K.drops(14, { Distance: [0.2, 0.7], Size: [11, 21] }, 23), o: { Squash: 0.34, Gravity: 700 }, ts: 1.4 });
  }
  // B8: TELEPORTING... 1.2 s after MATCH FOUND! (PLAN §2.4), then the lime splat wipe takes over
  teleporting(t) { this.setStatus(t, "tp"); if (this.xGoneAt === null) this.xGoneAt = t; }
  // B4: ✖ press: dip, red ring + drops at the ✖, the banner shakes, CANCELLED (red), then it dries away
  cancel(t) {
    this.frozen = this.secs(t); this.xPressAt = t; this.shakeAt = t + 0.04; this.setStatus(t, "cancel"); this.hideAt = t + 0.85;
    this.fx.push({ kind: "ring", x: X_C[0], y: X_C[1], r: 48, color: RED, at: t, ts: 1.2, width: 10 });
    this.fx.push({ kind: "drops", x: X_C[0], y: X_C[1], r: 40, color: RED, at: t, list: K.drops(7, { Distance: [0.3, 0.9], Size: [9, 16] }, 41), o: { Gravity: 900 }, ts: 1.3 });
  }
  // B10: switch the search: the Mode text flips, the timer restarts at 0:00
  switchMode(t, mode) { this.prevMode = this.mode; this.mode = mode; this.modeAt = t; this.searchAt = t; this.skip = 0; this.frozen = null; this.st = "search"; }
  skipTo(t, secs) { this.skip = secs + 0.5 - (t - this.searchAt); this.skipAt = t; }
  hover(on) { if (on && this.xHov.target === 0) this.xSq.vel += 2.4; if (!on && this.xHov.target === 1) this.xSq.vel -= 1.2; this.xHov.target = on ? 1 : 0; }
  step(dt) { this.xHov.step(dt); this.xSq.step(dt); }
  render(t) {
    // its splashes (banner space, behind the panel)
    const fxl = this.fx.map((f) => f);
    renderFxList(fxl, this.fxSvg, t, this.fxNodes);
    if (!this.shown) { this.root.style.display = "none"; return; }
    this.root.style.display = "";
    const lt = t - this.landAt;
    let s = 1, r = 0, a = 1, tx = 0;
    const L = K.land(lt, BANNER_LAND, 4, 1); s *= L.s; r += L.r; a *= L.a;
    s *= K.punch(t - this.punchAt, 1.05, 1.4);
    tx += shake(t - this.shakeAt, 0.42, 9, 13);
    if (this.hideAt !== null) { const D = K.dry(t - this.hideAt, 2); s *= D.s; a *= D.a; }
    css(this.root, { opacity: a.toFixed(3), transform: `translate(${px(tx)}, 0px) rotate(${r.toFixed(2)}deg) scale(${s.toFixed(4)})` });
    // the mode icon: Dot land, a punch on MATCH FOUND!
    const I = K.land(lt - 0.2, K.Presets.Dot, 3);
    css(this.icon, { opacity: I.a.toFixed(3), transform: `scale(${(I.s * K.punch(t - this.foundAt, 1.18, 1.4) * K.punch(t - this.modeAt, 1.12, 1.2)).toFixed(4)})` });
    // Mode: stamps in (1.5 -> 0.94 -> 1); a switch flips it (old squashes flat 0.09 s, the new one springs open 0.2 s)
    let mtxt = this.mode, msx = 1, msy = 1;
    const ms = lt - 0.28;
    const ma = ms < 0 ? 0 : 1;
    if (ms >= 0) msx = msy = pop(ms, 0.32, 1.5, 0.94);
    const fu = t - this.modeAt;
    if (this.prevMode && fu >= 0 && fu < 0.3) {
      if (fu < 0.09) { mtxt = this.prevMode; msy *= 1 - outQuart(fu / 0.09); }
      else msy *= Math.max(0, K.outBack(u01(fu - 0.09, 0.2), 2.2));
    }
    this.modeE.textContent = mtxt;
    css(this.modeE, { opacity: ma, transform: `scale(${msx.toFixed(4)}, ${msy.toFixed(4)})` });
    // Status: slides in after the land; later changes stamp (1.3 -> 0.96 -> 1); "..." cycles 1-3 dots 3x a second
    let stxt = STATUS[this.st];
    if (stxt.endsWith("...")) { const n = this.staticDots ? 3 : 1 + (Math.floor(Math.max(0, t - this.statusAt) * 3) % 3); stxt = stxt.slice(0, -3) + ".".repeat(n); }
    this.statusE.textContent = stxt; this.statusE.style.color = STATUS_COLOR[this.st];
    let sa = 1, sx = 0, ssc = 1;
    if (this.statusSlide) { const u = t - this.statusAt; sa = u01(u, 0.2); sx = -14 * (1 - outCubic(u01(u, 0.3))); }
    else ssc = pop(t - this.statusAt, 0.3, 1.3, 0.96);
    css(this.statusE, { opacity: sa.toFixed(3), transform: `translate(${px(sx)}, 0px) scale(${ssc.toFixed(4)})` });
    // Timer: stamps in at land + 0.42, then a small punch (x1.12, 0.22 s) on every second; frozen once found / cancelled
    const sec = this.secs(t);
    this.timerE.textContent = clock(sec);
    const tt = lt - 0.42;
    let tsc = tt < 0 ? 1 : pop(tt, 0.3, 1.4, 0.95);
    if (this.frozen === null && sec >= 1) tsc *= K.punch(t - (this.searchAt - this.skip + sec), 1.12, 1);
    tsc *= K.punch(t - this.skipAt, 1.2, 1.2) * K.punch(t - this.modeAt, 1.2, 1.2);
    css(this.timerE, { opacity: tt < 0 ? 0 : 1, transform: `scale(${tsc.toFixed(4)})` });
    // ✖: Dot land after the timer; hover = jelly wobble + x1.1 + 16 % brighter; press dips; dries away when teleporting
    const XL = K.land(lt - 0.48, K.Presets.Dot, 3);
    let xs = XL.s * (1 + 0.1 * this.xHov.v) * K.press(t - this.xPressAt, 1), xa = XL.a;
    if (this.xGoneAt !== null) { const D = K.dry(t - this.xGoneAt, 2); xs *= D.s; xa *= D.a; }
    css(this.xW, { opacity: xa.toFixed(3), transform: `scale(${xs.toFixed(4)})` });
    const sq = clamp(this.xSq.x * 0.11, -0.16, 0.16);
    this.xJ.style.transform = `scale(${(1 + sq).toFixed(4)}, ${(1 - sq).toFixed(4)})`;
    this.xHi.style.opacity = (0.16 * this.xHov.v).toFixed(3);
    // MATCH FOUND!: a lime band runs along the Top Edge (0.5 s), the edge + a glow under it stay lime and fade (1 s)
    const fl = t - this.foundAt;
    if (fl >= 0 && fl < 0.6) { this.band.style.opacity = (fl < 0.5 ? 1 : 1 - (fl - 0.5) / 0.1).toFixed(3); this.band.style.left = px(lerp(-190, BN.pw + 20, outCubic(fl / 0.5))); }
    else this.band.style.opacity = 0;
    const g = fl < 0 ? 0 : fl < 0.12 ? fl / 0.12 : Math.max(0, 1 - (fl - 0.12) / 1.0);
    this.glow.style.opacity = g.toFixed(3);
    this.edge.style.background = g > 0.001 ? `rgba(178,240,44,${(0.06 + 0.94 * g).toFixed(3)})` : "rgba(255,255,255,0.06)";
  }
}
const banner = new Banner(dockE);

// ------------------------------------------------------------------ the InkShot Gamemodes screen (Figma 962:26)
// The four competitive cards are rebuilt from their layers (picture, Bottom Shade, Gloss, Title, Subtitle, 3 px border)
// so the title can turn yellow on hover; Ranked and the three arcade cards are their own Figma renders (get_screenshot,
// 1x), clipped to the 8 px corners, with the design's outer shadows redrawn.
const GM_CARDS = [
  { k: "1v1", name: "Duel1v1Card", x: 354, y: 152, w: 330, h: 436, pic: "pic_1v1.png", picBox: [3, 2, 327, 431], grad: ["#7a8cff", "#3a3ac8", "#160a5a"], shade: [174.4, 261.6], gloss: 152.6,
    title: { t: "1v1", size: 92, cx: 167.89, top: 20.46, sh: 6.44, st: 6.4 }, sub: { t: "Face one rival. Winner takes all!", size: 16, cx: 165.72, top: 121.35 }, shadow: false, mode: "1V1" },
  { k: "2v2", name: "Duo2v2Card", x: 700, y: 152, w: 520, h: 212, pic: "pic_2v2.png", picBox: [3, 3, 514, 206], grad: ["#9ce6ff", "#4fb4f2", "#2e8a3a"], shade: [84.8, 127.2], gloss: 74.2,
    title: { t: "2v2", size: 76, cx: 261.32, top: 47.71, sh: 5.32, st: 5.3 }, sub: { t: "Team up with a friend!", size: 17, cx: 260.87, top: 127.54 }, shadow: true, mode: "2V2" },
  { k: "3v3", name: "Trio3v3Card", x: 700, y: 375, w: 252, h: 212, pic: "pic_3v3.png", picBox: [3, 3, 246, 206], grad: ["#ffc27a", "#f0742a", "#6a1a06"], shade: [84.8, 127.2], gloss: 74.2,
    title: { t: "3v3", size: 60, cx: 127.4, top: 14.42, sh: 4.2, st: 4.2 }, sub: { t: "Teams of three", size: 15, cx: 126.21, top: 76.81 }, shadow: true, mode: "3V3" },
  { k: "4v4", name: "Squad4v4Card", x: 968, y: 376, w: 252, h: 212, pic: "pic_4v4.png", picBox: [3, 3, 246, 206], grad: ["#7ff2e2", "#1aa8b8", "#062a4a"], shade: [84.8, 127.2], gloss: 74.2,
    title: { t: "4v4", size: 60, cx: 126.43, top: 14.9, sh: 4.2, st: 4.2 }, sub: { t: "Teams of four", size: 15, cx: 126.66, top: 76.81 }, shadow: true, mode: "4V4" },
  { k: "ranked", name: "RankedCard", x: 1236, y: 152, w: 330, h: 436, img: "card_ranked.png", iw: 366, ih: 472, off: [18, 18], shadow: true, glow: true },
  { k: "gungame", name: "GunGameCard", x: 354, y: 642, w: 393, h: 210, img: "card_gungame.png", iw: 413, ih: 230, off: [10, 4], shadow: true },
  { k: "tdm", name: "TeamDeathmatchCard", x: 763, y: 642, w: 394, h: 210, img: "card_tdm.png", iw: 414, ih: 230, off: [10, 4], shadow: true, live: true },
  { k: "ffa", name: "FreeForAllCard", x: 1173, y: 642, w: 393, h: 210, img: "card_ffa.png", iw: 413, ih: 230, off: [10, 4], shadow: true },
];
const gmDim = el("div", "abs", GM); css(gmDim, { left: 0, top: 0, width: "1920px", height: "1080px", background: "rgba(0,0,0,0.18)" });
function gmHeader(top, icon, box, sign) {
  const h = el("div", "abs", GM); css(h, { left: "354px", top: px(top), width: "1212px", height: "24px", transformOrigin: "606px 12px" });
  el("div", "abs", h).style.cssText = "position:absolute;left:694px;top:10px;width:518px;height:3px;border-radius:2px;background:linear-gradient(90deg, rgba(226,210,255,0.95), rgba(226,210,255,0.15));";
  el("div", "abs", h).style.cssText = "position:absolute;left:0px;top:9px;width:488px;height:3px;border-radius:2px;background:linear-gradient(90deg, rgba(226,210,255,0.15), rgba(226,210,255,0.95));";
  const lab = el("div", "gmHead", h, "COMPETITIVE"); css(lab, { left: "606px", top: "13.5px", fontSize: px(20 * FK), transform: "translate(-50%, -50%)" });
  const ic = el("img", "", h); ic.src = icon; css(ic, { position: "absolute", left: px(box[0]), top: px(box[1]), width: px(box[2]), height: px(box[3]) });
  return { e: h, sign };
}
const gmHeads = [gmHeader(117, "art/gm/icon_competitive.png", [497.4, -1, 24, 24], 1), gmHeader(604, "art/gm/icon_arcade.png", [505, -1, 22, 21], -1)];
class GMCard {
  constructor(d, idx) {
    this.d = d; this.idx = idx; this.sign = idx % 2 === 0 ? 1 : -1; this.delay = 0.08 + 0.12 * idx; // GamemodesModel.cardDelay x InkSplat.TimeScale
    const w = this.root = el("div", "abs", GM); css(w, { left: px(d.x), top: px(d.y), width: px(d.w), height: px(d.h), transformOrigin: "50% 50%" });
    const shadows = [];
    if (d.shadow) shadows.push("0 6px 10px rgba(0,0,0,0.55)");
    if (d.glow) shadows.push("0 0 18px rgba(176,74,248,0.35)");
    this.box = el("div", "abs", w); css(this.box, { left: 0, top: 0, width: "100%", height: "100%", borderRadius: "8px", overflow: "hidden", boxShadow: shadows.join(", ") || "none" });
    if (d.pic) {
      css(this.box, { background: `linear-gradient(${d.grad[0]}, ${d.grad[1]} 55%, ${d.grad[2]})` });
      const pic = el("img", "", this.box); pic.src = `art/gm/${d.pic}`;
      css(pic, { position: "absolute", left: px(d.picBox[0]), top: px(d.picBox[1]), width: px(d.picBox[2]), height: px(d.picBox[3]), borderRadius: "5px", objectFit: "cover" });
      el("div", "abs", this.box).style.cssText = `position:absolute;left:0;top:${d.shade[0]}px;width:100%;height:${d.shade[1]}px;background:linear-gradient(rgba(0,0,0,0), rgba(0,0,0,0.62));`;
      el("div", "abs", this.box).style.cssText = `position:absolute;left:0;top:0;width:100%;height:${d.gloss}px;background:linear-gradient(rgba(255,255,255,0.16), rgba(255,255,255,0));`;
      this.title = el("div", "bt gmT", this.box, d.title.t);
      css(this.title, { left: px(d.title.cx), top: px(d.title.top + 0.07 * d.title.size), fontSize: px(d.title.size * FK), WebkitTextStroke: `${(d.title.st * 2).toFixed(1)}px rgba(10,10,20,0.95)`, textShadow: `0 ${d.title.sh}px 0 rgba(0,0,0,0.45)`, transform: "translateX(-50%)" });
      this.sub = el("div", "bt gmS", this.box, d.sub.t);
      css(this.sub, { left: px(d.sub.cx), top: px(d.sub.top + 0.07 * d.sub.size), fontSize: px(d.sub.size * FK), textShadow: "0 1.5px 0 rgba(0,0,0,0.45)", transform: "translateX(-50%)" });
      if (d.shadow) el("div", "abs", this.box).style.cssText = "position:absolute;left:3px;top:3px;right:3px;bottom:3px;border-radius:5px;box-shadow:inset 0 -3px 0 rgba(0,0,0,0.4), inset 0 2px 0 rgba(255,255,255,0.25);";
      el("div", "abs", this.box).style.cssText = "position:absolute;left:0;top:0;right:0;bottom:0;border-radius:8px;box-sizing:border-box;border:3px solid rgba(0,0,0,0.85);";
    } else {
      const im = el("img", "", this.box); im.src = `art/gm/figma/${d.img}`;
      css(im, { position: "absolute", left: px(-d.off[0]), top: px(-d.off[1]), width: px(d.iw), height: px(d.ih) });
    }
    if (d.live) { // the live Join card (GamemodesScreen_V2): lime inner outline, NOW PLAYING chip, the round strip + JOIN
      el("div", "abs", this.box).style.cssText = "position:absolute;left:0;top:0;right:0;bottom:0;border-radius:8px;box-shadow:inset 0 0 0 3px #b2f02c;";
      el("div", "chip", this.box, "NOW PLAYING").style.cssText += "left:10px;top:11px;";
      const strip = el("div", "abs", this.box); css(strip, { left: "7px", top: "171px", width: "380px", height: "28px", borderRadius: "14px", background: "rgba(10,7,18,0.86)", boxShadow: "inset 0 0 0 2px rgba(178,240,44,0.85)" });
      el("div", "abs", strip).style.cssText = "position:absolute;left:12px;top:9.5px;width:9px;height:9px;border-radius:50%;background:#b2f02c;";
      this.liveText = el("div", "abs mont", strip, ""); css(this.liveText, { left: "28px", top: "0px", lineHeight: "28px", fontSize: "13.5px", fontWeight: 700, color: "#fff", whiteSpace: "nowrap" });
      const join = el("div", "abs mont", strip, "JOIN"); css(join, { right: "4px", top: "4px", width: "62px", height: "20px", borderRadius: "10px", background: "linear-gradient(#e6ff74, #a9e42c)", color: "#1a1a1a", fontSize: "13px", lineHeight: "20px", textAlign: "center" });
    }
    if (d.mode) { // addition: the card you are searching for wears a lime outline + a SEARCHING chip with the live time
      this.searchGlow = el("div", "abs", this.box); this.searchGlow.style.cssText = "position:absolute;left:0;top:0;right:0;bottom:0;border-radius:8px;box-shadow:inset 0 0 0 3px #b2f02c;display:none;";
      this.chip = el("div", "chip", this.box, "SEARCHING 0:00"); this.chip.style.cssText += "left:10px;top:11px;display:none;";
    }
    this.reset();
  }
  reset() { this.h = 0; this.target = 0; this.p = 1; this.pressUntil = -100; }
  step(dt) { this.h = approach(this.h, this.target, dt, 18); this.p = approach(this.p, G.t < this.pressUntil ? 0.97 : 1, dt, 36); }
  get center() { return [this.d.x + this.d.w / 2, this.d.y + this.d.h / 2]; }
  render(t) {
    let s = 1, r = 0, vis = true;
    const e = G.gm.entranceAt;
    if (e !== null && t - e < 3) { const L = K.land(t - e - this.delay, K.Presets.Splat, 4, this.sign); s = L.s; r = L.r; vis = L.a > 0; }
    s *= (1 + 0.04 * this.h) * this.p;
    css(this.root, { visibility: vis ? "visible" : "hidden", transform: `translate(0px, ${px(-6 * this.h)}) rotate(${r.toFixed(2)}deg) scale(${s.toFixed(4)})` });
    if (this.title) this.title.style.color = mix("#ffffff", YELLOW, this.h);
    if (this.liveText) { const left = Math.max(0, 222 - t); this.liveText.textContent = `Team Deathmatch on Tidewater • ${clock(Math.ceil(left))}`; }
    if (this.chip) {
      const on = G.search && G.search.card === this.d.k && G.search.chip;
      this.chip.style.display = on ? "" : "none"; this.searchGlow.style.display = on ? "" : "none";
      if (on) this.chip.textContent = `SEARCHING ${clock(banner.secs(t))}`;
    }
  }
}
const gmCards = GM_CARDS.map((d, i) => new GMCard(d, i));
const gmByKey = Object.fromEntries(gmCards.map((c) => [c.d.k, c]));
// party row (Figma 962:539: four 95 px slots, 99 px apart), BACK (962:490), version line (962:514)
const gmParty = el("div", "abs", GM); css(gmParty, { left: "764px", top: "915px", width: "392px", height: "95px", transformOrigin: "196px 47.5px" });
for (let i = 0; i < 4; i++) {
  const slot = el("div", "abs", gmParty); css(slot, { left: px(i * 99), top: 0, width: "95px", height: "95px", borderRadius: "5px", background: "linear-gradient(#262626, #0b0b0b)", boxShadow: "inset 0 0 0 3px rgba(102,102,102,0.85)", overflow: "hidden" });
  if (i === 0) { const a = el("img", "", slot); a.src = "art/av_Liam.png"; css(a, { position: "absolute", left: "2.85px", top: "2.85px", width: "89.3px", height: "89.3px", borderRadius: "2px" }); }
  else { const p = el("img", "", slot); p.src = "art/gm/plus.png"; css(p, { position: "absolute", left: "32.8px", top: "32.7px", width: "27px", height: "27px", filter: "brightness(0.416)" }); }
}
const gmBack = el("div", "abs", GM); css(gmBack, { left: "94px", top: "952px", width: "180px", height: "68px", borderRadius: "4px", overflow: "hidden", background: "linear-gradient(#e8202a, #b5101a 55%, #7a0610)", transformOrigin: "50% 50%" });
el("div", "abs", gmBack).style.cssText = "position:absolute;left:0;top:0;width:180px;height:32.64px;background:linear-gradient(rgba(255,255,255,0.22), rgba(255,255,255,0));";
{ const l = el("div", "bt gmT", gmBack, "BACK"); css(l, { left: "89.43px", top: px(18.6 + 0.07 * 26), fontSize: px(26 * FK), WebkitTextStroke: "5px rgba(42,2,4,0.85)", textShadow: "0 2px 0 rgba(0,0,0,0.45)", transform: "translateX(-50%)" }); }
const gmVer = el("div", "abs mont", GM, "v12544 (BETA) • United States • 31ms");
css(gmVer, { left: "960.2px", top: "1057.1px", transform: "translate(-50%, -50%)", fontSize: "18px", fontStyle: "italic", color: "rgba(255,255,255,0.32)", whiteSpace: "nowrap" });

// ------------------------------------------------------------------ the scene clock and actions
let G = null, current = "figma", currentCaps = false;
const SECTIONS = ["hotbar", "spawn", "party", "currency", "gear", "version", "banner"]; // "banner": phone layout only
function settleAll() {
  BTNS.forEach((d) => { btns[d.k].landAt = -100; });
  spawn.landAt = -100; spawn.textAt = -100; spawn.shineFrom = 0.3;
}
// M2 quick pop (the banner pops with the HUD, 0.03 s after the bar)
function quickPop(t0) { const delays = { hotbar: 0, spawn: 0.04, currency: 0.07, party: 0.09, gear: 0.1, version: 0.1 }; for (const k in delays) G.pop[k] = t0 + delays[k]; }
function hoverOnly(k) {
  BTNS.forEach((d) => btns[d.k].hover(d.k === k)); spawn.hover(k === "spawn");
  if (k === "spawn") { spawn.dripFrom = G.t; spawn.dripStopN = 1e9; }
  else if (spawn.dripFrom !== null && spawn.dripStopN > 1e8) spawn.dripStopN = Math.floor((G.t - spawn.dripFrom) / 1.4) + 1;
  G.hoverKey = k;
}
// M7 (the five buttons) and M8 (SPAWN, without the SPAWNING title: here it opens the mode pick)
function pressBtn(k) {
  const b = btns[k]; b.pressAt = G.t;
  const [cx, cy] = b.screenCenter;
  fxRing(cx, cy, 70, INK[k].ink, G.t, 1.2, 12); fxDrops(cx, cy, 56, INK[k].ink, G.t, 9, 31 + k.length, { ts: 1.3, Gravity: 900 });
}
function pressSpawn() {
  spawn.pressAt = G.t; const [x, y] = spawn.screenCenter;
  fxRing(x, y, 160, INK.spawn.ink, G.t, 1.3, 16); fxDrops(x, y, 150, INK.spawn.ink, G.t, 10, 9, { ts: 1.4, Gravity: 900 });
}
// G1: today's menu-open wipe in lobby lime from the pressed button; the screen waits under it and lands when the hole opens
function openGm(from) {
  const [x, y] = from === "spawn" ? spawn.screenCenter : btns[from].screenCenter;
  WIPES.push({ at: G.t, x, y, color: LOBBY_INK, hold: 0.35 });
  G.gm = { at: G.t + 0.97, entranceAt: G.t + 0.97, closeAt: null };
  G.dockAt = G.t + 0.62;
  gmCards.forEach((c) => c.reset());
}
function gmHover(k) { gmCards.forEach((c) => { c.target = c.d.k === k ? 1 : 0; }); }
// G4: a queue card press = dip x0.97 (live) + a lime splash (addition)
function gmPress(k) {
  const c = gmByKey[k]; c.pressUntil = G.t + 0.12;
  const [x, y] = c.center; const r = Math.min(c.d.w, c.d.h) * 0.42;
  fxRing(x, y, r, LIME, G.t, 1.2, 12); fxDrops(x, y, r * 0.9, LIME, G.t, 9, 50 + k.length, { ts: 1.3, Gravity: 900 });
}
// G5: the quick Back (no wipe): the screen fades 0.25 s, then the lobby HUD quick-pops (M2)
function gmClose() { G.gm.closeAt = G.t; G.dockAt = null; G.dock.target = 0; }
function gmGone() { G.gm = { at: null, entranceAt: null, closeAt: null }; gmHover(null); quickPop(G.t); }
function queue(card) { const mode = gmByKey[card].d.mode; banner.land(G.t, mode); G.search = { card, mode, chip: true }; }
function switchSearch(card) { const mode = gmByKey[card].d.mode; banner.switchMode(G.t, mode); G.search = { card, mode, chip: true }; }

function newSim(name) {
  G = { t: 0, name, ev: [], fired: 0, hoverKey: null, pop: {}, phone: null, search: null, gm: { at: null, entranceAt: null, closeAt: null },
    trailLead: new K.Spring(0, 520, 34), trailTail: new K.Spring(0, 150, 20), trailOn: new K.Ease(0, 0.12, 0.2), trailColor: INK.loadout.ink,
    dock: new K.Spring(0, 260, 22), dockAt: null };
  FX.length = 0; WIPES.length = 0;
  hud.style.display = ""; bgE.style.display = ""; skyE.style.display = ""; sheetE.style.display = "none"; stage.style.background = "";
  bgE.style.backgroundImage = "url(art/bg_lobby_clean.jpg)";
  Object.values(btns).forEach((b) => b.reset()); spawn.reset(); banner.reset(); gmCards.forEach((c) => c.reset());
  money.coins.value = 24890; money.gems.value = 0;
  btns.loadout.badgeN = 2; btns.inventory.badgeN = 1; btns.shop.badgeN = 1; // real counts only (D12)
  const d = DEMOS[name];
  settleAll();
  G.ev = (d.events || []).slice().sort((a, b) => a[0] - b[0]);
  G.cursor = d.cursor || null; G.clicks = d.clicks || [];
  if (d.setup) d.setup();
  return G;
}
function stepSim(dt) {
  G.t += dt;
  while (G.fired < G.ev.length && G.ev[G.fired][0] <= G.t + 1e-9) { G.ev[G.fired][1](); G.fired++; }
  Object.values(btns).forEach((b) => b.step(dt)); spawn.step(dt); banner.step(dt); gmCards.forEach((c) => c.step(dt));
  if (G.dockAt !== null && G.t >= G.dockAt) { G.dock.target = 1; G.dockAt = null; }
  G.dock.step(dt);
  const k = G.hoverKey;
  if (k && btns[k]) {
    const x = btns[k].screenCenter[0];
    if (G.trailOn.v < 0.02) { G.trailLead.set(x); G.trailTail.set(x); }
    G.trailLead.target = x; G.trailTail.target = x; G.trailColor = INK[k].ink; G.trailOn.target = 1;
  } else G.trailOn.target = 0;
  G.trailLead.step(dt); G.trailTail.step(dt); G.trailOn.step(dt);
}

function sectionTransform(k, t) {
  let s = 1;
  const p = G.pop[k]; if (p !== undefined) s *= quick(t - p);
  let pre = "";
  if (G.phone) { const L = G.phone[k]; pre = `translate(${px(L.tx)}, ${px(L.ty)}) scale(${L.s.toFixed(4)}) `; }
  return { transform: `${pre}scale(${s.toFixed(4)})` };
}

function render() {
  const t = G.t;
  const d = DEMOS[current];
  // camera (the banner close-up): screen = s * design + (tx, ty)
  const z = d.zoom;
  view.style.transform = z ? `translate(${px(z.tx)}, ${px(z.ty)}) scale(${z.s})` : "";
  for (const k of SECTIONS) css(W[k], sectionTransform(k, t));
  BTNS.forEach((b) => btns[b.k].render(t));
  spawn.render(t);
  banner.render(t);
  { const dk = G.dock.x; dockE.style.transform = `translate(0px, ${px(DOCK_DY * dk)}) scale(${(1 - (1 - DOCK.s) * dk).toFixed(4)})`; }
  const on = G.trailOn.v;
  if (on > 0.01) {
    const a = G.trailLead.x, b = G.trailTail.x, lo = Math.min(a, b), hi = Math.max(a, b), stretch = hi - lo;
    css(trail, { left: px(lo - 58), width: px(stretch + 116), opacity: (0.9 * on).toFixed(3), height: px(66 - Math.min(26, stretch * 0.08)), top: px(952 + Math.min(13, stretch * 0.04)),
      background: `radial-gradient(ellipse at 50% 40%, ${G.trailColor}, ${G.trailColor} 55%, rgba(0,0,0,0) 72%)` });
  } else trail.style.opacity = 0;
  for (const k of ["coins", "gems"]) {
    const m = money[k]; m.text.textContent = fmt(m.value);
    const addX = Math.max(98 + m.text.offsetWidth + 11, 160); m.add.style.left = px(addX - 4);
  }
  // the Gamemodes screen (G1-G5): shown from the wipe's hole; the quick Back fades it 0.25 s; the HUD hides under it
  const gm = G.gm;
  const showing = gm.at !== null && t >= gm.at;
  let ga = 1, gs = 1; if (showing && gm.closeAt !== null && t > gm.closeAt) { const u = u01(t - gm.closeAt, 0.25); gs = 1 - 0.06 * u; ga = 1 - u; }
  GM.style.display = showing ? "" : "none";
  if (showing) {
    css(GM, { opacity: ga.toFixed(3), transform: `scale(${gs.toFixed(4)})` });
    const e = gm.entranceAt;
    for (const h of gmHeads) { const L = K.land(e !== null ? t - e : 99, K.Presets.Stamp, 4, h.sign); css(h.e, { visibility: L.a > 0 ? "visible" : "hidden", transform: `rotate(${L.r.toFixed(2)}deg) scale(${L.s.toFixed(4)})` }); }
    gmCards.forEach((c) => c.render(t));
    const P = K.land(e !== null ? t - e - 0.8 : 99, K.Presets.Panel, 4, 1); css(gmParty, { visibility: P.a > 0 ? "visible" : "hidden", transform: `rotate(${P.r.toFixed(2)}deg) scale(${P.s.toFixed(4)})` });
    const B = K.land(e !== null ? t - e - 0.88 : 99, K.Presets.Panel, 4, -1); css(gmBack, { visibility: B.a > 0 ? "visible" : "hidden", transform: `rotate(${B.r.toFixed(2)}deg) scale(${B.s.toFixed(4)})` });
  }
  hud.style.opacity = showing && (gm.closeAt === null || t < gm.closeAt + 0.25) ? 0 : 1;
  renderFxList(FX, fxSvg, t, fxNodes);
  renderWipes(t);
  if (d.sheet) renderSheet(t);
  // cursor (stage space; the demo's camera is applied to design-space waypoints)
  const toScr = (x, y) => (z ? [x * z.s + z.tx, y * z.s + z.ty] : [x, y]);
  if (G.cursor && currentCaps !== "nocursor") {
    const c = G.cursor; let x = c[0][1], y = c[0][2];
    for (let i = 0; i < c.length - 1; i++) {
      const [t0, x0, y0] = c[i], [t1, x1, y1] = c[i + 1];
      if (t >= t0 && t <= t1) { const u = inOutSine(u01(t - t0, t1 - t0)); x = lerp(x0, x1, u); y = lerp(y0, y1, u); break; }
      if (t > t1) { x = x1; y = y1; }
    }
    [x, y] = toScr(x, y);
    let cs = 1;
    for (const ct of G.clicks) { const lt = t - ct; if (lt >= 0 && lt < 0.18) cs = Math.min(cs, 1 - 0.18 * Math.sin(Math.PI * lt / 0.18)); }
    cursorE.style.display = ""; css(cursorE, { transform: `translate(${px(x)}, ${px(y)}) scale(${cs.toFixed(3)})` });
    const last = G.clicks.filter((ct) => ct <= t).pop();
    if (last !== undefined && t - last < 0.45) { const u = (t - last) / 0.45; clickRing.setAttribute("cx", x + 4); clickRing.setAttribute("cy", y + 4); clickRing.setAttribute("r", (10 + 34 * outCubic(u)).toFixed(1)); clickRing.setAttribute("opacity", (0.9 * (1 - u)).toFixed(3)); }
    else clickRing.setAttribute("opacity", 0);
  } else { cursorE.style.display = "none"; clickRing.setAttribute("opacity", 0); }
  clickSvg.appendChild(clickRing);
  if (currentCaps === true && d.cap) {
    const c = d.cap.find(([a, b]) => t >= a && t < b);
    if (c) {
      capE.style.display = ""; capE.innerHTML = c[2]; capE.style.opacity = clamp(Math.min(t - c[0], c[1] - t) / 0.2, 0, 1).toFixed(3);
      const pos = c[3] !== undefined ? c[3] : d.capTop || 74; // >= 0: top px; < 0: bottom px (grows upwards)
      if (pos < 0) css(capE, { top: "auto", bottom: px(-pos) }); else css(capE, { bottom: "auto", top: px(pos) });
    } else capE.style.display = "none";
    if (d.tag) { tagE.style.display = ""; tagE.textContent = d.tag; }
  } else { capE.style.display = "none"; tagE.style.display = "none"; }
  const sk = currentCaps === true && d.skips ? d.skips.find(([a, b]) => t >= a && t < b) : null;
  if (sk) { skipE.style.display = ""; skipE.textContent = sk[2]; skipE.style.opacity = clamp(Math.min(t - sk[0], sk[1] - t) / 0.15, 0, 1).toFixed(3); } else skipE.style.display = "none";
  if (d.end && t >= d.end[0]) { endE.style.display = ""; endE.innerHTML = d.end[1]; endE.style.opacity = u01(t - d.end[0], 0.35).toFixed(3); } else endE.style.display = "none";
  rbxE.style.display = G.phone ? "" : "none";
}

// ------------------------------------------------------------------ phone layout (844 x 390 pt, safe insets L/R 47, B 21)
// the stage stands for a 1920 x 887 phone screen (2.275 px per pt), as the LobbyHUDNew phone stills. Sections keep their
// design size relative to the height (839 / 1080 = 0.777) x the phone scale (D11 x1.2); the banner sits top-centre under
// the Roblox top bar (58 pt = 132 px) with a 6 pt gap.
function phoneLayout(mul) {
  const k = 839 / 1080, m = mul;
  const L = {};
  const place = (key, X, Y, s) => { const ox = +W[key].dataset.ox, oy = +W[key].dataset.oy; L[key] = { tx: X - ox, ty: Y - oy, s }; };
  place("hotbar", 960, 839 - (1080 - 990) * k * m, k * m);
  place("spawn", 960, 839 - (1080 - 830) * k * m, k * m);
  place("party", 960 + (1000 - 960) * k * m, 839 - (1080 - 712) * k * m, k * m);
  place("version", 960, 839 - (1080 - 1055) * k * m, k * m);
  place("currency", 107 + 150 * k * m, 839 - (1080 - 950) * k * m, k * m);
  place("gear", 1813 - (1920 - GEAR.cx) * k, 132 + 52 * k, k);
  place("banner", BN.x + BN_CX, 132 + 14 + BN_CY * k * m, k * m);
  return L;
}
// the Roblox top bar (phone): the round Roblox button and the menu pill, 44 pt, inside the left safe inset
{
  const b = el("div", "rbx", rbxE); css(b, { left: "125px", top: "16px", width: "100px", height: "100px", borderRadius: "50%" });
  b.innerHTML = `<svg width="100" height="100" viewBox="0 0 100 100"><g transform="translate(50 50) rotate(15)"><rect x="-21" y="-21" width="42" height="42" rx="6" fill="#fff"/><rect x="-6" y="-6" width="12" height="12" fill="rgba(18,18,21,0.9)"/></g></svg>`;
  const pill = el("div", "rbx", rbxE); css(pill, { left: "240px", top: "16px", width: "214px", height: "100px", borderRadius: "50px" });
  pill.innerHTML = `<svg width="214" height="100" viewBox="0 0 214 100"><g fill="#fff"><rect x="36" y="34" width="42" height="6" rx="3"/><rect x="36" y="47" width="42" height="6" rx="3"/><rect x="36" y="60" width="42" height="6" rx="3"/></g>
    <path d="M128 32 h46 a8 8 0 0 1 8 8 v22 a8 8 0 0 1 -8 8 h-26 l-12 10 v-10 h-8 a8 8 0 0 1 -8 -8 v-22 a8 8 0 0 1 8 -8 z" fill="none" stroke="#fff" stroke-width="6" stroke-linejoin="round"/></svg>`;
}

// ------------------------------------------------------------------ the states sheet (mm_states.jpg)
let sheet = null;
function renderSheet(t) {
  if (!sheet) {
    sheet = [];
    const t0 = el("div", "sheetLab", sheetE, "Matchmaking banner (Figma 1160:242) · every state"); css(t0, { left: "60px", top: "34px", fontSize: "34px" });
    const sub = el("div", "sheetLab", sheetE, "preview engine · FredokaOne for Fredoka Bold · lime = success · red = cancel"); css(sub, { left: "60px", top: "84px", fontSize: "22px", color: "rgba(255,255,255,0.8)" });
    const L = [
      ["<b>1</b> Searching · dots cycle 3×/s, timer ticks", (b) => { b.land(-10, "1V1"); b.searchAt = -6.6; }],
      ["<b>2</b> ✖ hover · jelly wobble, ×1.1, brighter", (b) => { b.land(-10, "2V2"); b.searchAt = -11.6; b.xHov.v = b.xHov.target = 1; }],
      ["<b>3</b> ✖ press · shake, CANCELLED, then dries away", (b) => { b.land(-10, "2V2"); b.searchAt = -11.6; b.st = "cancel"; b.statusSlide = false; b.frozen = 12; }],
      ["<b>4</b> ★ D4 · nobody by 0:20 → ADDING BOTS...", (b) => { b.land(-10, "3V3"); b.searchAt = -20.6; b.st = "bots"; b.statusSlide = false; }],
      ["<b>5</b> MATCH FOUND! · lime flash on the top edge · ✖ dries", (b) => { b.land(-10, "3V3"); b.searchAt = -24; b.found(-0.22); b.fx = []; }],
      ["<b>6</b> TELEPORTING... · ✖ dried away", (b) => { b.land(-10, "4V4"); b.searchAt = -31; b.frozen = 31; b.st = "tp"; b.statusSlide = false; b.xGoneAt = -5; }],
      ["<b>7</b> ★ D5 solo playlist · SOLO · STARTING...", (b) => { b.land(-10, "SOLO"); b.searchAt = 0; b.frozen = 0; b.st = "start"; b.statusSlide = false; }],
      ["<b>8</b> Switch the search · 1V1 → 3V3 (mid-flip)", (b) => { b.land(-10, "1V1"); b.switchMode(-0.12, "3V3"); }],
    ];
    L.forEach(([label, set], i) => {
      const col = i % 2, row = Math.floor(i / 2);
      const x = 230 + col * 820, y = 210 + row * 214;
      const lab = el("div", "sheetLab", sheetE, label); css(lab, { left: px(x - 10), top: px(y - 50) });
      const b = new Banner(sheetE, x, y); set(b); b.staticDots = true; sheet.push(b);
    });
  }
  sheet.forEach((b) => b.render(0));
}

// ------------------------------------------------------------------ demos
const C = () => ({
  loadout: btns.loadout.screenCenter, inventory: btns.inventory.screenCenter, shop: btns.shop.screenCenter, gamemodes: btns.gamemodes.screenCenter, pass: btns.pass.screenCenter,
  spawn: spawn.screenCenter, x: banner.xCenter,
});
const at = (k, dx = 0, dy = 0) => { const c = C()[k]; return [c[0] + dx, c[1] + dy]; };
const card = (k, dx = 0, dy = 0) => { const c = gmByKey[k].center; return [c[0] + dx, c[1] + dy]; };
// the banner close-up camera: x1.6, the panel's centre at (960, 300) on screen
const LOBY = 200, GMY = -12; // captions: lobby phase under the banner (top 200), Gamemodes phase along the bottom (bottom 12)
const ZOOM = { s: 1.6, tx: 960 - 1.6 * (BN.x + BN_CX), ty: 300 - 1.6 * (BN.y + BN_CY) };
const DEMOS = {
  // the Figma frame as drawn (calibration): 1V1 / MATCHMAKING... / 0:46, static dots, the frame's numbers
  figma: { dur: 1, setup() { bgE.style.backgroundImage = "url(art/bg_figma.jpg)"; banner.land(-10, "1V1"); banner.staticDots = true; banner.frozen = 46; for (const d of BTNS) btns[d.k].badgeN = 2; money.coins.value = 2229879; money.gems.value = 21966; } },
  gmrest: { dur: 1, setup() { G.gm = { at: -5, entranceAt: null, closeAt: null }; } },
  mm_spawn: {
    dur: 14.5, tag: "Matchmaking · 1  SPAWN → mode pick (the test, ★ D1)",
    cursor: [[0, 1450, 640], [0.8, ...at("spawn", 30, 0)], [1.9, ...at("spawn", 30, 0)], [3.9, ...card("1v1", 20, 60)], [5.85, ...card("1v1", 20, 60)], [6.35, ...card("2v2", 30, 40)], [8.2, ...card("2v2", 30, 40)], [9.6, 1240, 560], [14.5, 1240, 560]],
    clicks: [1.45, 7.4],
    events: [[0.75, () => hoverOnly("spawn")], [1.45, () => pressSpawn()], [1.67, () => openGm("spawn")], [2.64, () => hoverOnly(null)],
      [4.6, () => gmHover("1v1")], [6.2, () => gmHover("2v2")], [7.4, () => gmPress("2v2")], [7.7, () => gmClose()], [7.95, () => gmGone()], [8.12, () => queue("2v2")]],
    cap: [[0.2, 1.4, "The lobby at rest (LobbyHUDNew): only SPAWN breathes", LOBY], [1.4, 2.65, "★ D1 test: <b>SPAWN opens the mode pick</b> · squash + lime splash (M8)", LOBY],
      [2.65, 4.5, "The lime wipe opens <b>Gamemodes</b> · the cards land as ink splats", GMY],
      [4.5, 7.35, "Hover = the live card look: <b>lift 6 · ×1.04 · yellow title</b>", GMY], [7.35, 8.1, "Pick <b>2v2</b>: dip ×0.97 + lime splash · quick Back (no wipe)", GMY],
      [8.1, 10.4, "The lobby pops back and the <b>matchmaking banner</b> lands: 2V2 · MATCHMAKING... · 0:00", LOBY],
      [10.4, 14.5, "While searching only the dots (3×/s) and the timer move · ✖ cancels", LOBY]],
  },
  mm_gamemodes: {
    dur: 12.2, tag: "Matchmaking · 2  Gamemodes → queue · switch the search",
    cursor: [[0, 1500, 640], [0.5, ...at("gamemodes", 4, -6)], [1.3, ...at("gamemodes", 4, -6)], [2.7, ...card("1v1", 20, 60)], [3.55, ...card("1v1", 20, 60)], [5.4, ...at("gamemodes", 4, -6)], [6.6, ...at("gamemodes", 4, -6)],
      [8.6, ...card("3v3", 10, 40)], [9.9, ...card("3v3", 10, 40)], [11.0, 1330, 470], [12.2, 1330, 470]],
    clicks: [0.9, 3.3, 6.0, 9.3],
    events: [[0.55, () => hoverOnly("gamemodes")], [0.9, () => pressBtn("gamemodes")], [1.12, () => openGm("gamemodes")], [2.08, () => hoverOnly(null)],
      [2.75, () => gmHover("1v1")], [3.3, () => gmPress("1v1")], [3.55, () => gmClose()], [3.8, () => gmGone()], [3.97, () => queue("1v1")],
      [5.45, () => hoverOnly("gamemodes")], [6.0, () => pressBtn("gamemodes")], [6.22, () => openGm("gamemodes")], [7.18, () => hoverOnly(null)],
      [8.65, () => gmHover("3v3")], [9.3, () => { gmPress("3v3"); switchSearch("3v3"); }], [9.55, () => gmClose()], [9.8, () => gmGone()]],
    cap: [[0.2, 2.1, "Gamemodes (M7): press + splash → today's lime wipe opens <b>your Gamemodes screen</b>", LOBY], [2.1, 3.3, "Cards land as ink splats · hover = lift 6, ×1.04, yellow title", GMY],
      [3.3, 5.4, "Pick <b>1v1</b>: quick Back, the lobby pops back, <b>the banner lands</b> · searching", LOBY], [5.4, 7.2, "Reopen Gamemodes while searching…", LOBY],
      [7.2, 8.3, "★ D8: the banner stays on top, <b>docked ×0.8</b> at the top edge", GMY], [8.3, 9.3, "★ D17: the searched card wears a <b>SEARCHING</b> chip", GMY],
      [9.3, 9.8, "Pick <b>3v3</b> = <b>switch</b>: 1V1 → 3V3, the timer restarts", GMY],
      [9.8, 12.2, "Back in the lobby the banner settles into place · searching <b>3V3</b>", LOBY]],
  },
  mm_banner: {
    dur: 16, tag: "Matchmaking · 3  The banner, close-up (×1.6)", zoom: ZOOM, capTop: -24,
    cursor: [[0, 1540, 400], [3.9, 1540, 400], [4.6, ...at("x", 6, 4)], [6.25, ...at("x", 6, 4)], [7.2, 1500, 330], [16, 1500, 330]],
    clicks: [6.0],
    events: [[0.45, () => { banner.land(G.t, "1V1"); }], [4.7, () => banner.hover(true)], [6.0, () => { banner.cancel(G.t); banner.hover(false); }],
      [7.6, () => banner.land(G.t, "1V1")], [9.0, () => banner.skipTo(G.t, 18)], [10.6, () => banner.bots(G.t)], [12.1, () => banner.found(G.t)], [13.3, () => banner.teleporting(G.t)],
      [14.2, () => WIPES.push({ at: G.t, x: BN.x + BN_CX, y: BN.y + BN_CY, color: LOBBY_INK, hold: 9 })]],
    skips: [[8.95, 10.2, "⏩ 16 s later"]],
    end: [14.85, `<div class="k">next: the teleport screen takes over</div><div class="v">→ mm_teleport</div><div class="s">(mm-teleport's video · kept up across the teleport)</div>`],
    cap: [[0.3, 1.7, "The banner <b>lands</b> like the lobby's jelly buttons (Splat land, 1/4-speed ink)"], [1.7, 4.6, "Searching: <b>MATCHMAKING</b> dots cycle 3×/s · the timer ticks once a second with a small punch"],
      [4.6, 6.0, "✖ hover: <b>jelly wobble</b>, ×1.1, a little brighter"], [6.0, 7.5, "✖ press: red splash · the banner <b>shakes</b> · CANCELLED · then it dries away"],
      [7.5, 10.55, "Queue again…"], [10.55, 12.05, "★ D4: nobody found by <b>0:20</b> → <b>ADDING BOTS...</b>"],
      [12.05, 13.3, "<b>MATCH FOUND!</b> a lime flash runs along the top edge · lime ring + drops · the ✖ dries away (no cancel now)"],
      [13.3, 14.85, "1.2 s later <b>TELEPORTING...</b> · then the lime splat wipe takes over"]],
  },
  // the phone still (mm_phone.jpg): lobby at rest, the banner searching 2V2 0:12
  phone: { dur: 1, setup() { banner.land(-10, "2V2"); banner.searchAt = -11.6; } },
  // the states sheet (mm_states.jpg)
  states: { dur: 1, sheet: true, setup() { hud.style.display = "none"; bgE.style.display = "none"; skyE.style.display = "none"; sheetE.style.display = ""; css(stage, { background: "linear-gradient(rgb(78,152,214), rgb(146,196,226))" }); } },
};

function run(t) {
  if (!G || G.name !== current || t < G.t - 1e-6) newSim(current);
  while (G.t + DT <= t + 1e-9) stepSim(DT);
  render();
}
window.__gp = {
  durations: Object.fromEntries(Object.entries(DEMOS).map(([k, v]) => [k, v.dur])),
  demo(name, captions) { current = name; currentCaps = captions ? true : "nocursor-no"; if (captions === "nocap") currentCaps = false; G = null; run(0); },
  run,
  still(name, t) { current = name; currentCaps = "nocursor"; G = null; run(t); },
  phone(mul) { stage.style.height = "887px"; G.phone = phoneLayout(mul); render(); },
};
const imgs = [...document.images];
await Promise.all(imgs.map((im) => (im.complete ? 0 : new Promise((r) => { im.onload = im.onerror = r; }))));
await document.fonts.load('40px "FredokaLocal"');
try { await Promise.all([document.fonts.load('900 16px "Montserrat"'), document.fonts.load('italic 900 16px "Montserrat"'), document.fonts.load('700 16px "Montserrat"'), document.fonts.load('800 20px "Nunito"')]); } catch { /* offline: fallbacks */ }
await document.fonts.ready;
window.__gp.demo("figma", false);
window.isReady = true;
