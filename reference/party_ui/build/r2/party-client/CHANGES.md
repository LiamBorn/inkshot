# party-client — PartyUI round 2 (2026-11-08)

Built to `../CONTRACT.md`: D7, D17, D18 (the rows), D19 (the client side), D26 and the two refusal lines.
Studio only (WIP place, Edit mode), nothing published. Before copies: `ServerStorage.PartyUI_Rollback_R2`.
`code/` holds byte-exact copies of every script below that changed (verified by checksum against Studio).
No visual check was possible (the Mac is locked): see "On screen" at the end.

## Scripts (bytes / checksum `(h*31 + byte) mod 2^32`)

| Script | Before | After |
|---|---|---|
| `Controllers.PartyController` | 27033 / 3484085516 | 28733 / 371200662 |
| `.PartyController.PartyModel` | 10073 / 779972391 | 10646 / 4134162449 |
| `.PartyController.PartyToast` | 17233 / 283893391 | 20782 / 2076836588 |
| `.PartyController.PartyRow` | 6787 / 1197052624 | unchanged |
| `Controllers.LobbyController.Screens.LobbyScreen.HudPolished` | 106983 / 3639626076 | 114245 / 2086540522 |
| `Controllers.MatchmakingController` | 36791 / 317816338 | 42392 / 478856090 |
| `.MatchmakingController.Banner` | 35711 / 3616477660 | unchanged |
| `.MatchmakingController.MatchmakingModel` | 28201 / 3486586282 | 28839 / 960258555 |
| `Controllers.UIController.Menus.Model.FinalLayout` | 18842 / 1830331051 | 19117 / 1814363088 |
| `.Menus.Model.SettingsLayout` | 16439 / 492698064 | 16744 / 2885327411 |
| `Tests.Social["PartyModel.spec"]` | 7003 / 2892369424 | 8230 / 603593932 |
| `Tests.Social["PartyClientR2.spec"]` | NEW | 18561 / 2024735223 |
| `Tests.Menus["SettingsBinding.spec"]` | 11785 / 2550426887 | 12413 / 3763250600 |
| `Tests.Menus["SettingsFinal.spec"]` | 21864 / 4038638462 | 22779 / 3082112363 |

All compile (`loadstring`), checked again after the last edit. No other script was touched.

## What changed

**D19.** `PartyController:GameInvite` fires `{ Action = "GameInvite", TargetUserId }` after `CanSendGameInviteAsync` says yes and
before Roblox's prompt, so a refused prompt leaves no record on the server and a friend can never arrive before the record exists.

**Refusal lines.** `PartyModel.Refusals.TargetPrivate` / `TargetFriendsOnly` (the contract's words); `PartyController`'s existing
`Rejected` path puts them on the news line and the card back to idle.

**D18.** `FinalLayout` GENERAL gains PARTY INVITES (the contract's row) at the end of the page; it is a Picker (Stepper on touch)
because the field is an enum. `SettingsLayout` lists the field once, in the classic Accessibility group, so its coverage spec is green.

**D7.** `HudPolished` (no new locals in `new()`): `leaderStarts()` asks `PartyController:LeaderStartsMatch()` lazily (no controller,
`Enabled = false`, no party or you lead = false); the PLAY handler, on the matchmaking path only, gives a member PLAY's own pop
(`S.SpawnPressAt`) and `showLeaderBubble` instead of `actions.Open("Gamemodes")`. The bubble is built from `SoonBubble`'s own
numbers (read live), and `stepLeaderBubble` moves it from the binder's step; M18's timeline is the pure `leaderBubblePose`.
`LeaderStartsMatch` is `enabled() and not onMatchServer() and PartyModel.leaderStarts(state)`.

**D17.** `PartyToast.padLinks` (pure) is the graph: gear ▼ ACCEPT ▶ DECLINE, either button's ▲ = the gear, DECLINE's ◀ = ACCEPT, ▼
from a button = the gear's old ▼ (PLAY). `stepPad` (run from `Step`) applies it while a live card shows and `env.Gear` gives the
gear (`padGear`: `LobbyScreen.Screen.TopBar.SettingsBtn`, only while the lobby's main screen is in front with nothing over it);
ACCEPT / DECLINE are `Selectable` only then and wear UiFx's focus ring. A lobby re-link under the card (HudPolished's `relink`) is
taken back each frame and that newest ▼ is what's restored. When the card goes, is answered, or the lobby isn't in front any more:
every link is put back and focus on the card returns to the gear. Y still accepts; B is not bound to anything here.

**D26.** `MatchmakingModel.partyLine(state, size)` gives `PARTY · N PLAYERS` for a party of 2+ in Searching / AddingBots / Found /
Teleporting, else nil. `MatchmakingController` draws it as a runtime `PartyLine` label inside the bound template's `Pose` (Matching Bar
or the old banner: `Banner` / `MatchingBar` are unchanged), so it rides the bar's land, punch, dock and dry. It fades 0.15 s, 0.36 s
after the land; size from `env.Party` (default: `PartyController` state, Enabled-gated, no party = 1). Switch: `MatchmakingController`
attribute `PartyLine` (false = no line; default on).

## Choices the contract left open

- **Bubble timing:** "hold 1.9 s" reads as after the grow, so the out starts at 2.08 s and the bubble is gone at 2.23 s. The plan's
  video started the out at press + 1.9 s; the difference is 0.18 s (`HudPolished.LeaderBubble.Hold` to change).
- **Bubble text size on phones:** floored at 14 pt (PLAN §6: `LeaderBubble.MinText`); SoonBubble's px rule alone would give 9 pt.
- **Bubble ink:** the pop only, no PLAY ring / drops (M18 / the video: a press that does nothing shouldn't splat). PLAY's own
  Confirm click still plays (`UiFx.Button` on PLAY); say if a member's press should stay silent.
- **Party line place:** centred under the status panel, just below the pill (`PartyLineBox`: x 0.584, y 1.035), read off the plan's
  video; a guess until seen on screen. Text box floored at 14 pt on phones.
- **Classic group for D18:** Accessibility (no new group: `SettingsBinding.spec` pins the five group ids, and the classic screens are
  the rollback designs).
- **D19 record timing:** see above (after the can-send check, not before it).

## Specs (filtered, Edit mode, `.studio_lock` held)

- `Social/PartyModel`: 13 passed, 0 failed (11 + 2 new: D18 refusal lines, D7 leader rule).
- `Social/PartyClientR2` (new): 16 passed, 0 failed — D17 links on a real `PartyToast` (+ a fake lobby: linked, restored after a press and
  after Clear, the lobby's newest ▼ kept, nothing while the lobby isn't in front, focus returns to the gear), D7 timeline + real presses on
  a real binder (member: bubble, no Gamemodes, restarts as one, dries away; leader: Gamemodes; Deploy rollback: none), D26 words + the
  line on a real Matching Bar (waits for the land, shows, leaves on a cancel, stays through Found, removed with the bar, solo = none,
  switch off = none). Probed by hand too: a member press on a real binder → Open 0, bubble, gone after 2.3 s.
- `Menus/Settings`: 111 passed. `Menus/ColorblindInks`: 6. `Menus/FinalRows`: 41. `SettingsSystems/NewFields`: 7.
- `Lobby/Matchmaking`: 32. `Lobby/MatchingBar`: 30. `Lobby/LobbyHudPolished`: 31.
- Not run: the full suite and every other filter (the lead's); `Social/PartyCore` etc. are party-server's.

## On screen (the lead's look, Studio in front)

- **D7:** `PartyController.DevBridge` `FakeParty { Leader = -1, Members = { { UserId = -1, DisplayName = "A" }, { UserId = <you>, DisplayName = "You" } } }`,
  press PLAY: the pop, the bubble over PLAY, Gamemodes stays shut. Check the bubble's height over PLAY and on a phone.
- **D17:** `FakeInvite`, then a pad: gear ▼ ACCEPT ▶ DECLINE, ▲ back, the focus ring, A on DECLINE answers, B does nothing, focus back on
  the gear when the card goes. (No pad automation exists: an actual controller or the binder path.)
- **D26:** with the FakeParty above, `MatchmakingController.DevBridge` `Status { State = "Searching", QueueId = "QuickTeamDeathmatch", SearchStartedAt = <now> }`:
  the line's place under the bar (PC, phone, docked over a menu).
- **D18:** Settings › GENERAL: the PARTY INVITES picker row (EVERYONE fits?).
- **Two accounts (published):** D19 arrival, D18 Friends / Nobody refusal lines, a real member's PLAY.
