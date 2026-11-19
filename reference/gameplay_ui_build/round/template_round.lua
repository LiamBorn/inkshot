--[[
	template_round.lua — the FinalV5 build, piece E "round" (reference/gameplay_ui_build/CONTRACT.md; record
	round/CHANGES.md). Idempotent: deletes and rebuilds only the parts it owns in StarterGui.UI.Drafts.GameplayHUDScreen_FinalV5,
	and (re)writes its attributes. Paste into execute_luau (Edit). Coordinates are the GameplayShowcase board's design px
	(1920 x 1080).

	Owns:
	  Screen.RoundEnd        (new section) the Duel round-end words: Small ("ROUND" / "MATCH") over Big ("WON" / "LOST" /
	                         "DRAW" / "POINT": Pose UIScale, Shadow + Text with UIGradient and UIStroke 6.5). Board: Small
	                         (895, 204, 131 x 42) and Big (861, 255, 199 x 89), both centred on x 960.5; the boxes are
	                         widened (220 / 360 px) so MATCH and POINT fit at the board's 41.6 / 89.1 px (Luckiest Guy's
	                         line is 1.0 x its size: TextScaled draws them at the box height). Hidden until a round ends.
	  Screen.HitFlash        (new) E1: the white radial edge picture tinted #FF283C over the whole HUD (ZIndex 40, above
	                         every Screen child), hidden until a hit. Full screen: it stretches with the screen (no aspect lock).
	  Overlays.RoundFlash    (new) E3 / E4 under the HUD (Overlays is under Screen): Glow (#1ED769), SpeedLines, Streaks
	                         (each with a Pose UIScale where it grows), full screen, hidden until a round is won.
	  Screen.EnemyInkBorder  HitGoo = false (D4: the hit goo off; the red flash instead)
	  Screen.KillFeed        Enter = "Slide", Rows = 4, YouStrips = false, RowsScale = 1 (D7, D19, M15); the frame moves so
	                         its bottom-left corner is where the board draws the newest row's: (33, 907.3) (PositionV4 keeps
	                         the old spot; its TouchPosition is unchanged)
]]

local DRAFT = "GameplayHUDScreen_FinalV5"
local W, H = 1920, 1080
local LG = "rbxasset://fonts/families/LuckiestGuy.json"
local ART = {
	RoundGlow = "rbxassetid://134295142178160",
	RoundSpeedLines = "rbxassetid://93583207684728",
	RoundStreaks = "rbxassetid://97189296848927",
	HitFlash = "rbxassetid://86572279402622",
}

local gui = game:GetService("StarterGui").UI.Drafts:FindFirstChild(DRAFT)
assert(gui ~= nil and gui:GetAttribute("Version") == "FinalV5", "no FinalV5 draft")
local screen = gui:FindFirstChild("Screen")
local overlays = gui:FindFirstChild("Overlays")
assert(screen and overlays, "draft without Screen / Overlays")

local function make(className, props, parent)
	local instance = Instance.new(className)
	for key, value in props do
		instance[key] = value
	end
	if parent ~= nil then
		instance.Parent = parent
	end
	return instance
end

local function stroke(parent, thickness, color)
	local s = make("UIStroke", {
		Name = "Edge",
		Thickness = thickness,
		Color = color,
		LineJoinMode = Enum.LineJoinMode.Round,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
	})
	s:SetAttribute("BaseThickness", thickness)
	s.Parent = parent
	return s
end

-- a full-screen picture (stretches with the screen)
local function fullImage(name, image, color, z, parent)
	return make("ImageLabel", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Image = image,
		ImageColor3 = color,
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Stretch,
		Active = false,
		Visible = false,
		ZIndex = z,
	}, parent)
end

for _, path in { { screen, "RoundEnd" }, { screen, "HitFlash" }, { overlays, "RoundFlash" } } do
	local old = path[1]:FindFirstChild(path[2])
	if old ~= nil then
		old:Destroy()
	end
end

------------------------------------------------------------------------------------------------
-- Screen.RoundEnd: the section (780.5, 204, 360 x 140.1), centre (960.5, 274.05)
------------------------------------------------------------------------------------------------
local SX, SY, SW, SH = 780.5, 204, 360, 140.1
local section = make("Frame", {
	Name = "RoundEnd",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale((SX + SW / 2) / W, (SY + SH / 2) / H),
	Size = UDim2.fromScale(SW / W, SH / H),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 14, -- over the band (Announce 12) and the key row (13); under the coins (30) and the hit flash (40)
})
make("UIAspectRatioConstraint", { AspectRatio = SW / SH }, section)
section:SetAttribute("DesignW", SW)
section:SetAttribute("DesignH", SH)
section:SetAttribute("FigmaNode", "Announcement / Notification 2352:156 (ROUND WON) + hidden ROUND LOST 2393:2, ROUND DRAW 2393:5, MATCH POINT 2393:8 (GameplayShowcase 2214:2339)")
section:SetAttribute("Note", "FinalV5 piece E: GameplayHUDNew.RoundEnd (hosted by Final.Roster) shows it at a Duel round end (ROUND WON / LOST / DRAW) and a match-point round start (MATCH POINT); hidden at rest. Boxes widened from the board (Small 131 -> 220, Big 199 -> 360 px) so MATCH / POINT fit at the board's 41.6 / 89.1 px.")
-- Small: the board's (895, 204, 131 x 41.6), widened to 220 about x 960.5
local small = make("TextLabel", {
	Name = "Small",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale((960.5 - SX) / SW, (204 + 41.6 / 2 - SY) / SH),
	Size = UDim2.fromScale(220 / SW, 41.6 / SH),
	BackgroundTransparency = 1,
	FontFace = Font.new(LG),
	Text = "ROUND",
	TextScaled = true,
	TextColor3 = Color3.fromHex("#3D3141"),
	TextTransparency = 0.28, -- 72 %
	TextXAlignment = Enum.TextXAlignment.Center,
	TextYAlignment = Enum.TextYAlignment.Center,
	ZIndex = 1,
}, section)
small:SetAttribute("DesignSize", 41.6)
-- Big: the board's (861, 255, 199 x 89.1), widened to 360 about x 960.5; it slams with its Pose (UIScale)
local big = make("Frame", {
	Name = "Big",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, (255 + 89.1 / 2 - SY) / SH),
	Size = UDim2.fromScale(1, 89.1 / SH),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ZIndex = 2,
}, section)
make("UIScale", { Name = "Pose", Scale = 1 }, big)
local edge = Color3.fromHex("#0E4C4E")
local shadow = make("TextLabel", {
	Name = "Shadow",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5 + 1.5 / SW, 0.5 + 4.5 / 89.1), -- the board's drop shadow, 1.5 / 4.5 px
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	FontFace = Font.new(LG),
	Text = "WON",
	TextScaled = true,
	TextColor3 = edge,
	TextXAlignment = Enum.TextXAlignment.Center,
	TextYAlignment = Enum.TextYAlignment.Center,
	ZIndex = 1,
}, big)
stroke(shadow, 6.5, edge)
local text = make("TextLabel", {
	Name = "Text",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	FontFace = Font.new(LG),
	Text = "WON",
	TextScaled = true,
	TextColor3 = Color3.new(1, 1, 1),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextYAlignment = Enum.TextYAlignment.Center,
	ZIndex = 2,
}, big)
make("UIGradient", {
	Name = "Gradient",
	Rotation = 90, -- top -> bottom
	Color = ColorSequence.new(Color3.fromHex("#5EFBC2"), Color3.fromHex("#45D2F6")),
}, text)
stroke(text, 6.5, edge)
text:SetAttribute("DesignSize", 89.1)
section.Parent = screen

------------------------------------------------------------------------------------------------
-- Screen.HitFlash (E1)
------------------------------------------------------------------------------------------------
local flash = fullImage("HitFlash", ART.HitFlash, Color3.fromHex("#FF283C"), 40, nil)
flash:SetAttribute("DesignW", W)
flash:SetAttribute("DesignH", H)
flash:SetAttribute("FigmaNode", "Hit Flash (E1 · red edge flash · hidden) 2393:26 (GameplayShowcase 2214:2339)")
flash:SetAttribute("Note", "FinalV5 E1 / D4: GameplayScreen.HitInk flashes it on every hit on you (0.05 s in, 0.12 s held, 0.26 s out; a new hit restarts it), over the whole HUD. Full screen: it stretches with the screen (no aspect lock). Hidden at rest.")
flash.Parent = screen

------------------------------------------------------------------------------------------------
-- Overlays.RoundFlash (E3 / E4), under the HUD
------------------------------------------------------------------------------------------------
local roundFlash = make("Frame", {
	Name = "RoundFlash",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 3, -- over the scrims (1) and the low-HP edges (2); Overlays itself is under Screen
})
roundFlash:SetAttribute("DesignW", W)
roundFlash:SetAttribute("DesignH", H)
roundFlash:SetAttribute("FigmaNode", "Round Flash (E3 / E4 · hidden · under the HUD) 2393:11 = the Round Won board's flash group 2344:28")
roundFlash:SetAttribute("Note", "FinalV5 E3 / E4 (D16: under the HUD): GameplayHUDNew.RoundEnd plays it on ROUND WON only: Glow #1ED769 (held 0.25 s, gone in 1.4 s), Streaks (x1 -> x1.06 in 0.6 s, gone in 0.6 s from +0.08 s), SpeedLines (10 %, gone in 0.8 s from +0.1 s). Full screen, no aspect lock. Hidden at rest.")
fullImage("Glow", ART.RoundGlow, Color3.fromHex("#1ED769"), 1, roundFlash)
local lines = fullImage("SpeedLines", ART.RoundSpeedLines, Color3.new(1, 1, 1), 2, roundFlash)
make("UIScale", { Name = "Pose", Scale = 1 }, lines)
local streaks = fullImage("Streaks", ART.RoundStreaks, Color3.new(1, 1, 1), 3, roundFlash)
make("UIScale", { Name = "Pose", Scale = 1 }, streaks)
roundFlash.Parent = overlays

------------------------------------------------------------------------------------------------
-- Attributes on parts the template already has
------------------------------------------------------------------------------------------------
local border = screen:FindFirstChild("EnemyInkBorder")
assert(border ~= nil, "no EnemyInkBorder")
border:SetAttribute("HitGoo", false)
border:SetAttribute("HitGooNote", "FinalV5 D4: the hit goo is off (true / absent brings it back); the red edge flash (Screen.HitFlash) shows every hit instead")

local feed = screen:FindFirstChild("KillFeed")
assert(feed ~= nil, "no KillFeed")
if feed:GetAttribute("PositionV4") == nil then
	feed:SetAttribute("PositionV4", feed.Position) -- the FinalV4 spot (bottom-left corner on the rows' (41, 961.5))
end
-- its bottom-left corner on the board's newest row: (33, 907.3); 380 x 104 as before
feed.Position = UDim2.fromScale((33 + 380 / 2) / W, (907.3 - 104 / 2) / H)
feed:SetAttribute("Enter", "Slide")
feed:SetAttribute("Rows", 4)
feed:SetAttribute("YouStrips", false)
feed:SetAttribute("RowsScale", 1)
feed:SetAttribute("V5Note", "FinalV5 D7 / D19 / M15 (StripFeed): Enter = Slide (the whole row slides 40 px in + fades, 0.3 s; steps 0.2 s; leaves 40.5 px), Rows = 4, YouStrips = false (your splats on the dark strip, your name yellow), RowsScale = 1 (the board's 1x rows with their bottom-left corner on this frame's, which sits at the board's (33, 907.3); PositionV4 = the FinalV4 spot). Fonts: the Kill1 labels' (Luckiest Guy).")

return string.format("built: RoundEnd %s, HitFlash %s, RoundFlash %s (%d parts); KillFeed at %s; HitGoo %s",
	tostring(screen:FindFirstChild("RoundEnd") ~= nil), tostring(screen:FindFirstChild("HitFlash") ~= nil),
	tostring(overlays:FindFirstChild("RoundFlash") ~= nil), #roundFlash:GetChildren(), tostring(feed.Position),
	tostring(border:GetAttribute("HitGoo")))
