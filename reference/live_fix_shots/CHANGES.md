# Live fix: shots (2026-10-12)

The user approved this fix: "Shots: stop rejected hits — allow for the shooter moving fast (jump pads, falls, ping) when checking where a shot came from, and accept shots that arrive bunched after a hiccup."

It fixes items 3 and 4 of `reference/live_audit_2026-10-12/FINDINGS.md`. It was done in the WIP place (Studio, Edit mode) by one of several parallel fixers.

## What changed and why

### 1. Origin checks allow for a lagging server view (FINDINGS item 3)

**Before:**
- `WeaponService.validateOrigin` only searched the shooter's chest history backwards, plus the current root.
- Tolerance was 8.32 studs: `MaxMuzzleOffset` 6.32 + `MuzzleSlack` 2, and the real muzzle is about 2.24 studs from the chest.
- `BombService` compared a throw origin with the history only, with a tolerance of 6 studs (`MaxOriginOffset`).
- When the server's copy of a moving player trailed the client, legit shots and throws were rejected as `Weapon.Muzzle` / `Bomb.Origin`. `Bomb.Origin` is Plausibility evidence. Examples: a jump-pad launch at about 89 studs/s, falls up to 160, dolphin jumps at 47, ping jitter.

**Now:**
- When the history alone refuses an origin, it is also judged against the shooter's newest chest, carried forward along the server-observed velocity.
- The carry lasts one-way latency + `OriginLeadSlack` seconds.
- If the origin is within the old tolerance of that carried path, it is accepted:
  - 8.32 studs for shots;
  - 6 studs for throws, measured from the throw's chest point.
- The new helper `FireValidator.LeadPoint(from, velocity, lead, maxDistance, point)` is pure maths, shared by both services.

**Limits:**
- One-way latency = `Player:GetNetworkPing()/2`. This is the existing `oneWayLatency` rule. BombService got its own copy plus `:_SetLatencyOverride` for specs.
- The velocity is measured from the hit history over `OriginLeadVelocitySpan` = 0.1 s, never from the client-replicated velocity.
- The carry time is `clamp(oneWay + 0.1, 0, OriginLeadMax = 0.35 s)`.
- The carry distance is capped at `OriginLeadMaxDistance` = 36 studs. So the furthest accepted shot origin is 36 + 8.32 studs ahead along the shooter's own observed motion.
- No carry through a wall: the line from the newest chest to the carried point must be clear. For shots this is `ProjectileService:IsLineBlocked`; for throws it is BombService's world query.
- Bots have no carry, because their positions are the server's.

**Shots:**
- The carried chest also feeds the W1 height cap (top = the higher of it and the history's highest chest).
- It is also where the line of sight starts.

**Throws:** the newest root position now also counts. Before, it was only the fallback when there was no history.

**Examples:**

| Case | Carry time | Distance covered |
|---|---|---|
| Ping 200 ms, jump-pad launch | 0.2 s | 17.8 studs |
| 160 studs/s fall, ping 300 ms | 0.25 s | 40, capped at 36 |
| Any ping of 500 ms or more | 0.35 s (the cap) | — |

### 2. Bunched shots after a hiccup pass (FINDINGS item 4)

**Before:** the `FireValidator` arrival budget was a fixed `interval × (1 + BurstShots)`, which is 4 intervals:
- 0.4 s for the InkAK;
- 0.264 s for the Gyre Splatling.

After any longer hiccup, the queued shots were rejected as `Weapon.FireBurst`.

**Now:**
- The capacity is `interval × (1 + BurstShots) + min(arrival gap since the last accepted shot, BurstSeconds)`.
- `BurstSeconds` = 1, which equals `NetworkConfig.MaxClientTimeSkew`. Shots older than that fail ClockSkew anyway.
- A fresh entry (first shot, or after `ResetRate` on a respawn) counts as a full gap.
- Credit earned in a gap is spent shot by shot. The cap never drops below the credit left, and nothing refills above it.
- So a stream with no gaps keeps the old BurstShots + 1 burst. The ClientTime spacing check (`FireRate`) and the clock window still hold the gun's real fire rate.
- Example: a 0.8 s hiccup now passes all 8 queued InkAK shots and all 12 queued Splatling shots. Before, 4 of each passed.

## Files

Checksums are `(h*31+byte) mod 2^32` of the full source. `before/` and `after/` hold exact copies, and `edits/` holds the exact-string edit lists that were applied.

| Script | Before | After | How |
|---|---|---|---|
| ServerScriptService.Server.Services.WeaponService | 2888397805 | 1490190557 | multi_edit (6 edits) |
| ServerScriptService.Server.Services.WeaponService.FireValidator | 1536770521 | 3556186968 | multi_edit (7 edits) |
| ServerScriptService.Server.Services.BombService | 2897467928 | 2944602969 | multi_edit (5 edits) |
| ReplicatedStorage.Shared.Config.WeaponConfig | 685420078 | 3730636480 | multi_edit: Validation gains BurstSeconds, OriginLeadSlack/Max/MaxDistance/VelocitySpan |
| ReplicatedStorage.Shared.Config.SubWeaponConfig | 3424447293 | 712225279 | multi_edit: Validation gains the same four OriginLead fields |
| ServerStorage.Tests.Weapons["FireValidator.spec"] | 3767604999 | 3604044814 | checksum-guarded UpdateSourceAsync |
| ServerStorage.Tests.Security["WeaponTiming.spec"] | 471762492 | 3919646211 | checksum-guarded UpdateSourceAsync (see below) |
| ServerStorage.Tests.Weapons.Integration["WeaponLive.spec"] | 12608444 | 2363804703 | checksum-guarded UpdateSourceAsync (playtest-only spec, not run) |
| ServerStorage.Tests.Weapons["OriginLead.spec"] | new | 768379972 | created |

**BombService** now requires `script.Parent.WeaponService.FireValidator`, a pure module. It does not depend on WeaponService and does not change the load order.

## Specs

**FireValidator.spec:**
- The old "caps it at BurstShots + 1" test was replaced by:
  - a 0.8 s hiccup for the InkAK: 8 of 8 accepted;
  - a 0.8 s hiccup for the Gyre Splatling: 12 of 12 accepted;
  - a burst of more than BurstSeconds, capped with FireBurst;
  - a stream with no gap, which keeps BurstShots + 1;
  - a sustained stream at twice the fire rate, where 20 of 40 are refused as FireRate.
- The spammer test now runs CheckClock first, like WeaponService. Its bound is (2 s + MaxFutureSkew) / interval + 1.
- New tests for `LeadPoint`.

**OriginLead.spec** (new, Edit mode, fresh module copies with stand-ins):
- Accepted:
  - a shot 0.15 s into an 89 studs/s launch, 13.35 studs above the server's copy;
  - a shot 30 studs ahead in a 160 studs/s fall.
- Refused as Muzzle:
  - the same launch shot from a bot;
  - an origin 20 studs off the path;
  - an origin past the 36-stud cap;
  - a carry through a ceiling;
  - a standing shooter's origin 13 studs up.
- Throws: the launch throw passes the origin check and reaches the ink check (`NoInk`). A bot's throw, one 20 studs off the path and a standing thrower's raised throw are refused as Origin.

**WeaponTiming.spec** (Security; reported by the security fixer):
- Its FireBurst test used a fresh entry, which now counts as a full gap, so its 10-shot burst no longer overflowed.
- It now fires 2 s steadily, then sends 10 shots together right behind the last one. Some are refused, and every refusal is still FireBurst.

**WeaponLive.spec** (playtest only): the 40-request spam is now bounded by spacing and the clock window, not BurstShots + 1. Not run, because playtests are not allowed for this fixer.

**Results (Edit mode, filtered):**

| Filter | Passed | Failed | Skipped |
|---|---|---|---|
| Weapons | 265 | 0 | 11 |
| Bombs | 23 | 0 | 1 |
| Security | 83 | 0 | 3 |
| Bots/BotWeaponServer | 6 | 0 | 1 |

`Weapons/FireValidator` 17/0, `Weapons/OriginLead` 12/0 and `Security/WeaponTiming` 8/0 are included in those.

## Rollback

- **Quick switches (config only):**
  - `WeaponConfig.Framework.Validation.BurstSeconds = 0` restores the old fixed burst capacity exactly.
  - `OriginLeadMax = 0` (in WeaponConfig and/or SubWeaponConfig) turns the carry off. `LeadPoint` returns nil for a lead of 0. The throw check would still count the thrower's newest position.
- **Full rollback:**
  - Push `before/*.lua` back over each script, checking each one's "After" checksum first.
  - Delete `ServerStorage.Tests.Weapons["OriginLead.spec"]`.

## Live checks owed

These checks need a live server or a playtest:
- Shoot and throw while launching off a TestingMap jump pad, and while falling off a high ledge. Expect no `Weapon.Muzzle` / `Bomb.Origin` reports in the SecurityService log, and the hits land.
- Fire through a simulated hiccup (Studio Network > incoming replication lag, or a phone on a bad link). Expect no `Weapon.FireBurst` for hiccups under 1 s.
- Run the WeaponLive spec ("Weapons/Integration" through the DevBridge in a playtest), with the new spam bound.
- Unverified: the launch onset, the first approximately (server trail - remote latency) seconds after a launch. There the server has not seen any motion yet, so there is nothing to carry. Shots in that sliver can still be refused.
