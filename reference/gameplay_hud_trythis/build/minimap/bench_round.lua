-- Edit-mode bench (throwaway): the REAL round MinimapView (code/MinimapView.lua from the build server) on a clone round
-- card (Sibling ScreenGui in StarterGui, Archivable = false) over the real TidewaterPlaza turf raster (TurfRaster "Runs"),
-- stepped from RenderStepped with a fake camera yaw (90 deg/s) and a walking player (16 studs/s), Update at 20 Hz.
-- Per phase: median Stats.RenderCPUFrameTime over the drawn frames, mean / max Lua ms of Step and Update; plus the CPU
-- cost of a forced layout after a turning + moving step. Destroys everything at the end.
local Http = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local StarterGui = game:GetService("StarterGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PHASE_SECONDS = 2.2
local out = {}
local gui: ScreenGui? = nil
local cleanups: { () -> () } = {}

local function median(list: { number }): number
	if #list == 0 then
		return 0
	end
	local copy = table.clone(list)
	table.sort(copy)
	return copy[math.ceil(#copy / 2)]
end
local function mean(list: { number }): number
	local total = 0
	for _, v in list do
		total += v
	end
	return if #list > 0 then total / #list else 0
end
local function maxOf(list: { number }): number
	local m = 0
	for _, v in list do
		m = math.max(m, v)
	end
	return m
end

local ok, err = pcall(function()
	for _, name in { "MinimapBench_tmp", "MinimapPreview_tmp", "MinimapProbe_tmp" } do
		local old = StarterGui:FindFirstChild(name)
		if old ~= nil then
			old:Destroy()
		end
	end
	local folder = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController
	local src = Http:GetAsync("http://127.0.0.1:8868/code/MinimapView.lua?t=" .. os.clock(), true)
	local fn = assert(loadstring(src, "=MinimapView(build)"))
	setfenv(fn, setmetatable({ script = folder.MinimapView }, { __index = getfenv() }))
	local MinimapView = fn()
	local FreshRequire = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
	local function fresh(module: ModuleScript): any
		return FreshRequire.new():Require(module)
	end
	local MapProjection = fresh(folder.MapProjection)
	local TurfRaster = fresh(folder.TurfRaster)
	local MapQuery = fresh(ReplicatedStorage.Shared.Maps.MapQuery)
	local TurfGrid = fresh(ReplicatedStorage.Shared.Paint.TurfGrid)
	local PaintCodec = fresh(ReplicatedStorage.Shared.Paint.PaintCodec)
	local Keys = fresh(ReplicatedStorage.Shared.Types.Keys)
	local PINK, LIME = Color3.fromHex("fd3ae4"), Color3.fromHex("a2f00c")

	local map = game.ServerStorage.Maps.TidewaterPlaza:Clone()
	table.insert(cleanups, function()
		map:Destroy()
	end)
	local grid = TurfGrid.new()
	grid:RegisterMap(map)
	local rect = MapQuery.getBounds(map)
	local bounds = { MinX = rect.MinX, MaxX = rect.MaxX, MinZ = rect.MinZ, MaxZ = rect.MaxZ }
	local ownPad = MapQuery.getSpawnPad(map, 1)
	local projection = MapProjection.new(bounds, MapProjection.chooseDown(bounds, if ownPad then ownPad.Position else nil), 1)
	local parts = MapQuery.getGeometryParts(map)
	for _, pad in MapQuery.getTaggedParts(map, Keys.Tags.SpawnPoint) do
		table.insert(parts, pad)
	end
	-- heavy paint so the run views are near the 3000 cap
	local rng = Random.new(5)
	local seq = 0
	for _ = 1, 900 do
		local x = rng:NextNumber(bounds.MinX, bounds.MaxX)
		local z = rng:NextNumber(bounds.MinZ, bounds.MaxZ)
		local top: number? = nil
		for _, part in parts do
			local p, s = part.Position, part.Size
			if math.abs(x - p.X) <= s.X / 2 and math.abs(z - p.Z) <= s.Z / 2 then
				top = math.max(top or -math.huge, p.Y + s.Y / 2)
			end
		end
		if top ~= nil then
			seq += 1
			pcall(function()
				grid:ApplyRecord(PaintCodec.QuantizeSpec({ Position = Vector3.new(x, top + 0.5, z), Radius = rng:NextNumber(2, 5), Normal = Vector3.yAxis }, rng:NextInteger(1, 2), 1000 + seq, 1, 1700000000 + seq))
			end)
		end
	end
	local raster = TurfRaster.new({
		Grid = grid,
		Projection = projection,
		GeometryParts = parts,
		OwnerColor = function(owner: number): Color3?
			return if owner == 1 then PINK elseif owner == 2 then LIME else nil
		end,
		UseEditableImage = false,
	})
	TurfRaster.buildNow(raster)
	table.insert(cleanups, function()
		raster:Destroy()
	end)

	local screen = Instance.new("ScreenGui")
	screen.Name = "MinimapBench_tmp"
	screen.Archivable = false
	screen.IgnoreGuiInset = true
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.DisplayOrder = 60
	screen.Enabled = false
	gui = screen
	local card = Instance.new("Frame")
	card.Name = "Minimap"
	card.BackgroundTransparency = 1
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromOffset(200, 300)
	card.Size = UDim2.fromOffset(224.6, 224.6)
	card:SetAttribute("MapStyle", "Round")
	card.Parent = screen
	local clip = Instance.new("CanvasGroup")
	clip.Name = "MapClip"
	clip.Size = UDim2.fromScale(1, 1)
	clip.BackgroundColor3 = Color3.fromRGB(22, 28, 46)
	clip.Parent = card
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = clip
	local view = MinimapView.new()
	view.Root.Parent = clip
	table.insert(cleanups, function()
		view:Destroy()
	end)
	local content = raster:CreateView("Bench")
	view:SetRaster(content)
	screen.Parent = StarterGui
	local runs = raster.Stats.Runs.Bench or 0
	table.insert(out, string.format("raster %s %dx%d, %d runs in the view (cap 3000)", raster.Mode, projection.Width, projection.Height, runs))

	local start = Vector3.new(14, 0, 70)
	local function frameAt(now: number, yawDeg: number, walk: number): any
		local yaw = math.rad(yawDeg)
		local me = start + Vector3.new(math.sin(now * 0.9) * walk, 0, -now * walk * 0.5 % 120)
		local dots = {}
		for i = 1, 9 do
			local a = i * 0.7 + now * 0.4
			table.insert(dots, { Id = i, Position = me + Vector3.new(math.cos(a) * (20 + i * 6), 0, math.sin(a) * (20 + i * 6)), Color = if i % 2 == 0 then PINK else LIME, Ally = i % 2 == 0 })
		end
		return {
			Projection = projection,
			SelfWorld = me,
			SelfFacing = Vector3.new(math.sin(yaw), 0, -math.cos(yaw)),
			TeamColor = PINK,
			Dots = dots,
			Pads = {},
			Marks = {},
			ServerNow = 1000 + now,
			Flags = {},
			CameraLook = Vector3.new(math.sin(yaw), 0, -math.cos(yaw)),
			Now = now,
		}
	end

	local function phase(label: string, moving: boolean, turning: boolean)
		local cpu, stepMs, updateMs = {}, {}, {}
		local t0 = os.clock()
		local nextUpdate = 0
		local conn = RunService.RenderStepped:Connect(function()
			local now = os.clock() - t0
			table.insert(cpu, Stats.RenderCPUFrameTime)
			if not moving and not turning then
				return
			end
			local yaw = if turning then now * 90 else 30
			local walk = if moving then 16 else 0
			if now >= nextUpdate then
				nextUpdate = now + 0.05
				local a = os.clock()
				view:Update(frameAt(if moving then now else 0, yaw, walk))
				table.insert(updateMs, 1000 * (os.clock() - a))
			else
				local a = os.clock()
				view:Step(now)
				table.insert(stepMs, 1000 * (os.clock() - a))
			end
		end)
		task.wait(PHASE_SECONDS)
		conn:Disconnect()
		table.insert(out, string.format("%-36s render CPU median %5.2f ms (%2d frames) | Step %.3f ms avg %.3f max | Update %.3f ms avg %.3f max",
			label, 1000 * median(cpu), #cpu, mean(stepMs), maxOf(stepMs), mean(updateMs), maxOf(updateMs)))
	end

	phase("A hidden", false, false)
	screen.Enabled = true
	view:Update(frameAt(0, 30, 0))
	task.wait(0.2)
	phase("B round, still", false, false)
	phase("C round, turning + walking", true, true)
	phase("D round, walking (no turn)", true, false)
	card:SetAttribute("MapTurn", false)
	phase("E north-up (MapTurn=false), walking", true, true)
	card:SetAttribute("MapTurn", nil)
	card:SetAttribute("MapStyle", nil)
	view:Update(frameAt(0, 30, 0))
	phase("F card mode (MapStyle absent)", true, true)
	card:SetAttribute("MapStyle", "Round")
	view:Update(frameAt(0, 30, 0))

	-- forced layout after a turning + walking step: rotations only, so no run re-layout
	local first = content:FindFirstChildWhichIsA("Frame")
	local n = 120
	local a = os.clock()
	for i = 1, n do
		view:Step(10 + i * 0.016)
		view:Update(frameAt(10 + i * 0.016, i * 1.5, 16))
		if first ~= nil then
			local _ = first.AbsolutePosition
		end
	end
	table.insert(out, string.format("Update + forced layout (turning + walking): %.3f ms per frame (%d frames)", 1000 * (os.clock() - a) / n, n))
end)
for i = #cleanups, 1, -1 do
	pcall(cleanups[i])
end
if gui ~= nil then
	(gui :: ScreenGui):Destroy()
end
if not ok then
	table.insert(out, "ERROR " .. tostring(err))
end
return table.concat(out, "\n")
