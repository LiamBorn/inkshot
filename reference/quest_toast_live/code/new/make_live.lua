--!nocheck
-- Quest banner live (2026-10-11, reference/quest_toast_live/CHANGES.md): StarterGui.UI.Drafts.QuestCompletedScreen
-- (the Figma "QuestCompleted" 703:151 import) -> the registered screen StarterGui.UI.QuestCompletedScreen, set up for
-- QuestController.QuestToast. The import as built stays in Drafts as QuestCompletedScreen_Import.
-- Built on a clone and swapped in only when everything worked; refuses to run twice.
--
-- Banner (all anchors 0.5, 0.5, all in scale):
--   Glow      NEW  the glow behind the whole pill: a pill-shaped frame (the plate's box and colour) with a green
--                  UIShadow ("Light") that UiScale sizes (BaseBlur / BaseSpread); attributes Rest / Pulse / Period /
--                  Flare drive its breathing (QuestToast)
--   Plate          the dark pill (as imported)
--   Outline        the thin inner white line (as imported)
--   Clip      NEW  a CanvasGroup the size of the plate, rounded like it: the words and the reward are cut off by
--                  the pill's edge while it closes in on its check
--     Content NEW  the plate's box at full width (QuestToast keeps it still while Clip narrows)
--       Title, Subtitle, Reward   moved in from Banner, same place on screen
--     Shine   NEW  the light band that sweeps across the whole frame (a white frame under a UIGradient band);
--                  attributes Every / Duration / Strength
--   Check          the tick (as imported, Outline + Fill), above everything
-- Screen.FlyTarget NEW  where the check badge zooms to (the top right); move it to change the spot.
-- ScreenGui attributes: HoldMin 3 / HoldMax 5 (s), SubtitleFormat / AmountFormat ({amount} {kind} {quest}),
-- CoverScreen / CoverParts (the HUD parts that step aside while it shows), Note.

local UI = game:GetService("StarterGui"):FindFirstChild("UI")
assert(UI, "no StarterGui.UI")
local drafts = UI:FindFirstChild("Drafts")
assert(drafts, "no StarterGui.UI.Drafts")
local source = drafts:FindFirstChild("QuestCompletedScreen")
assert(source and source:IsA("ScreenGui"), "no Drafts.QuestCompletedScreen")
assert(UI:FindFirstChild("QuestCompletedScreen") == nil, "StarterGui.UI.QuestCompletedScreen already exists")
assert(drafts:FindFirstChild("QuestCompletedScreen_Import") == nil, "Drafts.QuestCompletedScreen_Import already exists")

local CENTER = Vector2.new(0.5, 0.5)
local PLATE_DARK = Color3.fromRGB(13, 10, 24)
local GLOW_GREEN = Color3.fromRGB(110, 255, 120)

local gui = source:Clone()
gui.Enabled = false
local screen = gui:FindFirstChild("Screen")
local banner = screen and screen:FindFirstChild("Banner")
assert(banner, "no Screen.Banner")
local plate = banner:FindFirstChild("Plate")
local outline = banner:FindFirstChild("Outline")
local check = banner:FindFirstChild("Check")
assert(plate and outline and check, "Banner needs Plate, Outline and Check")
for _, name in { "Title", "Subtitle", "Reward" } do
	assert(banner:FindFirstChild(name), "Banner needs " .. name)
end
assert(banner:FindFirstChild("Glow") == nil and banner:FindFirstChild("Clip") == nil, "Banner is already set up")

local function corner(parent)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = parent
	return c
end

local function plain(class, name, parent, z)
	local object = Instance.new(class)
	object.Name = name
	object.AnchorPoint = CENTER
	object.BorderSizePixel = 0
	object.ZIndex = z
	object.Parent = parent
	return object
end

-- 1. Glow: behind the plate, its box; the UIShadow is the glow (the plate covers the frame itself)
local glow = plain("Frame", "Glow", banner, 1)
glow.Position = plate.Position
glow.Size = plate.Size
glow.BackgroundColor3 = PLATE_DARK
glow.BackgroundTransparency = 0
corner(glow)
local light = Instance.new("UIShadow")
light.Name = "Light"
light.Color = GLOW_GREEN
light.Transparency = 0.3
light.BlurRadius = UDim.new(0, 26)
light.Spread = UDim2.fromOffset(14, 14) -- total growth (half each side): past the plate's 2.88 px outline
light.Offset = UDim2.fromOffset(0, 0)
light:SetAttribute("BaseBlur", 26)
light:SetAttribute("BaseSpread", 14)
light:SetAttribute("BaseOffset", Vector2.new(0, 0))
light.Parent = glow
glow:SetAttribute("Rest", 0.3) -- the light's transparency while it holds
glow:SetAttribute("Pulse", 0.25) -- how much it breathes (up to Rest + Pulse)
glow:SetAttribute("Period", 1.6) -- seconds per breath
glow:SetAttribute("Flare", 0) -- its transparency at the pop's flare
glow:SetAttribute("Note", "Quest banner glow (QuestToast): recolour Light.Color; Rest / Pulse / Period / Flare = its breathing")

-- 2. the old order moves up one: Plate 2, Outline 3, (Clip 4), Check 5
plate.ZIndex = 2
outline.ZIndex = 3
check.ZIndex = 5

-- 3. Clip (CanvasGroup) + Content at the plate's box; the words and the reward move in, same place on screen
local clip = plain("CanvasGroup", "Clip", banner, 4)
clip.Position = plate.Position
clip.Size = plate.Size
clip.BackgroundTransparency = 1
clip.GroupTransparency = 0
corner(clip)
local content = plain("Frame", "Content", clip, 1)
content.Position = UDim2.fromScale(0.5, 0.5)
content.Size = UDim2.fromScale(1, 1)
content.BackgroundTransparency = 1

-- Banner scale -> Content scale (Content = the plate's box)
local px, py = plate.Position.X.Scale, plate.Position.Y.Scale
local sx, sy = plate.Size.X.Scale, plate.Size.Y.Scale
local left, top = px - sx / 2, py - sy / 2
for index, name in { "Title", "Subtitle", "Reward" } do
	local part = banner:FindFirstChild(name)
	local p, s = part.Position, part.Size
	assert(p.X.Offset == 0 and p.Y.Offset == 0 and s.X.Offset == 0 and s.Y.Offset == 0, name .. " has offsets")
	part.Position = UDim2.fromScale((p.X.Scale - left) / sx, (p.Y.Scale - top) / sy)
	part.Size = UDim2.fromScale(s.X.Scale / sx, s.Y.Scale / sy)
	part.ZIndex = index
	part.Parent = content
end

-- 4. Shine: a white band under a UIGradient that sweeps across the whole frame (QuestToast moves its Offset)
local shine = plain("Frame", "Shine", clip, 2)
shine.Position = UDim2.fromScale(0.5, 0.5)
shine.Size = UDim2.fromScale(1, 1)
shine.BackgroundColor3 = Color3.new(1, 1, 1)
shine.BackgroundTransparency = 0
shine.Visible = false
local band = Instance.new("UIGradient")
band.Name = "Band"
band.Rotation = 20
band.Transparency = NumberSequence.new({ -- (after the first preview) a broad soft light with a brighter core
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.3, 1),
	NumberSequenceKeypoint.new(0.42, 0.78),
	NumberSequenceKeypoint.new(0.5, 0.38),
	NumberSequenceKeypoint.new(0.58, 0.78),
	NumberSequenceKeypoint.new(0.7, 1),
	NumberSequenceKeypoint.new(1, 1),
})
band.Offset = Vector2.new(-1, 0)
band.Parent = shine
shine:SetAttribute("Every", 2) -- seconds between sweeps while it holds
shine:SetAttribute("Duration", 0.6) -- seconds per sweep
shine:SetAttribute("Note", "Quest banner light sweep (QuestToast): the Band gradient's Transparency is the band's look")

-- 5. FlyTarget: where the check badge zooms to (the top right)
local target = plain("Frame", "FlyTarget", screen, 50)
target.Position = UDim2.fromScale(1872 / 1920, 52 / 1080)
target.Size = UDim2.fromScale(44 / 1920, 44 / 1080)
target.BackgroundTransparency = 1
local square = Instance.new("UIAspectRatioConstraint")
square.AspectRatio = 1
square.AspectType = Enum.AspectType.FitWithinMaxSize
square.Parent = target
target:SetAttribute("Note", "Quest banner: the check badge zooms into this spot when the banner leaves (QuestToast). Invisible; move it to change the spot")

-- 6. attributes
gui:SetAttribute("HoldMin", 3)
gui:SetAttribute("HoldMax", 5)
gui:SetAttribute("SubtitleFormat", "You got {amount} {kind}")
gui:SetAttribute("AmountFormat", "{amount} {kind}")
gui:SetAttribute("CoverScreen", "GameplayHUDScreen")
gui:SetAttribute("CoverParts", "Top.TopBar, Top.Roster")
gui:SetAttribute(
	"Note",
	"LIVE 2026-10-11 (reference/quest_toast_live/CHANGES.md): QuestController.QuestToast pops this up for the player's own completed quest, holds HoldMin-HoldMax s, closes the pill on its check and zooms it into FlyTarget. CoverParts of CoverScreen step aside while it shows. Formats: {amount} {kind} {quest}"
)

-- every GuiObject anchored at its centre
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") then
		assert(d.AnchorPoint == CENTER, d:GetFullName() .. " is not anchored 0.5, 0.5")
	end
end

-- swap in: the import as built is kept as a backup
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("Quest banner live")
local ok, err = pcall(function()
	source.Name = "QuestCompletedScreen_Import"
	gui.Name = "QuestCompletedScreen"
	gui.Parent = UI
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
local count = 0
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") then
		count += 1
	end
end
return string.format("live: %s (%d GuiObjects); backup: %s", gui:GetFullName(), count, source:GetFullName())
