--!strict
--[[
	PaintRenderer — visual paint: confirmed SplatRecords rasterised into EditableImages (organic splats, rays,
	droplets, spatter, wall drips, fresh-then-dry ink) under a per-frame budget. Never affects gameplay.

	Lifecycle unit (Documentation/ARCHITECTURE.md §4). Public API (Documentation/CONTRACTS.md §7):
		PaintRenderer:SetQuality(level: "Low" | "Medium" | "High")
		PaintRenderer:GetStats(): { [string]: number }

	Follows PaintController (the client's gameplay replica, Chat 04):
	  * RecordApplied(record)  -> draw the confirmed record (after the replica grid applied it),
	  * PaintReset(session)    -> clear the visuals,
	  * SnapshotApplied()      -> redraw every face from the replica grid (joins, resyncs),
	  * GetSurfaces()          -> the faces to paint. TurfGrid replaces its frozen surface list on every
	                              registration, so a new map is detected by identity each frame (O(1)).
	The visual quality follows SettingsController's "GraphicsQuality" ("Auto" = by device).
	(Chat 27B) "ColorblindInks" drives InkPalette, the client-side colour-blind remap of the replicated
	palette (PaintOwners / Teams colours) that every ink consumer reads; the paint is redrawn from the
	grid when it changes. Studio DevBridge "Palette" reports it.

	Studio only: a `DevBridge` BindableFunction child of this module exposes the LIVE renderer to tools
	(execute_luau runs in a separate VM): "Stats", "Compare" (visuals vs the replica grid), "BeginMeasure" /
	"EndMeasure" (frame and renderer step times over a window), "ForceFallback" (pooled-decal path), "CpuOnly"
	(pipeline without EditableImage uploads), "SetQuality", "ResetTimings".

	EditableImages need Game Settings > Security > "Allow Mesh / Image APIs" in playtests and live games; without
	it the pages are refused (probed at layout, or an upload fails) and the pooled decals draw instead.

	Private helpers: RendererCore (orchestration), SplatShape (pure maths), SplatGenerator (rasteriser),
	AtlasLayout (pages/texture mapping), SurfaceCanvas (EditableImages), PaintRenderScheduler (budget/priority),
	GridRebuild (grid -> visuals), DecalFallback (no-EditableImage path).
	Owner: Chat 05. Spec: Documentation/PAINT_API.md §7.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local PaintTypes = require(ReplicatedStorage.Shared.Types.Paint)
local PaintVisualConfig = require(ReplicatedStorage.Shared.Config.PaintVisualConfig)
local BaseFieldConfig = require(ReplicatedStorage.Shared.Config.BaseFieldConfig)
local BaseFields = require(ReplicatedStorage.Shared.Maps.BaseFields)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)
local PaintController = require(script.Parent.Parent.Controllers.PaintController)
local SettingsController = require(script.Parent.Parent.Controllers.SettingsController)
local InkPalette = require(script.InkPalette)
local RendererCore = require(script.RendererCore)

type SplatRecord = PaintTypes.SplatRecord
type PaintSurface = PaintTypes.PaintSurface
type QualityName = RendererCore.QualityName
type Core = RendererCore.RendererCore

local QUALITY_SETTING = "GraphicsQuality"
local COLORBLIND_SETTING = "ColorblindInks" -- (Chat 27B) InkPalette

local PaintRenderer = {
	Name = "PaintRenderer",
	Dependencies = { "PaintController", "SettingsController" },
}

local log = Log.new("PaintRenderer")
local maid = Maid.new()
local core: Core? = nil
local inkPalette: InkPalette.InkPalette? = nil -- (Chat 27B) the colour-blind remap
local repaintPending = false -- the palette changed: redraw the paint from the grid next frame
local followed: { PaintSurface }? = nil -- the PaintController surface list currently laid out (identity)
local ownerBases: { [number]: number } = {} -- surface id -> offset of its cells in the grid's owner buffer
local malformedWarned = false

local function deviceQuality(): QualityName
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return PaintVisualConfig.DefaultQualityTouch :: QualityName
	end
	return PaintVisualConfig.DefaultQualityDesktop :: QualityName
end

-- (audit 2026-11-13, Round 5, client_gameplay#8) FXController.Quality's shared "Auto" while its switch SharedAuto is on;
-- nil while it is off (or the module is missing): read on demand, this renderer stays a leaf
local function sharedAuto(): QualityName?
	local ok, tier = pcall(function(): any
		local controllers = script.Parent.Parent:FindFirstChild("Controllers")
		local fx = controllers and controllers:FindFirstChild("FXController")
		local module = fx and fx:FindFirstChild("Quality")
		return if module ~= nil then (require(module :: ModuleScript) :: any).sharedAuto() else nil
	end)
	return if ok and (tier == "Low" or tier == "Medium" or tier == "High") then tier else nil
end

-- "Low" / "Medium" / "High" as set; "Auto" (or anything unknown) by device.
local function resolveQuality(setting: any): QualityName
	if setting == "Low" or setting == "Medium" or setting == "High" then
		return setting
	end
	return sharedAuto() or deviceQuality()
end

local function settingQuality(): QualityName
	local ok, value = pcall(SettingsController.GetValue, SettingsController, QUALITY_SETTING)
	return resolveQuality(if ok then value else nil)
end

-- (Chat 27B) The ColorblindInks setting (false while the field does not exist).
local function settingColorblind(): boolean
	local ok, value = pcall(SettingsController.GetValue, SettingsController, COLORBLIND_SETTING)
	return ok and value == true
end

local function getCore(): Core
	local existing = core
	if existing then
		return existing
	end
	local created = RendererCore.new({
		Quality = settingQuality(),
		Warn = function(message: string)
			log:Warn("%s", message)
		end,
	})
	core = created
	return created
end

--[[
	Lays out PaintController's current surface list if it changed (TurfGrid publishes a new frozen list on every
	map registration). Returns true when it did (which also cleared the visuals: a new layout has no paint).
]]
local function syncSurfaces(): boolean
	local surfaces = PaintController:GetSurfaces()
	if surfaces == followed then
		return false
	end
	followed = surfaces
	table.clear(ownerBases)
	-- TurfGrid stores owners surface after surface, in id order (surface.Id == its index)
	local base = 0
	for _, surface in surfaces do
		ownerBases[surface.Id] = base
		base += surface.CellsU * surface.CellsV
	end
	getCore():SetSurfaces(surfaces)
	return true
end

-- The replica grid's owners of one surface (a copy), or nil when the layout changed meanwhile.
local function sampleBulk(surfaceId: number): buffer?
	local surfaces = followed
	if surfaces == nil or PaintController:GetSurfaces() ~= surfaces then
		return nil
	end
	local surface = surfaces[surfaceId]
	local base = ownerBases[surfaceId]
	if surface == nil or base == nil then
		return nil
	end
	local count = surface.CellsU * surface.CellsV
	local owners = PaintController:GetGrid():GetOwnersBuffer()
	if base + count > buffer.len(owners) then
		return nil
	end
	local copy = buffer.create(count)
	buffer.copy(copy, 0, owners, base, count)
	return copy
end

-- Per-cell fallback of sampleBulk (same guard).
local function sampleCell(surfaceId: number, cellU: number, cellV: number): number
	local surfaces = followed
	if surfaces == nil or PaintController:GetSurfaces() ~= surfaces or surfaces[surfaceId] == nil then
		return 0
	end
	return PaintController:GetGrid():GetCellOwner(surfaceId, cellU, cellV)
end

-- (Chat 37) The local player's PaintOwnerId (Player attribute CombatantId -> its record), 0 without one.
local function localOwnerId(): number
	local player = Players.LocalPlayer
	local id = if player ~= nil then player:GetAttribute(Keys.PlayerAttributes.CombatantId) else nil
	local folder = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
	local record = if folder ~= nil and id ~= nil then folder:FindFirstChild(tostring(id)) else nil
	local owner = if record ~= nil then record:GetAttribute(Keys.CombatantAttributes.PaintOwnerId) else nil
	return if type(owner) == "number" then owner else 0
end

-- (2026-10-11, base forcefields) the local player's TeamId (0 without a record / in free-for-all).
local function localTeamId(): number
	local player = Players.LocalPlayer
	local id = if player ~= nil then player:GetAttribute(Keys.PlayerAttributes.CombatantId) else nil
	local folder = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
	local record = if folder ~= nil and id ~= nil then folder:FindFirstChild(tostring(id)) else nil
	local team = if record ~= nil then record:GetAttribute(Keys.CombatantAttributes.TeamId) else nil
	return if type(team) == "number" then team else 0
end

local function onRecordApplied(record: SplatRecord, result: PaintTypes.SplatResult?)
	syncSurfaces()
	local valid, reason = RendererCore.ValidateRecord(record)
	if valid then
		-- (Chat 37) the replica's result: a record that changed no cell's owner may be skipped when far / unseen
		getCore():ApplyRecord(record, if result ~= nil then result.CellsChanged else nil)
	elseif not malformedWarned then
		malformedWarned = true -- the replica already validated it; this would be a contract bug
		log:Warn("ignored a malformed record: %s", tostring(reason))
	end
end

local function onPaintReset(_session: number)
	if not syncSurfaces() then
		getCore():Reset()
	end
end

local function onSnapshotApplied()
	syncSurfaces()
	getCore():RebuildFromGrid()
end

------------------------------------------------------------------------------------------------
-- Studio-only diagnostics bridge
------------------------------------------------------------------------------------------------

-- A measurement window: Heartbeat frame times plus the renderer's own step times (Studio diagnostics).
type Window = { Connection: RBXScriptConnection, Frames: number, Total: number, Worst: number, Received: number, Slow: number }
local window: Window? = nil

local function beginMeasure()
	local renderer = getCore()
	if window then
		window.Connection:Disconnect()
	end
	renderer:ResetTimingStats()
	local state: Window
	state = {
		Frames = 0,
		Total = 0,
		Worst = 0,
		Slow = 0,
		Received = renderer:GetStats().RecordsReceived,
		Connection = RunService.Heartbeat:Connect(function(dt: number)
			state.Frames += 1
			state.Total += dt
			state.Worst = math.max(state.Worst, dt)
			if dt > 1 / 50 then
				state.Slow += 1
			end
		end),
	}
	window = state
end

local function endMeasure(): { [string]: number }
	local state = window
	if state == nil then
		error("PaintRenderer.DevBridge: EndMeasure without BeginMeasure", 2)
	end
	state.Connection:Disconnect()
	window = nil
	local stats = getCore():GetStats()
	return {
		Frames = state.Frames,
		FrameMsAvg = state.Total / math.max(1, state.Frames) * 1000,
		FrameMsMax = state.Worst * 1000,
		FramesOver20Ms = state.Slow,
		RendererSteps = stats.TimedSteps,
		RendererMsAvg = stats.StepMsTotal / math.max(1, stats.TimedSteps),
		RendererMsMax = stats.StepMsMax,
		RendererStepsOverBudget = stats.StepsOverBudget,
		IntakeMsMax = stats.IntakeMsMax,
		PlaybackMsMax = stats.PlaybackMsMax,
		EvaluateMsMax = stats.EvaluateMsMax,
		DryMsMax = stats.DryMsMax,
		FlushMsMax = stats.FlushMsMax,
		RecordsDuringWindow = stats.RecordsReceived - state.Received,
		ClientMemoryMb = Stats:GetTotalMemoryUsageMb(),
	}
end

local function createDevBridge()
	if not RunService:IsStudio() then
		return
	end
	local existing = script:FindFirstChild(Keys.Instances.DevBridge)
	if existing ~= nil then
		existing:Destroy()
	end
	local bridge = Instance.new("BindableFunction")
	bridge.Name = Keys.Instances.DevBridge
	bridge.OnInvoke = function(command: string, argument: any): any
		local renderer = getCore()
		if command == "Stats" then
			local stats = renderer:GetStats()
			stats.WorkspaceInstances = #Workspace:GetDescendants()
			stats.ClientMemoryMb = Stats:GetTotalMemoryUsageMb()
			return stats
		elseif command == "Compare" then
			syncSurfaces()
			return renderer:CompareWithGrid(PaintController:GetGrid())
		elseif command == "BeginMeasure" then
			beginMeasure()
			return true
		elseif command == "EndMeasure" then
			return endMeasure()
		elseif command == "ForceFallback" then
			renderer:SetForceFallback(argument == true)
			if argument ~= true then
				renderer:RebuildFromGrid() -- back on EditableImages: redraw what the grid holds
			end
			return renderer:IsFallback()
		elseif command == "CpuOnly" then
			-- the full pipeline on CPU pages (no EditableImage uploads): measurements / comparisons in playtests
			-- of a place that does not allow EditableImages
			renderer:SetUseImages(argument ~= true)
			return renderer:GetStats().UsesImages
		elseif command == "SetQuality" then
			PaintRenderer:SetQuality(argument)
			return renderer:GetQuality()
		elseif command == "ResetTimings" then
			renderer:ResetTimingStats()
			return true
		elseif command == "Latency" then
			-- (Chat 37) record -> canvas latency (Own / Near / Far, ms) and the backlog; argument true resets
			return renderer:GetLatency(argument == true)
		elseif command == "Profile" then
			-- (Chat 37) SplatGenerator phase profile: true starts (clears) it, false stops it and returns
			-- the seconds per phase (Extras, Setup, Rows, Sort)
			local generator = require(script.SplatGenerator) :: any
			local current = generator.Profile
			if argument == true then
				generator.Profile = {}
				return true
			end
			generator.Profile = nil
			return current
		elseif command == "Palette" then
			-- (Chat 27B) the colour-blind remap: stats and the colours the renderer uses now
			local palette = inkPalette
			local colors: { [string]: string } = {}
			for _, owner in { 1, 2, 3, 4 } do
				colors[tostring(owner)] = renderer:GetOwnerColor(owner):ToHex()
			end
			return { Palette = if palette ~= nil then palette:GetStats() else nil, OwnerColors = colors }
		end
		error("PaintRenderer.DevBridge: unknown command " .. tostring(command), 2)
	end
	bridge.Parent = script
	maid:Add(bridge)
end

------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

function PaintRenderer:Init()
	local renderer = getCore()
	renderer:SetGridSource(sampleCell, sampleBulk)
	maid:Add(PaintController.RecordApplied:Connect(onRecordApplied))
	maid:Add(PaintController.PaintReset:Connect(onPaintReset))
	maid:Add(PaintController.SnapshotApplied:Connect(onSnapshotApplied))
	maid:Add(SettingsController.Changed:Connect(function(key: string, value: any)
		if key == QUALITY_SETTING then
			getCore():SetQuality(settingQuality())
		elseif key == COLORBLIND_SETTING then
			local palette = inkPalette
			if palette ~= nil then
				palette:SetEnabled(value == true)
			end
		end
	end))
end

function PaintRenderer:Start()
	syncSurfaces()
	-- (Chat 27B) The colour-blind remap of the replicated palette (every ink consumer follows it);
	-- the paint already drawn is redrawn from the grid with the new colours on the next frame.
	local palette = InkPalette.new({
		Root = ReplicatedStorage,
		Player = Players.LocalPlayer,
		Enabled = settingColorblind(),
		OnChanged = function()
			repaintPending = true
		end,
	})
	inkPalette = palette
	maid:Add(function()
		inkPalette = nil
		palette:Destroy()
	end)
	local ownerCheckAt = 0
	maid:Add(RunService.Heartbeat:Connect(PerfProbe.Wrap("PaintRenderer", function()
		syncSurfaces()
		if repaintPending then
			repaintPending = false
			getCore():RebuildFromGrid()
		end
		local clock = os.clock()
		if clock >= ownerCheckAt then
			ownerCheckAt = clock + 0.5
			getCore():SetLocalOwner(localOwnerId())
		end
		getCore():Step()
	end)))
	createDevBridge()
end

function PaintRenderer:Stop()
	maid:Cleanup()
	if window then
		window.Connection:Disconnect()
		window = nil
	end
	followed = nil
	table.clear(ownerBases)
	if core then
		core:Destroy()
		core = nil
	end
end

--[[
	Visual quality tier (visuals only; gameplay is identical on every tier). Normally driven by the
	"GraphicsQuality" setting; an explicit call lasts until that setting changes. Relayouts the pages and redraws
	from the gameplay grid.
]]
function PaintRenderer:SetQuality(level: QualityName)
	if level ~= "Low" and level ~= "Medium" and level ~= "High" then
		error(string.format("PaintRenderer:SetQuality: level must be \"Low\", \"Medium\" or \"High\" (got %s)", tostring(level)), 2)
	end
	getCore():SetQuality(level)
end

--[[
	Counters and gauges (numbers only): Quality (1..3), Surfaces, SurfacesDrawable, Pages, ImageBytes, CpuBytes,
	Textures, FloorDensity / WallDensity (texels per stud), RecordsReceived, Stamps, StampsInstant, QueuedRecords,
	PendingJobs, ActiveStamps, PendingDry, EntriesComposited, TexelsFlushed, FlushCalls, DryPasses, Rebuilds,
	StepMsLast / StepMsAvg / StepMsMax, StepsOverBudget, Fallback (0/1), FallbackPlates, ...
]]
function PaintRenderer:GetStats(): { [string]: number }
	return getCore():GetStats()
end

export type PredictedSplat = {
	Position: Vector3, -- splat centre (the impact point pushed out along the normal, like the server)
	Radius: number,
	Normal: Vector3?,
	Direction: Vector3?, -- travel direction (directional smear)
	Stretch: number?,
}

local predictRandom = Random.new()

--[[
	(Chat 37, additive) Visual-only prediction of the local player's own ink: WeaponController calls it the frame a
	predicted round of a local shot hits the world (and for its trail drips), so the ink appears at once instead of
	a round trip + a paint batch + the renderer's queue later. Drawn in the local player's ink with top priority and
	reconciled with the confirmed SplatRecords (RendererCore:PredictRecord). Never read by gameplay; ignored until
	the local player has a paint owner, and in the decal fallback.
	(2026-10-11, base forcefields) clipped like PaintService clips it: no predicted ink inside another team's base
	(Shared/Maps/BaseFields.clipSplat).
]]
function PaintRenderer:PredictSplat(spec: PredictedSplat)
	if type(spec) ~= "table" or typeof(spec.Position) ~= "Vector3" or type(spec.Radius) ~= "number" then
		error("PaintRenderer:PredictSplat: expected { Position: Vector3, Radius: number, ... }", 2)
	end
	local owner = localOwnerId()
	if owner == 0 then
		return
	end
	-- (2026-10-11, base forcefields) PaintService keeps another team's ink out of a base zone: predict the same clip
	local radius = spec.Radius
	if BaseFieldConfig.Paint.Enabled then
		local clipped = BaseFields.clipSplat(BaseFields.Active().Zones, localTeamId(), spec :: any)
		if clipped == nil then
			return
		end
		radius = clipped.Radius
	end
	syncSurfaces()
	local record: SplatRecord = {
		Sequence = 0,
		OwnerId = owner,
		Shape = "Round",
		Position = spec.Position,
		Radius = math.clamp(radius, 0.05, 64),
		Normal = spec.Normal,
		Direction = spec.Direction,
		Stretch = math.max(0, spec.Stretch or 0),
		Length = nil,
		Seed = predictRandom:NextInteger(0, 65535),
		ServerTime = Workspace:GetServerTimeNow(),
	}
	getCore():PredictRecord(record)
end

return PaintRenderer
