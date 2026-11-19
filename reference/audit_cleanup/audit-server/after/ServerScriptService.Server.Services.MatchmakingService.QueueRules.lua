--!strict
--[[
	QueueRules — (matchmaking 2026-10-20, reference/matchmaking/build/CONTRACT.md; BACKEND.md C) which playlists this
	server offers and who may start a search, as pure functions of what MatchmakingService knows (specs drive them):

	  Availability (QueueService:SetPlaylistAvailability), first refusal wins:
	    * a match server offers nothing: "MatchServer" (it runs its one match; a crafted request is refused);
	    * phase 1 (the in-server launcher) offers nothing while the lobby rotation runs: "RotationRunning" (Chat 44:
	      the rotation owns this server's MatchService);
	    * ranked never forms on a phase 2 lobby server (F8): RankedService forms ranked matches IN this server and only
	      checks that MatchService is idle, so in the rotation's idle gap it would take the lobby's MatchService:
	      "RotationRunning" while the rotation runs, else "PlaylistUnavailable";
	    * (audit 2026-11-12, server_match#2) ranked never on a live server while its results can't be saved
	      (RankedConfig.Storage.UseDataStores off: records live in one server's memory; Context.RankedSaves overrides the
	      switch for specs): "PlaylistUnavailable". Studio keeps ranked on its sandbox store, as before;
	    * (audit 2026-11-13, round 4: Remove Ranked) no ranked playlist while ranked is removed (RankedConfig.Enabled
	      false; Context.RankedEnabled overrides it for specs), Studio included: "PlaylistUnavailable";
	    * Studio-only playlists only in Studio: "PlaylistUnavailable";
	    * phase 1 needs MatchService:StartMatch: "MatchmakingUnavailable";
	    * then the catalog (the mode and a map for it: "NotQueueable" / "ModeUnavailable" / "NoMapForMode").
	  So on a phase 2 lobby server every other playlist is offered while the rotation runs (D7: it keeps running).

	  Eligibility (QueueService:SetEligibilityCheck), per member of the search:
	    * "InCustomLobby"; "InMatch" (phase 1: a match this server launched);
	    * "InRound" (DC2): deployed in the lobby's running round. Such a player has no queue UI, and a crafted
	      request must not pull them out of a fight; a deploy cancels a running search (MatchmakingService,
	      reason "Deployed").
	Owner: matchmaking build (mm-srv).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)

export type Catalog = { IsPlaylistAvailable: (playlist: any) -> (boolean, string?) }

export type Context = {
	IsMatchServer: boolean,
	RotationRuns: boolean, -- the rotation's roster policy owns this server's MatchService
	LauncherKind: "InServer" | "ReservedServer",
	IsStudio: boolean,
	PortAvailable: boolean, -- MatchService:StartMatch exists
	Catalog: Catalog,
	RankedSaves: boolean?, -- (audit 2026-11-12) ranked results can be saved (default RankedConfig.Storage.UseDataStores)
	RankedEnabled: boolean?, -- (audit 2026-11-13, round 4: Remove Ranked) ranked is on (default RankedConfig.Enabled ~= false)
}

export type Member = {
	InCustomLobby: boolean,
	InMatch: boolean,
	Deployed: boolean, -- Player attribute Deployed: a combatant of the lobby's running round
	RotationRuns: boolean,
}

local QueueRules = {}

function QueueRules.availability(playlist: any, context: Context): (boolean, string?)
	if context.IsMatchServer then
		return false, "MatchServer"
	end
	local rotation = context.RotationRuns
	if rotation and context.LauncherKind == "InServer" then
		return false, "RotationRunning"
	end
	if playlist.Ranked == true and (rotation or context.LauncherKind == "ReservedServer") then
		return false, if rotation then "RotationRunning" else "PlaylistUnavailable"
	end
	-- (audit 2026-11-13, round 4: Remove Ranked) ranked is removed: no ranked playlist is offered anywhere, Studio included
	local rankedOn = if context.RankedEnabled ~= nil then context.RankedEnabled else RankedConfig.Enabled ~= false
	if playlist.Ranked == true and not rankedOn then
		return false, "PlaylistUnavailable"
	end
	-- (audit 2026-11-12, server_match#2 / shared#38) a live server never opens a ranked queue whose results can't be saved
	local saves = if context.RankedSaves ~= nil then context.RankedSaves else RankedConfig.Storage.UseDataStores == true
	if playlist.Ranked == true and not context.IsStudio and not saves then
		return false, "PlaylistUnavailable"
	end
	if playlist.StudioOnly and not context.IsStudio then
		return false, "PlaylistUnavailable"
	end
	if context.LauncherKind == "InServer" and not context.PortAvailable then
		return false, "MatchmakingUnavailable"
	end
	return context.Catalog.IsPlaylistAvailable(playlist)
end

function QueueRules.eligibility(member: Member): (boolean, string?)
	if member.InCustomLobby then
		return false, "InCustomLobby"
	end
	if member.InMatch then
		return false, "InMatch"
	end
	if member.Deployed and member.RotationRuns then
		return false, "InRound"
	end
	return true, nil
end

return QueueRules
