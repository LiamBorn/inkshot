-- Map Voting: real map pictures (2026-10-22, reference/map_voting/build). Edit mode only.
-- Clones each vote map into a non-Archivable Workspace.MVCapture far from the lobby (so the lobby's crates, weapons
-- and terrain stay out of frame), without the parts a match adds or never shows (bot nodes, kill volumes, showcase
-- markers, base forcefields). screen_capture then shoots each view with camera_position / look_at_position (views.json,
-- already offset). teardown.lua removes the folder; nothing else in the place changes.
local Maps = game:GetService("ServerStorage"):WaitForChild("Maps")
local OFFSETS = {
	TidewaterPlaza = Vector3.new(20000, 0, 0),
	TestingMap = Vector3.new(20000, 0, 8000),
}
local STRIP = { "BotNodes", "Volumes", "Showcase", "TeamForcefields" }

local old = workspace:FindFirstChild("MVCapture")
if old then
	old:Destroy()
end
local root = Instance.new("Folder")
root.Name = "MVCapture"
root.Archivable = false
local made = {}
for name, offset in OFFSETS do
	local source = Maps:FindFirstChild(name)
	if source then
		local m = source:Clone()
		for _, folderName in STRIP do
			local f = m:FindFirstChild(folderName)
			if f then
				f:Destroy()
			end
		end
		m:PivotTo(m:GetPivot() + offset)
		m.Parent = root
		table.insert(made, name)
	end
end
root.Parent = workspace
return "MVCapture ready: " .. table.concat(made, ", ")
