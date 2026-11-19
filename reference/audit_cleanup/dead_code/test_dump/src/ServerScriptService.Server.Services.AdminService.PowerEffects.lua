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
	(review fix 2026-10-14; reference/admin_dashboard/build/live/review/FINDINGS.md #1 #3 #4 #10 #11)
	  * Speed / Jump exempt only an IsAdmin player (or a bot) whose scale is above 1: a slow-down never does, and a
	    non-admin target keeps the movement checks (the server never trusts their client to apply the scale).
	  * The Weapon re-equip (Changed on a new body, Respawned) only where own loadouts are allowed (ownLoadoutsAllowed:
	    Gun Game / Fixed weapon modes pick the weapons). The weapon command's own equip is not affected.
	  * One-life weapons: PowerEffects.armOneLife(player, id) arms a lobby player's gun for their next life only (the
	    weapon command's "until spawn"); the deploy's Respawned equips it and clears the power.
	  * The last IsAdmin player leaving (Players.PlayerRemoving, live instance): the server-wide match tools go back
	    (MatchService:ResumeClock, BotService:SetFrozen(false), RotationService:SetRoundsEnabled(true)), one [Admin] line.
	  * Any player leaving: every admin spectating them stops (Powers Spectate cleared).
	(live check 2026-10-14; reference/admin_dashboard/build/live/match/RESULTS.md §9) After a spawn the Weapon gun is checked
	again once that spawn's handlers are done (SettleWeapon through Options.Defer, default task.defer): WeaponService's own
	spawn equip (the Equip frame's slots for the match, or the selected loadout) runs after Respawned and replaced it (a
	splat or a lobby deploy left the player holding the Equip frame's gun). A one-life weapon ends in that later step.

	API:
		PowerEffects.Start() -> instance        the live instance over the real services (AdminService:Start; once)
		PowerEffects.Live() -> instance?
		PowerEffects.new({ Services, Powers?, Live?, GetPlayers?, ReadAttribute? }) -> instance
		    Services: CharacterService, DamageService, RespawnService, MovementValidationService, WeaponService
		    (+ ModeService, MatchService, BotService, RotationService when used; specs pass fakes). Powers: default
		    AdminService.Powers. Live: ignore Changed events whose player is not a real Player (a spec's fake player
		    run through the live module never reaches a real service) and listen to Players.PlayerRemoving.
		    GetPlayers: default Players:GetPlayers. ReadAttribute: the match attributes (default ReplicatedStorage).
		    Defer (live check 2026-10-14): runs a spawn's Weapon re-check later (default task.defer; specs run it at once).
		instance:Start() / :Stop()               connect / disconnect the signals
		instance:Apply(player?, combatantId?, name, value)   the Powers.Changed handler
		instance:Respawned(combatant), :ModifierChanged(combatant, name, active), :Removing(combatant)
		instance:SettleWeapon(combatant, weapon)   (live check 2026-10-14) the Weapon re-check after a spawn's handlers
		instance:PlayerLeft(player) -> { string }   the PlayerRemoving handler; returns what it released
		instance:Inspect() -> { Started: boolean, Exempt: { [number]: { string } } }
		PowerEffects.equipWeapon(services, combatantId, weaponId, skipIfHeld?) -> (boolean, string?)
		PowerEffects.equipOwnLoadout(services, combatantId, player, readAttribute?) -> (boolean, string?)
		PowerEffects.ownLoadoutsAllowed(services, readAttribute?) -> boolean
		PowerEffects.isAdmin(player?) -> boolean, PowerEffects.mayExempt(player?, scale) -> boolean
		PowerEffects.armOneLife(player, weaponId), PowerEffects.clearOneLife(player), PowerEffects.oneLifeOf(player)
	Requiring this module has no side effects; nothing yields.
]]

local Players = game:GetService("Players")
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
local IS_ADMIN = Keys.PlayerAttributes.IsAdmin
local DEPLOYED = Keys.PlayerAttributes.Deployed

local function readLive(name: string): any
	return ReplicatedStorage:GetAttribute(name)
end

-- (review fix 2026-10-14) a player the server marked IsAdmin (a fake player's GetAttribute works too); nil = false
function PowerEffects.isAdmin(player: any): boolean
	if player == nil then
		return false
	end
	local ok, value = pcall(function(): any
		return player:GetAttribute(IS_ADMIN)
	end)
	return ok and value == true
end

-- (review fix 2026-10-14, #3) Whether a Speed / Jump `scale` may exempt from the movement checks: above 1, and only
-- for an IsAdmin player or a bot (player nil). A slow-down or a non-admin player keeps every check.
function PowerEffects.mayExempt(player: any, scale: any): boolean
	if type(scale) ~= "number" or not (scale > 1) then
		return false
	end
	return player == nil or PowerEffects.isAdmin(player)
end

-- (review fix 2026-10-14, #4) Lobby players' one-life weapons: UserId -> the weapon id armed for their next life.
local oneLife: { [number]: string } = {}

-- Arms `weaponId` for a lobby player's next life only: the Weapon power is set (the deploy's Respawned equips it) and
-- cleared again by that Respawned, so the spawn after that brings their own loadout back.
function PowerEffects.armOneLife(player: any, weaponId: string, store: any?)
	oneLife[player.UserId] = weaponId
	local target = store or Powers
	target.SetForPlayer(player, "Weapon", weaponId)
end

-- Forgets a one-life arming (the Weapon power itself is left as it is).
function PowerEffects.clearOneLife(player: any)
	oneLife[player.UserId] = nil
end

function PowerEffects.oneLifeOf(player: any): string?
	return oneLife[player.UserId]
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
	GetPlayers: (() -> { any })?, -- (review fix 2026-10-14) default Players:GetPlayers
	ReadAttribute: ((name: string) -> any)?, -- (review fix 2026-10-14) the match attributes; default ReplicatedStorage
	Defer: ((fn: () -> ()) -> ())?, -- (live check 2026-10-14) a spawn's Weapon re-check; default task.defer
}

function PowerEffects.new(options: Options): any
	local services = options.Services
	local store = options.Powers or Powers
	local live = options.Live == true
	local getPlayers = options.GetPlayers or function(): { any }
		return Players:GetPlayers()
	end
	local readAttribute = options.ReadAttribute
	local defer = options.Defer or function(fn: () -> ())
		task.defer(fn)
	end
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
			-- (review fix 2026-10-14, #3) only an admin (or a bot) speeding up is exempt; anything else clears ours
			local on = PowerEffects.mayExempt(player, value)
			if on and not exists(combatantId) then
				return
			end
			setExempt(combatantId, EXEMPT_REASONS[name], on)
		elseif name == "Weapon" then
			if
				type(value) == "string"
				and exists(combatantId)
				and alive(combatantId)
				and PowerEffects.ownLoadoutsAllowed(services, readAttribute) -- (review fix 2026-10-14, #11)
			then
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
			-- (review fix 2026-10-14, #3) an admin (or a bot) speeding up only
			if PowerEffects.mayExempt(combatant.Player, powerOf(combatant, name)) then
				setExempt(id, reason, true)
			end
		end
		local weapon = powerOf(combatant, "Weapon")
		if type(weapon) == "string" then
			-- (review fix 2026-10-14, #11) a mode that picks the weapons keeps them
			if PowerEffects.ownLoadoutsAllowed(services, readAttribute) then
				PowerEffects.equipWeapon(services, id, weapon, true)
			end
			-- (live check 2026-10-14) WeaponService's own spawn equip (its CharacterSpawned handler) can come after this
			-- signal and replace the gun: measured live, Respawned with the old Sniper still held (skipped), then the
			-- Equip frame's Burst Rifle. So the gun is checked again once this spawn's handlers are done.
			defer(function()
				safely("SettleWeapon", instance.SettleWeapon, instance, combatant, weapon)
			end)
		end
	end

	-- (live check 2026-10-14) A spawn's Weapon re-check, after its handlers: the power's gun is the primary again where
	-- own loadouts are allowed (skipped when it already is), then a one-life weapon (a lobby player's "until spawn")
	-- ends with this life. Nothing happens when the power changed meanwhile or the combatant is gone or splatted.
	function instance.SettleWeapon(_self: any, combatant: any, weapon: string)
		local id = combatant.Id
		if powerOf(combatant, "Weapon") ~= weapon or not exists(id) or not alive(id) then
			return
		end
		-- (review fix 2026-10-14, #11) a mode that picks the weapons keeps them
		if PowerEffects.ownLoadoutsAllowed(services, readAttribute) then
			PowerEffects.equipWeapon(services, id, weapon, true)
		end
		-- (review fix 2026-10-14, #4) a one-life weapon (a lobby player's "until spawn") ends with this life
		local player = combatant.Player
		if player ~= nil and oneLife[player.UserId] ~= nil then
			local ok, deployed = pcall(function(): any
				return player:GetAttribute(DEPLOYED)
			end)
			if not (ok and deployed == false) then -- a spawn that lands in the lobby is not their life yet
				oneLife[player.UserId] = nil
				if store.ForPlayer(player).Weapon == weapon then
					store.SetForPlayer(player, "Weapon", nil)
				end
			end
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

	-- (review fix 2026-10-14, #1) The server-wide match tools an admin switched on go back to normal. Each call is
	-- guarded; returns what changed ("clock resumed", "bots moving", "rounds on").
	local function releaseMatchTools(): { string }
		local released: { string } = {}
		local function try(label: string, serviceName: string, isOn: string, isOnWanted: boolean, set: string, arg: any?)
			local ok, problem = pcall(function()
				local service = services[serviceName]
				if type(service) ~= "table" or type(service[isOn]) ~= "function" or type(service[set]) ~= "function" then
					return
				end
				if (service[isOn](service) == true) ~= isOnWanted then
					return -- already normal
				end
				if arg == nil then
					service[set](service)
				else
					service[set](service, arg)
				end
				table.insert(released, label)
			end)
			if not ok then
				log:Warn("releasing %s failed: %s", label, tostring(problem))
			end
		end
		try("clock resumed", "MatchService", "IsClockPaused", true, "ResumeClock")
		try("bots moving", "BotService", "IsFrozen", true, "SetFrozen", false)
		try("rounds on", "RotationService", "AreRoundsEnabled", false, "SetRoundsEnabled", true)
		return released
	end

	-- (review fix 2026-10-14) Players.PlayerRemoving: admins watching the leaver stop (#10); their one-life weapon is
	-- forgotten; the last IsAdmin player leaving releases the match tools (#1). Returns what was released.
	function instance.PlayerLeft(_self: any, player: any): { string }
		if player == nil then
			return {}
		end
		oneLife[player.UserId] = nil
		local watched = string.format("%d", player.UserId)
		local adminLeft = PowerEffects.isAdmin(player)
		local otherAdmin = false
		for _, other in getPlayers() do
			if other ~= player then
				if PowerEffects.isAdmin(other) then
					otherAdmin = true
				end
				local ok, spectating = pcall(function(): any
					return store.ForPlayer(other).Spectate
				end)
				if ok and spectating == watched then
					safely("Spectate clear", store.SetForPlayer, other, "Spectate", nil)
				end
			end
		end
		if not adminLeft or otherAdmin then
			return {}
		end
		local released = releaseMatchTools()
		if #released > 0 then
			log:Info("the last admin (%s) left: %s", tostring(player.Name), table.concat(released, ", "))
		end
		return released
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
		if live then
			-- (review fix 2026-10-14) leavers: spectators stop, the last admin releases the match tools
			connect(Players.PlayerRemoving, function(player: Player)
				safely("PlayerRemoving", self.PlayerLeft, self, player)
			end)
		end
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
