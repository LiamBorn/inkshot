# A2 — GameplayScreen: aim area and bottom row (2026-10-11, HUD redesign)

Lane A2 of the Gameplay HUD redesign (`reference/hud_redesign/PLAN.md` §1 R1 / R3c / R3d / R6, §2). Studio was only
read (Edit mode); nothing in the place was changed.

| File | Checksum (h*31+b) | What |
|---|---|---|
| `a2/new/Client.Controllers.UIController.MatchHud.Screens.GameplayScreen.lua` | 981543497 (172650 B) | base 1205184646 + lane A2 |
| `a2/specs/HudRedesignAim.spec.lua` | 2931742229 | new spec → `ServerStorage.Tests.Hud.HudRedesignAim.spec` |
| `a2/harness.lua` | 2520218126 | runs a spec against the LOCAL GameplayScreen + core/HudMotion (FreshRequire; read only) |

Everything is gated on the ScreenGui attribute `Redesign == true`. Without it the screen does exactly what it did
(the existing HudScreens and HudPolish specs pass against this copy, see "Verification").

## Merge notes (for `tools/merge_gameplay.sh`)

- **A1-provided line, kept in my copy so it compiles alone:** line 95,
  `local HudMotion = require(script.Parent.Parent.HudMotion)` (right after the `InkSplat` require). Drop it if A1 put
  the same line somewhere else.
- **Not added:** `Options.Motion`, `Fields._redesign`, `Fields._motion`. My code reads them without depending on their
  declarations:
  - `_buildAim`: `On = (self :: any)._redesign == true or gui:GetAttribute("Redesign") == true`.
  - `presenceOf(self)`: uses `(self :: any)._motion` when it is a table (the HudMotion), else `self._options.Motion`.
  - Heads-up for A1: **the base already has `_motion: string`** ("Splat" / "Goo", from the MotionStyle attribute),
    used in `new`, `_stepScores`, `_stepBar` and `_stepSplats`. Whatever A1 renames, `presenceOf` keeps working. If
    the HudMotion ends up under another field name, change that one line.
- **My edits in shared places** (one or two lines each):
  - `Fields`: `_rdAim: any` after `_enemyHome`.
  - `new`'s fields literal: `_rdAim = nil` after `_enemyHome = nil`.
  - `new`'s end, just before `return self`: `self._rdAim = GameplayScreen._buildAim(self)`.
  - `Step`: `self:_stepAim(frame, entry)` right after `_stepHealth`.
  - `Reset`: `GameplayScreen._aimReset(self)` after the enemy border's hide.
  - `Inspection` type: `RedesignAim: { [string]: any }?` after `EnemyInkBorder`.
  - `Inspect()`: `RedesignAim = GameplayScreen._aimInspect(self)` after `EnemyInkBorder = ...`.
  - `Destroy`: `GameplayScreen._aimDestroy(self)` after the `_specialShine` block.
  - `_showParts`: a gated `GameplayScreen._aimScrims(self)` at its end.
- **Gated edits inside my lane's functions:** `_stepCrosshair` (the bloom, the reload start), `_stepEnemyBorder`
  (delegates to `_aimBorder`), `_stepItems` / `_stepPanel` (idle tint, the switch), `_stepHealth` (hit / heal hook,
  Pour on the fill, ghost, hit line and number).
- **New section** "(2026-10-11, HUD redesign) The aim area and the bottom row", placed just before
  "-- Frame loop and inspection". It holds the constants, types, helpers, the pure maths, `_buildAim`, `_stepAim`,
  the `_aim*` hooks and the public `OnShot` / `OnHit` / `OnSplat` / `OnGrenade`. Its doc block lists the behaviour.
  None of A1's functions are touched.

## What changed, per item

1. **Crosshair** (`reticleKick`, `stepAimCrosshair`).
   - `_stepCrosshair` keeps the spread's bloom in `aim.Bloom`. `_stepAim` writes HudBloom = bloom × kick × Pose("Reticle").
   - Kicks (`HudMotion.kick`, real time):
     - a shot: ×1.07 over 0.09 s;
     - a hit: ×1.16 over 0.16 s, ×1.22 when `heavy`;
     - a splat: ×1.26 over 0.3 s.
   - Flash: a runtime copy of the reticle image, `Reticle.HudFlash` (non-archivable, 84/72 the size, on top). It is
     white at 50 % (65 % heavy) fading over 0.16 s on a hit, red (238, 42, 70) fading over 0.42 s on a splat. During
     the splat flash the reticle itself is tinted toward RED + 20 % white.
   - The InkTank stays hidden until Pose("Reticle").Shown.
   - With reduced motion there is no kick; the flash still shows.
2. **RELOADING.** When `_stepCrosshair` first sees `Reloading` it stores `ReloadAt`. The Ammo label then stamps in
   from ×1.3 (`HudMotion.stamp`, on its own `HudMotion` UIScale), starting at full size on the very frame it is seen.
3. **EnemyInkBorder** (`_aimBorder`, `enemyBorderPose`).
   - Entering: the size goes from ×1.3 to ×1 (quartic out over 0.16 × TimeScale = 0.64 s) while it fades in over
     0.12 s. Then it holds still, with no breathing.
   - Leaving: it fades out over 0.6 s while growing to ×1.05.
   - Re-entering mid-fade lands from where it is.
   - Same tint and per-image fade as before. The size is scaled on `Size` (centre-anchored), as before.
4. **Health** (`_aimHealthChange`, `hpNumberLook`, `lowHealthAlpha`, `stepAimHealth`, Pour inside `_stepHealth`).
   - A hit: the number goes red → white and ×1.12 → ×1 over 0.3 s, opaque. At rest it keeps
     HealthTextTransparency (0.25) and no stroke.
   - A heal: a rise of ≥ 10 % of MaxHP within one heal (rises less than 0.6 s apart) plays one shine along the fill.
     It is a frame-stepped white band, `Fill.HudShine`; HudMotion.Shine needs an image and the fill is a Frame.
   - ≤ 30 % health:
     - the number pulses ×(1 + 0.06·(0.5 + 0.5·sin 7.5t)), goes half-way to (255, 150, 160) and turns opaque;
     - `gui.Overlays.LowHealthEdge` shows, its bands' BackgroundTransparency = clamp(1 − a/0.55) with
       a = (0.32 + 0.22k)(0.75 + 0.25(0.5 + 0.5 sin 7.5t)) and k = (0.3 − f)/0.3;
     - the edges hide above 30 % and while splatted, and are rewritten every frame they show (coordinator request).
   - Match start / respawn:
     - Pose("Health") goes on the HealthBar's `HudMotion` UIScale (with rotation);
     - the fill, ghost and hit line are multiplied by Pour("Health"), and the number shows ceil(HP × pour);
     - none of this happens with reduced motion.
   - The respawn's 0 → full is never counted as a heal.
5. **Weapon panel** (`_aimGunTint`, `_aimSwitch`, `stepAimPanel`).
   - Guns not in hand (panel and touch slot row) are WHITE at transparency 0.38. Their `WeaponShadow` copy goes to
     transparency 0.5 (it was 0.805 at the old idle look).
   - A switch:
     - `Highlight.Plate` gets one HudMotion.Shine (0.45 s, Width 0.22, Strength 0.35, starting 0.05 s in);
     - GunName's PanelPop stamps from ×1.3;
     - the new slot's Key goes yellow (255, 226, 64) and back to white over 0.5 s.
   - The PanelPop Back tween is not used on Redesign screens.
   - Presence: Pose("Weapons") on the panel's `HudMotion` UIScale. Slide("Weapons") becomes a Position X offset =
     round(slide × px per design px), on top of the authored Position.
6. **Key bar** (`grenadeReady`, `grenadeLook`, `stepAimKeyBar`).
   - Affordable = ink ≥ `Catalog.subInkCost(slot 3's weapon)`. The ink is PredictedInk when MatchHud gives it, else
     the record's Ink. Without a utility it counts as affordable.
   - Not affordable: within 0.25 s the label text lerps to (190, 186, 204), and every transparency under
     `GrenadeKey` (label, its shadow copy, key cap, cap text, strokes, UIShadow) goes toward 42 % visibility.
   - Affordable again: back over 0.25 s with a punch ×1.14 (kit time).
   - `:OnGrenade` punches it ×1.12 (kit time).
   - The scale goes on `GrenadeKey`'s `HudMotion` UIScale (label and cap move as one group). Pose("KeyBar") goes on
     the KeyBar.
   - No notice (D8). Transparencies are only written while no UiScreens fade runs.
7. **Key pills** (`fitPill`, `pillLeft`, `stepAimRows`).
   - **Decision:** a pill's left end = min(authored left, text left − 14 design px). The right end stays fixed and the
     Outline keeps its 2 px inset.
     - So the pills keep the approved uniform 1690..1888 column and only grow when a label needs it. Measured on the
       draft at 1919×1080: "Leave?", "Leaving...", "In combat" and "Can't now" all fit, with 28–61 px to spare.
     - The brief's literal rule (always text − 14) would shrink "Lobby" to 143 px and make the column ragged. Say if
       you want that rule instead: it is the one `math.min` in `pillLeft`.
   - The pill is only measured while its row is at rest (scale 1, no turn), from TextBounds as drawn. The pill
     geometry is kept in each row's own width units, so it works for InspectKey's different row (156 px).
   - Presence: Pose("Key1/2/3") on the visible rows, top to bottom by authored Y. The pose goes on each row's own
     `HudMotion` UIScale, never on its Keycap. The Inspect cap keeps its single `HudPop` for `SetInspecting`.
8. **Minimap** (`stepAimMinimap`).
   - Pose("Map") goes on the Minimap.
   - Pose("MapPill") scale goes on Pill and Keycap, scaled as one group about the pill's centre (the cap's Position
     follows). There is no turn, so the two never come apart.
   - The card's shine (0.7 s, Width 0.25, Strength 0.6) plays once per landing when Since("Map") passes 0.5 s. It is
     carried by `Minimap.CardShine`: a see-through, non-archivable copy of the card image at the Gloss's ZIndex,
     above MapScreen / Gloss and under the MAP pill. On the Card itself the map screen would cover the sweep, unlike
     the preview.
9. **Reticle presence.** Pose("Reticle") is multiplied into HudBloom, and the InkTank is hidden until it is Shown.

**Coordinator extras**
- Scrims: `_showParts` (so also `SetMapOpen`) hides `Overlays.TopScrim` / `BottomScrim` with Visible while the map is
  open.
- LowHealthEdge: rewritten every frame while it shows.
- First-person gun area: nothing new covers x 1000–1600 / y 600–1080. The plate shine stays inside the existing plate,
  and the panel's intro slide moves it away to the right.

## Signals MatchHud must send (helper C)

All use MatchHud's clock, `self._now` (= frame.Now). They are no-ops on a screen without Redesign.

| Call | When | Source in MatchHud |
|---|---|---|
| `gameplay:OnShot(now)` | every local shot | `options.Weapon.LocalShot` (WeaponController: `Signal<(ShotSpec)>`, fires per local shot) |
| `gameplay:OnHit(now, heavy)` | the viewer's shot hit | `_onEvent("CombatFeedback")` with `feedback.Blocked ~= true`; `heavy = feedback.Zone == "Head"` (my assumption: a head hit pops x1.22, flash 65 %) |
| `gameplay:OnSplat(now)` | the viewer splatted someone | `_onEvent("CombatantEliminated")` with `event.KillerId == localId and event.VictimId ~= localId` (or `CombatFeedback.Killed`, which arrives first; calling both just restarts the flash) |
| `gameplay:OnGrenade(now)` | the viewer threw their grenade | `Net` `"BombEvent"` with `Kind == "Thrown"` and `OwnerId == store.Player.CombatantId` (SubSpecialController has no public signal; a new one there would be cleaner) |
| `options.Motion` | always | the HudMotion whose `:Intro(at)` / `:Reland(at)` MatchHud cues (A1 stores it) |

## HudMotion requests (not edited)

- `Shine` sweeps along the overlay's local X with a fixed `Offset = (-1 + 2u, 0)`. Highlight.Plate is turned −90°, so
  its shine runs bottom → top across the plate's short side; the preview sweeps left → right along it. An option such
  as `Axis = "Y"` (sweep `Offset.Y`) would give the preview's direction.
- `stamp` / `kick` / `punch` take no reduced-motion flag. Callers check `UiFx.IsReducedMotion()` (I do).

## Risks / assumptions

- `TextBounds` under a UIScale: pills are measured only while their row is at rest.
- One UIScale per object: I create `HudMotion` UIScales (non-archivable) on HealthBar, HealthBar.Value, WeaponPanel,
  KeyBar, KeyBar.GrenadeShortcut.GrenadeKey, Crosshair.Ammo, each Controls row, Minimap, Minimap.Pill and
  Minimap.Keycap. Whoever adds key-cap presses (sinking caps) must reuse `Minimap.Keycap.HudMotion` there or press a
  different object. The other caps are untouched by me.
- Transparency writes (HP number, grenade looks) skip frames where `UiScreens.Transitions.IsRunning(gui)`. It is
  required lazily inside a pcall, so no new top-level require is added.
- UDim offsets are whole px, so the weapon panel's slide steps by 1 px.
- The HP number's UIScale pivots on its right-centre anchor, so it grows leftward (the preview pivots it on its centre).
- RELOADING only stamps in. The plan's "fades" on leave is not done (it would fight the screen fades).
- The pour and poses depend on MatchHud cueing `Intro` / `Reland` (C / A1). Without a HudMotion everything rests and
  pour = 1.

## Verification

- Compile (the coordinator's loadstring check, Edit mode): `ok`, for the module and the spec.
- `a2/harness.lua` in Edit mode, with the local copy and core/HudMotion, on detached copies of
  `Drafts.GameplayHUDScreen_Redesign`:
  - **HudRedesignAim.spec: 11 passed, 0 failed, 0 skipped.** It covers kick, hit and splat peaks and rests; the
    RELOADING stamp; the border at land start, landed and still, and its exit; the HP flash and heal shine; the edges
    at 25 % (transparency 0.4326 at sin = 0), hidden at 60 % and while splatted; idle guns with and without
    Redesign; the switch shine, stamp and key flash; the grenade grey-out values, the ×1.14 pop and the ×1.12 throw;
    the pill growth (drawn in CoreGui, measured); the scrims under the map; and the intro poses (fill = Pour, number
    counts up, slide offset, map shine, rest).
  - The base `HudScreens.spec` (39/0) and `HudPolish.spec` (19/0), run against **my copy** on the live template: no
    regressions.
- A 600-frame smoke run on the draft, with an intro, device switches (KeyboardMouse / Gamepad / Touch), map
  open / close, shot, hit, splat and grenade calls, enemy ink, low HP, death, reland, Reset and Destroy: no errors.
- Pill probe in CoreGui (1919×1080): the authored pills cover all live labels. "Leaving the match now..." grows the
  Lobby pill to 1599..1887, with 14.0 px to the text, the right end fixed and the outline inset 2 px.

Run it again:
```lua
local run = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:8872/a2/harness.lua", true))()
return run("http://127.0.0.1:8872/")                                                    -- my spec, my copy
-- run(base, "merged/Client.Controllers.UIController.MatchHud.Screens.GameplayScreen.lua") -- the merged copy
-- run(base, nil, "base/ServerStorage.Tests.Hud.HudScreens.spec.lua")                      -- an existing spec
```
