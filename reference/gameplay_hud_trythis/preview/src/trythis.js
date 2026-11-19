// Trythis motion preview: the Figma frame "Trythis" (Splatoon UI > InkShot, group 1059:1884) drawn at its exact values,
// with the motion the plan proposes for the four parts it replaces: the top bar, the minimap, the ink arc ("ink
// recharging") and the kill feed. Everything else on the live HUD stays as it is (only the HP bar is drawn, for context).
// The scene clock is stepped by hand (window.__gp.run(t)), so every recorded frame is exact.
import * as K from "./kit.js";
import { LEAD } from "./leading.js";
import { makeWeapons } from "./weapons.js";
const { clamp, lerp, outCubic, outQuart, inCubic, inOutSine } = K;
const XH = window.Xhair;

// ------------------------------------------------------------------ helpers
const NS = "http://www.w3.org/2000/svg";
function el(tag, cls, parent, html) { const e = document.createElement(tag); if (cls) e.className = cls; if (html != null) e.innerHTML = html; if (parent) parent.appendChild(e); return e; }
function sv(tag, attrs, parent) { const e = document.createElementNS(NS, tag); for (const k in attrs) e.setAttribute(k, attrs[k]); if (parent) parent.appendChild(e); return e; }
const css = (e, o) => Object.assign(e.style, o);
const f2 = (v) => (Math.abs(v) < 1e-4 ? 0 : v).toFixed(2);
const u01 = (t, d) => clamp(t / d, 0, 1);
// a pop: from -> peak -> 1 (scale), over dur
function pop(t, dur = 0.3, from = 0, peak = 1.15) {
  if (t <= 0) return from;
  const u = t / dur;
  if (u >= 1) return 1;
  if (u < 0.55) return lerp(from, peak, outQuart(u / 0.55));
  return lerp(peak, 1, outCubic((u - 0.55) / 0.45));
}
// a quick swell and settle
function bump(t, dur = 0.28, peak = 1.15) {
  if (t <= 0 || t >= dur) return 1;
  const u = t / dur;
  return u < 0.3 ? lerp(1, peak, outQuart(u / 0.3)) : lerp(peak, 1, outCubic((u - 0.3) / 0.7));
}
const shake = (t, dur, amp, hz = 32) => (t <= 0 || t >= dur ? 0 : amp * (1 - t / dur) * Math.sin(2 * Math.PI * hz * t));
const fade = (t, dur) => (t <= 0 ? 0 : t >= dur ? 1 : t / dur);
const hex = (c) => { const n = parseInt(c.slice(1), 16); return [(n >> 16) & 255, (n >> 8) & 255, n & 255]; };
const mix = (a, b, u) => { const A = hex(a), B = hex(b); return `rgb(${A.map((v, i) => Math.round(lerp(v, B[i], u))).join(",")})`; };

// ------------------------------------------------------------------ the two teams (the frame: you are pink, on the left)
const TEAM = {
  pink: { ink: "#fd3ae4", light: "#ff8df2", hp: "#fd3ae4", name: "#ff5aaa", nameStroke: "rgba(58,4,32,0.55)", splat: "#f0388c",
    lead: "linear-gradient(#ffd6f8 0%, #ff8df2 50%, #de27c8 100%)", dot: "#fd3ae4" },
  green: { ink: "#a2f00c", light: "#c8ff5a", hp: "#a2f00c", name: "#6af25a", nameStroke: "rgba(10,58,6,0.55)", splat: "#46e83a",
    lead: "linear-gradient(#e1ff98 0%, #afff00 50%, #72cc00 100%)", dot: "#a2f00c" },
};
const AV = ["Liam", "Salty_Alt", "Yeti_og", "cosmicfox", "levi", "matt766", "rainBanana16", "redmoon", "theRealSanti", "wild_spark"];
const NAMES = {
  pink: ["Liam", "MARLO", "TIDE-9", "OKKO", "KELP", "BRINE", "SQUIDLY", "NORI", "WAVO", "PIP"],
  green: ["VEXA", "SABLE", "RIPTIDE", "FROND", "ZEST", "MOSS", "LIMO", "PEBBLE", "JADE", "KIWI"],
};
const GUNS = { "Ink AK": "InkAK", "Ink Burst Rifle": "InkBurstRifle", "Ink Shotgun": "InkShotgun", "Ink Sniper": "InkSniper", "Ink RPG": "InkRPG", "Ink Pistol": "InkPistol", "Ink Grenade": "InkGrenade" };
const gunRatio = {};

// ------------------------------------------------------------------ stage
const stage = document.getElementById("stage");
const view = el("div", "", stage); view.id = "view";
const capE = el("div", "cap", stage);
const tagE = el("div", "tag", stage); tagE.style.display = "none";

// ================================================================== TOP BAR (Figma Top Bar 1059:1902)
const topE = el("div", "abs", view); css(topE, { left: 0, top: 0, width: "1920px", height: "300px" });
// timer pill + clock + time
const timerE = el("div", "pill", topE); css(timerE, { left: "860px", top: "47.9px", width: "206.4px", height: "68px", borderRadius: "34px", transformOrigin: "50% 50%" });
const timerFlash = el("i", "flash", timerE);
const clockE = el("div", "abs", topE); css(clockE, { left: "879.5px", top: "64.9px", width: "31.6px", height: "34.2px", transformOrigin: "15.8px 19.7px" });
clockE.innerHTML = `<svg viewBox="0 0 31.6 34.2" width="31.6" height="34.2" style="overflow:visible">
<rect x="11.8" y="1.3" width="7.9" height="5.3" rx="1.3" fill="#fff" stroke="#0a0712" stroke-width="1.97"/>
<circle cx="15.8" cy="19.7" r="12.5" fill="none" stroke="#0a0712" stroke-width="6.58"/>
<circle cx="15.8" cy="19.7" r="12.5" fill="none" stroke="#fff" stroke-width="3.42"/>
<line class="hand" x1="15.8" y1="19.7" x2="15.8" y2="12.5" stroke="#fff" stroke-width="3.42" stroke-linecap="round"/></svg>`;
const handE = clockE.querySelector(".hand");
const timeBox = el("div", "timetext f", topE);
const timeA = el("span", "ot", timeBox), timeB = el("span", "ot", timeBox), timeC = el("span", "ot", timeBox);
const measureCtx = document.createElement("canvas").getContext("2d");
function textW(s, font) { measureCtx.font = font; return measureCtx.measureText(s).width; }
// score pills
function pctPill(x) {
  const e = el("div", "pill", topE); css(e, { left: x + "px", top: "130.4px", width: "104.4px", height: "41.3px", borderRadius: "20.64px", transformOrigin: "50% 50%" });
  const fl = el("i", "flash", e);
  const t = el("span", "pct f ot", e, "0");
  return { e, fl, t };
}
const pctPink = pctPill(369.5), pctGreen = pctPill(1440);
// turf meter
const meterE = el("div", "pill", topE); css(meterE, { left: "486.6px", top: "132.9px", width: "941.2px", height: "34.2px", borderRadius: "17px", transformOrigin: "50% 50%" });
const fillPink = el("div", "meterfill pink", meterE), fillGreen = el("div", "meterfill green", meterE);
const sweepPink = el("i", "sweep", fillPink), sweepGreen = el("i", "sweep", fillGreen);
const tickE = el("div", "abs", meterE); css(tickE, { left: "468.4px", top: "2.1px", width: "5px", height: "29px", background: "#fff", transformOrigin: "50% 50%" });
const M_L = 5.1, M_W = 931; // the fills' inner span inside the meter
// rosters: 10 a side; #1 next to the centre
const SLOT_STEP = 46.93;
// a card's left edge (the Figma Player groups: pink #1 at 899.6, green #1 at 961.7, #10 outermost)
const slotX = (team, rank) => (team === "pink" ? 899.6 - (rank - 1) * SLOT_STEP : 961.7 + (rank - 1) * SLOT_STEP);
const cardsE = el("div", "abs", topE); css(cardsE, { left: 0, top: 0 });
function makeCard(team, i) {
  const e = el("div", "card f", cardsE);
  const burst = el("i", "burst", e); burst.style.borderColor = TEAM[team].ink;
  const splat = el("img", "splat", e); splat.src = `art/card_${team}.svg`;
  const well = el("div", "well2", e);
  const av = el("img", "", well); av.src = `art/av/av_${AV[(i + (team === "green" ? 5 : 0)) % AV.length]}.png`;
  const hit = el("i", "hit", well);
  const x = el("div", "x ot", e, "X");
  const rank = el("div", "rank ot", e, "#1");
  const hpt = el("div", "hpt", e);
  const trail = el("i", "", hpt); trail.style.background = "rgba(244,255,208,0.85)";
  const fill = el("i", "", hpt); fill.style.background = TEAM[team].hp;
  const kills = el("div", "kills ot", e, "0");
  return { e, burst, splat, well, av, hit, x, rank, trail, fill, kills };
}
// Leading! (Group 499, 2026-10-19 redesign): a jelly splat + droplet + "Leading!" 35 px, tilted 13 deg, outside the left
// score pill as drawn; the other team's copy is mirrored outside the right pill (text kept readable), each in its ink
const leadSvg = sv("svg", { class: "inkarc", viewBox: "0 0 1920 1080" }, topE);
const ldefs = sv("defs", {}, leadSvg);
const LEAD_INK = {
  pink: { body: "#f905d9", inner: "#a50078", drop: "#f702d4", hi: "#faaff5" },
  green: { body: "#9fe80a", inner: "#3d6b00", drop: "#98e206", hi: "#e9ffb5" },
};
ldefs.innerHTML = ["pink", "green"].map((t) => `<filter id="lIn_${t}" x="-10%" y="-10%" width="120%" height="120%">
<feOffset dy="-2.5" in="SourceAlpha" result="off"/><feGaussianBlur in="off" stdDeviation="1.67" result="blur"/>
<feComposite in="SourceAlpha" in2="blur" operator="out" result="band"/><feFlood flood-color="${LEAD_INK[t].inner}" flood-opacity="0.171" result="col"/>
<feComposite in="col" in2="band" operator="in" result="shadow"/><feMerge><feMergeNode in="SourceGraphic"/><feMergeNode in="shadow"/></feMerge></filter>`).join("")
  + `<filter id="lTxt" x="-20%" y="-20%" width="140%" height="160%"><feDropShadow dx="0" dy="3.16" stdDeviation="0" flood-color="#0a0712" flood-opacity="0.85"/></filter>`;
const LC = { x: 251.95, y: 163.85 }; // the badge's middle (its Figma box 134, 68.4, 235.9 x 190.9)
const DROP_C = { x: 171.3, y: 219.0 }; // the droplet's middle
const mtx = (m) => `matrix(${m.join(" ")})`;
function textMatrix(mirror) {
  const [a, b, c, d, e, f] = LEAD.text.m, cx = LEAD.text.w / 2, cy = LEAD.text.h / 2;
  if (!mirror) return LEAD.text.m;
  const X = 1920 - (a * cx + c * cy + e), Y = b * cx + d * cy + f;
  return [a, -b, -c, d, X - (a * cx - c * cy), Y - (-b * cx + d * cy)];
}
function buildLead(team, mirror) {
  const ink = LEAD_INK[team];
  const root = sv("g", {}, leadSvg);
  const art = sv("g", mirror ? { transform: "translate(1920 0) scale(-1 1)" } : {}, root);
  const S = LEAD.splat;
  sv("path", { d: S.d, transform: mtx(S.m), fill: "none", stroke: "#000", "stroke-width": 6, "stroke-linejoin": "round" }, art);
  sv("path", { d: S.d, transform: mtx(S.m), fill: ink.body, filter: `url(#lIn_${team})` }, art);
  const cp = sv("clipPath", { id: `lClip_${team}`, clipPathUnits: "userSpaceOnUse" }, ldefs);
  sv("path", { d: S.d, transform: mtx(S.m) }, cp);
  sv("path", { d: S.d, transform: mtx(S.m), fill: "none", stroke: "#fff", "stroke-opacity": 0.5, "stroke-width": 6, "clip-path": `url(#lClip_${team})` }, art);
  for (const g of LEAD.glosses) sv("path", { d: g.d, transform: mtx(g.m), fill: "#faffff", "fill-opacity": g.a }, art);
  const dropG = sv("g", {}, art);
  const dm = LEAD.droplet, dg = sv("g", { transform: `${mtx(dm.m)} translate(${dm.offset} ${dm.offset})` }, dropG);
  sv("path", { d: dm.paths[0].d, fill: ink.drop, stroke: "#000", "stroke-width": 1 }, dg);
  sv("path", { d: dm.paths[1].d, fill: "none", stroke: "#fff", "stroke-opacity": 0.5, "stroke-width": 0.5 }, dg);
  sv("path", { d: dm.paths[2].d, fill: ink.hi, "fill-opacity": 0.75 }, dg);
  const text = sv("text", { transform: mtx(textMatrix(mirror)), x: LEAD.text.w / 2, y: LEAD.text.h / 2 + 1, "text-anchor": "middle", "dominant-baseline": "central",
    "font-family": "FredokaLocal, Fredoka, sans-serif", "font-size": LEAD.text.size, fill: "#fff", stroke: "#0a0712", "stroke-width": 7.84, "stroke-linejoin": "round", "paint-order": "stroke", filter: "url(#lTxt)" }, root);
  text.textContent = "Leading!";
  return { root, dropG, mirror, c: mirror ? { x: 1920 - LC.x, y: LC.y } : LC };
}
const LEADS = { pink: buildLead("pink", false), green: buildLead("green", true) };

// ================================================================== MINIMAP (Figma Minimap 1059:2000), moved up 56.7 px (D8)
const MM_DY = -56.7;
const MM = { x: 86.4, y: 766.1 + MM_DY };
const MM_C = { x: MM.x + 22.1 + 112.3, y: MM.y + 20.1 + 112.3 }; // the circle's centre on screen
const mmE = el("div", "mm", view); css(mmE, { left: MM.x + "px", top: MM.y + "px", width: "260px", height: "260px", transformOrigin: `${22.1 + 112.3}px ${20.1 + 112.3}px` });
const mmOutline = el("i", "outline", mmE);
const mapSvg = sv("svg", { class: "map", viewBox: "0 0 224.6 224.6" }, mmE);
const defs = sv("defs", {}, mapSvg);
const clip = sv("clipPath", { id: "mclip" }, defs); sv("circle", { cx: 112.3, cy: 112.3, r: 112.3 }, clip);
const revealMask = sv("mask", { id: "mreveal" }, defs);
const revealPath = sv("path", { fill: "#fff" }, revealMask);
const mapClip = sv("g", { "clip-path": "url(#mclip)" }, mapSvg);
const mapReveal = sv("g", { mask: "url(#mreveal)" }, mapClip);
sv("rect", { x: -10, y: -10, width: 245, height: 245, fill: "#d93cc6" }, mapReveal);
const world = sv("g", {}, mapReveal);
const markers = sv("g", {}, mapReveal);
const fixedG = sv("g", {}, mapReveal);
sv("circle", { cx: 112.3, cy: 112.3, r: 110.8, fill: "none", stroke: "#ebeffa", "stroke-width": 3 }, mapSvg);
const mpill = el("div", "pill mpill", mmE); el("span", "f ot", mpill, "MAP");
const mkey = el("div", "key f", mmE); el("span", "", mkey, "M");
const bigE = el("div", "bigmap", view);
const bigCard = el("div", "card2", bigE); el("span", "f ot", bigCard, "The big map opens (Teleporting screen)");

// the world (Figma Map frame coords, extended beyond the circle so the map can turn and scroll)
const GREEN_TURF = "M 0 0 L 234.24 0 L 234.24 100.31 L 230.4 94.69 L 226.56 91.13 L 222.72 90.21 L 218.88 91.06 L 215.04 91.94 L 211.2 91.28 L 207.36 88.62 L 203.52 84.86 L 199.68 81.86 L 195.84 81.34 L 192 83.96 L 188.16 88.9 L 184.32 94.22 L 180.48 97.86 L 176.64 98.69 L 172.8 97.06 L 168.96 94.47 L 165.12 92.75 L 161.28 92.95 L 157.44 94.74 L 153.6 96.62 L 149.76 96.74 L 145.92 93.95 L 142.08 88.53 L 138.24 82.11 L 134.4 76.81 L 130.56 74.24 L 126.72 74.63 L 122.88 76.82 L 119.04 78.92 L 115.2 79.41 L 111.36 77.97 L 107.52 75.64 L 103.68 74.22 L 99.84 75.2 L 96 78.9 L 92.16 84.15 L 88.32 88.91 L 84.48 91.27 L 80.64 90.42 L 76.8 87.07 L 72.96 83 L 69.12 80.05 L 65.28 79.16 L 61.44 79.85 L 57.6 80.55 L 53.76 79.55 L 49.92 76.01 L 46.08 70.51 L 42.24 64.83 L 38.4 61.04 L 34.56 60.41 L 30.72 62.8 L 26.88 66.68 L 23.04 70.06 L 19.2 71.47 L 15.36 70.77 L 11.52 69.15 L 7.68 68.37 L 3.84 69.74 L 0 73.27 L 0 0 Z";
const GREEN_BLOB_A = "M 38.4 108.48 L 40.87 111.58 L 40.9 114.95 L 38.31 117.41 L 34.51 118.52 L 31.04 118.95 L 28.29 119.57 L 25.75 120.42 L 23.04 120.84 L 20.33 120.42 L 17.79 119.57 L 15.04 118.95 L 11.56 118.52 L 7.76 117.41 L 5.18 114.95 L 5.22 111.58 L 7.68 108.48 L 10.74 106.34 L 12.52 104.67 L 12.77 102.48 L 12.79 99.51 L 13.97 96.6 L 16.53 94.73 L 19.76 94.06 L 23.04 93.96 L 26.32 94.06 L 29.55 94.73 L 32.11 96.6 L 33.29 99.51 L 33.31 102.48 L 33.56 104.67 L 35.35 106.34 L 38.4 108.48 Z";
const GREEN_BLOB_B = "M 218 96 L 220.63 98.06 L 223.39 100.92 L 223.57 104.01 L 220.22 106.16 L 214.77 106.75 L 209.44 106.32 L 205.23 105.94 L 201.6 106.08 L 197.86 106.27 L 194.12 105.85 L 190.83 104.8 L 187.7 103.58 L 183.91 102.45 L 179.46 101 L 176.01 98.78 L 175.76 96 L 179.2 93.57 L 184.36 92.1 L 188.45 91.21 L 190.35 89.86 L 191.3 87.59 L 193.28 85.04 L 196.99 83.35 L 201.6 83.04 L 206.1 83.67 L 210.28 84.57 L 214.29 85.64 L 217.57 87.29 L 219.04 89.65 L 218.48 92.19 L 217.44 94.28 L 218 96 Z";
const PINK_BLOBS = ["M 80.05 15.21 L 77.29 17.92 L 74.7 20.18 L 72.54 22.3 L 69.95 24.18 L 66.5 25.34 L 62.76 25.81 L 59.35 26.37 L 55.86 27.77 L 51.34 29.68 L 45.83 30.62 L 40.99 29.37 L 38.7 26.13 L 39.08 22.34 L 40.15 19.35 L 39.8 17.24 L 37.81 15.21 L 35.86 12.68 L 35.68 9.89 L 37.42 7.37 L 40.08 5.17 L 43.03 2.99 L 46.59 0.97 L 51.11 0 L 55.86 0.89 L 59.58 3.31 L 61.99 5.79 L 64.45 7.02 L 68.57 7.12 L 74.2 7.41 L 79.18 9.06 L 81.23 12 L 80.05 15.21 Z",
  "M 27.04 24.81 L 25.62 26.73 L 23.44 28.18 L 21.53 29.36 L 19.94 30.52 L 18.17 31.52 L 16.02 32.04 L 13.8 32.11 L 11.7 32.27 L 9.37 32.92 L 6.37 33.72 L 3.05 33.77 L 0.6 32.5 L 0 30.22 L 0.96 27.89 L 2.06 26.14 L 2.08 24.81 L 1.14 23.36 L 0.38 21.56 L 0.78 19.76 L 2.29 18.3 L 4.31 17.15 L 6.47 16.07 L 8.93 15.17 L 11.7 14.99 L 14.24 15.97 L 15.92 17.75 L 16.92 19.41 L 18.24 20.28 L 20.75 20.62 L 24.02 21.28 L 26.54 22.77 L 27.04 24.81 Z",
  "M 113.28 19.05 L 112.1 20.24 L 111.51 21.35 L 111.75 22.88 L 111.99 24.97 L 111.16 26.99 L 108.98 28.04 L 106.23 27.73 L 103.86 26.59 L 102.09 25.53 L 100.47 25 L 98.66 24.71 L 96.86 24.14 L 95.48 23.12 L 94.48 21.88 L 93.41 20.56 L 92.16 19.05 L 91.38 17.24 L 92 15.48 L 94.19 14.35 L 97.06 14.11 L 99.42 14.22 L 100.9 13.85 L 102.11 12.66 L 103.86 11.23 L 106.21 10.46 L 108.56 10.81 L 110.39 11.94 L 111.8 13.28 L 113.04 14.59 L 113.99 16 L 114.13 17.56 L 113.28 19.05 Z"];
function buildWorld() {
  // the green half: the Figma wave, continued left and right by a matching wave so the map can turn and scroll
  const nums = GREEN_TURF.match(/-?\d+(\.\d+)?/g).map(Number);
  const pts = []; for (let i = 0; i < nums.length; i += 2) pts.push([nums[i] - 4.8, nums[i + 1] - 6.72]);
  const wave = pts.slice(2, pts.length - 1); // (229.44, 93.59) ... (-4.8, 66.55), right to left
  const right = [], left = [];
  for (let x = 560; x > 229.44 + 1; x -= 6) right.push([x, 93.59 + 7 * Math.sin((x - 229.44) / 19) + 5 * Math.sin((x - 229.44) / 47)]);
  for (let x = -4.8 - 6; x >= -340; x -= 6) left.push([x, 66.55 + 8 * Math.sin((-4.8 - x) / 21) - 4 * Math.sin((-4.8 - x) / 53)]);
  const all = [[-340, -340], [560, -340], ...right, ...wave, ...left, [-340, left[left.length - 1][1]]];
  sv("path", { d: "M " + all.map((p) => p[0].toFixed(2) + " " + p[1].toFixed(2)).join(" L ") + " Z", fill: "#8edc12" }, world);
  const blob = (d, x, y, fill, s = 1) => sv("path", { d, fill, transform: `translate(${x} ${y}) scale(${s})` }, world);
  blob(GREEN_BLOB_A, -4.8, -6.72, "#8edc12"); blob(GREEN_BLOB_B, -4.8, -6.72, "#8edc12");
  PINK_BLOBS.forEach((d) => blob(d, 58.38, 26.07, "#d93cc6"));
  // more ink beyond the circle
  blob(PINK_BLOBS[0], -150, -40, "#d93cc6", 1.2); blob(PINK_BLOBS[2], 210, -120, "#d93cc6"); blob(PINK_BLOBS[1], 300, 10, "#d93cc6", 1.4);
  blob(GREEN_BLOB_A, -160, 150, "#8edc12", 1.3); blob(GREEN_BLOB_B, 160, 200, "#8edc12"); blob(GREEN_BLOB_A, 120, 300, "#8edc12", 1.1);
  // blocks (black 16 %) and walls (#0A0712 85 %): the Figma ones, then more around
  const rect = (x, y, w, h, r, fill) => sv("rect", { x, y, width: w, height: h, rx: r, fill }, world);
  [[85.4, 29.8, 69.1, 67.2], [0, 97, 49.9, 36.5], [91.2, 149.8, 38.4, 33.6], [174.7, 121, 33.6, 33.6],
    [-130, 30, 60, 50], [260, 20, 50, 62], [300, 170, 72, 40], [-90, 210, 52, 48], [130, 290, 64, 40], [10, 320, 40, 52], [250, 320, 52, 42], [-60, -120, 70, 40], [150, -110, 46, 60]]
    .forEach(([x, y, w, h]) => rect(x, y, w, h, 3, "rgba(0,0,0,0.16)"));
  [[104.6, 56.7, 17.3, 7.7], [147.8, 130.6, 6.7, 22.1], [109.4, 193, 24, 9.6], [11.5, 159.4, 7.7, 19.2],
    [-100, 120, 20, 8], [280, 110, 8, 22], [60, 260, 24, 9], [210, 250, 8, 20], [-40, -60, 22, 8], [230, -40, 8, 22]]
    .forEach(([x, y, w, h]) => rect(x, y, w, h, 1.5, "rgba(10,7,18,0.85)"));
}
buildWorld();
const spreadG = sv("g", {}, world); // ink that spreads in during the demo
// the fixed overlay: view cone + you (Figma Player 1059:2014, View Cone 1059:2013)
const coneE = sv("path", { d: "M 112.3 110.4 L 81.6 68.2 L 143 68.2 Z", fill: "rgba(255,255,255,0.16)" }, fixedG);
sv("path", { d: "M 112.3 102.7 L 120.94 121.9 L 112.3 117.1 L 103.66 121.9 Z", fill: "#fff", stroke: "#0a0712", "stroke-width": 2, "stroke-linejoin": "round" }, fixedG);

// ================================================================== INK ARC (Figma Ink Arc 1059:1993) + the live crosshair rig
const XH_BOX = 400, XH_RES = 3;
const crossE = el("canvas", "abs", view);
crossE.width = crossE.height = XH_BOX * XH_RES;
css(crossE, { width: XH_BOX + "px", height: XH_BOX + "px", left: 960 - XH_BOX / 2 + "px", top: 540 - XH_BOX / 2 + "px" });
const crossCtx = crossE.getContext("2d");
const arcSvg = sv("svg", { class: "inkarc", viewBox: "0 0 1920 1080" }, view);
const ARC_D = "M 0 0 C 7.681 11.829 11.769 25.63 11.769 39.734 C 11.769 53.838 7.681 67.64 0 79.469";
const ARC_UP = "M 0 79.469 C 7.681 67.64 11.769 53.838 11.769 39.734 C 11.769 25.63 7.681 11.829 0 0"; // filled from the bottom
const arcTilt = sv("g", {}, arcSvg); // turns about the screen centre (the live squid tilt)
const arcG = sv("g", {}, arcTilt); // shake + pop about the arc's middle
const arcLocal = sv("g", { transform: "translate(981.2 497.2)" }, arcG);
sv("path", { d: ARC_D, fill: "none", stroke: "#0a0712", "stroke-width": 11.52, "stroke-linecap": "round" }, arcLocal);
const arcTrack = sv("path", { d: ARC_D, fill: "none", stroke: "#2a2440", "stroke-width": 6.72, "stroke-linecap": "round" }, arcLocal);
const arcRed = sv("path", { d: ARC_UP, fill: "none", stroke: "#ff4b4b", "stroke-width": 6.72, "stroke-linecap": "round", opacity: 0 }, arcLocal);
const arcGhost = sv("path", { d: ARC_UP, fill: "none", stroke: "#ffc6f7", "stroke-width": 6.72, "stroke-linecap": "round" }, arcLocal);
const arcFill = sv("path", { d: ARC_UP, fill: "none", stroke: TEAM.pink.ink, "stroke-width": 6.72, "stroke-linecap": "round" }, arcLocal);
const arcHi = sv("path", { d: ARC_UP, fill: "none", stroke: TEAM.pink.light, "stroke-width": 2.11, "stroke-linecap": "round", transform: "translate(1.4 0.6)" }, arcLocal);
const arcCost = sv("path", { d: ARC_UP, fill: "none", stroke: "#fff", "stroke-width": 6.72, "stroke-linecap": "round", opacity: 0 }, arcLocal);
const arcShine = sv("path", { d: ARC_UP, fill: "none", stroke: "#fff", "stroke-width": 7.6, "stroke-linecap": "round", opacity: 0 }, arcLocal);
const bubG = sv("g", {}, arcLocal);
const menisc = sv("circle", { r: 2.6, fill: "#fff", opacity: 0 }, arcLocal);
let ARC_L = 85;

// ================================================================== KILL FEED (Figma Kill 1 / Kill 2 / Special Ready)
const feedE = el("div", "abs", view); css(feedE, { left: 0, top: 0, width: "1920px", height: "1080px" });
const feedDefs = sv("svg", { width: 0, height: 0, style: "position:absolute" }, document.body);
feedDefs.innerHTML = `<defs>
<linearGradient id="kNormal" x1="0" x2="1"><stop offset="0" stop-color="#2a2c34" stop-opacity="0"/><stop offset="0.35" stop-color="#2a2c34" stop-opacity="0.8"/><stop offset="1" stop-color="#1e2026" stop-opacity="0.92"/></linearGradient>
<linearGradient id="kGold" x1="0" x2="1"><stop offset="0" stop-color="#ffe36b" stop-opacity="0"/><stop offset="0.35" stop-color="#ffe36b" stop-opacity="0.95"/><stop offset="1" stop-color="#ffb31a" stop-opacity="1"/></linearGradient>
<linearGradient id="kRed" x1="0" x2="1"><stop offset="0" stop-color="#ff5d67" stop-opacity="0"/><stop offset="0.35" stop-color="#ff5d67" stop-opacity="0.95"/><stop offset="1" stop-color="#d41f35" stop-opacity="1"/></linearGradient>
<linearGradient id="kGloss" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="0.1"/><stop offset="0.5" stop-color="#fff" stop-opacity="0"/></linearGradient>
</defs>`;
const FEED_RIGHT = 1889.7, FEED_Y = 217, FEED_STEP = 38.4, FEED_MAX = 5, FEED_LIFE = 8;
const SPLAT_D = "M 13.68 0 L 15.12 5.04 L 20.16 1.44 L 18.72 6.48 L 25.2 5.76 L 20.88 9.36 L 25.92 12.96 L 19.44 12.24 L 20.88 18 L 15.84 14.4 L 12.96 19.44 L 10.8 14.4 L 5.04 17.28 L 7.2 12.24 L 0 12.24 L 5.04 8.64 L 0.72 4.32 L 7.2 5.76 L 6.48 0.72 L 10.8 5.04 L 13.68 0 Z";
const NAME_FONT = "italic 800 23.4px Barlow";
function nameSpan(row, text, team, x, look) {
  const s = el("span", "kn", row, text);
  const c = look === "gold" ? ["#1d1230", "3px rgba(255,240,190,0.55)"] : look === "red" ? ["#ffffff", "3px rgba(60,4,12,0.6)"] : [TEAM[team].name, `3px ${TEAM[team].nameStroke}`];
  css(s, { left: x + "px", color: c[0], webkitTextStroke: c[1], textShadow: look === "gold" ? "none" : "" });
  return s;
}

// the live HP bar (context only) + version line
const hpE = el("div", "hpbar f", view);
const hpTrail = el("i", "trail", hpE), hpFill = el("i", "fill", hpE);
const hpTxt = el("span", "ot", hpE, "200 / 200");
el("div", "version f", view, "v12544 (BETA) • United States • 31ms");

// ================================================================== KEY HINTS (Figma Key Hints 1075:2297), bottom right
const keysE = el("div", "abs", view); css(keysE, { left: 0, top: 0, width: "1920px", height: "1080px" });
function keyHint(label, lx, lw, capX, key, light) {
  const lab = el("div", "klab f", keysE, label); css(lab, { left: lx + "px", top: "1030px", width: lw + "px" });
  lab.dataset.box = lw;
  const cap = el("div", "kcap f", keysE); css(cap, { left: capX + "px", top: "1029px" });
  const t1 = el("div", "kt", cap, key);
  let lightE = null, t2 = null;
  if (light) { lightE = el("div", "klight", cap); t2 = el("div", "kt", lightE, key); }
  const flash = el("div", "kflash", cap);
  return { lab, cap, t1, t2, lightE, flash, lx, capX };
}
const KH = {
  set: keyHint("Settings", 1284, 91, 1378, "K", false),
  tab: keyHint("Leaderbord", 1427, 132, 1562, "TAB", false),
  g: keyHint("Grenade", 1612, 97, 1712, "G", true),
  l: keyHint("Lobby", 1762, 71, 1836, "L", false),
};

// ================================================================== WEAPON SLOTS (Figma WeaponSlots 1098:2766, §7b)
const WP = makeWeapons(view);

// ================================================================== state
let G = null;
function newState() {
  const roster = {};
  for (const team of ["pink", "green"]) {
    roster[team] = NAMES[team].map((name, i) => ({
      team, name, rank: i + 1, me: team === "pink" && i === 0 ? true : false,
      x: new K.Spring(slotX(team, i + 1), 170, 26), hopAt: -9, hopDir: 0, killAt: -9,
      hp: 1, shown: 1, trail: 1, trailHold: 0, alive: true, deadAt: -9, backAt: -9, hitAt: -9, kills: 10 - i, view: null,
    }));
  }
  return {
    t: 0, demo: null,
    intro: { top: -100, map: -100, hp: -100 },
    clock: 134, clockShown: "", clockPrev: "", clockAt: -9, secAt: -9, secTicks: 0,
    score: { pink: 43, green: 47 }, from: { pink: 43, green: 47 }, scoreAt: { pink: -9, green: -9 },
    share: new K.Spring(43 / 90, 60, 15.5), sweepAt: { pink: -9, green: -9 }, tickAt: -9,
    lead: "green", leadFrom: null, leadAt: -9, wiggleAt: 2, leadSide: { pink: { landAt: null, dryAt: null }, green: { landAt: -100, dryAt: null } },
    feedShift: new K.Spring(52, 170, 26),
    keys: { introAt: -100, device: "kb", devAt: -9, tab: { downAt: -9, upAt: -9 }, g: { downAt: -9, upAt: -9, coolFrom: -100, coolDur: 10, refuseAt: -9 },
      l: { downAt: -9, upAt: -9, refuseAt: -9, okAt: -9 }, set: { downAt: -9, upAt: -9, okAt: -9 }, setKey: "K",
      shift: new K.Spring(0, 170, 26), shiftS: new K.Spring(0, 170, 26) },
    roster,
    map: { heading: 0, hTarget: 0, pos: { x: 112.3, y: 112.3 }, vel: { x: 0, y: 0 }, mates: [
      { x: 104.65, y: 84.55, alive: true, deadAt: -9, backAt: -9 }, { x: 185.25, y: 110.45, alive: true, deadAt: -9, backAt: -9 },
      { x: 60, y: 210, alive: true, deadAt: -9, backAt: -9 }],
      enemies: [{ x: 148.8, y: 53.8, at: -100, until: 1e9 }], flag: null, spreads: [], keyAt: -9, openAt: -9, closeAt: -9 },
    ink: { mag: 30, rounds: 30, level: 1, shown: 1, ghost: 1, ghostHold: 0, refillAt: 1e9, nextRound: 0, roundEvery: 1.6 / 30, refilling: false,
      reloadAt: -9, reloadDur: 1.6, reloadFrom: 0, reloading: false, fullAt: -9, usedAt: -9, refuseAt: -9,
      squid: false, lateral: 0, alpha: 0, firing: false, fireEvery: 0.1, nextShot: 0, bubbles: [], nextBubble: 0, rng: K.rng(7) },
    feed: [],
    hp: { v: 1, shown: 1, trail: 1, hold: 0 },
    xh: XH ? XH.create({ style: "Rifle", mag: 30, ink: [253, 58, 228] }) : null,
    cam: null, cap: [], events: [], ei: 0,
  };
}

// ------------------------------------------------------------------ actions (the demos call these)
const A = {
  introTop(at) { G.intro.top = at; },
  introMap(at) { G.intro.map = at; },
  setClock(s) { G.clock = s; G.clockJump = true; },
  score(team, n) {
    const before = G.lead;
    G.from[team] = G.score[team]; G.score[team] += n; G.scoreAt[team] = G.t; G.sweepAt[team] = G.t; G.tickAt = G.t;
    G.share.target = G.score.pink / Math.max(1, G.score.pink + G.score.green);
    const lead = G.score.pink === G.score.green ? null : G.score.pink > G.score.green ? "pink" : "green";
    if (lead !== before) setLead(lead, before);
  },
  hit(team, i, amount) {
    const c = G.roster[team][i]; if (!c.alive) return;
    c.hp = Math.max(0, c.hp - amount); c.hitAt = G.t; c.trailHold = G.t + 0.35;
    if (c.hp <= 0) { c.alive = false; c.deadAt = G.t; }
  },
  back(team, i) { const c = G.roster[team][i]; c.alive = true; c.hp = 1; c.backAt = G.t; },
  setKills(team, i, k) {
    const list = G.roster[team]; if (k > list[i].kills) list[i].killAt = G.t; list[i].kills = k;
    const order = list.slice().sort((a, b) => b.kills - a.kills || a.rank - b.rank);
    order.forEach((c, r) => { const nr = r + 1; if (nr !== c.rank) { c.hopAt = G.t; c.hopDir = Math.sign(c.rank - nr); c.rank = nr; c.x.target = slotX(team, nr); } });
  },
  turn(deg) { G.map.hTarget = deg; },
  walk(vx, vy) { G.map.vel = { x: vx, y: vy }; },
  mateMove(i, vx, vy) { G.map.mates[i].vx = vx; G.map.mates[i].vy = vy; },
  mateDie(i) { const m = G.map.mates[i]; m.alive = false; m.deadAt = G.t; },
  mateBack(i, sx, sy) { const w = toWorld(sx, sy); const m = G.map.mates[i]; Object.assign(m, { alive: true, backAt: G.t, x: w.x, y: w.y, vx: 0, vy: 0 }); },
  spot(sx, sy, dur = 1e9) { const w = toWorld(sx, sy); G.map.enemies.push({ x: w.x, y: w.y, at: G.t, until: G.t + dur }); },
  dive(i) { G.map.enemies[i].until = G.t; },
  spread(sx, sy, s = 1) {
    const w = toWorld(sx, sy);
    const g = sv("path", { d: PINK_BLOBS[G.map.spreads.length % 3], fill: "#d93cc6" }, spreadG);
    G.map.spreads.push({ g, x: w.x - 40 * s, y: w.y - 15 * s, s, at: G.t });
  },
  flag(sx, sy, team) { const w = toWorld(sx, sy); G.map.flag = { x: w.x, y: w.y, team, at: G.t, takenAt: -9, by: null }; },
  takeFlag(team) { const f = G.map.flag; f.takenAt = G.t; f.by = team; },
  pressM() { G.map.keyAt = G.t; G.map.openAt = G.t; },
  closeM() { G.map.keyAt = G.t; G.map.closeAt = G.t; },
  fire(on, every) { G.ink.firing = on; if (every) G.ink.fireEvery = every; G.ink.nextShot = G.t; },
  reload() { const k = G.ink; k.reloading = true; k.reloadAt = G.t; k.reloadFrom = k.level; k.usedAt = G.t; },
  refuse() { G.ink.refuseAt = G.t; G.ink.usedAt = G.t; },
  squid(on) { G.ink.squid = on; },
  lateral(v) { G.ink.lateral = v; },
  kill(by, byTeam, victim, vTeam, gun) { addRow({ kind: "kill", by, byTeam, victim, vTeam, gun }); },
  event(who, team, text) { addRow({ kind: "event", by: who, byTeam: team, text }); },
  meHit(amount) { const h = G.hp; h.v = Math.max(0, h.v - amount); h.hold = G.t + 0.35; },
  holdTab(dur) { const k = G.keys.tab; k.downAt = G.t; k.upAt = G.t + dur; },
  pressG() {
    const g = G.keys.g; g.downAt = G.t; g.upAt = G.t + 0.08;
    if (G.t >= g.coolFrom + g.coolDur) g.coolFrom = G.t + 0.06; else g.refuseAt = G.t; // a press while cooling is refused
  },
  pressL(ok) { const l = G.keys.l; l.downAt = G.t; l.upAt = G.t + 0.08; if (ok) l.okAt = G.t; else l.refuseAt = G.t; },
  pressSettings() { const k = G.keys.set; k.downAt = G.t; k.upAt = G.t + 0.08; k.okAt = G.t; },
  // gamepad: the hints with no pad button fold away; Grenade and Settings slide right to stay right-aligned
  device(d) { G.keys.device = d; G.keys.devAt = G.t; G.keys.shift.target = d === "pad" ? 124 : 0; G.keys.shiftS.target = d === "pad" ? 308 : 0; },
};

function setLead(lead, before) {
  G.leadFrom = before; G.lead = lead; G.leadAt = G.t;
  if (before) G.leadSide[before].dryAt = G.t;
  if (lead) G.leadSide[lead] = { landAt: G.t + (before ? 0.12 : 0), dryAt: null };
  G.feedShift.target = lead === "green" ? 52 : 0; // the right badge would sit on the top two feed rows: the feed steps down
}
function addRow(o) {
  const row = el("div", "krow", feedE);
  const mine = o.kind === "kill" && o.by === "Liam", died = o.kind === "kill" && o.victim === "Liam";
  const look = mine ? "kGold" : died ? "kRed" : "kNormal";
  let w, parts = [];
  if (o.kind === "kill") {
    const wK = textW(o.by, NAME_FONT), wV = textW(o.victim, NAME_FONT);
    const wG = 21 * (gunRatio[o.gun] || 2);
    w = 89 + wK + 6.5 + wG + 8.7 + 28.8 + 7.5 + wV + 15;
    let x = 89;
    const look = mine ? "gold" : died ? "red" : null;
    const k = nameSpan(row, o.by, o.byTeam, x, look); x += wK + 6.5;
    const g = el("img", "kg", row); g.src = `art/guns/${GUNS[o.gun] || "InkAK"}.png`; css(g, { left: x + "px", width: wG + "px", filter: mine ? "brightness(0.12)" : "" }); x += wG + 8.7;
    const s = sv("svg", { class: "ks", viewBox: "0 0 28.8 21.6" }, row); s.style.left = x + "px"; s.style.filter = `drop-shadow(0 0 3px ${TEAM[o.byTeam].splat}80)`;
    s.innerHTML = `<g fill="${TEAM[o.byTeam].splat}"><path transform="translate(1.5 1.4)" d="${SPLAT_D}"/><circle cx="25.9" cy="2.8" r="1.44"/><circle cx="2.85" cy="19.35" r="1.15"/></g>`;
    x += 28.8 + 7.5;
    const v = nameSpan(row, o.victim, o.vTeam, x, look);
    parts = [{ e: k, at: 0.06, kind: "slide" }, { e: g, at: 0.1, kind: "slide" }, { e: s, at: 0.14, kind: "splat" }, { e: v, at: 0.2, kind: "stamp" }];
  } else {
    const wP = textW(o.by, NAME_FONT), wE = textW(o.text, "italic 800 22.1px Barlow");
    w = 77 + wP + 8 + wE + 14;
    const p = nameSpan(row, o.by, o.byTeam, 77);
    const ev = el("span", "kn", row, o.text); css(ev, { left: 77 + wP + 8 + "px", fontSize: "22.1px", color: "#c8cad0", webkitTextStroke: "3px rgba(10,10,16,0.55)" });
    const hi = el("span", "kn", ev, o.text); css(hi, { left: 0, top: 0, fontSize: "22.1px", color: "#ffffff", webkitTextStroke: "0px transparent", textShadow: "none",
      webkitMaskImage: "linear-gradient(100deg, transparent 40%, #000 50%, transparent 60%)", webkitMaskSize: "300% 100%", webkitMaskRepeat: "no-repeat" });
    parts = [{ e: p, at: 0.06, kind: "slide" }, { e: ev, at: 0.12, kind: "slide", shimmer: hi }];
  }
  const strip = sv("svg", { class: "strip", viewBox: `0 0 ${w.toFixed(1)} 33.6`, width: w.toFixed(1) }, row);
  row.insertBefore(strip, row.firstChild);
  const path = `M 0 0 H ${w.toFixed(1)} V 24.96 L ${(w - 8.64).toFixed(1)} 33.6 H 0 Z`;
  sv("path", { d: path, fill: `url(#${look})` }, strip);
  sv("path", { d: path, fill: "url(#kGloss)" }, strip);
  const shineE = el("i", "shine", row);
  if (mine) strip.style.filter = "drop-shadow(0 0 6px rgba(255,200,60,0.7))";
  css(row, { width: w + "px", left: FEED_RIGHT - w + "px", top: FEED_Y + "px" });
  G.feed.unshift({ e: row, strip, parts, w, at: G.t, exitAt: G.t + FEED_LIFE, y: new K.Spring(FEED_Y - 10, 260, 32), shineE, special: mine || died });
  // older rows step down; past the fifth, the oldest leaves now
  G.feed.forEach((r, i) => { r.y.target = FEED_Y + i * FEED_STEP; if (i >= FEED_MAX && r.exitAt > G.t) r.exitAt = G.t; });
  G.feed[0].y.set(FEED_Y);
}

// ------------------------------------------------------------------ simulation
function step(dt) {
  G.t += dt;
  const t = G.t;
  WP.step(dt);
  while (G.ei < G.events.length && G.events[G.ei][0] <= t + 1e-9) { G.events[G.ei][1](); G.ei++; }
  // clock (the shown text and its roll / kick times are tracked here, so any frame is exact)
  G.clock = Math.max(0, G.clock - dt);
  {
    const sec = Math.ceil(G.clock - 1e-6);
    const text = `${Math.floor(sec / 60)}:${String(sec % 60).padStart(2, "0")}`;
    if (text !== G.clockShown) {
      const first = !G.clockShown || G.clockJump;
      G.clockPrev = first ? text : G.clockShown; G.clockShown = text; G.clockAt = first ? -9 : t; G.clockJump = false;
      if (!first && sec > 0 && (sec <= 10 || sec === 60 || sec === 30)) G.secAt = t;
    }
  }
  // meter share, roster springs, the feed's step-down, the key bar's gamepad shift
  G.share.step(dt); G.feedShift.step(dt); G.keys.shift.step(dt); G.keys.shiftS.step(dt);
  for (const team of ["pink", "green"]) for (const c of G.roster[team]) {
    c.x.step(dt);
    if (c.trail < c.hp) c.trail = c.hp; else if (t >= c.trailHold) c.trail = Math.max(c.hp, c.trail - 1.3 * dt);
    if (c.shown < c.hp) c.shown = Math.min(c.hp, c.shown + 2.5 * dt); else c.shown = c.hp;
  }
  // map
  const m = G.map;
  m.heading += (m.hTarget - m.heading) * (1 - Math.exp(-dt / 0.12));
  const hr = (m.heading * Math.PI) / 180;
  m.pos.x += (Math.cos(hr) * m.vel.x + Math.sin(hr) * m.vel.y) * dt; // vel: x = strafe right, y = forward (negative = up)
  m.pos.y += (Math.sin(hr) * m.vel.x - Math.cos(hr) * m.vel.y) * dt;
  for (const mt of m.mates) if (mt.alive && mt.vx) { mt.x += mt.vx * dt; mt.y += mt.vy * dt; }
  // ink
  const k = G.ink;
  const was = k.level;
  if (k.firing && t >= k.nextShot) {
    if (k.rounds >= 1 && !k.reloading) { k.rounds -= 1; k.usedAt = t; k.ghostHold = t + 0.18; k.refillAt = t + 0.5; if (G.xh) G.xh.event({ type: "shot" }); }
    else { k.refuseAt = t; k.usedAt = t; k.firing = false; }
    k.nextShot = t + k.fireEvery;
  }
  // top-up: 0.5 s after the last shot the gun gains a round every ReloadTime / Size s (Arsenal.TopUp); a reload rises to 0.82
  // by its end, then tops off (GameplayScreen)
  if (k.reloading) {
    const u = (t - k.reloadAt) / k.reloadDur;
    if (u >= 1) { k.reloading = false; k.rounds = k.mag; }
    else k.level = lerp(k.reloadFrom, 0.82, clamp(u, 0, 1));
  } else if (!k.firing && t >= k.refillAt && k.rounds < k.mag && t >= k.nextRound) { k.rounds += 1; k.nextRound = t + k.roundEvery; }
  if (!k.reloading) k.level = k.level < k.rounds / k.mag ? Math.min(k.rounds / k.mag, k.level + 6 * dt) : k.rounds / k.mag;
  k.refilling = k.level > was + 1e-6;
  if (k.level >= 0.999 && was < 0.999) k.fullAt = t;
  if (k.refilling) k.usedAt = t;
  k.shown += (k.level - k.shown) * (1 - Math.exp(-dt / 0.035));
  if (k.ghost < k.shown) k.ghost = k.shown; else if (t >= k.ghostHold) k.ghost = Math.max(k.shown, k.ghost - 1.6 * dt);
  k.ghost = Math.min(k.ghost, k.shown + 0.14);
  // shows on use: in over 0.18 s, stays while not full, out over 0.45 s 2 s later (the live TankIdle)
  const want = k.firing || k.refilling || k.reloading || t - k.usedAt < 2 || k.level < 0.999;
  k.alpha = want ? Math.min(1, k.alpha + dt / 0.18) : Math.max(0, k.alpha - dt / 0.45);
  // ink bubbles while it rises (~15 a second, team ink, rising off the fill; the live gauge's look, your D24 pick)
  if (k.refilling && t >= k.nextBubble && k.level < 0.995) {
    const r = k.rng;
    k.bubbles.push({ at: t, pos: clamp(k.level - 0.3 * r(), 0.02, 1), side: r() < 0.75 ? 1 : -1, dist: 10 + 12 * r(), size: 1.6 + 1.8 * r(), life: 0.5 + 0.3 * r(), wob: r() * 6.28 });
    k.nextBubble = t + 1 / 15;
  }
  k.bubbles = k.bubbles.filter((b) => t - b.at < b.life + 0.14);
  if (G.xh) G.xh.step(dt, { spread: k.firing ? 2.2 : 0, squid: k.squid, swim: 1, lateral: k.lateral, yawRate: 0, sideBy: "move", hostile: false, inkMode: true, ink: k.level });
  // HP bar
  const h = G.hp;
  h.shown = h.v;
  if (h.trail < h.v) h.trail = h.v; else if (t >= h.hold) h.trail = Math.max(h.v, h.trail - 1.3 * dt);
  // feed
  for (const r of G.feed) r.y.step(dt);
  G.feed = G.feed.filter((r) => { if (t > r.exitAt + 0.35) { r.e.remove(); return false; } return true; });
}

// ------------------------------------------------------------------ render
function render() {
  const t = G.t;
  // camera
  if (G.cam) {
    const c = camAt(t);
    const s = c.s, cx = clamp(c.cx, 960 / s, 1920 - 960 / s), cy = clamp(c.cy, 540 / s, 1080 - 540 / s);
    view.style.transform = `translate(${f2(960 - cx * s)}px, ${f2(540 - cy * s)}px) scale(${s.toFixed(4)})`;
  } else view.style.transform = "";
  // caption
  const cap = G.cap.find((c) => t >= c[0] && t < c[1]);
  capE.style.top = (DEMOS[G.demo].capTop || 900) + "px";
  if (cap) { capE.innerHTML = cap[2]; capE.style.opacity = Math.min(1, (t - cap[0]) / 0.2, (cap[1] - t) / 0.2).toFixed(3); } else capE.style.opacity = 0;

  renderTop(t);
  renderMap(t);
  renderInk(t);
  renderFeed(t);
  renderKeys(t);
  WP.render(t);
  // HP bar
  const h = G.hp;
  hpFill.style.width = (395 * h.shown).toFixed(1) + "px"; hpTrail.style.width = (395 * h.trail).toFixed(1) + "px";
  hpTxt.textContent = `${Math.round(200 * h.v)} / 200`;
  const hi = t - G.intro.hp;
  hpE.style.opacity = fade(hi, 0.2); hpE.style.transform = `translateX(${f2(-40 * (1 - outCubic(u01(hi, 0.35))))}px)`;
}

function renderTop(t) {
  const it = t - G.intro.top;
  // timer: drops in from above, the clock turns once
  const ti = it - 0.0;
  const drop = ti <= 0 ? -120 : ti < 0.45 ? lerp(-120, 0, K.outBack(ti / 0.45, 1.2)) : 0;
  const lastTen = G.clock <= 10.0001 && G.clock > 0;
  const secS = t - G.secAt;
  const sTick = bump(secS, 0.28, 1.22);
  css(timerE, { opacity: fade(ti, 0.12), transform: `translateY(${f2(drop)}px) scale(${sTick.toFixed(4)})` });
  const spin = ti < 0.6 ? 360 * (1 - outCubic(u01(ti, 0.6))) : 0;
  const wob = lastTen ? 14 * Math.sin(2 * Math.PI * 6 * secS) * Math.max(0, 1 - secS / 0.4) : 0;
  css(clockE, { opacity: fade(ti, 0.12), transform: `translateY(${f2(drop)}px) rotate(${f2(-spin + wob)}deg) scale(${sTick.toFixed(4)})` });
  const sec = Math.ceil(G.clock - 1e-6);
  handE.setAttribute("transform", `rotate(${(((60 - (sec % 60)) % 60) * 6)} 15.8 19.7)`);
  const text = G.clockShown;
  const FONT = "61.35px FredokaLocal";
  const roll = G.clockAt < -1 ? 1 : outCubic(u01(t - G.clockAt, 0.2));
  const color = lastTen ? "#ff4b4b" : G.clock <= 60.0001 && G.clock > 0 ? "#ffe240" : "#fff";
  const prefix = text.slice(0, -1), prevPrefix = G.clockPrev.slice(0, -1);
  const whole = prefix !== prevPrefix;
  const wT = textW(text, FONT), x0 = (130 - wT) / 2;
  const pre = whole ? "" : prefix;
  const xPre = x0, xLast = x0 + textW(pre, FONT);
  css(timeA, { left: xPre + "px", color, transform: `translateY(${f2(drop)}px)`, opacity: whole ? 0 : fade(ti, 0.12) }); timeA.textContent = pre;
  const oldT = whole ? G.clockPrev : G.clockPrev.slice(-1), newT = whole ? text : text.slice(-1);
  const xOld = whole ? (130 - textW(G.clockPrev, FONT)) / 2 : xLast;
  css(timeB, { left: xOld + "px", color, opacity: (roll >= 1 ? 0 : (1 - roll)) * fade(ti, 0.12), transform: `translateY(${f2(drop - 34 * roll)}px)` }); timeB.textContent = oldT;
  css(timeC, { left: (whole ? x0 : xLast) + "px", color, opacity: roll * fade(ti, 0.12), transform: `translateY(${f2(drop + 34 * (1 - roll))}px)` }); timeC.textContent = newT;
  timerFlash.style.background = "#ff4b4b"; timerFlash.style.opacity = lastTen ? (0.22 * Math.max(0, 1 - secS / 0.3)).toFixed(3) : 0;
  timeBox.style.transform = `scale(${sTick.toFixed(4)})`; timeBox.style.transformOrigin = "65px 42px";
  // score pills: slide in from the sides; a score counts up, the pill punches and flashes white
  for (const [team, P, dir] of [["pink", pctPink, -1], ["green", pctGreen, 1]]) {
    const pi = it - 0.12;
    const slide = pi <= 0 ? 160 : pi < 0.4 ? 160 * (1 - K.outBack(pi / 0.4, 1.1)) : 0;
    const st = t - G.scoreAt[team];
    const shown = Math.round(lerp(G.from[team], G.score[team], outCubic(u01(st, 0.4))));
    P.t.textContent = String(shown);
    css(P.e, { opacity: fade(pi, 0.1), transform: `translateX(${f2(dir * slide)}px) scale(${bump(st, 0.32, 1.2).toFixed(4)})` });
    P.fl.style.opacity = (0.55 * Math.max(0, 1 - st / 0.25)).toFixed(3);
  }
  // meter: the track opens from the centre, the fills flow out of the centre tick; then the split follows the scores
  const mi = it - 0.18;
  const open = mi <= 0 ? 0 : outCubic(u01(mi, 0.3));
  css(meterE, { opacity: fade(mi, 0.08), transform: `scaleX(${open.toFixed(4)})` });
  const flow = outCubic(u01(mi - 0.25, 0.4));
  const split = M_L + G.share.x * M_W;
  const pL = lerp(M_L + M_W / 2, M_L, flow), gR = lerp(M_L + M_W / 2, M_L + M_W, flow);
  const pinkR = Math.max(pL, Math.min(split - 3, lerp(M_L + M_W / 2, split - 3, flow)));
  const greenL = Math.min(gR, Math.max(split + 3, lerp(M_L + M_W / 2, split + 3, flow)));
  css(fillPink, { left: pL + "px", width: Math.max(0, pinkR - pL) + "px" });
  css(fillGreen, { left: greenL + "px", width: Math.max(0, gR - greenL) + "px" });
  for (const [team, sw, fillW, fromLeft] of [["pink", sweepPink, pinkR - pL, true], ["green", sweepGreen, gR - greenL, false]]) {
    const u = (t - G.sweepAt[team]) / 0.45;
    if (u > 0 && u < 1) { const x = fromLeft ? lerp(-90, fillW, outCubic(u)) : lerp(fillW, -90, outCubic(u)); css(sw, { left: x + "px", opacity: (1 - u * u).toFixed(3) }); } else sw.style.opacity = 0;
  }
  tickE.style.transform = `scaleY(${bump(t - G.tickAt, 0.3, 1.3).toFixed(4)})`;
  // roster cards
  for (const team of ["pink", "green"]) for (const c of G.roster[team]) {
    const v = c.view || (c.view = makeCard(team, NAMES[team].indexOf(c.name)));
    const ci = it - 0.55 - (c.rank - 1) * 0.03;
    let s = pop(ci, 0.3, 0, 1.18);
    const hs = t - c.hopAt, hop = hs > 0 && hs < 0.35 && c.hopDir > 0 ? -7 * Math.sin(Math.PI * hs / 0.35) : 0;
    const ht = t - c.hitAt;
    const dx = shake(ht, 0.16, 2.2, 30);
    const ds = t - c.deadAt, bs = t - c.backAt;
    if (!c.alive) s *= lerp(1, 0.86, outCubic(u01(ds - 0.12, 0.2)));
    if (c.alive && bs > 0 && bs < 0.4) s *= pop(bs, 0.35, 0.86, 1.16);
    s *= bump(t - c.killAt, 0.3, 1.12);
    const droop = (team === "pink" ? -7 : 7) * (!c.alive ? outCubic(u01(ds - 0.12, 0.22)) : bs > 0 && bs < 0.3 ? 1 - outCubic(bs / 0.3) : 0);
    css(v.e, { left: c.x.x + "px", top: "182.4px", opacity: ci <= 0 ? 0 : 1, transform: `translate(${f2(dx)}px, ${f2(hop)}px) rotate(${f2(droop)}deg) scale(${s.toFixed(4)})` });
    v.rank.textContent = "#" + c.rank;
    v.rank.style.opacity = c.alive ? 1 : 0.55;
    // your card: rank and kills in yellow (as the live roster does)
    v.rank.style.color = c.me ? "#ffe240" : "#ffffff";
    v.kills.style.color = c.me ? "#ffe240" : "#ffffff";
    v.kills.textContent = String(c.kills);
    v.kills.style.transform = `scale(${bump(t - c.killAt, 0.32, 1.35).toFixed(4)})`;
    const grey = !c.alive ? outCubic(u01(ds - 0.12, 0.2)) : bs > 0 && bs < 0.25 ? 1 - bs / 0.25 : 0;
    const gf = grey > 0 ? `grayscale(${grey.toFixed(2)}) brightness(${(1 - 0.3 * grey).toFixed(2)})` : "";
    v.av.style.filter = gf; v.splat.style.filter = gf;
    v.hit.style.opacity = ht > 0 && ht < 0.12 ? (0.8 * (1 - ht / 0.12)).toFixed(3) : 0;
    const xs = !c.alive ? pop(ds - 0.12, 0.2, 1.7, 0.94) : 1;
    v.x.style.opacity = !c.alive ? fade(ds - 0.12, 0.06) : bs > 0 && bs < 0.15 ? 1 - bs / 0.15 : 0;
    v.x.style.transform = `scale(${xs.toFixed(3)})`;
    // enemies read full except for 4 s after losing HP (the live EnemyHpWindow); teammates are live
    const back = team === "green" && c.alive ? clamp((t - c.hitAt - 4) / 0.3, 0, 1) : 0;
    const grow = ci > 0 ? outCubic(u01(ci - 0.15, 0.3)) : 0;
    v.fill.style.width = (34 * lerp(c.shown, 1, back) * grow).toFixed(2) + "px";
    v.trail.style.width = (34 * lerp(c.trail, 1, back) * grow).toFixed(2) + "px";
    const bu = bs / 0.4;
    if (c.alive && bu > 0 && bu < 1) css(v.burst, { opacity: (0.9 * (1 - bu)).toFixed(3), transform: `scale(${lerp(0.8, 1.45, outCubic(bu)).toFixed(3)})` }); else v.burst.style.opacity = 0;
  }
  renderLead(t, it);
}

// Leading!: splats in (the InkSplat Splat preset), flicks its droplet out to its spot and breathes like jelly at rest; when
// the lead changes it dries away (shrinks and fades) and the other side's badge splats in; a tie leaves neither
function renderLead(t, it) {
  for (const team of ["pink", "green"]) {
    const B = LEADS[team], st = G.leadSide[team];
    const landAt = st.landAt === -100 && G.intro.top > -50 ? G.intro.top + 0.95 : st.landAt;
    if (landAt === null || t < landAt) { B.root.setAttribute("opacity", 0); continue; }
    const lt = t - landAt;
    const l = K.land(lt, K.Presets.Splat, 3, B.mirror ? -1 : 1);
    let s = l.s, a = l.a, r = l.r;
    if (st.dryAt !== null && t >= st.dryAt) { const d = K.dry(t - st.dryAt, 2); s *= d.s; a *= d.a; }
    if (a <= 0.001) { B.root.setAttribute("opacity", 0); continue; }
    const br = lt > 0.7 ? Math.sin((2 * Math.PI * (lt - 0.7)) / 2.4) : 0;
    const sx = s * (1 + 0.022 * br), sy = s * (1 - 0.022 * br);
    B.root.setAttribute("opacity", a.toFixed(3));
    B.root.setAttribute("transform", `translate(${f2(B.c.x)} ${f2(B.c.y)}) rotate(${f2(r)}) scale(${sx.toFixed(4)} ${sy.toFixed(4)}) translate(${f2(-B.c.x)} ${f2(-B.c.y)})`);
    // the droplet flicks out from the middle to its spot, then bobs
    const du = u01(lt - 0.18, 0.28), dk = 1 - outCubic(du);
    const bob = lt > 0.6 ? 1.5 * Math.sin((2 * Math.PI * (lt - 0.6)) / 1.8) : 0;
    const ds = du <= 0 ? 0 : pop(du * 0.28, 0.28, 0, 1.25);
    B.dropG.setAttribute("transform", `translate(${f2((LC.x - DROP_C.x) * dk)} ${f2((LC.y - DROP_C.y) * dk + bob)}) translate(${DROP_C.x} ${DROP_C.y}) scale(${ds.toFixed(3)}) translate(${-DROP_C.x} ${-DROP_C.y})`);
  }
}

// Key hints: they rise in from the right; a cap sinks 2.5 px while its key is down (the live HudKeycaps) and its label
// brightens; TAB stays down while held; G is the light cap while the grenade is ready: a throw turns it to glass and the
// light fills back up from the bottom over the cooldown, then it flashes and pops; a refused press (G while cooling, L in
// combat) shakes and flashes red; on a gamepad the hints with no pad button fold away, G flips to its pad button and slides
// over to stay right-aligned
function sinkOf(k, t) {
  if (t < k.downAt) return 0;
  if (t < k.upAt) return 2.5 * Math.min(1, (t - k.downAt) / 0.04);
  const u = (t - k.upAt) / 0.14;
  return u >= 1 ? 0 : 2.5 * Math.min(1, (k.upAt - k.downAt) / 0.04) * (1 - u) * (1 - u);
}
function renderKeys(t) {
  const K2 = G.keys, it = t - K2.introAt;
  const devU = u01(t - K2.devAt, 0.22), pad = K2.device === "pad";
  const fold = pad ? outCubic(devU) : K2.devAt > 0 ? 1 - outCubic(devU) : 0; // 1 = folded away
  const order = { l: 0, g: 1, tab: 2, set: 3 };
  for (const name of ["set", "tab", "g", "l"]) {
    const H = KH[name], k = K2[name];
    const ii = it - order[name] * 0.06;
    const rise = ii <= 0 ? 24 : 24 * (1 - outCubic(u01(ii, 0.3)));
    const alpha = fade(ii, 0.18);
    const sink = sinkOf(k, t);
    const down = t >= k.downAt && t < k.upAt + 0.12;
    const refuse = t - (k.refuseAt ?? -9);
    const sh = shake(refuse, 0.3, 3, 26);
    let capScale = 1, labScale = 1, extraA = 1, dx = sh;
    if (name === "tab" || name === "l") { extraA = 1 - fold; labScale = lerp(1, 0.6, fold); capScale = lerp(1, 0.6, fold); }
    else if (name === "g") dx += K2.shift.x;
    else dx += K2.shiftS.x;
    if (name === "l" || name === "set") { const ok = t - k.okAt; labScale *= bump(ok, 0.3, 1.12); }
    if (name === "g") {
      const p = clamp((t - k.coolFrom) / k.coolDur, 0, 1);
      const cooling = t >= k.coolFrom && p < 1;
      H.lightE.style.clipPath = `inset(${(100 * (1 - (cooling ? p : 1))).toFixed(1)}% 0 0 0)`;
      const readyAt = k.coolFrom + k.coolDur, rt = t - readyAt;
      capScale *= k.coolFrom > -50 ? bump(rt, 0.3, 1.15) : 1;
      const white = k.coolFrom > -50 && rt > 0 && rt < 0.3 ? 0.75 * (1 - rt / 0.3) : 0;
      const red = refuse > 0 && refuse < 0.35 ? 0.8 * (1 - refuse / 0.35) : 0;
      H.flash.style.background = red > white ? "#ff4b4b" : "#ffffff"; H.flash.style.opacity = Math.max(red, white).toFixed(3);
      // gamepad: flip to the pad button (the frame's hidden "RB" label)
      const fl = t - K2.devAt;
      const flip = K2.devAt > 0 && fl < 0.22 ? Math.abs(Math.cos((Math.PI * fl) / 0.22)) : 1;
      const keyText = (pad ? fl >= 0.11 : fl < 0.11 && K2.devAt > 0) ? "RB" : "G";
      H.t1.textContent = keyText; H.t2.textContent = keyText;
      H.cap.style.transform = `translate(${f2(dx)}px, ${f2(rise + sink)}px) scale(${capScale.toFixed(4)}, ${(capScale * flip).toFixed(4)})`;
    } else {
      const red = refuse > 0 && refuse < 0.35 ? 0.8 * (1 - refuse / 0.35) : 0;
      H.flash.style.background = "#ff4b4b"; H.flash.style.opacity = red.toFixed(3);
      let flip = 1;
      if (name === "set") { // Settings has a pad button (Start / Menu): it flips to it
        const fl = t - K2.devAt;
        flip = K2.devAt > 0 && fl < 0.22 ? Math.abs(Math.cos((Math.PI * fl) / 0.22)) : 1;
        H.t1.textContent = (pad ? fl >= 0.11 : fl < 0.11 && K2.devAt > 0) ? "☰" : K2.setKey;
      }
      H.cap.style.transform = `translate(${f2(dx)}px, ${f2(rise + sink)}px) scale(${capScale.toFixed(4)}, ${(capScale * flip).toFixed(4)})`;
    }
    H.cap.style.opacity = (alpha * extraA).toFixed(3);
    H.lab.style.opacity = (alpha * extraA).toFixed(3);
    H.lab.style.color = down ? "#ffffff" : "#eeeeee";
    H.lab.style.transform = `translate(${f2(dx)}px, ${f2(rise + (down ? 1 : 0))}px) scale(${labScale.toFixed(4)})`;
  }
}

function toWorld(sx, sy) { // circle coords -> world (the inverse of toScreen)
  const m = G.map, hr = (m.heading * Math.PI) / 180;
  const dx = sx - 112.3, dy = sy - 112.3;
  return { x: m.pos.x + dx * Math.cos(hr) - dy * Math.sin(hr), y: m.pos.y + dx * Math.sin(hr) + dy * Math.cos(hr) };
}
function toScreen(wx, wy) { // world -> circle coords (heading-up, you in the middle)
  const m = G.map, hr = (-m.heading * Math.PI) / 180;
  const dx = wx - m.pos.x, dy = wy - m.pos.y;
  return { x: 112.3 + dx * Math.cos(hr) - dy * Math.sin(hr), y: 112.3 + dx * Math.sin(hr) + dy * Math.cos(hr) };
}
function renderMap(t) {
  const m = G.map, it = t - G.intro.map;
  // intro: the circle springs in while a clockwise sweep reveals the map; the M key and MAP pill drop on
  let s = pop(it, 0.4, 0.7, 1.06), a = fade(it, 0.12);
  const rev = outCubic(u01(it - 0.05, 0.5));
  if (rev < 1) {
    const ang = rev * 2 * Math.PI, R = 200;
    let d = `M 112.3 112.3 L 112.3 ${112.3 - R}`;
    const steps = Math.max(1, Math.ceil(rev * 48));
    for (let i = 1; i <= steps; i++) { const q = (ang * i) / steps; d += ` L ${(112.3 + R * Math.sin(q)).toFixed(2)} ${(112.3 - R * Math.cos(q)).toFixed(2)}`; }
    revealPath.setAttribute("d", d + " Z");
  } else revealPath.setAttribute("d", "M -50 -50 H 300 V 300 H -50 Z");
  // the M key: sinks on a press; the circle zooms toward the middle as the big map opens, and flies back on close
  const kt = t - m.keyAt;
  const kp = K.press(kt, 1.2), sink = kt > 0 && kt < 0.12 ? 3 * Math.sin(Math.PI * kt / 0.12) : 0;
  const ki = it - 0.25;
  css(mkey, { opacity: fade(ki, 0.08), transform: `translateY(${f2((ki < 0.35 ? -26 * (1 - K.outBack(u01(ki, 0.35), 1.6)) : 0) + sink)}px) scale(${kp.toFixed(4)})` });
  css(mpill, { opacity: fade(ki - 0.05, 0.08), transform: `translateY(${f2(ki - 0.05 < 0.35 ? -26 * (1 - K.outBack(u01(ki - 0.05, 0.35), 1.6)) : 0)}px)` });
  let z = 0;
  if (m.openAt > m.closeAt) z = inCubic(u01(t - m.openAt, 0.28));
  else if (m.closeAt > 0) z = 1 - K.outBack(u01(t - m.closeAt, 0.4), 1.2);
  const dx = (960 - MM_C.x) * z, dy = (540 - MM_C.y) * z;
  css(mmE, { opacity: (a * (1 - clamp(z * 1.3, 0, 1))).toFixed(3), transform: `translate(${f2(dx)}px, ${f2(dy)}px) scale(${(s * (1 + 1.9 * z)).toFixed(4)})` });
  css(bigE, { opacity: clamp(z * 1.2, 0, 1).toFixed(3) });
  bigCard.style.transform = `scale(${lerp(0.9, 1, clamp(z, 0, 1)).toFixed(3)})`;
  // the world turns under you (heading-up)
  world.setAttribute("transform", `translate(112.3 112.3) rotate(${f2(-m.heading)}) translate(${f2(-m.pos.x)} ${f2(-m.pos.y)})`);
  for (const sp of m.spreads) {
    const u = outCubic(u01(t - sp.at, 0.3)), w = u01(t - sp.at, 0.45);
    sp.g.setAttribute("transform", `translate(${sp.x} ${sp.y}) scale(${(sp.s * lerp(0.6, 1, u)).toFixed(3)})`);
    sp.g.setAttribute("opacity", Math.min(1, u * 2).toFixed(3)); sp.g.setAttribute("fill", mix("#ffffff", "#d93cc6", w));
  }
  // markers stay upright: teammates (dots), spotted enemies (diamonds), the flag; off-circle ones sit on the rim
  let html = "";
  const rim = (p, r = 99) => { const dx = p.x - 112.3, dy = p.y - 112.3, d = Math.hypot(dx, dy); return d <= r ? { ...p, out: false } : { x: 112.3 + (dx / d) * r, y: 112.3 + (dy / d) * r, out: true, ang: Math.atan2(dy, dx) }; };
  m.mates.forEach((mt) => {
    const p = rim(toScreen(mt.x, mt.y));
    const dt = t - mt.deadAt, bt = t - mt.backAt;
    if (!mt.alive) {
      const a2 = dt < 2 ? 1 - Math.max(0, dt - 1.2) / 0.8 : 0, sc = pop(dt, 0.2, 1.4, 1.0);
      if (a2 > 0) html += `<g transform="translate(${f2(p.x)} ${f2(p.y)}) scale(${sc.toFixed(3)})" opacity="${a2.toFixed(3)}"><path d="M -4 -4 L 4 4 M 4 -4 L -4 4" stroke="#0a0712" stroke-width="5" stroke-linecap="round"/><path d="M -4 -4 L 4 4 M 4 -4 L -4 4" stroke="#fff" stroke-width="2.6" stroke-linecap="round"/></g>`;
      return;
    }
    const sc = bt > 0 && bt < 0.4 ? pop(bt, 0.35, 0, 1.25) : 1;
    if (bt > 0 && bt < 0.6) { const u = bt / 0.6; html += `<circle cx="${f2(p.x)}" cy="${f2(p.y)}" r="${(5 + 14 * outCubic(u)).toFixed(2)}" fill="none" stroke="${TEAM.pink.dot}" stroke-width="2.5" opacity="${(1 - u).toFixed(3)}"/>`; }
    html += `<circle cx="${f2(p.x)}" cy="${f2(p.y)}" r="${(4.75 * sc).toFixed(2)}" fill="${TEAM.pink.dot}" stroke="#fff" stroke-width="2" opacity="${p.out ? 0.7 : 1}"/>`;
  });
  m.enemies.forEach((en) => {
    const et = t - en.at, left = en.until - t;
    if (et < 0 || left < -0.4) return;
    const p = toScreen(en.x, en.y);
    if (Math.hypot(p.x - 112.3, p.y - 112.3) > 104) return;
    const sc = pop(et, 0.25, 0, 1.3), a2 = left < 0 ? 1 + left / 0.4 : 1;
    if (et < 0.6 && en.at > 0) { const u = et / 0.6; html += `<circle cx="${f2(p.x)}" cy="${f2(p.y)}" r="${(6 + 16 * outCubic(u)).toFixed(2)}" fill="none" stroke="${TEAM.green.dot}" stroke-width="2.5" opacity="${(1 - u).toFixed(3)}"/>`; }
    html += `<g transform="translate(${f2(p.x)} ${f2(p.y)}) scale(${sc.toFixed(3)})" opacity="${a2.toFixed(3)}"><path d="M 0 -6.7 L 6.7 0 L 0 6.7 L -6.7 0 Z" fill="${TEAM.green.dot}" stroke="#0a0712" stroke-width="1.5" stroke-linejoin="round"/></g>`;
  });
  const f = m.flag;
  if (f) {
    const p = rim(toScreen(f.x, f.y), 96), ft = t - f.at, tk = t - f.takenAt;
    const team = f.by || f.team, col = TEAM[team].ink;
    const beat = 1 + 0.12 * Math.max(0, Math.sin(2 * Math.PI * (t - f.at) / 1.2)) ** 4;
    const sc = pop(ft, 0.3, 0, 1.2) * beat * (tk > 0 && tk < 0.3 ? bump(tk, 0.3, 1.35) : 1);
    if (tk > 0 && tk < 0.8) for (const d of [0, 0.18]) { const u = clamp((tk - d) / 0.6, 0, 1); if (u > 0 && u < 1) html += `<circle cx="${f2(p.x)}" cy="${f2(p.y)}" r="${(6 + 22 * outCubic(u)).toFixed(2)}" fill="none" stroke="${col}" stroke-width="3" opacity="${(1 - u).toFixed(3)}"/>`; }
    if (p.out) {
      const ang = (p.ang * 180) / Math.PI;
      html += `<g transform="translate(${f2(p.x)} ${f2(p.y)}) rotate(${f2(ang)})"><path d="M 5 0 L -3 -5.5 L -3 5.5 Z" fill="${col}" stroke="#0a0712" stroke-width="1.6" stroke-linejoin="round"/></g>`;
      html += `<g transform="translate(${f2(p.x - Math.cos(p.ang) * 11)} ${f2(p.y - Math.sin(p.ang) * 11)}) scale(${(sc * 0.8).toFixed(3)})">${flagIcon(col)}</g>`;
    } else html += `<g transform="translate(${f2(p.x)} ${f2(p.y)}) scale(${sc.toFixed(3)})">${flagIcon(col)}</g>`;
  }
  markers.innerHTML = html;
  coneE.setAttribute("opacity", 1);
}
const flagIcon = (col) => `<path d="M -3 7 V -7 L 7 -3.5 L -3 0" fill="${col}" stroke="#0a0712" stroke-width="2" stroke-linejoin="round" stroke-linecap="round"/>`;

function arcPoint(level) { const p = arcFill.getPointAtLength(clamp(level, 0, 1) * ARC_L); return p; }
function renderInk(t) {
  const k = G.ink;
  const a = k.alpha;
  arcSvg.style.opacity = a.toFixed(3);
  // the crosshair rig (live), without its own gauge
  crossCtx.setTransform(1, 0, 0, 1, 0, 0); crossCtx.clearRect(0, 0, crossE.width, crossE.height);
  crossCtx.setTransform(XH_RES, 0, 0, XH_RES, 0, 0);
  if (G.xh) XH.draw(crossCtx, G.xh.S, { x: XH_BOX / 2, y: XH_BOX / 2, gauge: false });
  const tilt = G.xh ? G.xh.S.tilt : 0;
  arcTilt.setAttribute("transform", `rotate(${f2(tilt)} 960 540)`);
  // shake on a refused press, pop when it fills
  const rt = t - k.refuseAt, ft = t - k.fullAt;
  const sx = shake(rt, 0.3, 3.2, 26);
  const ps = bump(ft, 0.3, 1.1);
  arcG.setAttribute("transform", `translate(${f2(sx)} 0) translate(987 537) scale(${ps.toFixed(4)}) translate(-987 -537)`);
  const L = ARC_L;
  const lv = clamp(k.shown, 0, 1), gh = clamp(k.ghost, 0, 1);
  arcFill.setAttribute("stroke-dasharray", `${(lv * L).toFixed(2)} ${L + 20}`);
  arcHi.setAttribute("stroke-dasharray", `${Math.max(0, lv * L - 5).toFixed(2)} ${L + 20}`);
  arcHi.setAttribute("stroke-dashoffset", "-2.5");
  arcFill.setAttribute("opacity", lv > 0.002 ? 1 : 0); arcHi.setAttribute("opacity", lv > 0.06 ? 1 : 0);
  arcGhost.setAttribute("stroke-dasharray", `${(gh * L).toFixed(2)} ${L + 20}`); arcGhost.setAttribute("opacity", gh > lv + 0.004 ? 0.9 : 0);
  // low (25 % or less, at least one round): the fill pulses toward red (the live rule; no text, your 10-12 pick)
  const low = k.level <= 0.25 && k.rounds >= 1 && !k.reloading ? 0.6 * (0.5 + 0.5 * Math.sin(9 * t)) : 0;
  arcFill.setAttribute("stroke", low > 0 ? mix(TEAM.pink.ink, "#ff4b4b", low) : TEAM.pink.ink);
  // a refused press: the empty part flashes red twice
  const redOn = rt > 0 && rt < 0.5 && Math.floor(rt / 0.125) % 2 === 0;
  arcRed.setAttribute("opacity", redOn ? 0.95 : 0);
  arcRed.setAttribute("stroke-dasharray", `0 ${(lv * L).toFixed(2)} ${L + 20} 0`);
  arcCost.setAttribute("opacity", 0);
  // full: a white shine runs up the arc
  const su = ft / 0.3;
  if (su > 0 && su < 1) { arcShine.setAttribute("stroke-dasharray", `0 ${Math.max(0, su * L - 8).toFixed(2)} 14 ${L + 30}`); arcShine.setAttribute("opacity", (0.95 * (1 - su * su)).toFixed(3)); } else arcShine.setAttribute("opacity", 0);
  // refilling: a bright meniscus on the fill's top and team-ink bubbles rising inside it (your D24 pick)
  const top = arcPoint(lv);
  menisc.setAttribute("cx", f2(top.x)); menisc.setAttribute("cy", f2(top.y));
  menisc.setAttribute("opacity", k.refilling && lv > 0.02 ? (0.65 + 0.3 * Math.sin(2 * Math.PI * t / 0.25)).toFixed(3) : 0);
  let bubbles = "";
  for (const b of k.bubbles) {
    const u = (t - b.at) / b.life;
    const p = arcPoint(b.pos), q = arcPoint(Math.min(1, b.pos + 0.01));
    let nx = -(q.y - p.y), ny = q.x - p.x; const nl = Math.hypot(nx, ny) || 1; nx /= nl; ny /= nl; // the arc's outer side
    if (u < 1) {
      const d = b.dist * outCubic(u);
      const x = p.x + nx * d * b.side + Math.sin(b.wob + u * 9) * 1.4, y = p.y + ny * d * b.side - 8 * u;
      bubbles += `<circle cx="${f2(x)}" cy="${f2(y)}" r="${(b.size * (0.6 + 0.4 * Math.min(1, u * 4))).toFixed(2)}" fill="${TEAM.pink.light}" stroke="${TEAM.pink.ink}" stroke-width="0.8" opacity="${(u < 0.8 ? 0.95 : 0.95 * (1 - (u - 0.8) / 0.2)).toFixed(3)}"/>`;
    } else {
      const v = (t - b.at - b.life) / 0.12;
      const x = p.x + nx * b.dist * b.side + Math.sin(b.wob + 9) * 1.4, y = p.y + ny * b.dist * b.side - 8;
      bubbles += `<circle cx="${f2(x)}" cy="${f2(y)}" r="${(b.size + 3 * v).toFixed(2)}" fill="none" stroke="#fff" stroke-width="0.9" opacity="${(0.9 * (1 - v)).toFixed(3)}"/>`;
    }
  }
  bubG.innerHTML = bubbles;
}

function renderFeed(t) {
  for (const r of G.feed) {
    const et = t - r.at, xt = t - r.exitAt;
    const wipe = outCubic(u01(et, 0.2));
    r.strip.style.clipPath = `inset(0 0 0 ${(r.w * (1 - wipe)).toFixed(1)}px)`;
    const out = xt > 0 ? outCubic(u01(xt, 0.3)) : 0;
    css(r.e, { top: (r.y.x + G.feedShift.x).toFixed(2) + "px", opacity: (1 - out).toFixed(3), transform: `translateX(${f2(44 * out)}px)` });
    for (const p of r.parts) {
      const pt = et - p.at;
      if (p.kind === "slide") css(p.e, { opacity: fade(pt, 0.12), transform: `translateX(${f2(24 * (1 - outCubic(u01(pt, 0.2))))}px)` });
      else if (p.kind === "splat") css(p.e, { opacity: pt > 0 ? 1 : 0, transform: `rotate(${f2(-40 * (1 - outCubic(u01(pt, 0.25))))}deg) scale(${pop(pt, 0.26, 0, 1.3).toFixed(4)})` });
      else if (p.kind === "stamp") css(p.e, { opacity: fade(pt, 0.06), transform: `scale(${(pt <= 0 ? 1.35 : lerp(1.35, 1, outCubic(u01(pt, 0.14)))).toFixed(4)})`, transformOrigin: "0 50%" });
      if (p.shimmer) { const u = (pt - 0.15) / 0.6; p.shimmer.style.opacity = u > 0 && u < 1 ? 1 : 0; p.shimmer.style.webkitMaskPosition = `${(u > 0 && u < 1 ? lerp(100, 0, u) : 100).toFixed(1)}% 0`; }
    }
    { const u = (et - 0.12) / 0.55; if (u > 0 && u < 1) css(r.shineE, { left: lerp(-70, r.w, u).toFixed(1) + "px", opacity: Math.sin(Math.PI * u).toFixed(3) }); else r.shineE.style.opacity = 0; }
    if (r.special) { const pt = et - 0.2, sc = pt <= 0 || pt >= 0.22 ? 1 : pt < 0.06 ? lerp(1, 1.08, outQuart(pt / 0.06)) : lerp(1.08, 1, outCubic((pt - 0.06) / 0.16)); r.e.style.transform += ` scale(${sc.toFixed(4)})`; }
  }
}

// ------------------------------------------------------------------ camera
function camAt(t) {
  const k = G.cam;
  if (t <= k[0].t) return k[0];
  for (let i = 1; i < k.length; i++) if (t < k[i].t) { const a = k[i - 1], b = k[i], u = inOutSine((t - a.t) / (b.t - a.t)); return { s: lerp(a.s, b.s, u), cx: lerp(a.cx, b.cx, u), cy: lerp(a.cy, b.cy, u) }; }
  return k[k.length - 1];
}

// ================================================================== demos
// Each demo: dur (s), cam keyframes, captions [from, to, html], tag, intro flags, events [t, fn].
const at = (t, fn) => [t, fn];
const DEMOS = {
  intro: {
    dur: 8, tag: "Match start · everything lands",
    start: { top: 0.4, map: 0.85, hp: 0.6, keys: 1.5 },
    cap: [[0.4, 2.6, "<b>Top bar</b>: timer drops in, scores slide in, the meter opens, players pop in, Leading! splats in · the key hints rise in"], [2.6, 4.6, "<b>Map</b>: the circle springs in with a clockwise sweep · <b>Ink arc</b> shows while you shoot"], [4.6, 8, "<b>Kill feed</b>: strips wipe in from the right; the splat pops"]],
    events: [at(0, () => A.setClock(180)), at(2.8, () => A.fire(true, 0.1)), at(3.9, () => A.fire(false)),
      at(4.8, () => A.kill("VEXA", "green", "TIDE-9", "pink", "Ink Burst Rifle")), at(5.6, () => A.kill("MARLO", "pink", "SABLE", "green", "Ink AK")), at(6.4, () => A.event("OKKO", "pink", "TIDAL SLAM READY"))],
  },
  topbar: {
    dur: 19, tag: "Top bar", cam: [{ t: 0, s: 1.12, cx: 957, cy: 150 }], capTop: 960,
    cap: [[0.3, 2.9, "<b>Hit</b>: the card flashes and shakes, its HP drops with a pale trail · <b>splatted</b>: grey + X"],
      [3.0, 4.6, "<b>Score</b>: the number counts up, the pill punches, the split slides, a shine runs to it"],
      [4.6, 6.9, "<b>Lead change</b>: Leading! dries away and splats in at the new leader's end; the feed steps back up"],
      [6.9, 9.0, "<b>Rank change</b>: cards slide to their new places; the one moving up hops"],
      [9.0, 11.2, "<b>Respawn</b>: colour back, a ring pops · <b>tie</b>: Leading! hides"],
      [11.4, 12.3, "<b>Their lead</b>: Leading! splats in on their side and the feed steps down under it"],
      [12.3, 19, "<b>Last seconds</b>: yellow from 1:00, red from 0:10; each second kicks, the icon ticks"]],
    events: [at(0, () => A.setClock(72)), at(0.05, () => A.kill("VEXA", "green", "TIDE-9", "pink", "Ink AK")), at(0.1, () => A.kill("MARLO", "pink", "SABLE", "green", "Ink Pistol")),
      at(0.6, () => A.hit("pink", 2, 0.45)), at(1.4, () => A.hit("pink", 2, 0.35)), at(2.1, () => A.hit("pink", 2, 0.3)),
      at(3.2, () => A.score("pink", 3)), at(4.8, () => A.score("pink", 3)),
      at(7.0, () => A.setKills("pink", 4, 9)), at(7.6, () => A.hit("green", 1, 1)),
      at(9.1, () => A.back("pink", 2)), at(10.2, () => A.score("green", 2)),
      at(11.3, () => A.setClock(12.6)), at(11.6, () => A.kill("FROND", "green", "NORI", "pink", "Ink Shotgun")), at(11.9, () => A.event("OKKO", "pink", "TIDAL SLAM READY")),
      at(12.4, () => A.score("green", 4)), at(14.8, () => A.hit("green", 3, 0.4))],
  },
  map: {
    dur: 15.5, tag: "Minimap", capTop: 40,
    cam: [{ t: 0, s: 2.1, cx: MM_C.x, cy: MM_C.y - 20 }, { t: 8.4, s: 2.1, cx: MM_C.x, cy: MM_C.y - 20 }, { t: 9.0, s: 1, cx: 960, cy: 540 }, { t: 12.4, s: 1, cx: 960, cy: 540 }, { t: 13.0, s: 2.1, cx: MM_C.x, cy: MM_C.y - 20 }],
    cap: [[0.3, 2.6, "<b>Heading-up</b>: the map turns under you; teammates glide between updates"],
      [2.6, 4.4, "<b>Enemies</b> show like today: one that dives fades out, one that surfaces pings in"],
      [4.4, 6.4, "<b>Teammate splatted</b>: the dot becomes an X and fades · fresh ink flashes white, then takes its colour"],
      [6.4, 8.8, "<b>Flag</b>: off the circle it rides the rim; taken = a double ripple and it changes colour"],
      [8.8, 12.8, "<b>M</b>: the key sinks, the circle zooms into the big map; closing flies it back"],
      [13.0, 15.5, "<b>Teammate respawns</b>: the dot pops back in with a ring"]],
    events: [at(0, () => { A.walk(0, 7); A.mateMove(0, 4, -6); A.mateMove(2, 6, -5); }), at(0.6, () => A.turn(55)), at(2.0, () => A.turn(20)),
      at(2.7, () => A.dive(0)), at(3.3, () => A.spot(150, 62)), at(4.6, () => A.mateDie(1)), at(5.2, () => A.spread(112, 58, 1.5)),
      at(6.4, () => A.flag(300, -40, "green")), at(6.6, () => A.turn(-35)), at(7.6, () => A.takeFlag("pink")),
      at(9.2, () => A.pressM()), at(11.2, () => A.closeM()), at(13.3, () => A.mateBack(1, 112, 170)), at(13.5, () => A.turn(0))],
  },
  ink: {
    tag: "Ink arc", cam: [{ t: 0, s: 3.4, cx: 968, cy: 540 }],
    dur: 16.5, capTop: 930,
    cap: [[0.3, 2.3, "<b>Shooting</b>: the arc follows your magazine; a pale ghost shows what you just spent"],
      [2.3, 5.9, "<b>Top-up</b>: 0.5 s after you stop, rounds come back one by one with ink bubbles · <b>full</b>: a shine and a pop, then it fades"],
      [6.0, 9.5, "<b>Low</b> (25 % or less): the fill pulses red · <b>empty</b>: the trigger is refused, shake + red flash"],
      [9.5, 11.7, "<b>Reload</b>: the fill rises to 82 % by the end of the reload, then tops off"],
      [11.7, 14.6, "<b>Squid form</b>: the arc swings with the crosshair toward your movement (the live 20° tilt)"],
      [14.6, 16.5, "<b>Idle and full</b>: it fades out 2 s later"]],
    events: [at(0.5, () => A.fire(true, 0.1)), at(2.0, () => A.fire(false)),
      at(6.0, () => A.fire(true, 0.1)), at(9.6, () => A.reload()),
      at(11.6, () => A.fire(true, 0.1)), at(11.95, () => A.fire(false)),
      at(12.0, () => { A.squid(true); A.lateral(1); }), at(13.0, () => A.lateral(-1)), at(14.0, () => A.lateral(0)), at(14.5, () => A.squid(false))],
    init(G) { G.ink.alpha = 1; G.ink.usedAt = 0; },
  },
  feed: {
    dur: 15, tag: "Kill feed", cam: [{ t: 0, s: 1.9, cx: 1690, cy: 300 }],
    cap: [[0.3, 3.4, "<b>New row</b>: the strip wipes in from the right, names slide, the splat pops, the victim stamps"],
      [3.4, 4.8, "<b>Event rows</b>: specials and flags, with a light shimmer"],
      [4.8, 6.6, "<b>Your splat</b>: gold strip + a shine (your 10-16 pick)"],
      [6.6, 8.4, "<b>You were splatted</b>: red strip + a shine"],
      [8.4, 11, "<b>Stack</b>: older rows step down; past five, the oldest leaves"],
      [11, 15, "<b>Life</b>: each row slides out after 8 s"]],
    events: [at(0.5, () => A.kill("VEXA", "green", "TIDE-9", "pink", "Ink Burst Rifle")), at(1.7, () => A.kill("MARLO", "pink", "SABLE", "green", "Ink AK")),
      at(3.0, () => A.event("OKKO", "pink", "TIDAL SLAM READY")), at(4.0, () => A.event("FROND", "green", "TOOK YOUR FLAG")),
      at(5.0, () => A.kill("Liam", "pink", "RIPTIDE", "green", "Ink Shotgun")), at(6.7, () => A.kill("ZEST", "green", "Liam", "pink", "Ink Sniper")),
      at(8.6, () => A.kill("KELP", "pink", "MOSS", "green", "Ink Pistol")), at(9.4, () => A.kill("JADE", "green", "NORI", "pink", "Ink RPG"))],
  },
  match: {
    dur: 22, tag: "All four together",
    start: { top: 0.3, map: 0.7, hp: 0.5, keys: 1.3 },
    cap: [[0.3, 3, "Match start: the top bar, the map and the HP bar land"], [3, 8, "Fighting: the ink arc drains and refills, hits land on the roster"],
      [8, 14, "Scores, a lead change, the feed fills up, the map turns"], [14, 22, "Last 10 s"]],
    events: [at(0, () => A.setClock(25)), at(2.6, () => { A.walk(0, 6); A.turn(30); }), at(3.0, () => A.fire(true, 0.1)), at(4.4, () => A.fire(false)),
      at(4.2, () => A.hit("green", 0, 0.6)), at(4.5, () => A.hit("green", 0, 0.5)), at(4.6, () => A.kill("Liam", "pink", "VEXA", "green", "Ink AK")),
      at(5.0, () => A.setKills("pink", 0, 14)), at(5.6, () => A.meHit(0.35)), at(6.2, () => A.spot(150, 30, 2.5)),
      at(6.8, () => A.fire(true, 0.1)), at(7.9, () => A.fire(false)), at(7.0, () => A.hit("green", 2, 1)),
      at(7.3, () => A.kill("MARLO", "pink", "RIPTIDE", "green", "Ink Burst Rifle")), at(8.2, () => A.score("pink", 3)),
      at(9.0, () => A.turn(-20)), at(9.4, () => A.event("OKKO", "pink", "INK TEMPEST READY")), at(10.2, () => A.score("pink", 3)),
      at(10.8, () => A.hit("pink", 3, 1)), at(11.0, () => A.kill("SABLE", "green", "OKKO", "pink", "Ink Shotgun")), at(11.8, () => A.spread(140, 60, 1)),
      at(12.6, () => A.mateDie(0)), at(13.4, () => A.back("green", 0)), at(15.5, () => A.score("green", 2)), at(16.5, () => A.fire(true, 0.1)), at(17.6, () => A.fire(false)),
      at(18.2, () => A.kill("Liam", "pink", "ZEST", "green", "Ink AK")), at(19.0, () => A.score("pink", 2)),
      at(6.3, () => A.pressG()), at(9.9, () => A.pressG()), at(13.6, () => A.holdTab(1.0))],
  },
  buttons: {
    dur: 15.8, tag: "Key hints", cam: [{ t: 0, s: 2.4, cx: 1650, cy: 1000 }], capTop: 40,
    start: { keys: 0.3 },
    cap: [[0.3, 1.5, "<b>Key hints</b> rise in from the right"],
      [1.5, 3.4, "<b>TAB held</b>: the cap stays down and the label brightens while the board is open"],
      [3.4, 5.0, "<b>G</b>: a throw turns the light cap to glass; the light fills back up over the cooldown (4 s here, 10 s in game)"],
      [5.0, 6.9, "<b>G while cooling</b>: refused, so the cap shakes and flashes red"],
      [6.9, 8.4, "<b>Grenade ready</b>: the cap flashes white and pops"],
      [8.4, 9.8, "<b>L in combat</b>: refused, shake and red flash (the live 5 s lock)"],
      [9.8, 11.0, "<b>L out of combat</b>: one press goes to the lobby (live)"],
      [11.0, 12.4, "<b>Settings</b>: K opens it (the live key; the frame's S is the walk-back key, D22)"],
      [12.4, 15.8, "<b>Gamepad</b>: Leaderboard and Lobby fold away; Settings and Grenade flip to their pad buttons and slide over"]],
    events: [at(1.6, () => A.holdTab(1.3)), at(3.6, () => A.pressG()), at(5.2, () => A.pressG()),
      at(8.6, () => A.pressL(false)), at(10.0, () => A.pressL(true)), at(11.2, () => A.pressSettings()), at(12.6, () => A.device("pad")), at(14.4, () => A.device("kb"))],
    init(G) { G.keys.g.coolDur = 4; },
  },
  weapons: {
    dur: 17, tag: "Weapon slots", cam: [{ t: 0, s: 2.2, cx: 1484, cy: 835 }], capTop: 40,
    start: { keys: 0.15, weapons: 0.3 },
    cap: [[0.3, 2.3, "<b>Match start</b>: the cards rise and pop in left to right; the held card's frame snaps on; the name stamps in"],
      [2.3, 3.9, "<b>Switch</b> (2): the card grows into the framed, tilted look; its gun hops, a shine runs, its key pops; the name stamps in its rarity"],
      [3.9, 5.5, "<b>Switch</b> (3): the row keeps its right edge; the cards slide to make room"],
      [5.5, 6.6, "<b>Back to 1</b>: Legendary = gold card and gold name"],
      [6.6, 8.8, "<b>Reload</b>: a white fill runs along the band and the gun dips; a flash and a pop when it ends"],
      [8.8, 10.2, "<b>Refused switch</b>: shake + red flash (the same look as a refused ability)"],
      [10.2, 12.0, "<b>Loadout change</b>: the card flips to the new gun / skin in its rarity colours (here an Epic skin)"],
      [12.0, 14.0, "<b>Rarity sheen</b>: Epic and Legendary cards shimmer every 3 s; the gold name drifts"],
      [14.0, 17.0, "<b>Gamepad</b>: the badges flip to the d-pad arrows; back on the keyboard they flip back"]],
    events: [at(2.4, () => WP.A.select(G.t, 2)), at(4.0, () => WP.A.select(G.t, 3)), at(5.6, () => WP.A.select(G.t, 1)),
      at(6.7, () => WP.A.reload(G.t, 1.6)), at(9.0, () => WP.A.refuse(G.t, 2)),
      at(10.4, () => WP.A.loadout(G.t, 2, { gun: "pistol", title: "NEON", tier: "Epic", name: "Neon Pistol" })),
      at(14.2, () => WP.A.pad(G.t, true)), at(15.9, () => WP.A.pad(G.t, false))],
  },
  // stills
  figma: { dur: 2, still: true, events: [at(0, () => A.event("OKKO", "pink", "TIDAL SURGE READY")), at(0.01, () => A.kill("VEXA", "green", "TIDE-9", "pink", "Ink Sniper")),
    at(0.02, () => A.kill("MARLO", "pink", "SABLE", "green", "Ink Pistol"))] },
};

// ------------------------------------------------------------------ driver
function reset(name, captions) {
  // clear dynamic DOM
  feedE.innerHTML = ""; spreadG.innerHTML = ""; cardsE.innerHTML = "";
  G = newState();
  WP.reset();
  const d = DEMOS[name];
  G.demo = name;
  const st = d.start || {};
  G.intro.top = st.top != null ? st.top : -100; G.intro.map = st.map != null ? st.map : -100; G.intro.hp = st.hp != null ? st.hp : -100;
  G.keys.introAt = st.keys != null ? st.keys : -100;
  if (st.weapons != null) WP.A.show(st.weapons);
  if (name === "figma") {
    G.score = { pink: 43, green: 75 }; G.from = { pink: 43, green: 75 }; G.share.set(0.5); G.lead = "green"; G.clock = 134; G.wiggleAt = 1e9;
    Object.assign(G.ink, { level: 0.62, shown: 0.62, ghost: 0.62, alpha: 1, usedAt: 1e9, refillAt: 1e9 });
    G.keys.setKey = "S"; G.clock = 135.4; G.lead = "pink"; G.leadSide = { pink: { landAt: -100, dryAt: null }, green: { landAt: null, dryAt: null } }; G.feedShift.set(0);
  }
  else G.share.set(G.score.pink / (G.score.pink + G.score.green));
  G.cam = d.cam || null;
  G.cap = captions ? d.cap || [] : [];
  G.events = (d.events || []).slice().sort((a, b) => a[0] - b[0]);
  G.ei = 0;
  if (d.init) d.init(G);
  if (captions && d.tag) { tagE.style.display = ""; tagE.textContent = d.tag; } else tagE.style.display = "none";
}
let current = null, currentCaps = false;
function run(t) {
  if (!G || t < G.t - 1e-9) reset(current, currentCaps);
  const dt = 1 / 240;
  while (G.t < t - 1e-9) step(Math.min(dt, t - G.t));
  render();
}
window.__gp = {
  durations: Object.fromEntries(Object.entries(DEMOS).map(([k, v]) => [k, v.dur])),
  demo(name, captions) { current = name; currentCaps = !!captions; G = null; run(0); },
  run,
  still(name, t) { current = name; currentCaps = false; G = null; run(t); },
};

// ready once fonts and gun pictures are in
(async () => {
  await Promise.all(Object.values(GUNS).map((g) => new Promise((res) => { const i = new Image(); i.onload = () => { gunRatio[Object.keys(GUNS).find((k) => GUNS[k] === g)] = i.naturalWidth / i.naturalHeight; res(); }; i.onerror = res; i.src = `art/guns/${g}.png`; })));
  try { await document.fonts.load("61px FredokaLocal"); await document.fonts.load(NAME_FONT); await document.fonts.load("12px 'Titan One'"); await document.fonts.ready; } catch {}
  await Promise.all(["talon", "pistol", "shotgun"].map((g) => new Promise((res) => { const i = new Image(); i.onload = res; i.onerror = res; i.src = `art/w/gun_${g}.png`; })));
  ARC_L = arcFill.getTotalLength();
  for (const H of Object.values(KH)) { const w = textW(H.lab.textContent, "25px FredokaLocal"), box = +H.lab.dataset.box - 4; if (w > box) H.lab.style.fontSize = (25 * box / w).toFixed(2) + "px"; }
  window.__gp.demo("figma", false);
  window.isReady = true;
})();
