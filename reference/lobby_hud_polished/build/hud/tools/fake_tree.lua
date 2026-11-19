-- A minimal stand-in for Drafts.LobbyScreen_Polished (CONTRACT §2 paths, PLAN §1 / preview hud.js rects, design px),
-- for HudPolished's smoke test, previews and spec until lhp-import's template lands. Everything at AnchorPoint 0.5,
-- Scale of its parent. Returns build(name) -> ScreenGui (not parented).
local DW, DH = 1920, 1080

local function make(class: string, name: string, parent: Instance?, rect: { number }, prect: { number }): any
	local inst = Instance.new(class)
	inst.Name = name
	local x, y, w, h = rect[1], rect[2], rect[3], rect[4]
	local px, py, pw, ph = prect[1], prect[2], prect[3], prect[4]
	inst.AnchorPoint = Vector2.new(0.5, 0.5)
	inst.Position = UDim2.fromScale((x + w / 2 - px) / pw, (y + h / 2 - py) / ph)
	inst.Size = UDim2.fromScale(w / pw, h / ph)
	if inst:IsA("GuiObject") then
		inst.BackgroundTransparency = 1
		inst.BorderSizePixel = 0
	end
	if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
		inst.Image = "rbxassetid://100490368720940"
	end
	if inst:IsA("TextLabel") or inst:IsA("TextButton") then
		inst.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
		inst.TextScaled = true
		inst.TextColor3 = Color3.new(1, 1, 1)
	end
	inst.Parent = parent
	return inst
end

local function build(name: string?): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name or "LobbyScreen_PolishedFake"
	gui.Enabled = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	for key, value in {
		Version = "LobbyHUDNewPolished",
		Figma = "1256:83 LobbyHUDNewPolished",
		DesignWidth = DW,
		DesignHeight = DH,
		Built = "fake tree (lhp-hud tools/fake_tree.lua)",
		CurrencyScale = 0.8,
		LitRest = "Loadout",
		LightInk = "Tab",
		BadgeDim = false,
		LabelFont = "Fredoka",
		StatusStyle = "Figma",
		PlayersRows = "Top4You",
		PlayersArrow = "Slide",
		PhoneLayout = "Touch",
		TvSafe = 0.9,
		TvScale = 1.12,
		Glide = true,
		FocusStepBack = true,
		SoonStyle = "Bubble",
		TopBarRest = "Gear",
	} :: { [string]: any } do
		gui:SetAttribute(key, value)
	end
	local SCREEN = { 0, 0, DW, DH }
	local screen = make("Frame", "Screen", gui, SCREEN, SCREEN)
	local scrim = make("Frame", "Scrim", screen, { 0, 760, DW, 320 }, SCREEN)
	scrim.BackgroundTransparency = 0
	scrim.BackgroundColor3 = Color3.new(0, 0, 0)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.32) })
	gradient.Parent = scrim

	local HB = { 583, 898, 756, 182 }
	local hotbar = make("Frame", "Hotbar", screen, HB, SCREEN)
	make("ImageLabel", "Plate", hotbar, { 633, 954, 656, 98 }, HB)
	local LR = { 583, 898, 273, 234 }
	local lightFrame = make("Frame", "Light", hotbar, LR, HB)
	make("ImageLabel", "Glow", lightFrame, { 583, 898, 273, 234 }, LR)
	make("ImageLabel", "Shadow", lightFrame, { 675, 958, 85, 89 }, LR).ImageTransparency = 0.7
	make("ImageLabel", "Holder", lightFrame, { 681, 946, 85, 89 }, LR)
	local CR = { 633, 925, 656, 135 }
	local categories = make("Frame", "Categories", hotbar, CR, HB)
	local TABS = {
		{ "Loadout", 662.88, 948.18 - 24.5, 764 },
		{ "Inventory", 792.54, 946, 896.57 },
		{ "Shop", 901.37, 950.62, 996 },
		{ "Gamemodes", 1017.61, 950.62, 1113 },
		{ "Pass", 1137.73, 946.74, 1233 },
	}
	for _, d in TABS do
		local cx = d[2] + 116.25 / 2
		local BR = { cx - 62, 944, 124, 98 }
		local button = make("ImageButton", d[1] .. "Btn", categories, BR, CR)
		button.Image = ""
		local icon = make("ImageLabel", "Icon", button, { d[2], d[3], 116.25, 78.2 }, BR)
		icon.ImageTransparency = if d[1] == "Loadout" then 0 else 0.73
		local title = make("TextLabel", "Title", button, { cx - 55, 1027, 110, 23 }, BR)
		title.Text = string.upper(d[1])
		local BD = { d[4], 944, 35, 35 }
		local badge = make("Frame", "Badge", button, BD, BR)
		local dot = make("Frame", "Dot", badge, { d[4] + 3.5, 947.5, 28, 28 }, BD)
		dot.BackgroundTransparency = 0
		dot.BackgroundColor3 = Color3.fromRGB(255, 51, 51)
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = dot
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 2.2
		stroke.Color = Color3.fromRGB(10, 7, 18)
		stroke:SetAttribute("BaseThickness", 2.2)
		stroke.Parent = dot
		make("TextLabel", "Count", badge, { d[4] + 6, 950, 23, 23 }, BD).Text = "2"
	end

	local SB = { 836, 818, 250, 111 }
	local spawn = make("ImageButton", "SpawnBtn", screen, SB, SCREEN)
	spawn.Image = ""
	local BL = { 834, 816, 254, 115 }
	local blob = make("Frame", "Blob", spawn, BL, SB)
	for k, r in {
		{ 834, 816, 24, 29 },
		{ 837.83, 848.41, 9, 11 },
		{ 1065.75, 891.75, 9, 11 },
		{ 1068.12, 845.76, 20, 25 },
		{ 1004.48, 906.34, 20, 25 },
		{ 878.98, 906.34, 20, 25 },
	} do
		make("ImageLabel", "Bubble" .. k, blob, r, BL)
	end
	local body = make("ImageLabel", "Body", blob, { 852.02, 824.33, 210, 91 }, BL)
	body:SetAttribute("ShineMask", "rbxassetid://86700261523352")
	make("ImageLabel", "Shade", blob, { 855.59, 824.44, 189, 91 }, BL)
	make("ImageLabel", "Swirls", blob, { 855.73, 829.9, 202, 81 }, BL)
	make("ImageLabel", "Shine", blob, { 855.49, 831.98, 200, 73 }, BL)
	local TR = { 875.84, 846.29, 160, 50 }
	local title = make("Frame", "Title", spawn, TR, SB)
	make("TextLabel", "Shadow", title, { 875.84, 848.29, 160, 50 }, TR).Text = "SPAWN"
	local text = make("TextLabel", "Text", title, TR, TR)
	text.Text = "SPAWN"
	local KR = { 941, 905, 30, 30 }
	local keycap = make("Frame", "Keycap", spawn, KR, SB)
	keycap.Visible = false
	make("TextLabel", "Key", keycap, KR, KR).Text = "F"

	local PR = { 1097, 843, 106, 50 }
	local party = make("Frame", "Party", screen, PR, SCREEN)
	local MR = { 1097, 843, 50, 50 }
	local me = make("Frame", "Me", party, MR, PR)
	me.BackgroundTransparency = 0
	me.BackgroundColor3 = Color3.fromRGB(26, 26, 26)
	make("ImageLabel", "Headshot", me, { 1101, 847, 42, 42 }, MR)
	local IR = { 1153, 843, 50, 50 }
	local invite = make("ImageButton", "InviteBtn", party, IR, PR)
	invite.Image = ""
	invite.BackgroundTransparency = 0
	invite.BackgroundColor3 = Color3.fromRGB(26, 26, 26)
	make("ImageLabel", "Plus", invite, { 1165, 855, 26, 26 }, IR)

	local CU = { 19, 898, 270, 143 }
	local currency = make("Frame", "Currency", screen, CU, SCREEN)
	for _, d in {
		{ "Coins", { 25, 898, 264, 60 }, { 56, 902, 233, 52 }, { 25, 898, 60, 60 }, { 88.6, 911.5, 140, 40 }, { 242.18, 906.77, 42, 42 } },
		{ "Gems", { 19, 967, 270, 74 }, { 56, 978, 233, 52 }, { 19, 967, 74, 74 }, { 88.98, 987.5, 140, 40 }, { 239.8, 982.57, 42, 42 } },
	} do
		local RR = d[2]
		local row = make("Frame", d[1], currency, RR, CU)
		local holder = make("Frame", "Holder", row, d[3], RR)
		holder.BackgroundTransparency = 0.1
		holder.BackgroundColor3 = Color3.fromRGB(14, 14, 14)
		make("ImageLabel", "Icon", row, d[4], RR)
		make("TextLabel", "Counter", row, d[5], RR).Text = "999,999"
		local AR = d[6]
		local add = make("ImageButton", "AddBtn", row, AR, RR)
		make("ImageLabel", "Icon", add, { AR[1] + 9, AR[2] + 9, 24, 24 }, AR)
	end

	make("Frame", "Status", screen, { 1467, 26, 419, 26 }, SCREEN)
	make("Frame", "Players", screen, { 1539, 77, 348, 246 }, SCREEN)
	make("Frame", "TopBar", screen, { 1647, 29, 194, 64 }, SCREEN)
	return gui
end

return build
