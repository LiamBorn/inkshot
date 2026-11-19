--!strict
--[[
	FlagCarry (2026-10-16, GameplayHUDNew HUD, input session; reference/gameplay_hud_new/PLAN.md D6 ★A,
	build/input/CHANGES.md) — whether the local player carries a Capture the Flag flag, and B's drop.

	The state comes from ObjectiveService's ObjectiveUpdated (s2c: every flag event, a snapshot when a player joins and
	Status "Removed" when the match's objectives are cleared): the flag whose Status is "Carried" with CarrierId = the
	local Player's CombatantId attribute is ours. Drop() sends the existing RequestObjectiveAction
	{ ObjectiveId, Action = "DropFlag" } (no new remote; ObjectiveService checks the carrier and the live phase, Net
	rate-limits it). One request per carry: until the server's answer arrives (or PendingSeconds pass) a press is still
	the flag's but sends nothing, so a double tap never sends a request the server would refuse and report.
	InputController's Emote action (B, held d-pad down, touch EMOTE) and InputController:PressEmote() (the HUD's
	Emote / Drop button) drop the flag instead of opening the emote wheel while CanDrop() is true.
	Switch: InputConfig.HudNew (its HudNewInput attribute): false = B always emotes; CanDrop() is false and Hint() "Emote".

	API (client)
	  FlagCarry.IsCarryingFlag(): boolean               the local player carries a flag (whatever the switch says)
	  FlagCarry.CarriedObjectiveId(): string?           which one
	  FlagCarry.CanDrop(): boolean                      B drops it now (the switch on and carrying)
	  FlagCarry.Hint(): "Drop" | "Emote"                the word for the HUD's B hint
	  FlagCarry.Changed: Signal<(carrying: boolean)>    fires when IsCarryingFlag (so CanDrop / Hint) changes
	  FlagCarry.Drop(): boolean                         B's flag half: true = the press was the flag's (a drop sent, one
	                                                    in flight, or carrying outside a live phase); false = emote
	  FlagCarry.Start()                                 InputController:Init (after Net.Client.Init); once
	  FlagCarry.Inspect(): { [string]: any }
	Pure (specs)
	  FlagCarry.apply(flags, payload): boolean          folds one ObjectiveUpdated payload into flags; true = changed
	  FlagCarry.carriedBy(flags, combatantId?): string? the objective id the combatant carries (lowest id first)
	  FlagCarry.SetEnvironment(env?)                    tests only: CombatantId, IsLive, Now, Send, Enabled overrides
	  FlagCarry.Reset()                                 tests only: forgets every flag and the pending drop
	Studio only: FlagCarry.Inject(payload) folds a fake ObjectiveUpdated payload in (HUD previews: "Drop").
	Nothing yields. Owner: GameplayHUDNew input session, 2026-10-16.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CoreTypes = require(ReplicatedStorage.Shared.Types.Core)
local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

type Signal<T...> = CoreTypes.Signal<T...>

export type FlagState = { Status: string, CarrierId: number? }
export type Flags = { [string]: FlagState }
export type Environment = {
	CombatantId: (() -> number?)?,
	IsLive: (() -> boolean)?,
	Now: (() -> number)?,
	Send: ((payload: { ObjectiveId: string, Action: string }) -> ())?,
	Enabled: (() -> boolean)?,
}

local MESSAGE_UPDATED = "ObjectiveUpdated"
local MESSAGE_ACTION = "RequestObjectiveAction"
local ACTION_DROP = "DropFlag"
local STATUS_CARRIED = "Carried"
local STATUS_REMOVED = "Removed"

local FlagCarry = {
	-- seconds a sent drop waits for the server's answer before a press may send another
	PendingSeconds = 1.5,
	Changed = Signal.new() :: Signal<boolean>,
}

local log = Log.new("FlagCarry")

local flags: Flags = {}
local carried: string? = nil -- the objective id the local player carries
local pendingId: string? = nil -- a drop sent for this objective ...
local pendingUntil = -math.huge -- ... waiting for the server until then (os.clock)
local started = false
local env: Environment = {}

------------------------------------------------------------------------------------------------
-- Pure
------------------------------------------------------------------------------------------------

-- Folds one ObjectiveUpdated payload ({ ObjectiveId, Kind = "Flag", State = { Status, CarrierId, ... } }) into `flags`.
-- Status "Removed" (or a payload without a state) forgets the flag. Returns whether the entry changed.
function FlagCarry.apply(into: Flags, payload: any): boolean
	if type(payload) ~= "table" or type(payload.ObjectiveId) ~= "string" then
		return false
	end
	if payload.Kind ~= nil and payload.Kind ~= "Flag" then
		return false
	end
	local id: string = payload.ObjectiveId
	local state = payload.State
	local old = into[id]
	if type(state) ~= "table" or type(state.Status) ~= "string" or state.Status == STATUS_REMOVED then
		into[id] = nil
		return old ~= nil
	end
	local carrier = if type(state.CarrierId) == "number" then state.CarrierId else nil
	if old ~= nil and old.Status == state.Status and old.CarrierId == carrier then
		return false
	end
	into[id] = { Status = state.Status, CarrierId = carrier }
	return true
end

-- The objective id of the flag `combatantId` carries (the lowest id if, somehow, more than one), or nil.
function FlagCarry.carriedBy(from: Flags, combatantId: number?): string?
	if combatantId == nil then
		return nil
	end
	local found: string? = nil
	for id, flag in from do
		if flag.Status == STATUS_CARRIED and flag.CarrierId == combatantId and (found == nil or id < found) then
			found = id
		end
	end
	return found
end

------------------------------------------------------------------------------------------------
-- Environment
------------------------------------------------------------------------------------------------

local function now(): number
	local custom = env.Now
	return if custom ~= nil then custom() else os.clock()
end

local function enabled(): boolean
	local custom = env.Enabled
	if custom ~= nil then
		return custom()
	end
	return InputConfig.HudNew == true
end

local function localCombatantId(): number?
	local custom = env.CombatantId
	if custom ~= nil then
		return custom()
	end
	local player = Players.LocalPlayer
	local value = if player ~= nil then player:GetAttribute(Keys.PlayerAttributes.CombatantId) else nil
	return if type(value) == "number" then value else nil
end

local function isLive(): boolean
	local custom = env.IsLive
	if custom ~= nil then
		return custom()
	end
	local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
	return MatchPhases.IsLive(if type(phase) == "string" then phase else nil)
end

local function send(objectiveId: string)
	local payload = { ObjectiveId = objectiveId, Action = ACTION_DROP }
	local custom = env.Send
	if custom ~= nil then
		custom(payload)
		return
	end
	local ok, problem = pcall(Net.Client.Fire, MESSAGE_ACTION, payload)
	if not ok then
		log:Warn("drop request failed: %s", tostring(problem))
	end
end

------------------------------------------------------------------------------------------------
-- State
------------------------------------------------------------------------------------------------

local function refresh()
	local id = FlagCarry.carriedBy(flags, localCombatantId())
	if pendingId ~= nil and id ~= pendingId then
		pendingId = nil -- the server answered: dropped (or the flag changed hands)
		pendingUntil = -math.huge
	end
	if id ~= carried then
		local was = carried ~= nil
		carried = id
		if (id ~= nil) ~= was then
			FlagCarry.Changed:Fire(id ~= nil)
		end
	end
end

local function onUpdated(payload: any)
	if FlagCarry.apply(flags, payload) then
		refresh()
	end
end

------------------------------------------------------------------------------------------------
-- Public API
------------------------------------------------------------------------------------------------

function FlagCarry.IsCarryingFlag(): boolean
	return carried ~= nil
end

function FlagCarry.CarriedObjectiveId(): string?
	return carried
end

function FlagCarry.CanDrop(): boolean
	return carried ~= nil and enabled()
end

function FlagCarry.Hint(): "Drop" | "Emote"
	return if FlagCarry.CanDrop() then "Drop" else "Emote"
end

-- B's flag half. False when B should emote (the switch off, or no flag carried); true when the press was the flag's:
-- a drop request went out, one is still waiting for the server, or the match is not live (nothing to send).
function FlagCarry.Drop(): boolean
	local id = carried
	if id == nil or not enabled() then
		return false
	end
	local at = now()
	if pendingId == id and at < pendingUntil then
		return true
	end
	if not isLive() then
		return true -- carrying outside the live phase: the server would refuse, and B must not emote with the flag
	end
	pendingId = id
	pendingUntil = at + FlagCarry.PendingSeconds
	send(id)
	return true
end

-- Listens for the flags (InputController:Init, after Net.Client.Init). Once; nothing on the server.
function FlagCarry.Start()
	if started or not RunService:IsClient() then
		return
	end
	started = true
	local ok, problem = pcall(function()
		Net.Client.On(MESSAGE_UPDATED, onUpdated)
	end)
	if not ok then
		log:Warn("could not listen for %s: %s", MESSAGE_UPDATED, tostring(problem))
	end
	local player = Players.LocalPlayer
	if player ~= nil then
		-- a new combatant (a new match) may or may not be the carrier
		player:GetAttributeChangedSignal(Keys.PlayerAttributes.CombatantId):Connect(refresh)
	end
end

-- Studio only: folds a fake ObjectiveUpdated payload in, e.g.
-- Inject({ ObjectiveId = "Flag1", Kind = "Flag", State = { Status = "Carried", CarrierId = <your CombatantId> } }).
function FlagCarry.Inject(payload: any)
	if not RunService:IsStudio() then
		return
	end
	onUpdated(payload)
end

-- Tests only: overrides the environment (nil restores it) and re-reads the carrier.
function FlagCarry.SetEnvironment(overrides: Environment?)
	env = overrides or {}
	refresh()
end

-- Tests only: forgets every flag and the pending drop (Changed fires if a carry ends).
function FlagCarry.Reset()
	table.clear(flags)
	pendingId = nil
	pendingUntil = -math.huge
	refresh()
end

function FlagCarry.Inspect(): { [string]: any }
	local copy: { [string]: any } = {}
	for id, flag in flags do
		copy[id] = { Status = flag.Status, CarrierId = flag.CarrierId }
	end
	return {
		Enabled = enabled(),
		Started = started,
		CombatantId = localCombatantId(),
		Carried = carried,
		Pending = pendingId,
		PendingUntil = if pendingId ~= nil then pendingUntil else nil,
		Flags = copy,
	}
end

return FlagCarry
