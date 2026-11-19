// hud/index.js — the match HUD over the preview (weapon_inspect plan, 2026-11-10).
// The plate is the user's own Figma frame GameplayShowcase 1785:38, exported with alpha (art/hud_plate.png: map, timer,
// points, kill counter, server status, ability cards, gun cards, weapon name; that frame has no health bar and no top-10
// row, so a plain health bar is drawn here and the top-10 row is left out). The KEY PILLS are drawn by code at the LIVE
// row's geometry (KeyBar in the FinalV4 template: four pills, 31 px tall, right edge x 1883, y 1029-1060), because the
// plan changes them: "L Lobby" becomes "V Inspect".
import * as M from "../mk.js";
import { inspectInfo, GUNS } from "../weapons/index.js";

const ART = new URL("../art/", import.meta.url);
const load = (f) => new Promise((res) => { const i = new Image(); i.onload = () => res(i); i.onerror = () => res(null); i.src = new URL(f, ART).href; });
const [plate, cross, pillBlank] = await Promise.all([load("hud_plate.png"), load("hud_crosshair.png"), load("pill_blank.png")]);

const clamp = M.clamp, lerp = M.lerp;
const smooth = (u) => { u = clamp(u, 0, 1); return u * u * (3 - 2 * u); };
const K = 31 / 26;                                   // LIVE Trythis.Pills.K: the row is drawn 31 / 26 of its Figma size
export const ROW = { y: 1029, h: 31, right: 1883, gap: 16 * K, minW: 120 * K, keyTs: 39.6 * K, labelTs: 17.3 * K, keyDy: -2.7, labelDy: 1.2 };
export const TODAY_ROW = [["K", "Settings"], ["TAB", "Leaderboard"], ["G", "Grenade"], ["L", "Lobby"]];
export const NEW_ROW = [["K", "Settings"], ["TAB", "Leaderboard"], ["G", "Grenade"], ["V", "Inspect"]];
export const PAD_TODAY = [["MENU", "Settings"], ["B", "Grenade"]];
export const PAD_NEW = [["MENU", "Settings"], ["B", "Grenade"], ["▼", "Inspect"]];

function pillWidth(g, key, label) { // LIVE Trythis.pillRow: max(MinW, keyW + KeyGap + labelW + 2 + PadR) * K
  g.save(); g.font = `${ROW.keyTs}px ${M.FONT}`; const kw = g.measureText(key).width; g.font = `${ROW.labelTs}px ${M.FONT}`; const lw = g.measureText(label).width; g.restore();
  return { w: Math.max(ROW.minW, kw + 4 * K + lw + 2 * K + 16 * K), kw, lw };
}
// layout a row right-aligned at ROW.right; returns [{key, label, x, w, kw}]
export function layoutRow(g, row) {
  const out = []; let x = ROW.right;
  for (let i = row.length - 1; i >= 0; i--) { const m = pillWidth(g, row[i][0], row[i][1]); x -= m.w; out[i] = { key: row[i][0], label: row[i][1], x, w: m.w, kw: m.kw }; x -= ROW.gap; }
  return out;
}
// one pill. st: { alpha, scale, hover (0..1), active (0..1), pressAge (s, or null), refuseAge (s, or null), keyDown (0..1) }
export function drawPill(g, p, st = {}) {
  const alpha = st.alpha ?? 1; if (alpha <= 0.003) return;
  let sc = st.scale ?? 1; const pa = st.pressAge;
  // LIVE H8: a dip to 0.94 over 0.05 s, a bump to 1.08, back to 1 by 0.33 s; the splat pops in 0.16 s, dries from 0.51 s, gone at 0.76 s
  if (pa != null && pa >= 0 && pa < 0.33) sc *= pa < 0.05 ? lerp(1, 0.94, pa / 0.05) : pa < 0.19 ? lerp(0.94, 1.08, smooth((pa - 0.05) / 0.14)) : lerp(1.08, 1, smooth((pa - 0.19) / 0.14));
  let dx = 0; const ra = st.refuseAge;
  if (ra != null && ra >= 0 && ra < 0.3) dx = Math.sin(ra * 26 * Math.PI * 2) * 3 * (1 - ra / 0.3);   // LIVE Trythis.shake(0.3 s, 3 px, 26 Hz)
  const cx = p.x + p.w / 2 + dx, cy = ROW.y + ROW.h / 2;
  g.save(); g.globalAlpha *= alpha; g.translate(cx, cy); g.scale(sc, sc); g.translate(-cx, -cy);
  if (pa != null && pa >= 0 && pa < 0.76) { // the splat: behind the pill's LEFT end, in the pill's own colour (the user's 11-04 rule)
    const grow = pa < 0.16 ? lerp(0.2, 1.15, smooth(pa / 0.16)) : lerp(1.15, 1, smooth((pa - 0.16) / 0.12)); const a = pa < 0.51 ? 1 : 1 - (pa - 0.51) / 0.25;
    M.inkSplat(g, p.x + dx + p.w * 0.06, cy, ROW.h * 1.5, "#050507", { seed: 23, grow, alpha: a, drops: 6, gloss: false });
  }
  const x = p.x + dx, y = ROW.y;
  M.rrect(g, x, y, p.w, ROW.h, ROW.h / 2); g.fillStyle = "rgb(5,5,7)"; g.fill();
  const rim = Math.max((st.hover || 0) * 0.55, st.active || 0);               // LIVE H7: the rim goes 55 % toward white on hover
  g.lineWidth = 1.2 + 0.9 * (st.active || 0); g.strokeStyle = `rgb(${lerp(43, 255, rim)},${lerp(46, 255, rim)},${lerp(53, 255, rim)})`; g.stroke();
  if (ra != null && ra >= 0 && ra < 0.35) { M.rrect(g, x, y, p.w, ROW.h, ROW.h / 2); g.fillStyle = `rgba(255,255,255,${0.8 * (1 - ra / 0.35)})`; g.fill(); }
  // the key letter: big, white, dark outline, hanging over the pill's left end; it sinks 2 px while the key is down
  const kd = (st.keyDown || 0) * 2;
  M.text(g, p.key, x + 3, cy + ROW.keyDy + kd, { size: p.key.length > 2 ? ROW.keyTs * 0.86 : ROW.keyTs, align: "left", stroke: 6, strokeColor: "rgb(5,5,7)" });
  const lab = lerp(238, 255, Math.max(st.active || 0, st.keyDown || 0));
  M.text(g, p.label, x + 3 + p.kw * (p.key.length > 2 ? 0.86 : 1) + 6 * K, cy + ROW.labelDy, { size: ROW.labelTs, align: "left", color: `rgb(${lab},${lab},${lab})` });
  g.restore();
}
// the row as the plan builds it. opts: { row: "new" | "today" | "pad" | "padToday", swap: 0..1 (today -> new cross-fade), hoverLast, alpha }
export function drawRow(g, s, t, opts = {}) {
  const info = inspectInfo(s); const vm = s.vm || {};
  const which = opts.row || "new"; const row = which === "today" ? TODAY_ROW : which === "pad" ? PAD_NEW : which === "padToday" ? PAD_TODAY : NEW_ROW;
  const L = layoutRow(g, row), last = L.length - 1;
  const pressAge = vm.lastStart != null && vm.lastStart > -1 ? s.t - vm.lastStart : null;
  const refuseAge = vm.refusedAt != null ? s.t - vm.refusedAt : null;
  const active = which === "today" || which === "padToday" ? 0 : info.active ? smooth(Math.min(info.t / 0.12, (info.dur - info.t) / 0.2)) : 0;
  const down = s.inp && s.inp.inspect ? 1 : 0;
  L.forEach((p, i) => {
    if ((opts.skipLast && i === last) || (opts.onlyLast && i !== last)) return;
    const isInspect = p.label === "Inspect"; const st = { alpha: opts.alpha ?? 1 };
    if (isInspect) Object.assign(st, { pressAge, refuseAge, active, keyDown: down, hover: opts.hoverLast || 0 });
    if (p.label === "Lobby") st.hover = opts.hoverLast || 0;
    if (opts.swap != null && i === last) { // the plan's change shown as a cross-fade: Lobby out (0 - 0.5), Inspect in (0.5 - 1)
      if (which === "today") { st.alpha = (opts.alpha ?? 1) * (1 - smooth(opts.swap * 2)); st.scale = 1 - 0.12 * smooth(opts.swap * 2); }
      else { st.alpha = (opts.alpha ?? 1) * smooth(opts.swap * 2 - 1); st.scale = 0.88 + 0.12 * smooth(opts.swap * 2 - 1); }
    }
    drawPill(g, p, st);
  });
  return L;
}
export function healthBar(g, hp = 200, max = 200) {
  const x = 77, y = 975, w = 396, h = 42; g.save();
  M.rrect(g, x - 3, y - 3, w + 6, h + 6, (h + 6) / 2); g.fillStyle = "rgba(8,8,11,0.92)"; g.fill();
  const lg = g.createLinearGradient(0, y, 0, y + h); lg.addColorStop(0, "#b9f23c"); lg.addColorStop(1, "#6fd11a");
  M.rrect(g, x, y, w * (hp / max), h, h / 2); g.fillStyle = lg; g.fill();
  M.text(g, `${hp}/${max}`, x + 16, y + h / 2 + 1, { size: 26, align: "left", stroke: 5, strokeColor: "rgba(8,8,11,0.9)" });
  g.restore();
}

export function drawHud(g, s, t, { w, h }) {
  const inp = s.inp || {}; const info = inspectInfo(s);
  if (info.fov01 > 0.01) M.vignette(g, 0.16 * info.fov01);                      // the inspect's soft edge darkening (E2)
  if (inp.hud === "none") return;
  const a = inp.hudAlpha ?? 1; g.save(); g.globalAlpha = a;
  if (plate) g.drawImage(plate, 0, 0, w, h);
  // the Figma frame's sample name ("Assassin's Talon") is replaced by the gun in hand, in the same style (WeaponName, Legendary tint)
  { g.clearRect(1262, 976, 216, 50); const nm = (GUNS[s.gun] || {}).name || ""; const short = nm.replace(" (new model)", "");
    const lg = g.createLinearGradient(1290, 0, 1470, 0); lg.addColorStop(0, "#F58F01"); lg.addColorStop(0.5, "#C58C3C"); lg.addColorStop(1, "#F58F01");
    g.save(); g.font = `27px ${M.FONT}`; g.textAlign = "right"; g.textBaseline = "middle"; g.lineJoin = "round"; g.lineWidth = 3; g.strokeStyle = "rgba(0,0,0,0.42)"; g.strokeText(short, 1466, 1001); g.fillStyle = lg; g.fillText(short, 1466, 999); g.restore(); }
  if (cross) { g.save(); g.globalAlpha = a * (inp.crossAlpha ?? 1); g.drawImage(cross, 0, 0, w, h); g.restore(); }
  healthBar(g);
  if (inp.hudRow !== "none") {
    if (inp.swap != null) { drawRow(g, s, t, { row: "new", skipLast: true }); drawRow(g, s, t, { row: "today", onlyLast: true, swap: inp.swap }); drawRow(g, s, t, { row: "new", onlyLast: true, swap: inp.swap }); }
    else drawRow(g, s, t, { row: inp.hudRow || "new", hoverLast: inp.hover || 0 });
  }
  g.restore();
}
export { plate, cross, pillBlank };
