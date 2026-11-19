--!strict
--[[
	Gameplay Polishing follow-ups (WIP place, 2026-10-06, user request) on StarterGui.UI.GameplayHUDScreen:
	  1. the damage arrow wears the attacking team's ink: IncomingShot.Indicator becomes the white art
	     (tinted at runtime by DamageArcs; the template keeps the design's pink as ImageColor3), with a "Shine"
	     child holding the untinted white highlights;
	  2. the map card: its TAB / MAP bar shrinks to 0.7 (about its left edge, still astride the phone's top
	     edge), and its screen gets a rounded clip "MapClip" (a CanvasGroup the corner radius of the screen art)
	     where the whole map fills the phone;
	  3. Actions.MapKey ("Map M", bottom right) is removed (the map card shows the key).
	Refuses to run twice. Every new GuiObject is centre-anchored.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local StarterGui = game:GetService("StarterGui")

local TINT_ART = "rbxassetid://90333409268005" -- the arrow in white (shading + black outline kept)
local SHINE_ART = "rbxassetid://97402449208236" -- its white highlights
local DESIGN_PINK = Color3.fromRGB(234, 150, 234) -- the Figma arrow's colour on the white art
local BAR_SCALE = 0.7
local SCREEN_CORNER = 0.127 -- the screen art's corner radius (22.5 of its 177 design px)
local CENTER = Vector2.new(0.5, 0.5)

local live = StarterGui.UI:FindFirstChild("GameplayHUDScreen")
assert(live ~= nil, "GameplayHUDScreen is missing")
local screen = live:FindFirstChild("Screen") :: Instance
local minimap = screen:FindFirstChild("Minimap")
assert(minimap ~= nil, "Screen.Minimap is missing")
local pill = minimap:FindFirstChild("Pill") :: GuiObject
local keycap = minimap:FindFirstChild("Keycap") :: GuiObject
local mapScreen = minimap:FindFirstChild("MapScreen") :: GuiObject
assert(pill ~= nil and keycap ~= nil and mapScreen ~= nil, "Minimap.Pill / Keycap / MapScreen missing")
assert(mapScreen:FindFirstChild("MapClip") == nil, "Minimap.MapScreen.MapClip already exists (already applied?)")
local indicator = screen:FindFirstChild("IncomingShot") and screen.IncomingShot:FindFirstChild("Indicator")
assert(indicator ~= nil and indicator:IsA("ImageLabel"), "IncomingShot.Indicator is missing")
assert(indicator:FindFirstChild("Shine") == nil, "IncomingShot.Indicator.Shine already exists (already applied?)")
local actions = screen:FindFirstChild("Actions")
local mapKey = if actions ~= nil then actions:FindFirstChild("MapKey") else nil

local recording = ChangeHistoryService:TryBeginRecording("Gameplay Polishing: team-ink arrow, smaller map bar, full map, no Map hint")
local report = {}

-- 1. the arrow
local oldImage = indicator.Image
indicator:SetAttribute("PinkImage", oldImage)
indicator.Image = TINT_ART
indicator.ImageColor3 = DESIGN_PINK
local shine = Instance.new("ImageLabel")
shine.Name = "Shine"
shine.BackgroundTransparency = 1
shine.Image = SHINE_ART
shine.ScaleType = Enum.ScaleType.Stretch
shine.AnchorPoint = CENTER
shine.Position = UDim2.fromScale(0.5, 0.5)
shine.Size = UDim2.fromScale(1, 1)
shine.ZIndex = indicator.ZIndex + 1
shine:SetAttribute("Note", "The arrow's white highlights: never tinted (DamageArcs tints the Indicator with the attacker's ink)")
shine.Parent = indicator
indicator:SetAttribute("Note", "White art tinted with the attacking team's ink at runtime (ImageColor3 here = the design's pink); PinkImage = the original")
table.insert(report, "arrow: " .. oldImage .. " -> " .. TINT_ART .. " + Shine")

-- 2a. the TAB / MAP bar at 0.7, about the keycap's left edge at the bar's middle (scale units of the card)
local left = keycap.Position.X.Scale - keycap.Size.X.Scale / 2
local middle = keycap.Position.Y.Scale
-- the parts' own outlines and shadows (children of the part itself)
local function scaleOwnLooks(part: GuiObject)
	for _, child in part:GetChildren() do
		if child:IsA("UIStroke") then
			local base = child:GetAttribute("BaseThickness")
			if type(base) == "number" then
				child:SetAttribute("BaseThickness", base * BAR_SCALE)
				child.Thickness = base * BAR_SCALE
			end
		elseif child:IsA("UIShadow") then
			local offset = child:GetAttribute("BaseOffset")
			if typeof(offset) == "Vector2" then
				child:SetAttribute("BaseOffset", offset * BAR_SCALE)
				child.Offset = UDim2.fromOffset(math.round(offset.X * BAR_SCALE), math.round(offset.Y * BAR_SCALE))
			end
			local spread = child:GetAttribute("BaseSpread")
			if type(spread) == "number" then
				child:SetAttribute("BaseSpread", spread * BAR_SCALE)
				local px = math.round(spread * BAR_SCALE)
				child.Spread = UDim2.fromOffset(px, px)
			end
		end
	end
end
for _, part in { pill, keycap } do
	local before = string.format("%s %s", tostring(part.Position), tostring(part.Size))
	-- descendants' outlines (the labels, the rim) and the part's own outline / shadow, then the geometry
	for _, d in part:GetDescendants() do
		if d:IsA("GuiObject") then
			scaleOwnLooks(d)
		end
	end
	scaleOwnLooks(part)
	local p, s = part.Position, part.Size
	part.Position = UDim2.fromScale(left + (p.X.Scale - left) * BAR_SCALE, middle + (p.Y.Scale - middle) * BAR_SCALE)
	part.Size = UDim2.fromScale(s.X.Scale * BAR_SCALE, s.Y.Scale * BAR_SCALE)
	table.insert(report, part.Name .. ": " .. before .. " -> " .. tostring(part.Position) .. " " .. tostring(part.Size))
end
minimap:SetAttribute("BarScale", BAR_SCALE)

-- 2b. the screen's rounded clip, where the whole map fills the phone
local clip = Instance.new("CanvasGroup")
clip.Name = "MapClip"
clip.BackgroundTransparency = 1
clip.BorderSizePixel = 0
clip.AnchorPoint = CENTER
clip.Position = UDim2.fromScale(0.5, 0.5)
clip.Size = UDim2.fromScale(1, 1)
clip.ZIndex = 1
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(SCREEN_CORNER, 0)
corner.Parent = clip
clip:SetAttribute("Note", "The live minimap mounts here and fills it (the whole map), clipped to the screen's round corners")
clip.Parent = mapScreen
table.insert(report, "MapClip added in Minimap.MapScreen")

-- 3. no "Map M" hint (the map card shows the key)
if mapKey ~= nil then
	mapKey:Destroy()
	actions:SetAttribute("Note", "MapKey removed 2026-10-06 (user request): the map card shows the map key")
	table.insert(report, "Actions.MapKey removed")
else
	table.insert(report, "Actions.MapKey was already gone")
end

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end

local offAnchor = 0
for _, root in { minimap, indicator } do
	for _, d in root:GetDescendants() do
		if d:IsA("GuiObject") and d.AnchorPoint ~= CENTER then
			offAnchor += 1
		end
	end
end
return table.concat(report, "\n") .. "\nGuiObjects off 0.5,0.5 in Minimap / Indicator: " .. offAnchor
