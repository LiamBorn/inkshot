--!strict
--[[
	AdminTuning — the local player's admin weapon powers on the client (admin dashboard, 2026-10-14; plan
	reference/admin_dashboard/PLAN.md §5.2 N1 / N2 / N11; contract reference/admin_dashboard/build/CONTRACT.md §2).
	Pure helpers of WeaponController (and specs). It reads the Player attributes AdminService.Powers writes:
	AdminInfInk (true / nil) and AdminFireRate (a number / nil = 1). Without them every helper is a no-op.

		AdminTuning.infiniteInk(player?): boolean                 AdminInfInk is on (default: Players.LocalPlayer)
		AdminTuning.ink(predicted, player?): number                the tank to show and gate shots with (full with AdminInfInk)
		AdminTuning.fireRate(player?): number                     AdminFireRate clamped to 1..MaxFireRate (1 = off)
		AdminTuning.key(rate): string                             "" at 1x, else "|fr=<rate>" (WeaponController's rebuild key)
		AdminTuning.applyFireRate(definition, rate): definition   the client cadence / rate (a copy; see below)
		AdminTuning.decodeBlast(value): (number?, Vector3?)       a record's AdminBlast "seq|x|y|z" (WeaponService.AdminBlast)
		AdminTuning.watchBlasts(onBlast, folder?): () -> ()       calls onBlast(record, position) for every new AdminBlast of
		                                                          every combatant record; returns the disconnect (one
		                                                          connection per record, dropped when it leaves the folder)
	Fire rate: the server divides every spacing it checks by the rate (WeaponService), so the client only ever shortens
	the spacing its archetypes fire on: FireInterval for Shooter / Blaster / Slosher / Splatling / Dualies, and a burst
	weapon's Burst.ShotInterval (its FireInterval also tells bursts apart on both sides, so it stays: bursts fire faster
	inside, at the normal pace between). Charger and Roller keep their numbers (the server's charge-start and roll rules
	read FireInterval): they fire at the normal rate, which the server always accepts.
	Owner: admin dashboard weapons helper (2026-10-14).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)

local AdminTuning = {}

AdminTuning.InfInkAttribute = "AdminInfInk"
AdminTuning.FireRateAttribute = "AdminFireRate"
AdminTuning.BlastAttribute = "AdminBlast"
AdminTuning.MaxFireRate = 3

-- The Ink RPG's fireball size (WeaponConfig InkRPG.Blaster.ExplosionFxRadius): the Explosive power plays the same one.
AdminTuning.BlastFxRadius = (function(): number
	local rpg: any = WeaponData.Get("InkRPG")
	local block: any = if rpg ~= nil then rpg.Blaster else nil
	local radius = if type(block) == "table" then block.ExplosionFxRadius else nil
	return if type(radius) == "number" then radius else 12
end)()

-- Archetypes whose client cadence is FireInterval alone (the server reads it only through the rate check).
local SCALED: { [string]: boolean } = {
	Shooter = true,
	Blaster = true,
	Slosher = true,
	Splatling = true,
	Dualies = true,
}

local function holder(player: any): any
	if player ~= nil then
		return player
	end
	return Players.LocalPlayer
end

function AdminTuning.infiniteInk(player: any?): boolean
	local who = holder(player)
	return who ~= nil and who:GetAttribute(AdminTuning.InfInkAttribute) == true
end

function AdminTuning.ink(predicted: number, player: any?): number
	if AdminTuning.infiniteInk(player) then
		return math.max(predicted, PlayerConfig.Ink.Max)
	end
	return predicted
end

function AdminTuning.fireRate(player: any?): number
	local who = holder(player)
	local value = if who ~= nil then who:GetAttribute(AdminTuning.FireRateAttribute) else nil
	if type(value) ~= "number" or value ~= value then
		return 1
	end
	return math.clamp(value, 1, AdminTuning.MaxFireRate)
end

function AdminTuning.key(rate: number): string
	if rate == 1 then
		return ""
	end
	return string.format("|fr=%.4f", rate)
end

function AdminTuning.applyFireRate(definition: any, rate: number): any
	if type(definition) ~= "table" or not (rate > 1) or not SCALED[definition.Archetype] then
		return definition
	end
	local copy = table.clone(definition)
	local burst = definition.Burst
	if type(burst) == "table" and type(burst.Shots) == "number" and burst.Shots >= 2 and type(burst.ShotInterval) == "number" then
		local faster = table.clone(burst)
		faster.ShotInterval = burst.ShotInterval / rate
		copy.Burst = table.freeze(faster)
	elseif type(definition.FireInterval) == "number" then
		copy.FireInterval = definition.FireInterval / rate
	end
	return table.freeze(copy)
end

local NUMBER = "(%-?%d+%.?%d*)"
local BLAST_PATTERN = "^(%d+)|" .. NUMBER .. "|" .. NUMBER .. "|" .. NUMBER .. "$"

function AdminTuning.decodeBlast(value: any): (number?, Vector3?)
	if type(value) ~= "string" then
		return nil, nil
	end
	local seq, x, y, z = string.match(value, BLAST_PATTERN)
	local n, px, py, pz = tonumber(seq), tonumber(x), tonumber(y), tonumber(z)
	if n == nil or px == nil or py == nil or pz == nil then
		return nil, nil
	end
	return n, Vector3.new(px, py, pz)
end

function AdminTuning.watchBlasts(onBlast: (record: Instance, position: Vector3) -> (), folder: Instance?): () -> ()
	local connections: { RBXScriptConnection } = {}
	-- (2026-10-14, review #12) one connection per record, dropped when the record leaves the folder: bots respawn as
	-- new records, so a session-long list of them would only grow
	local perRecord: { [Instance]: RBXScriptConnection } = {}
	local alive = true
	local function watch(record: Instance)
		if perRecord[record] ~= nil then
			return
		end
		perRecord[record] = record:GetAttributeChangedSignal(AdminTuning.BlastAttribute):Connect(function()
			local _, position = AdminTuning.decodeBlast(record:GetAttribute(AdminTuning.BlastAttribute))
			if position ~= nil then
				onBlast(record, position)
			end
		end)
	end
	local function drop(record: Instance)
		local connection = perRecord[record]
		if connection ~= nil then
			perRecord[record] = nil
			connection:Disconnect()
		end
	end
	local function attach(container: Instance)
		for _, record in container:GetChildren() do
			watch(record)
		end
		table.insert(connections, container.ChildAdded:Connect(watch))
		table.insert(connections, container.ChildRemoved:Connect(drop))
	end
	if folder ~= nil then
		attach(folder)
	else
		local found = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
		if found ~= nil then
			attach(found)
		else
			task.spawn(function()
				local waited = ReplicatedStorage:WaitForChild(Keys.Instances.CombatantsFolder, math.huge)
				if alive and waited ~= nil then
					attach(waited)
				end
			end)
		end
	end
	return function()
		alive = false
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		for _, connection in perRecord do
			connection:Disconnect()
		end
		table.clear(perRecord)
	end
end

return table.freeze(AdminTuning)
