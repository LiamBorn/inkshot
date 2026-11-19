--!strict
--[[
	SettingsFinal — the SETTINGS screen on the FinalSettings design (Figma Splatoon UI › InkShot: FinalSettings 1467:618
	GENERAL, Audio 1508:44, Graphics 1508:229, Controls 1508:522 → "FinalSettings · Build", imported as
	StarterGui.UI.Drafts.SettingsScreen_Final with the attribute Design = "Final"). User request 2026-11-02: "Now
	implement the SettingsPlan into Studio under the WIP place": the frames scaled for mobile, console and PC, the plan's
	animations, tweens and effects, and no Account page. Plan: reference/final_settings/PLAN.md (§5 motion, §5a ink, §5b
	effects, §6 scaling, §8 ★ picks); the preview's FS.build (preview/settings.js) is the motion spec; the shared contract
	is reference/final_settings/build/CONTRACT.md §4.2.

	A MenuTypes.Screen built by the Settings facade like SettingsInkShot (kept as the rollback, Design = "InkShot"):
	SettingsFinal.new(app, parent, gui, screens), Show / Hide / Layout / Step / DefaultFocus / HandleAdjust / HandleTab /
	Destroy. Every row of the four pages (Model.FinalLayout) is built at bind through Model.FinalRows (the thin
	SettingsFinal.StandIn rows until it exists) and edits SettingsController through SettingsBinding: auto-save stays
	(D16). This screen owns the rail, the tab switch, the list and its scrolling, the footer, BACK, the toast and:
	  M1   open, from UiScreens' OnReveal after the SPAWN wipe (E1); the background goes on under the ink
	  M2   tab switch: the rail restacks, the new tab pops, the selected-tab splat jumps and lands (InkSplat Stamp, 6 drops)
	  M13  close: the rows fold up bottom-first, then the screen fades and shrinks (x0.85 with ink: the Dry); no wipe
	  M14  the pad focus ring (E9: white 4 px + green glow, gliding)
	  M15  eased wheel / pad scrolling with soft list edges (E8) and the thin bar; touch keeps native momentum
	  SAVE confirms the auto-save with the toast (M11, D19); RESET asks SURE? first, then the page's defaults (M12, D11)
	  console (D14): board x0.92 on a TV, LB / RB / B / X / Y glyphs, row 1 focused, ▲▼ rows, ▼ from the last row to the
	                 footer, ◀▶ adjust, LB / RB pages, Y saves, X resets, B closes
	  touch (D13): rail 208 / 290 px, 72 px rows, steppers instead of pickers, native scroll, no key binds (D15)
	and calls Model.SettingsInk at each ink moment of PLAN §5a (switch InkFx, D25). Numbers: Model.SettingsMotion.
	Transparency: UiScreens' Transitions own transparency during a screen fade, so every part this screen fades goes
	through a tracking fader against its LIVE values (snapshot when a fade starts; a row that changes state mid-fade is
	followed), everything is hidden before UiScreens:Show, and the close hides the screen with Transition "None" before
	the values are written back. Nothing steps while the screen is idle (Heartbeat only while something moves).
	DevBridge (playtests, specs, previews): BindableFunction "FinalBridge" in the screen clone.
	(2026-11-10, weapon inspect build D2; reference/weapon_inspect/build/settings/CHANGES.md) LOBBY: the match HUD's
	"L Lobby" pill made way for "V Inspect", so the footer has a LOBBY button left of RESET (the template's Footer.Lobby,
	else a copy of RESET made at bind: the same art). It shows only in a match the player can leave (App.CanQuitMatch;
	hidden otherwise, never greyed out). It asks first, as the plan's D2 says: the first press reads LEAVE? lit red for
	3 s, and a second press in that time leaves through the menu facade's QUIT MATCH (App.QuitMatch(true):
	RequestLeaveMatch): LEAVING... while the request is out, a refusal (the 5 s combat lock) shakes the button, an
	accepted leave closes the screen (the facade). Rules: Model.QuitModel. Mouse, touch, and the pad's D-pad (RESET
	left -> LOBBY -> BACK; A presses it). While it shows, the SAVE toast ends TOAST_GAP before it. Switches, gui
	attributes: LobbyButton = false hides it everywhere; LobbyConfirm = false makes one press leave (no question).
	Owner: FinalSettings build, screen session (2026-11-02; reference/final_settings/build/screen/CHANGES.md).
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local UserInputService = game:GetService("UserInputService")

local Menus = script.Parent.Parent
local FinalLayout = require(Menus.Model.FinalLayout)
local Kit = require(Menus.Kit)
local MenuTypes = require(Menus.MenuTypes)
local QuitModel = require(Menus.Model.QuitModel) -- (2026-11-10) the LOBBY button's rules
local SettingsLayout = require(Menus.Model.SettingsLayout)
local SettingsMotion = require(Menus.Model.SettingsMotion)
local StandIn = require(script.StandIn)
local InkSplat = require(Menus.Parent.Parent.Parent.UI.InkSplat) -- Client.UI.InkSplat (read only)
local UiScale = require(Menus.Parent.Parent.Parent.UI.UiScale) -- Client.UI.UiScale (its FitLine text fitter)
local UiRestore = require(Menus.Parent.Parent.Parent.UI.UiRestore) -- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) Destroy puts the template back

type App = MenuTypes.App
type Item = FinalLayout.Item
type Box = { x: number, y: number, w: number, h: number }

local SCREEN_NAME = "SettingsScreen"
local BRIDGE_NAME = "FinalBridge"
local PAD_ACTION = "SettingsFinalPad"
local PAD_PRIORITY = 3101 -- one above the menu facade's bindings (3100), only while this screen is up

local T = SettingsMotion.T
local C = SettingsMotion.C
local WHITE = Color3.new(1, 1, 1)

-- Figma FinalSettings 1467:618, board px (the preview's BOARD geometry)
local BOARD_W, BOARD_H = 1920, 1080
local PANEL = { x = 505.54, y = 134, w = 1389.74, h = 806.68 }
local BOARD_LIST = {
	x = 529.71, w = 1341.89, rowH = 76.8, gap = 11.8, clipTop = 272, clipBottom = 818, headerH = 44, previewH = 150,
	tops = { 285.68, 374.67, 463.68, 551.31, 639.63, 728.68 },
}
local BOARD_RAIL = { x = 16.82, w = 401.41, top = 144.75, gap = 21.6925, k = 1 }
local TAB_W, TAB_IN_H, TAB_ACT_H = 401.41, 117.73, 144.07
local TAB_IN_S, TAB_ACT_S, TAB_ACT_LX = 46, 40, 27.45 -- label px (inactive centred, active from the left)
local ARROW = { slide = 16 } -- the open tab's arrow slides in 16 px (its box is the import's)
local LIST_PAD = 14 -- the list clip reaches 14 px past the rows on each side (pops and ink aren't cut)
local TOAST_BOARD = { x = 891.48, y = 842.84, w = 470, h = 62, text = 27 }
local FONT_K = 1.155 -- FredokaOne draws at 1.155 x the Figma size (PLAN §3)
local PHONE_PT = 500 -- a touch screen under 500 GUI px tall is a phone (PLAN §6)
local PHONE_K = 1.3 -- canvas px per GUI px on a phone (844 x 390 pt -> 1097 x 507)
local TABLET_H = 800 -- a tablet's canvas height
local TV_SCALE = 0.92 -- D14: the board inside a TV's title-safe area
local WHEEL_STEP = 90
local EDGE_TOP, EDGE_BOTTOM = Color3.fromRGB(31, 31, 31), Color3.fromRGB(17, 17, 17) -- the panel art at the list edges
local PAD_COLORS = { A = Color3.fromHex("3fb34f"), B = Color3.fromHex("e0473f"), X = Color3.fromHex("3d7fe0"), Y = Color3.fromHex("e6b621"), Shoulder = Color3.fromHex("2b2b2b") }
local COUNTRY: { [string]: string } = {
	US = "UNITED STATES", GB = "UNITED KINGDOM", CA = "CANADA", AU = "AUSTRALIA", NZ = "NEW ZEALAND", IE = "IRELAND",
	DE = "GERMANY", FR = "FRANCE", ES = "SPAIN", IT = "ITALY", NL = "NETHERLANDS", BE = "BELGIUM", PT = "PORTUGAL",
	BR = "BRAZIL", MX = "MEXICO", AR = "ARGENTINA", CL = "CHILE", CO = "COLOMBIA", PE = "PERU", PH = "PHILIPPINES",
	JP = "JAPAN", KR = "SOUTH KOREA", IN = "INDIA", ID = "INDONESIA", MY = "MALAYSIA", SG = "SINGAPORE", TH = "THAILAND",
	VN = "VIETNAM", TR = "TURKEY", PL = "POLAND", SE = "SWEDEN", NO = "NORWAY", DK = "DENMARK", FI = "FINLAND",
	RU = "RUSSIA", UA = "UKRAINE", ZA = "SOUTH AFRICA", EG = "EGYPT", SA = "SAUDI ARABIA", AE = "UNITED ARAB EMIRATES",
}
local SETTING_KINDS = { Slider = true, Toggle = true, Picker = true, Stepper = true, Key = true }
-- (2026-11-10) LOBBY (weapon inspect build D2): the template's Footer.Lobby, else a copy of RESET made at bind
local LOBBY_NAME = "Lobby"
local RUNTIME = "SettingsRuntime" -- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) on what the bind made (Destroy removes it)
local LOBBY_SWITCH = "LobbyButton" -- gui attribute: false hides it everywhere (nil / true: shown in a leavable match)
local LOBBY_CONFIRM = "LobbyConfirm" -- gui attribute: false = one press leaves (nil / true: the first press asks LEAVE?, the second leaves)
local LOBBY_POP = { Time = 0.28, Style = "Back", Dir = "Out" } -- it pops in when a match becomes leavable while the screen is up
local TOAST_GAP = 14 -- the SAVE toast ends this far before LOBBY (it slides left, then narrows; no room: as designed)
local TOAST_MIN = 0.75 -- ... never under this share of its designed width
local TOAST_SLIDE = 90 -- board px it may slide left (the version line ends about there)
local VERSION_ROOM = 320 -- touch: canvas px kept for the version line (its longest text); LOBBY nearer than that hides it

----------------------------------------------------------------------------------------------------------- small helpers
local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end
local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end
local function outQuart(u: number): number
	return 1 - (1 - u) ^ 4
end
local function box(x: number, y: number, w: number, h: number): Box
	return { x = x, y = y, w = w, h = h }
end
local function shifted(b: Box, dx: number, dy: number): Box
	return box(b.x + dx, b.y + dy, b.w, b.h)
end
local function scaledAbout(b: Box, cx: number, cy: number, s: number): Box
	return box(cx + (b.x - cx) * s, cy + (b.y - cy) * s, b.w * s, b.h * s)
end
local function scaledCentre(b: Box, s: number): Box
	return scaledAbout(b, b.x + b.w / 2, b.y + b.h / 2, s)
end
local function lerpBox(a: Box, b: Box, u: number): Box
	return box(lerp(a.x, b.x, u), lerp(a.y, b.y, u), lerp(a.w, b.w, u), lerp(a.h, b.h, u))
end
local function lighten(c: Color3, k: number): Color3
	return Color3.new(math.min(1, c.R * k), math.min(1, c.G * k), math.min(1, c.B * k))
end
local function inflate(b: Box, d: number): Box
	return box(b.x - d, b.y - d, b.w + 2 * d, b.h + 2 * d)
end
-- the box (parent px) an authored, scale-only UDim2 describes
local function authored(object: GuiObject, parent: Box): Box
	local p, s, a = object.Position, object.Size, object.AnchorPoint
	local w, h = s.X.Scale * parent.w, s.Y.Scale * parent.h
	return box(parent.x + p.X.Scale * parent.w - a.X * w, parent.y + p.Y.Scale * parent.h - a.Y * h, w, h)
end
-- writes `b` (px of the same space as `parent`) into the object's Position / Size, in scale of its parent
local function put(object: GuiObject, b: Box, parent: Box)
	local a = object.AnchorPoint
	object.Position = UDim2.fromScale((b.x + a.X * b.w - parent.x) / parent.w, (b.y + a.Y * b.h - parent.y) / parent.h)
	object.Size = UDim2.fromScale(b.w / parent.w, b.h / parent.h)
end
-- A one-line text label this screen sizes itself. UiScreens attaches UiScale to the screen before the bind, and its
-- FitLine watch puts every FitLine label back to its "BaseSize" attribute (the imported board size) whenever the
-- label's parent changes size or the screen is shown, so the box written here becomes the label's BaseSize and is
-- re-fitted at once: <= 100 px it is drawn as is, taller at 100 px with UiScale's "BigText" UIScale (4K screens).
-- (Live bug, 2026-11-02 playtest: on touch the Header / Footer frames grow to the canvas and the imported sizes,
-- measured against them, came out ~10x too tall; back on the board the title snapped to its imported 800 px box.)
local function putText(label: GuiObject, b: Box, parent: Box)
	put(label, b, parent)
	if label:IsA("TextLabel") and (label:GetAttribute("FitLine") == true or label:GetAttribute("BaseSize") ~= nil) then
		label:SetAttribute("BaseSize", label.Size)
		UiScale.FitLine(label)
	end
end

local function need(parent: Instance, path: string): Instance
	local current = parent
	for part in string.gmatch(path, "[^%.]+") do
		local child = current:FindFirstChild(part)
		if child == nil then
			error(string.format("%s.%s is missing", current:GetFullName(), part), 0)
		end
		current = child
	end
	return current
end
local function textLabels(holder: Instance?): { TextLabel }
	if holder == nil then
		return {}
	end
	if holder:IsA("TextLabel") then
		return { holder }
	end
	local list = {}
	for _, name in { "Text", "Shadow" } do
		local label = holder:FindFirstChild(name)
		if label ~= nil and label:IsA("TextLabel") then
			table.insert(list, label)
		end
	end
	return list
end
local function setText(holder: Instance?, text: string)
	for _, label in textLabels(holder) do
		label.Text = text
	end
end
local function setTextColor(holder: Instance?, color: Color3)
	local labels = textLabels(holder)
	if labels[1] ~= nil then
		labels[1].TextColor3 = color
	end
end
-- text width per px of font size (FredokaOne), for placing labels whose size changes
local function textWidth(text: string): number
	local ok, size = pcall(function(): Vector2
		return TextService:GetTextSize(text, 100, Enum.Font.FredokaOne, Vector2.new(100000, 1000))
	end)
	return if ok and size.X > 0 then size.X / 100 else #text * 0.62
end
local function frame(name: string, parent: Instance?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(1, 1)
	if parent ~= nil then
		f.Parent = parent
	end
	return f
end
local function findModule(root: Instance?, name: string): ModuleScript?
	if root == nil then
		return nil
	end
	local found = root:FindFirstChild(name, true)
	return if found ~= nil and found:IsA("ModuleScript") then found else nil
end
local function tryRequire(module: Instance?): any
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(function(): any
		return (require :: any)(module)
	end)
	if not ok then
		warn("[SettingsFinal] " .. module:GetFullName() .. " failed to load: " .. tostring(result))
		return nil
	end
	return result
end
-- a design part's visible transparency: hidden imports (1) count as shown (this screen cross-fades them itself)
local function shownBase(value: number): number
	return if value >= 0.99 then 0 else value
end
-- the transparency that shows a part: its picture, its text, else its background
local function fadeProp(part: Instance): string
	if (part:IsA("ImageLabel") or part:IsA("ImageButton")) and (part :: any).Image ~= "" then
		return "ImageTransparency"
	elseif part:IsA("TextLabel") or part:IsA("TextButton") then
		return "TextTransparency"
	end
	return "BackgroundTransparency"
end

----------------------------------------------------------------------------------------------------------- eased values
-- A value that eases to a target over a SettingsMotion spec (hover, SURE?, the ring), a pure function of the clock.
type Anim = { From: number, To: number, At: number, Spec: any }
local function anim(value: number, spec: any): Anim
	return { From = value, To = value, At = -1e9, Spec = spec }
end
local function animGet(a: Anim, t: number): number
	local u = (t - a.At) / a.Spec.Time
	if u >= 1 then
		return a.To
	end
	return lerp(a.From, a.To, SettingsMotion.ease(a.Spec, u))
end
local function animTo(a: Anim, value: number, t: number)
	if a.To == value then
		return
	end
	a.From = animGet(a, t)
	a.To = value
	a.At = t
end
local function animBusy(a: Anim, t: number): boolean
	return t < a.At + a.Spec.Time
end

-- M4 press: down to 0.94 (0.07 s Quad Out) while held, back to 1 with Back Out (0.17 s) after the release
type Press = { DownAt: number, UpAt: number }
local function pressScale(p: Press, t: number): number
	local down = T.Press.Down
	if p.DownAt < -1e8 then
		return 1
	end
	local function downAmount(at: number): number
		return SettingsMotion.ease(down, (at - p.DownAt) / down.Time)
	end
	if p.UpAt < p.DownAt or t < p.UpAt then
		return lerp(1, down.To, downAmount(t))
	end
	local from = lerp(1, down.To, downAmount(p.UpAt))
	local u = (t - p.UpAt) / T.Press.Up.Time
	if u >= 1 then
		return 1
	end
	return lerp(from, 1, SettingsMotion.ease(T.Press.Up, u))
end

----------------------------------------------------------------------------------------------------------- fader
-- A tracking fader: snapshots the live transparencies of its roots (and descendants) when a fade starts, writes
-- base + (1 - base) * (1 - alpha), and takes a value someone else wrote mid-fade (a row changing state) as its new
-- base. Released at alpha 1: the bases are written back exactly and nothing is tracked.
type Prop = { Object: Instance, Name: string, Base: number, Last: number }
type Group = { Name: string, Roots: { Instance }, Props: { Prop }, Active: boolean, Alpha: number }

local function group(name: string, roots: { Instance? }): Group
	local list = {}
	for _, root in roots do
		if root ~= nil then
			table.insert(list, root)
		end
	end
	return { Name = name, Roots = list, Props = {}, Active = false, Alpha = 1 }
end

local function snapshot(g: Group)
	local props: { Prop } = {}
	local function add(object: Instance, name: string, value: number)
		table.insert(props, { Object = object, Name = name, Base = value, Last = value })
	end
	local function record(object: Instance)
		if object:IsA("GuiObject") then
			add(object, "BackgroundTransparency", object.BackgroundTransparency)
			if object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
				add(object, "TextTransparency", (object :: any).TextTransparency)
				add(object, "TextStrokeTransparency", (object :: any).TextStrokeTransparency)
			elseif object:IsA("ImageLabel") or object:IsA("ImageButton") then
				add(object, "ImageTransparency", (object :: any).ImageTransparency)
			end
		elseif object:IsA("UIStroke") then
			add(object, "Transparency", object.Transparency)
		end
	end
	for _, root in g.Roots do
		record(root)
		for _, descendant in root:GetDescendants() do
			record(descendant)
		end
	end
	g.Props = props
	g.Active = true
end

local function setAlpha(g: Group, alpha: number)
	if not g.Active then
		snapshot(g)
	end
	local hidden = 1 - clamp01(alpha)
	for _, p in g.Props do
		local object = p.Object :: any
		local current = object[p.Name]
		if math.abs(current - p.Last) > 1e-4 then
			p.Base = current -- written by its owner mid-fade: fade that instead
		end
		local value = p.Base + (1 - p.Base) * hidden
		object[p.Name] = value
		p.Last = value
	end
	g.Alpha = alpha
end

local function release(g: Group)
	if not g.Active then
		return
	end
	for _, p in g.Props do
		local object = p.Object :: any
		local current = object[p.Name]
		if math.abs(current - p.Last) > 1e-4 then
			p.Base = current
		end
		object[p.Name] = p.Base
	end
	g.Props = {}
	g.Active = false
	g.Alpha = 1
end

local function apply(g: Group, alpha: number)
	if alpha >= 0.9995 then
		release(g)
	else
		setAlpha(g, alpha)
	end
end

-- The screen's own state writes into a faded part (tab art cross-fades, SAVE's glow, SURE?): the new value becomes the
-- part's base directly, so the fader never has to notice it (a write equal to the faded value would be missed).
local function writeBase(g: Group, object: Instance, name: string, value: number)
	if g.Active then
		for _, p in g.Props do
			if p.Object == object and p.Name == name then
				p.Base = value
				local faded = value + (1 - value) * (1 - clamp01(g.Alpha))
				;(object :: any)[name] = faded
				p.Last = faded
				return
			end
		end
	end
	;(object :: any)[name] = value
end

----------------------------------------------------------------------------------------------------------- types
type RowView = {
	View: any,
	Item: Item,
	Kind: string,
	Key: string?,
	Order: number,
	Y: number, -- canvas px (absolute, like the clip box)
	H: number,
	Group: Group,
	Focus: GuiObject?,
	Awake: boolean, -- stepped by the screen until its Step says it is still (ctx.Wake)
	Fold: number,
}

type Page = {
	Index: number,
	Tab: FinalLayout.Tab,
	Frame: Frame,
	Rows: { RowView },
	Content: number, -- canvas px from the clip top to the last row's bottom + 12 (at least the clip height)
	Max: number,
	Scroll: number,
	ScrollFrom: number,
	ScrollTo: number,
	ScrollAt: number,
	ScrollFor: number,
	EnterMode: string, -- "Open" | "Tab" | "Rest"
	EnterAt: number,
	EnterDir: number,
	LeaveAt: number?,
	LeaveDir: number,
}

type Tab = {
	Index: number,
	Button: GuiButton,
	Inactive: GuiObject?,
	Active: GuiObject?,
	Label: GuiObject?,
	Arrow: GuiObject?,
	Glow: GuiObject?,
	Base: { [Instance]: number },
	Boxes: { [Instance]: Box }, -- each part's authored box in tab px
	InactiveTint: Color3?,
	AuthW: number,
	TextW: number,
	LabelRatio: number,
	Hover: Anim,
	Press: Press,
	Group: Group,
	Y: number,
	H: number,
	Dx: number,
}

type Button = { Button: GuiButton, Box: Box, Hover: Anim, Press: Press }

export type SettingsFinal = MenuTypes.Screen & {
	Gui: ScreenGui,
	_app: App,
	_screens: any?,
	[string]: any,
}

local SettingsFinal = {}
-- (2026-11-14, audit client_ui_hud#23; DECISIONS_OVERNIGHT Round 6) a device change (mouse <-> pad) lays the rows out again.
-- true: only once the device has stayed changed for DeviceSettle s, so a flicker that ends on the same device rebuilds
-- nothing (the layout key is the same) and a real switch rebuilds once; false (default) = today: at once, every change
SettingsFinal.SettleDevice = false
SettingsFinal.DeviceSettle = 0.5
-- (2026-11-14, audit client_ui_hud#26; DECISIONS_OVERNIGHT Round 7) phone tap size. true: on a phone LOBBY / RESET / SAVE
-- and BACK are at least PhoneTapPt pt tall (each one's width grows with its height, so the art keeps its shape),
-- PhoneGapPt pt apart, and the list ends above the taller footer; false (default) = today: 109 x 34 pt buttons 6 pt
-- apart, BACK 128 x 40 pt
SettingsFinal.PhoneTap = false
SettingsFinal.PhoneTapPt = 44
SettingsFinal.PhoneGapPt = 8
-- (2026-11-14, audit client_ui_hud#46; DECISIONS_OVERNIGHT Round 7) phone side margin. The ScreenGui is already inside
-- the device's safe area (DeviceSafeInsets). true: a small fixed margin of PhoneEdgePt pt at each side on a phone;
-- false (default) = today: 44 pt (57 canvas px) on top of the safe area, at each side
SettingsFinal.PhoneEdge = false
SettingsFinal.PhoneEdgePt = 12

----------------------------------------------------------------------------------------------------------- new
function SettingsFinal.new(app: App, parent: Frame, gui: ScreenGui, screens: any?): SettingsFinal
	if gui:GetAttribute("SettingsBound") == true then
		error("the SettingsScreen clone is already bound", 0)
	end
	-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) the template as authored, before this bind changes anything
	local restoreSnap = UiRestore.capture(gui)
	local screenFrame = need(gui, "Screen") :: Frame
	local board = need(screenFrame, "Board") :: Frame
	local panel = need(board, "Panel") :: GuiObject
	local header = need(board, "Header") :: GuiObject
	local title = need(header, "Title") :: GuiObject
	local list = need(board, "List") :: GuiObject
	local protoHolder = need(list, "Prototypes")
	local footer = need(board, "Footer") :: GuiObject
	local reset = need(footer, "Reset") :: GuiButton
	local save = need(footer, "Save") :: GuiButton
	-- (2026-11-10) LOBBY: the template's own part, else a copy of RESET (the same art), made before anything is bound
	local lobbyFound = footer:FindFirstChild(LOBBY_NAME)
	local lobby: GuiButton
	local lobbyMade = false
	if lobbyFound ~= nil and lobbyFound:IsA("GuiButton") then
		lobby = lobbyFound
	else
		lobby = reset:Clone()
		lobby.Name = LOBBY_NAME
		lobby.ZIndex = math.max(1, reset.ZIndex - 1) -- under RESET, whose pad glyph sits on this corner
		lobby.Parent = footer
		lobbyMade = true
	end
	lobby.Visible = false
	local back = need(board, "Back") :: GuiButton
	local rail = need(board, "Rail") :: GuiObject
	local tabButtons = {
		need(rail, "TabGeneral") :: GuiButton,
		need(rail, "TabAudio") :: GuiButton,
		need(rail, "TabGraphics") :: GuiButton,
		need(rail, "TabControls") :: GuiButton,
	}
	local protos: { [string]: Instance } = {}
	for kind, name in { Slider = "SliderRow", Toggle = "ToggleRow", Picker = "PickerRow", Key = "KeyRow", Header = "HeaderRow", Preview = "PreviewRow" } do
		protos[kind] = need(protoHolder, name)
	end
	protos.Stepper = protos.Picker

	-- prototypes leave the template: detached copies, made before the screen is ever shown
	local copies: { [string]: Instance } = {}
	for kind, proto in protos do
		local copy = proto:Clone()
		if copy:IsA("GuiObject") then
			copy.Visible = true
		end
		copies[kind] = copy
	end
	protoHolder.Parent = nil

	local root = frame("Settings", parent) -- the facade's canvas holder (the panel itself is the ScreenGui)
	root.Visible = false

	local self: any = setmetatable({
		Id = "Settings",
		Root = root,
		Gui = gui,
		Show = SettingsFinal.Show,
		Hide = SettingsFinal.Hide,
		Layout = SettingsFinal.Layout,
		Step = SettingsFinal.Step,
		DefaultFocus = SettingsFinal.DefaultFocus,
		HandleBack = nil,
		HandleAdjust = SettingsFinal.HandleAdjust,
		HandleTab = SettingsFinal.HandleTab,
		Destroy = SettingsFinal.Destroy,
		_app = app,
		_screens = screens,
		_screen = screenFrame,
		_board = board,
		_background = screenFrame:FindFirstChild("Background"),
		_fades = board:FindFirstChild("Fades"),
		_panel = panel,
		_panelSplats = board:FindFirstChild("PanelSplats"),
		_borderSplat = board:FindFirstChild("BorderSplat"),
		_header = header,
		_title = title,
		_subtitle = header:FindFirstChild("Subtitle"),
		_divider = header:FindFirstChild("Divider"),
		_list = list,
		_protos = copies,
		_scrollbar = board:FindFirstChild("ScrollBar"),
		_footer = footer,
		_version = footer:FindFirstChild("Version"),
		_resetButton = reset,
		_saveButton = save,
		_sureArt = reset:FindFirstChild("SureArt"),
		_resetLabel = reset:FindFirstChild("Label"),
		_saveGlow = save:FindFirstChild("Glow", true),
		_lobbyButton = lobby,
		_lobbyMade = lobbyMade,
		_lobbyArt = lobby:FindFirstChild("Art"),
		_lobbySureArt = lobby:FindFirstChild("SureArt"),
		_lobbyLabel = lobby:FindFirstChild("Label"),
		_lobbyShown = false,
		_lobbyForce = false,
		_lobbyTone = "Idle",
		_lobbyShakeAt = -1e9,
		_lobbyPopAt = nil,
		_leave = QuitModel.newLeave(),
		_back = back,
		_backLabel = back:FindFirstChild("Label"),
		_rail = rail,
		_selSplat = rail:FindFirstChild("SelectedSplat"),
		_tabs = {},
		_pages = {},
		_rowsByView = {},
		_connections = {},
		_rowConnections = {},
		_auth = {},
		_base = {},
		_tab = 1,
		_phase = "closed",
		_openAt = math.huge,
		_openEnd = 1.5,
		_closeAt = -1e9,
		_presentAt = nil,
		_bgUnder = false,
		_switch = nil,
		_splatTab = 1,
		_splatPrev = 1,
		_splatAt = math.huge,
		_splatLanded = true,
		_openFlashed = true,
		_toastAt = nil,
		_armedAt = -1e9,
		_serial = 0,
		_heartbeat = nil,
		_busyUntil = -1e9,
		_inkUntil = -1e9,
		_inkBusy = false,
		_frozen = nil,
		_hoverRow = nil,
		_hoverCtl = nil,
		_focus = nil,
		_ringFrom = nil,
		_ringAt = -1e9,
		_ringKey = nil,
		_ringOnAt = math.huge,
		_deviceOverride = nil,
		_tenFootOverride = nil,
		_viewOverride = nil,
		_layoutKey = nil,
		_padBound = false,
		_country = nil,
		_versionAt = -1e9,
		_lastCanvasY = 0,
	}, { __index = SettingsFinal })

	-- optional builds of the other sessions (feature detected): FinalRows / SettingsInk, else the stand-ins
	local model = Menus:FindFirstChild("Model")
	self._rowsModule = tryRequire(if model ~= nil then model:FindFirstChild("FinalRows") else nil) or StandIn.Rows
	self._inkModule = tryRequire(if model ~= nil then model:FindFirstChild("SettingsInk") else nil)
	local playerScripts = if Players.LocalPlayer ~= nil then Players.LocalPlayer:FindFirstChild("PlayerScripts") else nil
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	self._keyBinds = tryRequire(findModule(if shared ~= nil then shared:FindFirstChild("Input") else nil, "KeyBinds"))
	self._keyBindsController = tryRequire(findModule(playerScripts, "KeyBindsController"))
	-- (2026-11-12, audit client_ui_hud#30) found once and handed to every row (ctx.Audio / ctx.CrosshairPreview, FinalRows'
	-- optional fields): a volume release / nudge no longer searches all of PlayerScripts; nil keeps FinalRows' own search
	self._audio = tryRequire(findModule(playerScripts, "AudioController"))
	self._crosshairPreview = tryRequire(findModule(playerScripts, "CrosshairPreview"))
	local uiFx = tryRequire(findModule(if playerScripts ~= nil then playerScripts:FindFirstChild("Client") else nil, "UiFx"))
	self._uiFx = uiFx

	self:_bindTemplate(tabButtons)
	self:_buildRuntimeParts()
	self:_wireButtons()
	self:_wireInput()
	-- (2026-11-12, audit client_ui_hud#47) the dev bridge only in Studio (playtests, specs, previews), like Menus' DevBridge
	if RunService:IsStudio() then
		self:_installBridge()
	end
	gui:SetAttribute("SettingsBound", true)
	self:_relayout(true)
	-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) what the bind made carries RUNTIME (Destroy)
	UiRestore.markNew(restoreSnap, RUNTIME)
	self._restore = restoreSnap
	return self :: SettingsFinal
end

-- Reads the template's authored geometry (board px) and prepares the tabs.
function SettingsFinal._bindTemplate(self: any, tabButtons: { GuiButton })
	local boardBox = box(0, 0, BOARD_W, BOARD_H)
	local auth = self._auth
	local function remember(object: Instance?, parentBox: Box): Box?
		if object == nil or not object:IsA("GuiObject") then
			return nil
		end
		local b = authored(object, parentBox)
		auth[object] = b
		return b
	end
	for _, name in { "Fades", "PanelSplats", "Panel", "BorderSplat", "Header", "List", "ScrollBar", "Footer", "Back", "Rail" } do
		remember(self._board:FindFirstChild(name), boardBox)
	end
	if self._panelSplats ~= nil and not self._panelSplats:IsA("GuiObject") then
		auth[self._panelSplats] = boardBox -- a Folder: its splats are placed on the board
	end
	local headerBox = auth[self._header]
	for _, child in { self._title, self._subtitle, self._divider } do
		remember(child, headerBox)
	end
	local footerBox = auth[self._footer]
	for _, child in { self._version, self._resetButton, self._saveButton } do
		remember(child, footerBox)
	end
	-- LOBBY: its authored box, or (a copy of RESET) RESET's, one button and the footer's own gap further left
	if self._lobbyMade then
		local rb, sb = auth[self._resetButton] :: Box, auth[self._saveButton] :: Box
		auth[self._lobbyButton] = shifted(rb, -(rb.w + (sb.x - (rb.x + rb.w))), 0)
	else
		remember(self._lobbyButton, footerBox)
	end
	setText(self._lobbyLabel, "LOBBY")
	if self._panelSplats ~= nil then
		for _, splat in self._panelSplats:GetChildren() do
			if splat:IsA("GuiObject") then
				remember(splat, auth[self._panelSplats])
			end
		end
	end
	-- text holders this screen resizes keep their box height per px of font size
	self._titleRatio = (auth[self._title] :: Box).h / 49
	self._subtitleRatio = if self._subtitle ~= nil then (auth[self._subtitle] :: Box).h / 17 else 1.21
	for _, holder in { self._title, self._subtitle } do
		for _, label in textLabels(holder) do
			label.TextXAlignment = Enum.TextXAlignment.Left
		end
	end

	local railBox = auth[self._rail] :: Box
	local labelOffset: { [string]: number } = {}
	for index, button in tabButtons do
		local tabBox = authored(button, railBox)
		local inactiveArt = button:FindFirstChild("Inactive") :: GuiObject?
		local activeArt = button:FindFirstChild("Active") :: GuiObject?
		-- the import authors every tab frame at the open height and hides the state it isn't in
		local activeAuthored = if activeArt ~= nil and inactiveArt ~= nil then activeArt.Visible and not inactiveArt.Visible else tabBox.h > (TAB_IN_H + TAB_ACT_H) / 2
		local tab: Tab = {
			Index = index,
			Button = button,
			Inactive = button:FindFirstChild("Inactive") :: GuiObject?,
			Active = button:FindFirstChild("Active") :: GuiObject?,
			Label = button:FindFirstChild("Label") :: GuiObject?,
			Arrow = button:FindFirstChild("Arrow") :: GuiObject?,
			Glow = button:FindFirstChild("Glow", true) :: GuiObject?,
			Base = {},
			Boxes = {},
			AuthW = TAB_W,
			TextW = textWidth(FinalLayout.Tabs[index].Label),
			LabelRatio = 1.25,
			Hover = anim(0, T.Hover),
			Press = { DownAt = -1e9, UpAt = -1e9 },
			Group = group("Tab" .. index, { button }),
			Y = 0,
			H = TAB_IN_H,
			Dx = 0,
		}
		local tabPx = box(0, 0, tabBox.w, tabBox.h)
		tab.AuthW = tabBox.w
		tab.Boxes = {}
		if tab.Label ~= nil then
			-- the label box is 1.155 x the font size tall (FredokaOne); its centre sits a little below the tab's middle
			local size = if activeAuthored then TAB_ACT_S else TAB_IN_S
			local lb = authored(tab.Label :: GuiObject, tabPx)
			tab.LabelRatio = lb.h / size
			local stateH = if activeAuthored then TAB_ACT_H else TAB_IN_H
			labelOffset[if activeAuthored then "Active" else "Inactive"] = (lb.y + lb.h / 2 - stateH / 2) / size
			for _, label in textLabels(tab.Label) do
				label.TextXAlignment = Enum.TextXAlignment.Center
			end
		end
		local inactive = tab.Inactive
		if inactive ~= nil then
			-- the dark art is white tinted grey: hover lightens the tint (M3, the preview's brightness 1 + 1.3)
			tab.InactiveTint = if inactive:IsA("ImageLabel") and inactive.Image ~= "" then inactive.ImageColor3 else inactive.BackgroundColor3
		end
		for _, part in { tab.Inactive, tab.Active, tab.Arrow, tab.Glow } do
			if part ~= nil then
				tab.Boxes[part] = authored(part, tabPx) -- tab px (the art's own framing, measured from the import)
				part.Visible = true
				tab.Base[part] = shownBase((part :: any)[fadeProp(part)])
			end
		end
		self._tabs[index] = tab
	end
	self._labelOffset = { Active = labelOffset.Active or 0.07, Inactive = labelOffset.Inactive or 0.07 }
	local splat = self._selSplat :: GuiObject?
	if splat ~= nil then
		self._splatBase = if splat:IsA("ImageLabel") then shownBase(splat.ImageTransparency) else 0
		splat.Rotation = T.SelectedSplat.Rotation
	end
	local sure = self._sureArt :: GuiObject?
	if sure ~= nil then
		local property = fadeProp(sure)
		self._sureBase = shownBase((sure :: any)[property])
		;(sure :: any)[property] = 1
		sure.Visible = true
	end
	local glow = self._saveGlow :: GuiObject?
	if glow ~= nil then
		self._glowRest = (glow :: any)[fadeProp(glow)]
	end
	local bar = self._scrollbar :: GuiObject?
	if bar ~= nil then
		self._barBase = (bar :: any)[fadeProp(bar)]
	end
	local resetArt = self._resetButton:FindFirstChild("Art") :: GuiObject?
	if resetArt ~= nil then
		self._resetArt = resetArt
		self._resetTint = if resetArt:IsA("ImageLabel") and resetArt.Image ~= "" then resetArt.ImageColor3 else resetArt.BackgroundColor3
	end
	-- LOBBY wears RESET's looks: the red art (SureArt) while it asks or leaves, the grey art's tint for hover
	local lobbySure = self._lobbySureArt :: GuiObject?
	if lobbySure ~= nil then
		local property = fadeProp(lobbySure)
		self._lobbySureBase = shownBase((lobbySure :: any)[property])
		;(lobbySure :: any)[property] = 1
		lobbySure.Visible = true
	end
	local lobbyArt = self._lobbyArt :: GuiObject?
	if lobbyArt ~= nil then
		self._lobbyTint = if lobbyArt:IsA("ImageLabel") and lobbyArt.Image ~= "" then lobbyArt.ImageColor3 else lobbyArt.BackgroundColor3
	end

	-- fade groups (every faded part in exactly one group; rows have their own)
	local covered: { [Instance]: boolean } = {}
	local function g(name: string, roots: { Instance? }): Group
		for _, r in roots do
			if r ~= nil then
				covered[r] = true
			end
		end
		return group(name, roots)
	end
	self._gBg = g("Background", { self._background })
	self._gFades = g("Fades", { self._fades })
	self._gPanel = g("Panel", { self._panel, self._panelSplats, self._borderSplat, self._divider })
	self._gHead = g("Header", { self._title, self._subtitle })
	-- copies of the title / subtitle that show the page being left during a tab switch (made at rest, now)
	local outParts, outCopies = {}, {}
	for _, source in { self._title, self._subtitle } do
		if source ~= nil then
			local copy = source:Clone()
			copy.Name = source.Name .. "Out"
			copy.Visible = false
			copy.Parent = source.Parent
			table.insert(outParts, { Source = source, Copy = copy })
			table.insert(outCopies, copy)
		end
	end
	self._headOut = { Parts = outParts, Group = group("HeaderOut", outCopies) }
	self._gBack = g("Back", { self._back })
	self._gFooter = g("Footer", { self._footer })
	for _, tab in self._tabs do
		covered[tab.Button] = true
	end
	for _, known in { self._header, self._list, self._rail, self._scrollbar } do
		covered[known] = true
	end
	local rest = {}
	for _, child in self._board:GetChildren() do
		if child:IsA("GuiObject") and not covered[child] then
			table.insert(rest, child)
		end
	end
	for _, child in self._screen:GetChildren() do
		if child:IsA("GuiObject") and child ~= self._board and not covered[child] then
			table.insert(rest, child)
		end
	end
	self._gRest = group("Rest", rest)
end

-- Parts the template doesn't have: the scroller, soft edges, toast, focus ring, pad glyphs, ink layers, UIScales.
function SettingsFinal._buildRuntimeParts(self: any)
	local board, list = self._board, self._list
	list.ClipsDescendants = true
	local scroller = Instance.new("ScrollingFrame")
	scroller.Name = "Scroller"
	scroller.AnchorPoint = Vector2.new(0.5, 0.5)
	scroller.Position = UDim2.fromScale(0.5, 0.5)
	scroller.Size = UDim2.fromScale(1, 1)
	scroller.BackgroundTransparency = 1
	scroller.BorderSizePixel = 0
	scroller.ScrollBarThickness = 0
	scroller.ScrollingDirection = Enum.ScrollingDirection.Y
	scroller.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
	scroller.CanvasSize = UDim2.fromScale(1, 1)
	scroller.ScrollingEnabled = false
	scroller.Selectable = false
	scroller.ZIndex = 1
	scroller.Parent = list
	self._scroller = scroller

	local function edge(name: string, color: Color3, top: boolean): Frame
		local f = frame(name, list)
		f.BackgroundColor3 = color
		f.BackgroundTransparency = 1
		f.ZIndex = 5
		f.Visible = false
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = 90
		gradient.Transparency = if top
			then NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
			else NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) })
		gradient.Parent = f
		return f
	end
	self._edgeTop = edge("EdgeTop", EDGE_TOP, true)
	self._edgeBottom = edge("EdgeBottom", EDGE_BOTTOM, false)

	-- Board scale: TV safe area x0.92 and the close's dry (x0.85 / x0.985)
	local scale = Instance.new("UIScale")
	scale.Name = "FinalScale"
	scale.Parent = board
	self._boardScale = scale

	-- the toast (M11 / I9): a green banner in the footer's empty middle (the picker's selected art, else drawn)
	local toast = frame("Toast", board)
	toast.ZIndex = 40
	toast.Visible = false
	local toastScale = Instance.new("UIScale")
	toastScale.Parent = toast
	local selected = self._protos.Picker:FindFirstChild("OptionSelected", true)
	local art: GuiObject
	if selected ~= nil and selected:IsA("ImageLabel") and selected.Image ~= "" then
		art = selected:Clone()
		for _, child in art:GetChildren() do
			if not child:IsA("UICorner") and not child:IsA("UIStroke") then
				child:Destroy()
			end
		end
		art.Name = "Art"
	else
		art = frame("Art")
		art.BackgroundTransparency = 0
		art.BackgroundColor3 = C.Green
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.3, 0)
		corner.Parent = art
	end
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.Position = UDim2.fromScale(0.5, 0.5)
	art.Size = if art:IsA("ImageLabel") then UDim2.fromScale(171 / 140.99, 86 / 56) else UDim2.fromScale(1, 1)
	art.ZIndex = 40
	art.Parent = toast
	local toastLabel = Instance.new("TextLabel")
	toastLabel.Name = "Label"
	toastLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	toastLabel.Position = UDim2.fromScale(0.5, 0.5)
	toastLabel.Size = UDim2.fromScale(0.92, 0.5)
	toastLabel.BackgroundTransparency = 1
	toastLabel.Font = Enum.Font.FredokaOne
	toastLabel.TextScaled = true
	toastLabel.TextColor3 = WHITE
	toastLabel.Text = ""
	toastLabel.ZIndex = 41
	toastLabel.Parent = toast
	self._toast, self._toastScale, self._toastLabel = toast, toastScale, toastLabel
	self._gToast = group("Toast", { toast })

	-- the pad focus ring (E9: white 4 px + a green glow), gliding between targets (M14)
	local ring = frame("FocusRing", board)
	ring.ZIndex = 45
	ring.Visible = false
	local glow = frame("Glow", ring)
	glow.ZIndex = 44
	local glowStroke = Instance.new("UIStroke")
	glowStroke.Color = C.Green
	glowStroke.Thickness = 10
	glowStroke.Transparency = 0.55
	glowStroke.Parent = glow
	local glowCorner = Instance.new("UICorner")
	glowCorner.CornerRadius = UDim.new(0, 14)
	glowCorner.Parent = glow
	local stroke = Instance.new("UIStroke")
	stroke.Color = WHITE
	stroke.Thickness = 4
	stroke.Parent = ring
	local ringCorner = Instance.new("UICorner")
	ringCorner.CornerRadius = UDim.new(0, 12)
	ringCorner.Parent = ring
	self._ring, self._ringStroke, self._ringGlow = ring, stroke, glowStroke

	-- pad glyphs (PLAN §6): LB / RB round the rail, B on BACK, X on RESET, Y on SAVE
	local function glyph(name: string, text: string, color: Color3, parent: Instance, square: boolean): Frame
		local g = frame("Glyph" .. name, parent)
		g.BackgroundTransparency = 0
		g.BackgroundColor3 = color
		g.ZIndex = 30
		g.Visible = false
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(if square then 0.25 else 0.5, 0)
		corner.Parent = g
		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.52)
		label.Size = UDim2.fromScale(0.8, 0.6)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextColor3 = WHITE
		label.Text = text
		label.ZIndex = 31
		label.Parent = g
		return g
	end
	self._glyphs = {
		LB = glyph("LB", "LB", PAD_COLORS.Shoulder, board, true),
		RB = glyph("RB", "RB", PAD_COLORS.Shoulder, board, true),
		B = glyph("B", "B", PAD_COLORS.B, self._back, false),
		X = glyph("X", "X", PAD_COLORS.X, self._resetButton, false),
		Y = glyph("Y", "Y", PAD_COLORS.Y, self._saveButton, false),
	}

	-- the selected-tab splat is cut at the board's left edge like Figma's "Board Clip" (it shows on 21:9 and a TV)
	local splat = self._selSplat
	if splat ~= nil then
		local clip = frame("SplatClip", self._rail)
		clip.ClipsDescendants = true
		clip.ZIndex = (splat :: GuiObject).ZIndex
		splat.Parent = clip
		self._splatClip = clip
	end

	-- ink: SettingsInk's layer (on top of the board) and the selected-tab splat's droplets
	local inkLayer = frame("InkLayer", board)
	inkLayer.ZIndex = 60
	inkLayer:SetAttribute("InkSplatFx", true)
	self._inkLayer = inkLayer
	self._inkOn = SettingsMotion.InkFx ~= false and self.Gui:GetAttribute("InkFx") ~= false
	if self._inkOn then
		local made = nil
		if self._inkModule ~= nil and type(self._inkModule.new) == "function" then
			local ok, ink = pcall(self._inkModule.new, inkLayer, {
				Size = 0.6,
				Reduced = false,
				Clock = function(): number
					return self:_now()
				end,
				-- screen px per design px: the board's 1080 on PC / TV, the canvas height on touch
				Pixel = function(): number
					local h = self._board.AbsoluteSize.Y
					return if h > 0 then h / self._L.H else 1
				end,
			})
			made = if ok then ink else nil
			if not ok then
				warn("[SettingsFinal] SettingsInk.new failed: " .. tostring(ink))
			end
		end
		self._ink = made or StandIn.ink(inkLayer, nil)
	end
	if SettingsMotion.CornerSplats == false then
		for _, part in { self._panelSplats, self._borderSplat } do
			if part ~= nil then
				part.Visible = false
			end
		end
	end

	-- the native selection highlight is replaced by the focus ring
	local blank = Instance.new("Frame")
	blank.Name = "NoSelectionImage"
	blank.BackgroundTransparency = 1
	blank.Size = UDim2.fromScale(0, 0)
	self._blank = blank
	for _, object in { self._back, self._resetButton, self._saveButton, self._lobbyButton } do
		object.SelectionImageObject = blank
	end
	for _, tab in self._tabs do
		tab.Button.SelectionImageObject = blank
	end
end

----------------------------------------------------------------------------------------------------------- device / layout
function SettingsFinal._device(self: any): string
	return self._deviceOverride or self._app.GetDevice()
end

function SettingsFinal._tenFoot(self: any): boolean
	if self._tenFootOverride ~= nil then
		return self._tenFootOverride
	end
	local ok, tv = pcall(function(): boolean
		return GuiService:IsTenFootInterface()
	end)
	return ok and tv == true
end

-- The screen's size in GUI px (the Viewport override in previews).
function SettingsFinal._screenSize(self: any): Vector2
	local view = self._viewOverride
	if view ~= nil then
		return view
	end
	local size = self.Gui.AbsoluteSize
	if size.X < 2 or size.Y < 2 then
		local camera = workspace.CurrentCamera
		size = if camera ~= nil then camera.ViewportSize else Vector2.new(1920, 1080)
	end
	return size
end

-- PLAN §6: the board (PC, ultrawide, console) or the touch layouts (D13), from the preview's touchGeom.
function SettingsFinal._computeLayout(self: any): any
	local device = self:_device()
	local size = self:_screenSize()
	local tv = device == "Gamepad" and self:_tenFoot()
	if device ~= "Touch" then
		local L: any = {
			Mode = "Board", Device = device, TenFoot = tv, W = BOARD_W, H = BOARD_H, RowScale = 1,
			BoardScale = if tv then TV_SCALE else 1, HideDesc = false,
			Panel = PANEL,
			List = BOARD_LIST,
			Rail = BOARD_RAIL,
			Toast = box(TOAST_BOARD.x, TOAST_BOARD.y, TOAST_BOARD.w, TOAST_BOARD.h),
			Px = math.min(size.X / BOARD_W, size.Y / BOARD_H),
		}
		L.Key = "Board|" .. device
		return L
	end
	local phone = size.Y < PHONE_PT
	local k = if phone then PHONE_K else TABLET_H / math.max(size.Y, 1)
	local W, H = size.X * k, size.Y * k
	local safe, railW, tabGap = if phone then 57 else 30, if phone then 208 else 290, if phone then 8 else 14
	-- (2026-11-14, audit client_ui_hud#46) PhoneEdge: a small fixed margin inside the safe-area ScreenGui
	local edge = phone and SettingsFinal.PhoneEdge == true
	if edge then
		safe = SettingsFinal.PhoneEdgePt * PHONE_K
	end
	local kt = railW / TAB_W
	local panelX = safe + railW + (if phone then 18 else 20)
	local panelY = if phone then 14 else 22
	local P = box(panelX, panelY, W - safe - panelX, H - 2 * panelY)
	local list = if phone
		then { x = P.x + 14, w = P.w - 28, rowH = 72, gap = 8, top = P.y + 70, clipTop = P.y + 64, clipBottom = P.y + P.h - 68, headerH = 40, previewH = 120 }
		else { x = P.x + 16, w = P.w - 32, rowH = 76, gap = 10, top = P.y + 116, clipTop = P.y + 108, clipBottom = P.y + P.h - 80, headerH = 40, previewH = 120 }
	local bk = if phone then { w = 141.6, h = 44.5 } else { w = 159, h = 50 }
	-- (2026-11-14, audit client_ui_hud#26) PhoneTap: on a phone the footer buttons and BACK are at least PhoneTapPt tall
	-- (the width follows the height), PhoneGapPt apart, and the list's clip ends above them (today's 10.5 px gap)
	local tap = phone and SettingsFinal.PhoneTap == true
	local gapB = if phone then 8 else 10
	local backH = 52
	if tap then
		local tapH = SettingsFinal.PhoneTapPt * PHONE_K
		if bk.h < tapH then
			bk = { w = bk.w * tapH / bk.h, h = tapH }
		end
		backH = math.max(backH, tapH)
		gapB = math.max(gapB, SettingsFinal.PhoneGapPt * PHONE_K)
		-- RESET and SAVE always fit side by side (a very small phone narrows them; with LOBBY the three share the row)
		bk.w = math.min(bk.w, (P.w - 2 * 22 - gapB) / 2)
	end
	local by = P.y + P.h - (if phone then 13 else 20) - bk.h
	local sx = P.x + P.w - (if phone then 22 else 24) - bk.w
	if tap then
		list.clipBottom = math.min(list.clipBottom, by - 10.5)
	end
	local L: any = {
		Mode = if phone then "Phone" else "Tablet", Device = device, TenFoot = false, W = W, H = H,
		RowScale = if phone then 0.82 else 0.86, BoardScale = 1, HideDesc = W < 1000,
		Panel = P,
		List = list,
		Rail = { x = safe, w = railW, top = if phone then 74 else 112, gap = tabGap, k = kt },
		Head = if phone
			then { tx = P.x + 24, ty = P.y + 14, ts = 30, sub = false, dx = P.x + 22, dy = P.y + 58, dw = P.w - 44 }
			else { tx = P.x + 26, ty = P.y + 20, ts = 40, sub = true, sx = P.x + 28, sy = P.y + 70, ss = 16, dx = P.x + 24, dy = P.y + 100, dw = P.w - 48 },
		Reset = box(sx - gapB - bk.w, by, bk.w, bk.h),
		Save = box(sx, by, bk.w, bk.h),
		Lobby = box(sx - 2 * (gapB + bk.w), by, bk.w, bk.h), -- (2026-11-10) left of RESET, the same gap
		Version = if phone then nil else { x = P.x + 28, y = P.y + P.h - 44, s = 14 },
		Back = if phone then box(safe, H - 14 - backH, 166 * backH / 52, backH) else box(safe, H - 24 - 62, 197, 62),
		Toast = box(P.x + 22, by + (bk.h - 48) / 2, 330, 48),
		Px = 1 / k,
	}
	-- (2026-11-10) a phone too narrow for LOBBY, RESET and SAVE side by side (under ~635 pt wide): while LOBBY shows, the
	-- three share the panel's width evenly, SAVE keeping its right edge
	local gap3 = gapB -- (2026-11-14) PhoneTap's gap when on (off: 8 on a phone, 10 on a tablet, as before)
	local right3, room3 = sx + bk.w, P.w - 2 * (if phone then 22 else 24)
	if 3 * bk.w + 2 * gap3 > room3 then
		local w3 = (room3 - 2 * gap3) / 3
		L.Squeeze = {
			Lobby = box(right3 - 3 * w3 - 2 * gap3, by, w3, bk.h),
			Reset = box(right3 - 2 * w3 - gap3, by, w3, bk.h),
			Save = box(right3 - w3, by, w3, bk.h),
		}
	end
	L.Key = L.Mode .. "|" .. device .. "|" .. tostring(L.HideDesc)
	if edge then
		L.Key ..= "|edge" -- (2026-11-14, Round 7) PhoneEdge on: the rows are wider
	end
	if tap then
		L.Key ..= "|tap" -- (2026-11-14, Round 7) PhoneTap on: the list ends higher
	end
	return L
end

-- Lays the screen out for the device / size; rebuilds the rows when their set or look changes.
function SettingsFinal._relayout(self: any, force: boolean?)
	local L = self:_computeLayout()
	local rebuild = force == true or L.Key ~= self._layoutKey
	self._L = L
	self._layoutKey = L.Key
	-- the view override (previews): the screen box is that size, scaled down to fit the real screen
	local view = self._viewOverride
	if view ~= nil then
		local real = self.Gui.AbsoluteSize
		local fit = if real.X > 2 and real.Y > 2 then math.min(1, real.X / view.X, real.Y / view.Y) else 1
		self._screen.Size = UDim2.fromOffset(view.X, view.Y)
		local viewScale = self._screen:FindFirstChild("ViewScale") :: UIScale?
		if viewScale == nil then
			local made = Instance.new("UIScale")
			made.Name = "ViewScale"
			made:SetAttribute(RUNTIME, true) -- (2026-11-14) a preview's scale: Destroy removes it
			made.Parent = self._screen
			viewScale = made
		end
		(viewScale :: UIScale).Scale = fit
	else
		self._screen.Size = UDim2.fromScale(1, 1)
		local viewScale = self._screen:FindFirstChild("ViewScale")
		if viewScale ~= nil then
			viewScale:Destroy()
		end
	end
	self:_applyStatic()
	if rebuild then
		self:_buildPages()
	end
	self:_chain()
	if self._phase ~= "closed" then
		self:_render(self:_now())
	end
end

-- The static placement of the template parts for the current layout (motion offsets come in _render).
function SettingsFinal._applyStatic(self: any)
	local L = self._L
	local auth = self._auth
	local board = self._board
	local aspect = self._aspect or board:FindFirstChildOfClass("UIAspectRatioConstraint")
	self._aspect = aspect
	local touch = L.Mode ~= "Board"
	if aspect ~= nil then
		aspect.Parent = if touch then nil else board
	end
	local canvas = box(0, 0, L.W, L.H)
	self._canvas = canvas
	-- the parts the touch layouts move: from their board boxes, mapped to the touch panel (the preview's rules)
	local P = L.Panel
	local sx, sy = P.w / PANEL.w, P.h / PANEL.h
	local spk = math.min(sx, sy)
	local function mapPanel(b: Box): Box -- panel art: stretched with the panel
		return box(P.x + (b.x - PANEL.x) * sx, P.y + (b.y - PANEL.y) * sy, b.w * sx, b.h * sy)
	end
	local function mapCorner(b: Box): Box -- a splat: kept at its nearest panel corner, x spk
		local cx, cy = b.x + b.w / 2, b.y + b.h / 2
		local left = cx < PANEL.x + PANEL.w / 2
		local top = cy < PANEL.y + PANEL.h / 2
		local ox = if left then PANEL.x else PANEL.x + PANEL.w
		local oy = if top then PANEL.y else PANEL.y + PANEL.h
		local nx = if left then P.x else P.x + P.w
		local ny = if top then P.y else P.y + P.h
		local w, h = b.w * spk, b.h * spk
		return box(nx + (cx - ox) * spk - w / 2, ny + (cy - oy) * spk - h / 2, w, h)
	end
	local boxes: { [Instance]: Box } = {}
	self._boxes = boxes
	local function at(object: GuiObject?, b: Box?)
		if object ~= nil and b ~= nil then
			boxes[object] = b
		end
	end
	if not touch then
		for object, b in auth do
			boxes[object] = b
		end
	else
		at(self._fades, canvas)
		at(self._panel, mapPanel(auth[self._panel]))
		if self._panelSplats ~= nil then
			at(self._panelSplats, canvas)
			for _, splat in self._panelSplats:GetChildren() do
				if auth[splat] ~= nil then
					at(splat, mapCorner(auth[splat]))
				end
			end
		end
		at(self._borderSplat, if self._borderSplat ~= nil then mapCorner(auth[self._borderSplat]) else nil)
		at(self._header, canvas)
		at(self._footer, canvas)
		at(self._rail, box(L.Rail.x, L.Rail.top, L.Rail.w, 400))
		at(self._back, L.Back)
		-- (2026-11-10) on a narrow phone the three share the width while LOBBY shows (L.Squeeze)
		local three = if self._lobbyShown and L.Squeeze ~= nil then L.Squeeze else L
		at(self._resetButton, three.Reset)
		at(self._saveButton, three.Save)
		at(self._lobbyButton, three.Lobby)
		local H = L.Head
		at(self._title, box(H.tx, H.ty, H.dw, H.ts * self._titleRatio))
		if self._subtitle ~= nil then
			at(self._subtitle, if H.sub then box(H.sx, H.sy, H.dw, H.ss * self._subtitleRatio) else nil)
		end
		at(self._divider, box(H.dx, H.dy, H.dw, 1.92))
		if self._version ~= nil and L.Version ~= nil then
			at(self._version, box(L.Version.x, L.Version.y, 600, L.Version.s * 1.25))
		end
	end
	-- board title / subtitle: wide boxes (left aligned) so every page's words fit at the design size
	if not touch then
		local tb = auth[self._title] :: Box
		at(self._title, box(tb.x, tb.y, PANEL.x + PANEL.w - 32 - tb.x, tb.h))
		if self._subtitle ~= nil then
			local sb = auth[self._subtitle] :: Box
			at(self._subtitle, box(sb.x, sb.y, PANEL.x + PANEL.w - 32 - sb.x, sb.h))
		end
	end
	-- write the static ones
	local parentOf = function(object: Instance): Box
		local parent = object.Parent
		if parent == board then
			return canvas
		end
		return boxes[parent :: Instance] or canvas
	end
	for _, object in { self._fades, self._panelSplats, self._panel, self._borderSplat, self._header, self._footer, self._rail } do
		if object ~= nil and object:IsA("GuiObject") and boxes[object] ~= nil then
			put(object, boxes[object], canvas)
		end
	end
	if self._panelSplats ~= nil then
		for _, splat in self._panelSplats:GetChildren() do
			if splat:IsA("GuiObject") and boxes[splat] ~= nil then
				put(splat, boxes[splat], boxes[self._panelSplats])
			end
		end
	end
	for _, object in { self._title, self._subtitle, self._divider, self._version, self._resetButton, self._saveButton, self._lobbyButton } do
		if object ~= nil and boxes[object] ~= nil then
			putText(object, boxes[object], parentOf(object)) -- (plain put for anything that isn't a FitLine label)
		end
	end
	if self._subtitle ~= nil then
		self._subtitle.Visible = not touch or L.Head.sub == true
	end
	if self._version ~= nil then
		-- (2026-11-10) a tablet with no room for the version line beside LOBBY (4:3): the line steps aside while LOBBY
		-- shows, as it always does on a phone
		local lobbyBox = if touch and self._lobbyShown then boxes[self._lobbyButton] else nil
		local crowded = lobbyBox ~= nil and L.Version ~= nil and lobbyBox.x < L.Version.x + VERSION_ROOM
		self._version.Visible = (not touch or L.Version ~= nil) and not crowded
	end
	-- the splat's clip: the board's left 440 px (the rail and its margin), all of its height
	if self._splatClip ~= nil then
		local clipBox = if touch then box(0, 0, L.Rail.x + L.Rail.w + 40, L.H) else box(0, 0, 440, BOARD_H)
		self._splatClipBox = clipBox
		put(self._splatClip, clipBox, boxes[self._rail])
	end
	-- the list clip: the preview's clip box (14 px past the rows on each side)
	local LL = L.List
	local clip = box(LL.x - LIST_PAD, LL.clipTop, LL.w + 2 * LIST_PAD, LL.clipBottom - LL.clipTop)
	boxes[self._list] = clip
	put(self._list, clip, canvas)
	self._clip = clip
	put(self._edgeTop, box(0, 0, clip.w, 24), box(0, 0, clip.w, clip.h))
	put(self._edgeBottom, box(0, clip.h - 30, clip.w, 30), box(0, 0, clip.w, clip.h))
	self._scroller.ScrollingEnabled = touch
	-- the toast and the glyphs
	put(self._toast, self:_toastBox(), canvas) -- (2026-11-10) it ends before LOBBY while that shows
	self._toastLabel.Size = UDim2.fromScale(0.92, (if touch then 22 else TOAST_BOARD.text) * FONT_K / L.Toast.h)
	local pad = L.Device == "Gamepad"
	for name, glyph in self._glyphs do
		glyph.Visible = pad and not touch
	end
	if pad and not touch then
		local R = L.Rail
		-- B: 44 px, 18 px in from BACK's left edge (the label moves 22 px right); X / Y: 38 px on the top-left corner
		self._glyphs.B.SizeConstraint = Enum.SizeConstraint.RelativeYY
		self._glyphs.B.Size = UDim2.fromScale(44 / 83.47, 44 / 83.47)
		self._glyphs.B.Position = UDim2.fromScale((18 + 22) / 265.29, 0.5)
		for _, name in { "X", "Y" } do
			local glyph = self._glyphs[name]
			glyph.SizeConstraint = Enum.SizeConstraint.RelativeYY
			glyph.Size = UDim2.fromScale(38 / 55.68, 38 / 55.68)
			glyph.Position = UDim2.fromScale((-22 + 19) / 176.96, (-16 + 19) / 55.68)
		end
		self._railGlyphBoxes = {
			LB = box(R.x + R.w / 2 - 33, R.top - 58, 66, 44),
			RB = box(R.x + R.w / 2 - 33, 0, 66, 44), -- y follows the rail's bottom in _render
		}
	end
	local backLabel = self._backLabel :: GuiObject?
	if backLabel ~= nil then
		local base = self._backLabelBase or backLabel.Position
		self._backLabelBase = base
		backLabel.Position = if pad and not touch then base + UDim2.fromScale(22 / 265.29, 0) else base
	end
	self._boardScale.Scale = L.BoardScale
end

----------------------------------------------------------------------------------------------------------- rows
function SettingsFinal._destroyPages(self: any)
	for _, connection in self._rowConnections do
		connection:Disconnect()
	end
	table.clear(self._rowConnections)
	for _, page in self._pages do
		for _, rv in page.Rows do
			release(rv.Group)
			pcall(function()
				rv.View:Destroy()
			end)
		end
		page.Frame:Destroy()
	end
	table.clear(self._pages)
	table.clear(self._rowsByView)
	self._hoverRow = nil
end

-- Builds every row of the four pages for the current layout (at bind, and when the device / layout changes).
function SettingsFinal._buildPages(self: any)
	local keep = {}
	for index, page in self._pages do
		keep[index] = { Scroll = page.Scroll }
	end
	self:_destroyPages()
	local L = self._L
	local LL = L.List
	local device = L.Device
	local rowsDevice = if device == "KeyboardMouse" then "Mouse" else device
	local actions = if self._keyBinds ~= nil and type(self._keyBinds.Actions) == "table" then self._keyBinds.Actions else nil
	local board = L.Mode == "Board"
	for index, tab in FinalLayout.Tabs do
		local pageFrame = frame("Page" .. tab.Id, self._scroller)
		pageFrame.Visible = false
		local page: Page = {
			Index = index, Tab = tab, Frame = pageFrame, Rows = {}, Content = 0, Max = 0,
			Scroll = 0, ScrollFrom = 0, ScrollTo = 0, ScrollAt = -1e9, ScrollFor = 0,
			EnterMode = "Rest", EnterAt = -1e9, EnterDir = 1, LeaveAt = nil, LeaveDir = 1,
		}
		local yCur = if board then LL.tops[1] else LL.top
		local allStd = true
		local order = 0
		for _, item in FinalLayout.items(tab, device, actions) do
			local key = FinalLayout.keyOf(item, device)
			local row = if key ~= nil then SettingsLayout.findRow(key) else nil
			if item.Kind == "Setting" and row == nil then
				continue -- its SettingsConfig field doesn't exist yet (the systems session adds it)
			end
			if item.Kind == "Setting" and not SettingsLayout.isRowShown(row, device, (self._app :: any).Studio) then
				continue
			end
			local kind = FinalLayout.rowKind(item, row, device)
			local h = if kind == "Header" then LL.headerH elseif kind == "Preview" then LL.previewH else LL.rowH
			local std = h == LL.rowH
			order += 1
			local y = if board and order <= 6 and allStd and std then LL.tops[order] else yCur
			if not std then
				allStd = false
			end
			yCur = y + h + LL.gap
			local rv: any = { Item = item, Kind = kind, Key = key, Order = order, Y = y, H = h, Fold = 0, Awake = false }
			local ctx = {
				Ink = if self._inkOn then self._ink else nil,
				Motion = SettingsMotion,
				Device = rowsDevice,
				Scale = L.RowScale,
				Width = LL.w,
				RowHeight = h,
				BaseRowHeight = LL.rowH,
				Layout = L.Mode,
				HideDesc = L.HideDesc,
				TenFoot = L.TenFoot,
				Sounds = { Cue = self._app.Cue },
				KeyBindsController = self._keyBindsController,
				Audio = self._audio, -- (2026-11-12, audit client_ui_hud#30)
				CrosshairPreview = self._crosshairPreview,
				OnFocus = function(view: any)
					self:_focusRow(self._rowsByView[view], false)
				end,
				Wake = function(view: any)
					self:_wakeRow(self._rowsByView[view] or rv)
				end,
				-- the rows step themselves on this clock (frozen in previews / specs); FinalRows' name is Clock
				Clock = function(): number
					return self:_now()
				end,
				Now = function(): number
					return self:_now()
				end,
			}
			local prototype = self._protos[kind]
			-- (2026-11-12, audit client_ui_hud#48) the prototype itself: FinalRows.build and StandIn.Rows.build clone it, never change it
			local ok, view = pcall(self._rowsModule.build, kind, prototype, item, self._app.Settings, ctx)
			if not ok or type(view) ~= "table" or view.Gui == nil then
				warn("[SettingsFinal] row skipped (" .. tostring(item.Key or item.Action or item.Label) .. "): " .. tostring(view))
				order -= 1
				yCur = y
				continue
			end
			rv.View = view
			rv.Group = group("Row" .. order, { view.Gui })
			local gui = view.Gui :: GuiObject
			gui.AnchorPoint = Vector2.new(0.5, 0.5)
			gui.Visible = true
			gui.Parent = pageFrame
			local focus = if type(view.Focusables) == "table" then view.Focusables[1] else nil
			rv.Focus = focus
			if focus ~= nil then
				focus.SelectionImageObject = self._blank
				focus.NextSelectionLeft = focus
				focus.NextSelectionRight = focus
				Kit.bindActivate(focus, function()
					self:_activateRow(rv, focus)
				end)
			end
			self._rowsByView[view] = rv
			table.insert(page.Rows, rv)
		end
		local last = page.Rows[#page.Rows]
		local bottom = if last ~= nil then last.Y + last.H + 12 else LL.clipTop
		local visible = LL.clipBottom - LL.clipTop
		page.Content = math.max(visible, bottom - LL.clipTop)
		page.Max = math.max(0, bottom - LL.clipBottom)
		page.Scroll = math.clamp(if keep[index] ~= nil then keep[index].Scroll else 0, 0, page.Max)
		page.ScrollTo = page.Scroll
		self._pages[index] = page
	end
	self._scrollWrite = true -- the new canvas shows the kept scroll
	self:_placeRows(self:_now(), 0, false, 1, false)
end

function SettingsFinal._rowOf(self: any, object: Instance?): any
	if object == nil then
		return nil
	end
	for _, rv in self._pages[self._tab] and self._pages[self._tab].Rows or {} do
		if rv.Focus == object or (rv.View.Gui ~= nil and object:IsDescendantOf(rv.View.Gui)) then
			return rv
		end
	end
	return nil
end

function SettingsFinal._activateRow(self: any, rv: any, object: GuiObject?)
	if rv == nil or self:_capturing() then
		return
	end
	self:_focusRow(rv, false)
	self:_wakeRow(rv)
	pcall(rv.View.Activate, rv.View, object)
end

-- A row started moving (ctx.Wake, or the screen handed it input): the screen steps it on its own clock until the
-- row's Step says nothing moves any more.
function SettingsFinal._wakeRow(self: any, rv: any)
	if rv == nil then
		return
	end
	rv.Awake = true
	self:_ensureStepping()
end

-- Gamepad / keyboard selection links: rows ▲▼ (the first one ▲ to its tab), the last one ▼ to RESET / SAVE.
function SettingsFinal._chain(self: any)
	local page = self._pages[self._tab]
	if page == nil then
		return
	end
	local focusables = {}
	for _, rv in page.Rows do
		if rv.Focus ~= nil and (rv.Kind ~= "Key" or self._L.Device ~= "Gamepad") then
			table.insert(focusables, rv.Focus)
		end
	end
	if #focusables > 0 then
		Kit.chain(focusables, false, false)
		focusables[1].NextSelectionUp = self._tabs[self._tab].Button
		focusables[#focusables].NextSelectionDown = self._resetButton
	end
	local reset, save, back = self._resetButton, self._saveButton, self._back
	reset.NextSelectionRight = save
	save.NextSelectionLeft = reset
	-- (2026-11-10) LOBBY sits between BACK and RESET while it shows: RESET left -> LOBBY -> BACK, and back again
	local lobby = if self._lobbyShown then self._lobbyButton else nil
	if lobby ~= nil then
		reset.NextSelectionLeft = lobby
		lobby.NextSelectionRight = reset
		lobby.NextSelectionLeft = back
		back.NextSelectionRight = lobby
		lobby.NextSelectionUp = focusables[#focusables] or lobby
	else
		reset.NextSelectionLeft = back
		back.NextSelectionRight = reset
	end
	reset.NextSelectionUp = focusables[#focusables] or reset
	save.NextSelectionUp = focusables[#focusables] or save
	local buttons = {}
	for _, tab in self._tabs do
		table.insert(buttons, tab.Button)
	end
	Kit.chain(buttons, false, false)
	for _, button in buttons do
		button.NextSelectionRight = focusables[1] or button
	end
	buttons[#buttons].NextSelectionDown = back
	back.NextSelectionUp = buttons[#buttons]
end

----------------------------------------------------------------------------------------------------------- clock / stepping
function SettingsFinal._now(self: any): number
	return if self._frozen ~= nil then self._frozen else os.clock()
end

function SettingsFinal._wake(self: any, untilT: number)
	if untilT > self._busyUntil then
		self._busyUntil = untilT
	end
	self:_ensureStepping()
end

function SettingsFinal._ensureStepping(self: any)
	if self._heartbeat ~= nil or self._frozen ~= nil or self._phase == "closed" then
		return
	end
	self._heartbeat = RunService.Heartbeat:Connect(function()
		local t = self:_now()
		self:_render(t)
		if not self:_busy(t) then
			self:_stopStepping()
		end
	end)
end

function SettingsFinal._stopStepping(self: any)
	if self._heartbeat ~= nil then
		self._heartbeat:Disconnect()
		self._heartbeat = nil
	end
end

-- Anything still moving at `t` (the stepper runs only then; the SURE? timer wakes it with a task.delay).
function SettingsFinal._busy(self: any, t: number): boolean
	if t < self._busyUntil or self._phase == "opening" or self._phase == "closing" then
		return true
	end
	if self._switch ~= nil or self._toastAt ~= nil then
		return true
	end
	-- LOBBY: a question, a request or a refusal's shake is on, or it is popping in
	if self._lobbyShown and (self._leave.Stage ~= "Idle" or (self._lobbyPopAt ~= nil and t < self._lobbyPopAt + LOBBY_POP.Time)) then
		return true
	end
	if self._inkBusy or t < self._inkUntil then
		return true
	end
	local page = self._pages[self._tab]
	if page ~= nil and t < page.ScrollAt + page.ScrollFor then
		return true
	end
	for _, p in self._pages do
		for _, rv in p.Rows do
			if rv.Awake then
				return true
			end
		end
	end
	if (self._ringOnAt ~= math.huge and t < self._ringOnAt + T.Focus.Time) or (self._ringFrom ~= nil and t < self._ringAt + T.Focus.Time) then
		return true
	end
	return false
end

-- When the last row of a page has finished coming in (open: 40 ms apart; tab switch: 35 ms apart).
local function entranceEnd(page: any, mode: string): number
	local n = math.max(1, if page ~= nil then #page.Rows else 1)
	if mode == "Open" then
		local fade, slide = T.Open.RowFade, T.Open.RowSlide
		return fade.Delay + fade.Stagger * (n - 1) + math.max(fade.Time, slide.Time)
	end
	local fade, slide = T.Tab.NewRowFade, T.Tab.NewRowSlide
	return fade.Delay + fade.Stagger * (n - 1) + math.max(fade.Time, slide.Time)
end

----------------------------------------------------------------------------------------------------------- render
function SettingsFinal._render(self: any, t: number)
	local L = self._L
	local phase = self._phase
	if phase == "closed" then
		return -- off screen: nothing to draw (and nothing may be snapshotted)
	end
	local waiting = self._openAt == math.huge
	local e = if waiting then -1 else t - self._openAt
	local all, allScale = 1, 1
	if phase == "closing" then
		local q = SettingsMotion.at(T.Close.Screen, t - self._closeAt)
		all = 1 - q
		allScale = lerp(1, if self._inkOn then T.Close.Screen.InkTo else T.Close.Screen.To, q)
	end
	if phase == "opening" and not waiting and e > self._openEnd then
		self._phase = "open"
	end
	self._boardScale.Scale = L.BoardScale * allScale
	-- the SURE? timer (before the footer draws its label)
	if self._armedAt > -1e8 and t - self._armedAt > T.Reset.Disarm then
		self:_disarm(t)
	end
	-- LOBBY's timers: LEAVE? runs out, a request gets no answer, a refusal's shake is over
	if QuitModel.stepLeave(self._leave, t) then
		self:_lobbyChanged(t)
	end
	local function open(spec: any, index: number?): number
		return if waiting then 0 else SettingsMotion.at(spec, e, index)
	end
	-- version line (once a second while stepping)
	if t - self._versionAt > 1 then
		self._versionAt = t
		self:_updateVersion()
	end
	-- background (on under the ink, else it fades) and the pattern fades
	apply(self._gBg, (if self._bgUnder then 1 else open(T.Open.Background)) * all)
	apply(self._gFades, open(T.Open.Fades) * all)
	apply(self._gRest, open(T.Open.PanelFade) * all)
	-- the panel, its corner splats and the divider: fade + 0.97 -> 1 about the panel centre
	local panelA = open(T.Open.PanelFade)
	local panelS = lerp(T.Open.PanelScale.From, 1, open(T.Open.PanelScale))
	self:_placePanel(panelS)
	apply(self._gPanel, panelA * all)
	-- ink: the panel flash just after the reveal (I1)
	if not self._openFlashed and not waiting and e >= 0.06 then
		self._openFlashed = true
		if e < 0.06 + 0.5 then -- (a moment long past, e.g. a preview jumping the clock, throws no ink)
			self:_inkCall("OpenFlash", self._panel, 0) -- now: this call already waits the plan's 0.06 s
		end
	end
	self:_renderHeader(t, e, waiting, all)
	self:_renderRail(t, e, waiting, all)
	self:_renderList(t, e, waiting, all, panelA)
	self:_renderFooter(t, e, waiting, all)
	self:_renderToast(t, all)
	self:_renderRing(t, all)
	-- the rows that are moving (FinalRows' Step returns true while something on the row moves), then the ink
	for _, page in self._pages do
		for _, rv in page.Rows do
			if rv.Awake then
				local ok, busy = pcall(rv.View.Step, rv.View, t)
				if not ok and rv.StepWarned ~= true then
					rv.StepWarned = true -- (2026-11-12, audit client_ui_hud#49) once per row: the row stops stepping (Awake = false below)
					warn("[SettingsFinal] row " .. tostring(rv.Key or (rv.Item ~= nil and (rv.Item.Action or rv.Item.Label)) or "?") .. " step failed: " .. tostring(busy))
				end
				if not ok or busy ~= true then
					rv.Awake = false
				end
			end
		end
	end
	if self._ink ~= nil and (self._inkBusy or t < self._inkUntil) then
		local ok, busy = pcall(self._ink.Step, self._ink, t)
		if ok and type(busy) == "boolean" then
			-- SettingsInk says whether anything is still live (no answer: step it 5 s after the last call)
			self._inkBusy = busy
			if not busy then
				self._inkUntil = t
			end
		end
	end
	-- the rail and the titles have settled: the switch is over (the rows finish on their page's own clock)
	local sw = self._switch
	if sw ~= nil and t - sw.At > math.max(T.Tab.Grow.Time, T.Tab.Pop.Time, T.Tab.NewHeaderSlide.Delay + T.Tab.NewHeaderSlide.Time, T.Tab.OldRows.Time) + 0.02 then
		self._switch = nil
	end
end

function SettingsFinal._placePanel(self: any, s: number)
	local boxes = self._boxes
	local P = self._L.Panel
	local cx, cy = P.x + P.w / 2, P.y + P.h / 2
	local canvas = self._canvas
	if self._panel ~= nil and boxes[self._panel] ~= nil then
		put(self._panel, scaledAbout(boxes[self._panel], cx, cy, s), canvas)
	end
	if self._borderSplat ~= nil and boxes[self._borderSplat] ~= nil then
		put(self._borderSplat, scaledAbout(boxes[self._borderSplat], cx, cy, s), canvas)
	end
	local holder = self._panelSplats
	if holder ~= nil and boxes[holder] ~= nil then
		for _, splat in holder:GetChildren() do
			if splat:IsA("GuiObject") and boxes[splat] ~= nil then
				put(splat, scaledAbout(boxes[splat], cx, cy, s), boxes[holder])
			end
		end
	end
end

function SettingsFinal._renderHeader(self: any, t: number, e: number, waiting: boolean, all: number)
	local boxes = self._boxes
	local headerBox = boxes[self._header]
	local inA, inDy = 0, 0
	if not waiting then
		inA = SettingsMotion.at(T.Open.HeaderFade, e)
		inDy = T.Open.HeaderSlide.From * (1 - SettingsMotion.at(T.Open.HeaderSlide, e))
	end
	local outA, outDy = 0, 0
	local sw = self._switch
	if sw ~= nil then
		local se = t - sw.At
		inA *= SettingsMotion.at(T.Tab.NewHeaderFade, se)
		inDy += T.Tab.NewHeaderSlide.From * sw.Dir * (1 - SettingsMotion.at(T.Tab.NewHeaderSlide, se))
		local q = SettingsMotion.ease(T.Tab.OldHeader, se / T.Tab.OldHeader.Time)
		outA = (1 - q) * sw.HeadA
		outDy = T.Tab.OldHeader.To * sw.Dir * q
	end
	for _, object in { self._title, self._subtitle } do
		if object ~= nil and boxes[object] ~= nil then
			putText(object, shifted(boxes[object], 0, inDy), headerBox)
		end
	end
	apply(self._gHead, inA * all)
	local out = self._headOut
	if out ~= nil then
		local shown = sw ~= nil and outA > 0.001
		for _, pair in out.Parts do
			pair.Copy.Visible = shown and pair.Source.Visible
			if shown and boxes[pair.Source] ~= nil then
				putText(pair.Copy, shifted(boxes[pair.Source], 0, outDy), headerBox)
			end
		end
		apply(out.Group, if shown then outA * all else 1)
	end
	self._headA = inA
end

-- The rail: the tabs restack with their live heights (the open tab grows 117.73 -> 144.07), slide in on open, nudge on
-- hover, pop on select; the selected-tab splat sits on the left of the selected tab and lands when it moves there.
function SettingsFinal._renderRail(self: any, t: number, e: number, waiting: boolean, all: number)
	local L = self._L
	local R = L.Rail
	local k = R.k
	local railBox = self._boxes[self._rail]
	local sw = self._switch
	local actH, inH = TAB_ACT_H * k, TAB_IN_H * k
	local y = R.top
	for index, tab in self._tabs do
		local p = if index == self._tab then 1 else 0
		local pop = 0
		if sw ~= nil then
			local se = t - sw.At
			local grow = SettingsMotion.at(T.Tab.Grow, se)
			p = if index == sw.To then grow elseif index == sw.From then 1 - grow else 0
			if index == sw.To then
				pop = SettingsMotion.bump(se / T.Tab.Pop.Time)
			end
		end
		local h = inH + (actH - inH) * p
		local a = if waiting then 0 else SettingsMotion.at(T.Open.TabFade, e, index)
		local dx = T.Open.TabSlide.From * (1 - (if waiting then 0 else SettingsMotion.at(T.Open.TabSlide, e, index)))
		local hover = animGet(tab.Hover, t) * (1 - p)
		local s = (1 + (T.Tab.Pop.Peak - 1) * pop) * pressScale(tab.Press, t)
		local tb = box(R.x + dx + T.Hover.TabNudge * k * hover, y, R.w, h)
		put(tab.Button, scaledCentre(tb, s), railBox)
		tab.Y, tab.H, tab.Dx = y, h, dx
		self:_renderTabParts(tab, p, hover, h, k)
		apply(tab.Group, a * all)
		y += h + R.gap
	end
	self._railBottom = y - R.gap
	-- pad glyphs round the rail
	-- (B / X / Y sit in BACK / RESET / SAVE and fade with them)
	local boxes = self._railGlyphBoxes
	if boxes ~= nil and self._glyphs.LB.Visible then
		local first = if waiting then 0 else SettingsMotion.at(T.Open.TabFade, e, 1)
		put(self._glyphs.LB, boxes.LB, self._canvas)
		put(self._glyphs.RB, box(boxes.RB.x, self._railBottom + 14, boxes.RB.w, boxes.RB.h), self._canvas)
		for _, name in { "LB", "RB" } do
			local glyph = self._glyphs[name]
			glyph.BackgroundTransparency = 1 - first * all
			local label = glyph:FindFirstChild("Label") :: TextLabel?
			if label ~= nil then
				label.TextTransparency = 1 - first * all
			end
		end
	end
	-- the selected-tab splat (CONTRACT §0): 147 px, -9°, centre +8 / +66 of the tab, riding its tab. The screen only
	-- places it (rest size); SettingsInk lands it ITSELF when it reaches a tab (Stamp: its own UIScale "InkLand" and a
	-- turn, put back at rest, plus the preview's droplets), so this never scales or turns it.
	local splat = self._selSplat :: GuiObject?
	if splat ~= nil then
		local onTab = if t < self._splatAt then self._splatPrev else self._splatTab
		local tab = self._tabs[onTab]
		local spec = T.SelectedSplat
		local size = spec.Size * k
		-- hidden until it first lands on open; during a switch it waits on the old tab, then jumps as it lands
		local shown = not waiting and self._splatAt ~= math.huge and (t >= self._splatAt or self._splatPrev ~= self._splatTab)
		local cx = R.x + tab.Dx + spec.OffsetX * k
		local cy = tab.Y + spec.OffsetY * k
		put(splat, box(cx - size / 2, cy - size / 2, size, size), self._splatClipBox or railBox)
		splat.Visible = shown
		if splat:IsA("ImageLabel") then
			splat.ImageTransparency = 1 - (1 - (self._splatBase or 0)) * all
		end
		if shown and not self._splatLanded and t >= self._splatAt then
			self._splatLanded = true
			if t - self._splatAt < 0.5 then -- (a moment long past, e.g. a preview jumping the clock, isn't replayed)
				self:_inkCall("Land", splat, nil, { Self = true, Preset = "Stamp", Drops = spec.Drops })
			end
		end
	end
end

-- One tab's parts, in tab px: the two art states cross-fade, the label shrinks 46 -> 40 and moves from the centre to
-- the left, the arrow slides in.
function SettingsFinal._renderTabParts(self: any, tab: Tab, p: number, hover: number, h: number, k: number)
	local w = TAB_W * k
	local tabBox = box(0, 0, w, h)
	local sx = w / tab.AuthW
	-- a part's authored box (board px, measured from the import), drawn for a tab `designH` board px tall: x by the
	-- rail's scale, y by how tall the tab is now (h is canvas px: h / designH is the rail scale k at rest)
	local function partBox(part: GuiObject, designH: number, dx: number?): Box
		local rect = part:GetAttribute("Box")
		local b = if typeof(rect) == "Rect" then box(rect.Min.X, rect.Min.Y, rect.Width, rect.Height) else tab.Boxes[part]
		local sy = h / designH
		return box(b.x * sx + (dx or 0), b.y * sy, b.w * sx, b.h * sy)
	end
	local function fadeTo(part: GuiObject?, shown: number)
		if part == nil then
			return
		end
		local base = tab.Base[part] or 0
		writeBase(tab.Group, part, fadeProp(part), base + (1 - base) * (1 - shown))
	end
	if tab.Inactive ~= nil then
		put(tab.Inactive, partBox(tab.Inactive, TAB_IN_H), tabBox)
		fadeTo(tab.Inactive, 1 - p)
		local tint = lighten(tab.InactiveTint or WHITE, 1 + T.Hover.ArtBrighten * hover)
		if tab.Inactive:IsA("ImageLabel") and tab.Inactive.Image ~= "" then
			tab.Inactive.ImageColor3 = tint
		else
			tab.Inactive.BackgroundColor3 = tint
		end
	end
	if tab.Active ~= nil then
		put(tab.Active, partBox(tab.Active, TAB_ACT_H), tabBox)
		fadeTo(tab.Active, p)
	end
	if tab.Glow ~= nil then
		if tab.Glow.Parent == tab.Button then
			put(tab.Glow, partBox(tab.Glow, TAB_ACT_H), tabBox)
		end
		fadeTo(tab.Glow, p) -- the open tab's glow (E2)
	end
	if tab.Label ~= nil then
		-- 46 px centred (inactive) -> 40 px from 27.45 px in (open), FredokaOne at 1.155 x
		local size = (TAB_IN_S + (TAB_ACT_S - TAB_IN_S) * p) * k
		local lw = tab.TextW * FONT_K * size
		local bh = size * tab.LabelRatio
		local bw = lw * 1.3 + 8 * k
		local cx = lerp(w / 2, TAB_ACT_LX * k + lw / 2, p)
		local cy = h / 2 + size * lerp(self._labelOffset.Inactive, self._labelOffset.Active, p)
		putText(tab.Label, box(cx - bw / 2, cy - bh / 2, bw, bh), tabBox)
		setTextColor(tab.Label, C.Sub:Lerp(WHITE, math.max(p, hover)))
	end
	if tab.Arrow ~= nil then
		put(tab.Arrow, partBox(tab.Arrow, TAB_ACT_H, -ARROW.slide * k * (1 - p)), tabBox)
		fadeTo(tab.Arrow, p)
	end
end

-- The list: the page on show (and the one leaving during a switch), the rows' entrance / exit / fold, scrolling,
-- the soft edges and the bar.
function SettingsFinal._renderList(self: any, t: number, e: number, waiting: boolean, all: number, panelA: number)
	local LL = self._L.List
	local current = self._pages[self._tab]
	if current == nil then
		return
	end
	-- the current page's scroll (eased by M15, or native on touch)
	local scroll = current.Scroll
	if t < current.ScrollAt + current.ScrollFor then
		scroll = lerp(current.ScrollFrom, current.ScrollTo, SettingsMotion.ease(T.Scroll, (t - current.ScrollAt) / current.ScrollFor))
		current.Scroll = scroll
	elseif current.ScrollFor > 0 then
		current.Scroll = current.ScrollTo
		current.ScrollFor = 0
		scroll = current.Scroll
	end
	self:_placeRows(t, e, waiting, all, true)
	-- the canvas follows the current page (CanvasPosition in the ScrollingFrame's own units: AbsoluteCanvasSize)
	local visible = LL.clipBottom - LL.clipTop
	local scroller = self._scroller :: ScrollingFrame
	scroller.CanvasSize = UDim2.fromScale(1, current.Content / visible)
	local px = scroller.AbsoluteCanvasSize.Y / current.Content
	-- touch scrolls natively: the canvas is only written when the screen moved the list itself
	local wanted = not scroller.ScrollingEnabled or t < current.ScrollAt + current.ScrollFor + 0.05 or self._scrollWrite
	if px > 0 and wanted then
		self._scrollWrite = false
		local y = scroll * px
		if math.abs(scroller.CanvasPosition.Y - y) > 0.5 then
			scroller.CanvasPosition = Vector2.new(0, y)
		end
		self._lastCanvasY = y
	end
	-- soft edges where rows hide (E8) and the thin bar
	local listA = panelA * all
	local top = scroll > 2
	local bottom = current.Max > 0 and scroll < current.Max - 2
	self._edgeTop.Visible = top
	self._edgeBottom.Visible = bottom
	self._edgeTop.BackgroundTransparency = 1 - listA
	self._edgeBottom.BackgroundTransparency = 1 - listA
	local bar = self._scrollbar :: GuiObject?
	if bar ~= nil then
		bar.Visible = current.Max > 0 and listA > 0.001
		if current.Max > 0 then
			local bh = math.max(36, visible * visible / (visible + current.Max))
			local by = LL.clipTop + (scroll / current.Max) * (visible - bh)
			put(bar, box(LL.x + LL.w + 6, by, 6, bh), self._canvas)
			-- the import's bar is white at 35 % (the preview's rgba(255, 255, 255, .35)), shown at 0.9 with the panel
			;(bar :: any)[fadeProp(bar)] = 1 - (1 - (self._barBase or 0.65)) * 0.9 * listA
		end
	end
end

-- Places every visible page's rows with their motion; `fade` = also fade them (false: only place, e.g. at build).
function SettingsFinal._placeRows(self: any, t: number, _e: number, waiting: boolean, all: number, fade: boolean)
	local LL = self._L.List
	local current = self._pages[self._tab]
	if current == nil then
		return
	end
	local closing = self._phase == "closing"
	local width = LL.w + 2 * LIST_PAD
	for _, page in self._pages do
		local leaving = page.LeaveAt ~= nil and t - (page.LeaveAt :: number) < T.Tab.OldRows.Time
		local shown = page == current or leaving
		if not shown then
			if page.Frame.Visible or page.LeaveAt ~= nil then
				page.Frame.Visible = false
				page.LeaveAt = nil
				for _, rv in page.Rows do
					release(rv.Group)
				end
			end
			continue
		end
		page.Frame.Visible = true
		-- in canvas px: the current page at 0, a leaving page keeps its own scroll on screen
		local offset = if page == current then 0 else current.Scroll - page.Scroll
		page.Frame.Size = UDim2.fromScale(1, page.Content / current.Content)
		page.Frame.Position = UDim2.fromScale(0.5, (offset + page.Content / 2) / current.Content)
		local pageBox = box(0, 0, width, page.Content)
		for _, rv in page.Rows do
			local a, dy = 1, 0
			if page.EnterMode == "Open" then
				if waiting then
					a = 0
				else
					local pe = t - page.EnterAt
					a = SettingsMotion.at(T.Open.RowFade, pe, rv.Order)
					dy = T.Open.RowSlide.From * (1 - SettingsMotion.at(T.Open.RowSlide, pe, rv.Order))
				end
			elseif page.EnterMode == "Tab" then
				local pe = t - page.EnterAt
				a = SettingsMotion.at(T.Tab.NewRowFade, pe, rv.Order)
				dy = T.Tab.NewRowSlide.From * page.EnterDir * (1 - SettingsMotion.at(T.Tab.NewRowSlide, pe, rv.Order))
			end
			if page.LeaveAt ~= nil then
				local q = SettingsMotion.ease(T.Tab.OldRows, (t - page.LeaveAt) / T.Tab.OldRows.Time)
				a *= 1 - q
				dy += T.Tab.OldRows.To * page.LeaveDir * q
			end
			if closing then
				local q = SettingsMotion.at(T.Close.RowFold, t - self._closeAt, rv.Fold + 1)
				a *= 1 - q
				dy += T.Close.RowFold.To * q
			end
			put(rv.View.Gui, box(LIST_PAD, rv.Y - LL.clipTop + dy, LL.w, rv.H), pageBox)
			if fade then
				apply(rv.Group, a * all)
			end
		end
	end
end

function SettingsFinal._renderFooter(self: any, t: number, e: number, waiting: boolean, all: number)
	local boxes = self._boxes
	local footerBox = boxes[self._footer]
	local fa = if waiting then 0 else SettingsMotion.at(T.Open.FooterFade, e)
	local fs = lerp(T.Open.FooterScale.From, 1, if waiting then 0 else SettingsMotion.at(T.Open.FooterScale, e))
	local hoverPeak = T.Hover.Peak - 1
	for _, b in { self._resetB, self._saveB } do
		local hv = animGet(b.Hover, t)
		local s = fs * (1 + hoverPeak * hv) * pressScale(b.Press, t)
		put(b.Button, scaledCentre(boxes[b.Button], s), footerBox)
	end
	-- SAVE: glow 0.6 -> 0.1 on hover, a pulse on save (M11)
	local glow = self._saveGlow :: GuiObject?
	if glow ~= nil then
		local pulse = SettingsMotion.bump((t - (self._savedAt or -1e9)) / T.Save.Pulse.Time)
		local k = math.max(animGet(self._saveB.Hover, t), pulse)
		local rest = self._glowRest or T.Hover.GlowFrom
		writeBase(self._gFooter, glow, fadeProp(glow), lerp(rest, T.Hover.GlowTo, k))
	end
	-- RESET: SURE? (red art + label) while armed (M12)
	local sure = animGet(self._sure, t)
	local sureArt = self._sureArt :: GuiObject?
	if sureArt ~= nil then
		local base = self._sureBase or 0
		writeBase(self._gFooter, sureArt, fadeProp(sureArt), base + (1 - base) * (1 - sure))
	end
	local resetArt = self._resetArt :: GuiObject?
	if resetArt ~= nil then
		local tint = lighten(self._resetTint, 1 + 1.1 * animGet(self._resetB.Hover, t)) -- the preview's brightness 1 + 1.1
		if resetArt:IsA("ImageLabel") and resetArt.Image ~= "" then
			resetArt.ImageColor3 = tint
		else
			resetArt.BackgroundColor3 = tint
		end
	end
	setText(self._resetLabel, if self._armedAt > -1e8 then "SURE?" else "RESET")
	setTextColor(self._resetLabel, C.Sub:Lerp(WHITE, math.max(animGet(self._resetB.Hover, t), sure)))
	-- LOBBY (2026-11-10): RESET's looks. Red and LEAVE? while it asks, red and LEAVING... while the request is out; a
	-- refusal has no words: it shakes (the rows' deny shake). It pops in if it appears while the screen is up.
	local lobbyB = self._lobbyB
	if lobbyB ~= nil and self._lobbyShown then
		local text = QuitModel.leaveLabel(self._leave)
		local hv = animGet(lobbyB.Hover, t)
		local lit = animGet(self._lobbySure, t)
		local lb = boxes[lobbyB.Button]
		local shake: any = T.Rebind.Shake
		local q = (t - self._lobbyShakeAt) / shake.Time
		local dx = if q > 0 and q < 1 then math.sin(q * math.pi * 2 * shake.Swings) * shake.Amplitude * (lb.w / 176.96) * (1 - q) else 0
		local pop = if self._lobbyPopAt ~= nil then SettingsMotion.ease(LOBBY_POP :: any, (t - self._lobbyPopAt) / LOBBY_POP.Time) else 1
		put(lobbyB.Button, scaledCentre(shifted(lb, dx, 0), fs * (1 + hoverPeak * hv) * pressScale(lobbyB.Press, t) * pop), footerBox)
		local lobbySure = self._lobbySureArt :: GuiObject?
		if lobbySure ~= nil then
			local base = self._lobbySureBase or 0
			writeBase(self._gFooter, lobbySure, fadeProp(lobbySure), base + (1 - base) * (1 - lit))
		end
		local lobbyArt = self._lobbyArt :: GuiObject?
		if lobbyArt ~= nil then
			local tint = lighten(self._lobbyTint, 1 + 1.1 * hv)
			if lobbyArt:IsA("ImageLabel") and lobbyArt.Image ~= "" then
				lobbyArt.ImageColor3 = tint
			else
				lobbyArt.BackgroundColor3 = tint
			end
		end
		setText(self._lobbyLabel, text)
		setTextColor(self._lobbyLabel, C.Sub:Lerp(WHITE, math.max(hv, lit)))
	end
	apply(self._gFooter, fa * all)
	-- BACK: slides in from the left (M1), grows on hover, squashes on press
	local ba = if waiting then 0 else SettingsMotion.at(T.Open.BackFade, e)
	local bx = T.Open.BackSlide.From * (1 - (if waiting then 0 else SettingsMotion.at(T.Open.BackSlide, e)))
	local bs = (1 + hoverPeak * animGet(self._backB.Hover, t)) * pressScale(self._backB.Press, t)
	put(self._back, scaledCentre(shifted(boxes[self._back], bx, 0), bs), self._canvas)
	apply(self._gBack, ba * all)
end

-- The toast (M11 / I9): with ink it lands like a splat (Splat preset, a -8° turn) and dries at the end of its hold;
-- without, it rises 24 px and fades.
function SettingsFinal._renderToast(self: any, t: number, all: number)
	local toast = self._toast :: Frame
	local at = self._toastAt
	if at == nil then
		toast.Visible = false
		release(self._gToast)
		return
	end
	local te = t - at
	local hold = T.Save.ToastHold
	local alpha, scale, rotation, dy = 1, 1, 0, 0
	if self._inkOn then
		local land = InkSplat.land(te, InkSplat.Presets.Splat)
		local u = clamp01(te / ((InkSplat.Presets.Splat.Hit + InkSplat.Presets.Splat.Settle) * InkSplat.TimeScale))
		rotation = -8 * (1 - outQuart(u))
		local dry = if te > hold then clamp01((te - hold) / 0.16) ^ 2 else 0
		scale = land.Scale * (1 - 0.15 * dry)
		alpha = clamp01(te / 0.06) * (1 - dry)
	else
		alpha = SettingsMotion.ease(T.Save.ToastIn, te / 0.2)
		dy = T.Save.ToastIn.From * (1 - SettingsMotion.ease(T.Save.ToastIn, te / T.Save.ToastIn.Time))
		if te > hold then
			local q = SettingsMotion.ease(T.Save.ToastOut, (te - hold) / T.Save.ToastOut.Time)
			alpha *= 1 - q
			dy -= 10 * q
		end
	end
	if te > hold + 0.25 then
		self._toastAt = nil
		toast.Visible = false
		release(self._gToast)
		return
	end
	toast.Visible = true
	put(toast, shifted(self:_toastBox(), 0, dy), self._canvas)
	toast.Rotation = rotation
	self._toastScale.Scale = scale
	apply(self._gToast, alpha * all)
end

----------------------------------------------------------------------------------------------------------- focus ring (pad)
function SettingsFinal._focusRect(self: any): Box?
	local focus = self._focus
	if focus == nil then
		return nil
	end
	local L = self._L
	if focus.Kind == "Row" then
		local rv = focus.Row
		local page = self._pages[self._tab]
		if page == nil or table.find(page.Rows, rv) == nil then
			return nil
		end
		return box(L.List.x, rv.Y - page.Scroll, L.List.w, rv.H)
	elseif focus.Kind == "Tab" then
		local tab = self._tabs[focus.Index]
		return box(L.Rail.x + tab.Dx, tab.Y, L.Rail.w, tab.H)
	elseif focus.Kind == "Button" then
		return self._boxes[focus.Object] -- canvas px (BACK, RESET, SAVE)
	end
	return nil
end

function SettingsFinal._renderRing(self: any, t: number, all: number)
	local ring = self._ring :: Frame
	local pad = self._L.Device == "Gamepad"
	local target = if pad then self:_focusRect() else nil
	if target == nil then
		ring.Visible = false
		if self._focus == nil then
			self._ringOnAt = math.huge
		end
		return
	end
	if self._ringOnAt == math.huge then
		self._ringOnAt = t
	end
	-- it comes in (M14: on row 1, 0.21 s into the open) on the open's clock, so a frozen preview shows it too
	local onAt = math.max(self._ringOnAt, if self._openAt == math.huge then math.huge else self._openAt + T.Open.FocusRing.Delay)
	local alpha = 0
	if self._phase ~= "closed" and t >= onAt then
		alpha = SettingsMotion.ease(T.Focus, (t - onAt) / T.Focus.Time) * all
	end
	ring.Visible = alpha > 0.001
	local key = self._ringKey
	local now = self:_focusKey()
	if key ~= now then
		self._ringFrom = if alpha < 0.05 then target else (self._ringShown or target) -- appearing: no glide
		self._ringAt = t
		self._ringKey = now
	end
	local u = SettingsMotion.ease(T.Focus, (t - self._ringAt) / T.Focus.Time)
	local rect = lerpBox(self._ringFrom or target, target, u)
	self._ringShown = rect
	put(ring, inflate(rect, 7), self._canvas)
	self._ringStroke.Transparency = 1 - alpha
	self._ringGlow.Transparency = 1 - 0.45 * alpha
end

function SettingsFinal._focusKey(self: any): string?
	local focus = self._focus
	if focus == nil then
		return nil
	end
	if focus.Kind == "Row" then
		return "Row" .. tostring(focus.Row.Order) .. "@" .. tostring(self._tab)
	elseif focus.Kind == "Tab" then
		return "Tab" .. focus.Index
	end
	return "Button" .. focus.Object.Name
end

-- What the pad's focus ring is on (a row, a tab, BACK / RESET / SAVE); the ring comes in when it first gets one.
function SettingsFinal._setFocus(self: any, focus: any)
	if focus == nil then
		self._ringOnAt = math.huge
	elseif self._focus == nil then
		self._ringOnAt = self:_now()
	end
	self._focus = focus
end

function SettingsFinal._focusRow(self: any, rv: any, fromSelection: boolean)
	if rv == nil then
		return
	end
	self:_setFocus({ Kind = "Row", Row = rv })
	if fromSelection then
		self:_scrollIntoView(rv)
	end
	self:_wake(self:_now() + 0.3)
end

function SettingsFinal._onSelection(self: any)
	local selected = GuiService.SelectedObject
	if selected == nil or not selected:IsDescendantOf(self.Gui) then
		return
	end
	local rv = self:_rowOf(selected)
	if rv ~= nil then
		self:_focusRow(rv, true)
		if self._L.Device == "Gamepad" and self._inkOn then
			self:_inkCall("Flick", rv.View.Gui, C.Green, 2)
		end
		return
	end
	for index, tab in self._tabs do
		if selected == tab.Button then
			self:_setFocus({ Kind = "Tab", Index = index })
			self:_wake(self:_now() + 0.3)
			return
		end
	end
	for _, object in { self._back, self._resetButton, self._saveButton, if self._lobbyShown then self._lobbyButton else nil } do
		if selected == object then
			self:_setFocus({ Kind = "Button", Object = object })
			self:_wake(self:_now() + 0.3)
			return
		end
	end
end

----------------------------------------------------------------------------------------------------------- scrolling (M15)
function SettingsFinal._scrollTo(self: any, target: number, instant: boolean?)
	local page = self._pages[self._tab]
	if page == nil then
		return
	end
	self._scrollWrite = true
	local t = self:_now()
	local goal = math.clamp(target, 0, page.Max)
	if instant then
		page.Scroll = goal
		page.ScrollTo = goal
		page.ScrollFor = 0
		page.ScrollAt = -1e9
	else
		local from = page.Scroll
		if t < page.ScrollAt + page.ScrollFor then
			from = lerp(page.ScrollFrom, page.ScrollTo, SettingsMotion.ease(T.Scroll, (t - page.ScrollAt) / page.ScrollFor))
		end
		page.ScrollFrom = from
		page.ScrollTo = goal
		page.ScrollAt = t
		page.ScrollFor = T.Scroll.Time + (T.Scroll.MaxTime - T.Scroll.Time) * clamp01(math.abs(goal - from) / 800)
	end
	self:_wake(t + page.ScrollFor + 0.05)
end

function SettingsFinal._scrollBy(self: any, delta: number)
	local page = self._pages[self._tab]
	if page == nil then
		return
	end
	local base = if page.ScrollFor > 0 then page.ScrollTo else page.Scroll
	self:_scrollTo(base + delta)
end

function SettingsFinal._scrollIntoView(self: any, rv: any)
	local page = self._pages[self._tab]
	if page == nil then
		return
	end
	local LL = self._L.List
	local top = rv.Y - LL.clipTop
	local bottom = top + rv.H
	local visible = LL.clipBottom - LL.clipTop
	local goal = if page.ScrollFor > 0 then page.ScrollTo else page.Scroll
	if top - 16 < goal then
		self:_scrollTo(top - 16)
	elseif bottom + 16 > goal + visible then
		self:_scrollTo(bottom + 16 - visible)
	end
end

-- Touch: the ScrollingFrame scrolls natively (momentum); the page follows it.
function SettingsFinal._onCanvas(self: any)
	local scroller = self._scroller :: ScrollingFrame
	if not scroller.ScrollingEnabled then
		return
	end
	local y = scroller.CanvasPosition.Y
	if math.abs(y - self._lastCanvasY) <= 0.5 then
		return
	end
	local page = self._pages[self._tab]
	if page == nil then
		return
	end
	local px = scroller.AbsoluteCanvasSize.Y / page.Content
	if px <= 0 then
		return
	end
	page.Scroll = math.clamp(y / px, 0, page.Max)
	page.ScrollTo = page.Scroll
	page.ScrollFor = 0
	self._lastCanvasY = y
	self:_wake(self:_now() + 0.1)
end

----------------------------------------------------------------------------------------------------------- tabs (M2)
function SettingsFinal._capturing(self: any): boolean
	local controller = self._keyBindsController
	if controller ~= nil and type(controller.IsCapturing) == "function" then
		local ok, busy = pcall(controller.IsCapturing, controller)
		return ok and busy == true
	end
	return false
end

function SettingsFinal._selectTab(self: any, index: number, pressed: boolean?)
	if self:_capturing() then
		return
	end
	local t = self:_now()
	local tab = self._tabs[index]
	if tab == nil then
		return
	end
	if pressed then
		tab.Press.DownAt = t
		tab.Press.UpAt = t + T.Press.Down.Time
	end
	if index == self._tab then
		self:_wake(t + 0.3)
		return
	end
	local from = self._tab
	local dir = if index > from then 1 else -1
	local old, new = self._pages[from], self._pages[index]
	-- the old title leaves through its copies
	self:_headerOut(from)
	old.LeaveAt = t
	old.LeaveDir = dir
	new.LeaveAt = nil
	new.EnterMode = "Tab"
	new.EnterAt = t
	new.EnterDir = dir
	new.Scroll, new.ScrollTo, new.ScrollFor = 0, 0, 0
	self._scrollWrite = true
	self._switch = { From = from, To = index, At = t, Dir = dir, HeadA = self._headA or 1 }
	self._tab = index
	self:_setHeaderText()
	-- the selected-tab splat jumps to the new tab and lands (CONTRACT §0; it is I2 now)
	self._splatPrev = from
	self._splatTab = index
	self._splatAt = t + T.SelectedSplat.Delay
	self._splatLanded = false
	self:_disarm(t)
	self:_lobbyDisarm(t)
	if self._hoverRow ~= nil then
		pcall(self._hoverRow.View.Hover, self._hoverRow.View, false)
		self._hoverRow = nil
	end
	self:_chain()
	self._app.Cue("Toggle")
	-- pad: the focus lands on the new page's first row (D14)
	if self._L.Device == "Gamepad" then
		local first = self:DefaultFocus()
		self:_setFocus(nil)
		task.delay(0.2, function()
			if self._tab == index and self._phase ~= "closed" then
				pcall(Kit.select, first)
				self:_onSelection()
				local rv = self:_rowOf(first)
				if rv ~= nil then
					self:_focusRow(rv, false) -- the ring lands on row 1 whatever the engine selected
				end
			end
		end)
	end
	local splatEnd = T.SelectedSplat.Delay + InkSplat.landEnd(InkSplat.Presets.Stamp)
	self:_wake(t + math.max(entranceEnd(new, "Tab"), splatEnd, 0.4) + 0.05)
end

function SettingsFinal._setHeaderText(self: any)
	local tab = FinalLayout.Tabs[self._tab]
	setText(self._title, tab.Title)
	setText(self._subtitle, tab.Subtitle)
end

-- The title / subtitle copies (made at bind) show the page being left; they fade from the header's alpha then.
function SettingsFinal._headerOut(self: any, from: number)
	local out = self._headOut
	release(out.Group)
	local tab = FinalLayout.Tabs[from]
	for _, pair in out.Parts do
		setText(pair.Copy, if pair.Source == self._title then tab.Title else tab.Subtitle)
	end
end

----------------------------------------------------------------------------------------------------------- footer (M11, M12)
function SettingsFinal._save(self: any, viaPad: boolean?)
	if self:_capturing() then
		return
	end
	local t = self:_now()
	local b = self._saveB
	b.Press.DownAt = t
	b.Press.UpAt = t + T.Press.Down.Time
	self._savedAt = t
	if viaPad then
		self:_setFocus({ Kind = "Button", Object = self._saveButton })
	end
	self:_inkCall("Press", self._saveButton, C.Green, 8)
	-- (2026-11-12, audit client_ui_hud#24) SAVE sends the pending saves now (SettingsController's and KeyBindsController's
	-- Flush; each goes 1 s after the last change otherwise), so "saved" holds even when the player leaves at once
	local binding = self._app.Settings
	if binding ~= nil and type(binding.Flush) == "function" then
		pcall(binding.Flush, binding)
	end
	local keyBinds = self._keyBindsController
	if keyBinds ~= nil and type(keyBinds.Flush) == "function" then
		pcall(keyBinds.Flush, keyBinds)
	end
	self:_showToast("SETTINGS SAVED")
	self._app.Cue("Start")
	self:_wake(t + T.Save.Pulse.Time + 0.05)
end

function SettingsFinal._showToast(self: any, text: string)
	local t = self:_now()
	self._toastLabel.Text = text
	self._toastAt = t
	release(self._gToast)
	if self._inkOn then
		self:_inkCall("Toast", self._toast, T.Save.ToastHold, { Move = false }) -- only the ink: the toast moves here
	end
	self:_wake(t + T.Save.ToastHold + 0.3)
end

function SettingsFinal._resetPress(self: any, viaPad: boolean?)
	if self:_capturing() then
		return
	end
	local t = self:_now()
	local b = self._resetB
	b.Press.DownAt = t
	b.Press.UpAt = t + T.Press.Down.Time
	if viaPad then
		self:_setFocus({ Kind = "Button", Object = self._resetButton })
	end
	if self._armedAt < -1e8 or t - self._armedAt > T.Reset.Disarm then
		-- first press: SURE? (red)
		self:_lobbyDisarm(t) -- one question at a time: an asking LOBBY lets go
		self._armedAt = t
		animTo(self._sure, 1, t)
		setText(self._resetLabel, "SURE?")
		self:_inkCall("Press", self._resetButton, C.Red, 6)
		self._app.Cue("Tick")
		task.delay(T.Reset.Disarm + 0.05, function()
			self:_wake(self:_now() + 0.2)
		end)
		self:_wake(t + 0.3)
		return
	end
	-- second press: this page's rows go back to their defaults, 40 ms apart
	self._armedAt = -1e9
	animTo(self._sure, 0, t)
	setText(self._resetLabel, "RESET")
	self:_inkCall("Press", self._resetButton, C.Green, 8)
	local index = 0
	for _, rv in self._pages[self._tab].Rows do
		if SETTING_KINDS[rv.Kind] and not (rv.Kind == "Key" and self._L.Device == "Gamepad") then
			pcall(rv.View.ResetToDefault, rv.View, T.Reset.Stagger * index)
			index += 1
		end
	end
	self._app.Cue("Toggle")
	self:_wake(t + T.Reset.Stagger * index + T.Reset.Slider.Time + 0.1)
end

function SettingsFinal._disarm(self: any, t: number)
	if self._armedAt > -1e8 then
		self._armedAt = -1e9
		animTo(self._sure, 0, t)
		setText(self._resetLabel, "RESET")
		self:_wake(t + T.Reset.Arm.Time)
	end
end

----------------------------------------------------------------------------------------------------------- LOBBY (2026-11-10)
-- Shown only in a match the player can leave (App.CanQuitMatch: a running match they are in; never greyed out), and
-- nowhere with the gui attribute LobbyButton = false. A request on its way keeps it up until the answer.
function SettingsFinal._lobbyWanted(self: any): boolean
	if self.Gui:GetAttribute(LOBBY_SWITCH) == false then
		return false
	end
	local stage = self._leave.Stage
	if self._lobbyForce or stage == "Sending" or stage == "Left" then
		return true
	end
	local can = self._app.CanQuitMatch
	if type(can) ~= "function" then
		return false
	end
	local ok, result = pcall(can)
	return ok and result == true
end

-- Shows / hides LOBBY to match _lobbyWanted. Hidden, nothing else changes: the SAVE toast and the pad's links are as
-- designed. `quiet` (Show, before its layout): only the state; otherwise the toast's box and the links follow at once
-- and, the screen up, it pops in.
function SettingsFinal._syncLobby(self: any, quiet: boolean?)
	local button = self._lobbyButton :: GuiButton
	local show = self:_lobbyWanted()
	if show == self._lobbyShown then
		return
	end
	local t = self:_now()
	local pops = show and not quiet and self._phase ~= "closed"
	self._lobbyShown = show
	self._lobbyPopAt = if pops then t else nil
	button.Visible = show
	if not show then
		QuitModel.resetLeave(self._leave)
		self._lobbySure = anim(0, T.Reset.Arm)
		self._lobbyTone = "Idle"
		self._lobbyB.Hover = anim(0, T.Hover)
		if self._hoverCtl == "Lobby" then
			self._hoverCtl = nil
		end
		local focus = self._focus
		if focus ~= nil and focus.Kind == "Button" and focus.Object == button then
			self:_setFocus(nil)
		end
	end
	if quiet then
		return
	end
	if self._L.Mode ~= "Board" then
		self:_applyStatic() -- touch: the footer re-flows (a narrow phone shares the width, a 4:3 tablet's version line steps aside)
	else
		put(self._toast, self:_toastBox(), self._canvas)
	end
	self:_chain()
	if pops then
		button.Size = UDim2.fromScale(0, 0) -- nothing of it shows before the next frame draws the pop
	end
	self:_wake(t + 0.4)
end

-- The model's stage changed (a press, the server's answer, a timer): the red art lights while it asks or leaves, a
-- fresh refusal starts the shake, and a button whose match is gone may hide now.
function SettingsFinal._lobbyChanged(self: any, t: number)
	local _, tone = QuitModel.leaveLabel(self._leave)
	animTo(self._lobbySure, if tone == "Armed" or tone == "Busy" then 1 else 0, t)
	if tone == "Refused" and self._lobbyTone ~= "Refused" then
		self._lobbyShakeAt = t
	end
	self._lobbyTone = tone
	self:_syncLobby(false)
	self:_wake(t + 0.4)
end

function SettingsFinal._lobbyDisarm(self: any, t: number)
	if self._leave.Stage == "Armed" then
		QuitModel.resetLeave(self._leave)
		self:_lobbyChanged(t)
	end
end

-- A press of LOBBY (click, tap, A). It asks first (the plan's D2): the first press only arms it (LEAVE? for 3 s), a
-- second one in time leaves the match through the menu facade's QUIT MATCH (App.QuitMatch(true): RequestLeaveMatch,
-- no toasts). With the gui attribute LobbyConfirm = false one press leaves, as the HUD's Lobby pill did. The answer
-- comes back through App.QuitChanged (_wireInput).
function SettingsFinal._lobbyPress(self: any)
	if not self._lobbyShown or self:_capturing() then
		return
	end
	local t = self:_now()
	local b = self._lobbyB
	b.Press.DownAt = t
	b.Press.UpAt = t + T.Press.Down.Time
	local app = self._app
	local leave = self._leave
	local action = QuitModel.pressLeave(leave, t, self.Gui:GetAttribute(LOBBY_CONFIRM) ~= false)
	if action == "Arm" then
		self:_disarm(t) -- one question at a time: RESET's SURE? lets go
		self:_inkCall("Press", self._lobbyButton, C.Red, 6)
		app.Cue("Tick")
	elseif action == "Send" then
		self:_inkCall("Press", self._lobbyButton, C.Red, 8)
		local sent: boolean, reason: string? = false, "Failed"
		if type(app.QuitMatch) == "function" then
			local ok, went, why = pcall(app.QuitMatch, true)
			if ok then
				sent, reason = went ~= false, why
			end
		end
		if sent then
			app.Cue("Select")
		else
			QuitModel.refuseLeave(leave, reason, t, true)
			app.Cue("Error")
		end
	elseif leave.Stage == "Refused" then
		app.Cue("Error") -- the request budget is spent: it shakes
	end
	self:_lobbyChanged(t)
end

-- The SAVE toast's box: as designed, or (LOBBY showing in its way) slid left, then narrowed, to end TOAST_GAP before
-- LOBBY; with no room for TOAST_MIN of its width it stays as designed (it covers the button while it shows).
function SettingsFinal._toastBox(self: any): Box
	local L = self._L
	local tb = L.Toast :: Box
	local lb = if self._lobbyShown then self._boxes[self._lobbyButton] else nil
	if lb == nil then
		return tb
	end
	local right = lb.x - TOAST_GAP
	if tb.x + tb.w <= right then
		return tb
	end
	local x = math.max(tb.x - (if L.Mode == "Board" then TOAST_SLIDE else 0), right - tb.w)
	local w = right - x
	if w < tb.w * TOAST_MIN then
		return tb
	end
	return box(x, tb.y, w, tb.h)
end

function SettingsFinal._pressBack(self: any)
	if self:_capturing() then
		return
	end
	local t = self:_now()
	local b = self._backB
	b.Press.DownAt = t
	b.Press.UpAt = t + T.Press.Down.Time
	self:_inkCall("Press", self._back, C.Red, 7)
	self._app.Cue("Back")
	self._app.Back()
end

function SettingsFinal._inkCall(self: any, method: string, ...: any)
	local ink = self._ink
	if not self._inkOn or ink == nil or type(ink[method]) ~= "function" then
		return
	end
	local ok, problem = pcall(ink[method], ink, ...)
	if not ok then
		warn("[SettingsFinal] ink " .. method .. " failed: " .. tostring(problem))
	end
	self._inkUntil = self:_now() + 5
	self:_ensureStepping()
end

----------------------------------------------------------------------------------------------------------- buttons / input
function SettingsFinal._wireButtons(self: any)
	local uiFx = self._uiFx
	local function hookButton(button: GuiButton, fn: () -> ())
		local handle = nil
		if uiFx ~= nil and type(uiFx.Button) == "function" then
			local ok, made = pcall(uiFx.Button, button, { HoverScale = 1, PressScale = 1, SelectionRing = false, Sound = false })
			handle = if ok then made else nil
		end
		if handle ~= nil and handle.Activated ~= nil then
			table.insert(self._connections, handle.Activated:Connect(fn))
		else
			table.insert(self._connections, button.Activated:Connect(fn))
		end
		Kit.bindActivate(button, fn)
	end
	local function track(button: GuiButton): Button
		local b: Button = { Button = button, Box = box(0, 0, 1, 1), Hover = anim(0, T.Hover), Press = { DownAt = -1e9, UpAt = -1e9 } }
		-- M4: touch / click feedback starts on the press, not the release
		table.insert(self._connections, button.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				local t = self:_now()
				b.Press.DownAt = t
				b.Press.UpAt = -1e9
				self:_wake(t + 0.3)
			end
		end))
		table.insert(self._connections, button.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				local t = self:_now()
				b.Press.UpAt = t
				self:_wake(t + T.Press.Up.Time + 0.05)
			end
		end))
		return b
	end
	self._resetB = track(self._resetButton)
	self._saveB = track(self._saveButton)
	self._backB = track(self._back)
	self._sure = anim(0, T.Reset.Arm)
	hookButton(self._resetButton, function()
		self:_resetPress(false)
	end)
	hookButton(self._saveButton, function()
		self:_save(false)
	end)
	hookButton(self._back, function()
		self:_pressBack()
	end)
	-- (2026-11-10) LOBBY: tracked and hooked like RESET
	self._lobbyB = track(self._lobbyButton)
	self._lobbySure = anim(0, T.Reset.Arm)
	hookButton(self._lobbyButton, function()
		self:_lobbyPress()
	end)
	for index, tab in self._tabs do
		hookButton(tab.Button, function()
			self:_selectTab(index, true)
		end)
		table.insert(self._connections, tab.Button.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch then
				local t = self:_now()
				tab.Press.DownAt = t
				tab.Press.UpAt = -1e9
				self:_wake(t + 0.3)
			end
		end))
		table.insert(self._connections, tab.Button.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch then
				tab.Press.UpAt = self:_now()
			end
		end))
	end
end

function SettingsFinal._wireInput(self: any)
	local app = self._app
	table.insert(self._connections, app.Settings.RowChanged:Connect(function(key: string, _value: any)
		local crosshair = string.sub(key, 1, 9) == "Crosshair"
		for _, page in self._pages do
			for _, rv in page.Rows do
				if rv.Key == key or (crosshair and rv.Kind == "Preview") then
					pcall(rv.View.Refresh, rv.View)
					if page.Index == self._tab and self._phase ~= "closed" then
						self:_wakeRow(rv)
					end
				end
			end
		end
	end))
	table.insert(self._connections, app.DeviceChanged:Connect(function()
		-- (2026-11-14, audit client_ui_hud#23) SettleDevice: the layout follows once the device has settled
		if SettingsFinal.SettleDevice == true then
			self._deviceSeq = (self._deviceSeq or 0) + 1
			local seq = self._deviceSeq
			task.delay(SettingsFinal.DeviceSettle, function()
				-- the last change only, and not after Destroy (it clears the connections)
				if self._deviceSeq == seq and #self._connections > 0 then
					self:_relayout(false)
				end
			end)
			return
		end
		self:_relayout(false)
	end))
	-- (2026-11-10) LOBBY: the facade says when the match facts change and what the server answered; the switch is live
	local matchChanged = (app :: any).MatchChanged
	if matchChanged ~= nil then
		table.insert(self._connections, matchChanged:Connect(function()
			self:_syncLobby(false)
		end))
	end
	local quitChanged = (app :: any).QuitChanged
	if quitChanged ~= nil then
		table.insert(self._connections, quitChanged:Connect(function(state: string, reason: string?)
			local t = self:_now()
			QuitModel.replyLeave(self._leave, state == "Left", reason, t)
			self:_lobbyChanged(t)
		end))
	end
	table.insert(self._connections, self.Gui:GetAttributeChangedSignal(LOBBY_SWITCH):Connect(function()
		self:_syncLobby(false)
	end))
	local controller = self._keyBindsController
	if controller ~= nil and controller.Changed ~= nil then
		local ok, connection = pcall(function(): any
			return controller.Changed:Connect(function()
				for _, page in self._pages do
					for _, rv in page.Rows do
						if rv.Kind == "Key" then
							pcall(rv.View.Refresh, rv.View)
						end
					end
				end
			end)
		end)
		if ok and connection ~= nil then
			table.insert(self._connections, connection)
		end
	end
	table.insert(self._connections, self._screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if self._viewOverride == nil then
			self:_relayout(false)
		end
	end))
	table.insert(self._connections, self._scroller:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		self:_onCanvas()
	end))
	table.insert(self._connections, GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		if self._phase ~= "closed" then
			self:_onSelection()
		end
	end))
	table.insert(self._connections, UserInputService.InputChanged:Connect(function(input: InputObject)
		if self._phase == "closed" or self._phase == "closing" then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			self:_pointerAt(input.Position)
		elseif input.UserInputType == Enum.UserInputType.MouseWheel and not self._scroller.ScrollingEnabled then
			if self:_over(self._list, input.Position) then
				self:_scrollBy(-input.Position.Z * WHEEL_STEP)
			end
		end
	end))
end

function SettingsFinal._over(_self: any, object: GuiObject, position: Vector3 | Vector2): boolean
	local p, s = object.AbsolutePosition, object.AbsoluteSize
	return position.X >= p.X and position.X <= p.X + s.X and position.Y >= p.Y and position.Y <= p.Y + s.Y
end

-- Mouse hover (M3): rows (the row's own Hover), tabs, RESET / SAVE / BACK; I4 droplets flick off what you enter.
function SettingsFinal._pointerAt(self: any, position: Vector3 | Vector2)
	local t = self:_now()
	local hovered: any = nil
	if self:_over(self._list, position) then
		local page = self._pages[self._tab]
		for _, rv in if page ~= nil then page.Rows else {} do
			if rv.Kind ~= "Header" and self:_over(rv.View.Gui, position) then
				hovered = rv
				break
			end
		end
	end
	if hovered ~= self._hoverRow then
		if self._hoverRow ~= nil then
			pcall(self._hoverRow.View.Hover, self._hoverRow.View, false)
			self:_wakeRow(self._hoverRow)
		end
		self._hoverRow = hovered
		if hovered ~= nil then
			pcall(hovered.View.Hover, hovered.View, true)
			self:_wakeRow(hovered)
		end
	end
	local control: string? = nil
	-- (2026-11-10) + LOBBY while it shows
	local buttons = { Reset = self._resetB, Save = self._saveB, Back = self._backB, Lobby = if self._lobbyShown then self._lobbyB else nil }
	for index, tab in self._tabs do
		if self:_over(tab.Button, position) then
			control = "Tab" .. index
		end
	end
	for name, b in buttons do
		if self:_over(b.Button, position) then
			control = name
		end
	end
	if control == self._hoverCtl then
		return
	end
	self._hoverCtl = control
	for index, tab in self._tabs do
		local on = control == "Tab" .. index and index ~= self._tab
		if on and tab.Hover.To < 0.5 then
			self:_inkCall("Flick", tab.Button, C.Green, 2)
		end
		animTo(tab.Hover, if on then 1 else 0, t)
	end
	for name, b in buttons do
		local on = control == name
		if on and b.Hover.To < 0.5 then
			self:_inkCall("Flick", b.Button, if name == "Back" then C.Red else C.Green, 2)
		end
		animTo(b.Hover, if on then 1 else 0, t)
	end
	self:_wake(t + T.Hover.Time + 0.05)
end

function SettingsFinal._bindPad(self: any, on: boolean)
	if on == self._padBound or Players.LocalPlayer == nil then
		return -- (specs and Edit previews have no player: nothing to bind)
	end
	self._padBound = on
	if not on then
		ContextActionService:UnbindAction(PAD_ACTION)
		return
	end
	ContextActionService:BindActionAtPriority(PAD_ACTION, function(_name: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
		if state ~= Enum.UserInputState.Begin or self._phase == "closed" or self._phase == "closing" then
			return Enum.ContextActionResult.Pass
		end
		if input.KeyCode == Enum.KeyCode.ButtonY then
			self:_save(true)
		else
			self:_resetPress(true)
		end
		return Enum.ContextActionResult.Sink
	end, false, PAD_PRIORITY, Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY)
end

----------------------------------------------------------------------------------------------------------- version line
function SettingsFinal._updateVersion(self: any)
	local version = self._version
	if version == nil then
		return
	end
	local player = Players.LocalPlayer
	if self._country == nil and player ~= nil then
		self._country = "…"
		task.spawn(function()
			local ok, code = pcall(function(): string
				return LocalizationService:GetCountryRegionForPlayerAsync(player)
			end)
			self._country = if ok and type(code) == "string" and code ~= "" then code else ""
		end)
	end
	local parts = { "V" .. tostring(game.PlaceVersion) .. " (BETA)" }
	local code = self._country
	if code ~= nil and code ~= "" and code ~= "…" then
		table.insert(parts, COUNTRY[code] or string.upper(code))
	end
	setText(version, table.concat(parts, " • "))
end

----------------------------------------------------------------------------------------------------------- MenuTypes.Screen
function SettingsFinal.Layout(self: any, _size: Vector2, _compact: boolean)
	-- the screen lays itself out from its own ScreenGui size and the device (PLAN §6)
	if self._phase == "closed" then
		self:_relayout(false)
	end
end

function SettingsFinal.Step(_self: any, _dt: number, _now: number)
	-- stepped by its own Heartbeat, only while something moves
end

function SettingsFinal._beginOpen(self: any)
	local t = self:_now()
	self._openAt = t
	self._phase = "opening"
	self._bgUnder = self._presentAt ~= nil and t - self._presentAt > 0.05
	local page = self._pages[self._tab]
	if page ~= nil then
		page.EnterMode = "Open"
		page.EnterAt = t
	end
	self._splatPrev = self._tab
	self._splatTab = self._tab
	self._splatAt = t + (T.SelectedSplat.OpenDelay or 0.12) -- I1: lands on the open tab just after the panel flash
	self._splatLanded = false
	self._openFlashed = false
	-- the open is over when the last row is in (and never before the footer, the splat's landing and the ring)
	local footer = T.Open.FooterScale.Delay + T.Open.FooterScale.Time
	local splat = (T.SelectedSplat.OpenDelay or 0.12) + InkSplat.landEnd(InkSplat.Presets.Stamp)
	self._openEnd = math.max(entranceEnd(page, "Open"), footer, splat, T.Open.FocusRing.Delay + T.Focus.Time) + 0.02
	self:_wake(t + self._openEnd + 0.05)
end

function SettingsFinal.Show(self: any)
	self._serial += 1
	local serial = self._serial
	self.Root.Visible = true
	self._app.Settings:Refresh()
	-- (2026-11-10) LOBBY starts at rest and shows only in a match that can be left (before the layout: the toast's box
	-- and the pad's links follow it)
	QuitModel.resetLeave(self._leave)
	self._lobbySure = anim(0, T.Reset.Arm)
	self._lobbyTone = "Idle"
	self._lobbyShakeAt = -1e9
	self:_syncLobby(true)
	self._lobbyPopAt = nil
	self:_relayout(false)
	for _, page in self._pages do
		page.LeaveAt = nil
		page.EnterMode = "Rest"
		for _, rv in page.Rows do
			pcall(rv.View.Refresh, rv.View)
		end
	end
	local page = self._pages[self._tab]
	if page ~= nil then
		page.EnterMode = "Open"
		page.Scroll, page.ScrollTo, page.ScrollFor = 0, 0, 0
	end
	self._scrollWrite = true
	self:_setHeaderText()
	self._switch = nil
	self._toastAt = nil
	self._armedAt = -1e9
	self._sure = anim(0, T.Reset.Arm)
	self:_setFocus(nil)
	self._ringKey = nil
	self._ringFrom = nil
	self._phase = "opening"
	self._openAt = math.huge
	self._presentAt = nil
	self._bgUnder = false
	self._closeAt = -1e9
	self._splatAt = math.huge
	self:_bindPad(true)
	self:_chain()
	-- the closed pose (everything faded against its live values) before UiScreens shows the screen
	self:_render(self:_now())
	local function present()
		if self._serial == serial then
			self._presentAt = self:_now()
		end
	end
	local function reveal()
		if self._serial == serial and self._openAt == math.huge then
			self:_beginOpen()
		end
	end
	local screens = self._screens
	if screens ~= nil then
		local select = if self:_device() == "Gamepad" then self:DefaultFocus() else nil
		screens:Show(SCREEN_NAME, { Select = select, OnPresent = present, OnReveal = reveal })
	else
		self.Gui.Enabled = true
		present()
		reveal()
	end
	task.delay(3, function() -- a reveal that never came (the wipe was interrupted): open anyway
		reveal()
	end)
	if self:_device() == "Gamepad" then
		task.delay(T.Open.FocusRing.Delay, function()
			if self._serial == serial then
				pcall(Kit.select, self:DefaultFocus())
				self:_onSelection()
				local first = self:_rowOf(self:DefaultFocus())
				if first ~= nil then
					self:_focusRow(first, false) -- the ring appears on row 1 (M14), whatever the engine selected
				end
			end
		end)
	end
end

function SettingsFinal.Hide(self: any)
	self._serial += 1
	local serial = self._serial
	self.Root.Visible = false
	self:_bindPad(false)
	if self._hoverRow ~= nil then
		pcall(self._hoverRow.View.Hover, self._hoverRow.View, false)
		self._hoverRow = nil
	end
	local function finish()
		if self._serial ~= serial then
			return
		end
		self._phase = "closed"
		self:_stopStepping()
		local screens = self._screens
		if screens ~= nil then
			screens:Hide(SCREEN_NAME, { Transition = "None" })
		end
		self.Gui.Enabled = false
		-- the screen is off: put every faded value back (the next Show snapshots them again)
		self:_releaseAll()
		self._boardScale.Scale = self._L.BoardScale
		self._toastAt = nil
		self._toast.Visible = false
		self._ring.Visible = false
		QuitModel.resetLeave(self._leave) -- (2026-11-10) LOBBY is at rest once the screen is off
		if self._ink ~= nil then
			pcall(self._ink.Clear, self._ink)
		end
		self._inkBusy = false
		self._inkUntil = -1e9
	end
	if self._phase ~= "closed" and self._openAt ~= math.huge then
		local t = self:_now()
		self._phase = "closing"
		self._closeAt = t
		-- the rows on screen fold bottom-first (22 ms apart); the hidden ones go at once
		local page = self._pages[self._tab]
		if page ~= nil then
			local LL = self._L.List
			local onScreen = {}
			for _, rv in page.Rows do
				local top = rv.Y - page.Scroll
				rv.Fold = 0
				if top + rv.H > LL.clipTop and top < LL.clipBottom then
					table.insert(onScreen, rv)
				end
			end
			for i = #onScreen, 1, -1 do
				onScreen[i].Fold = #onScreen - i
			end
		end
		self:_inkCall("Close")
		self:_wake(t + 0.4)
		task.delay(T.Close.Screen.Delay + T.Close.Screen.Time + 0.01, finish)
	else
		finish()
	end
end

function SettingsFinal._releaseAll(self: any)
	for _, g in { self._gBg, self._gFades, self._gRest, self._gPanel, self._gHead, self._gBack, self._gFooter, self._gToast } do
		release(g)
	end
	if self._headOut ~= nil then
		release(self._headOut.Group)
		for _, pair in self._headOut.Parts do
			pair.Copy.Visible = false
		end
	end
	for _, tab in self._tabs do
		release(tab.Group)
	end
	for _, page in self._pages do
		for _, rv in page.Rows do
			release(rv.Group)
		end
	end
end

function SettingsFinal.DefaultFocus(self: any): GuiObject?
	local page = self._pages[self._tab]
	if page ~= nil then
		for _, rv in page.Rows do
			if rv.Focus ~= nil and (rv.Kind ~= "Key" or self._L.Device ~= "Gamepad") then
				return rv.Focus
			end
		end
	end
	local tab = self._tabs[self._tab]
	return if tab ~= nil then tab.Button else nil
end

function SettingsFinal.HandleAdjust(self: any, object: GuiObject, direction: number): boolean
	local rv = self:_rowOf(object)
	if rv == nil or self:_capturing() then
		return false
	end
	if rv.Kind == "Key" or rv.Kind == "Header" or rv.Kind == "Preview" then
		return false
	end
	self:_focusRow(rv, false)
	self:_wakeRow(rv)
	local ok, handled = pcall(rv.View.Adjust, rv.View, direction)
	return ok and handled == true
end

function SettingsFinal.HandleTab(self: any, direction: number): boolean
	if self:_capturing() then
		return true -- a key box is listening: Q / E are keys now
	end
	local count = #self._tabs
	local index = ((self._tab - 1 + (if direction < 0 then -1 else 1)) % count) + 1
	self:_selectTab(index, false)
	return true
end

function SettingsFinal.Destroy(self: any)
	self:_stopStepping()
	self:_bindPad(false)
	for _, connection in self._connections do
		pcall(function()
			connection:Disconnect()
		end)
	end
	table.clear(self._connections)
	self:_destroyPages()
	if self._ink ~= nil then
		pcall(self._ink.Destroy, self._ink)
	end
	local bridge = self.Gui:FindFirstChild(BRIDGE_NAME)
	if bridge ~= nil then
		bridge:Destroy()
	end
	-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) the template as authored again: what this screen made
	-- goes, the row prototypes go back into the List, every part's look and place is put back, and the gui is no longer
	-- "already bound", so a later bind on the same ScreenGui works (it fell back to the classic settings before)
	if self._restore ~= nil then
		UiRestore.restore(self._restore, RUNTIME)
		self._restore = nil
	end
	self.Gui:SetAttribute("SettingsBound", nil)
	self._blank:Destroy()
	self.Root:Destroy()
end

----------------------------------------------------------------------------------------------------------- dev bridge
function SettingsFinal._inspect(self: any): { [string]: any }
	local page = self._pages[self._tab]
	local rows = {}
	local kinds = {}
	if page ~= nil then
		for _, rv in page.Rows do
			table.insert(rows, rv.Key or rv.Item.Action or rv.Item.Label)
			table.insert(kinds, rv.Kind)
		end
	end
	local L = self._L
	local splat = self._selSplat :: GuiObject?
	return {
		Tab = self._tab,
		TabId = FinalLayout.Tabs[self._tab].Id,
		Phase = self._phase,
		Layout = L.Mode,
		Device = L.Device,
		TenFoot = L.TenFoot,
		BoardScale = self._boardScale.Scale,
		Canvas = { L.W, L.H },
		Rows = rows,
		Kinds = kinds,
		RowHeight = L.List.rowH,
		Scroll = if page ~= nil then page.Scroll else 0,
		MaxScroll = if page ~= nil then page.Max else 0,
		EdgeTop = self._edgeTop.Visible,
		EdgeBottom = self._edgeBottom.Visible,
		Armed = self._armedAt > -1e8,
		ResetLabel = textLabels(self._resetLabel)[1] and textLabels(self._resetLabel)[1].Text or nil,
		Toast = if self._toastAt ~= nil then self._toastLabel.Text else nil,
		Stepping = self._heartbeat ~= nil,
		Busy = self:_busy(self:_now()),
		Focus = self:_focusKey(),
		Ring = self._ring.Visible,
		Glyphs = self._glyphs.LB.Visible,
		InkOn = self._inkOn,
		InkCalls = if self._ink ~= nil and self._ink.Calls ~= nil then #self._ink.Calls else nil,
		Rows_Module = if self._rowsModule == StandIn.Rows then "StandIn" else "FinalRows",
		Ink_Module = if self._ink ~= nil and self._ink.StandIn then "StandIn" elseif self._ink ~= nil then "SettingsInk" else "Off",
		SplatTab = if splat ~= nil and splat.Visible then self._splatTab else nil,
		KeyBinds = self._keyBindsController ~= nil,
		StandInTemplate = self.Gui:GetAttribute("StandIn") == true,
		-- (2026-11-10) LOBBY: shown, the model's stage / last refusal / requests sent, what the button reads, its place
		Lobby = (function(): { [string]: any }
			local text, tone = QuitModel.leaveLabel(self._leave)
			local label = textLabels(self._lobbyLabel)[1]
			return {
				Shown = self._lobbyShown,
				Made = self._lobbyMade,
				Stage = self._leave.Stage,
				Reason = self._leave.Reason,
				Sent = self._leave.Sent,
				Tone = tone,
				Text = text,
				Label = if label ~= nil then label.Text else nil,
				Confirm = self.Gui:GetAttribute(LOBBY_CONFIRM) ~= false,
				Shaking = self:_now() - self._lobbyShakeAt < T.Rebind.Shake.Time,
				Box = self._boxes[self._lobbyButton],
				ToastBox = self:_toastBox(),
			}
		end)(),
	}
end

function SettingsFinal._installBridge(self: any)
	local bridge = Instance.new("BindableFunction")
	bridge.Name = BRIDGE_NAME
	bridge.OnInvoke = function(verb: string, arg: any, arg2: any): any
		if verb == "Inspect" or verb == "State" then
			return self:_inspect()
		elseif verb == "Tab" then
			self:_selectTab(arg, true)
			return self._tab
		elseif verb == "Press" then
			if arg == "Save" then
				self:_save(false)
			elseif arg == "Reset" then
				self:_resetPress(false)
			elseif arg == "Back" then
				self:_pressBack()
			elseif arg == "PadY" then
				self:_save(true)
			elseif arg == "PadX" then
				self:_resetPress(true)
			elseif arg == "Lobby" then
				self:_lobbyPress()
			elseif type(arg) == "string" and string.sub(arg, 1, 3) == "Tab" then
				self:_selectTab(tonumber(string.sub(arg, 4)) or 1, true)
			else
				return false
			end
			return true
		elseif verb == "Device" then
			self._deviceOverride = arg
			self:_relayout(false)
			return self._L.Mode
		elseif verb == "TenFoot" then
			self._tenFootOverride = arg
			self:_relayout(false)
			return self._L.BoardScale
		elseif verb == "Viewport" then
			self._viewOverride = arg
			self:_relayout(false)
			return { self._L.W, self._L.H }
		elseif verb == "Freeze" then
			if arg == false then
				self._frozen = nil
				if self:_busy(self:_now()) then
					self:_ensureStepping()
				end
			else
				self._frozen = if type(arg) == "number" then arg else os.clock()
				self:_stopStepping()
				self:_render(self._frozen)
			end
			return self._frozen
		elseif verb == "At" then
			-- render the moment `arg` seconds after the open (frozen clock)
			local base = if self._openAt ~= math.huge then self._openAt else self:_now()
			self._frozen = base + (arg or 0)
			self:_stopStepping()
			self:_render(self._frozen)
			return self._frozen
		elseif verb == "Step" then
			local t = (self._frozen or os.clock()) + (arg or 1 / 60)
			self._frozen = t
			self:_render(t)
			return t
		elseif verb == "Scroll" then
			self:_scrollTo(arg, arg2 ~= true)
			if self._frozen ~= nil then
				self:_render(self._frozen)
			end
			local page = self._pages[self._tab]
			return if page ~= nil then page.ScrollTo else 0
		elseif verb == "Focus" then
			local page = self._pages[self._tab]
			local rv = if page ~= nil then page.Rows[arg] else nil
			if rv ~= nil and rv.Focus ~= nil then
				pcall(Kit.select, rv.Focus)
				self:_focusRow(rv, true)
				if self._frozen ~= nil then
					self:_render(self._frozen)
				end
				return true
			elseif type(arg) == "string" then
				for _, object in { self._back, self._resetButton, self._saveButton, self._lobbyButton } do
					if object.Name == arg then
						self:_setFocus({ Kind = "Button", Object = object })
					end
				end
				for index, tab in self._tabs do
					if arg == "Tab" .. index then
						self:_setFocus({ Kind = "Tab", Index = index })
					end
				end
				if self._frozen ~= nil then
					self:_render(self._frozen)
				end
				return true
			end
			return false
		elseif verb == "Hover" then
			-- previews: hover a row (index) or a control ("Save", "Reset", "Back", "Tab2") as if the mouse were there
			local t = self:_now()
			if type(arg) == "number" then
				local page = self._pages[self._tab]
				local rv = if page ~= nil then page.Rows[arg] else nil
				if rv ~= nil then
					pcall(rv.View.Hover, rv.View, arg2 ~= false)
					self._hoverRow = if arg2 ~= false then rv else nil
				end
			else
				for name, b in { Reset = self._resetB, Save = self._saveB, Back = self._backB, Lobby = self._lobbyB } do
					if name == arg then
						animTo(b.Hover, if arg2 ~= false then 1 else 0, t)
					end
				end
				for index, tab in self._tabs do
					if arg == "Tab" .. index then
						animTo(tab.Hover, if arg2 ~= false then 1 else 0, t)
					end
				end
			end
			self:_wake(t + 0.3)
			return true
		elseif verb == "Show" then
			self:Show()
			return true
		elseif verb == "Hide" then
			self:Hide()
			return true
		elseif verb == "Rows" then
			local list = {}
			local page = self._pages[arg or self._tab]
			for _, rv in if page ~= nil then page.Rows else {} do
				table.insert(list, { Key = rv.Key, Action = rv.Item.Action, Label = rv.Item.Label, Kind = rv.Kind, Y = rv.Y, H = rv.H, Order = rv.Order })
			end
			return list
		elseif verb == "Lobby" then
			-- (2026-11-10) previews / playtests: "Force" (true: show LOBBY without a match, false: back to the rule),
			-- "Refuse" (a stand-in refusal, e.g. "InCombat": the shake), "Sync" (read the rule again)
			if arg == "Force" then
				self._lobbyForce = arg2 == true
				self:_syncLobby(false)
			elseif arg == "Refuse" then
				local t = self:_now()
				QuitModel.refuseLeave(self._leave, if type(arg2) == "string" then arg2 else "InCombat", t)
				self:_lobbyChanged(t)
			elseif arg == "Sync" then
				self:_syncLobby(false)
			end
			if self._frozen ~= nil then
				self:_render(self._frozen)
			end
			return self:_inspect().Lobby
		elseif verb == "InkCalls" then
			return if self._ink ~= nil then self._ink.Calls else nil
		elseif verb == "InkRecorder" then
			-- specs: record the ink moments (SettingsFinal.StandIn's ink) instead of drawing them
			if self._ink ~= nil and not self._ink.StandIn then
				pcall(self._ink.Destroy, self._ink)
			end
			self._ink = StandIn.ink(self._inkLayer, nil)
			self._inkOn = true
			return true
		end
		return nil
	end
	bridge.Parent = self.Gui
end

return SettingsFinal
