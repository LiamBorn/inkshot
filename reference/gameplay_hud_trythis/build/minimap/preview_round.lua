-- Edit-mode visual check (throwaway): the round minimap (code/MinimapView.lua from the build server, run with `script` =
-- the live MinimapView so its requires resolve) on two round cards in a Sibling ScreenGui in StarterGui (Archivable =
-- false): 2x and 1x of the 224.6 px circle, over the REAL TidewaterPlaza turf raster (a detached clone of the map, a real
-- TurfGrid with ink splats, TurfRaster "Runs" view). STATE = Heading | Events | NorthUp | Off (Off only destroys).
-- Never touches StarterGui.UI; the caller destroys the preview right after its capture (run with STATE = Off).
local STATE = "__STATE__"
local Http = game:GetService("HttpService")
local StarterGui = game:GetService("StarterGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local old = StarterGui:FindFirstChild("MinimapPreview_tmp")
if old ~= nil then
	old:Destroy()
end
if STATE == "Off" then
	return "preview destroyed"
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

local PINK = Color3.fromHex("fd3ae4")
local LIME = Color3.fromHex("a2f00c")

-- the real map, detached
local map = game.ServerStorage.Maps.TidewaterPlaza:Clone()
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
-- ink: pink near team 1's half, lime near team 2's, a few in the middle
local rng = Random.new(19)
local seq = 0
local function splat(owner: number, x: number, z: number, radius: number)
	seq += 1
	local ok = pcall(function()
		grid:ApplyRecord(PaintCodec.QuantizeSpec({ Position = Vector3.new(x, 40, z), Radius = radius, Normal = Vector3.yAxis }, owner, 1000 + seq, owner, 1700000000 + seq))
	end)
	return ok
end
-- the paint lands on the surface below a point: probe the map's floor height with a ray against the clone's parts
local function floorY(x: number, z: number): number?
	local best: number? = nil
	for _, part in parts do
		local p, s = part.Position, part.Size
		if math.abs(x - p.X) <= s.X / 2 and math.abs(z - p.Z) <= s.Z / 2 then
			local top = p.Y + s.Y / 2
			if best == nil or top > best then
				best = top
			end
		end
	end
	return best
end
local painted = 0
for _ = 1, 260 do
	local x = rng:NextNumber(bounds.MinX, bounds.MaxX)
	local z = rng:NextNumber(bounds.MinZ, bounds.MaxZ)
	local y = floorY(x, z)
	if y ~= nil then
		local towardOne = if ownPad then (Vector2.new(x, z) - Vector2.new(ownPad.Position.X, ownPad.Position.Z)).Magnitude else 999
		local owner = if rng:NextNumber() < math.clamp(1.1 - towardOne / 300, 0.15, 0.85) then 1 else 2
		seq += 1
		local ok = pcall(function()
			grid:ApplyRecord(PaintCodec.QuantizeSpec({ Position = Vector3.new(x, y + 0.5, z), Radius = rng:NextNumber(4, 9), Normal = Vector3.yAxis }, owner, 1000 + seq, owner, 1700000000 + seq))
		end)
		if ok then
			painted += 1
		end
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

-- the preview gui: a dark backdrop and two round cards (2x and 1x)
local gui = Instance.new("ScreenGui")
gui.Name = "MinimapPreview_tmp"
gui.Archivable = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 60
local backdrop = Instance.new("Frame")
backdrop.Size = UDim2.fromOffset(820, 560)
backdrop.Position = UDim2.fromOffset(10, 10)
backdrop.BackgroundColor3 = Color3.fromRGB(58, 64, 74)
backdrop.BorderSizePixel = 0
backdrop.Parent = gui
local views = {}
local cards = {}
for index, scale in { 2, 1 } do
	local size = 224.6 * scale
	local card = Instance.new("Frame")
	card.Name = "Minimap"
	card.BackgroundTransparency = 1
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromOffset(if index == 1 then 270 else 650, 290)
	card.Size = UDim2.fromOffset(size, size)
	card:SetAttribute("MapStyle", "Round")
	if STATE == "NorthUp" then
		card:SetAttribute("MapTurn", false)
	end
	card.Parent = backdrop
	local outline = Instance.new("Frame")
	outline.Name = "Outline"
	outline.AnchorPoint = Vector2.new(0.5, 0.5)
	outline.Position = UDim2.fromScale(0.5, 0.5)
	outline.Size = UDim2.fromScale(232.3 / 224.6, 232.3 / 224.6)
	outline.BackgroundColor3 = Color3.fromHex("0A0712")
	outline.Parent = card
	local oc = Instance.new("UICorner")
	oc.CornerRadius = UDim.new(0.5, 0)
	oc.Parent = outline
	local screen = Instance.new("Frame")
	screen.Name = "MapScreen"
	screen.BackgroundTransparency = 1
	screen.AnchorPoint = Vector2.new(0.5, 0.5)
	screen.Position = UDim2.fromScale(0.5, 0.5)
	screen.Size = UDim2.fromScale(1, 1)
	screen.ZIndex = 2
	screen.Parent = card
	local clip = Instance.new("CanvasGroup")
	clip.Name = "MapClip"
	clip.AnchorPoint = Vector2.new(0.5, 0.5)
	clip.Position = UDim2.fromScale(0.5, 0.5)
	clip.Size = UDim2.fromScale(1, 1)
	clip.BackgroundColor3 = Color3.fromRGB(22, 28, 46)
	clip.Parent = screen
	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(0.5, 0)
	cc.Parent = clip
	local view = MinimapView.new()
	view.Root.AnchorPoint = Vector2.new(0.5, 0.5)
	view.Root.Position = UDim2.fromScale(0.5, 0.5)
	view.Root.Parent = clip
	view:SetRaster(raster:CreateView("Preview" .. index))
	table.insert(views, view)
	table.insert(cards, card)
end
gui.Parent = StarterGui

-- the scene (TidewaterPlaza: X -100..100, Z -176..176; team 1's pad at the bottom)
local me = Vector3.new(14, 0, 70)
local yaw = math.rad(35) -- the camera's facing, 35 degrees off the map's up
local look = Vector3.new(math.sin(yaw), 0, -math.cos(yaw))
if projection.Down.Z < 0 then
	look = Vector3.new(-look.X, 0, -look.Z)
end
local function dots(phase: number): { any }
	local list = {
		{ Id = 2, Position = me + Vector3.new(-22, 0, -30), Color = PINK, Ally = true },
		{ Id = 4, Position = me + Vector3.new(30, 0, 18), Color = PINK, Ally = true },
		{ Id = 6, Position = me + Vector3.new(-60, 0, -150), Color = PINK, Ally = true }, -- off the circle: on the rim
		{ Id = 3, Position = me + Vector3.new(18, 0, -42), Color = LIME, Ally = false },
		{ Id = 9, Position = me + Vector3.new(-5, 0, -200), Color = LIME, Ally = false }, -- beyond the rim: hidden
	}
	if phase >= 1 then
		table.remove(list, 1) -- 2 splatted (X)
		table.insert(list, { Id = 5, Position = me + Vector3.new(-34, 0, 4), Color = LIME, Ally = false }) -- surfaced
		table.insert(list, { Id = 8, Position = me + Vector3.new(8, 0, 36), Color = PINK, Ally = true }) -- back from a respawn
	end
	return list
end
local function flags(phase: number): { any }
	return {
		{ Id = "Flag1", TeamId = 1, Position = me + Vector3.new(26, 0, 46), Status = "Home", Color = PINK },
		{ Id = "Flag2", TeamId = 2, Position = Vector3.new(0, 0, -150), Status = if phase >= 1 then "Carried" else "Home", Color = if phase >= 1 then PINK else LIME },
	}
end
local pads = {}
for teamId, list in MapQuery.getSpawnPads(map) do
	local pad = list[1]
	if pad ~= nil then
		table.insert(pads, { Position = MapQuery.getPadTop(pad), Color = if teamId == 1 then PINK else LIME })
	end
end
local marks = { { Position = me + Vector3.new(-12, 0, -16), Color = PINK, StartTime = 1000 } }
local function frame(now: number, phase: number): any
	return {
		Projection = projection,
		SelfWorld = me,
		SelfFacing = look,
		TeamColor = PINK,
		Dots = dots(phase),
		Pads = pads,
		Marks = marks :: any,
		ServerNow = 1000 + now,
		Flags = flags(phase),
		CameraLook = look,
		Now = now,
	}
end
local info = {}
for _, view in views do
	view:Update(frame(0, 0))
	for k = 1, 30 do
		view:Update(frame(k * 0.05, 0))
	end
	if STATE == "Events" then
		view:Update(frame(1.6, 1)) -- splat, surface, respawn, flag taken at 1.6
		view:Step(1.6 + 0.14)
	end
	local inspect = view:Inspect()
	table.insert(info, string.format("%s radius %d heading %.1f maprot %.1f fixed %.1f mates %d foes %d splats %d flags %d strokes x%.2f",
		inspect.Style, inspect.RadiusStuds or 0, inspect.Heading or 0, inspect.MapRotation or 0, inspect.FixedRotation or 0,
		#(inspect.Mates or {}), #(inspect.Foes or {}), #(inspect.Splats or {}), #(inspect.Flags or {}), inspect.StrokeScale or 0))
end
return string.format("%s: raster %s %dx%d, %d runs, %d splats painted, down %s\n%s", STATE, raster.Mode, projection.Width,
	projection.Height, raster.Stats.Runs.Preview1 or -1, painted, tostring(projection.Down), table.concat(info, "\n"))
