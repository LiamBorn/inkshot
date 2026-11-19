// sfx.js — the gameplay SFX plan's overlay for mk.js scenes: a header, a chapter strip and the "sound feed" (one pill
// per sound as it plays, naming the AudioConfig cue, whether it is a new sound / new cue, and the moment).
//
//   import * as M from "../mk.js";
//   import * as S from "../sfx.js";
//   const CUES = [{ t: 1.2, name: "ShootShooter", gain: 0.8, count: 8, every: 0.1 }, { t: 3, name: "SwimLoop", len: 2 }];
//   M.scene("guns", 40, (t, g) => { M.bg(g, "arena", t); ...; S.header(g, t, {...}); S.feed(g, t, CUES); }, { cues: CUES });
//
// Cue fields the soundtrack (tools/soundtrack.py) understands: t, name (catalogue id), gain (0-1, default 0.8),
// pitch (default 1), count + every (repeats, one pill "×n"), len (hold a loop this many seconds), pan (ignored),
// pill: false (sound without a pill), label (pill title override), sub (pill second line override).
import * as M from "./mk.js";
import { CAT } from "./catalog.js";
export { CAT };

const STATUS = {
  Replace: { color: "#5ac8ff", word: "NEW SOUND" },
  New: { color: "#b6f23a", word: "NEW CUE" },
  Wire: { color: "#ffd63c", word: "WIRED UP" },
  Keep: { color: "#c8c8d2", word: "KEPT" },
};

export function info(name) { return CAT[name] || { status: "New", moment: "", length: 0.6, loop: false }; }

function holdOf(c) {
  const e = info(c.name);
  const tail = c.len ? c.len : Math.max(e.length || 0.6, ((c.count || 1) - 1) * (c.every || 0) + (e.length || 0.6));
  return Math.max(1.6, tail + 0.5);
}

function pill(g, x, y, c, age, alpha) {
  const e = info(c.name), st = STATUS[e.status] || STATUS.New;
  let title = c.label || c.name; if ((c.count || 1) > 1) title += `  ×${c.count}`;
  let sub = c.sub || e.moment || ""; if (sub.length > 74) sub = sub.slice(0, 71) + "...";
  g.save();
  g.font = `30px ${M.FONT}`; const tw = g.measureText(title).width;
  g.font = `16px ${M.FONT}`; const gw = g.measureText(st.word).width + 20;
  g.font = `800 21px ${M.BODY}`; const sw = g.measureText(sub).width;
  const w = Math.max(tw + gw + 120, sw * 1.06 + 110), h = 86;
  const inU = M.ease.outBack(M.clamp(age / 0.22, 0, 1), 1.4);
  const s = 0.6 + 0.4 * inU;
  g.globalAlpha = alpha * M.clamp(age / 0.08, 0, 1);
  g.translate(x, y + h / 2); g.scale(s, s); g.translate(0, -h / 2);
  M.panel(g, 0, 0, w, h, { r: 26, fill: "rgba(12,14,30,0.9)", line: M.hexA(st.color, 0.55), lw: 3 });
  M.rrect(g, 0, 0, 12, h, 6); g.fillStyle = st.color; g.fill();
  for (let i = 0; i < 4; i++) {
    const live = age < 1.2 ? 0.35 + 0.65 * Math.abs(Math.sin(age * 15 + i * 1.4)) * Math.exp(-age * 1.2) : 0.3;
    const bh = 10 + 30 * live; M.rrect(g, 28 + i * 10, 32 - bh / 2, 6, bh, 3); g.fillStyle = st.color; g.fill();
  }
  M.text(g, title, 80, 32, { size: 30, align: "left" });
  const gx = 80 + tw + 14; M.rrect(g, gx, 18, gw, 28, 14); g.fillStyle = M.hexA(st.color, 0.22); g.fill();
  M.text(g, st.word, gx + 10, 33, { size: 16, align: "left", color: st.color });
  M.text(g, sub, 81, 64, { size: 21, align: "left", font: M.BODY, weight: 800, color: "rgba(220,228,240,0.92)" });
  g.restore();
  return h;
}

// The sound feed: live pills stacked upward from the bottom-left (newest at the bottom), at most `max`.
export function feed(g, t, cues, { x = 48, bottom = M.H - 40, max = 5 } = {}) {
  const live = [];
  for (const c of cues) {
    if (c.pill === false || !c.name) continue;
    const age = t - c.t, hold = c.hold || holdOf(c);
    if (age >= 0 && age < hold + 0.3) live.push({ c, age, a: age < hold ? 1 : 1 - (age - hold) / 0.3 });
  }
  let y = bottom - 86;
  for (const { c, age, a } of live.slice(-max).reverse()) { pill(g, x, y, c, age, a); y -= 96; }
}

// Header: the chapter chip (badge) and the scene title / subtitle, top-left. Chapters: top-centre strip of names
// with the current one lit (pass { chapters: [...names], at: index }).
export function header(g, t, { badge, title, sub, chapters, at = -1, t0 = 0 } = {}) {
  const u = M.ease.outCubic(M.clamp((t - t0) / 0.35, 0, 1));
  g.save();
  if (badge) {
    g.font = `22px ${M.FONT}`; const bw = g.measureText(badge).width + 64;
    M.panel(g, 28, 24, bw, 46, { r: 23, fill: "rgba(12,14,30,0.78)", line: "rgba(255,255,255,0.25)", lw: 2 });
    M.dot(g, 54, 47, 9, M.C.lime); M.text(g, badge, 72, 48, { size: 22, align: "left" });
  }
  if (title) {
    g.globalAlpha = u;
    g.font = `48px ${M.FONT}`; const tw = g.measureText(title).width;
    g.font = `800 26px ${M.BODY}`; const sw = sub ? g.measureText(sub).width : 0;
    const w = Math.max(tw, sw) + 56, h = sub ? 112 : 74, y = 86 - (1 - u) * 24;
    M.panel(g, 28, y, w, h, { r: 24, fill: "rgba(12,14,30,0.84)", line: "rgba(255,255,255,0.16)", lw: 2 });
    M.text(g, title, 54, y + 38, { size: 48, align: "left" });
    if (sub) M.text(g, sub, 55, y + 84, { size: 26, align: "left", font: M.BODY, weight: 800, color: "rgba(210,220,236,0.92)" });
  }
  g.restore();
  if (chapters && chapters.length) {
    g.save(); g.font = `20px ${M.FONT}`;
    const ws = chapters.map((c) => g.measureText(c).width + 32); const total = ws.reduce((a, b) => a + b, 0) + 10 * (ws.length - 1);
    let x = M.W - 40 - total;
    chapters.forEach((c, i) => {
      const on = i === at; M.rrect(g, x, 26, ws[i], 40, 20);
      g.fillStyle = on ? M.C.lime : "rgba(12,14,30,0.72)"; g.fill();
      M.text(g, c, x + ws[i] / 2, 47, { size: 20, color: on ? M.C.ink : "rgba(255,255,255,0.75)" });
      x += ws[i] + 10;
    });
    g.restore();
  }
}

// Which scene of a chapter list is live: segs = [{ a, b, ... }] -> the index whose [a, b) holds t (or -1).
export function seg(t, segs) { for (let i = 0; i < segs.length; i++) if (t >= segs[i].a && t < segs[i].b) return i; return -1; }

// A small "what you hear" timeline under a scene, if wanted: dots at each cue time inside [a, b].
export function timeline(g, t, a, b, cues, { y = M.H - 18 } = {}) {
  const x0 = 0, w = M.W; g.save();
  g.fillStyle = "rgba(0,0,0,0.45)"; g.fillRect(x0, y - 6, w, 12);
  g.fillStyle = "rgba(255,255,255,0.85)"; g.fillRect(x0, y - 6, w * M.clamp((t - a) / (b - a), 0, 1), 12);
  g.restore();
}
