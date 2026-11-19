--!strict
--[[
	PartyCore — the party rules, with no Roblox services: create, invite, accept, decline, leave,
	kick, promote, leadership, ready state, invite expiry, disconnect cleanup and reconnect grace.

	PartyService wires one PartyCore to remotes and Players; specs drive it directly with fake
	players and a fake clock. Leadership is always re-derived from server state, never from a
	payload. Every raw client payload enters through HandleAction / HandleReady, which validate
	each field, report rejections and resync the requester.
	Chat 24B (security P1): a target holds at most SecurityConfig.Validation.Social.MaxInvitesPerTarget
	live invites from other parties ("TargetBusy", Info).
	(2026-11-08, PartyUI round 2; reference/party_ui/build/r2/CONTRACT.md) D18 invite privacy (Invite refuses TargetPrivate /
	TargetFriendsOnly), D19 Roblox invites (GameInvite + JoinFromGameInvite), D9 parties back from a match (Rejoin), and Arrive:
	what a joining player came with.
	Owner: Chat 21.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local RateLimiter = require(ReplicatedStorage.Shared.Utilities.RateLimiter)
local PartyTrips = require(script.Parent.SocialKit.PartyTrips)
local Validate = require(script.Parent.SocialKit.Validate)

type PartyUpdated = NetTypes.PartyUpdated
type PartyMemberPayload = NetTypes.PartyMember
type PartyInviteInfo = NetTypes.PartyInviteInfo -- (2026-11-08, party UI)

export type Severity = "Info" | "Low" | "Medium" | "High"
export type Reporter = (player: Player?, category: string, severity: Severity, detail: string?) -> ()
export type PartyConfig = typeof(QueueConfig.Party)

export type Member = {
	UserId: number,
	Player: Player,
	DisplayName: string,
	Ready: boolean,
	JoinOrder: number,
}

export type Invite = {
	PartyId: string,
	FromUserId: number,
	ToUserId: number,
	SentAt: number,
	ExpiresAt: number,
}

export type Party = {
	Id: string,
	LeaderUserId: number,
	Members: { Member }, -- join order: index 1 is the oldest member (next leader)
	Invites: { [number]: Invite }, -- pending invites by invitee UserId
	CreatedAt: number,
	TripId: string?, -- (D9) the trip back from a match this party re-formed for
	Seated: { [number]: boolean }?, -- (D9) who that trip has seated here, once each; dies with the party
}

-- CONTRACTS.md §PartyService GetParty shape.
export type PartyView = { Id: string, Leader: Player, Members: { Player } }

export type Deps = {
	Config: PartyConfig?,
	Now: () -> number,
	FindPlayer: (userId: number) -> Player?,
	Publish: (player: Player, payload: PartyUpdated) -> (),
	Report: Reporter?,
	Changed: ((partyId: string) -> ())?,
	NewId: (() -> string)?,
	Log: Log.Logger?,
	-- (2026-11-08, PartyUI D18) both optional. InvitePrivacy: a player's Settings.PartyInvites (nil = "Everyone"; (audit
	-- 2026-11-13, Lows: server_match#52) PartyCore.PrivacyNotLoaded = their profile is not loaded yet: refused).
	-- AreFriends may yield.
	InvitePrivacy: ((userId: number) -> string?)?,
	AreFriends: ((a: number, b: number) -> boolean)?,
}

type ReconnectRecord = { PartyId: string, ExpiresAt: number }
type GameInviteRecord = { ToUserId: number, SentAt: number, ExpiresAt: number } -- (D19) per inviter, oldest first
type FriendsAnswer = { A: number, B: number, Friends: boolean, At: number } -- (D18)

-- (2026-11-08, D18) see PartyCore.friendsCache
export type FriendsCache = { Ask: (a: number, b: number) -> boolean, Forget: (userId: number) -> () }

-- (2026-11-08, D9 + D19) what PartyCore:Arrive needs from the outside
export type ArriveOptions = {
	DecodeJson: (text: string) -> any, -- may throw
	ReadTrip: ((id: string) -> PartyTrips.Trip?)?, -- YIELDS; nil = no trips here (Studio)
	Wait: (seconds: number) -> (), -- YIELDS
	WaitForProfile: ((player: Player) -> ())?, -- YIELDS, bounded; a friend's arrival waits for their PartyInvites setting
}

type Rejection = { Category: string, Severity: Severity }

local ACTIONS = { "Create", "Invite", "Accept", "Decline", "Leave", "Kick", "Promote", "GameInvite" }
local MAX_PAYLOAD_KEYS = 8
local MAX_PARTY_ID_LENGTH = 64
local MAX_LAUNCH_DATA_LENGTH = 256 -- (D19) far above what our own { PartyFrom } JSON needs
local REJOIN_POLL = 0.1 -- (D9) s between looks for the leader's re-formed party

-- How a rejected client request is reported (anything unlisted: Party.Rejected / Info).
local REJECTIONS: { [string]: Rejection } = {
	InvalidPayload = { Category = "Party.Payload", Severity = "Medium" },
	UnknownAction = { Category = "Party.Payload", Severity = "Medium" },
	InvalidTarget = { Category = "Party.Payload", Severity = "Medium" },
	NotLeader = { Category = "Party.NotLeader", Severity = "Low" },
	TargetIsSelf = { Category = "Party.SelfTarget", Severity = "Low" },
	InviteRateLimited = { Category = "Party.InviteSpam", Severity = "Low" },
	TooManyInvites = { Category = "Party.InviteSpam", Severity = "Low" },
	InviteCooldown = { Category = "Party.InviteSpam", Severity = "Info" },
}
local DEFAULT_REJECTION: Rejection = { Category = "Party.Rejected", Severity = "Info" }

local PartyCore = {}
PartyCore.__index = PartyCore
-- (audit 2026-11-13, Lows: server_match#52) what Deps.InvitePrivacy answers for a player whose profile (so their
-- Settings.PartyInvites) is not loaded yet: fail closed, an invite to them is refused (TargetLoading) until it is in
PartyCore.PrivacyNotLoaded = "NotLoaded"

type PartyCoreData = {
	_config: PartyConfig,
	_now: () -> number,
	_findPlayer: (userId: number) -> Player?,
	_publish: (player: Player, payload: PartyUpdated) -> (),
	_report: Reporter?,
	_changed: ((partyId: string) -> ())?,
	_newId: () -> string,
	_log: Log.Logger,
	_parties: { [string]: Party },
	_partyOf: { [number]: string },
	_invitesTo: { [number]: { [string]: Invite } },
	_lastInviteAt: { [string]: number },
	_reconnect: { [number]: ReconnectRecord },
	_invitePrivacy: ((userId: number) -> string?)?, -- (D18)
	_areFriends: ((a: number, b: number) -> boolean)?, -- (D18) may yield
	_gameInvites: { [number]: { GameInviteRecord } }, -- (D19) by inviter UserId
	_tripParties: { [string]: string }, -- (D9) trip id -> the party re-formed here for it
	_inviteBudget: RateLimiter.RateLimiter,
	_inviteLeft: { [number]: boolean }, -- (audit 2026-11-13, round 4: shared#33) inviters who left with a bucket not yet full
	_joinCounter: number,
}

export type PartyCore = typeof(setmetatable({} :: PartyCoreData, PartyCore))

function PartyCore.new(deps: Deps): PartyCore
	assert(type(deps) == "table", "PartyCore.new: deps table required")
	assert(type(deps.Now) == "function", "PartyCore.new: deps.Now required")
	assert(type(deps.FindPlayer) == "function", "PartyCore.new: deps.FindPlayer required")
	assert(type(deps.Publish) == "function", "PartyCore.new: deps.Publish required")
	local config: PartyConfig = deps.Config or QueueConfig.Party
	local counter = 0
	local newId = deps.NewId
		or function(): string
			counter += 1
			return config.IdPrefix .. tostring(counter)
		end
	local self: PartyCoreData = {
		_config = config,
		_now = deps.Now,
		_findPlayer = deps.FindPlayer,
		_publish = deps.Publish,
		_report = deps.Report,
		_changed = deps.Changed,
		_newId = newId,
		_log = deps.Log or Log.new("PartyCore"),
		_parties = {},
		_partyOf = {},
		_invitesTo = {},
		_lastInviteAt = {},
		_reconnect = {},
		_invitePrivacy = deps.InvitePrivacy,
		_areFriends = deps.AreFriends,
		_gameInvites = {},
		_tripParties = {},
		_inviteBudget = RateLimiter.new(config.InviteBurst, config.InviteRefillPerSecond, deps.Now),
		_inviteLeft = {}, -- (audit 2026-11-13, round 4: shared#33)
		_joinCounter = 0,
	}
	return setmetatable(self, PartyCore)
end

------------------------------------------------------------------------------------------------
-- Internal helpers
------------------------------------------------------------------------------------------------

local function findMember(party: Party, userId: number): (Member?, number?)
	for index, member in party.Members do
		if member.UserId == userId then
			return member, index
		end
	end
	return nil, nil
end

-- (audit 2026-11-13, Lows: server_match#52) the _lastInviteAt key of a party's cooldown on a target (never "<userId>:")
local function partyCooldownKey(partyId: string, targetUserId: number): string
	return "party:" .. partyId .. ":" .. tostring(targetUserId)
end

function PartyCore._notifyChanged(self: PartyCore, partyId: string)
	local changed = self._changed
	if changed then
		changed(partyId)
	end
end

function PartyCore._nextJoinOrder(self: PartyCore): number
	self._joinCounter += 1
	return self._joinCounter
end

function PartyCore._liveInvitesFor(self: PartyCore, userId: number): { Invite }
	local list: { Invite } = {}
	local byParty = self._invitesTo[userId]
	if byParty then
		local now = self._now()
		for _, invite in byParty do
			if invite.ExpiresAt > now then
				table.insert(list, invite)
			end
		end
	end
	table.sort(list, function(a: Invite, b: Invite)
		if a.SentAt ~= b.SentAt then
			return a.SentAt > b.SentAt
		end
		return a.PartyId < b.PartyId
	end)
	return list
end

function PartyCore._addInvite(self: PartyCore, party: Party, invite: Invite)
	party.Invites[invite.ToUserId] = invite
	local byParty = self._invitesTo[invite.ToUserId]
	if byParty == nil then
		byParty = {}
		self._invitesTo[invite.ToUserId] = byParty
	end
	byParty[invite.PartyId] = invite
end

function PartyCore._removeInvite(self: PartyCore, invite: Invite)
	local party = self._parties[invite.PartyId]
	if party and party.Invites[invite.ToUserId] == invite then
		party.Invites[invite.ToUserId] = nil
	end
	local byParty = self._invitesTo[invite.ToUserId]
	if byParty then
		if byParty[invite.PartyId] == invite then
			byParty[invite.PartyId] = nil
		end
		if next(byParty) == nil then
			self._invitesTo[invite.ToUserId] = nil
		end
	end
end

function PartyCore._countLiveInvites(self: PartyCore, party: Party): number
	local now = self._now()
	local count = 0
	for _, invite in party.Invites do
		if invite.ExpiresAt > now then
			count += 1
		end
	end
	return count
end

function PartyCore._publishTo(self: PartyCore, userId: number, player: Player?)
	local target = player or self._findPlayer(userId)
	if target then
		self._publish(target, self:BuildUpdate(userId))
	end
end

function PartyCore._publishParty(self: PartyCore, party: Party)
	for _, member in party.Members do
		self._publish(member.Player, self:BuildUpdate(member.UserId))
	end
end

function PartyCore._newParty(self: PartyCore, leader: Player): Party
	local id = self._newId()
	assert(self._parties[id] == nil, "PartyCore: NewId returned a duplicate id")
	local party: Party = {
		Id = id,
		LeaderUserId = leader.UserId,
		Members = {
			{
				UserId = leader.UserId,
				Player = leader,
				DisplayName = leader.DisplayName,
				Ready = false,
				JoinOrder = self:_nextJoinOrder(),
			},
		},
		Invites = {},
		CreatedAt = self._now(),
	}
	self._parties[id] = party
	self._partyOf[leader.UserId] = id
	return party
end

function PartyCore._disband(self: PartyCore, party: Party)
	local invitees: { number } = {}
	for toUserId, invite in party.Invites do
		table.insert(invitees, toUserId)
		self:_removeInvite(invite)
	end
	self._parties[party.Id] = nil
	-- (2026-11-08, PartyUI D9) a trip's party is gone for good: a late arrival starts it over
	local tripId = party.TripId
	if tripId ~= nil and self._tripParties[tripId] == party.Id then
		self._tripParties[tripId] = nil
	end
	for _, userId in invitees do
		self:_publishTo(userId, nil)
	end
end

--[[
	Removes a member; migrates leadership to the oldest remaining member; disbands an empty party.
	Publishes to the remaining members (not to the leaver) and fires Changed.
]]
function PartyCore._removeMember(self: PartyCore, party: Party, userId: number)
	local _, index = findMember(party, userId)
	if index == nil then
		return
	end
	table.remove(party.Members, index)
	if self._partyOf[userId] == party.Id then
		self._partyOf[userId] = nil
	end
	if #party.Members == 0 then
		self:_disband(party)
	else
		if party.LeaderUserId == userId then
			party.LeaderUserId = party.Members[1].UserId
		end
		self:_publishParty(party)
	end
	self:_notifyChanged(party.Id)
end

function PartyCore._addMember(self: PartyCore, party: Party, player: Player)
	table.insert(party.Members, {
		UserId = player.UserId,
		Player = player,
		DisplayName = player.DisplayName,
		Ready = false,
		JoinOrder = self:_nextJoinOrder(),
	})
	self._partyOf[player.UserId] = party.Id
	self:_publishParty(party)
	self:_notifyChanged(party.Id)
end

function PartyCore._findInvite(self: PartyCore, userId: number, partyId: string?, fromUserId: number?): (Invite?, string?)
	local byParty = self._invitesTo[userId]
	if byParty == nil then
		return nil, "NoInvite"
	end
	local found: Invite? = nil
	if partyId ~= nil then
		found = byParty[partyId]
	elseif fromUserId ~= nil then
		for _, invite in byParty do
			if invite.FromUserId == fromUserId and (found == nil or invite.SentAt > (found :: Invite).SentAt) then
				found = invite
			end
		end
	else
		for _, invite in byParty do
			if found == nil or invite.SentAt > (found :: Invite).SentAt then
				found = invite
			end
		end
	end
	if found == nil then
		return nil, "NoInvite"
	end
	if found.ExpiresAt <= self._now() then
		self:_removeInvite(found)
		return nil, "InviteExpired"
	end
	return found, nil
end

--[[
	(2026-11-08, PartyUI D18) Why `target`'s Settings.PartyInvites refuses this invite, or nil when it may go through
	(Config.InvitePrivacy off, no reader, "Everyone"). Asking a friendship MAY YIELD, so Invite calls this before it reads any
	party state, and after a friendship was asked both players must still be here.
]]
function PartyCore._privacyRefusal(self: PartyCore, player: Player, target: Player): string?
	local readPrivacy = self._invitePrivacy
	if not self._config.InvitePrivacy or readPrivacy == nil then
		return nil
	end
	local privacy = readPrivacy(target.UserId)
	if privacy == "Nobody" then
		return "TargetPrivate"
	elseif privacy == PartyCore.PrivacyNotLoaded then
		return "TargetLoading" -- (audit 2026-11-13, Lows: server_match#52) fail closed: it counted as Everyone
	elseif privacy ~= "Friends" then
		return nil
	end
	local areFriends = self._areFriends
	if areFriends == nil or not areFriends(player.UserId, target.UserId) then
		return "TargetFriendsOnly"
	end
	if self._findPlayer(player.UserId) ~= player or self._findPlayer(target.UserId) ~= target then
		return "TargetNotFound"
	end
	return nil
end

-- (D19) The live record of `inviterUserId`'s Roblox invite to `toUserId`, if any.
function PartyCore._liveGameInvite(self: PartyCore, inviterUserId: number, toUserId: number): GameInviteRecord?
	local records = self._gameInvites[inviterUserId]
	if records == nil then
		return nil
	end
	local now = self._now()
	for _, record in records do
		if record.ToUserId == toUserId and record.ExpiresAt > now then
			return record
		end
	end
	return nil
end

-- (D19)
function PartyCore._removeGameInvite(self: PartyCore, inviterUserId: number, record: GameInviteRecord)
	local records = self._gameInvites[inviterUserId]
	if records == nil then
		return
	end
	local index = table.find(records, record)
	if index ~= nil then
		table.remove(records, index)
	end
	if #records == 0 then
		self._gameInvites[inviterUserId] = nil
	end
end

------------------------------------------------------------------------------------------------
-- Actions (server API). Each returns (ok, reason).
------------------------------------------------------------------------------------------------

function PartyCore.Create(self: PartyCore, player: Player): (boolean, string?)
	if self._partyOf[player.UserId] ~= nil then
		return false, "AlreadyInParty"
	end
	local party = self:_newParty(player)
	self:_publishParty(party)
	self:_notifyChanged(party.Id)
	return true, nil
end

function PartyCore.Invite(self: PartyCore, player: Player, targetUserId: number): (boolean, string?)
	if not Validate.isUserId(targetUserId) then
		return false, "InvalidTarget"
	end
	if targetUserId == player.UserId then
		return false, "TargetIsSelf"
	end
	local target = self._findPlayer(targetUserId)
	if target == nil then
		return false, "TargetNotFound"
	end
	-- (2026-11-08, PartyUI D18) the target's own say, before anything else is read: asking a friendship may yield
	local refusal = self:_privacyRefusal(player, target)
	if refusal ~= nil then
		return false, refusal
	end
	local partyId = self._partyOf[player.UserId]
	local party = if partyId then self._parties[partyId] else nil
	if party ~= nil then
		if party.LeaderUserId ~= player.UserId and not self._config.MembersCanInvite then
			return false, "NotLeader"
		end
		if findMember(party, targetUserId) ~= nil then
			return false, "TargetAlreadyMember"
		end
		if #party.Members >= self._config.MaxSize then
			return false, "PartyFull"
		end
	end

	local now = self._now()
	local pairKey = tostring(player.UserId) .. ":" .. tostring(targetUserId)
	local last = self._lastInviteAt[pairKey]
	if last ~= nil and now - last < self._config.InviteCooldown then
		return false, "InviteCooldown"
	end
	-- (audit 2026-11-13, Lows: server_match#52) the cooldown also holds per party and target, whichever member
	-- invites, and a decline starts it (members taking turns sent a new card about every 1.25 s)
	local partyLast = if party ~= nil then self._lastInviteAt[partyCooldownKey(party.Id, targetUserId)] else nil
	if partyLast ~= nil and now - partyLast < self._config.InviteCooldown then
		return false, "InviteCooldown"
	end
	if party ~= nil and party.Invites[targetUserId] == nil then
		if self:_countLiveInvites(party) >= self._config.MaxPendingInvites then
			return false, "TooManyInvites"
		end
	end
	-- Chat 24B (security P1): a player holds at most MaxInvitesPerTarget live invites at once, whoever
	-- sends them (the per-inviter limits did not stop many inviters flooding one target).
	local pending = 0
	for _, invite in self:_liveInvitesFor(targetUserId) do
		if party == nil or invite.PartyId ~= party.Id then
			pending += 1
		end
	end
	if pending >= SecurityConfig.Validation.Social.MaxInvitesPerTarget then
		return false, "TargetBusy"
	end
	if not self._inviteBudget:Consume(player.UserId) then
		return false, "InviteRateLimited"
	end

	local created = false
	if party == nil then
		-- Inviting while solo creates the party (the inviter leads it).
		party = self:_newParty(player)
		created = true
	end
	local current = party :: Party
	local existing = current.Invites[targetUserId]
	if existing then
		self:_removeInvite(existing)
	end
	self._lastInviteAt[pairKey] = now
	self._lastInviteAt[partyCooldownKey(current.Id, targetUserId)] = now -- (audit 2026-11-13, Lows: server_match#52)
	self:_addInvite(current, {
		PartyId = current.Id,
		FromUserId = player.UserId,
		ToUserId = targetUserId,
		SentAt = now,
		ExpiresAt = now + self._config.InviteTtl,
	})
	-- (2026-11-08, party UI) the inviting party hears about it too (SentInvites: INVITE SENT on its invite list). A party
	-- this invite made publishes here, once the invite exists, so its first update already lists it.
	self:_publishParty(current)
	if created then
		self:_notifyChanged(current.Id)
	end
	self:_publishTo(targetUserId, target)
	return true, nil
end

function PartyCore.Accept(self: PartyCore, player: Player, partyId: string?, fromUserId: number?): (boolean, string?)
	local invite, reason = self:_findInvite(player.UserId, partyId, fromUserId)
	if invite == nil then
		self:_publishTo(player.UserId, player)
		return false, reason
	end
	local party = self._parties[invite.PartyId]
	if party == nil then
		self:_removeInvite(invite)
		self:_publishTo(player.UserId, player)
		return false, "PartyGone"
	end
	if findMember(party, player.UserId) ~= nil then
		self:_removeInvite(invite)
		return false, "AlreadyMember"
	end
	if #party.Members >= self._config.MaxSize then
		self:_removeInvite(invite)
		self:_publishTo(player.UserId, player)
		return false, "PartyFull"
	end
	self:_removeInvite(invite)
	local previousId = self._partyOf[player.UserId]
	if previousId ~= nil then
		local previous = self._parties[previousId]
		if previous then
			self:_removeMember(previous, player.UserId)
		end
	end
	self:_addMember(party, player)
	return true, nil
end

function PartyCore.Decline(self: PartyCore, player: Player, partyId: string?, fromUserId: number?): (boolean, string?)
	local invite, reason = self:_findInvite(player.UserId, partyId, fromUserId)
	if invite == nil then
		self:_publishTo(player.UserId, player)
		return false, reason
	end
	self:_removeInvite(invite)
	self:_publishTo(player.UserId, player)
	-- (audit 2026-11-13, Lows: server_match#52) a decline starts that party's cooldown on this player
	-- (InviteCooldown): no new card from any of its members until it ends
	self._lastInviteAt[partyCooldownKey(invite.PartyId, player.UserId)] = self._now()
	-- (2026-11-08, party UI) the inviting party sees the answer: its SentInvites drop the invite (DECLINED on the card)
	local inviting = self._parties[invite.PartyId]
	if inviting then
		self:_publishParty(inviting)
	end
	return true, nil
end

function PartyCore.Leave(self: PartyCore, player: Player): (boolean, string?)
	local partyId = self._partyOf[player.UserId]
	local party = if partyId then self._parties[partyId] else nil
	if party == nil then
		return false, "NotInParty"
	end
	self:_removeMember(party, player.UserId)
	self:_publishTo(player.UserId, player)
	return true, nil
end

function PartyCore.Kick(self: PartyCore, player: Player, targetUserId: number): (boolean, string?)
	if not Validate.isUserId(targetUserId) then
		return false, "InvalidTarget"
	end
	local partyId = self._partyOf[player.UserId]
	local party = if partyId then self._parties[partyId] else nil
	if party == nil then
		return false, "NotInParty"
	end
	if party.LeaderUserId ~= player.UserId then
		return false, "NotLeader"
	end
	if targetUserId == player.UserId then
		return false, "TargetIsSelf"
	end
	local target = findMember(party, targetUserId)
	if target == nil then
		return false, "TargetNotMember"
	end
	local kickedPlayer = target.Player
	self:_removeMember(party, targetUserId)
	self:_publishTo(targetUserId, kickedPlayer)
	return true, nil
end

function PartyCore.Promote(self: PartyCore, player: Player, targetUserId: number): (boolean, string?)
	if not Validate.isUserId(targetUserId) then
		return false, "InvalidTarget"
	end
	local partyId = self._partyOf[player.UserId]
	local party = if partyId then self._parties[partyId] else nil
	if party == nil then
		return false, "NotInParty"
	end
	if party.LeaderUserId ~= player.UserId then
		return false, "NotLeader"
	end
	if targetUserId == player.UserId then
		return false, "TargetIsSelf"
	end
	if findMember(party, targetUserId) == nil then
		return false, "TargetNotMember"
	end
	party.LeaderUserId = targetUserId
	self:_publishParty(party)
	self:_notifyChanged(party.Id)
	return true, nil
end

function PartyCore.SetReady(self: PartyCore, player: Player, ready: boolean): (boolean, string?)
	if type(ready) ~= "boolean" then
		return false, "InvalidPayload"
	end
	local partyId = self._partyOf[player.UserId]
	local party = if partyId then self._parties[partyId] else nil
	if party == nil then
		return false, "NotInParty"
	end
	local member = findMember(party, player.UserId) :: Member
	if member.Ready == ready then
		return true, nil
	end
	member.Ready = ready
	self:_publishParty(party)
	self:_notifyChanged(party.Id)
	return true, nil
end

------------------------------------------------------------------------------------------------
-- Friends from elsewhere and parties back from a match (2026-11-08, PartyUI round 2: D19, D9)
------------------------------------------------------------------------------------------------

--[[
	D19: `player` sent a Roblox invite to `targetUserId`, a friend who is not in this server. Remembers inviter -> friend until
	now + Config.GameInviteTtl (at most Config.MaxGameInvites per inviter, oldest dropped; a repeat replaces the older record),
	so the friend's arrival can seat them in the inviter's party. Never creates a party and nobody's view changes, so a success
	needs no resync. GameInviteTtl 0 = off: nothing is remembered.
]]
function PartyCore.GameInvite(self: PartyCore, player: Player, targetUserId: number): (boolean, string?)
	if not Validate.isUserId(targetUserId) then
		return false, "InvalidTarget"
	end
	if targetUserId == player.UserId then
		return false, "TargetIsSelf"
	end
	local ttl = self._config.GameInviteTtl
	if ttl <= 0 then
		return true, nil
	end
	local records = self._gameInvites[player.UserId]
	if records == nil then
		records = {}
		self._gameInvites[player.UserId] = records
	end
	local list = records :: { GameInviteRecord }
	for index, record in list do
		if record.ToUserId == targetUserId then
			table.remove(list, index)
			break
		end
	end
	local now = self._now()
	table.insert(list, { ToUserId = targetUserId, SentAt = now, ExpiresAt = now + ttl })
	while #list > self._config.MaxGameInvites do
		table.remove(list, 1)
	end
	return true, nil
end

--[[
	D19: `player` arrived from `inviterUserId`'s Roblox invite (LaunchData PartyFrom). Uses up the live record inviter -> player
	and joins the inviter's party; a solo inviter gets one, leading it. Both players must be here. The record stays if the join is
	refused. Anyone can file a record and craft a link, so the arriving player's own Settings.PartyInvites apply, as for an Invite
	(D18). Refuses NoInvite (no live record, a player isn't here, the inviter may not invite), TargetPrivate, TargetFriendsOnly,
	TargetNotFound (someone left during the friendship check), AlreadyInParty, PartyFull.
]]
function PartyCore.JoinFromGameInvite(self: PartyCore, player: Player, inviterUserId: number): (boolean, string?)
	local userId = player.UserId
	if not Validate.isUserId(inviterUserId) or inviterUserId == userId then
		return false, "NoInvite"
	end
	local inviter = self._findPlayer(inviterUserId)
	if inviter == nil or self:_liveGameInvite(inviterUserId, userId) == nil then
		return false, "NoInvite"
	end
	-- asking a friendship may yield: the record and the party state are read after it
	local refusal = self:_privacyRefusal(inviter, player)
	if refusal ~= nil then
		return false, refusal
	end
	local record = self:_liveGameInvite(inviterUserId, userId)
	if record == nil or self._findPlayer(inviterUserId) ~= inviter or self._findPlayer(userId) ~= player then
		return false, "NoInvite"
	end
	if self._partyOf[userId] ~= nil then
		return false, "AlreadyInParty"
	end
	local partyId = self._partyOf[inviterUserId]
	local party = if partyId then self._parties[partyId] else nil
	if party ~= nil then
		if party.LeaderUserId ~= inviterUserId and not self._config.MembersCanInvite then
			return false, "NoInvite"
		end
		if #party.Members >= self._config.MaxSize then
			return false, "PartyFull"
		end
	end
	self:_removeGameInvite(inviterUserId, record)
	local joining = party or self:_newParty(inviter)
	self:_addMember(joining, player)
	return true, nil
end

--[[
	D9: `player` is back from a match with the party of trip `tripId` (SocialKit.PartyTrips: the caller has checked they are in the
	trip's Members). Joins the party re-formed here for that trip; the first one back starts it. The trip's leader leads once they
	are back. The trip -> party mapping goes when that party disbands. A trip record outlives the seats it gives, so each UserId is
	seated once per re-formed party: a kicked member replaying the trip neither gets back in nor retakes the lead (the set dies with
	the party). Refuses AlreadyInParty, AlreadySeated, PartyFull, InvalidPayload.
]]
function PartyCore.Rejoin(self: PartyCore, player: Player, tripId: string, leaderUserId: number): (boolean, string?)
	if not Validate.isId(tripId, MAX_PARTY_ID_LENGTH) or not Validate.isUserId(leaderUserId) then
		return false, "InvalidPayload"
	end
	local userId = player.UserId
	if self._partyOf[userId] ~= nil then
		return false, "AlreadyInParty"
	end
	local partyId = self._tripParties[tripId]
	local party = if partyId then self._parties[partyId] else nil
	if party == nil then
		local started = self:_newParty(player)
		started.TripId = tripId
		started.Seated = { [userId] = true }
		self._tripParties[tripId] = started.Id
		self:_publishParty(started)
		self:_notifyChanged(started.Id)
		return true, nil
	end
	local seated = party.Seated :: { [number]: boolean }
	if seated[userId] then
		return false, "AlreadySeated"
	end
	if #party.Members >= self._config.MaxSize then
		return false, "PartyFull"
	end
	seated[userId] = true
	if userId == leaderUserId then
		party.LeaderUserId = userId
	end
	self:_addMember(party, player)
	return true, nil
end

-- D19: the inviter's UserId in a join's LaunchData (our Roblox invites carry the JSON text { "PartyFrom": userId }), or nil.
function PartyCore.InviterFromLaunchData(launchData: any, decodeJson: (text: string) -> any): number?
	if type(launchData) ~= "string" or #launchData == 0 or #launchData > MAX_LAUNCH_DATA_LENGTH then
		return nil
	end
	local ok, decoded = pcall(decodeJson, launchData)
	if not ok or type(decoded) ~= "table" then
		return nil
	end
	local inviterUserId = decoded.PartyFrom
	return if Validate.isUserId(inviterUserId) then inviterUserId else nil
end

--[[
	D19 + D9: what a joining player came with (Player:GetJoinData(), untrusted), once per join after RestorePlayer. YIELDS.
	  LaunchData { PartyFrom } -> JoinFromGameInvite, once their profile is in (one still not loaded is refused,
	  TargetLoading: audit 2026-11-13, Lows: server_match#52; it counted as Everyone). A refusal
	  falls through to the trip path.
	  TeleportData { Kind = "Return", Party = { Id } } -> reads the trip record; the player must be in its Members; a member other
	  than the leader waits up to Config.RejoinWait for the party to re-form here; then Rejoin.
	Returns "GameInvite" or "Rejoin" when it seated the player, and why not otherwise (for the log).
]]
function PartyCore.Arrive(self: PartyCore, player: Player, joinData: any, options: ArriveOptions): (string?, string?)
	if type(joinData) ~= "table" then
		return nil, nil
	end
	local userId = player.UserId
	local inviteRefusal: string? = nil
	if self._config.GameInviteTtl > 0 then
		local inviterUserId = PartyCore.InviterFromLaunchData(joinData.LaunchData, options.DecodeJson)
		if inviterUserId ~= nil then
			local waitForProfile = options.WaitForProfile
			if self._config.InvitePrivacy and waitForProfile ~= nil then
				waitForProfile(player)
			end
			local joined, why = self:JoinFromGameInvite(player, inviterUserId)
			if joined then
				return "GameInvite", nil
			end
			inviteRefusal = why
		end
	end
	local tripId = PartyTrips.partyIdOf(joinData.TeleportData)
	local readTrip = options.ReadTrip
	if tripId == nil or readTrip == nil or not self._config.KeepAfterMatch then
		return nil, inviteRefusal
	end
	local trip = readTrip(tripId)
	if trip == nil or table.find(trip.Members, userId) == nil then
		return nil, "NoTrip"
	end
	if userId ~= trip.Leader then
		local deadline = self._now() + self._config.RejoinWait
		while self._tripParties[trip.Id] == nil and self._now() < deadline do
			options.Wait(REJOIN_POLL)
		end
	end
	if self._findPlayer(userId) ~= player then
		return nil, "Left"
	end
	local ok, reason = self:Rejoin(player, trip.Id, trip.Leader)
	return if ok then "Rejoin" else nil, reason
end

--[[
	D18: an AreFriends with memory, for PartyService. `check(a, b)` (may yield, may throw) is asked once per pair per `ttl`
	seconds, whichever of the two asks. A failed check counts as not friends and is not remembered. Forget drops a leaver's answers.
]]
function PartyCore.friendsCache(check: (a: number, b: number) -> boolean, now: () -> number, ttl: number): FriendsCache
	local answers: { [string]: FriendsAnswer } = {}

	local function ask(a: number, b: number): boolean
		local key = if a < b then tostring(a) .. ":" .. tostring(b) else tostring(b) .. ":" .. tostring(a)
		local known = answers[key]
		if known ~= nil and now() - known.At < ttl then
			return known.Friends
		end
		local ok, friends = pcall(check, a, b)
		if not ok or type(friends) ~= "boolean" then
			return false
		end
		answers[key] = { A = a, B = b, Friends = friends, At = now() }
		return friends
	end

	local function forget(userId: number)
		for key, answer in answers do
			if answer.A == userId or answer.B == userId then
				answers[key] = nil
			end
		end
	end

	return { Ask = ask, Forget = forget }
end

------------------------------------------------------------------------------------------------
-- Client entry points: validate raw payloads, dispatch, report + resync on rejection.
------------------------------------------------------------------------------------------------

function PartyCore._reject(self: PartyCore, player: Player, action: string, reason: string?, targetUserId: number?)
	local why = reason or "Rejected"
	local rejection = REJECTIONS[why] or DEFAULT_REJECTION
	local report = self._report
	if report then
		report(player, rejection.Category, rejection.Severity, action .. ": " .. why)
	end
	-- Resync the requester so a stale UI converges on the server's view. (2026-11-08, party UI) The resync says what was
	-- refused (Rejected = { Action, Reason, TargetUserId }): the invite list puts a refused invite's card back to idle.
	local update = self:BuildUpdate(player.UserId)
	update.Rejected = { Action = action, Reason = why, TargetUserId = targetUserId }
	self._publish(player, update)
end

--[[
	RequestPartyAction handler body. `payload` is untrusted (Types/Net.PartyActionRequest shape).
]]
function PartyCore.HandleAction(self: PartyCore, player: Player, payload: any): (boolean, string?)
	if type(payload) ~= "table" or Validate.countKeys(payload, MAX_PAYLOAD_KEYS) == nil then
		self:_reject(player, "?", "InvalidPayload")
		return false, "InvalidPayload"
	end
	local action = payload.Action
	if not Validate.isOneOf(action, ACTIONS) then
		self:_reject(player, "?", "UnknownAction")
		return false, "UnknownAction"
	end
	local targetUserId = payload.TargetUserId
	local partyId = payload.PartyId
	if targetUserId ~= nil and not Validate.isUserId(targetUserId) then
		self:_reject(player, action, "InvalidTarget")
		return false, "InvalidTarget"
	end
	if partyId ~= nil and not Validate.isId(partyId, MAX_PARTY_ID_LENGTH) then
		self:_reject(player, action, "InvalidPayload")
		return false, "InvalidPayload"
	end

	local ok: boolean, reason: string?
	if action == "Create" then
		ok, reason = self:Create(player)
	elseif action == "Invite" or action == "Kick" or action == "Promote" or action == "GameInvite" then
		if targetUserId == nil then
			ok, reason = false, "InvalidTarget"
		elseif action == "Invite" then
			ok, reason = self:Invite(player, targetUserId)
		elseif action == "Kick" then
			ok, reason = self:Kick(player, targetUserId)
		elseif action == "Promote" then
			ok, reason = self:Promote(player, targetUserId)
		else
			ok, reason = self:GameInvite(player, targetUserId)
		end
	elseif action == "Accept" then
		ok, reason = self:Accept(player, partyId, targetUserId)
	elseif action == "Decline" then
		ok, reason = self:Decline(player, partyId, targetUserId)
	else
		ok, reason = self:Leave(player)
	end
	if not ok then
		self:_reject(player, action, reason, targetUserId)
	end
	return ok, reason
end

--[[
	Validates a RequestSetReady payload (Types/Net.SetReadyRequest) and returns the flag.
]]
function PartyCore.ParseReady(payload: any): boolean?
	if type(payload) ~= "table" or Validate.countKeys(payload, MAX_PAYLOAD_KEYS) == nil then
		return nil
	end
	local ready = payload.Ready
	if type(ready) ~= "boolean" then
		return nil
	end
	return ready
end

function PartyCore.HandleReady(self: PartyCore, player: Player, payload: any): (boolean, string?)
	local ready = PartyCore.ParseReady(payload)
	if ready == nil then
		self:_reject(player, "SetReady", "InvalidPayload")
		return false, "InvalidPayload"
	end
	local ok, reason = self:SetReady(player, ready)
	if not ok then
		self:_reject(player, "SetReady", reason)
	end
	return ok, reason
end

------------------------------------------------------------------------------------------------
-- Disconnect / reconnect / expiry
------------------------------------------------------------------------------------------------

--[[
	Player left the server: leaves their party (leadership migrates), drops invites to and from
	them, and remembers the party for Config.ReconnectGrace seconds.
]]
-- (audit 2026-11-13, round 4: shared#33) a leave no longer refills the player's bucket (a rejoin used to reset it): it refills by time;
-- the buckets of players who left are dropped once full again (a full bucket and a forgotten one answer the same),
-- checked at every leave
local function keepBucketAfterLeave(limiter: RateLimiter.RateLimiter, left: { [number]: boolean }, userId: number)
	left[userId] = true
	for id in left do
		if limiter:GetTokens(id) >= limiter.Burst then
			limiter:Reset(id)
			left[id] = nil
		end
	end
end

function PartyCore.RemovePlayer(self: PartyCore, player: Player)
	local userId = player.UserId
	-- Invites addressed to the leaver.
	local inviting: { string } = {} -- (audit 2026-11-13, Lows: server_match#52) their parties, told below
	local incoming = self._invitesTo[userId]
	if incoming then
		for _, invite in incoming do
			self:_removeInvite(invite)
			table.insert(inviting, invite.PartyId)
		end
	end
	-- Invites the leaver sent (they can no longer be honoured by a present inviter).
	local affected: { number } = {}
	for _, party in self._parties do
		for toUserId, invite in party.Invites do
			if invite.FromUserId == userId then
				self:_removeInvite(invite)
				table.insert(affected, toUserId)
			end
		end
	end
	local partyId = self._partyOf[userId]
	local party = if partyId then self._parties[partyId] else nil
	if party then
		self:_removeMember(party, userId)
		if self._parties[party.Id] ~= nil then
			self._reconnect[userId] = { PartyId = party.Id, ExpiresAt = self._now() + self._config.ReconnectGrace }
		end
	end
	-- (audit 2026-11-13, round 4: shared#33) QueueConfig.Party.KeepInviteBudgetOnLeave (false = the old reset on leave)
	if self._config.KeepInviteBudgetOnLeave == true then
		keepBucketAfterLeave(self._inviteBudget, self._inviteLeft, userId)
	else
		self._inviteBudget:Reset(userId)
	end
	local prefix = tostring(userId) .. ":"
	for key in self._lastInviteAt do
		if string.sub(key, 1, #prefix) == prefix then
			self._lastInviteAt[key] = nil
		end
	end
	for _, toUserId in affected do
		self:_publishTo(toUserId, nil)
	end
	for _, invitingId in inviting do -- (audit 2026-11-13, Lows: server_match#52) told at once
		local invitingParty = self._parties[invitingId]
		if invitingParty ~= nil then
			self:_publishParty(invitingParty)
		end
	end
end

--[[
	Player (re)joined the server: restores them into the party they dropped from if the grace
	window is still open and the party has room. Returns true when restored.
]]
function PartyCore.RestorePlayer(self: PartyCore, player: Player): boolean
	local record = self._reconnect[player.UserId]
	if record == nil then
		return false
	end
	self._reconnect[player.UserId] = nil
	if record.ExpiresAt <= self._now() or self._partyOf[player.UserId] ~= nil then
		return false
	end
	local party = self._parties[record.PartyId]
	if party == nil or #party.Members >= self._config.MaxSize then
		return false
	end
	self:_addMember(party, player)
	return true
end

-- Expires invites (and tells their invitees) and stale reconnect / cooldown / Roblox-invite records.
function PartyCore.Sweep(self: PartyCore)
	local now = self._now()
	local notify: { [number]: boolean } = {}
	local inviting: { [string]: boolean } = {} -- (2026-11-08, party UI) parties whose invites ran out: their SentInvites
	for userId, byParty in self._invitesTo do
		for _, invite in byParty do
			if invite.ExpiresAt <= now then
				self:_removeInvite(invite)
				notify[userId] = true
				inviting[invite.PartyId] = true
			end
		end
	end
	for userId, record in self._reconnect do
		if record.ExpiresAt <= now then
			self._reconnect[userId] = nil
		end
	end
	for key, sentAt in self._lastInviteAt do
		if now - sentAt >= self._config.InviteCooldown then
			self._lastInviteAt[key] = nil
		end
	end
	for inviterUserId, records in self._gameInvites do
		for index = #records, 1, -1 do
			if records[index].ExpiresAt <= now then
				table.remove(records, index)
			end
		end
		if #records == 0 then
			self._gameInvites[inviterUserId] = nil
		end
	end
	for userId in notify do
		self:_publishTo(userId, nil)
	end
	for partyId in inviting do
		local party = self._parties[partyId]
		if party then
			self:_publishParty(party)
		end
	end
end

------------------------------------------------------------------------------------------------
-- Queries
------------------------------------------------------------------------------------------------

function PartyCore.GetParty(self: PartyCore, player: Player): PartyView?
	local partyId = self._partyOf[player.UserId]
	local party = if partyId then self._parties[partyId] else nil
	if party == nil then
		return nil
	end
	local leader = findMember(party, party.LeaderUserId) :: Member
	local members: { Player } = {}
	for _, member in party.Members do
		table.insert(members, member.Player)
	end
	return { Id = party.Id, Leader = leader.Player, Members = members }
end

function PartyCore.GetPartyById(self: PartyCore, partyId: string): Party?
	return self._parties[partyId]
end

function PartyCore.GetPartyIdOf(self: PartyCore, userId: number): string?
	return self._partyOf[userId]
end

-- (2026-11-08, PartyUI D9) The id of the party re-formed here for a trip back from a match, while it lasts.
function PartyCore.GetTripPartyId(self: PartyCore, tripId: string): string?
	return self._tripParties[tripId]
end

function PartyCore.GetLeaderUserId(self: PartyCore, partyId: string): number?
	local party = self._parties[partyId]
	return if party then party.LeaderUserId else nil
end

function PartyCore.GetMemberUserIds(self: PartyCore, partyId: string): { number }?
	local party = self._parties[partyId]
	if party == nil then
		return nil
	end
	local ids: { number } = {}
	for _, member in party.Members do
		table.insert(ids, member.UserId)
	end
	return ids
end

function PartyCore.GetMemberPlayers(self: PartyCore, partyId: string): { Player }
	local party = self._parties[partyId]
	local players: { Player } = {}
	if party then
		for _, member in party.Members do
			table.insert(players, member.Player)
		end
	end
	return players
end

function PartyCore.IsLeader(self: PartyCore, player: Player): boolean
	local partyId = self._partyOf[player.UserId]
	local party = if partyId then self._parties[partyId] else nil
	return party ~= nil and party.LeaderUserId == player.UserId
end

-- The leader always counts as ready (INKWAVE: the host counts as ready).
function PartyCore.AreAllReady(self: PartyCore, partyId: string): boolean
	local party = self._parties[partyId]
	if party == nil then
		return false
	end
	for _, member in party.Members do
		if not member.Ready and member.UserId ~= party.LeaderUserId then
			return false
		end
	end
	return true
end

function PartyCore.ResetReady(self: PartyCore, partyId: string)
	local party = self._parties[partyId]
	if party == nil then
		return
	end
	local changed = false
	for _, member in party.Members do
		if member.Ready then
			member.Ready = false
			changed = true
		end
	end
	if changed then
		self:_publishParty(party)
		self:_notifyChanged(party.Id)
	end
end

function PartyCore.GetPendingInvites(self: PartyCore, userId: number): { Invite }
	return self:_liveInvitesFor(userId)
end

function PartyCore.CountParties(self: PartyCore): number
	local count = 0
	for _ in self._parties do
		count += 1
	end
	return count
end

-- The PartyUpdated payload as `userId` should see it.
function PartyCore.BuildUpdate(self: PartyCore, userId: number): PartyUpdated
	local invites = self:_liveInvitesFor(userId)
	local pendingFrom = if invites[1] then invites[1].FromUserId else nil
	-- (2026-11-08, party UI; reference/party_ui) every live invite to this player, newest first, with its seconds left (the
	-- invite card counts down the server's clock and queues the next one)
	local now = self._now()
	local pending: { number } = {}
	local pendingInfo: { PartyInviteInfo } = {}
	for _, invite in invites do
		table.insert(pending, invite.FromUserId)
		table.insert(pendingInfo, { UserId = invite.FromUserId, ExpiresIn = invite.ExpiresAt - now })
	end
	local partyId = self._partyOf[userId]
	local party = if partyId then self._parties[partyId] else nil
	if party == nil then
		return {
			PartyId = nil,
			LeaderUserId = nil,
			Members = {},
			PendingInviteFrom = pendingFrom,
			PendingInvites = pending,
			PendingInviteInfo = pendingInfo,
		}
	end
	local members: { PartyMemberPayload } = {}
	for _, member in party.Members do
		table.insert(members, {
			UserId = member.UserId,
			DisplayName = member.DisplayName,
			Ready = member.Ready or member.UserId == party.LeaderUserId,
		})
	end
	-- the party's own live invites (who, seconds left): INVITE SENT / DECLINED on its invite list
	local sentInvites: { PartyInviteInfo } = {}
	for toUserId, invite in party.Invites do
		if invite.ExpiresAt > now then
			table.insert(sentInvites, { UserId = toUserId, ExpiresIn = invite.ExpiresAt - now })
		end
	end
	return {
		PartyId = party.Id,
		LeaderUserId = party.LeaderUserId,
		Members = members,
		PendingInviteFrom = pendingFrom,
		PendingInvites = pending,
		PendingInviteInfo = pendingInfo,
		SentInvites = sentInvites,
	}
end

-- Sends the current state to one player (joins, resyncs).
function PartyCore.PublishTo(self: PartyCore, player: Player)
	self:_publishTo(player.UserId, player)
end

return PartyCore
