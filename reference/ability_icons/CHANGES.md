# HUD polish: no killstreak meter, ability icons, no ammo count (WIP place, 2026-10-07)

This follows `../gameplay_polishing2_live/CHANGES.md` (the Gameplay Polishing go-live earlier the same day).

## The user's request

> 1. Remove the Ability bar, because there is no need of it since the abilities will be on the bottom middle
> 2. Add these icons to the bottom icons make sure they are like the 1st image reference (The icons are listed
>    above) (It would be the 2nd, 3rd, and 4th image. I know the 4th image is the same as the 3rd, just use it)
> 3. Remove the amount of ammo shown for how much ammo a gun has. The only way a user can see how much ammo a gun
>    has is by looking at the bar next to the scope

The images are in `source/`:

| File | What |
|---|---|
| `reference_tiles.png` | The style reference: white icons on tiles. |
| `rain_cloud.webp` | Image 2. |
| `splash.webp` | Images 3 and 4, which are the same file. |

## The user's answers

| Question | Answer |
|---|---|
| How close to the reference tiles? | "Your just putting the icons in, make sure to keep the current frame that there currently is." The designer's plates stay, and only the icons change. |
| Slots 2-3 (no ability behind them) | **Icon + 5 s countdown too.** They show the splash icon and run the same 5 s grey countdown after each spawn. Afterwards they look ready but do nothing. |

## What changed

### 1. The "Ability bar" (the special's charge meter on the left) is gone

`GameplayHUDScreen.Screen.Killstreak` was the meter: a tall bar whose fill was the special's charge, with
"Ready (F)" when full.
- It is removed from the template.
- The ability slots show the charge now.
- GameplayScreen still drives a screen that has one: every lookup is nil-safe, including SetMapOpen.

### 2. The user's icons in the ability slots

`GameplayHUDScreen.Screen.Abilities`, `Ability1Btn`-`3Btn`. Each slot's `Icon` now shows a white icon on the
designer's plate:

| Slot | Icon | Asset |
|---|---|---|
| 1 | rain cloud | rbxassetid://91607049072825 |
| 2, 3 | splash | rbxassetid://77976707559129 |

- The icons are `rain_cloud.png` / `splash.png`: 600 × 500 transparent PNGs at the icon box's 1.2 : 1 shape, with
  ScaleType Fit.
- The padlocks (`Lock`) are hidden. The parts stay in the template.
- The icon is **grey** while a slot can't be used and **white** when it's ready.
- **Slot 1 (the Special)** works as before:
  1. The 5 s countdown after each spawn and each use (server-enforced in live matches).
  2. Then the shade shows the part of the gauge that is not charged yet.
  3. Full: white, with a pop. Key cap F / Y, none on touch.
- **Slots 2-3** run the same 5 s countdown after each **spawn** (the first `SpecialLockedUntil` of each life;
  using the special doesn't relock them). Then they look ready, with no key cap because no key uses them.

### 3. No ammo count

`GameplayHUDScreen` has a new attribute **`AmmoCount` = false**.
- GameplayScreen then shows no "28 | 90" count under the crosshair. The ink bar beside the reticle is the only gauge.
- "RELOADING" and the reload bar still show while reloading.
- Set the attribute to `true` in Studio to bring the count back.

## Files changed in Studio

| Where | Before | After |
|---|---|---|
| `StarterGui.UI.GameplayHUDScreen` (template) | — | Killstreak removed, slot icons, `AmmoCount = false` (`make_icons.lua`, one undo step) |
| `StarterGui.UI.Drafts.GameplayHUDScreen_PreIcons` | — | New: a copy of the HUD before this change (Enabled = false) |
| `MatchHud.Screens.AbilityBar` | 3247236137 | 3998900689 |
| `MatchHud.Screens.GameplayScreen` | 1663830731 | 3063259160 |
| `UIController.MatchHud` | 2761359616 | 3252013158 (passes `Alive` to the bar) |
| `Tests/Hud/HudScreens.spec` | 3666874792 | 14595814 |
| `Tests/Hud/HudPolish.spec` | 2072471326 | 613989110 |

Checksums are `(h*31 + byte) mod 2^32` over the source. `MatchHud` is
`StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud`.

What changed in the specs:
- **HudScreens.spec**:
  - AbilityBar test: all slots count down after a spawn; slot 1 charges, then is ready; using the special relocks
    only slot 1; a respawn waits for the new lock.
  - Ammo test: the live screen shows no count, and a copy with `AmmoCount = true` still shows "9 | N".
  - The killstreak test now checks the meter is gone.
- **HudPolish.spec**: drops the Killstreak position checks and checks it's gone.

**Tests**:
- Hud: 164 passed, 0 failed, 3 skipped.
- Full suite: **3276 passed, 0 failed, 88 skipped**.

## Playtest

A rotation round, Team Deathmatch against bots. `playtest_icons.jpg` shows the screen just after the spawn
countdown.

**Client log every 0.25 s**
- All three slots counted 5, 4, 3, 2, 1 together, with greyed icons and the shade draining (0.75 → 0.04).
- Then slot 1 went to charging (grey, shaded) and slots 2-3 went white and ready.

**Ammo**
- No count while firing (magazine 18 → 0).
- "RELOADING" when the magazine ran out.

**Layout**: no killstreak meter on the left.

**Ending**: the playtest was stopped from outside this session before the respawn-countdown capture.

## Files here

| File | What |
|---|---|
| `make_icons.lua` | The template changes. It refuses to run twice. |
| `code/patch_icons.py` | Exact-text edits: `*.before.lua` → `*.lua`. Run it with no arguments. |
| `code/*.patch` | The diffs. |
| `code/AbilityBar.lua` | The whole file. |
| `code/checksums.json` | Before / after checksums. |
| `code/push.lua` | Pushes the scripts from `localhost:8805/code/`. Serve this folder with `python3 -m http.server 8805`. It refuses if a script changed in Studio. |

**Later the same day**, another session moved `Screen.Countdown` under `Top.Roster` and edited `Tests/Hud/HudPolish.spec`, which is now at checksum 58110760; see `../countdown_top/CHANGES.md`. `code/push.lua` will refuse to push HudPolish.spec over it, so re-base any re-push on the current Studio source.

## Roll back

1. **Template.** Delete `StarterGui.UI.GameplayHUDScreen`, then move `Drafts.GameplayHUDScreen_PreIcons` back as
   `GameplayHUDScreen` and set Enabled = true.
2. **Scripts.** Push the five `code/*.before.lua` files.
