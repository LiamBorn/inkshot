# GameLoadout Figma import (2026-11-08)

Figma file `6bTQxv11dp3IMSu63qjgwm` (Splatoon UI), page InkShot, group `1848:98` "GameLoadout " (trailing space in the
name, 1920 x 1080). Built into `StarterGui.UI.Drafts.EquipScreen_GameLoadoutImport` in WIP, then turned into the live
screen: see `reference/game_loadout/build/CHANGES.md`.

## The tree (import)

- `Title { MapName, Subtitle }`
- `Slots { Glow, SlotLabel { SlotType, Status }, Slot1 { Border, Panel, Icon, Key }, Slot2-4 { Base, Icon, Key } }`
- `Random { Panel, SplatLeft, SplatRight, Label }`
- `List { Card1 (normal), Card2 (hover / selected) }`, each `{ RaritiesBackground { 5 tiers }, RaritiesMain { 5 tiers }, Shade, Texture, Render, Name }`

Skipped: the mock world background `1848:99`, the empty Card Texture `1850:55`.

## Plan changes (`fix_plan.py`)

MapName and Subtitle centred with room for long names; card names centred; SlotType widened; the Glow made a white
picture plus `ImageColor3` so the game can recolour it (design colour #BEA0FA).

## Pipeline

`planner_run.js` (planner, byte-identical to the 10-27 build) -> `plan_raw.lua` (65 elements, MATCH len 5396 hash 179283816)
-> `sheet.png` + `raw/` -> `fix_plan.py` -> `prepare.py` (36 pictures, 31 uploads) -> whiten R1 -> `upload_image` ->
`gen_build.py` (`build.lua` 26352 bytes, 859014953) -> stripped `build_min.lua` (23401, 3873119572) pasted inline. HTTP into
Studio is blocked, so nothing was pulled through a local server. Picture ids: `uploads.json`.

## Checks

Frame 16, ImageButton 6, ImageLabel 36, TextLabel 15; anchors not 0.5, 0.5: 0; no section off screen and no new overlap at
11 sizes; max section error 0.00 px; inner check 73 boxes, worst 0.00 px; no squeezed text; every picture has its image.
