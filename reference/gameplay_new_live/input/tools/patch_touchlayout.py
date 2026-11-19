import sys
p = sys.argv[1]
s = open(p).read()
def rep(old, new, count=1):
    global s
    assert s.count(old) == count, (old[:80], s.count(old))
    s = s.replace(old, new)

rep("""	INSPECT would cover the designer HUD's kill bar). findOverlaps checks it like SETTINGS ("InspectButton x ...").
	Unit-tested by Tests/CrossPlatform/TouchLayout.spec.""", """	INSPECT would cover the designer HUD's kill bar). findOverlaps checks it like SETTINGS ("InspectButton x ...").
	(2026-10-14, GameplayNew HUD; reference/gameplay_new_live/input) EMOTE and BOARD (TouchConfig.Emote / Board, when
	TouchConfig.HudExtras): below the HUD's live map card, EMOTE first; none without the card (the standalone MAP column
	has no room for them on a landscape phone under the Roblox top bar's inset, and it shows while the map is open,
	when they hide like INSPECT). findOverlaps checks them like INSPECT. Chat 14's HUD
	(InkHud) is gone, so the right-hand zones mirror the designer HUD: KillFeed is its top-right feed (the live one and
	GameplayNew's, 82 px lower, 4 rows) and the special orb column is dropped (the designer HUD has none); MELEE and
	SLIDE sit where the old 3-line feed band was.
	Unit-tested by Tests/CrossPlatform/TouchLayout.spec.""")

rep("""	InspectButton: Rect,
	ModeLabel: Rect?, -- (Chat 41) the designer HUD's mode label as passed in (layer pixels), nil = unknown""", """	InspectButton: Rect,
	-- (2026-10-14, GameplayNew) the in-round EMOTE and BOARD buttons (nil when TouchConfig.HudExtras is off)
	EmoteButton: Rect?,
	BoardButton: Rect?,
	ModeLabel: Rect?, -- (Chat 41) the designer HUD's mode label as passed in (layer pixels), nil = unknown""")

rep("""local HUD_ZONES: { [string]: ZoneSpec } = {
	-- Timer 184x84 at y 18, four 60 px badges per side (pitch 76), score pill below (to y ~146).
	TopBar = zone(Vector2.new(0.5, 0), Vector2.new(-420, 0), Vector2.new(0.5, 0), Vector2.new(420, 160)),
	-- Orb 140 at y 24, READY! pill, points pill; column 190 wide, 26 from the right; follows TopInset.
	SpecialOrb = zone(Vector2.new(1, 0), Vector2.new(-216, 0), Vector2.new(1, 0), Vector2.new(-20, 300), true),
	-- Feed pills (<= 440 wide, 40 tall, gap 8) from y 300; three lines on touch (see the handoff).
	KillFeed = zone(Vector2.new(1, 0), Vector2.new(-466, 300), Vector2.new(1, 0), Vector2.new(-20, 436)),""", """local HUD_ZONES: { [string]: ZoneSpec } = {
	-- Timer 184x84 at y 18, four 60 px badges per side (pitch 76), score pill below (to y ~146).
	TopBar = zone(Vector2.new(0.5, 0), Vector2.new(-420, 0), Vector2.new(0.5, 0), Vector2.new(420, 160)),
	-- (2026-10-14, GameplayNew) Chat 14's special orb column (x -216..-20, y 0..300 + TopInset) is gone with its HUD: the
	-- designer HUD has no orb (its Special is the SPECIAL button). Its feed band (x -466..-20, y 300..436) neither: the
	-- designer HUD's kill feed is a scale-placed column at the top right (Screen.KillFeed, 1080p x 1508-1888: the live
	-- feed at y 96 and GameplayNew's 82 px lower, 4 rows to y 394), so the zone is that, in scale of the layer.
	KillFeed = zone(Vector2.new(0.78, 0.08), Vector2.zero, Vector2.new(0.99, 0.37), Vector2.zero),""")

rep("""TouchLayout.HudZoneNames = table.freeze({
	"TopBar",
	"SpecialOrb",
	"KillFeed",""", """TouchLayout.HudZoneNames = table.freeze({
	"TopBar",
	"KillFeed",""")

rep("""	local inspectSpec = TouchConfig.Inspect -- (2026-10-10, gun inspect)
	local inspectGap = inspectSpec.Gap * hudScale
	local inspectSize = inspectSpec.Size * hudScale""", """	local inspectSpec = TouchConfig.Inspect -- (2026-10-10, gun inspect)
	local inspectGap = inspectSpec.Gap * hudScale
	local inspectSize = inspectSpec.Size * hudScale
	-- (2026-10-14, GameplayNew) EMOTE and BOARD
	local extras = TouchConfig.HudExtras == true
	local emoteGap = TouchConfig.Emote.Gap * hudScale
	local emoteSize = TouchConfig.Emote.Size * hudScale
	local boardGap = TouchConfig.Board.Gap * hudScale
	local boardSize = TouchConfig.Board.Size * hudScale""")

rep("""	local inspectButton = rectFrom(inspectMin, Vector2.new(inspectSize, inspectSize))
	local stick = TouchConfig.Stick""", """	local inspectButton = rectFrom(inspectMin, Vector2.new(inspectSize, inspectSize))
	-- (2026-10-14, GameplayNew) EMOTE then BOARD below a live minimap, left-aligned with it (beside it, the SETTINGS /
	-- INSPECT column would reach the resting move stick on phones); none without one
	local emoteButton: Rect? = nil
	local boardButton: Rect? = nil
	if extras and minimap ~= nil then
		local emote = rectFrom(Vector2.new(minimap.Min.X, minimap.Max.Y + emoteGap), Vector2.new(emoteSize, emoteSize))
		emoteButton = emote
		boardButton = rectFrom(Vector2.new(emote.Min.X, emote.Max.Y + boardGap), Vector2.new(boardSize, boardSize))
	end
	local stick = TouchConfig.Stick""")

rep("""		InspectButton = inspectButton, -- (2026-10-10, gun inspect)
		ModeLabel = label,""", """		InspectButton = inspectButton, -- (2026-10-10, gun inspect)
		EmoteButton = emoteButton, -- (2026-10-14, GameplayNew)
		BoardButton = boardButton,
		ModeLabel = label,""")

rep("""	if inspect.Min.X < 0 or inspect.Min.Y < 0 or inspect.Max.X > layout.Size.X or inspect.Max.Y > layout.Size.Y then
		table.insert(problems, "InspectButton x Screen")
	end""", """	if inspect.Min.X < 0 or inspect.Min.Y < 0 or inspect.Max.X > layout.Size.X or inspect.Max.Y > layout.Size.Y then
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
	end""")

rep("""		if TouchMath.rectsOverlap(inspect, label, gap) then -- (2026-10-10, gun inspect)
			table.insert(problems, "InspectButton x ModeLabel")
		end""", """		if TouchMath.rectsOverlap(inspect, label, gap) then -- (2026-10-10, gun inspect)
			table.insert(problems, "InspectButton x ModeLabel")
		end
		for _, extra in extras do -- (2026-10-14, GameplayNew)
			if TouchMath.rectsOverlap(extra.Rect, label, gap) then
				table.insert(problems, extra.Name .. " x ModeLabel")
			end
		end""")
open(p, "w").write(s)
print("patched")
