# Coin pickup sound (WIP place, 2026-10-08)

User request: "make the coin pickup play a sound".

**Why it seemed silent.** Each pickup already played a sound: the results screen's coin tick (`XpTick`, the PSE
"Ping Pong Ball Bouncing On Wood Paddle 10" sample). It's a dull wooden tick. Measured silently in Studio, it is
also the quietest of the candidates (RMS peak 0.071), so it didn't read as a coin.

## Choice

The candidates were measured silently in Studio (`code/new/measure.lua`: AudioPlayer → AudioAnalyzer with no
output, RMS / peak per frame):

| Sample | Length | RMS peak | Peak | Onset |
|---|---|---|---|---|
| **Coin Pickup - Daily Sounds** (130378474223829; DailySoundsFX, free, synthesized, no samples) | 0.50 s | 0.580 | 1.0 | 17 ms |
| CoinTransfer_01 (127645268874265; Roblox) | 1.66 s | 0.124 | 0.894 | 48 ms |
| the old tick (9117374232; PSE) | 0.63 s | 0.071 | 0.299 | 17 ms |

**Coin Pickup - Daily Sounds** won. It's short, bright, starts at once, and was made for coin pickups. The others:
- **CoinTransfer_01** is a long jingle.
- **Not considered:** sounds taken from other games (Mario, Sonic, Subway Surfers, Geometry Dash…).

The sample is levelled like the rest of the catalogue: a one-shot normalised to a 0.25 RMS peak, so
`Volume = 0.25 / 0.58 ≈ 0.43`.

## What changed

| Script | Before | After | Change |
|---|---|---|---|
| `ReplicatedStorage.Shared.Config.AudioConfig` | 2796854919 | 1206374508 | New creator constant `DAILY`, sample `CoinPickup` (Volume 0.43) and cue `CoinPickup` (UI bus, gain 0.5, 6 voices, ±0.02 pitch jitter, 0.03 s min gap). `XpTick` is unchanged for the results screen. |
| `ReplicatedStorage.Shared.Config.FXConfig` | 2595356846 | 2610694578 | `CoinDrop.Sound.Cue` from `"XpTick"` to `"CoinPickup"`. |
| `Tests.AudioFX["CoinDrop.spec"]` | 2728358273 | 375454630 | "a pickup plays the coin pickup cue": the cue exists on the UI bus, isn't a loop, has at least 4 voices, and its sample has a public id. |

Nothing else changed:
- **The call:** FXController's `onCoinCollected` still plays `COIN.Sound.Cue` with no position (the UI bus).
- **Pitch:** it still rises along a quick run of pickups (`PitchStep` 0.06, up to 1.6×).
- **Volume:** the call volume stays 0.9.

## Verified

- Tests: AudioFX 131 passed / 0 failed / 1 skipped, CoinDrop 23/23. **Full suite: 3468 passed, 0 failed, 89
  skipped.**
- The asset loads in Studio (AudioPlayer `IsReady`, `TimeLength` 0.50 s).
- Not heard in a playtest: starting one was blocked while the user was playtesting. In-game it plays as each coin
  reaches the player, a little higher for each coin of a quick run.

Later the same day, another session's particle-slot fix (`../particle_slots`) changed:
- FXController 2098274399 → 266023736;
- FXController.Particles → 4062046764.

Coin code is untouched. Two coins landing in the same frame now get their own `CoinSplat` drops. Re-pull
FXController before any coin edit.
