-- Edit-mode preview of the Super Jump map's InkShot marker motion (mapview-motion stream, 2026-10-16).
-- Run in Studio (Edit) with a first line `local SCENE = "<name>"` prepended (execute_luau: GetAsync + loadstring).
-- It clones ServerStorage.Maps.TidewaterPlaza into Workspace (non-Archivable, "MvmPreviewMap"), points the edit camera
-- down the MapCamera fit (the original camera is saved on the preview folder), builds a real MapView (FreshRequire) in
-- a non-Archivable StarterGui folder beside a copy of the InkShot StageMapScreen (so the X lock works), and steps a
-- fixed clock from the open to the scene's moment. SCENE = "cleanup" removes everything and restores the camera.
-- Scenes: drop, idle, hover, combat, pick, refuse, xlock, close.
local SCENE = SCENE or "idle"
local StarterGui = game:GetService("StarterGui")
local FOLDER = "MvmPreview"

local function cleanup()
	local folder = StarterGui:FindFirstChild(FOLDER)
	local cam = workspace.CurrentCamera
	if folder ~= nil then
		local cf, fov = folder:GetAttribute("CameraCFrame"), folder:GetAttribute("CameraFov")
		if typeof(cf) == "CFrame" and type(fov) == "number" then
			cam.CFrame = cf
			cam.FieldOfView = fov
		end
		folder:Destroy()
	end
	local map = workspace:FindFirstChild("MvmPreviewMap")
	if map ~= nil then
		map:Destroy()
	end
end

if SCENE == "cleanup" then
	cleanup()
	return "cleaned"
end

local cam = workspace.CurrentCamera
local folder = StarterGui:FindFirstChild(FOLDER)
local savedCFrame, savedFov = cam.CFrame, cam.FieldOfView
if folder ~= nil then
	savedCFrame, savedFov = folder:GetAttribute("CameraCFrame") :: any, folder:GetAttribute("CameraFov") :: any
	folder:Destroy()
end
folder = Instance.new("Folder")
folder.Name = FOLDER
folder.Archivable = false
folder:SetAttribute("CameraCFrame", savedCFrame)
folder:SetAttribute("CameraFov", savedFov)
folder.Parent = StarterGui

local map = workspace:FindFirstChild("MvmPreviewMap")
if map == nil then
	map = game.ServerStorage.Maps.TidewaterPlaza:Clone()
	map.Name = "MvmPreviewMap"
	map.Archivable = false
	map.Parent = workspace
end

local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local req = F.new()
local MC = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController
local MapView = req:Require(MC.MapView)
local MapCamera = req:Require(MC.MapCamera)
local MapProjection = req:Require(MC.MapProjection)

-- the overhead camera, as MapController's fit would frame Tidewater (own base at the bottom)
local viewport = cam.ViewportSize
local stage = { MinX = -100, MaxX = 100, MinZ = -176, MaxZ = 176, FloorY = 0, RoofY = 20 }
local fit = MapCamera.fit(stage, Vector3.zAxis, viewport.X / viewport.Y)
local pose = MapCamera.pose(fit, 0, 0)
-- (the edit camera is left alone: a backgrounded Studio doesn't redraw the 3D view, so the stage is painted below)
local function project(world: Vector3): (number, number, boolean)
	return MapCamera.toScreen(pose, fit.Fov, viewport, world)
end
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { map }
local function ground(x: number, z: number): Vector3
	local hit = workspace:Raycast(Vector3.new(x, 300, z), Vector3.new(0, -600, 0), params)
	return if hit ~= nil then hit.Position else Vector3.new(x, 0, z)
end

-- a flat stand-in for the stage (Studio doesn't draw 3D while in the background): the sea, then each Geometry part's
-- top face through the same projection (bounding boxes; higher parts on top)
do
	local backdrop = Instance.new("ScreenGui")
	backdrop.Name = "MvmBackdrop"
	backdrop.IgnoreGuiInset = true
	backdrop.DisplayOrder = 1
	backdrop.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local sea = Instance.new("Frame")
	sea.Size = UDim2.fromScale(1, 1)
	sea.BackgroundColor3 = Color3.fromRGB(22, 70, 96)
	sea.BorderSizePixel = 0
	sea.Parent = backdrop
	local parts = {}
	for _, part in map:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 0.9 and part.Size.X < 400 and part.Size.Z < 400 and part.Size.Y < 60 then
			table.insert(parts, part)
		end
	end
	table.sort(parts, function(a, b)
		return a.Position.Y + a.Size.Y / 2 < b.Position.Y + b.Size.Y / 2
	end)
	for order, part in parts do
		local half = part.Size / 2
		local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
		local seen = false
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local corner = part.CFrame:PointToWorldSpace(Vector3.new(sx * half.X, half.Y, sz * half.Z))
				local x, y, front = MapCamera.toScreen(pose, fit.Fov, viewport, corner)
				if front then
					seen = true
					minX, minY, maxX, maxY = math.min(minX, x), math.min(minY, y), math.max(maxX, x), math.max(maxY, y)
				end
			end
		end
		if seen then
			local face = Instance.new("Frame")
			face.Position = UDim2.fromOffset(minX, minY)
			face.Size = UDim2.fromOffset(math.max(1, maxX - minX), math.max(1, maxY - minY))
			face.BackgroundColor3 = part.Color
			face.BorderSizePixel = 0
			face.ZIndex = 2 + order
			face.Parent = backdrop
			local edge = Instance.new("UIStroke")
			edge.Color = part.Color:Lerp(Color3.new(0, 0, 0), 0.25)
			edge.Thickness = 1
			edge.Parent = face
		end
	end
	backdrop.Parent = folder
end

-- the InkShot template beside the map gui (title, X, version), its examples hidden like the binder does (the live
-- StarterGui.UI.StageMapScreen once the coordinator swapped it in; else the draft)
local template = game.StarterGui.UI:FindFirstChild("StageMapScreen")
if template == nil or template:FindFirstChild("Close", true) == nil then
	template = game.StarterGui.UI.Drafts:FindFirstChild("StageMapScreen_InkShot")
end
local marker1: GuiObject? = nil
if template ~= nil then
	local screen = template:Clone()
	screen.Name = "StageMapScreen"
	screen.DisplayOrder = 23
	screen.Enabled = true
	for _, d in screen:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	local inner = screen:FindFirstChild("Screen")
	if inner ~= nil then
		for _, name in { "Marker1", "Marker2", "Marker3", "Weapons", "SuperJumpBar" } do
			local part = inner:FindFirstChild(name)
			if part ~= nil and part:IsA("GuiObject") then
				part.Visible = false
			end
		end
		local title = inner:FindFirstChild("MapName")
		local text = if title ~= nil then title:FindFirstChild("Text", true) else nil
		if text ~= nil and text:IsA("TextLabel") then
			text.Text = "Tidewater Plaza"
		end
		local shadow = if title ~= nil then title:FindFirstChild("Shadow", true) else nil
		if shadow ~= nil and shadow:IsA("TextLabel") then
			shadow.Text = "Tidewater Plaza"
		end
		local description = inner:FindFirstChild("Description")
		if description ~= nil and description:IsA("TextLabel") then
			description.Text = if SCENE == "refuse" then "Team Deathmatch" else "Team Deathmatch"
		end
	end
	screen.Parent = folder
	marker1 = template:FindFirstChild("Marker1", true) :: GuiObject?
end
if marker1 == nil then
	marker1 = game.StarterGui.UI.StageMapScreen:FindFirstChild("Marker1", true) :: GuiObject?
end

local view = MapView.new(folder, function(_index: number) end)
view:SetDiorama(marker1)

local INK = Color3.fromRGB(47, 107, 240)
local function pin(index: number, kind: string, label: string, status: string?, inCombat: boolean?): any
	return {
		Index = index,
		Kind = kind,
		CombatantId = if kind == "Combatant" then index * 10 else nil,
		Label = label,
		Alive = status == nil or status == "" or status == "↑",
		Jumping = status == "↑",
		Status = status or "",
		Valid = status == nil or status == "",
		InCombat = inCombat,
	}
end
local splatted = SCENE == "refuse"
local pins = {
	pin(1, "Combatant", "theRealSanti"),
	pin(2, "Combatant", "cosmicfox", if splatted then "4" else nil),
	pin(3, "Combatant", "wild_spark", nil, true),
	pin(4, "Combatant", "rainBanana16"),
	pin(0, "Spawn", "BASE"),
}
local world = {
	[1] = ground(45, 10),
	[2] = ground(-10, -95),
	[3] = ground(-55, 5),
	[4] = ground(-40, -150),
	[0] = ground(-5, 150),
}
local frame: any = {
	K = 0,
	Viewport = viewport,
	Projection = MapProjection.new({ MinX = -100, MaxX = 100, MinZ = -176, MaxZ = 176 }, Vector3.zAxis, 1),
	Pins = pins,
	PinWorld = world,
	SelfWorld = ground(30, 120),
	SelfFacing = Vector3.new(-0.3, 0, -1).Unit,
	Hover = nil,
	Cursor = Vector2.new(viewport.X * 0.72, viewport.Y * 0.62),
	ShowArc = false,
	TeamColor = INK,
	Marks = {},
	Pads = {},
	Title = "",
	Hint = "",
	ShowHeader = false,
	Planning = false,
	PlannedIndex = nil,
	ServerNow = 0,
	Project = project,
	PinAvatar = {},
	KeyText = { [0] = "0", [1] = "1", [2] = "2", [3] = "3", [4] = "4" },
	Clock = 0,
}

-- the well of pin `index` on the screen (its foot up the grab lift), and the X's centre
local function wellOf(index: number): Vector2
	local x, y = view:GetPinScreen(index)
	return Vector2.new(x, y - (view:GetGrabLift() or 0))
end
local function closeCentre(): Vector2?
	local screen = folder:FindFirstChild("StageMapScreen")
	local close = if screen ~= nil then screen:FindFirstChild("Close", true) else nil
	if close == nil or not close:IsA("GuiObject") then
		return nil
	end
	local gui = folder:FindFirstChild("InkTacticalMap") :: ScreenGui
	local overlay = gui:FindFirstChild("Overlay") :: GuiObject
	return close.AbsolutePosition + close.AbsoluteSize / 2 - overlay.AbsolutePosition
end

local STEP = 1 / 60
local clock = 0
local function run(to: number, before: ((number) -> ())?)
	while clock < to - 1e-9 do
		clock = math.min(to, clock + STEP)
		if before ~= nil then
			before(clock)
		end
		frame.Clock = clock
		view:Update(frame)
	end
end
local function opening(c: number)
	frame.K = math.clamp(c / 0.42, 0, 1)
end
-- the pointer glides to `goal` over the last `time` seconds before `at` (the streak shows while it moves)
local function glide(from: Vector2, goal: Vector2, startAt: number, time: number): (number) -> ()
	return function(c: number)
		opening(c)
		local u = math.clamp((c - startAt) / time, 0, 1)
		u = 1 - (1 - u) ^ 3
		frame.Cursor = from:Lerp(goal, u)
	end
end

local note = ""
if SCENE == "drop" then
	run(0.5, opening)
elseif SCENE == "idle" then
	run(1.9, opening)
	local start = frame.Cursor
	run(2.0, glide(start, start + Vector2.new(-viewport.X * 0.12, viewport.Y * 0.05), 1.9, 0.12))
elseif SCENE == "hover" or SCENE == "combat" then
	local index = if SCENE == "hover" then 1 else 3
	run(1.8, opening)
	frame.Hover = index
	frame.ShowArc = true
	local start = frame.Cursor
	run(2.4, glide(start, wellOf(index) + Vector2.new(6, 4), 1.8, 0.25))
elseif SCENE == "pick" then
	run(1.8, opening)
	frame.Hover = 1
	frame.ShowArc = true
	local start = frame.Cursor
	run(2.3, glide(start, wellOf(1) + Vector2.new(6, 4), 1.8, 0.25))
	view:Flash(1, true)
	for _, p in pins do
		p.Valid = false
	end
	frame.ShowArc = false
	run(2.3 + 0.42)
elseif SCENE == "refuse" then
	run(1.8, opening)
	frame.Hover = 2
	local start = frame.Cursor
	run(2.3, glide(start, wellOf(2) + Vector2.new(6, 4), 1.8, 0.25))
	view:Flash(2, false)
	run(2.3 + 0.1)
elseif SCENE == "xlock" then
	run(1.8, opening)
	local centre = closeCentre()
	note = if centre ~= nil then ("X at " .. tostring(centre)) else "no X"
	local start = frame.Cursor
	run(2.4, glide(start, (centre or start) + Vector2.new(-10, 8), 1.8, 0.3))
elseif SCENE == "close" then
	run(2.0, opening)
	run(2.0 + 0.11, function(c: number)
		frame.K = math.clamp(1 - (c - 2.0) / 0.34, 0, 1)
	end)
end

local gui = folder:FindFirstChild("InkTacticalMap") :: ScreenGui
local overlay = gui:FindFirstChild("Overlay") :: Instance
local parts = {}
for _, name in { "Marker1", "Marker2", "Marker3", "Marker4", "MarkerBase", "MarkerYou" } do
	local group = overlay:FindFirstChild(name) :: CanvasGroup?
	if group ~= nil then
		local scale = group:FindFirstChildOfClass("UIScale") :: UIScale
		table.insert(parts, string.format("%s y=%d a=%.2f s=%.2f", name, group.Position.Y.Offset, 1 - group.GroupTransparency, scale.Scale))
	end
end
local look = pose.Position + pose.LookVector * 700
return string.format("%s t=%.2f vp=%s %s\ncamera %s look %s\n%s", SCENE, clock, tostring(viewport), note, tostring(pose.Position), tostring(look), table.concat(parts, "\n"))
