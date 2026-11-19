--!strict
--[[
	DiagnosticsController — client telemetry and the client half of the perf tools (Chat 25).

	* Every NetworkConfig.DiagnosticsInterval seconds: ReportClientDiagnostics { Fps (average over the
	  interval), Ping (ms), GraphicsQuality } -> AnalyticsService. One Heartbeat accumulator; no other
	  per-frame work.
	* Studio only: a `DevBridge` BindableFunction child (execute_luau runs in another VM):
		"Begin", label?          -- start a client capture (PerfCapture "Client")
		"Finish"                  -- stop it; returns { Text = table, Report = PerfCapture.Report }
		"Last"                    -- the last finished capture's text ("" if none)
		"Status"                  -- "idle" | "capturing"
	  While ReplicatedStorage carries Keys.BootAttributes.PerfCaptureWindow ("<label>|<end server
	  time>", set by the server's stress scenario) the controller captures the same window by itself
	  and prints the table.
	* During a capture a render-step pair (priority First and Last + 1) measures the whole render step
	  per frame (Extra "RenderStepMs"): every BindToRenderStep callback (Input, Camera, Map, Weapon,
	  CharacterVisual, SubSpecial, Mobile) falls inside it.
	Owner: Chat 25 (Documentation/PERFORMANCE.md).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local PerfCapture = require(ReplicatedStorage.Shared.Diagnostics.PerfCapture)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)

local SettingsController = require(script.Parent.SettingsController)
local FxQuality = require(script.Parent.FXController.Quality) -- (audit 2026-11-13, cg#8) the shared "Auto" (pure)

local MESSAGE = "ReportClientDiagnostics"
local BRACKET_FIRST = "InkwavePerfBracketFirst"
local BRACKET_LAST = "InkwavePerfBracketLast"
local WINDOW_ATTRIBUTE = Keys.BootAttributes.PerfCaptureWindow

local DiagnosticsController = {
	Name = "DiagnosticsController",
	Dependencies = { "SettingsController" },
}

local log = Log.new("DiagnosticsController")
local maid = Maid.new()
local localPlayer = Players.LocalPlayer

local capture: PerfCapture.Capture? = nil
local captureMaid: Maid.Maid? = nil
local bracketSamples: { number } = {}
local lastText = ""
local autoToken = 0

local function sendDiagnostics(fps: number)
	local ping = 0
	local ok, value = pcall(function(): number
		return localPlayer:GetNetworkPing()
	end)
	if ok and type(value) == "number" and value == value then
		ping = math.clamp(value * 1000, 0, 60000)
	end
	local quality = SettingsController:GetValue("GraphicsQuality")
	if quality == "Auto" then
		quality = FxQuality.sharedAuto() or quality -- (audit 2026-11-13, cg#8) the tier in use while SharedAuto is on
	end
	Net.Client.Fire(MESSAGE, {
		Fps = math.clamp(fps, 0, 1000),
		Ping = ping,
		GraphicsQuality = if type(quality) == "string" then quality else nil,
	})
end

-- Renderer counters worth a line in the client table (Studio only; the renderer's own bridge).
local function rendererExtras(report: PerfCapture.Report)
	local rendering = script.Parent.Parent:FindFirstChild("Rendering")
	local unit = if rendering ~= nil then rendering:FindFirstChild("PaintRenderer") else nil
	local bridge = if unit ~= nil then unit:FindFirstChild(Keys.Instances.DevBridge) else nil
	if bridge == nil or not bridge:IsA("BindableFunction") then
		return
	end
	local ok, stats = pcall(function(): any
		return bridge:Invoke("Stats")
	end)
	if not ok or type(stats) ~= "table" then
		return
	end
	report.Extra.PaintRenderer = string.format(
		"fallback=%s pages=%s imageMB=%.2f cpuMB=%.2f received=%s",
		tostring(stats.Fallback),
		tostring(stats.Pages),
		(tonumber(stats.ImageBytes) or 0) / 1048576,
		(tonumber(stats.CpuBytes) or 0) / 1048576,
		tostring(stats.RecordsReceived)
	)
end

local function beginCapture(label: string?)
	if capture ~= nil then
		error("DiagnosticsController: a capture is already running", 2)
	end
	local created = PerfCapture.new("Client", label)
	local owned = Maid.new()
	table.clear(bracketSamples)
	local bracketStart = 0
	RunService:BindToRenderStep(BRACKET_FIRST, Enum.RenderPriority.First.Value, function()
		bracketStart = os.clock()
	end)
	RunService:BindToRenderStep(BRACKET_LAST, Enum.RenderPriority.Last.Value + 1, function()
		if bracketStart > 0 then
			table.insert(bracketSamples, os.clock() - bracketStart)
		end
	end)
	owned:Add(function()
		RunService:UnbindFromRenderStep(BRACKET_FIRST)
		RunService:UnbindFromRenderStep(BRACKET_LAST)
	end)
	created:Begin()
	capture = created
	captureMaid = owned
end

local function finishCapture(): (string, PerfCapture.Report)
	local current = capture
	if current == nil then
		error("DiagnosticsController: no capture is running", 2)
	end
	capture = nil
	local report = current:Finish()
	if captureMaid ~= nil then
		captureMaid:Cleanup()
		captureMaid = nil
	end
	local bracket = PerfCapture.Distribution(bracketSamples)
	report.Extra.RenderStepMs = string.format(
		"avg %.3f p50 %.3f p95 %.3f max %.3f (all BindToRenderStep callbacks, per frame)",
		bracket.AvgMs,
		bracket.P50Ms,
		bracket.P95Ms,
		bracket.MaxMs
	)
	rendererExtras(report)
	lastText = PerfCapture.Format(report)
	return lastText, report
end

-- Server stress captures: mirror the announced window on this client.
local function onWindowChanged()
	local value = ReplicatedStorage:GetAttribute(WINDOW_ATTRIBUTE)
	autoToken += 1
	local token = autoToken
	if type(value) ~= "string" then
		if capture ~= nil then
			local text = finishCapture()
			print(text)
		end
		return
	end
	local label, endsAtText = string.match(value, "^(.*)|([%d%.]+)$")
	local endsAt = tonumber(endsAtText)
	if label == nil or endsAt == nil then
		return
	end
	if capture ~= nil then
		finishCapture()
	end
	beginCapture(label)
	task.delay(math.max(0, (endsAt :: number) - Workspace:GetServerTimeNow()), function()
		if token == autoToken and capture ~= nil then
			local text = finishCapture()
			print(text)
		end
	end)
end

local function createDevBridge()
	local existing = script:FindFirstChild(Keys.Instances.DevBridge)
	if existing ~= nil then
		existing:Destroy()
	end
	local bridge = Instance.new("BindableFunction")
	bridge.Name = Keys.Instances.DevBridge
	bridge.OnInvoke = function(command: string, argument: any): any
		if command == "Begin" then
			beginCapture(if type(argument) == "string" then argument else nil)
			return true
		elseif command == "Finish" then
			local text, report = finishCapture()
			return { Text = text, Report = report }
		elseif command == "Last" then
			return lastText
		elseif command == "Status" then
			return if capture ~= nil then "capturing" else "idle"
		end
		error("DiagnosticsController.DevBridge: unknown command " .. tostring(command), 2)
	end
	bridge.Parent = script
	maid:Add(bridge)
end

function DiagnosticsController:Init() end

function DiagnosticsController:Start()
	local elapsed = 0
	local frames = 0
	local interval = NetworkConfig.DiagnosticsInterval
	maid:Add(RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		frames += 1
		if elapsed >= interval then
			local fps = frames / elapsed
			elapsed = 0
			frames = 0
			sendDiagnostics(fps)
		end
	end))
	if RunService:IsStudio() then
		createDevBridge()
		maid:Add(ReplicatedStorage:GetAttributeChangedSignal(WINDOW_ATTRIBUTE):Connect(onWindowChanged))
		if ReplicatedStorage:GetAttribute(WINDOW_ATTRIBUTE) ~= nil then
			task.defer(onWindowChanged)
		end
	end
	log:Debug("started")
end

function DiagnosticsController:Stop()
	if capture ~= nil then
		(capture :: PerfCapture.Capture):Abort()
		capture = nil
	end
	if captureMaid ~= nil then
		captureMaid:Cleanup()
		captureMaid = nil
	end
	maid:Cleanup()
end

return DiagnosticsController
