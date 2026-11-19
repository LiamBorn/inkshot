--!strict
--[[
	MinimapView — the corner minimap content mounted into the HUD slot with
	UIController:MountMinimap (INKWAVE 53b9aa3 src/game/minimap.js, src/ui/hud.js:1137-1158;
	Reference/INKWAVE_Systems.md §8.1): the shared turf raster (own base at the bottom, aspect kept),
	spawn pad discs, Super Jump landing marks, teammates, enemies that are not swimming (INKWAVE draws
	them), and the local player as an arrow turned to its facing. Splatted combatants are not drawn.
	(2026-10-06, user request) A root with the attribute Fill = true (the match HUD's map card) shows the whole
	map stretched over its slot instead of letterboxed at the map's aspect (Tidewater: 0.57 in a 0.62 screen).
	Owner: Chat 13 (private helper of MapController).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local JumpMarkers = require(script.Parent.JumpMarkers)
local MapProjection = require(script.Parent.MapProjection)

type Projection = MapProjection.Projection
type Mark = JumpMarkers.Mark

local INK = Color3.fromRGB(24, 20, 34)
local WHITE = Color3.new(1, 1, 1)
local MAX_DOTS = 12
local MAX_MARKS = 6
local PAD_DISC_FACTOR = 0.62

export type Dot = {
	Position: Vector3,
	Color: Color3,
	Ally: boolean,
}

export type PadInfo = { Position: Vector3, Color: Color3 }

export type MinimapFrame = {
	Projection: Projection,
	SelfWorld: Vector3?,
	SelfFacing: Vector3?,
	TeamColor: Color3,
	Dots: { Dot },
	Pads: { PadInfo },
	Marks: { Mark },
	ServerNow: number,
}

export type MinimapView = {
	Root: Frame,
	SetRaster: (self: MinimapView, content: GuiObject?) -> (),
	Update: (self: MinimapView, frame: MinimapFrame) -> (),
	Destroy: (self: MinimapView) -> (),
}

local MinimapView = {}

local function new(className: string, props: { [string]: any }): any
	local instance = Instance.new(className)
	local parent = props.Parent
	for key, value in props do
		if key ~= "Parent" then
			(instance :: any)[key] = value
		end
	end
	if parent ~= nil then
		instance.Parent = parent
	end
	return instance
end

local function round(parent: Instance)
	new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = parent })
end

function MinimapView.new(): MinimapView
	local root = new("Frame", {
		Name = "InkMinimap",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
	}) :: Frame
	-- the fitted map rect (aspect of the raster), centred in the slot. Scale units only: the HUD slot
	-- sits under a UIScale, so offsets computed from AbsoluteSize would be scaled twice.
	local fit = new("Frame", {
		Name = "Fit",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = root,
	}) :: Frame
	local aspectConstraint = new("UIAspectRatioConstraint", {
		AspectRatio = 1,
		AspectType = Enum.AspectType.FitWithinMaxSize,
		DominantAxis = Enum.DominantAxis.Width,
		Parent = fit,
	}) :: UIAspectRatioConstraint
	local rasterHolder = new("Frame", {
		Name = "Turf",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 2,
		Parent = fit,
	}) :: Frame
	local pads: { Frame } = {}
	for i = 1, 4 do
		local disc = new("Frame", {
			Name = "Pad" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 0.4,
			Visible = false,
			ZIndex = 3,
			Parent = fit,
		}) :: Frame
		round(disc)
		table.insert(pads, disc)
	end
	local marks: { Frame } = {}
	for i = 1, MAX_MARKS do
		local ring = new("Frame", {
			Name = "Mark" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Visible = false,
			ZIndex = 4,
			Parent = fit,
		}) :: Frame
		round(ring)
		new("UIStroke", { Thickness = 2, Color = WHITE, Parent = ring })
		table.insert(marks, ring)
	end
	local dots: { Frame } = {}
	for i = 1, MAX_DOTS do
		local dot = new("Frame", {
			Name = "Dot" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(9, 9),
			Visible = false,
			ZIndex = 5,
			Parent = fit,
		}) :: Frame
		round(dot)
		new("UIStroke", { Thickness = 1.5, Color = WHITE, Parent = dot })
		table.insert(dots, dot)
	end
	local arrow = new("Frame", {
		Name = "You",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(20, 20),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 7,
		Parent = fit,
	}) :: Frame
	for _, side in { -1, 1 } do
		local arm = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, side * 3.5, 0, 2),
			Size = UDim2.fromOffset(4, 15),
			Rotation = -side * 28, -- "/\": the arrow points up at Rotation 0
			BackgroundColor3 = WHITE,
			BorderSizePixel = 0,
			ZIndex = 8,
			Parent = arrow,
		})
		new("UICorner", { CornerRadius = UDim.new(0, 2), Parent = arm })
		new("UIStroke", { Thickness = 1.5, Color = INK, Parent = arm })
	end

	local view: MinimapView
	view = {
		Root = root,
		SetRaster = function(_self: MinimapView, content: GuiObject?)
			for _, child in rasterHolder:GetChildren() do
				child.Parent = nil
			end
			if content ~= nil then
				content.Size = UDim2.fromScale(1, 1)
				content.Position = UDim2.fromScale(0, 0)
				content.ZIndex = 2
				content.Parent = rasterHolder
			end
		end,

		Update = function(_self: MinimapView, frame: MinimapFrame)
			local projection = frame.Projection
			local aspect = projection.Width / projection.Height
			if math.abs(aspectConstraint.AspectRatio - aspect) > 1e-4 then
				aspectConstraint.AspectRatio = aspect
			end
			-- (2026-10-06) Fill: no letterbox, the map covers the whole slot
			local holder: Instance? = if root:GetAttribute("Fill") == true then nil else fit
			if aspectConstraint.Parent ~= holder then
				aspectConstraint.Parent = holder
			end
			-- sizes as fractions of the fitted map (studs across / down)
			local studsWide = projection.Width / projection.PixelsPerStud
			local studsTall = projection.Height / projection.PixelsPerStud
			local function circle(radius: number): UDim2
				return UDim2.fromScale(2 * radius / studsWide, 2 * radius / studsTall)
			end

			for i, disc in pads do
				local pad = frame.Pads[i]
				if pad == nil then
					disc.Visible = false
					continue
				end
				local u, v = MapProjection.worldToUv(projection, pad.Position)
				disc.Position = UDim2.fromScale(u, v)
				disc.Size = circle(PlayerConfig.SpawnBarrierRadius * PAD_DISC_FACTOR)
				disc.BackgroundColor3 = pad.Color
				disc.Visible = true
			end

			for i, ring in marks do
				local mark = frame.Marks[i]
				if mark == nil then
					ring.Visible = false
					continue
				end
				local u, v = MapProjection.worldToUv(projection, mark.Position)
				local pulse = 0.5 + 0.5 * math.sin((frame.ServerNow - mark.StartTime) * 10)
				ring.Position = UDim2.fromScale(u, v)
				ring.Size = circle(PlayerConfig.SuperJump.MarkerRadius * (0.8 + 0.4 * pulse))
				local stroke = ring:FindFirstChildOfClass("UIStroke")
				if stroke ~= nil then
					stroke.Color = mark.Color
				end
				ring.Visible = true
			end

			for i, dotFrame in dots do
				local dot = frame.Dots[i]
				if dot == nil then
					dotFrame.Visible = false
					continue
				end
				local u, v = MapProjection.worldToUv(projection, dot.Position)
				dotFrame.Position = UDim2.fromScale(u, v)
				dotFrame.BackgroundColor3 = dot.Color
				local size = if dot.Ally then 9 else 8
				dotFrame.Size = UDim2.fromOffset(size, size)
				local stroke = dotFrame:FindFirstChildOfClass("UIStroke")
				if stroke ~= nil then
					stroke.Color = if dot.Ally then WHITE else INK
				end
				dotFrame.Visible = u >= 0 and u <= 1 and v >= 0 and v <= 1
			end

			local selfWorld = frame.SelfWorld
			arrow.Visible = selfWorld ~= nil
			if selfWorld ~= nil then
				local u, v = MapProjection.worldToUv(projection, selfWorld)
				arrow.Position = UDim2.fromScale(u, v)
				local facing = frame.SelfFacing
				if facing ~= nil then
					arrow.Rotation = math.deg(MapProjection.directionAngle(projection, facing))
				end
			end
		end,

		Destroy = function(_self: MinimapView)
			root:Destroy()
		end,
	}
	return view
end

return MinimapView
