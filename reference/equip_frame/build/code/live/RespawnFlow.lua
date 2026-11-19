--!strict
--[[
	RespawnFlow — the viewer's way back from a splat (Chat 40; WAVE_H §1 "Death flow"): while dead the
	death screen and the death cam show and the match HUD is hidden; the respawn plays the ink splatter
	(UiScreens:PlaySplatter, random-colour splats over the player's ink): COVER -> under the cover the swap
	(the death screen goes, the camera cuts back to the player, the HUD is shown at once) -> CLEAR.

	  Idle      alive; nothing to do
	  Dead      the death screen + death cam are up, the HUD is hidden
	  Covering  the splats splash in. Started by RESPAWN NOW (at the press, in parallel with the request),
	            by the respawn timer CoverLead seconds before RespawnAt (so the cover is complete when the
	            server respawns), or by a respawn that came without either (a match reset)
	  Covered   fully covered: waits for the respawn (the record's Alive) and the new character (at most
	            CharacterWait after Alive), then swaps (OnSwap) and releases the splatter. A cover without a
	            respawn gives up (RespawnNowWait after RESPAWN NOW — a refused request — or TimerWait) and
	            clears back to the death screen (Dead); a refused RESPAWN NOW whose timer is due by then stays
	            covered for the timer's respawn instead
	  Clearing  the splats clear over the player and the HUD; Idle when the splatter is done
	A new splat in any phase starts over at Dead (a splatter still clearing keeps clearing over it).
	Without a splatter (no Play, or no InkSplatterScreen: the kit completes at once) the swap happens as
	soon as the respawn is seen.
	(2026-10-07) Options.CoverLead: the timer's cover lead for the transition Play makes (MatchHud's goo wipe covers
	at once, so it starts just before the respawn); default RespawnFlow.CoverLead (the splatter's).
	(2026-10-11, respawn grace) RespawnAt is the AUTOMATIC respawn: for a player it comes
	PlayerConfig.Respawn.RespawnNow.AutoGrace s after the death screen's countdown ends (RespawnReadyAt), so the timer's
	cover leads that, and a RESPAWN NOW pressed during the grace covers at the press, as before.
	Owner: Chat 40.
]]

export type Phase = "Idle" | "Dead" | "Covering" | "Covered" | "Clearing"
export type Reason = "RespawnNow" | "Timer" | "Respawned"

-- What Step reads every frame (MatchHud gathers it).
export type Facts = {
	Now: number, -- MatchHud clock (seconds)
	ServerNow: number,
	Alive: boolean, -- the viewer's record
	RespawnAt: number?, -- ServerTime of the pending (automatic) respawn (record attribute)
	LivePhase: boolean, -- respawns run in this match phase (Playing / FinalPhase)
	CharacterReady: boolean, -- the respawned character is in the world (the camera can follow it)
}

-- The InkSplatter handle subset the flow uses.
export type Splatter = {
	IsCovered: (self: any) -> boolean,
	IsDone: (self: any) -> boolean,
	Release: (self: any) -> (),
}

export type Options = {
	Play: ((options: { [string]: any }) -> Splatter?)?, -- UiScreens:PlaySplatter (nil: no transition)
	Color: (() -> Color3)?, -- the splatter backdrop's ink (the player's own)
	OnSwap: () -> (), -- under the cover: hide the death screen, cut the camera back, show the HUD at once
	CoverLead: (() -> number)?, -- (2026-10-07) seconds before the timer's respawn the cover starts
}

type Fields = {
	_options: Options,
	_phase: Phase,
	_reason: Reason?,
	_handle: Splatter?,
	_diedAt: number,
	_sawDead: boolean,
	_coveredAt: number,
	_aliveAt: number?,
	_timerFor: number?,
	_history: { string },
}

local RespawnFlow = {}
RespawnFlow.__index = RespawnFlow

RespawnFlow.CoverLead = 0.5 -- seconds the splats take to cover the screen (InkSplatter Timeline InEnd, 5 splats)
RespawnFlow.Hold = 0.12 -- least time fully covered after the release
RespawnFlow.CharacterWait = 1.2 -- after Alive, the longest wait for the new character before the swap
RespawnFlow.RespawnNowWait = 1.6 -- covered without a respawn after RESPAWN NOW: the server refused it
RespawnFlow.TimerWait = 3 -- covered without a respawn after the timer: give up (respawns stopped)
RespawnFlow.SpuriousWait = 2 -- an elimination message without the record ever turning dead

export type RespawnFlow = typeof(setmetatable({} :: Fields, RespawnFlow))

-- The timer cover is due: respawns run and the pending respawn is at most `lead` seconds away.
function RespawnFlow.timerDue(respawnAt: number?, serverNow: number, lead: number, livePhase: boolean): boolean
	if not livePhase or respawnAt == nil or respawnAt ~= respawnAt then
		return false
	end
	return (respawnAt :: number) - serverNow <= lead
end

-- Seconds a cover waits for the respawn before it clears back to the death screen.
function RespawnFlow.giveUpAfter(reason: Reason?): number
	return if reason == "RespawnNow" then RespawnFlow.RespawnNowWait else RespawnFlow.TimerWait
end

function RespawnFlow.new(options: Options): RespawnFlow
	local fields: Fields = {
		_options = options,
		_phase = "Idle",
		_reason = nil,
		_handle = nil,
		_diedAt = 0,
		_sawDead = false,
		_coveredAt = 0,
		_aliveAt = nil,
		_timerFor = nil,
		_history = {},
	}
	return setmetatable(fields, RespawnFlow)
end

local function note(self: RespawnFlow, entry: string)
	local history = self._history
	table.insert(history, entry)
	if #history > 24 then
		table.remove(history, 1)
	end
end

local function release(self: RespawnFlow)
	local handle = self._handle
	if handle == nil then
		return
	end
	local ok, err = pcall(function()
		if not handle:IsDone() then
			handle:Release()
		end
	end)
	if not ok then
		warn("[MatchHud] RespawnFlow release failed: " .. tostring(err))
	end
end

function RespawnFlow.GetPhase(self: RespawnFlow): Phase
	return self._phase
end

-- The match HUD stays hidden (the death screen shows) until the swap.
function RespawnFlow.HidesHud(self: RespawnFlow): boolean
	local phase = self._phase
	return phase == "Dead" or phase == "Covering" or phase == "Covered"
end

-- RESPAWN NOW may start a cover (nothing is under way yet).
function RespawnFlow.CanRespawnNow(self: RespawnFlow): boolean
	return self._phase == "Dead"
end

-- A new splat of the viewer (`dead`: the record already says so).
function RespawnFlow.Died(self: RespawnFlow, now: number, dead: boolean)
	local phase = self._phase
	if phase == "Covering" or phase == "Covered" then
		release(self) -- splatted again under a cover: let it clear over the new death screen
	end
	self._phase = "Dead"
	self._reason = nil
	self._diedAt = now
	self._sawDead = dead
	self._aliveAt = nil
	self._timerFor = nil
	note(self, "dead")
end

-- Starts the cover (Dead only). Returns true when it started.
function RespawnFlow.Cover(self: RespawnFlow, reason: Reason, now: number): boolean
	if self._phase ~= "Dead" then
		return false
	end
	self._phase = "Covering"
	self._reason = reason
	self._coveredAt = now
	local handle: Splatter? = nil
	local play = self._options.Play
	if play ~= nil then
		local color = self._options.Color
		local ok, result = pcall(function(): Splatter?
			return play({
				Color = if color ~= nil then color() else nil,
				WaitForRelease = true,
				Hold = RespawnFlow.Hold,
			})
		end)
		if ok then
			handle = result
		else
			warn("[MatchHud] respawn splatter failed: " .. tostring(result))
		end
	end
	self._handle = handle
	note(self, "cover:" .. reason)
	return true
end

-- (2026-10-07) The timer cover's lead for the current transition.
local function coverLead(self: RespawnFlow): number
	local lead = self._options.CoverLead
	if lead ~= nil then
		local ok, value = pcall(lead)
		if ok and type(value) == "number" and value >= 0 then
			return value
		end
	end
	return RespawnFlow.CoverLead
end

local function swap(self: RespawnFlow)
	self._phase = "Clearing"
	note(self, "swap")
	local onSwap = self._options.OnSwap
	local ok, err = pcall(function()
		onSwap()
	end)
	if not ok then
		warn("[MatchHud] respawn swap failed: " .. tostring(err))
	end
	release(self)
end

function RespawnFlow.Step(self: RespawnFlow, facts: Facts)
	local now = facts.Now
	if not facts.Alive then
		self._sawDead = true
		self._aliveAt = nil
	end
	local respawned = facts.Alive and (self._sawDead or now - self._diedAt >= RespawnFlow.SpuriousWait)
	if self._phase == "Dead" then
		if respawned then
			self:Cover("Respawned", now)
		elseif not facts.Alive
			and self._timerFor ~= facts.RespawnAt
			and RespawnFlow.timerDue(facts.RespawnAt, facts.ServerNow, coverLead(self), facts.LivePhase)
		then
			self._timerFor = facts.RespawnAt -- one timer cover per pending respawn
			self:Cover("Timer", now)
		end
	end
	if self._phase == "Covering" then
		local handle = self._handle
		if handle == nil or handle:IsCovered() or handle:IsDone() then
			self._phase = "Covered"
			self._coveredAt = now
			note(self, "covered")
		end
	end
	if self._phase == "Covered" then
		if respawned then
			local aliveAt = self._aliveAt or now
			self._aliveAt = aliveAt
			if facts.CharacterReady or now - aliveAt >= RespawnFlow.CharacterWait then
				swap(self)
			end
		elseif now - self._coveredAt >= RespawnFlow.giveUpAfter(self._reason) then
			if
				self._reason ~= "Timer"
				and RespawnFlow.timerDue(facts.RespawnAt, facts.ServerNow, coverLead(self), facts.LivePhase)
			then
				-- a refused RESPAWN NOW, but the timer's respawn is due now anyway: stay covered for it
				self._reason = "Timer"
				self._coveredAt = now
				self._timerFor = facts.RespawnAt
				note(self, "keptForTimer")
			else
				release(self) -- no respawn came: clear back to the death screen
				self._phase = "Dead"
				note(self, "gaveUp")
			end
		end
	end
	if self._phase == "Clearing" then
		local handle = self._handle
		if handle == nil or handle:IsDone() then
			self._handle = nil
			self._phase = "Idle"
			note(self, "idle")
		end
	end
end

-- The death ended without a respawn (left the round, results, previews): the splatter clears, Idle.
function RespawnFlow.Abort(self: RespawnFlow)
	if self._phase == "Idle" then
		return
	end
	release(self)
	self._handle = nil
	self._phase = "Idle"
	self._reason = nil
	note(self, "abort")
end

function RespawnFlow.Inspect(self: RespawnFlow): { [string]: any }
	return {
		Phase = self._phase,
		Reason = self._reason,
		Splatter = self._handle ~= nil,
		History = table.clone(self._history),
	}
end

return RespawnFlow
