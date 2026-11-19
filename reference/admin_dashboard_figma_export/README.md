# Admin Dashboard: Figma import (2026-10-14)

**Request (the user):** "Lets make this live. Make sure to use the skill to import this UI from figma to Roblox
Studio under the WIP place owned by Night X Liam. Then look at the plan and make sure to implement this, be sure to
replace the current one with this one." + "Go with recommendations".

## What was imported

- **Figma:** Splatoon UI › Gameplay HUD › **"AdminPanel v2"** (frame `852:146`, 1920×1080 at 4974, 14451). It's a
  copy of the user's **AdminPanel** (group `822:2425`, untouched) with every change from
  `reference/admin_dashboard/PLAN.md` §3 drawn in (C1–C9).
- **Studio (WIP):** `StarterGui.UI.Drafts.AdminDashboardScreen_Import`. 235 parts:
  - Frame 113, ImageButton 31, ImageLabel 11, TextLabel 80;
  - anchors not 0.5, 0.5: 0;
  - built `--board`, so everything sits on one centred 16:9 Board.
- **Runtime template:** a copy at `ServerStorage.AdminUi.AdminDashboardScreen`, with attribute `Version = "AdminDashboardV2"`
  and DisplayOrder 88. AdminDashboardService gives it to admins only (PLAN D1 A).

## Tree (Screen.Board)

| Section | What |
|---|---|
| `Rail` | `TabPlates.Plate1-5` (black 80 %); `Highlight` (white, slides to the active tab); `Tabs.Tab<Page>Btn` (Icon picture tinted, Label); `CloseBtn` (Plate, Keycap › Key "]", Label) |
| `Grid` | `RowL1-8`, `RowR1-8`: the Powers page as drawn. The binder uses only their places (slots) and builds every page from `Templates` |
| `Toast` | Pill: Icon (green disc + Tick picture), Message |
| `Templates` | `ToggleRow` (with Tint + Edge = the ON look), `SliderRow`, `DropdownRow`, `ButtonsRow`, `StepperRow`, `ConfirmRow`, `TextRow`, `EmptyRow`. Every row is Plate + Title + Sub + its control (Switch › Off/On, Slider › Track/Fill/Knob/Value, Dropdown › Label/Arrow, Buttons › Btn1-3, Stepper › Minus/Value/Plus, Confirm › Label, Input › Placeholder + Send) |
| `DropList` | White list: Header, Item (Thumb, ItemName, Current dot), ItemHover (lime) |
| `AdminBadge` | Lobby badge: Art (gold shield picture), KeyHint "]", Count (red disc + Number) |
| `OnChip` | Lime "N ON" chip for the match HUD row |

Colours are native (UIGradient / UIStroke / UICorner), so every plate, switch and button can be recoloured in
Studio. Pictures: 5 tab icons, the dropdown arrow (×4, 1 upload), the toast tick, and the badge shield.

| Picture | Asset |
|---|---|
| R1 Powers icon | rbxassetid://120039115073296 |
| R2 Players icon | rbxassetid://130747507436201 |
| R3 Match icon | rbxassetid://92435109320082 |
| R4 Data icon | rbxassetid://103176613725030 |
| R5 Moderation icon | rbxassetid://90166941613453 |
| R6 Arrow (R7, R8, R10 share it) | rbxassetid://129008105345820 |
| R9 Tick | rbxassetid://110116275757390 |
| R11 Admin badge | rbxassetid://125806927189789 |

## Pipeline (figma-roblox-ui-import skill)

1. Planner tree: 235 elements, 11 pictures. `params.json` skips the Background screenshot and the "ROW
   TEMPLATES" note, and adds 25 buttons.
2. Sheet + stored plan: `plan_raw.lua`, len 20111, hash 1069328094, **MATCH**. `rects.txt`.
3. `fix_plan.py`: 58 labels widened to the room their row really has (titles and subs up to the control; slider
   value 60 px; dropdown label 104 px; toast, list header and item names).
4. `prepare.py`: 11 → 8 uploads. `add_uploads.py`: missing [].
5. `gen_build.py AdminDashboardScreen_Import "852:146 AdminPanel v2" --board`: build.lua 40124 bytes, checksum
   2763228830.

## Checks

- **post_build:** 80 UITextSizeConstraints removed.
- **probe:** at 11 sizes (iPhone SE to 4K), nothing off screen, no new overlaps, max section error vs Figma
  0.00 px; 80 labels, none squeezed.
- **inner:** 235 boxes, worst 0.00 px, nothing missing, every ImageLabel has an image.
- **Visual:** `compare.jpg` (Figma over Studio) matches.
- The TEMP Figma page is deleted, and the frame's bounds are unchanged.

## Not in this import

The live wiring is the go-live record in `reference/admin_dashboard/build/CHANGES.md`. It covers the binder, the
server giver, the HUD entry points and the commands.
