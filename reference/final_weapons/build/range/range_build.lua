-- wf-range (2026-11-04): builds ReplicatedStorage.TestRange, the Test Range hall (PLAN §5f, preview/range.js).
-- Run inline in Edit (execute_luau). Re-running replaces the model. Units: studs. The model's pivot = the spawn pad's
-- floor point; the lanes run down -Z. Everything anchored, CanCollide + CanQuery (rounds and bombs stop on it,
-- ProjectileRenderer's WorldQuery), CastShadow on the props only.
local RS = game:GetService("ReplicatedStorage")

local W, L = 64, 170          -- hall width, length
local BACK = 10               -- the hall starts 10 studs behind the spawn pad (z = +10 .. -160)
local FAR = BACK - L          -- -160: the back wall's face
local GREEN = Color3.fromHex("2FDD78")
local GREEN_DARK = Color3.fromHex("26C46A")
local WHITE = Color3.fromHex("F4F6FA")
local FLOOR = Color3.fromHex("DFE5EE")
local LINE = Color3.fromHex("C6CEDB")
local INK = Color3.fromHex("151515")
local RED = Color3.fromHex("FF3D5E")
local CRATE = Color3.fromHex("C9A77C")
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Regular)

local old = RS:FindFirstChild("TestRange")
if old then old:Destroy() end

local model = Instance.new("Model")
model.Name = "TestRange"
model:SetAttribute("Note", "Test Range hall (FinalWeapons PLAN §5f, wf-range 2026-11-04). Client clones it (Showroom.Range.Scene); built by reference/final_weapons/build/range/range_build.lua")
-- lighting preset (Showroom.Scene.preset reads these keys)
model:SetAttribute("FogColor", Color3.fromRGB(223, 242, 255))
model:SetAttribute("FogStart", 140)
model:SetAttribute("FogEnd", 420)
model:SetAttribute("Ambient", Color3.fromRGB(128, 132, 142))
model:SetAttribute("OutdoorAmbient", Color3.fromRGB(150, 156, 168))
model:SetAttribute("Brightness", 2.25) -- float32-exact (a 2.2 read back 2.2000000477 and stuck in the lobby once)
model:SetAttribute("GlobalShadows", true)
model:SetAttribute("EnvironmentDiffuseScale", 0.5)
model:SetAttribute("ExposureCompensation", 0)

local function part(name, size, cframe, color, parent, opts)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = (opts and opts.Material) or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = not (opts and opts.Ghost)
	p.CanQuery = not (opts and opts.Ghost)
	p.CanTouch = false
	p.CastShadow = (opts and opts.Shadow) == true
	if opts and opts.Shape then p.Shape = opts.Shape end
	p.Parent = parent
	return p
end

local function label(parentPart, face, text, color, opts)
	local g = Instance.new("SurfaceGui")
	g.Name = "Label"
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = (opts and opts.PPS) or 24
	g.LightInfluence = 0
	g.Brightness = 1
	g.Parent = parentPart
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.FontFace = FONT
	t.Text = text
	t.TextColor3 = color
	t.TextScaled = true
	t.Rotation = (opts and opts.Rotation) or 0
	t.Parent = g
	return g
end

local hall = Instance.new("Folder")
hall.Name = "Hall"
hall.Parent = model

-- floor (the pad sits at z = 0, the floor's top at y = 0)
local floor = part("Floor", Vector3.new(W, 1, L), CFrame.new(0, -0.5, BACK - L / 2), FLOOR, hall)
floor:SetAttribute("Floor", true)
-- grid lines every 8 studs (thin, flush, no collision)
local lines = Instance.new("Folder")
lines.Name = "Lines"
lines.Parent = model
for x = -W / 2 + 8, W / 2 - 8, 8 do
	part("GridX", Vector3.new(0.12, 0.02, L), CFrame.new(x, 0.01, BACK - L / 2), LINE, lines, { Ghost = true })
end
for z = BACK - 8, FAR + 8, -8 do
	part("GridZ", Vector3.new(W, 0.02, 0.12), CFrame.new(0, 0.01, z), LINE, lines, { Ghost = true })
end
-- lane lines at x = +-12, from the pad to 12 studs short of the back wall
for _, x in { -12, 12 } do
	local len = (BACK - 2) - (FAR + 12)
	part("Lane", Vector3.new(0.4, 0.03, len), CFrame.new(x, 0.02, (BACK - 2 + FAR + 12) / 2), Color3.new(1, 1, 1), lines, { Ghost = true })
end
-- distance marks: a green bar across the hall + the number on the floor (studs from the pad)
local marks = Instance.new("Folder")
marks.Name = "Marks"
marks.Parent = model
for _, d in { 12, 25, 50, 100 } do
	local bar = part("Mark" .. d, Vector3.new(W - 8, 0.04, 0.4), CFrame.new(0, 0.03, -d), GREEN, marks, { Ghost = true })
	bar:SetAttribute("Distance", d)
	local tag = part("MarkLabel" .. d, Vector3.new(7, 0.04, 4), CFrame.new(W / 2 - 7, 0.035, -d + 2.6) * CFrame.Angles(0, 0, 0), FLOOR, marks, { Ghost = true })
	tag.Transparency = 1
	label(tag, Enum.NormalId.Top, tostring(d), GREEN, { PPS = 30 })
end

-- walls: sides (white) with a green trim, the back wall (green, TEST RANGE), a low wall behind the spawn
for _, side in { -1, 1 } do
	local x = side * (W / 2 + 0.5)
	part(if side < 0 then "WallLeft" else "WallRight", Vector3.new(1, 12, L), CFrame.new(x, 6, BACK - L / 2), WHITE, hall)
	part(if side < 0 then "TrimLeft" else "TrimRight", Vector3.new(1.2, 1.2, L), CFrame.new(side * (W / 2 + 0.4), 12, BACK - L / 2), GREEN, hall)
end
local back = part("BackWall", Vector3.new(W + 2, 20, 1), CFrame.new(0, 10, FAR - 0.5), GREEN, hall)
label(back, Enum.NormalId.Back, "TEST RANGE", Color3.new(1, 1, 1), { PPS = 16 })
part("BackBand", Vector3.new(W + 2, 1.2, 1.2), CFrame.new(0, 20, FAR - 0.5), GREEN_DARK, hall)
part("FrontWall", Vector3.new(W + 2, 6, 1), CFrame.new(0, 3, BACK + 0.5), WHITE, hall)
part("FrontTrim", Vector3.new(W + 2, 1.2, 1.2), CFrame.new(0, 6, BACK + 0.4), GREEN, hall)

-- pillars and crates (scale cues; crates are cover)
local props = Instance.new("Folder")
props.Name = "Props"
props.Parent = model
for _, p in { { -20, -30 }, { 20, -30 }, { -20, -62 }, { 20, -62 }, { -20, -98 }, { 20, -98 } } do
	part("Pillar", Vector3.new(2.5, 9, 2.5), CFrame.new(p[1], 4.5, p[2]), WHITE, props, { Shadow = true })
end
for _, c in { { -24, -18, 4 }, { 24, -40, 5 }, { -25, -75, 4 }, { 26, -120, 6 } } do
	local s = c[3]
	part("Crate", Vector3.new(s, s * 0.7, s), CFrame.new(c[1], s * 0.35, c[2]), CRATE, props, { Shadow = true, Material = Enum.Material.WoodPlanks })
end

-- the spawn pad (dark disc, green rim) and the red EXIT pad behind it
local pad = part("SpawnPad", Vector3.new(0.2, 6.8, 6.8), CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.rad(90)), INK, model, { Shape = Enum.PartType.Cylinder, Ghost = true })
part("SpawnRim", Vector3.new(0.16, 7.6, 7.6), CFrame.new(0, 0.08, 0) * CFrame.Angles(0, 0, math.rad(90)), GREEN, model, { Shape = Enum.PartType.Cylinder, Ghost = true })
local exitPad = part("ExitPad", Vector3.new(10, 0.4, 3), CFrame.new(0, 0.2, 5.5), RED, model, { Ghost = true })
label(exitPad, Enum.NormalId.Top, "EXIT", Color3.new(1, 1, 1), { PPS = 20, Rotation = 180 })
exitPad:SetAttribute("ExitPad", true)

-- anchor points (attachments on an invisible anchor at the pad)
local anchor = part("Anchor", Vector3.new(1, 1, 1), CFrame.new(0, 0, 0), INK, model, { Ghost = true })
anchor.Transparency = 1
local function attach(name, position, lookAt)
	local a = Instance.new("Attachment")
	a.Name = name
	a.Position = position
	if lookAt then a:SetAttribute("LookAt", lookAt) end
	a.Parent = anchor
	return a
end
attach("Spawn", Vector3.new(0, 0, 0), Vector3.new(0, 3, -25))      -- the feet on the pad, facing the lanes
attach("Wide", Vector3.new(-9, 30, 30), Vector3.new(0, 2, -14))      -- the arrival's wide shot (R1)
model:SetAttribute("Width", W)
model:SetAttribute("Length", L)
model:SetAttribute("Back", BACK)

model.PrimaryPart = anchor
model.WorldPivot = CFrame.new(0, 0, 0)
model.Parent = RS
local n = 0
for _, d in model:GetDescendants() do if d:IsA("BasePart") then n += 1 end end
return "TestRange built: " .. n .. " parts"
