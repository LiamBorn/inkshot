# Quest Completed banner: live in the gameplay (WIP place, 2026-10-11)

## The request

> Now make this live within the gameplay. (See video, of how to set it up)
> 1. When a user completes a quest the frame that you just imported will pop up infront of everything to show of the
>    quest that was just completed (With the frame that goes infront of everything it'll hide the team score, and
>    individual player scores)
> 2. Have it stay on the screen for 3-5 seconds then zoom into the top right (like the video reference)
> 3. Add a glow effect stretching across the whole frame

"The frame you just imported" = `StarterGui.UI.Drafts.QuestCompletedScreen` (Figma QuestCompleted 703:151,
`../questcompleted_export/README.md`). The reference video (copied to `video/reference.mov`, 7.2 s; contact sheets
`video/overview.jpg`, `video/exit_4.8-5.6.jpg`, `video/hold_0-4.8.jpg`) shows a "Task Completed" pill holding still, then
(5.12 -> 5.40 s) the pill closing in on its check (the text cut off by its edge) and (5.40 -> ~5.65 s) the check badge
speeding up into the top right while it shrinks away. Its entrance isn't in the video. The video has no glow; the glow
is this request's addition.

## What a player sees

For each of their own completed quests (the moment its coin eruption starts: right away in a round, after the respawn
when splatted, or in the lobby when the round's end paid it), the "Quest Completed" banner:
1. **pops up in front of everything** at the top centre: it grows from x0.15 past x1.07 (0.42 s), the check stamps
   down from x1.7, and a green glow around the whole pill flares and settles;
2. **the HUD's team score bar and the players' kill bar shrink away** (0.16 s) while it shows, in a round;
3. **holds 3-5 s**: at least 3 s and until the eruption's coins are in plus 0.6 s, at most 5 s. Meanwhile the glow
   breathes and a soft band of light sweeps across the whole frame every 2 s;
4. **leaves like the video**: the pill closes in on its check (0.3 s; the words and the reward are cut off by its
   rounded edge), then the check badge zooms into the top right (0.34 s), speeding up and shrinking away. The score bar
   and kill bar land again (x0.55 -> x1.05 -> x1) as the pill closes.

Several completions queue, 0.2 s apart. The round-end show cuts a round's banner short (it leaves at once). Reduced
motion: no pop, stamp, sweep or zoom; it appears, holds and goes. **The HUD's old "QUEST COMPLETE!" call-out stands
down** while the banner is bound; it comes back by itself if the banner's screen is ever missing.

Texts: "Quest Completed" (as authored), "You got 1,000 Coins", "1,000 Coins" under the coin.

## Template (`code/new/make_live.lua`, then the wider sweep band)

- `Drafts.QuestCompletedScreen` -> **`StarterGui.UI.QuestCompletedScreen`** (Enabled = false); the import as built is
  kept as `Drafts.QuestCompletedScreen_Import`. 23 GuiObjects, every one anchored 0.5, 0.5, all in scale.
- `Screen.Banner`:
  - **Glow** (new): a frame with the plate's box behind it, and a UIShadow **Light** (green 110,255,120; blur 26, spread 14
    at 1080p via BaseBlur / BaseSpread, so UiScale sizes it). Attributes: Rest 0.3, Pulse 0.25, Period 1.6, Flare 0.
  - Plate, Outline: as imported.
  - **Clip** (new CanvasGroup, rounded like the pill) > **Content** (the plate's box at full width) > Title, Subtitle,
    Reward (moved in, same place on screen). The clip narrows while Content stays still, so the pill's edge cuts the words.
  - **Clip.Shine** (new): a white frame under a UIGradient **Band** (Rotation 20; transparency 1 / 0.78 / 0.38 core /
    0.78 / 1 at 0.3 / 0.42 / 0.5 / 0.58 / 0.7). Attributes: Every 2, Duration 0.6.
  - Check (Outline + Fill): on top.
- `Screen.FlyTarget` (new, invisible, 44 px at (1872, 52)): where the badge zooms to. Move it to change the spot.
- ScreenGui attributes: **HoldMin 3, HoldMax 5**, **SubtitleFormat** "You got {amount} {kind}", **AmountFormat**
  "{amount} {kind}" (`{quest}` = the quest's text), **CoverScreen** "GameplayHUDScreen", **CoverParts**
  "Top.TopBar, Top.Roster", Note.

## Scripts

Checksums are `(h * 31 + byte) mod 2^32`. "–" = new.

| Script | Old | New | What |
|---|---|---|---|
| `Client.Controllers.QuestController.QuestToast` | – | 247950700 | the banner: pure timeline (`pose`, `holdEnd`, `format`) + the binder (`bind`, `:Queue`, `:Done`, `:Step`, `:Clear`, `:Inspect`) |
| `Client.Controllers.QuestController` | 4078719856 | 18822944 | binds QuestToast on QuestCompletedScreen (UiScreens), feeds it QuestEvents Started / Finished, steps it on Heartbeat, `roundEnding` / `coverRoot`; DevBridge "Toast" / "ToastState" / "ToastClear"; Inspect().Toast |
| `QuestController.QuestEvents` | 3928094170 | 1292600875 | `setBanner(bound)` / `hasBanner()`; `reset()` clears it |
| `UIController.MatchHud.Screens.HudCallouts` | 382289902 | 161713358 | the QUEST COMPLETE! call-out isn't queued while `QuestEvents.hasBanner()` |
| `Shared.Types.Keys` | 666239155 | 2939998232 | `UiScreens.QuestCompletedScreen`: 20 registered screens |
| `UiScreens.ScreenPolicy` | 3804557843 | 2504280292 | new layer **"Toast" DisplayOrder 55** (over the HUD 8, combat text 9, overlays 22-24, menus 40-44, the bundle card 46, results 47-52; under the menu dim 56, Settings 57 and the ink transition 70; no cursor); rule `QuestCompletedScreen` Order 0, Transition None, no sounds |
| `Tests.Quests.QuestToast.spec` | – | 2545346358 | 10 cases (below) |
| `Tests.UIKit.UiScreens.spec` | 2827241745 | 1993283063 | 19 -> 20 screens; "puts the quest banner in front of ..." |
| `Tests.UIKit.Contracts.spec` | 4023390977 | 1995768432 | 19 -> 20 |
| `Tests.UIKit.Integration.UiTemplatesLive.spec` | 899879347 | 186138075 | `>= 20` |

`code/`: `mirror/` (all 1,192 scripts as pulled before the build), `before/` (roll-back copies), `new/` (pushed
sources, `manifest.json`, `push.lua` with checksum guards, `make_live.lua`, `preview.lua`), `patch.py`, `cks.py`,
`server.py` (the bridge on 127.0.0.1:8851).

## Tests (Edit mode)

- `Quests/QuestToast` **10/10**: the hold (3-5 s, coins + 0.6 s), the pop / stamp / glow / sweeps, the close and zoom,
  the covered HUD parts, reduced motion, the texts, the live template (parts, anchors, attributes, the cover parts
  resolve to the HUD's TopBar and Roster), a whole banner on a script-free copy with a fake clock (texts, the HUD's bars
  covered and given back with no trace, every part restored), the queue / round-end cut / lobby banner, reduced motion
  on a copy, the HUD call-out standing down.
- Areas: **Quests/ 87/0, UIKit/ 117/0, Hud/ 273/0, Core/ 47/0**.
- **Full suite: 4493 passed, 1 failed, 92 skipped** (78 s). The failure is `Maps/TidewaterPlaza > TestingMap
  validates`, already failing before this work (map geometry).

## Checked

- **Edit-mode preview** (`code/new/preview.lua`: script-free copies of the live HUD and banner, the game's UiScale, the
  live QuestToast stepped to a time): `captures/sequence.jpg` = 0.10 s pop (the score bar leaving), 0.65 s light sweep,
  1.5 s hold, 3.55 s closing on the check, 3.90 s the badge on its way to the top right while the HUD lands again.
  The first sweep band was a thin streak (`captures/v1_shine_0.65.jpg`); it was widened to a soft light with a bright core.
- **Playtest** (LiamBorn's Studio profile; a preview eruption, which pays nothing): deployed into the rotation round
  (Capture the Flag on TestingMap) and fired an owner eruption through FXController's DevBridge "QuestBurst":
  - the banner showed 0.12 s after (PlayerGui.QuestCompletedScreen DisplayOrder 55), `captures/play_round_hold.jpg`:
    in front, the score bar and kill bar gone, the coins erupting, the old call-out not shown;
  - frame log: Pop 0.12 s, Hold 0.59-3.5 s (the coins were in at ~2.9 s), Close 3.60 s, Fly 3.87 s, gone at 4.27 s:
    screen disabled, every part back as authored, no QuestCover left on the HUD;
  - console: "bound 20 designer screen(s)", no errors or warnings.
- **Not seen live:** a lobby banner (the bundle card was open, and the lobby eruption waits behind it by design; a second
  playtest was stopped from Studio before the check, so it wasn't retried), reduced motion, touch / gamepad layouts
  (same scale layout as the HUD; the probe of the import checked 11 sizes), and a completion through the server's real
  Notify (same Started path as the preview eruption).
- The deploy wrote nothing quest-related; the Studio profile may have picked up round XP from the short deploy.

## Editable in Studio

`StarterGui.UI.QuestCompletedScreen`: HoldMin / HoldMax (s); SubtitleFormat / AmountFormat; CoverParts (comma list of
paths under the HUD's Screen; empty = cover nothing); the glow's colour = `Banner.Glow.Light.Color`, its breathing =
Glow's Rest / Pulse / Period / Flare; the sweep = `Banner.Clip.Shine` Every / Duration and its Band gradient; where it
zooms = move `Screen.FlyTarget`; the title text = `Content.Title` (Shadow + Text). Timings in code:
`QuestToast.Timing`. Preview in a playtest: `QuestController.DevBridge:Invoke("Toast", { Amount = 1000, DoneAfter = 2.5 })`.

## Rollback

1. **Just the banner:** move `StarterGui.UI.QuestCompletedScreen` back into Drafts (the binder then never binds,
   `QuestEvents.hasBanner()` stays false and the HUD's QUEST COMPLETE! call-out shows again). Then also put back
   `before/Keys.lua`, `before/ScreenPolicy.lua` and the three UIKit specs (the registry and the specs pin 20 screens).
2. **Everything:** push `code/before/*.lua` over the scripts above (check the "New" checksums first), delete
   `QuestController.QuestToast` and `Tests.Quests.QuestToast.spec`, and restore the template from
   `Drafts.QuestCompletedScreen_Import` (rename it back to QuestCompletedScreen) after deleting the live one.

## Follow-up (2026-10-11, user with a reference image): white, stronger glow + a light beam from the top

> Make the glow white, and stronger. (Have it come from the top and stretch down to the bottom where the quest completed frame is)

- Template: `Banner.Glow.Light` is **white**, blur 34 / spread 22 (BaseBlur / BaseSpread), Glow attrs **Rest 0.05,
  Pulse 0.2**. New **`Banner.Beam`** (CanvasGroup, ZIndex 0, behind the pill): 820 px wide, from 250 px above the banner
  down to its bottom (off the top of the screen on 16:9); a white `Light` frame with `Down` (rotation 90; transparency
  0 / 0.04 / 0.18 / 0.3 at 0 / 0.33 / 0.7 / 1) under the group's `Across` gradient (soft sides, 0.02 at the centre).
  Applied in Studio by hand (not in make_live.lua).
- `QuestToast` 247950700 -> **2053218038**: pose field `Beam` (the group's transparency): in with the flare, breathing
  with the glow (up to 35 % fainter), fading as the pill closes, off for the zoom; restored after each banner.
- `Tests.Quests.QuestToast.spec` 2545346358 -> **461470325** (+ the beam case, the template has Beam). Quests/ 88/0.
- Preview: `captures/v3_white_beam_1.0.jpg`. Previous sources: `code/before/QuestToast_v1.lua`, `QuestToastSpec_v1.lua`.
- Rollback: delete `Banner.Beam` (the code skips it) and set Light back to green 110,255,120 / Rest 0.3 / Pulse 0.25.

## In-game video (2026-10-11, user: "Show me a video of the animation playing in game")

- `video/quest_banner_in_game.mp4` (6 s, 20 fps): frames captured in a real playtest (deployed in the rotation TDM
  round on TestingMap; admin `god me`, `freeze bots`, `time 600` in that playtest only), the live banner held at each
  moment by a new Studio-only DevBridge command, then joined with `video/tools/mp4` (no ffmpeg). Stop-motion: the
  round timer jumps between frames; the coin eruption isn't in it (real time only). Frame list: `video/game_frames/seq.txt`.
- `QuestController` 18822944 -> **1621885477**: DevBridge **"ToastFrame"** (`{ Start = true, Amount?, DoneAt? }` a preview
  banner on a manual clock at 0; `{ T = s }` moves the clock; `{}` back to real time). Studio-only (the DevBridge is only
  installed in a running Studio session). Quests/ 88/0. Previous source: `code/before/QuestController_v1.lua`.
- macOS screen recording isn't permitted for Claude here, so a real-time recording wasn't possible.

## Follow-up (2026-10-11, user): no light sweep; the beam spans the goal words to the mode words

> Remove the glow lines across the whole screen, and stretch the glow from the middle dropdown from the beginning of
> the "First To 100!" & the end of "Team Deathmatch"

- The diagonal light lines in the in-game video are TestingMap's spawn area (they show before the banner too:
  `captures/map_streaks_without_banner.jpg`). Asked; the user chose to remove **the banner's light sweep** only.
  **`Banner.Clip.Shine` deleted** from the template (QuestToast treats it as optional; `make_live.lua` still documents how
  it was built). The map is untouched.
- **The beam now spans** from the start of the HUD's goal words to the end of its mode words (+24 px): new Beam
  attributes **SpanFrom "Top.GoalLabel", SpanTo "ModeLabel", SpanPad 24**; softer sides (`Across` 1 / 0.6 / 0.25 /
  0.05 / 0.25 / 0.6 / 1 at 0 / 0.05 / 0.2 / 0.5 / 0.8 / 0.95 / 1). Measured each time a round banner starts
  (`QuestToast.textEdge` on the labels' TextBounds, so it follows any mode name and aspect ratio); lobby banners keep the
  authored size. Checked live: beam 452-1562 px for "FIRST TO 10!" ... "CAPTURE THE FLAG" (`captures/v4_beam_span_ctf.jpg`).
- `QuestToast` 2053218038 -> **574308555** (`bannerLayout`, `textEdge`, `spanBeam`); `QuestToast.spec` -> **3817126168**
  (span targets resolve; no Shine). Quests/ 88/0, UIKit/ 117/0. Previous: `code/before/QuestToast_v2.lua`,
  `QuestToastSpec_v3.lua`.

## Follow-up (2026-10-11, user with a reference image): the glow fades DOWN, not at the sides

> I like how this looks width wise, but now instead of it fading on the side it should be fading down. (See 2nd image) —
> the fade, how bright, and how wide it should be

Reference: `captures/reference_task_completed.webp` (a "Task Completed" pill; measured: brightest right around the pill,
fading gradually below it over about 1.5 pill heights). Template only, no code change:
- `Banner.Beam` now runs from 250 px above the banner to **170 px below it** (Size Y 5.468, Position Y -0.0638 of the banner).
- `Across` (sides): even across, only the outer 2.5 % softened (1 / 0.3 / 0 ... 0 / 0.3 / 1 at 0 / 0.025 / 0.05 ... 0.95 / 0.975 / 1).
- `Light.Down` (top to bottom, banner-relative design px): 0.3 at the screen top, **0.22 at the banner's top** (brightest),
  0.28 at its bottom, 0.55 at +66 px, 0.82 at +121 px, gone at +170 px.
- Width unchanged (SpanFrom / SpanTo / SpanPad). Checked live in a CTF round: `captures/v5_fade_down.jpg`.
  `Quests/QuestToast` 11/11.

## Follow-up (2026-10-11, user): "Just remove the glow"

- Removed from the template: **`Banner.Beam`** (the light from the top) and **`Banner.Glow.Light`** (the white halo
  UIShadow). Copies kept in **`StarterGui.UI.Drafts.Backups.QuestBannerGlow`**: to bring them back, move `Beam` into
  `Screen.Banner` and `Light` into `Screen.Banner.Glow`. The `Glow` frame stays (QuestToast binds the pill's boxes; it
  sits hidden behind the Plate). QuestToast is unchanged: it skips a missing beam / halo.
- `Tests.Quests.QuestToast.spec` 3817126168 -> **2781373215** (checks there is no halo and no beam). Quests/ 88/0.
- Checked live in a CTF round: `captures/v6_no_glow.jpg`.
