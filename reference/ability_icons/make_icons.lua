-- HUD polish (2026-10-07, user request), Studio Edit mode, one undo step. Refuses to run twice.
--  0. The current GameplayHUDScreen is copied to StarterGui.UI.Drafts.GameplayHUDScreen_PreIcons (Enabled = false).
--  1. "Remove the Ability bar": Screen.Killstreak (the special's charge meter, left side) is removed: the ability
--     slots at the bottom centre show the charge.
--  2. "Add these icons to the bottom icons ... keep the current frame": each Abilities slot's Icon shows the user's
--     white icon (slot 1 the rain cloud, slots 2-3 the splash) on the designer's plate; the padlocks are hidden.
--  3. "Remove the amount of ammo shown": the screen's AmmoCount attribute = false (GameplayScreen then shows no
--     count; set it to true to bring the count back).
local CHS = game:GetService("ChangeHistoryService")
local ui = game.StarterGui.UI
local drafts = ui.Drafts
local hud = ui:FindFirstChild("GameplayHUDScreen")
assert(hud and hud:FindFirstChild("Screen"), "no StarterGui.UI.GameplayHUDScreen")
local screen = hud.Screen
local abilities = screen:FindFirstChild("Abilities")
assert(abilities and abilities:FindFirstChild("Ability1Btn"), "no Screen.Abilities")
assert(screen:FindFirstChild("Killstreak"), "Screen.Killstreak is gone already")
assert(not drafts:FindFirstChild("GameplayHUDScreen_PreIcons"), "Drafts.GameplayHUDScreen_PreIcons exists already")

local CLOUD = "rbxassetid://91607049072825" -- the user's white rain cloud
local SPLASH = "rbxassetid://77976707559129" -- the user's white splash
local ICONS = { CLOUD, SPLASH, SPLASH }

local backup = hud:Clone()
backup.Name = "GameplayHUDScreen_PreIcons"
backup.Enabled = false
backup:SetAttribute("Note", "2026-10-07: the HUD before the killstreak meter's removal, the ability icons and AmmoCount = false")

local recording = CHS:TryBeginRecording("HUD polish: no killstreak meter, ability icons, no ammo count")
backup.Parent = drafts
screen.Killstreak:Destroy()
local report = {}
for index = 1, 3 do
	local slot = abilities:FindFirstChild("Ability" .. index .. "Btn")
	assert(slot, "no Ability" .. index .. "Btn")
	local icon = slot:FindFirstChild("Icon")
	assert(icon and icon:IsA("ImageLabel"), "no Ability" .. index .. "Btn.Icon")
	icon.Image = ICONS[index]
	icon.ImageColor3 = Color3.new(1, 1, 1)
	icon.ImageTransparency = 0
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Visible = true
	local lock = slot:FindFirstChild("Lock")
	if lock then
		lock.Visible = false
	end
	table.insert(report, string.format("%s.Icon = %s (%s)", slot.Name, icon.Image, tostring(icon.AbsoluteSize)))
end
hud:SetAttribute("AmmoCount", false)
if recording then
	CHS:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end

local screens, off = 0, 0
for _, child in ui:GetChildren() do
	if child:IsA("ScreenGui") then
		screens += 1
	end
end
for _, item in abilities:GetDescendants() do
	if item:IsA("GuiObject") and item.AnchorPoint ~= Vector2.new(0.5, 0.5) then
		off += 1
	end
end
table.insert(report, string.format("Killstreak removed: %s | AmmoCount %s | backup %s", tostring(screen:FindFirstChild("Killstreak") == nil), tostring(hud:GetAttribute("AmmoCount")), drafts.GameplayHUDScreen_PreIcons:GetFullName()))
table.insert(report, string.format("UI screens %d, Abilities anchors not 0.5,0.5: %d", screens, off))
return table.concat(report, "\n")
