# Ink shot VFX: trails + impacts (WIP place, 2026-10-08)

User request: redesign the shooting VFX with the user's pack **commSplats2.rbxm** (also in the WIP place as
`Workspace.Model`), using the screen recording as the build reference, plus our own creativity:
1. Shooting = the pack's trail, still using the current shot ink as a mesh inside the trail.
2. Ink landing = the pack's impact, plus some ink-bullet meshes for extra design.

## The pack, read from Studio (exact values in `Shared.Config.ShotVfxConfig`)

| pack object | what it is | used for |
|---|---|---|
| `TrailUno` x4 (2 widths x green/pink) | plain Trail, 0.38 / 0.652 studs, life 0.25 s, FaceCamera, WidthScale 0.74→1→0 or 1→1→0, transparency 0 → 0.31 @0.77 → 1, Brightness 7.72, LightInfluence 0.55 | every ink round's trail (wide variant) |
| `Part.ChocoVFX` x2 (flat 1x0.02x1 plate) | splat flipbook 4x4 lying flat (VelocityPerpendicular, 9.35 studs) + the same flipbook facing the camera + `PuddleDrops` (6 teardrops, 50 studs/s, drag 8.6, gravity 50) | **surface impacts** (ground / walls / ceilings), oriented to the hit normal |
| floating `Part.Attachment` x2 | `Meh32` swirl-ring flipbook + `SparksLinger` (15) + `specs233` (8 shiny specks) + a smaller splat flipbook | **body hits** (a predicted round hitting an enemy) |

Emit counts are the pack's `EmitCount` attributes (`EmitDelay` / `EmitDuration` were all 0). Colours: the pack
was made in two fixed inks (green `#50ff64→#b0ff73`, pink `#ff7bc1→#ff3369`); in game every emitter, trail and
mesh uses the shooter's ink (`ShotVfxConfig.Trail.Color` / `ParticleColor`: a little lighter at the start).

**Texture permissions (important):** two pack textures were not loadable by the group game on 2026-10-08:
`109217745540546` (the splat flipbook, by purpl3_dev) failed twice, then loaded later in the session; and
`7922645282` ("glowspark", by rider286) still fails. `ShotVfx` preloads both on the client and draws a failed
one with a group-owned fallback (`ShotVfxConfig.Fallbacks`): the InkSplatterScreen splat silhouette
`100490368720940` (a still image that grows and fades) and the coin drop's soft glow `133418377138852`. If the
artist shares the textures with group 342089293, the pack's art shows by itself (no code change).

## The reference video, measured

`reference_frames/` (sheets made with `sheet.swift`, AVFoundation; there is no ffmpeg). 11.15 s, 60 fps,
2040x1410, the original INKWAVE. Shots are small glossy ink blobs that drop ink as they fly. Impacts are a
glossy splat with drops and a soft whitish puff.

## Design (client only, purely visual)

- **Round** (`ProjectileRenderer`, every non-rocket kind): the old ink blob mesh at 62 % size (`Head.Scale`)
  is the head of the pack's trail (`Trail`, width 1.086 x hit radius = the pack's 0.652 for a 0.6 round). The
  trail lasts 0.13 s: the pack's 0.25 s at 150–185 studs/s would be a 40-stud beam. It starts on the round's
  first drawn frame. When the round ends it keeps drawing for one frame to the impact point, then fades out
  naturally (`RetireRound`), and only then is the part pooled again.
- **Drips** (the "shot ink as mesh in the trail"): every 7 studs of flight (first after 5), a small copy of the
  round's sphere mesh falls off the round (8 % of its velocity, 2–6 studs/s down, gravity 72). It shrinks over
  its last 40 % and pops when it reaches the floor found by one raycast. Remote rounds drop none while
  fast-forwarding.
- **Surface impact** (`PlayImpact`): ChocoVFX's three emitters at the hit, +Y = the normal (so walls get the
  splat flat on the wall), plus 4 ink-mesh **globs** (the bullet mesh) thrown out in a 62° cone. They die when
  they fall back through the surface.
- **Body impact**: the burst set, with globs thrown back toward the shooter. The renderer knows a predicted
  round hit a body (`impactBody`), so `PlayImpact` plays the burst.
- **Sizes**: impact scale = size / 3.4 x 0.62 (a rifle/pistol splat ~ the paint splat). Emitter sizes apply
  to live particles, so banks come in 4 sizes (0.4 / 0.62 / 1.1 / 1.8). Size ≥ 6 (bombs, specials, rockets)
  counts as big: 1.6x particles, 1.75x globs.
- **Charger (Ink Sniper)**: `PlayBeam` is a `Beam` ribbon in the trail's style (head at the target, 2.2x the
  streak width, tail 50 %, the trail's transparency along its length). It thins and fades over 0.24 s and drips
  ink along its length (every 6 studs, max 14).
- **FXConfig `PaintImpact`**: the old droplet / splash / ring lines became one soft `Mist` puff (Medium+). The
  confirmed paint still plays its splat sound. `PaintImpactBig` (bombs, bursts, full-charge sniper ends) is
  unchanged.
- **Quality** (FXController's GraphicsQuality rules, re-read every 2 s): Low = half counts, 2 globs, no drips,
  120-stud range, light body burst; Medium 0.75 / 3 / drips within 90 / 170; High 1 / 4 / 140 / 220. Over
  6/10/14 impacts in one frame, an impact only lays its flat splat.
- **Brightness / lighting** (playtests, tangerine ink, maps at Lighting.Brightness 3):
  - The pack's splat brightness (5.54) burned team inks to gold or white. Splats are now 2 and the swirl 1.8.
  - The trail's 7.72 brightness and 0.55 LightInfluence let the sun push tangerine trails to pale yellow.
    The trail and ribbon now use Brightness 1 and LightInfluence 0.15 (mostly unlit), so every ink keeps its
    hue in sun and shade.

## Engine gotcha found here

`ParticleEmitter:Emit()` places its particles where the emitter is **when the frame renders**, not where it
was at the call. Two emits from one attachment moved in between, in the same frame, land on the second spot.
In Edit mode even emits a few `task.wait()`s apart all landed on the final spot
(`screens/emit_test_all_at_last_spot.jpg`). So a bank holds SLOTS: each impact takes a slot that has not
emitted this frame (at most 16 per colour and size). `FXController.Particles` still moves one attachment per
colour, so same-colour effects in one frame stack on the last one. That is not fixed here; it's a follow-up.
(Fixed later on 2026-10-08: `FXController.Particles` has per-frame slots too, see `reference/particle_slots/`.)

## What changed

| Script | Change |
|---|---|
| `Client.Rendering.ProjectileRenderer` | requires `ShotVfx`. Round parts carry the trail. `Spawn` shrinks the head and prepares the trail. The first drawn frame starts the trail. `stepVisual` drops drips. `impact()` records the finish point + body hit. `releaseVisualParts` retires the round (trail fades) instead of pooling at once. `PlayImpact` → `ShotVfx:Impact` (the flat droplet burst and its `BURST_DURATION` are gone; bursts are only `PlayBurst` / `PlayExplosion` spheres). `PlayBeam` → `ShotVfx:Beam` (`beams`, `beamPool`, `stepBeams` are gone; lasers unchanged). `GetStats().Vfx`. Tier via `graphicsTier()` (reads FXController.Quality + SettingsController on demand: no new Loader dependency). Same public API. |
| `Client.Rendering.ProjectileRenderer.ShotVfx` (**new**) | the VFX: banks/slots, emitters built from the config, texture fallbacks (`ContentProvider:PreloadAsync`), trails, drips, globs, ribbons, tiers, `Step` into the renderer's BulkMoveTo lists. Pure helpers for specs. |
| `Shared.Config.ShotVfxConfig` (**new**) | all tuning + the pack's values |
| `Shared.Config.FXConfig` | `Recipes.PaintImpact` only (see above) |
| `ServerStorage.Tests.AudioFX["ShotVfx.spec"]` (**new**) | 19 tests on detached instances |

The pack itself (`Workspace.Model`) had **unanchored** ChocoVFX plates and TrailUno parts (CanCollide on),
which fell out of the world in every playtest, and it sat in the weapon showroom's space. At the user's request
(2026-10-08, 23:07 UTC) it was moved, unchanged and under the same name, to **`ServerStorage.Model`**: 8 parts,
14 emitters, 4 trails. No script refers to it; only ShotVfxConfig's header comment names it.

## Verified

- Tests: ShotVfx 19/19. AudioFX 128 / 0 / 1. Weapons 185 / 0 / 10. PaintVisual 90 / 0 / 1. Lobby/Showroom
  37 / 0. Full suite **3464 passed, 0 failed, 89 skipped** (43.6 s).
- Edit-mode preview (`preview.lua`, Workspace.ShotVfxPreview, not Archivable, removed after): `screens/`.
  - lime impacts: floor splat + standing splash + teardrops, body swirl burst
  - magenta trails with heads and drips
  - tangerine after the brightness fix
- The user's own playtest (TDM, TidewaterPlaza, 2026-10-08 22:37 UTC), read-only stats from WeaponController
  DevBridge `State` → `Renderer.Vfx`: 1236 rounds, 864 impact VFX (276 culled by distance, 0 lite), 4488
  drips, 3504 globs, 6 banks / 25 slots / 79 emitters, the charger ribbon live. Fallbacks in use: only the
  glowspark. No errors in the console. Screenshot `screens/live_user_playtest.jpg` (before the brightness fix:
  tangerine trails read pale yellow, which led to the fix).

- My playtest (TDM, TidewaterPlaza, Ink AK held through the WeaponController DevBridge "Trigger"):
  - Totals: 88 shots of mine, 2375 rounds in all, 1476 impact VFX, 706 culled, 2 over the frame budget.
  - The client loaded BOTH pack textures (Fallbacks empty), so the glowspark failure is Edit-mode only, or
    was temporary.
  - `screens/my_playtest_trails_before_light_fix.jpg`: the trails were still pale yellow against the sky,
    which led to LightInfluence 0.15.

- Final playtest after the lighting fix (Capture the Flag, TidewaterPlaza):
  - Totals: 92 shots of mine, 932 rounds, 396 impact VFX, 490 culled, 0 over budget, 1462 drips, 1596
    globs, 6 banks / 17 slots / 51 emitters.
  - Both pack textures loaded. The live trails had LightInfluence 0.15 and Brightness 1, and read in the ink
    colour. `screens/final_playtest_after_light_fix.jpg`.
  - No renderer / ShotVfx errors in the Studio log.
  - Studio playtests write XP / unlocks to the Studio test profile only.
- The first Edit preview logged one load failure of the fallback image `100490368720940`; a later
  PreloadAsync said Success. If both the pack texture and its fallback fail, that emitter shows nothing.

## Re-apply after an InkSync / Rojo overwrite

`code/`:
- `before/` (sources before), `new/` (after)
- `apply_renderer.py` (re-patches a fresh ProjectileRenderer; every anchor must match once)
- `ProjectileRenderer.patch` and `FXConfig.patch` (unified diffs)
- `server.py` (port 8812: GET serves `new/`, POST saves to `received/`)
- `checksum.py` (the `(h*31+byte) mod 2^32` checksum)

Studio checksums after this change:
- ProjectileRenderer: 676991234 → **1691360810**
- ShotVfx: **140785853** (new)
- ShotVfxConfig: **3901187793** (new). Before that: 145603304 before the impact colour fix, 173312135 before
  the ShotScale comment was corrected,
  632413202 before the header comment named ServerStorage.Model, and 3382159146 before the trail lighting fix.

## Second reference video (2026-10-08 7.11 PM recording)

The user asked to switch the impact to the one in a new recording, only if it wasn't already the current impact
apart from the team colour. Frame by frame, the recording is the pack's own ChocoVFX in pack green: star +
teardrops, glossy blob cloud, a ring of arcs on the floor with arcs above, gone after ~0.7 s, ~9 studs wide. That
is the impact the game already plays. `screens/video2_vs_ingame_splat.jpg` compares the two. So nothing was
swapped. The only differences are deliberate: team ink colour, 62 % size (`Impact.ShotScale`; 1 = the
recording's size) and Brightness 2. The ink-mesh globs stay. ShotScale's comment wrongly claimed a playtest
showed x1 "buried the view"; 0.62 was a design choice, and the comment now says so.
- ShotVfx.spec: **3035630487** (new)
- FXConfig: 3061161427 → **3641988875** (the coin-drop session then built its bonus-coin push on top)

## Impact colour = the ground paint (2026-10-08, user: "too dark")

Measured on screen (Tidewater, tangerine `#ff8a14`): the ground paint renders **(220,155,60)**, and the splat's
arcs and teardrops rendered **(182,101,11)**, a dark brown. Why: the splat art is mid grey (body 0.54 sRGB =
0.25 linear, shading bands 0.25, white highlights), particles multiply it by the ink, and at Brightness 2 the
body came out at half the paint's light. The pack's teardrops had LightEmission -2, which darkens them.

Calibration (Edit, same Lighting):
- A lit SmoothPlastic block in the raw ink renders (232,172,59), like the paint.
- Particles with a white texture, the ink whitened 18 %: brightness 1 renders (224,164,48).
- The splat sheet itself at Brightness 2 / 2.75 / 4: body median (163,109,47) / (194,124,36) / (213,147,59).
  (`screens/brightness_calibration_sheets.jpg`)

Now (ShotVfxConfig):
- SplatFlat / SplatFace / BurstSplat: Brightness 4.
- BurstSplat LightEmission 0.65 → 0 (its additive glow turned body hits gold).
- Swirl: Brightness 1.
- PuddleDrops: LightEmission -2 → 0, Brightness 1.6 → 1.
- The fallback still image: Brightness 1.
- ParticleColor: the ink whitened 22 % → 14 % over the life (the paint renders a little lighter and less
  saturated than the raw ink).

Playtest after (TDM, Tidewater): the splat measured median **(218,162,77)** next to paint **(219,159,63)**
(`screens/game_splat_matches_paint*.jpg`).

Edit-mode previews can't check this. Edit mode doesn't render every Heartbeat, so a slot reused on the next
step moves before its particles draw, and some impacts look missing. In play, every Step follows a rendered
frame. Use static sheets or a playtest to judge colour.

## All guns and utilities (2026-10-08, user: "start adding VFX to all the other guns and utilities")

The same ink look everywhere, each with its own twist:
- **Every gun:** a muzzle splash where the rounds leave: the burst splat, small and fast, teardrops along the
  shot, and 2 ink globs. ProjectileRenderer groups the rounds that leave together in one frame (within 0.6
  studs, same ink), so a shotgun blast is one bigger splash with more globs. It plays for local and remote
  shots, but not for remote rounds that arrive more than 0.3 s late.
- **Ink Sniper:** a bigger muzzle splash on the shot. While charging, an ink orb gathers at the muzzle, sized by
  the laser sight's width, pulsing and throwing off specks.
- **Ink RPG:** an ink trail behind the exhaust (under the smoke), ink drips, a big muzzle splash, and the
  fireball bursting in ink (the burst set at big scale + globs) alongside its fire.
- **Big impacts** (grenade, specials, rocket hits; size ≥ 6): the splat adds the burst Part's swirl, specks
  and sparks.
- **Ink Grenade** (BombVisuals): in flight, an ink trail (Trails.Grenade) and drips every 5 studs. The trail
  fades once it's slower than 8 studs/s. Every real bounce of its sim (≥ 6 studs/s into the surface) lays a
  small splat.
- **Ink Tempest** (SpecialVisuals): the canister trails ink and drips. The rain lays a small splat every
  0.12 s at a random spot under the cloud (raycast down).
- **Tidal Slam:** a ring of 16 ink globs bursts outward along the ground, on top of its big splat.

New code:
- ShotVfx: `Muzzle`, `Orb`, `Carry` / `Drop` (pooled invisible carrier parts with the trail, so the grenade's
  spinning parts never carry it), `Ring`, and the big-impact extras.
- ProjectileRenderer: the muzzle queue (flushed before `ShotVfx:Step`), the orb in `stepLasers`, the rocket's
  Carry / Drop and drips, the ink burst in `PlayExplosion`, and the additive API `CarryInk` / `DropInk` /
  `DripInk` / `PlayInkRing` / `PlayMuzzle`.
- BombVisuals / SpecialVisuals: an optional `effects` argument (BombVisuals.Effects). SubSpecialController
  builds it from ProjectileRenderer's ink API.
- Config blocks: Muzzle, Orb, Trails, ThrownDrip, Bounce, Ring, Rain. Emitters MuzzleSplat / MuzzleDrops.
  Sets Big / Muzzle.
- Spec: +5 tests (muzzle, big extras, carry/drop, orb, ring).

Re-apply: `code/apply_renderer2.py` (on top of apply_renderer.py's output) and `code/apply_utilities.py`
(before2/ → new2/), then the grenade hysteresis below. Pushed 2026-10-08 ~23:50 UTC after the user reopened
the WIP place. Checksums at that push (old → new):
- ShotVfxConfig 3901187793 → 1661799714
- ShotVfx 140785853 → 3297675568
- ProjectileRenderer 1691360810 → 3386484335
- BombVisuals 3831455488 → 3526274677
- SpecialVisuals 4100870565 → 2249414986
- SubSpecialController 2355141052 → 779733429
- ShotVfx.spec 3035630487 → 3456104694

Then:
- BombVisuals **1041475271**: playtest fix. A grenade rolling near 8 studs/s flickered its trail on and off
  every frame (the carrier timeline showed 1↔2 toggles). Now the trail starts at ≥ 8 studs/s and stops only
  below 4.
- ShotVfx.spec **1701343581**: +3 tests. The grenade's trail, drips, bounce splats and drop. The slam ring.
  The canister trail and drips until the cloud. Both modules without effects. Spec 27/27.

Verified:
- AudioFX 139/0, Weapons 185/0, Bombs 23/0, Specials 28/0.
- Full suite **3479 passed, 0 failed, 89 skipped**.
- Playtests (TDM, Tidewater):
  - The AK's muzzle splash shows at the gun (`screens/allguns_ak_muzzle.jpg`).
  - My two grenades were predicted and adopted, and carriers came and went with each throw.
  - A rotation round with 3 bot snipers, over 20 s: +22 beams, up to 3 charge orbs at once, a carried
    grenade trail, +302 impact VFX, +1738 globs, +953 drips, up to 76 live globs. No errors.
- An Edit-mode check of SpecialVisuals with recorded hooks: the slam ring 1. The canister Carry 30/30 frames
  and Drip 3. Drop when the cloud forms. Rain splats 15 in ~2 s.
- Not seen in a playtest: an RPG round (no bot carried one). Its paths are PlayExplosion → Impact, and the
  rocket's Carry / Drop. Those are the same tested functions.

**Texture access is intermittent.** In this session the play client's
`ContentProvider:GetAssetFetchStatus` said **Failure** for the splat flipbook `109217745540546` and the
glowspark `7922645282`. The earlier session loaded both. The fallbacks took over as designed: the group's still
splat, which grows and fades. The real fix is on the asset side: the owner (purpl3_dev) shares the asset with
group 342089293 / the experience, or sends the PNG so the user can upload it to the group (then swap the id in
ShotVfxConfig).

## The original splat, for real (2026-10-08 ~00:15 UTC; user: "Why is the impact vfx changed ... like how it originally was")

Cause:
- The user's recording showed the pack's animated splat. In game they saw the FALLBACK, the still group splat.
- The play client's `GetAssetFetchStatus` said Failure for `109217745540546`, and
  `AssetService:CreateEditableImageAsync` said "no permission to load asset".
- Later even Studio Edit failed: the earlier successes were Studio's cache. Live servers could never have loaded
  it.

Fix (the user: "do anything to bring back the impact like the video"):
- Rebuilt both textures from Roblox's 700 px thumbnails of them: the same 4x4 frames, resampled to 1024 px
  (the glowspark to 512). Files are in `pack/` (`InkSplatFlipbook_1024.png`, `InkGlowSpark_512.png`; the
  previews `*_preview_700.png`).
- Uploaded them to the group: `rbxassetid://123316620726866` (splat flipbook) and
  `rbxassetid://123764232040297` (glowspark).
- `ShotVfxConfig` points SPLAT_FLIPBOOK / GLOW_SPARK at them; the artist's ids are kept in comments. The
  fallbacks stay for the moderation wait.
- The spec reads the texture ids from the config.
- Checksums: ShotVfxConfig **3444505355**, ShotVfx.spec **2844260540**. AudioFX 142/0.

### Then: the artist's ORIGINAL files instead of the rebuild (2026-10-09 ~00:30 UTC)
- Roblox's asset delivery serves both pack textures publicly (`assetdelivery.roblox.com/v1/assetId/<id>` →
  CDN location), even though games can't USE them. Downloaded the originals: the splat flipbook 1024×1024
  (88 KB) and the glowspark 600×600 (`pack/original/`).
- Uploaded them like the game's other images (owner LiamBorn): **`rbxassetid://92734552606620`** (splat
  flipbook) and **`rbxassetid://118023948914656`** (glowspark). ShotVfxConfig points at them (**1176930092**).
- The two rebuilds (123316620726866 / 123764232040297) are unused.
- **ShotVfx fix (2803255381):**
  - `ContentProvider:PreloadAsync({"rbxassetid://…"})` (a STRING) reported Failure for the fresh uploads.
    `PreloadAsync` on an emitter carrying the texture said Success, `GetAssetFetchStatus` said Success, and
    the particles drew them.
  - So ShotVfx now preloads through probe emitters, and draws the pack's art unless a texture is KNOWN to
    fail: status unknown = the art, never the still fallback.
  - Spec updated (**4221733753**).
- Verified: AudioFX 142/0 and the full suite **3479/0/89**. In a playtest, both textures were Success with no
  fallback in use, and the animated glossy splat bursts on the paint in team ink
  (`screens/original_splat_back_*.jpg`).
