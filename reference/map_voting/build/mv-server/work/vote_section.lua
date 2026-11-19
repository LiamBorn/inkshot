-- (map voting 2026-10-22) A vote option for `candidate`: the map (map-only path: Id = MapId) or, with `modeId`, that
-- mode on it (Id "<MapId>:<ModeId>").
local function voteOption(candidate: Candidate, modeId: string?, replay: boolean?): VoteOption
	return {
		Id = if modeId ~= nil then RotationRules.OptionId(candidate.MapId, modeId) else candidate.MapId,
		MapId = candidate.MapId,
		ModeId = modeId,
		DisplayName = candidate.DisplayName,
		Modes = candidate.Modes,
		Replay = replay,
	}
end

local function findCandidate(candidates: { Candidate }, mapId: string): Candidate?
	for _, candidate in candidates do
		if candidate.MapId == mapId then
			return candidate
		end
	end
	return nil
end

-- (map voting 2026-10-22) RotationConfig.VoteModes when it lists a mode: every option is a mode on a map; nil (or an
-- empty list) = the map-only vote (the rollback).
function RotationMachine._voteModes(self: RotationMachine): { string }?
	local modes = (self._config :: any).VoteModes
	if type(modes) == "table" and #modes > 0 then
		return modes
	end
	return nil
end

-- (map voting 2026-10-22) The round just played (the mode options' Replay and the map they avoid), or nil.
function RotationMachine._lastRound(self: RotationMachine): RotationRules.LastRound?
	local mapId, modeId = self._previousMapId, self._previousModeId
	if mapId == nil or modeId == nil or mapId == "" or modeId == "" then
		return nil
	end
	return { MapId = mapId, ModeId = modeId }
end

-- The map-only options (VoteModes nil): min(VoteOptions, #maps) maps in random order; (admin panel 2026-10-08) a pinned
-- map is one of them (the lock picks it: the reveal names it).
function RotationMachine._mapOptions(self: RotationMachine, candidates: { Candidate }): { VoteOption }
	local ids: { string } = {}
	local byId: { [string]: Candidate } = {}
	for _, candidate in candidates do
		table.insert(ids, candidate.MapId)
		byId[candidate.MapId] = candidate
	end
	local options: { VoteOption } = {}
	for _, mapId in RotationRules.PickVoteOptions(ids, self._config.VoteOptions, self._random) do
		table.insert(options, voteOption(byId[mapId], nil, nil))
	end
	local pick = self._pick
	local pinned = if pick ~= nil then pick.MapId else nil
	if pinned ~= nil and byId[pinned] ~= nil then
		local offered = false
		for _, option in options do
			if option.MapId == pinned then
				offered = true
				break
			end
		end
		if not offered then
			if #options >= math.max(1, self._config.VoteOptions) then
				options[#options] = voteOption(byId[pinned], nil, nil)
			else
				table.insert(options, voteOption(byId[pinned], nil, nil))
			end
		end
	end
	return options
end

-- (map voting 2026-10-22) The mode options (RotationConfig.VoteModes): RotationRules.PickModeOptions over the candidates
-- with the round just played (Replay unless RotationConfig.VoteReplay = false), in VoteModes order.
function RotationMachine._modeOptions(self: RotationMachine, candidates: { Candidate }, voteModes: { string }): { VoteOption }
	local options: { VoteOption } = {}
	local picked = RotationRules.PickModeOptions(
		candidates :: any,
		voteModes,
		self:_lastRound(),
		self._random,
		(self._config :: any).VoteReplay ~= false
	)
	for _, pick in picked do
		local candidate = findCandidate(candidates, pick.MapId)
		if candidate ~= nil then
			table.insert(options, voteOption(candidate, pick.ModeId, pick.Replay))
		end
	end
	return options
end

--[[
	(map voting 2026-10-22) Mode options: the round the admin's pin names, as one map + mode, for the vote: both = as
	pinned (the map must still host the mode); a map = an option already offered on it (not the previous mode while
	another is offered), else a mode it hosts (PickMode: not the previous one when it hosts another); a mode = that
	mode's option (its map), else a map hosting it (_resolvePick). nil when it can't be played now.
]]
function RotationMachine._pinnedOption(self: RotationMachine, vote: Vote, pick: Pick, candidates: { Candidate }): NextRound?
	local mapId, modeId = pick.MapId, pick.ModeId
	if mapId ~= nil then
		local found = findCandidate(candidates, mapId)
		if found == nil then
			return nil
		end
		if modeId ~= nil then
			return if table.find(found.Modes, modeId) ~= nil then { MapId = mapId, ModeId = modeId } else nil
		end
		local offered: { string } = {}
		for _, option in vote.Options do
			local optionMode = option.ModeId
			if option.MapId == mapId and optionMode ~= nil and optionMode ~= self._previousModeId then
				table.insert(offered, optionMode)
			end
		end
		local picked = RotationRules.PickMode(if #offered > 0 then offered else found.Modes, self._previousModeId, self._random)
		return if picked ~= nil then { MapId = mapId, ModeId = picked } else nil
	end
	if modeId == nil then
		return nil
	end
	for _, option in vote.Options do
		if option.ModeId == modeId then
			local host = findCandidate(candidates, option.MapId)
			if host ~= nil and table.find(host.Modes, modeId) ~= nil then
				return { MapId = option.MapId, ModeId = modeId }
			end
		end
	end
	return self:_resolvePick(pick)
end

-- (map voting 2026-10-22) Every ballot on `optionId` goes (its option left the vote).
function RotationMachine._dropBallots(self: RotationMachine, vote: Vote, optionId: string)
	for voter, id in vote.Ballots do
		if id == optionId then
			vote.Ballots[voter] = nil
			local at = table.find(vote.Order, voter)
			if at ~= nil then
				table.remove(vote.Order, at)
			end
			self._dirty = true
		end
	end
end

--[[
	(map voting 2026-10-22) Makes `round` one of the mode options: an option with its Id stays as it is; otherwise it
	replaces the option of its mode, else the last option when the vote already offers one per VoteModes mode, else it
	joins the end. Ballots on a replaced option are dropped (that card is gone). Returns its option Id (nil when its map
	is no candidate now).
]]
function RotationMachine._ensureOption(self: RotationMachine, vote: Vote, round: NextRound, candidates: { Candidate }): string?
	local id = RotationRules.OptionId(round.MapId, round.ModeId)
	for _, option in vote.Options do
		if option.Id == id then
			return id
		end
	end
	local found = findCandidate(candidates, round.MapId)
	if found == nil then
		return nil
	end
	local last = self:_lastRound()
	local option = voteOption(found, round.ModeId, last ~= nil and last.MapId == round.MapId and last.ModeId == round.ModeId)
	local at: number? = nil
	for index, existing in vote.Options do
		if existing.ModeId == round.ModeId then
			at = index
			break
		end
	end
	if at == nil and #vote.Options > 0 and #vote.Options >= #(self:_voteModes() or {}) then
		at = #vote.Options
	end
	if at ~= nil then
		local replaced = vote.Options[at].Id
		vote.Options[at] = option
		self:_dropBallots(vote, replaced)
	else
		table.insert(vote.Options, option)
	end
	self._dirty = true
	return id
end

--[[
	(admin panel 2026-10-08; map voting 2026-10-22) Mode options: the admin's pin as one of the vote's options
	(_pinnedOption, _ensureOption), and the pin becomes exactly that map + mode, so the lock plays the card shown. Returns
	its option Id, or nil (no pin, a map-only vote, or a pin that can't be played now: the lock then ignores it).
]]
function RotationMachine._offerPick(self: RotationMachine, vote: Vote, candidates: { Candidate }?): string?
	local pick = self._pick
	if pick == nil or not vote.ByMode then
		return nil
	end
	local list = candidates or self:_candidates()
	local round = self:_pinnedOption(vote, pick, list)
	if round == nil then
		return nil
	end
	local id = self:_ensureOption(vote, round, list)
	if id ~= nil then
		self._pick = { MapId = round.MapId, ModeId = round.ModeId }
	end
	return id
end

function RotationMachine._openVote(self: RotationMachine, now: number)
	local candidates = self:_candidates()
	local voteModes = self:_voteModes()
	local vote: Vote = {
		Options = if voteModes ~= nil then self:_modeOptions(candidates, voteModes) else self:_mapOptions(candidates),
		EndsAt = now + self:_voteDuration(),
		Ballots = {},
		Order = {},
		ByMode = voteModes ~= nil,
		Locked = false,
		WinnerOptionId = nil,
		WinnerMapId = nil,
	}
	self._vote = vote
	-- (map voting 2026-10-22) mode options: a pinned round is one of the cards (it wins the lock; the reveal shows it)
	self:_offerPick(vote, candidates)
	self._phase = "Voting"
	self._resultsEndsAt = nil
	if #vote.Options == 0 then
		self:_warnOnce("novote", "no rotation map can host a rotation mode: no vote")
	end
	self:_broadcast()
end

-- The map-only lock (VoteModes nil): the most voted map (ties and no votes: random among the tied) and a mode it hosts
-- (not the previous one when it hosts another); (admin panel 2026-10-08) an admin's pin replaces the vote's pick and the
-- reveal shows the pinned map. Returns the winning map.
function RotationMachine._lockMapVote(self: RotationMachine, vote: Vote): string?
	local ids: { string } = {}
	for _, option in vote.Options do
		table.insert(ids, option.Id)
	end
	local winner = RotationRules.TallyVotes(ids, vote.Ballots, self._random)
	vote.WinnerMapId = winner
	self._next = nil
	if winner ~= nil then
		for _, option in vote.Options do
			if option.MapId == winner then
				local modeId = RotationRules.PickMode(option.Modes, self._previousModeId, self._random)
				if modeId ~= nil then
					self._next = { MapId = winner, ModeId = modeId }
					self._mapId = winner
					self._modeId = modeId
				end
				break
			end
		end
	end
	if self._next == nil then
		self._next = self:_randomRound()
	end
	if self:_applyPick() and self._next ~= nil then
		vote.WinnerMapId = (self._next :: NextRound).MapId
		winner = vote.WinnerMapId
	end
	vote.WinnerOptionId = vote.WinnerMapId -- (map voting 2026-10-22) map options: Id = MapId
	return winner
end

--[[
	(map voting 2026-10-22) The mode-options lock: the most voted option (ties and no votes: random among the tied) sets
	the next round's map AND mode (no PickMode); an admin's pin wins instead, as one of the options (_offerPick: a pin
	set during the vote joins now). No option at all: a random next round, no winner shown. Returns the winning option.
]]
function RotationMachine._lockModeVote(self: RotationMachine, vote: Vote): string?
	local ids: { string } = {}
	for _, option in vote.Options do
		table.insert(ids, option.Id)
	end
	local winnerId = RotationRules.TallyVotes(ids, vote.Ballots, self._random)
	local pick = self._pick
	if pick ~= nil then
		local pinned = self:_offerPick(vote)
		if pinned ~= nil then
			winnerId = pinned
			self._log:Info("next round pinned: %s", pinned)
		else
			self._log:Info("the pinned next round (%s on %s) can't be played now: ignored", tostring(pick.ModeId), tostring(pick.MapId))
		end
		self._pick = nil -- used up either way
	end
	self._next = nil
	local winner: VoteOption? = nil
	for _, option in vote.Options do
		if option.Id == winnerId then
			winner = option
			break
		end
	end
	local modeId = if winner ~= nil then winner.ModeId else nil
	if winner ~= nil and modeId ~= nil then
		self._next = { MapId = winner.MapId, ModeId = modeId }
		self._mapId = winner.MapId
		self._modeId = modeId
		vote.WinnerOptionId = winner.Id
		vote.WinnerMapId = winner.MapId
	else
		self._next = self:_randomRound()
	end
	return vote.WinnerOptionId
end

function RotationMachine._lockVote(self: RotationMachine)
	local vote = self._vote
	if vote == nil or vote.Locked then
		return
	end
	vote.Locked = true
	local winner = if vote.ByMode then self:_lockModeVote(vote) else self:_lockMapVote(vote)
	self:_stageLooks(self:_nextRoundBots(nil)) -- (Chat 44) the chosen mode's bot count
	self._phase = "Loading"
	self._log:Info(
		"vote locked: %s -> %s",
		tostring(winner),
		if self._next ~= nil then (self._next :: NextRound).ModeId .. " on " .. (self._next :: NextRound).MapId else "nothing"
	)
	self:_broadcast()
end

--[[
	A ballot for the option `optionId` (one per player, changeable until the vote locks): an option's Id, "<MapId>:<ModeId>"
	with RotationConfig.VoteModes, the MapId on the map-only path ((map voting 2026-10-22) a { MapId } request names the
	first option on that map: ResolveVoteOption). Returns (true, nil) or (false, reason): Disabled, NotVoting,
	NotAnOption.
]]
function RotationMachine.SubmitVote(self: RotationMachine, player: any, optionId: string): (boolean, string?)
	if not self._enabled then
		return false, "Disabled"
	end
	local vote = self._vote
	if self._phase ~= "Voting" or vote == nil or vote.Locked then
		return false, "NotVoting"
	end
	local offered = false
	for _, option in vote.Options do
		if option.Id == optionId then
			offered = true
			break
		end
	end
	if not offered then
		return false, "NotAnOption"
	end
	if vote.Ballots[player] ~= optionId then
		vote.Ballots[player] = optionId
		local at = table.find(vote.Order, player)
		if at ~= nil then
			table.remove(vote.Order, at)
		end
		table.insert(vote.Order, player) -- vote order: a changed ballot is the newest on its option
		self._dirty = true
		self:_checkEarlyLock(self._env.Now())
	end
	return true, nil
end

--[[
	(map voting 2026-10-22) The option of the current vote (open or locked) a request names: `optionId` = the option with
	that Id; else `mapId` (the V1 screen's { MapId }, the DevBridge) = the first option on that map. Returns (its Id, its
	MapId), or (nil, nil) without a vote or a match (RotationRules.ResolveVoteOption).
]]
function RotationMachine.ResolveVoteOption(self: RotationMachine, optionId: string?, mapId: string?): (string?, string?)
	local vote = self._vote
	if vote == nil then
		return nil, nil
	end
	local id = RotationRules.ResolveVoteOption(vote.Options, optionId, mapId)
	if id ~= nil then
		for _, option in vote.Options do
			if option.Id == id then
				return id, option.MapId
			end
		end
	end
	return nil, nil
end
