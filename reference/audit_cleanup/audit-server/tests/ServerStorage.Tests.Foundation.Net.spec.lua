--!strict
-- Tests for Shared/Networking/Net (Chat 01) in Edit mode: isolated endpoints on detached folders,
-- a recording transport and stand-in players. The running-server path (real remotes, real client,
-- SecurityService) is covered by Foundation/Integration/Net.spec in a playtest.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local Schema = require(ReplicatedStorage.Shared.Networking.Schema)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type RemoteDefinition = Remotes.RemoteDefinition
type Sent = { Kind: string, Name: string, Player: any, Payload: any }
type Violation = { Player: any, Name: string, Reason: string, Detail: string? }
type Harness = {
	Server: Net.ServerApi,
	Container: Folder,
	Sent: { Sent },
	Violations: { Violation },
	Players: { any },
	Transport: Net.Transport,
	Advance: (seconds: number) -> (),
}

local function c2s(reliability: "Reliable" | "Unreliable", burst: number, perSecond: number): RemoteDefinition
	return {
		Direction = "ClientToServer",
		Reliability = reliability,
		Payload = "Test",
		Owner = "Net.spec",
		RateLimit = { Burst = burst, PerSecond = perSecond },
		Description = "test message",
	}
end

local function s2c(reliability: "Reliable" | "Unreliable"): RemoteDefinition
	return {
		Direction = "ServerToClient",
		Reliability = reliability,
		Payload = "Test",
		Owner = "Net.spec",
		Description = "test message",
	}
end

local DEFINITIONS: { [string]: RemoteDefinition } = {
	Ping = c2s("Reliable", 2, 1),
	Other = c2s("Reliable", 1, 1),
	Aim = c2s("Unreliable", 5, 5),
	State = s2c("Reliable"),
	Shot = s2c("Unreliable"),
}

local ALICE = { Name = "Alice", UserId = 1 } :: any
local BOB = { Name = "Bob", UserId = 2 } :: any
local CAROL = { Name = "Carol", UserId = 3 } :: any

local function classFor(definition: RemoteDefinition): string
	return if definition.Reliability == "Unreliable" then "UnreliableRemoteEvent" else "RemoteEvent"
end

return function(t: TestKit.Context)
	local created: { Harness } = {}
	local logLines: { { Level: string, Message: string } } = {}

	local function recordingTransport(sent: { Sent }): Net.Transport
		return {
			FireClient = function(remote: Instance, player: Player, payload: any)
				table.insert(sent, { Kind = "Client", Name = remote.Name, Player = player, Payload = payload })
			end,
			FireAllClients = function(remote: Instance, payload: any)
				table.insert(sent, { Kind = "All", Name = remote.Name, Player = nil, Payload = payload })
			end,
			FireServer = function(remote: Instance, payload: any)
				table.insert(sent, { Kind = "Server", Name = remote.Name, Player = nil, Payload = payload })
			end,
		}
	end

	local function newHarness(definitions: { [string]: RemoteDefinition }?): Harness
		local container = Instance.new("Folder")
		container.Name = "NetSpecContainer"
		local sent: { Sent } = {}
		local violations: { Violation } = {}
		local players: { any } = {}
		local now = 1000
		local transport = recordingTransport(sent)
		local server = Net._createServer({
			Parent = container :: Instance,
			Definitions = definitions or DEFINITIONS,
			Clock = function(): number
				return now
			end,
			GetPlayers = function(): { Player }
				return players
			end,
			Transport = transport,
		})
		server.SetViolationHandler(function(player: Player, name: string, reason: string, detail: string?)
			table.insert(violations, { Player = player, Name = name, Reason = reason, Detail = detail })
		end)
		local harness: Harness = {
			Server = server,
			Container = container,
			Sent = sent,
			Violations = violations,
			Players = players,
			Transport = transport,
			Advance = function(seconds: number)
				now += seconds
			end,
		}
		table.insert(created, harness)
		return harness
	end

	local function reasons(harness: Harness): { string }
		local result = {}
		for _, violation in harness.Violations do
			table.insert(result, violation.Reason)
		end
		return result
	end

	local function warnings(fragment: string): number
		local count = 0
		for _, line in logLines do
			if string.find(line.Message, fragment, 1, true) then
				count += 1
			end
		end
		return count
	end

	t.beforeEach(function()
		table.clear(logLines)
		Log.Reset()
		Log.SetSink(function(level: Log.Level, _tag: string, message: string)
			table.insert(logLines, { Level = level :: string, Message = message })
		end)
	end)

	t.afterEach(function()
		for _, harness in created do
			harness.Server._Destroy()
			harness.Container:Destroy()
		end
		table.clear(created)
		Log.Reset()
	end)

	t.describe("contract constants", function()
		t.it("exports the violation reasons and suggested severities", function()
			t.expect(Net.Violation.Direction).toBe("Direction")
			t.expect(Net.Violation.Malformed).toBe("Malformed")
			t.expect(Net.Violation.RateLimit).toBe("RateLimit")
			t.expect(Net.Violation.Schema).toBe("Schema")
			t.expect(Net.ViolationSeverity.Direction).toBe("High")
			t.expect(Net.ViolationSeverity.RateLimit).toBe("Low")
			t.expect(table.isfrozen(Net.ViolationSeverity)).toBe(true)
		end)

		t.it("uses the Keys folder name (the single source of truth)", function()
			t.expect(Keys.Instances.RemotesFolder).toBe("Remotes")
			t.expect((NetworkConfig :: any).RemotesFolderName).toBeNil()
		end)
	end)

	t.describe("remote creation", function()
		t.it("creates exactly one remote per Remotes entry with the right class", function()
			local harness = newHarness(Remotes)
			harness.Server.Init()
			local folder = harness.Container:FindFirstChild(Keys.Instances.RemotesFolder) :: Instance
			t.expect(folder).never.toBeNil()
			t.expect(folder.ClassName).toBe("Folder")
			local expected = 0
			for name, definition in Remotes do
				expected += 1
				local remote = folder:FindFirstChild(name)
				t.expect(remote).never.toBeNil()
				t.expect((remote :: Instance).ClassName).toBe(classFor(definition))
			end
			t.expect(#folder:GetChildren()).toBe(expected)
			t.expect(harness.Server._GetFolder()).toBe(folder)
		end)

		t.it("is idempotent", function()
			local harness = newHarness()
			harness.Server.Init()
			local folder = harness.Server._GetFolder() :: Folder
			local ping = folder:FindFirstChild("Ping")
			harness.Server.Init()
			t.expect(harness.Server._GetFolder()).toBe(folder)
			t.expect(folder:FindFirstChild("Ping")).toBe(ping)
			t.expect(#folder:GetChildren()).toBe(5)
			t.expect(#harness.Container:GetChildren()).toBe(1)
			t.expect(harness.Server.IsInitialized()).toBe(true)
		end)

		t.it("reconciles an existing folder: keeps correct remotes, replaces wrong ones, removes junk", function()
			local harness = newHarness()
			local folder = Instance.new("Folder")
			folder.Name = Keys.Instances.RemotesFolder
			local keep = Instance.new("RemoteEvent")
			keep.Name = "Ping"
			keep.Parent = folder
			local wrongClass = Instance.new("RemoteEvent")
			wrongClass.Name = "Shot" -- must be an UnreliableRemoteEvent
			wrongClass.Parent = folder
			local junk = Instance.new("Folder")
			junk.Name = "Junk"
			junk.Parent = folder
			folder.Parent = harness.Container
			harness.Server.Init()
			t.expect(folder:FindFirstChild("Ping")).toBe(keep)
			t.expect((folder:FindFirstChild("Shot") :: Instance).ClassName).toBe("UnreliableRemoteEvent")
			t.expect(folder:FindFirstChild("Junk")).toBeNil()
			t.expect(#folder:GetChildren()).toBe(5)
		end)

		t.it("replaces a non-folder instance that uses the Remotes name", function()
			local harness = newHarness()
			local impostor = Instance.new("Configuration")
			impostor.Name = Keys.Instances.RemotesFolder
			impostor.Parent = harness.Container
			harness.Server.Init()
			local folder = harness.Container:FindFirstChild(Keys.Instances.RemotesFolder) :: Instance
			t.expect(folder.ClassName).toBe("Folder")
			t.expect(#harness.Container:GetChildren()).toBe(1)
		end)

		t.it("refuses definitions without a RateLimit on ClientToServer messages", function()
			local broken = table.clone(DEFINITIONS)
			broken.NoLimit = {
				Direction = "ClientToServer",
				Reliability = "Reliable",
				Payload = "Test",
				Owner = "Net.spec",
				Description = "missing limit",
			}
			local harness = newHarness(broken)
			t.expect(function()
				harness.Server.Init()
			end).toThrow("NoLimit (ClientToServer) needs a RateLimit")
		end)

		if RunService:IsRunning() then
			t.skip("refuses to Init the default endpoints outside a running game (Edit mode only)", function() end)
		else
			t.it("refuses to Init the default endpoints outside a running game", function()
				local existing = ReplicatedStorage:FindFirstChild(Keys.Instances.RemotesFolder)
				t.expect(function()
					Net.Server.Init()
				end).toThrow("must run on a running server")
				t.expect(function()
					Net.Client.Init(0)
				end).toThrow("must run on a running client")
				local stray = ReplicatedStorage:FindFirstChild(Keys.Instances.RemotesFolder)
				if existing == nil and stray ~= nil then
					stray:Destroy() -- only reachable if the guard regressed; keep the place clean
				end
				t.expect(Net.Server.IsInitialized()).toBe(false)
			end)
		end
	end)

	t.describe("incoming pipeline", function()
		t.it("delivers a valid payload to the handler with the sending player", function()
			local harness = newHarness()
			local received: { any } = {}
			harness.Server.On("Ping", function(player: Player, payload: any)
				table.insert(received, { player, payload })
			end)
			harness.Server._Dispatch(ALICE, "Ping", { Value = 7 })
			t.expect(#received).toBe(1)
			t.expect(received[1][1]).toBe(ALICE)
			t.expect(received[1][2].Value).toBe(7)
			t.expect(#harness.Violations).toBe(0)
		end)

		t.it("admission filter (Chat 24): false drops before the handler, true admits, errors fail open", function()
			local harness = newHarness()
			local received = 0
			harness.Server.On("Ping", function()
				received += 1
			end)
			local seen: { string } = {}
			harness.Server.SetAdmissionFilter(function(player: Player, name: string): boolean
				table.insert(seen, name)
				return player ~= ALICE
			end)
			harness.Server._Dispatch(ALICE, "Ping", { Value = 1 })
			t.expect(received).toBe(0) -- dropped by the policy
			t.expect(#harness.Violations).toBe(0) -- not reported again
			harness.Server._Dispatch(BOB, "Ping", { Value = 2 })
			t.expect(received).toBe(1)
			t.expect(seen).toEqual({ "Ping", "Ping" })
			-- invalid messages never reach the filter (validation first)
			harness.Server._Dispatch(ALICE, "Ping", "text")
			t.expect(#seen).toBe(2)
			-- a failing filter admits (Ping's harness limit is a burst of 2: refill between phases)
			harness.Advance(5)
			harness.Server.SetAdmissionFilter(function(): boolean
				error("policy bug")
			end)
			harness.Server._Dispatch(ALICE, "Ping", { Value = 3 })
			t.expect(received).toBe(2)
			harness.Advance(5)
			harness.Server.SetAdmissionFilter(nil)
			harness.Server._Dispatch(ALICE, "Ping", { Value = 4 })
			t.expect(received).toBe(3)
			t.expect(function()
				(harness.Server.SetAdmissionFilter :: any)(42)
			end).toThrow()
		end)

		t.it("drops and reports a client firing a server-to-client message, whatever it sends", function()
			local harness = newHarness()
			harness.Server._Dispatch(ALICE, "State", {})
			harness.Server._Dispatch(ALICE, "Shot", "not even a table")
			t.expect(reasons(harness)).toEqual({ "Direction", "Direction" })
			t.expect(harness.Violations[1].Name).toBe("State")
			t.expect(harness.Violations[1].Player).toBe(ALICE)
		end)

		t.it("drops and reports malformed messages", function()
			local harness = newHarness()
			local calls = 0
			harness.Server.On("Ping", function()
				calls += 1
			end)
			harness.Server._Dispatch(ALICE, "Ping")
			harness.Server._Dispatch(ALICE, "Ping", {}, "extra")
			harness.Server._Dispatch(ALICE, "Ping", "text")
			harness.Server._Dispatch(ALICE, "Ping", nil)
			harness.Server._Dispatch(ALICE, "NoSuchMessage", {})
			t.expect(calls).toBe(0)
			t.expect(reasons(harness)).toEqual({ "Malformed", "Malformed", "Malformed", "Malformed", "Malformed" })
			t.expect(harness.Violations[1].Detail).toContain("expected 1 argument, got 0")
			t.expect(harness.Violations[2].Detail).toContain("expected 1 argument, got 2")
			t.expect(harness.Violations[3].Detail).toContain("payload must be a table, got string")
			t.expect(harness.Violations[4].Detail).toContain("got nil")
			t.expect(harness.Violations[5].Detail).toContain("unknown message")
		end)

		t.it("rate limits per player and per message, refilling over time", function()
			local harness = newHarness()
			local calls: { string } = {}
			harness.Server.On("Ping", function(player: Player)
				table.insert(calls, "Ping:" .. player.Name)
			end)
			harness.Server.On("Other", function(player: Player)
				table.insert(calls, "Other:" .. player.Name)
			end)
			for _ = 1, 3 do
				harness.Server._Dispatch(ALICE, "Ping", {})
			end
			harness.Server._Dispatch(BOB, "Ping", {})
			harness.Server._Dispatch(ALICE, "Other", {})
			t.expect(calls).toEqual({ "Ping:Alice", "Ping:Alice", "Ping:Bob", "Other:Alice" })
			t.expect(reasons(harness)).toEqual({ "RateLimit" })
			t.expect(harness.Violations[1].Detail).toContain("over 1/s (burst 2)")
			harness.Advance(1)
			harness.Server._Dispatch(ALICE, "Ping", {})
			harness.Server._Dispatch(ALICE, "Ping", {})
			t.expect(#calls).toBe(5)
			t.expect(reasons(harness)).toEqual({ "RateLimit", "RateLimit" })
		end)

		t.it("checks the rate limit before the validator", function()
			local harness = newHarness()
			harness.Server.SetValidator("Ping", Schema.table({ Value = Schema.number() }))
			for _ = 1, 3 do
				harness.Server._Dispatch(ALICE, "Ping", { Value = "bad" })
			end
			t.expect(reasons(harness)).toEqual({ "Schema", "Schema", "RateLimit" })
		end)

		t.it("reports validator rejections with the validator's reason", function()
			local harness = newHarness()
			local calls = 0
			harness.Server.On("Ping", function()
				calls += 1
			end)
			harness.Server.SetValidator("Ping", Schema.table({ Value = Schema.number({ max = 10 }) }))
			harness.Server._Dispatch(ALICE, "Ping", { Value = 0 / 0 })
			harness.Server._Dispatch(BOB, "Ping", { Value = 5 })
			t.expect(calls).toBe(1)
			t.expect(reasons(harness)).toEqual({ "Schema" })
			t.expect(harness.Violations[1].Detail).toBe("Value: NaN is not allowed")
		end)

		t.it("treats a validator that raises as a Schema violation and logs the bug", function()
			local harness = newHarness()
			harness.Server.SetValidator("Ping", function(_payload: any): (boolean, string?)
				error("validator exploded")
			end)
			harness.Server._Dispatch(ALICE, "Ping", {})
			t.expect(reasons(harness)).toEqual({ "Schema" })
			t.expect(harness.Violations[1].Detail).toBe("validator error")
			t.expect(warnings("validator exploded")).toBe(1)
		end)

		t.it("clears a validator with nil", function()
			local harness = newHarness()
			local calls = 0
			harness.Server.On("Ping", function()
				calls += 1
			end)
			harness.Server.SetValidator("Ping", function(): (boolean, string?)
				return false, "never"
			end)
			harness.Server._Dispatch(ALICE, "Ping", {})
			harness.Server.SetValidator("Ping", nil)
			harness.Server._Dispatch(ALICE, "Ping", {})
			t.expect(calls).toBe(1)
		end)

		t.it("drops messages without a handler with a throttled warning, not a violation", function()
			local harness = newHarness()
			harness.Server._Dispatch(ALICE, "Ping", {})
			harness.Server._Dispatch(BOB, "Ping", {})
			t.expect(#harness.Violations).toBe(0)
			t.expect(warnings("no handler registered")).toBe(1)
		end)

		t.it("warns (throttled) when no violation handler is set", function()
			local harness = newHarness()
			harness.Server.SetViolationHandler(nil)
			harness.Server._Dispatch(ALICE, "State", {})
			harness.Server._Dispatch(ALICE, "State", {})
			t.expect(warnings("no violation handler set")).toBe(1)
		end)

		t.it("forgets a player's buckets when the player is removed", function()
			local harness = newHarness()
			local calls = 0
			harness.Server.On("Ping", function()
				calls += 1
			end)
			for _ = 1, 3 do
				harness.Server._Dispatch(ALICE, "Ping", {})
			end
			harness.Server._RemovePlayer(ALICE)
			harness.Server._Dispatch(ALICE, "Ping", {})
			t.expect(calls).toBe(3)
			t.expect(reasons(harness)).toEqual({ "RateLimit" })
		end)
	end)

	t.describe("handler registration", function()
		t.it("allows one handler per message and unregisters on Disconnect", function()
			local harness = newHarness()
			local log: { string } = {}
			local first = harness.Server.On("Ping", function()
				table.insert(log, "first")
			end)
			t.expect(function()
				harness.Server.On("Ping", function() end)
			end).toThrow('"Ping" already has a handler')
			first:Disconnect()
			t.expect(first.Connected).toBe(false)
			local second = harness.Server.On("Ping", function()
				table.insert(log, "second")
			end)
			first:Disconnect() -- a stale connection must not remove the new handler
			harness.Server._Dispatch(ALICE, "Ping", {})
			t.expect(log).toEqual({ "second" })
			t.expect(second.Connected).toBe(true)
		end)

		t.it("rejects unknown names, wrong directions and bad arguments with the caller's position", function()
			local harness = newHarness()
			t.expect(function()
				harness.Server.On("State", function() end)
			end).toThrow('"State" is a ServerToClient message')
			t.expect(function()
				harness.Server.On("Nope", function() end)
			end).toThrow('unknown message "Nope"')
			t.expect(function()
				harness.Server.On(5 :: any, function() end)
			end).toThrow("message name must be a string")
			t.expect(function()
				harness.Server.On("Ping", nil :: any)
			end).toThrow("must be a function")
			t.expect(function()
				harness.Server.SetValidator("State", function(): (boolean, string?)
					return true
				end)
			end).toThrow("is a ServerToClient message")
			t.expect(function()
				harness.Server.SetValidator("Ping", 5 :: any)
			end).toThrow("must be a function or nil")
			t.expect(function()
				harness.Server.SetViolationHandler(5 :: any)
			end).toThrow("must be a function or nil")
			local ok, err = pcall(function()
				harness.Server.On("Nope", function() end)
			end)
			t.expect(ok).toBe(false)
			t.expect(tostring(err)).toContain("Net.spec")
		end)
	end)

	t.describe("outgoing", function()
		t.it("requires Init before sending", function()
			local harness = newHarness()
			t.expect(function()
				harness.Server.Fire("State", ALICE, {})
			end).toThrow("call Net.Server.Init() first")
		end)

		t.it("sends to one player, everyone, a list, or everyone except one", function()
			local harness = newHarness()
			harness.Server.Init()
			table.insert(harness.Players, ALICE)
			table.insert(harness.Players, BOB)
			table.insert(harness.Players, CAROL)
			t.expect(harness.Server.Fire("State", ALICE, { N = 1 })).toBe(true)
			t.expect(harness.Server.FireAll("State", { N = 2 })).toBe(true)
			t.expect(harness.Server.FireList("State", { BOB, CAROL }, { N = 3 })).toBe(true)
			t.expect(harness.Server.FireExcept("State", BOB, { N = 4 })).toBe(true)
			t.expect(harness.Server.FireExcept("State", nil, { N = 5 })).toBe(true)
			local summary: { string } = {}
			for _, entry in harness.Sent do
				local who = if entry.Player then entry.Player.Name else "*"
				table.insert(summary, string.format("%s:%s:%s:%d", entry.Kind, entry.Name, who, entry.Payload.N))
			end
			t.expect(summary).toEqual({
				"Client:State:Alice:1",
				"All:State:*:2",
				"Client:State:Bob:3",
				"Client:State:Carol:3",
				"Client:State:Alice:4",
				"Client:State:Carol:4",
				"Client:State:Alice:5",
				"Client:State:Bob:5",
				"Client:State:Carol:5",
			})
		end)

		t.it("raises for programming errors at the caller", function()
			local harness = newHarness()
			harness.Server.Init()
			t.expect(function()
				harness.Server.Fire("Ping", ALICE, {})
			end).toThrow('"Ping" is a ClientToServer message')
			t.expect(function()
				harness.Server.FireAll("Nope", {})
			end).toThrow('unknown message "Nope"')
			t.expect(function()
				harness.Server.Fire("State", ALICE, "text")
			end).toThrow('payload for "State" must be a table')
			t.expect(function()
				harness.Server.Fire("State", nil :: any, {})
			end).toThrow("player is required")
			t.expect(function()
				harness.Server.FireList("State", 5 :: any, {})
			end).toThrow("players must be an array")
			local ok, err = pcall(function()
				harness.Server.FireAll("State", 5)
			end)
			t.expect(ok).toBe(false)
			t.expect(tostring(err)).toContain("Net.spec")
		end)

		t.it("drops oversized unreliable payloads (NetworkConfig.UnreliableMaxBytes) with a warning", function()
			local harness = newHarness()
			harness.Server.Init()
			table.insert(harness.Players, ALICE)
			local big = { Data = string.rep("x", NetworkConfig.UnreliableMaxBytes + 1) }
			t.expect(harness.Server.Fire("Shot", ALICE, big)).toBe(false)
			t.expect(harness.Server.FireAll("Shot", big)).toBe(false)
			t.expect(harness.Server.FireList("Shot", { ALICE }, big)).toBe(false)
			t.expect(harness.Server.FireExcept("Shot", nil, big)).toBe(false)
			t.expect(#harness.Sent).toBe(0)
			t.expect(warnings("exceeds NetworkConfig.UnreliableMaxBytes")).toBe(1)
			t.expect(harness.Server.Fire("Shot", ALICE, { Data = "small" })).toBe(true)
			t.expect(#harness.Sent).toBe(1)
		end)

		t.it("never size-limits reliable messages", function()
			local harness = newHarness()
			harness.Server.Init()
			local big = { Data = string.rep("x", 5000) }
			t.expect(harness.Server.Fire("State", ALICE, big)).toBe(true)
			t.expect(#harness.Sent).toBe(1)
		end)
	end)

	t.describe("payload size estimate", function()
		t.it("is conservative for typical payloads", function()
			local aim = Net.EstimatePayloadBytes({ Yaw = 1.25, Pitch = -0.5 })
			t.expect(aim).toBeGreaterThanOrEqual(18)
			t.expect(aim).toBeLessThan(64)
			local snapshots = Net.EstimatePayloadBytes({ Data = buffer.create(16 * 6) })
			t.expect(snapshots).toBeGreaterThanOrEqual(96)
			t.expect(snapshots).toBeLessThan(NetworkConfig.UnreliableMaxBytes)
			local shot = Net.EstimatePayloadBytes({
				ShooterId = 12,
				WeaponId = "InkAK",
				Origin = Vector3.new(1, 2, 3),
				Direction = Vector3.new(0, 0, -1),
				Seed = 123456,
				ServerTime = 1234.5,
			})
			t.expect(shot).toBeLessThan(200)
			t.expect(Net.EstimatePayloadBytes({ Text = string.rep("x", 1000) })).toBeGreaterThan(1000)
		end)

		t.it("treats absurdly deep tables as unsendable", function()
			local root: any = {}
			local cursor = root
			for _ = 1, 40 do
				cursor.Next = {}
				cursor = cursor.Next
			end
			t.expect(Net.EstimatePayloadBytes(root)).toBe(math.huge)
		end)
	end)

	t.describe("client", function()
		local function newClient(harness: Harness): Net.ClientApi
			return Net._createClient({
				Parent = harness.Container :: Instance,
				Definitions = DEFINITIONS,
				Transport = harness.Transport,
			})
		end

		t.it("finds every remote the server created", function()
			local harness = newHarness()
			harness.Server.Init()
			local client = newClient(harness)
			client.Init(0)
			t.expect(client.IsInitialized()).toBe(true)
			client.Init(0) -- idempotent
			client._Destroy()
		end)

		t.it("lists every missing remote when they do not exist", function()
			local harness = newHarness()
			local client = newClient(harness)
			t.expect(function()
				client.Init(0)
			end).toThrow("missing: Aim, Other, Ping, Shot, State")
			local folder = Instance.new("Folder")
			folder.Name = Keys.Instances.RemotesFolder
			for _, name in { "Aim", "Other", "Ping", "State" } do
				local remote = Instance.new(classFor(DEFINITIONS[name]) :: any)
				remote.Name = name
				remote.Parent = folder
			end
			folder.Parent = harness.Container
			t.expect(function()
				client.Init(0)
			end).toThrow("missing: Shot;")
			t.expect(client.IsInitialized()).toBe(false)
		end)

		t.it("rejects a remote of the wrong class", function()
			local harness = newHarness()
			local folder = Instance.new("Folder")
			folder.Name = Keys.Instances.RemotesFolder
			for name in DEFINITIONS do
				local remote = Instance.new("RemoteEvent")
				remote.Name = name
				remote.Parent = folder
			end
			folder.Parent = harness.Container
			local client = newClient(harness)
			t.expect(function()
				client.Init(0)
			end).toThrow("is a RemoteEvent, expected UnreliableRemoteEvent")
		end)

		t.it("fires client-to-server messages and guards unreliable sizes", function()
			local harness = newHarness()
			harness.Server.Init()
			local client = newClient(harness)
			t.expect(function()
				client.Fire("Ping", {})
			end).toThrow("call Net.Client.Init() first")
			client.Init(0)
			t.expect(client.Fire("Ping", { Seq = 1 })).toBe(true)
			t.expect(harness.Sent[1].Kind).toBe("Server")
			t.expect(harness.Sent[1].Name).toBe("Ping")
			t.expect(harness.Sent[1].Payload.Seq).toBe(1)
			t.expect(client.Fire("Aim", { Yaw = 1, Pitch = 0 })).toBe(true)
			t.expect(client.Fire("Aim", { Data = string.rep("x", 2000) })).toBe(false)
			t.expect(#harness.Sent).toBe(2)
			t.expect(function()
				client.Fire("State", {})
			end).toThrow('"State" is a ServerToClient message')
			t.expect(function()
				client.Fire("Ping", 5)
			end).toThrow('payload for "Ping" must be a table')
			client._Destroy()
		end)

		t.it("delivers server messages to every handler in order", function()
			local harness = newHarness()
			harness.Server.Init()
			local client = newClient(harness)
			t.expect(function()
				client.On("State", function() end)
			end).toThrow("call Net.Client.Init() first")
			client.Init(0)
			local log: { string } = {}
			local first = client.On("State", function(payload: any)
				table.insert(log, "first:" .. payload.Phase)
			end)
			client.On("State", function(payload: any)
				table.insert(log, "second:" .. payload.Phase)
			end)
			client._Receive("State", { Phase = "Playing" })
			first:Disconnect()
			client._Receive("State", { Phase = "Ended" })
			client._Receive("Shot", { Ignored = true }) -- no handlers: nothing happens
			t.expect(log).toEqual({ "first:Playing", "second:Playing", "second:Ended" })
			t.expect(function()
				client.On("Ping", function() end)
			end).toThrow('"Ping" is a ClientToServer message')
			t.expect(function()
				client.On("State", 5 :: any)
			end).toThrow("must be a function")
			client._Destroy()
		end)
	end)
end
