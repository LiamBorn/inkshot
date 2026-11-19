# Bonus coins for headshot and Dominating splats (WIP place, 2026-10-08)

User request: "add bonus coins for headshot and dominating kills".

**Already in place.** The match payout and the HUD's points feed already paid and showed both bonuses
(`Shared/Modes/KillRewards`, `ProgressionConfig.Currency`):
- **+3** for a head-hit finish;
- **+5** for "Dominating!", the splat that brings your streak (splats in a row without being splatted) to 3.

**What was missing**, in the coin drop (`../coin_drop`, `../coin_assist`):
- it counted the headshot but **not Dominating**, because the effects code didn't know your streak;
- bonus coins looked like the rest.

## What changes for the player

| Your splat | Coins earned | Coins that drop | Of which bonus pieces |
|---|---|---|---|
| Plain | 5 | 10 | 0 |
| Headshot | 5 + 3 | 16 | 6 |
| Dominating | 5 + 5 | 20 | 10 |
| Dominating headshot | 5 + 3 + 5 | 24 (cap) | 14 |

The bonus pieces leave as a **second fountain**:
- **When:** 0.12 s after the last ordinary coin (`CoinDrop.bonusDelay`).
- **How high:** 1.3× the launch speed up and 0.75× out, so they climb well above the first fountain.
- **How big:** drawn 1.2× larger.
- **Effects:** their own star flare, plus a denser `CoinBurst` sparkle (1.4×).

They land, splat gold, hover and fly into you like the others.

## How Dominating is known on the client

New pure helper `KillRewards.advanceStreak(streaks, event)`: any elimination ends the victim's streak, and a
credited splat adds one to the killer's. It's the same rule as the server's `MatchMachine` KillBonus and the HUD's
`KillFeats`.

FXController keeps a `coinStreaks` table, cleared at each round's `Loading` / `Intro`, like the server's per-match
count. On every `CombatantEliminated`, before any death burst, `noteCoins` advances the streaks and works out what
the event earns me:
- my splat: `KillRewards.forSplat(headshot, myStreakAfter)` → Total, and Bonus = Headshot + Dominating;
- my assist: `forAssist()` → Total, no bonus.

`playDeathBurst` then drops those coins once per event.

## What changed

| Script | Before | After |
|---|---|---|
| `ReplicatedStorage.Shared.Modes.KillRewards` | 212662395 | 684129529 |
| `Tests.Data["KillRewards.spec"]` | 3965269499 | 279138490 |
| `Client.Controllers.FXController` | 3948215672 | 2098274399 |
| `FXController.CoinDrop` | 2648657910 | 912727646 |
| `ReplicatedStorage.Shared.Config.FXConfig` | 3641988875 | 2595356846 |
| `Tests.AudioFX["CoinDrop.spec"]` | 3770457352 | 2728358273 |

**KillRewards.** `advanceStreak`.

**KillRewards.spec.** An `advanceStreak` test: the streak climbs to Dominating, resets when the killer is splatted,
and nobody gains on an uncredited splat.

**FXController.**
- `noteCoins`, the `coinStreaks` / `coinEarned` tables, and `spawnCoins(position, earned, bonusEarned)`.
- The delayed bonus `CoinBurst`.
- The streak reset.
- DevBridge `Coins`: new `SpawnDominating` / `SpawnBoth`.

**CoinDrop.** `Spawn(origin, count, floorY, bonus?)` (the last `bonus` pieces form the second fountain), plus:
- coin `Bonus` / `Scale`;
- a hidden-until-due second flare (`CoinBonusBurst`);
- `bonusDelay`;
- `GetCoins()[i].Bonus`.

**FXConfig.** Only `CoinDrop.Launch.Bonus = { Delay 0.12, UpScale 1.3, OutScale 0.75, Scale 1.2, Sparkle 1.4 }`. It
was built on the shot-VFX session's 3641988875, whose only change was the PaintImpact recipe.

**CoinDrop.spec.** Two tests:
- the bonus fountain waits its turn with its flare hidden, then pops, flies higher on average and is drawn bigger;
- bonus is clamped to the drop, and a bad value means none.

No server or HUD script changed: the payout and the feed were already right.

## Re-apply after an InkSync / Rojo overwrite

`code/*.before.lua`, `code/new/*.lua`, `code/*.patch`; `code/push.lua` (checksum-guarded) with `code/server.py`
on port 8827.

## Verified

- Tests: CoinDrop 22/22, KillRewards 7/7, AudioFX 130 passed / 0 failed / 1 skipped, Rewards 27/27,
  HudScreens 22/22.
- **Full suite: 3467 passed, 0 failed, 89 skipped.**
- **Edit-mode preview** (`preview.lua` with the attributes `Coins = 13`, `BonusCoins = 8`: a Dominating
  headshot; Workspace.CoinDropPreview, not Archivable, removed afterwards):
  - `preview_bonus_eruption.jpg` (0.62 s): all 24 coins in the air, with the bigger bonus coins on top.
  - `preview_bonus_fountain.jpg` (0.92 s): the 10 ordinary coins have landed in a ring on their gold splats, while
    the 14 bigger bonus coins are still high above as the second fountain.
- Not checked in a playtest: the shot-VFX session had Studio. The streak rule is the server's (unit-tested), and
  the drop path is the one verified live earlier today.
