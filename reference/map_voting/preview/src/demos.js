// demos.js — the demos behind the Map Voting plan videos. tools/record.mjs steps window.__mk.run(t) frame by frame; every
// demo is a pure function of t. The screen is vote.js (the Figma frame + the plan's motion); captions name the PLAN.md ids.
import { MapVote, VoteScript, FIG } from "./vote.js";
import * as CAP from "./captions.js";

const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
const lerp = (a, b, u) => a + (b - a) * u;
const outCubic = (u) => 1 - Math.pow(1 - clamp(u, 0, 1), 3);
const ui = document.getElementById("ui");
const bgImg = document.getElementById("bg");
const tint = document.getElementById("tint");
// a wider stage (tools/record.mjs MK_W, e.g. 2340 = a 19.5:9 phone): the background covers it, the vote UI stays centred,
// sized by height like the InkShot screens' Scaler
const STAGE_W = window.STAGE_W || 1920;
if (STAGE_W !== 1920) {
  const st = document.getElementById("stage"); st.style.width = STAGE_W + "px";
  bgImg.style.width = tint.style.width = STAGE_W + "px";
  for (const id of ["ui", "cap"]) document.getElementById(id).style.left = (STAGE_W - 1920) / 2 + "px";
}
// the Top 3 world rendered by tools/render_videos.sh (top3_show's three.js mock-up, show demo from t 8.95 at 30 fps)
const SEQ = "file:///private/tmp/claude-501/-Users-liamsantos-Roblox-Splatoon/62acbc56-fd03-45a4-b468-ca429c8b2dc7/scratchpad/seq_top3/";
const SEQ_T0 = 8.95, SEQ_N = 483;

let cur = null;
const DEMOS = {};
function demo(name, dur, def) { DEMOS[name] = { name, dur, ...def }; }

// background: figma (the frame's baseplate) | seq (the Top 3 world, frame by top3 time) | still (a picture); blur px; tint 0..1
async function setBg(kind, arg, blur = 0, tintA = 0) {
  let src = "";
  if (kind === "figma") src = "art/bg_figma.jpg";
  else if (kind === "still") src = arg;
  else if (kind === "seq") { const f = clamp(Math.round((arg - SEQ_T0) * 30), 0, SEQ_N - 1); src = SEQ + `f${String(f).padStart(5, "0")}.jpg`; }
  if (bgImg.getAttribute("src") !== src) { bgImg.src = src; try { await bgImg.decode(); } catch {} }
  bgImg.style.filter = blur > 0.05 ? `blur(${blur.toFixed(2)}px)` : "none";
  bgImg.style.transform = blur > 0.05 ? "scale(1.03)" : "none";
  tint.style.opacity = tintA.toFixed(3);
}

// ------------------------------------------------------------------ 0. FIGMA: the frame as drawn (fidelity check)
demo("figma", 2, {
  setup() {
    ui.innerHTML = "";
    const S = new VoteScript({ options: [{ art: "ctf", title: "Map 1" }, { art: "tdm", title: "Map 2" }, { art: "ffa", title: "Map 3" }], start: 0.75, dur: 1e6, endT: 4 });
    this.mv = new MapVote(ui, { script: S, figmaBadges: true, noIdle: true, noReveal: true });
  },
  async frame(t) {
    await setBg("figma");
    this.mv.update(30);
    Object.assign(this.mv.fill.style, { left: "876px", width: "179px", transform: "none", opacity: 1 });
    this.mv.tick.style.opacity = 0;
  },
});

// ------------------------------------------------------------------ shared bits
// the options the demos vote on (stand-ins; the game fills them from the server's vote options, PLAN §6)
// one card per classic mode (the Figma's "Classic Modes" frame: CTF, TDM, FFA), each on a map that hosts it; the card of the
// mode just played keeps its map and wears REPLAY! (your video). OPTS = a lobby rotation (2 maps); ARCADE = an arcade match
// server (its pool is Tidewater only today, so the vote there picks the mode).
export const OPTS = [
  { art: "ctf", title: "Tidewater Plaza", mode: "CTF", replay: true },
  { art: "tdm", title: "Testing Map", mode: "TDM" },
  { art: "ffa", title: "Tidewater Plaza", mode: "FFA" },
];
export const ARCADE = [
  { art: "ctf", title: "Tidewater Plaza", mode: "CTF", replay: true },
  { art: "tdm", title: "Tidewater Plaza", mode: "TDM" },
  { art: "ffa", title: "Tidewater Plaza", mode: "FFA" },
];
const NAMES = ["Milkyway", "NightCode", "xX_Splat_Xx", "wild_spark", "levi", "Yeti_og", "matt766", "Kelp", "Clawd", "Juno", "Rin", "Pip", "Nova", "Bolt", "Mochi", "Zed"];
function el(tag, cls, parent, html) { const e = document.createElement(tag); if (cls) e.className = cls; if (html !== undefined) e.innerHTML = html; parent.appendChild(e); return e; }
// a mouse pointer that glides between keyframes [{t, x, y, click?}]
class Pointer {
  constructor(parent, keys) {
    this.keys = keys; this.e = el("div", "cursor", parent);
    this.e.innerHTML = `<svg width="34" height="46" viewBox="0 0 34 46"><path d="M3 3 L3 37 L12 29 L18 43 L24 40 L18 27 L30 27 Z" fill="#fff" stroke="#111" stroke-width="3" stroke-linejoin="round"/></svg>`;
    this.ring = el("div", "abs", parent); Object.assign(this.ring.style, { width: "60px", height: "60px", borderRadius: "50%", border: "4px solid #fff", boxSizing: "border-box", opacity: 0 });
  }
  set(t) {
    const k = this.keys; if (!k.length) return;
    let a = k[0], b = k[k.length - 1];
    for (let i = 0; i < k.length - 1; i++) if (t >= k[i].t && t <= k[i + 1].t) { a = k[i]; b = k[i + 1]; break; }
    const u = b.t > a.t ? clamp((t - a.t) / (b.t - a.t), 0, 1) : 1; const e = u * u * (3 - 2 * u);
    const x = t < k[0].t ? k[0].x : t > b.t ? b.x : lerp(a.x, b.x, e), y = t < k[0].t ? k[0].y : t > b.t ? b.y : lerp(a.y, b.y, e);
    const vis = (t >= (this.from ?? -1) && t <= (this.to ?? 1e9)) ? 1 : 0;
    this.e.style.left = x + "px"; this.e.style.top = y + "px"; this.e.style.opacity = vis;
    const c = k.filter((q) => q.click && q.t <= t).pop(); const ct = c ? t - c.t : 9;
    const press = ct < 0.12 ? 0.86 : 1; this.e.style.transform = `scale(${press})`;
    if (ct < 0.4 && vis) { const u2 = ct / 0.4; Object.assign(this.ring.style, { left: c.x - 30 + 4 + "px", top: c.y - 30 + 4 + "px", opacity: (1 - u2).toFixed(3), transform: `scale(${0.4 + u2})` }); } else this.ring.style.opacity = 0;
  }
}
// a small chip that names an input (gamepad / key / touch)
function chip(parent, text, x, y, color = "#35d6ff") { const c = el("div", "pad f", parent, text); Object.assign(c.style, { left: x + "px", top: y + "px", opacity: 0, boxShadow: `inset 0 0 0 2px ${color}` }); return c; }
function showChip(c, t, a, b) { const k = clamp((t - a) / 0.15, 0, 1) * (1 - clamp((t - b) / 0.2, 0, 1)); c.style.opacity = k.toFixed(3); c.style.transform = `translateY(${lerp(8, 0, outCubic((t - a) / 0.25)).toFixed(1)}px)`; }
function note(parent, html, x, y, color = "#ffcf3a", w) { const n = el("div", "note f", parent, html); n.style.setProperty("--c", color); Object.assign(n.style, { left: x + "px", top: y + "px", opacity: 0 }); if (w) n.style.width = w + "px"; return n; }
// screen x of card i's centre, and a point on it
const cardPt = (S, i, fx = 0.5, fy = 0.45) => { const c = S.L.cards[i]; return [c.x + 393 * c.s * fx, c.y + 210 * c.s * fy]; };

// ------------------------------------------------------------------ 1. FLOW: the vote in place, after the Top 3 show
// Top 3 world frames: top3 t = 8.95 + (t − 2.2); its plates dry at 10.4 (t 3.65), the vote opens at 10.65 (t 3.9).
const FLOW_OPEN = 3.9;
function flowScript() {
  const b = (t, who, card) => ({ t, who, card });
  return new VoteScript({
    options: ARCADE, dur: 10, start: 0.75,
    ballots: [b(1.25, "Milkyway", 0), b(1.7, "NightCode", 1), b(2.3, "Kelp", 0), b(3.1, "Juno", 2), b(3.7, "Yeti_og", 1), b(4.5, "levi", 0),
      b(5.4, "matt766", 1), b(6.2, "wild_spark", 2), b(7.6, "Rin", 1), b(8.0, "Kelp", 1), b(8.6, "Juno", -1)],
    presses: [{ t: 2.85, card: 0 }, { t: 6.35, card: 1 }],
    hover: [{ a: 2.2, b: 3.4, card: 0 }, { a: 5.75, b: 7.0, card: 1 }],
    winner: 1, roulette: null, endT: 16,
  });
}
demo("flow", 18.0, {
  title: { cat: "FLOW", title: "Map voting after a match", sub: "On an arcade server the Top 3 dries away, the vote splats on over the blurred podium, everyone picks the next mode and map, the winner pops and the next match loads right here.", dur: 2.2 },
  setup() {
    ui.innerHTML = "";
    this.S = flowScript();
    this.mv = new MapVote(ui, { script: this.S, version: false, tags: true });
    const P = (i, fx, fy) => cardPt(this.S, i, fx, fy);
    this.ptr = new Pointer(ui, [{ t: 0, x: 1300, y: 900 }, { t: 2.0, x: 900, y: 860 }, { t: 2.5, ...xy(P(0, 0.62, 0.5)) }, { t: 2.85, ...xy(P(0, 0.62, 0.5)), click: true },
      { t: 4.8, ...xy(P(0, 0.7, 0.62)) }, { t: 5.9, ...xy(P(1, 0.55, 0.5)) }, { t: 6.35, ...xy(P(1, 0.55, 0.5)), click: true }, { t: 7.4, ...xy(P(1, 0.5, 1.4)) }, { t: 9, x: 980, y: 900 }]);
    this.ptr.from = 0.5; this.ptr.to = 10.4;
    this.next = el("div", "f abs", ui); Object.assign(this.next.style, { left: 0, top: 0, width: "1920px", height: "1080px", background: "#15131f", opacity: 0 });
    const n1 = el("div", "", this.next, "Next match: Team Deathmatch · Tidewater Plaza"); Object.assign(n1.style, { position: "absolute", left: 0, width: "1920px", top: "470px", textAlign: "center", color: "rgba(255,255,255,0.9)", fontSize: "54px" });
    const n2 = el("div", "", this.next, "it loads on this server: no trip to the lobby, bots refill the teams (D1)"); Object.assign(n2.style, { position: "absolute", left: 0, width: "1920px", top: "552px", textAlign: "center", color: "rgba(255,255,255,0.6)", font: "700 28px 'Avenir Next', system-ui" });
  },
  async frame(t) {
    const v = t - FLOW_OPEN;
    const blur = 14 * outCubic(v / 0.4), tn = 0.18 * outCubic(v / 0.4);
    await setBg("seq", 8.95 + Math.max(0, t - 2.2), v > 0 ? blur : 0, v > 0 ? tn : 0);
    this.mv.root.style.display = v > -0.01 ? "block" : "none";
    if (v > -0.01) this.mv.update(v);
    this.ptr.set(v);
    this.next.style.opacity = clamp((v - (this.S.exitAt + 0.35)) / 0.25, 0, 1).toFixed(3);
  },
  captions: [
    { a: 2.3, b: 3.75, id: "F1", cat: "TODAY", w: 720, title: "The Top 3 plates dry away (unchanged)", line: "T 20.10 s · the vote opens at T 20.35 s, the podium stays behind it, blurred (D6)" },
    { a: 3.9, b: 5.6, id: "E1–E5", cat: "MOTION", w: 720, title: "The vote splats on", line: "the world blurs · the panel splats in with goo droplets · VOTING stamps · the cards drop in · the bar opens" },
    { a: 5.6, b: 7.2, id: "V2 · B1–B3", cat: "VOTERS", w: 720, title: "Votes land as voter splats", line: "each voter's headshot in the white splat · you hover, press, your card gets the white frame" },
    { a: 7.2, b: 9.6, id: "V3 · B4", cat: "BUTTONS", w: 720, title: "Splats jostle · you change your vote", line: "your splat flies to the new card (the server keeps your newest ballot)" },
    { a: 9.6, b: 12.2, id: "O1 · I4", cat: "DATA", w: 720, title: "One card per mode · REPLAY! = the mode you just played", line: "the bar fills from the middle over the 10 s vote, a shine sweeps it every second (your video)" },
    { a: 12.2, b: 14.6, id: "I5 · R1", cat: "TIMER", w: 720, title: "The last 3 seconds pulse, then it locks", line: "the full 10 s always runs (your 10-11 fix stays)" },
    { a: 14.6, b: 16.6, id: "R3 · R4 · R5", cat: "REVEAL", w: 720, title: "TDM wins: NEXT!", line: "a lavender goo burst behind it, its voters bounce, the others dim" },
    { a: 16.7, b: 17.9, id: "D1", cat: "FLOW", w: 720, title: "The next match starts on this server", line: "LOBBY / L still take you back to the lobby" },
  ],
});
function xy(p) { return { x: p[0], y: p[1] }; }

// ------------------------------------------------------------------ 2. MOTION: the entrance at 1x, again at 0.4x part by part, then the idle
// v map: 2.4–4.6 → v 0–2.2 (1x) · 4.8–10.3 → v 0–2.2 (0.4x) · 10.5+ → idle (v 6+), zoomed on each card in turn
function zoomTo(mv, k, cx, cy) { mv.root.style.transformOrigin = `${cx}px ${cy}px`; mv.root.style.transform = `scale(${k.toFixed(4)})`; }
demo("motion", 18.5, {
  title: { cat: "MOTION", title: "The entrance and the idle, part by part", sub: "On the frame's own background: once at full speed, again at 0.4x with each part named, then the cards' idle life up close.", dur: 2.2 },
  setup() {
    ui.innerHTML = "";
    this.S = new VoteScript({ options: OPTS, dur: 60, start: 0.75, endT: 30, ballots: [] });
    this.mv = new MapVote(ui, { script: this.S, tags: true });
    this.speed = el("div", "pad f", ui, "0.4x"); Object.assign(this.speed.style, { left: "1760px", top: "92px", opacity: 0 });
  },
  async frame(t) {
    await setBg("figma");
    let v, slow = false;
    if (t < 4.7) v = t - 2.4; else if (t < 10.4) { v = (t - 4.8) * 0.4; slow = true; } else v = 6 + (t - 10.5);
    this.mv.update(Math.max(v, -0.01));
    this.speed.style.opacity = slow ? 1 : 0;
    // the idle close-ups: card 1, then 2, then 3, then the title stars
    if (t >= 10.5) {
      const seg = [[10.5, 0, 455 + 105, 1.9], [12.4, 1, 455 + 105, 1.9], [14.3, 2, 455 + 105, 1.9], [16.2, -1, 405, 2.4]];
      let cur = seg[0]; for (const s of seg) if (t >= s[0]) cur = s;
      const cx = cur[1] >= 0 ? FIG.cards[cur[1]].x + 196.5 : 960;
      const into = clamp((t - cur[0]) / 0.5, 0, 1), k = lerp(cur === seg[0] ? 1 : cur[3], cur[3], outCubic(into));
      zoomTo(this.mv, cur === seg[0] ? lerp(1, cur[3], outCubic(into)) : cur[3], cx, cur[2]);
    } else zoomTo(this.mv, 1, 960, 540);
  },
  captions: [
    { a: 2.4, b: 4.6, id: "E1–E5", cat: "MOTION", title: "The whole entrance, 1x (≈1.2 s)", line: "panel → title → three cards → bar, overlapped so it reads as one splash", bottom: true },
    { a: 4.8, b: 5.9, id: "E2", cat: "MOTION", title: "The panel splats on like goo", line: "0.55 → 1.05 → 1 with a jelly squash · 10 lavender goo droplets fly off its edges", bottom: true },
    { a: 5.9, b: 7.0, id: "E3", cat: "MOTION", title: "VOTING stamps · the stars spin in · the lines draw out", line: "Stamp 1.6 → 0.96 → 1 · stars −150° → 0 with an overshoot · lines grow outward from the title", bottom: true },
    { a: 7.0, b: 8.6, id: "E4 · E4a", cat: "MOTION", title: "The cards drop in left → right, then their art comes alive", line: "0.12 s apart, a jelly settle · splats bloom · flags pop up · the blocky players hop in", bottom: true },
    { a: 8.6, b: 10.3, id: "E4b · E5", cat: "MOTION", title: "Map names stamp on · the bar opens from the middle", line: "the timer fill starts as a dot in the middle when the vote clock starts", bottom: true },
    { a: 10.5, b: 12.3, id: "I1", cat: "MOTION", title: "Idle: flags flutter, splats wobble, rays turn", line: "each layer of the card is its own picture in Roblox, moved every frame (cheap)", bottom: true },
    { a: 12.4, b: 14.2, id: "I1 · I2", cat: "MOTION", title: "The blocky players bob · a gloss glint every 4.5 s", line: "players hop 4 px in turn; the glint crosses each card in turn", bottom: true },
    { a: 14.3, b: 16.1, id: "I1", cat: "MOTION", title: "Free For All: the four splats breathe", line: "±2.5 % at different phases; clouds drift; nothing moves fast enough to distract", bottom: true },
    { a: 16.2, b: 18.4, id: "I3", cat: "MOTION", title: "The stars twinkle every 3 s", line: "a little punch and turn with a sparkle" },
  ],
});

// ------------------------------------------------------------------ 3. BUTTONS: mouse, gamepad, touch, keys, after the lock
demo("buttons", 25.0, {
  title: { cat: "BUTTONS", title: "Every button works", sub: "The three cards are the buttons: hover, press, vote, change your vote — with a mouse, a gamepad, a tap or the 1 / 2 / 3 keys.", dur: 2.2 },
  setup() {
    ui.innerHTML = "";
    const o = 2.2; // v = t − o
    this.o = o;
    this.S = new VoteScript({ options: OPTS, dur: 21.5, start: 0.75, endT: 30, me: "me",
      presses: [{ t: 4.3, card: 1 }, { t: 6.6, card: 2 }, { t: 10.2, card: 2 }, { t: 11.5, card: 0 }, { t: 15.1, card: 1 }, { t: 17.3, card: 2 }, { t: 23.0, card: 0 }],
      hover: [{ a: 2.2, b: 3.0, card: 0 }, { a: 3.0, b: 4.8, card: 1 }, { a: 5.6, b: 7.4, card: 2 },
        { a: 8.8, b: 9.6, card: 1 }, { a: 9.6, b: 10.6, card: 2 }, { a: 10.6, b: 11.0, card: 1 }, { a: 11.0, b: 12.2, card: 0 }],
      ballots: [{ t: 1.4, who: "Milkyway", card: 0 }, { t: 2.0, who: "Kelp", card: 1 }, { t: 5.2, who: "Juno", card: 2 }],
      winner: 2, endT: 30 });
    this.mv = new MapVote(ui, { script: this.S, tags: true });
    const P = (i, fx, fy) => xy(cardPt(this.S, i, fx, fy));
    this.ptr = new Pointer(ui, [{ t: 1.6, x: 600, y: 800 }, { t: 2.2, ...P(0, 0.5, 0.5) }, { t: 3.0, ...P(1, 0.4, 0.5) }, { t: 4.3, ...P(1, 0.45, 0.52), click: true },
      { t: 5.6, ...P(2, 0.45, 0.5) }, { t: 6.6, ...P(2, 0.5, 0.5), click: true }, { t: 7.6, ...P(2, 0.55, 1.5) }]);
    this.ptr.from = 1.4; this.ptr.to = 8.0;
    this.chips = {
      pad: chip(ui, "🎮  Gamepad: selection starts on the middle card · D-pad ← → · A = vote", 560, 780),
      tap: chip(ui, "👆  Touch: tap a card to vote (no hover)", 700, 780, "#b6f23a"),
      key: chip(ui, "⌨  Keys 1 / 2 / 3 vote straight away", 720, 780, "#ffcf3a"),
      lock: chip(ui, "🔒  After the lock the cards ignore presses", 690, 780, "#ff6fd1"),
    };
    this.tapRing = el("div", "abs", ui); Object.assign(this.tapRing.style, { width: "90px", height: "90px", borderRadius: "50%", background: "rgba(255,255,255,0.35)", border: "4px solid #fff", boxSizing: "border-box", opacity: 0 });
    this.keys = ["1", "2", "3"].map((k, i) => { const c = el("div", "pad f", ui, k); Object.assign(c.style, { left: FIG.cards[i].x + 176 + "px", top: "720px", fontSize: "34px", padding: "6px 18px", opacity: 0 }); return c; });
  },
  async frame(t) {
    await setBg("figma");
    const v = t - this.o;
    // gamepad focus (8.8–12.2 shown as the hover look, PLAN B6), then touch (14.4–15.6), keys (16.4–18), the lock (22.9+)
    const focus = v >= 8.8 && v < 12.4 ? this.S.hover.filter((h) => v >= h.a && v < h.b).map((h) => h.card)[0] : undefined;
    this.mv.update(Math.max(v, -0.01), { focus });
    this.ptr.set(v);
    showChip(this.chips.pad, v, 8.4, 12.6); showChip(this.chips.tap, v, 13.4, 15.9); showChip(this.chips.key, v, 16.1, 19.3); showChip(this.chips.lock, v, 22.4, 24.6);
    const tt = v - 15.1; if (tt > -0.25 && tt < 0.45) { const c = cardPt(this.S, 1, 0.5, 0.5); const u = clamp((tt + 0.25) / 0.7, 0, 1); Object.assign(this.tapRing.style, { left: c[0] - 45 + "px", top: c[1] - 45 + "px", opacity: (tt < 0 ? 0.9 : 0.9 * (1 - tt / 0.45)).toFixed(3), transform: `scale(${tt < 0 ? 0.7 : 0.7 + tt})` }); } else this.tapRing.style.opacity = 0;
    this.keys.forEach((k, i) => { const on = v > 16.4 && v < 19.3; const hit = i === 2 && v > 17.3 && v < 17.55; k.style.opacity = on ? 1 : 0; k.style.transform = `scale(${hit ? 0.88 : 1})`; k.style.background = hit ? "#ffcf3a" : "rgba(12,14,30,0.82)"; k.style.color = hit ? "#16182a" : "#fff"; });
  },
  captions: [
    { a: 2.4, b: 5.0, id: "B1 · B2", cat: "BUTTONS", title: "Hover lifts the card · press squashes it", line: "×1.035 + 4 px up + a white inner frame; a press 0.93 → 1.06 → 1" },
    { a: 5.0, b: 7.0, id: "B3", cat: "BUTTONS", title: "Your vote: the white frame + your splat", line: "your headshot lands bigger, with a lavender ring, and the card keeps a breathing glow" },
    { a: 7.0, b: 9.6, id: "B4", cat: "BUTTONS", title: "Change your mind any time", line: "press another card: your splat flies over (the server keeps one ballot each)" },
    { a: 10.4, b: 14.4, id: "B6", cat: "BUTTONS", title: "Gamepad", line: "starts on the middle card (or your vote) · D-pad / stick ← → · A votes · the select look = the hover look" },
    { a: 15.0, b: 17.2, id: "B8", cat: "BUTTONS", title: "Touch", line: "a tap votes; touch targets stay ≥ 44 pt on a phone" },
    { a: 17.6, b: 21.5, id: "B7", cat: "BUTTONS", title: "Keys 1 / 2 / 3 (D11)", line: "only while the vote is open; nothing else uses them during Results" },
    { a: 23.6, b: 24.9, id: "B5", cat: "BUTTONS", title: "Locked", line: "at 0 the server stops taking ballots; the cards stop reacting" },
  ],
});

// ------------------------------------------------------------------ 4. VOTERS: arrivals, jostling, you, a change, a leaver, a crowd
demo("voters", 19.0, {
  title: { cat: "VOTERS", title: "Who voted where", sub: "Every ballot is a white ink splat holding that player's headshot, on the card they picked — like the avatars in your video.", dur: 2.2 },
  setup() {
    ui.innerHTML = "";
    this.o = 2.2;
    const b = (t, who, card) => ({ t, who, card });
    const crowd = []; for (let i = 0; i < 14; i++) crowd.push(b(11.2 + i * 0.16, "C" + i, 2));
    this.S = new VoteScript({ options: OPTS, dur: 30, start: 0.75, endT: 30, me: "me",
      ballots: [b(0.9, "Milkyway", 0), b(1.6, "NightCode", 0), b(2.1, "Kelp", 1), b(2.7, "Juno", 0), b(3.3, "Yeti_og", 1),
        b(6.9, "NightCode", 1), b(8.4, "Kelp", -1), ...crowd],
      presses: [{ t: 4.6, card: 0 }], winner: 2 });
    this.mv = new MapVote(ui, { script: this.S, tags: true });
    this.notes = { you: note(ui, "you: bigger, lavender ring", 0, 0, "#b994ff"), fly: note(ui, "NightCode changed: the splat flies", 0, 0, "#ff9f1c"), left: note(ui, "Kelp left the server: dries away", 0, 0, "#8f97ad"), crowd: note(ui, "6+ voters: splats shrink · 12+ : a +N splat", 0, 0, "#ff6fd1") };
  },
  async frame(t) {
    await setBg("figma");
    const v = t - this.o;
    this.mv.update(Math.max(v, -0.01));
    // zoom: cards 1–2 for the first part, then the crowd on card 3
    const k1 = v < 10.4 ? lerp(1, 1.55, outCubic((v - 0.4) / 0.6)) : lerp(1.55, 1.7, outCubic((v - 10.4) / 0.6));
    const cx = v < 10.4 ? 760 : lerp(760, FIG.cards[2].x + 196.5, outCubic((v - 10.4) / 0.6));
    this.mv.root.style.transformOrigin = `${cx}px 560px`; this.mv.root.style.transform = `scale(${k1.toFixed(4)})`;
    const place = (n, x, y, a, b) => { Object.assign(n.style, { left: x + "px", top: y + "px" }); const k = clamp((v - a) / 0.2, 0, 1) * (1 - clamp((v - b) / 0.2, 0, 1)); n.style.opacity = k.toFixed(3); };
    place(this.notes.you, 300, 830, 4.9, 6.6); place(this.notes.fly, 780, 830, 6.9, 8.3); place(this.notes.left, 800, 830, 8.4, 10.2); place(this.notes.crowd, 1120, 830, 12.6, 16.6);
  },
  captions: [
    { a: 2.6, b: 4.9, id: "V1 · V2", cat: "VOTERS", title: "A ballot splats on", line: "the Figma's white splat lands (0.2 → 1.12 → 1, a turn) with 5 droplets; the headshot pops in a beat later", bottom: true },
    { a: 4.9, b: 6.9, id: "V3 · V6", cat: "VOTERS", title: "They jostle like the avatars in your video", line: "soft circles that push apart and wander slowly inside the card's top two thirds (the name stays readable)", bottom: true },
    { a: 6.9, b: 10.4, id: "V4", cat: "VOTERS", title: "Changed votes fly, leavers dry away", line: "the newest ballot counts; a player who leaves loses their ballot (today's rule)", bottom: true },
    { a: 10.6, b: 18.8, id: "V5", cat: "VOTERS", title: "A crowd on one card", line: "≤5 full size · 6–8 at 86 % · 9–12 at 74 % · more → a \"+N\" splat (D8)", bottom: true },
  ],
});

// ------------------------------------------------------------------ 5. ENDING: last seconds, lock, three ways to end
function endScript(kind) {
  const b = (t, who, card) => ({ t, who, card });
  if (kind === "clear") return new VoteScript({ options: OPTS, dur: 6, start: 0.75, endT: 14, ballots: [b(0.9, "Milkyway", 1), b(1.2, "Kelp", 1), b(1.6, "Juno", 0), b(2.0, "levi", 1), b(2.6, "Rin", 2)], presses: [{ t: 3.1, card: 1 }], winner: 1 });
  if (kind === "tie") return new VoteScript({ options: OPTS, dur: 6, start: 0.75, endT: 14, ballots: [b(0.9, "Milkyway", 0), b(1.3, "Kelp", 2), b(1.8, "Juno", 0), b(2.4, "levi", 2)], presses: [], roulette: [0, 2], winner: 2 });
  return new VoteScript({ options: OPTS, dur: 6, start: 0.75, endT: 14, ballots: [], presses: [], roulette: [0, 1, 2], winner: 0 });
}
demo("ending", 29.4, {
  title: { cat: "REVEAL", title: "How a vote ends", sub: "The last three seconds pulse, the full time always runs, then the winner pops. A tie or an empty vote spins a short roulette that lands on the server's pick.", dur: 2.2 },
  setup() {
    ui.innerHTML = "";
    this.parts = [{ t0: 2.2, S: endScript("clear") }, { t0: 11.4, S: endScript("tie") }, { t0: 20.4, S: endScript("none") }];
    this.mvs = this.parts.map((p) => { const m = new MapVote(ui, { script: p.S, tags: true }); m.root.style.display = "none"; return m; });
    this.tag = chip(ui, "", 860, 160, "#ff6fd1");
  },
  async frame(t) {
    await setBg("figma");
    let idx = 0; for (let i = 0; i < this.parts.length; i++) if (t >= this.parts[i].t0) idx = i;
    this.mvs.forEach((m, i) => (m.root.style.display = i === idx ? "block" : "none"));
    const p = this.parts[idx]; const v = t - p.t0;
    // fast-forward the opening seconds of each part so the video spends its time on the ending
    this.mvs[idx].update(v);
    const labels = ["A clear winner", "A tie → the roulette", "Nobody voted → the roulette over all three"];
    this.tag.innerHTML = labels[idx]; showChip(this.tag, t, p.t0 + 0.2, (this.parts[idx + 1]?.t0 ?? 99) - 0.3);
  },
  captions: [
    { a: 5.2, b: 7.6, id: "I5", cat: "TIMER", title: "The last 3 seconds pulse", line: "each tick swells the fill ×1.3 with a white flash (and a rising tick sound)", bottom: true },
    { a: 7.6, b: 9.0, id: "R1", cat: "TIMER", title: "0: the bar pops and locks", line: "a white flash, a ×1.45 pop and goo droplets; ballots close on the server", bottom: true },
    { a: 9.0, b: 11.2, id: "R3 · R4 · R5", cat: "REVEAL", title: "NEXT! The winner jumps forward", line: "×1.1 and up 8 px, a lavender goo burst behind it, its voters bounce; the others dim and shrink", bottom: true },
    { a: 18.1, b: 20.2, id: "R2", cat: "REVEAL", title: "A tie spins between the tied cards", line: "a white frame hops faster → slower for 1.15 s and stops on the server's pick (the server picks first)", bottom: true },
    { a: 27.1, b: 29.3, id: "R2", cat: "REVEAL", title: "No votes: the roulette runs over all three", line: "the server's random pick, shown the same way", bottom: true },
  ],
});

// ------------------------------------------------------------------ 6. CASES: 2 / 4 options, phone, tablet, low quality, the lobby
const CASES = [
  { id: "two", t0: 2.2, len: 3.4, label: "2 options (today's rotation: 2 maps)", opts: [OPTS[0], OPTS[1]] },
  { id: "four", t0: 5.6, len: 3.4, label: "4 options: the cards shrink to 80 %", opts: [OPTS[0], OPTS[1], OPTS[2], { art: "tdm", title: "Starter Arena", mode: "TDM" }] },
  { id: "phone", t0: 9.0, len: 3.4, label: "Phone 19.5:9 (844 × 390 pt): sized by height, cards stay ≥ 44 pt tall", opts: OPTS, vp: [0.0, 0.0, 1920, 886] },
  { id: "tablet", t0: 12.4, len: 3.4, label: "Tablet 4:3: the panel still fits (1252 of 1440 px)", opts: OPTS, vp: [240, 0, 1440, 1080] },
  { id: "lowq", t0: 15.8, len: 3.4, label: "Low graphics: no blur, no idle art, no droplets", opts: OPTS, lowQ: true },
  { id: "lobby", t0: 19.2, len: 4.6, label: "Lobby players keep browsing (D4): Gamemodes reads \"Vote\" with the seconds and opens it; Esc / B / tap outside closes it", opts: OPTS, lobby: true },
  { id: "duel", t0: 23.8, len: 3.0, label: "Duels: no vote, RETURNING TO LOBBY as today (D1)", opts: OPTS, duel: true },
];
demo("cases", 26.8, {
  title: { cat: "CASES", title: "Other cases", sub: "Fewer or more options, phones and tablets, low graphics, and opening the vote from the lobby.", dur: 2.2 },
  setup() {
    ui.innerHTML = "";
    this.items = CASES.map((c) => {
      const b = (t, who, card) => ({ t, who, card });
      const S = new VoteScript({ options: c.opts, dur: 30, start: 0.75, endT: 12, ballots: [b(0.8, "Milkyway", 0), b(1.1, "Kelp", 1), b(1.5, "Juno", 0)], presses: [{ t: 1.9, card: c.opts.length > 2 ? 2 : 1 }], winner: 0 });
      const wrap = el("div", "abs", ui); Object.assign(wrap.style, { left: 0, top: 0, width: "1920px", height: "1080px", display: "none", overflow: "hidden" });
      const mv = new MapVote(wrap, { script: S, lowQ: c.lowQ, noIdle: c.lowQ, tags: true });
      return { c, S, mv, wrap };
    });
    this.tag = chip(ui, "", 40, 980, "#cfd6e6");
    this.ret = el("div", "f abs", ui); Object.assign(this.ret.style, { left: 0, top: 0, width: "1920px", height: "1080px", background: "#a2f00c", display: "none" });
    const rt = el("div", "", this.ret, "RETURNING TO LOBBY"); Object.assign(rt.style, { position: "absolute", left: 0, width: "1920px", top: "490px", textAlign: "center", fontSize: "80px", color: "#fff", WebkitTextStroke: "10px #0a0a12", paintOrder: "stroke fill" });
    this.frameBox = el("div", "abs", ui); Object.assign(this.frameBox.style, { boxSizing: "border-box", border: "4px dashed rgba(255,255,255,0.8)", borderRadius: "18px", display: "none" });
    // the live LobbyHUDNew capture with its Gamemodes title patched to "Vote" + a seconds badge (mock-up patch, LobbyHUDNew D1)
    this.voteBtn = el("div", "f abs", ui); Object.assign(this.voteBtn.style, { left: "1026px", top: "1010px", width: "190px", height: "38px", borderRadius: "10px", background: "linear-gradient(180deg,#1d2036 0%,#0d1532 100%)", textAlign: "center", fontSize: "32px", lineHeight: "36px", color: "#fff", WebkitTextStroke: "6px #0a0a12", paintOrder: "stroke fill", display: "none", transformOrigin: "50% 50%" });
    this.voteBtn.textContent = "Vote";
    this.voteBadge = el("div", "f abs", ui); Object.assign(this.voteBadge.style, { left: "1158px", top: "926px", width: "40px", height: "40px", borderRadius: "50%", background: "#e8202a", border: "3px solid #fff", color: "#fff", fontSize: "22px", lineHeight: "36px", textAlign: "center", display: "none" });
  },
  async frame(t) {
    let it = this.items[0]; for (const x of this.items) if (t >= x.c.t0) it = x;
    const c = it.c; const v = t - c.t0;
    this.ret.style.display = c.duel ? "block" : "none";
    this.voteBtn.style.display = this.voteBadge.style.display = c.lobby ? "block" : "none";
    if (c.duel) { await setBg("still", "art/today_top3_end.jpg", 0, 0); this.ret.style.opacity = clamp((v - 1.0) / 0.25, 0, 1).toFixed(3); it.wrap.style.display = "none"; this.tag.innerHTML = c.label; this.tag.style.top = "100px"; showChip(this.tag, t, c.t0 + 0.1, c.t0 + c.len - 0.15); return; }
    if (c.lobby) { const on = v > 0.9 ? outCubic((v - 0.9) / 0.4) * (1 - clamp((v - 3.9) / 0.3, 0, 1)) : 0; await setBg("still", "art/lobby_rest.jpg", 8 * on, 0.12 * on); }
    else if (c.lowQ) await setBg("figma", null, 0, 0);
    else await setBg("figma", null, 0, 0);
    this.items.forEach((x) => (x.wrap.style.display = x === it ? "block" : "none"));
    // the lobby: the Gamemodes button reads Vote with the seconds, it is pressed at 0.6, the vote opens; tap outside closes at 3.9
    const lobbyOpen = c.lobby ? (v >= 0.9 && v < 3.9) : true;
    it.wrap.style.display = lobbyOpen ? "block" : "none";
    const vv = c.lobby ? v - 0.9 : v + 0.2;
    if (c.lobby && v >= 3.9) { const d = clamp((v - 3.9) / 0.3, 0, 1); it.wrap.style.display = d < 1 ? "block" : "none"; it.wrap.style.opacity = (1 - d).toFixed(3); } else it.wrap.style.opacity = 1;
    it.mv.update(Math.max(vv, -0.01));
    this.voteBtn.style.display = this.voteBadge.style.display = c.lobby ? "block" : "none";
    if (c.lobby) { const secs = Math.max(1, Math.ceil(9.6 - v)); this.voteBadge.textContent = String(secs); const pr = v > 0.55 && v < 0.8 ? 0.9 : 1; this.voteBtn.style.transform = this.voteBadge.style.transform = `scale(${pr})`; }
    // viewport framing for phone / tablet: the panel scaled into a dashed device frame
    if (c.vp) {
      const [x, y, w, h] = c.vp; const k = h / 1080; const ox = x + (w - 1920 * k) / 2;
      Object.assign(this.frameBox.style, { display: "block", left: (960 - (c.id === "phone" ? 1920 : 1440) / 2 * (c.id === "phone" ? 1 : 1)) + "px" });
      if (c.id === "phone") { const pw = 1920, ph = 886; Object.assign(this.frameBox.style, { left: "0px", top: (540 - ph / 2) + "px", width: pw + "px", height: ph + "px" }); it.mv.root.style.transformOrigin = "960px 540px"; it.mv.root.style.transform = `scale(${(ph / 1080).toFixed(4)})`; }
      else { Object.assign(this.frameBox.style, { left: "240px", top: "0px", width: "1440px", height: "1080px" }); it.mv.root.style.transform = "none"; }
    } else this.frameBox.style.display = "none";
    this.tag.innerHTML = c.label; this.tag.style.top = c.lobby ? "100px" : "980px"; showChip(this.tag, t, c.t0 + 0.1, c.t0 + c.len - 0.15);
  },
  captions: [],
});

// ------------------------------------------------------------------ 7. COMPARE: today's vote screen next to the new one
demo("compare", 10.0, {
  title: { cat: "TODAY", title: "Today → new", sub: "Left: the vote screen live today (Group 333, 10-21 playtest capture). Right: the Figma MapVoting with the plan's motion.", dur: 2.2 },
  setup() {
    ui.innerHTML = "";
    const L = el("div", "abs", ui); Object.assign(L.style, { left: "0px", top: "0px", width: "960px", height: "1080px", overflow: "hidden", background: "#111" });
    const li = el("img", "", L); li.src = "art/today_vote.jpg"; Object.assign(li.style, { position: "absolute", left: "-480px", top: "120px", width: "1920px", height: "945px", transform: "scale(0.72)", transformOrigin: "960px 420px" });
    const R = (this.R = el("div", "abs", ui)); Object.assign(R.style, { left: "960px", top: "0px", width: "960px", height: "1080px", overflow: "hidden" });
    const ri = el("img", "", R); ri.src = "art/bg_figma.jpg"; Object.assign(ri.style, { position: "absolute", left: "-480px", top: "0px", width: "1920px", height: "1080px", transform: "scale(0.72)", transformOrigin: "960px 545px" });
    const inner = el("div", "abs", R); Object.assign(inner.style, { left: "-480px", top: "0px", width: "1920px", height: "1080px", transform: "scale(0.72)", transformOrigin: "960px 545px" });
    const b = (t, who, card) => ({ t, who, card });
    this.S = new VoteScript({ options: OPTS, dur: 7, start: 0.75, endT: 12, ballots: [b(0.9, "Milkyway", 0), b(1.3, "Kelp", 1), b(1.8, "Juno", 0), b(2.4, "levi", 2)], presses: [{ t: 2.9, card: 0 }], winner: 0 });
    this.mv = new MapVote(inner, { script: this.S, tags: true });
    const lab = (txt, x) => { const d = el("div", "pad f", ui, txt); Object.assign(d.style, { left: x + "px", top: "40px" }); return d; };
    lab("TODAY · Map Voting (Group 333)", 40); lab("NEW · Figma MapVoting + motion", 1000);
    const div = el("div", "abs", ui); Object.assign(div.style, { left: "957px", top: 0, width: "6px", height: "1080px", background: "#0b0816" });
  },
  async frame(t) { await setBg("figma"); this.mv.update(Math.max(t - 2.4, -0.01)); },
  captions: [],
});

// ------------------------------------------------------------------ 8. FINAL: every ★ pick, no captions (PLAN §20)
// Shot 1 (0–18.6 s): an arcade server after a CTF match: Top 3 → the vote → TDM wins → the next match loads here.
// Shot 2 (18.6–25 s): the lobby: Gamemodes reads "Vote", a press opens it, the player votes FFA, a tap outside closes it.
const F_OPEN = 1.7, F_CUT = 18.6;
function lobbyScript() {
  const b = (t, who, card) => ({ t, who, card });
  return new VoteScript({ options: OPTS, dur: 10, start: -2.9, endT: 12,
    ballots: [b(-2.2, "Milkyway", 1), b(-1.4, "Kelp", 0), b(-0.6, "Juno", 2), b(0.9, "Rin", 1), b(2.4, "levi", 2)],
    presses: [{ t: 1.7, card: 2 }], hover: [{ a: 1.25, b: 2.2, card: 2 }], winner: 2 });
}
demo("final", 25.0, {
  badge: "FINAL LOOK",
  setup() {
    ui.innerHTML = "";
    // shot 1
    this.w1 = el("div", "abs", ui); Object.assign(this.w1.style, { left: 0, top: 0, width: "1920px", height: "1080px" });
    this.S1 = flowScript();
    this.mv1 = new MapVote(this.w1, { script: this.S1, version: false, tags: true });
    const P = (i, fx, fy) => xy(cardPt(this.S1, i, fx, fy));
    this.p1 = new Pointer(this.w1, [{ t: 0, x: 1300, y: 900 }, { t: 2.0, x: 900, y: 860 }, { t: 2.5, ...P(0, 0.62, 0.5) }, { t: 2.85, ...P(0, 0.62, 0.5), click: true },
      { t: 4.8, ...P(0, 0.7, 0.62) }, { t: 5.9, ...P(1, 0.55, 0.5) }, { t: 6.35, ...P(1, 0.55, 0.5), click: true }, { t: 7.4, ...P(1, 0.5, 1.4) }, { t: 9, x: 980, y: 900 }]);
    this.p1.from = 0.5; this.p1.to = 10.4;
    // the next match loading (the loading itself is unchanged; this card stands in for it)
    this.next = el("div", "f abs", this.w1); Object.assign(this.next.style, { left: 0, top: 0, width: "1920px", height: "1080px", opacity: 0,
      background: "radial-gradient(ellipse at 50% 46%, #2b2056 0%, #120f24 58%, #0b0816 100%)" });
    const line = (txt, top, size, extra = {}) => { const d = el("div", "", this.next, txt); Object.assign(d.style, { position: "absolute", left: 0, width: "1920px", top: top + "px", textAlign: "center", fontSize: size + "px", color: "#fff", WebkitTextStroke: (size / 9).toFixed(1) + "px #0a0a14", paintOrder: "stroke fill", ...extra }); return d; };
    this.nEyebrow = line("NEXT MATCH", 360, 34, { color: "#d9c6ff", WebkitTextStroke: "0", letterSpacing: "3px" });
    this.nMode = line("TEAM DEATHMATCH", 420, 104);
    this.nMap = line("Tidewater Plaza", 548, 50, { color: "#eadcff" });
    this.nNote = line("loads on this server · bots refill the teams", 640, 26, { color: "rgba(255,255,255,0.55)", WebkitTextStroke: "0", font: "700 26px 'Avenir Next', system-ui" });
    this.nBar = el("div", "", this.next); Object.assign(this.nBar.style, { position: "absolute", left: "760px", top: "712px", width: "400px", height: "12px", borderRadius: "6px", background: "rgba(39,39,39,0.6)", overflow: "hidden" });
    this.nFill = el("div", "", this.nBar); Object.assign(this.nFill.style, { position: "absolute", left: 0, top: 0, height: "12px", width: "0px", borderRadius: "6px", background: "linear-gradient(90deg,#eadcff,#b994ff,#eadcff)" });
    // shot 2
    this.w2 = el("div", "abs", ui); Object.assign(this.w2.style, { left: 0, top: 0, width: "1920px", height: "1080px", display: "none" });
    this.S2 = lobbyScript();
    this.mvWrap = el("div", "abs", this.w2); Object.assign(this.mvWrap.style, { left: 0, top: 0, width: "1920px", height: "1080px", transformOrigin: "960px 560px" });
    this.mv2 = new MapVote(this.mvWrap, { script: this.S2, tags: true, version: false });
    this.voteBtn = el("div", "f abs", this.w2); Object.assign(this.voteBtn.style, { left: "1026px", top: "1010px", width: "190px", height: "38px", borderRadius: "10px", background: "linear-gradient(180deg,#1d2036 0%,#0d1532 100%)", textAlign: "center", fontSize: "32px", lineHeight: "36px", color: "#fff", WebkitTextStroke: "6px #0a0a12", paintOrder: "stroke fill", transformOrigin: "50% 50%" });
    this.voteBtn.textContent = "Vote";
    this.voteBadge = el("div", "f abs", this.w2); Object.assign(this.voteBadge.style, { left: "1158px", top: "926px", width: "40px", height: "40px", borderRadius: "50%", background: "#e8202a", border: "3px solid #fff", color: "#fff", fontSize: "22px", lineHeight: "36px", textAlign: "center" });
    const Q = (i, fx, fy) => xy(cardPt(this.S2, i, fx, fy));
    this.p2 = new Pointer(this.w2, [{ t: 0, x: 1400, y: 760 }, { t: 0.65, x: 1120, y: 990 }, { t: 0.8, x: 1120, y: 990, click: true }, { t: 2.0, ...Q(2, 0.5, 0.5) }, { t: 2.6, ...Q(2, 0.5, 0.5), click: true },
      { t: 3.6, x: 1500, y: 860 }, { t: 4.3, x: 1500, y: 860, click: true }, { t: 6.4, x: 1560, y: 800 }]);
    this.black = el("div", "abs", ui); Object.assign(this.black.style, { left: 0, top: 0, width: "1920px", height: "1080px", background: "#000", opacity: 0 });
  },
  async frame(t) {
    if (t < F_CUT) {
      this.w1.style.display = "block"; this.w2.style.display = "none";
      const v = t - F_OPEN;
      const k = outCubic(v / 0.4);
      const lift = clamp((v - (this.S1.exitAt + 0.05)) / 0.3, 0, 1);
      await setBg("seq", 8.95 + t, v > 0 ? 14 * k * (1 - lift) : 0, v > 0 ? 0.18 * k * (1 - lift) : 0);
      this.mv1.root.style.display = v > -0.01 ? "block" : "none";
      if (v > -0.01) this.mv1.update(v);
      this.p1.set(v);
      const nt = v - (this.S1.exitAt + 0.35);
      this.next.style.opacity = clamp(nt / 0.25, 0, 1).toFixed(3);
      const pop = (e, d) => { const u = clamp((nt - d) / 0.3, 0, 1); e.style.opacity = u.toFixed(3); e.style.transform = `translateY(${((1 - outCubic(u)) * 18).toFixed(1)}px)`; };
      pop(this.nEyebrow, 0.1); pop(this.nMode, 0.2); pop(this.nMap, 0.32); pop(this.nNote, 0.45);
      this.nFill.style.width = (400 * clamp((nt - 0.5) / 2.6, 0, 1)).toFixed(1) + "px";
      this.black.style.opacity = clamp((t - (F_CUT - 0.3)) / 0.3, 0, 1).toFixed(3);
    } else {
      const s = t - F_CUT;
      this.w1.style.display = "none"; this.w2.style.display = "block";
      // the lobby: the vote opens at s 0.9 (v = s − 0.9) and a tap outside closes it at s 4.3
      const open = s >= 0.9, closeT = s - 4.3;
      const on = open ? outCubic((s - 0.9) / 0.4) * (1 - clamp(closeT / 0.3, 0, 1)) : 0;
      await setBg("still", "art/lobby_rest.jpg", 8 * on, 0.12 * on);
      this.mvWrap.style.display = open && closeT < 0.3 ? "block" : "none";
      if (open) this.mv2.update(s - 0.9);
      const c = clamp(closeT / 0.25, 0, 1); this.mvWrap.style.opacity = (1 - c).toFixed(3); this.mvWrap.style.transform = `scale(${(1 - 0.1 * c).toFixed(3)})`;
      this.p2.set(s);
      const secs = Math.max(1, Math.ceil(this.S2.lockAt - (s - 0.9))); this.voteBadge.textContent = String(secs);
      const pr = s > 0.78 && s < 0.95 ? 0.9 : 1; this.voteBtn.style.transform = this.voteBadge.style.transform = `scale(${pr})`;
      this.black.style.opacity = (1 - clamp(s / 0.3, 0, 1)).toFixed(3);
    }
  },
  captions: [],
});

// ------------------------------------------------------------------ driver
window.__mk = {
  demo(name, captions = true) {
    if (cur && cur.leave) cur.leave();
    cur = DEMOS[name]; if (!cur) throw new Error("no demo " + name);
    ui.innerHTML = ""; tint.style.opacity = 0;
    CAP.reset(captions ? cur.captions : [], captions ? cur.title : null, captions ? cur.badge : false);
    cur.setup && cur.setup.call(cur);
    return cur.dur;
  },
  async run(t) { if (!cur) return; await cur.frame.call(cur, t); CAP.draw(t); },
  durations: {},
};
for (const k of Object.keys(DEMOS)) window.__mk.durations[k] = DEMOS[k].dur;
document.fonts.load('48px "FredokaLocal"').then(() => { window.isReady = true; });
