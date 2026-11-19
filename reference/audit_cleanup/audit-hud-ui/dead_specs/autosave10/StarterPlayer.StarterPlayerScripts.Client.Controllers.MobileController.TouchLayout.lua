--!strict
--[[
	TouchLayout — pure placement of the touch controls for one touch-layer size (the device safe
	area, in pixels): button circles, the MAP target, the stick zone and resting hint. Positions come
	from Config/TouchConfig (anchor = scale of the layer, offset/size = design units x touch scale).

	The touch scale follows the HUD (UIController Layout.computeScale(viewport, true)) so the controls
	and the HUD shrink and grow together, clamped to TouchConfig.Scale. Portrait layers lift both
	clusters by TouchConfig.Portrait.Lift.

	HudZones mirrors where the touch HUD (Chat 14, compact layout) draws its elements, in the HUD's
	own design pixels, so specs and the Studio audit can prove the controls never cover it:
	top bar, special orb column, kill feed (3 lines), minimap, crosshair + ink tank, centre banners,
	bottom prompt and kill cards. Keep it in sync with UIController/Widgets.
	(Chat 41) The wave H designer HUD's mode label is not mirrored: MobileController passes its live rect
	(ModeLabelRect, incl. the runtime goal line) and the standalone MAP column starts TouchConfig.Map.LabelGap
	below it; findOverlaps checks the controls against it ("... x ModeLabel").
	(2026-10-06) With a live minimap (the designer HUD's map card, top left on touch) the minimap is the MAP
	target and the SETTINGS button sits beside it, top-aligned (below the hidden MAP button it would cover the
	card).
	(2026-10-10, gun inspect) The INSPECT button follows SETTINGS (TouchConfig.Inspect): below it on landscape
	screens, beside it on portrait ones; beside the live map card always below it (beside it, a portrait screen's
	INSPECT would cover the designer HUD's kill bar). findOverlaps checks it like SETTINGS ("InspectButton x ...").
	(2026-10-14, GameplayNew HUD; reference/gameplay_new_live/input) EMOTE and BOARD (TouchConfig.Emote / Board, when
	TouchConfig.HudExtras): below the HUD's live map card, EMOTE first; none without the card (the standalone MAP column
	has no room for them on a landscape phone under the Roblox top bar's inset, and it shows while the map is open,
	when they hide like INSPECT). findOverlaps checks them like INSPECT. Chat 14's HUD
	(InkHud) is gone, so the right-hand zones mirror the designer HUD: KillFeed is its top-right feed (the live one and
	GameplayNew's, 82 px lower, 4 rows) and the special orb column is dropped (the designer HUD has none); MELEE and
	SLIDE sit where the old 3-line feed band was.
	Unit-tested by Tests/CrossPlatform/TouchLayout.spec.
	Owner: Chat 23 (private helper of MobileController).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TouchConfig = require(ReplicatedStorage.Shared.Config.TouchConfig)
local TouchMath = require(script.Parent.TouchMath)

export type ButtonLayout = {
	Name: string,
	Action: string,
	Center: Vector2,
	Radius: number,
	HitRadius: number,
	DragLook: boolean,
}

export type Layout = {
	Size: Vector2, -- touch layer size, pixels
	Scale: number, -- pixels per design unit for the controls
	HudScale: number, -- pixels per HUD design pixel
	Portrait: boolean,
	Buttons: { [string]: ButtonLayout },
	Order: { string }, -- hit / paint order
	Map: Rect, -- the MAP touch target (live minimap, or the standalone button)
	MapSlot: Rect, -- the HUD's compact minimap slot
	MapButton: Rect, -- the standalone MAP button drawn when no minimap is visible
	MapStandalone: boolean,
	SettingsButton: Rect, -- (Chat 39) the in-round SETTINGS button: below MAP (landscape) / beside it (portrait)
	-- (2026-10-10, gun inspect) the in-round INSPECT button: after SETTINGS (below it on landscape screens and beside
	-- the live map card, beside it on portrait ones)
	InspectButton: Rect,
	-- (2026-10-14, GameplayNew) the in-round EMOTE and BOARD buttons (nil when TouchConfig.HudExtras is off)
	EmoteButton: Rect?,
	BoardButton: Rect?,
	ModeLabel: Rect?, -- (Chat 41) the designer HUD's mode label as passed in (layer pixels), nil = unknown
	StickSplitX: number, -- touches starting left of this x drive the stick
	StickRadius: number, -- knob travel for full deflection, pixels
	BaseRadius: number,
	KnobRadius: number,
	StickIdle: Vector2, -- resting hint centre
}

export type Options = {
	HudScale: number, -- UIController Layout.computeScale(size, true)
	TopInset: number?, -- HUD TopInset, design pixels (0 when the Roblox top bar has nothing on the right)
	MinimapRect: Rect?, -- live rect of the HUD minimap frame in layer pixels, when it is visible
	-- (Chat 41) live rect of the designer HUD's mode label incl. its goal line, layer pixels
	ModeLabelRect: Rect?,
}

type ZoneSpec = { AnchorMin: Vector2, OffsetMin: Vector2, AnchorMax: Vector2, OffsetMax: Vector2, TopInset: boolean }

local TouchLayout = {}

-- Chat 14 compact HUD geometry (design px): Theme.Size + Widgets/*.luau as of the wave B merge.
local function zone(anchorMin: Vector2, offsetMin: Vector2, anchorMax: Vector2, offsetMax: Vector2, topInset: boolean?): ZoneSpec
	return { AnchorMin = anchorMin, OffsetMin = offsetMin, AnchorMax = anchorMax, OffsetMax = offsetMax, TopInset = topInset == true }
end

local HUD_ZONES: { [string]: ZoneSpec } = {
	-- Timer 184x84 at y 18, four 60 px badges per side (pitch 76), score pill below (to y ~146).
	TopBar = zone(Vector2.new(0.5, 0), Vector2.new(-420, 0), Vector2.new(0.5, 0), Vector2.new(420, 160)),
	-- (2026-10-14, GameplayNew) Chat 14's special orb column (x -216..-20, y 0..300 + TopInset) is gone with its HUD: the
	-- designer HUD has no orb (its Special is the SPECIAL button). Its feed band (x -466..-20, y 300..436) neither: the
	-- designer HUD's kill feed is a scale-placed column at the top right (Screen.KillFeed, 1080p x 1508-1888: the live
	-- feed at y 96 and GameplayNew's 82 px lower, 4 rows to y 394), so the zone is that, in scale of the layer.
	KillFeed = zone(Vector2.new(0.78, 0.08), Vector2.zero, Vector2.new(0.99, 0.37), Vector2.zero),
	-- Compact minimap slot 150x278 at (42, 84 + TopInset).
	Minimap = zone(Vector2.new(0, 0), Vector2.new(42, 84), Vector2.new(0, 0), Vector2.new(192, 362), true),
	-- Reticle (<= 90), ink tank at +70..+122 with the LOW INK label, bomb chip below.
	Crosshair = zone(Vector2.new(0.5, 0.5), Vector2.new(-120, -110), Vector2.new(0.5, 0.5), Vector2.new(200, 110)),
	-- Call-outs / banners / final countdown between 22 % and 45 % of the height.
	Banners = zone(Vector2.new(0.5, 0.22), Vector2.new(-520, 0), Vector2.new(0.5, 0.45), Vector2.new(520, 0)),
	-- Prompt pill (46 tall, 58 above the bottom, up to ~520 wide).
	Prompt = zone(Vector2.new(0.5, 1), Vector2.new(-260, -110), Vector2.new(0.5, 1), Vector2.new(260, -52)),
	-- Up to two kill cards (58 tall) 150 above the bottom.
	KillCards = zone(Vector2.new(0.5, 1), Vector2.new(-240, -280), Vector2.new(0.5, 1), Vector2.new(240, -146)),
}

TouchLayout.HudZoneNames = table.freeze({
	"TopBar",
	"KillFeed",
	"Minimap",
	"Crosshair",
	"Banners",
	"Prompt",
	"KillCards",
})

local function rectFrom(min: Vector2, size: Vector2): Rect
	return Rect.new(min, min + size)
end

-- Pixels per design unit for the controls: the HUD's touch scale clamped to TouchConfig.Scale.
function TouchLayout.touchScale(hudScale: number): number
	if not (hudScale > 0) or hudScale ~= hudScale or hudScale == math.huge then
		return TouchConfig.Scale.Min
	end
	return math.clamp(hudScale, TouchConfig.Scale.Min, TouchConfig.Scale.Max)
end

-- The HUD's compact minimap slot in layer pixels.
function TouchLayout.minimapSlot(size: Vector2, hudScale: number, topInset: number?): Rect
	local map = TouchConfig.Map
	local min = size * map.Anchor + (map.Offset + Vector2.new(0, topInset or 0)) * hudScale
	return rectFrom(min, map.Size * hudScale)
end

function TouchLayout.compute(size: Vector2, options: Options): Layout
	if not TouchMath.isFiniteVector2(size) or size.X <= 0 or size.Y <= 0 then
		error(string.format("TouchLayout.compute: size must be a positive Vector2 (got %s)", tostring(size)), 2)
	end
	local hudScale = options.HudScale
	if not (hudScale > 0) or hudScale == math.huge then
		error(string.format("TouchLayout.compute: HudScale must be > 0 (got %s)", tostring(hudScale)), 2)
	end
	local scale = TouchLayout.touchScale(hudScale)
	local portrait = size.Y > size.X
	local lift = if portrait then Vector2.new(0, -TouchConfig.Portrait.Lift) else Vector2.zero

	local buttons: { [string]: ButtonLayout } = {}
	local order: { string } = {}
	for _, name in TouchConfig.ButtonOrder do
		local spec = TouchConfig.Buttons[name]
		local radius = spec.Size / 2 * scale
		buttons[name] = {
			Name = name,
			Action = spec.Action,
			Center = size * spec.Anchor + (spec.Offset + lift) * scale,
			Radius = radius,
			HitRadius = radius + TouchConfig.HitSlop * scale,
			DragLook = spec.DragLook,
		}
		table.insert(order, name)
	end

	local slot = TouchLayout.minimapSlot(size, hudScale, options.TopInset)
	local mapTop = slot.Min.Y
	if portrait then
		mapTop = math.max(mapTop, TouchConfig.Portrait.MapMinTop * hudScale)
	end
	local mapHeight = TouchConfig.Map.ButtonHeight * hudScale
	local settingsSpec = TouchConfig.Settings
	local settingsGap = settingsSpec.Gap * hudScale
	local settingsSize = settingsSpec.Size * hudScale
	local inspectSpec = TouchConfig.Inspect -- (2026-10-10, gun inspect)
	local inspectGap = inspectSpec.Gap * hudScale
	local inspectSize = inspectSpec.Size * hudScale
	-- (2026-10-14, GameplayNew) EMOTE and BOARD
	local extras = TouchConfig.HudExtras == true
	local emoteGap = TouchConfig.Emote.Gap * hudScale
	local emoteSize = TouchConfig.Emote.Size * hudScale
	local boardGap = TouchConfig.Board.Gap * hudScale
	local boardSize = TouchConfig.Board.Size * hudScale
	-- (Chat 41) below the designer HUD's mode label (+ LabelGap) when the label shares the MAP column (the
	-- gear beside MAP included on portrait screens) and starts above the button's bottom; (2026-10-10, gun inspect)
	-- INSPECT beside the gear on portrait screens included
	local label = options.ModeLabelRect
	if label ~= nil then
		local labelGap = TouchConfig.Map.LabelGap * hudScale
		local columnMaxX = if portrait
			then slot.Max.X + settingsGap + settingsSize + inspectGap + inspectSize
			else math.max(slot.Max.X, slot.Min.X + settingsSize, slot.Min.X + inspectSize)
		local sharesColumn = label.Min.X < columnMaxX + labelGap and label.Max.X > slot.Min.X - labelGap
		if sharesColumn and label.Min.Y < mapTop + mapHeight + labelGap then
			mapTop = math.max(mapTop, label.Max.Y + labelGap)
		end
	end
	local mapButton = rectFrom(Vector2.new(slot.Min.X, mapTop), Vector2.new(slot.Width, mapHeight))
	-- (Chat 39) SETTINGS: below MAP on landscape screens, beside it on portrait ones (below it would reach
	-- the centre banners of a small portrait phone once the top bar pushes the column down); (2026-10-06)
	-- beside a live minimap, which is the MAP target then
	local minimap = options.MinimapRect
	local settingsMin = if minimap ~= nil
		then Vector2.new(minimap.Max.X + settingsGap, minimap.Min.Y)
		elseif portrait then Vector2.new(mapButton.Max.X + settingsGap, mapButton.Min.Y)
		else Vector2.new(mapButton.Min.X, mapButton.Max.Y + settingsGap)
	local settingsButton = rectFrom(settingsMin, Vector2.new(settingsSize, settingsSize))
	-- (2026-10-10, gun inspect) INSPECT after SETTINGS: below it on landscape screens, beside it on portrait ones
	-- (below, the standalone column would reach a small portrait phone's centre banners); beside a live minimap
	-- always below it (there, beside SETTINGS would cover the designer HUD's kill bar on portrait screens)
	local inspectMin = if portrait and minimap == nil
		then Vector2.new(settingsButton.Max.X + inspectGap, settingsButton.Min.Y)
		else Vector2.new(settingsButton.Min.X, settingsButton.Max.Y + inspectGap)
	local inspectButton = rectFrom(inspectMin, Vector2.new(inspectSize, inspectSize))
	-- (2026-10-14, GameplayNew) EMOTE then BOARD below a live minimap, left-aligned with it (beside it, the SETTINGS /
	-- INSPECT column would reach the resting move stick on phones); none without one
	local emoteButton: Rect? = nil
	local boardButton: Rect? = nil
	if extras and minimap ~= nil then
		local emote = rectFrom(Vector2.new(minimap.Min.X, minimap.Max.Y + emoteGap), Vector2.new(emoteSize, emoteSize))
		emoteButton = emote
		boardButton = rectFrom(Vector2.new(emote.Min.X, emote.Max.Y + boardGap), Vector2.new(boardSize, boardSize))
	end
	local stick = TouchConfig.Stick
	return {
		Size = size,
		Scale = scale,
		HudScale = hudScale,
		Portrait = portrait,
		Buttons = buttons,
		Order = order,
		Map = if minimap ~= nil then minimap else mapButton,
		MapSlot = slot,
		MapButton = mapButton,
		MapStandalone = minimap == nil,
		SettingsButton = settingsButton,
		InspectButton = inspectButton, -- (2026-10-10, gun inspect)
		EmoteButton = emoteButton, -- (2026-10-14, GameplayNew)
		BoardButton = boardButton,
		ModeLabel = label,
		StickSplitX = size.X * stick.SplitX,
		StickRadius = stick.Radius * scale,
		BaseRadius = stick.BaseSize / 2 * scale,
		KnobRadius = stick.KnobSize / 2 * scale,
		StickIdle = size * stick.IdleAnchor + (stick.IdleOffset + lift) * scale,
	}
end

--[[
	What a touch that starts at `point` lands on: a button name (the nearest centre among the hit
	circles containing the point; ties keep TouchConfig.ButtonOrder), "Map", or nil.
]]
function TouchLayout.hitTest(layout: Layout, point: Vector2, includeButtons: boolean?): string?
	if includeButtons ~= false then
		local best: string? = nil
		local bestDistance = math.huge
		for _, name in layout.Order do
			local button = layout.Buttons[name]
			local distance = (point - button.Center).Magnitude
			if distance <= button.HitRadius and distance < bestDistance then
				best = name
				bestDistance = distance
			end
		end
		if best ~= nil then
			return best
		end
	end
	local slop = TouchConfig.HitSlop * layout.Scale
	local map = layout.Map
	if TouchMath.inRect(point, Rect.new(map.Min - Vector2.new(slop, slop), map.Max + Vector2.new(slop, slop))) then
		return "Map"
	end
	return nil
end

-- Where the touch HUD draws its elements, in layer pixels (see HUD_ZONES).
function TouchLayout.hudZones(size: Vector2, hudScale: number, topInset: number?): { [string]: Rect }
	local zones: { [string]: Rect } = {}
	local inset = topInset or 0
	for name, spec in HUD_ZONES do
		local shift = if spec.TopInset then Vector2.new(0, inset) else Vector2.zero
		local min = size * spec.AnchorMin + (spec.OffsetMin + shift) * hudScale
		local max = size * spec.AnchorMax + (spec.OffsetMax + shift) * hudScale
		zones[name] = Rect.new(min, max)
	end
	return zones
end

--[[
	Every visible control that overlaps a zone (or another control, or leaves the layer): a list of
	"Control x Zone" strings, empty when the layout is clean. The MAP target sits on the minimap by
	design, so only the standalone MAP button is checked, and never against the minimap.
	`margin` (pixels) is the gap demanded between a control and a zone.
]]
function TouchLayout.findOverlaps(layout: Layout, zones: { [string]: Rect }, margin: number?): { string }
	local gap = margin or 0
	local problems: { string } = {}
	local circles: { { Name: string, Center: Vector2, Radius: number } } = {}
	for _, name in layout.Order do
		local button = layout.Buttons[name]
		table.insert(circles, { Name = name, Center = button.Center, Radius = button.Radius })
	end
	table.insert(circles, { Name = "StickIdle", Center = layout.StickIdle, Radius = layout.BaseRadius })

	local zoneNames: { string } = {}
	for name in zones do
		table.insert(zoneNames, name)
	end
	table.sort(zoneNames)

	for _, circle in circles do
		for _, zoneName in zoneNames do
			if TouchMath.circleOverlapsRect(circle.Center, circle.Radius, zones[zoneName], gap) then
				table.insert(problems, circle.Name .. " x " .. zoneName)
			end
		end
		local c, r = circle.Center, circle.Radius
		if c.X - r < 0 or c.Y - r < 0 or c.X + r > layout.Size.X or c.Y + r > layout.Size.Y then
			table.insert(problems, circle.Name .. " x Screen")
		end
	end
	for i = 1, #circles do
		for j = i + 1, #circles do
			local a, b = circles[i], circles[j]
			if (a.Center - b.Center).Magnitude < a.Radius + b.Radius then
				table.insert(problems, a.Name .. " x " .. b.Name)
			end
		end
	end
	if layout.MapStandalone then
		for _, zoneName in zoneNames do
			if zoneName ~= "Minimap" and TouchMath.rectsOverlap(layout.MapButton, zones[zoneName], gap) then
				table.insert(problems, "MapButton x " .. zoneName)
			end
		end
	end
	-- (Chat 39) the SETTINGS button sits in the old minimap slot below MAP (no minimap in wave H)
	local settings = layout.SettingsButton
	for _, zoneName in zoneNames do
		if zoneName ~= "Minimap" and TouchMath.rectsOverlap(settings, zones[zoneName], gap) then
			table.insert(problems, "SettingsButton x " .. zoneName)
		end
	end
	if TouchMath.rectsOverlap(settings, layout.MapButton, 0) then
		table.insert(problems, "SettingsButton x MapButton")
	end
	for _, circle in circles do
		if TouchMath.circleOverlapsRect(circle.Center, circle.Radius, settings, 0) then
			table.insert(problems, circle.Name .. " x SettingsButton")
		end
	end
	if settings.Min.X < 0 or settings.Min.Y < 0 or settings.Max.X > layout.Size.X or settings.Max.Y > layout.Size.Y then
		table.insert(problems, "SettingsButton x Screen")
	end
	-- (2026-10-10, gun inspect) the INSPECT button after SETTINGS: SETTINGS' checks, and never on SETTINGS, on the
	-- standalone MAP button (when drawn) or on a live minimap
	local inspect = layout.InspectButton
	for _, zoneName in zoneNames do
		if zoneName ~= "Minimap" and TouchMath.rectsOverlap(inspect, zones[zoneName], gap) then
			table.insert(problems, "InspectButton x " .. zoneName)
		end
	end
	if TouchMath.rectsOverlap(inspect, settings, 0) then
		table.insert(problems, "InspectButton x SettingsButton")
	end
	if layout.MapStandalone and TouchMath.rectsOverlap(inspect, layout.MapButton, 0) then
		table.insert(problems, "InspectButton x MapButton")
	elseif not layout.MapStandalone and TouchMath.rectsOverlap(inspect, layout.Map, 0) then
		table.insert(problems, "InspectButton x Map")
	end
	for _, circle in circles do
		if TouchMath.circleOverlapsRect(circle.Center, circle.Radius, inspect, 0) then
			table.insert(problems, circle.Name .. " x InspectButton")
		end
	end
	if inspect.Min.X < 0 or inspect.Min.Y < 0 or inspect.Max.X > layout.Size.X or inspect.Max.Y > layout.Size.Y then
		table.insert(problems, "InspectButton x Screen")
	end
	-- (2026-10-14, GameplayNew) EMOTE and BOARD: INSPECT's checks, and never on SETTINGS, INSPECT or each other
	local extras: { { Name: string, Rect: Rect } } = {}
	local emoteRect, boardRect = layout.EmoteButton, layout.BoardButton
	if emoteRect ~= nil then
		table.insert(extras, { Name = "EmoteButton", Rect = emoteRect })
	end
	if boardRect ~= nil then
		table.insert(extras, { Name = "BoardButton", Rect = boardRect })
	end
	for index, extra in extras do
		local name, rect = extra.Name, extra.Rect
		for _, zoneName in zoneNames do
			if zoneName ~= "Minimap" and TouchMath.rectsOverlap(rect, zones[zoneName], gap) then
				table.insert(problems, name .. " x " .. zoneName)
			end
		end
		if TouchMath.rectsOverlap(rect, settings, 0) then
			table.insert(problems, name .. " x SettingsButton")
		end
		if TouchMath.rectsOverlap(rect, inspect, 0) then
			table.insert(problems, name .. " x InspectButton")
		end
		for other = index + 1, #extras do
			if TouchMath.rectsOverlap(rect, extras[other].Rect, 0) then
				table.insert(problems, name .. " x " .. extras[other].Name)
			end
		end
		if layout.MapStandalone and TouchMath.rectsOverlap(rect, layout.MapButton, 0) then
			table.insert(problems, name .. " x MapButton")
		elseif not layout.MapStandalone and TouchMath.rectsOverlap(rect, layout.Map, 0) then
			table.insert(problems, name .. " x Map")
		end
		for _, circle in circles do
			if TouchMath.circleOverlapsRect(circle.Center, circle.Radius, rect, 0) then
				table.insert(problems, circle.Name .. " x " .. name)
			end
		end
		if rect.Min.X < 0 or rect.Min.Y < 0 or rect.Max.X > layout.Size.X or rect.Max.Y > layout.Size.Y then
			table.insert(problems, name .. " x Screen")
		end
	end
	-- (Chat 41) the designer HUD's mode label (live rect, when known), with the same margin as the zones
	local label = layout.ModeLabel
	if label ~= nil then
		for _, circle in circles do
			if TouchMath.circleOverlapsRect(circle.Center, circle.Radius, label, gap) then
				table.insert(problems, circle.Name .. " x ModeLabel")
			end
		end
		if layout.MapStandalone and TouchMath.rectsOverlap(layout.MapButton, label, gap) then
			table.insert(problems, "MapButton x ModeLabel")
		end
		if TouchMath.rectsOverlap(settings, label, gap) then
			table.insert(problems, "SettingsButton x ModeLabel")
		end
		if TouchMath.rectsOverlap(inspect, label, gap) then -- (2026-10-10, gun inspect)
			table.insert(problems, "InspectButton x ModeLabel")
		end
		for _, extra in extras do -- (2026-10-14, GameplayNew)
			if TouchMath.rectsOverlap(extra.Rect, label, gap) then
				table.insert(problems, extra.Name .. " x ModeLabel")
			end
		end
	end
	return problems
end

return TouchLayout
