# Koi Crate build: contract addendum (2026-10-12)

The user approved PLAN.md §14 ("implement the Koi Crate in the game") with every recommendation (K1–K7). Everything
in `CONTRACT.md` and `AGENT_RULES.md` still applies. **Gun models come later.** The 12 Koi skins get placeholder
looks like the other 36.

## Done by the lead (live)

- **`Shared.Config.CrateConfig`** (3177756399 → **470645144**):
  - every crate has a `Style` (`"Default"`, or `"Koi"` for the new crate);
  - new crate `KoiCrate`: DisplayName "Koi Crate", Accent #FF3B3B, Value 5000 (duplicate refund 2500);
  - odds C35 / U30 / R18 / E11 / L6, with the 12 Koi Garden skins (ids like `InkAK_KoiPond`, `InkBurstRifle_DragonGate`, `InkPistol_RiverStone`);
  - `CrateConfig.List` now has 4 crates and `Skins` has 48. ItemCatalog builds its crate skins from CrateConfig, so it lists 48 crate skins (50 skins in all).
- **`Shared.Crates.CrateMath`** (627312598 → **2034482895**). Everything takes an optional `crateId` and behaves exactly as before without one:
  - **New functions:**
    - `styleOf(crateId)`;
    - `scaleOf(crateId, count)`: 0.78 / 0.62 (2–3) / 0.55 (4+) for Koi, 1 otherwise;
    - `footprint(crateId, count)`, in studs across;
    - `CrateMath.Koi`, the Koi timing table.
  - **`times(count, best, crateId)`** has Koi timings and new fields:
    - `Unlock`: the latch flips. It equals `Open` for Default crates;
    - `Slam`: the lid shuts. Nil for Default;
    - `Sink`: the crate sinks. Nil for Default.

    The full order is Drops → Falls → Lands → Charge → Thumps → Unlock → Open → Reveal → Collect → Slam → Sink → End.
  - `duration(count, best, crateId)`.
  - `layout(count, crateId)`: Koi slots are 0.9× for a single crate and 1.35× for groups.
- **`ReplicatedStorage.CrateModels.KoiCrate`**: the user's model rebuilt from its mesh and texture ids.
  - Model pivot at the body's bottom centre; front (latch side) = −Z.
  - Attributes: `Style = "Koi"`, `Size = 8.26`, `Accent`.
  - **`Body`** MeshPart (PrimaryPart). Its `RevealAt` attachment is at (0, 2.2, 0.05) and holds a `GlowLight` PointLight (Brightness 0).
  - **`Lid`** MeshPart. **`Lid:GetPivot()` is the hinge**, at model (0, 1.934, 1.768) (PivotOffset). The lid opens with
    `hinge * CFrame.Angles(angle, 0, 0) * restOffset`, where a **positive angle swings the top back**, up to about 1.85 rad (106°).
  - **`Latch`** MeshPart. **`Latch:GetPivot()` is its hinge**, at model (0, 0.928, −1.572). A **negative angle flips it
    forward and down**, to about −1.95 rad.
  - **`Seam`** Part (Neon, Transparency 1) just under the lid line: the light leak.
  - Every part is Anchored with CanCollide / CanQuery / CanTouch off, Massless and collision group `InkwaveVisual`.
  - Clone it; never edit the template.

## Helpers

| Helper | Owns |
|---|---|
| **KA** (data, server, specs) | 12 new `ReplicatedStorage.WeaponSkins.<SkinId>` looks (re-run `build/A/build_weapon_skins.lua`). The pinned-spec updates: `Data/ItemCatalog` (now 50 skins), `Weapons/SkinLook` (2 + 48), `Crates/CrateConfig` (4 crates, Koi style). `CrateService.CrateCore` (busy lock and late-join replay: `CrateMath.duration(count, best, crateId)`) and `CratePlacement` (`CrateMath.layout(count, crateId)`; the minimum gap comes from `CrateMath.footprint`). Admin command headers and `Crates/CrateAdmin` pins (the choices come from CrateConfig.List). Specs `Crates/CrateService*` and `Crates/CratePlacement*` cases for Koi |
| **KC** (client) | `Client.Crates.Styles` (new Folder) holding `Koi`: the whole Koi opening (port of `reference/skin_crates/preview/src/koiSession.js`). In `CrateShow`, a dispatch: a crate whose `CrateMath.styleOf` is "Koi" is posed and FX'd by `Styles.Koi`, and the Default path stays byte-for-byte the same in behaviour. `CrateModels`: clone and scale the Koi template (`CrateMath.scaleOf`; the template's `Size` attribute is 8.26). `DevTools.CratePreview` gains KoiCrate. Specs `Crates/CrateShow*` for Koi |

The lead integrates, runs the full suite and does the lobby playtest. The Titles session uses the same Studio, so
never start or stop play.
