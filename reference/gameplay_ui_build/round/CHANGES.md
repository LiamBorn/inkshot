# FinalV5 build, piece E "round" (2026-11-18)

Contract: `../CONTRACT.md` § E. Plan: `reference/gameplay_ui_plan/PLAN.md` §1, §5 M15–M19, E1, E3, E4, §8 D4, D7,
D14–D17, D19, D29. Everything is feature-detected on FinalV5 template parts; FinalV4 (live) behaves as before.

## What changed

1. **Duel round end (D14–D17, M16–M19, E3, E4)**: new module `MatchHud.Screens.GameplayHUDNew.RoundEnd`.
   - **Host.** `GameplayHUDNew.Final.Roster` builds it when the template has `Screen.RoundEnd` (V5 only; nil elsewhere).
     Roster gets every MatchHud event through `GameplayHUDNew:OnEvent -> Final -> children`, before MatchHud's own toast,
     so no MatchHud hunk was needed.
   - **RoundOver banner.** WinnerTeamId against `store:LocalTeam()` gives ROUND WON / LOST / DRAW.
     - Small "ROUND": LG, #3D3141 at 72 %, fades in over 0.1 s Quad Out starting at +0.12 s.
     - Big word: slams UIScale 2.4 → 1 in 0.14 s Quad In. It has a UIGradient (top to bottom), a 6.5 UIStroke and a
       shadow copy offset 1.5 / 4.5 px in the edge colour.
     - Colours: WON #5EFBC2→#45D2F6 / #0E4C4E, LOST #FF9AA8→#F83F54 / #5C1322, DRAW #F2F3F5→#A3A8B5 / #2B2F38.
   - **WON's flash (`Overlays.RoundFlash`, under the HUD).**
     - Glow #1ED769: shows at once, holds 0.25 s, fades over 1.4 s Linear.
     - Streaks: UIScale 1 → 1.06 in 0.6 s Quad Out, fading over 0.6 s Quad In from +0.08 s.
     - SpeedLines: start at 10 %, fade over 0.8 s Quad Out from +0.1 s; they grow half as much as the streaks.
     - LOST and DRAW have no flash.
   - **The band row.** The banner's toast ("ROUND OVER!" / "ROUND DRAW!") is not shown. RoundEnd writes `RoundEndTook` /
     `RoundEndTookAt` on the Screen frame, and `HudCallouts:Notify` skips that toast (same text, within 1 s).
   - **The hold (M18).** The words go:
     - at once when the HUD has been away for 0.75 s or more while they hold (your death screen and its wipe);
     - at once at the next RoundStart;
     - with a 0.3 s Quad Out fade when the duel ends (a phase past FinalPhase: FINISH! / TIME'S UP! take over);
     - with the same fade after 14 s at most.
   - **Found in the code.** Between Duel rounds a survivor gets no SPAWN wipe: MatchMachine `RespawnCombatant` re-spawns
     a living fighter and RespawnFlow stays Idle. On the winner's screen the words therefore hold until the next round
     starts (4–12 s), where the video holds about 3 s until its dissolve.
   - **A splatted viewer** (your CombatantEliminated in this round) gets no words: the death screen hides the HUD, and its
     wipe would take them. The band row is still dropped.
   - **MATCH POINT (D15, M19).** Shown at a RoundStart when a TeamScores entry equals ScoreLimit − 1 (none at the limit),
     and also in sudden death.
     - Small "MATCH" and big "POINT" in WON's colours.
     - UIScale 1.3 → 1 in 0.15 s Back Out; MATCH fades in over 0.12 s.
     - Holds 2.6 s, then fades over 0.3 s Quad Out.
     - That RoundStart's "ROUND n" band row is not shown, because it would sit under the words. Other round starts keep it.
   - **Top 10 (D17).** The whole row fades out in 0.15 s while the words show and comes back in 0.15 s; a cover or the next
     round brings it back at once.
     - Includes MATCH POINT, which sits on the row too.
     - Roster multiplies its card alpha, the trophy and the spray layer.
   - **The shared spot.** `RoundEndSpot = true` on the Screen frame while the words show. HudCallouts ORs it into
     `SpotCallout`, so Announce's band rows give way as for a call-out. The last-10 s countdown ring and the quest call-out
     wait too.
   - Hidden while the big map is open.
2. **Hit flash E1 (D4)** in `GameplayScreen.HitInk`.
   - **Trigger.** With `Screen.HitFlash` present, every hit on you (`GameplayScreen:OnDamaged`) restarts the flash from
     its current alpha.
   - **Timing.** Up to full in 0.05 s Quad Out, holds 0.12 s, gone in 0.26 s Quad Out.
   - **Hidden** under the open map, and cleared on Reset.
   - **Goo off.** The V5 template sets `EnemyInkBorder.HitGoo = false`. That switch now also stops the drops a hit sends
     down the goo; the in-ink drops stay. The damage arrows, low-HP edges and contrast pulse are untouched.
   - **Not flashed.** MatchHud calls `OnDamaged` only for hits with a source position (unchanged), so sourceless
     environment / system damage (sea splats) does not flash.
3. **Kill feed (D7, D19, M15, D29)** in `GameplayScreen.StripFeed`. The switches are on V5's `Screen.KillFeed`:
   - **`Enter = "Slide"`.**
     - Enter: the whole row comes 40 px in from the left and fades in, 0.3 s Cubic Out. No strip wipe, » pop, stamp,
       shine or shimmer.
     - Step: older rows step up one row in 0.2 s Cubic Out.
     - Leave: 40.5 px left (Quad In) while fading (Quad Out) over 0.3 s, as the preview's `ui.killRow` does.
   - **`Rows = 4`.** `StripFeed.rowsFor` sizes GameplayScreen's FeedModel queue; StripFeed also draws only the newest
     Rows items.
   - **`YouStrips = false`.** Your splats use the dark strip; your name is yellow #FFDE36 and the other names are in their
     inks. No gold / red strip and no pop.
   - **`RowsScale = 1`.** The rows draw at the board's 1x (live x0.92), with their bottom-left corner on the KillFeed
     frame's.
     - The V5 frame moved so that corner is the board's newest row: (33, 907.3). `PositionV4` keeps the old spot.
     - Why: A's new slanted health bar starts at y 935 with its "200" right-aligned to x 371.6, and the live rows
       (933–961.5) would sit on it. The board draws the feed above the bar (rows 770–907, 35.7 apart).
     - TouchPosition is unchanged: on phones the rows sit at the same spot, 8.7 % bigger.
   - **Font.** The template's own (the hidden Kill1 row's labels): Luckiest Guy on V5. Widths fall back to a measured LG
     advance table.
4. **Fonts (D29).** HudCallouts and Roster now use the template's own font, so FinalV4 keeps FredokaOne.
   - **HudCallouts.** `HudCallouts.fontOf(Callout)` reads the call-out's labels. It drives TextService measuring
     (`calloutLine` gained an optional font) and the quest call-out's labels: Luckiest Guy on V5.
   - **Roster.** Runtime-built labels take the CardTemplate's label font.

## Scripts (bytes / checksum `(h*31+byte) mod 2^32`), before → after

Every push was checked against the pull first, re-checksummed after, and compiled (`loadstring`).

| Script | Before | After |
|---|---|---|
| `MatchHud.Screens.GameplayHUDNew.RoundEnd` (new ModuleScript) | — | 25388 / 1569530526 |
| `MatchHud.Screens.GameplayScreen.HitInk` | 28501 / 1207056114 | 32414 / 2818326021 |
| `MatchHud.Screens.GameplayScreen.StripFeed` | 62109 / 3442996267 | 70014 / 408380361 |
| `MatchHud.Screens.HudCallouts` | 60550 / 3733859118 | 64404 / 4102118166 |
| `MatchHud.Screens.GameplayHUDNew.Final.Roster` | 67129 / 4175451668 | 72321 / 2240123517 |
| `MatchHud.Screens.GameplayScreen` (hot file, 2 hunks) | 107111 / 632580712 | 107630 / 2820394701 |
| `MatchHud` (hot file) | 166381 / 2728395085 | unchanged |
| `ServerStorage.Tests.Hud.FinalV5Round.spec` (new) | — | 34966 / 479828830 |

Copies: `before/`, `after/` (exact), `code/FinalV5Round.spec.lua`, `code/hunks/*.json` (the exact multi_edit hunks;
`code/mkhunks.py` regenerates and replays them).

### Hot-file hunks (GameplayScreen only; MatchHud untouched)

1. `GameplayScreen.new`, the FeedModel queue (one line, feature-detected):
   ```lua
   -- before
   _feed = FeedModel.new(StripFeed.Rows, StripFeed.Life),
   -- after (+2 comment lines)
   _feed = FeedModel.new(if type((StripFeed :: any).rowsFor) == "function" then (StripFeed :: any).rowsFor(Ui.gui(root, "KillFeed")) else StripFeed.Rows, StripFeed.Life),
   ```
2. `GameplayScreen.OnDamaged`, first lines (feature-detected; FinalV4 has no HitFlash, so `Flash` does nothing there):
   ```lua
   -- (2026-11-18, FinalV5 E1) the red edge flash on every hit (HitInk draws it only on a screen with Screen.HitFlash)
   local flashInk = self._hitInk :: any
   if flashInk ~= nil and type(flashInk.Flash) == "function" and not self._mapOpen and type(amount) == "number" and amount > 0 then
   	hitCall(self, "Flash", now)
   end
   ```

## Template (draft `StarterGui.UI.Drafts.GameplayHUDScreen_FinalV5`), builder `template_round.lua`

The builder is idempotent: it deletes and rebuilds only these parts and rewrites its attributes. It was run once, at
19:5x on 11-18.

- **`Screen.RoundEnd`**: a section at centre (960.5, 274.05), 360 × 140.1. It has a UIAspectRatioConstraint,
  `DesignW/H` and `FigmaNode` (2352:156 + 2393:2/5/8), ZIndex 14, and is hidden.
  - `Small`: the board's 131 × 41.6 widened to 220, so MATCH fits.
  - `Big`: 360 × 89.1 (widened from 199 for POINT), with a `Pose` UIScale, a `Shadow` and a `Text` (UIGradient
    "Gradient", UIStroke "Edge" 6.5 with BaseThickness).
  - Luckiest Guy with TextScaled; LG's line is exactly 1.0 × its size, so the boxes give the board's 41.6 / 89.1 px.
- **`Screen.HitFlash`**: an ImageLabel (rbxassetid 86572279402622) tinted #FF283C, full screen, ZIndex 40 (above every
  Screen child; the highest was 30), hidden. It stretches with the screen, so no aspect lock.
- **`Overlays.RoundFlash`** (ZIndex 3, over the scrims, under Screen):
  - Glow: 134295142178160, #1ED769.
  - SpeedLines: 93583207684728, with a Pose.
  - Streaks: 97189296848927, with a Pose.
  - All full screen and hidden.
- **`Screen.EnemyInkBorder`**: `HitGoo = false` (+ `HitGooNote`).
- **`Screen.KillFeed`**:
  - Attributes: `Enter = "Slide"`, `Rows = 4`, `YouStrips = false`, `RowsScale = 1`, `V5Note`.
  - Position: centre (223, 855.3), so the bottom-left is (33, 907.3).
  - `PositionV4` = the old {0.1203, 0}, {0.8421, 0}.

## Specs

- **`Hud/FinalV5Round`**: 10 / 0 / 0.
  - The plan's numbers (pure).
  - WON / LOST / DRAW, the flash only on WON, the band row taken.
  - The hold until RoundStart, a cover, the duel's end and HoldMax; the top 10 out in 0.15 s and back.
  - MATCH POINT at 2–1, 1–2 and sudden death; a ROUND WON replaces it.
  - A splatted viewer and a viewer with no team see nothing.
  - HudCallouts: the skip, the stale take, SpotCallout, the LG measuring; V4 keeps FredokaOne.
  - The hit flash's timing and restart, no flash with the map open, cleared on reset, no goo / drops on V5.
  - The V5 kill feed: 4 rows at the board's spot, the slide in / step / leave, your dark strip with your name yellow,
    GameplayScreen's queue of 4.
  - FinalV4 unchanged: no words or flash, the goo, FredokaOne, 5 rows, x0.92 at (41, 961.5), the gold strip.
- **Neighbours, all green.**
  - Hud: StripFeed 18, HudPolish 12, HudRedesignAim 7, HudRedesignCallouts 8, FinalAnnounce 29, GameplayShowcase 15,
    FinalRoster 21, GameplayHUDNew 11, HudScreens 37, FinalHud 6, FinalXPFeed 21, HudData 20.
  - Other: Quests/QuestBurst 13, Quests/QuestToast 11, CrossPlatform/TouchLayout 25, Audit/Hud/HudFrameWork 4,
    Audit/Hud/HudLifecycle 4, Audit/Gameplay/ModularFormat 2.
- **After the swap** (the live template becomes V5), two specs that read the live `UI.GameplayHUDScreen` will see V5
  behaviour. Retarget them to the parked FinalV4 or update their expectations:
  - `Hud/StripFeed`: FredokaOne (l. 387 / 709), (41, 961.48) and the touch rows (l. 665–680, 717–720; `Rows[5]` with 4
    rows).
  - `Hud/HudPolish`: the goo and the hit drops (l. 369, 488; V5 has `HitGoo = false`).
  - Also re-run `Hud/` and `CrossPlatform/TouchLayout`: the PC KillFeed moved up 54 px.

## Visual check

**Not done.** The Mac's screen was locked during the window (loginwindow in front, `CGSSessionScreenIsLocked`), so Studio
drew nothing and `screen_capture` timed out.
- The preview copy was built once (`StarterGui.RoundPreview_E`, non-Archivable) and removed at once. StarterGui holds
  only `UI`.
- **Recipe:** `code/preview_round.lua`. It builds a V5 copy driven by the real modules through FreshRequire on a fixed
  clock, with MODE build / won / lost / point / hit / feed and **remove**.
- **To compare against:**
  - WON at +0.2 s: `source/frames/won_full_161.4-164.4s.jpg` (162.0–162.2 s) and `won_top_…`.
  - MATCH POINT: `matchpoint_215.6-219.6s.jpg`.
  - The hit flash: `redtint_122.8-124.8s.jpg` (123.0–123.1 s).
  - The feed: `killfeed_top_190.6-192.6s.jpg` and the board crop (rows 770–907, x 33).

## Owed

- **Edit capture.** The visual check above, once the screen is unlocked.
- **Live Duel (lead).**
  - WON: the flash and slam on the frame of the round end.
  - LOST and DRAW: with a time-out round.
  - The words gone at the next round.
  - MATCH POINT at 2–1, under / over the trip stamp "ROUND n" (MatchTripController, DisplayOrder 56, centre (960, 478)).
  - The top 10 out and back.
  - No "ROUND OVER!" band row.
  - The final round with FINISH!: the words fade in 0.3 s.
  - A splatted loser: nothing after the respawn wipe.
- **Live TDM.**
  - The hit flash under fire (a new hit restarts it).
  - No goo.
  - The 4-row feed at the board's spot above A's health bar.
  - Your splat on the dark strip with your name yellow.
  - The phone layout.
