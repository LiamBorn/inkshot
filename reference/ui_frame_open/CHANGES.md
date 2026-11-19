# UI frame opening effect — CHANGES (2026-10-13)

**Request:** "Whenever a user is opening a UI frame have the same spawning into a match effect/animation go on a
players screen when opening up a UI Frame (See Video) — make sure to include the exact effect/animation."

**Reference:** `reference.mov` (copy of the Desktop recording, 1.6 s, 58.75 fps). `sheet_all.jpg` = 0.1 s contact
sheet, `frames/` = every 0.05 s. It shows SPAWN's splat wipe in team blue: solid ink, then the splat-shaped hole
blasts open from the centre with a pale rim. The match HUD comes in afterwards.

## What it does now

Opening a menu plays the same module the lobby SPAWN plays: `Client/UI/SplatWipe`, the respawn's splat wipe. It also
uses SPAWN's timings, ink colour, covered beat and sounds:

1. The player's ink lands over the screen. That's 5 splats plus the backdrop, about 1.2 s at `InkSplat.TimeScale` 4.
2. The menu goes up under the cover.
3. The cover holds for 0.35 s, as LobbyController's CAMERA_SETTLE does on SPAWN.
4. The hole blasts open on the menu, in about 0.9 s.

From click to fully open takes about 2.5 s.

The ink follows LobbyController's `inkColor`:

| Situation | Ink |
|---|---|
| In a round | Team ink (verified: team 2 = 47, 91, 255, the clip's blue) |
| Has a paint owner | Paint owner's colour |
| Otherwise | Lobby lime |

### Which frames

| Plays the wipe | No wipe |
|---|---|
| LOADOUTS (LoadoutScreen) | Going **back** (Back / Esc / B) |
| Loadout editor (LoadoutEditScreen) | Closing anything |
| SHOP and the weapon picker (WeaponShopScreen) | The join's automatic bundle-card popup |
| Bundle card when opened from a button: lobby chest, NORMAL CHEST, SKINS, gift preview | The card coming back after the showroom |
| SETTINGS (K / Start / settings buttons), in the lobby **and** in a match | LobbyScreen (going back to it) |
| | Hold-to-peek Tab leaderboard and M map |
| | Showroom HUD (has its own TV cut) |
| | Results / vote / match-end screens |
| | HUD layers, quest banner |

If another transition is already on the screen (the SPAWN deploy, the respawn or the match-end wipe), the menu just
shows under it. Two transitions never fight.

## Switches (attributes on `StarterPlayerScripts.Client.Controllers.UiScreens.OpenWipe`)

| Attribute | Value | Meaning |
|---|---|---|
| `Enabled` | `true` | `false` = **rollback**: menus open with their old Pop / Fade |
| `Style` | `"Full"` | The whole SPAWN wipe. `"Reveal"` = only the part in the clip: the screen starts covered, then the hole blasts open (about 0.9 s total) |
| `Hold` | `0.35` | Real seconds fully covered before the hole opens |

Per screen: the `OpenWipe = true` flag in `UiScreens/ScreenPolicy` SCREENS.

## Files (Studio, WIP place)

Old sources are in `build/old/`, new ones in `build/new/`. Checksums use (h*31+byte) mod 2^32.

| Script | Before | After | Change |
|---|---|---|---|
| Controllers.UiScreens | 3830499552 | 1843097722 | `Show` handles a wiped screen: it stays off while the ink lands, then goes up at the cover with no transition of its own. New options `Wipe` (nil = rule, false = never, true = always), `OnPresent`, `OnReveal`. A stale callback is ignored (per-show serial). `:InspectOpenWipe()`, DevBridge `"OpenWipe"`, State.OpenWipe |
| Controllers.UiScreens.ScreenPolicy | 2504280292 | 3265809722 | `OpenWipe: boolean?` rule field, set on the 5 screens |
| Controllers.UiScreens.OpenWipe | — (new) | 3661662640 | The orchestration: CanOpen / Open / GetHandle / Inspect / Stop / inkColor / style |
| Client.UI.SplatWipe | 1457521332 | 54102899 | Additive `Skip` option: starts that far in. `Skip = coverTime()` starts covered, with no splat-in cue (used by Style "Reveal"). The default path is unchanged |
| Controllers.LobbyController | 1737492212 | 1661375588 | `showScreen` passes `Wipe = false` on a Back (`LobbyController.ShownDepth`, a table field because the top level is at 199/200 locals). The avatar steps out under the cover (`OnPresent`). `openCard(bundle, wipe)`: `wipe = true` from showroomEntry / gift Preview / DevBridge `Bundle`. The card's `PlayOpen` now runs as the hole opens (`OnReveal`) |
| ServerStorage.Tests.UIKit.OpenWipe.spec | — (new) | 2513121868 | 9 tests |

Full suite after: 5010 passed, 1 failed (Maps/TidewaterPlaza: TestingMap validation, already failing before), 92 skipped.

## Verification

**Specs:**

| Filter | Passed | Failed | Skipped |
|---|---|---|---|
| UIKit | 129 | 0 | 1 |
| Lobby | 269 | 0 | 1 |
| Loading | 85 | 0 | 0 |
| Menus | 148 | 0 | 2 |
| OpenWipe | 9 | 0 | 0 |

**Live playtest** (Studio was running slowly in the background):

- **Shop:** Covering with the shop off, then Covered with the shop on under the ink, then Clearing as the hole grows,
  then done with the ink gone and the shop showing.
- **Loadouts → editor:** each one played a wipe.
- **Back → Back:** no wipe.
- **Bundle card from a button:** wipe.
- **Settings:** covered at 1.30 s, clearing at 1.66 s, done at 2.56 s. Closing it played no wipe.
- **In a round:** Settings wipe in team-2 blue.
- **Console:** no errors.

**Not seen:** a screenshot mid-wipe. Play-mode capture lags 5–8 s, which is longer than the whole wipe.

## Rollback

- Quick: set `OpenWipe.Enabled = false`.
- Full: restore the 4 `build/old/` sources, then delete `UiScreens.OpenWipe` and `UIKit/OpenWipe.spec`.
