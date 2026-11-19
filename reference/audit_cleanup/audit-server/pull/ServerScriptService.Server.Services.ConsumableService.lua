--!strict
--[[
	ConsumableService — the Inventory's consumables on the server (InkShot Inventory build, helper S, 2026-10-13;
	reference/inventory/PLAN.md §3, build/CONTRACT.md "Consumables"): 2× XP Boost, 2× Coin Boost and Quest Reroll
	(Shared/Config/ConsumableConfig), owned as counts in the profile's Consumables and run as unix times in its Boosts
	(schema v10). Weekly quests pay them (QuestService QuestTracker, ConsumableConfig.QuestRewards); match rewards read
	the boosts (ProgressionService Progression, ConsumableConfig.multiplierOf); the admin command `item` gives them.

	Public API:
	  :Give(player, itemId, count) -> (ok, newCount | err, added?)   adds to Consumables (clamped to MaxOwned), saves
	  :Count(player, itemId) -> number
	  :Use(player, itemId, slot?) -> (ok, UseResult)   a boost: until = max(now, until) + Minutes * 60 (capped at
	                                                   now + MaxBoostMinutes * 60); a reroll: a different quest in
	                                                   `slot` (1..3, unfinished), progress 0; one write, one taken
	  :BoostActive(player, "Xp" | "Coins") -> boolean
	  :Multiplier(player, "Xp" | "Coins") -> number    ConsumableConfig.Multiplier while active, else 1
	Additive: :GetCore() (specs), :State().
	Remote: RequestUseItem { ItemId, Slot? } (RequestSchemas validator), answered with Notify
	{ Kind = "UseItemResult", Text = <refusal line or "">, Data = { Ok, Reason?, ItemId, Until?, Slot? } } to the player
	(ConsumableCore: the reasons). The handler is registered only while Networking/Remotes declares RequestUseItem
	(looked up at Init, so the unit boots before the remote exists).
	Studio only: a DevBridge BindableFunction child: "State", "Give" { UserId?, ItemId, Count }, "Use" { UserId?, ItemId,
	Slot? }, "Boosts" { UserId? } (the stored Consumables / Boosts and seconds left). UserId defaults to the first player.
	The rules live in ConsumableService/ConsumableCore.
	Owner: InkShot Inventory build, helper S, 2026-10-13.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ConsumableConfig = require(ReplicatedStorage.Shared.Config.ConsumableConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local RequestSchemas = require(ReplicatedStorage.Shared.Networking.RequestSchemas)
local Schema = require(ReplicatedStorage.Shared.Networking.Schema)

local DataService = require(script.Parent.DataService)
local QuestService = require(script.Parent.QuestService)
local SecurityService = require(script.Parent.SecurityService)

local ConsumableCore = require(script.ConsumableCore)

export type UseResult = ConsumableCore.UseResult

local log = Log.new("ConsumableService")

local REQUEST = "RequestUseItem"

-- The RequestSchemas shape, used only while RequestSchemas has no validator of its own for the request.
local FALLBACK_VALIDATOR = Schema.table({
	ItemId = Schema.string({ minLength = 1, maxLength = 64 }),
	Slot = Schema.optional(Schema.number({ min = 1, max = 3, integer = true })),
})

local ConsumableService = {
	Name = "ConsumableService",
	-- DataService: the profile. QuestService: the reroll in the same write. SecurityService: unknown ids reported.
	Dependencies = { "DataService", "QuestService", "SecurityService" },
}

local core: ConsumableCore.ConsumableCore? = nil
local connections: { any } = {}

local function fire(player: any, payload: any)
	if typeof(player) == "Instance" and player.Parent ~= nil then
		Net.Server.Fire("Notify", player, payload)
	end
end

------------------------------------------------------------------------------------------------
-- DevBridge (Studio only)
------------------------------------------------------------------------------------------------

local function devPlayer(opts: { [string]: any }): Player?
	if type(opts.UserId) == "number" then
		return Players:GetPlayerByUserId(opts.UserId)
	end
	return Players:GetPlayers()[1]
end

local function devCommand(command: string, options: any): any
	local current = core
	if current == nil then
		return { Ok = false, Reason = "NotReady" }
	end
	local opts: { [string]: any } = if type(options) == "table" then options else {}
	if command == "State" then
		local state = current:State()
		state.Request = (Remotes :: any)[REQUEST] ~= nil
		return state
	end
	local player = devPlayer(opts)
	if player == nil then
		return { Ok = false, Reason = "NoPlayer" }
	end
	if command == "Give" then
		local ok, result, added = current:Give(player, opts.ItemId, opts.Count or 1)
		return { Ok = ok, Count = if ok then result else nil, Added = added, Reason = if ok then nil else result }
	elseif command == "Use" then
		local _, result = current:Use(player, opts.ItemId, opts.Slot)
		return result
	elseif command == "Boosts" then
		local data = DataService:GetProfileData(player)
		local now = os.time()
		local boosts = if type(data) == "table" then data.Boosts else nil
		local left = {}
		for _, kind in ConsumableConfig.BoostKinds do
			left[kind] = ConsumableConfig.remaining(boosts, kind, now)
		end
		return {
			Ok = data ~= nil,
			Now = now,
			Consumables = if type(data) == "table" and type(data.Consumables) == "table" then table.clone(data.Consumables) else nil,
			Boosts = if type(boosts) == "table" then table.clone(boosts) else nil,
			SecondsLeft = left,
		}
	end
	error("ConsumableService DevBridge: unknown command " .. tostring(command), 2)
end

local function createDevBridge()
	local old = script:FindFirstChild(Keys.Instances.DevBridge)
	if old ~= nil then
		old:Destroy()
	end
	local bridge = Instance.new("BindableFunction")
	bridge.Name = Keys.Instances.DevBridge
	bridge.Archivable = false
	bridge.OnInvoke = devCommand
	bridge.Parent = script
	table.insert(connections, bridge)
end

------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

function ConsumableService:Init()
	local current = ConsumableCore.new({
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
		Now = os.time,
		Quests = function(): any
			local service = QuestService :: any
			return if type(service.RerollWith) == "function"
				then {
					RerollWith = function(player: any, index: number, pay: (profile: any) -> string?): (boolean, string?)
						return service:RerollWith(player, index, pay)
					end,
				}
				else nil
		end,
		Fire = fire,
		Report = function(player: any, category: string, severity: any, detail: string?)
			SecurityService:ReportViolation(player, category, severity, detail)
		end,
		Log = log,
	})
	core = current

	if (Remotes :: any)[REQUEST] ~= nil then
		local validator = (RequestSchemas.Validators :: any)[REQUEST] or FALLBACK_VALIDATOR
		Net.Server.SetValidator(REQUEST, validator)
		table.insert(
			connections,
			Net.Server.On(REQUEST, function(player: Player, payload: any)
				current:HandleUseRequest(player, payload)
			end)
		)
	else
		log:Info("%s is not declared in Networking/Remotes yet: items can only be used through the DevBridge", REQUEST)
	end
	if RunService:IsStudio() then
		createDevBridge()
	end
end

function ConsumableService:Start() end

function ConsumableService:Stop()
	for _, connection in connections do
		if typeof(connection) == "Instance" then
			connection:Destroy()
		else
			connection:Disconnect()
		end
	end
	table.clear(connections)
end

------------------------------------------------------------------------------------------------
-- Public API
------------------------------------------------------------------------------------------------

function ConsumableService:Give(player: Player, itemId: string, count: number): (boolean, any, number?)
	local current = core
	if current == nil then
		return false, "Items aren't ready yet"
	end
	return current:Give(player, itemId, count)
end

function ConsumableService:Count(player: Player, itemId: string): number
	local current = core
	return if current ~= nil then current:Count(player, itemId) else 0
end

function ConsumableService:Use(player: Player, itemId: string, slot: number?): (boolean, UseResult)
	local current = core
	if current == nil then
		return false, { Ok = false, Reason = "Error", ItemId = itemId }
	end
	return current:Use(player, itemId, slot)
end

function ConsumableService:BoostActive(player: Player, kind: string): boolean
	local current = core
	return current ~= nil and current:BoostActive(player, kind)
end

function ConsumableService:Multiplier(player: Player, kind: string): number
	local current = core
	return if current ~= nil then current:Multiplier(player, kind) else 1
end

function ConsumableService:State(): { [string]: any }
	local current = core
	return if current ~= nil then current:State() else {}
end

function ConsumableService:GetCore(): ConsumableCore.ConsumableCore?
	return core
end

return ConsumableService
