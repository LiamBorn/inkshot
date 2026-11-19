# Figma "Gameplay Polishing" (538:2173) → WIP `StarterGui.UI.Drafts.GameplayPolishingScreen2` (2026-10-07)

## The request

The user's request, verbatim:

> Within Splatoon UI from Figma and under the Page "Gameplay HUD" please import the frame all of "Gameplay
> Polishing". Import it to WIP owned by Night X Liam (See 1st Image) When importing make sure everything is scaled
> correctly for Mobile, Console, and PC, also make sure all the frames are editable as in a user is able to add
> images, scale them, and edit it in anyway within Roblox Studio. Make sure to set everything anchor point to 0.5,0.5

Figma file: Splatoon UI (`6bTQxv11dp3IMSu63qjgwm`), page "Gameplay HUD". The group is node **538:2173**, at
X −3345, Y 3473 (the one in the user's screenshot).

Three groups on that page are named "Gameplay Polishing":

| Node | What it is |
|---|---|
| 475:3263 | Imported by another session on 2026-10-06 and live in `GameplayHUDScreen`. |
| **538:2173** | This import. |
| 561:2441 | A green slime panel. **Not** imported. |

It went live the same day; see `../gameplay_polishing2_live/CHANGES.md`.

## What the design holds

It is 1920 × 1080 design pixels. The `Sheet` node 538:2174 is skipped: it is the backdrop.

**DamageNumbers** (620, 468.5; 52 × 145): RedHit "100", GoldHit "80" and WhiteHit "40".
- Each is FredokaOne with a gradient, a dark stroke and a drop shadow.
- Each is a Frame > Shadow + Text, left-anchored.

**PointsFeed** (1647, 561.5; 478 × 189):
- `KillRow`: Art, the slime splash (R1), and a `Line` holding Points "+200p" and Label "Eliminated NightKiller".
- `BonusRow1`: "+100p" "Headshot".
- `BonusRow2`: "+200p" "Dominating!".

**Weapons** (960, 947; 544 × 174): Slot1Btn-Slot3Btn (ImageButtons). Each slot has:
- Plate (R2)
- Icon: R3 rain cloud for slot 1, R5 water gun for slots 2 and 3 (`R7` is the same picture as R5)
- KeyHint > Keycap (gradient, stroke, corner, shadow) > Key "1"/"2"/"3"

## Pipeline (the figma_import kit, as for the earlier imports)

1. **Plan.** `planner_run.js` (use_figma, `params.json`) → `plan_raw.lua` / `plan.lua` (35 elements) and
   `rects.txt`.
2. **Sheet.** `sheet.png` is the 2× download_assets of the group. `prepare.py` cuts it into `final/`:
   - Widened left / right labels keep their left edge.
   - The slot plates R4 and R6 are the same art as R2, so they reuse R2. `R7` reuses R5 (`assets.json`).
3. **Upload.** upload_image from localhost → `uploads.json`:

   | Piece | Asset |
   |---|---|
   | R1 splash | rbxassetid://115242134168331 |
   | R2 plate | rbxassetid://78129219470171 |
   | R3 rain cloud | rbxassetid://106165473667768 |
   | R5 water gun | rbxassetid://134305618480156 |

4. **Build.** `gen_build.py` → `build.lua` (23221 bytes, checksum 1053289091), run in Studio Edit mode. It made:
   - 22 Frames, 3 ImageButtons, 7 ImageLabels, 21 TextLabels;
   - **0 anchors other than 0.5, 0.5**.
5. **Checks.**
   - `probe.lua`: 11 screen sizes, phone to 4K. Every size OK, with 0.00 px drift.
   - `inner.lua`: every planned part, 53 boxes and 12 labels. None squeezed.
   - Pictures: `figma_gameplay_polishing2.png` (Figma) and `studio_preview.jpg` (Studio).

## Editable in Studio

- Every part is a plain Frame / ImageLabel / ImageButton / TextLabel.
- Positions and sizes are in scale (anchor 0.5, 0.5), so things can be moved, resized and given new pictures.
