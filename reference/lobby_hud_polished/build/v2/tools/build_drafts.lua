-- (2026-11-05, build/v2/CHANGES.md) The user: "Look back at the LobbyHUDNewPolished1 located within figma and replace the
-- current Bottom bar with the new one I made in figma. Also replace the Match Making with the new one as well."
-- Builds two drafts from the LIVE templates (all their switches carried over) without touching the live screens:
--   Drafts.LobbyScreen_PolishedV2          = UI.LobbyScreen with Screen.Hotbar rebuilt from Figma 1256:393 (Group 522)
--   Drafts.MatchmakingScreen_MatchingBarV2 = UI.MatchmakingScreen with Screen.Bar.Pose rebuilt from Figma 1528:1946
-- Boxes are Figma 1256:83 frame px (1920 x 1080); every part keeps its name (HudPolished / MatchingBar find them by path).
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local drafts = UI:WaitForChild("Drafts")
local liveLobby = UI:FindFirstChild("LobbyScreen")
local liveMM = UI:FindFirstChild("MatchmakingScreen")
assert(liveLobby ~= nil and liveLobby:GetAttribute("Version") == "LobbyHUDNewPolished", "UI.LobbyScreen is not LobbyHUDNewPolished")
assert(liveMM ~= nil and liveMM:GetAttribute("Version") == "MatchingBar", "UI.MatchmakingScreen is not the Matching Bar")
assert(drafts:FindFirstChild("LobbyScreen_PolishedV2") == nil, "Drafts.LobbyScreen_PolishedV2 already exists")
assert(drafts:FindFirstChild("MatchmakingScreen_MatchingBarV2") == nil, "Drafts.MatchmakingScreen_MatchingBarV2 already exists")

local BUILT = "2026-11-05 build/v2 (reference/lobby_hud_polished/build/v2/CHANGES.md)"
local IMG = {
	Plate = "rbxassetid://112965983256554", -- white trapezoid, r 15 (Figma 1256:87 Bar) - the UIGradient colours it
	Pill = "rbxassetid://82849283782975", -- Pill Outline 1528:1947 (capsule minus the two notches)
	PanelPlate = "rbxassetid://130036844177292", -- Status Panel 1528:1957 without texts / hourglass (panel + grunge + splats)
	CancelBase = "rbxassetid://116641264063609", -- Cancel Button 1528:1965 without the X (rim, ring, face, halftone, 3 splats)
	CancelLime = "rbxassetid://123008101281676", -- the same, the face #C1F439 -> #9FDB22 (Match found!)
}

-- box = { x0, y0, x1, y1 } design px; parent = the parent's box; Scale only, AnchorPoint 0.5, 0.5
local function place(inst: GuiObject, parent: { number }, box: { number })
	local pw, ph = parent[3] - parent[1], parent[4] - parent[2]
	inst.AnchorPoint = Vector2.new(0.5, 0.5)
	inst.Position = UDim2.fromScale(((box[1] + box[3]) / 2 - parent[1]) / pw, ((box[2] + box[4]) / 2 - parent[2]) / ph)
	inst.Size = UDim2.fromScale((box[3] - box[1]) / pw, (box[4] - box[2]) / ph)
end
local function need(parent: Instance, path: string): any
	local node: Instance = parent
	for part in string.gmatch(path, "[^%.]+") do
		node = node:FindFirstChild(part) :: Instance
		assert(node ~= nil, "missing " .. path)
	end
	return node
end

local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("LobbyHUD v2 drafts (bar + Matching Bar)")
local ok, err = pcall(function()
	-- ---------------------------------------------------------------- the bottom bar
	local gui = liveLobby:Clone()
	gui.Name = "LobbyScreen_PolishedV2"
	gui.Enabled = false
	local hotbar = need(gui, "Screen.Hotbar")
	local HOTBAR = { 583, 898, 1339, 1080 } -- the section (unchanged: holds the raised icon and the glow)

	-- the strip: Figma's GRADIENT_LINEAR top -> bottom: #171B2D 0 % (0) -> 86 % (0.42) -> #10131F 97 % (1), on the shape's box
	local plate = need(hotbar, "Plate") :: ImageLabel
	for _, kid in plate:GetChildren() do
		kid:Destroy()
	end
	plate.Image = IMG.Plate
	plate.ImageColor3 = Color3.new(1, 1, 1)
	plate.ImageTransparency = 0
	plate.ScaleType = Enum.ScaleType.Stretch
	place(plate, HOTBAR, { 638.5, 953.96, 1284.0, 1050.96 })
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(23, 27, 45)),
		ColorSequenceKeypoint.new(0.42, Color3.fromRGB(23, 27, 45)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 19, 31)),
	})
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.42, 0.14),
		NumberSequenceKeypoint.new(1, 0.03),
	})
	gradient.Parent = plate
	plate:SetAttribute("Note", "2026-11-05 Figma 1256:87 Bar: a white trapezoid (r 15) picture + this UIGradient = Figma's fill (#171B2D 0 % -> 86 % at 0.42 -> #10131F 97 %): recolour / refade it here")

	-- the lit splat: the same art, under LOADOUT where Figma draws it now (-14, +3 px); its parts keep their offsets
	place(need(hotbar, "Light"), HOTBAR, { 667, 949, 752, 1038 })

	-- the five tabs: Figma's even 124 px cells; icons on one rest row (LOADOUT drawn raised 29.3 px = gui LightLift)
	local cats = need(hotbar, "Categories")
	local CATS = { 651, 953, 1271, 1050.8 }
	place(cats, HOTBAR, CATS)
	local ICONS = {
		Loadout = { 648.9, 926.7, 765.1, 1004.9 },
		Inventory = { 773, 956, 889.3, 1034.2 },
		Shop = { 897, 956, 1013.3, 1034.2 },
		Gamemodes = { 1021, 956, 1137.3, 1034.2 },
		Pass = { 1145, 956, 1261.3, 1034.2 },
	}
	local LABEL_X = { Loadout = 707.5, Inventory = 831, Shop = 955.5, Gamemodes = 1079.5, Pass = 1203.5 }
	local LABEL_H, LABEL_CY = 21.48, 1039.9 -- Fredoka Bold 18.6 -> FredokaOne x1.155
	for i, name in { "Loadout", "Inventory", "Shop", "Gamemodes", "Pass" } do
		local tab = need(cats, name .. "Btn")
		local x0 = 651 + 124 * (i - 1)
		local cell = { x0, 953, x0 + 124, 1050.8 }
		place(tab, CATS, cell)
		local ib = ICONS[name]
		place(need(tab, "Icon"), cell, ib)
		place(need(tab, "IconShadow"), cell, { ib[1], ib[2] + 3, ib[3], ib[4] + 3 }) -- Figma's drop shadow: 3 px down
		local title = need(tab, "Title") :: TextLabel
		local lx = LABEL_X[name]
		place(title, cell, { lx - 60, LABEL_CY - LABEL_H / 2, lx + 60, LABEL_CY + LABEL_H / 2 })
		title.TextXAlignment = Enum.TextXAlignment.Center
		title:SetAttribute("Note", "FredokaOne 18.6 (2026-11-05 bar: Fredoka Bold 18.6), centred on its tab's icon; #E8F4FF lit / rest (DimTabs false)")
		-- the badge (not drawn in the 11-05 frame; it only shows when there is something to count): the icon's top-right
		local bx, by = ib[3] - 3.6, 956 + 11
		place(need(tab, "Badge"), cell, { bx - 17.5, by - 17.5, bx + 17.5, by + 17.5 })
	end
	gui:SetAttribute("LightLift", 29.3)
	gui:SetAttribute("BarDesign", "2026-11-05 Figma 1256:393 Group 522: gradient strip, even 124 px tabs, LOADOUT lifts 29.3 px (" .. BUILT .. ")")
	gui:SetAttribute("Built", tostring(gui:GetAttribute("Built")) .. " + " .. BUILT)
	gui.Parent = drafts

	-- ---------------------------------------------------------------- the Matching Bar
	local mm = liveMM:Clone()
	mm.Name = "MatchmakingScreen_MatchingBarV2"
	mm.Enabled = false
	local pose = need(mm, "Screen.Bar.Pose")
	local POSE = { 661, 77, 1243, 244 } -- the section (MatchingBar.lua SEC_*): unchanged
	for _, name in { "Pill", "PillLime" } do
		local pill = need(pose, name) :: ImageLabel
		pill.Image = IMG.Pill
		place(pill, POSE, { 699.26, 103.95, 1140.26, 232.95 })
	end
	-- the status panel: wider (237.9 -> 262 px), its round end now runs under the cancel button
	local panel = need(pose, "Panel")
	local PANEL = { 869.83, 112.28, 1131.79, 224.62 }
	place(panel, POSE, PANEL)
	local plateMM = need(panel, "Plate") :: ImageLabel
	plateMM.Image = IMG.PanelPlate
	place(plateMM, PANEL, { 868.83, 111.28, 1132.83, 225.78 })
	place(need(panel, "Status"), PANEL, { 928.0, 131.45, 1087.8, 166.15 }) -- same spots (the panel's top is 0.45 px higher)
	place(need(panel, "Clock"), PANEL, { 934.0, 169.45, 1044.0, 215.65 })
	place(need(panel, "Hourglass"), PANEL, { 902, 137.6, 921, 160.6 })
	-- the cancel button: 4 px higher (rim 1093-1243 x 90-240), new art with the three dark splats; X / Check / Hi keep their offsets
	local cancel = need(pose, "CancelBtn")
	place(cancel, POSE, { 1093, 90, 1243, 240 })
	need(cancel, "Base").Image = IMG.CancelBase
	need(cancel, "BaseLime").Image = IMG.CancelLime
	mm:SetAttribute("BarArt", "2026-11-05 Figma 1528:1946: wider status panel under the button, cancel button 4 px up with ink splats (" .. BUILT .. ")")
	mm:SetAttribute("Built", tostring(mm:GetAttribute("Built")) .. " + " .. BUILT)
	mm.Parent = drafts

	-- checks: every GuiObject anchored 0.5, 0.5
	local off = 0
	for _, root in { gui, mm } do
		for _, d in root:GetDescendants() do
			if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
				off += 1
			end
		end
	end
	return off
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	for _, n in { "LobbyScreen_PolishedV2", "MatchmakingScreen_MatchingBarV2" } do
		local d = drafts:FindFirstChild(n)
		if d then
			d:Destroy()
		end
	end
	error(err)
end
return "built Drafts.LobbyScreen_PolishedV2 + Drafts.MatchmakingScreen_MatchingBarV2 | anchors not 0.5,0.5: " .. tostring(err)
