# Figma "LobyHUD" (708:146) → WIP `StarterGui.UI.Drafts.LobbyHUDScreen` (2026-10-12)

## The request

> Now within the Figma under Splatoon UI and inside of the GameplayHUD import LobyHUD (See Image)
> Make sure all the elements within this frame is all separated so it can be edited, animated, tweened, and include
> any additional features in the future. Make sure the anchor point is set to 0.5 & 0.5

"LobyHUD" is a GROUP (708:146, 1920×1080 at 920, 9584 on the Gameplay HUD page): a lobby redesign with the SPAWN
jelly, a 5-button hotbar (Loadout / Inventory / Shop / Gamemodes / Pass, each with a "2" notification badge), the
gem / coin counters and a "Players" list. Its Background (708:147, a mock baseplate screenshot) is skipped. No
page-level overlays sit on it. The screen is named `LobbyHUDScreen` (the Figma name has a typo); Figma id in the
ScreenGui's `Figma` attribute.

## Built

`Drafts.LobbyHUDScreen` (Enabled = false, DeviceSafeInsets). 177 GuiObjects (59 Frames including Screen, 8 ImageButtons,
63 ImageLabels, 47 TextLabels), **every GuiObject anchored 0.5, 0.5** (the builder reported 0 exceptions).

```
Screen
  SpawnBtn                     (ImageButton) the SPAWN jelly, centre
    Blob                       the jelly, every layer its own picture:
      Bubble1 … Bubble6        the six droplets around it (each can bob / pop on its own)
      Body                     lime jelly (gradient, texture, black outline, inner glow)
      Rim                      the pale inner rim line
      Swirls                   the soft swirl highlights
      Shine                    the gloss streaks
    Title "SPAWN"              Frame > Shadow + Text
  Players                      the player list, top right
    Heading
      Plate                    dark rounded plate (native Frame, 25 % transparent)
      Title "Players"          left-aligned
      Trophy                   the trophy (picture)
    Row1 … Row6
      Plate                    dark rounded plate (native)
      PlayerName "NightKillerYT"   left-aligned, 230 px box
      Score "50"               centred under the trophy
  Currency                     bottom left
    Gems / Coins
      Bar > Outline            dark capsule, outline, drop shadow, cyan / gold inner rim (all native)
      Counter "21,966" / "2,229,879"   grows to the right
      Icon                     gem / coin (picture)
      AddBtn                   (ImageButton) cyan / gold gradient + outline + coloured drop shadow
        Shine, Icon (the + picture), Outline
  Hotbar                       bottom centre
    Plate                      the dark slanted bar (picture, 75 % opaque)
    Categories
      LoadoutBtn / InventoryBtn / ShopBtn / GamemodesBtn / PassBtn     (ImageButtons)
        Blob
          Bubble1 … Bubble4    droplets
          Body                 the coloured splat (blue / red / yellow / orange / purple)
          Rim                  pale inner rim (white art, ImageColor3 tint)
          Swirls               swirl highlights
        Icon                   the 3D icon (picture, from Figma's full-size source image)
        Title                  "Loadout" … "Pass": Frame > Shadow + Text
        Badge                  the notification badge
          Dot                  red circle (picture)
          Count "2"            centred on the dot
```

## Pipeline

The figma_import kit, as in `../questcompleted_export`:
1. **Plan:** `params.json` → `planner_run.js` (use_figma). Renames by id (the five "FavoriteBtn"s → LoadoutBtn …,
   "Group 367"/"Group 368" → Blob, the two "Body" vectors → Body + Rim, rows → Row1-6, texts → PlayerName / Score),
   scoped maps (Frame → Bar, Check → Badge > Dot + Count, Rectangle 9759 → Plate), `move` lifts each button's Icon,
   Title and Badge (inside the jelly / swirls in Figma) up to the button and SPAWN's title to SpawnBtn, `groups`
   Currency (Gems + Coins) and Hotbar (plate + Categories; Group 441 `cut`), `skip` the Background and six empty
   "Shade" frames.
   - **New planner option `keep`** (`../figma_import/planner.js`): a plain holder listed there stays split into its
     children even when it holds no text or button. Without it each jelly (Blob) would have been one flat picture.
2. **`fix_plan.py`**: text boxes widened to the room they have (SPAWN centred 260 px; Players title left 200 px;
   PlayerName 230 px; Score centred under the trophy 60 px; hotbar titles ≥ 156 px; badge Count centred on the dot).
3. **Sheet:** 2× `download_assets` of the temp sheet → `sheet.png`; `prepare.py` → 63 pictures, 50 uploads
   (`uploads.json`), 11 merged duplicates (hotbar rims, badge dots, SPAWN's three equal droplets, the + glyph).
   - Image fills (5 hotbar icons, gem, coin, trophy) come from Figma's **full-size source images** (`raw/`, matched by
     SHA-1 = imageHash), not the 2× sheet: 768×512 icons, 512 px gem / coin / trophy.
   - The + buttons' `Shine` reuses the live lobby's upload of the same Figma texture (3fc62a…,
     `rbxassetid://98182048205516`).
   - Served from 127.0.0.1:8823. Upload in batches of ~10: Studio uploads ~4 s per image and the tool times out
     around 60 s (a 25-image batch timed out; its uploads finished but the ids were lost).
4. **Build:** `gen_build.py LobbyHUDScreen "708:146 LobyHUD"` → `build.lua`, run from 127.0.0.1:8823 with
   HttpService:GetAsync + loadstring after a checksum check (32673 bytes, checksum 1402884300).
   `../figma_import/builder.lua` now pcalls the step between TryBeginRecording and FinishRecording (cancels and
   destroys the screen on an error), so a failed build can't leave the plugin's undo recording stuck open.
5. **`post_build.lua`**: FitLine labels lose their UITextSizeConstraint (the figma_import BigText bug).

The temporary Figma page (738:146) was removed. Figma bounds were re-read after planning: unchanged.

Studio was in another session's playtest (skin crates) during planning/upload; the build waited for Edit mode.

## Checks

| Check | Result |
|---|---|
| `probe.lua` at 11 sizes (667×375 phone … 4K) | all on screen, no overlaps (none in the design either), 0.00 px section error at 1080p; 26 labels, none squeezed |
| `inner.lua` (134 parts, 176 boxes) | worst 0.00 px; no missing parts; every ImageLabel has an image |
| Visual 1080p | `studio_preview.jpg` (`preview.lua`: unsaved copy with the Scaler's math); `compare.jpg` (Figma above, Studio below) |

## Editable / animatable

- **Parts:** plain Frames / ImageLabels / ImageButtons / TextLabels in scale units, anchored 0.5, 0.5, so Size /
  Position / Rotation tweens scale and spin around each part's centre.
- **Jellies:** `Blob` holds each layer separately: tween `Blob` to squash the whole jelly, `BubbleN` to bob or pop a
  droplet, hide `Swirls` / `Shine` / `Rim`, or swap `Body.Image` to recolour a splat.
- **Texts:** `Title` / `Counter` / `PlayerName` / `Score` are Frame > Shadow + Text (set both); `Badge.Count` is one
  label. Counters and player names are left-aligned and grow to the right.
- **Badges:** `<Name>Btn.Badge` (hide it when there is nothing new; `Count.Text` for the number).
- **Players list:** `Row1` is a ready row template (Plate, PlayerName, Score) for cloning one row per player.
- **Native styling:** the currency bars, + buttons and player plates are Frames with UIGradient / UIStroke / UICorner /
  UIShadow (recolour without new art).
- **Not wired:** a Drafts template like the other imports; the live `LobbyScreen` is untouched and nothing reads this
  screen yet. To make it live, follow the earlier swaps (e.g. `../group367_live`).
- **Small text on phones:** player rows are 20 px in the design, about 7 px on a 667×375 phone (proportional scaling).
