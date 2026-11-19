# VFX audit: every remaining old effect → the new ink look (WIP place, 2026-10-09)

User: "Now inspect all the other weapons and abilities, and anything that has VFX and if it still has the old VFX
change it to the new VFX style." The new style is the user's commSplats2 pack look in ShotVfx: the pack's splat,
swirl ring, teardrops, glowing sparks and specks, plus the game's ink-mesh drips and globs, all in team ink. See
`reference/shot_vfx/CHANGES.md` and `reference/teleport_vfx/CHANGES.md`.

## Inventory (what draws effects, and what was old)

Searched every script for `ParticleEmitter` / `Beam` / `Trail` creation, `playRecipe(` / `FXController:Play(`,
sphere meshes, and assets with built-in emitters. The only built-in emitters are the pack itself
(`ServerStorage.Model`). Every effect is code.

| Source | What | Before | Now |
|---|---|---|---|
| ShotVfx (rounds, impacts, muzzle, beams, orbs, grenade / RPG / canister trails, slam ring, rain splats, Super Jump) | — | new | unchanged |
| **FXConfig.Recipes** (FXController's particle styles: plain circle / ring / smoke textures) | DeathBurst, HitSplash, HitSpark, ImmuneSpark, FormSplash, DiveSplash, RespawnPop, SpecialReady, SpecialGlow, SwimWake, WallDrip, InkDrip, LandSplash, JumpSplash, PaintImpactBig, Explosion, MuzzleSplash, DryFire | **old** droplets, globs, splashes, rings, flashes, sparkles, sparks, bubbles, wisps | **`Ink` lines**, see below |
| FXConfig.Recipes PaintImpact / SuperJumpLaunch / SuperJumpLand | — | mist (converted earlier) | unchanged |
| FXConfig.Recipes CoinBurst / CoinPickup / CoinSplat | the coin drop's gold | gold (the coin-drop session's) | unchanged: gold coins, not ink, owned by that session |
| ProjectileRenderer.PlayExplosion (Ink RPG) | fireball | pack burst + **old** solid ink core sphere, **old** plain glob and shockwave-ring particles, fire, smoke, sparks, flash, light | pack burst (deduped) + the fireball's fire, smoke, sparks, white-hot flash and light |
| ProjectileRenderer.PlayBurst | "blaster bursts" (only PlayExplosion called it) | **old** solid ink sphere | the pack's ink burst |
| SpecialVisuals: Tidal Slam | shockwave | **old** expanding Neon cylinder | the pack's swirl ring lying flat, as wide as the blast (bank 8); the cylinder only without effects |
| SpecialVisuals: Ink Tempest rain | rain under the cloud | **old** plain streaks (blank texture) | the pack's teardrops falling (`Emitters.RainDrops`, 90/s) |
| SpecialVisuals: Ink Tempest cloud | puff model | ink-tinted cloud parts | unchanged (a model, not an effect) |
| BombVisuals | grenade body pulse, danger ring | gameplay telegraphs | unchanged |
| Laser sights, grenade arc preview, map / jump marker ring | aim and warning telegraphs | — | unchanged |
| FXController.ScreenFx / SpeedLines | screen effects (flash, blur, speed lines) | UI | unchanged |
| CharacterVisualController.Puppet | the squid's ink mound | character model | unchanged |

## The recipes now (FXConfig.Recipes)

A recipe can carry an `Ink` list (`FXConfig.InkLine`). Each line's Kind is Set, Splat, Globs, Ring or Drip, placed
like the old lines (Direction / Ground / Offset / MinQuality). FXController plays each line through
ProjectileRenderer's ink API: PlayInkSet, PlayInkSplat, PlayInkGlobs, PlayInkRing and DripInk. Each recipe's old
`Lines` were cut to soft mists only.

| Recipe (moment) | New look |
|---|---|
| DeathBurst (splatted) | the burst Part at bank 1.8 (swirl, splat, sparks, specks), 9 ink globs thrown up, a swirl ripple and a glob ring on the ground; sound + mist kept |
| HitSplash (any body hit near the camera) | `Hit` set (the burst's splat + teardrops) at 0.4 along the shot |
| HitSpark (my confirmed hit) | `Sparks` (the pack's glowing sparks) + `Drops` (teardrops), back toward me |
| ImmuneSpark (blocked hit) | `Sparks` in the immune grey |
| FormSplash (kid ↔ squid) | a small splash up (`Muzzle` 0.62) + a swirl ripple |
| DiveSplash (dive / emerge) | a smaller splash (`Muzzle` 0.4) + ripple |
| RespawnPop | a big swirl ripple, a splash up, shiny specks (`Glint`) |
| SpecialReady / SpecialGlow | specks + ripple / one rising speck (`Shimmer`) per trickle |
| SwimWake | `Wake`: little teardrops kicked back (new emitter `WakeDrops`) |
| WallDrip / InkDrip | ink-mesh drips (the rounds' drips) |
| LandSplash / JumpSplash | teardrops (+ ripple on landing) |
| PaintImpactBig (big paint: bombs, specials, rockets, full-charge charger ends) | the pack's splat at the paint radius (drawn once, see dedupe) |
| Explosion (bombs, slams) | sound, shake, blur and mist only: the ink is BombVisuals' / SpecialVisuals' (pack splat, glob ring, swirl ripple) |
| MuzzleSplash | a mist on High only: the splash is the renderer's (every spawned round) |
| DryFire (empty trigger) | a dry sputter of grey teardrops (`Sputter`) |

**Big-impact dedupe:** a bomb's own splat and its paint's PaintImpactBig are one splash, and either may arrive
first. ProjectileRenderer draws a big impact (size ≥ 4) of the same ink within 0.6 × its size of one drawn in the
last 0.5 s only once (`ShotVfxConfig.Impact.Dedupe`). This applies in PlayImpact, PlayInkSplat, PlayBurst and
PlayExplosion.

## Code

| Script | Change |
|---|---|
| `Shared.Config.ShotVfxConfig` | Buckets + 3 / 5 / 8 (ripples only; impacts stop at 1.8); `Impact.Dedupe`; emitters `WakeDrops`, `RainDrops`; sets Hit / Sparks / Drops / Glint / Shimmer / Wake / Sputter; `Rain.DropRate`; `Slam` |
| `Client.Rendering.ProjectileRenderer.ShotVfx` | `Globs(position, direction, color, count, scale?, speed?, spread?)` |
| `Client.Rendering.ProjectileRenderer` | `PlayInkSplat`, `PlayInkGlobs`, big-impact dedupe; PlayBurst → pack burst; PlayExplosion without the ink sphere / old globs / old ring (ExplosionFx lost its Globs / Ring emitters) |
| `Shared.Config.FXConfig` | `InkLine` type, `Recipe.Ink`; 18 recipes converted (see above) |
| `Client.Controllers.FXController` | `playInk` + playRecipe plays `recipe.Ink` (pcall: cosmetic) |
| `Client.Controllers.SubSpecialController.SpecialVisuals` | slam swirl ripple with effects.Spray; rain from `RainDrops` |
| `...SubSpecialController.BombVisuals` | `Effects.Spray` (optional) |
| `Client.Controllers.SubSpecialController` | wires Spray → PlayInkSet |
| `ServerStorage.Tests.AudioFX["Quality.spec"]` | recipes may have only Ink; ink lines name real sets; no non-coin recipe draws old particles |
| `ServerStorage.Tests.AudioFX["ShotVfx.spec"]` | +3 tests: globs, sets / slam-wide ripple, slam ripple + teardrop rain |

Re-apply after an overwrite: `python3 -I code/apply_audit.py <pulled sources> <out>` (parts in `code/parts/`). The
two specs are whole files in `code/new/`.

Checksums (old → new):
- ShotVfxConfig 4072036820 → 154030426
- ShotVfx 4125912750 → 1302877188
- ProjectileRenderer 3156720932 → 3760674360
- FXConfig 676178875 → 1237366420
- FXController 266023736 → 1160396509
- SpecialVisuals 2249414986 → 3883465846
- BombVisuals 1041475271 → 133077051
- SubSpecialController 779733429 → 2053030704
- ShotVfx.spec 1303689831 → 1747418669
- Quality.spec 398537576 → 325508654

## Verification (2026-10-09)

- Pushed in Edit mode after the peers' playtests ended. Every target matched its pulled checksum, all 10 files
  compiled, and FreshRequire loaded every module.
- **Specs:** ShotVfx 35/0 (+3), Quality 11/0 (+2), CueMapping 25/0, CoinDrop 23/0, FxUnits 13/0, Specials 28/0/2,
  Bombs 23/0/1, JumpMarkers 8/0. Full suite **3501 passed, 0 failed, 89 skipped** (44 s).
- **Playtest** (Capture the Flag, TestArena, bot round). Over 25 s, FXController `Stats` / `Renderer.Vfx` showed
  every converted recipe playing:
  - DeathBurst +8, HitSplash +50, FormSplash +189, SwimWake +132, JumpSplash +62, LandSplash +59
  - RespawnPop +11, SpecialReady +12, SpecialGlow +396, Explosion +7, PaintImpactBig +39
  - Vfx: +690 impacts, +11,182 particles, +3,905 globs, +1,832 drips, 4 lite, 0 culled; Fallbacks empty;
    8 banks / 63 slots / 343 emitters
  - No new console errors. The one error line came from my own probe of a non-existent DevBridge "Help" command.
- `screens/live_round_after_audit.jpg`: a teammate's glossy pack splat and teardrops in the live round.
- **Every converted recipe on demand.** `FXController.DevBridge:Invoke("Play", name, data)` played each of the 18 in
  front of the camera, including HitSpark, ImmuneSpark, DryFire, InkDrip and WallDrip. All 18 returned played,
  ShotVfx particle / glob / drip counts grew, and the console showed no errors.
- **Not seen in this playtest:** an Ink RPG fireball (no bot carried one), a Tidal Slam or an Ink Tempest. Their
  paths are spec-tested: the slam ripple, the teardrop rain, and PlayBurst / PlayExplosion through the same Impact.
  HitSpark / ImmuneSpark / DryFire / InkDrip were only played on demand (above), not in real play. Colour on a real map next to paint wasn't measured for the new sets. Most reuse the calibrated pack
  emitters (BurstSplat Brightness 4, teardrops like PuddleDrops).
