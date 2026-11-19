--!strict
--[[
	RotationRules — the pure rules of the wave H server rotation (Documentation/WAVE_H.md §1, §3, §4.1):
	how big a team is, which team a deploying human joins (Chat 47: with its friends), how many bots each team
	needs and which bot leaves, the map vote (options, tally, ties, no votes) and the mode a map hosts next.
	(map voting 2026-10-22, reference/map_voting) The vote's mode options (one per mode, each on a map: PickModeOptions,
	OptionId, ResolveVoteOption), shared by the lobby rotation and the arcade match servers' next-match vote.
	No services, no instances; every random choice uses the Random passed in (deterministic specs).
	Owner: Chat 31.
]]

export type TeamCount = {
	TeamId: number,
	Players: number, -- everyone on the team in the running round (humans + bots)
	Humans: number,
	Score: number,
	Friends: number?, -- (Chat 47) the deploying human's friends playing on this team (nil = 0)
}

export type BotSlot = {
	Id: number,
	Alive: boolean,
	Managed: boolean, -- a rotation bot (only those may be taken out)
}

export type TeamFill = {
	TeamId: number,
	Humans: number,
	Bots: { BotSlot },
}

export type FillPlan = {
	Add: { [number]: number }, -- TeamId -> bots to add
	Remove: { number }, -- bot CombatantIds to take out
}

local RotationRules = {}

local function isWhole(value: any): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and value > -math.huge and value < math.huge
end

--[[
	Combatants per team: MinTeamSize while humans fit (5 v 5 with bots), ceil(humans / teams) once they
	need more, never more than the server size split across the teams (but never below MinTeamSize).
]]
function RotationRules.TargetTeamSize(minTeamSize: number, humans: number, teamCount: number, maxPlayers: number): number
	if not isWhole(minTeamSize) or minTeamSize < 0 then
		error("RotationRules.TargetTeamSize: minTeamSize must be a whole number >= 0", 2)
	end
	local teams = if isWhole(teamCount) and teamCount > 0 then teamCount else 1
	local people = if isWhole(humans) and humans > 0 then humans else 0
	local cap = math.max(minTeamSize, if isWhole(maxPlayers) and maxPlayers > 0 then maxPlayers // teams else minTeamSize)
	return math.min(cap, math.max(minTeamSize, math.ceil(people / teams)))
end

-- The balance order (Chat 31): fewer players, then fewer humans, then the lower score, then the lower TeamId.
local function balancedBefore(a: TeamCount, b: TeamCount): boolean
	if a.Players ~= b.Players then
		return a.Players < b.Players
	end
	if a.Humans ~= b.Humans then
		return a.Humans < b.Humans
	end
	if a.Score ~= b.Score then
		return a.Score < b.Score
	end
	return a.TeamId < b.TeamId
end

-- (Chat 47) Friends first: the team holding more of the deploying human's friends, then the balance order.
local function pickBefore(a: TeamCount, b: TeamCount): boolean
	local friendsA, friendsB = a.Friends or 0, b.Friends or 0
	if friendsA ~= friendsB then
		return friendsA > friendsB
	end
	return balancedBefore(a, b)
end

--[[
	The team a deploying human joins.
	(Chat 47, owner request 2026-10-05: friends who join together play on the same team) The team holding the
	most of the human's friends (TeamCount.Friends: friends already playing in the round); no friend, or a tie:
	the team with fewer players, then fewer humans, then the lower score, then the lower TeamId (Chat 31).
	`humanCap` (the target team size once this human is in) keeps a team from taking more humans than that:
	only teams with room for one more human are considered while any has room, so friends whose team is full
	of humans count for nothing and the balance order decides. nil without teams.
]]
function RotationRules.PickTeam(teams: { TeamCount }, humanCap: number?): number?
	local open: { TeamCount } = {}
	for _, team in teams do
		if humanCap == nil or team.Humans + 1 <= humanCap then
			table.insert(open, team)
		end
	end
	if #open == 0 then
		open = teams -- no team has room (more humans than the server holds): every team, as before
	end
	local best: TeamCount? = nil
	for _, team in open do
		if best == nil or pickBefore(team, best) then
			best = team
		end
	end
	return if best ~= nil then best.TeamId else nil
end

-- (Chat 47) True when the team PickTeam chose holds at least one of the deploying human's friends.
function RotationRules.JoinsFriends(teams: { TeamCount }, teamId: number?): boolean
	for _, team in teams do
		if team.TeamId == teamId then
			return (team.Friends or 0) > 0
		end
	end
	return false
end

-- Removal order: rotation bots only; one that is not alive first (nobody sees it vanish), newest first.
local function removalOrder(a: BotSlot, b: BotSlot): boolean
	if a.Alive ~= b.Alive then
		return not a.Alive
	end
	return a.Id > b.Id
end

-- The bot that leaves a team to make room (see removalOrder), or nil when none may leave.
function RotationRules.PickBotToRemove(bots: { BotSlot }): number?
	local candidates: { BotSlot } = {}
	for _, bot in bots do
		if bot.Managed then
			table.insert(candidates, bot)
		end
	end
	if #candidates == 0 then
		return nil
	end
	table.sort(candidates, removalOrder)
	return candidates[1].Id
end

--[[
	Bots per team so that every team reaches `target` combatants: a short team gets bots, a team above it
	loses rotation bots (humans never leave, so a team of humans may stay above the target).
]]
function RotationRules.PlanFill(teams: { TeamFill }, target: number): FillPlan
	local plan: FillPlan = { Add = {}, Remove = {} }
	for _, team in teams do
		local size = team.Humans + #team.Bots
		if size < target then
			plan.Add[team.TeamId] = target - size
		elseif size > target then
			local removable: { BotSlot } = {}
			for _, bot in team.Bots do
				if bot.Managed then
					table.insert(removable, bot)
				end
			end
			table.sort(removable, removalOrder)
			for index = 1, math.min(#removable, size - target) do
				table.insert(plan.Remove, removable[index].Id)
			end
		end
	end
	return plan
end

-- Total bots a plan adds.
function RotationRules.CountAdds(plan: FillPlan): number
	local total = 0
	for _, count in plan.Add do
		total += count
	end
	return total
end

-- Up to `count` distinct maps from `candidates` in random order (all of them when there are fewer).
function RotationRules.PickVoteOptions(candidates: { string }, count: number, random: Random): { string }
	local pool = table.clone(candidates)
	local picked: { string } = {}
	local wanted = math.min(#pool, math.max(0, math.floor(count)))
	for _ = 1, wanted do
		local index = random:NextInteger(1, #pool)
		table.insert(picked, table.remove(pool, index) :: string)
	end
	return picked
end

--[[
	Counts the ballots (voter -> MapId; ballots for maps that are not options are ignored) and picks the
	winner: the most votes; a tie (and no votes at all: every option ties at 0) goes to a random one of the
	tied options. Returns (winner or nil without options, votes per option).
]]
function RotationRules.TallyVotes(options: { string }, ballots: { [any]: string }, random: Random): (string?, { [string]: number })
	local counts: { [string]: number } = {}
	for _, mapId in options do
		counts[mapId] = 0
	end
	for _, mapId in ballots do
		if counts[mapId] ~= nil then
			counts[mapId] += 1
		end
	end
	local best = -1
	local tied: { string } = {}
	for _, mapId in options do
		local votes = counts[mapId]
		if votes > best then
			best = votes
			tied = { mapId }
		elseif votes == best and table.find(tied, mapId) == nil then
			table.insert(tied, mapId)
		end
	end
	if #tied == 0 then
		return nil, counts
	end
	return tied[random:NextInteger(1, #tied)], counts
end

--[[
	The mode a map hosts next: one of `modes` (what the map can host), avoiding `previous` when another
	one is possible; random among the rest. nil without modes.
]]
function RotationRules.PickMode(modes: { string }, previous: string?, random: Random): string?
	if #modes == 0 then
		return nil
	end
	local pool: { string } = {}
	for _, modeId in modes do
		if modeId ~= previous and table.find(pool, modeId) == nil then
			table.insert(pool, modeId)
		end
	end
	if #pool == 0 then
		return modes[1] -- the previous mode is the only one this map hosts
	end
	return pool[random:NextInteger(1, #pool)]
end

------------------------------------------------------------------------------------------------
-- (map voting 2026-10-22, reference/map_voting/PLAN.md §6 O1-O7, D2 / D5 / D18; build/CONTRACT.md "Options")
-- Mode options: every vote option is a mode on a map ("<MapId>:<ModeId>"), and the winner sets both. Used by the
-- lobby rotation (RotationMachine, RotationConfig.VoteModes) and by the arcade match servers' next-match vote
-- (MatchmakingService.MatchVote). TallyVotes above counts these option ids like map ids.
------------------------------------------------------------------------------------------------

-- A map that can host a round and the modes it hosts (RotationMachine's Candidate fits; other fields are ignored).
export type ModeCandidate = { MapId: string, Modes: { string } }

-- The round just played.
export type LastRound = { MapId: string, ModeId: string }

export type ModeOption = {
	Id: string, -- RotationRules.OptionId(MapId, ModeId)
	MapId: string,
	ModeId: string,
	Replay: boolean, -- the map + mode just played (the REPLAY! card)
}

-- The id of the vote option that plays `modeId` on `mapId`: "<MapId>:<ModeId>" (e.g. "TidewaterPlaza:TeamDeathmatch").
function RotationRules.OptionId(mapId: string, modeId: string): string
	return mapId .. ":" .. modeId
end

--[[
	The vote's options, one per mode of `voteModes` (in that order; a mode listed twice counts once) that at least one of
	`candidates` hosts (candidates[i].Modes); a mode no candidate hosts drops out (fewer options).
	* The mode just played (`last.ModeId`) keeps the map just played while that map still hosts it: Replay = true (D5).
	  `replay` = false (RotationConfig.VoteReplay = false) treats it like the other modes.
	* Every other mode takes a random map among its hosts, avoiding the map just played (`last.MapId`) when another
	  host exists. Replay is true exactly when an option is the map + mode just played (so with `replay` false it is
	  still tagged when it comes up anyway, e.g. the only host).
	`last` nil (nothing played yet): random hosts, no Replay. A mode whose pool holds one map draws nothing from
	`random`; otherwise one NextInteger per mode, in `voteModes` order (deterministic with a seeded Random).
	Returns { { Id, MapId, ModeId, Replay } }; display names are the caller's (MapService / the candidates).
]]
function RotationRules.PickModeOptions(
	candidates: { ModeCandidate },
	voteModes: { string },
	last: LastRound?,
	random: Random,
	replay: boolean?
): { ModeOption }
	local options: { ModeOption } = {}
	local seen: { [string]: boolean } = {}
	local keepReplay = replay ~= false
	for _, modeId in voteModes do
		if type(modeId) ~= "string" or seen[modeId] then
			continue
		end
		seen[modeId] = true
		local hosts: { string } = {}
		for _, candidate in candidates do
			if table.find(candidate.Modes, modeId) ~= nil and table.find(hosts, candidate.MapId) == nil then
				table.insert(hosts, candidate.MapId)
			end
		end
		if #hosts == 0 then
			continue -- no map hosts this mode: no option for it
		end
		local mapId: string
		if keepReplay and last ~= nil and last.ModeId == modeId and table.find(hosts, last.MapId) ~= nil then
			mapId = last.MapId
		else
			local pool = hosts
			if last ~= nil and #hosts > 1 and table.find(hosts, last.MapId) ~= nil then
				pool = {}
				for _, host in hosts do
					if host ~= last.MapId then
						table.insert(pool, host)
					end
				end
			end
			mapId = if #pool == 1 then pool[1] else pool[random:NextInteger(1, #pool)]
		end
		table.insert(options, {
			Id = RotationRules.OptionId(mapId, modeId),
			MapId = mapId,
			ModeId = modeId,
			Replay = last ~= nil and last.MapId == mapId and last.ModeId == modeId,
		})
	end
	return options
end

--[[
	The option a vote request names: `optionId` = the option with that Id (exact); else `mapId` (the V1 vote screen,
	the rollback, sends a MapId) = the first option on that map. nil when it names none. `options` = { { Id, MapId } }
	(ModeOption, RotationVoteOption and RotationMachine's vote options all fit).
]]
function RotationRules.ResolveVoteOption(options: { { Id: string, MapId: string } }, optionId: string?, mapId: string?): string?
	if optionId ~= nil then
		for _, option in options do
			if option.Id == optionId then
				return option.Id
			end
		end
		return nil
	end
	if mapId ~= nil then
		for _, option in options do
			if option.MapId == mapId then
				return option.Id
			end
		end
	end
	return nil
end

return table.freeze(RotationRules)
