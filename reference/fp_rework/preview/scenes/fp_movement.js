// fp_movement — the movement kit in first person, one continuous run on Tidewater's west side (2026-10-20 re-cut: the
// user removed sprint and the grapple; run 24 is the only ground speed and squid swim stays the speed move):
// run → vault → slide → slide-jump → wall-run along the west platform + wall-jump → mantle up → drop off its south end →
// up the next platform's ramp → slide chain → drop → "need speed? Shift = squid swim" (third person, as today).
// fp-engine-movement. Yaw: 180 = +Z (toward Bravo), 270 = −X, 90 = +X (the spline needs continuous angles).
import * as E from "../engine/engine.js";
const S = E.spline, G = E.seg;
const TL = { title: 2.4, go: 2.5, slide: 5.05, sjump: 5.85, wall: 5.87, wjump: 7.05, back: 7.75, mantle: 8.62, south: 9.05, edge: 10.0,
  slide2: 12.1, sjump2: 12.65, slide3: 13.72, squid: 14.95, kid: 17.95, end: 21.3 };
E.scene("fp_movement", TL.end, {
  spawn: { pos: [-46.6, 0, -124], yaw: 180 },
  track: (t) => {
    const goto = t < TL.go ? null : G(t, [[TL.wjump, [-46.6, 10]], [TL.back, [-33, 0]], [TL.mantle + 0.3, [-60, -6]], [TL.edge, [-56, 40]],
      [TL.sjump2, [-58, 120]], [TL.squid, [-10, 116]], [TL.kid, [60, 114]], [18.15, null], [19.25, [36, 90]], [TL.end, [12, 66]]]);
    const yaw = S(t, [[0, 180], [TL.go, 180], [TL.wall, 182], [TL.wjump, 176], [7.45, 236], [TL.back, 270], [TL.mantle, 272], [8.4, 226], [TL.south, 184], [TL.edge, 180],
      [TL.sjump2, 180], [13.25, 150], [TL.slide3, 124], [TL.squid, 104], [16.2, 98], [TL.kid, 96], [18.75, -30], [19.6, -44], [TL.end, -46]]);
    const pitch = S(t, [[0, -3], [TL.go, -3], [4.3, -6], [5.0, -2], [TL.wall, 0], [TL.wjump, 1], [TL.back, -4], [TL.mantle, -2], [8.6, -4], [TL.edge, -10], [10.55, -3],
      [11.35, 2], [TL.slide2, -3], [TL.squid, -4], [15.4, -9], [17.4, -9], [TL.kid, -4], [TL.end, -2]]);
    const jump = E.press(t, TL.sjump) || (t > TL.wall && t < TL.wjump - 0.1) || E.press(t, TL.wjump) || E.press(t, TL.mantle) || E.press(t, TL.edge) || E.press(t, TL.sjump2);
    const squid = t >= TL.squid && t < TL.kid;
    return { goto, gotoStop: 1, look: [yaw, pitch], gun: "InkAK", jump, form: squid ? "squid" : "kid", swim: true,
      slide: E.press(t, TL.slide) || E.press(t, TL.slide2) || E.press(t, TL.slide3) || E.press(t, 19.45) };
  },
  keyExtra: (inp) => [["⇧", inp.form === "squid", 54]],
  moveFeed: { hold: 2.6, skip: ["jump", "release"] },
  captions: [
    { a: 2.6, b: 4.5, id: "RUN", cat: "MOVEMENT", title: "Run 24 studs/s — the only ground speed", line: "no sprint (your call 2026-10-20) · the gun swings into the RIVALS run pose" },
    { a: 4.55, b: 5.85, id: "M6 · M2 · M3", cat: "MOVEMENT", title: "Vault → slide → slide-jump", line: "vault low cover (≤ 3.6) at a run · C slides 0.85 s from 38 · Space keeps the speed" },
    { a: 5.9, b: 7.7, id: "M7", cat: "MOVEMENT", title: "Wall-run + wall-jump", line: "hold Space beside a wall: up to 1 s at 28 studs/s, tilts 5° away · jump off" },
    { a: 7.75, b: 9.75, id: "M6", cat: "MOVEMENT", title: "Mantle", line: "jump into a ledge 2–6.5 studs high: pulled up in 0.3 s · keeps running" },
    { a: 9.8, b: 11.95, id: "C5", cat: "CAMERA", title: "Drop off the edge", line: "a hard landing: no camera dip, the gun takes the hit · then up the ramp" },
    { a: 12.05, b: 14.9, id: "M2 · M3", cat: "MOVEMENT", title: "Slide chain", line: "in a slide the gun + crosshair tilt 20°, the world 4° (as RIVALS) · eye at ~half height" },
    { a: 14.95, b: 18.9, id: "SPEED", cat: "NOW", title: "Need speed? Shift = squid swim", line: "today's squid swim (47 studs/s in your ink) · the view dollies out to third person and back, as today" },
    { a: 19.0, b: 21.2, id: "NOTE", cat: "NOW", title: "Every move is server-checked", line: "MovementValidator grants each burst its speed envelope · bots keep today's movement in phase 1 (D21)" },
  ],
  title: { cat: "MOVEMENT", title: "Fast movement", sub: "Run · vault · slide · slide-jump · wall-run · mantle — squid swim for speed", dur: TL.title },
});
