// scenes.js — the weapon_inspect plan videos (2026-11-10). Each scene is a pure function of time: the sim steps at
// 1/240 s from 0, the inspect state lives in weapons/index.js, the HUD in hud/index.js. Captions name PLAN.md items.
import * as E from "../engine/engine.js";
import * as M from "../mk.js";
import * as W from "../weapons/index.js";
import * as HUD from "../hud/index.js";

const SPOT = { pos: [0, 0, -70], yaw: 180 };
const sway = (t) => [180 + 1.6 * Math.sin(t * 0.31), -2 + 0.8 * Math.sin(t * 0.23 + 1)];
const smooth = (u) => { u = Math.max(0, Math.min(1, u)); return u * u * (3 - 2 * u); };
const base = { spawn: SPOT, readout: false, keys: false };

// ---------------------------------------------------------------- overlay helpers
function keysStrip(g, s, list, x = 700, y = 1004) { // which physical inputs are down (video aid, not part of the HUD)
  g.save(); let cx = x;
  for (const [label, down, w = 56] of list) { M.keycap(g, label, cx + w / 2, y, { size: w, pressed: down ? 1 : 0, alpha: 0.95 }); cx += w + 12; }
  g.restore();
}
function badge(g, txt, x, y, col = "#ffcf3a") {
  g.save(); g.font = `24px ${M.FONT}`; const w = g.measureText(txt).width + 36; M.panel(g, x, y, w, 44, { r: 22, fill: "rgba(12,14,30,0.86)", line: M.hexA(col, 0.7), lw: 2.5 });
  M.text(g, txt, x + w / 2, y + 23, { size: 24, color: col }); g.restore(); return w;
}
// the inspect's own timeline: beat ticks, a playhead, the beat's name
const BEAT_NAMES = { Lift: "Lift", LeftSide: "Left side", LeftLook: "A slow look", Top: "Top", Turn: "Turn round", RightSide: "Right side", RightLook: "A slow look", Under: "Underside", Spin: "Finger spin", Catch: "Catch", Return: "Back to the hip", Settle: "Settle" };
function beatBar(g, s, x = 660, y = 232, w = 600) {
  const info = W.inspectInfo(s); if (!info.active || info.style === "today") return;
  const P = info.preset; g.save();
  M.panel(g, x - 18, y - 46, w + 36, 78, { r: 16, fill: "rgba(12,14,30,0.78)", line: "rgba(255,255,255,0.18)", lw: 2 });
  g.fillStyle = "rgba(255,255,255,0.22)"; M.rrect(g, x, y, w, 8, 4); g.fill();
  g.fillStyle = "#ff6fd1"; M.rrect(g, x, y, w * (info.t / P.duration), 8, 4); g.fill();
  for (const [n, at] of Object.entries(P.beats)) { if (n === "Lift" || n === "Settle") continue; const bx = x + w * at / P.duration; g.fillStyle = "rgba(255,255,255,0.75)"; g.fillRect(bx - 1.5, y - 6, 3, 20); }
  M.text(g, BEAT_NAMES[info.beat] || info.beat, x, y - 24, { size: 24, align: "left" });
  M.text(g, `${info.t.toFixed(2)} / ${P.duration.toFixed(1)} s` + (info.holding ? "  ·  HOLDING" : ""), x + w, y - 24, { size: 20, align: "right", color: info.holding ? "#ffcf3a" : "rgba(255,255,255,0.75)", font: M.BODY, weight: 700 });
  g.restore();
}
// how fast the gun turns (deg/s): the plan's smoothness proof
const curve = (f, dur, n = 240) => Array.from({ length: n + 1 }, (_, i) => f((dur * i) / n));
let todayCurve = null, newCurve = null;
function speedGraph(g, s, x = 28, y = 292, w = 560, h = 200) {
  if (!todayCurve) { todayCurve = curve((t) => W.todaySpeed(t), 3.0); newCurve = curve((t) => W.gunSpeed("InkAK", t), 4.8); }
  const info = W.inspectInfo(s); const top = 1000, T = 4.8; g.save();
  M.panel(g, x, y, w, h, { r: 18, fill: "rgba(12,14,30,0.84)", line: "rgba(255,255,255,0.2)", lw: 2 });
  M.text(g, "How fast the gun turns (degrees per second)", x + 18, y + 24, { size: 20, align: "left" });
  const gx = x + 18, gy = y + 44, gw = w - 36, gh = h - 76;
  g.strokeStyle = "rgba(255,255,255,0.14)"; g.lineWidth = 1; for (const v of [0, 500, 1000]) { const yy = gy + gh * (1 - v / top); g.beginPath(); g.moveTo(gx, yy); g.lineTo(gx + gw, yy); g.stroke(); M.text(g, String(v), gx + gw + 2, yy, { size: 13, align: "right", color: "rgba(255,255,255,0.5)", font: M.BODY, weight: 700, base: "bottom" }); }
  const draw = (arr, dur, col, lw, upTo) => { g.beginPath(); arr.forEach((v, i) => { const tt = (dur * i) / (arr.length - 1); if (upTo != null && tt > upTo) return; const px = gx + gw * tt / T, py = gy + gh * (1 - Math.min(top, v) / top); i ? g.lineTo(px, py) : g.moveTo(px, py); }); g.strokeStyle = col; g.lineWidth = lw; g.lineJoin = "round"; g.stroke(); };
  draw(todayCurve, 3.0, info.style === "today" && info.active ? "#cfd6e6" : "rgba(207,214,230,0.4)", 2.5);
  draw(newCurve, 4.8, info.style === "new" && info.active ? "#ff6fd1" : "rgba(255,111,209,0.45)", 3);
  if (info.active) { const px = gx + gw * info.t / T; g.strokeStyle = "#fff"; g.lineWidth = 2; g.beginPath(); g.moveTo(px, gy); g.lineTo(px, gy + gh); g.stroke(); }
  M.dot(g, x + 24, y + h - 16, 6, "#cfd6e6"); M.text(g, "today: 3.0 s, peaks at " + Math.round(Math.max(...todayCurve)) + "°/s", x + 38, y + h - 15, { size: 16, align: "left", font: M.BODY, weight: 700, color: "#cfd6e6" });
  M.dot(g, x + 300, y + h - 16, 6, "#ff6fd1"); M.text(g, "new: 4.8 s, peaks at " + Math.round(Math.max(...newCurve)) + "°/s", x + 314, y + h - 15, { size: 16, align: "left", font: M.BODY, weight: 700, color: "#ff8fdb" });
  g.restore();
}
const front = (s, dist, side, up) => { const y = s.yaw * Math.PI / 180; const f = [Math.sin(y), -Math.cos(y)], r = [Math.cos(y), Math.sin(y)]; return [s.pos[0] + f[0] * dist + r[0] * side, s.pos[1] + up, s.pos[2] + f[1] * dist + r[1] * side]; };

// ================================================================= 1. inspect_tour
{
  const SLOW_A = 8.5, SLOW_B = 13.6;                                             // sim seconds played at half speed
  const warp = (v) => v <= SLOW_A ? v : v <= SLOW_A + (SLOW_B - SLOW_A) * 2 ? SLOW_A + (v - SLOW_A) / 2 : v - (SLOW_B - SLOW_A);
  const vOf = (tau) => tau <= SLOW_A ? tau : tau <= SLOW_B ? SLOW_A + (tau - SLOW_A) * 2 : tau + (SLOW_B - SLOW_A);
  const B = W.PRESETS.Rifle.beats, S0 = 8.6;
  const cap = (a, b, id, title, line) => ({ a: vOf(S0 + a), b: vOf(S0 + b) - 0.25, id, cat: "WEAPON", title, line });
  E.scene("inspect_tour", 26, {
    ...base, warp,
    track: (t) => ({
      move: [0, 0], look: sway(t), gun: t >= 14.2 ? "NewSMG" : "InkAK",
      inspect: E.press(t, 3.0, 0.12) || E.press(t, S0, 0.12) || E.press(t, 15.2, 0.12),
    }),
    title: { cat: "WEAPON", title: "Weapon inspect", sub: "Press V in a match: your character turns the gun through every side, then brings it back.", dur: 2.3 },
    captions: [
      { a: 2.7, b: 8.2, id: "V", cat: "WEAPON", title: "Press V: the Showcase inspect", line: "4.8 s at real speed: left side, top, right side, underside, back to the hip. The Inspect pill lights while it plays." },
      cap(B.Lift, B.LeftSide, "B1", "Lift to the left side", "0.55 s. The hands move from the rig's hold onto the grip and under the handguard."),
      cap(B.LeftSide, B.LeftLook, "B2", "A slow look along the left side", "It never stands still: 8° of drift and 0.16 studs closer in 0.9 s."),
      cap(B.LeftLook, B.Top, "B3", "The top", "The wrist rolls the top toward you; the left hand lets go."),
      cap(B.Top, B.RightSide, "B4", "Turn round to the right side", "Pushed out to arm's length for the turn, so nothing swings past your face."),
      cap(B.RightSide, B.RightLook, "B5", "A slow look along the right side", "The left hand comes back under the receiver."),
      cap(B.RightLook, B.Under, "B6", "The underside", "Rolled over: grip, magazine and the underside."),
      cap(B.Under, B.Settle, "B7", "Back to the hip", "0.9 s, a 1.2° settle, the left hand lands on the handguard."),
      { a: 19.4, b: 25.7, id: "NEW", cat: "WEAPON", title: "The same inspect on a new model", line: "Your cyan SMG (not in Studio yet). One preset fits it: a model only needs its Grip and SupportGrip points." },
    ],
    pip: (t, s) => (t > SLOW_A + 0.05 && t < SLOW_B ? { rect: [44, 318, 470, 300], from: front(s, 8.2, 3.6, 4.7), at: [s.pos[0], s.pos[1] + 3.6, s.pos[2]], fovV: 36, title: "WHAT OTHERS SEE" } : null),
    overlay: (g, vt, s) => {
      if (vt > 2.4) keysStrip(g, s, [["V", !!(s.inp && s.inp.inspect)]], 1310, 842);
      if (s.t > SLOW_A + 0.05 && s.t < SLOW_B) { badge(g, "½ SPEED", 1404, 820, "#ffcf3a"); beatBar(g, s); }
    },
  });
}

// ================================================================= 2 + 3. every gun
function lineup(name, title, sub, guns) {
  let t = 2.5; const slots = guns.map(([id, note]) => { const P = W.PRESETS[W.GUNS[id].preset]; const a = t; t += 0.75 + P.duration + 0.45; return { id, note, a, v: a + 0.75, P }; });
  E.scene(name, Math.ceil(t + 0.3), {
    ...base,
    track: (tt) => { let cur = slots[0]; for (const sl of slots) if (tt >= sl.a) cur = sl; return { move: [0, 0], look: sway(tt), gun: cur.id, inspect: slots.some((sl) => E.press(tt, sl.v, 0.12)) }; },
    title: { cat: "WEAPON", title, sub, dur: 2.3 },
    captions: slots.map((sl) => ({ a: sl.a + 0.15, b: sl.v + sl.P.duration + 0.1, id: sl.P.id.toUpperCase(), cat: "WEAPON", title: `${W.GUNS[sl.id].name} · ${sl.P.duration.toFixed(1)} s`, line: sl.note })),
    overlay: (g, vt, s) => { if (vt > 2.4) keysStrip(g, s, [["V", !!(s.inp && s.inp.inspect)]], 1310, 842); },
  });
}
lineup("inspect_guns", "Every gun in the game today", "Six guns, four presets: Rifle, Long, Heavy and Pistol.", [
  ["InkAK", "Rifle preset: left side, top, right side, underside."],
  ["InkBurstRifle", "Rifle preset. Its own hand points keep the left hand under its handguard."],
  ["InkShotgun", "Rifle preset, plus one pump rack with the left hand on the right side."],
  ["InkSniper", "Long preset: held further out so the whole barrel stays in the frame."],
  ["InkRPG", "Heavy preset: slower and lower, so it reads as weight."],
  ["InkPistol", "Pistol preset: one hand, and a finger spin round the trigger guard before the catch."],
]);
lineup("inspect_new_models", "Your new models", "The six guns built in Blender this week (not in Studio yet), on the same presets.", [
  ["NewSMG", "Rifle preset. Baked colour, metal, roughness and normal maps: the inspect is where they show."],
  ["NewShotgun", "Rifle preset with the pump rack."],
  ["NewSniper", "Long preset."],
  ["NewLauncher", "Heavy preset."],
  ["NewMinigun", "Heavy preset. The left hand supports it under the barrels."],
  ["NewGrenadeLauncher", "Heavy preset."],
]);

// ================================================================= 4. today vs new
E.scene("today_vs_new", 19.5, {
  ...base,
  track: (t) => ({ move: [0, 0], look: sway(t), gun: "InkAK", arms: t < 12.7 ? "grey" : "glove", inspectStyle: t < 6.6 ? "today" : "new", hudRow: t < 6.6 ? "today" : "new",
    inspect: E.press(t, 3.0, 0.12) || E.press(t, 7.4, 0.12) || E.press(t, 13.6, 0.12) }),
  title: { cat: "NOW", title: "Today and the plan", sub: "The same gun and the same arms; what changes is how they move.", dur: 2.3 },
  captions: [
    { a: 2.6, b: 6.4, id: "NOW", cat: "NOW", title: "Today (rebuilt from the live code)", line: "3.0 s. The gun and both arm blocks turn as ONE rigid piece, so an arm sweeps across the screen." },
    { a: 7.0, b: 12.5, id: "M1", cat: "WEAPON", title: "The plan, same grey arms", line: "The gun leads. Each arm keeps its front end on the gun and points back at its own shoulder." },
    { a: 13.1, b: 19.2, id: "D12", cat: "WEAPON", title: "The plan + gloves (optional, recommended)", line: "Your avatar's skin tone, a dark glove block and a team-ink cuff, so the hands read as hands." },
  ],
  overlay: (g, vt, s) => { if (vt > 2.4) { speedGraph(g, s); keysStrip(g, s, [["V", !!(s.inp && s.inp.inspect)]], 1310, 842); } },
});

// ================================================================= 5. the rules (cancels + moving)
E.scene("inspect_rules", 22, {
  ...base,
  track: (t) => ({
    look: sway(t), gun: "InkAK",
    move: t > 15.0 && t < 20.6 ? [Math.sin((t - 15) * 1.15) * 0.9, 0.12] : [0, 0], walk: false, jump: E.press(t, 17.6, 0.1),
    inspect: E.press(t, 2.7, 0.12) || E.press(t, 6.3, 0.12) || E.press(t, 10.6, 0.12) || E.press(t, 15.4, 0.12),
    fire: E.between(t, 4.1, 4.75), reload: E.press(t, 7.7, 0.1), ads: E.between(t, 11.9, 12.8),
  }),
  title: { cat: "WEAPON", title: "It never gets in the way", sub: "What ends an inspect, and how fast the gun is ready again.", dur: 2.3 },
  captions: [
    { a: 2.6, b: 5.6, id: "R1", cat: "WEAPON", title: "Fire: back in 0.10 s", line: "The shot leaves on the click, as it does today; only the picture hurries back." },
    { a: 6.2, b: 9.9, id: "R2", cat: "WEAPON", title: "Reload: blends out in 0.16 s", line: "Also a gun swap, the grenade, ink form, a slide, and taking a hit." },
    { a: 10.5, b: 13.6, id: "R3", cat: "WEAPON", title: "Zoom: back in 0.10 s", line: "Right mouse button, straight into the scoped view." },
    { a: 15.0, b: 21.6, id: "R4", cat: "MOVEMENT", title: "Moving and jumping don't end it", line: "The gun keeps 40 % of its walk bob, so it still feels held." },
  ],
  overlay: (g, vt, s) => { if (vt > 2.4) { const i = s.inp || {}; keysStrip(g, s, [["V", !!i.inspect], ["LMB", !!i.fire, 92], ["R", !!i.reload], ["RMB", !!i.ads, 92], ["A D", Math.abs((i.move || [0, 0])[0]) > 0.3, 84], ["JUMP", !!i.jump, 84]], 1112, 842);
    const info = W.inspectInfo(s); if (info.cancel && info.cancelT < 1.1) badge(g, `ended by: ${info.cancel}`, 770, 842, "#b6f23a"); beatBar(g, s); } },
});

// ================================================================= 6. hold V, tap again, free turn
E.scene("inspect_hold", 25, {
  ...base,
  track: (t) => ({
    move: [0, 0], look: sway(t), gun: "NewSniper",
    inspect: E.between(t, 2.7, 7.4) || E.press(t, 9.7, 0.1) || E.press(t, 11.3, 0.1) || E.between(t, 17.0, 23.2),
    free: t > 18.4 && t < 23.2 ? [58 * Math.sin((t - 18.4) * 1.5), 34 * Math.sin((t - 18.4) * 2.3 + 0.7)] : null,
    fire: E.between(t, 14.6, 14.8) ,
  }),
  title: { cat: "WEAPON", title: "Look as long as you like", sub: "Hold V to stay on a side. Tap V again to start over.", dur: 2.3 },
  captions: [
    { a: 2.6, b: 9.3, id: "D5", cat: "WEAPON", title: "Hold V: it waits on the side you're on", line: "The clock eases to a stop in 0.15 s and a slow sway keeps the gun alive. Let go and it carries on. 8 s at most." },
    { a: 9.6, b: 16.4, id: "D6", cat: "WEAPON", title: "Tap V again: it starts over", line: "It glides from the pose on screen in 0.28 s (no jump). At most once every 0.5 s, like today." },
    { a: 16.9, b: 24.6, id: "D7", cat: "WEAPON", title: "Optional: turn it yourself", line: "While V is held, the mouse turns the gun (±60°) instead of your aim. Not in the recommended set: your call." },
  ],
  overlay: (g, vt, s) => { if (vt > 2.4) { const i = s.inp || {}; keysStrip(g, s, [["V", !!i.inspect], ["LMB", !!i.fire, 92]], 1250, 842); beatBar(g, s);
    if (i.free) { badge(g, "MOUSE TURNS THE GUN", 770, 842, "#35d6ff"); } } },
});

// ================================================================= 7. what others see (third person)
E.scene("inspect_others", 17, {
  ...base, hud: false,
  track: (t) => ({ move: [0, 0], look: [180, -2], gun: t >= 9.0 ? "InkPistol" : "InkAK", inspect: E.press(t, 2.9, 0.12) || E.press(t, 10.2, 0.12) }),
  cam: (t, s) => { const u = smooth((t - 2.4) / 12); const a = (-38 + 76 * u) * Math.PI / 180; const d = 9.2 - 1.2 * Math.sin(u * Math.PI);
    const y = s.yaw * Math.PI / 180; const f = [Math.sin(y), -Math.cos(y)], r = [Math.cos(y), Math.sin(y)];
    return { pos: [s.pos[0] + (f[0] * Math.cos(a) + r[0] * Math.sin(a)) * d, s.pos[1] + 4.4, s.pos[2] + (f[1] * Math.cos(a) + r[1] * Math.sin(a)) * d], at: [s.pos[0], s.pos[1] + 3.5, s.pos[2]], fovV: 38, showBody: true }; },
  title: { cat: "VIEW", title: "What the other players see", sub: "The same clock drives your character for everyone else, the death cam and spectators.", dur: 2.3 },
  captions: [
    { a: 2.7, b: 8.6, id: "M9", cat: "VIEW", title: "The gun comes up in front of the chest", line: "Both hands follow their points on the gun, the head tips down to look, the same sides on the same beats." },
    { a: 9.2, b: 15.6, id: "M9", cat: "VIEW", title: "Pistol: one hand and the spin", line: "Everyone is R6 by default: a one-piece arm is aimed at its hand point. Stand-in avatar here; yours is the player's own." },
  ],
});

// ================================================================= 8. the HUD pill
{
  const LENS = { sx: 1150, sy: 1010, sw: 750, sh: 66, k: 2.0, x: 210, y: 196 };   // the pill row, drawn twice as big under the timer
  function lens(g, s, vt, opts) {
    const L = LENS; const w = L.sw * L.k, h = L.sh * L.k; g.save();
    M.panel(g, L.x - 10, L.y - 44, w + 20, h + 54, { r: 22, fill: "rgba(12,14,30,0.9)", line: "rgba(255,255,255,0.25)", lw: 2 });
    M.text(g, opts.title, L.x + 8, L.y - 22, { size: 22, align: "left", color: "#ffcf3a" });
    g.beginPath(); g.rect(L.x, L.y, w, h); g.clip(); g.fillStyle = "#56789b"; g.fillRect(L.x, L.y, w, h);
    g.translate(L.x - L.sx * L.k, L.y - L.sy * L.k); g.scale(L.k, L.k);
    if (opts.swap != null) { HUD.drawRow(g, s, vt, { row: "new", skipLast: true }); HUD.drawRow(g, s, vt, { row: "today", onlyLast: true, swap: opts.swap }); HUD.drawRow(g, s, vt, { row: "new", onlyLast: true, swap: opts.swap }); }
    else HUD.drawRow(g, s, vt, { row: opts.row, hoverLast: opts.hover || 0 });
    if (opts.cursor) cursor(g, opts.cursor[0], opts.cursor[1], 0.8);
    g.restore();
  }
  function cursor(g, x, y, k = 1) { g.save(); g.translate(x, y); g.scale(k, k); g.beginPath(); g.moveTo(0, 0); g.lineTo(0, 26); g.lineTo(7, 20); g.lineTo(12, 31); g.lineTo(16, 29); g.lineTo(11, 18); g.lineTo(20, 18); g.closePath(); g.fillStyle = "#fff"; g.fill(); g.lineWidth = 2; g.strokeStyle = "#111"; g.stroke(); g.restore(); }
  const swapOf = (t) => (t < 5.2 ? 0 : t < 6.6 ? (t - 5.2) / 1.4 : 1);
  const curOf = (t) => { const u = smooth((t - 7.6) / 0.9); return [1560 + (1812 - 1560) * u, 900 + (1046 - 900) * u]; };
  const hoverOf = (t) => (t > 8.3 && t < 9.9 ? smooth((t - 8.3) / 0.15) * (1 - smooth((t - 9.7) / 0.2)) : 0);
  const rowOf = (t) => (t < 5.2 ? "today" : t >= 20.6 && t < 24.4 ? "pad" : "new");
  E.scene("hud_pill", 28.5, {
    ...base,
    track: (t) => ({
      move: [0, 0], look: sway(t), gun: "InkAK", hudRow: t >= 24.4 ? "none" : rowOf(t), swap: t >= 5.2 && t < 6.6 ? swapOf(t) : null, hover: hoverOf(t),
      inspect: E.press(t, 9.0, 0.12) || E.press(t, 15.4, 0.12) || E.press(t, 17.6, 0.12) || E.press(t, 21.6, 0.12) || E.press(t, 25.6, 0.12),
      reload: E.press(t, 14.9, 0.1), fire: E.between(t, 19.4, 19.6) || E.between(t, 23.6, 23.8),
    }),
    title: { cat: "MATCH", title: "The Inspect pill", sub: "\"L Lobby\" leaves the key row; \"V Inspect\" takes its place.", dur: 2.3 },
    captions: [
      { a: 2.6, b: 5.1, id: "NOW", cat: "NOW", title: "Today: the fourth pill is L Lobby", line: "K Settings, TAB Leaderboard, G Grenade, L Lobby. One press of L leaves the match (after 5 s out of combat)." },
      { a: 5.2, b: 7.4, id: "H1", cat: "MATCH", title: "V Inspect takes the Lobby pill's place", line: "The same pill at the same width (143 px), so the other three don't move." },
      { a: 7.6, b: 14.2, id: "H2", cat: "MATCH", title: "Hover, click, and lit while it plays", line: "Your pill hover and press splat as they are; the rim and the word stay white until the gun is back." },
      { a: 14.8, b: 20.2, id: "H3", cat: "MATCH", title: "Can't inspect right now: a small shake", line: "Pressed during a reload: the pill shakes for 0.3 s, no error sound. Then V again, and a shot ends it." },
      { a: 20.7, b: 24.2, id: "H4", cat: "MATCH", title: "Gamepad: tap D-pad down", line: "The row gains a third pill on a pad (the Lobby pill used to fold away there)." },
      { a: 24.5, b: 28.2, id: "H5", cat: "MATCH", title: "Touch: the INSPECT button", line: "It is already in the touch layout under SETTINGS; the key row stays hidden on touch. (Sketch of the buttons.)" },
    ],
    overlay: (g, vt, s) => {
      const t = s.t; if (vt < 2.4) return;
      if (t < 24.4) lens(g, s, vt, { title: t < 5.2 ? "KEY ROW, TWICE THE SIZE · TODAY" : t >= 20.6 ? "KEY ROW, TWICE THE SIZE · GAMEPAD" : "KEY ROW, TWICE THE SIZE · THE PLAN", row: rowOf(t), swap: t >= 5.2 && t < 6.6 ? swapOf(t) : null, hover: hoverOf(t), cursor: t > 7.6 && t < 10.2 ? curOf(t) : null });
      if (t > 7.6 && t < 10.2) { const c = curOf(t); cursor(g, c[0], c[1]); }
      const i = s.inp || {};
      if (t >= 20.6 && t < 24.4) { keysStrip(g, s, [["▼", !!i.inspect, 64], ["RT", !!i.fire, 70]], 1230, 842); M.text(g, "D-pad", 1262, 800, { size: 18, color: "rgba(255,255,255,0.85)", font: M.BODY, weight: 700 }); }
      else if (t < 20.6) keysStrip(g, s, [["V", !!i.inspect], ["R", !!i.reload], ["LMB", !!i.fire, 92]], 1250, 842);
      if (t >= 24.4) { // touch sketch: SETTINGS beside the map card, INSPECT under it (TouchLayout: 112 px buttons, 14 px gap)
        const bx = 276, by = 74, sz = 112; const btn = (y, label, down) => { M.panel(g, bx, y, sz, sz, { r: 26, fill: down ? "rgba(255,255,255,0.9)" : "rgba(8,8,11,0.78)", line: "rgba(235,239,250,0.85)", lw: 3 }); M.text(g, label, bx + sz / 2, y + sz / 2, { size: 19, color: down ? "#111" : "#fff" }); };
        btn(by, "SETTINGS", false); btn(by + sz + 14, "INSPECT", !!i.inspect || (W.inspectInfo(s).active && W.inspectInfo(s).t < 0.25));
      }
    },
  });
}

// ================================================================= test scenes (pose checks)
const mk = (name, gun, extra = {}) => E.scene(name, 8, { ...base, track: (t) => Object.assign({ move: [0, 0], look: [180, -2], gun, inspect: E.press(t, 1.0, 0.12) }, extra) });
for (const g of Object.keys(W.GUNS)) mk("t_" + g, g);
mk("t_today", "InkAK", { inspectStyle: "today", arms: "grey" }); mk("t_todayp", "InkPistol", { inspectStyle: "today", arms: "grey" }); mk("t_grey", "InkAK", { arms: "grey" });
