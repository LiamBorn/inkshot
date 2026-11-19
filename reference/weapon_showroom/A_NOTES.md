# Stream A: skins render (PLAN §12.1, phase 0a), 2026-10-08

Studio `8248b112-…` (place WIP), Edit mode only. No playtests were started. Every write went through the
checksum protocol. `ChangeHistoryService:TryBeginRecording` returned **nil** on every write, so the writes have no
undo waypoint (per the rules, I carried on without one). No recording was left open.

## What the guns actually have (why the Koi skin is a recolour)

- `ReplicatedStorage.WeaponModels.<Id>`: `Grip` (PrimaryPart, invisible) plus MeshParts `Ivory` and `Dark`. Both
  halves use the same `TextureID`, a **512 x 256 palette atlas of 8 flat swatches** (`code/A/data/palette_*.png`).
  `Dark` uses the 3 dark swatches (slate 87,83,94 / 69,65,77 / 33,30,41); `Ivory` uses ivory 242,234,223 (plus
  beige on the AK). No gun has a SurfaceAppearance. The faces were counted per swatch with EditableMesh.
- `SurfaceAppearance.Color` (a tint) exists, but it is clamped to 0..1, so it can only darken the palette. It
  can't turn dark swatches blue or gold. Painted skins (koi fish, swirls) would need new UV-mapped textures
  (S12). So the Koi look is a flat recolour: `TextureID = ""` plus Color and Material per half. SkinLook still
  supports cloning authored SurfaceAppearances, for future painted skins.
- **FYI (not my files):** the guns sit **yawed 16°** about Y inside their models (measured from the side faces:
  -16.000°). Also, `Grip.Muzzle` is **not at the barrel tip**: it is off by 0.37 studs on the AK (tip
  ≈ (-0.364, 0.439, -2.050) in grip space) and 0.26 studs on the pistol (tip ≈ (-0.256, 0.564, -1.572)). This
  matters for D's TestFire and for muzzle FX in matches.

## What changed

| Where | What | Checksum before → after |
|---|---|---|
| `ReplicatedStorage.Shared.Weapons.SkinLook` (new) | `apply(model, skinId?, looks?)` (idempotent; Default/nil = as authored), `current`, `find`, pure `writesOf`, `problems` | new → 3168613807 |
| `ReplicatedStorage.WeaponSkins` (new folder) | `InkAK_Koi`, `InkPistol_Koi`: `Dark` = ocean blue (8,96,168) SmoothPlastic, `Ivory` = gold (255,190,60) **Metal**, both `TextureID ""`; `Decor` = a koi badge on both receiver / slide sides (gold Metal rim, orange-red 255,84,44 disc, white spot; 6 Parts) | built by `code/new/A_build_WeaponSkins.lua` (1184101754); dump in `code/A/after/ReplicatedStorage.WeaponSkins.json` |
| `ReplicatedStorage.Shared.Config.ItemCatalog` | SKINS `InkAK_Koi`, `InkPistol_Koi` (DisplayName "Koi", Rarity "Legendary", BundleId "TestBundle", Premium, no Price). Type gains `Rarity?`, `BundleId?`, `Premium?`. A premium skin gets Price 0 / Value 0 (`ValueOf` 0) and is left out of `ShopKeys`. New `CatalogKeys()` (all ownable keys, premium included) and `IsPremium(key)`. An assert stops a premium skin from having a Price | 764307553 → 649920550 |
| `ServerScriptService…InventoryService.Arsenal` | `purchasePlan`: a premium skin → `NotForSale` (before AlreadyOwned / price / ItemNotOwned). Equipping (`validateSlots`), `repairLoadout` and numbering are unchanged and work for premium skins | 2484162103 → 1267851458 |
| `…LobbyController.WeaponModels` | `clone(itemId, skinId)` calls `SkinLook.apply` before anchoring and measuring, so shop / loadout / editor previews and `icon` show the skin | 1546309110 → 2287490988 |
| `…CharacterVisualController.Puppet` | `SetWeaponModel` calls `SkinLook.apply(model, skin)` right after cloning and before the parts are collected, so the decor rides the grip and hides with the gun. This covers match puppets (Skin* attributes), the local player (WeaponController passes slot.Skin), the lobby avatar and display puppets. Comments only otherwise | 3077450675 → 1593905314 |
| `ServerStorage.Tests.Data.ItemCatalog.spec` | the "0 skins" test is now the exact Koi entries; adds CatalogKeys, rarity/bundle consistency, no coin price/value/ShopKeys, NotForSale, equip/refuse/repair, numbering | 2088697437 → 3077503782 |
| `ServerStorage.Tests.Data.Integration.DataFlow.spec` | schema version = `ProfileSchema.CurrentVersion` (B's v5 won't break it); skin copies are catalog skins of an owned weapon; slot skins are owned; premium coin purchases are refused with nothing changed; an unowned or wrong-weapon premium skin is refused; an owned one equips through the real request | 2774336828 → 2966579783 |
| `ServerStorage.Tests.Data.Shop.spec` (**not on my list**) | it asserted `next(ItemCatalog.Skins) == nil`. Minimal edit: catalog skins are premium and Price 0, not in ShopKeys, plus 2 NotForSale cases | 638315424 → 4036195094 |
| `ServerStorage.Tests.Weapons.SkinLook.spec` (new) | 9 tests: writesOf, find, apply/replace/Default exact restore, SurfaceAppearance stash, problems, every catalog skin has a valid look, the Koi structure, WeaponModels.clone wiring, Puppet wiring (decor in BulkMoveTo at grip offsets, hidden in squid form, gone on Default) | new → 1360306760 |

`Shared.Weapons.Arsenal` (owned) is unchanged (3648801992). WeaponIcon, BundleCatalog, CharacterVisualController
(main), LobbyController (main) and the UIKit count specs were not touched.

Design notes:
- Decor parts are **not welded**. The halves aren't welded either: every user anchors the clone and moves it whole
  (PivotTo / Puppet BulkMoveTo). A WeldConstraint between anchored, BulkMoved parts would only add risk. A decor
  part copies the Grip's `Anchored`.
- Parts can't be thinner than 0.05 studs. The badge discs are 0.05 thick and mostly sunk into the flat face, so
  they stand out 0.016 / 0.020 / 0.024 studs. Verified by raycasts in Studio. Placement used the exported meshes
  (`code/A/data/A_mesh_*.json`): AK faces x = 0.3573 / 0.0740, centre (y 0.39, z -0.79), r 0.095; pistol 0.3352 /
  0.0399, (0.51, -0.726), r 0.085, all in the gun frame (grip frame turned 16°).
- Trim material: compared Foil / Metal / SmoothPlastic + Reflectance in Studio
  (`code/A/studio_capture_trim_material_foil_metal_glossy.jpg`). Foil was crinkled and noisy and the glossy one
  washed out, so I chose Metal. Colours and materials are attributes on `WeaponSkins.<id>.<Part>`, so they can be
  tuned without code.

## Specs (Edit mode, FreshRequire TestRunner)

Before (baseline): all green. After: `Weapons/SkinLook` 9/0/0, `Data/ItemCatalog` 18/0/0 (was 13),
`Data/Shop` 13/0/0, `Data/Loadout` 18/0/0, `Data/Inventory` 10/0/0, `Data/ProfileSchema` 14/0/0,
`Characters/WeaponModels` 2/0/0, `Characters/Puppet` 48/0/0, `Lobby/LobbyScreens` 10/0/0, `Lobby/ShopModel` 17/0/0,
`UI/WeaponIcons` 2/0/0. A wider sweep (`Data/`, `Characters/`, `Weapons/`, `Avatars/`, Lobby/Menus/Combat/…) gave
687 passed, 0 failed, 14 skipped. `Data/Integration` (DataFlow) is playtest-only and was skipped here.

## How to verify

1. Specs: the filters above.
2. Studio look (Edit; Studio must be in front): put `WeaponModels.clone("InkAK", "InkAK_Koi").Model` and a default
   clone in a non-Archivable Folder at y = 5000, `screen_capture` from +X, then delete the folder. Captures from
   this session are in `code/A/studio_capture_*.jpg` (the first two are the Foil draft; the final trim is Metal
   and the blue 8,96,168). Software renders of the final look: `code/A/preview_*.png` (`code/A/render.py`).
3. Playtest (lead): grant the TestBundle (B's fake-receipt DevBridge command). In the loadout editor, SKINS
   cycles to Koi (`cycleSkin` already lists owned skins). Check the loadout and shop icons, the lobby avatar, and
   a round, from a second client too. Then run `RunTests { Filter = "Data/Integration" }`.

## Rollback

Push `code/A/before/<Full.Name>.lua` back with UpdateSourceAsync for ItemCatalog, InventoryService.Arsenal,
WeaponModels, Puppet, ItemCatalog.spec, DataFlow.spec and Shop.spec. Delete `Shared.Weapons.SkinLook`,
`ServerStorage.Tests.Weapons.SkinLook.spec` and `ReplicatedStorage.WeaponSkins`. Removing only the SkinLook calls
in WeaponModels and Puppet makes every gun render as authored again.

## REQUESTS

- **B:** ProfileSchema's view rank and `Exists`, and DataService `SHOP_KEYS`, iterate `ItemCatalog.ShopKeys()`,
  which now leaves premium skins out. So premium copies sort after the shop keys in the inventory view and have
  no `Exists` count in the view. Serial numbering is unaffected, because `Arsenal.unnumbered` reads
  `ItemCatalog.Skins`. If the room or card shows "#0042 of N", switch those three places to
  `ItemCatalog.CatalogKeys()`. The bundle grant can use `InventoryService:GrantItem(player, itemId, source,
  skinId)`: premium skins are ordinary catalog skins there.
- **Lead:** run `Data/Integration` in the next playtest. In ViewportFrame icons the gold **Metal** may look
  darker (no environment light), and Edit captures can't show viewports. If it reads brown in the shop or
  loadout icons, set `WeaponSkins.*.Ivory` and the `KoiRim*` parts to SmoothPlastic (data only).
- **WeaponIcon owner (via lead):** no change needed. WeaponIcon clones the templates itself, so the HUD, kill
  feed and Sketch icons stay unskinned and Sketch-safe. Optional later: a skin argument that calls
  `SkinLook.apply` before `sketch`.
- **D:** `Grip.Muzzle` is off the barrel tip by 0.26–0.37 studs (see above). Use the tip if test shots must
  leave the barrel exactly. Display puppets get skins for free (`Skin = skinId`). The Item Only view gets them
  from `WeaponModels.clone(itemId, skinId)`.
- **UIKit counts:** unaffected (no screens or remotes added).
