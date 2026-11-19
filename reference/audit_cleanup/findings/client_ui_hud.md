# Audit findings: Client UI HUD (64)

Source: the InkShot code audit (12 Nov 2026), findings.json. Each id is AREA#n. Line numbers are from the audit's read of the place on 12 Nov; re-check the live source before editing.

## client_ui_hud#1 [High] `MatchHud:653`, `:2896-3187`; `…GameplayHUDNew:1233`, `:350-379`; `…Trythis:903-933`; `…Cards:1023`, `:1193`; `…Final.Roster:1444`, `:1615`; `…Final.XPFeed:1097`; `…Final.Announce:2655`; `…EnemyBars:421-431`; `…CombatTextScreen:1373-1487`; `…CrosshairRig:770-787`
- **What:** Per-frame UI work with no "did it change" check, all over the HUD. The one `RenderStepped` loop runs for the whole session and builds about 25 closures and 4 to 5 tables a frame even in the lobby. In a match the binders add config lookups with `pcall(require)` every frame, about 22 key-text lookups, `GetChildren` and name lookups per label, RichText rebuilt with about 20 `gsub` calls per reward line, a scan of all players twice a frame for streaks, a raycast per on-screen combatant, and gradient rebuilds while the ink gauge moves.
- **Why:** A few hundred small allocations and child lookups per frame during combat is steady garbage-collector load on phones, in the part of the game where frame time matters most. Not measured: the size is counted from the code.
- **Fix:** Measure first with the MicroProfiler on a phone (the loop is already labelled `UIController.MatchHud` by `PerfProbe`). Then, biggest first: return early from the loop's hidden-screen blocks; read configs and key texts once and refresh on a change event; cache label lists at bind; skip text rebuilds when the value is unchanged; scan streaks only when `store.RosterVersion` changes; raycast only for bars that will show.
- **Library page:** Avoiding per-frame allocations; skill nighty-roblox-performance ("update UI on change, never every frame")

## client_ui_hud#2 [Medium] `MatchHud:2781-2794`, also `:449-468`, `:1230-1251`
- **What:** Each screen's errors are counted in `self._errors` and after five in total the screen is never stepped again. The count is never reset (search for `self._errors =` finds nothing).
- **Why:** Five errors spread over a whole session switch a HUD part off until rejoin. Example: the Gameplay step throws once in each of five matches; from then on the timer, health and ink freeze with no new warning.
- **Fix:** Count consecutive errors (reset to 0 after a good call), or clear the table when a new match starts (`noteMatch`, `MatchHud:2174`).
- **Library page:** skill nighty-roblox-code-review (correctness and lifecycle)

## client_ui_hud#3 [Medium] `MatchHud:3116-3122` with `…EnemyBars:656-670`; `MatchHud:3149-3154` with `…CombatTextScreen:2397-2419`; `MatchHud:3068-3074`
- **What:** While the HUD is hidden, `bars:Hide()` rewrites `Adornee = nil` on every pooled bar every frame, `combatText:Step` runs in full, and `arcs:Clear()` is called every frame.
- **Why:** Lobby, death screen and results still pay per-frame property writes for things that are already off.
- **Fix:** Call `Hide` / `Clear` only on the frame the HUD turns off; give `CombatTextScreen.Step` an early return when nothing is active.
- **Library page:** Avoiding per-frame allocations

## client_ui_hud#4 [Medium] `MatchHud:891-911`, `:3031-3061`; `…GameplayScreen:1121-1137`, `:1174-1260`
- **What:** Old and new HUD binders both drive the same ScreenGui every frame. The old one still writes the hidden classic reticle and the hidden vertical ink tank each frame, and writes a mode label that the new one then hides.
- **Why:** Double work per frame, and two binders can fight over one instance after a template change.
- **Fix:** Give `GameplayScreen` a flag for the new layout so it skips the parts `GameplayHUDNew` owns and skips instance writes on hidden parts (keep the maths the crosshair rig needs).
- **Library page:** Avoiding per-frame allocations

## client_ui_hud#5 [Medium] `MatchHud.RoundEnd:826-833`
- **What:** After any hide during the match-end show, the Results phase returns `NONE` for good: "the show does not resume", and there is no fall-back to the results board. Confirmed by reading the lines.
- **Why:** A vote opened mid-show and then closed, or one frame where Results is not wanted, leaves the player with no board, no XP panel and no LOBBY button for the rest of the Results phase.
- **Fix:** When the show is over on a re-show, set `current.Show = nil` and fall through to the existing "settled board" branch (`:834-842`).
- **Library page:** skill nighty-roblox-code-review (lifecycle)

## client_ui_hud#6 [Medium] `MatchHud.RoundEnd:800-820`, `:267-271`
- **What:** A new sequence replaces the old one without `_interrupt()`. `MatchEndShow:Leave()` is reached only through `_interrupt`.
- **Why:** If RoundEnd is not stepped between two rounds, the old show is never left: live characters stay hidden on this client, puppets and the depth of field stay. Not reachable in the normal flow, but there is no guard.
- **Fix:** Call `self:_interrupt()` before creating a sequence with a different key.
- **Library page:** Cleaning up connections

## client_ui_hud#7 [Medium] `MatchHud.MatchEndShow:1863-1866`, `:1714-1718`
- **What:** When the line-up or Top 3 stage cannot be solved, `Enter` returns early without undoing the MVP part: camera still "Scripted" on the MVP pose, live characters still hidden.
- **Why:** In a round with no Judge part (free-for-all) and a map where the stage search fails, the line-up plates show over a frozen camera and an empty world until the show ends.
- **Fix:** In both early returns do what `enterJudge` does: un-hide live characters and switch the camera to "Overview".
- **Library page:** skill nighty-roblox-code-review (lifecycle)

## client_ui_hud#8 [Medium] `MatchHud.MatchEndShow:760-770`
- **What:** `giveBackCamera` returns before restoring anything when another camera mode is active; the show had changed `FieldOfView`. Not checked: whether CameraController's modes write FOV every frame.
- **Why:** If the next round starts while the show is up, the player may play at the show's narrow FOV.
- **Fix:** Restore `FieldOfView` even when the mode changed.
- **Library page:** skill nighty-roblox-code-review

## client_ui_hud#9 [Medium] `…ResultsScreen:734-736`, `:642`
- **What:** A reward counts as "this round's" only if it is a different table than the one in the store when the results arrived. Not checked: the server's send order.
- **Why:** If `RewardGranted` reaches the client before `MatchResults`, the panel shows "+0 XP" for a round that paid out.
- **Fix:** Compare `Reward.MatchId` with `Results.MatchId`.
- **Library page:** Lessons/Never trust the client (labels bind to server values)

## client_ui_hud#10 [Medium] `MatchHud:3453-3517`; `…SplattedScreenV2:3334-3358`; `…ResultsScreen:938-943`; `…JudgingMeterScreen:945-949`; `…StageMapScreen` (no `Destroy`); `Menus.Screens.SettingsFinal:3181-3200`; `…GameplayScreen:2258-2287`
- **What:** `Destroy` paths are incomplete. MatchHud's `Destroy` skips CombatText, StageMap and the MatchEndShow and leaves the bind thread running; several binders leave their runtime parts, `UiFx.Button` handles or the `SettingsBound` attribute on the ScreenGui, which UiScreens keeps.
- **Why:** Latent today: `MatchHud.new` has one live caller (`UIController:138`) and nothing calls `Destroy` in the live flow. A rebuild on the same ScreenGuis (preview, future restart) would duplicate rows and panels, or make the judging screen draw nothing, or throw "already bound" and fall back to the classic settings.
- **Fix:** Mark every runtime instance and remove it in `Destroy`; destroy the button handles; clear `SettingsBound`; add the three missing modules to `MatchHud:Destroy`.
- **Library page:** Cleaning up connections; House rules, Code 8

## client_ui_hud#11 [Medium] `…SplattedScreenV2:3172-3200`, `:1647-1665`
- **What:** The death screen's border wave rewrites `Size` and `Position` on 252 strips and about 9 properties on 18 drips every frame for the whole death, also while the screen is hidden under the map or a menu.
- **Why:** About 650 property writes a frame on phones while the kill cam renders. Not measured.
- **Fix:** Measure on a phone; then update the wave at 30 Hz, raise the skip threshold to what is visible, or cut the strip count. `BorderWave = false` on the ScreenGui already turns it off.
- **Library page:** Avoiding per-frame allocations

## client_ui_hud#12 [Medium] `…SplattedScreenV2:673-675` (template `FullMotion = true`); `…MapVotingScreenV2:28`; `Menus.Screens.SettingsFinal:1013-1016`; all of `…GameplayHUDNew` and children except Announce
- **What:** Reduced motion is honoured unevenly. The death screen overrides it on purpose, the vote screen and the new HUD ignore it, the settings ink is created with `Reduced = false`; other screens (combat text, results, callouts, judge) do honour it.
- **Why:** A player who turned on Reduce Motion in Roblox still gets the full-screen ink hit, the wave, the vote roulette and constant HUD twinkles.
- **Fix:** One shared flag (`UiFx.IsReducedMotion()`) read by every binder; on the death screen keep the card entrance and drop the full-screen parts.
- **Library page:** skill nighty-roblox-ui-code (Accessibility: "swap movement for fades; do not just shorten")

## client_ui_hud#13 [Medium] `MatchHud:2262`, `:2274`; `…Final.Coins:854-865`, `:919-929`; `MatchHud.Models.KillFeats:70`
- **What:** The coins shown per kill are a client estimate (`KillRewards.forSplat` with the client's own streak count), and the pill adds coins still in flight on top of a profile that already contains them. "First Splat" and streaks are also tracked on the client.
- **Why:** Display only (nothing is sent), but a late joiner sees wrong feats, and the pill can show more coins than the player has until the next round.
- **Fix:** Have the server put the coin lines (and the first-splat flag) in the elimination event; when a payout is seen, zero every coin still flying.
- **Library page:** Lessons/Never trust the client; skill nighty-roblox-ui-code ("labels show server-owned values, never local guesses")

## client_ui_hud#14 [Medium] `MatchHud.Store:396-403` (only `Clear` call: `MatchHud:672`); `…EnemyBars:443-450`
- **What:** Combatant entries are only marked `Present = false`, never deleted between live matches; EnemyBars' `_hp`, `_hurtAt`, `_before` are never cleared. Not checked: whether the server reuses combatant ids.
- **Why:** If ids are new each match, the tables grow all session; if ids are reused, a stale `_hp` shows a fake "hurt" bar on a new player.
- **Fix:** In `Store.OnMatchState`, when the `MatchId` changes, delete entries with `Present == false`; EnemyBars drops ids no longer in the store.
- **Library page:** Cleaning up connections ("any table keyed by player needs cleanup")

## client_ui_hud#15 [Medium] `MatchHud.Bindings:321-336`
- **What:** Folders are marked "watched" by name, not by instance. Not checked: whether the server ever re-creates the Combatants, Teams or PaintOwners folders.
- **Why:** A re-created folder would be ignored: the HUD roster freezes.
- **Fix:** Key `watched` by instance and clear it on `ChildRemoved`.
- **Library page:** skill nighty-roblox-code-review (lifecycle)

## client_ui_hud#16 [Medium] `UIController:136-224`
- **What:** `_build` calls `MatchHud.new` first and `menus:Mount` last, with no guard, inside a deferred thread.
- **Why:** If the HUD build ever throws (a renamed designer part), the Settings panel is never mounted either, and the only sign is one console line.
- **Fix:** Mount the menus first, or wrap the HUD build in `xpcall` with a `warn`.
- **Library page:** skill nighty-roblox-code-review

## client_ui_hud#17 [Medium] `Menus:1847`, `:1685-1747`; `Menus:91-99`
- **What:** The old menu system is created on every client. Its own `RenderStepped` loop runs for the whole session and builds a `Tick` table each frame that settings-only mode throws away; eight screens and six models (about 5,000 lines) are required but can never open.
- **Why:** Load time, memory and a second session-long frame loop for code the live game does not use.
- **Fix:** In `step`, return early when settings-only and the panel is closed; require the eight screens lazily; see "Unused or old" for removal.
- **Library page:** House rules, Code 6 ("one RenderStepped dispatcher on the client"); Avoiding per-frame allocations

## client_ui_hud#18 [Medium] `…GameplayHUDNew:771-775`
- **What:** The Z-key handler plays the refusal shake and error sound whenever `_visible` is true, and `_visible` can never become false (MatchHud only stops calling `Step`). Z is also hard-coded.
- **Why:** Pressing Z in the lobby, on the results or on the death screen very likely plays the error sound with nothing on screen; a rebound Ability 2 is ignored. Not playtested.
- **Fix:** Check the ScreenGui's `Enabled` (or a "stepped this frame" stamp); use the input controller's action signal instead of the raw key.
- **Library page:** AI Pitfalls - UI and Input (input)

## client_ui_hud#19 [Medium] `…GameplayHUDNew:314`
- **What:** Authored transparencies are kept in a weak table keyed by Instance. The same file records this exact failure for another table at `:1065-1067`.
- **Why:** After a garbage collection a glow bar or outline authored half see-through can be drawn fully opaque for the rest of the match.
- **Fix:** Use a strong table cleared in `Destroy`, or store the base value as an attribute.
- **Library page:** Lessons/Weak tables lose Instance keys

## client_ui_hud#20 [Medium] `…HudCallouts:1051-1070`
- **What:** A queued "QUEST COMPLETE!" call-out starts its clock while the HUD is hidden (map open, splatted) and runs out unseen.
- **Why:** The player never sees the quest call-out they earned.
- **Fix:** Add `and self._visible` to the start condition.
- **Library page:** skill nighty-roblox-code-review

## client_ui_hud#21 [Medium] `…HudCallouts:872-879`
- **What:** The countdown shows "0" and bursts whenever the round stops being live or enters overtime, even with seconds left.
- **Why:** An early match end at 7 s shows a "0" burst.
- **Fix:** Burst only when the last shown value was 1 or the remaining time is 0 or less.
- **Library page:** skill nighty-roblox-code-review

## client_ui_hud#22 [Medium] `…LeaderboardScreen:394-405`, `:556-564`
- **What:** The hidden leaderboard is stepped every frame and builds a key string each time; in Capture the Flag the key includes `store.Version`, so any store change rebuilds the hidden board.
- **Why:** In CTF the closed board may be rebuilt many times a second.
- **Fix:** Compare the values directly; in CTF rebuild only when `CombatantScores` changed or the board is shown.
- **Library page:** Avoiding per-frame allocations

## client_ui_hud#23 [Medium] `Menus.Screens.SettingsFinal:2774-2776`, `:1098`, `:1176-1178`
- **What:** A switch between mouse and gamepad destroys and rebuilds every row of all four settings pages while the screen is open.
- **Why:** A PC player with a controller plugged in gets a hitch and loses focus each time they touch the other device.
- **Fix:** Rebuild only when the row set differs (touch or not); refresh glyphs in place otherwise.
- **Library page:** skill nighty-roblox-ui-code ("do not rebuild on every change")

## client_ui_hud#24 [Medium] `Menus.Screens.SettingsFinal:2437-2453`
- **What:** SAVE only shows "SETTINGS SAVED"; it does not ask `SettingsController` to send the pending save (which goes out up to 1 s after the last change).
- **Why:** A player who changes a slider, taps SAVE and leaves inside that second was told "saved" before the request went out. Not checked: whether SettingsController flushes on leave.
- **Fix:** Have SAVE flush the pending save, then show the toast.
- **Library page:** skill nighty-roblox-ui-code (labels show real state)

## client_ui_hud#25 [Medium] `Menus.Screens.SettingsFinal:1519`, `:3148`, `:2313-2317`
- **What:** On a gamepad, key rows are left out of the selection chain and the list scrolls only when a selected row is off screen. Likely, not confirmed (depends on which rows a gamepad gets).
- **Why:** A gamepad player may not be able to bring the lower CONTROLS rows into view.
- **Fix:** Scroll the list with the right stick while the page has hidden rows.
- **Library page:** Library/UI and UX/Gamepad and Console UX

## client_ui_hud#26 [Medium] `Menus.Screens.SettingsFinal:1112-1142`
- **What:** Phone footer buttons LOBBY, RESET and SAVE come out about 109 x 34 points with a 6 point gap.
- **Why:** Under the 44 point minimum tap size; both risky buttons ask before acting, so a miss costs a tap.
- **Fix:** Raise the phone button height to 44 points and the gap to 8 or more.
- **Library page:** skill nighty-roblox-ui-code (tap targets at least 44 px, gaps at least 8)

## client_ui_hud#27 [Medium] `…SplattedScreen` template (`ScreenInsets = None`, `IgnoreGuiInset = true`) with SPAWN and LOBBY buttons
- **What:** The death screen is a fullscreen (`None`) ScreenGui that also holds its two buttons. Not checked: the card's position against the phone home bar.
- **Why:** Buttons in a `None` gui can end up under a notch or the home indicator.
- **Fix:** Keep the ink border in the `None` gui and move the card to a `CoreUISafeInsets` gui; or check the card on a notched phone profile.
- **Library page:** Safe Areas and Insets ("interactive buttons in a None gui" is listed as a mistake)

## client_ui_hud#28 [Medium] All HUD templates (`ScreenInsets = DeviceSafeInsets`, `IgnoreGuiInset = true`); no use of `GuiService.TopbarInset` anywhere in the part
- **What:** The HUD ignores the Roblox top bar on purpose and never reads its size. `…ServerStatus` sits 5.5 % from the top at the right; the clock and Points are at the top centre. Not checked on a device.
- **Why:** `DeviceSafeInsets` does not keep clear of the top bar; on a short phone the top row may collide with Roblox's controls.
- **Fix:** Check the top row on a phone profile with the top bar; if it collides, start the top row below `TopbarInset.Max.Y`.
- **Library page:** Safe Areas and Insets (section 8: top-down HUD slots start below `TopbarInset` on phones)

## client_ui_hud#29 [Medium] 25 uses of `Enum.Font` (mostly `TextService:GetTextSize(..., Enum.Font.FredokaOne, ...)`), for example `…CombatTextScreen:400`, `…Final.Announce:485`, `…Top3Screen:237`, `Menus.Model.FinalRows:1427`, `Theme:42`; `RunService.RenderStepped` at `MatchHud:653`, `Menus:1847`
- **What:** Legacy font enum and the old text-measuring call; `RenderStepped` is superseded by `PreRender`. All work today.
- **Why:** The measured font can drift from the label's real `FontFace` if a template font changes.
- **Fix:** Measure with the label's own `FontFace` (or read `TextBounds`); move the two loops to `PreRender` when touched.
- **Library page:** Deprecated APIs; Avoiding per-frame allocations ("`PreRender` replaces the older `RenderStepped`")

## client_ui_hud#30 [Medium] `Menus.Model.FinalRows:1022`, `:2371`
- **What:** Every volume-slider release and every held nudge does a recursive `FindFirstChild(name, true)` over all of PlayerScripts to find `AudioController`; the crosshair row does the same for `CrosshairPreview`.
- **Why:** A whole-tree search by name on each nudge (every 0.25 s while held); and both modules silently fall back if renamed.
- **Fix:** Cache the found module, or pass `Audio` and `CrosshairPreview` in the row context from SettingsFinal.
- **Library page:** Avoiding per-frame allocations ("cache services and instances")

## client_ui_hud#31 [Low] `MatchHud:820-857`, `:1089`, `:3001`
- **What:** Screens are waited for one after another (40 s each) and `_ready` is set only after the last. `UiScreens:WaitFor` returns at once when UiScreens is ready, so this only delays the HUD while UiScreens is still binding.
- **Why:** A slow boot delays every show and hide.
- **Fix:** Set `_ready` after a first non-waiting pass; the late-bind path already exists.
- **Library page:** skill nighty-roblox-code-review

## client_ui_hud#32 [Low] `…SplattedScreen:37-42`, `…MapVotingScreen:39-49`, `…Top5PlayersScreen:22-24`
- **What:** All three dispatchers fall back to the old V1 binder without a warning when a template attribute is missing.
- **Why:** A template edit that drops `Layout`, `Version` or a part gives a half-empty screen and no console message.
- **Fix:** `warn` once when the fallback is taken.
- **Library page:** skill nighty-roblox-code-review

## client_ui_hud#33 [Low] `…MapVotingScreenV2:1353-1380`
- **What:** No client cool-down between vote changes; each press on another card fires `RequestMapVote`. The server rate-limits.
- **Why:** Wasted remotes and an error sound per refused press.
- **Fix:** A short client cool-down matching the server's.
- **Library page:** Lessons/Never trust the client (server limit exists)

## client_ui_hud#34 [Low] `…MapVotingScreenV2:1438-1445`
- **What:** Escape is bound to close the vote. On the live PC client Escape opens the Roblox menu, so the binding probably never fires. Unsure.
- **Why:** "Esc closes the vote" likely does nothing.
- **Fix:** Offer a visible close button; do not promise Esc.
- **Library page:** Gamepad and Console UX

## client_ui_hud#35 [Low] `…MapVotingScreenV2:1707-1714`
- **What:** When the vote disappears while the screen is still stepped, `Step` returns before the blur and the back binding are updated.
- **Why:** The world can stay blurred behind an empty panel until the screen hides.
- **Fix:** Clear the blur and the binding in that branch.
- **Library page:** Cleaning up connections

## client_ui_hud#36 [Low] `MatchHud.Models.LobbyLeave:52-59` with `Menus.Model.QuitModel`
- **What:** Two separate client copies of the server's rate budget for `RequestLeaveMatch` (the L key and the Settings LOBBY button).
- **Why:** After two quick presses on one, a press on the other is sent, dropped by the server and reads "Leaving..." until the timeout.
- **Fix:** One shared budget for the remote.
- **Library page:** skill nighty-roblox-networking

## client_ui_hud#37 [Low] `Menus:518-533`
- **What:** `onLobby` (the `CustomLobbyUpdated` listener) has no settings-only guard, unlike the queue and match-found handlers.
- **Why:** A stray "Room X is ready" toast from the old menu could show over the live lobby. Unlikely: the only client code that starts a room is unreachable.
- **Fix:** Add the same early return.
- **Library page:** skill nighty-roblox-code-review

## client_ui_hud#38 [Low] `Menus.Kit:398`, `:730`
- **What:** `activators` is a weak-key table whose values hold their own key, so entries are never collected; `Button.Destroy` does not remove them.
- **Why:** Every destroyed Kit button stays in memory. Small today (few buttons are rebuilt).
- **Fix:** Remove the entry in `Button.Destroy`.
- **Library page:** Lessons/Weak tables lose Instance keys

## client_ui_hud#39 [Low] `UI.Fade:14`, `:55-68`
- **What:** A strong-keyed module table of base transparencies shared by many screens; `Fade.apply` calls `GetDescendants()` on every call.
- **Why:** A captured instance destroyed before `forget` stays for the session; an array per fade group per frame during fades.
- **Fix:** Keep a per-root list and clear from it.
- **Library page:** Cleaning up connections

## client_ui_hud#40 [Low] `…EnemyBars:192-199`
- **What:** If the bars folder is destroyed from outside, the pool still holds dead BillboardGuis.
- **Why:** No enemy bar shows again until rebuild.
- **Fix:** Clear both pools when the folder is found gone.
- **Library page:** Cleaning up connections

## client_ui_hud#41 [Low] `…CombatTextScreen:1546-1559`
- **What:** The "Classic" number look does not subtract the GUI inset; the other looks do.
- **Why:** The documented rollback look draws numbers one top-bar height too low.
- **Fix:** Subtract the inset as `screenPoint` does.
- **Library page:** Safe Areas and Insets

## client_ui_hud#42 [Low] `…GameplayScreen:897-915`, `:2055-2070`
- **What:** The crosshair rig and HitInk are dropped for good after a single error, including one from the debug `Inspect` call.
- **Why:** One transient error removes the crosshair for the rest of the session on a template without the classic reticle.
- **Fix:** Count errors as `_stripCall` does; never drop on an `Inspect` failure.
- **Library page:** skill nighty-roblox-code-review

## client_ui_hud#43 [Low] `…HudCallouts:605-614`, `…Final.Announce:1427-1445`
- **What:** The two modules talk through attributes on the Screen frame, including a text inbox polled every frame; `Reset` does not clear the inbox and nothing caps it.
- **Why:** Lines can pile up while Announce is not stepped and all play later; the hand-over is invisible in the code.
- **Fix:** Give HudCallouts a reference to Announce (Final already has `KillLine`).
- **Library page:** Avoiding per-frame allocations ("events instead of polling")

## client_ui_hud#44 [Low] `…Final.Announce:1219`
- **What:** The switched-off ability banner's template parts are still required at bind.
- **Why:** Deleting the unused `LaneB` from the template makes Announce rebuild its whole stack in code and rename the designer's to `AnnounceUnbound`.
- **Fix:** Make lane B optional in `bindLanes`.
- **Library page:** House rules, Studio 2 (script the creator's frames)

## client_ui_hud#45 [Low] `Menus.Screens.SettingsFinal:1101-1108`
- **What:** The touch layout assumes landscape. Not checked: the place's `ScreenOrientation`.
- **Why:** In portrait the list would have almost no width.
- **Fix:** Lock landscape or add a portrait branch.
- **Library page:** Library/UI and UX/Responsive UI for Phone Tablet Console and PC

## client_ui_hud#46 [Low] `Menus.Screens.SettingsFinal:1104`
- **What:** The phone layout adds its own 44 point safe margin on each side on top of a ScreenGui already inset to the device safe area.
- **Why:** The settings panel loses width twice on notched phones.
- **Fix:** Use a small fixed margin.
- **Library page:** Safe Areas and Insets

## client_ui_hud#47 [Low] `Menus.Screens.SettingsFinal:3268-3434`, `Menus.Screens.SettingsInkShot:2170-2248`; `MatchHud` hooks (`SetSource`, `SetFrozen`, `ClickVote`, `Inspect`, 80-entry history)
- **What:** Dev bridges and test hooks ship in the live client: BindableFunctions `FinalBridge` / `InkShotBridge` are parented into the PlayerGui screen. They only drive local UI.
- **Why:** Clutter, not an exploit: the one path that reaches the server (`Press "Lobby"`) is validated there.
- **Fix:** Install the bridges only when `RunService:IsStudio()`.
- **Library page:** House rules; skill nighty-roblox-code-review

## client_ui_hud#48 [Low] `Menus.Screens.SettingsFinal:1441` with `Menus.Model.FinalRows:2988`
- **What:** Each settings row prototype is cloned twice per build; the first clone is thrown away.
- **Why:** About 50 wasted row trees per build.
- **Fix:** Pass the prototype itself.
- **Library page:** skill nighty-roblox-performance

## client_ui_hud#49 [Low] `Menus.Screens.SettingsFinal:1693-1696`, `Menus.Model.FinalRows:952-956`
- **What:** A row's `Step` error is swallowed with no `warn`.
- **Why:** A row can freeze mid-animation silently.
- **Fix:** Warn once per row.
- **Library page:** skill nighty-roblox-code-review

## client_ui_hud#50 [Low] `Menus.Screens.Settings:27-29`
- **What:** `SettingsInkShot` (2,257 lines) and `SettingsDesigner` are required eagerly although neither can run with the live template.
- **Why:** Loaded on every client for nothing.
- **Fix:** Require them lazily like SettingsFinal.
- **Library page:** skill nighty-roblox-performance

## client_ui_hud#51 [Low] `Menus.Screens.Settings:112`
- **What:** The facade sets `HandleBack = nil` and never forwards Back to the inner screen. SettingsFinal has no Back step of its own today.
- **Why:** A future sub-page or key-capture state would be skipped by Back.
- **Fix:** Forward `HandleBack` like `HandleAdjust` and `HandleTab`.
- **Library page:** Gamepad and Console UX

## client_ui_hud#52 [Low] `Menus.Screens.SettingsFinal:2693-2698`, `Menus.Kit:415-417`
- **What:** Buttons are hooked through `Activated` and `Kit.bindActivate`. Checked: `bindActivate` only registers the function for `Kit.activate` (keyboard Enter), so a gamepad A press does not fire twice. Not checked: whether keyboard Enter can reach both paths.
- **Why:** If Enter fires both, RESET and LOBBY would arm and confirm on one press.
- **Fix:** Confirm in a playtest; keep one path per control.
- **Library page:** skill nighty-roblox-ui-code

## client_ui_hud#53 [Low] `Menus.Overlays.Backdrop:119-124`, `Menus.Overlays.Transition:211-217`
- **What:** Tween `Completed` and delayed steps act without checking the playback state or a serial number.
- **Why:** Fast open-close makes the blur snap off or the text appear early. Old menu only.
- **Fix:** Check `PlaybackState.Completed`; guard with a counter.
- **Library page:** skill nighty-roblox-ui-code (interruption safety)

## client_ui_hud#54 [Low] `Menus.Screens.Home:249`, `Menus.Screens.HowToPlay:63`, `Menus.Screens.Credits:21-39`, `Menus:1148`; `Catalog:50`, `:71-72`
- **What:** Old product name "INKWAVE" and old weapon names in texts and fallback tables.
- **Why:** Players would see the old name if any old screen ran again.
- **Fix:** Rename or remove with the old screens.
- **Library page:** House rules, Code 4

## client_ui_hud#55 [Low] `Menus.Screens.Room:28-38`, `:377`; `Menus.Overlays.Status:163`; `Menus.Model.Onboarding:80`; `Menus.Model.FinalLayout:202-237`
- **What:** Hand-copied data and stale texts: map and mode lists copied from server data, raw `ModeId` shown in MATCH FOUND, an onboarding tip that teaches the old map key behaviour, fallback key lists that disagree.
- **Why:** Wrong or stale text if these paths show.
- **Fix:** Read from shared config; fix the tip.
- **Library page:** House rules, Code 4 ("config, not magic numbers")

## client_ui_hud#56 [Low] `MatchHud:1374`
- **What:** MatchHud writes a private field of GameplayScreen (`_device = nil`) to refresh key caps after a rebind.
- **Why:** A rename breaks it silently.
- **Fix:** Add a small public method.
- **Library page:** skill nighty-roblox-luau

## client_ui_hud#57 [Low] `…HudKeycaps:476-486`
- **What:** A key cap whose frame was missing at bind is skipped forever (until a device change).
- **Why:** A cap that binds late never sinks. Cosmetic.
- **Fix:** Retry the bind at a low rate.
- **Library page:** skill nighty-roblox-code-review

## client_ui_hud#58 [Low] `MatchHud.DeathCam:219-223`, `:261-273`
- **What:** When another mode takes the camera, the spectate target is not cleared.
- **Why:** A stale reference to another character's part stays in CameraController.
- **Fix:** Clear the target in that branch.
- **Library page:** Cleaning up connections

## client_ui_hud#59 [Low] `MatchHud.Store:509-514`, `:525-526`, `:584-585`
- **What:** `SetMatchAttribute` does not bump `Version` for `PhaseEndsAt` / `MatchEndsAt`; `RosterVersion` is bumped on every rotation message.
- **Why:** A version-keyed screen can miss an end-time change; roster views rebuild for nothing during the vote.
- **Fix:** Return the change flag; bump only on real changes.
- **Library page:** skill nighty-roblox-code-review

## client_ui_hud#60 [Low] `UIController:56`, `:62`, `:205`
- **What:** `MovementController` and `EquipController` are used but not in `Dependencies`; a field of EquipController is assigned from outside. Not checked: the controller loader.
- **Why:** If load order follows `Dependencies`, EquipController could overwrite `RespawnNow`.
- **Fix:** Add both to `Dependencies`; expose a setter.
- **Library page:** Library/Starter kit/House rules (framework shape)

## client_ui_hud#61 [Low] `…SplattedScreenV2:762-1138`
- **What:** About 375 lines are copied from `SplattedScreenV1`.
- **Why:** A fix made in one file is missed in the other (already happened once).
- **Fix:** Move the shared helpers into one module.
- **Library page:** skill nighty-roblox-code-review

## client_ui_hud#62 [Low] `…GameplayHUDNew:759`; `…Trythis:1191-1213`
- **What:** The Ink RPG is exempt from the key refusal although it has had a cooldown since 2026-11-03; the grenade hint's refusal is silent while the slot's is not.
- **Why:** Inconsistent feedback for the same refused press.
- **Fix:** Drop the exception; route the hint through the parent's `Refused`.
- **Library page:** skill nighty-roblox-ui-code

## client_ui_hud#63 [Low] `…StageMapScreen:716-719`, `:953-982`, `:709-770`
- **What:** The X well's hover flag is not reset on reopen; work for a key bar the live template no longer has runs every frame the map is open; about 16 unconditional property writes per frame.
- **Why:** Cosmetic hover glitch; churn while the map is held.
- **Fix:** Reset the flag; skip the bar work when there is no bar; stop writes after the entrance.
- **Library page:** Avoiding per-frame allocations

## client_ui_hud#64 [Low] `Menus.Screens.SettingsInkShot:1973-1984`, `:1385-1394` (rollback screen)
- **What:** Its Heartbeat runs every frame with no idle check and it hit-tests the whole PlayerGui on each mouse move.
- **Why:** Only if the template is rolled back to `Design = "InkShot"`.
- **Fix:** Fix only if the rollback is kept; otherwise remove the screen.
- **Library page:** Avoiding per-frame allocations
