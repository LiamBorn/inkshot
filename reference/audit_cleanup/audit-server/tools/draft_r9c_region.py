#!/usr/bin/env python3
"""Draft R9C (round 8, ROUND8.md "audit-server" A3; the plan's "Regions" row): region-first matching behind
QueueConfig.Matchmaking.RegionFirst (default false = today's matching exactly).

On: QueueService looks each player's country up once in the background (LocalizationService:
GetCountryRegionForPlayerAsync, pcall) and keeps its region bucket (QueueConfig.Matchmaking.RegionCountries: NA / SA /
EU / AS / OC; EU also holds the Middle East and Africa); QueueCore.Join puts the leader's bucket on the search
(QueueEntry.Region; RegionOf never yields); both pools carry it (the MemoryStore pool drops a malformed one);
MatchFormer.Form, given RegionRules by MatchmakingService's formation pass, forms one region at a time (an unknown region
fits any group; a group without a region takes the first one it selects), in the order the regions' oldest searches
queued, until the oldest search has waited RegionWidenAfter (6 s): then any region, as today.
Off: QueueService never looks a country up, entries carry no Region, Form gets nil rules = today's code path.
Arcade drop-ins into running matches (OpenMatches.placeLate) and the solo pass ignore regions.
Bases: r8/pull (live 02:27Z): QueueConfig 721448806, QueueTypes 159992462, QueueCore 774010967, LocalQueuePool 322243326,
MemoryStoreQueuePool 1265989616, QueueService 3091900543, MatchFormer 2768900372, MatchmakingService 674761718.
Spec Audit/Server/RegionFirst (new). The live two-region test is the user's.

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r9c_region.py
"""

NAME = "R9C"
NOTE = "(audit 2026-11-14, round 8: Regions)"
S = "ServerScriptService.Server.Services."
B = "r8/pull"

JOBS = [
    ("ReplicatedStorage.Shared.Config.QueueConfig", B, [
        ("⇥⇥WatchAllTeleports = false,\n",
         "⇥⇥WatchAllTeleports = false,\n"
         f"⇥⇥-- {NOTE} true: a search meets searches of its own region first, and any region\n"
         "⇥⇥-- once the oldest search of its playlist has waited RegionWidenAfter s (MatchFormer.Form; the plan's \"Regions\"\n"
         "⇥⇥-- row: far-apart players get high ping in a shooter). A search's region is its leader's country (LocalizationService,\n"
         "⇥⇥-- looked up once per player in the background by QueueService) in RegionCountries; an unknown country matches any\n"
         "⇥⇥-- region. Arcade drop-ins into running matches ignore regions. false = today: no country is looked up and every\n"
         "⇥⇥-- search matches any other. Switch on only after the live two-region test.\n"
         "⇥⇥RegionFirst = false,\n"
         "⇥⇥RegionWidenAfter = 6, -- below RealPlayerWait (12 s): a real opponent from another region still comes before bots\n"
         f"⇥⇥-- {NOTE} region buckets by ISO 3166 country code (GetCountryRegionForPlayerAsync;\n"
         "⇥⇥-- not listed = unknown). The Middle East and Africa share EU: few players, usually closest to European servers.\n"
         "⇥⇥RegionCountries = {\n"
         "⇥⇥⇥NA = \"US CA MX GT BZ SV HN NI CR PA CU JM HT DO PR BS BB TT AG DM GD KN LC VC AI AW BM BQ CW KY MS SX TC VG VI \"\n"
         "⇥⇥⇥⇥.. \"BL MF GP MQ PM GL UM\",\n"
         "⇥⇥⇥SA = \"BR AR CL CO PE VE EC BO PY UY GY SR GF FK GS\",\n"
         "⇥⇥⇥EU = \"GB IE FR DE NL BE LU CH AT IT ES PT AD MC SM VA MT LI DK NO SE FI IS EE LV LT PL CZ SK HU SI HR BA RS ME \"\n"
         "⇥⇥⇥⇥.. \"MK AL XK GR BG RO MD UA BY RU CY TR GE AM AZ GI GG JE IM FO AX SJ \"\n"
         "⇥⇥⇥⇥.. \"AE SA QA KW BH OM YE IQ IR SY JO LB IL PS \"\n"
         "⇥⇥⇥⇥.. \"EG LY TN DZ MA EH SD SS ER ET DJ SO KE UG RW BI TZ CD CG CF CM GA GQ ST NG NE TD ML BF SN GM GW GN SL \"\n"
         "⇥⇥⇥⇥.. \"LR CI GH TG BJ MR CV AO ZM ZW MW MZ MG MU SC KM YT RE NA BW ZA LS SZ SH IO TF BV\",\n"
         "⇥⇥⇥AS = \"CN JP KR KP TW HK MO MN SG MY ID TH VN PH KH LA MM BN TL IN PK BD LK NP BT MV AF KZ KG TJ TM UZ\",\n"
         "⇥⇥⇥OC = \"AU NZ PG FJ SB VU NC PF WS TO KI FM MH PW NR TV CK NU GU MP AS WF TK NF PN CX CC HM\",\n"
         "⇥⇥},\n"),
    ]),
    (S + "QueueService.QueueTypes", B, [
        ("⇥-- MatchmakingService's solo pass launches it alone\n⇥Solo: boolean?,\n}\n",
         "⇥-- MatchmakingService's solo pass launches it alone\n⇥Solo: boolean?,\n"
         f"⇥-- {NOTE} the leader's region bucket (QueueConfig.Matchmaking.RegionCountries) while\n"
         "⇥-- RegionFirst is on; nil = unknown or the switch off: fits any region (MatchFormer.Form)\n"
         "⇥Region: string?,\n}\n"),
    ]),
    (S + "QueueService.QueueCore", B, [
        ("⇥JobId: string?,\n⇥Log: Log.Logger?,\n}\n",
         "⇥JobId: string?,\n⇥Log: Log.Logger?,\n"
         f"⇥-- {NOTE} the region bucket of a search led by this player (RegionFirst on:\n"
         "⇥-- QueueService's background lookup; must not yield); nil (today) = searches carry no region\n"
         "⇥RegionOf: ((userId: number) -> string?)?,\n}\n"),
        ("⇥_jobId: string?,\n⇥_log: Log.Logger,\n",
         "⇥_jobId: string?,\n⇥_log: Log.Logger,\n"
         f"⇥_regionOf: ((userId: number) -> string?)?, -- {NOTE}\n"),
        ("⇥⇥_jobId = deps.JobId,\n",
         "⇥⇥_jobId = deps.JobId,\n"
         f"⇥⇥_regionOf = deps.RegionOf, -- {NOTE}\n"),
        ("function QueueCore._reject(self: QueueCore, player: Player, action: string, reason: string?)\n",
         f"-- {NOTE} The region bucket a search led by `userId` carries: RegionOf's answer when it\n"
         "-- is a bucket code (QueueCore.IsRegion), else nil (unknown: fits any region). Without RegionOf (RegionFirst off,\n"
         "-- today) always nil, so searches are exactly as before.\n"
         "function QueueCore._leaderRegion(self: QueueCore, userId: number): string?\n"
         "⇥local regionOf = self._regionOf\n"
         "⇥if regionOf == nil then\n"
         "⇥⇥return nil\n"
         "⇥end\n"
         "⇥local ok, region = pcall(regionOf, userId)\n"
         "⇥if ok and QueueCore.IsRegion(region) then\n"
         "⇥⇥return region\n"
         "⇥end\n"
         "⇥return nil\n"
         "end\n"
         "\n"
         "function QueueCore._reject(self: QueueCore, player: Player, action: string, reason: string?)\n"),
        ("⇥⇥Solo = if solo then true else nil,\n⇥}\n",
         "⇥⇥Solo = if solo then true else nil,\n"
         f"⇥⇥Region = self:_leaderRegion(userId), -- {NOTE} nil with RegionFirst off (today)\n"
         "⇥}\n"),
        ("⇥⇥self._publish(player, self:BuildStatus(userId, reason))\n⇥end\nend\n\nreturn QueueCore\n",
         "⇥⇥self._publish(player, self:BuildStatus(userId, reason))\n⇥end\nend\n\n"
         f"-- {NOTE} a region bucket code as searches carry it: 1-8 capital letters (\"NA\", \"EU\")\n"
         "function QueueCore.IsRegion(value: any): boolean\n"
         "⇥return type(value) == \"string\" and #value >= 1 and #value <= 8 and string.match(value, \"^%u+$\") ~= nil\n"
         "end\n"
         "\n"
         f"-- {NOTE} country code -> bucket lookups, one per RegionCountries table (weak keys)\n"
         "local regionLookups: { [any]: { [string]: string } } = setmetatable({}, { __mode = \"k\" }) :: any\n"
         "\n"
         "--[[\n"
         f"⇥{NOTE} The region bucket of an ISO 3166 country code (\"US\" -> \"NA\", any case) in\n"
         "⇥`countries` (bucket -> space-separated codes; default QueueConfig.Matchmaking.RegionCountries), or nil: not a code,\n"
         "⇥or not listed.\n"
         "]]\n"
         "function QueueCore.RegionForCountry(country: any, countries: { [string]: string }?): string?\n"
         "⇥if type(country) ~= \"string\" or #country ~= 2 then\n"
         "⇥⇥return nil\n"
         "⇥end\n"
         "⇥local source: any = countries or (QueueConfig.Matchmaking :: any).RegionCountries or {}\n"
         "⇥local lookup = regionLookups[source]\n"
         "⇥if lookup == nil then\n"
         "⇥⇥local built: { [string]: string } = {}\n"
         "⇥⇥for region, codes in source do\n"
         "⇥⇥⇥if QueueCore.IsRegion(region) and type(codes) == \"string\" then\n"
         "⇥⇥⇥⇥for code in string.gmatch(codes, \"%u%u\") do\n"
         "⇥⇥⇥⇥⇥built[code] = region\n"
         "⇥⇥⇥⇥end\n"
         "⇥⇥⇥end\n"
         "⇥⇥end\n"
         "⇥⇥regionLookups[source] = built\n"
         "⇥⇥lookup = built\n"
         "⇥end\n"
         "⇥return (lookup :: { [string]: string })[string.upper(country)]\n"
         "end\n"
         "\n"
         "return QueueCore\n"),
    ]),
    (S + "QueueService.LocalQueuePool", B, [
        ("⇥⇥SourceJobId = entry.SourceJobId,\n⇥}\nend\n",
         "⇥⇥SourceJobId = entry.SourceJobId,\n"
         f"⇥⇥Region = entry.Region, -- {NOTE} the search's region (nil = any)\n"
         "⇥}\nend\n"),
    ]),
    (S + "QueueService.MemoryStoreQueuePool", B, [
        ("local function parseEntry(value: any): QueueEntry?\n",
         f"-- {NOTE} an entry's region bucket: 1-8 capital letters (QueueCore.IsRegion's rule);\n"
         "-- any other value is dropped, so the entry searches with no region (fits any) and is never trusted further\n"
         "local function isRegion(value: any): boolean\n"
         "⇥return type(value) == \"string\" and #value >= 1 and #value <= 8 and string.match(value, \"^%u+$\") ~= nil\n"
         "end\n"
         "\n"
         "local function parseEntry(value: any): QueueEntry?\n"),
        ("⇥⇥SourceJobId = if type(entry.SourceJobId) == \"string\" then entry.SourceJobId else nil,\n⇥}\n",
         "⇥⇥SourceJobId = if type(entry.SourceJobId) == \"string\" then entry.SourceJobId else nil,\n"
         f"⇥⇥Region = if isRegion(entry.Region) then entry.Region else nil, -- {NOTE}\n"
         "⇥}\n"),
        ("⇥⇥SourceJobId = entry.SourceJobId,\n⇥}\nend\n",
         "⇥⇥SourceJobId = entry.SourceJobId,\n"
         f"⇥⇥Region = entry.Region, -- {NOTE} nil (RegionFirst off) writes no key: records as today\n"
         "⇥}\nend\n"),
    ]),
    (S + "QueueService", B, [
        ("local Players = game:GetService(\"Players\")\n",
         f"local LocalizationService = game:GetService(\"LocalizationService\") -- {NOTE}\n"
         "local Players = game:GetService(\"Players\")\n"),
        ("local running = false\n",
         "local running = false\n"
         "\n"
         f"-- {NOTE} QueueConfig.Matchmaking.RegionFirst: each player's region bucket, looked up\n"
         "-- once in the background from their country (LocalizationService) and read by QueueCore.Join through RegionOf (never\n"
         "-- yields); a player not looked up yet, or whose country is not listed, has none (fits any region). Off (today): no\n"
         "-- lookup at all.\n"
         "local REGION_FIRST = QueueConfig.Matchmaking.RegionFirst == true\n"
         "local regions: { [number]: string } = {}\n"
         "\n"
         "local function lookUpRegion(player: Player)\n"
         "⇥local ok, country = pcall(function(): string\n"
         "⇥⇥return LocalizationService:GetCountryRegionForPlayerAsync(player)\n"
         "⇥end)\n"
         "⇥local region = if ok then QueueCore.RegionForCountry(country) else nil\n"
         "⇥if region ~= nil and player.Parent ~= nil then\n"
         "⇥⇥regions[player.UserId] = region\n"
         "⇥end\n"
         "end\n"),
        ("⇥⇥JobId = Deployment.GetJobId(),\n⇥⇥Log = log,\n⇥})\n",
         "⇥⇥JobId = Deployment.GetJobId(),\n⇥⇥Log = log,\n"
         f"⇥⇥-- {NOTE} the leader's region on each search while RegionFirst is on (nil = today)\n"
         "⇥⇥RegionOf = if REGION_FIRST\n"
         "⇥⇥⇥then function(userId: number): string?\n"
         "⇥⇥⇥⇥return regions[userId]\n"
         "⇥⇥⇥end\n"
         "⇥⇥⇥else nil,\n"
         "⇥})\n"),
        ("⇥maid:Add(PlayerUtil.onPlayerRemoving(function(player: Player)\n⇥⇥getCore():RemoveUser(player.UserId)\n⇥end))\nend\n",
         "⇥maid:Add(PlayerUtil.onPlayerRemoving(function(player: Player)\n⇥⇥getCore():RemoveUser(player.UserId)\n"
         f"⇥⇥regions[player.UserId] = nil -- {NOTE}\n"
         "⇥end))\n"
         f"⇥-- {NOTE} RegionFirst: every player's region, looked up in the background\n"
         "⇥if REGION_FIRST then\n"
         "⇥⇥maid:Add(Players.PlayerAdded:Connect(function(player: Player)\n"
         "⇥⇥⇥task.spawn(lookUpRegion, player)\n"
         "⇥⇥end))\n"
         "⇥⇥for _, player in Players:GetPlayers() do\n"
         "⇥⇥⇥task.spawn(lookUpRegion, player)\n"
         "⇥⇥end\n"
         "⇥end\n"
         "end\n"),
    ]),
    (S + "MatchmakingService.MatchFormer", B, [
        ("⇥Owner: Chat 21.\n]]\n",
         f"⇥* {NOTE} Form's optional RegionRules (QueueConfig.Matchmaking.RegionFirst): one\n"
         "⇥  region at a time (an unknown region fits any) until the oldest search has waited WidenAfter, then any region.\n"
         "⇥Owner: Chat 21.\n]]\n"),
        ("⇥Sides: number?, -- (2026-11-06) sides with a real player: teams with a human (free-for-all: the humans); Form sets it\n}\n",
         "⇥Sides: number?, -- (2026-11-06) sides with a real player: teams with a human (free-for-all: the humans); Form sets it\n}\n"
         "\n"
         f"-- {NOTE} region-first (MatchmakingService passes it while QueueConfig.Matchmaking\n"
         "-- .RegionFirst is on): WidenAfter = seconds the oldest search waits before any region may join (RegionWidenAfter)\n"
         "export type RegionRules = { WidenAfter: number }\n"),
        ("local EPSILON = 1e-9\n",
         "local EPSILON = 1e-9\n"
         "\n"
         f"-- {NOTE} a search's region bucket, or nil (unknown: fits any group)\n"
         "local function regionOf(entry: QueueEntry): string?\n"
         "⇥local region = entry.Region\n"
         "⇥return if type(region) == \"string\" and region ~= \"\" then region else nil\n"
         "end\n"),
        ("--[[\n⇥Forms at most one match from `entries` (oldest first) at server time `now`. Returns nil when no\n"
         "⇥match can start yet.\n]]\nfunction MatchFormer.Form(playlist: Playlist, entries: { QueueEntry }, now: number): Plan?\n",
         "--[[\n⇥Forms at most one match from `entries` (oldest first) at server time `now`. Returns nil when no\n"
         "⇥match can start yet.\n"
         f"⇥{NOTE} `regional`: only searches of `groupRegion` (with none: the first region the\n"
         "⇥group selects) and searches without a region; false = every search, as before. MatchFormer.Form below calls it.\n"
         "]]\n"
         "local function formGroup(\n"
         "⇥playlist: Playlist,\n"
         "⇥entries: { QueueEntry },\n"
         "⇥now: number,\n"
         "⇥regional: boolean,\n"
         "⇥groupRegion: string?\n"
         "): Plan?\n"),
        ("⇥for _, entry in entries do\n⇥⇥local size = #entry.UserIds\n",
         "⇥for _, entry in entries do\n"
         f"⇥⇥-- {NOTE} region-first: a search of another region than the group's is left for\n"
         "⇥⇥-- its own group (an unknown region fits any group)\n"
         "⇥⇥local region = if regional then regionOf(entry) else nil\n"
         "⇥⇥if region ~= nil and groupRegion ~= nil and region ~= groupRegion then\n"
         "⇥⇥⇥continue\n"
         "⇥⇥end\n"
         "⇥⇥local size = #entry.UserIds\n"),
        ("⇥⇥total += size\n⇥⇥table.insert(selected, entry)\n",
         "⇥⇥total += size\n⇥⇥table.insert(selected, entry)\n"
         "⇥⇥if region ~= nil and groupRegion == nil then\n"
         f"⇥⇥⇥groupRegion = region -- {NOTE} a group without a region takes its first one\n"
         "⇥⇥end\n"),
        ("⇥⇥Sides = sides,\n⇥}\nend\n",
         "⇥⇥Sides = sides,\n⇥}\nend\n"
         "\n"
         "--[[\n"
         "⇥Forms at most one match from `entries` (oldest first) at server time `now`. Returns nil when no\n"
         "⇥match can start yet.\n"
         f"⇥{NOTE} `rules` (nil = today: regions ignored): until the oldest search has waited\n"
         "⇥rules.WidenAfter s a match takes one region (searches without a region fit any), tried in the order each region's\n"
         "⇥oldest search queued, so another region still forms while the oldest one waits; from then on any region, as today.\n"
         "]]\n"
         "function MatchFormer.Form(playlist: Playlist, entries: { QueueEntry }, now: number, rules: RegionRules?): Plan?\n"
         "⇥if rules == nil or #entries == 0 then\n"
         "⇥⇥return formGroup(playlist, entries, now, false, nil)\n"
         "⇥end\n"
         "⇥local oldest = math.huge\n"
         "⇥for _, entry in entries do\n"
         "⇥⇥oldest = math.min(oldest, entry.EnqueuedAt)\n"
         "⇥end\n"
         "⇥if now - oldest + EPSILON >= rules.WidenAfter then\n"
         "⇥⇥return formGroup(playlist, entries, now, false, nil)\n"
         "⇥end\n"
         "⇥local tried: { [string]: boolean } = {}\n"
         "⇥for index, entry in entries do\n"
         "⇥⇥local region = regionOf(entry)\n"
         "⇥⇥local key = region or \"\"\n"
         "⇥⇥if not tried[key] and (region ~= nil or index == 1) then\n"
         "⇥⇥⇥tried[key] = true\n"
         "⇥⇥⇥local plan = formGroup(playlist, entries, now, true, region)\n"
         "⇥⇥⇥if plan ~= nil then\n"
         "⇥⇥⇥⇥return plan\n"
         "⇥⇥⇥end\n"
         "⇥⇥end\n"
         "⇥end\n"
         "⇥return nil\n"
         "end\n"),
    ]),
    (S + "MatchmakingService", B, [
        ("-- One formation pass over every playlist. Returns the number of matches launched.\n",
         f"-- {NOTE} MatchFormer.Form's region rules: QueueConfig.Matchmaking.RegionFirst (nil = off,\n"
         "-- today: regions are ignored)\n"
         "local function regionRules(): MatchFormer.RegionRules?\n"
         "⇥local settings = QueueConfig.Matchmaking\n"
         "⇥if settings.RegionFirst ~= true then\n"
         "⇥⇥return nil\n"
         "⇥end\n"
         "⇥return { WidenAfter = settings.RegionWidenAfter }\n"
         "end\n"
         "\n"
         "-- One formation pass over every playlist. Returns the number of matches launched.\n"),
        ("⇥⇥local plan = if #entries > 0 then MatchFormer.Form(candidate.Playlist, entries, now) else nil\n",
         f"⇥⇥-- {NOTE} region-first: regionRules() (nil while RegionFirst is off)\n"
         "⇥⇥local plan = if #entries > 0 then MatchFormer.Form(candidate.Playlist, entries, now, regionRules()) else nil\n"),
    ]),
]

SPEC = '''--!strict
-- Audit/Server (audit 2026-11-14, round 8: Regions; ROUND8.md A3, the plan's "Regions" row): region-first matching behind
-- QueueConfig.Matchmaking.RegionFirst (default false = today). On: a search carries its leader's region bucket (QueueCore
-- RegionOf; QueueService looks each country up once in the background), MatchFormer.Form forms one region at a time until
-- the oldest search has waited RegionWidenAfter, then any region; an unknown region fits any group; both pools carry the
-- region and the MemoryStore pool drops a malformed one. Fake regions and clocks; the live two-region test is the user's.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Services = ServerScriptService.Server.Services
local MockMemoryStore = require(Services.PartyService.SocialKit.MockMemoryStore)
local MatchFormer = require(Services.MatchmakingService.MatchFormer)
local LocalQueuePool = require(Services.QueueService.LocalQueuePool)
local MemoryStoreQueuePool = require(Services.QueueService.MemoryStoreQueuePool)
local QueueCore = require(Services.QueueService.QueueCore)
local QueueTypes = require(Services.QueueService.QueueTypes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Parent.Parent.Social.Fakes.SocialFakes)

type QueueEntry = QueueTypes.QueueEntry

local SETTINGS = QueueConfig.Matchmaking
local NOW = 1000
local RULES: MatchFormer.RegionRules = { WidenAfter = 6 }

-- a playlist like `base` with `changes` (the live ones are frozen; the clone is not)
local function variant(base: any, changes: { [string]: any }): any
⇥local copy = table.clone(base)
⇥for key, value in changes do
⇥⇥copy[key] = value
⇥end
⇥copy.RealPlayerWait = nil -- no wait for a real opponent: the region rules alone decide
⇥copy.MaxHumans = nil
⇥return copy
end

-- 1v1: two humans start at once (humans only for 20 s)
local DUEL = variant(QueueConfig.Playlists.Duels1v1, {
⇥SearchExpansion = { { After = 0, MinHumansFraction = 1 }, { After = 20, MinHumansFraction = 0 } },
⇥BotFill = true,
})
-- free-for-all for 8 that starts with any 2 humans
local FFA = variant(QueueConfig.Playlists.QuickFreeForAll, {
⇥SearchExpansion = { { After = 0, MinHumansFraction = 0.25 } },
⇥BotFill = true,
⇥MaxPlayers = 8,
⇥MaxPartySize = 4,
})

local function entry(id: string, userId: number, enqueuedAt: number, region: string?): QueueEntry
⇥return {
⇥⇥EntryId = id,
⇥⇥QueueId = "Test",
⇥⇥PartyId = nil,
⇥⇥LeaderUserId = userId,
⇥⇥UserIds = { userId },
⇥⇥EnqueuedAt = enqueuedAt,
⇥⇥SourceJobId = nil,
⇥⇥Region = region,
⇥}
end

-- the plan's EntryIds, sorted ({} for no plan)
local function ids(plan: MatchFormer.Plan?): { string }
⇥local list: { string } = {}
⇥if plan ~= nil then
⇥⇥for _, chosen in plan.Entries do
⇥⇥⇥table.insert(list, chosen.EntryId)
⇥⇥end
⇥⇥table.sort(list)
⇥end
⇥return list
end

local function sourceOf(instance: Instance): string?
⇥local ok, source = pcall(function(): any
⇥⇥return (instance :: any).Source
⇥end)
⇥return if ok and type(source) == "string" then source else nil
end

-- a QueueCore on fakes (no parties unless `parties`), with `regionOf` as its RegionOf
local function queueWith(regionOf: ((userId: number) -> string?)?, parties: any?): (QueueCore.QueueCore, QueueTypes.QueuePool, SocialFakes.PlayerDirectory)
⇥local players = SocialFakes.players()
⇥for userId = 1, 4 do
⇥⇥players.Add(userId)
⇥end
⇥local clock = SocialFakes.clock()
⇥local statuses = SocialFakes.recorder()
⇥local pool = LocalQueuePool.new()
⇥local queue = QueueCore.new({
⇥⇥Now = clock.Now,
⇥⇥FindPlayer = players.Find,
⇥⇥Publish = statuses.Publish,
⇥⇥Parties = parties or {
⇥⇥⇥GetPartyIdOf = function(_userId: number): string?
⇥⇥⇥⇥return nil
⇥⇥⇥end,
⇥⇥⇥GetLeaderUserId = function(_partyId: string): number?
⇥⇥⇥⇥return nil
⇥⇥⇥end,
⇥⇥⇥GetMemberUserIds = function(_partyId: string): { number }?
⇥⇥⇥⇥return nil
⇥⇥⇥end,
⇥⇥⇥AreAllReady = function(_partyId: string): boolean
⇥⇥⇥⇥return true
⇥⇥⇥end,
⇥⇥},
⇥⇥Pool = pool,
⇥⇥RequireReadyToQueue = false,
⇥⇥Report = statuses.Report,
⇥⇥Log = SocialFakes.silentLog(),
⇥⇥RegionOf = regionOf,
⇥})
⇥return queue, pool, players
end

return function(t: TestKit.Context)
⇥t.describe("region-first matching (the plan's Regions row)", function()
⇥⇥t.it("is off today; the wait comes before RealPlayerWait; every country is in one bucket; the pass wires it", function()
⇥⇥⇥t.expect(SETTINGS.RegionFirst).toBe(false)
⇥⇥⇥t.expect(SETTINGS.RegionWidenAfter > 0 and SETTINGS.RegionWidenAfter < SETTINGS.RealPlayerWait).toBe(true)
⇥⇥⇥local seen: { [string]: string } = {}
⇥⇥⇥local problems: { string } = {}
⇥⇥⇥for region, codes in SETTINGS.RegionCountries do
⇥⇥⇥⇥if not QueueCore.IsRegion(region) then
⇥⇥⇥⇥⇥table.insert(problems, "bucket " .. tostring(region))
⇥⇥⇥⇥end
⇥⇥⇥⇥for code in string.gmatch(codes, "%S+") do
⇥⇥⇥⇥⇥if #code ~= 2 or string.match(code, "^%u%u$") == nil or seen[code] ~= nil then
⇥⇥⇥⇥⇥⇥table.insert(problems, code)
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥⇥seen[code] = region
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥t.expect(problems).toEqual({})
⇥⇥⇥t.expect(QueueCore.RegionForCountry("US")).toBe("NA")
⇥⇥⇥t.expect(QueueCore.RegionForCountry("br")).toBe("SA")
⇥⇥⇥t.expect(QueueCore.RegionForCountry("DE")).toBe("EU")
⇥⇥⇥t.expect(QueueCore.RegionForCountry("JP")).toBe("AS")
⇥⇥⇥t.expect(QueueCore.RegionForCountry("AU")).toBe("OC")
⇥⇥⇥local unknowns: { any } = { "ZZ", "USA", "", 12, true }
⇥⇥⇥for _, unknown in unknowns do
⇥⇥⇥⇥t.expect(QueueCore.RegionForCountry(unknown)).toBeNil()
⇥⇥⇥end
⇥⇥⇥t.expect(QueueCore.RegionForCountry(nil)).toBeNil()
⇥⇥⇥t.expect(QueueCore.RegionForCountry("FR", { EU = "FR DE" })).toBe("EU")
⇥⇥⇥t.expect(QueueCore.RegionForCountry("US", { EU = "FR DE" })).toBeNil()
⇥⇥⇥local matchmaking = Services:FindFirstChild("MatchmakingService")
⇥⇥⇥local source = if matchmaking ~= nil then sourceOf(matchmaking) else nil
⇥⇥⇥if source ~= nil then -- readable from Edit-mode runs only
⇥⇥⇥⇥t.expect(string.find(source, "MatchFormer.Form(candidate.Playlist, entries, now, regionRules())", 1, true) ~= nil).toBe(true)
⇥⇥⇥⇥t.expect(string.find(source, "if settings.RegionFirst ~= true then", 1, true) ~= nil).toBe(true)
⇥⇥⇥end
⇥⇥⇥local queueService = Services:FindFirstChild("QueueService")
⇥⇥⇥local wiring = if queueService ~= nil then sourceOf(queueService) else nil
⇥⇥⇥if wiring ~= nil then
⇥⇥⇥⇥t.expect(string.find(wiring, "local REGION_FIRST = QueueConfig.Matchmaking.RegionFirst == true", 1, true) ~= nil).toBe(true)
⇥⇥⇥end
⇥⇥end)

⇥⇥t.it("off (no rules): regions are ignored, the same match as without any region", function()
⇥⇥⇥local mixed = { entry("A", 1, NOW, "NA"), entry("B", 2, NOW + 0.1, "EU") }
⇥⇥⇥local plain = { entry("A", 1, NOW, nil), entry("B", 2, NOW + 0.1, nil) }
⇥⇥⇥t.expect(ids(MatchFormer.Form(DUEL, mixed, NOW + 1))).toEqual({ "A", "B" })
⇥⇥⇥t.expect(ids(MatchFormer.Form(DUEL, mixed, NOW + 1, nil))).toEqual(ids(MatchFormer.Form(DUEL, plain, NOW + 1)))
⇥⇥⇥local four = { entry("A", 1, NOW, "NA"), entry("B", 2, NOW + 0.1, "EU"), entry("C", 3, NOW + 0.2, "NA"), entry("D", 4, NOW + 0.3, "AS") }
⇥⇥⇥t.expect(ids(MatchFormer.Form(FFA, four, NOW + 1))).toEqual({ "A", "B", "C", "D" })
⇥⇥end)

⇥⇥t.it("on: two regions do not meet before RegionWidenAfter, and do from then on", function()
⇥⇥⇥local list = { entry("A", 1, NOW, "NA"), entry("B", 2, NOW + 0.1, "EU") }
⇥⇥⇥t.expect(MatchFormer.Form(DUEL, list, NOW + 1, RULES)).toBeNil()
⇥⇥⇥t.expect(MatchFormer.Form(DUEL, list, NOW + 5.9, RULES)).toBeNil()
⇥⇥⇥t.expect(ids(MatchFormer.Form(DUEL, list, NOW + 6, RULES))).toEqual({ "A", "B" })
⇥⇥end)

⇥⇥t.it("on: the same region meets at once, the oldest search's region first; another region forms while it waits", function()
⇥⇥⇥local list = { entry("A", 1, NOW, "NA"), entry("B", 2, NOW + 0.1, "EU"), entry("C", 3, NOW + 0.2, "NA"), entry("D", 4, NOW + 0.3, "EU") }
⇥⇥⇥t.expect(ids(MatchFormer.Form(DUEL, list, NOW + 1, RULES))).toEqual({ "A", "C" })
⇥⇥⇥t.expect(ids(MatchFormer.Form(DUEL, list, NOW + 1))).toEqual({ "A", "B" }) -- today: the two oldest
⇥⇥⇥local waiting = { entry("A", 1, NOW, "NA"), entry("B", 2, NOW + 0.1, "EU"), entry("C", 3, NOW + 0.2, "EU") }
⇥⇥⇥t.expect(ids(MatchFormer.Form(DUEL, waiting, NOW + 1, RULES))).toEqual({ "B", "C" })
⇥⇥end)

⇥⇥t.it("on: an unknown region fits any group; a group without one keeps to the first region it selects", function()
⇥⇥⇥t.expect(ids(MatchFormer.Form(DUEL, { entry("A", 1, NOW, nil), entry("B", 2, NOW + 0.1, "EU") }, NOW + 1, RULES))).toEqual({ "A", "B" })
⇥⇥⇥t.expect(ids(MatchFormer.Form(DUEL, { entry("A", 1, NOW, "NA"), entry("B", 2, NOW + 0.1, nil) }, NOW + 1, RULES))).toEqual({ "A", "B" })
⇥⇥⇥local list = {
⇥⇥⇥⇥entry("A", 1, NOW, nil),
⇥⇥⇥⇥entry("B", 2, NOW + 0.1, "NA"),
⇥⇥⇥⇥entry("C", 3, NOW + 0.2, "EU"),
⇥⇥⇥⇥entry("D", 4, NOW + 0.3, "NA"),
⇥⇥⇥⇥entry("E", 5, NOW + 0.4, nil),
⇥⇥⇥}
⇥⇥⇥t.expect(ids(MatchFormer.Form(FFA, list, NOW + 1, RULES))).toEqual({ "A", "B", "D", "E" })
⇥⇥⇥t.expect(ids(MatchFormer.Form(FFA, list, NOW + 6, RULES))).toEqual({ "A", "B", "C", "D", "E" })
⇥⇥end)

⇥⇥t.it("QueueCore: a search carries its leader's region from RegionOf; a bad answer is none; without RegionOf none (today)", function()
⇥⇥⇥local queue, pool, players = queueWith(function(userId: number): string?
⇥⇥⇥⇥if userId == 1 then
⇥⇥⇥⇥⇥return "EU"
⇥⇥⇥⇥elseif userId == 2 then
⇥⇥⇥⇥⇥return "na" -- not a bucket code
⇥⇥⇥⇥elseif userId == 3 then
⇥⇥⇥⇥⇥error("lookup failed")
⇥⇥⇥⇥end
⇥⇥⇥⇥return nil
⇥⇥⇥end)
⇥⇥⇥t.expect((queue:Join(players.Find(1) :: Player, "QuickTurfWar"))).toBe(true)
⇥⇥⇥t.expect((queue:GetEntryOf(1) :: QueueEntry).Region).toBe("EU")
⇥⇥⇥t.expect((pool:Snapshot("QuickTurfWar", 10)[1] :: QueueEntry).Region).toBe("EU") -- the local pool keeps it
⇥⇥⇥for userId = 2, 4 do
⇥⇥⇥⇥t.expect((queue:Join(players.Find(userId) :: Player, "QuickTurfWar"))).toBe(true)
⇥⇥⇥⇥t.expect((queue:GetEntryOf(userId) :: QueueEntry).Region).toBeNil()
⇥⇥⇥end
⇥⇥⇥local plainQueue, _, plainPlayers = queueWith(nil)
⇥⇥⇥t.expect((plainQueue:Join(plainPlayers.Find(1) :: Player, "QuickTurfWar"))).toBe(true)
⇥⇥⇥t.expect((plainQueue:GetEntryOf(1) :: QueueEntry).Region).toBeNil()
⇥⇥⇥-- a party's search carries its leader's region (1 leads 2)
⇥⇥⇥local parties = {
⇥⇥⇥⇥GetPartyIdOf = function(userId: number): string?
⇥⇥⇥⇥⇥return if userId == 1 or userId == 2 then "P1" else nil
⇥⇥⇥⇥end,
⇥⇥⇥⇥GetLeaderUserId = function(_partyId: string): number?
⇥⇥⇥⇥⇥return 1
⇥⇥⇥⇥end,
⇥⇥⇥⇥GetMemberUserIds = function(_partyId: string): { number }?
⇥⇥⇥⇥⇥return { 1, 2 }
⇥⇥⇥⇥end,
⇥⇥⇥⇥AreAllReady = function(_partyId: string): boolean
⇥⇥⇥⇥⇥return true
⇥⇥⇥⇥end,
⇥⇥⇥}
⇥⇥⇥local partyQueue, _, partyPlayers = queueWith(function(userId: number): string?
⇥⇥⇥⇥return if userId == 1 then "OC" else "AS"
⇥⇥⇥end, parties)
⇥⇥⇥t.expect((partyQueue:Join(partyPlayers.Find(1) :: Player, "QuickTurfWar"))).toBe(true)
⇥⇥⇥local partyEntry = partyQueue:GetEntryOf(2) :: QueueEntry
⇥⇥⇥t.expect(#partyEntry.UserIds).toBe(2)
⇥⇥⇥t.expect(partyEntry.Region).toBe("OC")
⇥⇥end)

⇥⇥t.it("the MemoryStore pool keeps a region and drops a malformed one (the search still counts, with no region)", function()
⇥⇥⇥local function stored(region: any): any
⇥⇥⇥⇥return { Entry = { EntryId = "S:1:1", QueueId = "Test", LeaderUserId = 1, UserIds = { 1 }, EnqueuedAt = NOW, Region = region } }
⇥⇥⇥end
⇥⇥⇥t.expect((MemoryStoreQueuePool.parseEntry(stored("EU")) :: QueueEntry).Region).toBe("EU")
⇥⇥⇥t.expect((MemoryStoreQueuePool.parseEntry(stored(nil)) :: QueueEntry).Region).toBeNil()
⇥⇥⇥local bads: { any } = { 7, "eu", "N A", "TOOLONGREGION", "", true, { "EU" } }
⇥⇥⇥for _, bad in bads do
⇥⇥⇥⇥local parsed = MemoryStoreQueuePool.parseEntry(stored(bad))
⇥⇥⇥⇥t.expect(parsed ~= nil).toBe(true)
⇥⇥⇥⇥t.expect((parsed :: QueueEntry).Region).toBeNil()
⇥⇥⇥end
⇥⇥⇥local clock = SocialFakes.clock()
⇥⇥⇥local pool = MemoryStoreQueuePool.new({
⇥⇥⇥⇥Store = MockMemoryStore.new(clock.Now),
⇥⇥⇥⇥JobId = "job-1",
⇥⇥⇥⇥Now = clock.Now,
⇥⇥⇥⇥EntryTtl = 60,
⇥⇥⇥⇥LeaseDuration = 10,
⇥⇥⇥⇥TicketTtl = 120,
⇥⇥⇥⇥RetryDelay = 0,
⇥⇥⇥⇥Log = SocialFakes.silentLog(),
⇥⇥⇥})
⇥⇥⇥t.expect((pool:Publish(entry("S:1:1", 1, NOW, "AS")))).toBe(true)
⇥⇥⇥t.expect((pool:Publish(entry("S:2:1", 2, NOW + 1, nil)))).toBe(true)
⇥⇥⇥local snapshot = pool:Snapshot("Test", 10)
⇥⇥⇥t.expect(#snapshot).toBe(2)
⇥⇥⇥t.expect(snapshot[1].Region).toBe("AS")
⇥⇥⇥t.expect(snapshot[2].Region).toBeNil()
⇥⇥end)
⇥end)
end
'''

NEW_MODULES = [
    ("ServerStorage.Tests.Audit.Server", "RegionFirst.spec", SPEC),
]
