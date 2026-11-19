# A1 notes: GameplayScreen top bar, kill bar, kill feed (2026-10-11, HUD redesign)

Files:
- `a1/new/Client.Controllers.UIController.MatchHud.Screens.GameplayScreen.lua`: the complete file. It starts from
  base checksum 1205184646 and is now 3886 lines.
- `a1/specs/HudRedesignTop.spec.lua`: the new spec, for `ServerStorage.Tests.Hud.HudRedesignTop.spec`.
- `a1/tools/run_spec_local.lua`: a read-only Edit-mode runner. It runs specs against the LOCAL GameplayScreen and
  HudMotion through a FreshRequire-style loader, on detached copies, with no push. Point `GAMEPLAY_PATH` at
  `merged/…` to test the merge before pushing. Set `DRAFT_AS_LIVE = true` to see what the existing specs will see
  after the swap.

Everything new runs only when the ScreenGui has `Redesign == true`, read once in `new`. Without it, `self._rdTop` and
`self._hudMotion` are nil and every changed line takes its old path.

## Shared plumbing (owned by A1, A2 builds on it)

| What | Where |
|---|---|
| `local HudMotion = require(script.Parent.Parent.HudMotion)` | right after the `InkSplat` require |
| `Options.Motion: HudMotion.HudMotion?` | last field of `Options` |
| `Fields`: `_redesign: boolean`, `_hudMotion: HudMotion.HudMotion?`, `_rdTop: any` | right after `_teamColors: boolean,` |
| `local redesign = gui:GetAttribute("Redesign") == true` | `new`, right after `local root = …` |
| `_redesign = redesign`, `_hudMotion = if redesign then options.Motion else nil`, `_rdTop = if redesign then GameplayScreen._rdNew() else nil` | `new`'s fields literal, right after `_teamColors = …` |

**Naming (per the coordinator's fix):**
- The HudMotion instance is **`self._hudMotion`**.
- The base's `_motion: string` (MotionStyle "Splat" / "Goo") keeps its name and meaning.
- The require line is byte-identical to A2's, in the same place, so the merge collapses it. The trial merge has one
  copy.
- A2's `(self :: any)._motion` lookups must point at `_hudMotion` during the merge, as the coordinator planned.

**`_hudMotion` is nil without Redesign**, even if MatchHud passes `Motion`. This keeps every Pose call inert on the
old screen.

## What changed, per item

1. **R3a grey splatted cards** (`stepCards`, `paintCard`):
   - A card's grey goes 0→1 in `CardGreyIn` (0.25 s) and back 1→0 in `CardGreyOut` (0.3 s).
   - The blob is painted `cardInk(ink, grey) = lighten(ink, 0.1):Lerp((118,116,132), 0.9 * grey)`.
   - The gloss dims through `ImageColor3`: it is tinted toward the blob by 0.5 × grey, which looks the same as half
     its alpha. It is not done with transparency because UiScreens fades restore transparencies.
   - The photo greys `WHITE → (110,110,120)` by grey. It used to snap.
   - With Redesign, `drawCard` no longer paints the blob, colours the photo or toggles the X.
   - Alive is read from the Store every frame, so it does not wait for the bar's 0.2 s refresh.
2. **R3b your card** (`stepCards`):
   - `YouRing` and `YouRingEdge` are found with `FindFirstChild(name, true)` and shown only on the card whose slot
     `IsLocal`.
   - With Redesign, `stepCards` is the **only writer of `HudCard`**. It writes:
     `YouScale (1.08 local) × Pose(CardN) × appear × punch(kill, 1.18) × punch(back in, 1.14)`, only when the value
     changes.
   - To make that possible, `_stepSplats` no longer writes the card's scale (it still launches the kill droplets), and
     `_stepBar` no longer runs its 0.55→1 TweenService pop. A new card lands with the kit's Dot instead (`appear`),
     unless its intro pose is moving.
3. **Splat / back-in** (`stepX`, `splatDroplets`):
   - Splatted: the X shows and stamps (`HudMotion.stamp(age, 1.8)` on its own "HudMotion" UIScale). Four droplets fly
     0.05 s later, using the `_stepSplats` card spray with radius 0.4 × card width, Distance {0.1, 0.5}, Size {7, 14}.
   - Droplet ink: the killer team from the feed event, taken from `OnElimination`, which records
     `Splatters[victimId]`. A sea death with no killer uses the feed's cause grey. If the event has not arrived
     within 3 s, the other team's ink is used.
   - Back in: the X dries with `InkSplat.dry`, its transparency is written only while drying, then it hides and its
     authored transparency comes back. The card punches ×1.14.
   - If more than 1 s passes without a frame (the HUD was hidden, e.g. your own death screen), changes show at once.
     There is no catch-up stamp or droplets.
4. **Lead change** (`stepScores`):
   - The leader is a team id; 0 means a tie. When the leader changes to a non-zero team, that team's score box `Blob`
     plays `HudMotion.Shine` (0.7 s, Width 0.18, Strength 0.7) at `now + 0.3`.
   - The first look is silent, and so are resyncs and reduced motion.
   - Following the preview's rule, going from a tie to a lead also shines. That includes the first point of a match
     (0:0 → 1:0).
   - Both shines are made in `_rdBind`.
5. **R7 clock**:
   - **Heat overlay.** "Heat" is an ImageLabel child of `Top.TopBar.Timer.Splat`. It copies the splat's image fields,
     uses `RED` (238,42,70), has `Archivable = false`, and starts at ImageTransparency 1 / hidden. Its ImageTransparency
     is `1 − clockHeat(left) × 0.9`, written only when the heat changes by more than 1e-3. `clockHeat` gives
     0.25 × (1 − (left − 10)/20) for 10 < left ≤ 30, and 0.55 + 0.15 × flash in the last 10 s. The flash is
     `1 − secondAge/0.3`, with secondAge = `TimerModel.wholeSeconds(left) − left`.
   - **Number stamp.** In the last 10 s the number stamps through the Time text's existing `HudPop` scale:
     `clockStamp = HudMotion.stamp(secondAge, 1.4)`. With Redesign, `_stepTimer` skips `Ui.pop(timer, 1.35, 0.32)`.
   - **Number colour.** ClockPink (255,120,130) when `wholeSeconds ≤ 3`. Otherwise it stays as today: yellow in the
     last minute, red in the last ten seconds (see the assumptions).
   - **Minute marks.** 1:00 and 0:30 are detected as the shown whole second crossing the mark, at most 2 s per frame,
     so a jump does not punch. The `Top.TopBar.Timer` "HudMotion" scale then gets `InkSplat.punch(age, 1.1)` at kit
     speed, multiplied with the Timer pose.
6. **R5 feed**:
   - `FeedModel.new(4)` with Redesign. Rows are built as `self._feed.MaxItems + 1` (6 as before without Redesign, 5
     with it).
   - Each row gets a `HudMotion.Shine` on its `Shine` image (0.55 s, Width 0.2, Strength 0.55), with a copy of the
     art's UICorner on the overlay.
   - `_layoutFeed` records `RowShineAt[row] = item.CreatedAt + 0.12` for fresh rows when `animate`. The step plays it
     once. Rows that arrived while the HUD was hidden play in the past, so they are invisible.
   - The springs and the yellow outline are unchanged.
7. **Presence**:
   - **Timer**: `Top.TopBar.Timer`, through a "HudMotion" scale times the minute punch.
   - **ScoreL / ScoreR**: the box's `HudPop`, as pose × the point's punch. `_stepSplats` keeps writing the punch alone
     when no pose is active. The box's turn is added in `_stepWiggle` (authored + wiggle + pose).
   - **Goal**: `Top.GoalLabel`, "HudMotion" scale.
   - **Mode**: `ModeLabel`, "HudMotion" scale.
   - **Card1..10**: the card in that slot, inside the `HudCard` composition above. Its turn is added in `_stepWiggle`,
     though it is always 0 because Dot has no turn.
   - **Feed**: `KillFeed`, "HudMotion" scale.
   - Rotation is the authored value plus `Pose.Rotation`. Values are written while Busy, then once at rest.
   - Without a HudMotion every pose is at rest and nothing is written. The existing "no HudPop after the first
     scores" check still holds.

## Anchors used (for the 3-way merge)

Only these regions outside the new section changed:
- the requires;
- `Options`;
- `Fields`: the new lines after `_teamColors`;
- `new`:
  - the `redesign` local;
  - the 3 literal lines after `_teamColors`;
  - the `_feed` line;
  - the `_motion` style line, which gains `and not redesign`;
  - the row loop bound;
  - a 4-line `_rdBind` call right after the kill-feed rows block, before `-- Crosshair:`;
- `_stepTimer`: the pink colour and the pop gate;
- `drawCard`: the signature and 3 gates;
- `_stepBar`: 2 `drawCard` calls and the appear gate;
- `_stepSplats`: the style line and the card scale gate;
- `_stepWiggle`: 2 rotation lines;
- **the new section**, `-- Redesign: top bar, kill bar, kill feed`, inserted just before `-- Kill feed`;
- `OnElimination`: the splatter record;
- `_layoutFeed`: the row shine time;
- `Step`: one line after `self:_stepFeed(frame)`;
- `Reset`: after `self._barVersion = -1`;
- `Inspection` and `Inspect`: `RedesignTop` at the end;
- `Destroy`: at the end.

A trial `git merge-file` against A2's in-progress copy gave **0 conflicts**, both before and after the rename. The
merged file has a single HudMotion require. A2 reads `(self :: any)._motion` for the HudMotion; point it at
`_hudMotion` in the merge.

New public names on `GameplayScreen`:
- Constants: `RedesignFeedRows`, `CardGrey`, `CardGreyMix`, `CardGreyIn`, `CardGreyOut`, `DeadStampFrom`,
  `DeadDroplets`, `BackPunch`, `YouScale`, `LeadShineDelay`, `LeadShine`, `FeedShineDelay`, `FeedShine`,
  `ClockPink`, `ClockStampFrom`, `ClockPunch`, `ClockMarks`.
- Pure functions: `clockHeat(left, steady?)`, `clockStamp(left)`, `cardInk(ink, grey)`,
  `cardGrey(from, to, age, length)`, `leaderOf(...)`.
- Internals: `_rdNew`, `_rdBind`, `_stepRedesignTop`, `_rdTurn`, `_rdCardTurn`, `_rdReset`, `_rdInspect`,
  `_rdDestroy`.

`Inspect().RedesignTop` is nil without Redesign. With it, it returns:
- `Cards`, in slot order, each with `{ Name, Id, Slot, Local, Ring, Grey, Dead, Scale }`;
- `FeedRows`, `LeadShines`, `LeadSide`, `Heat`, `ClockStamp`, `ClockPunchAt`, `FeedShines`.

## Assumptions and choices (please veto if wrong)

- **Mode is held at rest on touch.** `MobileController` polls `ModeLabel`'s live AbsolutePosition and AbsoluteSize,
  including descendants, every 0.2 s on touch, and lays out the MAP, Settings and Inspect buttons under it. The Stamp
  landing (0.001 → ×1.6 → 1) would make those buttons jump at every match start. Goal, the scores, the cards and the
  feed still land on touch.
  **A2 / coordinator:** the same poll reads the **minimap card's** rect, so A2's `Map` pose has the same problem on
  touch.
- **MotionStyle "Goo" is ignored with Redesign.** `_motion` (the style string) is always "Splat" there. The redesign is the
  ink-splat motion language, and Goo's TweenService bumps would fight the frame-stepped HudPop and HudCard writes.
  Goo still works on a screen without Redesign, which is the PLAN's rollback.
- **Timer text colour.** The brief only adds pink at ≤ 3 s, so 4–10 s stays today's RED and the last minute stays
  YELLOW. The preview drew the number white; it never modelled today's colours. The text keeps its dark stroke over the
  red splat.
- **Reduced motion.** Grey changes still fade, as colour. The heat shows without its per-second flash. There are no
  stamps, punches, landings, droplets or shines; the X just shows and fades out.
- Runtime UIScales created here are named "HudMotion" and set `Archivable = false`. The heat overlay, the shine
  overlays (via HudMotion) and the UICorner copies are also not archivable.

## For helper C (MatchHud)

- Pass the HudMotion as `Motion = motion` in `GameplayScreen.new{…}`.
- Call `motion:Intro(at)` when the HUD shows at match start, with **the same clock as `FrameInfo.Now`**
  (MatchHud's `self._now`). My lane uses only Intro keys. `Reland` doesn't touch them, and nothing else is needed from
  C for the top.
- `GameplayScreen:Reset()` doesn't clear the HudMotion.

## For the coordinator

- Install `MatchHud.HudMotion` before the new GameplayScreen: it is required at load.
- The new spec skips with a reason if neither the live screen nor `Drafts.GameplayHUDScreen_Redesign` has
  `Redesign = true`.
- Tests run here (Edit, read-only, through `tools/run_spec_local.lua`):
  - `HudRedesignTop` passes 7/7 on the draft. All of this was re-run after the `_hudMotion` rename.
  - With A1's file and Redesign off, these all pass:

    | Spec | Passing |
    |---|---|
    | HudScreens | 39 |
    | HudPolish | 19 |
    | HudText | 7 |
    | Leaderboard | 12 |
    | HudData | 12 |
    | DeathFlow | 25 |
    | TouchLayout | 21 |
    | MapHint | 4 |

  - A negative control (a broken expectation) failed as it should.
- **At the swap** (the draft becomes the live screen), with A1's code only, `HudScreens.spec` has exactly 2 expected
  failures, both from R5's 4 rows:
  - "lists eliminations newest first …": expects 5 rows.
  - "draws every row complete …": pushes 5 rows and expects all 5 listed and drawn.

  Update them to `GameplayScreen.RedesignFeedRows` and drop the oldest expected line, or set
  `gui:SetAttribute("Redesign", false)` in those two tests. HudPolish and HudText pass with the draft as the live
  screen.
- No change to HudMotion is needed. Two small ideas for later:
  - an option for `HudMotion.Shine` to round its overlay like the source's UICorner (I add the copy myself);
  - a `reduced` argument on `HudMotion.stamp` (I gate it myself).
