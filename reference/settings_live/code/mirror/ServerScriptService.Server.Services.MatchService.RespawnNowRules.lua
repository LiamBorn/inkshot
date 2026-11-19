--!strict
--[[
	RespawnNowRules — who may skip the rest of the respawn timer with RESPAWN NOW, pure (no services, no
	clock). The splatted screen's button (UIController MatchHud SplattedScreen; green from MinDelay on)
	sends RequestRespawnNow with an empty payload (Types/Net.ClientReady, admitted by `validateRequest`);
	`check` then decides from server state only (PlayerConfig.Respawn.RespawnNow: MinDelay 2.5 s since
	Chat 40, so a forged earlier request is refused as TooEarly):
	  Disabled     RESPAWN NOW is switched off
	  NoCombatant  the player has no combatant yet
	  Locked       the match phase locks gameplay input (Loading, Intro, Ended, Results, Resetting)
	  Benched      the combatant quit the running match (QUIT MATCH)
	  Held         RespawnService holds it out of the world
	  Spawning     its character is already being created
	  NotPending   no timed respawn is pending (alive, or respawns are switched off)
	  TooEarly     less than MinDelay seconds since the splat
	  AlmostDue    less than MinRemaining seconds left: the timer respawns it anyway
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

export type Config = { Enabled: boolean, MinDelay: number, MinRemaining: number }

export type Facts = {
	Config: Config,
	Phase: string?, -- the running match phase (nil: none)
	CombatantId: number?,
	Benched: boolean,
	Held: boolean,
	Spawning: boolean,
	RespawnAt: number?, -- RespawnService:GetRespawnTime (ServerTime; nil: nothing pending)
	Delay: number, -- RespawnService:GetDelay (the timer length the splat started)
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
	-- seconds since the splat = delay already served
	if facts.Delay - remaining < config.MinDelay then
		return false, "TooEarly"
	end
	return true, nil
end

return table.freeze(RespawnNowRules)
