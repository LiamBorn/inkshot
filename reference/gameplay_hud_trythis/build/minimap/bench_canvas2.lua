-- Edit-mode bench v2 (throwaway): the round minimap's paint layer (3000 run Frames = TurfRaster's MAX_RUNS) turning and
-- panning inside a circular CanvasGroup, with the runs either in a plain Frame ("Frame") or in a nested CanvasGroup
-- ("Canvas", so a turn / pan only re-composites a cached texture). Per phase: median Stats.RenderCPUFrameTime over the
-- drawn frames; plus the CPU cost of a forced layout (set, then read a run's absolute rect). Phases are interleaved and
-- repeated. Builds a Sibling ScreenGui in StarterGui (Archivable = false) and destroys it at the end, whatever happens.
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local StarterGui = game:GetService("StarterGui")

local PHASE_SECONDS = 1.2
local REPEATS = 2
local RUN_COLUMNS, RUN_ROWS, MAX_RUNS = 67, 118, 3000 -- TidewaterPlaza: 200 x 352 px, run step 3
local CIRCLE = 224.6
local VIEW_STUDS = 144 -- the visible diameter (radius 72 studs)

local out = {}
local screen: ScreenGui? = nil

local function median(list: { number }): number
	if #list == 0 then
		return 0
	end
	table.sort(list)
	return list[math.ceil(#list / 2)]
end

local ok, err = pcall(function()
	local old = StarterGui:FindFirstChild("MinimapBench_tmp")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "MinimapBench_tmp"
	gui.Archivable = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 60
	gui.Enabled = false
	screen = gui

	local palette = {
		Color3.fromRGB(232, 226, 214), Color3.fromRGB(205, 200, 190), Color3.fromRGB(150, 146, 140),
		Color3.fromRGB(253, 58, 228), Color3.fromRGB(162, 240, 12), Color3.fromRGB(22, 28, 46),
	}
	local function buildRuns(parent: Instance): (number, Frame)
		local rng = Random.new(7)
		local runs, first = 0, nil
		local row, column = 0, 0
		while runs < MAX_RUNS and row < RUN_ROWS do
			local left = RUN_COLUMNS - column
			local length = math.max(1, math.min(left, rng:NextInteger(1, 3)))
			local run = Instance.new("Frame")
			run.Name = "Run"
			run.BorderSizePixel = 0
			run.ZIndex = 2
			run.Position = UDim2.fromScale(column / RUN_COLUMNS, row / RUN_ROWS)
			run.Size = UDim2.new(length / RUN_COLUMNS, 1, 1 / RUN_ROWS, 1)
			run.BackgroundColor3 = palette[rng:NextInteger(1, #palette)]
			run.Parent = parent
			first = first or run
			runs += 1
			column += length
			if column >= RUN_COLUMNS then
				column = 0
				row += 1
			end
		end
		return runs, first :: Frame
	end

	-- one circle per variant, side by side
	local variants = {}
	for index, kind in { "Frame", "Canvas" } do
		local clip = Instance.new("CanvasGroup")
		clip.Name = "MapClip_" .. kind
		clip.AnchorPoint = Vector2.new(0.5, 0.5)
		clip.Position = UDim2.fromOffset(160 + (index - 1) * 260, 300)
		clip.Size = UDim2.fromOffset(CIRCLE, CIRCLE)
		clip.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
		clip.Visible = false
		clip.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = clip
		local pivot = Instance.new("Frame")
		pivot.Name = "Pivot"
		pivot.BackgroundTransparency = 1
		pivot.AnchorPoint = Vector2.new(0.5, 0.5)
		pivot.Position = UDim2.fromScale(0.5, 0.5)
		pivot.Size = UDim2.fromScale(1, 1)
		pivot.Parent = clip
		local world: GuiObject
		if kind == "Canvas" then
			local canvas = Instance.new("CanvasGroup")
			canvas.BackgroundTransparency = 1
			world = canvas
		else
			local frame = Instance.new("Frame")
			frame.BackgroundTransparency = 1
			world = frame
		end
		world.Name = "World"
		world.Size = UDim2.fromScale(200 / VIEW_STUDS, 352 / VIEW_STUDS)
		world.Position = UDim2.fromScale(0.5 - 0.4 * 200 / VIEW_STUDS, 0.5 - 0.6 * 352 / VIEW_STUDS)
		local runs, first = buildRuns(world)
		world.Parent = pivot
		variants[kind] = { Clip = clip, Pivot = pivot, World = world, First = first, Runs = runs }
	end
	gui.Parent = StarterGui
	table.insert(out, string.format("runs per circle: Frame %d, Canvas %d (%d x %d grid), circle %.1f px, view %d studs",
		variants.Frame.Runs, variants.Canvas.Runs, RUN_COLUMNS, RUN_ROWS, CIRCLE, VIEW_STUDS))

	local function pan(v, frame: number)
		v.World.Position = UDim2.fromScale(0.5 - (0.4 + 0.002 * (frame % 50)) * 200 / VIEW_STUDS, 0.5 - 0.6 * 352 / VIEW_STUDS)
	end
	local phases = {
		{ "static", function(_v, _f, _t) end },
		{ "turn / frame", function(v, f, _t) v.Pivot.Rotation = (f * 3) % 360 end },
		{ "pan / frame", function(v, f, _t) pan(v, f) end },
		{ "turn + pan / frame", function(v, f, _t) v.Pivot.Rotation = (f * 3) % 360; pan(v, f) end },
		{ "turn + pan @ 20 Hz", function(v, _f, t)
			local tick = math.floor(t * 20)
			if v.Tick ~= tick then
				v.Tick = tick
				v.Pivot.Rotation = (tick * 3) % 360
				pan(v, tick)
			end
		end },
	}
	local results: { [string]: { number } } = {}
	local function sample(key: string, step: (number, number) -> ())
		local frames, start = 0, os.clock()
		local list = results[key] or {}
		results[key] = list
		local conn = RunService.RenderStepped:Connect(function()
			frames += 1
			table.insert(list, Stats.RenderCPUFrameTime)
			step(frames, os.clock() - start)
		end)
		task.wait(PHASE_SECONDS)
		conn:Disconnect()
	end
	-- baseline: nothing shown
	gui.Enabled = true
	for _ = 1, REPEATS do
		sample("none shown", function() end)
		for _, kind in { "Frame", "Canvas" } do
			local v = variants[kind]
			v.Clip.Visible = true
			task.wait(0.15)
			for _, phase in phases do
				sample(kind .. " | " .. phase[1], function(f, t)
					phase[2](v, f, t)
				end)
			end
			v.Clip.Visible = false
		end
	end
	local function line(key: string)
		local list = results[key]
		table.insert(out, string.format("%-30s median render CPU %6.2f ms  (%d frames)", key, 1000 * median(table.clone(list)), #list))
	end
	line("none shown")
	for _, kind in { "Frame", "Canvas" } do
		for _, phase in phases do
			line(kind .. " | " .. phase[1])
		end
	end

	-- forced layout (CPU): set, then read one run's absolute rect
	for _, kind in { "Frame", "Canvas" } do
		local v = variants[kind]
		v.Clip.Visible = true
		local n = 150
		local t0 = os.clock()
		for i = 1, n do
			v.World.Position = UDim2.fromScale(0.5 - (0.4 + 0.0001 * i) * 200 / VIEW_STUDS, 0.5 - 0.6 * 352 / VIEW_STUDS)
			local _ = v.First.AbsolutePosition
		end
		local panMs = 1000 * (os.clock() - t0) / n
		t0 = os.clock()
		for i = 1, n do
			v.Pivot.Rotation = i % 360
			local _ = v.First.AbsoluteRotation
		end
		local turnMs = 1000 * (os.clock() - t0) / n
		-- only the canvas moves, nothing reads the runs (what a frame without queries does)
		t0 = os.clock()
		for i = 1, n do
			v.World.Position = UDim2.fromScale(0.5 - (0.4 + 0.0001 * i) * 200 / VIEW_STUDS, 0.5 - 0.6 * 352 / VIEW_STUDS)
			local _ = v.World.AbsolutePosition
		end
		local panSelfMs = 1000 * (os.clock() - t0) / n
		table.insert(out, string.format("%s layout (CPU, forced): pan %.3f ms (reading a run), %.3f ms (reading the layer), turn %.3f ms", kind, panMs, panSelfMs, turnMs))
		v.Clip.Visible = false
	end
end)
if screen ~= nil then
	(screen :: ScreenGui):Destroy()
end
if not ok then
	table.insert(out, "ERROR " .. tostring(err))
end
return table.concat(out, "\n")
