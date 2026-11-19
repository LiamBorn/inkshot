# Paint match: impact and trail colours = the ground paint (WIP place, 2026-10-09)

User: "Fix the colors of the impact to match the paint that lands on the ground, and if the trail isn't the same".

## Diagnosis

- **Where the paint's colour comes from.** PaintRenderer draws paint as `Texture` "InkPaint" instances
  (ColorMapContent = EditableImage) on the map parts. They hold the palette colour (fresh; dry = × 0.9; ± 5 % tone)
  and are lit like the floor. The VFX use the same palette (ReplicatedStorage.PaintOwners / Teams, after
  InkPalette's colour-blind remap), so the source colour was never the problem.
- **What differed was the look.**
  - Impacts were drawn unlit as the ink whitened 14–22 % at Brightness 4 (tuned for tangerine only, 2026-10-08).
  - Trails and ribbons were drawn at Brightness 1, LightInfluence 0.15 and LightEmission 0.1.
- **Live frame** (`screens/live_mismatch_before.jpg`, TestArena):
  - blue paint (52,117,235) vs the blue splat body (54–72, 99–117, 216–221): greyer and paler;
  - tangerine paint (222,156,60) vs the splats (199,144,61) with gold highlights.

## Calibration (Edit; the maps' Lighting is static, so Edit lighting = play lighting)

`~/.claude/skills/roblox-weapon-vfx/scripts/studio/calibrate_paint_match.lua`. Per team ink (all 10 TeamConfig
inks), it builds a floor part with an EditableImage Texture, exactly like PaintRenderer, next to particle and beam
variants, then measures with `scripts/image/huepx` (median of the ink's hue).

| Ink | Paint | Raw-ink particle (unlit) | Lit particle | Trail now |
|---|---|---|---|---|
| #ff8a14 | (231,171,57) | (223,146,12) | (243,192,21) | (238,191,59) |
| #2f5bff | (49,112,243) | (35,92,223) | (55,135,246) | (83,146,241) |
| #18d48c | (22,219,189) | (13,204,152) | (21,234,202) | (51,228,200) |
| #8a3cff | (155,64,243) | (147,53,225) | (188,83,247) | (189,107,243) |

The other six inks agree (`screens/calibration_grid_1.jpg`).

**Model.** I fitted against the unlit particles, which give the display curve. In linear light the paint shows
**Gain × ink + Lift** per channel: Gain (1.183, 1.366, 1.882), Lift (0, 0.0043, 0.0224). That is the sun plus a
bluish sky that lifts blue most. A white mix can't produce it: it lifts red and green as well, which turns blue
pastel.

**Paint look** (`ShotVfxConfig.PaintLook`, `ShotVfx.paintTint`): every ink-coloured particle, trail and beam is
drawn unlit with tint = (Gain × ink + Lift) / 2 at Brightness × 2. Second grid (`screens/calibration_grid_2_paintlook.jpg`):

| Ink | Paint | Paint-look disc | Paint-look beam | Old trail |
|---|---|---|---|---|
| #ff8a14 | (231,171,57) | (231,172,44) | (231,172,44) | (238,191,59) |
| #2f5bff | (49,112,243) | (38,113,243) | (38,113,243) | (83,146,241) |
| #18d48c | (23,218,188) | (14,222,196) | (14,222,196) | (51,228,200) |
| #f2e312 | (224,225,35) | (227,227,41) | (228,228,44) | (235,234,58) |
| #8a3cff | (155,64,243) | (161,66,244) | (161,66,244) | (189,107,243) |
| #10d2e6 | (16,217,235) | (8,221,239) | (10,221,240) | (41,228,237) |
| #ff4150 | (229,72,115) | (231,77,129) | (231,77,129) | (238,115,146) |
| #a6f01a | (181,229,47) | (187,232,53) | (187,232,53) | (205,236,71) |
| #e02cd8 | (217,47,231) | (221,46,235) | (221,46,235) | (230,86,233) |

- The largest channel error per ink is now 4–14/255, and the main channels are within 6. Before it was 20–45.
- The splat flipbook's body is mid-grey (0.25 linear): at Brightness 4 × 2 with the paint tint, its body =
  Gain × ink + Lift, the paint.

## Changes

| Script | Change |
|---|---|
| `Shared.Config.ShotVfxConfig` | `PaintLook` (Gain, Lift, Scale 2). ParticleColor without white mix. Trail / Beam / marker column: LightEmission 0, LightInfluence 0; trail colour keys without white mix. |
| `Client.Rendering.ProjectileRenderer.ShotVfx` | `ShotVfx.paintTint`. Every emitter's colour = the paint tint, Brightness × Scale (fallbacks too). Round trails, charger ribbons and the marker's field beams: paint tint, Brightness × Scale. |
| `...SubSpecialController.SpecialVisuals` | The Tempest rain: paint tint, Brightness × Scale. |
| `ServerStorage.Tests.AudioFX["ShotVfx.spec"]` | +2: paintTint for the 10 inks (tint × Scale = Gain × ink + Lift, blue stays bluer than green / red), and emitters / trails / ribbons drawn in it. |

Ink-mesh globs, drips and round heads are lit Parts in the raw ink, lit like the paint: unchanged. The jump
marker's ring adornment, a warning, is unchanged.

Re-apply: `python3 -I code/apply_color.py <pulled> <out>`. The spec is a whole file in `code/new/`. Checksums
(old → new):
- ShotVfxConfig 154030426 → **4087126007**
- ShotVfx 1302877188 → **3531967013**
- SpecialVisuals 3883465846 → **4138220150**
- ShotVfx.spec 1747418669 → **2293290285**

## Verification

- **Specs:** ShotVfx 37/0, Quality 11/0, Specials 28/0/2, JumpMarkers 8/0.
- **Full suite:** 3506 passed, 3 failed, 89 skipped. The 3 failures are Lobby/LobbySpawnShine ×2 and UIKit/UiFx
  Button. Per the UI session, they're tween-timing specs that fail whenever the Studio window isn't in front. No
  VFX file is involved, and they passed in the 3501/0 run before.
- **In game: verified (2026-10-09, TestArena, Team Deathmatch, tangerine #ff8a14 vs blue #2f5bff).**
  - FXController's DevBridge `Play("PaintImpactBig", {Radius = 4})` was played every 0.1 s at two floor points, with
    FX tier Low so the recipe's mist was off. The camera was parked (it hadn't moved in 1 s).
  - Captures: `screens/check_before.jpg` / `screens/check_after.jpg`. Measured with `diffpx` (only the pixels the
    splat drew) and `huepx` (paint beside it):

    | | splat body (median, p25–p75) | floor paint beside it |
    |---|---|---|
    | tangerine | (225,163,78), (215,152,57)–(226,170,83) | (225,162,82) |
    | blue | (35,114,245), (29,80,233)–(53,152,253) | (34,96,235) – (61,127,237) fresh to dry |

  - Trails: thin, see-through streaks, so these are noisy (`screens/check_trails.jpg`).
    - Blue trail core (30–53, 103–117, 241–243) vs blue floor paint (49,120,234).
    - Orange trail (214,148–154,64–68) vs orange floor paint (222–225,162–163,82–103).
    - The old trail was (238,191,59) on the calibration grid.
- **Earlier live runs:** two measuring playtests were stopped from outside before the "after" frame. The first
  also used radius 3.4 through FXController `Play`, which counts as a small paint impact (mist only).
- **Recipe notes for next time:**
  - Wait until the deploy drop has settled (the camera moved 6 studs once).
  - Play captures arrive up to ~30 s after the call (Studio drawing in the background).
  - Reset the FX tier with DevBridge `SetTier "Auto"`.
