-- Settings live (2026-10-10, after the first playtest): a dark "Backdrop" behind the live SettingsScreen's Screen. The
-- Figma frame's background was a mock screenshot (skipped), so the lobby / popups showed through the panel. Full
-- bleed (overscanned past the CoreUISafeInsets area so the top bar strip is dimmed too), anchored 0.5, Active so
-- clicks never reach the screens below. Run once in Edit mode.
local CHS = game:GetService("ChangeHistoryService")
local gui = game.StarterGui.UI.SettingsScreen
assert(gui:FindFirstChild("Backdrop") == nil, "Backdrop already exists")
local rec = CHS:TryBeginRecording("Settings live: Backdrop")
local ok, err = pcall(function()
	local backdrop = Instance.new("Frame")
	backdrop.Name = "Backdrop"
	backdrop.AnchorPoint = Vector2.new(0.5, 0.5)
	backdrop.Position = UDim2.fromScale(0.5, 0.5)
	backdrop.Size = UDim2.fromScale(1.6, 1.6)
	backdrop.BackgroundColor3 = Color3.fromRGB(10, 8, 24)
	backdrop.BackgroundTransparency = 0.3
	backdrop.BorderSizePixel = 0
	backdrop.Active = true
	backdrop.ZIndex = 0
	backdrop:SetAttribute("Note", "Dim behind the settings panel (not in Figma: its background was a mock screenshot)")
	backdrop.Parent = gui
	gui.Screen.ZIndex = math.max(gui.Screen.ZIndex, 1)
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
return "backdrop added: " .. gui.Backdrop:GetFullName() .. " (Screen ZIndex " .. gui.Screen.ZIndex .. ")"
