SRC = "../after/MatchmakingService.lua"  # live after step 3 (30674 / 2494162282)
OUT = "../after/MatchmakingService.s4.lua"

EDITS = [
    (
        """local MatchReconnect = require(script.MatchReconnect)
local TeleportAdapter = require(script.TeleportAdapter)
""",
        """local MatchReconnect = require(script.MatchReconnect)
local QueueRules = require(script.QueueRules) -- (matchmaking 2026-10-20)
local TeleportAdapter = require(script.TeleportAdapter)
""",
    ),
    (
        """	QueueService:SetEligibilityCheck(function(player: Player): (boolean, string?)
		if getLobbies():IsInLobby(player.UserId) then
			return false, "InCustomLobby"
		end
		if inMatch[player.UserId] ~= nil then
			return false, "InMatch"
		end
		return true, nil
	end)

	QueueService:SetPlaylistAvailability(function(playlist: Playlist): (boolean, string?)
		-- (matchmaking 2026-10-20) a match server runs its one match: no queue there (a crafted request is refused)
		if Deployment.IsMatchServer() then
			return false, "MatchServer"
		end
		if rotationRuns() then
			return false, "RotationRunning" -- (Chat 44) no queue search (solo, party, ranked) while the rotation runs
		end
		if playlist.StudioOnly and not RunService:IsStudio() then
			return false, "PlaylistUnavailable"
		end
		-- Phase 1 cannot run a queued match without MatchService:StartMatch (skeleton builds).
		if getLauncher().Kind == "InServer" and not getPort():IsAvailable() then
			return false, "MatchmakingUnavailable"
		end
		return (catalog :: Catalog.Catalog).IsPlaylistAvailable(playlist)
	end)""",
        """	-- (matchmaking 2026-10-20) QueueRules (pure, specced): + "InRound" for a player deployed in the lobby's round
	QueueService:SetEligibilityCheck(function(player: Player): (boolean, string?)
		return QueueRules.eligibility({
			InCustomLobby = getLobbies():IsInLobby(player.UserId),
			InMatch = inMatch[player.UserId] ~= nil,
			Deployed = player:GetAttribute(Keys.PlayerAttributes.Deployed) == true,
			RotationRuns = rotationRuns(),
		})
	end)

	-- (matchmaking 2026-10-20) QueueRules: a match server offers nothing ("MatchServer"); a phase 2 lobby queues while
	-- the rotation runs (ranked excepted, F8); phase 1 still refuses every search while it runs (Chat 44)
	QueueService:SetPlaylistAvailability(function(playlist: Playlist): (boolean, string?)
		return QueueRules.availability(playlist, {
			IsMatchServer = Deployment.IsMatchServer(),
			RotationRuns = rotationRuns(),
			LauncherKind = getLauncher().Kind,
			IsStudio = RunService:IsStudio(),
			PortAvailable = getPort():IsAvailable(),
			Catalog = catalog :: Catalog.Catalog,
		})
	end)""",
    ),
    (
        """	maid:Add(PlayerUtil.onPlayerAdded(function(player: Player)
		getLobbies():RestorePlayer(player)
""",
        """	maid:Add(PlayerUtil.onPlayerAdded(function(player: Player)
		getLobbies():RestorePlayer(player)
		-- (matchmaking 2026-10-20, DC2) a deploy into the lobby's round cancels a running search ("Deployed"); the
		-- connection lives on the Player and goes with it
		player:GetAttributeChangedSignal(Keys.PlayerAttributes.Deployed):Connect(function()
			if player:GetAttribute(Keys.PlayerAttributes.Deployed) == true and QueueService:IsSearching(player.UserId) then
				QueueService:Leave(player, "Deployed")
			end
		end)
""",
    ),
]
