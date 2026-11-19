# Preview engine API (fp-engine-movement, 2026-10-20)

three.js 0.160.0 first-person engine for the fp_rework videos. Files: `engine.js` (boot, scenes, render, record hooks),
`sim.js` (movement + camera sim, `T` tunables, shots), `world.js` (Tidewater arena, collision, ink), `body.js`
(blocky kid avatar + poses), `overlay.js` (2-D layer: speed lines, captions, key strip, readout).

Units: **studs, seconds, degrees**. World axes = Roblox: +Y up, yaw 0 looks along −Z, yaw +90 looks along +X
(turning right). The map is the real Tidewater (blender/export → `arena/*.glb`, studs), collision = the game's own
145 blocks (`arena/collision.json`). Alpha base is at z ≈ −137 (deck top y 7.7), Bravo at z ≈ +137, the tower at the
centre (top 9.8), side platforms at x ±61 (top ≈ 6), main deck y = 0.

## A scene page
`preview/scenes/<name>.html`:
```html
<!doctype html><html><head><meta charset="utf-8">
<script type="importmap">{"imports":{"three":"../node_modules/three/build/three.module.js","three/addons/":"../node_modules/three/examples/jsm/"}}</script>
</head><body><script type="module" src="./<name>.js"></script></body></html>
```
`preview/scenes/<name>.js`:
```js
import * as E from "../engine/engine.js";
const K = E.keys;                       // keyframe helper, pure in t
E.scene("weapons_run", 24, {
  spawn: { pos: [0, 0, -70], yaw: 180 },                    // feet position, look yaw
  track: (t) => ({ move: [0, 1], look: [180 + K(t, [[0, 0], [4, 25]]), -3], gun: "InkAK", fire: t > 3 && t < 5 }),
  captions: [{ a: 1, b: 4, id: "W1", cat: "WEAPON", title: "Ink AK run", line: "..." }],
  title: { cat: "WEAPON", title: "Running with every gun", sub: "...", dur: 2.4 },
  bots: [{ team: "enemy", gun: "InkAK", at: E.path([[0, 5, -20], [6, -10, -10]]) }],
});
```
Render: `tools/render_video.sh preview/scenes/<name>.html <name> videos/<name>.mp4 <your port> none <posterT>`.
Stills: `node tools/record.mjs preview/scenes/<name>.html still <name> <t> out.jpg <port>`.
One 1080p frame ≈ 0.1–0.2 s on this Mac's GPU (no SwiftShader flags needed). Page load ≈ 15 s (21 MB props GLB).

### Scene options (all optional except track)
| key | type | meaning |
|---|---|---|
| `spawn` | `{pos:[x,y,z], yaw}` | start (feet). Default `[0,0,-100]`, yaw 180 |
| `track(t)` | → input object | the input timeline (below). Must be pure in t |
| `captions` | `[{a,b,id,cat,title,line}]` | lower thirds; `cat` ∈ CAMERA MOVEMENT VIEW WEAPON CROSSHAIR MATCH NOW |
| `title` | `{cat,title,sub,dur}` | opening title card |
| `bots` | `[{team,gun,at(t)}]` | targets; `at(t)` → `{pos,yaw,speed,pose?,hidden?}` (use `E.path(keys)`) |
| `actors` | `[{team,gun,spawn,track}]` | other players running the full movement sim with their own track (third person bodies) |
| `cam(t, s, E)` | → `{pos, at:"player"|[x,y,z], fovV, mix?, showBody?}` or null | camera override (cinematic / spectator); `mix` 0..1 blends to the player camera |
| `pip(t, s, E)` | → `{rect:[x,y,w,h], from:[x,y,z]|"chase", at, fovV, title}` or null | picture-in-picture (the local body is visible there) |
| `hud` | bool | false hides crosshair / ink arc |
| `keys`, `readout`, `speedLines` | bool | false hides the key strip / the top-right readout / speed lines |
| `keyExtra(inp, s)` | → `[[label, down, width], ...]` | extra keycaps in the strip (e.g. `["⇧", inp.form === "squid", 54]`) |
| `hideGun(t)` | → bool | hide the viewmodel |
| `tuning` | partial `T` | per-scene overrides of the sim tunables (restored on the next demo) |
| `setup(E)` | fn | add props (`E.box(c,h)`), splats (`E.splat(p,n,team,size)`) |
| `paint` | `{seed,count,region,allyBias}` | extra seeded map ink |
| `frame(t, s, E)` | fn | per-frame hook before rendering (move your own THREE objects; `E.scene` is a group cleared per demo) |
| `overlay(g, t, s, E)` | fn | draw on the 2-D layer (after HUD, before captions) |
| `onEvent(e, E)` | fn | sim events (below) |
| `respawn` | seconds | bot respawn after a splat (default 3; 99 = never) |
| `readoutOf(t, s, E)` | → a sim or null | show another sim (e.g. `E.actors[0]`) in the top-right readout |
| `moveFeed` | `{hold, skip:[types], landMin}` | top-left feed naming each move as it fires (M2 SLIDE 42 studs/s, M8 INK GRAPPLE…) |

`E` (the API passed to hooks) also has `E.events` (this run's event log), `E.actors` (the actor sims), `E.sim`,
`E.world`, `E.camera`, `E.scene`, `E.body`, `E.box()`, `E.splat()`, `E.groundAt()`, `E.raycast()`.
Helpers exported by engine.js: `keys(t, k, ease)`, `spline(t, k)` (Catmull-Rom look curves), `seg(t, list)` (step
timelines), `press(t, at, dur)`, `between(t, a, b)`, `path(keys, {y, face, pose})` (bot keyframes → `at(t)`).
Route tools: `node preview/engine/tools/trace.mjs <scene.js> <name> [every] [actorIndex]` prints the sim path headless
(seconds instead of renders); `node preview/engine/tools/freemap.mjs out.png` draws the walkable deck.

## Input (`track(t)` returns; every field optional, held booleans unless noted)
| field | type | meaning |
|---|---|---|
| `move` | `[x, z]` | camera-relative stick: x = strafe right, z = forward; magnitude ≤ 1 |
| `look` | `[yawDeg, pitchDeg]` | absolute aim (raw mouse; no smoothing). Use `E.keys` for smooth curves |
| `jump` | bool | rising edge jumps (coyote 0.12 s); held while airborne beside a wall = wall-run |
| `slide` | bool | rising edge slides (C) if grounded and moving > 8 studs/s, cooldown 1.6 s |
| `walk` | bool | half speed |
| `fire` | bool | trigger held (cadence per gun below; semi guns fire on the press; charger fires on release) |
| `autoSemi` | bool | semi guns keep firing while held |
| `ads` | bool | RMB zoom held |
| `reload` | bool | rising edge starts a reload (`reloadTime`, default 1.6 s) |
| `inspect` | bool | V inspect held |
| `melee`, `throwAim` | bool | passed to the HUD |
| `gun` | id | InkAK InkBurstRifle InkShotgun InkSniper InkRPG InkPistol (InkGrenade for the HUD); a change = equip (`equipT` restarts) |
| `view` | "First" / "Third" | wanted view (the 1st↔3rd switch); the blend takes 0.34 s |
| `form` | "kid" / "squid" | squid = the ink-blob form → forced third person |
| `superjump`, `forceThird` | bool | forced third person while true (`superjump` also lengthens the boom +4.8 = `FlightExtra`) |
| `goto`, `gotoStop` | `[x, z]`, studs | steer toward a point with camera-relative WASD (overrides `move`; stops within `gotoStop`, default 0.6) — routes stay fixed while the look wanders |
| `aimBot` / `aimAt`, `aimMix`, `aimH` | bot index / `[x,y,z]`, 0..1, studs | ease the look onto a bot (or point) from wherever the sim has carried the eye (`aimMix` blends with `look`; a small seeded wobble); splatted bots are skipped |
| `launch` | `[vx, vy, vz]` | rising edge: a ballistic impulse (jump pad / Super Jump arc), no air steering until landing |
| `swim` | bool | with `form: "squid"`: swim speed 47.2 instead of dry 11.6 |
| `holster`, `grenade`, `throwAim`, `melee` | bool | read by the weapons module's `vmStep` (lower before a swap, grenade throw, quick melee) |

## `state` (the sim object, `s`) — what hooks receive
Read-only for hooks. Time fields are "seconds since"; 9 = long ago.
| field | meaning |
|---|---|
| `t`, `n` | time, step index (1/240 s steps) |
| `pos [x,y,z]`, `vel [x,y,z]` | feet position, velocity (world) |
| `speed`, `speed01` | horizontal speed; ÷ 24 (run top speed), 0..2 |
| `velLocal [x,y,z]` | velocity in look space: x = right, y = up, z = forward |
| `move [x,z]` | the input stick this step |
| `yaw`, `pitch`, `yawRate`, `pitchRate` | aim (deg) and its rate (deg/s) |
| `grounded`, `airT`, `landT`, `landSpeed`, `jumpT` | on the ground; time airborne; since landing; impact speed of the last landing (studs/s); since the last jump |
| `runPose`, `runPose01` | the RIVALS run LOOK (no speed change): full speed ≥ 0.35 s forward, grounded, not firing / ADS / sliding; eased 0..1 (in ≈ 0.2 s, out ≈ 0.1 s). `sprint` / `sprint01` stay false / 0 (no sprint since 2026-10-20) |
| `slide`, `slideT`, `slide01`, `slidePeak` | sliding; since slide start; eased 0..1; peak speed |
| `mantle`, `mantle01`, `vault` | mantling (0..1 arc of the climb); true = a vault over low cover |
| `wallrun`, `wallSide` | wall-running; +1 = wall on the right, −1 left |
| `form`, `squid01`, `forcedThird` | "kid"/"squid"; eased; third person forced |
| `view`, `viewWant`, `viewBlend` | "First"/"Third" (blend > 0.5); wanted; **0 = third … 1 = first** (linear in time; the camera uses smoothstep) |
| `gun`, `gunPrev`, `equipT` | gun id, previous id, seconds since this gun was equipped |
| `fire`, `fireT`, `fireUpT` | (input) held; seconds held (−1 if not held); seconds since release |
| `ads`, `ads01` | held; eased 0..1 (λ 14) |
| `reload`, `reloadT`, `inspect`, `inspectT` | |
| `shots` | last 80 shots `{t, i, gun, eye:[x,y,z], power, pellets:[{dir, dist, point, normal, bot, world}]}` |
| `shotCount`, `lastShotT`, `charge01` | shots fired, since the last shot, charger charge 0..1 |
| `hitT`, `hitCount`, `killT` | since the last bot hit, hits, since the last splat |
| `ink` | tank 0..100 (shots spend `META.ink`, refills 9/s after 0.9 s) |
| `bobPhase`, `bob01` | stride clock (rad, π per step → 1 step = π) and bob amount 0..1.25 |
| `roll` | camera roll (deg) |
| `fovH` | `{x}` horizontal FOV spring (deg); `fov` = vertical FOV this frame |
| `cam` | this frame's camera `{pos, yaw, pitch, roll, fovV, blend}` (set before hooks run) |
| `speedLines` | 0..1 |
| `inp` | the raw input object this step |

## Weapons hooks (`preview/weapons/index.js`, all optional; `guns.js` alone is used for `buildGun`)
- `buildGun(THREE, gunId, {ink}) → Group` — origin = Grip, −Z barrel, child `"muzzle"`. Used for the viewmodel, the
  third-person body and bots.
- `buildArms(THREE, {ink}) → Group` — added to the viewmodel root once; if `group.userData.update(armsPose, state, t, gunGroup)`
  exists it is called every frame.
- `gunPose(gunId, state, t) → { pos:[x,y,z], rot:[pitch,yaw,roll] (deg, Euler order YXZ), arms?, gunFx? }` —
  camera space (studs; x right, y up, −z forward). `gunFx = { setFill: v, setFlash: v, ... }` calls those
  `gun.userData.gun` setters each frame. Without it the engine uses today's ViewGun numbers (Offset (1.05, −1.15, −1.75),
  ZoomOffset (0, −1.25, −2.9), HipAngles (2, 6, 7)).
- `vmStep(state, dt)` — called at every fixed 1/240 s step (own deterministic springs); `vmReset(state)` on a sim reset.
- `META = { gunId: { mode: "auto"|"burst"|"semi"|"charge", rpm, burst, burstGap, pellets, charge, spread (deg), recoil (deg kick), dmg, ink, range, zoomH (h° while ADS) } }`
  — overrides the engine's firing table (`sim.js GUN_META`).
- `createFx(THREE, ctx) → { update(state, t, {pose, cam, vis}) }` (also accepted under the name `fireFx`) — draw shots /
  muzzle goo / impacts from `state.shots`. `ctx = { THREE, scene (world), viewRoot (camera-space group, rendered in the
  viewmodel pass), camera, vmCamera, ink: {ally, enemy, allyHex, enemyHex}, raycast(o, d, max) → {dist, point, normal},
  addSplat(point, normal, color, size, seed, t0), muzzleWorld() → [x,y,z] }`. **Must be a pure function of t**: build
  objects once, set their transforms from `state.shots` and t every frame.
- `paintsImpacts = true` — the engine stops painting its own impact splats (it paints a splat at each world hit at
  `shot.t + dist / speed`, speed 300 studs/s, sniper 900, RPG 140, shotgun 320).

The viewmodel renders in a second pass with the **same projection** as the world camera (vertical FOV = `state.fov`,
first person **112° h = 80° v** at 16:9 (the lead's call; was 120° h); ADS narrows it to `META.zoomH`) and the depth buffer cleared, so it
never clips walls. The viewmodel scene has its own hemisphere + sun (sun direction matched to the world each frame).
The equip / 1st↔3rd raise is the engine's: the viewmodel root drops 1.4 studs and tilts 0.5 rad while
`viewBlend` < 1 (it shows from blend 0.78).

## HUD hooks (`preview/hud/index.js`)
`drawHud(ctx, state, t, {w, h})` is called if present (else `drawScope`, `drawCrosshair(ctx, gunId, ...)`,
`drawInkArc`, `drawHitMarker`). `state` = the sim object plus `track` (a per-step history in the HUD's input names:
`gun, view, fire, ads, air, slide, sprint, squid, lateral, reload (true on the press step), hit ("hit"|"kill" for 0.06 s),
hitId, fov (vertical), shots, ink, melee, throwAim`), `hudKey`, `view`, `fov`. The HUD is drawn when no camera override
is active; the engine draws a stub cross until the module exists.

## Events (`onEvent(e)`)
`{t, type}` with type ∈ `shot` (+`shot`), `jump`, `slidejump`, `slide`, `land` (+`speed`), `mantle`, `vault`, `wallrun`,
`walljump`, `launch`, `splat` (+`bot`).

## Tunables `E.T` (sim.js) — the numbers in the movement / camera plan
`T.run.top 24` (the only kid ground speed — no sprint, no grapple since the user's 2026-10-20 call), `T.slide` (dur 0.85, peak ×1.4 of speed in 38.4..46, end 26, drop 1.55 studs),
`T.jump.v 33.6`, `T.gravity.g 100`, `T.mantle` (2.0–6.5 studs, 0.34 s), `T.wallrun` (1.0 s, 28 studs/s), `T.runPose`, `T.cam` (eye 3.45, fovH 112, no kicks, no camera bob, strafe roll 1.5° / turn 0, slide: world +4°
and gun + crosshair 20°, no camera landing dip, recoil ζ 1, blend 0.34 s). State also has `slideRoll` (0..1, the world
roll), `slideTilt` (deg clockwise on screen for the gun + crosshair, 0..20) and `roll` (total camera roll, deg; + =
right side dips). Set `inp.camPreset = "today"` for today's 120° h + head bob + 3°/5° lean (`SIM.TODAY`).
See notes/fp-engine-movement.md for the reasoning and today's values.
