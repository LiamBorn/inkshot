# Weapons screen build: what went live (2026-10-13)

The user asked for "all the recommendations, implement, make it live". They also said the frame is temporary and will
be redone later; the data and server parts are meant to last. Decisions D1–D16 are all at the recommendation
(PLAN.md §10). WIP place, studio a27e8ea9-….

Checksums are (h*31+byte) mod 2^32 over Source (tools/checksum.py). `code/before/` holds each pulled original and
`code/new/` the live copy.

## Templates (StarterGui.UI)
| Was | Now |
|---|---|
| — | `UI.WeaponsScreen` (LIVE). Built by `code/new/build_weapons.lua` from cloned live parts (shop Currency / BackBtn / tabs / list jelly / stats card / kills chip, the loadout heading, editor ability icons, emote bubble) and 11 uploaded images (`build/art/uploads.json`). |
| `UI.LoadoutScreen` (Group 357) | `UI.Drafts.LoadoutScreen_Group357` |
| `UI.LoadoutEditScreen` (Group 362) | `UI.Drafts.LoadoutEditScreen_Group362` |
| hotbar `LoadoutBtn.Title` text "Loadout" | "Weapons" (the old text is kept in each label's `PrevText` attribute) |

That leaves 19 registered screens (`Keys.UiScreens`).

## Client scripts
| Script | Before | Live | What |
|---|---|---|---|
| `Shared.Config.PassiveConfig` (new) | — | 769664528 | The 21 passives, unlocks 10/50/150, 2 slots, `EffectsEnabled = false` (D6) |
| `LobbyController.WeaponsModel` (new) | — | 2756377520 | Pure logic: categories (Abilities in `AbilityOrder`), rows, button kinds, mastery, stats (signed deltas), passives, NEW keys, alert. A gun is owned only through its own copy. |
| `LobbyController.Screens.WeaponsScreen` (new) | — | 1600911805 | The binder: motion (InkSplat land/punch, TimeScale 4), ink FX layer, dive/surface preview swap, two-press buy, skins paging, passives (+ the review fixes below) |
| `Shared.Types.Keys` | 2304455971 | 2335212834 | UiScreens: `WeaponsScreen` replaces `LoadoutScreen` + `LoadoutEditScreen` |
| `UiScreens.ScreenPolicy` | 3265809722 | 2741831456 | `WeaponsScreen` Menu Order 1, Pop, OpenWipe; the two old entries are removed (Menu Order 2 is free) |
| `LobbyController` | 1661375588 | 2015198720 | Binds WeaponsScreen inside a pcall (config waits time out after 10 s), and every binder call goes through `weaponsUi.Call` / `weaponsUi.Refresh`. The `weaponsUi` table holds the passive / seen overlays and the 1 s request pacing (Seen in batches of 32). Expired passive edits say "Passive not saved". PassiveResult notices, the "!" alert, a `Weapons` dev command. The dead `specialsOwned` / `cycleSpecial` / `cycleSkin` are removed: 194 top-level locals. |
| `LobbyController.LobbyFlow` | 1487379616 | 624748204 | "Loadouts" / "LoadoutEdit" / "Weapons" all open WeaponsScreen; no shop picker |
| `LobbyController.InputRouting` | 3177849923 | 494355356 | Q/E (LB/RB) cycle the Weapons categories |
| `LobbyController.ProfileAdapter` | 4189807695 | 393000588 | LobbyData `Passives`, `Seen` (from the v9 view). `owns(data, id, nil)` = the item's own copy (`Owned[id].Default`), the same as the server's `Arsenal.ownsItem`: a crate skin no longer owns the gun (this also fixes the shop). grantByLevel also grants a sub / special whose only copy is a skin. |
| `LobbyController.SpinMath` | 3478462508 | 3806328493 | A gentle sway idle (D14) |
| `LobbyController.WeaponPreview` | 3838994060 | 491842148 | `Layout.Sway` |
| `LobbyScreen.Hud` | 1896576286 | 4240000877 | `SetAlert(name, on)`: a red "!" when the badge count is 0 (the `BadgeAlert<name>` gui attribute); badges start with `Alert = false, Raw = 0` |
| `UIController.Catalog` | 884165866 | 3651979518 | Grenade text "costs over half your ink" → "costs half your ink" (InkCost 50 = half the tank). Not in the rollback. |

## Server (helper S): see `build/S/CHANGES.md`
Profile v9 (`Passives`, `Seen`), `RequestSetPassives` / `RequestMarkSeen`, special kills count (D11), 10 validators.

## Specs
| Spec | Before | Live | What |
|---|---|---|---|
| UIKit/UiScreens | 3332339467 | 3559479050 | 19 screens; WeaponsScreen in the order / cursor / transition checks |
| UIKit/OpenWipe | 2513121868 | 1280340579 | WeaponsScreen wipes |
| UIKit/Contracts | 1952938274 | 2235828095 | Keys.UiScreens = 19 |
| Lobby/LateScreens | 2106526412 | 2482474122 | The lobby waits for Lobby, Weapons, Shop (+ Card, HUD) |
| Lobby/LobbyFlow | 1542482617 | 2317461613 | Two tests rewritten for the one Weapons screen |
| Lobby/LobbyLayout | 3116334561 | 4257385500 | WeaponsScreen fits every screen, clear of the top bar |
| Lobby/PreviewInput | 587656837 | 892487204 | TabNext allowed on Loadouts |
| Lobby/LobbyScreens (agent A) | 835633452 | 660097850 | The Group 357 / 362 tests now check the parked Drafts copies (rollback); the template list has WeaponsScreen |
| Lobby/WeaponsScreen (new, agent A) | — | 1868537407 | 9 binder tests on a detached clone (tabs, rows, card, stats, button kinds, two-press buy, passives, skins, pips, Back, Step, Destroy) |
| Lobby/WeaponsModel (new, agent B) | — | 3415055618 | 50 logic tests (every export, real configs) |

## Review fixes (agent C, `build/agentC/REVIEW.md`; all 13 applied)
1. A crate skin no longer counts as owning its gun (WeaponsModel + ProfileAdapter, the server's rule).
2. A failing Weapons binder / Refresh / Step / PlayIntro / CycleTab is contained and logged once: the lobby keeps running.
3. NEW passives are marked seen only while the screen shows.
4. The skins tray is skipped when nothing changed, and is painted on the next shown frame after a hidden Refresh. Rows and tiles disconnect their click connection when rebuilt.
5. The gamepad selection survives row / tile rebuilds.
6. A profile that arrives after the first Refresh selects from the real loadout. A purchase re-orders the rows.
7. The unlock colour flood stops if another gun is shown.
8. BACK no longer gets a second UIScale; NEED shakes the coin row, not its + button.
9. PlayIntro paints the card first, so its later landings keep their timing.
10. Closing the screen drops skin previews.
11. Equip / pip / passive feedback only once the profile is loaded.
12. Expired passive edits repaint and say "Passive not saved"; a refusal also drops the queued send.
13. The surface splash fires once per surfacing (any frame rate); the dead locals are removed; Hud badge init.
Also from the visual check: the mastery fill has its own tween (paintStats cancelled it), the sway is ±14° around the
-28° rest, and the "Drag to spin" hint is hidden under abilities.

## Test results (2026-10-13)
- Full suite, before the review fixes: 5170 passed, 5 failed, 97 skipped. The 5 failures:
  - Maps/TidewaterPlaza TestingMap: failing before this build.
  - 4 UiFx hover / Ooze tests: Studio wasn't rendering (see below).
- After the fixes:
  - Lobby 327 passed, 3 failed; UIKit 126 passed, 3 failed. The 6 failures are LobbyDrips, LobbySpawnShine ×2, UiFx ×2 and UiFxOoze, all tween timing.
  - Data 381 passed, 0 failed; Security 83 passed, 0 failed; Lobby/WeaponsScreen 9/9; Lobby/WeaponsModel 50/50.
- **The tween-timing specs fail while Studio isn't rendering.** RenderStepped was 0 per second, with Heartbeat at 60, and edit-mode tweens froze. They passed (UIKit 129/0) while it rendered. Re-run them with the Studio window visible.

## Rollback
`rollback.lua` (served from `code/new/`, with the bridge up: `cd code && python3 server.py`):
`run(true)` is a dry run, `run(false)` rolls back. It restores every changed client script and spec from
`code/before`, guarded by the live checksum (`code/new/rollback_manifest.json`, built by
`tools/rollback_manifest.py`; re-run that tool after any later push). It moves the templates back and parks the
build's own specs. The server stays at v9 (see the note in rollback.lua). The dry run passed on 2026-10-13 after the review
fixes (17 scripts). Rolling back also brings back the old "any skin owns the gun" rule in ProfileAdapter.

## After the handover (2026-10-13): the Inventory session's changes to guarded files
The Inventory session made small, exact-anchor inserts in these files. My rollback now refuses them (by design). A
rollback after the Inventory build needs a hand merge: take out only this build's hunks (code/before vs code/new) and
keep theirs. Their record: `reference/inventory/build/coordinator/CHANGES.md`.

| File | Mine (handover) | Theirs |
|---|---|---|
| Keys | 2335212834 | 4142244562 (+InventoryScreen) |
| ScreenPolicy | 2741831456 | 916833768 (InventoryScreen Menu Order 2) |
| LobbyFlow | 624748204 | 9499963 ("Inventory" screen id) |
| InputRouting | 494355356 | 846563448 (Back / Tab on "Inventory") |
| LobbyController | 2015198720 | 3091513811 (Inventory Back / Tab, :OpenScreen / :Back / .InventoryCall / .WireInventoryBadge; 194 locals) |
| LobbyScreen.Hud | 4240000877 | 2193237845 (InventoryBtn opens it) |
| UIKit/UiScreens.spec | 3559479050 | 1069624586 (20 screens) |
| UIKit/OpenWipe.spec | 1280340579 | 3497927495 |
| Lobby/LobbyHud.spec | (not mine) | 3600430194 |
| Lobby/LobbyFlow.spec | 2317461613 | 1905295956 |

Their server helper is adding schema v10 (RequestOpenCrate / RequestUseItem, 12 validators).

## Then the Equip session (2026-10-13)
| File | Now |
|---|---|
| Keys | 3399078766 (21 screens: + EquipScreen) |
| ScreenPolicy | 2828751578 (EquipScreen Popup Order 7 = 53) |
| UIKit/UiScreens.spec | 596138557 |
| UIKit/Contracts.spec | 717009038 |
| UIKit/Integration/UiTemplatesLive | 1754199204 |
| LobbyController | 2870256802 (a deploy() hook: RequestDeploy sends the Equip frame's loadout when it was used; no new top-level locals) |

The Equip frame stays off (`EquipController.Enabled = false`) until its playtest passes.

## Live checks (2026-10-13, Studio in front)
- The tween-timing specs pass while Studio renders: UIKit/UiFx (+Ooze) 36/0, Lobby/LobbyDrips 2/0, Lobby/LobbySpawnShine 4/0.
- Lobby playtest with the Studio profile (save version 10):
  - Weapons opens from the lobby with real data: loadout 3, AK 44 kills (tier I unlocked), NEW skin badge, hotbar title "Weapons".
  - Passive toggle: on (1/2), confirmed in the saved profile (`Passives.InkAK = {QuickMag}`), then off again.
  - Purchase: the Shotgun's base copy was removed from the Studio profile (its 4 skins kept), so it showed locked with BUY 2,000 (the crate-skin fix). BUY, CONFIRM 2,000?, BUYING..., owned within 0.5 s, then EQUIP. The server logged "bought InkShotgun for 2000 coins". The list re-sorted.
  - Equip saved: the Shotgun went into loadout 3, then the Burst Rifle went back. Loadout pips switched to 2 and back to 3.
  - Skin preview, paging, and the preview dropped on close all worked.
  - The console had no Weapons warnings or errors.
- Studio profile afterwards:
  - The same guns are owned, with no passives and loadout 3 as before; the Shotgun copy is new (serial 3).
  - The 2,000 coins were refunded.
  - During the run the user opened 5 Koi crates from the Inventory (confirmed by the user; +12,500 duplicate coins). Coins went from 108,875 to 121,375.
- The Weapons screen's selection changed twice during the run (to the Shotgun, then the Burst Rifle). I couldn't reproduce it scripted (back / open / select / passive presses all held the AK), so it was most likely the user's clicks in the playtest window (the user was using the Inventory at the time).

## Equip frame LIVE (Equip session, 2026-10-13)
- `EquipController.Enabled = true` (checksum 708050544): the Equip frame shows on SPAWN in the lobby and about 0.6 s after any splat. To turn it off for one test, set the attribute `Enabled = false` and set it back after.
- UIController is 383128895 and LobbyController 2870256802.
- The Equip session saw no WeaponsScreen / WeaponsModel warnings or errors in its two runs (a join and two respawns).
