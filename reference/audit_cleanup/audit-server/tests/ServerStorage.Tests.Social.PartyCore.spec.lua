--!strict
-- PartyCore (Chat 21): party lifecycle, leader rules, invites, ready state, payload validation,
-- disconnect cleanup and reconnect grace.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local PartyCore = require(ServerScriptService.Server.Services.PartyService.PartyCore)
local SocialSchemas = require(ServerScriptService.Server.Services.PartyService.SocialKit.SocialSchemas)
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

local function setup(overrides: { [string]: any }?, deps: { [string]: any }?): Setup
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
		InvitePrivacy = if deps then deps.InvitePrivacy else nil, -- (2026-11-08, PartyUI D18)
		AreFriends = if deps then deps.AreFriends else nil,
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

	-- (2026-11-08, PartyUI round 2; reference/party_ui/build/r2/CONTRACT.md) D18: the target's Settings.PartyInvites
	t.describe("invite privacy (D18)", function()
		local function withPrivacy(settings: { [number]: string }, friends: { [string]: boolean }?, overrides: { [string]: any }?)
			local asked: { string } = {}
			local s = setup(overrides, {
				InvitePrivacy = function(userId: number): string?
					return settings[userId]
				end,
				AreFriends = function(a: number, b: number): boolean
					local key = tostring(a) .. ":" .. tostring(b)
					table.insert(asked, key)
					return friends ~= nil and friends[key] == true
				end,
			})
			return s, asked
		end

		t.it("Everyone, or no setting at all, lets anyone invite and asks about no friendship", function()
			local s, asked = withPrivacy({ [2] = "Everyone" })
			local p1 = s.Players.Find(1) :: Player
			t.expect((s.Core:Invite(p1, 2))).toBe(true)
			t.expect((s.Core:Invite(p1, 3))).toBe(true)
			t.expect(#asked).toBe(0)
		end)

		t.it("Nobody refuses everyone (TargetPrivate, Info) and leaves nothing behind", function()
			local s, asked = withPrivacy({ [2] = "Nobody" }, { ["1:2"] = true })
			local p1 = s.Players.Find(1) :: Player
			local ok, reason = s.Core:HandleAction(p1, { Action = "Invite", TargetUserId = 2 })
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("TargetPrivate")
			t.expect(#asked).toBe(0)
			t.expect(s.Core:CountParties()).toBe(0)
			t.expect(#s.Core:GetPendingInvites(2)).toBe(0)
			local report = s.Recorder.LastReport() :: any
			t.expect(report.Category).toBe("Party.Rejected")
			t.expect(report.Severity).toBe("Info")
			local update = s.Recorder.Last(1)
			t.expect(update.Rejected.Reason).toBe("TargetPrivate")
			t.expect(update.Rejected.TargetUserId).toBe(2)
		end)

		t.it("Friends lets a friend invite and refuses anyone else (TargetFriendsOnly, Info)", function()
			local s, asked = withPrivacy({ [3] = "Friends" }, { ["1:3"] = true })
			t.expect((s.Core:Invite(s.Players.Find(1) :: Player, 3))).toBe(true)
			t.expect(asked).toEqual({ "1:3" })
			local ok, reason = s.Core:HandleAction(s.Players.Find(2) :: Player, { Action = "Invite", TargetUserId = 3 })
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("TargetFriendsOnly")
			t.expect((s.Recorder.LastReport() :: any).Severity).toBe("Info")
			t.expect(s.Core:GetPartyIdOf(2)).toBeNil()
		end)

		t.it("Friends with no way to check friendship refuses", function()
			local s = setup(nil, {
				InvitePrivacy = function(): string?
					return "Friends"
				end,
			})
			local ok, reason = s.Core:Invite(s.Players.Find(1) :: Player, 2)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("TargetFriendsOnly")
		end)

		t.it("the switch off ignores every setting", function()
			local s, asked = withPrivacy({ [2] = "Nobody", [3] = "Friends" }, nil, { InvitePrivacy = false })
			local p1 = s.Players.Find(1) :: Player
			t.expect((s.Core:Invite(p1, 2))).toBe(true)
			t.expect((s.Core:Invite(p1, 3))).toBe(true)
			t.expect(#asked).toBe(0)
		end)

		t.it("a player who leaves during the friendship check gets no invite and no party", function()
			local s: Setup
			s = setup(nil, {
				InvitePrivacy = function(): string?
					return "Friends"
				end,
				AreFriends = function(): boolean
					s.Players.Remove(2)
					return true
				end,
			})
			local ok, reason = s.Core:Invite(s.Players.Find(1) :: Player, 2)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("TargetNotFound")
			t.expect(s.Core:CountParties()).toBe(0)

			local gone: Setup
			gone = setup(nil, {
				InvitePrivacy = function(): string?
					return "Friends"
				end,
				AreFriends = function(): boolean
					gone.Players.Remove(1)
					return true
				end,
			})
			local p1 = gone.Players.Find(1) :: Player
			local ok2, why = gone.Core:Invite(p1, 2)
			t.expect(ok2).toBe(false)
			t.expect(why).toBe("TargetNotFound")
			t.expect(gone.Core:CountParties()).toBe(0)
		end)

		t.it("friendsCache asks once per pair per ttl, whichever asks; a failure is not friends and is not kept", function()
			local clock = SocialFakes.clock()
			local calls, failing = 0, false
			local cache = PartyCore.friendsCache(function(a: number, b: number): boolean
				calls += 1
				if failing then
					error("the web is down", 0)
				end
				return a + b <= 5
			end, clock.Now, 300)
			t.expect(cache.Ask(1, 2)).toBe(true)
			t.expect(cache.Ask(2, 1)).toBe(true)
			t.expect(calls).toBe(1)
			clock.Advance(299)
			t.expect(cache.Ask(1, 2)).toBe(true)
			t.expect(calls).toBe(1)
			clock.Advance(1)
			t.expect(cache.Ask(1, 2)).toBe(true)
			t.expect(calls).toBe(2)
			t.expect(cache.Ask(3, 4)).toBe(false)
			t.expect(calls).toBe(3)
			t.expect(cache.Ask(4, 3)).toBe(false)
			t.expect(calls).toBe(3)

			failing = true
			t.expect(cache.Ask(1, 4)).toBe(false)
			t.expect(calls).toBe(4)
			failing = false
			t.expect(cache.Ask(1, 4)).toBe(true)
			t.expect(calls).toBe(5)

			cache.Forget(2)
			t.expect(cache.Ask(1, 2)).toBe(true)
			t.expect(calls).toBe(6)
			t.expect(cache.Ask(1, 4)).toBe(true)
			t.expect(calls).toBe(6)
		end)
	end)

	-- D19: a friend who follows your Roblox invite lands in your party
	t.describe("Roblox invites (D19)", function()
		t.it("the schema and the action list know GameInvite", function()
			t.expect((SocialSchemas.PartyAction({ Action = "GameInvite", TargetUserId = 77 }))).toBe(true)
			t.expect((SocialSchemas.PartyAction({ Action = "GameInvite", TargetUserId = 1.5 }))).toBe(false)
		end)

		t.it("GameInvite remembers the friend, creates nothing and resyncs nobody", function()
			local s = setup()
			local p1 = s.Players.Find(1) :: Player
			local before = s.Recorder.Count(1)
			t.expect((s.Core:HandleAction(p1, { Action = "GameInvite", TargetUserId = 77 }))).toBe(true)
			t.expect(s.Core:CountParties()).toBe(0)
			t.expect(s.Recorder.Count(1)).toBe(before)
			t.expect(s.Recorder.ReportCount()).toBe(0)
		end)

		t.it("GameInvite refuses bad targets", function()
			local s = setup()
			local p1 = s.Players.Find(1) :: Player
			local ok, reason = s.Core:HandleAction(p1, { Action = "GameInvite" })
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("InvalidTarget")
			ok, reason = s.Core:HandleAction(p1, { Action = "GameInvite", TargetUserId = 1 })
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("TargetIsSelf")
			ok, reason = s.Core:HandleAction(p1, { Action = "GameInvite", TargetUserId = 1.5 })
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("InvalidTarget")
		end)

		t.it("a friend arriving from a solo inviter makes a party the inviter leads", function()
			local s = setup()
			local p1 = s.Players.Find(1) :: Player
			s.Core:GameInvite(p1, 7)
			local friend = s.Players.Add(7)
			t.expect((s.Core:JoinFromGameInvite(friend, 1))).toBe(true)
			t.expect(s.Core:IsLeader(p1)).toBe(true)
			t.expect(memberIds(s.Core, p1)).toEqual({ 1, 7 })
			t.expect(s.Recorder.Last(7).LeaderUserId).toBe(1)
			t.expect(s.Recorder.Last(1).Members[2].UserId).toBe(7)
		end)

		t.it("joins the inviter's party and uses the record up", function()
			local s = setup()
			party(s, 2)
			local p2 = s.Players.Find(2) :: Player
			s.Core:GameInvite(p2, 7)
			local friend = s.Players.Add(7)
			t.expect((s.Core:JoinFromGameInvite(friend, 2))).toBe(true)
			t.expect(memberIds(s.Core, p2)).toEqual({ 1, 2, 7 })
			s.Core:Leave(friend)
			local ok, reason = s.Core:JoinFromGameInvite(friend, 2)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NoInvite")
		end)

		t.it("a member's invite needs MembersCanInvite", function()
			local s = setup({ MembersCanInvite = false })
			party(s, 2)
			s.Core:GameInvite(s.Players.Find(2) :: Player, 7)
			local ok, reason = s.Core:JoinFromGameInvite(s.Players.Add(7), 2)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NoInvite")
		end)

		t.it("refuses with no live record: none, expired, the inviter gone, bad ids", function()
			local s = setup()
			local p1 = s.Players.Find(1) :: Player
			local friend = s.Players.Add(7)
			local ok, reason = s.Core:JoinFromGameInvite(friend, 1)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NoInvite")
			s.Core:GameInvite(p1, 7)
			s.Clock.Advance(s.Config.GameInviteTtl)
			ok, reason = s.Core:JoinFromGameInvite(friend, 1)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NoInvite")
			s.Core:GameInvite(p1, 7)
			s.Players.Remove(1)
			ok, reason = s.Core:JoinFromGameInvite(friend, 1)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NoInvite")
			for _, inviter in { 7, 0 / 0, 0 } :: { any } do
				ok, reason = s.Core:JoinFromGameInvite(friend, inviter)
				t.expect(ok).toBe(false)
				t.expect(reason).toBe("NoInvite")
			end
			t.expect(s.Core:CountParties()).toBe(0)
		end)

		t.it("Sweep drops expired records", function()
			local s = setup({ GameInviteTtl = 10 })
			local p1 = s.Players.Find(1) :: Player
			s.Core:GameInvite(p1, 7)
			s.Clock.Advance(5)
			s.Core:GameInvite(p1, 8)
			s.Clock.Advance(5)
			s.Core:Sweep()
			local records = (s.Core :: any)._gameInvites[1]
			t.expect(#records).toBe(1)
			t.expect(records[1].ToUserId).toBe(8)
			s.Clock.Advance(5)
			s.Core:Sweep()
			t.expect((s.Core :: any)._gameInvites[1]).toBeNil()
		end)

		t.it("keeps at most MaxGameInvites per inviter, oldest out; a repeat renews", function()
			local s = setup({ MaxGameInvites = 2 })
			local p1 = s.Players.Find(1) :: Player
			s.Core:GameInvite(p1, 7)
			s.Clock.Advance(1)
			s.Core:GameInvite(p1, 8)
			s.Clock.Advance(1)
			s.Core:GameInvite(p1, 7)
			s.Clock.Advance(1)
			s.Core:GameInvite(p1, 9)
			t.expect(#(s.Core :: any)._gameInvites[1]).toBe(2)
			local ok, reason = s.Core:JoinFromGameInvite(s.Players.Add(8), 1)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NoInvite")
			t.expect((s.Core:JoinFromGameInvite(s.Players.Add(7), 1))).toBe(true)
		end)

		t.it("refuses a full party and a player already in one, keeping the record", function()
			local s = setup({ MaxSize = 2 })
			party(s, 2)
			local p1 = s.Players.Find(1) :: Player
			s.Core:GameInvite(p1, 7)
			local friend = s.Players.Add(7)
			local ok, reason = s.Core:JoinFromGameInvite(friend, 1)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("PartyFull")
			s.Core:Leave(s.Players.Find(2) :: Player)
			t.expect((s.Core:JoinFromGameInvite(friend, 1))).toBe(true)

			local s2 = setup()
			local q1, q3 = s2.Players.Find(1) :: Player, s2.Players.Find(3) :: Player
			s2.Core:GameInvite(q1, 3)
			s2.Core:Create(q3)
			local ok2, why = s2.Core:JoinFromGameInvite(q3, 1)
			t.expect(ok2).toBe(false)
			t.expect(why).toBe("AlreadyInParty")
		end)

		t.it("the arriving player's Nobody refuses a Roblox invite (TargetPrivate)", function()
			local s = setup(nil, {
				InvitePrivacy = function(userId: number): string?
					return if userId == 7 then "Nobody" else nil
				end,
			})
			s.Core:GameInvite(s.Players.Find(1) :: Player, 7)
			local ok, reason = s.Core:JoinFromGameInvite(s.Players.Add(7), 1)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("TargetPrivate")
			t.expect(s.Core:CountParties()).toBe(0)
			t.expect(s.Core:GetPartyIdOf(7)).toBeNil()
		end)

		t.it("the arriving player's Friends lets a friend in and refuses a stranger (TargetFriendsOnly)", function()
			local asked: { string } = {}
			local s = setup(nil, {
				InvitePrivacy = function(userId: number): string?
					return if userId == 7 then "Friends" else nil
				end,
				AreFriends = function(a: number, b: number): boolean
					table.insert(asked, tostring(a) .. ":" .. tostring(b))
					return a == 1
				end,
			})
			local friend = s.Players.Add(7)
			s.Core:GameInvite(s.Players.Find(2) :: Player, 7)
			local ok, reason = s.Core:JoinFromGameInvite(friend, 2)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("TargetFriendsOnly")
			t.expect(s.Core:CountParties()).toBe(0)
			local p1 = s.Players.Find(1) :: Player
			s.Core:GameInvite(p1, 7)
			t.expect((s.Core:JoinFromGameInvite(friend, 1))).toBe(true)
			t.expect(asked).toEqual({ "2:7", "1:7" })
			t.expect(memberIds(s.Core, p1)).toEqual({ 1, 7 })
		end)

		t.it("a privacy refusal keeps the record and the switch off ignores the setting", function()
			local privacy = "Nobody"
			local s = setup(nil, {
				InvitePrivacy = function(): string?
					return privacy
				end,
			})
			local friend = s.Players.Add(7)
			s.Core:GameInvite(s.Players.Find(1) :: Player, 7)
			t.expect((s.Core:JoinFromGameInvite(friend, 1))).toBe(false)
			privacy = "Everyone"
			t.expect((s.Core:JoinFromGameInvite(friend, 1))).toBe(true)

			local off = setup({ InvitePrivacy = false }, {
				InvitePrivacy = function(): string?
					return "Nobody"
				end,
			})
			off.Core:GameInvite(off.Players.Find(1) :: Player, 7)
			t.expect((off.Core:JoinFromGameInvite(off.Players.Add(7), 1))).toBe(true)
		end)

		t.it("nobody is seated when a player leaves during the friendship check", function()
			local friendLeaves: Setup
			friendLeaves = setup(nil, {
				InvitePrivacy = function(): string?
					return "Friends"
				end,
				AreFriends = function(): boolean
					friendLeaves.Players.Remove(7)
					return true
				end,
			})
			friendLeaves.Core:GameInvite(friendLeaves.Players.Find(1) :: Player, 7)
			local ok, reason = friendLeaves.Core:JoinFromGameInvite(friendLeaves.Players.Add(7), 1)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("TargetNotFound")
			t.expect(friendLeaves.Core:CountParties()).toBe(0)

			local inviterLeaves: Setup
			inviterLeaves = setup(nil, {
				InvitePrivacy = function(): string?
					return "Friends"
				end,
				AreFriends = function(): boolean
					inviterLeaves.Players.Remove(1)
					return true
				end,
			})
			inviterLeaves.Core:GameInvite(inviterLeaves.Players.Find(1) :: Player, 7)
			local ok2, why = inviterLeaves.Core:JoinFromGameInvite(inviterLeaves.Players.Add(7), 1)
			t.expect(ok2).toBe(false)
			t.expect(why).toBe("TargetNotFound")
			t.expect(inviterLeaves.Core:CountParties()).toBe(0)
		end)

		t.it("a record that expires during the friendship check seats nobody", function()
			local s: Setup
			s = setup({ GameInviteTtl = 10 }, {
				InvitePrivacy = function(): string?
					return "Friends"
				end,
				AreFriends = function(): boolean
					s.Clock.Advance(11)
					return true
				end,
			})
			s.Core:GameInvite(s.Players.Find(1) :: Player, 7)
			local ok, reason = s.Core:JoinFromGameInvite(s.Players.Add(7), 1)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NoInvite")
			t.expect(s.Core:CountParties()).toBe(0)
		end)

		t.it("GameInviteTtl 0 switches it off", function()
			local s = setup({ GameInviteTtl = 0 })
			local p1 = s.Players.Find(1) :: Player
			t.expect((s.Core:GameInvite(p1, 7))).toBe(true)
			local ok, reason = s.Core:JoinFromGameInvite(s.Players.Add(7), 1)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NoInvite")
		end)
	end)

	-- D9: the party comes back together after a match
	t.describe("back from a match (D9)", function()
		t.it("the first one back starts the party and leads it", function()
			local s = setup()
			local p2 = s.Players.Find(2) :: Player
			t.expect((s.Core:Rejoin(p2, "T1", 1))).toBe(true)
			t.expect(s.Core:IsLeader(p2)).toBe(true)
			t.expect(s.Core:GetTripPartyId("T1")).toBe(s.Core:GetPartyIdOf(2))
			t.expect(s.Recorder.Last(2).PartyId).toBe(s.Core:GetPartyIdOf(2))
			t.expect(#s.Changed).toBe(1)
		end)

		t.it("everyone back joins that party and the recorded leader leads once back", function()
			local s = setup()
			local p1, p2, p3 = s.Players.Find(1) :: Player, s.Players.Find(2) :: Player, s.Players.Find(3) :: Player
			s.Core:Rejoin(p2, "T1", 1)
			t.expect((s.Core:Rejoin(p3, "T1", 1))).toBe(true)
			t.expect(s.Core:IsLeader(p2)).toBe(true)
			t.expect((s.Core:Rejoin(p1, "T1", 1))).toBe(true)
			t.expect(memberIds(s.Core, p1)).toEqual({ 2, 3, 1 })
			t.expect(s.Core:IsLeader(p1)).toBe(true)
			t.expect(s.Recorder.Last(2).LeaderUserId).toBe(1)
			t.expect(s.Recorder.Last(1).LeaderUserId).toBe(1)
		end)

		t.it("a leader already back keeps leading as members return", function()
			local s = setup()
			local p1, p2 = s.Players.Find(1) :: Player, s.Players.Find(2) :: Player
			s.Core:Rejoin(p1, "T1", 1)
			s.Core:Rejoin(p2, "T1", 1)
			t.expect(s.Core:IsLeader(p1)).toBe(true)
			t.expect(memberIds(s.Core, p2)).toEqual({ 1, 2 })
		end)

		t.it("two trips make two parties", function()
			local s = setup()
			s.Core:Rejoin(s.Players.Find(1) :: Player, "T1", 1)
			s.Core:Rejoin(s.Players.Find(3) :: Player, "T2", 3)
			t.expect(s.Core:CountParties()).toBe(2)
			t.expect(s.Core:GetTripPartyId("T1")).never.toBe(s.Core:GetTripPartyId("T2"))
		end)

		t.it("refuses a player already in a party", function()
			local s = setup()
			local p1 = s.Players.Find(1) :: Player
			s.Core:Create(p1)
			local ok, reason = s.Core:Rejoin(p1, "T1", 1)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("AlreadyInParty")
			t.expect(s.Core:GetTripPartyId("T1")).toBeNil()
		end)

		t.it("refuses when the party is full", function()
			local s = setup({ MaxSize = 2 })
			s.Core:Rejoin(s.Players.Find(1) :: Player, "T1", 1)
			s.Core:Rejoin(s.Players.Find(2) :: Player, "T1", 1)
			local ok, reason = s.Core:Rejoin(s.Players.Find(3) :: Player, "T1", 1)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("PartyFull")
		end)

		t.it("the mapping goes when the party disbands, and a late arrival starts it over", function()
			local s = setup()
			local p1, p2 = s.Players.Find(1) :: Player, s.Players.Find(2) :: Player
			s.Core:Rejoin(p1, "T1", 1)
			local first = s.Core:GetTripPartyId("T1")
			t.expect(first).never.toBeNil()
			s.Core:Leave(p1)
			t.expect(s.Core:GetTripPartyId("T1")).toBeNil()
			t.expect((s.Core:Rejoin(p2, "T1", 1))).toBe(true)
			t.expect(s.Core:GetTripPartyId("T1")).never.toBe(first)
			t.expect(s.Core:IsLeader(p2)).toBe(true)
		end)

		t.it("refuses a malformed trip id or leader", function()
			local s = setup()
			local p1 = s.Players.Find(1) :: Player
			local ok, reason = s.Core:Rejoin(p1, "bad id!", 1)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("InvalidPayload")
			ok, reason = s.Core:Rejoin(p1, "T1", 0)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("InvalidPayload")
			t.expect(s.Core:CountParties()).toBe(0)
		end)

		t.it("a kicked member can't get back in by replaying the trip", function()
			local s = setup()
			local p1, p2 = s.Players.Find(1) :: Player, s.Players.Find(2) :: Player
			s.Core:Rejoin(p1, "T1", 1)
			s.Core:Rejoin(p2, "T1", 1)
			t.expect((s.Core:Kick(p1, 2))).toBe(true)
			local ok, reason = s.Core:Rejoin(p2, "T1", 1)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("AlreadySeated")
			t.expect(memberIds(s.Core, p1)).toEqual({ 1 })
			t.expect(s.Core:GetPartyIdOf(2)).toBeNil()
		end)

		t.it("a recorded leader who left can't retake the lead by replaying the trip", function()
			local s = setup()
			local p1, p2, p3 = s.Players.Find(1) :: Player, s.Players.Find(2) :: Player, s.Players.Find(3) :: Player
			s.Core:Rejoin(p1, "T1", 1)
			s.Core:Rejoin(p2, "T1", 1)
			s.Core:Rejoin(p3, "T1", 1)
			s.Core:Promote(p1, 2)
			s.Core:Leave(p1)
			t.expect(s.Core:IsLeader(p2)).toBe(true)
			local ok, reason = s.Core:Rejoin(p1, "T1", 1)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("AlreadySeated")
			t.expect(s.Core:IsLeader(p2)).toBe(true)
			t.expect(memberIds(s.Core, p2)).toEqual({ 2, 3 })
		end)

		t.it("the first one back is seated too", function()
			local s = setup()
			local p1, p2 = s.Players.Find(1) :: Player, s.Players.Find(2) :: Player
			s.Core:Rejoin(p2, "T1", 1)
			s.Core:Rejoin(p1, "T1", 1)
			t.expect((s.Core:Kick(p1, 2))).toBe(true)
			local ok, reason = s.Core:Rejoin(p2, "T1", 1)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("AlreadySeated")
		end)

		t.it("the seated set dies with the party", function()
			local s = setup()
			local p1 = s.Players.Find(1) :: Player
			s.Core:Rejoin(p1, "T1", 1)
			s.Core:Leave(p1)
			t.expect(s.Core:CountParties()).toBe(0)
			t.expect((s.Core:Rejoin(p1, "T1", 1))).toBe(true)
			t.expect(s.Core:IsLeader(p1)).toBe(true)
		end)

		t.it("a seat refused because the party was full can be taken later", function()
			local s = setup({ MaxSize = 2 })
			s.Core:Rejoin(s.Players.Find(1) :: Player, "T1", 1)
			local p2, p3 = s.Players.Find(2) :: Player, s.Players.Find(3) :: Player
			s.Core:Rejoin(p2, "T1", 1)
			local ok, reason = s.Core:Rejoin(p3, "T1", 1)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("PartyFull")
			s.Core:Leave(p2)
			t.expect((s.Core:Rejoin(p3, "T1", 1))).toBe(true)
		end)
	end)

	-- D19 + D9: what a joining player came with (Player:GetJoinData())
	t.describe("Arrive", function()
		local TRIP = { Id = "T1", Leader = 1, Members = { 1, 2, 3 }, At = 1 }

		local function returnData(id: string): any
			return { TeleportData = { Kind = "Return", Reason = "MatchEnded", Party = { Id = id } } }
		end

		local function arrivalOptions(s: Setup, trips: { [string]: any }): any
			return {
				DecodeJson = function(text: string): any
					return HttpService:JSONDecode(text)
				end,
				ReadTrip = function(id: string): any
					return trips[id]
				end,
				Wait = function(seconds: number)
					s.Clock.Advance(seconds)
				end,
			}
		end

		t.it("LaunchData seats a friend in the inviter's party", function()
			local s = setup()
			local p1 = s.Players.Find(1) :: Player
			s.Core:GameInvite(p1, 7)
			local friend = s.Players.Add(7)
			local seated, reason = s.Core:Arrive(friend, { LaunchData = '{"PartyFrom":1}' }, arrivalOptions(s, {}))
			t.expect(seated).toBe("GameInvite")
			t.expect(reason).toBeNil()
			t.expect(memberIds(s.Core, p1)).toEqual({ 1, 7 })
		end)

		t.it("LaunchData that isn't ours seats nobody", function()
			local s = setup()
			s.Core:GameInvite(s.Players.Find(1) :: Player, 7)
			local friend = s.Players.Add(7)
			for _, launchData in
				{ "", "not json", "[1,2]", '{"PartyFrom":"1"}', '{"PartyFrom":1.5}', '{"PartyFrom":0}', '{"Other":1}', string.rep("x", 300), 5, true } :: { any }
			do
				local seated = s.Core:Arrive(friend, { LaunchData = launchData }, arrivalOptions(s, {}))
				t.expect(seated).toBeNil()
			end
			t.expect(s.Core:GetPartyIdOf(7)).toBeNil()
		end)

		t.it("a stale invite link seats nobody and says why", function()
			local s = setup()
			local friend = s.Players.Add(7)
			local seated, reason = s.Core:Arrive(friend, { LaunchData = '{"PartyFrom":1}' }, arrivalOptions(s, {}))
			t.expect(seated).toBeNil()
			t.expect(reason).toBe("NoInvite")
		end)

		t.it("GameInviteTtl 0: LaunchData is not looked at", function()
			local s = setup({ GameInviteTtl = 0 })
			local friend = s.Players.Add(7)
			local seated, reason = s.Core:Arrive(friend, { LaunchData = '{"PartyFrom":1}' }, arrivalOptions(s, {}))
			t.expect(seated).toBeNil()
			t.expect(reason).toBeNil()
		end)

		t.it("a trip's leader re-forms the party at once", function()
			local s = setup()
			local p1 = s.Players.Find(1) :: Player
			local opts = arrivalOptions(s, { T1 = TRIP })
			local waits = 0
			opts.Wait = function()
				waits += 1
			end
			local seated = s.Core:Arrive(p1, returnData("T1"), opts)
			t.expect(seated).toBe("Rejoin")
			t.expect(waits).toBe(0)
			t.expect(s.Core:IsLeader(p1)).toBe(true)
			t.expect(s.Core:GetTripPartyId("T1")).toBe(s.Core:GetPartyIdOf(1))
		end)

		t.it("a member waits for the leader's party, then joins it", function()
			local s = setup()
			local p1, p2 = s.Players.Find(1) :: Player, s.Players.Find(2) :: Player
			local opts = arrivalOptions(s, { T1 = TRIP })
			local waits = 0
			opts.Wait = function(seconds: number)
				waits += 1
				s.Clock.Advance(seconds)
				if waits == 3 then
					s.Core:Rejoin(p1, "T1", 1)
				end
			end
			local seated = s.Core:Arrive(p2, returnData("T1"), opts)
			t.expect(seated).toBe("Rejoin")
			t.expect(waits).toBe(3)
			t.expect(memberIds(s.Core, p2)).toEqual({ 1, 2 })
			t.expect(s.Core:IsLeader(p1)).toBe(true)
		end)

		t.it("a member whose leader doesn't come starts the party after RejoinWait", function()
			local s = setup({ RejoinWait = 2 })
			local p2 = s.Players.Find(2) :: Player
			local start = s.Clock.Now()
			local seated = s.Core:Arrive(p2, returnData("T1"), arrivalOptions(s, { T1 = TRIP }))
			t.expect(seated).toBe("Rejoin")
			t.expect(s.Core:IsLeader(p2)).toBe(true)
			t.expect(s.Clock.Now() - start).toBeCloseTo(2, 0.11)
		end)

		t.it("refuses strangers, unknown trips and anything that isn't a trip back", function()
			local s = setup()
			local p4 = s.Players.Find(4) :: Player
			local opts = arrivalOptions(s, { T1 = TRIP })
			local seated, reason = s.Core:Arrive(p4, returnData("T1"), opts)
			t.expect(seated).toBeNil()
			t.expect(reason).toBe("NoTrip")
			seated, reason = s.Core:Arrive(p4, returnData("T2"), opts)
			t.expect(seated).toBeNil()
			t.expect(reason).toBe("NoTrip")
			for _, data in
				{
					{ Kind = "Match", Party = { Id = "T1" } },
					{ Kind = "Return" },
					{ Kind = "Return", Party = "T1" },
					{ Kind = "Return", Party = { Id = "bad id!" } },
					"Return",
					false,
				} :: { any }
			do
				seated, reason = s.Core:Arrive(p4, { TeleportData = data }, opts)
				t.expect(seated).toBeNil()
				t.expect(reason).toBeNil()
			end
			t.expect(s.Core:CountParties()).toBe(0)
		end)

		t.it("no trip reader (Studio) or the switch off does nothing", function()
			local s = setup()
			local opts = arrivalOptions(s, { T1 = TRIP })
			opts.ReadTrip = nil
			t.expect((s.Core:Arrive(s.Players.Find(1) :: Player, returnData("T1"), opts))).toBeNil()
			local s2 = setup({ KeepAfterMatch = false })
			t.expect((s2.Core:Arrive(s2.Players.Find(1) :: Player, returnData("T1"), arrivalOptions(s2, { T1 = TRIP })))).toBeNil()
			t.expect(s.Core:CountParties() + s2.Core:CountParties()).toBe(0)
		end)

		t.it("a player who left during the wait is not seated", function()
			local s = setup()
			local p2 = s.Players.Find(2) :: Player
			local opts = arrivalOptions(s, { T1 = TRIP })
			opts.Wait = function(seconds: number)
				s.Clock.Advance(seconds)
				s.Players.Remove(2)
			end
			local seated, reason = s.Core:Arrive(p2, returnData("T1"), opts)
			t.expect(seated).toBeNil()
			t.expect(reason).toBe("Left")
			t.expect(s.Core:CountParties()).toBe(0)
		end)

		t.it("a kicked member replaying the trip is refused and the party is untouched", function()
			local s = setup()
			local p1, p2 = s.Players.Find(1) :: Player, s.Players.Find(2) :: Player
			local opts = arrivalOptions(s, { T1 = TRIP })
			s.Core:Arrive(p1, returnData("T1"), opts)
			t.expect((s.Core:Arrive(p2, returnData("T1"), opts))).toBe("Rejoin")
			s.Core:Kick(p1, 2)
			local seated, reason = s.Core:Arrive(p2, returnData("T1"), opts)
			t.expect(seated).toBeNil()
			t.expect(reason).toBe("AlreadySeated")
			t.expect(memberIds(s.Core, p1)).toEqual({ 1 })
		end)

		t.it("a refused LaunchData falls through to the trip back", function()
			local s = setup()
			local p1 = s.Players.Find(1) :: Player
			local seated, reason = s.Core:Arrive(p1, {
				LaunchData = '{"PartyFrom":3}',
				TeleportData = { Kind = "Return", Party = { Id = "T1" } },
			}, arrivalOptions(s, { T1 = TRIP }))
			t.expect(seated).toBe("Rejoin")
			t.expect(reason).toBeNil()
			t.expect(s.Core:IsLeader(p1)).toBe(true)
		end)

		t.it("a refused LaunchData with no trip says why the invite failed", function()
			local s = setup()
			local p2 = s.Players.Find(2) :: Player
			local seated, reason = s.Core:Arrive(p2, {
				LaunchData = '{"PartyFrom":3}',
				TeleportData = { Kind = "Match" },
			}, arrivalOptions(s, {}))
			t.expect(seated).toBeNil()
			t.expect(reason).toBe("NoInvite")
		end)

		t.it("a friend's privacy is judged once their profile is in", function()
			local settings: { [number]: string } = {}
			local s = setup(nil, {
				InvitePrivacy = function(userId: number): string?
					return settings[userId]
				end,
			})
			s.Core:GameInvite(s.Players.Find(1) :: Player, 7)
			local friend = s.Players.Add(7)
			local opts = arrivalOptions(s, {})
			local waited: { Player } = {}
			opts.WaitForProfile = function(who: Player)
				table.insert(waited, who)
				settings[7] = "Nobody"
			end
			local seated, reason = s.Core:Arrive(friend, { LaunchData = '{"PartyFrom":1}' }, opts)
			t.expect(#waited).toBe(1)
			t.expect(waited[1]).toBe(friend)
			t.expect(seated).toBeNil()
			t.expect(reason).toBe("TargetPrivate")
			t.expect(s.Core:CountParties()).toBe(0)
		end)

		t.it("waits for no profile without an invite or with privacy off", function()
			local s = setup()
			local opts = arrivalOptions(s, { T1 = TRIP })
			local waited = 0
			opts.WaitForProfile = function()
				waited += 1
			end
			s.Core:Arrive(s.Players.Find(1) :: Player, returnData("T1"), opts)
			s.Core:Arrive(s.Players.Find(4) :: Player, { LaunchData = "not json" }, opts)
			t.expect(waited).toBe(0)

			local off = setup({ InvitePrivacy = false })
			off.Core:GameInvite(off.Players.Find(1) :: Player, 7)
			local friend = off.Players.Add(7)
			local offOpts = arrivalOptions(off, {})
			offOpts.WaitForProfile = function()
				waited += 1
			end
			t.expect((off.Core:Arrive(friend, { LaunchData = '{"PartyFrom":1}' }, offOpts))).toBe("GameInvite")
			t.expect(waited).toBe(0)
		end)

		t.it("a friend who left during the profile wait is not seated", function()
			local s = setup()
			s.Core:GameInvite(s.Players.Find(1) :: Player, 7)
			local friend = s.Players.Add(7)
			local opts = arrivalOptions(s, {})
			opts.WaitForProfile = function()
				s.Players.Remove(7)
			end
			local seated, reason = s.Core:Arrive(friend, { LaunchData = '{"PartyFrom":1}' }, opts)
			t.expect(seated).toBeNil()
			t.expect(reason).toBe("NoInvite")
			t.expect(s.Core:CountParties()).toBe(0)
		end)

		t.it("ignores join data that isn't a table", function()
			local s = setup()
			for _, joinData in { "text", 5, true } :: { any } do
				t.expect((s.Core:Arrive(s.Players.Find(1) :: Player, joinData, arrivalOptions(s, {})))).toBeNil()
			end
			t.expect((s.Core:Arrive(s.Players.Find(1) :: Player, nil, arrivalOptions(s, {})))).toBeNil()
		end)
	end)
end
