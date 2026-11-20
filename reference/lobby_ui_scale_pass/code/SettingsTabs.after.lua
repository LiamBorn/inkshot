--!strict
--[[
	SettingsTabs — the SETTINGS screen on the NewInkShot design: five top tabs GENERAL · VISUALS · KEYBINDS · CROSSHAIR · AUDIO,
	the list on the left, the info panel on the right, the pink X (Figma Splatoon UI › NewInkShot 2400:367 / 728 / 1131 / 1386 /
	1602, imported as StarterGui.UI.Drafts.SettingsScreen_Tabs with Design = "Tabs"). User, 2026-11-18: "Build it" (plan
	reference/settings_newinkshot/PLAN.md, every ★ of §8; the preview reference/settings_newinkshot/preview/settingsnew.js is the
	motion spec; the contract build/CONTRACT.md §3-§4). Record: reference/settings_newinkshot/build/binder/CHANGES.md.

	A MenuTypes.Screen the Settings facade builds for a template with Design = "Tabs": SettingsTabs.new(app, parent, gui,
	screens), Show / Hide / Layout / Step / DefaultFocus / HandleBack / HandleAdjust / HandleTab / Destroy (FinalSettings,
	Design = "Final", stays in the place as the rollback). Rows come from Model.TabsLayout and edit SettingsController through
	the screen's own SettingsBinding (auto-save stays; ★ D26 a flush when the screen closes).
	  M1  open at UiScreens' OnReveal (the SPAWN wipe, Speed 3): squares, status line, tabs drop in 50 ms apart, the panels
	      fade + grow 0.97 -> 1, the info header, the rows 40 ms apart, the X pops, the foot plates and the pad hint line
	  M2  tab switch (click, Q / E, LB / RB): plates white <-> #0A0514 42 %, labels navy <-> white, the new tab pops 1.05, the old
	      rows leave, the new ones rise 35 ms apart, the info header swaps to the tab's first row (★ D22)
	  M3 / M14  hover / pad focus: your white 3 px outline + the info header follows; M4 tabs grow 1.05; M5 the X / foot press
	  M6-M10, M13  the rows (SettingsTabs.Rows); M9 / M13 pop-outs (SettingsTabs.Popup)
	  M11 scroll: 90 px per wheel notch (0.42 s Cubic Out), touch drag, pad focus keeps the row in view; the thumb only when the
	      tab is longer than the panel (★ D17)
	  M12 close: the visible rows fold bottom-first, then the window fades + shrinks to 0.985; no wipe
	  M15 RESET TAB (only while the tab differs from its defaults, SURE? first, ★ D12) and LOBBY (only in a match you can leave,
	      LEAVE? first, ★ D11): they pop in when usable (your hide-until-usable rule)
	  E2  the world behind blurs (Lighting BlurEffect "SettingsTabsBlur", the gui attribute Blur, 12)
	Devices (PLAN §6): PC (window ×min(W/1920, H/1080)), console (×0.92, hint line A / B / X / Y, LB / RB, row 1 focused, KEYBINDS
	read-only), tablet (touch, the window fills 96 %), phone (touch under 500 px tall: ×0.95, the X beside the tabs, captions
	hidden); no KEYBINDS tab on touch (★ D15); no status line on touch. No ink (★ D4). Nothing steps while the screen is idle.
	DevBridge (Studio): BindableFunction "TabsBridge" in the screen clone (Inspect, Tab, Press, Row, Device, TenFoot, Viewport,
	Freeze, At, Step, Scroll, Focus, Hover, Match).
	Owner: the build's binder helper (2026-11-18).
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Menus = script.Parent.Parent
local Kit = require(Menus.Kit)
local QuitModel = require(Menus.Model.QuitModel)
local SettingsBinding = require(Menus.Model.SettingsBinding)
local TabsLayout = require(Menus.Model.TabsLayout)
local Util = require(script.Util)
local Rows = require(script.Rows)
local Popup = require(script.Popup)
local StandIn = require(script.StandIn)

local SCREEN_NAME = "SettingsScreen"
local BRIDGE_NAME = "TabsBridge"
local PAD_ACTION = "SettingsTabsPad"
local BACK_ACTION = "SettingsTabsBack"
local PAD_PRIORITY = 3101 -- one above the menu facade's bindings (3100), only while this screen is up
local BLUR_NAME = "SettingsTabsBlur"
local LOBBY_SWITCH, LOBBY_CONFIRM = "LobbyButton", "LobbyConfirm"
local RUNTIME = "SettingsTabsRuntime"
local PROTO_NAMES = { Slider = "SliderRow", Toggle = "ToggleRow", Drop = "DropRow", Key = "KeyRow", Swatch = "SwatchRow" }
local PROTO_SIZE = { SliderRow = 108.5, ToggleRow = 73, DropRow = 73, KeyRow = 72, SwatchRow = 72 }

local SettingsTabs = {}
SettingsTabs.__index = SettingsTabs

SettingsTabs.Design = "Tabs"
SettingsTabs.Window = table.freeze({ W = 1148.83, H = 819.84 })
SettingsTabs.List = table.freeze({ X = 11, Top = 18, Gap = 11.5, Bottom = 18, RowW = 514 }) -- the template's (Figma) spacing
SettingsTabs.TvScale = 0.92 -- console: the window inside the TV's title-safe area
SettingsTabs.PhoneScale = 0.95
SettingsTabs.TabletFill = 0.96
SettingsTabs.PhonePt = 500 -- a touch screen under 500 px tall is a phone
SettingsTabs.PhoneK = 1.3 -- the plan's phone canvas: 1.3 canvas px per pt (the window is x0.95 of it)
-- (2026-11-20, lobby UI scale pass S4) the window's content on a phone: touch has no KEYBINDS tab, so the widest part
-- is the info panel (its right edge 992.5; the X beside four tabs ends at ~918). Was 1123.4 (five tabs + the X), which
-- drew phones ~12 % smaller than they fit (rows 41 pt on an iPhone SE)
SettingsTabs.PhoneContentW = 993
SettingsTabs.PhoneEdge = 6 -- pt kept at the top and the bottom on a phone
SettingsTabs.HeaderPreviewDy = 206.7 -- CROSSHAIR: the info header sits under the preview box (your board)
-- (lead, 2026-11-19, the user: "Fix the crosshair preview corner marks") the preview draws the real match crosshair (a ring, a
-- dot and four spread lines at +-177, +-56 of the rig's 200-px box): at match size the four lines stood past the preview box's
-- sides. At 68 % every line fits inside the box even at the longest LINE LENGTH (30); it also draws in its own clipping frame.
SettingsTabs.PreviewScale = 0.68

local function cue(self: any, name: string)
	local app = self._app
	if app ~= nil and type(app.Cue) == "function" then
		pcall(app.Cue, name)
	end
end

local function playerScripts(): Instance?
	local player = Players.LocalPlayer
	return if player ~= nil then player:FindFirstChild("PlayerScripts") else nil
end

----------------------------------------------------------------------------------------------------------- bind
function SettingsTabs.new(app: any, parent: Frame, gui: ScreenGui, screens: any?): any
	if gui:GetAttribute("SettingsBound") == true then
		error("the SettingsScreen clone is already bound", 0)
	end
	local restore: any = nil
	local uiRestore = Util.tryRequire(Menus.Parent.Parent.Parent:FindFirstChild("UI") and Menus.Parent.Parent.Parent.UI:FindFirstChild("UiRestore"))
	if uiRestore ~= nil and type(uiRestore.capture) == "function" then
		local ok, snap = pcall(uiRestore.capture, gui)
		restore = if ok then snap else nil
	end
	local screenFrame = Util.need(gui, "Screen") :: Frame
	local window = Util.need(screenFrame, "Window") :: Frame
	local tabsFrame = Util.need(window, "Tabs") :: Frame
	local closeButton = Util.need(window, "Close") :: GuiButton
	local list = Util.need(window, "List") :: Frame
	local rowsFrame = Util.need(list, "Rows") :: GuiObject
	local info = Util.need(window, "Info") :: Frame
	local protoHolder = Util.find(gui, "Prototypes")
	if protoHolder == nil then
		error(gui:GetFullName() .. ".Prototypes is missing", 0)
	end
	-- the window in design px under one UIScale (the importer may have laid it out in scale)
	local W = SettingsTabs.Window
	if window.Size.X.Scale ~= 0 or window.Size.Y.Scale ~= 0 or window.Size.X.Offset < 2 then
		window.Size = UDim2.fromOffset(W.W, W.H)
	end
	W = { W = window.Size.X.Offset, H = window.Size.Y.Offset }
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	Util.normalize(window, W.W, W.H)
	local fit = Util.scaleOf(window, "Fit")

	-- prototypes leave the template: detached copies, Offset design px
	local protos: { [string]: Frame } = {}
	for _, proto in protoHolder:GetChildren() do
		if proto:IsA("GuiObject") then
			local copy = proto:Clone() :: any
			local h = PROTO_SIZE[proto.Name]
			if copy.Size.X.Scale ~= 0 or copy.Size.Y.Scale ~= 0 then
				copy.Size = UDim2.fromOffset(if string.sub(proto.Name, 1, 7) == "Outline" then 521 else 514, h or (if proto.Name == "Outline108" then 119.5 else 84))
			end
			Util.normalize(copy, copy.Size.X.Offset, copy.Size.Y.Offset)
			protos[proto.Name] = copy
		end
	end
	protoHolder.Parent = nil
	local root = Util.frame("Settings", parent)
	root.Visible = false

	local self: any = setmetatable({
		Id = "Settings",
		Root = root,
		Gui = gui,
		_app = app,
		_screens = screens,
		_screen = screenFrame,
		_window = window,
		_fit = fit,
		_tabsFrame = tabsFrame,
		_close = closeButton,
		_list = list,
		_rows = rowsFrame,
		_info = info,
		_protos = protos,
		_protoHolder = protoHolder,
		_squares = Util.find(screenFrame, "Squares"),
		_status = Util.find(screenFrame, "ServerStatus"),
		_pages = {},
		_tabs = {},
		_connections = {},
		_tabIndex = 1,
		_phase = "closed",
		_openAt = math.huge,
		_closeAt = -1e9,
		_switch = nil,
		_serial = 0,
		_heartbeat = nil,
		_busyUntil = -1e9,
		_frozen = nil,
		_hoverRow = nil,
		_hoverPart = nil,
		_focus = nil,
		_popup = nil,
		_deviceOverride = nil,
		_tenFootOverride = nil,
		_viewOverride = nil,
		_padBound = false,
		_backBound = false,
		_leave = QuitModel.newLeave(),
		_restore = restore,
		_uiRestore = uiRestore,
	}, SettingsTabs)
	self.M = Util.motion(Menus)
	self.MotionName = if self.M == Util.Fallback then "Fallback" else "SettingsTabsMotion"

	-- the screen's own binding over the app's settings source (every field the five tabs edit, 🆕 ones included)
	local source = if app.Settings ~= nil then (app.Settings :: any)._source else nil
	if source ~= nil then
		self._binding = SettingsBinding.new(source, { { Id = "Tabs", Label = "", Icon = "", Rows = TabsLayout.bindingRows() } } :: any)
	else
		self._binding = app.Settings
	end
	self._fields = (require(ReplicatedStorage.Shared.Config.SettingsConfig) :: any).Fields
	local ps = playerScripts()
	-- KeyBindsController (specs hand the screen a fake as App.KeyBindsController)
	self._keys = (app :: any).KeyBindsController or Util.tryRequire(Util.findModule(ps, "KeyBindsController"))
	-- the live crosshair preview's module (2026-11-19: specs and Edit previews, which have no LocalPlayer, hand it over as
	-- App.CrosshairPreview)
	self._crosshairModule = (app :: any).CrosshairPreview or Util.tryRequire(Util.findModule(ps, "CrosshairPreview"))

	self:_bindTemplate()
	self:_wireInput()
	if RunService:IsStudio() then
		self:_installBridge()
	end
	gui:SetAttribute("SettingsBound", true)
	self:_relayout(true)
	if uiRestore ~= nil and restore ~= nil and type(uiRestore.markNew) == "function" then
		pcall(uiRestore.markNew, restore, RUNTIME)
	end
	return self
end

-- the tabs, the X, the info panel, the foot and the runtime parts (the outline layer, the pop-out layer, the pad glyphs)
function SettingsTabs._bindTemplate(self: any)
	local M = self.M
	for i = 1, 5 do
		local button = self._tabsFrame:FindFirstChild("Tab" .. i) :: any
		if button == nil then
			error(self._tabsFrame:GetFullName() .. ".Tab" .. i .. " is missing", 0)
		end
		local layoutTab = TabsLayout.Tabs[i]
		local label = button:FindFirstChild("Label")
		local labels = Util.textLabels(label)
		local front, shadow = labels[1], labels[2]
		if front ~= nil and shadow == nil then
			-- a plain label (the selected tab's look): its white-state shadow is a copy, 2 / 2 px, #1C0A17 at 80 %
			local copy = front:Clone()
			copy.Name = "LabelShadow"
			copy.TextColor3 = M.C.TabLabelShadow
			copy.TextTransparency = 0.2
			copy.ZIndex = math.max(1, front.ZIndex - 1)
			copy.Position = front.Position + UDim2.fromOffset(2, 2)
			copy:SetAttribute(RUNTIME, true)
			copy.Parent = front.Parent
			shadow = copy
		end
		if front ~= nil then
			Util.setText(label, layoutTab.Label)
			if shadow ~= nil then
				shadow.Text = layoutTab.Label
			end
		end
		local tab = {
			Index = i,
			Id = layoutTab.Id,
			Button = button,
			Plate = button:FindFirstChild("Plate"),
			Shadow = button:FindFirstChild("Shadow"),
			Front = front,
			LabelShadow = shadow,
			Box = Util.boxOf(button),
			Scale = Util.scaleOf(button, "Pop"),
			Hover = Util.anim(0, M.T.Hover),
			Press = Util.press(),
			Sel = Util.anim(if i == 1 then 1 else 0, M.T.Tab.Swap),
			PopAt = -1e9,
			Group = Util.group("Tab" .. i, { button }),
			Shown = true,
		}
		button.AutoButtonColor = false
		button.Selectable = true
		local blank = Instance.new("Frame")
		blank.Name = "NoSelection"
		blank.BackgroundTransparency = 1
		blank.Size = UDim2.fromScale(0, 0)
		blank:SetAttribute(RUNTIME, true)
		blank.Parent = button
		button.SelectionImageObject = blank
		self._tabs[i] = tab
	end
	-- the selected tab's drop shadow: every tab gets one (a copy of the template's, as wide as its tab), drawn only when selected
	local source = nil
	for _, tab in self._tabs do
		local sh = tab.Shadow
		if sh ~= nil and sh:IsA("ImageLabel") and sh.Visible and sh.ImageTransparency < 0.99 then
			source = tab -- the selected tab's (the template shows Tab1 selected)
			break
		end
	end
	if source == nil then
		for _, tab in self._tabs do
			if tab.Shadow ~= nil and tab.Shadow:IsA("ImageLabel") then
				source = tab
				break
			end
		end
	end
	local labelBase = 0.2 -- #1C0A17 at 80 % (your white labels)
	for _, tab in self._tabs do
		local ls = tab.LabelShadow
		if ls ~= nil and ls ~= tab.Front and ls.Visible and ls.TextTransparency < 0.99 then
			labelBase = ls.TextTransparency
			break
		end
	end
	for _, tab in self._tabs do
		tab.LabelShadowBase = labelBase
		if tab.LabelShadow ~= nil then
			tab.LabelShadow.Visible = true
		end
		if source ~= nil then
			tab.ShadowBase = (source.Shadow :: any).ImageTransparency
			if tab.ShadowBase >= 0.99 then
				tab.ShadowBase = 0.55
			end
			if tab.Shadow ~= nil then
				tab.Shadow.Visible = true
			end
			if tab.Shadow == nil then
				local sb = Util.boxOf(source.Shadow)
				local copy = source.Shadow:Clone()
				copy:SetAttribute(RUNTIME, true)
				Util.place(copy, sb.x, sb.y, sb.w * tab.Box.w / math.max(source.Box.w, 1), sb.h)
				copy.Parent = tab.Button
				tab.Shadow = copy
			end
		end
		if tab.Plate ~= nil and tab.Shadow ~= nil then
			tab.Shadow.ZIndex = math.max(1, tab.Plate.ZIndex - 1)
		end
	end
	-- the X
	local close = self._close
	self._closeB = { Scale = Util.scaleOf(close, "Pop"), Hover = Util.anim(0, M.T.Hover), Press = Util.press(), Group = Util.group("Close", { close }) }
	close.Selectable = false
	-- the list
	local rows = self._rows :: any
	if rows:IsA("ScrollingFrame") then
		rows.ScrollingEnabled = false
		rows.ScrollBarThickness = 0
		rows.CanvasSize = UDim2.new()
	end
	rows.ClipsDescendants = true
	self._thumb = self._list:FindFirstChild("Thumb")
	self._listPanel = self._list:FindFirstChild("Panel")
	self._listScale = Util.scaleOf(self._list, "Pop")
	self._divider = self._window:FindFirstChild("Divider")
	self._dividerScale = if self._divider ~= nil then Util.scaleOf(self._divider, "Pop") else nil
	self._infoScale = Util.scaleOf(self._info, "Pop")
	local layer = Util.frame("PopupLayer", self._list)
	local lb = Util.boxOf(self._list)
	layer.Position = UDim2.fromOffset(lb.w / 2, lb.h / 2)
	layer.Size = UDim2.fromOffset(lb.w, lb.h)
	layer.ZIndex = 50
	layer:SetAttribute(RUNTIME, true)
	self._popupLayer = layer
	-- the info panel
	local info = self._info
	self._infoPanel = info:FindFirstChild("Panel")
	self._infoTitle = info:FindFirstChild("Title")
	self._underline = info:FindFirstChild("Underline")
	self._description = info:FindFirstChild("Description")
	self._preview = info:FindFirstChild("Preview")
	self._previewBox = if self._preview ~= nil then (self._preview:FindFirstChild("Box") or self._preview) else nil
	self._headBoxes = {}
	for _, part in { self._infoTitle, self._underline, self._description } do
		if part ~= nil then
			self._headBoxes[part] = Util.boxOf(part)
		end
	end
	local desc = self._description
	if desc ~= nil then
		local b = self._headBoxes[desc]
		local width = if self._underline ~= nil then self._headBoxes[self._underline].w else b.w
		Util.place(desc, b.x, b.y, width, 420)
		self._headBoxes[desc] = Util.boxOf(desc)
		for _, l in Util.textLabels(desc) do
			l.TextWrapped = true
			l.TextScaled = false
			l.TextYAlignment = Enum.TextYAlignment.Top
			l.TextXAlignment = Enum.TextXAlignment.Left
			if l.TextSize < 12 then
				l.TextSize = 19
			end
		end
	end
	if self._infoTitle ~= nil then
		local b = self._headBoxes[self._infoTitle]
		local width = if self._underline ~= nil then self._headBoxes[self._underline].w else b.w
		Util.place(self._infoTitle, b.x, b.y, width, b.h)
		self._headBoxes[self._infoTitle] = Util.boxOf(self._infoTitle)
		for _, l in Util.textLabels(self._infoTitle) do
			l.TextXAlignment = Enum.TextXAlignment.Left
		end
	end
	self._gHead = Util.group("InfoHead", { self._infoTitle, self._underline, self._description })
	self._gPanels = Util.group("Panels", { self._listPanel, self._thumb, self._divider, self._infoPanel })
	self._gPreview = Util.group("Preview", { self._preview })
	self._gSquares = Util.group("Squares", { self._squares })
	self._gStatus = Util.group("Status", { self._status })
	self._previewA = Util.anim(0, M.T.Tab.Preview)
	self._infoState = { Row = nil, SwapAt = -1e9, Next = nil, Pending = false }
	if self._previewBox ~= nil and self._crosshairModule ~= nil and type(self._crosshairModule.new) == "function" then
		local binding = self._binding
		local src = {
			GetValue = function(_s: any, key: string): any
				return binding:Value(key)
			end,
			Changed = binding.RowChanged,
		}
		local pb = Util.boxOf(self._previewBox)
		-- (2026-11-19) its own clipping frame over the whole box: nothing stands outside the box, and the box's stroke and
		-- corners stay as they are
		local clip = Instance.new("Frame")
		clip.Name = "CrosshairClip"
		clip.Archivable = false
		clip.BackgroundTransparency = 1
		clip.BorderSizePixel = 0
		clip.AnchorPoint = Vector2.new(0.5, 0.5)
		clip.Position = UDim2.fromScale(0.5, 0.5)
		clip.Size = UDim2.fromScale(1, 1)
		clip.ClipsDescendants = true
		clip.ZIndex = self._previewBox.ZIndex
		clip:SetAttribute(RUNTIME, true)
		clip.Parent = self._previewBox
		self._previewClip = clip
		local ok, made = pcall(self._crosshairModule.new, clip, { Style = "Rifle", Settings = src, DesignHeight = pb.h, Scale = SettingsTabs.PreviewScale })
		if ok and made ~= nil then
			self._crosshair = made
			local still = self._preview and self._preview:FindFirstChild("Crosshair", true)
			if still ~= nil and still:IsA("GuiObject") then
				still.Visible = false
			end
		end
	end
	-- the foot
	local foot = info:FindFirstChild("Foot")
	self._foot = foot
	self._feet = {}
	for _, name in { "Lobby", "ResetTab" } do
		local b = if foot ~= nil then foot:FindFirstChild(name) else nil
		if b ~= nil and b:IsA("GuiButton") then
			b.Visible = false
			b.Selectable = false
			self._feet[name] = {
				Button = b,
				Face = b:FindFirstChild("Face"),
				Label = b:FindFirstChild("Label"),
				Scale = Util.scaleOf(b, "Pop"),
				Hover = Util.anim(0, M.T.Hover),
				Press = Util.press(),
				Shown = false,
				ShowA = Util.anim(0, M.T.Foot.In),
				Armed = Util.anim(0, M.T.Foot.Arm),
				ArmedAt = -1e9,
				ShakeAt = -1e9,
				Group = Util.group(name, { b }),
				Text = name == "Lobby" and "LOBBY" or "RESET TAB",
			}
		end
	end
	if foot ~= nil then
		foot.Visible = true
	end
	self:_buildHints()
end

----------------------------------------------------------------------------------------------------------- the clock
function SettingsTabs._now(self: any): number
	-- (lead, 2026-11-19) _clockShift: set when the DevBridge clock is unfrozen, so time continues from the frozen moment (0 in game)
	return self._frozen or (os.clock() + (self._clockShift or 0))
end

function SettingsTabs._wake(self: any, untilT: number)
	if untilT > self._busyUntil then
		self._busyUntil = untilT
	end
	if self._frozen ~= nil or self._phase == "closed" then
		return
	end
	if self._heartbeat == nil then
		self._heartbeat = RunService.Heartbeat:Connect(function()
			local t = self:_now()
			local busy = self:_render(t)
			if not busy and t > self._busyUntil then
				self:_stopStepping()
			end
		end)
	end
end

function SettingsTabs._stopStepping(self: any)
	local hb = self._heartbeat
	self._heartbeat = nil
	if hb ~= nil then
		hb:Disconnect()
	end
end

----------------------------------------------------------------------------------------------------------- rows ctx
function SettingsTabs._ctx(self: any): any
	if self._rowCtx ~= nil then
		return self._rowCtx
	end
	local ctx = {
		M = self.M,
		Binding = self._binding,
		Fields = self._fields,
		Keys = self._keys,
		Swatches = self.M.Swatches,
		Now = function(): number
			return self:_now()
		end,
		Wake = function(untilT: number)
			self:_wake(untilT)
		end,
		Cue = function(name: string)
			cue(self, name)
		end,
		Device = function(): string
			return self._L and self._L.Device or "KeyboardMouse"
		end,
		OnFocus = function(view: any, via: string)
			self:_focusRow(view, via)
		end,
		OnChanged = function(_view: any)
			self:_syncReset(false)
		end,
		OpenDrop = function(view: any)
			self:_openDrop(view)
		end,
		OpenPalette = function(view: any)
			self:_openPalette(view)
		end,
		StopOthers = function(view: any)
			for _, page in self._pages do
				for _, v in page.Rows do
					if v ~= view and v.Kind == "Key" and v:Listening() then
						v:StopListening(true)
					end
				end
			end
		end,
		MovedAway = function(actionId: string, slot: number)
			for _, page in self._pages do
				for _, v in page.Rows do
					if v.Kind == "Key" and v.Row.Action == actionId then
						v:MovedAway(slot)
					end
				end
			end
		end,
	}
	self._rowCtx = ctx
	return ctx
end

function SettingsTabs._capturing(self: any): boolean
	for _, page in self._pages do
		for _, v in page.Rows do
			if v.Kind == "Key" and v:Listening() then
				return true
			end
		end
	end
	local keys = self._keys
	if keys ~= nil and type(keys.IsCapturing) == "function" then
		local ok, busy = pcall(keys.IsCapturing, keys)
		return ok and busy == true
	end
	return false
end

----------------------------------------------------------------------------------------------------------- MenuTypes.Screen
function SettingsTabs.Layout(self: any, _size: Vector2, _compact: boolean)
	if self._phase == "closed" then
		self:_relayout(false)
	end
end

function SettingsTabs.Step(_self: any, _dt: number, _now: number)
	-- stepped by its own Heartbeat, only while something moves
end

function SettingsTabs._beginOpen(self: any)
	local t = self:_now()
	self._openAt = t
	self._phase = "opening"
	self:_wake(t + self:_openEnd() + 0.05)
end

function SettingsTabs.Show(self: any)
	self._serial += 1
	local serial = self._serial
	self.Root.Visible = true
	pcall(function()
		self._app.Settings:Refresh()
	end)
	if self._binding ~= self._app.Settings then
		pcall(self._binding.Refresh, self._binding)
	end
	QuitModel.resetLeave(self._leave)
	self:_relayout(false)
	for _, page in self._pages do
		page.EnterMode, page.LeaveAt = "Rest", nil
		for _, v in page.Rows do
			v:Refresh(true)
			Util.animSet(v.OutlineA, 0)
		end
	end
	local page = self:_page()
	if page ~= nil then
		page.EnterMode = "Open"
		Util.animSet(page.Scroll, 0)
	end
	self:_syncLobby(true)
	self:_syncReset(true)
	for _, foot in self._feet do
		Util.animSet(foot.Armed, 0)
		foot.ArmedAt = -1e9
	end
	self._switch = nil
	self._hoverRow, self._hoverPart, self._focus = nil, nil, nil
	self:_setInfo(self:_firstRow(), true) -- ★ D22: the tab's first row
	self._phase = "opening"
	self._openAt = math.huge
	self._closeAt = -1e9
	self:_bindPad(true)
	self:_blur(true)
	self:_lobbyHud(false) -- (lead, 2026-11-19) E2: the lobby HUD hides while the screen is up
	self:_chain()
	self:_render(self:_now()) -- the closed pose before UiScreens shows the screen (its fade records nothing)
	local function reveal()
		if self._serial == serial and self._openAt == math.huge then
			self:_beginOpen()
		end
	end
	local screens = self._screens
	if screens ~= nil then
		local select = if self._L.Device == "Gamepad" then self:DefaultFocus() else nil
		screens:Show(SCREEN_NAME, { Select = select, OnReveal = reveal })
	else
		self.Gui.Enabled = true
		reveal()
	end
	task.delay(3, reveal) -- a reveal that never came (the wipe was interrupted): open anyway
	if self._L.Device == "Gamepad" then
		task.delay(self.M.T.Open.Focus.Delay or 0.21, function()
			if self._serial == serial then
				local first = self:DefaultFocus()
				pcall(Kit.select, first)
				self:_onSelection()
			end
		end)
	end
	self:_startStatus()
end

function SettingsTabs.Hide(self: any)
	self._serial += 1
	local serial = self._serial
	self.Root.Visible = false
	self:_bindPad(false)
	self:_bindBack(false)
	-- ★ D26: the edits are sent now (auto-save would send them 1 s after the last change)
	pcall(function()
		self._binding:Flush()
	end)
	local keys = self._keys
	if keys ~= nil and type(keys.Flush) == "function" then
		pcall(keys.Flush, keys)
	end
	for _, page in self._pages do
		for _, v in page.Rows do
			if v.Kind == "Key" then
				v:StopListening(true)
			end
		end
	end
	if self._popup ~= nil then
		self._popup:Destroy()
		self._popup = nil
	end
	self:_blur(false)
	self:_stopStatus()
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
		self:_lobbyHud(true) -- (lead, 2026-11-19) and comes back with the screen gone
		self:_releaseAll()
		self._fit.Scale = self._L.Scale
		QuitModel.resetLeave(self._leave)
	end
	if self._phase ~= "closed" and self._openAt ~= math.huge then
		local t = self:_now()
		self._phase = "closing"
		self._closeAt = t
		self:_markFold()
		self:_wake(t + 0.45)
		local C = self.M.T.Close
		task.delay((C.Window.Delay or 0.12) + C.Window.Time + 0.01, finish)
	else
		finish()
	end
end

function SettingsTabs.DefaultFocus(self: any): GuiObject?
	local page = self:_page()
	if page ~= nil then
		for _, v in page.Rows do
			if v.Hit.Selectable then
				return v.Hit
			end
		end
	end
	local tab = self._tabs[self._tabIndex]
	return if tab ~= nil then tab.Button else nil
end

-- B / Backspace: a pop-out closes first (the facade calls this when it forwards Back)
function SettingsTabs.HandleBack(self: any): boolean
	if self._popup ~= nil and not self._popup.Closed then
		self._popup:Close(false)
		return true
	end
	return false
end

function SettingsTabs.HandleAdjust(self: any, object: GuiObject, direction: number): boolean
	if self._popup ~= nil and not self._popup.Closed then
		self._popup:Move(direction)
		local option = self._popup.Options[self._popup.Index]
		if option ~= nil and self._L.Device == "Gamepad" then
			pcall(Kit.select, option)
		end
		return true
	end
	local view = self:_viewOf(object)
	if view == nil or self:_capturing() then
		return false
	end
	self:_focusRow(view, "Pad")
	return view:Adjust(direction)
end

function SettingsTabs.HandleTab(self: any, direction: number): boolean
	if self:_capturing() then
		return true -- a key box is listening: Q / E are keys now
	end
	local visible = self:_visibleTabs()
	local at = table.find(visible, self._tabIndex) or 1
	local nextAt = ((at - 1 + (if direction < 0 then -1 else 1)) % #visible) + 1
	self:_selectTab(visible[nextAt], false)
	return true
end

function SettingsTabs.Destroy(self: any)
	self:_stopStepping()
	self:_stopStatus()
	self:_bindPad(false)
	self:_bindBack(false)
	self:_blur(false)
	self:_lobbyHud(true)
	for _, c in self._connections do
		pcall(function()
			c:Disconnect()
		end)
	end
	table.clear(self._connections)
	for _, page in self._pages do
		for _, v in page.Rows do
			v:Destroy()
		end
	end
	table.clear(self._pages)
	if self._popup ~= nil then
		self._popup:Destroy()
	end
	if self._crosshair ~= nil and type(self._crosshair.Destroy) == "function" then
		pcall(self._crosshair.Destroy, self._crosshair)
	end
	if self._binding ~= self._app.Settings and self._binding ~= nil then
		pcall(self._binding.Destroy, self._binding)
	end
	local bridge = self.Gui:FindFirstChild(BRIDGE_NAME)
	if bridge ~= nil then
		bridge:Destroy()
	end
	self:_releaseAll()
	self._protoHolder.Parent = self._screen
	if self._uiRestore ~= nil and self._restore ~= nil and type(self._uiRestore.restore) == "function" then
		pcall(self._uiRestore.restore, self._restore, RUNTIME)
	else
		for _, d in self.Gui:GetDescendants() do
			if d:GetAttribute(RUNTIME) == true then
				d:Destroy()
			end
		end
	end
	self.Gui:SetAttribute("SettingsBound", nil)
	self.Root:Destroy()
end

----------------------------------------------------------------------------------------------------------- pad / blur / status
function SettingsTabs._bindPad(self: any, on: boolean)
	if on == self._padBound or Players.LocalPlayer == nil then
		return -- (specs and Edit previews have no player: nothing to bind)
	end
	self._padBound = on
	if not on then
		ContextActionService:UnbindAction(PAD_ACTION)
		return
	end
	ContextActionService:BindActionAtPriority(PAD_ACTION, function(_n: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
		if state ~= Enum.UserInputState.Begin or self._phase == "closed" or self._phase == "closing" then
			return Enum.ContextActionResult.Pass
		end
		if input.KeyCode == Enum.KeyCode.ButtonY then
			if not (self._feet.Lobby and self._feet.Lobby.Shown) then
				return Enum.ContextActionResult.Pass
			end
			self:_lobbyPress()
		else
			if not (self._feet.ResetTab and self._feet.ResetTab.Shown) then
				return Enum.ContextActionResult.Pass
			end
			self:_resetPress()
		end
		return Enum.ContextActionResult.Sink
	end, false, PAD_PRIORITY, Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY)
end

-- B / Backspace close an open pop-out (bound only while one is open)
function SettingsTabs._bindBack(self: any, on: boolean)
	if on == self._backBound or Players.LocalPlayer == nil then
		return
	end
	self._backBound = on
	if not on then
		ContextActionService:UnbindAction(BACK_ACTION)
		return
	end
	ContextActionService:BindActionAtPriority(BACK_ACTION, function(_n: string, state: Enum.UserInputState): Enum.ContextActionResult
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		if self:HandleBack() then
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, PAD_PRIORITY, Enum.KeyCode.ButtonB, Enum.KeyCode.Backspace)
end

-- E2: the world behind blurs while the screen is up
-- (lead, 2026-11-19) E2 / ★ D18: the HUD under this screen hides while it is up: the lobby HUD (LobbyScreen) in the lobby and,
-- since the live playtest, the match HUD (GameplayHUDScreen, CombatTextScreen) in a match, which showed through the see-through
-- panels (switch SettingsTabsMotion.HideMatchHud = false leaves it). Only each screen's top-level frames are hidden (their owners,
-- UiScreens / the lobby flow / MatchHud, keep ScreenGui.Enabled), and they always come back when this screen closes.
local HUD_SCREENS = { Lobby = { "LobbyScreen" }, Match = { "GameplayHUDScreen", "CombatTextScreen" } }
function SettingsTabs._lobbyHud(self: any, show: boolean)
	local player = Players.LocalPlayer
	if not show then
		local playerGui = if player ~= nil then player:FindFirstChildOfClass("PlayerGui") else nil
		if self._lobbyHidden ~= nil or playerGui == nil then
			return
		end
		local inMatch = player ~= nil and player:GetAttribute("Deployed") == true
		if inMatch and self.M.HideMatchHud == false then
			return
		end
		local hidden = {}
		for _, name in HUD_SCREENS[if inMatch then "Match" else "Lobby"] do
			local gui = playerGui:FindFirstChild(name)
			if gui ~= nil and gui:IsA("ScreenGui") then
				for _, child in gui:GetChildren() do
					if child:IsA("GuiObject") and child.Visible then
						child.Visible = false
						table.insert(hidden, child)
					end
				end
			end
		end
		self._lobbyHidden = hidden
		return
	end
	local hidden = self._lobbyHidden
	self._lobbyHidden = nil
	if hidden == nil then
		return
	end
	for _, child in hidden do
		if child.Parent ~= nil and not child.Visible then
			child.Visible = true
		end
	end
end

function SettingsTabs._blur(self: any, on: boolean)
	if self.M.Blur == false or Players.LocalPlayer == nil then
		return
	end
	local lighting = game:GetService("Lighting")
	local blur = lighting:FindFirstChild(BLUR_NAME)
	if on then
		if blur == nil then
			blur = Instance.new("BlurEffect")
			blur.Name = BLUR_NAME
			;(blur :: BlurEffect).Size = 0
			blur.Parent = lighting
		end
		local size = tonumber(self.Gui:GetAttribute("Blur")) or (self.M.T.Blur.Size or 12)
		local spec = self.M.T.Blur
		TweenService:Create(blur, TweenInfo.new(spec.Time, (Enum.EasingStyle :: any)[spec.Style], (Enum.EasingDirection :: any)[spec.Dir]), { Size = size }):Play()
	elseif blur ~= nil then
		local tween = TweenService:Create(blur, TweenInfo.new(self.M.T.Close.Lobby.Time, Enum.EasingStyle.Quad), { Size = 0 })
		tween:Play()
		local serial = self._serial
		task.delay(self.M.T.Close.Lobby.Time + 0.05, function()
			if self._serial == serial and blur.Parent ~= nil then
				blur:Destroy()
			end
		end)
	end
end

-- D9: the status line (GameplayHUDNew's ServerStatus module), PC / console only; stepped only while the screen is up
function SettingsTabs._startStatus(self: any)
	if self._status == nil or not self._status.Visible or Players.LocalPlayer == nil then
		return
	end
	if self._statusModule == nil then
		local ok, module = pcall(function(): any
			return (require :: any)(Menus.Parent.MatchHud.Screens.GameplayHUDNew.ServerStatus)
		end)
		if ok and type(module) == "table" and type(module.new) == "function" then
			local okNew, made = pcall(module.new, { Root = self._status, Live = true })
			if okNew then
				self._statusModule = made
			end
		end
		if self._statusModule == nil then
			self._statusModule = false
		end
	end
	if not self._statusModule or self._statusStep ~= nil then
		return
	end
	self._statusStep = RunService.Heartbeat:Connect(function(dt: number)
		pcall(self._statusModule.Step, self._statusModule, { Now = os.clock(), Dt = dt, Device = self._L.Device })
	end)
end

function SettingsTabs._stopStatus(self: any)
	local c = self._statusStep
	self._statusStep = nil
	if c ~= nil then
		c:Disconnect()
	end
end

----------------------------------------------------------------------------------------------------------- dev bridge
function SettingsTabs._installBridge(self: any)
	local bridge = Instance.new("BindableFunction")
	bridge.Name = BRIDGE_NAME
	bridge:SetAttribute(RUNTIME, true)
	bridge.OnInvoke = function(verb: string, arg: any, arg2: any, arg3: any): any
		return require(script.Bridge).invoke(self, verb, arg, arg2, arg3)
	end
	bridge.Parent = self.Gui
end

require(script.Input).install(SettingsTabs)
require(script.Layout).install(SettingsTabs)
require(script.Paint).install(SettingsTabs)

SettingsTabs.StandIn = StandIn
SettingsTabs.Rows = Rows
SettingsTabs.Popup = Popup
SettingsTabs.Util = Util

return SettingsTabs
