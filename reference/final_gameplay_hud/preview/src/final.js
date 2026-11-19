// FinalGameplayHUD motion preview: Splatoon UI > InkShot > FinalGameplayHUD (1059:1884, + the page-level Points splats
// 1189:497 / 1189:519) drawn at the frame's values, with the motion reference/final_gameplay_hud/PLAN.md proposes.
// Parts the plan keeps from the live HUD (the weapon cards, the ability row, the key hints, the HP bar, the crosshair and
// ink arc) are drawn with their live look for context; the abilities get the plan's new motion (A1-A9).
// The scene clock is stepped by hand (window.__gp.run(t)), so every recorded frame is exact.
import * as K from "./kit.js";
import { makeWeapons } from "./weapons.js";
const { clamp, lerp, outCubic, outQuart, inCubic, inOutSine, outBack } = K;
const XH = window.Xhair;

// ------------------------------------------------------------------ helpers
const NS = "http://www.w3.org/2000/svg";
function el(tag, cls, parent, html) { const e = document.createElement(tag); if (cls) e.className = cls; if (html != null) e.innerHTML = html; if (parent) parent.appendChild(e); return e; }
function sv(tag, attrs, parent) { const e = document.createElementNS(NS, tag); for (const k in attrs) e.setAttribute(k, attrs[k]); if (parent) parent.appendChild(e); return e; }
const css = (e, o) => Object.assign(e.style, o);
const f2 = (v) => (Math.abs(v) < 1e-4 ? 0 : v).toFixed(2);
const u01 = (t, d) => clamp(t / d, 0, 1);
const inBack = (u, s = 1.70158) => u * u * ((s + 1) * u - s);
function pop(t, dur = 0.3, from = 0, peak = 1.15) {
  if (t <= 0) return from;
  const u = t / dur;
  if (u >= 1) return 1;
  if (u < 0.55) return lerp(from, peak, outQuart(u / 0.55));
  return lerp(peak, 1, outCubic((u - 0.55) / 0.45));
}
function bump(t, dur = 0.28, peak = 1.15) {
  if (t <= 0 || t >= dur) return 1;
  const u = t / dur;
  return u < 0.3 ? lerp(1, peak, outQuart(u / 0.3)) : lerp(peak, 1, outCubic((u - 0.3) / 0.7));
}
const shake = (t, dur, amp, hz = 26) => (t <= 0 || t >= dur ? 0 : amp * (1 - t / dur) * Math.sin(2 * Math.PI * hz * t));
const fade = (t, dur) => (t <= 0 ? 0 : t >= dur ? 1 : t / dur);
const hex = (c) => { const n = parseInt(c.slice(1), 16); return [(n >> 16) & 255, (n >> 8) & 255, n & 255]; };
const mix = (a, b, u) => { const A = hex(a), B = hex(b); return `rgb(${A.map((v, i) => Math.round(lerp(v, B[i], u))).join(",")})`; };
// jelly: a squash that wobbles out (x wide while y short, then back), for splats that take a hit
function jelly(t, amp = 0.14, tau = 0.22, hz = 3.2) {
  if (t <= 0 || t > 1.6) return { sx: 1, sy: 1 };
  const e = amp * Math.min(1, t / 0.05) * Math.exp(-t / tau) * Math.cos(2 * Math.PI * hz * t);
  return { sx: 1 + e, sy: 1 - 0.85 * e };
}
// the three orange goo plates (announcement, ability banner, "Splatted" coin line) pop up calmly with a small wiggle giggle
// (user, 10-21: the wiggle "only when it pops up", then "Reduce the amount of motion"): a gentle pop (x0.7 -> 1.04 -> 1, no
// turn) and a squash that wobbles out with a little tilt (x1.02 / x0.96, 1.6 deg), settled in about 0.6 s; their words ride on
// the plate
const PLATE_POP = { From: 0.7, Peak: 1.04, Hit: 0.08, Settle: 0.12, Turn: 0 };
function wiggleCalm(t) {
  if (t <= 0 || t > 1) return { sx: 1, sy: 1, r: 0 };
  const k = Math.exp(-t / 0.2), w = Math.sin(2 * Math.PI * 4 * t);
  return { sx: 1 + 0.02 * k * w, sy: 1 - 0.04 * k * w, r: 1.6 * Math.exp(-t / 0.24) * Math.sin(2 * Math.PI * 3 * t) };
}
const comma = (n) => Math.round(n).toLocaleString("en-US");
const measureCtx = document.createElement("canvas").getContext("2d");
function textW(s, px, italic) { measureCtx.font = `${italic ? "italic " : ""}${px}px FredokaLocal`; return measureCtx.measureText(s).width; }
const ordinal = (n) => { const s = ["th", "st", "nd", "rd"], v = n % 100; return n + (s[(v - 20) % 10] || s[v] || s[0]); };
const mmss = (s) => { s = Math.max(0, Math.ceil(s - 1e-6)); return `${String(Math.floor(s / 60)).padStart(2, "0")}:${String(s % 60).padStart(2, "0")}`; };

// ------------------------------------------------------------------ teams (the frame: you are lime, on the left)
const TEAM = {
  lime: { name: "Lime", glow: "rgba(43,82,0,0.75)", text: "#a2f00c", ink: "#9fe414", light: "#e1ff98", deep: "#3f7a00", grad: ["#e1ff98", "#afff00", "#72cc00"], feed: "#c3f75a", card: "art/card_lime.png" },
  pink: { name: "Pink", glow: "rgba(110,0,96,0.75)", text: "#fd3ae4", ink: "#ff47e7", light: "#ff8af0", deep: "#86076f", grad: ["#ff8af0", "#ff47e7", "#f603d6"], feed: "#ff86ef", card: "art/card_pink.png" },
};
const MINE = "lime", THEIRS = "pink";
const GOLD = "#ffde36";
// the game's rarity looks (Shared/Config/ItemRarity, from your Figma "Rarities", LoadoutSelect 1015:297): each tier's name
// gradient (bright, deep, bright) and its one ink
const RARITY = {
  Common: { grad: ["#ffffff", "#9c9c9c", "#e0e0e0"], ink: "#dee2ea" },
  Uncommon: { grad: ["#70ff91", "#00bc2c", "#70ff91"], ink: "#3ee866" },
  Rare: { grad: ["#6efff3", "#0095ff", "#6efff3"], ink: "#2caaff" },
  Epic: { grad: ["#ff00ee", "#9900ff", "#ff00ee"], ink: "#c428ff" },
  Legendary: { grad: ["#ffea00", "#ff8000", "#ffea00"], ink: "#ffb000" },
};
// coloured words in the notifications (user, 10-21): a player's name in their team's ink, a team word (and "your flag") in
// that team's ink, the numbers that count (a streak, 1st) in yellow, an ability's name in its rarity's gradient; the rest white
const esc = (s) => s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
const tint = (text, color) => (color ? `<span style="color:${color}">${esc(text)}</span>` : esc(text));
const rarityWord = (text, tier) => {
  const g = RARITY[tier].grad;
  return `<span class="gx"><span>${esc(text)}</span><span class="gf" style="background-image:linear-gradient(90deg, ${g[0]}, ${g[1]} 50%, ${g[2]})">${esc(text)}</span></span>`;
};
const AV = ["Liam", "Salty_Alt", "Yeti_og", "cosmicfox", "levi", "matt766", "rainBanana16", "redmoon", "theRealSanti", "wild_spark"];
const PLAYERS = [
  ["LiamBorn", "lime", true], ["Ottolu12", "lime"], ["KelpKid", "lime"], ["Nori_77", "lime"], ["Brinely", "lime"], ["Pip_squid", "lime"], ["WavoX", "lime"], ["Tidebot", "lime"],
  ["Eva_cookie24", "pink"], ["bot_jeams", "pink"], ["VexaRay", "pink"], ["Zest_99", "pink"], ["SableTide", "pink"], ["Mossy", "pink"], ["JadeJet", "pink"], ["Kiwi_K", "pink"],
];
// the live per-kill coin lines (paid at match end; the HUD shows them as they are earned)
const REWARD = { splat: 5, headshot: 3, dominating: 5, assist: 3 }; // ProgressionConfig.Currency (map §2): PerSplat / PerHeadshot / PerDominating / PerAssist

// ------------------------------------------------------------------ stage
const stage = document.getElementById("stage");
const view = el("div", "", stage); view.id = "view";
const capE = el("div", "cap", stage);
const tagE = el("div", "tag", stage); tagE.style.display = "none";

// Sizes matched to the reference screenshot (user, 2026-10-21: "scale ... to make it look like it takes up the same amount
// of space as what it shows in the image"). Each part's footprint in the screenshot (2000 x 1253, normalised to 1920 x 1080 by
// screen area, x0.91) over its Figma size; each part shrinks toward its own anchor so it stays in place. Parts the screenshot
// doesn't show (map, gun cards, key hints, HP bar) and the ones already the same size (Kill Streak, abilities) stay at 1.
// The announcement plate keeps its Figma size (user, 10-21: "see figma on how big it should be").
const SC = { top: 0.9, roster: 0.85, coins: 0.8, cur: 0.85, feed: 0.92, pop: 0.8 };
const ANCHOR = { top: [960, 10], roster: [960, 176], coins: [961, 842], cur: [1887, 540], feed: [41, 961], pop: [960, 452] };
const ROSTER_DY = 10 + (164 - 10) * SC.top + 12 - 176; // the rims sit 12 px under the scaled Points splats, as drawn
const tPt = (k, x, y) => [ANCHOR[k][0] + (x - ANCHOR[k][0]) * SC[k], ANCHOR[k][1] + (y - ANCHOR[k][1]) * SC[k] + (k === "roster" ? ROSTER_DY : 0)];
const scaleCss = (k) => ({ transformOrigin: `${ANCHOR[k][0]}px ${ANCHOR[k][1]}px`, transform: `${k === "roster" ? `translateY(${f2(ROSTER_DY)}px) ` : ""}scale(${SC[k]})` });

// Figma's vertex corner radius: at each vertex a circular arc tangent to both edges (a VECTOR's cornerRadius, which
// vectorPaths leaves out). The frame's slanted panels (Clock, Tag Counter, Currency, Kill Feed strips, M MAP) all use 10 px.
const PANEL_R = 10;
function roundPoly(pts, r) {
  const n = pts.length, c = [];
  for (let i = 0; i < n; i++) {
    const p = pts[i], a = pts[(i - 1 + n) % n], b = pts[(i + 1) % n];
    const v1 = [a[0] - p[0], a[1] - p[1]], v2 = [b[0] - p[0], b[1] - p[1]];
    const l1 = Math.hypot(v1[0], v1[1]), l2 = Math.hypot(v2[0], v2[1]);
    const u1 = [v1[0] / l1, v1[1] / l1], u2 = [v2[0] / l2, v2[1] / l2];
    const ang = Math.acos(clamp(u1[0] * u2[0] + u1[1] * u2[1], -1, 1)), tn = Math.tan(ang / 2);
    const d = Math.min(tn > 1e-6 ? r / tn : 0, l1 / 2, l2 / 2), rr = d * tn;
    c.push({ t1: [p[0] + u1[0] * d, p[1] + u1[1] * d], t2: [p[0] + u2[0] * d, p[1] + u2[1] * d], rr, sweep: u1[0] * u2[1] - u1[1] * u2[0] < 0 ? 1 : 0 });
  }
  let d = `M ${f2(c[0].t2[0])} ${f2(c[0].t2[1])}`;
  for (let i = 1; i <= n; i++) { const k = c[i % n]; d += ` L ${f2(k.t1[0])} ${f2(k.t1[1])} A ${f2(k.rr)} ${f2(k.rr)} 0 0 ${k.sweep} ${f2(k.t2[0])} ${f2(k.t2[1])}`; }
  return d + " Z";
}
// dark slanted panel (Timer / Tag Counter / Currency / M MAP): the body with its 10 px corners + a 10 % top gloss clipped to it
function panelSvg(parent, x, y, h, pts, gloss, gx = 0, gy = 0) {
  const s = sv("svg", { class: "layer panel", viewBox: "0 0 1920 1080" }, parent);
  const g = sv("g", { transform: `translate(${x} ${y})` }, s);
  const d = roundPoly(pts, PANEL_R), id = "pn" + Math.round(x) + "_" + Math.round(y);
  const defs = sv("defs", {}, s);
  defs.innerHTML = `<clipPath id="${id}c"><path d="${d}"/></clipPath><linearGradient id="${id}g" x1="0" y1="0" x2="0" y2="${h}" gradientUnits="userSpaceOnUse"><stop stop-color="#fff" stop-opacity="0.1"/><stop offset="0.5" stop-color="#fff" stop-opacity="0"/></linearGradient>`;
  sv("path", { class: "body", d }, g);
  if (gloss) { const gg = sv("g", { "clip-path": `url(#${id}c)` }, g); sv("path", { d: roundPoly(gloss, PANEL_R), fill: `url(#${id}g)`, transform: `translate(${gx} ${gy})` }, gg); }
  return { svg: s, g, d, clip: `url(#${id}c)` };
}
// the target icon (Mode Icon / Tag Icon): a dark outline under a white line (the Figma vector pairs)
function targetIcon(parent, cx, cy, scale) {
  const g = sv("g", { transform: `translate(${cx} ${cy}) scale(${scale})` }, parent);
  g.innerHTML = `<g fill="none" stroke-linecap="round">
<circle r="21.5" stroke="#0a0a12" stroke-width="14.8"/><circle r="8.9" stroke="#0a0a12" stroke-width="12.6"/>
<path d="M0 -29.7 V-19.3 M0 19.3 V29.7 M-29.7 0 H-19.3 M19.3 0 H29.7" stroke="#0a0a12" stroke-width="13.4"/>
<circle r="21.5" stroke="#fff" stroke-width="5.9"/><circle r="8.9" stroke="#fff" stroke-width="5"/>
<path d="M0 -27.4 V-19.3 M0 19.3 V27.4 M-27.4 0 H-19.3 M19.3 0 H27.4" stroke="#fff" stroke-width="5.3"/></g>`;
  return g;
}
const TROPHY = `<svg xmlns="${NS}" viewBox="0 0 39 41" width="39" height="41" style="overflow:visible;filter:drop-shadow(0 2px 2px rgba(0,0,0,0.35))">
<path transform="translate(8.33 2.55)" d="M 0 0 L 23.59 0 L 23.59 9.83 C 23.59 17.69 18.67 22.61 11.79 22.61 C 4.91 22.61 0 17.69 0 9.83 L 0 0 Z" fill="#ffc51e" stroke="#0a0a12" stroke-width="2.95" stroke-linejoin="round"/>
<path transform="translate(2.92 6.48)" d="M 5.41 0 L 0 0 L 0 3.93 C 0 8.85 2.95 11.79 6.88 12.29 M 28.99 0 L 34.4 0 L 34.4 3.93 C 34.4 8.85 31.45 11.79 27.52 12.29" fill="none" stroke="#0a0a12" stroke-width="2.95" stroke-linejoin="round"/>
<path transform="translate(12.26 25.15)" d="M 4.91 0 L 10.81 0 L 10.81 5.9 L 4.91 5.9 Z M 0 5.9 L 15.73 5.9 L 15.73 12.78 L 0 12.78 Z" fill="#ffc51e" stroke="#0a0a12" stroke-width="2.95" stroke-linejoin="round"/>
<path transform="translate(12.75 5.99)" d="M 0 0 L 0 6.39 C 0 10.32 2.46 13.27 5.41 14.25" fill="none" stroke="#fff0a0" stroke-width="2.36" stroke-linecap="round"/></svg>`;

// ================================================================== MINIMAP (moved to the top left, as drawn) + M MAP
const mmE = el("div", "mm", view);
css(mmE, { width: "300px", height: "320px", transformOrigin: "145px 169px" });
el("i", "outline", mmE);
const mapImg = el("img", "map", mmE); mapImg.src = "art/map.png";
const mpE = el("div", "abs", view); css(mpE, { left: 0, top: 0, width: "300px", height: "320px" });
const mpPanel = panelSvg(mpE, 76, 257, 51, [[11, 0], [151, 0], [132.05, 51], [0, 51]], [[11.5, 0], [151, 0], [138.31, 32], [133.96, 43.5], [131.62, 50], [0, 50]]);
const mpKey = el("div", "abs", mpE); css(mpKey, { left: "62px", top: "255px", width: "55px", height: "55px", borderRadius: "50%", background: "#08080b", transformOrigin: "50% 60%" });
const mpM = el("span", "f", mpKey, "M"); css(mpM, { position: "absolute", left: "14.5px", top: "8px", fontSize: "34.3px", color: "#fff", lineHeight: "1" });
const mpText = el("span", "f", mpE, "MAP"); css(mpText, { position: "absolute", left: "127px", top: "263px", fontSize: "34.3px", color: "#fff", lineHeight: "1" });

// ================================================================== TOP: Points splats + Timer
const topE = el("div", "abs", view); css(topE, { left: 0, top: 0, width: "1920px", height: "320px", ...scaleCss("top") });
function makePoints(team, x, y, labC, numC, rot) {
  const box = el("div", "pts f", topE); css(box, { left: x + "px", top: y + "px", transformOrigin: "110.5px 73px" });
  const img = el("img", "", box); img.src = team === "lime" ? "art/points_lime.png" : "art/points_pink.png";
  const lab = el("div", "lab", box, "Points"); css(lab, { left: labC[0] - 80 + "px", width: "160px", top: labC[1] - 15 + "px", fontSize: "30px", transform: `rotate(${rot}deg)` });
  const numBox = el("div", "abs", box); css(numBox, { left: numC[0] - 70 + "px", top: numC[1] - 24 + "px", width: "140px", height: "48px", transform: `rotate(${rot}deg)` });
  const nOld = el("div", "num", numBox), nNew = el("div", "num", numBox);
  for (const n of [nOld, nNew]) css(n, { left: 0, width: "140px", top: "6px", fontSize: "35px" });
  return { team, box, img, lab, numBox, nOld, nNew, rot, x, y };
}
const PTS = { lime: makePoints("lime", 611, 16, [111, 48.5], [111.5, 94.5], -7.1), pink: makePoints("pink", 1094, 16, [111, 47.5], [111.5, 95], 7) };

const timerE = el("div", "abs", topE); css(timerE, { left: 0, top: 0, width: "1920px", height: "150px", transformOrigin: "960px 70px" });
const timerPanel = panelSvg(timerE, 831.44, 10, 122.88, [[0, 0], [256.32, 0], [235.2, 122.88], [21.12, 122.88]], null);
const clockGlow = sv("path", { d: timerPanel.d, fill: "none", stroke: "#ff4b4b", "stroke-width": 5, opacity: 0, transform: "translate(831.44 10)" }, timerPanel.svg);
const clockE = el("div", "clock f", timerE);
const cPre = el("span", "ot", clockE), cOld = el("span", "ot", clockE), cNew = el("span", "ot", clockE);
const modeE = el("div", "mode f", timerE);
const modeT = el("span", "ot", modeE, "TDM");
const modeIconSvg = sv("svg", { class: "layer", viewBox: "0 0 1920 1080" }, timerE);
const modeIcon = targetIcon(modeIconSvg, 0, 0, 0.36);

// ================================================================== TOP 10 (Figma Leaderboard 1189:353): splat cards, any team
const rosterE = el("div", "abs", view); css(rosterE, { left: 0, top: 0, width: "1920px", height: "320px", ...scaleCss("roster") });
const trophyE = el("div", "abs", rosterE, TROPHY); css(trophyE, { width: "39px", height: "41px", transformOrigin: "50% 60%", zIndex: 3 });
const CARD_Y = 226.5;
const slotX = (k, n) => (k === 1 ? 690 : 792 + (k - 2) * 88.8) - ((Math.max(n, 1) - 7) * 88.8) / 2;
function makeCard(p) {
  const c = el("div", "rc f", rosterE);
  const img = el("img", "splat", c); img.src = TEAM[p.team].card;
  const av = el("div", "av", c); const avi = el("img", "", av); avi.src = `art/av/av_${AV[p.av % AV.length]}.png`;
  const hit = el("i", "hit", av);
  const x = el("div", "x", c, "✕");
  const ring = el("i", "ring", c); ring.style.borderColor = TEAM[p.team].light;
  const score = el("div", "score", c); score.style.color = TEAM[p.team].text;
  const rank = el("div", "rank", c);
  const you = p.me ? el("i", "you", c) : null;
  // 2026-10-23 (you): your card breathes a gold glow in place of the arrow (YouGlow, live); it sits behind the splat
  const yg = p.me ? el("i", "yg", c) : null; if (yg) c.insertBefore(yg, img);
  return { c, img, av, avi, hit, x, ring, score, rank, you, yg };
}

// ================================================================== TAG COUNTER (Figma Tag Counter 1189:339), top right
const tagE2 = el("div", "abs tagc f", view); css(tagE2, { left: 0, top: 0, width: "1920px", height: "160px" });
const tagPanel = panelSvg(tagE2, 1700.52, 52.68, 55.68, [[0, 0], [187.2, 0], [159.36, 55.68], [0, 55.68]], [[0, 0], [186, 0], [168.5, 35.5], [162, 47.5], [158.5, 55], [0, 55]], 0.48, 0.32);
const tagShine = sv("rect", { x: 0, y: 0, width: 46, height: 56, fill: "#fff", opacity: 0, transform: "skewX(-24)" }, sv("g", { "clip-path": tagPanel.clip }, tagPanel.g));
const tagIconSvg = sv("svg", { class: "layer", viewBox: "0 0 1920 1080", style: "filter: drop-shadow(0 3px 2px rgba(0,0,0,0.35))" }, tagE2);
const tagIcon = targetIcon(tagIconSvg, 1679.4, 81.5, 1);
const tagNumBox = el("div", "abs", tagE2); css(tagNumBox, { left: "1729px", top: "48px", width: "100px", height: "48px", overflow: "hidden" });
const tagOld = el("div", "num", tagNumBox), tagNew = el("div", "num", tagNumBox);
for (const n of [tagOld, tagNew]) css(n, { left: 0, top: "6px", transformOrigin: "50% 60%" });
const strkOld = el("div", "strk", tagE2), strkNew = el("div", "strk", tagE2);

// ================================================================== KILL FEED (Figma Kill Feed 1189:471): bottom left, above the HP bar
const feedE = el("div", "abs", view); css(feedE, { left: 0, top: 0, width: "1920px", height: "1080px", ...scaleCss("feed") });
const feedDefs = sv("svg", { width: 0, height: 0, style: "position:absolute" }, document.body);
feedDefs.innerHTML = `<defs>
<linearGradient id="kGloss" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="0.1"/><stop offset="0.5" stop-color="#fff" stop-opacity="0"/></linearGradient>
<linearGradient id="kShine" x1="0" x2="1"><stop offset="0" stop-color="#fff" stop-opacity="0"/><stop offset="0.5" stop-color="#fff" stop-opacity="0.45"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>
<linearGradient id="kGold" x1="0" x2="1"><stop offset="0" stop-color="#ffe36b"/><stop offset="1" stop-color="#ffb31a"/></linearGradient>
<linearGradient id="kRed" x1="0" x2="1"><stop offset="0" stop-color="#ff5d67"/><stop offset="1" stop-color="#d41f35"/></linearGradient>
</defs>`;
const FEED_X = 41, FEED_BOTTOM = 930.8, FEED_STEP = 35.7, FEED_MAX = 5, FEED_LIFE = 8, FEED_FONT = 21;
const ARROW_D = "M 0 0 L 5.12 0 L 8.11 3.84 L 5.12 7.68 L 0 7.68 L 2.99 3.84 Z M 5.97 0 L 9.81 0 L 13.23 3.84 L 9.81 7.68 L 5.97 7.68 L 8.96 3.84 Z";

// the live HP bar (unchanged; 2026-10-18 spot) + version line
const hpE = el("div", "hpbar f", view);
const hpTrail = el("i", "trail", hpE), hpFill = el("i", "fill", hpE);
const hpTxt = el("span", "ot", hpE, "200 / 200");
el("div", "version f", view, "v12544 (BETA) • United States • 31ms");

// ================================================================== ABILITIES (the live row, kept; new motion A1-A9)
// The ability row is kept exactly as live (user, 2026-10-21: "use the previous cooldown, and the animation it currently
// shows within the game"): the cooldown and motion of the 2026-10-16 GameplayHUDNew plan §4 (the user's picks: no splash,
// rings or droplets; the liquid cooldown kept), ported from reference/gameplay_hud_new/preview/src/hud.js renderAbilities.
// The slot is the live 110 px design grown x1.25 (template_v3 fix4) = 137.5 px at the live centres (map §7).
// X = Special (10 s lock after a use, 5 s after a spawn), G = the grenade (10 s), Z = Ability 2 (SOON).
const TIER_C = { Common: ["#ffffff", "#9c9c9c", "#e0e0e0"], Uncommon: ["#70ff91", "#00bc2c", "#70ff91"], Rare: ["#6efff3", "#0095ff", "#6efff3"] };
const AB = {
  x: { name: "Tidal Slam", key: "X", tier: "Rare", pic: "art/ability_tidalslam.png", cx: 787, ink: "#2cc4ff" },
  g: { name: "Ink Grenade", key: "G", tier: "Common", pic: "art/ability_grenade.png", cx: 946, ink: "#e6e6e6" },
  z: { name: "Rain Cloud", key: "Z", tier: "Uncommon", pic: "art/rain_cloud.png", cx: 1105, ink: "#3ee866", soon: true },
};
// the live entrance (HudMotion INTRO): Ability1-3 at 0.64 / 0.72 / 0.80 s after the cue (Panel preset, kit at 1/4 speed, from
// x0.15, turning alternately), the key letters at 0.86 s (Dot)
const AB_CY = 952, AB_SCALE = 1.25, AB_STEP = { x: [0.64, 1], g: [0.72, -1], z: [0.8, 1] };
const abE = el("div", "abs", view); css(abE, { left: 0, top: 0, width: "1920px", height: "1080px" });
for (const [k, a] of Object.entries(AB)) {
  const e = el("div", "aslot f", abE); css(e, { left: a.cx - 55 + "px", top: AB_CY - 55 + "px", transformOrigin: "50% 50%" });
  el("div", "base", e);
  const icon = el("img", "icon", e); icon.src = a.pic;
  const cd = el("div", "cd", el("div", "clip", e), `<svg viewBox="0 0 110 10" preserveAspectRatio="none"><path fill="#121214"/></svg><i></i><i></i><i></i>`);
  const num = el("div", "num ot", e, "");
  const key = el("div", "key ot", e, a.key);
  const name = el("div", "aname", e, a.name); name.style.setProperty("--g", `linear-gradient(90deg, ${TIER_C[a.tier].join(", ")})`);
  const shine = el("div", "shine", e);
  Object.assign(a, { e, iconE: icon, cd, wave: cd.querySelector("path"), bubs: [...cd.querySelectorAll("i")], num, keyE: key, nameE: name, shine });
}

// ================================================================== WEAPON SLOTS (live cards) + KEY HINTS (live)
const WP = makeWeapons(view);
const keysE = el("div", "abs", view); css(keysE, { left: 0, top: 0, width: "1920px", height: "1080px" });
function keyHint(label, lx, lw, capX, key, light) {
  const lab = el("div", "klab f", keysE, label); css(lab, { left: lx + "px", top: "1030px", width: lw + "px" });
  const cap = el("div", "kcap f", keysE); css(cap, { left: capX + "px", top: "1029px" });
  el("div", "kt", cap, key);
  let lightE = null; if (light) { lightE = el("div", "klight", cap); el("div", "kt", lightE, key); }
  return { lab, cap, lightE };
}
const KH = { set: keyHint("Settings", 1284, 91, 1378, "K", false), tab: keyHint("Leaderboard", 1427, 132, 1562, "TAB", false), g: keyHint("Grenade", 1612, 97, 1712, "G", true), l: keyHint("Lobby", 1762, 71, 1836, "L", false) };

// ================================================================== COIN FEED (Figma Points Feed 1189:446), raised 60 px (D15)
const CF_DY = -60;
const cfE = el("div", "cf f", view); css(cfE, scaleCss("coins"));
// cfUnit moves the plate and its main line as one (user, 10-21: "make its text move with the bar"), about the plate's centre
const cfUnit = el("div", "abs", cfE); css(cfUnit, { left: 0, top: 0, width: "1920px", height: "1080px", transformOrigin: `961px ${656 + CF_DY + 49}px` });
const plateBox = el("div", "abs", cfUnit); css(plateBox, { left: "784px", top: 656 + CF_DY + "px", width: "354px", height: "89px", transformOrigin: "177px 49px" });
const plateImg = el("img", "plate", plateBox); plateImg.src = "art/goo_plate.png"; css(plateImg, { left: 0, top: "9px", width: "347px", height: "80.5px" });
const DROPS = [[1, 829, 656, 20, 17], [2, 885, 671, 14, 9], [3, 912, 722, 13, 10], [4, 1039, 678, 13, 9], [5, 1124, 698, 14, 11]].map(([i, x, y, w, h]) => {
  const d = el("img", "plate", plateBox); d.src = `art/drop${i}.svg`; css(d, { left: x - 784 + "px", top: y - 656 + "px", width: w + "px", height: h + "px" });
  return { e: d, x: x - 784 + w / 2, y: y - 656 + h / 2 };
});
const smearE = el("i", "smear", cfUnit);
function makeRow(parent = cfE) {
  const r = el("div", "rw", parent);
  const c = el("img", "c", r); c.src = "art/coin.png";
  const amt = el("div", "amt", r), rsn = el("div", "rsn", r);
  return { e: r, c, amt, rsn };
}
const mainRow = makeRow(cfUnit);
const bonusRows = [0, 1, 2, 3].map(() => makeRow());
const histRows = [0, 1].map(() => makeRow());

// ================================================================== CURRENCY (Figma Group 518 > Currency 1193:774), only on awards
const curE = el("div", "abs cur f", view); css(curE, { left: 0, top: 0, width: "1920px", height: "1080px", transformOrigin: `${ANCHOR.cur[0]}px ${ANCHOR.cur[1]}px` });
const curPanel = panelSvg(curE, 1649.6, 514.68, 50.88, [[0, 0], [237.12, 0], [207.36, 50.88], [0, 50.88]], [[0, 0], [226, 0], [207, 32], [200.5, 43.5], [197, 50], [0, 50]], 10.4, 0.32);
sv("ellipse", { cx: 1650.08, cy: 540.12, rx: 28.32, ry: 26.4, fill: "#08080b" }, curPanel.svg);
const curShine = sv("rect", { x: 0, y: 0, width: 46, height: 51, fill: "#fff", opacity: 0, transform: "skewX(-24)" }, sv("g", { "clip-path": curPanel.clip }, curPanel.g));
const curCoin = el("img", "c", curE); curCoin.src = "art/coin.png"; css(curCoin, { transformOrigin: "50% 50%" });
const curAmt = el("div", "amt", curE);
const coinPool = Array.from({ length: 24 }, () => { const i = el("img", "abs", view); i.src = "art/coin.png"; css(i, { width: "30px", height: "30px", display: "none", zIndex: 5 }); return i; });

// ================================================================== 2026-10-27 edit: XP FEED (Figma XP Feed 1244:2, NewPolishedGameplay 1309:12)
// Replaces the coin line (the orange "Splatted" goo line) when G.polish is on. As drawn: an off-white icon (#F4ECEA, hard
// 0/2 shadow at 35 %) + "[+N Coins] Reason" in Fredoka 21.5 px, white -> #F1E2D8 top to bottom, a 1 px outline at 28 % and a
// hard 0/1.8 shadow at 42 %; lines 35.5 px apart, centred on the ability row (x 945.65). Raised 60 px so the newest line
// clears the ability icons (D32); newest at the bottom, older lines step up (D33, as drawn: Kill above its Headshot).
const XP_X = 945.65, XP_TOP = 860.52 - 60, XP_STEP = 35.5, XP_MAX = 4, XP_LIFE = 3, XP_FONT = 21.5, XP_ICON = 34, XP_GAP = 10;
const XP_CLEAR = 0.1; // a new line shows once the older lines have stepped up out of its slot (they step up in ~0.12 s)
const SKULL_D = "M 17.067 0 C 7.623 0 0 6.372 0 14.336 C 0 18.66 2.276 22.414 5.916 24.917 L 5.916 28.444 C 5.916 29.696 6.94 30.72 8.192 30.72 L 25.941 30.72 C 27.193 30.72 28.217 29.696 28.217 28.444 L 28.217 24.917 C 31.858 22.414 34.133 18.66 34.133 14.336 C 34.133 6.372 26.51 0 17.067 0 Z M 10.809 9.785 A 5.006 5.006 0 1 0 10.809 19.797 A 5.006 5.006 0 1 0 10.809 9.785 Z M 23.324 9.785 A 5.006 5.006 0 1 0 23.324 19.797 A 5.006 5.006 0 1 0 23.324 9.785 Z M 17.067 20.025 L 14.905 23.666 L 19.228 23.666 Z";
const TICKS_D = "M 15.504 0 L 18.258 5.712 L 12.75 5.712 Z M 15.504 31.008 L 12.75 25.296 L 18.258 25.296 Z M 0 15.504 L 5.712 12.75 L 5.712 18.258 Z M 31.008 15.504 L 25.296 18.258 L 25.296 12.75 Z";
const XP_ICONS = {
  // the skull and the target are the frame's own vectors; the crown and the assist badge are new, in the same style (D35)
  Kill: `<svg viewBox="0 0 34.56 30.72" width="34.56" height="30.72"><path transform="translate(0.213 0)" fill-rule="evenodd" fill="currentColor" d="${SKULL_D}"/></svg>`,
  Headshot: `<svg viewBox="0 0 32.64 32.64" width="32.64" height="32.64"><g class="spin" style="transform-origin:16.32px 16.32px"><circle cx="16.32" cy="16.32" r="10.608" fill="none" stroke="currentColor" stroke-width="2.652"/><path transform="translate(0.816 0.816)" fill="currentColor" d="${TICKS_D}"/></g><circle class="hd" cx="16.32" cy="16.32" r="5.1" fill="currentColor"/></svg>`,
  Dominating: `<svg viewBox="0 0 34 30" width="34" height="30"><path fill="currentColor" d="M 3.5 22.5 L 1.6 7.6 A 2.6 2.6 0 1 1 4.4 6.9 L 10.4 14.2 L 15.2 3.9 A 2.8 2.8 0 1 1 18.8 3.9 L 23.6 14.2 L 29.6 6.9 A 2.6 2.6 0 1 1 32.4 7.6 L 30.5 22.5 Z M 4.2 24.6 L 29.8 24.6 L 29.8 29.2 L 4.2 29.2 Z"/></svg>`,
  Assist: `<svg viewBox="0 0 34.56 30.72" width="34.56" height="30.72"><path transform="translate(0.5 2.4) scale(0.8)" fill-rule="evenodd" fill="currentColor" d="${SKULL_D}"/><g class="plus" style="transform-origin:26.6px 22.4px"><circle cx="26.6" cy="22.4" r="7.9" fill="#0a0712"/><circle cx="26.6" cy="22.4" r="6.5" fill="currentColor"/><path d="M 25.25 18.4 h 2.7 v 2.65 h 2.65 v 2.7 h -2.65 v 2.65 h -2.7 v -2.65 h -2.65 v -2.7 h 2.65 Z" fill="#0a0712"/></g></svg>`,
};
const XP_WORD = { Kill: "Kill", Headshot: "Headshot", Dominating: "Dominating", Assist: "Assist" };
const xpE = el("div", "xp f", view);
function xpLayout(L) {
  const wt = textW(`${L.pre}${L.amount}${L.post}`, XP_FONT), w = XP_ICON + XP_GAP + wt;
  const left = XP_X - w / 2;
  return { left, w, wt, iconCx: left + XP_ICON / 2, numCx: left + XP_ICON + XP_GAP + textW(L.pre, XP_FONT) + textW(String(L.amount), XP_FONT) / 2 };
}
function xpText(L, n, counting) {
  const num = `<b style="--num:${counting ? "linear-gradient(#fff3a6, #ffde36)" : "linear-gradient(#ffffff, #f1e2d8)"}">${n}</b>`;
  const html = `<span class="p">${L.pre}</span>${num}<span class="p">${esc(L.post)}</span>`;
  L.sh.innerHTML = html; L.fg.innerHTML = html;
  L.gl.textContent = `${L.pre}${n}${L.post}`;
}
// a new line (one per reward; a splat's lines arrive 0.18 s apart so they stack one by one, XP3)
function xpPush(kind, amount) {
  const X = G.xp, t = G.t;
  const e = el("div", "xpl", xpE);
  const blot = sv("svg", { class: "xpblot", viewBox: "-30 -30 60 60", width: 60, height: 60 }, e);
  const blotP = sv("path", { d: K.blobPath(16.5, ++X.seq + 3, 7, 0.2), fill: TEAM[MINE].ink, stroke: "#0a0712", "stroke-width": 1.4 }, blot);
  const ic = el("div", "xpic", e, XP_ICONS[kind]);
  const tx = el("div", "xpt", e), sh = el("span", "sh", tx), fg = el("span", "fg", tx), gl = el("span", "gl", tx);
  const L = { e, blot, blotP, ic, tx, sh, fg, gl, kind, amount, at: t + XP_CLEAR, pre: "[+", post: ` Coins] ${XP_WORD[kind]}`, y: new K.Spring(XP_TOP + 17, 900, 48), shown: -1, counting: null, outAt: 0 };
  L.spin = ic.querySelector(".spin"); L.hd = ic.querySelector(".hd"); L.plus = ic.querySelector(".plus");
  X.lines.unshift(L);
  const max = G.phone ? 2 : XP_MAX; // XP9: phones keep the newest 2 lines
  X.lines.forEach((l, i) => { l.y.target = XP_TOP + 17 - i * XP_STEP; if (i >= max && !l.outAt) l.outAt = t; }); // XP7: a 5th pushes the oldest out
  X.lastAt = t + XP_CLEAR;
  for (const l of X.lines) if (l.outAt > t) l.outAt = 0; // a new line keeps the others up (they leave together, XP6)
  const lay = xpLayout(L), cy = XP_TOP + 17;
  // XP2: a little blot of your ink behind the icon throws 4 droplets (no drips), as the line shows
  later(XP_CLEAR, () => {
    spray(lay.iconCx, cy, 4, TEAM[MINE].ink, { dist: [1.0, 1.6], size: [4, 7], radius: 17, gravity: 520, hold: 0.16 });
    if (kind === "Headshot" || kind === "Dominating") sparkle(lay.iconCx + 13, cy - 13, { size: 10 });
  });
  // XP8: coins fly from the number to the currency pill (D20 kept); the pill slides in and counts (B1-B5, unchanged)
  const C = G.coins, n = clamp(Math.round(amount / 2), 3, 5);
  for (let i = 0; i < n; i++) C.flying.push({ at: t + XP_CLEAR + 0.32 + i * 0.06, from: { x: lay.numCx, y: cy - 4 }, amount: i === n - 1 ? amount : 0, i });
  C.pending += amount;
}
function stepXp(dt) {
  const X = G.xp, t = G.t;
  for (const L of X.lines) L.y.step(dt);
  // XP6: 3 s after the newest line, they leave oldest first, 0.08 s apart
  if (X.lines.length && t > X.lastAt + XP_LIFE) {
    const n = X.lines.length;
    X.lines.forEach((l, i) => { if (!l.outAt) l.outAt = t + (n - 1 - i) * 0.08; });
  }
  X.lines = X.lines.filter((l) => { if (l.outAt && t > l.outAt + 0.3) { l.e.remove(); return false; } return true; });
}
function renderXp(t) {
  xpE.style.display = G.polish ? "" : "none";
  for (const L of G.xp.lines) {
    const at = t - L.at, lay = xpLayout(L), cy = L.y.x;
    // the number counts up from 0 in gold (0.28 s), then turns the drawn white with a punch (D36; the video's count-up)
    const cu = u01(at - 0.1, 0.28), n = Math.round(L.amount * outCubic(cu)), counting = cu < 1;
    if (n !== L.shown || counting !== L.counting) { L.shown = n; L.counting = counting; xpText(L, n, counting); }
    const punch = bump(at - 0.38, 0.22, 1.18);
    for (const b of [L.sh.querySelector("b"), L.fg.querySelector("b")]) if (b) b.style.transform = `scale(${punch.toFixed(4)})`;
    // XP6 exit: fade, rise 10 px, shrink a little
    const ot = L.outAt ? t - L.outAt : -1, out = ot > 0 ? outCubic(u01(ot, 0.25)) : 0;
    css(L.e, { left: lay.left + "px", top: cy - 17 + "px", width: lay.w + "px", opacity: (1 - out).toFixed(3), transform: `translateY(${f2(-10 * out)}px) scale(${(1 - 0.06 * out).toFixed(4)})` });
    // XP1: the icon stamps in (x1.6 -> 1, a small turn); a headshot's target spins in and its dot flashes gold; the crown drops
    // in and flashes gold; the assist's plus badge pops
    const l = K.land(at, K.Presets.Stamp, 1, 1), gold = L.kind === "Kill" ? 0 : Math.max(0, 1 - u01(at - 0.12, 0.35));
    const dropY = L.kind === "Dominating" ? -10 * (1 - outBack(u01(at, 0.26), 2)) : 0;
    css(L.ic, { opacity: l.a.toFixed(3), color: mix("#f4ecea", GOLD, L.kind === "Assist" ? 0 : gold), transform: `translateY(${f2(dropY)}px) rotate(${f2(l.r)}deg) scale(${l.s.toFixed(4)})` });
    if (L.spin) L.spin.style.transform = `rotate(${f2(-90 * (1 - outBack(u01(at, 0.3), 1.6)))}deg)`;
    if (L.hd) L.hd.setAttribute("r", (5.1 * bump(at - 0.12, 0.25, 1.45)).toFixed(3));
    if (L.plus) L.plus.style.transform = `scale(${pop(at - 0.1, 0.24, 0, 1.3).toFixed(4)})`;
    // XP2: the blot splats on under the icon (x0.3 -> 1.15 -> 1), then dries away by 0.6 s
    const bl = K.land(at, K.Presets.Splat, 1, 1), dr = K.dry(at - 0.3, 1.8);
    css(L.blot, { left: XP_ICON / 2 - 30 + "px", top: 17 - 30 + "px", opacity: (bl.a * dr.a * 0.95).toFixed(3), transform: `rotate(${f2(bl.r)}deg) scale(${(bl.s * dr.s).toFixed(4)})` });
    // XP1: the words wipe in left to right with a 14 px slide; one glint crosses them after the punch
    const wu = outCubic(u01(at - 0.05, 0.16));
    css(L.tx, { left: XP_ICON + XP_GAP + "px", width: lay.wt + 6 + "px", clipPath: `inset(-8px ${f2((1 - wu) * (lay.wt + 6))}px -8px -8px)`, transform: `translateX(${f2(-14 * (1 - wu))}px)` });
    const gu = (at - 0.55) / 0.4;
    css(L.gl, { opacity: gu > 0 && gu < 1 ? 1 : 0, backgroundPosition: `${f2(lerp(100, 0, clamp(gu, 0, 1)))}% 0` });
  }
}

// ================================================================== FX (droplets, drips, rings, sparkles) + ANNOUNCEMENTS
const fxSvg = sv("svg", { class: "layer", viewBox: "0 0 1920 1080" }, view);
const annE = el("div", "ann f", view);
// lane A: the Figma "Announcement" group (1213:823, 685 x 99; user, 10-21): the coin line's orange goo plate stretched as drawn
// (x1.935 wide, x1.112 tall, its droplets under it) with one white outlined line in capitals on its bar. Its top edge sits on
// the top 10's bottom edge, as drawn (y 285 in the frame; 253 with the top 10 at x0.85).
const AN_X = 624, AN_Y = +tPt("roster", 960, 285)[1].toFixed(2), AN_SX = 685 / 354, AN_SY = 99 / 89;
const AN_CX = 335.35, AN_CY = 54.45, AN_TX = 360.5, AN_TY = 51, AN_BAR = 573.2; // plate centre, line centre (on the bar), bar width
const anA = el("div", "abs", annE); css(anA, { left: 0, top: 0, width: "1920px", height: "1080px", opacity: 0 });
// anPlate is the moving unit: the plate and its words move as one (user, 10-21: "make it so that the text moves with the
// bar"); inside it, anStretch widens only the plate for a long line
const anPlate = el("div", "abs", anA); css(anPlate, { left: AN_X + "px", top: AN_Y + "px", width: "685px", height: "99px", transformOrigin: `${AN_CX}px ${AN_CY}px` });
const anStretch = el("div", "abs", anPlate); css(anStretch, { left: 0, top: 0, width: "685px", height: "99px", transformOrigin: `${AN_CX}px ${AN_CY}px` });
const anGoo = el("div", "abs", anStretch); css(anGoo, { left: 0, top: 0, width: "354px", height: "89px", transformOrigin: "0 0", transform: `scale(${AN_SX.toFixed(5)}, ${AN_SY.toFixed(5)})` });
const AN_DROPS = [[1, 829, 656, 20, 17], [2, 885, 671, 14, 9], [3, 912, 722, 13, 10], [4, 1039, 678, 13, 9], [5, 1124, 698, 14, 11]].map(([i, x, y, w, h]) => {
  const d = el("img", "abs", anGoo); d.src = `art/drop${i}.svg`; css(d, { left: x - 784 + "px", top: y - 656 + "px", width: w + "px", height: h + "px" });
  return { e: d, x: x - 784 + w / 2, y: y - 656 + h / 2 };
});
const anPlateImg = el("img", "abs", anGoo); anPlateImg.src = "art/goo_plate.png"; css(anPlateImg, { left: 0, top: "9px", width: "347px", height: "80.5px" });
const anText = el("div", "ant", anPlate);
// lane B: the ability-ready pop-up on the coin line's orange goo plate (the "Splatted …" background, Figma Group 516;
// user, 2026-10-21), no drips. abUnit moves the plate, icon, words and key cap as one (user, 10-21)
const abB = el("div", "abs", annE); css(abB, { left: 0, top: 0, width: "1920px", height: "1080px", opacity: 0, ...scaleCss("pop") });
const abUnit = el("div", "abs", abB); css(abUnit, { left: 0, top: 0, width: "1920px", height: "1080px", transformOrigin: "960px 452px" });
const abPlate = el("div", "abs", abUnit); css(abPlate, { width: "354px", height: "89px", transformOrigin: "177px 49px" });
const abPlateImg = el("img", "abs", abPlate); abPlateImg.src = "art/goo_plate.png"; css(abPlateImg, { left: 0, top: "9px", width: "347px", height: "80.5px" });
const AB_DROPS = [[1, 829, 656, 20, 17], [2, 885, 671, 14, 9], [3, 912, 722, 13, 10], [4, 1039, 678, 13, 9], [5, 1124, 698, 14, 11]].map(([i, x, y, w, h]) => {
  const d = el("img", "abs", abPlate); d.src = `art/drop${i}.svg`; css(d, { left: x - 784 + "px", top: y - 656 + "px", width: w + "px", height: h + "px" });
  return { e: d, x: x - 784 + w / 2, y: y - 656 + h / 2 };
});
const abIcon = el("div", "abic", abUnit); const abIconImg = el("img", "", abIcon); abIconImg.src = "art/ability_tidalslam.png";
const abText = el("div", "abt f", abUnit);
const abKey = el("div", "abkey f", abUnit); el("span", "", abKey, "X");

// the live Countdown (last 10 s), moved off the top 10 into the announcement lane, x0.8 (D-countdown)
const cdE = el("div", "abs f", view); css(cdE, { left: "890px", top: "286.5px", width: "140px", height: "140px", transformOrigin: "70px 70px", opacity: 0 });
const cdSvg = sv("svg", { viewBox: "-70 -70 140 140", width: 140, height: 140, style: "position:absolute;left:0;top:0;overflow:visible" }, cdE);
sv("circle", { r: 58, fill: "rgba(10,7,18,0.82)", stroke: "#0a0712", "stroke-width": 4 }, cdSvg);
const cdRing = sv("circle", { r: 58, fill: "none", stroke: "#fff", "stroke-width": 7, "stroke-linecap": "round", transform: "rotate(-90)" }, cdSvg);
const cdNum = el("div", "abs", cdE); css(cdNum, { left: 0, width: "140px", top: "34px", textAlign: "center", fontSize: "72px", color: "#fff", webkitTextStroke: "8px #0a0712", paintOrder: "stroke fill", lineHeight: "1" });
function countdownOn() { return !!G.countdown && !G.overtime && G.clock <= 10 && G.clock > 0; }
function renderCountdown(t) {
  // the ring and the announcement plate share the spot: the ring waits while a line is up (a flag event, or one drying away)
  if (!countdownOn() || G.annA.cur) { cdE.style.opacity = 0; return; }
  const sec = Math.ceil(G.clock - 1e-6), frac = sec - G.clock, red = sec <= 3;
  cdNum.textContent = String(sec); cdNum.style.color = red ? "#ff4b4b" : "#fff";
  cdNum.style.transform = `scale(${(frac < 0.2 ? lerp(1.6, 1, outCubic(frac / 0.2)) : 1).toFixed(3)})`;
  const C = 2 * Math.PI * 58;
  cdRing.setAttribute("stroke-dasharray", `${(C * (1 - frac)).toFixed(1)} ${C.toFixed(1)}`); cdRing.setAttribute("stroke", red ? "#ff4b4b" : "#fff");
  cdE.style.opacity = 1;
}

// ================================================================== INK ARC + the live crosshair rig (unchanged, context)
const XH_BOX = 400, XH_RES = 3;
const crossE = el("canvas", "abs", view);
crossE.width = crossE.height = XH_BOX * XH_RES;
css(crossE, { width: XH_BOX + "px", height: XH_BOX + "px", left: 960 - XH_BOX / 2 + "px", top: 540 - XH_BOX / 2 + "px" });
const crossCtx = crossE.getContext("2d");
const arcSvg = sv("svg", { class: "layer", viewBox: "0 0 1920 1080" }, view);
const ARC_D = "M 0 0 C 7.681 11.829 11.769 25.63 11.769 39.734 C 11.769 53.838 7.681 67.64 0 79.469";
const ARC_UP = "M 0 79.469 C 7.681 67.64 11.769 53.838 11.769 39.734 C 11.769 25.63 7.681 11.829 0 0";
const arcLocal = sv("g", { transform: "translate(981.2 497.2)" }, arcSvg);
sv("path", { d: ARC_D, fill: "none", stroke: "#0a0712", "stroke-width": 11.52, "stroke-linecap": "round" }, arcLocal);
sv("path", { d: ARC_D, fill: "none", stroke: "#2a2440", "stroke-width": 6.72, "stroke-linecap": "round" }, arcLocal);
const arcFill = sv("path", { d: ARC_UP, fill: "none", stroke: TEAM.lime.ink, "stroke-width": 6.72, "stroke-linecap": "round" }, arcLocal);
const arcHi = sv("path", { d: ARC_UP, fill: "none", stroke: TEAM.lime.light, "stroke-width": 2.11, "stroke-linecap": "round", transform: "translate(1.4 0.6)" }, arcLocal);
let ARC_L = 85;

// ================================================================== 2026-10-27 edit: NEWCROSSHAIR (Figma NewCrossHair 1308:2)
// Replaces the per-class crosshair rig when G.polish is on. As drawn, centred on the screen: a 58.4 px ring (2 px, white at
// 48 %, a soft white glow r3 + a faint dark edge r2.5), an 8.4 px white dot (glow r4 + dark r2) and four 5 px round-capped
// spread lines (17.7 px diagonals) at (+-177, +-56): the four sides of a diamond, spread wide. The ink arc stays beside it,
// where NewPolishedGameplay draws it (17 px clear of the ring), and tilts with it in Ink Form (you, 10-27). The splat
// diamond is 52 px out so it frames the ring and the arc together (a 33 px one landed on the arc's ends).
const NXG = { ringR: 29.2, dotR: 4.2, sx: 177, sy: 56, half: 12.5 / Math.SQRT2, diamond: 52 };
const ARC_AT = { old: "translate(981.2 497.2)", drawn: [1001.11, 500.31] }; // the 10-21 spot clipped the new ring by 3 px
// per gun class (D38): rest = where the lines sit at rest (x the drawing, which is the rifle's), kick = added per shot,
// grow = the extra spread while firing (today's ReticleState.Spread); bloom opens at 30/s and closes at 14/s (today's rig)
const NX_CLASS = {
  Rifle: { rest: 1, kick: 0.05, grow: 0.14 },
  Pistol: { rest: 0.85, kick: 0.14, grow: 0.05 },
  SMG: { rest: 1.1, kick: 0.04, grow: 0.18 },
  Shotgun: { rest: 1.3, kick: 0.34, grow: 0 },
  Sniper: { rest: 1, kick: 0.45, grow: 0 },
  Explosive: { rest: 1, kick: 0.2, grow: 0 },
};
const SLOT_CLASS = { 1: "Rifle", 2: "Pistol", 3: "Shotgun" };
const NX_RED = [255, 58, 70], NX_HOSTILE = [255, 76, 86], NX_GOLD = [255, 208, 70], NX_WHITE = [255, 255, 255]; // today's rig colours
const lerpA = (a, b, u) => a.map((v, i) => lerp(v, b[i], u));
const nxSvg = sv("svg", { class: "layer", viewBox: "0 0 1920 1080" }, view);
const nxDefs = sv("defs", {}, nxSvg);
// Figma's two drop shadows are each cast from the part itself and sit under it
function nxGlow(id, ws, wa, ds, da) {
  const f = sv("filter", { id, x: "-60%", y: "-60%", width: "220%", height: "220%" }, nxDefs);
  sv("feGaussianBlur", { in: "SourceAlpha", stdDeviation: ds, result: "db" }, f);
  sv("feFlood", { "flood-color": "#000", "flood-opacity": da }, f);
  sv("feComposite", { in2: "db", operator: "in", result: "dark" }, f);
  sv("feGaussianBlur", { in: "SourceAlpha", stdDeviation: ws, result: "wb" }, f);
  const flood = sv("feFlood", { "flood-color": "#fff", "flood-opacity": wa }, f);
  sv("feComposite", { in2: "wb", operator: "in", result: "white" }, f);
  const m = sv("feMerge", {}, f); for (const k of ["dark", "white", "SourceGraphic"]) sv("feMergeNode", { in: k }, m);
  return flood;
}
const nxFlood = [nxGlow("nxRing", 1.5, 0.3, 1.25, 0.18), nxGlow("nxDot", 2, 0.6, 1, 0.2), nxGlow("nxLine", 1.5, 0.35, 1.25, 0.22)];
const nxRoot = sv("g", {}, nxSvg);
const nxRing = sv("circle", { r: NXG.ringR, fill: "none", stroke: "#fff", "stroke-width": 2, "stroke-opacity": 0.48, transform: "rotate(-90)", filter: "url(#nxRing)" }, nxRoot);
const nxDot = sv("circle", { r: NXG.dotR, fill: "#fff", filter: "url(#nxDot)" }, nxRoot);
const NX_CORNERS = [[-1, -1], [1, -1], [1, 1], [-1, 1]]; // TL, TR, BR, BL (the order they land in)
const nxLines = NX_CORNERS.map(() => sv("line", { stroke: "#fff", "stroke-width": 5, "stroke-linecap": "round", filter: "url(#nxLine)" }, nxRoot));
function nxShot() { const N = G.nx; N.kick += NX_CLASS[N.cls].kick * (N.adsOn ? 0.5 : 1); N.shotAt = G.t; }
function nxKill(head) {
  const N = G.nx; N.killAt = G.t; N.hitAt = G.t; if (head) N.headAt = G.t;
  // the ink ring bursts from just outside the diamond and the droplets fly off its four lines, so nothing crosses the arc
  ring(960, 540, TEAM[MINE].ink, { r0: 68, r1: 118, dur: 0.42, w: 6 });
  for (const [sx, sy] of NX_CORNERS) spray(960 + sx * NXG.diamond, 540 + sy * NXG.diamond, 2, TEAM[MINE].ink, { dir: Math.atan2(sy, sx), arc: Math.PI / 3, dist: [0.9, 1.6], size: [6, 9], radius: 22, gravity: 420, hold: 0.22 });
}
function stepNx(dt) {
  const N = G.nx, t = G.t;
  if (N.nextCls && t >= N.switchAt + 0.08) { N.cls = N.nextCls; N.nextCls = null; }
  const C = NX_CLASS[N.cls];
  const target = C.rest + (G.ink.firing && !N.squidOn ? C.grow : 0) + (N.squidOn ? 0.12 : 0);
  N.base += (target - N.base) * (1 - Math.exp(-(target > N.base ? 30 : 14) * dt));
  N.kick *= Math.exp(-14 * dt);
  N.ads.target = N.adsOn ? 1 : 0; N.ads.step(dt);
  N.hostile += ((N.hostileOn ? 1 : 0) - N.hostile) * (1 - Math.exp(-25 * dt));
  N.squid += ((N.squidOn ? 1 : 0) - N.squid) * (1 - Math.exp(-dt / 0.04));
  // squid: 20 deg toward the way you swim, snapping in fast, settling back with tau 0.075 (today's rig)
  const tt = N.squidOn ? 20 * N.side : 0;
  if (tt !== 0 && Math.abs(N.tilt - tt) > 0.01 && (Math.sign(tt) !== Math.sign(N.tilt) || Math.abs(N.tilt) < Math.abs(tt))) {
    const s = 400 * dt; N.tilt = Math.abs(tt - N.tilt) <= s ? tt : N.tilt + Math.sign(tt - N.tilt) * s;
  } else N.tilt += (tt - N.tilt) * (1 - Math.exp(-dt / 0.075));
}
function renderNx(t) {
  nxSvg.style.display = G.polish ? "" : "none";
  crossE.style.display = G.polish ? "none" : "";
  // the ink arc: at its drawn spot, and in Ink Form it turns with the crosshair round the screen centre (it stays at full
  // strength while the rest dims, since swimming refills it)
  arcLocal.setAttribute("transform", G.polish ? `rotate(${f2(G.nx.tilt)} 960 540) translate(${ARC_AT.drawn[0]} ${ARC_AT.drawn[1]})` : ARC_AT.old);
  if (!G.polish) return;
  const N = G.nx, lt = t - N.landAt;
  if (lt < 0) { nxRoot.setAttribute("opacity", 0); return; }
  // colours (today's rig): white; red while an enemy is under your aim; flashes: white hit, gold headshot, red splat
  const kt = t - N.killAt, ht = t - N.headAt, it = t - N.hitAt;
  const fKill = kt >= 0 && kt < 0.45 ? (kt < 0.25 ? 1 : 1 - (kt - 0.25) / 0.2) : 0;
  const fHead = ht >= 0 && ht < 0.3 ? (ht < 0.1 ? 1 : 1 - (ht - 0.1) / 0.2) : 0;
  const fHit = it >= 0 && it < 0.16 ? 1 - it / 0.16 : 0;
  let c = lerpA(NX_WHITE, NX_HOSTILE, N.hostile); c = lerpA(c, NX_WHITE, fHit); c = lerpA(c, NX_GOLD, fHead); c = lerpA(c, NX_RED, fKill);
  const col = `rgb(${c.map((v) => Math.round(v)).join(",")})`;
  // spread: bloom + kick, half while aiming. A gun switch shrinks the lines away where they are (0.08 s) and grows them back
  // at the new gun's rest (0.22 s), so they never pass through the ink arc (pulling them in to the dot crossed it)
  let k = (N.base + N.kick) * lerp(1, 0.5, N.ads.v), swA = 1, ls = 1;
  const sw = t - N.switchAt;
  if (sw >= 0 && sw < 0.08) { const u = sw / 0.08; ls = lerp(1, 0.2, outCubic(u)); swA = 1 - u; }
  else if (sw >= 0.08 && sw < 0.3) { const u = (sw - 0.08) / 0.22; ls = lerp(0.2, 1, outBack(u, 1.6)); swA = u; }
  // a hit: the lines snap in 14 % and back (0.16 s)
  k *= 1 - (it >= 0 && it < 0.16 ? 0.14 * (it < 0.05 ? outQuart(it / 0.05) : 1 - outCubic((it - 0.05) / 0.11)) : 0);
  // a splat: the lines close into a diamond framing the ring and the ink arc, hold, and spring back out with an overshoot
  let w = 0;
  if (kt >= 0 && kt < 0.09) w = outQuart(kt / 0.09); else if (kt >= 0.09 && kt < 0.22) w = 1; else if (kt >= 0.22 && kt < 0.55) w = 1 - outBack((kt - 0.22) / 0.33, 1.8);
  const ringS = (kt >= 0 ? bump(kt, 0.3, 1.3) : 1) * bump(t - N.shotAt, 0.1, 1.03) * lerp(1, 0.85, N.ads.v);
  const dotS = bump(t - N.shotAt, 0.08, 1.25) * bump(ht, 0.22, 1.7) * (kt >= 0 ? bump(kt, 0.3, 1.4) : 1) * pop(lt - 0.1, 0.2, 0, 1.3);
  nxRoot.setAttribute("transform", `translate(960 540) rotate(${f2(N.tilt)})`);
  nxRoot.setAttribute("opacity", lerp(1, 0.3, N.squid).toFixed(3));
  // land: the ring draws itself clockwise from 12 o'clock (0.3 s), the dot pops, the lines fly in from x1.6
  const r = NXG.ringR * ringS, len = 2 * Math.PI * r, draw = outCubic(u01(lt, 0.3));
  nxRing.setAttribute("r", f2(r)); nxRing.setAttribute("stroke", col); nxRing.setAttribute("stroke-width", f2(2 + fKill));
  nxRing.setAttribute("stroke-opacity", Math.min(1, Math.max(0.48 + 0.27 * N.hostile, fHit, fHead, fKill)).toFixed(3));
  nxRing.setAttribute("stroke-dasharray", draw < 1 ? `${f2(len * draw)} ${f2(len + 1)}` : "none");
  nxDot.setAttribute("r", f2(NXG.dotR * dotS)); nxDot.setAttribute("fill", col);
  NX_CORNERS.forEach(([sx, sy], i) => {
    const li = lt - 0.04 * i, lk = lerp(1.6, 1, outBack(u01(li, 0.32), 1.4));
    const px = lerp(sx * NXG.sx * k * lk, sx * NXG.diamond, w), py = lerp(sy * NXG.sy * k * lk, sy * NXG.diamond, w);
    const hx = sx * NXG.half * ls, hy = -sy * NXG.half * ls, L = nxLines[i];
    L.setAttribute("x1", f2(px - hx)); L.setAttribute("y1", f2(py - hy)); L.setAttribute("x2", f2(px + hx)); L.setAttribute("y2", f2(py + hy));
    L.setAttribute("stroke", col); L.setAttribute("stroke-width", f2(5 + 0.6 * fKill)); L.setAttribute("opacity", (u01(li, 0.1) * swA).toFixed(3));
  });
  for (const f of nxFlood) f.setAttribute("flood-color", col);
}

// ================================================================== PHONE (D29, chosen 10-21): the HUD on a 19.5:9 phone
// The HUD canvas is fit to the phone's height, so an 844 x 390 pt phone is 2338 x 1080 HUD px. Every part keeps its own edge
// (left parts stay, centre parts move by half the extra width, right parts by all of it); the parts with a touch spot today go
// there (GameplayHUDNew TouchAbilities (0.5, 0.79) and TouchSlots (0.5, 0.925); the kill feed's is top right); the key hints
// and the gun name hide, as today; the top 10 shows the top 5 + you and the coin feed its main line only. The touch buttons
// are drawn simply at their TouchConfig spots (one touch unit = 0.513 pt = 1.42 HUD px on this phone).
const PHONE_W = 2338, PHONE_X = PHONE_W - 1920, TU = 0.513 / (390 / 1080);
const PHONE_FIT = 1800 / PHONE_W, PHONE_LEFT = (1920 - 1800) / 2, PHONE_TOP = (1080 - 1080 * PHONE_FIT) / 2;
const phoneSpot = new Map([
  [mmE, [0, 0]], [mpE, [0, 0]], [hpE, [0, 0]],
  [topE, [PHONE_X / 2, 0]], [rosterE, [PHONE_X / 2, 0]], [cfE, [PHONE_X / 2, 0]], [annE, [PHONE_X / 2, 0]], [cdE, [PHONE_X / 2, 0]],
  [crossE, [PHONE_X / 2, 0]], [arcSvg, [PHONE_X / 2, 0]], [nxSvg, [PHONE_X / 2, 0]],
  [xpE, [PHONE_X / 2, 0.79 * 1080 - 952]], // the XP Feed rides up with the touch ability row (2026-10-27)
  [view.querySelector(".version"), [20 - 796, 0]], // under the HP bar (the gun row takes the bottom centre)
  [tagE2, [PHONE_X, 0]],
  [curE, [PHONE_X, -120]], // the right edge, raised clear of the touch buttons
  [abE, [PHONE_W / 2 - 946, 0.79 * 1080 - 952]], // TouchAbilities
  [view.querySelector(".wrow"), [PHONE_W / 2 - 1614.5, 0.925 * 1080 - 949]], // TouchSlots: the gun row at the bottom centre
  [feedE, [PHONE_W - 30 - 360 - 41, 291 - 961]], // the kill feed's touch spot today: top right, under the tag counter
]);
const phoneHide = new Set([keysE, fxSvg, ...coinPool]); // key hints (as today); the still leaves out flying coins and sprays
const phoneWraps = Array.from(view.children).map((child) => {
  const w = el("div", "pw", view); view.insertBefore(w, child); w.appendChild(child);
  return { w, child };
});
const touchE = el("div", "touch f", view); css(touchE, { left: 0, top: 0, width: PHONE_W + "px", height: "1080px", display: "none" });
// the right cluster (TouchConfig.Buttons: centres from the bottom-right corner and sizes, in touch units)
for (const [label, ox, oy, size] of [["FIRE", -266, -120, 180], ["SQUID", -441, -95, 130], ["JUMP", -91, -95, 130], ["BOMB", -441, -245, 116],
  ["SPECIAL", -91, -245, 116], ["RELOAD", -200, -272, 84], ["ZOOM", -330, -272, 84], ["MELEE", -200, -372, 84], ["SLIDE", -91, -372, 94]]) {
  const d = size * TU, b = el("div", "tb" + (label === "SPECIAL" ? " lit" : ""), touchE, label);
  css(b, { left: f2(PHONE_W + ox * TU - d / 2) + "px", top: f2(1080 + oy * TU - d / 2) + "px", width: f2(d) + "px", height: f2(d) + "px", fontSize: f2(Math.max(20, d * 0.16)) + "px" });
}
// the move stick's resting hint (TouchConfig.Stick: bottom left (340, -200), ring 250)
const stickE = el("div", "tstick", touchE); el("i", "", stickE);
css(stickE, { left: f2((340 - 125) * TU) + "px", top: f2(1080 - (200 + 125) * TU) + "px", width: f2(250 * TU) + "px", height: f2(250 * TU) + "px" });
// SETTINGS and INSPECT beside the map card, EMOTE and BOARD under it (112 HUD px squares, 14 apart; TouchConfig)
for (const [label, x, y] of [["SETTINGS", 281, 70], ["INSPECT", 281, 196], ["EMOTE", 29, 324], ["BOARD", 155, 324]]) { const b = el("div", "tsq", touchE, label); css(b, { left: x + "px", top: y + "px" }); }
const phoneBody = el("div", "phonebody", stage); stage.insertBefore(phoneBody, view); phoneBody.style.display = "none";
let phoneOn = null;
function applyPhone(on) {
  if (on === phoneOn) return;
  phoneOn = on;
  stage.classList.toggle("phone", on);
  phoneBody.style.display = touchE.style.display = on ? "" : "none";
  for (const { w, child } of phoneWraps) {
    const spot = on ? phoneSpot.get(child) : null;
    w.style.transform = spot ? `translate(${f2(spot[0])}px, ${f2(spot[1])}px)` : "";
    w.style.display = on && phoneHide.has(child) ? "none" : "";
  }
}

// ================================================================== state
let G = null;
function newState() {
  const players = PLAYERS.map(([name, team, me], i) => ({
    name, team, me: !!me, av: i, kills: 0, deaths: 0, streak: 0, alive: true, deadAt: -9, backAt: -9, killAt: -9, hitAt: -9,
    slot: 0, prevSlot: 0, slotAt: -9, rankText: "", rankAt: -9, prevRank: "", x: new K.Spring(960, 170, 26), size: new K.Ease(118, 0.25, 0.25), shownAt: -9, hideAt: -9, view: null,
  }));
  return {
    t: 0, demo: null, introAt: -100, intro: { keys: -100, weapons: -100, hp: -100 },
    mode: "TDM", clock: 111, clockShown: "", clockPrev: "", clockAt: -9, kickAt: -9, overtime: false, otAt: -9, ot: 0,
    score: { lime: 75, pink: 75 }, scorePrev: { lime: 75, pink: 75 }, scoreAt: { lime: -9, pink: -9 }, lead: null, leadE: { lime: new K.Ease(0, 0.3, 0.3), pink: new K.Ease(0, 0.3, 0.3) },
    players, top: null, firstName: null, trophyFrom: null, trophyAt: -9, announce1st: true, last1stAt: -99,
    tag: { kills: 19, streak: 2, killsPrev: 19, streakPrev: 2, killAt: -9, streakAt: -9, mileAt: -9, lostAt: -9, lostFrom: 0 },
    annA: { cur: null, queue: [] }, annB: { cur: null, queue: [] },
    coins: { group: null, hist: [], balance: 100460, shownFrom: 100460, countAt: -9, countDur: 0.5, inAt: -100, outAt: -100, lastChange: -100, pending: 0, flying: [] },
    abil: {
      x: { coolFrom: -100, coolDur: 10, readyAt: -9, usedAt: -9, refuseAt: -9, pressAt: -9, numAt: -9, numShown: 0, readyFired: true, banner: true },
      g: { coolFrom: -100, coolDur: 10, readyAt: -9, usedAt: -9, refuseAt: -9, pressAt: -9, numAt: -9, numShown: 0, readyFired: true, banner: true },
      z: { coolFrom: -100, coolDur: 0, readyAt: -9, refuseAt: -9, pressAt: -9, numAt: -9, numShown: 0 },
    },
    feed: [],
    hp: { v: 1, shown: 1, trail: 1, hold: 0 },
    ink: { level: 1, shown: 1, rounds: 30, mag: 30, firing: false, fireEvery: 0.1, nextShot: 0, refillAt: 1e9, nextRound: 0, roundEvery: 1.6 / 30, alpha: 0, usedAt: -9 },
    xh: XH ? XH.create({ style: "Rifle", mag: 30, ink: [162, 240, 12] }) : null,
    fx: [], cam: null, cap: [], events: [], ei: 0, seed: 11,
    // 2026-10-27 edit (Figma NewPolishedGameplay): the XP Feed replaces the coin line and NewCrossHair the crosshair rig
    polish: false, later: [],
    xp: { lines: [], seq: 0, lastAt: -100 },
    nx: { landAt: -100, base: 1, kick: 0, cls: "Rifle", nextCls: null, switchAt: -9, shotAt: -9, hitAt: -9, headAt: -9, killAt: -9,
      adsOn: false, ads: new K.Ease(0, 0.15, 0.15), hostileOn: false, hostile: 0, squidOn: false, squid: 0, diveAt: -9, side: 0, tilt: 0 },
  };
}
const P = (name) => G.players.find((p) => p.name === name);
const me = () => G.players.find((p) => p.me);
// a coin line's reason with any player's name in that player's team ink ("Splatted <Name>!"; user, 10-21)
function namesTinted(s) {
  const names = G.players.map((p) => p.name).sort((a, b) => b.length - a.length);
  const re = new RegExp(`(${names.map((n) => n.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")).join("|")})`);
  return s.split(re).map((part, i) => (i % 2 ? tint(part, TEAM[P(part).team].text) : esc(part))).join("");
}

// ------------------------------------------------------------------ the ranking (D6: the TAB board's order; top 10, you as the 10th when lower)
function ranking() {
  const all = G.players.slice().sort((a, b) => b.kills - a.kills || a.deaths - b.deaths || a.name.localeCompare(b.name));
  all.forEach((p, i) => (p.place = i + 1));
  const m = all.find((p) => p.me), N = G.phone ? 6 : 10; // phones: the top 5 + you (D29)
  let shown = all.slice(0, N);
  if (m && m.place > N) shown = all.slice(0, N - 1).concat([m]);
  return shown;
}
function relayout(instant) {
  const shown = ranking(), n = shown.length;
  const first = shown[0];
  for (const p of G.players) {
    const k = shown.indexOf(p) + 1;
    const text = k === 0 ? p.rankText : k === 1 ? "1st" : ordinal(p.place);
    if (k !== p.slot) {
      p.prevSlot = p.slot; p.slotAt = G.t;
      if (k > 0 && p.slot === 0) { p.shownAt = G.t; p.hideAt = -9; p.x.set(slotX(k, n)); }
      if (k === 0 && p.slot > 0) p.hideAt = G.t;
      p.slot = k;
    }
    if (k > 0) p.x.target = slotX(k, n);
    if (text !== p.rankText) { p.prevRank = p.rankText; p.rankText = text; p.rankAt = G.t; }
    p.size.target = k === 1 ? 136 : 118;
    if (instant) { if (k > 0) p.x.set(slotX(k, n)); p.size.v = p.size.target; p.rankAt = -9; p.slotAt = -9; p.shownAt = -9; }
  }
  if (first && first.name !== G.firstName) {
    const was = G.firstName; G.firstName = first.name;
    if (was && !instant) {
      const old = P(was);
      G.trophyFrom = { x: old.x.x - 32.5, y: CARD_Y - 32 }; G.trophyAt = G.t;
      if (G.announce1st && G.t - G.last1stAt > 6) { G.last1stAt = G.t; annPush({ kind: "first", name: first.name, team: first.team, prio: 2 }); }
    }
  }
}

// ------------------------------------------------------------------ actions (the demos call these)
const A = {
  intro(at) { G.introAt = at; },
  setClock(s) { G.clock = s; G.clockJump = true; },
  setMode(m) { G.mode = m; },
  scores(l, p) { G.score = { lime: l, pink: p }; G.scorePrev = { lime: l, pink: p }; },
  kills(map) { for (const [n, k] of Object.entries(map)) { const p = P(n); p.kills = k[0]; p.deaths = k[1] || 0; p.streak = k[2] || 0; } relayout(true); },
  score(team, n = 1) { G.scorePrev[team] = G.score[team]; G.score[team] += n; G.scoreAt[team] = G.t; burstPoints(team); },
  kill(by, victim, o = {}) {
    const k = P(by), v = P(victim);
    k.kills += 1; k.killAt = G.t; k.streak += 1;
    v.deaths += 1; v.alive = false; v.deadAt = G.t;
    const lost = v.streak; v.streak = 0;
    if (k.slot > 0) sprayCard(k);
    if (o.score !== false && G.mode === "TDM") A.score(k.team);
    if (o.feed !== false) addRow(by, victim);
    if (k.me) { const T = G.tag; T.killsPrev = T.kills; T.kills += 1; T.killAt = G.t; T.streakPrev = T.streak; T.streak = k.streak; T.streakAt = G.t; if (k.streak % 5 === 0) T.mileAt = G.t; }
    if (v.me) { const T = G.tag; T.lostAt = G.t; T.lostFrom = T.streak; T.streakPrev = T.streak; T.streak = 0; }
    if (k.streak > 0 && k.streak % 5 === 0) annPush({ kind: "streak", name: k.name, team: k.team, n: k.streak, me: k.me, prio: k.me ? 3 : 2 });
    relayout(false);
    return lost;
  },
  back(name) { const p = P(name); p.alive = true; p.backAt = G.t; },
  flag(team, text) { annPush({ kind: "flag", team, text, prio: 4 }); },
  reward(amount, reason, bonus) { coinReward(amount, reason, !!bonus); },
  // a lock (SpecialLockedUntil / GrenadeLockedUntil): from = when it started, dur = its length (10 s in game; the videos may shorten it)
  lock(key, from, dur) { const a = G.abil[key]; a.coolFrom = from; a.coolDur = dur; a.readyFired = false; },
  use(key, dur) {
    const a = G.abil[key];
    a.pressAt = G.t; // every press gives the slot its small press (live)
    if (key === "z" || G.t < a.coolFrom + a.coolDur) { a.refuseAt = G.t; return; } // SOON, or pressed while locked: refused (live)
    a.usedAt = G.t; A.lock(key, G.t, dur || 10);
  },
  fire(on, every) { G.ink.firing = on; if (every) G.ink.fireEvery = every; G.ink.nextShot = G.t; },
  meHit(amount) { const h = G.hp; h.v = clamp(h.v - amount, 0, 1); h.hold = G.t + 0.35; },
  heal() { G.hp.v = 1; },
  select(i) {
    WP.A.select(G.t, i);
    const N = G.nx, cls = SLOT_CLASS[i];
    if (G.polish && cls && cls !== (N.nextCls || N.cls)) { N.switchAt = G.t; N.nextCls = cls; }
  },
  pad(on) { WP.A.pad(G.t, on); },
  // 2026-10-27 edit: the NewCrossHair and the XP Feed (G.polish)
  nxLand(at) { G.nx.landAt = at; },
  hit(head) { const N = G.nx; N.hitAt = G.t; if (head) { N.headAt = G.t; sparkle(978, 522, { size: 10 }); } },
  hostile(on) { G.nx.hostileOn = on; },
  ads(on) { G.nx.adsOn = on; },
  squid(on) { const N = G.nx; N.squidOn = on; if (on) { N.kick += 0.27; N.diveAt = G.t; } else { N.side = 0; N.kick += 0.08; } },
  swim(side) { G.nx.side = side; },
  // your splat: the kill + the crosshair's splat + its XP lines (Kill, then Headshot / Dominating 0.18 s apart)
  splat(victim, o = {}) {
    A.kill("LiamBorn", victim, o); nxKill(!!o.head);
    xpPush("Kill", REWARD.splat);
    let d = 0;
    if (o.head) later((d += 0.18), () => xpPush("Headshot", REWARD.headshot));
    if (o.dom) later((d += 0.18), () => xpPush("Dominating", REWARD.dominating));
  },
  assist(by, victim) { A.kill(by, victim); later(0.12, () => xpPush("Assist", REWARD.assist)); },
};
function later(dt, fn) { G.later.push([G.t + dt, fn]); }

// ------------------------------------------------------------------ fx particles
function rngNext() { G.seed = (G.seed * 48271) % 2147483647; return G.seed / 2147483647; }
function spray(cx, cy, count, color, o = {}) {
  const list = K.drops(count, { Distance: o.dist || [0.5, 1.1], Size: o.size || [6, 12], Arc: o.arc, Direction: o.dir, Hold: o.hold || 0.25 }, Math.floor(rngNext() * 1e6) + 1);
  for (const d of list) G.fx.push({ type: "drop", at: G.t, cx, cy, d, radius: o.radius || 40, color, gravity: o.gravity == null ? 520 : o.gravity, ts: o.ts || 1.6 });
}
function drip(x, y, color, o = {}) { G.fx.push({ type: "drip", at: G.t + (o.delay || 0), x, y, color, len: o.len || 10 + 6 * rngNext(), r: o.r || 4 + 2 * rngNext(), fall: o.fall || 0.32 + 0.1 * rngNext() }); }
function ring(x, y, color, o = {}) { G.fx.push({ type: "ring", at: G.t + (o.delay || 0), x, y, color, r0: o.r0 || 20, r1: o.r1 || 60, dur: o.dur || 0.4, w: o.w || 5 }); }
function sparkle(x, y, o = {}) { G.fx.push({ type: "spark", at: G.t + (o.delay || 0), x, y, size: o.size || 14 }); }
function renderFx(t) {
  let s = "";
  G.fx = G.fx.filter((p) => t - p.at < 2.5);
  for (const p of G.fx) {
    const pt = t - p.at;
    if (pt < 0) continue;
    if (p.type === "drop") {
      const q = K.drop(pt, p.d, p.radius, { Drag: 9, Start: 0.3, Fade: 0.25 }, p.ts);
      if (!q) continue;
      const y = p.cy + q.y + p.gravity * pt * pt * 0.5;
      s += `<ellipse cx="${f2(p.cx + q.x)}" cy="${f2(y)}" rx="${f2(q.w / 2)}" ry="${f2(q.h / 2)}" transform="rotate(${f2(q.rot)} ${f2(p.cx + q.x)} ${f2(y)})" fill="${p.color}" stroke="#0a0712" stroke-width="1.4" opacity="${q.a.toFixed(3)}"/>`;
    } else if (p.type === "drip") {
      const grow = 0.28;
      if (pt < grow) {
        const u = outCubic(pt / grow), L = p.len * u, r = p.r * (0.5 + 0.5 * u), w0 = p.r * 0.55, yb = p.y + L;
        s += `<path d="M ${f2(p.x - w0)} ${f2(p.y)} C ${f2(p.x - w0)} ${f2(p.y + L * 0.45)} ${f2(p.x - r)} ${f2(yb - r)} ${f2(p.x - r)} ${f2(yb)} A ${f2(r)} ${f2(r)} 0 0 0 ${f2(p.x + r)} ${f2(yb)} C ${f2(p.x + r)} ${f2(yb - r)} ${f2(p.x + w0)} ${f2(p.y + L * 0.45)} ${f2(p.x + w0)} ${f2(p.y)} Z" fill="${p.color}" stroke="#0a0712" stroke-width="1.3"/>`;
      } else {
        const ft = pt - grow;
        if (ft > p.fall + 0.2) continue;
        const neck = Math.max(0, 1 - ft / 0.12), L = p.len * neck * 0.6;
        if (L > 0.5) s += `<path d="M ${f2(p.x - p.r * 0.45)} ${f2(p.y)} Q ${f2(p.x)} ${f2(p.y + L * 1.6)} ${f2(p.x + p.r * 0.45)} ${f2(p.y)} Z" fill="${p.color}" stroke="#0a0712" stroke-width="1.1"/>`;
        const y = p.y + p.len + 40 * ft + 900 * ft * ft, a = ft < p.fall ? 1 : 1 - (ft - p.fall) / 0.2;
        const st = 1 + Math.min(1.2, ft * 3);
        s += `<ellipse cx="${f2(p.x)}" cy="${f2(y)}" rx="${f2(p.r / Math.sqrt(st))}" ry="${f2(p.r * st)}" fill="${p.color}" stroke="#0a0712" stroke-width="1.2" opacity="${a.toFixed(3)}"/>`;
      }
    } else if (p.type === "ring") {
      const u = pt / p.dur; if (u >= 1) continue;
      s += `<circle cx="${f2(p.x)}" cy="${f2(p.y)}" r="${f2(lerp(p.r0, p.r1, outCubic(u)))}" fill="none" stroke="${p.color}" stroke-width="${f2(p.w * (1 - 0.6 * u))}" opacity="${(0.95 * (1 - u * u)).toFixed(3)}"/>`;
    } else if (p.type === "spark") {
      const u = pt / 0.45; if (u >= 1) continue;
      const k = p.size * Math.sin(Math.PI * u), r = 40 * u;
      s += `<path transform="translate(${f2(p.x)} ${f2(p.y)}) rotate(${f2(r)})" d="M 0 ${f2(-k)} Q ${f2(k * 0.16)} ${f2(-k * 0.16)} ${f2(k)} 0 Q ${f2(k * 0.16)} ${f2(k * 0.16)} 0 ${f2(k)} Q ${f2(-k * 0.16)} ${f2(k * 0.16)} ${f2(-k)} 0 Q ${f2(-k * 0.16)} ${f2(-k * 0.16)} 0 ${f2(-k)} Z" fill="#fff" opacity="${(1 - u * 0.4).toFixed(3)}"/>`;
    }
  }
  fxSvg.innerHTML = s;
}

// ------------------------------------------------------------------ points (S1-S4)
function burstPoints(team) {
  const [cx, cy] = team === "lime" ? tPt("top", 721.5, 88.5) : tPt("top", 1204.5, 90.5), c = { x: cx, y: cy };
  spray(c.x, c.y, 4, TEAM[team].ink, { dist: [0.9, 1.4], size: [13, 20], radius: 70, gravity: 380, hold: 0.3 });
  spray(c.x, c.y, 8, TEAM[team].light, { dist: [1.3, 2.0], size: [5, 9], radius: 70, gravity: 700, hold: 0.25 });
  const xs = team === "lime" ? [690, 735, 772] : [1170, 1215, 1250];
  xs.forEach((x, i) => { const [dx, dy] = tPt("top", x, team === "lime" ? 148 - i * 4 : 150 - i * 3); drip(dx, dy, TEAM[team].ink, { delay: 0.12 + i * 0.07, len: 9 + 4 * i }); });
}

// ------------------------------------------------------------------ roster card kill spray
function sprayCard(p) { const [x, y] = tPt("roster", p.x.x, CARD_Y - 6); spray(x, y, 4, TEAM[p.team].ink, { dist: [0.8, 1.3], size: [6, 10], radius: 46 * SC.roster, gravity: 600 }); }

// ------------------------------------------------------------------ announcements (N1-N8)
function annPush(m) {
  const L = G.annA;
  m.queuedAt = G.t;
  if (!L.cur && (!countdownOn() || m.kind === "flag")) { startAnn(m); return; }
  if (!L.cur) { L.queue.push(m); return; }
  if (m.prio >= L.cur.prio && G.t - L.cur.at > 0.8) { L.cur.exitAt = Math.min(L.cur.exitAt, G.t); L.queue.unshift(m); L.queue.sort((a, b) => b.prio - a.prio); return; }
  L.queue.push(m); L.queue.sort((a, b) => b.prio - a.prio); if (L.queue.length > 3) L.queue.length = 3;
}
function startAnn(m) {
  m.at = G.t; m.exitAt = G.t + (m.kind === "flag" ? 2.4 : 2.2);
  // one line in capitals, as drawn ("LIAMBORN IS ON A 5 KILL STREAK"), in the point-4 wording: splat, not kill. Its words:
  // [text, colour] (null = white): the name or team word in that team's ink, "your flag" in yours, the streak number and
  // "1st" in yellow (user, 10-21)
  const T = TEAM[m.team];
  const parts = m.kind === "flag" ? [[T.name, T.text], ...(" " + m.text).split(/(your flag)/i).filter(Boolean).map((w) => [w, /^your flag$/i.test(w) ? TEAM[MINE].text : null])]
    : m.kind === "streak" ? [[m.name, T.text], [" is on a ", null], [String(m.n), GOLD], [" Splat Streak", null]]
    : [[m.name, T.text], [" took ", null], ["1st", GOLD], ["!", null]];
  m.line = parts.map(([w]) => w).join("").toUpperCase();
  m.html = parts.map(([w, c]) => tint(w.toUpperCase(), c)).join("");
  // 24.4 px as drawn; a line wider than the bar (less 16 px a side) shrinks to 19.5 px, then the plate stretches
  const wAt = (px) => textW(m.line, px) + 0.54 * m.line.length, room = AN_BAR - 32;
  m.fs = 24.4; m.w = wAt(m.fs);
  if (m.w > room) { m.fs = Math.max(19.5, (24.4 * room) / m.w); m.w = wAt(m.fs); }
  m.stretch = Math.max(1, (m.w + 32) / AN_BAR);
  G.annA.cur = m;
}
function stepAnn(t) {
  const L = G.annA;
  if (countdownOn() && L.cur && L.cur.kind !== "flag" && L.cur.exitAt > t) L.cur.exitAt = t; // the countdown takes the lane
  if (L.cur && t > L.cur.exitAt + 0.42) L.cur = null;
  if (!L.cur && L.queue.length && (!countdownOn() || L.queue[0].kind === "flag")) { const nx = L.queue.shift(); if (t - nx.queuedAt < 5) startAnn(nx); }
  const B = G.annB;
  if (B.cur && t > B.cur.exitAt + 0.35) { B.cur = B.queue.shift() || null; if (B.cur) { B.cur.at = t; B.cur.exitAt = t + 1.7; } }
}
function abPush(m) { const L = G.annB; m.at = G.t; m.exitAt = G.t + 1.7; if (L.cur && G.t < L.cur.exitAt + 0.3) { L.cur.exitAt = Math.min(L.cur.exitAt, G.t); L.queue.push(m); } else L.cur = m; }
function renderAnn(t) {
  // lane A: the event line on the Figma Announcement plate. The plate and its words move as one, calmly (user, 10-21): a gentle
  // pop (x0.7 -> 1.04 -> 1), a small wiggle as it lands, the droplets nudging out from under it; on the way out it dries away
  // (shrinks 15 % and fades)
  const m = G.annA.cur;
  if (!m) { anA.style.opacity = 0; }
  else {
    const at = t - m.at, xt = t - m.exitAt;
    const l = K.land(at, PLATE_POP, 2.2, 1);
    const dry = xt > 0 ? K.dry(xt, 1.6) : { s: 1, a: 1 };
    const wg = wiggleCalm(at - 0.18);
    css(anA, { opacity: 1 });
    css(anPlate, { opacity: (l.a * dry.a).toFixed(3), transform: `rotate(${f2(wg.r)}deg) scale(${(l.s * dry.s * wg.sx).toFixed(4)}, ${(l.s * dry.s * wg.sy).toFixed(4)})` });
    css(anStretch, { transform: `scale(${m.stretch.toFixed(4)}, 1)` });
    AN_DROPS.forEach((d, i) => { const dt2 = at - 0.08 - i * 0.03, s2 = pop(dt2, 0.22, 0, 1.1), k2 = 1 - outCubic(u01(dt2, 0.22));
      css(d.e, { opacity: dt2 > 0 ? 1 : 0, transform: `translate(${f2((177 - d.x) * k2 * 0.3)}px, ${f2((49 - d.y) * k2 * 0.3)}px) scale(${s2.toFixed(4)})` }); });
    // the line rides on the plate, centred on its bar (which sits right of the plate's middle, as drawn); it only fades in
    if (anText._k !== m.html) { anText._k = m.html; anText.innerHTML = m.html; }
    const cx = AN_CX + (AN_TX - AN_CX) * m.stretch;
    css(anText, { left: f2(cx - m.w / 2) + "px", top: f2(AN_TY - 15) + "px", fontSize: f2(m.fs) + "px", opacity: u01(at - 0.06, 0.12).toFixed(3) });
  }
  // lane B: ability ready: the ability's icon in a dark circle, "<Ability> ready!" and its key cap on the coin line's goo plate
  const B = G.annB;
  const b = B.cur;
  if (!b) { abB.style.opacity = 0; }
  else {
    const at = t - b.at, xt = t - b.exitAt, a = AB[b.key];
    const cy = 452; // 20 px under the SpecialPrompt pill's spot (map §7), clear of the event line and the countdown ring
    const tw = textW(b.text, 26), cw = 45 + 10 + tw + 12 + 34;
    const stretch = Math.max(1, (cw + 36) / 296); // the plate's bar is 296 px; a longer line stretches it
    // the plate, icon, words and key move as one, calmly (user, 10-21): the same gentle pop and small wiggle as the
    // announcement, the droplets nudging out; on the way out it all dries away together. Only the plate stretches.
    const l = K.land(at, PLATE_POP, 2.2, 1);
    const dry = xt > 0 ? K.dry(xt, 1.6) : { s: 1, a: 1 };
    const wg = wiggleCalm(at - 0.18);
    css(abB, { opacity: 1 });
    css(abUnit, { opacity: (l.a * dry.a).toFixed(3), transform: `rotate(${f2(wg.r)}deg) scale(${(l.s * dry.s * wg.sx).toFixed(4)}, ${(l.s * dry.s * wg.sy).toFixed(4)})` });
    css(abPlate, { left: 960 - 177 + "px", top: cy - 49 + "px", transform: `scale(${stretch.toFixed(4)}, 1)` });
    AB_DROPS.forEach((d, i) => { const dt2 = at - 0.08 - i * 0.03, s2 = pop(dt2, 0.22, 0, 1.1), k2 = 1 - outCubic(u01(dt2, 0.22));
      css(d.e, { opacity: dt2 > 0 ? 1 : 0, transform: `translate(${f2((177 - d.x) * k2 * 0.3)}px, ${f2((49 - d.y) * k2 * 0.3)}px) scale(${s2.toFixed(4)})` }); });
    // the row, centred on the plate's bar: the icon and key make a small pop, the words fade in (no spin, no slide)
    const x0 = 965 - cw / 2;
    if (abIconImg.getAttribute("src") !== a.pic) abIconImg.src = a.pic;
    // the ability's rarity colours it (user, 10-21): a ring in the tier's ink round the icon, its name in the tier's gradient
    css(abIcon, { left: x0 + "px", top: cy - 22.5 + "px", opacity: u01(at - 0.04, 0.1).toFixed(3), boxShadow: `0 0 0 2.5px ${RARITY[a.tier].ink}, 0 0 0 4.5px #0a0712`,
      transform: `scale(${pop(at - 0.04, 0.22, 0.85, 1.05).toFixed(4)})` });
    if (abText._k !== b.text) { abText._k = b.text; abText.innerHTML = rarityWord(a.name, a.tier) + esc(b.text.slice(a.name.length)); }
    css(abText, { left: x0 + 55 + "px", top: cy - 14 + "px", opacity: u01(at - 0.08, 0.12).toFixed(3) });
    abKey.firstChild.textContent = a.key;
    css(abKey, { left: x0 + 55 + tw + 12 + "px", top: cy - 18 + "px", opacity: u01(at - 0.12, 0.1).toFixed(3), transform: `scale(${pop(at - 0.12, 0.2, 0.85, 1.05).toFixed(4)})` });
  }
}

// ------------------------------------------------------------------ coin feed (M1-M7) + currency (B1-B5)
function coinReward(amount, reason, bonus) {
  const C = G.coins, t = G.t;
  if (!bonus || !C.group || t - C.group.lastAt > 1.2) {
    if (C.group) { C.hist.unshift({ amount: C.group.total, reason: C.group.reason, at: t }); C.hist = C.hist.slice(0, 2); }
    C.group = { at: t, reason, base: amount, total: amount, shown: 0, from: 0, countAt: t + 0.06, bonuses: [], lastAt: t, leaveAt: t + 3, gone: false };
  } else {
    const g = C.group;
    g.bonuses.unshift({ amount, reason, at: t });
    if (g.bonuses.length > 4) g.bonuses.length = 4;
    g.from = g.total; g.total += amount; g.countAt = t; g.lastAt = t; g.leaveAt = t + 3; g.pulseAt = t;
  }
  // coins fly from the line's coin to the pill; the pill counts when they land
  const n = clamp(Math.round(amount / 4), 3, 6);
  const [fx, fy] = bonus ? tPt("coins", 900, 690 + CF_DY) : tPt("coins", 838, 699 + CF_DY);
  for (let i = 0; i < n; i++) C.flying.push({ at: t + 0.15 + i * 0.06, from: { x: fx, y: fy }, amount: i === n - 1 ? amount : 0, i });
  C.pending += amount;
}
function stepCoins(dt) {
  const C = G.coins, t = G.t;
  for (const f of C.flying) {
    if (!f.landed && t - f.at >= 0.55) {
      f.landed = true;
      if (f.amount) { C.shownFrom = shownBalance(t); C.balance += f.amount; C.pending -= f.amount; C.countAt = t; C.lastChange = t; }
      C.bumpAt = t;
      if (C.inAt < 0 || t > C.outAt) { if (!(t < C.outAt + 0.1 && t > C.inAt)) { C.inAt = t - 0.3; } }
    }
  }
  C.flying = C.flying.filter((f) => t - f.at < 0.7);
  // the pill arrives when the first coins are on their way, and leaves 3.5 s after the last change
  const wantIn = C.flying.length > 0 || t - C.lastChange < 3.5 + 0.5;
  if (wantIn && (C.inAt < 0 || C.outAt > C.inAt)) { C.inAt = t; C.outAt = -100; }
  if (!wantIn && C.inAt > 0 && C.outAt < C.inAt) C.outAt = t;
  const g = C.group;
  if (g && !g.gone && t > g.leaveAt + 0.9) { g.gone = true; C.hist = []; C.group = null; }
}
const shownBalance = (t) => { const C = G.coins, u = outCubic(u01(t - C.countAt, C.countDur)); return lerp(C.shownFrom, C.balance, u); };
function layoutRow(r, x0c, cy, coin, amtPx, rsnPx, amt, rsn, gap) {
  r.amt.textContent = amt;
  if (r.rsn._k !== rsn) { r.rsn._k = rsn; r.rsn.innerHTML = namesTinted(rsn); }
  const wa = textW(amt, amtPx), wr = textW(rsn, rsnPx), w = coin + 3 + wa + gap + wr, left = x0c - w / 2;
  css(r.c, { left: 0, top: (40 - coin) / 2 + "px", width: coin + "px", height: coin + "px" });
  css(r.amt, { left: coin + 3 + "px", top: 20 - amtPx * 0.52 + "px", fontSize: amtPx + "px" });
  css(r.rsn, { left: coin + 3 + wa + gap + "px", top: 20 - rsnPx * 0.5 + "px", fontSize: rsnPx + "px" });
  css(r.e, { left: left + "px", top: cy - 20 + "px", width: w + "px" });
  return { left, w, amtX: left + coin + 3, wa };
}
function renderCoins(t) {
  const C = G.coins, g = C.group;
  // the main line on its goo plate
  if (!g) { cfUnit.style.opacity = 0; for (const r of bonusRows) r.e.style.opacity = 0; }
  else {
    const at = t - g.at, lt = t - g.leaveAt;
    const shown = Math.round(lerp(g.from, g.total, outCubic(u01(t - g.countAt, 0.28))));
    // M1, calmed (user, 10-21): the plate and its line move as one: a gentle pop, a small wiggle as it lands, the droplets
    // nudging out; a bonus pulses them together; M4: they dry away together
    const l = K.land(at, PLATE_POP, 2.2, 1);
    const dry = lt > 0.45 ? K.dry(lt - 0.45, 1.6) : { s: 1, a: 1 };
    const pulse = bump(t - (g.pulseAt || -9), 0.24, 1.05);
    const wg = wiggleCalm(at - 0.18), s = l.s * dry.s * pulse;
    css(cfUnit, { opacity: (l.a * dry.a).toFixed(3), transform: `rotate(${f2(wg.r)}deg) scale(${(s * wg.sx).toFixed(4)}, ${(s * wg.sy).toFixed(4)})` });
    DROPS.forEach((d, i) => { const dt2 = at - 0.08 - i * 0.03, s2 = pop(dt2, 0.22, 0, 1.1), k = 1 - outCubic(u01(dt2, 0.22));
      css(d.e, { opacity: dt2 > 0 ? 1 : 0, transform: `translate(${f2((177 - d.x) * k * 0.3)}px, ${f2((49 - d.y) * k * 0.3)}px) scale(${s2.toFixed(4)})` }); });
    // no drips on the coin line (user, 2026-10-21: "Remove the dripping effects")
    // the line rides on the plate: it fades in, the coin makes a small pop (no spin), the reason fades in (no slide)
    const ro = layoutRow(mainRow, 952, 698.5 + CF_DY, 45, 38.7, 24.4, comma(shown), g.reason, 22);
    const it = at - 0.06, ia = u01(it, 0.1);
    mainRow.e.style.opacity = ia.toFixed(3);
    mainRow.c.style.transform = `scale(${pop(it, 0.22, 0.85, 1.05).toFixed(4)})`;
    mainRow.rsn.style.opacity = u01(it - 0.04, 0.12).toFixed(3);
    // the ink smear behind the number while it counts (the video's motion-blurred currency mark)
    const ct = t - g.countAt, sm = ct > 0 && ct < 0.3 ? 1 - ct / 0.3 : 0;
    css(smearE, { left: ro.amtX - 70 + "px", top: 698.5 + CF_DY - 8 + "px", width: ro.wa + 60 + "px", opacity: (sm * 0.85 * ia).toFixed(3) });
    mainRow.amt.style.transform = `scale(${bump(ct, 0.26, 1.08).toFixed(4)})`;
    // M2: bonus lines drop in on top of the bonus stack; older ones step down; M4: they leave bottom-up
    bonusRows.forEach((r, i) => {
      const b = G.phone ? null : g.bonuses[i]; // phones: the main line only (D29)
      if (!b) { r.e.style.opacity = 0; return; }
      const bt = t - b.at, rowY = 732 + CF_DY + 13 + i * 35.5;
      const enter = outCubic(u01(bt, 0.22)), prevY = rowY - 35.5;
      const y = i === 0 ? lerp(rowY - 14, rowY, enter) : lerp(prevY, rowY, outCubic(u01(t - g.bonuses[0].at, 0.25)));
      layoutRow(r, 962, y, 32, 26.8, 16.4, comma(b.amount), b.reason, 18);
      const leave = lt > 0 ? u01(lt - (g.bonuses.length - 1 - i) * 0.12, 0.15) : 0;
      r.e.style.opacity = (u01(bt, 0.12) * (1 - leave)).toFixed(3);
      r.e.style.transform = `scale(${(i === 0 ? pop(bt, 0.26, 0.5, 1.15) : 1).toFixed(4)})`; r.e.style.transformOrigin = "50% 50%";
      r.c.style.transform = `rotateY(${f2(360 * (1 - outCubic(u01(bt, 0.35))))}deg)`;
    });
  }
  // M3: the previous groups shrink into history lines (42 % / 22 %, as drawn)
  histRows.forEach((r, i) => {
    const h = G.phone ? null : C.hist[i];
    if (!h) { r.e.style.opacity = 0; return; }
    const ht = t - h.at, nb = g ? g.bonuses.length : 0, baseY = 732 + CF_DY + 13 + nb * 35.5 + 4;
    const y = baseY + i * 36;
    layoutRow(r, 962, y, i === 0 ? 37 : 34, i === 0 ? 30.4 : 28.1, 17, comma(h.amount), h.reason, 18);
    const target = i === 0 ? 0.42 : 0.22, enter = outCubic(u01(ht, 0.25));
    const leave = g && t > g.leaveAt ? u01(t - g.leaveAt - 0.5, 0.4) : 0;
    r.e.style.opacity = (lerp(1, target, enter) * (1 - leave)).toFixed(3);
    r.e.style.transform = `translateY(${f2(lerp(-30, 0, enter))}px) scale(${lerp(1.4, 1, enter).toFixed(4)})`; r.e.style.transformOrigin = "50% 50%";
  });
  // the flying coins (M5)
  let k = 0;
  for (const f of C.flying) {
    const u = (t - f.at) / 0.55, img = coinPool[k++];
    if (!img) break;
    if (u < 0 || u >= 1) { img.style.display = "none"; continue; }
    const e = inOutSine(u), [tx, ty] = tPt("cur", 1649.5, 539.5), to = { x: tx, y: ty };
    const x = lerp(f.from.x, to.x, e), y = lerp(f.from.y, to.y, e) - 150 * Math.sin(Math.PI * u) - 10 * (f.i % 3);
    const s = lerp(0.8, 1.3, u);
    css(img, { display: "", left: x - 15 + "px", top: y - 15 + "px", transform: `scale(${s.toFixed(3)}) rotateY(${f2(u * 540)}deg)`, opacity: (u < 0.1 ? u / 0.1 : 1).toFixed(3) });
  }
  for (; k < coinPool.length; k++) coinPool[k].style.display = "none";
  // the currency pill (B1-B5): hidden until coins are paid; slides in, counts in yellow, leaves 3.5 s after
  const it = t - C.inAt, ot = C.outAt > 0 ? t - C.outAt : -1;
  let dx = 320;
  if (C.inAt > 0) dx = 320 * (1 - outBack(u01(it, 0.4), 1.3));
  if (ot > 0) dx = 320 * inBack(u01(ot, 0.35), 1.4);
  curE.style.transform = `translateX(${f2(dx)}px) scale(${SC.cur})`;
  const bal = shownBalance(t), counting = t - C.countAt < C.countDur;
  curAmt.textContent = comma(bal);
  const endPop = bump(t - C.countAt - C.countDur, 0.25, 1.12);
  css(curAmt, { color: counting ? GOLD : "#fff", transform: `scale(${endPop.toFixed(4)})` });
  css(curCoin, { transform: `scale(${bump(t - (C.bumpAt || -9), 0.22, 1.18).toFixed(4)}) rotateY(${f2(counting ? (t - C.countAt) * 720 : 0)}deg)` });
  const sh = (t - C.inAt - 0.25) / 0.45;
  if (sh > 0 && sh < 1) { curShine.setAttribute("opacity", (0.35 * Math.sin(Math.PI * sh)).toFixed(3)); curShine.setAttribute("x", f2(lerp(-60, 260, sh))); } else curShine.setAttribute("opacity", 0);
}

// ------------------------------------------------------------------ kill feed rows (F1-F5)
let stripSeq = 0;
function addRow(by, victim) {
  const k = P(by), v = P(victim);
  const mine = k.me, died = v.me;
  const row = el("div", "krow f", feedE);
  const wK = textW(by, FEED_FONT), wV = textW(victim, FEED_FONT);
  const w = 18 + wK + 7 + 13.2 + 9 + wV + 18;
  const strip = sv("svg", { class: "strip", viewBox: `0 0 ${w.toFixed(1)} 30.72`, width: w.toFixed(1) }, row);
  const path = roundPoly([[12.48, 0], [w, 0], [w - 12.48, 30.72], [0, 30.72]], PANEL_R), cid = "kc" + (++stripSeq);
  sv("path", { d: path, fill: mine ? "url(#kGold)" : died ? "url(#kRed)" : "rgba(8,8,11,0.88)", stroke: "#000", "stroke-width": 1 }, strip);
  sv("path", { d: path, fill: "url(#kGloss)" }, strip);
  const nameColor = (p) => (mine ? "#1d1230" : died ? "#ffffff" : p.me ? GOLD : TEAM[p.team].feed);
  const ks = el("span", "kn", row, by); css(ks, { left: "18px", color: nameColor(k), webkitTextStroke: mine ? "0" : "3px rgba(0,0,0,0.55)", fontStyle: k.me && !mine ? "italic" : "" });
  const arr = sv("svg", { class: "arr", viewBox: "0 0 13.23 7.68" }, row); arr.style.left = 18 + wK + 7 + "px";
  sv("path", { d: ARROW_D, fill: mine ? "#1d1230" : died ? "#fff" : "#38d9ff" }, arr);
  const vs = el("span", "kn", row, victim); css(vs, { left: 18 + wK + 7 + 13.2 + 9 + "px", color: nameColor(v), webkitTextStroke: mine ? "0" : "3px rgba(0,0,0,0.55)" });
  sv("clipPath", { id: cid }, strip).appendChild(sv("path", { d: path }));
  const shineE = sv("rect", { x: -70, y: 0, width: 70, height: 30.72, fill: "url(#kShine)", opacity: 0 }, sv("g", { "clip-path": `url(#${cid})` }, strip));
  if (mine) strip.style.filter = "drop-shadow(0 0 6px rgba(255,200,60,0.7))";
  css(row, { width: w + "px", left: FEED_X + "px", top: FEED_BOTTOM + "px" });
  G.feed.unshift({ e: row, strip, parts: [{ e: ks, at: 0.06, kind: "slide" }, { e: arr, at: 0.12, kind: "pop" }, { e: vs, at: 0.18, kind: "stamp" }], w, at: G.t, exitAt: G.t + FEED_LIFE,
    y: new K.Spring(FEED_BOTTOM + 10, 260, 32), shineE, special: mine || died });
  G.feed.forEach((r, i) => { r.y.target = FEED_BOTTOM - i * FEED_STEP; if (i >= FEED_MAX && r.exitAt > G.t) r.exitAt = G.t; });
  G.feed[0].y.set(FEED_BOTTOM);
}
function renderFeed(t) {
  for (const r of G.feed) {
    const et = t - r.at, xt = t - r.exitAt;
    const wipe = outCubic(u01(et, 0.2));
    r.strip.style.clipPath = `inset(0 ${(r.w * (1 - wipe)).toFixed(1)}px 0 0)`;
    const out = xt > 0 ? outCubic(u01(xt, 0.3)) : 0;
    const sp = r.special ? bump(et - 0.2, 0.22, 1.08) : 1;
    css(r.e, { top: r.y.x.toFixed(2) + "px", opacity: (1 - out).toFixed(3), transform: `translateX(${f2(-44 * out)}px) scale(${sp.toFixed(4)})`, transformOrigin: "0 50%" });
    for (const p of r.parts) {
      const pt = et - p.at;
      if (p.kind === "slide") css(p.e, { opacity: fade(pt, 0.12), transform: `translateX(${f2(-24 * (1 - outCubic(u01(pt, 0.2))))}px)` });
      else if (p.kind === "pop") css(p.e, { opacity: pt > 0 ? 1 : 0, transform: `scale(${pop(pt, 0.26, 0, 1.3).toFixed(4)})` });
      else css(p.e, { opacity: fade(pt, 0.06), transform: `scale(${(pt <= 0 ? 1.35 : lerp(1.35, 1, outCubic(u01(pt, 0.14)))).toFixed(4)})`, transformOrigin: "0 50%" });
    }
    { const u = (et - 0.12) / 0.55; if (u > 0 && u < 1) { r.shineE.setAttribute("x", lerp(-70, r.w, u).toFixed(1)); r.shineE.setAttribute("opacity", Math.sin(Math.PI * u).toFixed(3)); } else r.shineE.setAttribute("opacity", 0); }
  }
}

// ------------------------------------------------------------------ simulation
function step(dt) {
  G.t += dt;
  const t = G.t;
  WP.step(dt);
  while (G.ei < G.events.length && G.events[G.ei][0] <= t + 1e-9) { G.events[G.ei][1](); G.ei++; }
  if (G.later.length) { const due = G.later.filter((e) => e[0] <= t + 1e-9); if (due.length) { G.later = G.later.filter((e) => e[0] > t + 1e-9); due.forEach((e) => e[1]()); } }
  // clock (white; yellow from 1:00, red from 0:10 with the live kicks; overtime counts up)
  if (G.overtime) G.ot += dt; else G.clock = Math.max(0, G.clock - dt);
  const sec = Math.ceil(G.clock - 1e-6);
  const text = G.overtime ? `+${Math.floor(G.ot / 60)}:${String(Math.floor(G.ot) % 60).padStart(2, "0")}` : mmss(G.clock);
  if (text !== G.clockShown) {
    const first = !G.clockShown || G.clockJump;
    G.clockPrev = first ? text : G.clockShown; G.clockShown = text; G.clockAt = first ? -9 : t; G.clockJump = false;
    if (!first && !G.overtime && sec > 0 && (sec <= 10 || sec === 60 || sec === 30)) G.kickAt = t;
  }
  if (!G.overtime && G.clock <= 0 && G.score.lime === G.score.pink && G.otAllowed) { G.overtime = true; G.otAt = t; G.ot = 0; G.clockJump = true; }
  // lead (the leading Points splat swells and breathes; D8)
  const lead = G.score.lime === G.score.pink ? null : G.score.lime > G.score.pink ? "lime" : "pink";
  if (lead !== G.lead) { G.lead = lead; }
  G.leadE.lime.target = lead === "lime" ? 1 : 0; G.leadE.pink.target = lead === "pink" ? 1 : 0;
  G.leadE.lime.step(dt); G.leadE.pink.step(dt);
  // roster springs
  for (const p of G.players) { p.x.step(dt); p.size.step(dt); }
  // abilities: a lock ending = ready (live ReadyAt): flash, pop, ink ring, and the ready banner (N8)
  for (const key of ["x", "g"]) {
    const a = G.abil[key];
    if (!a.readyFired && t >= a.coolFrom + a.coolDur) { a.readyFired = true; a.readyAt = t; if (a.banner) abPush({ key, text: `${AB[key].name} ready!` }); }
  }
  stepCoins(dt);
  stepAnn(t);
  // ink (context only: the live arc drains as you shoot and tops up)
  const k = G.ink;
  if (k.firing && t >= k.nextShot) { if (k.rounds >= 1) { k.rounds -= 1; k.usedAt = t; k.refillAt = t + 0.5; if (G.xh) G.xh.event({ type: "shot" }); if (G.polish) nxShot(); } k.nextShot = t + k.fireEvery; }
  if (!k.firing && t >= k.refillAt && k.rounds < k.mag && t >= k.nextRound) { k.rounds += 1; k.nextRound = t + k.roundEvery; k.usedAt = t; }
  k.level = k.rounds / k.mag; k.shown += (k.level - k.shown) * (1 - Math.exp(-dt / 0.035));
  const want = k.firing || t - k.usedAt < 2 || k.level < 0.999;
  k.alpha = want ? Math.min(1, k.alpha + dt / 0.18) : Math.max(0, k.alpha - dt / 0.45);
  if (G.xh) G.xh.step(dt, { spread: k.firing ? 2.2 : 0, squid: false, swim: 1, lateral: 0, yawRate: 0, sideBy: "move", hostile: false, inkMode: true, ink: k.level });
  // HP
  const h = G.hp; h.shown = h.v; if (h.trail < h.v) h.trail = h.v; else if (t >= h.hold) h.trail = Math.max(h.v, h.trail - 1.3 * dt);
  for (const r of G.feed) r.y.step(dt);
  G.feed = G.feed.filter((r) => { if (t > r.exitAt + 0.35) { r.e.remove(); return false; } return true; });
  stepXp(dt); stepNx(dt);
}

// ------------------------------------------------------------------ render
function render() {
  const t = G.t;
  applyPhone(!!G.phone);
  if (G.phone) view.style.transform = `translate(${f2(PHONE_LEFT)}px, ${f2(PHONE_TOP)}px) scale(${PHONE_FIT.toFixed(4)})`;
  else if (G.cam) {
    const c = camAt(t), s = c.s, cx = clamp(c.cx, 960 / s, 1920 - 960 / s), cy = clamp(c.cy, 540 / s, 1080 - 540 / s);
    view.style.transform = `translate(${f2(960 - cx * s)}px, ${f2(540 - cy * s)}px) scale(${s.toFixed(4)})`;
  } else view.style.transform = "";
  const cap = G.cap.find((c) => t >= c[0] && t < c[1]);
  capE.style.top = (DEMOS[G.demo].capTop || 940) + "px";
  if (cap) { capE.innerHTML = cap[2]; capE.style.opacity = Math.min(1, (t - cap[0]) / 0.2, (cap[1] - t) / 0.2).toFixed(3); } else capE.style.opacity = 0;
  renderMap(t); renderTimer(t); renderPoints(t); renderRoster(t); renderTag(t);
  renderFeed(t); renderAbilities(t); WP.render(t); renderKeys(t); renderCoins(t); renderAnn(t); renderCountdown(t); renderFx(t); renderInk(t); renderXp(t); renderNx(t);
  const h = G.hp, hi = t - G.intro.hp;
  hpFill.style.width = (395 * h.shown).toFixed(1) + "px"; hpTrail.style.width = (395 * h.trail).toFixed(1) + "px";
  hpTxt.textContent = `${Math.round(200 * h.v)} / 200`;
  hpE.style.opacity = fade(hi, 0.2); hpE.style.transform = `translateX(${f2(-40 * (1 - outCubic(u01(hi, 0.35))))}px)`;
}

function renderMap(t) {
  const it = t - G.introAt - 0.25;
  const s = pop(it, 0.4, 0.7, 1.06);
  const mo = G.polish && !G.phone ? 40 : 0; // the live map sits 40 px lower than the Figma spot (10-21 fix: clears Roblox's top-left buttons)
  css(mmE, { opacity: it > 0 ? 1 : 0, transform: `translateY(${mo}px) scale(${s.toFixed(4)})` });
  const sw = clamp(it / 0.5, 0, 1);
  mapImg.style.clipPath = sw >= 1 ? "" : `polygon(50% 50%, 50% -40%, ${sweepPoly(sw)})`;
  const pt = it - 0.25, dx = pt <= 0 ? -60 : -60 * (1 - outBack(u01(pt, 0.3)));
  css(mpE, { opacity: u01(pt, 0.1).toFixed(3), transform: `translate(${f2(dx)}px, ${mo}px)` });
}
function sweepPoly(u) { // clockwise reveal from 12 o'clock
  const pts = []; const n = 24;
  for (let i = 0; i <= n; i++) { const a = -Math.PI / 2 + 2 * Math.PI * u * (i / n); pts.push(`${(50 + 90 * Math.cos(a)).toFixed(1)}% ${(50 + 90 * Math.sin(a)).toFixed(1)}%`); }
  return pts.join(", ");
}

function renderTimer(t) {
  const it = t - G.introAt;
  const drop = it <= 0 ? -150 : -150 * (1 - outBack(u01(it, 0.45), 1.3));
  const kick = G.kickAt > 0 ? bump(t - G.kickAt, 0.28, 1.22) : 1;
  css(timerE, { opacity: it <= 0 ? 0 : 1, transform: `translateY(${f2(drop)}px)` });
  // the clock: only the characters that change roll (out up, in from below, 0.2 s)
  const now = G.clockShown, prev = G.clockPrev;
  let i = 0; while (i < now.length && i < prev.length && now[i] === prev[i]) i++;
  const ru = G.clockAt > 0 ? u01(t - G.clockAt, 0.2) : 1;
  const pre = ru < 1 ? now.slice(0, i) : now, sufN = ru < 1 ? now.slice(i) : "", sufO = ru < 1 ? prev.slice(i) : "";
  const W = textW(now, 53.6), left = 100 - W / 2, wp = textW(pre, 53.6);
  const col = G.overtime ? "#ffffff" : G.clock <= 10 ? "#ff4b4b" : G.clock <= 60 ? "#ffe240" : "#ffffff";
  for (const [e, s, y, a] of [[cPre, pre, 0, 1], [cNew, sufN, 34 * (1 - outCubic(ru)), outCubic(ru)], [cOld, sufO, -34 * outCubic(ru), 1 - ru]]) {
    e.textContent = s; css(e, { left: (e === cPre ? left : left + wp) + "px", width: "auto", textAlign: "left", color: col, opacity: a.toFixed(3), transform: `translateY(${f2(y)}px)` });
  }
  clockE.style.transform = `scale(${kick.toFixed(4)})`; clockE.style.transformOrigin = "50% 55%";
  // the last 10 s: the panel's edge pulses red each second
  const last = !G.overtime && G.clock <= 10 && G.clock > 0 ? 1 - (Math.ceil(G.clock) - G.clock) : 0;
  clockGlow.setAttribute("opacity", (last > 0 ? 0.85 * Math.pow(last, 2) : 0).toFixed(3));
  // mode chip: stamps in after the panel lands; the icon spins once; overtime flips it to OVERTIME (D18)
  const mt = it - 0.25, st = mt <= 0 ? 1.6 : lerp(1.6, 1, outCubic(u01(mt, 0.18)));
  const ot = t - G.otAt, flipping = G.overtime && ot < 0.22, fl = flipping ? Math.abs(Math.cos(Math.PI * ot / 0.22)) : 1;
  const label = G.overtime && (ot >= 0.11) ? "OVERTIME" : G.mode;
  modeT.textContent = label; modeT.style.color = label === "OVERTIME" ? "#ffe240" : "#fff";
  const tw = textW(label, 25.4), gw = tw + 4 + 23, gl = 964.5 - gw / 2;
  css(modeE, { left: gl + "px", width: gw + "px", opacity: mt > 0 ? 1 : 0, transform: `scale(${st.toFixed(4)}, ${(st * Math.max(fl, 0.02)).toFixed(4)})`, transformOrigin: "50% 50%" });
  css(modeT, { left: 0 });
  const wob = last > 0 ? 14 * Math.sin(2 * Math.PI * t / 0.4) * last : 0;
  modeIcon.setAttribute("transform", `translate(${f2(gl + tw + 4 + 11.5)} ${f2(108.5)}) rotate(${f2(360 * (1 - outCubic(u01(mt, 0.5))) + wob)}) scale(${(0.36 * (mt > 0 ? 1 : 0) * Math.max(fl, 0.02)).toFixed(4)})`);
  modeIconSvg.style.opacity = G.overtime && label === "OVERTIME" ? 0 : 1;
}

function renderPoints(t) {
  for (const team of ["lime", "pink"]) {
    const Pt = PTS[team], side = team === "lime" ? -1 : 1;
    const it = t - G.introAt - 0.12;
    const l = K.land(it, K.Presets.Splat, 2.4, side);
    const slide = it <= 0 ? 120 : 120 * (1 - outCubic(u01(it, 0.35)));
    const st = t - G.scoreAt[team], j = jelly(st);
    const le = G.leadE[team].v, br = le * 0.02 * Math.sin(2 * Math.PI * t / 2.4);
    const sx = l.s * (1 + 0.06 * le + br) * j.sx, sy = l.s * (1 + 0.06 * le - br) * j.sy;
    css(Pt.box, { opacity: l.a.toFixed(3), transform: `translateX(${f2(-side * slide)}px) rotate(${f2(l.r)}deg) scale(${sx.toFixed(4)}, ${sy.toFixed(4)})` });
    Pt.img.style.filter = st > 0 && st < 0.18 ? `brightness(${(1 + 0.7 * (1 - st / 0.18)).toFixed(3)})` : "";
    // the number rolls up, then punches with a little wobble (the 10-16 look)
    const now = String(G.score[team]), prev = String(G.scorePrev[team]);
    const ru = u01(st, 0.18), roll = st > 0 && st < 0.18;
    const nt = it - 0.4, count = nt < 0.5 ? Math.round(G.score[team] * outCubic(u01(nt, 0.5))) : null;
    Pt.nNew.textContent = count != null ? String(count) : now; Pt.nOld.textContent = prev;
    const punch = bump(st - 0.15, 0.36, 1.38), wob = st > 0.15 && st < 0.7 ? 4 * Math.sin(2 * Math.PI * (st - 0.15) / 0.18) * (1 - (st - 0.15) / 0.55) : 0;
    css(Pt.nNew, { opacity: roll ? ru.toFixed(3) : 1, transform: `translateY(${f2(roll ? 30 * (1 - outCubic(ru)) : 0)}px) rotate(${f2(wob)}deg) scale(${punch.toFixed(4)})` });
    css(Pt.nOld, { opacity: roll ? (1 - ru).toFixed(3) : 0, transform: `translateY(${f2(roll ? -30 * outCubic(ru) : 0)}px)` });
    Pt.numBox.style.overflow = roll ? "hidden" : "visible";
    Pt.lab.style.opacity = u01(it - 0.3, 0.1).toFixed(3);
    Pt.lab.style.transform = `rotate(${Pt.rot}deg) scale(${(it - 0.3 <= 0 ? 1.5 : lerp(1.5, 1, outCubic(u01(it - 0.3, 0.18)))).toFixed(4)})`;
  }
}

function renderRoster(t) {
  const it = t - G.introAt - 0.35;
  const shown = G.players.filter((p) => p.slot > 0);
  for (const p of G.players) {
    if (!p.view) p.view = makeCard(p);
    const V = p.view;
    const ht = p.hideAt > 0 ? t - p.hideAt : -1;
    if (p.slot === 0 && (ht < 0 || ht > 0.4)) { V.c.style.display = "none"; continue; }
    V.c.style.display = "";
    const F = p.size.v, k = p.slot || p.prevSlot;
    const ci = it - (k - 1) * 0.05;
    let s = pop(ci, 0.28, 0, 1.18);
    if (p.shownAt > 0) s *= pop(t - p.shownAt, 0.3, 0, 1.18);
    if (ht >= 0) { const d = K.dry(ht, 1.8); s *= d.s; V.c.style.opacity = d.a.toFixed(3); } else V.c.style.opacity = ci > 0 ? 1 : 0;
    s *= bump(t - p.killAt, 0.3, 1.12);
    // splatted: grey, shrink, droop, an X; respawn: colour back, pop, ring (live T6 / T7)
    const dt2 = t - p.deadAt, bt = t - p.backAt;
    const deadU = !p.alive ? outCubic(u01(dt2 - 0.12, 0.2)) : p.backAt > 0 ? 1 - outCubic(u01(bt, 0.25)) : 0;
    s *= lerp(1, 0.86, deadU) * (p.alive && p.backAt > 0 ? pop(bt, 0.35, 0.86 / 0.86, 1.16) : 1);
    const droop = (p.team === MINE ? -7 : 7) * deadU;
    // a rank change: slide on the spring; the one moving up hops
    const hop = p.slotAt > 0 && p.prevSlot > p.slot && p.slot > 0 ? Math.sin(Math.PI * u01(t - p.slotAt, 0.35)) * 7 : 0;
    css(V.c, { left: p.x.x - F / 2 + "px", top: CARD_Y - F / 2 - hop + "px", width: F + "px", height: F + "px", transform: `rotate(${f2(droop)}deg) scale(${s.toFixed(4)})`, transformOrigin: "50% 50%",
      filter: deadU > 0 ? `grayscale(${(0.9 * deadU).toFixed(3)}) brightness(${(1 - 0.25 * deadU).toFixed(3)})` : "" });
    const av = F * 0.333;
    css(V.av, { left: F * 0.333 + "px", top: F * 0.33 + "px", width: av + "px", height: av + "px" });
    css(V.x, { left: F * 0.333 - 4 + "px", top: F * 0.33 + av * 0.06 + "px", width: av + 8 + "px", fontSize: av * 0.9 + "px", opacity: deadU.toFixed(3),
      transform: `scale(${(!p.alive ? (dt2 - 0.12 < 0.2 ? lerp(1.7, 1, outCubic(u01(dt2 - 0.12, 0.2))) : 1) : 1).toFixed(4)})` });
    const ru = u01(bt, 0.4);
    css(V.ring, { left: F * 0.333 - av * 0.2 + "px", top: F * 0.33 - av * 0.2 + "px", width: av * 1.4 + "px", height: av * 1.4 + "px", opacity: p.backAt > 0 && ru < 1 ? (0.9 * (1 - ru)).toFixed(3) : 0, transform: `scale(${lerp(0.8, 1.45, outCubic(ru)).toFixed(4)})` });
    V.hit.style.opacity = t - p.hitAt < 0.12 ? 0.8 : 0;
    // the kill count (team ink) pops on a splat
    const firstU = clamp((F - 118) / 18, 0, 1);
    const fs = lerp(31.3 * F / 120, 38.7, firstU);
    V.score.textContent = String(p.kills);
    css(V.score, { right: F * lerp(0.2, 0.162, firstU) + "px", top: F * lerp(0.54, 0.574, firstU) + "px", fontSize: fs + "px", transform: `scale(${bump(t - p.killAt, 0.32, 1.35).toFixed(4)})` });
    // the rank: the trophy on 1st (its own element), "2nd" ... "10th"; yours yellow, with a pointer (D7)
    const rk = p.slot === 1 ? "" : p.rankText;
    const rt = t - p.rankAt, flip = rt > 0 && rt < 0.2 ? Math.abs(Math.cos(Math.PI * rt / 0.2)) : 1;
    V.rank.textContent = rt > 0 && rt < 0.1 && p.prevRank && p.prevRank !== "1st" ? p.prevRank : rk;
    css(V.rank, { left: F * 0.175 + "px", top: F * 0.125 + "px", fontSize: 25.5 * F / 120 + "px", color: p.me ? GOLD : "#fff", opacity: (ci - 0.08 > 0 ? 1 : 0),
      transform: `scale(1, ${Math.max(flip, 0.02).toFixed(3)}) scale(${pop(ci - 0.08, 0.25, 0, 1.25).toFixed(4)})` });
    // the live look since 10-23 (G.polish): no dark well under the headshot, and your card breathes a gold glow (no arrow)
    V.c.classList.toggle("nowell", !!G.polish);
    if (V.you) css(V.you, { left: F / 2 - 9 + "px", top: -8 + Math.sin(2 * Math.PI * t / 1.2) * 2 + "px", opacity: ci > 0.2 && !G.polish ? 1 : 0 });
    if (V.yg) { const b = Math.sin(2 * Math.PI * t / 1.6); css(V.yg, { opacity: G.polish && ci > 0.2 ? (0.72 + 0.2 * b).toFixed(3) : 0, transform: `scale(${(1 + 0.05 * b).toFixed(4)})` }); }
  }
  // the trophy rides the 1st card; on a lead change it jumps over to the new leader in an arc
  const first = G.players.find((p) => p.slot === 1);
  if (first) {
    const to = { x: first.x.x - 32.5, y: CARD_Y - 32 };
    let x = to.x, y = to.y, r = 0, s = pop(it - 0.3, 0.3, 0, 1.25);
    const jt = t - G.trophyAt;
    if (G.trophyFrom && jt >= 0 && jt < 0.45) { const u = jt / 0.45, e = inOutSine(u); x = lerp(G.trophyFrom.x, to.x, e); y = lerp(G.trophyFrom.y, to.y, e) - 42 * Math.sin(Math.PI * u); r = 360 * e; }
    if (G.trophyFrom && jt >= 0.45 && !G.trophySparked) { G.trophySparked = true; sparkle(...tPt("roster", to.x + 20, to.y - 2)); sparkle(...tPt("roster", to.x - 6, to.y + 18), { delay: 0.08, size: 9 }); }
    if (G.trophyFrom && jt >= 0.45) s *= bump(jt - 0.45, 0.25, 1.2);
    const drop = it - 0.3 <= 0 ? -40 : -40 * (1 - outBack(u01(it - 0.3, 0.35)));
    css(trophyE, { left: x - 19.5 + "px", top: y - 20.5 + drop + "px", opacity: it - 0.3 > 0 ? 1 : 0, transform: `rotate(${f2(r)}deg) scale(${s.toFixed(4)})` });
  }
}

function renderTag(t) {
  const T = G.tag, it = t - G.introAt - 0.2;
  const dx = it <= 0 ? 300 : 300 * (1 - outBack(u01(it, 0.4), 1.2));
  css(tagE2, { opacity: it > 0 ? 1 : 0, transform: `translateX(${f2(dx)}px)` });
  // the icon spins in, and kicks a quarter turn on each splat
  const kt = t - T.killAt;
  const kick = kt > 0 && kt < 0.4 ? 90 * outBack(u01(kt, 0.35), 2) : 0;
  const spin = -180 * (1 - outCubic(u01(it, 0.45)));
  tagIcon.setAttribute("transform", `translate(1679.4 81.5) rotate(${f2(spin + kick)}) scale(${bump(kt, 0.3, 1.2).toFixed(4)})`);
  // kills: count up on the intro, roll + punch on each splat
  const introCount = it < 0.6 ? Math.round(T.kills * outCubic(u01(it - 0.15, 0.45))) : null;
  const ru = u01(kt, 0.2), roll = kt > 0 && kt < 0.2;
  tagNew.textContent = introCount != null ? String(introCount) : String(T.kills); tagOld.textContent = String(T.killsPrev);
  css(tagNew, { opacity: roll ? ru.toFixed(3) : 1, transform: `translateY(${f2(roll ? 30 * (1 - outCubic(ru)) : 0)}px) scale(${bump(kt - 0.15, 0.3, 1.3).toFixed(4)})` });
  css(tagOld, { opacity: roll ? (1 - ru).toFixed(3) : 0, transform: `translateY(${f2(roll ? -30 * outCubic(ru) : 0)}px)` });
  // the streak line: rolls + pops; a milestone flashes gold and a shine crosses the panel; a splat sinks it away
  const sT = t - T.streakAt, sr = u01(sT, 0.2), sroll = sT > 0 && sT < 0.2;
  const lt = t - T.lostAt, lost = T.lostAt > 0 && lt >= 0 && lt < 0.55;
  const mt = t - T.mileAt, mile = T.mileAt > 0 && mt >= 0 && mt < 0.6;
  strkNew.textContent = lost ? `${T.lostFrom} Streak` : `${T.streak} Streak`;
  strkOld.textContent = `${T.streakPrev} Streak`;
  const dim = T.streak === 0 && !lost ? 0.5 : 1;
  const col = mile ? mix("#ffffff", "#ffb31a", u01(mt, 0.5)) : GOLD;
  css(strkNew, { color: col, opacity: (lost ? 1 - u01(lt - 0.15, 0.35) : (sroll ? sr : 1) * dim).toFixed(3),
    transform: `translateY(${f2(lost ? 8 * outCubic(u01(lt, 0.5)) : sroll ? 22 * (1 - outCubic(sr)) : 0)}px) scale(${(bump(sT - 0.12, 0.28, 1.25) * (mile ? bump(mt, 0.4, 1.35) : 1)).toFixed(4)})` });
  css(strkOld, { opacity: sroll && !lost ? (1 - sr).toFixed(3) : 0, transform: `translateY(${f2(sroll ? -22 * outCubic(sr) : 0)}px)` });
  // no drips and no falling droplets (user, 2026-10-21: "Remove the dripping from the Kill Streak button", then "Remove the
  // dripping effect from the kill streak on the top right"): a milestone keeps its gold flash, the shine and two sparkles
  if (mile && !T.mileSprayed) { T.mileSprayed = true; sparkle(1830, 92); sparkle(1730, 118, { delay: 0.1, size: 10 }); }
  if (!mile) T.mileSprayed = false;
  const sh = mile ? mt / 0.45 : -1;
  if (sh > 0 && sh < 1) { tagShine.setAttribute("opacity", (0.45 * Math.sin(Math.PI * sh)).toFixed(3)); tagShine.setAttribute("x", f2(lerp(-60, 210, sh))); } else tagShine.setAttribute("opacity", 0);
}

function renderAbilities(t) {
  const cue = G.intro.weapons - 0.7; // the live Weapons step lands 0.7 s after the cue
  let idx = 0;
  for (const [k, a] of Object.entries(AB)) {
    const st = G.abil[k], i = idx++;
    const [delay, sign] = AB_STEP[k];
    const l = K.land(t - (cue + delay), K.Presets.Panel, 4, sign, 0.15);
    const kl = K.land(t - (cue + 0.86), K.Presets.Dot, 4, 1);
    // the liquid: floods the slot in 0.18 s on a use, then drains with the time left; it sloshes on every tick
    const cooling = !a.soon && t >= st.coolFrom && t < st.coolFrom + st.coolDur;
    const rem = cooling ? st.coolFrom + st.coolDur - t : 0, u = t - st.coolFrom;
    let h = cooling ? (rem / st.coolDur) * 110 : 0;
    if (cooling && u < 0.18) h = 110 * outBack(clamp(u / 0.18, 0, 1), 2.2);
    a.cd.style.height = clamp(h, 0, 116).toFixed(1) + "px";
    a.cd.style.display = h > 0.5 ? "" : "none";
    const n = Math.ceil(rem - 1e-6);
    if (cooling && n !== st.numShown) { st.numShown = n; st.numAt = t; }
    if (!cooling) st.numShown = 0;
    const amp = 1.3 + 4.5 * Math.exp(-Math.max(0, u) * 4) + 2.2 * Math.exp(-(t - st.numAt) * 6);
    let d = "M0 10 L0 5";
    for (let x = 0; x <= 110; x += 10) d += ` L${x} ${(5 + amp * Math.sin(x * 0.09 + t * 5 + i) + amp * 0.45 * Math.sin(x * 0.21 - t * 6.5)).toFixed(2)}`;
    a.wave.setAttribute("d", d + " L110 10 Z");
    a.bubs.forEach((b, j) => {
      const ph = (t * (0.55 + 0.12 * j) + j * 0.37 + i * 0.21) % 1;
      css(b, { left: (22 + j * 30 + 6 * Math.sin(t * 2 + j)).toFixed(1) + "px", top: (h - 8 - ph * Math.max(0, h - 16)).toFixed(1) + "px", opacity: h > 22 ? (0.9 * Math.sin(ph * Math.PI)).toFixed(2) : 0 });
    });
    // the number: the seconds left, stamping each second; SOON on Z; red on a refused press
    a.num.textContent = a.soon ? "SOON" : cooling ? String(n) : "";
    const nt = t - st.numAt, nl = K.land(nt, K.Presets.Stamp, 0.8);
    a.num.style.transform = `scale(${(nt < 0.4 ? nl.s : 1).toFixed(3)})`;
    a.num.classList.toggle("no", t - st.refuseAt < 0.3);
    // the key letter dims to 45 % and the name to 35 % while locked (or SOON)
    css(a.keyE, { opacity: ((cooling || a.soon ? 0.45 : 1) * kl.a).toFixed(3), transform: `scale(${kl.s.toFixed(3)})` });
    a.nameE.style.opacity = cooling || a.soon ? 0.35 : 1;
    // the icon: gone while locked, stamps back with a light shine when ready
    const rt = t - st.readyAt, rl = K.land(rt, K.Presets.Stamp, 1);
    const ia = cooling ? clamp(1 - u / 0.1, 0, 1) : rt < 0.5 ? rl.a : 1;
    const is = cooling ? 1 - 0.3 * clamp(u / 0.1, 0, 1) : rt < 0.5 ? rl.s : 1;
    css(a.iconE, { opacity: (a.soon ? 0.22 : ia).toFixed(3), transform: `scale(${is.toFixed(3)})`, filter: a.soon ? "grayscale(1)" : "" });
    const sw = clamp(rt / 0.5, 0, 1);
    a.shine.style.opacity = sw > 0 && sw < 1 ? 1 : 0; a.shine.style.setProperty("--sx", (-40 + 160 * outCubic(sw)).toFixed(1) + "%");
    // the slot: the live entrance, a small press on every press, a small punch when ready, a ±7 px shake when refused
    const dn = t - st.refuseAt, shake = dn >= 0 && dn < 0.32 ? Math.sin(dn * 62) * 7 * (1 - dn / 0.32) : 0;
    const sc = l.s * K.press(t - st.pressAt, 1) * K.punch(rt, 1.14, 1);
    css(a.e, { opacity: l.a.toFixed(3), transform: `translateX(${f2(shake * AB_SCALE)}px) rotate(${f2(l.r)}deg) scale(${(AB_SCALE * sc).toFixed(4)})` });
  }
}

function renderKeys(t) {
  const it = t - G.intro.keys;
  const order = { l: 0, g: 1, tab: 2, set: 3 };
  for (const name of ["set", "tab", "g", "l"]) {
    const H = KH[name], ii = it - order[name] * 0.06;
    const rise = ii <= 0 ? 24 : 24 * (1 - outCubic(u01(ii, 0.3))), alpha = fade(ii, 0.18);
    let tr = `translateY(${f2(rise)}px)`;
    if (name === "g") {
      const g = G.abil.g, p = clamp((t - g.coolFrom) / g.coolDur, 0, 1), cooling = t >= g.coolFrom && p < 1;
      H.lightE.style.clipPath = `inset(${(100 * (1 - (cooling ? p : 1))).toFixed(1)}% 0 0 0)`;
      const rf = t - g.refuseAt; tr += ` translateX(${f2(shake(rf, 0.3, 3))}px)`;
    }
    H.cap.style.transform = tr; H.lab.style.transform = tr;
    H.cap.style.opacity = alpha.toFixed(3); H.lab.style.opacity = alpha.toFixed(3);
  }
}

function renderInk(t) {
  const k = G.ink;
  arcSvg.style.opacity = k.alpha.toFixed(3);
  crossCtx.setTransform(1, 0, 0, 1, 0, 0); crossCtx.clearRect(0, 0, crossE.width, crossE.height);
  crossCtx.setTransform(XH_RES, 0, 0, XH_RES, 0, 0);
  if (G.xh) XH.draw(crossCtx, G.xh.S, { x: XH_BOX / 2, y: XH_BOX / 2, gauge: false });
  const L = ARC_L, lv = clamp(k.shown, 0, 1);
  arcFill.setAttribute("stroke-dasharray", `${(lv * L).toFixed(2)} ${L + 20}`);
  arcHi.setAttribute("stroke-dasharray", `${Math.max(0, lv * L - 5).toFixed(2)} ${L + 20}`); arcHi.setAttribute("stroke-dashoffset", "-2.5");
}

function camAt(t) {
  const k = G.cam;
  if (t <= k[0].t) return k[0];
  for (let i = 1; i < k.length; i++) if (t < k[i].t) { const a = k[i - 1], b = k[i], u = inOutSine((t - a.t) / (b.t - a.t)); return { s: lerp(a.s, b.s, u), cx: lerp(a.cx, b.cx, u), cy: lerp(a.cy, b.cy, u) }; }
  return k[k.length - 1];
}

// ================================================================== demos
const at = (t, fn) => [t, fn];
// the 2026-10-27 demos run the live look of today plus the two new parts (no ability banner, no 1st call-outs: unchanged parts)
function polishOn() { G.polish = true; G.announce1st = false; G.abil.x.banner = false; G.abil.g.banner = false; }
const K_START = { LiamBorn: [9, 4, 2], Ottolu12: [12, 6], KelpKid: [6, 7], Nori_77: [4, 5], Brinely: [3, 6], Pip_squid: [2, 4], WavoX: [1, 3], Tidebot: [0, 2],
  Eva_cookie24: [14, 3], bot_jeams: [11, 8], VexaRay: [8, 6], Zest_99: [7, 4], SableTide: [5, 7], Mossy: [3, 5], JadeJet: [2, 6], Kiwi_K: [1, 2] };
const DEMOS = {
  intro: {
    dur: 8.5, tag: "Match start · everything lands",
    start: { intro: 0.3, keys: 1.3, weapons: 1.0, hp: 0.9 },
    init() { A.kills(K_START); A.scores(74, 75); G.clock = 120.9; G.tag.kills = 9; G.tag.streak = 2; G.tag.killsPrev = 9; G.tag.streakPrev = 2; A.lock("x", 1.6, 5); },
    cap: [[0.3, 2.4, "<b>Match start</b>: the clock drops in, the <b>Points</b> splats splat on, the <b>top 10</b> pop in, the trophy drops on 1st"],
      [2.4, 3.8, "The <b>tag counter</b> slides in and counts up · the map springs in · abilities and guns rise in"],
      [3.8, 5.3, "<b>Your splat</b>: your card pops, your team's Points squash, coins splat on, the kill feed row wipes in"],
      [5.3, 6.5, "<b>Their splat</b>: their Points take the hit and pull ahead (their splat swells)"],
      [6.5, 8.5, "The special's spawn lock ends → <b>Tidal Slam ready!</b> (the video's banner)"]],
    events: [at(3.0, () => A.fire(true, 0.1)), at(3.9, () => A.kill("LiamBorn", "bot_jeams")), at(3.95, () => A.reward(REWARD.splat, "Splatted bot_jeams!")), at(4.25, () => A.fire(false)),
      at(4.3, () => A.reward(REWARD.headshot, "Headshot!", true)), at(5.4, () => A.kill("Eva_cookie24", "KelpKid"))],
  },
  top: {
    dur: 21, tag: "Clock · Points · top 10", cam: [{ t: 0, s: 1.25, cx: 960, cy: 215 }], capTop: 960,
    start: { intro: -10, keys: -10, weapons: -10, hp: -10 },
    init() {
      A.kills({ ...K_START, LiamBorn: [1, 3, 1], Ottolu12: [13, 6] }); A.scores(70, 72); G.clock = 64.4; G.otAllowed = true; G.countdown = true;
      G.tag.kills = 1; G.tag.streak = 1; G.tag.killsPrev = 1; G.tag.streakPrev = 1;
    },
    cap: [[0.3, 1.7, "<b>Their splat</b>: their Points splat squashes, throws ink and drips · the killer's card pops · the victim greys out"],
      [1.7, 3.4, "<b>Your team scores</b>: the number rolls up and punches · at <b>1:00</b> the clock turns yellow with a kick"],
      [3.4, 5.4, "<b>Tie</b>, then <b>your lead</b>: the leading splat swells and breathes (it replaces Leading!)"],
      [5.4, 7.6, "<b>New 1st</b>: cards slide, the climber hops, the trophy jumps across · <b>OTTOLU12 TOOK 1ST!</b>"],
      [7.6, 11.0, "<b>You below 10th</b>: the 10th card is you with your real place · four splats and you climb into the top 10"],
      [11.0, 14.6, "<b>Last seconds</b>: red, a kick each second, the panel edge pulses · the countdown ring takes the announcement spot"],
      [14.6, 17.3, "<b>They tie it</b>: your splat deflates back to normal size · the ring counts down"],
      [17.3, 21, "<b>Tied at 0:00 → OVERTIME</b>: the mode flips and the clock counts up"]],
    events: [at(0.5, () => A.kill("VexaRay", "Brinely")), at(1.9, () => A.kill("KelpKid", "Zest_99")), at(3.0, () => A.kill("Nori_77", "JadeJet")),
      at(4.2, () => A.kill("Ottolu12", "Mossy")), at(5.6, () => A.kill("Ottolu12", "SableTide")), at(6.8, () => A.back("Brinely")),
      at(8.0, () => A.kill("LiamBorn", "Kiwi_K")), at(8.7, () => A.kill("LiamBorn", "JadeJet")), at(9.4, () => A.kill("LiamBorn", "Mossy")), at(10.1, () => A.kill("LiamBorn", "Zest_99")),
      at(11.1, () => A.setClock(6.3)), at(11.6, () => A.kill("bot_jeams", "Pip_squid")), at(12.3, () => A.kill("Eva_cookie24", "WavoX")),
      at(13.0, () => A.kill("VexaRay", "KelpKid")), at(13.7, () => A.kill("Zest_99", "Nori_77")), at(14.4, () => A.kill("Eva_cookie24", "Tidebot")),
      at(15.4, () => A.back("Pip_squid")), at(16.2, () => A.back("WavoX"))]
  },
  streaks: {
    dur: 18, tag: "Announcements · tag counter", cam: [{ t: 0, s: 1.12, cx: 1100, cy: 290 }], capTop: 960,
    start: { intro: -10, keys: -10, weapons: -10, hp: -10 },
    init() { A.kills({ ...K_START, LiamBorn: [14, 4, 3], Eva_cookie24: [13, 3, 4], Ottolu12: [20, 6] }); A.scores(2, 3); G.mode = "CTF"; G.clock = 301; G.tag.kills = 14; G.tag.streak = 3; G.tag.killsPrev = 14; G.tag.streakPrev = 3; },
    cap: [[0.3, 1.6, "<b>Tag counter</b>: your splats roll up and punch, the icon kicks · the streak line counts"],
      [1.6, 4.2, "<b>Every 5 splats, for every player</b>: the plate wiggles in · the name in their team's ink, the number in yellow"],
      [4.2, 7.0, "<b>Yours</b>: the same plate · the streak line flashes gold, a shine crosses the panel"],
      [7.0, 9.6, "<b>Flag events</b> (CTF): <b>PINK</b> in pink, <b>YOUR FLAG</b> in your team's ink"],
      [9.6, 11.4, "<b>You're splatted</b>: your streak sinks and fades to 0"],
      [11.4, 14.3, "<b>10 splats</b>: <b>EVA_COOKIE24 IS ON A 10 SPLAT STREAK</b>"],
      [14.3, 18, "<b>A new 1st</b>: the trophy jumps across the cards · <b>EVA_COOKIE24 TOOK 1ST!</b>"]],
    events: [at(0.6, () => A.kill("LiamBorn", "bot_jeams")), at(1.9, () => A.kill("Eva_cookie24", "KelpKid")), at(4.3, () => A.kill("LiamBorn", "VexaRay")),
      at(7.1, () => A.flag("pink", "Took Your Flag!")), at(9.7, () => A.kill("Zest_99", "LiamBorn")),
      at(10.0, () => A.kill("Eva_cookie24", "Nori_77")), at(10.4, () => A.kill("Eva_cookie24", "Brinely")), at(10.8, () => A.kill("Eva_cookie24", "WavoX")), at(11.2, () => A.kill("Eva_cookie24", "Pip_squid")),
      at(11.6, () => A.kill("Eva_cookie24", "Tidebot")), at(14.4, () => A.kill("Eva_cookie24", "KelpKid")), at(16.6, () => A.back("LiamBorn"))],
  },
  coins: {
    dur: 15.5, tag: "Coins · currency", cam: [{ t: 0, s: 1.45, cx: 1245, cy: 600 }], capTop: 960,
    start: { intro: -10, keys: -10, weapons: -10, hp: -10 },
    init() { A.kills(K_START); },
    cap: [[0.3, 2.4, "<b>A splat pays</b>: the plate and its line pop in together with a small wiggle, the coin pops, the amount counts up"],
      [2.4, 4.4, "<b>Coins fly</b> to the <b>currency pill</b>: it slides in only now and counts up in yellow · the <b>Headshot</b> bonus drops in and adds"],
      [4.4, 6.8, "<b>An assist</b>: a new line; the last one shrinks into the faded history lines"],
      [6.8, 10.4, "<b>Bonuses stack</b>: Headshot, Dominating · the plate pulses with each"],
      [10.4, 12.2, "<b>Leaving</b>: bonuses fade bottom-up, the plate dries away"],
      [12.2, 15.5, "<b>The currency pill</b> slides back out 3.5 s after the last coin"]],
    events: [at(0.7, () => A.reward(REWARD.splat, "Splatted bot_jeams!")), at(1.05, () => A.reward(REWARD.headshot, "Headshot!", true)),
      at(4.6, () => A.reward(REWARD.assist, "Assist!")),
      at(7.0, () => A.reward(REWARD.splat, "Splatted Zest_99!")), at(7.35, () => A.reward(REWARD.headshot, "Headshot!", true)), at(7.7, () => A.reward(REWARD.dominating, "Dominating!", true))],
  },
  abilities: {
    dur: 19, tag: "Abilities as live · the ready banner", cam: [{ t: 0, s: 1.3, cx: 1190, cy: 700 }], capTop: 40,
    start: { intro: -10, keys: 0.35, weapons: 1.0, hp: -10 },
    init() { A.kills(K_START); A.lock("x", -1.0, 5); },
    cap: [[0.3, 2.6, "<b>Kept exactly as in the game</b>: the ability slots land with the live entrance; the icons poke out over the top"],
      [2.6, 4.8, "<b>The spawn lock ends</b>: the icon comes back with a light shine · the new banner: <b>Tidal Slam ready!</b> in its rarity's colours (Rare)"],
      [4.8, 6.2, "<b>Use (X)</b>: a small press; dark liquid floods the slot and shows 10 (the live 10 s cooldown)"],
      [6.2, 7.5, "<b>Grenade (G)</b>: the same; the liquid drains with the time left and sloshes on every tick; the G hint refills too"],
      [7.5, 8.8, "<b>Pressed while cooling</b>: the slot shakes and the number flashes red (live)"],
      [8.8, 10.1, "<b>Rain Cloud (Z)</b> is SOON: a press shakes (live)"],
      [10.1, 14.8, "<b>The gun cards</b> keep their live motion too: switching 1 → 2 → 3 → 1 while the cooldowns run"],
      [14.8, 19, "<b>Ready after 10 s</b>: the last liquid drains, the icon comes back · <b>Tidal Slam ready!</b> then <b>Ink Grenade ready!</b>"]],
    events: [at(5.0, () => A.use("x")), at(6.3, () => A.use("g")), at(7.6, () => A.use("g")), at(8.9, () => A.use("z")),
      at(10.4, () => A.select(2)), at(11.7, () => A.select(3)), at(13.0, () => A.select(1))],
  },
  feed: {
    dur: 13, tag: "Kill feed · bottom left", cam: [{ t: 0, s: 1.9, cx: 330, cy: 860 }], capTop: 40,
    start: { intro: -10, keys: -10, weapons: -10, hp: -10 },
    init() { A.kills(K_START); },
    cap: [[0.3, 2.9, "<b>New row</b> (newest at the bottom, above the HP bar): the strip wipes in, the name slides, » pops, the victim stamps"],
      [2.9, 4.2, "<b>Your splat</b>: gold strip + glow (your 10-16 pick)"],
      [4.2, 5.8, "<b>You're splatted</b>: red strip"],
      [5.8, 9.0, "<b>Stack</b>: older rows step up; past five, the oldest leaves"],
      [9.0, 13, "<b>Life</b>: each row slides out left after 8 s"]],
    events: [at(0.5, () => A.kill("Eva_cookie24", "Ottolu12", { score: false })), at(1.7, () => A.kill("KelpKid", "Mossy", { score: false })),
      at(3.0, () => A.kill("LiamBorn", "bot_jeams", { score: false })), at(3.9, () => A.meHit(0.55)), at(4.4, () => { A.kill("Zest_99", "LiamBorn", { score: false }); A.meHit(1); }),
      at(6.0, () => A.kill("Ottolu12", "Zest_99", { score: false })), at(7.0, () => A.kill("VexaRay", "Nori_77", { score: false })), at(9.2, () => { A.heal(); A.back("LiamBorn"); })],
  },
  match: {
    dur: 24, tag: "Everything together",
    start: { intro: 0.3, keys: 1.3, weapons: 1.0, hp: 0.9 },
    init() { A.kills({ ...K_START, LiamBorn: [9, 4, 3] }); A.scores(88, 89); G.clock = 31.2; G.countdown = true; G.tag.kills = 9; G.tag.streak = 3; G.tag.killsPrev = 9; G.tag.streakPrev = 3; A.lock("x", -1.2, 10); },
    cap: [[0.3, 3.0, "Match start: everything lands"], [3.0, 7.0, "A splat: coins, Points, the feed, your streak"],
      [7.0, 12, "5 splats: the announcement plate · Tidal Slam ready"], [12, 18, "Their comeback, a new 1st, the clock goes yellow"], [18, 24, "Coins keep coming; the currency pill leaves when they stop"]],
    events: [at(3.0, () => A.fire(true, 0.1)), at(3.6, () => A.kill("LiamBorn", "bot_jeams")), at(3.65, () => A.reward(REWARD.splat, "Splatted bot_jeams!")), at(4.1, () => A.fire(false)),
      at(4.0, () => A.reward(REWARD.headshot, "Headshot!", true)),
      at(5.2, () => A.kill("Eva_cookie24", "Nori_77")), at(6.6, () => A.fire(true, 0.1)), at(7.2, () => A.kill("LiamBorn", "VexaRay")), at(7.25, () => A.reward(REWARD.splat, "Splatted VexaRay!")),
      at(7.6, () => A.fire(false)),
      at(11.2, () => A.use("x")), at(12.4, () => A.kill("Eva_cookie24", "KelpKid")), at(13.4, () => A.kill("bot_jeams", "Brinely")), at(14.4, () => A.kill("Eva_cookie24", "Ottolu12")),
      at(15.3, () => A.kill("Eva_cookie24", "Pip_squid")), at(16.6, () => A.use("g")), at(17.6, () => A.kill("Ottolu12", "Zest_99")), at(19.0, () => A.kill("LiamBorn", "Mossy")),
      at(19.05, () => A.reward(REWARD.splat, "Splatted Mossy!"))],
  },
  // the phone mock-up (D29): the same moment as the poster on a 19.5:9 phone, with the ability banner up
  phone: { dur: 2, still: true, start: { intro: -10, keys: -10, weapons: -10, hp: -10 },
    init() { G.phone = true; A.kills({ ...K_START }); G.clock = 111.4; G.ink.alpha = 1; G.ink.usedAt = 1e9; G.ink.rounds = 18; G.ink.level = G.ink.shown = 0.6; },
    events: [at(0, () => annPush({ kind: "streak", name: "LiamBorn", team: "lime", n: 5, me: true, prio: 3 })), at(0.0, () => A.reward(REWARD.splat, "Splatted Eva_cookie24!")),
      at(0.01, () => A.reward(REWARD.headshot, "Headshot!", true)), at(0.3, () => abPush({ key: "x", text: `${AB.x.name} ready!` })),
      at(0.03, () => { addRow("Eva_cookie24", "Ottolu12"); addRow("LiamBorn", "bot_jeams"); addRow("Eva_cookie24", "Ottolu12"); addRow("LiamBorn", "Eva_cookie24"); })] },
  // ---------------------------------------------------------------- 2026-10-27 edit: the XP Feed + NewCrossHair (G.polish)
  crosshair: {
    dur: 17.5, tag: "NewCrossHair", cam: [{ t: 0, s: 2, cx: 960, cy: 600 }], capTop: 40,
    start: { intro: -10, keys: -10, weapons: -10, hp: -10 },
    init() { polishOn(); A.kills({ ...K_START, LiamBorn: [9, 4, 0] }); G.tag.streak = 0; G.tag.streakPrev = 0; A.nxLand(0.4); },
    cap: [[0.3, 2.0, "<b>Lands</b> (match start, respawn): the ring draws itself, the dot pops, the four spread lines fly in"],
      [2.0, 3.9, "<b>Firing</b>: every shot kicks the spread lines out and flicks the dot; they settle back when you stop"],
      [3.9, 5.5, "<b>Hits</b>: the lines snap in and the ring flashes · a <b>headshot</b> flashes gold and the dot pops"],
      [5.5, 7.3, "<b>Your splat</b>: the lines close into a diamond round the ring and the ink arc, flash red, throw a ring of your ink · Kill lands below"],
      [7.3, 9.1, "<b>An enemy under your aim</b>: it all turns red (today's rule) · a hit still flashes white"],
      [9.1, 11.3, "<b>Aiming</b> (right mouse): the lines glide in to half the spread, the ring tightens, firing blooms half as much"],
      [11.3, 14.0, "<b>Ink Form</b>: the crosshair dims and tilts 20° toward the way you swim, and the <b>ink arc turns with it</b>, refilling at full strength"],
      [14.0, 17.5, "<b>Each gun</b>: switching shrinks the lines away and grows them back at the gun's rest · the shotgun sits wider and kicks hard"]],
    events: [at(2.1, () => A.fire(true, 0.1)), at(3.3, () => A.fire(false)),
      at(4.0, () => A.fire(true, 0.12)), at(4.15, () => A.hit()), at(4.4, () => A.hit()), at(4.75, () => A.hit(true)), at(4.9, () => A.fire(false)),
      at(5.6, () => A.fire(true, 0.1)), at(5.75, () => A.hit()), at(5.9, () => A.splat("bot_jeams")), at(6.0, () => A.fire(false)),
      at(7.4, () => A.hostile(true)), at(8.0, () => A.fire(true, 0.12)), at(8.15, () => A.hit()), at(8.4, () => A.fire(false)), at(8.8, () => A.hostile(false)),
      at(9.2, () => A.ads(true)), at(9.7, () => A.fire(true, 0.1)), at(10.3, () => A.fire(false)), at(10.9, () => A.ads(false)),
      at(11.4, () => A.squid(true)), at(11.9, () => A.swim(1)), at(12.6, () => A.swim(-1)), at(13.3, () => A.swim(0)), at(13.6, () => A.squid(false)),
      at(14.1, () => A.select(3)), at(14.8, () => A.fire(true, 0.9)), at(14.86, () => A.fire(false)), at(15.6, () => A.fire(true, 0.9)), at(15.66, () => A.fire(false)),
      at(16.4, () => A.select(1))],
  },
  xpfeed: {
    dur: 13.5, tag: "XP Feed", cam: [{ t: 0, s: 1.45, cx: 1240, cy: 700 }], capTop: 40,
    start: { intro: -10, keys: -10, weapons: -10, hp: -10 },
    init() { polishOn(); A.kills({ ...K_START, LiamBorn: [9, 4, 0] }); G.tag.streak = 0; G.tag.streakPrev = 0; A.nxLand(-10); },
    cap: [[0.3, 2.4, "<b>Your splat</b>: “Kill” stamps in on a blot of your ink · the number counts up in gold, then turns white · coins fly to the pill"],
      [2.4, 4.4, "<b>A headshot splat</b>: its Kill and Headshot lines land 0.18 s apart; newest at the bottom, older lines step up"],
      [4.4, 5.9, "<b>An assist</b>: a fourth line"],
      [5.9, 8.0, "<b>A 3-splat streak</b>: Kill, Headshot and <b>Dominating</b> stack one by one · four lines at most, the oldest step out"],
      [8.0, 10.6, "<b>3 s after the newest line</b> they leave, oldest first (no drips)"],
      [10.6, 13.5, "<b>The currency pill</b> slides out 3.5 s after its count (unchanged)"]],
    events: [at(0.4, () => A.fire(true, 0.1)), at(0.6, () => A.splat("bot_jeams")), at(0.7, () => A.fire(false)),
      at(2.4, () => A.fire(true, 0.1)), at(2.6, () => A.splat("Kiwi_K", { head: true })), at(2.7, () => A.fire(false)),
      at(4.6, () => A.assist("Ottolu12", "Zest_99")),
      at(6.0, () => A.fire(true, 0.1)), at(6.2, () => A.splat("JadeJet", { head: true, dom: true })), at(6.3, () => A.fire(false))],
  },
  // the final look with both: the same kind of round as final_look, full size, no captions
  polish: {
    dur: 20, tag: "The HUD with the XP Feed and NewCrossHair",
    start: { intro: 0.3, keys: 1.3, weapons: 1.0, hp: 0.9 },
    init() { polishOn(); A.kills({ ...K_START, LiamBorn: [9, 4, 0] }); A.scores(81, 80); G.clock = 95.4; G.tag.kills = 9; G.tag.streak = 0; G.tag.killsPrev = 9; G.tag.streakPrev = 0; A.nxLand(0.85); },
    events: [at(2.6, () => A.fire(true, 0.1)), at(2.8, () => A.hit()), at(3.0, () => A.hit()), at(3.2, () => A.splat("bot_jeams", { head: true })), at(3.3, () => A.fire(false)),
      at(4.6, () => A.kill("Eva_cookie24", "KelpKid")),
      at(5.4, () => A.hostile(true)), at(5.8, () => A.fire(true, 0.12)), at(6.0, () => A.hit()), at(6.25, () => A.hit(true)), at(6.45, () => A.splat("VexaRay")), at(6.6, () => A.fire(false)), at(6.75, () => A.hostile(false)),
      at(7.6, () => A.meHit(0.35)),
      at(8.4, () => A.assist("Ottolu12", "Mossy")),
      at(9.6, () => A.ads(true)), at(10.0, () => A.fire(true, 0.1)), at(10.3, () => A.hit()), at(10.55, () => A.hit(true)), at(10.7, () => A.splat("Kiwi_K", { head: true, dom: true })), at(10.85, () => A.fire(false)), at(11.4, () => A.ads(false)),
      at(12.2, () => A.squid(true)), at(12.6, () => A.swim(1)), at(13.4, () => A.swim(-1)), at(14.0, () => A.swim(0)), at(14.3, () => A.squid(false)),
      at(14.8, () => A.kill("Zest_99", "Brinely")),
      at(15.4, () => A.select(3)), at(16.1, () => { A.fire(true, 0.9); A.hit(); }), at(16.16, () => A.fire(false)), at(16.8, () => A.fire(true, 0.9)), at(16.86, () => A.fire(false)), at(17.4, () => A.select(1)),
      at(18.2, () => A.heal()),
      // the splatted come back about 5 s later
      at(8.0, () => A.back("bot_jeams")), at(9.4, () => A.back("KelpKid")), at(11.6, () => A.back("VexaRay")), at(13.2, () => A.back("Mossy")), at(15.6, () => A.back("Kiwi_K")), at(19.6, () => A.back("Brinely"))],
  },
  // 10-27: the finished look with every recommended pick (D31-D42) on today's live HUD: a full round at full size, no captions
  polishfinal: {
    dur: 26, tag: "The finished look (every recommended pick)",
    start: { intro: 0.3, keys: 1.3, weapons: 1.0, hp: 0.9 },
    init() { polishOn(); A.kills({ ...K_START, LiamBorn: [9, 4, 0] }); A.scores(86, 87); G.clock = 31.4; G.countdown = true; G.tag.kills = 9; G.tag.streak = 0; G.tag.killsPrev = 9; G.tag.streakPrev = 0; A.nxLand(0.85); },
    events: [at(2.4, () => A.fire(true, 0.1)), at(2.6, () => A.hit()), at(2.8, () => A.hit(true)), at(3.0, () => A.splat("bot_jeams", { head: true })), at(3.1, () => A.fire(false)),
      at(4.3, () => A.kill("Eva_cookie24", "KelpKid")),
      at(5.2, () => A.hostile(true)), at(5.6, () => A.fire(true, 0.12)), at(5.8, () => A.hit()), at(6.05, () => A.splat("VexaRay")), at(6.2, () => A.fire(false)), at(6.3, () => A.hostile(false)),
      at(7.2, () => A.meHit(0.3)),
      at(8.0, () => A.assist("Ottolu12", "Zest_99")),
      at(9.2, () => A.ads(true)), at(9.6, () => A.fire(true, 0.1)), at(9.85, () => A.hit()), at(10.1, () => A.hit(true)), at(10.3, () => A.splat("Kiwi_K", { head: true, dom: true })), at(10.45, () => A.fire(false)), at(11.0, () => A.ads(false)),
      at(11.8, () => A.squid(true)), at(12.2, () => A.swim(1)), at(13.0, () => A.swim(-1)), at(13.6, () => A.swim(0)), at(13.9, () => A.squid(false)),
      at(14.5, () => A.kill("SableTide", "Brinely")),
      at(15.0, () => A.select(3)), at(15.7, () => { A.fire(true, 0.9); A.hit(); }), at(15.76, () => A.fire(false)), at(15.95, () => A.splat("JadeJet")),
      at(16.6, () => A.fire(true, 0.9)), at(16.66, () => A.fire(false)), at(17.3, () => A.select(1)),
      at(18.3, () => A.kill("Eva_cookie24", "Pip_squid")), at(19.1, () => A.kill("Mossy", "WavoX")), at(19.9, () => A.kill("Eva_cookie24", "Tidebot")),
      at(20.6, () => A.heal()),
      at(22.0, () => A.fire(true, 0.1)), at(22.2, () => A.hit()), at(22.45, () => A.hit()), at(22.6, () => A.fire(false)), at(23.2, () => A.assist("Nori_77", "SableTide")),
      // the splatted come back about 5 s later
      at(8.0, () => A.back("bot_jeams")), at(9.3, () => A.back("KelpKid")), at(11.1, () => A.back("VexaRay")), at(13.0, () => A.back("Zest_99")), at(15.3, () => A.back("Kiwi_K")),
      at(19.5, () => A.back("Brinely")), at(20.9, () => A.back("JadeJet")), at(23.3, () => A.back("Pip_squid")), at(24.1, () => A.back("WavoX"))],
  },
  // the same finished look on a 19.5:9 phone (D29): two XP lines above the touch ability row, the crosshair centred
  polishphone: { dur: 2, still: true, start: { intro: -10, keys: -10, weapons: -10, hp: -10 },
    init() { G.phone = true; polishOn(); A.kills({ ...K_START }); G.clock = 111.4; G.ink.alpha = 1; G.ink.usedAt = 1e9; G.ink.rounds = 18; G.ink.level = G.ink.shown = 0.6; A.nxLand(-10); },
    events: [at(0, () => xpPush("Kill", REWARD.splat)), at(0.18, () => xpPush("Headshot", REWARD.headshot)),
      at(0.03, () => { addRow("Eva_cookie24", "Ottolu12"); addRow("LiamBorn", "bot_jeams"); addRow("Eva_cookie24", "Ottolu12"); addRow("LiamBorn", "Eva_cookie24"); })] },
  // a still at rest next to the Figma frame: the two XP lines as drawn (Kill over its Headshot) and the crosshair at rest
  polishfigma: { dur: 2, still: true, start: { intro: -10, keys: -10, weapons: -10, hp: -10 },
    init() { polishOn(); A.kills({ ...K_START }); G.clock = 111.4; G.ink.alpha = 1; G.ink.usedAt = 1e9; G.ink.rounds = 18; G.ink.level = G.ink.shown = 0.6; A.nxLand(-10); },
    events: [at(0, () => xpPush("Kill", REWARD.splat)), at(0.18, () => xpPush("Headshot", REWARD.headshot)),
      at(0.03, () => { addRow("Eva_cookie24", "Ottolu12"); addRow("LiamBorn", "bot_jeams"); addRow("Eva_cookie24", "Ottolu12"); addRow("LiamBorn", "Eva_cookie24"); })] },
  // a still of the frame at rest (the page's poster)
  figma: { dur: 2, still: true, start: { intro: -10, keys: -10, weapons: -10, hp: -10 },
    init() { A.kills({ ...K_START }); G.clock = 111.4; G.ink.alpha = 1; G.ink.usedAt = 1e9; G.ink.rounds = 18; G.ink.level = G.ink.shown = 0.6; },
    events: [at(0, () => annPush({ kind: "streak", name: "LiamBorn", team: "lime", n: 5, me: true, prio: 3 })), at(0.0, () => A.reward(REWARD.splat, "Splatted Eva_cookie24!")), at(0.01, () => A.reward(REWARD.headshot, "Headshot!", true)), at(0.02, () => A.reward(REWARD.dominating, "Dominating!", true)),
      at(0.03, () => { addRow("Eva_cookie24", "Ottolu12"); addRow("LiamBorn", "bot_jeams"); addRow("Eva_cookie24", "Ottolu12"); addRow("LiamBorn", "Eva_cookie24"); })] },
};

// ------------------------------------------------------------------ driver
function reset(name, captions) {
  feedE.innerHTML = ""; rosterE.querySelectorAll(".rc").forEach((e) => e.remove());
  G = newState();
  WP.reset();
  const d = DEMOS[name];
  G.demo = name;
  const st = d.start || {};
  G.introAt = st.intro != null ? st.intro : -100;
  G.intro.keys = st.keys != null ? st.keys : -100; G.intro.weapons = st.weapons != null ? st.weapons : -100; G.intro.hp = st.hp != null ? st.hp : -100;
  WP.A.show(G.intro.weapons);
  if (d.init) d.init();
  relayout(true);
  G.cam = d.cam || null;
  G.cap = captions ? d.cap || [] : [];
  G.events = (d.events || []).slice().sort((a, b) => a[0] - b[0]);
  G.ei = 0;
  if (captions && d.tag) { tagE.style.display = ""; tagE.textContent = d.tag; } else tagE.style.display = "none";
}
let current = null, currentCaps = false;
function run(t) {
  if (!G || t < G.t - 1e-9) reset(current, currentCaps);
  const dt = 1 / 240;
  while (G.t < t - 1e-9) step(Math.min(dt, t - G.t));
  render();
}
window.__gpDebug = () => ({ t: G.t, x: G.abil.x, g: G.abil.g, B: G.annB.cur && { text: G.annB.cur.text, at: G.annB.cur.at, exitAt: G.annB.cur.exitAt }, Bq: G.annB.queue.map((m) => m.text), A: G.annA.cur && { kind: G.annA.cur.kind, at: G.annA.cur.at } });
window.__gp = {
  durations: Object.fromEntries(Object.entries(DEMOS).map(([k, v]) => [k, v.dur])),
  demo(name, captions) { current = name; currentCaps = !!captions; G = null; run(0); },
  run,
  still(name, t) { current = name; currentCaps = false; G = null; run(t); },
};

(async () => {
  try { await document.fonts.load("53px FredokaLocal"); await document.fonts.load("800 27px Nunito"); await document.fonts.ready; } catch {}
  const imgs = ["talon", "pistol", "shotgun"].map((g) => `art/w/gun_${g}.png`).concat(["art/coin.png", "art/goo_plate.png", "art/points_lime.png", "art/points_pink.png", "art/card_lime.png", "art/card_pink.png", "art/ability_tidalslam.png", "art/ability_grenade.png", "art/rain_cloud.png", "art/map.png"]);
  await Promise.all(imgs.map((src) => new Promise((res) => { const i = new Image(); i.onload = res; i.onerror = res; i.src = src; })));
  ARC_L = arcFill.getTotalLength();
  for (const H of Object.values(KH)) { const box = parseFloat(H.lab.style.width) - 4, w = textW(H.lab.textContent, 25); if (w > box) H.lab.style.fontSize = (25 * box / w).toFixed(2) + "px"; }
  window.__gp.demo("figma", false);
  window.isReady = true;
})();
