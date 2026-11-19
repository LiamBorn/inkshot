# LobbyHUDNew import (Figma 1049:606 → Studio), 2026-10-19

The request (2026-10-19): "Go with the recommendations and import and implement everything for the new LobbyHUD
1. Make sure everything is imported correctly so its scaled for Mobile, Console, and PC 2. Set the anchor point to
0.5 & 0.5 3. Go with all recommendations 4. Remove the current HUD and replace it with the new one".

- **Node:** Figma "Splatoon UI" (`6bTQxv11dp3IMSu63qjgwm`) › InkShot › group **LobbyHUDNew** `1049:606`, 1920 × 1080.
  It was once the group named "Teleporting". The Background picture (the Roblox baseplate) and the Roblox top-bar
  mock are not part of the import.
- **Built:** `StarterGui.UI.Drafts.LobbyScreen_LobbyHUDNewImport` in the WIP place (Enabled = false). The runtime
  template the game uses is built from it by `../lobby_hud_new/build/template_v2.lua` as
  `Drafts.LobbyScreen_LobbyHUDNew` (record: `../lobby_hud_new/build/CHANGES.md`).
- **Pipeline:** the `figma-roblox-ui-import` skill without `--board` (a HUD: each section keeps its own aspect lock at
  its design spot). `make_params.py` → `params.json` → `planner_run.js` (tree, then the 2× TEMP sprite sheet) →
  `plan_raw.lua` (stored plan MATCH, len 7772, hash 1593169382) → `fix_plan.py` → `plan_fixed.lua` → `prepare.py`
  with `prepare.json` (`no_merge` R21 R26 R29 R30 R31 R32 R33 R35 R44: render-noise merges had joined differently
  coloured parts) → `final/R*.png` → 50 uploads (`uploads.json`) → `build.lua` (29579 bytes / 149103427).

## Tree (what each part is)

```
LobbyScreen_LobbyHUDNewImport  ScreenGui  DesignWidth 1920, DesignHeight 1080, Figma "1049:606 LobbyHUDNew"
  Scaler                        LocalScript (the standard one: strokes / shadows / big text follow the screen)
  Screen                        Frame, full screen
    Version                     TextLabel "v12544 (BETA) • United States • 31ms" (FitLine)
    Hotbar                      the bottom menu (868 x 127 @ 960, 970; aspect 6.83)
      Plate                     the bar art (Bar + Halftone + Grain + Edge flattened: R1)
      Categories                the five buttons, 156 x 160 each, 178 px apart
        LoadoutBtn / InventoryBtn / ShopBtn / GamemodesBtn / PassBtn   ImageButton
          Blob                  Bubble1-4, Body (the button's ink), Rim (white, tinted), Swirls
          Badge                 Dot (red) + Count ("2" placeholders)
          Title                 Shadow + Text (Fredoka Bold 35, 3 px stroke)
          Icon                  the button's picture
    SpawnBtn                    ImageButton (300 x 136 @ 960, 828; aspect 2.20)
      Blob                      Bubble1-6 (5 and 6 are the drips), Body, Rim, Swirls, Shine
      Title                     Shadow + Text "SPAWN" (4 px stroke)
    Currency                    Coins (top) / Gems rows (255 x 155 @ 156, 956; aspect 1.65)
      Coins / Gems              Counter (Shadow + Text), Icon, AddBtn { UIGradient, UICorner, UIStroke, Shine, Icon, Outline }
```

The **party row** (Group 471 your avatar, Group 470 "+") was skipped: both groups are rotated 90° in Figma. The runtime
template rebuilds it natively (`Screen.Party` › `Me` with a headshot, `InviteBtn` with a grey +).

## Buttons and recolouring

- Hotbar buttons and SPAWN are ImageButtons; their art is separate ImageLabels, so `Blob.Body` can be recoloured
  with `ImageColor3` (white = as designed). `Rim` is white art (tinted).
- The coin / gem **+** buttons are native (UIGradient + UICorner + UIStroke) with a gloss picture (`Shine`, R58) and a
  white + (R59).
- Texts are TextLabels in FredokaOne (Fredoka Bold in Figma), Shadow + Text pairs with UIStroke (`BaseThickness`).

## Pictures → asset ids (`uploads.json`)

| Part | Asset |
|---|---|
| Hotbar Plate (R1) | 100019972276743 |
| Loadout Body / Swirls / Icon (R6 / R8 / R10) | 140578876986880 / 101423886031318 / 118247423631342 |
| Inventory Body / Swirls / Icon (R15 / R17 / R19) | 131523728701334 / 77643511195382 / 129209190631898 |
| Shop Body / Swirls / Icon (R24 / R26 / R28) | 88789690847892 / 90888790456865 / 88495255795837 |
| Gamemodes Body / Swirls / Icon (R33 / R35 / R37) | 139732421077831 / 133533815576006 / 121914134635947 |
| Pass Body / Swirls / Icon (R42 / R44 / R46) | 84108640204640 / 124092191807711 / 109766753752958 |
| Rim (shared, R7) / Badge Dot (shared, R9) | 70937173405619 / 73960021636496 |
| SPAWN Body / Rim / Swirls / Shine (R53-R56) | 110600559455605 / 76021291896478 / 113818028648525 / 120474026717910 |
| SPAWN bubbles (R47-R50; R50 = drips 4-6) | 91672524815814 / 94313590489356 / 125847989460208 / 104903702732130 |
| Coin / gem icons (R57 / R60) | 125777967907277 / 88923087115781 |
| + gloss / + icon (R58 / R59) | 127876310720513 / 119963420303313 |

Each button's four bubbles have their own ids (see `uploads.json`). The runtime template adds white ShineMask
silhouettes (`../lobby_hud_new/build/art`: SPAWN 137170343863179, jellies 79485265579580) and the goo-trail art
(puddle 96327984085665, gloss 82386097417223).

## Scaling (phone, tablet, console, PC)

Everything is in Scale inside aspect-locked sections (Hotbar, SpawnBtn, Currency); `ScreenInsets = DeviceSafeInsets`;
the `Scaler` keeps strokes, shadows and big text proportional. **Every GuiObject is anchored at 0.5, 0.5** (the
builder asserts it: 0 exceptions).

## Checks (make_checks.py: post_build / probe / inner / preview)

- 11 screen sizes, iPhone SE to 4K: no section off screen, no new overlaps, max section error vs Figma **0.00 px**,
  inner worst **0.00 px**, no squeezed texts, nothing missing, every ImageLabel has an image.
- Visual: `studio_preview.jpg` stacked under the Figma render in `compare.jpg` matches (the render's party row is the
  skipped part).
- The exported layers re-assembled match Figma's own render to 0.7/255 on average (the plan's part check).

## Not done here

- Not live by itself: the runtime template, binder (`LobbyScreen.HudNew`) and swap are the go-live build
  (`../lobby_hud_new/build`).
- The Figma TEMP import sheet page was deleted after the export.
