"""
Generates build.lua: the Luau that builds StarterGui.InkBlobButton in the "UI" place from
layers/layout.json and assets.json (uploaded image ids).

Layout: the button's canvas is the union of all pieces (source pixels). Every piece is a Frame placed in
scale units of that canvas, holding its five white layers (ImageLabels tinted with ImageColor3), so the
whole button scales as one from its UIAspectRatioConstraint on every screen size.
"""

import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
layout = json.load(open(os.path.join(HERE, "layers", "layout.json")))
assets = json.load(open(os.path.join(HERE, "assets.json")))

pieces = layout["pieces"]
x0 = min(p["Rect"][0] for p in pieces)
y0 = min(p["Rect"][1] for p in pieces)
x1 = max(p["Rect"][0] + p["Rect"][2] for p in pieces)
y1 = max(p["Rect"][1] + p["Rect"][3] for p in pieces)
CW, CH = x1 - x0, y1 - y0

# default on-screen size at 1920x1080 (design px)
DESIGN_W = 520.0
DESIGN_H = DESIGN_W * CH / CW


def c3(rgb):
    return "Color3.fromRGB(%d, %d, %d)" % tuple(rgb)


lines = []
lines.append("local CANVAS = Vector2.new(%d, %d) -- source pixels of the whole button" % (CW, CH))
lines.append("local PIECES = {")
for p in pieces:
    x, y, w, h = p["Rect"]
    layers = []
    for l in p["Layers"]:
        layers.append('{ Name = "%s", Image = "%s" }' % (l["Name"], assets[l["File"]]))
    lines.append(
        '\t{ Name = "%s", Rect = { %d, %d, %d, %d }, Outline = %s, Layers = { %s } },'
        % (p["Name"], x - x0, y - y0, w, h, c3(p["Navy"]), ", ".join(layers))
    )
lines.append("}")
pal = layout["palette"]
lines.append(
    "local TINTS = { Base = %s, Glow = %s, Tint = %s, Shine = %s }"
    % (c3(pal["Base"]), c3(pal["Glow"]), c3(pal["Tint"]), c3(pal["Shine"]))
)
lines.append("local DESIGN = { W = %.1f, H = %.1f } -- default size on a 1920x1080 screen" % (DESIGN_W, DESIGN_H))

body = next(p for p in pieces if p["Name"] == "Body")
bx, by, bw, bh = body["Rect"]
ring = body["Ring"]
# text area: the panel's inside, kept clear of the ring and the bottom drip
content = (bx - x0 + ring * 1.6, by - y0 + ring * 1.6, bw - ring * 3.2, bh * 0.82 - ring * 3.2)
lines.append("local CONTENT = { %.1f, %.1f, %.1f, %.1f } -- inside the panel, source px" % content)

prelude = "\n".join(lines)

body_lua = r'''
local StarterGui = game:GetService("StarterGui")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local recording = nil
pcall(function()
	recording = ChangeHistoryService:TryBeginRecording("Import InkBlobButton")
end)

local old = StarterGui:FindFirstChild("InkBlobButton")
if old then
	old:Destroy()
end

local function new(class, props, parent)
	local inst = Instance.new(class)
	for k, v in props do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

local function scaleRect(rect)
	return UDim2.fromScale(rect[1] / CANVAS.X, rect[2] / CANVAS.Y), UDim2.fromScale(rect[3] / CANVAS.X, rect[4] / CANVAS.Y)
end

local gui = new("ScreenGui", {
	Name = "InkBlobButton",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 10,
}, nil)

local button = new("ImageButton", {
	Name = "BlobButton",
	BackgroundTransparency = 1,
	Image = "",
	AutoButtonColor = false,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(DESIGN.W / 1920, DESIGN.H / 1080),
}, gui)
button:SetAttribute("DW", DESIGN.W)
button:SetAttribute("DH", DESIGN.H)
button:SetAttribute("DX", 960 - DESIGN.W / 2)
button:SetAttribute("DY", 540 - DESIGN.H / 2)
new("UIAspectRatioConstraint", {
	AspectRatio = CANVAS.X / CANVAS.Y,
	AspectType = Enum.AspectType.FitWithinMaxSize,
	DominantAxis = Enum.DominantAxis.Width,
}, button)

local droplets = new("Frame", {
	Name = "Droplets",
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1),
	ZIndex = 2,
}, nil)

local LAYER_ORDER = { Outline = 1, Base = 2, Glow = 3, Tint = 4, Shine = 5 }
for _, piece in PIECES do
	local position, size = scaleRect(piece.Rect)
	local isBody = piece.Name == "Body"
	local frame = new("Frame", {
		Name = piece.Name,
		BackgroundTransparency = 1,
		Position = position,
		Size = size,
		ZIndex = 1,
	}, if isBody then button else droplets)
	frame:SetAttribute("SourceRect", Rect.new(piece.Rect[1], piece.Rect[2], piece.Rect[1] + piece.Rect[3], piece.Rect[2] + piece.Rect[4]))
	for _, layer in piece.Layers do
		new("ImageLabel", {
			Name = layer.Name,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Image = layer.Image,
			ImageColor3 = if layer.Name == "Outline" then piece.Outline else TINTS[layer.Name],
			ScaleType = Enum.ScaleType.Stretch,
			ZIndex = LAYER_ORDER[layer.Name],
		}, frame)
	end
end
droplets.Parent = button

local cPos, cSize = scaleRect(CONTENT)
local content = new("Frame", {
	Name = "Content",
	BackgroundTransparency = 1,
	Position = cPos,
	Size = cSize,
	ZIndex = 3,
}, button)
local label = new("TextLabel", {
	Name = "Label",
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(0.9, 0.45),
	FontFace = Font.fromEnum(Enum.Font.FredokaOne),
	Text = "",
	TextColor3 = Color3.new(1, 1, 1),
	TextScaled = true,
	ZIndex = 1,
}, content)
new("UITextSizeConstraint", { MaxTextSize = 100 }, label)
local stroke = new("UIStroke", {
	Color = PIECES[1].Outline,
	Thickness = 3,
	LineJoinMode = Enum.LineJoinMode.Round,
}, label)
stroke:SetAttribute("BaseThickness", 3)

-- Outline strokes keep their proportion to the button on every screen (BaseThickness is the
-- thickness at the button's design width DW).
local scaler = new("LocalScript", { Name = "Scaler" }, gui)
scaler.Source = [[
local gui = script.Parent

local function rescale()
	for _, root in gui:GetChildren() do
		local designWidth = root:GetAttribute("DW")
		if root:IsA("GuiObject") and type(designWidth) == "number" and root.AbsoluteSize.X > 0 then
			local factor = root.AbsoluteSize.X / designWidth
			for _, stroke in root:GetDescendants() do
				local base = stroke:GetAttribute("BaseThickness")
				if stroke:IsA("UIStroke") and type(base) == "number" then
					stroke.Thickness = math.max(base * factor, 0.75)
				end
			end
		end
	end
end

for _, root in gui:GetChildren() do
	if root:IsA("GuiObject") then
		root:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
	end
end
rescale()
]]

gui.Parent = StarterGui
if recording then
	pcall(function()
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end)
end

local count = 0
for _, d in gui:GetDescendants() do
	if d:IsA("ImageLabel") then
		count += 1
	end
end
return string.format("built InkBlobButton: %d image layers, canvas %dx%d", count, CANVAS.X, CANVAS.Y)
'''

with open(os.path.join(HERE, "build.lua"), "w") as f:
    f.write(prelude + "\n" + body_lua)
print("canvas", CW, CH, "design", DESIGN_W, round(DESIGN_H, 1), "content", [round(v, 1) for v in content])
