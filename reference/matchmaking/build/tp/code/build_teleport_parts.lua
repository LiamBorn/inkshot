-- Adds the matchmaking teleport / arrival parts to ReplicatedFirst.LoadingGuiV2 (loading screen v2's template;
-- reference/matchmaking/build/CONTRACT.md, notes/mm-teleport.md §3). Run in Edit mode (paste inline). Idempotent: it
-- replaces only the parts it owns (Fader.Tint, Fader.Board.Dots, Fader.Board.Loading.Segments) and stamps the
-- template's TeleportParts attribute; every other part (the user's / v2's) is untouched. Rollback: delete those three
-- parts and the attribute (ReplicatedFirst.LoadingScreen.V2 then draws today's join screen only; TeleportScreen is off).
-- Positions are 1920 x 1080 design px on the 16:9 Board (v2's convention); the runtime animates everything from the
-- resting look recorded here, so the resting values below are the "fully shown" ones and Visible = false hides them.
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local gui = ReplicatedFirst:FindFirstChild("LoadingGuiV2")
assert(gui ~= nil and gui:IsA("ScreenGui"), "no ReplicatedFirst.LoadingGuiV2")
local fader = gui:FindFirstChild("Fader")
local board = fader and fader:FindFirstChild("Board")
local loading = board and board:FindFirstChild("Loading")
assert(fader and board and loading, "LoadingGuiV2 is not v2's template (Fader.Board.Loading missing)")

local A = {
	DotsSheet = "rbxassetid://72402566294452", -- 24 frames, 3 x 8 cells of 340 x 120 (tp/make_dots_sheet.py)
	SoftGlow = "rbxassetid://107213789844223",
	Vignette = "rbxassetid://136501142440976",
}
local LIME = Color3.fromRGB(178, 240, 44)
local DARK = Color3.fromRGB(10, 7, 18)

local function new(class: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(class)
	if o:IsA("GuiObject") then
		o.AnchorPoint = Vector2.new(0.5, 0.5)
		o.BorderSizePixel = 0
	end
	for k, v in pairs(props) do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end
local function P(x: number, y: number): UDim2
	return UDim2.fromScale(x / 1920, y / 1080)
end
local function circle(name: string, parent: Instance, color: Color3, z: number): Frame
	local c = new("Frame", { Name = name, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.05, 0.05), BackgroundColor3 = color, BackgroundTransparency = 1, ZIndex = z }, parent)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, c)
	return c
end

for _, path in { { fader, "Tint" }, { board, "Dots" }, { loading, "Segments" } } do
	local old = path[1]:FindFirstChild(path[2])
	if old ~= nil then
		old:Destroy()
	end
end

-- The tint over the blurred world while the client is still in the old server (T1): v2's navy -> plum at 62 % and a
-- soft vignette. ZIndex 2: above the (then hidden) Backdrop, under the Board.
local tint = new("Frame", { Name = "Tint", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.38, ZIndex = 2, Visible = false }, fader)
new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(11, 12, 30), Color3.fromRGB(23, 14, 44)) }, tint)
new("ImageLabel", { Name = "Vignette", Image = A.Vignette, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ImageTransparency = 0.45, ZIndex = 3 }, tint)

-- The three gooey ink dots (T2): a 24-frame flipbook (Sheet, ImageRectOffset per frame), a lime glow under them, three
-- native discs for the landing and the arrival pop (Pop1-3), and the pop's droplets (Drops). Centre (960, 548).
local dots = new("Frame", { Name = "Dots", Position = P(960, 548), Size = P(340, 120), BackgroundTransparency = 1, ZIndex = 13, Visible = false }, board)
new("ImageLabel", { Name = "Glow", Image = A.SoftGlow, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(380 / 340, 380 / 120), BackgroundTransparency = 1, ImageColor3 = LIME, ImageTransparency = 0.82, ZIndex = 1 }, dots)
new("ImageLabel", { Name = "Sheet", Image = A.DotsSheet, ImageRectSize = Vector2.new(340, 120), ImageRectOffset = Vector2.new(0, 0), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Stretch, ZIndex = 2 }, dots)
for i = 1, 3 do
	-- a dot at rest: radius 21 (42 px across), its centre 2 px under the row (the engine's +2)
	local disc = new("Frame", { Name = "Pop" .. i, Position = UDim2.fromScale(0.5 + (i - 2) * 66 / 340, 0.5 + 2 / 120), Size = UDim2.fromScale(42 / 340, 42 / 120), BackgroundColor3 = LIME, BackgroundTransparency = 0, ZIndex = 3, Visible = false }, dots)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, disc)
	local stroke = new("UIStroke", { Color = DARK, Thickness = 4, Transparency = 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, disc)
	stroke:SetAttribute("BaseThickness", 4)
	local under = new("Frame", { Name = "Under", Position = UDim2.fromScale(0.55, 0.75), Size = UDim2.fromScale(0.55, 0.2), BackgroundColor3 = Color3.fromRGB(20, 60, 0), BackgroundTransparency = 0.75, ZIndex = 4 }, disc)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, under)
	local gloss = new("Frame", { Name = "Gloss", Position = UDim2.fromScale(0.34, 0.32), Size = UDim2.fromScale(0.26, 0.16), Rotation = -31.5, BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.235, ZIndex = 5 }, disc)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, gloss)
end
local dotDrops = new("Frame", { Name = "Drops", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 6 }, dots)
for i = 1, 21 do
	circle("Drop" .. i, dotDrops, if i % 3 == 1 then Color3.new(1, 1, 1) else LIME, 6)
end

-- The roster (T4): the bar splits into one segment per seat (up to 8), each a pill in its player's team ink with YOU on
-- the local player's; a seat's ink splats in when its player arrives. Over the bar's inner area (x 4..416, y 4..20 of
-- the 420 x 24 bar). Seg<i>: Back (the empty seat), Ink (the pill; UIScale Pop; gradient lighter at the top), Gloss,
-- Flash (READY's white flash), You. The runtime places and sizes them.
local function block(x: number, y: number): UDim2 -- design px -> fraction of the loading block (x 1430..1870, y 929..1059)
	return UDim2.fromScale((x - 1430) / 440, (y - 929) / 130)
end
local segments = new("Frame", { Name = "Segments", Position = block(1650, 994), Size = UDim2.fromScale(420 / 440, 24 / 130), BackgroundTransparency = 1, ZIndex = 4, Visible = false }, loading)
for i = 1, 8 do
	local seg = new("Frame", { Name = "Seg" .. i, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.2, 16 / 24), BackgroundTransparency = 1, ZIndex = 4 }, segments)
	local back = new("Frame", { Name = "Back", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.92, ZIndex = 4 }, seg)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, back)
	local ink = new("Frame", { Name = "Ink", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, ZIndex = 5 }, seg)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, ink)
	new("UIScale", { Name = "Pop", Scale = 1 }, ink)
	new("UIGradient", { Name = "Shade", Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 188, 70), Color3.fromRGB(255, 138, 20)) }, ink)
	local gloss = new("Frame", { Name = "Gloss", Position = UDim2.fromScale(0.5, 3.5 / 16), Size = UDim2.new(1, -16, 3 / 16, 0), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.7, ZIndex = 6 }, ink)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, gloss)
	local flash = new("Frame", { Name = "Flash", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, ZIndex = 7 }, ink)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, flash)
	local you = new("TextLabel", {
		Name = "You", Text = "YOU", FontFace = Font.fromEnum(Enum.Font.FredokaOne), TextColor3 = Color3.new(1, 1, 1), TextSize = 15,
		TextScaled = false, Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromScale(1, 1.4), BackgroundTransparency = 1, ZIndex = 8,
	}, ink)
	you:SetAttribute("BaseTextSize", 15)
	new("UIStroke", { Color = DARK, Thickness = 1.5, Transparency = 0.35, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual }, you):SetAttribute("BaseThickness", 1.5)
end
local segDrops = new("Frame", { Name = "Drops", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 9 }, segments)
for i = 1, 12 do
	circle("Drop" .. i, segDrops, Color3.new(1, 1, 1), 9)
end

gui:SetAttribute("TeleportParts", 1)
return string.format("LoadingGuiV2: +Tint, +Dots (%d), +Loading.Segments (%d); %d descendants", #dots:GetDescendants(), #segments:GetDescendants(), #gui:GetDescendants())
