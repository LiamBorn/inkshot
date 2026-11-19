# WeaponSlots card row: Edit preview findings (2026-10-19, 21:35-21:56)

**Preview:** `build/weapons/preview_cards.lua`. Paste it into execute_luau once, then call `return _G.CardsPreview.Run({ "<cmd>", ..., hold = s })`.

**Setup:**
- Built from the live cards template, `UI.GameplayHUDScreen` (Version TrythisCardsV1). Only a clone was made; the template was never enabled or edited.
- Bound by the real `GameplayHUDNew` (89897 bytes) and `GameplayHUDNew.Cards` (42577, the 21:29 version).
- Viewport 1132 × 640. Scaled with `UiScale.Attach`, f 0.5896. 248 images preloaded.

**Fake loadout:**

| Slot | Gun | Skin | Card face |
|---|---|---|---|
| 1 | InkAK | InkAK_Koi | Common |
| 2 | InkSniper | none | Epic |
| 3 | InkRPG | InkRPG_HazardTape | Legendary |

**Cleanup:** the preview copy was destroyed at the end; StarterGui holds only `UI`.

**Captures:**
- `preview_*.jpg`: Studio captures, 1910 × 1080.
- `compare_*.jpg`: the approved video frame (videos/trythis_weapons.mp4) on top and Studio below. Both are cropped to the gun row at the same design scale. Magenta lines mark the bottom line (y 1016) and the right edge (x 1883).
- **The 3D guns DO draw in these Edit captures.**

**Units:** numbers are design px inside GunSlots' 553 × 134 box. Add 1338 / 882 for the 1920 × 1080 frame. Timings come from the preview's `probe` (1/60 s steps) and are seconds after the event.

## Matches

### Static layout (held = 1)

**Box and cards**
- **GunSlots:** (1338, 882.3), 553 × 134.
- **Held = 1:** Slot1 180–305 (125 px, y 9–134), Slot2 325–425 and Slot3 445–545 (100 px, y 34–134). Gaps 20 / 20.
- **Held = 2:** 180–280, 300–425, 445–545.
- **Fixed lines:** right edge 545 (x 1883) and bottoms 134 (y 1016) in every state.
- **Held frame:** the frame picture is 137 × 137 at (174.5, 5.5). The tilted panel is 116.7 × 117.6 at (184.3, 12.7); Figma has 116.745 × 117.584.

**Badges (25 × 25)**
- **Square card:** the centre sits on the card's top-right corner (−0.5, −0.1).
- **Held card:** at (120.5, 3.5) of the 125 frame. The video has (121.7, 4.25), i.e. 1.2 px further right and 0.75 px lower.

**Titles (D24)**
- **Text:** KOI / INK SNIPER / HAZARD TAPE: the skin's name, else the gun's.
- **Boxes:** square 92 × 12.9 centred at (50.5, 91.3); held 100 × 10.9 centred at (63.8, 108.1).
- **Text bounds:** INK SNIPER 56 × 11.9, HAZARD TAPE 73.8 × 11.9, GOLDEN CARP 74.6 × 11.9, held KOI 14.4 × 10.2.
- **Outline:** the tier's dark colour (e.g. #5a1499 on Epic) at BaseThickness 0.79.

**Faces (D23):** Common, Epic and Legendary faces in the plan's colours. The diamond pattern, band and bottom gradient are all visible (`compare_W1_settled.jpg`, `compare_W8_sheen.jpg`).

**Name (the live look, as asked)**
- **Gap:** the glyphs end 8.0 px left of Slot1 (x 172, i.e. 1510) in every state.
- **Bottom:** the text's bottom is at 132.6; the cards' is at 134.
- **Glow Bar:** 129 × 48.8 with 20 / 20 px padding around the glyphs. That is fitGlow's 16 px × the state's 36.3 / 29 scale.
- **Bar overhang:** the Bar's bottom is 145.3, 11 px below the cards' line. This is the live state's Bar placement.
- **HudSweep:** the only UIGradient on each Bar (the Bar is a per-tier picture), so the sweep doesn't clash with anything.

### Motion (probe vs PLAN §7b and preview/src/weapons.js: all equal)

**W1 (match start; the Weapons beat is at intro + 0.70 s)**
- **Slot1 scale:** 0.784 at +0.04, 1.060 at +0.08, 1.117 at +0.12, peak 1.12 at +0.154, 1.000 at +0.28.
- **Rise:** 36 → 22.7 at +0.04 → 0 at +0.28.
- **Stagger:** Slot2 starts at +0.07, Slot3 at +0.14.
- **Held frame:** 0.90 until +0.12, then 1.005 at +0.16, 1.040 at +0.24, 1.0 at +0.37.
- **Badges:** start +0.10 after their card. Slot1's: 0.56 at +0.12, 1.193 at +0.20, 1.0 at +0.35.
- **Name:**
  - hidden until intro + 1.12;
  - stamp / alpha: 1.365 / 0.25 at 1.14, 1.171 / 0.75 at 1.18, 1.063 / 1.0 at 1.22, 1.000 at 1.30;
  - sweep: 0.19 at 1.14, 0.94 at 1.30, 1.0 at 1.34. The sweep is cut at 0.2 s, exactly as in weapons.js.

**W2 (switch 1 → 2 from a settled row)**
- **Size:** 103.2 / 108.7 / 113.8 / 117.6 / 120.3 / 122.1 / 123.9 / 124.6 at 0.03 / 0.06 / 0.09 / 0.12 / 0.15 / 0.18 / 0.24 / 0.30 s. It reaches 125 at 0.54 s and is 90% there at 0.19 s, with no overshoot.
- **Old card:** shrinks symmetrically. The left edge stays at 180 and the right edge at 545.
- **Selection pop:** ×1.052 / 1.060 / 1.046 / 1.025 at 0.03 / 0.06 / 0.09 / 0.12, and 1.0 at 0.25.
- **Face cross-fade:** a = 0.25 / 0.5 / 0.75 / 1 at 0.03 / 0.06 / 0.09 / 0.12. The frame unfolds 0.94 → 1 and the old frame folds 0.98 → 0.92.
- **Gun:** starts at y 22 / −22° (pose 28 / −30° minus the 6 px / 8° hop) and settles to the held pose 42 / −32° by 0.30 s.
- **Badge:** sinks for 0.04 s, then pops to 1.142 at 0.06 and 1.198 at 0.09, back to 1.0 at 0.29.
- **Shine:** offset −0.62 at 0.03 to 0.66 at 0.33, off at 0.36.
- **Old name:** drops 2 / 4 / 6 px with alpha 0.75 / 0.5 / 0.25 at 0.02 / 0.04 / 0.06.
- **New name:** "Ink Sniper" (Epic) appears at 0.08 with stamp 1.25 and alpha 0. Then 1.176 / 0.4 at 0.10, 1.118 / 0.8 at 0.12, 1.074 / 1 at 0.14, 1.0 by 0.24. Its sweep is 0.90 at 0.24 and 1.0 at 0.34.

**W4 (reload 1.6 s on the held card)**
- **Band fill:** transparency 0.05, revealed linearly (0.5 at 0.80 s).
- **Gun dip:** 3 px in 0.20 s.
- **End:**
  - band flash 0 → 1 transparency over 1.60 – 1.80 s;
  - card pop ×1.040 at 1.65, 1.0 at 1.80;
  - gun back 45 → 41.62 (a 0.4 px overshoot) → 42.0 by 1.85.

**W5 (skin flip on a square card, Slot2 → Golden Carp)**
- **Width:** flipX 0.866 / 0.5 / 0.02 / 0.5 / 0.866 / 1 at 0.05 / 0.10 / 0.15 / 0.20 / 0.25 / 0.30.
- **Swap at 0.15:** the GOLDEN CARP title and the gold skin.
- **Pop:** ×1.079 at 0.35, 1.0 at 0.55.
- **Held-slot gun change** (Slot1 InkAK → InkBurstRifle, skin "" in the same frame):
  - one flip;
  - "Ink AK" holds until the swap, then drops;
  - "Ink Burst Rifle" (Uncommon) stamps 1.236 at 0.25 → 1.0 at 0.45, and its sweep reaches 1.0 at 0.55.

**W6 (`refuse 3`)**
- **Shake:** 3 px × (1 − t / 0.3) × sin(2π·26·t). Sampled at 50 Hz it shows ±1.2 px; the real peaks are ≈ 2.9 px. It ends at 0.30.
- **Face flash:** 0.55 → 0 over 0.35 s, linear (0.52 at 0.02, 0.08 at 0.30).
- **Badge gloss:** #ff7777 at 0.02, back to white at 0.36.

**W7 (`reland`; the Weapons beat is at +0.10)**
- **Cards:** hidden until the beat, then the 0.6× landing: pop 0.168 s, stagger 0.042 s, badges +0.06 s after their card.
  - Slot1: 0.698 at +0.12, peak 1.12 at about +0.20, landed at +0.27.
  - Slot3: landed at +0.36.
- **Held frame:** 0.90 → 1.04 → 1.0 by +0.30.
- **Name:** no stamp (stamp 1 and alpha 1 throughout).

**W8 (sheen)**
- **Which cards:** Epic (Slot2) and Legendary (Slot3) only. Common stays still.
- **Sweep:** −0.75 → 0.75 over 0.6 s, every 3 s, the two cards 0.9 s apart, strength 0.55.
- **On screen:** a soft diagonal band, as in the video (`compare_W8_sheen.jpg`).

**W9**
- **Gamepad:** the badge height goes 25 → 23.1 / 17.7 / 9.6 at 0.027 / 0.055 / 0.082, down to 0.5 at 0.11, where the text switches 1 / 2 / 3 → ◀ / ▲ / ▶ (KeyHints Slot1-3). It is back to 25 at 0.22.
- **Touch:** the badges and the name are hidden.

## Doesn't match / issues

### 1. Double flip when a slot's gun and skin arrive in different frames (robustness)

**Where:** `Cards.lua:844`. The half-way swap shows `card.FlipNext`, the snapshot taken when the flip started.

**What happens:** if the skin attribute lands a frame after the gun (here: WeaponUtility InkRPG → InkShotgun, then SkinUtility "" one frame later):
- At 0.15 the swap shows the new gun with the old gun's skin (title HAZARD TAPE on the shotgun, drawn with an RPG skin id).
- The next frame starts a second flip from full width: flipX 0.02 → 0.94 in one frame, then 0.64 / 0.17 / 0.34 / 0.77.
- The pop lands at 0.50 instead of 0.35.

When both change in the same frame there is a single flip (checked).

**Fix:** at the swap, show this frame's values: `self:_show(card, item, skin)` instead of `nextItem.Item, nextItem.Skin`.

### 2. The guns don't poke out of the card tops like the video / plan ("poking 8 px out of the card's top")

Measured from `preview_W1_settled.jpg` and `preview_W2_switch_settled.jpg`:

| Card | Studio | Video |
|---|---|---|
| Held AK / held sniper | 0 px above the frame's tilted top edge | Talon blade ≈ 16 px above the frame |
| Square sniper / square AK | 0 px | pistol ≈ 6 px, shotgun ≈ 8 px above the card top |
| Square RPG | 7 px (its tip at x 521, y 27) | — |

The default boxes are GunSquare {50, 28, 112, 56, −30} and GunHeld {64, 42, 120, 54, −32}.

**Possible fix:** raising cy by about 8–12 (or enlarging the boxes) through the GunSlots attributes GunSquare / GunHeld, with a look at each model.

### 3. Titles read lighter than the video's

The outline matches the import: BaseThickness 0.79 vs the SVG's 1.6 stroke, which is 0.8 px outside. The weight difference is the font: FredokaOne at ≈ 11.9 px (held 10.2 px) instead of Titan One.

**Option, if the user wants the video's weight:** a heavier font (Enum.Font.LuckiestGuy is the closest Roblox display font) or a thicker title stroke (BaseThickness ≈ 1.5). This is a look decision, not a bug.

### 4. Touch: the row isn't centred, and it sits low

GunSlots goes to TouchSlots (0.5, 0.925), but the cards fill only the right part of the 553 px box.

| | Value |
|---|---|
| GunSlots box | x 683.5 – 1236.5 |
| Cards | x 863.5 – 1228.5 |
| Cards' centre | 1046, i.e. 86 px right of 960 |
| Cards' bottom | y 1065.7, 14 px above the screen edge, over the version line |

The old plate row had the same ≈ +91 px offset, so this is not a regression. The plan says "bottom centre".

**Possible fix:** a TouchSlots X of about 0.4552 (−86 px), and Y lifted about 0.01.

### 5. Small

- **W7 name:** the name stays fully shown while the cards are hidden for the first 0.10–0.12 s of a respawn, so it sits next to an empty row (probably masked by the SplatWipe reveal).
- **Pad arrows:** the ◀ ▲ ▶ glyphs (text) are a bit bigger in the 25 px badge than the video's drawn arrows (≈ 7 × 9 px).
- **Touch key hints overlapping in `compare_W9_touch.jpg`:** a preview artifact. GameplayScreen, which hides them on touch, isn't bound in the preview.

## Not checked

- **W3 (shooting):** nothing to drive; Cards has no shot hook (D29).
- **Real input:** keys 1 / 2 / 3, the d-pad, RB / wheel and taps. The preview drives the store and a fake SlotPressed directly.
- **W6 through the real refusal path:** an empty slot or not alive. The `press` command exists but wasn't captured; W6 was captured through `SlotRefused`.
- **A playtest with network timing.**

## Captures

| State | Studio capture | Side by side with the video |
|---|---|---|
| W1 | `preview_W1_settled.jpg`, `preview_W1_landing_beat014.jpg`, `preview_W1_name_stamp.jpg` | `compare_W1_settled.jpg`, `compare_W1_landing.jpg`, `compare_W1_name_stamp.jpg` |
| W2 | `preview_W2_switch_{033,100,167,settled}.jpg` (switch ages 0.017 / 0.083 / 0.15 / 0.58 s: the driver registered changes one frame late then; fixed in the file) | `compare_W2_switch.jpg` |
| W4 | `preview_W4_reload_half.jpg`, `preview_W4_reload_end_flash.jpg` | `compare_W4_reload.jpg` |
| W5 | `preview_W5_flip_083.jpg`, `preview_W5_flip_183.jpg`, `preview_W5_flip_pop_333.jpg` | `compare_W5_flip.jpg` |
| W6 | `preview_W6_refused_033.jpg` | `compare_W6_refused.jpg` |
| W7 | `preview_W7_reland_021.jpg` | `compare_W7_reland.jpg` |
| W8 | `preview_W8_sheen_legendary.jpg`, `preview_W8_sheen_epic.jpg` | `compare_W8_sheen.jpg` |
| W9 | `preview_W9_gamepad_badges.jpg`, `preview_W9_touch_layout.jpg` | `compare_W9_gamepad.jpg`, `compare_W9_touch.jpg` |

## Re-check on Cards 43397 / 3111310304 (2026-10-19, after the lead's fixes)

The run used a fresh copy of the live template with the same skins as the first run (AK Koi, RPG Hazard Tape; sniper, pistol and grenade unskinned). Its DisplayOrder was 1001 (another session's preview was also enabled at 1000).

The gun boxes are now GunSquare {50, 18, 112, 56, −30} and GunHeld {64, 32, 120, 54, −32}: 10 px higher. The render boxes are y 24–80 (square) and y 14–68 (held).

### How far each gun reaches above its card's top edge

Measured with `measure_pokeout.py`. Design px; + = above the edge. For held cards the edge is the frame's tilted top edge.

| Gun | Square | Held | First run (before the 10 px raise) |
|---|---|---|---|
| AK (Koi) | +10 (B, C) | +1.5 (A) | square ≈ −1.5, held −8.7 |
| Sniper | +7 (A, C) | inside the frame, at most 6 px under its edge (B) | square −3, held −11 |
| RPG (Hazard Tape) | +17 (A, B, E, F) | +9 (C, D) | square +7 |
| Pistol | +3 (D, F) | inside, 6.2 px under the edge (E) | — |
| Grenade | +5 (D, E) | inside, at most 6 px under the edge (F) | — |

- **Reference:** in the video, the held Talon reaches ≈ 16 px above its frame; on square cards the pistol reaches ≈ 6 px and the shotgun ≈ 8 px.
- **Square cards:** now in the video's range (3–17 px; the plan says ≈ 8).
- **Held cards:** still low. Only the RPG (+9) and the AK (+1.5) clear the frame. The frame's top edge sits 12.8 px higher at the right, where the barrels point, and the held gun box (120 × 54) is small for a 125 frame.
- **Possible fix:** GunHeld cy 32 → about 24, and/or a bigger held box.

### Gun-then-skin flip (Slot3: RPG + Hazard Tape → InkShotgun, skin "" 1/60 s later)

- **One flip:** flipX 0.985 / 0.766 / 0.342 / 0.174 at 0.017 / 0.067 / 0.117 / 0.167 s, then 0.643 / 0.940 / 1.0 at 0.217 / 0.267 / 0.317.
- **Swap:** at 0.15 s it shows InkShotgun with no skin, title INK SHOTGUN, tier Rare. HAZARD TAPE never shows on the shotgun.
- **Pop:** 1.051 at 0.317, 1.080 at 0.367, 1.0 at 0.567.
- **No second flip.**

### Touch

| | Value |
|---|---|
| GunSlots | {0.5, −51 px}, {0.925, 0}; −51 px = −86.5 design px at this size |
| Cards | x 777.0 – 1142.0 |
| Cards' centre | 959.5 (0.5 px from 960) |
| Cards' bottom | y 1065.7, 14.3 px above the edge (unchanged, still over the version text) |
| Gap to the abilities | 19.7 px (abilities' bottom 921.6) |
| Badges and name | hidden |

### Captures

- `recheck_A_held1_AK_sniper_RPG.jpg`, `recheck_B_held2_AK_sniper_RPG.jpg`, `recheck_C_held3_AK_sniper_RPG.jpg`
- `recheck_D_held3_pistol_grenade_RPG.jpg`, `recheck_E_held1_pistol_grenade_RPG.jpg`, `recheck_F_held2_pistol_grenade_RPG.jpg`
- `recheck_*_pokeout.jpg` and `recheck_pokeout_sheet.jpg`: annotated. Cyan marks each card's top edge; magenta marks the gun's highest point above it.
- `recheck_touch.jpg`, `recheck_touch_centre.jpg`

The preview copy was destroyed after the re-check; StarterGui holds only `UI`.

## Held-only re-check on Cards 43637 / 3433084647 (GunHeld {64, 24, 128, 58, −32})

Captures: `held_AK.jpg`, `held_sniper.jpg`, `held_RPG.jpg`, `held_pistol.jpg`, `held_grenade.jpg`. The annotated versions are `held_*_pokeout.jpg`, and `held_cards_sheet.jpg` shows the five held cards side by side at 3×. Studio was throttled to about 3 fps (in the background), so the driver's drawing check now waits up to 1.5 s per frame.

| Held gun | Reach above the frame's tilted top edge | Before (GunHeld cy 32, 120 × 54) |
|---|---|---|
| AK (Koi) | +11.5 | +1.5 |
| Sniper | +8.5 | inside (at most 6 px under) |
| RPG (Hazard Tape) | +19.5 | +9 |
| Pistol | +5.0 | inside (6.2 under) |
| Grenade | +7.5 | inside (at most 6 under) |

- **Reference:** the video's held Talon reaches ≈ 16 px above its frame; the plan says ≈ 8.
- **Title:** clear on every card. Every gun stays above the lightning band.
- **Badge:** the highest points are 14.5 px (AK), 8.5 px (sniper) and 16 px (RPG) left of the badge's left edge. The AK's muzzle and the RPG's tip end beside the badge. The sniper's barrel tip runs under the badge's lower-left corner (the badge draws on top).

The preview copy was destroyed (StarterGui holds only `UI`).
