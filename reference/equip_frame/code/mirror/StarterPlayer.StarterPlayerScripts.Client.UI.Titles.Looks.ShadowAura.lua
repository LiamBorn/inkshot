--!strict
--[[
	ShadowAura — "Shadow Aura" (Mythic, Set 2). Titles build, helper C3, 2026-10-12; CONTRACT §3 look module.
	Port of tags2.js ShadowAura: a rolling purple-black flame band (dark smoke + 9 FlameWhite licks tinted purple)
	ignites from the centre out behind a lilac Builder Sans ExtraBold name; a ring of 12 purple orbs spirals in from
	3x radius and orbits it (the far half behind the name). Row: the flame band inside the row + 4 orbs.
	Rig (Overhead, Full LOD only): the aura beams down the body are 3-D — 3 Beams (LightEmission 1, SoftLine texture
	scrolling down, purple) from just under the name down to the feet: two splay out to the sides (0.5 -> 1.2 studs
	wide) and one runs down the middle (0.35 -> 0.9). Their top attachments live on HeadTop's part, the bottom ones on
	the Root. Draw keeps them spread across the viewer's screen and a little in front of the body, starts them under
	the name (the overhead billboard is pixel-sized, so the name's height over the head depends on the viewer's
	distance: read from the billboard + camera), fades them in 0.6 s after equip and shimmers their width. The cleanup
	destroys every instance the rig made.
]]

local Workspace = game:GetService("Workspace")

local Titles = script.Parent.Parent
local TitleMath = require(Titles.TitleMath)
local TitlePainter = require(Titles.TitlePainter)

local hex = TitleMath.hex
local hash, lerp, clamp01 = TitleMath.hash, TitleMath.lerp, TitleMath.clamp01
local E = TitleMath.E
local TAU = TitleMath.TAU

local FILL = { Stops = { { 0, hex("#f6d6ff") }, { 1, hex("#b04bff") } }, Rotation = 90 }
local STROKE = hex("#1a0030")
local GLOW = hex("#a03cff")
local BAND = { hex("#0e0418"), hex("#1c0730") }
-- PURPLE_FIRE (#5a12b0 / #a03cff / #e0a6ff / #f6e0ff) added onto the scene reads pale violet
local FLAME_PAL = { hex("#dcb8ff"), hex("#dcb8ff") }
local ORB_GLOW = hex("#c060ff")
local ORB_BACK = hex("#f0c8ff")
local ORB_FRONT = hex("#ffe6ff")

local Z_BAND, Z_FLAME, Z_ORB_BACK, Z_ORB_FRONT = 1, 2, 3, 12

-- ---------- the 3-D aura (tags2.js beam(): x0/x1 from the name, in studs here; 1 preview "u" ~ 1 stud) ----------
local TOP = 0.75 -- studs above HeadTop where the beams start (just under the name) when there's no billboard/camera
local MAX_LIFT = 10 -- studs: the most the beams' top climbs to reach the name (far viewers)
local AURA = {
	{ side = -1, top = 0.35, bottom = 1.7, len = 4.9, w0 = 0.5, w1 = 1.2, color = hex("#a03cff"), alpha = 1, seed = -1 },
	{ side = 1, top = 0.35, bottom = 1.7, len = 4.9, w0 = 0.5, w1 = 1.2, color = hex("#a03cff"), alpha = 1, seed = 1 },
	{ side = 0, top = 0, bottom = 0, len = 4.3, w0 = 0.35, w1 = 0.9, color = hex("#7a2ad8"), alpha = 0.75, seed = 3 },
}
local TOWARD_TOP, TOWARD_BOTTOM = 0.8, 1.0 -- studs toward the viewer, so the head / body don't hide the beams
local BRIGHTNESS = 3 -- the preview added the beams onto the scene; LightEmission 1 alone reads faint on bright maps
local Y = Vector3.yAxis

-- tags2.js beam(): clear at the top, 0.55 at 15 %, clear at the feet; held a little longer here, since the beams now
-- start under the (pixel-sized) name and so run longer than the preview's
local function auraTransparency(a: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.12, 1 - 0.6 * a),
		NumberSequenceKeypoint.new(0.55, 1 - 0.4 * a),
		NumberSequenceKeypoint.new(1, 1),
	})
end

-- Studs above HeadTop of the point just under the name (the preview's y0 = size * 0.3 under the name's centre), and
-- studs per screen px at the head. The render sits centred in its billboard; the billboard's centre is
-- SizeOffset.Y x its height above Adornee + StudsOffsetWorldSpace (TitleMount: bottom edge on HeadTop + 1.05).
local function nameLift(rig: any, camera: Camera?, origin: Vector3): (number, number)
	local gui = rig.Gui :: BillboardGui?
	if gui == nil or gui.Parent == nil or camera == nil then
		return TOP, 0
	end
	local cf = camera.CFrame
	local depth = (origin - cf.Position):Dot(cf.LookVector)
	if depth < 0.5 then
		return TOP, 0
	end
	local spp = 2 * depth * math.tan(math.rad(camera.FieldOfView) / 2) / math.max(1, camera.ViewportSize.Y)
	local h = gui.Size.Y
	local up = gui.StudsOffsetWorldSpace.Y + gui.SizeOffset.Y * (h.Offset * spp + h.Scale) - rig.Size * 0.3 * spp
	return math.clamp(up, TOP, MAX_LIFT), spp
end

-- Places the beam ends: spread along the viewer's screen-right, a little toward the viewer.
local function placeAura(rig: any)
	local head = rig.Head :: Attachment
	local origin = head.WorldPosition
	local base = (rig.Base :: BasePart).CFrame
	local right, toward = base.RightVector, base.LookVector -- no camera: the body's own right / front
	local camera = Workspace.CurrentCamera
	if camera then
		local cf = camera.CFrame
		local r = Vector3.new(cf.RightVector.X, 0, cf.RightVector.Z)
		local d = cf.Position - origin
		d = Vector3.new(d.X, 0, d.Z)
		if r.Magnitude > 1e-3 and d.Magnitude > 1e-3 then
			right, toward = r.Unit, d.Unit
		end
	end
	local lift, spp = nameLift(rig, camera, origin)
	for i, spec in AURA do
		local top = rig.Tops[i] :: Attachment
		local bottom = rig.Bottoms[i] :: Attachment
		-- the side beams leave the name at +-0.32 W (px on screen, so studs scale with distance)
		local topX = spec.side * math.max(spec.top, rig.W * 0.32 * spp)
		top.WorldPosition = origin + Y * lift + right * topX + toward * TOWARD_TOP
		bottom.WorldPosition = origin + Y * (TOP - spec.len) + right * (spec.side * spec.bottom) + toward * TOWARD_BOTTOM
	end
end

local function stepAura(rig: any, t: number)
	if rig.Head.Parent == nil then
		return
	end
	placeAura(rig)
	local a = math.floor(clamp01((t - 0.6) / 0.6) * 50 + 0.5) / 50
	for i, spec in AURA do
		local beam = rig.Beams[i] :: Beam
		if rig.A[i] ~= a then
			rig.A[i] = a
			beam.Transparency = auraTransparency(a * spec.alpha)
		end
		beam.Width0 = spec.w0 * (0.85 + 0.15 * math.sin(t * 7 + spec.seed))
		beam.Width1 = spec.w1 * (0.85 + 0.15 * math.sin(t * 7 + 9 + spec.seed))
	end
end

local function buildAura(ctx: any, world: any): (() -> ())?
	local head = world.HeadTop
	if typeof(head) ~= "Instance" or not head:IsA("Attachment") then
		return nil
	end
	local root = world.Root
	local headPart = head.Parent
	local topParent: BasePart? = if headPart and headPart:IsA("BasePart") then headPart else nil
	local base: BasePart? = if typeof(root) == "Instance" and root:IsA("BasePart") then root else topParent
	if topParent == nil then
		topParent = base
	end
	if topParent == nil or base == nil then
		return nil
	end
	local texture = TitlePainter.TextureId("SoftLine") or ""
	local paintRoot = ctx.P and ctx.P.Root
	local rig = {
		Head = head,
		Base = base,
		Gui = if typeof(paintRoot) == "Instance" then paintRoot:FindFirstAncestorWhichIsA("BillboardGui") else nil,
		Size = if ctx.S then ctx.S.size else 32,
		W = if ctx.Name then ctx.Name.Width else 0,
		Tops = {},
		Bottoms = {},
		Beams = {},
		A = {},
		Made = {},
	}
	for i, spec in AURA do
		local top = Instance.new("Attachment")
		top.Name = "TitleAuraTop"
		top.Archivable = false
		top.Parent = topParent
		local bottom = Instance.new("Attachment")
		bottom.Name = "TitleAuraFeet"
		bottom.Archivable = false
		bottom.Parent = base
		local beam = Instance.new("Beam")
		beam.Name = "TitleAura"
		beam.Archivable = false
		beam.Attachment0 = top
		beam.Attachment1 = bottom
		beam.Color = ColorSequence.new(spec.color)
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Brightness = BRIGHTNESS
		beam.FaceCamera = true
		beam.Segments = 2
		beam.Texture = texture
		beam.TextureMode = Enum.TextureMode.Wrap
		beam.TextureLength = 2.5
		beam.TextureSpeed = 0.5 + 0.1 * i
		beam.Width0 = spec.w0
		beam.Width1 = spec.w1
		beam.Transparency = auraTransparency(0)
		beam.Parent = base
		rig.Tops[i], rig.Bottoms[i], rig.Beams[i], rig.A[i] = top, bottom, beam, 0
		table.insert(rig.Made, beam)
		table.insert(rig.Made, top)
		table.insert(rig.Made, bottom)
	end
	placeAura(rig)
	ctx.State.aura = rig
	return function()
		if ctx.State.aura == rig then
			ctx.State.aura = nil
		end
		for _, inst in rig.Made do
			inst:Destroy()
		end
		table.clear(rig.Made)
	end
end

return {
	Id = "ShadowAura",
	Font = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold),
	SizeClass = "Showcase",
	TextScale = 1,
	Tracking = 0,
	PerLetter = false,

	Build = function(ctx)
		local N, S = ctx.Name, ctx.S
		local size = S.size
		local k = if S.row then 0.5 else 1
		N:SetFill(FILL)
		N:SetStroke(size * 0.06, STROKE)
		-- engine.js stroked the glow letter by letter, so neighbours overlapped (~1.5x); one word label gets it at once
		N:SetGlow({ { size * 0.26, GLOW, 0.24 } })
		ctx.State.band = {
			seed = 2401,
			n = if S.row then 4 else 7,
			rx = 0,
			ry = size * 0.42 * k,
			size = { size * 0.7 * k, size * 1.2 * k },
			colors = BAND,
			alpha = 0.9,
			spin = 0.2,
			grow = 0,
		}
	end,

	Draw = function(ctx, t: number)
		local P, N, S, Sh, State = ctx.P, ctx.Name, ctx.S, ctx.Sh, ctx.State
		local size, row = S.size, S.row
		local W = N.Width
		local k = if row then 0.5 else 1
		local ign = E.outCubic(clamp01(t / 0.5))

		local aura = State.aura
		if aura ~= nil then
			stepAura(aura, t)
		end

		-- the flame band ignites from the centre out
		local band = State.band
		band.rx = (W * 0.55 + size * 0.3 * k) * ign
		band.grow = ign
		Sh.puffCloud(P, t, band, Z_BAND)
		if ign > 0.003 then
			local nf = if row then 5 else 9
			for i = 0, nf - 1 do
				local fx = lerp(-W * 0.6, W * 0.6, (i + 0.5) / nf) * ign
				local h = size * (0.55 + 0.35 * hash(2402, i)) * k * (0.7 + 0.3 * math.sin(t * 9 + i * 1.9))
				Sh.flameC(P, fx, size * 0.35 * k, h, size * 0.45 * k, math.sin(t * 4 + i) * 0.4, 0.9 * ign, FLAME_PAL, Z_FLAME)
			end
		end

		-- the orb ring spirals in from 3x, then orbits; the far half passes behind the name
		local orbA = clamp01((t - 0.2) / 0.4)
		local n = if row then 4 else 12
		local spiral = lerp(3, 1, E.outCubic(clamp01((t - 0.2) / 0.7)))
		local rx, ry = (W * 0.5 + size * 0.45 * k) * spiral, size * 0.55 * k * spiral
		if orbA > 0.003 then
			for i = 0, n - 1 do
				local th = t * 0.9 + (i / n) * TAU
				local x, y = math.cos(th) * rx, math.sin(th) * ry + math.sin(t * 3 + i) * size * 0.04
				if math.sin(th) > 0 then
					Sh.softDot(P, x, y, size * 0.16 * k, ORB_GLOW, 0.6 * orbA, Z_ORB_FRONT)
					Sh.dot(P, x, y, size * 0.055 * k, ORB_FRONT, orbA, Z_ORB_FRONT + 0.1)
				else
					Sh.softDot(P, x, y, size * 0.12 * k, ORB_GLOW, 0.45 * orbA, Z_ORB_BACK)
					Sh.dot(P, x, y, size * 0.04 * k, ORB_BACK, 0.6 * orbA, Z_ORB_BACK + 0.1)
				end
			end
		end

		N:SetTransform(0, 0, 1, 0, clamp01((t - 0.15) / 0.3))
	end,

	Rig = buildAura,
}
