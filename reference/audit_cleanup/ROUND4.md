# Round 4: what is left of the audit plan (2026-11-13 afternoon)

The user (12:2xZ): "Find out what needs to be done, and continue to work on it. Open up multiple chats/worktrees to
speed up the process." The bug-fix batch, Modular, Team rules, matchmaking prep, the overnight decisions, the dead
specs and the skips re-read are all LIVE in WIP (not published). This round takes the open items that code can still
close. The weapons and abilities line-up stays OUT (the user: "we'll do it later on").

Same rules as before: CONTRACT.md (ownership, checksums, before/ after/, rollback gated on after-checksums, records in
your CHANGES.md under a "Round 4" heading, no new UI, long files stay long). The user's blanket permission still holds
(DECISIONS_OVERNIGHT.md): take the audit's recommended fix. Anything that changes the LOOK or FEEL goes behind a switch
whose default keeps today's behaviour, or is listed for the user with your recommendation. Write every pick you make as
a row in DECISIONS_OVERNIGHT.md under "Round 4" (item, pick, switch, owner). Never publish.

Studio: one shared Studio (id in CONTRACT.md; `list_roblox_studios`). Build lock `.studio_lock` as before (FCFS,
hold at most 15 min, wait 2 min after releasing). New this round: a short MEASUREMENT or CHECK playtest is allowed for
any session: take `.studio_lock` AND `reference/admin_dashboard/build/.playtest_lock` (owner file: who, what, until
when), at most 15 min, Play only for your measurement (DiagnosticsController DevBridge PerfProbe Begin / Finish, or
your check), then stop Play and release both at once. Never run the full suite (the lead does).

When every item on your list is LIVE or closed with a reason, message the lead "<name>: round 4 done" with counts,
checksums and anything owed by the user. The lead then runs the full suite, the checksum pass and one full loop.

## audit-server
1. server_match #17: RankedService `Stop()` turns disconnected players into abandons, then waits for in-flight result
   writes with a deadline (the audit's fix). Spec with a fake store. Ranked stays closed.
2. server_match #7 (decision 4, docs already checked): add the `TeleportAsync` + `ReservedServerId` path inside
   TeleportAdapter behind a switch whose default is today's access-code flow; whatever records it keys must work for
   both. Specs with fakes; the live two-server test stays owed (list it).
3. client_ui_hud #13 (server side): the elimination tells the killer's client the real coin lines, `KillerStreak` and
   `FirstSplat` (the audit's fix). CombatantEliminated is frozen, so pick the compatible shape (optional fields, or a
   follow-up event); agree the schema with audit-gameplay (Shared.Networking) and tell audit-hud-ui (consumer).
4. LaunchCheck "test" names (its two errors at 12:33Z: `BundleCatalog.Bundles.TestBundle.DisplayName` and
   `ShopCatalog.Featured.Title`, both "TEST BUNDLE"): the player-facing name becomes "KOI SKIN BUNDLE" (the Shop
   page's own words: PageTitle KOI / PageSubtitle SKIN BUNDLE). If the showroom card's FitLine title shrinks it
   badly, use "KOI BUNDLE". The Id `TestBundle` stays (saved data). Update every spec that pins "TEST BUNDLE"
   (the lead OKs these cross-owner spec edits: record the checksums and tell their owners). Reverses the 10-08 S10
   placeholder name: say so in the decisions row.
5. The parts left with a recommended fix: #36 a short custom-lobby code expiry, refreshed while the lobby lives (if
   there is a clean hook; else close it with the reason); server_meta #40 "auto-pay finished but unclaimed dailies at
   rollover" behind a switch (pick the default you think the audit recommends and say why in the decisions row).
   server_match #50, #42 slosher globs, meta #50, meta #52 stay as you left them unless a playtest window now settles one.
6. server_match #25 (flag CFrame every Heartbeat): measure the server cost with a carried flag in a short CTF playtest.
   Build the weld only behind a switch, default off, unless the measurement and a look at the carried flag say it is
   clearly better; record the numbers.
7. Your "Live checks" list: the ones a Studio playtest can show (CharacterService Async load at every spawn, the flag
   drop cooldown, a special whose Start throws, recovery after a step error): do them in one playtest window if you
   can force them; list the rest as owed.

## audit-lobby-ui
1. From audit-server's Lows: the client PartyController still calls `IsFriendsWith` (use `IsFriendsWithAsync`), and the
   new party refusal `TargetLoading` has no message: give it one through the existing party notice path (no new UI).
2. The perf pass you parked (10): lobby #29 (LobbyController's step), #31-#33, #38 (ShopLayout `_render` closures), #40;
   meta #13, #14, #21, #28. Write on change / cache at bind; behaviour and look identical; existing specs green.
   Measure before and after with PerfProbe in short lobby playtests and put both numbers in CHANGES.md. Skip lobby #30
   and #44 (the user's HudPolished / HudCorner).
3. audit-server's TEST BUNDLE rename (its item 4): check every lobby / shop / loadout text that shows the bundle name
   still fits (showroom card title, "Comes with the ... (Shop)", the gift toast) and pass audit-server the spec hunks
   for your Shop specs if it asks.

## audit-hud-ui
1. The new custom-room refusal reasons `CreateCooldown`, `MatchInProgress`, `NotInMatch` (routed to you by
   audit-lobby-ui): readable lines in the Menus Room screens through the existing message path (no new UI).
2. client_ui_hud #13 (client side), after audit-server's item 3 lands: the coin feed and "First Splat" read the server's
   values instead of the client estimate; when a payout is seen, zero any coins still flying (the audit's fix).
3. client_ui_hud #9: RewardGranted carries MatchId (server side LIVE since window 2). If ResultsScreen does not yet
   ignore a reward for another match, add that compare + a spec.
4. #63 StageMapScreen: measure the per-frame writes in a short playtest; add per-property guards only if they cost.

## audit-gameplay
1. Your 17 "needs a device, the MicroProfiler or a check first" skips (cg #9 #10 #22 #23 #26 #27 #29 #30 #33 #49 #54
   #59 #61; shared #11 #22 #28 #31): do the PC half now in short measurement playtests (PerfProbe or os.clock
   instrumentation). Fix what shows a real cost or bug on PC (look unchanged, spec where possible); the phone half
   stays owed (list it with the PC numbers).
2. Shared.Networking: agree and add the elimination schema for client_ui_hud #13 with audit-server (its item 3).
3. cg#66 (depends on the server): settle it with audit-server now.
4. Your decision items (cg #8 #21 #57 #58; shared #4 #34 #39 #41 #44): write the recommended option for each; build it
   behind a switch only if it changes no look or feel, otherwise list it for the user with your recommendation.

## testingmap (new session)
TestingMap is in the live rotation and is the only Free For All map. MapValidator reports 23 known errors that the
Maps/TidewaterPlaza spec now tolerates as a ratchet (lead, 06:02Z): 13 `Geometry.ZFighting` + 9 `Geometry.SharedSidePlane`
overlaps between parts named "Part", and 1 `Paint.UnsupportedShape` (a cylinder pillar carrying PaintSurface, which the
runtime already skips).
1. Fix each with the smallest geometry change that removes the overlap (trim or nudge within the validator's own
   tolerance), never moving a walkable top surface in a way that changes paint, spawns, nav goals, jump pads or bot
   paths. Drop PaintSurface from the cylinder.
2. Record every changed part (path, old and new CFrame / Size / tags) and write `rollback.lua` that puts them back.
3. Then remove TestingMap's known-debt entry from `Tests.Maps["TidewaterPlaza.spec"]` (the lead's ratchet:
   `local known = ({ TestingMap = { Max = 23, ... } })[mapId]`), and run Maps/, the bot / nav specs and one short
   bot playtest on TestingMap (force-a-map recipe in memory `map-bots-testingmap.md`).
Owns: `ServerStorage.Maps.TestingMap` and `Tests.Maps["TidewaterPlaza.spec"]` only. Records: `reference/audit_cleanup/testingmap/`.

## lead
- RELEASE_CHECKLIST.md for the user (RULES_AND_SCALE.md item), the full suite + the UiFx real-time specs with Studio in
  front, the checksum pass, one full loop with the console open, the results page, memory.

## Added 13:5xZ: Remove Ranked (the user: "Remove Ranked")
Asked whether to keep ranked closed by hiding its playlists, the user answered "Remove Ranked". Lead's reading: ranked is
removed from the game for players, reversibly. One switch, `RankedConfig.Enabled = false` (audit-server adds it), that
every ranked surface obeys:
- audit-server: no ranked playlist is queueable or listed anywhere (QueueRules, playlist lists, OpenMatches); RankedService
  opens no stores or sessions; players' saved ranked records stay untouched (no migration, nothing deleted). Spec:
  with Enabled = false, a ranked queue is refused and absent from every list sent to clients. Then tell audit-lobby-ui,
  audit-gameplay and audit-hud-ui the switch is live.
- audit-lobby-ui: the Gamemodes screen loses the RANKED section and the Ranked card (gone, not locked or greyed: the
  hide-until-available rule) and the layout closes the gap at PC / tablet / phone sizes; any other lobby way into ranked
  is hidden. LaunchCheck: the ranked-storage rule passes while Enabled = false, and a new error fires if Enabled = false
  but a ranked playlist is still queueable.
- audit-gameplay: RankedController and any ranked client UI (rank panel, badges) do nothing while Enabled = false.
- audit-hud-ui: any ranked line in the HUD, menus or results (rank change, ranked labels) is hidden while Enabled = false.
Code stays in the place (dormant); deleting it is a separate step only if the user asks. Decision row R4-n in
DECISIONS_OVERNIGHT.md (audit-server writes it). Look changes: only the removal of the ranked section itself.
