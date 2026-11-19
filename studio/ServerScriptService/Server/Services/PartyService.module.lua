--!strict
--[[
	PartyService — parties: create / invite / accept / decline / leave / kick / promote, leader
	rules, max size, ready state, invite expiry, disconnect cleanup and reconnect grace.

	The rules live in PartyCore (pure, specced); this unit wires one PartyCore to the network
	(RequestPartyAction, RequestSetReady -> PartyUpdated through Net with Schema validators), to
	Players (join/leave) and to SecurityService (every rejected client request is reported).
	RequestSetReady is shared with custom lobbies: MatchmakingService installs a ready interceptor
	that claims the request when the player is in a lobby.
	(2026-11-08, PartyUI round 2; reference/party_ui/build/r2/CONTRACT.md) D18: invites honour the target's Settings.PartyInvites;
	D19 / D9: what a player arrived with (a friend's Roblox invite, a party's trip back from a match) seats them in that party.

	SocialKit/ holds the helpers shared by the three social services (Chat 21 owns all three):
	NetPort (the Net adapter), SocialSchemas (validators), Validate, MockMemoryStore, Deployment.
	Owner: Chat 21. Public API: Documentation/CONTRACTS.md §PartyService (+ additive methods here).
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local PlayerUtil = require(ReplicatedStorage.Shared.Utilities.PlayerUtil)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local SecurityService = require(script.Parent.SecurityService)
local Deployment = require(script.SocialKit.Deployment)
local NetPort = require(script.SocialKit.NetPort)
local PartyTrips = require(script.SocialKit.PartyTrips)
local SocialSchemas = require(script.SocialKit.SocialSchemas)
local PartyCore = require(script.PartyCore)

export type PartyView = PartyCore.PartyView
-- Returns true when it consumed the ready request (the player is in a custom lobby).
export type ReadyInterceptor = (player: Player, ready: boolean) -> boolean

local PartyService = {
	Name = "PartyService",
	Dependencies = { "SecurityService" },

	-- Fired with the party id after any membership, leader or ready change (also on disband).
	PartyChanged = Signal.new() :: Signal.Signal<string>,
}

local log = Log.new("PartyService")
local maid = Maid.new()
local core: PartyCore.PartyCore? = nil
local readyInterceptor: ReadyInterceptor? = nil
local running = false

local function getCore(): PartyCore.PartyCore
	local current = core
	if current == nil then
		error("PartyService is not initialised (Init has not run)", 3)
	end
	return current
end

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

local function assertPlayer(player: any, method: string)
	if typeof(player) ~= "Instance" or not (player :: Instance):IsA("Player") then
		error(string.format("PartyService:%s: player must be a Player", method), 3)
	end
end

local function handleReady(player: Player, payload: any)
	local ready = PartyCore.ParseReady(payload)
	local interceptor = readyInterceptor
	if ready ~= nil and interceptor ~= nil then
		local ok, consumed = pcall(interceptor, player, ready)
		if not ok then
			log:Warn("ready interceptor failed: %s", tostring(consumed))
		elseif consumed then
			return
		end
	end
	getCore():HandleReady(player, payload)
end

-- (2026-11-08, PartyUI D18) DataService, required on first use so PartyService still boots without it (Dependencies stay
-- SecurityService only); nil = not available.
local dataService: any = nil

-- (audit 2026-11-13, Lows: server_match#52) still not loaded after PROFILE_WAIT: refused (fail closed; was Everyone)
local PROFILE_WAIT = 10 -- s a friend's arrival waits for their profile
local PROFILE_POLL = 0.2

local function getDataService(): any
	if dataService == nil then
		local ok, loaded = pcall(function(): any
			return require(script.Parent.DataService)
		end)
		if ok then
			dataService = loaded
		end
	end
	return dataService
end

-- A player's Settings.PartyInvites; nil = "Everyone" (DataService not running). (audit 2026-11-13, Lows:
-- server_match#52) A profile not loaded yet (or unreadable) answers PartyCore.PrivacyNotLoaded: fail closed, their
-- invites are refused until it is in.
local function invitePrivacyOf(userId: number): string?
	local target = Players:GetPlayerByUserId(userId)
	local data = getDataService()
	if target == nil or data == nil then
		return nil
	end
	local ok, view = pcall(data.GetView, data, target)
	if not ok or type(view) ~= "table" then
		return PartyCore.PrivacyNotLoaded -- (audit 2026-11-13, Lows: server_match#52) was nil (= Everyone)
	end
	if type(view.Settings) ~= "table" then
		return nil
	end
	return view.Settings.PartyInvites
end

-- A profile that isn't loaded is refused (audit 2026-11-13, Lows: server_match#52; it counted as Everyone), so a friend's
-- arrival waits for theirs before their privacy is judged.
local function waitForProfile(player: Player)
	local data = getDataService()
	if data == nil then
		return
	end
	local deadline = os.clock() + PROFILE_WAIT
	while player.Parent == Players and os.clock() < deadline do
		local ok, loaded = pcall(data.IsLoaded, data, player)
		if not ok or loaded then
			return
		end
		task.wait(PROFILE_POLL)
	end
end

-- (2026-11-08, PartyUI D9 + D19) what PartyCore:Arrive needs. Studio has no real trips (the Studio trip stays in this server),
-- so only a live server reads a trip record.
local arrivalOptions: PartyCore.ArriveOptions = {
	DecodeJson = function(text: string): any
		return HttpService:JSONDecode(text)
	end,
	ReadTrip = if RunService:IsStudio()
		then nil
		else function(id: string): PartyTrips.Trip?
			return PartyTrips.read(Deployment.GetMemoryStore(), id)
		end,
	Wait = function(seconds: number)
		task.wait(seconds)
	end,
	WaitForProfile = waitForProfile,
}

-- What a joining player came with. Its own thread: reading a trip record and waiting for the leader both yield.
local function handleArrival(player: Player)
	local ok, joinData = pcall(function(): any
		return player:GetJoinData()
	end)
	if not ok then
		return
	end
	local seated, reason = getCore():Arrive(player, joinData, arrivalOptions)
	if seated ~= nil or reason ~= nil then
		log:Info("arrival: seated by %s, reason %s", tostring(seated), tostring(reason))
	end
end

function PartyService:Init()
	local net = NetPort.live(log)
	-- (2026-11-08, PartyUI D18) friendship answers, remembered FriendsCacheTtl s (an error counts as not friends)
	local friends = PartyCore.friendsCache(function(a: number, b: number): boolean
		local inviter = Players:GetPlayerByUserId(a)
		if inviter == nil then
			return false
		end
		return inviter:IsFriendsWithAsync(b) -- (audit 2026-11-13, Lows: server_match#24) the current name of the call
	end, serverNow, QueueConfig.Party.FriendsCacheTtl)
	core = PartyCore.new({
		Config = QueueConfig.Party,
		Now = serverNow,
		FindPlayer = function(userId: number): Player?
			return Players:GetPlayerByUserId(userId)
		end,
		Publish = function(player: Player, payload)
			net:Fire("PartyUpdated", player, payload)
		end,
		Report = function(player: Player?, category: string, severity, detail: string?)
			SecurityService:ReportViolation(player, category, severity, detail)
		end,
		Changed = function(partyId: string)
			PartyService.PartyChanged:Fire(partyId)
		end,
		NewId = function(): string
			return HttpService:GenerateGUID(false)
		end,
		Log = log,
		InvitePrivacy = invitePrivacyOf,
		AreFriends = friends.Ask,
	})

	maid:Add(net:On("RequestPartyAction", function(player: Player, payload: any)
		-- (2026-11-17, Party Invite D9) a client's platform for the party screen's device icons: cosmetic and self-reported,
		-- so it only sets the Player attribute "Device" (PC / Console / Mobile; the schema already checked the value)
		if type(payload) == "table" and payload.Action == "Device" then
			local device = payload.Device
			if device == "PC" or device == "Console" or device == "Mobile" then
				player:SetAttribute("Device", device)
			end
			return
		end
		getCore():HandleAction(player, payload)
	end, SocialSchemas.PartyAction))
	maid:Add(net:On("RequestSetReady", handleReady, SocialSchemas.SetReady))

	maid:Add(PlayerUtil.onPlayerAdded(function(player: Player)
		getCore():RestorePlayer(player)
		task.spawn(function()
			local ok, err = xpcall(handleArrival, debug.traceback, player)
			if not ok then
				log:Warn("arrival failed: %s", tostring(err))
			end
		end)
	end))
	maid:Add(PlayerUtil.onPlayerRemoving(function(player: Player)
		getCore():RemovePlayer(player)
		friends.Forget(player.UserId)
	end))
end

function PartyService:Start()
	running = true
	maid:Add(task.spawn(function()
		while true do
			task.wait(QueueConfig.Party.SweepInterval)
			local ok, err = xpcall(function()
				getCore():Sweep()
			end, debug.traceback)
			if not ok then
				log:Warn("sweep failed: %s", tostring(err))
			end
		end
	end))
end

function PartyService:Stop()
	running = false
	maid:Cleanup()
end

------------------------------------------------------------------------------------------------
-- Contract API (CONTRACTS.md §PartyService)
------------------------------------------------------------------------------------------------

function PartyService:GetParty(player: Player): PartyView?
	assertPlayer(player, "GetParty")
	return getCore():GetParty(player)
end

------------------------------------------------------------------------------------------------
-- Additive API (server scripts, QueueService, MatchmakingService, dev tools). Each action returns
-- (ok, reason); reasons are the stable strings listed in PartyCore.
------------------------------------------------------------------------------------------------

function PartyService:CreateParty(player: Player): (boolean, string?)
	assertPlayer(player, "CreateParty")
	return getCore():Create(player)
end

function PartyService:Invite(player: Player, targetUserId: number): (boolean, string?)
	assertPlayer(player, "Invite")
	return getCore():Invite(player, targetUserId)
end

function PartyService:AcceptInvite(player: Player, partyId: string?, fromUserId: number?): (boolean, string?)
	assertPlayer(player, "AcceptInvite")
	return getCore():Accept(player, partyId, fromUserId)
end

function PartyService:DeclineInvite(player: Player, partyId: string?, fromUserId: number?): (boolean, string?)
	assertPlayer(player, "DeclineInvite")
	return getCore():Decline(player, partyId, fromUserId)
end

function PartyService:LeaveParty(player: Player): (boolean, string?)
	assertPlayer(player, "LeaveParty")
	return getCore():Leave(player)
end

function PartyService:Kick(player: Player, targetUserId: number): (boolean, string?)
	assertPlayer(player, "Kick")
	return getCore():Kick(player, targetUserId)
end

function PartyService:Promote(player: Player, targetUserId: number): (boolean, string?)
	assertPlayer(player, "Promote")
	return getCore():Promote(player, targetUserId)
end

function PartyService:SetReady(player: Player, ready: boolean): (boolean, string?)
	assertPlayer(player, "SetReady")
	return getCore():SetReady(player, ready)
end

function PartyService:GetPartyIdOf(userId: number): string?
	return getCore():GetPartyIdOf(userId)
end

function PartyService:GetLeaderUserId(partyId: string): number?
	return getCore():GetLeaderUserId(partyId)
end

function PartyService:GetMemberUserIds(partyId: string): { number }?
	return getCore():GetMemberUserIds(partyId)
end

function PartyService:GetMemberPlayers(partyId: string): { Player }
	return getCore():GetMemberPlayers(partyId)
end

function PartyService:AreAllReady(partyId: string): boolean
	return getCore():AreAllReady(partyId)
end

function PartyService:ResetReady(partyId: string)
	getCore():ResetReady(partyId)
end

--[[
	Installs the RequestSetReady interceptor (MatchmakingService: custom lobby ready state).
	Pass nil to remove it.
]]
function PartyService:SetReadyInterceptor(interceptor: ReadyInterceptor?)
	readyInterceptor = interceptor
end

-- The live PartyCore (read-mostly: diagnostics, integration specs).
function PartyService:GetCore(): PartyCore.PartyCore
	return getCore()
end

-- True between Start and Stop (integration specs use it to detect the live instance).
function PartyService:IsRunning(): boolean
	return running
end

return PartyService
