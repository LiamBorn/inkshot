# feedborder: kill feed colours + incoming-damage goo (2026-10-16)

Session **hudnew-feedborder** of the GameplayHUDNew parallel build (`../CONTRACT.md`). Scope: `MatchHud.Screens.GameplayScreen`
and two new child modules, plus the feed / border parts of `Tests.Hud.HudScreens.spec` and `Tests.Hud.HudPolish.spec`.
Plan: `../../PLAN.md` §7 ("Incoming-damage border", "Kill feed"), D25, D26; motion from `../../preview/src/hud.js`.
Edit mode only; no playtest (the lead runs them).

## Checksums (`(h*31+byte) mod 2^32`)

| Script | Before | After |
|---|---|---|
| `…MatchHud.Screens.GameplayScreen` | 212107 / 1259179625 | **220596 / 3622858290** |
| `…GameplayScreen.FeedLook` (new ModuleScript) | – | **12272 / 1280727841** |
| `…GameplayScreen.HitInk` (new ModuleScript) | – | **28501 / 1207056114** |
| `ServerStorage.Tests.Hud.HudScreens.spec` | 109791 / 2176089655 | **119812 / 1033635584** |
| `ServerStorage.Tests.Hud.HudPolish.spec` | 57753 / 968160455 | **67455 / 1648279615** |
| `ServerStorage.Tests.Hud.HudRedesignAim.spec` (border case only, after the lead's full suite) | 29249 / 2656890835 | **30240 / 2507334992** |

All five were pushed with `ScriptEditorService:UpdateSourceAsync` after checking that the live source still matched the
pull, and were re-read afterwards.

Local copies: `before/` (as pulled), `after/` (as pushed), `new/` (working copies, specs included).

## What changed

### Kill feed colours (D25): `GameplayScreen.FeedLook`
- Every row that isn't about the viewer, teammates' splats included, keeps the template's **dark pill** (names in team inks,
  white edge at 50 %).
- **The viewer's splat** is a **gold pill**:
  - gradient #ffe36b → #ffb31a, opaque;
  - dark names (#1d1230) with no outline and no dark shadow copy;
  - the gun's white sketch tinted dark (`WeaponIcon.SetTint`);
  - a #fff6c4 edge (Outline's stroke) and a soft gold glow (the row's UIShadow: gold, 35 %, blur 16 design px through UiScale's
    `Base*` attributes).
- **The viewer splatted** (by anyone, or by the sea) is a **red pill**: #ff5d67 → #d41f35, white names that keep their
  outline, a #ffd2d6 edge and a soft red glow.
- Gold and red rows **pop ×1.08** 0.2 s after they arrive (UIScale `FeedPop`, real time).
- Everything is built at runtime on the row's own UIGradient / Outline stroke / UIShadow / name labels: no new art. Each row
  clone captures the template look (`FeedLook.capture`) and gets it back when it is reused for a normal row.
- It replaces the yellow outline on the viewer's rows. That outline was on for splat, splatted *or assisted*; assists are
  now normal rows, as D25 says.
- UiScreens fades record and give back UIStroke / UIShadow transparencies, so `_stepFeedLooks` re-writes the edge and the
  glow whenever no fade runs.
- **On a `Layout = "GameplayHUDNew"` screen the feed keeps 5 rows for 8 s** (plan §7, M19). Other layouts keep what they
  had: 4 rows on Redesign screens, else 5, for FeedModel's 6 s. The live Redesign feed was 4 rows, not the "up to 5" the
  plan calls live; the new layout follows the plan.
- The feed's position stays the template's (the lead moved it under the pink roster).

### Incoming-damage goo (D26): `GameplayScreen.HitInk`
The live in-ink border is unchanged (lands ×1.3 → ×1, fades out growing to ×1.05, tinted the enemy's ink, faded per
picture). New on top of it:
- **Hit goo.** `GameplayScreen:OnDamaged(attackerId, source, amount, now)`, called by MatchHud from DamageTaken:
  - the angle is the damage arcs' own: `DamageArcModel.screenAngle` from the camera and the viewer's character (else the
    camera position);
  - a runtime copy of the border (`Screen.HitInkBorder`, drawn over it) in the shooter's ink (`Store:InkColor`), masked to
    the edge facing the shooter;
  - timing: in 0.06 s at ×1.12 → ×1, held 0.1 s, gone over 0.6 s; opacity 55 % + damage / 90;
  - 8 ink droplets fly in from that edge;
  - in enemy ink the border squeezes in (×0.97 punch);
  - no attacker (self / environment), the map open, or no camera: nothing.
- **The mask.** It is the preview's soft ellipse (1150 × 900 design px around the edge point, opaque to 34 %, gone at
  76 %), drawn as one axis-aligned UIGradient (`HitMask`, 6 stops) per tile / shine.
  - Each ramp runs along the axis where the mask changes most, through the tile's point nearest the hit.
  - That keeps it continuous across tiles. It spills a little wider than the preview along the neighbouring edges (about
    40 % on the top / bottom goo near a side hit).
  - There is no CanvasGroup (a full-screen one is a big render target on phones).
- **Dropping ink.**
  - In enemy ink, a drop stretches off a drip tip about every 0.3 s and falls (gravity 2400 px/s², gone after ~1.1 s).
  - A hit sends 3–6 more (3 + damage / 25): they run down the left / right goo, drop from the 4 top drips nearest the hit,
    or fall off the bottom goo. Batches at most every 0.25 s, so fast guns don't flood it.
  - Drops are teardrops in the ink, darker at the bottom, with a white gloss dot. They come from a pool of at most 28
    frames (`Screen.InkDrops`).
- **Drips and breathing.**
  - The live `EnemyInkBorder` has its drips cut out (DripsCut).
  - With an `EnemyInkBorder.Drips` frame (a copy of `SplattedScreen.Screen.Border.Drips`), the drips ooze ×1 → ×1.45 → ×1
    over 2.6 s and the drops leave their tips.
  - Without one, the drops leave the goo's inner edge at the 9 drip places. These were measured from the live tile art with
    `EditableImage` (`HitInk.FallbackDrips`).
  - The Redesign border also breathes ±0.6 % while you stand in the ink.
- **Reduced motion:** no drops, droplets, squeeze, breathing, ooze or landing; the hit goo fades in place.
- **Map open:** nothing shows, and live drops are cleared.
- **Safety:** `hitCall` drops HitInk on its first error (the border goes on as before), so the screen never errors through
  it. `HitInk.new` runs inside a pcall.
- Reset clears it; Destroy removes the copy and the layer.

### GameplayScreen hooks (small)
- Requires `FeedLook` / `HitInk` (170 of 200 top-level locals).
- `FeedRow` gets `Look`, `LookAt`, `LookMine` and `LookBase`.
- `drawRow` applies the look first, then names, gun tint and pictogram colours; the old outline lines are gone.
- `_layoutFeed` sets the pop time.
- The `_feed` queue is gated by Layout.
- `_aimBorder` multiplies in `_hitPulse`; the classic `_stepEnemyBorder` uses `_hitSqueeze`.
- New `_stepFeedLooks`, `_stepHitInk` and `OnDamaged`.
- `Reset` / `Destroy` call HitInk.
- `Inspect` adds `FeedLooks` and `HitInk`.

## Template names relied on
- `Screen.KillFeed` with `Kill1` and `Kill2`. Inside a row: `UIGradient`, `UIShadow`, `Shine`, `Killer` / `Victim`
  (each `Text` + `Shadow`, with a UIStroke on `Text`), `Weapon` and `Outline` (UIStroke). `FeedStyle = "Polishing2"`.
- `Screen.EnemyInkBorder`: `Tile*` ImageLabels with `Shine` children (`NoTint`); optional `Drips` (DripNN / DripNNShine).
- The lead confirmed the new template (`Drafts.GameplayHUDScreen_HUDNew`) keeps KillFeed and EnemyInkBorder as they are.
- The land ×1.3 / fade ×1.05 border and the breathing are the **Redesign** path (`Redesign = true` on the ScreenGui).
  Without it the classic path runs: it breathes on its own and gets the squeeze only.

## Needed from the lead (MatchHud, not my file)
Sent by message on 2026-10-16. Add to `MatchHud._onEvent`'s "DamageTaken" branch, after the `arcs:OnDamage` block:
```lua
		-- (2026-10-16, GameplayHUDNew D26) the enemy-ink goo splashes in on the edge facing the shooter (GameplayScreen)
		local gameplay = screens.Gameplay
		if gameplay ~= nil and source ~= nil and taken.Amount > 0 and type((gameplay :: any).OnDamaged) == "function" then
			local ok, err = pcall((gameplay :: any).OnDamaged, gameplay, attacker, source :: Vector3, taken.Amount, now)
			if not ok then
				warn("[MatchHud] GameplayScreen:OnDamaged error: " .. tostring(err))
			end
		end
```
Without it the hit goo, the hit drops and the squeeze never show. The in-ink drops and breathing still do. Optional: a
`Drips` copy inside the new template's `EnemyInkBorder` (see above).

## Rollback
- Switches (attributes, read live; on the template, or on a running clone):
  - `Screen.KillFeed.FeedColors = false`: the 2026-10-08 feed;
  - `Screen.EnemyInkBorder.HitGoo = false`: no hit goo, droplets or squeeze;
  - `Screen.EnemyInkBorder.InkDrops = false`: no drops, ooze or breathing.
- Code: `rollback.lua`. It puts back `before/GameplayScreen.lua` and the two specs and removes the two children, after
  checking the live checksum is this build's.

## Specs
Specs ran filtered, on the V1 template the specs bind (`HudV1Template` → `Drafts.GameplayHUDScreen_PreGameplayNew`).
Results: see "Spec results" below.

- HudScreens, changed: "(2026-10-08) draws GameplayPolishing2.0 feed pills…" now uses a teammate's splats (P3). It checks
  `FeedLooks = Normal` and the white 50 % edge instead of the yellow outline.
- HudScreens, new:
  - "(2026-10-16) the viewer's splat is a gold pill, the viewer splatted a red one; every other row the dark pill". It
    covers `kindOf`, the pop curve, the gradient stops, names, outlines and shadows, edge, glow, gun tint, the pops
    settling, rows reused as dark pills after a Reset, and `FeedColors = false`.
  - "(2026-10-16) on a GameplayHUDNew layout the feed keeps 5 pills for 8 s; other layouts keep theirs".
- HudPolish, new:
  - "(2026-10-16) splashes the goo in on the edge facing the shooter, in their ink, stronger for bigger hits". It covers
    the side for 4 directions from the camera, alpha 0.85 at 27 damage and 1 at 120, the mask (lit < all, the far tile
    hidden), the tint and white shines, no attacker / map open, `HitGoo = false`, and Destroy cleaning up.
  - "(2026-10-16) drops ink off the border in enemy ink and on hits; reduced motion, the map and InkDrops = false stop
    it". It covers the pure curves, `hitDrops` placement, about 3 drops/s in ink, a hit's drops + droplets, map open,
    reduced motion and `InkDrops = false`.
- HudOverlays: untouched (its DamageArcs parts don't involve the feed or the border).

### Spec results (2026-10-16, Edit mode, FreshRequire, filtered)

| Filter | Passed | Failed |
|---|---|---|
| `Hud/HudScreens > GameplayScreen` | 18 | 1 |
| `Hud/HudPolish` | 22 | 0 |
| `Hud/HudOverlays` | 11 | 0 |

- **The one HudScreens failure is not about the feed or the border.** "(2026-10-08) lists every gun on the plate…"
  (`:1349`) waits 0.4 s for a TweenService slide. It passes when run on its own (1 / 0), and it passed in the first run
  with this build live. It is the known tween flake when Studio isn't drawing or is busy.
- The first run, before the spec update, failed only on the old yellow-outline check, which D25 replaces.

## Follow-up: HudRedesignAim border case (after the lead's full suite, 5968 / 3)
- **Failure:** the lead's run failed `Hud/HudRedesignAim.spec:250`, "lands the enemy-ink border from the edges (x1.3 ->
  x1), holds it still, and lets it dry out": expected 1.2290065, got 1.2359434.
- **Cause:** the new breathing. 1.2359 / 1.2290 = 1.0056, which is `HitInk.breath(2.05)`. The landing curve itself is
  unchanged (`enemyBorderPose`).
- **Why the spec changes, not the motion:** the 2026-10-11 redesign held the border still, but the approved plan (§7, the
  enemy-ink row) says it breathes ±0.6 %.
- **The update** (only that case):
  - expected sizes are the pose × `HitInk.breath(now)`;
  - once landed, it only breathes, within ±0.6 % of home;
  - `InkDrops = false` gives back the exact still home size (the 2026-10-11 look);
  - leaving is unchanged (no breath out of the ink).
- **Result:** pushed checksum-first (the live GameplayScreen still 220596 / 3622858290). Re-run on the swapped-in
  GameplayHUDNew template (Edit mode, filtered):

  | Filter | Passed | Failed |
  |---|---|---|
  | `Hud/HudRedesignAim` | 11 | 0 |
  | `Hud/HudScreens > GameplayScreen` | 19 | 0 |
  | `Hud/HudPolish` | 22 | 0 |
  | `Hud/HudOverlays` | 11 | 0 |

## Not verified
- Not seen on screen: Edit mode only, no playtest; the smoke test ran on a script-free copy.
- The gold glow's look at phone sizes, and the mask's spill, still need a look in the lead's playtest.
