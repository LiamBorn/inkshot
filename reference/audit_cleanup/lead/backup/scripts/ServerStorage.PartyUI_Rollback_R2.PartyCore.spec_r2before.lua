--!strict
-- PartyCore (Chat 21): party lifecycle, leader rules, invites, ready state, payload validation,
-- disconnect cleanup and reconnect grace.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local PartyCore = require(ServerScriptService.Server.Services.PartyService.PartyCore)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Fakes.SocialFakes)

type Setup = {
	Core: PartyCore.PartyCore,
	Players: SocialFakes.PlayerDirectory,
	Clock: SocialFakes.Clock,
	Recorder: SocialFakes.Recorder,
	Changed: { string },
	Config: PartyCore.PartyConfig,
}

local function setup(overrides: { [string]: any }?): Setup
	local config = table.clone(QueueConfig.Party) :: any
	if overrides then
		for key, value in overrides do
			config[key] = value
		end
	end
	local players = SocialFakes.players()
	local clock = SocialFakes.clock()
	local recorder = SocialFakes.recorder()
	local changed: { string } = {}
	local core = PartyCore.new({
		Config = config,
		Now = clock.Now,
		FindPlayer = players.Find,
		Publish = recorder.Publish,
		Report = recorder.Report,
		Changed = function(partyId: string)
			table.insert(changed, partyId)
		end,
	})
	for userId = 1, 6 do
		players.Add(userId)
	end
	return { Core = core, Players = players, Clock = clock, Recorder = recorder, Changed = changed, Config = config }
end

local function memberIds(core: PartyCore.PartyCore, player: Player): { number }
	local view = core:GetParty(player)
	local ids: { number } = {}
	if view then
		for _, member in view.Members do
			table.insert(ids, member.UserId)
		end
	end
	return ids
end

-- Builds a party of `count` players (1 leads) through invite/accept.
local function party(s: Setup, count: number)
	local leader = s.Players.Find(1) :: Player
	assert(s.Core:Create(leader))
	for userId = 2, count do
		assert(s.Core:Invite(leader, userId))
		s.Clock.Advance(0.01)
		assert(s.Core:Accept(s.Players.Find(userId) :: Player, nil, 1))
	end
end

return function(t: TestKit.Context)
	t.describe("lifecycle", function()
		t.it("creates a party led by its creator and publishes it", function()
			local s = setup()
			local p1 = s.Players.Find(1) :: Player
			t.expect((s.Core:Create(p1))).toBe(true)
			local view = s.Core:GetParty(p1)
			t.expect(view).never.toBeNil()
			t.expect((view :: any).Leader).toBe(p1)
			t.expect(memberIds(s.Core, p1)).toEqual({ 1 })
			local update = s.Recorder.Last(1)
			t.expect(update.PartyId).toBe((view :: any).Id)
			t.expect(update.LeaderUserId).toBe(1)
			t.expect(update.Members[1].Ready).toBe(true) -- the leader counts as ready
			t.expect(#s.Changed).toBe(1)
		end)

		t.it("invite then accept adds the member and notifies both", function()
			local s = setup()
			local p1, p2 = s.Players.Find(1) :: Player, s.Players.Find(2) :: Player
			s.Core:Create(p1)
			t.expect((s.Core:Invite(p1, 2))).toBe(true)
			t.expect(s.Recorder.Last(2).PendingInviteFrom).toBe(1)
			t.expect(s.Recorder.Last(2).PartyId).toBeNil()
			t.expect((s.Core:Accept(p2, nil, 1))).toBe(true)
			t.expect(memberIds(s.Core, p1)).toEqual({ 1, 2 })
			t.expect(s.Recorder.Last(2).PartyId).toBe(s.Recorder.Last(1).PartyId)
			t.expect(s.Recorder.Last(2).PendingInviteFrom).toBeNil()
			t.expect(#s.Recorder.Last(1).Members).toBe(2)
		end)

		t.it("inviting while solo creates the inviter's party", function()
			local s = setup()
			local p1 = s.Players.Find(1) :: Player
			t.expect((s.Core:Invite(p1, 2))).toBe(true)
			t.expect(s.Core:IsLeader(p1)).toBe(true)
			t.expect(memberIds(s.Core, p1)).toEqual({ 1 })
		end)

		t.it("accepts by party id or the most recent invite", function()
			local s = setup()
			local p1, p3 = s.Players.Find(1) :: Player, s.Players.Find(3) :: Player
			local p2 = s.Players.Find(2) :: Player
			s.Core:Invite(p1, 2)
			s.Clock.Advance(1)
			s.Core:Invite(p3, 2)
			-- Most recent invite wins when neither PartyId nor inviter is given.
			t.expect((s.Core:Accept(p2))).toBe(true)
			t.expect(memberIds(s.Core, p3)).toEqual({ 3, 2 })
			local partyId = s.Core:GetPartyIdOf(1) :: string
			t.expect((s.Core:Accept(p2, partyId))).toBe(true)
			t.expect(memberIds(s.Core, p1)).toEqual({ 1, 2 })
			t.expect(memberIds(s.Core, p3)).toEqual({ 3 })
		end)

		t.it("decline removes the invite", function()
			local s = setup()
			local p1, p2 = s.Players.Find(1) :: Player, s.Players.Find(2) :: Player
			s.Core:Invite(p1, 2)
			t.expect((s.Core:Decline(p2, nil, 1))).toBe(true)
			t.expect(s.Recorder.Last(2).PendingInviteFrom).toBeNil()
			local ok, reason = s.Core:Accept(p2, nil, 1)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NoInvite")
		end)

		t.it("passes leadership to the oldest remaining member when the leader leaves", function()
			local s = setup()
			party(s, 3)
			local p1, p2 = s.Players.Find(1) :: Player, s.Players.Find(2) :: Player
			t.expect((s.Core:Leave(p1))).toBe(true)
			t.expect(s.Core:IsLeader(p2)).toBe(true)
			t.expect(memberIds(s.Core, p2)).toEqual({ 2, 3 })
			t.expect(s.Recorder.Last(1).PartyId).toBeNil()
			t.expect(s.Recorder.Last(3).LeaderUserId).toBe(2)
		end)

		t.it("disbands when the last member leaves and clears its pending invites", function()
			local s = setup()
			local p1 = s.Players.Find(1) :: Player
			s.Core:Invite(p1, 4)
			t.expect(s.Recorder.Last(4).PendingInviteFrom).toBe(1)
			s.Core:Leave(p1)
			t.expect(s.Core:CountParties()).toBe(0)
			t.expect(s.Recorder.Last(4).PendingInviteFrom).toBeNil()
			local ok, reason = s.Core:Accept(s.Players.Find(4) :: Player, nil, 1)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NoInvite")
		end)

		t.it("kick removes a member and tells them", function()
			local s = setup()
			party(s, 3)
			local p1 = s.Players.Find(1) :: Player
			t.expect((s.Core:Kick(p1, 3))).toBe(true)
			t.expect(memberIds(s.Core, p1)).toEqual({ 1, 2 })
			t.expect(s.Recorder.Last(3).PartyId).toBeNil()
		end)

		t.it("promote transfers leadership", function()
			local s = setup()
			party(s, 2)
			local p1, p2 = s.Players.Find(1) :: Player, s.Players.Find(2) :: Player
			t.expect((s.Core:Promote(p1, 2))).toBe(true)
			t.expect(s.Core:IsLeader(p2)).toBe(true)
			t.expect(s.Core:IsLeader(p1)).toBe(false)
			t.expect(s.Recorder.Last(1).LeaderUserId).toBe(2)
		end)

		t.it("accepting another party's invite moves the player and migrates the old leadership", function()
			local s = setup()
			party(s, 2) -- 1 leads 2
			local p2, p5 = s.Players.Find(2) :: Player, s.Players.Find(5) :: Player
			s.Core:Invite(p5, 1)
			t.expect((s.Core:Accept(s.Players.Find(1) :: Player, nil, 5))).toBe(true)
			t.expect(memberIds(s.Core, p5)).toEqual({ 5, 1 })
			t.expect(s.Core:IsLeader(p2)).toBe(true)
			t.expect(memberIds(s.Core, p2)).toEqual({ 2 })
		end)

		t.it("tracks ready state; the leader always counts as ready", function()
			local s = setup()
			party(s, 3)
			local partyId = s.Core:GetPartyIdOf(1) :: string
			t.expect(s.Core:AreAllReady(partyId)).toBe(false)
			s.Core:SetReady(s.Players.Find(2) :: Player, true)
			t.expect(s.Core:AreAllReady(partyId)).toBe(false)
			s.Core:SetReady(s.Players.Find(3) :: Player, true)
			t.expect(s.Core:AreAllReady(partyId)).toBe(true)
			t.expect(s.Recorder.Last(1).Members[3].Ready).toBe(true)
			s.Core:ResetReady(partyId)
			t.expect(s.Core:AreAllReady(partyId)).toBe(false)
		end)

		t.it("enforces the maximum party size on invite and accept", function()
			local s = setup({ MaxSize = 3 })
			party(s, 3)
			local p1 = s.Players.Find(1) :: Player
			local ok, reason = s.Core:Invite(p1, 4)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("PartyFull")
			-- An invite sent before the party filled up cannot be accepted once it is full.
			local s2 = setup({ MaxSize = 2 })
			local q1 = s2.Players.Find(1) :: Player
			s2.Core:Invite(q1, 2)
			s2.Core:Invite(q1, 3)
			t.expect((s2.Core:Accept(s2.Players.Find(2) :: Player, nil, 1))).toBe(true)
			local accepted, why = s2.Core:Accept(s2.Players.Find(3) :: Player, nil, 1)
			t.expect(accepted).toBe(false)
			t.expect(why).toBe("PartyFull")
		end)

		t.it("returns the contract GetParty shape", function()
			local s = setup()
			party(s, 2)
			local view = s.Core:GetParty(s.Players.Find(2) :: Player) :: PartyCore.PartyView
			t.expect(type(view.Id)).toBe("string")
			t.expect(view.Leader).toBe(s.Players.Find(1))
			t.expect(#view.Members).toBe(2)
			t.expect(s.Core:GetParty(s.Players.Find(6) :: Player)).toBeNil()
		end)
	end)

	t.describe("rejections", function()
		t.it("rejects leader-only actions from members", function()
			-- (2026-11-08, PartyUI build D4) QueueConfig lets members invite now: this pins the leader-only rule
			local s = setup({ MembersCanInvite = false })
			party(s, 3)
			local p2 = s.Players.Find(2) :: Player
			for _, action in { "Invite", "Kick", "Promote" } do
				local ok, reason
				if action == "Invite" then
					ok, reason = s.Core:Invite(p2, 4)
				elseif action == "Kick" then
					ok, reason = s.Core:Kick(p2, 3)
				else
					ok, reason = s.Core:Promote(p2, 3)
				end
				t.expect(ok).toBe(false)
				t.expect(reason).toBe("NotLeader")
			end
			t.expect(memberIds(s.Core, p2)).toEqual({ 1, 2, 3 })
			t.expect(s.Core:IsLeader(s.Players.Find(1) :: Player)).toBe(true)
		end)

		t.it("lets members invite only when configured", function()
			local s = setup({ MembersCanInvite = true })
			party(s, 2)
			t.expect((s.Core:Invite(s.Players.Find(2) :: Player, 4))).toBe(true)
		end)

		t.it("rejects self-targeting", function()
			local s = setup()
			party(s, 2)
			local p1 = s.Players.Find(1) :: Player
			for _, call in {
				function()
					return s.Core:Invite(p1, 1)
				end,
				function()
					return s.Core:Kick(p1, 1)
				end,
				function()
					return s.Core:Promote(p1, 1)
				end,
			} do
				local ok, reason = call()
				t.expect(ok).toBe(false)
				t.expect(reason).toBe("TargetIsSelf")
			end
		end)

		t.it("rejects invites to absent players and existing members", function()
			local s = setup()
			party(s, 2)
			local p1 = s.Players.Find(1) :: Player
			local ok, reason = s.Core:Invite(p1, 999)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("TargetNotFound")
			ok, reason = s.Core:Invite(p1, 2)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("TargetAlreadyMember")
		end)

		t.it("rejects re-invite spam inside the cooldown", function()
			local s = setup({ InviteCooldown = 5 })
			local p1 = s.Players.Find(1) :: Player
			t.expect((s.Core:Invite(p1, 2))).toBe(true)
			local ok, reason = s.Core:Invite(p1, 2)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("InviteCooldown")
			s.Clock.Advance(5)
			t.expect((s.Core:Invite(p1, 2))).toBe(true)
		end)

		t.it("rate-limits invite bursts across different targets", function()
			local s = setup({ InviteBurst = 3, InviteRefillPerSecond = 0.1, MaxPendingInvites = 99 })
			local p1 = s.Players.Find(1) :: Player
			for userId = 2, 4 do
				t.expect((s.Core:Invite(p1, userId))).toBe(true)
			end
			local ok, reason = s.Core:Invite(p1, 5)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("InviteRateLimited")
			s.Clock.Advance(10) -- one token back
			t.expect((s.Core:Invite(p1, 5))).toBe(true)
		end)

		t.it("caps pending invites per party", function()
			local s = setup({ MaxPendingInvites = 2 })
			local p1 = s.Players.Find(1) :: Player
			s.Core:Invite(p1, 2)
			s.Core:Invite(p1, 3)
			local ok, reason = s.Core:Invite(p1, 4)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("TooManyInvites")
		end)

		t.it("expires invites and tells the invitee on sweep", function()
			local s = setup()
			local p1, p2 = s.Players.Find(1) :: Player, s.Players.Find(2) :: Player
			s.Core:Invite(p1, 2)
			s.Clock.Advance(s.Config.InviteTtl + 1)
			local ok, reason = s.Core:Accept(p2, nil, 1)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("InviteExpired")
			s.Core:Invite(p1, 3)
			s.Clock.Advance(s.Config.InviteTtl + 1)
			s.Core:Sweep()
			t.expect(s.Recorder.Last(3).PendingInviteFrom).toBeNil()
			t.expect(#s.Core:GetPendingInvites(3)).toBe(0)
		end)

		t.it("requires kick and promote targets to be members", function()
			local s = setup()
			party(s, 2)
			local p1 = s.Players.Find(1) :: Player
			local ok, reason = s.Core:Kick(p1, 5)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("TargetNotMember")
			ok, reason = s.Core:Promote(p1, 5)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("TargetNotMember")
		end)

		t.it("rejects party actions without a party", function()
			local s = setup()
			local p1 = s.Players.Find(1) :: Player
			local ok, reason = s.Core:Leave(p1)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotInParty")
			ok, reason = s.Core:SetReady(p1, true)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotInParty")
			ok, reason = s.Core:Create(p1)
			t.expect(ok).toBe(true)
			ok, reason = s.Core:Create(p1)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("AlreadyInParty")
		end)
	end)

	t.describe("client payloads", function()
		t.it("drops malformed payloads and reports them", function()
			local s = setup()
			local p1 = s.Players.Find(1) :: Player
			local bad: { any } = {
				"Create",
				{ Action = "Explode" },
				{ Action = 5 },
				{ Action = "Invite", TargetUserId = 0 / 0 },
				{ Action = "Invite", TargetUserId = math.huge },
				{ Action = "Invite", TargetUserId = 2.5 },
				{ Action = "Invite", TargetUserId = "2" },
				{ Action = "Invite", TargetUserId = 0 },
				{ Action = "Accept", PartyId = 12 },
				{ Action = "Accept", PartyId = string.rep("x", 65) },
				{ Action = "Accept", PartyId = "bad id!" },
				{ Action = "Create", A = 1, B = 2, C = 3, D = 4, E = 5, F = 6, G = 7, H = 8 },
			}
			for _, payload in bad do
				local ok = s.Core:HandleAction(p1, payload)
				t.expect(ok).toBe(false)
			end
			t.expect(s.Core:CountParties()).toBe(0)
			t.expect(s.Recorder.ReportCount("Party.Payload")).toBe(#bad)
			t.expect((s.Recorder.LastReport() :: any).Severity).toBe("Medium")
		end)

		t.it("requires a target for Invite / Kick / Promote", function()
			local s = setup()
			local p1 = s.Players.Find(1) :: Player
			local ok, reason = s.Core:HandleAction(p1, { Action = "Invite" })
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("InvalidTarget")
		end)

		t.it("reports non-leader and self-target attempts and resyncs the requester", function()
			local s = setup()
			party(s, 2)
			local p2 = s.Players.Find(2) :: Player
			local before = s.Recorder.Count(2)
			s.Core:HandleAction(p2, { Action = "Kick", TargetUserId = 1 })
			t.expect(s.Recorder.ReportCount("Party.NotLeader")).toBe(1)
			t.expect(s.Recorder.Count(2)).toBe(before + 1)
			s.Core:HandleAction(s.Players.Find(1) :: Player, { Action = "Promote", TargetUserId = 1 })
			t.expect(s.Recorder.ReportCount("Party.SelfTarget")).toBe(1)
			t.expect(s.Core:IsLeader(s.Players.Find(1) :: Player)).toBe(true)
		end)

		t.it("runs valid payloads end to end", function()
			local s = setup()
			local p1, p2 = s.Players.Find(1) :: Player, s.Players.Find(2) :: Player
			t.expect((s.Core:HandleAction(p1, { Action = "Create" }))).toBe(true)
			t.expect((s.Core:HandleAction(p1, { Action = "Invite", TargetUserId = 2 }))).toBe(true)
			local partyId = s.Core:GetPartyIdOf(1)
			t.expect((s.Core:HandleAction(p2, { Action = "Accept", PartyId = partyId }))).toBe(true)
			t.expect((s.Core:HandleReady(p2, { Ready = true }))).toBe(true)
			t.expect(s.Core:AreAllReady(partyId :: string)).toBe(true)
			t.expect((s.Core:HandleAction(p1, { Action = "Promote", TargetUserId = 2 }))).toBe(true)
			t.expect((s.Core:HandleAction(p1, { Action = "Leave" }))).toBe(true)
			t.expect(memberIds(s.Core, p2)).toEqual({ 2 })
			t.expect(s.Recorder.ReportCount()).toBe(0)
		end)

		t.it("validates ready payloads", function()
			local s = setup()
			party(s, 2)
			local p2 = s.Players.Find(2) :: Player
			local payloads: { any } = { { Ready = "yes" }, { Ready = 1 }, {}, "true" }
			for _, payload in payloads do
				local ok, reason = s.Core:HandleReady(p2, payload)
				t.expect(ok).toBe(false)
				t.expect(reason).toBe("InvalidPayload")
			end
			t.expect(PartyCore.ParseReady({ Ready = false })).toBe(false)
			t.expect(s.Recorder.ReportCount("Party.Payload")).toBe(4)
		end)
	end)

	t.describe("disconnects", function()
		t.it("removes a disconnected member, migrates leadership and drops their invites", function()
			local s = setup()
			party(s, 2)
			local p1 = s.Players.Find(1) :: Player
			s.Core:Invite(p1, 4)
			s.Core:Invite(s.Players.Find(5) :: Player, 1)
			s.Core:RemovePlayer(p1)
			local p2 = s.Players.Find(2) :: Player
			t.expect(s.Core:IsLeader(p2)).toBe(true)
			t.expect(memberIds(s.Core, p2)).toEqual({ 2 })
			t.expect(s.Recorder.Last(4).PendingInviteFrom).toBeNil()
			t.expect(#s.Core:GetPendingInvites(1)).toBe(0)
		end)

		t.it("restores a member who rejoins within the grace window", function()
			local s = setup()
			party(s, 3)
			local p3 = s.Players.Find(3) :: Player
			s.Core:RemovePlayer(p3)
			s.Players.Remove(3)
			s.Clock.Advance(s.Config.ReconnectGrace - 1)
			local rejoined = s.Players.Add(3)
			t.expect(s.Core:RestorePlayer(rejoined)).toBe(true)
			t.expect(memberIds(s.Core, rejoined)).toEqual({ 1, 2, 3 })
			t.expect(s.Core:IsLeader(rejoined)).toBe(false)
		end)

		t.it("does not restore after the grace window or into a vanished party", function()
			local s = setup()
			party(s, 2)
			local p2 = s.Players.Find(2) :: Player
			s.Core:RemovePlayer(p2)
			s.Clock.Advance(s.Config.ReconnectGrace + 1)
			t.expect(s.Core:RestorePlayer(p2)).toBe(false)

			local s2 = setup()
			party(s2, 2)
			s2.Core:RemovePlayer(s2.Players.Find(2) :: Player)
			s2.Core:Leave(s2.Players.Find(1) :: Player) -- party disbands
			t.expect(s2.Core:RestorePlayer(s2.Players.Find(2) :: Player)).toBe(false)
			t.expect(s2.Core:CountParties()).toBe(0)
		end)

		t.it("a solo party does not leave a reconnect record behind", function()
			local s = setup()
			local p1 = s.Players.Find(1) :: Player
			s.Core:Create(p1)
			s.Core:RemovePlayer(p1)
			t.expect(s.Core:CountParties()).toBe(0)
			t.expect(s.Core:RestorePlayer(p1)).toBe(false)
		end)
	end)

	-- (2026-11-08, PartyUI build; reference/party_ui/build/CHANGES.md) what the party screen and the invite card read
	t.describe("party UI payloads", function()
		t.it("lists every pending invite newest first with its seconds left", function()
			local s = setup()
			s.Core:Invite(s.Players.Find(1) :: Player, 3)
			s.Clock.Advance(10)
			s.Core:Invite(s.Players.Find(2) :: Player, 3)
			local update = s.Recorder.Last(3)
			t.expect(update.PendingInvites).toEqual({ 2, 1 })
			t.expect(update.PendingInviteFrom).toBe(2)
			t.expect(update.PendingInviteInfo[1].UserId).toBe(2)
			t.expect(update.PendingInviteInfo[1].ExpiresIn).toBeCloseTo(s.Config.InviteTtl, 1e-6)
			t.expect(update.PendingInviteInfo[2].UserId).toBe(1)
			t.expect(update.PendingInviteInfo[2].ExpiresIn).toBeCloseTo(s.Config.InviteTtl - 10, 1e-6)
			t.expect(update.Rejected).toBeNil()
		end)

		t.it("tells the inviting party about its invite at once, a party made by the invite included", function()
			local s = setup()
			local p1 = s.Players.Find(1) :: Player
			t.expect((s.Core:Invite(p1, 2))).toBe(true)
			local mine = s.Recorder.Last(1)
			t.expect(mine.PartyId).never.toBeNil()
			t.expect(#mine.SentInvites).toBe(1)
			t.expect(mine.SentInvites[1].UserId).toBe(2)
			t.expect(mine.SentInvites[1].ExpiresIn).toBeCloseTo(s.Config.InviteTtl, 1e-6)
			t.expect(#s.Changed).toBe(1) -- the new party is announced once
		end)

		t.it("tells the inviting party when its invite is declined or runs out", function()
			local s = setup()
			local p1, p2 = s.Players.Find(1) :: Player, s.Players.Find(2) :: Player
			s.Core:Invite(p1, 2)
			s.Core:Invite(p1, 3)
			local before = s.Recorder.Count(1)
			t.expect((s.Core:Decline(p2, nil, 1))).toBe(true)
			t.expect(s.Recorder.Count(1)).toBe(before + 1)
			local sent = s.Recorder.Last(1).SentInvites
			t.expect(#sent).toBe(1)
			t.expect(sent[1].UserId).toBe(3)
			s.Clock.Advance(s.Config.InviteTtl + 1)
			s.Core:Sweep()
			t.expect(#s.Recorder.Last(1).SentInvites).toBe(0)
		end)

		t.it("says what was refused on the resync after a refused request", function()
			local s = setup({ InviteCooldown = 5 })
			local p1 = s.Players.Find(1) :: Player
			t.expect((s.Core:HandleAction(p1, { Action = "Invite", TargetUserId = 2 }))).toBe(true)
			t.expect(s.Recorder.Last(1).Rejected).toBeNil()
			t.expect((s.Core:HandleAction(p1, { Action = "Invite", TargetUserId = 2 }))).toBe(false)
			local update = s.Recorder.Last(1)
			t.expect(update.Rejected).never.toBeNil()
			t.expect(update.Rejected.Action).toBe("Invite")
			t.expect(update.Rejected.Reason).toBe("InviteCooldown")
			t.expect(update.Rejected.TargetUserId).toBe(2)
			t.expect(#update.SentInvites).toBe(1) -- the first invite is still out
		end)
	end)
end
