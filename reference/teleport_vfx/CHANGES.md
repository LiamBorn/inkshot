# Teleport (Super Jump) ink VFX (WIP place, 2026-10-09)

The user's request, given with two recordings of the original INKWAVE (`Screen Recording 2026-10-08 at 8.41.14 PM.mov`
is what an enemy sees, `8.43.00 PM.mov` is the jumper's own view):
- The teleport is when a player clicks a teammate on the map and goes to them. The request was for:
  1. the bullet trail with a little ink goo while the player travels to the teammate;
  2. the impact when the player lands;
  3. the area VFX that shows where the player will land, redesigned with the new VFX (the commSplats2 pack look,
     see `reference/shot_vfx/CHANGES.md`).

The work followed the `roblox-weapon-vfx` skill (`~/.claude/skills/roblox-weapon-vfx`).

## The references, measured (`frames/`)

- **v1, enemy view** (4.7 s, 59 fps, 1018x1214).
  - A pink launch column with ink teardrops rising in it.
  - The jumper's arc is a dotted line of pink teardrops across the sky (`v1_b.jpg` 1.3–2.2 s). The drops hang, then
    slowly fall.
  - The jumper lands with a pink splash.
- **v2, jumper view** (7.1 s, 59 fps, 2450x1534).
  - The launch is a translucent lime column wrapping the squid (`v2_launch.jpg` 0.45–0.75 s).
  - The flight shows speed lines, with beads trailing below the squid and big glossy ink blobs falling with it on
    the way down (1.8–2.1 s).
  - The landing area is concentric rings on the ground.
  - The landing (2.2 s, 3.7 s) is glossy ink globs bursting out plus ring ripples.
  - The landing marker is a translucent team-colour column with a ring on the ground (2.5–3.5 s). It follows the
    target: a teammate was jumping to the recording player.

## What the game had (before)

- `MapController.JumpMarkers` handles SuperJumpEvent on every client. It draws a flat ring (HandleAdornment), a thin
  light column (radius 0.35, 90 studs tall) and expanding ring pulses every 0.12 s during the flight.
- `FXConfig.Recipes.SuperJumpLaunch` / `SuperJumpLand`: old-style droplets, a ground ring, a splash and a mist, plus
  the sounds and the 0.35 shake.
- The jumper is moved on the server along `SuperJumpMath`'s arc. Clients only see the body move.

## Design (client only, purely visual)

All tuning is in `ShotVfxConfig.SuperJump` (plus `Trails`, `DripStyles` and `Fields`).
- **Flight**:
  - Everyone else sees the round's ink trail (preset `SuperJump`, 2.2 studs wide, 0.42 s) following the visible
    jumper.
  - The jumper's own camera rides right behind them, so they get a thin, short one (`SuperJumpSelf`, 0.7 / 0.1 s)
    that doesn't smear ink over their view.
  - Each frame the jumper has moved at least 1.6 studs (`DropsEvery`), the pack's teardrops (`TrailDrops`, ShardDrop
    texture) hang along the arc and slowly fall. That gives the dotted arc of v1, visible up to 420 studs away.
  - Every 6 studs, a drop of ink-mesh goo (`DripStyles.JumpGoo`: bigger, hangs, then falls) drips off.
  - The trail follows the body the player actually sees (MapController's `feetOf`). When that body isn't streamed
    in, it falls back to the server's arc, recomputed from the event (`JumpMarkers.arcPoint` = SuperJumpMath's
    formula).
- **Launch**: an ink splash pointing up (the muzzle splash at scale 1.1) and a flat swirl ripple (`SwirlFlat`: the
  pack's "Meh32" swirl ring lying on the ground).
- **Landing marker** (public, the redesign):
  - The flat ring stays as the warning.
  - The light column is replaced by an ink column. ShotVfx `Field` draws three FaceCamera beams in the trail's
    lighting (a faint wide glow, a soft body and a brighter core) that breathe a little. One or two flat beams looked
    like a plank up close.
  - Teardrops (`RiseDrops`) and shiny specks (`RiseSpecs`, the pack's specs) climb the column from 8 points on a ring
    and its middle.
  - The ring pulses are replaced by flat swirl ripples: every 0.55 s during the charge and every 0.3 s in flight.
  - It still follows the teammate during the charge.
- **Landing**:
  - When the visible jumper comes within 3.5 studs of the landing spot (at most 0.3 s after the Land event), the
    big splat plays (size 6.5 ≥ BigSize: the pack's ground splat plus swirl, specks, sparks and 1.75x globs).
  - A ring of 16 ink globs races out along the ground (the slam's Ring), and a flat swirl ripple plays.
- **FXConfig**: SuperJumpLaunch / SuperJumpLand keep their sounds, the shake and a soft mist. Their old droplets,
  rings and splash lines are gone, so the ink isn't doubled.

## Code

| Script | Change |
|---|---|
| `Shared.Config.ShotVfxConfig` | Emitters `TrailDrops`, `SwirlFlat`, `RiseDrops`, `RiseSpecs`; Sets `JumpTrail`, `JumpRipple`; Trails `SuperJump`, `SuperJumpSelf`; new blocks `SuperJump`, `DripStyles`, `Fields`. |
| `Client.Rendering.ProjectileRenderer.ShotVfx` | `Drip(..., style?)`; `PlaySet(position, direction, color, set, scale?, range?)`; `Field(key, position, radius, color, preset)` (pooled part, rate emitters on a ring, column beams, fade, pool); `GetStats().Fields`; Clear / Destroy / SetTimeScale cover fields. |
| `Client.Rendering.ProjectileRenderer` | `DripInk(..., style?)`, `PlayInkSet`, `FieldInk` (additive API). |
| `Client.Controllers.MapController.JumpMarkers` | Optional `effects` + `localId`. Flights (trail / teardrops / goo, landing when the body is down), launch splash, marker field + ripples. `JumpMarkers.arcPoint`. Without effects it is unchanged. |
| `Client.Controllers.MapController` | Requires ProjectileRenderer (new dependency) and wires the effects. |
| `Shared.Config.FXConfig` | SuperJumpLaunch / SuperJumpLand visual lines changed to a mist. |
| `ServerStorage.Tests.AudioFX["ShotVfx.spec"]` | Adds 4 tests (presets, PlaySet, Field, goo). |
| `ServerStorage.Tests.SuperJump.Map["JumpMarkers.spec"]` (**new**) | 7 tests with recorded effects. |

Re-apply after an overwrite: `python3 -I code/apply_teleport.py <pulled sources> <out>`. It uses `code/parts/`, and
every anchor must match exactly once. The specs are whole files in `code/new/`.

Checksums (old → new):
- ShotVfxConfig 1176930092 → 2323902889 → **4072036820** (the marker column went from two beams to three after the Edit preview)
- ShotVfx 2803255381 → 4125912750
- ProjectileRenderer 3386484335 → 3156720932
- JumpMarkers 4217911474 → 2467937157
- MapController 477691942 → 3897654914
- FXConfig 2610694578 → 676178875
- ShotVfx.spec 4221733753 → 1303689831
- JumpMarkers.spec (new) 1351117111

## Verification (2026-10-09)

- Pushed after the user stopped their playtest. Every target's checksum matched the pull, all files compiled
  (loadstring), and FreshRequire loaded every module.
- **Specs:**
  - ShotVfx 31/0 (+4), JumpMarkers 7/0 (new; 8 with MapHelpers' reasonText), MapHelpers 18/0, SuperJump 94/0/2.
  - Full suite **3493 passed, 0 failed, 89 skipped** (43 s).
- **Playtest** (Capture the Flag, TidewaterPlaza). I jumped to a teammate through `MapController.DevBridge:Invoke("Select", 1)`. A RenderStepped log of
  `WeaponController.DevBridge State.Renderer.Vfx` showed:
  - the marker field from the charge (0.37 s);
  - the trail carried from the launch (1.24 s) along the arc (root y 12 → apex 55.7 → 2.9);
  - the carrier dropped and the field gone on touchdown (2.42 s);
  - bots' super jumps and grenades adding fields and carriers later.
  The console showed no errors.
  - Studio ran at ~15 fps in the background, and play `screen_capture`s timed out or came seconds late, so the
    playtest gives no in-flight picture.
  - `RunService:Pause()` from a client execute_luau returned without error but didn't pause play solo; the playtest
    then ended (the user or the pause).
- **Edit preview** (`~/.claude/skills/roblox-weapon-vfx/scripts/studio/teleport_preview.lua`: the real JumpMarkers
  and ShotVfx on a test floor, an observer's view, frozen with HoldAt). Screens are in `screens/`:
  - `marker_ink_column_preview.jpg`: ring, three-beam ink column, rising teardrops, a flat swirl ripple.
  - `flight_dotted_arc_preview.jpg`: the dotted teardrop arc with goo. Frozen Edit trails don't show the ribbon.
  - `landing_0.18s_preview.jpg` / `landing_0.37s_preview.jpg`: the big splat, the glob ring racing out, the
    column fading.
  - `running_marker_and_trail_preview.jpg`: live, with the ribbon trail and goo.
  - `marker_column_before_soft_beams.jpg`: the two-beam plank that led to three beams.
- **Preview gotchas found:**
  - The `Camera` culling uses the Edit camera, so park it near the preview first: the first ripples were culled at
    700 studs.
  - Rate emitters only emit while Studio renders, so let the preview run a cycle before the first freeze.
  - A HoldAt below the current cycle time freezes at once; wait for a new cycle (T < 0.6) before setting it.
- **Not checked:**
  - Colour on a real map next to paint. The ribbon and teardrops reuse calibrated values (trail Brightness 1 /
    LightInfluence 0.15, teardrops like PuddleDrops), but the column beams and the field particles are new and were
    only seen in Edit lighting.
  - The local jumper's thin trail on screen.
