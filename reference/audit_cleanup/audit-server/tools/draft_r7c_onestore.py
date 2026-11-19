#!/usr/bin/env python3
"""Draft R7C (decision R5-14 follow-up; the lead's full suite 00:29-00:32Z): the one-DataStore rule names the kick record's
store as its one switch-gated exception.

Data/SingleStore ("opens DataStores only in the profile store adapter and the switched-off ranked store") failed on
"ServerScriptService.Server.Services.SecurityService: GetDataStore x1": R6G's kick record (server_meta #41) opens its own
store, "InkwaveKicks". The rule stays. The code is already what the lead asked for: the store is opened lazily, inside
realRecordKick only, which runs only after a REAL kick while SecurityConfig.Actions.Kick.Record is on (false; Studio never
kicks). So:
- Tests.Data.SingleStore.spec names SecurityService as the one switch-gated exception (like RankedService behind
  RankedConfig.Storage.UseDataStores): GetDataStore allowed there, exactly one call, and a new case that the switch is off
  by default and the call sits behind it (the gate's text, as the ranked case checks UseDataStores).
- Comments saying so: SecurityService's realRecordKick and DataService's "ONE DataStore" header line.
No behaviour change. Bases: SingleStore.spec pulled_w2/ (1241996077); SecurityService / DataService r5/after6/ (round 5's
live texts, 3107277560 / 3640503002).

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r7c_onestore.py
"""

NAME = "R7C"
S = "ServerScriptService.Server.Services."
NOTE = "(audit 2026-11-13, round 5: R5-14)"

JOBS = [
    ("ServerStorage.Tests.Data.SingleStore.spec", "pulled_w2", [
        ("⇥store) and RankedService (behind RankedConfig.Storage.UseDataStores, false) may call them. The global\n"
         "⇥item exists record is a key of that same store.\n",
         "⇥store) and RankedService (behind RankedConfig.Storage.UseDataStores, false) may call them. The global\n"
         "⇥item exists record is a key of that same store.\n"
         f"⇥{NOTE} The one other switch-gated exception: SecurityService's kick record store\n"
         "⇥(\"InkwaveKicks\"), opened lazily only on a real kick while SecurityConfig.Actions.Kick.Record is on (false).\n"),
        ("local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)\n"
         "local DataConfig = require(ServerScriptService.Server.Services.DataService.DataConfig)\n",
         "local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)\n"
         "local DataConfig = require(ServerScriptService.Server.Services.DataService.DataConfig)\n"
         f"local SecurityConfig = require(ServerScriptService.Server.Services.SecurityService.SecurityConfig) -- {NOTE}\n"),
        ("⇥[\"ServerScriptService.Server.Services.RankedService\"] = { GetDataStore = true, GetOrderedDataStore = true },\n"
         "}\n",
         "⇥[\"ServerScriptService.Server.Services.RankedService\"] = { GetDataStore = true, GetOrderedDataStore = true },\n"
         f"⇥-- {NOTE} the kick record's own store, behind SecurityConfig.Actions.Kick.Record (false)\n"
         "⇥[\"ServerScriptService.Server.Services.SecurityService\"] = { GetDataStore = true },\n"
         "}\n"),
        ("⇥⇥t.it(\"opens DataStores only in the profile store adapter and the switched-off ranked store\", function()\n",
         "⇥⇥t.it(\"opens DataStores only in the profile store adapter and the switched-off ranked and kick record stores\", function()\n"),
        ("⇥⇥⇥t.expect(seen[\"ServerScriptService.Server.Services.DataService.RobloxDataStore\"]).toEqual({ GetDataStore = 1 })\n"
         "⇥⇥end)\n",
         "⇥⇥⇥t.expect(seen[\"ServerScriptService.Server.Services.DataService.RobloxDataStore\"]).toEqual({ GetDataStore = 1 })\n"
         f"⇥⇥⇥-- {NOTE} and the kick record opens its store in one place only\n"
         "⇥⇥⇥t.expect(seen[\"ServerScriptService.Server.Services.SecurityService\"]).toEqual({ GetDataStore = 1 })\n"
         "⇥⇥end)\n"),
        ("⇥⇥t.it(\"keeps the global exists record in the profile store, under one key that no profile can take\", function()\n",
         f"⇥⇥-- {NOTE} the switch-gated exception: off by default, and the store is reached only behind the switch\n"
         "⇥⇥t.it(\"keeps the kick record off its own store by default\", function()\n"
         "⇥⇥⇥t.expect((SecurityConfig.Actions.Kick :: any).Record).toBe(false)\n"
         "⇥⇥⇥local security = readSource(ServerScriptService.Server.Services.SecurityService :: ModuleScript) :: string\n"
         "⇥⇥⇥t.expect(string.find(security, \"kickPolicy.Record == true\", 1, true) ~= nil).toBe(true)\n"
         "⇥⇥⇥t.expect(string.find(security, \"local function realRecordKick\", 1, true) ~= nil).toBe(true)\n"
         "⇥⇥end)\n"
         "\n"
         "⇥⇥t.it(\"keeps the global exists record in the profile store, under one key that no profile can take\", function()\n"),
    ]),
    (S + "SecurityService", "r5/after6", [
        ("-- player). It runs only after a real kick, which never happens in Studio. Three tries; the last error is raised.\n",
         "-- player). It runs only after a real kick, which never happens in Studio. Three tries; the last error is raised.\n"
         f"-- {NOTE} The one switch-gated exception to the one-DataStore rule (Tests/Data/SingleStore): this store is\n"
         "-- opened here only, lazily, after a real kick while SecurityConfig.Actions.Kick.Record is on (false).\n"),
    ]),
    (S + "DataService", "r5/after6", [
        ("⇥else in the game opens a DataStore while RankedConfig.Storage.UseDataStores is off.\n",
         "⇥else in the game opens a DataStore while RankedConfig.Storage.UseDataStores is off\n"
         f"⇥{NOTE} and SecurityConfig.Actions.Kick.Record is off (its kick record store, opened only on a real kick).\n"),
    ]),
]

NEW_MODULES: list = []
