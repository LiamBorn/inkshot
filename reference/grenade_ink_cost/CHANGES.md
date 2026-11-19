# Grenade: unlimited, half the ink tank per throw (2026-10-10)

User request (after reference/grenade_limit): "undo what you just did but 1. Keep the range of throwing a grenade.
2. ... change the grenade ammo back to how it was originally but ... when a user throws a grenade it'll use up 1/2 of
the ink ... (Users are able to infinity use grenades)". Asked: half the tank (50 %), not half of the old 55 cost.

Exact sources: `code/before` = live before this change (the grenade_limit push), `code/after` = pushed.

## Kept from grenade_limit
- `SubWeaponConfig ... InkGrenade.Throw.Speed = 72` (was 54), `Visual.ArcMaxBeads = 50`, `Bots` Min/MaxRange 24 / 80,
  and the spec numbers that go with them (Bombs/BombSim, Bombs/ThrowAndBlast speed, Bots/BombAim, Bots/UtilityAI 90).

## Reverted to the pre-limit sources (checksums equal the originals)
BombService, BotService, SubSpecialController, UIController, MatchHud, MatchHud.Store, MobileController, TouchView.
Removed: `PerLife`, `Keys.CombatantAttributes.GrenadesLeft`, MatchHud.Screens.GrenadeNotice, specs
Hud/GrenadeNotice + Bombs/Integration/GrenadeLimitLive. Nothing in the place mentions GrenadesLeft / GrenadeNotice /
GrenadeRefused / NoGrenades any more (only ThrowAndBlast's `expect(BOMB.PerLife).toBeNil()`, on purpose).

## New
- `InkCost` 55 -> 50 (half of PlayerConfig.Ink.Max 100): a full tank holds 2 throws; unlimited otherwise.
- `Bots.MinInk` 63 -> 58 (cost + 8, same margin).
- The lobby's grenade stat now reads "2 / tank" (WeaponStats: floor(100 / cost)).
- Specs: ThrowAndBlast (InkCost 50, PerLife nil), Combat/Arsenal + Weapons/Arsenal (50), Bots/UtilityAI (MinInk
  threshold from the rules), BombLive (comment only).

## Verification
- Edit: Bombs 23/0, Bots 114/0, Combat/Arsenal 15/0, Weapons/Arsenal 13/0, Hud 219/0, Lobby/ShopModel 17/0.
- Full suite after the push: 4373 passed / 1 failed (TestingMap validation, pre-existing) / 92 skipped. (A run that
  overlapped another session's playtest had 7 tween-timing flakes; they passed on re-run.)
- Not playtested live after this change (someone else was in Play mode). The live check is BombLive's
  "costs its ink" test: `RunTests { Filter = "Bombs/Integration" }` on the Server DevBridge.
