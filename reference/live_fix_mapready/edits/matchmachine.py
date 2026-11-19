FILE = "MatchMachine.lua"
EDITS = [
(
"""	-- (2026-10-11, the match HUD's Lobby button) Seconds since the combatant last lost health (math.huge: never).
	-- Read only while the roster policy has a QuitCombatLock. Optional: without it nobody counts as in combat.
	SecondsSinceDamage: ((combatantId: CombatantId) -> number)?,
}
""",
"""	-- (2026-10-11, the match HUD's Lobby button) Seconds since the combatant last lost health (math.huge: never).
	-- Read only while the roster policy has a QuitCombatLock. Optional: without it nobody counts as in combat.
	SecondsSinceDamage: ((combatantId: CombatantId) -> number)?,
	-- (2026-10-12, live fix: slow devices) Whether a human combatant's client has the round's map (live:
	-- RespawnService:HasClientMap, fed by its MapReady). Loading waits for every human's (MatchConfig.MapReady).
	-- Optional: without it Loading ends on its timer alone.
	MapReady: ((combatant: Combatant) -> boolean)?,
}
""",
),
(
"""	elseif phase == "Loading" then
		if not self:_takePendingEnd(match) and self:_phaseOver(now) then
			self:_enterIntro(match)
		end
""",
"""	elseif phase == "Loading" then
		-- (2026-10-12) ... and every player's client has the map (capped, _mapsReady)
		if not self:_takePendingEnd(match) and self:_phaseOver(now) and self:_mapsReady(match, now) then
			self:_enterIntro(match)
		end
""",
),
(
"""function MatchMachine._phaseOver(self: MatchMachine, now: number): boolean
	local endsAt = self._phaseEndsAt
	return endsAt ~= nil and now >= endsAt
end
""",
"""function MatchMachine._phaseOver(self: MatchMachine, now: number): boolean
	local endsAt = self._phaseEndsAt
	return endsAt ~= nil and now >= endsAt
end

--[[
	(2026-10-12, live fix: slow devices; reference/live_fix_mapready) Loading's second condition: every human player's
	client has the round's map (env.MapReady; players in the lobby too: the rotation's SPAWN queue deploys them at the
	Intro), or MatchConfig.MapReady.MaxWait seconds have passed since Loading began, so the intro never flies over an
	empty sea. Bots never wait. Without env.MapReady (test fakes) or with MapReady.Enabled false: always true.
]]
function MatchMachine._mapsReady(self: MatchMachine, match: ActiveMatch, now: number): boolean
	local rules = self._config.MapReady
	local ready = self._env.MapReady
	if rules == nil or rules.Enabled ~= true or ready == nil then
		return true
	end
	local waiting: { string } = {}
	for _, combatant in self._env.GetCombatants() do
		if combatant.Kind == "Player" then
			local ok, has = pcall(ready, combatant)
			if ok and has == false then
				table.insert(waiting, displayNameOf(combatant))
			end
		end
	end
	local held = now - (self._phaseEndsAt or now)
	if #waiting == 0 then
		if held >= 0.05 then
			self._log:Info("match %s: Loading held %.2f s until every player's client had the map", match.Id, held)
		end
		return true
	end
	local waited = now - self._phaseStartedAt
	if waited >= rules.MaxWait then
		self._log:Warn(
			"match %s: Loading waited %.1f s for the map on %d client(s) (%s); the intro starts anyway",
			match.Id,
			waited,
			#waiting,
			table.concat(waiting, ", ")
		)
		return true
	end
	return false
end
""",
),
]
