# Soft shutdown (round 8 C): CHANGES

Chat "Soft shutdown" (started by the lead, 2026-11-14 ~02:2xZ). Brief: ROUND8.md section C.
Owns this round: `ServerScriptService.Server.ShutdownChain` and the new `ServerScriptService.Server.SoftShutdown`.
The one Bootstrap line was agreed with audit-server first (see "Bootstrap hunk").

## Report (top)

**DONE, LIVE in WIP with the switch OFF (`SoftShutdown.Config.Enabled = false`). Not published; no playtest.**
- 2 scripts changed, 2 new: SoftShutdown (NEW, 1246740078), SoftShutdown.spec (NEW, 802965594), ShutdownChain
  1327057262 → 317716224, Bootstrap 1251568182 → 4253898972 (one line, OK'd by audit-server).
- Specs: Audit/Server/SoftShutdown 9 passed / 0 failed; every spec that reads Bootstrap or ShutdownChain still passes
  (ShutdownChain 6/0, SettleAtShutdown 6/0, ShutdownNotice 3/0, Social/ServerRole 7/0), and the teleport ones it uses
  (TeleportWatchAll 6/0, Social/TeleportWatch 9/0, ReserveFlow 17/0).
- Rollback: `rollback.lua`, dry-run on the live texts (gives back exactly 1327057262 and 1251568182). Run it BEFORE
  audit-server's undo_R6H / undo_R5E / rollback_run.lua.
- Decision row R8-2 (DECISIONS_OVERNIGHT.md); RELEASE_CHECKLIST.md 5b row + steps 7 and 8.
- Owed (the user): the live update test below. Recommendation: keep it OFF (Roblox's own restart already moves players).

## What it does

On an update or a developer shutdown (BindToClose's close reason `DeveloperUpdate` or `DeveloperShutdown`), a public
LOBBY server sends its players to a fresh server of this place, AFTER their profile saves. Behind
`SoftShutdown.Config.Enabled`, **default false = today exactly** (ShutdownChain does not even call it; nothing is sent
or logged).

Order inside Bootstrap's one BindToClose (30 s):
1. the notice banner (ShutdownNotice, unchanged);
2. ShutdownChain (SaveFloor): every Stop in reverse boot order; DataService's Stop saves and releases every profile;
3. NEW, only with the switch on: once every Stop has been called, and only if DataService's Stop ran without an error,
   `SoftShutdown.run`:
   - checks the server: switch on, close reason DeveloperUpdate / DeveloperShutdown, not Studio, `Deployment.Role()` =
     "Lobby", not a private (VIP) server (`Config.PrivateServers` false), place id not 0;
   - checks the time: at least `MinTimeLeft` 6 s before the chain's Deadline (29 s from the start of the shutdown);
   - picks the players DataService no longer holds (`DataService:IsLoaded` false = saved and released). A player whose
     save did not finish stays (a teleport would race the session lock);
   - sends them together with ONE `TeleportAsync(game.PlaceId, players)` through `MatchmakingService.TeleportAdapter`
     (`default()`: real on live servers; its own 3 tries), seen through by a `TeleportWatch` of its own (kind
     "ToLobby": a failed send or a `TeleportInitFailed` is retried for that player alone every 1 s, a Flooded one after
     3 s; its give-up never kicks here). TeleportData `{ Kind = "SoftShutdown" }`, a hint nothing reads (the lobby's
     trip-back rule and the client's travel screen only react to "Return" / "Match");
   - waits for them to leave, at most `Hold` 10 s and never past the chain's Deadline, and returns as soon as they have.
     No retry starts after the hold;
4. the chain waits for any Stop still running (until its Deadline), as before; BindToClose ends.

Anyone not sent, or still here when the hold ends, keeps today's behaviour: the server closes after the saves (on a Roblox
"Restart Servers for Updates", Roblox then reconnects them itself; see "Roblox's own restart" below).

Match servers keep today's behaviour (their match ends; Roblox sends a reserved server's players to a public server,
which is a lobby here). Private (VIP) servers too: Roblox's restart sends their players back into their own private
server, and a teleport to the place would move them to a public one.

### Budget (shared with the saves and RankedStop)

- The saves keep their floor: the soft shutdown starts only after DataService's Stop has returned, so it never takes
  time from `BeforeSave` (4 s) + `DataConfig.ShutdownTimeout` (25 s).
- RankedStop's writes (RankedService:Stop, up to `RankedStop.WriteDeadline` 6 s; ranked is off, so it returns at once
  today) run beside the saves as a late Stop; the soft shutdown's hold overlaps the chain's final wait for them instead
  of adding to it.
- No teleport starts with less than 6 s before the Deadline (a send's own 3 tries take up to 3 s of waits); the hold
  ends at 10 s or at the Deadline, whichever comes first. Worst case: saves that run to the Deadline = no teleport (today).
- Short hold on purpose: a Roblox restart reconnects whoever is still on the server only once BindToClose is over, so a
  teleport that keeps failing must not eat that time.

### Roblox's own restart (found while building; for the user's decision)

Roblox's DevForum announcement "Automatically reconnect to experiences during updates" (2024-03-05) says that since then
"Restart Servers for Updates" teleports every player of an old server into a new server of the latest version by itself,
with no opt-in (public servers to the latest version, reserved servers to a public server of the root place, private
servers back into their private server). A reply in that thread (2024-03-06) says the scripted BindToClose teleports
run first and the automatic move happens after BindToClose; Roblox staff (2025-10-12, thread "game:BindToClose() teleports
do not work on soft shutdown or server restart") say BindToClose + Teleport "should work well when restarting servers".
Whether "Shut Down All Servers" also reconnects is unclear (the replies disagree). So on an update, today's code (switch
off) probably already moves lobby players to a new server, after the saves; the switch adds our own retries and the
TeleportData hint, and covers a shutdown that would otherwise kick. Recommendation: keep it OFF and run the live test
below with it off first; turn it on only if players are disconnected instead of moved.

## Scripts

Window 1: studio f5befaa2, Edit only, `.studio_lock` 02:46:18–02:53:13Z. Every live checksum was checked against the base
first (ShutdownChain 1327057262 = audit-server's R6H text; Bootstrap 1251568182 = R5E). New scripts were written from a
long string whose checksum is asserted before the write and read back after it; the ShutdownChain hunks went through the
EditLib splice (exact, single-match, compiled with `loadstring`, `--!strict` kept, dry run first).

| Script | before → after | bytes | How |
|---|---|---|---|
| NEW `ServerScriptService.Server.SoftShutdown` (ModuleScript) | — → 1246740078 | 14,288 | tools/create_soft.lua |
| NEW `ServerStorage.Tests.Audit.Server["SoftShutdown.spec"]` | — → 802965594 | 16,949 | tools/create_spec.lua |
| `ServerScriptService.Server.ShutdownChain` | 1327057262 → 317716224 | 10,241 | tools/push_chain_only.lua (6 hunks) |
| `ServerScriptService.Server.Bootstrap` | 1251568182 → 4253898972 | 9,476 | window 2 (02:59:04Z–), tools/push_boot_only.lua (1 line, OK'd by audit-server) |

Copies: `before/` (the two bases, = live before the window), `after/` (the four after texts, = live), `specs/`.
`tools/sums.tsv` lists the same checksums. Nothing else changed: TeleportAdapter, TeleportWatch, DataService and
ShutdownNotice are only used (required / called), never edited.

## Bootstrap hunk (agreed with audit-server)

One line in the BindToClose part (ROUND8: the soft-shutdown chat owns that part this round; any hunk agreed with
audit-server first). Asked 2026-11-14 02:3xZ; audit-server's answer (~02:55Z): "OK, apply it in your window". It checked
the hunk against its R5E text (one match, `reason` in scope, its ShutdownChain.spec only looks for "chain.run, report")
and asked that every rollback restore exactly Bootstrap 1251568182 and ShutdownChain 1327057262 (its R6H text, with the
SettleAtShutdown block kept) before any of its undos run: undo_R5E and its main rollback gate Bootstrap on 1251568182,
undo_R6H gates ShutdownChain on 1327057262. rollback.lua does exactly that. Applied in window 2:

```
-		local ran, problem = pcall(chain.run, report, { Logger = loaderLogger })
+		local ran, problem = pcall(chain.run, report, { Logger = loaderLogger, Reason = reason }) -- (audit 2026-11-14, round 8 C: soft shutdown) the close reason, for ShutdownChain's SoftShutdown (off by default)
```

## Specs

New `ServerStorage.Tests.Audit.Server["SoftShutdown.spec"]` (9 tests; fake units and players, the real TeleportWatch
over `TeleportAdapter.mock()`, real threads, small budgets):
1. the switch is off by default: run() sends and logs nothing, and the chain (with the real module next to it) does not
   call it; an update shutdown is the old chain exactly;
2. who sends: DeveloperUpdate / DeveloperShutdown on a public lobby server; every other reason (each real
   `Enum.CloseReason` item, none at all), match, unknown role, private, Studio, place 0 and off do not;
3. match and private servers keep today's shutdown: nothing sent, one line says why;
4. BindToClose order: every Stop and the saves first, then ONE teleport of the saved players to this place with the
   "SoftShutdown" hint; the chain passes the close reason; returns as soon as they left; its connections are dropped;
5. saves first, per player: a profile still loaded after the saves stays; a DataService Stop that throws (and the
   "Sequential" chain) never calls the soft shutdown;
6. fallback: a send that keeps failing is retried alone inside the hold, then the players stay (no kick, no retry after
   the hold); in the chain, the Stops and saves are untouched and it returns well inside its Deadline;
7. a late TeleportInitFailed is retried for that player alone, through TeleportWatch;
8. budget: no teleport with less than MinTimeLeft before the Deadline; the Deadline cuts the hold; the live numbers
   share the chain's Deadline and fit BindToClose;
9. the live wiring: SoftShutdown sits next to ShutdownChain and Bootstrap passes the close reason.

Runs (Edit, fresh copies, `task.spawn`; Studio in the background, so each filter takes 6–32 s of runner overhead):
- window 1, 02:51–02:53Z, before the Bootstrap line: Audit/Server/SoftShutdown 8 passed / 1 failed (only test 9, the
  Bootstrap wiring check, as expected before that line), Audit/Server/ShutdownChain 6/0, Audit/Server/SettleAtShutdown
  6/0, Audit/Server/ShutdownNotice 3/0, Audit/Server/TeleportWatchAll 6/0, Social/TeleportWatch 9/0,
  Audit/Server/ReserveFlow 17/0.
- window 2, 03:00–03:01Z, after the Bootstrap line: a read-only scan of the 837 spec modules found 4 that mention
  Bootstrap (Social/ServerRole, Audit/Server ShutdownNotice, ShutdownChain, SoftShutdown); all re-run:
  Audit/Server/SoftShutdown **9/0**, Audit/Server/ShutdownChain 6/0, Audit/Server/ShutdownNotice 3/0, Social/ServerRole
  7/0, Audit/Server/SettleAtShutdown 6/0.
- The full suite was not run (the lead's job).

## Rollback

`rollback.lua` (generated by `tools/make_r8c.py`): restores ShutdownChain and Bootstrap from their after-checksums to
the before texts (every job dry-runs first: all or none), and turns `SoftShutdown.spec` into a skip (no deletions;
SoftShutdown stays, unused). To only switch the feature off, nothing is needed: it ships off.
Order: run it BEFORE audit-server's undo_R6H / undo_R5E / rollback_run.lua, which gate on the texts it restores
(Bootstrap 1251568182, ShutdownChain 1327057262). Dry-run in window 2 on the live texts: "dry ShutdownChain 7234 bytes
317716224 -> 1327057262", "dry Bootstrap 9343 bytes 4253898972 -> 1251568182", spec gate 802965594 (tools/rollback_dry.lua).
Tools: `tools/make_r8c.py` (hunks, after texts, push + rollback), `tools/make_creates.py` (the two new scripts),
`tools/run_specs.lua`, `tools/scan_bootstrap_readers.lua`.

## Live check owed (the user)

Publish while players are in a lobby (with the switch as it ships, OFF, first): two accounts in one lobby server and,
if possible, one in a match. Expect the banner "Server restarting for an update. Your progress is being saved.", then
Roblox's own move to a new server (lobby players together; the match player to a lobby), progress kept. If players are
disconnected instead, set `SoftShutdown.Config.Enabled = true`, publish again the same way and check the server log for
"soft shutdown (DeveloperUpdate): sending N player(s) to a new server" and "N of N left for a new server".
