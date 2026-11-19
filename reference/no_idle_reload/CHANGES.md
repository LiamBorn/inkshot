# No idle reload: each gun keeps its own rounds (WIP place, 2026-10-11)

User request (bug #6), with screenshot 3 ("RELOADING" under the crosshair after a short pause in firing):

> Remove the thing if you shoot and u stop for a second it starts auto reloading. reloading is per each gun and
> keeps their ammo as it is okay.

## How it worked before

- **Ink tank vs magazines.** Every Ivory gun has `WeaponConfig ... Magazine = { Size, ReloadTime, InkPerRound }`.
  Shots spend rounds from the magazine, not ink. A reload, when it completes, takes `InkPerRound x the rounds it adds`
  from the ink tank (`PlayerConfig.Ink`: Max 100). The tank refills the Splatoon way: 42/s swimming, 9/s in kid form
  0.9 s after the last ink use, 4.5/s as an exposed squid. The Ink Grenade slot has no magazine. It is thrown from the
  tank (`InkCost` 50).
- **Per-slot ammo already existed.** `Shared/Weapons/Arsenal` keeps `Ammo` per slot. `Arsenal.Switch` only cancels a
  running reload, and `WeaponService` (server) runs the same rules. The record attribute `Ammo` is the active slot's
  count.
- **Server reloads:** only (1) the automatic reload of a magazine its shot just emptied (`Magazine.AutoReloadDelay`
  0.2 s later) and (2) `RequestReload` from a client or a bot. The server had **no idle refill of its own**.
- **The bug was client-only.** `WeaponController.stepArsenal` had an "idle top-up", added 2026-10-08
  (reference/ammo_refill), so the HUD gauge would refill before it hid. It worked like this:
  - 0.6 s (`IDLE_TOP_UP`) after the last shot, with Fire released, not zoomed and not inspecting, a part-used
    magazine requested an ordinary reload, just like pressing R.
  - Because a gun you switch to was last fired long ago, the same rule also reloaded a part-used gun right after a
    switch. That was the "refill on swap".
- **Manual reload exists.** R, pad X and the touch RELOAD button (InputConfig `Reload`, `InputController.ReloadPressed`)
  go to `startReload`. Firing with an empty magazine also reloads it.
- **Respawn:** `Arsenal.Refill` on the server (`WeaponService` onCharacterSpawned) and in the prediction
  (`ArsenalPredictor:Respawn`). Every magazine is full and slot 1 is active. `CombatantStore` sets the ink tank to
  `Ink.Max`.

## What changed

### NEW `StarterPlayer.StarterPlayerScripts.Client.Controllers.WeaponController.AutoReload` (pure, 1724146451)

- `AutoReload.ShouldStart(facts)` is the one rule for a reload the player didn't ask for.
- It returns true only for an **empty** magazine in hand, when no reload is running or already due, at most every
  `AutoReload.RetryInterval` (0.5 s; this was `AUTO_RELOAD_RETRY`).
- A part-used magazine never reloads by itself.

### `WeaponController` 2836425432 → **1364421816** (5 exact edits)

- The idle top-up block in `stepArsenal` and the `IDLE_TOP_UP` constant are removed.
- The empty-magazine automatic reload now goes through `AutoReload.ShouldStart`. Its behaviour is unchanged.
- `AUTO_RELOAD_RETRY` moved into AutoReload. A `require(script.AutoReload)` was added.
- The header docs were updated: the Wave H paragraph, and the inspect line that said the top-up waits for it.
- Not touched: the trigger, zoom, the aim-assist range, the forcefield, `startReload`, `selectSlot`, `OnEmptyClick`,
  the reload after the emptying shot (`pendingAutoReload`), and the DevBridge.

### Doc-only header notes (no code change)

- `ReplicatedStorage.Shared.Weapons.Arsenal` 3648801992 → 3994312839.
- `ServerScriptService.Server.Services.WeaponService` 2619581007 → 3536508058.

### Specs

- **NEW** `ServerStorage.Tests.Weapons.AutoReload.spec` (1337072628, 6 tests). It covers:
  - the rule itself;
  - 30 s idle after a burst: no reload, no ink paid;
  - switching AK ↔ Pistol ↔ Grenade both ways keeps each count exactly;
  - R refills only the gun in hand, from the tank;
  - a switch mid-reload adds nothing;
  - an emptied gun still reloads: after its last shot, when switched back into hand, and once a dry tank can pay;
  - a respawn refills all.
- `Tests.Hud.HudPolish.spec` 1475797655 → 3794700834: comment only, at the gauge test's "part-used, it stays up"
  line. It no longer says the gauge refills on its own.
- No existing spec pinned the idle top-up. WeaponController itself isn't spec-loaded, which is why the rule moved
  into a pure child.

## Choices

- **Ink tank regeneration is kept.** It's the Splatoon reserve that pays reloads and grenades, not the gun's
  "RELOADING". Removing it would make grenades (50 ink) and reloads run dry for the whole life.
- **An empty magazine still reloads by itself.** This covers the emptying shot, an empty gun switched into hand, and
  an empty gun whose tank refilled. The task said to keep it.
- **The HUD gauge** is left as it was: it stays up while the gun isn't full, then hides 2 s after it's full.
  - Since nothing tops it up any more, a part-used gun's gauge now stays beside the crosshair until the player
    reloads.
  - Alternative: hide it 2 s after the last shot even when part-used. That's a one-line change in
    `GameplayScreen._stepTank`: drop the `if not self._tankFull` clamp.
- **Bots are untouched.** An idle bot still reloads below `BotConfig.Weapons.TacticalReload` (0.5): the bot "pressing
  R".

## Verified (Edit mode)

| Filter | Passed | Failed |
| --- | --- | --- |
| Weapons/AutoReload | 6 | 0 |
| Weapons/Arsenal | 13 | 0 |
| Weapons/TriggerGate | 4 | 0 |
| Weapons/InspectGate | 22 | 0 |
| Weapons/RefillAmmo | 3 | 0 |
| Hud/HudPolish | 19 | 0 |

WeaponController and AutoReload compile (loadstring). Not playtested live yet.

## Rollback

All edits are small hunks. `../no_idle_reload.diff` is the unified diff of the four edited scripts.

1. `WeaponController`: re-apply the `-` side of its hunks. That restores `AUTO_RELOAD_RETRY`, `IDLE_TOP_UP` and the
   two `if` blocks in `stepArsenal`. Remove the `require(script.AutoReload)` line. `code/before/WeaponController.lua`
   is the exact pre-change source (checksum 2836425432). Only overwrite the whole file if the live checksum is still
   1364421816. Otherwise apply the hunks by exact string, because other sessions edit this file.
2. Delete `WeaponController.AutoReload` and `Tests.Weapons.AutoReload.spec`.
3. Optional: revert the comment hunks in Arsenal, WeaponService and HudPolish.spec.
