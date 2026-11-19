// vote.js — the Map Voting screen of the mock-up: the Figma frame MapVoting (Splatoon UI › InkShot, 1259:419) rebuilt
// layer by layer, plus the motion the plan proposes (PLAN.md ids in the comments). Everything is a pure function of the
// vote clock v (seconds since the screen opened) and a script (VoteScript) that lists the ballots, the hovers / presses
// and the ending, so tools/record.mjs can step it frame by frame.
import * as K from "./kit.js";
import { head } from "./heads.js";

const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
const lerp = (a, b, u) => a + (b - a) * u;
const outCubic = (u) => 1 - Math.pow(1 - clamp(u, 0, 1), 3);
const inOutCubic = (u) => { u = clamp(u, 0, 1); return u < 0.5 ? 4 * u * u * u : 1 - Math.pow(-2 * u + 2, 3) / 2; };
const outBack = (u, s = 1.7) => { u = clamp(u, 0, 1); return 1 + (s + 1) * Math.pow(u - 1, 3) + s * Math.pow(u - 1, 2); };
const smooth = (u) => { u = clamp(u, 0, 1); return u * u * (3 - 2 * u); };
const FS = 0.93; // FredokaOne runs ~7 % wider than Fredoka Bold: sizes x0.93 keep the drawn footprint

// ------------------------------------------------------------------ the Figma layout (frame px)
export const FIG = {
  panel: { x: 334, y: 437, w: 1252, h: 241 },
  cards: [{ x: 354, y: 455, w: 393 }, { x: 763, y: 455, w: 394 }, { x: 1173, y: 455, w: 393 }],
  cardH: 210, gap: 16,
  track: { x: 331, y: 690, w: 1252, h: 20 },
  label: { x: 888, y: 383, w: 145, h: 48 },
  starL: { x: 835, y: 383 }, starR: { x: 1046, y: 389 },
  lineR: { x: 1099, y: 410, w: 488 }, lineL: { x: 332, y: 411, w: 490 },
};
// the three card arts as drawn (layer offsets inside the 393 x 210 card)
export const ART = {
  ctf: { name: "Capture the Flag", grad: "linear-gradient(180deg,#f2f4f8 0%,#aeb4c2 55%,#4a5262 100%)", rays: [-137.55, -239.55, 668.1], half: 273,
    layers: [
      { src: "splat_magenta.svg", x: -23, y: -2, w: 190, h: 190, kind: "splat" },
      { src: "splat_lime.svg", x: 236, y: 8, w: 190, h: 190, kind: "splat" },
      { src: "flag_lime.svg", m: [0.951, -0.309, 0.309, 0.951, 40.539, 41.384], w: 133, h: 225.9, kind: "flag", pivot: [117.3, 214.7], side: -1 },
      { src: "flag_magenta.svg", m: [0.951, 0.309, -0.309, 0.951, 228.824, 1.212], w: 133, h: 225.9, kind: "flag", pivot: [15.7, 214.7], side: 1 },
    ] },
  tdm: { name: "Team Deathmatch", grad: "linear-gradient(180deg,#6a7af2 0%,#3a3ac8 55%,#14146a 100%)", rays: [-137.9, -240.4, 669.8], half: 274,
    layers: [
      { src: "splat_yellow.svg", x: -23, y: -2, w: 190, h: 190, kind: "splat" },
      { src: "splat_purple.svg", x: 237, y: 8, w: 190, h: 190, kind: "splat" },
      { src: "tdm_yellow.svg", x: 31.7, y: 130.8, w: 66.528, h: 79.2, kind: "player" },
      { src: "tdm_yellow.svg", x: 73.7, y: 130.8, w: 66.528, h: 79.2, kind: "player" },
      { src: "tdm_purple.svg", x: 253.7, y: 130.8, w: 66.528, h: 79.2, kind: "player" },
      { src: "tdm_purple.svg", x: 295.7, y: 130.8, w: 66.528, h: 79.2, kind: "player" },
    ] },
  ffa: { name: "Free For All", grad: "linear-gradient(180deg,#7accff 0%,#2e6ad8 55%,#0e1a5a 100%)", rays: [-137.6, -239.6, 668.1], half: 273,
    layers: [
      { src: "splat_ffa1.svg", x: 17, y: 18, w: 70, h: 70, kind: "splat" },
      { src: "splat_ffa2.svg", x: 127, y: 58, w: 60, h: 60, kind: "splat" },
      { src: "splat_ffa3.svg", x: 267, y: 18, w: 80, h: 80, kind: "splat" },
      { src: "splat_ffa4.svg", x: 347, y: 98, w: 60, h: 60, kind: "splat" },
      { src: "ffa_red.svg", x: 0.7, y: 133, w: 64.68, h: 77, kind: "player" },
      { src: "ffa_orange.svg", x: 56.7, y: 133, w: 64.68, h: 77, kind: "player" },
      { src: "ffa_pink.svg", x: 272.7, y: 133, w: 64.68, h: 77, kind: "player" },
      { src: "ffa_yellow.svg", x: 328.7, y: 133, w: 64.68, h: 77, kind: "player" },
    ] },
};
// the three example voter splats the frame draws on every card (Group 335 / 336 / 337)
export const FIGMA_BADGES = [{ x: 12, y: 66, r: 0 }, { x: 128.04, y: 60.07, r: 3 }, { x: 190.05, y: 5, r: -6 }];

function el(tag, cls, parent, html) { const e = document.createElement(tag); if (cls) e.className = cls; if (html !== undefined) e.innerHTML = html; parent.appendChild(e); return e; }
function img(parent, src, x, y, w, h, extra = {}) { const i = el("img", extra.cls || "", parent); i.src = "art/" + src; Object.assign(i.style, { left: x + "px", top: y + "px", width: w + "px", height: h + "px" }); if (extra.op !== undefined) i.style.opacity = extra.op; return i; }
function px(n) { return n.toFixed(2) + "px"; }

// ------------------------------------------------------------------ layout for 1–4 options (PLAN E-cases)
export function layout(n) {
  if (n === 3) return { cards: FIG.cards.map((c) => ({ ...c, s: 1 })), panel: FIG.panel, track: FIG.track };
  const s = n === 4 ? 0.8 : 1, cw = 393 * s, gap = 16, inner = n * cw + (n - 1) * gap, pw = inner + 40;
  const px0 = 960 - pw / 2;
  const cards = []; for (let i = 0; i < n; i++) cards.push({ x: px0 + 20 + i * (cw + gap), y: 455 + (210 - 210 * s) / 2, w: 393, s });
  return { cards, panel: { x: px0, y: 437, w: pw, h: 241 }, track: { x: px0 - 3, y: 690, w: pw, h: 20 } };
}

// ------------------------------------------------------------------ the script: ballots, hovers, presses, the ending
// o: { options: [{art, title, mode, replay}], dur (VoteDuration), start (v the vote clock starts, = EndsAt − dur),
//      ballots: [{t, who, card}] (card −1 = the voter left), me: id, presses: [{t, card}], hover: [{a, b, card}],
//      roulette: [cards] | null, winner, revealHold, endT }
export class VoteScript {
  constructor(o) {
    Object.assign(this, { dur: 10, start: 0.75, open: 0, me: "me", ballots: [], presses: [], hover: [], roulette: null, winner: 0, revealHold: 1.9, endT: 20, crowdCap: 12 }, o);
    this.n = this.options.length;
    this.lockAt = this.start + this.dur;
    this.rouletteEnd = this.roulette ? this.lockAt + 1.25 : this.lockAt + 0.15;
    this.revealAt = this.rouletteEnd;
    this.exitAt = this.revealAt + this.revealHold;
    // my presses become my ballots (only before the lock)
    const mine = this.presses.filter((p) => p.t < this.lockAt).map((p) => ({ t: p.t + 0.08, who: this.me, card: p.card }));
    this.events = [...this.ballots, ...mine].sort((a, b) => a.t - b.t);
    this.L = layout(this.n);
    this.sim();
  }
  myVote(t) { let c = -1, at = -99; for (const p of this.presses) if (p.t <= t && p.t < this.lockAt) { c = p.card; at = p.t; } return { card: c, at }; }
  // badge physics, precomputed at 120 Hz (soft circles that push apart and wander inside their card, like the reference)
  sim() {
    const H = 1 / 120, N = Math.ceil(this.endT / H) + 2;
    const B = new Map(); this.badges = []; this.overflow = {};
    const R0 = 25;
    const region = (card, s) => { const c = this.L.cards[card]; const w = 393 * c.s, h = 210 * c.s, r = R0 * s * c.s; return { x0: c.x + r + 8, x1: c.x + w - r - 8, y0: c.y + r + 2, y1: c.y + h * 0.66 }; };
    let ei = 0;
    const scaleFor = (count) => (count <= 5 ? 1 : count <= 8 ? 0.86 : 0.74);
    for (let k = 0; k < N; k++) {
      const t = k * H;
      while (ei < this.events.length && this.events[ei].t <= t) {
        const ev = this.events[ei++]; let b = B.get(ev.who);
        if (ev.card < 0) { if (b && b.leaveT === undefined) b.leaveT = ev.t; continue; }
        const rnd = K.rng(Math.floor(ev.t * 1000) + ev.who.length * 131 + ev.card * 7);
        const others = [...B.values()].filter((q) => q.card === ev.card && q.leaveT === undefined && q !== b);
        const rg = region(ev.card, 1);
        let best = null, bestD = -1;
        for (let i = 0; i < 28; i++) {
          const x = lerp(rg.x0, rg.x1, rnd()), y = lerp(rg.y0, rg.y1, rnd());
          let d = 1e9; for (const q of others) d = Math.min(d, Math.hypot(q.x - x, q.y - y)); if (!others.length) d = 1e9 - Math.abs(x - (rg.x0 + rg.x1) / 2);
          { const c = this.L.cards[ev.card]; if (x < c.x + 120 * c.s && y < c.y + 70 * c.s) d -= 1e9 * 0 + 400; }
          if (d > bestD) { bestD = d; best = [x, y]; }
        }
        if (!b && others.length >= this.crowdCap - 1) { (this.overflow[ev.card] ||= []).push(ev.t); continue; }
        if (!b) {
          b = { who: ev.who, card: ev.card, x: best[0], y: best[1], vx: 0, vy: 0, arriveT: ev.t, ph: rnd() * 6.28, ph2: rnd() * 6.28, track: new Float32Array(N * 3).fill(NaN), hist: [{ t: ev.t, card: ev.card }] };
          B.set(ev.who, b); this.badges.push(b);
        } else if (b.card !== ev.card) {
          b.flight = { t0: ev.t, from: [b.x, b.y], to: best, dur: 0.42 }; b.card = ev.card; b.hist.push({ t: ev.t, card: ev.card, fly: true });
        }
      }
      // forces
      const live = [...B.values()].filter((b) => b.leaveT === undefined || t < b.leaveT + 0.5);
      const counts = {}; for (const b of live) if (!b.flight) counts[b.card] = (counts[b.card] || 0) + 1;
      for (const b of live) {
        const s = scaleFor(counts[b.card] || 1); b.s = s;
        if (b.flight) {
          const u = (t - b.flight.t0) / b.flight.dur;
          if (u >= 1) { b.x = b.flight.to[0]; b.y = b.flight.to[1]; b.vx = b.vy = 0; b.landT = b.flight.t0 + b.flight.dur; b.flight = null; }
          else { const e = inOutCubic(u); b.x = lerp(b.flight.from[0], b.flight.to[0], e); b.y = lerp(b.flight.from[1], b.flight.to[1], e) - 70 * Math.sin(Math.PI * e); }
          continue;
        }
        const rg = region(b.card, s), R = R0 * s;
        const wx = 10 * Math.sin(t * 0.55 + b.ph) , wy = 6 * Math.sin(t * 0.8 + b.ph2);
        b.vx += (wx - b.vx) * 1.6 * H; b.vy += (wy - b.vy) * 1.6 * H;
        for (const q of live) {
          if (q === b || q.card !== b.card || q.flight) continue;
          const dx = b.x - q.x, dy = b.y - q.y, d = Math.hypot(dx, dy) || 0.01, min = R * 2;
          if (d < min) { const f = (min - d) * 26 * H; b.vx += (dx / d) * f * 60; b.vy += (dy / d) * f * 60; }
        }
        // keep off the mode tag (card-local 6..86 x 4..40), like today's icons keep off the name / count
        { const c = this.L.cards[b.card]; const tx0 = c.x + 6 * c.s, tx1 = c.x + 86 * c.s, ty0 = c.y + 4 * c.s, ty1 = c.y + 40 * c.s;
          const qx = clamp(b.x, tx0, tx1), qy = clamp(b.y, ty0, ty1), dx = b.x - qx, dy = b.y - qy, dd = Math.hypot(dx, dy);
          if (dd < R) { const nx = dd > 0.01 ? dx / dd : 0.6, ny = dd > 0.01 ? dy / dd : 0.8; b.vx += nx * (R - dd) * 50 * H; b.vy += ny * (R - dd) * 50 * H; } }
        if (b.x < rg.x0) b.vx += (rg.x0 - b.x) * 40 * H; if (b.x > rg.x1) b.vx -= (b.x - rg.x1) * 40 * H;
        if (b.y < rg.y0) b.vy += (rg.y0 - b.y) * 40 * H; if (b.y > rg.y1) b.vy -= (b.y - rg.y1) * 40 * H;
        const damp = Math.exp(-2.2 * H); b.vx *= damp; b.vy *= damp;
        const vmax = 60; const sp = Math.hypot(b.vx, b.vy); if (sp > vmax) { b.vx *= vmax / sp; b.vy *= vmax / sp; }
        b.x += b.vx * H; b.y += b.vy * H;
      }
      for (const b of this.badges) { if (B.get(b.who) === b && (b.leaveT === undefined || t < b.leaveT + 0.5) && t >= b.arriveT) { b.track[k * 3] = b.x; b.track[k * 3 + 1] = b.y; b.track[k * 3 + 2] = b.s || 1; } }
    }
    this.H = H;
  }
  at(b, t) { const k = clamp(Math.round(t / this.H), 0, b.track.length / 3 - 1); const x = b.track[k * 3]; if (Number.isNaN(x)) return null; return [x, b.track[k * 3 + 1], b.track[k * 3 + 2]]; }
  cardOf(b, t) { let c = -1; for (const h of b.hist) if (h.t <= t) c = h.card; return c; }
  votesAt(t) { const v = new Array(this.n).fill(0); for (const b of this.badges) { if (t < b.arriveT || (b.leaveT !== undefined && t >= b.leaveT)) continue; const c = this.cardOf(b, t); if (c >= 0) v[c]++; } return v; }
  hoverAmt(card, t) {
    let v = 0;
    for (const h of this.hover) {
      if (h.card !== card || t < h.a) continue;
      const up = 1 - Math.exp(-(Math.min(t, h.b) - h.a) / 0.035);
      v = Math.max(v, t <= h.b ? up : up * Math.exp(-(t - h.b) / 0.04));
    }
    return t >= this.lockAt ? v * Math.exp(-(t - this.lockAt) / 0.05) : v;
  }
}

// ------------------------------------------------------------------ one card
class Card {
  constructor(parent, opt, i, figmaBadges) {
    this.i = i; this.opt = opt; this.art = ART[opt.art];
    const e = (this.e = el("div", "card", parent));
    this.face = el("div", "face", e); this.face.style.background = this.art.grad;
    this.clip = el("div", "clip", e);
    const [rx, ry, rs] = this.art.rays;
    this.rays = img(this.clip, "rays.png", rx, ry, rs, rs, { op: 0.22 }); this.rays.style.transformOrigin = "50% 50%";
    this.clouds = img(this.clip, "clouds.png", 0, 0, 393, 210, { op: 0.12 });
    this.layers = this.art.layers.map((L, k) => {
      const wrap = el("div", "layer", this.clip);
      if (L.m) {
        Object.assign(wrap.style, { left: "0px", top: "0px", width: L.w + "px", height: L.h + "px", transformOrigin: "0 0", transform: `matrix(${L.m.join(",")})` });
        const inner = el("div", "layer", wrap); Object.assign(inner.style, { left: "0px", top: "0px", width: L.w + "px", height: L.h + "px", transformOrigin: `${L.pivot[0]}px ${L.pivot[1]}px` });
        img(inner, L.src, 0, 0, L.w, L.h); return { L, wrap, inner, k };
      }
      Object.assign(wrap.style, { left: L.x + "px", top: L.y + "px", width: L.w + "px", height: L.h + "px", transformOrigin: L.kind === "player" ? "50% 100%" : "50% 50%" });
      img(wrap, L.src, 0, 0, L.w, L.h); return { L, wrap, inner: wrap, k };
    });
    this.grain = el("div", "abs", this.clip); Object.assign(this.grain.style, { left: 0, top: 0, width: "393px", height: "210px", backgroundImage: "url(art/grain.png)", backgroundSize: "128px 128px", opacity: 0.06 });
    this.shade = el("div", "abs", this.clip); Object.assign(this.shade.style, { left: 0, top: "84px", width: "393px", height: "126px", background: "linear-gradient(180deg, rgba(0,0,0,0) 0%, rgba(0,0,0,0.62) 100%)" });
    this.half = img(this.clip, "halftone.png", this.art.half, 0, 120, 120, { op: 0.12 });
    this.gloss = el("div", "abs", this.clip); Object.assign(this.gloss.style, { left: 0, top: 0, width: "393px", height: "73.5px", background: "linear-gradient(180deg, rgba(255,255,255,0.16) 0%, rgba(255,255,255,0) 100%)" });
    this.glint = el("div", "glint", this.clip);
    this.badgeLayer = el("div", "abs", this.clip); Object.assign(this.badgeLayer.style, { left: 0, top: 0, width: "393px", height: "210px" });
    this.rim = el("div", "rim", e);
    this.title = el("div", "ttl f", e, opt.title); Object.assign(this.title.style, { left: "0px", width: "393px", top: "143px", fontSize: (48 * FS).toFixed(1) + "px", lineHeight: "58px" });
    if (opt.mode) { this.tag = el("div", "tag f", e, opt.mode); Object.assign(this.tag.style, { left: "14px", top: "8px", fontSize: "24px", lineHeight: "30px", opacity: 0 }); }
    if (opt.replay) {
      this.replay = el("div", "gx f", e); Object.assign(this.replay.style, { left: "-10px", top: "-26px", fontSize: "30px", lineHeight: "36px", transformOrigin: "30% 60%" });
      const o = el("span", "", this.replay, "REPLAY!"); Object.assign(o.style, { color: "#0a0a14", WebkitTextStroke: "6px #0a0a14" });
      const g = el("span", "g", this.replay, "REPLAY!"); g.style.setProperty("--g", "linear-gradient(180deg,#fff27a 0%,#ffd21e 60%,#f0a400 100%)");
    }
    this.dim = el("div", "dim", e);
    this.sel = el("div", "sel", e);
    this.focus = el("div", "sel", e);
    this.figmaBadges = figmaBadges ? FIGMA_BADGES.map((fb) => {
      const b = el("div", "badge", this.badgeLayer); Object.assign(b.style, { left: fb.x + "px", top: fb.y + "px", transform: `rotate(${fb.r}deg)` });
      img(b, "badge_splat.png", 0, 0, 77, 77, { cls: "sp" }); img(b, "av_figma.png", 28.6, 24.2, 23.1, 23.1); return b;
    }) : null;
  }
}

// ------------------------------------------------------------------ the whole screen
export class MapVote {
  // o: { script, figmaBadges (draw the frame's example splats), headSize (px of the headshot in the 77 px splat: 44 ★ / 23.1 as drawn),
  //      tags (mode tags), noIdle, lowQ, label: "VOTING", reveal: "NEXT!" | null, version, shiftY, scale }
  constructor(parent, o) {
    this.o = Object.assign({ headSize: 44, label: "VOTING", reveal: "NEXT!", version: true, scale: 1, cx: 960, cy: 540 }, o);
    const S = (this.S = o.script);
    this.root = el("div", "mv", parent);
    const L = S.L;
    // panel backing (Rectangle 10892), title group (Group 524), cards (Classic Modes), bar (Group 525)
    this.panel = el("div", "panelbg", this.root); Object.assign(this.panel.style, { left: L.panel.x + "px", top: L.panel.y + "px", width: L.panel.w + "px", height: L.panel.h + "px", transformOrigin: "50% 50%" });
    this.drops = []; for (let i = 0; i < 10; i++) { const d = el("div", "drop", this.root); d.style.background = "#cdb6ff"; this.drops.push(d); }
    this.dropList = K.drops(10, { Distance: [0.04, 0.14], Size: [14, 26], Hold: 0.3 }, 77);
    this.lineL = el("div", "abs", this.root); Object.assign(this.lineL.style, { left: FIG.lineL.x + "px", top: FIG.lineL.y + "px", width: FIG.lineL.w + "px", height: "3px", borderRadius: "2px", background: "linear-gradient(270deg, rgba(226,210,255,0.95) 0%, rgba(226,210,255,0.15) 100%)", transformOrigin: "100% 50%" });
    this.lineR = el("div", "abs", this.root); Object.assign(this.lineR.style, { left: FIG.lineR.x + "px", top: FIG.lineR.y + "px", width: FIG.lineR.w + "px", height: "3px", borderRadius: "2px", background: "linear-gradient(90deg, rgba(226,210,255,0.95) 0%, rgba(226,210,255,0.15) 100%)", transformOrigin: "0% 50%" });
    this.starL = img(this.root, "star.svg", FIG.starL.x, FIG.starL.y, 40, 39); this.starR = img(this.root, "star.svg", FIG.starR.x, FIG.starR.y, 40, 39);
    for (const s of [this.starL, this.starR]) s.style.transformOrigin = "50% 54%";
    this.spark = [0, 1].map(() => { const s = el("div", "abs", this.root); Object.assign(s.style, { width: "18px", height: "18px", background: "radial-gradient(circle, #fff 0%, rgba(255,255,255,0) 70%)", opacity: 0 }); return s; });
    this.label = el("div", "gx f", this.root); Object.assign(this.label.style, { left: "0px", width: "1920px", top: "382px", height: "50px", textAlign: "center", fontSize: (40 * FS).toFixed(1) + "px", lineHeight: "50px", transformOrigin: "960px 25px" });
    this.setLabel(this.o.label);
    this.cards = S.options.map((opt, i) => { const c = new Card(this.root, { ...opt, mode: this.o.tags ? opt.mode : null }, i, this.o.figmaBadges); const lc = L.cards[i]; Object.assign(c.e.style, { left: lc.x + "px", top: lc.y + "px" }); c.lc = lc; return c; });
    this.burst = el("div", "abs", this.root); Object.assign(this.burst.style, { width: "520px", height: "520px", opacity: 0, transformOrigin: "50% 50%" });
    this.burst.innerHTML = `<svg viewBox="-100 -100 200 200" width="520" height="520"><path d="${K.blobPath(62, 5, 9, 0.22)}" fill="#c9adff"/></svg>`;
    this.burstDrops = []; for (let i = 0; i < 12; i++) { const d = el("div", "drop", this.root); d.style.background = "#d9c6ff"; this.burstDrops.push(d); }
    this.burstList = K.drops(12, { Distance: [0.25, 0.65], Size: [16, 34], Hold: 0.32 }, 91);
    this.track = el("div", "panelbg", this.root); Object.assign(this.track.style, { left: L.track.x + "px", top: L.track.y + "px", width: L.track.w + "px", height: "20px", transformOrigin: "50% 50%" });
    this.fill = el("div", "abs", this.root); Object.assign(this.fill.style, { top: L.track.y + "px", height: "20px", borderRadius: "10px", boxSizing: "border-box", border: "1.5px solid rgba(255,255,255,0.4)", background: "linear-gradient(90deg,#eadcff 0%,#b994ff 50%,#eadcff 100%)", overflow: "hidden", transformOrigin: "50% 50%" });
    this.tick = el("div", "abs", this.fill); Object.assign(this.tick.style, { top: "-4px", width: "120px", height: "28px", background: "linear-gradient(90deg, rgba(255,255,255,0) 0%, rgba(255,255,255,0.85) 50%, rgba(255,255,255,0) 100%)", opacity: 0 });
    this.flash = el("div", "abs", this.fill); Object.assign(this.flash.style, { left: 0, top: 0, width: "100%", height: "100%", background: "#fff", opacity: 0 });
    this.barDrops = []; for (let i = 0; i < 12; i++) { const d = el("div", "drop", this.root); d.style.background = "#e2d2ff"; this.barDrops.push(d); }
    this.barList = K.drops(12, { Distance: [0.3, 0.8], Size: [10, 20], Hold: 0.28 }, 33);
    if (this.o.version) { this.ver = el("div", "f abs", this.root, "v12544 (BETA) • United States • 31ms"); Object.assign(this.ver.style, { left: "0px", width: "1920px", top: "1041px", textAlign: "center", fontSize: (20 * FS).toFixed(1) + "px", color: "rgba(0,0,0,0.38)" }); }
    // voter badges (one element per voter, created on first use)
    this.bEls = new Map();
    this.root.style.transformOrigin = `${this.o.cx}px ${this.o.cy}px`;
  }
  setLabel(text) {
    this.label.innerHTML = "";
    const w = el("div", "abs", this.label); Object.assign(w.style, { left: "0px", width: "1920px", top: "0px", textAlign: "center" });
    const sh = el("span", "", w, text); Object.assign(sh.style, { position: "absolute", left: "0", width: "1920px", top: "2px", color: "rgba(42,6,96,0.4)" });
    const g = el("span", "", w, text); Object.assign(g.style, { position: "absolute", left: "0", width: "1920px", top: "0px", color: "transparent", WebkitBackgroundClip: "text", backgroundClip: "text", backgroundImage: "linear-gradient(180deg,#eadcff 15%,#b994ff 85%)" });
    this._label = text;
  }
  badgeEl(who) {
    let b = this.bEls.get(who);
    if (b) return b;
    const S = this.S; const mine = who === S.me;
    const e = el("div", "badge", this.root);
    const sp = img(e, "badge_splat.png", 0, 0, 77, 77, { cls: "sp" });
    const hs = this.o.headSize; const hd = el("div", "hd", e); Object.assign(hd.style, { left: px(38.5 + 1.65 - hs / 2), top: px(38.5 - 2.75 - hs / 2), width: px(hs), height: px(hs), background: "#fff" });
    const hi = el("img", "", hd); hi.src = mine ? "art/av_figma.png" : head(hashStr(who));
    if (mine && !this.o.figmaHeadForMe) hi.src = "art/av_figma.png";
    let ring = null; if (mine) { ring = el("div", "ring", e); Object.assign(ring.style, { left: px(38.5 + 1.65 - hs / 2 - 3), top: px(38.5 - 2.75 - hs / 2 - 3), width: px(hs + 6), height: px(hs + 6), border: "3px solid #b994ff" }); }
    const drops = []; for (let i = 0; i < 5; i++) { const d = el("div", "drop", e); d.style.background = "#fff"; drops.push(d); }
    b = { e, sp, hd, ring, drops, list: K.drops(5, { Distance: [0.3, 0.7], Size: [8, 15], Hold: 0.25 }, hashStr(who) % 997) };
    this.bEls.set(who, b); return b;
  }
  // ---------------------------------------------------------------- per frame
  update(v, extra = {}) {
    const S = this.S, o = this.o;
    const tOpen = v - S.open;
    const exitT = v - S.exitAt;
    const dryK = exitT > 0 ? K.dry(exitT, 2) : { s: 1, a: 1 };
    this.root.style.opacity = dryK.a.toFixed(3);
    this.root.style.transform = `scale(${(dryK.s * o.scale).toFixed(4)})`;
    // E2 panel: a goo splat-in (Panel preset at 2.5x time) + a jelly settle + lavender goo droplets
    const pl = K.land(tOpen - 0.05, { From: 0.55, Peak: 1.05, Hit: 0.09, Settle: 0.16, Turn: 0 }, 2.5);
    const jt = tOpen - 0.05 - 0.25 * 2.5; const jig = jt > 0 ? 0.03 * Math.sin(jt * 2 * Math.PI * 3.1) * Math.exp(-jt / 0.25) : 0;
    this.panel.style.opacity = pl.a.toFixed(3);
    this.panel.style.transform = `scale(${(pl.s * (1 + jig)).toFixed(4)}, ${(pl.s * (1 - jig)).toFixed(4)})`;
    const pc = [S.L.panel.x + S.L.panel.w / 2, S.L.panel.y + S.L.panel.h / 2];
    this.drops.forEach((d, i) => {
      const q = K.drop(tOpen - 0.12, this.dropList[i], 620, { Squash: 0.2, Start: 0.92, Drag: 10 }, 2);
      if (!q || o.lowQ) { d.style.opacity = 0; return; }
      Object.assign(d.style, { left: px(pc[0] + q.x - q.w / 2), top: px(pc[1] + q.y - q.h / 2), width: px(q.w), height: px(q.h), opacity: (q.a * 0.9).toFixed(3), transform: `rotate(${q.rot.toFixed(1)}deg)` });
    });
    // E3 title: VOTING stamps, the stars spin in, the lines draw outward; I3 stars twinkle every 3 s
    const lab = K.land(tOpen - 0.25, K.Presets.Stamp, 2);
    let labS = lab.s, labA = lab.a;
    if (S.revealAt && v >= S.revealAt && o.reveal && this._label !== o.reveal) this.setLabel(o.reveal);
    if (v < S.revealAt && this._label !== o.label) this.setLabel(o.label);
    if (o.reveal && v >= S.revealAt) { const r2 = K.land(v - S.revealAt, K.Presets.Stamp, 2); labS = r2.s; labA = 1; }
    this.label.style.opacity = labA.toFixed(3); this.label.style.transform = `scale(${labS.toFixed(4)})`;
    [this.starL, this.starR].forEach((s, i) => {
      const u = (tOpen - 0.32 - i * 0.06) / 0.45; const a = clamp(u * 3, 0, 1);
      let sc = u <= 0 ? 0 : outBack(u, 2.2), rot = (1 - outCubic(u)) * (i ? 150 : -150);
      const tw = ((tOpen - 2.0 - i * 0.25) % 3 + 3) % 3; if (tOpen > 2 && tw < 0.4 && !o.noIdle) { sc *= K.punch(tw, 1.18, 1.3); rot += 14 * Math.sin(Math.PI * tw / 0.4); }
      s.style.opacity = a.toFixed(3); s.style.transform = `rotate(${rot.toFixed(1)}deg) scale(${sc.toFixed(3)})`;
      const sp = this.spark[i]; const sx = i ? FIG.starR.x + 30 : FIG.starL.x - 4, sy = i ? FIG.starR.y - 6 : FIG.starL.y - 8;
      const fa = tOpen > 2 && tw < 0.45 && !o.noIdle ? Math.sin(Math.PI * tw / 0.45) : 0;
      Object.assign(sp.style, { left: sx + "px", top: sy + "px", opacity: fa.toFixed(3), transform: `scale(${(0.6 + fa).toFixed(2)}) rotate(45deg)` });
    });
    const lu = outCubic((tOpen - 0.4) / 0.35);
    this.lineL.style.transform = `scaleX(${lu.toFixed(4)})`; this.lineR.style.transform = `scaleX(${lu.toFixed(4)})`;
    this.lineL.style.opacity = this.lineR.style.opacity = clamp(lu * 3, 0, 1).toFixed(3);
    // cards
    const my = S.myVote(v);
    const winner = S.winner;
    this.cards.forEach((c, i) => this.updateCard(c, i, v, tOpen, my, winner, extra));
    // E5 / I4 / I5 the bar
    this.updateBar(v, tOpen);
    // voter badges
    this.updateBadges(v);
    // R3 winner burst
    const rt = v - S.revealAt; const wc = this.cards[winner];
    if (rt > -0.01 && rt < 1.2 && !o.noReveal) {
      const lc = wc.lc; const cx = lc.x + 196.5 * lc.s, cy = lc.y + 105 * lc.s;
      const k = K.burst(rt, 2.2);
      Object.assign(this.burst.style, { left: px(cx - 260), top: px(cy - 260), opacity: (k.a * 0.55).toFixed(3), transform: `scale(${(k.s * 1.25).toFixed(3)})` });
      this.burstDrops.forEach((d, i) => { const q = K.drop(rt, this.burstList[i], 240, { Squash: 0.6, Drag: 9 }, 2); if (!q || o.lowQ) { d.style.opacity = 0; return; } Object.assign(d.style, { left: px(cx + q.x - q.w / 2), top: px(cy + q.y - q.h / 2), width: px(q.w), height: px(q.h), opacity: q.a.toFixed(3), transform: `rotate(${q.rot.toFixed(1)}deg)` }); });
      this.root.insertBefore(this.burst, wc.e);
    } else { this.burst.style.opacity = 0; this.burstDrops.forEach((d) => (d.style.opacity = 0)); }
  }
  updateCard(c, i, v, tOpen, my, winner, extra) {
    const S = this.S, o = this.o;
    const lc = c.lc; const t0 = 0.3 + 0.12 * i; const ct = tOpen - t0;
    // E4 the card drops in (jelly land) and settles with a squash
    const ld = K.land(ct, { From: 0.55, Peak: 1.05, Hit: 0.09, Settle: 0.14, Turn: 5 }, 2.5, i % 2 ? -1 : 1);
    const jt = ct - 0.23 * 2.5; const jig = jt > 0 ? 0.025 * Math.sin(jt * 2 * Math.PI * 3.4) * Math.exp(-jt / 0.22) : 0;
    let s = ld.s * lc.s, sx = 1 + jig, sy = 1 - jig, rot = ld.r, y = (1 - outCubic(ct / 0.5)) * 40, alpha = ld.a;
    // B1 hover / gamepad focus, B2 press, B3 my vote, R3 / R4 the reveal
    const hv = S.hoverAmt(i, v);
    const pr = S.presses.filter((p) => p.card === i && p.t <= v).reduce((m, p) => (v - p.t < 0.3 ? K.press(v - p.t) : m), 1);
    const hoverIn = S.hover.filter((h) => h.card === i && h.a <= v).map((h) => v - h.a).filter((d) => d < 0.6)[0];
    if (hoverIn !== undefined && !o.noIdle) { const w = Math.exp(-hoverIn / 0.18); sx *= 1 + 0.02 * Math.sin(hoverIn * 2 * Math.PI * 3) * w; sy *= 1 - 0.02 * Math.sin(hoverIn * 2 * Math.PI * 3) * w; rot += 1 * Math.sin(hoverIn * 2 * Math.PI * 2.2) * w; }
    s *= (1 + 0.035 * hv) * pr; y -= 4 * hv;
    const rt = v - S.revealAt;
    let dim = 0;
    if (rt >= 0 && !o.noReveal) {
      if (i === winner) { s *= lerp(1, 1.1, outBack(rt / 0.45, 2)); y -= 8 * outCubic(rt / 0.45); }
      else { s *= lerp(1, 0.94, outCubic(rt / 0.3)); dim = 0.55 * outCubic(rt / 0.3); }
    }
    // R2 roulette: a white frame hops between the tied cards, slowing down, and stops on the winner
    let focus = 0;
    if (S.roulette && v >= S.lockAt + 0.1 && v < S.revealAt + 0.25 && !o.noReveal) {
      const hop = rouletteAt(S, v); if (hop === i) focus = 1;
    }
    if (extra.focus === i) focus = Math.max(focus, 1);
    c.e.style.opacity = alpha.toFixed(3);
    c.e.style.transform = `translateY(${y.toFixed(2)}px) rotate(${rot.toFixed(2)}deg) scale(${(s * sx).toFixed(4)}, ${(s * sy).toFixed(4)})`;
    c.e.style.transformOrigin = "50% 50%";
    if (lc.s !== 1) { c.e.style.width = "393px"; }
    c.dim.style.opacity = dim.toFixed(3);
    // selection looks: hover = white inner stroke + glow (B1); my vote = 4 px white outline + lavender glow (B3, the reference's white frame)
    const mine = my.card === i && v >= my.at ? clamp((v - my.at) / 0.12, 0, 1) : 0;
    const showMine = mine * (rt >= 0 && i !== winner ? 0.4 : 1);
    const breathe = 0.75 + 0.25 * Math.sin(v * 2.4);
    c.sel.style.opacity = showMine.toFixed(3);
    c.sel.style.border = "4px solid #ffffff";
    c.sel.style.boxShadow = `0 0 ${(18 * breathe).toFixed(1)}px rgba(185,148,255,0.9), inset 0 0 10px rgba(185,148,255,0.6)`;
    const fo = Math.max(hv * 0.85, focus);
    c.focus.style.opacity = fo.toFixed(3);
    c.focus.style.border = focus ? "5px solid #ffffff" : "3px solid rgba(255,255,255,0.75)";
    c.focus.style.boxShadow = focus ? "0 0 26px rgba(255,255,255,0.9)" : "0 0 14px rgba(255,255,255,0.45)";
    // E4a / I1 card art: splats bloom, flags rise and flutter, players hop in and bob; rays turn, clouds drift
    const idle = o.noIdle ? 0 : 1;
    c.rays.style.transform = `rotate(${(idle * v * 6).toFixed(2)}deg)`;
    c.clouds.style.transform = `translateX(${(idle * 6 * Math.sin(v * 0.6 + i)).toFixed(2)}px)`;
    c.layers.forEach((Lr) => {
      const L = Lr.L, k = Lr.k, at = ct - 0.08 - 0.05 * k;
      if (L.kind === "splat") {
        const q = K.land(at, K.Presets.Splat, 2, k % 2 ? -1 : 1);
        const wob = 1 + idle * 0.025 * Math.sin(v * 3.1 + k * 1.7);
        Lr.wrap.style.opacity = q.a.toFixed(3); Lr.wrap.style.transform = `rotate(${q.r.toFixed(1)}deg) scale(${(q.s * wob).toFixed(4)})`;
      } else if (L.kind === "flag") {
        const u = at / 0.42; const yy = u <= 0 ? 80 : (1 - outBack(u, 1.4)) * 80;
        const fl = idle * (2.5 * Math.sin(v * 4.4 + k) );
        Lr.wrap.style.opacity = clamp(u * 4, 0, 1).toFixed(3);
        Lr.inner.style.transform = `translateY(${yy.toFixed(1)}px) rotate(${(fl * L.side).toFixed(2)}deg) scaleX(${(1 + idle * 0.025 * Math.sin(v * 6.3 + k)).toFixed(4)})`;
      } else if (L.kind === "player") {
        const u = at / 0.36; const yy = u <= 0 ? 60 : (1 - outBack(u, 1.6)) * 60;
        const ph = ((v + k * 0.4) % 1.7) / 1.7; const hop = idle * (ph < 0.18 ? -4 * Math.sin(Math.PI * ph / 0.18) : 0);
        Lr.wrap.style.opacity = clamp(u * 4, 0, 1).toFixed(3);
        Lr.wrap.style.transform = `translateY(${(yy + hop).toFixed(2)}px) scaleY(${(1 + (hop < 0 ? 0.03 : 0)).toFixed(3)})`;
      }
    });
    // E4b the title stamps on; the mode tag slides in; REPLAY! wobbles
    const tt = K.land(ct - 0.3, K.Presets.Stamp, 2);
    c.title.style.opacity = tt.a.toFixed(3); c.title.style.transform = `scale(${tt.s.toFixed(4)})`;
    if (c.tag) { const u = outCubic((ct - 0.36) / 0.3); c.tag.style.opacity = u.toFixed(3); c.tag.style.transform = `translateX(${((1 - u) * -18).toFixed(1)}px)`; }
    if (c.replay) { const u = K.land(ct - 0.42, K.Presets.Stamp, 2); const w = idle * Math.sin(v * 3.2); c.replay.style.opacity = u.a.toFixed(3); c.replay.style.transform = `rotate(${(-4 + 3 * w).toFixed(2)}deg) scale(${(u.s * (1 + 0.04 * Math.sin(v * 6.4))).toFixed(4)})`; }
    // I2 gloss glint every 4.5 s (staggered per card)
    const gp = ((v - 1.6 - i * 0.6) % 4.5 + 4.5) % 4.5;
    if (!o.noIdle && v > 1.6 && gp < 0.7) { const u = gp / 0.7; c.glint.style.opacity = Math.sin(Math.PI * u).toFixed(3); c.glint.style.left = px(-140 + u * 600); } else c.glint.style.opacity = 0;
  }
  updateBar(v, tOpen) {
    const S = this.S, o = this.o, T = S.L.track;
    const ou = outCubic((tOpen - 0.62) / 0.35);
    this.track.style.opacity = clamp(ou * 2, 0, 1).toFixed(3); this.track.style.transform = `scaleX(${ou.toFixed(4)})`;
    const el = v - S.start, frac = clamp(el / S.dur, 0, 1);
    const minW = 20, w = el < 0 ? 0 : lerp(minW, T.w, frac);
    const cx = T.x + T.w / 2;
    // I5 the last 3 s pulse on each tick; R1 the lock pop
    const remain = S.dur - el, sec = Math.floor(el);
    const since = el - sec; let pulse = 1, flash = 0;
    if (el >= 0 && remain <= 3.0 && remain > 0 && since < 0.25) { pulse = 1 + 0.3 * Math.sin(Math.PI * since / 0.25); flash = 0.35 * Math.sin(Math.PI * since / 0.25); }
    const lt = v - S.lockAt;
    if (lt >= 0) { pulse = lt < 0.3 ? 1 + 0.45 * Math.sin(Math.PI * lt / 0.3) : 1; flash = lt < 0.36 ? Math.max(0, 1 - lt / 0.36) : 0; }
    Object.assign(this.fill.style, { left: px(cx - w / 2), width: px(w), opacity: el < 0 ? 0 : ((1 - clamp((lt - 1.2) / 0.3, 0, 1)) * clamp(ou * 2, 0, 1)).toFixed(3), transform: `scaleY(${pulse.toFixed(3)})` });
    this.flash.style.opacity = flash.toFixed(3);
    // I4 the tick: a white shine sweeps left → right across the fill once per second (0.25 s pass, the reference)
    if (el >= 1 && lt < 0 && since < 0.25) { const u = since / 0.25; this.tick.style.opacity = Math.sin(Math.PI * u).toFixed(3); this.tick.style.left = px(-120 + u * (w + 120)); } else this.tick.style.opacity = 0;
    this.barDrops.forEach((d, i) => { const q = K.drop(lt, this.barList[i], 60, { Squash: 0.8, Drag: 9 }, 2); if (!q || o.lowQ) { d.style.opacity = 0; return; } Object.assign(d.style, { left: px(cx + q.x - q.w / 2), top: px(T.y + 10 + q.y - q.h / 2), width: px(q.w), height: px(q.h), opacity: q.a.toFixed(3), transform: `rotate(${q.rot.toFixed(1)}deg)` }); });
  }
  updateBadges(v) {
    const S = this.S, o = this.o;
    // V5 a "+N" splat for the voters beyond the cap (12 per card)
    for (let ci = 0; ci < S.n; ci++) {
      const list = (S.overflow[ci] || []).filter((tt) => tt <= v); const key = "+" + ci;
      if (!list.length) { const e0 = this.bEls.get(key); if (e0) e0.e.style.opacity = 0; continue; }
      let e = this.bEls.get(key);
      if (!e) { const root = el("div", "badge", this.root); img(root, "badge_splat.png", 0, 0, 77, 77, { cls: "sp" }); const tx = el("div", "f abs", root); Object.assign(tx.style, { left: "0px", width: "77px", top: "20px", textAlign: "center", fontSize: "25px", lineHeight: "34px", color: "#2a1660" }); e = { e: root, tx }; this.bEls.set(key, e); }
      e.tx.textContent = "+" + (list.length + 1);
      const lc = S.L.cards[ci]; const q = K.land(v - list[0], K.Presets.Splat, 2); const pp = K.punch(v - list[list.length - 1], 1.15, 1.2);
      Object.assign(e.e.style, { left: px(lc.x + 393 * lc.s - 80), top: px(lc.y + 10), opacity: q.a.toFixed(3), zIndex: 25, transform: `rotate(${q.r.toFixed(1)}deg) scale(${(q.s * pp * 0.9).toFixed(3)})` });
      this.root.appendChild(e.e);
    }
    for (const b of S.badges) {
      const e = this.badgeEl(b.who);
      const p = S.at(b, v);
      if (!p || v < b.arriveT) { e.e.style.opacity = 0; continue; }
      const [x, y, cs] = p;
      const card = S.cardOf(b, v); const lc = S.L.cards[Math.max(card, 0)];
      const mine = b.who === S.me;
      // V2 the splat lands (InkSplat Splat at 2x time) + its droplets; V4 a flight between cards; leaving = dry away
      const at = v - b.arriveT;
      let q = K.land(at, K.Presets.Splat, 2, hashStr(b.who) % 2 ? 1 : -1);
      const fl = b.hist.filter((h) => h.fly && h.t <= v).pop();
      let flyScale = 1, dropT = at;
      if (fl) { const u = (v - fl.t) / 0.42; if (u < 1) { flyScale = 1 + 0.25 * Math.sin(Math.PI * clamp(u, 0, 1)); q = { s: 1, r: 0, a: 1 }; } else { const lt = v - fl.t - 0.42; const sq = lt < 0.3 ? 0.12 * Math.sin(lt * 2 * Math.PI * 3.3) * Math.exp(-lt / 0.1) : 0; flyScale = 1 + sq; dropT = lt; } }
      let a = q.a, s = q.s * flyScale;
      // E6: splats that were there before the screen opened appear with their card (after it lands), not before
      a *= clamp((v - S.open - (0.3 + 0.12 * Math.max(card, 0)) - 0.2) / 0.2, 0, 1);
      if (b.leaveT !== undefined && v >= b.leaveT) { const d = K.dry(v - b.leaveT, 2); a *= d.a; s *= d.s; }
      const rt = v - S.revealAt;
      if (rt >= 0 && !o.noReveal) { if (card === S.winner) s *= K.punch(rt - 0.15 - (hashStr(b.who) % 7) * 0.04, 1.18, 1.4); else a *= 1 - 0.45 * outCubic(rt / 0.3); }
      // the card's own entrance / reveal scale applies to the badges on it
      const cScale = (rt >= 0 && !o.noReveal) ? (card === S.winner ? lerp(1, 1.1, outBack(rt / 0.45, 2)) : lerp(1, 0.94, outCubic(rt / 0.3))) : 1;
      const ccx = lc.x + 196.5 * lc.s, ccy = lc.y + 105 * lc.s;
      const rx = ccx + (x - ccx) * cScale, ry = ccy + (y - ccy) * cScale - (rt >= 0 && card === S.winner && !o.noReveal ? 8 * outCubic(rt / 0.45) : 0);
      const wob = o.noIdle ? 0 : 6 * Math.sin(v * 1.3 + (hashStr(b.who) % 10));
      const size = cs * lc.s * (mine ? 1.15 : 1) * cScale;
      Object.assign(e.e.style, { left: px(rx - 38.5), top: px(ry - 38.5), opacity: a.toFixed(3), zIndex: mine ? 30 : 20, transform: `rotate(${(q.r + wob).toFixed(1)}deg) scale(${(s * size).toFixed(4)})` });
      // the headshot pops in a beat after the splat (Dot preset)
      const hq = K.land(at - 0.06, K.Presets.Dot, 2); e.hd.style.transform = `scale(${hq.s.toFixed(3)})`; e.hd.style.opacity = hq.a.toFixed(3);
      if (e.ring) { e.ring.style.transform = `scale(${hq.s.toFixed(3)})`; e.ring.style.opacity = hq.a.toFixed(3); }
      e.drops.forEach((d, i) => { const r = K.drop(dropT, e.list[i], 34, { Drag: 12 }, 2); if (!r || o.lowQ) { d.style.opacity = 0; return; } Object.assign(d.style, { left: px(38.5 + r.x - r.w / 2), top: px(38.5 + r.y - r.h / 2), width: px(r.w), height: px(r.h), opacity: r.a.toFixed(3), transform: `rotate(${r.rot.toFixed(1)}deg)` }); });
      // keep the badges above their card (cards are siblings in .mv)
      this.root.appendChild(e.e);
    }
  }
}
export function rouletteAt(S, v) {
  const list = S.roulette; if (!list) return S.winner;
  const t0 = S.lockAt + 0.1, t1 = S.revealAt; if (v >= t1) return S.winner;
  // hop times: intervals grow from 0.07 s to 0.26 s; the last hop lands on the winner
  const hops = []; let t = t0, iv = 0.07; while (t < t1) { hops.push(t); t += iv; iv = Math.min(0.26, iv * 1.22); }
  let idx = 0; for (let k = 0; k < hops.length; k++) if (hops[k] <= v) idx = k;
  const off = (list.indexOf(S.winner) - (hops.length - 1) % list.length + list.length * 10) % list.length;
  return list[(idx + off) % list.length];
}
export function hashStr(s) { let h = 7; for (let i = 0; i < s.length; i++) h = (h * 31 + s.charCodeAt(i)) >>> 0; return h; }
