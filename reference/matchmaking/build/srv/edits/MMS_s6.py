SRC = "../after/MatchmakingService.lua"  # live after step 5 (43292 / 1803081839)
OUT = "../after/MatchmakingService.s6.lua"

EDITS = [
    (
        """	TeleportWatch (retries; a failed teleport searches again with the original start). Solo playlists launch alone
	from the player's own server.""",
        """	TeleportWatch (retries; a failed teleport searches again with the original start). Solo playlists launch alone
	from the player's own server. Arcade drop-in playlists (JoinInProgress) fill the open match servers first
	(OpenMatches: a late joiner's seat is claimed, its ticket is Late) and the match server admits only claimed late
	joiners, keeps its registry entry fresh and makes sure each one plays (a bot gives up its seat).""",
    ),
    (
        """local TeleportWatch = require(script.TeleportWatch) -- (matchmaking 2026-10-20)
""",
        """local TeleportWatch = require(script.TeleportWatch) -- (matchmaking 2026-10-20)
local OpenMatches = require(script.OpenMatches) -- (matchmaking 2026-10-20)
""",
    ),
    (
        """local soloLaunching: { [string]: boolean } = {}
""",
        """local soloLaunching: { [string]: boolean } = {}
local openMatches: OpenMatches.OpenMatchesRegistry? = nil -- (matchmaking 2026-10-20) phase 2: the arcade registry
""",
    ),
    # launchPlan: a new arcade match takes late joiners at once
    (
        """					TeamSize = settings.TeamSize,
				}, entry.SourceJobId)
			end
		end
	end
	log:Info(
		"match %s formed for %s: %d human(s), %d bot slot(s), map %s",""",
        """					TeamSize = settings.TeamSize,
				}, entry.SourceJobId)
			end
		end
		-- (matchmaking 2026-10-20, Arcade) a drop-in match takes late joiners from now on, before its server even booted;
		-- the match server keeps the entry fresh once its match runs
		local registry = openMatches
		if registry ~= nil and playlist.JoinInProgress == true and type(result.PrivateServerId) == "string" then
			local cap = MatchFormer.HumanCap(playlist)
			registry:Publish({
				MatchId = result.MatchId,
				QueueId = plan.QueueId,
				PrivateServerId = result.PrivateServerId :: string,
				PlaceId = result.PlaceId or 0,
				AccessCode = result.AccessCode or "",
				ModeId = settings.ModeId,
				MapId = settings.MapId,
				TeamSize = settings.TeamSize,
				MaxHumans = cap,
				Humans = table.clone(plan.UserIds),
				Admitted = {},
				Open = plan.HumanCount < cap,
				EndsAt = nil,
				UpdatedAt = now,
			}, QueueConfig.Matchmaking.RosterWait + QueueConfig.Matchmaking.OpenMatchTtl)
		end
	end
	log:Info(
		"match %s formed for %s: %d human(s), %d bot slot(s), map %s",""",
    ),
    # formationPass: late placement first
    (
        """	local launched = 0
	for _, candidate in candidates do
		local plan = MatchFormer.Form(candidate.Playlist, candidate.Entries, now)""",
        """	local launched = 0
	for _, candidate in candidates do
		-- (matchmaking 2026-10-20, Arcade) a drop-in playlist's searchers go into its open match servers first
		local entries = candidate.Entries
		local registry = openMatches
		if registry ~= nil and candidate.Playlist.JoinInProgress == true and currentPool.Kind == "MemoryStore" then
			local placements
			entries, placements = OpenMatches.placeLate({
				Registry = registry,
				Pool = currentPool,
				QueueId = candidate.Playlist.Id,
				Entries = entries,
				Now = now,
				AdmitTtl = QueueConfig.Matchmaking.OpenMatchAdmitTtl,
				NewToken = function(): string
					return HttpService:GenerateGUID(false)
				end,
				Log = log,
			})
			for _, placement in placements do
				log:Info("search %s joins arcade match %s in progress", placement.EntryId, placement.MatchId)
			end
		end
		local plan = if #entries > 0 then MatchFormer.Form(candidate.Playlist, entries, now) else nil""",
    ),
    # the match server: admission, keeper, seat safety net (before startReceiver)
    (
        """--[[
	A match server's receiver (the Studio trip's too, on the mock store), wired to MatchService (phases, quits, the end)""",
        """--[[
	(matchmaking 2026-10-20, Arcade) A late joiner plays: MatchService admits a joiner on its own while the roster has
	room (BotService makes room in a full bot-filled match). If it did not, a match bot of the fullest team leaves and
	AddParticipant takes the joiner in. The Player's MatchTeamId follows its team (the arrival screen's ink).
]]
local function ensureInMatch(player: Player)
	task.spawn(function()
		local deadline = os.clock() + 15
		local id: number? = nil
		while os.clock() < deadline and player.Parent ~= nil do
			local value = player:GetAttribute(Keys.PlayerAttributes.CombatantId)
			if type(value) == "number" then
				id = value
				break
			end
			task.wait(0.25)
		end
		if id == nil then
			return
		end
		task.wait(0.5) -- MatchService / BotService see the new combatant first
		local port = getPort()
		if not port:IsInMatch(id) then
			local ok, reason = port:AddParticipant(id, nil)
			if not ok and reason == "Full" then
				local freed = pcall(function()
					local BotService = require(script.Parent.BotService) :: any
					local counts: { [number]: number } = {}
					local bots: { [number]: { number } } = {}
					for teamId, members in MatchService:GetRoster() do
						counts[teamId] = #members
						for _, member in members do
							if member.Kind == "Bot" then
								bots[teamId] = bots[teamId] or {}
								table.insert(bots[teamId], member.Id)
							end
						end
					end
					local bestTeam, bestCount = nil, -1
					for teamId, list in bots do
						if #list > 0 and (counts[teamId] or 0) > bestCount then
							bestTeam, bestCount = teamId, counts[teamId] or 0
						end
					end
					if bestTeam ~= nil then
						BotService:RemoveBot(bots[bestTeam][1])
					end
				end)
				if freed then
					ok, reason = port:AddParticipant(id, nil)
				end
			end
			log:Info("late joiner %d: AddParticipant %s %s", player.UserId, tostring(ok), tostring(reason))
		end
		local combatants = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
		local record = if combatants then combatants:FindFirstChild(tostring(id)) else nil
		local teamId = if record then record:GetAttribute(Keys.CombatantAttributes.TeamId) else nil
		if type(teamId) == "number" and player.Parent ~= nil then
			player:SetAttribute(Keys.MatchmakingAttributes.MatchTeamId, teamId)
		end
	end)
end

-- (matchmaking 2026-10-20, Arcade) An arriving player the record does not name may stay only with a seat claimed in
-- the arcade registry (a late joiner); they then play (ensureInMatch).
local function admitLate(player: Player, record: MatchPlaceReceiver.MatchRecord, privateServerId: string): boolean
	local registry = openMatches
	local queueId = record.QueueId
	local playlist = if queueId ~= nil then QueueConfig.Playlists[queueId] else nil
	if registry == nil or queueId == nil or playlist == nil or playlist.JoinInProgress ~= true then
		return false
	end
	if not registry:IsAdmitted(queueId, privateServerId, player.UserId) then
		return false
	end
	ensureInMatch(player)
	return true
end

local LIVE_PHASES: { [string]: boolean } = { Loading = true, Intro = true, Playing = true, FinalPhase = true }

--[[
	(matchmaking 2026-10-20, Arcade) The match server keeps its registry entry fresh every OpenMatchRefresh s: the humans
	here, open while it has room and more than OpenMatchMinTimeLeft s left; the entry goes once the match is over.
]]
local function keepOpenMatch(record: MatchPlaceReceiver.MatchRecord, privateServerId: string)
	local registry = openMatches
	local queueId = record.QueueId
	local playlist = if queueId ~= nil then QueueConfig.Playlists[queueId] else nil
	if registry == nil or queueId == nil or playlist == nil or playlist.JoinInProgress ~= true then
		return
	end
	local settings = QueueConfig.Matchmaking
	local port = getPort()
	maid:Add(task.spawn(function()
		local seenLive = false
		while true do
			local phase = port:GetPhase()
			local live = phase ~= nil and LIVE_PHASES[phase] == true
			seenLive = seenLive or live
			if seenLive and not live then
				registry:Close(queueId, privateServerId) -- Ended / Results / Resetting / idle: over
				return
			end
			local humans: { number } = {}
			local receiver = activeReceiver
			for _, player in Players:GetPlayers() do
				if receiver ~= nil and receiver:IsMember(player.UserId) then
					table.insert(humans, player.UserId)
				end
			end
			local remaining = port:GetTimeRemaining()
			local timeLeft = remaining == nil or remaining <= 0 or remaining > settings.OpenMatchMinTimeLeft
			registry:Keep(queueId, privateServerId, {
				Humans = humans,
				Open = live and timeLeft,
				EndsAt = if remaining ~= nil and remaining > 0 then serverNow() + remaining else nil,
			})
			task.wait(settings.OpenMatchRefresh)
		end
	end))
end

--[[
	A match server's receiver (the Studio trip's too, on the mock store), wired to MatchService (phases, quits, the end)""",
    ),
    (
        """		IsReady = profileLoaded,
		-- (matchmaking 2026-10-20) back to a lobby through TeleportWatch ("ToLobby": retried until it works)""",
        """		IsReady = profileLoaded,
		-- (matchmaking 2026-10-20, Arcade) late joiners with a claimed seat; the registry entry kept fresh once it runs
		Admit = function(player: Player, record: MatchPlaceReceiver.MatchRecord): boolean
			return admitLate(player, record, privateServerId)
		end,
		OnStarted = function(record: MatchPlaceReceiver.MatchRecord)
			keepOpenMatch(record, privateServerId)
		end,
		-- (matchmaking 2026-10-20) back to a lobby through TeleportWatch ("ToLobby": retried until it works)""",
    ),
    # Init: the registry
    (
        """		maid:Add(TeleportService.TeleportInitFailed:Connect(function(player: Player, result: Enum.TeleportResult, message: string)""",
        """		-- (matchmaking 2026-10-20, Arcade) the open arcade match servers
		openMatches = OpenMatches.new({
			Store = Deployment.GetMemoryStore(),
			Now = serverNow,
			Ttl = QueueConfig.Matchmaking.OpenMatchTtl,
			AdmitTtl = QueueConfig.Matchmaking.OpenMatchAdmitTtl,
			Log = log,
		})
		maid:Add(TeleportService.TeleportInitFailed:Connect(function(player: Player, result: Enum.TeleportResult, message: string)""",
    ),
]
