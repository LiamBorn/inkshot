--!strict
--[[
	AdminService.Powers: who has which admin power (admin dashboard, 2026-10-14).
	Plan: reference/admin_dashboard/PLAN.md §5.2; contract: reference/admin_dashboard/build/CONTRACT.md §2.

	A pure state store. It requires nothing but Players and has no side effects until Start(), so engine
	services (WeaponService, CharacterService, PaintService, DamageService, RespawnService, SpecialService,
	MovementValidationService...) can require it directly and specs can use it with fake ids.

	Powers live on the PLAYER for the server session (D2 A), not on the body. They survive the lobby, new rounds
	and respawns, and end when the player leaves. The lobby has no combatant, so a power set there is simply
	there when the next combatant appears (armed until deploy). Bots have no Player: their powers are keyed by
	CombatantId and forgotten with the combatant (ForgetCombatant).

	Every player power is mirrored to a Player attribute ("Admin" .. name) so clients (movement, aim, the
	dashboard) can read it: flags as true / nil, scales as a number / nil (1 = off), text as a string / nil.

	Reading (engine hooks, every frame / shot is fine: table lookups only):
		Powers.Has(combatantId, name) -> boolean           a Flag power is on
		Powers.Scale(combatantId, name) -> number          a Scale power (1 when off)
		Powers.Text(combatantId, name) -> string?          a Text power
		Powers.Any(combatantId) -> boolean                 any power on
		Powers.ForPlayer(player) -> { [string]: any }      a copy of a player's powers
	Writing (admin commands only):
		Powers.SetForPlayer(player, name, value) -> boolean       value: true/false, number, string or nil
		Powers.SetForCombatant(combatantId, name, value) -> boolean   bots (or a player's current combatant)
		Powers.ForgetCombatant(combatantId), Powers.ForgetPlayer(player)
	Rewards (D6 A: an admin who used a power in a round earns nothing for it):
		Powers.UsedThisRound(player) -> boolean, Powers.ResetRound()
		(audit 2026-11-12, D3 / server_meta#9) every player counts, admin or not: a non-admin an admin gave a power earns
		nothing for that round either (this reverses the review fix of 2026-10-14). Spectate (watching) is not using a power.
	(audit 2026-11-12, D3 / server_meta#8 #9) Powers.ClearAll(exceptAdmins?) -> number   turns every power off (every
		player's, or only the non-admins' and bots', and every bot's), each through SetForPlayer / SetForCombatant so the effects
		undo: AdminService calls it when a ranked match starts and (exceptAdmins) when the last admin leaves.
	Signals:
		Powers.Changed: RBXScriptSignal (player: Player?, combatantId: number?, name: string, value: any)
	Lifecycle:
		Powers.Start()  tracks each player's CombatantId attribute (call once, from AdminService:Start)
		Powers._Reset() specs only
]]

local Players = game:GetService("Players")

local Powers = {}

export type Kind = "Flag" | "Scale" | "Text"

-- The powers and how each is read. Ranges for scales are enforced by the commands' Number args; Clamp is a last
-- guard here so a bad write can never reach a hook.
Powers.Kinds = {
	InfInk = "Flag", -- no ink cost, magazines stay full (CharacterService.TryConsumeInk, WeaponService)
	Explosive = "Flag", -- every shot that lands explodes (WeaponService.AdminBlast)
	Speed = "Scale", -- move speed x0.5..3 (client driver; server: movement exemption)
	Jump = "Scale", -- jump height x1..4 (client driver; server: movement exemption)
	FireRate = "Scale", -- fire interval / 1..3 (WeaponService + WeaponController)
	AutoAim = "Flag", -- full aim assist on mouse (client AimSolver)
	OneShot = "Flag", -- weapon / bomb hits splat (DamageService.ApplyDamage)
	FastRespawn = "Flag", -- respawn ready at once, auto in 1.5 s (RespawnService)
	InfSpecial = "Flag", -- special always charged, no lock (SpecialService)
	BigInk = "Flag", -- paint radius x2 (PaintService.Paint)
	God = "Flag", -- the god command's state (it also keeps the Invulnerable modifier on)
	Weapon = "Text", -- weapon id to spawn with until changed (WeaponService / the weapon command)
	Spectate = "Text", -- UserId (as a string) of the player this admin's camera follows (client only)
} :: { [string]: Kind }

Powers.Clamp = {
	Speed = { 0.5, 3 },
	Jump = { 1, 4 },
	FireRate = { 1, 3 },
} :: { [string]: { number } }

local ATTRIBUTE_PREFIX = "Admin"
function Powers.Attribute(name: string): string
	return ATTRIBUTE_PREFIX .. name
end

local byUser: { [number]: { [string]: any } } = {} -- UserId -> powers (players, the session)
local byCombatant: { [number]: { [string]: any } } = {} -- CombatantId -> powers (bots)
local owner: { [number]: number } = {} -- CombatantId -> UserId (players' current combatant)
local playerOf: { [number]: Player } = {} -- UserId -> Player
local usedThisRound: { [number]: boolean } = {}
local started = false
local connections: { RBXScriptConnection } = {}
local perPlayer: { [number]: RBXScriptConnection } = {} -- UserId -> their CombatantId watch

local changedEvent = Instance.new("BindableEvent")
Powers.Changed = changedEvent.Event

local function normalize(name: string, value: any): any
	local kind = Powers.Kinds[name]
	if kind == "Flag" then
		return if value == true then true else nil
	elseif kind == "Scale" then
		if type(value) ~= "number" or value ~= value then
			return nil
		end
		local range = Powers.Clamp[name]
		local v = if range then math.clamp(value, range[1], range[2]) else value
		return if math.abs(v - 1) < 1e-6 then nil else v
	elseif kind == "Text" then
		return if type(value) == "string" and value ~= "" then value else nil
	end
	return nil
end

-- the table that holds this combatant's powers (a player's session table, or the bot's own)
local function tableFor(combatantId: number?): { [string]: any }?
	if type(combatantId) ~= "number" then
		return nil
	end
	local userId = owner[combatantId]
	if userId == nil and not started then
		-- Start() hasn't run (specs, early boot): find the player by attribute
		for _, player in Players:GetPlayers() do
			if player:GetAttribute("CombatantId") == combatantId then
				userId = player.UserId
				break
			end
		end
	end
	if userId ~= nil then
		return byUser[userId]
	end
	return byCombatant[combatantId]
end

function Powers.Get(combatantId: number?, name: string): any
	local t = tableFor(combatantId)
	return if t then t[name] else nil
end

function Powers.Has(combatantId: number?, name: string): boolean
	return Powers.Get(combatantId, name) == true
end

function Powers.Scale(combatantId: number?, name: string): number
	local v = Powers.Get(combatantId, name)
	return if type(v) == "number" then v else 1
end

function Powers.Text(combatantId: number?, name: string): string?
	local v = Powers.Get(combatantId, name)
	return if type(v) == "string" then v else nil
end

function Powers.Any(combatantId: number?): boolean
	local t = tableFor(combatantId)
	return t ~= nil and next(t) ~= nil
end

function Powers.ForPlayer(player: Player): { [string]: any }
	return table.clone(byUser[player.UserId] or {})
end

function Powers.CombatantOf(player: Player): number?
	for id, userId in owner do
		if userId == player.UserId then
			return id
		end
	end
	local id = player:GetAttribute("CombatantId")
	return if type(id) == "number" then id else nil
end

function Powers.SetForPlayer(player: Player, name: string, value: any): boolean
	if Powers.Kinds[name] == nil then
		return false
	end
	local v = normalize(name, value)
	local t = byUser[player.UserId]
	if t == nil then
		t = {}
		byUser[player.UserId] = t
	end
	playerOf[player.UserId] = player
	t[name] = v
	if v ~= nil and name ~= "Spectate" then
		usedThisRound[player.UserId] = true
	end
	player:SetAttribute(Powers.Attribute(name), v)
	changedEvent:Fire(player, Powers.CombatantOf(player), name, v)
	return true
end

function Powers.SetForCombatant(combatantId: number, name: string, value: any): boolean
	if Powers.Kinds[name] == nil or type(combatantId) ~= "number" then
		return false
	end
	local userId = owner[combatantId]
	if userId ~= nil and playerOf[userId] ~= nil then
		return Powers.SetForPlayer(playerOf[userId], name, value)
	end
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("CombatantId") == combatantId then
			return Powers.SetForPlayer(player, name, value)
		end
	end
	local v = normalize(name, value)
	local t = byCombatant[combatantId]
	if t == nil then
		t = {}
		byCombatant[combatantId] = t
	end
	t[name] = v
	changedEvent:Fire(nil, combatantId, name, v)
	return true
end

function Powers.ForgetCombatant(combatantId: number)
	byCombatant[combatantId] = nil
	owner[combatantId] = nil
end

function Powers.ForgetPlayer(player: Player)
	if perPlayer[player.UserId] then
		perPlayer[player.UserId]:Disconnect()
		perPlayer[player.UserId] = nil
	end
	byUser[player.UserId] = nil
	playerOf[player.UserId] = nil
	usedThisRound[player.UserId] = nil
	for id, userId in owner do
		if userId == player.UserId then
			owner[id] = nil
		end
	end
end

function Powers.UsedThisRound(player: Player): boolean
	-- (audit 2026-11-12, D3 / server_meta#9) any player, not only admins
	if usedThisRound[player.UserId] == true then
		return true
	end
	for name in byUser[player.UserId] or {} do
		if name ~= "Spectate" then
			return true
		end
	end
	return false
end

-- A new round starts: only powers still ON count against the next round.
function Powers.ResetRound()
	table.clear(usedThisRound)
end

-- (audit 2026-11-12, D3 / server_meta#8 #9) Turns every power off: every player's (only the non-admins' when
-- `exceptAdmins`) and every bot's, one SetForPlayer / SetForCombatant each (Changed fires, so the effects undo).
-- Returns how many powers it turned off.
function Powers.ClearAll(exceptAdmins: boolean?): number
	local cleared = 0
	local users: { number } = {}
	for userId in byUser do
		table.insert(users, userId)
	end
	for _, userId in users do
		local player = playerOf[userId]
		if player ~= nil and not (exceptAdmins == true and player:GetAttribute("IsAdmin") == true) then
			local names: { string } = {}
			for name in byUser[userId] or {} do
				table.insert(names, name)
			end
			for _, name in names do
				if Powers.SetForPlayer(player, name, nil) then
					cleared += 1
				end
			end
		end
	end
	local bots: { number } = {}
	for combatantId in byCombatant do
		table.insert(bots, combatantId)
	end
	for _, combatantId in bots do
		local names: { string } = {}
		for name in byCombatant[combatantId] or {} do
			table.insert(names, name)
		end
		for _, name in names do
			if Powers.SetForCombatant(combatantId, name, nil) then
				cleared += 1
			end
		end
	end
	return cleared
end

local function track(player: Player)
	playerOf[player.UserId] = player
	local last: number? = nil
	local function sync()
		local id = player:GetAttribute("CombatantId")
		if last ~= nil and owner[last] == player.UserId then
			owner[last] = nil
		end
		last = if type(id) == "number" then id else nil
		if last ~= nil then
			owner[last] = player.UserId
			-- a new body: tell the hooks that re-apply things on spawn (god's modifier, exemptions, weapon)
			for name, value in byUser[player.UserId] or {} do
				changedEvent:Fire(player, last, name, value)
			end
		end
	end
	-- (review fix 2026-10-14) one connection per player, dropped when they leave (ForgetPlayer)
	if perPlayer[player.UserId] then
		perPlayer[player.UserId]:Disconnect()
	end
	perPlayer[player.UserId] = player:GetAttributeChangedSignal("CombatantId"):Connect(sync)
	sync()
end

function Powers.Start()
	if started then
		return
	end
	started = true
	for _, player in Players:GetPlayers() do
		track(player)
	end
	table.insert(connections, Players.PlayerAdded:Connect(track))
	table.insert(connections, Players.PlayerRemoving:Connect(Powers.ForgetPlayer))
end

function Powers._Reset()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	for _, c in perPlayer do
		c:Disconnect()
	end
	table.clear(perPlayer)
	table.clear(byUser)
	table.clear(byCombatant)
	table.clear(owner)
	table.clear(playerOf)
	table.clear(usedThisRound)
	started = false
end

return Powers
