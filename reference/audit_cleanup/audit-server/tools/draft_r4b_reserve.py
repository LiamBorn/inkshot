"""R4B (audit 2026-11-13, round 4, item 2: server_match#7, overnight decision 4), checked by tools/check_draft.py.

The TeleportAsync + TeleportOptions.ReservedServerId path, inside TeleportAdapter, behind QueueConfig.Matchmaking.ReserveFlow:
  "AccessCode"        today's flow, the default and the rollback; every call, record and key exactly as before.
  "ReservedServerId"  the Creator Hub's recommended path (ReserveServer, ReserveServerAsync and TeleportToPrivateServer are
                      marked deprecated). TeleportAdapter.ReserveServer calls nothing and returns one new GUID
                      (HttpService:GenerateGUID(false)) as the access code (the teleport handle), the private server id
                      (the match record's key) and a 4th value (the ReservedServerId). TeleportToReserved reads its
                      `accessCode` as that GUID: TeleportOptions.ReservedServerId, and a copy of the TeleportData with
                      ReservedServerId = the GUID. Tickets, reconnect records and open-match entries keep carrying the
                      handle in their AccessCode field (a ticket keeps only known fields: QueueService parseTicket), so
                      late joiners (reconnect, open matches, TeleportWatch's retries) go by ReservedServerId with no change
                      in MatchReconnect / OpenMatches / TeleportWatch.
Keys: the record is written under the launch's PrivateServerId (= the GUID in the new flow) and names its
ReservedServerId. The match server (MatchPlaceReceiver) reads under game.PrivateServerId first (as today); in the new flow
only, when nothing is there (a ReservedServerId server's PrivateServerId may not be the GUID: unknown, the reason for the
switch) it looks the record up under the arrivals' TeleportData key for up to RosterWait s, taking it only when it was
written under that very key, names that player and is claimed for this JobId (UpdateAsync ClaimedBy; another server's
claim is refused). That key is then the server's: the record's removal, readEntry / follow (its arcade entry), and each
next match's record carries ReservedServerId (MatchmakingService's registry calls need the two hunks in the R4B report:
Admit / OnStarted / BindToClose key by record.ReservedServerId or the PrivateServerId; read-only here, another agent's file).
mock(flow?) is "AccessCode" unless told (old specs stay put); default() hands it the config's flow (the Studio trip
follows the switch; StudioTrip finds the server by the reservation's AccessCode as before).
The deprecated ReserveServer fallback stays (the default flow must not change; it is pcall-wrapped, so its removal by
Roblox only makes it fail; the new flow never calls it).
+ new spec Audit/Server/ReserveFlow.
"""

NAME = "R4B"
S = "ServerScriptService.Server.Services."
TAG = "(audit 2026-11-13, round 4: server_match#7)"

JOBS = [
    ("ReplicatedStorage.Shared.Config.QueueConfig", "pull", [
        ("⇥⇥TeleportRetries = 3, -- TeleportInitFailed retries (TeleportWatch) before the search starts again\n",
         "⇥⇥TeleportRetries = 3, -- TeleportInitFailed retries (TeleportWatch) before the search starts again\n"
         "⇥⇥-- " + TAG + " how a match's reserved server is reserved and reached (TeleportAdapter;\n"
         "⇥⇥-- the Creator Hub marks ReserveServer, ReserveServerAsync and TeleportToPrivateServer deprecated):\n"
         "⇥⇥--   \"AccessCode\" (today's flow, the default and the rollback): ReserveServerAsync (ReserveServer its fallback) gives an\n"
         "⇥⇥--   access code and the server's PrivateServerId, which keys the match record; teleports set ReservedServerAccessCode.\n"
         "⇥⇥--   \"ReservedServerId\" (the recommended path): no reservation call; the lobby makes a GUID that keys the record and\n"
         "⇥⇥--   stands where the access code stood (tickets, reconnect records, open-match entries); every teleport there sets\n"
         "⇥⇥--   TeleportOptions.ReservedServerId to it and TeleportData carries it, for a match server whose PrivateServerId is\n"
         "⇥⇥--   not the GUID (MatchPlaceReceiver). Switch only after the live two-server test, restarting every server either way\n"
         "⇥⇥--   (a lobby on the other flow would read a ticket's handle wrongly).\n"
         "⇥⇥ReserveFlow = \"AccessCode\" :: \"AccessCode\" | \"ReservedServerId\",\n"),
    ]),
    (S + "MatchmakingService.TeleportAdapter", "pull", [
        ("⇥Owner: Chat 21.\n]]\n",
         "⇥" + TAG + " Two flows, QueueConfig.Matchmaking.ReserveFlow (real() and\n"
         "⇥mock() take one for specs). \"AccessCode\", the default, is all of the above, unchanged. \"ReservedServerId\" (the Creator\n"
         "⇥Hub's recommended path; ReserveServer, ReserveServerAsync and TeleportToPrivateServer are marked deprecated): ReserveServer\n"
         "⇥calls nothing and returns one new GUID (HttpService:GenerateGUID) as the access code, the private server id and a 4th\n"
         "⇥value, the ReservedServerId; TeleportToReserved reads its `accessCode` as that GUID: TeleportOptions.ReservedServerId (the\n"
         "⇥first teleport starts the server, later ones join it) and a copy of the TeleportData with ReservedServerId = the GUID,\n"
         "⇥for a match server whose game.PrivateServerId is not the GUID (MatchPlaceReceiver). mock() is \"AccessCode\" unless told\n"
         "⇥(specs stay put); default() hands it the config's flow (the Studio trip follows the switch). The deprecated ReserveServer\n"
         "⇥fallback stays in the \"AccessCode\" flow: that flow must not change, and the call is pcall-wrapped (a plain failure once\n"
         "⇥Roblox removes it).\n"
         "⇥Owner: Chat 21.\n]]\n"),
        ("local TeleportService = game:GetService(\"TeleportService\")\n",
         "local HttpService = game:GetService(\"HttpService\") -- " + TAG + " the ReservedServerId GUID\n"
         "local TeleportService = game:GetService(\"TeleportService\")\n"),
        ("local Log = require(ReplicatedStorage.Shared.Utilities.Log)\n",
         "local Log = require(ReplicatedStorage.Shared.Utilities.Log)\n"
         "local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig) -- " + TAG + " ReserveFlow\n"),
        ("export type TeleportAdapter = {\n"
         "⇥IsMock: boolean,\n"
         "⇥-- (true, accessCode, privateServerId) or (false, error).\n"
         "⇥ReserveServer: (self: TeleportAdapter, placeId: number) -> (boolean, string?, string?),\n",
         "-- " + TAG + " QueueConfig.Matchmaking.ReserveFlow: how a match's reserved server is reached\n"
         "export type ReserveFlow = \"AccessCode\" | \"ReservedServerId\"\n"
         "\n"
         "export type TeleportAdapter = {\n"
         "⇥IsMock: boolean,\n"
         "⇥-- (true, accessCode, privateServerId) or (false, error).\n"
         "⇥-- " + TAG + " \"ReservedServerId\": (true, guid, guid, guid), the GUID being the handle\n"
         "⇥-- TeleportToReserved takes in the access code's place, the match record's key and (4th) the ReservedServerId\n"
         "⇥ReserveServer: (self: TeleportAdapter, placeId: number) -> (boolean, string?, string?, string?),\n"),
        ("export type MockReservation = { PlaceId: number, AccessCode: string, PrivateServerId: string }\n"
         "export type MockTeleport = { Kind: \"Reserved\" | \"Place\", UserIds: { number }, PlaceId: number, AccessCode: string?, Data: any }\n",
         "-- " + TAG + " ReservedServerId: the \"ReservedServerId\" flow's GUID (a reservation's AccessCode and\n"
         "-- PrivateServerId are it too; a teleport there has no AccessCode, as the real one sets none)\n"
         "export type MockReservation = { PlaceId: number, AccessCode: string, PrivateServerId: string, ReservedServerId: string? }\n"
         "export type MockTeleport = { Kind: \"Reserved\" | \"Place\", UserIds: { number }, PlaceId: number, AccessCode: string?, Data: any, ReservedServerId: string? }\n"),
        ("⇥ReserveServer: (self: MockTeleportAdapter, placeId: number) -> (boolean, string?, string?),\n",
         "⇥ReserveServer: (self: MockTeleportAdapter, placeId: number) -> (boolean, string?, string?, string?), -- " + TAG + "\n"),
        ("⇥return ids\nend\n\nfunction TeleportAdapter.real(log: Log.Logger?): TeleportAdapter\n"
         "⇥local logger = log or Log.new(\"TeleportAdapter\")\n"
         "⇥local adapter = { IsMock = false }\n",
         "⇥return ids\nend\n\n"
         "-- " + TAG + " The flow: the one given, else QueueConfig.Matchmaking.ReserveFlow;\n"
         "-- anything but \"ReservedServerId\" is today's \"AccessCode\".\n"
         "local function flowOf(given: ReserveFlow?): ReserveFlow\n"
         "⇥local value: any = if given ~= nil then given else (QueueConfig :: any).Matchmaking.ReserveFlow\n"
         "⇥return if value == \"ReservedServerId\" then \"ReservedServerId\" else \"AccessCode\"\n"
         "end\n"
         "\n"
         "-- " + TAG + " The \"ReservedServerId\" flow's TeleportData: a copy with\n"
         "-- ReservedServerId = the GUID (TeleportWatch resends the caller's table); a hint that is not a table stays as it is.\n"
         "local function withReservedKey(data: any?, guid: string): any?\n"
         "⇥if data ~= nil and type(data) ~= \"table\" then\n"
         "⇥⇥return data\n"
         "⇥end\n"
         "⇥local copy: { [string]: any } = if data ~= nil then table.clone(data) else {}\n"
         "⇥copy.ReservedServerId = guid\n"
         "⇥return copy\n"
         "end\n"
         "\n"
         "-- " + TAG + " real()'s stand-ins for specs: a fake TeleportService\n"
         "-- (ReserveServerAsync, ReserveServer, TeleportAsync), the flow (default the config's) and the GUID maker (default\n"
         "-- HttpService:GenerateGUID(false)).\n"
         "export type RealOptions = { Service: any?, Flow: ReserveFlow?, NewGuid: (() -> string)? }\n"
         "\n"
         "function TeleportAdapter.real(log: Log.Logger?, overrides: RealOptions?): TeleportAdapter\n"
         "⇥local logger = log or Log.new(\"TeleportAdapter\")\n"
         "⇥local adapter = { IsMock = false }\n"
         "⇥-- " + TAG + " TeleportService (or a spec's fake), the flow, the GUID maker\n"
         "⇥local given: RealOptions = overrides or {}\n"
         "⇥local service: any = given.Service or TeleportService\n"
         "⇥local flow = flowOf(given.Flow)\n"
         "⇥local newGuid: () -> string = given.NewGuid or function(): string\n"
         "⇥⇥return HttpService:GenerateGUID(false)\n"
         "⇥end\n"),
        ("⇥⇥⇥⇥TeleportService:TeleportAsync(placeId, players, options)\n",
         "⇥⇥⇥⇥service:TeleportAsync(placeId, players, options) -- " + TAG + " TeleportService or a spec's fake\n"),
        ("⇥function adapter.ReserveServer(_self: TeleportAdapter, placeId: number): (boolean, string?, string?)\n"
         "⇥⇥-- (matchmaking 2026-10-20, F5) ReserveServerAsync -> (accessCode, privateServerId); the deprecated call stays the\n"
         "⇥⇥-- fallback should the new one fail or not name the private server (the match record is keyed by it)\n"
         "⇥⇥local ok, accessCode, privateServerId = pcall(function()\n"
         "⇥⇥⇥return TeleportService:ReserveServerAsync(placeId)\n",
         "⇥function adapter.ReserveServer(_self: TeleportAdapter, placeId: number): (boolean, string?, string?, string?)\n"
         "⇥⇥-- " + TAG + " \"ReservedServerId\": nothing to reserve or call; the GUID names the\n"
         "⇥⇥-- server (the first TeleportAsync with it starts it) and keys the match record\n"
         "⇥⇥if flow == \"ReservedServerId\" then\n"
         "⇥⇥⇥local guid = newGuid()\n"
         "⇥⇥⇥return true, guid, guid, guid\n"
         "⇥⇥end\n"
         "⇥⇥-- (matchmaking 2026-10-20, F5) ReserveServerAsync -> (accessCode, privateServerId); the deprecated call stays the\n"
         "⇥⇥-- fallback should the new one fail or not name the private server (the match record is keyed by it)\n"
         "⇥⇥local ok, accessCode, privateServerId = pcall(function()\n"
         "⇥⇥⇥return service:ReserveServerAsync(placeId) -- " + TAG + " TeleportService or a spec's fake\n"),
        ("⇥⇥⇥return (TeleportService :: any):ReserveServer(placeId)\n",
         "⇥⇥⇥return service:ReserveServer(placeId) -- " + TAG + " TeleportService or a spec's fake\n"),
        ("⇥⇥local options = Instance.new(\"TeleportOptions\")\n⇥⇥options.ReservedServerAccessCode = accessCode\n",
         "⇥⇥local options = Instance.new(\"TeleportOptions\")\n"
         "⇥⇥-- " + TAG + " \"ReservedServerId\": `accessCode` is the match's GUID (ReserveServer's\n"
         "⇥⇥-- handle): TeleportOptions.ReservedServerId, and a copy of the TeleportData carries it for the match server\n"
         "⇥⇥if flow == \"ReservedServerId\" then\n"
         "⇥⇥⇥(options :: any).ReservedServerId = accessCode\n"
         "⇥⇥⇥data = withReservedKey(data, accessCode)\n"
         "⇥⇥else\n"
         "⇥⇥⇥options.ReservedServerAccessCode = accessCode\n"
         "⇥⇥end\n"),
        ("function TeleportAdapter.mock(): MockTeleportAdapter\n⇥local counter = 0\n⇥local adapter: MockTeleportAdapter\n",
         "function TeleportAdapter.mock(reserveFlow: ReserveFlow?): MockTeleportAdapter\n"
         "⇥local counter = 0\n"
         "⇥local adapter: MockTeleportAdapter\n"
         "⇥-- " + TAG + " \"AccessCode\" unless told (specs stay put whatever the switch)\n"
         "⇥local flow: ReserveFlow = if reserveFlow == \"ReservedServerId\" then \"ReservedServerId\" else \"AccessCode\"\n"),
        ("⇥⇥ReserveServer = function(_self: MockTeleportAdapter, placeId: number): (boolean, string?, string?)\n"
         "⇥⇥⇥if adapter.FailReserve then\n"
         "⇥⇥⇥⇥return false, adapter.FailReserve, nil\n"
         "⇥⇥⇥end\n"
         "⇥⇥⇥counter += 1\n",
         "⇥⇥ReserveServer = function(_self: MockTeleportAdapter, placeId: number): (boolean, string?, string?, string?)\n"
         "⇥⇥⇥if adapter.FailReserve then\n"
         "⇥⇥⇥⇥return false, adapter.FailReserve, nil\n"
         "⇥⇥⇥end\n"
         "⇥⇥⇥counter += 1\n"
         "⇥⇥⇥-- " + TAG + " \"ReservedServerId\": a stand-in GUID is the handle, the server and\n"
         "⇥⇥⇥-- the 4th value (StudioTrip still finds the server by the reservation's AccessCode)\n"
         "⇥⇥⇥if flow == \"ReservedServerId\" then\n"
         "⇥⇥⇥⇥local guid = \"mock-reserved-\" .. tostring(counter)\n"
         "⇥⇥⇥⇥table.insert(adapter.Reservations, { PlaceId = placeId, AccessCode = guid, PrivateServerId = guid, ReservedServerId = guid })\n"
         "⇥⇥⇥⇥return true, guid, guid, guid\n"
         "⇥⇥⇥end\n"),
        ("⇥⇥⇥table.insert(adapter.Teleports, {\n⇥⇥⇥⇥Kind = \"Reserved\",\n",
         "⇥⇥⇥-- " + TAG + " \"ReservedServerId\": recorded as the real one sends it\n"
         "⇥⇥⇥-- (ReservedServerId, no access code, the GUID in a copy of the data)\n"
         "⇥⇥⇥if flow == \"ReservedServerId\" then\n"
         "⇥⇥⇥⇥table.insert(adapter.Teleports, {\n"
         "⇥⇥⇥⇥⇥Kind = \"Reserved\",\n"
         "⇥⇥⇥⇥⇥UserIds = userIdsOf(players),\n"
         "⇥⇥⇥⇥⇥PlaceId = placeId,\n"
         "⇥⇥⇥⇥⇥AccessCode = nil,\n"
         "⇥⇥⇥⇥⇥ReservedServerId = accessCode,\n"
         "⇥⇥⇥⇥⇥Data = withReservedKey(data, accessCode),\n"
         "⇥⇥⇥⇥})\n"
         "⇥⇥⇥⇥return true, nil\n"
         "⇥⇥⇥end\n"
         "⇥⇥⇥table.insert(adapter.Teleports, {\n⇥⇥⇥⇥Kind = \"Reserved\",\n"),
        ("⇥⇥return TeleportAdapter.mock() :: any\n",
         "⇥⇥-- " + TAG + " the config's flow: the Studio trip follows the switch\n"
         "⇥⇥return TeleportAdapter.mock(flowOf(nil)) :: any\n"),
    ]),
    (S + "MatchmakingService.Launcher", "after", [
        ("⇥Owner: Chat 21.\n]]\n",
         "⇥" + TAG + " QueueConfig.Matchmaking.ReserveFlow \"ReservedServerId\": the adapter's\n"
         "⇥\"reservation\" is a new GUID (no Roblox call) that stands as the access code (the teleport handle) and the private server\n"
         "⇥id (the record's key); the record and the result also name it ReservedServerId (nil in the \"AccessCode\" flow).\n"
         "⇥Owner: Chat 21.\n]]\n"),
        ("⇥AccessCode: string?,\n⇥PrivateServerId: string?,\n}\n",
         "⇥AccessCode: string?,\n"
         "⇥PrivateServerId: string?,\n"
         "⇥ReservedServerId: string?, -- " + TAG + " the \"ReservedServerId\" flow's GUID; nil otherwise\n"
         "}\n"),
        ("⇥⇥local reserved, accessCode, privateServerId = options.Teleport:ReserveServer(placeId)\n",
         "⇥⇥-- " + TAG + " the \"ReservedServerId\" flow's 4th value: the GUID (the access code and\n"
         "⇥⇥-- the private server id are it too there); nil in the \"AccessCode\" flow\n"
         "⇥⇥local reserved, accessCode, privateServerId, reservedServerId = options.Teleport:ReserveServer(placeId)\n"),
        ("⇥⇥⇥Parties = request.Parties, -- (PartyUI r2 2026-11-08, D9 / D10) MatchPlaceReceiver.parseRecord validates them\n⇥⇥}\n",
         "⇥⇥⇥Parties = request.Parties, -- (PartyUI r2 2026-11-08, D9 / D10) MatchPlaceReceiver.parseRecord validates them\n"
         "⇥⇥⇥-- " + TAG + " the key it is written under, in that flow: a match server takes a\n"
         "⇥⇥⇥-- record found under an arrival's TeleportData key only when it names that key (MatchPlaceReceiver)\n"
         "⇥⇥⇥ReservedServerId = reservedServerId,\n"
         "⇥⇥}\n"),
        ("⇥⇥⇥PrivateServerId = privateServerId,\n⇥⇥}\n",
         "⇥⇥⇥PrivateServerId = privateServerId,\n"
         "⇥⇥⇥ReservedServerId = reservedServerId, -- " + TAG + "\n"
         "⇥⇥}\n"),
    ]),
    (S + "MatchmakingService.MatchPlaceReceiver", "after", [
        ("⇥Owner: Chat 21.\n]]\n",
         "⇥" + TAG + " QueueConfig.Matchmaking.ReserveFlow \"ReservedServerId\" (off by\n"
         "⇥default): the lobby keys the record by the match's GUID (TeleportOptions.ReservedServerId), which may not be this server's\n"
         "⇥PrivateServerId. Not found under the PrivateServerId, the record is looked up under the arrivals' TeleportData key\n"
         "⇥(ReservedServerId) for up to RosterWait s: taken only when it was written under that very key, names that player and is\n"
         "⇥claimed for this JobId (UpdateAsync; a record another server claimed is refused), so a spoofed key cannot pull another\n"
         "⇥match's record here. That key is this server's from then on: the record's removal and the arcade entry (readEntry /\n"
         "⇥follow); the record, and each next match's, carries it as ReservedServerId (MatchmakingService keys its registry calls by\n"
         "⇥it). \"AccessCode\" (today's flow): unchanged.\n"
         "⇥Owner: Chat 21.\n]]\n"),
        ("⇥-- (PartyUI r2 2026-11-08, D9 / D10) the queue match's parties (2+ players each); nil = none\n⇥Parties: { MatchParty }?,\n",
         "⇥-- (PartyUI r2 2026-11-08, D9 / D10) the queue match's parties (2+ players each); nil = none\n"
         "⇥Parties: { MatchParty }?,\n"
         "⇥-- " + TAG + " the \"ReservedServerId\" flow's GUID: the key the lobby wrote this\n"
         "⇥-- record (and listed its arcade entry) under; nil in the \"AccessCode\" flow\n"
         "⇥ReservedServerId: string?,\n"),
        ("⇥PartyTeams: boolean?,\n}\n",
         "⇥PartyTeams: boolean?,\n"
         "⇥-- " + TAG + " ReserveFlow (default QueueConfig.Matchmaking.ReserveFlow): under\n"
         "⇥-- \"ReservedServerId\" a record not found under PrivateServerId is looked up under an arrival's TeleportData key\n"
         "⇥-- (ReservedKeyOf, default Player:GetJoinData().TeleportData.ReservedServerId) and claimed for JobId (default\n"
         "⇥-- Deployment.GetJobId())\n"
         "⇥ReserveFlow: string?,\n"
         "⇥ReservedKeyOf: ((player: Player) -> string?)?,\n"
         "⇥JobId: string?,\n"
         "}\n"),
        ("⇥⇥Parties = parseParties(value.Parties, value.UserIds), -- (PartyUI r2 2026-11-08, D9 / D10)\n⇥}\n",
         "⇥⇥Parties = parseParties(value.Parties, value.UserIds), -- (PartyUI r2 2026-11-08, D9 / D10)\n"
         "⇥⇥-- " + TAG + " the \"ReservedServerId\" flow's GUID (its key)\n"
         "⇥⇥ReservedServerId = if type(value.ReservedServerId) == \"string\" and #value.ReservedServerId > 0 and #value.ReservedServerId <= MAX_ID_LENGTH\n"
         "⇥⇥⇥then value.ReservedServerId\n"
         "⇥⇥⇥else nil,\n"
         "⇥}\n"),
        ("⇥local mapName = options.RecordMapName or Launcher.MATCH_RECORDS_MAP\n",
         "⇥local mapName = options.RecordMapName or Launcher.MATCH_RECORDS_MAP\n"
         "⇥-- " + TAG + " the flow, and the key this server's record was found under: its\n"
         "⇥-- PrivateServerId, or in the \"ReservedServerId\" flow maybe an arrival's TeleportData key (findByTeleportKey); the\n"
         "⇥-- record's removal and the arcade entry (readEntry / follow) use it\n"
         "⇥local reserveFlow: string = options.ReserveFlow or (QueueConfig :: any).Matchmaking.ReserveFlow or \"AccessCode\"\n"
         "⇥local serverKey: string = options.PrivateServerId\n"
         "⇥local reservedKeyOf: (player: Player) -> string? = options.ReservedKeyOf\n"
         "⇥⇥or function(player: Player): string?\n"
         "⇥⇥⇥if typeof(player) ~= \"Instance\" then\n"
         "⇥⇥⇥⇥return nil\n"
         "⇥⇥⇥end\n"
         "⇥⇥⇥local ok, joinData = pcall(function(): any\n"
         "⇥⇥⇥⇥return player:GetJoinData()\n"
         "⇥⇥⇥end)\n"
         "⇥⇥⇥local data = if ok and type(joinData) == \"table\" then joinData.TeleportData else nil\n"
         "⇥⇥⇥local key = if type(data) == \"table\" then data.ReservedServerId else nil\n"
         "⇥⇥⇥return if type(key) == \"string\" and #key > 0 and #key <= MAX_ID_LENGTH then key else nil\n"
         "⇥⇥end\n"),
        ("⇥⇥local ok, entry = pcall(reg.Get, reg, queueId, options.PrivateServerId)\n",
         "⇥⇥local ok, entry = pcall(reg.Get, reg, queueId, serverKey) -- " + TAG + " the record's key\n"),
        ("⇥⇥⇥pcall(reg.Close, reg, entry.QueueId, options.PrivateServerId)\n",
         "⇥⇥⇥pcall(reg.Close, reg, entry.QueueId, serverKey) -- " + TAG + " the record's key\n"),
        ("⇥⇥⇥⇥⇥QueueId = queueId,\n⇥⇥⇥⇥⇥Seats = playlist.MaxPlayers,\n⇥⇥⇥⇥}\n",
         "⇥⇥⇥⇥⇥QueueId = queueId,\n"
         "⇥⇥⇥⇥⇥Seats = playlist.MaxPlayers,\n"
         "⇥⇥⇥⇥⇥ReservedServerId = previous.ReservedServerId, -- " + TAG + " the server's GUID stays\n"
         "⇥⇥⇥⇥}\n"),
        ("⇥function receiver.Run(_self: MatchPlaceReceiver): (boolean, string?)\n",
         "⇥--[[\n"
         "⇥⇥" + TAG + " The \"ReservedServerId\" flow, the record not under this server's\n"
         "⇥⇥PrivateServerId (a ReservedServerId server's may not be the GUID the lobby keyed it by): the arrivals' TeleportData keys\n"
         "⇥⇥(ReservedKeyOf). TeleportData passes through the client, so a key counts only for a record written under that very key\n"
         "⇥⇥(ReservedServerId) that names that player, and only once claimed for this server (UpdateAsync: ClaimedBy = JobId; a\n"
         "⇥⇥record another server claimed first is refused): a spoofed key cannot pull another match's record here. Each player's\n"
         "⇥⇥key is tried until refused (a MemoryStore error: up to RECORD_READ_TRIES times), for up to RosterWait s; the key found\n"
         "⇥⇥is this server's from then on. A key that is this server's own PrivateServerId (never sent to clients) shows the GUID\n"
         "⇥⇥is it: the record is not here, nil at once (as in the AccessCode flow). nil = none.\n"
         "⇥]]\n"
         "⇥local function findByTeleportKey(): MatchRecord?\n"
         "⇥⇥local jobId = options.JobId or Deployment.GetJobId()\n"
         "⇥⇥local ttl: number = (QueueConfig :: any).Matchmaking.MatchRecordTtl or 300\n"
         "⇥⇥local tries: { [string]: number } = {} -- \"<UserId>:<key>\" -> claims tried\n"
         "⇥⇥local deadline = options.Now() + options.RosterWait\n"
         "⇥⇥repeat\n"
         "⇥⇥⇥for _, player in options.GetPlayers() do\n"
         "⇥⇥⇥⇥local okKey, key = pcall(reservedKeyOf, player)\n"
         "⇥⇥⇥⇥if okKey and type(key) == \"string\" then\n"
         "⇥⇥⇥⇥⇥if key == options.PrivateServerId then\n"
         "⇥⇥⇥⇥⇥⇥return nil -- the GUID is this server's PrivateServerId, already read: no record here\n"
         "⇥⇥⇥⇥⇥end\n"
         "⇥⇥⇥⇥⇥local reservedKey: string = key\n"
         "⇥⇥⇥⇥⇥local userId = player.UserId\n"
         "⇥⇥⇥⇥⇥local mark = tostring(userId) .. \":\" .. reservedKey\n"
         "⇥⇥⇥⇥⇥local tried = tries[mark] or 0\n"
         "⇥⇥⇥⇥⇥if tried < RECORD_READ_TRIES then\n"
         "⇥⇥⇥⇥⇥⇥tries[mark] = tried + 1\n"
         "⇥⇥⇥⇥⇥⇥local okClaim, claimed = pcall(function(): any\n"
         "⇥⇥⇥⇥⇥⇥⇥return options.Store:GetSortedMap(mapName):UpdateAsync(reservedKey, function(stored: any): any\n"
         "⇥⇥⇥⇥⇥⇥⇥⇥if\n"
         "⇥⇥⇥⇥⇥⇥⇥⇥⇥type(stored) ~= \"table\"\n"
         "⇥⇥⇥⇥⇥⇥⇥⇥⇥or stored.ReservedServerId ~= reservedKey\n"
         "⇥⇥⇥⇥⇥⇥⇥⇥⇥or type(stored.UserIds) ~= \"table\"\n"
         "⇥⇥⇥⇥⇥⇥⇥⇥⇥or table.find(stored.UserIds, userId) == nil\n"
         "⇥⇥⇥⇥⇥⇥⇥⇥then\n"
         "⇥⇥⇥⇥⇥⇥⇥⇥⇥return nil -- gone, not that flow's record of this key, or not this player's match: refused\n"
         "⇥⇥⇥⇥⇥⇥⇥⇥end\n"
         "⇥⇥⇥⇥⇥⇥⇥⇥if stored.ClaimedBy ~= nil and stored.ClaimedBy ~= jobId then\n"
         "⇥⇥⇥⇥⇥⇥⇥⇥⇥return nil -- another server claimed it first\n"
         "⇥⇥⇥⇥⇥⇥⇥⇥end\n"
         "⇥⇥⇥⇥⇥⇥⇥⇥stored.ClaimedBy = jobId\n"
         "⇥⇥⇥⇥⇥⇥⇥⇥return stored\n"
         "⇥⇥⇥⇥⇥⇥⇥end, ttl)\n"
         "⇥⇥⇥⇥⇥⇥end)\n"
         "⇥⇥⇥⇥⇥⇥local found = if okClaim and type(claimed) == \"table\" and claimed.ClaimedBy == jobId\n"
         "⇥⇥⇥⇥⇥⇥⇥then MatchPlaceReceiver.parseRecord(claimed)\n"
         "⇥⇥⇥⇥⇥⇥⇥else nil\n"
         "⇥⇥⇥⇥⇥⇥if found ~= nil then\n"
         "⇥⇥⇥⇥⇥⇥⇥serverKey = reservedKey\n"
         "⇥⇥⇥⇥⇥⇥⇥log:Info(\"match record %s found under user %d's TeleportData key (ReservedServerId flow)\", found.MatchId, userId)\n"
         "⇥⇥⇥⇥⇥⇥⇥return found\n"
         "⇥⇥⇥⇥⇥⇥elseif okClaim then\n"
         "⇥⇥⇥⇥⇥⇥⇥tries[mark] = RECORD_READ_TRIES -- refused: not again\n"
         "⇥⇥⇥⇥⇥⇥else\n"
         "⇥⇥⇥⇥⇥⇥⇥log:Warn(\"match record claim %d/%d under user %d's key failed: %s\", tried + 1, RECORD_READ_TRIES, userId, tostring(claimed))\n"
         "⇥⇥⇥⇥⇥⇥end\n"
         "⇥⇥⇥⇥⇥end\n"
         "⇥⇥⇥⇥end\n"
         "⇥⇥⇥end\n"
         "⇥⇥⇥local waiting = options.Now() < deadline\n"
         "⇥⇥⇥if waiting then\n"
         "⇥⇥⇥⇥wait(POLL_INTERVAL)\n"
         "⇥⇥⇥end\n"
         "⇥⇥until not waiting\n"
         "⇥⇥return nil\n"
         "⇥end\n"
         "\n"
         "⇥function receiver.Run(_self: MatchPlaceReceiver): (boolean, string?)\n"),
        ("⇥⇥local parsed = MatchPlaceReceiver.parseRecord(value)\n⇥⇥if parsed == nil then\n⇥⇥⇥return fail(\"NoMatchRecord\")\n⇥⇥end\n",
         "⇥⇥local parsed = MatchPlaceReceiver.parseRecord(value)\n"
         "⇥⇥-- " + TAG + " the \"ReservedServerId\" flow only: not under this server's\n"
         "⇥⇥-- PrivateServerId (it may not be the GUID): an arrival's TeleportData key, guarded and claimed (findByTeleportKey)\n"
         "⇥⇥if parsed == nil and reserveFlow == \"ReservedServerId\" then\n"
         "⇥⇥⇥parsed = findByTeleportKey()\n"
         "⇥⇥end\n"
         "⇥⇥if parsed == nil then\n"
         "⇥⇥⇥return fail(\"NoMatchRecord\")\n"
         "⇥⇥end\n"),
        ("⇥⇥⇥options.Store:GetSortedMap(mapName):RemoveAsync(options.PrivateServerId)\n",
         "⇥⇥⇥options.Store:GetSortedMap(mapName):RemoveAsync(serverKey) -- " + TAG + " where it was found\n"),
    ]),
]

RESERVE_FLOW_SPEC = """--!strict
-- Audit/Server (audit 2026-11-13, round 4, draft R4B) server_match#7: the two reserved-server flows behind
-- QueueConfig.Matchmaking.ReserveFlow.
--   "AccessCode" (the default, today's): TeleportAdapter reserves with ReserveServerAsync (the deprecated ReserveServer
--   only as its fallback) and teleports with TeleportOptions.ReservedServerAccessCode and the TeleportData as given; the
--   match record is keyed by the PrivateServerId and the match server never reads TeleportData for it.
--   "ReservedServerId": no reservation call; one GUID is the handle (where the access code stood), the record's key and
--   its ReservedServerId; every teleport there sets TeleportOptions.ReservedServerId to it and carries it in a copy of the
--   TeleportData. The match server finds its record under its PrivateServerId, else under an arrival's TeleportData key,
--   only for a record of that key naming that player and claimed once for its JobId; its arcade entry and its next match
--   follow that key. Late joiners (a reconnect record; an open-match seat sent through TeleportWatch) go with each flow's
--   field, and the Studio trip still starts its receiver on the record's key.
-- Edit mode: a fake TeleportService behind TeleportAdapter.real, the mock adapter, MockMemoryStore.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Services = ServerScriptService.Server.Services
local MockMemoryStore = require(Services.PartyService.SocialKit.MockMemoryStore)
local Launcher = require(Services.MatchmakingService.Launcher)
local MatchPlaceReceiver = require(Services.MatchmakingService.MatchPlaceReceiver)
local MatchPort = require(Services.MatchmakingService.MatchPort)
local MatchReconnect = require(Services.MatchmakingService.MatchReconnect)
local MatchVote = require(Services.MatchmakingService.MatchVote)
local OpenMatches = require(Services.MatchmakingService.OpenMatches)
local StudioTrip = require(Services.MatchmakingService.StudioTrip)
local TeleportAdapter = require(Services.MatchmakingService.TeleportAdapter)
local TeleportWatch = require(Services.MatchmakingService.TeleportWatch)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Parent.Parent.Social.Fakes.SocialFakes)

local MATCH_PLACE = 777
local LOBBY_PLACE = 555
local CTF = "QuickCaptureTheFlag"
local TDM = "QuickTeamDeathmatch"
local MODES = { "CaptureTheFlag", "TeamDeathmatch", "FreeForAll" }
local TIDEWATER: MatchVote.Candidate = { MapId = "TidewaterPlaza", DisplayName = "Tidewater Plaza", Modes = table.clone(MODES) }

-- A TeleportService stand-in for TeleportAdapter.real: every call recorded, a TeleportAsync with what its TeleportOptions
-- held at the call (the access code, the ReservedServerId, the TeleportData). FailAsync / FailLegacy: that reservation
-- call throws this.
local function fakeService(): any
⇥local service: any = { Calls = {}, FailAsync = nil, FailLegacy = nil }
⇥function service.ReserveServerAsync(self: any, placeId: number): (string, string)
⇥⇥table.insert(self.Calls, { Method = "ReserveServerAsync", PlaceId = placeId })
⇥⇥if self.FailAsync ~= nil then
⇥⇥⇥error(self.FailAsync, 0)
⇥⇥end
⇥⇥return "code-async", "psid-async"
⇥end
⇥function service.ReserveServer(self: any, placeId: number): (string, string)
⇥⇥table.insert(self.Calls, { Method = "ReserveServer", PlaceId = placeId })
⇥⇥if self.FailLegacy ~= nil then
⇥⇥⇥error(self.FailLegacy, 0)
⇥⇥end
⇥⇥return "code-legacy", "psid-legacy"
⇥end
⇥function service.TeleportAsync(self: any, placeId: number, players: { any }, options: any)
⇥⇥local function read(get: () -> any): any
⇥⇥⇥local ok, value = pcall(get)
⇥⇥⇥return if ok then value else "<unreadable>"
⇥⇥end
⇥⇥local userIds: { number } = {}
⇥⇥for _, player in players do
⇥⇥⇥table.insert(userIds, player.UserId)
⇥⇥end
⇥⇥table.insert(self.Calls, {
⇥⇥⇥Method = "TeleportAsync",
⇥⇥⇥PlaceId = placeId,
⇥⇥⇥UserIds = userIds,
⇥⇥⇥AccessCode = read(function(): any
⇥⇥⇥⇥return options.ReservedServerAccessCode
⇥⇥⇥end),
⇥⇥⇥ReservedServerId = read(function(): any
⇥⇥⇥⇥return options.ReservedServerId
⇥⇥⇥end),
⇥⇥⇥Data = read(function(): any
⇥⇥⇥⇥return options:GetTeleportData()
⇥⇥⇥end),
⇥⇥})
⇥end
⇥return service
end

local function methods(service: any): { string }
⇥local list: { string } = {}
⇥for _, call in service.Calls do
⇥⇥table.insert(list, call.Method)
⇥end
⇥return list
end

local function teleports(service: any): { any }
⇥local list: { any } = {}
⇥for _, call in service.Calls do
⇥⇥if call.Method == "TeleportAsync" then
⇥⇥⇥table.insert(list, call)
⇥⇥end
⇥end
⇥return list
end

-- A TeleportOptions string property nobody set.
local function unset(value: any): boolean
⇥return value == nil or value == ""
end

local function realAdapter(service: any, flow: TeleportAdapter.ReserveFlow?, guid: string?): TeleportAdapter.TeleportAdapter
⇥local overrides: TeleportAdapter.RealOptions = { Service = service, Flow = flow }
⇥if guid ~= nil then
⇥⇥local fixed: string = guid
⇥⇥overrides.NewGuid = function(): string
⇥⇥⇥return fixed
⇥⇥end
⇥end
⇥return TeleportAdapter.real(SocialFakes.silentLog(), overrides)
end

local function settings(): any
⇥return { ModeId = "TurfWar", MapId = "SpecArena", BotFill = true, Ranked = false, TeamAssignments = { [1] = 1, [2] = 2 } }
end

local function queueRequest(matchId: string, userIds: { number }): { [string]: any }
⇥return { Kind = "Queue", MatchId = matchId, Settings = settings(), UserIds = userIds, Players = {} }
end

local function launchWith(store: any, adapter: any, clock: SocialFakes.Clock, request: { [string]: any }): Launcher.LaunchResult
⇥local ok, result, reason = Launcher.reservedServer({
⇥⇥Teleport = adapter,
⇥⇥Store = store,
⇥⇥MatchPlaceId = MATCH_PLACE,
⇥⇥RecordTtl = 600,
⇥⇥Now = clock.Now,
⇥⇥RecordRetryDelay = 0,
⇥⇥Log = SocialFakes.silentLog(),
⇥}):Launch(request :: any)
⇥assert(ok and result ~= nil, "launch failed: " .. tostring(reason))
⇥return result :: Launcher.LaunchResult
end

type World = { Clock: SocialFakes.Clock, Store: any, Adapter: any, Players: SocialFakes.PlayerDirectory, Fake: any }

local function world(flow: TeleportAdapter.ReserveFlow): World
⇥local clock = SocialFakes.clock()
⇥return {
⇥⇥Clock = clock,
⇥⇥Store = MockMemoryStore.new(clock.Now),
⇥⇥Adapter = TeleportAdapter.mock(flow),
⇥⇥Players = SocialFakes.players(),
⇥⇥Fake = SocialFakes.matchService(),
⇥}
end

local function launch(w: World, matchId: string, userIds: { number }): Launcher.LaunchResult
⇥return launchWith(w.Store, w.Adapter, w.Clock, queueRequest(matchId, userIds))
end

local function records(w: World): any
⇥return w.Store:GetSortedMap(Launcher.MATCH_RECORDS_MAP)
end

-- A match server's receiver on the world's store (its JobId "job-A"); `extra` names the flow and anything else.
local function receiver(w: World, serverId: string, extra: { [string]: any }?): MatchPlaceReceiver.MatchPlaceReceiver
⇥local base: any = {
⇥⇥Store = w.Store,
⇥⇥PrivateServerId = serverId,
⇥⇥Port = MatchPort.fromService(w.Fake),
⇥⇥Teleport = w.Adapter,
⇥⇥LobbyPlaceId = LOBBY_PLACE,
⇥⇥RosterWait = 5,
⇥⇥Now = w.Clock.Now,
⇥⇥GetPlayers = w.Players.List,
⇥⇥Wait = function(seconds: number)
⇥⇥⇥w.Clock.Advance(seconds)
⇥⇥end,
⇥⇥Delay = function(_seconds: number, fn: () -> ())
⇥⇥⇥fn()
⇥⇥end,
⇥⇥SetAttribute = function(_name: string, _value: any) end,
⇥⇥SetPlayerAttribute = function(_player: Player, _name: string, _value: any) end,
⇥⇥JobId = "job-A",
⇥⇥Log = SocialFakes.silentLog(),
⇥}
⇥for key, value in extra or {} do
⇥⇥base[key] = value
⇥end
⇥return MatchPlaceReceiver.new(base)
end

-- ReservedKeyOf from a table: UserId -> the key in that player's TeleportData.
local function keysOf(keys: { [number]: string }): (player: Player) -> string?
⇥return function(player: Player): string?
⇥⇥return keys[player.UserId]
⇥end
end

-- The late joiners of a match launched on the real adapter (fake service) in `flow`: a reconnect (the lobby's record,
-- looked up on rejoin and sent as MatchmakingService does) and an open-match seat (the lobby's entry under the launch's
-- ids, the lease holder's claim and ticket, the searcher's lobby sending it through TeleportWatch). Returns their two
-- TeleportAsync calls, the launch and the placements.
local function lateJoins(flow: TeleportAdapter.ReserveFlow): ({ any }, Launcher.LaunchResult, { OpenMatches.Placement })
⇥local clock = SocialFakes.clock()
⇥local store = MockMemoryStore.new(clock.Now)
⇥local service = fakeService()
⇥local adapter = realAdapter(service, flow, nil)
⇥local launched = launchWith(store, adapter, clock, queueRequest("M-LATE", { 1 }))
⇥local players = SocialFakes.players()
⇥local reconnect = MatchReconnect.new({ Store = store, Ttl = 900 })
⇥reconnect:RememberAsync({ 7 }, { MatchId = launched.MatchId, PlaceId = launched.PlaceId :: number, AccessCode = launched.AccessCode :: string })
⇥local info = reconnect:LookupAsync(7) :: MatchReconnect.ReconnectInfo
⇥adapter:TeleportToReserved({ players.Add(7) }, info.PlaceId, info.AccessCode, { Kind = "Match", MatchId = info.MatchId, Reconnect = true })
⇥local registry = OpenMatches.new({ Store = store, Now = clock.Now, Ttl = 30, AdmitTtl = 45, Log = SocialFakes.silentLog() })
⇥registry:Publish({
⇥⇥MatchId = launched.MatchId,
⇥⇥QueueId = CTF,
⇥⇥PrivateServerId = launched.PrivateServerId :: string,
⇥⇥PlaceId = MATCH_PLACE,
⇥⇥AccessCode = launched.AccessCode :: string,
⇥⇥ModeId = "CaptureTheFlag",
⇥⇥MapId = "TidewaterPlaza",
⇥⇥TeamSize = 4,
⇥⇥MaxHumans = 4,
⇥⇥Humans = { 1 },
⇥⇥Admitted = {},
⇥⇥Open = true,
⇥⇥UpdatedAt = clock.Now(),
⇥})
⇥local tickets: { [number]: any } = {}
⇥local _, placements = OpenMatches.placeLate({
⇥⇥Registry = registry,
⇥⇥Pool = {
⇥⇥⇥Claim = function(_self: any, _queueId: string, _entryIds: { string }, _token: string): boolean
⇥⇥⇥⇥return true
⇥⇥⇥end,
⇥⇥⇥Release = function(_self: any, _queueId: string, _entryIds: { string }, _token: string) end,
⇥⇥⇥Remove = function(_self: any, _queueId: string, _entryIds: { string }) end,
⇥⇥⇥PostTicket = function(_self: any, userId: number, ticket: any, _jobId: string?)
⇥⇥⇥⇥tickets[userId] = ticket
⇥⇥⇥end,
⇥⇥},
⇥⇥QueueId = CTF,
⇥⇥Entries = { { EntryId = "S:8", QueueId = CTF, LeaderUserId = 8, UserIds = { 8 }, EnqueuedAt = 0, SourceJobId = "lobby-B" } },
⇥⇥Now = clock.Now(),
⇥⇥AdmitTtl = 45,
⇥⇥NewToken = function(): string
⇥⇥⇥return "T-8"
⇥⇥end,
⇥})
⇥local ticket = tickets[8]
⇥assert(ticket ~= nil, "no late ticket")
⇥local watch = TeleportWatch.new({ Teleport = adapter, Now = clock.Now, Log = SocialFakes.silentLog() })
⇥local sent = watch:Send({
⇥⇥Kind = "ToMatch",
⇥⇥Players = { players.Add(8) },
⇥⇥PlaceId = ticket.PlaceId,
⇥⇥AccessCode = ticket.AccessCode,
⇥⇥Data = { Kind = "Match", MatchId = ticket.MatchId, QueueId = CTF, Late = true },
⇥⇥QueueId = CTF,
⇥})
⇥assert(sent, "the late join was not sent")
⇥return teleports(service), launched, placements
end

return function(t: TestKit.Context)
⇥t.describe("TeleportAdapter, the AccessCode flow (the default)", function()
⇥⇥t.it("is the config's default: real() given no flow reserves through ReserveServerAsync", function()
⇥⇥⇥-- flip this pin with the switch, and only after the live two-server test
⇥⇥⇥t.expect((QueueConfig.Matchmaking :: any).ReserveFlow).toBe("AccessCode")
⇥⇥⇥local service = fakeService()
⇥⇥⇥local ok, code = realAdapter(service, nil, nil):ReserveServer(MATCH_PLACE)
⇥⇥⇥t.expect(ok).toBe(true)
⇥⇥⇥t.expect(code).toBe("code-async")
⇥⇥⇥t.expect(methods(service)).toEqual({ "ReserveServerAsync" })
⇥⇥end)

⇥⇥t.it("reserves with ReserveServerAsync and keeps the deprecated ReserveServer as its fallback, as before", function()
⇥⇥⇥local service = fakeService()
⇥⇥⇥local adapter = realAdapter(service, "AccessCode", nil)
⇥⇥⇥local ok, code, serverId, reservedId = adapter:ReserveServer(MATCH_PLACE)
⇥⇥⇥t.expect(ok).toBe(true)
⇥⇥⇥t.expect(code).toBe("code-async")
⇥⇥⇥t.expect(serverId).toBe("psid-async")
⇥⇥⇥t.expect(reservedId).toBeNil() -- no 4th value in this flow
⇥⇥⇥service.FailAsync = "throttled"
⇥⇥⇥local legacyOk, legacyCode, legacyId = adapter:ReserveServer(MATCH_PLACE)
⇥⇥⇥t.expect(legacyOk).toBe(true)
⇥⇥⇥t.expect(legacyCode).toBe("code-legacy")
⇥⇥⇥t.expect(legacyId).toBe("psid-legacy")
⇥⇥⇥service.FailLegacy = "removed"
⇥⇥⇥local failed, why = adapter:ReserveServer(MATCH_PLACE)
⇥⇥⇥t.expect(failed).toBe(false)
⇥⇥⇥t.expect(why).toBe("throttled")
⇥⇥⇥t.expect(methods(service)).toEqual({ "ReserveServerAsync", "ReserveServerAsync", "ReserveServer", "ReserveServerAsync", "ReserveServer" })
⇥⇥end)

⇥⇥t.it("teleports with TeleportOptions.ReservedServerAccessCode and the TeleportData as given", function()
⇥⇥⇥local service = fakeService()
⇥⇥⇥local adapter = realAdapter(service, "AccessCode", nil)
⇥⇥⇥local players = SocialFakes.players()
⇥⇥⇥t.expect((adapter:TeleportToReserved({ players.Add(1), players.Add(2) }, MATCH_PLACE, "code-async", { Kind = "Match", MatchId = "M1" }))).toBe(true)
⇥⇥⇥t.expect((adapter:TeleportToPlace({ players.Add(3) }, LOBBY_PLACE, { Kind = "Return" }))).toBe(true)
⇥⇥⇥local calls = teleports(service)
⇥⇥⇥t.expect(#calls).toBe(2)
⇥⇥⇥t.expect(calls[1].PlaceId).toBe(MATCH_PLACE)
⇥⇥⇥t.expect(calls[1].UserIds).toEqual({ 1, 2 })
⇥⇥⇥t.expect(calls[1].AccessCode).toBe("code-async")
⇥⇥⇥t.expect(unset(calls[1].ReservedServerId)).toBe(true)
⇥⇥⇥t.expect(calls[1].Data).toEqual({ Kind = "Match", MatchId = "M1" }) -- no key added
⇥⇥⇥t.expect(calls[2].PlaceId).toBe(LOBBY_PLACE)
⇥⇥⇥t.expect(calls[2].AccessCode).toBe("")
⇥⇥⇥t.expect(calls[2].Data).toEqual({ Kind = "Return" })
⇥⇥end)
⇥end)

⇥t.describe("TeleportAdapter, the ReservedServerId flow", function()
⇥⇥t.it("reserves nothing: one GUID is the handle, the private server id and the 4th value", function()
⇥⇥⇥local service = fakeService()
⇥⇥⇥local guid = HttpService:GenerateGUID(false)
⇥⇥⇥local ok, handle, serverId, reservedId = realAdapter(service, "ReservedServerId", guid):ReserveServer(MATCH_PLACE)
⇥⇥⇥t.expect(ok).toBe(true)
⇥⇥⇥t.expect(handle).toBe(guid)
⇥⇥⇥t.expect(serverId).toBe(guid)
⇥⇥⇥t.expect(reservedId).toBe(guid)
⇥⇥⇥local _, made = realAdapter(service, "ReservedServerId", nil):ReserveServer(MATCH_PLACE)
⇥⇥⇥t.expect(type(made) == "string" and #(made :: string) == 36 and made ~= guid).toBe(true) -- HttpService:GenerateGUID(false)
⇥⇥⇥t.expect(#service.Calls).toBe(0) -- neither ReserveServerAsync nor the deprecated ReserveServer
⇥⇥end)

⇥⇥t.it("teleports with TeleportOptions.ReservedServerId = the GUID; the TeleportData is a copy with the GUID", function()
⇥⇥⇥local service = fakeService()
⇥⇥⇥local guid = HttpService:GenerateGUID(false)
⇥⇥⇥local adapter = realAdapter(service, "ReservedServerId", guid)
⇥⇥⇥local players = SocialFakes.players()
⇥⇥⇥local data: { [string]: any } = { Kind = "Match", MatchId = "M1" }
⇥⇥⇥t.expect((adapter:TeleportToReserved({ players.Add(1) }, MATCH_PLACE, guid, data))).toBe(true)
⇥⇥⇥t.expect((adapter:TeleportToReserved({ players.Add(2) }, MATCH_PLACE, guid, nil))).toBe(true)
⇥⇥⇥t.expect((adapter:TeleportToPlace({ players.Add(3) }, LOBBY_PLACE, { Kind = "Return" }))).toBe(true)
⇥⇥⇥local calls = teleports(service)
⇥⇥⇥t.expect(#calls).toBe(3)
⇥⇥⇥t.expect(calls[1].ReservedServerId).toBe(guid)
⇥⇥⇥t.expect(calls[1].AccessCode).toBe("") -- no access code
⇥⇥⇥t.expect(calls[1].Data).toEqual({ Kind = "Match", MatchId = "M1", ReservedServerId = guid })
⇥⇥⇥t.expect(data.ReservedServerId).toBeNil() -- the caller's table is untouched (TeleportWatch resends it)
⇥⇥⇥t.expect(calls[2].Data).toEqual({ ReservedServerId = guid })
⇥⇥⇥t.expect(unset(calls[3].ReservedServerId)).toBe(true) -- the trip back carries no key
⇥⇥⇥t.expect(calls[3].Data).toEqual({ Kind = "Return" })
⇥⇥end)

⇥⇥t.it("the mock takes a flow only when told (specs stay put); default() hands it the config's", function()
⇥⇥⇥local players = SocialFakes.players()
⇥⇥⇥local mock = TeleportAdapter.mock("ReservedServerId")
⇥⇥⇥local ok, handle, serverId, reservedId = mock:ReserveServer(MATCH_PLACE)
⇥⇥⇥t.expect(ok).toBe(true)
⇥⇥⇥t.expect(handle).toBe("mock-reserved-1")
⇥⇥⇥t.expect(serverId).toBe(handle)
⇥⇥⇥t.expect(reservedId).toBe(handle)
⇥⇥⇥t.expect(mock.Reservations[1]).toEqual({ PlaceId = MATCH_PLACE, AccessCode = handle, PrivateServerId = handle, ReservedServerId = handle })
⇥⇥⇥local data: { [string]: any } = { Kind = "Match", MatchId = "M" }
⇥⇥⇥t.expect((mock:TeleportToReserved({ players.Add(1) }, MATCH_PLACE, handle :: string, data))).toBe(true)
⇥⇥⇥t.expect(mock.Teleports[1]).toEqual({
⇥⇥⇥⇥Kind = "Reserved",
⇥⇥⇥⇥UserIds = { 1 },
⇥⇥⇥⇥PlaceId = MATCH_PLACE,
⇥⇥⇥⇥ReservedServerId = handle,
⇥⇥⇥⇥Data = { Kind = "Match", MatchId = "M", ReservedServerId = handle },
⇥⇥⇥})
⇥⇥⇥t.expect(data.ReservedServerId).toBeNil()
⇥⇥⇥local today = TeleportAdapter.mock()
⇥⇥⇥local _, code, server, none = today:ReserveServer(MATCH_PLACE)
⇥⇥⇥t.expect(code).toBe("mock-access-1")
⇥⇥⇥t.expect(server).toBe("mock-server-1")
⇥⇥⇥t.expect(none).toBeNil()
⇥⇥⇥today:TeleportToReserved({ players.Find(1) :: Player }, MATCH_PLACE, code :: string, data)
⇥⇥⇥t.expect(today.Teleports[1]).toEqual({ Kind = "Reserved", UserIds = { 1 }, PlaceId = MATCH_PLACE, AccessCode = "mock-access-1", Data = data })
⇥⇥⇥local studio = TeleportAdapter.default()
⇥⇥⇥if studio.IsMock then
⇥⇥⇥⇥local _, studioCode = studio:ReserveServer(MATCH_PLACE)
⇥⇥⇥⇥local flipped = (QueueConfig.Matchmaking :: any).ReserveFlow == "ReservedServerId"
⇥⇥⇥⇥t.expect(studioCode).toBe(if flipped then "mock-reserved-1" else "mock-access-1")
⇥⇥⇥end
⇥⇥end)
⇥end)

⇥t.describe("the match record (Launcher)", function()
⇥⇥t.it("AccessCode: under the reserved server's PrivateServerId, no ReservedServerId anywhere, as today", function()
⇥⇥⇥local clock = SocialFakes.clock()
⇥⇥⇥local store = MockMemoryStore.new(clock.Now)
⇥⇥⇥local launched = launchWith(store, TeleportAdapter.mock(), clock, queueRequest("M1", { 1, 2 }))
⇥⇥⇥t.expect(launched.AccessCode).toBe("mock-access-1")
⇥⇥⇥t.expect(launched.PrivateServerId).toBe("mock-server-1")
⇥⇥⇥t.expect(launched.ReservedServerId).toBeNil()
⇥⇥⇥local raw = store:GetSortedMap(Launcher.MATCH_RECORDS_MAP):GetAsync("mock-server-1")
⇥⇥⇥t.expect(raw).never.toBeNil()
⇥⇥⇥t.expect(raw.ReservedServerId).toBeNil()
⇥⇥⇥t.expect((MatchPlaceReceiver.parseRecord(raw) :: MatchPlaceReceiver.MatchRecord).ReservedServerId).toBeNil()
⇥⇥end)

⇥⇥t.it("ReservedServerId: under the GUID, which the record and the result name; a custom lobby goes there by it", function()
⇥⇥⇥local clock = SocialFakes.clock()
⇥⇥⇥local store = MockMemoryStore.new(clock.Now)
⇥⇥⇥local service = fakeService()
⇥⇥⇥local guid = HttpService:GenerateGUID(false)
⇥⇥⇥local players = SocialFakes.players()
⇥⇥⇥local launched = launchWith(store, realAdapter(service, "ReservedServerId", guid), clock, {
⇥⇥⇥⇥Kind = "Custom",
⇥⇥⇥⇥MatchId = "M2",
⇥⇥⇥⇥Settings = settings(),
⇥⇥⇥⇥UserIds = { 1, 2 },
⇥⇥⇥⇥Players = { players.Add(1), players.Add(2) },
⇥⇥⇥})
⇥⇥⇥t.expect(launched.AccessCode).toBe(guid)
⇥⇥⇥t.expect(launched.PrivateServerId).toBe(guid)
⇥⇥⇥t.expect(launched.ReservedServerId).toBe(guid)
⇥⇥⇥local raw = store:GetSortedMap(Launcher.MATCH_RECORDS_MAP):GetAsync(guid)
⇥⇥⇥t.expect(raw.ReservedServerId).toBe(guid)
⇥⇥⇥t.expect((MatchPlaceReceiver.parseRecord(raw) :: MatchPlaceReceiver.MatchRecord).ReservedServerId).toBe(guid)
⇥⇥⇥t.expect(methods(service)).toEqual({ "TeleportAsync" }) -- no reservation call before the teleport
⇥⇥⇥local call = service.Calls[1]
⇥⇥⇥t.expect(call.UserIds).toEqual({ 1, 2 })
⇥⇥⇥t.expect(call.ReservedServerId).toBe(guid)
⇥⇥⇥t.expect(call.Data).toEqual({ MatchId = "M2", ReservedServerId = guid })
⇥⇥end)
⇥end)

⇥t.describe("the match server's lookup (MatchPlaceReceiver)", function()
⇥⇥t.it("AccessCode: under its PrivateServerId; TeleportData is never read for it (no record = NoMatchRecord at once)", function()
⇥⇥⇥local w = world("AccessCode")
⇥⇥⇥local launched = launch(w, "M1", { 1 })
⇥⇥⇥-- a GUID-keyed record naming the player, and the player's TeleportData naming it
⇥⇥⇥local guid = launchWith(w.Store, TeleportAdapter.mock("ReservedServerId"), w.Clock, queueRequest("M2", { 1 })).ReservedServerId :: string
⇥⇥⇥w.Players.Add(1)
⇥⇥⇥local asked = 0
⇥⇥⇥local function spy(_player: Player): string?
⇥⇥⇥⇥asked += 1
⇥⇥⇥⇥return guid
⇥⇥⇥end
⇥⇥⇥local r = receiver(w, launched.PrivateServerId :: string, { ReserveFlow = "AccessCode", ReservedKeyOf = spy })
⇥⇥⇥t.expect((r:Run())).toBe(true)
⇥⇥⇥t.expect((r:GetRecord() :: MatchPlaceReceiver.MatchRecord).MatchId).toBe("M1")
⇥⇥⇥local before = w.Clock.Now()
⇥⇥⇥local _, reason = receiver(w, "ps-empty", { ReserveFlow = "AccessCode", ReservedKeyOf = spy }):Run()
⇥⇥⇥t.expect(reason).toBe("NoMatchRecord")
⇥⇥⇥t.expect(w.Clock.Now() - before).toBe(1) -- the two reads and their 1 s backoff, as today: no wait for a key
⇥⇥⇥t.expect(asked).toBe(0)
⇥⇥⇥t.expect(records(w):GetAsync(guid)).never.toBeNil() -- untouched
⇥⇥end)

⇥⇥t.it("ReservedServerId, its PrivateServerId is the GUID: found under it, no TeleportData needed", function()
⇥⇥⇥local w = world("ReservedServerId")
⇥⇥⇥local launched = launch(w, "M3", { 1 })
⇥⇥⇥local guid = launched.ReservedServerId :: string
⇥⇥⇥t.expect(launched.PrivateServerId).toBe(guid)
⇥⇥⇥w.Players.Add(1)
⇥⇥⇥local asked = 0
⇥⇥⇥local r = receiver(w, guid, {
⇥⇥⇥⇥ReserveFlow = "ReservedServerId",
⇥⇥⇥⇥ReservedKeyOf = function(_player: Player): string?
⇥⇥⇥⇥⇥asked += 1
⇥⇥⇥⇥⇥return guid
⇥⇥⇥⇥end,
⇥⇥⇥})
⇥⇥⇥t.expect((r:Run())).toBe(true)
⇥⇥⇥t.expect(asked).toBe(0)
⇥⇥⇥t.expect((r:GetRecord() :: MatchPlaceReceiver.MatchRecord).ReservedServerId).toBe(guid)
⇥⇥⇥t.expect(records(w):GetAsync(guid)).toBeNil() -- read once (F3)
⇥⇥⇥-- a later instance of it: an arrival's key is its own PrivateServerId, so NoMatchRecord at once, as today
⇥⇥⇥local before = w.Clock.Now()
⇥⇥⇥local _, reason = receiver(w, guid, { ReserveFlow = "ReservedServerId", ReservedKeyOf = keysOf({ [1] = guid }) }):Run()
⇥⇥⇥t.expect(reason).toBe("NoMatchRecord")
⇥⇥⇥t.expect(w.Clock.Now() - before).toBe(1) -- the two reads and their 1 s backoff, no RosterWait
⇥⇥end)

⇥⇥t.it("ReservedServerId, its PrivateServerId is not the GUID: found under the first arrival's key, claimed, read once", function()
⇥⇥⇥local w = world("ReservedServerId")
⇥⇥⇥local launched = launch(w, "M4", { 1, 2 })
⇥⇥⇥local guid = launched.ReservedServerId :: string
⇥⇥⇥local keys: { [number]: string } = {}
⇥⇥⇥local arrivals = 0
⇥⇥⇥local r = receiver(w, "ps-not-the-guid", {
⇥⇥⇥⇥ReserveFlow = "ReservedServerId",
⇥⇥⇥⇥ReservedKeyOf = keysOf(keys),
⇥⇥⇥⇥Wait = function(seconds: number)
⇥⇥⇥⇥⇥w.Clock.Advance(seconds)
⇥⇥⇥⇥⇥if arrivals < 2 then
⇥⇥⇥⇥⇥⇥arrivals += 1
⇥⇥⇥⇥⇥⇥keys[arrivals] = guid
⇥⇥⇥⇥⇥⇥w.Players.Add(arrivals) -- one arrival per poll, the GUID in their TeleportData
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥end,
⇥⇥⇥})
⇥⇥⇥t.expect((r:Run())).toBe(true)
⇥⇥⇥local record = r:GetRecord() :: MatchPlaceReceiver.MatchRecord
⇥⇥⇥t.expect(record.MatchId).toBe("M4")
⇥⇥⇥t.expect(record.ReservedServerId).toBe(guid)
⇥⇥⇥t.expect(#w.Fake.Started).toBe(1)
⇥⇥⇥t.expect(r:GetState().Ready).toBe(2)
⇥⇥⇥t.expect(records(w):GetAsync(guid)).toBeNil() -- read once (F3): a later instance cannot replay it
⇥⇥⇥local again = receiver(w, "ps-later", { ReserveFlow = "ReservedServerId", ReservedKeyOf = keysOf(keys) })
⇥⇥⇥local ok, reason = again:Run()
⇥⇥⇥t.expect(ok).toBe(false)
⇥⇥⇥t.expect(reason).toBe("NoMatchRecord")
⇥⇥⇥t.expect(#w.Fake.Started).toBe(1)
⇥⇥end)

⇥⇥t.it("a TeleportData key naming another player's match is refused (left unclaimed for its own server)", function()
⇥⇥⇥local w = world("ReservedServerId")
⇥⇥⇥local mine = launch(w, "MINE", { 1, 2 })
⇥⇥⇥local theirs = launch(w, "THEIRS", { 3 })
⇥⇥⇥local mineKey, theirKey = mine.ReservedServerId :: string, theirs.ReservedServerId :: string
⇥⇥⇥local keys: { [number]: string } = { [1] = theirKey } -- player 1's TeleportData names a match without them
⇥⇥⇥w.Players.Add(1)
⇥⇥⇥local polls = 0
⇥⇥⇥local r = receiver(w, "ps-mine", {
⇥⇥⇥⇥ReserveFlow = "ReservedServerId",
⇥⇥⇥⇥ReservedKeyOf = keysOf(keys),
⇥⇥⇥⇥Wait = function(seconds: number)
⇥⇥⇥⇥⇥w.Clock.Advance(seconds)
⇥⇥⇥⇥⇥polls += 1
⇥⇥⇥⇥⇥if polls == 3 then
⇥⇥⇥⇥⇥⇥keys[2] = mineKey
⇥⇥⇥⇥⇥⇥w.Players.Add(2) -- the right key arrives with player 2
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥end,
⇥⇥⇥})
⇥⇥⇥t.expect((r:Run())).toBe(true)
⇥⇥⇥t.expect((r:GetRecord() :: MatchPlaceReceiver.MatchRecord).MatchId).toBe("MINE")
⇥⇥⇥local raw = records(w):GetAsync(theirKey)
⇥⇥⇥t.expect(raw).never.toBeNil() -- neither taken
⇥⇥⇥t.expect(raw.ClaimedBy).toBeNil() -- nor claimed
⇥⇥⇥w.Players.Add(3)
⇥⇥⇥local own = receiver(w, theirKey, { ReserveFlow = "ReservedServerId", JobId = "job-B" })
⇥⇥⇥t.expect((own:Run())).toBe(true) -- its own server still starts it
⇥⇥⇥t.expect((own:GetRecord() :: MatchPlaceReceiver.MatchRecord).MatchId).toBe("THEIRS")
⇥⇥end)

⇥⇥t.it("a record another server claimed first is refused; that server's own claim is honoured", function()
⇥⇥⇥local w = world("ReservedServerId")
⇥⇥⇥local guid = launch(w, "M5", { 1 }).ReservedServerId :: string
⇥⇥⇥local raw = records(w):GetAsync(guid)
⇥⇥⇥raw.ClaimedBy = "job-B" -- server B claimed it (and its removal failed)
⇥⇥⇥records(w):SetAsync(guid, raw, 300)
⇥⇥⇥w.Players.Add(1)
⇥⇥⇥local keys = keysOf({ [1] = guid })
⇥⇥⇥local _, reason = receiver(w, "ps-A", { ReserveFlow = "ReservedServerId", ReservedKeyOf = keys, JobId = "job-A" }):Run()
⇥⇥⇥t.expect(reason).toBe("NoMatchRecord")
⇥⇥⇥t.expect(records(w):GetAsync(guid).ClaimedBy).toBe("job-B") -- untouched
⇥⇥⇥local b = receiver(w, "ps-B", { ReserveFlow = "ReservedServerId", ReservedKeyOf = keys, JobId = "job-B" })
⇥⇥⇥t.expect((b:Run())).toBe(true)
⇥⇥⇥t.expect((b:GetRecord() :: MatchPlaceReceiver.MatchRecord).MatchId).toBe("M5")
⇥⇥end)

⇥⇥t.it("an arcade vote server reads and moves its open-match entry under the GUID; the next match keeps the GUID", function()
⇥⇥⇥local clock = SocialFakes.clock(1000)
⇥⇥⇥local store = MockMemoryStore.new(clock.Now)
⇥⇥⇥local adapter = TeleportAdapter.mock("ReservedServerId")
⇥⇥⇥local fake: any = SocialFakes.matchService()
⇥⇥⇥fake.SetPhaseDurations = function(_self: any, _overrides: any) end
⇥⇥⇥local launched = launchWith(store, adapter, clock, {
⇥⇥⇥⇥Kind = "Queue",
⇥⇥⇥⇥MatchId = "M-CTF",
⇥⇥⇥⇥Settings = {
⇥⇥⇥⇥⇥ModeId = "CaptureTheFlag",
⇥⇥⇥⇥⇥MapId = "TidewaterPlaza",
⇥⇥⇥⇥⇥BotFill = true,
⇥⇥⇥⇥⇥BotDifficulty = "Fresh",
⇥⇥⇥⇥⇥TimeOfDay = "Day",
⇥⇥⇥⇥⇥Ranked = false,
⇥⇥⇥⇥⇥TeamAssignments = { [1] = 1, [2] = 2 },
⇥⇥⇥⇥⇥TeamSize = 4,
⇥⇥⇥⇥},
⇥⇥⇥⇥UserIds = { 1, 2 },
⇥⇥⇥⇥Players = {},
⇥⇥⇥⇥QueueId = CTF,
⇥⇥⇥⇥Seats = 8,
⇥⇥⇥})
⇥⇥⇥local guid = launched.ReservedServerId :: string
⇥⇥⇥local registry = OpenMatches.new({ Store = store, Now = clock.Now, Ttl = 30, AdmitTtl = 45, Log = SocialFakes.silentLog() })
⇥⇥⇥-- the lobby lists it under the launch's PrivateServerId: the GUID in this flow (MatchmakingService.launchPlan)
⇥⇥⇥t.expect(registry:Publish({
⇥⇥⇥⇥MatchId = "M-CTF",
⇥⇥⇥⇥QueueId = CTF,
⇥⇥⇥⇥PrivateServerId = launched.PrivateServerId :: string,
⇥⇥⇥⇥PlaceId = MATCH_PLACE,
⇥⇥⇥⇥AccessCode = launched.AccessCode :: string,
⇥⇥⇥⇥ModeId = "CaptureTheFlag",
⇥⇥⇥⇥MapId = "TidewaterPlaza",
⇥⇥⇥⇥TeamSize = 4,
⇥⇥⇥⇥MaxHumans = 4,
⇥⇥⇥⇥Humans = { 1, 2 },
⇥⇥⇥⇥Admitted = {},
⇥⇥⇥⇥Open = true,
⇥⇥⇥⇥UpdatedAt = clock.Now(),
⇥⇥⇥})).toBe(true)
⇥⇥⇥local players = SocialFakes.players()
⇥⇥⇥players.Add(1)
⇥⇥⇥players.Add(2)
⇥⇥⇥local vote: any = nil
⇥⇥⇥local r = MatchPlaceReceiver.new({
⇥⇥⇥⇥Store = store,
⇥⇥⇥⇥PrivateServerId = "ps-not-the-guid",
⇥⇥⇥⇥Port = MatchPort.fromService(fake),
⇥⇥⇥⇥Teleport = adapter :: any,
⇥⇥⇥⇥LobbyPlaceId = LOBBY_PLACE,
⇥⇥⇥⇥RosterWait = 5,
⇥⇥⇥⇥Now = clock.Now,
⇥⇥⇥⇥GetPlayers = players.List,
⇥⇥⇥⇥Wait = function(seconds: number)
⇥⇥⇥⇥⇥clock.Advance(seconds)
⇥⇥⇥⇥end,
⇥⇥⇥⇥Delay = function(_seconds: number, fn: () -> ())
⇥⇥⇥⇥⇥fn()
⇥⇥⇥⇥end,
⇥⇥⇥⇥SetAttribute = function(_name: string, _value: any) end,
⇥⇥⇥⇥SetPlayerAttribute = function(_player: Player, _name: string, _value: any) end,
⇥⇥⇥⇥Notify = function(_player: Player, _payload: any) end,
⇥⇥⇥⇥IsActive = function(): boolean
⇥⇥⇥⇥⇥return true
⇥⇥⇥⇥end,
⇥⇥⇥⇥Registry = registry,
⇥⇥⇥⇥NewVote = function(live: MatchVote.LiveHooks): MatchVote.MatchVote?
⇥⇥⇥⇥⇥vote = MatchVote.new({
⇥⇥⇥⇥⇥⇥Now = clock.Now,
⇥⇥⇥⇥⇥⇥GetPlayers = live.GetPlayers,
⇥⇥⇥⇥⇥⇥Send = function(_player: any, _state: any) end,
⇥⇥⇥⇥⇥⇥Notify = function(_player: any, _payload: any) end,
⇥⇥⇥⇥⇥⇥GetCandidates = function(_modes: { string }): { MatchVote.Candidate }
⇥⇥⇥⇥⇥⇥⇥return { TIDEWATER }
⇥⇥⇥⇥⇥⇥end,
⇥⇥⇥⇥⇥⇥Leave = live.Leave,
⇥⇥⇥⇥⇥⇥OnStop = live.OnStop,
⇥⇥⇥⇥⇥⇥Random = Random.new(3),
⇥⇥⇥⇥⇥⇥Log = SocialFakes.silentLog(),
⇥⇥⇥⇥⇥⇥Rules = {},
⇥⇥⇥⇥⇥⇥ShowLength = 20.35,
⇥⇥⇥⇥⇥⇥VoteDuration = 10,
⇥⇥⇥⇥⇥⇥VoteModes = table.clone(MODES),
⇥⇥⇥⇥⇥⇥Replay = true,
⇥⇥⇥⇥⇥})
⇥⇥⇥⇥⇥return vote
⇥⇥⇥⇥end,
⇥⇥⇥⇥ReserveFlow = "ReservedServerId",
⇥⇥⇥⇥ReservedKeyOf = function(_player: Player): string?
⇥⇥⇥⇥⇥return guid
⇥⇥⇥⇥end,
⇥⇥⇥⇥JobId = "job-A",
⇥⇥⇥⇥Log = SocialFakes.silentLog(),
⇥⇥⇥})
⇥⇥⇥t.expect((r:Run())).toBe(true)
⇥⇥⇥t.expect(r:GetState().ListedAs).toBe(CTF) -- its entry, read under the GUID (nothing under ps-not-the-guid)
⇥⇥⇥-- the show, the vote (TDM), then the next match here
⇥⇥⇥fake.Phase = "Results"
⇥⇥⇥r:HandlePhaseChanged("Results", "Ended")
⇥⇥⇥clock.Advance(20.35)
⇥⇥⇥vote:Step()
⇥⇥⇥t.expect((vote:Request(players.Find(1), { OptionId = "TidewaterPlaza:TeamDeathmatch" }))).toBe(true)
⇥⇥⇥fake.Phase = "Resetting"
⇥⇥⇥r:HandlePhaseChanged("Resetting", "Results")
⇥⇥⇥fake.Phase = "Lobby"
⇥⇥⇥r:HandlePhaseChanged("Lobby", "Resetting")
⇥⇥⇥local nextRecord = r:GetRecord() :: MatchPlaceReceiver.MatchRecord
⇥⇥⇥t.expect(nextRecord.QueueId).toBe(TDM)
⇥⇥⇥t.expect(nextRecord.ReservedServerId).toBe(guid) -- MatchmakingService keys its registry calls by it
⇥⇥⇥t.expect(r:GetState().ListedAs).toBe(TDM)
⇥⇥⇥t.expect(registry:Get(TDM, guid)).never.toBeNil() -- moved, still under the GUID
⇥⇥⇥t.expect(registry:Get(CTF, guid)).toBeNil() -- closed under the GUID
⇥⇥end)
⇥end)

⇥t.describe("late joiners go with each flow's field", function()
⇥⇥t.it("AccessCode: a reconnect and an open-match seat (through TeleportWatch) go with the access code", function()
⇥⇥⇥local calls, launched, placements = lateJoins("AccessCode")
⇥⇥⇥t.expect(launched.AccessCode).toBe("code-async")
⇥⇥⇥t.expect(placements[1].PrivateServerId).toBe("psid-async") -- the seat claimed under the PrivateServerId
⇥⇥⇥t.expect(#calls).toBe(2)
⇥⇥⇥for _, call in calls do
⇥⇥⇥⇥t.expect(call.AccessCode).toBe("code-async")
⇥⇥⇥⇥t.expect(unset(call.ReservedServerId)).toBe(true)
⇥⇥⇥⇥t.expect(call.Data.ReservedServerId).toBeNil()
⇥⇥⇥end
⇥⇥⇥t.expect(calls[1].Data).toEqual({ Kind = "Match", MatchId = "M-LATE", Reconnect = true })
⇥⇥⇥t.expect(calls[2].UserIds).toEqual({ 8 })
⇥⇥end)

⇥⇥t.it("ReservedServerId: both go with TeleportOptions.ReservedServerId = the GUID, in their TeleportData too", function()
⇥⇥⇥local calls, launched, placements = lateJoins("ReservedServerId")
⇥⇥⇥local guid = launched.ReservedServerId :: string
⇥⇥⇥t.expect(launched.AccessCode).toBe(guid) -- the handle tickets, reconnect records and entries carry
⇥⇥⇥t.expect(placements[1].PrivateServerId).toBe(guid) -- the seat claimed under the GUID
⇥⇥⇥t.expect(#calls).toBe(2)
⇥⇥⇥for _, call in calls do
⇥⇥⇥⇥t.expect(call.ReservedServerId).toBe(guid)
⇥⇥⇥⇥t.expect(call.AccessCode).toBe("")
⇥⇥⇥⇥t.expect(call.Data.ReservedServerId).toBe(guid)
⇥⇥⇥end
⇥⇥⇥t.expect(calls[1].Data).toEqual({ Kind = "Match", MatchId = "M-LATE", Reconnect = true, ReservedServerId = guid })
⇥⇥⇥t.expect(calls[2].UserIds).toEqual({ 8 })
⇥⇥end)

⇥⇥t.it("the Studio trip starts its receiver on the GUID the record is keyed by", function()
⇥⇥⇥local clock = SocialFakes.clock()
⇥⇥⇥local store = MockMemoryStore.new(clock.Now)
⇥⇥⇥local adapter: any = TeleportAdapter.mock("ReservedServerId")
⇥⇥⇥local started: { string } = {}
⇥⇥⇥StudioTrip.wrap(adapter, {
⇥⇥⇥⇥Suspend = function(): () -> ()
⇥⇥⇥⇥⇥return function() end
⇥⇥⇥⇥end,
⇥⇥⇥⇥SetRole = function(_role: string) end,
⇥⇥⇥⇥Notify = function(_players: { Player }, _data: { [string]: any }) end,
⇥⇥⇥⇥StartReceiver = function(privateServerId: string): any
⇥⇥⇥⇥⇥table.insert(started, privateServerId)
⇥⇥⇥⇥⇥return nil
⇥⇥⇥⇥end,
⇥⇥⇥⇥StopReceiver = function() end,
⇥⇥⇥⇥Spawn = function(fn: () -> ())
⇥⇥⇥⇥⇥fn()
⇥⇥⇥⇥end,
⇥⇥⇥⇥Defer = function(fn: () -> ())
⇥⇥⇥⇥⇥fn()
⇥⇥⇥⇥end,
⇥⇥⇥⇥Log = SocialFakes.silentLog(),
⇥⇥⇥})
⇥⇥⇥local launched = launchWith(store, adapter, clock, queueRequest("M-TRIP", { 1 }))
⇥⇥⇥local guid = launched.ReservedServerId :: string
⇥⇥⇥local players = SocialFakes.players()
⇥⇥⇥t.expect((adapter:TeleportToReserved({ players.Add(1) }, MATCH_PLACE, launched.AccessCode :: string, { Kind = "Match", MatchId = "M-TRIP" }))).toBe(true)
⇥⇥⇥t.expect(started).toEqual({ guid })
⇥⇥⇥t.expect(store:GetSortedMap(Launcher.MATCH_RECORDS_MAP):GetAsync(guid)).never.toBeNil() -- what that receiver reads
⇥⇥end)
⇥end)
end
"""

NEW_MODULES = [
    ("ServerStorage.Tests.Audit.Server", "ReserveFlow.spec", RESERVE_FLOW_SPEC),
]
