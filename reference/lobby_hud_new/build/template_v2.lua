--[[
	template_v2.lua — the LobbyHUDNew runtime template (2026-10-19; reference/lobby_hud_new/PLAN.md §8 B2,
	build/CONTRACT.md). Run once in Studio Edit through the build server (checksum-first loader).

	Builds StarterGui.UI.Drafts.LobbyScreen_LobbyHUDNew from the checked Figma import
	Drafts.LobbyScreen_LobbyHUDNewImport (Figma 1049:606) plus three parts of the live LobyHUD screen, keeping the part
	names LobbyScreen.HudNew (and the specs) read:
	  * gui: Enabled = false, IgnoreGuiInset, DeviceSafeInsets, Sibling, ResetOnSpawn = false, the Scaler kept;
	    attributes Version = "LobbyHUDNew", Figma, FigmaNode, the switches GooTrail (D8), VersionStyle (D9),
	    SpawnKeycap (D10), LoadoutTitle (D5), PhoneScale / PhoneHeight (D11), FocusStepBack (D7), SoonStyle (D6),
	    and the goo trail's art (GooPuddle, GooGloss).
	  * Screen.Version: white 55 % (D9).
	  * Screen.Hotbar: Categories above the runtime goo trail (ZIndex 3); each Blob.Body gets its ShineMask (a white
	    silhouette of the jelly, uploaded 2026-10-19).
	  * Screen.SpawnBtn: Blob.Body ShineMask; a hidden Keycap copied from the live SPAWN (D10), its 50 px kept.
	  * Screen.Party (new, native: the Figma slots were rotated groups): Me (dark slot + Headshot) and InviteBtn
	    (dark slot + grey Plus), at the frame's 923 / 1003, 675, 75 x 75.
	  * Screen.Scrim and Screen.LobbySettingsBtn copied from the live screen; the gear moves to the top-right corner
	    (1836, 110) (D3).
	Every GuiObject is checked for AnchorPoint 0.5, 0.5. Refuses to overwrite an existing template.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local StarterGui = game:GetService("StarterGui")

local DW, DH = 1920, 1080
local ART = {
	MaskSpawn = "rbxassetid://137170343863179",
	MaskJelly = "rbxassetid://79485265579580",
	GooPuddle = "rbxassetid://96327984085665",
	GooGloss = "rbxassetid://82386097417223",
	Plus = "rbxassetid://119963420303313", -- the import's white + (R59)
}

local UI = StarterGui:FindFirstChild("UI")
local drafts = UI and UI:FindFirstChild("Drafts")
local import = drafts and drafts:FindFirstChild("LobbyScreen_LobbyHUDNewImport")
if import == nil then
	return "refused: StarterGui.UI.Drafts.LobbyScreen_LobbyHUDNewImport is missing"
end
if drafts:FindFirstChild("LobbyScreen_LobbyHUDNew") ~= nil then
	return "refused: Drafts.LobbyScreen_LobbyHUDNew already exists (rename it first)"
end
local live = UI:FindFirstChild("LobbyScreen")
local liveScreen = live and live:FindFirstChild("Screen")
local liveGear = liveScreen and liveScreen:FindFirstChild("LobbySettingsBtn")
local liveScrim = liveScreen and liveScreen:FindFirstChild("Scrim")
local liveSpawn = liveScreen and liveScreen:FindFirstChild("SpawnBtn")
local liveKeycap = liveSpawn and liveSpawn:FindFirstChild("Keycap")
if liveGear == nil or liveScrim == nil or liveKeycap == nil then
	return "refused: the live LobbyScreen lacks Screen.LobbySettingsBtn / Screen.Scrim / Screen.SpawnBtn.Keycap"
end
for _, key in { "GooPuddle", "GooGloss" } do
	if string.find(ART[key], "__", 1, true) then
		return "refused: the goo trail art id " .. key .. " was not filled in"
	end
end

local function stripIds(root: Instance)
	-- copies of live parts: their NCD ids would repeat the live screen's
	for _, item in { root, table.unpack(root:GetDescendants()) } do
		if item:GetAttribute("NCD_Id") ~= nil then
			item:SetAttribute("NCD_Id", nil)
		end
	end
end

local recording: string? = nil
pcall(function()
	recording = ChangeHistoryService:TryBeginRecording("LobbyHUDNew template")
end)

local ok, result = pcall(function()
	local gui = import:Clone() :: ScreenGui
	gui.Name = "LobbyScreen_LobbyHUDNew"
	gui.Enabled = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	gui:SetAttribute("DesignWidth", DW)
	gui:SetAttribute("DesignHeight", DH)
	gui:SetAttribute("Version", "LobbyHUDNew")
	gui:SetAttribute("Figma", "1049:606 LobbyHUDNew")
	gui:SetAttribute("FigmaNode", "Splatoon UI › InkShot › LobbyHUDNew (1049:606)")
	gui:SetAttribute("Built", "2026-10-19 template_v2.lua (reference/lobby_hud_new/build)")
	-- switches (the user's picks, 2026-10-19, all ★)
	gui:SetAttribute("GooTrail", true) -- D8
	gui:SetAttribute("VersionStyle", "White") -- D9 ("Frame" = the frame's black 38 %)
	gui:SetAttribute("SpawnKeycap", false) -- D10 (true = today's F sticker)
	gui:SetAttribute("LoadoutTitle", "Loadout") -- D5 ("Weapons" = today's)
	gui:SetAttribute("PhoneScale", 1.2) -- D11 (1 = as designed)
	gui:SetAttribute("PhoneHeight", 500)
	gui:SetAttribute("FocusStepBack", true) -- D7
	gui:SetAttribute("SoonStyle", "Bubble") -- D6 ("Notice" = today's notice line)
	gui:SetAttribute("GooPuddle", ART.GooPuddle)
	gui:SetAttribute("GooGloss", ART.GooGloss)

	local screen = gui:FindFirstChild("Screen") :: Frame
	assert(screen ~= nil, "the import has no Screen")

	-- the version line: white 55 % (D9)
	local version = screen:FindFirstChild("Version") :: TextLabel
	version.TextColor3 = Color3.new(1, 1, 1)
	version.TextTransparency = 0.45
	version:SetAttribute("Note", "HudNew writes the live line (LoadoutModel.version: place version, your country, ping)")

	-- the hotbar: the runtime goo trail lies between the plate (1) and the buttons (3)
	local hotbar = screen:FindFirstChild("Hotbar") :: Frame
	local plate = hotbar:FindFirstChild("Plate") :: ImageLabel
	local categories = hotbar:FindFirstChild("Categories") :: Frame
	plate.ZIndex = 1
	categories.ZIndex = 3
	for _, name in { "Loadout", "Inventory", "Shop", "Gamemodes", "Pass" } do
		local button = categories:FindFirstChild(name .. "Btn")
		local body = button and button:FindFirstChild("Blob") and button.Blob:FindFirstChild("Body")
		assert(body ~= nil, name .. "Btn.Blob.Body missing")
		body:SetAttribute("ShineMask", ART.MaskJelly)
	end

	-- SPAWN: its shine mask and the hidden key cap (D10), kept at its 50 design px
	local spawn = screen:FindFirstChild("SpawnBtn") :: ImageButton
	local spawnBody = spawn:FindFirstChild("Blob") and spawn.Blob:FindFirstChild("Body")
	assert(spawnBody ~= nil, "SpawnBtn.Blob.Body missing")
	spawnBody:SetAttribute("ShineMask", ART.MaskSpawn)
	local cap = liveKeycap:Clone()
	stripIds(cap)
	local liveW, liveH = liveSpawn.Size.X.Scale * DW, liveSpawn.Size.Y.Scale * DH
	local newW, newH = spawn.Size.X.Scale * DW, spawn.Size.Y.Scale * DH
	cap.Size = UDim2.fromScale(liveKeycap.Size.X.Scale * liveW / newW, liveKeycap.Size.Y.Scale * liveH / newH)
	cap.Position = liveKeycap.Position
	cap.Visible = false
	cap:SetAttribute("Note", "D10: no key cap on SPAWN (F / pad X still work); gui SpawnKeycap = true shows it")
	cap.Parent = spawn

	-- the party row (native): your slot + the invite slot, 75 x 75 at 923 / 1003, 675 (design px, top-left)
	local party = Instance.new("Frame")
	party.Name = "Party"
	party.AnchorPoint = Vector2.new(0.5, 0.5)
	party.Position = UDim2.fromScale(1000.5 / DW, 712.5 / DH)
	party.Size = UDim2.fromScale(155 / DW, 75 / DH)
	party.BackgroundTransparency = 1
	party.BorderSizePixel = 0
	party.ZIndex = 3
	party:SetAttribute("Note", "Party is not built yet: Me shows your headshot, InviteBtn answers Soon! (HudNew)")
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 155 / 75
	aspect.Parent = party
	local function slot(name: string, class: string, x: number): GuiObject
		local item = Instance.new(class) :: any
		item.Name = name
		item.AnchorPoint = Vector2.new(0.5, 0.5)
		item.Position = UDim2.fromScale(x, 0.5)
		item.Size = UDim2.fromScale(75 / 155, 1)
		item.BackgroundColor3 = Color3.new(1, 1, 1)
		item.BackgroundTransparency = 0
		item.BorderSizePixel = 0
		item.ZIndex = 1
		if class == "ImageButton" then
			item.Image = ""
			item.AutoButtonColor = false
		end
		local gradient = Instance.new("UIGradient")
		gradient.Color = ColorSequence.new(Color3.fromRGB(38, 38, 38), Color3.fromRGB(11, 11, 11))
		gradient.Rotation = 90
		gradient.Parent = item
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(5 / 75, 0)
		corner.Parent = item
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(102, 102, 102)
		stroke.Thickness = 2
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke:SetAttribute("BaseThickness", 2)
		stroke.Parent = item
		local square = Instance.new("UIAspectRatioConstraint")
		square.AspectRatio = 1
		square.Parent = item
		item.Parent = party
		return item
	end
	local me = slot("Me", "Frame", 37.5 / 155)
	local headshot = Instance.new("ImageLabel")
	headshot.Name = "Headshot"
	headshot.AnchorPoint = Vector2.new(0.5, 0.5)
	headshot.Position = UDim2.fromScale(0.5, 0.5)
	headshot.Size = UDim2.fromScale(0.92, 0.92)
	headshot.BackgroundTransparency = 1
	headshot.BorderSizePixel = 0
	headshot.Image = ""
	headshot.ScaleType = Enum.ScaleType.Crop
	headshot.ZIndex = 2
	local headCorner = Instance.new("UICorner")
	headCorner.CornerRadius = UDim.new(4 / 69, 0)
	headCorner.Parent = headshot
	headshot:SetAttribute("Note", "HudNew sets your headshot (rbxthumb AvatarHeadShot)")
	headshot.Parent = me
	local invite = slot("InviteBtn", "ImageButton", 117.5 / 155)
	invite:SetAttribute("Note", "Stand-by: Party is not built yet (SoonBubble). Later: InkShot Invite Players 890:425")
	local plus = Instance.new("ImageLabel")
	plus.Name = "Plus"
	plus.AnchorPoint = Vector2.new(0.5, 0.5)
	plus.Position = UDim2.fromScale(0.5, 0.5)
	plus.Size = UDim2.fromScale(0.36, 0.36)
	plus.BackgroundTransparency = 1
	plus.BorderSizePixel = 0
	plus.Image = ART.Plus
	plus.ImageColor3 = Color3.fromRGB(128, 128, 128)
	plus.ZIndex = 2
	plus.Parent = invite
	party.Parent = screen

	-- the scrim (A2) and the gear at the top-right corner (D3), copied from the live screen
	local scrim = liveScrim:Clone()
	stripIds(scrim)
	scrim.ZIndex = 0
	scrim.Parent = screen
	local gear = liveGear:Clone()
	stripIds(gear)
	gear.Position = UDim2.fromScale(1836 / DW, 110 / DH)
	gear:SetAttribute("Note", "D3: kept at the top-right corner (touch has no other Settings route in the lobby)")
	gear.Parent = screen

	-- checks: every GuiObject anchored 0.5, 0.5; nothing marked runtime
	local off, runtime, counts = {}, 0, {}
	for _, item in gui:GetDescendants() do
		counts[item.ClassName] = (counts[item.ClassName] or 0) + 1
		if item:IsA("GuiObject") and (item.AnchorPoint.X ~= 0.5 or item.AnchorPoint.Y ~= 0.5) then
			table.insert(off, item:GetFullName())
		end
		if item:GetAttribute("LobbyRuntime") ~= nil then
			runtime += 1
		end
	end
	gui.Parent = drafts
	local summary = {}
	for class, n in counts do
		table.insert(summary, class .. "=" .. n)
	end
	table.sort(summary)
	return string.format(
		"built %s: %d descendants (%s) | anchors not 0.5,0.5: %d%s | LobbyRuntime: %d",
		gui:GetFullName(),
		#gui:GetDescendants(),
		table.concat(summary, ", "),
		#off,
		if #off > 0 then " (" .. table.concat(off, "; ") .. ")" else "",
		runtime
	)
end)

if recording ~= nil then
	pcall(function()
		ChangeHistoryService:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
	end)
end
if not ok then
	return "FAILED: " .. tostring(result)
end
return result
