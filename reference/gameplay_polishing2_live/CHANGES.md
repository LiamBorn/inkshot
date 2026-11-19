# Gameplay Polishing (Figma 538:2173) is live in the gameplay (WIP place, 2026-10-07)

> **Later the same day** (user request), see `../ability_icons/CHANGES.md`:
> - the killstreak meter is removed;
> - the ability slots show the user's white icons (rain cloud, splash, splash), and slots 2-3 count down after each
>   spawn instead of being locked;
> - the ammo count is off (`AmmoCount = false`).
>
> The ability-bar notes below describe the first version.

## The user's request

> Now once "Gameplay Polishing" is imported implement it within the Gameplay
> 1. The bottom Middle Buttons (1, 2, and 3 will consist of Abilities. Within the Abilities Frame the only way to
>    unlock them is by waiting for the 5 seconds to be counted down)
>    1. Make sure these middle buttons have like a gray fade out with seconds counting down on how much longer it
>       will take to be used)
> 2. The 100, 80, 40 (These numbers will be used for dealing damage towards enemies. See Video reference of how to
>    tween them when shooting at an enemy) (See 1st Video)
>    1. The red color will be used for when a enemy gets killed/splatted
>    2. The Yellow will be used for a Critical Hit
>    3. The White will be used for a normal body shot
> 3. The +200p, +100p, and +200p Dominating (numbers will be for the user to see how much coins they are getting.
>    See Video Reference of how to tween them) (See 2nd Video)

The reference videos:
- `~/Desktop/Screen Recording 2026-10-07 at 10.21.48 AM.mov`: the damage numbers.
- `~/Desktop/Screen Recording 2026-10-07 at 4.30.13 PM.mov`: the points feed.

The imported design is `StarterGui.UI.Drafts.GameplayPolishingScreen2`; see
`../gameplay_polishing2_export/README.md`. It stays in Drafts as the import's record.

## The user's choices

| Question | Answer |
|---|---|
| What the 3 ability slots are | **Special + 2 locked**. Slot 1 = the loadout's Special. Slots 2-3 are greyed, with a padlock ("soon"): the game has no other abilities yet. |
| Keys | **Keep the current keys**. 1/2/3 still switch weapons. Slot 1's key cap shows the real Special key (F, or the pad button). Touch has no key cap. |
| When the 5 s countdown runs | **At spawn and after each use** of the special. |
| Coins | **Real coins + new bonuses**. +5 per splat (the existing `PerSplat`), **+3 Headshot**, **+5 Dominating** (the 3rd splat in a row without being splatted). The bonuses are paid with the match payout, and the feed shows the same numbers. |

## What the player sees

### Ability bar (`GameplayHUDScreen.Screen.Abilities`, script `MatchHud/Screens/AbilityBar`)

**Slot 1, locked.** After every spawn and every use, slot 1 is locked for 5 s (`SpecialConfig.Lock.Seconds`).
- It is greyed, with a dark shade over the plate.
- The shade drains away from the bottom while big numbers count 5 … 1.

**Slot 1, charging.** Once unlocked, while the gauge charges, the shade covers the part not charged yet.

**Slot 1, full.** Bright, with a pop.

**Slot 1, icon.** The icon is the special's own pictogram.

**Slots 2-3.** Greyed, with a padlock and no key cap.

**Positions.**
- PC / console: the design's spot, bottom centre.
- Touch: 70 % size, above the weapon row (the `TouchPosition` / `TouchSize` attributes).

**Hidden** with the HUD and while the stage map is open.

The special's prompt (`SpecialPrompt`) moved up so it no longer covers the bar:
- PC: above the bar.
- Touch: above the touch bar.

### Damage numbers (`CombatTextScreen.Screen.DamageNumbers`)

**One number per enemy, beside it in the world.** It follows the enemy's live position (`SetLocate`), or the
hit point if there is none. Every hit on that enemy adds into the number with a pop, as in video 1
(54 → 84 → 114 → 145).

**Colours**: the three designer templates, hidden, are used as styles.

| Style | Used for |
|---|---|
| `WhiteHit` | a normal body hit |
| `GoldHit` | a critical hit (`CombatFeedback.Zone == "Head"`) |
| `RedHit` | the hit that splats the enemy |

**Endings.**
- On the splat the number turns red, punches harder, holds 0.8 s and shrinks away.
- With no new hit for 1 s, a number fades out.
- Blocked hits show nothing.

### Points feed (`CombatTextScreen.Screen.PointsFeed`, coins from `Shared/Modes/KillRewards`)

**What it shows**, on your own splat:
- `KillRow`: "+5p Eliminated <name>".
- Then, when earned: "+3p Headshot" and "+5p Dominating!" (`BonusRow1-2`).

**Animation** (video 2):
1. The slime splash wipes in from the left.
2. The line slams in.
3. The bonus rows drop in one after another.
4. The top number counts up to the total.
5. It holds 3.4 s, then fades.

A new splat starts it over.

## What changed in Studio

### Templates (`make_live.lua`, one undo step)

| Where | Change |
|---|---|
| `StarterGui.UI.CombatTextScreen` | Now a copy of `Drafts.GameplayPolishingScreen2` without its weapon slots (DamageNumbers + PointsFeed). It keeps the old screen's DisplayOrder / IgnoreGuiInset / ScreenInsets / ZIndexBehavior / ResetOnSpawn. |
| `StarterGui.UI.Drafts.CombatTextScreen_Group317` | The previous live combat text (Group 317), kept as a backup. |
| `StarterGui.UI.GameplayHUDScreen.Screen.Abilities` | New, from the draft's `Weapons`. See the slot parts below. |
| `GameplayHUDScreen.Screen.SpecialPrompt` | Position, and the `TouchPosition` attribute, moved above the bar. |

**Abilities slot parts** (Ability1Btn-3Btn), in Z order:
1. Plate
2. Icon
3. Cooldown (clips descendants) > Shade (the plate's shape, black, 30 % see-through)
4. Seconds (FredokaOne, dark stroke)
5. Lock (the shop's padlock)
6. KeyHint > Keycap > Key

All anchors are 0.5, 0.5. `StarterGui.UI` still has 12 screens.

### Scripts (new checksums; the checksum is `(h*31 + byte) mod 2^32` over the source)

| Script | Before | After | What |
|---|---|---|---|
| `ReplicatedStorage.Shared.Modes.KillRewards` | new | 701702982 | The coins one splat earns, shared by the payout and the feed. |
| `MatchHud.Screens.AbilityBar` | new | 3247236137 | The ability slots. |
| `MatchHud.Screens.CombatTextScreen` | 764085339 | 4112358020 | Rewritten: per-enemy numbers + points feed. |
| `UIController.MatchHud` | 1135417782 | 2761359616 | Builds and steps the AbilityBar, feeds OnHit / OnKill (with KillRewards); the old OnPoints call is gone. |
| `MatchHud.Store` | 544883104 | 3808298085 | `SpecialLockedUntil` from the combatant attribute. |
| `Shared.Types.Keys` | 2788045748 | 4059997735 | Attribute `SpecialLockedUntil`. |
| `Shared.Config.SpecialConfig` | 885818015 | 341857323 | `Lock = { Seconds = 5 }`. |
| `Shared.Config.ProgressionConfig` | 2543609831 | 3494374196 | See the ProgressionConfig notes below. |
| `Shared.Types.Match` | 1768440652 | 2081422255 | `CombatantResult.Headshots / Dominations`. |
| `ProgressionService.Rewards` | 842311507 | 2268766576 | Pays `Headshots × PerHeadshot + Dominations × PerDominating`. |
| `MatchService.MatchMachine` | 3593576914 | 1603259247 | Counts Headshots and Dominations per combatant (the streak resets when splatted); adds both to the result rows. |
| `SpecialService` | 2055672485 | 1504749294 | See the SpecialService notes below. |

**ProgressionConfig**
- `Currency.PerHeadshot = 3`, `Currency.PerDominating = 5`.
- `KillBonuses.DominatingStreak = 3`.
- Stat caps for `Headshots` and `Dominations`.

**SpecialService**
- The 5 s lock is set on every spawn and after every use (End / Cancel). It is cleared when a match loads.
- `submitUse` rejects `"Locked"`, but only while a match is live, so Edit-mode tools and the old tests are
  unaffected.
- New: `GetLockedUntil(id)`.
- Spec hooks: `_SetLockEnforced`, `_SetLockedUntil`.

`MatchHud` and `MatchHud.Store` are under `StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController`.
`Rewards`, `MatchMachine` and `SpecialService` are under `ServerScriptService.Server.Services`.

### Tests (`ServerStorage.Tests`)

| Spec | Before | After | What |
|---|---|---|---|
| `Data/KillRewards.spec` | new | 857599665 | Splat / Headshot / Dominating amounts, mode rates. |
| `Hud/HudScreens.spec` | 3954114930 | 3666874792 | New CombatTextScreen tests (numbers, feed) + AbilityBar tests. |
| `Data/Rewards.spec` | 604593324 | 3394720633 | Kill-bonus currency. |
| `Match/MatchMachine.spec` | 1071337213 | 2411432443 | Headshot / Dominating counting. |
| `Specials/Integration/SpecialLive.spec` | 3321097517 | 1781814390 | The lock rejects, then expires. |
| `Modes/TurfWar/TurfWarMatchFlow.spec` | 2367707833 | 2886630262 | Expects the new zero `Headshots` / `Dominations` fields. |

**Full suite: 3276 passed, 0 failed, 88 skipped.** On the first full run `Lobby/LobbySpawnShine` failed. That
was a timing flake: re-run alone it passed 4/4.

## Playtest

The playtest was a real rotation round: Team Deathmatch on Tidewater Plaza against bots. It used the Studio
player, with a client log every 0.2 s.

**Ability bar**
- At spawn: Seconds counted 5, 4, 3, 2, 1 while the shade drained (Cooldown 0.75 → 0.03 of the slot). The key
  cap showed F (Y on gamepad; no cap on touch), and slots 2-3 showed the padlock.
- After the lock: the shade covered the part of the gauge not charged yet. It stayed dark (charge 0.05) or
  showed half (charge 0.53).
- At charge 1: no shade (Ready).
- After each respawn: the countdown again.
- While splatted: hidden.

**Damage numbers**
- One number per enemy, beside it, adding up with each hit: 34 → 68 → 102 → 136 → 170.
- Its colour changed with each hit, for example 24 White → 39 Gold (a head hit) → 48 White.
- It turned **Red** on the splat, then hid after the kill hold.

**Points feed**, with the count-up each time:

| Splat | Feed |
|---|---|
| Chloe34 | "+5p Eliminated Chloe34" + "+3p Headshot", counting up to +8p |
| copperocean | "+5p Eliminated copperocean" |
| mochi717 (the 3rd splat since the last respawn) | "+5p Dominating!", counting up to +10p |

Settled, the kill line ends at x 1893 of 1919. During the 0.2 s slam (1.7× → 1×) it briefly runs past the right
edge; see `playtest_kill_feed.jpg`, which caught it mid-slam.

**Layout**

| Device | Bar | SpecialPrompt |
|---|---|---|
| PC / gamepad | y 802-975 | ends at y 774 |
| Touch | y 712-834, above the weapon row (y 848-1011) | ends at y 685 |

**Console**: no errors from the new scripts. My scripted movement gave the Studio test profile Weapon.Muzzle /
Movement.Speed "Watch" security scores; this is Studio only.

Screenshots: `playtest_bar_pc.jpg` (PC bar, slot 1 charging), `playtest_kill_feed.jpg`, `playtest_touch.jpg` (touch layout).

## Files here

| File | What |
|---|---|
| `make_live.lua` | The template changes. It refuses to run twice. |
| `code/patch_server.py`, `code/patch_client.py`, `code/patch_specs.py` | Exact-text edits: `*.before.lua` → `*.lua`. |
| `code/*.patch` | The diffs. |
| `code/AbilityBar.lua`, `code/CombatTextScreen.lua`, `code/KillRewards.lua`, `code/KillRewards.spec.lua` | Whole files. |
| `code/checksums.json` | Before / after checksums. |
| `code/push.lua` | Pushes everything from `localhost:8803` (serve `code/` with `python3 -m http.server 8803`). It refuses if any script changed in Studio, and checks that every source compiles. |
| `code/received/` | Untouched copies of related scripts pulled from Studio. |

**If InkSync / Rojo overwrites a script:**
1. Serve `code/` on port 8803.
2. Run `push.lua` (execute_luau, Edit mode). It re-applies any script that is at its "before" checksum.

## Roll back

1. **Templates.** In Studio Edit mode:
   - Delete `StarterGui.UI.CombatTextScreen`.
   - Move `Drafts.CombatTextScreen_Group317` back to `StarterGui.UI` as `CombatTextScreen`.
   - Delete `GameplayHUDScreen.Screen.Abilities`.
   - Put `SpecialPrompt` back. Its old values are printed by make_live.lua; the previous PC position was the
     design's.
2. **Scripts.** Push the `*.before.lua` files. The old CombatTextScreen binds only Group 317. The old MatchHud
   calls `OnHit(damage, …)` / `OnKill(id, name, now)` / `OnPoints`.
3. **New modules.** Delete `KillRewards`, `AbilityBar` and `KillRewards.spec`.
