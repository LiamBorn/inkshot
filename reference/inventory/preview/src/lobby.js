/* INKWAVE Lobby HUD motion preview — draws StarterGui.UI.Drafts.LobbyHUDScreen part by part.
   PARTS (parts.js) is the screen's own import plan: every part's centre, size, colour, stroke, text and picture, in
   1920x1080 design pixels, so the preview is the screen as built. On top of it, poseOf() gives each part a pose at
   time T (scale, squash, turn, fade, offset) from the plan's motion rules, using the InkSplat kit curves (engine.js).
   REDESIGN = the plan; BEFORE = the import as it is today (UiFx's default hover 1.04 / press 0.95, no motion). */
"use strict";

const REDESIGN = { motion: true, scrim: true, keycap: true, youRow: true, fixedNames: false, gear: "beside", hover: "ink", label: "Plan" };
const BEFORE = { motion: false, scrim: false, keycap: false, youRow: false, fixedNames: false, gear: "today", hover: "uifx", label: "Today" };

const BYPATH = new Map(PARTS.map((p) => [p.path, p]));
const KIDS = new Map();
for (const p of PARTS) { if (!KIDS.has(p.p)) KIDS.set(p.p, []); KIDS.get(p.p).push(p); }
const part = (path) => BYPATH.get(path);
const BUTTONS = ["LoadoutBtn", "InventoryBtn", "ShopBtn", "GamemodesBtn", "PassBtn"];
const BTN = (n) => "Hotbar.Categories." + n;
const BTN_INK = { LoadoutBtn: INKS.Loadout, InventoryBtn: INKS.Inventory, ShopBtn: INKS.Shop, GamemodesBtn: INKS.Gamemodes, PassBtn: INKS.Pass };
const SPAWN_INK = INKS.Spawn;
const BADGE_RED = [255, 51, 51];
// hotbar landing order: from the middle out, alternating turn
const BTN_START = { ShopBtn: 0.12, InventoryBtn: 0.22, GamemodesBtn: 0.22, LoadoutBtn: 0.32, PassBtn: 0.32 };
const BTN_SIGN = { LoadoutBtn: -1, InventoryBtn: 1, ShopBtn: -1, GamemodesBtn: 1, PassBtn: -1 };
const ROW0 = part("Players.Row1");
const rowY = (slot) => ROW0.ay + 33 * slot;
// new native parts the plan adds (no new art)
const KEYCAP = { cx: 1079, cy: 778, w: 50, h: 50 };                       // SPAWN's key hint, top-right of the jelly
const GEAR_TODAY = { cx: 0.931 * 1920, cy: 0.094 * 1080, w: 0.055 * 1920, h: 0.101 * 1080, k: 1 };
const GEAR_PLAN = { cx: 1428, cy: 110, w: 0.055 * 1920, h: 0.101 * 1080, k: 0.8 }; // left of the Players list
const NOTICE_Y = 712;

// ---------------------------------------------------------------------------------------------- small curves
const hop = (age, h = 10, dur = 0.35) => (age <= 0 || age >= dur ? 0 : -h * Math.sin(Math.PI * age / dur));
const wobble = (age, amp, freq, damp) => (age <= 0 ? 0 : amp * Math.exp(-damp * age) * Math.sin(2 * Math.PI * freq * age));
function hoverAmount(list, path, T) {
  // 0..~1.1: eases in with a small overshoot (0.18 s), out in 0.15 s — feedback, full speed
  let h = 0;
  for (const iv of list) {
    if (iv.path !== path || T < iv.from) continue;
    if (T < iv.to) h = Math.max(h, outBack(clamp((T - iv.from) / 0.18, 0, 1), 2.2));
    else {
      const at = outBack(clamp((iv.to - iv.from) / 0.18, 0, 1), 2.2);
      h = Math.max(h, at * (1 - outCubic(clamp((T - iv.to) / 0.15, 0, 1))));
    }
  }
  return h;
}
function lastEvent(list, path, T) {
  let best = null;
  for (const e of list) if (e.path === path && e.t <= T && (!best || e.t > best.t)) best = e;
  return best;
}
function hoverEnterAge(list, path, T) {
  let age = null;
  for (const iv of list) if (iv.path === path && T >= iv.from && T < iv.to) age = T - iv.from;
  return age;
}
// multiply a pose by a kit landing that starts at t0 (invisible before)
function landInto(P, T, t0, preset, sign = 1, from) {
  if (t0 === undefined || t0 === null) return P;
  const l = Kit.land(T - t0, preset, sign, from);
  P.s *= l.s; P.r += l.r; P.a *= T < t0 ? 0 : l.a;
  return P;
}
function dryInto(P, T, t0) {
  if (t0 === undefined || t0 === null || T < t0) return P;
  const d = Kit.dry(T - t0);
  P.s *= d.s; P.a *= d.a;
  return P;
}
const slideIn = (T, t0, dist, dur = 0.9) => (T < t0 ? dist : dist * (1 - outCubic(clamp((T - t0) / dur, 0, 1))));

// ---------------------------------------------------------------------------------------------- SPAWN drips
// The two drops under SPAWN (Bubble5, Bubble6) drip the whole time SPAWN is hovered / selected: each stretches
// down out of the jelly (its top stays tucked under the body), lets a droplet go, snaps back, wobbles, swells a
// little and goes again. 1.4 s a cycle, the two drops half a cycle apart, so one falls about every 0.7 s.
// Full speed (feedback). Leaving: the drop springs back to rest in 0.3 s; droplets already let go keep falling.
const DRIP = { period: 1.4, stretch: 0.55, snap: 0.62, settle: 1.0, delay: { 6: 0.1, 5: 0.8 }, fall: 0.7 };
function dripCurve(c) {
  if (c < DRIP.stretch) { const u = inOutSine(c / DRIP.stretch); return { sx: 1 - 0.16 * u, sy: 1 + 0.6 * u }; }
  if (c < DRIP.snap) { const u = outQuart((c - DRIP.stretch) / (DRIP.snap - DRIP.stretch)); return { sx: lerp(0.84, 1.12, u), sy: lerp(1.6, 0.78, u) }; }
  if (c < DRIP.settle) { const a = c - DRIP.snap, w = Math.exp(-7 * a) * Math.cos(2 * Math.PI * 3 * a); return { sx: 1 + 0.12 * w, sy: 1 - 0.22 * w }; }
  const u = (c - DRIP.settle) / (DRIP.period - DRIP.settle);
  return { sx: 1 + 0.02 * Math.sin(Math.PI * u), sy: 1 + 0.05 * Math.sin(Math.PI * u) };
}
const spawnHovers = (st) => st.hovers.concat(st.selects).filter((iv) => iv.path === "SpawnBtn");
function dripPose(st, k) {
  if (!st.F.motion || st.spawn.state !== "ready") return null;
  const T = st.T;
  let iv = null;
  for (const h of spawnHovers(st)) if (h.from <= T && (!iv || h.from > iv.from)) iv = h;
  if (!iv) return null;
  const at = (t) => { const a = t - iv.from - DRIP.delay[k]; return a < 0 ? { sx: 1, sy: 1 } : dripCurve(a % DRIP.period); };
  if (T < iv.to) return at(T);
  const p = at(iv.to), u = outCubic(clamp((T - iv.to) / 0.3, 0, 1));
  return u >= 1 ? null : { sx: lerp(p.sx, 1, u), sy: lerp(p.sy, 1, u) };
}
// ages of the droplets this drop has let go (each leaves at the end of the stretch)
function dripFalls(st, k) {
  const out = [];
  if (!st.F.motion) return out;
  for (const h of spawnHovers(st)) {
    for (let n = 0; ; n++) {
      const t0 = h.from + DRIP.delay[k] + n * DRIP.period + DRIP.stretch;
      if (t0 >= Math.min(st.T, h.to)) break;
      if (st.T - t0 < DRIP.fall) out.push(st.T - t0);
    }
  }
  return out;
}
function drawDripFalls(st) {
  for (const k of [5, 6]) {
    const b = part("SpawnBtn.Blob.Bubble" + k);
    const tip = b.ay - b.h / 2 + b.h * 1.6; // the stretched drop's tip
    for (const age of dripFalls(st, k)) {
      const y = tip - b.h * 0.22 + 30 * age + 0.5 * 1100 * age * age;
      const a = 1 - clamp((age - 0.32) / 0.3, 0, 1);
      const w = b.w * 0.6, h = b.h * 0.62 * (1 + 0.25 * clamp(age / 0.2, 0, 1));
      img(b.art, b.ax - w / 2, y - h / 2, w, h, a);
    }
  }
}

// ---------------------------------------------------------------------------------------------- poses
function blank() { return { s: 1, sx: 1, sy: 1, r: 0, a: 1, dx: 0, dy: 0 }; }
function btnOf(path) { const m = /^Hotbar\.Categories\.(\w+Btn)/.exec(path); return m ? m[1] : null; }

function poseOf(p, st) {
  const P = blank();
  const T = st.T, F = st.F, path = p.path;
  // ---- before: the import as it is (UiFx defaults only)
  if (!F.motion) {
    const b = btnOf(path);
    const target = b && path === BTN(b) ? path : (path === "SpawnBtn" ? path : (/AddBtn$/.test(path) ? path : null));
    if (target) {
      const h = hoverAmount(st.hovers, target, T) + hoverAmount(st.selects, target, T);
      P.s *= 1 + 0.04 * Math.min(1, h);
      const pr = lastEvent(st.presses, target, T);
      if (pr && T - pr.t < 0.2) P.s *= lerp(0.95, 1, smooth(clamp((T - pr.t) / 0.2, 0, 1)));
      if (pr && pr.soon) P.r += wobble(T - pr.t, 6, 3, 7);
    }
    if (path === "SpawnBtn" && st.exitAt !== null) dryInto(P, T, st.exitAt + 0.2);
    if (st.exitAt !== null && /^(Hotbar|Currency|Players)$/.test(path)) dryInto(P, T, st.exitAt + 0.05);
    return P;
  }
  const O = st.openAt, Q = st.quickAt, X = st.exitAt;
  // ---- whole sections: quick return and exit
  const top = path.split(".")[0];
  if (path === top) {
    if (Q !== null) {
      const delay = { Hotbar: 0, SpawnBtn: 0.04, Currency: 0.07, Players: 0.09 }[top] || 0;
      const u = clamp((T - Q - delay) / 0.26, 0, 1);
      P.s *= lerp(0.88, 1, outBack(u, 2)); P.a *= T < Q + delay ? 0 : smooth(clamp(u * 1.6, 0, 1));
    }
    if (X !== null) {
      const at = { Hotbar: 0.1, Currency: 0.16, Players: 0.16, SpawnBtn: 0.32 }[top];
      const u = clamp((T - X - at) / 0.5, 0, 1);
      dryInto(P, T, X + at);
      if (top === "Hotbar") P.dy += 36 * outCubic(u);
      if (top === "Currency") P.dx -= 36 * outCubic(u);
      if (top === "Players") P.dx += 36 * outCubic(u);
    }
  }
  // ---- SPAWN
  if (path.startsWith("SpawnBtn")) return spawnPose(p, st, P);
  // ---- hotbar
  if (path === "Hotbar.Plate" && O !== null) {
    landInto(P, T, O + 0.04, Kit.Presets.Panel, 1);
    P.r = 0;
    P.dy += slideIn(T, O + 0.04, 50);
  }
  const b = btnOf(path);
  if (b) return buttonPose(p, st, P, b);
  // ---- currency
  if (path.startsWith("Currency.")) return currencyPose(p, st, P);
  // ---- players heading (rows are drawn from the state, see drawPlayers)
  if (path === "Players.Heading" && O !== null) { landInto(P, T, O + 0.62, Kit.Presets.Panel); P.r = 0; P.dx += slideIn(T, O + 0.62, 60); }
  if (path === "Players.Heading.Trophy" && O !== null) landInto(P, T, O + 0.86, Kit.Presets.Dot);
  return P;
}

function spawnPose(p, st, P) {
  const T = st.T, O = st.openAt, path = p.path;
  const s0 = O === null ? null : O + 0.46;
  const ready = st.spawn.state === "ready";
  const settled = s0 === null ? -1e9 : s0 + Kit.landEnd(Kit.Presets.Splat);
  const idleOn = ready && st.exitAt === null && (st.F.motion);
  const idleW = idleOn ? clamp((T - Math.max(settled, st.quickAt === null ? -1e9 : st.quickAt + 0.3)) / 0.6, 0, 1) : 0;
  const h = hoverAmount(st.hovers, "SpawnBtn", T) + hoverAmount(st.selects, "SpawnBtn", T);
  const press = lastEvent(st.presses, "SpawnBtn", T);
  if (path === "SpawnBtn") {
    P.s *= 1 + 0.06 * h;
    if (press) P.s *= Kit.press((T - press.t) * Kit.TimeScale);
    return P;
  }
  if (path === "SpawnBtn.Blob") {
    landInto(P, T, s0, Kit.Presets.Splat, 1);
    // idle breathing: a slow jelly squish (x and y in opposite phase)
    const br = 0.016 * idleW * Math.sin(2 * Math.PI * T / 2.2);
    P.sx *= 1 + br; P.sy *= 1 - br;
    // hover: one damped jelly wobble as the pointer arrives
    const age = hoverEnterAge(st.hovers, "SpawnBtn", T) ?? hoverEnterAge(st.selects, "SpawnBtn", T);
    if (age !== null) { const w = wobble(age, 0.06, 2.6, 6); P.sx *= 1 + w; P.sy *= 1 - w; }
    return P;
  }
  const m = /Bubble(\d)$/.exec(path);
  if (m) {
    const k = +m[1];
    landInto(P, T, s0 === null ? null : s0 + 0.34 + 0.06 * k, Kit.Presets.Dot);
    // idle bob, each bubble on its own clock; hover pushes them out from the jelly's centre
    const per = 1.7 + 0.27 * k, ph = k * 1.3;
    const under = k === 5 || k === 6; // the two drops hanging under SPAWN
    const bob = idleW * (under ? 1 - clamp(h, 0, 1) : 1);
    P.dy += 3.2 * bob * Math.sin(2 * Math.PI * T / per + ph);
    P.dx += 1.2 * bob * Math.cos(2 * Math.PI * T / (per * 1.3) + ph);
    if (under) {
      const d = dripPose(st, k);
      if (d) { P.sx *= d.sx; P.sy *= d.sy; P.dy += p.h * (d.sy - 1) / 2; } // top stays put: it hangs from the jelly
      return P;
    }
    const c = part("SpawnBtn.Blob");
    const vx = p.ax - c.ax, vy = p.ay - c.ay, len = Math.hypot(vx, vy) || 1;
    P.dx += (vx / len) * 7 * h; P.dy += (vy / len) * 7 * h;
    return P;
  }
  if (path === "SpawnBtn.Blob.Swirls") {
    P.dx += 2.2 * idleW * Math.sin(2 * Math.PI * T / 5.3);
    P.dy += 1.2 * idleW * Math.cos(2 * Math.PI * T / 4.1);
    return P;
  }
  if (path === "SpawnBtn.Title") {
    landInto(P, T, s0 === null ? null : s0 + 0.4, Kit.Presets.Stamp);
    if (st.spawn.changedAt > -1e8) { const l = Kit.land((T - st.spawn.changedAt) * Kit.TimeScale, Kit.Presets.Stamp); P.s *= l.s; }
    return P;
  }
  return P;
}

function buttonPose(p, st, P, b) {
  const T = st.T, O = st.openAt, path = p.path, root = BTN(b);
  const b0 = O === null ? null : O + BTN_START[b];
  const h = hoverAmount(st.hovers, root, T) + hoverAmount(st.selects, root, T);
  if (path === root) {
    P.s *= 1 + 0.10 * h; P.dy -= 8 * Math.min(h, 1.1);
    const pr = lastEvent(st.presses, root, T);
    if (pr) {
      P.s *= Kit.press((T - pr.t) * Kit.TimeScale);
      if (pr.soon) P.r += wobble(T - pr.t, 7, 3.2, 7);
    }
    if (st.exitAt !== null) {
      const at = st.exitAt + 0.04 + 0.04 * Math.abs(BUTTONS.indexOf(b) - 2);
      dryInto(P, T, at);
    }
    return P;
  }
  const vote = b === "GamemodesBtn" && st.vote && T >= st.vote.at ? st.vote : null;
  if (path === root + ".Blob") {
    landInto(P, T, b0, Kit.Presets.Splat, BTN_SIGN[b]);
    if (vote) { const br = 0.02 * clamp((T - vote.at) / 0.6, 0, 1) * Math.sin(2 * Math.PI * T / 1.6); P.sx *= 1 + br; P.sy *= 1 - br; }
    const age = hoverEnterAge(st.hovers, root, T) ?? hoverEnterAge(st.selects, root, T);
    if (age !== null) { const w = wobble(age, 0.07, 2.6, 6); P.sx *= 1 + w; P.sy *= 1 - w; }
    return P;
  }
  const m = /\.Blob\.Bubble(\d)$/.exec(path);
  if (m) {
    const k = +m[1];
    landInto(P, T, b0 === null ? null : b0 + 0.3 + 0.05 * k, Kit.Presets.Dot);
    const c = part(root + ".Blob");
    const vx = p.ax - c.ax, vy = p.ay - c.ay, len = Math.hypot(vx, vy) || 1;
    P.dx += (vx / len) * 5 * h; P.dy += (vy / len) * 5 * h;
    if (h > 0.01) P.dy += 2 * Math.min(h, 1) * Math.sin(2 * Math.PI * T / (1.1 + 0.2 * k) + k);
    return P;
  }
  if (path === root + ".Icon") {
    landInto(P, T, b0 === null ? null : b0 + 0.18, Kit.Presets.Dot);
    if (b0 !== null) P.dy += hop((T - b0 - 0.18) / Kit.TimeScale * 2.2, 8, 0.35);
    const age = hoverEnterAge(st.hovers, root, T) ?? hoverEnterAge(st.selects, root, T);
    if (age !== null) P.r += wobble(age, -7, 2, 5);
    P.s *= 1 + 0.04 * Math.min(h, 1);
    return P;
  }
  if (path === root + ".Title") {
    landInto(P, T, b0 === null ? null : b0 + 0.3, Kit.Presets.Stamp);
    if (vote) P.dy += hop(T - vote.at, 14, 0.4); // today's VOTE hop
    return P;
  }
  if (vote && path === root + ".Badge") { landInto(P, T, vote.at, Kit.Presets.Dot); return P; }
  if (vote && path === root + ".Badge.Count") {
    const secAge = (T - vote.at) - Math.floor(T - vote.at);
    const l = Kit.land(secAge * 2, Kit.Presets.Stamp); P.s *= l.s; // the seconds stamp, like the match countdown
    return P;
  }
  if (path === root + ".Badge") {
    landInto(P, T, b0 === null ? null : b0 + 0.62, Kit.Presets.Dot);
    const bd = st.badges[b];
    if (bd.changedAt > -1e8) {
      const age = T - bd.changedAt;
      if (bd.count === 0) dryInto(P, T, bd.changedAt);
      else if (bd.from === 0) landInto(P, T, bd.changedAt, Kit.Presets.Dot);
      else P.s *= Kit.punch(age, 1.22);
    } else if (bd.count === 0) P.a = 0;
    // idle nudge: one small pop at a time (attention without noise)
    for (const n of st.nudges) if (n.btn === b && T >= n.t) P.s *= Kit.punch(T - n.t, 1.16);
    return P;
  }
  if (path === root + ".Badge.Count") {
    const bd = st.badges[b];
    if (bd.changedAt > -1e8 && bd.count > 0 && bd.from > 0) { const l = Kit.land(T - bd.changedAt, Kit.Presets.Stamp); P.s *= l.s; }
    return P;
  }
  return P;
}

function currencyPose(p, st, P) {
  const T = st.T, O = st.openAt, path = p.path;
  const row = /^Currency\.(Gems|Coins)/.exec(path);
  if (!row) return P;
  const c0 = O === null ? null : O + 0.56 + (row[1] === "Coins" ? 0.1 : 0);
  const base = "Currency." + row[1];
  if (path === base) {
    if (c0 !== null) { landInto(P, T, c0, Kit.Presets.Panel); P.r = 0; P.dx += slideIn(T, c0, -60); }
    const ev = row[1] === "Coins" ? st.coins.changedAt : -1e9;
    if (ev > -1e8) P.s *= Kit.punch(T - ev - 0.1, 1.06);
    return P;
  }
  if (path === base + ".Icon") {
    landInto(P, T, c0 === null ? null : c0 + 0.2, Kit.Presets.Dot);
    // the coin spins as coins arrive (a flip, three turns in 0.7 s)
    if (row[1] === "Coins" && st.coins.changedAt > -1e8) {
      const u = clamp((T - st.coins.changedAt) / 0.7, 0, 1);
      if (u > 0 && u < 1) P.sx *= Math.max(0.08, Math.abs(Math.cos(Math.PI * 3 * outCubic(u))));
    }
    return P;
  }
  if (path === base + ".Counter") { landInto(P, T, c0 === null ? null : c0 + 0.28, Kit.Presets.Stamp); return P; }
  if (path === base + ".AddBtn") {
    landInto(P, T, c0 === null ? null : c0 + 0.34, Kit.Presets.Dot);
    const h = hoverAmount(st.hovers, path, T) + hoverAmount(st.selects, path, T);
    P.s *= 1 + 0.12 * h;
    const pr = lastEvent(st.presses, path, T);
    if (pr) { P.s *= Kit.press((T - pr.t) * Kit.TimeScale); if (pr.soon) P.r += wobble(T - pr.t, 8, 3.2, 7); }
    return P;
  }
  if (path === base + ".AddBtn.Icon") {
    const age = hoverEnterAge(st.hovers, base + ".AddBtn", T);
    if (age !== null) P.r += 90 * outBack(clamp(age / 0.3, 0, 1));
    return P;
  }
  return P;
}

// ---------------------------------------------------------------------------------------------- drawing parts
function partBox(p) { return [p.ax - p.w / 2, p.ay - p.h / 2, p.w, p.h]; }
function gradFill(g, x, y, w, h) {
  const th = g.rot * Math.PI / 180, dx = Math.cos(th), dy = Math.sin(th);
  const L = Math.abs(w / 2 * dx) + Math.abs(h / 2 * dy);
  const cx = x + w / 2, cy = y + h / 2;
  const gr = ctx.createLinearGradient(cx - dx * L, cy - dy * L, cx + dx * L, cy + dy * L);
  for (const k of g.keys) gr.addColorStop(clamp(k[0], 0, 1), rgba([k[1], k[2], k[3]], 1 - k[4]));
  return gr;
}
function drawNative(p) {
  const [x, y, w, h] = partBox(p);
  const r = p.corner ? (p.corner < 0 ? Math.min(w, h) / 2 : Math.min(p.corner, w / 2, h / 2)) : 0;
  const st = p.stroke;
  const outer = st && st[5] === "O" ? st[4] : 0;
  if (p.shadows) {
    for (const s of p.shadows) {
      if (s[8] === 1) continue;
      const sp = s[3] + outer;
      rr(x - sp + s[0], y - sp + s[1], w + 2 * sp, h + 2 * sp, r + sp);
      ctx.fillStyle = rgba([s[4], s[5], s[6]], 1 - s[7]);
      ctx.fill();
    }
  }
  if (p.bg || p.grad) {
    rr(x, y, w, h, r);
    if (p.grad) ctx.fillStyle = gradFill(p.grad, x, y, w, h);
    else ctx.fillStyle = rgba([p.bg[0], p.bg[1], p.bg[2]], 1 - p.bg[3]);
    ctx.fill();
  }
  if (st) {
    const t = st[4], off = st[5] === "O" ? t / 2 : st[5] === "I" ? -t / 2 : 0;
    rr(x - off, y - off, w + 2 * off, h + 2 * off, Math.max(0, r + off));
    ctx.lineWidth = t;
    ctx.strokeStyle = rgba([st[0], st[1], st[2]], 1 - st[3]);
    ctx.stroke();
  }
}
function drawImagePart(p, pose) {
  const [x, y, w, h] = partBox(p);
  const a = 1 - (p.imgT || 0);
  if (p.corner) { ctx.save(); rr(x, y, w, h, Math.min(p.corner, w / 2, h / 2)); ctx.clip(); }
  if (pose.filter) { ctx.save(); ctx.filter = pose.filter; }
  img(p.art, x, y, w, h, a);
  if (pose.filter) ctx.restore();
  if (pose.shine) drawShine(pose.shine.T, pose.shine, IMG[p.art], x, y, w, h);
  if (p.corner) ctx.restore();
}
function truncate(str, em, w) {
  if (textWidth(str, em) <= w) return str;
  let s = str;
  while (s.length > 1 && textWidth(s + "…", em) > w) s = s.slice(0, -1);
  return s + "…";
}
function drawTextPart(p, pose, str) {
  const [x, y, w, h] = partBox(p);
  if (str === undefined) str = p.t;
  const o = {
    align: p.align === "L" ? "left" : p.align === "R" ? "right" : "center",
    color: pose.color || (p.color ? [p.color[0], p.color[1], p.color[2]] : WHITE),
  };
  if (p.tstroke) { o.stroke = p.tstroke[4]; o.strokeColor = [p.tstroke[0], p.tstroke[1], p.tstroke[2]]; }
  if (p.tshadow) o.shadow = p.tshadow[1];
  if (pose.fixedEm) { o.em = pose.fixedEm; str = truncate(str, o.em, w); }
  text(str, x, y, w, h, o);
}

// draws a part and its children; `over` can replace texts, poses, skip parts or add per-part effects
function drawTree(p, st, over = {}) {
  if (over.skip && over.skip(p)) return;
  const pose = Object.assign(poseOf(p, st), over.pose ? over.pose(p) : {});
  if (pose.a <= 0.002 || pose.s <= 0.002) return;
  ctx.save();
  const cx = p.ax + pose.dx, cy = p.ay + pose.dy;
  ctx.translate(cx, cy);
  if (pose.r) ctx.rotate(pose.r * Math.PI / 180);
  const sx = pose.s * pose.sx, sy = pose.s * pose.sy;
  if (sx !== 1 || sy !== 1) ctx.scale(sx, sy);
  ctx.translate(-p.ax, -p.ay);
  ctx.globalAlpha *= pose.a;
  if (over.before) over.before(p, pose);
  if (p.k === "T") drawTextPart(p, pose, over.text ? over.text(p) : undefined);
  else if (p.k === "L") drawImagePart(p, pose);
  else drawNative(p);
  if (over.after) over.after(p, pose);
  if (p.clip) { const [x, y, w, h] = partBox(p); rr(x, y, w, h, Math.min(p.corner || 0, w / 2, h / 2)); ctx.clip(); }
  for (const c of KIDS.get(p.i) || []) drawTree(c, st, over);
  ctx.restore();
}

// like a Roblox part with AnchorPoint 0.5: offset, turn and scale about (cx, cy), then fade
function withPose(cx, cy, P, fn) {
  const a = P.a === undefined ? 1 : P.a;
  if (a <= 0.002) return;
  ctx.save();
  ctx.translate(cx + (P.dx || 0), cy + (P.dy || 0));
  if (P.r) ctx.rotate(P.r * Math.PI / 180);
  const s = P.s === undefined ? 1 : P.s;
  ctx.scale(s * (P.sx || 1), s * (P.sy || 1));
  ctx.translate(-cx, -cy);
  ctx.globalAlpha *= a;
  fn();
  ctx.restore();
}

// ---------------------------------------------------------------------------------------------- sections
function fmtNum(n) { return Math.round(n).toLocaleString("en-US"); }
function coinValue(st) {
  const c = st.coins;
  if (c.changedAt < -1e8) return c.value;
  const u = clamp((st.T - c.changedAt - 0.1) / 0.6, 0, 1);
  return lerp(c.from, c.value, outCubic(u));
}
function spawnTitle(st) { return st.spawn.state === "spawning" ? "SPAWNING..." : "SPAWN"; } // SPAWN can always be pressed

function drawSpawn(st) {
  const F = st.F, T = st.T;
  const shine = spawnShine(st);
  drawTree(part("SpawnBtn"), st, {
    text: (p) => (p.path === "SpawnBtn.Title" ? spawnTitle(st) : undefined),
    pose: (p) => {
      const o = {};
      if (p.path === "SpawnBtn.Title" && F.motion) {
        const h = Math.min(1, hoverAmount(st.hovers, "SpawnBtn", T) + hoverAmount(st.selects, "SpawnBtn", T));
        if (h > 0) o.color = mix(WHITE, YELLOW, h);
      }
      if (shine && p.path === "SpawnBtn.Blob.Body") o.shine = shine;
      return o;
    },
    before: (p) => {
      // ink bursting behind the jelly: on landing and on press
      if (p.path !== "SpawnBtn.Blob") return;
      for (const b of st.bursts) if (b.at === "SpawnBtn") drawBurst(T, b);
    },
    after: (p) => { if (p.path === "SpawnBtn.Blob") drawDripFalls(st); },
  });
  // SPAWN's key hint (plan R1): a keycap stuck on the jelly's top-right, part of SpawnBtn (it doesn't breathe)
  if (F.keycap && st.spawn.state === "ready" && st.device !== "touch") { // touch: you tap SPAWN itself
    const P = poseOf(part("SpawnBtn"), st);
    const kp = { s: 1, a: 1 };
    if (st.openAt !== null) { const l = Kit.land(T - (st.openAt + 1.05), Kit.Presets.Dot); kp.s = l.s; kp.a = T < st.openAt + 1.05 ? 0 : l.a; }
    const kpr = lastEvent(st.keys, "F", T);
    const press = kpr && T - kpr.t < 0.22 ? (T - kpr.t < 0.08 ? 1 : 1 - (T - kpr.t - 0.08) / 0.14) : 0;
    const c = part("SpawnBtn");
    withPose(c.ax, c.ay, P, () => {
      around(KEYCAP.cx, KEYCAP.cy, kp.s, -8, kp.a, () => {
        if (st.device === "gamepad") gamepadCap(KEYCAP.cx, KEYCAP.cy, 25, "X");
        else keycap(KEYCAP.cx - KEYCAP.w / 2, KEYCAP.cy - KEYCAP.h / 2, KEYCAP.w, KEYCAP.h, "F", { press, shadowDy: 4 });
      });
    });
  }
}
function gamepadCap(cx, cy, r, label) {
  ctx.beginPath(); ctx.arc(cx, cy + 3, r + 3, 0, Math.PI * 2); ctx.fillStyle = rgba([93, 86, 126]); ctx.fill();
  ctx.beginPath(); ctx.arc(cx, cy, r + 3, 0, Math.PI * 2); ctx.fillStyle = rgba(OUTLINE); ctx.fill();
  ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2); ctx.fillStyle = vgrad(cy - r, cy + r, [[0, [80, 132, 255]], [1, [36, 82, 214]]]); ctx.fill();
  text(label, cx - r, cy - r * 0.62, 2 * r, r * 1.24, { color: WHITE, stroke: 2, align: "center" });
}
function spawnShine(st) {
  // today's SPAWN shine (LobbyScreen.SpawnShine: a 0.8 s pass every 2 s while SPAWN can be pressed)
  const T = st.T;
  if (st.spawn.state !== "ready" || st.exitAt !== null) return null;
  const O = st.openAt === null ? -1e9 : st.openAt + 1.6;
  const from = Math.max(O, st.quickAt === null ? -1e9 : st.quickAt + 0.5, st.shineFrom);
  if (T < from) return null;
  const k = Math.floor((T - from) / 2);
  return { t0: from + 2 * k, dur: 0.8, width: 0.12, strength: 0.55, T };
}

function drawHotbar(st) {
  const T = st.T, F = st.F;
  drawTree(part("Hotbar"), st, {
    text: (p) => {
      const b = btnOf(p.path);
      const vote = b === "GamemodesBtn" && st.vote && T >= st.vote.at ? st.vote : null;
      if (vote && p.path.endsWith(".Badge.Count")) return String(Math.max(0, Math.ceil(vote.secs - (T - vote.at))));
      if (vote && p.path === BTN(b) + ".Title") return "Vote";
      if (b && p.path.endsWith(".Badge.Count")) { const n = st.badges[b].count || st.badges[b].from; return n > 9 ? "9+" : String(n); }
      return undefined;
    },
    pose: (p) => {
      const b = btnOf(p.path), o = {};
      if (!b) return o;
      if (p.path === BTN(b) + ".Title" && F.motion) {
        const h = Math.min(1, hoverAmount(st.hovers, BTN(b), T) + hoverAmount(st.selects, BTN(b), T));
        if (h > 0) o.color = mix(WHITE, YELLOW, h);
      }
      if (p.path === BTN(b) + ".Blob.Body" && F.motion) {
        const age = hoverEnterAge(st.hovers, BTN(b), T) ?? hoverEnterAge(st.selects, BTN(b), T);
        if (age !== null && age < 0.55) o.shine = { t0: T - age, dur: 0.55, width: 0.18, strength: 0.6, T };
      }
      return o;
    },
    before: (p) => {
      const b = btnOf(p.path);
      if (b && p.path === BTN(b) + ".Blob") for (const bu of st.bursts) if (bu.at === b) drawBurst(T, bu);
    },
  });
}

function drawCurrency(st) {
  const T = st.T;
  drawTree(part("Currency"), st, {
    text: (p) => (p.path === "Currency.Coins.Counter" ? fmtNum(coinValue(st)) : undefined),
    pose: (p) => {
      const o = {};
      // the coin bar's rim flashes gold-white as coins arrive
      if (p.path === "Currency.Coins.Bar.Outline" && st.coins.changedAt > -1e8) {
        const u = clamp((T - st.coins.changedAt) / 0.6, 0, 1);
        if (u > 0 && u < 1) o.flash = 1 - u;
      }
      if (/AddBtn\.Shine$/.test(p.path) && st.F.motion) {
        const which = p.path.includes("Gems") ? 0 : 4;
        const from = (st.openAt === null ? -1e9 : st.openAt + 2.5) + which;
        if (T >= from && st.exitAt === null) { const k = Math.floor((T - from) / 8); o.addShine = { t0: from + 8 * k, dur: 0.6 }; }
      }
      return o;
    },
    after: (p, pose) => {
      if (pose.flash) { const [x, y, w, h] = partBox(p); rr(x - 2, y - 2, w + 4, h + 4, 27); ctx.lineWidth = 3; ctx.strokeStyle = rgba([255, 246, 196], 0.9 * pose.flash); ctx.stroke(); }
      if (pose.addShine) {
        const s = pose.addShine, age = T - s.t0;
        if (age >= 0 && age <= s.dur) {
          const [x, y, w, h] = partBox(p);
          ctx.save(); rr(x, y, w, h, 12); ctx.clip();
          const u = inOutSine(age / s.dur), cx = lerp(x - 30, x + w + 30, u);
          const g = ctx.createLinearGradient(cx - 14, y, cx + 14, y + h * 0.4);
          g.addColorStop(0, "rgba(255,255,255,0)"); g.addColorStop(0.5, "rgba(255,255,255,0.75)"); g.addColorStop(1, "rgba(255,255,255,0)");
          ctx.fillStyle = g; ctx.fillRect(x, y, w, h); ctx.restore();
        }
      }
    },
  });
}

function drawPlayers(st) {
  const T = st.T, F = st.F, O = st.openAt;
  drawTree(part("Players"), st, { skip: (p) => /^Players\.Row\d/.test(p.path) });
  const sec = poseOf(part("Players"), st);
  const pc = part("Players");
  withPose(pc.ax, pc.ay, sec, () => {
    // a row moving up is drawn last and steps out to the left while it passes the others, so their texts never merge
    const moving = (r) => r.slotAt > -1e8 && T >= r.slotAt && T - r.slotAt < 0.35 && r.slot < r.slotFrom;
    const order = st.players.slice().sort((a, b) => (moving(a) ? 1 : 0) - (moving(b) ? 1 : 0));
    for (const row of order) {
      if (row.slot >= st.maxRows) continue;
      const u = row.slotAt > -1e8 ? outCubic(clamp((T - row.slotAt) / 0.35, 0, 1)) : 1;
      const y = lerp(rowY(row.slotFrom), rowY(row.slot), u);
      let dx = 0, a = 1, s = 1;
      if (F.motion && moving(row)) { dx -= 22 * Math.sin(Math.PI * u); s *= 1 + 0.04 * Math.sin(Math.PI * u); }
      if (!F.motion && row.slotAt > -1e8 && T >= row.slotAt) { /* today: rows jump to their slot */ }
      if (F.motion && O !== null) {
        const t0 = O + 0.72 + 0.06 * row.slot;
        dx = T < t0 ? 420 : springX(T - t0, 420, 0, 9); a = T < t0 ? 0 : clamp((T - t0) / 0.15, 0, 1);
      }
      if (F.motion && row.joinAt > -1e8) { dx = T < row.joinAt ? 420 : springX(T - row.joinAt, 420, 0, 9); a *= T < row.joinAt ? 0 : clamp((T - row.joinAt) / 0.15, 0, 1); }
      if (row.leaveAt > -1e8 && T >= row.leaveAt) { if (!F.motion) continue; const d = Kit.dry(T - row.leaveAt); s *= d.s; a *= d.a; }
      if (row.joinAt > -1e8 && !F.motion && T < row.joinAt) continue;
      if (a <= 0.002) continue;
      const scoreAge = row.scoreAt > -1e8 ? T - row.scoreAt : null;
      const flash = F.motion && ((scoreAge !== null && scoreAge < 0.5) || (row.joinAt > -1e8 && T - row.joinAt < 0.6 && T >= row.joinAt))
        ? 1 - clamp(((scoreAge !== null && scoreAge < 0.5) ? scoreAge : T - row.joinAt) / 0.5, 0, 1) : 0;
      const you = F.youRow && row.you;
      withPose(ROW0.ax, y, { s: s * (F.motion && scoreAge !== null ? Kit.punch(scoreAge, 1.04) : 1), a, dx }, () => {
        ctx.translate(0, y - ROW0.ay);
        drawTree(ROW0, st, {
          text: (p) => (p.n === "PlayerName" ? row.name : p.n === "Score" ? String(row.score) : undefined),
          pose: (p) => {
            const o = blank();
            if (p.n === "PlayerName" || p.n === "Score") {
              if (you) o.color = YELLOW;
              if (F.fixedNames) o.fixedEm = 23.1 / 1.21;
            }
            if (p.n === "Score" && F.motion && scoreAge !== null) { const l = Kit.land(scoreAge, Kit.Presets.Stamp); o.s = l.s; }
            return o;
          },
          after: (p) => {
            if (p.n !== "Plate") return;
            const [x, yy, w, h] = partBox(p);
            if (you) { rr(x + 1, yy + 1, w - 2, h - 2, 5); ctx.lineWidth = 2; ctx.strokeStyle = rgba(WHITE, 0.85); ctx.stroke(); }
            if (flash > 0) { rr(x, yy, w, h, 5); ctx.fillStyle = rgba(WHITE, 0.35 * flash); ctx.fill(); }
          },
        });
      });
    }
  });
}

function drawGear(st) {
  const g = st.F.gear === "today" ? GEAR_TODAY : GEAR_PLAN;
  const T = st.T;
  let s = g.k, a = 1, r = 0, dx = 0;
  if (st.F.motion) {
    if (st.openAt !== null) { const l = Kit.land(T - (st.openAt + 0.8), Kit.Presets.Dot); s *= l.s; a = T < st.openAt + 0.8 ? 0 : l.a; }
    if (st.quickAt !== null) { const u = clamp((T - st.quickAt - 0.1) / 0.26, 0, 1); s *= lerp(0.88, 1, outBack(u, 2)); a *= smooth(clamp(u * 1.6, 0, 1)); }
    if (st.exitAt !== null && T > st.exitAt + 0.16) { const d = Kit.dry(T - st.exitAt - 0.16); s *= d.s; a *= d.a; }
  } else if (st.exitAt !== null && T > st.exitAt + 0.05) { const d = Kit.dry(T - st.exitAt - 0.05); s *= d.s; a *= d.a; }
  around(g.cx, g.cy, s, r, a, () => {
    const w = g.w, h = g.h;
    img("gear_drip", g.cx + 0.148 * w - 0.661 * w / 2, g.cy + 0.343 * h - 0.703 * h / 2, 0.661 * w, 0.703 * h);
    img("gear_face", g.cx - 0.004 * w - 1.427 * w / 2, g.cy + 0.023 * h - 1.437 * h / 2, 1.427 * w, 1.437 * h);
    ctx.save();
    ctx.font = `${0.62 * h * 0.82}px "Apple Symbols", "Segoe UI Symbol", sans-serif`;
    ctx.textAlign = "center"; ctx.textBaseline = "middle";
    ctx.lineWidth = 5; ctx.strokeStyle = rgba(OUTLINE); ctx.strokeText("⚙", g.cx, g.cy - 0.04 * h);
    ctx.fillStyle = "#fff"; ctx.fillText("⚙", g.cx, g.cy - 0.04 * h);
    ctx.restore();
  });
}

function drawNotice(st) {
  const n = st.notice;
  if (!n || st.T < n.t) return;
  const age = st.T - n.t;
  let s = 1, a = 1;
  if (st.F.motion) { const l = Kit.land(age * Kit.TimeScale, Kit.Presets.Panel); s = l.s; a = l.a; } else a = clamp(age / 0.15, 0, 1);
  if (age > 1.9) { const d = Kit.dry((age - 1.9) * 2); s *= d.s; a *= d.a; }
  if (a <= 0.002) return;
  ctx.save();
  ctx.font = `30px ${FONT}`;
  const w = ctx.measureText(n.text).width + 56, h = 52, x = 960 - w / 2, y = NOTICE_Y - h / 2;
  ctx.restore();
  around(960, NOTICE_Y, s, 0, a, () => {
    panel(x, y, w, h, { stroke: { w: 3 }, fill: vgrad(y, y + h, [[0, [25, 20, 48]], [1, [11, 8, 22]]]), inner: { w: 2, inset: 2, a: 0.25 } });
    text(n.text, x, y + 9, w, 34, { stroke: 2.4, align: "center" });
  });
}

function drawScrim(st) {
  if (!st.F.scrim) return;
  let a = 1;
  if (st.F.motion) {
    if (st.openAt !== null) a *= clamp((st.T - st.openAt) / 0.5, 0, 1);
    if (st.quickAt !== null) a *= clamp((st.T - st.quickAt) / 0.3, 0, 1);
    if (st.exitAt !== null) a *= 1 - clamp((st.T - st.exitAt - 0.3) / 0.6, 0, 1);
  }
  if (a <= 0) return;
  // plan R6: a soft dark fade under the bottom row (nothing above y 760, 32 % at the bottom edge)
  const g = ctx.createLinearGradient(0, 760, 0, 1080);
  g.addColorStop(0, "rgba(10,7,18,0)"); g.addColorStop(1, `rgba(10,7,18,${0.32 * a})`);
  ctx.fillStyle = g; ctx.fillRect(0, 760, 1920, 320);
}

function drawLobbyHud(st) {
  drawScrim(st);
  drawSpawn(st);
  drawPlayers(st);
  drawCurrency(st);
  drawHotbar(st);
  drawGear(st);
  drawNotice(st);
  for (const sp of st.sprays) drawSpray(st.T, sp);
}
