# Inventory build, helper C2 (controller), 2026-10-13

Contract: `../CONTRACT.md` "C2". Plan: `../../PLAN.md` §3, §6.

## In Studio (WIP)
| Instance | What | Checksum (h*31+byte mod 2^32) |
|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController` | the controller (replaced the coordinator's stub, 836435279 = `before/InventoryController.stub.lua`; first push 3586473111) | 4112072066 |
| `...InventoryController.Flow` (new ModuleScript) | the pure rules | 1370166871 |
| `ServerStorage.Tests.Inventory.InventoryController.spec` (new) | 25 specs (Flow + the controller on a stand-in env/binder) | 892662994 |

Local copies: `code/InventoryController.lua`, `code/Flow.lua`, `code/InventoryController.spec.lua`.
Push recipe: the 8893 http server, checksum the old source, then `ScriptEditorService:UpdateSourceAsync`.
Rollback: put `before/InventoryController.stub.lua` back as the controller's source and delete `Flow` + the spec.

## Spec results
- `RunDetailed({ Filter = "Inventory/InventoryController" })`: 24 passed, 0 failed on the first push; 25 with CloseCard / CycleTab.
- `RunDetailed({ Filter = "Inventory" })`: 118 passed, 0 failed, 5 skipped after the second push. This includes helper S's and C1's specs.
- Integration check in Edit mode: C1's real binder was bound to a clone of the Drafts template, and this controller ran against it with a stand-in env.
  - Covered: sync, tab cycle, card close, OPEN ×5 through the throw, wipe-away and return (count 7 → 2, Busy cleared), and USE with Used / refused.
  - No warnings or errors.
- require / Init / Start in Edit mode finish without yielding (coroutine check).

## Public API
- `InventoryController:Open()`: calls `LobbyController:OpenScreen("Inventory")` if it exists, else `UiScreens:Show("InventoryScreen")`.
- `InventoryController:Back()`: calls `LobbyController:Back()` if it exists, else `UiScreens:Hide`.
- `:GetBadge() -> number` and `.BadgeChanged: Signal<(number)>`. The badge counts every unopened crate plus the consumables marked NEW.
- `:GetState() -> State` returns CONTRACT's C1 `State` shape. `:Inspect()`.
- (second push, C1's note) `:CloseCard() -> boolean` handles Esc / B: true means the open card is closing; false means go Back. `:CycleTab(±1)` handles Q / E and LB / RB. Both work only while the screen is shown.
- The binder's actions are `:RequestOpen(id, n)`, `:RequestUse(id, slot?)` and `:MarkSeen(id)`.
- Specs use `:HandleProfile(view)`, `:HandleNotify(payload)` (also `:HandleCrateResult` / `:HandleUseResult` / `:HandleCrateShow`), `:Step(dt, now?)`, `:UseEnv(partial)`, `:UseBinder(stand)`, `:SetShown(bool)` and `:Stop()`.
- Studio DevBridge (child BindableFunction, running client only) takes these commands:
  - "State"
  - "Mount": clones `UITemplates.Drafts.InventoryScreen` (or `StarterGui.UI.Drafts`) into PlayerGui as `InventoryScreenMount`. It does this only while the screen isn't registered, and binds C1's binder to it.
  - "Unmount", "Open", "Close"
  - "Press" `{ Path }`: activates a button under the screen, for example `"Screen.Stage.BackBtn"`.
  - "FakeData" `{ Crates?, Consumables?, Boosts? }`: pass nil to go back to the server's data.
  - "Notify" `<payload>`
  - "FakeOpen" `{ CrateId, Count }`: runs the whole OPEN hand-off on a local CrateController preview show. Nothing is spent and the server isn't involved.

## The show hand-off (server clock = workspace:GetServerTimeNow())
1. OPEN ×N sends `RequestOpenCrate { CrateId, Count }` through a pcall. If the remote is missing, the binder gets `Feedback("OpenRefused", id, "Opening crates isn't ready yet")`.
   - The crate count and the coins hold at the values shown at the press.
   - `State.Busy = true`.
2. Notify `CrateResult`:
   - Refused: `Feedback("OpenRefused", id, Flow.notice(Reason))` and the hold is released.
   - No answer within 10 s: refused with "Timeout".
   - Ok: `binder:Throw(id)` plays. The wipe-away starts after `clamp(StartAt − coverTime − now, 0.15, 0.6)`, about 0.35 s, so the cover lands at StartAt, when the marker ring appears.
3. The wipe-away runs `OpenWipe.Open(InkSplatterScreen, onCovered)`. Under the cover, `UiScreens:Hide("InventoryScreen", { Transition = "None", Sound = false })` runs, which triggers `binder:Reset`. If the wipe can't play, the screen fades out instead.
4. The opener's own `CrateShow` gives `showEnd = StartAt + CrateMath.times(#Items, best, CrateId).End + 2` (2+ crates) or `+ 0.5`. If no CrateShow was seen, the end is `CrateResult.End` + the same tail. The fallback is StartAt + 40 s.
5. At `showEnd − coverTime` (1.2 s), the controller calls `UiScreens:Show("InventoryScreen", { Wipe = true, OnPresent, OnReveal })`.
   - OnPresent runs under the cover: the hold is released and the new count goes in through SetState.
   - OnReveal runs as the hole opens: `binder:PlayEntrance()`, then `binder:PunchCount(id)`. Busy goes back to false.
6. The screen doesn't come back in these cases:
   - the player deployed (CrateController cuts the show anyway);
   - `LobbyController:GetScreen()` changed since the CrateResult, for example after Esc;
   - the Inventory wasn't on screen at the CrateResult;
   - the Inventory is already shown again.

   In each case the hold is released at that moment.

## Other behaviour
- Normal opens: on `UiScreens.Shown`, `binder:PlayEntrance()` plays once the screen is in view. That means enabled, with the open wipe's phase at Clearing or Done. If that never happens it plays after 3 s anyway. While shown, `binder:Step(dt)` runs every frame and SetState runs once a second for the timers.
- USE sends `RequestUseItem { ItemId, Slot? }`.
  - Quest Reroll with no slot uses the first unfinished quest from `view.Quests.Slots`. If there are no quests it refuses with "NoQuests"; if every quest is done, with "AllDone".
  - `UseItemResult` Ok gives `Feedback("Used", id)`. A refusal gives `Feedback("UseRefused", id, notice)`.
  - One use runs at a time, with a 10 s timeout.
- NEW is the session baseline. The first view of each kind sets the baseline, and a count that rises above it is marked NEW.
  - A drop lowers the baseline, and a count of 0 clears NEW.
  - NEW is cleared by `actions.Seen`, OPEN and USE.

## For the coordinator (LobbyController wiring)
- Add `LobbyController:Back()` and `LobbyController:OpenScreen("Inventory")`. InventoryController finds them through `pcall`. `GetScreen()` already exists and is used for the return check.
- Hud InventoryBtn calls `InventoryController:Open()` (or the flow directly). The Hud badge comes from `InventoryController:GetBadge()` plus `InventoryController.BadgeChanged:Connect(...)`.
- Require InventoryController lazily or at top level from LobbyController; InventoryController requires LobbyController only lazily, at runtime. Do **not** add "LobbyController" to InventoryController's Dependencies or "InventoryController" to LobbyController's unless the other one is left out (no cycle).
- InputRouting (C1's request):
  - Esc / B on the Inventory: `if InventoryController:CloseCard() then return end`, then `LobbyController:Back()`. CloseCard never calls Back, so there is no loop.
  - Q / E and LB / RB: `InventoryController:CycleTab(-1 / +1)`.
  - The binder's own BackBtn already closes the card first.

## Not verified (needs a playtest)
- The real UiScreens / OpenWipe / SplatWipe timing, live: the Revealed check, covering at StartAt, and the return cover landing as the results strip leaves.
- C1's binder against this controller: it wasn't in Studio yet, so the live calls were only checked against a stand-in.
- The live remotes and Notify payloads from helper S. The remotes aren't declared yet, so OPEN / USE refuse with "isn't ready yet".
- A deploy mid-show and Esc mid-show, live.
