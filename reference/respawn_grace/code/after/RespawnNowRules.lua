--!strict
--[[
	RespawnNowRules — who may respawn now with RESPAWN NOW, pure (no services, no clock). The splatted screen's
	button (UIController MatchHud SplattedScreen; ready once its countdown reaches 0) sends RequestRespawnNow with
	an empty payload (Types/Net.ClientReady, admitted by `validateRequest`); `check` then decides from server state
	only. (2026-10-11, user request: auto respawn 5 s after the countdown reached 0 unless Respawn was pressed) It is
	allowed from the pending respawn's READY time on (RespawnService:GetReadyTime: the end of the respawn delay, the
	countdown's 0) until just before the automatic respawn PlayerConfig.Respawn.RespawnNow.AutoGrace s later. Chat
	40's early window (MinDelay 2.5 s after the splat) is gone, so a request before the countdown ends is TooEarly:
	  Disabled     RESPAWN NOW is switched off
	  NoCombatant  the player has no combatant yet
	  Locked       the match phase locks gameplay input (Loading, Intro, Ended, Results, Resetting)
	  Benched      the combatant quit the running match (QUIT MATCH)
	  Held         RespawnService holds it out of the world
	  Spawning     its character is already being created
	  NotPending   no timed respawn is pending (alive, or respawns are switched off)
	  TooEarly     before the ready time (the death screen's countdown has not reached 0)
	  AlmostDue    at most MinRemaining seconds left before the automatic respawn: it happens anyway
	Allowed requests only start the spawn that was already due (RespawnService:SpawnNow).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local Schema = require(ReplicatedStorage.Shared.Networking.Schema)

local RespawnNowRules = {}

RespawnNowRules.MaxClientVersionLength = 32

RespawnNowRules.validateRequest = Schema.table({
	ClientVersion = Schema.optional(Schema.string({ maxLength = RespawnNowRules.MaxClientVersionLength })),
})

export type Config = { Enabled: boolean, MinRemaining: number, AutoGrace: number? }

export type Facts = {
	Config: Config,
	Phase: string?, -- the running match phase (nil: none)
	CombatantId: number?,
	Benched: boolean,
	Held: boolean,
	Spawning: boolean,
	RespawnAt: number?, -- RespawnService:GetRespawnTime (ServerTime of the automatic respawn; nil: nothing pending)
	ReadyAt: number?, -- (2026-10-11) RespawnService:GetReadyTime (the countdown's 0; nil: = RespawnAt, no grace)
	Now: number, -- ServerTime
}

-- (true, nil) when the combatant may respawn now, else (false, reason).
function RespawnNowRules.check(facts: Facts): (boolean, string?)
	local config = facts.Config
	if not config.Enabled then
		return false, "Disabled"
	end
	if facts.CombatantId == nil then
		return false, "NoCombatant"
	end
	if MatchPhases.ControlsLocked(facts.Phase) then
		return false, "Locked"
	end
	if facts.Benched then
		return false, "Benched"
	end
	if facts.Held then
		return false, "Held"
	end
	if facts.Spawning then
		return false, "Spawning"
	end
	local respawnAt = facts.RespawnAt
	if respawnAt == nil or respawnAt ~= respawnAt then
		return false, "NotPending"
	end
	local remaining = respawnAt - facts.Now
	if remaining <= config.MinRemaining then
		return false, "AlmostDue"
	end
	-- (2026-10-11, respawn grace) from the ready time on (the countdown's 0); without one, only the timer respawns it
	local readyAt = facts.ReadyAt
	if readyAt == nil or readyAt ~= readyAt then
		readyAt = respawnAt
	end
	if facts.Now < (readyAt :: number) then
		return false, "TooEarly"
	end
	return true, nil
end

return table.freeze(RespawnNowRules)
