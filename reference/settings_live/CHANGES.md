# Settings made live + 1st / 3rd person camera (2026-10-10)

## The request

> Now make this live, replace the current Settings Frame and replace it with the one that you just imported, make
> sure to replace all the components within the current settings and change it to the new one.
> Also add a feature within it allowing the user to change it from 3rd person to 1st person.

"The one you just imported" = Figma "Settings" (577:146) → `StarterGui.UI.Drafts.SettingsScreen`
(`../settings_export/README.md`). The current settings frame was the code-built SETTINGS panel of UIController's menus
(`Menus/Screens/Settings`, opened by K / the lobby gear / gamepad Start / the HUD's Settings key / touch SETTINGS).

## What changed

### The template
`make_live.lua`:
- `Drafts.SettingsScreen` → **`StarterGui.UI.SettingsScreen`** (Enabled = false).
- The import as built is kept as `Drafts.SettingsScreen_Import`.
- `ScreenInsets = CoreUISafeInsets`, so the panel stays clear of Roblox's top bar (the old panel did the same).
- Every row's `Card.Face.Description` can wrap to two lines. The box is twice as tall from the same top edge, the
  text is top-aligned and capped at the design's 23 px (`UITextSizeConstraint` + `BaseMaxTextSize`). Real hints are
  longer than the "Description....." sample.
- All anchors are still 0.5, 0.5.

### Registered screen (19 now)
- `Types.Keys` `UiScreens.SettingsScreen`: an in-place one-line edit, so the grenade session's `GrenadesLeft` line is
  untouched.
- `UiScreens/ScreenPolicy`: a new **"Settings" layer, DisplayOrder 57**. That is the old InkMenu panel's order: over
  the results (47-52) and the menu dim (56), under the ink transition (70). The layer frees the cursor and is modal.
  `SettingsScreen` gets a Pop transition; its sounds are false because the menu facade plays its own cues.
- The specs that pin the count go from 18 → 19:
  - `UIKit/UiScreens` (2 tests)
  - `UIKit/Integration/UiTemplatesLive` (`>= 19`)
  - `UIKit/Contracts`

### The settings screen code (UIController Menus)
- **`Screens/Settings`** is now a facade. It draws the designer screen through **`Screens/SettingsDesigner`** once
  UiScreens has bound it. The old code-built screen is kept as **`Screens/SettingsClassic`** (source unchanged apart
  from a note). It stands in for specs, and for a missing or broken template or an open before the bind. The swap
  happens at a Show.
  - The facade exposes `Gui` (the designer ScreenGui) and `Kind()` ("Designer" / "Classic").
- **`Screens/SettingsDesigner`** reads the template; nothing is rebuilt, so it can be restyled in Studio:
  - Tabs: `Tabs.<GroupId>Btn` for each settings group (Controls, Camera, Audio, Graphics, Accessibility).
    - `ControlsBtn`'s authored Face is the normal look and `CameraBtn`'s the selected look. Every tab gets both
      (`Face` / `SelectedFace`) and keeps its own title text.
  - Rows: `List.Row1` is the row prototype, and `Row1-4` are the slots. More rows than slots continue at the same
    step, and RESET moves down with them.
    - Slider rows: drag or click the bar (an invisible `DragArea`), or use left / right. Fill width and knob position
      follow the value. Value shows the formatted value.
    - Toggle rows: **OFF | ON** pills. Choice rows: one pill per value, e.g. **3RD PERSON | 1ST PERSON**, or
      AUTO / LOW / MEDIUM / HIGH. The pills are the tab faces (normal / selected look) in place of the bar.
    - Each row has an invisible `Hit` TextButton under its card. It takes gamepad / keyboard focus (left / right
      adjust), and a click flips a toggle row or cycles a choice row.
    - Rows mainly for another device prefix their description with e.g. "MOUSE ONLY: ".
  - `CloseBtn` = Back. `ResetBtn` = reset the shown tab, with the "Defaults restored" toast.
  - Phones (UiScale factor < 0.45): descriptions hide and titles centre in their cards.
  - Gamepad: the tabs + close button are chained left / right and lead down to the first row; the rows chain to RESET.
  - Only Visible / Text / Position / Size are written at runtime, because the UiScreens fades own the transparencies.
- `Menus` `isOurs`: a selection inside the current screen's `Gui` counts as the menu's own (gamepad / keyboard
  focus).
- `Menus/Kit.bindActivate(object, fn)`: the keyboard Enter / `Kit.activate` action of a non-Kit button.
- `Menus/Model/SettingsLayout`: **Camera view** is the first row of CAMERA (Choice; labels 3RD PERSON / 1ST PERSON).

### First person
- `Shared/Config/SettingsConfig`: **`CameraView`** enum, `"Third"` (default) or `"First"`.
  - The server's DataService schema derives from it, so the field is saved with the profile.
  - Old profiles get the default (reconcile).
  - `Types/Player.PlayerSettings` gains `CameraView`.
  - The `InputCamera/Settings` contract keys include it.
- `CameraController/FirstPerson` (new, pure; spec `InputCamera/FirstPerson`):
  - First person is wanted in the kid form with CameraView First.
  - Squid form, swimming, super-jump flights and the gun inspect (boom modifier "Inspect") keep the third person.
  - The rendered pose eases from the third-person rig to the eye: blend damped at 9/s, about 0.35 s, eased cubic.
  - The eye:
    - sits at feet + 3.45 studs (retuned from 5.4 after the playtest), 0.35 in front of the head centre;
    - follows the body on critically damped springs with velocity feed-forward (no lag at a steady run, steps ease);
    - snaps on teleports;
    - stays 0.6 short of a low ceiling.
- `CameraController`: the rig keeps running and `stepFollow` composes the FirstPerson pose.
  - `:GetFirstPersonBlend()` returns 0..1 in Follow mode and 0 otherwise.
  - Debug state gains `FirstPerson` and `Eye`.
- `Shared/Config/CameraConfig.FirstPerson`: EyeHeight, EyeForward, Clearance, Omega, VerticalOmega, FeedForward,
  SnapDistance, BlendRate, SnapBlend, HideAt 0.6, ThirdPersonBoomKeys { "Inspect" }.
- `CharacterVisualController` + `Puppet.FirstPersonHidden`: from blend 0.6, the local puppet's kid is hidden from its
  own camera but still posed. So the held gun's Muzzle, where shots start, and the head / chest attachments keep
  following the body.

### First-person gun (follow-up, user: "add the gun to first person view")
- `CharacterVisualController/ViewGun` (new, pure; spec `Characters/ViewGun`): the local puppet's own held gun model is
  placed in front of the first-person camera. Model convention: Grip at the palm, -Z barrel, Grip.Muzzle at the tip.
  - Bottom right at `Gun.Offset`; centred at `Gun.ZoomOffset` while aiming down sights (CameraController look scale
    "Zoom").
  - The barrel trails a fast turn by at most 6°; walking bobs it; reloading (record ReloadEndsAt) drops it and tilts
    it muzzle-up.
  - A wall in front of the eye pulls it back (raycast of `ViewGun.reach`).
- `CameraController.Rendered` (Signal(cframe, dt), fired after each written frame) and `:GetLookScale(key)`.
  - CharacterVisualController places the gun on Rendered with one BulkMoveTo, so it never lags the camera.
  - That happens before WeaponController's frame (Camera+2), so the Muzzle - where muzzle FX and shot trails start -
    is the visible barrel tip.
- `Puppet`: in first person (`_eyeHidden`) the kid stays hidden, the held gun stays visible, and placeKid leaves the
  gun to `PlaceViewGun(grip, parts, cframes)`. Also new: `GetGunLength()`.
- Skins, slot swaps and the grenade come for free (it is the puppet's own model).
- `CameraConfig.FirstPerson.Gun`: Offset (1.45, -1.5, -2.65), ZoomOffset (0, -1.25, -2.9), Sway 16/s max 6°, Bob,
  Reload 0.5 studs / 30° / 12°, WallGap 0.25, PullMax 1.4.
- Eye height retuned after the playtest: **3.45** studs (the avatar kid's head centre measured 3.33 above the feet;
  5.4 put the camera ~2 studs above the head). EyeForward 0.35.

### Template follow-up
- `StarterGui.UI.SettingsScreen.Backdrop`: a dark full-bleed dim (10, 8, 24) at 0.15 transparency, Active, ZIndex 0,
  behind Screen. The Figma background was a mock screenshot, and the lobby / bundle popup showed through the panel
  (`code/new/backdrop.lua`).
- SettingsDesigner: a hint that already says "... only" gets no "DEVICE ONLY:" prefix.

## Playtests (2026-10-10, LiamBorn's Studio profile, restored to CameraView Third afterwards)
1. The lobby K panel opened the designer screen (bound, DisplayOrder 57, CoreUISafeInsets):
   - Controls rows rendered, with sliders and the OFF / ON pills;
   - Q/E moved to the Camera tab;
   - a real mouse click on **1ST PERSON** set CameraView First (the pill lit up);
   - a real click on the red X closed it.
2. Deploy into the rotation round:
   - FirstPerson blend 1.00 and the camera at the eye;
   - the local kid hidden (Head LTM 1);
   - the Ink AK on screen, its Muzzle at the barrel tip in camera space;
   - RMB centred the gun;
   - LeftShift (squid / submerged) went to blend 0 with the squid visible, and back to 1 on release.
3. After the retune: natural eye height, a normal FPS gun size, ADS low and centred, the Backdrop dims the lobby.
   - Firing: the ink leaves the visible barrel toward the crosshair, and the reload pose shows.
   - Note: the near end of the shot trail is big in first person (it starts next to the camera). Possible polish:
     fade the first studs of the trail when the shooter is in first person.

## Checksums ((h*31+byte) mod 2^32)

| Script | Checksum |
|---|---|
| CameraController.FirstPerson (new) | 4184247652 |
| CharacterVisualController.ViewGun (new) | 520094090 |
| Tests Characters/ViewGun.spec (new) | 3205600854 |
| CameraController | 1084804934 |
| CharacterVisualController | 668291856 |
| CharacterVisualController.Puppet | 514438851 |
| Shared.Config.CameraConfig | 2016675313 |
| Shared.Config.SettingsConfig | 1424567538 |
| Shared.Types.Player | 1055200239 |
| UiScreens.ScreenPolicy | 3804557843 |
| UIController.Menus | 1527512134 |
| Menus.Kit | 3374785699 |
| Menus.Model.SettingsLayout | 2352377127 |
| Menus.Screens.Settings (facade) | 3116755172 |
| Menus.Screens.SettingsClassic (new) | 966629368 |
| Menus.Screens.SettingsDesigner (new) | 3076689070 |
| Tests InputCamera/FirstPerson.spec (new) | 457511015 |
| Tests Menus/SettingsDesigner.spec (new) | 1478834482 |
| Tests InputCamera/Settings.spec | 2462733680 |
| Tests UIKit/UiScreens.spec | 2827241745 |
| Tests UIKit/Integration/UiTemplatesLive.spec | 899879347 |
| Tests UIKit/Contracts.spec | 4023390977 |
| Types.Keys | in-place edit (one line) |

Before copies: `code/before/`. New sources: `code/new/`. Patches: `code/patch*.py`. Push: `code/new/push.lua`
(checks the download, compile and the live "before" checksum). Bridge: `code/server.py` (127.0.0.1:8846).

## Rollback
1. Template: move `StarterGui.UI.SettingsScreen` back to Drafts, or delete it. The facade then falls back to the
   classic panel by itself. The Keys / ScreenPolicy / spec counts also go back to 18.
2. Code: restore `code/before/*`, and delete `Screens/SettingsClassic`, `Screens/SettingsDesigner`,
   `CameraController/FirstPerson`, `CharacterVisualController/ViewGun` and the three new specs.

## Tests
- `InputCamera` 110 / 0
- `Menus` (incl. SettingsDesigner 7, MenusSmoke 13) 0 failures
- `UIKit` 0 of mine (UiFx drips flaked once, passed alone)
- `Characters` 165 / 0
- `Data/Settings` 7 / 0
- `Hud` (DeathFlow flaked once, passed alone)
- `Social/SettingsRules` 14 / 0

The live playtest results are below.
