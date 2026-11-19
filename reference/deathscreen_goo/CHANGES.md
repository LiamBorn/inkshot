# Death screen: the gooey border tweens like the reference video (WIP place, 2026-10-07)

The user's request:
> Now within the death screen make the gooey border have a tween effect like the video reference try to make it
> as similar if not exact

The video is `~/Desktop/Screen Recording 2026-10-07 at 7.02.31 PM.mov` (7.2 s). Its frames were pulled every 0.5 s,
and every 0.05 s for the opening and the respawn, with `../gameplay_polishing2_live/framegrab.swift`.

## What the reference does, and what we do now

`compare_reference_vs_ours.jpg` sets the reference (top) beside ours (bottom).

| Reference | Ours (`StarterGui.UI.SplattedScreen`, Deathscreen layout) |
|---|---|
| 0.00 s: the screen is covered in the killer's goo. | Covered at once for 0.08 s (`GOO_HOLD`). The old screen first rushed the ink in from the edges for 0.24 s and held it to 0.5 s. |
| 0.05 s: a ragged hole appears, about ⅓ wide. | The hole pops to ⅓ of the frame in 0.05 s (`GOO_POP`). |
| 0.05–0.40 s: the hole grows into the frame, at its biggest around 0.4 s. | It grows to 1.03 × the frame in 0.35 s (ease-out), then settles back to 1 in 0.2 s. |
| 0.6–4.7 s: the drips along the top stretch longer and longer, their drops intact. | The border's own 9 drips hang as drawn. From their `Start` (0.55–0.85 s) they stretch steadily by their `Grow` (149–430 design px) until the respawn. Only the stems lengthen; the drops keep their shape and highlights. |
| The border slowly closes in (the hole about 5 % smaller by the end) and wobbles. | The frame scales 1 → 0.95 by the respawn (ease-in-out), with a ±0.4 % jelly wobble at 1.3 Hz. |
| 4.8 s: the respawn wipe in the player's own ink. | Not changed. The respawn still uses the game's splatter cover (MatchHud's RespawnFlow / InkSplatterScreen). See "Not done". |

**The killer's ink.** The goo, the drips and the flood panels take the killer's ink: the enemy team's ink when nobody
gets the credit (blue for "The sea" in the playtest). The drips' highlights stay white.

## How it's built

### Template (`make_goo.lua`, then `update_goo.lua`; each one undo step)

**Backup.** `StarterGui.UI.Drafts.SplattedScreen_PreGoo` (Enabled = false) is the screen before this change.

**Top tiles.** `Border.TileR0C0`-`R0C2` (tint and Shine) now use the art with the 9 drips cut out below the band:
- `prepare_drips.py` builds it.
- The cut pixels keep their colour at alpha 0, so no dark seam shows when the picture is scaled.
- Each tile has the attribute `DripsCut = true`.
- `PinkImage` still names the original magenta art.

**`Border.Drips`** is new, at ZIndex -1, behind the tiles: the band hides each drip's top, so there's no seam.
- **Pictures.** Each drip is two pictures cut from exactly where it was drawn:
  - `DripNN`: tint, painted with the killer's ink;
  - `DripNNShine`: highlights, `NoTint`, stays white.
- **At rest.** The rebuilt top band equals the original pixel for pixel: max channel difference 0, checked in
  `prepare_drips.py`.
- **Attributes.** Each picture carries:
  - `PixelSize`;
  - `StretchFrom` / `StretchTo`: the stem rows that stretch, 5 rows at the drip's narrowest point;
  - `DH`: design height;
  - **`Grow`**: design px added by the respawn;
  - **`Start`**: seconds after the splat.

  Change `Grow` and `Start` in Studio to tune a drip; keep a drip's tint and Shine at the same values.
- **Scaling.** No aspect constraint: the drips stretch with the screen exactly like the tiles they were cut from, on
  phone, console and PC.
- **Anchors.** All are 0.5, 0.5. A centre-anchored drip moves down by half of what it grows, so its top stays put.
- **Not drips.** Five shallow bulges of the band were left in the tiles: stretched, they turned into wedges.

### Scripts

| Script | Before | After |
|---|---|---|
| `MatchHud.Screens.SplattedScreen` | 3923430146 | 3055104110 |
| `Tests/Hud/SplattedScreen.spec` | 4231074381 | 3228873012 |

Checksums are `(h*31 + byte) mod 2^32`.

**`SplattedScreen`** (MatchHud is `StarterPlayer…Client.Controllers.UIController.MatchHud`):

| Change | What it does |
|---|---|
| `gooScale(t, total)` (new, pure) | The Deathscreen timeline above. `floodScale` (INKWAVE's flood) is unchanged and still drives the parked Group 310 layout. |
| `gooDripLength(t, start, total, grow, length)` (new, pure) | 1 at rest, then steady growth to `1 + grow / length` at the respawn. |
| Drips | Collected from `Border.Drips`: a picture with `Grow` is split into a fixed top, a stretching stem and a fixed drop, like Group 310's drips. The split pieces of a `NoTint` picture stay white. |
| `placeDrip` | Keeps the drip's top in place whatever its anchor. |
| Flood panels | Their soft inner edge shrinks with the Deathscreen frame: `GOO_FEATHER` 0.015 × scale. A fixed 0.035 hazed the inside of the small, opening hole. |

**`SplattedScreen.spec`** (23 tests):
- A new unit test for `gooScale` / `gooDripLength`.
- A new template test: the drips hang as drawn, their Shine stays white, they stretch with their tops fixed, and
  `Inspect().Drip` > 1.5 near the respawn.
- The splat tests now expect the screen covered at 0.05 s (not 0.35 s), and the frame at ≈1 later; its creep leaves
  only a thin feathered rim.
- The tint check moved to 1.35 s; it fades in over 0.3 s.

## Verified

- **Tests:**
  - `Hud`: 166 passed, 0 failed, 3 skipped.
  - Full suite: **3278 passed, 0 failed, 88 skipped**. This run was after the first push; the later update only
    shrank the feather and moved the drips behind the tiles, and `Hud` passed again after it.
- **Studio previews:** the module drove a copy of the template at fixed times.
  - `preview_0_18s.jpg`: the hole opening, with no haze inside it.
  - `preview_4_70s.jpg`: long drips, the frame crept in.
  - The first try showed dark lines across the drip tops. That was clear black pixels bleeding into the scaled cut
    edge. It is fixed by the colour-kept clears plus the drips behind the tiles.
- **Playtest** (rotation round, a death in the sea), `playtest_sea_2_8s.jpg`:
  - the blue enemy-ink border;
  - the drips growing: Drip03's height went from 0.130 → 0.217 → 0.342 of the screen at 0.15 / 1.37 / 2.79 s;
  - "Respawn Now", the TAB hint.
  - The Studio test profile only.

## Not done (say if wanted)

- **The respawn wipe:** done the same evening, see "Respawn transition" below.
- **The cover's gloss:** the reference's full cover has a soft glossy surface. Ours is the flat flood panels in the
  ink's base shade.

## Files here

| File | What |
|---|---|
| `prepare_drips.py` | Finds the drips (band profile opening, deep cores, the neck), cuts them and the tiles, picks the stem rows, sets Grow / Start, and checks rest = original. |
| `drips.json` | The drips. |
| `drips/`, `tiles/` | The pictures. |
| `uploads.json` | The uploaded ids. `uploads_v1_dark_seams.json` is the first upload, now replaced. |
| `preview_rest.png`, `preview_grown.png` | The top band at rest and fully grown. |
| `make_goo.lua` | The template change. It refuses to run twice. A fresh run builds `Border.Drips` at ZIndex -1 with the latest pictures (it reads `uploads.json`). |
| `update_goo.lua` | The second pass on the live screen: the drips go behind the tiles and every picture is re-imaged. |
| `code/patch_goo.py` | The exact-text edits: `received/*.lua` → `*.lua`. |
| `code/*.patch` | The diffs. |
| `code/checksums.json` | Before / after checksums. |
| `code/push.lua` | The guarded push. Serve this folder on port 8806. |

## Roll back

1. **Template.** Delete `StarterGui.UI.SplattedScreen`. Move `Drafts.SplattedScreen_PreGoo` back as `SplattedScreen`
   with Enabled = false (the live screen is shown by UiScreens).
2. **Scripts.** Push `code/SplattedScreen.before.lua` and `code/SplattedScreen.spec.before.lua`.

The old script also runs on the new template, but its drips would only slide out to their drawn length and stop.

---

# Respawn transition like the video (2026-10-07, later)

The user's request: "Do the respawn transition like the video too".

## What the reference does, and what we do now

The reference frames are 4.75–5.70 s, every 0.05 s.

| Reference | Ours (`Client/UI/GooWipe` on the InkSplatterScreen) |
|---|---|
| 4.80 s: the screen flips at once to the player's own ink, with a small soft white glow in the middle. | The cover is instant, in the player's ink. A glow dot 3 % of the width swells to 6 % over 0.35 s while the respawn is awaited. |
| ~4.95–5.35 s: a soft, blobby hole with a glowing white rim opens from the centre. It is about ⅓ of the width halfway, then speeds up until it is past the corners. | After the swap (the respawn is in place under the cover) and at least `Hold` 0.12 s of cover, the hole opens in 0.42 s: steady, then faster (u⁴), until even its narrowest point is past the screen's corners on any aspect ratio. The blob turns slowly (25°/s) and its glow fades as it opens. |
| The cover starts about 0.2 s before the respawn. | `GooWipe.CoverLead` = 0.2 s. RespawnFlow's new `CoverLead` option; the splatter needed 0.5 s to splash in. RESPAWN NOW still covers at the press. |

**Unchanged:**
- The lobby's deploy transition is still the splatter. Only the respawn uses the wipe.
- Reduced motion: the cover fades out instead of opening.

## How it's built

### Template (`respawn/make_wipe.lua`, one undo step)

`StarterGui.UI.InkSplatterScreen.Screen.GooWipe` is new and hidden. It is inside the existing transition screen, so
UI still has 12 screens. It holds:
- `Hole`: white art, 1024², opaque with a soft blob hole of half its size. It is painted with the player's ink
  (`InkTint`).
- `Glow`: the white glow hugging the hole's rim (`NoTint`).

Both are anchored 0.5, 0.5. The template shows the design preview: lime, the hole at 70 % of the width.

The art comes from `respawn/make_wipe_art.py`:
- `wipe_hole.png` = rbxassetid://78753942192806
- `wipe_glow.png` = rbxassetid://122278375493943. This is the narrower glow; the first, wider one,
  106321463556840, hazed the opening view.

The blob is `r(θ) = 0.5·(1 + 0.06 sin(3θ+1.1) + 0.04 sin(5θ+2.3) + 0.025 sin(8θ+0.4))`.

### Scripts

| Script | Before | After |
|---|---|---|
| `Client.UI.GooWipe` | new | 1187486298 |
| `MatchHud.RespawnFlow` | 1909060122 | 2344257600 |
| `UIController.MatchHud` | 3252013158 | 1406114322 |
| `Tests/UIKit/GooWipe.spec` | new | 892712891 |

**`GooWipe`** has the InkSplatter handle's interface: `IsCovered`, `IsDone`, `Release`, `Cancel`, `GetPhase`,
`Covered` / `Done`.
- It draws the Hole and Glow centred, sized in pixels from the screen. Four solid ink panels cover what the picture
  doesn't. They reach 15 % of the picture inside its edge: the picture turns, and a square turned any way still covers
  its inscribed circle. The first version stopped at the edge and left slivers at the turned corners.
- The Glow is white with 20 % of the ink, and it fades as the hole opens.
- It hides the splats while it plays, then restores them.
- It stops a running splatter first (they share the screen).
- `Manual = true` with `:StepAt(t)` is for specs.
- The pure functions are `coverDiameter`, `revealDiameter` and `clearDiameter`.

**`RespawnFlow`:**
- `Options.CoverLead` (a function): the timer cover's lead.
- The default is still `RespawnFlow.CoverLead` 0.5.

**`MatchHud`:** RespawnFlow's `Play` uses GooWipe when the InkSplatterScreen clone has `Screen.GooWipe`, else the
splatter as before. `CoverLead` follows the same choice.

**`GooWipe.spec`** (5 tests):
- the timing;
- the reveal ends past the corners at 16:9, 19.5:9 and 4:3;
- the live template's wipe in the player's ink, with the splats hidden then restored;
- Hold, Cancel and a screen without a wipe;
- RespawnFlow's CoverLead option.

## Verified

- Tests:
  - `UIKit/GooWipe` 5/0;
  - `Hud/DeathFlow` 21/0;
  - `UIKit/InkSplatter` 13/0;
  - `Hud` 166/0/3;
  - full suite after the last change: **3284 passed, 0 failed, 88 skipped**.
- **Playtest** (rotation round, team 2: blue ink; a death in the sea). Client log every frame, times after the
  death:

  | Time | What happened |
  |---|---|
  | +4.78 s | The cover, in the player's blue (`2f5bff`). The dot went 0.032 → 0.060 of the width while the respawn was awaited. |
  | +5.16 s | Alive. |
  | +5.20 s | The swap: the death screen hid under the cover, and the reveal started. |

  The hole went 0.06 → 0.13 → 0.25 → 0.34 → 0.52 → 0.70 → 0.98 → 1.33 of the width. It was gone 0.43 s after the
  swap. The reference is ≈ 0.12 / 0.25 / 0.35 / 0.45 / 0.70 at +0.05 … +0.35 s.
- **Previews** (edit mode, the module stepped by hand on a copy of the template):
  - `respawn/preview_cover.jpg`: the glow dot in lime;
  - `respawn/preview_opening.jpg`: the hole a quarter open, with the narrow glowing rim. The Studio edit view
    behind it was dark at that moment.

## Roll back

1. Delete `InkSplatterScreen.Screen.GooWipe`. MatchHud then falls back to the splatter by itself.
2. To remove the code too, push `respawn/RespawnFlow.before.lua` and `respawn/MatchHud.before.lua`, and delete
   `Client.UI.GooWipe` and `Tests/UIKit/GooWipe.spec`.
