--!strict
-- OpenMatches (matchmaking 2026-10-20, reference/matchmaking/build/CONTRACT.md "Arcade"): the registry of arcade match
-- servers that take late joiners (at most MaxHumans humans; the access code stays server-side) and the lease holder's
-- late placement: searchers fill the open match with the most humans that still has room, with an atomic seat claim
-- (a full or closed match refuses), and get a Late ticket on their own lobby server; the match server keeps the entry
-- (prunes the arrived and the stale), answers IsAdmitted, and closes it.
-- (map voting 2026-10-22, mv-match; PLAN D22) An arcade vote server's next match: the server reads its own entry (Get)
-- and lists it again under the winning mode's playlist (moved): TDM searchers find it after a switch to TDM, CTF
-- searchers no longer; the access code and the server stay, nobody is admitted, and Keep keeps it fresh there.
-- (real players first 2026-11-06) Searchers go to the LOWEST-scoring open match with a real player (Pick); Keep stores
-- the match server's score; a late joiner takes the seat of a bot on the team that is behind (FillPlan.SeatToFree).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Services = ServerScriptService.Server.Services
local MockMemoryStore = require(Services.PartyService.SocialKit.MockMemoryStore)
local OpenMatches = require(Services.MatchmakingService.OpenMatches)
local MemoryStoreQueuePool = require(Services.QueueService.MemoryStoreQueuePool)
local QueueTypes = require(Services.QueueService.QueueTypes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Fakes.SocialFakes)
local FillPlan = require(ServerScriptService.Server.Bots.FillPlan) -- (2026-11-06) the late joiner's seat

local QUEUE = "QuickTeamDeathmatch"
local ADMIT_TTL = 45

local function match(id: string, humans: { number }, extra: { [string]: any }?): OpenMatches.OpenMatch
	local entry: any = {
		MatchId = "M-" .. id,
		QueueId = QUEUE,
		PrivateServerId = "ps-" .. id,
		PlaceId = 777,
		AccessCode = "code-" .. id,
		ModeId = "TeamDeathmatch",
		MapId = "TidewaterPlaza",
		TeamSize = 4,
		MaxHumans = 4,
		Humans = humans,
		Admitted = {},
		Open = true,
		UpdatedAt = 0,
	}
	for key, value in extra or {} do
		entry[key] = value
	end
	return entry
end

local function registry(store: any, clock: SocialFakes.Clock): OpenMatches.OpenMatchesRegistry
	return OpenMatches.new({ Store = store, Now = clock.Now, Ttl = 30, AdmitTtl = ADMIT_TTL, Log = SocialFakes.silentLog() })
end

local function pool(store: any, jobId: string, clock: SocialFakes.Clock): QueueTypes.QueuePool
	return MemoryStoreQueuePool.new({
		Store = store,
		JobId = jobId,
		Now = clock.Now,
		EntryTtl = 60,
		LeaseDuration = 10,
		TicketTtl = 60,
		RetryDelay = 0,
		Log = SocialFakes.silentLog(),
	})
end

local function searchEntry(id: string, userIds: { number }, at: number, jobId: string): QueueTypes.QueueEntry
	return {
		EntryId = id,
		QueueId = QUEUE,
		PartyId = if #userIds > 1 then "party-" .. id else nil,
		LeaderUserId = userIds[1],
		UserIds = userIds,
		EnqueuedAt = at,
		SourceJobId = jobId,
	}
end

return function(t: TestKit.Context)
	t.describe("rules", function()
		t.it("the arcade playlists are drop-in with at most 4 humans", function()
			for _, id in { "QuickCaptureTheFlag", "QuickTeamDeathmatch", "QuickFreeForAll" } do
				t.expect(QueueConfig.Playlists[id].JoinInProgress).toBe(true)
				t.expect(QueueConfig.Playlists[id].MaxHumans).toBe(4)
			end
		end)

		t.it("parses a stored entry and refuses a malformed one", function()
			t.expect(OpenMatches.parse(match("1", { 1, 2 }))).never.toBeNil()
			t.expect(OpenMatches.parse(match("1", { 1 }, { AccessCode = "" }))).toBeNil()
			t.expect(OpenMatches.parse(match("1", { 1 }, { MaxHumans = 0 }))).toBeNil()
			t.expect(OpenMatches.parse(match("1", { "x" :: any }))).toBeNil()
			local cleaned = OpenMatches.parse(match("1", { 1 }, { Admitted = { ["5"] = 3, ["x"] = 1, ["6"] = "now" } })) :: OpenMatches.OpenMatch
			t.expect(cleaned.Admitted).toEqual({ ["5"] = 3 })
		end)

		t.it("counts free seats: MaxHumans - humans in - admitted still on their way", function()
			local entry = match("1", { 1, 2 }, { Admitted = { ["2"] = 0, ["3"] = 10, ["4"] = 0 } })
			-- 2 is in already (not counted twice), 3 is on its way, 4's seat hold ran out at 45
			t.expect(OpenMatches.freeSeats(entry, 50, ADMIT_TTL)).toBe(1)
			t.expect(OpenMatches.freeSeats(entry, 20, ADMIT_TTL)).toBe(0)
		end)

		t.it("picks the open match with the most humans that still has room", function()
			local list = {
				match("a", { 1 }),
				match("b", { 2, 3, 4 }),
				match("c", { 5, 6 }),
				match("d", { 7, 8, 9 }, { Open = false }),
			}
			t.expect((OpenMatches.pick(list, 1, 0, ADMIT_TTL) :: OpenMatches.OpenMatch).PrivateServerId).toBe("ps-b")
			t.expect((OpenMatches.pick(list, 2, 0, ADMIT_TTL) :: OpenMatches.OpenMatch).PrivateServerId).toBe("ps-c")
			t.expect(OpenMatches.pick(list, 4, 0, ADMIT_TTL)).toBeNil()
		end)

		-- (real players first 2026-11-06; the user: "teleport them into the lowest scoring gamemode")
		t.it("picks the lowest-scoring open match first, then the fewest points in all, then the most humans", function()
			local list = {
				match("lead", { 1, 2, 3 }, { Score = 20, ScoreTotal = 26 }),
				match("close", { 4 }, { Score = 9, ScoreTotal = 17 }),
				match("even", { 5, 6 }, { Score = 9, ScoreTotal = 12 }),
				match("closed", { 7 }, { Score = 0, ScoreTotal = 0, Open = false }),
			}
			t.expect((OpenMatches.pick(list, 1, 0, ADMIT_TTL) :: OpenMatches.OpenMatch).PrivateServerId).toBe("ps-even")
			t.expect((OpenMatches.pick(list, 3, 0, ADMIT_TTL) :: OpenMatches.OpenMatch).PrivateServerId).toBe("ps-close")
			local fresh = match("fresh", { 8 }) -- just formed: no score yet counts as 0
			table.insert(list, fresh)
			t.expect((OpenMatches.pick(list, 1, 0, ADMIT_TTL) :: OpenMatches.OpenMatch).PrivateServerId).toBe("ps-fresh")
		end)

		t.it("never picks a match with no real player left in it", function()
			local list = { match("empty", {}, { Score = 0 }), match("busy", { 1, 2 }, { Score = 25, ScoreTotal = 40 }) }
			t.expect((OpenMatches.pick(list, 1, 0, ADMIT_TTL) :: OpenMatches.OpenMatch).PrivateServerId).toBe("ps-busy")
			t.expect(OpenMatches.pick({ match("empty", {}) }, 1, 0, ADMIT_TTL)).toBeNil()
			-- a player already on the way counts as a real player there
			local onTheWay = match("way", {}, { Admitted = { ["9"] = 0 } })
			t.expect((OpenMatches.pick({ onTheWay }, 1, 10, ADMIT_TTL) :: OpenMatches.OpenMatch).PrivateServerId).toBe("ps-way")
		end)

		-- (live audit 2026-11-06 #7) a server that stopped keeping its entry is probably gone (NoMatchRecord there)
		t.it("skips an entry its match server stopped keeping; a just-formed entry lives by its TTL", function()
			local gone = match("gone", { 1 }, { KeptAt = 80, Score = 0 }) -- the lowest score, but no Keep for 20 s
			local alive = match("alive", { 2 }, { KeptAt = 95, Score = 5 })
			local fresh = match("fresh", { 3 }, { Score = 9 }) -- published at formation, never kept yet
			t.expect((OpenMatches.pick({ gone, alive }, 1, 100, ADMIT_TTL, 10) :: OpenMatches.OpenMatch).PrivateServerId).toBe("ps-alive")
			t.expect(OpenMatches.pick({ gone }, 1, 100, ADMIT_TTL, 10)).toBeNil()
			t.expect((OpenMatches.pick({ gone }, 1, 100, ADMIT_TTL) :: OpenMatches.OpenMatch).PrivateServerId).toBe("ps-gone") -- no check
			t.expect((OpenMatches.pick({ fresh }, 1, 100, ADMIT_TTL, 10) :: OpenMatches.OpenMatch).PrivateServerId).toBe("ps-fresh")
			t.expect((OpenMatches.parse(gone) :: OpenMatches.OpenMatch).KeptAt).toBe(80)
		end)

		t.it("parses the score and drops a bad one", function()
			local scored = OpenMatches.parse(match("1", { 1 }, { Score = 4, ScoreTotal = 7 })) :: OpenMatches.OpenMatch
			t.expect(scored.Score).toBe(4)
			t.expect(scored.ScoreTotal).toBe(7)
			local bad = OpenMatches.parse(match("1", { 1 }, { Score = -1, ScoreTotal = 0 / 0 })) :: OpenMatches.OpenMatch
			t.expect(bad).never.toBeNil()
			t.expect(bad.Score).toBeNil()
			t.expect(bad.ScoreTotal).toBeNil()
		end)

		t.it("a late joiner frees the seat of a bot on the largest team, the losing one on a tie (FillPlan.SeatToFree)", function()
			local bots = { { Id = 11, TeamId = 1 }, { Id = 12, TeamId = 1 }, { Id = 21, TeamId = 2 }, { Id = 22, TeamId = 2 } }
			t.expect(FillPlan.SeatToFree(bots, { [1] = 4, [2] = 4 }, { [1] = 3, [2] = 9 })).toBe(12) -- team 1 is behind
			t.expect(FillPlan.SeatToFree(bots, { [1] = 4, [2] = 4 }, { [1] = 9, [2] = 3 })).toBe(22) -- team 2 is behind
			t.expect(FillPlan.SeatToFree(bots, { [1] = 3, [2] = 4 }, { [1] = 0, [2] = 9 })).toBe(22) -- largest team first
			t.expect(FillPlan.SeatToFree(bots, { [1] = 4, [2] = 4 }, nil)).toBe(22) -- no scores: the highest id
			t.expect(FillPlan.SeatToFree({ { Id = 5, TeamId = 0 }, { Id = 7, TeamId = 0 } }, { [0] = 8 }, { [0] = 0 })).toBe(7)
			t.expect(FillPlan.SeatToFree({}, {}, {})).toBeNil()
		end)
	end)

	t.describe("registry", function()
		t.it("publishes, lists, claims seats and refuses a full or closed match", function()
			local clock = SocialFakes.clock(100)
			local store = MockMemoryStore.new(clock.Now)
			local reg = registry(store, clock)
			t.expect(reg:Publish(match("1", { 1, 2 }))).toBe(true)
			t.expect(reg:Publish(match("2", { 3 }, { Open = false }))).toBe(true)
			t.expect(#reg:List(QUEUE)).toBe(2)
			local claimed = reg:Claim(QUEUE, "ps-1", { 10 }) :: OpenMatches.OpenMatch
			t.expect(claimed).never.toBeNil()
			t.expect(claimed.Admitted["10"]).toBe(100)
			t.expect(claimed.AccessCode).toBe("code-1")
			t.expect(reg:Claim(QUEUE, "ps-1", { 11, 12 })).toBeNil() -- 2 in + 1 on its way: one seat left
			t.expect(reg:Claim(QUEUE, "ps-1", { 11 })).never.toBeNil()
			t.expect(reg:Claim(QUEUE, "ps-1", { 12 })).toBeNil() -- full
			t.expect(reg:Claim(QUEUE, "ps-2", { 13 })).toBeNil() -- closed
			t.expect(reg:Claim(QUEUE, "ps-missing", { 14 })).toBeNil()
			t.expect(reg:IsAdmitted(QUEUE, "ps-1", 10)).toBe(true)
			t.expect(reg:IsAdmitted(QUEUE, "ps-1", 99)).toBe(false)
		end)

		t.it("the match server's Keep prunes the arrived and the stale, and closes a full match", function()
			local clock = SocialFakes.clock(100)
			local store = MockMemoryStore.new(clock.Now)
			local reg = registry(store, clock)
			reg:Publish(match("1", { 1 }))
			reg:Claim(QUEUE, "ps-1", { 2 })
			clock.Advance(10)
			reg:Claim(QUEUE, "ps-1", { 3 })
			-- 2 arrived; 3 is still on its way
			local kept = reg:Keep(QUEUE, "ps-1", { Humans = { 1, 2 }, Open = true, EndsAt = 400 }) :: OpenMatches.OpenMatch
			t.expect(kept.Humans).toEqual({ 1, 2 })
			t.expect(kept.Admitted).toEqual({ ["3"] = 110 })
			t.expect(kept.Open).toBe(true)
			t.expect(kept.EndsAt).toBe(400)
			clock.Advance(25) -- the match server refreshes well inside the entry's 30 s life
			kept = reg:Keep(QUEUE, "ps-1", { Humans = { 1, 2 }, Open = true, EndsAt = 400 }) :: OpenMatches.OpenMatch
			t.expect(kept.Admitted).toEqual({ ["3"] = 110 }) -- 25 s on its way: still held
			clock.Advance(21) -- 46 s: 3 never came
			kept = reg:Keep(QUEUE, "ps-1", { Humans = { 1, 2 }, Open = true, EndsAt = 400 }) :: OpenMatches.OpenMatch
			t.expect(kept.Admitted).toEqual({})
			t.expect(reg:IsAdmitted(QUEUE, "ps-1", 3)).toBe(false)
			-- (2026-11-06) the match server's score rides along
			kept = reg:Keep(QUEUE, "ps-1", { Humans = { 1, 2 }, Open = true, EndsAt = 400, Score = 6, ScoreTotal = 10 }) :: OpenMatches.OpenMatch
			t.expect(kept.Score).toBe(6)
			t.expect(kept.ScoreTotal).toBe(10)
			t.expect(kept.KeptAt).toBe(clock.Now()) -- (live audit 2026-11-06 #7) the match server's heartbeat
			t.expect((reg:List(QUEUE)[1] :: OpenMatches.OpenMatch).Score).toBe(6)
			kept = reg:Keep(QUEUE, "ps-1", { Humans = { 1, 2, 4, 5 }, Open = true }) :: OpenMatches.OpenMatch
			t.expect(kept.Open).toBe(false) -- 4 humans: full
			kept = reg:Keep(QUEUE, "ps-1", { Humans = { 1 }, Open = false }) :: OpenMatches.OpenMatch
			t.expect(kept.Open).toBe(false) -- under a minute left / over: the match server says so
			reg:Close(QUEUE, "ps-1")
			t.expect(#reg:List(QUEUE)).toBe(0)
			t.expect(reg:Keep(QUEUE, "ps-1", { Humans = {}, Open = true })).toBeNil() -- gone: never re-created by Keep
		end)
	end)

	t.describe("late placement (the lease holder)", function()
		t.it("sends searchers into the open match with room, Late tickets on their own lobby servers", function()
			local clock = SocialFakes.clock(100)
			local store = MockMemoryStore.new(clock.Now)
			local reg = registry(store, clock)
			local lobbyA, lobbyB = pool(store, "A", clock), pool(store, "B", clock)
			reg:Publish(match("1", { 1, 2 }))
			local solo = searchEntry("S:20", { 20 }, 90, "B")
			local party = searchEntry("P:21", { 21, 22 }, 91, "A")
			local late = searchEntry("S:23", { 23 }, 92, "A")
			for _, entry in { solo, party, late } do
				(if entry.SourceJobId == "A" then lobbyA else lobbyB):Publish(entry)
			end
			local tokens = 0
			local remaining, placements = OpenMatches.placeLate({
				Registry = reg,
				Pool = lobbyA, -- A holds the lease
				QueueId = QUEUE,
				Entries = lobbyA:Snapshot(QUEUE, 64),
				Now = clock.Now(),
				AdmitTtl = ADMIT_TTL,
				NewToken = function(): string
					tokens += 1
					return "T" .. tokens
				end,
			})
			-- 2 humans + 2 free seats: the solo (oldest) fits, the party of 2 does not, the next solo does
			t.expect(#placements).toBe(2)
			t.expect(placements[1].EntryId).toBe("S:20")
			t.expect(placements[2].EntryId).toBe("S:23")
			t.expect(#remaining).toBe(1)
			t.expect(remaining[1].EntryId).toBe("P:21")
			t.expect(#lobbyA:Snapshot(QUEUE, 64)).toBe(1) -- the placed searches left the shared queue
			local ticketB = lobbyB:TakeTickets("B")[20] :: QueueTypes.MatchTicket
			t.expect(ticketB.Late).toBe(true)
			t.expect(ticketB.AccessCode).toBe("code-1")
			t.expect(ticketB.MatchId).toBe("M-1")
			t.expect(ticketB.TeamId).toBe(0)
			t.expect(lobbyA:TakeTickets("A")[23].Late).toBe(true)
			t.expect(reg:IsAdmitted(QUEUE, "ps-1", 20)).toBe(true)
			t.expect(reg:Claim(QUEUE, "ps-1", { 99 })).toBeNil() -- now full (2 in + 2 on their way)
		end)

		-- (live audit 2026-11-06 #7)
		t.it("skips a match whose server stopped keeping its entry (StaleAfter)", function()
			local clock = SocialFakes.clock(100)
			local store = MockMemoryStore.new(clock.Now)
			local reg = registry(store, clock)
			local lobbyA = pool(store, "A", clock)
			reg:Publish(match("1", { 1, 2 }))
			reg:Keep(QUEUE, "ps-1", { Humans = { 1, 2 }, Open = true, EndsAt = 400 }) -- kept at 100
			clock.Advance(11) -- no Keep since: the server shut down (its entry is still listed until its TTL)
			lobbyA:Publish(searchEntry("S:50", { 50 }, 105, "A"))
			local function place(staleAfter: number?)
				return OpenMatches.placeLate({
					Registry = reg,
					Pool = lobbyA,
					QueueId = QUEUE,
					Entries = lobbyA:Snapshot(QUEUE, 64),
					Now = clock.Now(),
					AdmitTtl = ADMIT_TTL,
					NewToken = function(): string
						return "T"
					end,
					StaleAfter = staleAfter,
				})
			end
			local remaining, placements = place(10)
			t.expect(#placements).toBe(0)
			t.expect(#remaining).toBe(1) -- the search waits for another player / a new match instead
			t.expect(reg:IsAdmitted(QUEUE, "ps-1", 50)).toBe(false)
			reg:Keep(QUEUE, "ps-1", { Humans = { 1, 2 }, Open = true, EndsAt = 400 }) -- it was alive after all
			local _, again = place(10)
			t.expect(#again).toBe(1)
		end)

		t.it("leaves everyone to a new match when nothing is open", function()
			local clock = SocialFakes.clock(100)
			local store = MockMemoryStore.new(clock.Now)
			local reg = registry(store, clock)
			local lobbyA = pool(store, "A", clock)
			reg:Publish(match("1", { 1, 2, 3, 4 }, { Open = false }))
			lobbyA:Publish(searchEntry("S:30", { 30 }, 90, "A"))
			local remaining, placements = OpenMatches.placeLate({
				Registry = reg,
				Pool = lobbyA,
				QueueId = QUEUE,
				Entries = lobbyA:Snapshot(QUEUE, 64),
				Now = clock.Now(),
				AdmitTtl = ADMIT_TTL,
				NewToken = function(): string
					return "T"
				end,
			})
			t.expect(#placements).toBe(0)
			t.expect(#remaining).toBe(1)
			t.expect(next(lobbyA:TakeTickets("A"))).toBeNil()
		end)
	end)

	-- (map voting 2026-10-22, mv-match; PLAN D22) the arcade vote server's entry follows the winning mode
	t.describe("mode follow (an arcade vote server's next match)", function()
		local CTF_QUEUE = "QuickCaptureTheFlag"

		t.it("reads its own entry and moves it: same server and access code, new match / mode / map, nobody admitted", function()
			local clock = SocialFakes.clock(100)
			local store = MockMemoryStore.new(clock.Now)
			local reg = registry(store, clock)
			reg:Publish(match("v", { 1, 2 }, { QueueId = CTF_QUEUE, ModeId = "CaptureTheFlag", Admitted = { ["7"] = 90 } }))
			t.expect(reg:Get(QUEUE, "ps-v")).toBeNil() -- listed under CTF only
			local own = reg:Get(CTF_QUEUE, "ps-v") :: OpenMatches.OpenMatch
			t.expect(own).never.toBeNil()
			t.expect(own.AccessCode).toBe("code-v")
			local moved = OpenMatches.moved(own, {
				QueueId = QUEUE,
				MatchId = "M-next",
				ModeId = "TeamDeathmatch",
				MapId = "TidewaterPlaza",
				TeamSize = 4,
				MaxHumans = 4,
				Humans = { 1, 2 },
			}, clock.Now())
			t.expect(moved.PrivateServerId).toBe("ps-v")
			t.expect(moved.PlaceId).toBe(777)
			t.expect(moved.AccessCode).toBe("code-v")
			t.expect(moved.QueueId).toBe(QUEUE)
			t.expect(moved.MatchId).toBe("M-next")
			t.expect(moved.ModeId).toBe("TeamDeathmatch")
			t.expect(moved.Admitted).toEqual({})
			t.expect(moved.Open).toBe(true)
			t.expect(moved.EndsAt).toBeNil()
			t.expect(OpenMatches.parse(moved)).never.toBeNil()
			local full = OpenMatches.moved(own, {
				QueueId = QUEUE,
				MatchId = "M-full",
				ModeId = "TeamDeathmatch",
				MapId = "TidewaterPlaza",
				MaxHumans = 2,
				Humans = { 1, 2 },
			}, clock.Now())
			t.expect(full.Open).toBe(false) -- no room: listed closed
			t.expect(full.TeamSize).toBeNil()
		end)

		t.it("after the switch TDM searchers join it and CTF searchers no longer find it; Keep keeps it there", function()
			local clock = SocialFakes.clock(100)
			local store = MockMemoryStore.new(clock.Now)
			local reg = registry(store, clock)
			local lobbyA = pool(store, "A", clock)
			reg:Publish(match("v", { 1, 2 }, { QueueId = CTF_QUEUE, ModeId = "CaptureTheFlag" }))
			local own = reg:Get(CTF_QUEUE, "ps-v") :: OpenMatches.OpenMatch
			reg:Close(CTF_QUEUE, "ps-v") -- the keeper closes it at Ended: nobody joins during the results and the vote
			clock.Advance(34)
			t.expect(reg:Publish(OpenMatches.moved(own, {
				QueueId = QUEUE,
				MatchId = "M-next",
				ModeId = "TeamDeathmatch",
				MapId = "TidewaterPlaza",
				TeamSize = 4,
				MaxHumans = 4,
				Humans = { 1, 2 },
			}, clock.Now()))).toBe(true)
			t.expect(#reg:List(CTF_QUEUE)).toBe(0)
			t.expect(#reg:List(QUEUE)).toBe(1)
			lobbyA:Publish(searchEntry("S:40", { 40 }, 120, "A"))
			local _, placements = OpenMatches.placeLate({
				Registry = reg,
				Pool = lobbyA,
				QueueId = QUEUE,
				Entries = lobbyA:Snapshot(QUEUE, 64),
				Now = clock.Now(),
				AdmitTtl = ADMIT_TTL,
				NewToken = function(): string
					return "T"
				end,
			})
			t.expect(#placements).toBe(1)
			t.expect(placements[1].MatchId).toBe("M-next")
			local ticket = lobbyA:TakeTickets("A")[40] :: QueueTypes.MatchTicket
			t.expect(ticket.ModeId).toBe("TeamDeathmatch")
			t.expect(ticket.AccessCode).toBe("code-v")
			t.expect(reg:IsAdmitted(QUEUE, "ps-v", 40)).toBe(true)
			local kept = reg:Keep(QUEUE, "ps-v", { Humans = { 1, 2, 40 }, Open = true, EndsAt = 700 }) :: OpenMatches.OpenMatch
			t.expect(kept).never.toBeNil()
			t.expect(kept.Humans).toEqual({ 1, 2, 40 })
			t.expect(kept.ModeId).toBe("TeamDeathmatch")
		end)
	end)
end
