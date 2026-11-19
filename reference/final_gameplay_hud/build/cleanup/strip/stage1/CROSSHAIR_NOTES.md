# Stage 1, crosshair: pill gauge out, Settings preview on NewCrossHair (2026-10-28)

Local files only (no Studio). Sources: `strip/stage1/before/` (exact current). Output: `strip/stage1/after/`.
Line numbers: "before" = the before file, "after" = the after file.

## Decisions in one place

- **The arc is the only gauge.** Every Crosshair box draws the ink arc now, whatever its `GaugeStyle` attribute says
  (absent, "Arc", or the old "Pill"). The rig no longer reads `GaugeStyle` at all, neither on the box nor on the
  CrosshairRig module (the module's `GaugeStyle = "Pill"` kill switch is gone). The arc's parts are made at the bind
  for every rig. The live template is unchanged on screen: it already said "Arc".
- **Public API is unchanged:** `new`, `Step`, `Shot`, `Hit`, `Refused`, `SetGauge`, `SetGaugeAlpha`, `SetPose`,
  `ApplySettings`, `BindSettings`, `SetBoxSize`, `Render`, `SetVisible`, `Reset`, `Inspect` and `Destroy` all keep
  their signatures. `Inspect().Gauge.Style` stays, because specs read it, and is now always "Arc".
  `Inspect().Arc` is now always a table (before, it was nil on a pill box). Only the module export
  `CrosshairRig.gaugeStyle` was dropped; its only reader was CrosshairRig.spec. GameplayScreen needs no change: it
  reads only `Gauge.Shown`.
- **The preview follows the match.** CrosshairPreview reads the CrosshairStyle attribute on the live template's
  `GameplayHUDScreen.Screen.Crosshair`, found with `ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)`, once
  in `new`. It copies that value onto its holder before it builds the rig, so the rig decides exactly as it does in a
  match, including the module's `NewStyle` kill switch.
  - Template says "New" (the FinalV2 template): the preview draws NewCrossHair.
  - Template says "Rig", says nothing, or says something unknown: the preview draws the per-class rig. The match
    draws the same thing for those values.
  - Template says "Classic": the preview draws the per-class rig. The match draws the old Reticle picture, which the
    rig can't draw and which the Crosshair settings never reached.
  - No template folder, or no `Screen.Crosshair` in it: the preview falls back to "New"
    (`CrosshairPreview.FallbackStyle`), today's live look.
- **`SetStyle(class)` on NewCrossHair** only moves the four lines to that class's rest spread
  (`New.Classes[class].Rest`: Pistol x0.85, SMG x1.1, Shotgun x1.3, everything else x1). It is harmless. It now calls
  `rig:Reset()` before the idle Step. Without the Reset, NewCrossHair would ease to the new rest over frames the
  preview never renders, so the lines would stop part of the way. The Reset makes the next frame snap to the rest. The
  per-class rig drew the new class at once either way.
- **SettingsInkShot needs no change.** It already calls `CrosshairPreview.new(preview, { Style = "Rifle" })`, and the
  preview now finds the template by itself. Its own fallback cross (`_buildFallbackCrosshair`) only appears when the
  CrosshairPreview module can't be required.

## Per file

### `ReplicatedStorage.Shared.Config.CrosshairConfig.lua`: 22,341 B → 21,424 B (−917), 365 → 342 lines
| Before lines | Change |
|---|---|
| 20-23 | The header's arc paragraph described the pill and its switches. Rewritten: the arc is the only gauge, and the pulse rate moved (dated note). |
| 117-137 | `Gauge` table deleted (851 B): IconX/Y/Height/Image/Pixels, OutlineImage/Pixels, BarX/Y/Width/Height, Track/Ghost/OutlineTransparency, LowPulseRate. |
| 149-150 | `Look.Soft.TrackTransparency` and `Look.Soft.DropTransparency` deleted. They were the pill's edges. `Look.Soft.Transparency` stays. |
| 174-175, 179, 181-183 | Bubbles: the comment now says "off the ink arc's outer side". `DropShare`, `DropRise` and `Drift` deleted (pill only: the arc set Drift = 0). The `Rise` comment now says "px out off the arc". |
| 213-216 | The Arc comment no longer says "in place of the pill when GaugeStyle = Arc". |
| 254-255 | `Arc.Low` gains `PulseRate = 9`, the same rate that was `Gauge.LowPulseRate` (dated comment). |

Kept on purpose: every per-class Rig value (`Styles`, `Motion`, `Look.Navy`, hit ticks). The Rig and "Classic" go in
a later stage.

### `...MatchHud.Screens.CrosshairRig.lua`: 112,704 B → 106,957 B (−5,747), 2,878 → 2,738 lines
| Before lines | Change |
|---|---|
| 15-16, 44-46, 51-53, 60 | Header: the pill bullets were rewritten, and a dated paragraph says the arc is the only gauge and both GaugeStyle switches are gone. |
| 94 | `local GAUGE` deleted. |
| 589-597 | `gaugeStyle()` deleted (469 B). |
| 834 | `CrosshairRig.gaugeStyle` export deleted. |
| 851, 1079 | `Bubble.Drift` field and its initial value deleted (always 0 on the arc). |
| 855-856, 862-863 | Comments: the bubbles' way (the arc's outer side), and the arc parts now made for every box. |
| 952, 961, 980-981 | RigData: `_gauge`, `_now` and `_arcOn` deleted. `_now` was written by Step and only the pill read it. |
| 1036, 1043 | `newImage(..., asset: string)`: the asset is now required. The drop picture default (`GAUGE.IconImage`) is gone, and every caller passes an asset. |
| 1152-1175 | `applyGaugeStyle()` deleted (759 B). |
| 1361, 1370, 1387 | `new`: the `_gauge`, `_now` and `_arcOn` initial values deleted. |
| 1425-1439 | `new`: the pill's parts deleted (GaugeTrack and its Back, GaugeFill, GaugeDropOutline, GaugeDrop, GaugeDropFill: 496 B). Bubbles are now made at `z + 13`, which is where `applyGaugeStyle` moved them on an Arc box, so the live ZIndex is the same. `applyGaugeStyle(data)` became `buildArc(data)`. |
| 1459 | `Step`: `self._now = now` deleted. |
| 1489 | `Refused` comment: "The pill gauge shows nothing for it" deleted. |
| 1802-1803, 1874 | `drawArc`: comment updated. `GAUGE.LowPulseRate` became `ARC.Low.PulseRate` (same value, 9). |
| 1950-2002 | `drawGauge()` deleted (2,780 B). Render calls `drawArc` directly. |
| 2004, 2020-2043 | `spawnBubble`: only the arc branch remains. Its RNG call order is unchanged, so arc bubbles are bit-identical. The pill and drop branch is deleted (625 B). |
| 2112-2137 | `drawBubbles`: always `arcPlace`. The `rotate` branches for the pill and the `Drift` term (always 0 on the arc) are deleted. |
| 2546, 2575-2579 | `drawNew` droplets: the arc's clearance (H11) now always applies, because the arc is always there. |
| 2703-2704 | Render: `applyGaugeStyle` + `drawGauge` became `drawArc(self, d, now)`. |
| 2834-2850 | Inspect: `Gauge.Style = "Arc"` and `Arc = { ... }` are unconditional. |

Grepped for every removed symbol in `dump/live/src` (every module, DevTools, specs; the `before/` specs take the
place of the dump's copies). Readers found: only CrosshairRig.spec (`gaugeStyle`, `CrosshairConfig.Gauge`, pill
parts, `Look.Soft.Track/DropTransparency`, `Bubbles.DropRise`, `Gauge.Style == "Pill"`). The dump's old HudPolish.spec
read `CrosshairConfig.Gauge`, but the live (00:58) HudPolish.spec no longer does. AdminDashboardController reads only
`CrosshairConfig.Weapons`.

Left alone: `STYLE_ORDER` (CrosshairRig :103) was already unused before this stage. It belongs to the per-class stage.

### `...MatchHud.Screens.CrosshairPreview.lua`: 9,413 B → 12,822 B (+3,409), 268 → 318 lines
- Header: a dated paragraph covering the template rule, the fallback and what SetStyle does on NewCrossHair.
- Requires: `ReplicatedStorage.Shared.Types.Keys` and `script.Parent.Parent.Parent.Parent.UiScreens.ScreenCloner`
  (= `Controllers.UiScreens.ScreenCloner`, the same depth as GameplayHUDNew's `UI` requires).
- New: `FALLBACK_STYLE = "New"` (exported as `CrosshairPreview.FallbackStyle`).
- New: `CrosshairPreview.matchStyle(templates)` returns `(style, found)`. It reads
  `templates[Keys.UiScreens.GameplayHUDScreen].Screen.Crosshair:GetAttribute("CrosshairStyle")`. A box without the
  attribute gives `(nil, true)`. A missing box gives `("New", false)`.
- `Options.Templates: Instance?` lets specs pass another folder. The default is `ScreenCloner.FindTemplates`.
- `new`: sets `holder:SetAttribute("CrosshairStyle", style)` before `CrosshairRig.new(holder, ...)`, so a "New"
  holder builds NewCrossHair's parts at the bind.
- `SetStyle`: `self._rig:Reset()` before `_idle()` (see the decisions above).
- `Inspect`: adds `CrosshairStyle` (what the holder carries) and `FromTemplate` (true when a template box was found).
- The rest of the contract is unchanged: idle (`Reduced = true`, so NewCrossHair skips its land animation and draws
  at rest), centred, no bloom, no hostile red, no tilt, no gauge (never `SetGaugeAlpha`), `Apply`, `Pop`, `Destroy`,
  and match size.

### `...Menus.Screens.SettingsInkShot.lua`: not changed (see the decisions above).

## Point 3: which Crosshair settings NewCrossHair honours

The 8 settings are `SettingsConfig.Fields` Crosshair*, `CrosshairRig.SettingKeys`, and the CROSSHAIR tab rows in
`InkShotLayout`. The only drawing reader is CrosshairRig (`lookFrom` turns them into `self._look`). Line numbers below
are in the after CrosshairRig.lua; the NewCrossHair code is unchanged from before.

| Settings row (field) | Changes NewCrossHair? | Proof |
|---|---|---|
| Dot Thickness (`CrosshairDot`) | **Yes.** The dot picture is scaled by value / 3; 0 hides it. | :2363 `local dotBox = NEW.DotBox * dotScale * look.Dot`, then :2364 `if dotBox > 0.01 then` |
| Bar Thickness (`CrosshairWidth`) | **Only the charge ticks.** These are the 16 ticks around the ring while InkSniper charges or InkRPG re-arms after a reload. The ring, dot and lines never change. | :2354 `local tickWidth = sized(T.Width, look.Width)`, inside `if shown > 0 then` (ticks only) |
| Bar Length (`CrosshairLength`) | **Yes.** The four line pictures are scaled by value / 8. The whole picture scales (thickness and glow too) about each line's centre, so a longer line also gets thicker and its inner end moves toward the centre. 0 hides them. | :2374 `local size = NEW.LineBox * lineScale * look.Length`, then :2388 `putScaled(N.Lines[index], frameId, x, y, size, size, tilt, 1 - lineAlpha, color, still)` |
| Red / Green / Blue (`CrosshairR/G/B`) | **Yes.** It colours the ring, the dot, the lines and the ticks. The enemy-hover red and the hit tints still mix over it. It does not colour the ink arc, the splat's ink ring or the droplets (team ink). | :2505 `local color = look.Color:Lerp(LOOK.Hostile, s.Hostile)`, then `Color = color` in `d`, then :2198 `local color = d.Color`, then :2330 / :2367 / :2388 `putScaled(..., color, still)`, :2345 `tickColor = color:Lerp(LOOK.Gold, full)` |
| Stroke, Enabled (`CrosshairOutline`) | **Only the charge ticks' dark back layer.** The ring, dot and lines have their dark edge baked into the pictures. | :2531 `Back = look.Outline,`, then :2097 `if d.Back then` in `strokeScaled`, whose only NewCrossHair call is the ticks (:2359) |
| Stroke Transparency (`CrosshairOutlineT`) | **Only the charge ticks' back layer.** | :2532 `BackT = edgeTransparency(look.OutlineT, soft),`, then :2098 `1 - (1 - d.BackT) * a` in `strokeScaled` |

**Settings that do nothing on the live HUD now** (CrosshairStyle "New"):
1. **Bar Thickness.**
2. **Stroke** (Enabled).
3. **Stroke Transparency.**

They change nothing for InkAK, InkBurstRifle, InkPistol and InkShotgun, at any time. They change nothing on InkSniper
or InkRPG either, except the 16 small ticks around the ring while the sniper charges or the rocket re-arms. Their info
texts no longer describe what happens. "Thickness of the crosshair's lines": the lines don't change. "A dark outline
around the crosshair": the outline is baked into the pictures and can't be turned off. "How see-through the outline
is": same. The Settings preview now shows this too: moving these three sliders changes nothing in it (the pop still
plays).

Partly different: **Bar Length** ("Adjusts the length of the crosshair's bars") also thickens the lines, and it grows
them both ways from their centres. The per-class rig grew its bars outward and kept the gap.

All 8 still drive the per-class rig, which is not live in matches (the preview's fallback for a non-"New" template).
The `UseSettings = false` switch (on the module or the box) still turns all of them off.

## Specs

### `ServerStorage.Tests.Hud.CrosshairRig.spec.lua`: 76,802 B → 72,198 B, 41 `t.it` + 3 `test` → 39 + 3
- Header: rewritten for the arc-only gauge (dated note).
- `local GAUGE` and `arcBench()` removed. `bench()` now draws the arc, so its 9 `arcBench("InkAK")` calls became
  `bench("InkAK")`.
- **Removed (pill only):**
  - "puts the ink gauge at the reference video's recharge widget x 2/3 (design px from the crosshair's centre)"
  - "turn with the rig in squid form: the spots are the upright ones turned by the tilt": its `inUpright` region was
    the pill's bar and drop. I7 already covers bubbles turning with the tilt on the arc.
- **Rewritten:**
  - "is switched by the box's GaugeStyle: absent = the pill (no arc parts), "Arc" = the arc in its place, live both
    ways" became "is every box's gauge: GaugeStyle absent, "Arc" or the old "Pill" all draw the arc, live; no pill
    part is made". It checks the arc parts exist at the bind, the arc for each attribute value set live, no Gauge*
    part, `CrosshairRig.gaugeStyle == nil` and `CrosshairConfig.Gauge == nil`.
  - "each rises 9-22 px off the bar or out of the drop, then pops in a tiny white ring" became "each rises 10-22 px
    out off the arc (drifting up a little), then pops in a tiny white ring". Its farthest travel from the start is in
    [Rise[1] / 2, Rise[2] + Arc.Bubbles.Up + 2 * Wobble + 2] (the worst case works out to about 5.8 px at the low
    end), plus the pop checks as before.
  - The GameplayScreen case "draws the ink arc when the template's Crosshair has GaugeStyle = "Arc", the pill without
    it" became "draws the ink arc whatever the template's Crosshair says about GaugeStyle (no pill part)", over "Arc"
    and absent.
- **Retargeted lines inside kept cases:**
  - "keeps the video's sizes, draws pure white parts over a 0.7 px edge ...": the `Look.Soft.Track/DropTransparency`
    expectations and the GaugeTrackBack / GaugeDropOutline checks are gone, along with the SetGauge lines that only
    fed them.
  - "SoftEdge = false on the Crosshair box brings back the navy outline ...": the same pill-edge lines are gone.
  - "tints every part for each hit's hold ... the ticks and the gauge keep their colours": GaugeTrack / GaugeFill
    became `ArcTrack.ImageColor3 == LOOK.White` (the baked track, untinted) and `ArcFill.ImageColor3 == INK`.
  - "draws the Figma Ink Arc ..." and "I4: low pulses ...": `GAUGE.LowPulseRate` became `ARC.Low.PulseRate`.
  - "I5: Refused ...; the pill ignores it": the pill half is removed and the case renamed to "I5: Refused shakes the
    arc +-3.2 px for 0.3 s and flashes its empty part red twice".
  - "shows the gauge's share and fade ..." is unchanged apart from a comment. It runs on the arc now: its
    `guiCount` and `turnedBy` checks hold for the arc's Scale-placed, turned pictures.

### `ServerStorage.Tests.Hud.CrosshairSettings.spec.lua`: 29,437 B → 38,208 B, 19 → 21 `t.it`
- Header: dated note. New requires: `StarterGui` and `Controllers.UiScreens.ScreenCloner`. New constants and
  helpers: `NEW`, `SIGNS`, `templatesSaying(style)` (a detached UI folder whose GameplayHUDScreen.Screen.Crosshair
  carries the attribute), `spot`, `anyShown`, and `newIdle(t, view, rest)`. `newIdle` checks NewCrossHair at rest:
  ring, dot and 4 lines at the import's spots for the class rest, Land 1, ring opacity 0.48, no halves, no boost, no
  ticks, no per-class part.
- **Retargeted:**
  - "draws the real rig idle and centred ... (Rifle by default, no bloom / tilt / gauge)" became "draws what the live
    HUD template's Crosshair says, idle and centred ... (no bloom / tilt / gauge / land)". It compares against
    `matchStyle(FindTemplates)`. On "New" it runs the NewCrossHair checks; otherwise it checks the per-class rig, so a
    rolled-back template still passes. It also checks `Hostile == 0` and no Arc part shown.
  - "Apply changes only the keys given ..." now runs on NewCrossHair through `templatesSaying("New")`. It checks Dot
    x2 on NewDot, R=0 on NewDot and NewLineTR, a source's Changed (CrosshairG) on NewRing, and Length x2, then x1, then
    the source again on NewLineTR. Bar Thickness and Stroke were dropped from it because they don't reach an idle
    NewCrossHair (point 3).
  - "SetStyle draws each class idle at once (no swing-in); ..." is now two cases. "SetStyle on NewCrossHair moves the
    lines to each class's rest at once (no ease, no swing-in); unknown names fall back on the Rifle" runs newIdle at
    each class's `New.Classes[c].Rest`. "SetStyle on the per-class rig (a template saying "Rig") draws each class idle
    at once (no swing-in)" is the old case through `templatesSaying("Rig")`; it goes with the per-class rig.
- **Added:** "follows the template's CrosshairStyle: "New" = NewCrossHair, anything else the per-class rig; no
  template = "New"". It covers `matchStyle(nil / empty / "New" / "Rig" / none / "Classic")`, the holder's attribute,
  `Inspect().CrosshairStyle` and `FromTemplate`, which look is drawn, and the empty folder falling back to
  NewCrossHair.
- Unchanged: "Pop starts at x1.25 ...", "sizes the crosshair at match size ...", and every rig-settings case. They
  build per-class benches. Their `snapshot` comparisons now include the hidden arc parts, which are the same on both
  sides.

### Specs not changed, and why
- `Hud.CrosshairNew.spec`: nothing asserts the pill. Its bench sets GaugeStyle "Arc" (the template's mark), which is
  harmless now. `Gauge.Style == "Arc"` and `Arc.Offset` still hold, and `bench("InkAK", "")` (a Rig box) still has
  `view.Arc`. Its third `gauge` parameter was already unused by every caller.
- `Menus.SettingsInkShot.spec`: SettingsInkShot.lua is unchanged. In Edit mode there is no LocalPlayer, so the spec
  never reaches CrosshairPreview (it uses the fallback cross).
- `Hud.HudPolish.spec`, `Hud.HudRedesignAim.spec`, `Hud.HudScreens.spec`, `Hud.FinalHud.spec`: they only read
  `Gauge.Shown`, `Fraction` and `Alpha`, which work on the arc, or the template's `GaugeStyle == "Arc"` attribute
  (FinalHud :339, still true on the template). None asserts the pill.
- Lead-owned specs (GameplayHUDNew, HudCues, MapHint, TouchLayout, HudMotion, GameplayNew): none reads the pill or the
  rig's gauge. **No hunk needed.**

## Other files

**No required change anywhere else.** GameplayScreen feeds `SetGauge` / `SetGaugeAlpha` exactly as before and reads
only `Inspect().Crosshair.Gauge.Shown`.

Optional, comment-only (GameplayScreen still describes the pill). These can wait for the GameplayScreen stage:
- :80 `the horizontal ink gauge under it (fed by the vertical InkTank's` → `the ink gauge beside it (the ink arc; fed by the vertical InkTank's`
- :1160-1161 `(a crosshair per weapon class, the ink gauge under\n\t-- it, the squid tilt)` → `(a crosshair per weapon class, the ink arc beside\n\t-- it, the squid tilt)`
- :2993-2994 `the vertical tank stays hidden (no\n\t-- bubbles: the new gauge is an 8 px bar)` → `the vertical tank stays hidden (the\n\t-- rig's arc draws its own bubbles)`

Also stale (not mine, not edited): the HudPolish.spec gauge comment at :185 says "the rig's horizontal gauge".

## Risks and things I was unsure of
1. **No compiler here.** All 5 files passed a block-balance pass (function / do / statement-if against end, and
   brackets), and the before files pass it too. Watch for strict-mode type errors in Studio. The new things are
   `newImage`'s `asset: string` (every caller passes an `any` config value), `matchStyle`'s `(string?, boolean)`
   return, `Keys.UiScreens.GameplayHUDScreen`, and the `Options.Templates` field.
2. **The preview's size with NewCrossHair.** The preview still draws at match size. At the default settings,
   NewCrossHair spans ±192.7 design px across (lines at ±177.15 plus half of their 31 px box). That fits the Figma
   Preview box (395.52 wide, half 197.8) with about 5 px to spare on each side. Two things push past it:
   - `Pop()` (x1.25 for 0.18 s, on every slider change): the lines reach ±240.8, about 43 px past the box and about
     28 px past the 426-px InfoPanel.
   - Bar Length of 11 or more: Length 16 reaches ±208, and Length 30 reaches ±235.
   Whether that clips depends on the template Preview frame's ClipsDescendants, which isn't in the dump. If it looks
   wrong in Studio, a one-line fix is SettingsInkShot passing `Scale = 0.75` (or smaller) to `CrosshairPreview.new`.
   That would end the "match size" rule, so it is the user's call.
3. **A module attribute that is now ignored.** If the place's CrosshairRig module carries the attribute
   `GaugeStyle = "Pill"`, it is now ignored and the arc draws. The live HUD shows the arc today, so it shouldn't be
   set. Worth one `GetAttribute` look before the push; delete it if present. The template's `GaugeStyle = "Arc"` is
   now documentation only (FinalHud.spec still pins it).
4. **Every rig now builds the arc's 10 pictures at the bind.** That includes the Settings preview's rig, which never
   shows them. In a running client it also runs the arc's `PreloadAsync`, on the same 5 images the HUD already loads.
   The cost is negligible, but the preview's holder has those extra hidden children.
5. **The preview reads the template once, in `new`.** It doesn't follow a template attribute changed while the
   Settings screen is bound. Templates don't change at run time.
6. **The preview needs `Controllers.UiScreens.ScreenCloner` at that relative path.** If that require fails, the
   module fails to load. SettingsInkShot then falls back to its simple drawn cross (its `tryRequire` is pcall'd), but
   CrosshairSettings.spec would error at its require.
7. **The retargeted bubble case's bounds are analytic.** Its lower bound is Rise[1] / 2 = 5 px against a worst case
   of about 5.8 px after offset truncation; Bubble1's random values are seeded (`Random.new(7)`), so the run is
   deterministic. If it ever trips, loosen the lower bound. I2 already pins the outward side.
8. **Classic.** The preview draws the per-class rig for "Classic". I chose to pass the template's value through
   rather than force "New" for anything that isn't "New": the rig draws NewCrossHair only for "New", in a match and in
   the preview alike, so a template rolled back to "Rig" shows the same crosshair in both. Classic's old reticle is
   the one case the preview can't match. Both the Rig and Classic go in the later stage, after which the preview can
   only draw NewCrossHair.
