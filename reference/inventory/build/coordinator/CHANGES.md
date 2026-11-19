# Inventory build — coordinator record (2026-10-13)

User: "Go with all the recommendations and then implement and make this plan live within the game. This is just going to be
a temp frame, ill be changing this later", then "Open other chats/worktrees to speed up the process".

## Team
- Helper S (server): RequestOpenCrate / RequestUseItem, CrateResult / UseItemResult, MenuLead, ConsumableConfig,
  ConsumableService, schema v10, boosts in rewards, quest rewards, admin `item`. Records: build/S/.
- Helper C1 (screen): InventoryController.InventoryScreen / InventoryModel / Motion + specs. Records: build/C1/.
- Helper C2 (controller): InventoryController (+ Flow) + spec. Records: build/C2/.
- Contract: build/CONTRACT.md (server + client sections, template part map, art ids, renames).

## Peers in the same Studio (turn order on shared files: Weapons → Inventory → Equip)
- "Weapon Plan UI redesign": owns Keys.UiScreens / ScreenPolicy / LobbyController (+LobbyFlow, Hud, ProfileAdapter, InputRouting,
  LateScreens) / UIKit + Lobby specs / schema v9 / remotes 8 → 10 until it hands over. LoadoutScreen + LoadoutEditScreen moved to
  Drafts; WeaponsScreen is live (19 screens).
- "Guns & Ability equipping frame": EquipScreen (Popup Order 7 = DisplayOrder 53) after us.

## Done by the coordinator
- `Client.Controllers.InventoryController` stub created (C2 replaces it).
- Template `StarterGui.UI.Drafts.InventoryScreen`, built by `build/C/template/build_template.lua` (705 descendants):
  clones Settings' Heading / tab pill / CloseBtn and the Shop's Currency / BackBtn / panel art; the rest native.
  Fixes found by Edit-mode captures: TextWrapped=false after TextScaled turned scaling off; a child named "Name" shadows the
  property (→ ItemName / SkinName); the pop-up moved to `Screen.PopupStage` above `PopupDim`.
- Consumable icons rendered from the preview (build/art/*.png) and uploaded: XpBoost 101572024976062, CoinBoost
  76431255525009, QuestReroll 135136708363230.
- Staged hooks: build/coordinator/HOOKS.md.

## Shared-file turn (Weapons handover → Inventory → Equip), 2026-10-13
Handover from the Weapons session: 19 screens, 10 validators, schema v9; checksums verified unchanged before editing.
Coordinator edits (multi_edit / anchored replace, all exact-anchor, one each):
| File | Before (Weapons handover) | After | What |
|---|---|---|---|
| Shared.Types.Keys | 2335212834 | 4142244562 | UiScreens += InventoryScreen (S also edits Keys? no — S: Remotes/Net/Schemas/Profile only) |
| UiScreens.ScreenPolicy | 2741831456 | 916833768 | InventoryScreen = Menu Order 2 (DisplayOrder 42), Pop, OPEN/CLOSE, OpenWipe |
| LobbyController.LobbyFlow | 624748204 | 9499963 | ScreenNames.Inventory, open() "Inventory" branch, ScreenId comment |
| LobbyController.InputRouting | 494355356 | 846563448 | Back + TabPrev/TabNext allowed on "Inventory" |
| LobbyController | 2015198720 | 3091513811 | Back: CloseCard first on the Inventory; TabPrev/Next → InventoryCall("CycleTab"); public :OpenScreen / :Back / .InventoryCall / .WireInventoryBadge; WireInventoryBadge() in the ready block |
| Screens.LobbyScreen.Hud | 4240000877 | 2193237845 | InventoryBtn → actions.Open("Inventory"); SoonButtons drops Inventory; header |
| Tests.UIKit.UiScreens.spec | 3559479050 | 1069624586 | 19 → 20 screens |
| Tests.UIKit.OpenWipe.spec | 1280340579 | 3497927495 | + InventoryScreen in the wiped list |
| Tests.Lobby.LobbyHud.spec | 1275624390 | 3600430194 | Inventory opens (calls.Open), no longer Soon |
| Tests.Lobby.LobbyFlow.spec | 2317461613 | 1905295956 | + "opens the Inventory over the lobby..." |
Template: StarterGui.UI.Drafts.InventoryScreen → StarterGui.UI.InventoryScreen (+ DesignWidth/DesignHeight 1920x1080, Note).
Filters after: Lobby/LobbyFlow 16/0, Lobby/LobbyHud 14/0, Lobby/PreviewInput 12/0, UIKit/UiScreens 15/0, UIKit/OpenWipe 9/0, Inventory 125/0/0.
Rollback (client wiring): revert the rows above (old/new strings in this file's history; template back to Drafts).

## Verification (2026-10-13)
- Helpers: S (server) + C1 (screen) + C2 (controller) — records build/S, build/C1, build/C2 (CHANGES.md + checksums each).
- Full suite (Edit, Studio NOT drawing): 5218 passed, 7 failed, 92 skipped. The 7 = LobbyDrips, LobbySpawnShine x2, UiFx x2,
  UiFxOoze (tween timing: fail when Studio isn't rendering) + Maps/TidewaterPlaza "TestingMap validates" (pre-existing).
- Playtest (Studio hidden: client RenderStepped 0, viewport 1x1):
  - boot clean, 21 screens bound (Equip session added EquipScreen meanwhile), profile migrated v8 -> v10;
  - server Give: crates + consumables reach the client (InventoryController State: Crates/Consumables, badge 33, 7 tiles);
  - DevBridge "Open" -> LobbyController:OpenScreen -> InventoryScreen shown;
  - Press Tile_KoiCrate -> card; Press Open1Btn -> RequestOpenCrate -> CrateShow (StartAt = now + MenuLead 1.6) + CrateResult Ok
    {StartAt, End = StartAt + 8.93}; controller "away" (Busy, count held at 11); server count 10, busy lock released after End.
  - NOT verified (needs Studio in front): the wipe cover / hide / return (all RenderStepped-driven: stalled at 0 frames), the
    on-screen look of tiles / card / contents / motion, USE live.

## Visual + live verification (2026-10-13, Studio in front)
- Edit previews (build/coordinator/preview_rest.lua = C1's preview_edit with the entrance played first): grid at rest, hover
  (lift, yellow outline, drips), Koi card (odds bars, refund line, View, OPEN x1/x5, x10 locked "NEED 3 MORE"), Contents
  (tiers best-first, stars, per-skin %, gun icons, fine print). Fix applied: the heading's "INVENTORY" was clipped (FitLine
  enlarged a 128 px box) -> Heading.Label height 0.46 + TextWrapped=false (live template + builder).
- Playtest (16 fps): Inventory opens from the flow; the join bundle card covers it until closed (normal join popup);
  Koi Crate OPEN x5: lime burst, every OPEN locks "OPENING", wipe covers, Inventory hides, 5 Koi crates drop on the plate,
  results, the Inventory comes back by itself with x10 -> x5, CRATES 29 -> 24, coins 98,875 -> 108,875 (4 duplicates
  +10,000), one new skin (InkAK_KoiPond). USE 2x XP Boost: UseItemResult Ok (+1800 s), x3 -> x2, "ACTIVE · 29:58 LEFT",
  tile timer chip. Output clean (no warnings / errors). History: open -> away -> covered -> return -> returned.
- Test profile (InkwaveProfiles_Studio) now holds those crates / boosts.

## Walk during the crate show (2026-10-13)
User: "When someone is opening a chest make it so that they are able to walk around. Right now when a player opens a crate
they get frozen in 1 spot".
- Cause: LobbyController only lets the walker move on its lobby screen (`apply`: `SetTurnEnabled(... shown ==
  LobbyScreen ...)`). The Inventory hand-off only HID the InventoryScreen under the wipe, so the lobby flow still had
  "Inventory" on top for the whole show, and walking stayed off. CrateController / LobbyPlateService never lock the walker.
- Fix (InventoryController only, no shared files): `WalkDuringShow = true`.
  - Under the away wipe's cover, after the hide, `LobbyController:Back()` takes the flow back to the lobby: lobby HUD, walking.
  - At showEnd - coverTime, `LobbyController:OpenScreen("Inventory")` (the flow's own open wipe). Shown releases the
    held count under the cover; Step plays PlayEntrance + PunchCount at the reveal, then finishes.
  - No return when the player deployed, moved to another screen, a `ReturnBlockers` pop-up is up
    (EquipScreen / SettingsScreen / MonetizationPackScreen), or they reopened the Inventory mid-show. In that last case
    the real count shows at once and OPEN stays locked until the show ends.
  - Rollback: `InventoryController.WalkDuringShow = false` (the Inventory stays the flow's screen, player stands still).
- Checksums: InventoryController 4112072066 -> 3826523830; Tests.Inventory.InventoryController.spec 892662994 -> 1224013519
  (+4 specs: walked show + return, no return over a pop-up, mid-show reopen, switch off).
- Specs: Inventory 136/0/0, Lobby/LobbyFlow 16/0, Lobby/LobbyHud 14/0, UIKit/OpenWipe 9/0.
- Live (Studio in front, ~11 fps): StreetPaint OPEN x5 -> cover at 3.6 s -> screen LobbyScreen, WalkEnabled true ->
  D moved the walker x -7.7 -> 22.0, Space jumped (y 3 -> 10.6), S walked back (z -16.3 -> 3.2), all while the opening was
  "Away" -> Inventory came back by itself (count 11 -> 6) -> opening finished. Output clean. (A x1 show is shorter than a
  tool round trip: it returned before the keypress landed.)

## Hide the lobby buttons during the crate show (2026-10-13)
User: "Hide the lobby buttons during the crate show".
- InventoryController only: `HideLobbyHud = true` (rollback = false: walk with the lobby buttons up).
  - Under the away cover, right after the flow's Back, `UiScreens:Hide("LobbyScreen", { Transition = "None" })`.
    LobbyController still has LobbyScreen as its screen, so walking stays on; UiScreens:Hide also clears a gamepad
    selection inside it, so the stick walks.
  - Back again:
    - after the Inventory's return: the Inventory covers it, and the flow's next Back shows it with its intro;
    - when the show ends on the plain lobby with no return (pop-up / timeout): `finish` fades it back
      (`UiScreens:Show`, Wipe false);
    - after a deploy: the flow shows it on the next lobby visit.
- Checksums: InventoryController 3826523830 -> 3476210457; spec 1224013519 -> 569352037 (applied by
  coordinator/hud_spec_patch.lua; +2 specs: deploy keeps it away, switch off).
- Specs: Inventory 138/0/0, Lobby/LobbyFlow 16/0, Lobby/LobbyHud 14/0, UIKit/OpenWipe 9/0, UIKit/UiScreens 15/0.
- Live (Studio playtest after the Weapons session's RemoteFuzz run):
  - StreetPaint OPEN x5 -> cover -> screen LobbyScreen, WalkEnabled true, UiShown {} (LobbyScreen gui Enabled false)
    for the whole show; A moved the walker x -5.9 -> -22.0.
  - The Inventory returned by itself (count 6 -> 1). History: ... covered walk hudAway return opening:returned.
  - Inventory Close -> LobbyScreen shown again (cue Quick), walking on.
  - No Inventory or lobby output. Unrelated in that run: server AvatarService:386 script timeout during a ~51 s boot,
    and a bot Movement.Flight flag.
  - The MCP screen_capture came back blank in Play (Roblox top bar only).
