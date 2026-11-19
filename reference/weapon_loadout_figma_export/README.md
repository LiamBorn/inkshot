# WEAPONS (Weapon Loadout) — Figma → Studio import, 2026-11-17

The user: *"Import this plan into Studio make sure to directly import the Figma Frame from "InkShotNew" page into WIP"*.

- **Node:** Splatoon UI `6bTQxv11dp3IMSu63qjgwm` › page NewInkShot `2214:918` › GROUP "Teleporting" `2214:919`
  (the WEAPONS screen, 1920 × 1080; every ★ of `reference/weapon_loadout_plan/PLAN.md`, ink removed). Left out on
  purpose: "World (preview only · D19)" `2241:25` and the user's Background `2214:920` (the game's blurred lobby is the
  background) and the Coins group the user deleted (`2241:34`).
- **Built:** `StarterGui.UI.Drafts.WeaponsScreen_Loadout` (`--board`; Frame 70, ImageButton 18, ImageLabel 38,
  TextLabel 51; every GuiObject anchored 0.5 / 0.5). The runtime template made from it
  (`build/template_live.lua` in the plan folder) is LIVE as `StarterGui.UI.WeaponsScreen` — see
  `reference/weapon_loadout_plan/build/CHANGES.md`.

## The tree (Screen.Board, 1920 × 1080, one 16:9 board)

| Section | Parts |
|---|---|
| Heading | Title (WEAPONS: Shadow + Text, Luckiest Guy), Underline |
| CloseBtn | Rim, Plate (the red X), Glyph |
| Status | Region, Pin, Ping, FPS, Version (the server line) |
| Tabs | Tab1–4 (ImageButtons): Tab plate (UICorner), Number (Shadow + Text) |
| Slots | Slot1–3 (ImageButtons): Tile / Strip / the selected slanted gold card, Picture |
| List | Panel, Texture (corner halftone), Divider (dashes), Header (PRIMARY), Rows (Row1 selected look, Row2 rest look) |
| Info | Back (Panel, Texture), TitleCard (Card, WeaponName, Description, FavoriteBtn), Mastery (Track, Arc, Tier, KillsNow, KillsGoal, Divider), Stats (Stat1–5: Label, Value), ActionBtn (Border, Face, Label "EQUIPPED") |
| Bar | Plate, SkinsBtn, CharmsBtn, WrapsBtn (Icon, Hole, Label) |
| PreviewBtn | Pill (UICorner, UIShadow), Play, Label |

Buttons are ImageButtons; texts are TextLabels (outlines = UIStroke with `BaseThickness`); the rows' card fill is a white
picture under a UIGradient (recolour per rarity), the action button's Face a white-grey picture tinted by ImageColor3.

## Pictures (rbxassetid)

R1 135358394462748 · R2 72628703704830 · R3 83011487809027 · R4 106732413597639 · R5 102874898689666 ·
R6 116934434199958 · R7 134583686352327 · R8 117039304765483 · R9 136301220442268 · R10 95827475029342 ·
R11 109874053297976 · R12 105256237335457 · R13 87282341707669 · R14 73011759483728 · R15 132346767248592 ·
R16 91673437793727 · R17 111430836955762 (white row fill) · R18 91434274474267 · R19 140679438253456 ·
R26 119198054285597 · R27 105080805662133 · R28 134574457068660 · R29 82867674174534 · R30 140049518028998 ·
R31 132621275703305 · R32 94235382661259 · R33 74803685239209 · R34 103540318743368 · R35 83882449700328 ·
R36 87732768666255 · R37 130051767192393 · X1 130147832777293 (the mastery ring's right half, white, cut from Track) ·
X2 82379126899390 (the FAVORITE star filled, white). Files: `final/`.

## Pipeline (figma-roblox-ui-import)

`make_params.py` → `params.json` → planner (tree, then sheet + stored plan) → `plan_raw.lua` (MATCH 12501 / 3221526319)
→ `fix_plan.py` → `plan_fixed.lua` / `plan.lua` → `sheet.png` (2×) + `raw/` → `prepare.py` (`rects.txt`; R20 / R23 dropped,
`rects_full.txt` kept) → 33 uploads (`uploads.json`) → `gen_build.py --board` → `build.lua` (33,704 / 3468256266), pushed
as staged chunks (Studio HTTP is blocked) → `post_build.lua`, `probe.lua`, `inner.lua`, `preview.lua`.

## Checks

11 screen sizes (iPhone SE … 4K): no section off screen, no new overlaps (one sub-pixel 4K touch: Slot1's glow and Tab1's
number), max section error vs Figma 0.00 px, no squeezed text, inner check 145 parts / 177 boxes worst 0.00 px, no missing
pictures. `studio_preview.jpg`, `compare.jpg` (Figma over Studio).

## Not done here

The TEMP planner page was deleted during the import. Wiring, motion and the go-live are the plan folder's
`build/` (CHANGES.md).
