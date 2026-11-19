--!strict
-- Audit/Server (2026-11-13) Lows, characters + social (draft L6):
--   server_match#24 the yielding calls use their current names: FriendLinks.robloxCheck asks Player:IsFriendsWithAsync; no old
--     call is left in CharacterService, PartyService or FriendLinks (read from Source: a plugin / command-bar context only).
--   server_match#52 PartyCore: the invite cooldown also holds per party and target and a decline starts it; an unloaded
--     profile (PartyCore.PrivacyNotLoaded) refuses invites (TargetLoading, fail closed); a player who leaves drops off the
--     inviting party's SentInvites at once. PartyTrips tries a failed store call 3 times.
-- Not pinned (Edit mode cannot run it): PartyService's profile reader (needs DataService and a real Player). Left out by the
-- audit-server review: CharacterService's per-load spawn token (server_match#50: overlapping loads need a live check).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Services = ServerScriptService.Server.Services
local FriendLinks = require(Services.RotationService.FriendLinks)
local PartyCore = require(Services.PartyService.PartyCore)
local PartyTrips = require(Services.PartyService.SocialKit.PartyTrips)
local MockMemoryStore = require(Services.PartyService.SocialKit.MockMemoryStore)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Parent.Parent.Social.Fakes.SocialFakes)

type Setup = {
	Core: PartyCore.PartyCore,
	Players: SocialFakes.PlayerDirectory,
	Clock: SocialFakes.Clock,
	Recorder: SocialFakes.Recorder,
}

local TRIP = { Id = "P1", Leader = 7, Members = { 7, 8 }, MatchId = "M1", At = 1234.5 }

-- A PartyCore on fakes (players 1..6, privacy on, members may invite) with an optional privacy reader.
local function setup(overrides: { [string]: any }?, privacy: ((userId: number) -> string?)?): Setup
	local config = table.clone(QueueConfig.Party) :: any
	config.InvitePrivacy = true
	config.MembersCanInvite = true
	if overrides then
		for key, value in overrides do
			config[key] = value
		end
	end
	local players = SocialFakes.players()
	local clock = SocialFakes.clock()
	local recorder = SocialFakes.recorder()
	local core = PartyCore.new({
		Config = config,
		Now = clock.Now,
		FindPlayer = players.Find,
		Publish = recorder.Publish,
		Report = recorder.Report,
		InvitePrivacy = privacy,
	})
	for userId = 1, 6 do
		players.Add(userId)
	end
	return { Core = core, Players = players, Clock = clock, Recorder = recorder }
end

-- Players 1 (leading) and 2 in one party.
local function pairParty(s: Setup): (Player, Player)
	local p1, p2 = s.Players.Find(1) :: Player, s.Players.Find(2) :: Player
	assert(s.Core:Invite(p1, 2))
	s.Clock.Advance(0.01)
	assert(s.Core:Accept(p2, nil, 1))
	return p1, p2
end

local function sourceOf(instance: Instance): string?
	local ok, source = pcall(function(): any
		return (instance :: any).Source
	end)
	return if ok and type(source) == "string" then source else nil
end

-- PartyTrips logs every failed try: muted while a test makes the store fail.
local function quietly(body: () -> ())
	Log.SetTagLevel("PartyTrips", "Off")
	local ok, problem = pcall(body)
	Log.SetTagLevel("PartyTrips", nil)
	if not ok then
		error(problem, 0)
	end
end

return function(t: TestKit.Context)
	t.describe("server_match#24 the yielding calls use their Async names", function()
		t.it("FriendLinks.robloxCheck asks Player:IsFriendsWithAsync, never the old name", function()
			local asyncOnly = {
				IsFriendsWithAsync = function(_self: any, userId: number): any
					return userId == 7
				end,
			}
			t.expect(FriendLinks.robloxCheck(asyncOnly, 7)).toBe(true)
			t.expect(FriendLinks.robloxCheck(asyncOnly, 8)).toBe(false)
			local oldOnly = {
				IsFriendsWith = function(): any
					return true
				end,
			}
			t.expect(FriendLinks.robloxCheck(oldOnly, 7)).toBeNil() -- the old name is never asked
		end)

		if sourceOf(Services.CharacterService) == nil then
			t.skip("reads Source: needs a plugin / command-bar context", function() end)
		else
			t.it("CharacterService, PartyService and FriendLinks call no old name", function()
				local scripts: { [string]: Instance } = {
					CharacterService = Services.CharacterService,
					PartyService = Services.PartyService,
					FriendLinks = Services.RotationService.FriendLinks,
				}
				local old: { string } = {}
				for name, instance in scripts do
					local source = sourceOf(instance) or ""
					if
						string.find(source, ":LoadCharacterWithHumanoidDescription(", 1, true) ~= nil
						or string.find(source, ":IsFriendsWith(", 1, true) ~= nil
					then
						table.insert(old, name)
					end
				end
				table.sort(old)
				t.expect(table.concat(old, ", ")).toBe("")
				local character = sourceOf(Services.CharacterService) or ""
				local party = sourceOf(Services.PartyService) or ""
				t.expect(string.find(character, ":LoadCharacterWithHumanoidDescriptionAsync(", 1, true)).never.toBeNil()
				t.expect(string.find(party, ":IsFriendsWithAsync(", 1, true)).never.toBeNil()
			end)
		end
	end)

	t.describe("server_match#52 party invites", function()
		t.it("another member of the inviting party cannot re-invite inside the cooldown; another party can", function()
			local s = setup({ InviteCooldown = 5 })
			local p1, p2 = pairParty(s)
			t.expect((s.Core:Invite(p1, 3))).toBe(true)
			local ok, reason = s.Core:Invite(p2, 3)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("InviteCooldown")
			t.expect((s.Core:Invite(s.Players.Find(4) :: Player, 3))).toBe(true)
			s.Clock.Advance(5.1)
			t.expect((s.Core:Invite(p2, 3))).toBe(true)
		end)

		t.it("a decline starts the cooldown for that party and player, whichever member asks next", function()
			local s = setup({ InviteCooldown = 5 })
			local p1, p2 = pairParty(s)
			local p3 = s.Players.Find(3) :: Player
			t.expect((s.Core:Invite(p1, 3))).toBe(true)
			s.Clock.Advance(4)
			t.expect((s.Core:Decline(p3, nil, 1))).toBe(true)
			s.Clock.Advance(2) -- 6 s after the invite, 2 s after the decline
			for _, inviter in { p1, p2 } do
				local ok, reason = s.Core:Invite(inviter, 3)
				t.expect(ok).toBe(false)
				t.expect(reason).toBe("InviteCooldown")
			end
			s.Clock.Advance(3.1) -- the decline's cooldown is over
			t.expect((s.Core:Invite(p2, 3))).toBe(true)
		end)

		t.it("an unloaded profile refuses invites (TargetLoading, Info) until it is in; no setting is still Everyone", function()
			local privacy: { [number]: string } = { [2] = PartyCore.PrivacyNotLoaded }
			local s = setup(nil, function(userId: number): string?
				return privacy[userId]
			end)
			local p1 = s.Players.Find(1) :: Player
			local ok, reason = s.Core:HandleAction(p1, { Action = "Invite", TargetUserId = 2 })
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("TargetLoading")
			t.expect(s.Core:CountParties()).toBe(0)
			t.expect(#s.Core:GetPendingInvites(2)).toBe(0)
			t.expect((s.Recorder.LastReport() :: any).Severity).toBe("Info")
			t.expect((s.Core:Invite(p1, 3))).toBe(true) -- no setting at all: Everyone, as before
			privacy[2] = "Everyone" -- the profile is in
			t.expect((s.Core:Invite(p1, 2))).toBe(true)
		end)

		t.it("a Roblox invite's friend whose profile is still not loaded is not seated (TargetLoading)", function()
			local s = setup(nil, function(userId: number): string?
				return if userId == 7 then PartyCore.PrivacyNotLoaded else nil
			end)
			s.Core:GameInvite(s.Players.Find(1) :: Player, 7)
			local joined, reason = s.Core:JoinFromGameInvite(s.Players.Add(7), 1)
			t.expect(joined).toBe(false)
			t.expect(reason).toBe("TargetLoading")
			t.expect(s.Core:CountParties()).toBe(0)
		end)

		t.it("a player who leaves drops off the inviting party's invite list at once", function()
			local s = setup()
			local p1 = s.Players.Find(1) :: Player
			t.expect((s.Core:Invite(p1, 3))).toBe(true)
			t.expect(#s.Recorder.Last(1).SentInvites).toBe(1)
			local before = s.Recorder.Count(1)
			local p3 = s.Players.Find(3) :: Player
			s.Players.Remove(3)
			s.Core:RemovePlayer(p3)
			t.expect(s.Recorder.Count(1)).toBe(before + 1)
			t.expect(#s.Recorder.Last(1).SentInvites).toBe(0)
		end)
	end)

	t.describe("server_match#52 trip records: a failed store call is tried again", function()
		t.it("one store error is retried: the write and the read still go through", function()
			local store = MockMemoryStore.new(SocialFakes.clock().Now)
			local failed: { [string]: boolean } = {}
			store:SetFailureHook(function(operation: string): string?
				if failed[operation] then
					return nil
				end
				failed[operation] = true
				return "throttled"
			end)
			quietly(function()
				t.expect(PartyTrips.write(store, TRIP :: any, 600)).toBe(true)
				t.expect(store:GetCallCount()).toBe(2)
				t.expect(PartyTrips.read(store, "P1")).toEqual(TRIP)
				t.expect(store:GetCallCount()).toBe(4)
			end)
		end)

		t.it("a store that stays down is tried 3 times, then false / nil (never an error)", function()
			local store = MockMemoryStore.new(SocialFakes.clock().Now)
			store:SetFailureHook(function(): string?
				return "MemoryStore is down"
			end)
			quietly(function()
				t.expect(PartyTrips.write(store, TRIP :: any, 600)).toBe(false)
				t.expect(store:GetCallCount()).toBe(3)
				t.expect(PartyTrips.read(store, "P1")).toBeNil()
				t.expect(store:GetCallCount()).toBe(6)
			end)
		end)
	end)
end
