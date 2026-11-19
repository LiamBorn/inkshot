--[[
	Makes Figma Group 362 the live loadout editor (WIP place, 2026-10-05):
	  StarterGui.UI.LoadoutEditScreen (Group 332)              -> StarterGui.UI.Drafts.LoadoutEditScreen_Group332
	  StarterGui.UI.Drafts.LoadoutEditScreen_Group362 (draft)  -> StarterGui.UI.LoadoutEditScreen
	The ScreenGui name, Keys.UiScreens and ScreenPolicy stay; the LobbyController binder reads Group 362's parts.
	Template change (the user's choice): the MELEE card becomes the Utility card — Slots.MeleeBtn -> UtilityBtn,
	Slots.MeleeLabel -> UtilityLabel reading "UTILITY", its left edge kept at the other labels' x 459 (Figma's
	labels are auto-width boxes starting there). The card's knife picture and "KNIFE" stay as the designer's
	placeholders; the binder draws the loadout's real Utility item. The Primary / Secondary cards' picture boxes
	widen to 224 × 112 for the game's 3D renders.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local StarterGui = game:GetService("StarterGui")
local TextService = game:GetService("TextService")

local ui = StarterGui:FindFirstChild("UI")
assert(ui ~= nil, "StarterGui.UI is missing")
local drafts = ui:FindFirstChild("Drafts")
assert(drafts ~= nil, "StarterGui.UI.Drafts is missing")
local old = ui:FindFirstChild("LoadoutEditScreen")
assert(old ~= nil and old:IsA("ScreenGui"), "StarterGui.UI.LoadoutEditScreen is missing")
assert(old:FindFirstChild("Screen") and old.Screen:FindFirstChild("Slots") and old.Screen.Slots:FindFirstChild("Primary"),
	"the live LoadoutEditScreen is not Group 332 (no Screen.Slots.Primary)")
local new = drafts:FindFirstChild("LoadoutEditScreen_Group362")
assert(new ~= nil and new:IsA("ScreenGui"), "StarterGui.UI.Drafts.LoadoutEditScreen_Group362 is missing")
assert(drafts:FindFirstChild("LoadoutEditScreen_Group332") == nil, "Drafts.LoadoutEditScreen_Group332 already exists")

local slots = new.Screen.Slots
local melee, meleeLabel = slots:FindFirstChild("MeleeBtn"), slots:FindFirstChild("MeleeLabel")
assert(melee ~= nil and meleeLabel ~= nil, "the draft has no MeleeBtn / MeleeLabel")

local SLOTS = { x = 109, y = 254, w = 544, h = 502 } -- the Slots section's design rect
local LABEL_X = 459 -- the left edge of PRIMARY / SECONDARY / MELEE in Figma
local PRIMARY_W = 142 -- Figma's auto-width PRIMARY box
local ROOM = 40 -- the builder's extra width around a label

local recording = ChangeHistoryService:TryBeginRecording("Make Figma Group 362 the live LoadoutEditScreen")

-- the previous editor, parked
old.Enabled = false
old.Name = "LoadoutEditScreen_Group332"
old.Parent = drafts

-- the new one, with the live screen's ScreenGui settings
for _, property in { "DisplayOrder", "IgnoreGuiInset", "ScreenInsets", "ZIndexBehavior", "ResetOnSpawn", "ClipToDeviceSafeArea", "SafeAreaCompatibility" } do
	(new :: any)[property] = (old :: any)[property]
end
new.Enabled = false -- UiScreens enables it at runtime
new.Name = "LoadoutEditScreen"
new.Parent = ui

-- MELEE -> UTILITY
melee.Name = "UtilityBtn"
meleeLabel.Name = "UtilityLabel"
for _, child in meleeLabel:GetChildren() do
	if child:IsA("TextLabel") then
		child.Text = "UTILITY"
	end
end
-- the label box: as wide as "UTILITY" at Figma's PRIMARY scale (+ room), starting at x 459 like the others
local function width(text: string): number
	return TextService:GetTextSize(text, 100, Enum.Font.FredokaOne, Vector2.new(10000, 10000)).X
end
local textW = PRIMARY_W * width("UTILITY") / width("PRIMARY")
local boxW = textW + ROOM
local centerX = LABEL_X + textW / 2
meleeLabel.Position = UDim2.fromScale((centerX - SLOTS.x) / SLOTS.w, meleeLabel.Position.Y.Scale)
meleeLabel.Size = UDim2.fromScale(boxW / SLOTS.w, meleeLabel.Size.Y.Scale)
meleeLabel:SetAttribute("DX", centerX - boxW / 2)
meleeLabel:SetAttribute("DW", boxW)

-- the cards' picture boxes: the game draws its weapons as 3D side views, long and low, which a square 132 px box
-- leaves small; a 224 × 112 box on the same centre line shows them at the design's visual weight (the
-- placeholder pictures letterbox inside it: ScaleType Fit). The knife stays as designed (the binder sets the
-- turned Utility icon straight into the Primary card's box at runtime).
local ICON_W, ICON_H = 224, 112
for _, name in { "PrimaryBtn", "SecondaryBtn" } do
	local card = slots:FindFirstChild(name)
	local icon = card and card:FindFirstChild("Icon")
	assert(icon ~= nil and icon:IsA("GuiObject"), name .. ".Icon is missing")
	local cardH = card:GetAttribute("DH") or 150
	local cardY = card:GetAttribute("DY")
	local centerY = icon.Position.Y.Scale + 7 / cardH -- 7 px lower: clear of the name above
	icon.Position = UDim2.fromScale(icon.Position.X.Scale, centerY)
	icon.Size = UDim2.fromScale(ICON_W / 320, ICON_H / cardH)
	icon:SetAttribute("DX", 273 - ICON_W / 2)
	icon:SetAttribute("DW", ICON_W)
	icon:SetAttribute("DH", ICON_H)
	if type(cardY) == "number" then
		icon:SetAttribute("DY", cardY + centerY * cardH - ICON_H / 2)
	end
end

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end

local screens = 0
for _, child in ui:GetChildren() do
	if child:IsA("ScreenGui") then
		screens += 1
	end
end
return string.format("live: %s (%s) | parked: %s | UI screens: %d | UTILITY label %.1f px wide, box %.1f", new:GetFullName(),
	tostring(new:GetAttribute("FigmaNode")), old:GetFullName(), screens, textW, boxW)
