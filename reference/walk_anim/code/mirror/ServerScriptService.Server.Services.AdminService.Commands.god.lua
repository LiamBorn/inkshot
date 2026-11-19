--!strict
--[[
	Commands/god — toggles "can't be splatted by players" (PLAN §6 Players).
	CharacterService:AddModifier(id, "Invulnerable", math.huge) / RemoveModifier. Modifiers are cleared on
	death and on every new character, so while god mode is on for a combatant it is put back:
	  * on RespawnService.Respawned (every spawn: respawn, SpawnNow, a lobby player's deploy);
	  * when the modifier is removed while the combatant is still alive (a Super Jump cut short mid-flight).
	A combatant that leaves (CharacterService.CombatantRemoving) is forgotten.
	Forced splats (the sea, kill volumes, the kill command) still splat: DamageService:Kill bypasses it.
	The toggle: when every target already has god mode it is switched off for all of them, otherwise on.
	The listeners are connected on first use, per service set (keyed by ctx.Services.RespawnService), so
	requiring this module has no side effects and specs with fake services never touch the live ones.
	Owner: players helper (wave 2), admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md §4.2,
	§4.5 (ctx), §4.6 (guards), §5 (Players).
]]

local Guards = require(script.Parent.Parent.Guards)

local INVULNERABLE = "Invulnerable" -- CharacterState.Modifier.Invulnerable
local NOTE = "the sea and kill volumes still splat"

type Watch = { On: { [number]: boolean } }

-- One watch per service set: ctx.Services.RespawnService -> the combatants with god mode on.
local watches: { [any]: Watch } = {}

local function connect(signal: any, handler: any)
	if type(signal) == "table" and type(signal.Connect) == "function" then
		signal:Connect(handler)
	end
end

local function watchFor(services: any): Watch
	local RespawnService = services.RespawnService
	local existing = watches[RespawnService]
	if existing ~= nil then
		return existing
	end
	local CharacterService = services.CharacterService
	local DamageService = services.DamageService
	local watch: Watch = { On = {} }
	watches[RespawnService] = watch
	connect(RespawnService.Respawned, function(combatant: any)
		local id = if type(combatant) == "table" then combatant.Id else nil
		if type(id) == "number" and watch.On[id] then
			CharacterService:AddModifier(id, INVULNERABLE, math.huge)
		end
	end)
	connect(CharacterService.ModifierChanged, function(combatant: any, name: string, active: boolean)
		local id = if type(combatant) == "table" then combatant.Id else nil
		if name == INVULNERABLE and not active and type(id) == "number" and watch.On[id] and DamageService:IsAlive(id) then
			CharacterService:AddModifier(id, INVULNERABLE, math.huge)
		end
	end)
	connect(CharacterService.CombatantRemoving, function(combatant: any)
		local id = if type(combatant) == "table" then combatant.Id else nil
		if type(id) == "number" then
			watch.On[id] = nil
		end
	end)
	return watch
end

return {
	Name = "god",
	Group = "Players",
	Description = "Toggle god mode: players can't splat them (the sea and kill volumes still do)",
	Order = 115,
	Args = {
		{ Name = "players", Type = "Players", Optional = true, Default = "me" },
	},
	Guards = { Guards.MaxTargets(1, 50) },
	Run = function(ctx: any, targets: { any }): any
		local CharacterService = ctx.Services.CharacterService
		local watch = watchFor(ctx.Services)
		local found: { { Target: any, Id: number } } = {}
		local missing: { any } = {}
		local allOn = true
		for _, target in targets do
			local id = ctx.CombatantOf(target)
			if id == nil then
				table.insert(missing, target)
			else
				table.insert(found, { Target = target, Id = id })
				if not watch.On[id] then
					allOn = false
				end
			end
		end
		if #found == 0 then
			return ctx.Fail("No character yet: %s", ctx.Describe(missing))
		end
		local turnOn = not allOn
		local changed: { any } = {}
		for _, entry in found do
			if turnOn then
				watch.On[entry.Id] = true
				CharacterService:AddModifier(entry.Id, INVULNERABLE, math.huge)
			else
				watch.On[entry.Id] = nil
				CharacterService:RemoveModifier(entry.Id, INVULNERABLE)
			end
			table.insert(changed, entry.Target)
		end
		local text = if turnOn
			then string.format("God mode on for %s (%s)", ctx.Describe(changed), NOTE)
			else string.format("God mode off for %s", ctx.Describe(changed))
		if #missing > 0 then
			return ctx.Lines(text, { "No character yet: " .. ctx.Describe(missing) })
		end
		return ctx.Ok(text)
	end,
}
