-- Builds StarterGui.UI.InkSplatterScreen.Screen.SpawnCut (the lobby SPAWN -> match transition frame; Client.UI.SpawnCut).
-- Refuses to overwrite. Run in Edit mode (execute_luau). reference/spawn_in
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local screen = game.StarterGui.UI.InkSplatterScreen
local root = screen:FindFirstChild("Screen")
assert(root ~= nil, "InkSplatterScreen.Screen is missing")
if root:FindFirstChild("SpawnCut") ~= nil then
	return "SpawnCut already exists: not overwritten"
end

local DARK = Color3.fromRGB(17, 14, 21)
local GREY = Color3.fromRGB(184, 184, 188)
local WHITE = Color3.fromRGB(242, 242, 244)

local recording = ChangeHistoryService:TryBeginRecording("SpawnCut template")

local function frame(name: string, parent: Instance, props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Active = false
	for key, value in props do
		(f :: any)[key] = value
	end
	f.Parent = parent
	return f
end

local cut = frame("SpawnCut", root, {
	Visible = false,
	ZIndex = 10,
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1),
	Position = UDim2.fromScale(0.5, 0.5),
})
cut:SetAttribute("Note", "(2026-10-10) The lobby SPAWN -> match transition (Client.UI.SpawnCut), from the user's reference video: "
	.. "the screen fades to dark, a grey line runs in from both sides, a white line grows out of the centre, then the two "
	.. "dark halves slide apart and show the match. Colours and line heights (px at 1080p) come from these frames. "
	.. "TimeScale 1 = the video's speed (2 = half speed). Delete this frame to get the old ink splatter back. reference/spawn_in")
cut:SetAttribute("TimeScale", 1)
cut:SetAttribute("CoverSound", "")
cut:SetAttribute("RevealSound", "UiOpen")

frame("Backdrop", cut, {
	ZIndex = 1,
	BackgroundColor3 = DARK,
	Size = UDim2.fromScale(1, 1),
	Position = UDim2.fromScale(0.5, 0.5),
})
local top = frame("Top", cut, {
	ZIndex = 2,
	BackgroundColor3 = DARK,
	Size = UDim2.fromScale(1, 0.5),
	Position = UDim2.fromScale(0.5, 0.25),
})
frame("Edge", top, {
	ZIndex = 3,
	BackgroundColor3 = GREY,
	Size = UDim2.new(1, 0, 0, 2),
	Position = UDim2.fromScale(0.5, 1),
})
local bottom = frame("Bottom", cut, {
	ZIndex = 2,
	BackgroundColor3 = DARK,
	Size = UDim2.fromScale(1, 0.5),
	Position = UDim2.fromScale(0.5, 0.75),
})
frame("Edge", bottom, {
	ZIndex = 3,
	BackgroundColor3 = GREY,
	Size = UDim2.new(1, 0, 0, 2),
	Position = UDim2.fromScale(0.5, 0),
})
frame("LineLeft", cut, {
	ZIndex = 4,
	BackgroundColor3 = GREY,
	Size = UDim2.new(0.5, 0, 0, 2),
	Position = UDim2.fromScale(0.25, 0.5),
})
frame("LineRight", cut, {
	ZIndex = 4,
	BackgroundColor3 = GREY,
	Size = UDim2.new(0.5, 0, 0, 2),
	Position = UDim2.fromScale(0.75, 0.5),
})
frame("Flash", cut, {
	ZIndex = 5,
	BackgroundColor3 = WHITE,
	Size = UDim2.new(1, 0, 0, 3),
	Position = UDim2.fromScale(0.5, 0.5),
})

if recording ~= nil then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return "built " .. cut:GetFullName() .. " (" .. #cut:GetDescendants() .. " descendants)"
