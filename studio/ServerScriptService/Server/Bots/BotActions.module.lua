--!strict
--[[
	BotActions — a bot's sub weapon, special and super jump through the same service requests players
	send (handoffs/11-specials.md "Bots — example requests", handoffs/13-superjump.md):

		BombService:SubmitThrow(bot, { Seq, SubWeaponId, Origin = BombService:GetThrowOrigin(bot),
			Direction = aim (camera-style; the server adds the throw's PitchOffset), ClientTime })
		SpecialService:SubmitUse(bot, { Seq, SpecialId, ClientTime, AimDirection })      -- when IsReady
		SpecialService:SubmitAction(bot, { Seq, SpecialId = "TidalSlam", Action = "Steer", ClientTime,
			AimDirection = world move vector })            -- the client's SteerSendInterval / SteerMinDelta
		SuperJumpService:GetTargets(bot), :SubmitJump(bot, { TargetKind = "Combatant", TargetCombatantId })

	Throw aims are solved by BombAim: a Ink Grenade so it EXPLODES on the target (first contact in closed
	form, the roll until the fuse ends simulated with the shared BombSim on a flat floor), the Ink Tempest
	canister so its cloud forms over it (contact, or CanisterLifetime in the air). The bot heuristics (when to
	throw / use) live in the owners' configs: SubWeaponConfig.Subs.<Id>.Bots (MinRange, MaxRange,
	MinInk) and SpecialConfig.Specials.<Id>.Bots.Range. Seqs: max(own count, the server's) + 1 where
	the service exposes it, else the own count (streams start at 1). Rejections are counted per reason.
	Owner: Chat 17.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SpecialConfig = require(ReplicatedStorage.Shared.Config.SpecialConfig)
local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local ThrowMath = require(ReplicatedStorage.Shared.Weapons.Subs.ThrowMath)
local BombAim = require(script.Parent.BombAim)

local SPECIAL_FRAMEWORK = SpecialConfig.Framework

export type Services = {
	BombService: any,
	SpecialService: any,
	SuperJumpService: any,
	ServerNow: () -> number,
}

export type Stats = {
	Bombs: number,
	Specials: number,
	Steers: number,
	SuperJumps: number,
	Rejected: { [string]: number },
}

export type BotActions = {
	Stats: Stats,
	_services: Services,
	_throwSeq: { [number]: number },
	_specialSeq: { [number]: number },
	_actionSeq: { [number]: number },
	_steerAt: { [number]: number },
	_steerSent: { [number]: Vector3 },
}

export type BombRules = { MinRange: number, MaxRange: number, MinInk: number, InkCost: number }

local BotActionsModule = {}

function BotActionsModule.new(services: Services): BotActions
	return {
		Stats = { Bombs = 0, Specials = 0, Steers = 0, SuperJumps = 0, Rejected = {} },
		_services = services,
		_throwSeq = {},
		_specialSeq = {},
		_actionSeq = {},
		_steerAt = {},
		_steerSent = {},
	}
end

local function reject(actions: BotActions, what: string, reason: string?)
	local key = what .. ":" .. tostring(reason)
	actions.Stats.Rejected[key] = (actions.Stats.Rejected[key] or 0) + 1
end

-- The bot rules and ink cost of a thrown sub weapon (nil when it has none).
function BotActionsModule.BombRules(subWeaponId: string): BombRules?
	local entry = (SubWeaponConfig.Subs :: any)[subWeaponId]
	if type(entry) ~= "table" or type(entry.Bots) ~= "table" or type(entry.Throw) ~= "table" then
		return nil
	end
	return {
		MinRange = entry.Bots.MinRange,
		MaxRange = entry.Bots.MaxRange,
		MinInk = entry.Bots.MinInk,
		InkCost = entry.InkCost,
	}
end

-- Enemies within this range make a special worth using (SpecialConfig.Specials.<Id>.Bots.Range); 0 if none.
function BotActionsModule.SpecialRange(specialId: string): number
	local entry = (SpecialConfig.Specials :: any)[specialId]
	if type(entry) == "table" and type(entry.Bots) == "table" and type(entry.Bots.Range) == "number" then
		return entry.Bots.Range
	end
	return 0
end

-- (audit 2026-11-14, round 6: server_match#46) The server's throw cooldown still runs for `id` (BombService:GetGrenadeLockedUntil,
-- ServerTime, against ServerNow: BombService's own test), so a throw now would be refused ("Cooldown"). False when
-- the service has no such getter (spec fakes).
function BotActionsModule.BombLocked(actions: BotActions, id: number): boolean
	local services = actions._services
	local bombs = services.BombService
	if bombs == nil or type(bombs.GetGrenadeLockedUntil) ~= "function" then
		return false
	end
	local lockedUntil = bombs:GetGrenadeLockedUntil(id)
	return type(lockedUntil) == "number" and services.ServerNow() < lockedUntil
end

-- Throws the sub weapon so it lands on `target`. `velocity` is the thrower's (inherited like the server).
function BotActionsModule.ThrowBomb(actions: BotActions, id: number, subWeaponId: string, target: Vector3, velocity: Vector3): boolean
	local services = actions._services
	local bombs = services.BombService
	local entry = (SubWeaponConfig.Subs :: any)[subWeaponId]
	if type(entry) ~= "table" or type(entry.Throw) ~= "table" then
		return false
	end
	local origin = bombs:GetThrowOrigin(id, subWeaponId)
	if origin == nil then
		return false
	end
	local framework = SubWeaponConfig.Framework
	local direction = BombAim.SolveBomb(origin, target, entry, velocity, framework.MaxInheritSpeed, framework.SimulationStep)
	local seq = math.max(actions._throwSeq[id] or 0, bombs:GetThrowSequence(id)) + 1
	actions._throwSeq[id] = seq
	local ok, reason = bombs:SubmitThrow(id, {
		Seq = seq,
		SubWeaponId = subWeaponId,
		Origin = origin,
		Direction = direction,
		ClientTime = services.ServerNow(),
	})
	if ok then
		actions.Stats.Bombs += 1
		return true
	end
	reject(actions, "Bomb", reason)
	return false
end

function BotActionsModule.SpecialReady(actions: BotActions, id: number): boolean
	return actions._services.SpecialService:IsReady(id) == true
end

-- The special currently running for the bot, or nil.
function BotActionsModule.ActiveSpecial(actions: BotActions, id: number): string?
	local active = actions._services.SpecialService:GetActive(id)
	return if type(active) == "string" then active else nil
end

--[[
	The AimDirection for a special: a thrown one (a `Throw` block: Ink Tempest) is solved so the
	canister reaches `target` from the bot's `feet`; otherwise `aim`.
]]
function BotActionsModule.SpecialAim(specialId: string, aim: Vector3?, target: Vector3?, feet: Vector3?, velocity: Vector3?): Vector3?
	local entry = (SpecialConfig.Specials :: any)[specialId]
	if target == nil or feet == nil or type(entry) ~= "table" or type(entry.Throw) ~= "table" then
		return aim
	end
	local origin = ThrowMath.SpawnOrigin(feet, entry.Throw)
	local lifetime = if type(entry.CanisterLifetime) == "number" then entry.CanisterLifetime else nil
	local direction = BombAim.Solve(origin, target, entry.Throw, entry.Gravity, velocity, SPECIAL_FRAMEWORK.MaxInheritSpeed, lifetime)
	return direction
end

function BotActionsModule.UseSpecial(actions: BotActions, id: number, specialId: string, aim: Vector3?): boolean
	local services = actions._services
	local seq = math.max(actions._specialSeq[id] or 0, services.SpecialService:GetUseSequence(id)) + 1
	actions._specialSeq[id] = seq
	local ok, reason = services.SpecialService:SubmitUse(id, {
		Seq = seq,
		SpecialId = specialId,
		ClientTime = services.ServerNow(),
		AimDirection = aim,
	})
	if ok then
		actions.Stats.Specials += 1
		actions._steerSent[id] = nil
		return true
	end
	reject(actions, "Special", reason)
	return false
end

--[[
	Tidal Slam steering while it rises (the players' RequestSpecialAction "Steer"), with the client's
	rules: at most every SteerSendInterval, and only when the move vector changed by SteerMinDelta.
	`move` is the world move vector (|v| <= 1).
]]
function BotActionsModule.Steer(actions: BotActions, id: number, specialId: string, move: Vector3, now: number)
	if now < (actions._steerAt[id] or -math.huge) then
		return
	end
	local flat = Vector3.new(move.X, 0, move.Z)
	if flat.Magnitude > 1 then
		flat = flat.Unit
	end
	local last: Vector3? = actions._steerSent[id]
	if last ~= nil and (last - flat).Magnitude < SPECIAL_FRAMEWORK.SteerMinDelta then
		return
	end
	actions._steerAt[id] = now + SPECIAL_FRAMEWORK.SteerSendInterval
	actions._steerSent[id] = flat
	local services = actions._services
	local seq = (actions._actionSeq[id] or 0) + 1
	actions._actionSeq[id] = seq
	local ok, reason = services.SpecialService:SubmitAction(id, {
		Seq = seq,
		SpecialId = specialId,
		Action = "Steer",
		ClientTime = services.ServerNow(),
		AimDirection = flat,
	})
	if ok then
		actions.Stats.Steers += 1
	else
		reject(actions, "Steer", reason)
	end
end

-- Combatant targets the super jump service offers the bot (a set of CombatantIds).
function BotActionsModule.SuperJumpTargets(actions: BotActions, id: number): { [number]: boolean }
	local allowed: { [number]: boolean } = {}
	for _, target in actions._services.SuperJumpService:GetTargets(id) do
		if target.Kind == "Combatant" and type(target.CombatantId) == "number" then
			allowed[target.CombatantId] = true
		end
	end
	return allowed
end

function BotActionsModule.SuperJump(actions: BotActions, id: number, targetId: number): boolean
	local ok, reason = actions._services.SuperJumpService:SubmitJump(id, { TargetKind = "Combatant", TargetCombatantId = targetId })
	if ok then
		actions.Stats.SuperJumps += 1
		return true
	end
	reject(actions, "SuperJump", reason)
	return false
end

function BotActionsModule.ResetStats(actions: BotActions)
	actions.Stats = { Bombs = 0, Specials = 0, Steers = 0, SuperJumps = 0, Rejected = {} }
end

function BotActionsModule.Forget(actions: BotActions, id: number)
	actions._throwSeq[id] = nil
	actions._specialSeq[id] = nil
	actions._actionSeq[id] = nil
	actions._steerAt[id] = nil
	actions._steerSent[id] = nil
end

return table.freeze(BotActionsModule)
