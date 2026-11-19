# Admin dashboard: commands helper (2026-10-14)

Contract: `../../CONTRACT.md` §2–§5. Plan: `../../../PLAN.md` §4, §5.2, §11 (every ★ chosen).
Studio: WIP, Edit mode only. No playtest was started or stopped.
Checksums are `(h*31+byte) mod 2^32` of the exact Source. `before/` and `after/` hold the files byte for byte.

## Scripts

### Changed (multi_edit hunks)

| Script | Before → after | What |
|---|---|---|
| `ServerScriptService.Server.Services.AdminService` | 1379162431 → 2782502468 | Header note. New local `startPowers()`: requires `PowerEffects` and calls `.Start()`, then `Powers.Start()`, inside a pcall that warns `[Admin]`. `AdminService:Start` calls it after `GetActions()`. |
| `ReplicatedStorage.Shared.Types.Keys` | 3399078766 → 2491367792 | `PlayerAttributes`: AdminGod, AdminInfInk, AdminExplosive, AdminSpeed, AdminJump, AdminFireRate, AdminAutoAim, AdminOneShot, AdminFastRespawn, AdminInfSpecial, AdminBigInk, AdminWeapon, AdminSpectate. `AdminAttributes` (on ReplicatedStorage): MatchClockPaused, BotsFrozen, RotationOff. |
| `AdminService.Commands.god` | 3926193309 → 151290384 | Now `PowerCommand.flag` with the God power. Args are `[players = me, bots too] [state]`. The Invulnerable watch moved to PowerEffects. A lobby target is armed instead of refused. The old texts are kept. |
| `AdminService.Commands.fly` | 691127557 → 451035706 | New `state` arg (`on`/`off`/`toggle`, default `toggle`). Toggle is the old switch. |
| `AdminService.Commands.weapon` | 2072845657 → 1519105987 | Players now accept bots. New `until` arg (`spawn` (the default, the old behaviour) or `changed`). `changed` also sets the Weapon power. A lobby target always gets `changed`. A bot only keeps it until its next spawn, and the answer says so. |
| `ServerStorage.Tests.Admin.PlayerCommands.spec` | 3836190663 → 1770101470 | The god block is now 3 tests that check the God power and attribute. The behaviour tests moved to PowerEffects.spec. The weapon lobby test now expects the weapon to be armed. |
| `ServerStorage.Tests.Admin.MovementCommands.spec` | 2110566672 → 1989081291 | The definitions loop allows fly's `state` Choice arg. |
| `ServerStorage.Tests.Admin.ForgedRequests.spec` | 813008030 → 336547903 | NAMES also has the 20 new or changed commands, so a non-admin is refused and reported for each. |

### New (whole-file pushes; I created them)

| Script | Checksum |
|---|---|
| `AdminService.PowerEffects` | 4123994437 |
| `AdminService.PowerEffects.PowerCommand` (the builder the power commands share; Commands may hold only command modules) | 660954245 |
| `Commands.infink` | 3989004161 |
| `Commands.explosive` | 409270107 |
| `Commands.oneshot` | 3383644823 |
| `Commands.bigink` | 3863739837 |
| `Commands.infspecial` | 1427526946 |
| `Commands.fastrespawn` | 926555347 |
| `Commands.autoaim` | 3438978844 |
| `Commands.speed` | 4178067088 |
| `Commands.jump` | 295601405 |
| `Commands.firerate` | 2682278536 |
| `Commands.unweapon` | 2907095633 |
| `Commands.spectate` | 596681832 |
| `Commands.pausetimer` | 1749056584 |
| `Commands.freezebots` | 515066546 |
| `Commands.rotation` | 2943491766 |
| `Commands.fillink` | 1722001940 |
| `Commands.shutdown` | 1967563374 |
| `Tests.Admin.PowerCommands.spec` (37 tests) | 1999191508 |
| `Tests.Admin.PowerEffects.spec` (15 tests) | 1924242299 |

## PowerEffects

`AdminService:Start` runs `PowerEffects.Start()` (the live instance over the real services). It listens to four signals:

- **Powers.Changed**
  - God: add or remove CharacterService's `Invulnerable` modifier (math.huge) when the combatant exists.
  - Speed / Jump other than 1: `MovementValidationService:SetExempt(id, true, "AdminSpeed" / "AdminJump")`. Back to 1: `SetExempt(false)`, but only for an exemption PowerEffects set itself.
  - Weapon set: if the combatant is alive, equip it, unless it is already the primary.
  - Weapon cleared: nothing happens here. `unweapon` does the re-equip.
- **RespawnService.Respawned**: puts God back, re-applies the exemptions and re-equips the Weapon.
- **CharacterService.ModifierChanged**: puts God back when something else removes the modifier while the combatant is alive.
- **CharacterService.CombatantRemoving**: a bot's combatant → `Powers.ForgetCombatant(id)`. A player keeps their powers.

The live instance ignores Changed events whose player is not a real `Player`. So a spec's fake player never reaches a live service.

**Own loadout on clear:** `PowerEffects.equipOwnLoadout` re-equips what the player's next spawn would equip:

1. It reads `InventoryService:GetSpawnLoadout`. If that function is missing, it reads `:GetLoadout`.
2. It equips through `WeaponService:EquipSlots`.

It does nothing when they already carry those slots. It refuses ("this mode picks the weapons") outside a Loadout mode, using WeaponService's own `ownLoadoutsAllowed` rule copied here. `unweapon` calls it for living players. Splatted and lobby players get their own loadout at their next spawn. WeaponService was only read, never edited.

## Wire Args (what the dashboard sends)

- `infink` `explosive` `oneshot` `bigink` `infspecial` `fastrespawn` `god`: `[players: Players token = "me"] [state: "on"|"off"|"toggle" = "toggle"]`. Bots are allowed (`b:<id>`, `bots`, `team:<id>` includes bots).
- `autoaim`: the same, players only.
- `fly`: `[players = "me", Needs Body] [state = "toggle"]`, players only.
- `speed`: `[players = "me"] [multiplier: number 0.5–3 = 1]`.
- `jump`: the same, 1–4.
- `firerate`: the same, 1–3.
  - The multiplier must be a NUMBER on the wire, not a string. Players only.
- `weapon`: `players` (required; bots allowed), `weapon` (weapon id, required), `[until: "spawn"|"changed" = "spawn"]`.
- `unweapon`: `[players = "me"]`, players only.
- `spectate`: `[player: "u:<UserId>" | "me"]`, Needs Body. No arg means off.
- `pausetimer` `freezebots` `rotation`: `[state = "toggle"]`. Meanings:
  - pausetimer `on` = paused.
  - freezebots `on` = frozen.
  - rotation `on` = rounds keep coming.
- `fillink`: `team` (a number TeamId of the running match).
- `shutdown`: `[message: Text, Span = "The server is shutting down"]`, then the confirm flag.
  - The wire must END with `true`, e.g. `{ true }` or `{ "Bye", true }`.
  - **AdminDashboardConfig sends `{ "shutdown", {} }`, which the server refuses with "Confirm to run shutdown"**, unless `AdminController:Run` appends the flag for Confirm commands.

Result texts:

- `Infinite Ink on: you`
- `Speed 2.00x: you`
- A lobby target adds ` · starts when you deploy` (or `they deploy`). Mixed targets add ` · starts at deploy for <who>`.
- Refusals: `Bots can't use Auto Aim`, `Not available yet: …`, and the PauseClock reasons in plain text.

## Specs (Edit mode, filtered)

- `Admin`: 588 passed, 0 failed, 1 skipped. Before my edits it was 453 / 0 / 1; the coordinator's Dashboard* specs were added since.
- `Core/Contracts` (the Keys check): 10 / 0 / 0.
- PowerCommands 37, PowerEffects 15, PlayerCommands 20, MovementCommands 10, ForgedRequests 6, Catalog 7: all pass.
- Gotcha: in Team Create, the Edit DataModel's `Players` lists collaborators. That is why `shutdown`'s player list is injectable (`ShutdownClock.Players`).

## Found along the way (not my files)

- Live `InventoryService:GetSpawnLoadout` uses an undeclared `current`, so it always returns the starter loadout. That breaks every spawn's loadout. Told main, who passed it to the Equip session.

## Live checks owed

1. God through `god` and the dashboard:
   - It survives a respawn and a Super Jump.
   - It is gone after off.
   - A bot with god is still killed by the sea.
2. Speed / Jump: no Movement.* security reports at 3x / 4x, and the exemption ends at 1x.
3. `weapon me <gun> changed`:
   - The gun is equipped now and again after a splat and after a lobby deploy.
   - The Equip frame (RequestEquipLoadout at respawn) may override it. Check the order.
   - `unweapon` brings the loadout back. Retest once GetSpawnLoadout is fixed.
4. A lobby-armed power switches on at deploy.
5. Spectate attribute round trip with the movement helper's camera module.
6. pausetimer / freezebots / rotation / fillink against the match helper's live APIs, in a running round and in the lobby.
7. `shutdown` only really runs on a published server. Studio is a dry run.

## Rollback

1. Restore the 8 changed scripts from `before/` (same paths) with multi_edit or by checksum.
2. Delete the 17 new command modules, `AdminService.PowerEffects`, and the two new specs.

Without PowerEffects, `startPowers()` still starts Powers. Without Powers, it does nothing.

## Review fixes (2026-10-14)

**Context**
- Session: admin-code-review, now the writer for the commands helper's files. Source:
  `../../live/review/FINDINGS.md`; outcome per finding: `../../live/review/FIXES.md`.
- Edit mode only, under the playtest lock (20:14–20:18 EDT).
- I checked every live checksum against the pre-fix copies before pushing.

**Copies**
- `before/review_fix/`: the live sources just before the fix (the previous `after/` versions).
- `after/`: what is live now.

**How it was pushed**
- multi_edit hunks for AdminService and the weapon command. The exact hunks are in `review_fix_hunks.json`.
- The other five went in as whole-file pushes through ScriptEditorService:UpdateSourceAsync, each gated on its old
  and new checksums:
  - PowerEffects, unweapon and two specs: created by this helper.
  - PlayerCommands.spec: its dotted name can't be addressed by multi_edit.

| Script | Before → after | What |
|---|---|---|
| `ServerScriptService.Server.Services.AdminService` | 2782502468 → 1332876533 | `startPowers()`: Powers.Start first, then PowerEffects.Start, each in its own pcall with its own `[Admin]` warning (#6). Header note. |
| `AdminService.PowerEffects` | 4123994437 → 1766566060 | See the list below. |
| `AdminService.Commands.weapon` | 1519105987 → 268111374 | Lobby target: default `spawn` = `PowerEffects.armOneLife` ("for one life · starts when you deploy"); only `changed` keeps it (#4). A player given `spawn` loses an earlier `changed` power. `changed` writes the power after the equip (#11). |
| `AdminService.Commands.unweapon` | 2907095633 → 1874739745 | Also clears a one-life lobby weapon. |
| `ServerStorage.Tests.Admin.PowerEffects.spec` | 1924242299 → 1363202846 | Fakes for MatchService / BotService / RotationService, GetPlayers, ReadAttribute; +8 tests (admin-only exemption ×2, mode rule, one-life weapon, leaving ×4). |
| `ServerStorage.Tests.Admin.PowerCommands.spec` | 1999191508 → 194349499 | The lobby weapon test now expects "for one life", then "until changed" with `changed`; +1 test ("spawn" ends a "changed" gun). |
| `ServerStorage.Tests.Admin.PlayerCommands.spec` | 1770101470 → 3091007380 | The lobby weapon test expects "for one life"; it forgets the one-life arming. |

**PowerEffects changes**
- **#3:** Speed / Jump exempt from the movement validator only when `PowerEffects.mayExempt(player, scale)`, i.e. scale
  > 1 and the target is an IsAdmin player or a bot. This applies in Apply and in Respawned. A slow-down, or any
  non-admin, clears an exemption this module set.
- **#11:** The automatic Weapon re-equip (Apply, Respawned) only runs where `ownLoadoutsAllowed` holds.
- **#4:** One-life lobby weapons: `armOneLife` / `clearOneLife` / `oneLifeOf`. Respawned equips the gun on the deploy's
  spawn and then clears the power. A spawn that lands in the lobby (Deployed false) doesn't use it up.
- **#1 / #10:** New `instance:PlayerLeft(player)`, connected to Players.PlayerRemoving on the live instance only:
  - every admin whose Spectate is the leaver's UserId stops spectating;
  - the leaver's one-life weapon is forgotten;
  - if the leaver was the last IsAdmin player, it calls `MatchService:ResumeClock()` (if paused),
    `BotService:SetFrozen(false)` (if frozen) and `RotationService:SetRoundsEnabled(true)` (if off). Each call is
    guarded, and it logs one line: `[Admin] the last admin (<name>) left: clock resumed, bots moving, rounds on`.
- New options: `GetPlayers`, `ReadAttribute` (for specs).

**Specs (Edit mode, FreshRequire):** `Admin` 605 passed / 0 failed / 1 skipped. Before: 590 / 0 / 1; the coordinator's
Powers change landed in between.

**Live playtest (20:17, my own; `../../live/review/repro_log.txt`, script `repro_playtest.lua`)**
- `weapon me InkSniper` in the lobby → "Gave you the Ink Sniper for one life · starts when you deploy". After the
  deploy: InkSniper equipped and AdminWeapon cleared.
- `speed me 0.5` → not exempt; `2` → exempt; `1` → not exempt.
- Five `respawn me` (deploy, in place ×2, Lobby L → re-deploy, in place) all stayed Deployed and alive.
- `freezebots on`, then `PlayerLeft(sole admin)` → released "bots moving", BotsFrozen false.

**Rollback:** check the "after" checksum, then put back `before/review_fix/<file>`. The previous rollback steps above
still apply.

**Later change by admin-match-live (2026-10-14, after the review fixes).** PowerEffects went 1766566060 → 2068642877
and PowerEffects.spec 1363202846 → 2155498685:
- a deferred SettleWeapon (Options.Defer) re-equips the Weapon power after the spawn's own equip;
- the one-life clear moved into that step;
- equipOwnLoadout now compares the actual primary.

Their record has the hunks. This folder's `after/PowerEffects*.lua` are the review-fix versions, not what is live, so
check the live checksum against theirs before any rollback.

## Live check fix (admin-match-live, 2026-10-14 evening; `../../live/match/RESULTS.md` §9)

**The bug.** `weapon me <gun> changed` was lost after a splat and after a lobby deploy. Measured live:
1. Respawned fires while the old gun is still held, so the re-equip is skipped (skipIfHeld).
2. WeaponService's own spawn equip (CharacterSpawned: `GetSpawnLoadout`, the Equip frame's slots) then replaces the
   gun.

**The fix.** It goes on top of the code review's PowerEffects 1766566060 (it had stopped editing; told before and
after).

| Script | Before → After | What |
|---|---|---|
| `AdminService.PowerEffects` | 1766566060 → 2068642877 | Respawned still equips at once. It then defers `instance:SettleWeapon(combatant, weapon)` (new `Options.Defer`, default `task.defer`), which re-checks after the spawn's handlers:<br>• the same `ownLoadoutsAllowed` gate;<br>• skipped when the gun is held, when the power changed, or when the combatant is gone or splatted.<br>The one-life clear (with the `Deployed == false` guard) moved into SettleWeapon, after the check. |
| `Tests.Admin.PowerEffects.spec` | 1363202846 → 2155498685 | `setup` passes a Defer that runs at once unless `world.Queue` is set. +2 tests: the re-check after a spawn equip that comes after Respawned; a one-life gun outlasts the spawn equip. 25 / 0 / 0. |

**Verified live (playtest 3):**
- **The Sniper survives:** a splat with an Equip-frame Burst Rifle pick, and LeaveMatch → Deploy. Log: Respawned →
  ArsenalChanged Burst Rifle → ArsenalChanged Sniper, in the same frame.
- **`unweapon`:** back to the spawn loadout (Burst Rifle), AdminWeapon nil.

Copies: `../../live/match/before|after/PowerEffects*.lua`, hunks `../../live/match/weapon_fix_hunks.json`.
