# Weapon inspect build: contract (2026-11-10)

The user approved the plan with "Build with recommended picks": every ★ of `../PLAN.md` §8 (D1 to D20).
Place: WIP (116196356143708), Studio id `a4560120-5feb-48bc-af8e-5aedef9b882b`. Not published. One Studio is shared by
the lead and two helpers, and the user also playtests in it.

## Who owns what (edit ONLY your own scripts; ask the lead for anything else)

| Piece | Owner | Scripts and instances |
|---|---|---|
| Motion, arm solver, rules, server, third person | **lead** | `Shared.Config.InspectConfig`, `Shared.Config.CameraConfig`, `Shared.Characters.InspectMotion / PuppetAnimator / KidPoser`, `CharacterVisualController` (+ `FpsViewModel`, `Puppet`, `ViewGun`), `WeaponController` (+ `InspectGate`), `WeaponService` (+ `InspectRules`), `Shared.Types.Keys / Combat`, `Shared.Weapons.WeaponClient`, their specs under `Tests.Characters`, `Tests.Weapons`, `Tests.InputCamera.FpsViewModel/ViewGun/FirstPerson` |
| The Inspect pill, the Lobby key | **hud** | `UIController.MatchHud`, `MatchHud.Screens.GameplayHUDNew` (+ `Trythis`), `MatchHud.HudKeycaps`, `MatchHud.KeyHints`, `StarterGui.UI.GameplayHUDScreen` (the `KeyBar` only), specs under `Tests.Hud`, `Tests.MatchEnd`, `Tests.InputCamera.KeyBinds*` |
| The Settings LOBBY button | **settings** | `UIController.Menus` and its children (`Screens.SettingsFinal`, `Model.FinalLayout`, ...), `StarterGui.UI.SettingsScreen`, specs under `Tests.Menus` |

## Interfaces the lead provides (already in the game unless marked NEW)

- `WeaponController.InspectChanged: Signal<boolean>`: true on every start and restart, false once at the end.
- `WeaponController:IsInspecting(): boolean`.
- NEW `WeaponController.InspectRefused: Signal<string>`: fires with the blocker's name ("Reload", "Zoom", "Fire",
  "Movement", ...) when an Inspect press is refused. It does not fire for a press that is only too soon ("Spacing").
  Until the lead pushes it, read it defensively: `(WeaponController :: any).InspectRefused`, nil-checked.
- `InputController.InspectPressed` (exists) and `MatchHud`'s action `Inspect` (exists in `gameplayNewActions`).
- `KeyHints.text("Inspect", device)` (exists: V on keyboard and the D-pad down glyph on a pad, both from `Glyphs`).

## Switches (every piece sits behind one; the default is the new behaviour)

| Switch | Where | Values |
|---|---|---|
| `InspectConfig.Style` | lead | "Showcase" (new) / "Classic" (today's 3.0 s inspect) |
| `ViewModel.ArmSolver`, `ViewModel.ArmLook` | lead (`CameraConfig.FirstPerson.ViewModel`, or attributes on `FpsViewModel`) | true / false · "Glove" / "Grey" |
| `LastPill` | hud: attribute on `GameplayHUDScreen.Screen.KeyBar` | "Inspect" (new) / "Lobby" (today's pill and today's L key) |
| `LobbyButton` | settings: attribute on the `SettingsScreen` gui | true (new) / false (hidden) |

## Rules for the shared Studio (they have cost us builds before)

1. Edit existing scripts only with `multi_edit` exact strings. Whole-file writes only for scripts you created.
   Before the first edit of a script: read its `#Source` and checksum
   (`h = (h * 31 + byte) % 4294967296` over the bytes) and save an exact copy under `before/` in your folder.
   After your last edit: save the new copy under `after/` and record both checksums in your `CHANGES.md`.
2. Never start or stop a playtest. If Studio is in Play mode, wait and retry later (the user may be testing).
3. Run filtered specs only (never the whole suite):
   `local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)(); return F.new():Require(game.ServerStorage.DevTools.TestRunner).RunDetailed({ Filter = "X" })`
   and print only `result.Report`'s first line and `result.Failures`.
   Take the lock around spec runs and anything that blocks Studio for more than a few seconds:
   `mkdir reference/weapon_inspect/build/.studio_lock` (it fails if someone holds it: wait 10 s and retry), then `rmdir` it.
4. No HTTP from Studio to this Mac (blocked). `script_read` / `inspect_instance` / `multi_edit` cannot address a name
   with a dot (`X.spec`): read and edit those from `execute_luau` (a plain single-match replace on `.Source`, asserted
   unique), or create `XSpec` with `multi_edit` and rename it.
5. Timing specs fail when Studio is not drawing (window in the background or the Mac locked): say so rather than "fix" them.
6. Do not write memory files. Do not publish the place. Do not touch scripts another piece owns.
7. Keep your records in `reference/weapon_inspect/build/<piece>/`: `CHANGES.md` (what changed, checksums before and
   after, specs run with their results, what you could not check), `before/`, `after/`, and a `rollback.lua` that
   restores your piece (for a template change: park a copy first and say where).

## What "done" means for a helper

Your switch works both ways, your filtered specs pass (and you list the ones you changed and why), nothing outside
your ownership changed, and your final report lists exact checksums, the spec results, and every live check you could
not do from Edit mode.
