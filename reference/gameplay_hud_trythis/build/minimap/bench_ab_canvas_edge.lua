-- Edit-mode A/B bench, nested-CanvasGroup variant (throwaway): what each kind of per-frame change costs the RENDER of a circular CanvasGroup holding
-- 3000 run Frames, measured with Stats.RenderCPUFrameTime over drawn frames, phases interleaved and repeated:
--   still   nothing changes (the CanvasGroup's cached texture is reused)
--   marker  one small marker moves (the whole group redraws, no run moves)
--   turn    the heading frame turns (rotation only)
--   pairs   the rotation-pair pan moves the map (rotations only)
--   pos     the map's World frame moves by Position (the classic pan)
-- One drawn frame = one change. Builds a Sibling ScreenGui in StarterGui (Archivable = false), destroys it at the end.
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local StarterGui = game:GetService("StarterGui")

local BENCH_NAME = "ab_canvas_edge.txt"
local PHASE_SECONDS = 1.1
local ROUNDS = 3
local PIVOT = 20
local out = {}
local gui: ScreenGui? = nil

local function median(list: { number }): number
	if #list == 0 then
		return 0
	end
	local copy = table.clone(list)
	table.sort(copy)
	return copy[math.ceil(#copy / 2)]
end

task.spawn(function()
local ok, err = pcall(function()
	local old = StarterGui:FindFirstChild("MinimapBench_tmp")
	if old ~= nil then
		old:Destroy()
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = "MinimapBench_tmp"
	screen.Archivable = false
	screen.IgnoreGuiInset = true
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.DisplayOrder = 60
	gui = screen
	local clip = Instance.new("CanvasGroup")
	clip.Position = UDim2.fromOffset(100, 396) -- near the viewport bottom: the World reaches off screen
	clip.Size = UDim2.fromOffset(224.6, 224.6)
	clip.BackgroundColor3 = Color3.fromRGB(22, 28, 46)
	clip.Parent = screen
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = clip
	local function chain(parent: Instance, name: string, x: number, y: number): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(x, y)
		f.Size = UDim2.fromScale(1, 1)
		f.BackgroundTransparency = 1
		f.Parent = parent
		return f
	end
	local heading = chain(clip, "Heading", 0.5, 0.5)
	local a1 = chain(heading, "A1", 0.5, 0.5)
	local b1 = chain(a1, "B1", 0.5 + PIVOT, 0.5)
	local a2 = chain(b1, "A2", 0.5 - PIVOT, 0.5)
	local b2 = chain(a2, "B2", 0.5, 0.5 + PIVOT)
	local world = Instance.new("CanvasGroup") -- variant: the runs in a nested CanvasGroup
	world.Name = "World"
	world.BackgroundTransparency = 1
	world.Size = UDim2.fromScale(1.39, 2.44)
	world.Position = UDim2.fromScale(0.5 - 0.695, 0.5 - 1.22 - PIVOT)
	local rng = Random.new(3)
	local row, column, runs = 0, 0, 0
	while runs < 3000 and row < 118 do
		local length = math.max(1, math.min(67 - column, rng:NextInteger(1, 3)))
		local run = Instance.new("Frame")
		run.BorderSizePixel = 0
		run.Position = UDim2.fromScale(column / 67, row / 118)
		run.Size = UDim2.new(length / 67, 1, 1 / 118, 1)
		run.BackgroundColor3 = Color3.fromHSV(rng:NextNumber(), 0.5, 0.9)
		run.Parent = world
		runs += 1
		column += length
		if column >= 67 then
			column = 0
			row += 1
		end
	end
	world.Parent = b2
	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Size = UDim2.fromScale(0.04, 0.04)
	dot.Position = UDim2.fromScale(0.3, 0.5)
	dot.BackgroundColor3 = Color3.new(1, 1, 1)
	dot.ZIndex = 5
	dot.Parent = clip
	screen.Parent = StarterGui
	local home = world.Position

	local steps: { [string]: (number) -> () } = {
		still = function(_f) end,
		marker = function(f)
			dot.Position = UDim2.fromScale(0.3 + 0.002 * (f % 60), 0.5)
		end,
		turn = function(f)
			heading.Rotation = (f * 2) % 360
		end,
		pairs = function(f)
			local t = math.rad(0.01 * (f % 60))
			a1.Rotation, b1.Rotation = math.deg(t), -math.deg(t)
			a2.Rotation, b2.Rotation = -math.deg(t), math.deg(t)
		end,
		pos = function(f)
			world.Position = home + UDim2.fromScale(0.001 * (f % 60), 0)
		end,
	}
	local order = { "still", "marker", "turn", "pairs", "pos" }
	local samples: { [string]: { number } } = {}
	local gaps: { [string]: { number } } = {}
	for _, name in order do
		samples[name], gaps[name] = {}, {}
	end
	task.wait(0.3)
	for _ = 1, ROUNDS do
		for _, name in order do
			local step = steps[name]
			local frame = 0
			local last = os.clock()
			local conn = RunService.RenderStepped:Connect(function()
				frame += 1
				local now = os.clock()
				if frame > 2 then -- skip the switch-over frames
					table.insert(samples[name], Stats.RenderCPUFrameTime)
					table.insert(gaps[name], now - last)
				end
				last = now
				step(frame)
			end)
			task.wait(PHASE_SECONDS)
			conn:Disconnect()
			-- back to the layout of "still"
			heading.Rotation = 0
			a1.Rotation, b1.Rotation, a2.Rotation, b2.Rotation = 0, 0, 0, 0
			world.Position = home
		end
	end
	for _, name in order do
		table.insert(out, string.format("%-7s render CPU median %6.2f ms   frame gap median %6.1f ms   (%d frames)", name,
			1000 * median(samples[name]), 1000 * median(gaps[name]), #samples[name]))
	end
end)
if gui ~= nil then
	(gui :: ScreenGui):Destroy()
end
if not ok then
	table.insert(out, "ERROR " .. tostring(err))
end
local Http = game:GetService("HttpService")
pcall(function()
	Http:PostAsync("http://127.0.0.1:8868/save?dir=bench&name=" .. Http:UrlEncode(BENCH_NAME), table.concat(out, "\n"), Enum.HttpContentType.TextPlain)
end)
end)
return "spawned " .. BENCH_NAME
