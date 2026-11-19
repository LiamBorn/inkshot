# Equip frame — C_prep (registry patch, lobby hook, playtest scripts), 2026-10-13

Prepared by a helper session, READ-ONLY in Studio: nothing in the WIP place was changed. Every script here is an
`execute_luau` snippet for the coordinator (pass the whole file as `code`). Both patch scripts default to
`DRY_RUN = true`; both dry runs were run against the live place (results below).

## Files

| File | Datamodel | What |
|---|---|---|
| `apply_registry.lua` | Edit | Drafts.EquipScreen -> UI, Keys.UiScreens, ScreenPolicy rule + header line, the 3 UIKit count specs. Params `OLD_COUNT` / `NEW_COUNT` (20 / 21), `LIVE_OLD`, `DRY_RUN`, `REVERT`, `REQUIRE_ALL`, `POPUP_ORDER` (7), `EXPECT` (pinned checksums) |
| `apply_lobby_hook.lua` | Edit | LobbyController `deploy()` hook (H1) + the RequestDeploy LoadoutIndex fix (H2, `FIX_LOADOUT_INDEX`). `DRY_RUN`, `REVERT`, `EXPECT` |
| `lobby_deploy_patched.excerpt.lua` | — | reference copy of `deploy()` as the hook script writes it (patched LobbyController checksum 2702746166) |
| `specs_after.lua` | Edit | runs UIKit/UiScreens, UIKit/Contracts, UIKit/OpenWipe, Lobby/, Equip/ in a `task.spawn`; summary on `ServerStorage.DevTools` attribute `EquipSpecs` |
| `playtest/a_boot_deploy.lua` | Client | waits for `PlayerGui.LoadingDoneAt`, checks Equip DevBridge `State` (Enabled / Bound / Broken / Source), stuck mouse buttons, presses SPAWN (`LobbyController.DevBridge "Action" "Deploy"`) in a task.spawn |
| `playtest/a2_after_deploy.lua` | Client | where the press went; if the JOIN frame is open, presses its SPAWN button (`"Press" {Screen="EquipScreen", Path="Screen.Board.SpawnBtn"}`) |
| `playtest/b1_sea_death.lua` | Client | arms the sea death (Heartbeat steps the root toward (x, -15, -300) at 100 studs/s, self-disconnects on death / 5 s) and returns at once |
| `playtest/b2_wait_frame.lua` | Client | polls until the RESPAWN session is open; death->open time, RespawnReadyAt / RespawnAt, screens + blur, model, owned choices, and a RESPAWN NOW hit test (`GetGuiObjectsAtPosition` on the death card's RespawnButton) |
| `playtest/c_pick.lua` | Client | Burst Rifle -> RPG -> Ink Tempest via DevBridge `Slot` / `Pick`; tile k = (1 if 2+ owned: Random first) + place in `State.Model.Choices[key]`; writes `EqQaExpect` |
| `playtest/check_record.lua` | Client | after a respawn / deploy: the record's WeaponPrimary / WeaponSecondary / WeaponUtility / SpecialId (+ LoadoutIndex) vs `EqQaExpect` / `EqQaExpectIndex` |
| `playtest/d_server_loadout.lua` | Server | temp non-Archivable Script reads the LIVE InventoryService (selected index, loadouts 1-4, owns), writes JSON to its attribute; compares record + profile with `EXPECT`; destroys the Script. Optional `GRANT` (writes the Studio profile) |
| `playtest/e_respawn_now.lua` | Client | waits for RESPAWN NOW ready, picks (starter items), 0.1 s, presses the death card's RespawnButton through `LobbyController.DevBridge "Press"`; checks the lock flushed RequestSaveLoadout |
| `playtest/f_join.lua` | Client | lobby: SPAWN -> join frame -> `Quick` 3 -> confirm (`CONFIRM` = "SpawnBtn" / "F" / "Lock"); writes the expectations for check_record |
| `playtest/z_cleanup.lua` | Client | clears `EqQa*` marks, closes a frame left open, reports stuck mouse buttons |
| `snapshots/` | — | exact copies of the live scripts at prep time (checksums below) |
| `tools/receiver.py` | — | the POST receiver used for the snapshots (port 8894, stopped) |

## Order (coordinator)

1. Ask the Weapons / Inventory sessions; re-run `apply_registry.lua` as is (dry run). It prints the probes: Keys
   entry count, the three spec numbers, the UI ScreenGui count, the free DisplayOrder. Set `OLD_COUNT` / `NEW_COUNT`
   (and `LIVE_OLD` if UiTemplatesLive's `>=` differs) to what it found, dry-run again, then `DRY_RUN = false`.
   - **Applying it makes the respawn frame live on the next client boot**: EquipController's attributes are
     `Enabled = true, Respawn = true, Join = true` today. For a staged rollout set `EquipController.Enabled = false`
     first (PLAN §13 E3 said "Enabled stays false until E5"; CHANGES.md left it true).
2. `specs_after.lua`, then read `ServerStorage.DevTools:GetAttribute("EquipSpecs")`.
3. `apply_lobby_hook.lua` dry run, then `DRY_RUN = false` (use `EXPECT = <checksum>` from the dry run to pin it).
4. Playtest (one at a time, Studio in front, confirm it's your playtest): a -> a2 -> b1 -> b2 -> c -> wait for the
   automatic respawn (~10 s after the death) -> check_record + d -> b1 -> b2 -> e -> (~3 s) check_record + d
   (`EXPECT = { Primary = "InkAK", Utility = "InkGrenade", Special = "TidalSlam" }`) -> lobby (fresh playtest, or the
   HUD's Lobby [L]) -> f -> (~3 s) check_record + d (`EXPECT_INDEX = 3`, EXPECT = loadout 3) -> z_cleanup.
   - The playtests WRITE the Studio test profile (DataStore InkwaveProfiles_Studio): c and e save picks into the
     selected loadout, f selects loadout 3. Tell the user afterwards.
5. Record the new checksums in `../CHANGES.md`. Rojo / InkSync can overwrite Studio-only edits: the local copies are
   `snapshots/` (before) and the patch scripts (after; `REVERT = true` undoes each).

## Dry runs done here (2026-10-13, live place, nothing written)

- `apply_registry.lua` with `OLD_COUNT 19, NEW_COUNT 20, LIVE_OLD 20` (today's real numbers): every anchor ok; the 3 titles
  that already said 20 (stale against 19) were left as they are, all 5 patched sources compile, patched Keys evaluates to 20 screens, EquipScreen
  DisplayOrder 53, orders in use after the patch 8,9,22,23,24,40,41,43,44,46,47,48,49,50,51,52,53,55,57,70 (53 unique,
  < quest banner 55, < 56, < InkSplatter 70). Would write Keys 2335212834 -> 834809630, ScreenPolicy 2741831456 ->
  4206422178, UiScreens.spec 3559479050 -> 1053049398, Contracts.spec 2235828095 -> 3037914751, UiTemplatesLive
  186138075 -> 1291882722.
- With the defaults (20 -> 21) it aborts cleanly today: "Keys.UiScreens has 19 entries but APPLY expects 20".
- `apply_lobby_hook.lua`: H1 + H2 ok, the patched LobbyController compiles (104733 bytes), top-level headroom after the
  patch: 3 more locals would still compile (the hook adds none). Would write 440498839 -> 2702746166.
- All 13 scripts here compile (loadstring), plus d's inner probe source.

## Anchors (exact strings; checksum = (h*31+byte) mod 2^32 of the anchor text)

| Edit | Anchor | Checksum |
|---|---|---|
| Keys | `"\t},\n\n\t-- (wave H, Chat 30) Designer attributes on the authored screens"` (the UiScreens block's close; the entry goes in front) | 2568630335 |
| ScreenPolicy rule | `"\tInkSplatterScreen = { Layer = \"Transition\", Order = 0, Transition = \"None\" },\n"` (inserted before it) | 3600245075 |
| ScreenPolicy header | the 2 lines `"\t  Popup 46      MonetizationPackScreen (the bundle card) ... (not exclusive), modal, frees the cursor\n"` | 2708497283 |
| UiScreens.spec expect | `"\t\t\tt.expect(#SCREEN_NAMES).toBe(N)\n"` | 19: 2760097506, 20: 2760118648 |
| UiScreens.spec title | pattern `has a rule for each of the (%d+) screens with unique display orders` | 19: 2171667706, 20: 2128600356 |
| UiScreens.spec header | pattern `transition policy of the (%d+) designer screens` | 19: 4004352629, 20: 3543597343 |
| UiScreens.spec templates title | pattern `include the (%d+) Keys%.UiScreens screens` (says 20 today: stale) | 20: 3038727419 |
| UiScreens.spec templates comment | pattern `appeared%): the (%d+) screens the game binds` (20 today) | 20: 3564176488 |
| Contracts.spec expect | `"\t\t\tt.expect(screens).toBe(N)\n"` | 19: 3274589235, 20: 3274610377 |
| UiTemplatesLive `>=` | `"\t\tt.expect(report.Screens >= N).toBe(true)"` (20 today) | 20: 30203159 |
| UiTemplatesLive header | pattern `at boot: the (%d+) screens, no` (20 today) | 20: 3442159566 |
| Lobby H1 | `local function deploy()` + its LoadingUp() early return (4 lines, ends `"\tend\n"`) | 1486031009 |
| Lobby H2 | `"\tif not fire(\"RequestDeploy\", { LoadoutIndex = data.Selected }) then\n"` | 988047287 |

Live checksums at prep time (unchanged at the end of the prep): Keys 2335212834, ScreenPolicy 2741831456,
UiScreens.spec 3559479050, Contracts.spec 2235828095, UiTemplatesLive.spec 186138075, OpenWipe.spec 1280340579,
LobbyLayout.spec 4257385500, LobbyController 440498839, InputRouting 494355356, LobbyScreen.Hud 1040968430,
EquipController 683196640, UIController 383128895, MatchHud 2783965394, RespawnFlow 3658082944, SplattedScreen
1200720383. Note: the Weapons session had already run (Keys/specs at 19, WeaponsScreen Menu 41), and the UIKit /
Lobby specs changed between two of my reads a minute apart (UiScreens.spec 15401 -> 15505 bytes), so expect more
drift before the patch runs.

## Registry facts checked

- Popup is base 46 (Exclusive false, Modal, FreeCursor). Order 7 = 53 is free; so is 54 (Order 8). 47-52 are the
  Results layer, 55 the quest banner, so if 53 is taken the only other legal Popup slot is Order 8 (54).
- UiScreens.spec rules: unique DisplayOrders; every screen < InkSplatterScreen (70); every non-Settings /
  non-Transition screen < QuestCompletedScreen (55) and the banner < 56. 53 passes all. The authored-templates tests
  need EquipScreen in StarterGui.UI with numeric DesignWidth / DesignHeight (1920 / 1080, 403 descendants, 0 scripts).
- **OpenWipe.spec needs no change.** It only lists named screens (4 with OpenWipe, 11 without); it has no count and
  doesn't iterate Keys. EquipScreen has no `OpenWipe`, and EquipController's `UiScreens:Show` passes
  `Transition = "None"`, which disables the open wipe in `UiScreens:Show` (`wantsWipe` needs `opts.Transition == nil`)
  even if the rule had it. Adding "EquipScreen" to its no-wipe list would only document it (that spec is being
  edited by the other sessions: left alone).
- LobbyLayout.spec's list (`WeaponsScreen`, `WeaponShopScreen`) is the lobby menus that must clear the top bar;
  EquipScreen isn't one of them (full-screen popup). No change needed.
- No other spec counts screens (searched Tests, the client, Shared, ServerScriptService).

## Lobby hook: what it does and what else reaches deploy()

The hook (see `lobby_deploy_patched.excerpt.lua`) adds no top-level local: its state is `LobbyController.EquipPassed`
/ `.EquipIndex` through a function-local `equipLink: any`. It uses `LobbyFlow.canSpawn(flow)` on top of
`flow.Deploy == "Idle"` so the frame only opens when a deploy would be accepted. Any error in it is caught and SPAWN
deploys as before.

**H2 is needed (a real bug otherwise):** the frame's QUICK LOADOUT sends `RequestSelectLoadout{3}`, but `deploy()`
sends `RequestDeploy{LoadoutIndex = data.Selected}` in the same frame. `data.Selected` follows the server's
`LoadoutIndex` attribute only after a round trip (`rebuildData` on the attribute change), and
`RotationMachine.Deploy` calls `SelectLoadout(player, loadoutIndex)`. So the server would select 3 and then go back
to the old index, and the player would spawn with the old loadout.

Paths into `deploy()` (RequestDeploy is fired only there; a client-wide grep found no other sender):
1. The SPAWN plate: `LobbyScreen.Hud` Activated -> `deployNow()` -> `actions.Deploy` = `deploy`.
2. F / pad X: InputRouting (3050) -> `runAction("Deploy")` -> `UiFx.Activate(lobbyBinder.Spawn)` -> path 1. The bundle
   card closes first. Without a binder it calls `deploy()` directly.
3. The between-rounds queue: a press while `Loading` / `Waiting` only sets `queued` (no `deploy()`). `SetSpawn(Ready)`
   then calls `task.defer(deployNow)` -> `deploy()`.
4. DevBridge `Action "Deploy"` = path 2; `Press` on the plate = path 1.

With the frame open:
- **F:** EquipController does NOT bind F. The lobby gets it: path 2 -> `deploy()` -> `IsOpen` -> `Confirm` ->
  `lock("Spawn")` -> Spawn -> a nested `deploy()` with EquipPassed -> one RequestDeploy. Cosmetic: the plate's press
  burst / splash plays under the frame.
- **Pad X:** EquipController (3100) sinks it -> `lock("Spawn")`. The frame's SPAWN button does the same.
- **Mouse on the lobby plate:** blocked by the frame's Backdrop (`Active`, visible in Join only).
- **Backspace / B and Q / E:** sunk by the frame (Back closes it; the lobby's Back and tab keys never fire).
- **No double trigger:**
  - A second F finds `routingContext().Busy` (Deploy ~= Idle).
  - Frame SPAWN + F in one frame: the second `deploy()` sees the session Locked and Deploy "Requesting".
    `DeployPressed` is refused.
- Not blocked: WASD / Space still walk and jump the lobby avatar (LobbyWalk) behind the blur. K opens Settings above
  it (57). The bundle card's join popup can still pop under it (Popup 46 < 53).

What bypasses or changes the plan's join flow (PLAN §3.2), all to be decided, nothing fixed:
- **A press between rounds** is queued by the Hud and never reaches `deploy()` until the round is ready. Then the
  deferred `deployNow` -> `deploy()` -> the hook OPENS THE FRAME instead of deploying. A player who queued
  "SPAWNING..." gets a frame and must press SPAWN again.
- **The frame open when the round ends:**
  - F still works as the plan says: the Hud queues it and the frame stays open. At Ready the deferred `deploy()` ->
    `Confirm` -> deploy with the picks.
  - **The frame's own SPAWN / pad X** -> `lock("Spawn")` -> `deploy()` -> `DeployPressed` refused (`canSpawn`: the
    phase isn't Round). The frame closes and nothing is queued: the press is lost.
  - Meanwhile `LobbyFlow` hides the lobby screen for Results / Voting, and EquipScreen (53) sits ABOVE the results /
    vote screens (47-52).
- **A join session never closes on its own:** EquipController's watch ignores Join sessions. A deploy from elsewhere
  (server DevBridge, the old DEV menu), Results / Voting, or leaving the lobby leave it up until SPAWN / BACK.
- **`EquipController:OpenJoin` returns true** while a Locked session is still closing (the 0.32 s before `session`
  clears). A SPAWN pressed within 0.32 s of BACK (or of a refused deploy) is swallowed.
- Cosmetic: the lobby HUD's `PlayExit` doesn't play when the frame opens (the plan said it would). The Backdrop
  covers it.
- DevBridge `"Lock"` is `lock("Dev")`, which never calls Spawn. In the join flow it closes the frame without
  deploying. f_join confirms with the frame's SPAWN button (or F) instead.

## Respawn watch vs the live MatchHud / RespawnFlow / SplattedScreen (reported, not fixed)

1. **Any SplatWipe locks the frame.** `coverPlaying()` uses the global `SplatWipe.IsPlaying()` (also GooWipe /
   InkSplatter). The menus' open wipe (`UiScreens.OpenWipe`; SettingsScreen has `OpenWipe = true`) plays a SplatWipe,
   so opening Settings while dead locks and closes the frame for that death. `deathKey` keeps it closed. The
   respawn's own cover is the only thing that should count (RespawnFlow phase Covering / its handle).
2. **A re-splat right after a respawn can skip the frame.** If you're splatted while the last respawn's SplatWipe
   reveal is still clearing (about 1.8 s at TimeScale 4), the open check at +0.55 s sees `coverPlaying()`, sets
   `deathKey = respawnAt` ("too late") and never opens the frame for that death. RespawnFlow lets that splatter keep
   clearing over the new death.
3. **Match end saves Random rolls.** At match end / leaving, `lock("Left")` (also "Alive") runs `EquipModel.lock`,
   which rolls Random slots and saves them. PLAN §10 says the frame closes without saving partial Random rolls, so
   `Close` fits "Left".
4. **CoverLead is hard-coded.** `EquipController.CoverLead = 1.4` equals `SplatWipe.CoverLead` (`InkSplat.scaled(0.35)`
   at TimeScale 4). RespawnFlow's actual lead is 0.2 + GooWipe.Close for a goo wipe and 0.5 for the splatter, so the
   frame locks earlier than the cover (harmless). It drifts if TimeScale changes, so read `SplatWipe.CoverLead`
   (already required).
5. **Gamepad hint mismatch.** UiScreens moves the gamepad selection into the Modal Popup (`Select = FirstSelectable`),
   so `BlocksJump` makes pad A pick and X respawn (D8). The death card still shows the Jump key (A) on its RESPAWN NOW
   cap (`SetRespawnKey`).
6. **The RESPAWN NOW press area may be covered.** The frame (53) sits above the death card (22). On respawn the
   Backdrop is hidden, but if the Board's Active parts cover the card's `RespawnButton` (SplatCard.Countdown,
   ZIndex 40), mouse / touch can't press RESPAWN NOW, and touch has no other control. b2 runs the hit test (its
   coordinates are AbsolutePosition space; treat a hit as a lead and confirm with a capture).
7. **EquipSender is replaced on every open.**
   - A save still pending in the previous sender (one that hit its token bucket at the lock) is dropped when the next
     death opens a new session.
   - The buckets start full each session, while the server's limits (RequestSaveLoadout burst 4, 1/s) are shared
     with the lobby's own saves. A refusal is handled: LoadoutResult not ok -> reset + error sound.
8. **The frame can reopen for the same death.** `deathKey` is keyed on RespawnAt. MatchHud notes "RespawnAt may
   arrive after Alive", so a RespawnAt republished mid-death after the frame closed would reopen it (low).
9. **A failed open leaves an invisible session.** `show()` isn't guarded: if it errors after `session` is set (bind /
   view problem), the session stays "open" with nothing visible. In the join flow the next SPAWN still deploys
   (IsOpen -> Confirm); on respawn it locks at the timer.
10. Test condition: the watch, MatchHud.Step and the death screen all run on RenderStepped. With Studio in the
    background the frame never opens.

Checked and fine:
- The lock at `RespawnAt - 1.4` matches RespawnFlow's timer cover (`timerDue`).
- Every RESPAWN NOW path (Space via UIController JumpPressed, the death card button / tap, the frame's pad X, the D10
  quick tap) goes through MatchHud `RequestRespawnNow` -> `OnRespawnNow` -> `BeforeRespawnNow` before the request.
- `Keys.CombatantAttributes` has `RespawnAt` / `RespawnReadyAt`.
- Only GunGame is a non-"Loadout" mode (`NoLoadoutModes`).
- `_hudAllowed` isn't affected by UiScreens popups.
- ProfileAdapter / LoadoutRules / UiFx / Catalog still export what EquipController calls.
- The item ids are `InkBurstRifle`, `InkRPG` (Utility), `InkTempest`. The starter loadout is InkAK / InkPistol /
  InkGrenade / TidalSlam.

## Other risks

- The Weapons and Inventory sessions are editing Keys, ScreenPolicy, LobbyController, InputRouting and the UIKit
  specs. Re-run both dry runs right before applying. Both scripts re-check each source inside the
  `UpdateSourceAsync` callback and abort on any change. A write failure restores the sources (and the template's
  parent).
- `ChangeHistoryService:TryBeginRecording` can return nil from execute_luau (seen 2026-10-08). The scripts then write
  without an undo step and always finish a recording they opened (a stuck recording blocks every MCP session).
- REVERT restores the titles to OLD_COUNT, not to a stale number they may have had before.
- The Studio test profile must own InkBurstRifle / InkRPG for c (it reports "NOT OWNED" otherwise; d can GRANT, which
  writes the profile).
