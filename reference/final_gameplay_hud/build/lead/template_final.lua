--!nocheck
--[[
	template_final.lua (2026-10-21, FinalGameplayHUD build, lead; build/CONTRACT.md "Template tree", PLAN.md §2b-§6, §12)
	Builds StarterGui.UI.Drafts.GameplayHUDScreen_Final from the live template (UI.GameplayHUDScreen, Version
	TrythisCardsV1) and the Figma import (Drafts.FinalGameplayHUDScreen_Import, Figma 1059:1884) with the import's art
	(build/import/art/uploads.json, served as art_uploads.json):
	  - Design = "Final", Version = "FinalV1" on the ScreenGui; Screen GooFx = true, PhoneLayout = true
	  - removed: Top (the Trythis bar), Leading, LeadingR (D8); CoinFeed renamed CoinFeedOld and hidden (rollback only)
	  - Countdown in the announcement spot: centre (960, 356.5), 140 x 140 (D23)
	  - Minimap top left as drawn (Figma 232.3 x 256.7, the circle centre (145.4, 169.6)); its Pill becomes the Figma
	    M MAP plate (Panel + Gloss + "MAP") and its Keycap the round dark M key, both under the circle
	  - KillFeed FeedAnchor = "BottomLeft" (the feed piece's StripFeed places the rows)
	  - new Timer, PointsL, PointsR (x0.9 toward (960, 10)) and TagCounter (x1), the parts GameplayHUDNew.Final binds
	  Top10, Announce, CoinFeed, Currency and FlyingCoins are left to their modules (Roster / Announce / Coins build them
	  at runtime; each piece bakes its own into this template afterwards).
	Every art-backed picture carries ArtKey = <art name>; FillArt() (also run here) sets the ids that exist, so a rerun
	of the fill after a late upload completes the template. Set _G.FINAL_TEMPLATE_REBUILD = true to replace an existing
	draft (it destroys the old one, peers' baked parts included).
]]
local Http = game:GetService("HttpService")
local CHS = game:GetService("ChangeHistoryService")

local PORT = 8873
local DW, DH = 1920, 1080
local HALF = Vector2.new(0.5, 0.5)
local WHITE = Color3.new(1, 1, 1)
local PANEL_INK = Color3.fromRGB(8, 8, 11) -- #08080B
local OUTLINE = Color3.fromRGB(10, 10, 18) -- #0A0A12
local SHADOW_INK = Color3.fromRGB(10, 7, 18) -- #0A0712
local GOLD = Color3.fromRGB(255, 222, 54) -- #FFDE36
local CLOCK_RED = Color3.fromRGB(255, 75, 75)
local LIME = Color3.fromRGB(172, 255, 1) -- the art's base inks (the Edit look; Final paints the match palette)
local PINK = Color3.fromRGB(255, 46, 228)
local FREDOKA = Font.new("rbxasset://fonts/families/FredokaOne.json")

local report = {}
local function note(s: string)
	table.insert(report, s)
end

local ART = Http:JSONDecode(Http:GetAsync(("http://127.0.0.1:%d/art_uploads.json"):format(PORT), true))

local UI = game:GetService("StarterGui"):WaitForChild("UI")
local Drafts = UI.Drafts
local live = UI.GameplayHUDScreen
local IMP = Drafts.FinalGameplayHUDScreen_Import.Screen

assert(live:GetAttribute("Version") == "TrythisCardsV1", "the live template is " .. tostring(live:GetAttribute("Version")) .. ", not TrythisCardsV1")
local existing = Drafts:FindFirstChild("GameplayHUDScreen_Final")
if existing ~= nil then
	assert(_G.FINAL_TEMPLATE_REBUILD == true, "Drafts.GameplayHUDScreen_Final exists (set _G.FINAL_TEMPLATE_REBUILD = true to replace it)")
end

------------------------------------------------------------------------------------------------
-- helpers
------------------------------------------------------------------------------------------------

local function new(class: string, props: { [string]: any }, parent: Instance?): any
	local inst = Instance.new(class)
	for k, v in props do
		inst[k] = v
	end
	if inst:IsA("GuiObject") then
		inst.AnchorPoint = HALF
		if inst.BackgroundTransparency == 0 and props.BackgroundTransparency == nil then
			inst.BackgroundTransparency = 1
		end
		inst.BorderSizePixel = 0
	end
	inst.Parent = parent
	return inst
end

-- a part's box in its parent's design px: centre (cx, cy), size (w, h), parent (pw, ph)
local function place(part: GuiObject, cx: number, cy: number, w: number, h: number, pw: number, ph: number)
	part.AnchorPoint = HALF
	part.Position = UDim2.fromScale(cx / pw, cy / ph)
	part.Size = UDim2.fromScale(w / pw, h / ph)
end

local function aspect(part: GuiObject, ratio: number)
	local c = part:FindFirstChildOfClass("UIAspectRatioConstraint") or Instance.new("UIAspectRatioConstraint")
	c.AspectRatio = ratio
	c.AspectType = Enum.AspectType.FitWithinMaxSize
	c.DominantAxis = Enum.DominantAxis.Width
	c.Parent = part
end

local function art(part: ImageLabel, key: string)
	part:SetAttribute("ArtKey", key)
	local id = ART[key]
	if type(id) == "string" and id ~= "" then
		part.Image = id
	else
		note("art pending: " .. key .. " (" .. part:GetFullName() .. ")")
	end
end

local function picture(name: string, parent: Instance, props: { [string]: any }): ImageLabel
	local p = new("ImageLabel", { Name = name, BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Stretch }, parent)
	for k, v in props do
		p[k] = v
	end
	return p
end

local function text(name: string, parent: Instance, props: { [string]: any }): TextLabel
	local l = new("TextLabel", {
		Name = name,
		BackgroundTransparency = 1,
		FontFace = FREDOKA,
		TextScaled = true,
		TextColor3 = WHITE,
		Text = "",
	}, parent)
	for k, v in props do
		l[k] = v
	end
	-- no FitLine: UiScale would resize the box under Final's poses (Final writes Size from the authored home)
	return l
end

local function stroke(l: TextLabel, thickness: number, color: Color3)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness
	s.Color = color
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.LineJoinMode = Enum.LineJoinMode.Round
	s:SetAttribute("BaseThickness", thickness)
	s.Parent = l
	return s
end

-- §2b: shrink a Figma box toward an anchor
local function shrink(cx: number, cy: number, w: number, h: number, s: number, ax: number, ay: number): (number, number, number, number)
	return ax + (cx - ax) * s, ay + (cy - ay) * s, w * s, h * s
end

------------------------------------------------------------------------------------------------
-- the clone
------------------------------------------------------------------------------------------------

local okRecording, recording = pcall(CHS.TryBeginRecording, CHS, "FinalGameplayHUD template")
if not okRecording then
	recording = nil
end

local gui = live:Clone()
gui.Name = "GameplayHUDScreen_Final"
gui.Enabled = false
gui:SetAttribute("Design", "Final")
gui:SetAttribute("Version", "FinalV1")
gui:SetAttribute("FigmaNode", "FinalGameplayHUD 1059:1884 (+ page overlays Group 492 / 493 Points splats, Announcement 1213:823) over WeaponSlots 1098:2766 (guns), GameplayHUDNew 965:1066 (abilities, HP bar)")
gui:SetAttribute("FinalNote", "2026-10-21 FinalGameplayHUD (reference/final_gameplay_hud, build/CHANGES.md): Timer / PointsL / PointsR / TagCounter (GameplayHUDNew.Final), Top10 (Final.Roster), Announce (Final.Announce), CoinFeed + Currency + FlyingCoins (Final.Coins), KillFeed FeedAnchor = BottomLeft (StripFeed), Minimap top left with the M MAP plate, Countdown in the announcement spot. Rollback: swap Drafts.GameplayHUDScreen_TrythisCards back (build/lead/rollback.lua)")
local S = gui.Screen
S:SetAttribute("GooFx", true)
S:SetAttribute("PhoneLayout", true)

for _, name in { "Top", "Leading", "LeadingR" } do
	local part = S:FindFirstChild(name)
	if part ~= nil then
		part:Destroy()
		note("removed " .. name)
	end
end
local oldFeed = S:FindFirstChild("CoinFeed")
if oldFeed ~= nil then
	oldFeed.Name = "CoinFeedOld"
	oldFeed.Visible = false
	oldFeed:SetAttribute("Note", "2026-10-21 FinalGameplayHUD: the Trythis coin lines, kept hidden for the rollback; Final.Coins builds the new CoinFeed")
end

-- D23: the countdown ring in the announcement spot
local countdown = S:FindFirstChild("Countdown")
if countdown ~= nil then
	countdown:SetAttribute("PrevPosition", countdown.Position)
	countdown:SetAttribute("PrevSize", countdown.Size)
	place(countdown, 960, 356.5, 140, 140, DW, DH)
end

-- D1: the strip feed bottom left (StripFeed reads it when the feed is built)
local killFeed = S:FindFirstChild("KillFeed")
if killFeed ~= nil then
	killFeed:SetAttribute("FeedAnchor", "BottomLeft")
end

------------------------------------------------------------------------------------------------
-- Minimap: top left as drawn, the M MAP plate under the circle (PLAN §12)
------------------------------------------------------------------------------------------------

do
	local map = S.Minimap
	local MW, MH = 232.3, 256.7
	map:SetAttribute("PrevPosition", map.Position)
	map:SetAttribute("PrevSize", map.Size)
	place(map, 145.4, 181.7, MW, MH, DW, DH)
	-- (2026-10-21, user) below Roblox's top-left buttons (x 0-208, y 0-58 px at any screen size): a fixed 40 px
	map.Position = UDim2.new(map.Position.X.Scale, 0, map.Position.Y.Scale, 40)
	map:SetAttribute("TopbarOffset", 40)
	aspect(map, MW / MH)
	for _, name in { "Outline", "MapScreen" } do
		local part = map:FindFirstChild(name)
		if part ~= nil then
			place(part, 0.5002 * MW, 0.4527 * MH, MW, 0.9049 * MH, MW, MH)
		end
	end
	-- the plate (Figma M MAP plate 1193:791): Panel + Gloss + "MAP"; Trythis drops it in, MobileController keeps it
	local pill = map.Pill
	for _, c in pill:GetChildren() do
		c:Destroy()
	end
	pill.BackgroundTransparency = 1
	place(pill, 121.69, 229.21, 148, 54, MW, MH)
	pill:SetAttribute("FigmaNode", "M MAP plate 1193:791 (Panel 1193:793, Gloss 1193:794, Label 1193:797)")
	picture("Panel", pill, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Image = IMP.Minimap.MapPlate.Panel.Image, ZIndex = 1 })
	picture("Gloss", pill, { Position = UDim2.fromScale(73.70 / 148, 26.5 / 54), Size = UDim2.fromScale(146 / 148, 52 / 54), Image = IMP.Minimap.MapPlate.Gloss.Image, ZIndex = 2 })
	local mapLabel = text("Label", pill, { Text = "MAP", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(90.30 / 148, 26.5 / 54), Size = UDim2.fromScale(80.3 / 148, 39.6 / 54), ZIndex = 3 })
	mapLabel:SetAttribute("FitLine", true) -- nothing poses it: UiScale may fit it
	-- the round M key (HudKeycaps sinks it; its Position is the home)
	local cap = map.Keycap
	place(cap, 60.29, 229.21, 55, 55, MW, MH)
	cap.BackgroundColor3 = PANEL_INK
	cap.BackgroundTransparency = 0
	local gradient = cap:FindFirstChildOfClass("UIGradient")
	if gradient ~= nil then
		gradient.Color = ColorSequence.new(WHITE) -- neutral: the key is flat #08080B as drawn
		gradient.Transparency = NumberSequence.new(0)
	end
	for _, class in { "UIStroke", "UIShadow" } do
		local extra = cap:FindFirstChildOfClass(class)
		if extra ~= nil then
			extra:Destroy()
		end
	end
	local key = cap:FindFirstChild("Key")
	if key ~= nil then
		key.TextColor3 = WHITE
		place(key, 0.5091 * 55, 0.4909 * 55, 0.6127 * 55, 0.72 * 55, 55, 55)
	end
	cap:SetAttribute("FigmaNode", "M MAP plate › Key 1193:801")
end

------------------------------------------------------------------------------------------------
-- Timer (Figma 1189:325): x0.9 toward (960, 10)
------------------------------------------------------------------------------------------------

do
	local FW, FH = 256.32, 122.88 -- the panel layer's box = the Timer frame (831.44, 10)
	local cx, cy, w, h = shrink(831.44 + FW / 2, 10 + FH / 2, FW, FH, 0.9, 960, 10)
	local timer = new("Frame", { Name = "Timer", BackgroundTransparency = 1, ZIndex = 3 }, S)
	place(timer, cx, cy, w, h, DW, DH)
	aspect(timer, FW / FH)
	timer:SetAttribute("DesignW", w)
	timer:SetAttribute("DesignH", h)
	timer:SetAttribute("FigmaNode", "Timer 1189:325 (x0.9 toward (960, 10), PLAN §2b)")
	-- the last-10-s edge glow: the panel shape in red, a little larger, under the panel (Final pulses it)
	local glow = picture("Glow", timer, { ImageColor3 = CLOCK_RED, ImageTransparency = 1, ZIndex = 1 })
	place(glow, 128.36, 61.5, 256 + 14, 126 + 14, FW, FH)
	art(glow, "TimerPanel")
	local panel = picture("Panel", timer, { ImageColor3 = PANEL_INK, ImageTransparency = 0.06, ZIndex = 2 })
	place(panel, 128.36, 61.5, 256, 126, FW, FH)
	art(panel, "TimerPanel")
	local time = text("Time", timer, { Text = "01:51", RichText = true, ZIndex = 4 })
	place(time, 128.57, 45.39, 200, 61.9, FW, FH)
	time:SetAttribute("StrokeBase", 1.2) -- Figma draws no outline on the clock: a hairline only
	time:SetAttribute("DesignH", 61.9 * 0.9)
	for _, name in { "RollOld", "RollNew" } do
		local roll = time:Clone()
		roll.Name = name
		roll.Visible = false
		roll.Parent = timer
	end
	-- the mode, left-aligned as drawn ("TDM" at x 92.5), wide enough for OVERTIME (its icon hides then)
	local mode = text("Mode", timer, { Text = "TDM", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 })
	place(mode, 92.5 + 75, 96.4, 150, 29.3, FW, FH)
	local icon = picture("ModeIcon", timer, { Image = IMP.Timer.ModeIcon.Image, ZIndex = 4 })
	place(icon, 162.7, 99.2, 28, 28, FW, FH)
	aspect(icon, 1)
end

------------------------------------------------------------------------------------------------
-- PointsL / PointsR (page Group 492 / 493): x0.9 toward (960, 10); InkTint splat + gloss, 4 droplets
------------------------------------------------------------------------------------------------

for side, spec in { { Name = "PointsL", X = 718.4, Ink = LIME, Turn = 7.1, Key = "PointsSplatL" }, { Name = "PointsR", X = 1201.4, Ink = PINK, Turn = -7, Key = "PointsSplatR" } } do
	local FW, FH = 214.7, 148
	local cx, cy, w, h = shrink(spec.X, 90, FW, FH, 0.9, 960, 10)
	local frame = new("Frame", { Name = spec.Name, BackgroundTransparency = 1, ZIndex = 3 }, S)
	place(frame, cx, cy, w, h, DW, DH)
	aspect(frame, FW / FH)
	frame:SetAttribute("DesignW", FW) -- Final's Fx units: the Figma frame px (the splat's own size)
	frame:SetAttribute("DesignH", FH)
	frame:SetAttribute("FigmaNode", (if side == 1 then "Group 492 1189:497" else "Group 493 1189:519") .. " (x0.9 toward (960, 10), PLAN §2b)")
	local splat = picture("Splat", frame, { ImageColor3 = spec.Ink, ZIndex = 1 })
	place(splat, 113.93, 74, 208, 154, FW, FH)
	art(splat, spec.Key .. "_tint")
	splat:SetAttribute("FinalInk", true) -- Final paints it with the team's ink (not a Trythis InkTint part)
	local gloss = picture("Gloss", frame, { ZIndex = 2 })
	place(gloss, 113.93, 74, 208, 154, FW, FH)
	art(gloss, spec.Key .. "_gloss")
	local label = text("Label", frame, { Text = "Points", Rotation = spec.Turn, ZIndex = 5 })
	place(label, 111.11, 47.89, 142.3, 34.71, FW, FH)
	stroke(label, 3, SHADOW_INK)
	local score = text("Score", frame, { Text = "0", Rotation = spec.Turn, ZIndex = 5 })
	place(score, 111.49, 94.71, 92, 40.4, FW, FH)
	stroke(score, 3, SHADOW_INK)
	local old = score:Clone()
	old.Name = "ScoreOld"
	old.Visible = false
	old.Parent = frame
	-- the droplets (Drop3 is the big one; the 15 px ones are the same art at x0.642)
	for i, d in { { 71.5, 140.3, 0.642 }, { 7.49, 94.1, 0.642 }, { 140.8, 136.6, 1 }, { 196.0, 62.2, 0.642 } } do
		local drop = picture("Drop" .. i, frame, { ImageColor3 = spec.Ink, ZIndex = 3 })
		place(drop, d[1], d[2], 28 * d[3], 27 * d[3], FW, FH)
		art(drop, "PointsDrop_tint")
		local dropGloss = picture("Gloss", drop, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 4 })
		art(dropGloss, "PointsDrop_gloss")
	end
end

------------------------------------------------------------------------------------------------
-- TagCounter (Figma 1189:339): x1 as drawn (the import's frame, its texts as single TextLabels for Final)
------------------------------------------------------------------------------------------------

do
	local tag = IMP.TagCounter:Clone()
	local TW, TH = 241, 73.1
	tag.ZIndex = 3
	tag:SetAttribute("DesignW", TW)
	tag:SetAttribute("DesignH", TH)
	tag:SetAttribute("FigmaNode", "Tag Counter 1189:339 (x1)")
	for _, name in { "Kills", "Streak" } do
		local old = tag:FindFirstChild(name)
		if old ~= nil then
			old:Destroy()
		end
	end
	tag.Panel.ZIndex = 1
	tag.Gloss.ZIndex = 2
	tag.Icon.ZIndex = 5
	-- K3: the shine band that crosses the panel (Final moves the gradient from -1 to 1)
	local shine = picture("Shine", tag, { ImageTransparency = 1, ZIndex = 3 })
	place(shine, 0.6008 * TW, 0.4350 * TH, 184, 58, TW, TH)
	art(shine, "TagFill")
	local band = Instance.new("UIGradient")
	band.Rotation = 20
	band.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.38, 1),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(0.62, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	band.Offset = Vector2.new(-1, 0)
	band.Parent = shine
	local kills = text("Kills", tag, { Text = "0", ZIndex = 6 })
	place(kills, 0.5490 * TW, 0.3871 * TH, 0.3983 * TW, 0.6279 * TH, TW, TH)
	stroke(kills, 1.5, OUTLINE)
	local streak = text("Streak", tag, { Text = "0 Streak", TextColor3 = GOLD, ZIndex = 6 })
	place(streak, 0.5490 * TW, 0.8057 * TH, 0.5809 * TW, 0.3625 * TH, TW, TH)
	stroke(streak, 2.2, OUTLINE)
	for _, pair in { { kills, "KillsOld" }, { streak, "StreakOld" } } do
		local copy = pair[1]:Clone()
		copy.Name = pair[2]
		copy.Visible = false
		copy.Parent = tag
	end
	tag.Parent = S
end

------------------------------------------------------------------------------------------------
-- checks + parent
------------------------------------------------------------------------------------------------

local off = 0
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") and (d.AnchorPoint.X ~= 0.5 or d.AnchorPoint.Y ~= 0.5) then
		off += 1
	end
end
if existing ~= nil then
	existing:Destroy()
	note("replaced the old draft")
end
gui.Parent = Drafts
if recording ~= nil then
	pcall(CHS.FinishRecording, CHS, recording, Enum.FinishRecordingOperation.Commit)
end
local count = 0
for _ in gui:GetDescendants() do
	count += 1
end
return string.format("Drafts.GameplayHUDScreen_Final built: %d descendants, anchors not 0.5,0.5: %d\n%s", count, off, table.concat(report, "\n"))
