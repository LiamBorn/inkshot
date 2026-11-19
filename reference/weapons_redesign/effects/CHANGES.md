# Passive effects LIVE (2026-10-13)

The user asked: "turn on the passive effects now". This implements PLAN.md §5.4 (the WeaponTuning layer) and turns
`PassiveConfig.EffectsEnabled` on.

## How it works
- `ReplicatedStorage.Shared.Weapons.WeaponTuning` (new) works out a gun's derived definition: its WeaponConfig /
  SubWeaponConfig entry with the PassiveConfig mods applied. The result is memoised and frozen. Pistol "SwitchTime"
  is a new per-weapon field; the default is `Framework.Slots.SwitchTime`.
- **Server, WeaponService:**
  - At every equip, `passivesFor` reads the player's profile `Passives` and keeps only those that the gun's
    `WeaponKills` still unlock (`WeaponTuning.unlocked`). Bots get none.
  - The result is stored on `record.Passives` and published on the combatant record as `Passives_<Slot>`
    (comma list).
  - `Arsenal.new(slots, passives)` builds each slot's magazine, reload, FireInterval and SwitchTime from the derived
    definition.
  - `activate` runs the gun in hand from the derived definition. Fire spacing, spread, pellets, charge, zoom,
    falloff, range and splash all follow it, because the validators and ServerKit read `runtime.Definition`.
  - A respawn re-equips when the passives changed (equipped in the lobby, or a new unlock): "changes apply on the
    next spawn".
- **Server, BombService:** the thrower's grenade passives (record `Passives_Utility`) set the throw speed, fuse and
  blast radius. The derived definition rides on the bomb.
- **Client:**
  - WeaponController feeds `Passives_<Slot>` into `ArsenalPredictor.SyncSlots(slots, active, passives)`, which
    rebuilds on a change.
  - It equips the weapon with the derived definition and re-creates it when the passives change.
  - SubSpecialController and BombVisuals (`:DefinitionFor(ownerId, subId)`) draw the arc, the fuse ring and the
    blast with the owner's grenade passives.
- **Weapons screen:** with EffectsEnabled on, the stats card shows the tuned numbers and deltas, and the passive
  detail no longer says "(switches on soon)".

## Live switch (no code change)
Set the attribute `Enabled = false` on `ReplicatedStorage.Shared.Weapons.WeaponTuning` to play everyone on plain
numbers; clear it, or set it true, to turn the effects back on. The server and client read the same replicated
attribute. It takes effect at each equip / respawn.

## Scripts
| Script | Before | Live |
|---|---|---|
| Shared.Weapons.WeaponTuning (new) | — | 3870481458 |
| Shared.Weapons.Arsenal | 2461731230 | 3673475187 |
| Shared.Config.PassiveConfig | 769664528 | 189364867 |
| WeaponService | 1490190557 | 556825651 |
| BombService | 2944602969 | 2205760720 |
| WeaponController | 1364421816 | 2856687480 |
| WeaponController.ArsenalPredictor | 3490403675 | 162171289 |
| SubSpecialController | 2053030704 | 483383927 |
| SubSpecialController.BombVisuals | 133077051 | 2995628465 |
| Tests.Weapons.WeaponTuning.spec (new) | — | 3247475772 |

The before copies are in this folder (`*.before.lua`); the live copies are in `code/new/`.

## Tests
- Weapons/WeaponTuning 9/0; Weapons/Arsenal 13/0.
- Weapons 337/0 (11 skipped); Bombs 23/0; Combat 66/0.
- Full suite: 5237 passed, 1 failed, 92 skipped. The failure is Maps/TidewaterPlaza TestingMap, which was failing
  before this change.

## Live playtest (2026-10-13, user-approved)
- Studio profile, AK at 44 kills: Quick Mag equipped from the Weapons screen. The card shows "Reload 1.36 s" and no
  "(switches on soon)".
- Deploying through the Equip frame's SPAWN, the server re-equipped on spawn and published
  `Passives_Primary = "QuickMag"`.
- Reload measured live: the server's `ReloadEndsAt` came 1.360 s after the request (plain AK: 1.6 s), and the client
  prediction ended at the same moment.
- The console had no errors and no Weapon.* security reports for the test shots.
- Not covered live: grenade, RPG, Burst Rifle and Sniper passives. The profile's kills don't unlock them; the specs
  cover the numbers.
- Afterwards the profile was put back: `InventoryService:SetPassives(InkAK, {})`, loadout 3 selected.

## RemoteFuzz live (2026-10-13, user request)
- `DevBridge:Invoke("RunTests", { Filter = "QA/Integration/RemoteFuzz" })` in a playtest: 5 passed, 0 failed,
  0 skipped (2.3 s).
- The log shows the fuzzed RequestSetPassives rejected and reported ("Low Inventory.Passives: UnknownItem:
  QaNoSuchItem"). RequestMarkSeen drops unknown keys silently, by design.
- Only the expected [Security] lines appeared. The Studio player's security score rose to "Ignore" during the run;
  it is not enforced in Studio and the score is in-memory.
