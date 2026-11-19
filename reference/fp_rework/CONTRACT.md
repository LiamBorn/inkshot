# First-person rework — shared brief for the parallel plan sessions (2026-10-20)

Lead: the "1st person rework plan" session (writes `PLAN.md`, the artifact page and the final review).
This is a **PLAN + VIDEOS job only. Nothing is built in the WIP place.** No Studio edits, no playtests.

## What the user asked (their words, 2026-10-20)
> Create me a detailed plan of reworking the camera to 1st person include videos of how it'll look, make sure to see
> video references listed above on how to take inspiration of making it
> 1. Include Animations for all the different weapons (Consisting of Running with the weapons, and when a user is
>    firing the ink/gooey stuff from the weapon
> 2. Add a fast paced movement system like the 2nd video
> 3. If needed change the crosshair for the different weapons
> Make sure to give the user the option to be able to switch from 3rd and 1st person
> The 1st person movement should be smooth and clean like the video references
> After this plan is created show me what it looks like in claude
> (then:) Open up multiple chats/worktrees to speed up the process

## The two reference videos (copied, never read the Desktop originals)
- `ref/ref1_fp.mov` — 14.0 s, 2940×1670, 59 fps. A cartoon Roblox **water-gun** game in first person:
  - 0–3.5 s: a big chunky blue water blaster low on the right, turned in toward the crosshair; firing = a white/cyan
    stream with a big mist puff at the muzzle, droplets, a splash at the target, "+4" pickups; strafing sway.
  - 3.6–6.8 s: another blaster held more upright/forward; a big jump into the sky, the gun lags and settles on landing.
  - 7.0–10.2 s: a sniper (blue, green scope) → ADS raises the scope into a **full-screen black scope overlay** with
    a thin cross; the shot is a white beam down the scope.
  - 10.5 s on: NPC dialogue, gun at rest (idle breathing).
- `ref/ref2_movement.mov` — 23.2 s, 2830×1684, 35 fps. **RIVALS** (Roblox) training map, first person:
  - 0–9 s: **Grappler** (black claw launcher in a gloved hand): rope to a point, swing/fly, huge speed, white speed
    lines at the screen edges (5.0–5.75 s), strong camera roll, land and keep running.
  - 9.25 s: weapon swap (gun rises in from bottom right), **Distortion** (dark gun, teal glow) held in two bare hands.
  - 10–23 s: run, **slide** (camera drops near the floor, gun cants left, 18–20 s), jump/vault-like raise (19 s),
    fire (teal arc wave 12.75–15 s, blue muzzle streaks 21 s), strafe, quick turns. Crosshair = small bracket ticks
    "( · )" that spread while moving.
- Contact sheets made by the lead: `sheet1_all.jpg`, `sheet1_0to4.jpg`, `sheet1_3to7.jpg`, `sheet2_all.jpg`,
  `sheet2_4to10.jpg`, `sheet2_17to23.jpg`. Frame tools: `tools/framegrab` / `tools/sheet` (usage in their .swift).

## What exists in the game today (from memory notes — the code-map session confirms against the code)
- First person ALREADY exists, but is **Studio-only** by the user's 2026-10-11 choice
  (`CameraConfig.FirstPerson.StudioOnly`; live games forced to Third; the Settings row only shows in Studio).
  The new plan makes it a real player option → this **reverses the 10-11 pick because the user now asks for it**;
  say so in one line, keep a switch.
- `SettingsConfig.CameraView` "Third"/"First" (saved in profile); `CameraController/FirstPerson` (pure),
  `CameraConfig.FirstPerson` (EyeHeight 3.45; FOV setting +38° horizontal → ~120° h / ~88° v; lean into strafe 3° /
  turn 5° max 8°; head bob 0.08 studs @ 3 steps/s, dip s²; `ThirdPersonBoomKeys`); third person kept in
  squid / swim / flight (Super Jump) / lobby. `CharacterVisualController/ViewGun` puts the puppet's OWN gun in camera
  space (Gun.Offset (1.05,-1.15,-1.75), HipAngles (2,6,7)), layers: stride bob, run carry, inertia spring, look slide,
  idle breath, ADS via `GetLookScale("Zoom")`, reload via ReloadEndsAt, inspect (V) ViewKeys. **No arms/hands** in
  first person today. Third person: chest carry, two-handed hold via IK (AvatarRig.reachArm).
- Weapons (Ivory Arsenal, 2026-10-03): InkAK (Shooter), InkBurstRifle (3-round Burst), InkShotgun (Pellets),
  InkSniper (Charger), InkRPG (Blaster + Rocket), InkPistol (SemiAuto), InkGrenade (G, InkCost 50). WeaponModels:
  PrimaryPart "Grip", -Z barrel, Grip.Muzzle; two MeshParts "Ivory" / "Dark" (two-tone). RMB zoom (ADS) on every gun.
  Rounds fly dead straight across Range, then a little drop. Shot VFX = commSplats2 pack ink trails/impacts,
  paint-matched colours; muzzle shot rides the visible barrel.
- Movement: Slide exists (C / LB, `SlideConfig`, 2026-10-14), Quick Melee F, emote wheel B, squid form + swim
  (3rd person), jump pads, Super Jump. Server `MovementValidator` speed checks + anti-cheat lag cap — any faster
  movement must be server-validated.
- Crosshair: per-class `CrosshairRig` + squid tilt toward movement, RIVALS-sized ink gauge; **no RELOADING / LOW INK
  text** (user removed 10-12); Trythis HUD (live 10-19) has an ink arc beside the crosshair.
- Keys in use: 1-3 guns, 4/Q special, F melee, G grenade, X/G abilities (10 s), Z (SOON), C slide, B emote,
  V inspect, R reload, M map, L lobby, K settings, TAB board, Alt frees cursor, RMB zoom.
- IP: `reference/ip_safe_redesign/PLAN.md` (Nintendo patents; "Ink Surge" stamina slide recommended instead of
  squid-specific moves). New movement must not copy patented Splatoon mechanics.
- Owner-picks rule: never silently undo an earlier pick of the user; state reversals with dates, behind a switch.
  The user trims additions and keeps their Figma looks. Reduce Motion is ignored game-wide by the user's choice.

## Folder (`reference/fp_rework/`) — who owns what
| Path | Owner session | Content |
|---|---|---|
| `CONTRACT.md`, `PLAN.md`, `page/`, `plan/` | lead | this brief, the plan, the artifact page |
| `analysis/` | **fp-ref-analysis** | `REF.md` (measured numbers + timings), `stills/` (crops for the page) |
| `code_map/` | **fp-code-map** | `MAP.md` (what exists, files, APIs, gaps, risks) |
| `preview/engine/`, `preview/scenes/{fp_overview,fp_movement,fp_views,fp_match}.js` | **fp-engine-movement** | the three.js first-person preview engine + camera/movement videos |
| `preview/weapons/`, `preview/scenes/{weapons_run,weapons_fire}.js` | **fp-weapon-anims** | gun meshes, FP arms, per-gun animation sets + weapon videos |
| `preview/hud/`, `preview/scenes/crosshairs.js` | **fp-crosshairs** | crosshair / scope / hit-marker overlay + crosshair video |
| `videos/<name>.mp4` + `<name>.jpg` poster | the scene's owner | ≤ 11 MB each (artifact limit), 1920×1080, 30 fps |
| `notes/<session>.md` | each session | your own design notes + recommendations + decisions (Dn) for the lead to merge |

Never edit another session's files; ask it via SendMessage (the lead relays if unsure).

## The preview engine contract (so the three sessions can work at once)
Real 3D first person: **three.js** in headless Chrome, frames stepped by hand → `tools/render_video.sh`.
Install three locally once in `preview/` (`npm i three@0.160.0`; engine session does it; others wait for
`preview/node_modules/three` or use the same version). Pages use an import map to `./node_modules/three/...`.

Every scene is a **pure function of t** (no Date / Math.random; seeded random only). A scene file:
```js
import * as E from "../engine/engine.js";
E.scene("fp_movement", 24, {
  // input/state timeline for time t (the engine integrates the camera springs deterministically from 0 to t)
  track: (t) => ({ move: [x, z], look: [yawDeg, pitchDeg], sprint, slide, jump, fire, ads, gun: "InkAK", view: "First" | "Third", ... }),
  captions: [{ a: 1.0, b: 4.0, id: "M2", title: "Slide", line: "C while sprinting: ..." }],
  title: { cat: "MOVEMENT", title: "Fast movement", sub: "..." },
});
```
Engine (`preview/engine/engine.js`, fp-engine-movement) provides: `boot()`, `scene()`, `window.__mk` for
`tools/record.mjs` (`demo/run(t)/still/durations`, sets `window.isReady`), the arena, team-ink splats, the player
body (for third person / other players), the camera rig (FOV, bob, lean, sway springs, landing dip, slide drop,
speed lines), a **2-D overlay canvas** on top of WebGL for HUD/captions (reuse the caption/title-card look of
`preview/mk.js`), and these hooks:
- weapons (fp-weapon-anims) export from `preview/weapons/index.js`:
  - `buildGun(THREE, gunId) -> THREE.Group` — origin = Grip (palm), −Z = barrel, +Y = up, child `muzzle` Object3D;
  - `buildArms(THREE, opts) -> THREE.Group` (FP hands/sleeves; optional, the plan decides);
  - `gunPose(gunId, state, t) -> { pos:[x,y,z], rot:[pitch,yaw,roll] (deg), arms?:{...}, fx?:[...] }` in camera space
    (the viewmodel layer: idle, walk, sprint, slide, jump/land, fire, burst, charge, reload, equip, ADS);
  - `fireFx(THREE, gunId, ...)` / `fx` events for ink goo (muzzle blob, stream/trail, droplets, impact splat).
- hud (fp-crosshairs) exports from `preview/hud/index.js`:
  `drawCrosshair(ctx, gunId, state, t, {w,h})`, `drawScope(ctx, ...)`, `drawHitMarker(...)`, `drawInkArc(...)`.
Until the real modules land, the engine uses stubs (a box gun, a plain cross). The engine session publishes the
exact `state` field list in `preview/engine/API.md` as soon as it is fixed; the other two code against it.

## Look rules for every video
- 1920×1080, 30 fps. Mock badge + captions + title card style from `preview/mk.js` (Fredoka One, `preview/fonts/`).
- World ink: ally **orange** / enemy **blue** (in-game ink); HUD pieces lime / pink (the Trythis HUD).
  `preview/art/bg_*.jpg` are real in-game stills for colour/feel reference.
- Guns: the real silhouettes are in `preview/art/gun_sketches_magenta.jpg` (white on magenta, side view) — extrude
  them so each gun reads as itself; two-tone **Ivory** (off-white) + **Dark** (charcoal), ink-coloured tank/glow.
- Ink = gooey, glossy, team-coloured (not water): blobs, droplets, drips, splats.
- Smooth: critically damped springs, no snaps; motion must look as clean as the references.
- Keep the live HUD minimal (crosshair + ink arc); the plan is about camera / guns / movement, not a HUD redesign.

## Machine sharing
- Ports: engine 9970–9973, weapons 9974–9977, crosshairs 9978–9981, ref-analysis 9982–9983, lead 9984–9989.
  `tools/record.mjs` refuses a port that already answers.
- Heavy renders: `tools/lock.sh chrome <cmd>` (machine-wide lock shared with other sessions) — `render_video.sh`
  already takes it. Blender headless (if you need it): `tools/lock.sh blender ...`,
  `/Applications/Blender.app/Contents/MacOS/Blender -b`.
- Studio is NOT connected (2026-10-20 10:15). This job never edits Studio and never starts a playtest. If Studio
  shows up, only the code-map session may use read-only tools (script_read / script_grep / script_search).
- Don't write memory files (the lead does). Stop any server/Chrome you start.

## Done = each session ends with
1. its files in its folders above (+ `notes/<session>.md` with recommendations ★ and decisions D-candidates);
2. a short report: what was made, paths, what's unverified, anything the lead must decide.
