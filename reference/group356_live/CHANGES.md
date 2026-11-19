# Group 356 is the live match HUD (WIP place, 2026-10-05)

User request: "Make Group 356 the live gameplay HUD. 1. Make sure the colors are correctly shown depending on
the team. 2. Since there isn't a kill feed within the HUD you just imported please just use the one that is
currently in it. Make sure to tween the new Gameplay accordingly."

## What changed in Studio

| Where | Change |
|---|---|
| `StarterGui.UI.GameplayHUDScreen` | Now Figma Group 356 (FigmaNode `… › Group 356 (377:1386)`). It is built by `build_live.lua` in the part names `GameplayScreen` reads; `TeamColors` = true. |
| `StarterGui.UI.Drafts.GameplayHUDScreen_Group353` | The previous live HUD (Group 353), kept as a backup. `Drafts.GameplayHUDScreen_Group307` is still there too. |
| `StarterGui.UI.Drafts.GameplayHUDScreen_Group356` | Removed: the plain import became the live screen. `../group356_export/build.lua` can rebuild it. |
| `…MatchHud.Screens.GameplayScreen` | 26 edits (`code/edits.py`), listed below. |
| `…MatchHud.Screens.InkWarning` | Its copy of the "+Np" label drops the colour gradient. |
| `…MatchHud.Screens.CombatTextScreen` | `POINTS_Y` 0.37 → 0.46: the kill pop-up sat on the new Settings hint. |
| `ServerStorage.Tests.Hud["HudScreens.spec"]` | The goal is in capitals ("FIRST TO 500!"). Two new tests: team paint, and killstreak / fills / slot key caps / the touch row. |
| `ServerStorage.Tests.CrossPlatform["TouchLayout.spec"]` | The MAP column follows TouchLayout.compute's own rule: a mode label pushes it only where it shares the column. 356's label is top-right. |

The name `GameplayHUDScreen` and the `Keys.UiScreens` / `ScreenPolicy` entries are unchanged, so MatchHud,
MobileController, InkWarning, DamageArcs and the specs work with the new screen.

## The screen (`build_live.lua`)

Every GuiObject has AnchorPoint (0.5, 0.5), as asked for the Group 356 import. The one exception is inside
the cloned kill feed, whose rows `GameplayScreen` moves by their top-left corner.

```
GameplayHUDScreen
  Screen
    ModeLabel > Mode                     right of the scores, "TEAM DEATHMATCH" (grows to the right)
    Top
      GoalLabel > Goal                   left of the scores; capitals as designed (grows to the left)
      TopBar
        LimeScore / MagentaScore         Blob (WHITE splat, painted in the team ink), Gloss (white, never
                                         painted), Drip1-4 (white, painted), Score
        Timer                            Splat (grey, as designed), Time
      Roster > LimePlayer1-5, MagentaPlayer1-5
                                         ten slots of the top-10 kill bar (rank order, not teams): Blob
                                         (white, painted per player), Gloss, Well, Weapon (the headshot),
                                         Dead (the cross), Rank, Score
    KillFeed                             the Group 353 feed, cloned unchanged, scaled to 80 % under the mode
    Crosshair                            square, centred: Reticle, InkTank > Fill (grey shading, the ink colour
                                         is set by the game) > Gloss, Points > Label (yellow gradient), AmmoSlot
    Killstreak > Bar > Fill > Gloss      the special's charge; Label "Ready (F)"
    Controls                             Emote / Settings / Slide / Inspect (only Settings shows in game)
    Loadout > Item1Btn-Item3Btn          Weapon (placeholder: the game draws the weapon model on the Well),
                                         Well, Keycap 1-3
    Actions                              Scoreboard, Quick Melee (designed, hidden in game) + Reload, Map
    HealthBar > Fill > Gloss             grey shading, the colour is the HP colour
    ToastSlot                            where the call-outs ("1 MINUTE LEFT!") show
```

- **Team colours** (request 1):
  - The colour art is greyscale versions of the lime art, made in Figma (`layers/`, `assets.json`).
    Every gradient stop became its luminance relative to the brightest one. The textures were already
    grey.
  - The glosses were split onto their own white layers.
  - `GameplayScreen` paints Blob / Drip* with `UiFx.Gradient` in each team's ink:
    - the viewer's team on the left, the other on the right;
    - each kill-bar card in its player's team;
    - the colour-blind remap included.
  - Checked with lime / magenta and with the real palette (Tangerine / Cobalt).
- **Kill feed** (request 2): the live Group 353 feed, untouched inside, scaled to 80 % and placed under
  "TEAM DEATHMATCH" on the right.
  - The 10-card kill bar is spaced at 124 px so it ends before the feed.
- **Tweens** (request 3): every existing `GameplayScreen` animation runs on the new parts:
  - score pops;
  - the timer's last-ten pulse and colours;
  - kill-bar cards sliding to their new rank and popping in;
  - feed rows sliding in and out;
  - "+Np" pops;
  - the active slot growing;
  - the health bar's damage ghost and flash.

  New in this change:
  - the killstreak bar fills smoothly;
  - "Ready (F)" pops in when the special is full, and the bar pulses while ready;
  - the slots' key caps follow the device;
  - centre-anchored fills keep their bottom / left edge.

## GameplayScreen edits (`code/edits.py`, re-appliable)

Studio checksums, using `(h*31+byte) mod 2^32`:
- GameplayScreen: 1846690190 (53 846 B) → **2184317680 (61 068 B)**
- InkWarning: 3983660981 → 2975862384
- CombatTextScreen: 699584104 → 764085339

1. Header and part list describe Group 356.
2. `copyText` drops UIGradients, so the ammo text, the HP number and the low-ink text are plain copies of
   the gradient "+Np" label.
3. `HealthBar` may sit at the root (`Loadout.HealthBar` first, then `HealthBar`).
4. Ink fill, health fill and its ghost keep their bottom / left edge whatever their AnchorPoint.
5. A designer goal written in capitals shows the goal in capitals.
6. An authored `Crosshair.AmmoSlot` places the ammo text, with the reload bar under it.
7. An authored `ToastSlot` places the call-outs.
8. The slots' key caps show `KeyHints.text("Slot1-3")` (1 / 2 / 3, pad LEFT / UP / RIGHT). They are hidden
   on touch.
9. `Actions.QuickMeleeKey` joins the hidden hints: there is no quick melee in the game.
10. `_stepKillstreak`: `Killstreak.Bar.Fill` = SpecialCharge (smoothed). "Ready (F)" (the special's key,
    "Ready!" on touch) pops in and the bar pulses when SpecialReady. `Inspect` reports `Killstreak` and
    `KillstreakText`.
11. `_layoutLoadout`: a column loadout (taller than wide) becomes a row of its slots at the bottom centre on
    touch, and goes back on PC / pad. The column would have covered the player.

Re-apply after an InkSync / Rojo overwrite:
- Save the synced source.
- Run `python3 code/apply_edits.py gameplay synced.lua patched.lua` (or `inkwarning` / `combattext`). It
  refuses if any edit's old text is missing.
- Push the result.

The spec changes are in `code/spec_edits.py`.

## Verified

- **Tests**: Hud 142, CrossPlatform 78, SuperJump 77, UIKit 83 passed. **Full suite: 3200 passed,
  0 failed, 88 skipped.**
- **Playtest**: UIController DevBridge `Scene` "Round" + LobbyController DevBridge `Action` "Deploy",
  1920×1080. Screenshots: `playtest_1_lime_magenta.jpg`, `playtest_2_tangerine_cobalt.jpg`,
  `playtest_3_touch.jpg`. Every part was driven:
  - mode and goal, scores 345 / 290 painted per team, the timer;
  - 10 painted cards with headshots, initials and crosses;
  - the 5-row feed;
  - the ink tank, ammo "23 | 62", HP 128 at 64 %;
  - weapon models on the slots;
  - the killstreak at 68 %, then "Ready (F)";
  - "1 MINUTE LEFT!" under the kill bar;
  - the kill pop-up under the Settings hint;
  - touch: hints hidden, the slots in a row at the bottom centre, "Ready!".

## Notes and known gaps

- **Faces**: they sit straight on the kill-bar splats. The well's dark plate is cleared at runtime (the
  user's 2026-10-04 request, kept by a test). The designer's dark circles show only in Studio.
- **Hidden hints**: Emote, Slide, Inspect, Scoreboard and Quick Melee are designed but hidden in game,
  because the game has none of them.
- **Added hints**: Reload and Map were added in the design's style at the bottom right. They are the game's
  keys, and the low-ink warning copies Reload's key cap.
- **Touch row**: on touch the slots' row sits at the bottom centre over the character's feet, like the
  older HUDs' loadout.

## Roll back

- Move `StarterGui.UI.GameplayHUDScreen` into `Drafts` (e.g. as `GameplayHUDScreen_Group356`).
- Move `Drafts.GameplayHUDScreen_Group353` up and rename it `GameplayHUDScreen`.
- The code edits work with both screens: every new path keeps the old one first or as a fallback. Restore
  `POINTS_Y` to 0.37 and line 170 of HudScreens.spec to `"First to 500!"`.
