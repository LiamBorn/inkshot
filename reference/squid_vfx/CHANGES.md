# Squid-mode VFX (WIP place, 2026-10-08)

The user's request: "Add the new vfx for when a user enters squid mode (See Video Reference of how to do it) … Make
sure to use the new VFX tho that you've used for teleporting to another player, shooting trails, and impacts".
The reference is `~/Desktop/Screen Recording 2026-10-01 at 8.33.57 PM.mov` (3.1 s, 60 fps, the player's own camera,
lime ink).

## What the video shows (frames/, screens/reference_dive_1.56s.jpg)

- **Entering squid form / diving into ink** (0.0–0.3 s, 1.45–1.75 s): a crown of about 25–30 glossy ink spheres
  bursts out of the ink and falls back in within about 0.4 s. It sits under two pale, whitish swirl rings lying on
  the ink, plus a few small white bubble rings.
- **Swimming** (0.3–2.3 s): the squid is a see-through ghost. Behind it, pale flat rings now and then and a few
  small hopping globs. No teardrops.
- **Popping out as a kid** (2.4–2.5 s): a few globs at the feet and a ring, smaller than the dive.
- **Not squid VFX:** the four-point sparkles throughout come from "Special ready!" (the game already has
  SpecialGlow). The big bubble around the kid's head at 2.95 s also belongs to something else.

## Mapping onto the game

| Moment | Code path | Before | Now |
|---|---|---|---|
| Kid → squid | MovementController FormChanged → FXController `FormSplash` (remote: CharacterVisualController FormChanged) | pack Muzzle splash up + one swirl ripple | 22 ink-mesh globs (lit sphere globs, `Land`), DiveRipple ×2 (0.62, 1.1), Bubbles |
| Into own ink (not right after a form change) | `Dived` → `DiveSplash` | same as above, smaller | same as FormSplash |
| Out of ink | `Emerged` → `DiveSplash` ×0.7 | | ×0.7 (skipped if a local splash played < 0.15 s before) |
| Squid → kid | FormChanged → `FormSplash` ×0.6 | | ×0.6 |
| Ledge pop | `LedgePopped` → `DiveSplash` | | same (deduped with its Emerged) |
| Swimming on floor ink | `SwimWake` (local every 0.1 s, remote WakeRate) | teardrops (`Wake`) | DiveRipple ×0.4 on 30 % of wakes + 1 glob on 40 % |
| Swimming on a wall | `SwimWake` | teardrops | `WallWake` = the old teardrops (unchanged look) |

**Where the splash sits.** FXController `squidSurface` finds the floor within 3.5 studs under the squid, else the
nearest wall within 4 studs (8 horizontal rays plus the velocity's way). The splash plays there, facing that surface's
normal (`PlayOptions.Surface` + `Normal`). Before, the `Ground` lines raycast down 30 studs, which put a wall
swimmer's ripple on the floor below the wall. Wakes use the floor ray only: no floor means `WallWake`.

**One splash per moment (local).** Squid → kid while in ink fires FormChanged and then Emerged. A ledge pop fires
Emerged and then LedgePopped. Before, both splashes played. Now the first plays and anything within 0.15 s is
skipped (`LOCAL_SPLASH_GAP`). Movement already suppressed Dived right after a form change (DiveFxFormGrace).

**Cost.** Other players' splashes throw all 22 globs within 40 studs of the camera, scaling down to 30 % at the tier's
EffectDistance (`PlayOptions.Count`). The FX tier's CountScale applies on top (Low 0.35, Medium 0.65). The bubbles and
the second ring need Medium or better. ShotVfx's glob cap (120 live, oldest dropped) still holds.

## Deliberate differences from the reference

- The rings are the pack's swirl ring (Meh32) in a **pale sheen** of the paint: tint = paintTint(ink) mixed 30 %
  toward white. The bubbles use the same ring art at 0.5–0.9 studs, facing the camera, flipbook at 8 fps so they
  hold as a ring and then pop, mixed 60 % toward white. This is the one place that mixes white into ink since the
  paint match: it's a highlight lying on the swimmer's own ink, which the reference draws whitish.
- The globs are the game's own ink-mesh globs (lit sphere meshes, Stretch 1.7), as in impacts and death bursts.
- The floor wake no longer kicks up teardrops (the video has none). They stay on walls.
- The squid's see-through look while swimming was already in the game (CharacterVisualController), so it's
  unchanged.

## Changes

| Script | Change |
|---|---|
| `Shared.Config.ShotVfxConfig` | `EmitterSpec.Sheen`. Emitters `SwirlSheen` (SwirlFlat's pack values + Sheen 0.3) and `InkBubbles`. Sets `DiveRipple`, `Bubbles`. |
| `Client.Rendering.ProjectileRenderer.ShotVfx` | buildEmitter mixes the paint tint toward white by `Sheen`. `Globs(…, land?)`: plane = the axis, so each glob ends where it falls back through the surface. |
| `Client.Rendering.ProjectileRenderer` | `PlayInkGlobs(…, land?)` passes it on (additive argument). |
| `Shared.Config.FXConfig` | InkLine `Land`, `Chance`. New FormSplash / DiveSplash / SwimWake; `WallWake`. |
| `Client.Controllers.FXController` | `squidSurface`, `playSquidSplash`, `playWake`. PlayOptions `Surface`, `Count`. playInk `Chance` and `Land`. The form / dive / emerge / ledge / wake handlers (local and remote) go through them. Stats `Wakes` counts WallWake too. |
| `ServerStorage.Tests.AudioFX["ShotVfx.spec"]` | +2: squid sets and sheen colour; landing globs on a floor and a wall. |
| `ServerStorage.Tests.AudioFX["Quality.spec"]` | +1: squid splashes / wakes. The ink-line check validates `Chance`; WallWake is in the new-look list. |

Re-apply after an overwrite:
1. `python3 -I code/apply_squid.py <pulled dir> <out>`, plus `code/apply_squid_specs.py` for the specs. The pulled
   files are named as in `code/received/`.
2. Edit-mode look: `~/.claude/skills/roblox-weapon-vfx/scripts/studio/squid_preview.lua` (copy in `code/`).

Checksums (old → new):
- ShotVfxConfig 4087126007 → **3555295079**
- ShotVfx 3531967013 → **3260626608**
- ProjectileRenderer 3760674360 → **2351698750**
- FXConfig 1237366420 → **3484941863**
- FXController 1160396509 → **1080164577**
- ShotVfx.spec 2293290285 → **988836246**
- Quality.spec 325508654 → **3091649332**

## Verification

- **Specs:**
  - ShotVfx 39/0, Quality 12/0, AudioFX 156/0 (1 skipped), Squid 71/0 (3 skipped), JumpMarkers 8/0, Specials 32/0
    (2 skipped).
  - Full suite: 3873 passed, 1 failed, 90 skipped. The failure is Lobby/LobbySpawnShine, the tween-timing spec that
    fails when Studio isn't in front.
- **Edit preview** (`squid_preview.lua`, lime floor and wall): the crown of globs and the pale rings on the floor, and
  on the wall. At 0.3 s nearly all globs had already landed, while the video still has them flying, so they were
  retuned: Spread 70 → 50, Speed {8, 15} → {10, 16}. The bubbles were too small: 0.3–0.65 → 0.45–0.9 studs, flipbook
  20 → 8 fps. Screens: `preview_dive_0.12s.jpg`, `preview_dive_0.30s_before_tune.jpg`.
- **Live** (TidewaterPlaza, Team Deathmatch with bots, tier High):
  - Kid → squid in own (Friendly) ink: FormSplash, 22 globs near the feet (0.4–1.4 studs up, up to 1.8 out), no
    DiveSplash.
  - Squid → kid in ink: FormSplash ×0.6, 14 globs, and the Emerged splash skipped.
  - Swimming across ink and dry floor: DiveSplash ×3 and SwimWake ×4.
  - Fallbacks 0, no console errors.
  - Screens: `live_1.jpg` (own globs behind the ability bar), `live_2_bot_dive_right.jpg` (a teammate bot's dive:
    globs + pale swirl rings).
  - Live globs reached 114 of the 120 cap in the busy bot round. That led to the distance-thinned remote count
    (pushed after the playtest). The AudioFX / Squid specs still pass, but no spec covers the thinning and it wasn't
    re-measured live.
- **Not verified live:**
  - a wall dive (preview only);
  - the far-splash glob thinning;
  - the Low / Medium tiers.
