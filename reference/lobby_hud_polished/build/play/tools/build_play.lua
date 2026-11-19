-- (2026-11-06, build/play/CHANGES.md) The user: "Replace the old Spawn button within the LobbyHUD with the new one (See
-- Image) 1. include an animation & tween 2. scaled for all devices 3. the same size as the previous button".
-- Builds Drafts.LobbyScreen_PolishedPlay = the LIVE UI.LobbyScreen (every switch kept) with SpawnBtn rebuilt from Figma
-- 1727:38 "Play Button" (LobbyHUDNewPolished1, 863-1057 x 858-932) and the party moved where Figma has it now (-25, +27).
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local drafts = UI:WaitForChild("Drafts")
local live = UI:FindFirstChild("LobbyScreen")
assert(live ~= nil and live:GetAttribute("Version") == "LobbyHUDNewPolished", "UI.LobbyScreen is not LobbyHUDNewPolished")
assert(live:GetAttribute("SpawnDesign") == nil, "UI.LobbyScreen already has the PLAY button")
assert(drafts:FindFirstChild("LobbyScreen_PolishedPlay") == nil, "Drafts.LobbyScreen_PolishedPlay already exists")
local BORDER = "rbxassetid://113349879346074" -- Figma 1727:39 Border, white + its drop shadow (2x, 1 px margin)
local BUILT = "2026-11-06 build/play (reference/lobby_hud_polished/build/play/CHANGES.md)"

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
local rec = CHS:TryBeginRecording("LobbyHUD PLAY button draft")
local ok, err = pcall(function()
	local gui = live:Clone()
	gui.Name = "LobbyScreen_PolishedPlay"
	gui.Enabled = false
	local screen = need(gui, "Screen")
	local SCREEN = { 0, 0, 1920, 1080 }

	-- SpawnBtn: the button's box = the border picture (its shadow included)
	local spawn = need(screen, "SpawnBtn") :: GuiButton
	local SB = { 858.16, 856.04, 1062.16, 940.04 }
	place(spawn, SCREEN, SB)
	local aspect = spawn:FindFirstChildOfClass("UIAspectRatioConstraint")
	if aspect ~= nil then
		aspect.AspectRatio = (SB[3] - SB[1]) / (SB[4] - SB[2])
	end
	spawn:SetAttribute("Pivot", Vector2.new(960, 932)) -- its bottom centre: it lands and grows from there (HudPolished)
	spawn:SetAttribute("Note", "2026-11-06 the PLAY button (Figma 1727:38): Body { Border (white, tinted lime on hover), Fill }, Title PLAY; HudPolished animates it (Motion.Play)")
	need(spawn, "Blob"):Destroy()

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.ZIndex = 1
	place(body, SB, SB)
	local border = Instance.new("ImageLabel")
	border.Name = "Border"
	border.BackgroundTransparency = 1
	border.Image = BORDER
	border.ImageColor3 = Color3.new(1, 1, 1)
	border.ScaleType = Enum.ScaleType.Stretch
	border.ZIndex = 1
	place(border, SB, SB)
	border:SetAttribute("Note", "Figma Border: white ticket shape + drop shadow (0, 2.9, r 3.8, 45 %); HudPolished tints it lime on hover / a queued search")
	border.Parent = body
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
	fill.BackgroundTransparency = 0
	fill.BorderSizePixel = 0
	fill.ZIndex = 2
	place(fill, SB, { 868, 868, 1052, 922.86 })
	fill:SetAttribute("Note", "Figma Fill #141418; HudPolished lifts it to #22252E on hover and runs a soft shine band across it")
	fill.Parent = body
	body.Parent = spawn

	-- the title: plain white FredokaOne (Figma: Fredoka Bold 30, no stroke), centred on Figma's label
	local title = need(spawn, "Title") :: GuiObject
	local TB = { 959.48 - 85, 895.9 - 17.325, 959.48 + 85, 895.9 + 17.325 }
	place(title, SB, TB)
	title.ZIndex = 3
	local shadow = title:FindFirstChild("Shadow")
	if shadow ~= nil then
		shadow:Destroy()
	end
	local text = need(title, "Text") :: TextLabel
	text.Text = "PLAY"
	text.TextColor3 = Color3.new(1, 1, 1)
	for _, kid in text:GetChildren() do
		if kid:IsA("UIStroke") then
			kid:Destroy()
		end
	end
	place(text, TB, TB)
	title:SetAttribute("Note", "PLAY (gui SpawnTitle) / JOINING... (gui SpawningStem) - FredokaOne 30 x 1.155")

	-- the key cap (hidden unless gui SpawnKeycap): the button's top-right corner
	place(need(spawn, "Keycap"), SB, { 1027, 833, 1077, 883 })

	-- the party: Figma moved both squares by (-25, +27) beside the smaller button
	local party = need(screen, "Party") :: GuiObject
	local old = { 1097, 843, 1203, 893 }
	place(party, SCREEN, { old[1] - 25, old[2] + 27, old[3] - 25, old[4] + 27 })

	-- the switches: the words, and "the same size as the previous button" (the jelly's 219 x 100 body at SpawnSize 1.25
	-- ~ 274 x 125 px at 1080p; the 194 x 74 PLAY at 1.55 ~ 301 x 115: the same footprint)
	gui:SetAttribute("SpawnDesign", "Play")
	gui:SetAttribute("SpawnTitle", "PLAY")
	gui:SetAttribute("SpawningStem", "JOINING")
	gui:SetAttribute("SpawnSizeJelly", gui:GetAttribute("SpawnSize"))
	gui:SetAttribute("SpawnSize", 1.55)
	gui:SetAttribute("Built", tostring(gui:GetAttribute("Built")) .. " + " .. BUILT)
	gui.Parent = drafts

	local off = 0
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
			off += 1
		end
	end
	return off
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	local d = drafts:FindFirstChild("LobbyScreen_PolishedPlay")
	if d then
		d:Destroy()
	end
	error(err)
end
return "built Drafts.LobbyScreen_PolishedPlay | anchors not 0.5,0.5: " .. tostring(err)
