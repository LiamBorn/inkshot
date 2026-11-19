--!strict
--[[
	MissionsController — the Missions screen's data on the client (Missions build, ms-systems, 2026-11-04;
	reference/missions/build/CONTRACT.md §5). The server owns everything (MissionsService); this controller holds the
	latest ProfileView.Missions (Shared/Missions/MissionsView, carried by every PlayerDataSync), sends the two requests
	and hands their answers on. The PassScreen binder (PassController.Missions) and the PASS badge read it.

	  :GetView() -> MissionsView?            ProfileView.Missions as last synced (nil until the server drew the first day)
	  .Changed : Signal(view?)               every new view table (also nil when a sync carries none)
	  :Claim(kind, slot) -> (sent, reason?)  fires RequestClaimMission { Kind, Slot }: kind "Daily" (1..6) | "Special"
	                                         (1 Daily3, 2 Weekly3) | "Tier" (1..19). Not sent (reason): BadSlot, NoView,
	                                         AlreadyClaimed, NotDone (the view already says so), Pending (one request per
	                                         row until its answer, at most PendingSeconds), Error (Net)
	  .ClaimResult : Signal(result)          Notify MissionClaimResult's Data (Types/Net) + Text (the line to show)
	  :Reset() -> (sent, reason?)            fires RequestMissionsReset { Day = the view's Day } (D4: the binder sends it
	                                         after SURE?). Not sent: NoView, AlreadyUsed, NothingToReset, Pending, Error
	  .ResetResult : Signal(result)          Notify MissionsResetResult's Data + Text
	  :ClaimableCount() -> number            daily + special Done and not Claimed, + Track.Claimable (the PASS badge, D18)
	  Additive:
	  .Completed : Signal(data)              Notify MissionComplete's Data (a daily mission reached its target mid-match);
	                                         the controller also shows the Quest Completed banner with "Claim it in
	                                         Missions" (QuestController.QuestEvents -> QuestToast; nothing is paid: D3);
	                                         (2026-11-05, the user: "Hide it") none while the Missions screen shows:
	                                         its CLAIM pop-up (M11) already says so (Inspect().Stats.BannersHidden)
	  :GetBalances() -> (coins, gems)        the same sync's Currency and Gems (0 until the first sync)
	  :Sample() -> MissionsView              the plan's sample view (MissionsView.sample: 18/19, 2 claimable)
	  :UseEnv(partial?) / :Stop() / :Inspect()   specs: partial = { Fire, On, Now, Clock, Deployed, Banner, MissionsOpen } replaces the
	                                         live ones (nil = all live again); Stop drops connections, the view, a fake and
	                                         pending requests
	Studio only (running): MissionsController.DevBridge (BindableFunction): "State"; "Fake" <view?> (a preview view without
	the server: the given table, or the sample; server syncs are held back until "Real"); "Real"; "Claim" { Kind, Slot };
	"Reset"; "Sample" (returns the sample view).
	Nothing yields in require, Init or Start.
	Owner: Missions build, ms-systems (2026-11-04).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local MissionsConfig = require(ReplicatedStorage.Shared.Config.MissionsConfig)
local MissionsView = require(ReplicatedStorage.Shared.Missions.MissionsView)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

export type Env = {
	Fire: (name: string, payload: any) -> (),
	On: (name: string, handler: (payload: any) -> ()) -> any,
	Now: () -> number, -- server unix time
	Clock: () -> number, -- request timeouts
	Deployed: () -> boolean,
	Banner: ((info: any) -> ())?, -- the Quest Completed banner for a finished daily
	MissionsOpen: (() -> boolean)?, -- (2026-11-05) the Missions screen shows: no banner (its CLAIM pop-up says it)
}

local MissionsController = {
	Name = "MissionsController",
	Dependencies = {} :: { string },
	Changed = Signal.new() :: Signal.Signal<any>,
	ClaimResult = Signal.new() :: Signal.Signal<any>,
	ResetResult = Signal.new() :: Signal.Signal<any>,
	Completed = Signal.new() :: Signal.Signal<any>,
}

MissionsController.ClaimRequest = "RequestClaimMission"
MissionsController.ResetRequest = "RequestMissionsReset"
MissionsController.PendingSeconds = 4

local log = Log.new("MissionsController")

local KINDS: { [string]: boolean } = { Daily = true, Special = true, Tier = true }
local RESULT_KINDS = { Claim = "MissionClaimResult", Reset = "MissionsResetResult", Complete = "MissionComplete" }

local function serverNow(): number
	local ok, now = pcall(function(): number
		return Workspace:GetServerTimeNow()
	end)
	return if ok and type(now) == "number" then now else os.time()
end

-- The Quest Completed banner (QuestController's QuestToast through its QuestEvents), looked up when needed.
local function liveBanner(info: any)
	local quest = script.Parent:FindFirstChild("QuestController")
	local module = if quest ~= nil then quest:FindFirstChild("QuestEvents") else nil
	if module == nil or not module:IsA("ModuleScript") then
		return
	end
	local ok, events = pcall(require, module)
	if ok and type(events) == "table" and events.Started ~= nil then
		local bus: any = events
		bus.Started:Fire(info)
		bus.Finished:Fire(info.Key) -- no coins in flight: the hold starts now
	end
end

-- (2026-11-05, the user: "Hide it") the Missions screen is showing (PassScreen enabled, its Missions frame visible, not
-- the Shop's coming-soon): its CLAIM pop-up (M11) already says a daily is done, so no Quest Completed banner on top.
local function liveMissionsOpen(): boolean
	local player = Players.LocalPlayer
	local playerGui = if player ~= nil then player:FindFirstChildOfClass("PlayerGui") else nil
	local screen: any = if playerGui ~= nil then playerGui:FindFirstChild("PassScreen") else nil
	if screen == nil or not screen:IsA("ScreenGui") or screen.Enabled ~= true or screen:GetAttribute("Topic") == "Shop" then
		return false
	end
	local frame: any = screen:FindFirstChild("Missions")
	return frame ~= nil and frame:IsA("GuiObject") and frame.Visible == true
end

local function liveEnv(): Env
	return {
		Fire = function(name: string, payload: any)
			Net.Client.Fire(name, payload)
		end,
		On = function(name: string, handler: (payload: any) -> ()): any
			return Net.Client.On(name, handler)
		end,
		Now = serverNow,
		Clock = os.clock,
		Deployed = function(): boolean
			local player = Players.LocalPlayer
			return player ~= nil and player:GetAttribute(Keys.PlayerAttributes.Deployed) == true
		end,
		Banner = liveBanner,
		MissionsOpen = liveMissionsOpen,
	}
end

local env: Env = liveEnv()
local connections: { any } = {}
local view: any = nil -- the latest server view
local fake: any = nil -- a DevBridge preview view (wins while set)
local coins = 0
local gems = 0
local pending: { [string]: number } = {} -- "Daily:1" / "Reset" -> clock it was sent at
local listening = false
local started = false
local bridge: BindableFunction? = nil
local stats = { Syncs = 0, Claims = 0, Resets = 0, Answers = 0, Banners = 0, BannersHidden = 0 }

local function current(): any
	return if fake ~= nil then fake else view
end

local function setView(value: any)
	local ok, err = pcall(function()
		MissionsController.Changed:Fire(value)
	end)
	if not ok then
		log:Warn("Changed handler failed: %s", tostring(err))
	end
end

local function onProfile(payload: any)
	if type(payload) ~= "table" then
		return
	end
	stats.Syncs += 1
	view = if type(payload.Missions) == "table" then payload.Missions else nil
	coins = if type(payload.Currency) == "number" then payload.Currency else coins
	gems = if type(payload.Gems) == "number" then payload.Gems else gems
	if fake == nil then
		setView(view)
	end
end

local function answer(data: any, text: any): any
	local copy = if type(data) == "table" then table.clone(data) else { Ok = false, Reason = "Error" }
	copy.Text = if type(text) == "string" then text else ""
	return copy
end

local function onNotify(payload: any)
	if type(payload) ~= "table" then
		return
	end
	local kind = payload.Kind
	if kind == RESULT_KINDS.Claim then
		local data = answer(payload.Data, payload.Text)
		if type(data.Kind) == "string" and type(data.Slot) == "number" then
			pending[data.Kind .. ":" .. tostring(data.Slot)] = nil
		end
		stats.Answers += 1
		MissionsController.ClaimResult:Fire(data)
	elseif kind == RESULT_KINDS.Reset then
		pending.Reset = nil
		stats.Answers += 1
		MissionsController.ResetResult:Fire(answer(payload.Data, payload.Text))
	elseif kind == RESULT_KINDS.Complete then
		local data = if type(payload.Data) == "table" then table.clone(payload.Data) else {}
		MissionsController.Completed:Fire(data)
		local banner = env.Banner
		local open = env.MissionsOpen
		local okOpen, isOpen = false, false
		if open ~= nil then
			okOpen, isOpen = pcall(open)
		end
		if okOpen and isOpen == true then
			stats.BannersHidden += 1 -- (2026-11-05) the Missions screen shows: its CLAIM pop-up says it
		elseif banner ~= nil then
			stats.Banners += 1
			local ok, err = pcall(banner, {
				Key = string.format("Mission:%s:%s", tostring(data.Day), tostring(data.Slot)),
				Text = if type(payload.Text) == "string" then payload.Text else tostring(data.Title),
				Amount = if type(data.Coins) == "number" then data.Coins else 0,
				Kind = "Coins",
				Lobby = not env.Deployed(),
				Claim = true,
			})
			if not ok then
				log:Warn("mission banner failed: %s", tostring(err))
			end
		end
	end
end

-- One request per row (or one RESET) until its answer, at most PendingSeconds.
local function isPending(key: string): boolean
	local at = pending[key]
	if at == nil then
		return false
	end
	if env.Clock() - at > MissionsController.PendingSeconds then
		pending[key] = nil
		return false
	end
	return true
end

local function send(name: string, payload: any): (boolean, string?)
	local ok, err = pcall(env.Fire, name, payload)
	if not ok then
		log:Warn("%s not sent: %s", name, tostring(err))
		return false, "Error"
	end
	return true, nil
end

local function installDevBridge()
	if not RunService:IsStudio() or not RunService:IsRunning() then
		return
	end
	local existing = script:FindFirstChild("DevBridge")
	if existing ~= nil then
		existing:Destroy()
	end
	local bindable = Instance.new("BindableFunction")
	bindable.Name = "DevBridge"
	bindable.Archivable = false
	bindable.OnInvoke = function(command: any, argument: any): any
		if command == "Fake" then
			fake = if type(argument) == "table" then argument else MissionsView.sample(serverNow())
			setView(fake)
		elseif command == "Real" then
			fake = nil
			setView(view)
		elseif command == "Claim" then
			local args = if type(argument) == "table" then argument else {}
			local sent, reason = MissionsController:Claim(args.Kind, args.Slot)
			return { Sent = sent, Reason = reason, State = MissionsController:Inspect() }
		elseif command == "Reset" then
			local sent, reason = MissionsController:Reset()
			return { Sent = sent, Reason = reason, State = MissionsController:Inspect() }
		elseif command == "Sample" then
			return MissionsView.sample(serverNow())
		elseif command ~= "State" then
			error("MissionsController DevBridge: unknown command " .. tostring(command), 0)
		end
		return MissionsController:Inspect()
	end
	bindable.Parent = script
	bridge = bindable
end

------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

function MissionsController:Init()
	if listening then
		return
	end
	listening = true
	for _, entry in { { "PlayerDataSync", onProfile }, { "Notify", onNotify } } do
		local name, handler = entry[1] :: string, entry[2] :: (any) -> ()
		local ok, connection = pcall(env.On, name, handler)
		if ok and connection ~= nil then
			table.insert(connections, connection)
		elseif not ok then
			log:Warn("cannot listen to %s: %s", name, tostring(connection))
		end
	end
end

function MissionsController:Start()
	if started then
		return
	end
	started = true
	installDevBridge()
end

function MissionsController:Stop()
	for _, connection in connections do
		pcall(function()
			connection:Disconnect()
		end)
	end
	table.clear(connections)
	if bridge ~= nil then
		(bridge :: BindableFunction):Destroy()
		bridge = nil
	end
	view = nil
	fake = nil
	coins = 0
	gems = 0
	table.clear(pending)
	stats = { Syncs = 0, Claims = 0, Resets = 0, Answers = 0, Banners = 0, BannersHidden = 0 }
	listening = false
	started = false
end

function MissionsController:UseEnv(partial: { [string]: any }?)
	local base: any = liveEnv()
	if partial ~= nil then
		for key, value in partial do
			base[key] = value
		end
	end
	env = base :: Env
end

------------------------------------------------------------------------------------------------
-- Public API (CONTRACT §5)
------------------------------------------------------------------------------------------------

function MissionsController:GetView(): any
	return current()
end

function MissionsController:Claim(kind: any, slot: any): (boolean, string?)
	if type(kind) ~= "string" or not KINDS[kind] or type(slot) ~= "number" or slot ~= math.floor(slot) or slot < 1 then
		return false, "BadSlot"
	end
	local shown = current()
	if shown == nil then
		return false, "NoView"
	end
	local row = MissionsView.row(shown, kind, slot)
	if row == nil then
		return false, "BadSlot"
	end
	if row.Claimed == true then
		return false, "AlreadyClaimed"
	end
	local done = if kind == "Tier" then row.Reached == true else row.Done == true
	if not done then
		return false, "NotDone"
	end
	local key = kind .. ":" .. tostring(slot)
	if isPending(key) then
		return false, "Pending"
	end
	local sent, reason = send(MissionsController.ClaimRequest, { Kind = kind, Slot = slot })
	if sent then
		pending[key] = env.Clock()
		stats.Claims += 1
	end
	return sent, reason
end

function MissionsController:Reset(): (boolean, string?)
	local shown = current()
	if shown == nil then
		return false, "NoView"
	end
	if shown.ResetUsed == true then
		return false, "AlreadyUsed"
	end
	local open = false
	for _, row in (if type(shown.Daily) == "table" then shown.Daily else {}) do
		if row.Done ~= true and row.Claimed ~= true then
			open = true
			break
		end
	end
	if not open then
		return false, "NothingToReset"
	end
	if isPending("Reset") then
		return false, "Pending"
	end
	local sent, reason = send(MissionsController.ResetRequest, { Day = shown.Day })
	if sent then
		pending.Reset = env.Clock()
		stats.Resets += 1
	end
	return sent, reason
end

function MissionsController:ClaimableCount(): number
	return MissionsView.claimableCount(current())
end

function MissionsController:GetBalances(): (number, number)
	return coins, gems
end

function MissionsController:Sample(): any
	return MissionsView.sample(env.Now())
end

function MissionsController:Inspect(): { [string]: any }
	local shown = current()
	local open: { string } = {}
	for key in pending do
		table.insert(open, key)
	end
	table.sort(open)
	return {
		Listening = listening,
		HasView = shown ~= nil,
		Faked = fake ~= nil,
		Day = if shown ~= nil then shown.Day else nil,
		ResetsAt = if shown ~= nil then shown.ResetsAt else nil,
		ResetUsed = if shown ~= nil then shown.ResetUsed else nil,
		Daily = if shown ~= nil and type(shown.Daily) == "table" then #shown.Daily else 0,
		Tier = if shown ~= nil and type(shown.Track) == "table" then shown.Track.Tier else nil,
		Claimable = MissionsView.claimableCount(shown),
		Pending = open,
		Coins = coins,
		Gems = gems,
		Enabled = MissionsConfig.Enabled == true,
		Stats = table.clone(stats),
	}
end

return MissionsController
