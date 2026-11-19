# Equip frame build — WIP place (2026-10-13)

User: "Go with all the recommendations and then implement and make this plan live within the game. This is just going
to be a temp frame, ill be changing this later." Plan: `../PLAN.md` (every ★ recommendation).

**One deliberate deviation:** D11 ★ was "draw it in Figma first". Because this is a temporary frame, it was built
natively from the live templates' parts instead (D11 A): the shop tile, the LOADOUTS card, the lobby SPAWN jelly, the
BACK jelly, the key caps and the death screen's pill. Swap in a Figma design later by rebuilding the template with the
same part names (see "Template contract").

## What's in the place

| Instance | Kind | Checksum | Notes |
|---|---|---|---|
| `StarterPlayerScripts.Client.Controllers.EquipController` | new ModuleScript (unit) | 708050544 | attributes `Enabled` / `Respawn` / `Join` (all true: LIVE since playtest 2); other sessions' modules are required safely (a failure turns only the frame off: `Inspect().Broken`) |
| `…EquipController.EquipModel` / `EquipMotion` / `EquipSender` / `EquipView` | new | 2715604612 / 1786106525 / 3629143436 / 4159698196 | pure model, curves, rate-limited sender, binder |
| `StarterGui.UI.Drafts.EquipScreen` | new template (draft) | — | built by `code/new/build_template.lua` (+ Backdrop) |
| `StarterPlayerScripts.Client.Controllers.UIController` | edited | 3128215087 → 383128895 | 3 hooks: `BeforeRespawnNow` before RequestRespawnNow, `RespawnNow` = hud:TryRespawnNow, Jump skips while `BlocksJump()` |
| `ServerStorage.Tests.Equip.EquipCore.spec` | new spec | — | 17 tests |
| `ServerStorage.Tests.Equip.EquipView.spec` | new spec (helper A) | 3402045858 | 11 tests: template contract, names everywhere, steps, quick loadout, close, destroy |

Specs after the UIController edit: Hud/ 305/0/3, UIKit/ 129/0/1, Equip/ 17/0.

## Shared files (done 2026-10-13, after the Weapons and Inventory turns)
- Move `Drafts.EquipScreen` to `StarterGui.UI.EquipScreen`; `Keys.UiScreens.EquipScreen`; ScreenPolicy
  `EquipScreen = { Layer = "Popup", Order = 7, Transition = "None", FreeCursor = true, OpenSound = false, CloseSound = false }`
  (DisplayOrder 53); the UIKit count specs (+1) and the OpenWipe / LobbyLayout lists.
- LobbyController `deploy()`: open the frame first (join), no new top-level locals.
Until then the controller is installed but idle: UiScreens has no EquipScreen, so it never opens.

## Template contract (EquipView reads these names)
`Screen.Backdrop`, `Screen.Board.{Header.Label, Slot1-4.{Face.{Render, Icon, Check, Glow, Outline}, Caption, ItemName},
Outline, Category.{Title, PrevKey, NextKey, PrevArrow, NextArrow}, Description, Choices.Tile (prototype:
Face.{Render, Icon, Check, Glow, Outline, ItemName}), QuickLoadouts.{Title, Keycap, Loadout1-4.Face.{Number, Primary,
Secondary, Utility, Ability, ItemName, Saved, Check, Glow, Outline}, Hint}, SpawnBtn, BackBtn}`, `Screen.Looks.CardSelected`.

## Rollback
- `EquipController` attribute `Enabled = false`: the frame never opens; the death screen and SPAWN work as before.
- Full removal: delete `EquipController`, restore `code/before/UIController.lua`, delete the template and the spec.

## Helpers (2026-10-13, parallel agents)
- **A (tests):** `EquipView.spec`, 11 tests (`A_tests/NOTES.md`). It found 3 EquipView bugs: the outline flashing back on
  close from READY, timers outliving a close, and the flip shrinking instead of flipping. B fixed them.
- **B (phones):** screens under 500 px tall use the template's `TouchPosition` / `TouchSize` / `TouchHidden` attributes
  (34 attributes). At 844x390: tiles 77 px, names 16 px, taps 46 px. Desktop sizes are unchanged. Notes and rollback
  are in `B_phone/NOTES.md`.
- **Coordinator:** the desktop choice row moved 22 px up (Category 446 → 438, Description 490 → 482, Choices 604 → 582,
  DESK_GRID.Y): B's probe showed a hovered tile 6-17 px into the death card's top.
- After both: Equip/ 28 passed, 0 failed. EquipView 2798203330.
- **C (prep):** `C_prep/`: `apply_registry.lua` and `apply_lobby_hook.lua` (dry-run by default; dry runs passed), the
  playtest scripts (`C_prep/playtest/`) and `specs_after.lua`. Its review of the respawn watch led to these coordinator
  fixes (EquipController 708050544, EquipView 4159698196):
  - only the respawn timer (RespawnAt − SplatWipe.CoverLead), RESPAWN NOW, the life ending or leaving lock the frame;
    a menu's open wipe while dead no longer does;
  - a reveal still clearing at the open makes the frame wait rather than skip the death;
  - one open per death, keyed on when it began;
  - no Random roll or save when the life ended another way;
  - one sender for the whole session;
  - a guarded open;
  - Heartbeat instead of RenderStepped;
  - the join frame closes by itself once deployed, or when the results / vote show;
  - a press right after BACK reopens at once;
  - `SelectedLoadout()`;
  - pad hint "Press X to respawn now" when READY.
  Lobby hook H2 sends the frame's selected loadout in RequestDeploy: a quick loadout's select hasn't synced back yet when
  the deploy goes out.

## Registry + lobby hook applied (coordinator)
| Instance | Before | After |
|---|---|---|
| Keys (21 screens: + EquipScreen) | 4142244562 | 3399078766 |
| ScreenPolicy (EquipScreen = Popup Order 7 → 53) | 916833768 | 2828751578 |
| Tests.UIKit.UiScreens.spec (21) | 1069624586 | 596138557 |
| Tests.UIKit.Contracts.spec (screens 21) | 2773941465 | 717009038 |
| Tests.UIKit.Integration.UiTemplatesLive.spec (>= 21) | 186138075 | 1754199204 |
| LobbyController (deploy() hook H1 + RequestDeploy LoadoutIndex H2) | 3091513811 | 2870256802 |
| template | UI.Drafts.EquipScreen | UI.EquipScreen |

These were applied by `C_prep/apply_registry.lua` and `apply_lobby_hook.lua`; `REVERT = true` undoes each.
Specs: UIKit/UiScreens 15/0, Contracts 9/0, OpenWipe 9/0, Equip 28/0. Lobby/ is 259/3; the 3 failures (LobbyDrips,
LobbySpawnShine) are tween-timing specs that failed the same way in the Inventory session's full suite before these
edits.

## Playtest 1 (2026-10-13)
- Boot clean: "bound 21 designer screen(s)", no EquipController warnings.
- **JOIN: PASS.**
  - SPAWN opened the frame instead of deploying (Deployed stayed false). It showed 5 PRIMARY tiles, loadout 4
    pre-filled and quick loadouts 1-4.
  - Quick loadout 3 gave READY! (lime slots), then the frame's SPAWN deployed with LoadoutIndex 3 (the H2 fix).
  - Captures in the session.
- **RESPAWN:** a sea death on Test Arena. DeathKey was set (the frame opened or judged the death), but no open was
  seen: the poll began ~8 s after the death, past the 8.6 s lock.
- The playtest was then stopped from outside (not by either peer session) before the logger run.
- **Visual fixes owed (template):**
  - Header.Pill still holds the SuperJumpHint pill's own "Hold … To" text under the header label.
  - Backdrop: make it more opaque (the lobby HUD shows through at the bottom).
  - These template edits were blocked by the auto-mode permission check ("shared resource"); they need the user's OK.

## Playtest 2 (2026-10-13, Studio in front, the user's OK): LIVE
- Template fixes, made with the user's OK: the header pill's leftover "Hold" / "To Plan A SuperJump" labels were
  removed, and the Backdrop is now 0.1 transparent with no gradient. Both checked live: the header reads "TIDEWATER
  PLAZA • CAPTURE THE FLAG".
- **JOIN: PASS again.** SPAWN opened the frame, and its SPAWN deployed.
- **RESPAWN (automatic): PASS.**
  - Timeline: sea death at 9699.27 (os.clock) → frame OPEN at +0.59 s → picks (Primary → Utility → Ability;
    Secondary skipped) → READY → locked and closed at +8.60 s (the timer cover) → respawned.
  - The record had WeaponPrimary InkShotgun (in hand), WeaponUtility InkRPG, SpecialId InkTempest: the 3 picks.
- **RESPAWN NOW: PASS.** The frame opened at +0.62 s and GO came at +5.14 s. Ink AK / Ink Grenade / Tidal Slam were
  picked 0.25 s apart, then 0.1 s later the death card's RespawnButton was pressed. The lock flushed one merged save
  before the request, and the record had InkAK / InkGrenade / TidalSlam.
- Console: no EquipController, WeaponsScreen or Inventory errors or warnings.
- Then `EquipController.Enabled = true` in Edit: **the frame is live**. Equip/ 28/0, UIKit/UiScreens 15/0.
- The Studio test profile (DataStore InkwaveProfiles_Studio, never the live one) was changed by the tests: the selected
  loadout is now 3, and loadout 3 holds Ink AK / Ink Pistol / Ink Grenade / Tidal Slam.
