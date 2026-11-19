# Skin crates: LIVE in WIP (2026-10-12)

The skin crates are live in the WIP place: lobby-only, opened with admin commands. Contract: `CONTRACT.md`. Per-helper
notes, with before/after copies and checksums:
- `A/CHANGES.md`: catalog, skins, data v8
- `B/CHANGES.md`: server and admin
- `C1/CHANGES.md`: 3D show
- `C2/CHANGES.md`: controller and opener UI

The lead's own files are in `lead/`.

## What's live

| Area | Scripts |
|---|---|
| Shared (lead) | `ReplicatedStorage.Shared.Config.CrateConfig` (3177756399), `ReplicatedStorage.Shared.Crates.CrateMath` (627312598) |
| A | ItemCatalog has 36 crate skins (`Crate` field, out of ShopKeys, `IsCrateSkin`); `ReplicatedStorage.WeaponSkins.<SkinId>` ×36 placeholder looks (`CratePlaceholder = true`); schema v8 (`Crates`, `CrateLog`; `ProfileView.Crates`) |
| B | `Server.Services.CrateService` (+ CrateCore, CrateRoll, CratePlacement), admin `crate` (givecrate), `opencrate` (unbox), `craterig` (forcerarity) |
| C1 | `Client.Crates.CrateShow / CrateFx / CrateModels / CrateReveal`, `ServerStorage.DevTools.CratePreview` |
| C2 | `Client.Controllers.CrateController` (+ CrateOverlay, CrateFeed, CrateLod) |
| Specs | `ServerStorage.Tests.Crates.*` (97 tests); updated pins in Data/ItemCatalog, Migrations, ProfileSchema, Shop, RecentMatches, Weapons/SkinLook |

## Lead fixes after the playtest

`CrateReveal` 3288917665 → 135846816, `CrateShow` 521337407 → 2179912448. Copies are in `lead/before` and `lead/after`.
- **Cards always on top:** reveal cards had `AlwaysOnTop = true` and never showed in a capture. They are now `false`, so walls hide them like titles; with `false` they show in captures.
- **Overlapping cards:** cards overlapped when 2–4 crates sat close together.
  - Card width is now 8.4 for one crate, 5.4 for 2–4 and 5.2 for 5+.
  - Every second card (by drop index) sits 1.5 studs higher.
- The cards are checked only by their properties so far. The fix itself still needs a look in a playtest.

## Verification

- **Specs:** Crates/ 97 passed, 0 failed, 0 skipped (also after the fixes).
- **Full suite:** 4827 passed, 1 failed, 92 skipped. The only failure is Maps/TidewaterPlaza "TestingMap validates", which failed in earlier runs too and isn't crate code.
- **Boot** (in the Titles session's playtest and in this one):
  - CrateService and CrateController are in the boot lists;
  - 41 admin commands registered;
  - the Studio profile migrated from v7 to v8;
  - no `[Crates]` errors.
- **Live lobby playtest (2026-10-12, Studio, single player, CrateService DevBridge):**
  - **Give:** Give 10 CosmicVault + 3 StreetPaint worked.
  - **Opened:**
    - 1 StreetPaint (rigged Epic): the crate fell onto the lobby plate in front of the walker, then charged;
    - **10 CosmicVault:** two arcs on the plate, opened together. Beams, confetti, the skinned guns spinning, the LEGENDARY! slam and the "UNBOXED ×10" strip all showed, with 3 duplicates marked +3000;
    - 2 StreetPaint, then 3 and 2 NeonArcade (with duplicate refunds).
  - **Busy lock:** "Your crates are still opening".
  - **Count checks:** "You only have 1 Neon Arcade Crate", and none left.
  - **Deploy mid-show:** the show was removed and the overlay hidden.
  - **Coins:** 7,890 → 18,390, i.e. +9,000 and +1,500 refunds.
  - **Log:** inventory grants and saves logged, no errors.

## Still owed (live)

- **Other players watching:**
  - a real second player watching an opening, including the CrateFeed pill;
  - the late-join replay;
  - LOD at a distance.
- **Untested paths:**
  - the admin commands typed in the `\` bar (the DevBridge path was used; specs cover the commands);
  - the Pedestal fallback (`LobbyPlateConfig.Enabled = false`).
- **Looks:** the card fix in play, and phone-sized strip cards.

## Notes for the user / later

- **Placeholder skin looks:** every crate skin uses one (colours and materials). Each will get its own model and VFX (user decision). Nothing yet swaps a gun model per skin; that hook comes with the first real skin model.
- **RPG skins:** unboxing one also grants the RPG itself, as the bundle path does.
- **`resetdata`** wipes crate skin copies, because it keeps only premium skins.
- **Lobby feed line:** it uses the crate overlay's own pill. LobbyController has no public notice call.

## Rollback

1. Delete `CrateService`, `CrateController`, `Client.Crates`, the three admin commands, `Tests.Crates` and `DevTools.CratePreview`.
2. Optionally restore ItemCatalog, the WeaponSkins folders and the spec pins from `A/before`.

Schema v8 can stay: its fields are inert.

---

# Koi Crate: LIVE in WIP (2026-10-12, later)

The user approved PLAN.md §14 with every recommendation (K1–K7): "implement the Koi Crate in the game". Gun models come
later; the 12 Koi skins have placeholder looks. Contract: `KOI_CONTRACT.md`. Notes: `KA/CHANGES.md` (data, server,
specs) and `KC/CHANGES.md` (client).

## What changed

| Area | Change |
|---|---|
| Lead | `CrateConfig` 3177756399 → 470645144: per-crate `Style`; `KoiCrate` (Value 5000, odds 35/30/18/11/6, 12 Koi Garden skins). `CrateMath` 627312598 → 2034482895: Koi timings, `styleOf`, `scaleOf`, `footprint`, crate-aware `times` / `duration` / `layout`. `ReplicatedStorage.CrateModels.KoiCrate`: the user's model rebuilt from its mesh + texture ids (Body / Lid / Latch; the Lid and Latch pivots are the hinges; anchored, no collisions, InkwaveVisual; plus `Seam`, `RevealAt`, `GlowLight`). `CrateController` 2821036713 → 1663585012: the overlay timing and preview layout pass the crate id |
| KA | 12 new `WeaponSkins` looks (50 in all). `CrateService` / `CrateCore` / `CratePlacement`: Koi duration for the busy lock and late-join replay; Koi layout and spacing. Spec pins: ItemCatalog (50 skins), SkinLook (2 + 48), Crates/* |
| KC | `Client.Crates.Styles.Koi` (new): the whole Koi opening. `CrateShow` dispatches by style (Default unchanged); `CrateModels` handles the Latch and hinges; `DevTools.CratePreview` supports Koi; new spec `Crates/CrateShowKoi` |

## Verification

- **Specs:** Crates/ 117 passed, 0 failed.
- **Full suite:** 4847 passed, 1 failed, 92 skipped. The only failure is the old TestingMap one, which isn't crate code.
- **Live lobby playtest (single player):**
  - **Give:** 10 KoiCrate.
  - **×1 (rigged Legendary):** Dragon Gate granted. A frozen client show on the plate captured:
    - the charge, with the lid cracked and the red leak (`koi/refs/live_koi_charge.jpg`);
    - the reveal: lid swung back, latch down, beam, koi spirits, gun and card (`live_koi_reveal.jpg`).
  - **×5 (real server opening):** crates at least 5.05 studs apart. Captured: five open chests, guns, the results strip with 2 × +2500 refunds, coins +5000 (`live_koi_x5.jpg`).
  - **Busy lock** works.
  - **Logs:** no warnings or errors (bot Movement.Flight lines excluded).
- **Not seen live:**
  - the Trails in motion (Edit captures don't draw Trails);
  - a second player watching;
  - the slam and sink in real time (they were only seen in Edit-mode captures by KC);
  - phone sizes.

---

# Crate opening VFX v2: the game's ink (2026-10-12, later)

The crate shows now draw every effect with the game's own ink VFX (ShotVfx): the Super Jump marker / flight / landing,
dive ripples on the thumps, a two-ink goo fountain on the open, rarity geysers, goo fireworks for Legendary+, and the
squid-dive melt. The old neon rings, ribbons, sparkles and confetti are gone. The full record is in
`../vfx_v2/CHANGES.md`. Rollback: `INK_FX = false` in CrateController.
