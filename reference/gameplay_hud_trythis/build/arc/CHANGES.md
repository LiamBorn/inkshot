# Trythis HUD: the ink arc (arc agent, 2026-10-19)

The Figma **Ink Arc** (Splatoon UI > InkShot > Trythis, `1059:1993`) replaces the crosshair's drop + pill gauge when
`Screen.Crosshair` has the attribute **`GaugeStyle = "Arc"`**. With the attribute absent everything draws exactly as
before (no arc parts are even made). Plan: `../../PLAN.md` §5 I1-I7, D12 A / D13 (every ★ pick). Contract:
`../CONTRACT.md` (owner of `CrosshairRig`, `CrosshairConfig` and their specs; port 8866).

The coordinator's later correction (the Trythis template keeps `Layout = "GameplayHUDNew"` and is marked by
`Design = "Trythis"` / `Version = "TrythisV1"`) changes nothing here: the arc reads only `Screen.Crosshair.GaugeStyle`.

## What the template needs (lead)

- `Screen.Crosshair` attribute `GaugeStyle = "Arc"` (string). Nothing else: the rig makes the arc's parts itself at bind
  (as it does the pill's); the asset ids live in `CrosshairConfig.Arc`.
- Kill switch, live: attribute `GaugeStyle = "Pill"` on `…MatchHud.Screens.CrosshairRig` forces the pill everywhere.
  The existing `Bubbles = false` switch (module or Crosshair box) also turns off the arc's bubbles.

## Scripts (Studio)

| Script | Before (bytes / sum) | After (bytes / sum) |
|---|---|---|
| `StarterPlayer…UIController.MatchHud.Screens.CrosshairRig` | 57443 / 2596711576 | 79687 / 1835715621 (first push), **80150 / 2054044846** (final: warms the arc pictures) |
| `ReplicatedStorage.Shared.Config.CrosshairConfig` | 10938 / 787893842 | 15492 / 597356302 (first push), **15610 / 3619421187** (final: `TrackColor`, shine feather 3) |
| `ServerStorage.Tests.Hud.CrosshairRig.spec` | 50214 / 333515698 | 76627 / 3297638197, **76728 / 808432163** (final) |
| `ServerStorage.Tests.Hud.HudPolish.spec` | 67455 / 1648279615 | unchanged |
| `ServerStorage.Tests.Hud.CrosshairSettings.spec` | 29437 / 2360355356 | unchanged |

Every push went through `gen_push.py` with `expect` = the pulled copy (`before/`) or the previous push's checksum, and
came back `match, compiles`. Manifests: `push_config.json`, `push_config2.json`, `push_rig.json`, `push_rig2.json`,
`push_spec.json`, `push_spec2.json`. Verified in Studio at the end: rig 80150 / 2054044846, config 15610 / 3619421187,
spec 76728 / 808432163; no preview or scratch instances left. Read-only copies of GameplayScreen, CrosshairPreview, HudRedesignAim / HudScreens specs are in
`pull/` and `before/` (`*.readonly.lua`) for reference only.

## Pictures (rendered by `art/render_arc.py` at 4x, uploaded with the Studio MCP `upload_image`)

All arc pictures share one box: x 12..42, y -52..46 design px from the crosshair centre (30 x 98 px -> 120 x 392 px),
round caps, exact anti-aliased coverage. The path is a true circular arc to 0.01 px (centre ≈ (920, 537), r 72.96),
84.04 px long.

| Picture | Asset | Use |
|---|---|---|
| `arc_track.png` | `rbxassetid://127902056739413` | outline #0A0712 11.52 px under the track #2A2440 6.72 px (baked) |
| `arc_stroke.png` | `rbxassetid://135340527120985` | white 6.72 px: the fill, the ghost, the red flash (tinted) |
| `arc_shine.png` | `rbxassetid://91332740625779` | white 7.6 px: the full shine |
| `arc_highlight.png` | `rbxassetid://107459641280816` | white 2.11 px: the light line (path moved (1.4, 0.6), 2.5 px in from each end) |
| `arc_dot.png` | `rbxassetid://84401350923897` | white disc: the round ends at the crop lines, the meniscus |

## How it draws (CrosshairRig)

- `gaugeStyle(box)` is read every Render (live switch); an Arc box gets its parts at bind (`applyGaugeStyle` in `new`).
- Parts (ImageLabels, AnchorPoint 0.5, above the crosshair and its ticks; warmed with PreloadAsync on a running client): `ArcTrack`, `ArcRed`, `ArcGhost` + `ArcGhostEnd`,
  `ArcFill` + `ArcFillEnd`, `ArcHighlight` + `ArcHighlightEnd`, `ArcShine`, `ArcMeniscus`. The pool's bubbles move above
  them in arc mode (back under the ticks for the pill).
- The fill / ghost / red / light line / shine are the arc pictures cropped along the arc by a vertical `UIGradient`
  ("Crop", Rotation 90; the arc is monotonic in y). Each crop end is solid at its line with a 0.5 px soft edge; the
  upper half of a dot (its own half-crop) keeps the end round. Placement uses Scale of the 200 px rig box (sub-pixel:
  UDim offsets are whole px), so the dots sit exactly on the crop lines.
- The ghost and the red flash lie exactly on the track, so they are drawn solid in their colour pre-mixed over the track
  colour (same look as 90 % / 95 % opacity, and no double-blend hairline where a dot meets its crop; seen and fixed in the
  Edit preview).
- Every arc point goes through `arcPlace`: the full pop about the arc's middle (Figma (987, 537)), the refused shake
  along the arc's x, then the rig's turn (the squid tilt, about the crosshair centre).
- API kept: `SetGauge(fraction, low, color)`, `SetGaugeAlpha(show)`, `Render(now, fading)`, `Reset`, `Inspect`. New:
  `rig:Refused(now)`; `Inspect().Gauge.Style` ("Arc" / "Pill") and `Inspect().Arc` (Fraction, Ghost, Shake, Pop, Tilt,
  Shining, Red, Meniscus, Length; nil on a pill); exports `CrosshairRig.arcAt(share) -> point, outward normal`,
  `CrosshairRig.ArcLength`, `CrosshairRig.gaugeStyle(box)`.

## Motion built (PLAN §5)

| # | Built |
|---|---|
| I1 | Ghost: pale ink (`ink:Lerp(white, 0.7)`, 90 %) from the fill's top up to what was spent; holds 0.18 s after `Shot()` or any drop of the share, drains 1.6/s, never more than 0.14 over the fill; none while a gun switch eases the share (0.5 s). The fill shows GameplayScreen's eased share (12/s) as the pill did: no extra lag added. |
| I2 | While the share rises (the rig's existing refill detection): a white meniscus (r 2.6, 0.65 + 0.3 sin(2πt/0.25)) on the fill's top, and the rig's pooled ink bubbles (live D24 look, ~15/s, 1.6-3.4 px, 10-22 px out, 0.5-0.8 s, white ring pop) spawned in the top 30 % of the fill and rising along the arc's OUTER normal, drifting up 8 px. `Arc.Bubbles.InnerShare = 0` (the preview sent a quarter inward; the plan says outer side; set 0.25 to match the video). |
| I3 | On reaching full: a white 14 px band (soft 3 px ends) runs up the arc in 0.3 s (opacity 0.95 (1 - u²)) and the arc pops x1.1 (0.3 s, the preview's bump) about its middle. Not when the share reaches full within 0.7 s of a gun switch (the ease to a fuller gun) or after Reset. Visibility stays GameplayScreen's (in 0.18 s on use, out 0.45 s 2 s after full, D13). |
| I4 | Low (GameplayScreen's flag: ≤ 25 % with ≥ 1 round, or the tank ≤ 25 %): fill and its round end pulse toward #ff4b4b, up to 60 %, at 9 rad/s. No text. |
| I5 | `rig:Refused(now)`: the arc shakes ±3.2 px (26 Hz, decaying over 0.3 s) and its empty part (from the top end down to the fill; the whole arc when empty) flashes red twice (0.125 s on / off). Calls within 0.5 s of the last are ignored. No shake with reduced motion (the red stays). The pill ignores it. |
| I6 | Reload: fed by GameplayScreen as before (rises to 0.82, tops off); the arc shows it with the meniscus, bubbles, and the shine + pop when full. |
| I7 | The squid tilt (the rig's 20°) turns every arc part about the crosshair centre; on a slot without a magazine the arc shows the tank (GameplayScreen's share). |

Not drawn during a UiScreens fade (`still`): the shine, the red flash and the meniscus (as the pill's bubbles).

## Specs (run only my filters, through `TestRunner.RunDetailed` + FreshRequire)

| When | Hud/CrosshairRig | Hud/HudPolish | Hud/CrosshairSettings |
|---|---|---|---|
| Baseline (before any push) | 32 / 0 | 22 / 0 | 19 / 0 |
| Rig + config pushed, old specs | 32 / 0 | 22 / 0 | 19 / 0 |
| New spec (rig 79687) | 43 / 0 | 22 / 0 | 19 / 0 |
| Final (rig 80150, after the picture warm-up) | **43 / 0** | **22 / 0** | **19 / 0** |

New cases in `Tests.Hud.CrosshairRig.spec` (11): the Figma geometry / colours / motion numbers / asset ids and the length
table (bottom -> top, monotonic, outward normals, inside the 200 px box); the switch (absent = pill and no arc parts,
"Arc" live on and off, parts made at bind); the Figma spot and the fill crop following SetGauge with the round end on the
crop line, full / empty, the light line, the fade; I1 ghost hold / drain / cap; I2 meniscus + bubbles only while rising,
outer side only, above the arc; I3 shine 0.3 s + x1.1 pop about the pivot, none after a gun switch; I4 low pulse
(60 % at 9 rad/s); I5 shake ±3.2 for 0.3 s, two red flashes on the empty part, the 0.5 s gap, reduced motion, the pill
ignores it; I7 tilt carrying the arc, its round end and bubbles; Reset; and GameplayScreen on a template copy drawing
the arc from the attribute alone (the pill without it).

Two spec runs lost their MCP reply while Studio was busy with other sessions (10-17 s per filter); the runs themselves
finished (`task.spawn`, result read back from a temporary `ServerStorage.DevTools` attribute, cleared afterwards).

## Visual check (Edit, no playtest)

`preview_open*.lua` built a non-Archivable `StarterGui.ArcPreview_ArcAgent` (CoreGui guis don't draw in Edit captures)
on the right half of the viewport with 8 rigs at x2, each stepped to one moment; `preview_close.lua` removed it and the
pre-push copy `ServerStorage.ArcScratch`. Captures: `captures/arc_preview_edit_x2.png` (0.60 + ghost, refused empty,
full shine + pop, low + refill, squid tilt, lime 0.45, refused at 0.3, lime 0.04 + refill), `captures/arc_preview_zoom.png`,
`captures/arc_render_check.png` (the PIL composite). A peer's two round test maps were on the left of the viewport at
the time; left alone. `smoke.lua` is the pre-push functional smoke test (all motions measured as above).

## Not done / notes

- **The Refused call** (GameplayScreen / MatchHud belong to the feed agent): suggested wiring, guarded so the old rig or a
  Classic crosshair is untouched:
  - GameplayScreen: `function GameplayScreen.OnRefused(self, now) if self._rig ~= nil and self._rig.Refused ~= nil then rigCall(self, "Refused", now) end end`;
  - MatchHud `_hookInkRefusals`: in the `EmptyClicked` handler (a trigger pull with nothing to fire: empty magazine =
    RELOAD, no ink = NO INK) call `hudFeedback(self, "OnRefused", self._now)`; and in `_noteRefused` when it refuses (a
    reload refused for ink). The rig ignores repeats within 0.5 s, so both may call. `now` = the clock Render gets.
- The shine is a soft-ended band, not round-capped; the preview's stray white dot at the arc's bottom end during the
  shine (a zero-length SVG dash) is not reproduced.
- HudPolish's layout checks run on the parked V1 template (no `GaugeStyle`), so they measure the pill. The arc stays
  inside the crosshair box (x 15.4..38.7, y -48.6..42.4 design px from the centre); a Trythis-template overlap check, if
  wanted, belongs with the lead's template spec.
- The arc's pictures are made at runtime (UiPreload walks the bound designer screens, possibly before the HUD rig
  exists), so the rig warms its five pictures itself on a running client (`ContentProvider:PreloadAsync` through the
  instances, in a background thread; skipped in Edit / specs). Not verified live.
- No live playtest (lead's, at the end). Local server on 8866 stopped when done.
