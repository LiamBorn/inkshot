# Koi Crate build: helper KC (client), 2026-10-12

This is the Koi Crate's own opening on the client. It ports `preview/src/koiSession.js`, the design the user approved,
following `KOI_CONTRACT.md` and PLAN §14. Port 8878. `after/` holds the exact live sources and `before/` the sources
they replaced. The checksum is (h*31+byte) mod 2^32 (`checksum.py`).

## Scripts (WIP place)

| Script | Before | After |
|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Crates.Styles` (Folder) | new | |
| `Client.Crates.Styles.Koi` | new | **3411313269** (`after/Styles.Koi.lua`) |
| `Client.Crates.CrateShow` | 2179912448 | **1337681688** |
| `Client.Crates.CrateModels` | 2604979160 | **3268514175** |
| `ServerStorage.DevTools.CratePreview` | 1206277014 | **762909156** |
| `ServerStorage.Tests.Crates.CrateShow.spec` | 3428295512 | **365147677** |
| `ServerStorage.Tests.Crates.CrateShowKoi.spec` | new | **1855053800** |

Untouched: CrateFx, CrateReveal, CrateConfig, CrateMath, the KoiCrate template, CrateController and the server code.

## What changed

- **CrateShow.** A crate whose `CrateMath.styleOf` is not "Default" is handed to `Styles.<Style>.build(ctx)`.
  - The style module is looked up lazily and protected. A missing or broken style warns once and plays the Default opening.
  - A styled crate gets `CrateMath.times(count, best, CrateId)`, and Pedestal shows use `CrateMath.layout(count, CrateId)`.
  - The handle (`Step` / `Stop` / `IsDone` / `GetState` / `Shake` / `Times`), the one-shots, the BulkMoveTo list and the cleanup stay in CrateShow.
  - For Koi, `GetState` crates also carry `LidAngle`, `LatchAngle` and `Sink`; `Melt` = Sink; `LidOff` = lid > 1 rad.
  - Koi phases: Drop / Settle / Charge / Unlock / Reveal / Collect / Slam / Sink.
  - Default crates run the same code as before. The only new lines on their path are no-ops: a layout and times without a style, an empty latch list.
- **CrateModels.** A template's optional `Latch` (whose pivot is its hinge) goes to `Crate.Latch`, not to Body.
  - New fields: `LidHinge` / `LatchHinge` (`GetPivot()` relative to the root).
  - A chest with a latch uses its Seam as Inner, so no part is made.
  - Scaling still uses the `Size` attribute (8.26 → `CrateMath.footprint`).
  - Without a Latch, nothing changes.
- **Styles.Koi.** The whole koiSession port. Lid and latch use `root * hinge * CFrame.Angles(a, 0, 0) * rest`, and the Body stays rigid.
  - It reuses CrateFx (rings ×3 for the overlapping ripples, ribbon, splat ×2, bursts, glow, sparkles ×2–3, confetti) and CrateReveal (gun, card, label).
  - Each koi spirit is a Neon ball head + 2 attachments + a tapering Trail (patches in the other koi colour) + a glow BillboardGui.
  - The clone's Seam is inset to 0.9 × 0.84 so the leak never pokes through the end walls; the template is unchanged.
  - The template's GlowLight lights the leak and the open chest (Full only).
  - Lite: crate (seam leak included), Rare+ beam and card only.
- **CratePreview.** Uses `layout` / `dropOrder(count, CrateId)`. The header lists the Koi key moments.
- **CrateShow.spec.** The ×10 ≤ 600 loop skips styled crates; Koi has its own ≤ 650 check.

## Verification

- `Crates/CrateShow`: **19 / 0 / 0** (12 Default + 7 Koi).
- `Crates/`: **117 / 0 / 0**.
- No `[Crates]` warnings.
- Instance counts:

| Show | Instances |
|---|---|
| ×10 Full, mixed tiers | **602** |
| ×10 Full, all Legendary | 700 (over the 650 cap) |
| ×10 Lite | 128 |
| ×1 Legendary | 70 |

- Step time (Edit mode): 0.39 ms average, 1.8 ms worst for ×10 Full.
- Measured: lid 1.851 rad at Open + 0.85, latch −1.950, both 0 after the Slam, thump-3 crack 0.30. Nothing is created after play.
- **Captures:** `captures/` has 14 frames: land, charge, unlock, open, reveal (+ cards), slam and sink, each for ×1 Legendary and ×5 mixed.
  - Trails and BillboardGuis don't draw in Edit mode. The cards are FlatCards copies, and the koi show only as their heads.

## Owed / notes

- **Live lobby playtest:**
  - koi Trails in motion;
  - the GlowLight and Neon leak under the lobby lighting;
  - the card overlap: from the opener's low view, a back-row card can sit behind a front-row card;
  - client step cost.
- An all-Legendary ×10 is 700 instances. If that matters, confetti could share emitters.
- CrateController already uses the crate id for times, EndAt and the Preview layout. No hot file needs changing.

## Rollback

1. Delete `Client.Crates.Styles` and `Tests.Crates.CrateShowKoi.spec`.
2. Restore `before/` for CrateShow, CrateModels, CratePreview and CrateShow.spec. Koi crates then play the Default opening.
