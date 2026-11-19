--!strict
--[[
	AnalyticsService — product and performance telemetry. Never gameplay-critical: nothing reads it to
	decide an outcome.

	Public API (CONTRACTS §6):
		:Track(eventName: string, data: { [string]: any }?)   -- product/funnel events (counted, recent kept)
	Additive (Chat 25):
		:GetEventCounts(): { [string]: number }
		:GetRecentEvents(limit: number?): { TrackedEvent }        -- newest last, at most RECENT_EVENTS
		:GetClientDiagnostics(): { ClientDiagnosticsRow }         -- one row per player that reported
		:GetServerHealth(): ServerHealth                          -- rolling server frame rate (always on)
		:BeginCapture(label: string?) / :FinishCapture(): PerfCapture.Report / :IsCapturing(): boolean
			-- a server perf window (PerfProbe labels, traffic per remote, memory); Studio tools and
			-- the stress scenario (ServerStorage/DevTools/Perf) use it.

	SecurityService.Telemetry (Chat 24: "Security.LevelChanged", "Security.Kick") is tracked as events.

	ReportClientDiagnostics (C->S, unreliable, 2 / 0.2 per s): { Fps, Ping (ms), GraphicsQuality? } from
	DiagnosticsController every NetworkConfig.DiagnosticsInterval; validated by schema (Net reports
	rejects to SecurityService) and aggregated per player (latest, average, minimum FPS, samples).
	Owner: Chat 25 (Documentation/PERFORMANCE.md).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)
local PerfCapture = require(ReplicatedStorage.Shared.Diagnostics.PerfCapture)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Schema = require(ReplicatedStorage.Shared.Networking.Schema)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)

local SecurityService = require(script.Parent.SecurityService)

local MESSAGE = "ReportClientDiagnostics"
local RECENT_EVENTS = 200
local MAX_EVENT_NAME = 64
local HEALTH_WINDOW = 5 -- seconds per server-health window

export type TrackedEvent = {
	Name: string,
	Time: number, -- server time
	Data: { [string]: any }?,
}

export type ClientDiagnosticsRow = {
	UserId: number,
	Name: string,
	Samples: number,
	Fps: number, -- latest
	AverageFps: number,
	MinFps: number,
	Ping: number, -- latest, ms
	AveragePing: number,
	GraphicsQuality: string?,
	LastReport: number, -- server time
}

export type ServerHealth = {
	Fps: number, -- frames per second over the last complete window
	WorstFrameMs: number, -- slowest frame interval in that window
	WindowSeconds: number,
}

local AnalyticsService = {
	Name = "AnalyticsService",
	Dependencies = { "SecurityService" },
}

local log = Log.new("AnalyticsService")

local counts: { [string]: number } = {}
local recent: { TrackedEvent } = {}
local recentNext = 1
local clients: { [Player]: ClientDiagnosticsRow } = {}
local health: ServerHealth = { Fps = 0, WorstFrameMs = 0, WindowSeconds = HEALTH_WINDOW }
local capture: PerfCapture.Capture? = nil
local started = false

local QUALITIES: { string } = table.clone(SettingsConfig.Fields.GraphicsQuality.Values :: { string })

local validateDiagnostics = Schema.table({
	Fps = Schema.number({ min = 0, max = 1000 }),
	Ping = Schema.number({ min = 0, max = 60000 }),
	GraphicsQuality = Schema.optional(Schema.string({ oneOf = QUALITIES })),
})

function AnalyticsService:Track(eventName: string, data: { [string]: any }?)
	if type(eventName) ~= "string" or eventName == "" or #eventName > MAX_EVENT_NAME then
		error("AnalyticsService:Track: eventName must be a non-empty string of at most 64 bytes", 2)
	end
	if data ~= nil and type(data) ~= "table" then
		error("AnalyticsService:Track: data must be a table or nil", 2)
	end
	counts[eventName] = (counts[eventName] or 0) + 1
	recent[recentNext] = { Name = eventName, Time = Workspace:GetServerTimeNow(), Data = data }
	recentNext = recentNext % RECENT_EVENTS + 1
end

function AnalyticsService:GetEventCounts(): { [string]: number }
	return table.clone(counts)
end

function AnalyticsService:GetRecentEvents(limit: number?): { TrackedEvent }
	local wanted = math.clamp(math.floor(limit or RECENT_EVENTS), 0, RECENT_EVENTS)
	local ordered: { TrackedEvent } = {}
	-- The ring's oldest entry is at recentNext once it has wrapped.
	for offset = 0, RECENT_EVENTS - 1 do
		local entry = recent[(recentNext - 1 + offset) % RECENT_EVENTS + 1]
		if entry ~= nil then
			table.insert(ordered, entry)
		end
	end
	while #ordered > wanted do
		table.remove(ordered, 1)
	end
	return ordered
end

function AnalyticsService:GetClientDiagnostics(): { ClientDiagnosticsRow }
	local rows: { ClientDiagnosticsRow } = {}
	for _, row in clients do
		table.insert(rows, table.clone(row))
	end
	table.sort(rows, function(a: ClientDiagnosticsRow, b: ClientDiagnosticsRow): boolean
		return a.UserId < b.UserId
	end)
	return rows
end

function AnalyticsService:GetServerHealth(): ServerHealth
	return table.clone(health)
end

function AnalyticsService:IsCapturing(): boolean
	return capture ~= nil
end

function AnalyticsService:BeginCapture(label: string?)
	if capture ~= nil then
		error("AnalyticsService:BeginCapture: a capture is already running", 2)
	end
	local created = PerfCapture.new("Server", label)
	created:Begin()
	capture = created
end

function AnalyticsService:FinishCapture(): PerfCapture.Report
	local current = capture
	if current == nil then
		error("AnalyticsService:FinishCapture: no capture is running", 2)
	end
	capture = nil
	return current:Finish()
end

-- Exposed for specs: applies one validated report as if it came from `player`.
function AnalyticsService:_Ingest(player: Player, report: NetTypes.ClientDiagnostics)
	local row = clients[player]
	local fps = report.Fps
	local ping = report.Ping
	if row == nil then
		clients[player] = {
			UserId = player.UserId,
			Name = player.Name,
			Samples = 1,
			Fps = fps,
			AverageFps = fps,
			MinFps = fps,
			Ping = ping,
			AveragePing = ping,
			GraphicsQuality = report.GraphicsQuality,
			LastReport = Workspace:GetServerTimeNow(),
		}
		return
	end
	local samples = row.Samples + 1
	row.Samples = samples
	row.Fps = fps
	row.AverageFps += (fps - row.AverageFps) / samples
	row.MinFps = math.min(row.MinFps, fps)
	row.Ping = ping
	row.AveragePing += (ping - row.AveragePing) / samples
	row.GraphicsQuality = report.GraphicsQuality
	row.LastReport = Workspace:GetServerTimeNow()
end

function AnalyticsService:_ForgetClient(player: Player)
	clients[player] = nil
end

function AnalyticsService:Init()
	SecurityService.Telemetry:Connect(function(eventName: string, data: { [string]: any })
		AnalyticsService:Track(eventName, data)
	end)
	Net.Server.SetValidator(MESSAGE, validateDiagnostics)
	Net.Server.On(MESSAGE, function(player: Player, payload: any)
		AnalyticsService:_Ingest(player, payload :: NetTypes.ClientDiagnostics)
	end)
end

function AnalyticsService:Start()
	if started then
		return
	end
	started = true
	Players.PlayerRemoving:Connect(function(player: Player)
		clients[player] = nil
	end)
	-- Rolling server frame rate: one cheap Heartbeat accumulator (a few additions per frame).
	local windowTime = 0
	local windowFrames = 0
	local windowWorst = 0
	RunService.Heartbeat:Connect(function(dt: number)
		windowTime += dt
		windowFrames += 1
		if dt > windowWorst then
			windowWorst = dt
		end
		if windowTime >= HEALTH_WINDOW then
			health = { Fps = windowFrames / windowTime, WorstFrameMs = windowWorst * 1000, WindowSeconds = windowTime }
			windowTime = 0
			windowFrames = 0
			windowWorst = 0
		end
	end)
	log:Debug("started")
end

return AnalyticsService
