--!strict
--[[
	QueueService — queue membership per playlist (Quick Play modes, Duels; later Ranked).

	Rules live in QueueCore (pure, specced). This unit wires it to the network (RequestJoinQueue /
	RequestLeaveQueue with Schema validators -> QueueStatus), to PartyService.PartyChanged (a changed
	party's search is cancelled) and to Players (disconnect cleanup), and chooses the QueuePool
	matchmaking reads: LocalQueuePool in phase 1 (single place), MemoryStoreQueuePool in phase 2
	(shared by all lobby servers; MockMemoryStore in Studio). MatchmakingService installs the
	eligibility check (custom lobby / running match), the playlist availability check and the wait
	estimator.
	Owner: Chat 21. Public API: Documentation/CONTRACTS.md §QueueService (+ additive methods here).
]]

local LocalizationService = game:GetService("LocalizationService") -- (audit 2026-11-14, round 8: Regions)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local PlayerUtil = require(ReplicatedStorage.Shared.Utilities.PlayerUtil)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local PartyService = require(script.Parent.PartyService)
local SecurityService = require(script.Parent.SecurityService)
local Deployment = require(script.Parent.PartyService.SocialKit.Deployment)
local NetPort = require(script.Parent.PartyService.SocialKit.NetPort)
local SocialSchemas = require(script.Parent.PartyService.SocialKit.SocialSchemas)
local LocalQueuePool = require(script.LocalQueuePool)
local MemoryStoreQueuePool = require(script.MemoryStoreQueuePool)
local QueueCore = require(script.QueueCore)
local QueueTypes = require(script.QueueTypes)
local RobloxEvents = require(game:GetService("ServerScriptService").Server.Services.AnalyticsService.RobloxEvents) -- (audit 2026-11-13, rules + scale) analytics

export type QueueEntry = QueueTypes.QueueEntry
export type QueuePool = QueueTypes.QueuePool
export type Eligibility = QueueCore.Eligibility
export type JoinFilter = QueueCore.JoinFilter
export type WaitEstimator = QueueCore.WaitEstimator
export type FoundInfo = QueueCore.FoundInfo
export type JoinOptions = QueueCore.JoinOptions

local QueueService = {
	Name = "QueueService",
	Dependencies = { "PartyService", "MatchService", "SecurityService" },

	-- Fired with the playlist id whenever a search starts, ends or is matched.
	QueueChanged = Signal.new() :: Signal.Signal<string>,
}

local log = Log.new("QueueService")
local maid = Maid.new()
local core: QueueCore.QueueCore? = nil
local pool: QueuePool? = nil
local running = false

-- (audit 2026-11-14, round 8: Regions) QueueConfig.Matchmaking.RegionFirst: each player's region bucket, looked up
-- once in the background from their country (LocalizationService) and read by QueueCore.Join through RegionOf (never
-- yields); a player not looked up yet, or whose country is not listed, has none (fits any region). Off (today): no
-- lookup at all.
local REGION_FIRST = QueueConfig.Matchmaking.RegionFirst == true
local regions: { [number]: string } = {}

local function lookUpRegion(player: Player)
	local ok, country = pcall(function(): string
		return LocalizationService:GetCountryRegionForPlayerAsync(player)
	end)
	local region = if ok then QueueCore.RegionForCountry(country) else nil
	if region ~= nil and player.Parent ~= nil then
		regions[player.UserId] = region
	end
end

local function getCore(): QueueCore.QueueCore
	local current = core
	if current == nil then
		error("QueueService is not initialised (Init has not run)", 3)
	end
	return current
end

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

local function assertPlayer(player: any, method: string)
	if typeof(player) ~= "Instance" or not (player :: Instance):IsA("Player") then
		error(string.format("QueueService:%s: player must be a Player", method), 3)
	end
end

local function createPool(): QueuePool
	if not Deployment.IsLobbyAndMatch() then
		return LocalQueuePool.new()
	end
	local settings = QueueConfig.Matchmaking
	return MemoryStoreQueuePool.new({
		Store = Deployment.GetMemoryStore(),
		JobId = Deployment.GetJobId(),
		Now = serverNow,
		EntryTtl = QueueConfig.Queue.EntryTtl,
		LeaseDuration = settings.LeaseDuration,
		TicketTtl = settings.TicketTtl,
		Log = log,
	})
end

function QueueService:Init()
	local net = NetPort.live(log)
	local createdPool = createPool()
	pool = createdPool
	core = QueueCore.new({
		Now = serverNow,
		FindPlayer = function(userId: number): Player?
			return Players:GetPlayerByUserId(userId)
		end,
		Publish = function(player: Player, status)
			net:Fire("QueueStatus", player, status)
		end,
		Parties = {
			GetPartyIdOf = function(userId: number): string?
				return PartyService:GetPartyIdOf(userId)
			end,
			GetLeaderUserId = function(partyId: string): number?
				return PartyService:GetLeaderUserId(partyId)
			end,
			GetMemberUserIds = function(partyId: string): { number }?
				return PartyService:GetMemberUserIds(partyId)
			end,
			AreAllReady = function(partyId: string): boolean
				return PartyService:AreAllReady(partyId)
			end,
		},
		Pool = createdPool,
		Spawn = function(fn: () -> ())
			task.spawn(fn)
		end,
		Report = function(player: Player?, category: string, severity, detail: string?)
			SecurityService:ReportViolation(player, category, severity, detail)
		end,
		Changed = function(queueId: string)
			QueueService.QueueChanged:Fire(queueId)
		end,
		JobId = Deployment.GetJobId(),
		Log = log,
		-- (audit 2026-11-14, round 8: Regions) the leader's region on each search while RegionFirst is on (nil = today)
		RegionOf = if REGION_FIRST
			then function(userId: number): string?
				return regions[userId]
			end
			else nil,
	})

	maid:Add(net:On("RequestJoinQueue", function(player: Player, payload: any)
		getCore():HandleJoin(player, payload)
	end, SocialSchemas.JoinQueue))
	maid:Add(net:On("RequestLeaveQueue", function(player: Player, payload: any)
		getCore():HandleLeave(player, payload)
	end, SocialSchemas.LeaveQueue))

	maid:Add(PartyService.PartyChanged:Connect(function(partyId: string)
		getCore():OnPartyChanged(partyId)
	end))
	maid:Add(PlayerUtil.onPlayerRemoving(function(player: Player)
		getCore():RemoveUser(player.UserId)
		regions[player.UserId] = nil -- (audit 2026-11-14, round 8: Regions)
	end))
	-- (audit 2026-11-14, round 8: Regions) RegionFirst: every player's region, looked up in the background
	if REGION_FIRST then
		maid:Add(Players.PlayerAdded:Connect(function(player: Player)
			task.spawn(lookUpRegion, player)
		end))
		for _, player in Players:GetPlayers() do
			task.spawn(lookUpRegion, player)
		end
	end
end

function QueueService:Start()
	running = true
	maid:Add(task.spawn(function()
		while true do
			task.wait(QueueConfig.Matchmaking.TickInterval)
			local ok, err = xpcall(function()
				getCore():Sweep()
			end, debug.traceback)
			if not ok then
				log:Warn("sweep failed: %s", tostring(err))
			end
		end
	end))
end

function QueueService:Stop()
	running = false
	maid:Cleanup()
end

------------------------------------------------------------------------------------------------
-- Contract API (CONTRACTS.md §QueueService)
------------------------------------------------------------------------------------------------

-- Queues the player, or their whole party when they lead one. Returns (ok, reason).
function QueueService:Join(player: Player, queueId: string): (boolean, string?)
	assertPlayer(player, "Join")
	return getCore():Join(player, queueId)
end

-- Cancels the player's (party's) search. No-op when not searching. (matchmaking 2026-10-20) `reason` is the
-- QueueStatus.Reason the members see (default "Left"; MatchmakingService: "Deployed", "TeleportFailed" requeues).
function QueueService:Leave(player: Player, reason: string?)
	assertPlayer(player, "Leave")
	getCore():Leave(player, reason)
end

------------------------------------------------------------------------------------------------
-- Additive API (MatchmakingService, UI helpers, specs)
------------------------------------------------------------------------------------------------

function QueueService:GetPlaylist(queueId: string): QueueConfig.Playlist?
	return QueueConfig.Playlists[queueId]
end

function QueueService:GetEntryOf(userId: number): QueueEntry?
	return getCore():GetEntryOf(userId)
end

function QueueService:GetEntries(queueId: string): { QueueEntry }
	return getCore():GetEntries(queueId)
end

function QueueService:IsSearching(userId: number): boolean
	return getCore():IsSearching(userId)
end

function QueueService:CountHumans(queueId: string): number
	return getCore():CountHumans(queueId)
end

-- The pool matchmaking forms matches from (LocalQueuePool or MemoryStoreQueuePool).
function QueueService:GetPool(): QueuePool
	local current = pool
	if current == nil then
		error("QueueService is not initialised (Init has not run)", 2)
	end
	return current
end

-- Matched entries stop searching; their players see Found / Joining.
function QueueService:MarkFound(entryIds: { string }, info: FoundInfo): { QueueEntry }
	local found = getCore():MarkFound(entryIds, info)
	RobloxEvents.queueFound(found, serverNow()) -- (audit 2026-11-13, rules + scale) queue time, once per search
	return found
end

-- (matchmaking 2026-10-20) The teleport is called now: "Joining" for `hold` s ("TeleportRetry" on a retry).
function QueueService:SetJoining(userIds: { number }, hold: number, reason: string?)
	getCore():SetJoining(userIds, hold, reason)
end

-- (matchmaking 2026-10-20) A failed teleport: back to searching with the original search start and `reason`.
function QueueService:Requeue(player: Player, queueId: string, enqueuedAt: number?, reason: string?): (boolean, string?)
	assertPlayer(player, "Requeue")
	return getCore():Join(player, queueId, { EnqueuedAt = enqueuedAt, Reason = reason })
end

-- (matchmaking 2026-10-20) The player's found record ({ QueueId, State, EnqueuedAt? }) or nil.
function QueueService:GetFound(userId: number): { QueueId: string, State: string, EnqueuedAt: number? }?
	return getCore():GetFound(userId)
end

-- (matchmaking 2026-10-20) Ends a found record now: Idle with `reason`.
function QueueService:ClearFound(userId: number, reason: string?)
	getCore():ClearFound(userId, reason)
end

function QueueService:SetEligibilityCheck(check: Eligibility?)
	getCore():SetEligibility(check)
end

--[[
	(Chat 28, additive) Playlist-aware check of the whole search group before a search starts:
	filter(player, playlist, userIds) -> (ok, reason?). RankedService refuses ranked searches here, so
	a refused search never starts and then cancels (QueueStatus.Reason carries the refusal).
]]
function QueueService:SetJoinFilter(filter: JoinFilter?)
	getCore():SetJoinFilter(filter)
end

function QueueService:SetWaitEstimator(estimator: WaitEstimator?)
	getCore():SetWaitEstimator(estimator)
end

function QueueService:SetPlaylistAvailability(check: ((playlist: QueueConfig.Playlist) -> (boolean, string?))?)
	getCore():SetPlaylistAvailability(check)
end

function QueueService:GetStatus(userId: number)
	return getCore():BuildStatus(userId)
end

function QueueService:GetCore(): QueueCore.QueueCore
	return getCore()
end

function QueueService:IsRunning(): boolean
	return running
end

return QueueService
