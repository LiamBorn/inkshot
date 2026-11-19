# mm-code-map notes (2026-10-20)

Files: `code_map/MAP.md` (the code, line-referenced, sources + checksums), `code_map/BACKEND.md` (the change list),
`code_map/TESTING.md` (Studio simulation + live recipe). Studio was **not** connected: everything is from local copies
(10-13 mirror for the queue / matchmaking server code, 10-18 for QueueConfig / Rotation / MatchService, 10-19 for the
lobby / Gamemodes client). PLAN.md's names (C1-C10, B0-B10, `SpawnAction`, `ServerRole`) are used throughout.

## Findings that change or add to the plan

| # | Finding (where) | Effect | What the plan should say |
|---|---|---|---|
| **N1** | `MatchFormer.BuildSettings` (207-223) never sets `TeamSize`; `SettingsRules.ToStorable/FromStorable` (277-354) drop it | **A queued Duels1v1 is filled to 2v2 with bots today** (bot fill and the roster use the mode's MaxPlayers 4); with MaxPlayers 8 every duel would become 4v4 | C1 must add `TeamSize` to BuildSettings and to the stored record (BACKEND A3) |
| **N2** | `MatchPlaceReceiver.HandleMatchEnded` is wired to `MatchEnded` (MMS 655-657), which fires as **Results begins** (MatchMachine 1857-1866) | players would be teleported away before the 20.35 s round-end show | C4: send everyone back at Resetting (+1 s) (BACKEND B5.1) |
| **N3** | The receiver only returns `(false, reason)` on `NoMatchRecord` / `NobodyArrived` / start failure (97-122); `AbortMatch` fires no MatchEnded; the record lives 30 min and is never deleted | players can be **stranded** on an empty reserved server; a reserved server restarted later (a reconnect to a closed instance) would **replay the old match** | C4 / C7: on any failure send present players back; delete the record after reading; `MatchRecordTtl = 300` (B5.2-B5.3) |
| **N4** | Every lobby server calls `AcquireLease` for **every** formed playlist **every second** (MMS 374); tickets are read with one GetAsync per searching player every 2 s (410) | **2 accounts in 2 lobby servers = ~1,680 units/min vs a 1,240 quota → throttled in the very first live test**; at ~55 lobby servers the single `Inkwave_Leases` map hits its ~30,000/min partition limit | C8 needs more than "form only the offered playlists": lease only playlists with a local search (or already held), non-holders every 5 s, holder renews every 5 s and releases when empty; batch ticket reads per server (BACKEND G1, D4). Math in BACKEND G1 |
| **N5** | Save lock: the old server releases at PlayerRemoving (DataService 266-269); the new server retries a held lock every **5 s** (DataConfig 79) | arrival usually finds the lock free; when not, a 5 s stall | **C9 alternative ★**: keep the release at PlayerRemoving and retry every 1 s for the first 10 s. "Release before the teleport" leaves the lobby server without its lock if the teleport then fails (saves refused until re-loaded) — riskier |
| **N6** | The old `UIController.Menus` still listen to `QueueStatus` / `MatchFound` in settings-only mode and mount their status overlay anyway (Menus 853-858, 1551-1555) | refused / ended searches would also show an **old top-centre toast** over the new banner | B4: two early returns in Menus (BACKEND E2) |
| **N7** | RankedService forms in-server and only checks `matchServiceIdle()` (202-207), not the rotation; today ranked is safe only because every search is refused "RotationRunning" | relaxing "RotationRunning" (C5) would let a crafted ranked search take MatchService in the rotation's idle gap (StartMatch never checks the policy Owner, MM 822-831) | C5: keep ranked refused on lobby servers in phase 2 (BACKEND C1) |
| **N8** | A same-place reserved server would boot the rotation (RS Start 670-687) and run the formation + ticket loops (MMS 637, 639 on every server) | bots and the lobby hold on a match server; match servers competing for leases | C4 gates (BACKEND B4) |
| **N9** | `SetTeleportGui`: scripts inside the GUI don't run; the engine shows it as a **still picture** while the client transfers, then hands it to the destination (`GetArrivingTeleportGui`, must be parented to PlayerGui) | the teleport screen's dots / bar **freeze** during the real transfer (seconds) | tell mm-teleport: design the teleport screen to read well frozen; animate before (our client) and after (the arrival hook) |
| **N10** | `DataModel.PrivateServerId` / `PrivateServerOwnerId` are "Not Replicated" | the client cannot work out the role itself | `ServerRole` attribute set in Bootstrap before `Net.Server.Init()`; ReplicatedFirst uses TeleportData (BACKEND B3, E5) |
| **N11** | QUIT MATCH benches the player until the match resets (MS 17-21, 328-337) | on a match server the quitter would sit benched | C4: quit on a match server → straight back to a lobby (B5.7) |
| **N12** | EquipController opens only on Respawn (after a death) and `OpenJoin` (8-13, 1238-1269) | nothing opens it when a Duel starts (everyone spawns at Intro without dying) | B6 needs a new `OpenPrematch` (BACKEND E6) |
| **N13** | `Catalog.GetQuickPlayMaps` skips `IsTestMap` maps while a real one exists (210-220); TestingMap is a test map | **every queued duel is on Tidewater** | fine (D-candidate DC3); the map-support risk line can say "Tidewater (`SupportedModes "*"`, MaxPlayers 8 = 4v4 fits)", unverified on the live model |
| **N14** | SPAWN between rounds queues a deploy inside HudNew's handler (919-933) | the `SpawnAction` check must sit **before** that branch, or a press during results / vote queues a deploy instead of opening Gamemodes | B5 detail (BACKEND E4) |
| **N15** | `Rotation/Integration/RotationLive` 250-258 expects `"RotationRunning"` for a deployed player's join | in phase 2 it becomes `"InRound"` | C10 |
| **N16** | mm-teleport's choreography puts the teleport screen (and `SetTeleportGui` on it) up ~2.7 s after MATCH FOUND (1.2 + 0.9 + 0.62 s) | PLAN C6's 1.2 s server beat can start `TeleportAsync` before the client has set its GUI | ★ `TeleportDelay = 3.0` (shared QueueConfig value) + the client sets the GUI early at `MatchFound` too (BACKEND D3, E1) |
| **N17** | `pollTickets` calls `MarkFound(Teleporting = true)` → `Joining` at once, held only `FoundHold` 3 s, then `Idle` (QCore 405-407, 429-438) | the banner / teleport screen would see `Idle` while the player still waits for (a retry of) the teleport; mm-teleport's "backdrop turns solid on `Joining`" would fire at MATCH FOUND | `Found` at formation, `Joining` right before `TeleportAsync` with a 30 s hold, `Joining` + `Reason = "TeleportRetry"` on retries, `Searching` + `"TeleportFailed"` after the last (BACKEND D2-D3) |

## Risks

- **Duel has not been played since wave H** (tester audit DIGEST:586). How today's death screen / Equip frame behave inside a
  round with no respawn (RespawnRules off) was not traced: expect UI work on the match server.
- **Tidewater's live `SupportedModes` / `MaxPlayers`** were not re-read (builder: `"*"` / 8). If the Blender Tidewater dropped
  `"*"`, Duels report "NoMapForMode".
- **Live test setup**: lowering Max Players to split the test accounts would also shrink the reserved match servers (same place):
  use a private server for the second account (TESTING 5a).
- **Parties** live per server (PartyCore in memory): a party is not carried by a teleport (D14 later).
- **Profile on arrival**: `OpenJoin` / prematch needs a loaded profile; RosterWait counts presence only → count "profile loaded"
  (B5.4).
- **Studio with mocks off**: Studio's MemoryStore quota assumes one user (1,120 units/min); today's lease cadence alone would
  throttle it.
- **Rewards vs bots**: queue matches are Source "Queue" (rewards on); a solo / bot-filled duel pays like a rotation round.

## D-candidates for the lead

| # | Question | ★ | Other options |
|---|---|---|---|
| DC1 | Save lock on arrival (N5) | keep the release at PlayerRemoving; retry the lock every 1 s for the first 10 s | release before the teleport (re-load on failure) |
| DC2 | Can a deployed player queue? | no: refused `InRound`; a deploy cancels a search (`Deployed`) | allow it and pull them out of the round at MATCH FOUND |
| DC3 | Which maps host duels | Tidewater only for now (today's catalog rule) | add TestingMap through `MapPool` |
| DC4 | Ticket delivery | batched MemoryStore read per lobby server (≤ 2 s) | MessagingService push (instant) + a slow fallback poll |
| DC5 | Teleport failure | retry, then back to searching with the original time ("Couldn't join, searching again") | stop the search with a message |
| DC6 | QUIT on a match server | back to a lobby at once | stay benched / spectate until the end |
| DC7 | VIP (private) servers | lobbies: rotation + queue; the trip back lands in a public lobby | no queue on VIP servers |
| DC8 | Rewards in solo / bot-filled duels | as today's queue / rotation rewards | NoRewards or reduced vs bots |

## Messages for the other sessions (the lead relays)

- **mm-teleport**: N9 (already in your §3.4); the retry path you asked about (§5 step 5): today the only retry is
  `TeleportAsync` throwing (3 tries, 1 s / 2 s apart, TeleportAdapter 61-77), its result is ignored (MMS 447) and
  `TeleportInitFailed` is not handled anywhere; the plan's TeleportWatch (BACKEND D2) gives you `Joining` + `TeleportRetry`
  per retry and `Searching` + `TeleportFailed` after the last (your T13 ★ works on that). N16 / N17: the server waits
  `TeleportDelay` 3 s after MATCH FOUND and publishes `Joining` right before `TeleportAsync`. Your §6 needs map to: ModeId / MapId /
  MatchId / `SentAt` in TeleportData (your `MatchFoundAt` backup = `SentAt`), `MatchSize` (seats), `MatchRosterExpected`
  (humans), `MatchRosterReady`, `MatchBots`, Player `MatchTeamId` (B5.5); "ready / started" = the existing `MatchPhase`;
  `RoundStartsAt` = `PhaseEndsAt` while `MatchPhase == "Intro"`. The trip back starts after the round-end show (N2). Duel's
  own round intro: Notify "Banner" `RoundStart` / `RoundOver` (DuelMode header 23-24).
- **mm-lobby**: the banner's own ScreenGui fits at DisplayOrder 54 (Toast layer −1; over menus and the Equip frame, under the
  quest banner, settings and the ink transition); "ADDING BOTS..." can be shown client-side at 20 s from QueueConfig; SPAWN's
  switch must be checked before the between-rounds queue (N14).
- **mm-explainer**: "every second, each lobby server tries the lease" is today's code but the planned C8 is "only servers with
  a search for that mode, every 5 s"; tickets: "each lobby server checks its own players' tickets every 2 s".
