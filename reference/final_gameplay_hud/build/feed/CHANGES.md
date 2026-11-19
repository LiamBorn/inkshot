# FinalGameplayHUD build: feed piece (2026-10-21)

The kill feed in its new place for the FinalGameplayHUD: PLAN.md §11 F1-F5, decisions D1-D5 and D29, CONTRACT.md "feed".
This piece owns two scripts:
- `StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayScreen.StripFeed`
- `ServerStorage.Tests.Hud.StripFeed.spec`

Nothing else was changed. GameplayScreen, the templates and every other script are untouched.

## Checksums (`(h*31+byte) % 2^32`)

| Script | Before (pulled 16:15) | After (live) |
|---|---|---|
| StripFeed | 55096 / 1068971436 | 85296 / 3507300964 |
| Tests.Hud.StripFeed.spec | 38704 / 3045946658 | 63147 / 332716689 (62761 / 1317393535 before the swap fix below) |

- Exact copies: `before/` and `after/`. Both after copies were pushed with `multi_edit` exact-string hunks.
  - StripFeed went through checksum-checked batches.
  - The spec's name has a dot that multi_edit can't address. It was renamed for a few seconds to `StripFeedSpecEditing`, edited, checked and renamed back.
- Before touching the live scripts, I ran the new code and spec on hidden, non-archivable drafts: a sibling ModuleScript plus a FreshRequire cache seed. The drafts are deleted.

## The switch

`Screen.KillFeed:GetAttribute("FeedAnchor") == "BottomLeft"` is read when the feed is built.
- Without it, or with any other value, StripFeed runs today's top-right code path unchanged. The only addition there is a dispatch line on the shared functions.
- The live Trythis HUD has no FeedAnchor, so it draws exactly as before.
- The 16 existing spec cases pass, and a new case pins the no-attribute and "TopRight" paths.

## What BottomLeft draws (`StripFeed.BottomLeft`, the preview's renderFeed at the plan's x0.92 about (41, 961))

- **Place (D1, D4):**
  - Rows are left-aligned at x 41. The newest row's top is at y 933.2 and its bottom at 961.5, 12 px over the HP bar's top (973.5).
  - Rows are 28.3 tall. The older rows sit 32.8 apart above it (35.7 x 0.92). At most 5 rows, each for 8 s.
- **Row (D2, D5):** "Attacker » Victim" in FredokaOne 19.3 px (always FredokaOne, whatever `StripFeed.FontName` says).
  - Padding is 16.6 | name | 6.4 | » 12.1 | 8.3 | name | 16.6. No gun picture or splat.
  - Names are measured as Roblox draws them: a label on screen uses its TextBounds; otherwise the advance table at the rounded text size. So the » keeps an even gap at any screen size.
  - The » sat against the names in the first Studio capture; that is fixed.
- **Looks (D3):**
  - Normal: dark #08080b at 88 % along the whole strip. Names in their team inks lightened 25 %, with a black outline and a 2 px shadow. Cyan » (#38d9ff).
  - Your own name on a dark row is yellow #ffde36 (it shows on event rows, such as a flag you took).
  - Your splat: a gold strip #ffe36b -> #ffb31a with a gold glow. Dark #1d1230 names (no outline, no shadow) and a dark ».
  - You splatted: a red strip #ff5d67 -> #d41f35, white names, white ».
- **Art:** the import piece's pictures from `build/import/assets.json`, in `StripFeed.LeftArt`. Each entry carries its own slice and its margins around the strip, Out.
  - KillStrip 119077722066296 (the slanted strip, 10 px corners, 1 px black edge).
  - KillStripFill 73194968965359 (the gloss and the shine band).
  - KillStripGlow 130899775950719 (the gold row).
  - KillArrow 101934900068549.
  - KillStripGloss is not used: the gloss is the fill with the preview's 10 % -> 0 gradient.
  - If an id is ever "", today's strip picture, no glow and a » glyph stand in.
- **Motion (F1-F3):**
  - The strip wipes in from its left edge through a clip in 0.2 s. The clip is the row's box plus 2 px; the gold glow shows inside it, as in the preview.
  - The attacker slides in from 22 px left (+0.06 s). The » pops 0 -> 1.3 -> 1 (+0.12 s). The victim stamps 1.35 -> 1 (+0.18 s).
  - One shine crosses the strip's fill (+0.12 s, 0.55 s).
  - The newest row lands at the bottom and the others step up on the critically damped spring.
  - A row pushed out by a sixth one rises one more slot as it leaves, as the preview does.
  - A leaving row slides 40.5 px left and fades (0.3 s).
  - Gold and red rows pop x1.08 about their left edge.
  - LeadInset is not used. Reduced motion and UiScreens fades behave as on the top-right path.
- **F5 (map open):** unchanged. GameplayHUDNew hides the whole KillFeed frame.
- **Event rows:** a special ready or a flag event still draws if MatchHud sends one ("<player> <words>" on the dark strip, with no »).

## D29 (touch) and what the template needs (the lead's)

The rows sit at fixed design px inside the KillFeed frame. On touch they ride the frame to its `TouchPosition` through GameplayScreen's existing device layouts.
`StripFeed.LeftFrame` holds the values for the Final template's `Screen.KillFeed`:
- Keep the size, 380 x 104 (0.1979, 0.0963), and the UIAspectRatioConstraint.
- `Position = UDim2.fromScale(0.1203125, 0.8421096)`: the frame's bottom-left corner on the rows' (41, 961.5). Also set DX/DY/DW/DH = 41 / 857.48 / 380 / 104.
- Attribute `TouchPosition = UDim2.fromScale(0.9144568, 0.2217393)`: top right under the tag counter, the phone still's spot.
  - On a 19.5:9 phone (2338 x 1080 HUD px), the frame's left edge sits 390 px from the right edge and its bottom at y 291.5.

At 17:52 the draft `Drafts.GameplayHUDScreen_Final` still had KillFeed top right, with FeedAnchor and no TouchPosition. I messaged the lead the values above, and the lead applied them (checked 18:55: Position (0.1203, 0.8421), TouchPosition (0.9145, 0.2217), FeedAnchor = "BottomLeft").

## Spec: `Tests.Hud.StripFeed.spec` (26 cases: 16 existing + 10 new)

New block "StripFeed bottom left (KillFeed FeedAnchor = BottomLeft, the FinalGameplayHUD)":
1. Pure geometry: tops, steps, layouts, the slide and exit lengths, `anchorOf`.
2. The looks, the art fallback (`leftArt`) and the shine band (`bandKeys`).
3. GameplayScreen with 6 kills: 5 rows at x 41, newest at the bottom, FredokaOne even when FontName = "Barlow", no gun, widths as drawn, leaving to the left after 8 s.
4. F1 entrance: the clip wipe from the left with the art boxes, the attacker's slide, the » pop peaking at 1.3, the stamp, one shine, the older row stepping up without overshoot.
5. F4 looks: gold, red and dark gradients, name colours, outlines, » colours, the glow, pops holding the left edge, your own name yellow on an event row.
6. Push-out: the oldest row rises to slot 5 while leaving.
7. LeadInset is ignored.
8. D29: with LeftFrame's Position and TouchPosition on a copy, Device "Touch" moves the rows top right under the tag counter (left 1565.8, bottom 291.5 in the 1920 design) and back on PC.
9. Without FeedAnchor, or with "TopRight": today's feed (right edge 1889.7, top 217, no clip or »).
10. The Final template, when it exists: binds bottom left over its HP bar, with a top-right TouchPosition.

Results:
- On hidden drafts, before going live: 26 / 26.
- Live with the art ids, before the template move: 25 / 26. Case 10 failed only because the Final template had no TouchPosition yet.
- **Final run, live: 26 passed, 0 failed, 0 skipped (61.2 s, 18:57).** This is with the last patch (names measured with TextBounds, pushed after the Top 3 session's lock cleared) and the lead's moved Final template.

### After the lead's swap (Final live, 2026-10-21 evening)

The lead's full suite showed 7 Hud/StripFeed failures. The old top-right cases copy the live template, which now has `FeedAnchor = "BottomLeft"`.

Spec fix (3 hunks, `multi_edit`, with the same rename window):
- `stripCopy` clears FeedAnchor on its copy, so the old cases test today's top-right feed whichever template is live.
- The Trythis-template case also looks for the parked `Drafts.GameplayHUDScreen_TrythisCards`. Before, it would have skipped quietly.
- The bottom-left cases still use the live Final template (`leftCopy`).
- StripFeed is unchanged.

Run after the fix, live Design = "Final": **26 passed, 0 failed, 0 skipped (5.1 s, 19:58)**.

## Captures (`captures/`)

- `compare_placeholder.jpg`: the video frame (top) and the first Studio preview on today's strip picture (bottom).
- `compare_art.jpg`, `zoom_art.png`: the import's art in Studio. Strip shape, gold and red rows, glow and colours match the video.
  - This capture showed the » touching the names. TextBounds measuring fixes that (exact in Studio: "Eva_cookie24" is 77 px at 13 px).

## Rollback

- Remove `FeedAnchor` from the template: the feed is today's top-right one with no code change.
- Full code rollback: `before/StripFeed.lua`. Check that the live checksum is 85296 / 3507300964 first.

## Live checks owed (the lead's playtests)

- PC: rows above the HP bar in a real match. Watch the gold glow, the shine and the » spacing on the real art. No capture after the TextBounds patch: Studio's capture tool kept timing out.
- Touch: the frame moves top right under the tag counter (TouchPosition is in the template now). With two 20-letter names a row is about 450 px, longer than the ~360 px the touch spot leaves before the right edge, so very long names run off it.
- Final mode: MatchHud still sends event rows (teammate special ready, flag banners) to the strip feed. The announce plate covers flags on Final, so the lead may want to stop sending them there.
