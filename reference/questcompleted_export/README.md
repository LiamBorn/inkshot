# Figma "QuestCompleted" (703:151) → WIP `StarterGui.UI.Drafts.QuestCompletedScreen` (2026-10-11)

## The request

> Now import this UI frame inside of WIP Place owned by Night X Liam located within Figma, under Splatoon UI, and
> under Gameplay HUD Page import "QuestCompleted" frame. Make sure a user is able to edit all the frames … All the
> frames within the frame should be able to be scaled for Mobile, Console, and PC. Also make sure the anchor point
> is set to 0.5 & 0.5

(The request said "within the Settings"; it was copied from the Settings import request and means this frame.)

The group is "QuestCompleted" (703:151, 1920×1080 at −7410, 5964 on Gameplay HUD). Its Background (703:152, a mock
baseplate screenshot) is skipped. The banner is "Group 382" (703:232).

## Built

`Drafts.QuestCompletedScreen` (Enabled = false, DeviceSafeInsets). 18 GuiObjects (9 Frames including Screen,
4 ImageLabels, 5 TextLabels), **every GuiObject anchored 0.5, 0.5**.

```
Screen
  Weapons                      the design's empty 300 x 400 frame (a placeholder; nothing drawn), as in
                               LeaderboardQuestsScreen
  Banner                       the "Quest Completed" pill, top centre (aspect-locked)
    Plate                      dark gradient pill (13,10,24 -> 27,22,49), 2.88 px dark outline, round ends
    Outline                    the inner 2.5 px white line (50 % transparent)
    Title "Quest Completed"    Frame > Shadow + Text (black outline + drop shadow)
    Subtitle "You got 500 Coins"   grey (180,180,180)
    Reward
      Sunburst                 the glow rays (picture)
      Coin                     the coin (picture)
      Amount "500 Coins"       Frame > Shadow + Text
    Check                      the tick, one part (moves / scales as one)
      Outline                  the dark tick behind (white art, tinted 10,7,18)
      Fill                     the green tick (white art, tinted 44,255,48)
```

- **Native (recolour / resize freely):** Plate and Outline are Frames with UIGradient / UIStroke / UICorner.
- **Texts:** FredokaOne TextLabels, TextScaled (Figma's Fredoka SemiBold subtitle is drawn in FredokaOne too).
- **Pictures:**

  | Picture | Asset |
  |---|---|
  | Sunburst | `rbxassetid://78519706511679` |
  | Coin | `rbxassetid://87385588744774` |
  | Check outline (white, tinted) | `rbxassetid://123392259741643` |
  | Check fill (white, tinted) | `rbxassetid://114480473942486` |

  The Quests panel's coin (`116014710724627`) matched within resample noise (mean diff 2.1) but was not reused;
  its sunburst differed (8.5). All four pieces here are cut at this banner's exact size.

## Pipeline

The figma_import kit, as in `../settings_export`:
1. **Plan:** `params.json` → `planner_run.js` (use_figma). Renames by id (Banner, Plate, Outline, Title, Subtitle,
   Reward, Sunburst, Coin, Amount, CheckShadow, CheckFill), `tint: true` so the two tick vectors export white.
   12 elements, read in one call.
2. **`fix_plan.py`** (texts sized to their sample words would shrink when edited): Title and Subtitle 390 px wide,
   centred where they were (room between the tick and the reward); Amount centred on its own centre, 90 px.
3. **Sheet:** 2× `download_assets` of the temp sheet → `sheet.png`; `prepare.py` → 4 pictures, 4 uploads
   (`uploads.json`), served from localhost:8812.
4. **Build:** `gen_build.py QuestCompletedScreen "…"` → `build.lua` (20645 bytes, checksum 3125219912), run from
   127.0.0.1:8812 with HttpService:GetAsync + loadstring after a checksum check.
5. **post_build** (inline, Studio): the 5 FitLine labels lose their UITextSizeConstraint (the figma_import BigText
   bug); CheckShadow + CheckFill moved into a new `Banner.Check` frame (the shadow's box) as `Outline` / `Fill`.
   `inner.lua` maps the two plan names to `Check.Outline` / `Check.Fill`.

The temporary Figma page (706:146) was removed. Figma bounds were re-read after the build: unchanged.
ChangeHistory: TryBeginRecording returned nil (another recording is stuck open in the plugin), so the build and the
post-build are not single undo steps.

## Checks

| Check | Result |
|---|---|
| `probe.lua` at 11 sizes (667×375 phone … 4K) | all on screen, no overlaps, 0.00 px section error at 1080p; 3 labels, none squeezed |
| `inner.lua` (16 boxes) | worst 0.00 px; no missing parts; every ImageLabel has an image |
| Visual 1080p | `studio_preview.jpg` (the Scaler run on a preview copy); `compare.jpg` (Figma above, Studio below) |

## Editable

- **Parts:** plain Frames / ImageLabels / TextLabels in scale units, anchored 0.5, 0.5.
- **Texts:** `Banner.Title` and `Reward.Amount` are Frame > Shadow + Text (set both); `Banner.Subtitle` is one label.
- **Colours:** the pill is `Plate` (UIGradient colours, UIStroke); the tick is `Check.Fill.ImageColor3`.
- **Pictures:** swap `Reward.Coin.Image` / `Reward.Sunburst.Image`.
- **Not wired:** a Drafts template like the other imports; the live quest completion call-out (QuestController /
  HudCallouts) is untouched and nothing reads this screen yet.
- **Small text on phones:** "500 Coins" is 15 px in the design, about 5 px on a 667×375 phone (proportional scaling).
