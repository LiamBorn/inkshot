// The live lobby HUD (Figma LobbyHUDNew 1049:606) for the matchmaking teleport videos: a trimmed copy of
// reference/lobby_hud_new/preview/src/lobbynew.js (the jelly buttons, SPAWN, party, coins, version, gear, the full
// opening M1 and the deploy exit), unchanged in look and timing, plus the FX layer (ink rings, droplets) and the
// SplatWipe. Driven by teleport.js's scene clock (fixed 1/240 s steps), so every frame is exact.
import * as K from "./kit.js";
import { PARTS } from "./parts.js";
const { clamp, lerp, outCubic, outQuart, inCubic, inOutSine } = K;

const NS = "http://www.w3.org/2000/svg";
export function el(tag, cls, parent, html) { const e = document.createElement(tag); if (cls) e.className = cls; if (html != null) e.innerHTML = html; if (parent) parent.appendChild(e); return e; }
export function sv(tag, attrs, parent) { const e = document.createElementNS(NS, tag); for (const k in attrs) e.setAttribute(k, attrs[k]); if (parent) parent.appendChild(e); return e; }
export const css = (e, o) => Object.assign(e.style, o);
export const px = (v) => `${(+v).toFixed(2)}px`;
export const u01 = (t, d) => clamp(t / d, 0, 1);
export const shake = (t, dur, amp, hz = 14) => (t <= 0 || t >= dur ? 0 : amp * (1 - t / dur) * Math.sin(2 * Math.PI * hz * t));
const hexRgb = (c) => { const n = parseInt(c.slice(1), 16); return [(n >> 16) & 255, (n >> 8) & 255, n & 255]; };
export const mix = (a, b, u) => { const A = hexRgb(a), B = hexRgb(b); return `rgb(${A.map((v, i) => Math.round(lerp(v, B[i], u))).join(",")})`; };
const fmt = (n) => Math.round(n).toLocaleString("en-US");
export function pop(t, dur = 0.3, from = 0, peak = 1.15) {
  if (t <= 0) return from;
  const u = t / dur;
  if (u >= 1) return 1;
  if (u < 0.55) return lerp(from, peak, outQuart(u / 0.55));
  return lerp(peak, 1, outCubic((u - 0.55) / 0.45));
}
const wob = (t, amp, hz = 5, decay = 6) => (t <= 0 ? 0 : amp * Math.exp(-decay * t) * Math.sin(2 * Math.PI * hz * t));
const quick = (t) => (t <= 0 ? 0.15 : t >= 0.26 ? 1 : lerp(0.15, 1, K.outBack(t / 0.26, 1.6)));

export const INK = {
  loadout: { ink: "#258cf7", light: "#4baffc", dark: "#097ae9" },
  inventory: { ink: "#f93e4c", light: "#fc6c76", dark: "#f30f20" },
  shop: { ink: "#fed95b", light: "#ffe37f", dark: "#fad345" },
  gamemodes: { ink: "#feab60", light: "#ffba7c", dark: "#faa04b" },
  pass: { ink: "#cb75fe", light: "#d899ff", dark: "#b130fa" },
  spawn: { ink: "#98e519", light: "#e3f825", dark: "#57ce10" },
  coin: { ink: "#ffc928", light: "#fff27a", dark: "#e79a10" },
  gem: { ink: "#3fd2ff", light: "#b9f4ff", dark: "#1588e0" },
};
export const LOBBY_INK = "#b2f02c"; // LobbyController inkColor() in the lobby = Common.LobbyInk (178, 240, 44)
const BTNS = [
  { k: "loadout", name: "Loadout", x: 526, title: 604.5, count: 643 },
  { k: "inventory", name: "Inventory", x: 704, title: 782.5, count: 821 },
  { k: "shop", name: "Shop", x: 882, title: 960, count: 999 },
  { k: "gamemodes", name: "Gamemodes", x: 1060, title: 1138.5, count: 1177 },
  { k: "pass", name: "Pass", x: 1238, title: 1316.5, count: 1355 },
];
const BTN_Y = 906, BTN_W = 156, BTN_H = 160;
const YELLOW = "#ffe240";
const GEAR = { cx: 1836, cy: 110, w: 84.5, h: 87.2 };
const SECTIONS = ["hotbar", "spawn", "party", "currency", "gear", "version"];

export function createLobby(view, fxCanvas) {
  const G = { t: 0, barAt: -100, exitAt: null, verAt: -100, gearAt: -100, pop: {}, hidden: false };
  const hud = el("div", "abs", view); css(hud, { left: 0, top: 0, width: "1920px", height: "1080px" });
  const scrim = el("div", "abs", hud); css(scrim, { left: 0, top: "760px", width: "1920px", height: "320px", background: "linear-gradient(rgba(10,7,18,0), rgba(10,7,18,0.32))" });
  const dripLayer = el("div", "abs", hud); css(dripLayer, { left: 0, top: 0, width: "1920px", height: "1080px" });
  const W = {};
  for (const [k, ox, oy] of [["hotbar", 960, 990], ["spawn", 959, 830], ["party", 1000, 712], ["currency", 150, 950], ["gear", GEAR.cx, GEAR.cy], ["version", 960, 1055]]) {
    W[k] = el("div", "abs", hud); css(W[k], { left: 0, top: 0, width: "1920px", height: "1080px", transformOrigin: `${ox}px ${oy}px` });
  }
  const barLayer = el("div", "abs", W.hotbar);
  const btnLayer = el("div", "abs", W.hotbar);
  function partImg(key, parent, ox, oy) {
    const p = PARTS[key];
    const im = el("img", "", parent);
    im.src = `art/parts/${key}.png`;
    css(im, { left: px(p.x - ox), top: px(p.y - oy), width: px(p.w), height: px(p.h) });
    im.dataset.cx = p.x - ox + p.w / 2; im.dataset.cy = p.y - oy + p.h / 2;
    return im;
  }
  const bar = el("div", "abs", barLayer); css(bar, { left: 0, top: 0, width: "1920px", height: "1080px" });
  ["bar", "bar_halftone", "bar_grain", "bar_edge"].forEach((k) => partImg(k, bar, 0, 0));

  // ---------------------------------------------------------------- FX: ink rings, droplets (InkSplat), blobs
  const FX = [];
  const fx = {
    ring(x, y, r, color, at, ts = 1.6, width = 12) { FX.push({ kind: "ring", x, y, r, color, at, ts, width }); },
    drops(x, y, r, color, at, n = 10, seed = 1, o = {}) { FX.push({ kind: "drops", x, y, r, color, at, list: K.drops(n, { Distance: [0.25, 0.9], Size: [9, 20], ...o }, seed), o: { Gravity: 0, ...o }, ts: o.ts || 1.6 }); },
    clear() { FX.length = 0; },
  };
  // drawn on a canvas each frame (a full redraw: no stale SVG repaints in headless captures)
  function renderFx(t) {
    const ctx = fxCanvas.getContext("2d");
    ctx.clearRect(0, 0, 1920, 1080);
    for (const f of FX) {
      const lt = t - f.at; if (lt < 0) continue;
      if (f.kind === "ring") {
        const B = K.burst(lt, f.ts); if (B.a <= 0.001) continue;
        ctx.save(); ctx.globalAlpha = B.a; ctx.strokeStyle = f.color; ctx.lineWidth = f.width * (0.4 + 0.6 * B.a);
        ctx.beginPath(); ctx.arc(f.x, f.y, f.r * B.s, 0, Math.PI * 2); ctx.stroke(); ctx.restore();
      } else if (f.kind === "drops") {
        for (const d of f.list) {
          const q = K.drop(lt, d, f.r, f.o, f.ts); if (!q) continue;
          ctx.save(); ctx.globalAlpha = q.a; ctx.translate(f.x + q.x, f.y + q.y); ctx.rotate(q.rot * Math.PI / 180);
          ctx.beginPath(); ctx.ellipse(0, 0, Math.max(0.1, q.w / 2), Math.max(0.1, q.h / 2), 0, 0, Math.PI * 2);
          ctx.fillStyle = f.color; ctx.fill(); ctx.lineWidth = 2.2; ctx.strokeStyle = "#0a0712"; ctx.stroke();
          ctx.beginPath(); ctx.ellipse(-q.w * 0.12, -q.h * 0.18, Math.max(0.1, q.w * 0.16), Math.max(0.1, q.h * 0.14), 0, 0, Math.PI * 2);
          ctx.fillStyle = "rgba(255,255,255,0.75)"; ctx.fill(); ctx.restore();
        }
      }
    }
  }

  // ---------------------------------------------------------------- the five jelly buttons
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
      this.icon = partImg(`${d.k}_icon`, this.jelly, ox, oy); this.icon.style.transformOrigin = "50% 70%";
      this.title = el("div", "ot f title", this.root, d.name);
      css(this.title, { left: px(d.title - ox), top: px(1021 - oy), transform: "translate(-50%, -50%)" });
      this.badge = el("div", "abs", this.root); const bp = PARTS[`${d.k}_badge`];
      css(this.badge, { left: px(bp.x - ox), top: px(bp.y - oy), width: px(bp.w), height: px(bp.h), transformOrigin: "50% 50%" });
      const bi = el("img", "", this.badge); bi.src = `art/parts/${d.k}_badge.png`; css(bi, { left: 0, top: 0, width: "100%", height: "100%" });
      this.countE = el("div", "ot f count", this.badge, "2"); css(this.countE, { left: px(d.count - bp.x), top: px(918 - bp.y), transform: "translate(-50%, -50%)" });
      this.reset();
    }
    reset() { this.hov = new K.Ease(0, 0.18, 0.15); this.sq = new K.Spring(0, 320, 9); this.landAt = -100; this.pressAt = -100; this.exitAt = null; this.badgeN = 0; this.badgeLandAt = -100; }
    hover(on) { if (on && this.hov.target === 0) this.sq.vel += 2.4; if (!on && this.hov.target === 1) this.sq.vel -= 1.2; this.hov.target = on ? 1 : 0; }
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
      this.title.style.color = mix("#ffffff", YELLOW, h);
      let bs = 1, ba = 1;
      if (this.badgeN <= 0) { bs = 0; ba = 0; }
      const BL = K.land(t - this.badgeLandAt, K.Presets.Dot, 3); bs *= BL.s; ba *= BL.a;
      this.countE.textContent = String(this.badgeN);
      css(this.badge, { transform: `scale(${bs.toFixed(3)})`, opacity: ba.toFixed(3) });
    }
    get screenCenter() { return [this.d.x + this.center[0], BTN_Y + this.center[1]]; }
  }
  const btns = Object.fromEntries(BTNS.map((d) => [d.k, new Btn(d)]));

  // ---------------------------------------------------------------- SPAWN (breath + shine at rest)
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
      [5, 6].forEach((i) => { const im = partImg(`spawn_bubble${i}`, this.jelly, ox, oy); this.jelly.insertBefore(im, this.jelly.firstChild); });
      ["bodyA", "bodyB", "shade", "swirls", "shine"].forEach((k) => partImg(`spawn_${k}`, this.jelly, ox, oy));
      const b = PARTS.spawn_bodyA;
      this.shineBox = el("div", "abs", this.jelly);
      css(this.shineBox, { left: px(b.x - ox), top: px(b.y - oy), width: px(b.w), height: px(b.h), overflow: "hidden",
        webkitMaskImage: "url(art/parts/spawn_bodyA.png)", webkitMaskSize: "100% 100%", maskImage: "url(art/parts/spawn_bodyA.png)", maskSize: "100% 100%" });
      this.band = el("div", "abs", this.shineBox);
      css(this.band, { top: "-30px", width: "70px", height: px(b.h + 60), background: "linear-gradient(90deg, rgba(255,255,255,0), rgba(255,255,255,0.7) 45%, rgba(255,255,255,0.85) 50%, rgba(255,255,255,0.7) 55%, rgba(255,255,255,0))", transform: "skewX(-18deg)" });
      this.title = el("div", "ot f spawnT", this.root, "SPAWN");
      css(this.title, { left: px(954.5 - ox), top: px(823.5 - oy), transform: "translate(-50%, -50%)" });
      this.reset();
    }
    reset() { this.hov = new K.Ease(0, 0.18, 0.16); this.sq = new K.Spring(0, 260, 7); this.landAt = -100; this.pressAt = -100; this.exitAt = null; this.textAt = -100; this.shineFrom = 0.4; }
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
      const breath = 0.016 * Math.sin((2 * Math.PI * t) / 2.2);
      const sq = clamp(this.sq.x * 0.1, -0.15, 0.15);
      css(this.root, { opacity: a.toFixed(3), transform: `translate(0px, ${px(ty)}) rotate(${r.toFixed(2)}deg) scale(${s.toFixed(4)})` });
      this.jelly.style.transform = `scale(${(sx * (1 + sq + breath)).toFixed(4)}, ${(sy * (1 - sq - breath)).toFixed(4)})`;
      this.bubbles.forEach((b, i) => {
        const bob = 1.4 * Math.sin(t * (2.4 + 0.5 * i) + i * 1.9);
        b.style.transform = `translate(0px, ${px(bob)})`;
      });
      const st = t - this.shineFrom;
      const u = st < 0 ? -1 : (st % 2.0) / 0.8;
      this.band.style.left = px(u >= 0 && u <= 1 ? lerp(-90, PARTS.spawn_bodyA.w + 30, u) : -200);
      this.title.style.transform = `translate(-50%, -50%) scale(${pop(t - this.textAt, 0.3, 1.35, 0.95).toFixed(3)})`;
    }
    get screenCenter() { return [SP.x + this.center[0], SP.y + this.center[1]]; }
  }
  const spawn = new Spawn();

  // ---------------------------------------------------------------- party, coins, gems, version, gear
  const party = {};
  {
    const me = el("div", "slot", W.party); css(me, { left: "923px", top: "675px", width: "75px", height: "75px", transformOrigin: "50% 100%" });
    el("img", "", me).src = "art/av_Liam.png";
    const inv = el("div", "abs", W.party); css(inv, { left: "1002px", top: "674px", width: "77px", height: "77px", transformOrigin: "50% 50%" });
    const ii = el("img", "", inv); ii.src = "art/parts/party_invite.png"; css(ii, { left: 0, top: 0, width: "77px", height: "77px" });
    party.me = { e: me, landAt: -100 }; party.inv = { e: inv, landAt: -100 };
  }
  const money = {};
  for (const [k, y, iconKey, addKey] of [["coins", 911, "coin_icon", "coin_add"], ["gems", 991, "gem_icon", "gem_add"]]) {
    const row = el("div", "abs", W.currency); css(row, { left: 0, top: 0, width: "420px", height: "1080px" });
    partImg(iconKey, row, 0, 0);
    const text = el("div", "ot f money", row, "0"); css(text, { left: "98px", top: px(y), transform: "translate(0, -50%)" });
    const addW = el("div", "abs", row); const ap = PARTS[addKey]; css(addW, { left: px(ap.x), top: px(ap.y), width: px(ap.w), height: px(ap.h), transformOrigin: "50% 50%" });
    const ai = el("img", "", addW); ai.src = `art/parts/${addKey}.png`; css(ai, { left: 0, top: 0, width: "100%", height: "100%" });
    money[k] = { row, text, add: addW, ap, y, value: 0, from: 0, to: 0, countAt: -100, landAt: -100 };
  }
  const verE = el("div", "ot f ver light", W.version, "v12544 (BETA) • United States • 31ms"); css(verE, { left: "960px", top: "1055px", transform: "translate(-50%, -50%)" });
  const gearE = el("div", "abs", W.gear); css(gearE, { left: px(GEAR.cx - GEAR.w / 2), top: px(GEAR.cy - GEAR.h / 2), width: px(GEAR.w), height: px(GEAR.h), transformOrigin: "50% 50%" });
  {
    const w = GEAR.w, h = GEAR.h;
    const dr = el("img", "", gearE); dr.src = "art/gear_drip.png"; css(dr, { left: px(w / 2 + 0.148 * w - 0.661 * w / 2), top: px(h / 2 + 0.343 * h - 0.703 * h / 2), width: px(0.661 * w), height: px(0.703 * h) });
    const fc = el("img", "", gearE); fc.src = "art/gear_face.png"; css(fc, { left: px(w / 2 - 0.004 * w - 1.427 * w / 2), top: px(h / 2 + 0.023 * h - 1.437 * h / 2), width: px(1.427 * w), height: px(1.437 * h) });
    const kh = el("div", "ot f", gearE, "K"); css(kh, { left: px(w / 2), top: px(h / 2 + 64), transform: "translate(-50%, -50%)", fontSize: "24px", WebkitTextStroke: "5px #0a0712", textShadow: "0 1.5px 0 #0a0712" });
  }

  // ---------------------------------------------------------------- actions (the live LobbyHUDNew motion)
  function reset() {
    G.barAt = -100; G.exitAt = null; G.verAt = -100; G.gearAt = -100; G.pop = {}; G.hidden = false;
    FX.length = 0;
    Object.values(btns).forEach((b) => b.reset()); spawn.reset();
    party.me.landAt = party.inv.landAt = -100;
    for (const k of ["coins", "gems"]) { const m = money[k]; m.value = k === "coins" ? 24890 : 0; m.from = m.to = m.value; m.countAt = -100; m.landAt = -100; }
    btns.loadout.badgeN = 2; btns.inventory.badgeN = 1; btns.shop.badgeN = 1; // real counts only
  }
  function hideAll() { // before the full opening: nothing on screen yet
    BTNS.forEach((d) => { btns[d.k].landAt = 999; }); spawn.landAt = 999; party.me.landAt = party.inv.landAt = 999;
    money.coins.landAt = money.gems.landAt = 999; G.barAt = 999; G.verAt = 999; G.gearAt = 999;
  }
  // M1, the full opening (first arrival, after a match): the bar rises, the jellies splat on from the middle out,
  // SPAWN lands, coins / gems slide in and count up, badges, party slots, gear and version follow
  function enterAll(t0) {
    G.barAt = t0;
    const order = { shop: 0, inventory: 1, gamemodes: 1, loadout: 2, pass: 2 };
    BTNS.forEach((d, i) => {
      const b = btns[d.k]; b.landAt = t0 + 0.12 + 0.1 * order[d.k]; b.exitAt = null;
      const hitT = b.landAt + K.Presets.Splat.Hit * 4 * 0.75;
      const [cx, cy] = b.screenCenter; fx.ring(cx, cy, 64, INK[d.k].ink, hitT, 1.4, 10); fx.drops(cx, cy, 60, INK[d.k].ink, hitT, 6, 11 + i, { ts: 1.4 });
      if (b.badgeN > 0) b.badgeLandAt = b.landAt + 0.62;
    });
    spawn.landAt = t0 + 0.46; spawn.exitAt = null;
    const [sx, sy] = spawn.screenCenter; const sh = spawn.landAt + K.Presets.Splat.Hit * 4 * 0.75;
    fx.ring(sx, sy, 150, INK.spawn.ink, sh, 1.8, 14); fx.drops(sx, sy, 140, INK.spawn.ink, sh, 8, 5, { ts: 1.8 });
    spawn.textAt = t0 + 0.86; spawn.shineFrom = t0 + 2.4;
    party.me.landAt = t0 + 1.0; party.inv.landAt = t0 + 1.08;
    money.coins.landAt = t0 + 0.56; money.gems.landAt = t0 + 0.66;
    for (const k of ["coins", "gems"]) { const m = money[k]; m.from = 0; m.to = m.value; m.countAt = m.landAt + 0.25; }
    G.gearAt = t0 + 0.8; G.verAt = t0 + 1.4; G.exitAt = null;
  }
  // the deploy exit (today's SPAWN deploy): buttons sink from the ends in, SPAWN dries, coins slide out, the rest dry
  function exitAll(t0) {
    G.exitAt = t0;
    BTNS.forEach((d, i) => { btns[d.k].exitAt = t0 + (Math.abs(i - 2) === 2 ? 0 : Math.abs(i - 2) === 1 ? 0.05 : 0.1); btns[d.k].hover(false); });
    spawn.exitAt = t0 + 0.32;
  }
  function quickPop(t0) { const delays = { hotbar: 0, spawn: 0.04, currency: 0.07, party: 0.09, gear: 0.1, version: 0.1 }; for (const k of SECTIONS) G.pop[k] = t0 + delays[k]; G.hidden = false; }
  function step(dt) { G.t += dt; Object.values(btns).forEach((b) => b.step(dt)); spawn.step(dt); }
  function sectionTransform(k, t) {
    let s = 1, tx = 0, a = 1;
    const p = G.pop[k]; if (p !== undefined) s *= quick(t - p);
    if (G.exitAt !== null) {
      const e = t - G.exitAt;
      if (k === "currency") { const u = u01(e - 0.16, 0.35); tx -= 330 * inCubic(u); }
      if (k === "party" || k === "gear" || k === "version") { const D = K.dry(e - 0.16, 1.4); s *= D.s; a *= D.a; }
    }
    if (G.hidden) a = 0;
    return { transform: `translate(${px(tx)}, 0px) scale(${s.toFixed(4)})`, opacity: a.toFixed(3) };
  }
  function render(t) {
    for (const k of SECTIONS) css(W[k], sectionTransform(k, t));
    let barY = 0, barA = 1;
    if (G.barAt > -50) { const u = u01(t - G.barAt, 0.5); barY = 170 * (1 - K.outBack(u, 1.2)); barA = u01(t - G.barAt, 0.12); }
    if (G.exitAt !== null) { const u = u01(t - G.exitAt - 0.1, 0.42); barY += 190 * inCubic(u); }
    css(bar, { transform: `translate(0px, ${px(barY)})`, opacity: barA.toFixed(3) });
    BTNS.forEach((d) => btns[d.k].render(t));
    spawn.render(t);
    scrim.style.opacity = G.hidden ? 0 : 1;
    for (const p of [party.me, party.inv]) {
      const L = K.land(t - p.landAt, K.Presets.Dot, 3);
      css(p.e, { transform: `scale(${L.s.toFixed(3)})`, opacity: L.a.toFixed(3) });
    }
    for (const k of ["coins", "gems"]) {
      const m = money[k];
      let x = 0, a = 1;
      if (m.landAt > -50) { const u = u01(t - m.landAt, 0.5); x = -60 * (1 - outCubic(u)); a = u01(t - m.landAt, 0.2); }
      css(m.row, { transform: `translate(${px(x)}, 0px)`, opacity: a.toFixed(3) });
      const cu = u01(t - m.countAt, 0.6);
      m.text.textContent = fmt(lerp(m.from, m.to, 1 - (1 - cu) * (1 - cu)));
      m.text.style.transform = `translate(0, -50%) scale(${K.punch(t - m.countAt - 0.6, 1.1, 1.2).toFixed(3)})`;
      const addX = Math.max(98 + m.text.offsetWidth + 11, 160);
      m.add.style.left = px(addX - 4);
    }
    verE.style.opacity = (G.verAt > -50 ? u01(t - G.verAt, 0.5) : 1).toFixed(3);
    { const L = K.land(t - G.gearAt, K.Presets.Dot, 3); gearE.style.transform = `scale(${L.s.toFixed(3)})`; gearE.style.opacity = L.a.toFixed(3); }
    renderFx(t);
  }
  return { G, hud, btns, spawn, fx, reset, hideAll, enterAll, exitAll, quickPop, step, render, setVisible(v) { hud.style.display = v ? "" : "none"; } };
}

// ---------------------------------------------------------------- SplatWipe (the live SPAWN / menu-open wipe)
// Ink covers the screen from a point (0.62 s), holds, then a splat hole opens from the centre (0.95 s).
export function createWipes(canvas) {
  const WIPES = [];
  // (the path is built at radius 100: blobPath rounds to 0.1 px, which at radius 1 turns the edge into straight steps)
  const D = new Path2D(K.blobPath(100, 3, 8, 0.12, 36));
  function blob(ctx, x, y, rot, sc) { ctx.save(); ctx.translate(x, y); ctx.rotate(rot * Math.PI / 180); ctx.scale(sc / 100, sc / 100); ctx.fill(D); ctx.restore(); }
  function render(t) {
    const ctx = canvas.getContext("2d");
    ctx.clearRect(0, 0, 1920, 1080);
    for (const w of WIPES) {
      const lt = t - w.at; if (lt < 0) continue;
      const coverT = 0.62, holeAt = coverT + w.hold;
      if (lt > holeAt + 1.2) continue;
      ctx.save(); ctx.fillStyle = w.color;
      if (lt >= holeAt) {
        const u = outCubic(u01(lt - holeAt, 0.95));
        const layer = scratch(); const g = layer.getContext("2d");
        g.clearRect(0, 0, 1920, 1080); g.fillStyle = w.color; g.fillRect(0, 0, 1920, 1080);
        g.globalCompositeOperation = "destination-out"; blob(g, 960, 560, -12 + 18 * u, 1300 * u); g.globalCompositeOperation = "source-over";
        ctx.drawImage(layer, 0, 0);
      } else {
        const u = outQuart(u01(lt, coverT));
        const rr = lerp(40, 2300, u);
        blob(ctx, w.x, w.y, 24 * (1 - u), rr);
        if (lt < coverT) for (let i = 0; i < 9; i++) {
          const ang = i * 0.7 + 0.3, dd = rr * 0.55 + 60;
          ctx.beginPath(); ctx.arc(w.x + Math.cos(ang) * dd, w.y + Math.sin(ang) * dd, 18 + 10 * Math.sin(i), 0, Math.PI * 2); ctx.fill();
        }
      }
      ctx.restore();
    }
  }
  let sc = null;
  const scratch = () => { if (!sc) { sc = document.createElement("canvas"); sc.width = 1920; sc.height = 1080; } return sc; };
  return {
    add(at, x, y, color, hold = 0.25) { WIPES.push({ at, x, y, color, hold }); return at + 0.62; },
    clear() { WIPES.length = 0; },
    render,
  };
}
