--[[
	Makes Figma Group 367 the live lobby (WIP place, 2026-10-05):
	  StarterGui.UI.LobbyScreen (Group 315)           -> StarterGui.UI.Drafts.LobbyScreen_Group315 (Enabled = false)
	  StarterGui.UI.Drafts.LobbyScreen_Group367 (draft) -> StarterGui.UI.LobbyScreen
	The ScreenGui name, Keys.UiScreens and ScreenPolicy stay; the LobbyController binder reads the same part names
	(Screen.SideButtons, Screen.BottomPlates.*Plate > Pill.PressF) plus Group 367's Screen.Currency.
	Template tweak: the plates' PressF labels widen from 116 to 130 of the pill's 140 design px, so the longer
	runtime prompts ("Next round...", "Tap to Spawn") keep their size.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ScriptEditorService = game:GetService("ScriptEditorService")
local StarterGui = game:GetService("StarterGui")

local ui = StarterGui:FindFirstChild("UI")
assert(ui ~= nil, "StarterGui.UI is missing")
local drafts = ui:FindFirstChild("Drafts")
assert(drafts ~= nil, "StarterGui.UI.Drafts is missing")
local old = ui:FindFirstChild("LobbyScreen")
assert(old ~= nil and old:IsA("ScreenGui"), "StarterGui.UI.LobbyScreen is missing")
assert(string.find(tostring(old:GetAttribute("Figma")), "Group 315", 1, true) ~= nil, "the live LobbyScreen is not Group 315")
local new = drafts:FindFirstChild("LobbyScreen_Group367")
assert(new ~= nil and new:IsA("ScreenGui"), "StarterGui.UI.Drafts.LobbyScreen_Group367 is missing")
assert(drafts:FindFirstChild("LobbyScreen_Group315") == nil, "Drafts.LobbyScreen_Group315 already exists")

local PILL_W = 140
local LABEL_W = 130

local recording = ChangeHistoryService:TryBeginRecording("Make Figma Group 367 the live LobbyScreen")

-- the previous lobby, parked
old.Enabled = false
old.Name = "LobbyScreen_Group315"
old.Parent = drafts

-- the new one, with the live screen's ScreenGui settings
for _, property in { "Enabled", "DisplayOrder", "IgnoreGuiInset", "ScreenInsets", "ZIndexBehavior", "ResetOnSpawn", "ClipToDeviceSafeArea", "SafeAreaCompatibility" } do
	(new :: any)[property] = (old :: any)[property]
end
new.Enabled = false -- UiScreens enables it at runtime
new.Name = "LobbyScreen"
new.Parent = ui

local widened = 0
for _, plate in new.Screen.BottomPlates:GetChildren() do
	local label = plate:FindFirstChild("Pill") and plate.Pill:FindFirstChild("PressF")
	if label ~= nil and label:IsA("TextLabel") then
		label.Size = UDim2.fromScale(LABEL_W / PILL_W, label.Size.Y.Scale)
		label:SetAttribute("DW", LABEL_W)
		widened += 1
	end
end
assert(widened == 3, "expected 3 plate pills, found " .. widened)

local scaler = new:FindFirstChild("Scaler")
if scaler ~= nil and scaler:IsA("LocalScript") then
	local source = scaler.Source:gsub("LobbyScreen_Group367's", "LobbyScreen's", 1)
	ScriptEditorService:UpdateSourceAsync(scaler, function()
		return source
	end)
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
return string.format("live: %s (%s) | parked: %s | UI screens: %d | pills widened: %d",
	new:GetFullName(), tostring(new:GetAttribute("FigmaNode")), old:GetFullName(), screens, widened)
