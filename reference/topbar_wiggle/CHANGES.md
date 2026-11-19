# Top bar: wiggle, and a pop when a player scores (WIP place, 2026-10-08)

## The request

> On the top bar for the Score & top players score
> 1. Add more tween wiggle animation
> 2. Also when a player gets a point add like a little popping effect like how when a team point gets added

## What the player sees

**The team score boxes** are `Top.TopBar.LimeScore` / `MagentaScore`.
- They sway slowly around their authored tilt: ±2°, 0.55 Hz, the two out of step.
- On a team point, the box still pops (×1.10 / 0.19 s, as before). It now also gets a springy wiggle kick: up to 10°
  at 4.5 Hz, dying away over ~0.9 s.

**The top-10 player cards** are `Top.Roster`.
- They sway the same way (±2.5°), each out of step with its neighbours.
- **New:** when a player's own count goes up, their card pops like a team box (×1.20 over 0.22 s; cards are small)
  and gets the same wiggle kick.
- A card that starts showing another player doesn't pop.

**Reduced motion:** no sway or kicks (the pops already respect it).

**Tunables:** `GameplayScreen.WiggleIdle`, `WiggleCardIdle`, `WiggleIdleHz`, `WiggleKick`, `WiggleKickHz`,
`WiggleKickDecay`, `WiggleKickTime`, `CardBump`, `CardBumpTime`.

## Scripts

| Script | Before | After |
|---|---|---|
| `MatchHud.Screens.GameplayScreen` | 1737505002 | 3930581071 |
| `Tests/Hud/HudScreens.spec` | 4210926849 | 63816023 |

The "before" is UI element tweening's bubble-count edit (1737505002). It sits on top of my weapon-sketch push
(282623421), and this change was applied on top of it.

**`GameplayScreen`:**
- **New:** a pure `GameplayScreen.wiggleAngle(now, phase, kickAge, idle?)`, and `_stepWiggle(frame)`, which runs
  every frame after `_stepBar`.
- **`stepSide` / `_stepScores`:** they take `now`; a point also sets the side's `KickAt`.
- **`drawCard`:** it takes `now`. When the same participant's `Kills` grows, it calls
  `Ui.bump(card, CardBump, CardBumpTime, "HudCard")` and sets the card's `KickAt`.
- **New `Card` fields:** `BaseRotation`, `ShownId`, `ShownKills`, `KickAt`.
- **New `Side` fields:** `BaseRotation`, `KickAt`.
- The pops reuse the existing UIScales: the box's `HudPop`, the card's `HudCard`. A second UIScale on one object
  wouldn't apply.
- The roster has no clipping (no ClipsDescendants or CanvasGroup), so turning the cards is safe.

**`HudScreens.spec`:** a new test covers:
- the sway's bound;
- the kick's peak and end;
- the live screen: idle within bounds, the viewer's kill kicks only their card, the viewer's team point kicks only
  its box.

## Verified

- **Tests:** Hud 171/0/3; full suite **3314 passed, 0 failed, 89 skipped**.
- **Playtest** (Capture the Flag rotation round with bots; client log every frame):
  - **Idle:** the boxes went −1.9…+2.0° and the cards stayed within ±2.5° while still.
  - **Kills:** 11 card kicks in 20 s as bots scored. Each read 4.4–8.8° with the card's scale at 1.20 (the pop).
  - **Team point:** Magenta 0 → 1, and its box kicked to 8.6° with `HudPop` 1.10.
  - The screenshot, `playtest_topbar.jpg`, shows a still frame with the tilts.

## Roll back

Push `code/GameplayScreen.before.lua` and `code/HudScreens.spec.before.lua`, but only if nobody edited them since
(check the checksums). Otherwise revert the hunks in `code/*.patch` by hand.

## Follow-up (2026-10-08): no constant wiggle

The user asked to remove the constant wiggle animation, so the wiggle with its pop only appears when someone
scores a point.

- `GameplayScreen.WiggleIdle` and `GameplayScreen.WiggleCardIdle` are now 0.
- The boxes and cards rest at their authored tilt. A point still pops the team box or the player's card and kicks
  the springy wiggle.
- It was a one-line edit on GameplayScreen 2081165632 (another session had changed it since) → 1970520087.
- Hud tests 171/0. The spec's idle bounds still hold, since 0 sway stays within 0.
