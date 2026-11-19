# wf-layout: CHANGES (FinalWeapons build, 2026-11-04)

Owner: wf-layout ("FinalWeapons: device layouts (PC, console, mobile)"). Contract: `../CONTRACT.md`; API: `API.md`.

## 1. New ModuleScript `StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.WeaponsFinalLayout`

- Created 2026-11-04 with `multi_edit` (local HTTP is blocked, CONTRACT rule 11): a create with part 1 + an end marker, then one
  edit replacing the marker with part 2.
- **45,263 bytes, checksum 1730144646** (`(h*31+byte) % 2^32` over the bytes), computed in Studio from `.Source` and equal to
  the local copy `WeaponsFinalLayout.lua` (this folder). No "before" copy: the script did not exist.
- Compiles and runs through FreshRequire (`require ok`). It requires nothing at load; `apply` looks up `Client.UI.UiScale`
  lazily (FitLine re-fits) and GuiService / the camera only in a running game.
- Pure checks run in Studio right after the push: `mode()` for touch / gamepad / TenFoot / mouse at 5 sizes; `problems(plan)`
  = none for every mode × the importer's 11 sizes + the plan's 2520 × 1080; the corner splats for 4 cards land on your Figma
  spots (668, 298) / (250, 703) / (88, 687); a 140 × 58 top bar moves the phone tabs down 17.4 px and the tablet title 14.4 px
  with no new problems.

Rollback: delete the ModuleScript (nothing else requires it until wf-screen's binder does).
