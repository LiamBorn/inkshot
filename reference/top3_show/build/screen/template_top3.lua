--[[
	template_top3.lua (t3-screen, 2026-10-21; reference/top3_show/build/screen/CHANGES.md): builds the runtime template
	StarterGui.UI.Drafts.Top5PlayersScreen_Top3 for MatchHud.Screens.Top3Screen from t3-import's
	Drafts.Top3Screen_Import (Figma Top3 1217:883) + clones of the live Top5PlayersScreen's Screen.LobbyBtn and
	Screen.XpStrip (same place, same look). Run once in Edit (execute_luau); it refuses to overwrite.

	Per place group (First / Second / Third, 375 x 208 design px):
	  * sized by the screen's HEIGHT (UIAspectRatioConstraint ScaleWithParentSize / Height; PLAN E10), Z First on top;
	  * Body (1 x 1, "Pose" UIScale: the F11 dry) holds everything;
	  * Plate re-boxed to the Goo picture's box (the splat's pivot), the droplets re-placed in it (behind the goo, as
	    drawn), + Glint (the F10 band over a white silhouette of the goo, glint_mask.png);
	  * Glow (F8, glow_gold.png) behind the plate (shown on the 1st only);
	  * texts as units Frame { Shadow, Text }: TextScaled off (the binder sizes and centres them), FitLine removed,
	    strokes' BaseThickness -> DesignThickness (the binder scales them with the plate), DesignTextSize /
	    DesignHeight attributes (1.155 x the Figma px, the import's boxes);
	  * PlaceWord + Weapon get a Shine label (a white band, F3 / R2-R3); Weapon a Glow label (the tier glow);
	  * Plus (the gold "+N", F6) and Sparkles.Spark1..5 { Rim } (R3), hidden;
	  * "Pose" / "Fit" UIScales where the binder animates.
	The gui: Version = "Top3" (the dispatcher's mark), the live Top5PlayersScreen's ScreenGui settings, Enabled false.
	Every GuiObject's AnchorPoint is asserted 0.5, 0.5.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")

local NAME = "Top5PlayersScreen_Top3"
local GROUP = Vector2.new(375, 208)
local ART = {
	Glint = "rbxassetid://113201973018839", -- art/glint_mask.png (white silhouette of the Goo, its framing)
	Glow = "rbxassetid://95609995009065", -- art/glow_gold.png (455 x 160 at 2x)
	Sparkle = "rbxassetid://125986037441484", -- art/sparkle.png (white fill)
	SparkleRim = "rbxassetid://130889212714376", -- art/sparkle_rim.png (white outline, tinted by tier)
}
local WHITE = Color3.new(1, 1, 1)
local GLINT_BAND = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.188, 1),
	NumberSequenceKeypoint.new(0.422, 0.45),
	NumberSequenceKeypoint.new(0.5, 0.15),
	NumberSequenceKeypoint.new(0.578, 0.45),
	NumberSequenceKeypoint.new(0.812, 1),
	NumberSequenceKeypoint.new(1, 1),
})
local SHINE_BAND = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.26, 1),
	NumberSequenceKeypoint.new(0.5, 0.05),
	NumberSequenceKeypoint.new(0.74, 1),
	NumberSequenceKeypoint.new(1, 1),
})

local UI = game:GetService("StarterGui"):WaitForChild("UI")
local drafts = UI:FindFirstChild("Drafts")
assert(drafts ~= nil, "no StarterGui.UI.Drafts")
assert(drafts:FindFirstChild(NAME) == nil, NAME .. " already exists: rename it _old first")
local source = drafts:FindFirstChild("Top3Screen_Import")
assert(source ~= nil and source:IsA("ScreenGui"), "no Drafts.Top3Screen_Import")
local live = UI:FindFirstChild("Top5PlayersScreen")
assert(live ~= nil and live:IsA("ScreenGui"), "no live Top5PlayersScreen")
assert(live:GetAttribute("Version") ~= "Top3", "the live Top5PlayersScreen is already the Top3 design")

local notes = {}
local function note(object: Instance, text: string)
	object:SetAttribute("Note", text)
	table.insert(notes, object.Name)
end

local function frame(name: string, parent: Instance, z: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Parent = parent
	return f
end

local function scaleNamed(parent: Instance, name: string): UIScale
	local s = Instance.new("UIScale")
	s.Name = name
	s.Parent = parent
	return s
end

-- Design px box (centre + size) of a GuiObject inside a parent of design size `parentSize`.
local function boxOf(object: GuiObject, parentSize: Vector2): (Vector2, Vector2)
	return Vector2.new(object.Position.X.Scale * parentSize.X, object.Position.Y.Scale * parentSize.Y),
		Vector2.new(object.Size.X.Scale * parentSize.X, object.Size.Y.Scale * parentSize.Y)
end

local function setBox(object: GuiObject, centre: Vector2, size: Vector2, parentSize: Vector2)
	object.Position = UDim2.fromScale(centre.X / parentSize.X, centre.Y / parentSize.Y)
	object.Size = UDim2.fromScale(size.X / parentSize.X, size.Y / parentSize.Y)
end

-- A text unit Frame { Shadow, Text }: TextScaled off at its design size, centred, strokes for the binder.
local function unit(f: GuiObject, designHeight: number)
	local size = math.floor(designHeight * 100 + 0.5) / 100
	f:SetAttribute("DesignTextSize", size)
	f:SetAttribute("DesignHeight", size)
	for _, label in f:GetChildren() do
		if label:IsA("TextLabel") then
			label.TextScaled = false
			label.TextWrapped = false
			label.TextSize = math.round(size)
			label.TextXAlignment = Enum.TextXAlignment.Center
			label.TextYAlignment = Enum.TextYAlignment.Center
			label:SetAttribute("FitLine", nil)
			for _, item in label:GetChildren() do
				if item:IsA("UITextSizeConstraint") then
					item:Destroy()
				elseif item:IsA("UIStroke") then
					local base = item:GetAttribute("BaseThickness")
					item:SetAttribute("BaseThickness", nil)
					item:SetAttribute("DesignThickness", if type(base) == "number" then base else item.Thickness)
					item.LineJoinMode = Enum.LineJoinMode.Round
				end
			end
		end
	end
end

-- A white band label over a unit's Text (F3 / R2-R3 shines).
local function shineOn(f: GuiObject)
	local text = f:FindFirstChild("Text") :: TextLabel
	local shine = text:Clone()
	shine.Name = "Shine"
	for _, item in shine:GetChildren() do
		item:Destroy()
	end
	shine.TextColor3 = WHITE
	shine.TextTransparency = 0
	shine.ZIndex = text.ZIndex + 1
	shine.Visible = false
	local band = Instance.new("UIGradient")
	band.Color = ColorSequence.new(WHITE)
	band.Transparency = SHINE_BAND
	band.Rotation = 10
	band.Offset = Vector2.new(-1.2, 0)
	band.Parent = shine
	shine.Parent = f
	note(shine, "a white band sweeping across the words (Top3Screen: the place word's metal shine F3, the gun's tier shine R2-R3)")
end

-- The tier glow under the gun's name (R2-R3): a copy with a thick soft outline in the tier's ink.
local function glowOn(f: GuiObject)
	local text = f:FindFirstChild("Text") :: TextLabel
	local glow = text:Clone()
	glow.Name = "Glow"
	for _, item in glow:GetChildren() do
		item:Destroy()
	end
	glow.TextColor3 = WHITE
	glow.TextTransparency = 0.35
	glow.ZIndex = 0
	glow.Visible = false
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Color = WHITE
	stroke.Thickness = 5
	stroke.Transparency = 0.45
	stroke:SetAttribute("DesignThickness", 5)
	stroke.Parent = glow
	glow.Parent = f
	note(glow, "the tier glow (Rare / Epic / Legendary): tinted and pulsed by Top3Screen")
end

local gui = source:Clone()
gui.Name = NAME
gui.Enabled = false
gui.IgnoreGuiInset = live.IgnoreGuiInset
gui.ScreenInsets = live.ScreenInsets
gui.ResetOnSpawn = live.ResetOnSpawn
gui.ZIndexBehavior = live.ZIndexBehavior
gui.DisplayOrder = live.DisplayOrder
gui.SafeAreaCompatibility = live.SafeAreaCompatibility
gui.ClipToDeviceSafeArea = live.ClipToDeviceSafeArea
gui:SetAttribute("Version", "Top3")
gui:SetAttribute("Figma", "Splatoon UI › InkShot › Top3 (1217:883)")
gui:SetAttribute("DesignWidth", 1920)
gui:SetAttribute("DesignHeight", 1080)
gui:SetAttribute("Built", "template_top3.lua (t3-screen) 2026-10-21 from Drafts.Top3Screen_Import")
local screen = gui:FindFirstChild("Screen") :: Frame
assert(screen ~= nil, "the draft has no Screen")
-- the designer Scaler never runs (UiScale replaces it): keep the live one's state
local ourScaler, liveScaler = gui:FindFirstChild("Scaler"), live:FindFirstChild("Scaler")
if ourScaler ~= nil and liveScaler ~= nil and ourScaler:IsA("BaseScript") and liveScaler:IsA("BaseScript") then
	ourScaler.Enabled = liveScaler.Enabled
end

local ORDER = { First = 4, Second = 3, Third = 2 }
for name, z in ORDER do
	local section = screen:FindFirstChild(name) :: Frame
	assert(section ~= nil, "the draft has no Screen." .. name)
	section.ZIndex = z
	local aspect = section:FindFirstChildOfClass("UIAspectRatioConstraint")
	if aspect == nil then
		aspect = Instance.new("UIAspectRatioConstraint")
		aspect.Parent = section
	end
	aspect.AspectRatio = GROUP.X / GROUP.Y
	aspect.AspectType = Enum.AspectType.ScaleWithParentSize
	aspect.DominantAxis = Enum.DominantAxis.Height
	-- Body: everything the plate shows, dried away as one (F11)
	local body = frame("Body", section, 1)
	scaleNamed(body, "Pose")
	note(body, "the whole plate (Top3Screen moves it with its player and dries it away with Pose)")
	for _, child in section:GetChildren() do
		if child:IsA("GuiObject") and child ~= body then
			child.Parent = body
		end
	end
	-- Plate re-boxed to the Goo picture (the splat's pivot); the droplets stay where Figma draws them
	local plate = body:FindFirstChild("Plate") :: Frame
	local goo = plate:FindFirstChild("Goo") :: ImageLabel
	assert(plate ~= nil and goo ~= nil, name .. ": no Plate.Goo")
	local plateCentre, plateSize = boxOf(plate, GROUP)
	local plateTopLeft = plateCentre - plateSize / 2
	local gooCentre, gooSize = boxOf(goo, plateSize)
	local newCentre = plateTopLeft + gooCentre
	local boxes = {}
	for _, child in plate:GetChildren() do
		if child:IsA("GuiObject") then
			local c, s = boxOf(child, plateSize)
			boxes[child] = { plateTopLeft + c, s }
		end
	end
	setBox(plate, newCentre, gooSize, GROUP)
	local newTopLeft = newCentre - gooSize / 2
	for child, box in boxes do
		setBox(child, box[1] - newTopLeft, box[2], gooSize)
	end
	note(plate, "the goo plate, boxed to the Goo picture: Top3Screen splats it on (F1), breathes it (F9), throws the droplets (F2)")
	local glint = Instance.new("ImageLabel")
	glint.Name = "Glint"
	glint.AnchorPoint = Vector2.new(0.5, 0.5)
	glint.Position = UDim2.fromScale(0.5, 0.5)
	glint.Size = UDim2.fromScale(1, 1)
	glint.BackgroundTransparency = 1
	glint.Image = ART.Glint
	glint.ImageColor3 = WHITE
	glint.ZIndex = goo.ZIndex + 1
	glint.Visible = false
	local band = Instance.new("UIGradient")
	band.Color = ColorSequence.new(WHITE)
	band.Transparency = GLINT_BAND
	band.Rotation = 10
	band.Offset = Vector2.new(-1.28, 0)
	band.Parent = glint
	glint.Parent = plate
	note(glint, "F10 the gloss glint: a white band over a white silhouette of the goo, every 4 s once settled")
	-- the 1st's gold glow (F8), behind the plate
	local glow = Instance.new("ImageLabel")
	glow.Name = "Glow"
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.BackgroundTransparency = 1
	glow.Image = ART.Glow
	glow.ZIndex = 0
	glow.Visible = false
	setBox(glow, newCentre + Vector2.new(3.9, -5), Vector2.new(455, 160), GROUP)
	glow.Parent = body
	note(glow, if name == "First" then "F8 the 1st's soft gold glow (MatchEndConfig.Top3.FirstGlow; none on low quality)" else "F8 is the 1st's only: stays hidden here")
	-- texts
	local title = body:FindFirstChild("Title") :: Frame
	local using = body:FindFirstChild("Using") :: Frame
	assert(title ~= nil and using ~= nil, name .. ": no Title / Using")
	local _, titleSize = boxOf(title, GROUP)
	local _, usingSize = boxOf(using, GROUP)
	for _, part in { "Splatters", "Lifetime" } do
		local f = body:FindFirstChild(part) :: Frame
		assert(f ~= nil, name .. ": no " .. part)
		local _, s = boxOf(f, GROUP)
		unit(f, s.Y)
		scaleNamed(f, "Pose")
	end
	for _, part in { "PlaceWord", "PlayerName" } do
		local f = title:FindFirstChild(part) :: Frame
		assert(f ~= nil, name .. ": no Title." .. part)
		local _, s = boxOf(f, titleSize)
		unit(f, s.Y)
	end
	for _, part in { "Label", "Weapon" } do
		local f = using:FindFirstChild(part) :: Frame
		assert(f ~= nil, name .. ": no Using." .. part)
		local _, s = boxOf(f, usingSize)
		unit(f, s.Y)
	end
	scaleNamed(title, "Fit")
	scaleNamed(using, "Fit")
	local word = title:FindFirstChild("PlaceWord") :: Frame
	scaleNamed(word, "Pose")
	shineOn(word)
	local weapon = using:FindFirstChild("Weapon") :: Frame
	scaleNamed(weapon, "Pose")
	shineOn(weapon)
	glowOn(weapon)
	-- the gold "+N" (F6): a copy of the Lifetime line at the mock-up's 21 px
	local lifetime = body:FindFirstChild("Lifetime") :: Frame
	local plus = lifetime:Clone()
	plus.Name = "Plus"
	for _, item in plus:GetChildren() do
		if item:IsA("UIScale") then
			item:Destroy()
		end
	end
	for _, label in plus:GetChildren() do
		if label:IsA("TextLabel") then
			label.Text = "+137"
		end
	end
	local plusSize = 21 * 1.155
	setBox(plus, Vector2.new(320, 128), Vector2.new(70, plusSize), GROUP)
	unit(plus, plusSize)
	scaleNamed(plus, "Pose")
	plus.Visible = false
	plus.ZIndex = 6
	plus.Parent = body
	note(plus, "F6 the gold +N (this match's credited splats) floating up from the Lifetime line")
	-- sparkles round the gun's name (R3: Epic / Legendary)
	local sparkles = frame("Sparkles", body, 7)
	note(sparkles, "R3 the Epic / Legendary sparkles round the gun's name (Top3Screen places them; none on low quality)")
	for index = 1, 5 do
		local spark = Instance.new("ImageLabel")
		spark.Name = "Spark" .. index
		spark.AnchorPoint = Vector2.new(0.5, 0.5)
		spark.BackgroundTransparency = 1
		spark.Image = ART.Sparkle
		spark.Visible = false
		spark.ZIndex = 1
		setBox(spark, Vector2.new(200 + index * 24, 190), Vector2.new(22, 22), GROUP)
		local rim = Instance.new("ImageLabel")
		rim.Name = "Rim"
		rim.AnchorPoint = Vector2.new(0.5, 0.5)
		rim.Position = UDim2.fromScale(0.5, 0.5)
		rim.Size = UDim2.fromScale(1, 1)
		rim.BackgroundTransparency = 1
		rim.Image = ART.SparkleRim
		rim.ImageColor3 = Color3.fromRGB(196, 40, 255)
		rim.ZIndex = 2
		rim.Parent = spark
		spark.Parent = sparkles
	end
	-- z inside the Body: glow, plate, lines, title, using, plus, sparkles
	local zOf = { Glow = 0, Plate = 1, Splatters = 2, Lifetime = 3, Title = 4, Using = 5, Plus = 6, Sparkles = 7 }
	for _, child in body:GetChildren() do
		if child:IsA("GuiObject") and zOf[child.Name] ~= nil then
			child.ZIndex = zOf[child.Name]
		end
	end
end

-- LOBBY + the XP strip: today's, same place, same look (D7, D3)
for _, part in { "LobbyBtn", "XpStrip" } do
	local original = live.Screen:FindFirstChild(part)
	assert(original ~= nil, "the live Top5PlayersScreen has no Screen." .. part)
	assert(screen:FindFirstChild(part) == nil, "the draft already has " .. part)
	original:Clone().Parent = screen
end
local version = screen:FindFirstChild("Version")
if version ~= nil then
	version.ZIndex = 1
	note(version, "D17 the InkShot version line (static; Top3Screen writes LoadoutModel.version once a second of l)")
end

-- every GuiObject at 0.5, 0.5
local off = {}
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
		table.insert(off, d:GetFullName())
	end
end
assert(#off == 0, "anchors off 0.5: " .. table.concat(off, ", "))

local recording = ChangeHistoryService:TryBeginRecording("Top3 runtime template")
local ok, err = pcall(function()
	gui.Parent = drafts
end)
if recording then
	ChangeHistoryService:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
local count = 0
for _ in gui:GetDescendants() do
	count += 1
end
return string.format("built %s (%d descendants); %d notes", gui:GetFullName(), count, #notes)
