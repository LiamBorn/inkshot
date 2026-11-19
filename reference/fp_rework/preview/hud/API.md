# preview/hud — crosshair / scope / hit marker / ink arc (fp-crosshairs)

`import * as H from "../hud/index.js";` — plain 2-D canvas, no three.js. Design px of 1920 × 1080 (other sizes scale by h / 1080).

## Wiring it into the engine (recommended)
```js
const hud = H.createSim({ gun: "InkAK" });            // once per scene run (reset when t restarts from 0)
// inside the fixed 1/240 step loop, after sim.js has stepped `s` and the camera `cam` for this step:
H.stepSim(hud, H.fromEngine(s, cam, { teamInk: "#ff9f1c" }), STEP);
// at render, on the 2-D overlay canvas (replaces overlay.stubCrosshair + stubInkArc):
H.drawHud(g, hud, t);                                  // throw arc, ADS vignette, scope, crosshair, ink arc, hit marker
```
`fromEngine` reads `s.gun, view, fireT, ads, grounded, wallrun, slide, sprint, form, velLocal, vel, reload, shotCount,
hitCount, killT, hitHead?, charge01, inspect` and `cam.fovV`. Shots and charge come from the engine (so the crosshair
kicks on the engine's muzzle frames); the HUD keeps its own magazine / reload / top-up model for the ink arc.
Optional extras: `{ teamInk, throwAim, throwPts: [{x, y, s, r?}...] (projected grenade beads; last = landing, may carry
rx / ry), melee, hostile, refused }`.

## Without the engine loop
`H.hudAt(track, t)` replays a track function (HUD field names, see `adapt()` in index.js) from 0 to t at 1/240 with an
incremental cache; `H.drawHud(g, H.hudAt(track, t), t)`. The individual draws take the same state:
`drawCrosshair(ctx, gunId, state, t, {w, h})`, `drawScope`, `drawHitMarker`, `drawInkArc`, `drawThrowArc`,
`drawAdsVignette`. `state` may be a sim (`createSim`/`hudAt`), `{track}` or `{hud}`.

## Numbers
`H.GUNS` = WeaponConfig (10-14 pull): fire intervals, bursts, charge curve, magazines, reload times, spread cones, zoom.
`H.zoomedFov(view, gunId)` = the recommended zoomed vertical FOV (X7). `H.conePx(coneDeg, vfov)` = px of a cone at the
screen centre. Test page: `test.html` (scenes `hud_sheet`, `hud_demo`), port 9978.
