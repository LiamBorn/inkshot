# Crosshair redesign: specs (stream "specs", 2026-10-12)

All three are in Studio (WIP place, `ServerStorage.Tests.Hud`). The local copies here match Studio byte for byte.
Checksum = (h*31 + byte) mod 2^32 over the source.

| Spec | Before | After | Change |
|---|---|---|---|
| `Hud/CrosshairRig.spec` | (new) | 508173500 | New: 21 tests |
| `Hud/HudPolish.spec` | 3794700834 | 2809192686 | Gauge test split into a rig test and a Classic test; the layout check includes the rig's gauge |
| `Hud/HudScreens.spec` | 182718669 | 1965534892 | One added check: on a rig screen, `Inspect().Crosshair.Gauge.Fraction` is about 9/12 |

**Re-apply files:** `HudPolish_edits.json` and `HudScreens_edits.json` hold the exact `multi_edit` old/new strings.

**How the spec files were edited:**
- `multi_edit` can't address a name with a dot in it.
- So each existing spec was renamed to a plain name (`HudPolishSpecEdit` / `HudScreensSpecEdit`), edited, then renamed
  back. Its checksum was checked before and after.
- `CrosshairRig.spec` was created as a plain-named placeholder with `multi_edit`. Its source was then pushed from
  `http://127.0.0.1:8892/specs/CrosshairRig_spec.lua` (checksum checked), and it was renamed.

## CrosshairRig.spec (21 tests)

The rig runs on a detached 200 × 200 "Crosshair" Frame in a ScreenGui that is never parented. A synthetic clock steps
it in frames of 1/240 s, with no real waiting. Each test checks `Inspect()` after `Step` + `Render`.

**CrosshairConfig (4 tests):**
- Every non-retired gun gets a class, and the named mappings hold. GyreSplatling resolves to SMG through
  `ByReticle`. An unknown gun, `""` or `nil` gets the Default.
- `minSpread` = `Spread.Ground` × `FirstShotScale` for every gun. It is 0 when the gun has no spread data.
- The gauge geometry matches the plan, and equals the video's numbers × 2/3.
- The plan's motion constants are pinned.

**Detached rig (3 tests):**
- `new()` builds a `CrosshairRig` Frame, and all six classes render with `still` set to both false and true. There
  are more than 20 GuiObjects, and `Destroy` removes the rig.
- The style changes on the Step after `WeaponId` changes, and a weapon switch ends at rest.
- These states render without errors:
  - sniper charge and zoom: `Charge` follows the input;
  - the RPG: `Loaded` is false at 0 ammo and while reloading, and true after the reload;
  - every class while reloading;
  - hostile: `Hostile` is above 0.9 after 0.3 s and below 0.1 after 0.3 s off.

**Squid tilt (5 tests):**
- **Dive:** within 0.06 s the tilt is +20 ±0.6 with Side 1. Moving left, it is −20 within 0.06 s with Side −1.
  - Some drawn part (or the root) carries the turn.
  - The root keeps its Position, AnchorPoint and Size, so the centre never moves.
- **Moving straight:** the tilt keeps the last side.
  - Sideways input of 0.1 / −0.1, inside the 0.3 dead zone, changes nothing.
  - A camera turn of 30°/s changes nothing; 100°/s picks the side.
  - Sideways movement beats the camera turn.
- **Diving while strafing left:** Side is already −1 in kid form. The tilt never goes above 0, and it ends at −20.
- **Pop-out:** the tilt shrinks steadily and never crosses zero. It is between 5 and 15 at 0.05 s (an ease, not a
  snap), and under 1.05 at 0.25 s.
- **Reduced motion:** the tilt stays below 0.001 through the dive, a side switch, a camera turn and the pop-out.

**Arms (3 tests):**
- **Rifle shot:** the peak is Kick (5) ±1.25. It is under 1 px after 0.5 s.
- **Bloom:**
  - opening reaches ≥ 80 % of the target in 0.08 s;
  - closing is slower than opening;
  - the arms clamp to Max (62);
  - a spread below the first-shot cone gives about 0, never a negative value.
- **Squid pop:**
  - the dive's peak is between 0.8 × 27 and 27 + 3;
  - it settles to SquidHold (12 ±2) at Swim 1, and to about 0 at Swim 0;
  - a side switch at Swim 0 peaks between 0.6 × SidePop and SidePop + 2;
  - after the pop-out the arms are under 1.

**Gauge, pose, hits and reset (4 tests):**
- **Gauge:**
  - `SetGauge(0.5)` + `SetGaugeAlpha(1)` + one `Render` gives Fraction 0.5, Shown, Alpha above 0.99, and more parts
    drawn;
  - the gauge turns with the squid tilt;
  - alpha 0 hides it, back to the same part count;
  - `SetGauge(0.1, true)` sets Low.
- **Pose:**
  - `SetPose(1, false, 1, 0)` sets Visible to false, and `SetPose(1, true, 1, 0)` sets it back to true;
  - `Scale` follows pose × kick.
- **Ready pop:** about ×1.12 when a reload ends, none with Reduced, and back to rest after.
- **Hits and reset:**
  - `Hit` with "hit", "head" and "kill" doesn't error;
  - `Reset` mid-dive, mid-kick and with the gauge up doesn't error;
  - afterwards the rig settles to Rifle, tilt 0 and arms under 1.

**GameplayScreen (2 tests):** these are skipped, with the reason, unless GameplayScreen's source mentions
`CrosshairRig`. A game VM, which can't read source, asks a screen instead.
- **Live template:**
  - `Inspect().Crosshair` is present with Style "Rifle" (InkAK) and a `Gauge`;
  - its Root is under `Screen.Crosshair`;
  - `InkTank` is hidden, and `Reticle` is hidden or transparent;
  - slot 2 gives "Pistol".
  - This test is skipped if the live template itself is rolled back to Classic.
- **Classic copy** (`CrosshairStyle = "Classic"` set on the clone): `Inspect().Crosshair` is nil and there is no
  `CrosshairRig` descendant.

## HudPolish.spec

**The gauge test** ("shows the gun's magazine in the gauge…") became `gaugeScenario(classic)`, with two `it`s.

- **The live template (the rig):**
  - "up" means `Inspect().Crosshair.Gauge.Shown`, and `InkTankShown` must equal it;
  - `Crosshair.InkTank.Visible` must stay false at every check;
  - the share is `Gauge.Fraction`, and the fade is `Gauge.Alpha` (1 when faded in, 0 after hiding);
  - there is no bubble check.
- **The Classic clone:** the old assertions are kept, including tank visibility, `Fill.Size.Y.Scale`, the
  `BackgroundTransparency` fade and the refill bubbles. It also asserts that no rig is built.
- **A screen without a rig** (`Inspect().Crosshair` nil) falls back to the old tank's checks.

**The layout test:** "Crosshair.Reticle" and "Crosshair.InkTank" stay in the list. They still exist, hidden, and the
Classic rollback shows them.
- A virtual rect "CrosshairRig.Gauge" was added to the HUD parts and to the countdown-ring clearance check.
- It comes from `CrosshairConfig.Gauge`: the drop and its `OutlinePixels` border, and the bar plus the 1.4 px
  outline, about the Crosshair box's centre.
- The rect works out to about x 1001–1046, y 587–639 on 1920 × 1080. It is clear of every part.

**Header:** `CrosshairConfig` is now required.

## HudScreens.spec

In "has no killstreak meter; the ink and health fills keep their edges", after the old `InkTank.Fill` checks (which
still hold, since the old fill is still written):

```lua
local rig = (view :: any).Crosshair
if rig ~= nil then
	t.expect(rig.Gauge.Fraction).toBeCloseTo(9 / 12, 0.01)
end
```

## Results (Edit mode, filtered)

| Filter | Result |
|---|---|
| Hud/CrosshairRig | 21 / 0 / 0 |
| Hud/HudPolish | 20 / 0 / 0 |
| Hud/HudScreens | 39 / 0 / 0 |

These ran against CrosshairRig 1669709399, CrosshairConfig 434408974 and GameplayScreen 1851347928 (integration live).
