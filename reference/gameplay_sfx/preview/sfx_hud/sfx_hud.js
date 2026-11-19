// sfx_hud.js — gameplay SFX plan, video "Combat call-outs and match flow" (agent D, port 9305).
// Footage of the LIVE Final match HUD (reference/final_gameplay_hud/videos: polish_final = the 10-27 HUD with the XP Feed,
// polish_xp_feed, final_top, final_streaks, final_intro; reference/quest_toast_live quest banner), pulled into this folder as
// 30 fps frames (tools/vframes) and cut together. Call-outs that the footage doesn't carry (READY?, GO!, the kill banners,
// the time call-outs, the flag lines) are drawn on the announcement plate with its live geometry, art (goo_plate.png + the 5
// drops) and motion (final_gameplay_hud/preview/src/final.js: the calm pop + wiggle, dries away). Pure function of t.
import * as M from "../mk.js";
import * as S from "../sfx.js";
const K = M.K, W = M.W, H = M.H;
const { clamp, lerp, u01, ease } = M;

M.boot({
  art: {
    goo: "art/goo_plate.png", d1: "art/drop1.svg", d2: "art/drop2.svg", d3: "art/drop3.svg", d4: "art/drop4.svg", d5: "art/drop5.svg",
    splash: "art/points_splash.png", noRing: "pf/f00600.jpg", intro0: "intro/f00000.jpg",
  },
});

// ------------------------------------------------------------------ footage
const FPS = 30;
const COUNT = { intro: 108, pf: 780, xp: 405, top: 630, ctf: 540, quest: 177 };
const cache = new Map();
function load(clip, i) {
  i = clamp(i, 0, COUNT[clip] - 1);
  const key = clip + i; if (cache.has(key)) return cache.get(key);
  const p = new Promise((res) => { const im = new Image(); im.onload = () => res(im); im.onerror = () => { console.error("missing frame " + key); res(null); }; im.src = `${clip}/f${String(i).padStart(5, "0")}.jpg`; });
  cache.set(key, p); if (cache.size > 60) cache.delete(cache.keys().next().value); return p;
}
let FRAME = null;

// ------------------------------------------------------------------ the cut: scenes (header, sound-feed spot) and segments
const CH = ["START", "SPLATS", "REWARDS", "SCORE", "CLOCK", "FLAGS", "MORE"];
const F_LEFT = { x: 40, bottom: 860, max: 4 };     // over the floor left of the crosshair (full HUD), clear of the kill feed
const F_LOW = { x: 48, bottom: 1040, max: 4 };     // bottom-left, over the dark band that hides the footage's caption
const F_XP = { x: 900, bottom: 760, max: 3 };      // the zoomed XP Feed view: right of the crosshair, above the gun cards
const F_QUEST = { x: 300, bottom: 920, max: 3 };   // the quest footage: above the ability row, right of the MAP card
// seg: { a, b, clip, s0 (source time at a), s1 (freeze at this source time), hold (frozen source time) }
const SCENES = [
  { a: 0, b: 2.2, ch: -1, segs: [{ clip: "intro", hold: 0 }], band: true, label: true },
  { a: 2.2, b: 9.0, ch: 0, badge: "1 · START", title: "Round start", sub: "Ready?, the 3-2-1 and GO!", feed: F_LOW, band: true, label: true,
    segs: [{ a: 2.2, b: 6.45, clip: "intro", hold: 0 }, { a: 6.45, b: 9.0, clip: "intro", s0: 0.4 }] },
  { a: 9.0, b: 22.9, ch: 1, badge: "2 · SPLATS", title: "Splat banners", sub: "On the announcement plate", feed: F_LEFT,
    segs: [{ a: 9.0, b: 18.1, clip: "pf", s0: 2.5 }, { a: 18.1, b: 19.8, clip: "pf", s0: 15.5 }, { a: 19.8, b: 21.4, clip: "pf", s0: 2.6 }, { a: 21.4, b: 22.9, clip: "pf", s0: 7.6 }] },
  { a: 22.9, b: 28.5, ch: 2, badge: "3 · REWARDS", title: "XP Feed and coins", sub: "Lines pop, coins reach the pill", feed: F_XP, xpcap: true,
    segs: [{ a: 22.9, b: 24.9, clip: "xp", s0: 0.3 }, { a: 24.9, b: 28.5, clip: "xp", s0: 4.45 }] },
  { a: 28.5, b: 36.4, ch: 3, badge: "4 · SCORE", title: "Score and lead", sub: "Points, the score boxes, the lead", feed: F_LEFT,
    segs: [{ a: 28.5, b: 34.0, clip: "pf", s0: 3.9 }, { a: 34.0, b: 36.4, clip: "pf", s0: 18.9 }] },
  { a: 36.4, b: 38.0, ch: 4, badge: "5 · CLOCK", title: "1 minute left", sub: "The clock turns yellow with a kick", feed: F_LEFT, band: true, label: true,
    segs: [{ clip: "top", s0: 3.9 }] },
  { a: 38.0, b: 40.1, ch: 4, badge: "5 · CLOCK", title: "30 seconds left", sub: "The plate call-out at 0:30", feed: F_LEFT, clock30: true,
    segs: [{ clip: "pf", s0: 12.4 }] },
  { a: 40.1, b: 45.0, ch: 4, badge: "5 · CLOCK", title: "The last 10 seconds", sub: "A tick on every number of the ring", feed: F_LEFT,
    segs: [{ clip: "pf", s0: 21.0 }] },
  { a: 45.0, b: 52.4, ch: 4, badge: "5 · CLOCK", title: "Tied at 0:00: overtime", sub: "The mode flips to OVERTIME", feed: F_LEFT, band: true, label: true,
    segs: [{ clip: "top", s0: 11.9 }] },
  { a: 52.4, b: 54.9, ch: 4, badge: "5 · CLOCK", title: "Time's up", sub: "The clock hits 0:00 with a team ahead", feed: F_LEFT, timesUp: true,
    segs: [{ clip: "pf", hold: 23.1 }] },
  { a: 54.9, b: 64.5, ch: 5, badge: "6 · FLAGS", title: "Capture the Flag", sub: "Good news chimes, bad news alarms", feed: F_LEFT, band: true, label: true,
    segs: [{ a: 54.9, b: 56.6, clip: "ctf", s0: 0.2 }, { a: 56.6, b: 58.25, clip: "ctf", s0: 6.95 }, { a: 58.25, b: 60.5, clip: "ctf", s0: 9.8, s1: 11.6 },
      { a: 60.5, b: 64.5, clip: "ctf", s0: 16.9, s1: 18.0 }] },
  { a: 64.5, b: 66.5, ch: 6, badge: "7 · MORE", title: "Gun Game", sub: "Up to the next gun", feed: F_LEFT, segs: [{ clip: "pf", s0: 14.6 }] },
  { a: 66.5, b: 71.0, ch: 6, badge: "7 · MORE", title: "Quest completed", sub: "The weekly-quest banner", feed: F_QUEST, segs: [{ clip: "quest", s0: 0.3 }] },
];
const DUR = 71.0;
const sceneAt = (t) => SCENES.find((s) => t >= s.a && t < s.b) || SCENES[SCENES.length - 1];
function segAt(sc, t) {
  for (const s of sc.segs) { const a = s.a ?? sc.a, b = s.b ?? sc.b; if (t >= a && t < b) return { ...s, a, b }; }
  const s = sc.segs[sc.segs.length - 1]; return { ...s, a: s.a ?? sc.a, b: s.b ?? sc.b };
}
function srcTime(sg, t) { if (sg.hold !== undefined) return sg.hold; const s = sg.s0 + (t - sg.a); return sg.s1 !== undefined ? Math.min(s, sg.s1) : s; }

// ------------------------------------------------------------------ sounds (every cue plays with a pill)
const CUES = [];
const cue = (t, name, gain, o = {}) => CUES.push({ t: +t.toFixed(3), name, gain, ...o });
// 1 START
cue(2.6, "Ready", 0.8);
cue(4.15, "CountdownTick", 0.6, { count: 3, every: 0.75, sub: "Pre-round countdown tick: 3, 2, 1" });
cue(6.45, "GoHorn", 0.85, { sub: "GO! round start: the HUD lands" });
// 2 SPLATS (kill moments of the footage: 3.03, 6.07, 8.03, 10.33, 15.97 s; two replays for Shutdown / Revenge)
cue(9.53, "FirstSplat", 0.8);
cue(12.57, "DoubleSplat", 0.8);
cue(14.53, "TripleSplat", 0.8);
cue(16.83, "QuadSplat", 0.8);
cue(18.57, "MultiSplat", 0.8);
cue(20.23, "Shutdown", 0.8);
cue(21.83, "Revenge", 0.8);
// 3 REWARDS (polish_xp_feed: Kill line 0.73, coins at the pill 1.53-1.73, Assist line 4.73, Dominating line 6.77)
cue(23.33, "XpFeedPop", 0.6, { sub: "An XP Feed line stamps in ([+5 Coins] Kill)" });
cue(24.13, "CoinPickup", 0.6, { label: "CoinPickup  ×4", sub: "Each coin reaching the pill, pitch rising on the run" });
[1.06, 1.12, 1.19].forEach((p, k) => cue(24.13 + 0.07 * (k + 1), "CoinPickup", 0.6, { pitch: p, pill: false }));
cue(25.18, "AssistConfirm", 0.6, { sub: "You get an assist: the [+3 Coins] Assist line" });
cue(27.22, "Dominating", 0.8, { sub: "XP line: Dominating! (a 3-splat streak)" });
// 4 SCORE (polish_final: a teammate splatted 4.33, your splat 6.07, your lead 8.03, theirs 19.93)
cue(28.93, "AllySplatted", 0.7, { sub: "A teammate is splatted (kill feed, their card greys)" });
cue(30.67, "ScorePop", 0.6, { sub: "Your team's score box bumps on the top bar" });
cue(31.07, "PointsPop", 0.6, { sub: "The +5p points feed pops by the crosshair" });
cue(32.72, "Leading", 0.8, { sub: "Your team takes the lead: your Points splat swells" });
cue(35.05, "LeadLost", 0.8, { sub: "The lead moves to the enemy: their splat swells" });
// 5 CLOCK
cue(36.9, "OneMinute", 0.8, { sub: "1 minute left: the clock turns yellow" });
cue(38.6, "ThirtySeconds", 0.8);
cue(40.5, "FinalCount", 0.6, { count: 10, every: 1.0, sub: "Last 10 seconds: one tick per number, 10 to 1" });
cue(50.57, "Overtime", 0.8, { sub: "Tied at 0:00: OVERTIME" });
cue(52.7, "TimesUp", 0.85);
// 6 FLAGS
cue(55.2, "FlagTaken", 0.8, { sub: "Your team grabs the enemy flag" });
cue(56.85, "FlagStolen", 0.8, { sub: "The enemy grabs YOUR flag (bad news)" });
cue(58.55, "FlagDropped", 0.8, { sub: "A flag is dropped" });
cue(60.05, "FlagReturned", 0.8, { sub: "Your flag goes home" });
cue(60.8, "FlagCaptured", 0.8, { sub: "Your team captures a flag" });
cue(62.9, "FlagLost", 0.8, { sub: "The enemy captures your flag" });
// 7 MORE
cue(64.93, "GunGameUpgrade", 0.75, { sub: "Gun Game: up to the next gun (the gun card swaps)" });
cue(67.05, "QuestComplete", 0.8, { sub: "The Quest Completed banner" });

// ------------------------------------------------------------------ the announcement plate (final.js lane A, live geometry)
const AN = { X: 624, Y: 253, CX: 335.35, CY: 54.45, TX: 360.5, TY: 51, BAR: 573.2, SX: 685 / 354, SY: 99 / 89 };
const DROPS = [[1, 829, 656, 20, 17], [2, 885, 671, 14, 9], [3, 912, 722, 13, 10], [4, 1039, 678, 13, 9], [5, 1124, 698, 14, 11]]
  .map(([i, x, y, w, h]) => ({ k: "d" + i, x: x - 784, y: y - 656, w, h, cx: x - 784 + w / 2, cy: y - 656 + h / 2 }));
const PLATE_POP = { From: 0.7, Peak: 1.04, Hit: 0.08, Settle: 0.12, Turn: 0 };
function wiggleCalm(t) {
  if (t <= 0 || t > 1) return { sx: 1, sy: 1, r: 0 };
  const k = Math.exp(-t / 0.2), w = Math.sin(2 * Math.PI * 4 * t);
  return { sx: 1 + 0.02 * k * w, sy: 1 - 0.04 * k * w, r: 1.6 * Math.exp(-t / 0.24) * Math.sin(2 * Math.PI * 3 * t) };
}
function pop(t, dur = 0.3, from = 0, peak = 1.15) {
  if (t <= 0) return from; const u = t / dur; if (u >= 1) return 1;
  if (u < 0.55) return lerp(from, peak, K.outQuart(u / 0.55)); return lerp(peak, 1, K.outCubic((u - 0.55) / 0.45));
}
const LIME = "#A2F00C", PINK = "#FD3AE4", GOLD = "#FFDE36";
// views: the full-scale HUD (pf, intro, xp unused), final_top (x1.25 on the top bar), final_streaks (x1.12)
const T_FULL = { s: 1, x0: 960, y0: 65 }, T_TOP = { s: 1.25, x0: 960, y0: 81 }, T_CTF = { s: 1.12, x0: 846, y0: 74.4 };
function applyT(g, T) { g.translate(T.x0, T.y0); g.scale(T.s, T.s); g.translate(-960, -65); }
// lines: [{ t0, t1, parts: [[text, colour|null]], T }]; a newer line replaces the one showing at once (the chain punch)
const W1 = (s, c = null) => [s, c];
const LINES = [
  { t0: 2.6, t1: 3.85, parts: [W1("READY?")], T: T_FULL },
  { t0: 6.45, t1: 8.4, parts: [W1("GO!")], T: T_FULL },
  { t0: 9.53, t1: 11.7, parts: [W1("FIRST SPLAT!")], T: T_FULL },
  { t0: 12.57, t1: 14.53, parts: [W1("DOUBLE SPLAT!")], T: T_FULL },
  { t0: 14.53, t1: 16.83, parts: [W1("TRIPLE SPLAT!")], T: T_FULL },
  { t0: 16.83, t1: 18.57, parts: [W1("QUAD SPLAT!")], T: T_FULL },
  { t0: 18.57, t1: 19.8, parts: [W1("MULTI SPLAT!")], T: T_FULL },
  { t0: 20.23, t1: 21.4, parts: [W1("SHUTDOWN!")], T: T_FULL },
  { t0: 21.83, t1: 22.9, parts: [W1("REVENGE!")], T: T_FULL },
  { t0: 36.9, t1: 38.0, parts: [W1("1 MINUTE LEFT!")], T: T_TOP },
  { t0: 38.6, t1: 40.1, parts: [W1("30 SECONDS LEFT!")], T: T_FULL },
  { t0: 50.57, t1: 52.4, parts: [W1("OVERTIME!")], T: T_TOP },
  { t0: 52.7, t1: 54.9, parts: [W1("TIME'S UP!")], T: T_FULL },
  { t0: 55.2, t1: 56.6, parts: [W1("LIME", LIME), W1(" TOOK THE FLAG!")], T: T_CTF },
  // 56.85: the footage's own "PINK TOOK YOUR FLAG!" plate
  { t0: 58.55, t1: 60.05, parts: [W1("PINK", PINK), W1(" DROPPED "), W1("YOUR FLAG", LIME), W1("!")], T: T_CTF },
  { t0: 60.05, t1: 60.5, parts: [W1("YOUR FLAG", LIME), W1(" IS BACK!")], T: T_CTF },
  { t0: 60.8, t1: 62.9, parts: [W1("LIME", LIME), W1(" CAPTURED THE FLAG!")], T: T_CTF },
  { t0: 62.9, t1: 64.5, parts: [W1("PINK", PINK), W1(" CAPTURED "), W1("YOUR FLAG", LIME), W1("!")], T: T_CTF },
];
for (let i = 0; i < LINES.length; i++) { const n = LINES[i + 1]; LINES[i].cut = n && n.t0 <= LINES[i].t1 + 0.42 ? n.t0 : null; }
function measure(g, s, size) { g.save(); g.font = `${size}px ${M.FONT}`; g.letterSpacing = "0.54px"; const w = g.measureText(s).width; g.restore(); return w; }
function lineText(g, parts, cx, cy, fs, alpha) {
  g.save(); g.globalAlpha *= alpha; g.font = `${fs}px ${M.FONT}`; g.letterSpacing = "0.54px"; g.textBaseline = "middle"; g.textAlign = "left";
  g.lineJoin = "round"; const ws = parts.map(([s]) => g.measureText(s).width), tw = ws.reduce((a, b) => a + b, 0);
  for (const pass of ["shadow", "stroke", "fill"]) {
    let x = cx - tw / 2;
    parts.forEach(([s, c], i) => {
      if (pass === "shadow") { g.lineWidth = 4; g.strokeStyle = "rgba(10,10,18,0.9)"; g.fillStyle = "rgba(10,10,18,0.9)"; g.strokeText(s, x, cy + 1.5); g.fillText(s, x, cy + 1.5); }
      else if (pass === "stroke") { g.lineWidth = 4; g.strokeStyle = "#0a0a12"; g.strokeText(s, x, cy); }
      else { g.fillStyle = c || "#fff"; g.fillText(s, x, cy); }
      x += ws[i];
    });
  }
  g.restore();
}
function drawPlate(g, t, L) {
  const at = t - L.t0; if (at < 0) return;
  if (L.cut !== null && t >= L.cut) return;                     // the next line took the plate
  const xt = t - L.t1; if (xt > 0.42) return;
  const text = L.parts.map(([s]) => s).join("");
  let fs = 24.4, w = measure(g, text, fs); const room = AN.BAR - 32;
  if (w > room) { fs = Math.max(19.5, 24.4 * room / w); w = measure(g, text, fs); }
  const stretch = Math.max(1, (w + 32) / AN.BAR);
  const l = K.land(at, PLATE_POP, 2.2, 1), dry = xt > 0 ? K.dry(xt, 1.6) : { s: 1, a: 1 }, wg = wiggleCalm(at - 0.18);
  g.save(); applyT(g, L.T);
  g.globalAlpha = l.a * dry.a;
  g.translate(AN.X + AN.CX, AN.Y + AN.CY); g.rotate(wg.r * Math.PI / 180); g.scale(l.s * dry.s * wg.sx, l.s * dry.s * wg.sy); g.translate(-AN.CX, -AN.CY);
  g.save(); g.translate(AN.CX, 0); g.scale(stretch, 1); g.translate(-AN.CX, 0); g.scale(AN.SX, AN.SY);
  DROPS.forEach((d, i) => {   // the droplets nudge out from under the plate
    const dt2 = at - 0.08 - i * 0.03; if (dt2 <= 0) return; const s2 = pop(dt2, 0.22, 0, 1.1), k2 = 1 - K.outCubic(clamp(dt2 / 0.22, 0, 1));
    const im = M.img(d.k); if (!im) return;
    g.save(); g.translate(d.cx + (177 - d.cx) * k2 * 0.3, d.cy + (49 - d.cy) * k2 * 0.3); g.scale(s2, s2); g.drawImage(im, -d.w / 2, -d.h / 2, d.w, d.h); g.restore();
  });
  const goo = M.img("goo"); if (goo) g.drawImage(goo, 0, 9, 347, 80.5);
  g.restore();
  const cx = AN.CX + (AN.TX - AN.CX) * stretch;
  lineText(g, L.parts, cx, AN.TY, fs, clamp((at - 0.06) / 0.12, 0, 1));
  g.restore();
}

// ------------------------------------------------------------------ the live countdown ring (final.js renderCountdown), for the 3-2-1
function drawRing(g, t, t0, n, dur, T = T_FULL) {
  const at = t - t0; if (at < 0 || at >= dur) return;
  const frac = at / dur;
  g.save(); applyT(g, T); g.translate(960, 356.5);
  g.globalAlpha = clamp(at / 0.06, 0, 1);
  g.beginPath(); g.arc(0, 0, 58, 0, Math.PI * 2); g.fillStyle = "rgba(10,7,18,0.82)"; g.fill(); g.lineWidth = 4; g.strokeStyle = "#0a0712"; g.stroke();
  g.beginPath(); g.arc(0, 0, 58, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * (1 - frac)); g.lineWidth = 7; g.lineCap = "round"; g.strokeStyle = "#fff"; g.stroke();
  const sc = frac < 0.2 ? lerp(1.6, 1, K.outCubic(frac / 0.2)) : 1; g.scale(sc, sc);
  g.font = `72px ${M.FONT}`; g.textAlign = "center"; g.textBaseline = "middle"; g.lineJoin = "round";
  g.lineWidth = 8; g.strokeStyle = "#0a0712"; g.strokeText(String(n), 0, 4); g.fillStyle = "#fff"; g.fillText(String(n), 0, 4);
  g.restore();
}

// ------------------------------------------------------------------ the clock digits (for 0:30 and 0:00 on polish_final)
function drawClock(g, str, color, kickAt, t) {
  g.save(); g.fillStyle = "rgb(8,11,20)"; g.fillRect(884, 22, 152, 50);
  const k = kickAt !== null ? K.punch(t - kickAt, 1.16, 1.4) : 1;
  g.translate(959, 47); g.scale(k, k); g.font = `53.6px ${M.FONT}`; g.textAlign = "center"; g.textBaseline = "alphabetic";
  g.fillStyle = color; g.fillText(str, 0, 18); g.restore();
}

// ------------------------------------------------------------------ the +5p points feed (CombatTextScreen PointsFeed look)
function drawPointsFeed(g, t, t0) {
  const at = t - t0; if (at < 0 || at > 2.3) return;
  const out = at > 1.9 ? K.dry(at - 1.9, 1.6) : { s: 1, a: 1 };
  const x = 1012, y = 598, w = 962 * 0.4, h = 184 * 0.4;
  g.save(); g.globalAlpha = out.a; g.translate(x, y + h / 2); g.scale(out.s, out.s);
  const sx = K.outQuart(clamp(at / 0.18, 0, 1));                                  // the splash shoots out to the right
  const sp = M.img("splash"); if (sp) { g.save(); g.scale(Math.max(0.05, sx), 1); g.drawImage(sp, 0, -h / 2, w, h); g.restore(); }
  const ns = at < 0.25 ? lerp(1.5, 1, K.outCubic(at / 0.25)) : 1;                   // the number stamps
  g.save(); g.translate(56, 0); g.scale(ns, ns);
  M.text(g, "+5p", 0, 2, { size: 34, color: "#FFD84A", stroke: 7, strokeColor: "#0a0a12" }); g.restore();
  const ta = clamp((at - 0.12) / 0.15, 0, 1);
  M.text(g, "Eliminated", 108, 2, { size: 25, align: "left", stroke: 6, strokeColor: "#0a0a12", alpha: ta });
  M.text(g, "VexaRay", 243, 2, { size: 25, align: "left", color: PINK, stroke: 6, strokeColor: "#0a0a12", alpha: ta });
  g.restore();
}

// ------------------------------------------------------------------ covers for the footage's own captions
function band(g) { const lg = g.createLinearGradient(0, 880, 0, 1080); lg.addColorStop(0, "rgba(8,10,22,0)"); lg.addColorStop(0.27, "rgba(8,10,22,0.9)"); lg.addColorStop(0.3, "rgba(8,10,22,1)"); lg.addColorStop(1, "rgba(8,10,22,1)"); g.fillStyle = lg; g.fillRect(0, 880, W, 200); }
function labelPatch(g, im) {   // sky from right of the label drawn over it, feathered at the bottom so no seam shows
  if (!im) return; g.drawImage(im, 432, 0, 26, 68, 0, 0, 432, 68);
  for (let y = 68; y < 90; y += 2) { g.save(); g.globalAlpha = 1 - (y - 68) / 22; g.drawImage(im, 432, y, 26, 2, 0, y, 432, 2); g.restore(); }
}
function xpCapPatch(g, im) { if (im) g.drawImage(im, 1888, 24, 20, 92, 0, 24, 1888, 92); }  // the polish_xp_feed caption + label

// ------------------------------------------------------------------ the scene
M.scene("sfx_hud", DUR, (t, g) => {
  const sc = sceneAt(t);
  if (FRAME) g.drawImage(FRAME, 0, 0, W, H);
  if (sc.label) labelPatch(g, FRAME);
  if (sc.xpcap) xpCapPatch(g, FRAME);
  if (sc.timesUp) {   // freeze at 0:09 (lime 91, pink 92: not tied) with the ring taken off (sky from before it showed) and the clock at 0:00
    const nr = M.img("noRing"); if (nr) g.drawImage(nr, 880, 280, 160, 150, 880, 280, 160, 150);
    drawClock(g, "00:00", "#F85050", 52.7, t);
  }
  if (sc.clock30) drawClock(g, t < 38.6 ? "00:31" : "00:30", "#FCE048", 38.6, t);
  if (sc.band) band(g);
  // overlays
  for (const L of LINES) if (t >= sc.a - 0.01 && L.t0 < sc.b && L.t0 >= sc.a - 0.01) drawPlate(g, t, L);
  if (sc.ch === 0) [3, 2, 1].forEach((n, k) => drawRing(g, t, 4.15 + 0.75 * k, n, 0.75));
  drawPointsFeed(g, t, 31.07);
  // header + sound feed
  if (sc.ch >= 0) S.header(g, t, { badge: sc.badge, title: sc.title, sub: sc.sub, chapters: CH, at: sc.ch, t0: sc.a });
  if (sc.feed) {   // pills of the run of scenes sharing this feed spot
    let a = sc.a, b = sc.b; const key = JSON.stringify(sc.feed);
    for (let i = SCENES.indexOf(sc) - 1; i >= 0 && JSON.stringify(SCENES[i].feed) === key; i--) a = SCENES[i].a;
    for (let i = SCENES.indexOf(sc) + 1; i < SCENES.length && JSON.stringify(SCENES[i].feed) === key; i++) b = SCENES[i].b;
    S.feed(g, t, CUES.filter((c) => c.t >= a && c.t < b), sc.feed);
  }
  M.titleCard(g, t, { cat: "SFX", title: "Combat call-outs and match flow", sub: "Round start, splat banners, rewards, score, clock, flags, quests" });
}, {
  cues: CUES,
  prepare: async (t) => { const sc = sceneAt(t), sg = segAt(sc, t); FRAME = await load(sg.clip, Math.round(srcTime(sg, t) * FPS)); },
});
