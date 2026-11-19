# Audit findings: Client UI lobby (46)

Source: the InkShot code audit (12 Nov 2026), findings.json. Each id is AREA#n. Line numbers are from the audit's read of the place on 12 Nov; re-check the live source before editing.

## client_ui_lobby#1 [High] PartyController.PartyScreen:217, 131 (cleared only at 971-972)
- **What:** Every invite card clone goes into `self.Created` and its connection into `self.Connections`. Nothing removes them when a card is destroyed; they are cleared only in `Destroy`, which runs on a re-bind.
- **Why:** 100 online friends and 20 tab switches leave 2,000 destroyed card trees and 2,000 connections referenced. Each search keystroke does the same.
- **Fix:** Keep the connection on the card record and release both with the card; or pool the cards.
- **Library page:** Library/Roblox docs/Cleaning up connections

## client_ui_lobby#2 [High] LC.LobbyWalk:707 (with 630-639, 1014)
- **What:** `resolve(entry)` runs for every walker every render frame. If `CreateDisplayPuppet` fails for one walker, the avatar build and a `warn` are retried every frame, for ever.
- **Why:** One broken avatar on the lobby plate costs every other client an avatar build and a log line 60 times a second.
- **Fix:** Remember the failure (retry after 2 s, with a cap); warn once per walker.
- **Library page:** Library/Roblox docs/Avoiding per-frame allocations

## client_ui_lobby#3 [High] LC.Showroom:885-891; LC.Showroom.Range:1268-1270
- **What:** One error in any frame of the room's `stepRoom` sets `stepFailed` for good; that step is also the only place that writes the camera and checks "the lobby view stopped". In the range, a throwing step warns every frame and keeps the camera taken.
- **Why:** A one-frame error freezes the showroom camera and switches off its emergency teardown; in the range it floods the log and leaves a stuck screen.
- **Fix:** Call `emergencyClose()` when the step fails.
- **Library page:** -

## client_ui_lobby#4 [High] LC.Showroom.Range:1376-1387, 1527-1537
- **Note:** narrow window
- **What:** The wipe's `covered()` callback runs `build()` without checking `destroyed` or the phase.
- **Why:** If the showroom is destroyed while the range is still opening, the hall, render step, input bind, camera take and mouse lock are created after the destroy and never torn down (needs `OpenWipe` to keep running; not checked).
- **Fix:** Return early from `covered()` when destroyed or not "Opening".
- **Library page:** Library/Roblox docs/Cleaning up connections

## client_ui_lobby#5 [High] GamemodesController:1093; GamemodesModel:47, 338-339; MC:915-929
- **Note:** server not read
- **What:** The Ranked lock, the mode list, the "matchmaking off" switch and the `Queueable` / `StudioOnly` checks are client-only. The request is `RequestJoinQueue { QueueId = string }`.
- **Why:** A modified client can send any queue id. If the server does not check it against `QueueConfig`, locked or hidden playlists can be entered.
- **Fix:** Confirm on the server: reject unknown ids, check the level lock, the off switch and the party-leader rule.
- **Library page:** Library/Roblox docs/Validating remotes on the server, Library/Lessons/Never trust the client

## client_ui_lobby#6 [High] PartyController:427-432
- **Note:** server not read
- **What:** The Roblox game invite carries `LaunchData = { PartyFrom = player.UserId }` written by the client.
- **Why:** If the server puts an arriving player into the party named by `PartyFrom` without a matching server-side invite record, a stranger can join any party.
- **Fix:** Honour the launch data only when the server holds a live GameInvite for that inviter and target.
- **Library page:** Library/Roblox docs/Validating remotes on the server, Library/Networking and multiplayer/Parties and Group Teleports

## client_ui_lobby#7 [Medium] MC.MatchmakingModel:672-684, 433 (re-read: `Model.step` has no branch for "Teleporting")
- **What:** The client has no time limit of its own in "Found" or "Teleporting"; only a server message moves it on. The server does listen to `TeleportInitFailed` (`MatchmakingService:1468`), so a normal failed teleport should be reported.
- **Why:** If the server never sends `QueueStatus` (a server error, a dropped message), the player sits behind the full-screen teleport picture with no cancel button, and every new Join is refused locally as "InMatch".
- **Fix:** A watchdog in `Model.step` (for example 25 s in Teleporting) that takes the teleport screen down and returns to Idle.
- **Library page:** Library/Roblox docs/TeleportService, Library/Networking and multiplayer/Teleporting and Multi-Place Games

## client_ui_lobby#8 [Medium] MC:742-749
- **What:** When `QueueStatus Idle` arrives after the teleport screen is up, the controller does nothing and never resets `teleportShown`.
- **Why:** The teleport screen may stay up (depends on TeleportScreen), and on the next search the wipe never starts and a later failure takes the wrong branch.
- **Fix:** In "Done": hide the teleport screen and set `teleportShown = false`, `prepared = false`.
- **Library page:** Library/Roblox docs/TeleportService

## client_ui_lobby#9 [Medium] MC:717-741 with 601-610; MC:724, 900
- **What:** A `TeleportFailed` that arrives while the lime wipe is still closing does not cancel the wipe; when it covers, the banner is removed and the teleport screen shows although the model is back in Searching. In two places the wipe record is dropped without `handle:Release()`.
- **Why:** A teleport screen while really searching, with no banner and no cancel; possibly a lime cover that never opens (depends on SplatWipe).
- **Fix:** Release the wipe in those branches; let `swap` check the model state.
- **Library page:** Library/Roblox docs/TeleportService

## client_ui_lobby#10 [Medium] MC:954-971
- **Note:** server not read
- **What:** Cancel is optimistic: the client goes Idle about 1.2 s after `RequestLeaveQueue` whether or not the server took it.
- **Why:** If the leave is dropped, the player can be teleported after cancelling.
- **Fix:** Stay in a "cancelling" state until `QueueStatus Idle` arrives.
- **Library page:** Library/Networking and multiplayer/Matchmaking Queues with MemoryStore

## client_ui_lobby#11 [Medium] PartyController:447-451; PartyScreen:325; LS.HudPolished:1704
- **Note:** server not read
- **What:** Kick, Promote, "members can invite", "not while searching" and "only the leader starts a match" are UI checks only. Every failure path of `leaderStarts()` returns false and opens Gamemodes.
- **Why:** A non-leader with a modified client can fire Kick or queue alone, unless the server refuses. The refusal reason `NotLeader` exists, so part of it is probably covered.
- **Fix:** Confirm leader checks for Kick, Promote and queue start on the server.
- **Library page:** Library/Roblox docs/Validating remotes on the server

## client_ui_lobby#12 [Medium] LC:1503
- **What:** `openRoom` sets `roomOpen = true` before `hud:Open` and `room:Open`, with no pcall and no rollback.
- **Why:** One error there (for example a missing model) blocks the lobby keys, PREVIEW and the bundle card until rejoin.
- **Fix:** pcall the open and reset `roomOpen`, `roomBundle`, `RoomFromShop` on failure.
- **Library page:** -

## client_ui_lobby#13 [Medium] LC:2752, 2757, 1533; WeaponsScreenFinal:2556, 3208; WeaponsScreenMin:1127; Showroom.Range:655-671
- **What:** `RequestWearSkin` and `RequestSetFavorite` have no client spacing in LC and no debounce in the binders or the range (every other request is spaced). Clicking the skin already worn sends again.
- **Why:** A fast clicker sends one request per click; a rate-limited answer shows "Skin not saved".
- **Fix:** Use the same "latest value wins, one per second" queue as passives.
- **Library page:** Library/Roblox docs/Rate limiting remotes

## client_ui_lobby#14 [Medium] PartyController:418-434
- **What:** No debounce on GameInvite: each click fires the remote, calls `SocialService:CanSendGameInviteAsync` and opens a new prompt.
- **Why:** Remote spam and repeated prompts from normal clicking.
- **Fix:** Mark the card as sent, or a per-target cooldown.
- **Library page:** Library/Roblox docs/Rate limiting remotes

## client_ui_lobby#15 [Medium] LC.Screens.ShopFinal:1444-1453; ShopPage:2630-2640
- **What:** Clicks on an OWNED or SOON price call `ShopController.OnBuy` before the one-purchase guard, with no cooldown.
- **Why:** A spam path if the controller forwards them (ShopController is in another part).
- **Fix:** A 0.3 s cooldown per key.
- **Library page:** Library/Roblox docs/Rate limiting remotes

## client_ui_lobby#16 [Medium] LC.GiftPicker:508-518, 631-659
- **What:** FIND has no debounce and `Search` has no request token; a slow answer for "alice" can arrive after a search for "bob" and select alice. (ShopPage's newer picker debounces its search by 0.4 s.)
- **Why:** The wrong recipient can be selected for a paid gift.
- **Fix:** A `searchToken`; drop old answers; disable FIND while looking.
- **Library page:** -

## client_ui_lobby#17 [Medium] LC.GiftPicker:505-507, 583-588
- **What:** The X button, Escape and B close the panel while a gift is being sent, and `Close` clears `sending`, so a second Send can start. (LC adds a 1 s spacing on `RequestStorePurchase`.)
- **Why:** The "one gift at a time" rule is easy to pass; the server must not rely on it.
- **Fix:** Do not clear `sending` in `Close`.
- **Library page:** Library/Lessons/Never trust the client

## client_ui_lobby#18 [Medium] LC.GiftPicker:338-341
- **What:** Each `fillRows` adds row connections that are removed only in `Destroy`.
- **Why:** About 450 dead connections after 30 opens in a 16-player server.
- **Fix:** A separate list cleared at the start of `fillRows`.
- **Library page:** Library/Roblox docs/Cleaning up connections

## client_ui_lobby#19 [Medium] LC.Screens.MonetizationPackScreen:685-695, 592
- **What:** `PlayClose` stops the card's idle loops only if the gui is already disabled 0.2 s later; the timer pulse tween is not stopped on close at all.
- **Why:** If the hide fade is longer than 0.2 s, eight or more `RepeatCount = -1` tweens keep running on the hidden bundle card until the next open.
- **Fix:** Stop the loops when the gui becomes disabled (`GetPropertyChangedSignal("Enabled")`), and cancel the pulse in `PlayClose`.
- **Library page:** Library/UI and UX/UI Motion Language and Timing (idle loops pause while hidden)

## client_ui_lobby#20 [Medium] LC.Screens.GunPreviewScreen:1252-1261
- **What:** Gamepad A buys in try-out mode. With the Test Range open on top, A is also JUMP, and only the `processed` flag separates them. Not tested on a pad.
- **Why:** A jump could become a purchase (BUY in the range needs no confirm step).
- **Fix:** Ignore A in GunPreviewScreen while the range is open.
- **Library page:** Library/UI and UX/Gamepad and Console UX

## client_ui_lobby#21 [Medium] PartyController:634-637, 649-653
- **What:** A new `PartyBlur` BlurEffect is made on every `UiScreens.Shown`; `Hidden` removes only the first one found.
- **Why:** If Shown fires twice in a row, the lobby stays blurred for the session.
- **Fix:** Reuse the existing blur; destroy all in Hidden.
- **Library page:** -

## client_ui_lobby#22 [Medium] PartyController:56, 172, 630, 664
- **What:** `refreshFriends` is only called with `force = true`, so the 30 s refresh never runs, and there is no PlayerAdded / PlayerRemoving listener.
- **Why:** The ALL list is stale while the party screen is open.
- **Fix:** Refresh from the step while shown and on join / leave.
- **Library page:** -

## client_ui_lobby#23 [Medium] LC.Screens.ShopFinal:1222, 3312-3351; :1221-1224, 1852
- **What:** `Destroy` never unbinds from ShopController; `SetCounters` / `Notice` have no destroyed check. `_ctlBound` is set before `Bind` succeeds, so one Bind error leaves the shop with no buy action and frozen counters.
- **Why:** A dead binder stays writable; one load error makes the shop sell nothing.
- **Fix:** Unbind in `Destroy`; set the flag after a good Bind.
- **Library page:** Library/Roblox docs/Cleaning up connections

## client_ui_lobby#24 [Medium] LC.Screens.WeaponsScreenFinal:1543, 2163
- **What:** `cardCache` never evicts. Every skin list opened keeps hidden cards, each with its own 3D picture, until `Destroy`.
- **Why:** Opening SKINS on 20 guns keeps about 200 hidden pictures in memory on a phone.
- **Fix:** Destroy skin cards when leaving the Skins view, or a small LRU.
- **Library page:** Library/Performance and debugging/Hunting Memory Leaks Step by Step

## client_ui_lobby#25 [Medium] LC.Screens.WeaponsScreenMin:1297-1298
- **What:** With an empty search result, Up or Down runs `math.clamp(x, 1, 0)`, which throws on every key press.
- **Why:** Errors in the output.
- **Fix:** Return early when the list is empty.
- **Library page:** -

## client_ui_lobby#26 [Medium] LC:2845-2856, 2153; LC.LateScreens:123; LC:2673-2675
- **What:** The lobby (screen, keys, SPAWN) starts only after five screen waits in a row, then four `WaitForChild(name, 10)` config waits.
- **Why:** A late bundle card or showroom HUD delays the whole lobby on a slow boot.
- **Fix:** Start once LobbyScreen is bound; LateScreens already binds the rest.
- **Library page:** Library/Production/Case Study - Fast Join and Deferred Loading

## client_ui_lobby#27 [Medium] LC.Showroom:609-610, 632-633, 1115-1118; Showroom.Range:1431-1434
- **What:** If `scene:Open()` returns nil the camera is already taken but the Exit action is dropped. A second `Close` during the opening overwrites the first caller's callbacks. In the range, a close during "Opening" is only queued and `Exit` re-arms only in phase "Open".
- **Why:** Esc and ButtonB cannot leave a dead showroom screen; a player can be stuck in the hall if the wipe's reveal never comes.
- **Fix:** Let Exit through in Opening; queue close requests in a list; add a timeout on Opening.
- **Library page:** -

## client_ui_lobby#28 [Medium] Showroom.Range:1166-1173, 544-577; Showroom.Range.Scene:200; Showroom.Scene:99-107
- **What:** The range writes `CameraType` and `FieldOfView` every frame but does not restore them itself. The lobby's Atmospheres are parked inside the hall folder, so they die with it if it is removed from outside. The room's Lighting restore uses an exact float compare (latent: all its presets are whole numbers today; the Range.Scene copy was already fixed).
- **Why:** Wrong camera or lost atmosphere after an unusual close.
- **Fix:** Save and restore both camera values; park Atmospheres outside the hall; use the tolerant compare in both scenes.
- **Library page:** -

## client_ui_lobby#29 [Medium] LC:3018, 753, 1906-1915; MC:755-766
- **What:** Two `RenderStepped` steps run for the whole session and never disconnect, also during rounds and (MC) on match servers. Each frame: a new Tick table, a pcall closure, `LobbyFlow.present` (a new 13-field table), both showroom binders stepped; in MC a `string.format` with four `tostring` calls.
- **Why:** Garbage and work every frame during gameplay for hidden UI.
- **Fix:** Skip the step while nothing is shown or pending; call `apply` only on change.
- **Library page:** Library/Roblox docs/Avoiding per-frame allocations

## client_ui_lobby#30 [Medium] LS.HudCorner:1819-1861, 640, 1936; LS.HudPolished:1997, 2157-2196, 1413, 974, 2051
- **What:** The live HUD rebuilds its status line and players title every frame (about 20 tables and 10 strings), formats a string per section as a change guard, and reads about 40 gui attributes per frame. With UI SCALE not 1 it also runs `GetChildren` + `FindFirstChild` every frame.
- **Why:** Constant garbage in the screen where players wait the longest.
- **Fix:** Rebuild on change; read switches once in `refit`.
- **Library page:** Library/Roblox docs/Avoiding per-frame allocations

## client_ui_lobby#31 [Medium] PartyScreen:917-919; PartyToast:235, 244-249; GamemodesMinimal:1093-1100; MC:484-512, 818-851; MC.Banner.MatchingBar:1027-1030, 875, 1051
- **What:** Per frame while shown: a tag table and three `FindFirstChild` per party card (up to 200 friends); a recursive `FindFirstChild("Players", true)` over the lobby while an invite shows; about 14 path lookups and unguarded writes in Minimal Gamemodes; during a queue search 5 `FindFirstChild` for the gear button, two pcall closures and unguarded `Text` / `Size` writes for the party line.
- **Why:** Same as above; it grows with the friend list.
- **Fix:** Cache references at bind; render on change.
- **Library page:** Library/Roblox docs/Avoiding per-frame allocations

## client_ui_lobby#32 [Medium] Showroom.Range:1103-1266; Range.Hud:729-830, 355-367; Range.Dummies:530-547; LC.Showroom:814-878; GunPreviewScreen:1168-1197
- **What:** The Test Range step does four `lazy()` module look-ups (closure, pcall, `FindFirstChild`, `require`), a new `RaycastParams` and several tables per frame; its HUD resolves 15 to 20 string paths per frame and writes 6 counter texts to a hidden board; all 4 dummies are re-placed every frame even when still.
- **Why:** The range is the heaviest per-frame code in the lobby.
- **Fix:** Cache modules, params and parts once per open; update dummies only when they move.
- **Library page:** Library/Roblox docs/Avoiding per-frame allocations

## client_ui_lobby#33 [Medium] LC.LobbyWalk:1027-1031, 868-879, 919; WeaponsScreenFinal:1960, 3616, 4350; LC.WeaponsMotion:1001-1007; WeaponsScreenMin:1377-1417; ShopFinal:2717-3027; LC.LoadoutStage:508-577, 621-634
- **What:** More per-frame waste: a raycast per other walker and a closure per walker; a key table per card as a "dirty check"; a forced full repaint every 0.5 s; every landed ink splat rewritten every frame; counter strings formatted every frame; every part colour of the locked-gun tint clone rewritten every frame.
- **Why:** Same as above.
- **Fix:** Guard writes with last values; hoist tables and closures.
- **Library page:** Library/Roblox docs/Avoiding per-frame allocations

## client_ui_lobby#34 [Medium] WeaponsScreenFinal:3102, 4450; LS.HudPolished:1513, 1686; LS.HudCorner:678; LC.StoreButtons:510
- **Note:** UiFx not read in full
- **What:** `UiFx.Button` handles on template buttons are never destroyed; only the screen's own connections are.
- **Why:** Stacked connections and double click sounds per re-bind, if UiFx keeps state per button.
- **Fix:** Check UiFx for a destroy function and call it in each `Destroy`.
- **Library page:** Library/Roblox docs/Cleaning up connections

## client_ui_lobby#35 [Medium] ShopFinal.ShopInk:1832, 1460
- **What:** (Live shop.) `Ink.Clear` ends gem flights without their `onEach` callbacks; `ink:Close` only cleans up in a later `Step`.
- **Why:** Counter shown too low after a quick reopen; pooled droplets kept under the hidden gui if stepping stops.
- **Fix:** Finish flights with callbacks; step until `Step` returns false.
- **Library page:** -

## client_ui_lobby#36 [Medium] `Shared.Core.Loader`:73-82, 282-285; `Client.Bootstrap`:42, 50-53
- **Note:** not in this part
- **What:** The client boot is all-or-nothing: one controller that errors or yields at require, `Init` or `Start` stops every controller. `PartyToast:108` calls `WaitForChild("PlayerGui")` with no timeout inside Start.
- **Why:** One yield in one lobby module would stop the whole client. Belongs to Audit/Shared.
- **Fix:** Keep the rule, but log which controller failed and let the others start; replace the `WaitForChild`.
- **Library page:** Library/Roblox kit/Architecture/Code style (nothing runs at require time)

## client_ui_lobby#37 [Low] WeaponsScreenFinal:2934-2937; WeaponsScreenMin:1075; WeaponsScreenV2:955; WeaponsScreenV1:1592; WeaponShopScreenV1:1082
- **What:** The buy entry built by the screens carries `Price` and `Owned = false`. Checked: LC sends only `{ ItemId, SkinId }` in `RequestPurchaseItem` (LC:988), so the price is never sent. Final and the range call `Buy` twice per press to skip the confirm step.
- **Why:** Misleading fields that a later change could start to trust.
- **Fix:** Drop `Price` and `Owned` from the entry.
- **Library page:** Library/Roblox docs/Validating remotes on the server ("send requests, not results")

## client_ui_lobby#38 [Low] ShopPage:4980-5027, 5363, 5437; ShopPage.ShopLayout:770-789, 751-761; ShopPage.ShopInk
- **What:** (Parked shop.) `_render` creates 4 closures and several tables per frame and writes two properties per gift row unguarded. The page's wheel handler ignores `gameProcessedEvent`, so the page scrolls under a Roblox purchase prompt. Each layout holds global UserInputService connections until `Destroy` (which ShopPage:5981-6040 does call).
- **Why:** To fix before ShopPage goes live.
- **Fix:** Hoist the closures; respect `gameProcessedEvent`.
- **Library page:** Library/Roblox docs/Avoiding per-frame allocations

## client_ui_lobby#39 [Low] LC:910-916; LC:1027, 2354-2370, 1194; Showroom.Range:636-641
- **What:** Each click inside the 0.5 s loadout-select spacing schedules its own delayed request. An edit counts as saved only when the server's loadout equals the local one exactly, and raw reason codes such as "(NotOwned)" are shown. The range BUY shows "BUYING..." even when the request was dropped for spacing.
- **Why:** False or confusing messages; duplicate requests can hit the server limit.
- **Fix:** One pending timer; clear the overlay on an Ok result; map reasons to sentences.
- **Library page:** Library/Roblox docs/Rate limiting remotes

## client_ui_lobby#40 [Low] LC.LobbyView:617-644, 298, 387; LC:731-741
- **What:** LobbyView keeps three UserInputService connections for the session; `SetAvatarVisible` measures the whole map's bounding box on each menu open; the deploy wipe flag is cleared only in its `Done` handler.
- **Why:** Small costs; a missed `Done` makes every later spawn wait 6 s.
- **Fix:** Connect in `Start`; cache the box; clear the flag on the enter timeout.
- **Library page:** -

## client_ui_lobby#41 [Low] PartyToast:92, 350; PartyController:331, 342
- **What:** Display names go into RichText labels without escaping.
- **Why:** Hardening only: Roblox names do not normally hold `<` or `&`. No player-typed text is shown to other players anywhere in this part.
- **Fix:** Escape `&`, `<`, `>`.
- **Library page:** Library/Roblox docs/Text filtering

## client_ui_lobby#42 [Low] PartyToast:99-229, 206-208; LC.LobbyWalk.WalkTouch:77-106
- **What:** The invite toast and the touch stick are ScreenGuis built in code with `IgnoreGuiInset = true`, no `ScreenInsets`, and fixed pixel sizes. A comment promises 44 pt touch areas that the code does not add.
- **Why:** Small ACCEPT / DECLINE targets on phones for a timed choice; JUMP can sit under a notch.
- **Fix:** Move both to templates; set `ScreenInsets`.
- **Library page:** Library/UI and UX/Safe Areas and Insets, Library/Tools/Nighty Design for Roblox UI

## client_ui_lobby#43 [Low] LS:157-164; Screens.WeaponsScreen:84-104, 21; Screens.WeaponShopScreen:34-39; GamemodesController:191-204, 702-705
- **What:** Variants are picked by string attributes with a silent fall-through; a half-built Final binder is not cleaned up before the fallback binds; V1 is always required; `lazy` remembers a failed lookup for the whole session.
- **Why:** A template typo changes a whole screen with no warning; one early failure turns queueing off until rejoin.
- **Fix:** Warn on unknown values; clean up before falling back; cache only successes.
- **Library page:** -

## client_ui_lobby#44 [Low] LS.HudCorner:1800, 2224; LS.HudPolished:1694, 1723, 188, 1014; PartyController:171-196
- **What:** Without a `ServerRegion` attribute the label beside the ping shows the player's own country. A queued spawn cannot be cancelled (Deploy mode only). `TextService:GetTextSize`, `Enum.Font` and the deprecated `GetFriendsOnline` fallback are used.
- **Why:** Wrong region shown; older API.
- **Fix:** Hide the region; `GetTextBoundsAsync`, `FontFace`, `GetFriendsOnlineAsync` only.
- **Library page:** Library/Engine reference/Deprecated APIs

## client_ui_lobby#45 [Low] LS.Hud:789-793, 1013; LS.HudNew:993-997, 1126; LS.HudCorner:512; LS.HudPolished:2959-2997; WeaponsScreenV1:216-248, 432, 1002, 1954
- **What:** (Parked designs.) Delayed shine starters are not cancelled by `Destroy`; `opening()` allocates about 60 tables per frame; `Destroy` does not restore positions or `UiScaleSelf`; V1 calls `MarkSeen` on every hover and never restores its row prototypes. Both V1 binders show a blank screen with no error when pointed at today's templates.
- **Why:** Only matters on a rebind of the same gui or a template rollback. A rollback needs the old template too.
- **Fix:** Fix before any rollback, or remove the variants.
- **Library page:** Library/Roblox docs/Cleaning up connections

## client_ui_lobby#46 [Low] LC.LoadoutModel:698; LC.WeaponsMinModel:54-55, 519-539; LC.WeaponsFinalModel; GamemodesModel:321-400; ShopMotion:138 / 161; LC.StoreButtons:445-449
- **What:** Hard-coded copies of config values: ability lock "10 s" beside `SpecialConfig.Lock.Seconds`, passive limit "2", ability key "X", level rule (5 kills, max 50), map names, team sizes, Ranked level 100, `PromptTimeout = 60`. `StoreButtons.Band` starts a `RepeatCount = -1` tween that `Destroy` cannot stop.
- **Why:** Texts drift from the real rules.
- **Fix:** Read from the shared config; keep and cancel the tween.
- **Library page:** Library/UI and UX/UI Motion Language and Timing
