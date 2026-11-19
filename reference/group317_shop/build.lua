--!nocheck
--[[
	Figma "Splatoon UI" › Gameplay HUD › "Group 317" (node 256:146, 1920×1080), the weapon shop
	→ WIP place: StarterGui.UI.WeaponShopScreen
	(build.lua is generated from build_template.lua by gen_build.py; edit those, not build.lua)

	Every Figma layer is its own Roblox object, so all of it can be edited at any time:
	  Screen.Backdrop        ImageLabel: a dark dim over the game (in Figma a mock-up screenshot). Its
	                         Image is empty: drop any picture in.
	  Screen.Tabs            PistolsBtn / AutomaticsBtn / ShotgunsBtn / MiscBtn: ImageButtons with a
	                         Drip picture, a Face frame (Shine, Title, Outline) and Hover / Pressed layers
	  Screen.NetWorthPanel   Drip1-3 + Trim pictures and the Panel frame: Splatter, Shine,
	                         OwnedHeader / ForSaleHeader / PremiumHeader, Slot1-9 (row by row; attribute
	                         "Group" = Owned / ForSale / Premium; each with an "Icon" ImageLabel for the
	                         weapon picture and a "?" Title on the locked ones), CollectTitle,
	                         CollectCounter and the Bar with its Fill
	  Screen.WeaponCard      Drip1-3 + Trim pictures and the Panel: Title, KillsChip, Stat1-6 (Label +
	                         Counter), Chart (Shot1-10: Bar, Gloss, Counter; Caption) and EquipBtn
	  Screen.Buttons         FavoriteBtn / ContractsBtn / CharmsBtn / SkinsBtn / KillFxBtn: Splat and
	                         Icon pictures, the Pill with its Title, Hover / Pressed pictures
	  Screen.CloseBtn        the layered close button (Drip, Face, Icon, Hover, Pressed)

	Texts: each is a frame holding a "Text" TextLabel and its drop-shadow copy "Shadow" (the Scaler
	keeps the Shadow's words the same as the Text's in game; in Studio edit both). TextScaled: to
	change a size, change the frame's height. Fonts: Figma Fredoka Bold → FredokaOne at 1.155 × the
	Figma size; Montserrat Black Italic → Montserrat Heavy Italic. The Figma size is the
	"FigmaFontSize" attribute.

	Scaling (mobile, console, PC): everything is in scale units of the 1920×1080 design; each section
	keeps its shape (UIAspectRatioConstraint, FitWithinMaxSize) and sits on its screen edge; corners are
	UICorner scale radii. The Scaler LocalScript sizes the pixel-based parts to the screen: outlines
	(UIStroke "BaseThickness") and shadows (UIShadow "BaseBlur" / "BaseOffset" / "BaseSpread"), and shows
	button Hover / Pressed layers (mouse, touch, gamepad selection). DX / DY / DW / DH attributes are
	each object's rect in design px.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ScriptEditorService = game:GetService("ScriptEditorService")
local StarterGui = game:GetService("StarterGui")

local DW, DH = 1920, 1080
local IMAGES = {
	Automatics_Drip = "rbxassetid://93615574836068",
	CharmsHover = "rbxassetid://103490282480894",
	CharmsIcon = "rbxassetid://99864681543850",
	CharmsPressed = "rbxassetid://97357496629636",
	CharmsSplat = "rbxassetid://78786501317069",
	CloseDrip = "rbxassetid://118685870774429",
	CloseFace = "rbxassetid://133392463993120",
	CloseHover = "rbxassetid://90960534573788",
	CloseIcon = "rbxassetid://123233248501590",
	ClosePressed = "rbxassetid://135836666309972",
	ContractsHover = "rbxassetid://81955276886938",
	ContractsIcon = "rbxassetid://137943160366699",
	ContractsPressed = "rbxassetid://81195936468993",
	ContractsSplat = "rbxassetid://121465882230292",
	Equip_Drip = "rbxassetid://125989493586184",
	FavoriteHover = "rbxassetid://118570579805449",
	FavoriteIcon = "rbxassetid://112529595885948",
	FavoritePressed = "rbxassetid://91350276230621",
	FavoriteSplat = "rbxassetid://82438574386562",
	Halftone = "rbxassetid://100229201725480",
	IconA = "rbxassetid://80960627680315",
	IconB = "rbxassetid://88678310758846",
	KillFxHover = "rbxassetid://133081162559795",
	KillFxIcon = "rbxassetid://121498880649976",
	KillFxPressed = "rbxassetid://76858327734368",
	KillFxSplat = "rbxassetid://99851917415384",
	Misc_Drip = "rbxassetid://86539959983475",
	NW_Drip1 = "rbxassetid://117092940525113",
	NW_Drip2 = "rbxassetid://115205867122612",
	NW_Drip3 = "rbxassetid://115056523538003",
	NW_Splatter = "rbxassetid://114765534858900",
	NW_Trim = "rbxassetid://121360759700992",
	Pistols_Drip = "rbxassetid://101858831842853",
	Shine = "rbxassetid://98182048205516",
	Shotguns_Drip = "rbxassetid://117198730339910",
	Shotguns_Splatter = "rbxassetid://83214071803789",
	SkinsHover = "rbxassetid://137041398710163",
	SkinsIcon = "rbxassetid://109051010189903",
	SkinsPressed = "rbxassetid://87389862472136",
	SkinsSplat = "rbxassetid://136532073997608",
	WC_Drip1 = "rbxassetid://81640965133572",
	WC_Drip2 = "rbxassetid://120042655633157",
	WC_Drip3 = "rbxassetid://109942276926312",
	WC_Splatter = "rbxassetid://109391939231987",
	WC_Trim = "rbxassetid://121550255547456",
}

--[[
	The screen, one element per Figma layer. Rects r = { x, y, w, h } are design px from the parent's
	top-left. c: F Frame, B ImageButton, I ImageLabel, T text, D backdrop. a = section anchor (pinned to
	that screen edge). bg = { r, g, b, alpha }; gr = vertical gradient stops { position, r, g, b, alpha };
	st = outline { r, g, b, alpha, px, O/I/C }; cr = corner px; sh = shadows { r, g, b, alpha, x, y, blur,
	spread }; img / it = picture / its transparency; texts: tx words, f font (F Fredoka / M Montserrat),
	fz Figma size, ax alignment, tc colour, op opacity, ts outline, tsh shadow { r, g, b, alpha, x, y }.
]]
local SCREEN = {
	{n = "Backdrop", c = "D", r = {0, 0, 1920, 1080}, z = 0},
	{n = "NetWorthPanel", c = "F", r = {22, 146, 325.3, 787.5}, z = 1, a = {0, 0.5}, k = {
		{n = "Drip1", c = "I", r = {30.6, 702.8, 73.6, 72.8}, z = 1, img = "NW_Drip1"},
		{n = "Drip2", c = "I", r = {76.2, 702.8, 65.1, 65.1}, z = 2, img = "NW_Drip2"},
		{n = "Drip3", c = "I", r = {230.8, 702.8, 66.8, 67.6}, z = 3, img = "NW_Drip3"},
		{n = "Trim", c = "I", r = {-24, -18.8, 377.5, 799.5}, z = 4, img = "NW_Trim"},
		{n = "Panel", c = "F", r = {25.7, 25.7, 273.9, 696.8}, z = 5, gr = {{0, 55, 54, 66, 0.96}, {1, 29, 27, 41, 0.96}}, st = {10, 7, 18, 1, 3.424, "O"}, cr = 24, sh = {{0, 0, 0, 0.6, 0, 6.8, 0, 0}}, k = {
			{n = "Splatter", c = "I", r = {0, 0, 274, 697}, z = 1, img = "NW_Splatter", it = 0.95, cr = 24},
			{n = "Shine", c = "I", r = {0, 0, 274, 697}, z = 2, img = "Shine", it = 0.95, cr = 24},
			{n = "CollectTitle", c = "T", r = {-20.4, 569.314, 315.6, 18.773}, z = 3, tx = "WEAPONS COLLECTED", f = "M", fz = 15.4, ax = "C", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 1.712}, tsh = {10, 7, 18, 1, 0, 0.9}},
			{n = "CollectCounter", c = "T", r = {30.8, 594.922, 211.6, 45.956}, z = 4, tx = "2 / 319", f = "M", fz = 37.7, ax = "C", tc = {251, 246, 246, 1}, ts = {10, 7, 18, 1, 4.194}, tsh = {10, 7, 18, 1, 0, 2.6}},
			{n = "Bar", c = "F", r = {17.1, 663.4, 239.7, 18.8}, z = 5, gr = {{0, 13, 10, 24, 1}, {1, 27, 22, 49, 1}}, st = {10, 7, 18, 1, 1.712, "O"}, cr = 9.4, k = {
				{n = "Fill", c = "F", r = {0, 0, 18.8, 19}, z = 1, gr = {{0, 255, 232, 119, 1}, {0.45, 255, 210, 58, 1}, {1, 240, 165, 22, 1}}, cr = 9.4, k = {}},
			}},
			{n = "Outline", c = "F", r = {1.7, 1.7, 270.6, 693.6}, z = 6, st = {236, 236, 236, 0.5, 1.712, "O"}, cr = 22.3, k = {}},
			{n = "Slot7", c = "F", r = {18.3, 291.3, 71.9, 71.9}, z = 7, gr = {{0, 11, 8, 22, 1}, {1, 25, 20, 48, 1}}, st = {10, 7, 18, 1, 2.14, "O"}, cr = 13.7, sh = {{0, 0, 0, 0.5, 0, 2.6, 0, 0}}, at = {Group = "Premium"}, k = {
				{n = "Halftone", c = "I", r = {0, 0, 71.9, 71.9}, z = 1, img = "Halftone", it = 0.94, cr = 13.7},
				{n = "Icon", c = "I", r = {7.7, 7.7, 56.5, 56.5}, z = 2, img = nil, fit = true},
				{n = "Title", c = "T", r = {16, 18.564, 38.8, 35.473}, z = 3, tx = "?", f = "M", fz = 29.1, ax = "C", tc = {182, 174, 214, 1}, op = 0.55, ts = {10, 7, 18, 1, 3.253}, tsh = {10, 7, 18, 1, 0, 1.7}},
				{n = "Outline", c = "F", r = {1.3, 1.3, 69.4, 69.4}, z = 4, st = {255, 255, 255, 0.08, 1.284, "O"}, cr = 12.4, k = {}},
			}},
			{n = "Slot8", c = "F", r = {101.3, 291.3, 71.9, 71.9}, z = 8, gr = {{0, 11, 8, 22, 1}, {1, 25, 20, 48, 1}}, st = {10, 7, 18, 1, 2.14, "O"}, cr = 13.7, sh = {{0, 0, 0, 0.5, 0, 2.6, 0, 0}}, at = {Group = "Premium"}, k = {
				{n = "Halftone", c = "I", r = {0, 0, 71.9, 71.9}, z = 1, img = "Halftone", it = 0.94, cr = 13.7},
				{n = "Icon", c = "I", r = {7.7, 7.7, 56.5, 56.5}, z = 2, img = nil, fit = true},
				{n = "Title", c = "T", r = {16, 18.564, 38.8, 35.473}, z = 3, tx = "?", f = "M", fz = 29.1, ax = "C", tc = {182, 174, 214, 1}, op = 0.55, ts = {10, 7, 18, 1, 3.253}, tsh = {10, 7, 18, 1, 0, 1.7}},
				{n = "Outline", c = "F", r = {1.3, 1.3, 69.4, 69.4}, z = 4, st = {255, 255, 255, 0.08, 1.284, "O"}, cr = 12.4, k = {}},
			}},
			{n = "Slot9", c = "F", r = {183.3, 291.3, 71.9, 71.9}, z = 9, gr = {{0, 11, 8, 22, 1}, {1, 25, 20, 48, 1}}, st = {10, 7, 18, 1, 2.14, "O"}, cr = 13.7, sh = {{0, 0, 0, 0.5, 0, 2.6, 0, 0}}, at = {Group = "Premium"}, k = {
				{n = "Halftone", c = "I", r = {0, 0, 71.9, 71.9}, z = 1, img = "Halftone", it = 0.94, cr = 13.7},
				{n = "Icon", c = "I", r = {7.7, 7.7, 56.5, 56.5}, z = 2, img = nil, fit = true},
				{n = "Title", c = "T", r = {16, 18.564, 38.8, 35.473}, z = 3, tx = "?", f = "M", fz = 29.1, ax = "C", tc = {182, 174, 214, 1}, op = 0.55, ts = {10, 7, 18, 1, 3.253}, tsh = {10, 7, 18, 1, 0, 1.7}},
				{n = "Outline", c = "F", r = {1.3, 1.3, 69.4, 69.4}, z = 4, st = {255, 255, 255, 0.08, 1.284, "O"}, cr = 12.4, k = {}},
			}},
			{n = "Slot6", c = "F", r = {183.3, 177.3, 71.9, 71.9}, z = 10, gr = {{0, 11, 8, 22, 1}, {1, 25, 20, 48, 1}}, st = {10, 7, 18, 1, 2.14, "O"}, cr = 13.7, sh = {{0, 0, 0, 0.5, 0, 2.6, 0, 0}}, at = {Group = "ForSale"}, k = {
				{n = "Halftone", c = "I", r = {0, 0, 71.9, 71.9}, z = 1, img = "Halftone", it = 0.94, cr = 13.7},
				{n = "Icon", c = "I", r = {7.7, 7.7, 56.5, 56.5}, z = 2, img = nil, fit = true},
				{n = "Title", c = "T", r = {16, 18.564, 38.8, 35.473}, z = 3, tx = "?", f = "M", fz = 29.1, ax = "C", tc = {182, 174, 214, 1}, op = 0.55, ts = {10, 7, 18, 1, 3.253}, tsh = {10, 7, 18, 1, 0, 1.7}},
				{n = "Outline", c = "F", r = {1.3, 1.3, 69.4, 69.4}, z = 4, st = {255, 255, 255, 0.08, 1.284, "O"}, cr = 12.4, k = {}},
			}},
			{n = "Slot5", c = "F", r = {101.3, 177.3, 71.9, 71.9}, z = 11, gr = {{0, 11, 8, 22, 1}, {1, 25, 20, 48, 1}}, st = {10, 7, 18, 1, 2.14, "O"}, cr = 13.7, sh = {{0, 0, 0, 0.5, 0, 2.6, 0, 0}}, at = {Group = "ForSale"}, k = {
				{n = "Halftone", c = "I", r = {0, 0, 71.9, 71.9}, z = 1, img = "Halftone", it = 0.94, cr = 13.7},
				{n = "Icon", c = "I", r = {7.7, 7.7, 56.5, 56.5}, z = 2, img = nil, fit = true},
				{n = "Title", c = "T", r = {16, 18.564, 38.8, 35.473}, z = 3, tx = "?", f = "M", fz = 29.1, ax = "C", tc = {182, 174, 214, 1}, op = 0.55, ts = {10, 7, 18, 1, 3.253}, tsh = {10, 7, 18, 1, 0, 1.7}},
				{n = "Outline", c = "F", r = {1.3, 1.3, 69.4, 69.4}, z = 4, st = {255, 255, 255, 0.08, 1.284, "O"}, cr = 12.4, k = {}},
			}},
			{n = "Slot4", c = "F", r = {19.3, 176.3, 71.9, 71.9}, z = 12, gr = {{0, 11, 8, 22, 1}, {1, 25, 20, 48, 1}}, st = {10, 7, 18, 1, 2.14, "O"}, cr = 13.7, sh = {{0, 0, 0, 0.5, 0, 2.6, 0, 0}}, at = {Group = "ForSale"}, k = {
				{n = "Halftone", c = "I", r = {0, 0, 71.9, 71.9}, z = 1, img = "Halftone", it = 0.94, cr = 13.7},
				{n = "Icon", c = "I", r = {7.7, 7.7, 56.5, 56.5}, z = 2, img = nil, fit = true},
				{n = "Title", c = "T", r = {16, 18.564, 38.8, 35.473}, z = 3, tx = "?", f = "M", fz = 29.1, ax = "C", tc = {182, 174, 214, 1}, op = 0.55, ts = {10, 7, 18, 1, 3.253}, tsh = {10, 7, 18, 1, 0, 1.7}},
				{n = "Outline", c = "F", r = {1.3, 1.3, 69.4, 69.4}, z = 4, st = {255, 255, 255, 0.08, 1.284, "O"}, cr = 12.4, k = {}},
			}},
			{n = "Slot3", c = "F", r = {183.3, 62.3, 71.9, 71.9}, z = 13, gr = {{0, 11, 8, 22, 1}, {1, 25, 20, 48, 1}}, st = {10, 7, 18, 1, 2.14, "O"}, cr = 13.7, sh = {{0, 0, 0, 0.5, 0, 2.6, 0, 0}}, at = {Group = "Owned"}, k = {
				{n = "Halftone", c = "I", r = {0, 0, 71.9, 71.9}, z = 1, img = "Halftone", it = 0.94, cr = 13.7},
				{n = "Icon", c = "I", r = {7.7, 7.7, 56.5, 56.5}, z = 2, img = "IconA", fit = true},
				{n = "Outline", c = "F", r = {1.7, 1.7, 68.6, 68.6}, z = 3, st = {255, 255, 255, 0.85, 1.712, "O"}, cr = 12, k = {}},
			}},
			{n = "Slot1", c = "F", r = {19.3, 62.3, 71.9, 71.9}, z = 14, gr = {{0, 11, 8, 22, 1}, {1, 25, 20, 48, 1}}, st = {10, 7, 18, 1, 2.14, "O"}, cr = 13.7, sh = {{0, 0, 0, 0.5, 0, 2.6, 0, 0}}, at = {Group = "Owned"}, k = {
				{n = "Halftone", c = "I", r = {0, 0, 71.9, 71.9}, z = 1, img = "Halftone", it = 0.94, cr = 13.7},
				{n = "Icon", c = "I", r = {7.7, 7.7, 56.5, 56.5}, z = 2, img = "IconB", fit = true},
				{n = "Outline", c = "F", r = {1.7, 1.7, 68.6, 68.6}, z = 3, st = {255, 255, 255, 0.85, 1.712, "O"}, cr = 12, k = {}},
			}},
			{n = "Slot2", c = "F", r = {101.2, 62.3, 71.9, 71.9}, z = 15, gr = {{0, 11, 8, 22, 1}, {1, 25, 20, 48, 1}}, st = {10, 7, 18, 1, 2.14, "O"}, cr = 13.7, sh = {{0, 0, 0, 0.5, 0, 2.6, 0, 0}}, at = {Group = "Owned"}, k = {
				{n = "Halftone", c = "I", r = {0, 0, 71.9, 71.9}, z = 1, img = "Halftone", it = 0.94, cr = 13.7},
				{n = "Icon", c = "I", r = {7.7, 7.7, 56.5, 56.5}, z = 2, img = "IconA", fit = true},
				{n = "Outline", c = "F", r = {1.7, 1.7, 68.6, 68.6}, z = 3, st = {255, 255, 255, 0.85, 1.712, "O"}, cr = 12, k = {}},
			}},
			{n = "OwnedHeader", c = "F", r = {6.3, 29.1, 261, 27}, z = 16, k = {
				{n = "DividerRight", c = "F", r = {176, 13.2, 85, 3}, z = 1, bg = {10, 7, 18, 0.55}, cr = 1.3, k = {}},
				{n = "DividerLitLeft", c = "F", r = {0, 16.2, 85, 1}, z = 2, bg = {255, 255, 255, 0.07}, k = {}},
				{n = "DividerLitRight", c = "F", r = {176, 16.2, 85, 1}, z = 3, bg = {255, 255, 255, 0.07}, k = {}},
				{n = "Header", c = "T", r = {69.6, 1.016, 122, 25.757}, z = 4, tx = "Owned", f = "F", fz = 22.3, ax = "C", tc = {254, 254, 254, 1}, ts = {10, 7, 18, 1, 2.482}, tsh = {10, 7, 18, 1, 0, 1.7}},
				{n = "DividerLeft", c = "F", r = {0, 13.2, 85, 3}, z = 5, bg = {10, 7, 18, 0.55}, cr = 1.3, k = {}},
			}},
			{n = "ForSaleHeader", c = "F", r = {6.3, 143.3, 261, 27}, z = 17, k = {
				{n = "DividerRight", c = "F", r = {176, 13.2, 85, 3}, z = 1, bg = {10, 7, 18, 0.55}, cr = 1.3, k = {}},
				{n = "DividerLitLeft", c = "F", r = {0, 16.2, 85, 1}, z = 2, bg = {255, 255, 255, 0.07}, k = {}},
				{n = "DividerLitRight", c = "F", r = {176, 16.2, 85, 1}, z = 3, bg = {255, 255, 255, 0.07}, k = {}},
				{n = "Header", c = "T", r = {59.7, 1.016, 142.8, 25.757}, z = 4, tx = "For Sale", f = "F", fz = 22.3, ax = "C", tc = {254, 254, 254, 1}, ts = {10, 7, 18, 1, 2.482}, tsh = {10, 7, 18, 1, 0, 1.7}},
				{n = "DividerLeft", c = "F", r = {0, 13.2, 85, 3}, z = 5, bg = {10, 7, 18, 0.55}, cr = 1.3, k = {}},
			}},
			{n = "PremiumHeader", c = "F", r = {6.3, 258.3, 261, 27}, z = 18, k = {
				{n = "DividerRight", c = "F", r = {178, 13.2, 83, 3}, z = 1, bg = {10, 7, 18, 0.55}, cr = 1.3, k = {}},
				{n = "DividerLitLeft", c = "F", r = {0, 16.2, 84, 1}, z = 2, bg = {255, 255, 255, 0.07}, k = {}},
				{n = "DividerLitRight", c = "F", r = {178, 16.2, 83, 1}, z = 3, bg = {255, 255, 255, 0.07}, k = {}},
				{n = "Header", c = "T", r = {55.2, 1.016, 150.8, 25.757}, z = 4, tx = "Premium", f = "F", fz = 22.3, ax = "C", tc = {254, 254, 254, 1}, ts = {10, 7, 18, 1, 2.482}, tsh = {10, 7, 18, 1, 0, 1.7}},
				{n = "DividerLeft", c = "F", r = {0, 13.2, 84, 3}, z = 5, bg = {10, 7, 18, 0.55}, cr = 1.3, k = {}},
			}},
		}},
	}},
	{n = "WeaponCard", c = "F", r = {1446, 215, 393.8, 650.6}, z = 2, a = {1, 0.5}, k = {
		{n = "Drip1", c = "I", r = {237.7, 536.7, 86.5, 106.1}, z = 1, img = "WC_Drip1"},
		{n = "Drip2", c = "I", r = {294, 536.7, 71, 82.2}, z = 2, img = "WC_Drip2"},
		{n = "Drip3", c = "I", r = {66, 536.7, 66.8, 76.2}, z = 3, img = "WC_Drip3"},
		{n = "Trim", c = "I", r = {-19.7, -14.6, 436.6, 662.5}, z = 4, img = "WC_Trim"},
		{n = "Panel", c = "F", r = {34.2, 34.2, 325.3, 522.2}, z = 5, gr = {{0, 42, 34, 70, 0.95}, {1, 21, 16, 41, 0.95}}, st = {10, 7, 18, 1, 3.424, "O"}, cr = 24, sh = {{0, 0, 0, 0.6, 0, 6.8, 0, 0}}, k = {
			{n = "Splatter", c = "I", r = {0, 0, 325, 522}, z = 1, img = "WC_Splatter", it = 0.95, cr = 24},
			{n = "Shine", c = "I", r = {0, 0, 325, 522}, z = 2, img = "Shine", it = 0.95, cr = 24},
			{n = "Title", c = "T", r = {48.4, 20.94, 229.2, 49.434}, z = 3, tx = "PISTOL", f = "F", fz = 42.8, ax = "C", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 4.794}, tsh = {10, 7, 18, 1, 0, 3.4}},
			{n = "KillsChip", c = "F", r = {118.2, 77.9, 89.4, 25.8}, z = 4, gr = {{0, 251, 255, 255, 1}, {0.45, 178, 178, 178, 1}, {1, 101, 103, 104, 1}}, st = {10, 7, 18, 1, 2.14, "O"}, cr = 13.7, sh = {{59, 68, 71, 1, 0, 2.6, 0, 0}}, k = {
				{n = "Counter", c = "T", r = {-9.9, 3.614, 109.2, 18.773}, z = 1, tx = "0 KILLS", f = "M", fz = 15.4, ax = "C", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 1.712}, tsh = {10, 7, 18, 1, 0, 0.9}},
			}},
			{n = "Stat1", c = "F", r = {17.2, 114.7, 291, 29.1}, z = 5, k = {
				{n = "Band", c = "F", r = {0, 0, 291, 29.1}, z = 1, bg = {255, 255, 255, 0.045}, cr = 7.7, k = {}},
				{n = "Label", c = "T", r = {10.2, 6.079, 196.9, 17.787}, z = 2, tx = "Damage Per Second", f = "F", fz = 15.4, ax = "L", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 1.712}, tsh = {10, 7, 18, 1, 0, 0.9}},
				{n = "Counter", c = "T", r = {186.6, 4.378, 94.2, 20.845}, z = 3, tx = "333", f = "M", fz = 17.1, ax = "R", tc = {134, 134, 134, 1}, ts = {10, 7, 18, 1, 1.883}, tsh = {10, 7, 18, 1, 0, 0.9}},
			}},
			{n = "Stat2", c = "F", r = {17.2, 146.4, 291, 29.1}, z = 6, k = {
				{n = "Label", c = "T", r = {10.2, 6.079, 196.9, 17.787}, z = 1, tx = "Damage", f = "F", fz = 15.4, ax = "L", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 1.712}, tsh = {10, 7, 18, 1, 0, 0.9}},
				{n = "Counter", c = "T", r = {186.6, 5.227, 94.2, 19.751}, z = 2, tx = "40", f = "F", fz = 17.1, ax = "R", tc = {145, 145, 145, 1}, ts = {10, 7, 18, 1, 1.883}, tsh = {10, 7, 18, 1, 0, 0.9}},
			}},
			{n = "Stat3", c = "F", r = {17.2, 178.1, 291, 29.1}, z = 7, k = {
				{n = "Band", c = "F", r = {0, 0, 291, 29.1}, z = 1, bg = {255, 255, 255, 0.045}, cr = 7.7, k = {}},
				{n = "Label", c = "T", r = {10.2, 5.979, 196.9, 17.787}, z = 2, tx = "Head Damage", f = "F", fz = 15.4, ax = "L", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 1.712}, tsh = {10, 7, 18, 1, 0, 0.9}},
				{n = "Counter", c = "T", r = {186.6, 4.378, 94.2, 20.845}, z = 3, tx = "50", f = "M", fz = 17.1, ax = "R", tc = {140, 141, 139, 1}, ts = {10, 7, 18, 1, 1.883}, tsh = {10, 7, 18, 1, 0, 0.9}},
			}},
			{n = "Stat4", c = "F", r = {17.2, 209.8, 291, 29.1}, z = 8, k = {
				{n = "Label", c = "T", r = {10.2, 5.979, 196.9, 17.787}, z = 1, tx = "Fire Rate (RPS)", f = "F", fz = 15.4, ax = "L", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 1.712}, tsh = {10, 7, 18, 1, 0, 0.9}},
				{n = "Counter", c = "T", r = {186.6, 5.127, 94.2, 19.751}, z = 2, tx = "8.3", f = "F", fz = 17.1, ax = "R", tc = {152, 152, 152, 1}, ts = {10, 7, 18, 1, 1.883}, tsh = {10, 7, 18, 1, 0, 0.9}},
			}},
			{n = "Stat5", c = "F", r = {17.2, 241.4, 291, 29.1}, z = 9, k = {
				{n = "Band", c = "F", r = {0, 0, 291, 29.1}, z = 1, bg = {255, 255, 255, 0.045}, cr = 7.7, k = {}},
				{n = "Label", c = "T", r = {10.2, 6.079, 196.9, 17.787}, z = 2, tx = "Ammo", f = "F", fz = 15.4, ax = "L", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 1.712}, tsh = {10, 7, 18, 1, 0, 0.9}},
				{n = "Counter", c = "T", r = {186.6, 5.227, 94.2, 19.751}, z = 3, tx = "20 | 160", f = "F", fz = 17.1, ax = "R", tc = {143, 143, 143, 1}, ts = {10, 7, 18, 1, 1.883}, tsh = {10, 7, 18, 1, 0, 0.9}},
			}},
			{n = "Stat6", c = "F", r = {17.2, 273.1, 291, 29.1}, z = 10, k = {
				{n = "Label", c = "T", r = {10.2, 5.979, 196.9, 17.787}, z = 1, tx = "Fire Mode", f = "F", fz = 15.4, ax = "L", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 1.712}, tsh = {10, 7, 18, 1, 0, 0.9}},
				{n = "Counter", c = "T", r = {186.6, 5.227, 94.2, 19.751}, z = 2, tx = "Semi", f = "F", fz = 17.1, ax = "R", tc = {132, 132, 132, 1}, ts = {10, 7, 18, 1, 1.883}, tsh = {10, 7, 18, 1, 0, 0.9}},
			}},
			{n = "Chart", c = "F", r = {17.2, 315, 291, 130.1}, z = 11, gr = {{0, 11, 8, 22, 1}, {1, 25, 20, 48, 1}}, st = {10, 7, 18, 1, 2.14, "O"}, cr = 13.7, k = {
				{n = "Baseline", c = "F", r = {11.9, 95.9, 267.1, 2.6}, z = 1, bg = {58, 51, 96, 1}, cr = 1.3, k = {}},
				{n = "Shot1", c = "F", r = {11.1, 3.5, 22.3, 92.4}, z = 2, k = {
					{n = "Bar", c = "F", r = {0.7, 87.7, 20.5, 4.3}, z = 1, gr = {{0, 255, 232, 119, 1}, {0.45, 255, 210, 58, 1}, {1, 240, 165, 22, 1}}, st = {10, 7, 18, 1, 1.712, "O"}, cr = 2.1, sh = {{106, 66, 0, 1, 0, 2.6, 0, 0}}, k = {}},
					{n = "Counter", c = "T", r = {0.7, 71.782, 21.2, 13.86}, z = 2, tx = "0", f = "F", fz = 12, ax = "C", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 0.856}, tsh = {10, 7, 18, 1, 0, 0.9}},
				}},
				{n = "Shot2", c = "F", r = {38.5, 3.5, 22.3, 92.4}, z = 3, k = {
					{n = "Bar", c = "F", r = {0.7, 64.6, 20.5, 27.4}, z = 1, gr = {{0, 255, 232, 119, 1}, {0.45, 255, 210, 58, 1}, {1, 240, 165, 22, 1}}, st = {10, 7, 18, 1, 1.712, "O"}, cr = 5.1, sh = {{106, 66, 0, 1, 0, 2.6, 0, 0}}, k = {
						{n = "Gloss", c = "F", r = {4.3, 4.3, 3.4, 18.8}, z = 1, bg = {255, 255, 255, 0.55}, cr = 1.7, k = {}},
					}},
					{n = "Counter", c = "T", r = {2, 48.682, 18, 13.86}, z = 2, tx = "1", f = "F", fz = 12, ax = "C", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 0.856}, tsh = {10, 7, 18, 1, 0, 0.9}},
				}},
				{n = "Shot3", c = "F", r = {65.9, 3.5, 22.3, 92.4}, z = 4, k = {
					{n = "Bar", c = "F", r = {0.7, 49.2, 20.5, 42.8}, z = 1, gr = {{0, 255, 232, 119, 1}, {0.45, 255, 210, 58, 1}, {1, 240, 165, 22, 1}}, st = {10, 7, 18, 1, 1.712, "O"}, cr = 5.1, sh = {{106, 66, 0, 1, 0, 2.6, 0, 0}}, k = {
						{n = "Gloss", c = "F", r = {4.3, 4.2, 3.4, 34.2}, z = 1, bg = {255, 255, 255, 0.55}, cr = 1.7, k = {}},
					}},
					{n = "Counter", c = "T", r = {0.6, 33.282, 21.2, 13.86}, z = 2, tx = "2", f = "F", fz = 12, ax = "C", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 0.856}, tsh = {10, 7, 18, 1, 0, 0.9}},
				}},
				{n = "Shot4", c = "F", r = {93.3, 3.5, 22.3, 92.4}, z = 5, k = {
					{n = "Bar", c = "F", r = {0.7, 33.8, 20.5, 58.2}, z = 1, gr = {{0, 255, 232, 119, 1}, {0.45, 255, 210, 58, 1}, {1, 240, 165, 22, 1}}, st = {10, 7, 18, 1, 1.712, "O"}, cr = 5.1, sh = {{106, 66, 0, 1, 0, 2.6, 0, 0}}, k = {
						{n = "Gloss", c = "F", r = {4.3, 4.2, 3.4, 49.6}, z = 1, bg = {255, 255, 255, 0.55}, cr = 1.7, k = {}},
					}},
					{n = "Counter", c = "T", r = {0.6, 17.882, 21.2, 13.86}, z = 2, tx = "3", f = "F", fz = 12, ax = "C", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 0.856}, tsh = {10, 7, 18, 1, 0, 0.9}},
				}},
				{n = "Shot5", c = "F", r = {120.7, 3.5, 22.3, 92.4}, z = 6, k = {
					{n = "Bar", c = "F", r = {0.7, 18.4, 20.5, 73.6}, z = 1, gr = {{0, 255, 232, 119, 1}, {0.45, 255, 210, 58, 1}, {1, 240, 165, 22, 1}}, st = {10, 7, 18, 1, 1.712, "O"}, cr = 5.1, sh = {{106, 66, 0, 1, 0, 2.6, 0, 0}}, k = {
						{n = "Gloss", c = "F", r = {4.3, 4.2, 3.4, 65.1}, z = 1, bg = {255, 255, 255, 0.55}, cr = 1.7, k = {}},
					}},
					{n = "Counter", c = "T", r = {0.7, 2.482, 21.2, 13.86}, z = 2, tx = "4", f = "F", fz = 12, ax = "C", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 0.856}, tsh = {10, 7, 18, 1, 0, 0.9}},
				}},
				{n = "Shot6", c = "F", r = {148, 3.5, 22.3, 92.4}, z = 7, k = {
					{n = "Bar", c = "F", r = {0.8, 18.4, 20.5, 73.6}, z = 1, gr = {{0, 255, 232, 119, 1}, {0.45, 255, 210, 58, 1}, {1, 240, 165, 22, 1}}, st = {10, 7, 18, 1, 1.712, "O"}, cr = 5.1, sh = {{106, 66, 0, 1, 0, 2.6, 0, 0}}, k = {
						{n = "Gloss", c = "F", r = {4.3, 4.2, 3.4, 65.1}, z = 1, bg = {255, 255, 255, 0.55}, cr = 1.7, k = {}},
					}},
					{n = "Counter", c = "T", r = {0.8, 2.482, 21.2, 13.86}, z = 2, tx = "4", f = "F", fz = 12, ax = "C", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 0.856}, tsh = {10, 7, 18, 1, 0, 0.9}},
				}},
				{n = "Shot7", c = "F", r = {175.4, 3.5, 22.3, 92.4}, z = 8, k = {
					{n = "Bar", c = "F", r = {0.8, 18.4, 20.5, 73.6}, z = 1, gr = {{0, 255, 232, 119, 1}, {0.45, 255, 210, 58, 1}, {1, 240, 165, 22, 1}}, st = {10, 7, 18, 1, 1.712, "O"}, cr = 5.1, sh = {{106, 66, 0, 1, 0, 2.6, 0, 0}}, k = {
						{n = "Gloss", c = "F", r = {4.2, 4.2, 3.4, 65.1}, z = 1, bg = {255, 255, 255, 0.55}, cr = 1.7, k = {}},
					}},
					{n = "Counter", c = "T", r = {0.8, 2.482, 21.2, 13.86}, z = 2, tx = "4", f = "F", fz = 12, ax = "C", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 0.856}, tsh = {10, 7, 18, 1, 0, 0.9}},
				}},
				{n = "Shot8", c = "F", r = {202.8, 3.5, 22.3, 92.4}, z = 9, k = {
					{n = "Bar", c = "F", r = {0.8, 18.4, 20.5, 73.6}, z = 1, gr = {{0, 255, 232, 119, 1}, {0.45, 255, 210, 58, 1}, {1, 240, 165, 22, 1}}, st = {10, 7, 18, 1, 1.712, "O"}, cr = 5.1, sh = {{106, 66, 0, 1, 0, 2.6, 0, 0}}, k = {
						{n = "Gloss", c = "F", r = {4.2, 4.2, 3.4, 65.1}, z = 1, bg = {255, 255, 255, 0.55}, cr = 1.7, k = {}},
					}},
					{n = "Counter", c = "T", r = {0.8, 2.482, 21.2, 13.86}, z = 2, tx = "4", f = "F", fz = 12, ax = "C", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 0.856}, tsh = {10, 7, 18, 1, 0, 0.9}},
				}},
				{n = "Shot9", c = "F", r = {230.2, 3.5, 22.3, 92.4}, z = 10, k = {
					{n = "Bar", c = "F", r = {0.7, 18.4, 20.5, 73.6}, z = 1, gr = {{0, 255, 232, 119, 1}, {0.45, 255, 210, 58, 1}, {1, 240, 165, 22, 1}}, st = {10, 7, 18, 1, 1.712, "O"}, cr = 5.1, sh = {{106, 66, 0, 1, 0, 2.6, 0, 0}}, k = {
						{n = "Gloss", c = "F", r = {4.3, 4.2, 3.4, 65.1}, z = 1, bg = {255, 255, 255, 0.55}, cr = 1.7, k = {}},
					}},
					{n = "Counter", c = "T", r = {0.8, 2.482, 21.2, 13.86}, z = 2, tx = "4", f = "F", fz = 12, ax = "C", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 0.856}, tsh = {10, 7, 18, 1, 0, 0.9}},
				}},
				{n = "Shot10", c = "F", r = {257.6, 3.5, 22.3, 92.4}, z = 11, k = {
					{n = "Bar", c = "F", r = {0.7, 18.4, 20.5, 73.6}, z = 1, gr = {{0, 255, 232, 119, 1}, {0.45, 255, 210, 58, 1}, {1, 240, 165, 22, 1}}, st = {10, 7, 18, 1, 1.712, "O"}, cr = 5.1, sh = {{106, 66, 0, 1, 0, 2.6, 0, 0}}, k = {
						{n = "Gloss", c = "F", r = {4.3, 4.2, 3.4, 65.1}, z = 1, bg = {255, 255, 255, 0.55}, cr = 1.7, k = {}},
					}},
					{n = "Counter", c = "T", r = {0.8, 2.482, 21.2, 13.86}, z = 2, tx = "4", f = "F", fz = 12, ax = "C", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 0.856}, tsh = {10, 7, 18, 1, 0, 0.9}},
				}},
				{n = "Caption", c = "T", r = {65.9, 106.834, 158.8, 14.784}, z = 12, tx = "Spread Per Shot", f = "F", fz = 12.8, ax = "C", tc = {182, 174, 214, 1}},
				{n = "Outline", c = "F", r = {1.2, 1.3, 288.4, 127.4}, z = 13, st = {255, 255, 255, 0.06, 1.284, "O"}, cr = 12.4, k = {}},
			}},
			{n = "EquipBtn", c = "B", r = {17.2, 455.4, 291, 83.9}, z = 12, k = {
				{n = "Drip", c = "I", r = {29.9, 36, 49.6, 53.1}, z = 1, img = "Equip_Drip"},
				{n = "Face", c = "F", r = {0, 0, 291, 53.1}, z = 2, bg = {82, 82, 82, 1}, st = {10, 7, 18, 1, 2.568, "O"}, cr = 15.4, sh = {{0, 0, 0, 0.5, 0, 4.3, 0, 0}, {174, 238, 34, 0.35, 0, 0, 15.4, 0}}, k = {
					{n = "Shine", c = "I", r = {0, 0, 291, 53}, z = 1, img = "Shine", it = 0.94, cr = 15.4},
					{n = "Title", c = "T", r = {50, 13.065, 190.8, 27.72}, z = 2, tx = "EQUIPPED", f = "F", fz = 24, ax = "C", tc = {222, 222, 222, 1}, ts = {10, 7, 18, 1, 2.654}, tsh = {10, 7, 18, 1, 0, 1.7}},
					{n = "Outline", c = "F", r = {2.1, 2.2, 286.7, 48.7}, z = 3, st = {204, 204, 204, 0.9, 2.14, "O"}, cr = 13.3, k = {}},
				}},
				{n = "Hover", c = "F", r = {0, 0, 291, 53.2}, z = 3, hid = true, bg = {255, 255, 255, 0.16}, cr = 15.4, k = {}},
				{n = "Pressed", c = "F", r = {0, 0, 291, 53.2}, z = 4, hid = true, bg = {0, 0, 0, 0.24}, cr = 15.4, k = {}},
			}},
			{n = "Outline", c = "F", r = {1.8, 1.8, 321.6, 518.6}, z = 13, st = {255, 255, 255, 0.5, 1.712, "O"}, cr = 22.3, k = {}},
		}},
	}},
	{n = "Buttons", c = "F", r = {575, 895, 769.5, 137}, z = 3, a = {0.5, 1}, k = {
		{n = "FavoriteBtn", c = "B", r = {0, 0, 133.5, 137}, z = 1, k = {
			{n = "Splat", c = "I", r = {1.7, 3.4, 131, 111.3}, z = 1, img = "FavoriteSplat"},
			{n = "Icon", c = "I", r = {22.3, 3.4, 89, 89}, z = 2, img = "FavoriteIcon", fit = true},
			{n = "Pill", c = "F", r = {6.8, 99.3, 119.8, 32.5}, z = 3, gr = {{0, 42, 34, 70, 0.95}, {1, 21, 16, 41, 0.95}}, st = {10, 7, 18, 1, 2.568, "O"}, cr = 16.3, sh = {{0, 0, 0, 0.5, 0, 3.4, 0, 0}}, k = {
				{n = "Shine", c = "I", r = {0, 0, 120, 33}, z = 1, img = "Shine", it = 0.95, cr = 16.3},
				{n = "Title", c = "T", r = {-8.1, 6.801, 136.4, 17.797}, z = 2, tx = "FAVORITE", f = "M", fz = 14.6, ax = "C", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 1.626}, tsh = {10, 7, 18, 1, 0, 0.9}},
				{n = "Outline", c = "F", r = {2.2, 2.1, 115.7, 28.7}, z = 3, st = {216, 215, 212, 1, 2.14, "O"}, cr = 14.1, k = {}},
			}},
			{n = "Hover", c = "I", r = {1.7, 3.4, 131.4, 111.3}, z = 4, hid = true, img = "FavoriteHover"},
			{n = "Pressed", c = "I", r = {1.7, 3.4, 131.4, 111.3}, z = 5, hid = true, img = "FavoritePressed"},
		}},
		{n = "ContractsBtn", c = "B", r = {159, 0, 133.5, 137}, z = 2, k = {
			{n = "Splat", c = "I", r = {1.7, 5.1, 131, 108.7}, z = 1, img = "ContractsSplat"},
			{n = "Icon", c = "I", r = {22.3, 3.4, 89, 89}, z = 2, img = "ContractsIcon", fit = true},
			{n = "Pill", c = "F", r = {6.8, 99.3, 119.8, 32.5}, z = 3, gr = {{0, 42, 34, 70, 0.95}, {1, 21, 16, 41, 0.95}}, st = {10, 7, 18, 1, 2.568, "O"}, cr = 16.3, sh = {{0, 0, 0, 0.5, 0, 3.4, 0, 0}}, k = {
				{n = "Shine", c = "I", r = {0, 0, 120, 33}, z = 1, img = "Shine", it = 0.95, cr = 16.3},
				{n = "Title", c = "T", r = {-22.1, 6.801, 165.2, 17.797}, z = 2, tx = "CONTRACTS", f = "M", fz = 14.6, ax = "C", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 1.626}, tsh = {10, 7, 18, 1, 0, 0.9}},
				{n = "Outline", c = "F", r = {2.2, 2.1, 115.7, 28.7}, z = 3, st = {146, 140, 135, 1, 2.14, "O"}, cr = 14.1, k = {}},
			}},
			{n = "Hover", c = "I", r = {1.7, 5.1, 131.4, 108.8}, z = 4, hid = true, img = "ContractsHover"},
			{n = "Pressed", c = "I", r = {1.7, 5.1, 131.4, 108.8}, z = 5, hid = true, img = "ContractsPressed"},
		}},
		{n = "CharmsBtn", c = "B", r = {318, 0, 133.5, 137}, z = 3, k = {
			{n = "Splat", c = "I", r = {1.7, 3.4, 131, 110.4}, z = 1, img = "CharmsSplat"},
			{n = "Icon", c = "I", r = {22.3, 3.4, 89, 89}, z = 2, img = "CharmsIcon", fit = true},
			{n = "Pill", c = "F", r = {6.8, 99.3, 119.8, 32.5}, z = 3, gr = {{0, 42, 34, 70, 0.95}, {1, 21, 16, 41, 0.95}}, st = {10, 7, 18, 1, 2.568, "O"}, cr = 16.3, sh = {{0, 0, 0, 0.5, 0, 3.4, 0, 0}}, k = {
				{n = "Shine", c = "I", r = {0, 0, 120, 33}, z = 1, img = "Shine", it = 0.95, cr = 16.3},
				{n = "Title", c = "T", r = {0, 6.801, 120.4, 17.797}, z = 2, tx = "CHARMS", f = "M", fz = 14.6, ax = "C", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 1.626}, tsh = {10, 7, 18, 1, 0, 0.9}},
				{n = "Outline", c = "F", r = {2.2, 2.1, 115.7, 28.7}, z = 3, st = {196, 201, 206, 1, 2.14, "O"}, cr = 14.1, k = {}},
			}},
			{n = "Hover", c = "I", r = {1.7, 3.4, 131.4, 110.5}, z = 4, hid = true, img = "CharmsHover"},
			{n = "Pressed", c = "I", r = {1.7, 3.4, 131.4, 110.5}, z = 5, hid = true, img = "CharmsPressed"},
		}},
		{n = "SkinsBtn", c = "B", r = {477, 0, 133.5, 137}, z = 4, k = {
			{n = "Splat", c = "I", r = {1.7, 4.3, 131, 109.6}, z = 1, img = "SkinsSplat"},
			{n = "Icon", c = "I", r = {22.3, 3.4, 89, 89}, z = 2, img = "SkinsIcon", fit = true},
			{n = "Pill", c = "F", r = {6.8, 99.3, 119.8, 32.5}, z = 3, gr = {{0, 42, 34, 70, 0.95}, {1, 21, 16, 41, 0.95}}, st = {10, 7, 18, 1, 2.568, "O"}, cr = 16.3, sh = {{0, 0, 0, 0.5, 0, 3.4, 0, 0}}, k = {
				{n = "Shine", c = "I", r = {0, 0, 120, 33}, z = 1, img = "Shine", it = 0.95, cr = 16.3},
				{n = "Title", c = "T", r = {16.5, 6.801, 86.8, 17.797}, z = 2, tx = "SKINS", f = "M", fz = 14.6, ax = "C", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 1.626}, tsh = {10, 7, 18, 1, 0, 0.9}},
				{n = "Outline", c = "F", r = {2.2, 2.1, 115.7, 28.7}, z = 3, st = {215, 203, 233, 1, 2.14, "O"}, cr = 14.1, k = {}},
			}},
			{n = "Hover", c = "I", r = {1.7, 4.3, 131.4, 109.6}, z = 4, hid = true, img = "SkinsHover"},
			{n = "Pressed", c = "I", r = {1.7, 4.3, 131.4, 109.6}, z = 5, hid = true, img = "SkinsPressed"},
		}},
		{n = "KillFxBtn", c = "B", r = {636, 0, 133.5, 137}, z = 5, k = {
			{n = "Splat", c = "I", r = {1.7, 5.1, 131, 108.7}, z = 1, img = "KillFxSplat"},
			{n = "Icon", c = "I", r = {22.3, 3.4, 89, 89}, z = 2, img = "KillFxIcon", fit = true},
			{n = "Pill", c = "F", r = {6.8, 99.3, 119.8, 32.5}, z = 3, gr = {{0, 42, 34, 70, 0.95}, {1, 21, 16, 41, 0.95}}, st = {10, 7, 18, 1, 2.568, "O"}, cr = 16.3, sh = {{0, 0, 0, 0.5, 0, 3.4, 0, 0}}, k = {
				{n = "Shine", c = "I", r = {0, 0, 120, 33}, z = 1, img = "Shine", it = 0.95, cr = 16.3},
				{n = "Title", c = "T", r = {8.2, 6.801, 104.4, 17.797}, z = 2, tx = "KILL FX", f = "M", fz = 14.6, ax = "C", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 1.626}, tsh = {10, 7, 18, 1, 0, 0.9}},
				{n = "Outline", c = "F", r = {2.2, 2.1, 115.7, 28.7}, z = 3, st = {217, 221, 207, 1, 2.14, "O"}, cr = 14.1, k = {}},
			}},
			{n = "Hover", c = "I", r = {1.7, 5.1, 131.4, 108.8}, z = 4, hid = true, img = "KillFxHover"},
			{n = "Pressed", c = "I", r = {1.7, 5.1, 131.4, 108.8}, z = 5, hid = true, img = "KillFxPressed"},
		}},
	}},
	{n = "CloseBtn", c = "B", r = {1734, 47, 106.143, 109.567}, z = 4, a = {1, 0}, k = {
		{n = "Drip", c = "I", r = {33.7, 53.9, 70.2, 77}, z = 1, img = "CloseDrip"},
		{n = "Face", c = "I", r = {-23.1, -21.4, 151.5, 157.5}, z = 2, img = "CloseFace"},
		{n = "Icon", c = "I", r = {27.4, 26.5, 47.9, 47.9}, z = 3, img = "CloseIcon", fit = true},
		{n = "Hover", c = "I", r = {-23.1, -15.4, 151.4, 157.9}, z = 4, hid = true, img = "CloseHover"},
		{n = "Pressed", c = "I", r = {-23.1, -15.4, 151.4, 157.9}, z = 5, hid = true, img = "ClosePressed"},
	}},
	{n = "Tabs", c = "F", r = {95, 45, 790.8, 82.2}, z = 5, a = {0, 0}, k = {
		{n = "PistolsBtn", c = "B", r = {0, 0, 179.8, 82.2}, z = 1, k = {
			{n = "Drip", c = "I", r = {116.4, 34.2, 47.9, 50.5}, z = 1, img = "Pistols_Drip"},
			{n = "Face", c = "F", r = {0, 0, 179.8, 51.4}, z = 2, gr = {{0, 76, 75, 80, 0.95}, {1, 29, 29, 32, 0.95}}, st = {10, 7, 18, 1, 2.568, "O"}, cr = 13.7, sh = {{0, 0, 0, 0.55, 0, 4.3, 0, 0}}, k = {
				{n = "Shine", c = "I", r = {0, 0, 180, 51}, z = 1, img = "Shine", it = 0.95, cr = 13.7},
				{n = "Title", c = "T", r = {28.9, 15.576, 123.6, 21.714}, z = 2, tx = "PISTOLS", f = "F", fz = 18.8, ax = "C", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 2.054}, tsh = {10, 7, 18, 1, 0, 1.7}},
				{n = "Outline", c = "F", r = {1.7, 1.7, 176.6, 47.6}, z = 3, st = {215, 214, 215, 0.45, 1.712, "O"}, cr = 12, k = {}},
			}},
			{n = "Hover", c = "F", r = {0, 0, 180, 51.2}, z = 3, hid = true, bg = {255, 255, 255, 0.16}, cr = 13.7, k = {}},
			{n = "Pressed", c = "F", r = {0, 0, 180, 51.2}, z = 4, hid = true, bg = {0, 0, 0, 0.24}, cr = 13.7, k = {}},
		}},
		{n = "AutomaticsBtn", c = "B", r = {204, 0, 179.8, 82.2}, z = 2, k = {
			{n = "Drip", c = "I", r = {116.4, 34.2, 47.9, 50.5}, z = 1, img = "Automatics_Drip"},
			{n = "Face", c = "F", r = {0, 0, 179.8, 51.4}, z = 2, gr = {{0, 101, 101, 101, 0.95}, {1, 53, 52, 53, 0.95}}, st = {10, 7, 18, 1, 2.568, "O"}, cr = 13.7, sh = {{0, 0, 0, 0.55, 0, 4.3, 0, 0}}, k = {
				{n = "Shine", c = "I", r = {0, 0, 180, 51}, z = 1, img = "Shine", it = 0.95, cr = 13.7},
				{n = "Title", c = "T", r = {-6, 15.576, 192.4, 21.714}, z = 2, tx = "AUTOMATICS", f = "F", fz = 18.8, ax = "C", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 2.054}, tsh = {10, 7, 18, 1, 0, 1.7}},
				{n = "Outline", c = "F", r = {1.7, 1.7, 176.6, 47.6}, z = 3, st = {206, 206, 206, 0.45, 1.712, "O"}, cr = 12, k = {}},
			}},
			{n = "Hover", c = "F", r = {0, 0, 180, 51.2}, z = 3, hid = true, bg = {255, 255, 255, 0.16}, cr = 13.7, k = {}},
			{n = "Pressed", c = "F", r = {0, 0, 180, 51.2}, z = 4, hid = true, bg = {0, 0, 0, 0.24}, cr = 13.7, k = {}},
		}},
		{n = "ShotgunsBtn", c = "B", r = {408, 0, 179.8, 82.2}, z = 3, k = {
			{n = "Drip", c = "I", r = {116.4, 34.2, 47.9, 50.5}, z = 1, img = "Shotguns_Drip"},
			{n = "Face", c = "F", r = {0, 0, 179.8, 51.4}, z = 2, bg = {155, 155, 155, 1}, st = {10, 7, 18, 1, 2.568, "O"}, cr = 13.7, sh = {{43, 82, 0, 1, 0, 4.3, 0, 0}, {174, 238, 34, 0.55, 0, 0, 20.5, 0}}, k = {
				{n = "Splatter", c = "I", r = {0, 0, 179.8, 51}, z = 1, img = "Shotguns_Splatter", it = 0.92, cr = 13.7},
				{n = "Shine", c = "I", r = {0, 0, 180, 51}, z = 2, img = "Shine", it = 0.86, cr = 13.7},
				{n = "Title", c = "T", r = {-4.4, 14.641, 189.2, 22.917}, z = 3, tx = "SHOTGUNS", f = "M", fz = 18.8, ax = "C", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 2.054}, tsh = {10, 7, 18, 1, 0, 1.7}},
				{n = "Outline", c = "F", r = {2.1, 2.1, 175.7, 46.7}, z = 4, st = {204, 206, 196, 0.85, 2.14, "O"}, cr = 11.6, k = {}},
			}},
			{n = "Hover", c = "F", r = {0, 0, 180, 51.2}, z = 3, hid = true, bg = {255, 255, 255, 0.16}, cr = 13.7, k = {}},
			{n = "Pressed", c = "F", r = {0, 0, 180, 51.2}, z = 4, hid = true, bg = {0, 0, 0, 0.24}, cr = 13.7, k = {}},
		}},
		{n = "MiscBtn", c = "B", r = {611, 0, 179.8, 82.2}, z = 4, k = {
			{n = "Drip", c = "I", r = {116.4, 34.2, 47.9, 50.5}, z = 1, img = "Misc_Drip"},
			{n = "Face", c = "F", r = {0, 0, 179.8, 51.4}, z = 2, bg = {134, 129, 129, 1}, st = {10, 7, 18, 1, 2.568, "O"}, cr = 13.7, sh = {{0, 0, 0, 0.55, 0, 4.3, 0, 0}}, k = {
				{n = "Shine", c = "I", r = {0, 0, 180, 51}, z = 1, img = "Shine", it = 0.95, cr = 13.7},
				{n = "Title", c = "T", r = {44.9, 14.641, 91.6, 22.917}, z = 2, tx = "MISC", f = "M", fz = 18.8, ax = "C", tc = {255, 255, 255, 1}, ts = {10, 7, 18, 1, 2.054}, tsh = {10, 7, 18, 1, 0, 1.7}},
				{n = "Outline", c = "F", r = {1.7, 1.7, 176.6, 47.6}, z = 3, st = {205, 203, 218, 0.45, 1.712, "O"}, cr = 12, k = {}},
			}},
			{n = "Hover", c = "F", r = {0, 0, 180, 51.2}, z = 3, hid = true, bg = {255, 255, 255, 0.16}, cr = 13.7, k = {}},
			{n = "Pressed", c = "F", r = {0, 0, 180, 51.2}, z = 4, hid = true, bg = {0, 0, 0, 0.24}, cr = 13.7, k = {}},
		}},
	}},
}

local SCALER_SOURCE = [==[-- Keeps the WeaponShopScreen's pixel-based values in proportion to the screen. The layout is
-- scale-based (each section keeps its shape with a UIAspectRatioConstraint and sits on its screen edge;
-- UICorner scale radii), so it already fits PC, mobile, tablet and console; outlines and shadows are
-- pixels, so they are scaled here from the values authored at 1920x1080: UIStroke "BaseThickness",
-- UIShadow "BaseBlur", "BaseOffset" and "BaseSpread".
-- Also: buttons with "Hover" / "Pressed" layers show them while hovered (or selected with a gamepad) /
-- pressed, and every text's "Shadow" copy keeps the same words as its "Text".
local gui = script.Parent
local DW = gui:GetAttribute("DesignWidth") or 1920
local DH = gui:GetAttribute("DesignHeight") or 1080

local function factor()
	local size = gui.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		return 1
	end
	return math.min(size.X / DW, size.Y / DH)
end

-- UIShadow sizes are whole pixels: round, and keep a non-zero value at least 1 px on small screens.
local function px(value)
	if value == 0 then
		return 0
	end
	return math.sign(value) * math.max(1, math.round(math.abs(value)))
end

local function apply(item, f)
	if item:IsA("UIStroke") then
		local base = item:GetAttribute("BaseThickness")
		if type(base) == "number" then
			item.Thickness = math.max(base * f, base > 0 and 0.75 or 0)
		end
	elseif item:IsA("UIShadow") then
		local blur = item:GetAttribute("BaseBlur")
		if type(blur) == "number" then
			item.BlurRadius = UDim.new(0, px(blur * f))
		end
		local offset = item:GetAttribute("BaseOffset")
		if typeof(offset) == "Vector2" then
			item.Offset = UDim2.fromOffset(px(offset.X * f), px(offset.Y * f))
		end
		local spread = item:GetAttribute("BaseSpread")
		if type(spread) == "number" then
			item.Spread = UDim2.fromOffset(px(spread * f), px(spread * f))
		end
	end
end

local function applyAll()
	local f = factor()
	for _, item in ipairs(gui:GetDescendants()) do
		apply(item, f)
	end
end

local wired = {}

local function wireStates(button)
	if wired[button] or not button:IsA("GuiButton") then
		return
	end
	local hover = button:FindFirstChild("Hover")
	local pressed = button:FindFirstChild("Pressed")
	if hover == nil and pressed == nil then
		return
	end
	wired[button] = true
	local over, down, selected = false, false, false
	local function refresh()
		if hover then
			hover.Visible = (over or selected) and not down
		end
		if pressed then
			pressed.Visible = down
		end
	end
	button.MouseEnter:Connect(function()
		over = true
		refresh()
	end)
	button.MouseLeave:Connect(function()
		over, down = false, false
		refresh()
	end)
	button.MouseButton1Down:Connect(function()
		down = true
		refresh()
	end)
	button.MouseButton1Up:Connect(function()
		down = false
		refresh()
	end)
	button.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			over, down = false, false -- a finger lifting leaves no pointer over the button
			refresh()
		end
	end)
	button.SelectionGained:Connect(function()
		selected = true
		refresh()
	end)
	button.SelectionLost:Connect(function()
		selected, down = false, false
		refresh()
	end)
end

local function linkShadow(block)
	local text = block:FindFirstChild("Text")
	local copy = block:FindFirstChild("Shadow")
	if not (text and copy and text:IsA("TextLabel") and copy:IsA("TextLabel")) then
		return
	end
	local function sync()
		copy.Text = text.Text
	end
	text:GetPropertyChangedSignal("Text"):Connect(sync)
	sync()
end

gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyAll)
gui.DescendantAdded:Connect(function(item)
	apply(item, factor())
	if item:IsA("GuiButton") then
		task.defer(wireStates, item)
	elseif item.Name == "Shadow" and item:IsA("TextLabel") then
		task.defer(linkShadow, item.Parent)
	end
end)
applyAll()
for _, item in ipairs(gui:GetDescendants()) do
	wireStates(item)
	if item.Name == "Shadow" and item:IsA("TextLabel") then
		linkShadow(item.Parent)
	end
end
]==]

local FONTS = {
	F = Font.fromEnum(Enum.Font.FredokaOne),
	M = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic),
}
local ALIGN = { L = Enum.TextXAlignment.Left, C = Enum.TextXAlignment.Center, R = Enum.TextXAlignment.Right }
local STROKE_AT = { O = "Outer", I = "Inner", C = "Center" }

local folder = StarterGui:FindFirstChild("UI")
assert(folder ~= nil, "StarterGui.UI is missing")
assert(folder:FindFirstChild("WeaponShopScreen") == nil, "StarterGui.UI.WeaponShopScreen already exists")

local recording = ChangeHistoryService:TryBeginRecording("Import Figma Group 317 (WeaponShopScreen)")

local function rgb(c)
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- Corners as a scale radius (of the shorter side), so they scale with the screen.
local function corner(item, radius, w, h)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(math.min(radius / math.min(w, h), 0.5), 0)
	c.Parent = item
end

-- s = { r, g, b, alpha, px, align }; text outlines are Contextual, frame outlines sit on the Figma side.
local function stroke(item, s, alpha)
	local k = Instance.new("UIStroke")
	k.Color = rgb(s)
	k.Transparency = 1 - s[4] * alpha
	k.Thickness = s[5]
	k.LineJoinMode = Enum.LineJoinMode.Round
	if item:IsA("TextLabel") then
		k.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	else
		k.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		pcall(function()
			k.BorderStrokePosition = Enum.BorderStrokePosition[STROKE_AT[s[6] or "O"]]
		end)
	end
	k:SetAttribute("BaseThickness", s[5])
	k.Parent = item
	return k
end

-- s = { r, g, b, alpha, x, y, blur, spread }. Figma casts a shadow from the layer with its outline,
-- a UIShadow from the frame alone: `outline` px (outside the edge) are added to the spread, which in
-- Roblox is the shadow's total growth (half on each side).
local function shadow(item, s, name, outline, zIndex)
	local u = Instance.new("UIShadow")
	u.Name = name
	u.ZIndex = zIndex -- behind the frame, later Figma shadows on top of earlier ones
	u.Color = rgb(s)
	u.Transparency = 1 - s[4]
	u.BlurRadius = UDim.new(0, math.round(s[7])) -- (UIShadow sizes are whole pixels)
	u.Offset = UDim2.fromOffset(math.round(s[5]), math.round(s[6]))
	u:SetAttribute("BaseBlur", s[7])
	u:SetAttribute("BaseOffset", Vector2.new(s[5], s[6]))
	local spread = 2 * (s[8] + outline)
	if spread ~= 0 then
		u.Spread = UDim2.fromOffset(math.round(spread), math.round(spread))
		u:SetAttribute("BaseSpread", spread)
	end
	u.Parent = item
end

local function gradient(item, stops)
	local colors, alphas = {}, {}
	for _, s in stops do
		table.insert(colors, ColorSequenceKeypoint.new(s[1], Color3.fromRGB(s[2], s[3], s[4])))
		table.insert(alphas, NumberSequenceKeypoint.new(s[1], 1 - s[5]))
	end
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(colors)
	g.Transparency = NumberSequence.new(alphas)
	g.Rotation = 90 -- Figma: top to bottom
	g.Parent = item
end

local function textLabel(name, el, color, alpha, z)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = FONTS[el.f]
	label.Text = el.tx
	label.TextColor3 = rgb(color)
	label.TextTransparency = 1 - color[4] * alpha
	label.TextXAlignment = ALIGN[el.ax]
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextScaled = true -- (turns TextWrapped on; never set TextWrapped = false after it)
	label.ZIndex = z
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 100
	cap.Parent = label
	if el.ts then
		stroke(label, el.ts, alpha)
	end
	return label
end

local count = 0

local function build(el, parent, pw, ph, ox, oy)
	local x, y, w, h = el.r[1], el.r[2], el.r[3], el.r[4]
	local item
	if el.c == "T" then
		local alpha = el.op or 1
		if el.tsh then
			item = Instance.new("Frame")
			item.BackgroundTransparency = 1
			local copy = textLabel("Shadow", el, el.tsh, alpha, 1)
			copy.Position = UDim2.fromScale(el.tsh[5] / w, el.tsh[6] / h)
			local outline = copy:FindFirstChildOfClass("UIStroke")
			if outline then
				outline.Color = rgb(el.tsh) -- in Figma the shadow is cast by the outlined text
			end
			copy.Parent = item
			textLabel("Text", el, el.tc, alpha, 2).Parent = item
			count += 2
		else
			item = textLabel(el.n, el, el.tc, alpha, el.z)
		end
		item:SetAttribute("FigmaFontSize", el.fz)
	elseif el.c == "I" or el.c == "D" then
		item = Instance.new("ImageLabel")
		item.Image = el.img and IMAGES[el.img] or ""
		item.ImageTransparency = el.it or 0
		item.ScaleType = if el.c == "D" then Enum.ScaleType.Crop elseif el.fit then Enum.ScaleType.Fit else Enum.ScaleType.Stretch
	elseif el.c == "B" then
		item = Instance.new("ImageButton")
		item.Image = ""
		item.AutoButtonColor = false
	else
		item = Instance.new("Frame")
	end
	item.Name = el.n
	item.BorderSizePixel = 0
	if el.bg then
		item.BackgroundColor3 = rgb(el.bg)
		item.BackgroundTransparency = 1 - el.bg[4]
	elseif el.gr then
		item.BackgroundColor3 = Color3.new(1, 1, 1)
		item.BackgroundTransparency = 0
		gradient(item, el.gr)
	else
		item.BackgroundTransparency = 1
	end

	if el.c == "D" then
		-- covers the whole screen (past the device insets) and dims the game behind
		item.AnchorPoint = Vector2.new(0.5, 0.5)
		item.Position = UDim2.fromScale(0.5, 0.5)
		item.Size = UDim2.new(1, 240, 1, 240)
		item.BackgroundColor3 = Color3.fromRGB(32, 32, 32) -- the Figma backdrop's median colour
		item.BackgroundTransparency = 0.3
	elseif el.a then
		item.AnchorPoint = Vector2.new(el.a[1], el.a[2])
		item.Position = UDim2.fromScale((x + el.a[1] * w) / DW, (y + el.a[2] * h) / DH)
		item.Size = UDim2.fromScale(w / DW, h / DH)
		local lock = Instance.new("UIAspectRatioConstraint")
		lock.AspectRatio = w / h
		lock.AspectType = Enum.AspectType.FitWithinMaxSize
		lock.DominantAxis = Enum.DominantAxis.Width
		lock.Parent = item
	else
		item.Position = UDim2.fromScale(x / pw, y / ph)
		item.Size = UDim2.fromScale(w / pw, h / ph)
	end
	item.ZIndex = el.z
	if el.hid then
		item.Visible = false
	end
	item:SetAttribute("DX", ox + x)
	item:SetAttribute("DY", oy + y)
	item:SetAttribute("DW", w)
	item:SetAttribute("DH", h)
	if el.at then
		for key, value in el.at do
			item:SetAttribute(key, value)
		end
	end
	if el.cr then
		corner(item, el.cr, w, h)
	end
	if el.st then
		stroke(item, el.st, 1)
	end
	if el.sh then
		local outline = 0
		if el.st then
			outline = if el.st[6] == "O" then el.st[5] elseif el.st[6] == "C" then el.st[5] / 2 else 0
		end
		local used = {}
		for index, s in el.sh do
			local name = if s[5] == 0 and s[6] == 0 then "Glow" else "DropShadow"
			used[name] = (used[name] or 0) + 1
			shadow(item, s, if used[name] > 1 then name .. used[name] else name, outline, index - #el.sh - 1)
		end
	end
	count += 1
	if el.k then
		for _, child in el.k do
			build(child, item, w, h, ox + x, oy + y)
		end
	end
	item.Parent = parent
	return item
end

local gui = Instance.new("ScreenGui")
gui.Name = "WeaponShopScreen"
gui.Enabled = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.ResetOnSpawn = false
gui:SetAttribute("DesignWidth", DW)
gui:SetAttribute("DesignHeight", DH)
gui:SetAttribute("FigmaNode", "Splatoon UI › Gameplay HUD › Group 317 (256:146)")

local scaler = Instance.new("LocalScript")
scaler.Name = "Scaler"
scaler.Parent = gui

local screen = Instance.new("Frame")
screen.Name = "Screen"
screen.BackgroundTransparency = 1
screen.BorderSizePixel = 0
screen.Size = UDim2.fromScale(1, 1)
screen:SetAttribute("DX", 0)
screen:SetAttribute("DY", 0)
screen:SetAttribute("DW", DW)
screen:SetAttribute("DH", DH)
screen.Parent = gui

for _, el in SCREEN do
	build(el, screen, DW, DH, 0, 0)
end
assert(count == 334, string.format("built %d objects, expected 334", count))

gui.Parent = folder
ScriptEditorService:UpdateSourceAsync(scaler, function()
	return SCALER_SOURCE
end)

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end

local objects = 0
for _ in gui:GetDescendants() do
	objects += 1
end
return string.format("built %s: %d layers, %d objects", gui:GetFullName(), count, objects)
