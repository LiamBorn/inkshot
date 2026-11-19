--!strict
--[[
	AdminService.PowerEffects: the admin powers' side effects that are not engine hooks (admin dashboard, 2026-10-14).
	Plan: reference/admin_dashboard/PLAN.md §4, §5.2; contract: reference/admin_dashboard/build/CONTRACT.md §2, §3.
	Owner: commands helper, admin dashboard 2026-10-14.

	AdminService.Powers only stores who has which power; the engine hooks (ink, damage, paint, respawn, special,
	movement, aim) read it themselves. What is left is done here, from Powers.Changed and the life-cycle signals:
	  * God: CharacterService's modifier "Invulnerable" (math.huge) stays on while the power is on. It is put on when
	    the power turns on, on every RespawnService.Respawned (modifiers are cleared on death and on every new
	    character) and again when something removes it while the combatant is alive (a Super Jump cut short); it is
	    taken off when the power turns off. Forced splats (the sea, kill volumes, the kill command) still splat.
	    (Until 2026-10-14 this was the god command's own watch; the command now only sets the power.)
	  * Speed / Jump other than 1: MovementValidationService:SetExempt(id, true, "AdminSpeed" / "AdminJump"); back
	    to 1: SetExempt(id, false, reason), only for an exemption this module set. Re-applied on a new combatant
	    (Powers re-fires Changed then) and on every respawn.
	  * Weapon (a weapon id): equipped at once when the combatant is alive (WeaponService:IsImplemented + :Equip(id,
	    { WeaponId, SubWeaponId = "", SpecialId = "" }), as the weapon command does; skipped when it already is the
	    primary), and again on every Respawned (a spawn first re-equips the player's own loadout). Clearing it does
	    nothing here: the unweapon command re-equips the player's own loadout (PowerEffects.equipOwnLoadout), so the
	    command can say whether that worked.
	  * A bot's combatant leaving (CharacterService.CombatantRemoving) -> Powers.ForgetCombatant(id).
	Every handler is a no-op for a combatant without the power: one Powers lookup, nothing else.

	API:
		PowerEffects.Start() -> instance        the live instance over the real services (AdminService:Start; once)
		PowerEffects.Live() -> instance?
		PowerEffects.new({ Services, Powers?, Live? }) -> instance
		    Services: CharacterService, DamageService, RespawnService, MovementValidationService, WeaponService
		    (specs pass fakes). Powers: default AdminService.Powers. Live: ignore Changed events whose player is
		    not a real Player (a spec's fake player run through the live module never reaches a real service).
		instance:Start() / :Stop()               connect / disconnect the four signals
		instance:Apply(player?, combatantId?, name, value)   the Powers.Changed handler
		instance:Respawned(combatant), :ModifierChanged(combatant, name, active), :Removing(combatant)
		instance:Inspect() -> { Started: boolean, Exempt: { [number]: { string } } }
		PowerEffects.equipWeapon(services, combatantId, weaponId, skipIfHeld?) -> (boolean, string?)
		PowerEffects.equipOwnLoadout(services, combatantId, player, readAttribute?) -> (boolean, string?)
		PowerEffects.ownLoadoutsAllowed(services, readAttribute?) -> boolean
	Requiring this module has no side effects; nothing yields.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Powers = require(script.Parent.Powers)

local log = Log.new("Admin")

local PowerEffects = {}

PowerEffects.Invulnerable = "Invulnerable" -- CharacterState.Modifier.Invulnerable
PowerEffects.ExemptReasons = table.freeze({ Speed = "AdminSpeed", Jump = "AdminJump" }) :: { [string]: string }

local INVULNERABLE = PowerEffects.Invulnerable
local EXEMPT_REASONS = PowerEffects.ExemptReasons

local function readLive(name: string): any
	return ReplicatedStorage:GetAttribute(name)
end

--[[
	Whether a player's own loadout may be equipped now: outside a match, or in a "Loadout" mode without an
	AllowedWeapons list (WeaponService's own rule for spawns). Progression / Fixed modes pick the weapons.
]]
function PowerEffects.ownLoadoutsAllowed(services: any, readAttribute: ((name: string) -> any)?): boolean
	local read = readAttribute or readLive
	local phase = read(Keys.MatchAttributes.MatchPhase)
	local phaseName: string? = if type(phase) == "string" then phase else nil
	if not MatchPhases.IsInMatch(phaseName) then
		return true
	end
	local modeId = read(Keys.MatchAttributes.ModeId)
	if type(modeId) ~= "string" then
		return true
	end
	local ok, mode = pcall(function(): any
		local modes = services.ModeService
		return modes:Get(modeId)
	end)
	local rules = if ok and type(mode) == "table" then mode.WeaponRules else nil
	return rules == nil or (rules.Mode == "Loadout" and rules.AllowedWeapons == nil)
end

-- Equips `weaponId` as the primary (the weapon command's call). skipIfHeld: no equip when it already is the primary.
function PowerEffects.equipWeapon(services: any, combatantId: number, weaponId: string, skipIfHeld: boolean?): (boolean, string?)
	local weapons = services.WeaponService
	if not weapons:IsImplemented(weaponId) then
		return false, "can't be equipped yet"
	end
	if skipIfHeld and type(weapons.GetLoadout) == "function" then
		local ok, current = pcall(weapons.GetLoadout, weapons, combatantId)
		if ok and type(current) == "table" and current.WeaponId == weaponId then
			return true, nil
		end
	end
	if weapons:Equip(combatantId, { WeaponId = weaponId, SubWeaponId = "", SpecialId = "" }) then
		return true, nil
	end
	return false, "couldn't be equipped"
end

--[[
	Re-equips a living player's own loadout: what their next spawn would equip (InventoryService:GetSpawnLoadout
	when it exists, else :GetLoadout, the selected one), through WeaponService:EquipSlots. Nothing happens when
	they already carry those slots. Refused when the running mode picks the weapons.
]]
function PowerEffects.equipOwnLoadout(services: any, combatantId: number, player: any, readAttribute: ((name: string) -> any)?): (boolean, string?)
	if not PowerEffects.ownLoadoutsAllowed(services, readAttribute) then
		return false, "this mode picks the weapons"
	end
	local inventory = services.InventoryService
	local weapons = services.WeaponService
	local getter = inventory.GetSpawnLoadout
	if type(getter) ~= "function" then
		getter = inventory.GetLoadout
	end
	local ok, loadout = pcall(getter, inventory, player)
	if not ok or type(loadout) ~= "table" or type(loadout.Primary) ~= "string" then
		return false, "couldn't read their loadout"
	end
	if type(weapons.GetSlots) == "function" then
		local read, current = pcall(weapons.GetSlots, weapons, combatantId)
		if
			read
			and type(current) == "table"
			and current.Primary == loadout.Primary
			and current.Secondary == loadout.Secondary
			and current.Utility == loadout.Utility
		then
			return true, nil
		end
	end
	local called, equipped = pcall(weapons.EquipSlots, weapons, combatantId, loadout)
	if not called then
		log:Warn("re-equipping %s's loadout failed: %s", tostring(player and player.Name), tostring(equipped))
		return false, "couldn't equip their loadout"
	end
	return equipped == true, if equipped == true then nil else "couldn't equip their loadout"
end

export type Options = {
	Services: any,
	Powers: any?,
	Live: boolean?,
}

function PowerEffects.new(options: Options): any
	local services = options.Services
	local store = options.Powers or Powers
	local live = options.Live == true
	local instance: any = {}
	local connections: { any } = {}
	local exempt: { [number]: { [string]: boolean } } = {}
	local started = false

	-- The power `name` of a combatant record (a player's from their session table, a bot's from its own).
	local function powerOf(combatant: any, name: string): any
		if type(combatant) ~= "table" then
			return nil
		end
		local player = combatant.Player
		if player ~= nil then
			local ok, value = pcall(function(): any
				return store.ForPlayer(player)[name]
			end)
			return if ok then value else nil
		end
		return store.Get(combatant.Id, name)
	end

	local function exists(id: number): boolean
		return services.CharacterService:GetCombatant(id) ~= nil
	end

	local function alive(id: number): boolean
		return services.DamageService:IsAlive(id) == true
	end

	local function setExempt(id: number, reason: string, on: boolean)
		local held = exempt[id]
		if on then
			if held == nil then
				held = {}
				exempt[id] = held
			end
			(held :: any)[reason] = true
			services.MovementValidationService:SetExempt(id, true, reason)
		elseif held ~= nil and held[reason] then
			held[reason] = nil
			if next(held) == nil then
				exempt[id] = nil
			end
			services.MovementValidationService:SetExempt(id, false, reason)
		end
	end

	local function safely(what: string, fn: (...any) -> (), ...: any)
		local ok, problem = pcall(fn, ...)
		if not ok then
			log:Warn("PowerEffects %s failed: %s", what, tostring(problem))
		end
	end

	-- Powers.Changed (also re-fired for every power when a player gets a new combatant).
	function instance.Apply(_self: any, player: any, combatantId: any, name: string, value: any)
		if live and player ~= nil and typeof(player) ~= "Instance" then
			return
		end
		if type(combatantId) ~= "number" then
			return -- the lobby: nothing to do until the deploy gives them a combatant
		end
		if name == "God" then
			if not exists(combatantId) then
				return
			end
			if value == true then
				services.CharacterService:AddModifier(combatantId, INVULNERABLE, math.huge)
			else
				services.CharacterService:RemoveModifier(combatantId, INVULNERABLE)
			end
		elseif EXEMPT_REASONS[name] ~= nil then
			if value ~= nil and not exists(combatantId) then
				return
			end
			setExempt(combatantId, EXEMPT_REASONS[name], value ~= nil)
		elseif name == "Weapon" then
			if type(value) == "string" and exists(combatantId) and alive(combatantId) then
				PowerEffects.equipWeapon(services, combatantId, value, true)
			end
		end
	end

	-- RespawnService.Respawned: every spawn (initial, respawn, SpawnNow, a lobby player's deploy).
	function instance.Respawned(_self: any, combatant: any)
		local id = if type(combatant) == "table" then combatant.Id else nil
		if type(id) ~= "number" then
			return
		end
		if powerOf(combatant, "God") == true then
			services.CharacterService:AddModifier(id, INVULNERABLE, math.huge)
		end
		for name, reason in EXEMPT_REASONS do
			if powerOf(combatant, name) ~= nil then
				setExempt(id, reason, true)
			end
		end
		local weapon = powerOf(combatant, "Weapon")
		if type(weapon) == "string" then
			PowerEffects.equipWeapon(services, id, weapon, true)
		end
	end

	-- CharacterService.ModifierChanged: god mode survives something else removing the modifier while alive.
	function instance.ModifierChanged(_self: any, combatant: any, name: string, active: boolean)
		if name ~= INVULNERABLE or active then
			return
		end
		local id = if type(combatant) == "table" then combatant.Id else nil
		if type(id) == "number" and powerOf(combatant, "God") == true and alive(id) then
			services.CharacterService:AddModifier(id, INVULNERABLE, math.huge)
		end
	end

	-- CharacterService.CombatantRemoving: a bot's powers end with it; a player's stay on the player.
	function instance.Removing(_self: any, combatant: any)
		local id = if type(combatant) == "table" then combatant.Id else nil
		if type(id) ~= "number" then
			return
		end
		exempt[id] = nil
		if combatant.Player == nil then
			store.ForgetCombatant(id)
		end
	end

	local function connect(signal: any, handler: (...any) -> ())
		if signal ~= nil and (type(signal) == "table" or typeof(signal) == "RBXScriptSignal") then
			table.insert(connections, signal:Connect(handler))
		end
	end

	function instance.Start(self: any)
		if started then
			return
		end
		started = true
		connect(store.Changed, function(player: any, combatantId: any, name: string, value: any)
			safely("Changed " .. tostring(name), self.Apply, self, player, combatantId, name, value)
		end)
		connect(services.RespawnService.Respawned, function(combatant: any)
			safely("Respawned", self.Respawned, self, combatant)
		end)
		local characters = services.CharacterService
		connect(characters.ModifierChanged, function(combatant: any, name: string, active: boolean)
			safely("ModifierChanged", self.ModifierChanged, self, combatant, name, active)
		end)
		connect(characters.CombatantRemoving, function(combatant: any)
			safely("CombatantRemoving", self.Removing, self, combatant)
		end)
	end

	function instance.Stop(_self: any)
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		started = false
	end

	function instance.Inspect(_self: any): { [string]: any }
		local out: { [number]: { string } } = {}
		for id, reasons in exempt do
			local list = {}
			for reason in reasons do
				table.insert(list, reason)
			end
			table.sort(list)
			out[id] = list
		end
		return { Started = started, Exempt = out }
	end

	return instance
end

-- The real services, required on first use (Start runs from AdminService:Start, after every service's Init).
local function liveServices(): any
	local folder: Instance = (script.Parent :: Instance).Parent :: Instance -- ServerScriptService.Server.Services
	local cache: { [string]: any } = {}
	return setmetatable({}, {
		__index = function(_, name: string): any
			local cached = cache[name]
			if cached ~= nil then
				return cached
			end
			local module = folder:FindFirstChild(name)
			if module == nil or not module:IsA("ModuleScript") then
				return nil
			end
			local value = (require :: any)(module)
			cache[name] = value
			return value
		end,
	})
end

local liveInstance: any = nil

function PowerEffects.Start(): any
	if liveInstance == nil then
		liveInstance = PowerEffects.new({ Services = liveServices(), Live = true })
	end
	liveInstance:Start()
	return liveInstance
end

function PowerEffects.Live(): any
	return liveInstance
end

return PowerEffects
