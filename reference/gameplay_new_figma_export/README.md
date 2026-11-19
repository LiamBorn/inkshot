# GameplayNew: Figma → Roblox import (2026-10-14)

> "Lets make this live, Make sure to use the skill to import this UI from figma to Roblox Studio under the WIP place
> owned by Night X Liam. Then look at the plan and make sure to implement this, be sure to replace the current one with
> this one."

- **Figma:** Splatoon UI (`6bTQxv11dp3IMSu63qjgwm`) › page Gameplay HUD › group **GameplayNew** (`753:492`), 1920 × 1080,
  7 children. Bounds re-read after clean-up: unchanged.
- **Plan:** `reference/gameplay_new/PLAN.md` (C1–C12 parts, D1–D17 decisions, all ★ recommendations).
- **Studio (WIP, placeId 116196356143708):** the raw import is `StarterGui.UI.Drafts.GameplayNewScreen_Import`
  (Enabled = false). It was then merged into the live HUD (see `reference/gameplay_new_live/CHANGES.md`).

## The built tree (`GameplayNewScreen_Import`)

`Scaler` (LocalScript) + `Screen` with six HUD-style sections, each with its own aspect lock at its design spot (no Board):

| Section | Parts | What it is |
|---|---|---|
| `Top` | `Score` (Ally / Enemy pills), `Clock`, `Ally` (Ally1-5), `Enemy` (Enemy1-5), `GameInfo` (`Mode`, `Size`) | score pill + timer, the two 5-card rosters (avatar, HP bar, kills), "TDM 5v5" |
| `Player` | `Health` (fill, trail, flash), `Pfp` | your plate: avatar, health bar |
| `GunSlots` | `Slot1`-`Slot4` | primary, secondary, grenade, Special (slot 4 shows its charge) |
| `WeaponName` | text | the held gun's name |
| `KeyBar` | `Plate`, `BoardBtn`, `ReloadBtn`, `MeleeBtn` | TAB board, R reload, F quick melee |
| `Controls` | `EmoteBtn`, `SettingsBtn`, `SlideBtn`, `InspectBtn` | B emote, K settings, C slide, V inspect |

Counts: Frame 98, ImageButton 11, ImageLabel 106, TextLabel 84, UIStroke 80, UIGradient 21, UICorner 25,
UIShadow 10, UIAspectRatioConstraint 6, UITextSizeConstraint 84. **Anchors not 0.5, 0.5: 0.**

## Pictures

- `final/R*.png` → 18 uploads (`uploads.json`); `assets.json` maps all 106 plan pictures (shared art merged) to asset ids.
- `tint_final/T1-T4` (`tint_uploads.json`): the ink splat and droplet behind each roster card, split into a **white
  layer** (tinted with the team ink at runtime) and a **shine layer** (never tinted):
  - T1 `rbxassetid://138756381234402` splat white
  - T2 `rbxassetid://133226544126915` splat shine
  - T3 `rbxassetid://102169631671348` droplet white
  - T4 `rbxassetid://100067657863965` droplet shine
- Slot fill silhouette (reload rise / Special charge): `rbxassetid://130287955220731`.

## Pipeline (skill `figma-roblox-ui-import`)

1. `make_params.py` → `params.json` → `planner_run.js` (tree, then sheet with `--store`).
2. Sheet `860:147` on TEMP page `860:146`. The plan was stored in `860:425` (19548 chars, hash 1640843080, MATCH).
3. `plan_raw.lua` → `fix_plan.py` → `plan_fixed.lua` / `plan.lua`; `sheet.png` + `raw/` sources.
4. `prepare` → `final/`. Tint layers made by difference matting on a black/white TEMP render (`tint/` → `tint_final/`).
5. Upload in batches of 4-5: batches of 10 timed out.
6. `build.lua` (42884 bytes, checksum 3684690979) built the Drafts screen.
7. **Clean-up (2026-10-14 19:35):** the TEMP page is deleted.

## What is NOT in this folder

- **The live wiring:** binder, swap, specs, playtest. That's in `reference/gameplay_new_live/`.
- **Stretch art not imported:** the 11-size probe of the raw import was not re-run after merging. The live template
  is checked by `Tests.Hud.GameplayNew.spec` (parts, 1080p layout) and the Touch / MapHint geometry specs.
