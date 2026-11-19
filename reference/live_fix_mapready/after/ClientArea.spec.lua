--!strict
-- Damage/ClientArea — (Chat 46) RespawnService's client-area step on fakes (Workspace / Players / clock):
--   * join: a player has the map once Workspace.PersistentLoaded fired for it (players present at Start count as
--     loaded); Prepare holds a just-joined player until then;
--   * map change: a spawn within Respawn.ClientArea.MapSettle of a new persistent model being added waits for the
--     rest of that time (no engine signal for maps added later);
--   * at most MapWait, once per player and map; then RequestStreamAroundAsync around the spawn point (protected,
--     StreamTimeout); never raises; nothing at all without StreamingEnabled.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local DamageFakes = require(script.Parent.Support.DamageFakes)

local ClientArea = require(ServerScriptService.Server.Services.RespawnService.ClientArea)

local AREA = PlayerConfig.Respawn.ClientArea

return function(t: TestKit.Context)
	local now: number
	local workspace: any
	local players: any
	local present: { any }
	local area: any
	local logLines: { string }
	local onSleep: (() -> ())?

	-- A fake player that records its stream requests (each costs StreamCost seconds; StreamError raises).
	local function fakePlayer(name: string): any
		local player: any = { Name = name, Requests = {} :: { any }, StreamCost = 0.03, StreamError = nil :: string? }
		function player.RequestStreamAroundAsync(self: any, position: Vector3, timeout: number)
			table.insert(self.Requests, { Position = position, Timeout = timeout })
			if self.StreamError ~= nil then
				error(self.StreamError, 0)
			end
			now += self.StreamCost
		end
		return player
	end

	local function persistentModel(): Model
		local model = Instance.new("Model")
		model.Name = "ActiveMap" -- (2026-10-12) only a persistent Workspace.ActiveMap counts as a map (Damage/MapReady)
		model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		return model
	end

	local function joined(name: string): any
		local player = fakePlayer(name)
		workspace.PersistentLoaded:Fire(player)
		return player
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

	local veteran: any

	t.beforeEach(function()
		now = 100
		onSleep = nil
		veteran = fakePlayer("Veteran")
		present = { veteran }
		workspace = {
			StreamingEnabled = true,
			PersistentLoaded = Signal.new(),
			ChildAdded = Signal.new(),
		}
		players = {
			PlayerRemoving = Signal.new(),
			GetPlayers = function(_self: any): { any }
				return present
			end,
		}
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
		})
		area:Start()
	end)

	t.afterEach(function()
		area:Destroy()
	end)

	t.it("does nothing without StreamingEnabled", function()
		workspace.StreamingEnabled = false
		local player = fakePlayer("NoStream")
		t.expect(area:HasMap(player)).toBe(true)
		local report = area:Prepare(player, Vector3.new(1, 2, 3))
		t.expect(report.Streaming).toBe(false)
		t.expect(report.HadMap).toBe(true)
		t.expect(#player.Requests).toBe(0)
		t.expect(now).toBe(100)
	end)

	t.it("knows a joined player has the map once its PersistentLoaded fired; players present at Start count", function()
		t.expect(area:HasMap(veteran)).toBe(true)
		local newcomer = fakePlayer("Newcomer")
		t.expect(area:HasMap(newcomer)).toBe(false)
		workspace.PersistentLoaded:Fire(newcomer)
		t.expect(area:HasMap(newcomer)).toBe(true)
		t.expect(linesWith("Newcomer: persistent models sent")).toBe(1)
	end)

	t.it("holds a just-joined player until its PersistentLoaded, then streams the spawn area", function()
		local newcomer = fakePlayer("Liam")
		local started = now
		onSleep = function()
			if now - started >= 2 then
				workspace.PersistentLoaded:Fire(newcomer)
			end
		end
		local report = area:Prepare(newcomer, Vector3.new(4, 5, 6))
		t.expect(report.HadMap).toBe(false)
		t.expect(report.MapSent).toBe(true)
		t.expect(report.MapWaited).toBeGreaterThanOrEqual(2)
		t.expect(report.MapWaited).toBeLessThan(2.1)
		t.expect(#newcomer.Requests).toBe(1)
		t.expect(newcomer.Requests[1].Position).toEqual(Vector3.new(4, 5, 6))
		t.expect(newcomer.Requests[1].Timeout).toBe(AREA.StreamTimeout)
		t.expect(report.Streamed).toBe(true)
		t.expect(linesWith("Liam: spawn held")).toBe(1)
	end)

	t.it("holds a spawn right after a new map was added for the rest of MapSettle (no engine signal for it)", function()
		local player = joined("Ann")
		workspace.ChildAdded:Fire(persistentModel()) -- the next round's map
		t.expect(area:HasMap(player)).toBe(false)
		now += AREA.MapSettle * 0.4
		local report = area:Prepare(player, Vector3.zero)
		t.expect(report.HadMap).toBe(false)
		t.expect(report.MapSent).toBe(true)
		t.expect(report.MapWaited).toBeGreaterThanOrEqual(AREA.MapSettle * 0.6 - 1e-6)
		t.expect(report.MapWaited).toBeLessThan(AREA.MapSettle * 0.6 + 0.06)
		-- later spawns on the same map: nothing to wait for
		local later = area:Prepare(player, Vector3.zero)
		t.expect(later.HadMap).toBe(true)
		t.expect(later.MapWaited).toBe(0)
	end)

	t.it("never holds a re-spawn of a living character (match intro / reset), it only streams", function()
		local player = joined("Cal")
		workspace.ChildAdded:Fire(persistentModel()) -- the map just changed under the living character
		local report = area:Prepare(player, Vector3.zero, true)
		t.expect(report.HadMap).toBe(false)
		t.expect(report.MapWaited).toBe(0)
		t.expect(#player.Requests).toBe(1)
		-- an unloaded newcomer is not held either when it already has a living character
		local newcomer = fakePlayer("Dee")
		t.expect(area:Prepare(newcomer, Vector3.zero, true).MapWaited).toBe(0)
	end)

	t.it("ignores children that are not persistent models", function()
		local player = joined("Ben")
		now += 5
		workspace.ChildAdded:Fire(Instance.new("Folder"))
		workspace.ChildAdded:Fire(Instance.new("Model")) -- Default streaming mode (a character, a stray model)
		t.expect(area:HasMap(player)).toBe(true)
	end)

	t.it("streams the spawn area at once when nothing is pending (no log line)", function()
		local report = area:Prepare(veteran, Vector3.new(4, 5, 6))
		t.expect(report.HadMap).toBe(true)
		t.expect(report.MapWaited).toBe(0)
		t.expect(#veteran.Requests).toBe(1)
		t.expect(report.StreamWaited).toBeCloseTo(0.03, 1e-6)
		t.expect(#logLines).toBe(0)
	end)

	t.it("gives up after MapWait, still streams, and holds a player at most once per map", function()
		local silent = fakePlayer("Silent") -- its PersistentLoaded never comes
		local first = area:Prepare(silent, Vector3.zero)
		t.expect(first.MapSent).toBe(false)
		t.expect(first.MapWaited).toBeGreaterThanOrEqual(AREA.MapWait)
		t.expect(first.MapWaited).toBeLessThan(AREA.MapWait + 0.1)
		t.expect(#silent.Requests).toBe(1)
		t.expect(linesWith("timed out")).toBe(1)
		local again = area:Prepare(silent, Vector3.zero)
		t.expect(again.HadMap).toBe(false)
		t.expect(again.MapSent).toBe(false)
		t.expect(again.MapWaited).toBe(0)
		t.expect(#silent.Requests).toBe(2)
		-- a new map: held again, for the settle time only once it has been reported
		workspace.PersistentLoaded:Fire(silent)
		workspace.ChildAdded:Fire(persistentModel())
		local next = area:Prepare(silent, Vector3.zero)
		t.expect(next.MapSent).toBe(true)
		t.expect(next.MapWaited).toBeGreaterThanOrEqual(AREA.MapSettle - 1e-6)
		t.expect(next.MapWaited).toBeLessThan(AREA.MapSettle + 0.06)
	end)

	t.it("never raises when RequestStreamAroundAsync fails", function()
		veteran.StreamError = "stream refused"
		local report = area:Prepare(veteran, Vector3.zero)
		t.expect(report.Streamed).toBe(false)
		t.expect(linesWith("stream refused")).toBe(1)
	end)

	t.it("forgets a player that left, and stops listening once destroyed", function()
		local player = joined("Gus")
		players.PlayerRemoving:Fire(player)
		t.expect(area:HasMap(player)).toBe(false)
		area:Destroy()
		workspace.PersistentLoaded:Fire(player)
		t.expect(area:HasMap(player)).toBe(false)
	end)
end
