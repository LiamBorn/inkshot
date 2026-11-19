# Koi Crate build, helper KA (data, server, specs), 2026-10-12

WIP place, Edit mode. This folder holds:
- `before/`: the live sources right before my edits;
- `after/`: the live sources after (the checksums below match these files);
- `pull/`: read-only pulls of the live scripts at the start (CrateConfig, CrateMath, the other specs);
- `build_weapon_skins.lua`: helper A's builder, copied here unchanged and re-run.

Checksum = (h*31+byte) mod 2^32. Every "before" equalled helper A's / B's recorded "after", so nothing had changed under them.

## Looks (instances)

`build_weapon_skins.lua` re-run. It touches only folders with `CratePlaceholder = true`, and `InkAK_Koi` / `InkPistol_Koi` were kept.
- Result: 48 crate looks (created 12, refreshed 36, authored kept 0); problems: none.
- `ReplicatedStorage.WeaponSkins` now has 50 folders.

## Scripts

| Script | Before | After | What |
|---|---|---|---|
| `Server.Services.CrateService` | 1219638615 | 2759541980 | `place(player, count, crateId)` → `CratePlacement.place(..., crateId)` |
| `CrateService.CrateCore` | 2166148997 | 2775978560 | `Deps.Place(player, count, crateId)`; `dropOrder(count, crateId)`; busy lock + late-join `EndAt` = `StartAt + CrateMath.duration(count, best, crateId)`; header. Payload unchanged |
| `CrateService.CratePlacement` | 2096809461 | 2953052322 | details below the table |
| `AdminService.Commands.crate` | 3717996151 | 1187295974 | header only (KoiCrate in the choice list) |
| `AdminService.Commands.opencrate` | 2028780023 | 1138111440 | header only |
| `Tests.Crates.CrateConfig.spec` | 2552998473 | 2299185423 | details below the table |
| `Tests.Crates.CratePlacement.spec` | 3866781448 | 3204011244 | +5 Koi tests, listed below the table |
| `Tests.Crates.CrateService.spec` | 2694314935 | 1344040159 | details below the table |
| `Tests.Crates.CrateAdmin.spec` | 1756857164 | 2268361435 | Choices = 4 ids, KoiCrate last; `crate` → "Gave 3 × Koi Crate…"; `opencrate KoiCrate` summary with "+2,500 coins" |
| `Tests.Data.ItemCatalog.spec` | 1860866037 | 3865397825 | +12 Koi rows (SortOrder 161–172, `KoiCrate = 4`); CATALOG_KEYS 45 → 57; 50 skins pinned |
| `Tests.Weapons.SkinLook.spec` | 2178226153 | 1717209427 | header; `#CrateConfig.Skins == 48` (2 + 48) |

### CratePlacement

- **Signature:** `place(origin, yaw, count, world, crateId?)` uses `CrateMath.layout(count, crateId)` and `dropOrder(count, crateId)`.
- **New functions:**
  - `minGap(crateId, count)` = max(MinGap 3.5, footprint + GapMargin 0.3);
  - `minOpener(crateId, count)` = max(MinOpener 3.5, footprint / 2 + OpenerRoom 1.5);
  - `boxOf(crateId, count)` = the `Blocked` box, footprint + 0.8 across, never smaller than `Footprint`.
- `World.Blocked(point, box?)`.
- **Default crates are unchanged:** gap 3.5 whenever there are two or more crates, opener 3.5, box `Footprint`.
- **Koi crates:**

  | Crates | Gap | Opener |
  |---|---|---|
  | 1 | 6.74 | 4.72 |
  | 2–3 | 5.42 | 4.06 |
  | 4+ | 4.84 | 3.77 |

### CrateConfig.spec

- 4 crates, in order;
- KoiCrate Value 5000, refund 2500;
- `Style`: "Koi" for KoiCrate, "Default" for the other three;
- Accent `ff3b3b`;
- Koi odds C35 / U30 / R18 / E11 / L6, skins per tier 4 / 3 / 2 / 1 / 2, no Mythic;
- 48 skins.

### CratePlacement.spec: the 5 new Koi tests

- Default crates unchanged: the constants, and `place` gives the same result with or without a crate id.
- Koi spacing is at least footprint + margin.
- An open floor keeps the Koi layout for 1–10 crates.
- The edge and a pillar pull Koi crates in: the gaps hold and `Blocked` gets the Koi box.
- On the real plate: 1, 2, 4 and 10 Koi crates at the 5 spots, plus the ledge.

### CrateService.spec

- `after()` and the fake `Place` take the crate id.
- New Koi tests:
  - opening KoiCrate (Koi skins, `PlaceCalls`, Koi layout `Pos`, "You only have 1 Koi Crate");
  - busy lock and replay still running after the Default length, ending at the Koi length;
  - the Default lock is unchanged;
  - a duplicate refunds 2500, Currency +5000, the feed fires.

## Measured

- **Koi show length:** about 1.3–1.6 s longer than Default. For 1 crate it is 8.93 s against 7.60 s; for 10 crates, 10.01 s against 8.41 s.
- **Real plate:** every Koi case fits.
  - The worst is 10 crates at the edge, at 17.8 ms.
  - With 10 crates on the ledge, crates 5–10 drop to the floor below, as Default crates do.

## Specs run (Edit mode, filters)

- Crates/: 110 passed, 0 failed, 0 skipped.
- Data/: 274 passed, 0 failed, 2 skipped.
- Weapons/SkinLook: 9 passed, 0 failed.
- Admin/: 377 passed, 0 failed, 1 skipped.

Before my changes the same filters had 3 / 3 / 1 failures, all in the pins listed above. No other spec in Lobby/, Menus/ or Titles/ pins a crate or skin count.

## For the lead / KC (not mine to change)

These client calls still have no `crateId`, so a Koi show there uses the Default timings and layout:
- `CrateController:810`: `CrateMath.times(#items, best)`, which sets the overlay and strip timing;
- `CrateController:1290/1292`: `layout` / `dropOrder` in the preview payload;
- `CrateShow:318/674` and `DevTools.CratePreview:149/151`. These belong to KC.

`dropOrder` is the same for Koi, because its layout is the Default one scaled.

## Not done / live checks

No playtest (rule). Not yet seen live:
- the busy message during a real Koi show;
- the late-join replay;
- placement with a real walker.
