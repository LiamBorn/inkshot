# Group 353 → `StarterGui.UI.Drafts.TeamDeathmatchHUDScreen` (WIP place, 2026-10-04)

> **Update, same day:** this import is now the live match HUD, `StarterGui.UI.GameplayHUDScreen`.
> The Group 307 HUD it replaced is in `StarterGui.UI.Drafts.GameplayHUDScreen_Group307`. Part
> names, code edits, checks and known gaps are in [CHANGES.md](CHANGES.md). The sections below
> describe the import as first built.

Source: Figma "Splatoon UI" › Gameplay HUD › **Group 353** (node `358:146`, 1920×1080 at 1248, 5364):
a Team Deathmatch match HUD (grey metallic style) with the same parts as the live HUD from Group 307.

Not imported: **Group 4** (`358:147`), the baseplate screenshot behind the HUD.

## Where it lives, and why "Drafts"

`StarterGui.UI` holds the game's **12 registered designer screens**: the code binds every ScreenGui
directly in that folder, and tests (UIKit/UiScreens.spec, UIKit/Integration/UiTemplatesLive.spec)
check that the folder holds exactly the `Keys.UiScreens` list, each with a unique DisplayOrder
in `ScreenPolicy`. A 13th screen there would fail those tests and be bound by the game as an
unknown overlay.

So the new HUD sits one level down, in the folder `StarterGui.UI.Drafts`:

- the game and the tests ignore it (they only look at ScreenGuis directly in `StarterGui.UI`);
- at boot it is moved with the rest of `StarterGui.UI` to `ReplicatedStorage.UITemplates` and its
  Scaler script is stripped, so it never runs or shows in a game;
- in Studio it is a normal ScreenGui: set `Enabled` to see it, edit anything.

To make the game use it later: move it up into `StarterGui.UI`, add it to `Keys.UiScreens` and
`ScreenPolicy` (it needs its own DisplayOrder; the HUD layer only has 8, used by
GameplayHUDScreen, and combat text is 9), update the "12 screens" counts in the two specs, and have
`MatchHud` / `GameplayScreen` drive it (or swap it for GameplayHUDScreen).

## What was built

Part names follow the live `GameplayHUDScreen` (Group 307), so code written for that HUD finds
the same parts here:

```
TeamDeathmatchHUDScreen          ScreenGui, Enabled = false
  Scaler                         LocalScript: outlines / shadows / big text / button hover-press
  Screen
    ModeLabel                    top-left: Star (image), ModeShadow + Mode "TEAM DEATHMATCH"
    Top                          top-centre section
      TopBar                     LimeScore / Timer / MagentaScore: each an "Art" plate picture with
                                 its number as text (Score.Text "25" / Time "6:67" / Score.Text "17")
      GoalLabel                  GoalShadow + Goal "First to 100"
      Roster                     LimePlayer1-5, MagentaPlayer1-5: Badge (picture), Rank "1", Score "10"
    KillFeed                     top-right: Kill1, Kill2 (Glow, Band gradients; Killer, Victim names)
    Crosshair                    exact screen centre: Reticle (picture), Points "+2p" (tilted)
    InkTank                      left edge: the vertical bar (Bar > Fill > Gloss, rotated)
    Controls                     right edge: EmoteKey / SettingsKey / SlideKey / InspectKey
    Actions                      bottom-right: ReloadKey / MapKey / ScoreboardKey
                                 (each: LabelShadow + Label, Keycap frame with Key letter)
    Loadout                      bottom-left: Item1Btn-Item3Btn (ImageButtons: Tile + Icon pictures),
                                 HealthBar > Fill > Gloss
```

- Native, editable: the key caps, health / ink bars, kill-feed bands (Frames with UIGradient,
  UIStroke, UICorner, UIShadow) and all 44 texts (FredokaOne, outline, shadow copy).
- Pictures (9 uploads, `assets.json`): the star, reticle, the three score / timer plates, the
  player badges (the first one is a different, highlighted badge), the item tile and blaster icon.
- The crosshair is centred exactly on the screen (Figma had the reticle 7 px right and 5 px below
  the centre); a crosshair has to mark the aim point.

## Scaling

Each section is pinned to its screen edge (or the centre) in scale units, keeps its shape with a
UIAspectRatioConstraint and scales with the screen; the Scaler keeps outlines and shadows in
proportion. See "Checked" below.

## Checked (Studio, 2026-10-04)

An unsaved copy, resized to each screen size with its Scaler running:

| screen | scale | result |
|---|---|---|
| phone 844×390 | 0.361 | nothing off screen, all texts fit, no section overlaps |
| iPad 1180×820 | 0.615 | same |
| square 1080×1080 | 0.562 | same |
| 16:10 1440×900 | 0.75 | same |
| 1920×1080 | 1 | every section exactly at its Figma rectangle (0.00 px) |
| ultrawide 2560×1080 | 1 | same as above, sections on their edges |
| 4K 3840×2160 | 2 | same |

The crosshair's reticle is at the exact screen centre at every size. Tests after the import
(filters UIKit, Hud, CrossPlatform, Lobby, Menus): 559 passed, 0 failed, 7 skipped.

## How it was made

`../figma_import/` (planner.js → one sprite sheet → slice.py → upload → builder.lua, run from this
folder's `build.lua` through HttpService). New planner options used here: `groups` with a nested
`Roster` inside `Top` (`parent`, `boxAlso`) and `flatten` (one "Art" picture per score plate with
its number kept as text). The two score plates first landed 89 px too high on the sheet (their
masked stripes stick out of the plate); the sheet was corrected in place and planner.js now
re-measures each picture after placing it.
