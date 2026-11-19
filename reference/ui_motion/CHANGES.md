# UI ink-splat motion: first build (WIP place, 2026-10-09)

Your request, after the plan (`PLAN.md`) and the preview:
> So just do the animations for these for right now
> 1. Splatted (Make sure to keep the same dripping animation around the border, instead of it looking like its going
>    to drip. the drops should be actually dropping)
> 2. Respawn wipe (Make sure just to do the respawn animation right at the end, where it is spawning the user back in
>    the match)
> 3. HUD moments (Team, enemy team, and players kill is perfect. Keep double splat, but remove +100p, and the last
>    seconds)
>
> Everything will play in 1/4x speed

How I read it:
- Build three of the preview's studies in the game, at 1/4 speed (every plan time × 4).
- The rest of the plan waits.
- The +100p points pop-up and the last-seconds countdown were left exactly as they are. Neither was changed nor
  removed.
- The respawn wipe is only for spawning back into the match. The lobby's deploy splatter is unchanged.

## What it does now

### Death screen (`StarterGui.UI.SplattedScreen`, Deathscreen layout)

| Real time after the splat | What happens |
|---|---|
| 0–0.28 s | One huge splat of the killer's ink lands over the whole screen. |
| 0.28–1.28 s | It blows off: it grows ×1.35 while it fades. |
| 0.08–0.64 s | The slime border slams in from the edges: ×1.30 → ×1, with no overshoot, no creep and no wobble. |
| 0.4 s | 16 droplets of the killer's ink fly in from the border and stick to the glass until the respawn (fewer on Medium graphics, none on Low). |
| 0.72 s | The card's splat lands, turning −24° → 0, and throws 8 droplets. |
| 1.12 s | The name stamps (from ×1.9). |
| 1.44 s | SPLATTED BY stamps. |
| 1.6 s | The droplet pops onto its spot. |
| 1.76 s | The avatar well lands. |
| 2.0 s | The countdown well lands; its number stamps. |
| 2.64 s | "Respawn" rises. |
| 3.4 s | The hint lands. |
| about 4.4 s | Everything is in. After that nothing moves. |
| each second | The number stamps (from ×1.45). |
| Respawn Now | When it becomes ready, it punches and throws 4 green droplets. |

**The drips really drip.** You asked that the drops actually drop:
- Each of the 9 border drips stretches as its drop gets heavy (1.3–2.1 s, to 1.45–1.9 times its length).
- The drop lets go and falls down the screen under gravity, stretching a little as it speeds up, behind the bottom
  border. It falls as a round glossy drop: the card's own droplet art, tinted with the killer's ink plus its white
  highlight. (A first try used the drip's cut-off bulb; it showed flat tops and bowl shapes.)
- The stem snaps back up behind the band, a new drop swells at its tip (0.6 s), and the drip rests, then drips
  again.
- Every drip keeps its own rhythm.

**Measured** (a 5.5 s death, stepped at 60 fps):

| Time | Drips |
|---|---|
| 2.03 s | the first drop lets go |
| 2.5–3.5 s | up to all 9 drops falling at once |
| about 5 s | a second round starts |

**Reduced motion:** fades only. There are no droplets, and the drips hang as drawn.

**Rollback:** the screen attribute `MotionStyle = "Goo"` on `StarterGui.UI.SplattedScreen` brings back the
2026-10-07 goo and the 2026-10-08 jelly entrance with its idle motion. The code for both stays.

### Respawn wipe (`Client.UI.SplatWipe`, new)

| Real time | What happens |
|---|---|
| 0 | The cover starts 1.4 s before the timer's respawn, or at the RESPAWN NOW press. |
| 0–1.2 s | Five splats of your ink land, 0.18 s apart, and throw big droplets. |
| 1.12 s | A solid ink backdrop seals the gaps; covered at 1.2 s. |
| after the swap | Under the cover, as before: the death screen hides, the camera cuts back and the HUD shows. A splat-shaped hole (your Splat1's outline) blasts open from the centre, with a white flash on its rim. |
| 0.88 s after the release | The hole is past the corners at 16:9, and the wipe is done. |

- **The hole doesn't turn.** Your splat's lobes reach close to the edge of its picture, and the solid panels around a
  turning picture clipped them into straight edges. Without the turn, the panels only overlap the picture's solid
  margin.
- **Rollback:** MatchHud uses SplatWipe only when `InkSplatterScreen.Screen.SplatWipe` exists. Delete that part
  and the respawn uses GooWipe again; GooWipe is untouched.
- **Side effect of 1/4 speed:** the cover now starts 1.4 s before the respawn (it was 0.45 s), so the death screen's
  last moment is under the ink sooner.

### HUD (`GameplayHUDScreen`)

- **A team's point**, yours or the enemy's: the score box punches (×1.12) while ink of the team's colour bursts
  behind it. Six droplets fly off, and the number stamps (from ×1.5).
- **A player's kill:** their kill-bar card punches (×1.18) and throws 4 droplets in their ink.
- **Nothing wiggles any more.** The springy kick of 2026-10-08 is gone in this style.
- **Double Splat** (and every kill banner line):
  - It lands as a splat turning into its tilt and throws 8 green droplets; the title stamps.
  - It holds still, with no float and no squash, then dries away: smaller and fading over 0.64 s.
  - A chain take-over (Double → Triple) punches it, throws new droplets and stamps the title again.
  - When the 1 minute / 30 s call-out takes its slot, it clears in 0.24 s as before.
  - A line waiting behind a banner now waits about 4 s instead of 3 s, because each banner takes longer.
- **Rollback:** the screen attribute `MotionStyle = "Goo"` on `StarterGui.UI.GameplayHUDScreen` brings back the
  bump, the wiggle kick and the jelly banner.

## Scripts

Checksums are `(h*31 + byte) mod 2^32`. Each "before" matched the live place when it was pushed.

| Script | Before | After |
|---|---|---|
| `Client.UI.InkSplat` (the kit: presets, punch, burst, dry, droplets, `TimeScale = 4`) | new | 477999377 |
| `Client.UI.SplatWipe` | new | 1587836388 |
| `MatchHud.Screens.SplattedScreen` | 382944011 | 3478815820 |
| `MatchHud.Screens.GameplayScreen` | 2199409439 | 1699035829 |
| `MatchHud.Screens.HudCallouts` | 2046209615 | 3802280771 |
| `UIController.MatchHud` (SplatWipe for the respawn) | 3539869488 | 2115475396 |
| `Tests.UIKit.InkSplat.spec` | new | 2843577451 |
| `Tests.UIKit.SplatWipe.spec` | new | 3454423776 |
| `Tests.Hud.SplattedScreen.spec` | 447522052 | 1250409077 |
| `Tests.Hud.HudScreens.spec` | 3150325286 | 4114327106 |
| `Tests.Hud.HudPolish.spec` | 1658960919 | 2647111658 |

**Template:** `StarterGui.UI.InkSplatterScreen.Screen.SplatWipe` (new, hidden) holds:
- `Backdrop`;
- `Cover1–5`, the screen's own splats placed to cover;
- `Hole` = rbxassetid://139221280489478 and `Rim` = rbxassetid://118946657298008. Both are generated from Splat1 by
  `build/art/make_wipe_art.py`; the ids are in `build/art/uploads.json`.

**Copies:**
- `build/received/` holds the before sources and `build/new/` the after sources;
- `build/checksum.py`;
- the Edit-mode previews `build/preview_death.lua`, `preview_wipe.lua` and `preview_hud.lua`.

## Checks

**Edit-mode previews.** The real modules drive copies of the live screens at fixed times. The frames are in
`captures/`:

| Capture | What it shows |
|---|---|
| `death_0.30s_hit.jpg` | the killer's ink over the whole screen |
| `death_1.40s_border_card.jpg` | the border in place, droplets on the glass, the card splat and its name |
| `death_2.85s_drops_falling.jpg` | round drops falling from the drips; the card in, with Respawn Now in green |
| `respawn_0.75s_cover.jpg` | four cover splats landed, the fifth arriving |
| `respawn_reveal_0.25s.jpg` | the splat-shaped hole with its white rim |
| `hud_0.30s_score_kill_banner.jpg` | the score box punched with droplets, the kill card punched, Double Splat landing |
| `hud_1.20s_at_rest.jpg` | everything still, with droplets drying |

**Measured** (60 fps, a 5.5 s death):
- the border is in by 0.52 s and the hit is gone by about 1.5 s;
- the first drop falls at 2.03 s, up to 9 at once;
- the wipe is covered at 1.20 s, and the hole is past the corners 0.88 s after the release.

**Full suite:** 3951 passed, 1 failed, 90 skipped. The one failure is `Maps/TidewaterPlaza` "TestingMap validates
without errors" (23 map errors in `ServerStorage.Maps.TestingMap`). It is not related to this change.

**Playtest, first try:** Studio wasn't drawing (the window was in the background), so RenderStepped gave 0 frames
and the match HUD couldn't step. Play was stopped.

**Playtest, 2026-10-10** (run by the "UI element tweening" session in a bot round): one real splat by an enemy bot,
then the respawn.

| Real time | What happened | Expected |
|---|---|---|
| 0 | the death screen shows | 0 |
| about 3.8 s | the SplatWipe screen turns on | 1.4 s before the respawn, about 4.0 s |
| about 5.4 s | the respawn | |
| about 6.4 s | the wipe is gone | about 0.9–1 s after the release |

- LogService had no warnings or errors over the 11 s.
- Still not checked: how it looks to a person. That needs you to watch a splat and respawn yourself, and to see a
  team point and a Double Splat on the HUD.

**Shared Studio:**
- Announced before pushing.
- The VFX session ("Game VFX redesign") needed the Edit viewport for its own captures, so my previews waited for it.
- Final checksums were handed to the active peers.

### Tests

| Group | Result |
|---|---|
| `UIKit/InkSplat` | 19 / 0 |
| `UIKit/SplatWipe` | 5 / 0 |
| `Hud/SplattedScreen` | 29 / 0 |
| `Hud/HudScreens` | 26 / 0 |
| `Hud/HudPolish` | 18 / 0 |
| `Hud/DeathFlow` | 25 / 0 |
| `UIKit/GooWipe` | 6 / 0 |
| `UIKit/InkSplatter` | 13 / 0 |

## Later changes by other sessions (2026-10-09)

- **Match end:** you asked "use the splat wipe for the match end too". The match-end session set
  `MatchEndConfig.Wipe = "Splat"`. It times its cut from `SplatWipe.coverTime()`, which makes the results 20.35 s
  instead of 17.5 s. `SplatWipe` itself didn't change.
- **The HP number on the health bar** (the "UI element tweening" session): `GameplayScreen` 1699035829 → 451782890
  and `Tests.Hud.HudScreens.spec` 4114327106 → 4181058800. Re-pull both before editing them; `build/new/` holds the
  older versions.
- **Leaderboard go-live** (2026-10-10, "UI element tweening (fork 3)", notes in `reference/leaderboard_live/`): Tab
  opens the leaderboard now.
  - New checksums: `MatchHud` 1061610092 (it was already 3856905493 from another edit, not 2115475396),
    `GameplayScreen` 139855448, `HudScreens.spec` 2986846167, `HudPolish.spec` 3013128086.
  - Checked against the live place afterwards: `MatchHud` still has `respawnWipeScreen` and the SplatWipe
    `CoverLead`, and `GameplayScreen` still has `_stepSplats`. `InkSplat`, `SplatWipe`, `SplattedScreen`,
    `HudCallouts` and the `SplatWipe` template part are unchanged.
  - `build/new/` is now stale for those four files as well.
- **Teammate health bars** (2026-10-10, the same session, notes in `reference/teammate_bars/`): `MatchHud`
  1124667191 (header comment only) and `HudPolish.spec` 1233814638 (a new case at the end). Checked live:
  `respawnWipeScreen`, the SplatWipe `CoverLead` branch and the 2.45 s banner case are still there.

## Roll back everything

1. Push the `build/received/` sources back over the four scripts and three specs. For `GameplayScreen` and
   `HudScreens.spec`, don't push the old copy over the live one; that would also undo the HP-number change. Use the
   `MotionStyle = "Goo"` switch instead, or take the splat changes out of the live source.
2. Delete `Client.UI.InkSplat`, `Client.UI.SplatWipe`, the two UIKit specs and `InkSplatterScreen.Screen.SplatWipe`.
