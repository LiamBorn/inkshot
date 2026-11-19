--!strict
--[[
	MatchTracker — the running ranked match: its rated roster (with the ratings snapshot taken at
	launch), presence, disconnect grace, abandons, remakes and security flags.

	Presence per rated user: Present -> Disconnected (on leave) -> Present again when they rejoin
	within Abandon.ReconnectGrace, or Abandoned when the grace runs out while the match is still
	running. QUIT MATCH (Quit) is Abandoned at once, without a grace (Chat 28).
	An abandon before Playing or within Abandon.RemakeWindow of it makes the match a
	remake (unrated for everyone else); a later abandon only marks the abandoner's team (its
	losses are forgiven by TeammateLossForgiveness). Results arriving while a player is still
	inside the grace give them the team result (no penalty).
	No Roblox services: time is passed in. Owner: Chat 22.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)

type Config = typeof(RankedConfig)

export type Presence = "Present" | "Disconnected" | "Abandoned"

export type RosterMember = {
	UserId: number,
	TeamId: number,
	Rating: number, -- snapshot at launch (hidden rating)
	Rd: number,
	PartyId: string?,
}

export type Info = {
	MatchId: string,
	QueueId: string,
	ModeId: string,
	SeasonId: number,
	Dev: boolean, -- Studio DevRanked (bots may fill and count as opponents; sandbox store)
	Roster: { RosterMember },
	LaunchedAt: number,
	ReconnectGrace: number?, -- default Abandon.ReconnectGrace
	RemakeWindow: number?, -- default Abandon.RemakeWindow
}

local MatchTracker = {}
MatchTracker.__index = MatchTracker

type TrackerData = {
	MatchId: string,
	QueueId: string,
	ModeId: string,
	SeasonId: number,
	Dev: boolean,
	LaunchedAt: number,
	PlayingAt: number?,
	Roster: { [number]: RosterMember },
	Order: { number },
	Presence: { [number]: Presence },
	DisconnectedAt: { [number]: number },
	Flagged: { [number]: string },
	CombatantOf: { [number]: number }, -- UserId -> latest CombatantId seen
	AbandonTeams: { [number]: number },
	Remade: boolean,
	Ended: boolean,
	_grace: number,
	_remakeWindow: number,
}

export type MatchTracker = typeof(setmetatable({} :: TrackerData, MatchTracker))

function MatchTracker.new(info: Info, config: Config?): MatchTracker
	local cfg = config or RankedConfig
	assert(type(info.MatchId) == "string", "MatchTracker.new: MatchId required")
	local roster: { [number]: RosterMember } = {}
	local order: { number } = {}
	local presence: { [number]: Presence } = {}
	for _, member in info.Roster do
		roster[member.UserId] = table.clone(member)
		table.insert(order, member.UserId)
		presence[member.UserId] = "Present"
	end
	table.sort(order)
	local self: TrackerData = {
		MatchId = info.MatchId,
		QueueId = info.QueueId,
		ModeId = info.ModeId,
		SeasonId = info.SeasonId,
		Dev = info.Dev,
		LaunchedAt = info.LaunchedAt,
		PlayingAt = nil,
		Roster = roster,
		Order = order,
		Presence = presence,
		DisconnectedAt = {},
		Flagged = {},
		CombatantOf = {},
		AbandonTeams = {},
		Remade = false,
		Ended = false,
		_grace = info.ReconnectGrace or cfg.Abandon.ReconnectGrace,
		_remakeWindow = info.RemakeWindow or cfg.Abandon.RemakeWindow,
	}
	return setmetatable(self, MatchTracker)
end

function MatchTracker.IsRated(self: MatchTracker, userId: number): boolean
	return self.Roster[userId] ~= nil
end

function MatchTracker.GetPresence(self: MatchTracker, userId: number): Presence?
	return self.Presence[userId]
end

-- Rated user ids in a stable order.
function MatchTracker.GetUserIds(self: MatchTracker): { number }
	return table.clone(self.Order)
end

function MatchTracker.MarkPlaying(self: MatchTracker, now: number)
	if self.PlayingAt == nil then
		self.PlayingAt = now
	end
end

function MatchTracker.NoteCombatant(self: MatchTracker, userId: number, combatantId: number)
	if self.Roster[userId] ~= nil then
		self.CombatantOf[userId] = combatantId
	end
end

-- A rated player left the server. Returns true when this starts their grace window.
function MatchTracker.Disconnected(self: MatchTracker, userId: number, now: number): boolean
	if self.Ended or self.Presence[userId] ~= "Present" then
		return false
	end
	self.Presence[userId] = "Disconnected"
	self.DisconnectedAt[userId] = now
	return true
end

-- A disconnected rated player is back. Returns true when they rejoined inside the grace window.
function MatchTracker.Reconnected(self: MatchTracker, userId: number, now: number): boolean
	if self.Ended or self.Presence[userId] ~= "Disconnected" then
		return false
	end
	local left = self.DisconnectedAt[userId] or now
	if now - left > self._grace then
		return false
	end
	self.Presence[userId] = "Present"
	self.DisconnectedAt[userId] = nil
	return true
end

-- True when an abandon at `now` makes the match a remake.
function MatchTracker.InRemakeWindow(self: MatchTracker, now: number): boolean
	local playingAt = self.PlayingAt
	return playingAt == nil or now - playingAt <= self._remakeWindow
end

-- Marks `userId` Abandoned; `leftAt` (when they left) decides remake vs. a forgiven team loss.
local function markAbandon(self: MatchTracker, userId: number, leftAt: number)
	self.Presence[userId] = "Abandoned"
	self.DisconnectedAt[userId] = nil
	if self:InRemakeWindow(leftAt) then
		self.Remade = true
	else
		local teamId = self.Roster[userId].TeamId
		self.AbandonTeams[teamId] = (self.AbandonTeams[teamId] or 0) + 1
	end
end

--[[
	Grace windows that ran out by `now` become abandons (only while the match runs). Returns the
	user ids abandoned by this call, in a stable order.
]]
function MatchTracker.Expire(self: MatchTracker, now: number): { number }
	local abandoned: { number } = {}
	if self.Ended then
		return abandoned
	end
	for _, userId in self.Order do
		local left = self.DisconnectedAt[userId]
		if self.Presence[userId] == "Disconnected" and left ~= nil and now - left > self._grace then
			-- the remake decision uses the moment they left, not the moment the grace ran out
			markAbandon(self, userId, left)
			table.insert(abandoned, userId)
		end
	end
	return abandoned
end

--[[
	(Chat 28) A rated player used QUIT MATCH (MatchService.ParticipantLeft, Reason "Quit"): the
	player chose to leave, so it is an abandon at once (no reconnect grace), with the same remake /
	teammate-forgiveness rules as an expired grace. A player whose grace is running (left the server)
	quits at the moment they left. Returns true when this call made the abandon.
]]
function MatchTracker.Quit(self: MatchTracker, userId: number, now: number): boolean
	local presence = self.Presence[userId]
	if self.Ended or (presence ~= "Present" and presence ~= "Disconnected") then
		return false
	end
	markAbandon(self, userId, if presence == "Disconnected" then self.DisconnectedAt[userId] or now else now)
	return true
end

-- SecurityService put this player at an excluded level during the match.
function MatchTracker.Flag(self: MatchTracker, userId: number, level: string)
	if self.Roster[userId] ~= nil and self.Flagged[userId] == nil then
		self.Flagged[userId] = level
	end
end

function MatchTracker.End(self: MatchTracker)
	self.Ended = true
end

-- The roster members on `teamId` (snapshot ratings).
function MatchTracker.GetTeam(self: MatchTracker, teamId: number): { RosterMember }
	local members: { RosterMember } = {}
	for _, userId in self.Order do
		local member = self.Roster[userId]
		if member.TeamId == teamId then
			table.insert(members, member)
		end
	end
	return members
end

-- Moves a rated player to the team the match actually put them on.
function MatchTracker.SetTeam(self: MatchTracker, userId: number, teamId: number)
	local member = self.Roster[userId]
	if member ~= nil and teamId > 0 then
		member.TeamId = teamId
	end
end

return MatchTracker
