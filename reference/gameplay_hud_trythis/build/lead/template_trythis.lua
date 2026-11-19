--[[
	template_trythis.lua (lead, 2026-10-19; reference/gameplay_hud_trythis/build/CONTRACT.md) — builds
	StarterGui.UI.Drafts.GameplayHUDScreen_Trythis: a copy of the live GameplayHUDScreen (Layout "GameplayHUDNew")
	whose top bar, Leading! badge, minimap card and key bar are the Figma Trythis parts (group 1059:1884, imported as
	Drafts.GameplayHUDTrythisScreen_Import). Everything else is the live template's: GunSlots, Abilities, Player (the
	HP bar), Countdown / Callout / SpecialPrompt / KillBanner, KillFeed, Crosshair, CoinFeed, Version, overlays.

	  Top        TimerPill (+ ClockIcon, Time with RichText strokes and RollOld / RollNew for the digit roll, Flash),
	             AllyScore / EnemyScore (+ Flash), Meter.AllyFill / EnemyFill (+ Shine), Tick, Ally.Ally1-10 /
	             Enemy.Enemy1-10 (team-ink splats: InkTint shading + white Gloss; Well.Avatar headshot over the Figma
	             Glyph, Well.Hit, Well.X; Track / Trail / Fill; Rank, Kills; Burst ring)
	  Leading    the Leading! splat as drawn (your side, left of the bar), team-ink pictures
	  LeadingR   the same badge mirrored around the meter's centre (mirrored pictures; the text reads normally)
	  Minimap    the round map: Outline, MapScreen.MapClip (CanvasGroup circle: GameplayScreen:MountMinimap fills it),
	             Ring, Reveal.SweepA / SweepB (the intro's clockwise reveal), Pill.Label "MAP", Keycap.Key "M";
	             MapStyle = "Round"
	  KeyBar     SettingsBtn / BoardBtn / GrenadeBtn / LobbyBtn: Label (Shadow / Text) + Keycap (Key); GrenadeBtn's cap
	             is glass with Keycap.LightClip.Light (the light cap, KeyDark) filling up over the cooldown + Flash;
	             attributes PadShift (design px it slides right on a gamepad) and Fold (true: hidden on a gamepad)
	  KillFeed   FeedStyle = "Strip", LeadInset = 0 (GameplayHUDNew writes it)
	  Crosshair  GaugeStyle = "Arc"
	The ScreenGui keeps Layout = "GameplayHUDNew" and gets Design = "Trythis", Version = "TrythisV1".

	Run in Edit (loadstring of this file, checksum-checked). Refuses to overwrite an existing template.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local TextService = game:GetService("TextService")

local UI = game:GetService("StarterGui"):WaitForChild("UI")
local DRAFTS = UI:WaitForChild("Drafts")
local NAME = "GameplayHUDScreen_Trythis"

local A = { -- art/ink/assets.json
	CardRimEdge = "rbxassetid://96002768066987",
	CardRim = "rbxassetid://81786423863785",
	CardRimGloss = "rbxassetid://80266929605590",
	CardBody = "rbxassetid://101042578897899",
	CardBodyGloss = "rbxassetid://110091244843299",
	LeadSplat = "rbxassetid://108581171098270",
	LeadSplatGloss = "rbxassetid://86343939497218",
	LeadRim = "rbxassetid://72725315986363",
	LeadRimGloss = "rbxassetid://84974881209463",
	LeadDrop = "rbxassetid://72515343420760",
	LeadDropGloss = "rbxassetid://82443142829799",
	M = { -- the mirrored copies (LeadingR)
		LeadSplat = "rbxassetid://74413628861277",
		LeadSplatGloss = "rbxassetid://83172988606764",
		LeadRim = "rbxassetid://135800144815364",
		LeadRimGloss = "rbxassetid://76626566684909",
		LeadDrop = "rbxassetid://81025169226255",
		LeadDropGloss = "rbxassetid://97355086329700",
		LeftGloss = "rbxassetid://101782909754205",
		BottomGloss = "rbxassetid://80813909480660",
		TopGloss = "rbxassetid://134212880961494",
	},
}

local W, H = 1920, 1080
local MID_X = 960.2 -- the meter's centre (design px): LeadingR mirrors around it
local MAP_UP = 56.7 -- (D8) the round map sits right on top of the HP bar
local TRAIL = Color3.fromRGB(244, 255, 208)
local OUTLINE = Color3.fromRGB(10, 7, 18)

local function centre(inst: Instance): (number, number)
	local g = inst :: GuiObject
	return g.Position.X.Scale, g.Position.Y.Scale
end

-- Reparents `child` (a sibling of `into`, both Scale-placed in the same parent, AnchorPoint 0.5) into `into`, keeping
-- its place and size on screen.
local function adopt(child: GuiObject, into: GuiObject)
	local px, py = child.Position.X.Scale, child.Position.Y.Scale
	local sx, sy = child.Size.X.Scale, child.Size.Y.Scale
	local Px, Py = into.Position.X.Scale, into.Position.Y.Scale
	local Sx, Sy = into.Size.X.Scale, into.Size.Y.Scale
	child.Position = UDim2.fromScale((px - (Px - Sx / 2)) / Sx, (py - (Py - Sy / 2)) / Sy)
	child.Size = UDim2.fromScale(sx / Sx, sy / Sy)
	child.Parent = into
end

local function new(class: string, name: string, parent: Instance?, props: { [string]: any }?): Instance
	local inst = Instance.new(class)
	inst.Name = name
	if inst:IsA("GuiObject") then
		inst.AnchorPoint = Vector2.new(0.5, 0.5)
		inst.Position = UDim2.fromScale(0.5, 0.5)
		inst.Size = UDim2.fromScale(1, 1)
		inst.BackgroundTransparency = 1
		inst.BorderSizePixel = 0
	end
	for key, value in props or {} do
		(inst :: any)[key] = value
	end
	inst.Parent = parent
	return inst
end

local function corner(parent: Instance, scale: number)
	new("UICorner", "UICorner", parent, { CornerRadius = UDim.new(scale, 0) })
end

local function stroke(parent: Instance, thickness: number, color: Color3, transparency: number?)
	local s = new("UIStroke", "UIStroke", parent, { Thickness = thickness, Color = color, Transparency = transparency or 0 }) :: UIStroke
	s:SetAttribute("BaseThickness", thickness)
	return s
end

-- a baked pink picture -> grey shading painted in the team ink (InkTint) + its white Gloss child
local function inkify(img: ImageLabel, tint: string, gloss: string?)
	img.Image = tint
	img.ImageColor3 = Color3.new(1, 1, 1)
	img:SetAttribute("InkTint", true)
	local old = img:FindFirstChild("Gloss")
	if old then
		old:Destroy()
	end
	if gloss ~= nil then
		new("ImageLabel", "Gloss", img, { Image = gloss, ZIndex = img.ZIndex })
	end
end

local recording = ChangeHistoryService:TryBeginRecording("Trythis HUD template")
local ok, result = pcall(function()
	assert(DRAFTS:FindFirstChild(NAME) == nil, NAME .. " already exists: rename or destroy it first")
	local live = UI:FindFirstChild("GameplayHUDScreen") :: ScreenGui
	assert(live ~= nil and live:GetAttribute("Layout") == "GameplayHUDNew", "the live GameplayHUDScreen is not the GameplayHUDNew template")
	assert(live:GetAttribute("Design") == nil, "the live GameplayHUDScreen is already a Trythis template")
	local imp = DRAFTS:FindFirstChild("GameplayHUDTrythisScreen_Import")
	assert(imp ~= nil, "Drafts.GameplayHUDTrythisScreen_Import is missing")
	local iscreen = imp:FindFirstChild("Screen") :: Frame

	local gui = live:Clone()
	gui.Name = NAME
	gui.Enabled = false
	gui:SetAttribute("Design", "Trythis")
	gui:SetAttribute("Version", "TrythisV1")
	gui:SetAttribute("FigmaNode", "Trythis 1059:1884 (2026-10-19: top bar, Leading!, round map, key hints) + GameplayHUDNew 965:1066 (guns, abilities, HP bar) + the live kill feed, crosshair, call-outs, banners, overlays")
	gui:SetAttribute("TrythisNote", "2026-10-19 Trythis HUD (reference/gameplay_hud_trythis): Top / Leading / LeadingR / Minimap / KeyBar rebuilt from Drafts.GameplayHUDTrythisScreen_Import; KillFeed FeedStyle=Strip, Crosshair GaugeStyle=Arc, Minimap MapStyle=Round. Rollback: swap Drafts.GameplayHUDScreen_HUDNew back (build/lead/rollback.lua)")
	local screen = gui:FindFirstChild("Screen") :: Frame

	-- looks reused from the live template before its parts go
	local oldTop = screen:FindFirstChild("Top") :: Frame
	local liveX = (oldTop :: any).Ally.Ally1.Splat.Well.X :: TextLabel
	local oldBar = screen:FindFirstChild("KeyBar") :: Frame
	local glassLabel = (oldBar :: any).BoardBtn.Label:Clone() :: Frame
	local glassCap = (oldBar :: any).BoardBtn.Keycap:Clone() :: Frame
	local lightCap = (oldBar :: any).MeleeBtn.Keycap:Clone() :: Frame
	local xLook = liveX:Clone()
	for _, name in { "Top", "AllyPoints", "EnemyPoints", "Leading", "KeyBar", "Minimap" } do
		local part = screen:FindFirstChild(name)
		if part then
			part:Destroy()
		end
	end

	------------------------------------------------------------------------------------------------ Top
	local top = (iscreen :: any).Top:Clone() :: Frame
	top.ZIndex = 3
	top.Parent = screen
	local timer = (top :: any).TimerPill :: Frame
	adopt((top :: any).ClockIcon, timer)
	adopt((top :: any).Time, timer)
	local icon = (timer :: any).ClockIcon :: ImageLabel
	icon.ZIndex = 2
	local time = (timer :: any).Time :: Frame
	time.ZIndex = 3
	local timerFlash = new("Frame", "Flash", timer, { BackgroundColor3 = Color3.fromRGB(255, 75, 75), ZIndex = 1 })
	corner(timerFlash, 0.5)
	-- (T2) the clock's labels draw their outline with RichText strokes: the rolling digit hides one character of a string
	-- (a UIStroke would still outline a transparent character); GameplayHUDNew scales StrokeBase by the screen
	for _, label in { (time :: any).Shadow, (time :: any).Text } :: { TextLabel } do
		local s = label:FindFirstChildOfClass("UIStroke")
		label:SetAttribute("StrokeBase", if s then (s:GetAttribute("BaseThickness") or s.Thickness) else 6.2)
		label:SetAttribute("StrokeAlpha", if s then s.Transparency else 0)
		if s then
			s:Destroy()
		end
		label.RichText = true
	end
	for _, name in { "RollOld", "RollNew" } do
		local copy = time:Clone()
		copy.Name = name
		copy.Visible = false
		copy.Parent = timer
	end
	-- (T3) the score pills flash white on a score
	for _, name in { "AllyScore", "EnemyScore" } do
		local pill = (top :: any)[name] :: Frame
		local pillFlash = new("Frame", "Flash", pill, { BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 1 })
		corner(pillFlash, 0.5)
		local score = pill:FindFirstChild("Score") :: GuiObject
		score.ZIndex = 2
	end
	-- (T3) a white shine runs along the scoring team's fill
	for _, name in { "AllyFill", "EnemyFill" } do
		local fill = (top :: any).Meter[name] :: Frame
		local shine = new("Frame", "Shine", fill, { BackgroundColor3 = Color3.new(1, 1, 1), Visible = false, ZIndex = 2 })
		corner(shine, 0.5)
		new("UIGradient", "UIGradient", shine, {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.42, 1),
				NumberSequenceKeypoint.new(0.5, 0.35),
				NumberSequenceKeypoint.new(0.58, 1),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Offset = Vector2.new(-1, 0),
		})
	end
	-- the 20 cards
	for _, side in { "Ally", "Enemy" } do
		local row = (top :: any)[side] :: Frame
		for index = 1, 10 do
			local card = row:FindFirstChild(side .. index) :: Frame
			assert(card ~= nil, "missing card " .. side .. index)
			local splat = (card :: any).Splat :: Frame
			inkify((splat :: any).RimEdge, A.CardRimEdge, nil)
			inkify((splat :: any).Rim, A.CardRim, A.CardRimGloss)
			inkify((splat :: any).Body, A.CardBody, A.CardBodyGloss)
			local well = (splat :: any).Well :: Frame
			well.ClipsDescendants = true
			local glyph = (well :: any).Avatar :: ImageLabel
			glyph.Name = "Glyph"
			glyph.ZIndex = 1
			local avatar = new("ImageLabel", "Avatar", well, { Image = "", ZIndex = 2 })
			corner(avatar, 0.5)
			local hit = new("Frame", "Hit", well, { BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 3 })
			corner(hit, 0.5)
			local x = xLook:Clone()
			x.Visible = false
			x.ZIndex = 4
			x.Parent = well
			-- the HP bar: Track, a pale Trail that holds then drains, Fill
			local fill = (card :: any).Fill :: Frame
			local trail = fill:Clone()
			trail.Name = "Trail"
			trail.BackgroundColor3 = TRAIL
			trail.BackgroundTransparency = 0.15
			trail.Parent = card
			local track = card:FindFirstChild("Track") :: GuiObject
			local rank = card:FindFirstChild("Rank") :: GuiObject
			local kills = card:FindFirstChild("Kills") :: GuiObject
			track.ZIndex = 2
			trail.ZIndex = 3
			fill.ZIndex = 4
			rank.ZIndex = 5
			kills.ZIndex = 6
			-- (T7) the respawn ring, centred on the well (card px: the well's middle is at 28.45, 28.5 of 57.4 x 78.4)
			local burst = new("Frame", "Burst", card, {
				Position = UDim2.fromScale(28.45 / 57.4, 28.5 / 78.4),
				Size = UDim2.fromScale(30 / 57.4, 30 / 78.4),
				Visible = false,
				ZIndex = 7,
			})
			new("UIAspectRatioConstraint", "UIAspectRatioConstraint", burst, { AspectRatio = 1 })
			corner(burst, 0.5)
			stroke(burst, 2.5, Color3.new(1, 1, 1))
		end
	end

	------------------------------------------------------------------------------------------------ Leading!
	local lead = (iscreen :: any).Leading:Clone() :: Frame
	lead.ZIndex = 10
	inkify((lead :: any).Splat, A.LeadSplat, A.LeadSplatGloss)
	inkify((lead :: any).Rim, A.LeadRim, A.LeadRimGloss)
	inkify((lead :: any).Drop, A.LeadDrop, A.LeadDropGloss)
	lead:SetAttribute("Side", 1)
	lead.Parent = screen
	local leadR = lead:Clone()
	leadR.Name = "LeadingR"
	leadR:SetAttribute("Side", 2)
	local lx, ly = centre(lead)
	leadR.Position = UDim2.fromScale((2 * MID_X / W) - lx, ly)
	leadR.Rotation = -lead.Rotation
	local mirrored = {
		Splat = { A.M.LeadSplat, A.M.LeadSplatGloss },
		Rim = { A.M.LeadRim, A.M.LeadRimGloss },
		Drop = { A.M.LeadDrop, A.M.LeadDropGloss },
		LeftGloss = { A.M.LeftGloss },
		BottomGloss = { A.M.BottomGloss },
		TopGloss = { A.M.TopGloss },
	}
	for _, child in leadR:GetChildren() do
		if child:IsA("GuiObject") then
			child.Position = UDim2.fromScale(1 - child.Position.X.Scale, child.Position.Y.Scale)
			child.Rotation = -child.Rotation
			local art = mirrored[child.Name]
			if art ~= nil and child:IsA("ImageLabel") then
				child.Image = art[1]
				local gloss = child:FindFirstChild("Gloss")
				if gloss ~= nil and art[2] ~= nil then
					(gloss :: ImageLabel).Image = art[2]
				end
			end
		end
	end
	leadR.Parent = screen

	------------------------------------------------------------------------------------------------ the round map
	local map = (iscreen :: any).Minimap:Clone() :: Frame
	local mx, my = centre(map)
	map.Position = UDim2.fromScale(mx, my - MAP_UP / H)
	map.ZIndex = 1
	map:SetAttribute("MapStyle", "Round")
	map:SetAttribute("Note", "2026-10-19 Trythis round map: MinimapView mounts on MapScreen.MapClip (a CanvasGroup circle); Reveal = the intro sweep; TouchPosition / TouchSize = on touch")
	map:SetAttribute("TouchPosition", UDim2.fromScale(0.0591, 0.34))
	map:SetAttribute("TouchSize", UDim2.fromScale(0.0932, 0.0932 * W / (map.Size.X.Scale * W / (map.Size.Y.Scale * H)) / H))
	local outline = (map :: any).Outline :: Frame
	outline.ZIndex = 1
	local clipScale = 224.6 / 232.3
	local mapScreen = new("Frame", "MapScreen", map, { Position = outline.Position, Size = outline.Size, ZIndex = 2 })
	local clip = new("CanvasGroup", "MapClip", mapScreen, { Size = UDim2.fromScale(clipScale, clipScale), ZIndex = 1 })
	corner(clip, 0.5)
	clip:SetAttribute("Note", "The live minimap mounts here and fills it (GameplayScreen:MountMinimap), clipped to the circle")
	local ring = new("Frame", "Ring", mapScreen, { Size = UDim2.fromScale(218.6 / 232.3, 218.6 / 232.3), ZIndex = 3 })
	corner(ring, 0.5)
	stroke(ring, 3, Color3.fromRGB(235, 239, 250))
	-- (P1) the clockwise reveal: two dark half-covers over the map (UIGradient hard edges), turned by GameplayHUDNew
	local reveal = new("Frame", "Reveal", mapScreen, { Size = UDim2.fromScale(clipScale, clipScale), Visible = false, ZIndex = 4 })
	-- past half way SweepB may only cover the left half's unrevealed part: it sits in a left-half clip (template_fix1)
	local leftHalf = new("Frame", "LeftHalf", reveal, { Position = UDim2.fromScale(0.25, 0.5), Size = UDim2.fromScale(0.5, 1), ClipsDescendants = true, ZIndex = 2 })
	for _, name in { "SweepA", "SweepB" } do
		local cover = new("Frame", name, if name == "SweepB" then leftHalf else reveal, {
			BackgroundColor3 = OUTLINE,
			BackgroundTransparency = 0,
			Position = if name == "SweepB" then UDim2.fromScale(1, 0.5) else UDim2.fromScale(0.5, 0.5),
			Size = if name == "SweepB" then UDim2.fromScale(2, 1) else UDim2.fromScale(1, 1),
			ZIndex = 1,
		})
		corner(cover, 0.5)
		new("UIGradient", "UIGradient", cover, {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.499, 0),
				NumberSequenceKeypoint.new(0.501, 1),
				NumberSequenceKeypoint.new(1, 1),
			}),
		})
	end
	local mapPill = map:FindFirstChild("Pill") :: GuiObject
	local mapCap = map:FindFirstChild("Keycap") :: GuiObject
	mapPill.ZIndex = 5
	mapCap.ZIndex = 6
	map.Parent = screen

	------------------------------------------------------------------------------------------------ key hints
	-- (H1-H6) right to left from the Figma Lobby cap's right edge; labels FredokaOne 25 px, right next to their caps
	local CAP_W, CAP_H, CAP_TOP = 47, 31, 1029
	local LABEL_H, LABEL_MID = 28.9, 1045
	local GAP_LC, GAP_HINT = 3, 3
	local hints = {
		{ Name = "LobbyBtn", Word = "Lobby", Key = "L", Fold = true },
		{ Name = "GrenadeBtn", Word = "Grenade", Key = "G", Light = true },
		{ Name = "BoardBtn", Word = "Leaderboard", Key = "TAB", Fold = true },
		{ Name = "SettingsBtn", Word = "Settings", Key = "K" },
	}
	local x = 1883
	for _, hint in hints do
		local size = TextService:GetTextSize(hint.Word, 100, Enum.Font.FredokaOne, Vector2.new(10000, 1000))
		local w = size.X * 0.25 * 1.06 + 4
		hint.CapRight = x
		hint.CapLeft = x - CAP_W
		hint.LabelRight = hint.CapLeft - GAP_LC
		hint.LabelLeft = hint.LabelRight - w
		x = hint.LabelLeft - GAP_HINT
	end
	local left, right, barTop, barBottom = x + GAP_HINT, 1883, CAP_TOP, CAP_TOP + CAP_H
	local barW, barH = right - left, barBottom - barTop
	local bar = new("Frame", "KeyBar", screen, {
		Position = UDim2.fromScale((left + barW / 2) / W, (barTop + barH / 2) / H),
		Size = UDim2.fromScale(barW / W, barH / H),
		ZIndex = 13,
	})
	new("UIAspectRatioConstraint", "UIAspectRatioConstraint", bar, { AspectRatio = barW / barH })
	-- (H6) on a gamepad the hints with no pad button fold away; Grenade slides to Lobby's place, Settings next to it
	local lobby, grenade, board, settings = hints[1], hints[2], hints[3], hints[4]
	local grenadeShift = lobby.CapRight - grenade.CapRight
	local settingsShift = (grenade.LabelLeft + grenadeShift - GAP_HINT) - settings.CapRight
	local shifts = { GrenadeBtn = grenadeShift, SettingsBtn = settingsShift }
	for order, hint in hints do
		local bl, br = hint.LabelLeft, hint.CapRight
		local bw = br - bl
		local btn = new("ImageButton", hint.Name, bar, {
			Position = UDim2.fromScale((bl + bw / 2 - left) / barW, 0.5),
			Size = UDim2.fromScale(bw / barW, 1),
			Image = "",
			AutoButtonColor = false,
			ZIndex = 5 - order,
		}) :: ImageButton
		btn:SetAttribute("DX", bl)
		btn:SetAttribute("DY", barTop)
		btn:SetAttribute("DW", bw)
		btn:SetAttribute("DH", barH)
		btn:SetAttribute("Fold", hint.Fold == true)
		btn:SetAttribute("PadShift", shifts[hint.Name] or 0)
		local label = glassLabel:Clone()
		label.Name = "Label"
		label.Position = UDim2.fromScale((hint.LabelLeft + (hint.LabelRight - hint.LabelLeft) / 2 - bl) / bw, (LABEL_MID - barTop) / barH)
		label.Size = UDim2.fromScale((hint.LabelRight - hint.LabelLeft) / bw, LABEL_H / barH)
		label.ZIndex = 1
		for _, t in label:GetChildren() do
			if t:IsA("TextLabel") then
				t.Text = hint.Word
				t.TextXAlignment = Enum.TextXAlignment.Right
			end
		end
		label.Parent = btn
		local cap = glassCap:Clone()
		cap.Name = "Keycap"
		cap.Position = UDim2.fromScale((hint.CapLeft + CAP_W / 2 - bl) / bw, (CAP_TOP + CAP_H / 2 - barTop) / barH)
		cap.Size = UDim2.fromScale(CAP_W / bw, CAP_H / barH)
		cap.ZIndex = 2
		local cornerInst = cap:FindFirstChildOfClass("UICorner")
		if cornerInst then
			cornerInst.CornerRadius = UDim.new(5 / CAP_H, 0)
		end
		local key = (cap :: any).Key :: TextLabel
		key.Text = hint.Key
		key.Position = UDim2.fromScale(0.5, 0.53)
		key.Size = UDim2.fromScale(0.74, 0.56)
		if hint.Light then
			-- (H4) the light cap fills back up from the bottom over the cooldown; its dark key shows where it has reached
			local lightClip = new("Frame", "LightClip", cap, {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromScale(0.5, 1),
				Size = UDim2.fromScale(1, 1),
				ClipsDescendants = true,
				ZIndex = 2,
			})
			local light = lightCap:Clone()
			light.Name = "Light"
			light.AnchorPoint = Vector2.new(0.5, 1)
			light.Position = UDim2.fromScale(0.5, 1)
			light.Size = UDim2.fromScale(1, 1)
			light.ZIndex = 1
			for _, d in light:GetChildren() do
				if d.ClassName == "UIShadow" then
					d:Destroy()
				end
			end
			local lightCorner = light:FindFirstChildOfClass("UICorner")
			if lightCorner then
				lightCorner.CornerRadius = UDim.new(5 / CAP_H, 0)
			end
			local dark = (light :: any).Key :: TextLabel
			dark.Name = "KeyDark"
			dark.Text = hint.Key
			dark.Position = key.Position
			dark.Size = key.Size
			light.Parent = lightClip
			local flash = new("Frame", "Flash", cap, { BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 3 })
			corner(flash, 5 / CAP_H)
		else
			local flash = new("Frame", "Flash", cap, { BackgroundColor3 = Color3.fromRGB(255, 75, 75), ZIndex = 3 })
			corner(flash, 5 / CAP_H)
		end
		cap.Parent = btn
	end

	------------------------------------------------------------------------------------------------ the agents' switches
	local feed = screen:FindFirstChild("KillFeed")
	if feed then
		feed:SetAttribute("FeedStyle", "Strip")
		feed:SetAttribute("LeadInset", 0)
	end
	local crosshair = screen:FindFirstChild("Crosshair")
	if crosshair then
		crosshair:SetAttribute("GaugeStyle", "Arc")
	end

	gui.Parent = DRAFTS
	local counts = {}
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiObject") then
			counts[d.ClassName] = (counts[d.ClassName] or 0) + 1
		end
	end
	local parts = {}
	for class, n in counts do
		table.insert(parts, class .. "=" .. n)
	end
	table.sort(parts)
	local anchors = 0
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) and not d:IsDescendantOf((gui :: any).Screen.KeyBar) then
			anchors += 1
		end
	end
	return string.format("built %s: %s | key bar %.1f..%.1f (pad shifts G %.1f, Settings %.1f) | anchors off 0.5 outside KeyBar: %d",
		gui:GetFullName(), table.concat(parts, ", "), left, right, grenadeShift, settingsShift, anchors)
end)
if recording then
	ChangeHistoryService:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	error(result, 0)
end
return result
