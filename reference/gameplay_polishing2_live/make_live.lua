-- Gameplay Polishing (Figma 538:2173) goes live (Studio Edit mode, one undo step). Run after the scripts are pushed.
-- Refuses to run twice.
--  1. CombatTextScreen: the Group 317 combat text -> StarterGui.UI.Drafts.CombatTextScreen_Group317; the new
--     CombatTextScreen = a copy of Drafts.GameplayPolishingScreen2 without its weapon slots (DamageNumbers: RedHit /
--     GoldHit / WhiteHit styles; PointsFeed: KillRow, BonusRow1-2). The draft itself stays (the import's record).
--  2. GameplayHUDScreen: + Screen.Abilities (the draft's Weapons: Ability1Btn-3Btn) at its design spot, each slot with
--     Cooldown (clips) > Shade (the plate's shape, dark), Seconds and Lock (the shop's padlock); on touch (TouchPosition
--     / TouchSize) a smaller bar above the weapon row. SpecialPrompt moves above the bar (PC) and above the touch bar.
--     All anchors 0.5, 0.5.
local CHS = game:GetService("ChangeHistoryService")
local ui = game.StarterGui.UI
local drafts = ui.Drafts
local oldText = ui:FindFirstChild("CombatTextScreen")
local draft = drafts:FindFirstChild("GameplayPolishingScreen2")
local hud = ui:FindFirstChild("GameplayHUDScreen")
assert(oldText and oldText:FindFirstChild("Screen") and oldText.Screen:FindFirstChild("HitText"), "the live CombatTextScreen is not Group 317")
assert(draft and draft.Screen:FindFirstChild("Weapons") and draft.Screen:FindFirstChild("PointsFeed"), "no Drafts.GameplayPolishingScreen2")
assert(not drafts:FindFirstChild("CombatTextScreen_Group317"), "Drafts.CombatTextScreen_Group317 exists already")
assert(hud and hud.Screen:FindFirstChild("SpecialPrompt") and not hud.Screen:FindFirstChild("Abilities"), "GameplayHUDScreen already has Abilities")

local PADLOCK = "rbxassetid://136957181147772" -- the weapon shop's lock badge (Group 364)
local DESIGN_W, DESIGN_H = 1920, 1080
local report = {}

-- 1. the new combat text screen, built unparented
local text = draft:Clone()
text.Name = "CombatTextScreen"
text.Enabled = false
text.Screen.Weapons:Destroy()
for _, property in { "DisplayOrder", "IgnoreGuiInset", "ScreenInsets", "ZIndexBehavior", "ResetOnSpawn" } do
	(text :: any)[property] = (oldText :: any)[property]
end
text:SetAttribute("Figma", "Splatoon UI \u{203a} Gameplay HUD \u{203a} Gameplay Polishing (538:2173): DamageNumbers + PointsFeed")

-- 2. the ability bar, built unparented
local abilities = draft.Screen.Weapons:Clone()
abilities.Name = "Abilities"
local loadout = hud.Screen:FindFirstChild("Loadout")
abilities.ZIndex = if loadout then loadout.ZIndex else abilities.ZIndex
for index = 1, 3 do
	local slot = abilities:FindFirstChild("Slot" .. index .. "Btn")
	assert(slot, "no Slot" .. index .. "Btn")
	slot.Name = "Ability" .. index .. "Btn"
	local plate, icon, keyHint = slot.Plate, slot.Icon, slot.KeyHint
	-- z order: Plate, Icon, Cooldown, Seconds, Lock, KeyHint
	plate.ZIndex, icon.ZIndex = 1, 2
	local cooldown = Instance.new("Frame")
	cooldown.Name = "Cooldown"
	cooldown.BackgroundTransparency = 1
	cooldown.BorderSizePixel = 0
	cooldown.ClipsDescendants = true
	cooldown.AnchorPoint = Vector2.new(0.5, 0.5)
	cooldown.Position = plate.Position
	cooldown.Size = plate.Size
	cooldown.ZIndex = 3
	local shade = Instance.new("ImageLabel")
	shade.Name = "Shade"
	shade.BackgroundTransparency = 1
	shade.BorderSizePixel = 0
	shade.AnchorPoint = Vector2.new(0.5, 0.5)
	shade.Position = UDim2.fromScale(0.5, 0.5)
	shade.Size = UDim2.fromScale(1, 1)
	shade.Image = plate.Image
	shade.ImageColor3 = Color3.new(0, 0, 0)
	shade.ImageTransparency = 0.3
	shade.ScaleType = Enum.ScaleType.Stretch
	shade.Parent = cooldown
	cooldown.Parent = slot
	local seconds = Instance.new("TextLabel")
	seconds.Name = "Seconds"
	seconds.BackgroundTransparency = 1
	seconds.BorderSizePixel = 0
	seconds.AnchorPoint = Vector2.new(0.5, 0.5)
	seconds.Position = icon.Position
	seconds.Size = UDim2.fromScale(70 / 180, 56 / 174)
	seconds.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	seconds.Text = "5"
	seconds.TextColor3 = Color3.new(1, 1, 1)
	seconds.TextScaled = true
	seconds.Visible = false
	seconds.ZIndex = 4
	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MaxTextSize = 100
	constraint.Parent = seconds
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(10, 7, 18)
	stroke.Thickness = 3.5
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke:SetAttribute("BaseThickness", 3.5)
	stroke.Parent = seconds
	seconds.Parent = slot
	local lock = Instance.new("ImageLabel")
	lock.Name = "Lock"
	lock.BackgroundTransparency = 1
	lock.BorderSizePixel = 0
	lock.AnchorPoint = Vector2.new(0.5, 0.5)
	lock.Position = icon.Position
	lock.Size = UDim2.fromScale(62 / 180, 62 / 174)
	lock.Image = PADLOCK
	lock.ScaleType = Enum.ScaleType.Fit
	lock.Visible = index > 1
	lock.ZIndex = 5
	lock.Parent = slot
	keyHint.ZIndex = 6
end
-- touch: a smaller bar right above the weapon row (GameplayScreen moves the Loadout there)
local size = abilities.Size
abilities:SetAttribute("TouchSize", UDim2.fromScale(size.X.Scale * 0.7, size.Y.Scale * 0.7))
abilities:SetAttribute("TouchPosition", UDim2.fromScale(0.5, 0.77))

-- the special's prompt: above the bar (PC), above the touch bar (touch)
local prompt = hud.Screen.SpecialPrompt
local oldPrompt, oldTouch = prompt.Position, prompt:GetAttribute("TouchPosition")
local barTop = abilities.Position.Y.Scale - abilities.Size.Y.Scale / 2
local newPrompt = UDim2.new(prompt.Position.X.Scale, prompt.Position.X.Offset, barTop - 8 / DESIGN_H - prompt.Size.Y.Scale / 2, 0)
local touchBarTop = 0.77 - size.Y.Scale * 0.7 / 2
local touchSize = prompt:GetAttribute("TouchSize")
local touchHeight = if typeof(touchSize) == "UDim2" then touchSize.Y.Scale else prompt.Size.Y.Scale
local newTouch = UDim2.new(if typeof(oldTouch) == "UDim2" then oldTouch.X.Scale else prompt.Position.X.Scale, 0, touchBarTop - 8 / DESIGN_H - touchHeight / 2, 0)

local recording = CHS:TryBeginRecording("Gameplay Polishing (538:2173) goes live")
oldText.Name = "CombatTextScreen_Group317"
oldText.Parent = drafts
text.Parent = ui
abilities.Parent = hud.Screen
prompt.Position = newPrompt
prompt:SetAttribute("TouchPosition", newTouch)
if recording then
	CHS:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end

local screens, off = 0, 0
for _, child in ui:GetChildren() do
	if child:IsA("ScreenGui") then
		screens += 1
	end
end
for _, root in { text, abilities } do
	for _, item in root:GetDescendants() do
		if item:IsA("GuiObject") and item.AnchorPoint ~= Vector2.new(0.5, 0.5) then
			off += 1
		end
	end
end
table.insert(report, string.format("CombatTextScreen = %s (%d parts) | parked %s", text:GetAttribute("Figma"), #text:GetDescendants(), drafts.CombatTextScreen_Group317:GetFullName()))
table.insert(report, string.format("GameplayHUDScreen.Screen.Abilities: %d parts, touch %s / %s", #abilities:GetDescendants(), tostring(abilities:GetAttribute("TouchPosition")), tostring(abilities:GetAttribute("TouchSize"))))
table.insert(report, string.format("SpecialPrompt PC %s -> %s, touch %s -> %s", tostring(oldPrompt), tostring(newPrompt), tostring(oldTouch), tostring(newTouch)))
table.insert(report, string.format("UI screens %d, anchors not 0.5,0.5: %d", screens, off))
return table.concat(report, "\n")
