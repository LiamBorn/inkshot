--!strict
--[[
	CrateModels — the crate a show drops (skin crates build, helper C1, 2026-10-12; build/CONTRACT.md §5,
	reference/skin_crates/PLAN.md §7, ported from preview/src/crate.js).

	A crate is a Model whose pivot is its bottom centre, front = -Z (LookVector), about 3.4 studs wide:
	  Body      BasePart (PrimaryPart): everything except the lid moves with it
	  Lid       Model or BasePart with its own pivot (its centre): the show blasts it off on its own
	  Seam      BasePart (Neon) under the lid: recoloured to the climbing rarity during the charge
	  RevealAt  Attachment on the Body's top: where the gun rises from and the card hangs above
	  attributes Accent (Color3, landing ink) and Size (number, footprint) are optional.
	ReplicatedStorage.CrateModels.<CrateId> is used when present (the real model, later); otherwise a Part-built
	placeholder is made here, one look per crate type (CONTRACT §5):
	  StreetPaint  wood planks, dark frame, lime "?" ink-drop badge, spray stripes
	  NeonArcade   black gloss, cyan + magenta Neon edge tubes, "PRESS START" screen
	  CosmicVault  deep purple / navy, gold Foil trims, gold star badge, gold gem on the lid
	Badges are SurfaceGui frames / text (no uploaded images), on the front (and Street Paint's lid top) only.

	  CrateModels.build(crateId, size, templates?) -> Crate     the template's clone, else the placeholder
	  CrateModels.placeholder(crateId, size) -> Model            the Part-built placeholder (contract names)
	  CrateModels.measure(model, crateId, size, built?) -> Crate?  any Model with the contract names, scaled to
	                                                              `size`, pivot moved to the origin, rests read
	Crate.Body / Crate.Lid list every part with its rest CFrame (Body: relative to the crate's root = its bottom
	centre; Lid: relative to the lid's pivot), its size and YShare (how much of each local axis is vertical, for
	the show's squash and stretch).
	(2026-10-12, helper KC, build/KOI_CONTRACT.md) a template may also carry a `Latch` (BasePart or Model whose pivot
	is its hinge, e.g. ReplicatedStorage.CrateModels.KoiCrate): its parts go to Crate.Latch (rests relative to that
	hinge), not to Body. LidHinge / LatchHinge are the lid's and the latch's GetPivot() relative to the root (the Koi
	style turns them about these hinges), and a chest with a latch uses its Seam as Inner (no part is made). Without
	a Latch everything is exactly as before (LidHinge = the lid's pivot, Latch empty).
	Owner: skin crates build, helper C1 (reference/skin_crates/build/C1/CHANGES.md).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local CrateFx = require(script.Parent.CrateFx)

export type Piece = {
	Part: BasePart,
	Rest: CFrame,
	Size: Vector3,
	YShare: Vector3, -- |vertical component| of the part's X / Y / Z axes in the crate's frame
	Transparency: number,
}

export type Crate = {
	Model: Model,
	CrateId: string,
	Size: number, -- footprint (studs)
	Height: number, -- the body's top over the floor (RevealAt)
	Body: { Piece }, -- rests relative to the crate's root (bottom centre)
	Lid: { Piece }, -- rests relative to the lid pivot
	LidRest: CFrame, -- the lid pivot relative to the root
	Seam: BasePart?,
	Inner: BasePart?, -- the glowing inside, shown once the lid is off
	RevealAt: Vector3, -- relative to the root
	Accent: Color3?,
	Built: boolean, -- true = the placeholder
	-- (helper KC, 2026-10-12) hinged chests (Koi style); every other crate: Latch empty, LatchHinge nil
	LidHinge: CFrame, -- the lid's GetPivot() relative to the root (its hinge on a chest; = LidRest otherwise)
	Latch: { Piece }, -- rests relative to LatchHinge
	LatchHinge: CFrame?, -- the latch's GetPivot() relative to the root
}

local CrateModels = {}

CrateModels.TemplatesName = "CrateModels"
CrateModels.BaseSize = 3.4
CrateModels.HeightRatio = 0.82

local hex = Color3.fromHex
local WHITE = Color3.new(1, 1, 1)
local INK_DARK = hex("#101018")

type Look = {
	Body: Color3,
	BodyMaterial: Enum.Material,
	BodyReflectance: number,
	Frame: Color3,
	FrameMaterial: Enum.Material,
	FrameReflectance: number,
	Lid: Color3,
	LidMaterial: Enum.Material,
	LidReflectance: number,
	Seam: Color3,
}

local LOOKS: { [string]: Look } = {
	StreetPaint = {
		Body = hex("#C9935B"),
		BodyMaterial = Enum.Material.WoodPlanks,
		BodyReflectance = 0,
		Frame = hex("#2B2B33"),
		FrameMaterial = Enum.Material.SmoothPlastic,
		FrameReflectance = 0.05,
		Lid = hex("#BB8650"),
		LidMaterial = Enum.Material.WoodPlanks,
		LidReflectance = 0,
		Seam = hex("#C6FF3D"),
	},
	NeonArcade = {
		Body = hex("#17171F"),
		BodyMaterial = Enum.Material.SmoothPlastic,
		BodyReflectance = 0.12,
		Frame = hex("#0C0C12"),
		FrameMaterial = Enum.Material.SmoothPlastic,
		FrameReflectance = 0.2,
		Lid = hex("#1D1D27"),
		LidMaterial = Enum.Material.SmoothPlastic,
		LidReflectance = 0.03, -- the top faces the sky: more reads navy blue
		Seam = hex("#2EF2FF"),
	},
	CosmicVault = {
		Body = hex("#1A1446"),
		BodyMaterial = Enum.Material.SmoothPlastic,
		BodyReflectance = 0.06,
		Frame = hex("#F2C14E"),
		FrameMaterial = Enum.Material.Foil,
		FrameReflectance = 0,
		Lid = hex("#1D1750"),
		LidMaterial = Enum.Material.SmoothPlastic,
		LidReflectance = 0.03,
		Seam = hex("#FFD166"),
	},
}

local function lookOf(crateId: string): Look
	return LOOKS[crateId] or LOOKS.StreetPaint
end

local function block(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	reflectance: number?
): Part
	local part = CrateFx.part(name, parent, size)
	part.CFrame = cf
	part.Color = color
	part.Material = material
	part.Reflectance = reflectance or 0
	part.CastShadow = true
	return part
end

local function label(parent: Instance, name: string, text: string, center: UDim2, size: UDim2, color: Color3, font: Enum.Font): TextLabel
	local item = Instance.new("TextLabel")
	item.Name = name
	item.AnchorPoint = Vector2.new(0.5, 0.5)
	item.Position = center
	item.Size = size
	item.BackgroundTransparency = 1
	item.Text = text
	item.TextColor3 = color
	item.TextScaled = true
	item.Font = font
	item.Parent = parent
	return item
end

------------------------------------------------------------------------------------------------
-- Badges (SurfaceGui), one per look
------------------------------------------------------------------------------------------------

-- (instance budget, lead 2026-10-12: <= ~600 instances for a x10 Full show) each look decorates the FRONT (the side
-- facing the opener) and, for Street Paint, the lid's top; frames without corners where roundness can't be seen.

-- The lime ink drop with a "?" (crate.js emblemTex "drop"): a disc with a pointed top (tip optional).
local function inkDrop(parent: Instance, center: UDim2, size: UDim2, color: Color3, z: number, tip: boolean)
	local holder = Instance.new("Frame")
	holder.Name = "Drop"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = center
	holder.Size = size
	holder.BackgroundTransparency = 1
	holder.ZIndex = z
	holder.Parent = parent
	if tip then
		local point = CrateFx.frame(holder, "Tip", UDim2.fromScale(0.5, 0.32), UDim2.fromScale(0.5, 0.5), color)
		point.Rotation = 45
		point.ZIndex = z
	end
	local disc = CrateFx.frame(holder, "Disc", UDim2.fromScale(0.5, 0.58), UDim2.fromScale(0.78, 0.78), color, 0.5)
	disc.ZIndex = z
	local mark = label(holder, "Mark", "?", UDim2.fromScale(0.5, 0.6), UDim2.fromScale(0.6, 0.6), INK_DARK, Enum.Font.FredokaOne)
	mark.ZIndex = z + 1
end

local function streetFace(part: BasePart, face: Enum.NormalId, s: number, h: number)
	local gui = CrateFx.surface(part, face, Vector2.new(400, math.floor(400 * h / s)))
	local rng = Random.new(12 + face.Value)
	for i, color in { hex("#FF4FA3"), hex("#3DF0FF") } do
		local y = 0.3 + (i - 1) * 0.42
		local stripe = CrateFx.frame(gui, "Spray" .. i, UDim2.fromScale(0.5, y), UDim2.fromScale(1.05, 0.04), color)
		stripe.Rotation = (rng:NextNumber() - 0.5) * 12
		stripe.ZIndex = 1
	end
	inkDrop(gui, UDim2.fromScale(0.5, 0.52), UDim2.fromScale(0.44, 0.44 * s / h), hex("#C6FF3D"), 3, true)
end

local function arcadeScreen(part: BasePart, face: Enum.NormalId, s: number, h: number)
	local gui = CrateFx.surface(part, face, Vector2.new(400, math.floor(400 * h / s)), false)
	gui.Brightness = 1.6
	local screen = CrateFx.frame(gui, "Screen", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.6, 0.3 * s / h), hex("#06060C"))
	local text = label(screen, "Text", "PRESS START", UDim2.fromScale(0.5, 0.52), UDim2.fromScale(0.9, 0.42), hex("#2EF2FF"), Enum.Font.Arcade)
	text.ZIndex = 2
	for i = 1, 2 do
		local line = CrateFx.frame(screen, "Scan" .. i, UDim2.fromScale(0.5, 0.3 + (i - 1) * 0.42), UDim2.fromScale(1, 0.06), Color3.new(0, 0, 0))
		line.BackgroundTransparency = 0.7
		line.ZIndex = 3
	end
end

local function cosmicFace(part: BasePart, face: Enum.NormalId, s: number, h: number)
	local gui = CrateFx.surface(part, face, Vector2.new(400, math.floor(400 * h / s)))
	local rng = Random.new(77 + face.Value)
	for i, color in { Color3.fromRGB(138, 92, 255), Color3.fromRGB(255, 61, 180) } do
		local d = 0.55 + rng:NextNumber() * 0.35
		local blob = CrateFx.frame(
			gui,
			"Nebula" .. i,
			UDim2.fromScale(0.25 + (i - 1) * 0.5, 0.3 + rng:NextNumber() * 0.4),
			UDim2.fromScale(d, d * s / h),
			color,
			0.5
		)
		blob.BackgroundTransparency = 0.72
		blob.ZIndex = 1
	end
	for i = 1, 4 do
		local d = if i == 1 then 0.022 else 0.014
		local dot = CrateFx.frame(
			gui,
			"Star" .. i,
			UDim2.fromScale(0.08 + rng:NextNumber() * 0.84, 0.08 + rng:NextNumber() * 0.84),
			UDim2.fromScale(d, d * s / h),
			WHITE
		)
		dot.BackgroundTransparency = 0.1 + rng:NextNumber() * 0.4
		dot.ZIndex = 2
	end
	local badge = label(gui, "Badge", "★", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.5, 0.5 * s / h), hex("#FFD166"), Enum.Font.FredokaOne)
	badge.TextStrokeColor3 = hex("#7A5410")
	badge.TextStrokeTransparency = 0
	badge.ZIndex = 3
end

------------------------------------------------------------------------------------------------
-- The placeholder
------------------------------------------------------------------------------------------------

function CrateModels.placeholder(crateId: string, size: number): Model
	local look = lookOf(crateId)
	local s = size
	local h = s * CrateModels.HeightRatio
	local model = Instance.new("Model")
	model.Name = "Crate_" .. crateId
	local crate = CrateConfig.ById[crateId]
	model:SetAttribute("Accent", if crate ~= nil then crate.Accent else look.Seam)
	model:SetAttribute("Size", s)

	local body = block(model, "Body", Vector3.new(s, h, s), CFrame.new(0, h / 2, 0), look.Body, look.BodyMaterial, look.BodyReflectance)
	model.PrimaryPart = body
	local t = 0.34
	for _, corner in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		local x, z = corner[1] * (s / 2 - t / 2 + 0.03), corner[2] * (s / 2 - t / 2 + 0.03)
		block(model, "Post", Vector3.new(t, h + 0.04, t), CFrame.new(x, h / 2, z), look.Frame, look.FrameMaterial, look.FrameReflectance)
	end
	block(model, "Band", Vector3.new(s + 0.08, 0.3, s + 0.08), CFrame.new(0, 0.15, 0), look.Frame, look.FrameMaterial, look.FrameReflectance)
	local seam = block(model, "Seam", Vector3.new(s + 0.34, 0.2, s + 0.34), CFrame.new(0, h + 0.02, 0), look.Seam, Enum.Material.Neon)
	seam.Transparency = 1
	seam.CastShadow = false
	local inner = block(model, "Inner", Vector3.new(s * 0.86, 0.05, s * 0.86), CFrame.new(0, h + 0.01, 0), WHITE, Enum.Material.Neon)
	inner.Transparency = 1
	inner.CastShadow = false
	local revealAt = Instance.new("Attachment")
	revealAt.Name = "RevealAt"
	revealAt.Position = Vector3.new(0, h / 2, 0)
	revealAt.Parent = body

	-- the lid: slab + rim, pivot at the slab's centre
	local lid = Instance.new("Model")
	lid.Name = "Lid"
	local lidY = h + 0.2
	local slab = block(lid, "Slab", Vector3.new(s + 0.2, 0.4, s + 0.2), CFrame.new(0, lidY, 0), look.Lid, look.LidMaterial, look.LidReflectance)
	lid.PrimaryPart = slab
	block(lid, "Rim", Vector3.new(s + 0.26, 0.16, s + 0.26), CFrame.new(0, lidY - 0.14, 0), look.Frame, look.FrameMaterial, look.FrameReflectance)

	if crateId == "NeonArcade" then
		local cyan, magenta = hex("#2EF2FF"), hex("#FF38D1")
		for _, corner in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
			local x, z = corner[1], corner[2]
			local tube = block(
				model,
				"Tube",
				Vector3.new(h - 0.3, 0.12, 0.12),
				CFrame.new(x * (s / 2 + 0.04), h / 2, z * (s / 2 + 0.04)) * CFrame.Angles(0, 0, math.pi / 2),
				if x * z > 0 then cyan else magenta,
				Enum.Material.Neon
			)
			tube.Shape = Enum.PartType.Cylinder
			tube.CastShadow = false
		end
		for i, color in { cyan, magenta } do
			local y = if i == 1 then h * 0.7 else h * 0.32
			-- the front (-Z, toward the opener) only
			local strip = block(model, "Strip", Vector3.new(s + 0.12, 0.07, 0.07), CFrame.new(0, y, -(s / 2 + 0.05)), color, Enum.Material.Neon)
			strip.CastShadow = false
		end
		for _, yaw in { 0, math.pi / 2 } do
			local strip = block(lid, "LidStrip", Vector3.new(s * 0.7, 0.06, 0.06), CFrame.new(0, lidY + 0.21, 0) * CFrame.Angles(0, yaw, 0), magenta, Enum.Material.Neon)
			strip.CastShadow = false
		end
		arcadeScreen(body, Enum.NormalId.Front, s, h)
	elseif crateId == "CosmicVault" then
		for _, y in { h * 0.32, h * 0.7 } do
			block(model, "Trim", Vector3.new(s + 0.1, 0.12, s + 0.1), CFrame.new(0, y, 0), look.Frame, look.FrameMaterial)
		end
		local gem = block(
			lid,
			"Gem",
			Vector3.new(0.5, 0.5, 0.5),
			CFrame.new(0, lidY + 0.5, 0) * CFrame.Angles(0, math.rad(45), 0) * CFrame.Angles(math.rad(45), 0, math.rad(35.26)),
			hex("#FFD166"),
			Enum.Material.Foil
		)
		gem.Reflectance = 0.2
		cosmicFace(body, Enum.NormalId.Front, s, h)
	else
		streetFace(body, Enum.NormalId.Front, s, h)
		local top = CrateFx.surface(slab, Enum.NormalId.Top, Vector2.new(400, 400))
		inkDrop(top, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.48, 0.48), hex("#C6FF3D"), 2, false)
	end
	lid.WorldPivot = slab.CFrame
	lid.Parent = model
	model.WorldPivot = CFrame.identity
	return model
end

------------------------------------------------------------------------------------------------
-- Measuring a model (template clone or placeholder)
------------------------------------------------------------------------------------------------

local function yShare(cf: CFrame): Vector3
	return Vector3.new(math.abs(cf.RightVector.Y), math.abs(cf.UpVector.Y), math.abs(cf.LookVector.Y))
end

local function piece(part: BasePart, rest: CFrame): Piece
	return { Part = part, Rest = rest, Size = part.Size, YShare = yShare(rest), Transparency = part.Transparency }
end

local warned: { [string]: boolean } = {}

function CrateModels.measure(model: Model, crateId: string, size: number, built: boolean?): Crate?
	local body = model:FindFirstChild("Body", true)
	if body == nil or not body:IsA("BasePart") then
		body = model.PrimaryPart
	end
	local lid = model:FindFirstChild("Lid", true)
	local revealAt = model:FindFirstChild("RevealAt", true)
	local seam = model:FindFirstChild("Seam", true)
	local latch = model:FindFirstChild("Latch", true) -- (KC) optional hasp with its own hinge pivot
	if latch ~= nil and not (latch:IsA("Model") or latch:IsA("BasePart")) then
		latch = nil
	end
	if body == nil or lid == nil or not (lid:IsA("Model") or lid:IsA("BasePart")) or revealAt == nil or not revealAt:IsA("Attachment") then
		if not warned[crateId] then
			warned[crateId] = true
			warn("[Crates] CrateModels." .. crateId .. " needs Body, Lid and RevealAt; using the placeholder")
		end
		return nil
	end
	if not built then
		local footprint = model:GetAttribute("Size")
		local from = if type(footprint) == "number" and footprint > 0 then footprint else CrateModels.BaseSize
		if math.abs(size / from - 1) > 1e-3 then
			model:ScaleTo(model:GetScale() * size / from)
		end
		model:PivotTo(CFrame.identity)
	end
	local lidPivot = if lid:IsA("Model") then lid:GetPivot() else (lid :: BasePart).CFrame
	local latchPivot: CFrame? = if latch ~= nil then (latch :: PVInstance):GetPivot() else nil
	local bodyPieces: { Piece } = {}
	local lidPieces: { Piece } = {}
	local latchPieces: { Piece } = {}
	local inner = model:FindFirstChild("Inner", true)
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			CrateFx.prepare(item)
			if item == lid or item:IsDescendantOf(lid) then
				table.insert(lidPieces, piece(item, lidPivot:ToObjectSpace(item.CFrame)))
			elseif latch ~= nil and (item == latch or item:IsDescendantOf(latch)) then
				table.insert(latchPieces, piece(item, (latchPivot :: CFrame):ToObjectSpace(item.CFrame)))
			else
				table.insert(bodyPieces, piece(item, item.CFrame))
			end
		end
	end
	local reveal = (revealAt :: Attachment).WorldPosition
	if (inner == nil or not inner:IsA("BasePart")) and latch ~= nil and seam ~= nil and seam:IsA("BasePart") then
		inner = seam -- (KC) a chest: its Seam is the glowing inside once the lid swings open
	end
	if inner == nil or not inner:IsA("BasePart") then
		local made = CrateFx.part("Inner", model, Vector3.new(size * 0.86, 0.05, size * 0.86))
		made.Material = Enum.Material.Neon
		made.Transparency = 1
		made.CFrame = CFrame.new(reveal + Vector3.new(0, 0.01, 0))
		local p = piece(made, made.CFrame)
		p.Transparency = 1
		table.insert(bodyPieces, p)
		inner = made
	end
	local accent = model:GetAttribute("Accent")
	return {
		Model = model,
		CrateId = crateId,
		Size = size,
		Height = reveal.Y,
		Body = bodyPieces,
		Lid = lidPieces,
		LidRest = lidPivot,
		Seam = if seam ~= nil and seam:IsA("BasePart") then seam else nil,
		Inner = inner :: BasePart,
		RevealAt = reveal,
		Accent = if typeof(accent) == "Color3" then accent else nil,
		Built = built == true,
		LidHinge = (lid :: PVInstance):GetPivot(),
		Latch = latchPieces,
		LatchHinge = latchPivot,
	}
end

function CrateModels.build(crateId: string, size: number, templates: Instance?): Crate
	local folder = templates or ReplicatedStorage:FindFirstChild(CrateModels.TemplatesName)
	local template = if folder ~= nil then folder:FindFirstChild(crateId) else nil
	if template ~= nil and template:IsA("Model") then
		local copy = template:Clone()
		local crate = CrateModels.measure(copy, crateId, size, false)
		if crate ~= nil then
			return crate
		end
		copy:Destroy()
	end
	return CrateModels.measure(CrateModels.placeholder(crateId, size), crateId, size, true) :: Crate
end

return table.freeze(CrateModels)
