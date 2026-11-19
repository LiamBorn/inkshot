-- Settings live (2026-10-10): StarterGui.UI.Drafts.SettingsScreen (the Figma "Settings" import) becomes the LIVE
-- StarterGui.UI.SettingsScreen (Keys.UiScreens / ScreenPolicy "Settings" layer). The import as built is kept as
-- Drafts.SettingsScreen_Import. Template changes (the binder reads the rest as authored):
--   * ScreenInsets CoreUISafeInsets: the panel stays clear of Roblox's top bar, like the old settings panel;
--   * every row's Description may wrap to two lines (box twice as tall from the same top edge, top-aligned, text
--     at most the design's 23 px via a UITextSizeConstraint with BaseMaxTextSize), since real hints are longer
--     than the "Description......" sample.
-- Run once in Edit mode; refuses if the live screen already exists.
local CHS = game:GetService("ChangeHistoryService")
local ui = game.StarterGui:FindFirstChild("UI")
assert(ui, "StarterGui.UI missing")
local drafts = ui:FindFirstChild("Drafts")
local draft = drafts and drafts:FindFirstChild("SettingsScreen")
assert(draft and draft:IsA("ScreenGui"), "Drafts.SettingsScreen missing")
assert(ui:FindFirstChild("SettingsScreen") == nil, "StarterGui.UI.SettingsScreen already exists")
assert(drafts:FindFirstChild("SettingsScreen_Import") == nil, "Drafts.SettingsScreen_Import already exists")

local rec = CHS:TryBeginRecording("Settings live: SettingsScreen")
local ok, err = pcall(function()
	local backup = draft:Clone()
	backup.Name = "SettingsScreen_Import"
	backup.Enabled = false
	backup.Parent = drafts

	draft.Enabled = false
	draft.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	draft:SetAttribute("Note", "LIVE settings panel (UIController Menus: Screens/Settings -> SettingsDesigner). Tabs.<Group>Btn per settings group (ControlsBtn = normal look, CameraBtn = selected look), List.Row1 = row prototype, Row1-4 = row slots, ResetBtn, CloseBtn. Import backup: Drafts.SettingsScreen_Import.")
	local list = draft.Screen.List
	for index = 1, 4 do
		local description = list["Row" .. index].Card.Face.Description
		local top = description.Position.Y.Scale - description.Size.Y.Scale / 2
		local height = description.Size.Y.Scale * 2
		description.Size = UDim2.new(description.Size.X.Scale, 0, height, 0)
		description.Position = UDim2.new(description.Position.X.Scale, 0, top + height / 2, 0)
		description.TextYAlignment = Enum.TextYAlignment.Top
		description.TextWrapped = true
		description.TextScaled = true
		description:SetAttribute("FitLine", nil)
		description:SetAttribute("BaseSize", nil)
		local cap = description:FindFirstChildOfClass("UITextSizeConstraint") or Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = 23
		cap.MinTextSize = 1
		cap:SetAttribute("BaseMaxTextSize", 23)
		cap.Parent = description
	end
	draft.Parent = ui
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
local live = ui.SettingsScreen
local off = 0
for _, d in live:GetDescendants() do
	if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
		off += 1
	end
end
return string.format("live %s (insets %s, enabled %s), backup %s, anchors not 0.5: %d, recording %s",
	live:GetFullName(), tostring(live.ScreenInsets), tostring(live.Enabled), drafts.SettingsScreen_Import:GetFullName(), off, tostring(rec ~= nil))
