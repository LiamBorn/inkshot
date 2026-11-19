# PartyUI in Roblox: look, motion, scaling and how the party works

2026-11-08 · plan only, nothing in the game has changed (this round).

**2026-11-08 (night): BUILT in the WIP place in Studio, not published.** Record: `build/CHANGES.md` (every change with
checksums, the switches, the checks, `build/rollback.lua`). What the build does differently from this plan, after the
review: D15 stayed off (your 11-02 row rule, `RowStyle`); the notification waited under other menus and during a search
(D11, `ToastOverMenus`); D4 / D5 / D13 in; D7's bubble and D26 not built; D8, D9, D10, D18, D19 waited for you.

**2026-11-08 (morning, round 2): every ★ pick is now built, still Studio only.** You said "Go with all the recommended picks": D7, D8, D9, D10, D15, D17, D18, D19 (server side), D26 and the first D11 are in, plus the §6 phone, tablet and TV layouts of the party screen, which the first build had left out (it only scaled the board). Record: `build/CHANGES.md` §7; rollback: `build/rollback_r2.lua` (one pick at a time: the switches at its top). The notification's other first-build departure stays: never during a search (accepting would cancel it).

**Figma** (Splatoon UI `6bTQxv11dp3IMSu63qjgwm` → InkShot page):
- **PartyUI** GROUP `1761:1812` (1920 × 1080 at −5461, 12956): `Background` (a lobby picture under 80 % black, 10 px #BFBFBF border, r 50), `Party Menu` `1761:2294` = `Party` (Header, Member Mamba), `Invite List` (INVITE PLAYERS label, ALL / FRIENDS tabs, search, 18 player cards, Scrollbar), `Back Button`; hidden `State: All Tab (Empty List)` `1761:2319`.
- It is your ink restyle of **Kart Party Invite** `1357:312` (rebuilt 10-27 from `reference/kart_ui/kart_ui.mov`); a copy `Party Menu` `1761:1623` sits at (−11962, 16746).
- Reused for the lobby around it: LobbyHUDNewPolished1 `1256:83` (PLAY `1727:38`, the party squares `1510:1357` / `1510:1363`, bar `1256:87`), **Leaderboard** `1443:69`, **Matching Bar** `1528:1946`.

**Motion reference:** no new recording came with this request. The recording PartyUI was rebuilt from (`reference/kart_ui/kart_ui.mov`, 82–97 s) shows that game's party screen in use; it is measured in §1.

**Code map:** `code_map/CODE_MAP.md`, a read-only survey of the live WIP place (2026-11-08). Its biggest finding: **the party rules already exist on the server** (`PartyService` + `PartyCore`: invite, accept, decline, leave, kick, promote, ready, a 60 s invite life, 4 players, leader migration), with remotes, validators and specs, **and no client at all**. This plan is mostly the client, plus a short list of server fixes (§4, §7).

**Videos** (`videos/`, 1920 × 1080 at 30 fps, rendered from `preview/` with the real Figma shapes and Roblox's FredokaOne):

| Video | What it shows |
|---|---|
| `tour.mp4` (22 s) | The lobby → the + next to PLAY → the OpenWipe → the open → hovering cards → inviting two friends → InkDasher accepts (picture-in-picture of their screen) → the other declines → ALL tab → scroll → search → BACK → your party in the row next to PLAY |
| `tour_halfspeed.mp4` (44 s) | the same at half speed |
| `invite.mp4` (18 s) | Getting invited: the notification under the leaderboard → ACCEPT → your row + a news line → a second invite declined → PLAY as a member → an invite that runs out |
| `party_queue.mp4` (13 s) | Leader and member side by side: PLAY → Gamemodes → JOIN → both Matching Bars at once → Match found → one teleport → the same team |
| `members.mp4` (14 s) | A full party: member options → REMOVE → MAKE LEADER (the crown hops) → LEAVE PARTY |
| `console.mp4` (19 s) | TV: D-pad to the +, A, the focus ring, A invites, LB / RB tabs, Y search (on-screen keyboard), ◀ to your party, B, an invite accepted with Y |
| `phone.mp4` (17 s) | Phone: tap +, the touch layout, tap to invite, swipe, tabs, BACK, the invite under the tucked leaderboard, tap ACCEPT |
| `scaling.mp4` (13 s) | PC 16:9, ultrawide 21:9, TV, tablet 4:3, phone 19.5:9 |

Every number in this plan is the value the videos use. Demo players (InkDasher, SquidKid_7…) and their blocky headshots are made up; the game shows real players and their Roblox headshots.

---

## 0. How the party works (your five asks, in one place)

1. **Open the party.** The **+** square next to PLAY (today it only says "Soon!"), or your headshot square; **P** on a keyboard (P only acts in matches today); on a pad, D-pad ▶ from PLAY to the + and **A**; a tap on touch. The OpenWipe plays, like every menu.
2. **Invite.** Two tabs, as in your frame:
   - **FRIENDS** (opens first): your Roblox friends **in this lobby server** first (invite to your party), then friends **in a match** (grey, phase 2), then friends **online elsewhere** (Roblox's own invite: "Click to invite them to the game").
   - **ALL**: everyone in this lobby server (friends first), the "random players".
   - **Search** filters either tab as you type.
   - Clicking a card's tag sends the invite: a green splat at the tag's left end, the tag turns green **INVITE SENT**, and a thin line drains for **60 s** (the server's invite life).
3. **The notification** (your ask 5) lands **under the leaderboard**, made of the leaderboard's own bars: a dark PARTY INVITE header with a countdown, a white bar with the inviter's headshot and "InkDasher invited you!", then green **ACCEPT** and red **DECLINE** bars. Keys: **J / N**, pad **Y** to accept, a tap on touch. It runs out after 60 s.
4. **Accepted**: the player's card leaves the grid and lands in your PARTY column (the count stamps 2/4), and their head pops into the row next to PLAY on both screens; the **leader wears the crown**. Declined: the tag turns red DECLINED for 1.4 s (grey NO ANSWER if it ran out).
5. **Queue together** (your ask 4): the leader presses PLAY → Gamemodes → a mode. **Everyone's Matching Bar drops at the same moment**, MATCH FOUND shows on every screen, and the whole party goes in **one teleport**, into **one match, on one team**. A member's PLAY shows a bubble: "Your party leader starts the match".
6. **After the match** the party comes back together and stays a party (a server fix, D9).
7. **Managing it**: the leader clicks a member for **MAKE LEADER / REMOVE**; anyone in someone else's party gets **LEAVE PARTY**. The crown passes to the oldest member if the leader leaves.

What already works on the server today, and what this plan adds, is in §4.

---

## 1. What the reference recording does (measured frame by frame)

`reference/kart_ui/kart_ui.mov`: 2940 × 1834, 59.5 fps, 102.4 s. The party screen is on screen from 81.1 to 96.9 s. Sheets: `source/frames/open_80.95-81.55s.jpg`, `friends_tab_85.45-86.15s.jpg`, `list_settle_86.0-87.4s.jpg`, `tabs_89.9-90.7s.jpg`, `close_96.6-97.3s.jpg`, overview `kart_party_80-98s.jpg`.

| Moment | What happens | Measured |
|---|---|---|
| Open (from the race-modes screen) | A hard cut; the panels fade in; the world behind is already blurred and darkened | ≈ 0.1 s fade (81.117 → 81.217 s); no slide, no scale |
| FRIENDS clicked | The tab colours swap; the list fills top to bottom | ≤ 70 ms (two frames at 30 fps) |
| Headshots | Black circles first; the pictures stream in | over ≈ 0.4 s (85.72 → 86.1 s) |
| Mouse wheel | Rows jump about one card per tick | ≈ 1 row per tick, 3 ticks in ≈ 0.2 s, no easing |
| ALL ↔ FRIENDS | The list swaps at once (ALL is empty in the video) | one frame |
| BACK | A hard cut back to the race modes | one frame (96.93 → 96.97 s) |
| Hover | Cards don't react; BACK lightens a little | — |

**It never slides, scales, bounces or staggers anything.** It is content first and instant. So the plan keeps that speed (every tween ≤ 0.3 s, the whole list ready ≈ 0.5 s after the wipe) and adds your game's own motion on top: the OpenWipe, small lifts, a row-by-row cascade and left-end ink splats.

---

## 2. Your earlier picks this plan keeps

- **10-13 / 11-06**: opening a menu plays the SPAWN splat wipe (`UiScreens.OpenWipe`), at Speed 3 / Hold 0.1 since 11-06; **Back plays no wipe**.
- **11-02**: "the row next to SPAWN is the PARTY only: headshot + '+'", limited to 2 squares. The plan's D15 filled that row with your party's heads (up to 4); that reverses your rule (see below), so the build keeps the row exactly as it is.
- **11-04**: button splats sit at the bar's **left end**, come **only on a click**, in the **button's own colour** (BACK red, INVITE SENT / ACCEPT green, DECLINE / REMOVE / LEAVE red, MAKE LEADER white).
- **11-04**: hide actions until usable: the invite tags hide while the party is full, LEAVE PARTY appears only in someone else's party, the + hides at 4/4.
- **11-06** (PLAY): keep Figma's colours in hover states and add motion instead. Cards lift; tags never recolour on hover.
- **10-05**: friends on one team. The live MatchFormer already seats a party on one team.
- **11-06 / 11-07**: real players first (Duels wait 12 s; a party alone waits too), arcade cards join ongoing matches.
- **11-03 → 11-05** lobby sizes: PlayersSize 1.3, PlayersTextSize 1.2, phones ×2 starting tucked, TV 1.456. The notification uses the same sizes, so it matches the list it sits under.
- **10-11**: the quest banner's glow was removed; the notification has no glow either.
- **10-12**: Reduce Motion is ignored game-wide; nothing here checks it.
- **11-02** FinalSettings: the Account page (with the hidden Party Invites row) was dropped. The plan doesn't bring that page back; D18 proposes where the setting goes.

**Reversals of your picks:** one, caught in the 2026-11-08 review. D15 (every member's head in the row next to PLAY)
would reverse your 11-02 "limited to 2 … this represents a party". The first build kept your rule; on **2026-11-08 (round 2) your
"Go with all the recommended picks" turned D15 on** (`PartyController` attribute `RowStyle = "Heads"`); `RowStyle = "Two"` is your
11-02 row again. (D11's change is to my own pick, not yours:
the notification now waits under other menus, because over them it would cover their top-right buttons;
`ToastOverMenus = true` brought the first D11 back in round 2.)

---

## 3. How it will look in Roblox

- **The importer** (`figma-roblox-ui-import --board`, frame `1761:1812`):
  - Fredoka → FredokaOne at 1.155 × the Figma size, with **FitLine**: a label that would spill past its Figma box shrinks to fit (INVITE PLAYERS, FRIENDS, DECLINE in the preview).
  - The rough-edged panels (PARTY header, the count pill, the INVITE PLAYERS label, both tabs, search, BACK) are uploaded **white** pictures tinted with ImageColor3. Tabs swap tint; the touch layout 9-slices them.
  - Cards are Frames #3A3F40 at transparency 0.28; invite tags one slanted white picture, tinted, with a 3 px timer bar inside.
  - Headshots: ImageLabel `rbxthumb://type=AvatarHeadShot&id=<id>&w=150&h=150` (the game's standard), UICorner 0.5, a 2.6 px UIStroke at 70 % black.
  - Text with Figma's drop shadow (names: 0 / 1.96 px, 85 % black) becomes a Shadow + Text pair, as the lobby does.
- **The Background layer** is a picture of another game's lobby under 80 % black, with a grey rounded border. In Roblox the live lobby stays behind: a full-screen `Scrim` Frame (#000, transparency 0.2) plus a Lighting `BlurEffect` 0 → 12 (E1). The grey border is left out (D1).
- **Screen tree:**

```
PartyScreen  (ScreenGui · Menu layer, Order −3 → DisplayOrder 37 · IgnoreGuiInset · ScreenInsets DeviceSafeInsets · OpenWipe · FreeCursor)
├ Scrim                         full screen, #000, 0.2
└ Board                         1920 × 1080, AnchorPoint 0.5 / 0.5, UIScale = min(W/1920, H/1080) (TV × 0.92; touch re-flows, §6)
  ├ PartyColumn
  │ ├ Header      { Panel (rough, #0A0A0A, 0.05), Title "PARTY", Count { Pill (rough, white), Label "n/4" } }
  │ ├ Member1..4  { Card, Avatar, Crown (#FFD21F), Name, Username, Options { MakeLeader, Remove } }  107.9 px apart
  │ ├ LeaveBtn    (rough, #FF3D5E) — hidden until you're in someone else's party
  │ └ BackBtn     { Panel (rough, #FF3D5E), Label "BACK" }
  └ InviteColumn
    ├ Label       { Panel (rough, white), Text "INVITE PLAYERS" }
    ├ Tabs        { All, Friends } each { Panel (rough), Label }
    ├ Search      { Panel, Icon, Box (TextBox), Caret, Clear }
    ├ Grid        ScrollingFrame 1230 × 793.5 (3 columns, 414.65 × 136.5 px pitch), template Card { Bg, Avatar, Name, Username, Tag { Shape, Label, Timer } }
    ├ Scrollbar   10.4 px, #0A0A0A 0.2, UICorner (thumb only, as in Figma)
    └ Empty       "Nobody else is in this lobby yet" / "No players match …"

LobbyScreen (live) changes
└ Screen.Party   Me + Member2..4 (clones of Me) + InviteBtn (hidden at 4/4), each square with a Crown
PartyToast       (code-built ScreenGui, DisplayOrder 61, D11) → Invite { Header, Body, Accept, Decline } + News line
```

**Copy fixes** (Figma placeholder → in game):

| Figma | Becomes | Why |
|---|---|---|
| "Mamba" / "@MB_Mamba" + crown | each member's DisplayName / @Name; the crown only on the leader | live data |
| The 18 cards (names and headshots from another game's screenshot) | FRIENDS = your Roblox friends, ALL = this lobby server | real players |
| "Click to invite them to the game" on every card | players **here**: "Click to invite to your party"; friends **elsewhere** keep yours: "Click to invite them to the game" (Roblox's invite). Touch "Tap to invite", pad "Ⓐ INVITE" | the same words would be wrong for someone already in the game (D21) |
| "1/4" | the live count (`QueueConfig.Party.MaxSize` 4) | live |
| Headshot ellipses 75.8 × 73.1 | 74 × 74 circles | headshots are square |
| Hidden "State: All Tab (Empty List)" | ALL empty: "Nobody else is in this lobby yet"; FRIENDS empty: "None of your friends are online" + an INVITE FRIENDS button (Roblox's picker) | empty states |

---

## 4. Every element → the game

✅ live · 🆕 small client work · 🔧 a server change (★ decisions in §8)

| Element | Game field / system | Status |
|---|---|---|
| PARTY column: members, leader, count | `PartyUpdated` s2c `{ PartyId, LeaderUserId, Members = { UserId, DisplayName, Ready }, PendingInviteFrom }` | ✅ server · 🆕 client (no PartyController exists) |
| A card's tag → invite | `RequestPartyAction { Action = "Invite", TargetUserId }`; inviting while solo creates your party | ✅ (leader only today: D4 lets every member invite) |
| INVITE SENT line | `QueueConfig.Party.InviteTtl` = 60 s | ✅ |
| Invite limits | 5 s per pair, 8 pending per party, 5 per target, a 5-burst then 0.2 / s | ✅ |
| DECLINED / NO ANSWER on the tag | the server sends no reasons (a refusal only resyncs) | 🔧 small: `SentInvites` + last answers in `PartyUpdated` (`PartyCore.BuildUpdate`, `Types.Net`) |
| The notification | `PendingInviteFrom` (newest only; `PendingInvites` is typed but never filled) | ✅ · 🔧 small: fill `PendingInvites` (D13) |
| ACCEPT / DECLINE | `Accept` (leaves your old party first) / `Decline` | ✅ |
| MAKE LEADER / REMOVE / LEAVE | `Promote` / `Kick` (leader only) / `Leave` | ✅ |
| Leader leaves or disconnects | leadership passes to the oldest member; 60 s reconnect grace (this server) | ✅ |
| FRIENDS tab | `LocalPlayer:GetFriendsOnline(200)` (client only) + `IsFriendsWith` | 🆕 |
| Friends elsewhere | `SocialService:PromptGameInvite(player, ExperienceInviteOptions { InviteUser, LaunchData = PartyId })`; on arrival the server reads `GetJoinData().LaunchData` and sends the party invite | 🆕 + 🔧 tiny (D19) |
| "IN A MATCH" on friends | needs cross-server presence (nothing today) | 🔧 phase 2 (D23) |
| ALL tab | `Players:GetPlayers()` minus you and your party, friends first | 🆕 |
| Search | client filter on DisplayName / Name | 🆕 |
| The row next to PLAY | `LobbyScreen.Screen.Party` (Me + InviteBtn; your headshot only) | 🆕: member squares, crowns, + opens the party (today `soon(inviteButton, "Party")`, HudPolished L1480) |
| Queue as a party | the leader's `RequestJoinQueue` queues everyone (`QueueCore.Join`) | ✅, but `RequireReadyToQueue = true` refuses it without a Ready UI → 🔧 one value (D5) |
| Party size per mode | Duels = team size (1v1 refuses parties), TDM / CTF 4, **FFA 1** | ✅ · 🔧 one value + a spec pin for FFA (D8) |
| One team | `MatchFormer` never splits a group; `TeamAssignments` | ✅ |
| Drop-in into a running TDM / CTF | ⚠ each joiner is balanced alone (`TeamId = 0`), so a party can split; the arcade vote's next match too | 🔧 (D10) |
| Teleport together | one `TeleportAsync` per lobby server per match | ✅ |
| Members' Matching Bar | QueueStatus reaches every member; party reason texts (LEADER ONLY, PARTY TOO BIG, PARTY BUSY…) exist | ✅ (not yet seen live with 2 players) |
| Cancel | any member's ✖ cancels the party's search | ✅ (D6 keeps it) |
| Back to the lobby together | only the automatic end trip goes together, to any lobby server; QUIT / LOBBY / L go one by one | ⚠ |
| The party after a match | dissolves: it lived in the old lobby server's memory | 🔧 (D9) |
| Invite privacy | no setting | 🔧 small (D18) |
| Keys | P (lobby), J / N, pad Y (free: code map §7.2) | 🆕 |
| Screen registration | 26th screen at DisplayOrder 37 (Menu −3); specs pin 25 | 🆕 + spec edits |

---

## 5. Motion: every tween

**Pace rule:** every tween ≤ 0.3 s (the ink has its own pace); the whole screen is ready ≈ 0.5 s after the OpenWipe's reveal (the wipe itself ≈ 0.8 s at Speed 3); closing takes 0.25 s with no wipe. Easing vocabulary: Cubic Out for arrivals, Quad for hover / scroll, Back Out only for small pops, Cubic In for exits.

| # | Moment | What moves | TweenInfo (time, style, direction, delay) |
|---|---|---|---|
| M1 | Open (at `OnReveal`, after the OpenWipe: cover 0.28 s, hold 0.1 s, hole 0.4 s) | PARTY header from x −24 px; member cards the same, 40 ms apart; BACK from y +16; INVITE PLAYERS from y −10; tabs 70 / 100 ms; search 130 ms; cards row by row from y +14 and UIScale 0.97; headshots fade in after their card; scrollbar | fades 0.16 s Linear; moves 0.22 s Cubic Out (header 0, members 40 + 40·i ms, BACK 100 ms); label 0.2 s Cubic Out at 40 ms; cards 0.2 s Cubic Out at 150 + 30·row + 15·column ms (fade 0.14 s); headshots 0.12 s Linear, 180–420 ms after their card; scrollbar 0.15 s at 300 ms |
| M2 | Tab switch (ALL ↔ FRIENDS) | tab tints swap; the pressed tab pops; old cards out; the new list cascades; scroll to top | tints 0.1 s Linear; UIScale 0.94 → 1, 0.16 s Back Out; out 0.09 s Quad In (fade + UIScale 0.98); in from 60 ms, rows 25 ms apart, columns 12 ms, 0.18 s Cubic Out (fade 0.13 s); scroll 0.15 s Quad Out |
| M3 | Search (each keystroke) | non-matching cards leave; the rest glide to their new slots; returning cards fade in; empty text; the ✖ | leave 0.1 s Quad In (fade + UIScale 0.96); glide 0.18 s Cubic Out; return 0.15 s Cubic Out; "No players match …" 0.15 s; ✖ pops 0.16 s Back Out; caret blinks every 0.53 s |
| M4 | Hover (PC) / focus (pad) | the card lifts 3 px and grows 2 %; its tag slides 4 px right; no colour change | 0.12 s Quad Out (leave 0.1 s) |
| M5 | Invite | card press; I1 splat; the tag turns green **INVITE SENT**; its 3 px line drains | UIScale 0.97 (0.06 s Quad Out) → 1.02 (0.14 s Back Out); label out 0.06 s / in 0.1 s; line fades in 0.1 s, then Size X 1 → 0 over 60 s Linear |
| M6 | The answer | accepted: "JOINED!" 0.25 s, then the card leaves the grid and the cards after it close the gap; declined: red DECLINED; no answer: grey NO ANSWER | leave: fade 0.2 s Quad In, x −160 px + UIScale 0.9, 0.22 s Cubic In; close the gap 0.22 s Cubic Out at 80 ms; red / grey hold 1.4 s, then back |
| M7 | A member arrives | the new member card slides into the next slot; the count stamps | x +60 → 0 (from the grid) or −24 → 0, 0.26 s Cubic Out, fade 0.14 s; count UIScale 1.15 → 1, 0.22 s Back Out; at 4/4 the tags fade out 0.15 s |
| M8 | A member leaves / is removed | the card leaves left; the cards below move up; count stamp | x −30, 0.2 s Cubic In (fade 0.2 s Quad In); move up 0.22 s Cubic Out at 120 ms; tags back 0.15 s when < 4 |
| M9 | Member options (leader) | MAKE LEADER (white) + REMOVE (red) slide out of the card's right end | fade 0.14 s + x +10 → 0, 0.16 s Cubic Out, 30 ms apart; close 0.1 s |
| M10 | New leader | the old crown shrinks away, the new one pops; names make room | old UIScale → 0, 0.15 s Quad In; new 0 → 1, 0.25 s Back Out at 150 ms; names 0.16 s Cubic Out |
| M11 | LEAVE PARTY appears | pops in under your party (beside BACK on phones) | UIScale 0 → 1, 0.28 s Back Out, fade 0.12 s; hides 0.16 s Cubic In |
| M12 | Scroll | wheel tick = one row (136.5 px); a drag is 1 : 1 then glides; the thumb follows (length = view² / content, ≥ 40 px) | tick 0.15 s Quad Out; glide 0.42 s Quad Out |
| M13 | BACK | press + I2; then everything fades out (party column drifts −16 px, invite column +8 px); scrim and blur go; the lobby HUD returns | UIScale 0.93 (0.06 s) → 1 (0.14 s Back Out); fade 0.16 s Cubic In at 90 ms; scrim / blur 0.15 s; lobby HUD 0.15 s; no wipe |
| M14 | The row next to PLAY | a new head pops in; the + glides one slot right; a leaving head shrinks and the rest close up; at 4/4 the + shrinks away; the crown pops on the leader once the party has 2+ | UIScale 0 → 1, 0.28 s Back Out; + 0.2 s Cubic Out; leave 0.16 s Cubic In, close 0.2 s Cubic Out at 120 ms; crown 0.25 s Back Out |
| M15 | The invite notification | header, body and buttons slide in from the right edge, then a small punch; the countdown and line; hover; press; leave; expire | in: +440 px → 0, 0.26 s Cubic Out, 40 ms apart (fade 0.12 s), then UIScale 1.04 (0.09 s Quad Out) → 1 (0.12 s); line drains 60 s Linear; the number counts down each second, its last 5 s red #FF3D5E with a 1.18 → 1 tick (0.16 s); hover UIScale 1.04, y −2 px (0.12 s Quad Out); press 0.93 → 1.06 → 1 (0.06 / 0.1 / 0.1 s) + I3 / I4, then 0.38 s later the bars slide out +440 px, 0.2 s Cubic In, 30 ms apart (buttons first); expire: fade + x +60 px, 0.25 s Cubic In |
| M15b | It follows the list | sits 16 design px under the list's last row; glides when the list grows, shrinks, tucks, or a top-bar name pill pushes the list down | 0.2 s Cubic Out |
| M16 | Party news line (one bar, 3 s) | "You joined InkDasher's party", "SquidKid_7 left", "You're the leader now", "Invite sent", errors | in +440 px → 0, 0.22 s Cubic Out; hold 3 s; out 0.2 s Cubic In |
| M17 | The party's Matching Bar | your bar's own motion, on every member's screen at once (one QueueStatus); MATCH FOUND turns the ✖ into the ✓ everywhere; a small "PARTY · 3 PLAYERS" line under the bar (D26) | lands 0.26 s Cubic Out; ✖ spins 180° + shrinks 0.22 s Cubic In; ✓ 0.26 s Back Out at 120 ms |
| M18 | A member presses PLAY | PLAY's own press pop; a bubble "Your party leader starts the match" (the SoonBubble look) | pop 0.93 → 1.06 → 1 (0.26 s); bubble fade 0.12 s + UIScale 0.8 → 1, 0.18 s Back Out; holds 1.9 s; out 0.15 s |
| M19 | Pad focus ring | a 3 px white ring with a 2 px dark edge around the focused card / tab / search / BACK / member | glides 0.12 s Quad Out; first focus fades in 0.12 s |

**The Luau shape:** one `PartyMotion` module holds this table as data (`PartyMotion.M1 = { Header = { 0.22, "Cubic", "Out", 0 }, … }`), read by the binder through one helper:

```lua
local function tween(obj, ms, style, dir, goal, delayMs)
    local info = TweenInfo.new(ms / 1000, Enum.EasingStyle[style], Enum.EasingDirection[dir], 0, false, (delayMs or 0) / 1000)
    local t = TweenService:Create(obj, info, goal); t:Play(); return t
end
```

Cards fade through each descendant's own transparency (a `fadeTree` helper, as FinalSettings does). There are no CanvasGroups, so text stays crisp. Grid cards are pooled: one template, clones reused when a tab or search changes.

### 5a. Ink (the game's InkSplat art, splat1–5, tinted)

Every splat follows your 11-04 rule: at the bar's left end (about 10 % of its height in, mid-height, 1.45 × the bar's height), behind the button, only on a click, in the button's colour. It lands in 0.12 s (UIScale 0.35 → 1 Back Out, fade 0.05 s), holds 0.35 s and dries in 0.42 s (fade + UIScale 0.9, Quad In).

| # | When | Splat |
|---|---|---|
| I1 | A tag is clicked (invite) | green #49F365 (the colour the tag turns) |
| I2 | BACK | red #FF3D5E |
| I3 | ACCEPT on the notification | green #49F365 |
| I4 | DECLINE | red #FF3D5E |
| I5 | MAKE LEADER / REMOVE / LEAVE PARTY | white / red / red |

No splat on the tabs (D20) and none on hover or focus (your 11-04 rule).

### 5b. Effects

| # | Effect | Roblox |
|---|---|---|
| E1 | The world behind blurs while the party is open (the reference does this) | `Lighting.BlurEffect` Size 0 → 12, 0.15 s Quad Out with M1, back with M13; the 3D view only, so the GUI stays sharp |
| E2 | The invite timer lines (tag + notification) | a 3 px Frame inside the shape, Size X 1 → 0 Linear over the invite's life |
| E3 | Headshots stream in | each fades 0.12 s once its rbxthumb image has loaded (`ContentProvider:PreloadAsync` per page) |
| E4 | The countdown's last 5 s | red #FF3D5E, a 1.18 → 1 tick each second |

**Left out on purpose:** no idle loops, no bounce on the whole screen, no glow (10-11 rule), no ink on hover / focus, nothing that waits on the player (the reference is instant, and so is every input here). Sounds: the screen uses the menu open / close sounds every menu uses (ScreenPolicy). The notification arrives silently for now (D27).

---

## 6. Scaling: PC, console, tablet and phone

**The board rule:** the 1920 × 1080 board, AnchorPoint 0.5 / 0.5, UIScale = min(W / 1920, H / 1080). The scrim and blur fill the whole screen, so a wider screen never shows bars.

| Device | Layout | What changes |
|---|---|---|
| PC 16:9 | the Figma board 1 : 1 | 3 columns × 6 rows of cards in view; tag text 10.6 px; P opens, Q / E switch tabs, Backspace closes |
| Ultrawide 21:9 / 32:9 | the board centred | the scrim fills the sides |
| PC 4:3 / 16:10 | the board fits the width | — |
| TV / console | the board × 0.92 inside the title-safe area | glyphs: LB / RB on the tabs, Y on search, B on BACK, "Ⓐ INVITE" on every tag (13 px); the focus ring (M19) |
| Tablet (touch, ≥ 500 pt tall) | the touch layout | party column 250 pt; tabs 84 × 44 pt; search fills the row; the INVITE PLAYERS label stays; 2 columns of 353 × 82 pt cards; tag text 14.5 pt "Tap to invite" |
| Phone (touch, < 500 pt tall) | the touch layout | party column 196 pt with 50 pt member cards; LEAVE beside BACK; no INVITE PLAYERS label; 2 columns of 264 × 82 pt cards; the list fades at its edges; top inset 50 pt (Roblox's buttons), sides 48 pt (the notch) |

**Everything around it:**
- **The notification** uses the leaderboard's factor: PC 1.3, tablet 1.3, **phone 2.0** (the list starts tucked, so it sits under the ▶), TV 1.456 inside 5 % insets. It is always right-aligned like the list and 16 design px under its last row (M15b).
- **The party row** grows from its left edge beside PLAY: PartySize 1.25 on PC; phones ×1.5 (27 pt squares with 44 pt touch areas). Four heads + the + still fit on a 19.5:9 phone (checked in `phone.mp4`).
- Every touch target is ≥ 44 pt (cards 263 × 82 pt, tabs 84 × 44 pt, BACK 96 × 46 pt, the notification's buttons get invisible 44 pt touch areas), and every text is ≥ 14 pt on phones.

**Gamepad graph:**
- **Lobby:** PLAY ▶ the party + (live link) → **A** opens the party. **Y** accepts a notification anywhere on the lobby's main screen (free there). X is Deploy in the lobby, so DECLINE has no button: the notification joins the selection graph (gear ▼ ACCEPT ▶ DECLINE), or it runs out.
- **Party screen:**
  - Focus opens on the first card of the open tab (the search when the list is empty).
  - The D-pad moves through the 3-column grid. ◀ from column 1 → your party (your card first). ▲ from row 1 → the tabs and search.
  - **LB / RB** switch tabs (Q / E on a keyboard, like the lobby's tabs). **Y** opens the search with Roblox's on-screen keyboard.
  - **A** on a card invites; on a member card (leader) it opens MAKE LEADER / REMOVE.
  - **B** closes options or search first, then the screen.
- **Touch:** press feedback on touch-down (UIScale 0.97); no hover lift; swiping scrolls (Roblox's ScrollingFrame).

---

## 7. Building it (when you say go)

1. **Import** `1761:1812` with `figma-roblox-ui-import --board` into `Drafts.PartyScreen_Import`. Rough panels become white tinted pictures; cards, tags and member cards become templates; text gets FitLine. Check the 11 sizes.
2. **PartyController** (new: LobbyController is at 199 of 200 locals):
   - listens to `PartyUpdated` and fires `RequestPartyAction`;
   - holds the party state;
   - feeds the screen, the lobby row, the notification and the news lines.
3. **PartyScreen binder + `PartyMotion`** (§5 as data); register the screen (`Keys.UiScreens`, ScreenPolicy Menu −3 → 37, OpenWipe) and a `LobbyFlow` name.
4. **The lobby:**
   - the + opens the party (instead of SoonBubble);
   - member squares and crowns (template + HudPolished);
   - the member's PLAY bubble (SoonBubble with its own text);
   - P / J / N keys and pad Y.
5. **PartyToast** (code-built ScreenGui, DisplayOrder 61): the invite and news lines, anchored to HudCorner's list bottom.
6. **Server switches and fixes** (each behind its own config value, ★ in §8):
   - `QueueConfig.Party.MembersCanInvite = true` (D4) and `RequireReadyToQueue = false` (D5);
   - FFA `MaxPartySize 4` (D8) + the Social/Structure pin;
   - `PartyCore.BuildUpdate` fills `PendingInvites` and sends `SentInvites` / answers;
   - drop-ins keep a party on one team (`OpenMatches.placeLate`, `ensureInMatch`, `nextTeams`; D10);
   - **the party survives a match** (D9): the match record carries the party; the return trip carries `Party = { Id, Leader, Members }`; the lobby re-forms it on arrival; a member who leaves early drops out with a news line;
   - the invite privacy row (D18);
   - Roblox's invite with LaunchData (D19);
   - `RequestPartyAction` in `SecurityConfig.Actions.Ignore.Allowed`, so an "Ignored" player can still leave or decline.
7. **Specs:**
   - UiScreens 25 → 26 + DisplayOrder 37; Contracts screens 25 → 26; OpenWipe + PartyScreen;
   - new Party specs (layout at 11 sizes, tag states, hide-until-usable, the notification's anchor and queue, the controller's payload → UI);
   - Social specs for the changed config;
   - an OpenMatches party drop-in spec.
8. **Go live** with `roblox-ui-go-live`: swap / rollback scripts; full suite; a Studio playtest (devices, pad emulation, two fake members); your Player (Reduce Motion on: nothing changes).
9. **A published two-account test** is the only real check for parties: invite, queue together, the same team, back together. Studio's mock trip keeps everyone in one server, so it can't show the live behaviour (code map, risk 1).

---

## 8. Decisions (★ = recommended; the videos show the ★ choices)

| # | Question | ★ Recommendation | Other options |
|---|---|---|---|
| D1 | Figma's Background (another game's picture, grey rounded border) | ★ the live lobby behind an 80 % scrim + blur; the border left out (it reads as a device bezel) | keep the border as a 10 px inset frame |
| D2 | How it opens | ★ your OpenWipe (10-13, Speed 3) + the ≈ 0.5 s cascade | the reference's 0.1 s fade with no wipe (reverses 10-13 for this screen) |
| D3 | Blur behind | ★ BlurEffect 12 (the reference blurs) | none (your frame only darkens) |
| D4 | Who can invite | ★ every member (`MembersCanInvite = true`): "invite friends & random players" is for everyone | the leader only (live today) · **built 11-08:** in (`MembersCanInvite = true`) |
| D5 | Ready check before queueing | ★ none: the leader's queue pulls everyone in (`RequireReadyToQueue = false`), as you asked | a READY toggle on members' screens · **built 11-08:** in (`RequireReadyToQueue = false`) |
| D6 | Who can cancel a search | ★ anyone (live) | the leader only |
| D7 | A member's PLAY | ★ a bubble "Your party leader starts the match" | PLAY hidden for members · PLAY reads READY · **built 11-08 (round 2):** in: the bubble; Gamemodes stays shut for a member |
| D8 | FFA with a party | ★ allowed: the same match, everyone for themselves | solo only (live: PARTY TOO BIG) · **built 11-08 (round 2):** in (`FFA_PARTY_SIZE = 4`) |
| D9 | The party after a match | ★ comes back together and re-forms (🔧) | dissolves (live) · **built 11-08 (round 2):** in (`Party.KeepAfterMatch`): the match record carries the party, the leader's trip home takes the party, the lobby re-forms it; a member leaving alone drops out. Needs a published two-account check |
| D10 | Drop-ins that split a party | ★ fix: a party drops in on one team | leave it · **built 11-08 (round 2):** in (`Matchmaking.PartyDropInTogether`), also the arcade vote's next match. Needs a published two-account check |
| D11 | Where the notification lives | ★ a code-built ScreenGui (DisplayOrder 61): it shows over menus too, so no invite is missed | inside LobbyScreen like the gift toast (hidden under menus, shown when you return) · **built 11-08 (round 2):** code-built ScreenGui 61, `ToastOverMenus = true`: over every lobby menu again; never during a search (accepting would cancel it) |
| D12 | Its look | ★ the leaderboard's own bars: a dark header, a white body (the you-row), a green ACCEPT and a red DECLINE (your CLAIM / BACK colours) | all dark · the gift toast's purple style |
| D13 | Several invites at once | ★ one at a time, queued (fill `PendingInvites`) | stack up to 2 · **built 11-08:** in (`PendingInvites` filled; the next invite keeps its time left) |
| D14 | Invite life | ★ 60 s (live `InviteTtl`) | 30 s |
| D15 | The row next to PLAY | ★ every member's head (you first) + the + (hidden at 4/4); the crown on the leader | keep 2 squares: the leader's head + the + · **built 11-08 (round 2):** ON at your word ("Go with all the recommended picks"): `RowStyle = "Heads"`; `"Two"` = your 11-02 row |
| D16 | Keyboard key | ★ P in the lobby (P only acts in matches) | O · U |
| D17 | Pad | ★ Y accepts; DECLINE by D-pad (X is Deploy) | hold B to decline · **built 11-08 (round 2):** in: gear ▼ ACCEPT ▶ DECLINE through the pad's selection; Y still accepts; B never declines |
| D18 | Invite privacy | ★ Settings › General "Party invites: Everyone / Friends / Nobody", default Everyone | a toggle inside the party screen · none · **built 11-08 (round 2):** in: Settings › GENERAL "PARTY INVITES", enforced by the server (`Party.InvitePrivacy`) |
| D19 | Friends who aren't in this server | ★ phase 1: Roblox's invite (LaunchData brings them into your party on arrival); phase 2: in-game cross-server invites | phase 2 now · **built 11-08 (round 2):** in: the server seats them on arrival when your Roblox invite is on record (`Party.GameInviteTtl`), if Roblox puts them in your server |
| D20 | Ink on tabs | ★ none (a near-black splat vanishes on the 80 % scrim) | a white splat at the selected tab's left end |
| D21 | Tag text | ★ "Click to invite to your party" for players here; your "Click to invite them to the game" for friends elsewhere | your text on every card |
| D22 | Opening tab | ★ FRIENDS (as your frame shows), ALL when no friends are online | always FRIENDS · always ALL |
| D23 | Grey "IN A MATCH" on friends | ★ phase 2 (needs presence) | never |
| D24 | What a card shows | ★ name + @username (your frame) | + their Title · + wins |
| D25 | Member options | ★ MAKE LEADER + REMOVE slide out of the card | a pop-up menu |
| D26 | A "PARTY · 3 PLAYERS" line under the Matching Bar | ★ yes, small, behind a switch (`PartyLine`) | none (the row next to PLAY already shows it) · **built 11-08 (round 2):** in (`PartyLine`, under the Matching Bar) |
| D27 | A sound for the notification | ★ none for now | a soft pop |

---

## 9. Files

| Path | What |
|---|---|
| `source/partyui_figma.png` | the Figma render of `1761:1812` |
| `source/frames/` | the Kart recording's sheets (overview + five moments) |
| `code_map/CODE_MAP.md` | the read-only survey of the live code |
| `preview/partyui.js` | kit helpers, the Figma shapes (SVG paths), avatars, people, ink, device frames |
| `preview/lobby.js` | today's lobby + the party row (M14), the notification (M15), news (M16), Matching Bar (M17), PLAY bubble (M18) |
| `preview/screen.js` | the PartyUI screen, the OpenWipe, M1–M13, M19 |
| `preview/demos.js` | the videos' scripts + the page stills |
| `preview/art/` | lobby parts (from `lobby_hud_polished`), the Matching Bar exports, the InkSplat splats |
| `kit/`, `tools/render_videos.sh` | the preview kit and the renderer |
| `videos/` | the videos + posters |
| `page/index.html`, `page/stills/` | the plan page |

**Recorder ports:** 9361 (videos) / 9362 (stills, frame checks).
