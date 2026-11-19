--!strict
-- Audit/Server (2026-11-13, round 4: shared#33): the join-code and invite limiters survive a leave. CustomLobbyCore and
-- PartyCore used to reset the leaver's bucket, so a rejoin refilled it (the limit cost one rejoin per burst). Now the
-- bucket refills by time only (QueueConfig.Custom.KeepJoinAttemptsOnLeave, QueueConfig.Party.KeepInviteBudgetOnLeave;
-- false = the old reset), and the buckets of players who left are dropped once full again (checked at every leave).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Services = ServerScriptService.Server.Services
local CodeRegistry = require(Services.MatchmakingService.CodeRegistry)
local CustomLobbyCore = require(Services.MatchmakingService.CustomLobbyCore)
local PartyCore = require(Services.PartyService.PartyCore)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Parent.Parent.Social.Fakes.SocialFakes)

local WRONG = "BBBBB" -- no room has this code

local function lobbies(keep: boolean?): (any, SocialFakes.PlayerDirectory, SocialFakes.Clock)
	local config = table.clone(QueueConfig.Custom) :: any
	if keep ~= nil then
		config.KeepJoinAttemptsOnLeave = keep
	end
	local players = SocialFakes.players()
	for userId = 1, 3 do
		players.Add(userId)
	end
	local clock = SocialFakes.clock()
	local core = CustomLobbyCore.new({
		Config = config,
		Now = clock.Now,
		Rng = Random.new(7),
		Catalog = {} :: any,
		Codes = CodeRegistry.newLocal(),
		Publish = function(_player: any, _payload: any) end,
		Launch = function(_lobby: any, _settings: any, _players: any): (boolean, string?, boolean?)
			return false, "NotUsed", nil
		end,
		Log = SocialFakes.silentLog(),
	} :: any)
	return core, players, clock
end

local function parties(keep: boolean?): (any, SocialFakes.PlayerDirectory, SocialFakes.Clock)
	local config = table.clone(QueueConfig.Party) :: any
	config.InviteBurst = 3
	config.InviteRefillPerSecond = 0.1
	config.MaxPendingInvites = 99
	if keep ~= nil then
		config.KeepInviteBudgetOnLeave = keep
	end
	local players = SocialFakes.players()
	for userId = 1, 8 do
		players.Add(userId)
	end
	local clock = SocialFakes.clock()
	local recorder = SocialFakes.recorder()
	local core = PartyCore.new({
		Config = config,
		Now = clock.Now,
		FindPlayer = players.Find,
		Publish = recorder.Publish,
		Report = recorder.Report,
		Changed = function(_partyId: string) end,
	} :: any)
	return core, players, clock
end

return function(t: TestKit.Context)
	t.describe("the switches", function()
		t.it("both limiters keep their bucket over a leave", function()
			t.expect((QueueConfig.Custom :: any).KeepJoinAttemptsOnLeave).toBe(true)
			t.expect((QueueConfig.Party :: any).KeepInviteBudgetOnLeave).toBe(true)
		end)
	end)

	t.describe("wrong room codes (CustomLobbyCore)", function()
		t.it("a rejoin no longer refills the bucket; time does", function()
			local core, players, clock = lobbies()
			local guesser = players.Find(2) :: Player
			for _ = 1, QueueConfig.Custom.JoinAttemptBurst do
				t.expect((select(2, core:Join(guesser, WRONG)))).toBe("RoomNotFound")
			end
			t.expect((select(2, core:Join(guesser, WRONG)))).toBe("TooManyAttempts")
			core:RemovePlayer(guesser) -- leaves (and comes back: the same UserId)
			t.expect((select(2, core:Join(guesser, WRONG)))).toBe("TooManyAttempts")
			clock.Advance(1 / QueueConfig.Custom.JoinAttemptRefillPerSecond) -- one token back
			t.expect((select(2, core:Join(guesser, WRONG)))).toBe("RoomNotFound")
		end)

		t.it("with the switch off a leave resets it, as before", function()
			local core, players = lobbies(false)
			local guesser = players.Find(2) :: Player
			for _ = 1, QueueConfig.Custom.JoinAttemptBurst + 1 do
				core:Join(guesser, WRONG)
			end
			core:RemovePlayer(guesser)
			t.expect((select(2, core:Join(guesser, WRONG)))).toBe("RoomNotFound")
		end)

		t.it("a leaver's bucket is dropped once full again (at a later leave); an unlimited leaver keeps nothing", function()
			local core, players, clock = lobbies()
			core:Join(players.Find(2) :: Player, WRONG)
			core:RemovePlayer(players.Find(2) :: Player)
			local left = core._attemptsLeft
			t.expect(left[2]).toBe(true)
			clock.Advance(QueueConfig.Custom.JoinAttemptBurst / QueueConfig.Custom.JoinAttemptRefillPerSecond)
			core:RemovePlayer(players.Find(3) :: Player)
			t.expect(left[2]).toBeNil()
			t.expect(left[3]).toBeNil()
		end)
	end)

	t.describe("invites (PartyCore)", function()
		t.it("a rejoin no longer refills the inviter's bucket; time does", function()
			local core, players, clock = parties()
			local inviter = players.Find(1) :: Player
			for userId = 2, 4 do
				t.expect((core:Invite(inviter, userId))).toBe(true)
			end
			t.expect((select(2, core:Invite(inviter, 5)))).toBe("InviteRateLimited")
			core:RemovePlayer(inviter)
			t.expect((select(2, core:Invite(inviter, 6)))).toBe("InviteRateLimited")
			clock.Advance(10) -- one token back (0.1 a second)
			t.expect((core:Invite(inviter, 6))).toBe(true)
		end)

		t.it("with the switch off a leave resets it, as before", function()
			local core, players = parties(false)
			local inviter = players.Find(1) :: Player
			for userId = 2, 4 do
				core:Invite(inviter, userId)
			end
			core:RemovePlayer(inviter)
			t.expect((core:Invite(inviter, 6))).toBe(true)
		end)

		t.it("an inviter's bucket is dropped once full again (at a later leave)", function()
			local core, players, clock = parties()
			t.expect((core:Invite(players.Find(1) :: Player, 2))).toBe(true)
			core:RemovePlayer(players.Find(1) :: Player)
			local left = core._inviteLeft
			t.expect(left[1]).toBe(true)
			clock.Advance(30)
			core:RemovePlayer(players.Find(7) :: Player)
			t.expect(left[1]).toBeNil()
			t.expect(left[7]).toBeNil()
		end)
	end)
end
