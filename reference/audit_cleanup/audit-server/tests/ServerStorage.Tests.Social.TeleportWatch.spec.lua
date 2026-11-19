--!strict
-- TeleportWatch (matchmaking 2026-10-20, BACKEND D2 / F5; reference/matchmaking/build/CONTRACT.md): a teleport that
-- fails late (TeleportInitFailed) or throws is retried — Flooded after 5 s, Failure after 1 s, at most TeleportRetries,
-- only while the match server can still take the player — then given up (MatchmakingService re-queues the player with
-- the original search start); players it did not send are ignored; a player sent back to a lobby is retried until it
-- works and kicked after 60 s; a player who left is forgotten.

local ServerScriptService = game:GetService("ServerScriptService")

local TeleportWatch = require(ServerScriptService.Server.Services.MatchmakingService.TeleportWatch)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Fakes.SocialFakes)

type World = {
	Clock: SocialFakes.Clock,
	Players: SocialFakes.PlayerDirectory,
	Calls: { { Kind: string, UserIds: { number }, PlaceId: number, AccessCode: string?, Data: any } },
	Fail: boolean, -- the adapter answers false (TeleportAsync threw 3 times)
	Timers: { { At: number, Fn: () -> () } },
	Retries: { { UserId: number, Reason: string } },
	GaveUp: { { UserId: number, Reason: string, QueueId: string?, EnqueuedAt: number? } },
	Kicks: { number },
	Watch: TeleportWatch.TeleportWatch,
}

local function world(options: { [string]: any }?): World
	local w: any = {
		Clock = SocialFakes.clock(),
		Players = SocialFakes.players(),
		Calls = {},
		Fail = false,
		Timers = {},
		Retries = {},
		GaveUp = {},
		Kicks = {},
	}
	local function ids(players: { Player }): { number }
		local list = {}
		for _, player in players do
			table.insert(list, player.UserId)
		end
		return list
	end
	local adapter = {
		TeleportToReserved = function(_self: any, players: { Player }, placeId: number, accessCode: string, data: any)
			table.insert(w.Calls, { Kind = "Reserved", UserIds = ids(players), PlaceId = placeId, AccessCode = accessCode, Data = data })
			return not w.Fail, if w.Fail then "boom" else nil
		end,
		TeleportToPlace = function(_self: any, players: { Player }, placeId: number, data: any)
			table.insert(w.Calls, { Kind = "Place", UserIds = ids(players), PlaceId = placeId, Data = data })
			return not w.Fail, if w.Fail then "boom" else nil
		end,
	}
	local base: any = {
		Teleport = adapter,
		Now = w.Clock.Now,
		Retries = 3,
		RosterWait = 20,
		Delay = function(seconds: number, fn: () -> ())
			table.insert(w.Timers, { At = w.Clock.Now() + seconds, Fn = fn })
		end,
		Spawn = function(fn: () -> ())
			fn()
		end,
		OnRetry = function(players: { Player }, _pending: any, reason: string)
			for _, player in players do
				table.insert(w.Retries, { UserId = player.UserId, Reason = reason })
			end
		end,
		OnGiveUp = function(player: Player, pending: any, reason: string)
			table.insert(w.GaveUp, { UserId = player.UserId, Reason = reason, QueueId = pending.QueueId, EnqueuedAt = pending.EnqueuedAt })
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

local function toMatch(w: World, players: { Player }, extra: { [string]: any }?): TeleportWatch.Request
	local enqueued: { [number]: number } = {}
	for _, player in players do
		enqueued[player.UserId] = 900 + player.UserId
	end
	local request: any = {
		Kind = "ToMatch",
		Players = players,
		PlaceId = 777,
		AccessCode = "code-1",
		Data = { Kind = "Match", MatchId = "M1", SentAt = w.Clock.Now() },
		QueueId = "Duels2v2",
		EnqueuedAt = enqueued,
	}
	for key, value in extra or {} do
		request[key] = value
	end
	return request
end

return function(t: TestKit.Context)
	t.describe("classify", function()
		t.it("retries Flooded after 5 s and Failure after 1 s; IsTeleporting is no failure; the rest is final", function()
			local verdict, after = TeleportWatch.classify(Enum.TeleportResult.Flooded)
			t.expect(verdict).toBe("Retry")
			t.expect(after).toBe(5)
			verdict, after = TeleportWatch.classify(Enum.TeleportResult.Failure)
			t.expect(verdict).toBe("Retry")
			t.expect(after).toBe(1)
			t.expect((TeleportWatch.classify(Enum.TeleportResult.IsTeleporting))).toBe("Ignore")
			for _, final in { Enum.TeleportResult.Unauthorized, Enum.TeleportResult.GameNotFound, Enum.TeleportResult.GameEnded, Enum.TeleportResult.GameFull } do
				t.expect((TeleportWatch.classify(final))).toBe("Final")
			end
		end)
	end)

	t.describe("to a match", function()
		t.it("sends the group once with the access code and the TeleportData", function()
			local w = world()
			local a, b = w.Players.Add(1), w.Players.Add(2)
			t.expect(w.Watch:Send(toMatch(w, { a, b }))).toBe(true)
			t.expect(#w.Calls).toBe(1)
			t.expect(w.Calls[1].Kind).toBe("Reserved")
			t.expect(w.Calls[1].UserIds).toEqual({ 1, 2 })
			t.expect(w.Calls[1].AccessCode).toBe("code-1")
			t.expect(w.Calls[1].Data.MatchId).toBe("M1")
			t.expect(w.Watch:Count()).toBe(2)
			w.Watch:Forget(a) -- teleported: gone from this server
			t.expect(w.Watch:GetPending(1)).toBeNil()
			t.expect(w.Watch:Count()).toBe(1)
		end)

		t.it("retries a late Failure after 1 s and a Flooded after 5 s, alone, with OnRetry each time", function()
			local w = world()
			local a, b = w.Players.Add(1), w.Players.Add(2)
			w.Watch:Send(toMatch(w, { a, b }))
			w.Watch:HandleInitFailed(a, Enum.TeleportResult.Failure, "oops")
			t.expect(w.Retries).toEqual({ { UserId = 1, Reason = "Failure" } })
			advance(w, 0.9)
			t.expect(#w.Calls).toBe(1)
			advance(w, 0.2)
			t.expect(#w.Calls).toBe(2)
			t.expect(w.Calls[2].UserIds).toEqual({ 1 })
			w.Watch:HandleInitFailed(b, Enum.TeleportResult.Flooded, "busy")
			advance(w, 4.9)
			t.expect(#w.Calls).toBe(2)
			advance(w, 0.2)
			t.expect(w.Calls[3].UserIds).toEqual({ 2 })
			t.expect(w.Watch:GetPending(2).Attempts).toBe(2)
		end)

		t.it("gives up after TeleportRetries retries with the playlist and the original search start", function()
			local w = world()
			local a = w.Players.Add(1)
			w.Watch:Send(toMatch(w, { a }))
			for _ = 1, 3 do
				w.Watch:HandleInitFailed(a, Enum.TeleportResult.Failure, "oops")
				advance(w, 1.1)
			end
			t.expect(#w.Calls).toBe(4) -- the send + 3 retries
			t.expect(#w.GaveUp).toBe(0)
			w.Watch:HandleInitFailed(a, Enum.TeleportResult.Failure, "oops")
			t.expect(w.GaveUp).toEqual({ { UserId = 1, Reason = "Failure", QueueId = "Duels2v2", EnqueuedAt = 901 } })
			t.expect(w.Watch:GetPending(1)).toBeNil()
		end)

		t.it("gives up at once on a final result, and when the match server's roster wait would be over", function()
			local w = world()
			local a, b = w.Players.Add(1), w.Players.Add(2)
			w.Watch:Send(toMatch(w, { a, b }))
			w.Watch:HandleInitFailed(a, Enum.TeleportResult.GameFull, "full")
			t.expect(w.GaveUp[1].UserId).toBe(1)
			t.expect(w.GaveUp[1].Reason).toBe("GameFull")
			advance(w, 16)
			w.Watch:HandleInitFailed(b, Enum.TeleportResult.Flooded, "busy") -- 16 + 5 > 20: too late
			t.expect(w.GaveUp[2].UserId).toBe(2)
			t.expect(#w.Calls).toBe(1)
		end)

		t.it("an arcade late join may retry within its own deadline", function()
			local w = world()
			local a = w.Players.Add(1)
			w.Watch:Send(toMatch(w, { a }, { Deadline = 45 }))
			advance(w, 30)
			w.Watch:HandleInitFailed(a, Enum.TeleportResult.Flooded, "busy")
			advance(w, 5.1)
			t.expect(#w.Calls).toBe(2)
			t.expect(#w.GaveUp).toBe(0)
		end)

		t.it("a send whose TeleportAsync threw counts as a Failure and retries", function()
			local w = world()
			local a = w.Players.Add(1)
			w.Fail = true
			t.expect(w.Watch:Send(toMatch(w, { a }))).toBe(false)
			t.expect(w.Retries).toEqual({ { UserId = 1, Reason = "Failure" } })
			w.Fail = false
			advance(w, 1.1)
			t.expect(#w.Calls).toBe(2)
		end)

		t.it("ignores players it did not send, IsTeleporting, and a player who left", function()
			local w = world()
			local a, stranger = w.Players.Add(1), w.Players.Add(9)
			w.Watch:Send(toMatch(w, { a }))
			w.Watch:HandleInitFailed(stranger, Enum.TeleportResult.Failure, "not ours")
			w.Watch:HandleInitFailed(a, Enum.TeleportResult.IsTeleporting, "on its way")
			advance(w, 10)
			t.expect(#w.Calls).toBe(1)
			t.expect(#w.Retries).toBe(0)
			w.Watch:HandleInitFailed(a, Enum.TeleportResult.Failure, "oops")
			w.Watch:Forget(a)
			advance(w, 2)
			t.expect(#w.Calls).toBe(1) -- the scheduled retry finds nobody to send
		end)
	end)

	t.describe("back to a lobby", function()
		t.it("keeps retrying every 5 s, even on a final result, and kicks after 60 s", function()
			local w = world()
			local a = w.Players.Add(1)
			w.Watch:Send({ Kind = "ToLobby", Players = { a }, PlaceId = 555, Data = { Kind = "Return", Reason = "MatchEnded" } })
			t.expect(w.Calls[1].Kind).toBe("Place")
			w.Watch:HandleInitFailed(a, Enum.TeleportResult.GameNotFound, "gone")
			advance(w, 5.1)
			t.expect(#w.Calls).toBe(2)
			t.expect(#w.Retries).toBe(0) -- OnRetry is for teleports to a match (the banner)
			for _ = 1, 20 do
				w.Watch:HandleInitFailed(a, Enum.TeleportResult.Failure, "oops")
				advance(w, 5.1)
			end
			t.expect(w.Kicks).toEqual({ 1 })
			t.expect(w.Watch:GetPending(1)).toBeNil()
		end)
	end)
end
