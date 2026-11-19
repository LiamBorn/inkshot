--!strict
-- Audit/Server (2026-11-14, round 8 C: soft shutdown; reference/audit_cleanup/soft_shutdown): on an update or a developer
-- shutdown a public lobby server's saved players are teleported to a fresh server, AFTER the profile saves (ShutdownChain
-- calls ServerScriptService.Server.SoftShutdown once every Stop, DataService's included, has run), through the real
-- TeleportWatch over TeleportAdapter.mock(). Match and private servers and every other close reason keep today's
-- shutdown; a teleport that keeps failing falls back to today's; the whole thing stays inside the chain's Deadline. The
-- switch is off by default. Fake units and players, real threads, small budgets.

local ServerScriptService = game:GetService("ServerScriptService")

local ShutdownChain = require(ServerScriptService.Server.ShutdownChain)
local SoftShutdown = require(ServerScriptService.Server.SoftShutdown)
local TeleportAdapter = require(ServerScriptService.Server.Services.MatchmakingService.TeleportAdapter)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

type Log = { started: number, events: { { Name: string, At: number } } }

local function newLog(): Log
	return { started = os.clock(), events = {} }
end

local function mark(log: Log, name: string)
	table.insert(log.events, { Name = name, At = os.clock() - log.started })
end

local function at(log: Log, name: string): number
	for _, event in log.events do
		if event.Name == name then
			return event.At
		end
	end
	return math.huge
end

local function unit(log: Log, name: string): any
	return {
		Name = name,
		Stop = function()
			mark(log, name)
		end,
	}
end

-- DataService's stand-in: its Stop "saves" (yields a little) and then releases every profile; IsLoaded as DataService's.
-- `keep`: UserIds whose save does not finish (still loaded after the Stop).
local function saveUnit(log: Log, userIds: { number }, keep: { [number]: boolean }?): any
	local loaded: { [number]: boolean } = {}
	for _, userId in userIds do
		loaded[userId] = true
	end
	return {
		Name = "DataService",
		Stop = function()
			mark(log, "saves")
			task.wait(0.05)
			for userId in loaded do
				if not (keep and keep[userId]) then
					loaded[userId] = nil
				end
			end
			mark(log, "saves.done")
		end,
		IsLoaded = function(_self: any, player: any): boolean
			return loaded[player.UserId] == true
		end,
	}
end

local function quiet(): (ShutdownChain.Logger, { string })
	local lines: { string } = {}
	return function(_level: "Info" | "Warn", message: string)
		table.insert(lines, message)
	end, lines
end

local QUIET_LOG = {
	Info = function() end,
	Warn = function() end,
	Error = function() end,
	Debug = function() end,
}

type World = {
	Players: { any },
	Kicked: number,
	InitFailed: ((player: any, result: any, message: string?) -> ())?,
	Leaving: ((player: any) -> ())?,
	Disconnects: number,
}

local function world(count: number): World
	local w: World = { Players = {}, Kicked = 0, InitFailed = nil, Leaving = nil, Disconnects = 0 }
	for index = 1, count do
		table.insert(w.Players, {
			UserId = 100 + index,
			Name = "P" .. index,
			Kick = function()
				w.Kicked += 1
			end,
		})
	end
	return w
end

local function leave(w: World, players: { any })
	for _, player in players do
		local handler = w.Leaving
		if handler ~= nil then
			handler(player)
		end
	end
end

-- TeleportAdapter.mock(); a successful TeleportToPlace makes its players leave 0.05 s later (as a real teleport does)
-- when `leaves`; every call is counted and marked "teleport".
local function adapter(w: World, leaves: boolean, log: Log?): (any, { Calls: number })
	local mock = TeleportAdapter.mock() :: any
	local inner = mock.TeleportToPlace
	local stats = { Calls = 0 }
	mock.TeleportToPlace = function(self: any, players: { any }, placeId: number, data: any): (boolean, string?)
		stats.Calls += 1
		if log ~= nil then
			mark(log, "teleport")
		end
		local ok, err = inner(self, players, placeId, data)
		if ok and leaves then
			task.delay(0.05, function()
				leave(w, players)
			end)
		end
		return ok, err
	end
	return mock, stats
end

-- A lobby server's live values, the world's players and events, small budgets: the stand-ins SoftShutdown takes.
local function standIns(w: World, teleport: any): { [string]: any }
	return {
		Enabled = true,
		IsStudio = false,
		Role = "Lobby",
		PrivateServer = false,
		PlaceId = 4242,
		Players = w.Players,
		Adapter = teleport,
		WatchLog = QUIET_LOG,
		Hold = 0.6,
		MinTimeLeft = 0.2,
		RetryDelay = 0.05,
		FloodedDelay = 0.05,
		OnInitFailed = function(handler: any): () -> ()
			w.InitFailed = handler
			return function()
				w.InitFailed = nil
				w.Disconnects += 1
			end
		end,
		OnPlayerRemoving = function(handler: any): () -> ()
			w.Leaving = handler
			return function()
				w.Leaving = nil
				w.Disconnects += 1
			end
		end,
	}
end

-- A direct run()'s context: the stand-ins plus what ShutdownChain passes (an update, everyone saved, Deadline 3 s).
local function direct(w: World, teleport: any, logger: ShutdownChain.Logger, changes: { [string]: any }?): any
	local context = standIns(w, teleport)
	context.Reason = "DeveloperUpdate"
	context.Started = os.clock()
	context.Deadline = 3
	context.Poll = 0.02
	context.Logger = logger
	context.Context = "Spec"
	context.IsSaved = function(_player: any): boolean
		return true
	end
	for key, value in changes or {} do
		context[key] = value
	end
	return context
end

local function merged(base: { [string]: any }, extra: { [string]: any }): any
	local out = table.clone(base)
	for key, value in extra do
		out[key] = value
	end
	return out
end

local function ids(list: { number }): { number }
	local copy = table.clone(list)
	table.sort(copy)
	return copy
end

return function(t: TestKit.Context)
	t.describe("SoftShutdown (round 8 C)", function()
		t.it("the switch is off by default: run() sends and logs nothing, and the chain does not call it", function()
			t.expect(SoftShutdown.Config.Enabled).toBe(false)
			local w = world(2)
			local mock = adapter(w, true)
			local logger, lines = quiet()
			local context = direct(w, mock, logger)
			context.Enabled = nil -- the live switch
			local result = SoftShutdown.run(context)
			t.expect(result.Why).toBe("Off")
			t.expect(result.Ran).toBe(false)
			t.expect(#mock.Teleports).toBe(0)
			t.expect(#lines).toBe(0)

			-- the chain with the module next to it (no stand-in): an update shutdown is the old chain exactly
			local log = newLog()
			local chainLogger, chainLines = quiet()
			local units = { unit(log, "Base"), saveUnit(log, { 101, 102 }), unit(log, "Quest") }
			local chained = ShutdownChain.run({ Context = "Spec", Units = units }, { Logger = chainLogger, Reason = "DeveloperUpdate" })
			t.expect(chained.Order).toEqual({ "Quest", "DataService", "Base" })
			t.expect(chained.Soft).toBeNil()
			t.expect(#chainLines).toBe(0)
		end)

		t.it("who sends: a developer update or shutdown on a public lobby server; everything else keeps today's shutdown", function()
			local base: { [string]: any } = {
				Enabled = true,
				Reason = "DeveloperUpdate",
				IsStudio = false,
				Role = "Lobby",
				PrivateServer = false,
				PlaceId = 4242,
			}
			local function check(changes: { [string]: any }, want: string)
				local ok, why = SoftShutdown.eligible(merged(base, changes))
				t.expect(why).toBe(want)
				t.expect(ok).toBe(want == "Ok")
			end
			check({}, "Ok")
			check({ Reason = "DeveloperShutdown" }, "Ok")
			check({ Reason = "ServerEmpty" }, "Reason")
			check({ Reason = "RobloxMaintenance" }, "Reason")
			check({ Role = "Match" }, "Match")
			check({ Role = "Unknown" }, "Role")
			check({ PrivateServer = true }, "Private")
			check({ IsStudio = true }, "Studio")
			check({ PlaceId = 0 }, "NoPlace")
			check({ Enabled = false }, "Off")
			local none = table.clone(base)
			none.Reason = nil -- a BindToClose that passes no reason
			t.expect(select(2, SoftShutdown.eligible(none))).toBe("Reason")
			-- Roblox's own close reasons: only the two developer ones send
			for _, item in (Enum :: any).CloseReason:GetEnumItems() do
				local ok = SoftShutdown.eligible(merged(base, { Reason = item }))
				t.expect(ok).toBe(item.Name == "DeveloperUpdate" or item.Name == "DeveloperShutdown")
			end
		end)

		t.it("match and private servers keep today's shutdown: nothing is sent, one line says why", function()
			for _, changes in { { Role = "Match" }, { PrivateServer = true } } do
				local w = world(2)
				local mock = adapter(w, true)
				local logger, lines = quiet()
				local result = SoftShutdown.run(direct(w, mock, logger, changes))
				t.expect(result.Ran).toBe(false)
				t.expect(#mock.Teleports).toBe(0)
				t.expect(w.Disconnects).toBe(0)
				t.expect(#lines).toBe(1)
				t.expect(string.find(lines[1], "[Loader:Spec] soft shutdown (DeveloperUpdate): not used on this server", 1, true) ~= nil).toBe(true)
			end
		end)

		t.it("BindToClose order: every Stop and the saves first, then one teleport of the saved players to this place", function()
			local log = newLog()
			local w = world(3)
			local mock = adapter(w, true, log)
			local logger = quiet()
			local seen: any = nil
			local units = { unit(log, "Base"), saveUnit(log, { 101, 102, 103 }), unit(log, "Quest") }
			local result = ShutdownChain.run({ Context = "Spec", Units = units }, {
				Logger = logger,
				Reason = "DeveloperUpdate",
				SoftShutdown = function(context: any): any
					seen = context
					mark(log, "soft")
					return SoftShutdown.run(merged(context, standIns(w, mock)))
				end,
			})
			t.expect(result.Order).toEqual({ "Quest", "DataService", "Base" })
			t.expect(seen ~= nil and seen.Reason == "DeveloperUpdate").toBe(true) -- the chain passes the close reason
			t.expect(at(log, "saves.done") < at(log, "soft")).toBe(true)
			t.expect(at(log, "Base") < at(log, "soft")).toBe(true) -- after every Stop
			t.expect(at(log, "soft") < at(log, "teleport")).toBe(true)
			t.expect(#mock.Teleports).toBe(1) -- the group together: one fresh server
			local sent = mock.Teleports[1]
			t.expect(sent.Kind).toBe("Place")
			t.expect(ids(sent.UserIds)).toEqual({ 101, 102, 103 })
			t.expect(sent.PlaceId).toBe(4242)
			t.expect(type(sent.Data) == "table" and sent.Data.Kind == "SoftShutdown").toBe(true) -- not "Return": no trip back
			local soft = result.Soft :: any
			t.expect(soft.Why).toBe("Sent")
			t.expect(ids(soft.Left)).toEqual({ 101, 102, 103 })
			t.expect(soft.Stayed).toEqual({})
			t.expect(soft.Waited < 0.5).toBe(true) -- returns as soon as they left
			t.expect(w.Disconnects).toBe(2) -- its two connections are dropped
			t.expect(w.Kicked).toBe(0)
		end)

		t.it("saves first, per player: a profile still loaded after the saves stays; a save Stop that fails sends nobody", function()
			local log = newLog()
			local w = world(3)
			local mock = adapter(w, true)
			local logger, lines = quiet()
			local units = { saveUnit(log, { 101, 102, 103 }, { [102] = true }) }
			local result = ShutdownChain.run({ Context = "Spec", Units = units }, {
				Logger = logger,
				Reason = "DeveloperShutdown",
				SoftShutdown = function(context: any): any
					return SoftShutdown.run(merged(context, standIns(w, mock)))
				end,
			})
			local soft = result.Soft :: any
			t.expect(ids(soft.Sent)).toEqual({ 101, 103 })
			t.expect(soft.Unsaved).toEqual({ 102 })
			t.expect(#mock.Teleports).toBe(1)
			t.expect(ids(mock.Teleports[1].UserIds)).toEqual({ 101, 103 })
			local warned = false
			for _, line in lines do
				warned = warned or string.find(line, "1 player(s) kept", 1, true) ~= nil
			end
			t.expect(warned).toBe(true)

			-- DataService:Stop throws: the saves may not have run, so SoftShutdown is not called at all
			local called = false
			local broken = { Name = "DataService", Stop = function()
				error("store down")
			end }
			local failed = ShutdownChain.run({ Context = "Spec", Units = { broken } }, {
				Logger = quiet(),
				Reason = "DeveloperUpdate",
				SoftShutdown = function(_context: any): any
					called = true
					return nil
				end,
			})
			t.expect(called).toBe(false)
			t.expect(failed.Soft).toBeNil()
			-- "Sequential" (the old chain) never calls it either
			local sequential = ShutdownChain.run({ Context = "Spec", Units = { unit(log, "DataService") } }, {
				Logger = quiet(),
				Style = "Sequential",
				Reason = "DeveloperUpdate",
				SoftShutdown = function(_context: any): any
					called = true
					return nil
				end,
			})
			t.expect(called).toBe(false)
			t.expect(sequential.Soft).toBeNil()
		end)

		t.it("fallback: a send that keeps failing is retried alone inside the hold, then the players stay; no kick", function()
			local w = world(2)
			local mock, stats = adapter(w, true)
			mock.FailTeleport = "Flooded"
			local logger, lines = quiet()
			local result = SoftShutdown.run(direct(w, mock, logger, { Hold = 0.4 }))
			t.expect(result.Ran).toBe(true)
			t.expect(result.Why).toBe("Sent")
			t.expect(result.Left).toEqual({})
			t.expect(ids(result.Stayed)).toEqual({ 101, 102 })
			t.expect(stats.Calls >= 3).toBe(true) -- the group's send, then each player alone
			t.expect(#mock.Teleports).toBe(0)
			t.expect(result.Waited < 0.9).toBe(true)
			t.expect(w.Kicked).toBe(0)
			t.expect(w.Disconnects).toBe(2)
			t.expect(string.find(lines[#lines], "2 stayed (today's shutdown for them)", 1, true) ~= nil).toBe(true)
			local calls = stats.Calls
			task.wait(0.25)
			t.expect(stats.Calls).toBe(calls) -- no retry after the hold

			-- in the chain: the Stops and the saves are untouched and the chain still returns well inside its Deadline
			local log = newLog()
			local w2 = world(2)
			local mock2 = adapter(w2, true)
			mock2.FailTeleport = "Flooded"
			local chained = ShutdownChain.run({ Context = "Spec", Units = { unit(log, "Base"), saveUnit(log, { 101, 102 }) } }, {
				Logger = quiet(),
				Reason = "DeveloperUpdate",
				SoftShutdown = function(context: any): any
					return SoftShutdown.run(merged(context, merged(standIns(w2, mock2), { Hold = 0.3 })))
				end,
			})
			t.expect(chained.Order).toEqual({ "DataService", "Base" })
			t.expect(ids((chained.Soft :: any).Stayed)).toEqual({ 101, 102 })
			t.expect(chained.Waited < 1).toBe(true)
		end)

		t.it("a late TeleportInitFailed is retried for that player alone (TeleportWatch) while the hold lasts", function()
			local w = world(2)
			local mock = adapter(w, false) -- the players stay until the spec says
			local logger = quiet()
			task.delay(0.1, function()
				local handler = w.InitFailed
				if handler ~= nil then
					handler(w.Players[1], "Failure", "spec")
				end
			end)
			task.delay(0.35, function()
				leave(w, w.Players)
			end)
			local result = SoftShutdown.run(direct(w, mock, logger, { Hold = 1 }))
			t.expect(#mock.Teleports).toBe(2)
			t.expect(mock.Teleports[2].UserIds).toEqual({ 101 })
			t.expect(ids(result.Left)).toEqual({ 101, 102 })
			t.expect(result.Waited < 0.8).toBe(true)
		end)

		t.it("budget: no teleport with less than MinTimeLeft before the Deadline; the Deadline cuts the hold", function()
			local w = world(2)
			local mock = adapter(w, true)
			local logger, lines = quiet()
			local late = SoftShutdown.run(direct(w, mock, logger, { Started = os.clock() - 2.9, Deadline = 3, MinTimeLeft = 0.2 }))
			t.expect(late.Why).toBe("NoTime")
			t.expect(#mock.Teleports).toBe(0)
			t.expect(#lines).toBe(1)
			t.expect(string.find(lines[1], "not used:", 1, true) ~= nil).toBe(true)

			local w2 = world(2)
			local mock2 = adapter(w2, false) -- nobody ever leaves
			local cut = SoftShutdown.run(direct(w2, mock2, quiet(), { Started = os.clock() - 2.5, Deadline = 3, Hold = 5 }))
			t.expect(#mock2.Teleports).toBe(1)
			t.expect(ids(cut.Stayed)).toEqual({ 101, 102 })
			t.expect(cut.Waited < 0.8).toBe(true) -- 0.5 s to the Deadline, not the 5 s hold

			-- the live numbers share BindToClose's 30 s with the chain: the same Deadline; a send's own 3 tries (1 + 2 s of
			-- waits) fit in MinTimeLeft; the hold ends well before the Deadline
			local config = SoftShutdown.Config
			t.expect(config.Deadline).toBe(ShutdownChain.Config.Deadline)
			t.expect(config.MinTimeLeft >= 3 and config.MinTimeLeft < config.Hold).toBe(true)
			t.expect(config.Hold <= config.Deadline - ShutdownChain.Config.BeforeSave).toBe(true)
			t.expect(config.Reasons.DeveloperUpdate == true and config.Reasons.DeveloperShutdown == true).toBe(true)
		end)

		t.it("the live wiring: SoftShutdown sits next to ShutdownChain and Bootstrap passes the close reason", function()
			t.expect((ServerScriptService.Server :: any):FindFirstChild("SoftShutdown") ~= nil).toBe(true)
			local readable, source = pcall(function(): string
				return (ServerScriptService.Server :: any).Bootstrap.Source
			end)
			if readable then -- a script's Source is readable from Edit-mode runs only
				t.expect(string.find(source, "{ Logger = loaderLogger, Reason = reason }", 1, true) ~= nil).toBe(true)
			end
		end)
	end)
end
