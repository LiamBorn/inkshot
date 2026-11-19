--!strict
--[[
	CombatWindow — the pure rules behind the InCombat attribute on every combatant record
	(Keys.CombatantAttributes.InCombat; 2026-10-16, Teleporting InkShot D9: the Super Jump map's red pulse on teammates
	in combat; reference/teleport_inkshot/build/incombat/CHANGES.md).

	A combatant is in combat while it dealt or took weapon / ability damage (SourceKind Weapon, Bomb or Special, with HP
	actually lost) in the last Seconds. Enemy ink, world deaths and system damage never count, nor do blocked hits
	(spawn protection, base shelter, friendly fire) or hits on yourself (no attacker side).

	DamageModel keeps the window per health record (CombatUntil, on its own Clock) and ends it on a splat, a new life,
	ResetHealth and leaving the fight; DamageService ends every window while the match phase locks controls (time's up,
	results, reset, loading, intro). The attribute is written only when it changes.
	Owner: Teleporting build, incombat-server stream.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Core = require(ReplicatedStorage.Shared.Types.Core)

type CombatantId = Core.CombatantId
type DamageRequest = Combat.DamageRequest
type DamageResult = Combat.DamageResult

local CombatWindow = {}

-- Seconds a landed hit keeps both sides in combat (the plan's "dealt or took damage in the last 4 s").
CombatWindow.Seconds = 4

-- Damage that counts as combat: weapons (guns, melee), bombs (utilities) and specials (abilities).
CombatWindow.SourceKinds = table.freeze({ Weapon = true, Bomb = true, Special = true }) :: { [string]: boolean }

-- No window (never in combat).
CombatWindow.Never = -math.huge

--[[
	The combatants a hit puts in combat: (victimId, attackerId). Both nil when the hit does not count; attackerId is nil
	without an attacker or when the attacker is the victim.
]]
function CombatWindow.participants(request: DamageRequest, result: DamageResult): (CombatantId?, CombatantId?)
	if type(request) ~= "table" or type(result) ~= "table" then
		return nil, nil
	end
	if not CombatWindow.SourceKinds[request.SourceKind :: any] then
		return nil, nil
	end
	if result.Blocked == true or type(result.Applied) ~= "number" or not (result.Applied > 0) then
		return nil, nil
	end
	local victimId = request.VictimId
	local attackerId = request.AttackerId
	if attackerId == victimId then
		attackerId = nil
	end
	return victimId, attackerId
end

-- The window's new end after a hit at `now` (never shortened).
function CombatWindow.extend(untilTime: number, now: number, seconds: number?): number
	return math.max(untilTime, now + (seconds or CombatWindow.Seconds))
end

-- In combat at `now`: the window has not ended yet.
function CombatWindow.active(untilTime: number, now: number): boolean
	return now < untilTime
end

return table.freeze(CombatWindow)
