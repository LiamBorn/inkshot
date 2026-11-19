-- Edit-mode paired A/B bench (throwaway; runs in its own thread and POSTs bench/ab2.txt): render CPU per drawn frame
-- (Stats.RenderCPUFrameTime) of a circular CanvasGroup with 3000 run Frames, two builds shown one at a time:
--   Frame   the runs in a plain Frame (every change inside the MapClip redraws all 3000)
--   Canvas  the runs in a nested CanvasGroup (the round map's build)
-- and per build the changes still / marker / turn / pos (one change per drawn frame). Phases are interleaved over ROUNDS
-- rounds; each phase's cost is reported as the median over rounds of (its median - that round's "still" median), which
-- cancels the drift of a shared, busy Studio. The circle sits near the viewport's bottom so the map reaches off screen
-- (as the HUD's does). Builds a Sibling ScreenGui in StarterGui (Archivable = false) and destroys it at the end.
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local StarterGui = game:GetService("StarterGui")
local Http = game:GetService("HttpService")

local PHASE_SECONDS = 0.9
local ROUNDS = 5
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
		local builds = {}
		for index, kind in { "Frame", "Canvas" } do
			local clip = Instance.new("CanvasGroup")
			clip.Position = UDim2.fromOffset(60 + (index - 1) * 260, 396)
			clip.Size = UDim2.fromOffset(224.6, 224.6)
			clip.BackgroundColor3 = Color3.fromRGB(22, 28, 46)
			clip.Visible = false
			clip.Parent = screen
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.5, 0)
			corner.Parent = clip
			local heading = Instance.new("Frame")
			heading.AnchorPoint = Vector2.new(0.5, 0.5)
			heading.Position = UDim2.fromScale(0.5, 0.5)
			heading.Size = UDim2.fromScale(1, 1)
			heading.BackgroundTransparency = 1
			heading.Parent = clip
			local world: GuiObject = if kind == "Canvas" then Instance.new("CanvasGroup") else Instance.new("Frame")
			world.BackgroundTransparency = 1
			world.Size = UDim2.fromScale(1.39, 2.44)
			world.Position = UDim2.fromScale(0.5 - 0.6 * 1.39, 0.5 - 0.7 * 2.44)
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
			world.Parent = heading
			local dot = Instance.new("Frame")
			dot.AnchorPoint = Vector2.new(0.5, 0.5)
			dot.Size = UDim2.fromScale(0.04, 0.04)
			dot.Position = UDim2.fromScale(0.3, 0.5)
			dot.BackgroundColor3 = Color3.new(1, 1, 1)
			dot.ZIndex = 5
			dot.Parent = clip
			builds[kind] = { Clip = clip, Heading = heading, World = world, Dot = dot, Home = world.Position }
		end
		screen.Parent = StarterGui
		local changes: { [string]: (any, number) -> () } = {
			still = function(_b, _f) end,
			marker = function(b, f)
				b.Dot.Position = UDim2.fromScale(0.3 + 0.002 * (f % 60), 0.5)
			end,
			turn = function(b, f)
				b.Heading.Rotation = (f * 2) % 360
			end,
			pos = function(b, f)
				b.World.Position = b.Home + UDim2.fromScale(0.001 * (f % 60), 0.0007 * (f % 45))
			end,
		}
		local order = { "still", "marker", "turn", "pos" }
		local perRound: { [string]: { number } } = {}
		task.wait(0.3)
		for _ = 1, ROUNDS do
			for _, kind in { "Frame", "Canvas" } do
				local b = builds[kind]
				b.Clip.Visible = true
				task.wait(0.15)
				local medians: { [string]: number } = {}
				for _, change in order do
					local frame, samples = 0, {}
					local conn = RunService.RenderStepped:Connect(function()
						frame += 1
						if frame > 2 then
							table.insert(samples, Stats.RenderCPUFrameTime)
						end
						changes[change](b, frame)
					end)
					task.wait(PHASE_SECONDS)
					conn:Disconnect()
					b.Heading.Rotation = 0
					b.World.Position = b.Home
					medians[change] = median(samples)
				end
				for _, change in order do
					local key = kind .. " " .. change
					perRound[key] = perRound[key] or {}
					table.insert(perRound[key], medians[change] - medians.still)
				end
				local key = kind .. " still(abs)"
				perRound[key] = perRound[key] or {}
				table.insert(perRound[key], medians.still)
				b.Clip.Visible = false
			end
		end
		for _, kind in { "Frame", "Canvas" } do
			table.insert(out, string.format("%-6s still %.2f ms (median of round medians)", kind, 1000 * median(perRound[kind .. " still(abs)"])))
			for _, change in { "marker", "turn", "pos" } do
				local list = perRound[kind .. " " .. change]
				local parts = {}
				for _, v in list do
					table.insert(parts, string.format("%+.2f", 1000 * v))
				end
				table.insert(out, string.format("%-6s %-6s %+.2f ms over still (rounds: %s)", kind, change, 1000 * median(list), table.concat(parts, " ")))
			end
		end
	end)
	if gui ~= nil then
		(gui :: ScreenGui):Destroy()
	end
	if not ok then
		table.insert(out, "ERROR " .. tostring(err))
	end
	pcall(function()
		Http:PostAsync("http://127.0.0.1:8868/save?dir=bench&name=ab2.txt", table.concat(out, "\n"), Enum.HttpContentType.TextPlain)
	end)
end)
return "spawned ab2"
