# Combat text (Group 317) in gameplay — WIP place changes (2026-10-02)

> **Reverted the same day at the user's request.** Nothing below is in the place any more:
>
> - The new modules and specs are deleted.
> - `Hud` and `HudSmoke.spec` are back to their earlier versions. `Hud` is byte-identical to before
>   (53339 bytes, checksum 614676486).
> - The template is back to the import: white → #999999 gradients, "+150p", and the popup at y 315.
> - The full suite is back to 2650 passed.
>
> The files in this folder are kept as a record in case the feature is wanted again.

The imported template `StarterGui.UI.CombatTextScreen` (Figma "Splatoon UI" Group 317) now runs in the
game, animated like the reference clip (`Screen Recording 2026-10-02 at 10.36.30 PM.mov`):

- **Damage number** on every hit you land, at the victim's head (world-anchored).
- **"Crit!"** (yellow) on a crit hit, flying up from the number.
- **"Kill!"** (red) on the hit that splats.
- **"<victim> +100p"** (+100p in yellow) slamming in on the right of the screen whenever you get a
  splat.

Everything is **client side**. The new UIController widget reacts to messages the server already
sends to the attacker (`CombatFeedback`) and to everyone (`CombatantEliminated`). No server code,
remote or payload changed. Only the player who landed the hit sees it.

Everything was edited directly in Studio (WIP place). Rojo is installed in that Studio, so apply the
same changes to any synced source tree, or the next sync will overwrite them. The `.lua` files here are
byte-identical to the Studio copies (checksummed).

## What triggers what

| Event | Shown |
|---|---|
| `CombatFeedback` (a hit you landed, not blocked) | damage number (`Amount`, rounded; at least 1) |
| … with `Amount` ≥ 60 | the number is a **crit**: 15 % bigger, in the Crit! colours, plus a **Crit!** |
| … with `Killed = true` | **Kill!** |
| `CombatantEliminated` with `KillerId` = you | the popup: victim's display name + the template's points text (**+100p**) |
| hits on a spawn-protected target (`Blocked`) | nothing (the crosshair's immune tick already says it) |

**What counts as a crit.** The game has no head shots, so a crit is a single hit of 60 or more. That is
`HitMarkerModel.HeavyDamage`, the same threshold the crosshair already uses for its heavy-hit marker.
These hits qualify:

- a charger at full or high charge (160 / 99)
- a blaster direct hit (125) or close splash
- a roller roll (140) or close flick
- a slosher head glob (70)
- close bombs and specials

Shooters, dualies and the splatling (28–36 per hit) never crit. Damage is capped by the victim's
remaining HP, so a finishing hit on a weakened target shows its real damage and only Kill!.

Hits on the same victim within 0.06 s (pellets) add into one number.

## Timeline (`ViewModels.CombatTextModel`)

| Element | Animation |
|---|---|
| Damage number | Pops 0.45 → ~1.1 → 1 in 0.16 s and rises 22 px. Fades 0.55–0.7 s. Next hits on the same victim line up to the right (12 px gaps, 4 per row; the row starts over after 0.75 s without hits). |
| Crit! | Springs from its number to the template's Crit! offset (+98, −85) in 0.14 s, growing 0.35 → 1 with an overshoot. Then it drifts up and out, and fades by 0.9 s. A crit within 0.6 s of the last one flies to the other side, with its tilt mirrored. It flips side if it would leave the screen. |
| Kill! | Same flight to the template's Kill! offset (+228, −174), with a harder pop. It lasts 1.1 s. |
| Popup | The name slams in at 2.2× (pivoting on its left edge, like the clip) and holds 0.1 s. It settles to 1× by 0.26 s with a small undershoot. The points pop in at 0.18 s. It holds until 3.2 s, then fades over 0.35 s. A new splat restarts it. |

Text larger than 100 px is drawn as a fixed TextSize under a UIScale. TextScaled stops at 100 px, but
a UIScale over a fixed size does not, so the 2.2× slam stays crisp.

## Colours

| Part | Colour |
|---|---|
| Damage number | template "30": white → #999999 gradient, black outline |
| Crit number, Crit! | yellow gradient (255,245,110) → (255,176,0) |
| Kill! | red gradient (255,110,110) → (210,20,40) |
| +100p | yellow gradient (same as Crit!) |
| Victim name | white (template) |

All of them are the template's own `UIGradient`s. Change them in Studio and the game follows.

## The template is the source of truth

The widget clones `StarterGui.UI.CombatTextScreen` at runtime, so editing the template changes the game:

| Template property | Effect in game |
|---|---|
| font, outline (`BaseThickness`), gradients | applied to every spawned label |
| `Damage` / `Crit` / `Kill` label height | size of the numbers and words |
| `Crit` / `Kill` position relative to `Damage` | where the words fly (the staircase) |
| `Crit` / `Kill` rotation | the words' tilt |
| `Crit` / `Kill` text | the words ("Crit!", "Kill!") |
| `Points` text | the popup's points ("+100p") |
| `PointsPopup` position | where the popup sits |

The widget's tuning (timings, sizes, crit threshold) is at the top of `CombatTextModel`.

## Files

| Place path | Local copy |
|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.ViewModels.CombatTextModel` (new) | `CombatTextModel.lua` |
| `StarterPlayer…UIController.Widgets.CombatText` (new) | `CombatText.lua` |
| `ServerStorage.Tests.UI."CombatTextModel.spec"` (new, 12 tests) | `CombatTextModel.spec.lua` |
| `ServerStorage.Tests.UI."CombatText.spec"` (new, 10 tests) | `CombatText.spec.lua` |

## `StarterPlayer…UIController.Hud` (12 insertions)

1. **Require**: `local CombatText = require(script.Parent.Widgets.CombatText)`.
2. **`new`**: `widgets.CombatText = CombatText.new(ctx)`, and `"CombatText"` added to `_order` after
   `"AllyMarkers"`.
3. **`OnCombatFeedback`**: after the crosshair, `self._widgets.CombatText:OnHit(payload, self._now)`.
4. **`OnEliminated`**: when `event.KillerId == localId`, after the kill card,
   `widgets.CombatText:OnSplat(directory:Name(event.VictimId), now)`.
5. **Clearing** — `CombatText:Clear()` in each of these places:
   - `showDeath` (first show: the viewer is splatted)
   - `phaseEntered("Ended")`
   - idle phases
   - `ResetState`
6. **`Step`**: after `overlayActive`,
   `CombatText:SetVisible(self._visible and not overlayActive and not death:IsShowing())`. It hides
   with the HUD, during judging/results and while splatted.
7. **`Destroy`**: `self._widgets.CombatText:Destroy() -- and the combat text's`.
8. **`Inspect`**: `CombatText = widgets.CombatText:Inspect()`.

The widget's ScreenGui is `InkCombatText` in PlayerGui, at DisplayOrder `Fx + 1` (5): above the HUD's
ink frame and vignettes, below the HUD. The static PlayerGui copy of the template stays disabled.

## Template `StarterGui.UI.CombatTextScreen` (edited)

1. **Colours**: the `Crit`, `Kill` and `Points` `UIGradient`s are now yellow / red / yellow.
2. **Points text**: changed from "+150p" to "+100p".
3. **`PointsPopup` moved** from y = 315 to y = 600 (design px; its right edge unchanged).
   - At 315 it sat on the HUD's kill feed, which starts at y ≈ 300 on the right and grows down to
     ≈ 540. They overlapped whenever someone else's splat was in the feed.
   - At 600 it sits on the right side, as in the reference clip.
   - Drag it anywhere in Studio and the game follows.
4. `Enabled` stays false.

## Tests

- **`Tests.UI."HudSmoke.spec"`**: new test "shows combat text for the viewer's hits and splats, and
  clears it when the viewer is splatted". It drives the real HUD through `HudBindings`:
  1. A 125 damage killing hit gives the number "125", a crit, Crit! and Kill!.
  2. The splat gives the popup "Juno" "+100p".
  3. The viewer's own splat clears everything.
- **Full suite**: 2673 passed, 0 failed, 69 skipped (2650 before + 23 new).

## Verification

- **Edit-mode previews**, frozen frames in this folder:
  - `preview_numbers_crit_kill_popup.jpg`: the row, Crit!, Kill!, and the popup settled at its new place.
  - `preview_popup_slam.jpg`: the name mid-slam at 2.2×, taken before the popup moved.
  - `reference_clip_t1.0.jpg`: the reference clip, for comparison.
- **Live playtest** (PLAY → DEV: TURF WAR VS BOTS, Spritzer), two matches. A client log in PlayerGui
  attributes recorded:
  - numbers "36" from real server hits, and "25" / "28" / "18" on finishing hits capped by HP
  - a red Kill! on each splatting hit
  - popups "Marina 2", "Fizz", "Coral 2", "Tidal 2", "Ripple 2" with "+100p", the name slamming in
    at 2.23× (2.2 × the screen fit)
  - nothing over the splatted screen or the results screen
  - the second match ended in VICTORY with 5 splats
  - crits were not playtested live (the Spritzer cannot crit); they are covered by the tests and the
    preview
- **Test harness**: to land hits, the test moved the player behind the nearest bot each frame. That
  harness was a test-only client loop, stopped afterwards; nothing of it is in the place.
- **Side effect**: the playtests gave LiamBorn's Studio test profile (DataStore
  `InkwaveProfiles_Studio`) XP and coins. It is now level 5. Live profiles are not touched from Studio.

## Notes

- **"+100p" is display only.** No game system awards points for a splat: a splat earns 40 XP and 5
  coins at match end (`ProgressionConfig`). The popup shows the template's `Points` text. Change it
  there, or ask for it to show the real reward.
- **The existing kill card still shows.** Every splat still also shows INKWAVE's bottom-centre kill
  card "SPLATTED <name>" (Callouts). Both are left on; turning that card off is a one-line change in
  `Hud.OnEliminated`.
