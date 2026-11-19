--!strict
--[[
	PlaylistModel — the PLAY screen's playlists from Shared/Config/QueueConfig (names, order, sizes)
	and Shared/Modes/ModeCatalog (descriptions, accent colours), plus what the menu has learnt about
	their availability. Studio-only playlists (DevTurfWar, DevDummy) are listed only in Studio.

	The client cannot see which ModeDefinitions the server registered, so availability is learnt:
	a playlist is "Unknown" until a search starts ("Available") or a join is refused with a reason
	that says the mode / playlist cannot run ("Unavailable"). QueueService fills QueueStatus.Reason
	for every refusal and ended search (Chat 27B); a refusal without one (an older server) still marks
	the playlist unavailable while nothing else explains it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ModeCatalog = require(ReplicatedStorage.Shared.Modes.ModeCatalog)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig) -- (2026-11-13) Enabled: the user's "Remove Ranked"

export type Availability = "Unknown" | "Available" | "Unavailable"

export type PlaylistView = {
	Id: string,
	Name: string,
	ModeId: string,
	ModeName: string,
	Description: string,
	PlayersLabel: string,
	Accent: Color3,
	Kind: string,
	Order: number,
	Dev: boolean,
	Featured: boolean, -- the big card (Turf War)
	BotFill: boolean,
	Availability: Availability,
}

local PlaylistModel = {}

PlaylistModel.FeaturedId = "QuickTurfWar"

-- Reasons that mean "this playlist cannot run right now" (QueueService / MatchmakingService).
local UNAVAILABLE: { [string]: boolean } = {
	ModeUnavailable = true,
	NoMapForMode = true,
	PlaylistUnavailable = true,
	NotQueueable = true,
	UnknownQueue = true,
	InvalidQueue = true,
	MatchmakingUnavailable = true,
}

-- Friendly text for every QueueStatus.Reason QueueService sends (Chat 21 reason strings, filled by
-- Chat 27B): refused requests and ended searches.
local REASON_TEXT: { [string]: string } = {
	-- the playlist cannot run
	ModeUnavailable = "This mode isn't available yet",
	NoMapForMode = "No stage can host this mode yet",
	PlaylistUnavailable = "This playlist isn't available",
	NotQueueable = "This playlist can't be queued",
	UnknownQueue = "Unknown playlist",
	InvalidQueue = "Unknown playlist",
	MatchmakingUnavailable = "Matchmaking is offline right now",
	-- parties
	NotLeader = "Only your party leader can start a search",
	NotInParty = "You're not in that party",
	PartyTooLarge = "Your party is too big for this playlist",
	PartyNotReady = "Everyone in your party has to be ready",
	MemberUnavailable = "A party member can't queue right now",
	-- where the player is
	InCustomLobby = "Leave your private room first",
	InMatch = "Finish your match first",
	NotEligible = "You can't search for a match right now",
	AlreadyQueued = "You're already searching",
	NotQueued = "You're not searching",
	-- a search that ended by itself
	SearchTimeout = "No match found in time — try again",
	Left = "The search was cancelled",
	MemberLeft = "A party member left — search cancelled",
	PartyChanged = "Your party changed — search cancelled",
	JoinedParty = "You joined a party — search cancelled",
	QueueUnavailable = "Matchmaking is busy — try again",
	JoinCheckFailed = "Couldn't start the search — try again", -- (Chat 28) a join filter failed
	-- (Chat 28) ranked searches refused before they start (RankedConfig.Reasons values, RankedService's
	-- QueueService join filter); InMatch / PartyTooLarge reuse the texts above
	RankedNotLoaded = "Ranked data is still loading",
	RankedPenalty = "Ranked is locked after leaving a ranked match",
	RankedLevel = "Your level is too low for ranked yet",
	RankedRestricted = "Ranked is unavailable for this account right now",
	RankSpread = "Party ranks are too far apart for ranked",
	RankedUnavailable = "Ranked is unavailable",
	-- client-side / catch-all
	InvalidPayload = "Couldn't start the search",
	NoResponse = "The server didn't answer — try again",
	Refused = "Couldn't start the search",
}

-- Reasons that are not news to the player: no toast (a search replaced by another one).
local SILENT: { [string]: boolean } = {
	Requeued = true,
}

function PlaylistModel.isUnavailableReason(reason: string?): boolean
	return reason ~= nil and UNAVAILABLE[reason] == true
end

-- (Chat 27B) True for reasons the menu handles without telling the player (Requeued).
function PlaylistModel.isSilentReason(reason: string?): boolean
	return reason ~= nil and SILENT[reason] == true
end

-- (Chat 27B) Every reason with its own text (specs check QueueService's reasons against it).
function PlaylistModel.knownReasons(): { [string]: string }
	return table.clone(REASON_TEXT)
end

function PlaylistModel.reasonText(reason: string?): string
	if reason == nil then
		return REASON_TEXT.Refused
	end
	return REASON_TEXT[reason] or REASON_TEXT.Refused
end

local function view(playlist: QueueConfig.Playlist, availability: Availability): PlaylistView
	local modeId = playlist.ModeId or ""
	local entry = ModeCatalog.Get(modeId)
	local players = if playlist.TeamCount > 0
		then string.format("%dv%d", playlist.TeamSize, playlist.TeamSize)
		else string.format("%d PLAYERS", playlist.MaxPlayers)
	return {
		Id = playlist.Id,
		Name = playlist.DisplayName,
		ModeId = modeId,
		ModeName = if entry ~= nil then entry.DisplayName else playlist.DisplayName,
		Description = if entry ~= nil then entry.Description else "",
		PlayersLabel = players,
		Accent = if entry ~= nil then entry.AccentColor else Color3.fromRGB(178, 240, 44),
		Kind = playlist.Kind,
		Order = playlist.Order,
		Dev = playlist.StudioOnly == true,
		Featured = playlist.Id == PlaylistModel.FeaturedId,
		BotFill = playlist.BotFill,
		Availability = availability,
	}
end

--[[
	Queueable playlists by menu order. `known` maps playlist id -> learnt availability. Studio-only
	playlists appear only when `studio` is true (and after the public ones).
]]
function PlaylistModel.list(studio: boolean, known: { [string]: Availability }?): { PlaylistView }
	local list: { PlaylistView } = {}
	for id, playlist in QueueConfig.Playlists do
		if not playlist.Queueable then
			continue
		end
		if playlist.StudioOnly and not studio then
			continue
		end
		if (playlist :: any).Ranked == true and (RankedConfig :: any).Enabled == false then
			continue -- (2026-11-13, the user: "Remove Ranked") no ranked PLAY card
		end
		local availability: Availability = if known ~= nil and known[id] ~= nil then known[id] else "Unknown"
		table.insert(list, view(playlist, availability))
	end
	table.sort(list, function(a: PlaylistView, b: PlaylistView): boolean
		if a.Dev ~= b.Dev then
			return not a.Dev
		end
		if a.Order ~= b.Order then
			return a.Order < b.Order
		end
		return a.Id < b.Id
	end)
	return list
end

function PlaylistModel.get(id: string, studio: boolean): PlaylistView?
	local playlist = QueueConfig.Playlists[id]
	if playlist == nil or not playlist.Queueable or (playlist.StudioOnly and not studio) then
		return nil
	end
	if (playlist :: any).Ranked == true and (RankedConfig :: any).Enabled == false then
		return nil -- (2026-11-13, the user: "Remove Ranked")
	end
	return view(playlist, "Unknown")
end

return table.freeze(PlaylistModel)
