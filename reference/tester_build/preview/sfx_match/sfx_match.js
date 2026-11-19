// sfx_match.js — "Match, movement and UI sounds" sound-board mock-up for the tester build plan (category SFX, audio on).
// Items: S3 slide · S11 jump pad · S16 enemy-ink squelch (+ own-ink swim) · S13 heartbeat · S10 ready pings + refusal ·
//        S4 Double / Triple stingers · S5 flag ours vs theirs · S8 match flow + 30 s call-out · S6 music (lobby, battle ->
//        final minute on the bar with a riser, results) · S15 announcer (optional) · S14 emote wheel · S22 UI kit ·
//        S12 Tidewater harbour ambience.
// Pure function of t. Extra sounds: tools/sfx_sfx_match.py (names start with sfx_match_). waves.js (make_waves.py) holds
// each sound's length + envelope so the cards draw the real waveform, and each cue's gain is set from its loudness.
import * as M from "../mk.js";
import { WAVES } from "./waves.js";
const K = M.K, C = M.C, W = M.W, H = M.H;
const { clamp, lerp, u01, ease } = M;

const GREY = "#9aa0b4", LIME = C.lime, ORANGE = C.cat.SFX, GOLD = C.gold, RED = C.red, BLUE_TXT = "#86a6ff";
const TAGC = { TODAY: GREY, PLANNED: LIME, OPTIONAL: GOLD };

// ---------- background: bg_arena2 blurred once, then drifted ----------
let BG = null;
M.boot({
  art: { arena: "../art/bg_arena2.jpg" },
  onReady: () => {
    const im = M.img("arena"); if (!im) return;
    const c = document.createElement("canvas"); c.width = W; c.height = H; const x = c.getContext("2d");
    x.filter = "blur(18px)"; x.drawImage(im, -70, -70, W + 140, H + 140); BG = c;
  },
});
function bgDraw(g, t) {
  if (BG) { const z = 1.05 + 0.01 * Math.sin(t * 0.15), w = W * z, h = H * z; g.drawImage(BG, (W - w) / 2 + Math.sin(t * 0.11) * 14, (H - h) / 2 + Math.cos(t * 0.09) * 7, w, h); }
  g.fillStyle = "rgba(8,10,24,0.64)"; g.fillRect(0, 0, W, H);
  M.vignette(g, 0.5);
}

// ---------- timeline ----------
// S6 music: each bed plays ~4.5 s on its own (battle 4.5 s before the riser); everything after it moves by SH.
const MUS0 = 30.5, MUS1 = 51.45, SH = MUS1 - 44.0, sh = (x) => +(x + SH).toFixed(3);
const DUR = sh(57.9);
const B = {
  mov: [2.4, 10.4], s3: [2.4, 4.8], s11: [4.8, 7.5], s16: [7.5, 10.4],
  fb: [10.4, 15.6], s13: [10.4, 12.8], s10: [12.8, 15.6],
  kf: [15.6, 21.1], s4: [15.6, 18.5], s5: [18.5, 21.1],
  mf: [21.1, 30.5],
  mus: [MUS0, MUS1], lob: [MUS0, 35.55], bat: [35.55, 46.3], res: [46.3, MUS1],
  ann: [sh(44.0), sh(47.2)], emo: [sh(47.2), sh(50.3)], ui: [sh(50.3), sh(53.4)], amb: [sh(53.4), sh(56.4)], recap: [sh(56.4), DUR],
};
const E = {
  s3Sweep: [2.75, 3.25], s3Slide: 3.5,
  s11Jump: 5.15, s11Pad: 6.05,
  s16Low: [7.8, 8.12], s16Swim: 8.55, s16Enemy: [9.5, 9.85],
  s13Sweep: [10.7, 11.15], s13Hurt: 11.25, s13Beat: 11.45,
  s10X: 13.15, s10G: 13.9, s10Use: 14.5, s10No: 14.95,
  s4Kills: [15.9, 16.12, 16.34], s4Double: 16.85, s4Triple: 17.55,
  s5Alert: 18.85, s5Ours: 19.6, s5Theirs: 20.35,
  mfReady: 21.3, mfBeeps: [22.55, 23.0, 23.45], mfGo: 23.9, mf60: 24.8, mf30: 25.9, mfTicks: [27.0, 27.25, 27.5], mfWin: 27.9, mfLose: 29.35,
  // battle 35.6 -> 41.6 (3 bars at 120 bpm); riser over its last 3 beats; final-minute on the next bar (41.6)
  lobby: 30.7, battle: 35.6, riser: 40.1, final: 41.6, results: 46.4,
  vo30: sh(44.3), voDouble: sh(45.6), voVictory: sh(46.5),
  wheelOpen: sh(47.35), wheelTicks: [sh(47.7), sh(47.9), sh(49.15)], cheer: sh(48.05), dance: sh(49.4),
  uiOpen: sh(50.4), uiHover: [sh(50.95), sh(51.95)], uiClick: sh(51.25), uiConfirm: sh(51.6), uiError: sh(52.2), uiBack: sh(52.75),
  harbour: sh(53.55), recapPing: sh(56.5),
};
const BEAT_OFFS = [0, 0.22, 0.78, 1.0];

const CAPS = [
  { a: 2.55, b: 4.6, id: "S3", title: "Slide sound", line: "Silent today; a quick friction swish when you slide" },
  { a: 4.95, b: 7.3, id: "S11", title: "Jump pad sound", line: "Today a pad launch plays the small jump pop" },
  { a: 7.65, b: 10.2, id: "S16", title: "Enemy-ink squelch", line: "Own ink sounds soft and wet; enemy ink sticks and buzzes" },
  { a: 10.55, b: 12.6, id: "S13", title: "Low-health heartbeat", line: "Silent today; under 30 % HP a heartbeat plays" },
  { a: 12.95, b: 15.4, id: "S10", title: "Ready pings + refusal", line: "X and G ping when ready; the refusal buzz already exists" },
  { a: 15.75, b: 18.3, id: "S4", title: "Kill-feat stingers", line: "Double and Triple Splat get their own stingers" },
  { a: 18.65, b: 20.95, id: "S5", title: "Flag sounds: ours vs theirs", line: "Good news chimes, bad news alarms; today one alert for both" },
  { a: 21.25, b: 30.3, id: "S8", title: "Match flow + 30 s call-out", line: "Start, 1:00, 0:30, last 10 s, result: only 0:30 is silent today" },
  { a: 30.65, b: 35.4, id: "S6", title: "Music: lobby loop", line: "Today the lobby plays the battle track slowed down" },
  { a: 35.65, b: 46.2, id: "S6", title: "Music: battle, then final minute", line: "The final-minute track starts on the bar, after a riser" },
  { a: 46.45, b: 51.25, id: "S6", title: "Music: results bed", line: "Today the 17.5 s end show runs on silence" },
  { a: sh(44.15), b: sh(47.0), id: "S15", title: "Announcer voice (OPTIONAL)", line: "A few lines over the stingers; none for the first test" },
  { a: sh(47.35), b: sh(50.1), id: "S14", title: "Emote wheel + emote sounds", line: "Silent today; the wheel ticks and each emote has a sound" },
  { a: sh(50.45), b: sh(53.2), id: "S22", title: "UI kit sounds", line: "Hover, click, confirm, back, error, panel open: one set" },
  { a: sh(53.55), b: sh(56.2), id: "S12", title: "Map ambience: Tidewater", line: "A low harbour bed between fights: wind, gulls, water" },
].map((c) => ({ ...c, cat: "SFX" }));
const RECAP = [
  ["S3", "Slide"], ["S11", "Jump pad"], ["S16", "Enemy-ink squelch"], ["S13", "Heartbeat"], ["S10", "Ready pings"],
  ["S4", "Double / Triple"], ["S5", "Flags: ours vs theirs"], ["S8", "30 s call-out"], ["S6", "Music x4"],
  ["S15", "Announcer (optional)"], ["S14", "Emotes"], ["S22", "UI kit"], ["S12", "Harbour ambience"],
];

// ---------- sound ----------
const BEDS = new Set(["sfx_match_lobby", "sfx_match_battle", "sfx_match_final", "sfx_match_results", "sfx_match_harbour"]);
const CUES = [], TAGS = [];
function gainFor(name, k) {
  if (BEDS.has(name)) return 0.35;                       // music / ambience beds stay at 0.35
  const w = WAVES[name]; return +clamp(0.21 * k / (w ? w.loud : 0.25), 0.08, 1.2).toFixed(3);
}
const cue = (t, name, tag, { k = 1, pan = 0, dur } = {}) => {
  CUES.push({ t: +t.toFixed(3), name, gain: gainFor(name, k), pan });
  if (tag) TAGS.push([t, tag, dur || Math.max(0.9, Math.min(2.2, (WAVES[name] ? WAVES[name].dur : 1) + 0.2)), name]);
};
cue(0.2, "ui_panel_open", null, { k: 0.6 });
cue(E.s3Slide, "slide", "slide", { pan: 0.15 });
cue(E.s11Jump, "jump", "jump pop (today)");
cue(E.s11Pad, "jump_pad", "jump pad");
E.s16Low.forEach((s, i) => cue(s, "sfx_match_step_low", i ? null : "step, pitched down", { pan: 0.12, dur: 0.7 }));
cue(E.s16Swim, "sfx_match_swim", "own-ink swim", { pan: -0.12 });
E.s16Enemy.forEach((s, i) => cue(s, "enemy_ink_step", i ? null : "enemy-ink squelch", { pan: 0.12, k: 0.95, dur: 0.75 }));
cue(E.s13Hurt, "hurt", "hurt", { k: 0.9, dur: 0.25 });
cue(E.s13Beat, "sfx_match_heartbeat", "heartbeat", { k: 1.15 });
cue(E.s10X, "ability_ready", "X ready chime", { pan: -0.15 });
cue(E.s10G, "sfx_match_grenade_ready", "G ready clink", { pan: 0.15 });
cue(E.s10No, "ability_denied", "refused buzz", { pan: 0.15 });
E.s4Kills.forEach((s, i) => cue(s, "kill_confirm", i ? null : "kill pop x3", { k: 0.85, dur: 0.75 }));
cue(E.s4Double, "sfx_match_double", "Double stinger");
cue(E.s4Triple, "sfx_match_triple", "Triple stinger");
cue(E.s5Alert, "sfx_match_alert", "alert (both teams)");
cue(E.s5Ours, "sfx_match_flag_ours", "good-news chime");
cue(E.s5Theirs, "flag_taken", "bad-news alarm");
cue(E.mfReady, "vo_ready", "\"Ready? Ink it up!\"");
E.mfBeeps.forEach((s) => cue(s, "countdown_beep", "beep", { dur: 0.42 }));
cue(E.mfGo, "go_horn", "GO horn");
cue(E.mf60, "time_stinger", "1:00 stinger");
cue(E.mf30, "sfx_match_30s", "0:30 call-out (new)");
E.mfTicks.forEach((s) => cue(s, "last10_tick", "last-10 tick", { dur: 0.25 }));
cue(E.mfWin, "win_jingle", "win jingle", { dur: 1.4 });
cue(E.mfLose, "lose_jingle", "lose jingle");
cue(E.lobby, "sfx_match_lobby", "lobby loop", { dur: 4.4 });
cue(E.battle, "sfx_match_battle", "battle loop", { dur: 4.3 });
cue(E.riser, "sfx_match_riser", "riser", { k: 0.6, dur: 1.4 });
cue(E.final, "sfx_match_final", "final-minute loop", { dur: 4.3 });
cue(E.results, "sfx_match_results", "results bed", { dur: 4.4 });
cue(E.vo30, "vo_30s", "voice: 30 s left");
cue(E.voDouble, "vo_double", "voice: Double splat");
cue(E.voVictory, "vo_victory", "voice: Victory");
cue(E.wheelOpen, "sfx_match_wheel_open", "wheel open", { dur: 0.35 });
E.wheelTicks.forEach((s) => cue(s, "sfx_match_wheel_tick", "slot tick", { k: 0.8, dur: 0.2 }));
cue(E.cheer, "sfx_match_emote_cheer", "Cheer emote");
cue(E.dance, "sfx_match_emote_dance", "Dance emote");
cue(E.uiOpen, "ui_panel_open", "panel open", { dur: 0.5 });
E.uiHover.forEach((s) => cue(s, "ui_hover", "hover", { dur: 0.3 }));
cue(E.uiClick, "ui_click", "click", { dur: 0.35 });
cue(E.uiConfirm, "ui_confirm", "confirm", { dur: 0.45 });
cue(E.uiError, "ui_error", "error", { dur: 0.5 });
cue(E.uiBack, "ui_back", "back", { dur: 0.5 });
cue(E.harbour, "sfx_match_harbour", "harbour ambience", { dur: 2.7 });
cue(E.recapPing, "ui_notify", null, { k: 0.6 });
TAGS.sort((a, b) => a[0] - b[0]);

// ---------- small helpers ----------
const sm = (t, a, b) => ease.inOutSine(u01(t, a, b));
const on = (t, a, b) => t >= a && t < b;
function measure(g, s, size, font = M.FONT, weight = "") { g.save(); g.font = `${weight} ${size}px ${font}`; const w = g.measureText(s).width; g.restore(); return w; }
function chip(g, label, x, y, color, { size = 22, h = 36, alpha = 1, ink = C.ink } = {}) {
  const w = Math.ceil(measure(g, label, size)) + 26;
  g.save(); g.globalAlpha *= alpha; M.rrect(g, x, y, w, h, 10); g.fillStyle = color; g.fill();
  M.text(g, label, x + w / 2, y + h / 2 + 1, { size, color: ink }); g.restore(); return w;
}
function speaker(g, x, y, s, color, { muted = false, waves = 0, alpha = 1 } = {}) {
  if (alpha <= 0) return;
  g.save(); g.globalAlpha *= alpha; g.translate(x, y); g.scale(s, s);
  g.fillStyle = color; g.beginPath(); g.moveTo(-18, -8); g.lineTo(-8, -8); g.lineTo(4, -18); g.lineTo(4, 18); g.lineTo(-8, 8); g.lineTo(-18, 8); g.closePath(); g.fill();
  g.strokeStyle = color; g.lineWidth = 4; g.lineCap = "round";
  if (muted) { g.beginPath(); g.moveTo(12, -9); g.lineTo(28, 9); g.moveTo(28, -9); g.lineTo(12, 9); g.stroke(); }
  for (let i = 0; i < waves; i++) { g.beginPath(); g.arc(4, 0, 12 + i * 9, -0.8, 0.8); g.stroke(); }
  g.restore();
}
function playing(t, plays, pad = 0.12) { for (const p of plays) { const d = WAVES[p.name] ? WAVES[p.name].dur : 0.5; if (t >= p.t - 0.05 && t <= p.t + d + pad) return true; } return false; }
function lastStart(t, times) { let k = -1; times.forEach((s, i) => { if (t >= s) k = i; }); return k; }

// drawEnv: one sound's envelope as bars across [x, x+w], lit up to the playhead
function drawEnv(g, t, name, t0, x, yMid, w, h, color, { step = 8, bw = 5, dim = 0.26 } = {}) {
  const wv = WAVES[name]; if (!wv) return; const n = Math.max(1, Math.floor(w / step)), L = wv.env.length;
  for (let i = 0; i < n; i++) {
    const i0 = Math.floor(i / n * L), i1 = Math.max(i0 + 1, Math.floor((i + 1) / n * L)); let v = 0;
    for (let k = i0; k < i1 && k < L; k++) v = Math.max(v, wv.env[k]);
    const bh = Math.max(4, v * h), played = t >= t0 + (i / n) * wv.dur;
    M.rrect(g, x + i * step, yMid - bh / 2, bw, bh, bw / 2); g.fillStyle = M.hexA(color, played ? 1 : dim); g.fill();
  }
}
// strip: a row's waveform box. s.plays = [{name, t}] (drawn on one shared time span) or s.silent (+ optional sweep)
function strip(g, t, x, y, w, h, s) {
  M.rrect(g, x, y, w, h, 12); g.fillStyle = "rgba(255,255,255,0.05)"; g.fill();
  if (s.silent) {
    g.save(); g.setLineDash([10, 10]); g.strokeStyle = M.hexA(GREY, 0.55); g.lineWidth = 3;
    g.beginPath(); g.moveTo(x + 16, y + h / 2); g.lineTo(x + w - 16, y + h / 2); g.stroke(); g.restore();
    const tw = measure(g, "silent", 22, M.BODY, 800);
    M.rrect(g, x + w / 2 - tw / 2 - 40, y + h / 2 - 17, tw + 62, 34, 17); g.fillStyle = "rgba(16,18,36,1)"; g.fill();
    speaker(g, x + w / 2 - tw / 2 - 14, y + h / 2, 0.55, GREY, { muted: true });
    M.text(g, "silent", x + w / 2 + 14, y + h / 2 + 1, { size: 22, color: GREY, font: M.BODY, weight: 800 });
    if (s.sweep && t >= s.sweep[0] && t <= s.sweep[1] + 0.15) {
      const px = x + 16 + u01(t, s.sweep[0], s.sweep[1]) * (w - 32);
      g.fillStyle = M.hexA(GREY, 0.9); g.fillRect(px - 1.5, y + 6, 3, h - 12);
    }
    return;
  }
  const start = s.plays[0].t; let end = start;
  for (const p of s.plays) end = Math.max(end, p.t + (WAVES[p.name] ? WAVES[p.name].dur : 0.3));
  const span = s.span || Math.max(end - start, 0.45) * 1.06, ww = w - 24, x0 = x + 12;
  for (const p of s.plays) {
    const d = WAVES[p.name] ? WAVES[p.name].dur : 0.3;
    drawEnv(g, t, p.name, p.t, x0 + (p.t - start) / span * ww, y + h / 2, Math.max(6, d / span * ww), h - 14, p.color || s.color);
  }
  if (t >= start && t <= start + span) { const px = x0 + (t - start) / span * ww; g.fillStyle = "#fff"; g.fillRect(px - 1.5, y + 4, 3, h - 8); }
}
// row: tag chip + one plain line + waveform strip (118 px tall)
function row(g, t, x, y, w, r) {
  const col = TAGC[r.tag] || GREY;
  if (r.plays && playing(t, r.plays)) { M.rrect(g, x - 10, y - 8, w + 20, 116, 14); g.fillStyle = "rgba(255,255,255,0.07)"; g.fill(); }
  const cw = chip(g, r.tag, x, y, col);
  M.text(g, r.text, x + cw + 14, y + 19, { size: 25, align: "left", color: r.tag === "TODAY" ? "#c9cede" : "#fff", font: M.BODY, weight: 800, maxW: w - cw - 14 });
  strip(g, t, x, y + 46, w, 56, { color: r.color || col, ...r });
}
// card: header (id chip + title + optional keycap), an icon area, then rows. Lit while its item plays.
function card(g, t, c) {
  const st = t < c.a ? 0 : t < c.b ? 1 : 2, alpha = st === 1 ? 1 : st === 0 ? 0.55 : 0.75;
  g.save(); g.globalAlpha *= alpha;
  M.panel(g, c.x, c.y, c.w, c.h, { r: 26, fill: "rgba(16,18,36,0.92)", line: st === 1 ? M.hexA(ORANGE, 0.95) : C.panelLine, lw: st === 1 ? 4 : 2, glow: st === 1 ? M.hexA(ORANGE, 0.4) : undefined });
  const cw = chip(g, c.id, c.x + 24, c.y + 24, ORANGE, { size: 24, h: 42 });
  M.text(g, c.title, c.x + 24 + cw + 16, c.y + 46, { size: 38, align: "left", maxW: c.w - cw - (c.key ? 150 : 70) });
  if (c.key) { let p = 0; for (const k of c.keyPress || []) p = Math.max(p, M.pulse(t, k - 0.06, 0.22)); M.keycap(g, c.key, c.x + c.w - 54, c.y + 42, { size: 50, pressed: p }); }
  let ry = c.y + 284;
  if (c.icon) {
    const ix = c.x + 20, iy = c.y + 86, iw = c.w - 40, ih = 178;
    M.rrect(g, ix, iy, iw, ih, 18); g.fillStyle = "rgba(255,255,255,0.045)"; g.fill();
    g.save(); M.rrect(g, ix, iy, iw, ih, 18); g.clip(); c.icon(g, t, ix, iy, iw, ih); g.restore();
    const ph = c.phase ? c.phase(t) : null; if (ph) chip(g, ph, ix + 14, iy + 14, TAGC[ph]);
  } else ry = c.y + 110;
  for (const r of c.rows) { row(g, t, c.x + 26, ry, c.w - 52, r); ry += 118; }
  g.restore();
}
// board: header + content, fades/slides in at A and out before B
function board(g, t, A, Bend, title, sub, draw, { tag } = {}) {
  if (t < A || t > Bend) return;
  const fin = ease.outCubic(u01(t, A, A + 0.35)), fout = Bend >= DUR ? 0 : u01(t, Bend - 0.28, Bend), al = fin * (1 - fout);
  if (al <= 0) return;
  g.save(); g.globalAlpha = al; g.translate(0, (1 - fin) * 26);
  M.text(g, title, 80, 132, { size: 54, align: "left", stroke: 8 });
  if (tag) chip(g, tag, 92 + measure(g, title, 54), 112, GOLD, { size: 24, h: 42 });
  M.text(g, sub, 82, 186, { size: 26, align: "left", color: "rgba(255,255,255,0.78)", font: M.BODY, weight: 800 });
  draw();
  g.restore();
}
function inkTxt(g, s, x, y, size, color, o = {}) { M.text(g, s, x, y, { size, color, stroke: Math.max(6, size * 0.16), ...o }); }

// ================= MOVEMENT =================
function iconSlide(g, t, ix, iy, iw, ih) {
  const gy = iy + ih - 34, s = 0.52;
  g.fillStyle = "rgba(255,255,255,0.14)"; g.fillRect(ix + 26, gy, iw - 52, 4);
  const xa = ix + 110, xm = ix + iw / 2 - 10, xb = ix + iw - 110;
  const u1 = ease.outCubic(u01(t, E.s3Sweep[0], E.s3Sweep[0] + 0.5)), u2 = ease.outCubic(u01(t, E.s3Slide, E.s3Slide + 0.5));
  const x = t < E.s3Slide ? lerp(xa, xm, u1) : lerp(xm, xb, u2);
  const sl1 = on(t, E.s3Sweep[0], E.s3Sweep[0] + 0.55), sl2 = on(t, E.s3Slide, E.s3Slide + 0.55), sl = sl1 || sl2;
  if (t >= E.s3Sweep[0]) { g.fillStyle = M.hexA(GREY, 0.35); g.fillRect(xa, gy - 5, Math.min(x, xm) - xa, 8); }
  if (t >= E.s3Slide) { g.fillStyle = M.hexA(C.ally, 0.9); M.rrect(g, xm, gy - 6, Math.max(0, x - xm), 10, 5); g.fill(); }
  if (sl) for (let i = 0; i < 3; i++) { g.strokeStyle = "rgba(255,255,255,0.5)"; g.lineWidth = 4; g.lineCap = "round"; g.beginPath(); g.moveTo(x - 60 - i * 14, gy - 26 - i * 22); g.lineTo(x - 110 - i * 20, gy - 26 - i * 22); g.stroke(); }
  M.squidkid(g, x, gy - 58 * s + (sl ? 14 : 0), s, C.ally, { lean: sl ? -0.42 : 0 });
  if (on(t, E.s3Sweep[0], E.s3Slide)) speaker(g, x + 70, iy + 52, 0.9, GREY, { muted: true });
  if (on(t, E.s3Slide, E.s3Slide + 0.7)) speaker(g, x + 66, iy + 52, 0.9, LIME, { waves: 2 });
}
function iconPad(g, t, ix, iy, iw, ih) {
  const gy = iy + ih - 34, cx = ix + iw / 2, s = 0.52;
  g.fillStyle = "rgba(255,255,255,0.14)"; g.fillRect(ix + 26, gy, iw - 52, 4);
  const sq = 1 - 0.35 * M.pulse(t, E.s11Pad - 0.03, 0.2);
  g.save(); g.beginPath(); g.ellipse(cx, gy, 96, 22 * sq, 0, 0, Math.PI * 2); g.fillStyle = "#3a3d52"; g.fill();
  g.beginPath(); g.ellipse(cx, gy - 3, 74, 14 * sq, 0, 0, Math.PI * 2); g.fillStyle = C.ally; g.fill(); g.restore();
  const ru = u01(t, E.s11Pad, E.s11Pad + 0.5);
  if (ru > 0 && ru < 1) { g.save(); g.globalAlpha *= 1 - ru; g.strokeStyle = LIME; g.lineWidth = 5; g.beginPath(); g.ellipse(cx, gy - 3, 74 + 90 * ru, 14 + 20 * ru, 0, 0, Math.PI * 2); g.stroke(); g.restore(); }
  let dy = 0;
  if (on(t, E.s11Jump, E.s11Jump + 0.42)) dy = -38 * Math.sin(Math.PI * (t - E.s11Jump) / 0.42);
  if (t >= E.s11Pad) dy = -(ih + 120) * ease.outCubic(u01(t, E.s11Pad, E.s11Pad + 0.5));
  if (t >= E.s11Pad && t < E.s11Pad + 0.7) {
    const a = 1 - u01(t, E.s11Pad + 0.2, E.s11Pad + 0.7);
    for (let i = -1; i <= 1; i++) { g.strokeStyle = M.hexA("#ffffff", 0.55 * a); g.lineWidth = 4; g.lineCap = "round"; g.beginPath(); g.moveTo(cx + i * 26, gy - 20); g.lineTo(cx + i * 26, Math.max(iy + 10, gy - 30 + dy * 0.8)); g.stroke(); }
  }
  M.squidkid(g, cx, gy - 58 * s - 14 + dy, s, C.ally);
  if (on(t, E.s11Jump, E.s11Jump + 0.6)) M.text(g, "hop", cx + 120, iy + 60, { size: 26, color: GREY });
  if (on(t, E.s11Pad + 0.15, E.s11Pad + 1.3)) M.text(g, "LAUNCH!", cx + 140, iy + 60, { size: 30, color: LIME, stroke: 6 });
}
function squid(g, x, y, s, color, a = 1) {
  g.save(); g.globalAlpha *= a; g.translate(x, y); g.scale(s, s);
  g.beginPath(); g.moveTo(34, 0); g.quadraticCurveTo(10, -22, -26, -12); g.lineTo(-40, -18); g.lineTo(-34, 0); g.lineTo(-40, 18); g.lineTo(-26, 12); g.quadraticCurveTo(10, 22, 34, 0); g.closePath();
  g.fillStyle = color; g.fill(); M.dot(g, 16, -5, 5, "#fff"); M.dot(g, 18, -5, 2.5, C.ink); g.restore();
}
function iconInk(g, t, ix, iy, iw, ih) {
  const gy = iy + ih - 44, ox = ix + iw * 0.27, ex = ix + iw * 0.73;
  M.blobPath(g, ox, gy, 118, { seed: 7, squash: 0.24, lumps: 8, spike: 0.22 }); g.fillStyle = C.ally; g.fill();
  M.blobPath(g, ex, gy, 118, { seed: 9, squash: 0.24, lumps: 8, spike: 0.22 }); g.fillStyle = C.enemy; g.fill();
  M.text(g, "your ink", ox, gy - 46, { size: 24, color: C.ally, stroke: 5 });
  M.text(g, "enemy ink", ex - 50, gy - 46, { size: 24, color: BLUE_TXT, stroke: 5 });
  const swim = on(t, E.s16Swim - 0.1, E.s16Swim + 0.95);
  if (swim) {
    const u = sm(t, E.s16Swim - 0.05, E.s16Swim + 0.9);
    squid(g, lerp(ox - 80, ox + 80, u), gy - 6 + Math.sin(t * 14) * 3, 1.15, C.allyDeep);
    for (let i = 0; i < 5; i++) { const ph = (t * 1.6 + i * 0.21) % 1; M.dot(g, lerp(ox - 80, ox + 80, u) - 40 - i * 14, gy - 14 - ph * 40, 4 + i % 2 * 2, "rgba(255,255,255,0.6)", 1 - ph); }
  }
  // the kid stands in the enemy ink (sinks a little and slows on the planned squelch)
  const steps = [...E.s16Low, ...E.s16Enemy];
  let bob = 0; for (const s of steps) bob += M.pulse(t, s, 0.22);
  const sink = on(t, E.s16Enemy[0] - 0.05, E.s16Enemy[1] + 0.6) ? 8 : 0;
  const kx = ex + 50;
  M.squidkid(g, kx, gy - 58 * 0.5 - 10 - bob * 10 + sink, 0.5, C.ally, { alpha: swim ? 0.35 : 1 });
  for (const s of steps) {
    const d = t - s; if (d < 0 || d > 0.45) continue; const a = 1 - d / 0.45;
    for (let i = 0; i < 5; i++) { const ang = -Math.PI * (0.15 + i * 0.17); M.dot(g, kx + Math.cos(ang) * (20 + 90 * d), gy - 6 + Math.sin(ang) * (16 + 70 * d) + 160 * d * d, 5, C.enemy, a); }
  }
  if (on(t, E.s16Enemy[0], E.s16Enemy[1] + 0.7)) M.text(g, "sticky!", ex - 50, iy + 40, { size: 26, color: BLUE_TXT, stroke: 6 });
}

function drawMovement(g, t) {
  const Y = 210, Hc = 650, Wc = 560;
  card(g, t, { x: 80, y: Y, w: Wc, h: Hc, a: B.s3[0], b: B.s3[1], id: "S3", title: "Slide", key: "C", keyPress: [E.s3Sweep[0], E.s3Slide],
    icon: iconSlide, phase: (t) => (on(t, E.s3Sweep[0], E.s3Slide) ? "TODAY" : on(t, E.s3Slide, B.s3[1]) ? "PLANNED" : null),
    rows: [
      { tag: "TODAY", text: "Silent today", silent: true, sweep: E.s3Sweep },
      { tag: "PLANNED", text: "Quick friction swish", plays: [{ name: "slide", t: E.s3Slide }], span: 0.9 },
    ] });
  card(g, t, { x: 680, y: Y, w: Wc, h: Hc, a: B.s11[0], b: B.s11[1], id: "S11", title: "Jump pad", icon: iconPad,
    phase: (t) => (on(t, E.s11Jump - 0.2, E.s11Pad - 0.1) ? "TODAY" : on(t, E.s11Pad - 0.1, B.s11[1]) ? "PLANNED" : null),
    rows: [
      { tag: "TODAY", text: "Plays the small jump pop", plays: [{ name: "jump", t: E.s11Jump }], span: 0.9 },
      { tag: "PLANNED", text: "Spring boing + rush of air", plays: [{ name: "jump_pad", t: E.s11Pad }], span: 0.9 },
    ] });
  card(g, t, { x: 1280, y: Y, w: Wc, h: Hc, a: B.s16[0], b: B.s16[1], id: "S16", title: "Ink underfoot", icon: iconInk,
    phase: (t) => (on(t, E.s16Low[0] - 0.2, E.s16Swim - 0.1) ? "TODAY" : on(t, E.s16Swim - 0.1, B.s16[1]) ? "PLANNED" : null),
    rows: [
      { tag: "TODAY", text: "Enemy ink = own step, lower", plays: E.s16Low.map((s) => ({ name: "sfx_match_step_low", t: s })), span: 0.9 },
      { tag: "PLANNED", text: "Your ink: soft wet swim", plays: [{ name: "sfx_match_swim", t: E.s16Swim }], span: 0.95 },
      { tag: "PLANNED", text: "Enemy ink: sticky squelch", plays: E.s16Enemy.map((s) => ({ name: "enemy_ink_step", t: s })), span: 0.95 },
    ] });
}

// ================= FEEDBACK =================
function heartPath(g, x, y, s) {
  g.beginPath(); g.moveTo(x, y + 0.9 * s);
  g.bezierCurveTo(x - 1.5 * s, y - 0.1 * s, x - 0.8 * s, y - 1.15 * s, x, y - 0.45 * s);
  g.bezierCurveTo(x + 0.8 * s, y - 1.15 * s, x + 1.5 * s, y - 0.1 * s, x, y + 0.9 * s); g.closePath();
}
function iconHeart(g, t, ix, iy, iw, ih) {
  const low = t >= E.s13Hurt, beats = BEAT_OFFS.map((o) => E.s13Beat + o);
  let k = 0; for (const b of beats) k = Math.max(k, M.pulse(t, b, 0.16));
  if (low) { // red edge pulse inside the box
    const a = 0.35 + 0.55 * k; g.save(); g.shadowColor = M.hexA(RED, a); g.shadowBlur = 40; g.strokeStyle = M.hexA(RED, a); g.lineWidth = 10; M.rrect(g, ix - 4, iy - 4, iw + 8, ih + 8, 20); g.stroke(); g.restore();
  }
  const hx = ix + 130, hy = iy + ih / 2 + 6, hs = 46 * (1 + 0.28 * k);
  heartPath(g, hx, hy, hs); g.fillStyle = low ? RED : "rgba(255,255,255,0.35)"; g.fill();
  const bx = ix + 230, bw = iw - 300, by = iy + ih / 2 - 26, bh = 52;
  M.rrect(g, bx, by, bw, bh, 12); g.fillStyle = "rgba(0,0,0,0.45)"; g.fill();
  const r = low ? 0.25 : 1; M.rrect(g, bx + 4, by + 4, (bw - 8) * r, bh - 8, 9); g.fillStyle = low ? RED : LIME; g.fill();
  const fl = M.pulse(t, E.s13Hurt, 0.25); if (fl > 0) { M.rrect(g, bx, by, bw, bh, 12); g.fillStyle = `rgba(255,255,255,${0.6 * fl})`; g.fill(); }
  M.text(g, low ? "50/200" : "200/200", bx + 20, by + bh / 2 + 1, { size: 30, align: "left", stroke: 6 });
  if (low) M.text(g, "under 30 % HP", bx + bw - 14, by - 22, { size: 24, align: "right", color: "#ffb3b3", font: M.BODY, weight: 800 });
}
function slotBox(g, t, x, y, sz, { key, name, glyph, cd, ready, readyAt, shake = 0, press = 0, refusedA = 0 }) {
  g.save(); g.translate(x + Math.sin(t * 70) * 10 * shake, y);
  M.rrect(g, -sz / 2, -sz / 2, sz, sz, 20); g.fillStyle = "#1e2242"; g.fill();
  g.lineWidth = 5; g.strokeStyle = refusedA > 0 ? M.hexA(RED, 0.4 + 0.6 * refusedA) : ready ? LIME : "rgba(255,255,255,0.25)"; g.stroke();
  glyph(g, 0, 0);
  if (cd > 0) { g.save(); M.rrect(g, -sz / 2, -sz / 2, sz, sz, 20); g.clip(); g.beginPath(); g.moveTo(0, 0); g.arc(0, 0, sz, -Math.PI / 2, -Math.PI / 2 + cd * Math.PI * 2); g.closePath(); g.fillStyle = "rgba(6,8,20,0.72)"; g.fill(); g.restore(); }
  // ready ping: a lime flash + ring that grows from the middle out to the slot's edge, clipped inside the slot and drawn
  // under the key cap, so the cap and the name below stay clear
  const ru = u01(t, readyAt, readyAt + 0.55);
  if (ru > 0 && ru < 1) {
    g.save(); M.rrect(g, -sz / 2 + 3, -sz / 2 + 3, sz - 6, sz - 6, 18); g.clip();
    g.fillStyle = M.hexA(LIME, 0.22 * (1 - ru)); g.fillRect(-sz / 2, -sz / 2, sz, sz);
    M.ring(g, 0, 0, 12 + (sz / 2 - 18) * ease.outCubic(ru), { lw: 6, color: LIME, alpha: 1 - ru });
    g.restore();
  }
  M.keycap(g, key, sz / 2 - 6, -sz / 2 + 6, { size: 42, pressed: press });
  g.restore();
  M.text(g, name, x, y + sz / 2 + 24, { size: 24, color: "#fff", stroke: 5 });
}
const glyphSplash = (g, x, y) => { M.inkSplat(g, x, y + 8, 30, "#ffffff", { seed: 12, drops: 0, gloss: false, squash: 0.6 }); for (let i = -1; i <= 1; i++) { g.beginPath(); g.ellipse(x + i * 18, y - 22 - (i ? 0 : 10), 7, 16, i * 0.4, 0, Math.PI * 2); g.fillStyle = "#fff"; g.fill(); } };
const glyphGrenade = (g, x, y) => { M.dot(g, x, y + 8, 30, "#ffffff"); M.rrect(g, x - 12, y - 34, 24, 16, 4); g.fillStyle = "#fff"; g.fill(); g.strokeStyle = "#fff"; g.lineWidth = 5; g.beginPath(); g.arc(x + 18, y - 26, 10, Math.PI, Math.PI * 1.9); g.stroke(); M.dot(g, x - 8, y, 7, "#1e2242"); };
function iconSlots(g, t, ix, iy, iw, ih) {
  const cy = iy + ih / 2 - 12, sz = 112, xA = ix + iw * 0.3, xB = ix + iw * 0.7;
  const cdX = 1 - u01(t, B.s10[0] - 0.8, E.s10X), cdG = t < E.s10Use ? 1 - u01(t, B.s10[0] - 0.8, E.s10G) : 1 - u01(t, E.s10Use, E.s10Use + 10);
  const refused = on(t, E.s10No, E.s10No + 0.7) ? 1 - u01(t, E.s10No + 0.3, E.s10No + 0.7) : 0;
  slotBox(g, t, xA, cy, sz, { key: "X", name: "Tidal Slam", glyph: glyphSplash, cd: cdX, ready: cdX <= 0, readyAt: E.s10X, press: 0 });
  slotBox(g, t, xB, cy, sz, { key: "G", name: "Ink Grenade", glyph: glyphGrenade, cd: cdG, ready: cdG <= 0, readyAt: E.s10G,
    shake: on(t, E.s10No, E.s10No + 0.25) ? 1 - u01(t, E.s10No, E.s10No + 0.25) : 0,
    press: Math.max(M.pulse(t, E.s10Use - 0.05, 0.2), M.pulse(t, E.s10No - 0.05, 0.2)), refusedA: refused });
  // READY sits beside its slot (left, away from the key cap in the top-right corner), level with the slot's middle
  const ready = (x, t0) => { if (on(t, t0, E.s10Use)) M.text(g, "READY", x - sz / 2 - 16, cy + 2, { size: 28, align: "right", color: LIME, stroke: 6, alpha: u01(t, t0, t0 + 0.12) }); };
  ready(xA, E.s10X); ready(xB, E.s10G);
  if (refused > 0) M.text(g, "NOT READY", xB + 150, cy, { size: 26, color: RED, stroke: 6, alpha: refused });
}
function drawFeedback(g, t) {
  const Y = 210, Hc = 650, Wc = 860;
  card(g, t, { x: 80, y: Y, w: Wc, h: Hc, a: B.s13[0], b: B.s13[1], id: "S13", title: "Low-health heartbeat", icon: iconHeart,
    phase: (t) => (on(t, E.s13Sweep[0], E.s13Hurt) ? "TODAY" : on(t, E.s13Hurt, B.s13[1]) ? "PLANNED" : null),
    rows: [
      { tag: "TODAY", text: "Nothing tells you by ear", silent: true, sweep: E.s13Sweep },
      { tag: "PLANNED", text: "Under 30 % HP: lub-dub heartbeat", plays: [{ name: "sfx_match_heartbeat", t: E.s13Beat }], span: 1.4 },
    ] });
  card(g, t, { x: 980, y: Y, w: Wc, h: Hc, a: B.s10[0], b: B.s10[1], id: "S10", title: "Ready pings + refusal", icon: iconSlots,
    rows: [
      { tag: "PLANNED", text: "X ready: sparkle chime", plays: [{ name: "ability_ready", t: E.s10X }], span: 0.9 },
      { tag: "PLANNED", text: "G ready: little clink + bloop", plays: [{ name: "sfx_match_grenade_ready", t: E.s10G }], span: 0.9 },
      { tag: "TODAY", text: "Refused: short buzz (exists, keep)", plays: [{ name: "ability_denied", t: E.s10No }], span: 0.9 },
    ] });
}

// ================= KILLS + FLAGS =================
function iconBanner(g, t, ix, iy, iw, ih) {
  const cx = ix + iw / 2, cy = iy + ih / 2 + 6;
  if (t < E.s4Double) {
    E.s4Kills.forEach((s, i) => { if (t >= s) { const L = K.land(t - s, K.Presets.Splat, 1); M.inkSplat(g, cx - 140 + i * 140, iy + 62, 42, C.ally, { seed: 30 + i, grow: L.s, drops: 0 }); M.text(g, "splat", cx - 140 + i * 140, iy + 63, { size: 22, color: C.ink, alpha: clamp(L.s, 0, 1) }); } });
    if (t >= E.s4Kills[2] + 0.12) {
      M.text(g, "TRIPLE SPLAT!", cx, iy + 136, { size: 44, color: "#b9bccb", stroke: 8 });
      speaker(g, cx + 205, iy + 134, 0.8, GREY, { muted: true });
    }
    return;
  }
  const dbl = t < E.s4Triple, t0 = dbl ? E.s4Double : E.s4Triple, L = K.land(t - t0, K.Presets.Stamp, 1);
  g.save(); g.translate(cx, cy); g.scale(L.s, L.s); g.rotate(L.r * Math.PI / 180);
  if (!dbl) M.glow(g, 0, 0, 200, GOLD, 0.22);
  inkTxt(g, dbl ? "DOUBLE SPLAT!" : "TRIPLE SPLAT!", 0, 0, dbl ? 56 : 68, dbl ? C.ally : GOLD);
  g.restore();
}
function flagShape(g, x, gy, color, { lift = 0, t = 0, glow = null, glowA = 0, flash = 0 } = {}) {
  const top = gy - 98 - lift;
  if (glow && glowA > 0) M.glow(g, x + 44, top + 30, 110, glow, 0.55 * glowA);
  g.fillStyle = "#d9dbe6"; g.fillRect(x - 3, top, 6, 98);
  g.beginPath(); g.moveTo(x + 3, top + 2);
  for (let i = 0; i <= 10; i++) { const u = i / 10; g.lineTo(x + 3 + u * 92, top + 2 + Math.sin(t * 6 + u * 5) * 6 * u); }
  for (let i = 10; i >= 0; i--) { const u = i / 10; g.lineTo(x + 3 + u * 92, top + 52 + Math.sin(t * 6 + u * 5) * 6 * u); }
  g.closePath(); g.fillStyle = color; g.fill();
  if (flash > 0) { g.lineWidth = 5; g.strokeStyle = `rgba(255,255,255,${flash})`; g.stroke(); }
}
function iconFlags(g, t, ix, iy, iw, ih) {
  const gy = iy + ih - 44, xT = ix + iw * 0.2, xO = ix + iw * 0.45;
  const flash = on(t, E.s5Alert, E.s5Alert + 0.7) ? Math.abs(Math.sin((t - E.s5Alert) * 14)) : 0;
  const liftT = 22 * ease.outCubic(u01(t, E.s5Ours, E.s5Ours + 0.3)), liftO = 22 * ease.outCubic(u01(t, E.s5Theirs, E.s5Theirs + 0.3));
  flagShape(g, xT, gy, C.enemy, { t, lift: liftT, flash, glow: LIME, glowA: on(t, E.s5Ours, E.s5Theirs) ? 1 : 0 });
  flagShape(g, xO, gy, C.ally, { t, lift: liftO, flash, glow: RED, glowA: t >= E.s5Theirs ? 1 : 0 });
  M.text(g, "their flag", xT + 46, gy + 22, { size: 22, color: BLUE_TXT, stroke: 5 });
  M.text(g, "our flag", xO + 46, gy + 22, { size: 22, color: C.ally, stroke: 5 });
  const tx = ix + iw * 0.66, ty = iy + ih / 2;
  if (on(t, E.s5Alert, E.s5Ours)) M.text(g, "same alert for both", tx, ty, { size: 28, align: "left", color: GREY, stroke: 6 });
  if (on(t, E.s5Ours, E.s5Theirs)) M.text(g, "good news: we have it!", tx, ty, { size: 28, align: "left", color: LIME, stroke: 6, maxW: iw * 0.33 - 10 });
  if (t >= E.s5Theirs) M.text(g, "bad news: they took ours!", tx, ty, { size: 28, align: "left", color: "#ff7a7a", stroke: 6, maxW: iw * 0.33 - 10 });
}
function drawKills(g, t) {
  const Y = 210, Hc = 650, Wc = 860;
  card(g, t, { x: 80, y: Y, w: Wc, h: Hc, a: B.s4[0], b: B.s4[1], id: "S4", title: "Double / Triple stingers", icon: iconBanner,
    phase: (t) => (on(t, E.s4Kills[0] - 0.2, E.s4Double) ? "TODAY" : on(t, E.s4Double, B.s4[1]) ? "PLANNED" : null),
    rows: [
      { tag: "TODAY", text: "Banners silent: a triple = 3 single pops", plays: E.s4Kills.map((s) => ({ name: "kill_confirm", t: s })), span: 1.2 },
      { tag: "PLANNED", text: "Double: bright two-chord stab", plays: [{ name: "sfx_match_double", t: E.s4Double }], span: 1.25 },
      { tag: "PLANNED", text: "Triple: three chords climbing + cymbal", plays: [{ name: "sfx_match_triple", t: E.s4Triple }], span: 1.25 },
    ] });
  card(g, t, { x: 980, y: Y, w: Wc, h: Hc, a: B.s5[0], b: B.s5[1], id: "S5", title: "Flags: ours vs theirs", icon: iconFlags,
    phase: (t) => (on(t, E.s5Alert - 0.2, E.s5Ours) ? "TODAY" : on(t, E.s5Ours, B.s5[1]) ? "PLANNED" : null),
    rows: [
      { tag: "TODAY", text: "One 'Alert' + cymbal for both teams", plays: [{ name: "sfx_match_alert", t: E.s5Alert }], span: 0.9 },
      { tag: "PLANNED", text: "We take theirs: bright rising chime", plays: [{ name: "sfx_match_flag_ours", t: E.s5Ours }], span: 0.9 },
      { tag: "PLANNED", text: "They take ours: two-tone alarm", plays: [{ name: "flag_taken", t: E.s5Theirs }], span: 0.9 },
    ] });
}

// ================= MATCH FLOW =================
const MF_EV = [
  { t: E.mfReady, label: "READY?", name: "vo_ready" },
  ...E.mfBeeps.map((s, i) => ({ t: s, label: String(3 - i), name: "countdown_beep" })),
  { t: E.mfGo, label: "GO!", name: "go_horn" },
  { t: E.mf60, label: "1:00", name: "time_stinger" },
  { t: E.mf30, label: "0:30", name: "sfx_match_30s", planned: true },
  ...E.mfTicks.map((s, i) => ({ t: s, label: String(10 - i), name: "last10_tick", small: true })),
  { t: E.mfWin, label: "WIN", name: "win_jingle" },
  { t: E.mfLose, label: "LOSE", name: "lose_jingle" },
];
function clockState(t) {
  const b = lastStart(t, E.mfBeeps), k = lastStart(t, E.mfTicks);
  if (t < E.mfBeeps[0]) return ["READY?", "#ffffff", E.mfReady];
  if (t < E.mfGo) return [String(3 - b), "#ffffff", E.mfBeeps[b]];
  if (t < E.mf60) return ["GO!", ORANGE, E.mfGo];
  if (t < E.mf30) return ["1:00", "#ffffff", E.mf60];
  if (t < E.mfTicks[0]) return ["0:30", LIME, E.mf30];
  if (t < E.mfWin) return ["0:" + String(10 - k).padStart(2, "0"), "#ff7a7a", E.mfTicks[k]];
  if (t < E.mfLose) return ["VICTORY", ORANGE, E.mfWin];
  return ["DEFEAT", BLUE_TXT, E.mfLose];
}
function drawFlow(g, t) {
  const X = 80, Y = 210, Wc = 1760, Hc = 650;
  M.panel(g, X, Y, Wc, Hc, { r: 26, fill: "rgba(16,18,36,0.92)", line: M.hexA(ORANGE, 0.95), lw: 4, glow: M.hexA(ORANGE, 0.35) });
  const cw = chip(g, "S8", X + 24, Y + 24, ORANGE, { size: 24, h: 42 });
  M.text(g, "Match flow, start to result", X + 40 + cw, Y + 46, { size: 38, align: "left" });
  // clock
  const [cs, ccol, c0] = clockState(t), pk = K.punch(t - c0, 1.14, 1);
  M.panel(g, 960 - 200, Y + 82, 400, 104, { r: 22, fill: "rgba(0,0,0,0.5)", line: M.hexA(ccol, 0.6), lw: 3 });
  g.save(); g.translate(960, Y + 136); g.scale(pk, pk); M.text(g, cs, 0, 0, { size: 66, color: ccol, stroke: 8 }); g.restore();
  if (t >= E.mfWin) M.text(g, t < E.mfLose ? "if you win" : "if you lose", 960 + 220, Y + 136, { size: 24, align: "left", color: GREY, font: M.BODY, weight: 800 });
  // timeline
  const T0 = 21.15, T1 = 30.9, x0 = 170, x1 = 1750, xs = (s) => x0 + (s - T0) / (T1 - T0) * (x1 - x0), pps = (x1 - x0) / (T1 - T0);
  const ay = Y + 300;
  g.fillStyle = "rgba(255,255,255,0.18)"; g.fillRect(x0, ay - 2, x1 - x0, 4);
  for (const ev of MF_EV) {
    const x = xs(ev.t), col = ev.planned ? LIME : ORANGE, done = t >= ev.t;
    if (ev.planned) M.ring(g, x, ay, 24, { lw: 4, color: LIME, alpha: 0.9 });
    M.dot(g, x, ay, ev.small ? 9 : 13, done ? col : "rgba(255,255,255,0.25)");
    M.text(g, ev.label, x, ay - 36, { size: ev.small ? 22 : 28, color: done ? "#fff" : "rgba(255,255,255,0.55)", stroke: 5 });
    const d = WAVES[ev.name].dur; drawEnv(g, t, ev.name, ev.t, x, ay + 70, Math.max(6, d * pps), 64, col, { step: 6, bw: 4 });
  }
  if (t >= T0 && t <= T1) { const px = xs(t); g.fillStyle = "#fff"; g.fillRect(px - 1.5, ay - 60, 3, 172); }
  // group labels
  const grp = [[E.mfReady, E.mfGo + 0.7, "start"], [E.mf60, E.mf60 + 0.9, "1 min left"], [E.mf30, E.mf30 + 0.94, "30 s left"], [E.mfTicks[0], E.mfTicks[2] + 0.1, "last 10 s"], [E.mfWin, E.mfLose + 1.5, "result"]];
  for (const [a, b, s] of grp) { const xa = xs(a), xb = xs(b); g.fillStyle = "rgba(255,255,255,0.22)"; g.fillRect(xa, ay + 120, xb - xa, 3); M.text(g, s, (xa + xb) / 2, ay + 146, { size: 23, color: s === "30 s left" ? LIME : "#c9cede", font: M.BODY, weight: 800 });
    if (s === "30 s left") chip(g, "PLANNED", (xa + xb) / 2 - 58, ay + 166, LIME, { h: 32 }); }
  // today vs planned
  let w1 = chip(g, "TODAY", X + 40, Y + 530, GREY);
  M.text(g, "0:30 left plays nothing; the other call-outs exist", X + 54 + w1, Y + 549, { size: 26, align: "left", color: "#c9cede", font: M.BODY, weight: 800 });
  w1 = chip(g, "PLANNED", X + 40, Y + 582, LIME);
  M.text(g, "0:30 gets its own call-out: quicker and higher than the 1:00 one", X + 54 + w1, Y + 601, { size: 26, align: "left", font: M.BODY, weight: 800 });
}

// ================= MUSIC =================
const LANES = [
  { name: "Lobby", today: "the battle track, slowed", planned: "its own calm loop", plays: [{ name: "sfx_match_lobby", t: E.lobby }] },
  { name: "Battle", today: "one placeholder loop", planned: "a library battle track", plays: [{ name: "sfx_match_battle", t: E.battle }] },
  { name: "Final minute", today: "cuts in mid-phrase", planned: "on the bar, after a riser", plays: [{ name: "sfx_match_riser", t: E.riser, color: GOLD }, { name: "sfx_match_final", t: E.final }] },
  { name: "Results", today: "the end show is silent", planned: "a warm results bed", plays: [{ name: "sfx_match_results", t: E.results }] },
];
function drawMusic(g, t) {
  const X = 80, Y = 210, Wc = 1760, Hc = 650;
  M.panel(g, X, Y, Wc, Hc, { r: 26, fill: "rgba(16,18,36,0.92)", line: C.panelLine, lw: 2 });
  const T0 = MUS0, T1 = MUS1, x0 = 640, x1 = 1800, xs = (s) => x0 + (s - T0) / (T1 - T0) * (x1 - x0), pps = (x1 - x0) / (T1 - T0);
  LANES.forEach((ln, i) => {
    const ly = Y + 22 + i * 154, lh = 140, act = playing(t, ln.plays, 0.05);
    M.rrect(g, X + 20, ly, Wc - 40, lh, 18); g.fillStyle = act ? "rgba(255,255,255,0.08)" : "rgba(255,255,255,0.035)"; g.fill();
    if (act) { g.lineWidth = 4; g.strokeStyle = M.hexA(ORANGE, 0.95); g.stroke(); }
    const cw = chip(g, "S6", X + 44, ly + 16, ORANGE, { size: 22, h: 36 });
    M.text(g, ln.name, X + 58 + cw, ly + 35, { size: 32, align: "left" });
    let w1 = chip(g, "TODAY", X + 44, ly + 62, GREY, { size: 22, h: 32 });
    M.text(g, ln.today, X + 56 + w1, ly + 79, { size: 23, align: "left", color: "#c9cede", font: M.BODY, weight: 800, maxW: x0 - X - 80 - w1 });
    w1 = chip(g, "PLANNED", X + 44, ly + 100, LIME, { size: 22, h: 32 });
    M.text(g, ln.planned, X + 56 + w1, ly + 117, { size: 23, align: "left", font: M.BODY, weight: 800, maxW: x0 - X - 80 - w1 });
    // bar lines (2 s bars at 120 bpm) on the battle + final lanes
    if (i === 1 || i === 2) for (let k = 0; E.battle + k * 2 <= E.final + 4.01; k++) { const b = E.battle + k * 2, bx = xs(b), fb = Math.abs(b - E.final) < 0.01; g.fillStyle = fb ? M.hexA(LIME, 0.9) : "rgba(255,255,255,0.16)"; g.fillRect(bx - (fb ? 2 : 1), ly + 8, fb ? 4 : 2, lh - 16); }
    for (const p of ln.plays) { const d = WAVES[p.name].dur; drawEnv(g, t, p.name, p.t, xs(p.t), ly + lh / 2 + 10, d * pps, lh - 44, p.color || LIME, { step: 6, bw: 4 }); }
    if (i === 2) {
      // today's mid-phrase cut vs the planned switch on the bar
      const xm = xs(E.final - 0.85); g.save(); g.setLineDash([8, 8]); g.strokeStyle = M.hexA(RED, 0.9); g.lineWidth = 3; g.beginPath(); g.moveTo(xm, ly + 8); g.lineTo(xm, ly + lh - 8); g.stroke(); g.restore();
      const xr = xs(E.riser);
      M.text(g, "today: cuts in mid-phrase", xr - 18, ly + 30, { size: 22, align: "right", color: "#ff9b9b", font: M.BODY, weight: 800 });
      g.save(); g.setLineDash([6, 6]); g.strokeStyle = M.hexA(RED, 0.9); g.lineWidth = 3; g.beginPath(); g.moveTo(xr - 10, ly + 30); g.lineTo(xm, ly + 30); g.stroke(); g.restore();
      M.text(g, "riser", xr - 12, ly + lh - 24, { size: 22, align: "right", color: GOLD, font: M.BODY, weight: 800 });
      M.text(g, "on the bar", xs(E.final) + 10, ly + 24, { size: 22, align: "left", color: LIME, font: M.BODY, weight: 800 });
    }
  });
  if (t >= T0 && t <= T1) { const px = xs(t); g.fillStyle = "#fff"; g.fillRect(px - 1.5, Y + 16, 3, Hc - 32); }
}

// ================= ANNOUNCER (optional) =================
const ANN = [
  { line: "Thirty seconds left!", name: "vo_30s", t: E.vo30, when: "after the 0:30 call-out" },
  { line: "Double splat!", name: "vo_double", t: E.voDouble, when: "on top of the Double stinger" },
  { line: "Victory!", name: "vo_victory", t: E.voVictory, when: "on the results screen" },
];
function drawAnnouncer(g, t) {
  ANN.forEach((a, i) => {
    const x = 80 + i * 600, y = 236, w = 560, h = 600, d = WAVES[a.name].dur, act = on(t, a.t - 0.1, a.t + d + 0.15), done = t >= a.t + d;
    g.save(); g.globalAlpha *= act ? 1 : done ? 0.75 : 0.55;
    M.panel(g, x, y, w, h, { r: 26, fill: "rgba(16,18,36,0.92)", line: act ? M.hexA(GOLD, 0.95) : C.panelLine, lw: act ? 4 : 2, glow: act ? M.hexA(GOLD, 0.35) : undefined });
    chip(g, "OPTIONAL", x + 24, y + 24, GOLD); chip(g, "S15", x + w - 92, y + 24, ORANGE);
    // speech bubble
    const bx = x + 36, by = y + 92, bw = w - 72, bh = 220, sc = act ? K.punch(t - a.t, 1.06, 1) : 1;
    g.save(); g.translate(bx + bw / 2, by + bh / 2); g.scale(sc, sc); g.translate(-(bx + bw / 2), -(by + bh / 2));
    M.rrect(g, bx, by, bw, bh, 30); g.fillStyle = "#ffffff"; g.fill();
    g.beginPath(); g.moveTo(bx + 70, by + bh - 2); g.lineTo(bx + 60, by + bh + 40); g.lineTo(bx + 130, by + bh - 2); g.closePath(); g.fill();
    const lines = a.line.length > 14 ? a.line.split(" ").reduce((acc, wd) => { const l = acc[acc.length - 1]; if ((l + " " + wd).trim().length <= 14 || !l) acc[acc.length - 1] = (l + " " + wd).trim(); else acc.push(wd); return acc; }, [""]) : [a.line];
    lines.forEach((ln, k) => M.text(g, ln, bx + bw / 2, by + bh / 2 + (k - (lines.length - 1) / 2) * 62, { size: 54, color: C.ink, maxW: bw - 40 }));
    g.restore();
    strip(g, t, x + 28, y + 380, w - 56, 84, { plays: [{ name: a.name, t: a.t }], color: GOLD, span: 1.3 });
    speaker(g, x + 52, y + 520, 0.8, act ? GOLD : GREY, { waves: act ? 2 : 0 });
    M.text(g, a.when, x + 86, y + 521, { size: 24, align: "left", color: "#c9cede", font: M.BODY, weight: 800, maxW: w - 110 });
    g.restore();
  });
}

// ================= EMOTES =================
const SLOTS = ["Cheer", "Dance", "Wave", "GG", "Laugh", "Point"];
function drawEmotes(g, t) {
  const cx = 470, cy = 566, R = 250, r0 = 92, open = K.land(t - E.wheelOpen, K.Presets.Panel, 1);
  const sel = t < E.wheelTicks[0] ? -1 : t < E.wheelTicks[1] ? 2 : t < E.wheelTicks[2] ? 0 : 1;
  const pick = t >= E.dance ? E.dance : t >= E.cheer ? E.cheer : -9;
  if (t >= E.wheelOpen - 0.02) {
    g.save(); g.globalAlpha *= open.a; g.translate(cx, cy); g.scale(open.s, open.s);
    for (let i = 0; i < 6; i++) {
      const a0 = -Math.PI / 2 - Math.PI / 6 + i * Math.PI / 3 + 0.03, a1 = a0 + Math.PI / 3 - 0.06;
      g.beginPath(); g.arc(0, 0, R, a0, a1); g.arc(0, 0, r0, a1, a0, true); g.closePath();
      const isSel = i === sel, flash = isSel ? M.pulse(t, pick, 0.3) : 0;
      g.fillStyle = isSel ? M.hexA(ORANGE, 0.85 + 0.15 * flash) : "rgba(16,18,36,0.9)"; g.fill();
      g.lineWidth = 3; g.strokeStyle = isSel ? "#fff" : "rgba(255,255,255,0.2)"; g.stroke();
      const am = (a0 + a1) / 2, lr = (R + r0) / 2;
      M.text(g, SLOTS[i], Math.cos(am) * lr, Math.sin(am) * lr, { size: 30, color: isSel ? C.ink : "#fff" });
    }
    M.dot(g, 0, 0, r0 - 10, "rgba(16,18,36,0.95)");
    M.text(g, "EMOTE", 0, 2, { size: 30 });
    g.restore();
  }
  M.keycap(g, "B", cx, cy - R - 52, { size: 56, pressed: M.pulse(t, E.wheelOpen - 0.08, 0.22) });
  // picks
  if (on(t, E.cheer, E.cheer + 1.0)) { const u = u01(t, E.cheer, E.cheer + 1.0); inkTxt(g, "Cheer!", cx + 362, cy - 120 - 30 * u, 52, GOLD, { alpha: 1 - u * u });
    M.burst(g, t, E.cheer, cx + 362, cy - 120, { n: 22, speed: 520, life: 0.8, size: 9, color: GOLD, seed: 61, gravity: 900, kind: "spark" }); }
  if (on(t, E.dance, E.dance + 0.9)) { const u = u01(t, E.dance, E.dance + 0.9); inkTxt(g, "Dance!", cx + 362, cy + 40 - 20 * u, 52, ORANGE, { alpha: 1 - u * u });
    for (let k = 0; k < 4; k++) { const tk = E.dance + k * 0.16; if (t >= tk) M.dot(g, cx + 296 + k * 44, cy + 110 - 30 * M.pulse(t, tk, 0.2), 12, LIME, 1 - u); } }
  card(g, t, { x: 960, y: 210, w: 880, h: 650, a: B.emo[0], b: B.emo[1], id: "S14", title: "Emote wheel + emotes",
    rows: [
      { tag: "TODAY", text: "Wheel and emotes make no sound", silent: true },
      { tag: "PLANNED", text: "Wheel opens + a tick per slot", plays: [{ name: "sfx_match_wheel_open", t: E.wheelOpen }, ...E.wheelTicks.slice(0, 2).map((s) => ({ name: "sfx_match_wheel_tick", t: s }))], span: 0.75 },
      { tag: "PLANNED", text: "Cheer: party horn + confetti", plays: [{ name: "sfx_match_emote_cheer", t: E.cheer }], span: 1.0 },
      { tag: "PLANNED", text: "Dance: four bouncy bloops", plays: [{ name: "sfx_match_emote_dance", t: E.dance }], span: 1.0 },
    ] });
}

// ================= UI KIT =================
function cursor(g, x, y, press = 0) {
  g.save(); g.translate(x, y); const s = 1.5 * (1 - 0.12 * press); g.scale(s, s);
  g.beginPath(); g.moveTo(0, 0); g.lineTo(0, 26); g.lineTo(7, 20); g.lineTo(12, 31); g.lineTo(17, 29); g.lineTo(12, 18); g.lineTo(21, 18); g.closePath();
  g.fillStyle = "#fff"; g.fill(); g.lineWidth = 2; g.strokeStyle = C.ink; g.stroke(); g.restore();
}
function pathAt(t, keys) {
  if (t <= keys[0][0]) return [keys[0][1], keys[0][2]];
  for (let i = 0; i < keys.length - 1; i++) { const [ta, xa, ya] = keys[i], [tb, xb, yb] = keys[i + 1]; if (t <= tb) { const u = sm(t, ta, tb); return [lerp(xa, xb, u), lerp(ya, yb, u)]; } }
  const k = keys[keys.length - 1]; return [k[1], k[2]];
}
const KIT = [
  { label: "Panel open", desc: "ink whoosh + plop", name: "ui_panel_open", t: E.uiOpen },
  { label: "Hover", desc: "soft tick", name: "ui_hover", t: E.uiHover[0], ts: E.uiHover },
  { label: "Click", desc: "round pop", name: "ui_click", t: E.uiClick },
  { label: "Confirm", desc: "two notes up", name: "ui_confirm", t: E.uiConfirm },
  { label: "Error", desc: "dull buzz", name: "ui_error", t: E.uiError },
  { label: "Back", desc: "two notes down", name: "ui_back", t: E.uiBack },
];
function drawUiKit(g, t) {
  // mock menu on the left
  const px = 110, py = 236, pw = 640, ph = 600;
  const op = K.land(t - E.uiOpen, K.Presets.Panel, 1), cl = u01(t, E.uiBack + 0.1, E.uiBack + 0.35);
  if (t >= E.uiOpen - 0.02 && cl < 1) {
    g.save(); g.globalAlpha *= op.a * (1 - cl); g.translate(px + pw / 2, py + ph / 2); const s = op.s * (1 - 0.15 * cl); g.scale(s, s); g.translate(-(px + pw / 2), -(py + ph / 2));
    M.panel(g, px, py, pw, ph, { r: 28, fill: "rgba(20,22,44,0.97)", line: "rgba(255,255,255,0.22)", lw: 3 });
    M.text(g, "LOADOUT", px + 40, py + 64, { size: 46, align: "left" });
    const bx = px + 60, bw = pw - 120, bh = 104;
    // EQUIP
    const eq = t >= E.uiConfirm, hv1 = on(t, E.uiHover[0], E.uiHover[1]);
    M.rrect(g, bx, py + 130, bw, bh, 22); g.fillStyle = eq ? "#6fd05a" : LIME; g.fill(); if (hv1) { g.lineWidth = 5; g.strokeStyle = "#fff"; g.stroke(); }
    M.text(g, eq ? "EQUIPPED" : "EQUIP", bx + bw / 2, py + 182, { size: 40, color: C.ink });
    if (eq) { g.save(); g.strokeStyle = C.ink; g.lineWidth = 8; g.lineCap = "round"; g.beginPath(); g.moveTo(bx + bw - 90, py + 182); g.lineTo(bx + bw - 72, py + 200); g.lineTo(bx + bw - 44, py + 162); g.stroke(); g.restore(); }
    // LOCKED
    const er = on(t, E.uiError, E.uiError + 0.4) ? 1 - u01(t, E.uiError, E.uiError + 0.4) : 0, shx = Math.sin(t * 80) * 12 * er;
    M.rrect(g, bx + shx, py + 262, bw, bh, 22); g.fillStyle = er > 0 ? M.hexA(RED, 0.35 + 0.5 * er) : "#3a3d52"; g.fill();
    if (on(t, E.uiHover[1], E.uiError + 0.4)) { g.lineWidth = 5; g.strokeStyle = er > 0 ? RED : "#fff"; g.stroke(); }
    M.rrect(g, bx + shx + 40, py + 300, 34, 28, 6); g.fillStyle = "#c9cede"; g.fill(); g.strokeStyle = "#c9cede"; g.lineWidth = 6; g.beginPath(); g.arc(bx + shx + 57, py + 300, 11, Math.PI, 0); g.stroke();
    M.text(g, "LOCKED  500", bx + shx + bw / 2 + 20, py + 314, { size: 36, color: "#c9cede" });
    // BACK
    const hb = on(t, E.uiBack - 0.3, E.uiBack + 0.3);
    M.rrect(g, bx, py + 394, bw, bh, 22); g.fillStyle = hb ? "rgba(255,255,255,0.14)" : "rgba(255,255,255,0.04)"; g.fill(); g.lineWidth = 4; g.strokeStyle = "rgba(255,255,255,0.7)"; g.stroke();
    M.text(g, "BACK", bx + bw / 2, py + 446, { size: 40 });
    g.restore();
  }
  const keys = [[B.ui[0], 700, 880], [E.uiHover[0], 562, 392], [E.uiConfirm + 0.05, 562, 396], [E.uiHover[1], 576, 522], [E.uiError + 0.2, 576, 524], [E.uiBack - 0.05, 548, 656], [B.ui[1], 640, 780]];
  const [cxp, cyp] = pathAt(t, keys);
  let pr = 0; for (const s of [E.uiClick, E.uiError, E.uiBack]) pr = Math.max(pr, M.pulse(t, s - 0.05, 0.18));
  cursor(g, cxp, cyp, pr);
  // the six sounds
  KIT.forEach((k, i) => {
    const col = i % 2, rw = Math.floor(i / 2), x = 860 + col * 500, y = 236 + rw * 186, w = 470, h = 168;
    const plays = (k.ts || [k.t]).map((s) => ({ name: k.name, t: s })), act = playing(t, plays, 0.25), done = t >= k.t;
    g.save(); g.globalAlpha *= act ? 1 : done ? 0.8 : 0.55;
    M.panel(g, x, y, w, h, { r: 22, fill: "rgba(16,18,36,0.92)", line: act ? M.hexA(ORANGE, 0.95) : C.panelLine, lw: act ? 4 : 2, glow: act ? M.hexA(ORANGE, 0.35) : undefined });
    M.text(g, k.label, x + 24, y + 38, { size: 34, align: "left" });
    M.text(g, k.desc, x + w - 22, y + 40, { size: 23, align: "right", color: "#c9cede", font: M.BODY, weight: 800 });
    strip(g, t, x + 20, y + 76, w - 40, 72, { plays, color: LIME, span: k.ts ? 1.2 : 0.5 });
    g.restore();
  });
  let w1 = chip(g, "TODAY", 860, 808, GREY);
  M.text(g, "library placeholders", 874 + w1, 827, { size: 24, align: "left", color: "#c9cede", font: M.BODY, weight: 800 });
  w1 = chip(g, "PLANNED", 1360, 808, LIME);
  M.text(g, "one matched set", 1374 + w1, 827, { size: 24, align: "left", font: M.BODY, weight: 800 });
}

// ================= AMBIENCE =================
function harbour(g, t, x, y, w, h) {
  g.save(); M.rrect(g, x, y, w, h, 20); g.clip();
  const hz = y + h * 0.5;
  let gr = g.createLinearGradient(0, y, 0, hz); gr.addColorStop(0, "#2a4f80"); gr.addColorStop(1, "#9ccbe6"); g.fillStyle = gr; g.fillRect(x, y, w, hz - y);
  M.glow(g, x + w * 0.78, y + h * 0.26, 120, "#fff2c0", 0.55);
  g.fillStyle = "#3d5f86"; g.beginPath(); g.moveTo(x, hz); for (let i = 0; i <= 12; i++) g.lineTo(x + i * w / 12, hz - 14 - 18 * Math.abs(Math.sin(i * 1.7))); g.lineTo(x + w, hz); g.closePath(); g.fill();
  gr = g.createLinearGradient(0, hz, 0, y + h); gr.addColorStop(0, "#2a6d98"); gr.addColorStop(1, "#103352"); g.fillStyle = gr; g.fillRect(x, hz, w, y + h - hz);
  for (let k = 0; k < 7; k++) {
    const yy = hz + 16 + k * k * 7 + k * 6, amp = 2 + k * 1.2;
    g.strokeStyle = `rgba(255,255,255,${0.1 + 0.035 * k})`; g.lineWidth = 2 + k * 0.4; g.beginPath();
    for (let i = 0; i <= 40; i++) { const xx = x + i * w / 40; const yv = yy + Math.sin(i * 0.9 + t * (1.2 + k * 0.15) + k) * amp; if (i) g.lineTo(xx, yv); else g.moveTo(xx, yv); }
    g.stroke();
  }
  // pier
  g.fillStyle = "#4a3426"; g.fillRect(x + w * 0.62, hz + 46, w * 0.4, 18);
  for (let i = 0; i < 6; i++) g.fillRect(x + w * 0.64 + i * w * 0.065, hz + 60, 10, h * 0.5);
  // boat
  const bx = x + w * 0.3, by = hz + 34 + Math.sin(t * 1.6) * 4;
  g.save(); g.translate(bx, by); g.rotate(Math.sin(t * 1.3) * 0.04);
  g.fillStyle = "#e9edf4"; g.beginPath(); g.moveTo(-70, 0); g.lineTo(70, 0); g.lineTo(52, 24); g.lineTo(-52, 24); g.closePath(); g.fill();
  g.fillStyle = "#d9dbe6"; g.fillRect(-3, -90, 5, 90); g.fillStyle = "rgba(255,255,255,0.9)"; g.beginPath(); g.moveTo(4, -86); g.lineTo(54, -8); g.lineTo(4, -8); g.closePath(); g.fill();
  g.restore();
  // gulls
  for (let i = 0; i < 3; i++) {
    const u = ((t - B.amb[0]) * (0.07 + i * 0.015) + 0.12 + i * 0.27) % 1, gx = x + u * w, gy = y + h * (0.16 + 0.08 * i) + Math.sin(t * 1.3 + i) * 10, fl = 8 + 7 * Math.sin(t * 7 + i * 2);
    g.strokeStyle = "#ffffff"; g.lineWidth = 4; g.lineCap = "round"; g.beginPath(); g.moveTo(gx - 18, gy); g.quadraticCurveTo(gx - 9, gy - fl, gx, gy); g.quadraticCurveTo(gx + 9, gy - fl, gx + 18, gy); g.stroke();
  }
  // wind streaks
  for (let i = 0; i < 4; i++) {
    const u = ((t * 0.45 + i * 0.29) % 1.3) - 0.15, sx = x + u * w, sy = y + h * (0.12 + i * 0.09);
    g.strokeStyle = "rgba(255,255,255,0.35)"; g.lineWidth = 3; g.beginPath(); g.moveTo(sx, sy); g.quadraticCurveTo(sx + 60, sy - 8, sx + 130, sy); g.stroke();
  }
  g.restore();
  chip(g, "TIDEWATER", x + 18, y + 18, "#4be3a0");
}
function drawAmbience(g, t) {
  const X = 80, Y = 210, Wc = 1760, Hc = 650;
  M.panel(g, X, Y, Wc, Hc, { r: 26, fill: "rgba(16,18,36,0.92)", line: M.hexA(ORANGE, 0.95), lw: 4, glow: M.hexA(ORANGE, 0.35) });
  harbour(g, t, X + 24, Y + 24, 900, Hc - 48);
  const rx = X + 960, rw = Wc - 990;
  const cw = chip(g, "S12", rx, Y + 30, ORANGE, { size: 24, h: 42 });
  M.text(g, "Harbour ambience bed", rx + cw + 16, Y + 52, { size: 38, align: "left", maxW: rw - cw - 20 });
  row(g, t, rx, Y + 130, rw, { tag: "TODAY", text: "Between fights: music only", silent: true });
  row(g, t, rx, Y + 260, rw, { tag: "PLANNED", text: "Wind + gulls + lapping water, low", plays: [{ name: "sfx_match_harbour", t: E.harbour }], span: 3.1 });
  M.text(g, "Low, under the music and every shot. The other", rx, Y + 430, { size: 25, align: "left", color: "#c9cede", font: M.BODY, weight: 800 });
  M.text(g, "half of S12: a light reverb on shots near walls.", rx, Y + 466, { size: 25, align: "left", color: "#c9cede", font: M.BODY, weight: 800 });
  speaker(g, rx + 26, Y + 540, 1.0, LIME, { waves: t >= E.harbour ? 2 : 0 });
  M.text(g, "one bed per map; Tidewater first", rx + 70, Y + 541, { size: 25, align: "left", font: M.BODY, weight: 800 });
}

// ================= RECAP =================
function drawRecap(g, t) {
  const x = 300, y = 220, w = 1320, h = 620;
  M.panel(g, x, y, w, h, { r: 28, fill: "rgba(16,18,36,0.94)", line: M.hexA(ORANGE, 0.8), lw: 3 });
  M.text(g, "Sounds in this video", W / 2, y + 62, { size: 48 });
  RECAP.forEach(([id, title], i) => {
    const col = i % 3, rw = Math.floor(i / 3), cx = x + 60 + col * 410, cy = y + 120 + rw * 78;
    const a = clamp((t - B.recap[0] - 0.05 - i * 0.04) / 0.2, 0, 1);
    const cw = chip(g, id, cx, cy, i === 9 ? GOLD : ORANGE, { size: 24, h: 42, alpha: a });
    M.text(g, title, cx + cw + 14, cy + 22, { size: 28, align: "left", alpha: a, maxW: 380 - cw - 14 });
  });
  let w1 = chip(g, "TODAY", x + 60, y + h - 72, GREY); M.text(g, "how it sounds now", x + 74 + w1, y + h - 53, { size: 24, align: "left", color: "#c9cede", font: M.BODY, weight: 800 });
  w1 = chip(g, "PLANNED", x + 470, y + h - 72, LIME); M.text(g, "the proposal", x + 484 + w1, y + h - 53, { size: 24, align: "left", font: M.BODY, weight: 800 });
  w1 = chip(g, "OPTIONAL", x + 840, y + h - 72, GOLD); M.text(g, "later, if wanted", x + 854 + w1, y + h - 53, { size: 24, align: "left", font: M.BODY, weight: 800 });
}

// ================= scene =================
M.scene("sfx_match", DUR, (t, g, o) => {
  bgDraw(g, t);
  board(g, t, B.mov[0], B.mov[1], "MOVEMENT", "Slide, jump pad and the ink under your feet", () => drawMovement(g, t));
  board(g, t, B.fb[0], B.fb[1], "FEEDBACK", "Low health, ready pings and refusals", () => drawFeedback(g, t));
  board(g, t, B.kf[0], B.kf[1], "KILLS & FLAGS", "Multi-splats and Capture the Flag news", () => drawKills(g, t));
  board(g, t, B.mf[0], B.mf[1], "MATCH FLOW", "Every call-out from the countdown to the result", () => drawFlow(g, t));
  board(g, t, B.mus[0], B.mus[1], "MUSIC", "Four beds; the final-minute switch lands on the bar", () => drawMusic(g, t));
  board(g, t, B.ann[0], B.ann[1], "ANNOUNCER", "A voice on top of the stingers, if we want one", () => drawAnnouncer(g, t), { tag: "OPTIONAL" });
  board(g, t, B.emo[0], B.emo[1], "EMOTES", "The emote wheel on B, and a sound per emote", () => drawEmotes(g, t));
  board(g, t, B.ui[0], B.ui[1], "UI KIT", "Every menu uses the same six sounds", () => drawUiKit(g, t));
  board(g, t, B.amb[0], B.amb[1], "AMBIENCE", "The map is not silent between fights", () => drawAmbience(g, t));
  board(g, t, B.recap[0], B.recap[1], "RECAP", "Placeholder sounds: the feel, not the final audio", () => drawRecap(g, t));
  M.captions(g, t, CAPS, o.captions);
  const ti = lastStart(t, TAGS.map((x) => x[0]));        // only the newest tag shows, so two never overlap
  if (ti >= 0) { const [s, name, dur] = TAGS[ti]; M.soundTag(g, t, s, name, { dur }); }
  M.mockBadge(g, "SFX");
  M.titleCard(g, t, { cat: "SFX", title: "Match, movement and UI sounds", sub: "What is silent today, and what it should sound like" });
}, { cues: CUES });
