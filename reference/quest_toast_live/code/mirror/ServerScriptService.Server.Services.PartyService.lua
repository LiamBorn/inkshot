--!strict
--[[
	PartyService — parties: create / invite / accept / decline / leave / kick / promote, leader
	rules, max size, ready state, invite expiry, disconnect cleanup and reconnect grace.

	The rules live in PartyCore (pure, specced); this unit wires one PartyCore to the network
	(RequestPartyAction, RequestSetReady -> PartyUpdated through Net with Schema validators), to
	Players (join/leave) and to SecurityService (every rejected client request is reported).
	RequestSetReady is shared with custom lobbies: MatchmakingService installs a ready interceptor
	that claims the request when the player is in a lobby.

	SocialKit/ holds the helpers shared by the three social services (Chat 21 owns all three):
	NetPort (the Net adapter), SocialSchemas (validators), Validate, MockMemoryStore, Deployment.
	Owner: Chat 21. Public API: Documentation/CONTRACTS.md §PartyService (+ additive methods here).
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local PlayerUtil = require(ReplicatedStorage.Shared.Utilities.PlayerUtil)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local SecurityService = require(script.Parent.SecurityService)
local NetPort = require(script.SocialKit.NetPort)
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

function PartyService:Init()
	local net = NetPort.live(log)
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
	})

	maid:Add(net:On("RequestPartyAction", function(player: Player, payload: any)
		getCore():HandleAction(player, payload)
	end, SocialSchemas.PartyAction))
	maid:Add(net:On("RequestSetReady", handleReady, SocialSchemas.SetReady))

	maid:Add(PlayerUtil.onPlayerAdded(function(player: Player)
		getCore():RestorePlayer(player)
	end))
	maid:Add(PlayerUtil.onPlayerRemoving(function(player: Player)
		getCore():RemovePlayer(player)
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
