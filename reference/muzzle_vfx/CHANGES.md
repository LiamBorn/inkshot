# Gun muzzle shot (WIP place, 2026-10-11)

User request: "Add a VFX shot effect from the muzzle of each gun. Make sure to use the current effects that are within
the game consisting of the impact, trail, and mesh within the VFX. The muzzle shot will be of a small muzzle shot coming
out of the guns showing a player a little extra shooting detail."

## What was there before

Since 2026-10-08 (reference/shot_vfx) every shot already played a "muzzle splash" (the burst splat small and fast,
3 teardrops, 2 ink globs), but at the round's **gameplay** origin: chest + 1 right + 2 forward (WeaponConfig
Framework.MuzzleRight/Up/Forward), not the visible gun.
- Measured live (first person, Ink AK, 2026-10-11): a round's first drawn position is ~2 studs from the camera and
  2.2 studs nearer it than the view gun's barrel tip (`Grip.Muzzle`, 3.9 studs out). The chest (4.2 studs up) is
  above the first-person eye (3.45), so the old splash sat up and right of the crosshair, right at the lens
  (`screens/before_fp_ak_live.jpg`). The Settings session's same-day trail fix ("first-person trails start ~7 studs
  out") left this splash as the last near-camera ink.
- In third person the gameplay origin is also off the held gun (and since the gun-animation session's 2026-10-11
  push, a gun carried across the chest while running is further off still).

## Design: the muzzle shot (client only, purely visual)

Played on the shooter's **visible barrel**, for the local player and every remote shooter / bot. It rides the gun while
it shows. The puppet's `Muzzle` attachment (the held model's `Grip.Muzzle`; in first person the view gun's) finds the
gun, but it is **not at the tip**: the arsenal guns sit yawed 16° inside their models (weapon showroom,
`reference/weapon_showroom/A_NOTES.md`; the Settings session pointed at it). The tips were measured here by raycasting
each `WeaponModels` gun's meshes along its barrel (centre of the frontmost hits), in grip space:

| gun | measured tip | Grip.Muzzle | off by |
|---|---|---|---|
| InkAK | (-0.367, 0.437, -2.048) | (0, 0.507, -2.082) | 0.375 |
| InkBurstRifle | (-0.310, 0.397, -1.800) | (0, 0.397, -1.850) | 0.314 |
| InkShotgun | (-0.335, 0.510, -1.892) | (0, 0.523, -1.922) | 0.336 |
| InkSniper | (-0.476, 0.463, -2.610) | (0, 0.485, -2.635) | 0.477 |
| InkRPG | (-0.361, 0.582, -2.302) | (0, 0.541, -2.419) | 0.382 |
| InkPistol | (-0.256, 0.560, -1.569) | (0, 0.597, -1.611) | 0.262 |

The AK and pistol match the showroom's own measured tips within 0.004 studs. `ShotVfxConfig.MuzzleShot.Tips` / `GunYaw`
hold them; `ShotVfx.barrelTip(barrel)` returns the Grip part, the tip and the barrel's way (GunYaw off the grip's -Z,
toward -X) for a listed gun, else the attachment itself with no barrel way (the shot's way is used).
The flash, spikes and ring leave along the barrel; the streak bends from the tip to the shot's path.

| piece | from | look |
|---|---|---|
| flash | the impact's splat flipbook (`MuzzleFlash`) | 0.3 → 1.1 studs, 0.12-0.14 s (the 16 frames played fast), facing the camera, 0.25 studs ahead of the tip |
| spikes | the impact's teardrops "ShardDrop", PuddleDrops' squash (`MuzzleSpikes`) | 4 shot forward in a 16° cone, 26-38 studs/s, drag 18: they stop within ~1.5 studs in 0.1 s |
| ring | the burst's swirl ring "Meh32" (`MuzzleRing`) | 0.2 → 1.05 studs around the shot's line, popping off the muzzle at 4 studs/s, 0.17 s |
| streak | the round trail's look (unlit, paint colour, the trail's transparency along it; a Beam like the charger ribbon) | from the tip toward the shot's path 3.5 studs past the tip, 0.4 studs wide → 0.45 x at the far end, thins and fades in 0.08 s. Opaque at the barrel, fading out over its last ~20 % like the round trail, so it heads toward the round's own line (which starts at the gameplay origin) rather than visibly joining it |
| mesh | the round's ink-blob sphere mesh (globs, drips) | 1 glob spat along the shot (+1 per 3 extra pellets, 2 for big guns); now and then a small drip falls off the barrel (DripStyles.Muzzle; High 30 % / Medium 20 % of shots, at most one per 0.35 s per barrel) |

Sizes per gun (`ShotVfxConfig.MuzzleShot`): rifle / pistol / burst rifle 1; shotgun 1 + 0.06 per extra pellet, max
1.4; sniper (its beam shot) and RPG 1.5; a barrel within 5 studs of the camera (first person) x 0.7.

Tiers: Low = flash + 2 spikes + streak (no ring, no drips; no globs past DripDistance 0); Medium = all, 0.75 counts,
drips 20 %; High = all, drips 30 %. Culled past the tier's MaxDistance (120 / 170 / 220).

Fallback: a shot with no barrel hint (the showroom, a hidden or parked puppet, a barrel > 6 studs from the shot's
origin) still plays the old splash at its origin. The other users of the splash are unchanged: the Super Jump launch
(PlayMuzzle, flagged External), squid form (Set "Muzzle"), dry fire (Set "Sputter"). FXConfig's MuzzleSplash mist
(High only) now puffs at the barrel too.

## How it's wired

- `FXController.hintBarrel(id, origin)`: on `LocalShot` and on remote `ShotFired` (after the charge-telegraph return),
  `CharacterVisualController:GetAttachment(id, "Muzzle")`, rejected past `MuzzleShot.MaxGap` (6), then
  `ProjectileRenderer:HintMuzzle(origin, barrel)` (pcall'd).
- `ProjectileRenderer`: `HintMuzzle` keeps the frame's hints (max 64). The muzzle flush (RenderStepped, before
  `ShotVfx:Step`) gives each queued shot the nearest hint within `HintRadius` 1.5 studs of its origin:
  `ShotVfx:MuzzleShot(barrel, origin, direction, color, rounds, big)`; false or no hint = the old `Muzzle` splash.
  Big = the entry has a scale (charger beam, rocket). Hints clear every flush and on Clear.
- `ShotVfx`: `MuzzleShot` + rigs (`InkMuzzleRig`: a pooled invisible Part, `Flash` attachment with the three emitters
  LockedToPart, a `InkStreak` Beam), one per barrel (`_rigs`), moved to the barrel every Step through the renderer's
  BulkMoveTo lists (the ink's way out is kept in the barrel's frame, so it turns with the gun), pooled after
  `Hold` 0.25 s; emitters rebuilt when the colour@scale look changes; max 24 rigs (the least recently fired barrel's
  rig is reassigned). Covered by SetTextureOk, SetTimeScale, Clear, Destroy, GetStats (`MuzzleShots`, `Muzzles`,
  `MuzzleRigs`). The old `Muzzle` now counts `Muzzles`.
- Frame order (why it lines up): CharacterVisualController poses puppets and places the view gun at Camera+1,
  WeaponController fires at Camera+2, network events arrive before render, and the renderer flushes in RenderStepped.

## Files

| Script | Change |
|---|---|
| `Shared.Config.ShotVfxConfig` | emitters MuzzleFlash / MuzzleSpikes / MuzzleRing, `Sets.MuzzleShot`, the `MuzzleShot` block, `DripStyles.Muzzle`, TierSpec + every tier's `MuzzleShot` |
| `Client.Rendering.ProjectileRenderer.ShotVfx` | `MuzzleShot`, rigs, `stepRigs`, stats, cleanup |
| `Client.Rendering.ProjectileRenderer` | `HintMuzzle`, barrel hints, the flush, PlayMuzzle = External |
| `Client.Controllers.FXController` | `hintBarrel` on local and remote shots; the MuzzleSplash mist at the barrel |
| `ServerStorage.Tests.AudioFX["ShotVfx.spec"]` | +4 tests (config + tiers; rig riding the gun with flash / spikes / ring / streak and the streak's reach; sizes per gun, first person, fallbacks, culling; one rig per barrel, MaxRigs, drips, Low, cleanup) |

Re-apply after an overwrite: `code/apply_muzzle.py <pulled> <out>` (anchors must match once; parts in `code/parts/`).
It was written on top of the Settings session's first-person trail fade (same day).

## Push (2026-10-11, Edit, after the user's "Push + playtest")

Studio checksums (old → new); `code/before/` and `code/new/` hold both versions:
- ShotVfxConfig 1951078154 → **333721275**
- ShotVfx 1951535058 → **3844150036**
- ProjectileRenderer 2536070174 → **933386456**
- FXController 3855807858 → **298538321**
- ShotVfx.spec 810708098 → **1674568520**

The "old" values already include the Settings session's first-person trail fade (pushed earlier the same day). All five
compiled through FreshRequire. ShotVfx.spec on staged copies before the push: **49 passed / 0 failed** (44 + 5 new).

## Live check by the Settings session (2026-10-11, its playtest, bots only)

A 6 s RenderStepped sample: every `InkMuzzleRig` against the nearest puppet's Grip × `MuzzleShot.Tips`: bots' rigs sit
on their barrel tips (median 0.000 studs; max 10.3 / 5.2, probably a held rig whose bot had moved, or a match to another
bot's gun). Stats in the same window: MuzzleShots +36 / +18, `Muzzles` +9 / +7. `Muzzles` also counts the Super Jump
launch splash (PlayMuzzle), so it isn't a clean miss count; the follow-up adds `MuzzleMisses`. The local player's own
shots were not measured (input was blocked; the user was in the playtest). My own playtests were stopped twice; the
user chose to test it themselves.

## Review (background agent, read-only) and follow-up (pushed 2026-10-11, second push)

Verdict: nothing serious (no crash, leak or counter drift; streak math right; spec expectations traced by hand). Acted on:
- Per-frame cap: `MuzzleShot` shares `_muzzlesThisFrame` / the tier's MaxImpactsPerFrame with `Muzzle`; over it a shot
  draws only its flash (no spikes, ring, streak, globs or drip).
- Eviction (MaxRigs): a reassigned rig clears its emitters (its last flash doesn't jump to the new barrel) and its drip
  throttle; a dead rig is skipped.
- `FXController.onShotFired` hints only non-Roller / non-Slosher shots, like `onLocalShot`.
- `queueMuzzle` no longer merges a gun round with an External splash (or the reverse).
- `ProjectileRenderer:GetStats().MuzzleMisses`: gun shots that found no barrel (fallback splash), separate from External.
- Spec: the first-person size check can't pass vacuously; MaxRigs checks the least recently fired barrel's rig moved;
  new test: SetTimeScale / SetTextureOk on rig emitters, a gun destroyed mid-flash (the rig stays, then pools), the
  per-frame budget. 50 tests.
Left as they are (named for the record): `Streak.MinLength` never binds (the streak is always ≥ Reach × scale; harmless
guard); the High-only MuzzleSplash mist sits on `Grip.Muzzle` (0.26-0.48 studs off the tip); the Near size can flip at
5 studs (first person is ~3.8, third person ~20+, so it doesn't in practice); rigs build out to the tier's MaxDistance;
GetStats `Emitters` counts bank emitters only. Burst-rifle rounds are fired one by one (ShotInterval inside a burst,
reference/arsenal), so each should get its own hint: not checked live yet (watch `MuzzleMisses` with the burst rifle).
New checksums in `code/new/` (ShotVfxConfig unchanged 333721275): ShotVfx 3536379352, ProjectileRenderer 3405626399,
FXController 2814836228, ShotVfx.spec 755508505.

Second push (Edit, Studio idle): ShotVfx 3844150036 → **3536379352**, ProjectileRenderer 933386456 → **3405626399**,
FXController 298538321 → **2814836228**, ShotVfx.spec 1674568520 → **755508505**, ShotVfxConfig unchanged **333721275**.
All compiled; live specs: ShotVfx filter 51 / 0, AudioFX 171 / 0 / 1, Weapons 234 / 0 / 11.

## Live check of the player's own shots (Settings session, its playtest, 2026-10-11; reference/muzzle_barrel_check)

Ink AK, rotation TDM, LMB held:
- First person (FOV 88.5): own rig to Grip × Tips median / p90 / max **0.000 studs** over 198 frames (0.00 px from the
  tip), on screen 198 / 198. Third person (boom 11-12): 0.000 studs over 159 frames, on screen 159 / 159.
- Per shot: third person 102 shots → ΔMuzzleShots 201, Δ`Muzzles` 23, against a bot-only rate of 4.4 / 1.6 per s
  (≈ 103 + 37 expected from bots over 23.3 s): every own shot got a barrel rig, none fell back. First person: 153 shots,
  ΔMuzzleShots 303, Δ`Muzzles` 37: the same.
- Screenshots: `after_first_person_flash_zoom.jpg` (flash + spikes on the view gun's tip), `after_*_firing.jpg`, and the
  `before_*.jpg` pair (old splash at the gameplay origin).
- Open: bots still fall back on ~27 % of their shots (all their rigs that did spawn sit at 0.000). Barrel nil or gap >
  MaxGap 6; not diagnosed yet (`MuzzleMisses`, pushed after that check, separates real misses from Super Jump splashes).
  Burst rifle not fired (not in the loadout).
