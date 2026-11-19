# PartyUI build: what changed in the WIP place (2026-11-08)

**Status: BUILT in Studio (WIP, place 116196356143708), not published.** Publishing to Roblox is yours: nothing here is
live for players until you save / publish the place. **Round 2 (2026-11-08 morning, every recommended pick): §7.** Sections 1-6 are
the overnight build as it stood then.

The request (overnight, after the plan): *"I trust you to look over the entire plan and the publish the plan into studio"*.
The plan: `reference/party_ui/PLAN.md` (page https://claude.ai/artifact/N9EqPMjmr9Mj6y75JGANn4). Before building I sent
the plan and the first code to an independent review; its findings and what I did with each are in §4.

---

## 1. What a player gets

- **The + next to PLAY opens the party screen** (the menu splat wipe, then the screen builds in: party column, tabs,
  search, cards row by row). **P** opens / closes it in the lobby. **BACK**, **B** or **Backspace** closes it (B closes
  the member options or the search first).
- **Two lists, as in your frame.** FRIENDS (opens first): your friends in this lobby server get "Click to invite to your
  party"; friends online elsewhere get "Click to invite them to the game" (Roblox's own invite). ALL: everyone in this
  lobby server, the random players. Search filters both. Friends who are already in InkShot on another server show no
  tag (an invite would bounce them out of their match; cross-server invites are phase 2).
- **Inviting** turns the tag green INVITE SENT with a 60 s line that drains on the server's clock; then JOINED!,
  DECLINED or NO ANSWER for 1.4 s. If the server refuses (pressed twice too fast, party full, they left), the card goes
  back to its idle tag and a short line says why. **Any member can invite** (D4).
- **The invite notification under the leaderboard** (your ask 5), made of the leaderboard's own bars: a dark header with
  a countdown, the inviter's headshot and "<name> invited you!", green ACCEPT and red DECLINE. **J** accepts, **N**
  declines, pad **Y** accepts (no pad DECLINE yet: it runs out after 60 s), a tap works on touch. One at a time; the next waits its turn with the time it has left.
  It shows over the lobby and over the party screen. Under another menu, the settings panel or the bundle card it
  waits, and it waits while your party is searching (accepting would cancel the search).
- **News lines** in the same place: "<name> joined your party", "You joined <leader>'s party", "You're the party leader
  now", "<name> left the party".
- **Members:** MAKE LEADER and REMOVE slide out of a member's card (leader only, not while searching); LEAVE PARTY.
- **Queueing together (your ask 4):** the leader's PLAY → JOIN queues the whole party (the server already did this;
  it no longer waits for a ready check, D5). Everyone gets the same Matching Bar and one teleport. A member's JOIN gets
  the live "Only your party leader can start a search".
- **Scaling:** the screen is the imported Figma board (16:9, FitWithinMaxSize, centre anchors, 11 sizes checked at
  import). The scrim now covers the whole screen on phones (under the notch and home bar).

## 2. Switches (rollback without code)

| Where | Attribute / value | Default | What it does |
|---|---|---|---|
| `Controllers.PartyController` | `Enabled` | true | false = inert: the + says Soon! again, no notification, no P / J / N |
| same | `RowStyle` | **"Heads"** since round 2 (was "Two") | the row next to PLAY: "Two" = your 11-02 rule (your headshot + the +); "Heads" = every member's head + crown (the plan's D15) |
| same | `KeyHints` | false | true = J / N / Y caps on the notification's buttons |
| same | `ToastOverMenus` | **true** since round 2 (was false) | true = the notification shows over any lobby menu (the plan's first D11); never during a search |
| `PartyModel.ShowInMatch` | module field | false | true = a grey IN A MATCH tag on friends in a match |
| `QueueConfig.Party.MembersCanInvite` | config | **true** (was false) | false = leader-only invites |
| `QueueConfig.Party.RequireReadyToQueue` | config | **false** (was true) | true = members must ready up before the leader can queue |
| `StarterGui.UI.PartyScreen` | gui `Blur`, `InkFx` | 12, true | the blur behind; the ink splats |

Full rollback: `build/rollback.lua` (restores every edited module from `ServerStorage.PartyUI_Rollback`, exact copies taken
before each edit, and removes what the build added).

## 3. Every change (before → after: bytes, checksum = (h·31 + byte) mod 2³²)

**New (client):** `StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController` + children; local mirrors in
`build/code/` (byte-exact):

| Module | Bytes | Checksum |
|---|---|---|
| PartyController | 27033 | 3484085516 |
| PartyController.PartyModel | 10073 | 779972391 |
| PartyController.PartyScreen | 22650 | 1916825288 |
| PartyController.PartyToast | 17233 | 283893391 |
| PartyController.PartyRow | 6787 | 1197052624 |

**New (UI):** `StarterGui.UI.PartyScreen` = a clone of `StarterGui.UI.Drafts.PartyScreen_Import` (built by
`build/code/template_party.lua`; the draft stays as the rollback copy) with `ClipToDeviceSafeArea = false` and the
Scrim 200 px past every safe-area edge (`UDim2.new(1, 400, 1, 400)`).

**Edited (registration):**

| Module | Before | After | Change |
|---|---|---|---|
| `ReplicatedStorage.Shared.Types.Keys` | 19544 · 3028320394 | 19779 · 975778428 | `UiScreens.PartyScreen` |
| `Controllers.UiScreens.ScreenPolicy` | 11745 · 1292037286 | 12168 · 3837344957 | `PartyScreen = { Menu, Order -3 (DisplayOrder 37), Fade, OPEN / CLOSE, OpenWipe }` |
| `Controllers.LobbyController.LobbyFlow` | 18205 · 3492439802 | 18461 · 1092999667 | `ScreenNames.Party = "PartyScreen"`; "Party" opens one level above the lobby |
| `…LobbyScreen.HudPolished` | 106033 · 3685778906 | 106983 · 3639626076 | `HudPolished.openParty()` (lazy require, as `openShopAtPacks`); the + opens the party, else Soon! |

**Edited (server):**

| Module | Before | After | Change |
|---|---|---|---|
| `ReplicatedStorage.Shared.Config.QueueConfig` | 25437 · 2572929259 | 25764 · 1643321952 | `MembersCanInvite = true`, `RequireReadyToQueue = false` |
| `ReplicatedStorage.Shared.Types.Net` | 27045 · 731171658 | 27611 · 241825214 | `PartyInviteInfo`; `PartyUpdated` + `PendingInviteInfo`, `SentInvites`, `Rejected` |
| `…PartyService.PartyCore` | 26983 · 629269009 | 29099 · 1227215919 | see below |

PartyCore, in detail:
- `BuildUpdate` fills `PendingInvites` (every inviter, newest first; it was typed and never filled), adds
  `PendingInviteInfo` (seconds left per invite) and, for a party, `SentInvites` (its live invites, seconds left).
  `PendingInviteFrom` stays for older clients.
- `Invite` publishes the inviting party once the invite exists (a party made by the invite no longer publishes before
  its invite: that early update would have read as a decline). `Changed` still fires once for a new party.
- `Decline` and `Sweep` (an invite running out) publish the inviting party, so its card shows DECLINED / NO ANSWER.
- `_reject` (the resync after a refused request) adds `Rejected = { Action, Reason, TargetUserId }`; HandleAction
  passes the target. Still exactly one publish per refusal (the spec counts it).

**Specs:**

| Spec | Before | After | Change |
|---|---|---|---|
| `Tests.UIKit.UiScreens.spec` | 18605 · 4019517305 | 18683 · 3898698740 | 25 → 26 screens |
| `Tests.UIKit.Contracts.spec` | 24055 · 3212920638 | 24114 · 1738948486 | 25 → 26 screens |
| `Tests.UIKit.OpenWipe.spec` | 12574 · 1555686174 | 12622 · 57064968 | + PartyScreen in the wiped list |
| `Tests.Social.PartyCore.spec` | 18087 · 2174713208 | 20954 · 2923374507 | the leader-only test pins `MembersCanInvite = false`; + 4 tests (pending list + seconds left, the inviting party told at once, decline / run-out reach the inviter, `Rejected`) |
| `Tests.Social.PartyModel.spec` | new | 7003 · 2892369424 | 11 tests: party order, lists, every tag state, refusal lines, PARTY TOO BIG (mirror `build/code/PartyModel.spec.lua`) |

## 4. The review, and what I did with each finding

Applied:
1. **Searching locks the party UI**: no invite tags, no member options, and the notification waits while your party is
   Searching / Found / Joining (`MatchmakingController:GetState()`); the screen refreshes if a search starts while open.
2. **The row next to PLAY**: the plan's D15 (every member's head) reversed your 11-02 rule ("limited to 2 … this
   represents a party"). Now `RowStyle = "Two"` by default (your rule; the row is unchanged) and D15 sits behind
   `RowStyle = "Heads"`.
3. **Key priority**: the party keys bind at 3045, under the lobby's own 3050 (P / J / N / Y pass when unused; the lobby's
   pad Y only acts on the shop / editor screens).
4. **Key hints off** by default (your "keys work with no hint" picks): `KeyHints`.
5. **IN A MATCH hidden** (a grey tag is a disabled action: hide until usable): `PartyModel.ShowInMatch`.
6. **Friends already in InkShot** get no Roblox invite (it would pull them out of their match).
7. **`GetFriendsOnlineAsync`** with the old call as a fallback.
8. **`Open()` returns false** until the screen is bound, so the + falls back to Soon! (the lobby HUD spec still passes).
9. **The scrim covers the whole phone screen** (`ClipToDeviceSafeArea = false`).
10. **Server**: `MembersCanInvite`, `RequireReadyToQueue`, `PendingInvites` + `SentInvites` + answers to the inviter.

Found while building, and fixed:
- `lobbyMainShown` was defined below its first use (a nil call at runtime): moved up.
- An invite that timed out on screen could pop up again before the server dropped it; a card for an invite the server
  already dropped stayed up. Now the card follows the server's list and its clock.
- B / Backspace with nothing to close did nothing (the lobby's Back skips screens it doesn't route): it closes now.
- Requiring PartyController on a server (a spec) errored on `LocalPlayer`: guarded.
- The notification's countdown only updated on drawn frames, so an invite coming back from under a menu showed "60"
  for a frame: it is set when the card shows.

Left out on purpose:
- **`RequestPartyAction` in `SecurityConfig` Ignore.Allowed**: the Ignore level is for players flagged as likely
  exploiters, and invites were a spam vector (`InviteFlood.spec`). An ignored player can still cancel a search
  (`RequestLeaveQueue` is allowed). Your call if you want it.
- **`PartyScreen` in `MatchmakingController.HideUnder`**: that list is for screens that draw the search themselves
  (`ShowsSearch`); the party screen doesn't, and the Matching Bar showing over it is how a member sees the leader's search.
- **Refusing party actions on match servers**: the client is inert there already; nothing to gain.
- **Your calls (§8 of the plan), not built:** D8 parties in FFA, D9 the party surviving a match (it dissolves after a
  match, as before), D10 drop-ins keeping a party on one team, D18 the invite privacy setting, D19 the server side of
  Roblox's invite (LaunchData putting the friend into your party on arrival). Also not built tonight: the member's PLAY
  bubble (D7; the live "Only your party leader can start a search" covers it) and the Matching Bar party line (D26).

## 5. Checks

**Specs (Edit mode, TestRunner + FreshRequire):**
- PartyCore 36 / 0 (4 new), PartyModel 11 / 0 (new), Social 315 / 0 / 7 skipped, Security 83 / 0, Menus 270 / 0,
  Lobby 984 / 3 (LobbyHudPolished passes: the + still says Soon! when the controller isn't running), UIKit 138 / 3.
- **Full suite: 7795 passed, 10 failed, 94 skipped.** None of the 10 touches this build:
  - 7 known Studio-in-the-background timing flakes (UiFx Button ×2, UiFxOoze, LobbyDrips, LobbySpawnShine ×2; they pass
    with Studio drawing in front) and the old TestingMap map validation;
  - Data/ItemRarity (the live HUD's WeaponName gradients vs ItemRarity's colours) and Hud/HudScreens CombatTextScreen
    "Pop look" ×2: neither spec reads anything this build changed (checked); they come from the 11-06 / 11-07 HUD work
    or the not-drawing Studio.

**Playtest (Studio, one player, 2026-11-08 night).** The Mac's screen was locked, so the client drew nothing
(viewport 1 × 1, no render frames, no key input reaches the game): no screenshots and no key tests tonight. What it did
check, through the real code paths:
- Clean boot: `[UiScreens] bound 26 designer screen(s)`, PartyController started and bound, no warnings.
- The FRIENDS tab filled with the account's real online friends (`GetFriendsOnlineAsync` works), each "Click to invite
  them to the game".
- The lobby's **+** (a real press through the lobby) opens the party screen: DisplayOrder 37, the lobby hidden, the blur
  on; Close brings the lobby back and the blur goes.
- Server round trip with the real handler: a refused invite comes back as `Rejected` (Invite / TargetNotFound); Create
  sends the new payload (`PendingInvites`, `PendingInviteInfo`, `SentInvites`); the client takes it without errors;
  Leave disbands it.
- The notification: shows, DECLINE reaches the server (Rejected Decline / NoInvite for the test invite) and leaves; the
  news line shows.
- A 3-player party (fed to the client): a member can invite, LEAVE PARTY shows, "You joined InkDasher's party",
  "You're the party leader now", "SquidKid_7 left the party", a full party hides every invite tag; the row next to PLAY
  stays as it is (`RowStyle` "Two").
- A search (fed to the client): invites lock (`CanInvite` false) and unlock when it ends.
- Security log: only the two refusals the test made (Info, score 0, Clean).

## 6. Still owed

- **A look with Studio in front**: done in round 2 (§7).
- **A published two-account test** is the only real check for parties (invite, accept, queue together, one teleport,
  the same team). Studio's one-player playtest can't show another player's side.
- Your decisions D8, D9, D10, D18, D19 (§4).
- Publishing the place.

## 7. Round 2: every recommended pick (2026-11-08, morning)

The user, after the overnight report: *"Yes, check it"*, *"Go with all the recommended picks"*, *"Open up multiple chats &
worktrees to speed up the process"*. Three linked sessions (party-server, match-parties, party-client) + the lead, each owning
separate Studio scripts: `r2/CONTRACT.md`; their records: `r2/<name>/CHANGES.md`. (No worktrees: the project isn't a git repo. Three
sessions, not more: swap was already 9 of 10 GB.) **Still Studio only, nothing published.** Rollback: `rollback_r2.lua` (this round,
with a one-pick-at-a-time switch list), `rollback.lua` (the whole party system).

### What players get on top of §1
- **Every party member's head next to PLAY** (you first, the crown on the leader, the + until 4/4) (D15). It reverses the user's
  11-02 "limited to 2" row, at their word; `RowStyle = "Two"` is that row again.
- **The invite card shows over other lobby menus too** (D11 as first planned), always under the leaderboard's spot; never during
  a search (accepting would cancel it).
- **A member's PLAY** shows "Your party leader starts the match" and Gamemodes stays shut (D7). **Pad DECLINE**: gear ▼ ACCEPT ▶
  DECLINE through the pad's selection, Y still accepts (D17). **"PARTY · 3 PLAYERS"** under the Matching Bar (D26, `PartyLine`).
- **Parties in FFA** (D8). **Drop-ins land on one team** (D10), and the arcade vote's next match keeps a party on one team.
- **The party comes back together after a match** (D9): at the end of a match each party travels in one trip; the leader's LOBBY
  takes every member present along; the lobby rebuilds the party from a server-written trip record; a member who leaves alone
  drops out.
- **Settings › GENERAL › PARTY INVITES**: EVERYONE / FRIENDS / NOBODY (D18), enforced by the server, Roblox invites included.
- **A friend who joins from your Roblox invite lands in your party** (D19), when Roblox puts them in your server.
- **The party screen on every device** (PLAN §6; the first build only scaled the board): phone and tablet layouts, TV at x 0.92
  inside title-safe, pad focus on the first card, LB / RB / Y / B chips. New child `PartyController.PartyLayout`.

### Final scripts (bytes / checksum `(h*31 + byte) mod 2^32`; before-values in each session's record)
| Script | After |
|---|---|
| `Shared.Config.QueueConfig` | 27814 / 150296612 |
| `Shared.Config.SettingsConfig` | 5851 / 2388936816 |
| `Shared.Types.Player` | 9902 / 3892715257 |
| `Shared.Types.Net` | 27866 / 1291265400 |
| `Services.PartyService` | 11551 / 1025691737 |
| `.PartyService.PartyCore` | 43007 / 1268223734 |
| `.PartyService.SocialKit.SocialSchemas` | 3221 / 2506132143 |
| `.PartyService.SocialKit.PartyTrips` (new) | 4455 / 627601837 |
| `Services.MatchmakingService` | 72057 / 758108052 |
| `.MatchmakingService.Launcher` | 6942 / 2838620696 |
| `.MatchmakingService.OpenMatches` | 22698 / 2124076309 |
| `.MatchmakingService.MatchPlaceReceiver` | 63738 / 3899553484 |
| `Services.MatchService` | 25717 / 1119049915 |
| `.MatchService.MatchMachine` | 144248 / 2639422485 |
| `Services.BotService` | 61342 / 4177584493 |
| `Controllers.PartyController` | 28733 / 371200662 |
| `.PartyController.PartyModel` | 10646 / 4134162449 |
| `.PartyController.PartyToast` | 21188 / 4202376120 |
| `.PartyController.PartyScreen` | 38856 / 3906306488 |
| `.PartyController.PartyLayout` (new) | 4928 / 1792543623 |
| `.LobbyController.Screens.LobbyScreen.HudPolished` | 114245 / 2086540522 |
| `Controllers.MatchmakingController` | 42392 / 478856090 |
| `.MatchmakingController.MatchmakingModel` | 28839 / 960258555 |
| `.UIController.Menus.Model.FinalLayout` | 19117 / 1814363088 |
| `.UIController.Menus.Model.SettingsLayout` | 16744 / 2885327411 |

Specs: new `Social["PartyTrips.spec"]`, `["PartyMatch.spec"]` (32518 / 2435277579), `["PartyClientR2.spec"]`, `["PartyLayout.spec"]`; changed
`PartyCore.spec` (51231 / 2067754972), `PartyModel.spec`, `Structure.spec`, `QueueCore.spec`, `GamemodesMinimal.spec`, `SettingsBinding.spec`,
`SettingsFinal.spec`. `build/code/` holds the final client modules (byte-exact); the rest are in each session's folder.

### The on-screen check (Play, Studio drawing in the background at ~15 fps; screenshots: `r2/lead/captures/`)
Passed: a real click on the + (the wipe, the entrance, your frame), P / Backspace / E / J / N, card hover, search, member options, the
heads row and crown, the member's PLAY bubble, the party line, the PARTY INVITES row, and the phone, tablet and TV layouts (the
screen's preview attributes `ForceDevice` / `ForceTenFoot` / `PreviewSize`). It found and fixed:
- **The invite card sat on top of the leaderboard** instead of below it: the anchor only counted `Slot*` rows (the live rows are
  `Row_<id>` + `YouBar`) and read AbsolutePosition without the top inset (58 px on PC). Now measured from the card's own ScreenGui.
- **TV: the focus didn't land on the first card** (a screen still under the open wipe refuses `GuiService.SelectedObject`): retried per frame.
- A tight gap between crown and name on phones.

### The independent review of the new server code (read-only, no conclusions shared)
No crash bugs, no way to move another player. All findings fixed and specced by the sessions that wrote the code:
1. Trip records could be replayed (a kicked member back in by re-teleporting): a re-formed party now seats each UserId once (`AlreadySeated`).
2. Invite privacy didn't cover Roblox-invite joins: `JoinFromGameInvite` now applies it (after waiting up to 10 s for the profile); a
   refused LaunchData falls through to the trip path.
3. Travellers weren't guarded while the trip record was written (could be sent twice, seated in the next match): `sentBack` + party removal now come first.
4. Party trips ran in series ahead of solo players: spawned per party, the player list re-filtered before each teleport.
5. Ghost parties (a no-show party counted on a team): removed.

### Specs (Edit mode)
- Final, on the final code: **Social 450 / 0**, **MatchEnd 285 / 0**, **Match 308 / 0**, **Rotation 152 / 0**, **Bots 118 / 0**.
- Before the review fixes (client code unchanged since): Lobby 987 / 0, Menus 271 / 0, UI 50 / 0, SettingsSystems 52 / 0, Security 83 / 0,
  CrossPlatform 92 / 0, Ranked 88 / 0, QA 4 / 0, UIKit 140 / 1 (`UiFx` Button reduced-motion: the known timing flake), Data 469 / 1 (`ItemRarity`
  vs the old HUD gradients: failing since before this build).
- **Not the whole 7.8k suite** this round: swap was nearly full (11–12 GB) while the user worked on the Mac, and a full run grows Studio by
  about 5 GB. The folders above are the ones the round touches. Boot check after everything: clean (no party errors).

### Still owed
- **A published two-account test** (only the live place has two real players and real teleports): invite → accept → queue together → one
  teleport, D10 drop-in on one team, D9 coming back together, D18 Friends / Nobody, D19 a real Roblox invite.
- A real phone (safe areas, the tucked leaderboard) and a real controller (Studio's virtual pad buttons don't reach the game).
- Publishing the place.

(Local copies: `build/code/` holds the final client modules byte-exact. The final **server** scripts live in Studio only: their checksums are above, their hunks in each session's `r2/<name>/CHANGES.md`, and their pre-round-2 versions in `ServerStorage.PartyUI_Rollback_R2`. If an InkSync / Rojo sync ever overwrites Studio, re-apply from those records.)
