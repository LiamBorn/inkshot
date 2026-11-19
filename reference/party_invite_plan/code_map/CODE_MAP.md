# PARTY / INVITE (new look): code map of the live party screen (read-only)

Written 2026-11-17 for the motion / scaling plan of the Figma **Party Invite** board (Splatoon UI › NewInkShot `2214:918`,
GROUP `2286:31`, 1920 × 1080; render `../source/figma_frame.png`, board notes `reference/party_invite_screen/NOTES.md`,
measured geometry `reference/party_invite_screen/work/geom.json`). It is a new look for the live **PartyUI** party screen
(built 2026-11-08 in the WIP place, not published). No Studio, MCP or Figma call was made; this is the only file written.

Status: ✅ live (exists; only a restyle) · 🆕 small client work · 🔧 needs a new system (server, replication, or an outside
service). "(inferred)" = read from code paths / notes but not run or seen.

**Code state.** The whole-place script dump of 2026-11-14 02:36Z (`reference/audit_cleanup/dead_code/dump/src/`, files named
`s<checksum>_<bytes>.lua`, index `audit_cleanup/dead_code/status_0236Z.tsv`, attributes `dump/extras.json`). That dump is newer
than the 11-08 mirrors in `reference/party_ui/build/code/`: the 11-12 / 11-13 audit changed PartyController, PartyScreen,
PartyModel and PartyToast (blur reuse, card connection release, IsFriendsWithAsync, `TargetLoading`, per-frame caching). The
one later live change on this path is PartyToast's round-7 `SafeTouch` switch (live 2406276730 =
`audit_cleanup/audit-lobby-ui/after_r7/…PartyToast.lua`, checksum verified for this map). Nothing in `reference/` after 11-14
touches these scripts (11-15..17 are Figma boards and plans). Line keys (`PC:123`) → **Sources** at the end.

---

## 0. Status counts

| Status | Rows | Which |
|---|---|---|
| ✅ live, restyle only | **14** | lobby behind + blur, the rounded window (preview only), title, avatar, name, @username, leader marking, party of 4, SEARCH, ALL / FRIENDS, close X (= BACK), 3-column grid, card name / avatar / @username, scroll bar |
| 🆕 small client work | **10** | the status row on this screen, the "Version 0.41" wording, the square overlay, the dashed divider, your own device icon, 3 empty slots, the blue INVITE button, the list to the bottom edge, a Version dispatcher, touch layouts for the new look |
| 🔧 new system | **2** | the server's city ("Los Angeles"), other members' device icons |

---

## 1. The screen itself

| Item | Live code | Value |
|---|---|---|
| ScreenGui | `StarterGui.UI.PartyScreen` (a clone of `UI.Drafts.PartyScreen_Import`, built by `reference/party_ui/build/code/template_party.lua`; the draft is the rollback copy) | `Keys.UiScreens.PartyScreen = "PartyScreen"` (KEYS:299-301); 27 registered screens (UiScreens.spec:43, Contracts.spec:346) |
| Layer / DisplayOrder | `ScreenPolicy.SCREENS.PartyScreen = { Layer = "Menu", Order = -3, Transition = "Fade", OpenSound = "UiOpen", CloseSound = "UiClose", OpenWipe = true }` (SP:114) | Menu base 40 − 3 = **DisplayOrder 37**; the Menu layer is exclusive, frees the cursor, modal (SP:75), so **LobbyScreen (40) hides while the party is open** |
| Gui props | TP:116-123 | Enabled false, ResetOnSpawn false, IgnoreGuiInset true, ScreenInsets DeviceSafeInsets, ClipToDeviceSafeArea false (the scrim reaches under the notch), ZIndexBehavior Sibling |
| Gui attributes (live, extras.json) | read by PS / PC | `Version "PartyUI"` (**read by nothing**), `Figma`, `Draft`, `LiveSince "2026-11-08"`, `DesignWidth 1920`, `DesignHeight 1080`, `Blur 12` (PC:664), `InkFx true` (PS:153), `InviteTtl 60` (unused by code, inferred); session-only preview attrs `ForceDevice`, `ForceTenFoot`, `PreviewSize` (PS:147, 782-788, 857) |
| Tree (template) | TP:132-289 | `Scrim` (full screen +200 px past each safe edge, #000, BackgroundTransparency 0.2) · `Board` (16:9 `UIAspectRatioConstraint` FitWithinMaxSize, TP:139-145) › `PartyColumn` { `Header` { Panel, Title "PARTY", `Count` { Pill, Label "1/4" } }, `Members.Member1..4` { Card, Avatar, Crown, PlayerName (+Shadow), Username, `Options` { MakeLeaderBtn, RemoveBtn } }, `LeaveBtn`, `BackBtn` } · `InviteColumn` { `Label` "INVITE PLAYERS", `Tabs` { AllTab, FriendsTab }, `Search` { Panel, Icon, Box (TextBox), ClearBtn }, `Grid` (ScrollingFrame) › `CardTemplate` { Bg, Avatar, PlayerName (+Shadow), Username, `Tag` { Label, Timer } }, `Scrollbar`, `Empty` } |
| Fonts / sizes | TP:34-35, 75-88; PS:895-911 | FredokaOne everywhere; `UITextSizeConstraint` = Figma px × 1.155 × board scale (`FigmaSize` attr), strokes `DesignThickness` × scale |

### 1.1 How it opens
- **The lobby's "+"** next to PLAY (`LobbyScreen.Screen.Party.InviteBtn`): `bind(inviteButton …)` → `HudPolished.openParty()` →
  `PartyController:Open()`; if that returns false (controller off / not bound) the old shake + "Soon!" runs (HP:130-141,
  1699-1705).
- **A party head** in that row (PartyRow's runtime `PartyHit` buttons, PR:35-50, `env.Open`).
- **The Gamemodes selector's "+" / party square** (GS:482-535, 1271-1295); `LobbyFlow.PartyOverGamemodes = true` stacks
  Party over Gamemodes so Back returns there (LF:97-100, 332-335).
- **P** in the lobby when nothing covers it (`lobbyClear`: LobbyScreen shown, no Settings / bundle card / Equip; PC:104-114,
  502-510).
- **Pad:** D-pad PLAY ▶ "+" (`spawn.NextSelectionRight = inviteButton`, HP:1801), then A. **Touch:** a tap.
- `PartyController:Open()` (PC:401-410) → `LobbyController:OpenScreen("Party")` → `LobbyFlow.ScreenNames.Party = "PartyScreen"`,
  one level above the lobby (LF:113-116, 325-339) → UiScreens shows it with the **OpenWipe** (Speed 3, Hold 0.1; OW:72-73).
  `PlayIntro` (M1 entrance) waits until the wipe's phase is Clearing / Done (PC:262-282, 667).
- On Shown: `SetShown(true)`, friends refreshed (forced), screen keys bound, one `Lighting.PartyBlur` tweened 0 → 12 in
  0.15 s Quad (PC:601-611, 655-669).

### 1.2 How it closes
- `BackBtn` (red splat at its left end, then `actions.Back`, PS:398-401) → `PartyController:Close()` → `LobbyController:Back()`,
  else `UiScreens:Hide` (PC:411-418).
- **B / Backspace** (PC:519-527): closes the member options or releases the search box first (`HandleBack`, PS:749-760),
  then the screen. Backspace passes while typing.
- **P** again (PC:502-505).
- No wipe on close: the "Fade" transition + UiClose; the blur goes in 0.15 s and is destroyed 0.2 s later (PC:670-685).

### 1.3 PartyController switches (module attributes; live values from extras.json)

| Attribute | Live | Read at | Effect |
|---|---|---|---|
| `Enabled` | unset (= true) | PC:84-86 | false = inert: the "+" says Soon! again, no toast, no keys, no PLAY bubble |
| `RowStyle` | **"Heads"** | PC:91-93 | the lobby row next to PLAY shows every member's head + crown (D15); "Two" = your 11-02 row (you + "+") |
| `KeyHints` | unset (= false) | PC:634 | J / N / Y caps on the invite toast |
| `ToastOverMenus` | **true** | PC:370-374 | the invite toast also shows over other lobby menus; never during a search |
| `PartyModel.ShowInMatch` | false (module field) | PM:25 | a grey IN A MATCH tag (only for `Where = "Match"`, which the live `people()` never produces) |
| `PartyToast` attr `SafeTouch` | unset (round 7) | PT:126 | 44 pt touch areas on ACCEPT / DECLINE |
| `MatchmakingController` attr `PartyLine` | default true | (r2 party-client CHANGES) | "PARTY · N PLAYERS" under the Matching Bar |
| `LobbyFlow.PartyOverGamemodes` | true | LF:100 | Party over Gamemodes (Back returns to it) |

**No Version / Design style switch.** The template carries `Version = "PartyUI"`, but nothing reads it:
`bindScreen` requires and calls `PartyScreen.bind` directly (PC:46, 235-259). There is **no dispatcher** yet. The pattern to
copy is `GamemodesController.binderModule(gui)` (GC:266-289: gui `Version == "GamemodeSelector"` → child `GamemodesSelector`,
else the older binders; lazy pcall require; the rollback is a template swap). A second look plugs in by:
1. a dispatcher in `bindScreen` on the gui's `Version` (e.g. a new child binder for the new look, else `PartyScreen` = V1);
2. a binder with the **same contract** the controller uses:
   - `bind(gui, actions)`; actions = `Invite, GameInvite, Kick, Promote, Leave, Back, Device, Now, Name, SentFor, Changed`
     (PC:239-251);
   - methods the controller calls: `SetView(state, entries)`, `GetTab`, `GetQuery` (PC:227-233), `SetShown`, `PlayIntro`
     (PC:655-674), `Step(now)` (PC:687-696), `CycleTab`, `FocusSearch`, `HandleBack` (PC:513-540), `Inspect`, `Destroy` (PC:235-259, 475-483).
3. the template swapped into `UI.PartyScreen` (same name), with the PartyUI gui parked in `Drafts` as the rollback.
`PartyScreen.bind` asserts `Board`, `Board.InviteColumn.Grid`, `Grid.CardTemplate` and `PartyColumn.BackBtn` exist (PS:120),
so the PartyUI binder cannot bind a re-named new tree. The PartyLayout touch rects are tied to PartyUI's tree too (§5.1).

---

## 2. Element → live code

| # | Element (new board) | Live module / Instance / field / remote / config | Default · range | Status |
|---|---|---|---|---|
| 1a | Background: the lobby behind | the live 3-D lobby stays behind: `Scrim` #000 at BackgroundTransparency **0.2** (TP:132-137) + `Lighting.PartyBlur` Size 0 → gui `Blur` **12**, 0.15 s Quad (PC:601-611, 663-666). The other 11-17 plans use the blurred lobby + a 22 % #06061A scrim (Transparency 0.78) | Blur 12; 0 = off | ✅ (scrim value / colour) |
| 1b | The rounded window (#BFBFBF 10 px, radius 50) | none: preview-only on every new board. PartyUI D1 left the border out ("reads as a device bezel"); Select A Mode / Weapons / Tasks plans import the Background as preview only | — | ✅ (nothing to build) |
| 2a | Server Status: ping "62ms", "60 FPS" (green), pin, version | **Exists twice, not on this screen.** (1) the lobby's `LobbyScreen.Screen.Status`, bound by `HudCorner` (HC:18-23 header, 1092-1140 build, 1815-1845 colours, 2201-2227 polling): ping `GetNetworkPing()*1000` every 1 s, FPS averaged over 1 s, `"Version " .. game.PlaceVersion`, FPS green ≥ 50 / yellow 30-49 / red < 30, ping grey < 150 / yellow < 250 / red, #C9CBCF at 55 %, FPS #1FB24A at 75 %; pure helpers `HudCorner.fpsLevel/pingLevel/pingText/fpsText/versionText/regionText` (HC:359-410). It lives in LobbyScreen, which hides under the Menu layer while the party is open. (2) the standalone **`Controllers.UIController.MatchHud.Screens.GameplayHUDNew.ServerStatus`** (SS): `ServerStatus.new({ Root, Motion?, Country?, Live? })` reads the Root's TextLabels `Region`, `Ping`, `FPS`, `Version` and ImageLabel `Pin` (SS:258-300), `:Step({ Now, Dt, Device })` (SS:531), S1 slide-in / S2 level pop / S3 red pulse, phones ping + FPS only ×1.5 (SS:16, 44); a spec already requires it standalone (s2497416874:26, 282). The Weapons loadout plan maps its Server Status to this module too | values every 1 s | 🆕 (a Root in the new template + `ServerStatus.new`) |
| 2b | "Version 0.41" | live text is `"Version " .. game.PlaceVersion` (an integer; "Version 0" in Studio) + an optional Root attr `VersionSuffix` (SS:119, 394-396); the lobby plan's ★ D12 picked the automatic version | PlaceVersion | 🆕 tiny (a config / attribute string if "0.41" is wanted) |
| 2c | "Los Angeles" (the server's city) | `ReplicatedStorage` attribute `ServerRegion` is **read** (HC:2224, SS:364) but **written by nothing** in the dump (only these two readers); the fallback is your own country's name via `LocalizationService:GetCountryRegionForPlayerAsync` (HC:2163) → `LoadoutModel.Countries`. Lobby plan D9: a city needs Allow HTTP Requests + a geo-IP service (not built) | your country | 🔧 |
| 3 | Square overlay (white rotated squares, fading in from the bottom-left) | none in the party screen or any live lobby screen (Select A Mode code map: "none", GS "Dim" is a fixed 80 % black). Board data: ui-resources "Checkerboard Texture (Alt)", rotated 11.01°, tile 0.44523, strength 0 % top-right → 33 % bottom-left in 11 stops (`geom.json` `overlay` / `grid` / `colour_grad`). The texture's site states no licence (NOTES) | — | 🆕 (tiled ImageLabel + UIGradient; art upload) |
| 4a | YOUR PARTY title | `Board.PartyColumn.Header.Title` "PARTY" (TP:150-153) inside a rough dark `Panel`; enters with M1 (−24 px, PS:767). Board: Luckiest Guy 43.9 + drop shadow, box (391.7, 234.2)-(636.5, 265.0) | — | ✅ (text, font, no panel) |
| 4b | Dashed underline | none (a new ImageLabel). Board: 9 dashes 32.16 px + 6.14 px gaps, 7.2 px tall, #00051B 22 %, x 361.9-663.4 at y 281.8 | — | 🆕 (art) |
| 5a | Leader card: avatar | `Members.Member1.Avatar` ← `rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150` (PS:45, 212, 645-646); empty for Studio's negative ids. Board avatar 78.7 × 86.4 (not square) at (355.2, 324.5) | headshot 150 | ✅ |
| 5b | Display name | `PartyUpdated.Members[i].DisplayName` → `PartyModel.state` `Name` (PM:106-119) → `PlayerName` + `PlayerNameShadow` (PS:641-643) | — | ✅ |
| 5c | @username | `"@" .. actions.Name(userId)` = `Players:GetPlayerByUserId(id).Name`, else the display name (PS:644; PC nameOf) | — | ✅ (a member not in this server shows "@DisplayName", inferred edge case) |
| 5d | Device icon next to the name: **your own** card | no device field anywhere in the party UI. The client knows its own device: `PartyController device()` → "PC" / "Touch" / "Pad" (PC:125-133: ten-foot or last input gamepad = Pad; touch without keyboard = Touch); `HudPolished.detect` → PC / TV / Tablet / Phone (HP:439-458) | — | 🆕 |
| 5e | Device icon: **other members'** cards | nothing replicates another player's device: `Types.Net.PartyMember = { UserId, DisplayName, Ready }` (NET:552); `Keys.PlayerAttributes` has no device / platform key (KEYS PlayerAttributes); `DiagnosticsController` reports only `{ Fps, Ping, GraphicsQuality }` to AnalyticsService (DC:69); no `SetAttribute("Platform"/"Device")` in the dump. Needs a client self-report (a c2s field or remote) + a Player attribute or a `PartyMember.Device` field (remote specs: RemoteFuzz, Social/Structure, validators). Self-reported, so cosmetic only | — | 🔧 |
| 5f | Leader marking | `Member.Crown` (rbxassetid://132326869194996, #FFD21F) visible on the leader (PS:647-652; pops 0.25 s Back Out). Slot 1 is always the leader (PM:121-129 sorts leader, then you); solo, slot 1 is you as leader, so the crown shows even alone (PS:634-636, inferred visible). The board draws **no crown**: the device icon sits in its place | — | ✅ (decision: keep / drop the crown) |
| 5g | 3 empty faded slots (party of 4) | `Member2..4` exist (TP:160-193, 107.9 px apart) but **an empty slot is hidden** (`m.Visible = mem ~= nil`, PS:638). Max party size `QueueConfig.Party.MaxSize = 4` (QC:407) = `PartyModel.MaxSize` (PM:22). Board slots: navy 30 % quads at y ≈ 454-574, 591-719, 737-865 | 4 | ✅ size · 🆕 empty-slot look (counted under 🆕) |
| 6a | SEARCH box | `Search.Box` TextBox, `PlaceholderText "Search for a player"` (TP:211-228); filters the open tab on every keystroke (PS:409-423 → `Changed` → Refresh); ClearBtn × pops in (PS:425-427). Board: plate (711.8, 224.6)-(1094.4, 269.8), placeholder "SEARCH" | — | ✅ (placeholder, plate art) |
| 6b | ALL / FRIENDS tabs | `Tabs.AllTab` (left) / `Tabs.FriendsTab` (right), ImageButtons (TP:205-210); `paintTabs` tweens `ImageColor3`, `ImageTransparency`, label `TextColor3` 0.1 s Linear (PS:196-207) from `PartyScreen.Tabs` Selected #0A0A0A 0.05 / white text, Idle #000 0.65 / #5B5B5B text (PS:49-50). Board: ALL (1165-1263) **white = selected**, FRIENDS (1266-1453) dark | opens FRIENDS (PS:98) | ✅ (colours, opening tab: §7) |
| 6c | Red square X (close) | = `PartyColumn.BackBtn` (rough red #FF3D5E pill "BACK", TP:197-198) → `actions.Back` (PS:398-401); pad chip B on it (PS:605). Board: 95 × 85 at (1467.8, 184.3) | — | ✅ (move + art) |
| 7a | 3-column scrolling grid | `InviteColumn.Grid` ScrollingFrame, ScrollBarThickness 0 (TP:237-248); cards placed in px by the binder from `PartyScreen.Grid = { W 1230, H 793.5, Cols 3, CardW 400.3, CardH 111, PitchX 414.65, PitchY 136.5 }` (PS:47, 313-339); the Grid's own `Cols / CardW …` attributes are not read (PS reads no such attribute). Board: 15 cards, ≈ 275 × 151 quads, 3 columns 290.88 apart from x 711.36, rows 166.56 apart from y ≈ 300 | 3 cols | ✅ (geometry constants) |
| 7b | Card: avatar, display name, @username | `newCard` clones `CardTemplate` (PS:214-252): `PlayerName` / `PlayerNameShadow` = DisplayName, `Username` = "@" .. Name, `Avatar` = headshot; pooled by UserId, released with their connections (PS:254-263) | — | ✅ |
| 7c | Blue INVITE button (bottom-right) | `CardTemplate.Tag` (slanted picture at the card's bottom-left, 197.2 × 26.1, TP:271-282) + `Label` + 3 px `Timer`; **the whole card is the button** (`onActivate(inst …)`, PS:238-250). Look and words come from `PartyModel.tag` (PM:198-229) → painted by `paintTag` (PS:268-306); idle colour `C.Tag` #050505. Board: rim #3EC7FD, face #2B9DD7, "INVITE" Luckiest Guy 25.4 with a 2.2 px #0B3A66 stroke, at the card's bottom-right | — | 🆕 (new idle colour + copy per look; PartyModel.spec pins today's copy) |
| 7d | Thin scroll bar | `InviteColumn.Scrollbar` thumb Frame #0A0A0A 0.2, drawn by `Step` from a **hard-coded track** (Board: y 172.8, h 793.5, x 1869.9, w 10.4; touch from PartyLayout) (PS:975-1005; thumb length = view/canvas, ≥ 40 px) | — | ✅ (track numbers) |
| 7e | Bottom row cut by the screen edge | today the Grid ends at y 966.3 (172.8 + 793.5) inside the board; the board's list runs to y 1080 under `List Mask`. On non-16:9 screens the board is letterboxed (FitWithinMaxSize), so the cut lands on the board's edge, not the screen's (inferred) | — | 🆕 |
| — | Version dispatcher (second look + V1 rollback) | none (§1.3) | — | 🆕 |
| — | Touch / phone / tablet layouts for the new look | `PartyLayout.touch` rects are PartyUI's (§5.1) | — | 🆕 |

---

## 3. Lists, search, invites, card states

### 3.1 Who is in the lists
- **People** (`people()`, PC:204-224): every other player in **this lobby server** (`Where = "Here"`, `Friend` from the friends
  cache) + online friends who are not here: `Where = "InGame"` when the friend's `PlaceId == game.PlaceId` (in InkShot on
  another server), else `"Elsewhere"`. Friends with `IsOnline == false` are dropped.
- **Friends cache** (`refreshFriends`, PC:174-202): `Player:GetFriendsOnlineAsync(200)`, falling back to the deprecated
  `GetFriendsOnline(200)`; players in the server not on that list are asked `IsFriendsWithAsync` (fallback `IsFriendsWith`).
  - It runs on open (forced), at Start, and every `FriendsEvery = 30` s while the screen is shown (PC:57, 688).
  - The list also refreshes on PlayerAdded / PlayerRemoving while shown (PC:697-705).
- **FRIENDS tab** (`PartyModel.entries`, PM:167-196): `Friend == true`, ordered Here → InGame / Match → Elsewhere, then by
  display name (case-insensitive).
- **ALL tab**: `Where == "Here"` only (this lobby server, "the random players"), friends first, then by display name. Friends
  elsewhere never appear in ALL.
- **Party members are never cards** (PM:168-172).
- **Search** (`PartyModel.match`, PM:155-161): a plain, case-insensitive substring of DisplayName **or** @Name. It filters the
  open tab on every keystroke, with cards gliding to their new slots (M3).
  - Nothing matches → "No players match “q”"; empty FRIENDS → "None of your friends are online"; empty ALL → "Nobody else is
    in this lobby yet" (PM:47-49, PS:714-719).
  - It searches **only people the client already knows**. There is no Roblox-wide username lookup here; GiftPicker has one
    (`GetUserIdFromNameAsync`, 11-08 CODE_MAP §4).
- **Opening tab**: the binder starts on `"Friends"` (PS:98) and keeps the last tab for the session (one binder per bind;
  inferred). D22's "ALL when no friends are online" has **no code** (no automatic `SetTab("All")` found). Q / E / LB / RB toggle
  (`CycleTab` ignores the direction, PS:743-745).

### 3.2 What an invite does
- **A card's click** (PS:238-250): `card.Action` comes from the tag.
  - `"Invite"`: green splat at the tag's left end (if `InkFx`), card pop 0.97 → 1, then `PartyController:Invite(userId)`
    (PC:419-424). It records `sent[userId] = { At, ExpiresAt = now + 60 }` and fires
    **`RequestPartyAction { Action = "Invite", TargetUserId }`**.
  - `"GameInvite"`: `PartyController:GameInvite(userId)` (PC:425-449) allows one per friend every `GameInviteSpacing = 5` s,
    asks `SocialService:CanSendGameInviteAsync`, then fires `{ Action = "GameInvite", TargetUserId }`. The server records the
    invite for `GameInviteTtl` 600 s. Then `SocialService:PromptGameInvite(player, ExperienceInviteOptions { InviteUser,
    LaunchData = {"PartyFrom": you} })` opens Roblox's invite.
- **Server** (`PartyCore.Invite`, PCore:465-555) refuses, in order:
  1. InvalidTarget, TargetIsSelf;
  2. **TargetNotFound** (they must be in this server);
  3. the D18 privacy check: TargetPrivate / TargetFriendsOnly / TargetLoading (PCore:405-416);
  4. NotLeader (only while `MembersCanInvite` is false; live **true**, QC:418);
  5. TargetAlreadyMember, PartyFull;
  6. InviteCooldown (5 s per pair);
  7. TooManyInvites (8 per party), TargetBusy (5 per target);
  8. InviteRateLimited (burst 5, refill 0.2 / s).

  Inviting while solo creates your party. The invite lives `InviteTtl` 60 s (QC:406-412).
- **Answers** reach the client in `PartyUpdated` (NET:552-568; `PartyCore.BuildUpdate` PCore:1256-1305):
  - `SentInvites { UserId, ExpiresIn }` sets the card's timer from the server's clock;
  - `PendingInvites` / `PendingInviteInfo` are the invites waiting for you;
  - `Rejected { Action, Reason, TargetUserId }` puts the card back to idle and shows a news line from `PartyModel.Refusals`
    (PM:52-66; PC onUpdated).
- **Invites to you** go to `PartyToast` (code-built ScreenGui "PartyToast", DisplayOrder 61; PT:38, 124), one at a time:
  - keys J accept / N decline, pad Y accept (lobby only);
  - pad DECLINE through the settings-gear links (D17);
  - it shows over the party screen (`toastAllowed`: `shown`, PC:370-374), never during a search.

### 3.3 Card (tag) states (`PartyModel.tag`, PM:198-229; colours PM:26-34; hold 1.4 s PM:24)

| State | Text | Colour | Click |
|---|---|---|---|
| Idle, player here | PC "Click to invite to your party" · touch "Tap to invite" · pad "INVITE" | tag #050505, white text | Invite |
| Idle, friend elsewhere (not in InkShot) | "Click to invite them to the game" · "Tap to invite to InkShot" · "INVITE TO GAME" | same | GameInvite (Roblox prompt) |
| Invite sent (pending) | "INVITE SENT" + the 3 px line draining over the invite's life | green #49F365, ink text | none |
| Joined | "JOINED!" for 1.4 s, then the card leaves the list (now a member) | green | none |
| Declined | "DECLINED" 1.4 s (seen in `SentInvites`, then dropped early) | red #FF3D5E | none |
| No answer | "NO ANSWER" 1.4 s after expiry | grey #55595E | none |
| Friend in InkShot on another server (`InGame`) | hidden (no tag) | — | none (a Roblox invite would bounce them out of their match) |
| In a match (`Match`) | "IN A MATCH" only if `ShowInMatch` (false) | grey | none |
| Party full, or you can't invite (a search is on) | hidden | — | none |

`CanInvite = (IsLeader or MembersCanInvite) and not Searching` (PC:227-233). Searching = MatchmakingController state
Searching / Found / Joining (PC:141-148).

---

## 4. Member slots

- **Size:** 4 (`QueueConfig.Party.MaxSize`, QC:407; `PartyModel.MaxSize`, PM:22; count text "n/4" PM:97-99). Per-mode limits:
  Duels = team size, TDM / CTF 4, FFA 4 since D8 (QC:134, 270).
- **Order:** the leader first, then you, then the rest in the server's join order (PM:121-129). Slot 1 is always the leader,
  so a member sees the leader's card in slot 1, **not their own** (the board labels slot 1 "you · party leader").
- **Leader marking:** the crown (§2, 5f). The leader's name sits right of the crown; the others' names shift left
  28.8 / 461.7 (PS:509-523). Leadership passes to the oldest member when the leader leaves (PCore:326).
- **Clicking a member card** (PS:360-392): only the leader, not while searching, never on yourself. It opens the card's
  `Options`: MAKE LEADER (white, I5 splat) → `RequestPartyAction Promote` and REMOVE (red) → `Kick`, both leader-only on the
  server (PCore:620-668). Anyone else's click closes the options. B / Backspace closes them first.
- **LEAVE PARTY** (`LeaveBtn`, PS:393-396, 671-681): pops in under the last member (beside BACK on phones) whenever you are in
  a party of 2+, **the leader included** (`want = state.InParty`) → `Leave`.
- **Arrivals / leavers:** M7 (slide in from +60 px, 0.26 s Cubic Out, PS:654-660) and the count stamp 1.15 → 1 (PS:663-667).
  News lines "X joined your party", "You joined X's party", "You're the party leader now", "X left the party" go on the toast
  (PC onUpdated).
- **The lobby row next to PLAY** is `PartyRow` (not part of this board): heads + crown, the "+" hides at 4/4 (PR:110-168,
  `RowStyle "Heads"`). Note: `party_invite_screen/NOTES.md` maps the board's player cards to "`PartyRow`". That is wrong: the
  cards are PartyScreen's `Grid.CardTemplate`.

---

## 5. Devices, scaling, input

### 5.1 PartyLayout (PL = `PartyController.PartyLayout`, pure; spec `Social/PartyLayout`)
- **`kind(device, viewH, tenFoot)`** (PL:25-33):
  - Touch: **Phone** if the gui is under `PhoneHeight = 500` pt tall, else **Tablet**;
  - ten-foot: **TV**;
  - else **Board**. A pad on a PC is Board.
- **Board:** the Figma board 1:1 in Scale units inside the 16:9 `Board` (FitWithinMaxSize); text and strokes refit to the
  board's scale (PS:895-911, `Step` PS:946-957).
- **TV:** the board at `TvScale = 0.92` (PL:23, PS:868-869).
- **Touch** (`touch(kind, W, H)` in points, PL:35-118); the template is re-laid out from these rects (PS:790-850):
  - **Phone:** side inset 8, top 50 (Roblox's buttons), party column 196, member cards 44-50 tall (clamped so four fit above
    BACK), BACK 96 × 46 with LEAVE beside it, no INVITE PLAYERS label, list fades 16 / 27 pt at its edges.
  - **Tablet:** inset 24, top 64, column 250, cards 56, BACK 130 × 46, LEAVE under the last member, the label stays.
  - **Both:** tabs 84 × 44, search fills the row, grid columns = ⌊(w + 10) / (minCard + 10)⌋ with `minCard` 210 (phone) /
    250 (tablet), cards 82 pt tall, 8 pt row gap; tag 24 pt tall, ≤ 176 wide; scroll thumb 4 pt.
- **Device source:** `PartyController device()` (PC:125-133), overridable by gui `ForceDevice` / `ForceTenFoot` / `PreviewSize`
  (PS:147, 782-788).
- **UI Scale setting:** `DisplaySettingsController.UiScaler` puts a `SettingsUiScale` on each part of every bound screen; a
  `Board` only shrinks (FinalSettings systems CHANGES; applies here, inferred).
- **Other layers on this screen:**
  - `PartyToast` uses the leaderboard's factor (PC 1.3, phone 2.0, TV 1.456).
  - The in-match FPS pill (`FpsCounter`, DisplayOrder 90) stays hidden in the lobby: `inLobby` = Deployed false or
    LobbyScreen shown (DSC:116-125).

### 5.2 Binds (who owns which key / button)

| CAS action · priority | When | Keys |
|---|---|---|
| `Inkwave.PartyScreen` · **3102** (PC:661-662) | while the party screen shows | Q / E / ButtonL1 / ButtonR1 = toggle tab; ButtonY = focus search (on-screen keyboard); ButtonB / Backspace = close options → release search → close screen |
| `Inkwave.PartyKeys` · **3045** (PC:640) | always in the lobby (not on match servers) | P open / close; J accept and N decline while an invite toast shows; ButtonY accepts only with the lobby clear (so on the party screen Y = search) |
| `Inkwave.Lobby` · 3050 (IR:33-40) | lobby | F / ButtonX Deploy, Backspace / B Back, Q / E / L1 / R1 tabs, R / ButtonY Skin, K / ButtonStart Settings. On the "Party" screen only **Settings** is allowed; the rest pass (IR:56-79) |
| GUI selection | pad | A = activate the focused card / member / tab / button (UiFx.Button, PS:129-138); D-pad through the card grid (`UiFx.LinkGrid`, PS:606-615), Roblox's spatial selection to tabs / search / party; first focus = the first card, else the search box, else BACK (PS:616-625); pad chips LB / RB on the tabs, Y on search, B on BACK (PS:602-605) |
| HudCorner · 3055 | while LobbyScreen's gui is enabled (inferred off under the party screen) | ButtonSelect (View) slides the players list; ButtonB closes the top bar |

**Free on the party screen** (inferred from the binds above):
- pad: ButtonX, L2, R2, L3, R3 (and Select while the lobby is hidden);
- keyboard: Enter, F (passes), R, T, U, Y, O, H, I, Z, X, C, V.

**Taken:** P, J, N, Q, E, Backspace, K, Esc (Roblox), `\` and `]` (admin), WASD and the arrows (reserved).

### 5.3 Device / platform per player
**Nothing gives another player's device.** Only the local client knows its own:
- `PartyController device()` (PC:125-133);
- `HudPolished.detect` (HP:439-458);
- InputController's `PreferredInput` rule.

The party payload, the Player attributes and the diagnostics report carry none (§2, 5e). Roblox exposes no other player's
platform to scripts (inferred), so a PC / console / phone icon for others needs a self-report (🔧).

---

## 6. Conflicts between the live code and the new board

1. **Opening tab:** the board shows **ALL** selected. Live opens on **FRIENDS** (PS:98; PartyUI D22 ★ "FRIENDS, as your frame
   shows"), and D22's "ALL when no friends are online" was never built.
2. **Tab look is inverted:** the board's selected tab is white and the idle tab dark. Live, the selected tab is near-black
   #0A0A0A with white text and the idle tab black at 65 % with grey text (PS:49-50). The order (ALL left, FRIENDS right) is the
   same.
3. **Leader marking:** the board has no crown; a device icon sits where the crown is. Live shows the crown on slot 1, even
   when solo (PS:634-652). Lobby `PartyRow` crowns follow the same leader.
4. **Empty slots:** the board shows 3 faded empty slots; live hides empty `Member2..4` (PS:638).
5. **Live parts the board doesn't draw:**
   - the count pill "n/4" (optional in the binder, PS:663-667);
   - the INVITE PLAYERS label;
   - BACK as a pill (the board has the X);
   - **LEAVE PARTY**;
   - **MAKE LEADER / REMOVE** (slide out of the member card);
   - the empty-list texts;
   - the INVITE SENT / JOINED! / DECLINED / NO ANSWER states;
   - the pad chips.

   Each needs a place in the new look, or a decision to drop it.
6. **Card button:** live, the whole card is the button with a slanted bottom-left tag carrying long, per-device copy. The
   board has a blue INVITE button at the bottom-right. Today's copy and colours live in `PartyModel.Copy` / `Colors` /
   `tag`, and `Social/PartyModel.spec` pins the words ("Click to invite to your party" … , PartyModel.spec:87-128).
7. **Grid geometry:** both have **3 columns** (no conflict in count), but the sizes differ:
   - live 400.3 × 111 cards at 414.65 × 136.5 from (629.1, 172.8), view 1230 × 793.5;
   - board ≈ 275 × 151 quads at 290.88 × 166.56 from (711.4, ≈ 300), running to y 1080.

   The PartyUI Figma drew 18 cards (6 rows), this board 15 (5, the last cut); both are placeholders for live data. The thumb
   track is hard-coded (PS:992-993). Touch grids assume 82 pt cards (PL:94-112).
8. **Layout width:** the board's content is a centred block (x ≈ 345-1595); live is full-width (party column x 40-502,
   list to 1880). The party column narrows from 461.7 to ≈ 336 px.
9. **Server Status on this screen:** the lobby's line is hidden while the party is open (Menu layer). The city is not built
   (🔧), and the version is the place-version integer, not "0.41".
10. **Ink:** the template has `InkFx = true` (I1 / I2 / I5 left-end splats). The 11-17 new-look plans removed ink (Weapons
    loadout: "no ink anywhere") but kept the OpenWipe (a wipe, not a splat). `InkFx = false` turns the party splats off
    (PS:153); `ScreenPolicy … OpenWipe = true` stays unless changed (SP:114).
11. **The X on every device vs your Gamemode Selector pick:** the selector's `CloseX` switch defaults to "Touch"
    (B / Backspace close on PC and pad; Select A Mode plan D3). The board draws the X for everyone; here the X *is* BACK, so
    there is no other on-screen close.
12. **The invite toast over the new layout:** PartyToast (DisplayOrder 61) draws over the party screen at its last lobby anchor
    (under the leaderboard, the right side) or, if never placed, top-right at (view.X − 40k, 140k), k = 1.3 · H / 1080
    (PT:302-359). That lands on the board's status row / X / right card column.
13. **Fonts:** the board uses Luckiest Guy (`Enum.Font.LuckiestGuy`) and Montserrat ExtraBold. Live is FredokaOne with
    `refit` using FredokaOne's ×1.155 (PS:895-911). Luckiest Guy needs its own factor (inferred).
14. **Avatar shape:** the board's avatars are 78.7 × 86.4 / 73 × 82.6 crops. Live headshots are square circles (UICorner 0.5,
    TP:171-177, 261-266).
15. **Specs that pin today's tree / words:**
    - `Audit/Lobby/PartyCards.spec` binds a copy of `StarterGui.UI.PartyScreen` and finds `Board.InviteColumn.Grid`
      (PartyCards.spec:44, 53, 76); it skips if the template is missing;
    - `Social/PartyModel.spec` (copy, lists, counts);
    - `Social/PartyLayout.spec`;
    - `Social/PartyClientR2.spec` (D7 / D17 / D26);
    - `UIKit/OpenWipe.spec` (PartyScreen in the wiped list, OpenWipe.spec:74);
    - `UIKit/UiScreens` and `Contracts` (27 screens).

    The Gamemode Selector swap shows the risk: a spec that finds the live gui by name runs on the new tree unless it is
    pointed at the parked copy (`gamemode_selector/build/specs/SWAP_IMPACT.md`).

---

## Not verified / inferred
- The template tree and art ids come from `template_party.lua` (11-08), not a live tree read. The dump is scripts only (its
  `tree.json` has no GUI descendants). Its header shows a 11-13 re-upload of the BACK art (TP:27).
- The tab staying put between opens, X / L2 / R2 / Enter being free on the party screen, HudCorner's View bind being off
  under it, UiScaler applying to the PartyScreen board, the letterbox cut, and Roblox not exposing other players' platforms:
  from code reading, not run.
- Board coordinates come from `party_invite_screen/work/geom.json` (built from the reference at × 0.96). The frame render
  `../source/figma_frame.png` agrees within about 10 px by eye. The board notes list a `Build Info` layer (another game's
  branch / server id lines). The Server Status row (Los Angeles · 62ms · 60 FPS · Version 0.41) is seen in the render at the
  top right, not in the notes' layer list.

## Sources
Unless noted: `reference/audit_cleanup/dead_code/dump/src/` (2026-11-14 02:36Z), StarterPlayerScripts.Client.… paths.

| Key | Script | File |
|---|---|---|
| PC | Controllers.PartyController | s2612422567_31050 |
| PS | .PartyController.PartyScreen | s1427682608_42192 |
| PM | .PartyController.PartyModel | s2076338749_10824 |
| PL | .PartyController.PartyLayout | s1792543623_4928 (= `party_ui/build/code/PartyLayout.lua`) |
| PR | .PartyController.PartyRow | s1197052624_6787 (= `party_ui/build/code/PartyRow.lua`) |
| PT | .PartyController.PartyToast (live 2406276730) | `audit_cleanup/audit-lobby-ui/after_r7/StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController.PartyToast.lua` |
| TP | the PartyScreen template builder | `reference/party_ui/build/code/template_party.lua` |
| SP / OW | Controllers.UiScreens.ScreenPolicy / .OpenWipe | s2929453656_12632 / s857187326_10754 |
| KEYS / NET / QC | Shared.Types.Keys / Shared.Types.Net / Shared.Config.QueueConfig | s2950668167_20514 / s3480977071_33335 / s721448806_31132 |
| LF / IR | Controllers.LobbyController.LobbyFlow / .InputRouting | s1317661359_19401 / s1160459010_4416 |
| HP / HC | LobbyController.Screens.LobbyScreen.HudPolished / .HudCorner | s2898045874_117133 / s2084974259_95626 |
| SS | UIController.MatchHud.Screens.GameplayHUDNew.ServerStatus | s991531194_18617 |
| GC / GS | Controllers.GamemodesController / .GamemodesSelector | s3192859517_47807 / s1049392008_79045 |
| PCore | ServerScriptService.Server.Services.PartyService.PartyCore | s1181115556_46115 |
| DSC / DC | Controllers.DisplaySettingsController / Controllers.DiagnosticsController | s226768887_9739 / s1501765384_8051 |
| specs | PartyModel / PartyCards / PartyLayout / PartyClientR2 / UiScreens / Contracts / OpenWipe .spec | s603593932_8230 / s1637382603_6164 / s885060219_5362 / s2024735223_18561 / s3053079892_18763 / s2367758726_25510 / s1215414067_12761 |
| — | live attributes (PartyController `RowStyle "Heads"`, `ToastOverMenus true`; PartyScreen gui attrs) | `audit_cleanup/dead_code/dump/extras.json` |
| — | the 11-08 plan, its decisions and build records | `reference/party_ui/PLAN.md` §8, `code_map/CODE_MAP.md`, `build/CHANGES.md`, `build/r2/**` |
| — | the board | `reference/party_invite_screen/NOTES.md`, `work/geom.json`; `reference/party_invite_plan/source/figma_frame.png` |
