--!strict
--[[
	SecurityService — the violation sink for every client->server request, per-player suspicion
	scoring, and the graded response to players who keep sending requests the server rejects.

	Owner: Chat 24 (the minimal reporting API was shipped by Chat 00). Contract:
	Documentation/CONTRACTS.md §SecurityService. Threat model and the audit of every request:
	Documentation/SECURITY.md.

	Rule for callers (unchanged): reject the request FIRST (never apply it), then report. A report
	never punishes by itself; the policy below decides, from the accumulated score.

	Scoring: SuspicionModel with SecurityConfig (weights per category class and severity, decay,
	burst collapse, ping discount, join grace, evidence score). Levels and actions:
		Clean     -
		Watch     logged + telemetry
		Throttle  the player's messages get Actions.Throttle.RateFactor of their rate limits
		Ignore    the player's messages are dropped before their handlers (Actions.Ignore.Allowed pass)
		Kick      Player:Kick(Actions.Kick.Message), live servers only
		          (audit 2026-11-13, round 5: server_meta#41) with Actions.Kick.Record on, each real kick also leaves a
		          small record apart from the profile (the RecordKick effect: Total + the newest RecordCap
		          { At, Category } in the RecordStore DataStore, key = the UserId). No ban: nothing reads it.
	Throttle and Ignore act through the Net admission filter (Net.Server.SetAdmissionFilter, requested
	from the integrator in handoffs/24-security.md; connected as soon as it exists) and through
	:Admit for any caller. In Studio they are computed and logged but not enforced unless a spec
	turns Actions.EnforceInStudio on; the real kick refuses to run in Studio whatever the policy says.

	Public API (CONTRACTS + additive):
		:ReportViolation(player?, category, severity, detail?)
		:GetViolationCount(player, category?): number
		LevelChanged: Signal<(Player, level: string, previous: string, Snapshot)>
		Telemetry: Signal<(eventName: string, data: { [string]: any })>   -- AnalyticsService hook
		:GetSuspicion(player): (score: number, level: string)
		:GetSnapshot(player): Snapshot?
		:Admit(player, messageName): boolean
		:IsEnforcing(): boolean
		:RegisterDebugCommand(name, handler): () -> ()                 -- returns an unregister function
		:SetDebugAuthorizer(fn?)                                       -- (admin panel) fn(player) -> boolean
		:ResetPlayer(player)                                           -- specs / admin tools
		:SetPolicyOverrides(overrides?) / :GetPolicy()                 -- specs / tuning
		:SetEffects(effects?)                                          -- specs: clock, studio, ping, kick, IsAdmin,
		                                                                  RecordKick (audit 2026-11-13, round 5: server_meta#41)
		SecurityService.appendKick(old, entry, cap) -> KickRecord        -- (audit 2026-11-13, round 5: server_meta#41) pure
		:SetReportListener(fn?)                                        -- specs: see every report

	Debug command authoriser (server helper, admin panel 2026-10-08, reference/admin_panel/CONTRACT.md
	§3): AdminService stores a synchronous fn(player) -> boolean with SetDebugAuthorizer. The IsAdmin
	effect asks it (false when none is set, when it errors or when it answers anything but true), and
	DebugCommands authorises (AllowInStudio and IsStudio) or a listed UserId or IsAdmin(player). Specs
	switch it off with SetEffects({ IsAdmin = function() return false end }).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only
local CoreTypes = require(ReplicatedStorage.Shared.Types.Core)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local RateLimiter = require(ReplicatedStorage.Shared.Utilities.RateLimiter)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local DebugCommands = require(script.DebugCommands)
local SuspicionModel = require(script.SuspicionModel)
local RobloxEvents = require(game:GetService("ServerScriptService").Server.Services.AnalyticsService.RobloxEvents) -- (audit 2026-11-13, rules + scale) analytics

type Signal<T...> = CoreTypes.Signal<T...>
type Policy = SuspicionModel.Policy
type Entry = SuspicionModel.Entry
type Model = SuspicionModel.Model

export type Severity = "Info" | "Low" | "Medium" | "High"
export type Snapshot = SuspicionModel.Snapshot

-- (audit 2026-11-13, round 5: server_meta#41) one kick in the record, and the stored record (SecurityService.appendKick)
export type KickEntry = { At: number, Category: string }
export type KickRecord = { Total: number, Kicks: { KickEntry } }

export type Effects = {
	Now: () -> number,
	IsStudio: () -> boolean,
	GetPingMs: (player: Player) -> number?,
	Kick: (player: Player, message: string) -> (),
	IsAdmin: (player: Player) -> boolean,
	RecordKick: (userId: number, entry: KickEntry, storeName: string, cap: number) -> (), -- (audit 2026-11-13, round 5: server_meta#41)
}

export type PlayerSnapshot = Snapshot & {
	PingMs: number?,
	Enforcing: boolean,
}

type PlayerState = {
	Entry: Entry,
	Counts: { [string]: number }, -- lifetime report counts (GetViolationCount; ResetPlayer keeps them)
	Total: number,
	LastLogged: { [string]: number },
	PingMs: number?,
	PingAt: number,
}

local MESSAGE_DEBUG = "DebugCommand"
local REFRESH_INTERVAL = 1 -- seconds between level refreshes of flagged players
local PING_CACHE_SECONDS = 1
local MAX_CATEGORY_LENGTH = 64
local MAX_DETAIL_LENGTH = 200
local TOP_CATEGORIES = 3

local VALID_SEVERITY: { [string]: boolean } = { Info = true, Low = true, Medium = true, High = true }

local log = Log.new("Security")

local SecurityService = {
	Name = "SecurityService",
	Dependencies = {},
	LevelChanged = Signal.new() :: Signal<Player, string, string, Snapshot>,
	Telemetry = Signal.new() :: Signal<string, { [string]: any }>,
}

-- (audit 2026-11-13, round 5: server_meta#41) The stored kick record after one more kick: { Total = kicks ever, Kicks = the
-- newest `cap` of { At, Category }, oldest first }. Rows it can't read are dropped; anything else unreadable starts
-- over. Pure: the record store's UpdateAsync transform, and the spec's.
function SecurityService.appendKick(old: any, entry: KickEntry, cap: number): KickRecord
	local kicks: { KickEntry } = {}
	local total = 0
	if type(old) == "table" then
		local stored = old.Total
		if type(stored) == "number" and stored == stored and stored >= 0 and stored < math.huge then
			total = math.floor(stored)
		end
		if type(old.Kicks) == "table" then
			for _, row in old.Kicks do
				if type(row) == "table" and type(row.At) == "number" and type(row.Category) == "string" then
					table.insert(kicks, { At = row.At, Category = string.sub(row.Category, 1, MAX_CATEGORY_LENGTH) })
				end
			end
		end
	end
	total = math.max(total, #kicks)
	table.insert(kicks, { At = entry.At, Category = string.sub(entry.Category, 1, MAX_CATEGORY_LENGTH) })
	while #kicks > math.max(1, math.floor(cap)) do
		table.remove(kicks, 1)
	end
	return { Total = total + 1, Kicks = kicks }
end

-- The real kick: the one place that can disconnect a player. It refuses to run in Studio, whatever
-- the policy or the effects say, so no test can ever kick the Studio player.
local function realKick(player: Player, message: string)
	if RunService:IsStudio() then
		log:Warn("refused to kick %s in Studio", player.Name)
		return
	end
	RobloxEvents.kick(player, "Security") -- (audit 2026-11-13, rules + scale)
	player:Kick(message)
end

-- (audit 2026-11-13, round 5: server_meta#41) The real kick record: one UpdateAsync on the record store (key = the UserId; the
-- value SecurityService.appendKick's), apart from the profile (a new profile field is a schema version bump for every
-- player). It runs only after a real kick, which never happens in Studio. Three tries; the last error is raised.
-- (audit 2026-11-13, round 5: R5-14) The one switch-gated exception to the one-DataStore rule (Tests/Data/SingleStore): this store is
-- opened here only, lazily, after a real kick while SecurityConfig.Actions.Kick.Record is on (false).
local function realRecordKick(userId: number, entry: KickEntry, storeName: string, cap: number)
	local store = game:GetService("DataStoreService"):GetDataStore(storeName)
	local problem: any = nil
	for attempt = 1, 3 do
		local ok, err = pcall(function()
			store:UpdateAsync(tostring(userId), function(old: any): any
				return SecurityService.appendKick(old, entry, cap)
			end)
		end)
		if ok then
			return
		end
		problem = err
		if attempt < 3 then
			task.wait(2 * attempt)
		end
	end
	error(problem, 0)
end

-- (admin panel) The stored debug command authoriser (SetDebugAuthorizer); nil = nobody.
local debugAuthorizer: ((player: Player) -> boolean)? = nil

local function askAuthorizer(player: Player): boolean
	local authorizer = debugAuthorizer
	if authorizer == nil then
		return false
	end
	local ok, answer = pcall(authorizer, player)
	return ok and answer == true
end

local function defaultEffects(): Effects
	return {
		Now = os.clock,
		IsStudio = function(): boolean
			return RunService:IsStudio()
		end,
		GetPingMs = function(player: Player): number?
			local ok, seconds = pcall(function()
				return (player :: any):GetNetworkPing()
			end)
			if ok and type(seconds) == "number" and seconds == seconds and seconds >= 0 and seconds < math.huge then
				return seconds * 1000
			end
			return nil
		end,
		Kick = realKick,
		IsAdmin = askAuthorizer,
		RecordKick = realRecordKick, -- (audit 2026-11-13, round 5: server_meta#41)
	}
end

local effects: Effects = defaultEffects()
local policy: Policy = SecurityConfig
local model: Model = SuspicionModel.new(policy)

local states: { [Player]: PlayerState } = {}
local departed: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local serverCounts: { [string]: number } = {}
local serverLastLogged: { [string]: number } = {}

-- Level indices and action sets resolved from the policy (refreshed by SetPolicyOverrides).
local throttleLevel = math.huge
local ignoreLevel = math.huge
local kickLevel = math.huge
local throttleExempt: { [string]: boolean } = {}
local ignoreAllowed: { [string]: boolean } = {}
local throttleLimiters: { [string]: RateLimiter.RateLimiter } = {}

local refreshThread: thread? = nil
local reportListener: ((player: Player?, category: string, severity: string, detail: string?) -> ())? = nil
local connections: { RBXScriptConnection } = {}
local debugRegistry: DebugCommands.Registry

-- "Net." .. reason, precomputed so a flood does not build strings per message.
local NET_CATEGORIES: { [string]: string } = {}
for _, reason: string in (Net.Violation :: any) :: { [string]: string } do
	NET_CATEGORIES[reason] = "Net." .. reason
end

local function resolvePolicy()
	throttleLevel = model:LevelIndex("Throttle") or math.huge
	ignoreLevel = model:LevelIndex("Ignore") or math.huge
	kickLevel = model:LevelIndex("Kick") or math.huge
	table.clear(throttleExempt)
	for _, name in policy.Actions.Throttle.Exempt do
		throttleExempt[name] = true
	end
	table.clear(ignoreAllowed)
	for _, name in policy.Actions.Ignore.Allowed do
		ignoreAllowed[name] = true
	end
	table.clear(throttleLimiters)
end
resolvePolicy()

local function describe(player: Player?): string
	if player == nil then
		return "server"
	end
	local ok, text = pcall(function()
		return string.format("%s (%d)", (player :: any).Name, (player :: any).UserId)
	end)
	return if ok then text else tostring(player)
end

local function userIdOf(player: Player): number?
	local ok, userId = pcall(function()
		return (player :: any).UserId
	end)
	return if ok and type(userId) == "number" then userId else nil
end

local function newState(now: number, joined: number): PlayerState
	local entry = model:NewEntry(now)
	entry.Joined = joined
	return { Entry = entry, Counts = {}, Total = 0, LastLogged = {}, PingMs = nil, PingAt = -math.huge }
end

-- The state of a player still in the game (created on first use for players the service did not see
-- join, e.g. spec fakes: those get no join grace). nil for players that left.
local function stateFor(player: Player): PlayerState?
	local state = states[player]
	if state ~= nil then
		return state
	end
	if departed[player] then
		return nil
	end
	if typeof(player) == "Instance" and (player :: Instance).Parent == nil then
		return nil
	end
	local now = effects.Now()
	state = newState(now, now - policy.Lag.JoinGrace)
	states[player] = state
	return state
end

local function pingFor(state: PlayerState, player: Player, now: number): number?
	if now - state.PingAt >= PING_CACHE_SECONDS then
		state.PingAt = now
		local ok, ping = pcall(effects.GetPingMs, player)
		state.PingMs = if ok then ping else nil
	end
	return state.PingMs
end

local function topCategories(snapshot: Snapshot): string
	local parts = table.create(#snapshot.Top)
	for index, item in snapshot.Top do
		if index > TOP_CATEGORIES then
			break
		end
		table.insert(parts, item.Category .. " x" .. item.Count)
	end
	return table.concat(parts, ", ")
end

local function logReport(
	player: Player?,
	lastLogged: { [string]: number },
	count: number,
	category: string,
	severity: string,
	prefix: string?,
	detail: string?,
	state: PlayerState?
)
	local now = os.clock()
	local last = lastLogged[category]
	if last ~= nil and now - last < policy.Logging.Interval then
		return
	end
	lastLogged[category] = now
	local text = detail or ""
	if prefix ~= nil then
		text = prefix .. ": " .. text
	end
	if #text > MAX_DETAIL_LENGTH then
		text = string.sub(text, 1, MAX_DETAIL_LENGTH) .. "..."
	end
	local scoreText = ""
	if state ~= nil then
		scoreText = string.format(" [score %.1f, %s]", state.Entry.Score, model:LevelName(state.Entry.Level))
	end
	if severity == "High" or severity == "Medium" then
		log:Warn("%s %s x%d from %s: %s%s", severity, category, count, describe(player), text, scoreText)
	else
		log:Info("%s %s x%d from %s: %s%s", severity, category, count, describe(player), text, scoreText)
	end
end

local function kick(player: Player, snapshot: Snapshot)
	local studio = effects.IsStudio()
	local allowed = policy.Enabled and policy.Actions.Kick.Enabled and not studio
	SecurityService.Telemetry:Fire("Security.Kick", {
		UserId = userIdOf(player),
		Score = math.floor(snapshot.Score + 0.5),
		Evidence = math.floor(snapshot.Hard + 0.5),
		Top = topCategories(snapshot),
		Simulated = not allowed,
	})
	if not allowed then
		log:Warn(
			"would kick %s (%s): score %.1f, evidence %.1f, top %s",
			describe(player),
			if studio then "Studio never kicks" else "kicks are disabled",
			snapshot.Score,
			snapshot.Hard,
			topCategories(snapshot)
		)
		return
	end
	log:Warn("kicking %s: score %.1f, evidence %.1f, top %s", describe(player), snapshot.Score, snapshot.Hard, topCategories(snapshot))
	local message = policy.Actions.Kick.Message
	task.spawn(function()
		local ok, problem = pcall(function(): any
			effects.Kick(player, message)
			return nil
		end)
		if not ok then
			log:Warn("kick of %s failed: %s", describe(player), tostring(problem))
		end
	end)
	-- (audit 2026-11-13, round 5: server_meta#41) Actions.Kick.Record: a small record of this real kick (time, top category),
	-- kept apart from the profile, in its own task; no ban (nothing reads it to refuse a join)
	local kickPolicy = policy.Actions.Kick
	local userId = userIdOf(player)
	if kickPolicy.Record == true and userId ~= nil then
		local id: number = userId
		local top = snapshot.Top[1]
		local entry: KickEntry = { At = os.time(), Category = if top ~= nil then top.Category else "Unknown" }
		local storeName = kickPolicy.RecordStore or "InkwaveKicks"
		local cap = kickPolicy.RecordCap or 20
		task.spawn(function()
			local ok, problem = pcall(effects.RecordKick, id, entry, storeName, cap)
			if not ok then
				log:Warn("kick record of %s failed: %s", describe(player), tostring(problem))
			end
		end)
	end
end

local function onLevelChanged(player: Player, state: PlayerState, level: number, previous: number)
	local now = effects.Now()
	local snapshot = model:Snapshot(state.Entry, now)
	local name = model:LevelName(level)
	local previousName = model:LevelName(previous)
	local enforcing = SecurityService:IsEnforcing()
	if level > previous then
		log:Warn(
			"%s is now %s (was %s): score %.1f, evidence %.1f, top %s%s",
			describe(player),
			name,
			previousName,
			snapshot.Score,
			snapshot.Hard,
			topCategories(snapshot),
			if level >= throttleLevel and level < kickLevel and not enforcing then " (not enforced here)" else ""
		)
	else
		log:Info("%s is back to %s (was %s): score %.1f", describe(player), name, previousName, snapshot.Score)
	end
	if level < throttleLevel then
		for _, limiter in throttleLimiters do
			limiter:Reset(player)
		end
	end
	SecurityService.LevelChanged:Fire(player, name, previousName, snapshot)
	SecurityService.Telemetry:Fire("Security.LevelChanged", {
		UserId = userIdOf(player),
		Level = name,
		Previous = previousName,
		Score = math.floor(snapshot.Score + 0.5),
		Evidence = math.floor(snapshot.Hard + 0.5),
		Top = topCategories(snapshot),
		Enforced = enforcing,
		PingMs = state.PingMs,
	})
	if level == kickLevel and level > previous then
		kick(player, snapshot)
	end
end

-- The one reporting path (ReportViolation and the Net violation handler). `prefix` is joined to the
-- detail only when a line is actually logged, so floods do not build strings.
local function report(player: Player?, category: any, severity: any, detail: string?, prefix: string?)
	if type(category) ~= "string" or category == "" then
		category = "Unknown"
	elseif #category > MAX_CATEGORY_LENGTH then
		category = string.sub(category, 1, MAX_CATEGORY_LENGTH)
	end
	if type(severity) ~= "string" or not VALID_SEVERITY[severity] then
		severity = "Medium"
	end
	if type(detail) ~= "string" then
		detail = if detail == nil then nil else tostring(detail)
	end
	local listener = reportListener
	if listener ~= nil then
		local text = if prefix ~= nil then prefix .. ": " .. (detail or "") else detail
		local ok, problem = pcall(function(): any
			listener(player, category, severity, text)
			return nil
		end)
		if not ok then
			log:Warn("report listener failed: %s", tostring(problem))
		end
	end

	if player == nil then
		local count = (serverCounts[category] or 0) + 1
		serverCounts[category] = count
		logReport(nil, serverLastLogged, count, category, severity, prefix, detail, nil)
		return
	end

	local state = stateFor(player)
	if state == nil then
		return -- the player already left
	end
	local count = (state.Counts[category] or 0) + 1
	state.Counts[category] = count
	state.Total += 1

	local level, previous = state.Entry.Level, state.Entry.Level
	if policy.Enabled then
		local now = effects.Now()
		local _added, after, before = model:Record(state.Entry, category, severity, now, pingFor(state, player, now))
		level, previous = after, before
	end
	logReport(player, state.LastLogged, count, category, severity, prefix, detail, state)
	if level ~= previous then
		onLevelChanged(player, state, level, previous)
	end
end

local function refreshAll()
	if not policy.Enabled then
		return
	end
	local now = effects.Now()
	for player, state in states do
		if state.Entry.Level > 0 then
			local level, previous = model:Refresh(state.Entry, now)
			if level ~= previous then
				onLevelChanged(player, state, level, previous)
			end
		end
	end
end

local function throttleLimiter(name: string): RateLimiter.RateLimiter?
	local limiter = throttleLimiters[name]
	if limiter ~= nil then
		return limiter
	end
	local definition = Remotes[name]
	local limit = if definition then definition.RateLimit else nil
	if limit == nil then
		return nil
	end
	local factor = policy.Actions.Throttle.RateFactor
	limiter = RateLimiter.new(math.max(1, limit.Burst * factor), math.max(0.01, limit.PerSecond * factor), effects.Now)
	throttleLimiters[name] = limiter
	return limiter
end

local function connectAdmission()
	-- Requested from the integrator (handoffs/24-security.md): Net.Server.SetAdmissionFilter(fn) runs
	-- fn(player, name) after validation and drops the message silently when it returns false.
	local setFilter = (Net.Server :: any).SetAdmissionFilter
	if type(setFilter) == "function" then
		setFilter(function(player: Player, name: string): boolean
			return SecurityService:Admit(player, name)
		end)
	else
		log:Info("Net has no admission filter yet: Throttle / Ignore levels are computed and logged only")
	end
end

local function onDebugCommand(player: Player, payload: any)
	local accepted, reason = debugRegistry:Handle(player, payload)
	if accepted then
		log:Info("debug command %s from %s", payload.Command, describe(player))
	elseif reason == "NotAuthorized" then
		report(player, "Security.DebugCommand", "High", "not authorised: " .. payload.Command, nil)
	else
		log:Info("unknown debug command %q from %s", payload.Command, describe(player))
	end
end

function SecurityService:Init()
	debugRegistry = DebugCommands.new({
		IsStudio = function(): boolean
			return effects.IsStudio()
		end,
		AllowInStudio = SecurityConfig.DebugCommands.AllowInStudio,
		AdminUserIds = SecurityConfig.DebugCommands.AdminUserIds,
		IsAdmin = function(player: Player): boolean
			return effects.IsAdmin(player)
		end,
	})

	-- Every client message the Net layer drops is reported as "Net.<Reason>" (Net.Violation).
	Net.Server.SetViolationHandler(function(player: Player, name: string, reason: string, detail: string?)
		report(player, NET_CATEGORIES[reason] or ("Net." .. tostring(reason)), Net.ViolationSeverity[reason] or "Medium", detail or reason, name)
	end)
	Net.Server.SetValidator(MESSAGE_DEBUG, DebugCommands.validateRequest)
	Net.Server.On(MESSAGE_DEBUG, onDebugCommand)
	connectAdmission()

	table.insert(connections, Players.PlayerAdded:Connect(function(player: Player)
		departed[player] = nil
		if states[player] == nil then
			local now = effects.Now()
			states[player] = newState(now, now)
		end
	end))
	for _, player in Players:GetPlayers() do
		if states[player] == nil then
			local now = effects.Now()
			states[player] = newState(now, now)
		end
	end
	table.insert(connections, Players.PlayerRemoving:Connect(function(player: Player)
		departed[player] = true
		states[player] = nil
		for _, limiter in throttleLimiters do
			limiter:Reset(player)
		end
	end))
end

function SecurityService:Start()
	refreshThread = task.spawn(function()
		while true do
			task.wait(REFRESH_INTERVAL)
			local ok, problem = pcall(function(): any
				refreshAll()
				return nil
			end)
			if not ok then
				log:Warn("level refresh failed: %s", tostring(problem))
			end
		end
	end)
end

function SecurityService:Stop()
	if refreshThread ~= nil then
		task.cancel(refreshThread)
		refreshThread = nil
	end
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
end

--[[
	Records a rejected or suspicious request. `player` may be nil for server-side anomalies (bots,
	server checks). `category` is a short stable id such as "Net.RateLimit", "Weapon.FireRate",
	"Movement.Speed" (SecurityConfig classifies it). Never raises.
]]
function SecurityService:ReportViolation(player: Player?, category: string, severity: Severity, detail: string?)
	report(player, category, severity, detail, nil)
end

-- Number of reports for a player (lifetime in this server), optionally for one category.
function SecurityService:GetViolationCount(player: Player, category: string?): number
	local state = states[player]
	if state == nil then
		return 0
	end
	if category == nil then
		return state.Total
	end
	return state.Counts[category] or 0
end

-- Current (decayed) suspicion score and level name ("Clean", "Watch", "Throttle", "Ignore", "Kick").
function SecurityService:GetSuspicion(player: Player): (number, string)
	local state = states[player]
	if state == nil then
		return 0, "Clean"
	end
	model:Decay(state.Entry, effects.Now())
	return state.Entry.Score, model:LevelName(state.Entry.Level)
end

function SecurityService:GetSnapshot(player: Player): PlayerSnapshot?
	local state = states[player]
	if state == nil then
		return nil
	end
	local snapshot: any = model:Snapshot(state.Entry, effects.Now())
	snapshot.PingMs = state.PingMs
	snapshot.Enforcing = SecurityService:IsEnforcing()
	return snapshot :: PlayerSnapshot
end

-- True when Throttle / Ignore are applied on this server (always on live servers; Studio only with
-- Actions.EnforceInStudio).
function SecurityService:IsEnforcing(): boolean
	return policy.Enabled and (policy.Actions.EnforceInStudio or not effects.IsStudio())
end

--[[
	Whether a message from `player` may reach its handler under the player's current level. Cheap
	for clean players (one table lookup). Used by the Net admission filter.
]]
function SecurityService:Admit(player: Player, messageName: string): boolean
	local state = states[player]
	if state == nil then
		return true
	end
	local level = state.Entry.Level
	if level < throttleLevel or not SecurityService:IsEnforcing() then
		return true
	end
	if level >= ignoreLevel then
		return ignoreAllowed[messageName] == true
	end
	if throttleExempt[messageName] then
		return true
	end
	local limiter = throttleLimiter(messageName)
	return limiter == nil or limiter:Consume(player)
end

--[[
	Registers a DebugCommand handler (Studio, or allow-listed admins on live servers). The handler
	runs in its own thread with (player, args). Returns a function that unregisters it.
]]
function SecurityService:RegisterDebugCommand(name: string, handler: (player: Player, args: { any }) -> ()): () -> ()
	if debugRegistry == nil then
		error("SecurityService:RegisterDebugCommand: call it after SecurityService:Init", 2)
	end
	return debugRegistry:Register(name, handler)
end

--[[
	(Admin panel 2026-10-08, CONTRACT §3) Stores the synchronous authoriser the IsAdmin effect asks:
	fn(player) -> boolean, true = may send debug commands on any server. nil clears it (nobody).
	It must not yield; an error denies.
]]
function SecurityService:SetDebugAuthorizer(authorizer: ((player: Player) -> boolean)?)
	if authorizer ~= nil and type(authorizer) ~= "function" then
		error("SecurityService:SetDebugAuthorizer: authorizer must be a function or nil (got " .. typeof(authorizer) .. ")", 2)
	end
	debugAuthorizer = authorizer
end

-- Clears a player's score, level and incidents (lifetime counts are kept). Specs and admin tools.
function SecurityService:ResetPlayer(player: Player)
	local state = states[player]
	if state == nil then
		return
	end
	model:Reset(state.Entry, effects.Now())
	table.clear(state.LastLogged)
	for _, limiter in throttleLimiters do
		limiter:Reset(player)
	end
end

-- Merges `overrides` onto SecurityConfig (nil restores it). Scores and levels are kept.
function SecurityService:SetPolicyOverrides(overrides: { [string]: any }?)
	local merged = SuspicionModel.mergePolicy(SecurityConfig, overrides)
	local newModel = SuspicionModel.new(merged)
	policy = merged
	model = newModel
	resolvePolicy()
end

function SecurityService:GetPolicy(): Policy
	return policy
end

-- Specs and diagnostics: fn(player?, category, severity, detail?) runs for every report (nil clears).
function SecurityService:SetReportListener(listener: ((player: Player?, category: string, severity: string, detail: string?) -> ())?)
	reportListener = listener
end

-- Replaces some effects (clock, studio check, ping, kick) for specs; nil restores the defaults.
function SecurityService:SetEffects(overrides: { [string]: any }?)
	local base = defaultEffects()
	if overrides ~= nil then
		for key, value in overrides do
			if (base :: any)[key] == nil then
				error("SecurityService:SetEffects: unknown effect " .. tostring(key), 2)
			end
			(base :: any)[key] = value
		end
	end
	effects = base
	table.clear(throttleLimiters) -- their clock may have changed
end

return SecurityService
