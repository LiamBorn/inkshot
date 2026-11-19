--!strict
--[[
	PerfCapture — one measurement window in one VM (server or client): frame intervals, measured
	work per frame and per label (PerfProbe), traffic per remote (NetStats through Net.SetMeter),
	Lua heap / engine memory and the engine's own Stats counters. Used by AnalyticsService (server),
	DiagnosticsController (client) and the stress scenario (DevTools/Perf).

		local capture = PerfCapture.new("Server", "Stress Mixed")
		capture:Begin()  ... (the window) ...  local report = capture:Finish()
		print(PerfCapture.Format(report))

	Begin enables PerfProbe and installs a NetStats meter; Finish (or Abort) restores the previous
	probe flag and meter. Only one capture per VM should run at a time (the probe is global).
	Owner: Chat 25 (Documentation/PERFORMANCE.md).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")

local Net = require(ReplicatedStorage.Shared.Networking.Net)
local NetStats = require(script.Parent.NetStats)
local PerfProbe = require(script.Parent.PerfProbe)

local SAMPLE_INTERVAL = 1 -- seconds between engine Stats / memory samples
local MAX_FRAMES = 60 * 60 * 10 -- frame samples kept (10 minutes at 60 fps)

export type Distribution = {
	Count: number,
	AvgMs: number,
	P50Ms: number,
	P95Ms: number,
	P99Ms: number,
	MaxMs: number,
}

export type LabelRow = {
	Label: string,
	Calls: number,
	CallsPerFrame: number,
	AvgMsPerFrame: number, -- total / frames
	AvgMsPerCall: number,
	MaxMs: number, -- slowest single call
	TotalMs: number,
}

export type NetRow = {
	Name: string,
	Messages: number,
	MessagesPerSecond: number,
	BytesPerSecond: number,
	BytesPerMessage: number,
}

export type Report = {
	Context: string,
	Label: string,
	Seconds: number,
	Players: number,
	Fps: number,
	Frame: Distribution, -- Heartbeat intervals
	Work: Distribution, -- sum of every probe label per frame
	Labels: { LabelRow }, -- slowest first (AvgMsPerFrame)
	Sent: { NetRow }, -- biggest first (BytesPerSecond)
	Received: { NetRow },
	SentBytesPerSecond: number,
	ReceivedBytesPerSecond: number,
	Memory: { [string]: number }, -- MB
	Engine: { [string]: number }, -- averages of 1 Hz samples of Stats properties
	Extra: { [string]: any },
}

export type Capture = {
	Begin: (self: Capture) -> (),
	Finish: (self: Capture) -> Report,
	Abort: (self: Capture) -> (),
	IsRunning: (self: Capture) -> boolean,
}

-- Stats properties sampled at 1 Hz (engine-measured; Data* are the real replication totals).
local ENGINE_PROPERTIES = {
	"DataSendKbps",
	"DataReceiveKbps",
	"PhysicsSendKbps",
	"PhysicsReceiveKbps",
	"HeartbeatTime",
	"PhysicsStepTime",
	"FrameTime",
	"RenderCPUFrameTime",
	"RenderGPUFrameTime",
	"InstanceCount",
	"PrimitivesCount",
	"MovingPrimitivesCount",
	"ContactsCount",
	"SceneDrawcallCount",
	"SceneTriangleCount",
}

local MEMORY_TAGS: { [string]: Enum.DeveloperMemoryTag } = {
	LuaHeap = Enum.DeveloperMemoryTag.LuaHeap,
	Script = Enum.DeveloperMemoryTag.Script,
	Instances = Enum.DeveloperMemoryTag.Instances,
	BaseParts = Enum.DeveloperMemoryTag.BaseParts,
	PhysicsCollision = Enum.DeveloperMemoryTag.PhysicsCollision,
	Gui = Enum.DeveloperMemoryTag.Gui,
	GraphicsTexture = Enum.DeveloperMemoryTag.GraphicsTexture,
	GraphicsMeshParts = Enum.DeveloperMemoryTag.GraphicsMeshParts,
	Sounds = Enum.DeveloperMemoryTag.Sounds,
	Animation = Enum.DeveloperMemoryTag.Animation,
}

local PerfCapture = {}

local function readProperty(name: string): number?
	local ok, value = pcall(function(): any
		return (Stats :: any)[name]
	end)
	if ok and type(value) == "number" then
		return value
	end
	return nil
end

local function readMemory(): { [string]: number }
	local memory: { [string]: number } = {}
	local ok, total = pcall(function(): number
		return Stats:GetTotalMemoryUsageMb()
	end)
	if ok and type(total) == "number" then
		memory.TotalMb = total
	end
	for name, tag in MEMORY_TAGS do
		local tagOk, value = pcall(function(): number
			return Stats:GetMemoryUsageMbForTag(tag)
		end)
		if tagOk and type(value) == "number" then
			memory[name .. "Mb"] = value
		end
	end
	return memory
end

function PerfCapture.Distribution(samples: { number }): Distribution
	local count = #samples
	if count == 0 then
		return { Count = 0, AvgMs = 0, P50Ms = 0, P95Ms = 0, P99Ms = 0, MaxMs = 0 }
	end
	local sorted = table.clone(samples)
	table.sort(sorted)
	local total = 0
	for _, value in sorted do
		total += value
	end
	local function at(fraction: number): number
		return sorted[math.clamp(math.ceil(fraction * count), 1, count)] * 1000
	end
	return {
		Count = count,
		AvgMs = total / count * 1000,
		P50Ms = at(0.5),
		P95Ms = at(0.95),
		P99Ms = at(0.99),
		MaxMs = sorted[count] * 1000,
	}
end

local function netRows(counters: { [string]: NetStats.Counter }, seconds: number, divisor: number): ({ NetRow }, number)
	local rows: { NetRow } = {}
	local totalBytes = 0
	for name, counter in counters do
		local messages = counter.Messages / divisor
		local bytes = counter.Bytes / divisor
		totalBytes += bytes
		table.insert(rows, {
			Name = name,
			Messages = messages,
			MessagesPerSecond = messages / seconds,
			BytesPerSecond = bytes / seconds,
			BytesPerMessage = if messages > 0 then bytes / messages else 0,
		})
	end
	table.sort(rows, function(a: NetRow, b: NetRow): boolean
		if a.BytesPerSecond ~= b.BytesPerSecond then
			return a.BytesPerSecond > b.BytesPerSecond
		end
		return a.Name < b.Name
	end)
	return rows, totalBytes / seconds
end

--[[
	context: "Server" | "Client" (a label for the report); label: the scenario name.
	Server-side byte rates are divided by the player count ("per client"), received ones are totals.
]]
function PerfCapture.new(context: string, label: string?): Capture
	if type(context) ~= "string" or context == "" then
		error("PerfCapture.new: context must be a non-empty string", 2)
	end
	local capture = {} :: Capture
	local running = false
	local connection: RBXScriptConnection? = nil
	local netStats: NetStats.NetStats? = nil
	local previousEnabled = false
	local previousMeter: Net.Meter? = nil
	local frames: { number } = {}
	local work: { number } = {}
	local startedAt = 0
	local heapStartKb = 0
	local heapMaxKb = 0
	local engineTotals: { [string]: number } = {}
	local engineCounts: { [string]: number } = {}
	local sampleClock = 0

	local function sampleEngine()
		for _, name in ENGINE_PROPERTIES do
			local value = readProperty(name)
			if value ~= nil then
				engineTotals[name] = (engineTotals[name] or 0) + value
				engineCounts[name] = (engineCounts[name] or 0) + 1
			end
		end
		heapMaxKb = math.max(heapMaxKb, gcinfo())
	end

	local function restore()
		if connection ~= nil then
			connection:Disconnect()
			connection = nil
		end
		if netStats ~= nil and Net.GetMeter() == netStats.Meter then
			Net.SetMeter(previousMeter)
		end
		netStats = nil
		PerfProbe.SetEnabled(previousEnabled)
		running = false
	end

	function capture.IsRunning(_self: Capture): boolean
		return running
	end

	function capture.Begin(_self: Capture)
		if running then
			error("PerfCapture:Begin: already running", 2)
		end
		running = true
		previousEnabled = PerfProbe.IsEnabled()
		previousMeter = Net.GetMeter()
		PerfProbe.Reset()
		PerfProbe.SetEnabled(true)
		local stats = NetStats.new()
		netStats = stats
		Net.SetMeter(stats.Meter)
		table.clear(frames)
		table.clear(work)
		table.clear(engineTotals)
		table.clear(engineCounts)
		heapStartKb = gcinfo()
		heapMaxKb = heapStartKb
		sampleClock = 0
		startedAt = os.clock()
		PerfProbe.TakeFrameWork()
		sampleEngine()
		connection = RunService.Heartbeat:Connect(function(dt: number)
			if #frames < MAX_FRAMES then
				table.insert(frames, dt)
				table.insert(work, PerfProbe.TakeFrameWork())
			end
			sampleClock += dt
			if sampleClock >= SAMPLE_INTERVAL then
				sampleClock = 0
				sampleEngine()
			end
		end)
	end

	function capture.Abort(_self: Capture)
		if running then
			restore()
		end
	end

	function capture.Finish(_self: Capture): Report
		if not running then
			error("PerfCapture:Finish: not running", 2)
		end
		local seconds = math.max(os.clock() - startedAt, 1e-3)
		local snapshot = PerfProbe.Snapshot()
		local traffic = (netStats :: NetStats.NetStats):Snapshot()
		sampleEngine()
		restore()

		local frameCount = math.max(#frames, 1)
		local labels: { LabelRow } = {}
		for name, entry in snapshot do
			table.insert(labels, {
				Label = name,
				Calls = entry.Calls,
				CallsPerFrame = entry.Calls / frameCount,
				AvgMsPerFrame = entry.Total * 1000 / frameCount,
				AvgMsPerCall = entry.Total * 1000 / math.max(entry.Calls, 1),
				MaxMs = entry.Max * 1000,
				TotalMs = entry.Total * 1000,
			})
		end
		table.sort(labels, function(a: LabelRow, b: LabelRow): boolean
			if a.AvgMsPerFrame ~= b.AvgMsPerFrame then
				return a.AvgMsPerFrame > b.AvgMsPerFrame
			end
			return a.Label < b.Label
		end)

		local playerCount = math.max(#Players:GetPlayers(), 1)
		local sendDivisor = if RunService:IsServer() then playerCount else 1
		local sent, sentRate = netRows(traffic.Sent, seconds, sendDivisor)
		local received, receivedRate = netRows(traffic.Received, seconds, 1)

		local engine: { [string]: number } = {}
		for name, total in engineTotals do
			engine[name] = total / math.max(engineCounts[name] or 1, 1)
		end
		local memory = readMemory()
		memory.LuaHeapStartMb = heapStartKb / 1024
		memory.LuaHeapEndMb = gcinfo() / 1024
		memory.LuaHeapMaxMb = heapMaxKb / 1024

		return {
			Context = context,
			Label = label or "",
			Seconds = seconds,
			Players = playerCount,
			Fps = #frames / seconds,
			Frame = PerfCapture.Distribution(frames),
			Work = PerfCapture.Distribution(work),
			Labels = labels,
			Sent = sent,
			Received = received,
			SentBytesPerSecond = sentRate,
			ReceivedBytesPerSecond = receivedRate,
			Memory = memory,
			Engine = engine,
			Extra = {},
		}
	end

	return capture
end

local function ms(value: number): string
	return string.format("%.3f", value)
end

local function netTable(lines: { string }, title: string, rows: { NetRow }, total: number)
	table.insert(lines, string.format("  %s: %.0f B/s (%.2f KB/s)", title, total, total / 1024))
	if #rows == 0 then
		return
	end
	table.insert(lines, string.format("    %-26s %9s %9s %8s", "remote", "msg/s", "B/s", "B/msg"))
	for _, row in rows do
		table.insert(
			lines,
			string.format("    %-26s %9.1f %9.0f %8.1f", row.Name, row.MessagesPerSecond, row.BytesPerSecond, row.BytesPerMessage)
		)
	end
end

-- A plain-text table for the console / MCP output.
function PerfCapture.Format(report: Report): string
	local lines: { string } = {}
	table.insert(
		lines,
		string.format(
			"[Perf] %s %s: %.1f s, %d frames (%.1f fps), %d player(s)",
			report.Context,
			report.Label,
			report.Seconds,
			report.Frame.Count,
			report.Fps,
			report.Players
		)
	)
	local frame = report.Frame
	table.insert(
		lines,
		string.format(
			"  frame ms: avg %s p50 %s p95 %s p99 %s max %s",
			ms(frame.AvgMs),
			ms(frame.P50Ms),
			ms(frame.P95Ms),
			ms(frame.P99Ms),
			ms(frame.MaxMs)
		)
	)
	local workDistribution = report.Work
	local totalWorkMs = workDistribution.AvgMs * workDistribution.Count
	local workPerSecond = totalWorkMs / math.max(report.Seconds, 1e-3)
	table.insert(
		lines,
		string.format(
			"  measured work: %.1f ms/s = %.1f%% of one core = %.3f ms per 60 Hz frame",
			workPerSecond,
			workPerSecond / 10,
			workPerSecond / 60
		)
	)
	table.insert(
		lines,
		string.format(
			"  measured work ms/frame: avg %s p50 %s p95 %s p99 %s max %s",
			ms(workDistribution.AvgMs),
			ms(workDistribution.P50Ms),
			ms(workDistribution.P95Ms),
			ms(workDistribution.P99Ms),
			ms(workDistribution.MaxMs)
		)
	)
	table.insert(lines, string.format("    %-34s %8s %8s %10s %9s %9s", "label", "ms/s", "calls/f", "avg ms/f", "ms/call", "max ms"))
	for _, row in report.Labels do
		table.insert(
			lines,
			string.format(
				"    %-34s %8.2f %8.2f %10s %9s %9s",
				row.Label,
				row.TotalMs / math.max(report.Seconds, 1e-3),
				row.CallsPerFrame,
				ms(row.AvgMsPerFrame),
				ms(row.AvgMsPerCall),
				ms(row.MaxMs)
			)
		)
	end
	netTable(lines, if report.Context == "Server" then "sent per client (estimated)" else "sent (estimated)", report.Sent, report.SentBytesPerSecond)
	netTable(lines, "received (estimated)", report.Received, report.ReceivedBytesPerSecond)
	local engineNames: { string } = {}
	for name in report.Engine do
		table.insert(engineNames, name)
	end
	table.sort(engineNames)
	local engineParts: { string } = {}
	for _, name in engineNames do
		table.insert(engineParts, string.format("%s %.2f", name, report.Engine[name]))
	end
	table.insert(lines, "  engine (avg): " .. table.concat(engineParts, ", "))
	local memoryNames: { string } = {}
	for name in report.Memory do
		table.insert(memoryNames, name)
	end
	table.sort(memoryNames)
	local memoryParts: { string } = {}
	for _, name in memoryNames do
		table.insert(memoryParts, string.format("%s %.1f", name, report.Memory[name]))
	end
	table.insert(lines, "  memory MB: " .. table.concat(memoryParts, ", "))
	local extraNames: { string } = {}
	for name in report.Extra do
		table.insert(extraNames, name)
	end
	table.sort(extraNames)
	for _, name in extraNames do
		table.insert(lines, string.format("  %s: %s", name, tostring(report.Extra[name])))
	end
	return table.concat(lines, "\n")
end

return PerfCapture
