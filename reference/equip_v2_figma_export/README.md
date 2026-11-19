# Equip frame v2: Figma → Roblox import (2026-10-14)

**The request:** "Lets make this live, Make sure to use the skill to import this UI from figma to Roblox Studio under the
WIP place owned by Night X Liam. Then look at the plan and make sure to implement this, be sure to replace the current
one with this one." Plus, later: "Make sure to include this background in the saved loadouts", which reverts plan C11
(the dark cards stay).

**Where it is now:**
- `StarterGui.UI.EquipScreen` is LIVE since 2026-10-14. It's a copy of this import with phone attributes, gui attribute
  `Version = "EquipV2"` (`../equip_frame_v2/build/helperB/template_v2.lua`).
- The raw import is kept as `StarterGui.UI.Drafts.EquipScreen_Import` (Enabled false).
- The go-live record is `../equip_frame_v2/build/CHANGES.md`.

## The Figma node

Figma file `6bTQxv11dp3IMSu63qjgwm`, page Gameplay HUD, section 834:146 (the v2 frames drawn from `../equip_frame_v2/PLAN.md`).

| Node | What |
|---|---|
| 835:146 | Respawn layout (Save Loadout alone, centred) |
| 836:149 | Join layout (Save + Spawn side by side, Back) |
| 837:146 | States sheet (EDITED, SAVED!, locked tile, ONLY ONE OWNED, Random) |
| **840:146** | **"EquipScreen v2 · Import"**: a copy of 836:149 with every state part in it (hidden layers = states). This is what was imported. |
| 834:147 | Art (skipped) |

The planner left 218 elements and 74 pictures.
- Temp page: 846:146.
- Sheet: 846:147.
- Stored plan: 846:366, length 17293, hash 3428699096.
- The first run (843:146) was deleted, because hidden copies inside nested groups landed off position. They were
  moved with absolute-transform deltas and the planner was run again.

## Built tree (Board children, 1920×1080 Board, `--board`)

- `Header` {Base, Label "Map: Tidewater"}
- `Slot1-4` ImageButton {Base, Render, ItemName, Badge{Bg, Number}}: this life's loadout
- `Outline` (the slot ring, white art tinted at runtime), `Tab` {Bg, Label}: the category tab under the ring
- `SaveBtn` ImageButton {Face{OuterLine, Glow, Main, InnerLine, Shine}, Label, Target{Bg, Number}}: kept layered (`keep`)
- `SpawnBtn` ImageButton {Face, Label, Keycap{Bg, Label "F"}}: kept layered; `BackBtn` {Bg, KeyBg, Key, Label}
- `SkipTag` (hidden) {Bg, Label "ONLY ONE OWNED"}
- `Choices` {Tile1-5 ImageButton {Face, Shade, Dim(h), Render, ItemName, Lock(h), Price(h){Coin, Amount}, Ring(h), Check(h)}}
  - The binder hides Tile1-5. It shows copies of Tile2 named `Tile_<itemId>`, and Tile1's Render box is the dice's.
- `QuickLoadouts` {Loadout1-4 ImageButton {Base, Item1-4{Render, ItemName}, Badge{Bg, Number}, Edited(h){Bg, Label},
  Saved(h)}, CardRing}
- `Looks` (hidden) {TierCommon, TierUncommon, TierRare, TierEpic, TierLegendary}: the tile faces, kept as one group

The buttons are ImageButtons (params `buttons`: the slots, tiles, cards, Save, Spawn and Back).
- Scoped names: "Blur" → Glow, "Face/Mask group" → Shine. 840:358 was renamed Looks.
- 33 labels were widened to the room they really have (`fix_plan.py`).
- Every anchor is 0.5, 0.5 (0 exceptions).
- The ScreenGui uses IgnoreGuiInset, ResetOnSpawn false, Sibling, DeviceSafeInsets.

## Pictures

`final/` + `uploads.json` / `assets.json`: 42 uploads.

The saved-loadout card background: Loadout1-4.Base = rbxassetid://125986598021508 (`final/R17_filled.png`). It's the
R17 edge plus the Figma's black 0.8 rounded fill, composited locally (`NOTES_card_background.txt`).

Item renders and faces the binder uses (`EquipViewV2.Images` / `Looks`):

| Item | Asset id |
|---|---|
| InkAK | 111065336247886 |
| InkBurstRifle | 124722380147483 |
| InkShotgun | 130211859010797 |
| InkSniper | 93123389535738 |
| InkPistol | 107787265805588 |
| InkGrenade | 111038891178405 |
| InkRPG | 78019984292297 |
| TidalSlam | 124187274230405 |
| InkTempest | 117359846651815 |
| Random (dice) | 134007797322667 |
| Padlock | 125345203976546 |
| Coin | 98454709120077 |
| Tier faces | Common 87706819010450, Uncommon 79256649585173, Rare 97726513480790, Epic 121006818489807, Legendary 108038275279588 |

## Pipeline (skill `~/.claude/skills/figma-roblox-ui-import`)

1. `make_params.py` → `params.json`:
   - root 840:146; skip 840:147;
   - keep [840:180 SaveBtn Face, 840:425 SpawnBtn Face, 840:358 Looks].
2. Tree check, then the sheet + stored plan, with `plan_hash.py` MATCH.
3. `download_assets` → `sheet.png`, `raw/`.
4. `fix_plan.py` → `plan_fixed.lua`.
5. `prepare.py` (OVERLAY bake, merges) → `final/`.
6. Upload (port 8871).
7. `gen_build.py EquipScreen_Import --board` → `build.lua` (39512 bytes, checksum 3636076012).
8. Checks (`make_checks.py`), on `post_build.lua`, `probe.lua` and `inner.lua`:
   - 11 sizes, 0 off screen, 0 new overlaps;
   - max section error 0.00 px vs Figma; inner worst 0.00 px;
   - nothing missing, every ImageLabel has an image.
   - `studio_preview.jpg`, `compare.jpg`.

## Not done here

- Wiring is in the go-live build (`../equip_frame_v2/build/`), not in this folder.
- Figma clean-up: the TEMP sheet page is gone (checked 2026-10-14), and the import frame 840:146 is unchanged
  (1920×1080 at 5066, 18700).
