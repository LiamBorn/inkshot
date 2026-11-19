# Faster splat wipe: menus and match entry — CHANGES (2026-11-06)

**Request:** "Speed up the animation/effect when someone is opening up a UI Frame or just spawning into a match.
Its the 4 ink splats and then zooming into a UI Frame (Opening should be a lot quicker)."

The effect is `Client/UI/SplatWipe`: the ink splats land over the screen, then a splat-shaped hole blasts open on
the new view. It was built to play at a quarter speed (`InkSplat.TimeScale` 4), so it took about 1.2 s to cover
and about 0.9 s for the hole to clear a 16:9 screen.

## What changed

`SplatWipe.Play` takes a new `Speed` option. The whole wipe (the splats landing, the droplets, the seal, the hole's
blast and the rim flash) plays that many times faster. The default is 1, so anything that doesn't pass it is
unchanged: the **respawn** wipe, the **match-end** wipe and the HUD timings built on them keep their old pace.

| Wipe | Speed | Covered | Beat | Hole clears | Total (16:9) |
|---|---|---|---|---|---|
| Opening a menu (before) | 1 | 1.2 s | 0.35 s | 0.88 s | about 2.4 s |
| **Opening a menu (now)** | **3** | 0.4 s | 0.12 s | 0.29 s | **about 0.8 s** |
| Lobby SPAWN deploy (before) | 1 | 1.2 s | 0.35 s camera settle | 0.88 s | about 2.4 s + character wait |
| **Lobby SPAWN deploy (now)** | **2** | 0.6 s | 0.35 s | 0.44 s | **about 1.4 s** + character wait |
| Match found → TELEPORTING (before) | 1 | 1.2 s | 0.2 s | 0.88 s | about 2.3 s |
| **Match found → TELEPORTING (now)** | **2** | 0.6 s | 0.2 s | 0.44 s | **about 1.2 s** |
| Arriving on the match server (before) | 1 | 1.2 s | 0.25 s | 0.88 s | about 2.3 s |
| **Arriving on the match server (now)** | **2** | 0.6 s | 0.25 s | 0.44 s | **about 1.3 s** |

The menu wipe also drives the crate-opening wipe (InventoryController) and the teleport screen's lime wipes
(returning to the lobby, a failed teleport), so those are 3× faster too. The crate show reads the open wipe's cover
time (`OpenWipe.coverTime()`), so its cover still lands on time.

## Switches (live, read at each wipe)

| Where | Attribute | Now | Old pace |
|---|---|---|---|
| `StarterPlayerScripts.Client.Controllers.UiScreens.OpenWipe` | `Speed` | 3 | 1 |
| same | `Hold` (real s fully covered) | 0.1 | 0.35 |
| `StarterPlayerScripts.Client.UI.SplatWipe` | `SpawnSpeed` | 2 | 1 |

**Rollback:** set OpenWipe `Speed = 1`, `Hold = 0.35` and SplatWipe `SpawnSpeed = 1`. No code needs to change.

## Files (Studio, WIP place)

Checksums use (h*31+byte) mod 2^32. Sources: `old/` (before) and `new/` (after) where noted.

| Script | Before | After | Change |
|---|---|---|---|
| Client.UI.SplatWipe | 54102899 | 787736137 | `Speed` option; `coverTime(speed?)`, `spawnSpeed()` (attribute `SpawnSpeed`, default `SplatWipe.SpawnSpeed = 2`), `MaxSpeed = 10`. One frame is now `step(self, wipeSeconds)`; `StepAt(t)` (real seconds) steps at `t × Speed`. `Release`: Hold stays real seconds. `Skip` stays in seconds of the wipe at Speed 1, so `Skip = coverTime()` still starts covered at any Speed. `old/` + `new/` |
| Controllers.UiScreens.OpenWipe | 3661662640 | 857187326 | `Speed` option + attribute (default `OpenWipe.Speed = 3`), `OpenWipe.speed()`, `OpenWipe.coverTime()`, `Hold` default 0.35 → 0.1, `Inspect()` adds `Speed` and `CoverTime`. `old/` + `new/` |
| Controllers.LobbyController | 3855641186 | 196863323 | `startSplatter`: `SplatWipe.Play({ Color = inkColor(), Screen = screen, Speed = SplatWipe.spawnSpeed() })` (one comment line added above). No new top-level local (it is at 199/200) |
| Controllers.MatchmakingController | 3193184217 | 317816338 | `DEFAULT_ENV.Wipe`: `SplatWipe.Play({ Color = LIME, Screen = screen, Speed = SplatWipe.spawnSpeed() })` |
| Controllers.MatchTripController | 3451679245 | 714118507 | `startWipe`: `SplatWipe.Play({ Color = teamInk(), Hold = 0.25, Screen = screen, Speed = SplatWipe.spawnSpeed() })` |
| Controllers.InventoryController | 1241190754 | 285749488 | `DEFAULT_ENV.CoverTime` returns `OpenWipe.coverTime()` (was `SplatWipe.coverTime()` through a pcall require) |
| ServerStorage.Tests.UIKit.SplatWipe.spec | 2987819963 | 184302107 | New describe "SplatWipe Speed" (3 tests). `old/` + `new/` |
| ServerStorage.Tests.UIKit.OpenWipe.spec | 1846610508 | 1555686174 | Timings read `OpenWipe.coverTime()` (+1e-6, a hair past the cover), the shipped-values test expects Speed 3 / Hold 0.1, new Speed test. `patches/OpenWipe.spec.patch.lua` is the exact patch |

The four controller edits are one-line `Speed = ...` additions (plus a comment); to undo one by hand, remove
`, Speed = SplatWipe.spawnSpeed()` (or put `SplatWipe.coverTime()` back in InventoryController). The attributes
above undo all of it without touching code.

## Verification

**Specs** (Edit mode, after the change):

| Filter | Passed | Failed | Skipped |
|---|---|---|---|
| UIKit (SplatWipe + OpenWipe specs, 6 new / changed tests) | 135 | 0 | 1 |
| Lobby | 958 | 0 | 1 |
| Inventory | 351 | 0 | 0 |
| Matchmaking | 44 | 0 | 0 |
| MatchTrip | 2 | 0 | 0 |
| Menus | 262 | 0 | 2 |
| Teleport | 53 | 0 | 0 |
| Loading | 128 | 0 | 0 |
| Hud | 713 | 1 | 3 |

The Hud failure is `InputCamera/KeyBindsRuntime > HudKeycaps press their caps ...` (expects a "Reload" cap). It
failed the same way before this change (Hud filter 713 / 1 at 00:24 the same day, and on 2026-11-03), so it is not
from the wipe.

**Timeline of the live modules** (FreshRequire, Manual handles stepped at 60 fps, released the way each caller does):

| Wipe | Speed | Covered | Hole starts opening |
|---|---|---|---|
| Menu, before | 1 | 1.20 s | 1.57 s |
| Menu, now | 3 | 0.40 s | 0.53 s |
| SPAWN deploy, before | 1 | 1.20 s | 1.57 s |
| SPAWN deploy, now | 2 | 0.60 s | 0.97 s |
| Match-server arrival, now | 2 | 0.60 s | 0.87 s |
| Respawn (unchanged) | 1 | 1.20 s | 1.33 s |

**Live playtest: not done.** The Mac's screen was locked, so Studio drew 0 frames (viewport 1 x 1) and the
loading screen never finished. Owed: open Settings / Weapons in the lobby and join `Duels1v1`, timing the
InkSplatterScreen with `tools/wipe_logger_client.lua` (Client datamodel), and look at it on screen.

Nothing is published: the edits are in the open WIP place in Studio.
