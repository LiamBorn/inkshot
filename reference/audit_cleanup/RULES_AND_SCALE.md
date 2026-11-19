# Audit plan, sections after "Modular": Team rules + Getting ready for global matchmaking (2026-11-13)

The user (03:45Z): do "Rules + matchmaking prep" before the final playtest; the Target weapons line-up is a separate
project afterwards. The final playtest and the full suite run LAST, after everything below and MODULAR.md is live.
Same CONTRACT.md rules (ownership, locks, checksums, records, no look changes, no new UI). Records: a "Rules + scale"
section in your CHANGES.md.

## Team rules → automated checks (what is not already a spec)

Already covered: data never deleted on load (Audit/Server UnknownIds), the client clock only makes things later
(FutureClientTime), test arena out of the vote (VoteMaps), craterig Studio-only (AdminTools).

**audit-server**
- Guard spec for "server-only numbers stay on the server": no `SecurityConfig` under ReplicatedStorage, and none of the
  fields shared #3 moved is back in a Shared config (lands with or after window 3).
- server_match#54 (MODULAR.md): test-only hooks error outside Studio, plus a spec that pins it.

**audit-lobby-ui**
- `ServerStorage.DevTools.LaunchCheck` (new module, Studio-only, read-only): `Run() -> { Ok, Errors, Warnings }`.
  Errors: any developer product / gamepass id that is 0 (ShopCatalog, BundleCatalog, StoreService catalogs); any
  player-facing item, bundle or featured name containing "test" (case-insensitive; e.g. "TEST BUNDLE");
  `RankedConfig.Storage.UseDataStores` false while a ranked playlist is queueable on live servers; a test map
  (IsTestMap without being in a rotation / queue map list, or SpecArena) left in ServerStorage.Maps.
  Warnings: rollback folders still in ServerStorage (name *Rollback*, AuditRollback), the size of StarterGui.UI.Drafts,
  the known failing asset ids (106704634675254 Party Remove icon, 203785492) if still referenced.
  A spec runs it against fakes (each rule fires) and a DevTools note says how to run it before a publish
  (`require(ServerStorage.DevTools.LaunchCheck).Run()`). It is EXPECTED to report errors today (product ids are 0,
  TEST BUNDLE): it must not be part of the normal suite's pass / fail.

**lead**
- `reference/audit_cleanup/RELEASE_CHECKLIST.md` for the user: tests green, one full loop played with the console open
  and zero errors / failed assets, LaunchCheck clean, rollback folders removed once a build is accepted.

## Getting ready for global matchmaking (code that can be done now; all audit-server)

- **Knowing what happens:** send analytics for queue time (search start → match found, per playlist), match fill
  (humans and bots at start), teleport failures (reason, playlist), kicks (category, never the user's own words) and
  save failures, through the game's AnalyticsService (no player names in event fields).
- **Teleports:** every server teleport (TeleportAdapter, party trips, return to lobby) retries with a short backoff and
  then reports a failure the client already handles; count failures for the analytics above.
- **Update day:** in the server's BindToClose, read Roblox's close reason; on an update or developer shutdown, tell the
  players with the existing notice path and flush saves before the server goes (no soft-shutdown teleport: that is a
  decision for the user, list it).
- **Budgets:** count MemoryStore and DataStore requests per minute (in the adapters / DataService) and add a read-only
  admin command (or extend an existing one) that prints the counts against Roblox's published limits, so a load test can
  read them. Confirm the queues are one per playlist (and say whether skill bands exist).
- **Not now (decisions / need Roblox docs or real servers):** ranked records in the profile (fix 3, before ranked opens),
  the reserved-server API move, matching by region, the load test itself.
