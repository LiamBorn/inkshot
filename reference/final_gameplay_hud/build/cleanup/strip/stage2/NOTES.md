# Stage 2: the DamageArcs ink crescent out (2026-10-28)

Local files only (no Studio). Checksums are `(h*31+byte) % 2^32`, as in STRIP.md. The before/ copies match the live
record (HudOverlays.spec 16031 / 188149929 is CHANGES.md's after-cleanup value; DamageArcs 25,507 B is the report's).

## Files written to `after/`
| Script | Before (bytes / checksum / lines) | After | Change |
|---|---|---|---|
| `MatchHud.Screens.DamageArcs` | 25507 / 1420304607 / 629 | 19196 / 698360684 / 462 | -6,311 B: the crescent out (≈6.46 KB of code out, ≈0.15 KB of dated comments in) |
| `Tests.Hud.HudOverlays.spec` | 16031 / 188149929 / 311 | 18575 / 899804326 / 365 | +2,544 B: 2 cases retargeted to the live arrow, 1 case added |

Not written (checked, no change needed): MatchHud, Models/DamageArcModel, HudRedesignCallouts.spec, GameplayHUDNew.spec,
HudPolish.spec, HudScreens.spec (HudScreens not written per the lead's update; it needs no hunk, see below).

## DamageArcs: what changed (before line numbers)
| Lines | Bytes | What |
|---|---|---|
| 3-24 | 2072 -> 2156 | Header: the crescent paragraphs rewritten. The arrow is the arc; a dated paragraph says the crescent is gone and what happens without an Indicator. |
| 38, 58 | +35 | API line: `(none: draws nothing)`. `Options.Indicator` comment ("replaces the ink crescent" -> "none: nothing is drawn"). |
| 61-76 | 630 -> 658 | `Slot`: `Group` out (it was the crescent's CanvasGroup, or the same ImageLabel as `Image`), `Inks` and `Gradients` out. `Image: ImageLabel` and `Size: UDim2` are no longer optional (always set). |
| 90-110 | 963 -> 491 | `Geometry`: 12 crescent-only fields out (Span, Beads, BeadMin, BeadMax, Outline, DripLength, DripWidth, DropSize, DripAngles, SplashAngles, SplashSize, Margin). The `OUTLINE` and `WHITE` colours are out too. Kept: `LayerScale` and `Radius` (see below). |
| 123-257 | 5104 -> 0 | `type Piece`, `pieces()`, `boxOf()`, `circle()`, `buildSlot()`. |
| 293-294, 299-301 | -48 | `buildImageSlot`'s slot table: `Group`, `Inks = {}`, `Gradients = {}`. |
| 377-397 | 890 -> 689 | `new()`: the crescent's pieces / box / box centre and the per-slot branch out. `centreY = -style.Radius` (the arrow's middle). Slots are built only when there is an Indicator. |
| 410-413 | 0 | `release()`: `slot.Group` -> `slot.Image` (the same instance). |
| 479-563 | 3501 -> 3093 | `Step()`: arrow only. Out: the nil checks on the copy, the gradient tint (`UiFx.ShadeSequence`, was :513-518), the CanvasGroup branch (`0.82 + 0.3·I`, `GroupTransparency`, was :557-559), and the always-zero x term of the position. |
| 585-605 | 1166 -> 941 | `Inspect()`: the `GroupTransparency` fallback and the nil checks out. The fields are unchanged. |

**The arrow's behaviour is unchanged.** Every arrow write happens in the same order with the same value:
- `Group` and `Image` were the same ImageLabel.
- `slot.Size or image.Size` -> `slot.Size` (it was never nil for the arrow).
- The gradient loop never ran for the arrow (`Gradients = {}`).
- `centreX` was 0 for the arrow. `0.5 + cx·cos - cy·sin` -> `0.5 - cy·sin` (and the same for y) is bit-identical. I checked this over 2M random angles, radii and jelly states, including the float32 UDim2 rounding: 0 mismatches.

## `DamageArcs.new` without an Indicator (decided, in the header)
It draws nothing. The layer Frame is still made and parented (HudRuntime, aspect constraint, LayerScale size), but it has no
slots, so `#layer:GetChildren() == 1`. `OnDamage` still feeds DamageArcModel and `Step` still ages it (at most 6 arcs; a pcall per
arc per frame only when `Alive` is passed), so nothing needs a special case. `SetVisible` / `Clear` / `Destroy` work as before.
`Inspect()` returns Count 0, Arcs {}, Indicator nil, Tinted true, JellyPop false, RingRadius 216, the same values as before.
MatchHud gets this whenever `Ui.image(root, "IncomingShot.Indicator")` is nil. Before, it got the crescent.

## Grep results (whole dump + before/ + stage1/after)
- **Removed symbols** (`OUTLINE`, `WHITE`, `Piece`, `pieces`, `boxOf`, `circle`, `buildSlot`, `centreX`, `Slot.Group/Inks/Gradients`): all module-local, no other reader.
- **Removed Geometry fields:** read only by the crescent code and by HudOverlays.spec's "fits every piece" case (retargeted). `LayerScale` is kept: layer size, `indicatorSize`, `indicatorStyle`, Inspect RingRadius; HudOverlays.spec; HudRedesignCallouts.spec :283, :351. `Radius` is kept: `indicatorStyle`'s ring when there's no RingRadius; HudRedesignCallouts.spec :283, :369.
- **`UiFx.ShadeSequence`:** DamageArcs no longer calls it. UiFx keeps it (its own tint helper, UIKit/UiFx.spec).
- **Public API unchanged:** `new`, `OnDamage`, `Step`, `SetVisible`, `Clear`, `Inspect`, `Destroy`, `.Layer`; `Geometry`, `JellyFrom/JellyAgain/JellyPeak`, `indicatorSize`, `jelly`, `indicatorStyle`; the exported types. There is no `Reset` (`Clear` is the reset; MatchHud calls it).
- **Inspect fields:** all kept, because none is crescent-only.
  - Read by specs: Count, Key, Angle, Intensity and Transparency (HudOverlays); Tint (GameplayHUDNew, HudRedesignCallouts); Jelly, Tinted, JellyPop and RingRadius (HudRedesignCallouts); Indicator (the new HudOverlays case).
  - Read by nothing in the dump: Color, Image, Since, Tracking, Ended, Visible, Origin. They are the arrow's / model's diagnostics behind `MatchHud:Inspect().Arcs`; Preview, DevTools and the playtest kit read no Arcs field. Drop them later if wanted.
- **`Models/DamageArcModel`:** nothing crescent-only. Every export is used by the arrow path or the specs. Untouched.

## Specs
**HudOverlays.spec** (11 -> 12 cases; Hud/ +1 overall):
| Case | What happened |
|---|---|
| "shows one ink crescent per source on the ring, turned toward it, and fades it away" -> **"shows one arrow per source on the ring, turned toward it, and fades it away"** | Retargeted. It draws the live template's `Screen.IncomingShot.Indicator` (new helper `arrowOf`: a detached `hudCopy`). Kept: Count 2, angles 90 / -135, the visible copy rotated 90 on the ring's right side, the camera turn -> 0, SetVisible hides the layer, Count 0 after the fade. Changed: the side check waits 1.4 s for the jelly pop to settle, then expects `X = 0.5 + indicatorStyle(indicator).Radius` (±0.01; live 67.5 px = 0.125) and `Y = 0.5`, instead of `X > 0.8` (the crescent sat at 0.4). Added: an explicit intensity check (the 60-damage arc has a higher Intensity and lower Transparency than the 30-damage splash) and that the copy shows the template's Image. |
| "fits every piece inside its layer (the same look at every resolution)" -> **"keeps its layer square and scale-based (the same look at every resolution): Max copies of the arrow at its design size"** | Retargeted. Kept: layer Size = LayerScale², the UIAspectRatioConstraint, Max pooled slots (CanvasGroups -> ImageLabels). Added: each copy at `indicatorSize` (DW x DH) and hidden until a hit. Dropped (crescent-only): the outer drip inside the layer (`Radius + BeadMax·0.25 + DripLength + DropSize/2 + Outline < 0.5`), every piece inside its group, and the inner beads clear of the crosshair. That last one can't be retargeted: the live arrow sits 67.5 px from the centre by design (Figma), inside NewCrossHair's ±192.7 px. |
| **NEW** "(2026-10-28) draws nothing without an Indicator, and stays safe to step, inspect and destroy" | Covers the decided no-Indicator behaviour; needs no template. Drop it if you don't want the extra case. |

Without the template, or without its Indicator, the two arrow cases `t.fail` (they don't skip). They used to run in any
place, and a template without the Indicator now means no damage arcs in matches, so a skip would hide a real regression.
The InkWarning case still skips when there is no template.

**Checked, unchanged:**
- **HudRedesignCallouts.spec:** every overlay has an Indicator. It reads only kept API (`Geometry.Radius/LayerScale`, `indicatorStyle`, `indicatorSize`, `jelly`, `JellyFrom/Again/Peak`, Inspect Tinted / JellyPop / RingRadius / Count / Arcs[1].Jelly / Tint). Its untinted-ring check (`Y = 0.5 - Geometry.Radius`) goes through the simplified, bit-identical position.
- **GameplayHUDNew.spec:** one case on the live Indicator (Tinted, Arcs[1].Tint, Shine stays white). Unaffected.
- **HudScreens.spec:** reads only the template rect `rectOf(hud, "IncomingShot")` (:471) for the points-feed overlap. No DamageArcs use, so no hunk is needed.
- **HudPolish.spec:** no arc case is left, so nothing relies on the crescent. It does have leftovers from the 10-28 template cleanup (that change dropped its two arrow cases), not from this stage:
  - :23 and :24 are now unused requires.
  - The header (:3-4) still lists "the designer's damage arrow (Screens/DamageArcs Indicator)".
  - Optional hunk, not applied:
    ```diff
    -local DamageArcModel = require(MatchHudFolder.Models.DamageArcModel)
    -local DamageArcs = require(MatchHudFolder.Screens.DamageArcs)
     local EnemyBars = require(MatchHudFolder.Screens.EnemyBars)
    ```
  - Since those cases went, nothing checks at the layer level that an arc follows a moving attacker (`Locate`). DamageArcModel's tracking is still covered in HudOverlays, and the linger and splatted-fade at the layer level are in HudRedesignCallouts. Not restored here.

**MatchHud: no hunk needed.** It already passes the Indicator (:911 `DamageArcs.new(root, { Indicator = Ui.image(root, "IncomingShot.Indicator") })`), and its header (:38, :47) never mentions the crescent.

## Risk: low
- **Only template without `IncomingShot.Indicator` changes:** it now shows no damage arcs; before, it showed the crescent. FinalV2 has the Indicator. Hud/FinalHud.spec and UIKit/UiPreload.spec list the path, and HudOverlays' arrow cases now fail without it.
- **Backed-up templates:** I parsed `backup/templates/*.rbxm` (LZ4 chunks; the instance counts match the manifest). Every template a CHANGES.md §7 rollback swaps in has `IncomingShot.Indicator`: FinalV1, TrythisCards, TrythisPlates, HUDNew, GameplayNew, PreGameplayNew, PreRedesign, PrePolishing2 and PreIcons. Only the pre-10-06 Group307 / Group353 / Group356_* designs lack it, and they have no rollback script. PictureHpBar is an 18-instance part, not a HUD.
- **Not compiled here** (no Luau tool on this Mac). I ran a structural check (blocks matched by indentation, brackets, strings and comments stripped) that passes on all 7 before/ files and both after/ files and catches a removed `end`. A sweep finds no unused locals or types on either side. The Studio compile + Hud/ filter is the real check. Expect Hud/ +1 case and 2 renamed cases; renames show as removed + added in the case lists.
- **Out of scope, not touched:** Theme.lua's `DamageArcHold` / `DamageArcFade` (:108-109) are read nowhere in the dump. They predate this module and aren't crescent code.
