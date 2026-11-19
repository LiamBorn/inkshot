--!strict
--[[
	PartyController.PartyModel — pure rules for the party UI (2026-11-08, reference/party_ui/PLAN.md §0, §4). No instances,
	no clock of its own, no services: the controller passes the server's PartyUpdated payload, the people it knows (this
	server's players + online friends) and the time, and asks what to show.

	  PartyModel.state(payload, myUserId) -> State             the party as the UI sees it (members leader first, you first
	                                                            among the rest, counts, leader / member, pending inviters)
	  PartyModel.entries(tab, people, state, query?) -> { Entry } the cards of a tab ("Friends" | "All"), sorted, filtered
	  PartyModel.tag(entry, sent, now, device, full, canInvite) -> Tag   the card's tag (text, colours, action, timer 0..1)
	  PartyModel.countText(n) -> "n/4"
	  PartyModel.partyFits(queueId, size, playlists) -> (boolean, string?)   the party fits that playlist (PARTY TOO BIG)
	  PartyModel.match(entry, query) -> boolean                 search: DisplayName or @Name contains the query (any case)
	  PartyModel.leaderStarts(state) -> boolean                 (2026-11-08, D7) a party of 2+ someone else leads: PLAY's bubble
	Tag states (PLAN M5 / M6): idle "Click to invite to your party" (here) or "Click to invite them to the game" (friends
	elsewhere: Roblox's invite); sent: green INVITE SENT with the 60 s line; joined: green JOINED!; declined: red DECLINED;
	no answer: grey NO ANSWER (each answer 1.4 s); IN A MATCH (grey, no action); party full: no tag (hide until usable).
]]

local PartyModel = {}

PartyModel.MaxSize = 4
PartyModel.InviteTtl = 60 -- s (QueueConfig.Party.InviteTtl)
PartyModel.AnswerHold = 1.4 -- s a DECLINED / NO ANSWER / JOINED tag stays before the card resets
PartyModel.ShowInMatch = false -- (review #11) a grey IN A MATCH tag is a disabled action: hidden unless switched on
PartyModel.Colors = table.freeze({
	Tag = Color3.fromRGB(5, 5, 5),
	Green = Color3.fromRGB(73, 243, 101), -- #49F365
	Red = Color3.fromRGB(255, 61, 94), -- #FF3D5E
	Grey = Color3.fromRGB(85, 89, 94), -- #55595E
	Ink = Color3.fromRGB(20, 20, 24), -- #141418
	White = Color3.fromRGB(255, 255, 255),
	Faint = Color3.fromRGB(217, 219, 224),
})
PartyModel.Copy = table.freeze({
	HerePC = "Click to invite to your party",
	HereTouch = "Tap to invite",
	HerePad = "INVITE",
	ElsewherePC = "Click to invite them to the game",
	ElsewhereTouch = "Tap to invite to InkShot",
	ElsewherePad = "INVITE TO GAME",
	Sent = "INVITE SENT",
	Joined = "JOINED!",
	Declined = "DECLINED",
	NoAnswer = "NO ANSWER",
	InMatch = "IN A MATCH",
	EmptyAll = "Nobody else is in this lobby yet",
	EmptyFriends = "None of your friends are online",
	NoMatch = "No players match \u{201C}%s\u{201D}",
})
-- (2026-11-08) the news line when the server refuses one of your invites (PartyCore reasons; %s = their name)
PartyModel.Refusals = table.freeze({
	InviteCooldown = "Wait a moment before inviting %s again",
	InviteRateLimited = "Slow down: invite again in a few seconds",
	TooManyInvites = "Your party has too many invites out",
	TargetBusy = "%s has too many invites right now",
	PartyFull = "Your party is full",
	TargetNotFound = "%s left the lobby",
	TargetAlreadyMember = "%s is already in your party",
	NotLeader = "Only the party leader can invite",
	-- (2026-11-08, PartyUI round 2, D18) their Settings › PARTY INVITES says no (PartyCore, Info severity)
	TargetPrivate = "%s isn't taking party invites",
	TargetFriendsOnly = "%s only takes party invites from friends",
	-- (2026-11-13, round 4) audit-server: an invite to a player whose profile is still loading (PartyCore, L6)
	TargetLoading = "%s is still loading in: invite again in a moment",
})

export type Member = { UserId: number, Name: string, Leader: boolean, Me: boolean }
export type State = {
	PartyId: string?,
	LeaderUserId: number?,
	Members: { Member },
	Count: number,
	InParty: boolean, -- a party of 2+ (a party of one is just you)
	IsLeader: boolean, -- you lead it, or you are alone (inviting makes you the leader)
	Pending: { number }, -- inviters waiting for your answer (newest first when the server sends the list)
	Full: boolean,
}
export type Person = {
	UserId: number,
	DisplayName: string,
	Name: string,
	Friend: boolean,
	Where: string, -- "Here" (this lobby server) | "Match" | "Elsewhere" (online, not here)
}
export type Entry = Person
export type Sent = { At: number, ExpiresAt: number, Answer: string?, AnswerAt: number?, Seen: boolean? }
export type Tag = {
	Visible: boolean,
	Text: string,
	Color: Color3,
	TextColor: Color3,
	Action: string?, -- "Invite" | "GameInvite" | nil (no click)
	Timer: number?, -- 0..1 left of the invite's life (nil = no line)
}

function PartyModel.countText(n: number): string
	return string.format("%d/%d", math.clamp(n, 1, PartyModel.MaxSize), PartyModel.MaxSize)
end

-- (2026-11-08, PartyUI round 2, D7) you're in a party of 2+ and someone else leads it: only the leader starts a match
function PartyModel.leaderStarts(state: State): boolean
	return state.InParty and not state.IsLeader
end

function PartyModel.state(payload: any?, myUserId: number): State
	local members: { Member } = {}
	local leader = if type(payload) == "table" then payload.LeaderUserId else nil
	local list = if type(payload) == "table" and type(payload.Members) == "table" then payload.Members else {}
	for _, m in list do
		if type(m) == "table" and type(m.UserId) == "number" then
			table.insert(members, {
				UserId = m.UserId,
				Name = if type(m.DisplayName) == "string" then m.DisplayName else tostring(m.UserId),
				Leader = m.UserId == leader,
				Me = m.UserId == myUserId,
			})
		end
	end
	-- the leader first, then you, then the rest in the server's order
	table.sort(members, function(a: Member, b: Member): boolean
		if a.Leader ~= b.Leader then
			return a.Leader
		end
		if a.Me ~= b.Me then
			return a.Me
		end
		return false
	end)
	local pending: { number } = {}
	if type(payload) == "table" then
		if type(payload.PendingInvites) == "table" then
			for _, id in payload.PendingInvites do
				if type(id) == "number" then
					table.insert(pending, id)
				end
			end
		elseif type(payload.PendingInviteFrom) == "number" then
			table.insert(pending, payload.PendingInviteFrom)
		end
	end
	local count = math.max(#members, 1)
	return {
		PartyId = if type(payload) == "table" then payload.PartyId else nil,
		LeaderUserId = leader,
		Members = members,
		Count = count,
		InParty = #members >= 2,
		IsLeader = #members < 2 or leader == myUserId,
		Pending = pending,
		Full = #members >= PartyModel.MaxSize,
	}
end

function PartyModel.match(entry: Person, query: string?): boolean
	if query == nil or query == "" then
		return true
	end
	local q = string.lower(query)
	return string.find(string.lower(entry.DisplayName), q, 1, true) ~= nil or string.find(string.lower(entry.Name), q, 1, true) ~= nil
end

local WHERE_ORDER = { Here = 0, Match = 1, InGame = 1, Elsewhere = 2 }

-- FRIENDS: your friends here first (invite to your party), then in a match, then elsewhere (Roblox's invite).
-- ALL: everyone in this lobby server, friends first, then by name. Party members are never cards.
function PartyModel.entries(tab: string, people: { Person }, state: State, query: string?): { Entry }
	local inParty: { [number]: boolean } = {}
	for _, m in state.Members do
		inParty[m.UserId] = true
	end
	local out: { Entry } = {}
	for _, p in people do
		if not inParty[p.UserId] and PartyModel.match(p, query) then
			if tab == "Friends" then
				if p.Friend then
					table.insert(out, p)
				end
			elseif p.Where == "Here" then
				table.insert(out, p)
			end
		end
	end
	table.sort(out, function(a: Entry, b: Entry): boolean
		if tab == "Friends" then
			local wa, wb = WHERE_ORDER[a.Where] or 3, WHERE_ORDER[b.Where] or 3
			if wa ~= wb then
				return wa < wb
			end
		elseif a.Friend ~= b.Friend then
			return a.Friend
		end
		return string.lower(a.DisplayName) < string.lower(b.DisplayName)
	end)
	return out
end

function PartyModel.tag(entry: Person, sent: Sent?, now: number, device: string, full: boolean, canInvite: boolean): Tag
	local C = PartyModel.Colors
	local copy = PartyModel.Copy
	if entry.Where == "Match" or entry.Where == "InGame" then
		return { Visible = PartyModel.ShowInMatch and entry.Where == "Match", Text = copy.InMatch, Color = C.Grey, TextColor = C.Faint, Action = nil, Timer = nil }
	end
	if sent ~= nil then
		if sent.Answer ~= nil and sent.AnswerAt ~= nil and now - sent.AnswerAt < PartyModel.AnswerHold then
			if sent.Answer == "Joined" then
				return { Visible = true, Text = copy.Joined, Color = C.Green, TextColor = C.Ink, Action = nil, Timer = nil }
			elseif sent.Answer == "Declined" then
				return { Visible = true, Text = copy.Declined, Color = C.Red, TextColor = C.White, Action = nil, Timer = nil }
			end
			return { Visible = true, Text = copy.NoAnswer, Color = C.Grey, TextColor = C.White, Action = nil, Timer = nil }
		end
		if sent.Answer == nil and now >= sent.ExpiresAt and now - sent.ExpiresAt < PartyModel.AnswerHold then
			return { Visible = true, Text = copy.NoAnswer, Color = C.Grey, TextColor = C.White, Action = nil, Timer = nil }
		end
		if sent.Answer == nil and now < sent.ExpiresAt then
			local life = math.max(sent.ExpiresAt - sent.At, 1e-3)
			return { Visible = true, Text = copy.Sent, Color = C.Green, TextColor = C.Ink, Action = nil, Timer = math.clamp((sent.ExpiresAt - now) / life, 0, 1) }
		end
	end
	-- hide until usable: no invite tag while the party is full or you can't invite
	if entry.Where == "Here" and (full or not canInvite) then
		return { Visible = false, Text = "", Color = C.Tag, TextColor = C.White, Action = nil, Timer = nil }
	end
	local here = entry.Where == "Here"
	local text = if device == "Pad" then (if here then copy.HerePad else copy.ElsewherePad)
		elseif device == "Touch" then (if here then copy.HereTouch else copy.ElsewhereTouch)
		else (if here then copy.HerePC else copy.ElsewherePC)
	return { Visible = true, Text = text, Color = C.Tag, TextColor = C.White, Action = if here then "Invite" else "GameInvite", Timer = nil }
end

function PartyModel.refusal(reason: any, name: string): string
	local text = PartyModel.Refusals[reason] or "Couldn't invite %s"
	return (string.gsub(text, "%%s", function(): string return name end))
end

-- Does a party of `size` fit the playlist? Duels refuse a party bigger than a team; FFA takes one player (QueueConfig).
function PartyModel.partyFits(queueId: string, size: number, playlists: { [string]: any }): (boolean, string?)
	local playlist = playlists[queueId]
	if playlist == nil then
		return true, nil
	end
	local max = tonumber(playlist.MaxPartySize) or PartyModel.MaxSize
	if size > max then
		return false, "PARTY TOO BIG"
	end
	return true, nil
end

return PartyModel
