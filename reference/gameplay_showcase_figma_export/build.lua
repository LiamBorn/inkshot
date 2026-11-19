--!nocheck
-- Figma -> Roblox screen builder (Studio Edit mode, through execute_luau; the placeholders are filled
-- per screen). Builds StarterGui.UI.<Screen> from planner.js's element list:
--   * every layer is its own instance (Frame / ImageLabel / ImageButton / TextLabel), sizes and
--     positions in scale of the parent, so anything can be resized, recoloured or given new images;
--   * top-level parts are anchored to their nearest screen edge with an aspect lock, or, with
--     META.Board, all sit on one centred 16:9 "Board" (screens whose parts line up across the
--     width), so the screen fits PC, mobile, tablet and console;
--   * outlines (UIStroke "BaseThickness") and shadows (UIShadow "BaseBlur" / "BaseOffset" /
--     "BaseSpread") are rescaled per screen by the Scaler LocalScript, which also keeps one-line
--     texts ("FitLine") at their size past Roblox's 100 px text limit and shows a button's
--     StateHovered / StatePressed layers;
--   * one-colour pictures are white images tinted with ImageColor3 (e.tint), so they can be recoloured.
-- META options: Folder (build into StarterGui.UI.<Folder>, e.g. "Drafts"); Center (every GuiObject gets
-- AnchorPoint 0.5, 0.5: positions are centres, top-level parts stay centred on their design spot with an
-- aspect lock); TextFrames (a text with a drop shadow becomes a Frame holding "Shadow" and "Text"
-- labels, the shape the game's screen code reads); Board; Insets.
-- The planner leaves defaults out: v=1, r=0, imgT=0, multi=0, font FredokaOne, ax C, white text and
-- the white base under a gradient.
local META = {Screen="GameplayShowcaseScreen_Import",Folder="Drafts",Center=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="1785:38 GameplayShowcase"}
local PLAN = {
{i=1,p=0,k="F",n="Announce",cx=961.3,cy=287.3,w=867,h=307.3,r=-4.2},
{i=2,p=1,k="L",n="Panel",tint={174,241,25},img="R1",cx=432.3,cy=145.6,w=521,h=72},
{i=3,p=1,k="L",n="SplatLeft",img="R2",cx=151.4,cy=152.9,w=205,h=205,r=-50.7},
{i=4,p=1,k="L",n="SplatRight",img="R3",cx=713.3,cy=153.6,w=205,h=205,r=-129.3},
{i=5,p=1,k="T",n="Label",cx=434.1,cy=145.9,w=408.9,h=63.5,ts=63.5,t="DOUBLE SPLAT",tstroke={0,0,0,0,5}},
{i=6,p=0,k="F",n="ServerStatus",cx=1644.4,cy=59,w=418.7,h=26},
{i=7,p=6,k="T",n="Region",cx=58.2,cy=11.9,w=116.4,h=19.9,font="Montserrat:ExtraBold",ts=19.9,ax="L",color={201,203,207,0.45},t="Los Angeles"},
{i=8,p=6,k="L",n="Pin",imgT=0.45,img="R4",cx=123.4,cy=14.5,w=17,h=23},
{i=9,p=6,k="T",n="Ping",cx=187.8,cy=12.8,w=67.6,h=25.7,font="Montserrat:ExtraBold",ts=25.7,ax="L",color={201,203,207,0.45},t="62ms"},
{i=10,p=6,k="T",n="FPS",cx=262.6,cy=12.8,w=86.7,h=25.7,font="Montserrat:ExtraBold",ts=25.7,ax="L",color={31,178,74,0.25},t="60 FPS"},
{i=11,p=6,k="T",n="Version",cx=364.3,cy=14.4,w=131.2,h=22.9,font="Montserrat:ExtraBold",ts=22.9,ax="L",color={201,203,207,0.45},t="Version 0.41"},
{i=12,p=0,k="F",n="GunSlots",cx=1571.5,cy=956.5,w=559,h=123},
{i=13,p=12,k="B",n="Slot1",cx=242,cy=68,w=110,h=110},
{i=14,p=13,k="L",n="Back",tint={77,77,77},img="R5",cx=55,cy=55,w=112,h=112},
{i=15,p=13,k="L",n="Main",img="R6",cx=55,cy=57,w=118,h=118},
{i=16,p=13,k="L",n="Shade",img="R7",cx=55,cy=55,w=106,h=106},
{i=17,p=13,k="L",n="Texture",img="R8",cx=55,cy=55,w=106,h=106},
{i=18,p=13,k="F",n="Badge",cx=97.6,cy=12.6,w=19.3,h=19.5},
{i=19,p=18,k="L",n="Plate",tint={5,5,7},img="R9",cx=9.5,cy=10.1,w=21,h=22},
{i=20,p=18,k="T",n="Key",cx=9.8,cy=9.7,w=24.1,h=19.6,ts=19.6,t="1"},
{i=21,p=13,k="F",n="CornerAccent",cx=78.3,cy=79.3,w=58.5,h=56.5},
{i=22,p=21,k="L",n="Band",tint={206,206,206},img="R10",cx=29.5,cy=28.5,w=61,h=59},
{i=23,p=21,k="L",n="Triangle",tint={209,209,209},img="R11",cx=40.5,cy=39.5,w=38,h=37},
{i=24,p=13,k="L",n="Sparkle1",img="R12",cx=85.2,cy=38.2,w=16,h=17},
{i=25,p=13,k="L",n="Sparkle2",img="R13",cx=44.2,cy=26.7,w=16,h=17},
{i=26,p=13,k="L",n="Sparkle3",img="R14",cx=27.3,cy=63.8,w=15,h=16},
{i=27,p=13,k="L",n="Sparkle4",img="R15",cx=69.7,cy=77.2,w=13,h=14},
{i=28,p=12,k="B",n="Slot2",cx=368,cy=68,w=110,h=110},
{i=29,p=28,k="L",n="Back",tint={68,103,190},img="R16",cx=55,cy=55,w=112,h=112},
{i=30,p=28,k="L",n="Main",img="R17",cx=55,cy=57,w=118,h=118},
{i=31,p=28,k="L",n="Shade",img="R18",cx=55,cy=55,w=106,h=106},
{i=32,p=28,k="L",n="Texture",img="R19",cx=55,cy=55,w=106,h=106},
{i=33,p=28,k="F",n="Badge",cx=97.5,cy=12.7,w=19,h=19.4},
{i=34,p=33,k="L",n="Plate",tint={5,5,7},img="R20",cx=9.5,cy=10,w=21,h=22},
{i=35,p=33,k="T",n="Key",cx=9.5,cy=9.7,w=24.1,h=19.6,ts=19.6,t="2"},
{i=36,p=28,k="F",n="CornerAccent",cx=78.3,cy=79.3,w=58.5,h=56.5},
{i=37,p=36,k="L",n="Band",tint={169,212,242},img="R21",cx=29.5,cy=28.5,w=61,h=59},
{i=38,p=36,k="L",n="Triangle",tint={177,215,241},img="R22",cx=40.5,cy=39.5,w=38,h=37},
{i=39,p=28,k="L",n="Sparkle1",img="R23",cx=85.2,cy=38.2,w=16,h=17},
{i=40,p=28,k="L",n="Sparkle2",img="R24",cx=44.2,cy=26.7,w=16,h=17},
{i=41,p=28,k="L",n="Sparkle3",img="R25",cx=27.3,cy=63.8,w=15,h=16},
{i=42,p=28,k="L",n="Sparkle4",img="R26",cx=69.7,cy=77.2,w=13,h=14},
{i=43,p=12,k="B",n="Slot3",cx=499,cy=60,w=120,h=120},
{i=44,p=43,k="L",n="Back",img="R27",cx=60.3,cy=60.4,w=129,h=129},
{i=45,p=43,k="L",n="Main",img="R28",cx=60.1,cy=62.2,w=128,h=128},
{i=46,p=43,k="L",n="Shade",img="R29",cx=60.1,cy=60.2,w=116,h=116},
{i=47,p=43,k="L",n="Texture",img="R30",cx=60.1,cy=60.2,w=116,h=116},
{i=48,p=43,k="F",n="Badge",cx=106.4,cy=14.4,w=21.4,h=22.5},
{i=49,p=48,k="L",n="Plate",tint={5,5,7},img="R31",cx=11,cy=11.5,w=24,h=25},
{i=50,p=48,k="T",n="Key",cx=10.6,cy=11.2,w=26.4,h=19.6,ts=19.6,t="3"},
{i=51,p=43,k="F",n="CornerAccent",cx=85.5,cy=86.7,w=64.1,h=61.9},
{i=52,p=51,k="L",n="Band",tint={242,212,169},img="R32",cx=32.5,cy=31,w=67,h=64},
{i=53,p=51,k="L",n="Triangle",tint={241,214,177},img="R33",cx=44.7,cy=43.1,w=42,h=40},
{i=54,p=43,k="L",n="Sparkle1",img="R34",cx=92.9,cy=42,w=16,h=18},
{i=55,p=43,k="L",n="Sparkle2",img="R35",cx=48,cy=29.4,w=16,h=18},
{i=56,p=43,k="L",n="Sparkle3",img="R36",cx=29.5,cy=69.5,w=15,h=16},
{i=57,p=43,k="L",n="Sparkle4",img="R37",cx=76,cy=84.7,w=13,h=15},
{i=58,p=12,k="F",n="WeaponName",cx=86,cy=102.5,w=172,h=29},
{i=59,p=58,k="F",n="Legendary",cx=86,cy=14.5,w=172,h=29},
{i=60,p=59,k="L",n="Bar",img="R38",cx=86,cy=18.5,w=204,h=39},
{i=61,p=59,k="T",n="Text",cx=86,cy=14.3,w=186.3,h=27.4,ts=27.4,grad={rot=0,keys={{0,245,143,1,0},{0.5,197,140,60,0},{1,245,143,1,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=62,p=58,k="F",n="Epic",v=0,cx=86,cy=14.5,w=172,h=29},
{i=63,p=62,k="L",n="Bar",img="R39",cx=86,cy=18.5,w=204,h=39},
{i=64,p=62,k="T",n="Text",cx=86,cy=14.3,w=186.3,h=27.4,ts=27.4,grad={rot=0,keys={{0,188,1,245,0},{0.5,120,68,190,0},{1,188,1,245,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=65,p=58,k="F",n="Rare",v=0,cx=86,cy=14.5,w=172,h=29},
{i=66,p=65,k="L",n="Bar",img="R40",cx=86,cy=18.5,w=204,h=39},
{i=67,p=65,k="T",n="Text",cx=86,cy=14.3,w=186.3,h=27.4,ts=27.4,grad={rot=0,keys={{0,1,146,245,0},{0.5,68,103,190,0},{1,1,146,245,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=68,p=58,k="F",n="Uncommon",v=0,cx=86,cy=14.5,w=172,h=29},
{i=69,p=68,k="L",n="Bar",img="R41",cx=86,cy=18.5,w=204,h=39},
{i=70,p=68,k="T",n="Text",cx=86,cy=14.3,w=186.3,h=27.4,ts=27.4,grad={rot=0,keys={{0,1,245,17,0},{0.5,68,190,90,0},{1,1,245,17,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=71,p=58,k="F",n="Common",v=0,cx=86,cy=14.5,w=172,h=29},
{i=72,p=71,k="L",n="Bar",img="R42",cx=86,cy=18.5,w=204,h=39},
{i=73,p=71,k="T",n="Text",cx=86,cy=14.3,w=186.3,h=27.4,ts=27.4,grad={rot=0,keys={{0,233,233,233,0},{0.5,77,77,77,0},{1,233,233,233,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=74,p=0,k="F",n="KeyBar",cx=1723,cy=1038.5,w=256,h=41},
{i=75,p=74,k="B",n="SettingsBtn",cx=60,cy=20.5,w=120,h=41},
{i=76,p=75,k="F",n="Pill",cx=60,cy=23,w=120,h=26,bg={5,5,7,0},stroke={43,46,53,0,1,"I"},corner=13},
{i=77,p=75,k="T",n="Key",cx=12.1,cy=20.7,w=24.1,h=39.6,ts=39.6,ax="L",t="S",tstroke={5,5,7,0,2.5}},
{i=78,p=75,k="T",n="Label",cx=55.2,cy=24,w=62.3,h=17.3,ts=17.3,ax="L",t="Settings"},
{i=79,p=74,k="B",n="LobbyBtn",cx=196,cy=20.5,w=120,h=41},
{i=80,p=79,k="F",n="Pill",cx=60,cy=23,w=120,h=26,bg={5,5,7,0},stroke={43,46,53,0,1,"I"},corner=13},
{i=81,p=79,k="T",n="Key",cx=12.6,cy=20.7,w=25.2,h=39.6,ts=39.6,ax="L",t="L",tstroke={5,5,7,0,2.5}},
{i=82,p=79,k="T",n="Label",cx=49.8,cy=24,w=49.6,h=17.3,ts=17.3,ax="L",t="Lobby"}
}
local ASSETS = {R1="rbxassetid://71566000452988",R2="rbxassetid://107300231594996",R3="rbxassetid://136247477407572",R4="rbxassetid://116317270625202",R5="rbxassetid://76981606484216",R6="rbxassetid://76283644116216",R7="rbxassetid://74209350474756",R8="rbxassetid://103588203898121",R9="rbxassetid://135836072420329",R10="rbxassetid://86024600468054",R11="rbxassetid://107031296442126",R12="rbxassetid://75230890029104",R13="rbxassetid://116654349019588",R14="rbxassetid://114709916067930",R15="rbxassetid://102751253780523",R16="rbxassetid://76981606484216",R17="rbxassetid://90558713990037",R18="rbxassetid://74209350474756",R19="rbxassetid://86445702863986",R20="rbxassetid://135836072420329",R21="rbxassetid://86024600468054",R22="rbxassetid://107031296442126",R23="rbxassetid://75230890029104",R24="rbxassetid://116654349019588",R25="rbxassetid://114709916067930",R26="rbxassetid://102751253780523",R27="rbxassetid://134856971940731",R28="rbxassetid://116237026306662",R29="rbxassetid://138315669647030",R30="rbxassetid://122481119567895",R31="rbxassetid://117764694004018",R32="rbxassetid://98691758097668",R33="rbxassetid://105698607840448",R34="rbxassetid://106657492553478",R35="rbxassetid://75649385533331",R36="rbxassetid://117854426141389",R37="rbxassetid://124506810292173",R38="rbxassetid://93517489317401",R39="rbxassetid://82350221611194",R40="rbxassetid://87304772306747",R41="rbxassetid://125518964340981",R42="rbxassetid://79456339956820"}

local CHS = game:GetService("ChangeHistoryService")
local DW, DH = 1920, 1080
local WHITE = { 255, 255, 255, 0 }

local SCALER = [==[
-- Keeps pixel values proportional to the screen (the layout itself is in scale, inside aspect-locked
-- frames): UIStroke thickness from "BaseThickness" and UIShadow blur / offset / spread from
-- "BaseBlur" / "BaseOffset" / "BaseSpread", all authored at 1920x1080.
-- Roblox draws text at most 100 px tall. A one-line label ("FitLine") whose box is taller than that is
-- drawn at 100 px and enlarged by a "BigText" UIScale, so big titles keep their size on large screens.
-- Also shows a button's StateHovered / StatePressed layers while the pointer is over it / pressing it.
local gui = script.Parent
local DW = gui:GetAttribute("DesignWidth") or 1920
local DH = gui:GetAttribute("DesignHeight") or 1080
local MAX_TEXT = 100

local function factor()
	local s = gui.AbsoluteSize
	if s.X <= 0 or s.Y <= 0 then
		return 1
	end
	return math.min(s.X / DW, s.Y / DH)
end

local function apply(d, f)
	if d:IsA("UIStroke") then
		local base = d:GetAttribute("BaseThickness")
		if base then
			-- a label's BigText UIScale enlarges its outline as well
			local big = d.Parent and d.Parent:FindFirstChild("BigText")
			local k = if big and big:IsA("UIScale") then big.Scale else 1
			d.Thickness = math.max(base * f, if base > 0 then 0.75 else 0) / k
		end
	elseif d:IsA("UIShadow") then
		local blur = d:GetAttribute("BaseBlur")
		if blur then
			d.BlurRadius = UDim.new(0, math.round(blur * f)) -- UDim offsets are whole pixels (truncated)
		end
		local offset = d:GetAttribute("BaseOffset")
		if typeof(offset) == "Vector2" then
			d.Offset = UDim2.fromOffset(math.round(offset.X * f), math.round(offset.Y * f))
		end
		local spread = d:GetAttribute("BaseSpread")
		if spread then
			d.Spread = UDim2.fromOffset(math.round(spread * f), math.round(spread * f))
		end
	end
end

local function fitLine(label)
	local parent = label.Parent
	if parent == nil or not parent:IsA("GuiBase2d") then
		return
	end
	local base = label:GetAttribute("BaseSize")
	if typeof(base) ~= "UDim2" then
		base = label.Size
		label:SetAttribute("BaseSize", base)
	end
	local need = base.Y.Scale * parent.AbsoluteSize.Y + base.Y.Offset -- the box is one line tall
	local scale = label:FindFirstChild("BigText")
	if need <= MAX_TEXT then
		if scale then
			scale:Destroy()
			label.Size = base
		end
		label.TextScaled = true
	else
		local k = need / MAX_TEXT
		if scale == nil then
			scale = Instance.new("UIScale")
			scale.Name = "BigText"
			scale.Parent = label
		end
		scale.Scale = k
		label.Size = UDim2.new(base.X.Scale / k, base.X.Offset / k, base.Y.Scale / k, base.Y.Offset / k)
		label.TextScaled = false
		label.TextSize = MAX_TEXT
	end
	local f = factor()
	for _, child in label:GetChildren() do
		apply(child, f)
	end
end

local lines = {}
local function watchLine(label)
	if lines[label] then
		return
	end
	lines[label] = true
	local parent = label.Parent
	if parent and parent:IsA("GuiBase2d") then
		parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			fitLine(label)
		end)
	end
	fitLine(label)
end

local function applyAll()
	local f = factor()
	for _, d in gui:GetDescendants() do
		apply(d, f)
	end
end

gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyAll)
gui.DescendantAdded:Connect(function(d)
	if d:IsA("TextLabel") and d:GetAttribute("FitLine") then
		watchLine(d)
	end
	apply(d, factor())
end)
applyAll()
for _, d in gui:GetDescendants() do
	if d:IsA("TextLabel") and d:GetAttribute("FitLine") then
		watchLine(d)
	end
end

local function wire(button)
	local hovered = button:FindFirstChild("StateHovered")
	local pressed = button:FindFirstChild("StatePressed")
	if hovered == nil and pressed == nil then
		return
	end
	local function set(h, p)
		if hovered then
			hovered.Visible = h
		end
		if pressed then
			pressed.Visible = p
		end
	end
	button.MouseEnter:Connect(function()
		set(true, false)
	end)
	button.MouseLeave:Connect(function()
		set(false, false)
	end)
	button.MouseButton1Down:Connect(function()
		set(false, true)
	end)
	button.MouseButton1Up:Connect(function()
		set(true, false)
	end)
end
for _, d in gui:GetDescendants() do
	if d:IsA("GuiButton") then
		wire(d)
	end
end
]==]

local folder = game:GetService("StarterGui"):FindFirstChild("UI")
assert(folder, "StarterGui.UI is missing")
if META.Folder then
	folder = folder:FindFirstChild(META.Folder)
	assert(folder, "StarterGui.UI." .. META.Folder .. " is missing")
end
assert(folder:FindFirstChild(META.Screen) == nil, folder:GetFullName() .. "." .. META.Screen .. " already exists")

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

local WEIGHT_WORDS = {
	{ "ExtraLight", Enum.FontWeight.ExtraLight },
	{ "ExtraBold", Enum.FontWeight.ExtraBold },
	{ "SemiBold", Enum.FontWeight.SemiBold },
	{ "Thin", Enum.FontWeight.Thin },
	{ "Light", Enum.FontWeight.Light },
	{ "Medium", Enum.FontWeight.Medium },
	{ "Black", Enum.FontWeight.Heavy },
	{ "Heavy", Enum.FontWeight.Heavy },
	{ "Bold", Enum.FontWeight.Bold },
}
local FONTS = {}
local function fontFor(key)
	if FONTS[key] then
		return FONTS[key]
	end
	local font
	if key == "FredokaOne" then
		font = Font.fromEnum(Enum.Font.FredokaOne)
	else
		local kind, rest = string.match(key, "^(%w+):(.*)$")
		local family = "rbxasset://fonts/families/BuilderSans.json"
		local style = rest or ""
		if kind == "Montserrat" then
			family = "rbxasset://fonts/families/Montserrat.json"
		elseif kind == "Other" then
			style = string.match(style, ":(.*)$") or ""
		end
		local weight = Enum.FontWeight.Regular
		for _, pair in WEIGHT_WORDS do
			if string.find(style, pair[1], 1, true) then
				weight = pair[2]
				break
			end
		end
		local italic = if string.find(style, "Italic", 1, true) then Enum.FontStyle.Italic else Enum.FontStyle.Normal
		font = Font.new(family, weight, italic)
	end
	FONTS[key] = font
	return font
end

local POSITIONS = { O = "Outer", C = "Center", I = "Inner" }
local function strokeOn(inst, s, text)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(s[1], s[2], s[3])
	stroke.Transparency = s[4]
	stroke.Thickness = s[5]
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke:SetAttribute("BaseThickness", s[5])
	if text then
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	else
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		pcall(function()
			stroke.BorderStrokePosition = Enum.BorderStrokePosition[POSITIONS[s[6]] or "Outer"]
		end)
	end
	stroke.Parent = inst
end

local function gradientOn(inst, g)
	local colours, alphas = {}, {}
	for _, k in g.keys do
		local t = math.clamp(k[1], 0, 1)
		table.insert(colours, ColorSequenceKeypoint.new(t, Color3.fromRGB(k[2], k[3], k[4])))
		table.insert(alphas, NumberSequenceKeypoint.new(t, math.clamp(k[5], 0, 1)))
	end
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(colours)
	gradient.Transparency = NumberSequence.new(alphas)
	gradient.Rotation = g.rot
	gradient.Parent = inst
end

-- Figma's spread grows each side, Roblox's Spread is the total growth (half per side). A drop shadow
-- in Figma is cast from the outline too, a UIShadow from the frame alone: add the outer stroke.
-- With several UIShadows the earlier one draws on top, and Figma lists effects bottom to top.
local function shadowsOn(inst, list, stroke)
	local outer = if stroke and stroke[6] == "O" then stroke[5] else 0
	for index, s in list do
		local inset = s[9] == 1
		local spread = math.round(2 * s[4] + (if inset then 0 else 2 * outer))
		local shadow = Instance.new("UIShadow")
		shadow.Offset = UDim2.fromOffset(math.round(s[1]), math.round(s[2]))
		shadow.BlurRadius = UDim.new(0, math.round(s[3]))
		shadow.Spread = UDim2.fromOffset(spread, spread)
		shadow.Color = Color3.fromRGB(s[5], s[6], s[7])
		shadow.Transparency = s[8]
		shadow.Inset = inset
		shadow.ZIndex = index - #list - 1
		shadow:SetAttribute("BaseOffset", Vector2.new(s[1], s[2]))
		shadow:SetAttribute("BaseBlur", s[3])
		shadow:SetAttribute("BaseSpread", spread)
		shadow.Parent = inst
	end
end

-- The screen edge a top-level part follows on other aspect ratios: an edge it touches, else the third
-- its centre is in.
local function edge(lo, size, total)
	if lo <= 1 then
		return 0
	elseif lo + size >= total - 1 then
		return 1
	end
	local c = lo + size / 2
	if c < total / 3 then
		return 0
	elseif c > total * 2 / 3 then
		return 1
	end
	return 0.5
end

local gui = Instance.new("ScreenGui")
gui.Name = META.Screen
gui.Enabled = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets[META.Insets or "DeviceSafeInsets"] -- "None": full-screen art reaches under notches
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.ResetOnSpawn = false
gui:SetAttribute("DesignWidth", DW)
gui:SetAttribute("DesignHeight", DH)
gui:SetAttribute("Figma", META.Figma)

local scaler = Instance.new("LocalScript")
scaler.Name = "Scaler"
scaler.Parent = gui -- (source set once the screen is in the place)

local screen = Instance.new("Frame")
screen.Name = "Screen"
screen.BackgroundTransparency = 1
screen.Size = UDim2.fromScale(1, 1)
if META.Center then
	screen.AnchorPoint = Vector2.new(0.5, 0.5)
	screen.Position = UDim2.fromScale(0.5, 0.5)
end
screen.Parent = gui

local root = screen
if META.Board then
	root = Instance.new("Frame")
	root.Name = "Board"
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromScale(1, 1)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = DW / DH
	aspect.AspectType = Enum.AspectType.FitWithinMaxSize
	aspect.DominantAxis = Enum.DominantAxis.Width
	aspect.Parent = root
	root.Parent = screen
end

local made = { [0] = { inst = root, w = DW, h = DH, top = not META.Board, z = 0, names = {} } }
local counts = {}
local missing = {}

local function place(inst, e, parent, anchor)
	if META.Center then
		anchor = Vector2.new(0.5, 0.5)
	end
	if parent.top and e.k ~= "D" then
		if e.w >= DW - 20 and e.h >= DH - 20 then
			inst.AnchorPoint = Vector2.new(0.5, 0.5)
			inst.Position = UDim2.fromScale(e.cx / DW, e.cy / DH)
			inst.Size = UDim2.fromScale(e.w / DW, e.h / DH)
		else
			local ax, ay = 0.5, 0.5 -- META.Center: centred on its design spot
			if not META.Center then
				ax, ay = edge(e.cx - e.w / 2, e.w, DW), edge(e.cy - e.h / 2, e.h, DH)
			end
			inst.AnchorPoint = Vector2.new(ax, ay)
			inst.Position = UDim2.fromScale((e.cx + (ax - 0.5) * e.w) / DW, (e.cy + (ay - 0.5) * e.h) / DH)
			inst.Size = UDim2.fromScale(e.w / DW, e.h / DH)
			local aspect = Instance.new("UIAspectRatioConstraint")
			aspect.AspectRatio = e.w / math.max(e.h, 0.01)
			aspect.AspectType = Enum.AspectType.FitWithinMaxSize
			aspect.DominantAxis = Enum.DominantAxis.Width
			aspect.Parent = inst
		end
	else
		inst.AnchorPoint = anchor
		inst.Position = UDim2.fromScale((e.cx + (anchor.X - 0.5) * e.w) / parent.w, (e.cy + (anchor.Y - 0.5) * e.h) / parent.h)
		inst.Size = UDim2.fromScale(e.w / parent.w, e.h / parent.h)
	end
	inst.Rotation = e.r or 0
end

local function uniqueName(parent, name)
	local names = parent.names
	local n = (names[name] or 0) + 1
	names[name] = n
	return if n == 1 then name else name .. n
end

local function textLabel(e, parent, shadow, name)
	local label = Instance.new("TextLabel")
	label.Name = name or uniqueName(parent, if shadow then e.n .. "Shadow" else e.n)
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.FontFace = fontFor(e.font or "FredokaOne")
	label.TextScaled = true -- (also wraps; never set TextWrapped = false after it: that turns TextScaled off)
	label.TextXAlignment = if e.ax == "L" then Enum.TextXAlignment.Left elseif e.ax == "R" then Enum.TextXAlignment.Right else Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 100
	cap.Parent = label
	if e.multi ~= 1 then
		label:SetAttribute("FitLine", true) -- one line: the Scaler keeps it at size past 100 px
	end
	if shadow then
		local s = e.tshadow
		local plain = string.gsub(string.gsub(e.t, "<[^>]+>", ""), "&(%a+);", { lt = "<", gt = ">", amp = "&", quot = "\"", apos = "'" })
		label.Text = plain
		label.TextColor3 = Color3.fromRGB(s[3], s[4], s[5])
		label.TextTransparency = s[6]
		if e.tstroke then
			strokeOn(label, { s[3], s[4], s[5], s[6], e.tstroke[5] }, true)
		end
	else
		local color = e.color or WHITE
		label.RichText = e.rich == 1
		label.Text = e.t
		label.TextColor3 = rgb(color)
		label.TextTransparency = color[4]
		if e.grad then
			gradientOn(label, e.grad)
		end
		if e.tstroke then
			strokeOn(label, e.tstroke, true)
		end
	end
	return label
end

for _, e in PLAN do
	local parent = made[e.p] or made[0]
	local inst
	if e.k == "T" then
		local anchor = Vector2.new(if e.ax == "L" then 0 elseif e.ax == "R" then 1 else 0.5, 0.5)
		if META.TextFrames and e.tshadow then
			-- one Frame holding the drop-shadow copy and the text, so they move, scale and rotate together
			inst = Instance.new("Frame")
			inst.Name = uniqueName(parent, e.n)
			inst.BackgroundTransparency = 1
			inst.BorderSizePixel = 0
			place(inst, e, parent, anchor)
			local inner = { inst = inst, w = e.w, h = e.h, z = 0, names = {} }
			local shadow = textLabel(e, inner, true, "Shadow")
			place(shadow, { cx = e.w / 2 + e.tshadow[1], cy = e.h / 2 + e.tshadow[2], w = e.w, h = e.h, r = 0 }, inner, anchor)
			shadow.ZIndex = 1
			shadow.Parent = inst
			local text = textLabel(e, inner, false, "Text")
			place(text, { cx = e.w / 2, cy = e.h / 2, w = e.w, h = e.h, r = 0 }, inner, anchor)
			text.ZIndex = 2
			text.Parent = inst
			counts.TextLabel = (counts.TextLabel or 0) + 2
		else
			if e.tshadow then
				local shadow = textLabel(e, parent, true)
				local copy = table.clone(e)
				copy.cx += e.tshadow[1]
				copy.cy += e.tshadow[2]
				place(shadow, copy, parent, anchor)
				parent.z += 1
				shadow.ZIndex = parent.z
				shadow.Visible = e.v ~= 0
				shadow.Parent = parent.inst
			end
			inst = textLabel(e, parent, false)
			place(inst, e, parent, anchor)
		end
	elseif e.k == "D" then
		inst = Instance.new("ImageLabel")
		inst.Name = uniqueName(parent, e.n)
		inst.AnchorPoint = Vector2.new(0.5, 0.5)
		inst.Position = UDim2.fromScale(0.5, 0.5)
		inst.Size = UDim2.fromScale(2, 2) -- also under notches / outside the safe area
		inst.BackgroundColor3 = Color3.fromRGB(24, 24, 26)
		inst.BackgroundTransparency = 0.3
		inst.BorderSizePixel = 0
		inst.Image = ""
		inst:SetAttribute("Note", "Figma used a blurred screenshot here; add any image, or keep it as a dim layer")
	else
		local class = if e.k == "B" then "ImageButton" elseif e.img or e.k == "L" then "ImageLabel" elseif e.op then "CanvasGroup" else "Frame"
		inst = Instance.new(class)
		inst.Name = uniqueName(parent, e.n)
		inst.BorderSizePixel = 0
		if e.bg then
			inst.BackgroundColor3 = rgb(e.bg)
			inst.BackgroundTransparency = e.bg[4]
		elseif e.grad then
			inst.BackgroundColor3 = Color3.new(1, 1, 1) -- the UIGradient colours it
			inst.BackgroundTransparency = 0
		else
			inst.BackgroundTransparency = 1
		end
		if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
			inst.ScaleType = Enum.ScaleType.Stretch
			if e.img then
				local asset = ASSETS[e.img]
				if asset then
					inst.Image = asset
				else
					table.insert(missing, e.img)
				end
			end
			inst.ImageTransparency = e.imgT or 0
			if e.tint then
				inst.ImageColor3 = rgb(e.tint) -- a white picture: recolour it here
			end
		end
		if inst:IsA("ImageButton") then
			inst.AutoButtonColor = false
		end
		if class == "CanvasGroup" then
			inst.GroupTransparency = 1 - e.op
		end
		if e.grad then
			gradientOn(inst, e.grad)
		end
		if e.corner then
			local corner = Instance.new("UICorner")
			corner.CornerRadius = if e.corner < 0 then UDim.new(0.5, 0) else UDim.new(math.min(e.corner / math.max(math.min(e.w, e.h), 0.01), 0.5), 0)
			corner.Parent = inst
		end
		if e.stroke then
			strokeOn(inst, e.stroke, false)
		end
		if e.shadows then
			shadowsOn(inst, e.shadows, e.stroke)
		end
		if e.clip == 1 and (e.r or 0) == 0 then -- (Roblox doesn't clip inside rotated frames)
			inst.ClipsDescendants = true
		end
		place(inst, e, parent, Vector2.new(0.5, 0.5))
	end
	if e.k == "D" then
		inst.ZIndex = 0
	else
		parent.z += 1
		inst.ZIndex = parent.z
	end
	inst.Visible = e.v ~= 0
	inst.Parent = if e.k == "D" then screen else parent.inst
	made[e.i] = { inst = inst, w = e.w, h = e.h, z = 0, names = {} }
	counts[inst.ClassName] = (counts[inst.ClassName] or 0) + 1
end

-- everything above only built unparented instances; the undo step covers adding the screen
-- (pcall: a recording left open by an error blocks every later recording in the plugin until Studio restarts)
local rec = CHS:TryBeginRecording("Import " .. META.Figma)
local placed, placeError = pcall(function()
	gui.Parent = folder
	game:GetService("ScriptEditorService"):UpdateSourceAsync(scaler, function()
		return SCALER
	end)
end)
if rec then
	CHS:FinishRecording(rec, if placed then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not placed then
	gui:Destroy()
	error("build not placed: " .. tostring(placeError))
end

local summary = {}
for class, n in counts do
	table.insert(summary, class .. "=" .. n)
end
table.sort(summary)
local anchors = ""
if META.Center then -- every GuiObject must be anchored at its centre
	local off = {}
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
			table.insert(off, d:GetFullName())
		end
	end
	anchors = " | anchors not 0.5,0.5: " .. #off .. (if #off > 0 then " (" .. table.concat(off, ", ", 1, math.min(#off, 5)) .. ")" else "")
end
return gui:GetFullName() .. " built: " .. table.concat(summary, ", ") .. anchors .. (if #missing > 0 then " | MISSING ASSETS: " .. table.concat(missing, ",") else "")
