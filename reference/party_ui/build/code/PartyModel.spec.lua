--!strict
-- Social/PartyModel (2026-11-08, PartyUI build; plan reference/party_ui/PLAN.md §0 / §4, record
-- reference/party_ui/build/CHANGES.md): the party screen's pure rules (Client PartyController.PartyModel): the party as
-- the UI sees it, the FRIENDS / ALL lists, every card tag (idle per device, INVITE SENT with its line, JOINED!,
-- DECLINED, NO ANSWER, hidden while full / not allowed / already in a game), the refusal lines, the count, PARTY TOO BIG.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local PartyModel = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController.PartyModel)

local ME = 10

local function person(id: number, name: string, friend: boolean, where: string): PartyModel.Person
	return { UserId = id, DisplayName = name, Name = string.lower(name), Friend = friend, Where = where }
end

local PEOPLE: { PartyModel.Person } = {
	person(1, "Zed", false, "Here"),
	person(2, "Amy", true, "Here"),
	person(3, "Bob", true, "Elsewhere"),
	person(4, "Cat", true, "InGame"),
	person(5, "Dan", false, "Here"),
	person(6, "Eve", true, "Match"),
}

local function ids(list: { PartyModel.Entry }): { number }
	local out: { number } = {}
	for _, e in list do
		table.insert(out, e.UserId)
	end
	return out
end

return function(t: TestKit.Context)
	t.describe("the party", function()
		t.it("puts the leader first, then you, and counts", function()
			local s = PartyModel.state({
				PartyId = "P1",
				LeaderUserId = 7,
				Members = { { UserId = 8, DisplayName = "Other" }, { UserId = ME, DisplayName = "Me" }, { UserId = 7, DisplayName = "Lead" } },
				PendingInvites = { 3, 1 },
			}, ME)
			t.expect(s.Members[1].UserId).toBe(7)
			t.expect(s.Members[1].Leader).toBe(true)
			t.expect(s.Members[2].UserId).toBe(ME)
			t.expect(s.Members[2].Me).toBe(true)
			t.expect(s.Count).toBe(3)
			t.expect(s.InParty).toBe(true)
			t.expect(s.IsLeader).toBe(false)
			t.expect(s.Full).toBe(false)
			t.expect(s.Pending).toEqual({ 3, 1 })
		end)

		t.it("is a party of one (you lead) with no payload; an old server's PendingInviteFrom still counts", function()
			local alone = PartyModel.state(nil, ME)
			t.expect(alone.Count).toBe(1)
			t.expect(alone.InParty).toBe(false)
			t.expect(alone.IsLeader).toBe(true)
			local old = PartyModel.state({ Members = {}, PendingInviteFrom = 4 }, ME)
			t.expect(old.Pending).toEqual({ 4 })
			t.expect(PartyModel.countText(1)).toBe("1/4")
			t.expect(PartyModel.countText(9)).toBe("4/4")
		end)
	end)

	t.describe("the lists", function()
		t.it("FRIENDS: here first, then in a game / match, then elsewhere; party members are never cards", function()
			local s = PartyModel.state({ LeaderUserId = ME, Members = { { UserId = ME }, { UserId = 2 } } }, ME)
			t.expect(ids(PartyModel.entries("Friends", PEOPLE, s))).toEqual({ 4, 6, 3 })
		end)

		t.it("ALL: this lobby server only, friends first, then by name; search matches the name or @username", function()
			local s = PartyModel.state(nil, ME)
			t.expect(ids(PartyModel.entries("All", PEOPLE, s))).toEqual({ 2, 5, 1 })
			t.expect(ids(PartyModel.entries("All", PEOPLE, s, "ZE"))).toEqual({ 1 })
			t.expect(#PartyModel.entries("Friends", PEOPLE, s, "nobody")).toBe(0)
		end)
	end)

	t.describe("card tags", function()
		local here, away = PEOPLE[2], PEOPLE[3]

		t.it("idle: party invite here, Roblox's invite elsewhere, worded per device", function()
			local a = PartyModel.tag(here, nil, 0, "PC", false, true)
			t.expect(a.Visible).toBe(true)
			t.expect(a.Text).toBe("Click to invite to your party")
			t.expect(a.Action).toBe("Invite")
			local b = PartyModel.tag(away, nil, 0, "PC", false, true)
			t.expect(b.Text).toBe("Click to invite them to the game")
			t.expect(b.Action).toBe("GameInvite")
			t.expect(PartyModel.tag(here, nil, 0, "Touch", false, true).Text).toBe("Tap to invite")
			t.expect(PartyModel.tag(away, nil, 0, "Pad", false, true).Text).toBe("INVITE TO GAME")
		end)

		t.it("hides until usable: a full party or no right to invite hides the party invite", function()
			t.expect(PartyModel.tag(here, nil, 0, "PC", true, true).Visible).toBe(false)
			t.expect(PartyModel.tag(here, nil, 0, "PC", false, false).Visible).toBe(false)
			t.expect(PartyModel.tag(away, nil, 0, "PC", false, false).Visible).toBe(true) -- Roblox's invite needs no party right
		end)

		t.it("a friend already in InkShot (or a match) gets no tag unless ShowInMatch", function()
			t.expect(PartyModel.tag(PEOPLE[4], nil, 0, "PC", false, true).Visible).toBe(false)
			t.expect(PartyModel.tag(PEOPLE[6], nil, 0, "PC", false, true).Visible).toBe(false)
			t.expect(PartyModel.tag(PEOPLE[6], nil, 0, "PC", false, true).Action).toBeNil()
		end)

		t.it("INVITE SENT with its line, then NO ANSWER for the hold, then idle again", function()
			local sent: PartyModel.Sent = { At = 100, ExpiresAt = 160 }
			local live = PartyModel.tag(here, sent, 130, "PC", false, true)
			t.expect(live.Text).toBe("INVITE SENT")
			t.expect(live.Action).toBeNil()
			t.expect(live.Timer).toBeCloseTo(0.5, 1e-6)
			local gone = PartyModel.tag(here, sent, 160.5, "PC", false, true)
			t.expect(gone.Text).toBe("NO ANSWER")
			t.expect(gone.Color).toBe(PartyModel.Colors.Grey)
			local after = PartyModel.tag(here, sent, 160 + PartyModel.AnswerHold + 0.1, "PC", false, true)
			t.expect(after.Text).toBe("Click to invite to your party")
		end)

		t.it("JOINED! and DECLINED hold for AnswerHold", function()
			local joined = PartyModel.tag(here, { At = 0, ExpiresAt = 60, Answer = "Joined", AnswerAt = 10 }, 10.5, "PC", false, true)
			t.expect(joined.Text).toBe("JOINED!")
			local declined = PartyModel.tag(here, { At = 0, ExpiresAt = 60, Answer = "Declined", AnswerAt = 10 }, 11, "PC", false, true)
			t.expect(declined.Text).toBe("DECLINED")
			t.expect(declined.Color).toBe(PartyModel.Colors.Red)
			local later = PartyModel.tag(here, { At = 0, ExpiresAt = 60, Answer = "Declined", AnswerAt = 10 }, 12, "PC", false, true)
			t.expect(later.Text).toBe("Click to invite to your party")
		end)
	end)

	t.describe("lines and limits", function()
		t.it("words the server's refusals with the player's name (any characters)", function()
			t.expect(PartyModel.refusal("InviteCooldown", "Amy")).toBe("Wait a moment before inviting Amy again")
			t.expect(PartyModel.refusal("PartyFull", "Amy")).toBe("Your party is full")
			t.expect(PartyModel.refusal("Weird", "A%1b")).toBe("Couldn't invite A%1b")
			t.expect(PartyModel.refusal(nil, "Amy")).toBe("Couldn't invite Amy")
		end)

		t.it("(2026-11-08, D18) words the privacy refusals with the player's name", function()
			t.expect(PartyModel.refusal("TargetPrivate", "Amy")).toBe("Amy isn't taking party invites")
			t.expect(PartyModel.refusal("TargetFriendsOnly", "Amy")).toBe("Amy only takes party invites from friends")
			t.expect(PartyModel.refusal("TargetPrivate", "A%1b")).toBe("A%1b isn't taking party invites")
			t.expect(PartyModel.Refusals.TargetPrivate).toBe("%s isn't taking party invites")
			t.expect(PartyModel.Refusals.TargetFriendsOnly).toBe("%s only takes party invites from friends")
		end)

		t.it("(2026-11-08, D7) only a member of someone else's party waits for the leader to start", function()
			local member = PartyModel.state({ LeaderUserId = 7, Members = { { UserId = 7 }, { UserId = ME } } }, ME)
			t.expect(PartyModel.leaderStarts(member)).toBe(true)
			local leader = PartyModel.state({ LeaderUserId = ME, Members = { { UserId = 7 }, { UserId = ME } } }, ME)
			t.expect(PartyModel.leaderStarts(leader)).toBe(false)
			t.expect(PartyModel.leaderStarts(PartyModel.state(nil, ME))).toBe(false)
			t.expect(PartyModel.leaderStarts(PartyModel.state({ LeaderUserId = 7, Members = { { UserId = 7 } } }, ME))).toBe(false)
		end)

		t.it("PARTY TOO BIG for a playlist that takes fewer", function()
			local playlists = { Duels = { MaxPartySize = 1 }, TDM = { MaxPartySize = 4 } }
			t.expect((PartyModel.partyFits("TDM", 4, playlists))).toBe(true)
			local ok, why = PartyModel.partyFits("Duels", 2, playlists)
			t.expect(ok).toBe(false)
			t.expect(why).toBe("PARTY TOO BIG")
			t.expect((PartyModel.partyFits("Unknown", 4, playlists))).toBe(true)
		end)
	end)
end
