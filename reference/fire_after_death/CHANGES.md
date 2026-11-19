# Gun keeps firing after death / respawn (WIP place, 2026-10-08)

User report: "when a user is shooting and first dies, the gun consistently continues to fire after death and when
the user respawns".

## Cause (reproduced in a playtest)

Hold LMB (Ink AK), die in the sea while firing, keep holding: shots stopped at the death (state Dead, CanFire
false), but the frame the respawn made the weapon usable (state KidAir) the still-held Fire input pulled the trigger
again and the gun fired until release (log: 191 shots at death, 264 after ~10 s of the new life). Releasing during
the death screen was delivered fine (no lost release), so the fix is about the held trigger crossing lives.

## Fix

A new life starts with the trigger up:
- `StarterPlayer.StarterPlayerScripts.Client.Controllers.WeaponController.TriggerGate` (new, pure): shut while not
  alive (dead, respawning, not deployed); opens when Fire is up while alive, or on a physical press while alive.
- `WeaponController`: steps the gate every frame (`CharacterController:IsAlive()`, `IsDown("Fire")`); `syncTrigger`
  and the `FirePressed` handler only pull the trigger through an open gate. The DevBridge `Trigger` override still
  bypasses it. DevBridge `State` reports `TriggerOpen`.
- `ServerStorage.Tests.Weapons["TriggerGate.spec"]` (new): 4 tests.

Side effect (intended): Fire held while deploying from the lobby no longer fires on spawn until it is pressed again.

## Checksums

WeaponController 3899333938 -> 1803918850 (the base was the UI-tweening session's idle top-up version);
TriggerGate 4002260772; TriggerGate.spec 770981305. Sources: code/base, code/new.

## Verified

- Edit mode: TriggerGate 4/0, Weapons 176/0 (10 skipped), InputCamera 100/0, CrossPlatform 80/0.
- Playtest: held LMB through a sea death and the respawn -> 0 shots for 3 s after the respawn (82 -> 82); release
  then press -> the gun fired (82 -> 91).
