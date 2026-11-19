// sfx_results.js — gameplay SFX plan, video "Results and rewards" (agent D, port 9305).
// The end of a match as built: the clock runs out (polish_final footage, frames in ../sfx_hud/pf), TIME'S UP!, the MVP banner,
// the judging bars, the outcome jingles, the Top 3 show (top3_show footage, frames in t3/), the Top 5 line-up and the XP /
// coin count with LEVEL UP!. The MVP banner, the judging bars and the line-up are the Studio captures in
// reference/match_end/captures (cut out by make_art.py). Ranked and the Pass have no screens yet: their lines are drawn in
// the results' own text style and labelled as placeholders. Pure function of t.
import * as M from "../mk.js";
import * as S from "../sfx.js";
const K = M.K, W = M.W, H = M.H;
const { clamp, lerp, u01, ease } = M;

const CARDS = {};   // the three outcome cards, drawn once
M.boot({
  art: {
    noRing: "../sfx_hud/pf/f00600.jpg", wait: "art/judge_wait.jpg", result: "art/judge_result.jpg", mvp: "art/mvp_banner.png", lbg: "art/lineup_bg.jpg", lobby: "art/lobby.png",
    l0: "art/lineup_0.png", l1: "art/lineup_1.png", l2: "art/lineup_2.png", l3: "art/lineup_3.png", l4: "art/lineup_4.png",
  },
  onReady: () => {
    for (const k of ["win", "lose", "tie"]) { const c = document.createElement("canvas"); c.width = W; c.height = H; CARDS[k] = c; }
    CARDS.win.getContext("2d").drawImage(M.img("result"), 0, 0);
    CARDS.lose.getContext("2d").drawImage(M.img("result"), 0, 0);
    // the tie: the waiting bars (both stopped level), "IT'S A TIE!" stamped where the title is, equal totals
    const g = CARDS.tie.getContext("2d"), im = M.img("wait");
    g.drawImage(im, 0, 0);
    g.drawImage(im, 400, 205, 20, 140, 700, 205, 520, 140);     // the "Judging..." title off
    g.drawImage(im, 650, 345, 20, 140, 425, 345, 195, 140);     // the left "??" off
    g.drawImage(im, 1240, 345, 20, 140, 1310, 345, 195, 140);   // the right "??" off
    M.text(g, "IT'S A TIE!", 960, 272, { size: 104, stroke: 16, strokeColor: "#0a0812" });
    M.text(g, "21", 520, 420, { size: 150, stroke: 16, strokeColor: "#0a0812" });
    M.text(g, "21", 1402, 420, { size: 150, stroke: 16, strokeColor: "#0a0812" });
  },
});

// ------------------------------------------------------------------ footage
const FPS = 30;
const CLIPS = { pf: { dir: "../sfx_hud/pf", n: 780, t0: 0 }, t3: { dir: "t3", n: 189, t0: 4.3 } };
const cache = new Map();
function load(clip, src) {
  const C = CLIPS[clip], i = clamp(Math.round((src - C.t0) * FPS), 0, C.n - 1), key = clip + i;
  if (cache.has(key)) return cache.get(key);
  const p = new Promise((res) => { const im = new Image(); im.onload = () => res(im); im.onerror = () => { console.error("missing frame " + key); res(null); }; im.src = `${C.dir}/f${String(i).padStart(5, "0")}.jpg`; });
  cache.set(key, p); if (cache.size > 60) cache.delete(cache.keys().next().value); return p;
}
let FRAME = null;

// ------------------------------------------------------------------ scenes
const CH = ["END", "MVP", "JUDGING", "OUTCOME", "TOP 3", "LINE-UP", "REWARDS"];
const F_LOW = { x: 48, bottom: 1040, max: 3 }, F_JUDGE = { x: 48, bottom: 342, max: 1 }, F_T3 = { x: 48, bottom: 1040, max: 1 }, F_SKY = { x: 48, bottom: 600, max: 4 };
const SCENES = [
  { a: 0, b: 2.2, ch: -1, kind: "end", clip: "pf", s0: 20.6, s1: 20.6 },
  { a: 2.2, b: 6.4, ch: 0, kind: "end", clip: "pf", s0: 20.6, s1: 23.1, badge: "1 · END", title: "Time's up", sub: "The clock runs out", feed: F_LOW },
  { a: 6.4, b: 9.8, ch: 1, kind: "mvp", badge: "2 · MVP", title: "The MVP shot", sub: "The MVP banner splats on", feed: F_LOW },
  { a: 9.8, b: 15.0, ch: 2, kind: "judge", badge: "3 · JUDGING", title: "Judging", sub: "Drumroll, then the result", feed: F_JUDGE },
  { a: 15.0, b: 23.4, ch: 3, kind: "outcome", badge: "4 · OUTCOME", title: "Victory, defeat or a draw", sub: "The jingle each player hears", feed: F_LOW },
  { a: 23.4, b: 27.6, ch: 4, kind: "top3", clip: "t3", s0: 4.45, badge: "5 · TOP 3", title: "The Top 3 show", sub: "3rd, 2nd, then 1st land", feed: F_T3 },
  { a: 27.6, b: 31.4, ch: 5, kind: "lineup", badge: "6 · LINE-UP", title: "The line-up", sub: "The Top 5 line-up style", feed: F_SKY },
  { a: 31.4, b: 43.0, ch: 6, kind: "lineup", rewards: true, badge: "7 · REWARDS", title: "XP, level, rank, pass", sub: "The counters and what they unlock", feed: F_SKY },
];
const DUR = 43.0;
const sceneAt = (t) => SCENES.find((s) => t >= s.a && t < s.b) || SCENES[SCENES.length - 1];
const srcOf = (sc, t) => Math.min(sc.s0 + (t - sc.a), sc.s1 ?? 1e9);

// ------------------------------------------------------------------ sounds
const E = { timesUp: 4.7, mvp: 6.8, roll: 10.2, reveal: 12.4, win: 15.5, lose: 18.0, draw: 21.0, podium: 24.12, lineup: 28.0, xp: 31.8, level: 33.5, rankUp: 36.0, rankDown: 38.3, pass: 40.6 };
const CUES = [];
const cue = (t, name, gain, o = {}) => CUES.push({ t, name, gain, ...o });
cue(E.timesUp, "TimesUp", 0.85, { sub: "Time's up: the clock hits 0:00, the TIME'S UP! stamp" });
cue(E.mvp, "MvpReveal", 0.8, { sub: "MVP shot: the MVP banner splats on" });
cue(E.roll, "JudgeDrumroll", 0.75, { sub: "Judging: drumroll under JUDGING..." });
cue(E.reveal, "JudgeReveal", 0.8, { sub: "Judging: the bars stop, LIME WINS!" });
cue(E.win, "Victory", 0.8, { sub: "Victory: your team won" });
cue(E.lose, "Defeat", 0.8, { sub: "Defeat: the other team won" });
cue(E.draw, "DrawJingle", 0.8, { sub: "Draw: IT'S A TIE!" });
cue(E.podium, "PodiumHit", 0.75, { count: 3, every: 0.68, sub: "Top 3: each podium plate lands, 3rd, 2nd, 1st" });
cue(E.lineup, "LineupPop", 0.6, { count: 5, every: 0.3, sub: "Line-up: each card pops in, 5th to 1st" });
cue(E.xp, "XpTick", 0.55, { count: 12, every: 0.1, sub: "XP / coin counters ticking up" });
cue(E.level, "LevelUp", 0.8, { sub: "LEVEL UP! stamps under the XP" });
cue(E.rankUp, "RankUp", 0.8, { sub: "Ranked: rank up (placeholder line)" });
cue(E.rankDown, "RankDown", 0.8, { sub: "Ranked: rank down (placeholder line)" });
cue(E.pass, "PassTierUp", 0.8, { sub: "Pass tier unlocked (placeholder line)" });

// ------------------------------------------------------------------ helpers
function pop(t, dur = 0.3, from = 0, peak = 1.15) {
  if (t <= 0) return from; const u = t / dur; if (u >= 1) return 1;
  if (u < 0.55) return lerp(from, peak, K.outQuart(u / 0.55)); return lerp(peak, 1, K.outCubic((u - 0.55) / 0.45));
}
const plainBg = (g, key, x = 30) => { const im = M.img(key); if (im) g.drawImage(im, x, 0, 1, H, 0, 0, W, H); };
// the results' words: Fredoka, white with a dark outline (the "+340 XP +60 COINS" / "LEVEL UP!" look of the captures)
function words(g, parts, cx, base, size, { alpha = 1, scale = 1 } = {}) {
  g.save(); g.globalAlpha *= alpha; g.font = `${size}px ${M.FONT}`; g.textBaseline = "alphabetic"; g.lineJoin = "round";
  const ws = parts.map(([s]) => g.measureText(s).width), tw = ws.reduce((a, b) => a + b, 0);
  g.translate(cx, base - size * 0.35); g.scale(scale, scale); g.translate(-cx, -(base - size * 0.35));
  for (const pass of [0, 1]) { let x = cx - tw / 2; parts.forEach(([s, c], i) => {
    if (pass === 0) { g.lineWidth = size * 0.2; g.strokeStyle = "#0a0812"; g.strokeText(s, x, base); } else { g.fillStyle = c || "#fff"; g.fillText(s, x, base); }
    x += ws[i]; }); }
  g.restore();
}
function youTag(g, x, y, s = 1) {   // the line-up's purple YOU pill
  g.save(); g.translate(x, y); g.scale(s, s); M.rrect(g, -30, -15, 60, 30, 15); g.fillStyle = "#8a4dff"; g.fill(); g.lineWidth = 3; g.strokeStyle = "#0a0812"; g.stroke();
  M.text(g, "YOU", 0, 1, { size: 20 }); g.restore();
}

// ------------------------------------------------------------------ scene parts
function drawEnd(g, t, sc) {
  if (FRAME) g.drawImage(FRAME, 0, 0, W, H);
  if (t >= E.timesUp) {   // 0:00: the ring off (the sky from before it showed) and the clock digits at 00:00
    const nr = M.img("noRing"); if (nr) g.drawImage(nr, 880, 280, 160, 150, 880, 280, 160, 150);
    g.save(); g.fillStyle = "rgb(8,11,20)"; g.fillRect(884, 22, 152, 50);
    g.font = `53.6px ${M.FONT}`; g.textAlign = "center"; g.fillStyle = "#F85050"; g.fillText("00:00", 959, 65); g.restore();
  }
  const at = t - E.timesUp; if (at < 0) return;
  g.fillStyle = `rgba(6,8,20,${0.55 * clamp(at / 0.3, 0, 1)})`; g.fillRect(0, 0, W, H);
  const l = K.land(at, K.Presets.Stamp, 1.6);
  g.save(); g.globalAlpha = l.a; g.translate(960, 520); g.rotate((l.r - 4) * Math.PI / 180); g.scale(l.s, l.s);
  M.text(g, "TIME'S UP!", 0, 0, { size: 150, stroke: 22, strokeColor: "#0a0812" }); g.restore();
  M.burst(g, t, E.timesUp + 0.12, 960, 520, { n: 22, speed: 900, color: "#ffffff", kind: "spark", seed: 5, life: 0.5, size: 12 });
}
function drawMvp(g, t) {
  plainBg(g, "lbg");
  const at = t - E.mvp; if (at < 0) return;
  const l = K.land(at, K.Presets.Splat, 2.2), im = M.img("mvp");
  if (im) { g.save(); g.globalAlpha = l.a; g.translate(1188, 321); g.rotate(l.r * Math.PI / 180 * 0.3); g.scale(l.s, l.s); g.drawImage(im, -528, -201); g.restore(); }
  M.burst(g, t, E.mvp + 0.1, 1000, 300, { n: 18, speed: 700, color: "#ff8a14", seed: 9, life: 0.7, size: 12 });
}
function drawJudge(g, t, sc) {
  const fadeIn = clamp((t - sc.a) / 0.3, 0, 1), revealed = t >= E.reveal, im = M.img(revealed ? "result" : "wait");
  if (fadeIn < 1) drawMvp(g, t);
  g.save(); g.globalAlpha = fadeIn;
  const push = revealed ? K.punch(t - E.reveal, 1.05, 1.6) : 1 + 0.025 * u01(t, E.roll, E.reveal);
  const sh = !revealed && t > E.roll ? 3 * u01(t, E.roll, E.reveal) * Math.sin(t * 70) : 0;
  if (im) { g.translate(960 + sh, 560); g.scale(push, push); g.translate(-960, -560); g.drawImage(im, 0, 0, W, H); }
  g.restore();
  if (revealed) {
    const fa = 0.4 * (1 - clamp((t - E.reveal) / 0.3, 0, 1)); if (fa > 0) { g.fillStyle = `rgba(255,255,255,${fa})`; g.fillRect(0, 0, W, H); }
    M.burst(g, t, E.reveal, 1080, 670, { n: 16, speed: 760, color: "#a7f019", seed: 3, life: 0.8, size: 14, dir: Math.PI, spread: 2.4 });
    M.burst(g, t, E.reveal, 1080, 670, { n: 16, speed: 760, color: "#e22fe0", seed: 4, life: 0.8, size: 14, dir: 0, spread: 2.4 });
  }
}
const OUT = [
  { key: "win", at: E.win, team: "LIME", you: [198, 380], label: "VICTORY", col: "#b6f23a", note: "You are on LIME" },
  { key: "lose", at: E.lose, team: "MAGENTA", you: [1672, 380], label: "DEFEAT", col: "#ff4fd8", note: "You are on MAGENTA" },
  { key: "tie", at: E.draw, label: "DRAW", col: "#ffffff", note: "Level bars, equal totals" },
];
function drawOutcome(g, t, sc) {
  plainBg(g, "wait", 1912); g.fillStyle = "rgba(6,8,20,0.35)"; g.fillRect(0, 0, W, H);
  const cw = 560, ch = 315, xs = [100, 680, 1260], y0 = 330;
  let live = -1; OUT.forEach((o, i) => { if (t >= o.at) live = i; });
  OUT.forEach((o, i) => {
    const inU = K.outCubic(clamp((t - sc.a - i * 0.08) / 0.35, 0, 1)); if (inU <= 0) return;
    const on = i === live, s = (on ? 1 + 0.06 * pop(t - o.at, 0.3, 0, 1.4) : 1) * (0.9 + 0.1 * inU);
    const cx = xs[i] + cw / 2, cy = y0 + ch / 2 + (1 - inU) * 60;
    g.save(); g.globalAlpha = inU * (live < 0 || on ? 1 : 0.42); g.translate(cx, cy); g.scale(s, s);
    if (on) { g.shadowColor = M.hexA(o.col, 0.8); g.shadowBlur = 40; }
    M.rrect(g, -cw / 2 - 6, -ch / 2 - 6, cw + 12, ch + 12, 22); g.fillStyle = on ? o.col : "rgba(255,255,255,0.25)"; g.fill(); g.shadowBlur = 0;
    g.save(); M.rrect(g, -cw / 2, -ch / 2, cw, ch, 18); g.clip(); if (CARDS[o.key]) g.drawImage(CARDS[o.key], -cw / 2, -ch / 2, cw, ch); g.restore();
    if (o.you) youTag(g, -cw / 2 + o.you[0] * cw / W, -ch / 2 + o.you[1] * ch / H - 22, 0.9);
    M.text(g, o.label, 0, ch / 2 + 52, { size: 44, color: on ? o.col : "#fff", stroke: 8, strokeColor: "#0a0812" });
    M.text(g, o.note, 0, ch / 2 + 98, { size: 24, font: M.BODY, weight: 800, color: "rgba(230,236,248,0.9)" });
    g.restore();
  });
}
function drawTop3(g, t, sc) {   // x1.2 from the bottom (centre x 1080): the footage's captions and badge fall off the top
  if (FRAME) g.drawImage(FRAME, 960 - 1080 * 1.2, H - H * 1.2, W * 1.2, H * 1.2);
}
const LINE = [ // the line-up columns as cut (x of the crop's left edge), popping 5th, 4th, 3rd, 2nd, 1st
  { k: "l4", x: 1380, cy: 900, order: 0 }, { k: "l0", x: 262, cy: 900, order: 1 }, { k: "l3", x: 1102, cy: 950, order: 2 },
  { k: "l1", x: 545, cy: 950, order: 3 }, { k: "l2", x: 826, cy: 1000, order: 4 },
];
function drawLineup(g, t, sc) {
  plainBg(g, "lbg");
  for (const c of LINE) {
    const at = t - (E.lineup + 0.3 * c.order); if (at < 0) continue;
    const im = M.img(c.k); if (!im) continue;
    const s = pop(at, 0.3, 0.3, 1.12), cx = c.x + im.width / 2;
    g.save(); g.globalAlpha = clamp(at / 0.06, 0, 1); g.translate(cx, c.cy); g.scale(s, s); g.translate(-cx, -c.cy); g.drawImage(im, c.x, 600); g.restore();
  }
  // XP / coins counting up, LEVEL UP!, then the rank and pass lines
  const xpU = clamp((t - E.xp) / 1.1, 0, 1), started = t >= E.xp - 0.25;
  if (started) {
    const xp = Math.round(340 * xpU), coins = Math.round(60 * xpU);
    words(g, [[`+${xp} XP  +${coins} COINS`]], 960, 112, 40, { alpha: clamp((t - E.xp + 0.25) / 0.2, 0, 1), scale: xpU < 1 ? 1 : K.punch(t - E.xp - 1.1, 1.06, 1.4) });
  }
  if (t >= E.level) words(g, [["LEVEL UP!", "#FCCB34"]], 960, 166, 35, { alpha: clamp((t - E.level) / 0.05, 0, 1), scale: pop(t - E.level, 0.3, 1.8, 0.94) });
  if (t >= E.rankUp && t < E.rankDown) words(g, [["RANK UP!", "#FCCB34"], ["  GOLD II"]], 960, 218, 35, { scale: pop(t - E.rankUp, 0.3, 1.8, 0.94) });
  if (t >= E.rankDown) words(g, [["RANK DOWN", "#8fb3e8"], ["  SILVER I"]], 960, 218, 35, { scale: pop(t - E.rankDown, 0.3, 1.8, 0.94) });
  if (t >= E.pass) words(g, [["PASS "], ["TIER 12", "#b6f23a"], [" UNLOCKED!"]], 960, 270, 35, { scale: pop(t - E.pass, 0.3, 1.8, 0.94) });
  if (t >= E.rankUp - 0.6 && t < E.pass + 2.4) {   // a note so the owner knows these two lines have no screen yet
    const a = clamp((t - E.rankUp + 0.6) / 0.3, 0, 1);
    M.text(g, "Ranked and the Pass have no results UI yet: placeholder lines in the results' text style", 960, 314, { size: 22, font: M.BODY, weight: 800, color: "rgba(16,20,40,0.85)", alpha: a });
  }
  if (sc.rewards) { const im = M.img("lobby"), at = t - sc.a; if (im && at > 0) { const s = pop(at, 0.3, 0.6, 1.08); g.save(); g.translate(1726, 1003); g.scale(s, s); g.drawImage(im, -166, -48); g.restore(); } }
  if (t >= E.level) M.burst(g, t, E.level + 0.05, 960, 152, { n: 20, speed: 520, color: "#FCCB34", kind: "spark", seed: 12, life: 0.6, size: 10 });
  if (t >= E.rankUp && t < E.rankDown) M.burst(g, t, E.rankUp + 0.05, 960, 205, { n: 16, speed: 480, color: "#FCCB34", kind: "spark", seed: 13, life: 0.55, size: 9 });
  if (t >= E.pass) M.burst(g, t, E.pass + 0.05, 960, 257, { n: 16, speed: 480, color: "#b6f23a", kind: "spark", seed: 14, life: 0.55, size: 9 });
}

// ------------------------------------------------------------------ the scene
M.scene("sfx_results", DUR, (t, g) => {
  const sc = sceneAt(t);
  if (sc.kind === "end") drawEnd(g, t, sc);
  else if (sc.kind === "mvp") drawMvp(g, t);
  else if (sc.kind === "judge") drawJudge(g, t, sc);
  else if (sc.kind === "outcome") drawOutcome(g, t, sc);
  else if (sc.kind === "top3") drawTop3(g, t, sc);
  else drawLineup(g, t, sc);
  if (sc.ch >= 0) S.header(g, t, { badge: sc.badge, title: sc.title, sub: sc.sub, chapters: CH, at: sc.ch, t0: sc.a });
  if (sc.feed) {
    let a = sc.a, b = sc.b; const key = JSON.stringify(sc.feed);
    for (let i = SCENES.indexOf(sc) - 1; i >= 0 && JSON.stringify(SCENES[i].feed) === key; i--) a = SCENES[i].a;
    for (let i = SCENES.indexOf(sc) + 1; i < SCENES.length && JSON.stringify(SCENES[i].feed) === key; i++) b = SCENES[i].b;
    S.feed(g, t, CUES.filter((c) => c.t >= a && c.t < b), sc.feed);
  }
  M.titleCard(g, t, { cat: "SFX", title: "Results and rewards", sub: "Time's up, judging, the jingles, the Top 3, the line-up, XP and unlocks" });
}, {
  cues: CUES,
  prepare: async (t) => { const sc = sceneAt(t); FRAME = sc.clip ? await load(sc.clip, srcOf(sc, t)) : null; },
});
