# Pick A Map in Roblox: look, motion and scaling plan

**BUILT + LIVE in WIP (2026-11-17)** — the NewInkShot copy `2246:3225` imported, the V3 binder `MapVotingScreenPickAMap` live behind the MapVotingScreen dispatcher, InkShotVote parked as the rollback; record: `build/CHANGES.md` (rollback: `build/rollback.lua`). LEVEL and the version line are not built: you removed them in the NewInkShot copy. Not published. · Page: https://claude.ai/artifact/XbsD9wBeqKjwVFfqmWuX7r ("First plan" → "★ picks applied" → "Luckiest Guy")

**What it is:** your new map vote screen. It replaces today's live vote (`StarterGui.UI.MapVotingScreen`, Version
"InkShotVote", built 2026-10-22) and opens where that one opens: at the end of the Top 3 show after a match, and from
the lobby on lobby servers.

**Figma** (Splatoon UI `6bTQxv11dp3IMSu63qjgwm` → InkShot):
- GROUP **"Pick A Map" `2198:574`** at (−10334, −5945), 1920 × 1080: your current version (Header, three map cards in
  `Group 549`, LEVEL, the build line, Roblox's own buttons, a preview-only blurred world). This plan reads this one.
- GROUP "Pick A Map" `2116:220` at (−3086, −2919): the earlier build of the same board (with the other game's match bar);
  it stays as the source and isn't used here.

**Motion reference:** none attached this time. The controls keep the FinalSettings pace (every tween ≤ 300 ms, a whole
open ≈ 0.7 s); the vote-only motion (the timer's fill and shine, the voters' wander) reuses what your 10-22 map vote
recording measured (`reference/map_voting/video_ref/`).

**Videos** (`videos/`, 1920 × 1080 at 30 fps, rendered from `preview/` with the Figma art and Roblox's LuckiestGuy; FredokaOne before 11-17):

| Video | What it shows |
|---|---|
| `tour.mp4` (16.8 s) + `tour_halfspeed.mp4` | After a CTF match: the Top 3 podium blurs, the vote opens, ballots land, you hover, vote, change your vote, the timer runs out, lock, the winner, NEXT!, the next match loads |
| `buttons.mp4` (14.4 s) | Hover in / out, press, vote, pressing your own card, changing, the pointer leaving, keys 1 / 2 / 3, a press after the lock |
| `voters.mp4` (13.4 s) | Ballots landing, yours, a player leaving, a changed ballot, a crowd with +N |
| `ending.mp4` (23.6 s) | The last 3 seconds and a clear winner · a tie (roulette) · nobody voted (roulette over all three) |
| `console.mp4` (12.6 s) | A TV: the ×0.92 safe area, pad hints, ◀ ▶ moving the Selected look, A to vote |
| `phone.mp4` (12.4 s) | A 19.5:9 phone: the cards fill the width, taps |
| `scaling.mp4` (9 s) | The same screen on PC 16:9, ultrawide 21:9, tablet 4:3, phone 19.5:9 and a TV |
| `lobby.mp4` (9.6 s) | Lobby servers: the vote over the blurred lobby, a vote, a click outside closes it |

Every number in this plan is the value the videos use. The headshots are stand-ins (the game draws each voter's Roblox
headshot). The cards show what the game offers today after a Capture the Flag match on an **arcade server**:
CTF · Tidewater Plaza (REPLAY!) · TDM · Tidewater Plaza · FFA · Testing Map (`MatchVote`'s 11-12 rule: real maps first,
FFA on Testing Map only). The lobby video shows the **lobby rotation**'s trio (TDM moves to Testing Map there). The
pictures are InkShot's Studio captures for each map + mode (`MapPictures`), set in your two card looks in Figma.

---

## Font: Luckiest Guy (2026-11-17, you: "Change the font to Luckiest Guy")

Every Fredoka text on the board is now **Luckiest Guy**, in Figma and in the videos. Nothing in the game changed.

**In Figma** (`2198:574`, still 1920 × 1080): `Title` 2198:604, `NEXT!` 2264:42, the three map names (2198:661, 2198:695,
2198:718), the mode tags (2265:39, 2265:42, 2265:45), `Replay` 2265:47 and the pad hints' A / VOTE / CHOOSE (2264:46,
2264:47, 2264:50). Every text kept its size: Luckiest Guy runs about 10 % narrower than Fredoka Bold here (TIDEWATER PLAZA
353 → 320 px), so nothing had to shrink to fit. Each text kept its place: the title and NEXT! keep their centre and
baseline, the names their left edge and baseline, the tags stay centred in their pills, REPLAY! keeps its left edge and
baseline, and the pad hints keep their gap and centre. Not changed: LEVEL (already Luckiest Guy), the version line
(Montserrat), the ◀ ▶ glyphs in the pad hints (2264:49 stays Fredoka: Luckiest Guy has no arrows) and Roblox's own top bar.

**In Roblox:** `Enum.Font.LuckiestGuy` at the Figma sizes (the same font file, so ×1.0 instead of FredokaOne's ×0.915).

**Check:** the `figma_picks` demo against a fresh render of the frame: mean difference **1.5 / 255**
(`work/figma_lg_vs_preview.jpg`), closer than Fredoka's 2.14 because the font is now the same file on both sides. The Figma
check now holds REPLAY!'s idle wobble at its rest pose (−4°, ×1), so it is compared at the size you drew.

**Videos and stills:** all nine re-rendered in Luckiest Guy. The ★-picks round's are kept in `videos/v2_before_luckiest/`
and `page/stills_before_luckiest/`; the first round's stay in `videos/v1_before_picks/`.

---

## ★ picks applied (2026-11-17, you: "Add the ★ picks")

All 22 decisions are chosen as recommended (§8). Nothing in the game changed: the Figma frame, the preview and the
videos now show the picks.

**In Figma** (`2198:574`, still 1920 × 1080 at (−10334, −5945); none of your layers moved, every new piece is its own layer):

| Pick | What changed in the frame | Layer |
|---|---|---|
| D3 timer | the Underline is the timer: a white fill over the old line, shown 6 s into the vote (60 %, filling from the middle out); the shine strip is there, hidden | `Timer` 2264:41 (in Header) |
| D12 reveal | NEXT! behind the title, hidden until the reveal | `NEXT!` 2264:42 (in Header) |
| D10 LEVEL | the icon is your round 36 px headshot; an XP fill (level 1, 460 / 1150 XP) | `Avatar Icon` 2198:607, `XP Fill` 2264:43 |
| D11 version line | "v12544 (BETA) • United States • 31ms" bottom-right; the commit / branch / server id lines are hidden, not deleted | `Version` 2264:44 (in Build Info); `Commit` 2198:611, `Branch` 2198:612, `Server Id` 2198:613 |
| D16 pad hints | Ⓐ VOTE · ◀ ▶ CHOOSE under the cards, hidden (gamepad only) | `Pad Hints` 2264:53 |
| D4 mode tags | CTF / TDM / FFA top-left on each card; the Selected card's tag tilts with its plate | `Mode Tag` 2265:40, 2265:43, 2265:46 |
| D5 REPLAY! | above the CTF card | `Replay` 2265:47 |
| D8 voters | all nine voter splats hold a 44 px round headshot (they were 23 px) | each card's voters |
| D7 your splat | the first splat on the Selected card is yours: ×1.15 with a white 3 px ring | `Voter · You` 2198:719 + `Ring` 2265:48 |
| D19 winner | the white glow behind the winning card, hidden | `Winner Glow` 2265:49 |

The other picks are motion, behaviour or other devices (D1, D2, D6, D9, D13–D15, D17, D18, D20–D22); they need no layer.

**Check:** the preview's `figma_picks` demo against a fresh render of the frame: mean difference **2.14 / 255**
(`work/figma_picks_vs_preview.jpg`; what is left is font edges). The check found two preview slips, now fixed: the timer
fill was hidden in the Figma-check mode, and REPLAY! was 10 % small and 4 px high (now 33.1 px, the size of `Replay`).
The round LEVEL headshot, the tag tilt and the version line's spot (y 1059) came in with the picks and are in every video.

**One thing to know:** the frame's pictures are samples. The third card shows Tidewater under the FFA tag, but the game
only offers FFA on Testing Map (QueueConfig 11-07). The built screen draws each card's picture from its map + mode, so it
can't show that pair; the videos use the real trio. Your pictures stay as you set them.

**Videos and stills:** all nine videos and the page stills were re-rendered with the picks. The first round's are kept in
`videos/v1_before_picks/` and `page/stills_before_picks/`.

---

## 1. The reference

- **No recording this round.** The board was built (11-15) from one frame of another game's map vote (1:26 of a 6:36
  video). A single frame shows the look, not the motion, so the pace comes from your earlier choices:
  - controls: the FinalSettings pace you approved (11-02, D2): **every tween ≤ 300 ms, a whole open ≈ 0.7 s**;
  - the vote itself: your 10-22 map vote recording (11.4 s, measured frame by frame then):

| Moment | What happens (10-22 recording) | Measured |
|---|---|---|
| Timer | a bar fills from the middle outward, linearly | ≈ 12.4 s for the full bar at the video's rate (InkShot's vote is 10 s) |
| Each second | a white shine sweeps the filled part, left → right | 0.25 s, once per second |
| A ballot | a round headshot appears on the chosen card (a flat disc first, then the face) | — |
| Voters | they drift and nudge each other inside the card | slow, ≤ 10 px/s |
| Your pick | a white frame round the card the whole time | — |

- **What the reference never does:** no bounces on the whole screen, no drips. Kept here. (It has no card idle either; your
  10-22 D16 added one, and it stays as M15.)

---

## 2. Your earlier picks this plan keeps

From the 10-22 map vote (all 23 ★ picks were chosen then and are live in WIP):
- **10-22 D1** the vote runs on lobby servers *and* arcade match servers; the next match starts on the same server; Duels unchanged.
- **D2** a card is a map **and** a classic mode (CTF · TDM · FFA); the winner sets both. **D18** fixed order CTF · TDM · FFA.
- **D4** lobby players aren't pulled into the show; the lobby's Vote entry opens it. **D15** closing: lobby servers only
  (Esc / B / outside the cards); match servers have no close.
- **D5** REPLAY! on the card of the mode just played. **D7** the mode's short name on every card.
- **D6** the Top 3 podium stays behind the vote, blurred 14 px with an 18 % tint.
- **D8** the crowd rule (86 % / 74 %, then +N). **D9** 44 px headshots. **D10** white voter splats for everyone.
- **D11** keys 1 / 2 / 3. **D12** the bar is the countdown (no number). **D13** the reveal word NEXT!. **D14** the roulette for
  ties and no votes. **D19** a refused vote reverts. **D20 / D21** today's sounds; a quiet UiSplatIn for others' ballots.
  **D23** no drips.
- **D16** card idle: kept as live today (a glint crosses each card every 4.5 s, cards 0.6 s apart; the map picture drifts
  slowly in its overscan, 12 s × 9 s). Here it is M15.
- The vote always runs its full 10 s, even when everyone has voted (your 10-11 fix).

Other earlier picks:
- **11-13 (Gamemode Selector D23):** hover and pad focus use your white-outline **Selected look** (the same look as the HUD's
  held weapon card, the loadout and the inventory). Here that look is the **Selected · Legendary** card you drew.
- **10-13 / 10-22:** opening menus plays the SPAWN wipe, but the vote is not a menu you open: it keeps **no open wipe** (10-22).
- **11-17 (Weapons plan, round 3):** "Remove the ink splats within the plan". This plan starts **without ink effects**: no
  click splats, droplets or goo bursts (D9). The white voter splats stay: they are your design's content, not an effect.
- **10-12:** Reduce Motion is ignored game-wide. **11-02:** FredokaOne keeps Fredoka Bold's footprint (×0.91–0.93); not used
  here since your 11-17 switch to Luckiest Guy, which Roblox has as the same font (×1.0).

**Replaced by your 11-13 hover rule** (behind a switch, `HoverStyle = "Lift"` brings today's back): today's hover (a 3 px
white frame at 75 %, ×1.035, 4 px up, a ±2 % wiggle) and today's mark on your pick (a 4 px white frame + a breathing lavender
glow) both become your Selected · Legendary card (D2).

**Dropped because the new frame doesn't have them** (from the 10-22 design): the lavender VOTING title with stars, the
grey panel, its goo entrance, the lavender bar under the cards (the underline takes its job), the halftone and stars, the
lavender ring round your splat, the lock's lavender droplets and the winner's goo burst (D9). Nothing here reverses a pick:
the frame replaced the look, and the 10-22 behaviour stays.

---

## 3. How it will look in Roblox

- **Text:** **Luckiest Guy** everywhere on the board (your 11-17 change from Fredoka). Roblox has the same font
  (`Enum.Font.LuckiestGuy`), so TextSize = the Figma size: PICK A MAP / NEXT! 87.6, map names 39.1 (42.6 on the Selected look),
  mode tags 24 (26 on the Selected tilt), REPLAY! 32.8, pad hints 28, LEVEL 24.2, +N 24. PICK A MAP: white, a 4.2 px UIStroke
  #0C305B, and a shadow copy offset 3 / 6 in #082448 at 90 %. Map names: white with a soft dark shadow copy. The pad hints'
  ◀ ▶ stay FredokaOne (Luckiest Guy has no arrow glyphs). The version line: Montserrat.
- **The cards:** each card is a stack of pictures, so the map picture can change per option:
  - `Picture`: the option's map picture (`MapPictures.For(mapId, modeId)`, live), in a ClipsDescendants frame;
  - `Frame`: the card plate as one picture with a transparent window where the map shows, in two looks: **Rest** (your
    NonSelected navy plate) and **Selected** (your Selected · Legendary plate: white outline, slanted top, ×1.09);
  - `Shade` (the dark bottom gradient) and `Checker` (the 13 % checker texture) as shared pictures over the map;
  - live text and the voters on top. Roblox can't clip to a slanted shape, so the window in the plate picture does it.
- **The underline** is one picture (the wedge). Its fill is the same picture with a UIGradient whose transparency opens
  from the centre (the timer); the shine is a second UIGradient band.
- **Shadows and glows** are pictures (Roblox has no drop shadows): the cards' soft shadow is baked into the plate pictures,
  the winner's glow is its own picture.

**Screen tree** (built by `figma-roblox-ui-import --board`, then the binder):

```
MapVotingScreen (ScreenGui · Version "PickAMap" · IgnoreGuiInset true · ScreenInsets DeviceSafeInsets ·
                 ScreenPolicy: Results layer, order 49, cursor free — as today)
└─ Board (1920 × 1080, AnchorPoint 0.5 / 0.5, centred, UIScale = screen height / 1080; console × 0.92)
   ├─ Header
   │  ├─ Title        TextLabel "PICK A MAP" (LuckiestGuy 87.6, UIStroke 4.2 #0C305B) + TitleShadow
   │  ├─ Next         TextLabel "NEXT!" (hidden until the reveal)
   │  └─ Timer        Underline (ImageLabel, #E8F4FF 32 %) · Fill (same, white 92 %, UIGradient window) · Shine
   ├─ Cards (Card1 · Card2 · Card3, at x 302 / 742.9 / 1183.8, y 398.5, 400.3 × 279.4)
   │  └─ CardN
   │     ├─ Glow (winner, hidden) · Picture (ClipsDescendants) · Shade · Checker
   │     ├─ RestFrame · SelectedFrame (Transparency 1 at rest) · Shine (UIGradient band, masked by the frame)
   │     ├─ Content (UIScale 1 → 1.085 with the Selected look): Name · ModeTag · Replay · Voters (VoterSplat clones)
   │     └─ Hit (TextButton, the whole card)
   ├─ Level (top-right corner): Icon (your headshot) · Label "LEVEL n" · XPTrack · XPFill
   ├─ Version (bottom-right corner)
   └─ PadHints (gamepad only)
```

**Copy fixes** (the Figma's placeholders):

| In Figma | Becomes | Why |
|---|---|---|
| TIDEWATER PLAZA / TESTING MAP / TIDEWATER PLAZA | each option's map name, upper-case | the options change every vote |
| the voter avatars (your picture ×9) | each voter's Roblox headshot (44 px) | live ballots |
| LEVEL 1 | your level (D10) | the other game's HUD text |
| the build lines (another game's commit and branch) | InkShot's version line (D11) | not ours |
| no mode word, no REPLAY! | CTF / TDM / FFA tag + REPLAY! (D4, D5) | your 10-22 picks |

---

## 4. Every element → the game

(see `code_map/CODE_MAP.md` for the paths and snippets; ✅ live · 🆕 small client work · 🔧 a new system)

Most of what this screen does is **already live** in today's vote (`MapVotingScreenV2`, 10-22, with the 11-14 vote cooldown);
the new frame is mostly a new look on the same machine. The code map read the verified place dump of 2026-11-14.

| Part of your frame / behaviour | In the game | Status |
|---|---|---|
| The vote: lobby servers (bot rotation) + arcade match servers (Quick CTF / TDM / FFA), next match on the same server; Duels never | `RotationService` / `RotationMachine`; `MatchmakingService.MatchVote` via `MatchPlaceReceiver`; `QueueConfig.Arcade.NextMatchVote = true` | ✅ |
| Timing: the 20.35 s show, then a full 10 s vote, lock, the reveal ≥ 2 s, gone at the next match's intro | `RotationConfig` VoteDuration 10 / ResultsDuration 20.35; `MatchVote` `resultsLength()` = 30.35 | ✅ |
| Three cards, each a map + a mode, CTF · TDM · FFA, REPLAY! on the mode just played | `RotationRules.PickModeOptions`; `Vote.Options[i] = { Id "<Map>:<Mode>", MapId, ModeId, DisplayName, Replay, Votes, Voters }` | ✅ |
| Which maps: arcade CTF + TDM Tidewater, FFA Testing Map; lobby CTF / TDM the map not just played, FFA Testing Map | `MatchVote.listedMaps` (11-12), `RotationConfig.Maps`, QuickFreeForAll `MapPool = { "TestingMap" }` | ✅ |
| 2 or 4 options | `MapVotingScreenV2.layout(count)`: 2 centred, 4 at ×0.8, 1 = no vote (NEXT!) | ✅ logic · 🆕 art |
| Map picture per card | `MapPictures.For(mapId, modeId)` (Studio captures, preloaded at bind) | ✅ |
| Map name (bottom-left) | `option.DisplayName` ("Tidewater Plaza", "Testing Map"), upper-cased | ✅ · restyle 🆕 |
| Mode tag CTF / TDM / FFA (D4) | `VoteModel.modeShort` | ✅ data · 🆕 art |
| REPLAY! (D5) | `option.Replay`; sways ±3° | ✅ · restyle 🆕 |
| PICK A MAP title, NEXT! at the reveal | the title text is hard-coded "VOTING" / "NEXT!" | 🆕 |
| Underline = the timer (D3) | today's `Bar` logic: middle-out fill, a 120 px shine each second, last-3-s swell + flash, lock pop (`VoteModel.voteClock`) | ✅ logic · 🆕 re-skin |
| Card plates: Rest (navy) + Selected (white outline, slant, ×1.09) | today: `Mine` frame + `Glow`, `Focus` frame | 🆕 (two plate pictures + the morph) |
| White voter splats + 44 px headshots, wander, crowd + "+N", yours ×1.15 + ring | `VoterField` + `Templates.VoterSplat` (headshot `rbxthumb://type=AvatarHeadShot`) | ✅ · ring white 🆕 |
| Vote input: click / tap / pad A / keys 1–4 / change / own-card hop / refusal / cooldown | runtime `Pick` buttons; CAS `MapVoteKeys` at priority 3070; `OnVoteAnswer`; `VoteCooldown` (burst 5, 2 / s: a press over it does nothing) | ✅ |
| Pending vote | shown at once, cleared when the server agrees or after 2 s | ✅ |
| Close: lobby Esc / B / outside; arcade none | `_canClose` (not deployed and not a match server); `Outside` + `Shield` buttons | ✅ |
| Ties / no votes: the roulette landing on the server's pick | `VoteModel.rouletteCandidates` / `rouletteHops` (0.07 s ×1.22, 1.15 s) | ✅ · the hopping look 🆕 |
| Sounds | UiOpen / UiClose, UiHover, UiConfirm, UiDrip, UiSplatIn (35 %, ≤ 1 per 0.15 s), UiVoteTick, UiVoteLock, UiError, UiBack | ✅ |
| Blur + tint, the podium held behind | `MapVoteBlur` 14 px (match) / 8 px (lobby), tint 18 % / 12 %; `RoundEnd.HoldUnderVote` | ✅ |
| Card idle (M15) | today's picture drift + glint every 4.5 s | ✅ |
| LEVEL n + XP bar (D10) | data live: `store.Profile.Level` (1–100), `Xp`, `XpToNextLevel` (800 + 350 × level); this match's gain: `ResultsScreen.GetXp` (From / To / LeveledUp); the icon: `Ui.headshot(your UserId)`. **No screen draws a level badge today** | 🆕 badge (data ✅) |
| Version line (D11) | `Board.Version` ← `LoadoutModel.version` every 1 s ("v12544 (BETA) • United States • 31ms") | ✅ · restyle 🆕 |
| The build line in your frame (commit, branch, server id) | nothing in the place holds a commit or branch; `game.JobId` is shown nowhere | 🔧 (not recommended, D11) |
| Roblox's top-left buttons | CoreGui; keep the top-left 208 × 58 px clear (it is) | ✅ |
| Low graphics | SavedQualityLevel 1–3: no blur, glint, drift, shine, glow | ✅ |
| Phone layout (D17) | none today (the board just shrinks, k ≈ 0.35 on phones) | 🆕 |
| Screen slot | ScreenPolicy: Results layer, DisplayOrder 49, no open wipe, cursor free, Modal | ✅ |

Nothing here needs a new server system.

---

## 5. Motion: every tween

**Pace rule:** every control motion ≤ 300 ms; the whole open ≈ 0.7 s; the vote-only moments keep the 10-22 timings.
v = seconds since the screen opened.

| # | Moment | What moves | TweenInfo (time, style, direction, delay) |
|---|---|---|---|
| M1 | **Open** (end of the Top 3 show, no wipe) | Title fades in and drops 24 px; the underline draws out from its centre; the cards fade in, rise 46 px and grow 0.94 → 1, left → right; LEVEL slides in 30 px from the right; the version line fades in; pad hints last | Title 0.20 Quad Out (fade) + 0.26 Cubic Out (drop) · Underline width 0 → full 0.30 Cubic Out, delay 0.12 · Card *i*: fade 0.18 Quad Out, rise + grow 0.28 Cubic Out, delay 0.18 + 0.07 *i* · LEVEL 0.22 / 0.26 Cubic Out, delay 0.25 · version 0.30 Linear, delay 0.30 · hints 0.22, delay 0.42 |
| M2 | **Selected look** (hover, pad focus; your vote when nothing is hovered, D2) | The card's frame changes from Rest to your Selected · Legendary plate: it grows to the drawn Selected size (×1.086 wide, ×1.093 tall about its bottom-left, 7.6 px up) while the two frames cross-fade; the name, tag and voters grow ×1.085 with it | In 0.16 Cubic Out · out 0.14 Quad Out |
| M3 | **Press** (click, tap, A, key 1–3) | The card squashes and springs (the game's press) | UIScale 0.93 (0.06 Quad Out) → 1.06 (0.10 Quad Out) → 1 (0.10 Quad Out) = 0.26 s |
| M4 | **Your vote lands** | Your splat pops onto the card, ×1.15 with a white 3 px ring; your headshot pops 0.06 s later | Splat 0.2 → 1.12 (0.18 Quad Out) → 1 (0.12 Cubic InOut) · head 0 → 1.15 → 1 (0.15 / 0.12), delay 0.06 |
| M5 | **Change your vote** | Your splat lifts and flies to the new card on a 70 px arc, squashes as it lands; the old card returns to Rest | Flight 0.42 Cubic InOut · squash 1.15 × 0.88 for 0.07, back 0.15 Quad Out · pressing your own card: hop ×1.2 (0.09 Quad Out) → 1 (0.16 Back Out) |
| M6 | **Others' ballots** | Their splat pops like yours (no ring); they nudge apart and wander (today's `VoterField`); a crowd shrinks to 86 % / 74 %, then a +N splat; a leaver's splat fades and shrinks | as M4 · VoterField: soft circles r 25 px, wander ≤ 10 px/s, in the card's top 66 % (the preview draws a gentler stand-in) · sizes 0.20 Cubic Out · +N 0.3 → 1.12 → 1 · leaver 0.5 s |
| M7 | **Timer** (the underline, D3) | The fill grows from the underline's centre to both ends over the vote; each second a 120 px white shine sweeps the fill left → right; the last 3 seconds swell ×1.3 tall with a white flash | Fill Linear over the vote (10 s, from the server's `EndsAt − 10`) · shine 0.25 Linear per second · last 3 s: ×1.3 (0.09 Quad Out → 0.16 Quad In) + 35 % flash (0.25 Quad Out) |
| M8 | **Lock** (0 s) | The underline pops ×1.45 tall with a white flash, then fades; the cards stop taking presses | Pop 0.12 Quad Out → 0.18 Quad In · flash 0.30 · bar fades 0.30, delay 1.2 |
| M9 | **Roulette** (tie / no votes, from 0.1 s after the lock) | The Selected look hops between the tied cards (all three if nobody voted) and stops on the server's pick | Gaps 0.07 s ×1.22 each (≤ 0.26 s), ≈ 1.15 s, each hop = M2 · UiVoteTick at pitch 0.8 |
| M10 | **The winner** (0.15 s after the lock; after a roulette, at its last hop) | Winner: Selected look, UIScale 1.06 and 8 px up (≈ ×1.15 overall with the Selected look; today's ×1.1 on top would push into its neighbours), a white glow; its voters hop in turn. Others: UIScale 0.94, dim 55 %. PICK A MAP shrinks away as NEXT! stamps in | Winner 0.45 Back Out · glow 0 → 55 % (0.16) → 25 % (0.50) · voter hops ×1.18, 70 ms apart · others 0.30 Cubic Out · title ×0.8 + fade 0.12 Quad In · NEXT! 1.35 → 0.97 (0.16 Quad Out) → 1 (0.10) |
| M11 | **Out** (the next match's intro clears the vote, ≥ 2 s after the lock) | Everything fades, the cards shrink to 0.97; the blur lifts | 0.20 Cubic In · blur 0.30 Quad In, delay 0.10 |
| M12 | **A press after the lock** (or a refused vote) | The card shakes ±6 px | 3 swings in 0.24 s · UiError · nothing sent |
| M13 | **LEVEL** (D10) | This match's XP fills the bar; crossing a level fills to the end, the number stamps up, the bar refills | Fill 0.80 Cubic Out, delay 0.55 · level up: 0.60 Cubic InOut, stamp 1.3 → 1 (0.26 Back Out), refill 0.50 Cubic Out |
| M14 | **Close** (lobby servers only: Esc, B, click or tap outside the cards) | Everything fades, the cards shrink to 0.985; the blur lifts | 0.17 Cubic In · blur 0.25 Quad In · UiBack |
| M15 | **Idle** (10-22 D16, live) | A glint crosses each card every 4.5 s, cards 0.6 s apart; the map picture drifts slowly inside its window | glint 0.70 Cubic InOut a pass · drift: a 12 s × 9 s ellipse in a 1.06 overscan (in game; the preview's pictures are baked into the card art, so the videos show only the glint) |
| E1 | **Blur** (behind the screen) | The world blurs: the Top 3 podium 14 px + an 18 % #0B0816 tint; the lobby 8 px + 12 % | 0.40 Quad Out, from 0.15 s before M1 (live since 10-22) |

**In Luau** (one `PickAMapMotion` module holds this table as data; the binder only calls it):

```lua
-- PickAMapMotion.Select(card, on): M2. Both frames sit in the card; the content has a UIScale.
local SEL_IN  = TweenInfo.new(0.16, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out)
local SEL_OUT = TweenInfo.new(0.14, Enum.EasingStyle.Quad,  Enum.EasingDirection.Out)
local function select(card, on)
  local ti = on and SEL_IN or SEL_OUT
  TweenService:Create(card.RestFrame, ti, { ImageTransparency = on and 1 or 0, Size = on and card:GetAttribute("SelSize") or card:GetAttribute("RestSize") }):Play()
  TweenService:Create(card.SelectedFrame, ti, { ImageTransparency = on and 0 or 1, Size = on and card:GetAttribute("SelSize") or card:GetAttribute("RestSize") }):Play()
  TweenService:Create(card.Content.UIScale, ti, { Scale = on and 1.085 or 1 }):Play()
  if on and Motion.Shine then CardShine.Sweep(card.Shine) end        -- E3, D18
end
```

The voters' wander (M6) is a pure function of time in the binder's `Step` (no physics state), so every client looks the same
for the same ballots, and a late joiner sees the same picture.

### 5a. Effects (no ink, D9)

| # | Effect | Where | Roblox |
|---|---|---|---|
| E1 | The world blurs + an 18 % tint | behind the screen | Lighting BlurEffect + a tint Frame (live, 10-22) |
| E2 | Timer shine, once per second | the underline's fill | a UIGradient band tweened across (live I4) |
| E3 | Card shine when a card becomes Selected | over the Selected frame | `UI.CardShine` (PLAY's Legendary shine), one sweep 0.52 s Cubic InOut, delay 0.06 (D18) |
| E4 | Winner glow | behind the winner | a soft white glow picture, 0 → 55 % → 25 % |
| E5 | Last 3 s flash | the underline | 35 % white, 0.25 s (live I5) |
| E6 | Ballot pop | each voter splat | scale + the headshot pop; no droplets |
| E7 | REPLAY! sways | the REPLAY! tag | ±3° at 0.5 Hz with a ±4 % pulse (live I6) |

**Left out on purpose:** ink droplets, goo bursts and click splats (your 11-17 word, D9; one switch brings back the 10-22 set);
drips (10-22 D23); bounces on the whole screen; the 10-22 breathing glow on your pick (the Selected look replaces it).
**Kept:** the card idle (M15, your 10-22 D16).

---

## 6. Scaling: PC, console, tablet and phone

**The board rule:** the Board is your 1920 × 1080 frame, AnchorPoint 0.5 / 0.5, centred, scaled by the screen height
(the InkShot Scaler). The corner pieces hug the screen's corners on wide screens: Roblox's buttons top-left, LEVEL top-right,
the version line bottom-right.

| Device | Layout | What changes |
|---|---|---|
| PC 16:9 | the board at 100 % on 1920 × 1080 | — |
| Ultrawide 21:9 | the board centred; more blurred world at the sides | LEVEL and the version line move to the corners |
| Tablet 4:3 (touch, ≥ 500 pt tall) | the board centred; the 1317 px card row fits inside 1440 px | touch rules below |
| Console / TV | the board × 0.92 (title-safe), everything inside it; Roblox's buttons aren't drawn | pad hints under the cards (D16); the Selected look is the focus |
| Phone 19.5:9 (844 × 390 pt) | the card row fills 94 % of the width: each card ≈ 235 × 165 pt; the title ×0.62 (≈ 32 pt) | LEVEL and the version line hide (D17); names ≈ 21 pt |

**Gamepad:**
- Focus starts on your vote, else the middle card (10-22 B6).
- ◀ ▶ (D-pad or stick) move the Selected look; it stops at the ends (no wrap).
- A votes (M3 + M4/M5). B closes, only when the vote was opened from the lobby (D14). Nothing else is bound.
- The hint row reads Ⓐ VOTE · ◀ ▶ CHOOSE (+ Ⓑ CLOSE in the lobby).

**Keyboard:** 1 / 2 / 3 (and 4 when there are four cards) vote at once (10-22 D11; CAS priority 3070, under the emote
wheel's 3120, so the wheel still wins while it is open). Esc closes, lobby only.

**Two or four options** (today's layout rule): two cards sit centred in the same row; four sit at ×0.8; one option means no
vote (NEXT! at once).

**Touch:**
- The whole card is the hit area (≥ 165 pt tall on a phone, well over the 44 pt rule).
- The press shows on touch-down; the vote is sent on release inside the card; sliding off cancels.
- A tap outside the cards closes it, lobby only.

**Low graphics** (today's LowQuality flag): no blur, no card shine, no glow; the rest stays.

---

## 7. Building it (when you say go)

1. **Import** `2198:574` with `figma-roblox-ui-import --board` into `StarterGui.UI.Drafts.MapVotingScreen_PickAMap`, the tree in §3:
   both frame looks per card as pictures, the map Picture under them, Shade + Checker, live text.
   Since the ★ picks (11-17) the frame also holds the timer fill, NEXT!, the XP fill, the version line, the mode tags,
   REPLAY!, the 44 px headshots, your ring and the winner glow; the hidden ones (NEXT!, Pad Hints, Winner Glow, the timer
   shine, the old commit / branch / server id lines) import as `Visible = false` and the binder shows them. The card
   pictures are samples: the binder sets each card's picture from its map + mode (`MapPictures`).
2. **A V3 binder** `MapVotingScreenPickAMap` behind today's `MapVotingScreen` dispatcher (Version "PickAMap"). It keeps V2's API
   (`new`, `Step`, `GetDefaultSelection`, `Inspect`, `Click`, `OnVoteAnswer`, `Close`, `Reset`, `Destroy`) and reuses
   `VoteModel` + `VoterField` as they are, so the vote model, keys, close rules, refusals, the cooldown, the roulette and the
   lobby entry keep working. InkShotVote (V2) stays as the rollback, one attribute away. Gotchas the code map found:
   - the dispatcher only knows `Version == "InkShotVote"`: add a "PickAMap" branch (anything else binds V1 with a warning);
   - `MatchHud.votePayload` sends `{ OptionId }` only when `Inspect().Design == "V2"`; otherwise `{ MapId }`, which the
     server refuses. The new binder reports Design "V2" (same payload), or the gate learns "PickAMap";
   - park today's template as **`Drafts.MapVotingScreen_V2`** (that exact name), so `MapVotingScreenV2.spec` and
     `VoteCooldown.spec` keep running, and teach `rollback_all.lua` the new park order;
   - `HudScreens.spec` reads `Inspect()`'s `Design`, `Phase`, `Total`, `Options`, `BarFrac`, `MyVote`, `Winner`: keep them;
   - the ScreenPolicy entry stays (Results layer, order 49, no open wipe); its Pop transition is swapped for a plain fade so
     M1 reads on its own;
   - the client Preview scene still offers Tidewater · FFA (gone since 11-07): update it to the real arcade trio;
   - 27 screens are registered (the 10-22 note said 24).
3. **`PickAMapMotion`**: §5 as data; switches `InkFx = false` (D9), `CardShine = true` (D18), `PadHints = true` (D16).
4. **🆕 small client work:** the PICK A MAP / NEXT! title; the Selected look rule and the two plate pictures (D2); the
   underline re-skin of today's timer (D3); the LEVEL badge from `store.Profile` + `ResultsScreen.GetXp` + your headshot
   (D10); the version line's new place (D11); the phone layout as a `Phone` UIScale per group when the screen is under
   500 px tall (the go-live convention, D17); the white ring (D7).
5. **🔧 new systems:** none. (Only the Figma build line would need one: nothing in the place knows a commit or branch.)
6. **Go live** with `roblox-ui-go-live`: smoke test, specs, the swap, a playtest.
7. **Checks:** the importer's 11 screen sizes; Studio's device + gamepad emulation; a vote after a real arcade match and a
   lobby vote; your Player (Reduce Motion on) must look the same; specs for the Selected rule, keys, the timer and the swap.

---

## 8. Decisions (★ = recommended; the videos show the ★ choices) — every ★ chosen 2026-11-17 (the user: "Add the ★ picks")

| # | Question | ★ Chosen (11-17) | Not chosen |
|---|---|---|---|
| D1 | Which screen | **Pick A Map replaces today's vote** (Version "PickAMap"); InkShotVote stays as the rollback | keep today's vote |
| D2 | What the Selected look means | **one card at a time: the one under the pointer / pad focus, and your vote whenever nothing is hovered** (your 11-13 hover rule + the frame's one Selected card) | only your vote (hover = today's lift: ×1.035, 4 px up, a wiggle; `HoverStyle = "Lift"`) · only hover (your vote = just your splat) |
| D3 | The countdown | **the underline is the timer**: it fills from the middle, a shine each second, the last 3 s pulse (10-22 D12 + your recording) | a "0:10" number above the title · both |
| D4 | Mode on the cards | **keep the CTF / TDM / FFA tag** top-left (10-22 D7; two cards can share a map) | map names only, as drawn |
| D5 | REPLAY! | **keep it** on the card of the mode just played (10-22 D5) | none |
| D6 | Card names | **the map's name, upper-case, shrinking to fit 352 px** | as typed in Figma |
| D7 | Your splat | **×1.15 with a white 3 px ring** (the 10-22 ring was lavender, which this frame dropped) | lavender ring · no ring |
| D8 | Voter splats | **white splat + 44 px headshot, gentle wander, the crowd rule** (10-22 D8–D10) | 23 px as drawn · no wander |
| D9 | Ink effects | **none**: no droplets, goo bursts or click splats (your 11-17 "remove the ink splats") · switch `InkFx` | the 10-22 goo set |
| D10 | LEVEL | **your level and XP, filling with this match's XP** (M13; the data is live, no screen draws it yet) | static · leave it out (it came from the other game's HUD) |
| D11 | The build line | **InkShot's version line** (live on this screen today), bottom-right in your frame's style | your frame's commit / branch / server id (needs a new source) · none |
| D12 | Reveal word | **PICK A MAP → NEXT!** (10-22 D13) | keep PICK A MAP |
| D13 | Ties / nobody voted | **the roulette** (10-22 D14) | the winner at once |
| D14 | Closing | **lobby servers: Esc / B / outside the cards; match servers: no close** (10-22 D15) | an X button |
| D15 | Keys 1 / 2 / 3 | **on** (10-22 D11) | off |
| D16 | Pad hints | **Ⓐ VOTE · ◀ ▶ CHOOSE (+ Ⓑ CLOSE in the lobby) under the cards, gamepad only** | none |
| D17 | Phone | **the cards fill the width, the title steps down, LEVEL + the version line hide** | the plain board scale (cards ≈ 145 pt wide) |
| D18 | Card shine | **one sweep when a card becomes Selected** (`UI.CardShine`) | none · a looping shine |
| D19 | The winner | **pop + a white glow + the others dim** | pop only |
| D20 | Sounds | **today's cues** (UiHover, UiConfirm, UiDrip, UiSplatIn quiet, UiVoteTick, UiVoteLock, UiError) | new cues |
| D21 | Card order | **fixed CTF · TDM · FFA** (10-22 D18) | random |
| D22 | Behind the vote | **the Top 3 podium, blurred** (10-22 D6); the Figma's world picture is preview-only | — |

---

## 9. Files and ports

| Path | What |
|---|---|
| `source/figma_board_2198_574.png` | the Figma render the preview is checked against (`work/figma_vs_preview.jpg`: mean difference 2.2 / 255) |
| `source/figma_board_picks.png` | the frame with the ★ picks (11-17), checked against the `figma_picks` demo (`work/figma_picks_vs_preview.jpg`: 2.14 / 255) |
| `source/figma_board_luckiest.png` | the frame in Luckiest Guy (11-17, the current one), checked against `figma_picks` (`work/figma_lg_vs_preview.jpg`: 1.5 / 255) |
| `source/user_screenshot_1117.webp` | your screenshot of the frame |
| `code_map/CODE_MAP.md` | every element → the live code (read-only) |
| `preview/pickamap.js` | the engine: `PM.build`, the layouts, M1–M14, the effect switches (`PM.INK`, `PM.SHINE`, `PM.HINTS`) |
| `preview/demos.js` | figma (check), figma_picks (check with the picks), tour, buttons, voters, ending, console, phone, scaling, lobby |
| `preview/art/` | the six card looks (each map, Rest + Selected, exported from temporary Figma frames, deleted), the voter splat + your avatar (from the 10-22 vote), the level icon, Roblox's buttons, the Top 3 podium and lobby stills |
| `kit/`, `tools/render_videos.sh` | the preview kit and the renderer |
| `videos/` | the videos + posters (★ picks, Luckiest Guy); earlier rounds in `videos/v1_before_picks/` and `videos/v2_before_luckiest/`, their page stills in `page/stills_before_picks/` and `page/stills_before_luckiest/` |
| `page/` | the plan page (`index.html` = `work/page_head_template.html` + `work/page_stills.html` + `work/page_rest.html`), published at https://claude.ai/artifact/XbsD9wBeqKjwVFfqmWuX7r in two batches (60 MB of videos) |
| Ports | **9601** (videos) · **9602** (stills, frames, page checks) |
