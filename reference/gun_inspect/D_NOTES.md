# Gun inspect, stream D (the server): notes

2026-10-10. Studio `5d805943-…` (place WIP), Edit mode only. Every write went through the checksum protocol. Inside
`execute_luau`, `TryBeginRecording` returns nil because the MCP call already holds a recording, so the writes ran
without one, as WORKPLAN rule 5 allows. No recording was left open. The scratch attribute
`ServerStorage.DevTools.DInspectSpecs` was removed afterwards.

## What changed

| Script | Before → after (checksum, bytes) | Copies |
|---|---|---|
| `ServerScriptService.Server.Services.WeaponService` | 1186887363 (73931) → **2619581007** (79881) | `code/D/before/`, `code/D/after/` |
| `…WeaponService.InspectRules` (new ModuleScript, pure) | none → **2867326987** (4747) | `code/D/after/` |
| `ServerStorage.Tests.Weapons["InspectServer.spec"]` (new, Edit mode) | none → **452348914** (20857) | `code/D/after/` |
| `ServerStorage.Tests.Weapons.Integration["InspectLive.spec"]` (new, Play mode) | none → **2905388570** (12440) | `code/D/after/` |

The live WeaponService matched the snapshot before the edit. Every change in it is marked `(2026-10-10, gun inspect)`.

### WeaponService, in short

- **Schema.** `validateAction` `oneOf` gains `"BeginInspect"` and `"EndInspect"`. Net uses the same validator, so the
  remote accepts them too.
- **BeginInspect.** It runs after the shared Seq, equipped-gun (`WeaponId == definition.Id`; the grenade slot has no
  definition, so it is refused) and clock checks. Then `InspectRules.CanBegin` checks, in this order:
  1. `ControlsLocked`: the same `MatchPhases` lock the reload path uses.
  2. `Dead`.
  3. `CannotFire`: a non-CanFire state, or no root part.
  4. `Reloading`: `Arsenal.Reload` exists.
  5. `Zoomed`: `ZoomSince` is set.
  6. `Spacing`: the latency-bounded start comes less than `InspectConfig.Server.MinSpacing − TimingSlack` (0.5 − 0.03 s)
     after the last accepted start.

  If accepted: `record.InspectAt = start` and `InspectEndsAt = arrival + InspectConfig.Duration`, written with
  `setAttribute` (publishArsenal style).
- **Refusals** report category `"Weapon.Inspect"`. The `Weapon.` prefix puts it in the Noise class, so SecurityConfig
  needs no change.
  - `Low` for Reloading, Zoomed and Spacing. The client's own gate predicts these.
  - `Info` (weight 0, logged only) for ControlsLocked, Dead and CannotFire. These are races, and `submitFire` doesn't
    report them at all.
  - NotEquipped, ClockSkew, Sequence and Malformed keep their existing shared categories.
- **InspectEndsAt is cleared (nil) by:**
  - `EndInspect`. It is accepted right after the Seq check, for any gun and any clock, because it may trail a slot
    switch. Clearing a cosmetic is harmless.
  - A fresh fire request for the gun in hand. It clears after the Seq, equipped and clock checks, whatever the shot
    checks then decide, because the trigger press already ended the inspect on the shooter's screen.
  - `BeginPrimary`, `EndPrimary`, `Secondary` and `BeginZoom` for the gun in hand (`InspectRules.EndingActions`).
  - A reload start (`submitReload`).
  - `activate()`, which covers a slot switch and every equip.
  - `ResetCombatant`, which covers specials, rounds and the match start.
  - `onCharacterSpawned`, on every (re)spawn.
  - A new Heartbeat step, `stepInspects`, run after `stepReloads`. It clears the inspect once `IsOver`: it expired, or
    the combatant died, can't fire (squid, roll, Super Jump, special lock, admin freeze), lost its character, or the
    controls locked (match end or reset).

  DamageService, RespawnService, SpawnService and BotService are untouched. Bots never send the action.
- **Spec-only hook:** `WeaponService:_StepInspects(time?)`.
- Every existing path (fire, zoom, reload, switch, slots) behaves as before. The only additions are a nil check on
  `record.InspectEndsAt` in hot paths and the two new actions.

## Specs and results (Edit mode, my filters only)

| Filter | Result |
|---|---|
| `Weapons/InspectServer` (new) | **24 passed**, 0 failed |
| `Weapons/` (includes the new spec; the Play-mode specs skip, InspectLive loads and skips) | **231 passed, 0 failed, 10 skipped** |
| `Damage/NoClientDamage` | **3 passed** |
| `UIKit/Contracts` | **9 passed** |

- **`Weapons/InspectServer` covers:**
  - every refusal and their order;
  - the spacing boundary, with and without slack;
  - server spacing ≤ client `RestartSpacing`;
  - the category resolving to the Noise class, and the severities;
  - `EndingActions` and `IsOver`;
  - on a fresh WeaponService copy with CharacterService stand-ins (the RefillAmmo pattern): publish, every refusal,
    every clear (EndInspect for another gun or clock 0, a refused shot still clears, the four gun actions, EndZoom
    doesn't clear, a reload start but not a refused reload, a switch but not to the same slot, equip, ResetCombatant,
    the Heartbeat step for expiry, death, Super Jump and no root, while jumping or enemy ink keep it);
  - a player's refusals reported as Low / Info through a stubbed `SecurityService.ReportViolation`, and a bot's never.
- **RemoteFuzz** (read, not run): the `RequestWeaponAction` template (Seq 1000000, `"EndPrimary"`, ClientTime 0) is
  still refused, by an uncommitted SequenceJump before any inspect branch. No hostile mutation can produce
  `"BeginInspect"` / `"EndInspect"`. No new remote, so no template change.
- **`Weapons/Integration/InspectLive`** is written and compiles, and it loads and skips in Edit mode. It has **not been
  run**: that's the lead's job, in a playtest.

## How the lead verifies it (playtest)

1. **Run the live spec** from the Server datamodel, through the DevBridge, while the controls are unlocked:
   `game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Weapons/Integration/InspectLive" })`.
   - It takes about 12 s.
   - It checks the bot publish, Spacing, the refusals, and the clears by a real shot, a reload, a switch, BeginZoom,
     ResetCombatant, a `DamageService:Kill` splat, a respawn and expiry.
   - With the Studio player alive, armed and unzoomed, it also runs the Net path: BeginInspect, a refused restart
     reported once as `Weapon.Inspect`, and EndInspect. Otherwise it prints "Net path not exercised".
2. **Watch the attribute by hand** while pressing V (Server or Client datamodel):
   ```lua
   local RS = game:GetService("ReplicatedStorage")
   local Keys = require(RS.Shared.Types.Keys)
   local out = {}
   for _, record in RS[Keys.Instances.CombatantsFolder]:GetChildren() do
       local v = record:GetAttribute(Keys.CombatantAttributes.InspectEndsAt)
       if v then table.insert(out, record.Name .. string.format(" ends in %.2f s", v - workspace:GetServerTimeNow())) end
   end
   return table.concat(out, "\n")
   ```
   It should read about 3.0 right after V. It disappears on fire, R, 1/2/3, RMB, squid, death, or after 3 s.
3. **No false positives.** In normal play, including mashing V and V right after a shot, the output should show no
   `[Security] Low Weapon.Inspect …` lines. If it does, B's gate and the server rules disagree (see REQUESTS).

## Rollback

Restore in this order, so nothing is ever required while missing:
1. WeaponService source ← `code/D/before/ServerScriptService.Server.Services.WeaponService.lua` (1186887363), with
   `ScriptEditorService:UpdateSourceAsync`.
2. Delete both specs: `Tests.Weapons["InspectServer.spec"]` and `Tests.Weapons.Integration["InspectLive.spec"]`.
3. Delete `WeaponService.InspectRules`.

The lead's InspectConfig, Keys and Combat contracts can stay. The old service doesn't read them. The new module only
exists in Studio, so an InkSync/Rojo sync from disk would drop it: the copies are in `code/D/after/`.

## Open points (deliberate choices, easy to change)

1. **Spacing** uses the latency-bounded ClientTime with the `TimingSlack` tolerance (effective 0.47 s), the way switch,
   reload and fire times are compared.
   - An honest client's 0.5 s restarts are never refused by network jitter.
   - A forger gains at most a burst of about 3 starts within the future-skew and allowance window, then 2 per second.
   - The cost is cosmetic: one attribute write each.
   - Pass slack 0 in `beginInspect` for strict 0.5 s.
2. **`InspectEndsAt = server arrival + Duration`**, not ClientTime + Duration. Remote viewers' motion runs about one
   one-way latency behind the local one, and the elapsed time is never negative.
3. **The server does not check** the switch draw (`Arsenal.ReadyAt`) or a busy archetype (charging). The client gate
   covers those, and a switch already clears the inspect.
4. **Clears beyond the letter of the task:** any can't-fire state, losing the character, the controls lock, the
   Begin/EndPrimary and Secondary actions, and a refused-but-fresh fire request. All of these follow "whenever the gun
   is used or the player stops being able to fire".

## REQUESTS

- **B (WeaponController / InspectGate / WeaponClient):**
  - (a) Stamp BeginInspect's `ClientTime` at the press, as `_queueZoomAction` does.
  - (b) Apply `InspectConfig.RestartSpacing` between **any** two BeginInspect sends, including a fresh start right
    after a cancel (for example fire, then V within 0.5 s). Measure it on the same clock as ClientTime. Otherwise the
    server refuses it as `Spacing` (Low report) and other players miss that inspect.
  - (c) Treat a pending automatic reload as "reloading". The server's `Arsenal.Reload` exists from the shot that
    emptied the magazine, even though the reload starts `AutoReloadDelay` later.
  - (d) Send EndInspect on every cancel. The server already clears on a fire request, a gun action, a reload, a switch,
    death and the can't-fire states, but not on the map, menus or a special that keeps CanFire. Any WeaponId and any
    clock are accepted.
- **A (CharacterVisualController):**
  - Clamp `elapsed = Duration − (InspectEndsAt − GetServerTimeNow())` to `[0, Duration]`.
  - The attribute is also cleared to nil at expiry, on the Heartbeat: treat nil as "end", a no-op when the motion has
    already finished.
- **Lead:**
  - Add `Weapon.Inspect` (class Noise, via the prefix) to the category list in `Documentation/SECURITY.md`, if that doc
    is maintained.
  - `Security/Playtest/NoFalsePositive` would count `Weapon.Inspect` reports if V is used during its run.
  - Add the stream D entry in `CHANGES.md`.
