-- (2026-11-18, build/newlobby/CHANGES.md) The user: "Redesign the HUD matching the new lobby design (See Image)" ->
-- "Lobby HUD in the game" -> "Build it" (the ★ picks Q-D1–Q-D12) + "Change the fonts within the Lobby to be Luckiest Guy".
-- Builds Drafts.LobbyScreen_NewLobby = the LIVE UI.LobbyScreen (every switch kept) with Figma NewInkShot 2214:2094:
--   Screen.Quests (Quest Progress 2336:38) in place of Screen.Missions; the green PLAY (2336:78) in SpawnBtn; the new coin /
--   gem counters (2368:245 / 2356:223); the party beside the bigger PLAY; every text in Luckiest Guy (box heights =
--   Figma's Luckiest Guy boxes, so TextScaled draws Figma's sizes). Every GuiObject anchored 0.5, 0.5. Edit mode only.
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local drafts = UI:WaitForChild("Drafts")
local live = UI:FindFirstChild("LobbyScreen")
assert(live ~= nil and live:GetAttribute("Version") == "LobbyHUDNewPolished", "UI.LobbyScreen is not LobbyHUDNewPolished")
assert((live :: any).Screen:FindFirstChild("Missions") ~= nil, "UI.LobbyScreen has no Missions Panel (expected the 11-12 lobby)")
assert((live :: any).Screen:FindFirstChild("Quests") == nil, "UI.LobbyScreen already has Quests")
assert(drafts:FindFirstChild("LobbyScreen_NewLobby") == nil, "Drafts.LobbyScreen_NewLobby already exists")
local A = {
	QuestCard = "rbxassetid://84483233479380",
	QuestShape = "rbxassetid://123732489280219",
	Gift = "rbxassetid://113826790252190",
	PlayRim = "rbxassetid://131287022882883",
	PlayPlate = "rbxassetid://73236088519138",
	PlayPlateMask = "rbxassetid://100631782897828",
	Pill = "rbxassetid://87970399461530",
	CoinPlus = "rbxassetid://137859808319213",
	GemPlus = "rbxassetid://123779178111537",
	PlusMask = "rbxassetid://80436143778333",
	Splat = "rbxassetid://100490368720940", -- InkSplat.Art.Splats[1] (tinted the row's #FF4FA3 on a click)
}
local BUILT = "2026-11-18 build/newlobby (reference/lobby_hud_polished/build/newlobby/CHANGES.md)"
local LG = Font.fromEnum(Enum.Font.LuckiestGuy)
local WHITE = Color3.new(1, 1, 1)
local hex = function(s: string): Color3
	return Color3.fromHex(s)
end

-- an Offset-placed GuiObject (the Quests panel: design px under its UIScale), anchored at its centre
local function new(class: string, name: string, parent: Instance?, box: { number }?, props: { [string]: any }?): any
	local o = Instance.new(class)
	o.Name = name
	if o:IsA("GuiObject") then
		local g = o :: GuiObject
		g.AnchorPoint = Vector2.new(0.5, 0.5)
		g.BorderSizePixel = 0
		g.BackgroundTransparency = 1
		if box ~= nil then
			g.Position = UDim2.fromOffset(box[1] + box[3] / 2, box[2] + box[4] / 2)
			g.Size = UDim2.fromOffset(box[3], box[4])
		end
	end
	for key, value in props or {} do
		(o :: any)[key] = value
	end
	o.Parent = parent
	return o
end
-- a Scale-placed box: `box` (x, y, w, h, design px of the frame) inside the parent box `pb`
local function scaleIn(inst: GuiObject, pb: { number }, box: { number })
	inst.AnchorPoint = Vector2.new(0.5, 0.5)
	inst.Position = UDim2.fromScale((box[1] + box[3] / 2 - pb[1]) / pb[3], (box[2] + box[4] / 2 - pb[2]) / pb[4])
	inst.Size = UDim2.fromScale(box[3] / pb[3], box[4] / pb[4])
end
-- a label's text height scaled about its centre (FredokaOne boxes were Figma x1.155; Luckiest Guy draws as Figma)
local function heightBy(inst: GuiObject, k: number)
	local s = inst.Size
	inst.Size = UDim2.new(s.X.Scale, s.X.Offset, s.Y.Scale * k, s.Y.Offset * k)
end
local function setHeight(inst: GuiObject, scaleY: number)
	local s = inst.Size
	inst.Size = UDim2.new(s.X.Scale, s.X.Offset, scaleY, 0)
end
local function luckiest(label: Instance?)
	if label ~= nil and (label:IsA("TextLabel") or label:IsA("TextButton")) then
		(label :: any).FontFace = LG
	end
end

local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("LobbyHUD new lobby draft")
local ok, err = pcall(function()
	local gui = live:Clone()
	gui.Name = "LobbyScreen_NewLobby"
	gui.Enabled = false
	local screen = gui:FindFirstChild("Screen") :: Instance
	local report = {}

	-- ---------------------------------------------------------------- 1. Quest Progress replaces the Missions Panel
	(screen :: any).Missions:Destroy()
	local host = new("Frame", "Quests", screen, nil, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 8 })
	host:SetAttribute("LayoutDecor", true)
	host:SetAttribute("LayoutNote", "laid out by HudQuests in px for each screen (Panel.Scale UIScale): Lobby/LobbyHudQuests.spec checks every screen; the generic layout audit can't read a UIScale'd panel")
	host:SetAttribute("Note", "2026-11-18 Quest Progress (Figma NewInkShot 2214:2094 › 2336:38): HudQuests fills and animates it. Panel parts are design px, sized by Panel.Scale")
	local O = Vector2.new(14, 382) -- the Panel's top-left in frame px (the first card's glow x, the gift's top y)
	local function q(x: number, y: number, w: number, h: number): { number }
		return { x - O.X, y - O.Y, w, h }
	end
	local panel = new("Frame", "Panel", host, { 0, 0, 372, 342 })
	new("UIScale", "Scale", panel)
	panel:SetAttribute("Note", "372 x 342 design px = Figma frame (14, 382)-(386, 724): the 3 rows with their pink glow and the gift")
	new("Frame", "Rows", panel, { 0, 0, 372, 342 }, { ZIndex = 1 })
	local gift = new("ImageLabel", "Gift", panel, q(19, 382, 61.44, 59.52), { Image = A.Gift, ScaleType = Enum.ScaleType.Stretch, ZIndex = 3 })
	gift:SetAttribute("Note", "your gift icon (placeholder in Figma): decoration; pops in with the rows, wiggles when a quest is done (Q-D8)")
	new("UIScale", "Pose", gift)
	new("Frame", "Fx", panel, { 0, 0, 372, 342 }, { ZIndex = 4 })
	local templates = new("Folder", "Templates", host)
	local row = new("Frame", "Row", templates, { 0, 0, 315.84, 85.44 }, { Visible = false })
	row:SetAttribute("Note", "a quest row (HudQuests clones it per quest; never shown here): Card (glow picture), Shine / Flash (shape masks), Tag, Text, Track { Fill }, Count, Splat (left end, on click)")
	new("UIScale", "Pose", row)
	new("ImageLabel", "Splat", row, { -26, 42.72 - 26, 52, 52 }, { Image = A.Splat, ImageColor3 = hex("FF4FA3"), Rotation = -18, Visible = false, ZIndex = 1 })
	new("ImageLabel", "Card", row, { -28, -30, 372, 141.5 }, { Image = A.QuestCard, ScaleType = Enum.ScaleType.Stretch, ZIndex = 2 })
	local shine = new("ImageLabel", "Shine", row, { 0, 0, 315.84, 85.44 }, { Image = A.QuestShape, ImageTransparency = 0.6, Visible = false, ZIndex = 3 })
	new("UIGradient", "Band", shine, nil, {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.34, 1),
			NumberSequenceKeypoint.new(0.45, 0.3),
			NumberSequenceKeypoint.new(0.5, 0.15),
			NumberSequenceKeypoint.new(0.55, 0.3),
			NumberSequenceKeypoint.new(0.66, 1),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Rotation = 20,
		Offset = Vector2.new(-1, 0),
	})
	new("ImageLabel", "Flash", row, { 0, 0, 315.84, 85.44 }, { Image = A.QuestShape, ImageTransparency = 1, Visible = false, ZIndex = 3 })
	new("TextLabel", "Tag", row, { 18.5 - 32, 42.72 - 7.5, 64, 15 }, { FontFace = LG, Text = "DAILY", TextSize = 15, TextColor3 = hex("AAA4AB"), Rotation = -90, ZIndex = 4 })
	new("TextLabel", "Text", row, { 35, 19.3, 255, 20 }, { FontFace = LG, Text = "Get 15 wins", TextSize = 20, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 })
	local track = new("Frame", "Track", row, { 37, 49.9, 212.2, 8.6 }, { BackgroundTransparency = 0, BackgroundColor3 = hex("2E3034"), ZIndex = 4 })
	new("UICorner", "Round", track, nil, { CornerRadius = UDim.new(0, 1) })
	local fill = new("Frame", "Fill", track, { 0, 0, 9.6, 8.6 }, { BackgroundTransparency = 0, BackgroundColor3 = WHITE, ZIndex = 5 })
	new("UICorner", "Round", fill, nil, { CornerRadius = UDim.new(0, 1) })
	new("UIGradient", "Shade", fill, nil, { Color = ColorSequence.new(hex("E3FDFF"), hex("7BE7F2")), Rotation = 90 })
	local count = new("TextLabel", "Count", row, { 258, 50.8, 29, 16 }, { FontFace = LG, Text = "1/15", TextSize = 16, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 })
	new("UIScale", "Pose", count)
	table.insert(report, "Quests built")

	-- ---------------------------------------------------------------- 2. the green PLAY (Figma 2336:78)
	local spawnBtn = (screen :: any).SpawnBtn :: GuiObject
	local FRAME = { 0, 0, 1920, 1080 }
	local RIM = { 804, 833, 313.5, 95 } -- the rim picture's box (627 x 190 px at 2x)
	scaleIn(spawnBtn, FRAME, RIM)
	local arc = spawnBtn:FindFirstChildOfClass("UIAspectRatioConstraint")
	if arc ~= nil then
		arc.AspectRatio = RIM[3] / RIM[4]
	end
	spawnBtn:SetAttribute("Pivot", Vector2.new(RIM[1] + RIM[3] / 2, RIM[2] + RIM[4]))
	spawnBtn:SetAttribute("Note", "2026-11-18 the green PLAY (Figma 2336:78): Body { Border = the rim picture, Fill = the plate picture + ShineMask }, Title PLAY in Luckiest Guy with a #058A62 outline; HudPolished animates it (Motion.Play)")
	local body = (spawnBtn :: any).Body
	local border = body.Border :: ImageLabel
	border.Image = A.PlayRim
	border.ImageColor3 = WHITE
	border:SetAttribute("Note", "Figma Rim: #04FF98 -> #3BFFE4 (a picture); PlayTint = true would tint it lime on hover")
	local oldFill = body:FindFirstChild("Fill")
	if oldFill ~= nil then
		oldFill:Destroy()
	end
	local plate = Instance.new("ImageLabel")
	plate.Name = "Fill"
	plate.BackgroundTransparency = 1
	plate.BorderSizePixel = 0
	plate.Image = A.PlayPlate
	plate.ScaleType = Enum.ScaleType.Stretch
	plate.ZIndex = 2
	scaleIn(plate, RIM, { 815.7, 842.6, 290.5, 75.5 })
	plate:SetAttribute("ShineMask", A.PlayPlateMask)
	plate:SetAttribute("Note", "Figma Plate: #11D386 -> #29D2B2 (a picture); the shine band runs through its ShineMask (the plate's white silhouette)")
	plate.Parent = body
	local title = (spawnBtn :: any).Title :: GuiObject
	scaleIn(title, RIM, { 961 - 120, 867, 240, 45 })
	title:SetAttribute("Note", "PLAY (gui SpawnTitle) / JOINING... (gui SpawningStem) - Luckiest Guy 45 white, a 4.5 px #058A62 outline")
	local titleText = (title :: any).Text :: TextLabel
	titleText.FontFace = LG
	titleText.TextColor3 = WHITE
	local outline = titleText:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke")
	outline.Name = "Outline"
	outline.Color = hex("058A62")
	outline.Thickness = 4.5
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	outline.LineJoinMode = Enum.LineJoinMode.Round
	outline:SetAttribute("BaseThickness", 4.5)
	outline.Parent = titleText
	local keycap = spawnBtn:FindFirstChild("Keycap")
	if keycap ~= nil then
		luckiest(keycap:FindFirstChild("Key"))
	end
	table.insert(report, "PLAY built")

	-- ---------------------------------------------------------------- 3. the party beside the bigger PLAY (★ Q-D3)
	local party = (screen :: any).Party :: GuiObject
	party.Position = UDim2.fromScale((1117.44 + 15 + 53) / 1920, 880.28 / 1080)
	party:SetAttribute("Note", "2026-11-18: not in the new Figma frame; kept beside the bigger PLAY (★ Q-D3) as the way into the Party screen")

	-- ---------------------------------------------------------------- 4. the coin / gem counters (Figma 2368:245 / 2356:223)
	local cur = (screen :: any).Currency :: GuiObject
	local CUR = { 28, 856, 278.5, 143.5 }
	scaleIn(cur, FRAME, CUR)
	local carc = cur:FindFirstChildOfClass("UIAspectRatioConstraint")
	if carc ~= nil then
		carc.AspectRatio = CUR[3] / CUR[4]
	end
	local rowsSpec = {
		Coins = { Box = { 41, 856, 265.5, 60 }, Y0 = 856, Icon = { 41, 856, 60, 60 }, Plus = A.CoinPlus },
		Gems = { Box = { 28, 926, 278.5, 73.5 }, Y0 = 932, Icon = { 28 + 6.75, 926 + 6.75, 60, 60 }, Plus = A.GemPlus },
	}
	for name, spec in rowsSpec do
		local r = (cur :: any)[name] :: GuiObject
		scaleIn(r, CUR, spec.Box)
		local holder = r:FindFirstChild("Holder")
		if holder ~= nil then
			holder:Destroy()
		end
		local pill = Instance.new("ImageLabel")
		pill.Name = "Pill"
		pill.BackgroundTransparency = 1
		pill.BorderSizePixel = 0
		pill.Image = A.Pill
		pill.ScaleType = Enum.ScaleType.Stretch
		pill.ZIndex = 1
		scaleIn(pill, spec.Box, { 64.3, spec.Y0 + 3.5, 172.5, 60 })
		pill.Parent = r
		local icon = (r :: any).Icon :: GuiObject
		scaleIn(icon, spec.Box, spec.Icon)
		local counter = (r :: any).Counter :: TextLabel
		scaleIn(counter, spec.Box, { 116, spec.Y0 + 15.9, 112, 35 })
		counter.FontFace = LG
		counter.TextColor3 = WHITE
		counter.TextXAlignment = Enum.TextXAlignment.Left
		local add = (r :: any).AddBtn :: ImageButton
		for _, c in add:GetChildren() do
			if c.Name == "Icon" then
				c:Destroy()
			end
		end
		add.Image = spec.Plus
		add.BackgroundTransparency = 1
		scaleIn(add, spec.Box, { 252, spec.Y0 + 9, 54.5, 49 })
		add:SetAttribute("ShineMask", A.PlusMask)
		r:SetAttribute("Note", "2026-11-18 Figma " .. (if name == "Coins" then "Coin Counter 2368:245" else "Gem Counter 2356:223") .. ": Pill, Icon, Counter (Luckiest Guy), AddBtn (+ ShineMask)")
	end
	table.insert(report, "Currency built")

	-- ---------------------------------------------------------------- 5. every lobby text in Luckiest Guy
	local K = 1 / 1.155 -- FredokaOne boxes were Figma x1.155; Luckiest Guy draws at Figma's size
	local hotbar = (screen :: any).Hotbar
	local cats = hotbar:FindFirstChild("Categories")
	if cats ~= nil then
		for _, d in cats:GetDescendants() do
			if d:IsA("TextLabel") then
				luckiest(d)
				if d.Name == "Title" then
					heightBy(d, 19 / 21.48) -- Figma's Luckiest Guy label box (19) vs the FredokaOne one (21.48)
				end
			end
		end
	end
	local players = (screen :: any).Players
	for _, d in players:GetDescendants() do
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			luckiest(d)
			heightBy(d, K)
		end
	end
	local top = (screen :: any).TopBar
	for _, d in top:GetDescendants() do
		if d:IsA("TextLabel") then
			luckiest(d)
			heightBy(d, K)
		elseif d:IsA("TextButton") then
			luckiest(d)
			local pad = d:FindFirstChildOfClass("UIPadding")
			if pad ~= nil then
				-- the X: its glyph = the box minus the padding; Luckiest Guy 20 = FredokaOne 23.1 x (1 / 1.155)
				local inner = 1 - pad.PaddingTop.Scale - pad.PaddingBottom.Scale
				local extra = inner * (1 - K) / 2
				pad.PaddingTop = UDim.new(pad.PaddingTop.Scale + extra, pad.PaddingTop.Offset)
				pad.PaddingBottom = UDim.new(pad.PaddingBottom.Scale + extra, pad.PaddingBottom.Offset)
			end
		end
	end
	local status = (screen :: any).Status
	local FIGMA_H = { Region = 16, Ping = 21, Fps = 21, Version = 19 } -- Figma's Luckiest Guy boxes (2214:2094, 11-18)
	for name, h in FIGMA_H do
		local label = status:FindFirstChild(name)
		if label ~= nil and label:IsA("TextLabel") then
			luckiest(label)
			setHeight(label, h / 26) -- the Status frame is 26 design px tall
		end
	end
	table.insert(report, "fonts set")

	-- ---------------------------------------------------------------- 6. the switches
	gui:SetAttribute("SpawnSize", 1.25) -- ★ Q-D4: the bar's scale (Figma 313 x 95 -> 392 x 118 px at 1080p)
	gui:SetAttribute("SpawnDesign", "PlayGreen")
	gui:SetAttribute("LabelFont", "Luckiest")
	gui:SetAttribute("TextFont", "Luckiest") -- the binders' own labels (HudPolished, HudCorner widths, SoonBubble)
	gui:SetAttribute("QuestsSize", 1.25) -- like MissionsSize 1.25 (D32)
	gui:SetAttribute("QuestsPhoneSize", 1.45) -- ★ Q-D10
	gui:SetAttribute("MissionsSize", nil)
	gui:SetAttribute("MissionsPhoneSize", nil)
	gui:SetAttribute("NewLobby", "2026-11-18 Figma NewInkShot 2214:2094 (LobbyHUDNewPolished1 copy)")
	gui:SetAttribute("Built", tostring(gui:GetAttribute("Built")) .. " + " .. BUILT)
	gui.Parent = drafts

	local off, count = 0, 0
	for _, x in gui:GetDescendants() do
		if x:IsA("GuiObject") then
			count += 1
			if x.AnchorPoint ~= Vector2.new(0.5, 0.5) then
				off += 1
			end
		end
	end
	return table.concat(report, ", ") .. string.format(" | %d GuiObjects, anchors not 0.5,0.5: %d", count, off)
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	local half = drafts:FindFirstChild("LobbyScreen_NewLobby")
	if half ~= nil then
		half:Destroy()
	end
	error(err)
end
return err
