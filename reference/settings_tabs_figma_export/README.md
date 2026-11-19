# NewInkShot Settings (5 tabs): Figma → Studio import (2026-11-18 / 19)

**Request (the user, 2026-11-18):** "Build it" — the build of `reference/settings_newinkshot/PLAN.md` (§7 step 2: import the five
boards with `figma-roblox-ui-import --board`). Lead session "Plan + videos for the new Settings (NewInkShot)".

**Nodes (read only):** Splatoon UI `6bTQxv11dp3IMSu63qjgwm` › NewInkShot `2214:918` › GENERAL `2400:367`, VISUALS `2400:728`,
KEYBINDS `2400:1131`, CROSSHAIR `2400:1386`, AUDIO `2400:1602` (each 1920 × 1080 since the 11-18 Board Clip; bounds re-read after
the import: unchanged).

**How:** one row of each kind lives on different boards, so `kit_build.js` rebuilt a TEMP 1920 × 1080 frame **SettingsKit**
(`2427:3`, TEMP page `2427:2`, deleted 2026-11-19) from clones: GENERAL's window (five uniform tabs, the X, the list panel,
divider, info panel, the hidden LOBBY / RESET TAB foot shown), one prototype row per kind stacked in the list (FIELD OF VIEW slider,
SCROLL WHEEL EQUIP toggle with both knobs, AIM MODE dropdown, KEYBINDS' SLIDE key row, CROSSHAIR's COLOR swatch row), the two hover
outlines (73 from TOGGLE MATCH INFO, a 108.5 one drawn with the same corner offsets) and CROSSHAIR's preview box. Drop shadows on
the plates / boxes became their own black 45 % "Shadow" layers (layer blur 1) so the plates export white and tint (`tint: true`).
The slider fill is the full-length track shape in white (Fill > Art; the binder clips it and paints a UIGradient). The user's boards
were never edited; `.figma_lock` was held for the TEMP pages and released.

**Built:**
- `StarterGui.UI.Drafts.SettingsScreen_TabsImport` — the raw import (Board mode): Frame 36, ImageButton 14, ImageLabel 44,
  TextLabel 37; anchors off 0.5, 0.5: 0; no missing assets.
- `StarterGui.UI.Drafts.SettingsScreen_Tabs` → **live as `StarterGui.UI.SettingsScreen` since 2026-11-19** — the runtime template
  made by `../settings_newinkshot/build/lead/template_tabs.lua`: Window in Offset design px under a UIScale "Fit", the row
  prototypes in `Screen.Prototypes`, the list viewport a ScrollingFrame, Key1 / Key2 ImageButtons, PartyScreen's square overlay +
  status line (Luckiest Guy) in `Screen.Board`. Tree: `../settings_newinkshot/build/lead/TEMPLATE_READY`.

## Pipeline

`kit_build.js` (TEMP kit) → `make_params.py` → `params.json` → planner (`planner_run.js`, sheet `2428:3` on TEMP page `2428:2`,
101 elements, plan hash MATCH len 8684 / 2503326072) → `plan_raw.lua` → `fix_plan.py` (plates imgT 0.58, labels centred, titles /
captions widened to their room, the value centred, key slots at the frames' columns 315.2 / 386.0) → `plan_fixed.lua` →
`prepare.py` (44 pictures → 31 uploads; merges: the four 203.5 tab shadows, the 73 faces / rims, the 72 faces / rims, the foot
plates, the fill art = the track) → `post_prepare.py` (tab plates made opaque white) → uploads (5 per call) → `uploads.json` →
`gen_build.py SettingsScreen_TabsImport … --board` → `build.lua` 30106 / 1775576343 → `build_min.lua` 27930 / 636643471
(comments stripped, tabs → 2 spaces), staged in one StringValue chunk (Studio HTTP is blocked), checked and loadstring'ed.

## Pictures (uploads; duplicates merged)

| Key | Part | px (2×) | Asset id |
|---|---|---|---|
| R1 | Tab1/Shadow | 416x106 | 119381116182920 |
| R2 | Tab1/Plate | 412x102 | 138826841861755 |
| R9 | Tab5/Shadow | 428x106 | 119004461993707 |
| R10 | Tab5/Plate | 424x102 | 137478820966860 |
| R11 | Close/Rim | 168x152 | 117218415954144 |
| R12 | Close/Face | 142x128 | 73839928614048 |
| R13 | SliderRow/Face | 1024x220 | 77426768297375 |
| R14 | SliderRow/Rim | 1022x212 | 101472526880331 |
| R15 | Minus/Shape | 74x64 | 126002796114600 |
| R16 | SliderRow/Track | 758x64 | 93763161599379 |
| R18 | Plus/Shape | 72x64 | 87684069663628 |
| R19 | Plus/Glyph | 34x34 | 126454093075993 |
| R20 | ValueBox/Shadow | 228x94 | 97316145864385 |
| R21 | ValueBox/Box | 224x90 | 113758627828484 |
| R22 | ToggleRow/Face | 1024x149 | 125026850998944 |
| R23 | ToggleRow/Rim | 1022x142 | 110519292760402 |
| R24 | Toggle/Pill | 224x100 | 139862419921024 |
| R25 | Toggle/KnobOn | 100x78 | 97740489896058 |
| R26 | Toggle/KnobOff | 100x72 | 102579656970101 |
| R29 | Dropdown/Shadow | 302x96 | 73013583352059 |
| R30 | Dropdown/Box | 298x92 | 128889422400870 |
| R31 | Dropdown/Arrow | 44x36 | 89764385769469 |
| R32 | KeyRow/Face | 1024x147 | 77493747457960 |
| R33 | KeyRow/Rim | 1022x140 | 111985374421513 |
| R34 | Trash/Art | 56x60 | 94597783919734 |
| R37 | Swatch/Shadow | 152x90 | 138873042724755 |
| R38 | Swatch/Box | 148x86 | 95290928628193 |
| R39 | Rows/Outline73 | 1024x173 | 97290787663222 |
| R40 | Rows/Outline108 | 1024x243 | 117100583819181 |
| R41 | Lobby/Face | 360x104 | 85503346310230 |
| R42 | Lobby/Rim | 352x96 | 124017772357124 |

## Checks

- Built clean (0 anchors off, no missing assets). The template step's conversion keeps every box within 0.5 px (whole-px offsets,
  rounded; the children use the exact parent box).
- Visual: Edit preview of the bound screen (Menus.Screens.SettingsTabs on a clone) on 2026-11-19: GENERAL (82 / 1.00 / 0.11, toggles,
  info), KEYBINDS (RMB / SPACE / LMB / V / R / C + LCTRL / 1 / 2, trash), CROSSHAIR (swatch, OVERRIDE SPECIAL, the kept rows, the
  preview box + COLOR moved down) — `../settings_newinkshot/build/lead/captures/`. The binder's probe matched the GENERAL board within
  1 px (row 48 / 145.5 vs Figma 47.6 / 145.4, fill 184 vs 183, knobs within 0.8 px).
- The 11-size probe / inner checks of make_checks.py were not run: the runtime template is a UIScale layout (one uniform scale), not
  the Scale-per-section layout those checks measure.

## Not done here

The go-live (facade branch, backdrop, swap, specs, playtest) is recorded in `../settings_newinkshot/build/lead/CHANGES.md`.
