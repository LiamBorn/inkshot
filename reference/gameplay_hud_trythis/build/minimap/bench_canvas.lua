-- Edit-mode bench (throwaway): what a heading-up round minimap costs when its paint layer (3000 run Frames, like
-- TurfRaster's "Runs" view at its MAX_RUNS cap) turns inside a circular CanvasGroup. Builds a Sibling ScreenGui in
-- StarterGui (Archivable = false), samples Stats.RenderCPUFrameTime / frame gaps per phase, destroys everything.
-- Returns one line per phase. Studio must be drawing (Edit renders ~13 fps; RenderStepped fires per drawn frame).
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local StarterGui = game:GetService("StarterGui")

local PHASE_SECONDS = 2.5
local RUN_COLUMNS, RUN_ROWS, MAX_RUNS = 67, 118, 3000 -- TidewaterPlaza: 200 x 352 px, run step 3
local CIRCLE = 224.6
local VIEW_STUDS = 144 -- the visible diameter (radius 72 studs)

local out = {}
local gui: ScreenGui? = nil
local ok, err = pcall(function()
	local old = StarterGui:FindFirstChild("MinimapBench_tmp")
	if old then
		old:Destroy()
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = "MinimapBench_tmp"
	screen.Archivable = false
	screen.IgnoreGuiInset = true
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.DisplayOrder = 60
	screen.Enabled = false
	gui = screen
	local clip = Instance.new("CanvasGroup")
	clip.Name = "MapClip"
	clip.AnchorPoint = Vector2.new(0.5, 0.5)
	clip.Position = UDim2.fromOffset(200, 300)
	clip.Size = UDim2.fromOffset(CIRCLE, CIRCLE)
	clip.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
	clip.Parent = screen
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = clip
	local root = Instance.new("Frame")
	root.Name = "InkMinimap"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = clip
	local pivot = Instance.new("Frame")
	pivot.Name = "Pivot"
	pivot.BackgroundTransparency = 1
	pivot.AnchorPoint = Vector2.new(0.5, 0.5)
	pivot.Position = UDim2.fromScale(0.5, 0.5)
	pivot.Size = UDim2.fromScale(1, 1)
	pivot.Parent = root
	local world = Instance.new("Frame")
	world.Name = "World"
	world.BackgroundTransparency = 1
	world.Size = UDim2.fromScale(200 / VIEW_STUDS, 352 / VIEW_STUDS)
	world.Position = UDim2.fromScale(0.5 - 0.4 * 200 / VIEW_STUDS, 0.5 - 0.6 * 352 / VIEW_STUDS)
	world.Parent = pivot
	local turf = Instance.new("Frame")
	turf.Name = "MinimapTurf"
	turf.BackgroundTransparency = 1
	turf.Size = UDim2.fromScale(1, 1)
	turf.ZIndex = 2
	local palette = {
		Color3.fromRGB(232, 226, 214), Color3.fromRGB(205, 200, 190), Color3.fromRGB(150, 146, 140),
		Color3.fromRGB(253, 58, 228), Color3.fromRGB(162, 240, 12), Color3.fromRGB(22, 28, 46),
	}
	local rng = Random.new(7)
	local runs = 0
	local perRow = math.ceil(MAX_RUNS / RUN_ROWS)
	for row = 0, RUN_ROWS - 1 do
		local column = 0
		for i = 1, perRow do
			if column >= RUN_COLUMNS or runs >= MAX_RUNS then
				break
			end
			local left = RUN_COLUMNS - column
			local length = if i == perRow then left else math.max(1, math.min(left, rng:NextInteger(1, 5)))
			local run = Instance.new("Frame")
			run.Name = "Run"
			run.BorderSizePixel = 0
			run.ZIndex = 2
			run.Position = UDim2.fromScale(column / RUN_COLUMNS, row / RUN_ROWS)
			run.Size = UDim2.new(length / RUN_COLUMNS, 1, 1 / RUN_ROWS, 1)
			run.BackgroundColor3 = palette[rng:NextInteger(1, #palette)]
			run.Parent = turf
			runs += 1
			column += length
		end
	end
	turf.Parent = world
	-- one marker inside the group (a teammate dot)
	local dot = Instance.new("Frame")
	dot.Name = "Dot"
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Size = UDim2.fromScale(7.5 / CIRCLE, 7.5 / CIRCLE)
	dot.Position = UDim2.fromScale(0.3, 0.4)
	dot.BackgroundColor3 = Color3.fromRGB(253, 58, 228)
	dot.ZIndex = 5
	dot.Parent = root
	screen.Parent = StarterGui
	table.insert(out, string.format("built %d runs (%d x %d grid), circle %.1f px, view %d studs", runs, RUN_COLUMNS, RUN_ROWS, CIRCLE, VIEW_STUDS))

	local function sample(label: string, step: ((frame: number, now: number) -> ())?)
		local frames, cpu, gaps = 0, 0, 0
		local last = os.clock()
		local start = last
		local conn = RunService.RenderStepped:Connect(function()
			local now = os.clock()
			frames += 1
			gaps += now - last
			last = now
			cpu += Stats.RenderCPUFrameTime
			if step ~= nil then
				step(frames, now - start)
			end
		end)
		task.wait(PHASE_SECONDS)
		conn:Disconnect()
		table.insert(out, string.format("%-34s frames %3d  fps %5.1f  render CPU %6.2f ms/frame", label, frames,
			frames / math.max(1e-6, os.clock() - start), 1000 * cpu / math.max(1, frames)))
	end

	sample("A hidden (Enabled = false)", nil)
	screen.Enabled = true
	task.wait(0.3)
	sample("B shown, static", nil)
	sample("C turning every drawn frame", function(frame)
		pivot.Rotation = (frame * 3) % 360
	end)
	sample("D panning every drawn frame", function(frame)
		world.Position = UDim2.fromScale(0.5 - (0.4 + 0.002 * (frame % 50)) * 200 / VIEW_STUDS, 0.5 - 0.6 * 352 / VIEW_STUDS)
	end)
	sample("E turning + panning every frame", function(frame)
		pivot.Rotation = (frame * 3) % 360
		world.Position = UDim2.fromScale(0.5 - (0.4 + 0.002 * (frame % 50)) * 200 / VIEW_STUDS, 0.5 - 0.6 * 352 / VIEW_STUDS)
	end)
	sample("F only a dot moving (paint still)", function(frame)
		dot.Position = UDim2.fromScale(0.3 + 0.004 * (frame % 40), 0.4)
	end)
	local lastTurn = -1
	sample("G turning at 20 Hz", function(_frame, t)
		local tick = math.floor(t * 20)
		if tick ~= lastTurn then
			lastTurn = tick
			pivot.Rotation = (tick * 3) % 360
		end
	end)

	-- CPU-side layout cost: set the pan, then read one run's AbsolutePosition (forces the layout of the subtree)
	local sampleRun = turf:FindFirstChild("Run") :: Frame
	local n = 200
	local t0 = os.clock()
	for i = 1, n do
		world.Position = UDim2.fromScale(0.5 - (0.4 + 0.0001 * i) * 200 / VIEW_STUDS, 0.5 - 0.6 * 352 / VIEW_STUDS)
		local _ = sampleRun.AbsolutePosition
	end
	local panLayout = (os.clock() - t0) / n
	t0 = os.clock()
	for i = 1, n do
		pivot.Rotation = i % 360
		local _ = sampleRun.AbsoluteRotation
	end
	local turnLayout = (os.clock() - t0) / n
	table.insert(out, string.format("layout (CPU, forced): pan %.3f ms, turn %.3f ms per change", 1000 * panLayout, 1000 * turnLayout))
end)
if gui ~= nil then
	(gui :: ScreenGui):Destroy()
end
if not ok then
	table.insert(out, "ERROR " .. tostring(err))
end
return table.concat(out, "\n")
