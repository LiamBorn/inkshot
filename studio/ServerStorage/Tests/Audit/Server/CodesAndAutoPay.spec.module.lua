--!strict
-- Audit/Server (audit 2026-11-13, round 4, draft R4D):
--   server_match#36 a custom-lobby code's claim in the shared map is short (CodeRegistry.CLAIM_TTL; it was 12 h)
--                   and is claimed again on MatchmakingService's tick while its lobby lives (RefreshCodes, every
--                   CODE_REFRESH s): never renamed ("Taken" keeps the code; an "Error" tries again CODE_RETRY s later).
--                   Closing releases it, also a close that lands while a refresh is in flight, and the shutdown
--                   releases every living lobby's claim (MatchmakingService:Stop -> ReleaseCodes);
--   server_meta#40  MissionsConfig.AutoPayAtRollover, default false (the user's D3 pick: a finished daily left
--                   unclaimed is still lost at the rollover); true: the rollover's one profile write first pays
--                   each finished, unclaimed daily exactly what its claim pays (coins up to CurrencyMax, gems
--                   through Gems.add, Xp.Daily), once; an unfinished one never.
-- Edit mode. MatchmakingService's wiring (the TTL, the tick, Stop) is read from its Source: a plugin / command-bar
-- context only (that case passes without checking elsewhere).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local MissionsConfig = require(ReplicatedStorage.Shared.Config.MissionsConfig)
local MissionsDraw = require(ServerScriptService.Server.Services.MissionsService.MissionsDraw) -- (audit 2026-11-13, round 4: shared#37) server only
local MissionsStore = require(ServerScriptService.Server.Services.MissionsService.MissionsStore) -- (audit 2026-11-13, round 4: shared#37) server only
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local Services = ServerScriptService.Server.Services
local MockMemoryStore = require(Services.PartyService.SocialKit.MockMemoryStore)
local Catalog = require(Services.MatchmakingService.Catalog)
local CodeRegistry = require(Services.MatchmakingService.CodeRegistry)
local CustomLobbyCore = require(Services.MatchmakingService.CustomLobbyCore)
local Gems = require(Services.DataService.Gems)
local MissionsCore = require(Services.MissionsService.MissionsCore)
local Support = require(script.Parent.Parent.Parent.Data.Support)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Parent.Parent.Social.Fakes.SocialFakes)

local CODES_MAP = "Inkwave_LobbyCodes" -- CodeRegistry's shared map
local DAY0 = 1793750400 -- 2026-11-04 00:00 UTC (the Missions spec's day)
local DAY = 20761

------------------------------------------------------------------------------------------------
-- Lobby codes
------------------------------------------------------------------------------------------------

local function sourceOf(instance: Instance): string?
	local ok, source = pcall(function(): any
		return (instance :: any).Source
	end)
	return if ok and type(source) == "string" then source else nil
end

-- The text of `source` from `from` up to `to` (nil when either is missing).
local function between(source: string, from: string, to: string): string?
	local first = string.find(source, from, 1, true)
	if first == nil then
		return nil
	end
	local last = string.find(source, to, first + #from, true)
	if last == nil then
		return nil
	end
	return string.sub(source, first, last - 1)
end

local function registry(store: any, jobId: string): CodeRegistry.CodeRegistry
	return CodeRegistry.newMemoryStore({
		Store = store,
		JobId = jobId,
		PlaceId = 1,
		Ttl = CodeRegistry.CLAIM_TTL,
		Log = SocialFakes.silentLog(),
	})
end

-- A lobby server's CustomLobbyCore on `codes`, wired as MatchmakingService wires it: the Closed hook releases the code.
local function lobbyCore(codes: CodeRegistry.CodeRegistry, clock: SocialFakes.Clock): CustomLobbyCore.CustomLobbyCore
	return CustomLobbyCore.new({
		Now = clock.Now,
		Rng = Random.new(7),
		Catalog = Catalog.static({
			Modes = { TurfWar = { TeamCount = 2, MaxPerTeam = 4, MaxPlayers = 8 } },
			Maps = { TurfWar = { "SpecArena" } },
			Weapons = {},
		}),
		Codes = codes,
		Publish = function() end,
		Launch = function(): (boolean, string?, boolean?)
			return false, "unused", nil
		end,
		Closed = function(lobbyId: string)
			if codes.Kind == "MemoryStore" then
				task.spawn(codes.ReleaseAsync, codes, lobbyId)
			end
		end,
		Log = SocialFakes.silentLog(),
	})
end

-- Which server holds `code` in the shared map (nil: nobody).
local function holder(store: any, code: string): string?
	local value = store:GetSortedMap(CODES_MAP):GetAsync(code)
	return if type(value) == "table" then value.JobId else nil
end

-- A MockMemoryStore whose UpdateAsync first runs hook.Before (once set): what happens while a claim is on its way.
local function beforeUpdate(inner: any, hook: { Before: (() -> ())? }): any
	local store = {}
	function store.GetSortedMap(_self: any, name: string): any
		local map = inner:GetSortedMap(name)
		local wrapper = {}
		function wrapper.UpdateAsync(_wrapper: any, key: string, transform: any, expiration: number): any
			local before = hook.Before
			if before ~= nil then
				before()
			end
			return map:UpdateAsync(key, transform, expiration)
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

------------------------------------------------------------------------------------------------
-- Daily missions
------------------------------------------------------------------------------------------------

type MissionsEnv = { Server: Support.Harness, Clock: Support.FakeClock, Core: MissionsCore.Core, GemCalls: { number } }

-- MissionsCore on Data.Support's ProfileManager, wired as the Missions spec wires it; autoPay nil = the live config.
local function missionsEnv(autoPay: boolean?): MissionsEnv
	local clock = Support.fakeClock(DAY0 + 5 * 3600)
	local server = Support.harness({ Clock = clock })
	local config = table.clone(MissionsConfig) :: any
	if autoPay ~= nil then
		config.AutoPayAtRollover = autoPay
	end
	local gemCalls: { number } = {}
	local core = MissionsCore.new({
		Data = Support.dataAdapter(server.Manager, nil, {}),
		Now = clock.Now,
		Rotation = function(): any
			return { Modes = { TeamDeathmatch = true, CaptureTheFlag = true }, JumpPads = true }
		end,
		Gems = {
			check = Gems.check,
			add = function(profile: any, amount: number): (boolean, string?)
				table.insert(gemCalls, amount)
				return Gems.add(profile, amount)
			end,
		},
		Config = config,
		MaxOwnedItems = 500,
		CurrencyMax = ProgressionConfig.CurrencyMax,
	})
	return { Server = server, Clock = clock, Core = core, GemCalls = gemCalls }
end

-- A player whose day DAY holds the Missions spec's six challenges, none started.
local function join(env: MissionsEnv, userId: number): any
	local player = Support.load(env.Server, userId)
	local slots: { any } = {}
	for _, template in { "Splats", "Turf", "HeadHits", "Damage", "CoinsEarned", "JumpPads" } do
		table.insert(slots, MissionsDraw.makeSlot(template, nil) :: any)
	end
	Support.set(env.Server, player, {
		Missions = MissionsStore.new(DAY, slots, {}, { Season = MissionsConfig.Track.Season, Xp = 0, Claimed = {} }),
	})
	return player
end

local function data(env: MissionsEnv, player: any): any
	return env.Server.Manager:GetData(player)
end

local function revision(env: MissionsEnv, player: any): number
	local profile = env.Server.Manager:Get(player)
	return if profile ~= nil then profile.Revision else -1
end

return function(t: TestKit.Context)
	t.describe("lobby code claims (server_match#36)", function()
		t.it("a claim lives CodeRegistry.CLAIM_TTL, short (it was 12 h): a code not claimed again comes free", function()
			t.expect(CodeRegistry.CLAIM_TTL).toBeLessThanOrEqual(30 * 60)
			-- a few refreshes per claim lifetime
			t.expect(CustomLobbyCore.CODE_REFRESH * 3).toBeLessThanOrEqual(CodeRegistry.CLAIM_TTL)
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			t.expect(registry(store, "A"):ClaimAsync("BCEFG")).toBe("Claimed")
			clock.Advance(CodeRegistry.CLAIM_TTL - 1)
			t.expect(holder(store, "BCEFG")).toBe("A")
			clock.Advance(2)
			t.expect(holder(store, "BCEFG")).toBeNil() -- a server that went away no longer holds its codes for 12 h
		end)

		t.it("a living lobby's claim is made again on the tick when due: it outlives CLAIM_TTL, same code", function()
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			local core = lobbyCore(registry(store, "A"), clock)
			local code = core:Create(SocialFakes.players().Add(1)) :: string
			t.expect(core:ConfirmCodeAsync(code)).toBe(code) -- the first claim (MatchmakingService's Created hook)
			local calls = store:GetCallCount()
			clock.Advance(CustomLobbyCore.CODE_REFRESH - 1)
			t.expect(core:RefreshCodes()).toEqual({}) -- not due yet: no MemoryStore call
			t.expect(store:GetCallCount()).toBe(calls)
			local claims, lapsed = 0, 0
			for _ = 1, 3 * CodeRegistry.CLAIM_TTL do -- the 1 s tick for three claim lifetimes
				clock.Advance(1)
				claims += #core:RefreshCodes()
				if holder(store, code) ~= "A" then
					lapsed += 1
				end
			end
			t.expect(lapsed).toBe(0)
			local everyRefresh = math.ceil(3 * CodeRegistry.CLAIM_TTL / CustomLobbyCore.CODE_REFRESH)
			t.expect(claims).toBe(everyRefresh) -- once per CODE_REFRESH, not every tick
			t.expect(core:GetLobbyIds()).toEqual({ code }) -- never renamed
		end)

		t.it("never renames: an Error retries CODE_RETRY s later; a Taken (another server holds it) keeps the code", function()
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			local core = lobbyCore(registry(store, "A"), clock)
			local code = core:Create(SocialFakes.players().Add(1)) :: string
			t.expect(core:ConfirmCodeAsync(code)).toBe(code)
			store:SetFailureHook(function(): string?
				return "down"
			end)
			clock.Advance(CustomLobbyCore.CODE_REFRESH)
			t.expect(core:RefreshCodes()).toEqual({ code }) -- an Error
			clock.Advance(CustomLobbyCore.CODE_RETRY - 1)
			t.expect(core:RefreshCodes()).toEqual({}) -- no retry before CODE_RETRY (not every tick)
			clock.Advance(1)
			t.expect(core:RefreshCodes()).toEqual({ code }) -- tried again: still an Error
			store:SetFailureHook(nil)
			clock.Advance(CustomLobbyCore.CODE_RETRY)
			t.expect(core:RefreshCodes()).toEqual({ code }) -- claimed
			clock.Advance(1)
			t.expect(core:RefreshCodes()).toEqual({}) -- the next one is CODE_REFRESH away
			t.expect(holder(store, code)).toBe("A")
			t.expect(core:GetLobbyIds()).toEqual({ code })
			-- our claim lapsed and another server took the code meanwhile
			store:GetSortedMap(CODES_MAP):RemoveAsync(code)
			t.expect(registry(store, "B"):ClaimAsync(code)).toBe("Claimed")
			clock.Advance(CustomLobbyCore.CODE_REFRESH)
			t.expect(core:RefreshCodes()).toEqual({ code }) -- a Taken
			t.expect(core:GetLobbyIds()).toEqual({ code }) -- the lobby keeps its code (only the first claim renames)
			t.expect(holder(store, code)).toBe("B") -- and B keeps its claim
			clock.Advance(1)
			t.expect(core:RefreshCodes()).toEqual({}) -- not every tick: CODE_REFRESH later
		end)

		t.it("closing releases the claim, also when the lobby closed while its refresh was on its way", function()
			local clock = SocialFakes.clock()
			local inner = MockMemoryStore.new(clock.Now)
			local hook: { Before: (() -> ())? } = { Before = nil }
			local core = lobbyCore(registry(beforeUpdate(inner, hook), "A"), clock)
			local players = SocialFakes.players()
			local host = players.Add(1)
			local code = core:Create(host) :: string
			t.expect(core:ConfirmCodeAsync(code)).toBe(code)
			t.expect(holder(inner, code)).toBe("A")
			-- the host closes the room while the refresh's claim is on its way: the close's release lands first, then
			-- the claim
			local closed: boolean, heldAfterClose: string? = false, "unset"
			hook.Before = function()
				hook.Before = nil
				closed = (core:Close(host))
				heldAfterClose = holder(inner, code)
			end
			clock.Advance(CustomLobbyCore.CODE_REFRESH)
			t.expect(core:RefreshCodes()).toEqual({ code })
			t.expect(closed).toBe(true)
			t.expect(heldAfterClose).toBeNil() -- the Closed hook's release
			t.expect(core:GetLobby(code)).toBeNil()
			t.expect(holder(inner, code)).toBeNil() -- released again: the late claim would have stayed CLAIM_TTL
			-- an ordinary close
			local guest = players.Add(2)
			local other = core:Create(guest) :: string
			t.expect(core:ConfirmCodeAsync(other)).toBe(other)
			t.expect(holder(inner, other)).toBe("A")
			t.expect((core:Close(guest))).toBe(true)
			t.expect(holder(inner, other)).toBeNil()
		end)

		t.it("the shutdown (MatchmakingService:Stop) releases every living lobby's claim; none is made again", function()
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			local core = lobbyCore(registry(store, "A"), clock)
			local players = SocialFakes.players()
			local first = core:Create(players.Add(1)) :: string
			local second = core:Create(players.Add(2)) :: string
			t.expect(core:ConfirmCodeAsync(first)).toBe(first)
			t.expect(core:ConfirmCodeAsync(second)).toBe(second)
			local released = core:ReleaseCodes()
			table.sort(released)
			local both = { first, second }
			table.sort(both)
			t.expect(released).toEqual(both)
			t.expect(holder(store, first)).toBeNil()
			t.expect(holder(store, second)).toBeNil()
			t.expect(core:CountLobbies()).toBe(2) -- the rooms end with the server
			clock.Advance(CustomLobbyCore.CODE_REFRESH)
			t.expect(core:RefreshCodes()).toEqual({})
			t.expect(holder(store, first)).toBeNil()
			-- one server's own registry (phase 1) shares nothing: both do nothing
			local codes = CodeRegistry.newLocal()
			local single = lobbyCore(codes, clock)
			local only = single:Create(players.Add(3)) :: string
			clock.Advance(CustomLobbyCore.CODE_REFRESH)
			t.expect(single:RefreshCodes()).toEqual({})
			t.expect(single:ReleaseCodes()).toEqual({})
			t.expect(codes:IsTaken(only)).toBe(true)
		end)

		t.it("MatchmakingService: CLAIM_TTL, RefreshCodes on the tick, ReleaseCodes in Stop (its Source)", function()
			local source = sourceOf(Services.MatchmakingService)
			if source == nil then
				return -- Source is readable only from a plugin / command-bar context
			end
			t.expect((string.find(source, "Ttl = CodeRegistry.CLAIM_TTL", 1, true))).never.toBeNil()
			t.expect((string.find(source, "Ttl = 43200", 1, true))).toBeNil()
			local tick = between(source, "local function tick()", "local function spawnLoop(") or ""
			local stopFrom = "function MatchmakingService:Stop()"
			local stop = between(source, stopFrom, "function MatchmakingService:CreateCustomLobby(") or ""
			t.expect((string.find(tick, "current:RefreshCodes()", 1, true))).never.toBeNil()
			t.expect((string.find(stop, "current:ReleaseCodes()", 1, true))).never.toBeNil()
		end)
	end)

	t.describe("daily missions at the rollover (server_meta#40)", function()
		t.it("off (the default, D3): a finished daily left unclaimed is still lost at the rollover", function()
			t.expect(MissionsConfig.AutoPayAtRollover).toBe(false)
			local env = missionsEnv(nil)
			local player = join(env, 4001)
			assert(env.Core:Complete(player, 1))
			local before = data(env, player)
			env.Clock.Time = DAY0 + 86400 + 2
			t.expect((env.Core:Ensure(player))).toBe(true)
			local after = data(env, player)
			t.expect(after.Missions.Day).toBe(DAY + 1)
			t.expect(after.Missions.Daily[1].Progress).toBe(0) -- redrawn
			t.expect(after.Currency).toBe(before.Currency)
			t.expect(Gems.get(after)).toBe(Gems.get(before))
			t.expect(after.Missions.Track.Xp).toBe(before.Missions.Track.Xp)
			t.expect(env.GemCalls).toEqual({})
		end)

		t.it("on: the rollover's one write pays a finished, unclaimed daily exactly its claim's reward, once", function()
			local env = missionsEnv(true)
			local player = join(env, 4002)
			assert(env.Core:Complete(player, 1)) -- finished, left unclaimed
			assert(env.Core:Complete(player, 2))
			t.expect((env.Core:Claim(player, "Daily", 2))).toBe(true) -- claimed by hand: paid then
			assert(env.Core:SetProgress(player, 3, 1)) -- started, unfinished
			local before = data(env, player)
			local done = before.Missions.Daily[1]
			table.clear(env.GemCalls)
			local rev = revision(env, player)
			env.Clock.Time = DAY0 + 86400 + 2
			t.expect((env.Core:Ensure(player))).toBe(true)
			t.expect(revision(env, player)).toBe(rev + 1) -- one write: the pay and the redraw together
			local after = data(env, player)
			t.expect(after.Missions.Day).toBe(DAY + 1)
			t.expect(done.Coins).toBe(MissionsConfig.DailyReward.Coins)
			t.expect(done.Gems).toBe(MissionsConfig.DailyReward.Gems)
			-- slot 1 only: not 2 (claimed by hand), not 3 (unfinished)
			t.expect(after.Currency).toBe(before.Currency + done.Coins)
			t.expect(Gems.get(after)).toBe(Gems.get(before) + done.Gems)
			t.expect(env.GemCalls).toEqual({ done.Gems }) -- through Gems.add, as a claim
			t.expect(after.Missions.Track.Xp).toBe(before.Missions.Track.Xp + MissionsConfig.Xp.Daily)
			for _, entry in after.Missions.Daily do
				t.expect(entry.Progress).toBe(0)
				t.expect(entry.Claimed).toBe(false)
			end
			-- never twice: the same day writes nothing more, the next rollover (nothing finished) pays nothing
			t.expect((env.Core:Ensure(player))).toBe(true)
			t.expect(revision(env, player)).toBe(rev + 1)
			env.Clock.Time = DAY0 + 2 * 86400 + 2
			t.expect((env.Core:Ensure(player))).toBe(true)
			local later = data(env, player)
			t.expect(later.Missions.Day).toBe(DAY + 2)
			t.expect(later.Currency).toBe(after.Currency)
			t.expect(Gems.get(later)).toBe(Gems.get(after))
			t.expect(later.Missions.Track.Xp).toBe(after.Missions.Track.Xp)
			t.expect(env.GemCalls).toEqual({ done.Gems })
		end)

		t.it("on: coins stop at CurrencyMax as a claim's; a CLAIM across midnight finds the old slot paid once", function()
			local env = missionsEnv(true)
			local player = join(env, 4003)
			assert(env.Core:Complete(player, 1))
			Support.set(env.Server, player, { Currency = ProgressionConfig.CurrencyMax - 100 })
			local before = data(env, player)
			env.Clock.Time = DAY0 + 86400 + 2
			local ok, result = env.Core:Claim(player, "Daily", 1) -- yesterday's slot 1, claimed just after 00:00 UTC
			t.expect(ok).toBe(false)
			t.expect(result.Reason).toBe("NotDone") -- slot 1 is today's new challenge now
			local after = data(env, player)
			t.expect(after.Missions.Day).toBe(DAY + 1)
			t.expect(after.Currency).toBe(ProgressionConfig.CurrencyMax) -- 250 more, clamped as a claim's
			t.expect(Gems.get(after)).toBe(Gems.get(before) + MissionsConfig.DailyReward.Gems)
			t.expect(after.Missions.Track.Xp).toBe(before.Missions.Track.Xp + MissionsConfig.Xp.Daily)
			t.expect((env.Core:Claim(player, "Daily", 1))).toBe(false)
			t.expect(Gems.get(data(env, player))).toBe(Gems.get(after))
			t.expect(env.GemCalls).toEqual({ MissionsConfig.DailyReward.Gems })
		end)
	end)
end
