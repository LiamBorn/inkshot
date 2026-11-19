-- Round 4 (Edit): cg#54 PC half. (1) What the engine draws for one GuiObject with TWO UIScale children (a temporary
-- CoreGui ScreenGui, removed at once). (2) How many widgets in the UI templates already carry a UIScale of their own,
-- i.e. would hold two once UiScaler adds SettingsUiScale (UiScaler.kind decides which parts are widgets).
local CoreGui = game:GetService("CoreGui")
local gui = Instance.new("ScreenGui")
gui.Name = "AgTwoScales"
gui.Archivable = false
local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(100, 100)
frame.Parent = gui
local a = Instance.new("UIScale")
a.Name = "A"
a.Scale = 0.5
a.Parent = frame
local b = Instance.new("UIScale")
b.Name = "SettingsUiScale"
b.Scale = 0.8
b.Parent = frame
gui.Parent = CoreGui
task.wait()
task.wait()
local both = frame.AbsoluteSize.X
b.Parent = nil
task.wait()
local onlyA = frame.AbsoluteSize.X
b.Parent = frame
a.Parent = nil
task.wait()
local onlyB = frame.AbsoluteSize.X
gui:Destroy()
local verdict = if math.abs(both - 40) < 0.5 then "both apply (product)"
	elseif math.abs(both - 50) < 0.5 then "only A (the older one) applies"
	elseif math.abs(both - 80) < 0.5 then "only SettingsUiScale applies"
	else "something else"
local out = { string.format("two UIScales on one frame: %.1f px (A alone %.1f, SettingsUiScale alone %.1f): %s", both, onlyA, onlyB, verdict) }
-- (2) widgets with their own UIScale in StarterGui.UI (direct UIScale children of GuiObjects, any name but SettingsUiScale)
local ui = game:GetService("StarterGui"):FindFirstChild("UI")
local withScale, byGui = 0, {}
if ui then
	for _, d in ui:GetDescendants() do
		if d:IsA("UIScale") and d.Name ~= "SettingsUiScale" and d.Parent and d.Parent:IsA("GuiObject") then
			withScale += 1
			local screen = d:FindFirstAncestorOfClass("ScreenGui")
			local key = if screen then screen.Name else "?"
			byGui[key] = (byGui[key] or 0) + 1
		end
	end
end
local parts = {}
for k, v in byGui do table.insert(parts, k .. " " .. v) end
table.sort(parts)
table.insert(out, string.format("GuiObjects in StarterGui.UI that already have a UIScale: %d (%s)", withScale, table.concat(parts, ", ")))
return table.concat(out, "\n")
