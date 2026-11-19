
## Back to the Figma capsule, in the new colour and with the new effect (user request, same day)

> "make the enemy health bar how it originally was, but using the color of the new one, effect/tween of the new
> one, just replacing the enemy health bar with the old one"

- **Template** (`restore_figma.lua`, one undo step):
  - **What's live:** `EnemyHealthbar` is the Figma capsule again (dark capsule, outline, drop shadow, rounded ends,
    gloss), restored from `Drafts.Backups.EnemyHealthbar_Figma`.
  - **Fill colour:** its gradient is repainted in the video's salmon pink, keeping the capsule's shading (the old
    lime keys 200/174/111 brightness map to light / mid / dark pink).
  - **Added:** the video version's `Ghost` (near-white, now rounded like the fill) and `Flash` (the hit line).
  - **No name label:** the original had none. It's in the video version if wanted.
  - **Backup:** the square video version is in `Drafts.Backups.EnemyHealthbar_Video`.
- **Code:** `EnemyBars` is unchanged (1969068174). It finds `Ghost` / `Flash` in the template and skips the name
  when there's no `PlayerName`.
- **Spec:** `HudPolish.spec` 1553165794 → **1744785490**. The EnemyBars test expects no name now
  (`code/HudPolish.spec.restore.patch`).
- **Tests:** Hud filter 168 passed, 0 failed.
- **`preview_figma_pink.jpg`:** the capsule full, at the moment of a hit, and a moment later. It's an Edit-mode copy,
  removed afterwards.

## The same effect on the player's health bar (user request, same day)

- **Template:** new `GameplayHUDScreen.Screen.HealthBar.Flash`, a copy of the enemy bar's `Flash` (Core + Glow).
- **`GameplayScreen`** 3729975916 → **302982043** (`code/GameplayScreen.healthflash.patch`):
  - **Ghost:** the lost health is now the enemy bars' near-white (236, 233, 228 at 5 %, was white at 25 %). It holds
    0.35 s, then catches up.
  - **Hit line:** on damage, it flashes at the fill's edge and fades over 0.45 s. Its glow is tinted with the bar's
    own health colour, lightened. It replaces the old whole-bar white flash and pop, which a bar without a `Flash`
    still uses.
  - `Inspect()` gains `HpGhost` and `HpFlash`.
- **`HudPolish.spec`** 1744785490 → **2652435056**. New test: the flash and the near-white ghost right after damage;
  both gone and the fill at 0.6 after 1.5 s.
- **Tests:** Hud filter 169 passed, 0 failed.
- **`playtest_player_health_hit.jpg`:** the client's HP set from 200 to 104 to stand in for a hit, frozen 0.12 s
  later. The fill drained, the lost part is near-white, and the line flashes at the edge.

## The name back above the enemy bar (user request, same day)

- **Template:** `PlayerName` is copied from `Drafts.Backups.EnemyHealthbar_Video` onto the live capsule
  (`EnemyHealthbar.PlayerName`). It's white Oswald SemiBold with a thin dark stroke, centred above the bar.
  `EnemyBars` already fills in each enemy's name.
- **Spec:** `HudPolish.spec` 2652435056 → **779800267**. The EnemyBars test expects the name "P2" again.
- **Tests:** Hud filter 169 passed, 0 failed.
- **Preview:** `preview_name_back.jpg`.

## Bug fix: enemy bar and name sometimes missing (user report, same day)

> "sometimes the health display & the nametag of an enemy doesn't show up"

**Causes** (found with a playtest log while shooting bots):
1. **No bar when aiming at an enemy you hadn't hit.** "Aimed at" needed `ReticleState.TargetHostile`: the camera's
   crosshair ray had to touch the enemy's hitbox that very frame. In a 14 s burst of shooting at bots it never
   registered once. Bars only came from health loss, and went away 4 s after the last loss.
2. **Bar hidden by things in front of it.** It was a 3D billboard (`AlwaysOnTop = false`) sitting just above the
   head, so hats, guns, nearby props or the enemy's own model could cover it.

**`MatchHud.Screens.EnemyBars`** 1969068174 → **2632587241** (`code/EnemyBars.visibility.patch`, sources in
`code/v2`):
- **Aimed at:** the visible enemy nearest the screen centre within `AimAssist` (0.07 of the screen height). While
  the reticle does report a hostile, the wider `AimRadius` (0.16) applies.
- **Linger:** an aimed-at enemy's bar stays `AimLinger` (1.2 s) after the crosshair leaves it, so it doesn't flicker.
- **Walls:** the billboards are now `AlwaysOnTop`. A line-of-sight ray against the map (`Workspace.ActiveMap` only,
  so characters and effects never block) drops an enemy behind a wall.
- `Hide()` clears the aim memory.

**`HudPolish.spec`** 779800267 → **4081262102** (`code/HudPolish.spec.visibility.patch`). The EnemyBars test now
checks:
- the enemy under the crosshair gets its bar with no hostile flag;
- a hurt enemy's bar shows alongside it;
- the billboards are on top;
- the bar lingers after the crosshair leaves, then goes;
- an `OnHit` still shows the bar at once.

**Tests:** Hud filter 169 passed, 0 failed.

**Live check:**
- After the fix, all 5 live billboards were `AlwaysOnTop`.
- EnemyBars picked an enemy near the crosshair by itself (`aimed=3`) with no hostile flag.
- A precise "camera locked on an enemy" check was interrupted when the playtest was stopped from outside. My
  placement rig was also imprecise, because the visible puppet trails the bot's server position by about 3 studs.
