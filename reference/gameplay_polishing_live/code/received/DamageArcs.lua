--!strict
--[[
	DamageArcs — the damage-direction arcs of the in-match HUD (Chat 38, user request 2026-10-04). A runtime
	layer in the GameplayHUDScreen clone (never in the designer's template), built in code in the HUD's look:
	each arc is an ink crescent — beads of ink in the attacker's ink colour with the HUD's light-to-dark
	gradient, a dark outline (the HUD's 0a0712 strokes), a gloss highlight like the ink tank's and three ink
	drips running outward that point at the source — around the screen centre, outside the crosshair and its
	ink gauge.

	Sizes are scale-based inside a square layer of half the screen's shorter side (UiScale-like: the same look
	at every resolution, phone to 4K). Each arc is one CanvasGroup (faded as a whole: no seams where beads
	overlap) placed on the ring and rotated toward its source every frame (DamageArcModel.screenAngle from
	the camera: right for the turning third-person camera, kid or squid). Intensity (accumulated damage)
	scales the arc's size and opacity; a hit pops it. At most DamageArcModel.Max arcs (pooled instances).

		DamageArcs.new(screenRoot) -> Overlay
		:OnDamage(attackerId?, source, color, amount, now)
		:Step(frame)   frame = { Now, Camera: Camera?, Origin: Vector3?, Locate: ((id) -> Vector3?)?, Dt }
		:SetVisible(visible)   :Clear()   :Inspect()   :Destroy()
]]

local DamageArcModel = require(script.Parent.Parent.Models.DamageArcModel)
local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)

export type FrameInfo = {
	Now: number,
	Dt: number,
	Camera: Camera?,
	Origin: Vector3?, -- the local character (falls back to the camera position)
	Locate: ((combatantId: number) -> Vector3?)?, -- live positions of attackers
}

type Slot = {
	Group: CanvasGroup,
	Scale: UIScale,
	Inks: { Frame },
	Gradients: { UIGradient },
	Arc: DamageArcModel.Arc?,
	Angle: number,
	ColorKey: string,
	PopAt: number,
	Hits: number,
}

export type Overlay = {
	Layer: Frame,
	OnDamage: (self: Overlay, attackerId: number?, source: Vector3, color: Color3, amount: number, now: number) -> (),
	Step: (self: Overlay, frame: FrameInfo) -> (),
	SetVisible: (self: Overlay, visible: boolean) -> (),
	Clear: (self: Overlay) -> (),
	Inspect: (self: Overlay) -> { [string]: any },
	Destroy: (self: Overlay) -> (),
}

local DamageArcs = {}

-- Geometry in layer units (the layer is a square of side 1 = half the screen's shorter side).
DamageArcs.Geometry = table.freeze({
	LayerScale = 0.5, -- layer side as a share of the screen's shorter side
	Radius = 0.4, -- bead centres (0.2 of the shorter side: well outside the crosshair and its ink gauge)
	Span = math.rad(54), -- the crescent's angle
	Beads = 23, -- close enough for one smooth ink stroke
	BeadMin = 0.016, -- bead diameters: thin tips, thick middle
	BeadMax = 0.054,
	Outline = 0.006, -- dark rim around the ink (the HUD's outline colour)
	DripLength = 0.05, -- one drip from the middle, pointing at the source
	DripWidth = 0.018,
	DropSize = 0.025,
	DripAngles = { 0 },
	SplashAngles = { math.rad(-11), math.rad(10) }, -- two loose ink dots beside the drip
	SplashSize = 0.013,
	Margin = 0.004,
})

local G = DamageArcs.Geometry
local OUTLINE = Color3.fromRGB(10, 7, 18) -- the HUD's stroke colour (0a0712)
local WHITE = Color3.new(1, 1, 1)
local POP_TIME = 0.22
local POP_SCALE = 0.16
local SOURCE_FOLLOW = 14 -- 1/s: how fast an arc's source follows its moving attacker

type Piece = { X: number, Y: number, Size: number, Rotation: number?, Length: number?, Kind: string }

-- The crescent's pieces in ring coordinates (origin = ring centre, y down; the arc sits at the top).
local function pieces(): ({ Piece }, { Piece }, { Piece })
	local beads: { Piece } = {}
	for index = 1, G.Beads do
		local t = (index - 1) / (G.Beads - 1) -- 0..1 along the arc
		local theta = (t - 0.5) * G.Span
		local profile = math.sin(math.pi * t) ^ 0.75
		local size = G.BeadMin + (G.BeadMax - G.BeadMin) * profile
		table.insert(beads, { X = G.Radius * math.sin(theta), Y = -G.Radius * math.cos(theta), Size = size, Kind = "Bead" })
	end
	local drips: { Piece } = {}
	for _, theta in G.DripAngles do
		local length = G.DripLength
		local base = G.Radius + G.BeadMax * 0.25
		local middle = base + length / 2
		table.insert(drips, {
			X = middle * math.sin(theta),
			Y = -middle * math.cos(theta),
			Size = G.DripWidth,
			Length = length,
			Rotation = math.deg(theta),
			Kind = "Drip",
		})
		local tip = base + length
		table.insert(drips, { X = tip * math.sin(theta), Y = -tip * math.cos(theta), Size = G.DropSize, Kind = "Drop" })
	end
	-- loose ink dots just outside the stroke (a splat, not legs)
	for _, theta in G.SplashAngles do
		local r = G.Radius + G.BeadMax * 0.5 + G.SplashSize * 0.9
		table.insert(drips, { X = r * math.sin(theta), Y = -r * math.cos(theta), Size = G.SplashSize, Kind = "Drop" })
	end
	local gloss: { Piece } = {}
	for _, degrees in { -9, -2, 5 } do
		local theta = math.rad(degrees)
		local r = G.Radius + G.BeadMax * 0.2
		table.insert(gloss, { X = r * math.sin(theta), Y = -r * math.cos(theta), Size = if degrees == -2 then 0.013 else 0.009, Kind = "Gloss" })
	end
	return beads, drips, gloss
end

-- The bounding box of all pieces (with the outline and a margin), in ring coordinates.
local function boxOf(groups: { { Piece } }): (number, number, number, number)
	local left, top, right, bottom = math.huge, math.huge, -math.huge, -math.huge
	for _, list in groups do
		for _, piece in list do
			local reach = (math.max(piece.Size, piece.Length or 0) / 2) + G.Outline + G.Margin
			left = math.min(left, piece.X - reach)
			right = math.max(right, piece.X + reach)
			top = math.min(top, piece.Y - reach)
			bottom = math.max(bottom, piece.Y + reach)
		end
	end
	return left, top, right, bottom
end

local function circle(parent: Instance, name: string, piece: Piece, box: { number }, grow: number, color: Color3, z: number, transparency: number?): Frame
	local width, height = box[3] - box[1], box[4] - box[2]
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = transparency or 0
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale((piece.X - box[1]) / width, (piece.Y - box[2]) / height)
	local w = piece.Size + grow * 2
	local h = (if piece.Kind == "Drip" then (piece.Length :: number) else piece.Size) + grow * 2
	frame.Size = UDim2.fromScale(w / width, h / height)
	frame.Rotation = piece.Rotation or 0
	frame.ZIndex = z
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	frame.Parent = parent
	return frame
end

local function buildSlot(layer: Frame, index: number, beads: { Piece }, drips: { Piece }, gloss: { Piece }, box: { number }): Slot
	local width, height = box[3] - box[1], box[4] - box[2]
	local group = Instance.new("CanvasGroup")
	group.Name = "Arc" .. index
	group.BackgroundTransparency = 1
	group.BorderSizePixel = 0
	group.AnchorPoint = Vector2.new(0.5, 0.5)
	group.Size = UDim2.fromScale(width, height)
	group.Position = UDim2.fromScale(0.5, 0.5)
	group.GroupTransparency = 1
	group.Visible = false
	group.ZIndex = 1
	local scale = Instance.new("UIScale")
	scale.Parent = group
	local inks: { Frame } = {}
	local gradients: { UIGradient } = {}
	-- dark outline layer first, then the ink, then the gloss on top
	for _, list in { drips, beads } do
		for pieceIndex, piece in list do
			circle(group, "Rim" .. piece.Kind .. pieceIndex, piece, box, G.Outline, OUTLINE, 1)
		end
	end
	for _, list in { drips, beads } do
		for pieceIndex, piece in list do
			local ink = circle(group, piece.Kind .. pieceIndex, piece, box, 0, WHITE, 2)
			local gradient = Instance.new("UIGradient")
			-- light on the outer side, dark on the inner side (the HUD's shaded white art); for a drip the
			-- gradient runs along it
			local degrees = math.deg(math.atan2(piece.X, -piece.Y)) -- the piece's angle on the ring
			gradient.Rotation = if piece.Kind == "Drip" then 90 else 90 + degrees
			gradient.Parent = ink
			table.insert(inks, ink)
			table.insert(gradients, gradient)
		end
	end
	for pieceIndex, piece in gloss do
		circle(group, "Gloss" .. pieceIndex, piece, box, 0, WHITE, 3, 0.45)
	end
	group.Parent = layer
	return {
		Group = group,
		Scale = scale,
		Inks = inks,
		Gradients = gradients,
		Arc = nil,
		Angle = 0,
		ColorKey = "",
		PopAt = -math.huge,
		Hits = 0,
	}
end

local function lerpAngle(from: number, to: number, alpha: number): number
	local difference = (to - from + math.pi) % (2 * math.pi) - math.pi
	return from + difference * alpha
end

function DamageArcs.new(screenRoot: Instance): Overlay
	local layer = Instance.new("Frame")
	layer.Name = "DamageArcs"
	layer.BackgroundTransparency = 1
	layer.BorderSizePixel = 0
	layer.AnchorPoint = Vector2.new(0.5, 0.5)
	layer.Position = UDim2.fromScale(0.5, 0.5)
	layer.Size = UDim2.fromScale(G.LayerScale, G.LayerScale)
	layer.ZIndex = 0 -- under every designer HUD part
	layer.Active = false
	layer:SetAttribute("HudRuntime", true)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.Parent = layer

	local beads, drips, gloss = pieces()
	local left, top, right, bottom = boxOf({ beads, drips, gloss })
	local box = { left, top, right, bottom }
	-- the group's centre in ring coordinates (it turns about the ring centre with its arc)
	local centreX, centreY = (left + right) / 2, (top + bottom) / 2

	local model = DamageArcModel.new()
	local slots: { Slot } = {}
	for index = 1, DamageArcModel.Max do
		table.insert(slots, buildSlot(layer, index, beads, drips, gloss, box))
	end
	layer.Parent = screenRoot

	local visible = true
	local origin: Vector3? = nil
	local self = {} :: Overlay
	self.Layer = layer

	local function release(slot: Slot)
		slot.Arc = nil
		slot.Hits = 0
		if slot.Group.Visible then
			slot.Group.Visible = false
		end
	end

	function self.OnDamage(_self: Overlay, attackerId: number?, source: Vector3, color: Color3, amount: number, now: number)
		model:Add(attackerId, source, color, amount, now)
	end

	function self.Step(_self: Overlay, frame: FrameInfo)
		local now = frame.Now
		model:Step(now)
		local arcs = model:GetArcs()
		-- slots keep their arc (no jumping between slots); free slots take new arcs
		local assigned: { [DamageArcModel.Arc]: Slot } = {}
		for _, slot in slots do
			local arc = slot.Arc
			if arc ~= nil and table.find(arcs, arc) ~= nil then
				assigned[arc] = slot
			elseif arc ~= nil then
				release(slot)
			end
		end
		for _, arc in arcs do
			if assigned[arc] == nil then
				for _, slot in slots do
					if slot.Arc == nil then
						slot.Arc = arc
						slot.ColorKey = ""
						slot.Hits = 0
						assigned[arc] = slot
						break
					end
				end
			end
		end
		local camera = frame.Camera
		local from = frame.Origin or (if camera ~= nil then camera.CFrame.Position else nil)
		origin = from
		local locate = frame.Locate
		local reduced = UiFx.IsReducedMotion()
		for _, slot in slots do
			local arc = slot.Arc
			if arc == nil then
				continue
			end
			-- the source follows a moving attacker (smoothly, while the arc shows)
			if locate ~= nil and arc.AttackerId ~= nil then
				local live = locate(arc.AttackerId)
				if live ~= nil then
					arc.Source = arc.Source:Lerp(live, 1 - math.exp(-SOURCE_FOLLOW * math.max(frame.Dt, 0)))
				end
			end
			local angle = if camera ~= nil and from ~= nil then DamageArcModel.screenAngle(camera.CFrame, from, arc.Source) else nil
			local alpha = DamageArcModel.alpha(arc, now)
			if angle == nil or alpha <= 0 or not visible then
				if slot.Group.Visible then
					slot.Group.Visible = false
				end
				continue
			end
			if slot.Hits ~= arc.Hits then
				-- a new hit on this arc: pop
				slot.Hits = arc.Hits
				slot.PopAt = now
				if slot.ColorKey == "" then
					slot.Angle = angle -- a fresh arc appears where it points (no sweep)
				end
			end
			slot.Angle = lerpAngle(slot.Angle, angle, 1 - math.exp(-40 * math.max(frame.Dt, 0)))
			local key = arc.Color:ToHex()
			if key ~= slot.ColorKey then
				slot.ColorKey = key
				local sequence = UiFx.ShadeSequence(arc.Color, 0.3)
				for _, gradient in slot.Gradients do
					gradient.Color = sequence
				end
			end
			local group = slot.Group
			local a = slot.Angle
			local cos, sin = math.cos(a), math.sin(a)
			group.Position = UDim2.fromScale(0.5 + centreX * cos - centreY * sin, 0.5 + centreX * sin + centreY * cos)
			group.Rotation = math.deg(a)
			-- intensity: size and opacity; a hit pops it (not with reduced motion)
			local pop = if reduced then 0 else math.clamp(1 - (now - slot.PopAt) / POP_TIME, 0, 1)
			slot.Scale.Scale = 0.82 + 0.3 * arc.Intensity + POP_SCALE * pop * pop
			group.GroupTransparency = 1 - alpha * (0.5 + 0.5 * arc.Intensity)
			if not group.Visible then
				group.Visible = true
			end
		end
	end

	function self.SetVisible(_self: Overlay, shown: boolean)
		if visible == shown then
			return
		end
		visible = shown
		layer.Visible = shown
	end

	function self.Clear(_self: Overlay)
		model:Clear()
		for _, slot in slots do
			release(slot)
		end
	end

	function self.Inspect(_self: Overlay): { [string]: any }
		local rows = {}
		for _, slot in slots do
			local arc = slot.Arc
			if arc ~= nil and slot.Group.Visible then
				table.insert(rows, {
					Key = arc.Key,
					Angle = math.floor(math.deg(slot.Angle) + 0.5),
					Intensity = math.floor(arc.Intensity * 100 + 0.5) / 100,
					Transparency = math.floor(slot.Group.GroupTransparency * 100 + 0.5) / 100,
					Color = arc.Color:ToHex(),
				})
			end
		end
		return { Count = #rows, Arcs = rows, Visible = visible, Origin = if origin ~= nil then tostring(origin) else nil }
	end

	function self.Destroy(_self: Overlay)
		layer:Destroy()
	end

	return self
end

return DamageArcs
