# Live fix: each client confirms the new map (2026-10-12)

Finding 6 of `reference/live_audit_2026-10-12/FINDINGS.md`: nothing confirmed that a client had the new round's map.
Spawns waited a fixed `MapSettle` (2 s) and Loading lasted 1 s. On a slow device the 4.2 s intro flew over an empty
sea, and SPAWN-queued players were created before the floor arrived (fall guard put-backs, then a real splat).
The user approved: "each player's client confirms the new map loaded before the intro/spawn (capped wait)".

## What it does

- **Client (PaintController.MapAck, new).** PaintController hands every ActiveMap it binds to MapAck. It also hands
  over the map that is already there at Start. Once no BasePart has been added under the map for 0.15 s and at least
  2 frames have passed, MapAck sends `MapReady { MapId }`. At the latest it sends 4 s after the map appeared.
  - It sends one message per map instance.
  - MapId comes from the `MapId` match attribute (set before the server parents a round's map). Without it, MapId
    is `MatchConfig.Map.LobbyMapId`.
  - DevBridge `PaintController.DevBridge:Invoke("MapAck")` lists what was sent, with seconds after the map appeared.
- **Remote `MapReady`.** It is ClientToServer and reliable, with owner MatchService, payload `MapReadyRequest { MapId }`
  and RateLimit Burst 4 / 0.5 per second. The name has no NoClientDamage result word, and RemoteFuzz has a template.
- **Server, MatchService.** It registers `SetValidator("MapReady", MapReadyRules.validateRequest)` (exactly one MapId
  string, 1-64 bytes) and `Net.Server.On("MapReady")`.
  - `HandleMapReady` checks the MapId with `MapReadyRules.check` against `MapService:GetActiveMapId()`. A stale or
    foreign id is only logged at Debug.
  - It then calls `RespawnService:NoteMapReady(player, current)`.
- **RespawnService (+NoteMapReady, +HasClientMap)** forwards to ClientArea. RespawnService still registers no network
  handler (NoClientDamage passes).
- **ClientArea.**
  - A "map" is now ONLY a persistent model named `ActiveMap`. Characters (Persistent since the streaming fix), bot
    rigs, lobby walkers and the plate never count, and never restart anyone's timer.
  - A client that has sent any MapReady is "confirming". For every map added after that, `HasMap` waits for the
    client's current confirmation instead of `MapSettle`. Prepare's `MapWait` (6 s) still caps the hold, once per
    player and map.
  - A stale MapReady confirms nothing, but it does mark the client as confirming.
  - Clients that never sent a MapReady keep the old timers.
  - A joiner's confirmation of the map that is already there counts even before its PersistentLoaded.
  - `Options.Config` was added for specs.
- **MatchMachine Loading.** Loading now ends when its timer has run out AND every human player has the map
  (`env.MapReady` → `RespawnService:HasClientMap`), at most `MatchConfig.MapReady.MaxWait` (6 s) after Loading began.
  - It waits for every human in the server, not only the roster. In the rotation nobody is deployed during Loading;
    the SPAWN queue deploys at the Intro.
  - Bots never wait. Without `env.MapReady` (fakes) Loading behaves exactly as before.
  - It logs an Info line when Loading was held, and a Warn line naming the clients when it gave up.
- **MatchService.Environment.** The `MapReady` entry was added, plus `EntryNames`.

## Files (checksum (h*31+byte) mod 2^32, before → after)

| Script | Before | After |
|---|---|---|
| ReplicatedStorage.Shared.Networking.Remotes | 1671347349 | 1761754276 |
| ReplicatedStorage.Shared.Types.Net | 1478469868 | 915327107 |
| ReplicatedStorage.Shared.Config.MatchConfig | 1151981320 | 2201741319 |
| ReplicatedStorage.Shared.Config.PlayerConfig (ClientArea hunk only; co-edited by another fixer) | 362104700 | 1839912404 |
| ServerScriptService.Server.Services.RespawnService.ClientArea | 3052733489 | 1817283714 |
| ServerScriptService.Server.Services.RespawnService | 1885788249 | 2636090101 |
| ServerScriptService.Server.Services.MatchService | 1780052422 | 68102667 |
| ServerScriptService.Server.Services.MatchService.Environment | 3010059877 | 641126319 |
| ServerScriptService.Server.Services.MatchService.MatchMachine | 3434965620 | 1052971559 |
| ServerScriptService.Server.Services.MatchService.MapReadyRules (new) | — | 3569211875 |
| StarterPlayer…Client.Controllers.PaintController | 2067004081 | 3054332064 |
| StarterPlayer…Client.Controllers.PaintController.MapAck (new) | — | 2476466778 |
| ServerStorage.Tests.QA.Integration.RemoteFuzz.spec (TEMPLATES += MapReady) | 2948936733 | 2030789996 |
| ServerStorage.Tests.Damage.ClientArea.spec (fake map named ActiveMap) | 1233214566 | 1071072842 |
| ServerStorage.Tests.Damage.MapReady.spec (new, 17 tests) | — | 1312094220 |
| ServerStorage.Tests.Match.MapReadyLoading.spec (new, 6 tests) | — | 1789146196 |

`before/` and `after/` hold every script. `edits/*.py` holds the exact hunks (old → new) as applied.

## Specs (Edit mode, filtered)

- Damage/MapReady: 17/0/0.
- Damage/ClientArea: 10/0/0.
- Match/MapReadyLoading: 6/0/0.
- Damage/NoClientDamage: 3/0/0.
- Match/ 291/0/4, Damage/ 174/0/3, Core/Contracts 10/0, UIKit/Contracts 9/0, Foundation/ 230/0/1, Rotation/ 91/0/4,
  Security/ 79/0/3, Paint/ 63/0/2, Character/ 27/0/1, Hud/LobbyLeave 4/0, Perf/PerfTooling 10/0,
  Social/Structure 8/0, Ranked/Structure 4/0.
- QA/Integration/RemoteFuzz is skipped outside a playtest; its template is in place.

## Rollback

- **Soft (config only):**
  - `PlayerConfig.Respawn.ClientArea.MapAck = false` brings back the spawn timers for everyone.
  - `MatchConfig.MapReady.Enabled = false` makes Loading end on its timer again.
  - Clients keep sending MapReady, which is harmless.
  - The ActiveMap-only map detection stays either way. It is the safe choice now that characters are Persistent.
- **Full:**
  1. Revert each hunk in `edits/*.py` (new → old), exact-string.
  2. PlayerConfig and the other co-edited files: revert only these hunks, never a whole-file restore.
  3. Delete MatchService.MapReadyRules, PaintController.MapAck, Tests.Damage["MapReady.spec"] and
     Tests.Match["MapReadyLoading.spec"].

## Notes for others

- **Security Ignore.** `MapReady` is not in `SecurityConfig.Actions.Ignore.Allowed`. An ignored player's
  confirmations are dropped, so its spawn waits the full MapWait (6 s) and Loading waits up to 6 s. Recommended: allow
  it. It only ends the sender's own map holds early, and a forged one can only make its own spawn earlier.
- **Name.** `MapReady` contains no result word, so NoClientDamage needs no reviewed exception.

## Live checks owed

1. Studio playtest:
   - `PaintController.DevBridge:Invoke("MapAck")` shows one send per round map, each about 0.2-0.8 s after it appeared.
   - The server log has no "Loading waited" Warn.
   - Intro timing is unchanged (Loading about 1 s).
2. Phone or slow device:
   - The intro starts over the map, and a SPAWN-queued deploy lands on the floor with no fall-guard put-backs.
   - The server log shows "Loading held … s" / "map confirmed by its client … s".
3. An ignored player (after the SecurityConfig decision).
