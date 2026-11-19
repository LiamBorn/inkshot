// anim.js: "Animations testers will notice" mock-up (tester build plan AN1-AN7).
// The figure is a Blender render (anim/scripts/build_anim.py, 15 fps image sequences in anim/frames/<clip>/), played
// here twice per move with a lower-third label, a TODAY / PLANNED panel and a beat list. track.js holds the projected
// screen points of each rendered frame (head, gun butt...) so overlays sit on the figure. Pure function of t.
import * as M from "../../preview/mk.js";
import TRACK from "./track.js";
const C = M.C, W = M.W, H = M.H;
M.boot({});

const FPS = 15;
const GREY = "#5d6380";
const T_TITLE = 2.4;

// ---------- the moves ----------
const MOVES = [
  { clip: "reload", id: "AN1", title: "Third-person reload", line: "Gun tilts, the left hand pulls the mag and slaps a new one in",
    today: "Other players freeze in the hold while they reload", head: "Mag reload · 3.0 s",
    beats: [["Tilt the gun", [[0.3, 0.55]]], ["Pull the empty mag", [[0.55, 1.12]]], ["Grab a fresh one", [[1.12, 1.58]]],
            ["Slap it in", [[1.58, 2.24]]], ["Back to ready", [[2.24, 2.6]]]] },
  { clip: "pump", id: "AN1", title: "Pump reload (shotgun)", line: "Shell in, pump back and forward, the empty shell flies out",
    today: "Other players freeze in the hold while they reload", head: "Pump version · 2.0 s",
    beats: [["Tilt, grab a shell", [[0.22, 0.56]]], ["Push the shell in", [[0.56, 0.95]]], ["Pump back", [[0.95, 1.18]]],
            ["Pump forward", [[1.18, 1.32]]], ["Settle", [[1.32, 1.6]]]] },
  { clip: "draw", id: "AN2", title: "Weapon draw on switch", line: "The new gun swings up from low right in 0.6 s, small overshoot",
    today: "The gun model just swaps, with no motion", head: "Two switches per loop",
    beats: [["Lower and swap · 0.2 s", [[0.15, 0.35], [1.2, 1.4]]], ["Swing up from low right · 0.6 s", [[0.35, 0.75], [1.4, 1.8]]],
            ["Small overshoot, settle", [[0.75, 1.2], [1.8, 2.4]]]] },
  { clip: "slide", id: "AN3", title: "Others see your slide", line: "Crouched skid, one leg forward, body leaned back, on every screen",
    today: "Others see you glide upright, legs still striding", head: "As other players see it",
    beats: [["Run", [[0.2, 0.95]]], ["Drop into the skid", [[0.95, 1.12]]], ["Skid: leg forward, lean back", [[1.12, 1.85]]],
            ["Stand up", [[1.85, 2.3]]]] },
  { clip: "flag", id: "AN4", title: "Flag-carry pose", line: "Flag pole on the shoulder, gun still held in one hand",
    today: "A server pole sits inside the backpack and lags", head: "Carrying the enemy flag",
    beats: [["Pole over the left shoulder", [[0, 3]]], ["Gun held low in the right hand", [[0, 3]]], ["Banner waves behind", [[0, 3]]]] },
  { clip: "flinch", id: "AN5", title: "Directional hit flinch", line: "The torso pushes away from the side the hit came from",
    today: "Every hit knocks the body straight back", head: "Three hits, three sides",
    beats: [["Hit from the left: lean right", [[0.3, 0.95]]], ["Hit from the front: rock back", [[1.3, 1.95]]],
            ["Hit from the right: lean left", [[2.3, 2.95]]]] },
  { clip: "fidget", id: "AN6", title: "Idle fidgets", line: "After a few seconds standing still: a tank tap, then a gun check",
    today: "Standing still is only breathing", head: "Plays after idling",
    beats: [["Idle", [[0, 0.5]]], ["Tank tap, twice", [[0.5, 1.5]]], ["Gun check, both sides", [[1.6, 2.9]]], ["Back to idle", [[2.9, 3.2]]]] },
  { clip: "melee", id: "AN7", title: "Melee swing, tuned by eye", line: "Clear 0.25 s wind-up, butt over the top, follow-through",
    today: "Swing angles were set by numbers, never checked by eye", head: "Gun-butt smash",
    beats: [["Wind-up · 0.25 s", [[0.4, 0.65]]], ["Swing and hit · 0.15 s", [[0.65, 0.8]]], ["Follow-through", [[0.8, 1.42]]],
            ["Recover", [[1.42, 2.2]]]] },
];

// melee second pass: slow-mo through the swing (clip time 0.55-1.0 plays at 0.4x)
const SLOW = { a: 0.55, b: 1.0, k: 0.4 };
const slowExtra = (SLOW.b - SLOW.a) / SLOW.k - (SLOW.b - SLOW.a);
function slowMap(u) {   // pass time -> clip time
  if (u < SLOW.a) return u;
  const sb = SLOW.a + (SLOW.b - SLOW.a) / SLOW.k;
  if (u < sb) return SLOW.a + (u - SLOW.a) * SLOW.k;
  return SLOW.b + (u - sb);
}

// ---------- timeline ----------
const SEGS = []; {
  let a = T_TITLE;
  for (const mv of MOVES) {
    const d = TRACK[mv.clip].dur;
    const passes = mv.clip === "melee" ? [d, d + slowExtra] : [d, d];
    SEGS.push({ ...mv, a, d, passes, end: a + passes[0] + passes[1] });
    a += passes[0] + passes[1];
  }
}
const T_CLOSE = SEGS[SEGS.length - 1].end;
const DUR = +(T_CLOSE + 2.0).toFixed(3);
const CAPS = SEGS.map((s) => ({ a: s.a + 0.15, b: s.end - 0.3, id: s.id, cat: "ANIM", title: s.title, line: s.line }));

function at(t) {   // -> {seg, pass, clipT, idx}
  if (t < T_TITLE) return { seg: SEGS[0], pass: 0, clipT: 0, idx: 0, still: true };
  if (t >= T_CLOSE) { const s = SEGS[SEGS.length - 1]; return { seg: s, pass: 1, clipT: 0, idx: 0, still: true }; }
  for (const s of SEGS) {
    if (t < s.end) {
      let u = t - s.a, pass = 0;
      if (u >= s.passes[0]) { u -= s.passes[0]; pass = 1; }
      const clipT = (s.clip === "melee" && pass === 1) ? slowMap(u) : u;
      const n = TRACK[s.clip].n;
      const idx = Math.max(0, Math.min(n - 1, Math.floor(clipT * FPS + 1e-6)));
      return { seg: s, pass, clipT, idx, u };
    }
  }
}

// ---------- frame loading ----------
const cache = new Map();
function frameImg(clip, i) {
  const key = clip + ":" + i;
  if (cache.has(key)) return cache.get(key);
  const src = `../frames/${clip}/f${String(i).padStart(5, "0")}.jpg`;
  const p = new Promise((res) => { const im = new Image(); im.onload = () => res(im); im.onerror = () => { console.error("missing frame " + src); res(null); }; im.src = src; });
  cache.set(key, p); if (cache.size > 80) cache.delete(cache.keys().next().value);
  return p;
}
let curImg = null;
async function prepare(t) { const s = at(t); curImg = await frameImg(s.seg.clip, s.idx); }

// ---------- overlays ----------
function infoPanel(g, t, st) {
  const s = st.seg; const x = 40, y = 84, w = 620;
  const a = Math.min(M.clamp((t - s.a) / 0.25, 0, 1), 1 - M.clamp((t - (s.end - 0.25)) / 0.25, 0, 1));
  if (a <= 0) return;
  g.save(); g.globalAlpha = a;
  const today = M.wrap(g, s.today, w - 236, 25, M.BODY);
  const rowH = 42;
  const y0 = y + 22, todayH = Math.max(40, today.length * 31);
  const y1 = y0 + todayH + 18;
  const y2 = y1 + 16 + 40 + 16;
  const y3 = y2 + s.beats.length * rowH + 14;
  const h = y3 + 40 - y;
  M.panel(g, x, y, w, h, { r: 22, fill: "rgba(12,14,30,0.86)", line: M.hexA(C.cat.ANIM, 0.45), lw: 2 });
  // TODAY
  M.rrect(g, x + 20, y0, 128, 40, 11); g.fillStyle = GREY; g.fill();
  M.text(g, "TODAY", x + 84, y0 + 21, { size: 23, color: "#e9ebf3" });
  today.forEach((ln, i) => M.text(g, ln, x + 166, y0 + 20 + i * 31, { size: 25, align: "left", color: "rgba(255,255,255,0.82)", font: M.BODY, weight: 700 }));
  g.fillStyle = "rgba(255,255,255,0.12)"; g.fillRect(x + 20, y1, w - 40, 2);
  // PLANNED
  M.rrect(g, x + 20, y1 + 16, 128, 40, 11); g.fillStyle = C.lime; g.fill();
  M.text(g, "PLANNED", x + 84, y1 + 37, { size: 23, color: C.ink });
  M.text(g, s.head, x + 166, y1 + 37, { size: 27, align: "left", color: "#fff" });
  // beats
  const ct = st.clipT;
  s.beats.forEach(([label, ranges], i) => {
    const yy = y2 + i * rowH + rowH / 2;
    const live = ranges.some(([p, q]) => ct >= p && ct < q);
    const past = !live && ranges.some(([p]) => ct >= p);
    if (live) { M.rrect(g, x + 14, yy - rowH / 2 + 3, w - 28, rowH - 6, 10); g.fillStyle = M.hexA(C.lime, 0.16); g.fill(); M.rrect(g, x + 14, yy - rowH / 2 + 3, 7, rowH - 6, 3); g.fillStyle = C.lime; g.fill(); }
    M.dot(g, x + 40, yy, 6, live ? C.lime : past ? "rgba(255,255,255,0.75)" : "rgba(255,255,255,0.35)");
    M.text(g, label, x + 58, yy + 1, { size: 26, align: "left", font: M.BODY, weight: 800, color: live ? C.lime : past ? "rgba(255,255,255,0.85)" : "rgba(255,255,255,0.5)", maxW: w - 80 });
  });
  // progress through the move
  const d = s.d, bx = x + 20, bw = w - 190, by = y3 + 8;
  M.rrect(g, bx, by, bw, 10, 5); g.fillStyle = "rgba(255,255,255,0.14)"; g.fill();
  M.rrect(g, bx, by, Math.max(10, bw * M.clamp(ct / d, 0, 1)), 10, 5); g.fillStyle = C.lime; g.fill();
  const slow = s.clip === "melee" && st.pass === 1 && st.u >= SLOW.a && st.u < SLOW.a + (SLOW.b - SLOW.a) / SLOW.k + 0.2;
  M.text(g, slow ? "SLOW-MO" : `PASS ${st.pass + 1}/2`, x + w - 22, by + 6, { size: 23, align: "right", color: slow ? C.gold : "rgba(255,255,255,0.7)" });
  g.restore();
}

function pill(g, s, x, y, { a = 1, edge = C.enemy, size = 28 } = {}) {
  if (a <= 0) return; g.save(); g.globalAlpha *= a; g.font = `${size}px ${M.FONT}`; const w = g.measureText(s).width + 44;
  M.panel(g, x - w / 2, y - 26, w, 52, { r: 26, fill: "rgba(12,14,30,0.88)", line: edge, lw: 3 });
  M.text(g, s, x, y + 1, { size, color: "#fff" }); g.restore();
}

const HITS = [[0.35, "HIT FROM LEFT"], [1.35, "HIT FROM FRONT"], [2.35, "HIT FROM RIGHT"]];
function flinchOverlay(g, st) {
  const fr = TRACK.flinch.frames;
  for (const [th, label] of HITS) {
    const dt = st.clipT - th; if (dt < -0.28 || dt > 0.62) continue;
    const a = M.clamp((dt + 0.28) / 0.12, 0, 1) * (1 - M.clamp((dt - 0.45) / 0.17, 0, 1));
    const hp = fr[Math.min(fr.length - 1, Math.round(th * FPS))].head;
    pill(g, label, hp[0], hp[1] - 150, { a });
  }
}

function meleeOverlay(g, st) {
  const fine = TRACK.melee.fine; if (!fine) return;
  const c = st.idx / FPS;   // follow the shown frame
  if (c < 0.6 || c > 1.1) return;
  const fade = 1 - M.clamp((c - 0.86) / 0.24, 0, 1);
  const i1 = Math.min(fine.butt.length - 1, Math.round(c / fine.dt)), i0 = Math.max(0, Math.round((c - 0.16) / fine.dt));
  const pts = fine.butt.slice(i0, i1 + 1); if (pts.length < 2) return;
  g.save(); g.lineCap = "round"; g.lineJoin = "round";
  for (let k = 1; k < pts.length; k++) {
    const u = k / (pts.length - 1);
    g.strokeStyle = `rgba(255,255,255,${(0.15 + 0.7 * u) * fade})`; g.lineWidth = 4 + 26 * u;
    g.beginPath(); g.moveTo(pts[k - 1][0], pts[k - 1][1]); g.lineTo(pts[k][0], pts[k][1]); g.stroke();
  }
  g.restore();
}

function closing(g, t) {
  const a = M.ease.outCubic(M.clamp((t - T_CLOSE) / 0.4, 0, 1)); if (a <= 0) return;
  g.save(); g.fillStyle = `rgba(8,10,24,${0.78 * a})`; g.fillRect(0, 0, W, H);
  const w = 1120, h = 620, x = (W - w) / 2, y = (H - h) / 2 - 20 + (1 - a) * 30;
  g.globalAlpha = a;
  M.panel(g, x, y, w, h, { r: 28, fill: "rgba(14,16,34,0.95)", line: M.hexA(C.cat.ANIM, 0.6), lw: 3 });
  M.text(g, "Animations in this mock-up", x + 48, y + 62, { size: 46, align: "left" });
  const rows = [["AN1", "Third-person reload (mag + pump)"], ["AN2", "Weapon draw on switch"], ["AN3", "Others see your slide"],
    ["AN4", "Flag-carry pose"], ["AN5", "Directional hit flinch"], ["AN6", "Idle fidgets"], ["AN7", "Melee swing, tuned by eye"]];
  rows.forEach(([id, s], i) => {
    const yy = y + 138 + i * 58; const k = M.clamp((t - T_CLOSE - 0.1 - i * 0.06) / 0.25, 0, 1);
    g.save(); g.globalAlpha = a * k;
    M.rrect(g, x + 48, yy - 21, 104, 42, 12); g.fillStyle = C.cat.ANIM; g.fill();
    M.text(g, id, x + 100, yy + 1, { size: 26, color: C.ink });
    M.text(g, s, x + 178, yy + 1, { size: 32, align: "left" });
    g.restore();
  });
  M.text(g, "Stand-in blocky figure and timings only: no game files were changed", x + 48, y + h - 44, { size: 24, align: "left", color: "rgba(255,255,255,0.65)", font: M.BODY, weight: 700 });
  g.restore();
}

// ---------- scene ----------
M.scene("anim", DUR, (t, g, o) => {
  const st = at(t);
  if (curImg) g.drawImage(curImg, 0, 0, W, H);
  // dip between moves
  let dip = 0;
  for (const s of SEGS.slice(1)) dip = Math.max(dip, 1 - Math.abs(t - s.a) / 0.14);
  if (!st.still) {
    if (st.seg.clip === "flinch") flinchOverlay(g, st);
    if (st.seg.clip === "melee") meleeOverlay(g, st);
  }
  if (dip > 0) { g.fillStyle = `rgba(8,10,22,${M.clamp(dip, 0, 1)})`; g.fillRect(0, 0, W, H); }
  if (!st.still) infoPanel(g, t, st);
  M.mockBadge(g, "ANIM");
  M.captions(g, t, CAPS, o.captions);
  closing(g, t);
  M.titleCard(g, t, { cat: "ANIM", title: "Animations testers will notice", sub: "Blocky R15-style mock-ups of the missing moves" });
}, { prepare, cues: [] });

window.__anim = { SEGS: SEGS.map((s) => ({ id: s.id, clip: s.clip, a: +s.a.toFixed(3), end: +s.end.toFixed(3) })), DUR, T_CLOSE };
