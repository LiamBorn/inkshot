// fp_views — the 1st ↔ 3rd person switch both ways (Settings row + P), the forced third-person moments (ink form,
// Super Jump) and what OTHER players see: an enemy and an ally doing the movement kit in third person, then a
// picture-in-picture of your own body while you slide. fp-engine-movement, 2026-10-20.
// Yaw: 0 = −Z (toward the tower from the south), 180 = +Z.
import * as E from "../engine/engine.js";
const S = E.spline, G = E.seg;
const TL = { title: 2.4, set: 2.6, p1: 3.1, p2: 5.2, p3: 6.8, squid: 7.6, kid: 9.6, ramp: 10.0, top: 11.9, watch: 12.6, drop: 19.6, pip: 19.2, pipEnd: 24.2, launch: 24.7, land: 26.15, end: 29 };

// the actors (other players) — full movement sims with their own input
const enemyA = { team: "enemy", gun: "InkBurstRifle", spawn: { pos: [-40, 0, 78], yaw: 90 }, track: (t) => {
  const goto = t < 13.0 ? null : G(t, [[15.2, [24, 78]], [15.75, [29.4, 72]], [16.75, [29.4, 30]], [29, [8, 40]]]);
  const yaw = S(t, [[0, 90], [15.1, 90], [15.6, 20], [15.8, 0], [16.6, 0], [17.2, -40], [29, -60]]);
  return { goto, gotoStop: 1, look: [yaw, 0], gun: "InkBurstRifle", slide: E.press(t, 14.1), jump: E.press(t, 14.65) || (t > 15.8 && t < 16.6) || E.press(t, 16.7) };
} };
const allyB = { team: "ally", gun: "InkAK", spawn: { pos: [-36, 0, 38], yaw: 180 }, track: (t) => {
  const goto = t < 13.4 ? null : G(t, [[15.0, [-36, 76]], [29, [-26, 104]]]);
  return { goto, gotoStop: 1, look: [180, 0], gun: "InkAK", slide: E.press(t, 15.25), jump: E.press(t, 15.8) };
} };

E.scene("fp_views", TL.end, {
  spawn: { pos: [-8, 0, 76], yaw: 0 },
  actors: [enemyA, allyB],
  track: (t) => {
    const view = t < TL.p1 ? "Third" : t < TL.p2 ? "First" : t < TL.p3 ? "Third" : "First";
    const goto = G(t, [[TL.p1 + 0.4, null], [TL.squid, [-8, 40]], [8.5, [16, 54]], [TL.kid, [-8, 42]], [TL.top, [-8, 14]], [TL.watch, [-3, 15]], [TL.drop, null], [TL.launch, [-2, 64]], [TL.end, null]]);
    const yaw = S(t, [[0, 0], [TL.ramp, 0], [11.4, 0], [TL.top, 60], [TL.watch, 180], [13.5, 176], [14.6, 166], [15.6, 188], [16.4, 196], [17.6, 186], [18.6, 182], [TL.drop, 180], [21.6, 180], [22.4, 214], [23.3, 160], [TL.pipEnd, 180], [26.3, 180], [27.6, 318], [TL.end, 352]]);
    const pitch = S(t, [[0, -4], [TL.p1, -4], [TL.top, 4], [TL.watch, -12], [15, -13], [17, -11], [TL.drop, -8], [20.2, -12], [21, -3], [TL.launch, 6], [25.6, -10], [26.4, -6], [27.6, -2], [TL.end, -1]]);
    return { goto, gotoStop: 1, look: [yaw, pitch], gun: "InkAK", view, walk: t < TL.p2, form: t >= TL.squid && t < TL.kid ? "squid" : "kid", swim: true,
      jump: E.press(t, 19.75), slide: E.press(t, 20.75), launch: E.press(t, TL.launch) ? [0, 62, 34] : null, superjump: t >= TL.launch && t < TL.land };
  },
  // V3: a spectator camera on the blue enemy (side-on while it runs +X, then from the open side of the container wall)
  cam: (t, s, X) => {
    if (t < TL.watch + 0.4 || t >= TL.drop - 0.6) return null;
    const a = X.actors[0]; if (!a) return null; const p = a.pos;
    const k = Math.max(0, Math.min(1, (t - 15.3) / 0.6)); const kk = k * k * (3 - 2 * k);
    const off = [-6 * (1 - kk) - 15 * kk, 5.5 - 1 * kk, -15 * (1 - kk) + 4 * kk];
    return { pos: [p[0] + off[0], p[1] * 0.4 + off[1], p[2] + off[2]], at: [p[0] + 3 * (1 - kk), p[1] + 2.4, p[2] - 3 * kk], fovV: 48 };
  },
  readoutOf: (t, s, X) => (t >= TL.watch + 0.4 && t < TL.drop - 0.6 ? X.actors[0] : null),
  pip: (t, s, X) => {
    if (t >= 13.2 && t < 17.0) { const b = X.actors[1]; if (!b) return null; const p = b.pos;
      return { rect: [1336, 330, 560, 315], from: [p[0] + 14, p[1] * 0.4 + 4.5, p[2] + 2], at: [p[0], p[1] + 2.4, p[2]], fovV: 46, title: "THE ORANGE ALLY", color: "#ff9f1c" }; }
    if (t >= TL.pip && t < TL.pipEnd) { const p = s.pos;
      return { rect: [1336, 330, 560, 315], from: [p[0] + 13, Math.max(3, p[1] * 0.6 + 3.5), p[2] + 6], at: [p[0], p[1] + 2.4, p[2]], fovV: 50, title: "WHAT OTHERS SEE OF YOU" }; }
    return null;
  },
  keyExtra: (inp) => [["P", false, 54], ["⇧", inp.form === "squid", 54]],
  overlay: (g, t, s) => settingsRow(g, t),
  title: { cat: "VIEW", title: "1st ↔ 3rd person", sub: "Settings row + P · forced third person · what other players see", dur: TL.title },
  captions: [
    { a: 2.5, b: 5.1, id: "V1", cat: "VIEW", title: "Camera view: P / Settings", line: "a 0.34 s dolly into the head: body fades 0.3→0.62, the gun rises in at 0.78" },
    { a: 5.2, b: 6.7, id: "V1", cat: "VIEW", title: "P: out to third person", line: "the gun lowers first, then the camera pulls back to today's 18-stud boom" },
    { a: 7.5, b: 9.9, id: "V3", cat: "VIEW", title: "Forced third person: ink form", line: "squid / swim (or Surge) pull the view out automatically, and back in after" },
    { a: 13.0, b: 18.9, id: "V4", cat: "VIEW", title: "What others see (spectator view)", line: "blue: run (chest carry), slide skid, slide-jump, wall-run · orange (inset): mantle, slide, slide-jump" },
    { a: 19.2, b: 24.0, id: "V4", cat: "VIEW", title: "You, from outside", line: "your 3rd-person body does the same kit: jump, land, slide skid, run lean" },
    { a: 24.6, b: 28.9, id: "V3", cat: "VIEW", title: "Super Jump flight: forced third", line: "the camera pulls out for the flight (+4.8 studs boom) and dollies back in after landing" },
  ],
});

// a mock Settings row (the InkShot Settings has the Camera view row; it is Studio-only today, 2026-10-11)
function settingsRow(g, t) {
  const O = E.O; const a = Math.min(1, Math.max(0, (t - 2.45) / 0.2)) * (1 - Math.min(1, Math.max(0, (t - 4.3) / 0.3))); if (a <= 0) return;
  const M = O.M; const x = 960 - 330, y = 236, w = 660, h = 78; const on = t >= TL.p1 ? 1 : 0;
  g.save(); g.globalAlpha = a;
  M.panel(g, x, y, w, h, { r: 22, fill: "rgba(12,14,30,0.9)", line: "rgba(255,207,58,0.8)", lw: 3 });
  M.text(g, "CAMERA VIEW", x + 28, y + h / 2, { size: 30, align: "left" });
  const bx = x + 300; ["3rd person", "1st person"].forEach((lab, i) => { const sel = (i === 1) === !!on; M.rrect(g, bx + i * 172, y + 14, 160, 50, 16); g.fillStyle = sel ? "#ffcf3a" : "rgba(255,255,255,0.12)"; g.fill();
    M.text(g, lab, bx + i * 172 + 80, y + 40, { size: 24, color: sel ? "#16182a" : "rgba(255,255,255,0.8)" }); });
  M.text(g, "or press  P", x + w - 6, y + h + 26, { size: 22, align: "right", color: "rgba(255,255,255,0.8)", font: M.BODY, weight: 800 });
  g.restore();
}
