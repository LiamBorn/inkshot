--!strict
--[[
	SplattedScreenParts (2026-11-13, audit client_ui_hud#61) — the death screen's drawing helpers and numbers, ONE
	copy for its two binders: SplattedScreenV2 (the InkShot / Final death screen, live) and SplattedScreenV1 (the
	parked rollback binder: the Deathscreen and Group 310 templates). V2 carried a copy of V1's (~375 lines,
	"unchanged except where marked"), so a fix in one file could miss the other; both now require this module.
	Template plumbing: uiScale, setTexts, guiChild / imageChild / textChild, panel. The border drips: hashUnit,
	splitDrip, collectDrips, makeFalls, placeDrip, placeFall, dropFall. The flood: fade, setFlood (`gooLayouts`: the
	layouts whose flood panels take the goo feather; V1 passes Deathscreen, V2 Deathscreen + InkShot, as each file had
	it). The splat: resetSplat, fallingCount, paint.
	The helpers are V2's copies verbatim (V1's plus V2's marks: a drip's Column / Ride and the wave's optional `ride`,
	which V1 never passes, so V1 draws exactly as before). The numbers both binders drew with (a copy in each file)
	are here and exported for them. Pure drawing: no state of its own.
]]

local Fade = require(script.Parent.Parent.Parent.UI.Fade)
local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.UI.InkSplat)
local Theme = require(script.Parent.Parent.Parent.Theme)

local COLOR = Theme.Color
local TIME = Theme.Time
local DESIGN_W, DESIGN_H = 1920, 1080

local OFF_SCREEN = 2 -- goo-frame scale at which the frame lies entirely outside the screen
local BASE_SHADE = 204 / 255 -- the template ink's base grey (border edges): the solid panels match it
local FEATHER = 0.035 -- screen fraction over which the solid panels fade into the scaled frame's edge
local GOO_FEATHER = 0.015 -- the flood panels' soft edge at full size (thinner than the frame's band)
local READY_SOUND = "SpecialReady" -- (Chat 40) AudioConfig cue (sparkle) when the button turns green
local PRESS_TIME = 0.3
local PENDING_TIMEOUT = 2 -- an unanswered RESPAWN NOW re-arms after this long
-- Drips: length (design px) = speed * (t - start); speed scales with the authored drip length.
local DRIP_SPEED = 0.38 -- authored lengths per second
local DRIP_MIN_SPEED, DRIP_MAX_SPEED = 22, 90 -- design px per second
local DRIP_MAX_STRETCH = 2.8 -- longest drip = this many authored lengths
local DRIP_MAX_LENGTH = 540 -- design px (half the screen height)
local SPLAT_HIT_VALLEY = 0.217 -- the hit's art (Splat1): its narrowest valley, of its picture (it covers the corners)
local SPLAT_GLASS_AT, SPLAT_GLASS_COUNT = 0.1, 16 -- droplets fly in from the border and stick to the glass
local SPLAT_CARD_DROPS_AT = 0.2 -- the card's splat throws its droplets
local READY_GREEN = Color3.fromRGB(88, 232, 110) -- RESPAWN NOW's ready droplets
local DROP_SPEED, DROP_GRAVITY = 0.05, 1.3 -- screen heights per s as it lets go / per s^2

export type DripParts = { Top: ImageLabel, Stem: ImageLabel, Bottom: ImageLabel, Rows: number, From: number, To: number }

export type Drip = {
	Image: ImageLabel,
	Ratio: UIAspectRatioConstraint?,
	RestRatio: number,
	RestSize: UDim2,
	Anchor: Vector2,
	Length: number, -- authored length, design px
	Speed: number, -- design px per second
	Start: number, -- seconds after the splat
	MaxStretch: number,
	Parts: DripParts?,
	Shown: number, -- last applied length factor (-1 = never)
	RestPosition: UDim2,
	Grow: number?, -- (2026-10-07) Deathscreen drips: design px they stretch by until the respawn (hang as drawn first)
	Bulb: number, -- (2026-10-09) last applied size of its tip drop (1 = as drawn)
	Key: number, -- (2026-10-09) 0..1 from its name (a tint picture and its Shine share it): the drip's own rhythm
	Fall: ImageLabel?, -- (2026-10-09) its drop once it lets go: a round droplet that falls (Splat style)
	FallRatio: UIAspectRatioConstraint?, -- the falling drop's shape (it stretches as it speeds up)
	FallAspect: number,
	Column: number, -- (2026-10-21, M14) design px x of its centre: it rides the top edge's wave there (V2)
	Ride: number, -- (2026-10-21, M14) the wave's offset it was last placed with (design px down; V1: always 0)
}

-- A binder's View (each binder has its own type): these helpers read only the parts they name.
type View = any

-- (2026-10-09) How far (screen heights) a let-go drop has fallen `age` seconds later, and its speed.
local function dropFall(age: number): (number, number)
	return DROP_SPEED * age + 0.5 * DROP_GRAVITY * age * age, DROP_SPEED + DROP_GRAVITY * age
end

------------------------------------------------------------------------------------------------

local function uiScale(parent: Instance, name: string): UIScale
	local existing = parent:FindFirstChild(name)
	if existing ~= nil and existing:IsA("UIScale") then
		return existing
	end
	local scale = Instance.new("UIScale")
	scale.Name = name
	scale.Parent = parent
	return scale
end

local function setTexts(container: Instance?, text: string)
	if container == nil then
		return
	end
	if container:IsA("TextLabel") then
		container.Text = text
	elseif container:IsA("TextButton") then
		container.Text = text
	end
	for _, descendant in container:GetDescendants() do
		if descendant:IsA("TextLabel") then
			descendant.Text = text
		end
	end
end

local function guiChild(parent: Instance?, name: string, recursive: boolean?): GuiObject?
	local found = if parent ~= nil then parent:FindFirstChild(name, recursive == true) else nil
	return if found ~= nil and found:IsA("GuiObject") then found else nil
end

local function imageChild(parent: Instance?, name: string): ImageLabel?
	local found = if parent ~= nil then parent:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("ImageLabel") then found else nil
end

local function textChild(parent: Instance?, name: string): TextLabel?
	local found = if parent ~= nil then parent:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("TextLabel") then found else nil
end

-- A solid flood panel outside the scaled frame; its gradient fades it into the frame's edge
-- (`rotation` points from the screen edge toward the centre).
local function panel(parent: Instance, name: string, anchor: Vector2, position: UDim2, z: number, rotation: number): (Frame, UIGradient)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = COLOR.BravoFallback
	frame.AnchorPoint = anchor
	frame.Position = position
	frame.Size = UDim2.fromScale(0, 0)
	frame.ZIndex = z
	frame.Visible = false
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	gradient.Parent = frame
	frame.Parent = parent
	return frame, gradient
end

local function hashUnit(index: number, salt: number): number
	local x = math.sin(index * 12.9898 + salt * 78.233) * 43758.5453
	return x - math.floor(x)
end

-- Splits a drip into a fixed top, a stretchable stem and a fixed drop (same image, ImageRect parts).
local function splitDrip(image: ImageLabel): DripParts?
	local size = image:GetAttribute("PixelSize")
	local from = image:GetAttribute("StretchFrom")
	local to = image:GetAttribute("StretchTo")
	if typeof(size) ~= "Vector2" or type(from) ~= "number" or type(to) ~= "number" then
		return nil
	end
	local width, rows = math.floor(size.X), math.floor(size.Y)
	if width <= 0 or rows <= 0 or from < 0 or to <= from or to > rows then
		return nil
	end
	local function part(name: string, offset: number, height: number): ImageLabel
		local piece = Instance.new("ImageLabel")
		piece.Name = name
		piece.BackgroundTransparency = 1
		piece.Image = image.Image
		piece.ImageColor3 = image.ImageColor3
		piece.ImageRectOffset = Vector2.new(0, offset)
		piece.ImageRectSize = Vector2.new(width, height)
		piece.ScaleType = Enum.ScaleType.Stretch
		piece.ZIndex = image.ZIndex
		if image:GetAttribute("NoTint") == true then
			piece:SetAttribute("NoTint", true) -- (2026-10-07) a drip's Shine stays white
		end
		piece.Parent = image
		return piece
	end
	local parts: DripParts = {
		Top = part("InkTop", 0, math.max(from, 1)),
		Stem = part("InkStem", from, to - from),
		Bottom = part("InkDrop", to, rows - to),
		Rows = rows,
		From = from,
		To = to,
	}
	parts.Top.Visible = from > 0
	image.ImageTransparency = 1
	return parts
end

local function collectDrips(frame: GuiObject): { Drip }
	local drips: { Drip } = {}
	local folder = frame:FindFirstChild("Drips")
	if folder == nil then
		return drips
	end
	local list = folder:GetChildren()
	table.sort(list, function(a, b)
		return a.Name < b.Name
	end)
	for index, image in list do
		if not image:IsA("ImageLabel") then
			continue
		end
		local ratio = image:FindFirstChildOfClass("UIAspectRatioConstraint")
		local designHeight = image:GetAttribute("DH")
		local length = if type(designHeight) == "number" then designHeight else image.Size.Y.Scale * DESIGN_H + image.Size.Y.Offset
		-- (2026-10-07) a Deathscreen drip (attribute Grow) has no aspect constraint: it stretches with the screen like
		-- the border tiles it was cut from
		local grow = image:GetAttribute("Grow")
		local start = image:GetAttribute("Start")
		local growing = type(grow) == "number" and grow > 0
		local parts = if ratio ~= nil or growing then splitDrip(image) else nil
		local speed = math.clamp(length * DRIP_SPEED, DRIP_MIN_SPEED, DRIP_MAX_SPEED) * (0.85 + 0.3 * hashUnit(index, 1))
		-- (2026-10-09) the drip's own rhythm from its name (a tint picture and its "…Shine" share it), and a copy of
		-- its drop that lets go and falls (Splat motion)
		local base = string.gsub(image.Name, "Shine$", "")
		local code = 0
		for position = 1, #base do
			code = (code * 31 + string.byte(base, position)) % 1000003
		end
		table.insert(drips, {
			Image = image,
			Ratio = ratio,
			RestRatio = if ratio ~= nil then ratio.AspectRatio else 1,
			RestSize = image.Size,
			Anchor = image.AnchorPoint,
			Length = length,
			Speed = speed,
			Start = if type(start) == "number" then start else TIME.FloodSurge + 0.25 * hashUnit(index, 2),
			MaxStretch = if growing
				then 1 + (grow :: number) / math.max(length, 1)
				elseif parts ~= nil then math.max(1, math.min(DRIP_MAX_STRETCH, DRIP_MAX_LENGTH / math.max(length, 1)))
				else 1,
			Parts = parts,
			Shown = -1,
			RestPosition = image.Position,
			Grow = if growing then grow :: number else nil,
			Bulb = 1,
			Key = code / 1000003,
			Fall = nil,
			FallRatio = nil,
			FallAspect = 1,
			-- (2026-10-21, M14) its column on the top edge (the strips' Along: design px)
			Column = (image.Position.X.Scale + (0.5 - image.AnchorPoint.X) * image.Size.X.Scale) * DESIGN_W,
			Ride = 0,
		})
	end
	return drips
end

-- (2026-10-09) Each Deathscreen drip's let-go drop: a round droplet in the card's own droplet art (its tint picture
-- for a tint drip, its white highlight for a drip's Shine), so a falling drop is round, not a cut-off slice.
local FALL_WIDTH = 0.9 -- of the drip picture's width (its bulb is 0.6-0.85 of it; the droplet art fills ~93 %)
local function makeFalls(drips: { Drip }, droplet: ImageLabel?)
	if droplet == nil then
		return
	end
	local shine = droplet:FindFirstChild("Shine")
	local constraint = droplet:FindFirstChildOfClass("UIAspectRatioConstraint")
	local aspect = if constraint ~= nil and constraint.AspectRatio > 0 then constraint.AspectRatio else 29 / 30
	for _, drip in drips do
		if drip.Grow == nil or drip.Parts == nil then
			continue
		end
		local noTint = drip.Image:GetAttribute("NoTint") == true
		local art = if noTint then (if shine ~= nil and shine:IsA("ImageLabel") then shine else nil) else droplet
		if art == nil then
			continue
		end
		local piece = Instance.new("ImageLabel")
		piece.Name = drip.Image.Name .. "Fall"
		piece.Archivable = false
		piece.BackgroundTransparency = 1
		piece.Image = art.Image
		piece.ImageRectOffset = art.ImageRectOffset
		piece.ImageRectSize = art.ImageRectSize
		piece.ImageColor3 = if noTint then art.ImageColor3 else drip.Image.ImageColor3
		piece.ScaleType = Enum.ScaleType.Stretch
		piece.AnchorPoint = Vector2.new(0.5, 0)
		piece.ZIndex = drip.Image.ZIndex
		piece.Visible = false
		piece:SetAttribute("FallOf", drip.Image.Name) -- (not a drip of its own)
		if noTint then
			piece:SetAttribute("NoTint", true)
		end
		local ratio = Instance.new("UIAspectRatioConstraint")
		ratio.AspectRatio = aspect
		ratio.DominantAxis = Enum.DominantAxis.Width
		ratio.Parent = piece
		piece.Parent = drip.Image.Parent
		drip.Fall = piece
		drip.FallRatio = ratio
		drip.FallAspect = aspect
	end
end

-- Length factor g: below 1 the drip slides up behind the frame; above 1 its stem stretches. (2026-10-09) `bulb`: the
-- size of its tip drop (default 1; 0 = it just let go), grown from the drop's top. (2026-10-21, M14) `ride`: design px
-- the whole drip moves down with the top edge's wave (default 0).
local function placeDrip(drip: Drip, g: number, bulb: number?, ride: number?)
	local tip = bulb or 1
	local down = ride or 0
	if math.abs(g - drip.Shown) < 1e-4 and math.abs(tip - drip.Bulb) < 1e-4 and math.abs(down - drip.Ride) < 1e-3 then
		return
	end
	drip.Shown = g
	drip.Bulb = tip
	drip.Ride = down
	local image = drip.Image
	image.Visible = g > 0
	if g <= 0 then
		return
	end
	local stretch = math.max(g, 1)
	image.AnchorPoint = Vector2.new(drip.Anchor.X, drip.Anchor.Y + math.max(0, 1 - g))
	local rest = drip.RestSize
	image.Size = UDim2.new(rest.X.Scale, rest.X.Offset, rest.Y.Scale * stretch, rest.Y.Offset * stretch)
	-- (2026-10-07) its top stays put: a centre-anchored drip moves down by half of what it grew
	local grown = (stretch - 1) * drip.Anchor.Y
	local home = drip.RestPosition
	image.Position = UDim2.new(home.X.Scale, home.X.Offset, home.Y.Scale + rest.Y.Scale * grown + down / DESIGN_H, home.Y.Offset + rest.Y.Offset * grown)
	if drip.Ratio ~= nil then
		(drip.Ratio :: UIAspectRatioConstraint).AspectRatio = drip.RestRatio / stretch
	end
	local parts = drip.Parts
	if parts ~= nil then
		local total = parts.Rows * stretch
		local top = parts.From / total
		local bottom = (parts.Rows - parts.To) / total
		parts.Top.Size = UDim2.new(1, 0, top, 1)
		parts.Stem.Position = UDim2.fromScale(0, top)
		parts.Stem.Size = UDim2.new(1, 0, 1 - top - bottom, 1)
		parts.Bottom.Position = UDim2.fromScale((1 - tip) / 2, 1 - bottom)
		parts.Bottom.Size = UDim2.fromScale(tip, bottom * tip)
		parts.Bottom.Visible = tip > 0.01
	end
end

-- (2026-10-09) A drip's let-go drop (Splat motion), `fallAge` s after it let go from a drip `reach` drawn lengths long:
-- it falls from where it hung (the drip's top stays put), stretching a little as it speeds up; gone below the screen.
-- (2026-10-21, M14) `ride`: the wave's offset (design px down) when it let go: it keeps it and falls straight.
local function placeFall(drip: Drip, fallAge: number?, reach: number, ride: number?): boolean
	local fall = drip.Fall
	local parts = drip.Parts
	if fall == nil or parts == nil then
		return false
	end
	if fallAge == nil then
		if fall.Visible then
			fall.Visible = false
		end
		return false
	end
	local rest = drip.RestSize
	local home = drip.RestPosition
	local top = home.Y.Scale - drip.Anchor.Y * rest.Y.Scale
	local drop = rest.Y.Scale * (parts.Rows - parts.To) / parts.Rows
	local fallen, speed = dropFall(fallAge)
	local y = top + rest.Y.Scale * reach - drop + fallen + (ride or 0) / DESIGN_H
	if y > 1.05 then
		if fall.Visible then
			fall.Visible = false
		end
		return false
	end
	local k = math.min(1, speed / 1.2)
	fall.Position = UDim2.fromScale(home.X.Scale + (0.5 - drip.Anchor.X) * rest.X.Scale, y)
	local width = rest.X.Scale * FALL_WIDTH * (1 - 0.12 * k)
	fall.Size = UDim2.fromScale(width, width)
	local ratio = drip.FallRatio
	if ratio ~= nil then
		ratio.AspectRatio = drip.FallAspect / (1 + 0.5 * k) -- it stretches as it speeds up
	end
	if not fall.Visible then
		fall.Visible = true
	end
	return true
end

------------------------------------------------------------------------------------------------

local function fade(view: View, root: GuiObject, amount: number)
	if view.Fades[root] == amount then
		return
	end
	view.Fades[root] = amount
	Fade.apply(root, amount)
end

-- (2026-11-13, audit client_ui_hud#61) `gooLayouts`: the layouts whose flood panels take the goo feather (the binder's)
local function setFlood(view: View, scale: number, gooLayouts: { [string]: boolean })
	view.FloodScale.Scale = math.max(scale, 0.0005)
	local band = 0.5 - 0.5 * scale -- uncovered strip outside the frame on each side (screen fraction)
	local show = band > 0.0005
	for _, frame in view.Panels do
		if frame.Visible ~= show then
			frame.Visible = show
		end
	end
	if show then
		-- The panels reach a little into the frame and fade there, so its edge never shows.
		local middle = math.max(scale, 0)
		-- (2026-10-07) the Deathscreen frame is thin: the feather shrinks with it, so it never hazes the hole
		local feather = if gooLayouts[view.Layout] == true then GOO_FEATHER * middle else FEATHER
		local depth = band + math.min(feather, band * 1.5)
		view.Panels[1].Size = UDim2.new(1, 0, depth, 2)
		view.Panels[2].Size = UDim2.new(1, 0, depth, 2)
		view.Panels[3].Size = UDim2.new(depth, 2, middle, 2)
		view.Panels[4].Size = UDim2.new(depth, 2, middle, 2)
		local solid = math.clamp(band / depth, 0.001, 0.999)
		local fadeOut = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(solid, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		for _, gradient in view.Feathers do
			gradient.Transparency = fadeOut
		end
	end
end

-- (2026-10-09) Clears the Splat motion's runtime parts (a new death starts them over; the screen hides).
local function resetSplat(view: View)
	if view.Hit ~= nil then
		(view.Hit :: ImageLabel).Visible = false
	end
	if view.Spray ~= nil then
		(view.Spray :: InkSplat.Spray):Clear()
	end
	table.clear(view.Launched)
	for _, drip in view.Drips do
		placeFall(drip, nil, 1)
	end
end

-- (2026-10-09) Border drops falling right now (Inspect).
local function fallingCount(view: View): number
	local count = 0
	for _, drip in view.Drips do
		if drip.Fall ~= nil and (drip.Fall :: ImageLabel).Visible then
			count += 1
		end
	end
	return count
end

local function paint(view: View, ink: Color3)
	for _, image in view.Images do
		image.ImageColor3 = ink
	end
	local shade = view.BaseShade
	local base = Color3.new(ink.R * shade, ink.G * shade, ink.B * shade)
	for _, frame in view.Panels do
		frame.BackgroundColor3 = base
	end
end

------------------------------------------------------------------------------------------------

local SplattedScreenParts = {
	-- the numbers both binders draw with
	DesignW = DESIGN_W,
	DesignH = DESIGN_H,
	OffScreen = OFF_SCREEN,
	BaseShade = BASE_SHADE,
	SplatHitValley = SPLAT_HIT_VALLEY,
	SplatGlassAt = SPLAT_GLASS_AT,
	SplatGlassCount = SPLAT_GLASS_COUNT,
	SplatCardDropsAt = SPLAT_CARD_DROPS_AT,
	ReadyGreen = READY_GREEN,
	ReadySound = READY_SOUND,
	PressTime = PRESS_TIME,
	PendingTimeout = PENDING_TIMEOUT,
	-- the helpers
	uiScale = uiScale,
	setTexts = setTexts,
	guiChild = guiChild,
	imageChild = imageChild,
	textChild = textChild,
	panel = panel,
	hashUnit = hashUnit,
	splitDrip = splitDrip,
	collectDrips = collectDrips,
	makeFalls = makeFalls,
	placeDrip = placeDrip,
	placeFall = placeFall,
	dropFall = dropFall,
	fade = fade,
	setFlood = setFlood,
	resetSplat = resetSplat,
	fallingCount = fallingCount,
	paint = paint,
}

return SplattedScreenParts
