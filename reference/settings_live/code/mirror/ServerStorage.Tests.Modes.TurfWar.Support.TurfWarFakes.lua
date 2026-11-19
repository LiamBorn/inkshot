--!strict
--[[
	TurfWarFakes — test doubles for the Turf War specs (not a spec itself).

	* context(mode, roster, options?): a hand-made MatchContext (no MatchService, no clock). Coverage
	  and per-combatant stats are plain tables the spec edits; score writes, announcements, end
	  requests and coverage reads are recorded. GetTurfCoverage returns a copy, like MatchContext.
	* combatant(id, teamId, kind?): a Combatant table (no record instance).
	* lobby(): eight combatants (4v4), ids 1..8, odd ids on team 1 and even ids on team 2.
	* finish(mode, fake): DetermineWinner then BuildResults, as MatchService calls them.
	* medalsById(results): CombatantId -> medal list.
	Owner: Chat 10.
]]

export type Stats = { TurfPoints: any?, Kills: any?, Deaths: any?, Assists: any? }

export type FakeContext = {
	Context: any,
	Coverage: { TotalScoreableCells: any, ByOwner: { [number]: any } },
	Stats: { [number]: Stats },
	TeamScores: { [number]: number },
	CombatantScores: { [number]: number },
	Announcements: { { Kind: string, Data: any } },
	EndRequests: { string },
	CoverageReads: number,
	Elapsed: number,
	SetCoverage: (self: FakeContext, total: number, byOwner: { [number]: any }) -> (),
	SetStats: (self: FakeContext, id: number, stats: Stats) -> (),
}

export type ContextOptions = {
	MatchId: string?,
	MapId: string?,
	Settings: { [string]: any }?,
	Elapsed: number?,
	Phase: string?,
}

local TurfWarFakes = {}

function TurfWarFakes.combatant(id: number, teamId: number, kind: ("Player" | "Bot")?): any
	return {
		Id = id,
		Kind = kind or "Player",
		Player = nil,
		Name = "C" .. id,
		DisplayName = "Combatant " .. id,
		TeamId = teamId,
		PaintOwnerId = teamId,
		Character = nil,
		Record = nil,
	}
end

-- Eight combatants (4v4): odd ids on team 1, even ids on team 2.
function TurfWarFakes.lobby(): { any }
	local roster = {}
	for id = 1, 8 do
		table.insert(roster, TurfWarFakes.combatant(id, if id % 2 == 1 then 1 else 2))
	end
	return roster
end

function TurfWarFakes.context(mode: any, roster: { any }, options: ContextOptions?): FakeContext
	local opts: ContextOptions = options or {}
	local sorted = table.clone(roster)
	table.sort(sorted, function(a, b)
		return a.Id < b.Id
	end)
	local byId: { [number]: any } = {}
	for _, combatant in sorted do
		byId[combatant.Id] = combatant
	end

	local fake: any = {
		Coverage = { TotalScoreableCells = 0, ByOwner = {} },
		Stats = {},
		TeamScores = {},
		CombatantScores = {},
		Announcements = {},
		EndRequests = {},
		CoverageReads = 0,
		Elapsed = opts.Elapsed or 180,
	}

	local settings: { [string]: any } = { ModeId = "TurfWar", MapId = opts.MapId or "TestArena", Duration = 180 }
	if opts.Settings ~= nil then
		for key, value in opts.Settings do
			settings[key] = value
		end
	end

	local function readStat(id: number, stat: string): any
		local stats = fake.Stats[id]
		if stats == nil or stats[stat] == nil then
			return 0
		end
		return stats[stat]
	end

	fake.Context = {
		MatchId = opts.MatchId or "match-turf",
		ModeId = "TurfWar",
		MapId = opts.MapId or "TestArena",
		Settings = settings,
		State = nil,
		GetPhase = function(): string
			return opts.Phase or "Playing"
		end,
		GetElapsed = function(): number
			return fake.Elapsed
		end,
		GetTimeRemaining = function(): number
			return 0
		end,
		IsOvertime = function(): boolean
			return false
		end,
		GetCombatants = function(): { any }
			return table.clone(sorted)
		end,
		GetCombatant = function(_self: any, id: number): any
			return byId[id]
		end,
		GetTeamCombatants = function(_self: any, teamId: number): { any }
			local list = {}
			for _, combatant in sorted do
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
			fake.TeamScores[teamId] = score
		end,
		AddTeamScore = function(_self: any, teamId: number, delta: number)
			fake.TeamScores[teamId] = (fake.TeamScores[teamId] or 0) + delta
		end,
		GetCombatantScore = function(_self: any, id: number): number
			return fake.CombatantScores[id] or 0
		end,
		SetCombatantScore = function(_self: any, id: number, score: number)
			fake.CombatantScores[id] = score
		end,
		AddCombatantScore = function(_self: any, id: number, delta: number)
			fake.CombatantScores[id] = (fake.CombatantScores[id] or 0) + delta
		end,
		GetStat = function(_self: any, id: number, stat: string): any
			return readStat(id, stat)
		end,
		GetTurfCoverage = function(): any
			fake.CoverageReads += 1
			return {
				TotalScoreableCells = fake.Coverage.TotalScoreableCells,
				ByOwner = table.clone(fake.Coverage.ByOwner),
			}
		end,
		RequestEnd = function(_self: any, reason: string)
			table.insert(fake.EndRequests, reason)
		end,
		SetRespawnEnabled = function() end,
		SetCombatantWeapon = function(): boolean
			return true
		end,
		Announce = function(_self: any, kind: string, data: any)
			table.insert(fake.Announcements, { Kind = kind, Data = data })
		end,
	}

	function fake.SetCoverage(self: any, total: number, byOwner: { [number]: any })
		self.Coverage = { TotalScoreableCells = total, ByOwner = table.clone(byOwner) }
	end

	function fake.SetStats(self: any, id: number, stats: Stats)
		self.Stats[id] = table.clone(stats)
	end

	fake.Context.State = mode.CreateState(fake.Context)
	return fake :: FakeContext
end

-- DetermineWinner then BuildResults, in MatchService's order.
function TurfWarFakes.finish(mode: any, fake: FakeContext): (any, any)
	local winner = mode.DetermineWinner(fake.Context)
	local results = mode.BuildResults(fake.Context, winner)
	return winner, results
end

function TurfWarFakes.medalsById(results: any): { [number]: { string } }
	local medals: { [number]: { string } } = {}
	for _, entry in results.Combatants do
		medals[entry.CombatantId] = entry.Medals
	end
	return medals
end

return TurfWarFakes
