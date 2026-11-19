# Map Voting — mv-screen: the InkShot vote screen's client code (2026-10-22)

The user (2026-10-22): "Replace the images with the actual pics of the map … Look at the plan and build it" — every ★ of
`../../PLAN.md` §16, under `../CONTRACT.md` ("The screen", mv-screen's rows). The lead built the runtime template
`StarterGui.UI.Drafts.MapVotingScreen_V2` (`Version = "InkShotVote"`) and `ReplicatedStorage.Shared.Config.MapPictures`;
mv-flow wired MatchHud (`MatchHud.votePayload`: `{ OptionId }` when the screen's `Inspect().Design == "V2"`, Notify MapVote
→ `OnVoteAnswer`). **Not swapped yet** (the lead swaps): the live `StarterGui.UI.MapVotingScreen` is still Group 333 and the
dispatcher binds it with V1, so nothing a player sees has changed yet.

## Code (StarterPlayer…UIController.MatchHud; checksum = (h*31+byte) % 2^32; all match + compile live)

| Script | Bytes | Checksum | What |
|---|---|---|---|
| `Screens.MapVotingScreen` | 3135 | 4091063874 | NEW dispatcher (was today's binder 24627 / 1840790757): `Version == "InkShotVote"` + `Screen.Board.Cards.Card1.Clip.Picture` (or `Card1.Picture`, the CONTRACT's wording) → V2, else V1; `.new(gui, ...)` forwards; V1's statics (`blockedRects`) through `__index` |
| `Screens.MapVotingScreenV1` | 24627 | 1840790757 | today's Group 333 binder, renamed in the same push, source unchanged (the rollback) |
| `Screens.MapVotingScreenV2` | 94087 | 650388911 | NEW binder (below) |
| `Models.VoterField` | 19248 | 1384455536 | NEW pure splat physics (below) |
| `Models.VoteModel` | 19395 | 2380507193 | was 4974 / 921313417; a dated section appended before `return` (the first 4955 bytes are byte-identical) |

Pushes: `push_code.json` (dry run first, then applied: rename + 4 writes, one ChangeHistory recording), then two single-file
fixes guarded by the pushed checksums: the dispatcher's detect path (`push_dispatcher.json`) and the V2 binder (field
`_outside` hid the `_outside()` method; then re-keying + no-picture, see below). Local copies: `before/` (pulled sources),
`after/` (exactly what is live), `code/` (sources), `smoke/` (the Studio snippets).

### VoteModel section (2026-10-22, pure)
`ModeOption` / `ModeView` types; `optionId(option)` (Id, else `"<MapId>:<ModeId>"`, else MapId); `modeShort(modeId)` (CTF /
TDM / FFA, else ModeCatalog ShortName in capitals, else the id's capitals: KingOfTheHill → KOTH); `buildModes(vote, now,
pending)` (options in server order, ≤ `MAX_MODE_OPTIONS` 4, no repeated Id; MyVote / pending / WinnerOptionId by option Id,
a MapId still resolves to the first option on that map; Replay; Remaining; Phase Open / Locked / Revealed);
`canVoteOption`, `shownVotersOf`, `defaultCard` (your vote, else the middle card); `rouletteHops()` (0, .07, .155, .26,
.387, .542, .731, .962: ×1.22 capped at 0.26 within 1.15 s), `rouletteAt(t, candidates, winner)` (the last hop lands on the
winner), `rouletteCandidates(view)` (tied leaders, or every card at 0 votes; nil for a clear winner or a pinned non-tied
pick); `voteSeconds()` (RotationConfig.VoteDuration, 10), `voteClock` / `barFraction` (from EndsAt); `mapPicture(mapId,
modeId, source?)` (MapPictures.For(map, mode), else For(map), else nil; feature-detected; pcall'd).

### VoterField (pure, deterministic with an injected Random)
The mock-up's `VoteScript.sim` made incremental: soft circles r 25 card px × crowd size, push apart (26), wander ≤ 10 px/s
across / 6 px/s down, walls keep centres in the card's top two-thirds (y ≤ 0.66 H) and 8 px from the sides, pushed off the
mode tag (6..86 × 4..40); arrival = the best of 28 tries farthest from the others (an empty card: nearest the middle; the
tag zone x < 120, y < 70 penalised); a changed ballot flies 0.42 s on a 70 board-px arc (inOutCubic); leavers dry for 0.5 s
(still pushing); sizes ≤ 5 → 1, 6–8 → 0.86, 9–12 → 0.74, more → Cap − 1 = 11 splats + "+N" (N = the rest; the viewer always
keeps a splat); fixed 1/120 s sub-steps; quiet syncs (late join / reopen) place voters at rest with no events, `Settle`
spreads them. API in its header.

### MapVotingScreenV2 (the binder; same API as V1 + `OnVoteAnswer`, `Close`, `_press`, `_key`, `_outside`)
Built from the mock-up (`preview/src/vote.js`) with InkSplat's curves at its time scales (`InkSplat.land/dry/punch/burst/
drop` with the time converted: `t * InkSplat.TimeScale / ts`), all from `Step`'s clock (no tweens; specs deterministic):
- E1 tint #0B0816 18 % (lobby players 12 %) + `Lighting.MapVoteBlur` 14 px (lobby 8, none on low graphics) over 0.4 s,
  created / destroyed by the binder (non-Archivable; specs pass `BlurParent`). E2 panel splat-on (0.55 → 1.05 → 1 at 2.5×,
  jelly ±3 % 3.1 Hz) + 10 lavender droplets. E3 VOTING stamp, stars spin ±150° with an overshoot, lines draw outward. E4
  cards drop in 0.30 / 0.42 / 0.54 s (0.55 → 1.05 → 1, rise 40 px, ±5° turn, jelly ±2.5 %). E4a (map pictures instead of
  the mode art): the picture lands 1.12 → 1. E4b name stamp, mode tag slides from −18 px, REPLAY! stamp. E5 track opens
  0.62 → 0.97 s; the fill grows from a 20 px dot at the track's centre to the full width at EndsAt. E6 a late open / reopen
  (MatchHud's clock jumping > 0.3 s between Steps) replays the entrance with the bar at its width and voters at rest.
- I1 the halftone drifts ±3 px (the Stretch picture has no overscan to drift); I2 glint every 4.5 s (cards 0.6 s apart,
  0.7 s pass); I3 star punch + 14° every 3 s; I4 the tick shine across the fill once a second (0.25 s); I5 the last 3 s
  swell ×1.3 + 35 % flash; I6 REPLAY! sways ±3°, ±4 %; I7 a lavender glow (runtime `Glow`: a 9 px UIStroke under `Mine`,
  BaseThickness so UiScale scales it) breathes at 0.38 Hz.
- B1 hover / gamepad selection = the same look (×1.035, 4 px up, Focus frame at 75 % × 0.85, wiggle ±2 % / 1°), UiHover;
  B2 press 0.93 → 1.06 → 1; B3 your vote shows at once (2 s pending), white Mine frame; B3b your own card again = your splat
  hops (×1.2) + UiDrip, nothing sent; B4 a change flies your splat; B5 after the lock a press plays UiError and sends
  nothing; B6 default selection = your vote's card else the middle one, ← → links, no wrap, a blank SelectionImageObject;
  B7 keys 1–4 (+ keypad) through ContextActionService at priority 3070, only while open and unlocked; B9 Esc / ButtonB
  (CAS, Escape falls back to ButtonB if unbindable) and a tap outside the panel (runtime `Outside` button behind the board,
  a `Shield` over title + panel + bar) close it only when not deployed and not on a match server (`State.Source ==
  "Match"` or `ServerRole == "Match"`): `Close()` → UiBack + onClose; B11 `OnVoteAnswer({ Ok = false, OptionId })` clears
  the pending vote (your splat flies back or dries) + UiError.
- R1 lock: fill pop ×1.45 + white flash + 12 droplets, the bar fades 1.2 → 1.5 s later, UiVoteLock; R2 roulette (ties or
  no votes) from max(lock + 0.1, winner known): the Focus frame (5/3 thicker, solid) hops the candidates with a low
  UiVoteTick (pitch 0.8 via AudioController) and lands on WinnerOptionId at 1.15 s; R3 winner ×1.1 + 8 px up, lavender burst
  (Templates.Burst) + 12 droplets, its voters bounce in turn; R4 others ×0.94, dim 55 %, their splats −45 %, a lost pick's
  frame ×0.4; R5 VOTING → NEXT! stamp. X1 = the screen's hide (ScreenPolicy Pop out) + the blur lifting over 0.3 s (a live
  Heartbeat watchdog sees Steps stop, also unbinds the keys). C3 one option = NEXT!, no presses.
- Voters (V1–V8): `Voter_<UserId>` clones of the stashed `Templates.VoterSplat` in each card's `Clip.Voters` (in `FxLayer`
  while flying), splat-on at 2× + headshot pop (Dot) + 5 white droplets, `rbxthumb` headshots (the template's disc shows
  until loaded), yours ×1.15 with the Ring; "+N" = `Plus` (PlusSplat) top-right; UiSplatIn for others' ballots at volume
  0.35, at most one per 0.15 s.
- Cards: 1–4 options (2 centred on a narrower panel, 4 at 80 % with `Card4` cloned from Card3 at bind); a card whose option
  changes mid-vote (an admin pin, the lead's point 4) is re-keyed: it lands again, its dropped ballots dry away, the other
  cards' voters stay put. Picture = `VoteModel.mapPicture`; no picture (MapPictures has no entry: the lead's correction)
  → the Picture hides and the card's own Face gradient shows (never the Tidewater stand-in).
- Fade trap: the screen shows under UiScreens' Pop transition, so every animated transparency is written from authored
  values captured at bind (forced every frame for 0.4 s after an open) and runtime clones come from copies stashed at bind.
- Low graphics (SavedQualityLevel 1–3, as MatchHud reads it; `options.LowQuality` / `_lowQuality` for specs): no blur, no
  droplets, no burst, no halftone drift, no star twinkle / glint.
- Inspect: `Design "V2", Open, Phase, SecondsLeft, Total, MyVote, Winner, Options {"<Id>=<n> (mine) (winner) (replay)"},
  Cards {Id, MapId, ModeId, Mode, Title, Picture, PictureShown, Replay, ReplayShown, Votes, Splats, Voters, SplatScale,
  Plus, PlusText, Mine, MineAlpha, Focus, Hover, Dim, Scale, Width, X, Visible}, BarFrac, Roulette {Active, Focus,
  Candidates, Hops, Winner} | false, Label, Blur, BlurSize, BlurInstance, Closable, Deployed, MatchServer, LowQuality,
  Live, Keys, KeysBound, Pending, Refused, Sounds, Count, Sprays`.

## Specs (ServerStorage.Tests.Hud)

| Spec | Bytes | Checksum | Change |
|---|---|---|---|
| `VoterField.spec` | 8882 | 426301914 | NEW (made with multi_edit as a placeholder, renamed, pushed): 8 tests |
| `MapVotingScreenV2.spec` | 25147 | 3747043345 | NEW the same way: 18 tests on a clone of the V2 template (live once its Version is InkShotVote, else the draft) |
| `VoteModel.spec` | 14188 | 3357748629 | was 4022 / 1985809086: + describe "VoteModel mode options" (7 tests) |
| `VoterIcons.spec` | 9387 | 26313542 | was 8560 / 3529063952: requires `MapVotingScreenV1`; template = `Drafts.MapVotingScreen_Group333`, else the live screen while its `Figma` is "Group 333 (326:6290)" |
| `HudScreens.spec` | 120373 | 3869195657 | was 119812 / 1033635584: only the `MapVotingScreen` describe (V1 path unchanged; V2 path: BarFrac, `_press(1)`, one more Step for the reveal) |

Results (filtered, Edit): **Hud/VoterField 8/0 · Hud/MapVotingScreenV2 18/0 · Hud/Vote 24/0** (was 9/0; the filter now also
matches VoterField: VoteModel 11 + VoterIcons 5 + VoterField 8) **· Hud/VoterIcons 5/0 · Hud/HudScreens 43/0 · UIKit
128/3/1** (baseline 127/3: the same 3 known timing failures, UiFx ×2 + UiFxOoze; +1 pass is a peer's). The HudScreens
describe's V2 branch was run by hand on a ScreenCloner copy of the draft (what the live screen becomes at the swap): 10/10.

## Verified
- Compile (loadstring) of every source before each push; push verification "match, compiles" on every line.
- Smoke test (`smoke/binder.lua`, FreshRequire on a non-Archivable ServerStorage clone of the draft): entrance, ballots
  (3 sounds rate-limited), vote / hop / key 3 / refusal (dried) / close in the lobby / lock / press after lock (UiError) /
  tie roulette (4 hops at 0.4 s) / reveal (×1.113 / ×0.941, dim 0.54, NEXT!), Reset + Destroy left 0 runtime instances and
  no blur. It found the CONTRACT detect-path mismatch (fixed).
- Layout dump of an Edit preview (StarterGui clone, board 1138 × 640): title 332,383 1255×48, stars 834,382 / 1044,387,
  lines 332,411 490 / 1099,410 488, panel 334,437 1252×241, bar 331,690 1252×20, fill centred on 957, cards 354 / 763 /
  1173 at y 455; crowd splats 66 px (0.86), yours 89 px (×1.15); after the reveal the winner 433×231 raised, the others
  369×197. `screen_capture` timed out (Studio not drawing), so no picture. The preview and every runtime-marked instance
  were removed (0 left in the place).

## For the lead (the swap and after)
- CONTRACT correction: the V2 detect path is `Screen.Board.Cards.Card1.Clip.Picture` in the built tree (the CONTRACT says
  `Card1.Picture`); the dispatcher accepts both.
- Template details the binder relies on (all as built): Screen { Tint, Board, Templates }; Board children Version / Title
  { Label {Shadow, Text}, StarL, StarR, LineL, LineR } / Panel / Bar { Track, Fill { Shine, Flash } } / Cards { Card1..3 };
  each card's Face / Clip { Picture, Halftone, Glint, Voters } / MapName / ModeTag / Replay / Dim / Mine / Focus (Mine and
  Focus with a UIStroke); Templates { VoterSplat { Splat, Head { Photo }, Ring }, PlusSplat { Splat, Count }, Drop,
  Burst }; ZIndexBehavior Sibling; the gui's DesignWidth / DesignHeight (1920 × 1080); Card1..3 at the Figma spots (the
  3-card layout is read from them; 2 / 4 are computed around the panel's centre).
- After the swap: run Hud/MapVotingScreenV2, Hud/HudScreens, Hud/VoterIcons (they then bind the live V2 / the parked
  Group 333), plus the full suite.
- Optional (mv-flow's file): show the vote with `Transition = "None"` when `screens.Voting.Design == "V2"` (the binder
  does its own entrance; the Pop transition is handled, so this is polish only). X1's InkSplat dry would need MatchHud to
  keep stepping the screen ~0.32 s after it stops being wanted; today the Pop out (0.16 s) plays instead.

## Round 2 (after the lead's swap, 2026-10-22): I1 picture drift + I3 sparkle

The lead swapped V2 in (`StarterGui.UI.MapVotingScreen`, Group 333 parked as `Drafts.MapVotingScreen_Group333`; after
the swap Hud/MapVotingScreenV2 18/0, Hud/HudScreens 43/0, Hud/VoterIcons 5/0, Hud/Vote 24/0, full suite 6692 / 7 known /
94) and patched the live template (lead/template_patch.lua): each `Clip.Picture` at Position (0.5, 0.5), Size (1.06,
1.06), attribute `Overscan = 0.06`; `Title.StarL.Sparkle` / `StarR.Sparkle` hidden Frames with a `Pose` UIScale (≈ 0)
and white BarH / BarV / Dot.
- **I1**: the picture drifts on an ellipse inside its overscan: ±min(0.022, 0.8 × Overscan / 2) across (12 s) and
  ±min(0.018, …) down (9 s), Scale of the Clip, each card its own phase; never its Size (E4a's 1.12 → 1 landing moved
  from `Picture.Size` onto a runtime `Pose` UIScale on the Picture); a hidden picture (no MapPictures entry) and low
  graphics hold still; no `Overscan` attribute = no drift. Destroy puts the Position / Visible back (Size never touched).
- **I3**: each star's sparkle pops with its punch (v 2.0 + 3k; StarR 0.25 s later): Visible, the template's `Pose` 0 →
  1 out-back in 0.12 s, → 0 in 0.22 s (cosine), turning 45° over the 0.34 s, then hidden at its authored Pose / Rotation;
  none on low graphics.
- Inspect: `Cards[i].PictureOffset {X, Y}`, `PictureScale`, `Drift`; `Sparkles {{Shown, Scale, Rotation}, …}` (L, R).
- Smoke test first, on a clone of the LIVE template with the new source as a temporary non-Archivable sibling module
  (`MapVotingScreenV2Next`, removed after): drift +0.022 / −0.018 max, Size 1.06 throughout, the no-picture TestingMap
  card still; StarL sparkle 0.87 → 1.08 → 0.05 by v 2.33, 44° at the end, StarR 0.25 s later, again at v 5.03; Destroy
  left nothing and restored the sparkle (hidden, Pose ≈ 0) and the picture (0.5, 0.5).

| Script | Bytes | Checksum | Change |
|---|---|---|---|
| `Screens.MapVotingScreenV2` | 99882 | 2338139163 | was 94087 / 650388911 (`before2/`): drift + sparkle + E4a on a Pose |
| `Tests.Hud.MapVotingScreenV2.spec` | 29411 | 3694994123 | was 25147 / 3747043345: + describe "idle" (2 tests; the drift case's picture stub fixed once: FFA had a picture through VoteModel's For(map) fallback) |

Results: **Hud/MapVotingScreenV2 20/0 · Hud/HudScreens 43/0 · Hud/Vote 24/0 · Hud/VoterIcons 5/0** (both binders' specs bind
the live V2 / the parked Group 333 now).

## Live checks owed (playtests are the lead's)
- A lobby vote and a match-server vote end to end: blur 8 / 14 px appears and lifts, the Pop transition doesn't flicker,
  keys 1–3 (real keys: Studio's virtual input can't send them), Esc / B / tap outside close only in the lobby, gamepad
  default selection survives the entrance, real headshots load, UiSplatIn / low roulette tick volumes and pitch, a refused
  vote's answer, an admin pin mid-vote, a 4-option vote (never seen with real data), low graphics (quality 1), a phone.
- (Round 2) the picture drift and the star sparkles on screen: speed / size feel, no edge showing at the corners.

## Round 3 (lead, 2026-10-23): picture preload

Seen in the on-screen playtest: a map picture shown for the first time landed blank and filled in about a second later
(the Testing Map cards on their first vote). The lead added, at the end of `MapVotingScreenV2.new`, a task that preloads
every `MapPictures` image (`ContentProvider:PreloadAsync`), live games only (`RunService:IsRunning()`, no
`options.Pictures`). Exact-string `multi_edit`; live = `after/MapVotingScreenV2.lua` **101097 / 2303555560** (was 99882 /
2338139163, kept in `before3/`); compiles. Hud/MapVotingScreenV2 20/0, Hud/HudScreens 43/0, Hud/Vote 24/0,
Hud/VoterIcons 5/0. Record: `../lead/PLAYTEST.md` §2.
