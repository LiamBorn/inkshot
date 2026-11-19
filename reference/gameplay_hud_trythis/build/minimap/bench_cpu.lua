-- Edit-mode CPU micro-bench (throwaway): the real round MinimapView over a 3000-run turf view, 200 Updates (turning 90
-- deg/s + walking 16 studs/s, 9 dots) timed in three placements: detached (no DataModel: pure Lua + property writes),
-- parented in a disabled ScreenGui in StarterGui, and in an enabled one (Studio's Edit bookkeeping on every write).
-- Also the old card mode. (Re-run 2026-10-19 on the shipped build: nested-CanvasGroup World panned by Position.)
local Http = game:GetService("HttpService")
local StarterGui = game:GetService("StarterGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local out = {}
local cleanups: { () -> () } = {}
task.spawn(function()
local ok, err = pcall(function()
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
	local PINK, LIME = Color3.fromHex("fd3ae4"), Color3.fromHex("a2f00c")
	local projection = MapProjection.new({ MinX = -100, MaxX = 100, MinZ = -176, MaxZ = 176 }, -Vector3.zAxis, 1)

	-- a stand-in for TurfRaster's run view: 3000 Frames on its 67 x 118 grid
	local function runView(): Frame
		local view = Instance.new("Frame")
		view.Name = "MinimapTurf"
		view.BackgroundTransparency = 1
		view.Size = UDim2.fromScale(1, 1)
		local rng = Random.new(3)
		local row, column, runs = 0, 0, 0
		while runs < 3000 and row < 118 do
			local length = math.max(1, math.min(67 - column, rng:NextInteger(1, 3)))
			local run = Instance.new("Frame")
			run.Name = "Run"
			run.BorderSizePixel = 0
			run.Position = UDim2.fromScale(column / 67, row / 118)
			run.Size = UDim2.new(length / 67, 1, 1 / 118, 1)
			run.BackgroundColor3 = if rng:NextNumber() < 0.5 then PINK else LIME
			run.Parent = view
			runs += 1
			column += length
			if column >= 67 then
				column = 0
				row += 1
			end
		end
		return view
	end

	local function frameAt(now: number): any
		local yaw = math.rad(now * 90)
		local me = Vector3.new(14 + math.sin(now) * 16, 0, 70 - now * 8)
		local dots = {}
		for i = 1, 9 do
			local a = i * 0.7 + now * 0.4
			table.insert(dots, { Id = i, Position = me + Vector3.new(math.cos(a) * (20 + i * 6), 0, math.sin(a) * (20 + i * 6)), Color = if i % 2 == 0 then PINK else LIME, Ally = i % 2 == 0 })
		end
		local look = Vector3.new(math.sin(yaw), 0, -math.cos(yaw))
		return { Projection = projection, SelfWorld = me, SelfFacing = look, TeamColor = PINK, Dots = dots, Pads = {}, Marks = {},
			ServerNow = 1000 + now, Flags = {}, CameraLook = look, Now = now }
	end

	local function build(style: string?): (any, Frame, Frame)
		local card = Instance.new("Frame")
		card.Name = "Minimap"
		card.Size = UDim2.fromOffset(224.6, 224.6)
		if style ~= nil then
			card:SetAttribute("MapStyle", style)
		end
		local clip = Instance.new("CanvasGroup")
		clip.Name = "MapClip"
		clip.Size = UDim2.fromScale(1, 1)
		clip.Parent = card
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = clip
		local view = MinimapView.new()
		view.Root.Parent = clip
		local content = runView()
		view:SetRaster(content)
		table.insert(cleanups, function()
			view:Destroy()
			card:Destroy()
		end)
		return view, card, content
	end

	local function timeUpdates(view: any, n: number, from: number): (number, number)
		view:Update(frameAt(from))
		local samples = {}
		for i = 1, n do
			local f = frameAt(from + i / 60)
			local a = os.clock()
			view:Update(f)
			table.insert(samples, os.clock() - a)
		end
		table.sort(samples)
		local total = 0
		for _, s in samples do
			total += s
		end
		return 1000 * total / n, 1000 * samples[math.ceil(n * 0.95)]
	end

	local N = 200
	-- 1) detached
	local view, card = build("Round")
	local avg, p95 = timeUpdates(view, N, 0)
	table.insert(out, string.format("round, detached:                  Update %.3f ms avg, %.3f p95", avg, p95))
	-- 2) parented, disabled
	local gui = Instance.new("ScreenGui")
	gui.Name = "MinimapBench_tmp"
	gui.Archivable = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = StarterGui
	table.insert(cleanups, function()
		gui:Destroy()
	end)
	card.Parent = gui
	avg, p95 = timeUpdates(view, N, 10)
	table.insert(out, string.format("round, in StarterGui, disabled:   Update %.3f ms avg, %.3f p95", avg, p95))
	-- 3) enabled
	gui.Enabled = true
	avg, p95 = timeUpdates(view, N, 20)
	table.insert(out, string.format("round, in StarterGui, enabled:    Update %.3f ms avg, %.3f p95", avg, p95))
	-- north-up, detached copy
	local viewN, cardN = build("Round")
	cardN:SetAttribute("MapTurn", false)
	avg, p95 = timeUpdates(viewN, N, 0)
	table.insert(out, string.format("north-up, detached:               Update %.3f ms avg, %.3f p95", avg, p95))
	-- card mode, detached
	local viewC = build(nil)
	avg, p95 = timeUpdates(viewC, N, 0)
	table.insert(out, string.format("card mode, detached:              Update %.3f ms avg, %.3f p95", avg, p95))
	-- the step alone (between updates), detached
	local viewS = build("Round")
	viewS:Update(frameAt(0))
	local a = os.clock()
	for i = 1, N do
		viewS:Step(i / 60)
	end
	table.insert(out, string.format("round Step alone, detached:       %.3f ms avg", 1000 * (os.clock() - a) / N))
end)
for i = #cleanups, 1, -1 do
	pcall(cleanups[i])
end
if not ok then
	table.insert(out, "ERROR " .. tostring(err))
end
pcall(function()
	Http:PostAsync("http://127.0.0.1:8868/save?dir=bench&name=cpu.txt", table.concat(out, "\n"), Enum.HttpContentType.TextPlain)
end)
end)
return "spawned cpu"
