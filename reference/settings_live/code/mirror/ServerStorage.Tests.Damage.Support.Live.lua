--!strict
--[[
	Live — helpers for the Damage integration specs that run inside the game VM of a playtest
	(DevBridge "RunTests"): the live-server check, polling, the character models of a combatant (by the
	contract attribute Keys.CharacterAttributes.CombatantId, so players' and bots' rigs both count),
	and a recorder of the live services' signals for a set of combatants.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)

local Live = {}

Live.TIMEOUT = 12 -- seconds any single wait may take (LoadCharacter can be slow in Studio)

function Live.isLive(): boolean
	return RunService:IsRunning()
		and RunService:IsServer()
		and ServerScriptService.Server:GetAttribute(Keys.BootAttributes.BootState) == "Ready"
end

-- Polls `predicate` until it is true or `timeout` passes; returns whether it became true.
function Live.waitFor(predicate: () -> boolean, timeout: number?): boolean
	local deadline = os.clock() + (timeout or Live.TIMEOUT)
	while os.clock() < deadline do
		if predicate() then
			return true
		end
		task.wait(0.05)
	end
	return predicate()
end

-- Every character model in the Workspace that belongs to the combatant (a duplicate makes this 2).
function Live.characterModels(combatantId: number): { Model }
	local found: { Model } = {}
	for _, descendant in Workspace:GetDescendants() do
		if descendant:IsA("Model") and descendant:GetAttribute(Keys.CharacterAttributes.CombatantId) == combatantId then
			table.insert(found, descendant)
		end
	end
	return found
end

export type SpawnRecord = { At: number, RootCFrame: CFrame? }

export type Recorder = {
	Respawns: { [number]: { SpawnRecord } },
	Eliminations: { [number]: { any } },
	Characters: { [number]: number }, -- CharacterSpawned count
	Track: (self: Recorder, id: number) -> (),
	RespawnCount: (self: Recorder, id: number) -> number,
	EliminationCount: (self: Recorder, id: number) -> number,
	Disconnect: (self: Recorder) -> (),
}

--[[
	Records, for the tracked combatant ids: every Respawned (time and the root CFrame at that moment,
	i.e. where the spawn put it), every Eliminated event, and every CharacterSpawned.
]]
function Live.recorder(characters: any, damage: any, respawn: any): Recorder
	local tracked: { [number]: boolean } = {}
	local connections: { any } = {}
	local recorder: Recorder
	recorder = {
		Respawns = {},
		Eliminations = {},
		Characters = {},
		Track = function(_self: Recorder, id: number)
			tracked[id] = true
			recorder.Respawns[id] = recorder.Respawns[id] or {}
			recorder.Eliminations[id] = recorder.Eliminations[id] or {}
			recorder.Characters[id] = recorder.Characters[id] or 0
		end,
		RespawnCount = function(_self: Recorder, id: number): number
			return #(recorder.Respawns[id] or {})
		end,
		EliminationCount = function(_self: Recorder, id: number): number
			return #(recorder.Eliminations[id] or {})
		end,
		Disconnect = function(_self: Recorder)
			for _, connection in connections do
				connection:Disconnect()
			end
			table.clear(connections)
		end,
	}
	table.insert(
		connections,
		respawn.Respawned:Connect(function(combatant: any)
			if tracked[combatant.Id] then
				local root = characters:GetRootPart(combatant.Id)
				table.insert(recorder.Respawns[combatant.Id], {
					At = os.clock(),
					RootCFrame = if root ~= nil then root.CFrame else nil,
				})
			end
		end)
	)
	table.insert(
		connections,
		damage.Eliminated:Connect(function(event: any)
			if tracked[event.VictimId] then
				table.insert(recorder.Eliminations[event.VictimId], event)
			end
		end)
	)
	table.insert(
		connections,
		characters.CharacterSpawned:Connect(function(combatant: any)
			if tracked[combatant.Id] then
				recorder.Characters[combatant.Id] += 1
			end
		end)
	)
	return recorder
end

return Live
