# More coins, gold ground splats, and coins for assists (WIP place, 2026-10-08)

User request:

> When an enemy gets killed add more coins that splat on the ground, and also coins will also be dropped if you
> get an assist. So make sure you include "Assisting" for coins earning

This builds on the 2026-10-07 coin drop (`../coin_drop/CHANGES.md`).

## What changes for the player

**More coins per splat.** Each coin earned now drops two coin pieces (`CoinsPerPiece` 0.5):

| Event | Coins earned (KillRewards) | Pieces dropped |
|---|---|---|
| Splat | 5 | 10 |
| Head-hit splat | 5 + 3 | 16 |
| Assist | 3 | 6 |

- The fountain leaves the body faster: 0.018 s between coins, was 0.03 s.
- Caps: 24 pieces per drop (was 12) and 96 live coins (was 48).
- Dominating isn't counted in the drop. FX doesn't know the streak, so the drop uses the splat + head-hit amount.
  The HUD feed and the payout still pay Dominating.

**Coins splat on the ground.**
- A coin's first landing leaves a gold ink splat flat on the surface, at a random angle, 2.8–3.6 studs across. The
  art is `art/InkCoinSplat.png` (`art/make_splat.py`), uploaded as `rbxassetid://135464562884449`.
- The splat pops in from 25 % with a small overshoot (0.12 s), holds 1.6 s, then fades over 0.9 s.
- Each landing also kicks up 4 gold drops (the new `CoinSplat` recipe and `CoinDroplet` style) and plays a soft
  `SplatSmall` at volume 0.3.
- Every floor impact squashes the coin: up to 1.45× wide and 0.6× tall, springing back over 0.16 s, kept on its
  bottom edge.
- Coins hovering over the sea (no ground) don't splat. At most 60 splats show at once; the oldest go first.

**Coins for assists ("Assisting").**
- **Payout:** `ProgressionConfig.Currency.PerAssist` 0 → **3**.
  - The server already counted assists: `DamageModel` puts every hostile who damaged the victim within
    `Health.AssistWindow` in `AssistIds`, and `MatchMachine` adds them to the `Assists` stat.
  - `Rewards.compute` already paid `Assists × PerAssist`, so the end-of-match coins now include assists.
  - No XP for assists; `Xp.PerAssist` stays 0.
- **HUD:** when you're in a splat's `AssistIds` (not the killer, not the victim), the points feed shows
  **"+3p Assisting"**. It uses the kill row's splash and animation, without bonus rows. A splat after it takes the
  feed back.
- **Coin drop:** the assister also gets a coin burst at the victim: 6 pieces that fly into them like a splat's.

## What changed

| Script | Before | After | Change |
|---|---|---|---|
| `ReplicatedStorage.Shared.Config.ProgressionConfig` | 3494374196 | 70132331 | `Currency.PerAssist = 3` |
| `ReplicatedStorage.Shared.Modes.KillRewards` | 701702982 | 212662395 | See KillRewards below. |
| `UIController.MatchHud` | 1406114322 | 1306480297 | `CombatantEliminated`: `elseif KillRewards.isAssist(event, localId)` → `CombatText:OnAssist(victimId, KillRewards.forAssist(modeId), now)` |
| `MatchHud.Screens.CombatTextScreen` | 4112358020 | 2388117943 | `OnAssist` (feed "+Np Assisting", no bonus rows, same dedupe as `OnKill`); `Inspect().Assists` |
| `Client.Controllers.FXController` | 2520528568 | 3948215672 | See FXController below. |
| `FXController.CoinDrop` | 924832543 | 2648657910 | See CoinDrop below. |
| `ReplicatedStorage.Shared.Config.FXConfig` | 3187577158 | **3061161427** | See FXConfig below. (1158884051 at first; after the playtest `Splat.Size` went from 2.2–3 to 2.8–3.6 studs.) |
| `Tests.AudioFX["CoinDrop.spec"]` | 1997165089 | 3770457352 | Pieces now 2 per coin; tests for splats (one per coin, flat, under the coin, pop/hold/fade, OnLand), squash (helper + a real landing), no splat over the sea, Clear removes splats, CoinSplat recipe. 20 tests. |
| `Tests.Data["KillRewards.spec"]` | 857599665 | 3965269499 | Rates include PerAssist; forAssist; isAssist; "the payout pays the same per assist as the feed shows". 6 tests. |
| `Tests.Data["Rewards.spec"]` | 3394720633 | 3219843833 | The default row's `Assists` 1 → 0 (it paid nothing before, so every hard-coded total stays right); new "pays PerAssist coins per assist, never scaled, no XP line". 27 tests. |
| `Tests.Hud["HudScreens.spec"]` | 2528646201 | 564320764 | "the points feed shows an assist's coins as '+Np Assisting', without bonus rows". |

**KillRewards**
- `rates()` includes `PerAssist`; `Labels.Assist = "Assisting"`.
- `forAssist(modeId?)` returns `{ Assist, Total, Lines }`.
- `isAssist(event, id)`: the id is in `AssistIds` and is neither the killer nor the victim, like MatchMachine's
  count.

**FXController**
- A splat by me drops `KillRewards.forSplat(headshot, 0).Total` coins' worth of pieces.
- An assist by me drops `KillRewards.forAssist().Total` coins' worth. Both drop once per event.
- `onCoinLanded` plays the `CoinSplat` drops and `SplatSmall`.
- `ProgressionConfig` is no longer required here.
- DevBridge `Coins` adds `SpawnHeadshot` and `SpawnAssist`.
- `Play("MuzzleSplash")` / `Play("PaintImpact")`, which the showroom test fire uses, are unchanged.

**CoinDrop**
- First landing → `Splat`: a thin non-collide part with a Decal on its Top face, aligned to the hit normal. It pops
  in, holds and fades. `OnLand(position, normal)` fires for it.
- Every floor impact squashes the coin (`CoinDrop.squash(age)`).
- `GetState().Splats`. `Clear` removes the splats.

**FXConfig**
- `CoinDrop`: `CoinsPerPiece 0.5`, `MaxPieces 24`, `MaxLive 96`, `Launch.Stagger 0.018`, plus the new `Splat`,
  `Squash` and `SplatVolume` settings.
- New style `CoinDroplet` (built-in circle, fixed gold). New recipe `CoinSplat`.

Other sessions were asked first:
- UI tweening (fork 3) owns the HUD / KillRewards work.
- Monetization (weapon showroom) changed Rewards / MatchMachine earlier today.
- Shot VFX may later edit the PaintImpact recipes and FXController's impact path.

All of them said go ahead. `Rewards` and `MatchMachine` themselves are untouched.

**Port mix-up.** My first pull POSTed 16 short-named files to 127.0.0.1:8812, which was the shot-VFX session's
server. I moved them back, and none of that session's files were touched. This task's server is `code/server.py`
on **8827**.

## Re-apply after an InkSync / Rojo overwrite

`code/` holds:
- `*.before.lua`, the Studio sources this started from;
- `new/*.lua`, the results;
- `*.patch`, unified diffs.

`code/push.lua` pushes `code/new` with checksum guards; serve it with `code/server.py`.

## Verified

- **Tests:**
  - CoinDrop 20/20, KillRewards 6/6, Rewards 27/27, AudioFX 109 passed / 0 failed / 1 skipped, HudScreens 22/22.
    HudScreens' score-pop timing test failed once, with Studio throttled, then passed on re-run.
  - **Full suite: 3445 passed, 0 failed, 89 skipped.**
- **Edit-mode preview** (`preview.lua`; Workspace.CoinDropPreview, not Archivable, removed afterwards):
  - `preview_coins_splats.jpg`: 10 coins hovering in a ring around the body, each over its own gold splat.
  - `preview_splats_only.jpg`: the splats alone. The coin billboards hadn't drawn yet in that frame.
  - Decals render on the invisible splat parts.

- **Playtest** (WIP rotation round, Capture the Flag / Team Deathmatch on Test Arena; the other sessions were told
  first, and Studio is back in Edit):
  - `playtest_coin_splats.jpg`: a stream of kill- and assist-sized test drops 26 studs ahead (DevBridge
    `Coins Spawn` / `SpawnAssist`). The coins fountain out and rest on the map, with gold splats under them.
    - On blue ink the splats read clearly. On orange team ink they were faint and small, so they were made bigger
      (2.8–3.6 studs).
  - `playtest_assist_feed.jpg`: the HUD's preview bridge (`Scene Round`, then an `Event CombatantEliminated` with
    the viewer in `AssistIds`). The feed showed **"+3p Assisting"** on the slime splash, with no bonus rows, and the
    HUD logged `coins:+3 assist`.
  - **Real assists and kills from the round itself**, from a client logger on `Remotes.CombatantEliminated`:
    - `victim=2 killer=5 assists=7 (me)` → a coin burst at the victim 0.01 s later; two more assists did the same.
    - My kills (`killer=7`) burst at once.
    - The FeedbackLive splat ("a kill with a hostile bot") dropped exactly 10 pieces (Spawned 200 → 210).
    - As on 2026-10-07, that test's `RunTests` restarts the rotation round, whose Loading clear removed the last
      few coins.
  - After the playtest: AudioFX 109/0/1, KillRewards 6/6, Rewards 27/27.
