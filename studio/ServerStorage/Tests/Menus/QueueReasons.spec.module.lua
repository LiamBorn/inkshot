--!strict
-- (Chat 27B) QueueStatus.Reason: QueueService (QueueCore) says why every refused request and every
-- ended search happened, and the menu turns each reason into friendly text (PlaylistModel) and the
-- right outcome (QueueModel: Requeued is a transition, a refusal while another search runs is
-- reported for the playlist that was asked for).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local Services = ServerScriptService.Server.Services
local PartyCore = require(Services.PartyService.PartyCore)
local LocalQueuePool = require(Services.QueueService.LocalQueuePool)
local QueueCore = require(Services.QueueService.QueueCore)
local SocialFakes = require(script.Parent.Parent.Social.Fakes.SocialFakes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local Model = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Model
local PlaylistModel = require(Model.PlaylistModel)
local QueueModel = require(Model.QueueModel)

local SETTINGS = { MaxSearchTime = 100, StatusRefreshInterval = 5, EntryTtl = 1200 }

-- Every reason string QueueCore / MatchmakingService can put in QueueStatus.Reason (handoff 21 +
-- the cancel reasons in QueueCore).
local SERVER_REASONS = {
	"InvalidPayload",
	"InvalidQueue",
	"UnknownQueue",
	"NotQueueable",
	"PlaylistUnavailable",
	"ModeUnavailable",
	"NoMapForMode",
	"MatchmakingUnavailable",
	"NotLeader",
	"NotInParty",
	"PartyTooLarge",
	"PartyNotReady",
	"MemberUnavailable",
	"InCustomLobby",
	"InMatch",
	"NotEligible",
	"AlreadyQueued",
	"NotQueued",
	"SearchTimeout",
	"Left",
	"MemberLeft",
	"PartyChanged",
	"JoinedParty",
	"QueueUnavailable",
	"JoinCheckFailed", -- (Chat 28) QueueCore join filter
}

-- (matchmaking 2026-10-20, reference/matchmaking/build/CONTRACT.md "Status sequence") the reasons the matchmaking server
-- adds (QueueRules, the deploy cancel, the Solo cooldown, TeleportWatch, a failed solo launch). The old menus stay
-- silent in settings-only mode; the new banner (MatchmakingController.MatchmakingModel) explains them.
local MATCHMAKING_REASONS = {
	"RotationRunning",
	"InRound",
	"Deployed",
	"MatchServer",
	"Cooldown",
	"TeleportRetry",
	"TeleportFailed",
	"Full",
	"ReserveFailed",
	"RecordFailed",
	"NoMatchPlace",
}

type Setup = {
	Queue: QueueCore.QueueCore,
	Parties: PartyCore.PartyCore,
	Players: SocialFakes.PlayerDirectory,
	Clock: SocialFakes.Clock,
	Sent: { [number]: { any } },
}

local function setup(): Setup
	local players = SocialFakes.players()
	for userId = 1, 4 do
		players.Add(userId)
	end
	local clock = SocialFakes.clock()
	local sent: { [number]: { any } } = {}
	local queue: QueueCore.QueueCore? = nil
	local parties = PartyCore.new({
		Now = clock.Now,
		FindPlayer = players.Find,
		Publish = function() end,
		Changed = function(partyId: string)
			if queue then
				queue:OnPartyChanged(partyId)
			end
		end,
	})
	local core = QueueCore.new({
		Now = clock.Now,
		FindPlayer = players.Find,
		Publish = function(player: Player, status: any)
			local list = sent[player.UserId] or {}
			sent[player.UserId] = list
			table.insert(list, status)
		end,
		Parties = {
			GetPartyIdOf = function(userId: number): string?
				return parties:GetPartyIdOf(userId)
			end,
			GetLeaderUserId = function(partyId: string): number?
				return parties:GetLeaderUserId(partyId)
			end,
			GetMemberUserIds = function(partyId: string): { number }?
				return parties:GetMemberUserIds(partyId)
			end,
			AreAllReady = function(partyId: string): boolean
				return parties:AreAllReady(partyId)
			end,
		},
		Pool = LocalQueuePool.new(),
		Settings = SETTINGS :: any,
		RequireReadyToQueue = true,
		FoundHold = 3,
		Log = SocialFakes.silentLog(),
	})
	queue = core
	return { Queue = core, Parties = parties, Players = players, Clock = clock, Sent = sent }
end

local function p(s: Setup, userId: number): Player
	return s.Players.Find(userId) :: Player
end

local function last(s: Setup, userId: number): any
	local list = s.Sent[userId]
	return if list ~= nil then list[#list] else nil
end

return function(t: TestKit.Context)
	t.describe("QueueService fills QueueStatus.Reason", function()
		t.it("for refused requests", function()
			local s = setup()
			s.Queue:HandleJoin(p(s, 1), { QueueId = "NoSuchPlaylist" })
			t.expect(last(s, 1).State).toBe("Idle")
			t.expect(last(s, 1).Reason).toBe("UnknownQueue")
			s.Queue:HandleJoin(p(s, 1), { QueueId = 42 })
			t.expect(last(s, 1).Reason).toBe("InvalidQueue")
			s.Queue:HandleLeave(p(s, 1), {})
			t.expect(last(s, 1).Reason).toBe("NotQueued")
			s.Queue:SetEligibility(function(_player: Player): (boolean, string?)
				return false, "InCustomLobby"
			end)
			s.Queue:HandleJoin(p(s, 1), { QueueId = "QuickTurfWar" })
			t.expect(last(s, 1).Reason).toBe("InCustomLobby")
			s.Queue:SetEligibility(nil)
			s.Queue:SetPlaylistAvailability(function(_playlist: any): (boolean, string?)
				return false, "ModeUnavailable"
			end)
			s.Queue:HandleJoin(p(s, 1), { QueueId = "QuickTurfWar" })
			t.expect(last(s, 1).Reason).toBe("ModeUnavailable")
		end)

		t.it("for a party member who is not the leader", function()
			local s = setup()
			s.Parties:Create(p(s, 1))
			s.Parties:Invite(p(s, 1), 2)
			s.Clock.Advance(0.01)
			s.Parties:Accept(p(s, 2), nil, 1)
			s.Queue:HandleJoin(p(s, 2), { QueueId = "QuickTurfWar" })
			t.expect(last(s, 2).Reason).toBe("NotLeader")
		end)

		t.it("for searches that end: leave, timeout, party change, disconnect", function()
			local s = setup()
			s.Queue:HandleJoin(p(s, 1), { QueueId = "QuickTurfWar" })
			t.expect(last(s, 1).State).toBe("Searching")
			t.expect(last(s, 1).Reason).toBeNil()
			s.Queue:HandleLeave(p(s, 1), {})
			t.expect(last(s, 1).State).toBe("Idle")
			t.expect(last(s, 1).Reason).toBe("Left")

			s.Queue:HandleJoin(p(s, 1), { QueueId = "QuickTurfWar" })
			s.Clock.Advance(SETTINGS.MaxSearchTime + 1)
			s.Queue:Sweep()
			t.expect(last(s, 1).State).toBe("Idle")
			t.expect(last(s, 1).Reason).toBe("SearchTimeout")

			-- A solo search is cancelled when the player joins a party.
			s.Queue:HandleJoin(p(s, 2), { QueueId = "QuickTurfWar" })
			s.Parties:Create(p(s, 1))
			s.Parties:Invite(p(s, 1), 2)
			s.Clock.Advance(0.01)
			s.Parties:Accept(p(s, 2), nil, 1)
			t.expect(last(s, 2).State).toBe("Idle")
			t.expect(last(s, 2).Reason).toBe("JoinedParty")

			-- A party search is cancelled when the party changes; the others hear MemberLeft on a disconnect.
			s.Parties:SetReady(p(s, 2), true)
			s.Queue:HandleJoin(p(s, 1), { QueueId = "QuickTurfWar" })
			t.expect(last(s, 2).State).toBe("Searching")
			s.Queue:RemoveUser(1)
			t.expect(last(s, 2).State).toBe("Idle")
			t.expect(last(s, 2).Reason).toBe("MemberLeft")
		end)

		t.it("marks the old search Requeued right before the new one starts", function()
			local s = setup()
			s.Queue:HandleJoin(p(s, 1), { QueueId = "QuickTurfWar" })
			local before = #(s.Sent[1] or {})
			s.Clock.Advance(1)
			s.Queue:HandleJoin(p(s, 1), { QueueId = "QuickFreeForAll" })
			local list = s.Sent[1]
			local requeued = list[before + 1]
			t.expect(requeued.State).toBe("Idle")
			t.expect(requeued.Reason).toBe("Requeued")
			t.expect(last(s, 1).State).toBe("Searching")
			t.expect(last(s, 1).QueueId).toBe("QuickFreeForAll")
			t.expect(last(s, 1).Reason).toBeNil()
		end)

		t.it("ordinary updates carry no reason", function()
			local s = setup()
			s.Queue:HandleJoin(p(s, 1), { QueueId = "QuickTurfWar" })
			s.Clock.Advance(SETTINGS.StatusRefreshInterval + 0.1)
			s.Queue:Sweep()
			t.expect(last(s, 1).State).toBe("Searching")
			t.expect(last(s, 1).Reason).toBeNil()
			t.expect(s.Queue:BuildStatus(1).Reason).toBeNil()
		end)
	end)

	t.describe("the menu explains every reason", function()
		t.it("has friendly text for every reason the server sends", function()
			local known = PlaylistModel.knownReasons()
			for _, reason in SERVER_REASONS do
				if known[reason] == nil then
					t.fail("no menu text for QueueStatus.Reason " .. reason)
				end
			end
			-- (Chat 28) RankedService refuses ranked searches with RankedConfig.Reasons values
			local rankedReasons: { [string]: string } = RankedConfig.Reasons :: any
			for _, reason in rankedReasons do
				if known[reason] == nil then
					t.fail("no menu text for ranked QueueStatus.Reason " .. reason)
				end
			end
			t.expect(PlaylistModel.reasonText("SearchTimeout")).toBe("No match found in time — try again")
			t.expect(PlaylistModel.reasonText("PartyChanged")).toBe("Your party changed — search cancelled")
			t.expect(PlaylistModel.reasonText("SomethingNew")).toBe(PlaylistModel.reasonText(nil))
			t.expect(PlaylistModel.isSilentReason("Requeued")).toBe(true)
			t.expect(PlaylistModel.isSilentReason("Left")).toBe(false)
		end)

		-- (matchmaking 2026-10-20)
		t.it("the matchmaking banner explains every reason the server sends, old and new", function()
			local controller = StarterPlayer.StarterPlayerScripts.Client.Controllers:FindFirstChild("MatchmakingController")
			local modelScript = if controller then controller:FindFirstChild("MatchmakingModel") else nil
			if modelScript == nil then
				return -- the banner's model is not in this place
			end
			local MatchmakingModel = (require :: any)(modelScript)
			local known = MatchmakingModel.knownReasons()
			for _, list in { SERVER_REASONS, MATCHMAKING_REASONS } do
				for _, reason in list do
					if known[reason] == nil then
						t.fail("no banner text for QueueStatus.Reason " .. reason)
					end
				end
			end
		end)

		t.it("QueueModel: Requeued is not a refusal; the new search simply starts", function()
			local queue = QueueModel.new()
			QueueModel.onRequest(queue, "QuickFreeForAll", 0)
			t.expect(QueueModel.onStatus(queue, { State = "Idle", Reason = "Requeued" } :: any, 0)).toBeNil()
			t.expect(queue.Phase).toBe("Requesting")
			local started = QueueModel.onStatus(queue, { State = "Searching", QueueId = "QuickFreeForAll", SearchStartedAt = 5 } :: any, 0)
			t.expect(started and started.Kind).toBe("Started")
		end)

		t.it("QueueModel: a refused request while another search runs names the requested playlist", function()
			local queue = QueueModel.new()
			QueueModel.onRequest(queue, "QuickTurfWar", 0)
			QueueModel.onStatus(queue, { State = "Searching", QueueId = "QuickTurfWar", SearchStartedAt = 1 } :: any, 0)
			QueueModel.onRequest(queue, "QuickCaptureTheFlag", 1)
			local outcome = QueueModel.onStatus(
				queue,
				{ State = "Searching", QueueId = "QuickTurfWar", SearchStartedAt = 1, Reason = "ModeUnavailable" } :: any,
				1
			)
			t.expect(outcome ~= nil).toBe(true)
			local refused = outcome :: QueueModel.Outcome
			t.expect(refused.Kind).toBe("Refused")
			t.expect(refused.QueueId).toBe("QuickCaptureTheFlag")
			t.expect(refused.Reason).toBe("ModeUnavailable")
			t.expect(queue.Phase).toBe("Searching")
			t.expect(queue.QueueId).toBe("QuickTurfWar")
		end)

		t.it("QueueModel: an ended search reports its reason; a refused join too", function()
			local queue = QueueModel.new()
			QueueModel.onRequest(queue, "QuickTurfWar", 0)
			local refused = QueueModel.onStatus(queue, { State = "Idle", Reason = "PartyNotReady" } :: any, 0)
			t.expect(refused and refused.Kind).toBe("Refused")
			t.expect(refused and refused.Reason).toBe("PartyNotReady")
			QueueModel.onRequest(queue, "QuickTurfWar", 1)
			QueueModel.onStatus(queue, { State = "Searching", QueueId = "QuickTurfWar", SearchStartedAt = 1 } :: any, 1)
			local ended = QueueModel.onStatus(queue, { State = "Idle", Reason = "SearchTimeout" } :: any, 2)
			t.expect(ended and ended.Kind).toBe("Ended")
			t.expect(ended and ended.Reason).toBe("SearchTimeout")
			t.expect(queue.LastReason).toBe("SearchTimeout")
		end)
	end)
end
