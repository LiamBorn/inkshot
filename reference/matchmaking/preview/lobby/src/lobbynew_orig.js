// LobbyHUDNew motion preview: the Figma group "LobbyHUDNew" (Splatoon UI > InkShot, 1049:606) drawn from its own layer
// exports at the frame's exact positions, over a real lobby capture, with the motion this plan proposes (PLAN.md §4).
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

// ------------------------------------------------------------------ stage
const stage = document.getElementById("stage");
const view = el("div", "", stage); view.id = "view";
const bgBlur = el("div", "abs", view); css(bgBlur, { left: "-20px", top: "-20px", width: "1960px", height: "1120px", background: "url(art/bg_lobby_clean.jpg) center / 1920px 1080px no-repeat", filter: "blur(11px) brightness(0.85)", opacity: 0 });
const hud = el("div", "abs", view); css(hud, { left: 0, top: 0, width: "1920px", height: "1080px" });
const scrim = el("div", "abs", hud); css(scrim, { left: 0, top: "760px", width: "1920px", height: "320px", background: "linear-gradient(rgba(10,7,18,0), rgba(10,7,18,0.32))" });
const dripLayer = el("div", "abs", hud); css(dripLayer, { left: 0, top: 0, width: "1920px", height: "1080px" });
const W = {}; // section wrappers (quick pop / focus / phone layout act on these)
for (const [k, ox, oy] of [["hotbar", 960, 990], ["spawn", 959, 830], ["party", 1000, 712], ["currency", 150, 950], ["gear", GEAR.cx, GEAR.cy], ["version", 960, 1055]]) {
  W[k] = el("div", "abs", hud); css(W[k], { left: 0, top: 0, width: "1920px", height: "1080px", transformOrigin: `${ox}px ${oy}px` }); W[k].dataset.ox = ox; W[k].dataset.oy = oy;
}
const barLayer = el("div", "abs", W.hotbar);
const trailLayer = el("div", "abs", W.hotbar); css(trailLayer, { left: 0, top: 0, width: "1920px", height: "1080px" });
const btnLayer = el("div", "abs", W.hotbar);
const fxSvg = sv("svg", { id: "fx", width: 1920, height: 1080, viewBox: "0 0 1920 1080" }, view);
// stand-in screens (the plan does not change them)
const menuE = el("div", "menu", view); menuE.style.display = "none";
const menuT = el("div", "mt f", menuE, "Shop"); const menuS = el("div", "ms", menuE, "");
el("div", "back f", menuE, "Back");
const shotE = el("img", "abs", view); css(shotE, { left: 0, top: 0, width: "1920px", height: "1080px", display: "none" }); shotE.src = "art/screen_gamemodes.jpg";
const passE = el("div", "abs", view); passE.style.display = "none";
const equipE = el("div", "abs", view); css(equipE, { left: 0, top: 0, width: "1920px", height: "1080px", opacity: 0 });
const wipeSvg = sv("svg", { id: "wipe", width: 1920, height: 1080, viewBox: "0 0 1920 1080" }, view);
const capE = el("div", "cap", stage); capE.style.display = "none";
const tagE = el("div", "tag", stage); tagE.style.display = "none";
const cursorE = el("div", "cursor", stage, `<svg width="38" height="50" viewBox="0 0 38 50"><path d="M3 3 L3 40 L12.5 31 L19 46 L25.5 43 L19 28.5 L32 28.5 Z" fill="#fff" stroke="#111" stroke-width="3" stroke-linejoin="round"/></svg>`);
cursorE.style.display = "none";
const clickRing = sv("circle", { r: 0, fill: "none", stroke: "#fff", "stroke-width": 4, opacity: 0 }, fxSvg);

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

// ------------------------------------------------------------------ the five jelly buttons (FavoriteBtn)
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
    // hover shine across the body (live HoverShine, 0.55 s through the Body's ShineMask)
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
    this.landAt = -100; this.pressAt = -100; this.exitAt = null; this.badge0 = 0; this.badgeN = 0; this.badgeText = null; this.badgeLandAt = -100; this.badgeBumpAt = -100; this.badgeHideAt = null;
    this.titleText = this.d.name; this.titleStampAt = -100; this.hoverAt = -100;
  }
  hover(on) { if (on && this.hov.target === 0) { this.sq.vel += 2.4; this.hoverAt = G.t; } if (!on && this.hov.target === 1) this.sq.vel -= 1.2; this.hov.target = on ? 1 : 0; }
  step(dt) { this.hov.step(dt); this.sq.step(dt); }
  render(t) {
    const h = this.hov.v;
    let s = 1, r = 0, a = 1, ty = 0;
    const L = K.land(t - this.landAt, K.Presets.Splat, 4, this.d.k.length % 2 ? 1 : -1);
    s *= L.s; r += L.r; a *= L.a;
    s *= K.press(t - this.pressAt, 1);
    if (this.exitAt !== null) { const u = u01(t - this.exitAt, 0.42); ty += 190 * inCubic(u); }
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
    this.title.textContent = this.titleText;
    this.title.style.color = mix("#ffffff", YELLOW, h);
    const st = pop(t - this.titleStampAt, 0.32, 1.5, 0.94);
    this.title.style.transform = `translate(-50%, -50%) scale(${st.toFixed(3)})`;
    // badge: real counts only. lands from 0 (Dot), bumps on change (x1.32), "9+" above 9, "!" alert, dries away at 0
    let bs = 1, ba = 1;
    const shown = this.badgeN > 0 || this.badgeText;
    if (!shown && this.badgeHideAt === null) { bs = 0; ba = 0; }
    const BL = K.land(t - this.badgeLandAt, K.Presets.Dot, 3); bs *= BL.s; ba *= BL.a;
    bs *= K.punch(t - this.badgeBumpAt, 1.32, 2);
    if (this.badgeHideAt !== null) { const D = K.dry(t - this.badgeHideAt, 2); bs *= D.s; ba *= D.a; }
    this.countE.textContent = this.badgeText || (this.badgeN > 9 ? "9+" : String(Math.max(this.badgeN, this.badge0)));
    css(this.badge, { transform: `scale(${bs.toFixed(3)})`, opacity: ba.toFixed(3) });
  }
  get screenCenter() { return [this.d.x + this.center[0], BTN_Y + this.center[1]]; }
}
const btns = Object.fromEntries(BTNS.map((d) => [d.k, new Btn(d)]));

// ------------------------------------------------------------------ SPAWN (Group 440 > Group 368)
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
    this.hov = new K.Ease(0, 0.18, 0.16); this.sq = new K.Spring(0, 260, 7); this.landAt = -100; this.pressAt = -100; this.exitAt = null;
    this.text = "SPAWN"; this.textAt = -100; this.shineFrom = 0.4; this.dripFrom = null; this.dripStopN = 1e9; this.queued = false; this.confirm = false;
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
    if (this.exitAt !== null) { const D = K.dry(t - this.exitAt, 1.6); s *= D.s; a *= D.a; }
    s *= 1 + 0.06 * h; ty -= 4 * h;
    if (this.confirm) s *= 1 + 0.035 * (0.5 - 0.5 * Math.cos(2 * Math.PI * t / 0.9)); // focus mode: SPAWN is the confirm button
    const breath = (this.queued ? 0.03 : 0.016) * Math.sin((2 * Math.PI * t) / (this.queued ? 0.7 : 2.2));
    const sq = clamp(this.sq.x * 0.1, -0.15, 0.15);
    css(this.root, { opacity: a.toFixed(3), transform: `translate(0px, ${px(ty)}) rotate(${r.toFixed(2)}deg) scale(${s.toFixed(4)})` });
    this.jelly.style.transform = `scale(${(sx * (1 + sq + breath)).toFixed(4)}, ${(sy * (1 - sq - breath)).toFixed(4)})`;
    this.bubbles.forEach((b, i) => {
      const dx = (+b.dataset.cx - this.center[0]) * 0.12 * h, dy = (+b.dataset.cy - this.center[1]) * 0.12 * h;
      const bob = (1.4 + 1.6 * h) * Math.sin(t * (2.4 + 0.5 * i) + i * 1.9);
      b.style.transform = `translate(${px(dx)}, ${px(dy + bob)})`;
    });
    // shine: every 2 s a 0.8 s linear pass (live UiFx.Shine); off while spawning, faster while queued
    const per = this.queued ? 0.9 : 2.0, pass = this.queued ? 0.55 : 0.8;
    const st = t - this.shineFrom;
    const u = st < 0 || (this.text !== "SPAWN" && !this.queued) ? -1 : (st % per) / pass;
    const bw = PARTS.spawn_bodyA.w;
    this.band.style.left = px(u >= 0 && u <= 1 ? lerp(-90, bw + 30, u) : -200);
    // drips while hovered: x1.6 from the top, the drop lets go and falls behind the bar, snap, wobble (1.4 s cycle,
    // half a cycle apart; back to rest after the hover ends)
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
    let txt = this.text;
    if (txt === "SPAWNING") txt += ".".repeat(1 + (Math.floor((t - this.textAt) * 3) % 3));
    this.title.textContent = txt;
    const fit = txt.startsWith("SPAWNING") ? 0.66 : 1;
    this.title.style.transform = `translate(-50%, -50%) scale(${(pop(t - this.textAt, 0.3, 1.35, 0.95) * fit).toFixed(3)})`;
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
  party.me = { e: me, landAt: -100 };
  party.inv = { e: inv, landAt: -100, pressAt: -100, soonAt: -100, center: [1040.5, 712.5] };
}
const money = {};
for (const [k, y, iconKey, addKey] of [["coins", 911, "coin_icon", "coin_add"], ["gems", 991, "gem_icon", "gem_add"]]) {
  const row = el("div", "abs", W.currency); css(row, { left: 0, top: 0, width: "420px", height: "1080px" });
  const icon = partImg(iconKey, row, 0, 0); icon.style.transformOrigin = "50% 50%";
  const text = el("div", "ot f money", row, "0"); css(text, { left: "98px", top: px(y), transform: "translate(0, -50%)" });
  const addW = el("div", "abs", row); const ap = PARTS[addKey]; css(addW, { left: px(ap.x), top: px(ap.y), width: px(ap.w), height: px(ap.h), transformOrigin: "50% 50%" });
  const ai = el("img", "", addW); ai.src = `art/parts/${addKey}.png`; css(ai, { left: 0, top: 0, width: "100%", height: "100%" });
  money[k] = { row, icon, text, add: addW, ap, y, value: 0, from: 0, to: 0, countAt: -100, landAt: -100, flipAt: -100, pressAt: -100, soonAt: -100, ink: INK[k === "coins" ? "coin" : "gem"],
    iconCenter: [PARTS[iconKey].x + 34, PARTS[iconKey].y + 34] };
}
const verE = el("div", "ot f ver light", W.version, "v12544 (BETA) • United States • 31ms"); css(verE, { left: "960px", top: "1055px", transform: "translate(-50%, -50%)" });
const gearE = el("div", "abs", W.gear); css(gearE, { left: px(GEAR.cx - GEAR.w / 2), top: px(GEAR.cy - GEAR.h / 2), width: px(GEAR.w), height: px(GEAR.h), transformOrigin: "50% 50%" });
{
  const w = GEAR.w, h = GEAR.h;
  const dr = el("img", "", gearE); dr.src = "art/gear_drip.png"; css(dr, { left: px(w / 2 + 0.148 * w - 0.661 * w / 2), top: px(h / 2 + 0.343 * h - 0.703 * h / 2), width: px(0.661 * w), height: px(0.703 * h) });
  const fc = el("img", "", gearE); fc.src = "art/gear_face.png"; css(fc, { left: px(w / 2 - 0.004 * w - 1.427 * w / 2), top: px(h / 2 + 0.023 * h - 1.437 * h / 2), width: px(1.427 * w), height: px(1.437 * h) });
  const kh = el("div", "ot f", gearE, "K"); css(kh, { left: px(w / 2), top: px(h / 2 + 64), transform: "translate(-50%, -50%)", fontSize: "24px", WebkitTextStroke: "5px #0a0712", textShadow: "0 1.5px 0 #0a0712" });
}
const soonE = {};
for (const k of ["coins", "gems", "inv"]) { const e = el("div", "soon f", view, "Soon!"); e.style.opacity = 0; soonE[k] = e; }
const noticeE = el("div", "ot f", view, ""); css(noticeE, { left: "960px", top: "628px", transform: "translate(-50%, -50%)", fontSize: "30px", WebkitTextStroke: "6px #0a0712", color: "#fff", opacity: 0 });

// goo trail: an ink puddle under the hovered button that stretches like taffy to the next one (new, D8)
const trail = el("div", "abs", trailLayer);
css(trail, { top: "952px", height: "66px", borderRadius: "33px", filter: "blur(4px)", opacity: 0 });

// ------------------------------------------------------------------ the Equip frame stand-in (LoadoutSelect, unchanged)
{
  const hdr = el("div", "pill abs", equipE); css(hdr, { left: px(960 - 349), top: px(138 - 37), width: "698px", height: "74px", borderRadius: "37px", background: "linear-gradient(#0b0816,#191430)", boxShadow: "inset 0 0 0 3px #0a0712" });
  el("div", "ot f", hdr, "Map: Testing Map").style.cssText += "left:0;right:0;top:12px;font-size:46px;-webkit-text-stroke:8px #0a0712;";
  const hd = el("div", "ot f", equipE, "Weapons"); css(hd, { left: "960px", top: "221px", transform: "translate(-50%,-50%)", fontSize: "70px", WebkitTextStroke: "10px #0a0712", textShadow: "0 3px 0 #0a0712" });
  const guns = ["InkBurstRifle", "InkPistol", "InkGrenade"]; const list = ["InkAK", "InkBurstRifle", "InkShotgun", "InkSniper"];
  const tile = (x, y, s, gun, sel) => { const t = el("div", "abs", equipE); css(t, { left: px(x - s / 2), top: px(y - s / 2), width: px(s), height: px(s), borderRadius: "10px", background: "linear-gradient(#232038,#0e0b1c)", boxShadow: sel ? "inset 0 0 0 4px #fff" : "inset 0 0 0 2px #3a3460" });
    if (gun) { const g = el("img", "", t); g.src = `art/guns/${gun}.png`; css(g, { left: "10%", top: "22%", width: "80%", height: "56%", objectFit: "contain" }); } return t; };
  equipE.slots = guns.map((g, i) => tile(960 + (i - 1) * 104, 368, 96, g, i === 0));
  equipE.list = list.map((g, i) => tile(960 + (i - 1.5) * 100, 612, 88, g, false));
  const hint = el("div", "ot f", equipE, "Pick your weapons, then your abilities · 1–5 pick · F spawn now"); css(hint, { left: "960px", top: "922px", transform: "translate(-50%,-50%)", fontSize: "24px", WebkitTextStroke: "5px #0a0712" });
  const back = el("div", "abs", equipE); css(back, { left: "26px", top: "990px", width: "230px", height: "48px", borderRadius: "24px", background: "#0b0816", boxShadow: "inset 0 0 0 3px #3a3460" });
  el("div", "ot f", back, "Back").style.cssText += "left:0;right:0;top:9px;font-size:28px;-webkit-text-stroke:5px #0a0712;";
  const tagS = el("div", "abs", equipE, "Equip frame (LoadoutSelect) · unchanged"); css(tagS, { left: "960px", top: "52px", transform: "translateX(-50%)", font: "700 20px Nunito, system-ui, sans-serif", color: "rgba(255,255,255,0.7)" });
}
// Pass stand-in: the weekly quests (D2 ★: Pass opens the live Quests panel until a Season Pass is designed)
{
  css(passE, { left: "360px", top: "170px", width: "1200px", height: "700px", borderRadius: "34px", background: "linear-gradient(#2a1748,#120a26)", boxShadow: "inset 0 0 0 6px #0a0712, 0 10px 0 rgba(0,0,0,0.35)" });
  const t = el("div", "ot f", passE, "PASS · This week's quests"); css(t, { left: "0", width: "1200px", top: "50px", fontSize: "60px", WebkitTextStroke: "10px #0a0712" });
  const rows = [["Splat 25 opponents", 12, 25, "+300"], ["Win 3 rounds", 1, 3, "+250"], ["Ink 5,000p of turf", 3400, 5000, "+200"]];
  rows.forEach(([name, a, b, rw], i) => {
    const r = el("div", "abs", passE); css(r, { left: "70px", top: px(170 + i * 150), width: "1060px", height: "120px", borderRadius: "22px", background: "rgba(255,255,255,0.06)", boxShadow: "inset 0 0 0 3px #3b2a63" });
    el("div", "ot f", r, name).style.cssText += "left:34px;top:22px;font-size:38px;-webkit-text-stroke:7px #0a0712;text-align:left;";
    const tr = el("div", "abs", r); css(tr, { left: "34px", top: "76px", width: "760px", height: "22px", borderRadius: "11px", background: "#0b0816" });
    const fi = el("div", "abs", tr); css(fi, { left: 0, top: 0, height: "22px", borderRadius: "11px", width: px(760 * a / b), background: "linear-gradient(#e3f825,#57ce10)" });
    el("div", "ot f", r, `${fmt(a)}/${fmt(b)}`).style.cssText += "left:820px;top:66px;font-size:30px;-webkit-text-stroke:6px #0a0712;text-align:left;";
    el("div", "ot f", r, rw).style.cssText += "left:930px;top:30px;font-size:44px;color:#ffe240;-webkit-text-stroke:8px #0a0712;text-align:left;";
  });
  el("div", "abs", passE, "Live weekly quests (QuestController) · a Season Pass needs its own design").style.cssText = "position:absolute;left:0;width:1200px;top:640px;text-align:center;font:700 22px Nunito,system-ui,sans-serif;color:rgba(255,255,255,0.65);";
}

// ------------------------------------------------------------------ FX (splat rings, droplets, splat blobs, wipes)
const FX = [];
function fxRing(x, y, r, color, at, ts = 1.6, width = 12) { FX.push({ kind: "ring", x, y, r, color, at, ts, width }); }
function fxDrops(x, y, r, color, at, n = 10, seed = 1, o = {}) { FX.push({ kind: "drops", x, y, r, color, at, list: K.drops(n, { Distance: [0.25, 0.9], Size: [9, 20], ...o }, seed), o: { Gravity: 0, ...o }, ts: o.ts || 1.6 }); }
function fxBlob(x, y, r, color, at, seed = 1, hold = 0.25, ts = 2) { FX.push({ kind: "blob", x, y, r, color, at, seed, hold, ts, d: K.blobPath(r, seed, 7, 0.2) }); }
let fxNodes = [];
function renderFx(t) {
  fxNodes.forEach((n) => n.remove()); fxNodes = [];
  for (const f of FX) {
    const lt = t - f.at; if (lt < 0) continue;
    if (f.kind === "ring") {
      const B = K.burst(lt, f.ts); if (B.a <= 0.001) continue;
      fxNodes.push(sv("circle", { cx: f.x, cy: f.y, r: (f.r * B.s).toFixed(2), fill: "none", stroke: f.color, "stroke-width": (f.width * (0.4 + 0.6 * B.a)).toFixed(2), opacity: B.a.toFixed(3) }, fxSvg));
    } else if (f.kind === "drops") {
      for (const d of f.list) {
        const q = K.drop(lt, d, f.r, f.o, f.ts); if (!q) continue;
        const g = sv("g", { transform: `translate(${(f.x + q.x).toFixed(2)},${(f.y + q.y).toFixed(2)}) rotate(${q.rot.toFixed(1)})`, opacity: q.a.toFixed(3) }, fxSvg);
        sv("ellipse", { rx: (q.w / 2).toFixed(2), ry: (q.h / 2).toFixed(2), fill: f.color, stroke: "#0a0712", "stroke-width": 2.2 }, g);
        sv("ellipse", { cx: (-q.w * 0.12).toFixed(2), cy: (-q.h * 0.18).toFixed(2), rx: (q.w * 0.16).toFixed(2), ry: (q.h * 0.14).toFixed(2), fill: "rgba(255,255,255,0.75)" }, g);
        fxNodes.push(g);
      }
    } else if (f.kind === "blob") {
      const L = K.land(lt, K.Presets.Splat, f.ts * 0.5);
      let s = L.s, a = L.a * 0.95;
      const dt2 = lt - (K.landEnd(K.Presets.Splat, f.ts * 0.5) + f.hold);
      if (dt2 > 0) { const D = K.dry(dt2, f.ts); s *= D.s; a *= D.a; }
      if (a <= 0.001) continue;
      const g = sv("g", { transform: `translate(${f.x},${f.y}) rotate(${L.r.toFixed(1)}) scale(${s.toFixed(3)})`, opacity: a.toFixed(3) }, fxSvg);
      sv("path", { d: f.d, fill: f.color, stroke: "#0a0712", "stroke-width": 3 }, g);
      fxNodes.push(g);
    }
  }
  fxSvg.appendChild(clickRing);
}
// SplatWipe (the live SPAWN / menu-open wipe): ink covers the screen from a point, holds, a splat hole opens
const WIPES = [];
let wipeNodes = [];
const WIPE_D = K.blobPath(1, 3, 8, 0.12, 36);
function renderWipes(t) {
  wipeNodes.forEach((n) => n.remove()); wipeNodes = [];
  for (const w of WIPES) {
    const lt = t - w.at; if (lt < 0) continue;
    const coverT = 0.62, holeAt = coverT + w.hold;
    if (w.open !== false && lt > holeAt + 1.2) continue;
    const g = sv("g", {}, wipeSvg); wipeNodes.push(g);
    const id = `m${Math.round(w.at * 1000)}`;
    if (lt >= holeAt && w.open !== false) {
      const u = outCubic(u01(lt - holeAt, 0.95));
      const m = sv("mask", { id }, g);
      sv("rect", { x: 0, y: 0, width: 1920, height: 1080, fill: "#fff" }, m);
      sv("path", { d: WIPE_D, fill: "#000", transform: `translate(960,560) rotate(${(-12 + 18 * u).toFixed(1)}) scale(${(1300 * u).toFixed(1)})` }, m);
      sv("rect", { x: 0, y: 0, width: 1920, height: 1080, fill: w.color, mask: `url(#${id})` }, g);
    } else {
      const u = outQuart(u01(lt, coverT));
      const rr = lerp(40, 2300, u);
      sv("path", { d: WIPE_D, fill: w.color, transform: `translate(${w.x},${w.y}) rotate(${(24 * (1 - u)).toFixed(1)}) scale(${rr.toFixed(1)})` }, g);
      if (lt < coverT) for (let i = 0; i < 9; i++) {
        const ang = i * 0.7 + 0.3, dd = rr * 0.55 + 60;
        sv("circle", { cx: (w.x + Math.cos(ang) * dd).toFixed(1), cy: (w.y + Math.sin(ang) * dd).toFixed(1), r: (18 + 10 * Math.sin(i)).toFixed(1), fill: w.color }, g);
      }
    }
  }
}

// ------------------------------------------------------------------ the scene clock and actions
let G = null, current = "figma", currentCaps = false;
const SECTIONS = ["hotbar", "spawn", "party", "currency", "gear", "version"];
function enterAll(t0, opt = {}) {
  // full opening (first arrival, after a match): the bar rises, the jellies splat on from the middle out, SPAWN
  // lands, coins / gems slide in and count up, badges, party slots, gear and version follow
  G.barAt = t0;
  const order = { shop: 0, inventory: 1, gamemodes: 1, loadout: 2, pass: 2 };
  BTNS.forEach((d, i) => {
    const b = btns[d.k]; b.landAt = t0 + 0.12 + 0.1 * order[d.k]; b.exitAt = null;
    const hitT = b.landAt + K.Presets.Splat.Hit * 4 * 0.75;
    const [cx, cy] = b.screenCenter; fxRing(cx, cy, 64, INK[d.k].ink, hitT, 1.4, 10); fxDrops(cx, cy, 60, INK[d.k].ink, hitT, 6, 11 + i, { ts: 1.4 });
    if (b.badgeN > 0 || b.badgeText) b.badgeLandAt = b.landAt + 0.62;
  });
  spawn.landAt = t0 + 0.46; spawn.exitAt = null;
  const [sx, sy] = spawn.screenCenter; const sh = spawn.landAt + K.Presets.Splat.Hit * 4 * 0.75;
  fxRing(sx, sy, 150, INK.spawn.ink, sh, 1.8, 14); fxDrops(sx, sy, 140, INK.spawn.ink, sh, 8, 5, { ts: 1.8 });
  spawn.textAt = t0 + 0.86; spawn.shineFrom = t0 + 2.4;
  party.me.landAt = t0 + 1.0; party.inv.landAt = t0 + 1.08;
  money.coins.landAt = t0 + 0.56; money.gems.landAt = t0 + 0.66;
  if (opt.count !== false) for (const k of ["coins", "gems"]) { const m = money[k]; m.from = 0; m.to = m.value; m.countAt = m.landAt + 0.25; }
  G.gearAt = t0 + 0.8; G.verAt = t0 + 1.4; G.exitAt = null;
}
function settleAll() {
  G.barAt = -100; G.verAt = -100; G.gearAt = -100;
  BTNS.forEach((d) => { const b = btns[d.k]; b.landAt = -100; b.badgeLandAt = -100; });
  spawn.landAt = -100; spawn.textAt = -100; spawn.shineFrom = 0.3;
  party.me.landAt = party.inv.landAt = -100; money.coins.landAt = money.gems.landAt = -100;
}
function quickPop(t0) { const delays = { hotbar: 0, spawn: 0.04, currency: 0.07, party: 0.09, gear: 0.1, version: 0.1 }; for (const k of SECTIONS) G.pop[k] = t0 + delays[k]; G.hidden = false; }
function exitAll(t0) {
  G.exitAt = t0;
  BTNS.forEach((d, i) => { btns[d.k].exitAt = t0 + (Math.abs(i - 2) === 2 ? 0 : Math.abs(i - 2) === 1 ? 0.05 : 0.1); btns[d.k].hover(false); });
  spawn.exitAt = t0 + 0.32;
}
function hoverOnly(k) {
  BTNS.forEach((d) => btns[d.k].hover(d.k === k)); spawn.hover(k === "spawn");
  if (k === "spawn") { spawn.dripFrom = G.t; spawn.dripStopN = 1e9; }
  else if (spawn.dripFrom !== null && spawn.dripStopN > 1e8) spawn.dripStopN = Math.floor((G.t - spawn.dripFrom) / 1.4) + 1;
  G.hoverKey = k;
}
function pressBtn(k) {
  const b = btns[k]; b.pressAt = G.t;
  const [cx, cy] = b.screenCenter;
  fxRing(cx, cy, 70, INK[k].ink, G.t, 1.2, 12); fxDrops(cx, cy, 56, INK[k].ink, G.t, 9, 31 + k.length, { ts: 1.3, Gravity: 900 });
}
function openWipe(k) { const [x, y] = k === "spawn" ? spawn.screenCenter : btns[k].screenCenter; WIPES.push({ at: G.t, x, y, color: LOBBY_INK, hold: 0.35 }); }
function soon(k) { const m = k === "inv" ? party.inv : money[k]; m.pressAt = G.t; m.soonAt = G.t; }
function addMoney(k, amount) {
  const m = money[k]; m.from = m.value; m.value += amount; m.to = m.value; m.countAt = G.t; m.flipAt = G.t;
  const [cx, cy] = m.iconCenter; fxDrops(cx, cy, 40, m.ink.ink, G.t, 7, 77 + (amount % 13), { ts: 1.3, Gravity: 600 }); fxRing(cx, cy, 44, m.ink.light, G.t, 1.1, 8);
  G.floaters.push({ at: G.t, k, text: `+${fmt(amount)}` });
}
function setBadge(k, n, text) {
  const b = btns[k]; const was = b.badgeN > 0 || !!b.badgeText; const now = n > 0 || !!text;
  if (now && !was) { b.badgeN = n; b.badgeText = text || null; b.badgeLandAt = G.t; b.badgeHideAt = null; }
  else if (!now && was) { b.badge0 = b.badgeN; b.badgeHideAt = G.t; b.badgeN = 0; b.badgeText = null; }
  else if (n !== b.badgeN || (text || null) !== b.badgeText) { b.badgeN = n; b.badgeText = text || null; b.badgeBumpAt = G.t; }
}
function notice(text) { G.notice = { at: G.t, text }; }

function newSim(name) {
  G = { t: 0, name, ev: [], fired: 0, hoverKey: null, barAt: -100, exitAt: null, verAt: -100, gearAt: -100, floaters: [], menu: null, notice: null, hidden: false,
    pop: {}, focus: new K.Ease(0, 0.3, 0.25), equip: new K.Ease(0, 0.22, 0.2), picks: [],
    trailLead: new K.Spring(0, 520, 34), trailTail: new K.Spring(0, 150, 20), trailOn: new K.Ease(0, 0.12, 0.2), trailColor: INK.loadout.ink, phone: null };
  FX.length = 0; WIPES.length = 0;
  Object.values(btns).forEach((b) => b.reset()); spawn.reset();
  party.me.landAt = party.inv.landAt = -100; party.inv.pressAt = party.inv.soonAt = -100;
  for (const k of ["coins", "gems"]) { const m = money[k]; m.value = k === "coins" ? 24890 : 0; m.from = m.to = m.value; m.countAt = -100; m.flipAt = -100; m.landAt = -100; m.pressAt = m.soonAt = -100; }
  // realistic badges (real counts only): Loadout 2 new items, Inventory 1 crate, Shop 1 new bundle; no vote, no Pass
  btns.loadout.badgeN = 2; btns.inventory.badgeN = 1; btns.shop.badgeN = 1;
  const d = DEMOS[name];
  if (d.settled !== false) settleAll();
  G.ev = (d.events || []).slice().sort((a, b) => a[0] - b[0]);
  G.cursor = d.cursor || null; G.clicks = d.clicks || [];
  if (d.setup) d.setup();
  return G;
}
function stepSim(dt) {
  G.t += dt;
  while (G.fired < G.ev.length && G.ev[G.fired][0] <= G.t + 1e-9) { G.ev[G.fired][1](); G.fired++; }
  Object.values(btns).forEach((b) => b.step(dt)); spawn.step(dt); G.focus.step(dt); G.equip.step(dt);
  const k = G.hoverKey;
  if (k && btns[k]) {
    const x = btns[k].screenCenter[0];
    if (G.trailOn.v < 0.02) { G.trailLead.set(x); G.trailTail.set(x); }
    G.trailLead.target = x; G.trailTail.target = x; G.trailColor = INK[k].ink; G.trailOn.target = 1;
  } else G.trailOn.target = 0;
  G.trailLead.step(dt); G.trailTail.step(dt); G.trailOn.step(dt);
}

function sectionTransform(k, t) {
  // quick pop, focus step-back (Equip frame open), deploy exit, phone layout
  let s = 1, tx = 0, ty = 0, a = 1;
  const p = G.pop[k]; if (p !== undefined) s *= quick(t - p);
  const f = G.focus.v;
  if (k === "hotbar") { ty += 200 * f; a *= 1 - 0.9 * f; }
  if (k === "currency") { tx -= 70 * f; a *= 1 - f; }
  if (k === "party" || k === "version") { a *= 1 - f; s *= 1 - 0.25 * f; }
  if (G.exitAt !== null) {
    const e = t - G.exitAt;
    if (k === "hotbar") ty += 0; // the buttons and bar handle their own exit
    if (k === "currency") { const u = u01(e - 0.16, 0.35); tx -= 330 * inCubic(u); }
    if (k === "party" || k === "gear" || k === "version") { const D = K.dry(e - 0.16, 1.4); s *= D.s; a *= D.a; }
  }
  if (G.hidden) a = 0;
  let pre = "";
  if (G.phone) { const L = G.phone[k]; pre = `translate(${px(L.tx)}, ${px(L.ty)}) scale(${L.s.toFixed(4)}) `; }
  return { transform: `${pre}translate(${px(tx)}, ${px(ty)}) scale(${s.toFixed(4)})`, opacity: a.toFixed(3) };
}

function render() {
  const t = G.t;
  for (const k of SECTIONS) css(W[k], sectionTransform(k, t));
  let barY = 0, barA = 1;
  if (G.barAt > -50) { const u = u01(t - G.barAt, 0.5); barY = 170 * (1 - K.outBack(u, 1.2)); barA = u01(t - G.barAt, 0.12); }
  if (G.exitAt !== null) { const u = u01(t - G.exitAt - 0.1, 0.42); barY += 190 * inCubic(u); }
  css(bar, { transform: `translate(0px, ${px(barY)})`, opacity: barA.toFixed(3) });
  BTNS.forEach((d) => btns[d.k].render(t));
  spawn.render(t);
  scrim.style.opacity = (1 - G.focus.v * 0.5).toFixed(3);
  const on = G.trailOn.v;
  if (on > 0.01) {
    const a = G.trailLead.x, b = G.trailTail.x, lo = Math.min(a, b), hi = Math.max(a, b), stretch = hi - lo;
    css(trail, { left: px(lo - 58), width: px(stretch + 116), opacity: (0.9 * on).toFixed(3), height: px(66 - Math.min(26, stretch * 0.08)), top: px(952 + Math.min(13, stretch * 0.04)),
      background: `radial-gradient(ellipse at 50% 40%, ${G.trailColor}, ${G.trailColor} 55%, rgba(0,0,0,0) 72%)` });
  } else trail.style.opacity = 0;
  for (const [key, p] of [["me", party.me], ["inv", party.inv]]) {
    const L = K.land(t - p.landAt, K.Presets.Dot, 3);
    let s = L.s, rot = 0;
    if (key === "inv") { rot = shake(t - p.pressAt, 0.45, 10); s *= K.press(t - p.pressAt, 1); }
    css(p.e, { transform: `rotate(${rot.toFixed(2)}deg) scale(${s.toFixed(3)})`, opacity: L.a.toFixed(3) });
  }
  for (const k of ["coins", "gems"]) {
    const m = money[k];
    let x = 0, a = 1;
    if (m.landAt > -50) { const u = u01(t - m.landAt, 0.5); x = -60 * (1 - outCubic(u)); a = u01(t - m.landAt, 0.2); }
    css(m.row, { transform: `translate(${px(x)}, 0px)`, opacity: a.toFixed(3) });
    const cu = u01(t - m.countAt, 0.6);
    m.text.textContent = fmt(lerp(m.from, m.to, 1 - (1 - cu) * (1 - cu)));
    m.text.style.transform = `translate(0, -50%) scale(${K.punch(t - m.countAt - 0.6, 1.1, 1.2).toFixed(3)})`;
    // the + follows the number (UIListLayout row: icon, counter, +), 11 px after it
    const addX = Math.max(98 + m.text.offsetWidth + 11, 160);
    m.add.style.left = px(addX - 4); m.addCenter = [addX - 4 + m.ap.w / 2, m.ap.y + m.ap.h / 2];
    const ft = t - m.flipAt;
    if (k === "coins") m.icon.style.transform = ft > 0 && ft < 0.7 ? `scaleX(${Math.cos(2 * Math.PI * 2 * ft / 1.4).toFixed(3)})` : "";
    else m.icon.style.transform = `scale(${K.punch(ft, 1.22, 1.4).toFixed(3)}) rotate(${(ft > 0 && ft < 0.6 ? 14 * Math.sin(ft * 20) * (1 - ft / 0.6) : 0).toFixed(2)}deg)`;
    m.add.style.transform = `rotate(${shake(t - m.pressAt, 0.45, 10).toFixed(2)}deg) scale(${K.press(t - m.pressAt, 1).toFixed(3)})`;
  }
  for (const k of ["coins", "gems", "inv"]) {
    const m = k === "inv" ? party.inv : money[k];
    const e = soonE[k]; const lt = t - m.soonAt;
    if (lt < 0 || lt > 2.0) { e.style.opacity = 0; continue; }
    const [cx, cy] = k === "inv" ? party.inv.center : m.addCenter;
    const L = K.land(lt, K.Presets.Dot, 2.4); let s = L.s, a = L.a;
    if (lt > 1.35) { const D = K.dry(lt - 1.35, 2.2); s *= D.s; a *= D.a; }
    css(e, { left: px(cx), top: px(cy - 40), transform: `translate(-50%, -100%) scale(${s.toFixed(3)})`, opacity: a.toFixed(3) });
  }
  verE.style.opacity = (G.verAt > -50 ? u01(t - G.verAt, 0.5) : 1).toFixed(3);
  { const L = K.land(t - G.gearAt, K.Presets.Dot, 3); gearE.style.transform = `scale(${L.s.toFixed(3)})`; gearE.style.opacity = L.a.toFixed(3); }
  for (const f of G.floaters) {
    if (!f.e) { f.e = el("div", "ot f money", W.currency, f.text); f.e.style.color = f.k === "coins" ? "#ffe240" : "#7ff0ff"; }
    const lt = t - f.at; const m = money[f.k]; const u = u01(lt, 1.3);
    css(f.e, { left: px(98 + m.text.offsetWidth + 70), top: px(m.y - 4 - 34 * outCubic(u)), opacity: lt < 0 ? 0 : (u < 0.75 ? 1 : 1 - (u - 0.75) / 0.25).toFixed(3), transform: `translate(0, -50%) scale(${pop(lt, 0.3, 0.4, 1.12).toFixed(3)})`, fontSize: "30px" });
  }
  if (G.notice) { const lt = t - G.notice.at; noticeE.textContent = G.notice.text; noticeE.style.opacity = (lt < 0 ? 0 : lt < 0.15 ? lt / 0.15 : lt < 2.2 ? 1 : Math.max(0, 1 - (lt - 2.2) / 0.3)).toFixed(3); } else noticeE.style.opacity = 0;
  // stand-in screens
  const menu = G.menu;
  const showing = menu && t >= menu.at && (menu.closeAt === undefined || t < menu.closeAt + 0.3);
  let ma = 1, ms = 1; if (menu && menu.closeAt !== undefined && t > menu.closeAt) { const u = u01(t - menu.closeAt, 0.25); ms = 1 - 0.06 * u; ma = 1 - u; }
  menuE.style.display = showing && menu.kind === "card" ? "" : "none";
  shotE.style.display = showing && menu.kind === "shot" ? "" : "none";
  passE.style.display = showing && menu.kind === "pass" ? "" : "none";
  if (showing) { menuT.textContent = menu.title; menuS.textContent = menu.sub || ""; for (const e of [menuE, shotE, passE]) css(e, { opacity: ma.toFixed(3), transform: `scale(${ms.toFixed(3)})` }); }
  hud.style.opacity = showing && (menu.closeAt === undefined || t < menu.closeAt) ? 0 : 1;
  // Equip frame stand-in + its camera blur
  const eq = G.equip.v;
  equipE.style.opacity = eq.toFixed(3); equipE.style.transform = `translateY(${px(14 * (1 - eq))})`;
  bgBlur.style.opacity = eq.toFixed(3);
  equipE.slots.forEach((s, i) => { s.style.boxShadow = G.picks.length > i && t >= G.picks[i] ? "inset 0 0 0 4px #b2f02c" : i === Math.min(G.picks.filter((p) => p <= t).length, 2) ? "inset 0 0 0 4px #fff" : "inset 0 0 0 2px #3a3460"; });
  equipE.list.forEach((s, i) => { const picked = G.pickTiles && G.pickTiles.some(([pt, ti]) => ti === i && t >= pt && t < pt + 0.35); s.style.transform = picked ? "scale(1.08)" : ""; });
  renderFx(t);
  renderWipes(t);
  // cursor
  if (G.cursor && currentCaps !== "nocursor") {
    const c = G.cursor; let x = c[0][1], y = c[0][2];
    for (let i = 0; i < c.length - 1; i++) {
      const [t0, x0, y0] = c[i], [t1, x1, y1] = c[i + 1];
      if (t >= t0 && t <= t1) { const u = inOutSine(u01(t - t0, t1 - t0)); x = lerp(x0, x1, u); y = lerp(y0, y1, u); break; }
      if (t > t1) { x = x1; y = y1; }
    }
    let cs = 1;
    for (const ct of G.clicks) { const lt = t - ct; if (lt >= 0 && lt < 0.18) cs = Math.min(cs, 1 - 0.18 * Math.sin(Math.PI * lt / 0.18)); }
    cursorE.style.display = ""; css(cursorE, { transform: `translate(${px(x)}, ${px(y)}) scale(${cs.toFixed(3)})` });
    const last = G.clicks.filter((ct) => ct <= t).pop();
    if (last !== undefined && t - last < 0.45) { const u = (t - last) / 0.45; clickRing.setAttribute("cx", x + 4); clickRing.setAttribute("cy", y + 4); clickRing.setAttribute("r", (10 + 34 * outCubic(u)).toFixed(1)); clickRing.setAttribute("opacity", (0.9 * (1 - u)).toFixed(3)); }
    else clickRing.setAttribute("opacity", 0);
  } else { cursorE.style.display = "none"; clickRing.setAttribute("opacity", 0); }
  const d = DEMOS[current];
  if (currentCaps === true && d.cap) {
    const c = d.cap.find(([a, b]) => t >= a && t < b);
    if (c) { capE.style.display = ""; capE.innerHTML = c[2]; capE.style.opacity = clamp(Math.min(t - c[0], c[1] - t) / 0.2, 0, 1).toFixed(3); } else capE.style.display = "none";
    if (d.tag) { tagE.style.display = ""; tagE.textContent = d.tag; }
  } else { capE.style.display = "none"; tagE.style.display = "none"; }
}

// ------------------------------------------------------------------ phone layout (844 x 390 pt, safe insets L/R 47, B 21)
function phoneLayout(mul) {
  // the stage stands for a 1920 x 887 phone screen (2.275 px per pt). The GUI area inside the safe insets is x 107..1813,
  // y 0..839. Sections keep their design size relative to the height (839 / 1080 = 0.777), anchored like the template:
  // the bottom group to the bottom centre, coins to the bottom left, the gear to the top right under the top bar.
  const k = 839 / 1080, m = mul;
  const L = {};
  const bottomCentre = (ox, oy, sm) => ({ s: k * sm, tx: 960 - ox * k * sm + (ox - 960) * 0, ty: 839 - (1080 - oy) * k - oy * k * sm + oy * k * sm });
  // simple, explicit placements: scale about the wrapper origin, then move that origin where it belongs
  const place = (key, X, Y, s) => { const ox = +W[key].dataset.ox, oy = +W[key].dataset.oy; L[key] = { s: 1, tx: X - ox, ty: Y - oy, inner: s }; };
  place("hotbar", 960, 839 - (1080 - 990) * k * m, k * m);
  place("spawn", 960, 839 - (1080 - 830) * k * m, k * m);
  place("party", 960 + (1000 - 960) * k * m, 839 - (1080 - 712) * k * m, k * m);
  place("version", 960, 839 - (1080 - 1055) * k * m, k * m);
  place("currency", 107 + 150 * k * m, 839 - (1080 - 950) * k * m, k * m);
  place("gear", 1813 - (1920 - GEAR.cx) * k, 132 + 52 * k, k);
  for (const key in L) { L[key].s = L[key].inner; }
  return L;
}

// ------------------------------------------------------------------ demos
const C = () => ({
  loadout: btns.loadout.screenCenter, inventory: btns.inventory.screenCenter, shop: btns.shop.screenCenter, gamemodes: btns.gamemodes.screenCenter, pass: btns.pass.screenCenter,
  spawn: spawn.screenCenter, coinAdd: [258, 906], gemAdd: [218, 990], inv: party.inv.center,
});
const at = (k, dx = 0, dy = 0) => { const c = C()[k]; return [c[0] + dx, c[1] + dy]; };
const DEMOS = {
  figma: { dur: 1, setup() { money.coins.value = money.coins.from = money.coins.to = 2229879; money.gems.value = money.gems.from = money.gems.to = 21966; for (const d of BTNS) btns[d.k].badgeN = 2; } },
  intro: {
    dur: 9.5, tag: "LobbyHUDNew · 1  Lobby opens", settled: false,
    setup() { BTNS.forEach((d) => { btns[d.k].landAt = 999; }); spawn.landAt = 999; party.me.landAt = party.inv.landAt = 999; money.coins.landAt = money.gems.landAt = 999; G.barAt = 999; G.verAt = 999; G.gearAt = 999; },
    events: [[0.5, () => enterAll(0.5)]],
    cap: [[0.25, 2.1, "The bar rises, then each jelly button <b>splats onto it</b> from the middle out"], [2.1, 4.4, "<b>SPAWN lands</b> with a lime splash · coins slide in and count up · badges drop on"],
      [4.4, 6.4, "Party slots and the gear pop in · the version line fades in"], [6.4, 9.5, "At rest only <b>SPAWN</b> moves: a slow jelly breath and a shine every 2 s"]],
  },
  hover: {
    dur: 12.5, tag: "LobbyHUDNew · 2  Hover / gamepad select",
    cursor: [[0, 1700, 700], [0.9, ...at("pass", 6, -4)], [2.0, ...at("pass", 6, -4)], [2.4, ...at("gamemodes", 4, -6)], [3.4, ...at("gamemodes", 4, -6)], [3.8, ...at("shop", 4, -6)], [4.8, ...at("shop", 4, -6)],
      [5.2, ...at("inventory", 4, -6)], [6.2, ...at("inventory", 4, -6)], [6.6, ...at("loadout", 4, -6)], [7.6, ...at("loadout", 4, -6)], [8.3, ...at("spawn", 30, 0)], [11.2, ...at("spawn", 30, 4)], [12.2, 1500, 760]],
    events: [[0.85, () => hoverOnly("pass")], [2.3, () => hoverOnly("gamemodes")], [3.7, () => hoverOnly("shop")], [5.1, () => hoverOnly("inventory")], [6.5, () => hoverOnly("loadout")],
      [8.1, () => hoverOnly("spawn")], [11.4, () => hoverOnly(null)]],
    cap: [[0.2, 2.3, "Hover = the gamepad-select look: <b>lift 8 · ×1.1 · yellow title</b> · the jelly wobbles"], [2.3, 5.1, "Bubbles drift out, a shine crosses the jelly · a <b>goo puddle</b> under the bar stretches like taffy"],
      [5.1, 8.1, "Moving along the bar: the puddle trails, snaps and changes ink"], [8.1, 11.4, "SPAWN hovered: <b>its two drops drip</b> and fall behind the bar (1.4 s cycle)"], [11.4, 12.5, "Hover off: everything settles back"]],
  },
  menus: {
    dur: 12.5, tag: "LobbyHUDNew · 3  Loadout · Inventory · Shop",
    cursor: [[0, 1500, 640], [0.8, ...at("shop", 4, -6)], [4.4, ...at("shop", 4, -6)], [5.4, 320, 1000], [6.4, 320, 1000], [7.4, ...at("inventory", 4, -6)], [12.5, ...at("inventory", 4, -6)]],
    clicks: [1.2, 6.0, 8.0],
    events: [[0.75, () => hoverOnly("shop")], [1.2, () => pressBtn("shop")], [1.42, () => openWipe("shop")],
      [2.38, () => { G.menu = { at: G.t, kind: "card", title: "Shop", sub: "the live WeaponShopScreen opens here (this plan doesn't change it)" }; hoverOnly(null); }],
      [6.0, () => { G.menu.closeAt = G.t; }], [6.3, () => { G.menu = null; quickPop(G.t); }],
      [7.45, () => hoverOnly("inventory")], [8.0, () => pressBtn("inventory")], [8.22, () => openWipe("inventory")],
      [9.18, () => { G.menu = { at: G.t, kind: "card", title: "Inventory", sub: "the live InventoryScreen opens here (unchanged)" }; hoverOnly(null); }]],
    cap: [[0.2, 1.2, "Click Shop"], [1.2, 2.4, "Press: <b>squish 0.93 → 1.06</b> + a splash and drops in the button's own ink"], [2.4, 6.0, "Then today's menu-open splat wipe (unchanged) opens the live Shop; the HUD waits under it"],
      [6.0, 7.4, "Back: no wipe, the HUD <b>quick-pops</b> back (0.26 s)"], [7.4, 12.5, "Loadout, Inventory and Shop open the screens they open today"]],
  },
  newscreens: {
    dur: 13, tag: "LobbyHUDNew · 4  Gamemodes and Pass (D1, D2)",
    cursor: [[0, 1500, 640], [0.8, ...at("gamemodes", 4, -6)], [4.6, ...at("gamemodes", 4, -6)], [5.4, 190, 1015], [6.4, 190, 1015], [7.6, ...at("pass", 4, -6)], [13, ...at("pass", 4, -6)]],
    clicks: [1.2, 6.2, 8.1],
    events: [[0.75, () => hoverOnly("gamemodes")], [1.2, () => pressBtn("gamemodes")], [1.42, () => openWipe("gamemodes")],
      [2.38, () => { G.menu = { at: G.t, kind: "shot" }; hoverOnly(null); }], [6.2, () => { G.menu.closeAt = G.t; }], [6.5, () => { G.menu = null; quickPop(G.t); }],
      [7.6, () => hoverOnly("pass")], [8.1, () => pressBtn("pass")], [8.32, () => openWipe("pass")], [9.28, () => { G.menu = { at: G.t, kind: "pass" }; hoverOnly(null); }]],
    cap: [[0.2, 2.4, "Gamemodes: today it only opens the map vote (otherwise \"coming soon\")"], [2.4, 6.2, "★ D1: it opens <b>your InkShot Gamemodes screen</b> · modes in the rotation are playable, the rest say Soon"],
      [6.2, 7.6, "Back: quick pop"], [7.6, 9.3, "Pass: today it only says \"coming soon\" and there is no Pass design yet"], [9.3, 13, "★ D2: until a Season Pass is designed, Pass opens <b>this week's quests</b> (live)"]],
  },
  spawn: {
    dur: 14.5, tag: "LobbyHUDNew · 5  SPAWN (with the Equip frame)",
    cursor: [[0, 1450, 640], [0.8, ...at("spawn", 30, 0)], [1.6, ...at("spawn", 30, 0)], [2.2, 1012, 590], [2.7, 1012, 590], [3.1, 960, 380], [3.6, 960, 380], [4.2, ...at("spawn", 30, 0)], [8.6, ...at("spawn", 30, 0)], [9.4, ...at("spawn", 30, 0)], [14.5, ...at("spawn", 30, 0)]],
    clicks: [1.2, 2.5, 3.4, 4.6, 10.6],
    events: [[0.75, () => hoverOnly("spawn")], [1.2, () => { spawn.pressAt = G.t; fxRing(at("spawn")[0], at("spawn")[1], 140, INK.spawn.ink, G.t, 1.2, 12); }],
      [1.3, () => { G.equip.target = 1; G.focus.target = 1; spawn.confirm = true; hoverOnly(null); }],
      [2.5, () => { G.picks.push(G.t); G.pickTiles = [[G.t, 1]]; }], [3.4, () => { G.picks.push(G.t); G.pickTiles.push([G.t, 2]); }],
      [4.3, () => hoverOnly("spawn")], [4.6, () => { spawn.confirm = false; spawn.pressAt = G.t; spawn.text = "SPAWNING"; spawn.textAt = G.t; fxRing(at("spawn")[0], at("spawn")[1], 160, INK.spawn.ink, G.t, 1.3, 16); fxDrops(at("spawn")[0], at("spawn")[1], 150, INK.spawn.ink, G.t, 10, 9, { ts: 1.4, Gravity: 900 }); }],
      [4.95, () => { G.equip.target = 0; hoverOnly(null); exitAll(G.t); spawn.dripFrom = null; }], [5.05, () => { WIPES.push({ at: G.t, x: at("spawn")[0], y: at("spawn")[1], color: LOBBY_INK, hold: 2.0, open: false }); }],
      // part B: between rounds (results / vote): the press is queued
      [7.6, () => { WIPES.length = 0; FX.length = 0; Object.values(btns).forEach((b) => b.reset()); spawn.reset(); btns.loadout.badgeN = 2; btns.inventory.badgeN = 1; btns.shop.badgeN = 1; settleAll(); G.exitAt = null; G.focus.v = G.focus.target = 0; G.equip.v = G.equip.target = 0; quickPop(G.t); notice("Next map: Tidewater Plaza"); }],
      [10.2, () => hoverOnly("spawn")], [10.6, () => { spawn.pressAt = G.t; spawn.text = "SPAWNING"; spawn.textAt = G.t; spawn.queued = true; fxRing(at("spawn")[0], at("spawn")[1], 150, INK.spawn.ink, G.t, 1.3, 14); }],
      [11.2, () => hoverOnly(null)], [13.4, () => { spawn.queued = false; spawn.text = "SPAWN"; spawn.textAt = G.t; }]],
    cap: [[0.2, 1.3, "SPAWN (or F / X): the first press opens the Equip frame"], [1.3, 4.3, "★ D7: while it is open the HUD <b>steps back</b>: bar sinks, coins / party / version fade, SPAWN stays as the confirm button"],
      [4.3, 5.1, "SPAWN again: <b>squash + lime splash</b>, title → SPAWNING..."], [5.1, 7.6, "Today's deploy wipe takes over (unchanged)"],
      [7.6, 10.6, "Between rounds SPAWN is still pressable…"], [10.6, 13.4, "…the press is <b>queued</b>: SPAWNING... with a faster breath and shine"], [13.4, 14.5, "Round ready: it carries on like a normal press (Equip frame → deploy)"]],
  },
  badges: {
    dur: 11, tag: "LobbyHUDNew · 6  Badges and coins",
    setup() { btns.loadout.badgeN = 0; btns.inventory.badgeN = 0; btns.shop.badgeN = 1; },
    events: [[0.8, () => setBadge("loadout", 2)], [2.0, () => setBadge("shop", 2)], [2.9, () => setBadge("inventory", 1)], [3.9, () => addMoney("coins", 250)], [6.0, () => setBadge("loadout", 0, "!")],
      [7.4, () => setBadge("shop", 0)], [8.7, () => setBadge("inventory", 12)]],
    cap: [[0.3, 2.0, "A badge appears: it <b>lands from nothing</b> like a drop of ink (real counts only)"], [2.0, 3.8, "A count changes: <b>one bump</b>, no looping wiggle (calm screen)"],
      [3.8, 5.9, "Coins earned: the number rolls up, the coin flips, gold drops fly, <b>+250</b> floats off · the + slides along"],
      [5.9, 7.3, "Loadout shows <b>!</b> when something is affordable or new (live rule)"], [7.3, 8.6, "Seen it: the badge dries away"], [8.6, 11, "Over 9: <b>9+</b>"]],
  },
  standby: {
    dur: 8.5, tag: "LobbyHUDNew · 7  Not built yet: currency + and party",
    cursor: [[0, 700, 700], [0.8, ...at("coinAdd", 0, 2)], [2.4, ...at("coinAdd", 0, 2)], [3.0, ...at("gemAdd", 0, 2)], [4.6, ...at("gemAdd", 0, 2)], [5.6, ...at("inv", 6, 2)], [8.5, ...at("inv", 6, 2)]],
    clicks: [1.1, 3.3, 6.0],
    events: [[1.1, () => soon("coins")], [3.3, () => soon("gems")], [6.0, () => soon("inv")]],
    cap: [[0.2, 2.9, "Coins <b>+</b> is not built yet: it shakes and says <b>Soon!</b> (no purchase prompt)"], [2.9, 5.4, "Same for the gems <b>+</b> (the game has no gems yet: it reads 0)"],
      [5.4, 8.5, "Party <b>+</b>: Soon! · your own slot shows your real headshot"]],
  },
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
  still(name, t, opts = {}) { current = name; currentCaps = "nocursor"; G = null; run(t); if (opts.phone) { G.phone = phoneLayout(opts.phone); render(); } },
  setBg(kind) { stage.classList.toggle("figma", kind === "figma"); stage.style.background = kind === "flat" ? "#78809a" : ""; },
  phone(mul) { stage.style.height = "887px"; G.phone = phoneLayout(mul); render(); },
};
const imgs = [...document.images];
await Promise.all(imgs.map((im) => (im.complete ? 0 : new Promise((r) => { im.onload = im.onerror = r; }))));
await document.fonts.load('40px "FredokaLocal"'); await document.fonts.ready;
window.__gp.demo("figma", false);
window.isReady = true;
