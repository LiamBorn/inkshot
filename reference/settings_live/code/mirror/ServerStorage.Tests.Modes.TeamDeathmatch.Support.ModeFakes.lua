--!strict
--[[
	ModeFakes — test doubles shared by Chat 15's mode specs (Team Deathmatch, Capture the Flag,
	Free-for-all, Gun Game, Duels). Not a spec itself.

	* combatant(id, teamId, kind?): a Combatant table (no record). PaintOwnerId = TeamId in team
	  modes, the combatant's own id in free-for-all (TeamId 0), like TeamService.
	* teams(perTeam): 2 x perTeam combatants, odd ids on team 1, even ids on team 2.
	* ffa(count): `count` free-for-all combatants (TeamId 0), ids 1..count.
	* context(mode, roster, options?): a hand-made MatchContext (no MatchService, no clock) that
	  records score writes, announcements, end requests, respawn toggles and weapon equips, and
	  mimics MatchService: combatant/team checks, frozen writes after `fake.Frozen = true` (except
	  inside finish()), GetStat from `fake.Stats`. `options.Extensions` adds optional context
	  methods (e.g. RespawnCombatant) to test feature detection.
	* kill(mode, fake, victimId, killerId?, sourceKind?, assists?): what MatchService does for a
	  DamageService elimination: Deaths/Kills stats (killer only when it is another participant),
	  then mode.OnPlayerKilled with a fresh event.
	* respawn(mode, fake, id): mode.OnPlayerRespawned.
	* step(mode, fake, seconds, dt?): advances the fake elapsed clock calling Update, then polls
	  CheckEndCondition like MatchService; returns the first end reason (or nil).
	* finish(mode, fake): DetermineWinner then BuildResults (score writes allowed, as in MatchService).
	* rowsById(results): CombatantId -> CombatantResult.
	Owner: Chat 15.
]]

export type Stats = { TurfPoints: any?, Kills: any?, Deaths: any?, Assists: any? }

export type ContextOptions = {
	MatchId: string?,
	MapId: string?,
	ModeId: string?,
	Settings: { [string]: any }?,
	Elapsed: number?,
	Remaining: number?,
	Phase: string?,
	EquipResult: boolean?, -- what SetCombatantWeapon returns (default true)
	Extensions: { [string]: any }?,
}

export type FakeContext = {
	Context: any,
	Roster: { [number]: any },
	Stats: { [number]: Stats },
	TeamScores: { [number]: number },
	CombatantScores: { [number]: number },
	Announcements: { { Kind: string, Data: any } },
	EndRequests: { string },
	RespawnToggles: { boolean },
	Equips: { { Id: number, WeaponId: string } },
	EquipResult: boolean,
	Elapsed: number,
	Remaining: number,
	Overtime: boolean,
	Frozen: boolean,
	Finalizing: boolean,
	Phase: string,
	AddStat: (self: FakeContext, id: number, stat: string, delta: number) -> (),
	SetStats: (self: FakeContext, id: number, stats: Stats) -> (),
	Join: (self: FakeContext, combatant: any) -> (),
	Leave: (self: FakeContext, id: number) -> any,
}

local ModeFakes = {}

function ModeFakes.combatant(id: number, teamId: number, kind: ("Player" | "Bot")?): any
	return {
		Id = id,
		Kind = kind or "Bot",
		Player = nil,
		Name = "C" .. id,
		DisplayName = "Combatant " .. id,
		TeamId = teamId,
		PaintOwnerId = if teamId == 0 then id else teamId,
		Character = nil,
		Record = nil,
	}
end

-- 2 x perTeam combatants: odd ids on team 1, even ids on team 2 (TeamService's balancing by id).
function ModeFakes.teams(perTeam: number): { any }
	local roster = {}
	for id = 1, perTeam * 2 do
		table.insert(roster, ModeFakes.combatant(id, if id % 2 == 1 then 1 else 2))
	end
	return roster
end

function ModeFakes.ffa(count: number): { any }
	local roster = {}
	for id = 1, count do
		table.insert(roster, ModeFakes.combatant(id, 0))
	end
	return roster
end

local function isInteger(value: any): boolean
	return type(value) == "number" and value == value and value % 1 == 0
end

function ModeFakes.context(mode: any, roster: { any }, options: ContextOptions?): FakeContext
	local opts: ContextOptions = options or {}
	local fake: any = {
		Roster = {},
		Departed = {},
		Stats = {},
		TeamScores = {},
		CombatantScores = {},
		Announcements = {},
		EndRequests = {},
		RespawnToggles = {},
		Equips = {},
		EquipResult = if opts.EquipResult == nil then true else opts.EquipResult,
		Elapsed = opts.Elapsed or 0,
		Remaining = opts.Remaining or 0,
		Overtime = false,
		Frozen = false,
		Finalizing = false,
		Phase = opts.Phase or "Playing",
	}
	for _, combatant in roster do
		fake.Roster[combatant.Id] = combatant
	end

	local settings: { [string]: any } = {
		ModeId = opts.ModeId or mode.Id,
		MapId = opts.MapId or "TestArena",
		Duration = mode.Duration,
		ScoreLimit = mode.ScoreLimit,
	}
	if opts.Settings ~= nil then
		for key, value in opts.Settings do
			settings[key] = value
		end
	end

	local function sortedRoster(): { any }
		local list = {}
		for _, combatant in fake.Roster do
			table.insert(list, combatant)
		end
		table.sort(list, function(a, b)
			return a.Id < b.Id
		end)
		return list
	end

	local function checkId(id: any, method: string)
		if not isInteger(id) then
			error(string.format("MatchContext:%s: id must be an integer (got %s)", method, tostring(id)), 3)
		end
	end

	local function checkParticipant(id: any, method: string)
		checkId(id, method)
		if fake.Roster[id] == nil and fake.Departed[id] == nil then
			error(string.format("MatchContext:%s: combatant %d is not part of this match", method, id), 3)
		end
	end

	local function checkScore(value: any, method: string)
		if type(value) ~= "number" or value ~= value or math.abs(value) > 1e9 then
			error(string.format("MatchContext:%s: score must be a finite number (got %s)", method, tostring(value)), 3)
		end
	end

	local function writable(): boolean
		return not fake.Frozen or fake.Finalizing
	end

	fake.Context = {
		MatchId = opts.MatchId or "match-chat15",
		ModeId = opts.ModeId or mode.Id,
		MapId = opts.MapId or "TestArena",
		Settings = settings,
		State = nil,
		GetPhase = function(): string
			return fake.Phase
		end,
		GetElapsed = function(): number
			return fake.Elapsed
		end,
		GetTimeRemaining = function(): number
			return fake.Remaining
		end,
		IsOvertime = function(): boolean
			return fake.Overtime
		end,
		GetCombatants = function(): { any }
			return sortedRoster()
		end,
		GetCombatant = function(_self: any, id: any): any
			checkId(id, "GetCombatant")
			return fake.Roster[id]
		end,
		GetTeamCombatants = function(_self: any, teamId: number): { any }
			local list = {}
			for _, combatant in sortedRoster() do
				if combatant.TeamId == teamId then
					table.insert(list, combatant)
				end
			end
			return list
		end,
		GetTeamScore = function(_self: any, teamId: number): number
			return fake.TeamScores[teamId] or 0
		end,
		SetTeamScore = function(_self: any, teamId: number, score: number)
			checkScore(score, "SetTeamScore")
			if writable() then
				fake.TeamScores[teamId] = score
			end
		end,
		AddTeamScore = function(_self: any, teamId: number, delta: number)
			local value = (fake.TeamScores[teamId] or 0) + delta
			checkScore(value, "AddTeamScore")
			if writable() then
				fake.TeamScores[teamId] = value
			end
		end,
		GetCombatantScore = function(_self: any, id: any): number
			checkId(id, "GetCombatantScore")
			return fake.CombatantScores[id] or 0
		end,
		SetCombatantScore = function(_self: any, id: any, score: number)
			checkParticipant(id, "SetCombatantScore")
			checkScore(score, "SetCombatantScore")
			if writable() then
				fake.CombatantScores[id] = score
			end
		end,
		AddCombatantScore = function(_self: any, id: any, delta: number)
			checkParticipant(id, "AddCombatantScore")
			local value = (fake.CombatantScores[id] or 0) + delta
			checkScore(value, "AddCombatantScore")
			if writable() then
				fake.CombatantScores[id] = value
			end
		end,
		GetStat = function(_self: any, id: any, stat: string): any
			checkId(id, "GetStat")
			local stats = fake.Stats[id]
			if stats == nil or stats[stat] == nil then
				return 0
			end
			return stats[stat]
		end,
		GetTurfCoverage = function(): any
			return { TotalScoreableCells = 0, ByOwner = {} }
		end,
		RequestEnd = function(_self: any, reason: string)
			if type(reason) ~= "string" or reason == "" then
				error("MatchContext:RequestEnd: reason must be a non-empty string", 2)
			end
			table.insert(fake.EndRequests, reason)
		end,
		SetRespawnEnabled = function(_self: any, enabled: boolean)
			if type(enabled) ~= "boolean" then
				error("MatchContext:SetRespawnEnabled: enabled must be a boolean", 2)
			end
			table.insert(fake.RespawnToggles, enabled)
		end,
		SetCombatantWeapon = function(_self: any, id: any, weaponId: string): boolean
			checkId(id, "SetCombatantWeapon")
			if type(weaponId) ~= "string" or weaponId == "" then
				error("MatchContext:SetCombatantWeapon: weaponId must be a non-empty string", 2)
			end
			if fake.Roster[id] == nil then
				return false
			end
			table.insert(fake.Equips, { Id = id, WeaponId = weaponId })
			return fake.EquipResult
		end,
		Announce = function(_self: any, kind: string, data: any)
			if type(kind) ~= "string" or kind == "" or #kind > 64 then
				error("MatchContext:Announce: kind must be a non-empty string of at most 64 characters", 2)
			end
			table.insert(fake.Announcements, { Kind = kind, Data = data })
		end,
	}
	if opts.Extensions ~= nil then
		for name, fn in opts.Extensions do
			fake.Context[name] = fn
		end
	end

	function fake.AddStat(self: any, id: number, stat: string, delta: number)
		local stats = self.Stats[id]
		if stats == nil then
			stats = {}
			self.Stats[id] = stats
		end
		stats[stat] = (stats[stat] or 0) + delta
	end

	function fake.SetStats(self: any, id: number, stats: Stats)
		self.Stats[id] = table.clone(stats)
	end

	function fake.Join(self: any, combatant: any)
		self.Roster[combatant.Id] = combatant
		self.Departed[combatant.Id] = nil
	end

	function fake.Leave(self: any, id: number): any
		local combatant = self.Roster[id]
		self.Roster[id] = nil
		if combatant ~= nil then
			self.Departed[id] = combatant
		end
		return combatant
	end

	fake.Context.State = mode.CreateState(fake.Context)
	return fake :: FakeContext
end

-- MatchService's bookkeeping for one elimination, then the mode callback.
function ModeFakes.kill(
	mode: any,
	fake: FakeContext,
	victimId: number,
	killerId: number?,
	sourceKind: string?,
	assists: { number }?
): any
	if fake.Roster[victimId] ~= nil then
		fake:AddStat(victimId, "Deaths", 1)
	end
	if killerId ~= nil and killerId ~= victimId and fake.Roster[killerId] ~= nil then
		fake:AddStat(killerId, "Kills", 1)
	end
	local event = {
		VictimId = victimId,
		KillerId = killerId,
		AssistIds = assists or {},
		SourceKind = sourceKind or "Weapon",
		Position = Vector3.zero,
		ServerTime = fake.Elapsed,
	}
	mode.OnPlayerKilled(fake.Context, event)
	return event
end

function ModeFakes.respawn(mode: any, fake: FakeContext, id: number)
	mode.OnPlayerRespawned(fake.Context, fake.Roster[id])
end

-- Advances the fake clock by `seconds` (Update each step, then CheckEndCondition); returns the first
-- end reason (from RequestEnd or CheckEndCondition), or nil.
function ModeFakes.step(mode: any, fake: FakeContext, seconds: number, dt: number?): string?
	local delta = dt or 0.1
	local remaining = seconds
	local requests = #fake.EndRequests
	while remaining > 1e-9 do
		local stepSize = math.min(delta, remaining)
		fake.Elapsed += stepSize
		remaining -= stepSize
		mode.Update(fake.Context, stepSize)
		if #fake.EndRequests > requests then
			return fake.EndRequests[requests + 1]
		end
		local reason = mode.CheckEndCondition(fake.Context)
		if reason ~= nil then
			return reason
		end
	end
	return nil
end

-- DetermineWinner then BuildResults, in MatchService's order (score writes allowed while finalizing).
function ModeFakes.finish(mode: any, fake: FakeContext): (any, any)
	fake.Frozen = true
	fake.Finalizing = true
	local winner = mode.DetermineWinner(fake.Context)
	local results = mode.BuildResults(fake.Context, winner)
	fake.Finalizing = false
	return winner, results
end

function ModeFakes.rowsById(results: any): { [number]: any }
	local rows: { [number]: any } = {}
	for _, entry in results.Combatants do
		rows[entry.CombatantId] = entry
	end
	return rows
end

return ModeFakes
