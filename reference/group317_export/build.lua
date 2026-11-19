--[[
	Figma "Splatoon UI" › Gameplay HUD › "Group 317" (node 256:146, 1920×1080)
	→ WIP place: StarterGui.UI.CombatTextScreen

	Every text is its own TextLabel (no baked images), so it can be edited at any time:
	  Screen.HitText.Damage        "30"        (Figma "30")
	  Screen.HitText.Crit          "Crit!"     (Figma "Crit!", rotated 5° counter-clockwise)
	  Screen.HitText.Kill          "Kill!"     (Figma "Kill!", rotated 5° clockwise)
	  Screen.PointsPopup.PlayerName "LiamBorn" (Figma "LiamBorn", solid white, right-aligned)
	  Screen.PointsPopup.Points     "+150p"    (Figma "+150p", left-aligned)

	Figma text: Fredoka Bold 65 px, 4 px black outside stroke, fill white → #999999 top to bottom
	("LiamBorn" is plain white). Roblox: FredokaOne + UIStroke (BaseThickness 4) + UIGradient
	(Rotation 90). Roblox's TextSize is the line height (1.21 em) and FredokaOne draws ~6 % larger
	than Fredoka Bold at the same em, so a 75 px line matches Figma's 65 px text (cap height equal,
	widths within ~1 %). Labels use TextScaled in 75-design-px-high boxes wider than their text:
	the size stays the same when the text changes, and the box only shrinks text that outgrows it.
	The Figma background (the baseplate screenshot) is a mock-up and is not imported.

	Layout follows the other StarterGui.UI templates: design coordinates on a 1920×1080 frame,
	sections in scale with UIAspectRatioConstraint (FitWithinMaxSize), and the Scaler LocalScript
	scales each UIStroke from its BaseThickness attribute.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local StarterGui = game:GetService("StarterGui")

local DW, DH = 1920, 1080
local LINE = 75 -- design px; see the header
local NUDGE = 1 -- FredokaOne's capitals sit ~1 px higher in their line than Fredoka Bold's
local STROKE = 4
local WHITE = Color3.new(1, 1, 1)
local GREY = Color3.fromRGB(153, 153, 153) -- Figma #999999

local folder = StarterGui:FindFirstChild("UI")
assert(folder ~= nil, "StarterGui.UI is missing")
assert(folder:FindFirstChild("CombatTextScreen") == nil, "StarterGui.UI.CombatTextScreen already exists")
local scalerSource = folder:FindFirstChild("JudgingScreen") and folder.JudgingScreen:FindFirstChild("Scaler")
assert(scalerSource ~= nil, "StarterGui.UI.JudgingScreen.Scaler (copied as this screen's Scaler) is missing")

local recording = ChangeHistoryService:TryBeginRecording("Import Figma Group 317 (CombatTextScreen)")

local function designAttributes(instance: Instance, x: number, y: number, w: number, h: number)
	instance:SetAttribute("DX", x)
	instance:SetAttribute("DY", y)
	instance:SetAttribute("DW", w)
	instance:SetAttribute("DH", h)
end

local gui = Instance.new("ScreenGui")
gui.Name = "CombatTextScreen"
gui.Enabled = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.ResetOnSpawn = false
gui:SetAttribute("DesignWidth", DW)
gui:SetAttribute("DesignHeight", DH)

local scaler = scalerSource:Clone()
scaler.Parent = gui

local screen = Instance.new("Frame")
screen.Name = "Screen"
screen.BackgroundTransparency = 1
screen.Size = UDim2.fromScale(1, 1)
designAttributes(screen, 0, 0, DW, DH)
screen.Parent = gui

type Rect = { x: number, y: number, w: number, h: number }

-- A section: design rect `r`, anchored at (ax, ay) of itself, aspect-locked like the other templates.
local function section(name: string, r: Rect, ax: number, ay: number, z: number): (Frame, Rect)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(ax, ay)
	frame.Position = UDim2.fromScale((r.x + ax * r.w) / DW, (r.y + ay * r.h) / DH)
	frame.Size = UDim2.fromScale(r.w / DW, r.h / DH)
	frame.ZIndex = z
	designAttributes(frame, r.x, r.y, r.w, r.h)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = r.w / r.h
	aspect.AspectType = Enum.AspectType.FitWithinMaxSize
	aspect.DominantAxis = Enum.DominantAxis.Width
	aspect.Parent = frame
	frame.Parent = screen
	return frame, r
end

type LabelSpec = {
	name: string,
	text: string,
	box: Rect, -- unrotated design rect (screen coordinates)
	anchor: Vector2, -- the point of the box that stays put when it is resized
	alignX: Enum.TextXAlignment,
	rotation: number, -- Roblox degrees (clockwise)
	gradient: boolean,
	z: number,
}

local function label(parent: Frame, area: Rect, spec: LabelSpec): TextLabel
	local b = spec.box
	local text = Instance.new("TextLabel")
	text.Name = spec.name
	text.BackgroundTransparency = 1
	text.AnchorPoint = spec.anchor
	text.Position = UDim2.fromScale(
		(b.x + spec.anchor.X * b.w - area.x) / area.w,
		(b.y + spec.anchor.Y * b.h - area.y) / area.h
	)
	text.Size = UDim2.fromScale(b.w / area.w, b.h / area.h)
	text.Rotation = spec.rotation
	text.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	text.Text = spec.text
	text.TextColor3 = WHITE
	text.TextScaled = true -- turns TextWrapped on; setting TextWrapped = false after it switches TextScaled off
	text.TextXAlignment = spec.alignX
	text.TextYAlignment = Enum.TextYAlignment.Center
	text.ZIndex = spec.z
	designAttributes(text, b.x, b.y, b.w, b.h)

	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 100
	cap.MinTextSize = 1
	cap.Parent = text

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Thickness = STROKE
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke:SetAttribute("BaseThickness", STROKE)
	stroke.Parent = text

	if spec.gradient then
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = 90 -- top → bottom
		gradient.Color = ColorSequence.new(WHITE, GREY)
		gradient.Parent = text
	end

	text.Parent = parent
	return text
end

-- Centre-anchored box `w` wide around a Figma text centre (cx, cy).
local function around(cx: number, cy: number, w: number): Rect
	return { x = cx - w / 2, y = cy + NUDGE - LINE / 2, w = w, h = LINE }
end

-- Hit text: "30", "Crit!", "Kill!" climbing to the right (Figma centres from each node's transform).
local HIT_W = 420 -- room for longer words ("Headshot!") at full size
local hitBoxes = {
	Damage = around(717.00, 540.50, HIT_W),
	Crit = around(815.19, 456.01, HIT_W),
	Kill = around(944.69, 366.06, HIT_W),
}
local hitArea: Rect = { x = 500, y = 325, w = 660, h = 260 }
local hit = section("HitText", hitArea, 0.5, 0.5, 1)
label(hit, hitArea, { name = "Damage", text = "30", box = hitBoxes.Damage, anchor = Vector2.new(0.5, 0.5), alignX = Enum.TextXAlignment.Center, rotation = 0, gradient = true, z = 1 })
label(hit, hitArea, { name = "Crit", text = "Crit!", box = hitBoxes.Crit, anchor = Vector2.new(0.5, 0.5), alignX = Enum.TextXAlignment.Center, rotation = -5, gradient = true, z = 2 })
label(hit, hitArea, { name = "Kill", text = "Kill!", box = hitBoxes.Kill, anchor = Vector2.new(0.5, 0.5), alignX = Enum.TextXAlignment.Center, rotation = 5, gradient = true, z = 3 })

-- Points popup: "LiamBorn" ends at x 1653 (right-aligned, longer names grow left), "+150p" starts
-- at x 1673 (left-aligned). Anchored to the right edge of the screen.
local rowTop = 314.5 + NUDGE - LINE / 2
local pointsArea: Rect = { x = 1053, y = rowTop, w = 847, h = LINE }
local points = section("PointsPopup", pointsArea, 1, 0.5, 2)
label(points, pointsArea, { name = "PlayerName", text = "LiamBorn", box = { x = 1053, y = rowTop, w = 600, h = LINE }, anchor = Vector2.new(1, 0.5), alignX = Enum.TextXAlignment.Right, rotation = 0, gradient = false, z = 1 })
label(points, pointsArea, { name = "Points", text = "+150p", box = { x = 1673, y = rowTop, w = 227, h = LINE }, anchor = Vector2.new(0, 0.5), alignX = Enum.TextXAlignment.Left, rotation = 0, gradient = true, z = 2 })

gui.Parent = folder

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end

return "built " .. gui:GetFullName()
