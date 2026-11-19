--!strict
--[[
	QaKit — shared helpers for Chat 26's QA specs (fuzzers, edge cases, soak). Not a spec itself.

	* QaKit.live(): a running playtest server whose Loader booted (live specs skip otherwise).
	* QaKit.services(names): the LIVE services (only meaningful inside the game VM, i.e. through the
	  DevBridge "RunTests"; `execute_luau` has its own require cache).
	* QaKit.waitFor(predicate, timeout): polls every 0.03 s.
	* QaKit.captureLog(): records every LogService message from now on; `:Errors()` returns the
	  MessageError lines, `:Stop()` disconnects. Used to prove "no server errors" around fuzzing and
	  scenarios (errors inside spawned threads never reach a pcall).
	* QaKit.census(): instance and memory counters for leak checks (soak).
	* QaKit.recordProblems(id): the replicated record of a combatant checked for impossible values
	  (non-finite HP/ink, out-of-range values, unknown state); returns a list of problems.
	Owner: Chat 26 (QA).
]]

local LogService = game:GetService("LogService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Stats = game:GetService("Stats")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)

local ATTR = Keys.CombatantAttributes

export type LogEntry = { Message: string, Type: Enum.MessageType, At: number }

export type LogCapture = {
	Entries: { LogEntry },
	Errors: (self: LogCapture, ignore: { string }?) -> { string },
	Warnings: (self: LogCapture, ignore: { string }?) -> { string },
	Problems: (self: LogCapture, ignore: { string }?) -> { string },
	Stop: (self: LogCapture) -> (),
}

export type Census = {
	WorkspaceDescendants: number,
	BotCharacters: number,
	Combatants: number,
	ActiveMaps: number,
	ReplicatedDescendants: number,
	PaintOwners: number,
	LuaHeapKb: number,
	TotalMemoryMb: number,
	InstanceCount: number,
}

local QaKit = {}

function QaKit.live(): boolean
	local server = ServerScriptService:FindFirstChild("Server")
	return RunService:IsRunning()
		and RunService:IsServer()
		and server ~= nil
		and server:GetAttribute(Keys.BootAttributes.BootState) == "Ready"
end

function QaKit.services(names: { string }): { [string]: any }
	local folder = ServerScriptService.Server.Services
	local services: { [string]: any } = {}
	for _, name in names do
		services[name] = (require :: any)(folder:WaitForChild(name))
	end
	return services
end

function QaKit.waitFor(predicate: () -> boolean, timeout: number): boolean
	local deadline = os.clock() + timeout
	while not predicate() do
		if os.clock() > deadline then
			return false
		end
		task.wait(0.03)
	end
	return true
end

local function matchesAny(message: string, patterns: { string }?): boolean
	if patterns == nil then
		return false
	end
	for _, pattern in patterns do
		if string.find(message, pattern, 1, true) ~= nil then
			return true
		end
	end
	return false
end

function QaKit.captureLog(): LogCapture
	local capture: any = { Entries = {} }
	local connection = LogService.MessageOut:Connect(function(message: string, messageType: Enum.MessageType)
		table.insert(capture.Entries, { Message = message, Type = messageType, At = os.clock() })
	end)
	local function filtered(self: any, kind: Enum.MessageType, ignore: { string }?): { string }
		local list: { string } = {}
		for _, entry in self.Entries do
			if entry.Type == kind and not matchesAny(entry.Message, ignore) then
				table.insert(list, entry.Message)
			end
		end
		return list
	end
	function capture.Errors(self: any, ignore: { string }?): { string }
		return filtered(self, Enum.MessageType.MessageError, ignore)
	end
	function capture.Warnings(self: any, ignore: { string }?): { string }
		return filtered(self, Enum.MessageType.MessageWarning, ignore)
	end
	-- Errors AND warnings: our Log:Error lines are printed with warn(), so a failing step that a
	-- service catches and logs shows up only as a warning. Every warning is reviewed; expected ones
	-- are passed in `ignore` (plain substrings) with a reason at the call site.
	function capture.Problems(self: any, ignore: { string }?): { string }
		local list = self:Errors(ignore)
		for _, message in self:Warnings(ignore) do
			table.insert(list, message)
		end
		return list
	end
	function capture.Stop(_self: any)
		connection:Disconnect()
	end
	return capture :: LogCapture
end

local function childCount(parent: Instance, name: string): number
	local child = parent:FindFirstChild(name)
	return if child ~= nil then #child:GetChildren() else 0
end

function QaKit.census(): Census
	local activeMaps = 0
	for _, child in Workspace:GetChildren() do
		if child.Name == Keys.Instances.ActiveMap then
			activeMaps += 1
		end
	end
	return {
		WorkspaceDescendants = #Workspace:GetDescendants(),
		BotCharacters = childCount(Workspace, Keys.Instances.BotCharacters),
		Combatants = childCount(ReplicatedStorage, Keys.Instances.CombatantsFolder),
		ActiveMaps = activeMaps,
		ReplicatedDescendants = #ReplicatedStorage:GetDescendants(),
		PaintOwners = childCount(ReplicatedStorage, Keys.Instances.PaintOwnersFolder),
		LuaHeapKb = gcinfo(),
		TotalMemoryMb = Stats:GetTotalMemoryUsageMb(),
		InstanceCount = Stats.InstanceCount,
	}
end

local function finiteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function QaKit.recordProblems(id: number): { string }
	local problems: { string } = {}
	local folder = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
	local record = if folder ~= nil then folder:FindFirstChild(tostring(id)) else nil
	if record == nil then
		table.insert(problems, "no record")
		return problems
	end
	local hp, maxHp = record:GetAttribute(ATTR.HP), record:GetAttribute(ATTR.MaxHP)
	local ink, maxInk = record:GetAttribute(ATTR.Ink), record:GetAttribute(ATTR.MaxInk)
	for _, entry in { { "HP", hp }, { "MaxHP", maxHp }, { "Ink", ink }, { "MaxInk", maxInk } } do
		if not finiteNumber(entry[2]) then
			table.insert(problems, string.format("%s is %s", tostring(entry[1]), tostring(entry[2])))
		end
	end
	if finiteNumber(hp) and finiteNumber(maxHp) and (hp < 0 or hp > maxHp) then
		table.insert(problems, string.format("HP %s outside 0..%s", tostring(hp), tostring(maxHp)))
	end
	if finiteNumber(ink) and finiteNumber(maxInk) and (ink < 0 or ink > maxInk + 1e-6) then
		table.insert(problems, string.format("Ink %s outside 0..%s", tostring(ink), tostring(maxInk)))
	end
	local state = record:GetAttribute(ATTR.State)
	if not CharacterState.IsValidId(state) then
		table.insert(problems, "State is " .. tostring(state))
	end
	local charge = record:GetAttribute(ATTR.SpecialCharge)
	if charge ~= nil and (not finiteNumber(charge) or charge < 0 or charge > 1 + 1e-6) then
		table.insert(problems, "SpecialCharge is " .. tostring(charge))
	end
	return problems
end

-- True when the vector has only finite components.
function QaKit.finiteVector(value: Vector3?): boolean
	return value ~= nil and finiteNumber(value.X) and finiteNumber(value.Y) and finiteNumber(value.Z)
end

return QaKit
