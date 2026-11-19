--[[
	build_l1.lua (Lobby HUD build, 2026-10-12, PLAN.md §4 L1) — template additions on StarterGui.UI.Drafts.LobbyHUDScreen:
	  * SpawnBtn.Blob.Body / every hotbar Body: attribute ShineMask (white silhouettes, uploaded today)
	  * SpawnBtn.Keycap: the match HUD's key cap (GameplayHUDScreen KeyBar.GrenadeShortcut.GrenadeKey.Keycap), "F",
	    on the jelly's top-right (centre 1079, 778 in the 1920x1080 design), tilted -8 degrees
	  * Screen.Scrim: a soft dark fade under the bottom row (nothing above y 760, 32 % at the bottom edge), behind all
	  * Screen.LobbySettingsBtn: the live lobby's gear, left of the Players list (1428, 110), x0.8
	Every GuiObject keeps AnchorPoint 0.5, 0.5. Refuses to run twice (Keycap present). One ChangeHistory step (pcall).
]]
local CHS = game:GetService("ChangeHistoryService")
local UI = game:GetService("StarterGui"):FindFirstChild("UI")
local draft = UI and UI.Drafts:FindFirstChild("LobbyHUDScreen")
assert(draft, "Drafts.LobbyHUDScreen is missing")
local screen = draft.Screen
assert(screen.SpawnBtn:FindFirstChild("Keycap") == nil, "already built (SpawnBtn.Keycap exists)")
local SPAWN_MASK = "rbxassetid://132390267703731"
local HOTBAR_MASK = "rbxassetid://79485265579580"
local DW, DH = 1920, 1080

local rec = CHS:TryBeginRecording("Lobby HUD L1 template")
local ok, err = pcall(function()
	-- shine masks
	screen.SpawnBtn.Blob.Body:SetAttribute("ShineMask", SPAWN_MASK)
	for _, name in { "LoadoutBtn", "InventoryBtn", "ShopBtn", "GamemodesBtn", "PassBtn" } do
		screen.Hotbar.Categories[name].Blob.Body:SetAttribute("ShineMask", HOTBAR_MASK)
	end

	-- SPAWN's key cap
	local source = game.StarterGui.UI.GameplayHUDScreen.Screen:FindFirstChild("Keycap", true)
	local hud = game.StarterGui.UI.GameplayHUDScreen.Screen
	local grenade = hud:FindFirstChild("GrenadeKey", true)
	source = grenade and grenade:FindFirstChild("Keycap") or source
	assert(source and source:IsA("Frame"), "no match HUD key cap to copy")
	local cap = source:Clone()
	cap.Name = "Keycap"
	cap.AnchorPoint = Vector2.new(0.5, 0.5)
	-- SpawnBtn is 350 x 158.8 design px at (785, 763)
	cap.Position = UDim2.fromScale((1079 - 785) / 350, (778 - 763) / 158.8)
	cap.Size = UDim2.fromScale(50 / 350, 50 / 158.8)
	cap.Rotation = -8
	cap.ZIndex = 3
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.Parent = cap
	local key = cap:FindFirstChild("Key")
	if key and key:IsA("TextLabel") then
		key.Text = "F"
	end
	cap.Parent = screen.SpawnBtn

	-- the bottom fade
	local scrim = Instance.new("Frame")
	scrim.Name = "Scrim"
	scrim.AnchorPoint = Vector2.new(0.5, 0.5)
	scrim.Position = UDim2.fromScale(0.5, (760 + 1080) / 2 / DH)
	scrim.Size = UDim2.fromScale(1, 320 / DH)
	scrim.BackgroundColor3 = Color3.fromRGB(10, 7, 18)
	scrim.BackgroundTransparency = 0
	scrim.BorderSizePixel = 0
	scrim.Active = false
	scrim.ZIndex = 0
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.68) })
	gradient.Parent = scrim
	scrim.Parent = screen

	-- the settings gear
	local liveGear = game.StarterGui.UI.LobbyScreen.Screen:FindFirstChild("LobbySettingsBtn")
	assert(liveGear, "the live lobby has no LobbySettingsBtn to copy")
	local gear = liveGear:Clone()
	gear.AnchorPoint = Vector2.new(0.5, 0.5)
	gear.Position = UDim2.fromScale(1428 / DW, 110 / DH)
	gear.Size = UDim2.new(liveGear.Size.X.Scale * 0.8, 0, liveGear.Size.Y.Scale * 0.8, 0)
	gear.ZIndex = 5
	gear.Parent = screen

	draft:SetAttribute("LobbyHudL1", "2026-10-12")
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	error(err)
end
local off = {}
for _, d in draft:GetDescendants() do
	if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
		table.insert(off, d:GetFullName())
	end
end
return "L1 done; anchors not 0.5: " .. #off .. (if #off > 0 then " " .. table.concat(off, ", ", 1, math.min(#off, 6)) else "")
