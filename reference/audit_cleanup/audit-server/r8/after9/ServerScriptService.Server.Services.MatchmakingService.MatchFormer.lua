--!strict
--[[
	MatchFormer — pure match formation from queue entries.

	* Groups are taken oldest first; parties never split. In team modes each group goes to the team
	  with the most free room that fits it (ties: lower TeamId), which spreads solo humans evenly and
	  leaves the gaps for bots. Free-for-all groups all get TeamId 0.
	* Search expansion (Playlist.SearchExpansion) decides how many humans are enough: the longer the
	  oldest selected group has waited, the fewer humans are required; bots fill the remaining slots
	  when the playlist allows bot fill (a playlist without bot fill always needs a full lobby).
	* BuildSettings turns a plan into the MatchSettings handed to MatchService:StartMatch.
	* (matchmaking 2026-10-20) Arcade playlists cap the humans per match at Playlist.MaxHumans (HumanCap; bots fill
	  the rest of MaxPlayers), and team-mode settings carry TeamSize, so a queued Duels 1v1 is filled to 1v1 (it was
	  filled to the mode's MaxPlayers before).
	* (real players first 2026-11-06, reference/matchmaking/real_player_first) Playlist.RealPlayerWait: before it a match
	  starts only when real players stand on two sides (two teams with a human; free-for-all: two humans) or it is full
	  of humans; after it, with whoever searches and bots in the empty seats. The Duels and the arcade cards wait 12 s.
	* (audit 2026-11-14, round 8: Regions) Form's optional RegionRules (QueueConfig.Matchmaking.RegionFirst): one
	  region at a time (an unknown region fits any) until the oldest search has waited WidenAfter, then any region.
	Owner: Chat 21.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchTypes = require(ReplicatedStorage.Shared.Types.Match)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local QueueTypes = require(script.Parent.Parent.QueueService.QueueTypes)

type MatchSettings = MatchTypes.MatchSettings
type Playlist = QueueConfig.Playlist
type QueueEntry = QueueTypes.QueueEntry

export type Plan = {
	QueueId: string,
	ModeId: string,
	TeamCount: number,
	TeamSize: number,
	MaxPlayers: number,
	Entries: { QueueEntry },
	EntryIds: { string },
	UserIds: { number },
	Assignments: { [number]: number }, -- UserId -> TeamId (0 in free-for-all)
	HumanCount: number,
	BotSlots: number, -- empty slots bots may fill
	BotFill: boolean,
	OldestWait: number, -- seconds the oldest selected group waited
	Sides: number?, -- (2026-11-06) sides with a real player: teams with a human (free-for-all: the humans); Form sets it
}

-- (audit 2026-11-14, round 8: Regions) region-first (MatchmakingService passes it while QueueConfig.Matchmaking
-- .RegionFirst is on): WidenAfter = seconds the oldest search waits before any region may join (RegionWidenAfter)
export type RegionRules = { WidenAfter: number }

local MatchFormer = {}

local EPSILON = 1e-9

-- (audit 2026-11-14, round 8: Regions) a search's region bucket, or nil (unknown: fits any group)
local function regionOf(entry: QueueEntry): string?
	local region = entry.Region
	return if type(region) == "string" and region ~= "" then region else nil
end

local function stagesByTime(playlist: Playlist): { QueueConfig.SearchStage }
	local stages = table.clone(playlist.SearchExpansion)
	table.sort(stages, function(a, b)
		return a.After < b.After
	end)
	return stages
end

--[[
	(matchmaking 2026-10-20) The most humans one match of `playlist` takes: Playlist.MaxHumans (arcade drop-in: bots
	fill the rest of MaxPlayers), else MaxPlayers.
]]
function MatchFormer.HumanCap(playlist: Playlist): number
	local cap = playlist.MaxHumans
	if type(cap) == "number" and cap >= 1 then
		return math.min(math.floor(cap), playlist.MaxPlayers)
	end
	return playlist.MaxPlayers
end

--[[
	(real players first 2026-11-06) Seconds a search of `playlist` waits for another real player before bots fill in, or
	nil: Playlist.RealPlayerWait unset, or no bot fill (such a playlist waits for its humans anyway).
]]
function MatchFormer.RealPlayerWait(playlist: Playlist): number?
	local wait = playlist.RealPlayerWait
	if playlist.BotFill and type(wait) == "number" and wait > 0 and wait < math.huge then
		return wait
	end
	return nil
end

local function requiredFor(playlist: Playlist, fraction: number): number
	return math.clamp(math.ceil(fraction * playlist.MaxPlayers - EPSILON), 1, MatchFormer.HumanCap(playlist))
end

-- Humans needed to start after `waited` seconds of searching (always 1..MaxPlayers).
function MatchFormer.RequiredHumans(playlist: Playlist, waited: number): number
	if not playlist.BotFill then
		return MatchFormer.HumanCap(playlist)
	end
	local fraction = 1
	for _, stage in stagesByTime(playlist) do
		if waited + EPSILON >= stage.After then
			fraction = stage.MinHumansFraction
		end
	end
	return requiredFor(playlist, fraction)
end

--[[
	Seconds until a search that has waited `waited` seconds could start with `humans` humans, or
	nil when it never can (no bot fill and not enough humans). 0 = could start now.
]]
local function stageSeconds(playlist: Playlist, waited: number, humans: number): number?
	if humans >= MatchFormer.RequiredHumans(playlist, waited) then
		return 0
	end
	if not playlist.BotFill then
		return nil
	end
	for _, stage in stagesByTime(playlist) do
		if stage.After > waited and humans >= requiredFor(playlist, stage.MinHumansFraction) then
			return stage.After - waited
		end
	end
	return nil
end

function MatchFormer.SecondsUntilStart(playlist: Playlist, waited: number, humans: number): number?
	local seconds = stageSeconds(playlist, waited, humans)
	-- (real players first 2026-11-06) a lone searcher waits for a real opponent first; two or more meet at once
	local wait = MatchFormer.RealPlayerWait(playlist)
	if seconds ~= nil and wait ~= nil and humans < 2 and humans < MatchFormer.HumanCap(playlist) and waited < wait then
		seconds = math.max(seconds, wait - waited)
	end
	return seconds
end

--[[
	(Chat 28) Whether matchmaking's formation pass forms this playlist: queueable, offered on this
	server (StudioOnly playlists only in Studio) and not ranked (RankedService forms ranked matches).
	(matchmaking 2026-10-20) Nor Solo: those searches stay on their own server, whose solo pass launches them.
]]
function MatchFormer.Forms(playlist: Playlist, isStudio: boolean): boolean
	return playlist.Queueable == true
		and playlist.Ranked ~= true
		and playlist.Solo ~= true
		and (isStudio or playlist.StudioOnly ~= true)
end

--[[
	Forms at most one match from `entries` (oldest first) at server time `now`. Returns nil when no
	match can start yet.
	(audit 2026-11-14, round 8: Regions) `regional`: only searches of `groupRegion` (with none: the first region the
	group selects) and searches without a region; false = every search, as before. MatchFormer.Form below calls it.
]]
local function formGroup(
	playlist: Playlist,
	entries: { QueueEntry },
	now: number,
	regional: boolean,
	groupRegion: string?
): Plan?
	local modeId = playlist.ModeId
	if not playlist.Queueable or modeId == nil or #entries == 0 then
		return nil
	end
	local teamCount = playlist.TeamCount
	local teamSize = playlist.TeamSize
	local maxPlayers = playlist.MaxPlayers
	local maxHumans = MatchFormer.HumanCap(playlist)
	local fill: { number } = table.create(teamCount, 0)
	local selected: { QueueEntry } = {}
	local assignments: { [number]: number } = {}
	local userIds: { number } = {}
	local total = 0

	for _, entry in entries do
		-- (audit 2026-11-14, round 8: Regions) region-first: a search of another region than the group's is left for
		-- its own group (an unknown region fits any group)
		local region = if regional then regionOf(entry) else nil
		if region ~= nil and groupRegion ~= nil and region ~= groupRegion then
			continue
		end
		local size = #entry.UserIds
		if size == 0 or size > playlist.MaxPartySize or total + size > maxHumans then
			continue
		end
		local teamId = 0
		if teamCount > 0 then
			if size > teamSize then
				continue
			end
			local bestRoom = -1
			for candidate = 1, teamCount do
				local room = teamSize - fill[candidate]
				if room >= size and room > bestRoom then
					teamId, bestRoom = candidate, room
				end
			end
			if teamId == 0 then
				continue
			end
			fill[teamId] += size
		end
		for _, userId in entry.UserIds do
			assignments[userId] = teamId
			table.insert(userIds, userId)
		end
		total += size
		table.insert(selected, entry)
		if region ~= nil and groupRegion == nil then
			groupRegion = region -- (audit 2026-11-14, round 8: Regions) a group without a region takes its first one
		end
		if total >= maxHumans then
			break
		end
	end
	if #selected == 0 then
		return nil
	end

	local oldest = math.huge
	for _, entry in selected do
		oldest = math.min(oldest, entry.EnqueuedAt)
	end
	local waited = math.max(0, now - oldest)
	if total < MatchFormer.RequiredHumans(playlist, waited) then
		return nil
	end
	-- (real players first 2026-11-06) the sides with a real player: teams with a human (free-for-all: the humans). Before
	-- RealPlayerWait a match starts only against a real player (or full of humans: nobody else could join it)
	local sides = 0
	if teamCount > 0 then
		for _, count in fill do
			if count > 0 then
				sides += 1
			end
		end
	else
		sides = total
	end
	local realWait = MatchFormer.RealPlayerWait(playlist)
	if realWait ~= nil and sides < 2 and total < maxHumans and waited + EPSILON < realWait then
		return nil
	end

	local entryIds: { string } = {}
	for _, entry in selected do
		table.insert(entryIds, entry.EntryId)
	end
	return {
		QueueId = playlist.Id,
		ModeId = modeId,
		TeamCount = teamCount,
		TeamSize = teamSize,
		MaxPlayers = maxPlayers,
		Entries = selected,
		EntryIds = entryIds,
		UserIds = userIds,
		Assignments = assignments,
		HumanCount = total,
		BotSlots = if playlist.BotFill then maxPlayers - total else 0,
		BotFill = playlist.BotFill,
		OldestWait = waited,
		Sides = sides,
	}
end

--[[
	Forms at most one match from `entries` (oldest first) at server time `now`. Returns nil when no
	match can start yet.
	(audit 2026-11-14, round 8: Regions) `rules` (nil = today: regions ignored): until the oldest search has waited
	rules.WidenAfter s a match takes one region (searches without a region fit any), tried in the order each region's
	oldest search queued, so another region still forms while the oldest one waits; from then on any region, as today.
]]
function MatchFormer.Form(playlist: Playlist, entries: { QueueEntry }, now: number, rules: RegionRules?): Plan?
	if rules == nil or #entries == 0 then
		return formGroup(playlist, entries, now, false, nil)
	end
	local oldest = math.huge
	for _, entry in entries do
		oldest = math.min(oldest, entry.EnqueuedAt)
	end
	if now - oldest + EPSILON >= rules.WidenAfter then
		return formGroup(playlist, entries, now, false, nil)
	end
	local tried: { [string]: boolean } = {}
	for index, entry in entries do
		local region = regionOf(entry)
		local key = region or ""
		if not tried[key] and (region ~= nil or index == 1) then
			tried[key] = true
			local plan = formGroup(playlist, entries, now, true, region)
			if plan ~= nil then
				return plan
			end
		end
	end
	return nil
end

--[[
	Picks a map from `candidates` with `rng`, avoiding `avoid` (the previous map) when there is a
	choice. nil when there are no candidates.
]]
function MatchFormer.PickMap(candidates: { string }, rng: Random, avoid: string?): string?
	local pool: { string } = {}
	for _, mapId in candidates do
		if mapId ~= avoid then
			table.insert(pool, mapId)
		end
	end
	if #pool == 0 then
		pool = candidates
	end
	if #pool == 0 then
		return nil
	end
	return pool[rng:NextInteger(1, #pool)]
end

--[[
	The MatchSettings for MatchService:StartMatch. Quick play is never ranked. Team modes carry the
	human roster as TeamAssignments (UserId -> TeamId); free-for-all carries none (ModeService
	rejects TeamAssignments for free-for-all modes).
]]
function MatchFormer.BuildSettings(plan: Plan, mapId: string, playlist: Playlist, timeOfDay: QueueConfig.TimeOfDay): MatchSettings
	return {
		ModeId = plan.ModeId,
		MapId = mapId,
		Duration = playlist.Duration,
		ScoreLimit = nil,
		-- Kept on even when the lobby is full so a leaver's slot is backfilled (INKWAVE bot takeover).
		BotFill = playlist.BotFill,
		BotDifficulty = playlist.BotDifficulty,
		FriendlyFire = false,
		TimeOfDay = timeOfDay,
		WeaponRestrictions = nil,
		SpecialsEnabled = true,
		TeamAssignments = if plan.TeamCount > 0 then table.clone(plan.Assignments) else nil,
		-- (matchmaking 2026-10-20, BACKEND A3) the roster and the bot fill cap at TeamSize x TeamCount
		TeamSize = if plan.TeamCount > 0 then plan.TeamSize else nil,
		Ranked = false,
	}
end

return MatchFormer
