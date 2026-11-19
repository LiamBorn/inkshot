# Pick A Map — LIVE in WIP (2026-11-17)

The request: "Import this plan into Studio make sure to directly import the Figma Frame from "InkShotNew" page into WIP
1. Make sure to remove the current pick a map frame and replace it with the new one", for `../PLAN.md` (D1–D22, every ★
chosen 11-17, font Luckiest Guy).

"InkShotNew" = the Figma page **NewInkShot** `2214:918`, GROUP **"Pick A Map" `2246:3225`** (the user's copy of 2198:574 with
the ★ picks + Luckiest Guy). "Remove the current frame" was done as a **park**, not a delete: today's vote waits in Drafts as
the one-step rollback.

## What is live

`StarterGui.UI.MapVotingScreen` is now **Pick A Map**, built by `template_v3.lua` from the raw import
`StarterGui.UI.Drafts.MapVotingScreen_PickAMap`; its gui attributes are `Version = "PickAMap"`,
`Figma = "2246:3225 Pick A Map (NewInkShot, ★ picks + Luckiest Guy, 2026-11-17)"`, `Built = "template_v3.lua 2026-11-17"`.
The previous template (InkShotVote, live 10-22 .. 11-17) is parked as `StarterGui.UI.Drafts.MapVotingScreen_V2`
(`Version = "InkShotVote"`), where `MapVotingScreenV2.spec`, `VoteCooldown.spec` and the rollback look for it. Name and
screen count (27) unchanged. Not published.

| Decision | Built |
|---|---|
| D1 Pick A Map replaces today's vote | yes: Version "PickAMap" → the new V3 binder; InkShotVote parked (rollback) |
| D2 Selected look = hovered / pad-focused card, else your vote | yes, one card at a time (in 0.16 s Cubic Out, out 0.14 s Quad Out) |
| D3 the underline is the timer | yes: fills from the centre, a shine each second, the last 3 s swell + flash, the lock pops it |
| D4 CTF / TDM / FFA tag | yes (VoteModel.modeShort into ModeTag.Text) |
| D5 REPLAY! | yes, on the mode just played, swaying |
| D6 upper-case names | yes (`string.upper(option.Name)` in the 352 px name box) |
| D7 your splat ×1.15, white 3 px ring | yes (VoterSplat ring stroke white) |
| D8 voters: white splat + headshot, wander, crowd rule | yes (V2's VoterField, unchanged) |
| D9 no ink effects | yes: `InkFx = false`, and the template has no Drop / Burst |
| D10 LEVEL | **not built**: the user removed LEVEL from the NewInkShot copy (owner pick, not re-added) |
| D11 build / version line | **not built**: removed in the NewInkShot copy too |
| D12 PICK A MAP → NEXT! | yes |
| D13 roulette for ties / no votes | yes (V2's engine), the Selected look hops |
| D14 closing (lobby only: Esc / B / outside) | yes (V2's rules) |
| D15 keys 1 / 2 / 3 | yes |
| D16 pad hints, gamepad only | yes: Ⓐ VOTE · ◀ ▶ CHOOSE, + Ⓑ CLOSE where the vote closes |
| D17 phone | yes: under 500 px tall the card row fills 94 % of the width, the title ×1.32 (Phone UIScales) |
| D18 one shine sweep when a card becomes Selected | yes |
| D19 winner pop + white glow, others dim | yes: winner ×1.06, glow 55 % → 25 %; others ×0.94, dimmed 55 % |
| D20 today's sounds | yes (V2's cues) |
| D21 fixed order CTF · TDM · FFA | yes (server order, unchanged) |
| D22 behind the vote: the blurred podium / world | yes (V2's blur + tint) |

Motion (PLAN §5, in the binder): M1 the title drops in, the underline draws out from its centre, the cards fade / rise
46 px / grow 0.94 → 1 left to right (0.18 + 0.07 i s); M2 the Selected look morphs the card about its bottom-left (Rest and
Selected plates cross-fade, ×1.086 / ×1.093, 7.6 px up, content ×1.085); M3 press 0.93 → 1.06 → 1; M7 / M8 the timer; M9
roulette; M10 reveal; M12 a press after the lock shakes the card ±6 px; M15 idle glint + picture drift. TV: the board ×0.92.
Low graphics: no blur, drift, glint, shine or glow (V2's rule).

## Code (MatchHud.Screens children unless named; checksum = (h*31+byte) % 2^32)

| Module | Bytes | Checksum | What |
|---|---|---|---|
| `MapVotingScreen` | 4387 | 153606947 | the dispatcher; was 3508 / 2657939980: a "PickAMap" branch first (Version "PickAMap" + `Screen.Board.Cards.Card1.Rest.Clip.Picture` → V3) |
| `MapVotingScreenPickAMap` | 115658 | 2029053836 | NEW V3 binder: a fork of V2 made by `make_v3.py` (asserted replacements), same API; `Inspect().Design` stays "V2" (MatchHud's votePayload sends `{ OptionId }` for it), `Inspect().Look = "PickAMap"` |
| `MapVotingScreenV2` | 104558 | 412913608 | unchanged (binds the parked InkShotVote = the rollback) |
| `MapVotingScreenV1` | 24627 | 1840790757 | unchanged |
| `VoteModel` / `VoterField` | 19395 / 19248 | 2380507193 / 1384455536 | unchanged |
| `UiScreens.ScreenPolicy` | 12719 | 990986501 | was 12632 / 2929453656: MapVotingScreen `Transition "Pop"` → `"Fade"` (PLAN §7: the binder's M1 carries the open) |
| `UIController.MatchHud.Preview` | 25119 | 3272936198 | was 25012 / 1694631562: the Studio preview vote offers the real arcade trio (TDM · Tidewater, FFA · Testing Map) |

The last two came from `followup_push.lua` (4214 / 1303083992; exact lines, checksums before and after). Unchanged:
MatchHud itself, the server (RotationService, MatchVote). Local copies: `code/` (new), `pull/` + `before/` (before).

## Template (`template_v3.lua`, 13633 / 3733192136)

`Screen { Tint, Board { Header { Title, Next, Bar { Track, Fill (UIGradient Window), Shine (UIGradient Band), Flash }, Phone },
Cards { Card1–3 { Glow, Rest { Plate, Inner, Clip { Picture, Glint }, Ring, Shade, Checker, Halftone }, Selected { Plate, Inner,
Clip { Cut (CanvasGroup turned −5.795°) { Picture, Glint } }, Ring, Shade, Checker }, Content (Look UIScale) { MapName, ModeTag
{ Pill, Text }, Voters, Replay } }, Phone }, PadHints { Vote, Choose, Close, Phone } }, Templates { VoterSplat, PlusSplat } }`:
143 GuiObjects, every anchor 0.5, 0.5. The photo never shows past the plate's chamfers / slant: a ring overlay (the plate minus
its window, `art/make_rings.py`: RingRest `rbxassetid://99590156286045`, RingSel `rbxassetid://108697373862595`) sits over
the photo, and the Selected photo is cut along the slanted top by the turned CanvasGroup.

The import (`../../pick_a_map_figma_export/`, figma-roblox-ui-import `--board`): Frame 39, ImageLabel 38, TextLabel 21,
anchors off 0.5: 0; max section error vs Figma 0.00 px, inner worst 0.00 px, no ImageLabel without a picture; 17 pictures
(`uploads.json`). Studio's HTTP is blocked, so `build_min.lua` (25292 / 2617133025) went in as a staged chunk. The importer
learned Luckiest Guy (TextSize = Figma size ×1.0, line height 1.0 em).

## Specs (ServerStorage.Tests.Hud)

| Spec | Bytes | Checksum | Change |
|---|---|---|---|
| `MapVotingScreenPickAMap.spec` | 15219 | 3624623032 | NEW, 14 cases: dispatcher, cards (names / tags / pictures / REPLAY!), M1 order, Selected look (D2) + easing, timer window, lock + shake, reveal, roulette, pad hints, phone / TV, 2 and 4 options, Destroy, template |
| `MapVotingScreenV2.spec` / `VoteCooldown.spec` / `HudScreens.spec` | 31122 / 5759 / 87152 | 2754128304 / 3896968348 / 604645113 | unchanged (V2's spec binds the parked `Drafts.MapVotingScreen_V2`) |

Results (Edit): before the swap MapVotingScreen 37 / 0, VoteCooldown 2 / 0. After the swap and the follow-up:
MapVotingScreen 37 / 0, VoteCooldown 2 / 0, Hud/HudScreens 37 / 0, UIKit/UiScreens 16 / 0, UIKit/OpenWipe 10 / 0,
UIKit/Contracts 12 / 0, UIKit/UiFx 36 / 0 (14 s). Two earlier UiFx runs (41 s each, Studio at 12–15 fps, one during
someone else's playtest) failed 2 button-drip timing checks (`task.wait(0.6)` then "the drip ran down"); they use none of
this build's code and passed once Studio ran at speed. Full suite (Edit, after the playtest): 9346 passed, 2 failed,
98 skipped (790 s; Studio at 12–15 fps). Lobby/LobbySpawnShine (a UiFx.Shine timing check) passed 4 / 0 when re-run alone.
Audit/Hud/LeaveTiming failed again alone (6 / 1) at line 297: it checks that a queued LOBBY press is still unsent 0.2 s before
the leave lock ends, stepping frames against server time. At this frame rate the steps overshoot that window. The spec only
drives the death screen, the loadout pop-up and RespawnFlow (no vote, ScreenPolicy or Preview code). Not re-checked at full
frame rate. The known TestingMap validation did not fail.

## Verified

- **Smoke test** (Edit, FreshRequire, a clone): the dispatcher picks V3; vote, roulette, reveal; Destroy leaves nothing.
- **Layout dump** (Edit captures of a bound screen failed): found the mode tag stuck at "CTF" (its label was "Label", the binder
  reads "Text": renamed in the template) and mixed-case names (now upper-case, D6).
- **Live playtest, 2026-11-17** (Studio test profile, lobby rotation server, 1464 × 640 at 12–15 fps; captures in
  `captures/playtest/`): nine votes ran through RotationService `EndRound`, none with a MapVotingScreen / MatchHud error.
  - `01_open.jpg` — PICK A MAP over the blurred round, CTF · Tidewater, TDM · Tidewater, FFA · Testing Map with REPLAY!, the timer.
  - `02_voters.jpg` — stand-in voters (RotationService `Vote` Fake) land as white splats with headshots.
  - `03_my_vote_selected.jpg` — my vote (UIController DevBridge `VoteClick`): that card wears the Selected · Legendary look,
    my splat with the white ring (D2, D7); TDM then won 4–1–1 and the next round was TDM on Testing Map.
  - `04_reveal_next.jpg` — NEXT!, the winner in the Selected look (×1.06, glow), the others ×0.94 dimmed 55 %; on a lobby
    server the lobby comes back behind it.
  - `Inspect()`: Design "V2", Look "PickAMap". A lobby viewer who isn't deployed is not pulled into the vote (as before).
  - Studio test profile: +186 XP and +30 coins from one round; nothing spent.
  - Test-tool note: RotationService `SetTestOverrides { VoteDuration }` moves the vote's `EndsAt` but the lock still comes when
    Results ends (the configured 10 s), so the client counted 44 s while the server locked at 10 s. Dev-only; not changed.
- **After everything** (Edit, 11-17): every module above matches its bytes / checksum in Studio; `UI.MapVotingScreen` =
  PickAMap, `Drafts.MapVotingScreen_V2` = InkShotVote, `Drafts.MapVotingScreen_V3` free, `Drafts.MapVotingScreen_Group333`
  still parked. Clean-up: the staged build (`ServerStorage.ImportStage`) and the preview copy are gone; the local file server
  is stopped. Sheet of the four captures: `captures/playtest/pick_a_map_playtest.jpg`.

## Rollback

`rollback.lua` (3476 / 1195859902), Edit mode: `UI.MapVotingScreen` (PickAMap) → `Drafts.MapVotingScreen_V3`,
`Drafts.MapVotingScreen_V2` (InkShotVote) → `UI.MapVotingScreen`, and ScreenPolicy's MapVotingScreen line back to "Pop". No
code change: the dispatcher binds V2 for "InkShotVote". Dry run passed 11-17. `swap.lua` (3890 / 661259608) redoes it.
One step further back (the Group 333 vote): run `reference/map_voting/build/lead/rollback_all.lua` after `rollback.lua`
(it refuses while Pick A Map is live and now says so).

## Not done / open

- Not published: WIP only.
- Not seen on a real phone or gamepad (the specs cover the phone / TV layout and the hints); hover with a real mouse is
  covered by the spec only; an arcade match server's vote was not run on screen (its server side is unchanged).
- The raw import `Drafts.MapVotingScreen_PickAMap` stays as the source of the template.
- PLAN §7.3 suggested a separate `PickAMapMotion` data module: the §5 numbers live as constants in the V3 binder instead
  (it is a fork of V2, whose motion was inline too). The only switch is `InkFx` (false, D9); the card shine (D18) and the
  pad hints (D16) are always on.
