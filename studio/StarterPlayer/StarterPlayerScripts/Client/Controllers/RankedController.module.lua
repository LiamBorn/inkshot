--!strict
--[[
	RankedController — the client's view of ranked play for menus and the HUD. It listens to the
	server's RankedStatus / RankedLeaderboard messages and exposes them; it decides nothing (the
	server re-checks every queue request).

	API (menus: Chat 27, HUD results: Chat 14/14B):
	  Signals   StatusChanged(RankedStatus), ResultReceived(RankedMatchResult),
	            LeaderboardChanged(RankedLeaderboard)
	  :GetStatus() -> RankedStatus?          the owner's rank, season, placements, CanQueue/BlockReason
	  :GetLastResult() -> RankedMatchResult? the latest ranked match outcome (rank change, progress)
	  :GetResultFor(matchId) -> RankedMatchResult?  merge it with MatchResults by MatchId
	  :GetLeaderboard() -> RankedLeaderboard?
	  :GetPenaltyRemaining() -> number        seconds of queue lockout left (counts down locally)
	  :GetPlaylists() -> { Playlist }         ranked playlists (QueueConfig Kind "Ranked")
	  :JoinQueue(queueId) -> (ok, reason?)   RequestJoinQueue for a ranked playlist (QueueStatus follows)
	  :LeaveQueue()                           RequestLeaveQueue
	  :DescribeRank(rank) -> { Name, TierName, DivisionName, Color, Points, Placed }
	  :DescribeReason(reason?) -> string      human text for RankedStatus.BlockReason / result reasons
	  :CreatePanel(options?) -> RankedPanel   a self-contained ranked panel (RankedPanel.luau)
	  :IsEnabled() -> boolean                 (audit 2026-11-13, "Remove Ranked") false while RankedConfig.Enabled is
	                                          false: then nothing listens, GetPlaylists is empty (no ranked panel in
	                                          the menus) and JoinQueue refuses "Disabled"; unset = on, as before
	Studio only: RankedController.DevBridge (BindableFunction) :Invoke("State") -> status summary,
	:Invoke("ShowPanel", visible) mounts the panel in a ScreenGui for screenshots.
	Owner: Chat 22.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local Tiers = require(ReplicatedStorage.Shared.Ranked.Tiers)
local RankedPanel = require(script.RankedPanel)

-- (audit 2026-11-13, Round 4, "Remove Ranked") ranked is on unless RankedConfig.Enabled is false (audit-server's switch)
local function enabled(): boolean
	return (RankedConfig :: any).Enabled ~= false
end

type RankedStatus = NetTypes.RankedStatus
type RankedMatchResult = NetTypes.RankedMatchResult
type RankedLeaderboard = NetTypes.RankedLeaderboard
type Playlist = QueueConfig.Playlist

export type RankDescription = {
	Name: string, -- "Current II", "Leviathan 240", "Unranked"
	TierName: string,
	DivisionName: string, -- "II" ("" for the top tier / unranked)
	Color: Color3,
	Points: number,
	Placed: boolean,
}

local REASON_TEXT: { [string]: string } = {
	[RankedConfig.Reasons.NotLoaded] = "Ranked data is still loading",
	[RankedConfig.Reasons.Penalty] = "Ranked is locked after leaving a ranked match",
	[RankedConfig.Reasons.Level] = string.format("Reach level %d to play ranked", RankedConfig.AntiFarm.MinLevel),
	[RankedConfig.Reasons.Restricted] = "Ranked is unavailable for this account right now",
	[RankedConfig.Reasons.InMatch] = "Already in a ranked match",
	[RankedConfig.Reasons.PartyTooLarge] = "This party is too large for ranked",
	[RankedConfig.Reasons.RankSpread] = "Party ranks are too far apart for ranked",
	[RankedConfig.Reasons.Unavailable] = "Ranked is unavailable",
	Remake = "Match remade: a player left early",
	Error = "Match ended with an error",
	TooShort = "Match was too short",
	BotsPresent = "Bots took part",
	Excluded = "Excluded from rating",
	Aborted = "Match was cancelled",
	ServerShutdown = "Server shut down",
	NoOpponents = "No opponents",
}

local log = Log.new("RankedController")
local maid = Maid.new()

local RankedController = {
	Name = "RankedController",
	Dependencies = {},

	StatusChanged = Signal.new() :: Signal.Signal<RankedStatus>,
	ResultReceived = Signal.new() :: Signal.Signal<RankedMatchResult>,
	LeaderboardChanged = Signal.new() :: Signal.Signal<RankedLeaderboard>,
}

local status: RankedStatus? = nil
local statusAt = 0
local lastResult: RankedMatchResult? = nil
local results: { [string]: RankedMatchResult } = {}
local leaderboard: RankedLeaderboard? = nil
local devPanel: RankedPanel.RankedPanel? = nil

local function onStatus(payload: any)
	if type(payload) ~= "table" or type(payload.Rank) ~= "table" then
		return
	end
	local incoming = payload :: RankedStatus
	status = incoming
	statusAt = os.clock()
	local result = incoming.LastResult
	local isNew = result ~= nil and (lastResult == nil or (lastResult :: RankedMatchResult).MatchId ~= result.MatchId)
	if result ~= nil then
		lastResult = result
		results[result.MatchId] = result
	end
	RankedController.StatusChanged:Fire(incoming)
	if isNew and result ~= nil then
		RankedController.ResultReceived:Fire(result)
	end
end

local function onLeaderboard(payload: any)
	if type(payload) ~= "table" or type(payload.Entries) ~= "table" then
		return
	end
	leaderboard = payload :: RankedLeaderboard
	RankedController.LeaderboardChanged:Fire(payload :: RankedLeaderboard)
end

local function installDevBridge()
	if not RunService:IsStudio() then
		return
	end
	local bridge = Instance.new("BindableFunction")
	bridge.Name = Keys.Instances.DevBridge
	bridge.OnInvoke = function(command: any, arg: any): any
		if command == "Ping" then
			return "pong"
		elseif command == "State" then
			local current = status
			return {
				HasStatus = current ~= nil,
				Loaded = current ~= nil and current.Loaded,
				Rank = if current then Tiers.displayName(current.Rank :: any) else nil,
				Placement = if current then string.format("%d/%d", current.PlacementPlayed, current.PlacementRequired) else nil,
				CanQueue = current ~= nil and current.CanQueue,
				BlockReason = if current then current.BlockReason else nil,
				Penalty = RankedController:GetPenaltyRemaining(),
				Sandbox = current ~= nil and current.Sandbox,
				LastResult = lastResult,
				LeaderboardSize = if leaderboard then #(leaderboard :: RankedLeaderboard).Entries else nil,
			}
		elseif command == "ShowPanel" then
			if devPanel then
				(devPanel :: RankedPanel.RankedPanel):Destroy()
				devPanel = nil
			end
			if arg == true then
				local player = Players.LocalPlayer
				local gui = Instance.new("ScreenGui")
				gui.Name = "RankedPanelPreview"
				gui.ResetOnSpawn = false
				gui.DisplayOrder = 50
				gui.Parent = player:WaitForChild("PlayerGui")
				local options: RankedPanel.Options = {
					Parent = gui :: Instance,
					Position = UDim2.new(0.5, 0, 0.5, 0),
					AnchorPoint = Vector2.new(0.5, 0.5),
				}
				local panel = RankedController:CreatePanel(options)
				local destroyPanel = panel.Destroy
				devPanel = {
					Frame = panel.Frame,
					Refresh = panel.Refresh,
					Destroy = function(self: any)
						destroyPanel(panel)
						gui:Destroy()
					end,
				} :: any
			end
			return devPanel ~= nil
		end
		error("RankedController.DevBridge: unknown command " .. tostring(command), 0)
	end
	bridge.Parent = script
	maid:Add(bridge)
end

function RankedController:Init()
	-- (audit 2026-11-13, Round 4, "Remove Ranked") off: nothing listens (the Studio DevBridge still reports the state)
	if enabled() then
		maid:Add(Net.Client.On("RankedStatus", onStatus))
		maid:Add(Net.Client.On("RankedLeaderboard", onLeaderboard))
	end
	installDevBridge()
end

function RankedController:Start() end

------------------------------------------------------------------------------------------------
-- Public API
------------------------------------------------------------------------------------------------

-- (audit 2026-11-13, Round 4, "Remove Ranked") false while RankedConfig.Enabled is false
function RankedController:IsEnabled(): boolean
	return enabled()
end

function RankedController:GetStatus(): RankedStatus?
	return status
end

function RankedController:GetLastResult(): RankedMatchResult?
	return lastResult
end

function RankedController:GetResultFor(matchId: string): RankedMatchResult?
	return results[matchId]
end

function RankedController:GetLeaderboard(): RankedLeaderboard?
	return leaderboard
end

function RankedController:GetPenaltyRemaining(): number
	local current = status
	if current == nil then
		return 0
	end
	return math.max(0, current.PenaltySeconds - (os.clock() - statusAt))
end

function RankedController:GetPlaylists(): { Playlist }
	local list: { Playlist } = {}
	if not enabled() then
		return list -- (audit 2026-11-13, "Remove Ranked") off: no ranked playlists, so the menus host no ranked panel
	end
	for _, playlist in QueueConfig.Playlists do
		if playlist.Ranked == true and playlist.Queueable and (RunService:IsStudio() or not playlist.StudioOnly) then
			table.insert(list, playlist)
		end
	end
	table.sort(list, function(a: Playlist, b: Playlist): boolean
		return a.Order < b.Order
	end)
	return list
end

-- Sends RequestJoinQueue for a ranked playlist; the server answers with QueueStatus / RankedStatus.
function RankedController:JoinQueue(queueId: string): (boolean, string?)
	if not enabled() then
		return false, "Disabled" -- (audit 2026-11-13, "Remove Ranked") off: no request is sent
	end
	local playlist = QueueConfig.Playlists[queueId]
	if playlist == nil or playlist.Ranked ~= true then
		return false, "UnknownQueue"
	end
	local current = status
	if current ~= nil and not current.CanQueue then
		return false, current.BlockReason
	end
	local ok, err = pcall(function()
		Net.Client.Fire("RequestJoinQueue", { QueueId = queueId })
	end)
	if not ok then
		log:Warn("could not send RequestJoinQueue: %s", tostring(err))
		return false, "SendFailed"
	end
	return true, nil
end

function RankedController:LeaveQueue()
	pcall(function()
		Net.Client.Fire("RequestLeaveQueue", {})
	end)
end

function RankedController:DescribeRank(rank: NetTypes.RankedRank): RankDescription
	local visible = { Tier = rank.Tier, Division = rank.Division, Points = rank.Points }
	local placed = Tiers.isRanked(visible)
	return {
		Name = Tiers.displayName(visible),
		TierName = Tiers.tierName(rank.Tier),
		DivisionName = if placed and not Tiers.isTop(rank.Tier) then Tiers.divisionName(rank.Division) else "",
		Color = Tiers.tierColor(rank.Tier),
		Points = rank.Points,
		Placed = placed,
	}
end

function RankedController:DescribeReason(reason: string?): string
	if reason == nil then
		return ""
	end
	return REASON_TEXT[reason] or reason
end

--[[
	A self-contained ranked panel (Frame, 360 x 470 px by default) that follows this controller.
	options: { Parent, Size, Position, AnchorPoint, LeaderboardRows }. Call :Destroy() when done.
]]
function RankedController:CreatePanel(options: RankedPanel.Options?): RankedPanel.RankedPanel
	return RankedPanel.new(RankedController :: any, options)
end

return RankedController
