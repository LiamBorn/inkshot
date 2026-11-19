--!strict
--[[
	MissionsService — the Missions screen's systems on the server (Missions build, ms-systems, 2026-11-04;
	reference/missions/build/CONTRACT.md §3-§4, PLAN.md §4 and D2 D3 D4 D5 D7 D8 D17 D18): 6 daily challenges a UTC day,
	the CLAIM step, the daily RESET, the two special challenges, the 19-tier season track and its gems. The server owns
	everything: it draws, counts, pays and resets; the client only shows ProfileView.Missions (Shared/Missions/
	MissionsView, built by ProfileSchema.toView for every PlayerDataSync) and sends the two requests.

	  * Draw: DataService.ProfileLoaded (Ensure); the 00:00 UTC rollover while online: a timer to the next day's start
	    plus a MissionsConfig.SafetyTickSeconds loop (Ensure for everyone loaded). The draw's context: the profile's owned
	    items and the modes / jump pads of RotationConfig.Maps (as QuestService's).
	  * Counting: QuestService.Events, i.e. every batch the weekly quests' tracker counts (QuestTracker.Feed: live splats,
	    damage, specials, Super Jumps, flags, jump pads; the round end and the round's coins), after the SAME checks (a
	    live, rewarded round; a real, deployed, loaded player; no admin power used this round; MinRoundSeconds). A daily
	    slot that reaches its target gets DoneAt and the player a Notify MissionComplete (the Quest Completed banner with
	    "Claim it in Missions", QuestController.QuestToast); nothing is paid until the CLAIM (D3).
	  * Claim: RequestClaimMission { Kind = "Daily" | "Special" | "Tier", Slot } -> MissionsCore.Claim in ONE
	    DataService:Update (the claimed mark + coins + DataService/Gems.add + track XP + a tier's item / crate / title),
	    answered with Notify MissionClaimResult. Idempotent: a repeat answers AlreadyClaimed.
	  * RESET: RequestMissionsReset { Day } (the UTC day the client's view shows) -> MissionsCore.Reset once a UTC day,
	    answered with Notify MissionsResetResult.
	  * Specials: Daily3 counts today's daily CLAIMS (claimable once a day); Weekly3 = this week's weekly quests done
	    (claimable once a quest week). The weekly quests keep paying at completion, unchanged.
	The rules live in Shared/Missions (pure: MissionsDay, MissionsDraw, MissionsRules, MissionsTrack, MissionsStore,
	MissionsView) and MissionsService/MissionsCore (the writes over injected dependencies).

	Public API:
	  Completed: Signal<(Player, number, slot copy)>   a daily slot reached its target (once; nothing paid yet)
	  Claimed: Signal<(Player, ClaimResult)>            a claim paid
	  :Ensure(player) / :Claim(player, kind, slot) / :Reset(player, day?) / :Feed(player, events)
	  :Get(player) -> stored copy?   :View(player) -> MissionsView?
	  :SetProgress(player, slot, n) / :Complete(player, slot) / :AddXp(player, n) / :NewDay(player) / :ResetUse(player)
	      admin / dev tools (the `missions` admin command, the Studio DevBridge); never reached by a client request
	  :SetClock(fn?) tests / dev (nil = os.time; the rollover timer follows it)   :GetCore() (specs)
	  :DevCommand(options) Studio only (Bootstrap DevBridge "Missions"; see below)
	The request handlers are registered only while Networking/Remotes declares the requests (looked up at Init, so the
	unit boots before they exist).
	Owner: Missions build, ms-systems (2026-11-04).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local JumpPads = require(ReplicatedStorage.Shared.Movement.JumpPads)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local MissionsConfig = require(ReplicatedStorage.Shared.Config.MissionsConfig)
local MissionsDay = require(ReplicatedStorage.Shared.Missions.MissionsDay)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local PlayerUtil = require(ReplicatedStorage.Shared.Utilities.PlayerUtil)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local RequestSchemas = require(ReplicatedStorage.Shared.Networking.RequestSchemas)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local Schema = require(ReplicatedStorage.Shared.Networking.Schema)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

local DataService = require(script.Parent.DataService)
local DataConfig = require(script.Parent.DataService.DataConfig)
local Gems = require(script.Parent.DataService.Gems)
local QuestService = require(script.Parent.QuestService)

local MissionsCore = require(script.MissionsCore)

export type ClaimResult = MissionsCore.ClaimResult
export type ResetResult = MissionsCore.ResetResult

local log = Log.new("MissionsService")

local CLAIM_REQUEST = "RequestClaimMission"
local RESET_REQUEST = "RequestMissionsReset"

-- The RequestSchemas shapes, used only while RequestSchemas has no validator of its own for the requests.
local CLAIM_FALLBACK = Schema.table({
	Kind = Schema.string({ oneOf = { "Daily", "Special", "Tier" } }),
	Slot = Schema.number({ min = 1, max = 64, integer = true }),
})
local RESET_FALLBACK = Schema.table({ Day = Schema.number({ min = 0, max = 2 ^ 31, integer = true }) })

local MissionsService = {
	Name = "MissionsService",
	-- DataService: the profile and the gem rule. QuestService: the events the dailies count (QuestService.Events).
	Dependencies = { "DataService", "QuestService" },
	Completed = Signal.new() :: Signal.Signal<Player, number, any>,
	Claimed = Signal.new() :: Signal.Signal<Player, ClaimResult>,
}

local clock: () -> number = os.time
local core: MissionsCore.Core? = nil
local connections: { any } = {}
local running = false
local scheduleGeneration = 0
local rotationCache: MissionsCore.Rotation? = nil

------------------------------------------------------------------------------------------------
-- Context
------------------------------------------------------------------------------------------------

-- The modes the rotation hosts and whether one of its maps has jump pads (QuestService's rule; read once).
local function rotation(): MissionsCore.Rotation
	local cached = rotationCache
	if cached ~= nil then
		return cached
	end
	local modes: { [string]: boolean } = {}
	local pads = false
	local found = 0
	local maps = ServerStorage:FindFirstChild(Keys.Instances.MapsFolder)
	for _, entry in RotationConfig.Maps do
		for _, modeId in entry.Modes do
			modes[modeId] = true
		end
		local map = if maps ~= nil then maps:FindFirstChild(entry.MapId) else nil
		if map ~= nil then
			found += 1
			if not pads then
				local ok, list = pcall(JumpPads.Collect, map)
				pads = ok and #list > 0
			end
		end
	end
	local result: MissionsCore.Rotation = { Modes = modes, JumpPads = pads }
	if pads or found == #RotationConfig.Maps then
		rotationCache = result
	end
	return result
end

local function fire(player: any, payload: any)
	if typeof(player) == "Instance" and player.Parent ~= nil then
		Net.Server.Fire("Notify", player, payload)
	end
end

------------------------------------------------------------------------------------------------
-- The daily rollover while online
------------------------------------------------------------------------------------------------

local function ensureAll()
	local current = core
	if current == nil or MissionsConfig.Enabled ~= true then
		return
	end
	for _, player in Players:GetPlayers() do
		if DataService:IsLoaded(player) then
			local ok, why = current:Ensure(player)
			if not ok and why ~= "NotLoaded" and why ~= "Released" and why ~= "Disabled" then
				log:Warn("%s (%d): missions not prepared: %s", player.Name, player.UserId, tostring(why))
			end
		end
	end
end

-- A timer to the next 00:00 UTC (one second after it); SetClock schedules again.
local function scheduleRollover()
	scheduleGeneration += 1
	local generation = scheduleGeneration
	local now = clock()
	local wait = MissionsDay.resetsAt(MissionsDay.dayOf(now)) - now + 1
	task.delay(math.clamp(wait, 1, 86400 + 1), function()
		if running and generation == scheduleGeneration then
			log:Info("daily rollover: drawing the new day's missions for everyone online")
			ensureAll()
			scheduleRollover()
		end
	end)
end

------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

function MissionsService:Init()
	local current = MissionsCore.new({
		Data = {
			GetData = function(player: any): any
				return DataService:GetProfileData(player)
			end,
			Update = function(player: any, mutator: (profile: any) -> ()): (boolean, string?)
				return DataService:Update(player, mutator)
			end,
			RequestSave = function(player: any)
				DataService:RequestSave(player)
			end,
		},
		Now = function(): number
			return clock()
		end,
		Rotation = rotation,
		Gems = Gems,
		Fire = fire,
		Log = log,
		MaxOwnedItems = DataConfig.MaxOwnedItems,
		CurrencyMax = ProgressionConfig.CurrencyMax,
		OnCompleted = function(player: any, index: number, slot: any)
			log:Info("%s (%d): daily mission %d done (%s): claim it in Missions", player.Name, player.UserId, index, tostring(slot.Text))
			MissionsService.Completed:Fire(player, index, slot)
		end,
		OnClaimed = function(player: any, result: ClaimResult)
			MissionsService.Claimed:Fire(player, result)
		end,
	})
	core = current

	local function connect(signal: any, handler: (...any) -> ())
		if type(signal) == "table" and type(signal.Connect) == "function" then
			table.insert(connections, signal:Connect(handler))
			return true
		end
		return false
	end
	connect(DataService.ProfileLoaded, function(player: Player)
		local ok, why = current:Ensure(player)
		if not ok and why ~= "Disabled" then
			log:Warn("%s (%d): missions not drawn on load: %s", player.Name, player.UserId, tostring(why))
		end
	end)
	if not connect((QuestService :: any).Events, function(player: any, events: any)
		current:Feed(player, events)
	end) then
		log:Warn("QuestService.Events is missing: the daily missions count nothing")
	end
	table.insert(
		connections,
		PlayerUtil.onPlayerRemoving(function(player: Player)
			task.delay(1, function()
				current:Forget(player)
			end)
		end)
	)

	if (Remotes :: any)[CLAIM_REQUEST] ~= nil then
		Net.Server.SetValidator(CLAIM_REQUEST, (RequestSchemas.Validators :: any)[CLAIM_REQUEST] or CLAIM_FALLBACK)
		table.insert(
			connections,
			Net.Server.On(CLAIM_REQUEST, function(player: Player, payload: any)
				current:HandleClaimRequest(player, payload)
			end)
		)
	else
		log:Info("%s is not declared in Networking/Remotes yet: claims only through the DevBridge", CLAIM_REQUEST)
	end
	if (Remotes :: any)[RESET_REQUEST] ~= nil then
		Net.Server.SetValidator(RESET_REQUEST, (RequestSchemas.Validators :: any)[RESET_REQUEST] or RESET_FALLBACK)
		table.insert(
			connections,
			Net.Server.On(RESET_REQUEST, function(player: Player, payload: any)
				current:HandleResetRequest(player, payload)
			end)
		)
	else
		log:Info("%s is not declared in Networking/Remotes yet: RESET only through the DevBridge", RESET_REQUEST)
	end
end

function MissionsService:Start()
	running = true
	rotation()
	scheduleRollover()
	task.spawn(function()
		while running do
			task.wait(math.max(5, MissionsConfig.SafetyTickSeconds))
			if not running then
				break
			end
			ensureAll()
		end
	end)
end

function MissionsService:Stop()
	running = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
end

------------------------------------------------------------------------------------------------
-- Public API
------------------------------------------------------------------------------------------------

local function notReady(): (boolean, string?)
	return false, "NotReady"
end

function MissionsService:Ensure(player: Player): (boolean, string?)
	local current = core
	if current == nil then
		return notReady()
	end
	return current:Ensure(player)
end

function MissionsService:Claim(player: Player, kind: string, slot: number): (boolean, ClaimResult)
	local current = core
	if current == nil then
		return false, { Ok = false, Reason = "Error", Kind = kind, Slot = slot, Coins = 0, Gems = 0, Xp = 0 }
	end
	return current:Claim(player, kind, slot)
end

function MissionsService:Reset(player: Player, day: number?): (boolean, ResetResult)
	local current = core
	if current == nil then
		return false, { Ok = false, Reason = "Error", Slots = {} }
	end
	return current:Reset(player, day)
end

function MissionsService:Feed(player: Player, events: { any }): { number }
	local current = core
	return if current ~= nil then current:Feed(player, events) else {}
end

function MissionsService:Get(player: Player): any
	local current = core
	return if current ~= nil then current:Get(player) else nil
end

function MissionsService:View(player: Player): any
	local current = core
	return if current ~= nil then current:View(player) else nil
end

function MissionsService:SetProgress(player: Player, slot: number, progress: number): (boolean, string?)
	local current = core
	if current == nil then
		return notReady()
	end
	return current:SetProgress(player, slot, progress)
end

function MissionsService:Complete(player: Player, slot: number): (boolean, string?)
	local current = core
	if current == nil then
		return notReady()
	end
	return current:Complete(player, slot)
end

function MissionsService:AddXp(player: Player, amount: number): (boolean, string?)
	local current = core
	if current == nil then
		return notReady()
	end
	return current:AddXp(player, amount)
end

function MissionsService:NewDay(player: Player): (boolean, string?)
	local current = core
	if current == nil then
		return notReady()
	end
	return current:NewDay(player)
end

function MissionsService:ResetUse(player: Player): (boolean, string?)
	local current = core
	if current == nil then
		return notReady()
	end
	return current:ResetUse(player)
end

-- Tests / dev: the clock every day and completion time comes from (nil = os.time); the rollover timer follows it.
function MissionsService:SetClock(fn: (() -> number)?)
	if fn ~= nil and type(fn) ~= "function" then
		error("MissionsService:SetClock: fn must be a function or nil", 2)
	end
	clock = fn or os.time
	if running then
		scheduleRollover()
	end
end

function MissionsService:GetCore(): MissionsCore.Core?
	return core
end

--[[
	Studio-only DevBridge "Missions" helper (Bootstrap): DevBridge:Invoke("Missions", { Action, UserId?, Kind?, Slot?,
	Value?, Event?, Day?, Offset? }). Actions:
	  "Get" (default) the stored field + the view     "State" the service's counters, today, ResetsAt
	  "Ensure"                                          draw / roll over now
	  "Feed" Event = a QuestMatch event (e.g. { Source = "Splat", WeaponId = "InkAK" }); counted like a real one
	  "Set" Slot, Value (a daily slot's progress)       "Complete" Slot (a daily slot done: banner, nothing paid)
	  "Claim" Kind, Slot (exactly what RequestClaimMission does, with its Notify answer)
	  "Reset" Day? (exactly what RequestMissionsReset does)
	  "AddXp" Value                                     "NewDay" (today from scratch)     "ResetUse" (RESET usable again)
	  "Clock" Offset = seconds added to the server clock (0 = real time; the rollover follows), then Ensure everyone
	UserId defaults to the first player. Returns { Ok, Reason?, Result?, Missions?, View? }.
]]
function MissionsService:DevCommand(options: any): any
	if not RunService:IsStudio() then
		error("MissionsService:DevCommand is Studio-only", 2)
	end
	local current = core
	if current == nil then
		return { Ok = false, Reason = "NotReady" }
	end
	local opts: { [string]: any } = if type(options) == "table" then options else {}
	local action = opts.Action or "Get"
	if action == "State" then
		return { Ok = true, State = current:State() }
	elseif action == "Clock" then
		local offset = if type(opts.Offset) == "number" and opts.Offset == opts.Offset then opts.Offset else 0
		MissionsService:SetClock(if offset == 0 then nil else function(): number
			return os.time() + offset
		end)
		ensureAll()
		return { Ok = true, State = current:State() }
	end
	local player = if type(opts.UserId) == "number" then Players:GetPlayerByUserId(opts.UserId) else Players:GetPlayers()[1]
	if player == nil then
		return { Ok = false, Reason = "NoPlayer" }
	end
	if not DataService:IsLoaded(player) then
		return { Ok = false, Reason = "NotLoaded" }
	end
	local ok, why, result = true, nil, nil
	if action == "Ensure" then
		ok, why = current:Ensure(player)
	elseif action == "Feed" then
		if type(opts.Event) ~= "table" then
			return { Ok = false, Reason = "NoEvent" }
		end
		result = current:Feed(player, { opts.Event })
	elseif action == "Set" then
		ok, why = current:SetProgress(player, opts.Slot, opts.Value)
	elseif action == "Complete" then
		ok, why = current:Complete(player, opts.Slot)
	elseif action == "Claim" then
		result = current:HandleClaimRequest(player, { Kind = opts.Kind, Slot = opts.Slot })
		ok, why = result.Ok, result.Reason
	elseif action == "Reset" then
		result = current:HandleResetRequest(player, { Day = opts.Day })
		ok, why = result.Ok, result.Reason
	elseif action == "AddXp" then
		ok, why = current:AddXp(player, opts.Value)
	elseif action == "NewDay" then
		ok, why = current:NewDay(player)
	elseif action == "ResetUse" then
		ok, why = current:ResetUse(player)
	elseif action ~= "Get" then
		return { Ok = false, Reason = "UnknownAction" }
	end
	return { Ok = ok, Reason = why, Result = result, Missions = current:Get(player), View = current:View(player) }
end

return MissionsService
