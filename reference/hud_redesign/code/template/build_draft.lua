--!nocheck
--[[
	build_draft.lua — Gameplay HUD redesign, step M1 (reference/hud_redesign/PLAN.md §1, §3; 2026-10-11)

	Builds StarterGui.UI.Drafts.GameplayHUDScreen_Redesign: a copy of the live StarterGui.UI.GameplayHUDScreen
	(only cloned, never changed) with
	  R1  a dark pill behind each key-column row (Controls.LobbyKey / SettingsKey / InspectKey, and the hidden
	      EmoteKey / SlideKey), labels 35 -> 30 px ending at x 1834, key caps 46 -> 36 px centred at x 1860;
	  R2  Top.GoalLabel.Goal and ModeLabel.Mode 37 -> 30 px (same centre and edges), Abilities x0.85 on its bottom
	      edge (y 1066) and x centre;
	  R3  YouRing + YouRingEdge (hidden) around the Well of each of the 10 roster cards;
	  R4  Overlays.TopScrim / BottomScrim and R6 Overlays.LowHealthEdge (hidden): a full-screen frame next to
	      Screen (not under it), drawn behind it;
	  and the ScreenGui attributes Redesign = true + RedesignNote.
	Design px are 1920 x 1080; every position / size is written as Scale relative to the part's parent, every new
	GuiObject is anchored 0.5, 0.5 and carries a Note attribute; changed parts keep their old Position / Size in
	PrevPosition / PrevSize (strings) and get a RedesignNote.

	Edit mode only. Refuses to overwrite an existing draft unless called with { Rebuild = true } (which only
	replaces a draft this builder made: Redesign == true). One ChangeHistory recording around the whole build.

	Usage (Studio command bar or MCP execute_luau; serve this folder on 127.0.0.1:8871):
		local build = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:8871/build_draft.lua"))()
		print(build())                   -- builds, or refuses if the draft exists
		print(build({ Rebuild = true })) -- replaces the draft
		print(build({ DryRun = true }))  -- builds the detached copy, reports, parents nothing
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local StarterGui = game:GetService("StarterGui")

local DRAFT_NAME = "GameplayHUDScreen_Redesign"
local LIVE_NAME = "GameplayHUDScreen"
local DESIGN = Vector2.new(1920, 1080)
local TAG = "2026-10-11 HUD redesign (reference/hud_redesign/PLAN.md)"
local REDESIGN_NOTE =
	"2026-10-11 HUD redesign (reference/hud_redesign/PLAN.md): pills, label sizes, abilities x0.85, your-card ring, scrims, low-health edges"

-- R1 key column (1080 p design px)
local KEY_ROWS = { "LobbyKey", "SettingsKey", "InspectKey", "EmoteKey", "SlideKey" }
local PILL_LEFT, PILL_RIGHT, PILL_HEIGHT = 1690, 1888, 46
local PILL_INSET = 2 -- the inner white outline, like KeyBar.ModeBar.Outline
local LABEL_HEIGHT, LABEL_RIGHT = 30, 1834
local LABEL_STROKE = 2.8 -- was 3.3
local CAP_SIZE, CAP_CENTRE_X = 36, 1860
local CAP_K = CAP_SIZE / 46 -- the cap's stroke / shadow follow its size
-- R2
local GOAL_MODE_HEIGHT = 30
local GOAL_MODE_STROKE = 3.2 -- was 3.6
local ABILITIES_K = 0.85
-- R3
local RING_GROW, RING_STROKE = 9, 3.4
local EDGE_GROW, EDGE_STROKE = 14.4, 2
-- colours
local DARK = Color3.fromRGB(10, 7, 18)
local PILL_TOP, PILL_BOTTOM = Color3.fromRGB(42, 34, 70), Color3.fromRGB(21, 16, 41)
local SCRIM = Color3.fromRGB(8, 6, 20)
local LOW_HEALTH = Color3.fromRGB(170, 12, 44)
local WHITE = Color3.new(1, 1, 1)

------------------------------------------------------------------------------------------------
-- Geometry: a GuiObject's design rect, solved from its ScreenGui down (MobileController.HudGeometry's rules:
-- Scale + Offset, AnchorPoint, UISizeConstraint, UIAspectRatioConstraint)
------------------------------------------------------------------------------------------------

local function axis(dim: UDim, parent: number): number
	return dim.Scale * parent + dim.Offset
end

local function rectIn(object: GuiObject, parentPos: Vector2, parentSize: Vector2): (Vector2, Vector2)
	local size = Vector2.new(axis(object.Size.X, parentSize.X), axis(object.Size.Y, parentSize.Y))
	local limits = object:FindFirstChildOfClass("UISizeConstraint")
	if limits ~= nil then
		size = Vector2.new(
			math.clamp(size.X, limits.MinSize.X, math.max(limits.MinSize.X, limits.MaxSize.X)),
			math.clamp(size.Y, limits.MinSize.Y, math.max(limits.MinSize.Y, limits.MaxSize.Y))
		)
	end
	local aspect = object:FindFirstChildOfClass("UIAspectRatioConstraint")
	if aspect ~= nil and aspect.AspectRatio > 0 then
		local ratio = aspect.AspectRatio
		if aspect.AspectType == Enum.AspectType.ScaleWithParentSize then
			if aspect.DominantAxis == Enum.DominantAxis.Width then
				size = Vector2.new(size.X, size.X / ratio)
			else
				size = Vector2.new(size.Y * ratio, size.Y)
			end
		elseif size.Y > 0 then
			if size.X / size.Y > ratio then
				size = Vector2.new(size.Y * ratio, size.Y)
			else
				size = Vector2.new(size.X, size.X / ratio)
			end
		end
	end
	local origin = parentPos
		+ Vector2.new(axis(object.Position.X, parentSize.X), axis(object.Position.Y, parentSize.Y))
		- object.AnchorPoint * size
	return origin, size
end

-- Top-left and size in design px (the chain's top GuiObject fills the 1920 x 1080 screen).
local function rectOf(object: GuiObject): (Vector2, Vector2)
	local chain = {}
	local node = object
	while node ~= nil and node:IsA("GuiObject") do
		table.insert(chain, 1, node)
		node = node.Parent
	end
	local pos, size = Vector2.zero, DESIGN
	for _, link in chain do
		pos, size = rectIn(link, pos, size)
	end
	return pos, size
end

-- Writes `object`'s Position / Size (Scale only, anchor 0.5, 0.5) so it covers the design rect (x, y, w, h)
-- inside `parent` (the object's parent, or the parent it is about to get).
local function place(object: GuiObject, parent: GuiObject, x: number, y: number, w: number, h: number)
	local ppos, psize = rectOf(parent)
	object.AnchorPoint = Vector2.new(0.5, 0.5)
	object.Position = UDim2.fromScale((x + w / 2 - ppos.X) / psize.X, (y + h / 2 - ppos.Y) / psize.Y)
	object.Size = UDim2.fromScale(w / psize.X, h / psize.Y)
end

local function fmtRect(pos: Vector2, size: Vector2): string
	return string.format("%.1f,%.1f %.1fx%.1f", pos.X, pos.Y, size.X, size.Y)
end

------------------------------------------------------------------------------------------------
-- Look helpers (the same values UiScale writes at 1080 p, so Edit mode shows the runtime look)
------------------------------------------------------------------------------------------------

-- UiScale.pixels at factor 1: whole pixels, a non-zero value keeps at least 1 px
local function pixels(value: number): number
	if value == 0 then
		return 0
	end
	local sign = if value < 0 then -1 else 1
	return sign * math.max(1, math.round(math.abs(value)))
end

local function setStroke(stroke: UIStroke, thickness: number)
	stroke:SetAttribute("BaseThickness", thickness)
	stroke.Thickness = math.max(thickness, 0.75)
end

local function setShadow(shadow: Instance, offset: Vector2, spread: number, blur: number)
	shadow:SetAttribute("BaseOffset", offset)
	shadow:SetAttribute("BaseSpread", spread)
	shadow:SetAttribute("BaseBlur", blur)
	local s = shadow :: any
	s.Offset = UDim2.fromOffset(pixels(offset.X), pixels(offset.Y))
	local px = pixels(spread)
	s.Spread = UDim2.fromOffset(px, px)
	s.BlurRadius = UDim.new(0, pixels(blur))
end

local function remember(object: GuiObject)
	object:SetAttribute("PrevPosition", tostring(object.Position))
	object:SetAttribute("PrevSize", tostring(object.Size))
end

local function newFrame(name: string, note: string?): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = WHITE
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Active = false
	if note ~= nil then
		frame:SetAttribute("Note", note)
	end
	return frame
end

local function corner(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
	return c
end

local function stroke(parent: Instance, color: Color3, thickness: number, transparency: number, position: Enum.BorderStrokePosition?): UIStroke
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = color
	s.Transparency = transparency
	s.LineJoinMode = Enum.LineJoinMode.Round
	if position ~= nil then
		pcall(function()
			(s :: any).BorderStrokePosition = position
		end)
	end
	setStroke(s, thickness)
	s.Parent = parent
	return s
end

local function gradient(parent: Instance, rotation: number, transparency: { { number } }, colors: ColorSequence?): UIGradient
	local g = Instance.new("UIGradient")
	g.Rotation = rotation
	if colors ~= nil then
		g.Color = colors
	end
	local points = {}
	for _, point in transparency do
		table.insert(points, NumberSequenceKeypoint.new(point[1], point[2]))
	end
	g.Transparency = NumberSequence.new(points)
	g.Parent = parent
	return g
end

local function textStrokes(frame: Instance, thickness: number): number
	local count = 0
	for _, labelName in { "Shadow", "Text" } do
		local label = frame:FindFirstChild(labelName)
		local s = if label ~= nil then label:FindFirstChildOfClass("UIStroke") else nil
		if s ~= nil then
			setStroke(s, thickness)
			count += 1
		end
	end
	return count
end

-- Resizes a text frame (Frame { Shadow, Text }) to the design rect. Its Shadow / Text labels are Scale-sized
-- children, so they follow; the Shadow keeps its Scale offset (its drop shrinks with the box, 2.0 -> 1.6-1.7 px).
-- Not re-offsetting the Shadow is deliberate: GameplayScreen copies ModeLabel.Mode at runtime into the Toast (in
-- the 45 px ToastSlot), so a changed Shadow offset would move the Toast's shadow and grow the Toast's bounds that
-- Tests/CrossPlatform/TouchLayout measures.
local function refitText(frame: GuiObject, x: number, y: number, w: number, h: number)
	remember(frame)
	place(frame, frame.Parent :: GuiObject, x, y, w, h)
end

------------------------------------------------------------------------------------------------
-- The changes (on the detached copy)
------------------------------------------------------------------------------------------------

local function buildPills(screen: Frame, report: { string })
	local controls = screen:FindFirstChild("Controls") :: GuiObject
	assert(controls ~= nil, "no Screen.Controls")
	local modeBar = screen:FindFirstChild("KeyBar") and (screen :: any).KeyBar:FindFirstChild("ModeBar")
	local barShadow = if modeBar ~= nil then modeBar:FindFirstChild("UIShadow") else nil
	for _, rowName in KEY_ROWS do
		local row = controls:FindFirstChild(rowName) :: GuiObject
		assert(row ~= nil, "no Controls." .. rowName)
		assert(row:FindFirstChild("Pill") == nil, rowName .. " already has a Pill")
		local rowPos, rowSize = rectOf(row)
		local cy = rowPos.Y + rowSize.Y / 2

		-- the pill: KeyBar.ModeBar's look (dark gradient, round, dark stroke, drop shadow, faint white outline)
		local pill = newFrame(
			"Pill",
			TAG .. " R1: the row's dark pill, the bottom key bar's look (KeyBar.ModeBar), x 1690..1888, 46 px; drawn behind Label / Keycap"
		)
		pill.BackgroundColor3 = WHITE
		pill.BackgroundTransparency = 0.1
		pill.ZIndex = 0 -- Label 1, Keycap 2 (Hit 3 on LobbyKey)
		place(pill, row, PILL_LEFT, cy - PILL_HEIGHT / 2, PILL_RIGHT - PILL_LEFT, PILL_HEIGHT)
		gradient(pill, 90, { { 0, 0 }, { 1, 0 } }, ColorSequence.new(PILL_TOP, PILL_BOTTOM))
		corner(pill, UDim.new(0.5, 0))
		stroke(pill, DARK, 3, 0, Enum.BorderStrokePosition.Outer)
		local shadow: Instance
		if barShadow ~= nil then
			shadow = barShadow:Clone()
			for name in shadow:GetAttributes() do
				shadow:SetAttribute(name, nil)
			end
		else
			shadow = Instance.new("UIShadow")
		end
		shadow.Name = "UIShadow"
		local sh = shadow :: any
		sh.Color = Color3.new(0, 0, 0)
		sh.Transparency = 0.55
		sh.ZIndex = -1
		setShadow(shadow, Vector2.new(0, 4), 5, 0)
		shadow.Parent = pill
		local outline = newFrame("Outline", TAG .. " R1: the pill's faint inner outline (inset 2 px), like KeyBar.ModeBar.Outline")
		outline.Position = UDim2.fromScale(0.5, 0.5)
		local pillW, pillH = PILL_RIGHT - PILL_LEFT, PILL_HEIGHT
		outline.Size = UDim2.fromScale((pillW - 2 * PILL_INSET) / pillW, (pillH - 2 * PILL_INSET) / pillH)
		outline.ZIndex = 1
		corner(outline, UDim.new(0.5, 0))
		stroke(outline, WHITE, 2, 0.9, Enum.BorderStrokePosition.Outer)
		outline.Parent = pill

		-- the label: 30 px tall, right edge at x 1834, same width, centred on the row
		local label = row:FindFirstChild("Label") :: GuiObject
		assert(label ~= nil, rowName .. ".Label missing")
		local _, labelSize = rectOf(label)
		refitText(label, LABEL_RIGHT - labelSize.X, cy - LABEL_HEIGHT / 2, labelSize.X, LABEL_HEIGHT)
		label:SetAttribute("RedesignNote", TAG .. " R1: 35 -> 30 px tall, right edge 1828 -> 1834 (on the pill), stroke 3.3 -> 2.8")
		local strokes = textStrokes(label, LABEL_STROKE)

		-- the key cap: 36 x 36 centred at x 1860; its outline and drop shadow follow (x 36/46)
		local cap = row:FindFirstChild("Keycap") :: GuiObject
		assert(cap ~= nil, rowName .. ".Keycap missing")
		remember(cap)
		place(cap, row, CAP_CENTRE_X - CAP_SIZE / 2, cy - CAP_SIZE / 2, CAP_SIZE, CAP_SIZE)
		cap:SetAttribute("RedesignNote", TAG .. " R1: 46 -> 36 px, centred at x 1860; stroke / shadow x36/46")
		local capStroke = cap:FindFirstChildOfClass("UIStroke")
		if capStroke ~= nil then
			local base = capStroke:GetAttribute("BaseThickness")
			setStroke(capStroke, (if type(base) == "number" then base else capStroke.Thickness) * CAP_K)
		end
		for _, child in cap:GetChildren() do
			if child.ClassName == "UIShadow" then
				local offset = child:GetAttribute("BaseOffset")
				local spread = child:GetAttribute("BaseSpread")
				local blur = child:GetAttribute("BaseBlur")
				setShadow(
					child,
					(if typeof(offset) == "Vector2" then offset else Vector2.new(0, 3)) * CAP_K,
					(if type(spread) == "number" then spread else 6) * CAP_K,
					(if type(blur) == "number" then blur else 0) * CAP_K
				)
			end
		end

		pill.Parent = row
		local pp, ps = rectOf(pill)
		local lp, ls = rectOf(label)
		local kp, ks = rectOf(cap)
		table.insert(
			report,
			string.format("R1 %s: pill %s | label %s (%d strokes) | cap %s", rowName, fmtRect(pp, ps), fmtRect(lp, ls), strokes, fmtRect(kp, ks))
		)
	end
end

local function buildLabels(screen: Frame, report: { string })
	local targets = {
		{ Path = { "Top", "GoalLabel", "Goal" }, Name = "Top.GoalLabel.Goal" },
		{ Path = { "ModeLabel", "Mode" }, Name = "ModeLabel.Mode" },
	}
	for _, target in targets do
		local node: Instance = screen
		for _, part in target.Path do
			node = node:FindFirstChild(part) :: Instance
			assert(node ~= nil, "no " .. target.Name)
		end
		local frame = node :: GuiObject
		local pos, size = rectOf(frame)
		local cy = pos.Y + size.Y / 2
		refitText(frame, pos.X, cy - GOAL_MODE_HEIGHT / 2, size.X, GOAL_MODE_HEIGHT)
		frame:SetAttribute("RedesignNote", TAG .. " R2: 37 -> 30 px tall (same centre, same edges), stroke 3.6 -> 3.2")
		local strokes = textStrokes(frame, GOAL_MODE_STROKE)
		local np, ns = rectOf(frame)
		table.insert(report, string.format("R2 %s: %s -> %s (%d strokes)", target.Name, fmtRect(pos, size), fmtRect(np, ns), strokes))
	end

	local abilities = screen:FindFirstChild("Abilities") :: GuiObject
	assert(abilities ~= nil, "no Screen.Abilities")
	local pos, size = rectOf(abilities)
	local bottom, cx = pos.Y + size.Y, pos.X + size.X / 2
	local w, h = size.X * ABILITIES_K, size.Y * ABILITIES_K
	remember(abilities) -- (overwrites the 2026-10-08 PrevPosition: that one stays on the PreRedesign screen)
	place(abilities, screen, cx - w / 2, bottom - h, w, h)
	abilities:SetAttribute(
		"RedesignNote",
		TAG .. " R2: x0.85 on its bottom edge (y 1066) and x centre; TouchPosition / TouchSize unchanged (touch keeps its size)"
	)
	local np, ns = rectOf(abilities)
	local aspect = abilities:FindFirstChildOfClass("UIAspectRatioConstraint")
	table.insert(
		report,
		string.format(
			"R2 Abilities: %s -> %s (bottom %.2f, ratio %.4f vs constraint %.4f)",
			fmtRect(pos, size),
			fmtRect(np, ns),
			np.Y + ns.Y,
			ns.X / ns.Y,
			if aspect ~= nil then aspect.AspectRatio else -1
		)
	)
end

local function buildRings(screen: Frame, report: { string })
	local roster = (screen :: any).Top:FindFirstChild("Roster")
	assert(roster ~= nil, "no Top.Roster")
	local count = 0
	local sample = ""
	for _, prefix in { "LimePlayer", "MagentaPlayer" } do
		for index = 1, 5 do
			local card = roster:FindFirstChild(prefix .. index) :: GuiObject
			assert(card ~= nil, "no Roster." .. prefix .. index)
			local well = card:FindFirstChild("Well") :: GuiObject
			assert(well ~= nil, prefix .. index .. ".Well missing")
			assert(card:FindFirstChild("YouRing") == nil, prefix .. index .. " already has a YouRing")
			local wp, ws = rectOf(well)
			local c = wp + ws / 2

			-- the white ring (centred stroke: 4.5 px out from the photo's edge, 3.4 wide; the preview's ring)
			local ring = newFrame(
				"YouRing",
				TAG .. " R3: the local player's card ring (white, around the Well; GameplayScreen shows it on your card only)"
			)
			place(ring, card, c.X - (ws.X + RING_GROW) / 2, c.Y - (ws.Y + RING_GROW) / 2, ws.X + RING_GROW, ws.Y + RING_GROW)
			ring.Position = well.Position -- exactly the Well's centre (both anchored 0.5, 0.5)
			ring.ZIndex = 4 -- Well 3, Dead 5 (6 at runtime)
			ring.Visible = false
			corner(ring, UDim.new(0.5, 0))
			stroke(ring, WHITE, RING_STROKE, 0, Enum.BorderStrokePosition.Center)

			-- its dark edge, just outside the white ring
			local edge = newFrame("YouRingEdge", TAG .. " R3: the dark edge just outside YouRing (shown with it)")
			place(edge, card, c.X - (ws.X + EDGE_GROW) / 2, c.Y - (ws.Y + EDGE_GROW) / 2, ws.X + EDGE_GROW, ws.Y + EDGE_GROW)
			edge.Position = well.Position
			edge.ZIndex = 4
			edge.Visible = false
			corner(edge, UDim.new(0.5, 0))
			stroke(edge, DARK, EDGE_STROKE, 0.1, Enum.BorderStrokePosition.Center)

			ring.Parent = card
			edge.Parent = card
			count += 1
			if prefix == "LimePlayer" and index == 4 then
				local rp, rs = rectOf(ring)
				local ep, es = rectOf(edge)
				sample = string.format(" (LimePlayer4: well %s, ring %s, edge %s)", fmtRect(wp, ws), fmtRect(rp, rs), fmtRect(ep, es))
			end
		end
	end
	table.insert(report, string.format("R3 rings on %d cards%s", count, sample))
end

local function buildOverlays(draft: ScreenGui, report: { string })
	assert(draft:FindFirstChild("Overlays") == nil, "the draft already has Overlays")
	local overlays = newFrame(
		"Overlays",
		TAG .. " R4/R6: full-screen layers drawn BEHIND Screen (ZIndex 0 < Screen's 1, ZIndexBehavior Sibling): the soft scrims and the low-health edges"
	)
	overlays.Position = UDim2.fromScale(0.5, 0.5)
	overlays.Size = UDim2.fromScale(1, 1)
	overlays.ZIndex = 0

	local top = newFrame("TopScrim", TAG .. " R4: soft dark fade behind the top bar (30 % at the top edge, none by y 300)")
	top.Position = UDim2.fromScale(0.5, 150 / 1080)
	top.Size = UDim2.fromScale(1, 300 / 1080)
	top.BackgroundColor3 = SCRIM
	top.BackgroundTransparency = 0
	top.ZIndex = 1
	gradient(top, 90, { { 0, 0.70 }, { 0.55, 0.88 }, { 1, 1 } })
	top.Parent = overlays

	local bottom = newFrame("BottomScrim", TAG .. " R4: soft dark fade behind the bottom row (26 % at the bottom edge, none above y 860)")
	bottom.Position = UDim2.fromScale(0.5, 970 / 1080)
	bottom.Size = UDim2.fromScale(1, 220 / 1080)
	bottom.BackgroundColor3 = SCRIM
	bottom.BackgroundTransparency = 0
	bottom.ZIndex = 1
	gradient(bottom, 90, { { 0, 1 }, { 1, 0.74 } })
	bottom.Parent = overlays

	local edge = newFrame(
		"LowHealthEdge",
		TAG
			.. " R6: red ink edges at 30 % health or less; hidden here. Code shows it and pulses the children's BackgroundTransparency (deeper as health drops)"
	)
	edge.Position = UDim2.fromScale(0.5, 0.5)
	edge.Size = UDim2.fromScale(1, 1)
	edge.ZIndex = 2
	edge.Visible = false
	local sides = {
		{ Name = "Left", Position = UDim2.fromScale(0.09, 0.5), Size = UDim2.fromScale(0.18, 1), Rotation = 0 },
		{ Name = "Right", Position = UDim2.fromScale(0.91, 0.5), Size = UDim2.fromScale(0.18, 1), Rotation = 180 },
		{ Name = "Top", Position = UDim2.fromScale(0.5, 0.11), Size = UDim2.fromScale(1, 0.22), Rotation = 90 },
		{ Name = "Bottom", Position = UDim2.fromScale(0.5, 0.89), Size = UDim2.fromScale(1, 0.22), Rotation = 270 },
	}
	for _, side in sides do
		local band = newFrame(side.Name, TAG .. " R6: the " .. string.lower(side.Name) .. " edge's red fade (0.45 at the screen edge -> clear)")
		band.Position = side.Position
		band.Size = side.Size
		band.BackgroundColor3 = LOW_HEALTH
		band.BackgroundTransparency = 0
		band.ZIndex = 1
		gradient(band, side.Rotation, { { 0, 0.45 }, { 1, 1 } })
		band.Parent = edge
	end
	edge.Parent = overlays

	overlays.Parent = draft -- after Screen in the child order (Screen stays the first GuiObject child)
	table.insert(report, "R4/R6 Overlays: TopScrim y 0..300, BottomScrim y 860..1080, LowHealthEdge (Left/Right/Top/Bottom, hidden); ZIndex 0 behind Screen")
end

------------------------------------------------------------------------------------------------
-- Entry
------------------------------------------------------------------------------------------------

local function countNew(draft: Instance): number
	local n = 0
	for _, d in draft:GetDescendants() do
		if d:IsA("GuiObject") and type(d:GetAttribute("Note")) == "string" and string.find(d:GetAttribute("Note"), TAG, 1, true) == 1 then
			n += 1
		end
	end
	return n
end

return function(options: { Rebuild: boolean?, DryRun: boolean? }?)
	local opts = options or {}
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return "refused: no StarterGui.UI"
	end
	local live = ui:FindFirstChild(LIVE_NAME)
	local drafts = ui:FindFirstChild("Drafts")
	if live == nil or not live:IsA("ScreenGui") then
		return "refused: no StarterGui.UI." .. LIVE_NAME
	end
	if drafts == nil then
		return "refused: no StarterGui.UI.Drafts"
	end
	if live:GetAttribute("Redesign") ~= nil then
		return "refused: the live screen already carries a Redesign attribute (is the redesign live already?)"
	end
	local existing = drafts:FindFirstChild(DRAFT_NAME)
	if existing ~= nil and not opts.DryRun then
		if opts.Rebuild ~= true then
			return "refused: StarterGui.UI.Drafts." .. DRAFT_NAME .. " exists (call with { Rebuild = true } to replace it)"
		end
		if existing:GetAttribute("Redesign") ~= true then
			return "refused: the existing " .. DRAFT_NAME .. " was not made by this builder (no Redesign = true); not touching it"
		end
	end

	local report: { string } = {}
	local recording = nil
	if not opts.DryRun then
		local ok, id = pcall(function()
			return ChangeHistoryService:TryBeginRecording("HudRedesignDraft")
		end)
		recording = if ok then id else nil
		table.insert(report, "recording: " .. (if recording ~= nil then tostring(recording) else "none (TryBeginRecording returned nil)"))
	end

	local draft: ScreenGui? = nil
	local ok, problem = pcall(function()
		local copy = live:Clone() :: ScreenGui
		copy.Name = DRAFT_NAME
		copy.Enabled = false
		copy:SetAttribute("Redesign", true)
		copy:SetAttribute("RedesignNote", REDESIGN_NOTE)
		draft = copy
		local screen = copy:FindFirstChild("Screen") :: Frame
		assert(screen ~= nil and screen:IsA("Frame"), "the copy has no Screen frame")
		buildPills(screen, report)
		buildLabels(screen, report)
		buildRings(screen, report)
		buildOverlays(copy, report)
		-- every new GuiObject is centre-anchored (the user's rule)
		for _, d in copy:GetDescendants() do
			if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
				error("not centre-anchored: " .. d:GetFullName())
			end
		end
		if opts.DryRun then
			table.insert(report, "dry run: nothing parented")
			copy:Destroy()
			return
		end
		if existing ~= nil then
			existing:Destroy()
			table.insert(report, "replaced the old draft (Rebuild)")
		end
		copy.Parent = drafts
	end)
	if not ok and draft ~= nil then
		pcall(function()
			(draft :: ScreenGui):Destroy() -- nothing half-built is left behind
		end)
	end
	if recording ~= nil then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end
	if not ok then
		return "FAILED (nothing left in Drafts): " .. tostring(problem) .. "\n" .. table.concat(report, "\n")
	end
	if opts.DryRun then
		return table.concat(report, "\n")
	end
	local built = drafts:FindFirstChild(DRAFT_NAME)
	table.insert(
		report,
		string.format(
			"built %s: %d descendants (live %d), %d new noted GuiObjects, Enabled=%s",
			built and built:GetFullName() or "?",
			built and #built:GetDescendants() or -1,
			#live:GetDescendants(),
			built and countNew(built) or -1,
			built and tostring(built.Enabled) or "?"
		)
	)
	return table.concat(report, "\n")
end
