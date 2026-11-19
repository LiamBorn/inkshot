--!nocheck
-- template.lua (2026-10-20, matchmaking build, banner session; reference/matchmaking/build/banner/CHANGES.md):
-- builds the runtime template StarterGui.UI.MatchmakingScreen (the search banner, Figma 1160:242 in LobbyHUDNew
-- 1049:606) from the import StarterGui.UI.Drafts.MatchmakingScreen_Import. Refuses to overwrite. Run once in Edit mode
-- through the build server (checksum-guarded loader). Tree:
--   MatchmakingScreen (ScreenGui: Enabled false, IgnoreGuiInset, DeviceSafeInsets, Sibling, ResetOnSpawn false)
--     Scaler                    the standard designer Scaler (UiScreens strips it from the clone)
--     Screen                    full screen, never Active (the 3D view stays free: 10-18 rule)
--       Banner                  the section at Figma (658, 60), 603.57 x 109.28, aspect-locked; UIScale "Fit"
--                               (phone x1.2 and the dock x0.8: the binder); top centre under Roblox's top bar
--         Pose                  the panel's box (every banner scale pivots on the panel's centre); UIScale "Pose"
--           OffsetShadow        rgba(228, 228, 228, 0.44), offset 8, 9
--           Panel               #030919, clips: Halftone 9 %, Grain 8 %, TopEdge white 6 %,
--                               Glow (lime, 30 px fade under the edge) + Band (the 190 x 6 lime flash): hidden at rest
--           ModeIcon            the white gun-hand picture (its drop shadow baked in); UIScale "Pose"
--           Mode / Status / Timer   FredokaOne labels sized to the Figma boxes (widened for longer words); UIScale "Pose"
--           CancelBtn           the ✖: a transparent ImageButton (the hit target, never clips: UiFx's 44 px touch
--                               hit area sits in it) holding Jelly (the red #F53B30 -> #A20E0A face, r 5, clips;
--                               UIScale "Pose") > Hi (the hover's white 16 %) + Label (Shadow + Text "X")
-- Every GuiObject is anchored 0.5, 0.5 (asserted).

local UI = game:GetService("StarterGui"):FindFirstChild("UI")
assert(UI, "StarterGui.UI is missing")
local import = UI:FindFirstChild("Drafts") and UI.Drafts:FindFirstChild("MatchmakingScreen_Import")
assert(import, "StarterGui.UI.Drafts.MatchmakingScreen_Import is missing (run the import first)")
assert(UI:FindFirstChild("MatchmakingScreen") == nil, "StarterGui.UI.MatchmakingScreen already exists")

local CHS = game:GetService("ChangeHistoryService")
local DW, DH = 1920, 1080
local SEC = { X = 658, Y = 60, W = 603.57, H = 109.28 } -- the banner's layers' box, screen design px
local POSE = { W = 596.55, H = 102.27 } -- the panel's box at (0, 0) of the banner (the pivot of every banner scale)
local LIME = Color3.fromRGB(178, 240, 44)
local PALE_LIME = Color3.fromRGB(244, 255, 196)
local CENTRE = Vector2.new(0.5, 0.5)

local srcBanner = import.Screen.Banner
local function part(name)
	local found = srcBanner:FindFirstChild(name, true)
	assert(found, "the import has no " .. name)
	return found
end

-- a GuiObject placed in Pose space from its banner-space centre / size (design px)
local function place(inst, cx, cy, w, h)
	inst.AnchorPoint = CENTRE
	inst.Position = UDim2.fromScale(cx / POSE.W, cy / POSE.H)
	inst.Size = UDim2.fromScale(w / POSE.W, h / POSE.H)
	inst.Rotation = 0
end

local function frame(name, parent)
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = CENTRE
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function scale(name, parent)
	local s = Instance.new("UIScale")
	s.Name = name
	s.Scale = 1
	s.Parent = parent
	return s
end

local gui = Instance.new("ScreenGui")
gui.Name = "MatchmakingScreen"
gui.Enabled = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.ResetOnSpawn = false
gui.DisplayOrder = 54 -- (UiScreens sets the clone's from ScreenPolicy: Toast -1 = 54)
gui:SetAttribute("DesignWidth", DW)
gui:SetAttribute("DesignHeight", DH)
gui:SetAttribute("Figma", "1160:242 Matchmaking Banner (LobbyHUDNew 1049:606)")
gui:SetAttribute("FigmaNode", "Splatoon UI › InkShot › LobbyHUDNew › Group 501 › Matchmaking Banner (1160:242)")
gui:SetAttribute("Version", "MatchmakingBanner")
gui:SetAttribute("Enabled", true)
gui:SetAttribute("Dock", true)
gui:SetAttribute("PhoneHeight", 500)
gui:SetAttribute("PhoneScale", 1.2)
gui:SetAttribute("LiveSince", "2026-10-20")
gui:SetAttribute("Built", "2026-10-20 template.lua (reference/matchmaking/build/banner)")
gui:SetAttribute(
	"Note",
	"The matchmaking search banner (MatchmakingController + its Banner binder; reference/matchmaking/build/banner/CHANGES.md). "
		.. "Attribute Enabled = false is the rollback: the banner never shows (searches still run). Dock = false: it stays "
		.. "at its spot over menus. PhoneHeight / PhoneScale: under that many px tall it grows x PhoneScale from its top."
)

local scaler = import:FindFirstChild("Scaler")
if scaler then
	scaler:Clone().Parent = gui
end

local screen = frame("Screen", gui)
screen.Position = UDim2.fromScale(0.5, 0.5)
screen.Size = UDim2.fromScale(1, 1)
screen.Active = false

local banner = frame("Banner", screen)
banner.Position = UDim2.fromScale((SEC.X + SEC.W / 2) / DW, (SEC.Y + SEC.H / 2) / DH)
banner.Size = UDim2.fromScale(SEC.W / DW, SEC.H / DH)
banner.Active = false
local aspect = Instance.new("UIAspectRatioConstraint")
aspect.AspectRatio = SEC.W / SEC.H
aspect.AspectType = Enum.AspectType.FitWithinMaxSize
aspect.DominantAxis = Enum.DominantAxis.Width
aspect.Parent = banner
scale("Fit", banner)

local pose = frame("Pose", banner)
pose.Position = UDim2.fromScale((POSE.W / 2) / SEC.W, (POSE.H / 2) / SEC.H)
pose.Size = UDim2.fromScale(POSE.W / SEC.W, POSE.H / SEC.H)
scale("Pose", pose)

local shadow = part("OffsetShadow"):Clone()
place(shadow, 8.02 + 595.55 / 2, 9.02 + 100.26 / 2, 595.55, 100.26)
shadow.ZIndex = 1
shadow.Parent = pose

local panel = part("Panel"):Clone()
place(panel, POSE.W / 2, POSE.H / 2, POSE.W, POSE.H)
panel.ZIndex = 2
panel.Parent = pose
-- (B7, notes/mm-lobby.md §3) the lime glow under the Top Edge and the band that runs along it, hidden at rest
local glow = frame("Glow", panel)
glow.Position = UDim2.fromScale(0.5, 15 / POSE.H)
glow.Size = UDim2.fromScale(1, 30 / POSE.H)
glow.BackgroundColor3 = LIME
glow.BackgroundTransparency = 1
glow.ZIndex = 4
glow.Visible = false
local glowFade = Instance.new("UIGradient")
glowFade.Rotation = 90
glowFade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
glowFade.Parent = glow
local band = frame("Band", panel)
band.Position = UDim2.fromScale(-105 / POSE.W, 2 / POSE.H)
band.Size = UDim2.fromScale(190 / POSE.W, 6 / POSE.H)
band.BackgroundColor3 = Color3.new(1, 1, 1)
band.BackgroundTransparency = 1
band.ZIndex = 5
band.Visible = false
local bandCorner = Instance.new("UICorner")
bandCorner.CornerRadius = UDim.new(0.5, 0)
bandCorner.Parent = band
local bandPaint = Instance.new("UIGradient")
bandPaint.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, LIME),
	ColorSequenceKeypoint.new(0.6, PALE_LIME),
	ColorSequenceKeypoint.new(0.85, LIME),
	ColorSequenceKeypoint.new(1, LIME),
})
bandPaint.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.6, 0),
	NumberSequenceKeypoint.new(0.85, 0),
	NumberSequenceKeypoint.new(1, 1),
})
bandPaint.Parent = band

local icon = part("ModeIcon"):Clone()
place(icon, 65.5, 54, 99, 80)
icon.ZIndex = 3
scale("Pose", icon)
icon.Parent = pose

local labels = {
	{ "Mode", 254.85, 37.4, 250, 42.7, 4 },
	{ "Status", 262.85, 70.7, 258, 33.8, 5 },
	{ "Timer", 460.55, 52.1, 128, 48.3, 6 },
}
for _, spec in labels do
	local label = part(spec[1]):Clone()
	place(label, spec[2], spec[3], spec[4], spec[5])
	label.ZIndex = spec[6]
	label.TextWrapped = true -- (before TextScaled: setting TextWrapped after it switches TextScaled off)
	label.TextScaled = true
	scale("Pose", label)
	label.Parent = pose
end

-- the ✖: a transparent hit button (never clips: UiFx's touch hit area is its child) holding the jelly face
local srcCancel = part("CancelBtn")
local cancel = Instance.new("ImageButton")
cancel.Name = "CancelBtn"
cancel.Image = ""
cancel.BackgroundTransparency = 1
cancel.BorderSizePixel = 0
cancel.AutoButtonColor = false
cancel.Selectable = true
cancel.ClipsDescendants = false
place(cancel, 561, 51, 50, 50)
cancel.ZIndex = 7
cancel:SetAttribute("Note", "The ✖ cancels the search (RequestLeaveQueue). Jelly = the face (hover x1.1 + white 16 % + jelly squash, B3)")
cancel.Parent = pose
local jelly = frame("Jelly", cancel)
jelly.Position = UDim2.fromScale(0.5, 0.5)
jelly.Size = UDim2.fromScale(1, 1)
jelly.BackgroundColor3 = Color3.new(1, 1, 1)
jelly.BackgroundTransparency = 0
jelly.ClipsDescendants = true
jelly.ZIndex = 1
for _, child in srcCancel:GetChildren() do
	if child:IsA("UIGradient") or child:IsA("UICorner") then
		child:Clone().Parent = jelly
	end
end
scale("Pose", jelly)
local hi = frame("Hi", jelly)
hi.Position = UDim2.fromScale(0.5, 0.5)
hi.Size = UDim2.fromScale(1, 1)
hi.BackgroundColor3 = Color3.new(1, 1, 1)
hi.BackgroundTransparency = 1
hi.ZIndex = 2
local srcCorner = srcCancel:FindFirstChildOfClass("UICorner")
if srcCorner then
	srcCorner:Clone().Parent = hi
end
local label = srcCancel:FindFirstChild("Label"):Clone()
label.ZIndex = 3
label.Parent = jelly

-- every GuiObject is anchored at its centre
local off = {}
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") and d.AnchorPoint ~= CENTRE then
		table.insert(off, d:GetFullName())
	end
end
assert(#off == 0, "anchors not 0.5, 0.5: " .. table.concat(off, ", "))

local rec = CHS:TryBeginRecording("Matchmaking banner template")
local ok, problem = pcall(function()
	gui.Parent = UI
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	gui:Destroy()
	error("template not placed: " .. tostring(problem))
end
local counts = {}
for _, d in gui:GetDescendants() do
	counts[d.ClassName] = (counts[d.ClassName] or 0) + 1
end
local list = {}
for class, n in counts do
	table.insert(list, class .. "=" .. n)
end
table.sort(list)
return gui:GetFullName() .. " built: " .. table.concat(list, ", ") .. " | anchors off: 0"
