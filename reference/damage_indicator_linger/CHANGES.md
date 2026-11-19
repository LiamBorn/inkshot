# Damage indicator stays on screen (WIP place, 2026-10-08)

User request: "Have the incoming damage indicator stay on your screen and depending on where your camera goes the
damage indicator will continue to point to the direction of where the damage came from or coming from."

## Before

The arrow (`IncomingShot.Indicator`, drawn by `MatchHud.Screens.DamageArcs`) already turned with the camera every
frame and followed the attacker. But it faded out **0.9–1.3 s after the latest hit** (+0.55 s fade), so a turn of
the camera usually came too late to see it re-point.

## Now

| Phase (after the latest hit from that source) | Arrow |
|---|---|
| 0 → hold (0.75 s + 0.55 s × intensity) | full strength, as before (a hit pops it) |
| hold → hold + 0.5 s (`Settle`) | eases down to 80 % strength (`LingerAlpha`) |
| until **6 s** (`Linger`) | **stays on screen** at 80 %, turning with the camera toward the source |
| 6 s → 6.55 s (`Fade`) | fades out |
| the attacker is splatted (`End`) | fades out over 0.35 s (`GoneFade`): no threat any more |
| a new hit from that source | back to full strength, the timer starts again |

- **Pointing, every frame, from the camera** (`DamageArcModel.screenAngle`, unchanged): wherever the camera turns,
  the arrow keeps pointing at the source relative to the view.
- **Where it points:**
  - **"coming from":** for 2 s after their latest hit (`Track`), the arrow follows the attacker's live position
    (their puppet's Chest attachment).
  - **"came from":** after that, it points at the attacker's last-known spot. A lingering arrow doesn't trail an enemy
    who stopped shooting and swam off, so it isn't a wall hack.
  - Splash damage with no attacker (a grenade's spot, etc.): it points at the hit's source, the whole time.
- **Splatted:** your own splat clears all arrows, as before (`MatchHud` `arcs:Clear()`).
- **Map open:** the stage map still hides them.
- **Max:** 6 arrows (one per source); the one closest to fading makes room.

## Scripts

| Script | Before | After |
|---|---|---|
| `MatchHud.Models.DamageArcModel` | 2237750689 | 790706879 |
| `MatchHud.Screens.DamageArcs` | 2694182656 | 1440824670 |
| `MatchHud` | 1306480297 | 2634153568 |
| `Tests.Hud.HudOverlays.spec` | 4209371764 | 1675565267 |
| `Tests.Hud.HudPolish.spec` | 2348626889 | 1658960919 |

- **`DamageArcModel`:**
  - new `Linger` 6, `LingerAlpha` 0.8, `Settle` 0.5, `GoneFade` 0.35, `Track` 2;
  - `lingerOf(arc)`, `tracking(arc, now)`;
  - `:End(attackerId, now)` (sets the arc's `EndedAt`);
  - `alpha` gets the settle, linger and `EndedAt` fade;
  - the arc's removal time is linger + fade (or `EndedAt` + `GoneFade`);
  - a new hit clears `EndedAt`.
- **`DamageArcs`:**
  - `frame.Alive(id)`: `false` calls `model:End`;
  - the source follows `Locate` only while `DamageArcModel.tracking`;
  - `Inspect().Arcs` rows add `Since`, `Tracking` and `Ended`.
- **`MatchHud`:** passes `Alive` (the store's `entry.Alive` of the attacker; nil for an unknown id) to `arcs:Step`,
  in live matches only.
- **Specs:**
  - `HudOverlays`: the timeline test is rewritten (hold → settle → linger → fade, refresh), plus a new
    Track/End test.
  - `HudPolish`: a new test, "stays on screen after the hits and keeps pointing at the source as the camera
    turns". It covers following, freezing at the last-known spot, the camera turning at 4 s, the attacker splatted
    and the splash's arrow ending.

Local: `code/received` (before), `code/new` (after), `code/*.patch`, `code/push.lua` (checksum-guarded; serve
`code/new` on port 8794 first).

## Tuning

All in `DamageArcModel`: `Linger` (how long it stays), `LingerAlpha` (how strong it stays), `Track` (how long it
follows a moving attacker).

## Verified

- **Push:** `code/push.lua`'s logic in Edit mode. All five scripts were on their baselines and now read the new
  checksums above.
- **Tests:** Hud filter **191 passed, 0 failed, 3 skipped** (189 before + the 2 new tests).
- **Live check (second playtest, bot round):**
  - **Setup:** the first try was stopped from outside. Scripted walking didn't work (the movement driver ignores
    `Humanoid:MoveTo` and root moves), so a temporary non-Archivable server Script called the real
    `DamageService:ApplyDamage` on the player from two enemy bots: c8 hit 40 at 0 s and 20 at ~0.9 s, c6 hit 30 at 0 s.
    At ~6 s it called `DamageService:Kill(c6)`. A client `BindToRenderStep` (Camera + 1) turned the camera 180° to
    the right between 3 s and 5 s. `Inspect().Arcs` was logged every 0.25 s, with each bot's live screen angle.
  - **Hits:** both arrows appeared in the bots' ink, pointing at them: arrow −42° vs bot −40°, −32° vs −33°.
  - **Tracking:** while `Tracking`, the arrows followed the moving bots (−36 / −35, −41 / −41). Tracking ended 2 s
    after each bot's latest hit.
  - **Camera turn:** both arrows turned exactly with it: c8 −38° → −218° (= 142°), c6 −29° → −209° (= 151°). The bots
    had moved a little since their last shots (live 139–150° and 138°), so the arrows point at where the shots came
    from.
  - **Linger:** transparency 0.29–0.35 at the hits, then 0.43 / 0.48 while lingering. Both were still on screen
    5–6 s after the hits (the old arrows were gone after ~1.5 s).
  - **Attacker splatted:** c6's arrow showed `Ended` at once (transparency 0.83) and was gone 0.25 s later.
  - **Timeout:** c8's arrow started fading 6.0 s after its latest hit (0.50, 0.78) and was gone by 6.6 s.
  - **Clean-up:** the temporary Script was removed and the playtest stopped. Damage only touched the Studio match
    (the player was not splatted, HP 110, then regenerated).
