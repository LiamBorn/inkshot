--!strict
-- Solo playlists (matchmaking 2026-10-20, plan D5; reference/matchmaking/build/CONTRACT.md): a Solo search stays on
-- its own server (never published to the shared pool, never formed by the formation pass), one per player per
-- SoloCooldown seconds, and parties are refused (MaxPartySize 1). The launch itself (alone, at once) is specced with
-- MatchmakingService's solo pass in the cases below that drive it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Services = ServerScriptService.Server.Services
local PartyCore = require(Services.PartyService.PartyCore)
local LocalQueuePool = require(Services.QueueService.LocalQueuePool)
local QueueCore = require(Services.QueueService.QueueCore)
local QueueTypes = require(Services.QueueService.QueueTypes)
local MatchFormer = require(Services.MatchmakingService.MatchFormer)
local Launcher = require(Services.MatchmakingService.Launcher)
local MatchPlaceReceiver = require(Services.MatchmakingService.MatchPlaceReceiver)
local TeleportAdapter = require(Services.MatchmakingService.TeleportAdapter)
local MockMemoryStore = require(Services.PartyService.SocialKit.MockMemoryStore)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Fakes.SocialFakes)

type Setup = {
	Queue: QueueCore.QueueCore,
	Parties: PartyCore.PartyCore,
	Pool: QueueTypes.QueuePool,
	Published: { string },
	Unpublished: { string },
	Players: SocialFakes.PlayerDirectory,
	Clock: SocialFakes.Clock,
	Statuses: SocialFakes.Recorder,
}

local SOLO = "DevSolo"

local function setup(): Setup
	local players = SocialFakes.players()
	for userId = 1, 4 do
		players.Add(userId)
	end
	local clock = SocialFakes.clock()
	local statuses = SocialFakes.recorder()
	local partyUpdates = SocialFakes.recorder()
	local queue: QueueCore.QueueCore? = nil
	local parties = PartyCore.new({
		Now = clock.Now,
		FindPlayer = players.Find,
		Publish = partyUpdates.Publish,
		Changed = function(partyId: string)
			if queue then
				queue:OnPartyChanged(partyId)
			end
		end,
	})
	-- the real local pool, with every publish / unpublish written down
	local inner = LocalQueuePool.new()
	local published: { string } = {}
	local unpublished: { string } = {}
	local pool = setmetatable({
		Publish = function(_self: any, entry: QueueTypes.QueueEntry): (boolean, string?)
			table.insert(published, entry.EntryId)
			return inner:Publish(entry)
		end,
		Unpublish = function(_self: any, queueId: string, entryId: string)
			table.insert(unpublished, entryId)
			inner:Unpublish(queueId, entryId)
		end,
	}, {
		__index = function(_t: any, key: string): any
			local value = (inner :: any)[key]
			if type(value) == "function" then
				return function(_self: any, ...: any): ...any
					return value(inner, ...)
				end
			end
			return value
		end,
	}) :: any
	local core = QueueCore.new({
		Now = clock.Now,
		FindPlayer = players.Find,
		Publish = statuses.Publish,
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
		Pool = pool,
		SoloCooldown = 10,
		Report = statuses.Report,
		Log = SocialFakes.silentLog(),
	})
	queue = core
	return {
		Queue = core,
		Parties = parties,
		Pool = pool,
		Published = published,
		Unpublished = unpublished,
		Players = players,
		Clock = clock,
		Statuses = statuses,
	}
end

local function p(s: Setup, userId: number): Player
	return s.Players.Find(userId) :: Player
end

return function(t: TestKit.Context)
	t.describe("the playlist", function()
		t.it("DevSolo is a Studio-only solo duel vs a bot that the formation pass never forms", function()
			local playlist = QueueConfig.Playlists[SOLO]
			t.expect(playlist.Solo).toBe(true)
			t.expect(playlist.StudioOnly).toBe(true)
			t.expect(playlist.ModeId).toBe("Duel")
			t.expect(playlist.MaxPartySize).toBe(1)
			t.expect(playlist.BotFill).toBe(true)
			t.expect(MatchFormer.Forms(playlist, true)).toBe(false)
			t.expect(MatchFormer.Forms(playlist, false)).toBe(false)
		end)
	end)

	t.describe("the search", function()
		t.it("stays on this server: Searching, but never published to the pool", function()
			local s = setup()
			t.expect((s.Queue:Join(p(s, 1), SOLO))).toBe(true)
			t.expect(s.Statuses.Last(1).State).toBe("Searching")
			t.expect(s.Statuses.Last(1).QueueId).toBe(SOLO)
			local entry = s.Queue:GetEntryOf(1) :: QueueTypes.QueueEntry
			t.expect(entry).never.toBeNil()
			t.expect(entry.Solo).toBe(true)
			t.expect(#s.Queue:GetEntries(SOLO)).toBe(1)
			t.expect(s.Published).toEqual({})
			t.expect(#s.Pool:Snapshot(SOLO, 10)).toBe(0)
		end)

		t.it("a cancelled solo search is not unpublished either (it never reached the pool)", function()
			local s = setup()
			s.Queue:Join(p(s, 1), SOLO)
			t.expect((s.Queue:Leave(p(s, 1)))).toBe(true)
			t.expect(s.Statuses.Last(1).State).toBe("Idle")
			t.expect(s.Unpublished).toEqual({})
		end)

		t.it("a queued (non-solo) search is still published as before", function()
			local s = setup()
			s.Queue:Join(p(s, 1), "QuickTurfWar")
			t.expect(#s.Published).toBe(1)
			t.expect((s.Queue:GetEntryOf(1) :: QueueTypes.QueueEntry).Solo).toBeNil()
		end)

		t.it("allows one solo search per player per SoloCooldown seconds", function()
			local s = setup()
			t.expect((s.Queue:Join(p(s, 1), SOLO))).toBe(true)
			s.Queue:Leave(p(s, 1))
			s.Clock.Advance(9.9)
			local ok, reason = s.Queue:Join(p(s, 1), SOLO)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Cooldown")
			t.expect((s.Queue:Join(p(s, 2), SOLO))).toBe(true) -- per player
			s.Clock.Advance(0.2)
			t.expect((s.Queue:Join(p(s, 1), SOLO))).toBe(true)
		end)

		t.it("a refused solo request answers with the Cooldown reason", function()
			local s = setup()
			s.Queue:HandleJoin(p(s, 1), { QueueId = SOLO })
			s.Queue:HandleLeave(p(s, 1), {})
			s.Queue:HandleJoin(p(s, 1), { QueueId = SOLO })
			t.expect(s.Statuses.Last(1).Reason).toBe("Cooldown")
			t.expect(s.Statuses.Last(1).State).toBe("Idle")
		end)

		t.it("launches alone: one human plus a bot seat, a reserved server whose record names the playlist", function()
			local s = setup()
			s.Queue:Join(p(s, 1), SOLO)
			s.Queue:Join(p(s, 2), SOLO)
			local playlist = QueueConfig.Playlists[SOLO]
			local entry = s.Queue:GetEntryOf(1) :: QueueTypes.QueueEntry
			-- the solo pass forms each search on its own: two solo players are never put together
			local plan = MatchFormer.Form(playlist, { entry }, s.Clock.Now()) :: MatchFormer.Plan
			t.expect(plan).never.toBeNil()
			t.expect(plan.UserIds).toEqual({ 1 })
			t.expect(plan.BotSlots).toBe(1)
			local settings = MatchFormer.BuildSettings(plan, "TidewaterPlaza", playlist, "Day")
			t.expect(settings.TeamSize).toBe(1)
			local store = MockMemoryStore.new(s.Clock.Now)
			local adapter = TeleportAdapter.mock()
			local launcher = Launcher.reservedServer({
				Teleport = adapter,
				Store = store,
				MatchPlaceId = 777,
				RecordTtl = 300,
				Now = s.Clock.Now,
				Log = SocialFakes.silentLog(),
			})
			local ok, result = launcher:Launch({
				Kind = "Solo",
				MatchId = "SOLO-1",
				Settings = settings,
				UserIds = { 1 },
				Players = { p(s, 1) },
				QueueId = SOLO,
				Seats = plan.MaxPlayers,
			})
			t.expect(ok).toBe(true)
			local launched = result :: Launcher.LaunchResult
			t.expect(launched.Teleporting).toBe(true)
			t.expect(#adapter.Teleports).toBe(0) -- MatchmakingService teleports it (Found -> TeleportDelay -> Joining)
			local record = MatchPlaceReceiver.parseRecord(
				(store:GetSortedMap(Launcher.MATCH_RECORDS_MAP):GetAsync(launched.PrivateServerId :: string))
			) :: MatchPlaceReceiver.MatchRecord
			t.expect(record.UserIds).toEqual({ 1 })
			t.expect(record.QueueId).toBe(SOLO)
			t.expect(record.Seats).toBe(2)
			t.expect(record.Settings.TeamSize).toBe(1)
			t.expect(record.Settings.Source).toBeNil() -- "Queue": rewards as any queue match (DC8)
		end)

		t.it("refuses a party (a solo match is one human vs bots)", function()
			local s = setup()
			s.Parties:Create(p(s, 1))
			s.Parties:Invite(p(s, 1), 2)
			s.Clock.Advance(0.01)
			s.Parties:Accept(p(s, 2), nil, 1)
			s.Parties:SetReady(p(s, 2), true)
			local ok, reason = s.Queue:Join(p(s, 1), SOLO)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("PartyTooLarge")
		end)
	end)
end
