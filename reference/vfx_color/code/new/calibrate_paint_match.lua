-- Paint-match calibration (execute_luau, Edit; the maps' Lighting is static, so Edit lighting = play lighting).
-- One row per team ink (TeamConfig palettes), columns left to right:
--   1 PAINT: a floor part (the arena floor's SmoothPlastic grey) with a Texture whose ColorMapContent is an
--     EditableImage of the ink: exactly how PaintRenderer draws paint (SurfaceCanvas "InkPaint" Textures);
--   then each VARIANT in VARIANTS: a frozen particle / beam drawn the way an effect would draw it.
-- It parks the Edit camera above the grid and returns, per cell, its screen position (viewport pixels), so the
-- capture can be measured with scripts/image/huepx (median of the ink's hue). Workspace.VfxColorCal is not
-- Archivable; delete it after. The splat art is the pack flipbook shown whole (FlipbookLayout None).
local SPLAT = "rbxassetid://92734552606620"
local DISC = "rbxasset://textures/whiteCircle.png"
local INKS = { "ff8a14", "2f5bff", "ff3f9e", "18d48c", "f2e312", "8a3cff", "10d2e6", "ff4150", "a6f01a", "e02cd8" }
-- { label, kind ("disc" | "splat" | "beam"), Brightness, LightInfluence, white mix (sRGB lerp) or "paint" (the
-- PaintLook tint), LightEmission }
local VARIANTS = {
	{ "disc LI0 B1", "disc", 1, 0, 0, 0 },
	{ "disc paint", "disc", 2, 0, "paint", 0 },
	{ "splat now", "splat", 4, 0, 0.18, 0 },
	{ "splat paint", "splat", 8, 0, "paint", 0 },
	{ "beam now", "beam", 1, 0.15, 0.04, 0.1 },
	{ "beam paint", "beam", 2, 0, "paint", 0 },
}
-- the paint look: tint = (Gain x ink + Lift) / Scale in linear light, Brightness x Scale (ShotVfxConfig.PaintLook)
local GAIN, LIFT, SCALE = { 1.183, 1.366, 1.882 }, { 0, 0.0043, 0.0224 }, 2
local function toLinear(v: number): number
	return if v <= 0.04045 then v / 12.92 else ((v + 0.055) / 1.055) ^ 2.4
end
local function toSrgb(v: number): number
	v = math.clamp(v, 0, 1)
	return if v <= 0.0031308 then v * 12.92 else 1.055 * v ^ (1 / 2.4) - 0.055
end
local function paintTint(c: Color3): Color3
	local ch = { c.R, c.G, c.B }
	for i = 1, 3 do
		ch[i] = toSrgb((toLinear(ch[i]) * GAIN[i] + LIFT[i]) / SCALE)
	end
	return Color3.new(ch[1], ch[2], ch[3])
end
local Y = 700
local STEP = 7
local AssetService = game:GetService("AssetService")

local old = workspace:FindFirstChild("VfxColorCal")
if old then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "VfxColorCal"
folder.Archivable = false
folder.Parent = workspace

local function part(size: Vector3, cf: CFrame, color: Color3, transparent: boolean?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Transparency = if transparent then 1 else 0
	p.Parent = folder
	return p
end

local rows, cols = #INKS, #VARIANTS + 1
local cx, cz = (cols - 1) * STEP / 2, (rows - 1) * STEP / 2
part(Vector3.new(cols * STEP + 10, 1, rows * STEP + 10), CFrame.new(cx, Y - 1.5, cz), Color3.fromHex("ced1d8"))
local cells = {}
for r, hex in INKS do
	local ink = Color3.fromHex(hex)
	local z = (r - 1) * STEP
	-- paint: an EditableImage texture on a floor part
	local floor = part(Vector3.new(6, 0.4, 6), CFrame.new(0, Y, z), Color3.fromHex("ced1d8"))
	local img = AssetService:CreateEditableImage({ Size = Vector2.new(8, 8) })
	local buf = buffer.create(8 * 8 * 4)
	for i = 0, 63 do
		buffer.writeu8(buf, i * 4, math.floor(ink.R * 255 + 0.5))
		buffer.writeu8(buf, i * 4 + 1, math.floor(ink.G * 255 + 0.5))
		buffer.writeu8(buf, i * 4 + 2, math.floor(ink.B * 255 + 0.5))
		buffer.writeu8(buf, i * 4 + 3, 255)
	end
	img:WritePixelsBuffer(Vector2.zero, Vector2.new(8, 8), buf)
	local tex = Instance.new("Texture")
	tex.Face = Enum.NormalId.Top
	tex.StudsPerTileU = 6
	tex.StudsPerTileV = 6
	tex.ColorMapContent = Content.fromObject(img)
	tex.Parent = floor
	table.insert(cells, { Ink = hex, Label = "paint", Position = Vector3.new(0, Y + 0.2, z) })
	for c, v in VARIANTS do
		local x = c * STEP
		local at = Vector3.new(x, Y + 1.5, z)
		local tint = if v[5] == "paint" then paintTint(ink) else ink:Lerp(Color3.new(1, 1, 1), v[5] :: number)
		if v[2] == "beam" then
			local holder = part(Vector3.one, CFrame.new(at), ink, true)
			local a0 = Instance.new("Attachment")
			a0.Position = Vector3.new(-2.6, 0, 0)
			a0.Parent = holder
			local a1 = Instance.new("Attachment")
			a1.Position = Vector3.new(2.6, 0, 0)
			a1.Parent = holder
			local beam = Instance.new("Beam")
			beam.Attachment0 = a0
			beam.Attachment1 = a1
			beam.Width0 = 3
			beam.Width1 = 3
			beam.FaceCamera = true
			beam.Texture = ""
			beam.Color = ColorSequence.new(tint)
			beam.Transparency = NumberSequence.new(0)
			beam.Brightness = v[3]
			beam.LightInfluence = v[4]
			beam.LightEmission = v[6]
			beam.Parent = holder
		else
			local holder = part(Vector3.one, CFrame.new(at), ink, true)
			local a = Instance.new("Attachment")
			a.Parent = holder
			local e = Instance.new("ParticleEmitter")
			e.Texture = if v[2] == "splat" then SPLAT else DISC
			e.FlipbookLayout = Enum.ParticleFlipbookLayout.None
			e.Enabled = false
			e.Rate = 0
			e.Speed = NumberRange.new(0)
			e.Lifetime = NumberRange.new(600)
			e.Size = NumberSequence.new(if v[2] == "splat" then 3.2 else 2.6)
			e.Color = ColorSequence.new(tint)
			e.Brightness = v[3]
			e.LightInfluence = v[4]
			e.LightEmission = v[6]
			e.Parent = a
			e:Emit(1)
		end
		table.insert(cells, { Ink = hex, Label = v[1], Position = at })
	end
end
local cam = workspace.CurrentCamera
cam.CFrame = CFrame.lookAt(Vector3.new(cx, Y + 58, cz - 26), Vector3.new(cx, Y, cz))
local out = { ("viewport %d x %d; camera parked above the grid (it moved)"):format(cam.ViewportSize.X, cam.ViewportSize.Y) }
for _, cell in cells do
	local sp, on = cam:WorldToViewportPoint(cell.Position)
	table.insert(out, ("%s | %-12s | %d %d %s"):format(cell.Ink, cell.Label, math.floor(sp.X + 0.5), math.floor(sp.Y + 0.5), if on then "" else "OFFSCREEN"))
end
return table.concat(out, "\n")
