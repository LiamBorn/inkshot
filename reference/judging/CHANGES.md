# JUDGING screen — WIP place changes (2026-10-02)

The end-of-match judge (UIController `Widgets/JudgeScreen`) now draws the authored template
`StarterGui.UI.JudgingScreen` (Figma "Splatoon UI" Group 314). It is animated like the reference clip
(`Screen Recording 2026-10-02 at 6.22.57 PM.mov`): the title pops in, the bar rises, the fills race
while the numbers shuffle, then "??.?%", the reveal, the splash, and the winner's stamp. It plays in every
team mode right before the VICTORY! / DEFEAT results screen. Free-for-all modes skip it.

Everything was edited directly in Studio (WIP place, group "NightKillerYT X LiamBorn"). Rojo is
installed in that Studio. If the place's scripts are synced from another source tree, apply the same
changes there or the next sync will overwrite them. The `.lua` files in this folder are byte-identical
to the Studio copies (checksummed).

## When it plays

- **Turf War**: the judge shows turf percentages.
- **Team Deathmatch, Capture the Flag, Duel**, and any other mode whose results carry two teams: it shows
  the final team scores as whole numbers. The hidden text is "??" instead of "??.?%".
- **FFA and Gun Game**: there are no teams in the results, so there is no judge and the results screen
  opens at once, as before.
- The judge starts when MatchResults arrives. At 5.1 s the results screen (VICTORY! / DEFEAT / draw)
  opens underneath it, and the judge fades out over it in 0.6 s.
- Server timing is unchanged: `MatchConfig.JudgeDuration` is 5.1 s, and the Results phase is
  5.1 + 12 s in every mode.
- The music follows the same rule: drumroll and reveal hit for every judged result, then the jingle when
  the results screen opens.

## Timeline (`JudgeModel.Timeline`)

| Time | Beat |
|---|---|
| 0 s | The backdrop dims, "JUDGING" pops in (0.2 s), and the three dots bob in turn. |
| 0.45 s | The bar rises in (0.2 s) with both team pills, their zeros ("0.0%" or "0"), and an ink blob at each end. |
| 0.8–2.3 s | The fills race from both ends to 43 % each; the numbers shuffle every 0.05 s. |
| 2.3–3.45 s | The numbers show "??.?%" ("??" for scores) while the fill fronts jostle. |
| 3.45 s | Reveal: the fills overshoot (easeOutBack 2.2, 0.55 s) to the real split a/(a+b), and the numbers count up (0.45 s). |
| 3.62 s | The fills meet: a white splash bursts at the meeting point and the blobs pop. |
| 3.75 s | The winner's stamp pops (0.35 s) under the winner's side; the loser's number and pill dim (0.25 s); the title fades out (0.25 s). |
| 5.1 s | The results screen opens; the judge fades out over 0.6 s. |

## Colours

| Part | Colour |
|---|---|
| Left fill, blob and pill | the viewer's team ink (`Directory:TeamColor`); spectators see the lowest team id on the left |
| Right fill, blob and pill | the other team's ink |
| Pill text | dark ink on light colours (relative luminance > 0.4, e.g. Lime, Lemon), white otherwise |
| Numbers | white with a black outline; the loser's fades toward grey (150, 150, 158) and 25 % transparency |
| Loser's pill | its ink, 60 % toward (70, 66, 82) |
| Stamp | the winner's ink with "<TEAM> WINS!"; a draw gets a grey splat (196, 196, 206), centred, "IT'S A TIE!" |
| Splash | white |
| Backdrop | (18, 14, 30) at 40 % transparency |

Team names come from the palette's ink names (TANGERINE / COBALT, BUBBLEGUM / MINT, and so on).

## Files

| Place path | Local copy |
|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Widgets.JudgeScreen` (rewritten on the template) | `JudgeScreen.lua` |
| `StarterPlayer…UIController.ViewModels.JudgeModel` (team scores, new beats) | `JudgeModel.lua` |
| `StarterGui.UI.JudgingScreen.BigText` ("?" glyph, glyph reuse, transparency) | `BigText.lua` |
| `StarterPlayer…Controllers.AudioController.MusicDirector` (judge for every team mode) | `MusicDirector.lua` |
| `ServerStorage.Tests.UI."JudgeScreen.spec"` (new, 10 tests) | `JudgeScreen.spec.lua` |
| `ServerStorage.Tests.UI."JudgeModel.spec"` (19 tests) | `JudgeModel.spec.lua` |

Tools: `make_glyphs.py` renders the "?" glyph from `font/Fredoka.ttf` into `glyphs/`.

## `ViewModels.JudgeModel`

1. **`JudgeData`**:
   - `Kind: "Turf" | "Score"?` (nil means Turf)
   - `ScoreA` / `ScoreB` for score judges; there, `FractionA/B` are each side's share of both scores
2. **`JudgeFrame`** new fields:
   - `BarIn`: 0..1 entrance of the bar, pills and numbers
   - `SplashAge`: seconds since the fills met, -1 before
   - `Dim`: 0..1 the loser dims; 0 on a draw
   - `TitleAlpha`: the title fades after the stamp
3. **`Timeline`** (all in seconds):
   - `BarIn` 0.45 (`BarInDuration` 0.2), `TitleEnd` 0.8, `GrowDuration` 1.5 (`GrowTarget` 0.43), `ShuffleInterval` 0.05
   - `SuspenseStart` 2.3, `Reveal` 3.45, `RevealBars` 0.55 (`RevealOvershoot` 2.2), `CountUp` 0.45
   - `Stamp` 3.75, `StampPop` 0.35, `DimDuration` 0.25, `TitleOut` 0.25, `Resolve` 5.1, `Fade` 0.6
4. **`JudgeModel.CollideAt`** = `Reveal + RevealBars / (RevealOvershoot + 1)` ≈ 3.62 s, the moment the
   overshooting fills first reach the split.
5. **`hiddenText(data)`** returns "??.?%" for turf and "??" for scores.
6. **`fromResults`**:
   - returns nil with fewer than two teams (free-for-all)
   - uses turf when both sides report `TurfFraction`; otherwise Kind "Score" with the team `Score`s
   - the left side is the viewer's team

## `Widgets.JudgeScreen`

- **API**: unchanged (`Start / Hide / IsActive / Elapsed / SetFrozenAt / GetFrame / Step / Destroy`).
  New:
  - `Inspect()`
  - `JudgeScreen.textOn(color)`
  - `JudgeScreen.new(ctx, template?)` (specs inject a template)
- **Gui**: the template is cloned into its own ScreenGui `InkJudge` (DisplayOrder `Overlay + 1`, so the
  results screen opens under it), built on the first `Start`.
  - Scripts are removed from the clone; the clone's own `BigText` module draws the numbers.
  - Stroke widths scale from each UIStroke's `BaseThickness`.
- **Static copy**: character spawns copy StarterGui into PlayerGui, and that copy of the template is
  forced off.
- **No template**: the widget warns once and keeps its clock, so the results screen still opens on time.

## `StarterGui.UI.JudgingScreen.BigText`

1. **"?" glyph**: added with fill `rbxassetid://83830212485306` and line
   `rbxassetid://92741740251709`. It was rendered from Fredoka Bold at the other glyphs' metrics
   (`make_glyphs.py`).
2. **`Set`**: reuses the `GlyphN` ImageLabels and destroys extras, so the shuffle does not churn
   instances.
3. **New `BigText.SetTransparency(container, t)`** fades every glyph.

## Template `StarterGui.UI.JudgingScreen` (edited)

1. **Renames**: the sides are now "viewer's team" and "other team" instead of fixed colours.
   - `LimeTeam` → `LeftTeam`, `MagentaTeam` → `RightTeam`
   - `LimeMarker` → `LeftMarker`, `MagentaMarker` → `RightMarker`
2. **`Percent` containers**:
   - `Align` Left / Right, 455 design px wide, beside their pill
   - re-rendered with `BigText.Set`
3. **`Bar.Track.LeftFill` / `RightFill`** are now Frames:
   - `ClipsDescendants`, anchored at their outer end; `Size.X` is the fill fraction
   - each holds an `Ink` ImageLabel with the original fill image (UICorner 0.5)
   - `Ink` has `Size.X = 1 / fraction`, so the ink keeps the full track's shape
   - `ScaleType` is Stretch; Tile showed a seam
4. **Added `Screen.Backdrop`**: (18, 14, 30) at 0.4 transparency, Size (2, 2) centred, ZIndex 0.
5. **Added `Judging.Stamp`**:
   - design rect (576, 800, 480×220), rotated −6°, ZIndex 40, aspect constraint 480/220
   - `Splat` ImageLabel `rbxassetid://120353194117625`
   - `Label` with `Shadow` and `Text` TextLabels (FredokaOne, UIStroke BaseThickness 6)
   - for a right-side winner the code mirrors it under the right side; for a draw it is centred
6. **Added `Bar.Splash`**:
   - the same splat image, white, rotated 12°, hidden, ZIndex 40, aspect 986/453
7. **`Enabled`** is still false.

## `StarterPlayer…UIController.Hud`

In `Destroy`, after `self._widgets.Death:Destroy()`:

```lua
			self._widgets.Judge:Destroy() -- so does the judge's
```

## `StarterPlayer…AudioController.MusicDirector`

- `hasJudge(results)` is true for every result with two or more teams that have a numeric `TeamId`.
  It used to be true for turf results only.
- The header and the `resultsCues` comment now say so.

## Tests

1. **`Tests.AudioFX."CueMapping.spec"`**:
   - new helper `freeForAll(winnerCombatant)`
   - new test "every team mode is judged (turf or team scores), free-for-all is not"
   - "modes without the judge" now uses free-for-all results
2. **`Tests.UI."JudgeModel.spec"`**:
   - "returns nil when no turf" is replaced by "judges the team scores when the mode reports no turf"
     and "returns nil without two teams"
   - new groups "team scores" and "reveal beats"
3. **`Tests.UI."ModeScoreSmoke.spec"`**: the TDM results test is now "judges a non-turf team mode by
   its scores, then opens the results sorted by them". It expects:
   - the judge active at 0.5 s
   - "3" / "2" revealed after another 4.0 s
   - VICTORY! 0.8 s later
4. **`Tests.UI."JudgeScreen.spec"`** (new, 10 tests) covers:
   - the template contract
   - the script-free gui and its clean-up
   - running without the template
   - team colours and pill-text contrast
   - zeros, then "??.?%" in glyphs
   - blobs riding the fill fronts
   - splash, stamp side and loser dim
   - team scores
   - a centred draw

## Verification

- **Edit-mode suite**: 2650 passed, 0 failed, 69 skipped.
- **Edit-mode previews** (screenshots in this folder):
  - `preview_t1.60_shuffle.jpg`, `preview_t3.00_suspense.jpg`, `preview_t3.69_splash.jpg`,
    `preview_t4.40_lime_wins.jpg`: Lime vs Magenta, turf
  - `preview_scores_cobalt_wins.jpg`: team scores 23 vs 30, right-side winner, mirrored stamp
- **Playtest**: PLAY → "DEV: TURF WAR VS BOTS", 60 s. Practice only warms up in the lobby now. From the
  client log:
  - 0 s: "0.0%", TANGERINE / COBALT pills
  - 1.1–2.0 s: shuffle
  - 2.6–3.0 s: "??.?%"
  - 3.5 s: count-up
  - 4.0 s: 36.4 % / 22.3 %, "TANGERINE WINS!"
  - 6.0 s: judge gone, VICTORY! shown (`ingame_victory_after_judge.jpg`)
  - a second match judged Bubblegum vs Mint at 32.7 % / 23.6 %
  - no UIController warnings or errors
- **Not playtested live**: a score judge in an actual TDM / CTF / Duel match. It is covered by
  `ModeScoreSmoke.spec`, `JudgeScreen.spec` and the score preview.
- **Side effect**: the playtests gave LiamBorn's Studio test profile (DataStore
  `InkwaveProfiles_Studio`) XP and unlocks. It went from level 2 to 4 and gained TwinfinDualies,
  TopknotHair and PopperBlaster. Live profiles are not touched from Studio.
