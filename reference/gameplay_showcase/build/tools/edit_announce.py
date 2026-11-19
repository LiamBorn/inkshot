"""2026-11-09 GameplayShowcase: the Splat look of the announcement rows (Figma Announcement/notication 1874:392).
pull/Announce.lua -> code/Announce.lua"""
import sys; sys.path.insert(0, __file__.rsplit("/", 1)[0])
from hunks_lib import apply
HUNKS = [
# header
("""	Lane B, the ability banner (N8, D13 / D14): "<Ability> ready!" when""", """	(2026-11-09, the user: "Look "GameplayShowcase" and reimport & implement ... 3. Announcement/Notification", "Tween, Animate,
	and add effects"; record reference/gameplay_showcase/build/CHANGES.md) Screen.Announce attribute Look = "Splat" (the live
	template) draws each row as the Figma Announcement/notication (GameplayShowcase 1874:392): Body > Left, Middle, Right (the
	straight lime Panel cut in three, so a longer line stretches its middle), SplatLeft / SplatRight on its two ends, Sheen;
	the words white FredokaOne, 55 Figma px, a 5 px black outline, no drop (no LineShadow), tilted with the band (-4.24 deg, less
	on a long row). Everything above still holds (the stack, the queue, coloured words, the landing, stamp, punch, drying). On
	top of it (stepSplat; numbers in Announce.Splat; Announce.bakeSplat makes the parts): the ends burst in one after the other
	with a twist, the band flashes white as it hits, a shine runs along it, the ends breathe while it holds and shrink first
	when it dries, and a chain line bursts them again. The second row is x0.6, 0.643 rows lower, so two rows still end near
	y 474, clear of the crosshair. No Look (or "Slash"): the 2026-10-29 rows.
	Lane B, the ability banner (N8, D13 / D14): "<Ability> ready!" when"""),
# numbers
("""local ROWS = 4 -- rows drawn at most: two in the stack, two drying away
""", """local ROWS = 4 -- rows drawn at most: two in the stack, two drying away
-- (2026-11-09, GameplayShowcase) the Splat look's numbers: design px in the band's own (untilted) frame. The art is the import's
-- Kit (reference/gameplay_showcase_figma_export/kit_cut): Panel1000 (stored 1000 x 138), SplatLeft / SplatRight, all white, tinted
-- with the lane's InkColor
Announce.Splat = table.freeze({
	Look = "Splat",
	RowW = 720, -- a row's box: the band and its splats (the splats' empty corners may run past it)
	RowH = 140,
	PanelW = 518.93, -- the band as drawn
	PanelH = 70,
	PanelBoxW = 521, -- its picture's box (1 px margins)
	PanelBoxH = 72,
	PicPx = Vector2.new(1000, 138), -- the Panel picture as stored
	CutPx = Vector2.new(120, 880), -- stored picture x where the ends meet the stretching middle
	Size = 55, -- Figma px: the words
	MinSize = 34, -- smaller only in a row wider than MaxW
	Pad = 61, -- design px between the words and each end of the band (DOUBLE SPLAT's 396.5 px gives the drawn 519 px band)
	MaxW = 1200,
	Outline = 5,
	Tilt = -4.236,
	SplatBox = 288, -- the splat pictures' square box
	SplatLeft = Vector2.new(-21.31, 7.49), -- its centre from the band's left end (x) and centre line (y)
	SplatRight = Vector2.new(21.76, 8.17), -- from the band's right end
	Text = Vector2.new(2.36, 2.22), -- the words' centre from the band's centre
	Ink = Color3.fromRGB(174, 241, 25), -- #AEF119
	Spot = Vector2.new(960.5, 335), -- the band's centre on screen, under the top 10
	Row2Scale = 0.6,
	Row2Alpha = 0.85,
	Row2Dy = 0.643,
	Art = table.freeze({
		Panel = "rbxassetid://112696701345644",
		SplatLeft = "rbxassetid://70566078588928",
		SplatRight = "rbxassetid://109618590879730",
	}),
})
"""),
# types
("""	Sprayed: number, -- its droplets last flew from
}
""", """	Sprayed: number, -- its droplets last flew from
	Splat: SplatParts?, -- (2026-11-09) the Splat look's ends and shine; nil: the slash
	Tilt: number, -- (2026-11-09) its turn for the line it shows (the Splat look: less on a long row)
	Flash: number, -- (2026-11-09) the white the band was last painted with (0 .. 1)
}

type SplatParts = {
	Left: GuiObject,
	Right: GuiObject,
	LeftPose: UIScale,
	RightPose: UIScale,
	Sheen: ImageLabel?,
	SheenG: UIGradient?,
	Stroke: UIStroke?,
}
"""),
("""	_dots: boolean, -- (2026-10-29) Screen.Announce's Dots: the dotted slash and the rows' spray
""", """	_dots: boolean, -- (2026-10-29) Screen.Announce's Dots: the dotted slash and the rows' spray
	_look: string, -- (2026-11-09) "Splat" (Screen.Announce's Look) / "Slash"
"""),
# fitLine
("""function Announce.fitLine(plain: string): (number, number, number)
	local size = A_SIZE * FIGMA_TEXT
""", """function Announce.fitLine(plain: string, look: string?): (number, number, number)
	if look == "Splat" then -- (2026-11-09) the words on the band, Pad clear of its ends; the band stretches, past MaxW the words shrink
		local S = Announce.Splat
		local splatSize = S.Size * FIGMA_TEXT
		local splatWidth = textWidth(plain, splatSize)
		local around = S.RowW - S.PanelW + 2 * S.Pad
		if splatWidth + around > S.MaxW then
			splatSize = math.max(S.MinSize * FIGMA_TEXT, splatSize * (S.MaxW - around) / splatWidth)
			splatWidth = textWidth(plain, splatSize)
		end
		return splatSize, splatWidth, math.max(1, (splatWidth + around) / S.RowW)
	end
	local size = A_SIZE * FIGMA_TEXT
"""),
# rowOf
("""	local stamps = { scaleOf(line, "SlamScale") }
	if shadow ~= nil then
		table.insert(stamps, scaleOf(shadow, "SlamScale"))
	end
	return {
""", """	local stamps = { scaleOf(line, "SlamScale") }
	if shadow ~= nil then
		table.insert(stamps, scaleOf(shadow, "SlamScale"))
	end
	-- (2026-11-09) the Splat look's ends and shine
	local splat: SplatParts? = nil
	local splatLeft, splatRight = guiChild(body, "SplatLeft"), guiChild(body, "SplatRight")
	if splatLeft ~= nil and splatRight ~= nil then
		local sheen = guiChild(body, "Sheen")
		splat = {
			Left = splatLeft,
			Right = splatRight,
			LeftPose = scaleOf(splatLeft, "BurstScale"),
			RightPose = scaleOf(splatRight, "BurstScale"),
			Sheen = if sheen ~= nil and sheen:IsA("ImageLabel") then sheen else nil,
			SheenG = if sheen ~= nil then sheen:FindFirstChildOfClass("UIGradient") else nil,
			Stroke = line:FindFirstChildOfClass("UIStroke"),
		}
	end
	return {
		Splat = splat,
		Tilt = unit.Rotation,
		Flash = 0,
"""),
# new
("""		_dots = root:GetAttribute(DOTS) == true,
""", """		_dots = root:GetAttribute(DOTS) == true,
		_look = if a.Rows[1].Splat ~= nil and root:GetAttribute("Look") == "Splat" then "Splat" else "Slash",
"""),
# reword
("""	local size, width, stretch = Announce.fitLine(plain)
	line.Plain, line.Rich = plain, Announce.onPlate(rich, self._a.Ink)
""", """	if self._look == "Splat" and line.Kind == "Kill" then -- (2026-11-09) the band's words are capitals, as drawn (DOUBLE SPLAT); tags stay lower case
		plain = string.upper(plain)
		rich = string.gsub(string.upper(rich), "%b<>", string.lower)
	end
	local size, width, stretch = Announce.fitLine(plain, self._look)
	line.Plain, line.Rich = plain, Announce.onPlate(rich, self._a.Ink)
"""),
# notices
("""	local rich = Goo.rich(text, nil)
	if feat == "Chain" then
""", """	local rich = Goo.rich(text, nil)
	if feat == "Notice" then -- (2026-11-09) HudCallouts' time and notification call-outs on the Splat band: the same words again are shown longer
		local capitals = string.upper(text)
		for _, shown in self._rows do
			if shown.Feat == "Notice" and shown.Plain == capitals and not shown.Leaving then
				shown.ExitAt = math.max(shown.ExitAt, now + shown.Hold)
				return
			end
		end
		for _, waiting in self._queue do
			if waiting.Feat == "Notice" and waiting.Plain == capitals then
				return
			end
		end
	end
	if feat == "Chain" then
"""),
# layout
("""-- A row laid out for `line`: the slash's middle stretched to the line's width; the words on the band's straight run,
""", """-- (2026-11-09) A Splat row laid out for `line`: the band's middle stretched to the words, a splat on each end, the words on
-- its centre line; a longer band tilts less, so its ends swing no further.
local function layoutSplatRow(row: Row, line: Line)
	local S = Announce.Splat
	local width = S.RowW * line.Stretch
	local panelW = S.PanelW + width - S.RowW
	local boxW = panelW + S.PanelBoxW - S.PanelW
	row.Unit.Size = UDim2.fromScale(line.Stretch, 1)
	local leftW = S.CutPx.X / S.PicPx.X * S.PanelBoxW
	local rightW = (S.PicPx.X - S.CutPx.Y) / S.PicPx.X * S.PanelBoxW
	local left = 0.5 - boxW / 2 / width
	local spots = {
		{ left + leftW / 2 / width, leftW / width },
		{ 0.5 + (leftW - rightW) / 2 / width, (boxW - leftW - rightW + 1.5) / width }, -- (the middle laps 0.75 px under each end: no hairline on a tilted join)
		{ 1 - left - rightW / 2 / width, rightW / width },
	}
	for index, part in row.Slices do
		local spot = spots[index]
		part.Position = UDim2.fromScale(spot[1], 0.5)
		part.Size = UDim2.fromScale(spot[2], S.PanelBoxH / S.RowH)
	end
	local parts = row.Splat :: SplatParts
	local leftEnd, rightEnd = 0.5 - panelW / 2 / width, 0.5 + panelW / 2 / width
	parts.Left.Position = UDim2.fromScale(leftEnd + S.SplatLeft.X / width, 0.5 + S.SplatLeft.Y / S.RowH)
	parts.Right.Position = UDim2.fromScale(rightEnd + S.SplatRight.X / width, 0.5 + S.SplatRight.Y / S.RowH)
	local splatSize = UDim2.fromScale(S.SplatBox / width, S.SplatBox / S.RowH)
	parts.Left.Size = splatSize
	parts.Right.Size = splatSize
	if parts.Sheen ~= nil then
		(parts.Sheen :: ImageLabel).Size = UDim2.fromScale(boxW / width, S.PanelBoxH / S.RowH)
	end
	row.Tilt = S.Tilt * math.sqrt(S.PanelW / panelW)
	row.Line.Text = line.Rich
	row.Line.Position = UDim2.fromScale(0.5 + S.Text.X / width, 0.5 + S.Text.Y / S.RowH)
	row.Line.Size = UDim2.fromScale((line.Width * 1.04 + 6) / width, line.Size / S.RowH)
	row.Line.Rotation = 0
end

-- A row laid out for `line`: the slash's middle stretched to the line's width; the words on the band's straight run,
"""),
("""local function layoutRow(row: Row, line: Line, dots: boolean?)
	row.Shown = line
	local width = ROW_W * line.Stretch
""", """local function layoutRow(row: Row, line: Line, dots: boolean?)
	row.Shown = line
	if row.Splat ~= nil then
		layoutSplatRow(row, line)
		return
	end
	local width = ROW_W * line.Stretch
"""),
# draw
("""-- A row's look `now`: its slot (the second row x0.72, 85 %, 0.84 rows lower; between while it moves) times the kill
""", """-- (2026-11-09) The Splat row's own effects, on top of what drawRow gives every row: the ends burst in one after the other with a
-- twist; the band flashes white as it hits; a shine runs along it; the ends breathe while it holds and shrink first as it
-- dries; a chain line (PunchAt) bursts them again. Reduced motion: only the ends' drying.
local function stepSplat(self: Announce, row: Row, line: Line, now: number, reduced: boolean)
	local parts = row.Splat :: SplatParts
	local ink = self._a.Ink
	-- the words' outline follows the row's size (a UIScale leaves a UIStroke's thickness alone): x0.6 in the second row
	if parts.Stroke ~= nil then
		local screen = self._root.AbsoluteSize
		local want = math.max(Announce.Splat.Outline * math.min(screen.X / DESIGN.X, screen.Y / DESIGN.Y) * row.Scale.Scale, 0.75)
		if math.abs((parts.Stroke :: UIStroke).Thickness - want) > 0.02 then
			(parts.Stroke :: UIStroke).Thickness = want
		end
	end
	local hitAt = InkSplat.scaled(BANNER_LAND.Hit)
	local from = line.At
	local punchAt = line.PunchAt
	if punchAt ~= nil and now >= punchAt then
		from = punchAt - hitAt * 0.5 -- a chain take-over: the ends go again at once
	end
	local age = now - from
	local dried = if now > line.ExitAt then math.clamp((now - line.ExitAt) / 0.25, 0, 1) else 0
	local function burst(delay: number, turn: number, pose: UIScale, part: GuiObject, phase: number)
		local t = age - delay
		local k, spin = 1, 0
		if not reduced then
			local u = math.clamp(t / 0.3, 0, 1)
			local v = u - 1
			local back = 1 + 3.2 * v * v * v + 2.2 * v * v -- out-back
			k = if t <= 0 then 0.001 else 0.25 + 0.75 * back
			spin = turn * (1 - (1 - (1 - u) ^ 3))
			if u >= 1 then
				k *= 1 + 0.025 * math.sin(now * 3.4 + phase)
			end
		end
		setScale(pose, k * (1 - 0.45 * dried))
		if math.abs(part.Rotation - spin) > 1e-3 then
			part.Rotation = spin
		end
	end
	burst(hitAt * 0.55, -24, parts.LeftPose, parts.Left, line.Seed)
	burst(hitAt * 0.85, 24, parts.RightPose, parts.Right, line.Seed + 2)
	-- the white flash as the band hits (the band and both ends, from their ink)
	local flashAge = age - hitAt
	local flash = if not reduced and flashAge >= 0 and flashAge < 0.22 then 0.7 * (1 - flashAge / 0.22) else 0
	if math.abs(flash - row.Flash) > 1e-3 then
		row.Flash = flash
		local color = ink:Lerp(WHITE, flash)
		for _, part in row.Slices do
			if part:IsA("ImageLabel") then
				part.ImageColor3 = color
			end
		end
		for _, part in { parts.Left, parts.Right } do
			if part:IsA("ImageLabel") then
				part.ImageColor3 = color
			end
		end
	end
	-- the shine along the band
	local sheen, gradient = parts.Sheen, parts.SheenG
	if sheen ~= nil then
		local u = (age - hitAt * 1.1) / 0.55
		local on = not reduced and u >= 0 and u < 1
		if sheen.Visible ~= on then
			sheen.Visible = on
		end
		if on and gradient ~= nil then
			gradient.Offset = Vector2.new(-1 + 2 * u, 0)
		end
	end
end

-- A row's look `now`: its slot (the second row x0.72, 85 %, 0.84 rows lower; between while it moves) times the kill
"""),
("""	setScale(row.Scale, scale * (1 + (ROW2_SCALE - 1) * lower))
	local position = UDim2.fromScale(0.5, 0.5 + ROW2_DY * lower)
""", """	local splat = row.Splat -- (2026-11-09) the Splat look's own second row
	local row2Scale = if splat ~= nil then Announce.Splat.Row2Scale else ROW2_SCALE
	local row2Dy = if splat ~= nil then Announce.Splat.Row2Dy else ROW2_DY
	local row2Alpha = if splat ~= nil then Announce.Splat.Row2Alpha else ROW2_ALPHA
	setScale(row.Scale, scale * (1 + (row2Scale - 1) * lower))
	local position = UDim2.fromScale(0.5, 0.5 + row2Dy * lower)
"""),
("""	local rotation = row.Home + pose.Rotation / line.Stretch -- a long row turns less: its ends swing no further
""", """	local rotation = (if splat ~= nil then row.Tilt else row.Home) + pose.Rotation / line.Stretch -- a long row turns less: its ends swing no further
"""),
("""	local shown = alpha * (1 + (ROW2_ALPHA - 1) * math.clamp(lower, 0, 1))
""", """	local shown = alpha * (1 + (row2Alpha - 1) * math.clamp(lower, 0, 1))
"""),
("""	stepRowDrops(self, row, line, now, shown, reduced)
	if not unit.Visible then
""", """	stepRowDrops(self, row, line, now, shown, reduced)
	if splat ~= nil then
		stepSplat(self, row, line, now, reduced)
	end
	if not unit.Visible then
"""),
# bake
("""------------------------------------------------------------------------------------------------
-- Frame loop
------------------------------------------------------------------------------------------------
""", """--[[
	(2026-11-09, GameplayShowcase) Rebakes a template's Screen.Announce.LaneA in the Splat look (Announce.Splat) and writes the
	Look attribute. The bound tree is the same one (Unit > PlateScale, Stretch > Plate > Body > Left, Middle, Right; Unit > Line)
	plus Body's SplatLeft, SplatRight (each with a BurstScale) and Sheen; there is no LineShadow. Lane B is left
	alone. Announce.bake(screen, "LaneA") and Look = nil bring the slash back.
]]
function Announce.bakeSplat(screen: Instance): GuiObject
	local root = screen:FindFirstChild("Announce")
	assert(root ~= nil and root:GetAttribute("BakedBy") == Announce.BakedBy, "Announce.bakeSplat: no baked Screen.Announce")
	local S = Announce.Splat
	authoring = true
	local ok, built = pcall(function(): GuiObject
		local lane = make("Frame", "LaneA", nil, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(S.Spot.X / DESIGN.X, S.Spot.Y / DESIGN.Y),
			Size = UDim2.fromScale(S.RowW / DESIGN.X, S.RowH / DESIGN.Y),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = 12,
		}, { InkColor = S.Ink })
		make("UIAspectRatioConstraint", "UIAspectRatioConstraint", lane, {
			AspectRatio = S.RowW / S.RowH,
			AspectType = Enum.AspectType.FitWithinMaxSize,
			DominantAxis = Enum.DominantAxis.Width,
		})
		local unit = box("Unit", lane, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1))
		unit.Rotation = S.Tilt
		make("UIScale", "PlateScale", unit, { Scale = 1 })
		local stretch = box("Stretch", unit, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1))
		local plate = box("Plate", stretch, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1))
		local body = box("Body", plate, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), nil, 2)
		for _, slice in {
			{ "Left", 0, S.CutPx.X },
			{ "Middle", S.CutPx.X, S.CutPx.Y - S.CutPx.X },
			{ "Right", S.CutPx.Y, S.PicPx.X - S.CutPx.Y },
		} :: { any } do
			make("ImageLabel", slice[1], body, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.3, S.PanelBoxH / S.RowH),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Image = S.Art.Panel,
				ImageColor3 = S.Ink,
				ImageRectOffset = Vector2.new(slice[2], 0),
				ImageRectSize = Vector2.new(slice[3], S.PicPx.Y),
				ScaleType = Enum.ScaleType.Stretch,
				ZIndex = 2,
			})
		end
		for _, side in { "SplatLeft", "SplatRight" } do
			local part = make("ImageLabel", side, body, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(S.SplatBox / S.RowW, S.SplatBox / S.RowH),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Image = (S.Art :: any)[side],
				ImageColor3 = S.Ink,
				ScaleType = Enum.ScaleType.Stretch,
				ZIndex = 1,
			})
			make("UIScale", "BurstScale", part, { Scale = 1 })
		end
		for index = 1, DROPS.Count do -- (the CONTRACT tree: the Dots switch's spray, hidden)
			local drop = box("Drop" .. index, plate, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(18 / S.RowW, 18 / S.RowH), nil, 1)
			drop.BackgroundTransparency = 0
			drop.BackgroundColor3 = S.Ink
			drop.Visible = false
			round(drop)
		end
		local sheen = make("ImageLabel", "Sheen", body, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(S.PanelBoxW / S.RowW, S.PanelBoxH / S.RowH),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Image = S.Art.Panel,
			ImageColor3 = WHITE,
			ImageTransparency = 0.25,
			ScaleType = Enum.ScaleType.Stretch,
			Visible = false,
			ZIndex = 3,
		})
		make("UIGradient", "UIGradient", sheen, {
			Rotation = 20,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.42, 1),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(0.58, 1),
				NumberSequenceKeypoint.new(1, 1),
			}),
		})
		local line = label("Line", unit, 4, true)
		line.TextColor3 = WHITE
		stroke(line, S.Outline, Color3.new(0, 0, 0))
		make("UIScale", "SlamScale", line, { Scale = 1 })
		return lane
	end)
	authoring = false
	if not ok then
		error(built, 2)
	end
	local lane = built :: GuiObject
	local row = rowOf(lane:FindFirstChild("Unit") :: GuiObject, false)
	assert(row ~= nil and row.Splat ~= nil, "Announce.bakeSplat: the row doesn't bind")
	local sample = "DOUBLE SPLAT"
	local size, width, stretch = Announce.fitLine(sample, "Splat")
	layoutSplatRow(row, ({ Rich = sample, Size = size, Width = width, Stretch = stretch } :: any) :: Line)
	row.Unit.Rotation = row.Tilt
	row.Line.Size = UDim2.fromScale((width * 1.04 + 6) / (S.RowW * stretch), size / S.RowH)
	local old = root:FindFirstChild("LaneA")
	lane.Visible = true
	lane.Parent = root
	if old ~= nil then
		old:Destroy()
	end
	root:SetAttribute("Look", "Splat")
	return lane
end

------------------------------------------------------------------------------------------------
-- Frame loop
------------------------------------------------------------------------------------------------
"""),
("""		Dots = self._dots,
		RowHeight = ROW_H,
""", """		Dots = self._dots,
		Look = self._look, -- (2026-11-09)
		RowHeight = if self._look == "Splat" then Announce.Splat.RowH else ROW_H,
"""),
("""	Dots: boolean, -- (2026-10-29) the dots' switch (Screen.Announce's Dots attribute; off by default)
""", """	Dots: boolean, -- (2026-10-29) the dots' switch (Screen.Announce's Dots attribute; off by default)
	Look: string, -- (2026-11-09) "Splat" / "Slash"
"""),
]
apply("Announce.lua", HUNKS)
