# Group 353 is the live match HUD (WIP place, 2026-10-04)

> **Superseded 2026-10-05:** another session made Figma Group 356 the live `GameplayHUDScreen`
> (see `reference/group356_live/CHANGES.md`). This screen is kept as
> `StarterGui.UI.Drafts.GameplayHUDScreen_Group353`. The notes below describe 2026-10-04.

User request: "Replace the current Gameplay HUD with the new gameplay UI" (the Group 353 import).

## What changed in Studio

| Where | Change |
|---|---|
| `StarterGui.UI.GameplayHUDScreen` | Now the Group 353 HUD (FigmaNode `… › Group 353 (358:146)`), transformed to the part names `GameplayScreen` reads. New attribute **`TeamColors`** (true). |
| `StarterGui.UI.Drafts.GameplayHUDScreen_Group307` | The previous live HUD (Group 307), kept as a backup. Unused by the game and tests. |
| `StarterGui.UI.Drafts.TeamDeathmatchHUDScreen` | Removed (it became the live screen). |
| `…UIController.MatchHud.Screens.GameplayScreen` | 20 small edits, see below. |
| `ServerStorage.Tests.Hud["HudScreens.spec"]` line 170 | `"FIRST TO 500!"` → `"First to 500!"` (the designer's goal label keeps its case). |

The name `GameplayHUDScreen` and the `Keys.UiScreens` / `ScreenPolicy` entries are unchanged, so
MatchHud, MobileController, InkWarning, DamageArcs and every spec keep working with the new screen.

## Template transform (`code/make_live_hud.lua`, three steps as run)

- Text: every `X` + `XShadow` label pair → a frame `X { Shadow, Text }` (33 pairs), the shape
  `Ui.setText` / `Ui.pop` / `copyText` expect. Feed names → `Killer` / `Victim` text frames.
- `Crosshair.Points.Points` → `Points.Label`. The ammo text, the HP number and LOW INK copy it.
- Score plates `Art` → `Blob`. Roster `Badge` → `Blob`, plus `Well` (round, transparent), `Weapon`
  (avatar photo, 0.74 of the badge = its inner disc) and `Dead` (the old HUD's cross).
- Slots: `Tile` → `Blob`, `Icon` → `Weapon` (placeholder art), plus `Well` = the icon box / 1.45
  (the model is drawn at 1.45× the well, so it lands on the design's icon box).
- Feed rows: a `Weapon` slot between the names; `Kill1`/`Kill2` anchored top-left (the code moves
  rows to `UDim2.new(0, 0, slot × step, 0)`; centre-anchored rows sat half a row up and half a row left).
- Ink tank: the rotated Figma bar rebuilt upright, `Bar.Fill` anchored bottom (height = ink).
  Health fill anchored left (width = HP).
- Runtime text room: mode name left-aligned (hugs the star), timer box widened and centred
  (`10:00`), score boxes widened (`345`), rank boxes widened and left-aligned (`#1`–`#16`).

## GameplayScreen edits (`code/edits.py`; `code/GameplayScreen.original.lua` → `code/GameplayScreen.lua`)

Studio checksum before: 1180655530 (51 984 bytes). After: **1846690190 (53 846 bytes)**, the
`(h*31+byte) mod 2^32` sum of the source.

1. Header comment describes the Group 353 screen.
2. `_inkFill`: `Crosshair.InkTank.Fill` **or `InkTank.Bar.Fill`**.
3. Goal: the designer's `Top.GoalLabel.Goal`, text as written ("First to 100!"). Without one, a
   copy of the mode text under the mode name as before (upper case, yellow).
4. HP number: copies `Loadout.Item1Btn.Slot` **or `Crosshair.Points.Label`** (Group 353 has no slot
   numbers), in white.
5. `TeamColors` attribute (default true): false stops painting the score plates and kill-bar
   badges in the team inks (the grey art stays as designed).
6. Feed row ink (pictogram holes) is read from the row's `Band` when it has one.
7. Kill-bar initials are always centred (the rank labels are now left-aligned).
8. The stage map also hides `InkTank` (it used to live inside the crosshair).
9. Placeholder art (slot `Weapon` images, feed `Weapon` images) is hidden when the screen is built.
   **Bug found in the playtest:** UiScreens `Transitions` record every transparency when a fade
   starts and write them back when it ends. The first `Step` runs during the first fade-in, so its
   `ImageTransparency = 1` was undone and the blaster placeholder showed under the 3D model.

Re-apply after an InkSync/Rojo overwrite: save the synced source to a file, then
`python3 code/apply_edits.py synced.lua patched.lua` (it refuses if any edit's text is missing) and
push `patched.lua`. If the synced file equals `GameplayScreen.original.lua`, push
`code/GameplayScreen.lua` directly.

## Verified

- Tests: Hud 140, CrossPlatform 78, SuperJump/Map 26, UIKit 83 passed. **Full suite: 3134 passed,
  0 failed, 85 skipped.**
- Playtest (UIController DevBridge `Scene` "Round" + LobbyController DevBridge `Action` "Deploy"),
  1920×1078: every part driven. Mode, goal "First to 100!", lime / magenta painted plates 345 / 290,
  timer, 10 painted badges with avatars, initials and splat crosses, viewer #3 in yellow,
  feed with models / pictograms, ink tank in the player's ink (62%), ammo "23 | 62", HP 128 at 64%,
  real weapon models (InkAK, InkPistol, InkGrenade) on the slots with the active one painted and
  raised, key hints. Touch: the loadout moves to the bottom centre and the key hints hide.

## Known gaps (told to the user)

- **No special button**: Group 353 has no `Loadout.SpecialBtn`, so the special's charge / ready
  state is not shown during play (the code skips it; no input is lost, it was display only).
- **Feed vs. "+points" popup**: with 4–5 feed rows, the CombatTextScreen's PointsPopup
  (y 26–33 % on the right) covers the lowest rows for a moment. The Group 307 feed started at
  y 2 % and overlapped only its 5th row.
- No outline on the viewer's own feed rows (the design has no outline part).

## Roll back

Swap the two screens: move `StarterGui.UI.GameplayHUDScreen` into `Drafts`, move
`Drafts.GameplayHUDScreen_Group307` up and rename it `GameplayHUDScreen`. The code edits work with
both screens (every new path has the old one first or as a fallback). Restore line 170 of
HudScreens.spec to `"FIRST TO 500!"`.
