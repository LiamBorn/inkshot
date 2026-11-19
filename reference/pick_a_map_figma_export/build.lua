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
local META = {Screen="MapVotingScreen_PickAMap",Folder="Drafts",Center=true,Board=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="2246:3225 Pick A Map (NewInkShot, ★ picks + Luckiest Guy, 2026-11-17)"}
local PLAN = {
{i=1,p=0,k="F",n="Header",cx=962.9,cy=327,w=622.1,h=120},
{i=2,p=1,k="T",n="Title",cx=309.4,cy=43.8,w=472.5,h=87.6,font="LuckiestGuy",ts=87.6,ax="L",t="PICK A MAP",tstroke={12,48,91,0,4.2},tshadow={3,6,8,36,72,0.1}},
{i=3,p=1,k="T",n="Next",v=0,cx=303,cy=43.8,w=245.7,h=87.6,font="LuckiestGuy",ts=87.6,ax="L",t="NEXT!",tstroke={12,48,91,0,4.2},tshadow={3,6,8,36,72,0.1}},
{i=4,p=1,k="L",n="Underline",tint={232,244,255},img="R1",cx=311.5,cy=94.4,w=625,h=25},
{i=5,p=1,k="F",n="Timer",cx=311,cy=93.9,w=622.1,h=22.1},
{i=6,p=5,k="L",n="Fill",tint={255,255,255},img="R2",cx=311.5,cy=11.5,w=625,h=25},
{i=7,p=5,k="F",n="Shine",v=0,cx=411,cy=11,w=120,h=52.1,grad={rot=0,keys={{0,255,255,255,1},{0.5,255,255,255,0},{1,255,255,255,1}}}},
{i=8,p=0,k="F",n="Cards",cx=957.3,cy=518,w=1322.7,h=319.8},
{i=9,p=8,k="F",n="Card1",cx=203.2,cy=159.9,w=406.3,h=319.8},
{i=10,p=9,k="L",n="Plate",tint={0,5,26},img="R3",cx=206.5,cy=180.4,w=403,h=282},
{i=11,p=9,k="L",n="Inner",img="R4",cx=206.4,cy=185.4,w=418,h=297},
{i=12,p=9,k="F",n="Photo",cx=206.2,cy=180.1,w=385.1,h=264.2},
{i=13,p=12,k="L",n="Picture",cx=192.5,cy=132.1,w=385.1,h=264.2,fill="4c4a8b10:FILL",img="R5"},
{i=14,p=9,k="L",n="Shade",img="R6",cx=206.6,cy=180.5,w=388,h=267},
{i=15,p=9,k="L",n="Checker",img="R7",cx=206.6,cy=180.5,w=388,h=267},
{i=16,p=9,k="L",n="Halftone",img="R8",cx=206.2,cy=180.3,w=394,h=274},
{i=17,p=9,k="T",n="MapName",cx=207.61,cy=288.8,w=352,h=39.2,font="LuckiestGuy",ts=39.2,ax="L",t="TIDEWATER PLAZA",tshadow={2,3,0,0,0,0.45}},
{i=18,p=9,k="F",n="ModeTag",cx=59,cy=72.4,w=74,h=36},
{i=19,p=18,k="F",n="Pill",cx=37,cy=18,w=74,h=36,bg={0,5,26,0.14},stroke={255,255,255,0.78,2,"I"},corner=8},
{i=20,p=18,k="T",n="Label",cx=37,cy=21.9,w=70,h=24,font="LuckiestGuy",ts=24,t="CTF"},
{i=21,p=9,k="F",n="Voter1",cx=56.5,cy=144.4,w=77,h=77},
{i=22,p=21,k="L",n="Splat",cx=38.5,cy=38.5,w=77,h=77,fill="c0c1118a:FILL",img="R9"},
{i=23,p=21,k="L",n="Head",cx=40.2,cy=35.8,w=44,h=44,corner=22,fill="3defc764:FILL",img="R10"},
{i=24,p=9,k="F",n="Voter2",cx=174.5,cy=136.4,w=85.1,h=85.1,r=-3},
{i=25,p=24,k="L",n="Splat",cx=42.5,cy=42.5,w=77,h=77,fill="c0c1118a:FILL",img="R11"},
{i=26,p=24,k="L",n="Head",cx=44.2,cy=39.8,w=44,h=44,corner=22,fill="3defc764:FILL",img="R12"},
{i=27,p=9,k="F",n="Voter3",cx=230.3,cy=87.2,w=93,h=93,r=6},
{i=28,p=27,k="L",n="Splat",cx=46.5,cy=46.5,w=77,h=77,fill="c0c1118a:FILL",img="R13"},
{i=29,p=27,k="L",n="Head",cx=48.2,cy=43.8,w=44,h=44,corner=22,fill="3defc764:FILL",img="R14"},
{i=30,p=9,k="T",n="Replay",cx=66.1,cy=20.1,w=130.1,h=32.8,r=-4,font="LuckiestGuy",ts=32.8,ax="L",color={255,210,63,0},t="REPLAY!",tstroke={42,26,0,0,3.5},tshadow={0,4,42,26,0,0.45}},
{i=31,p=8,k="F",n="Card2",cx=647.1,cy=180.1,w=400.3,h=279.4},
{i=32,p=31,k="L",n="Plate",tint={0,5,26},img="R15",cx=200.5,cy=140,w=403,h=282},
{i=33,p=31,k="L",n="Inner",img="R16",cx=200.4,cy=145,w=418,h=297},
{i=34,p=31,k="F",n="Photo",cx=200.2,cy=139.7,w=385.1,h=264.2},
{i=35,p=34,k="L",n="Picture",cx=192.5,cy=132.1,w=385.1,h=264.2,fill="9044c259:FILL",img="R17"},
{i=36,p=31,k="L",n="Shade",img="R18",cx=200.6,cy=140.1,w=388,h=267},
{i=37,p=31,k="L",n="Checker",img="R19",cx=200.6,cy=140.1,w=388,h=267},
{i=38,p=31,k="L",n="Halftone",img="R20",cx=200.2,cy=139.9,w=394,h=274},
{i=39,p=31,k="T",n="MapName",cx=197.51,cy=248.1,w=352,h=39.2,font="LuckiestGuy",ts=39.2,ax="L",t="TESTING MAP",tshadow={2,3,0,0,0,0.45}},
{i=40,p=31,k="F",n="ModeTag",cx=53,cy=32,w=74,h=36},
{i=41,p=40,k="F",n="Pill",cx=37,cy=18,w=74,h=36,bg={0,5,26,0.14},stroke={255,255,255,0.78,2,"I"},corner=8},
{i=42,p=40,k="T",n="Label",cx=37,cy=21.7,w=70,h=24,font="LuckiestGuy",ts=24,t="TDM"},
{i=43,p=31,k="F",n="Voter1",cx=71.6,cy=136,w=77,h=77},
{i=44,p=43,k="L",n="Splat",cx=38.5,cy=38.5,w=77,h=77,fill="c0c1118a:FILL",img="R21"},
{i=45,p=43,k="L",n="Head",cx=40.2,cy=35.8,w=44,h=44,corner=22,fill="3defc764:FILL",img="R22"},
{i=46,p=31,k="F",n="Voter2",cx=189.6,cy=128,w=85.1,h=85.1,r=-3},
{i=47,p=46,k="L",n="Splat",cx=42.5,cy=42.5,w=77,h=77,fill="c0c1118a:FILL",img="R23"},
{i=48,p=46,k="L",n="Head",cx=44.2,cy=39.8,w=44,h=44,corner=22,fill="3defc764:FILL",img="R24"},
{i=49,p=31,k="F",n="Voter3",cx=245.4,cy=78.8,w=93,h=93,r=6},
{i=50,p=49,k="L",n="Splat",cx=46.5,cy=46.5,w=77,h=77,fill="c0c1118a:FILL",img="R25"},
{i=51,p=49,k="L",n="Head",cx=48.2,cy=43.8,w=44,h=44,corner=22,fill="3defc764:FILL",img="R26"},
{i=52,p=8,k="F",n="Card3",cx=1105.3,cy=159.6,w=434.9,h=305.3},
{i=53,p=52,k="L",n="Glow",v=0,imgT=0.45,img="R27",cx=217.5,cy=153,w=517,h=388},
{i=54,p=52,k="L",n="Plate",img="R28",cx=217.3,cy=153,w=452,h=323},
{i=55,p=52,k="L",n="Inner",img="R29",cx=217.9,cy=158.3,w=452,h=322},
{i=56,p=52,k="F",n="Photo",cx=217.6,cy=153.2,w=420.3,h=290.3},
{i=57,p=56,k="L",n="Picture",cx=210.2,cy=145.1,w=420.3,h=290.3,fill="f11c9801:FILL",img="R30"},
{i=58,p=52,k="L",n="Shade",img="R31",cx=217.9,cy=153.5,w=423,h=293},
{i=59,p=52,k="L",n="Checker",img="R32",cx=216.1,cy=153.5,w=423,h=292},
{i=60,p=52,k="T",n="MapName",cx=219.07,cy=275.8,w=382.7,h=42.6,font="LuckiestGuy",ts=42.6,ax="L",t="TIDEWATER PLAZA",tshadow={2,3,0,0,0,0.45}},
{i=61,p=52,k="F",n="ModeTag",cx=57.5,cy=62.2,w=88.2,h=55.3,r=-5.8},
{i=62,p=61,k="F",n="Pill",cx=44.1,cy=27.7,w=80.3,h=39.1,bg={0,5,26,0.14},stroke={255,255,255,0.78,2.17,"I"},corner=8.68},
{i=63,p=61,k="T",n="Label",cx=44.1,cy=33.2,w=70,h=26,font="LuckiestGuy",ts=26,t="FFA"},
{i=64,p=52,k="F",n="VoterYou",cx=123.7,cy=122.5,w=88.6,h=88.6},
{i=65,p=64,k="L",n="Splat",cx=44.3,cy=44.3,w=88.6,h=88.6,fill="c0c1118a:FILL",img="R33"},
{i=66,p=64,k="L",n="Head",cx=46.2,cy=41.1,w=50.6,h=50.6,corner=25.3,fill="3defc764:FILL",img="R34"},
{i=67,p=64,k="F",n="Ring",cx=46.2,cy=41.1,w=50.6,h=50.6,stroke={255,255,255,0,3.45,"O"},corner=-1},
{i=68,p=52,k="F",n="Voter2",cx=241.7,cy=114.5,w=85.1,h=85.1,r=-3},
{i=69,p=68,k="L",n="Splat",cx=42.5,cy=42.5,w=77,h=77,fill="c0c1118a:FILL",img="R35"},
{i=70,p=68,k="L",n="Head",cx=44.2,cy=39.8,w=44,h=44,corner=22,fill="3defc764:FILL",img="R36"},
{i=71,p=52,k="F",n="Voter3",cx=297.5,cy=65.3,w=93,h=93,r=6},
{i=72,p=71,k="L",n="Splat",cx=46.5,cy=46.5,w=77,h=77,fill="c0c1118a:FILL",img="R37"},
{i=73,p=71,k="L",n="Head",cx=48.2,cy=43.8,w=44,h=44,corner=22,fill="3defc764:FILL",img="R38"},
{i=74,p=0,k="F",n="PadHints",v=0,cx=959.4,cy=731,w=320,h=38},
{i=75,p=74,k="F",n="Vote",cx=56,cy=19,w=112.1,h=38},
{i=76,p=75,k="F",n="Glyph",cx=19,cy=19,w=38,h=38,bg={47,178,76,0},corner=19,shadows={{0,3,0,0,0,0,0,0.55,0}}},
{i=77,p=75,k="T",n="Key",cx=21.4,cy=24,w=18.8,h=22,font="LuckiestGuy",ts=22,ax="L",t="A"},
{i=78,p=75,k="T",n="Label",cx=84.5,cy=22.2,w=70.8,h=28,font="LuckiestGuy",ts=28,ax="L",t="VOTE",tshadow={0,2,0,0,0,0.5}},
{i=79,p=74,k="F",n="Choose",cx=235.9,cy=19,w=168.2,h=38},
{i=80,p=79,k="F",n="Glyph",cx=31,cy=19,w=62,h=38,bg={122,127,140,0},corner=19,shadows={{0,3,0,0,0,0,0,0.55,0}}},
{i=81,p=79,k="T",n="Arrows",cx=34.1,cy=19.2,w=42.2,h=18.5,ts=18.5,ax="L",t="◀ ▶"},
{i=82,p=79,k="T",n="Label",cx=125.1,cy=22.4,w=105.8,h=28,font="LuckiestGuy",ts=28,ax="L",t="CHOOSE",tshadow={0,2,0,0,0,0.5}}
}
local ASSETS = {R1="rbxassetid://85566957341871",R2="rbxassetid://101021030232415",R3="rbxassetid://122080963213856",R4="rbxassetid://93878495778640",R5="rbxassetid://108337289662090",R6="rbxassetid://118632626736382",R7="rbxassetid://78079219974895",R8="rbxassetid://120170270444878",R9="rbxassetid://104354803303416",R10="rbxassetid://132848446092332",R11="rbxassetid://104354803303416",R12="rbxassetid://132848446092332",R13="rbxassetid://104354803303416",R14="rbxassetid://132848446092332",R15="rbxassetid://122080963213856",R16="rbxassetid://93878495778640",R17="rbxassetid://78558512893463",R18="rbxassetid://118632626736382",R19="rbxassetid://78079219974895",R20="rbxassetid://120170270444878",R21="rbxassetid://104354803303416",R22="rbxassetid://132848446092332",R23="rbxassetid://104354803303416",R24="rbxassetid://132848446092332",R25="rbxassetid://104354803303416",R26="rbxassetid://132848446092332",R27="rbxassetid://88194385459130",R28="rbxassetid://81915987476956",R29="rbxassetid://137595703296971",R30="rbxassetid://95315904924461",R31="rbxassetid://111275165134302",R32="rbxassetid://90069874869297",R33="rbxassetid://104354803303416",R34="rbxassetid://132848446092332",R35="rbxassetid://104354803303416",R36="rbxassetid://132848446092332",R37="rbxassetid://104354803303416",R38="rbxassetid://132848446092332"}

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
	elseif key == "LuckiestGuy" then
		font = Font.fromEnum(Enum.Font.LuckiestGuy) -- same file as Figma's Luckiest Guy (TextSize = Figma size)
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
