--!strict
--[[
	AudioCues — server message -> sound cue mapping for the interface / match audio AudioController
	plays itself (pure; INKWAVE @ 53b9aa3 main.js:406-495, hud.js:384):

	  Notify callouts   Ready -> Ready, Go -> GoHorn, OneMinuteLeft -> OneMinute, Countdown n -> FinalCount
	                    (a touch higher for 3..1), Overtime -> Overtime, TimesUp / Finish -> TimesUp
	  CombatFeedback    HitMarker tick (0.6), or HitImmune when Blocked (GAMEPLAY Q8); rate 0.06 s is the
	                    cues' MinGap; wave H (Chat 32): Headshot ding (0.8) for a Zone "Head" hit
	  DamageTaken       Hurt (0.7; MinGap 0.25)
	  Eliminated        victim = me: SplattedSelf + music duck 0.45 for 2.2 s; killer = me: SplatEnemy (0.9);
	                    a teammate splatted: AllySplatted (0.5)
	  Death screen      CountdownTick at 3, 2, 1 s before RespawnAt (0.5)
	  Mode banners      FlagTaken / FlagDropped / FlagReturned / FlagCaptured, RoundStart -> GoHorn, RoundOver ->
	                    TimesUp, FinalWeapon -> OneMinute (Notify Kind "Banner", Chat 15)

	Owner: Chat 19.
]]

local AudioCues = {}

export type Feedback = { Cue: string, Volume: number, Pitch: number }

export type EliminationCue = {
	Cue: string,
	Volume: number,
	Duck: boolean,
}

local CALLOUTS: { [string]: string } = {
	Ready = "Ready",
	Go = "GoHorn",
	OneMinuteLeft = "OneMinute",
	Countdown = "FinalCount",
	Overtime = "Overtime",
	TimesUp = "TimesUp",
	Finish = "TimesUp",
}

local BANNERS: { [string]: string } = {
	FlagTaken = "FlagTaken",
	FlagDropped = "FlagDropped",
	FlagReturned = "FlagReturned",
	FlagCaptured = "FlagCaptured",
	RoundStart = "GoHorn",
	RoundOver = "TimesUp",
	FinalWeapon = "OneMinute",
}

local HOT_COUNT = 3 -- the HUD's hot numbers
local HOT_PITCH = 1.12

AudioCues.DuckAmount = 0.45
AudioCues.DuckSeconds = 2.2
AudioCues.RespawnTicks = table.freeze({ 3, 2, 1 })
AudioCues.RespawnTickVolume = 0.5

-- Notify { Kind = "Callout", Data = { Id, Value } } -> cue.
function AudioCues.callout(id: any, value: any): Feedback?
	if type(id) ~= "string" then
		return nil
	end
	local cue = CALLOUTS[id]
	if cue == nil then
		return nil
	end
	local pitch = 1
	if id == "Countdown" and type(value) == "number" and value >= 1 and value <= HOT_COUNT then
		pitch = HOT_PITCH
	end
	return { Cue = cue, Volume = 1, Pitch = pitch }
end

-- Notify { Kind = "Banner", Data = { Id } } of the objective / round modes (Chat 15) -> cue.
function AudioCues.banner(id: any): Feedback?
	if type(id) ~= "string" then
		return nil
	end
	local cue = BANNERS[id]
	return if cue then { Cue = cue, Volume = 1, Pitch = 1 } else nil
end

function AudioCues.combatFeedback(payload: any): Feedback?
	if type(payload) ~= "table" then
		return nil
	end
	if payload.Blocked == true then
		return { Cue = "HitImmune", Volume = 0.8, Pitch = 1 }
	end
	local amount = payload.Amount
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return nil
	end
	-- Wave H (Chat 32): a Head zone hit dings instead of ticking (CombatFeedback.Zone).
	if payload.Zone == "Head" then
		return { Cue = "Headshot", Volume = 0.8, Pitch = 1 }
	end
	return { Cue = "HitMarker", Volume = 0.6, Pitch = 1 }
end

function AudioCues.damageTaken(payload: any): Feedback?
	if type(payload) ~= "table" then
		return nil
	end
	local amount = payload.Amount
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return nil
	end
	return { Cue = "Hurt", Volume = 0.7, Pitch = 1 }
end

--[[
	Elimination seen by the local combatant. `victimTeam` / `localTeam` are TeamIds (0 = none, so
	free-for-all never has allies).
]]
function AudioCues.elimination(event: any, localId: number?, localTeam: number?, victimTeam: number?): EliminationCue?
	if type(event) ~= "table" or localId == nil then
		return nil
	end
	if event.VictimId == localId then
		return { Cue = "SplattedSelf", Volume = 1, Duck = true }
	end
	if event.KillerId == localId then
		return { Cue = "SplatEnemy", Volume = 0.9, Duck = false }
	end
	if localTeam ~= nil and localTeam ~= 0 and victimTeam == localTeam then
		return { Cue = "AllySplatted", Volume = 0.5, Duck = false }
	end
	return nil
end

-- Seconds from `now` (server time) until each respawn tick that is still ahead.
function AudioCues.respawnTickDelays(respawnAt: any, now: number): { number }
	local delays: { number } = {}
	if type(respawnAt) ~= "number" or respawnAt ~= respawnAt then
		return delays
	end
	for _, secondsLeft in AudioCues.RespawnTicks do
		local delay = respawnAt - secondsLeft - now
		if delay >= 0 then
			table.insert(delays, delay)
		end
	end
	return delays
end

return table.freeze(AudioCues)
