--!strict
-- Audit/Server (2026-11-14, round 6: server_match#37): every matchmaking teleport through TeleportWatch, a switch whose
-- default keeps today's behaviour (QueueConfig.Matchmaking.WatchAllTeleports = false). The parts it turns on, each on
-- fakes: TeleportWatch:Track (a teleport sent elsewhere, registered without a send, a late failure retried), the
-- reserved Launcher's Watch (a sent custom-lobby teleport tracked, Launch's answer unchanged) and LobbyGiveUpTimer (a
-- "ToLobby" send still pending LobbyGiveUp later is given up even when no failure was reported; Forget cancels it).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Services = ServerScriptService.Server.Services
local Launcher = require(Services.MatchmakingService.Launcher)
local TeleportAdapter = require(Services.MatchmakingService.TeleportAdapter)
local TeleportWatch = require(Services.MatchmakingService.TeleportWatch)
local MockMemoryStore = require(Services.PartyService.SocialKit.MockMemoryStore)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Parent.Parent.Social.Fakes.SocialFakes)

type World = {
	Clock: SocialFakes.Clock,
	Players: SocialFakes.PlayerDirectory,
	Calls: { { Kind: string, UserIds: { number }, PlaceId: number, AccessCode: string?, Data: any } },
	Timers: { { At: number, Fn: () -> () } },
	Kicks: { number },
	Watch: TeleportWatch.TeleportWatch,
}

-- The TeleportWatch spec's world: a recording adapter, a fake clock, timers run by `advance`.
local function world(options: { [string]: any }?): World
	local w: any = { Clock = SocialFakes.clock(), Players = SocialFakes.players(), Calls = {}, Timers = {}, Kicks = {} }
	local function ids(players: { Player }): { number }
		local list = {}
		for _, player in players do
			table.insert(list, player.UserId)
		end
		return list
	end
	local base: any = {
		Teleport = {
			TeleportToReserved = function(_self: any, players: { Player }, placeId: number, accessCode: string, data: any)
				table.insert(w.Calls, { Kind = "Reserved", UserIds = ids(players), PlaceId = placeId, AccessCode = accessCode, Data = data })
				return true, nil
			end,
			TeleportToPlace = function(_self: any, players: { Player }, placeId: number, data: any)
				table.insert(w.Calls, { Kind = "Place", UserIds = ids(players), PlaceId = placeId, Data = data })
				return true, nil
			end,
		},
		Now = w.Clock.Now,
		Retries = 3,
		RosterWait = 20,
		Delay = function(seconds: number, fn: () -> ())
			table.insert(w.Timers, { At = w.Clock.Now() + seconds, Fn = fn })
		end,
		Spawn = function(fn: () -> ())
			fn()
		end,
		Kick = function(player: Player, _message: string)
			table.insert(w.Kicks, player.UserId)
		end,
		Log = SocialFakes.silentLog(),
	}
	for key, value in options or {} do
		base[key] = value
	end
	w.Watch = TeleportWatch.new(base)
	return w
end

-- Advances the fake clock by `seconds`, running the timers that come due (in order).
local function advance(w: World, seconds: number)
	local target = w.Clock.Now() + seconds
	while true do
		table.sort(w.Timers, function(a, b)
			return a.At < b.At
		end)
		local nextTimer = w.Timers[1]
		if nextTimer == nil or nextTimer.At > target then
			break
		end
		table.remove(w.Timers, 1)
		w.Clock.Advance(nextTimer.At - w.Clock.Now())
		nextTimer.Fn()
	end
	w.Clock.Advance(target - w.Clock.Now())
end

-- A reserved-server Launcher on the mock adapter and a mock MemoryStore, with `watch` (nil = today).
local function reserved(w: World, adapter: any, watch: any): Launcher.Launcher
	return Launcher.reservedServer({
		Teleport = adapter,
		Store = MockMemoryStore.new(w.Clock.Now),
		MatchPlaceId = 777,
		RecordTtl = 600,
		Now = w.Clock.Now,
		RecordRetryDelay = 0,
		Log = SocialFakes.silentLog(),
		Watch = watch,
	})
end

local function customRequest(players: { Player }): any
	local userIds: { number } = {}
	for _, player in players do
		table.insert(userIds, player.UserId)
	end
	return {
		Kind = "Custom",
		MatchId = "C1",
		Settings = { ModeId = "TurfWar", MapId = "SpecArena", BotFill = true, Ranked = false, TeamAssignments = { [1] = 1, [2] = 2 } },
		UserIds = userIds,
		Players = players,
	}
end

return function(t: TestKit.Context)
	t.describe("every matchmaking teleport through TeleportWatch (server_match#37)", function()
		t.it("is off today", function()
			t.expect(QueueConfig.Matchmaking.WatchAllTeleports).toBe(false)
		end)

		t.it("Track registers a teleport sent elsewhere without sending it; a late Failure is retried alone", function()
			local w = world()
			local a, b = w.Players.Add(1), w.Players.Add(2)
			w.Watch:Track({ Kind = "ToMatch", Players = { a, b }, PlaceId = 777, AccessCode = "code-1", Data = { MatchId = "C1" } })
			t.expect(#w.Calls).toBe(0)
			t.expect(w.Watch:Count()).toBe(2)
			t.expect(w.Watch:GetPending(1).Attempts).toBe(1)
			w.Watch:HandleInitFailed(a, Enum.TeleportResult.Failure, "late")
			advance(w, 1.1)
			t.expect(#w.Calls).toBe(1)
			t.expect(w.Calls[1].UserIds).toEqual({ 1 })
			t.expect(w.Calls[1].AccessCode).toBe("code-1")
			t.expect(w.Calls[1].Data.MatchId).toBe("C1")
			w.Watch:Forget(b) -- teleported: gone from this server
			t.expect(w.Watch:GetPending(2)).toBeNil()
		end)

		t.it("the Launcher's Watch tracks a sent custom-lobby teleport; Launch answers as before", function()
			local w = world()
			local a, b = w.Players.Add(1), w.Players.Add(2)
			local plain = TeleportAdapter.mock()
			local okPlain, resultPlain, reasonPlain = reserved(w, plain, nil):Launch(customRequest({ a, b }))
			local watched = TeleportAdapter.mock()
			local ok, result, reason = reserved(w, watched, w.Watch):Launch(customRequest({ a, b }))
			t.expect(ok).toBe(okPlain)
			t.expect(reason).toBe(reasonPlain)
			t.expect(ok).toBe(true)
			t.expect((result :: any).Teleporting).toBe((resultPlain :: any).Teleporting)
			t.expect(#watched.Teleports).toBe(1) -- the launch sent it itself, once
			t.expect(watched.Teleports[1].Data).toEqual({ MatchId = "C1" })
			t.expect(w.Watch:Count()).toBe(2)
			local entry = w.Watch:GetPending(1) :: any
			t.expect(entry.Kind).toBe("ToMatch")
			t.expect(entry.AccessCode).toBe((result :: any).AccessCode)
			-- a late failure is retried through the watch
			w.Watch:HandleInitFailed(a, Enum.TeleportResult.Failure, "late")
			advance(w, 1.1)
			t.expect(#w.Calls).toBe(1)
			t.expect(w.Calls[1].AccessCode).toBe((result :: any).AccessCode)
		end)

		t.it("an immediate custom-lobby teleport failure is not tracked (the lobby handles it)", function()
			local w = world()
			local a = w.Players.Add(1)
			local offline = TeleportAdapter.mock()
			offline.FailTeleport = "offline"
			local ok, _, reason = reserved(w, offline, w.Watch):Launch(customRequest({ a }))
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("TeleportFailed")
			t.expect(w.Watch:Count()).toBe(0)
		end)

		t.it("LobbyGiveUpTimer: a ToLobby send still pending LobbyGiveUp later is given up (kicked); Forget cancels it", function()
			local w = world({ LobbyGiveUpTimer = true })
			local a, b = w.Players.Add(1), w.Players.Add(2)
			w.Watch:Send({ Kind = "ToLobby", Players = { a, b }, PlaceId = 555, Data = { Kind = "Return", Reason = "MatchEnded" } })
			t.expect(#w.Calls).toBe(1)
			advance(w, 59)
			t.expect(w.Kicks).toEqual({})
			w.Watch:Forget(b) -- b left (teleported)
			advance(w, 1.1)
			t.expect(w.Kicks).toEqual({ 1 })
			t.expect(w.Watch:GetPending(1)).toBeNil()
		end)

		t.it("off (today): no timer, so a ToLobby send nothing reported on stays pending", function()
			local w = world()
			local a = w.Players.Add(1)
			w.Watch:Send({ Kind = "ToLobby", Players = { a }, PlaceId = 555, Data = { Kind = "Return", Reason = "MatchEnded" } })
			advance(w, 120)
			t.expect(w.Kicks).toEqual({})
			t.expect(w.Watch:GetPending(1)).never.toBeNil()
			t.expect(#w.Timers).toBe(0)
		end)
	end)
end
