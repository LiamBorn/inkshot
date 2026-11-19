local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ReplicatedStorage.Shared.Config.QueueConfig", 1926689505, 721448806, {
	{ [==[⇥⇥WatchAllTeleports = false,
⇥⇥-- (audit 2026-11-14, round 8: Regions) true: a search meets searches of its own region first, and any region
⇥⇥-- once the oldest search of its playlist has waited RegionWidenAfter s (MatchFormer.Form; the plan's "Regions"
⇥⇥-- row: far-apart players get high ping in a shooter). A search's region is its leader's country (LocalizationService,
⇥⇥-- looked up once per player in the background by QueueService) in RegionCountries; an unknown country matches any
⇥⇥-- region. Arcade drop-ins into running matches ignore regions. false = today: no country is looked up and every
⇥⇥-- search matches any other. Switch on only after the live two-region test.
⇥⇥RegionFirst = false,
⇥⇥RegionWidenAfter = 6, -- below RealPlayerWait (12 s): a real opponent from another region still comes before bots
⇥⇥-- (audit 2026-11-14, round 8: Regions) region buckets by ISO 3166 country code (GetCountryRegionForPlayerAsync;
⇥⇥-- not listed = unknown). The Middle East and Africa share EU: few players, usually closest to European servers.
⇥⇥RegionCountries = {
⇥⇥⇥NA = "US CA MX GT BZ SV HN NI CR PA CU JM HT DO PR BS BB TT AG DM GD KN LC VC AI AW BM BQ CW KY MS SX TC VG VI "
⇥⇥⇥⇥.. "BL MF GP MQ PM GL UM",
⇥⇥⇥SA = "BR AR CL CO PE VE EC BO PY UY GY SR GF FK GS",
⇥⇥⇥EU = "GB IE FR DE NL BE LU CH AT IT ES PT AD MC SM VA MT LI DK NO SE FI IS EE LV LT PL CZ SK HU SI HR BA RS ME "
⇥⇥⇥⇥.. "MK AL XK GR BG RO MD UA BY RU CY TR GE AM AZ GI GG JE IM FO AX SJ "
⇥⇥⇥⇥.. "AE SA QA KW BH OM YE IQ IR SY JO LB IL PS "
⇥⇥⇥⇥.. "EG LY TN DZ MA EH SD SS ER ET DJ SO KE UG RW BI TZ CD CG CF CM GA GQ ST NG NE TD ML BF SN GM GW GN SL "
⇥⇥⇥⇥.. "LR CI GH TG BJ MR CV AO ZM ZW MW MZ MG MU SC KM YT RE NA BW ZA LS SZ SH IO TF BV",
⇥⇥⇥AS = "CN JP KR KP TW HK MO MN SG MY ID TH VN PH KH LA MM BN TL IN PK BD LK NP BT MV AF KZ KG TJ TM UZ",
⇥⇥⇥OC = "AU NZ PG FJ SB VU NC PF WS TO KI FM MH PW NR TV CK NU GU MP AS WF TK NF PN CX CC HM",
⇥⇥},
]==], [==[⇥⇥WatchAllTeleports = false,
]==] },
} },
{ "ServerScriptService.Server.Services.QueueService.QueueTypes", 33204946, 159992462, {
	{ [==[⇥-- MatchmakingService's solo pass launches it alone
⇥Solo: boolean?,
⇥-- (audit 2026-11-14, round 8: Regions) the leader's region bucket (QueueConfig.Matchmaking.RegionCountries) while
⇥-- RegionFirst is on; nil = unknown or the switch off: fits any region (MatchFormer.Form)
⇥Region: string?,
}
]==], [==[⇥-- MatchmakingService's solo pass launches it alone
⇥Solo: boolean?,
}
]==] },
} },
{ "ServerScriptService.Server.Services.QueueService.QueueCore", 3627777166, 774010967, {
	{ [==[⇥⇥self._publish(player, self:BuildStatus(userId, reason))
⇥end
end

-- (audit 2026-11-14, round 8: Regions) a region bucket code as searches carry it: 1-8 capital letters ("NA", "EU")
function QueueCore.IsRegion(value: any): boolean
⇥return type(value) == "string" and #value >= 1 and #value <= 8 and string.match(value, "^%u+$") ~= nil
end

-- (audit 2026-11-14, round 8: Regions) country code -> bucket lookups, one per RegionCountries table (weak keys)
local regionLookups: { [any]: { [string]: string } } = setmetatable({}, { __mode = "k" }) :: any

--[[
⇥(audit 2026-11-14, round 8: Regions) The region bucket of an ISO 3166 country code ("US" -> "NA", any case) in
⇥`countries` (bucket -> space-separated codes; default QueueConfig.Matchmaking.RegionCountries), or nil: not a code,
⇥or not listed.
]]
function QueueCore.RegionForCountry(country: any, countries: { [string]: string }?): string?
⇥if type(country) ~= "string" or #country ~= 2 then
⇥⇥return nil
⇥end
⇥local source: any = countries or (QueueConfig.Matchmaking :: any).RegionCountries or {}
⇥local lookup = regionLookups[source]
⇥if lookup == nil then
⇥⇥local built: { [string]: string } = {}
⇥⇥for region, codes in source do
⇥⇥⇥if QueueCore.IsRegion(region) and type(codes) == "string" then
⇥⇥⇥⇥for code in string.gmatch(codes, "%u%u") do
⇥⇥⇥⇥⇥built[code] = region
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥end
⇥⇥regionLookups[source] = built
⇥⇥lookup = built
⇥end
⇥return (lookup :: { [string]: string })[string.upper(country)]
end

return QueueCore
]==], [==[⇥⇥self._publish(player, self:BuildStatus(userId, reason))
⇥end
end

return QueueCore
]==] },
	{ [==[⇥⇥Solo = if solo then true else nil,
⇥⇥Region = self:_leaderRegion(userId), -- (audit 2026-11-14, round 8: Regions) nil with RegionFirst off (today)
⇥}
]==], [==[⇥⇥Solo = if solo then true else nil,
⇥}
]==] },
	{ [==[-- (audit 2026-11-14, round 8: Regions) The region bucket a search led by `userId` carries: RegionOf's answer when it
-- is a bucket code (QueueCore.IsRegion), else nil (unknown: fits any region). Without RegionOf (RegionFirst off,
-- today) always nil, so searches are exactly as before.
function QueueCore._leaderRegion(self: QueueCore, userId: number): string?
⇥local regionOf = self._regionOf
⇥if regionOf == nil then
⇥⇥return nil
⇥end
⇥local ok, region = pcall(regionOf, userId)
⇥if ok and QueueCore.IsRegion(region) then
⇥⇥return region
⇥end
⇥return nil
end

function QueueCore._reject(self: QueueCore, player: Player, action: string, reason: string?)
]==], [==[function QueueCore._reject(self: QueueCore, player: Player, action: string, reason: string?)
]==] },
	{ [==[⇥⇥_jobId = deps.JobId,
⇥⇥_regionOf = deps.RegionOf, -- (audit 2026-11-14, round 8: Regions)
]==], [==[⇥⇥_jobId = deps.JobId,
]==] },
	{ [==[⇥_jobId: string?,
⇥_log: Log.Logger,
⇥_regionOf: ((userId: number) -> string?)?, -- (audit 2026-11-14, round 8: Regions)
]==], [==[⇥_jobId: string?,
⇥_log: Log.Logger,
]==] },
	{ [==[⇥JobId: string?,
⇥Log: Log.Logger?,
⇥-- (audit 2026-11-14, round 8: Regions) the region bucket of a search led by this player (RegionFirst on:
⇥-- QueueService's background lookup; must not yield); nil (today) = searches carry no region
⇥RegionOf: ((userId: number) -> string?)?,
}
]==], [==[⇥JobId: string?,
⇥Log: Log.Logger?,
}
]==] },
} },
{ "ServerScriptService.Server.Services.QueueService.LocalQueuePool", 2290910845, 322243326, {
	{ [==[⇥⇥SourceJobId = entry.SourceJobId,
⇥⇥Region = entry.Region, -- (audit 2026-11-14, round 8: Regions) the search's region (nil = any)
⇥}
end
]==], [==[⇥⇥SourceJobId = entry.SourceJobId,
⇥}
end
]==] },
} },
{ "ServerScriptService.Server.Services.QueueService.MemoryStoreQueuePool", 1282922268, 1265989616, {
	{ [==[⇥⇥SourceJobId = entry.SourceJobId,
⇥⇥Region = entry.Region, -- (audit 2026-11-14, round 8: Regions) nil (RegionFirst off) writes no key: records as today
⇥}
end
]==], [==[⇥⇥SourceJobId = entry.SourceJobId,
⇥}
end
]==] },
	{ [==[⇥⇥SourceJobId = if type(entry.SourceJobId) == "string" then entry.SourceJobId else nil,
⇥⇥Region = if isRegion(entry.Region) then entry.Region else nil, -- (audit 2026-11-14, round 8: Regions)
⇥}
]==], [==[⇥⇥SourceJobId = if type(entry.SourceJobId) == "string" then entry.SourceJobId else nil,
⇥}
]==] },
	{ [==[-- (audit 2026-11-14, round 8: Regions) an entry's region bucket: 1-8 capital letters (QueueCore.IsRegion's rule);
-- any other value is dropped, so the entry searches with no region (fits any) and is never trusted further
local function isRegion(value: any): boolean
⇥return type(value) == "string" and #value >= 1 and #value <= 8 and string.match(value, "^%u+$") ~= nil
end

local function parseEntry(value: any): QueueEntry?
]==], [==[local function parseEntry(value: any): QueueEntry?
]==] },
} },
{ "ServerScriptService.Server.Services.QueueService", 290633106, 3091900543, {
	{ [==[⇥maid:Add(PlayerUtil.onPlayerRemoving(function(player: Player)
⇥⇥getCore():RemoveUser(player.UserId)
⇥⇥regions[player.UserId] = nil -- (audit 2026-11-14, round 8: Regions)
⇥end))
⇥-- (audit 2026-11-14, round 8: Regions) RegionFirst: every player's region, looked up in the background
⇥if REGION_FIRST then
⇥⇥maid:Add(Players.PlayerAdded:Connect(function(player: Player)
⇥⇥⇥task.spawn(lookUpRegion, player)
⇥⇥end))
⇥⇥for _, player in Players:GetPlayers() do
⇥⇥⇥task.spawn(lookUpRegion, player)
⇥⇥end
⇥end
end
]==], [==[⇥maid:Add(PlayerUtil.onPlayerRemoving(function(player: Player)
⇥⇥getCore():RemoveUser(player.UserId)
⇥end))
end
]==] },
	{ [==[⇥⇥JobId = Deployment.GetJobId(),
⇥⇥Log = log,
⇥⇥-- (audit 2026-11-14, round 8: Regions) the leader's region on each search while RegionFirst is on (nil = today)
⇥⇥RegionOf = if REGION_FIRST
⇥⇥⇥then function(userId: number): string?
⇥⇥⇥⇥return regions[userId]
⇥⇥⇥end
⇥⇥⇥else nil,
⇥})
]==], [==[⇥⇥JobId = Deployment.GetJobId(),
⇥⇥Log = log,
⇥})
]==] },
	{ [==[local running = false

-- (audit 2026-11-14, round 8: Regions) QueueConfig.Matchmaking.RegionFirst: each player's region bucket, looked up
-- once in the background from their country (LocalizationService) and read by QueueCore.Join through RegionOf (never
-- yields); a player not looked up yet, or whose country is not listed, has none (fits any region). Off (today): no
-- lookup at all.
local REGION_FIRST = QueueConfig.Matchmaking.RegionFirst == true
local regions: { [number]: string } = {}

local function lookUpRegion(player: Player)
⇥local ok, country = pcall(function(): string
⇥⇥return LocalizationService:GetCountryRegionForPlayerAsync(player)
⇥end)
⇥local region = if ok then QueueCore.RegionForCountry(country) else nil
⇥if region ~= nil and player.Parent ~= nil then
⇥⇥regions[player.UserId] = region
⇥end
end
]==], [==[local running = false
]==] },
	{ [==[local LocalizationService = game:GetService("LocalizationService") -- (audit 2026-11-14, round 8: Regions)
local Players = game:GetService("Players")
]==], [==[local Players = game:GetService("Players")
]==] },
} },
{ "ServerScriptService.Server.Services.MatchmakingService.MatchFormer", 2804974217, 2768900372, {
	{ [==[⇥⇥Sides = sides,
⇥}
end

--[[
⇥Forms at most one match from `entries` (oldest first) at server time `now`. Returns nil when no
⇥match can start yet.
⇥(audit 2026-11-14, round 8: Regions) `rules` (nil = today: regions ignored): until the oldest search has waited
⇥rules.WidenAfter s a match takes one region (searches without a region fit any), tried in the order each region's
⇥oldest search queued, so another region still forms while the oldest one waits; from then on any region, as today.
]]
function MatchFormer.Form(playlist: Playlist, entries: { QueueEntry }, now: number, rules: RegionRules?): Plan?
⇥if rules == nil or #entries == 0 then
⇥⇥return formGroup(playlist, entries, now, false, nil)
⇥end
⇥local oldest = math.huge
⇥for _, entry in entries do
⇥⇥oldest = math.min(oldest, entry.EnqueuedAt)
⇥end
⇥if now - oldest + EPSILON >= rules.WidenAfter then
⇥⇥return formGroup(playlist, entries, now, false, nil)
⇥end
⇥local tried: { [string]: boolean } = {}
⇥for index, entry in entries do
⇥⇥local region = regionOf(entry)
⇥⇥local key = region or ""
⇥⇥if not tried[key] and (region ~= nil or index == 1) then
⇥⇥⇥tried[key] = true
⇥⇥⇥local plan = formGroup(playlist, entries, now, true, region)
⇥⇥⇥if plan ~= nil then
⇥⇥⇥⇥return plan
⇥⇥⇥end
⇥⇥end
⇥end
⇥return nil
end
]==], [==[⇥⇥Sides = sides,
⇥}
end
]==] },
	{ [==[⇥⇥total += size
⇥⇥table.insert(selected, entry)
⇥⇥if region ~= nil and groupRegion == nil then
⇥⇥⇥groupRegion = region -- (audit 2026-11-14, round 8: Regions) a group without a region takes its first one
⇥⇥end
]==], [==[⇥⇥total += size
⇥⇥table.insert(selected, entry)
]==] },
	{ [==[⇥for _, entry in entries do
⇥⇥-- (audit 2026-11-14, round 8: Regions) region-first: a search of another region than the group's is left for
⇥⇥-- its own group (an unknown region fits any group)
⇥⇥local region = if regional then regionOf(entry) else nil
⇥⇥if region ~= nil and groupRegion ~= nil and region ~= groupRegion then
⇥⇥⇥continue
⇥⇥end
⇥⇥local size = #entry.UserIds
]==], [==[⇥for _, entry in entries do
⇥⇥local size = #entry.UserIds
]==] },
	{ [==[--[[
⇥Forms at most one match from `entries` (oldest first) at server time `now`. Returns nil when no
⇥match can start yet.
⇥(audit 2026-11-14, round 8: Regions) `regional`: only searches of `groupRegion` (with none: the first region the
⇥group selects) and searches without a region; false = every search, as before. MatchFormer.Form below calls it.
]]
local function formGroup(
⇥playlist: Playlist,
⇥entries: { QueueEntry },
⇥now: number,
⇥regional: boolean,
⇥groupRegion: string?
): Plan?
]==], [==[--[[
⇥Forms at most one match from `entries` (oldest first) at server time `now`. Returns nil when no
⇥match can start yet.
]]
function MatchFormer.Form(playlist: Playlist, entries: { QueueEntry }, now: number): Plan?
]==] },
	{ [==[local EPSILON = 1e-9

-- (audit 2026-11-14, round 8: Regions) a search's region bucket, or nil (unknown: fits any group)
local function regionOf(entry: QueueEntry): string?
⇥local region = entry.Region
⇥return if type(region) == "string" and region ~= "" then region else nil
end
]==], [==[local EPSILON = 1e-9
]==] },
	{ [==[⇥Sides: number?, -- (2026-11-06) sides with a real player: teams with a human (free-for-all: the humans); Form sets it
}

-- (audit 2026-11-14, round 8: Regions) region-first (MatchmakingService passes it while QueueConfig.Matchmaking
-- .RegionFirst is on): WidenAfter = seconds the oldest search waits before any region may join (RegionWidenAfter)
export type RegionRules = { WidenAfter: number }
]==], [==[⇥Sides: number?, -- (2026-11-06) sides with a real player: teams with a human (free-for-all: the humans); Form sets it
}
]==] },
	{ [==[⇥* (audit 2026-11-14, round 8: Regions) Form's optional RegionRules (QueueConfig.Matchmaking.RegionFirst): one
⇥  region at a time (an unknown region fits any) until the oldest search has waited WidenAfter, then any region.
⇥Owner: Chat 21.
]]
]==], [==[⇥Owner: Chat 21.
]]
]==] },
} },
{ "ServerScriptService.Server.Services.MatchmakingService", 2982552905, 674761718, {
	{ [==[⇥⇥-- (audit 2026-11-14, round 8: Regions) region-first: regionRules() (nil while RegionFirst is off)
⇥⇥local plan = if #entries > 0 then MatchFormer.Form(candidate.Playlist, entries, now, regionRules()) else nil
]==], [==[⇥⇥local plan = if #entries > 0 then MatchFormer.Form(candidate.Playlist, entries, now) else nil
]==] },
	{ [==[-- (audit 2026-11-14, round 8: Regions) MatchFormer.Form's region rules: QueueConfig.Matchmaking.RegionFirst (nil = off,
-- today: regions are ignored)
local function regionRules(): MatchFormer.RegionRules?
⇥local settings = QueueConfig.Matchmaking
⇥if settings.RegionFirst ~= true then
⇥⇥return nil
⇥end
⇥return { WidenAfter = settings.RegionWidenAfter }
end

-- One formation pass over every playlist. Returns the number of matches launched.
]==], [==[-- One formation pass over every playlist. Returns the number of matches launched.
]==] },
} },
}
for _, j in jobs do
	local r = H.splice(j[1], j[2], j[4], false)
	local want = "-> " .. tostring(j[3])
	assert(string.sub(r, -#want) == want, "unexpected: " .. r)
end
for _, j in jobs do
	table.insert(out, H.splice(j[1], j[2], j[4], true))
end
table.insert(out, H.write("ServerStorage.Tests.Audit.Server", "RegionFirst.spec", "ModuleScript", [=====[
--!strict
-- (audit-server undo) the fixes this spec pinned were reverted in the push window; kept as a skip (no deletions)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
return function(t: TestKit.Context)
⇥t.skip("RegionFirst.spec: its fixes were reverted (audit-server undo)", function() end)
end
]=====], true))
return table.concat(out, "\n")
