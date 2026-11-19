--!strict
-- Damage/MapReady — (2026-10-12, live fix: slow devices; reference/live_fix_mapready) every client confirms each new
-- map (MapReady { MapId }) before its spawn and the round's intro:
--   * ClientArea: a client that sent a MapReady once ("confirming") has a NEW Workspace.ActiveMap only once it
--     confirmed it (no MapSettle timer); Prepare still gives up after MapWait (once per map); a stale MapReady
--     confirms nothing; clients that never sent one keep the timers; MapAck = false restores the timers; only a
--     persistent model named ActiveMap is a map (characters, bot rigs, lobby walkers never are);
--   * MapReadyRules: the Net validator's shape and the active-map check;
--   * wiring: the Remotes entry, MatchService's validator / handler, RespawnService passing it on;
--   * the client's MapAck (PaintController): one MapReady per map instance once it settled (or capped), MapId from
--     the MapId match attribute, else the lobby map.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local DamageFakes = require(script.Parent.Support.DamageFakes)

local Services = ServerScriptService.Server.Services
local ClientArea = require(Services.RespawnService.ClientArea)
local MapReadyRules = require(Services.MatchService.MapReadyRules)
local MapAck = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.PaintController.MapAck)

local AREA = PlayerConfig.Respawn.ClientArea
local PERSISTENT = Enum.ModelStreamingMode.Persistent

return function(t: TestKit.Context)
	t.describe("ClientArea confirmations", function()
		local now: number
		local workspace: any
		local players: any
		local area: any
		local logLines: { string }
		local onSleep: (() -> ())?
		local veteran: any

		local function fakePlayer(name: string): any
			local player: any = { Name = name, Requests = {} :: { any } }
			function player.RequestStreamAroundAsync(self: any, position: Vector3, timeout: number)
				table.insert(self.Requests, { Position = position, Timeout = timeout })
				now += 0.03
			end
			return player
		end

		local function joined(name: string): any
			local player = fakePlayer(name)
			workspace.PersistentLoaded:Fire(player)
			return player
		end

		-- A new round's map: what MapManager parents (a persistent model named ActiveMap).
		local function newMap()
			local model = Instance.new("Model")
			model.Name = "ActiveMap"
			model.ModelStreamingMode = PERSISTENT
			workspace.ChildAdded:Fire(model)
		end

		local function linesWith(text: string): number
			local count = 0
			for _, line in logLines do
				if string.find(line, text, 1, true) then
					count += 1
				end
			end
			return count
		end

		local function build(config: any?)
			if area ~= nil then
				area:Destroy()
			end
			local logger, lines = DamageFakes.logger()
			logLines = lines
			area = ClientArea.new({
				Workspace = workspace,
				Players = players,
				Clock = function(): number
					return now
				end,
				Sleep = function(seconds: number)
					now += seconds
					local hook = onSleep
					if hook ~= nil then
						hook()
					end
				end,
				Logger = logger,
				Config = config,
			})
			area:Start()
		end

		t.beforeEach(function()
			now = 100
			onSleep = nil
			area = nil
			veteran = fakePlayer("Veteran")
			workspace = {
				StreamingEnabled = true,
				PersistentLoaded = Signal.new(),
				ChildAdded = Signal.new(),
			}
			players = {
				PlayerRemoving = Signal.new(),
				GetPlayers = function(_self: any): { any }
					return { veteran }
				end,
			}
			build(nil)
		end)

		t.afterEach(function()
			area:Destroy()
		end)

		t.it("a confirming client has a new map only once it confirmed it, MapSettle or not", function()
			local player = joined("Ann")
			area:NoteMapReady(player, true) -- the map it booted on
			t.expect(area:HasMap(player)).toBe(true)
			newMap()
			t.expect(area:HasMap(player)).toBe(false)
			now += AREA.MapSettle + 1 -- the old timer is over: a slow device may still not have it
			t.expect(area:HasMap(player)).toBe(false)
			area:NoteMapReady(player, true)
			t.expect(area:HasMap(player)).toBe(true)
			t.expect(area:IsConfirmed(player)).toBe(true)
			t.expect(linesWith("Ann: map confirmed by its client")).toBe(1)
		end)

		t.it("holds the spawn until the confirmation, which ends the hold at once (before MapSettle)", function()
			local player = joined("Bea")
			area:NoteMapReady(player, true)
			newMap()
			local started = now
			onSleep = function()
				if now - started >= 0.5 then
					area:NoteMapReady(player, true)
				end
			end
			local report = area:Prepare(player, Vector3.new(1, 2, 3))
			t.expect(report.HadMap).toBe(false)
			t.expect(report.MapSent).toBe(true)
			t.expect(report.MapWaited).toBeGreaterThanOrEqual(0.5 - 1e-6)
			t.expect(report.MapWaited).toBeLessThan(0.6)
			t.expect(#player.Requests).toBe(1)
			t.expect(linesWith("Bea: spawn held")).toBe(1)
			t.expect(linesWith("(confirmed)")).toBe(1)
		end)

		t.it("gives up after MapWait when the confirmation never comes, once per map", function()
			local player = joined("Cy")
			area:NoteMapReady(player, true)
			newMap()
			local first = area:Prepare(player, Vector3.zero)
			t.expect(first.MapSent).toBe(false)
			t.expect(first.MapWaited).toBeGreaterThanOrEqual(AREA.MapWait)
			t.expect(first.MapWaited).toBeLessThan(AREA.MapWait + 0.1)
			t.expect(#player.Requests).toBe(1)
			t.expect(linesWith("timed out")).toBe(1)
			local again = area:Prepare(player, Vector3.zero)
			t.expect(again.MapWaited).toBe(0)
			t.expect(#player.Requests).toBe(2)
		end)

		t.it("a stale MapReady confirms nothing, but marks a client that confirms its maps", function()
			local player = joined("Dan")
			area:NoteMapReady(player, false) -- named another map (sent while the next one loaded)
			t.expect(area:IsConfirmed(player)).toBe(false)
			t.expect(area:HasMap(player)).toBe(true) -- the map it joined on: PersistentLoaded + the timer
			newMap()
			now += AREA.MapSettle + 1
			t.expect(area:HasMap(player)).toBe(false)
			area:NoteMapReady(player, false)
			t.expect(area:HasMap(player)).toBe(false)
			area:NoteMapReady(player, true)
			t.expect(area:HasMap(player)).toBe(true)
		end)

		t.it("keeps the MapSettle timer for a client that never sent a MapReady", function()
			local player = joined("Eve")
			newMap()
			t.expect(area:HasMap(player)).toBe(false)
			now += AREA.MapSettle
			t.expect(area:HasMap(player)).toBe(true)
			t.expect(area:HasMap(veteran)).toBe(true)
		end)

		t.it("a joiner's confirmation of the map already there counts before its PersistentLoaded", function()
			local newcomer = fakePlayer("Fay")
			newMap()
			now += AREA.MapSettle + 1
			t.expect(area:HasMap(newcomer)).toBe(false) -- not loaded yet
			area:NoteMapReady(newcomer, true)
			t.expect(area:HasMap(newcomer)).toBe(true)
			t.expect(area:Prepare(newcomer, Vector3.zero).MapWaited).toBe(0)
		end)

		t.it("never takes characters, bot rigs or lobby walkers for a map", function()
			local player = joined("Gil")
			area:NoteMapReady(player, true)
			for _, name in { "Gil", "Bot17", "LobbyWalker", "LobbyPlate" } do
				local model = Instance.new("Model")
				model.Name = name
				model.ModelStreamingMode = PERSISTENT -- characters are Persistent since the streaming fix
				workspace.ChildAdded:Fire(model)
			end
			local bots = Instance.new("Folder")
			bots.Name = "BotCharacters"
			workspace.ChildAdded:Fire(bots)
			local unstreamed = Instance.new("Model")
			unstreamed.Name = "ActiveMap" -- not persistent: not the map MapManager parents
			workspace.ChildAdded:Fire(unstreamed)
			t.expect(area:HasMap(player)).toBe(true)
			t.expect(area:IsConfirmed(player)).toBe(true)
			-- nor do they restart anybody's MapSettle timer
			local timed = joined("Hal")
			t.expect(area:HasMap(timed)).toBe(true)
			t.expect(area:Prepare(player, Vector3.zero).MapWaited).toBe(0)
		end)

		t.it("MapAck = false restores the timers for everyone", function()
			local config = table.clone(AREA)
			config.MapAck = false
			build(config)
			local player = joined("Ivy")
			area:NoteMapReady(player, true)
			newMap()
			t.expect(area:HasMap(player)).toBe(false)
			now += AREA.MapSettle
			t.expect(area:HasMap(player)).toBe(true)
		end)

		t.it("forgets a player's confirmations when it leaves", function()
			local player = joined("Jo")
			area:NoteMapReady(player, true)
			players.PlayerRemoving:Fire(player)
			t.expect(area:IsConfirmed(player)).toBe(false)
			t.expect(area:HasMap(player)).toBe(false)
		end)
	end)

	t.describe("MapReadyRules", function()
		t.it("admits exactly one MapId string (the Net validator)", function()
			local validate = MapReadyRules.validateRequest
			t.expect((validate({ MapId = "TestArena" }))).toBe(true)
			local bad: { any } = {
				{},
				{ MapId = "" },
				{ MapId = 5 },
				{ MapId = string.rep("x", MapReadyRules.MaxMapIdLength + 1) },
				{ MapId = "\255\254" },
				{ MapId = "TestArena", Extra = true },
				{ MapId = "TestArena", [1] = "array part" },
			}
			for _, payload in bad do
				t.expect((validate(payload))).toBe(false)
			end
		end)

		t.it("accepts only the active map's id", function()
			t.expect((MapReadyRules.check("TestArena", "TestArena"))).toBe(true)
			t.expect(select(2, MapReadyRules.check("TidewaterPlaza", "TestArena"))).toBe("Stale")
			t.expect(select(2, MapReadyRules.check(nil, "TestArena"))).toBe("Stale")
			t.expect(select(2, MapReadyRules.check("TestArena", nil))).toBe("NoMap")
			t.expect(select(2, MapReadyRules.check("TestArena", ""))).toBe("NoMap")
		end)
	end)

	t.describe("wiring", function()
		t.it("declares MapReady as a rate-limited reliable client message owned by MatchService", function()
			local definition = Remotes.MapReady
			t.expect(definition).never.toBeNil()
			t.expect(definition.Direction).toBe("ClientToServer")
			t.expect(definition.Reliability).toBe("Reliable")
			t.expect(definition.Owner).toBe("MatchService")
			t.expect(definition.Payload).toBe("MapReadyRequest")
			local limit = definition.RateLimit :: any
			t.expect(limit).never.toBeNil()
			t.expect(limit.Burst).toBeGreaterThanOrEqual(2)
		end)

		local canReadSource = pcall(function()
			return (Services :: any).MatchService.Source
		end)
		if canReadSource then
			t.it("MatchService validates and handles it and RespawnService passes it on (no handler there)", function()
				local match = (Services :: any).MatchService.Source :: string
				t.expect((string.find(match, 'SetValidator("MapReady", MapReadyRules.validateRequest)', 1, true))).never.toBeNil()
				t.expect((string.find(match, 'Net.Server.On("MapReady"', 1, true))).never.toBeNil()
				t.expect((string.find(match, "RespawnService:NoteMapReady(player, current)", 1, true))).never.toBeNil()
				local respawn = (Services :: any).RespawnService.Source :: string
				t.expect((string.find(respawn, "area:NoteMapReady(player, current == true)", 1, true))).never.toBeNil()
				local environment = (Services :: any).MatchService.Environment.Source :: string
				t.expect((string.find(environment, 'call("RespawnService", "HasClientMap", player)', 1, true))).never.toBeNil()
			end)
		else
			t.skip("MatchService validates and handles it (needs Source)", function() end)
		end
	end)

	t.describe("MapAck (client)", function()
		local clock: number
		local sent: { string }
		local root: Folder
		local holder: Folder
		local ack: any

		local function map(): Model
			local model = Instance.new("Model")
			model.Name = "ActiveMap"
			model.Parent = holder
			return model
		end

		local function steps(count: number, dt: number)
			for _ = 1, count do
				clock += dt
				ack:Step()
			end
		end

		t.beforeEach(function()
			clock = 0
			sent = {}
			root = Instance.new("Folder")
			holder = Instance.new("Folder")
			local logger = DamageFakes.logger()
			ack = MapAck.new({
				Root = root,
				Send = function(mapId: string)
					table.insert(sent, mapId)
				end,
				Clock = function(): number
					return clock
				end,
				LobbyMapId = "LobbyArena",
				Quiet = 0.15,
				MinFrames = 2,
				Cap = 4,
				Logger = logger,
			})
		end)

		t.afterEach(function()
			ack:Destroy()
			root:Destroy()
			holder:Destroy()
		end)

		t.it("sends one MapReady with the match's MapId once the map settled, never twice for it", function()
			root:SetAttribute("MapId", "TidewaterPlaza")
			local first = map()
			ack:Track(first)
			steps(1, 0.2)
			t.expect(#sent).toBe(0) -- one frame is not enough
			steps(1, 0.2)
			t.expect(sent).toEqual({ "TidewaterPlaza" })
			steps(20, 0.2)
			ack:Track(first) -- tracked again (a rebind): already confirmed
			steps(5, 0.2)
			t.expect(sent).toEqual({ "TidewaterPlaza" })
			t.expect(ack:Inspect().Sent[1].MapId).toBe("TidewaterPlaza")
		end)

		t.it("waits while parts are still coming in, and sends at the cap if they never stop", function()
			root:SetAttribute("MapId", "TestingMap")
			local model = map()
			ack:Track(model)
			for _ = 1, 10 do
				local part = Instance.new("Part")
				part.Parent = model
				task.wait() -- DescendantAdded runs deferred
				steps(1, 0.1)
			end
			t.expect(#sent).toBe(0) -- a part every 0.1 s: never quiet for 0.15 s
			steps(1, 0.2)
			t.expect(sent).toEqual({ "TestingMap" })
			-- capped: a map that keeps changing is confirmed Cap seconds after it came
			local busy = map()
			ack:Track(busy)
			local started = clock
			while #sent < 2 and clock - started < 10 do
				local part = Instance.new("Part")
				part.Parent = busy
				task.wait()
				steps(1, 0.1)
			end
			t.expect(#sent).toBe(2)
			t.expect(clock - started).toBeGreaterThanOrEqual(4 - 1e-6)
			t.expect(clock - started).toBeLessThan(4.3)
		end)

		t.it("names the lobby map without a match, and confirms every new map instance on its own", function()
			ack:Track(map())
			steps(3, 0.1)
			t.expect(sent).toEqual({ "LobbyArena" })
			root:SetAttribute("MapId", "TestArena")
			ack:Track(map())
			steps(3, 0.1)
			t.expect(sent).toEqual({ "LobbyArena", "TestArena" })
		end)

		t.it("sends nothing for a map that went away before it settled", function()
			root:SetAttribute("MapId", "TestArena")
			local gone = map()
			ack:Track(gone)
			steps(1, 0.1)
			gone.Parent = nil
			steps(10, 0.1)
			t.expect(#sent).toBe(0)
			t.expect(ack:Inspect().Watching).toBe(false)
		end)
	end)
end
