# Map Voting (InkShot) — BUILT + LIVE in WIP (2026-10-22; real map pictures + on-screen playtest 2026-10-23)

The request: "Replace the images with the actual pics of the map 1. Import the from figma to studio 2. Make sure
everything is scaled for all devices (Mobile, Console, and PC) 3. Look at the plan and build it", for `../PLAN.md`
(D1–D23, every ★ pick chosen 10-22). One lead + four helpers (mv-screen, mv-server, mv-flow, mv-match) sharing the WIP
Studio under `CONTRACT.md`. Each helper's own record: `mv-*/CHANGES.md` (exact before / after sources, checksums).

## What is live

- `StarterGui.UI.MapVotingScreen` is now the Figma **MapVoting** design (Splatoon UI › InkShot `1259:419`), built by
  `lead/template_v2.lua` + `lead/template_patch.lua`; gui attribute `Version = "InkShotVote"`. The previous screen is
  parked as `StarterGui.UI.Drafts.MapVotingScreen_Group333` (`Figma = "Group 333 (326:6290)"`). Name and screen count
  unchanged. The raw import stays in `Drafts.MapVotingScreen_Import` (`../../map_voting_figma_export/README.md`).
- The dispatcher `MatchHud.Screens.MapVotingScreen` binds V2 on this tree (`Screen.Board.Cards.Card1.Clip.Picture` +
  Version) and V1 (today's binder, renamed `MapVotingScreenV1`, unchanged) on the parked one.
- Card pictures come from `ReplicatedStorage.Shared.Config.MapPictures` (`MapPictures.For(mapId, modeId)`, per map and
  mode, else the map's Default); a map without an entry shows the card's own gradient (no wrong picture).

| Decision | Built |
|---|---|
| D1 vote on arcade match servers too | `MatchmakingService.MatchVote` + `MatchPlaceReceiver`: after the show (Results = show 20.35 s + vote 10 s), the winner's mode + map start on the same server; humans kept, bots refilled; Duels unchanged. Switch `QueueConfig.Arcade.NextMatchVote` |
| D2 one card per mode | `RotationRules.PickModeOptions`; options `{ Id = "<MapId>:<ModeId>", MapId, ModeId, Replay, … }`; the winner sets map + mode (`WinnerOptionId`, `WinnerMapId`). Switch `RotationConfig.VoteModes` (nil = map-only) |
| D3 FFA in the lobby rotation | `RotationConfig.Modes.FreeForAll` (300 s, 15 splats, 8 combatants) on both maps; FFA is one pool on team 0 (deploys join it, a bot makes room) — the rotation could not run FFA before |
| D4 lobby players | not pulled into the show + vote (`LobbyFlow.PullLobbyIntoRoundEnd = false`); the vote starts closed, the lobby's Vote button opens it (`ReopenVote`); no TIME'S UP over lobby menus |
| D5 REPLAY! | `VoteReplay = true`: the mode just played keeps its map, tagged REPLAY! (card's own Replay label) |
| D6 podium behind the vote | `RoundEnd.HoldUnderVote = true`: the Top 3 stage keeps stepping under the vote, blur 14 px (8 px lobby) + tint |
| D7 mode tags | CTF / TDM / FFA (`VoteModel.modeShort`) |
| D8 crowds | 86 % / 74 % splat sizes, then "+N" (`Models.VoterField`) |
| D9 / D10 voter splats | 44 px headshots in 77 px white splats; yours with the lavender ring |
| D11 keys | 1 / 2 / 3 while open |
| D12 countdown | the bar only: middle-out fill, a shine each second, the last 3 s pulse |
| D13 reveal | VOTING → NEXT! stamp + lavender goo burst |
| D14 ties | 1.15 s roulette landing on the server's pick |
| D15 closing | lobby server: Esc / B / tap outside (today's X); arcade server: no close (the show's LOBBY leaves) |
| D16 card idle | glint every 4.5 s, halftone drift, star punch + twinkle (Sparkle), and — with map pictures instead of mode art — a slow picture drift inside 3 % overscan |
| D17 version line | as drawn, static |
| D18 order | fixed CTF · TDM · FFA |
| D19 refusals | the server's Notify MapVote answer: your splat flies back + UiError |
| D20 / D21 sounds | existing cues; others' ballots a quiet UiSplatIn (≤ 1 / 0.15 s) |
| D22 queue after a mode change | the server's open-match entry is re-listed under the winning mode (`OpenMatches`) |
| D23 drips | none; droplets fly and fade |
| (10-22) map pictures | **real Studio captures (10-23)** of both vote maps, one per mode + a default: `MapPictures` 2023 / 3468140225 (ids in `captures/maps/uploads.json`; contact sheet `captures/maps/contact_sheet.jpg`); the template's and the import's three card pictures and the three Figma card pictures (`1264:2 / 1264:4 / 1264:6`) are the Tidewater CTF / TDM / FFA captures; the screen preloads every picture at bind |

## Code — by owner (checksum = (h*31+byte) % 2^32; every line re-verified live by the lead)

| Owner | Scripts (bytes / checksum after) | Record |
|---|---|---|
| mv-screen | MapVotingScreen (dispatcher) 3135 / 4091063874 · MapVotingScreenV1 24627 / 1840790757 (renamed, unchanged) · MapVotingScreenV2 99882 / 2338139163 · Models.VoterField 19248 / 1384455536 · Models.VoteModel 19395 / 2380507193 | `mv-screen/CHANGES.md` |
| mv-server | RotationRules 12688 / 3537557730 · RotationMachine 82995 / 155810052 · RotationService 44645 / 3571346572 · RotationConfig 8187 / 1813532422 · Types.Net 22940 / 1652015908 · RequestSchemas 6305 / 3550213110 · Remotes 14101 / 3338441595 | `mv-server/CHANGES.md` |
| mv-flow | MatchHud 152025 / 2108705947 · RoundEnd 39436 / 4125858973 · Bindings 12647 / 3139822592 · Store 21687 / 4243656760 · Preview 25012 / 1694631562 · UIController 15664 / 706408053 · LobbyController 116986 / 853390135 · LobbyFlow 18205 / 3492439802 | `mv-flow/CHANGES.md` |
| mv-match | MatchVote (new) 40104 / 1179794522 · MatchPlaceReceiver 38958 / 3130067060 · OpenMatches 16106 / 3277655208 · QueueConfig 22357 / 3172140645 · MatchTripController 39964 / 3451679245 | `mv-match/CHANGES.md` |
| lead | Shared.Config.MapPictures 2023 / 3468140225 (was 1466 / 1088544451, the stand-ins) · MapVotingScreenV2 101097 / 2303555560 (10-23: + the picture preload at bind, on mv-screen's 99882 / 2338139163) | `lead/after2/` |

No new remote: `RequestMapVote` takes `{ OptionId }` (V2) or `{ MapId }` (V1); `{ OptionId = "Lobby" }` = leave now on
a match server; one handler per server (RotationService), match servers answer through `SetVoteDelegate`.

## Template and lead files

| File | Bytes / checksum | What |
|---|---|---|
| `lead/template_v2.lua` | 11984 / 151027204 | the import → runtime tree: Board / Tint / Templates (VoterSplat, PlusSplat, Drop, Burst); per card Face, Clip { Picture, Grain, Shade, Halftone, Gloss, Glint, Voters }, Border, MapName, ModeTag, Replay, Dim, Mine, Focus; native Bar.Fill |
| `lead/template_patch.lua` | 3011 / 2947974155 | (live template) Picture overscan 1.06 + `Overscan` attr; StarL / StarR `Sparkle` |
| `lead/swap.lua` / `lead/rollback.lua` | 2052 / 3988698719 · 2047 / 45164871 | template swap / back |
| `lead/rollback_all.lua` | 4434 / 2589756231 | the full rollback (below); dry run `lead/dry/rollback_all.lua` 4433 / 425095164 passed |
| `../../map_voting_figma_export/probe_v2.lua` | 5342 / 1310319460 | the 11-size layout probe of the runtime template |
| `lead/capture/` | — | map capture setup / teardown / views.json / crop_maps.py (ready; needs Studio drawing) |

## Specs and tests

- Helpers' filtered runs (Edit): Hud/MapVotingScreenV2 **20/0**, Hud/VoterField 8/0, Hud/Vote 24/0, Hud/VoterIcons 5/0,
  Hud/HudScreens 43/0, Hud/HudData 20/0, Lobby/LobbyFlow 19/0, Rotation **140/0/4** (was 118), UIKit/Contracts 10/0,
  Social 284/0/7 (Social/MatchVote 28/0, OpenMatches 10/0), Match 863/0/15, MatchEnd 269/0, Core 243/0, Loading 127/0,
  Menus 170/0/2.
- After the swap (lead): Hud/MapVotingScreenV2 18/0 → 20/0 (round 2), Hud/HudScreens 43/0, Hud/VoterIcons 5/0, Hud/Vote 24/0.
- **Full suite** (lead, after the swap): **6692 passed / 7 failed / 94 skipped**. All 7 known: the six tween-timing specs
  that fail while Studio is not drawing (LobbyDrips 1, LobbySpawnShine 2, UiFx Button 2, UiFxOoze 1) and the TestingMap
  map validation.
- Layout: the import and the runtime template pass the 11-size probe (iPhone SE … 4K: nothing off screen, no new
  overlaps, 0.00 px from Figma at 1080p, no squeezed text); inner check worst 0.21 px.

## Verified

- Every helper push re-checked live by the lead (17 + 7 + 10 + 10 + 2 scripts: all match).
- Server-side playtest (`lead/PLAYTEST.md` §1): lobby votes with mode cards, REPLAY, ballots / a change / a MapId ballot
  / refusals (`NotAnOption`, `NotVoting`), the winner's map + mode next; an FFA rotation round with a deploy; the arcade
  loop Quick CTF → vote → FFA match 2 on the same server (re-listed QuickFreeForAll) → match 3 → leave now.
- On-screen playtest 10-23 (`lead/PLAYTEST.md` §2, `captures/playtest/`): the show then the vote over the blurred
  podium (D6), real pictures, REPLAY!, a ballot with the lavender ring, a crowd of six, the middle-out bar and the last 3 s,
  VOTING → NEXT! with the goo burst; a lobby player not pulled in (D4), the Vote button opens it, a click outside closes
  it, Vote reopens it. Found + fixed: first-shown pictures landed blank (preload). Hud/MapVotingScreenV2 20/0,
  HudScreens 43/0, Vote 24/0, VoterIcons 5/0 after the fix.
- Map captures 10-23 (`lead/capture/`, Studio at FOV 50, `crop_maps.py` → 1024 × 547).

## Rollback

`lead/rollback_all.lua` (Edit; `DRY = true` checks only): the template back (Group 333 → `UI.MapVotingScreen`, InkShot
parked in `Drafts.MapVotingScreen_V2`; the dispatcher binds V1) and four one-line switches:
`RotationConfig.VoteModes = nil`, `QueueConfig.Arcade.NextMatchVote = false`, `RoundEnd.HoldUnderVote = false`,
`LobbyFlow.PullLobbyIntoRoundEnd = true`. No code is reverted. Redo: `lead/swap.lua` and flip the four lines back.
Partial switches work on their own (e.g. only `NextMatchVote = false` keeps the new lobby vote but sends arcade players
back as before). Each helper also left a checksum-guarded full code rollback (`mv-*/rollback.lua` / `tools/rollback.lua`).

## Not done / open

- Not seen on screen: the arcade-server vote (its server side passed; the 10-23 playtest was stopped from Studio before
  that vote opened), keys 1 / 2 / 3 and gamepad B on real devices (Studio's simulated number keys don't reach the game),
  a phone through Studio's device emulator (the 11-size probe covers the layout).
- New maps need a capture + a `MapPictures` row (without one their cards show the plain gradient).
- Pre-existing, not from this build: the playtest-only Rotation/Integration specs assume 5 v 5, but TestingMap rounds
  are 10 v 10 since 10-09 (`MinTeamSize`), so a TestingMap round fails their team counts.
- FFA above 10 players: MatchService answers "Full" (roster cap 10).
- Not supported: reconnecting into a later match on an arcade server (reconnect records reset at each MatchEnded).
- Optional polish noted by the helpers: show the V2 vote with `Transition = "None"`; keep stepping the screen 0.32 s
  after hiding for the full dry-away; `Keys.MatchmakingAttributes.MatchNextVote`.
