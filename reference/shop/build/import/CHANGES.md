# shop-import — CHANGES (2026-11-04)

Session **shop-import** of the Shop build (CONTRACT `../CONTRACT.md` §1 row "Shop build: Figma import + template").
Everything here is in `StarterGui.UI.Drafts` of WIP; nothing live changed; no script was created or edited.

## Studio (WIP, studio id b278d768-… after the 22:18 UTC reconnect)

| What | Where | Nodes |
|---|---|---|
| Raw import of Figma FinalShop `1598:738` (`--board`) | `StarterGui.UI.Drafts.ShopScreen_Import` | Frame 46, ImageButton 10, ImageLabel 76, TextLabel 44 (+ Screen, Board, Scaler); 0 anchors off |
| Runtime template (CONTRACT §3) | `StarterGui.UI.Drafts.WeaponShopScreen_Final` | Frame 45, ImageButton 10, ImageLabel 83, TextLabel 46 (+ Screen, Board, Scaler); 56 `Pose`; 1 anchor off by contract (`OldPrice.Strike` 0, 0.5) |
| Staging (builder, plans, check functions; StringValues) | `ServerStorage.ShopImportStage` | kept for rebuilds until the template is final, then delete it (local copies in `code/`, `check/`) |

Post-build steps applied in Studio: `code/post_import.lua` (FitLine constraints removed, splats Crop, `Note`; the
import's `Pattern` set to exactly the board) and `code/post_template.lua` (ScreenGui settings copied from the live
`UI.WeaponShopScreen`, `Version = "ShopFinal"`, `Figma`, `DesignWidth/Height`, `Note`; Background + Templates moved to
Screen; Strike anchor; FlyLayer ZIndex 100 + ClipsDescendants false (shop-ink's ask); FocusRing 90; Toast 80; 56 Pose).

**Later fix (lead's nit):** the BEST VALUE tag label is 106 px wide instead of 132.3 (template
`CurrencyPacks.Card3.Tag.Label` + `Templates.Tags["BEST VALUE"].Label`, import `…Card3.Tag.Inner.Sticker.Label`), so
FredokaOne keeps a ~7.5 px inset in the 121 px tag. Plans after the fix: `code/plan_template.lua` 14490 bytes /
1741182529, `code/plan_import.lua` 14056 / 3174286039 (fix_plan.py rule `(176, 106, "C")`). Confirmed in Studio at
18:42–18:47 under `.studio_lock` (X scale 0.8760 on all three; staged plans match); inner check re-run: template
184 / 184 and import 176 / 176 at worst 0.00 px.

## Pictures

34 uploads (`uploads.json`, table in README §3): 27 sheet pictures + 7 made here (`K_SPLAT` white splat, `K_FACEF/C`
white-bodied faces, `K_SELF/C` selected faces with the halftone baked in, `K_ART` Featured border + art, `K_DISC` turned
sticker). Unused sheet cuts are in `final_unused/` (not uploaded).

## Figma

TEMP page `1683:38` (sheet `1683:39`, plan store `1683:163`, Kit `1687:38`, ×2 bands `1688:38/62/108/164`) created
17:08 under `.figma_lock` and deleted by id at 17:17; lock released 17:17. FinalShop's bounds unchanged; the user's
frame was not edited.

## Checks

Both screens: 11 sizes → nothing off screen, no new overlaps, max section error 0.00 px; inner (rotation-aware) 176 / 176
and 184 / 184 parts at 0.00 px; labels none squeezed. Template: the only picture-less ImageLabel is `Timer.Pill` (native
fill). Specs: none owned by this session, none run.

## Owed

- A real Studio capture (Studio wasn't drawing: screen_capture timed out ×3; `compare.jpg` = Figma vs a redraw of the
  built layout).
- Picture fetch check: Studio fetched no content while not drawing (every id's fetch status `None`); re-check that all 34
  ids load (`ContentProvider:GetAssetFetchStatus` / PreloadAsync on ImageLabels) when Studio draws.
