--!strict
-- Chat 25: the measurement tooling in Edit mode — PerfProbe (wrap, record, frame work), the Net
-- traffic meter (Net.SetMeter / endpoint Meter option) with NetStats, and PerfCapture's pure parts
-- (distribution, text table). Isolated Net endpoints on detached folders with a recording transport.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local NetStats = require(ReplicatedStorage.Shared.Diagnostics.NetStats)
local PerfCapture = require(ReplicatedStorage.Shared.Diagnostics.PerfCapture)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type RemoteDefinition = Remotes.RemoteDefinition

local DEFINITIONS: { [string]: RemoteDefinition } = {
	Ping = {
		Direction = "ClientToServer",
		Reliability = "Reliable",
		Payload = "Test",
		Owner = "PerfTooling.spec",
		RateLimit = { Burst = 1, PerSecond = 1 },
		Description = "test",
	},
	State = { Direction = "ServerToClient", Reliability = "Reliable", Payload = "Test", Owner = "PerfTooling.spec", Description = "test" },
	Shot = { Direction = "ServerToClient", Reliability = "Unreliable", Payload = "Test", Owner = "PerfTooling.spec", Description = "test" },
}

local ALICE = { Name = "Alice", UserId = 1, Parent = true } :: any
local BOB = { Name = "Bob", UserId = 2, Parent = true } :: any

type Recorded = { Name: string, Payload: any, Recipients: number, Seconds: number }

local function recordingMeter(sent: { Recorded }, received: { Recorded }): Net.Meter
	return {
		OnSend = function(name: string, payload: any, recipients: number)
			table.insert(sent, { Name = name, Payload = payload, Recipients = recipients, Seconds = 0 })
		end,
		OnReceive = function(name: string, payload: any, seconds: number)
			table.insert(received, { Name = name, Payload = payload, Recipients = 1, Seconds = seconds })
		end,
	}
end

local nullTransport: Net.Transport = {
	FireClient = function() end,
	FireAllClients = function() end,
	FireServer = function() end,
}

return function(t: TestKit.Context)
	local previousEnabled = false
	local previousMeter: Net.Meter? = nil
	local containers: { Instance } = {}

	t.beforeEach(function()
		previousEnabled = PerfProbe.IsEnabled()
		previousMeter = Net.GetMeter()
	end)

	t.afterEach(function()
		PerfProbe.SetEnabled(previousEnabled)
		PerfProbe.Reset()
		Net.SetMeter(previousMeter)
		for _, container in containers do
			container:Destroy()
		end
		table.clear(containers)
	end)

	local function server(meter: Net.Meter?, players: { any }): (Net.ServerApi, Folder)
		local container = Instance.new("Folder")
		table.insert(containers, container)
		local endpoint = Net._createServer({
			Parent = container :: Instance,
			Definitions = DEFINITIONS,
			Transport = nullTransport,
			GetPlayers = function(): { Player }
				return players
			end,
			Meter = meter,
		})
		endpoint.SetViolationHandler(function() end)
		endpoint.Init()
		return endpoint, container
	end

	t.describe("PerfProbe", function()
		t.it("passes arguments through and records nothing while disabled", function()
			PerfProbe.SetEnabled(false)
			PerfProbe.Reset()
			local seen: { number } = {}
			local wrapped = PerfProbe.Wrap("Spec.Disabled", function(a: number, b: number)
				table.insert(seen, a + b)
			end)
			wrapped(2, 3)
			t.expect(seen).toEqual({ 5 })
			t.expect(PerfProbe.Snapshot()["Spec.Disabled"]).toBeNil()
			t.expect(PerfProbe.TakeFrameWork()).toBe(0)
		end)

		t.it("times every call per label while enabled and feeds the frame accumulator", function()
			PerfProbe.SetEnabled(true)
			PerfProbe.Reset()
			local wrapped = PerfProbe.Wrap("Spec.Busy", function(loops: number)
				local x = 0
				for i = 1, loops do
					x += math.sqrt(i)
				end
				assert(x > 0)
			end)
			wrapped(2000)
			wrapped(2000)
			PerfProbe.Record("Spec.Manual", 0.004)
			local snapshot = PerfProbe.Snapshot()
			t.expect(snapshot["Spec.Busy"].Calls).toBe(2)
			t.expect(snapshot["Spec.Busy"].Total).toBeGreaterThan(0)
			t.expect(snapshot["Spec.Busy"].Max).toBeLessThanOrEqual(snapshot["Spec.Busy"].Total)
			t.expect(snapshot["Spec.Manual"].Total).toBeCloseTo(0.004, 1e-9)
			local work = PerfProbe.TakeFrameWork()
			t.expect(work).toBeCloseTo(snapshot["Spec.Busy"].Total + 0.004, 1e-9)
			t.expect(PerfProbe.TakeFrameWork()).toBe(0) -- restarted
			-- snapshots are copies
			snapshot["Spec.Busy"].Calls = 99
			t.expect(PerfProbe.Snapshot()["Spec.Busy"].Calls).toBe(2)
		end)

		t.it("rejects bad arguments", function()
			t.expect(function()
				PerfProbe.Wrap("", function() end)
			end).toThrow("label")
			t.expect(function()
				PerfProbe.Wrap("X", nil :: any)
			end).toThrow("fn")
			t.expect(function()
				PerfProbe.SetEnabled(1 :: any)
			end).toThrow("boolean")
		end)
	end)

	t.describe("Net traffic meter", function()
		t.it("counts every server send with its recipients, after the size guard", function()
			local sent: { Recorded } = {}
			local endpoint = server(recordingMeter(sent, {}), { ALICE, BOB })
			endpoint.Fire("State", ALICE, { A = 1 })
			endpoint.FireAll("State", { B = 2 })
			endpoint.FireList("Shot", { ALICE, BOB }, { C = 3 })
			endpoint.FireExcept("State", ALICE, { D = 4 })
			endpoint.FireList("Shot", {}, { E = 5 }) -- nobody: not counted
			endpoint.FireAll("Shot", { Big = string.rep("x", 2000) }) -- over UnreliableMaxBytes: dropped, not counted
			local summary: { string } = {}
			for _, entry in sent do
				table.insert(summary, entry.Name .. ":" .. entry.Recipients)
			end
			t.expect(summary).toEqual({ "State:1", "State:2", "Shot:2", "State:1" })
		end)

		t.it("times received messages, rejected ones included", function()
			local received: { Recorded } = {}
			local endpoint = server(recordingMeter({}, received), { ALICE })
			local handled = 0
			endpoint.On("Ping", function()
				handled += 1
			end)
			endpoint._Dispatch(ALICE, "Ping", { N = 1 })
			endpoint._Dispatch(ALICE, "Ping", { N = 2 }) -- over the rate limit: dropped, still metered
			t.expect(handled).toBe(1)
			t.expect(#received).toBe(2)
			t.expect(received[1].Name).toBe("Ping")
			t.expect(received[1].Payload.N).toBe(1)
			t.expect(received[1].Seconds).toBeGreaterThanOrEqual(0)
		end)

		t.it("uses the global meter when an endpoint has none, and nothing when neither is set", function()
			local sent: { Recorded } = {}
			local endpoint = server(nil, { ALICE })
			Net.SetMeter(nil)
			endpoint.Fire("State", ALICE, { A = 1 })
			t.expect(#sent).toBe(0)
			Net.SetMeter(recordingMeter(sent, {}))
			endpoint.Fire("State", ALICE, { A = 1 })
			t.expect(#sent).toBe(1)
			t.expect(function()
				Net.SetMeter({ OnSend = 1 } :: any)
			end).toThrow("OnSend")
		end)

		t.it("meters client sends and receives", function()
			local _host, container = server(nil, { ALICE })
			local sent: { Recorded } = {}
			local received: { Recorded } = {}
			local client = Net._createClient({
				Parent = container :: Instance,
				Definitions = DEFINITIONS,
				Transport = nullTransport,
				Meter = recordingMeter(sent, received),
			})
			client.Init(0)
			local got = 0
			local connection = client.On("State", function()
				got += 1
			end)
			client._Receive("State", { Phase = "Playing" })
			client.Fire("Ping", { N = 1 })
			connection:Disconnect()
			client._Destroy()
			t.expect(got).toBe(1)
			t.expect(#received).toBe(1)
			t.expect(received[1].Name).toBe("State")
			t.expect(#sent).toBe(1)
			t.expect(sent[1].Name).toBe("Ping")
		end)

		t.it("NetStats sums messages and estimated bytes and records receive times as Recv.<name>", function()
			PerfProbe.SetEnabled(true)
			PerfProbe.Reset()
			local stats = NetStats.new()
			local payload = { Data = buffer.create(20) }
			stats.Meter.OnSend("State", payload, 3)
			stats.Meter.OnSend("State", payload, 1)
			stats.Meter.OnReceive("Ping", { N = 1 }, 0.002)
			local snapshot = stats:Snapshot()
			local bytes = Net.EstimatePayloadBytes(payload)
			t.expect(snapshot.Sent.State.Messages).toBe(4)
			t.expect(snapshot.Sent.State.Bytes).toBe(bytes * 4)
			t.expect(snapshot.Received.Ping.Messages).toBe(1)
			t.expect(PerfProbe.Snapshot()["Recv.Ping"].Total).toBeCloseTo(0.002, 1e-9)
			stats:Reset()
			t.expect((next(stats:Snapshot().Sent))).toBeNil()
		end)
	end)

	t.describe("PerfCapture", function()
		t.it("computes frame distributions in milliseconds", function()
			local samples: { number } = {}
			for i = 1, 100 do
				table.insert(samples, i / 1000) -- 1..100 ms
			end
			local distribution = PerfCapture.Distribution(samples)
			t.expect(distribution.Count).toBe(100)
			t.expect(distribution.AvgMs).toBeCloseTo(50.5, 1e-6)
			t.expect(distribution.P50Ms).toBeCloseTo(50, 1e-6)
			t.expect(distribution.P95Ms).toBeCloseTo(95, 1e-6)
			t.expect(distribution.P99Ms).toBeCloseTo(99, 1e-6)
			t.expect(distribution.MaxMs).toBeCloseTo(100, 1e-6)
			t.expect(PerfCapture.Distribution({}).Count).toBe(0)
		end)

		t.it("formats a report as a table", function()
			local empty = PerfCapture.Distribution({ 1 / 60 })
			local text = PerfCapture.Format({
				Context = "Server",
				Label = "Spec",
				Seconds = 10,
				Players = 1,
				Fps = 60,
				Frame = empty,
				Work = empty,
				Labels = {
					{ Label = "PaintService", Calls = 600, CallsPerFrame = 1, AvgMsPerFrame = 0.25, AvgMsPerCall = 0.25, MaxMs = 1.5, TotalMs = 150 },
				},
				Sent = { { Name = "ShotFired", Messages = 800, MessagesPerSecond = 80, BytesPerSecond = 8000, BytesPerMessage = 100 } },
				Received = {},
				SentBytesPerSecond = 8000,
				ReceivedBytesPerSecond = 0,
				Memory = { LuaHeapEndMb = 42 },
				Engine = { DataSendKbps = 12.5 },
				Extra = { Bots = "shots 800" },
			})
			t.expect((string.find(text, "PaintService", 1, true))).never.toBeNil()
			t.expect((string.find(text, "ShotFired", 1, true))).never.toBeNil()
			t.expect((string.find(text, "7.81 KB/s", 1, true))).never.toBeNil()
			t.expect((string.find(text, "Bots: shots 800", 1, true))).never.toBeNil()
		end)
	end)
end
