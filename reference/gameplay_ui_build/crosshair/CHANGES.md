# FinalV5 piece C · "crosshair": the ink arc becomes the ammo bar (2026-11-18)

Contract: `reference/gameplay_ui_build/CONTRACT.md` § C. Plan: `reference/gameplay_ui_plan/PLAN.md` round 3 point 2, D24 / D25,
§5 M6–M9 / M14; numbers from the preview engine `preview/gameplayui.js` (`buildTicks`, `setArc`, `ui._empty`, `ui._reload`,
`ui.switchTo`, the render loop's tick colours).

## Status

- **Pushed (Edit, multi_edit exact hunks, checksums verified before and after):** CrosshairRig, CrosshairConfig. InkWarning
  needed no change. New spec `Tests.Hud.FinalV5Crosshair.spec`. The draft's `Screen.Crosshair` carries the switches.
- **FinalV4 (the live template) is untouched and behaves exactly as before** (no `ArcLook` on its Crosshair: the rig makes no
  bar part and draws the ink arc + bubbles as before; spec case "FinalV4 unchanged" + all 76 `Hud/Crosshair` specs).
- **Owed to the lead:** GameplayScreen hunk C1 (exact bar numbers: MagSize with passives, the reload's exact length), the two
  spec hunks S1 / S2 at the swap, the live checks below. A real Studio screen capture is owed: the Mac's screen was locked
  (front app `loginwindow`), so `screen_capture` timed out; the visual check was rasterized from the GUI state Studio
  computed instead (below).

## Scripts (bytes / checksum `(h*31+byte) mod 2^32`)

| Script | Before | After |
|---|---|---|
| `StarterPlayer…UIController.MatchHud.Screens.CrosshairRig` | 94142 / 751885590 | **113345 / 3168007903** (16 hunks) |
| `ReplicatedStorage.Shared.Config.CrosshairConfig` | 21228 / 2892894915 | **24592 / 3512692002** (2 hunks) |
| `…MatchHud.Screens.InkWarning` | 6273 / 2975862384 | unchanged |
| `ServerStorage.Tests.Hud.FinalV5Crosshair.spec` | — | **34718 / 1463850930** (new; created as `FinalV5CrosshairSpec`, renamed) |

Copies: `before/` (pulled = the 11-14 snapshot files, same checksums as `../before/checksums_2026-11-18.txt`), `after/`
(built by `code/build_after.py` from the hunks in `code/hunks_*.json`; Studio's sources equal them byte for byte). The same
hunks were first pushed to non-Archivable draft copies (`ServerStorage.DevTools.C5Drafts_crosshair`, deleted) and every spec
ran against them through a FreshRequire-with-drafts loader (`code/draft_loader.lua`, `code/spec_run.lua`) before the push.

## What changed

**On a Crosshair box with `ArcLook = "Ticks"` (only the FinalV5 draft has it) CrosshairRig draws the ammo bar in place of
the ink arc and its bubbles.**

| Moment | The bar (FinalV5) | Numbers |
|---|---|---|
| Loaded | one tick per round of the held gun (`MagSize`) on the board's quarter ring: centre = crosshair centre + (3, 1), r 56.4–64.8, from the bottom end (90°) round to the top-right (0°); lit from the bottom | a tick = 70 % of its step (80 % with 12 or fewer); lit white @ 95 %, spent white @ 22 %; white, not team ink |
| A shot (M6) | the top lit tick dims on the shot's frame (`Shot`, predicted); the record's `Ammo` then takes the prediction; one the server never takes lights again after 0.5 s | instant |
| Top-up (M6b) | ticks relight one by one (the record's `Ammo` rising) | instant per round |
| Low | the lit ticks pulse toward red: the arc's I4 pulse (`Arc.Low`: #FF4B4B, Mix 0.6, 9 rad/s) on `AmmoModel.isLow` (≤ max(1, floor(25 %))), never a full magazine | live rule |
| Empty (M7) | every tick dim + one pink #F43476 flash | spent ticks → pink at 82 %, back over 0.45 s quad out |
| Reload (M8) | the ticks hide; the solid ring (the AmmoRing picture, cut by a UIGradient through the ring's centre) rises from the bottom end to full | ticks 0.08 s quad out; ring linear over the reload: `ReloadEndsAt` − `ServerNow` (needs C1), else the gun's `Magazine.ReloadTime` from when the bar saw it |
| Done (M9) | all ticks lit + the bar pops ×1.06 → 1 about the ring's centre; the flag clearing before the rounds arrive shows full (no dip, 0.4 s); a reload cut short well before its end (> 0.3 s early) pops nothing | 0.22 s quad out |
| Switch (M10) | rebuilt for the new magazine at once (no flash, no pop; a running reload is dropped, the live rule) | instant |
| Grenade (no magazine) | one solid ring = the ink tank: the gauge's eased share from GameplayScreen (live), white, the live low pulse | live |
| Rocket (1 round) | its one tick is the whole ring (lit loaded / dim spent), the reload ring as above, never "low" | — |
| Idle (D24) | stays on while a gun is held (no 2 s fade); `ArcAlways = false` on the box brings the arc's fade back | — |
| Ink Form | turns with the rig's squid tilt (±20°) at full strength (only NewCrossHair dims) | live |
| Refused trigger | the arc's I5: the bar shakes ±3.2 px and its spent ticks flash red twice | live |

- Parts (made at the bind on a "Ticks" box, non-Archivable, in the arc's layers): `AmmoTick1..64` (Frames), `AmmoRound`,
  `AmmoFill` (+ `Cut` UIGradient), `AmmoTrack` (pictures: AmmoRing `rbxassetid://89660530223561`).
- `Inspect().AmmoBar`: On / Look / Weapon / Mag / Lit / Record / Pending / Reloading / Drawn / Ticks / Fill / TickAlpha / Alpha /
  Pop / Flash / Low. `Inspect().Gauge` still reports GameplayScreen's fade, so HudPolish / HudRedesignAim keep their checks.
- The Step input takes three optional fields: `MagSize`, `ReloadEndsAt`, `ServerNow` (GameplayScreen passes them with C1).
  Without them: the gun's WeaponConfig `Magazine` (Size, ReloadTime) — exact for every gun except the passives
  (Deep Mag +6, Extended Clip +4, Quick Mag / Hot Loader ×0.85).
- **The solid ring's cut.** Roblox clips rectangles only and the ring must turn with the squid tilt, so the AmmoRing picture
  is cut by a hard UIGradient step through the ring's centre (the picture's top-left corner) at the fill's front angle. The
  turned gradient's mapping was measured in Studio (`captures/gradient_test*.{jpg,png}`): it runs edge to edge through the
  picture's centre, t = 0.5 + ((u − 0.5) cos r + (v − 0.5) sin r) · max(|cos r|, |sin r|); three samples fit within the
  capture's ±1.5 px calibration (neither the "clamped" nor the "corner to corner" model fits).
- **RELOAD / NO INK in Luckiest Guy:** no code change needed. InkWarning copies the template's own `Crosshair.Points.Label`
  and `Actions.ReloadKey.Keycap`, which the lead's FinalV5 base already set to Luckiest Guy (FinalV4 keeps FredokaOne). The
  spec proves both. Its place is unchanged (right of the bar's top end).

## Template builder

`template_crosshair.lua` (idempotent, pasted inline; touches only `Drafts.GameplayHUDScreen_FinalV5.Screen.Crosshair`): sets
`ArcLook = "Ticks"`, `ArcAlways = true`, `AmmoBarLook = "Plan"`, `AmmoBarNote`. Run 2026-11-18; no template parts (the rig
builds the bar at runtime). The live FinalV4 Crosshair has no `ArcLook` (checked).

## The user's video, re-checked (source/frames arc_*, xhair_*; close-ups in captures/video_*)

- Matches: one tick per round, lit from the bottom end; one tick goes per shot; the reload refills one solid bar from the
  bottom end with a radial front; the ticks come back all lit.
- **Differs from the plan (built as the contract; one switch away):** the video draws the **spent ticks dark** (black
  ≈ 60–70 %, measured at 2:03.1) and the reload's **unfilled part as a dark track** (2:04.9–2:07.0); the plan / contract say
  spent = white 22 % and no track. `AmmoBarLook = "Video"` on the template's Crosshair gives the video's look
  (`CrosshairConfig.AmmoBar.Looks.Video`: black 62 % ticks + track); preview panels 9–10 show it. The user's call.
- The video's ring is smaller (r ≈ 45 px at 1078p) and the ticks start right under the crosshair; the board's ring
  (r 56.4–64.8, bottom-right quarter, centre + (3, 1)) is the user's design and is what is built.

## Specs (filtered, Edit; `RunDetailed` in a task, results read back)

| Filter | Drafts (before the push) | Live (after the push) |
|---|---|---|
| `Hud/FinalV5Crosshair` | 20 passed, 0 failed, 1 skipped | **20 passed, 0 failed, 1 skipped** |
| `Hud/CrosshairNew` | 16 / 0 / 0 | **16 / 0 / 0** |
| `Hud/Crosshair` (CrosshairNew + CrosshairRig + CrosshairSettings) | 76 / 0 / 0 | **76 / 0 / 0** |

The skipped case is "takes the record's MagSize from GameplayScreen (a Deep Mag AK: 36 ticks)": it runs once C1 is in.
C1 itself was tried on a draft GameplayScreen: a Deep Mag AK drew 36 ticks, a 1.36 s Quick Mag reload filled exactly
(0.490 at 0.667 s), it landed with the pop.

**Post-swap simulation** (a private ScreenCloner returning a folder with a copy of the FinalV5 draft as GameplayHUDScreen
and FinalV4 parked in Drafts; nothing live touched): `Hud/FinalV5Crosshair` 20/0/1 (its post-swap branch);
`Hud/CrosshairRig` 1 failure (line 1688, the arc on a GameplayScreen copy) and `Hud/CrosshairNew` 1 failure (line 923,
`checkNew` wants the ArcTrack) — **with S1 / S2 both pass (41/0, 16/0)**. Not mine, for the lead: `Hud/HudPolish` fails 2
(the hit goo / ink drops: piece E's `HitGoo = false` on V5) and `Hud/HudRedesignAim` fails 1 (line 405 expects no
`HealthBar`: piece A's new section) on the FinalV5 template.

## Visual check (Edit)

`code/preview_bar.lua` built 12 rigs on the drafts in a non-Archivable `StarterGui._C5_AmmoBarPreview` (removed). Studio
could not draw (screen locked: `RenderStepped` 0/s, `screen_capture` timed out twice), so every visible part's
AbsolutePosition / Size / Rotation / colour / transparency / gradient was read from Studio (`captures/preview_state_draft.json.txt`)
and rasterized (`code/raster_preview.py` → `captures/preview_raster_draft.jpg`): full 30, 25 left, empty + pink flash,
reload 45 %, pistol 12 (9 left), grenade ink 60 %, low 6/30 at the red peak, landed ×1.06, the video look (25 left,
reloading over the dark track), Ink Form +20°, the rocket's one round. `captures/compare_r3_bar_states.jpg` puts six of them
under the plan's `page/stills/r3_bar_states.jpg`: the same ring, tick widths, dim / pink / solid looks.

## For the lead

1. **Apply C1 to GameplayScreen** (exact strings in `code/lead_hunks.json`; the old string matched once at 20:19 in
   107630 / 2820394701, `rigCall(self, "Step", …)` at line 1193). It adds `MagSize`, `ReloadEndsAt`, `ServerNow` to the
   rig's Step input; FinalV4 ignores them. Then `Hud/FinalV5Crosshair` runs its 21st case.
2. **At the swap, apply S1 / S2** (same file): `CrosshairRig.spec` `hudCopy` and `CrosshairNew.spec` `onTemplate` clear
   `ArcLook` on their template copies so their ink-arc checks keep testing the arc (no-ops before the swap).
3. **Attributes:** nothing to set at the swap: the draft's Crosshair already has `ArcLook = "Ticks"`, `ArcAlways = true`,
   `AmmoBarLook = "Plan"`. The user's choice: `AmmoBarLook = "Video"` for the video's dark spent ticks + track.
   Rollback without the swap: remove `ArcLook` (the arc comes back live).
4. **Live checks owed** (Duel / TDM): ticks drop on the shot's frame (prediction vs ping), top-up relights, empty flash →
   auto-reload 0.2 s → ring → landed pop; R mid-magazine; a switch mid-reload (no ring / pop on the other gun); pistol 12,
   shotgun 6, sniper 5, burst 24, a passive magazine (Deep Mag 36, needs C1); grenade ink ring + low pulse; RPG ring; Ink
   Form tilt; a refused trigger (no ink); RELOAD / NO INK in Luckiest Guy beside the bar; phone / tablet / console sizes;
   the real look on bright floors (white 22 % spent ticks may read faintly there: the video's dark look is the alternative).

## Files

- `template_crosshair.lua` — the template builder.
- `before/`, `after/` — exact sources (InkWarningModel read only).
- `code/build_after.py`, `code/blocks/` — the hunks' source; `code/hunks_*.json` — the pushed hunks; `code/lead_hunks.json` —
  C1, S1, S2.
- `code/specs/FinalV5Crosshair.spec.lua` — the spec; `code/draft_loader.lua`, `code/spec_run.lua`, `code/preview_bar.lua`,
  `code/raster_preview.py` — dry runs and the preview.
- `captures/` — video close-ups, the gradient measurement, the rasterized preview and the comparison with the plan's stills.
