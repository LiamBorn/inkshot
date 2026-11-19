--!strict
--[[
	Queue races (Chat 24B, Documentation/SECURITY.md §4 Q1), unit level: a search cancelled while its
	publish is still in flight (phase 2: the MemoryStore write yields, and the cancel's Unpublish can run
	first) must not stay in the pool, or matchmaking forms a match with a player who left the queue.
	(Q2, the ticket playlist check, lives in MatchmakingService's ticket poll: see SECURITY.md.)
]]

local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local LocalQueuePool = require(Services.QueueService.LocalQueuePool)
local QueueCore = require(Services.QueueService.QueueCore)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Parent.Social.Fakes.SocialFakes)

local QUEUE = "QuickTurfWar"

return function(t: TestKit.Context)
	t.it("Q1: a search cancelled before its publish landed is taken back out of the pool", function()
		local players = SocialFakes.players()
		players.Add(1)
		local clock = SocialFakes.clock()
		local statuses = SocialFakes.recorder()
		local pool = LocalQueuePool.new()
		local deferred: { () -> () } = {}
		local core = QueueCore.new({
			Now = clock.Now,
			FindPlayer = players.Find,
			Publish = statuses.Publish,
			Parties = {
				GetPartyIdOf = function(_userId: number): string?
					return nil
				end,
				GetLeaderUserId = function(_partyId: string): number?
					return nil
				end,
				GetMemberUserIds = function(_partyId: string): { number }?
					return nil
				end,
				AreAllReady = function(_partyId: string): boolean
					return true
				end,
			},
			Pool = pool,
			Settings = { MaxSearchTime = 100, StatusRefreshInterval = 5, EntryTtl = 1200 } :: any,
			RequireReadyToQueue = false,
			FoundHold = 3,
			Report = statuses.Report,
			Log = SocialFakes.silentLog(),
			Spawn = function(fn: () -> ())
				table.insert(deferred, fn) -- pool writes run when the spec says (they yield in phase 2)
			end,
		})
		local player = players.Find(1) :: Player
		t.expect((core:Join(player, QUEUE))).toBe(true)
		t.expect((core:Leave(player))).toBe(true)
		t.expect(#deferred).toBe(2) -- the publish, then the cancel's unpublish
		deferred[2]() -- the unpublish lands first ...
		deferred[1]() -- ... then the publish that was in flight
		t.expect(#pool:Snapshot(QUEUE, 10)).toBe(0)
	end)
end
