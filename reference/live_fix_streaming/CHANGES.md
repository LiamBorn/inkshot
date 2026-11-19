# Live fix: streaming pop (2026-10-12)

User-approved fix: "Keep enemies streamed in: mark bot and player characters Persistent so they don't vanish and
replay their spawn pop." Source finding: `reference/live_audit_2026-10-12/FINDINGS.md` ("Streaming pop", suspected).

## Problem

`Workspace.StreamingEnabled = true`. Bot rigs (`Workspace.BotCharacters.Bot<id>`) and player characters kept the
default `ModelStreamingMode`. Past a client's streaming radius, or on a phone under memory pressure, an enemy's root
streamed out on that client:

- `CharacterVisualController.Binder` unbound the puppet. Aim targets, enemy bars, the death cam and map pins lost the enemy.
- When the root streamed back in, `onBind` saw `lostAt` within `RESPAWN_WINDOW`. It called `PlaySpawn(true)`, so the
  enemy "spawned" again with a pop and a flash.

## What changed

### Server: character models are Persistent

New module `ServerScriptService.Server.Services.CharacterService.KeepStreamed`:

- `apply(model)` sets `ModelStreamingMode = Persistent` (idempotent).
- `applyInWorld(model, isCurrent, world?)` sets Persistent one deferred step after the model is in the Workspace, while
  `isCurrent()` holds. It returns a cancel function.

`CharacterService` calls it in two places:

- **Bots.** `SpawnCharacter` calls `KeepStreamed.apply(model)` on the fully built rig, before
  `model.Parent = getBotFolder()`. The folder is not the Workspace itself, so no ChildAdded listener on the Workspace sees it.
- **Players.** `onCharacterAdded` calls `KeepStreamed.applyInWorld(model, player.Character == model)`.
  - Why deferred: `RespawnService.ClientArea` listens to `Workspace.ChildAdded` and takes any Persistent Model added
    there for a new round's map (`NoteMapAdded`). That would hold every spawn for `Respawn.ClientArea.MapSettle`.
  - A player's character is a direct child of the Workspace. One deferred step after it is parented, that listener
    has already run and seen the default mode. The spec checks this ordering.
  - RespawnService is owned by another fixer and was not touched.

Compatibility:

- The bot rig is fully assembled before it is parented.
- Player characters are switched at runtime. `TurfGridService` does the same for maps, and descendants added later
  replicate normally.
- Lobby walkers (`LobbyPlateService.Walker`) were already Persistent in their own code.
- Showroom and display puppets are client-only. Neither shares this path.

### Client: the spawn pop needs a real new life

New module `StarterPlayer...CharacterVisualController.SpawnPop` (pure). It replaces `lostAt`.

A rebind pops only when all three hold:

- it comes within `RESPAWN_WINDOW` of the unbind (as before);
- the record is alive now (as before);
- the combatant's **life ended in between**. Any one of these counts:
  - the record was non-alive (Dead, Respawning, None) at the unbind;
  - it went non-alive while unbound (the record is watched in that gap);
  - it went alive to non-alive during the lost binding;
  - the lost binding started on Dead or Respawning;
  - the record left or was replaced.

Every new life gets a new model and passes through Dead/Respawning or None on the record first (CombatantStore
Attach/DetachCharacter). So respawns, redeploys and spawns after a despawn still pop. A living root that streams back
does not.

CharacterVisualController wiring:

- `onBind` calls `spawnPops:Bind(...)`.
- `onAttribute(State)` calls `spawnPops:State(id, old, new)`.
- `onUnbind` calls `spawnPops:Unbind(...)`.
- New additive method `:GetSpawnPopStats()` returns `{ Rebinds, Pops, Skipped }`.

Binder: unchanged.

## Checksums ((h*31+byte) mod 2^32)

| Script | Before | After |
|---|---|---|
| ServerScriptService.Server.Services.CharacterService | 3830795578 | 3498314490 |
| ...CharacterService.KeepStreamed (new) | none | 2615121437 |
| StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController | 3233380924 | 2232059875 |
| ...CharacterVisualController.SpawnPop (new) | none | 968336824 |
| ...CharacterVisualController.Binder (unchanged) | 3450880511 | 3450880511 |
| ServerStorage.Tests.Character.Integration["CharacterRig.spec"] | 4237590458 | 1223252306 |
| ServerStorage.Tests.Characters["SpawnPop.spec"] (new) | none | 2373790458 |
| ServerStorage.Tests.Character["KeepStreamed.spec"] (new) | none | 1779397505 |

Exact copies are in `before/` and `after/`, and each is verified by checksum.

## Specs (Edit mode, filtered)

New specs:

- `Characters/SpawnPop` (14 tests). Pure rules, plus three tests with the real Binder:
  - a root streaming out and back in: no pop;
  - a splat, then a respawn on a new model: pop;
  - a splat while streamed out: pop.
- `Character/KeepStreamed` (5 tests):
  - a bot rig is Persistent before it is parented;
  - a player character turns Persistent one deferred step later, and the ChildAdded listener saw Default;
  - a character parented late turns Persistent only once it is in the world;
  - a stale or cancelled model is left alone;
  - a source check of both CharacterService call sites (skipped where Source can't be read).
- `Character/Integration/CharacterRig` (playtest-only) now also expects player and bot characters to be Persistent.

Results:

| Filter | Passed | Failed | Skipped |
|---|---|---|---|
| SpawnPop | 14 | 0 | 0 |
| KeepStreamed | 5 | 0 | 0 |
| Characters/ | 204 | 0 | 1 |
| Character/ | 27 | 0 | 1 |
| Bots/ | 112 | 0 | 8 |
| MatchEnd/ | 151 | 0 | 0 |
| Damage/ | 157 | 0 | 3 |
| Admin/ | 377 | 0 | 1 |
| Avatars/ | 42 | 0 | 1 |

Titles/Controller, Lobby/ShowroomRoom, Identity/FriendAvatars, Squid/InkTank, Security/StateOwnership,
Specials/ClearLock and Weapons/{InspectServer, SkinLook, RefillAmmo, ProjectileReset} all passed with 0 failures.

The full suite was not run (fixer rules).

## Rollback

- **Server only, quick switch.** In `KeepStreamed`, set `KeepStreamed.Mode = Enum.ModelStreamingMode.Default`.
  Characters are then created as before. The `Character/KeepStreamed` spec will fail by design.
- **Full rollback:**
  - Restore `before/CharacterService.lua` (3830795578) and `before/CharacterVisualController.lua` (3233380924).
  - Delete `CharacterService.KeepStreamed` and `CharacterVisualController.SpawnPop`.
  - Delete `Tests/Characters/SpawnPop.spec` and `Tests/Character/KeepStreamed.spec`.
  - Restore `before/CharacterRig.spec.lua` (4237590458).
  - Check each checksum before you write over it.
- **InkSync/Rojo risk.** A sync may overwrite these Studio-only edits. Re-apply them from `after/`.

## Live checks owed

1. **Server, in a playtest.**
   - Every `Workspace.BotCharacters` child is Persistent, and so is each player's `Character` after a (re)spawn.
   - Run `DevBridge:Invoke("RunTests", { Filter = "Character/Integration" })`.
2. **No spawn holds.** No "spawn held ... for the map" RespawnService log lines after player spawns or respawns. This
   confirms the deferred apply never trips ClientArea's new-map detection.
3. **Client.**
   - An enemy respawn still pops and flashes.
   - `CharacterVisualController:GetSpawnPopStats()`: Pops rises with respawns and Skipped stays at about 0.
   - Far enemies keep their puppet, enemy bar, map pin and death-cam target, ideally checked on a phone.
4. **Performance.** All ~20 characters are now always on every client, so more puppets are bound (LOD and the
   Highlight budget still cull them). Watch phone frame time.
5. **Mid-round join.** The join still loads: `PersistentLoaded` now includes the characters, and ClientArea holds a
   joiner until it fires.
