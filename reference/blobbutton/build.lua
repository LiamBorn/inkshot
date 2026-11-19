local CANVAS = Vector2.new(1294, 1141) -- source pixels of the whole button
local PIECES = {
	{ Name = "Body", Rect = { 43, 107, 1251, 1034 }, Outline = Color3.fromRGB(1, 25, 91), Layers = { { Name = "Outline", Image = "rbxassetid://80852992317711" }, { Name = "Base", Image = "rbxassetid://87121612614242" }, { Name = "Glow", Image = "rbxassetid://112718212862186" }, { Name = "Tint", Image = "rbxassetid://139012234266663" }, { Name = "Shine", Image = "rbxassetid://114392140207766" } } },
	{ Name = "Droplet1", Rect = { 349, 54, 76, 77 }, Outline = Color3.fromRGB(0, 24, 116), Layers = { { Name = "Outline", Image = "rbxassetid://114589124514316" }, { Name = "Base", Image = "rbxassetid://118412034310661" }, { Name = "Glow", Image = "rbxassetid://112163172037648" }, { Name = "Tint", Image = "rbxassetid://76613545898335" }, { Name = "Shine", Image = "rbxassetid://107441491303196" } } },
	{ Name = "Droplet2", Rect = { 187, 0, 171, 191 }, Outline = Color3.fromRGB(0, 27, 122), Layers = { { Name = "Outline", Image = "rbxassetid://92606500019755" }, { Name = "Base", Image = "rbxassetid://118659901731585" }, { Name = "Glow", Image = "rbxassetid://111656679023877" }, { Name = "Tint", Image = "rbxassetid://130844648554509" }, { Name = "Shine", Image = "rbxassetid://91728757743149" } } },
	{ Name = "Droplet3", Rect = { 33, 88, 223, 219 }, Outline = Color3.fromRGB(0, 25, 122), Layers = { { Name = "Outline", Image = "rbxassetid://127021517333470" }, { Name = "Base", Image = "rbxassetid://114111005733036" }, { Name = "Glow", Image = "rbxassetid://96430440389298" }, { Name = "Tint", Image = "rbxassetid://76616226942035" }, { Name = "Shine", Image = "rbxassetid://110883498295815" } } },
	{ Name = "Droplet4", Rect = { 0, 267, 144, 116 }, Outline = Color3.fromRGB(0, 22, 113), Layers = { { Name = "Outline", Image = "rbxassetid://96041472198924" }, { Name = "Base", Image = "rbxassetid://133578558023550" }, { Name = "Glow", Image = "rbxassetid://139166580891273" }, { Name = "Tint", Image = "rbxassetid://116736158421102" }, { Name = "Shine", Image = "rbxassetid://99987041241218" } } },
	{ Name = "Droplet5", Rect = { 36, 378, 63, 67 }, Outline = Color3.fromRGB(0, 19, 108), Layers = { { Name = "Outline", Image = "rbxassetid://81191409462213" }, { Name = "Base", Image = "rbxassetid://98862692765480" }, { Name = "Glow", Image = "rbxassetid://133744172903492" }, { Name = "Tint", Image = "rbxassetid://95154489203444" }, { Name = "Shine", Image = "rbxassetid://136288358182259" } } },
}
local TINTS = { Base = Color3.fromRGB(6, 66, 253), Glow = Color3.fromRGB(11, 252, 253), Tint = Color3.fromRGB(255, 80, 253), Shine = Color3.fromRGB(255, 255, 255) }
local DESIGN = { W = 520.0, H = 458.5 } -- default size on a 1920x1080 screen
local CONTENT = { 99.8, 163.8, 1137.4, 734.2 } -- inside the panel, source px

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
