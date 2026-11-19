--!strict
-- Audit/Server (audit 2026-11-13, Lows, draft L7) matchmaking queue and super jump clean-ups:
--   server_match#36 a lobby code claim has three outcomes (CodeRegistry ClaimAsync: "Claimed" / "Taken" / "Error"): a
--                   MemoryStore error is no collision and still confirms nothing; CustomLobbyCore keeps a lobby's code
--                   when its claim errors and renames it only on a real collision; the match record write is retried
--                   (Launcher.RECORD_ATTEMPTS) before a launch fails with "RecordFailed";
--   server_match#41 QueueCore.Sweep forgets the solo cooldowns that ran out; MemoryStoreQueuePool.Claim takes our own
--                   earlier claim as ours and releases one a failed call may have written; OpenMatches.List reads past
--                   GetRangeAsync's 200 per call;
--   server_match#29 the super jump runs the movement checks before the charge (Environment.CheckNow; the live one for
--                   players only), a living jumper handed back mid-jump from outside gets the landing grace, and a
--                   failing IsTrusted is logged (still trusted; at most one warning per 30 s).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Services = ServerScriptService.Server.Services
local MockMemoryStore = require(Services.PartyService.SocialKit.MockMemoryStore)
local Catalog = require(Services.MatchmakingService.Catalog)
local CodeRegistry = require(Services.MatchmakingService.CodeRegistry)
local CustomLobbyCore = require(Services.MatchmakingService.CustomLobbyCore)
local Launcher = require(Services.MatchmakingService.Launcher)
local OpenMatches = require(Services.MatchmakingService.OpenMatches)
local TeleportAdapter = require(Services.MatchmakingService.TeleportAdapter)
local LocalQueuePool = require(Services.QueueService.LocalQueuePool)
local MemoryStoreQueuePool = require(Services.QueueService.MemoryStoreQueuePool)
local QueueCore = require(Services.QueueService.QueueCore)
local QueueTypes = require(Services.QueueService.QueueTypes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Parent.Parent.Social.Fakes.SocialFakes)
local FakeWorld = require(script.Parent.Parent.Parent.SuperJump.Support.FakeWorld)

local STATE = CharacterState.Id
local JUMP = PlayerConfig.SuperJump
local QUEUE = "QuickTurfWar"
local ARCADE = "QuickTeamDeathmatch"
local SOLO = "DevSolo"

-- A MockMemoryStore whose UpdateAsync writes and then reports an error, `failures.Left` times (a reply lost after the
-- write): what a retried claim meets.
local function lossyStore(inner: any, failures: { Left: number }): any
	local store = {}
	function store.GetSortedMap(_self: any, name: string): any
		local map = inner:GetSortedMap(name)
		local wrapper = {}
		function wrapper.UpdateAsync(_wrapper: any, key: string, transform: any, expiration: number): any
			local result = map:UpdateAsync(key, transform, expiration)
			if failures.Left > 0 then
				failures.Left -= 1
				error("lost reply", 0)
			end
			return result
		end
		return setmetatable(wrapper, {
			__index = function(_t: any, method: string): any
				local call = map[method]
				return function(_wrapper: any, ...: any): any
					return call(map, ...)
				end
			end,
		})
	end
	return store
end

local function lossyPool(failures: { Left: number }, clock: SocialFakes.Clock): QueueTypes.QueuePool
	return MemoryStoreQueuePool.new({
		Store = lossyStore(MockMemoryStore.new(clock.Now), failures),
		JobId = "A",
		Now = clock.Now,
		EntryTtl = 600,
		LeaseDuration = 10,
		TicketTtl = 60,
		Retries = 3,
		RetryDelay = 0,
		Log = SocialFakes.silentLog(),
	})
end

local function search(id: string, userId: number): QueueTypes.QueueEntry
	return { EntryId = id, QueueId = QUEUE, PartyId = nil, LeaderUserId = userId, UserIds = { userId }, EnqueuedAt = 1, SourceJobId = nil }
end

-- An open arcade match the registry accepts (OpenMatches.parse), numbered.
local function openMatch(index: number): OpenMatches.OpenMatch
	local id = string.format("%03d", index)
	local entry: any = {
		MatchId = "M-" .. id,
		QueueId = ARCADE,
		PrivateServerId = "ps-" .. id,
		PlaceId = 777,
		AccessCode = "code-" .. id,
		ModeId = "TeamDeathmatch",
		MapId = "TidewaterPlaza",
		TeamSize = 4,
		MaxHumans = 4,
		Humans = { index },
		Admitted = {},
		Open = true,
		UpdatedAt = 0,
	}
	return entry
end

local function settings(): any
	return { ModeId = "TurfWar", MapId = "SpecArena", BotFill = true, Ranked = false, TeamAssignments = { [1] = 1, [2] = 2 } }
end

local function recordLauncher(store: any, clock: SocialFakes.Clock): Launcher.Launcher
	return Launcher.reservedServer({
		Teleport = TeleportAdapter.mock(),
		Store = store,
		MatchPlaceId = 777,
		RecordTtl = 600,
		Now = clock.Now,
		RecordRetryDelay = 0,
		Log = SocialFakes.silentLog(),
	})
end

local function soloCore(clock: SocialFakes.Clock): (QueueCore.QueueCore, Player)
	local players = SocialFakes.players()
	local player = players.Add(1)
	local statuses = SocialFakes.recorder()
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
		Pool = LocalQueuePool.new(),
		SoloCooldown = 10,
		Log = SocialFakes.silentLog(),
	})
	return core, player
end

return function(t: TestKit.Context)
	t.describe("lobby codes and match records (server_match#36)", function()
		t.it("a code claim is Claimed, Taken by another server, or Error when MemoryStore fails (no collision)", function()
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			local serverA = CodeRegistry.newMemoryStore({ Store = store, JobId = "A", PlaceId = 1, Ttl = 100, Log = SocialFakes.silentLog() })
			local serverB = CodeRegistry.newMemoryStore({ Store = store, JobId = "B", PlaceId = 1, Ttl = 100, Log = SocialFakes.silentLog() })
			t.expect(serverA:ClaimAsync("BCEFG")).toBe("Claimed")
			t.expect(serverA:ClaimAsync("BCEFG")).toBe("Claimed") -- ours already
			t.expect(serverB:ClaimAsync("BCEFG")).toBe("Taken") -- a real collision: the caller renames
			t.expect(serverB:ConfirmAsync("BCEFG")).toBe(false)
			store:SetFailureHook(function(): string?
				return "down"
			end)
			t.expect(serverB:ClaimAsync("HJKLM")).toBe("Error") -- not a collision
			t.expect(serverB:ConfirmAsync("HJKLM")).toBe(false) -- and it still confirms nothing (fails closed, as before)
			store:SetFailureHook(nil)
			t.expect(serverB:ClaimAsync("HJKLM")).toBe("Claimed")
			t.expect(serverA:LookupAsync("HJKLM")).toEqual({ JobId = "B", PlaceId = 1 })
			local single = CodeRegistry.newLocal()
			t.expect(single:Reserve("BCEFG")).toBe(true)
			t.expect(single:ClaimAsync("BCEFG")).toBe("Claimed")
			t.expect(single:ClaimAsync("QRSTV")).toBe("Taken")
		end)

		t.it("a lobby whose code claim errors (MemoryStore down) keeps its code; a real collision still renames", function()
			-- built like Social/MemoryStore's "renames a lobby whose code another server already holds"
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			local players = SocialFakes.players()
			local function server(jobId: string): CustomLobbyCore.CustomLobbyCore
				return CustomLobbyCore.new({
					Now = clock.Now,
					Rng = Random.new(11), -- same seed: both servers draw the same first code
					Catalog = Catalog.static({
						Modes = { TurfWar = { TeamCount = 2, MaxPerTeam = 4, MaxPlayers = 8 } },
						Maps = { TurfWar = { "SpecArena" } },
						Weapons = {},
					}),
					Codes = CodeRegistry.newMemoryStore({ Store = store, JobId = jobId, PlaceId = 1, Ttl = 100, Log = SocialFakes.silentLog() }),
					Publish = function() end,
					Launch = function(): (boolean, string?, boolean?)
						return false, "unused", nil
					end,
				})
			end
			local serverA, serverB = server("A"), server("B")
			local codeA = serverA:Create(players.Add(1)) :: string
			store:SetFailureHook(function(): string?
				return "down"
			end)
			t.expect(serverA:ConfirmCodeAsync(codeA)).toBe(codeA) -- an error is no collision: not renamed (it was, up to 3 times)
			t.expect(serverA:GetLobby(codeA)).never.toBeNil()
			store:SetFailureHook(nil)
			t.expect(serverA:ConfirmCodeAsync(codeA)).toBe(codeA) -- claimed once MemoryStore answers again
			local codeB = serverB:Create(players.Add(2)) :: string
			t.expect(codeB).toBe(codeA) -- B's local view cannot know A's code
			local confirmed = serverB:ConfirmCodeAsync(codeB) :: string
			t.expect(confirmed).never.toBeNil()
			t.expect(confirmed).never.toBe(codeA) -- "Taken": renamed, as before
			t.expect(serverB:GetLobby(confirmed)).never.toBeNil()
			t.expect(serverB:GetLobby(codeA)).toBeNil()
			t.expect(serverA:GetLobby(codeA)).never.toBeNil()
		end)

		t.it("retries the match record write: one failed write still launches; RECORD_ATTEMPTS failed writes are RecordFailed", function()
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			local writes, failing = 0, 1
			store:SetFailureHook(function(operation: string, mapName: string): string?
				if operation == "SetAsync" and mapName == Launcher.MATCH_RECORDS_MAP then
					writes += 1
					if failing > 0 then
						failing -= 1
						return "throttled"
					end
				end
				return nil
			end)
			local request: Launcher.LaunchRequest = { Kind = "Queue", MatchId = "M1", Settings = settings(), UserIds = { 1, 2 }, Players = {} }
			local ok, result = recordLauncher(store, clock):Launch(request)
			t.expect(ok).toBe(true)
			t.expect(writes).toBe(2)
			local launched = result :: Launcher.LaunchResult
			t.expect((store:GetSortedMap(Launcher.MATCH_RECORDS_MAP):GetAsync(launched.PrivateServerId :: string))).never.toBeNil()
			t.expect(Launcher.RECORD_ATTEMPTS).toBe(3)
			writes, failing = 0, math.huge
			local launchedAgain, _, reason = recordLauncher(store, clock):Launch(request)
			t.expect(launchedAgain).toBe(false)
			t.expect(reason).toBe("RecordFailed")
			t.expect(writes).toBe(Launcher.RECORD_ATTEMPTS)
		end)
	end)

	t.describe("queue bookkeeping (server_match#41)", function()
		t.it("Sweep forgets a solo cooldown that ran out and keeps a running one (Join refuses as before)", function()
			local clock = SocialFakes.clock()
			local core, player = soloCore(clock)
			local soloAt: { [number]: number } = (core :: any)._soloAt
			t.expect((core:Join(player, SOLO))).toBe(true)
			t.expect(soloAt[1]).toBe(clock.Now())
			core:Leave(player)
			clock.Advance(9)
			core:Sweep()
			t.expect(soloAt[1]).never.toBeNil() -- 9 s of 10: still running
			local ok, reason = core:Join(player, SOLO)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Cooldown")
			clock.Advance(1)
			core:Sweep()
			t.expect(soloAt[1]).toBeNil() -- ran out: forgotten
			t.expect((core:Join(player, SOLO))).toBe(true)
		end)

		t.it("a claim retried after a call that wrote it but reported an error is ours, not stuck until ClaimTimeout", function()
			local clock = SocialFakes.clock()
			local failures = { Left = 0 }
			local pool = lossyPool(failures, clock)
			t.expect((pool:Publish(search("S:1", 1)))).toBe(true)
			failures.Left = 1 -- the first claim call writes, then fails; the retry meets our own claim
			t.expect(pool:Claim(QUEUE, { "S:1" }, "M1")).toBe(true)
			t.expect(#pool:Snapshot(QUEUE, 10)).toBe(0) -- claimed by M1
			t.expect(pool:Claim(QUEUE, { "S:1" }, "M2")).toBe(false) -- another matchmaker still cannot take it
			pool:Release(QUEUE, { "S:1" }, "M1")
			t.expect(#pool:Snapshot(QUEUE, 10)).toBe(1)
		end)

		t.it("a claim whose every call failed releases what those calls may have written", function()
			local clock = SocialFakes.clock()
			local failures = { Left = 0 }
			local pool = lossyPool(failures, clock)
			pool:Publish(search("S:1", 1))
			failures.Left = 3 -- every attempt (Retries = 3) writes, then fails
			t.expect(pool:Claim(QUEUE, { "S:1" }, "M1")).toBe(false)
			t.expect(failures.Left).toBe(0)
			t.expect(#pool:Snapshot(QUEUE, 10)).toBe(1) -- searchable again at once, not after ClaimTimeout
		end)

		t.it("OpenMatches.List reads every open match past GetRangeAsync's 200 per call; a limit still caps it", function()
			local clock = SocialFakes.clock(100)
			local registry = OpenMatches.new({ Store = MockMemoryStore.new(clock.Now), Now = clock.Now, Ttl = 30, AdmitTtl = 45, Log = SocialFakes.silentLog() })
			for index = 1, 230 do
				t.expect(registry:Publish(openMatch(index))).toBe(true)
			end
			local seen: { [string]: boolean } = {}
			local distinct = 0
			for _, entry in registry:List(ARCADE) do
				if not seen[entry.PrivateServerId] then
					seen[entry.PrivateServerId] = true
					distinct += 1
				end
			end
			t.expect(distinct).toBe(230) -- it was the first 50
			t.expect(#registry:List(ARCADE)).toBe(230) -- each once
			t.expect(#registry:List(ARCADE, 210)).toBe(210)
			t.expect(#registry:List(ARCADE, 30)).toBe(30)
		end)
	end)

	t.describe("super jump (server_match#29)", function()
		t.it("runs the movement checks before the charge, which holds the body where they left it (S2)", function()
			local world = FakeWorld.new()
			world:Add(1, 1, STATE.KidGround, Vector3.new(0, 0, 40))
			local checked: { number } = {}
			world.Env.CheckNow = function(id: number)
				table.insert(checked, id)
				world.Combatants[id].Feet = Vector3.new(0, 0, 30) -- a teleport the checks pulled back
			end
			t.expect((world.Model:Submit(1, { TargetKind = "Spawn" }))).toBe(true)
			t.expect(checked).toEqual({ 1 })
			t.expect(world:EventsOf(1, "Charge")[1].Event.From).toEqual(Vector3.new(0, 0, 30))
			t.expect((world.Model:GetSession(1) :: any).From).toEqual(Vector3.new(0, 0, 30))
		end)

		t.it("a living jumper handed back mid-flight from outside gets the landing grace; a death does not", function()
			local world = FakeWorld.new()
			world:Add(1, 1, STATE.KidGround, Vector3.new(0, 0, 40))
			world:Add(2, 1, STATE.KidGround, Vector3.new(10, 0, 40))
			world.Model:Submit(1, { TargetKind = "Spawn" })
			world.Model:Submit(2, { TargetKind = "Spawn" })
			world:Advance(JUMP.ChargeTime + 0.3)
			t.expect(world.Combatants[1].State).toBe(STATE.SuperJumpTravel)
			local before = #world.Graces
			t.expect(world:ForceState(1, STATE.KidAir)).toBe(true) -- another system takes the flying jumper back
			t.expect(world.Model:IsJumping(1)).toBe(false)
			t.expect(#world.Graces).toBe(before + 1)
			t.expect(world.Graces[#world.Graces].Id).toBe(1)
			t.expect(world.Graces[#world.Graces].Seconds).toBe(JUMP.LandingGrace)
			t.expect(world:ForceState(2, STATE.Dead)).toBe(true) -- splatted mid-flight
			t.expect(world.Model:IsJumping(2)).toBe(false)
			t.expect(#world.Graces).toBe(before + 1)
		end)

		t.it("the live environment checks players only before a charge and logs a failing IsTrusted (still trusted)", function()
			local SuperJumpAdapter = require(Services.SuperJumpService.Adapter) :: any -- required here: only this case needs it
			local warnings: { string } = {}
			local function note(_self: any, format: string, ...: any)
				table.insert(warnings, string.format(format, ...))
			end
			local logger = {
				Debug = function(_self: any, _format: string, ...: any) end,
				Info = function(_self: any, _format: string, ...: any) end,
				Warn = note,
				Error = note,
				IsEnabled = function(_self: any, _level: any): boolean
					return true
				end,
			}
			local checked: { number } = {}
			local movement = {
				CheckNow = function(_self: any, id: number): boolean
					table.insert(checked, id)
					return true
				end,
				IsTrusted = function(_self: any, _id: number)
					error("validator down", 0)
				end,
			}
			local characters = {
				GetCombatant = function(_self: any, id: number): any
					return { Id = id, Player = if id == 1 then {} else nil } -- 1 is a player, 2 a bot
				end,
			}
			local env = SuperJumpAdapter.live({
				CharacterService = characters,
				SpawnService = {},
				TeamService = {},
				ModeService = {},
				PaintService = {},
				MovementValidationService = movement,
				WeaponService = {},
			}, { Logger = logger })
			env.CheckNow(1)
			env.CheckNow(2)
			t.expect(checked).toEqual({ 1 })
			t.expect(env.IsTrusted(5)).toBe(true) -- fails open, as before
			t.expect(env.IsTrusted(6)).toBe(true)
			local trustWarnings = 0
			for _, line in warnings do
				if string.find(line, "IsTrusted", 1, true) ~= nil then
					trustWarnings += 1
				end
			end
			t.expect(trustWarnings).toBe(1) -- logged, and not on every call
		end)
	end)
end
