# Splat coin drop (WIP place, 2026-10-07)

User request: gameplay VFX polish, starting with coin dropping. The coin art is the user's gold coin with the
splat emblem. When the player splats an enemy, the coins burst out of the enemy (as in the reference video).
When the player gets close, the coins fly into the character with a VFX trail.

## The reference, measured

The video is 4.3 s at 60 fps (1572×984). Frames were read with AVFoundation (`reference_frames/frames.swift`;
there is no ffmpeg on this Mac). The kill lands at about 1.20 s.

| time after the kill | what happens |
|---|---|
| 0 – 0.15 s | a bright orb with a sparkle star pops at the body's chest |
| 0.2 – 0.4 s | the sparkle burst grows: radial spikes and glow |
| 0.4 – 0.55 s | the pickups shoot out of it in arcs, like a fountain, each with a bright trail, and land around the bodies |
| 0.6 – 0.85 s | the player walks in; the pickups fly into the player, getting big near the camera, with trails |

`reference_frames/reference_zoom_1.22-2.15s.jpg` is the cropped frame sheet.

## Design

The coins are visual only, so the economy is unchanged. The server already pays
`ProgressionConfig.Currency.PerSplat` (5) coins per splat at the end of the match. The drop shows those 5 coins
as 5 pieces. Picking them up changes nothing, and missing them loses nothing. So there is no new remote, no
server code, and no security surface.

- **Who sees them:** only the killer, on their own client.
- **Burst:** at the death burst's moment and place: the ground under the victim + 2.6 studs. It has:
  - a gold star flare over a soft glow (a CoinDrop sprite),
  - the `CoinBurst` particles (gold streaks + sparkles),
  - 5 coins launched 0.03 s apart at even angles around the body: 20–27 studs/s up and 5–10 out, gravity 68.
- **Coins:** camera-facing sprites of the user's art (2 studs) with a gold glow. Each turns like a spinning
  coin (the width follows |cos|, and the back half is a little darker). They draw a gold trail while flying.
- **Landing:** they bounce up to 2 times on the map's collidable parts and rebound off walls. Then they hover
  1.4 studs over the ground, bobbing.
- **Magnet:** after 0.5 s, any coin within 16 studs of the killer's body flies in.
  - It hops up, then homes in, accelerating (20 → 120 studs/s), with a wider trail.
  - Coins that start together are 0.045 s apart, so they stream in.
  - Each pickup plays a small gold pop and the `CoinPickup` sparkles at the body.
  - It also plays the results screen's coin tick (`XpTick`), each coin in a quick run a little higher in pitch.
- **Linger:** a coin left for 8 s flies in by itself (within 220 studs). With the killer dead or too far, it
  fades out.
- **Edge cases:**
  - A splat over the sea: the coins hover just below the burst.
  - Coins that fall off the map fly in or fade.
  - More than 48 coins: the oldest fly in.
  - The round's end (`Ended`) pulls every coin in. `Results` / `Lobby` / `Loading` / `Intro` clear them.

## What changed

| Script | Change |
|---|---|
| `Client.Controllers.FXController.CoinDrop` (**new**) | The coins: `Spawn` / `Step(dt, target)` / `CollectAll` / `Clear` / `GetState` / `GetCoins` / `Destroy`. Pure helpers: `launchVelocity`, `spinWidth`, `homeVelocity`, `chainPitch`, `pieces`. Its parts don't collide, can't be queried or touched, and live under `Workspace.InkFx.Coins`. |
| `Client.Controllers.FXController` | `playDeathBurst` takes the elimination event. When I'm the killer (not the victim), it calls `spawnCoins` once per event. The `coinTarget` is my puppet's chest while I'm alive. `coinGround` raycasts against the active map's collidable parts. `onCoinCollected` plays the pickup sparkles and tick. The coins step in `onHeartbeat`. `onMatchState` collects or clears them. Studio DevBridge `"Coins"`: `Spawn` [Vector3] / `Collect` / `Clear` / `List`, and it returns the state. |
| `Shared.Config.FXConfig` | New `CoinDrop` block with all the tuning and the three uploaded images. New styles `CoinSparkle` / `CoinStreak` (fixed gold, built-in textures). New recipes `CoinBurst` / `CoinPickup`. |
| `ServerStorage.Tests.AudioFX["CoinDrop.spec"]` (**new**) | 18 tests on detached instances: the launch fan, spin, steer, pitch run, burst/stagger/trails, bounce and hover all around the body, magnet pull in order with rising chain plus pickup pops, the pickup delay, the linger fly-in and fade, the killer dying mid-flight, sea hover, falling off the map, walls, the live cap with `CollectAll`, Clear/Destroy/bad input, and the config. |

Uploaded images (`art/`, ids in `art/assets.json`):
- `InkCoin` 98665039163413: the user's coin, cropped square, 256 px.
- `InkCoinGlow` 133418377138852: soft white radial glow.
- `InkCoinFlare` 83285257564636: white four-point star.

The `AudioFX/Quality` spec requires particle styles to use built-in `rbxasset://` textures. So the soft flashes are
CoinDrop billboard sprites, not particles.

No other session's files were touched. A parallel "Gameplay Polishing" session owns the HUD, MatchHud,
Rewards and ProgressionConfig. This change only READS `ProgressionConfig.Currency.PerSplat`.

## Re-apply after an InkSync / Rojo overwrite

`code/` holds:
- the sources before (`*.before.lua`) and after (`new/*.lua`),
- unified diffs (`FXController.patch`, `FXConfig.patch`).

`code/server.py` serves `code/new` on http://127.0.0.1:8811 (GET) and saves POST bodies to `code/received`.

## Verified

- **Tests:** CoinDrop 18/18, AudioFX 107 passed / 0 failed / 1 skipped.
  - Full suite: 3275 passed, 1 failed, 88 skipped (36–54 s).
  - The one failure is `Lobby/LobbySpawnShine`, a tween-timing spec that flakes when Studio is throttled. On
    re-run, Lobby is 137/137.
- **Edit-mode preview** (`preview.lua`; Workspace.CoinDropPreview, not Archivable, now removed):
  - `preview_burst.jpg`: the burst flare and gold sparkles.
  - `preview_coins_arc.jpg`: the coins in flight with your art and glow.
  - The coins streamed into a walking "player" block: 15/15 collected over 3 cycles.
- **Playtest** (WIP, bot rotation round, TestArena / Tidewater; agreed with the parallel Gameplay Polishing
  session first):
  - `playtest_coins_resting.jpg`: a test burst (DevBridge `Coins Spawn`) 24 studs ahead. The coins land, hover
    and spin on the real map.
  - `playtest_coins_flying_in.jpg`: a stream of drops 13 studs ahead. The coins fountain out and fly into the
    character with trails, getting big near the camera like the reference. 275/275 collected.
  - **Real splat credited to me**: FeedbackLive's "a kill with a hostile bot" runs
    `DamageService:Kill(bot, "Weapon", player)`. A client logger on `Remotes.CombatantEliminated` showed:
    - `victim=497 killer=4 (me)`, then the coin burst 0.06 s later at the death spot, in sync with the ink
      `DeathBurst`,
    - then the pickups with the tick pitch rising 1 → 4.
    - The 5th coin was cleared because the test's `RunTests` restarted the rotation round (Loading → Clear). In
      real play, rounds don't restart a second after a splat.
  - A clean drop 9 studs ahead (client at about 15 fps): burst at 0 s, pickups at 0.82 / 0.88 / 0.92 / 0.95 /
    0.98 s, 5/5 collected.
  - After the playtest the trails were warmed to gold. They had read pale white: LightEmission 0.5 → 0.3,
    Brightness 1.2 → 1, gold keys.
- **Playtest gotchas:**
  - Every QA `RunTests` call aborts the live rotation round ("rotation off (Tests)"), so a periodic SetInk loop
    keeps restarting rounds.
  - A scripted hunt didn't land shots (the camera pitch aims at the floor). Use FeedbackLive's kill part for a
    credited splat instead.
  - The scripted movement added `Movement.Speed` / `Weapon.Muzzle` Watch scores in the Studio session only.
- Studio checksums `(h*31+byte) mod 2^32`:
  - FXController: 2656062672 → **2520528568**
  - FXConfig: 3984079258 → **3187577158**
  - CoinDrop: **924832543** (new)
  - CoinDrop.spec: **1997165089** (new)
