-- Death screen goo (2026-10-07, user request), Studio Edit mode, one undo step. Refuses to run twice.
-- Reads drips.json / uploads.json from localhost:8806 (serve reference/deathscreen_goo).
--  0. The live SplattedScreen is copied to StarterGui.UI.Drafts.SplattedScreen_PreGoo (Enabled = false).
--  1. The top tiles (TileR0C0-R0C2) take the art with their drips cut out (tint + Shine).
--  2. Border.Drips: each cut-out drip as a tint picture (painted with the killer's ink) and a white Shine picture
--     (NoTint), exactly where it was drawn, with the attributes the screen stretches them by: PixelSize,
--     StretchFrom / StretchTo (the stem rows), DH (design height), Grow (design px added by the respawn) and Start
--     (s after the splat). Edit Grow / Start in Studio to tune a drip. All anchors 0.5, 0.5.
local CHS = game:GetService("ChangeHistoryService")
local HttpService = game:GetService("HttpService")
local ui = game.StarterGui.UI
local drafts = ui.Drafts
local screenGui = ui:FindFirstChild("SplattedScreen")
assert(screenGui and screenGui:FindFirstChild("Screen"), "no StarterGui.UI.SplattedScreen")
local border = screenGui.Screen:FindFirstChild("Border")
assert(border and border:FindFirstChild("TileR0C0"), "SplattedScreen has no Border tiles (not the Deathscreen layout)")
assert(not border:FindFirstChild("Drips"), "Border.Drips exists already")
assert(not drafts:FindFirstChild("SplattedScreen_PreGoo"), "Drafts.SplattedScreen_PreGoo exists already")

local BASE = "http://localhost:8806/"
local DRIPS = HttpService:JSONDecode(HttpService:GetAsync(BASE .. "drips.json", true))
local IDS = HttpService:JSONDecode(HttpService:GetAsync(BASE .. "uploads.json", true))
local ART_W, ART_H, SCALE = 2880, 1620, 1.5
local MAGENTA = border.TileR0C0.ImageColor3 -- the design's ink, as on the tiles

local backup = screenGui:Clone()
backup.Name = "SplattedScreen_PreGoo"
backup.Enabled = false
backup:SetAttribute("Note", "2026-10-07: the death screen before the goo animation (drips cut out of the top tiles)")

local function image(name: string, id: string, z: number, color: Color3, parent: Instance): ImageLabel
	local label = Instance.new("ImageLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Image = id
	label.ImageColor3 = color
	label.ScaleType = Enum.ScaleType.Stretch
	label.ZIndex = z
	label.Parent = parent
	return label
end

local recording = CHS:TryBeginRecording("Death screen goo: drips cut out of the border, Border.Drips")
backup.Parent = drafts
for c = 0, 2 do
	local tile = border:FindFirstChild("TileR0C" .. c)
	tile.Image = IDS["tiles/BorderTint_r0c" .. c .. ".png"]
	tile.Shine.Image = IDS["tiles/BorderShine_r0c" .. c .. ".png"]
	tile:SetAttribute("DripsCut", true)
end
local folder = Instance.new("Frame")
folder.Name = "Drips"
folder.BackgroundTransparency = 1
folder.BorderSizePixel = 0
folder.AnchorPoint = Vector2.new(0.5, 0.5)
folder.Position = UDim2.fromScale(0.5, 0.5)
folder.Size = UDim2.fromScale(1, 1)
folder.ZIndex = -1 -- behind the tiles they were cut from: the band hides their tops (no seam)
folder:SetAttribute("Note", "The border's drips (cut out of the top tiles): each hangs as drawn, then stretches by its Grow (design px) from Start (s after the splat) until the respawn. Tint pictures take the killer's ink; their Shine copies stay white.")
local made = 0
for _, drip in DRIPS do
	local x, y, w, h = drip.Crop[1], drip.Crop[2], drip.Crop[3], drip.Crop[4]
	local position = UDim2.fromScale((x + w / 2) / ART_W, (y + h / 2) / ART_H)
	local size = UDim2.fromScale(w / ART_W, h / ART_H)
	for _, layer in { "tint", "shine" } do
		local shine = layer == "shine"
		local label = image(drip.Name .. (if shine then "Shine" else ""), IDS["drips/" .. drip.Name .. "_" .. layer .. ".png"], if shine then 2 else 1, if shine then Color3.new(1, 1, 1) else MAGENTA, folder)
		label.Position = position
		label.Size = size
		label:SetAttribute("PixelSize", Vector2.new(w, h))
		label:SetAttribute("StretchFrom", drip.StretchFrom)
		label:SetAttribute("StretchTo", drip.StretchTo)
		label:SetAttribute("DH", h / SCALE)
		label:SetAttribute("Grow", drip.Grow)
		label:SetAttribute("Start", drip.Start)
		if shine then
			label:SetAttribute("NoTint", true)
		end
		made += 1
	end
end
folder.Parent = border
if recording then
	CHS:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end

local off = 0
for _, item in border:GetDescendants() do
	if item:IsA("GuiObject") and item.AnchorPoint ~= Vector2.new(0.5, 0.5) then
		off += 1
	end
end
local screens = 0
for _, child in ui:GetChildren() do
	if child:IsA("ScreenGui") then
		screens += 1
	end
end
return string.format("Border.Drips: %d pictures (%d drips) | top tiles re-imaged | backup %s | ZIndexBehavior %s | UI screens %d | Border anchors not 0.5,0.5: %d",
	made, #DRIPS, drafts.SplattedScreen_PreGoo:GetFullName(), tostring(screenGui.ZIndexBehavior), screens, off)
