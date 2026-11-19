-- Builds StarterGui.UI.Drafts.EquipScreen (the Equip frame template, reference/equip_frame/PLAN.md §4) from parts of the
-- live templates, so it has the game's exact look: the shop's tile face (WeaponShopScreen Owned1Btn / Owned2Btn), the
-- LOADOUTS card (LoadoutScreen Loadout1Btn / Loadout2Btn), the lobby SPAWN jelly, the BACK jelly, the lobby key cap and
-- the death screen's pill. Design 1920x1080 on a centred 16:9 Board; every GuiObject anchored at 0.5, 0.5.
-- Refuses to overwrite an existing draft. Run in Edit mode (loadstring from the bridge server). One undo step.
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local UI = game.StarterGui.UI
local drafts = UI:FindFirstChild("Drafts")
assert(drafts, "no StarterGui.UI.Drafts")
assert(drafts:FindFirstChild("EquipScreen") == nil and UI:FindFirstChild("EquipScreen") == nil, "EquipScreen exists already: refusing to overwrite")

local shop = UI.WeaponShopScreen
local tileNormal = shop:FindFirstChild("Owned1Btn", true)
local tileSelected = shop:FindFirstChild("Owned2Btn", true)
local loadouts = UI:FindFirstChild("LoadoutScreen") or drafts:FindFirstChild("LoadoutScreen")
local card1 = loadouts:FindFirstChild("Loadout1Btn", true)
local card2 = loadouts:FindFirstChild("Loadout2Btn", true)
local spawnSrc = UI.LobbyScreen:FindFirstChild("SpawnBtn", true)
local backSrc = loadouts:FindFirstChild("BackBtn", true)
local pillSrc = UI.SplattedScreen:FindFirstChild("SuperJumpHint", true).Pill
assert(tileNormal and tileSelected and card1 and card2 and spawnSrc and backSrc and pillSrc, "a source part is missing")
local keycapSrc = spawnSrc:FindFirstChild("Keycap")
local textSrc = spawnSrc:FindFirstChild("Title")
assert(keycapSrc and textSrc, "SPAWN keycap / title missing")

local W, H = 1920, 1080
local function P(x, y) return UDim2.fromScale(x / W, y / H) end
local function S(w, h) return UDim2.fromScale(w / W, h / H) end
local CENTER = Vector2.new(0.5, 0.5)

local function frame(name, parent, pos, size, z)
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = CENTER
	f.Position = pos
	f.Size = size
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.ZIndex = z or 1
	f.Parent = parent
	return f
end

-- a text pair (Shadow + Text) like every designer label
local function label(name, parent, text, pos, size, z, color)
	local t = textSrc:Clone()
	t.Name = name
	t.AnchorPoint = CENTER
	t.Position = pos
	t.Size = size
	t.ZIndex = z or 3
	for _, child in t:GetChildren() do
		if child:IsA("TextLabel") then
			child.Text = text
			child.TextScaled = true
			if child.Name == "Text" and color then
				child.TextColor3 = color
			end
		end
	end
	t.Parent = parent
	return t
end

local function keycap(name, parent, key, pos, size, z)
	local k = keycapSrc:Clone()
	k.Name = name
	k.AnchorPoint = CENTER
	k.Position = pos
	k.Size = size
	k.ZIndex = z or 4
	local keyLabel = k:FindFirstChild("Key")
	if keyLabel then
		keyLabel.Text = key
	end
	k.Parent = parent
	return k
end

-- the shop tile's face (gradient, corner, stroke, drop shadow, shine, outline) + the selected look's glow and check
local function tileFace(parent, z)
	local face = tileNormal:Clone()
	face.Name = "Face"
	face.AnchorPoint = CENTER
	face.Position = UDim2.fromScale(0.5, 0.5)
	face.Size = UDim2.fromScale(1, 1)
	face.ZIndex = z or 2
	local icon = face:FindFirstChild("Icon")
	if icon then icon:Destroy() end
	for _, child in face:GetChildren() do
		if child:IsA("UIShadow") then child.Name = "DropShadow"; child.ZIndex = -2 end
	end
	for _, child in tileSelected:GetChildren() do
		if child:IsA("UIShadow") and child.Color.G > 0.5 then -- the lime glow
			local glow = child:Clone()
			glow.Name = "Glow"
			glow.Transparency = 1
			glow.ZIndex = -1
			glow.Parent = face
		end
	end
	local check = tileSelected:FindFirstChild("Check"):Clone()
	check.Visible = false
	check.Parent = face
	local outline = face:FindFirstChild("Outline")
	if outline then
		local stroke = outline:FindFirstChildOfClass("UIStroke")
		local lime = tileSelected:FindFirstChild("Outline"):FindFirstChildOfClass("UIStroke")
		outline:SetAttribute("NormalColor", stroke.Color)
		outline:SetAttribute("NormalTransparency", stroke.Transparency)
		outline:SetAttribute("SelectedColor", lime.Color)
		outline:SetAttribute("SelectedTransparency", lime.Transparency)
	end
	local render = frame("Render", face, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.9, 0.9), 3)
	render:SetAttribute("Note", "WeaponModels.icon goes here (a gun's 3D render)")
	local pic = Instance.new("ImageLabel")
	pic.Name = "Icon"
	pic.AnchorPoint = CENTER
	pic.Position = UDim2.fromScale(0.5, 0.5)
	pic.Size = UDim2.fromScale(0.62, 0.62)
	pic.BackgroundTransparency = 1
	pic.ScaleType = Enum.ScaleType.Fit
	pic.Image = ""
	pic.ZIndex = 3
	pic.Parent = face
	face.Parent = parent
	return face
end

local recording = ChangeHistoryService:TryBeginRecording("Build EquipScreen draft")
local ok, err = pcall(function()
	local gui = Instance.new("ScreenGui")
	gui.Name = "EquipScreen"
	gui.Enabled = false
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.IgnoreGuiInset = loadouts.IgnoreGuiInset
	gui.ScreenInsets = loadouts.ScreenInsets
	gui:SetAttribute("DesignWidth", W)
	gui:SetAttribute("DesignHeight", H)
	gui:SetAttribute("Note", "Equip frame (reference/equip_frame/PLAN.md). Temporary design built from the live shop / LOADOUTS / lobby parts, 2026-10-13. Bound by Controllers.EquipController (EquipView).")

	local screen = frame("Screen", gui, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), 1)
	-- join only: a navy backdrop over the lobby HUD (EquipView shows it in Join mode)
	local backdrop = frame("Backdrop", screen, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1.2, 1.2), 0)
	backdrop.BackgroundColor3 = Color3.fromRGB(12, 8, 30)
	backdrop.BackgroundTransparency = 0.1
	backdrop.Active = true
	backdrop.Visible = false
	local board = frame("Board", screen, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), 1)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = W / H
	aspect.AspectType = Enum.AspectType.FitWithinMaxSize
	aspect.DominantAxis = Enum.DominantAxis.Width
	aspect.Parent = board

	-- header pill: map and mode
	local header = frame("Header", board, P(960, 138), S(660, 54), 2)
	local pill = pillSrc:Clone()
	pill.Name = "Pill"
	pill.AnchorPoint = CENTER
	pill.Position = UDim2.fromScale(0.5, 0.5)
	pill.Size = UDim2.fromScale(1, 1)
	pill.ZIndex = 1
	for _, d in pill:GetDescendants() do -- the death screen pill's own "Hold" / "To Plan A SuperJump" labels
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			d:Destroy()
		end
	end
	pill.Parent = header
	label("Label", header, "TIDEWATER  •  TEAM DEATHMATCH", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.9, 0.6), 3)

	-- the 4 slots
	local slotLabels = { "PRIMARY", "SECONDARY", "UTILITY", "ABILITY" }
	for i = 1, 4 do
		local x = 960 + (i - 2.5) * 156
		local slot = frame("Slot" .. i, board, P(x, 282), S(128, 128), 3)
		tileFace(slot, 2)
		label("Caption", slot, slotLabels[i], UDim2.fromScale(0.5, -0.219), UDim2.fromScale(1.4, 0.21), 3, Color3.fromRGB(207, 201, 240))
		label("ItemName", slot, "Ink AK", UDim2.fromScale(0.5, 1.266), UDim2.fromScale(1.375, 0.25), 3)
	end

	-- the selection outline (the clip's thick white ring)
	local outline = frame("Outline", board, P(960 - 1.5 * 156, 282), S(152, 152), 6)
	local ring = Instance.new("UIStroke")
	ring.Color = Color3.new(1, 1, 1)
	ring.Thickness = 7
	ring.LineJoinMode = Enum.LineJoinMode.Round
	ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ring:SetAttribute("BaseThickness", 7)
	ring.Parent = outline
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.2, 0)
	corner.Parent = outline
	local edge = frame("Edge", outline, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.86, 0.86), 6)
	local edgeStroke = Instance.new("UIStroke")
	edgeStroke.Color = Color3.fromRGB(10, 7, 18)
	edgeStroke.Thickness = 3
	edgeStroke:SetAttribute("BaseThickness", 3)
	edgeStroke.Parent = edge
	local edgeCorner = corner:Clone()
	edgeCorner.CornerRadius = UDim.new(0.18, 0)
	edgeCorner.Parent = edge

	-- category line: Q < PRIMARY > E, and the description under it
	local category = frame("Category", board, P(960, 438), S(760, 52), 4)
	label("Title", category, "PRIMARY", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.42, 1), 3)
	keycap("PrevKey", category, "Q", UDim2.fromScale(0.16, 0.5), UDim2.fromScale(0.055, 0.8), 4)
	keycap("NextKey", category, "E", UDim2.fromScale(0.84, 0.5), UDim2.fromScale(0.055, 0.8), 4)
	label("PrevArrow", category, "◀", UDim2.fromScale(0.235, 0.5), UDim2.fromScale(0.04, 0.5), 3, Color3.fromRGB(207, 201, 240))
	label("NextArrow", category, "▶", UDim2.fromScale(0.765, 0.5), UDim2.fromScale(0.04, 0.5), 3, Color3.fromRGB(207, 201, 240))
	label("Description", board, "Ink AK  •  Assault Rifle  •  Full-auto, no recoil: six body hits splat.", P(960, 482), S(980, 30), 4, Color3.fromRGB(233, 230, 251))

	-- choice tiles: one prototype the binder copies per item
	local choices = frame("Choices", board, P(960, 582), S(1150, 190), 5)
	local tile = frame("Tile", choices, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(164 / 1150, 164 / 190), 2)
	tile.Visible = false
	local face = tileFace(tile, 2)
	local render = face:FindFirstChild("Render")
	render.Size = UDim2.fromScale(1.24, 1.24)
	render.Position = UDim2.fromScale(0.5, 0.36)
	face:FindFirstChild("Icon").Position = UDim2.fromScale(0.5, 0.42)
	label("ItemName", face, "Ink AK", UDim2.fromScale(0.5, 0.84), UDim2.fromScale(0.9, 0.2), 5)

	-- quick loadouts: the 4 saved loadouts, the LOADOUTS card look
	local quick = frame("QuickLoadouts", board, P(222, 470), S(276, 460), 4)
	label("Title", quick, "QUICK LOADOUTS", UDim2.fromScale(0.45, 0.048), UDim2.fromScale(0.82, 0.07), 3, Color3.fromRGB(207, 201, 240))
	keycap("Keycap", quick, "1-4", UDim2.fromScale(0.93, 0.048), UDim2.fromScale(0.13, 0.06), 4)
	for i = 1, 4 do
		local root = frame("Loadout" .. i, quick, UDim2.fromScale(0.5, 0.204 + (i - 1) * 0.2087), UDim2.fromScale(1, 84 / 460), 3)
		local cardFace = card1:Clone()
		cardFace.Name = "Face"
		cardFace.AnchorPoint = CENTER
		cardFace.Position = UDim2.fromScale(0.5, 0.5)
		cardFace.Size = UDim2.fromScale(1, 1)
		cardFace.ZIndex = 2
		for _, child in cardFace:GetChildren() do
			if child:IsA("GuiObject") and child.Name ~= "Halftone" and child.Name ~= "Splatter" and child.Name ~= "Shine" and child.Name ~= "Outline" and child.Name ~= "Number" then
				child:Destroy()
			end
		end
		local number = cardFace:FindFirstChild("Number")
		if number then
			number.Position = UDim2.fromScale(0.09, 0.5)
			number.Size = UDim2.fromScale(0.14, 0.46)
			for _, d in number:GetDescendants() do
				if d:IsA("TextLabel") then d.Text = tostring(i) end
			end
		end
		frame("Primary", cardFace, UDim2.fromScale(0.42, 0.42), UDim2.fromScale(0.42, 0.7), 4)
		frame("Secondary", cardFace, UDim2.fromScale(0.71, 0.4), UDim2.fromScale(0.22, 0.56), 4)
		frame("Utility", cardFace, UDim2.fromScale(0.9, 0.28), UDim2.fromScale(0.13, 0.42), 4)
		frame("Ability", cardFace, UDim2.fromScale(0.9, 0.72), UDim2.fromScale(0.11, 0.36), 4)
		label("ItemName", cardFace, "Ink AK", UDim2.fromScale(0.42, 0.84), UDim2.fromScale(0.5, 0.26), 5)
		label("Saved", cardFace, "SAVED", UDim2.fromScale(0.72, 0.86), UDim2.fromScale(0.2, 0.2), 6, Color3.fromRGB(174, 238, 34)).Visible = false
		local check = tileSelected:FindFirstChild("Check"):Clone()
		check.Position = UDim2.fromScale(0.97, 0.06)
		check.Size = UDim2.fromScale(0.15, 0.48)
		check.Visible = false
		check.ZIndex = 7
		check.Parent = cardFace
		cardFace.Parent = root
	end
	label("Hint", quick, "Tap a loadout to respawn with it", UDim2.fromScale(0.5, 0.987), UDim2.fromScale(1, 0.05), 3, Color3.fromRGB(207, 201, 240))

	-- join only: the lobby's SPAWN jelly and the BACK jelly
	local spawnBtn = spawnSrc:Clone()
	spawnBtn.AnchorPoint = CENTER
	spawnBtn.Position = P(960, 852)
	spawnBtn.Size = S(440, 202)
	spawnBtn.ZIndex = 5
	spawnBtn.Visible = false
	spawnBtn.Parent = board
	local backBtn = backSrc:Clone()
	backBtn.AnchorPoint = CENTER
	backBtn.Position = P(214, 996)
	backBtn.Size = S(300, 83)
	backBtn.ZIndex = 5
	backBtn.Visible = false
	backBtn.Parent = board

	-- looks the binder reads: the LOADOUTS screen's selected card
	local looks = Instance.new("Folder")
	looks.Name = "Looks"
	looks.Parent = screen
	local selectedCard = card2:Clone()
	selectedCard.Name = "CardSelected"
	selectedCard.Visible = false
	for _, child in selectedCard:GetChildren() do
		if child:IsA("GuiObject") and child.Name ~= "Outline" then
			child:Destroy()
		end
	end
	selectedCard.Parent = looks

	-- every GuiObject anchored at 0.5, 0.5 (the user's rule)
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiObject") then
			d.AnchorPoint = CENTER
		end
	end
	gui.Parent = drafts
end)
if recording then
	ChangeHistoryService:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	error(err)
end
local count = 0
for _, d in drafts.EquipScreen:GetDescendants() do
	if d:IsA("GuiObject") then count += 1 end
end
return "built Drafts.EquipScreen: " .. count .. " GuiObjects"
