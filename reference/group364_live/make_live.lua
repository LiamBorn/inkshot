-- Group 364 becomes the live WeaponShopScreen (Studio Edit mode, one undo step). Run after the scripts are pushed
-- (push.lua). Refuses to run twice.
--  1. StarterGui.UI.WeaponShopScreen (Group 317) -> StarterGui.UI.Drafts.WeaponShopScreen_Group317
--  2. StarterGui.UI.Drafts.WeaponShopScreen_Group364 -> StarterGui.UI.WeaponShopScreen
--  3. StarterGui.UI.LobbyScreen.Screen.LobbySettingsBtn: the lobby's settings button as a designer part. It used to be
--     a runtime copy of a close button (the loadout screen's, then the shop's); Group 357 and Group 364 have BACK
--     buttons instead. Same art (Group 317's CloseBtn without its X icon) plus the gear; all anchors 0.5, 0.5.
--     LobbyScreen's binder uses an existing LobbySettingsBtn as it is.
local CHS = game:GetService("ChangeHistoryService")
local ui = game.StarterGui.UI
local drafts = ui.Drafts
local live = ui:FindFirstChild("WeaponShopScreen")
local draft = drafts:FindFirstChild("WeaponShopScreen_Group364")
local lobby = ui:FindFirstChild("LobbyScreen")
assert(live and live:IsA("ScreenGui") and live:FindFirstChild("Screen") and live.Screen:FindFirstChild("NetWorthPanel"), "the live shop is not Group 317")
assert(draft and draft:IsA("ScreenGui"), "no Drafts.WeaponShopScreen_Group364")
assert(not drafts:FindFirstChild("WeaponShopScreen_Group317"), "Drafts.WeaponShopScreen_Group317 exists already")
assert(lobby and lobby:FindFirstChild("Screen"), "no LobbyScreen.Screen")
assert(not lobby.Screen:FindFirstChild("LobbySettingsBtn"), "LobbyScreen already has a LobbySettingsBtn")
local close = live.Screen:FindFirstChild("CloseBtn")
assert(close and close:IsA("GuiButton"), "Group 317 has no CloseBtn")

local function reanchor(object: GuiObject)
	local a = object.AnchorPoint
	if a.X == 0.5 and a.Y == 0.5 then
		return
	end
	local p, s = object.Position, object.Size
	object.Position = UDim2.new(
		p.X.Scale + (0.5 - a.X) * s.X.Scale,
		p.X.Offset + (0.5 - a.X) * s.X.Offset,
		p.Y.Scale + (0.5 - a.Y) * s.Y.Scale,
		p.Y.Offset + (0.5 - a.Y) * s.Y.Offset
	)
	object.AnchorPoint = Vector2.new(0.5, 0.5)
end

-- the settings button, built unparented
local settings = close:Clone()
settings.Name = "LobbySettingsBtn"
local icon = settings:FindFirstChild("Icon")
if icon then
	icon:Destroy() -- the close X
end
for _, item in settings:GetDescendants() do
	for _, name in { "DX", "DY", "DW", "DH" } do
		item:SetAttribute(name, nil) -- Group 317's design rectangles
	end
end
for _, name in { "DX", "DY", "DW", "DH" } do
	settings:SetAttribute(name, nil)
end
local gear = Instance.new("TextLabel") -- as Common.label made it at runtime (LobbyScreen.GearGlyph)
gear.Name = "Gear"
gear.BackgroundTransparency = 1
gear.BorderSizePixel = 0
gear.AnchorPoint = Vector2.new(0.5, 0.5)
gear.Position = UDim2.fromScale(0.5, 0.46)
gear.Size = UDim2.fromScale(0.62, 0.62)
gear.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
gear.Text = "⚙"
gear.TextColor3 = Color3.new(1, 1, 1)
gear.TextScaled = true
gear.ZIndex = 8
gear.Active = false
local constraint = Instance.new("UITextSizeConstraint")
constraint.MaxTextSize = 100
constraint.MinTextSize = 1
constraint.Parent = gear
local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(10, 7, 18)
stroke.Thickness = 0
stroke:SetAttribute("BaseThickness", 0)
stroke.Parent = gear
gear.Parent = settings
reanchor(settings)
for _, item in settings:GetDescendants() do
	if item:IsA("GuiObject") then
		reanchor(item)
	end
end
local top = 1
for _, child in lobby.Screen:GetChildren() do
	if child:IsA("GuiObject") then
		top = math.max(top, child.ZIndex + 1)
	end
end
settings.ZIndex = top

local recording = CHS:TryBeginRecording("Group 364 becomes the live WeaponShopScreen")
live.Name = "WeaponShopScreen_Group317"
live.Parent = drafts
draft.Name = "WeaponShopScreen"
draft.Parent = ui
settings.Parent = lobby.Screen
if recording then
	CHS:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end

local screens = 0
for _, child in ui:GetChildren() do
	if child:IsA("ScreenGui") then
		screens += 1
	end
end
local off = 0
for _, item in settings:GetDescendants() do
	if item:IsA("GuiObject") and item.AnchorPoint ~= Vector2.new(0.5, 0.5) then
		off += 1
	end
end
return string.format("live WeaponShopScreen = %s | parked %s | UI screens %d | LobbySettingsBtn %s (%d parts, anchors not 0.5: %d)",
	tostring(ui.WeaponShopScreen:GetAttribute("Figma")), drafts.WeaponShopScreen_Group317:GetFullName(), screens,
	settings:GetFullName(), #settings:GetDescendants(), off + (if settings.AnchorPoint ~= Vector2.new(0.5, 0.5) then 1 else 0))
