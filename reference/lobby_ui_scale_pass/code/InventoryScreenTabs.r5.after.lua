--!strict
--[[
	InventoryController.InventoryScreenTabs — the INVENTORY "Tabs" look (the user's Figma frame Splatoon UI › NewInkShot
	2214:918 › GROUP "Teleporting" 2214:1093 with the ★ picks of 2026-11-17; plan reference/inventory_v3/PLAN.md, every ★
	D1–D29; build record reference/inventory_v3/build/CHANGES.md). User request 2026-11-17: "Import this plan into Studio
	make sure to directly import the Figma Frame from "InkShotNew" page into WIP 1. Make sure to remove the current Lobby
	frame and replace it with the new one".

	The fifth look of StarterGui.UI.InventoryScreen: the frame `Tabs` (built from StarterGui.UI.Drafts.InventoryScreen_Tabs,
	reference/inventory_v3/build/template/build_tabs_template.lua), picked by InventoryController.InventoryScreen when the
	ScreenGui has Look = "Tabs" and a Tabs frame. While bound it hides gui.Screen, gui.Minimal, gui.Final and gui.Pages
	(so UiScreens.showsMinimal is false and the SPAWN wipe plays); the lobby shows through, blurred (E2).

	API (the Pages look's, so InventoryController is unchanged; + = new)
	  InventoryScreenTabs.bind(gui, { Back, Open(id, n), Use(id, slot?), Seen(id), Equip(kind, id), + Unequip(kind, id),
	    Inspect(kind, id), Shop(where), MarkNew(keys) }) -> binder   (a missing action = "Soon!")
	  binder:SetState(state) / :PlayEntrance() / :Step(dt) / :Reset() / :Destroy() / :GetDefault() / :Inspect()
	  binder:OpenCard(key) -> boolean (selects it, on its tab)   :CloseCard()   :IsCardOpen() (= the CONTENTS odds are up)
	  binder:CardItem() -> key   :HandleBack() -> boolean   :SetTab(nameOrIndex)   :CycleTab(dir) (Q / E, LB / RB = M2)
	  binder:Throw(id) -> 0   :PunchCount(idOrKey)   :Refit()   :SetDevice(device?)   :SetViewport(size?)
	  (r6, 2026-11-18 phone + console playtest) the board fits the ScreenGui's AbsoluteSize, its DeviceSafeInsets safe
	  area (InventoryScreenTabs.screenSize); small buttons get 44 pt touch Hits; the pad's focus follows the grid.
	  binder:Feedback(kind, idOrKey, text?): "OpenRefused" | "Used" | "UseRefused" | "Equipped" | "EquipRefused" |
	    + "Unequipped" | + "UnequipRefused" | "InspectRefused" | "ShopRefused"
	  (Pages-only calls kept as harmless no-ops: TurnPage / GoPage / Page / PageCount)
	  test hooks: _press(name) / _hover(name, on): "Card_<Key>", "Tab1".."Tab5", "Action", "Chip1".."Chip3", "Contents",
	    "Inspect", "Close", "CoinsPlus", "GemsPlus"; _scroll(y)
	Motion = PLAN §5 (InventoryTabsMotion.T), on this binder's own clock (Step(dt)), never TweenService. Transparency:
	UiScreens' Transitions own it while the screen fades; this binder writes transparency only when no transition runs
	(and everything once a transition has ended). Runtime instances carry the attribute InventoryRuntime.
	Owner: INVENTORY tabs build (2026-11-17).
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local IC = script.Parent
local Controllers = IC.Parent
local Client = Controllers.Parent

local InventoryModel = require(IC.InventoryModel) :: any
local Data = require(IC.InventoryTabsData) :: any
local Layout = require(IC.InventoryTabsLayout) :: any
local Motion = require(IC.InventoryTabsMotion) :: any

local function optional(parent: Instance?, name: string): any
	local module = if parent ~= nil then parent:FindFirstChild(name) else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module)
	if not ok then
		warn("[InventoryScreenTabs] " .. name .. " did not load: " .. tostring(result))
		return nil
	end
	return result
end

local UiFolder = Client:FindFirstChild("UI")
local CardShine = optional(UiFolder, "CardShine")
local UiFx = optional(UiFolder, "UiFx")
-- (r6d, 2026-11-18 console / phone playtest) UiScreens binds every button to UiFx (its selection ring, a hover / press
-- scale, its sounds and, on touch devices, a tap area on top that fires only UiFx's own Activated). This screen does
-- its own (the FocusRing, the Pose motion, sound(), the Hit frames), so UiFx stands down for its buttons, as the Pages
-- look did (the cards wore UiFx's ring under the FocusRing on a pad).
local FX_QUIET = table.freeze({ HoverScale = 1, PressScale = 1, SelectionRing = false, MinTouchSize = 0, Sound = false, HoverSound = false })
local function quietFx(btn: GuiButton)
	if UiFx ~= nil and type(UiFx.Button) == "function" then
		pcall(UiFx.Button, btn, FX_QUIET)
		local fxHit = btn:FindFirstChild("UiFxHitArea")
		if fxHit ~= nil then
			fxHit:Destroy()
		end
	end
end
local Transitions = optional(Controllers:FindFirstChild("UiScreens"), "Transitions")

local lazy: { [string]: any } = {}
local function lazyModule(key: string, locate: () -> Instance?): any
	local got = lazy[key]
	if got ~= nil then
		return if got == false then nil else got
	end
	local ok, module = pcall(locate)
	local result: any = false
	if ok and module ~= nil and module:IsA("ModuleScript") then
		local okReq, value = pcall(require, module)
		if okReq then
			result = value
		else
			warn("[InventoryScreenTabs] " .. key .. " did not load: " .. tostring(value))
		end
	end
	lazy[key] = result
	return if result == false then nil else result
end
local function weaponModels(): any
	return lazyModule("WeaponModels", function(): Instance?
		local lobby = Controllers:FindFirstChild("LobbyController")
		return if lobby ~= nil then lobby:FindFirstChild("WeaponModels") else nil
	end)
end
local function titleRender(): any
	return lazyModule("TitleRender", function(): Instance?
		local titles = if UiFolder ~= nil then UiFolder:FindFirstChild("Titles") else nil
		return if titles ~= nil then titles:FindFirstChild("TitleRender") else nil
	end)
end
local function visuals(): any
	return lazyModule("CharacterVisualController", function(): Instance?
		return Controllers:FindFirstChild("CharacterVisualController")
	end)
end
local function emoteConfig(): any
	return lazyModule("EmoteConfig", function(): Instance?
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local config = if shared ~= nil then shared:FindFirstChild("Config") else nil
		return if config ~= nil then config:FindFirstChild("EmoteConfig") else nil
	end)
end

local InventoryScreenTabs = {}
InventoryScreenTabs.RuntimeAttribute = "InventoryRuntime"
InventoryScreenTabs.Version = "InventoryTabs"
InventoryScreenTabs.Design = "Tabs"
InventoryScreenTabs.EquipWait = 8 -- s an optimistic EQUIP / UNEQUIP waits for its answer before the state decides again
InventoryScreenTabs.SkinTilt = -6
InventoryScreenTabs.TitleSize = 30 -- card px: a title's em on its card
InventoryScreenTabs.StageTitleSize = 46 -- board px: the title over your avatar's head
InventoryScreenTabs.ShowKeep = 1 -- rows above / below the window that keep their live skin / title art
-- the stage's framing (studs). (2026-11-17 playtest) A tall avatar (antlers, hats) was cut at the box top: the camera now
-- fits the avatar's largest box seen (accessories load late, emotes reach out) x Margin, never closer than Distance
InventoryScreenTabs.Camera = table.freeze({ Fov = 30, Height = 2.95, Distance = 12.6, Margin = 1.15, MaxDistance = 20, Ease = 8, Reach = 9 })
InventoryScreenTabs.TouchPt = 44 -- (2026-11-18) the smallest touch target on a phone / tablet, in screen pt
do
	local ok, remotes = pcall(function(): any
		return require(ReplicatedStorage.Shared.Networking.Remotes)
	end)
	local rate = if ok and type(remotes) == "table" and remotes.RequestUseItem then remotes.RequestUseItem.RateLimit else nil
	InventoryScreenTabs.UseBurst = if rate then rate.Burst else 3
	InventoryScreenTabs.UseGap = if rate then 1 / rate.PerSecond + 0.05 else 1.05
end

local RUNTIME = InventoryScreenTabs.RuntimeAttribute
local T = Motion.T
local C = Motion.C
local COLS_X = { 55, 227, 399 } -- slot left edges, canvas px (board x)
local SLOT_W, SLOT_H, PITCH, ROW0 = 160, 176, 188, 60 -- ROW0 = 372 - 312 (the window's top)
local SEL_DX, SEL_DY = -18.35, -26.2 -- the selected look's centre from the slot's centre
local SEL_K = 1.27 -- the selected box / the slot box (204.5 / 160, 222.4 / 176)
local BADGE_REST = Vector2.new(130.92, 28.13)
local BADGE_SEL = Vector2.new(115.92, 1.43)
-- art boxes (x, y, w, h): rest card px / selected look px (the preview's cardArt)
local ART = {
	Pic = { { 22.4, 8.76, 115.2, 119.7 }, { 31.0, 14.2, 142.6, 149.2 } },
	Emote = { { 25.6, 22.3, 100.8, 116 }, { 40.4, 36.5, 127.5, 146.8 } },
	Effect = { { 25.6, 11.68, 108.8, 108.8 }, { 35.0, 17.9, 134.6, 134.6 } },
	Skin = { { 4.8, 23.36, 150.4, 87.6 }, { 9.24, 32.42, 186.1, 109.2 } },
	Title = { { 0, 43.8, 160, 52.6 }, { 3.3, 57.9, 198, 65.5 } },
}
local TAB_NAMES = Data.Tabs

------------------------------------------------------------------------------------------------------------------------
-- small helpers
------------------------------------------------------------------------------------------------------------------------
local function clamp01(x: number): number
	return if x < 0 then 0 elseif x > 1 then 1 else x
end
local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end
local function ease(style: string?, dir: string?, u: number): number
	u = clamp01(u)
	local function inn(x: number): number
		if style == "Quad" then
			return x * x
		elseif style == "Cubic" then
			return x * x * x
		elseif style == "Back" then
			local s = 1.70158
			return x * x * ((s + 1) * x - s)
		elseif style == "Sine" then
			return 1 - math.cos(x * math.pi / 2)
		end
		return x
	end
	if dir == "In" then
		return inn(u)
	elseif dir == "InOut" then
		return if u < 0.5 then inn(u * 2) / 2 else 1 - inn((1 - u) * 2) / 2
	end
	return 1 - inn(1 - u)
end
local function bump(q: number): number
	return math.sin(math.pi * clamp01(q))
end
local function find(root: Instance?, path: string): any
	local node: any = root
	for part in string.gmatch(path, "[^%.]+") do
		if node == nil then
			return nil
		end
		node = node:FindFirstChild(part)
	end
	return node
end
local function sound(cue: string)
	if UiFx ~= nil and type(UiFx.PlaySound) == "function" then
		pcall(UiFx.PlaySound, cue)
	end
end
local function commas(n: number): string
	local ok, s = pcall(InventoryModel.commas, n)
	return if ok and type(s) == "string" then s else tostring(math.floor(n))
end
local function setText(label: any, text: string)
	if label ~= nil and label.Text ~= text then
		label.Text = text
	end
end
local function mark(inst: Instance): Instance
	inst:SetAttribute(RUNTIME, true)
	return inst
end
local function boxProps(b: { number }): (UDim2, UDim2)
	return UDim2.fromOffset(b[1] + b[3] / 2, b[2] + b[4] / 2), UDim2.fromOffset(b[3], b[4])
end

------------------------------------------------------------------------------------------------------------------------
-- Val: one animated number on the binder's clock (a queue of tweens; a tween that starts replaces the earlier ones)
------------------------------------------------------------------------------------------------------------------------
local Val = {}
Val.__index = Val
local function newVal(owner: any, v: number): any
	local self = setmetatable({ owner = owner, v = v, b = v, segs = {} }, Val)
	table.insert(owner.vals, self)
	return self
end
function Val.set(self: any, v: number)
	self.v = v
	self.b = v
	table.clear(self.segs)
end
function Val.to(self: any, target: number, spec: any, delay: number?, timeOverride: number?)
	local now = self.owner.now
	local t0 = now + (delay or 0) + (if type(spec) == "table" and spec.Delay then spec.Delay else 0)
	local time = timeOverride or (if type(spec) == "table" then spec.Time else spec) or 0.1
	local seg = { t0 = t0, t1 = t0 + time, from = nil, to = target,
		style = if type(spec) == "table" then spec.Style else "Quad", dir = if type(spec) == "table" then spec.Dir else "Out" }
	local i = #self.segs + 1
	while i > 1 and self.segs[i - 1].t0 > t0 do
		i -= 1
	end
	table.insert(self.segs, i, seg)
	self.b = self.segs[#self.segs].to
end
function Val.step(self: any, now: number): boolean
	local changed = false
	local i = 1
	while i <= #self.segs do
		local s = self.segs[i]
		if now < s.t0 then
			break
		end
		if s.from == nil then
			s.from = self.v
			if i > 1 then -- a newer tween started: the earlier ones are over
				for _ = 1, i - 1 do
					table.remove(self.segs, 1)
				end
				i = 1
			end
		end
		local d = s.t1 - s.t0
		local u = if d <= 0 then 1 else clamp01((now - s.t0) / d)
		local nv = s.from + (s.to - s.from) * ease(s.style, s.dir, u)
		if nv ~= self.v then
			self.v = nv
			changed = true
		end
		if u >= 1 then
			table.remove(self.segs, i)
		else
			i += 1
		end
	end
	return changed
end
function Val.moving(self: any): boolean
	return #self.segs > 0
end

------------------------------------------------------------------------------------------------------------------------
-- transparency capture / fade (no CanvasGroups: each part keeps its own value, x the fade)
------------------------------------------------------------------------------------------------------------------------
local PROPS = {
	Frame = { "BackgroundTransparency" },
	ScrollingFrame = { "BackgroundTransparency" },
	ImageLabel = { "BackgroundTransparency", "ImageTransparency" },
	ImageButton = { "BackgroundTransparency", "ImageTransparency" },
	ViewportFrame = { "BackgroundTransparency", "ImageTransparency" },
	TextLabel = { "BackgroundTransparency", "TextTransparency", "TextStrokeTransparency" },
	TextButton = { "BackgroundTransparency", "TextTransparency", "TextStrokeTransparency" },
	UIStroke = { "Transparency" },
}
local function capture(root: Instance, skip: ((Instance) -> boolean)?): { any }
	local parts = {}
	local function visit(inst: Instance)
		if skip ~= nil and inst ~= root and skip(inst) then
			return
		end
		local props = PROPS[inst.ClassName]
		if props ~= nil then
			for _, p in props do
				table.insert(parts, { inst, p, (inst :: any)[p] })
			end
		end
		for _, c in inst:GetChildren() do
			visit(c)
		end
	end
	visit(root)
	return parts
end
local function fade(parts: { any }, alpha: number)
	for _, rec in parts do
		local base = rec[3]
		local v = 1 - (1 - base) * alpha
		local inst = rec[1]
		if inst.Parent ~= nil and (inst :: any)[rec[2]] ~= v then
			(inst :: any)[rec[2]] = v
		end
	end
end
local function rebase(parts: { any })
	for _, rec in parts do
		rec[3] = (rec[1] :: any)[rec[2]]
	end
end

------------------------------------------------------------------------------------------------------------------------
-- the binder
------------------------------------------------------------------------------------------------------------------------
local Binder = {}
Binder.__index = Binder

function InventoryScreenTabs.bind(gui: ScreenGui, actions: any): any
	local root = gui:FindFirstChild("Tabs")
	assert(root ~= nil and root:IsA("GuiObject"), "InventoryScreenTabs: the ScreenGui has no Tabs frame")
	local self = setmetatable({}, Binder) :: any
	self.gui = gui
	self.root = root
	self.actions = if type(actions) == "table" then actions else {}
	self.now = 0
	self.vals = {}
	self.timers = {}
	self.connections = {}
	self.nodes = {}
	self.cards = {} -- runtime card records of the shown tab (+ empty slots)
	self.list = {} -- the shown tab's TabCards
	self.tab = 1
	self.lastTab = nil
	self.selKey = nil
	self.state = nil
	self.overrides = {} -- optimistic equips: key -> { Equipped, Kind, Id, At }
	self.amount = 1
	self.odds = false
	self.shown = false
	self.device = nil
	self.viewport = nil
	self.geo = nil
	self.hidden = {}
	self.since = 0
	self.newShone = {}

	-- the other looks' frames stay in the ScreenGui, hidden while Tabs is bound (Look = "Pages" / "Final" bring them back)
	for _, name in { "Screen", "Minimal", "Final", "Pages" } do
		local f = gui:FindFirstChild(name)
		if f ~= nil and f:IsA("GuiObject") then
			self.hidden[f] = f.Visible
			f.Visible = false
		end
	end
	root.Visible = true

	local board = root:FindFirstChild("Board")
	self.board = board
	self.fit = find(board, "Fit")
	self.groups = {}
	for _, name in Layout.Groups do
		local g = board:FindFirstChild(name)
		if g ~= nil then
			self.groups[name] = { frame = g, place = g:FindFirstChild("Place") }
		end
	end
	self.templates = root:FindFirstChild("Templates")
	self:_buildRefs()
	self:_makeHits()
	self:_wireAll()
	self:_buildStage()
	self:_detectDevice()
	self:_layout()
	self:_bindInput()
	self:_buildTab(true)
	-- Studio only: a bridge for scripted playtests (Press / Hover / Scroll / Inspect), next to the controller's DevBridge
	if RunService:IsStudio() then
		local bridge = Instance.new("BindableFunction")
		bridge.Name = "InventoryTabsBridge"
		mark(bridge)
		bridge.OnInvoke = function(command: string, argument: any): any
			if command == "Press" then
				return self:_press(argument)
			elseif command == "Hover" then
				return self:_hover(argument, true)
			elseif command == "Unhover" then
				return self:_hover(argument, false)
			elseif command == "Scroll" then
				self:_scroll(argument)
				return true
			elseif command == "Tab" then
				self:SetTab(argument)
				return true
			elseif command == "Device" then -- (2026-11-18) phone / console playtests in Studio
				self:SetDevice(argument)
				return self:Inspect().Mode
			elseif command == "Viewport" then
				self:SetViewport(argument)
				return self:Inspect().Mode
			end
			return self:Inspect()
		end
		bridge.Parent = gui
		self.bridge = bridge
	end
	return self
end

-- a moving thing: alpha (fade of its captured parts), offsets, scale and the hover / press / pop / shake around it
function Binder._node(self: any, obj: GuiObject, opts: any?): any
	local o = opts or {}
	local n = {
		obj = obj,
		pose = obj:FindFirstChild("Pose") or obj:FindFirstChild("Grow"),
		base = obj.Position,
		parts = if o.noFade then nil else capture(obj, o.skip),
		a = newVal(self, 1),
		dx = newVal(self, 0),
		dy = newVal(self, 0),
		s = newVal(self, 1),
		hov = newVal(self, 0),
		press = newVal(self, 0),
		pop = newVal(self, 0),
		shake = newVal(self, 0),
		grow = o.grow or 0.05,
		popK = o.popK or 0.08,
		pk = o.pk or 0.06,
		lastA = 1,
		hideAtZero = o.hideAtZero == true,
	}
	table.insert(self.nodes, n)
	return n
end
local function tap(n: any)
	n.press:to(1, T.Press.Down)
	n.press:to(0, T.Press.Up, T.Press.Down.Time)
end
local function deny(n: any)
	n.shake:set(0)
	n.shake:to(1, T.Deny, 0, T.Deny)
end
local function popIt(n: any, time: number?)
	n.pop:set(0)
	n.pop:to(1, { Time = time or 0.2, Style = "Quad", Dir = "Out" })
end

function Binder._applyNode(self: any, n: any, transitions: boolean)
	local obj = n.obj
	if obj.Parent == nil then
		return
	end
	local sh = 7 * math.sin(n.shake.v * math.pi * 6) * (1 - n.shake.v)
	local pos = n.base + UDim2.fromOffset(n.dx.v + sh, n.dy.v)
	if obj.Position ~= pos then
		obj.Position = pos
	end
	local sc = n.s.v * (1 + n.grow * n.hov.v - n.pk * n.press.v + n.popK * bump(n.pop.v))
	if n.pose ~= nil and n.pose.Scale ~= sc then
		n.pose.Scale = math.max(sc, 0)
	end
	local a = n.a.v
	if n.hideAtZero then
		local vis = a > 0.01 and n.s.v > 0.01
		if obj.Visible ~= vis then
			obj.Visible = vis
		end
	end
	if n.parts ~= nil and not transitions and a ~= n.lastA then
		fade(n.parts, clamp01(a))
		n.lastA = a
	end
end

function Binder._at(self: any, delay: number, fn: () -> ())
	table.insert(self.timers, { at = self.now + delay, fn = fn })
end

function Binder._transitionsRunning(self: any): boolean
	if Transitions ~= nil and type(Transitions.IsRunning) == "function" then
		local ok, running = pcall(Transitions.IsRunning, self.gui)
		return ok and running == true
	end
	return false
end

------------------------------------------------------------------------------------------------------------------------
-- references to the template's parts and their motion nodes
------------------------------------------------------------------------------------------------------------------------
function Binder._buildRefs(self: any)
	local b = self.board
	local R = {}
	R.header = find(b, "Header")
	R.title = find(b, "Header.Title")
	R.underline = find(b, "Header.Underline")
	R.close = find(b, "Close.CloseBtn")
	R.tabs = {}
	for i = 1, 5 do
		local tb = find(b, "TabBar.Tab" .. i)
		if tb ~= nil then
			local label = Data.Labels[i]
			setText(tb:FindFirstChild("Label"), label)
			setText(tb:FindFirstChild("LabelShadow"), label)
			R.tabs[i] = tb
		end
	end
	R.glyphLB = find(b, "TabBar.GlyphLB")
	R.glyphRB = find(b, "TabBar.GlyphRB")
	R.scroller = find(b, "Grid.Scroller")
	R.track = find(b, "Grid.Track")
	R.thumb = find(b, "Grid.Track.Thumb")
	R.divTop = find(b, "Info.DividerTop")
	R.divBottom = find(b, "Info.DividerBottom")
	R.nameClip = find(b, "Info.NameClip")
	R.nameA = find(b, "Info.NameClip.NameA")
	R.nameB = find(b, "Info.NameClip.NameB")
	R.desc = find(b, "Info.Description")
	R.contents = find(b, "Info.ContentsBtn")
	R.action = find(b, "Action.ActionBtn")
	R.labelA = find(b, "Action.ActionBtn.Clip.LabelA")
	R.labelB = find(b, "Action.ActionBtn.Clip.LabelB")
	R.glyphX = find(b, "Action.ActionBtn.GlyphX")
	R.chips = { find(b, "Amounts.Chip1"), find(b, "Amounts.Chip2"), find(b, "Amounts.Chip3") }
	R.inspect = find(b, "Amounts.InspectBtn")
	R.coins = find(b, "Wallet.Coins")
	R.gems = find(b, "Wallet.Gems")
	R.toast = find(b, "Fx.Toast")
	R.ring = find(b, "Fx.FocusRing")
	R.view = find(b, "Stage.View")
	R.picture = find(b, "Stage.Picture")
	R.skinView = find(b, "Stage.SkinView")
	R.tag = find(b, "Stage.Tag")
	R.burst = find(b, "Stage.Burst")
	R.odds = find(b, "Stage.Odds")
	R.cardTemplate = find(self.templates, "Card")
	self.R = R

	-- motion nodes
	local N = {}
	N.title = self:_node(R.title, { grow = 0 })
	N.underline = self:_node(R.underline, { grow = 0 })
	N.close = self:_node(R.close, { grow = T.Hover.Close - 1 })
	N.tabs = {}
	self.tabOn = {}
	for i, tb in R.tabs do
		N.tabs[i] = self:_node(tb, { grow = T.Hover.Tab - 1, noFade = true })
		self.tabOn[i] = newVal(self, if i == 1 then 1 else 0)
	end
	N.divTop = self:_node(R.divTop, { grow = 0 })
	N.divBottom = self:_node(R.divBottom, { grow = 0 })
	N.info = self:_node(self.groups.Info.frame, { grow = 0, noFade = true })
	N.contents = self:_node(R.contents, { grow = T.Hover.Pill - 1, hideAtZero = true })
	N.action = self:_node(R.action, { grow = T.Hover.Button - 1, hideAtZero = true })
	N.chips = {}
	for k, chip in R.chips do
		N.chips[k] = self:_node(chip, { grow = T.Hover.Pill - 1, hideAtZero = true })
	end
	N.inspect = self:_node(R.inspect, { grow = T.Hover.Pill - 1, hideAtZero = true })
	N.coins = self:_node(R.coins, { grow = 0 })
	N.gems = self:_node(R.gems, { grow = 0 })
	N.toast = self:_node(R.toast, { grow = 0, hideAtZero = true })
	N.picture = self:_node(R.picture, { grow = 0, hideAtZero = true })
	N.skinView = self:_node(R.skinView, { grow = 0, hideAtZero = true, noFade = true })
	N.tag = self:_node(R.tag, { grow = 0, hideAtZero = true, noFade = true })
	N.burst = self:_node(R.burst, { grow = 0, hideAtZero = true })
	N.odds = self:_node(R.odds, { grow = 0, hideAtZero = true, skip = function(inst: Instance): boolean
		return string.sub(inst.Name, 1, 3) == "Row"
	end })
	N.view = self:_node(R.view, { grow = 0 })
	N.rows = {}
	self.rowFill = {}
	for j = 1, 5 do
		local row = find(R.odds, "Row" .. j)
		if row ~= nil then
			N.rows[j] = self:_node(row, { grow = 0 })
			self.rowFill[j] = newVal(self, 0)
		end
	end
	N.ring = { a = newVal(self, 0), x = newVal(self, 0), y = newVal(self, 0), w = newVal(self, 100), h = newVal(self, 100) }
	self.N = N
	for _, n in { N.contents, N.action, N.inspect, N.toast, N.picture, N.skinView, N.tag, N.burst, N.odds } do
		n.a:set(0)
	end
	for _, n in N.chips do
		n.a:set(0)
	end
	self.rollName = { v = newVal(self, 1), next = nil, labelA = R.nameA, labelB = R.nameB, dist = 70 }
	self.rollBtn = { v = newVal(self, 1), next = nil, labelA = R.labelA, labelB = R.labelB, dist = 70 }
	self.descA = newVal(self, 1)
	self.descParts = capture(R.desc)
	self.blur = newVal(self, 0)
	self.sw = {} -- switches
	for k, v in Motion.Switches do
		local a = self.root:GetAttribute(k)
		self.sw[k] = if type(a) == "boolean" then a else v
	end
end

------------------------------------------------------------------------------------------------------------------------
-- input: hover / press / focus for every button (sounds through UiFx; no ink on this screen, D3)
------------------------------------------------------------------------------------------------------------------------
function Binder._wire(self: any, btn: GuiButton?, node: any, onPress: () -> (), opts: any?, bucket: { RBXScriptConnection }?)
	if btn == nil then
		return
	end
	local o = opts or {}
	local list = bucket or self.connections
	quietFx(btn) -- first: UiFx's SelectionRing = false clears SelectionImageObject, the empty box below goes on after
	local sel = Instance.new("Frame")
	sel.Name = "NoSelectionBox"
	sel.BackgroundTransparency = 1
	sel.Size = UDim2.fromScale(1, 1)
	btn.SelectionImageObject = sel
	local function hover(on: boolean)
		if o.canHover ~= nil and not o.canHover() then
			return
		end
		if node ~= nil then
			node.hov:to(if on then 1 else 0, if on then T.Hover.Card else T.Hover.Leave)
		end
		if o.onHover ~= nil then
			o.onHover(on)
		end
		if on then
			sound("UiHover")
		end
	end
	table.insert(list, btn.MouseEnter:Connect(function()
		hover(true)
	end))
	table.insert(list, btn.MouseLeave:Connect(function()
		hover(false)
	end))
	table.insert(list, btn.SelectionGained:Connect(function()
		hover(true)
		self.focusObj = btn
	end))
	table.insert(list, btn.SelectionLost:Connect(function()
		hover(false)
	end))
	table.insert(list, btn.Activated:Connect(function()
		if not self.shown then
			return
		end
		if o.canPress ~= nil and not o.canPress() then
			return
		end
		if node ~= nil then
			tap(node)
		end
		if o.silent ~= true then
			sound("UiClick")
		end
		onPress()
	end))
	local hit = btn:FindFirstChild("Hit")
	if hit ~= nil and hit:IsA("GuiButton") then
		table.insert(list, hit.Activated:Connect(function()
			if not self.shown then
				return
			end
			if node ~= nil then
				tap(node)
			end
			sound("UiClick")
			onPress()
		end))
	end
end

-- (2026-11-18 phone playtest) touch hit frames: the tabs have theirs in the template; the small buttons (the X,
-- CONTENTS, INSPECT, the x N chips, the wallet's "+": 13-40 pt on a phone) get one here, before _wireAll (_wire
-- connects a button's Hit). _layout shows them on touch layouts and sizes them to at least TouchPt on screen.
function Binder._makeHits(self: any)
	local R = self.R
	self.hits = {}
	for _, tb in R.tabs do
		local hit = tb:FindFirstChild("Hit")
		if hit ~= nil and hit:IsA("GuiObject") then
			if hit:IsA("GuiButton") then
				quietFx(hit)
			end
			table.insert(self.hits, { btn = tb, hit = hit, w = hit.Size.X.Offset, h = hit.Size.Y.Offset })
		end
	end
	local small = {}
	local function add(b: Instance?)
		if b ~= nil and b:IsA("GuiButton") then
			table.insert(small, b)
		end
	end
	add(R.close)
	add(R.action) -- (r6d) 41 pt tall on an iPhone SE
	add(R.contents)
	add(R.inspect)
	for k = 1, 3 do
		add(R.chips[k])
	end
	for _, w in { R.coins, R.gems } do
		add(w:FindFirstChild("PlusBtn"))
	end
	for _, btn in small do
		if btn:FindFirstChild("Hit") == nil then
			local hit = Instance.new("TextButton")
			hit.Name = "Hit"
			hit.Text = ""
			hit.BackgroundTransparency = 1
			hit.BorderSizePixel = 0
			hit.AutoButtonColor = false
			hit.Selectable = false
			hit.AnchorPoint = Vector2.new(0.5, 0.5)
			hit.Position = UDim2.fromScale(0.5, 0.5)
			hit.Size = btn.Size
			hit.ZIndex = 10
			hit.Visible = false
			mark(hit)
			quietFx(hit) -- before it joins the screen: UiScreens' DescendantAdded then finds a quiet UiFx handle
			hit.Parent = btn
			table.insert(self.hits, { btn = btn, hit = hit, w = btn.Size.X.Offset, h = btn.Size.Y.Offset })
		end
	end
end

-- screen pt per local px of a board part: the layout's UIScales from it up to the board (the groups' Place, the board's
-- Fit). The motion Poses are left out: they breathe with hover / press / the entrance (r6b: they made 44 read 43.6).
function Binder._screenK(self: any, obj: Instance): number
	local k = 1
	local x: Instance? = obj
	local stop = self.board.Parent
	while x ~= nil and x ~= stop do
		for _, c in x:GetChildren() do
			if c:IsA("UIScale") and (c.Name == "Place" or c.Name == "Fit") then
				k *= c.Scale
			end
		end
		x = x.Parent
	end
	return k
end

function Binder._wireAll(self: any)
	local R, N = self.R, self.N
	self.press = {}
	local function reg(name: string, fn: () -> ())
		self.press[name] = fn
	end
	reg("Close", function()
		self:_close()
	end)
	self:_wire(R.close, N.close, self.press.Close)
	for i, tb in R.tabs do
		reg("Tab" .. i, function()
			self:_tabTo(i)
		end)
		self:_wire(tb, N.tabs[i], self.press["Tab" .. i])
	end
	reg("Action", function()
		self:_action()
	end)
	self:_wire(R.action, N.action, self.press.Action, { silent = true })
	for k, chip in R.chips do
		reg("Chip" .. k, function()
			self:_pickAmount(k)
		end)
		self:_wire(chip, N.chips[k], self.press["Chip" .. k])
	end
	reg("Contents", function()
		self:_contents()
	end)
	self:_wire(R.contents, N.contents, self.press.Contents)
	reg("Inspect", function()
		self:_inspect()
	end)
	self:_wire(R.inspect, N.inspect, self.press.Inspect)
	for _, spec in { { "CoinsPlus", R.coins, "Coins" }, { "GemsPlus", R.gems, "Gems" } } do
		local plus = if spec[2] ~= nil then spec[2]:FindFirstChild("PlusBtn") else nil
		local node = if plus ~= nil then self:_node(plus, { grow = 0.08, noFade = true }) else nil
		reg(spec[1], function()
			self:_shop(spec[3], node)
		end)
		self:_wire(plus, node, self.press[spec[1]])
	end
	-- the scroll bar follows the grid
	if R.scroller ~= nil then
		table.insert(self.connections, R.scroller:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
			self:_thumb()
		end))
	end
end

------------------------------------------------------------------------------------------------------------------------
-- device + layout (PLAN §6)
------------------------------------------------------------------------------------------------------------------------
function Binder._detectDevice(self: any)
	local last = UserInputService:GetLastInputType()
	local device = "Mouse"
	if last == Enum.UserInputType.Touch then
		device = "Touch"
	elseif string.find(last.Name, "Gamepad") ~= nil then
		device = "Gamepad"
	elseif UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled and not UserInputService.MouseEnabled then
		device = "Touch"
	end
	self.device = self.forcedDevice or device
	self.viewport = self.forcedViewport or InventoryScreenTabs.screenSize(self.gui, workspace.CurrentCamera)
end

-- (2026-11-18 phone playtest) the board fits the ScreenGui's own area: with ScreenInsets DeviceSafeInsets that is the
-- device safe area, so a phone's notch and home bar stay outside it. The camera's ViewportSize is the whole screen: an
-- iPhone's 844 x 390 board lost 47 pt a side to the safe-area clip. The camera only until the gui has a size.
function InventoryScreenTabs.screenSize(gui: any, cam: any): Vector2
	local s = if gui ~= nil then gui.AbsoluteSize else nil
	if typeof(s) == "Vector2" and s.X > 1 and s.Y > 1 then
		return s
	end
	return if cam ~= nil then cam.ViewportSize else Vector2.new(1920, 1080)
end

function Binder._layout(self: any)
	local mode = Layout.mode(self.viewport, self.device)
	local geo = Layout.of(mode, self.viewport)
	self.geo = geo
	local board = self.board
	board.Size = UDim2.fromOffset(geo.Canvas.X, geo.Canvas.Y)
	if self.fit ~= nil then
		self.fit.Scale = geo.Fit
	end
	for name, g in self.groups do
		local xf = geo.Groups[name]
		if xf ~= nil then
			g.frame.Position = UDim2.fromOffset(xf.X, xf.Y)
			if g.place ~= nil then
				g.place.Scale = xf.S
			end
		end
	end
	-- (2026-11-18 phone playtest) the Info group is also a motion node (it slides in): its base follows the layout, or
	-- every frame put it back at the PC spot and phones lost the item name, description and CONTENTS (off screen)
	if self.N ~= nil and self.N.info ~= nil and self.groups.Info ~= nil then
		self.N.info.base = self.groups.Info.frame.Position
	end
	local R = self.R
	-- (2026-11-20, lobby UI scale pass I2; the user: "Make the CONTENTS label bigger on phones too") on a phone the
	-- CONTENTS pill's words grow 22 -> 27 board px (8.3 pt -> 10.2 on an iPhone SE, 9.1 -> 11.2 on an iPhone 15); the
	-- pill keeps its size (its UIScale is the hover / press motion's) and the words still fit it. Bases kept in a table:
	-- UiScale reads Base* attributes.
	do
		local k = if mode == "Phone" then 27 / 22 else 1
		self._contentsBase = self._contentsBase or {}
		for _, name in { "Label", "LabelShadow" } do
			local l = find(R.contents, name)
			if l ~= nil and l:IsA("TextLabel") then
				local base = self._contentsBase[name] or l.TextSize
				self._contentsBase[name] = base
				l.TextSize = math.floor(base * k + 0.5)
			end
		end
	end
	-- the grid window (phone: taller)
	if R.scroller ~= nil then
		R.scroller.Size = UDim2.fromOffset(600, geo.ClipH)
		R.scroller.Position = UDim2.fromOffset(300, 312 + geo.ClipH / 2)
	end
	if R.track ~= nil then
		R.track.Size = UDim2.fromOffset(8.6, geo.TrackH)
		R.track.Position = UDim2.fromOffset(588.6, 362.2 + geo.TrackH / 2)
	end
	if R.desc ~= nil then
		R.desc.TextSize = geo.DescSize
	end
	-- the wallet: a column at the board's bottom-left; one row on phones
	if R.gems ~= nil then
		local base = if geo.WalletRow then UDim2.fromOffset(18 + 248 + 118, 948 + 26) else UDim2.fromOffset(136, 1036)
		self.N.gems.base = base
	end
	-- touch hit frames (tablet / phone): the tabs' (template) and the small buttons' (_makeHits), each at least TouchPt
	-- on screen (2026-11-18 phone playtest: the safe-area board made the tabs' own 40 pt)
	for _, h in self.hits or {} do
		h.hit.Visible = geo.Touch
		if geo.Touch then
			local need = InventoryScreenTabs.TouchPt / math.max(self:_screenK(h.btn), 1e-3)
			-- offsets are whole px: round up (r6c: 89.4 became 89 and 44 pt read 43.8)
			h.hit.Size = UDim2.fromOffset(math.max(h.w, math.ceil(need)), math.max(h.h, math.ceil(need)))
		end
	end
	-- pad glyphs (console)
	for _, gl in { R.glyphLB, R.glyphRB, R.glyphX, find(R.inspect, "GlyphY"), find(R.contents, "GlyphY"), find(R.close, "GlyphB") } do
		if gl ~= nil then
			gl.Visible = geo.Glyphs
		end
	end
	self:_fitNames() -- (2026-11-20, scale pass I1) the names on the new card size
	self:_thumb()
end

------------------------------------------------------------------------------------------------------------------------
-- the stage: your character in a ViewportFrame (a WorldModel display puppet, D9), or the item's picture
------------------------------------------------------------------------------------------------------------------------
function Binder._buildStage(self: any)
	local view = self.R.view
	if view == nil then
		return
	end
	local world = Instance.new("WorldModel")
	world.Name = "World"
	mark(world)
	world.Parent = view
	local cam = Instance.new("Camera")
	cam.Name = "Camera"
	cam.FieldOfView = InventoryScreenTabs.Camera.Fov
	local h, d = InventoryScreenTabs.Camera.Height, InventoryScreenTabs.Camera.Distance
	cam.CFrame = CFrame.lookAt(Vector3.new(0, h, d), Vector3.new(0, h, 0))
	mark(cam)
	cam.Parent = view
	view.CurrentCamera = cam
	self.world = world
	self.stage = { kind = nil, emote = nil, emoteAt = 0, title = nil, render = nil, renderT = 0 }
end

function Binder._ensurePuppet(self: any): any
	if self.puppet ~= nil or not self.sw.AvatarStage or not self.shown then
		return self.puppet
	end
	local cvc = visuals()
	if cvc == nil or type(cvc.CreateDisplayPuppet) ~= "function" or self.world == nil then
		return nil
	end
	local player = Players.LocalPlayer
	local ok, handle = pcall(function(): any
		return cvc:CreateDisplayPuppet({
			CFrame = CFrame.lookAt(Vector3.zero, Vector3.new(0, 0, 1)),
			UserId = if player ~= nil then player.UserId else nil,
			Parent = self.world,
			Unarmed = true,
			Emote = "None",
		})
	end)
	if ok and handle ~= nil then
		self.puppet = handle
		if handle.Model ~= nil then
			mark(handle.Model)
		end
	else
		if not self.puppetWarned then
			self.puppetWarned = true
			warn("[InventoryScreenTabs] the stage avatar could not be made: " .. tostring(handle))
		end
	end
	return self.puppet
end

function Binder._dropPuppet(self: any)
	local p = self.puppet
	self.puppet = nil
	self.stageFit = nil
	if p ~= nil then
		pcall(function()
			p:Destroy()
		end)
	end
end

-- (2026-11-17 playtest) frame the avatar: its largest box so far (re-measured every 0.2 s), eased, at least Camera.Distance.
-- The box is taken around the avatar's root and a part farther than Camera.Reach from it is skipped: while the avatar
-- loads, a part sits far away for a moment (the second playtest's camera backed off to 20 studs and lost the body).
function Binder._fitStage(self: any, dt: number)
	local view, world = self.R.view, self.world
	local cam = if view ~= nil then view.CurrentCamera else nil
	if cam == nil or world == nil then
		return
	end
	local C = InventoryScreenTabs.Camera
	local root = world:FindFirstChild("HumanoidRootPart", true)
	local base = if root ~= nil and root:IsA("BasePart") then root.Position else Vector3.zero
	self.fitClock = (self.fitClock or 0) + dt
	if self.puppet ~= nil and (self.stageFit == nil or self.fitClock >= 0.2) then
		self.fitClock = 0
		local fit = self.stageFit or { lo = math.huge, hi = -math.huge, w = 0 }
		for _, p in world:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 0.95 then
				local cf, half = p.CFrame, p.Size / 2
				local c = cf.Position - base
				if c.Magnitude <= C.Reach then
					local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
					local ey = math.abs(r.Y) * half.X + math.abs(u.Y) * half.Y + math.abs(l.Y) * half.Z
					local ex = math.abs(r.X) * half.X + math.abs(u.X) * half.Y + math.abs(l.X) * half.Z
					fit.lo = math.min(fit.lo, c.Y - ey)
					fit.hi = math.max(fit.hi, c.Y + ey)
					fit.w = math.max(fit.w, math.abs(c.X) + ex)
				end
			end
		end
		self.stageFit = fit
	end
	local h, d = C.Height, C.Distance
	local fit = self.stageFit
	if fit ~= nil and fit.hi > fit.lo then
		local tanV = math.tan(math.rad(C.Fov / 2))
		local size = view.AbsoluteSize
		local aspect = if size.Y > 1 then size.X / size.Y else 1
		local needV = (fit.hi - fit.lo) / 2 * C.Margin / tanV
		local needH = fit.w * C.Margin / (tanV * aspect)
		d = math.clamp(math.max(needV, needH), C.Distance, C.MaxDistance)
		h = base.Y + (fit.lo + fit.hi) / 2
	end
	local k = math.min(1, math.max(dt, 0) * C.Ease)
	self.camH = if self.camH == nil then h else self.camH + (h - self.camH) * k
	self.camD = if self.camD == nil then d else self.camD + (d - self.camD) * k
	cam.CFrame = CFrame.lookAt(Vector3.new(base.X, self.camH, base.Z + self.camD), Vector3.new(base.X, self.camH, base.Z))
end

function Binder._setEmote(self: any, name: string?)
	local st = self.stage
	st.emote = name
	st.emoteAt = self.now
	local p = self:_ensurePuppet()
	if p ~= nil then
		pcall(function()
			p:SetEmote(name or "None")
		end)
	end
end

function Binder._emoteDuration(_self: any, name: string): number
	local cfg = emoteConfig()
	if cfg ~= nil and type(cfg.Emotes) == "table" then
		for _, e in cfg.Emotes do
			if e.Name == name then
				return e.Duration
			end
		end
	end
	return 2.5
end

function Binder._setTag(self: any, card: any?, animate: boolean)
	local st = self.stage
	local id = if card ~= nil and card.Kind == "Title" then card.Id else nil
	if st.title == id then
		return
	end
	st.title = id
	local N = self.N
	if st.render ~= nil then
		pcall(function()
			st.render:Destroy()
		end)
		st.render = nil
	end
	if id == nil then
		if animate then
			N.tag.s:to(0.6, T.Equip.TagOff)
			N.tag.a:to(0, T.Equip.TagOff)
		else
			N.tag.a:set(0)
		end
		return
	end
	local TR = titleRender()
	if TR ~= nil and self.R.tag ~= nil then
		local player = Players.LocalPlayer
		local ok, render = pcall(TR.new, self.R.tag, id, if player ~= nil then player.DisplayName else "Player",
			{ Size = InventoryScreenTabs.StageTitleSize, Surface = "Overhead" })
		if ok then
			st.render = render
			st.renderT = 0
			if render.Root ~= nil then
				mark(render.Root)
			end
		end
	end
	N.tag.a:set(1)
	if animate then
		N.tag.s:set(T.Equip.Tag.From)
		N.tag.s:to(1, T.Equip.Tag)
	else
		N.tag.s:set(1)
	end
end

function Binder._clearSkinView(self: any)
	local holder = self.R.skinView
	if holder ~= nil then
		for _, c in holder:GetChildren() do
			if c:GetAttribute(RUNTIME) == true or c:IsA("ViewportFrame") then
				c:Destroy()
			end
		end
	end
end

-- the stage for a card (M5): emotes = the avatar does it; titles = your name in that look over its head; effects = the
-- burst once; crates / boosts = the picture; skins = the gun wearing it
function Binder._stageFor(self: any, card: any, animate: boolean)
	local N, R = self.N, self.R
	if self.odds then
		self:_setOdds(false, animate)
	end
	local kind = card.Kind
	self.stage.kind = kind
	local isPic = kind == "Crate" or kind == "Use"
	local isSkin = kind == "Skin"
	if isPic or isSkin then
		self:_setTag(nil, animate)
		self:_setEmote(nil)
		if animate then
			N.view.a:to(0, T.Select.StageOut)
		else
			N.view.a:set(0)
		end
		if isPic and R.picture ~= nil then
			R.picture.Image = card.Icon or ""
			self:_clearSkinView()
			N.skinView.a:set(0)
			N.picture.a:set(if animate then 0 else 1)
			if animate then
				N.picture.s:set(T.Select.StageIn.From)
				N.picture.a:to(1, T.Select.StageIn, nil, 0.12)
				N.picture.s:to(1, T.Select.StageIn)
			else
				N.picture.s:set(1)
			end
		elseif isSkin then
			N.picture.a:set(0)
			self:_clearSkinView()
			local WM = weaponModels()
			if WM ~= nil and R.skinView ~= nil then
				local ok, vf = pcall(WM.icon, R.skinView, card.ItemId, card.SkinId, InventoryScreenTabs.SkinTilt)
				if ok and vf ~= nil then
					mark(vf)
				end
			end
			N.skinView.a:set(1)
			if animate then
				N.skinView.s:set(T.Select.StageIn.From)
				N.skinView.s:to(1, T.Select.StageIn)
			else
				N.skinView.s:set(1)
			end
		end
		return
	end
	-- the avatar
	N.picture.a:to(0, T.Select.StageOut)
	self:_clearSkinView()
	N.skinView.a:set(0)
	if N.view.a.b < 0.5 then
		if animate then
			N.view.a:set(0)
			N.view.s:set(0.9)
			N.view.a:to(1, T.Select.StageIn, nil, 0.12)
			N.view.s:to(1, T.Select.StageIn)
		else
			N.view.a:set(1)
			N.view.s:set(1)
		end
	end
	self:_setEmote(if kind == "Emote" then card.Id else nil)
	self:_setTag(if kind == "Title" then card else nil, animate)
	if kind == "Effect" and animate then
		self:_burst()
	end
end

function Binder._burst(self: any)
	local n = self.N.burst
	n.a:set(1)
	n.s:set(T.Burst.In.From)
	n.s:to(1, T.Burst.In)
	n.a:to(0, T.Burst.Out)
	n.s:to(1.08, T.Burst.Out)
end

-- M14 · CONTENTS: the crate's odds over the stage
function Binder._setOdds(self: any, on: boolean, animate: boolean)
	local N, R = self.N, self.R
	self.odds = on
	local face = find(R.contents, "Face")
	if face ~= nil then
		face.BackgroundColor3 = if on then C.White else Color3.fromHex("#5AB2FF")
	end
	for _, l in { find(R.contents, "Label") } do
		l.TextColor3 = if on then C.Navy else C.White
	end
	local shadow = find(R.contents, "LabelShadow")
	if shadow ~= nil then
		shadow.Visible = not on
	end
	if on then
		local card = self:_selectedCard()
		if card == nil or card.Kind ~= "Crate" then
			self.odds = false
			return
		end
		local owned = if self.state ~= nil then self.state.OwnedSkins else nil
		local ok, tiers = pcall(InventoryModel.finalTiers, card.Id, owned)
		tiers = if ok and type(tiers) == "table" then tiers else {}
		setText(find(R.odds, "Title"), card.Name .. " · ODDS")
		for j = 1, 5 do
			local row = find(R.odds, "Row" .. j)
			local t = tiers[j]
			if row ~= nil then
				row.Visible = t ~= nil
				if t ~= nil then
					local rar = row:FindFirstChild("Rarity")
					setText(rar, t.Label)
					if rar ~= nil then
						rar.TextColor3 = t.Color
					end
					setText(row:FindFirstChild("Skins"), t.SkinsText)
					setText(row:FindFirstChild("Chance"), t.Text)
					local fill = find(row, "Track.Fill")
					if fill ~= nil then
						fill.BackgroundColor3 = t.Color
					end
					self.rowFill[j].share = clamp01(t.Fill)
				end
			end
		end
		N.picture.a:to(0, T.Contents.PicOut)
		N.odds.a:set(0)
		N.odds.s:set(T.Contents.Panel.From)
		N.odds.a:to(1, T.Contents.Panel, nil, 0.14)
		N.odds.s:to(1, T.Contents.Panel)
		for j, rn in N.rows do
			local d = T.Contents.Rows.Delay + T.Contents.Rows.Stagger * (j - 1)
			rn.a:set(0)
			rn.dy:set(T.Contents.Rows.From)
			rn.a:to(1, T.Contents.Rows, d - T.Contents.Rows.Delay)
			rn.dy:to(0, T.Contents.Rows, d - T.Contents.Rows.Delay)
			local fv = self.rowFill[j]
			fv:set(0)
			fv:to(fv.share or 0, T.Contents.Bars, T.Contents.Bars.Stagger * (j - 1))
		end
	else
		for _, rn in N.rows do
			if animate then
				rn.a:to(0, T.Contents.Fold)
			else
				rn.a:set(0)
			end
		end
		if animate then
			N.odds.a:to(0, T.Contents.Fold)
			N.odds.s:to(T.Contents.Fold.To, T.Contents.Fold)
			local card = self:_selectedCard()
			if card ~= nil and (card.Kind == "Crate" or card.Kind == "Use") then
				N.picture.a:to(1, { Time = 0.14, Style = "Quad", Dir = "Out" }, 0.08)
			end
		else
			N.odds.a:set(0)
		end
	end
end

------------------------------------------------------------------------------------------------------------------------
-- cards
------------------------------------------------------------------------------------------------------------------------
function Binder._tabName(self: any): string
	return TAB_NAMES[self.tab] or "All"
end

function Binder._effective(self: any, card: any): any
	local o = self.overrides[card.Key]
	if o ~= nil then
		card.Equipped = o.Equipped
	end
	return card
end

function Binder._listFor(self: any, tab: string): { any }
	local list = Data.cards(self.state, tab)
	-- optimistic EQUIP / UNEQUIP (M6 / M7): what the press said until the server answers
	if next(self.overrides) ~= nil then
		for _, c in list do
			local o = self.overrides[c.Key]
			if o ~= nil then
				c.Equipped = o.Equipped
			elseif c.Kind == "Title" or c.Kind == "Skin" then
				for key, ov in self.overrides do
					if ov.Equipped and key ~= c.Key and ov.Kind == c.Kind and (c.Kind == "Title" or ov.Gun == c.ItemId) then
						c.Equipped = false
					end
				end
			end
		end
	end
	return list
end

-- the grid's screen px per canvas px (CanvasPosition is in screen px: it scales with the Board's UIScale)
local function canvasK(sc: ScrollingFrame, contentH: number?): number
	local h = contentH or 0
	if h > 0 and sc.AbsoluteCanvasSize.Y > 0 then
		return sc.AbsoluteCanvasSize.Y / h
	end
	return 1
end

local function slotCentre(i: number): (number, number)
	local col = (i - 1) % 3
	local row = math.floor((i - 1) / 3)
	return COLS_X[col + 1] + SLOT_W / 2, ROW0 + PITCH * row + SLOT_H / 2
end

-- (2026-11-20, lobby UI scale pass I1) a card's name keeps its one line: a long name that can't fit at the label's floor
-- size, or only fits drawn under 11 px tall (phones, tablets: "NEON ARCADE CRATE" lost its last word below the box or
-- squeezed to 8 pt), drops its trailing CRATE; the card shows the crate and the info panel keeps the whole name.
-- Checked again after every build and layout (Binder._fitNames).
local function fitName(label: Instance?, name: string)
	if label == nil or not label:IsA("TextLabel") then
		return
	end
	label.Text = name
	if label.AbsoluteSize.X > 1 and (not label.TextFits or (label.TextBounds.Y > 0 and label.TextBounds.Y < 11)) then
		local short = string.gsub(name, "%s+[Cc][Rr][Aa][Tt][Ee]$", "")
		if short ~= name then
			label.Text = short
		end
	end
end

function Binder._fitNames(self: any)
	for _, rec in self.cards or {} do
		if rec.card ~= nil and rec.rest ~= nil and rec.sel ~= nil then
			fitName(rec.rest:FindFirstChild("ItemName"), rec.card.Name)
			fitName(rec.sel:FindFirstChild("ItemName"), rec.card.Name)
		end
	end
end

function Binder._makeCard(self: any, i: number, card: any?): any
	local template = self.R.cardTemplate
	local inst = template:Clone()
	inst.Name = if card ~= nil then "Card_" .. card.Key else "Empty" .. i
	mark(inst)
	local cx, cy = slotCentre(i)
	inst.Position = UDim2.fromOffset(cx, cy)
	inst.Visible = true
	local rest = inst:FindFirstChild("RestLook")
	local sel = inst:FindFirstChild("SelLook")
	local badge = inst:FindFirstChild("Badge")
	local rec: any = { i = i, card = card, inst = inst, rest = rest, sel = sel, badge = badge, empty = card == nil }
	local owned = card ~= nil and card.Owned
	local ink = if owned then C.Owned else C.Locked
	-- the rest look
	local tile = rest:FindFirstChild("Tile")
	local strip = rest:FindFirstChild("Strip")
	local shade = rest:FindFirstChild("Shade")
	if not owned then
		tile.BackgroundTransparency = 0.7
		strip.ImageTransparency = 0.4
		shade.Visible = true
	end
	local rname = rest:FindFirstChild("ItemName")
	local sname = sel:FindFirstChild("ItemName")
	if card == nil then
		rname.Text = ""
		sel.Visible = false
		inst.Selectable = false
		inst.Active = false
		inst.AutoButtonColor = false
		local art = find(rest, "Clip.Art")
		art.Image = ""
	else
		fitName(rname, card.Name)
		rname.TextColor3 = ink
		fitName(sname, card.Name)
		sname.TextColor3 = ink
		local face = sel:FindFirstChild("Face")
		if not owned then
			face.ImageTransparency = 0.45
			sel:FindFirstChild("Shade").Visible = true
		end
		-- outline: your gold everywhere (D7); OutlineByRarity = the item's rarity
		local outline = sel:FindFirstChild("Outline")
		if self.sw.OutlineByRarity then
			local id = outline:GetAttribute(card.Rarity)
			if type(id) == "string" then
				outline.Image = id
			end
		end
		self:_cardArt(rec, card, ink)
		-- the count splat (D12)
		local showCount = owned and card.ShowCount and self.sw.CountOnAll
		for _, look in { rest, sel } do
			local cnt = look:FindFirstChild("Count")
			if cnt ~= nil then
				cnt.Visible = showCount
				setText(cnt:FindFirstChild("Label"), "x" .. tostring(card.Count))
			end
		end
		-- shines: owned Legendary cards (M17)
		rec.shineRest = find(rest, "Clip.Shine")
		rec.shineSel = sel:FindFirstChild("Shine")
		rec.legendary = owned and card.Rarity == "Legendary" and self.sw.Shine
		if CardShine ~= nil then
			for _, p in { rec.shineRest, rec.shineSel } do
				if p ~= nil then
					pcall(CardShine.attach, p)
				end
			end
		end
	end
	inst.Parent = self.R.scroller
	-- motion
	rec.node = self:_node(inst, { grow = T.Hover.Card.To - 1, noFade = true })
	rec.restParts = capture(rest)
	rec.selParts = capture(sel)
	rec.badgeParts = capture(badge)
	rec.e = newVal(self, 0)
	rec.eq = newVal(self, if card ~= nil and card.Equipped then 1 else 0)
	rec.lastE = -1
	rec.lastEq = -1
	rec.lastA = -1
	rec.selFrame = sel
	rec.conns = {}
	if card ~= nil then
		self:_wire(inst, rec.node, function()
			self.userPicked = true
			self:_select(card.Key, true)
		end, {
			onHover = function(on: boolean)
				if self.sw.SelectPop and card.Key ~= self.selKey then
					rec.e:to(if on then T.Hover.Pop.To else 0, if on then T.Hover.Pop else T.Hover.Leave)
				end
			end,
		}, rec.conns)
	end
	return rec
end

-- a card's picture by kind (rest + selected look)
function Binder._cardArt(self: any, rec: any, card: any, ink: Color3)
	local rest, sel = rec.rest, rec.sel
	local rArt = find(rest, "Clip.Art")
	local sArt = sel:FindFirstChild("Art")
	local rHolder = find(rest, "Clip.Holder")
	local sHolder = sel:FindFirstChild("Holder")
	local kind = card.Kind
	local function put(img: ImageLabel, b: { number }, image: string, color: Color3?)
		img.Position, img.Size = boxProps(b)
		img.Image = image
		img.ImageColor3 = color or C.White
	end
	if kind == "Crate" or kind == "Use" then
		put(rArt, ART.Pic[1], card.Icon or "")
		put(sArt, ART.Pic[2], card.Icon or "")
	elseif kind == "Emote" then
		local sil = self.R.cardTemplate:GetAttribute("Emote") or ""
		put(rArt, ART.Emote[1], sil, ink)
		put(sArt, ART.Emote[2], sil, ink)
	elseif kind == "Effect" then
		local image = if self.R.burst ~= nil then self.R.burst.Image else ""
		put(rArt, ART.Effect[1], image, C.Burst)
		put(sArt, ART.Effect[2], image, C.Burst)
	else
		rArt.Image = ""
		sArt.Image = ""
		local b1, b2 = if kind == "Skin" then ART.Skin[1] else ART.Title[1], if kind == "Skin" then ART.Skin[2] else ART.Title[2]
		rHolder.Position, rHolder.Size = boxProps(b1)
		sHolder.Position, sHolder.Size = boxProps(b2)
		rec.live = kind -- made when the card is near the window (_liveArt)
	end
end

-- skins / titles draw live only near the window (D23-like): made on demand, dropped far away
function Binder._liveArt(self: any)
	local sc = self.R.scroller
	if sc == nil then
		return
	end
	local top = sc.CanvasPosition.Y / canvasK(sc, self.contentH)
	local h = self.geo and self.geo.ClipH or 436
	local keep = InventoryScreenTabs.ShowKeep * PITCH
	for _, rec in self.cards do
		if rec.live ~= nil and rec.card ~= nil then
			local _, cy = slotCentre(rec.i)
			local near = cy > top - keep - SLOT_H and cy < top + h + keep + SLOT_H
			if near and rec.liveMade == nil then
				rec.liveMade = {}
				local card = rec.card
				local holders = { find(rec.rest, "Clip.Holder"), rec.sel:FindFirstChild("Holder") }
				for k, holder in holders do
					if card.Kind == "Skin" then
						local WM = weaponModels()
						if WM ~= nil then
							local ok, vf = pcall(WM.icon, holder, card.ItemId, card.SkinId, InventoryScreenTabs.SkinTilt)
							if ok and vf ~= nil then
								mark(vf)
								if not card.Owned then
									vf.ImageTransparency = 0.5
								end
							end
						end
					elseif card.Kind == "Title" then
						local TR = titleRender()
						if TR ~= nil then
							local player = Players.LocalPlayer
							local size = if k == 1 then InventoryScreenTabs.TitleSize else InventoryScreenTabs.TitleSize * 1.24
							local ok, render = pcall(TR.new, holder, card.Id, if player ~= nil then player.DisplayName else "Player",
								{ Size = size, Surface = "Preview" })
							if ok then
								if render.Root ~= nil then
									mark(render.Root)
								end
								table.insert(rec.liveMade, render)
							end
						end
					end
				end
				rec.partsDirty = true
			elseif not near and rec.liveMade ~= nil then
				for _, r in rec.liveMade do
					pcall(function()
						r:Destroy()
					end)
				end
				for _, holder in { find(rec.rest, "Clip.Holder"), rec.sel:FindFirstChild("Holder") } do
					for _, c in holder:GetChildren() do
						c:Destroy()
					end
				end
				rec.liveMade = nil
			end
		end
	end
end

function Binder._dropCards(self: any)
	local deadVals, deadNodes = {}, {}
	for _, rec in self.cards do
		if rec.liveMade ~= nil then
			for _, r in rec.liveMade do
				pcall(function()
					r:Destroy()
				end)
			end
		end
		for _, c in rec.conns or {} do
			c:Disconnect()
		end
		rec.inst:Destroy()
		deadNodes[rec.node] = true
		deadVals[rec.e] = true
		deadVals[rec.eq] = true
		for _, k in { "a", "dx", "dy", "s", "hov", "press", "pop", "shake" } do
			deadVals[rec.node[k]] = true
		end
	end
	table.clear(self.cards)
	local keepNodes = {}
	for _, n in self.nodes do
		if not deadNodes[n] then
			table.insert(keepNodes, n)
		end
	end
	self.nodes = keepNodes
	local keepVals = {}
	for _, v in self.vals do
		if not deadVals[v] then
			table.insert(keepVals, v)
		end
	end
	self.vals = keepVals
end

-- (re)build the shown tab's cards; keeps the selection when its key is still there
function Binder._buildTab(self: any, initial: boolean?)
	self:_dropCards()
	local list = self:_listFor(self:_tabName())
	self.list = list
	local slots = Data.slots(#list)
	for i = 1, slots do
		local rec = self:_makeCard(i, list[i])
		table.insert(self.cards, rec)
	end
	self:_fitNames() -- (2026-11-20, scale pass I1) the cards are placed now
	-- canvas
	local rows = math.ceil(slots / 3)
	local h = ROW0 + PITCH * (rows - 1) + SLOT_H + 14
	if self.R.scroller ~= nil then
		self.R.scroller.CanvasSize = UDim2.fromOffset(600, h)
	end
	self.contentH = h
	-- selection: the card you picked stays picked (the crate / showroom returns); else the tab's default
	local key = if self.userPicked then self.selKey else nil
	if key == nil or Data.find(list, key) == nil then
		key = Data.defaultKey(list, self:_tabName())
	end
	self.selKey = nil
	if key ~= nil then
		self:_select(key, false)
	else
		self:_showInfo(nil, false)
	end
	self:_thumb()
	self:_liveArt()
	local _ = initial
end

function Binder._selectedCard(self: any): any
	if self.selKey == nil then
		return nil
	end
	local _, c = Data.find(self.list, self.selKey)
	return c
end

function Binder._recOf(self: any, key: string?): any
	if key == nil then
		return nil
	end
	for _, rec in self.cards do
		if rec.card ~= nil and rec.card.Key == key then
			return rec
		end
	end
	return nil
end

-- M5 · select a card
function Binder._select(self: any, key: string, animate: boolean)
	local rec = self:_recOf(key)
	if rec == nil or rec.empty then
		return
	end
	local old = self:_recOf(self.selKey)
	if old ~= nil and old ~= rec then
		-- (2026-11-17 playtest) a click right after a tab switch / the entrance: the old card's delayed grow was still
		-- waiting and landed after this shrink, so two cards looked selected. Drop its waiting tweens first.
		old.e:set(old.e.v)
		old.e:to(0, T.Select.Back)
	end
	local changed = self.selKey ~= key
	self.selKey = key
	if animate then
		rec.e:to(1, T.Select.Grow)
	else
		rec.e:set(1)
	end
	if changed or not animate then
		self.amount = 1
		self:_showInfo(rec.card, animate)
		self:_stageFor(rec.card, animate)
	end
	-- keep it in the window (the pad, OpenCard)
	self:_scrollInto(rec.i, animate)
end

function Binder._scrollInto(self: any, i: number, animate: boolean)
	local sc = self.R.scroller
	if sc == nil then
		return
	end
	local _, cy = slotCentre(i)
	local h = self.geo and self.geo.ClipH or 436
	local k = canvasK(sc, self.contentH)
	local top = sc.CanvasPosition.Y / k
	local want = top
	if cy - SLOT_H / 2 - 50 < top then
		want = math.max(0, cy - SLOT_H / 2 - 50)
	elseif cy + SLOT_H / 2 + 14 > top + h then
		want = cy + SLOT_H / 2 + 14 - h
	end
	want = math.clamp(want, 0, math.max(0, (self.contentH or h) - h))
	if want ~= top then
		if animate then
			self.scrollV = self.scrollV or newVal(self, top)
			self.scrollV.global = true
			self.scrollV:set(top)
			self.scrollV:to(want, { Time = 0.45, Style = "Cubic", Dir = "Out" })
		else
			sc.CanvasPosition = Vector2.new(0, want * k)
		end
	end
end

function Binder._thumb(self: any)
	local R = self.R
	if R.thumb == nil or R.scroller == nil then
		return
	end
	local geo = self.geo
	local trackH = if geo then geo.TrackH else 367.7
	local vis = if geo then geo.ClipH else 436
	local full = math.max(vis, self.contentH or vis)
	local th = math.clamp(trackH * vis / full, 60, trackH)
	local sc = R.scroller
	local maxAbs = sc.AbsoluteCanvasSize.Y - sc.AbsoluteWindowSize.Y
	local y = if maxAbs > 0.5 then (trackH - th) * clamp01(sc.CanvasPosition.Y / maxAbs) else 0
	R.thumb.Size = UDim2.new(1, 0, 0, th)
	R.thumb.Position = UDim2.new(0.5, 0, 0, y + th / 2) -- centre-anchored (0.5, 0.5)
	R.track.Visible = full > vis + 8
end

------------------------------------------------------------------------------------------------------------------------
-- item info, the action button, the chips and pills (M5, M15)
------------------------------------------------------------------------------------------------------------------------
function Binder._roll(self: any, roll: any, text: string, animate: boolean)
	if roll.labelA == nil then
		return
	end
	if not animate then
		roll.v:set(1)
		roll.labelA.Text = text
		roll.labelB.Text = ""
		roll.labelA.Position = roll.restA or roll.labelA.Position
		roll.restA = roll.labelA.Position
		return
	end
	if roll.labelA.Text == text and roll.next == nil then
		return
	end
	roll.restA = roll.restA or roll.labelA.Position
	roll.next = text
	roll.labelB.Text = text
	roll.v:set(0)
	roll.v:to(1, { Time = T.Select.RollOut.Time + T.Select.RollIn.Time, Style = "Linear", Dir = "Out" })
end

function Binder._applyRoll(self: any, roll: any)
	if roll.labelA == nil or roll.restA == nil then
		return
	end
	local p = roll.v.v
	local out = T.Select.RollOut.Time / (T.Select.RollOut.Time + T.Select.RollIn.Time)
	local a, b = roll.labelA, roll.labelB
	local base = roll.restA
	if p >= 1 then
		if roll.next ~= nil then
			a.Text = roll.next
			roll.next = nil
		end
		a.Position = base
		b.Position = base + UDim2.fromOffset(0, roll.dist)
		return
	end
	if p < out then
		local u = ease("Quad", "In", p / out)
		a.Position = base + UDim2.fromOffset(0, -roll.dist * u)
		b.Position = base + UDim2.fromOffset(0, roll.dist)
	else
		local u = ease("Cubic", "Out", (p - out) / (1 - out))
		a.Position = base + UDim2.fromOffset(0, -roll.dist)
		b.Position = base + UDim2.fromOffset(0, roll.dist * (1 - u))
	end
end

local function popIn(n: any, on: boolean, animate: boolean, delay: number?)
	if on then
		if n.a.b > 0.5 then
			return
		end
		if animate then
			n.a:set(0)
			n.s:set(0)
			n.a:to(1, { Time = 0.12, Style = "Quad", Dir = "Out" }, delay)
			n.s:to(1, T.Select.PopIn, (delay or 0) - T.Select.PopIn.Delay)
		else
			n.a:set(1)
			n.s:set(1)
		end
	elseif n.a.b > 0.01 then
		if animate then
			n.a:to(0, T.Select.Hide)
			n.s:to(T.Select.Hide.To, T.Select.Hide)
		else
			n.a:set(0)
		end
	end
end

function Binder._amountsOf(self: any, card: any?): { number }
	if card == nil or not card.Owned or not (card.Kind == "Crate" or card.Kind == "Use") then
		return {}
	end
	local st = self.state or {}
	local item = if card.Kind == "Crate" then card.Id else { Id = card.Id, Kind = "Consumable" }
	local ok, am = pcall(InventoryModel.finalAmounts, item, card.Count, { Boosts = st.Boosts, Now = st.Now })
	return if ok and type(am) == "table" then am else {}
end

function Binder._showChips(self: any, card: any?, animate: boolean)
	local am = self:_amountsOf(card)
	if not table.find(am, self.amount) then
		self.amount = 1
	end
	self.chipValues = {}
	local R, N = self.R, self.N
	for k = 1, 3 do
		local j = k - (3 - #am)
		local v = am[j]
		local chip = R.chips[k]
		if v == nil then
			popIn(N.chips[k], false, animate)
		else
			self.chipValues[k] = v
			local text = "x" .. tostring(v)
			setText(chip:FindFirstChild("Label"), text)
			setText(chip:FindFirstChild("LabelShadow"), text)
			self:_chipLook(k, v == self.amount)
			popIn(N.chips[k], true, animate, T.Chip.Stagger * (k - 1) + 0.12)
		end
	end
end

function Binder._chipLook(self: any, k: number, on: boolean)
	local chip = self.R.chips[k]
	local face = chip and chip:FindFirstChild("Face")
	if face == nil then
		return
	end
	face.BackgroundColor3 = if on then C.White else C.Dark
	local stroke = face:FindFirstChildOfClass("UIStroke")
	if stroke ~= nil then
		stroke.Color = if on then C.ChipOn else C.White
	end
	local label = chip:FindFirstChild("Label")
	if label ~= nil then
		label.TextColor3 = if on then C.Navy else C.White
	end
	local shadow = chip:FindFirstChild("LabelShadow")
	if shadow ~= nil then
		shadow.Visible = not on
	end
	-- the chip's own fade keeps its look as its base
	local n = self.N.chips[k]
	if n ~= nil and n.parts ~= nil then
		for _, rec in n.parts do
			if rec[1] == face and rec[2] == "BackgroundTransparency" then
				rec[3] = if on then 0 else 0.38
			end
		end
		n.lastA = -1
	end
end

function Binder._showInfo(self: any, card: any?, animate: boolean)
	local R, N = self.R, self.N
	if card == nil then
		self:_roll(self.rollName, "", false)
		setText(R.desc, "")
		popIn(N.action, false, animate)
		popIn(N.contents, false, animate)
		popIn(N.inspect, false, animate)
		self:_showChips(nil, animate)
		return
	end
	local label = Data.actionOf(card)
	self:_roll(self.rollName, card.Name, animate)
	if animate then
		self.descA:set(0.1)
		self.descA:to(1, T.Select.Line)
		self:_at(T.Select.Line.Delay, function()
			setText(R.desc, card.Desc)
		end)
	else
		setText(R.desc, card.Desc)
	end
	popIn(N.contents, card.Kind == "Crate" and card.Owned and self.sw.Contents, animate, 0.12)
	popIn(N.inspect, card.Kind == "Skin" and card.Owned, animate, 0.12)
	self:_showChips(card, animate)
	self:_showButton(label, animate)
end

function Binder._showButton(self: any, label: string?, animate: boolean)
	local n = self.N.action
	if label == nil then
		popIn(n, false, animate)
		return
	end
	if n.a.b < 0.5 then
		self:_roll(self.rollBtn, label, false)
		popIn(n, true, animate)
	elseif animate then
		self:_roll(self.rollBtn, label, true)
		popIt(n, T.Select.Bump.Time)
	else
		self:_roll(self.rollBtn, label, false)
	end
end

function Binder._pickAmount(self: any, k: number)
	local v = self.chipValues and self.chipValues[k]
	if v == nil then
		return
	end
	self.amount = v
	for j = 1, 3 do
		if self.chipValues[j] ~= nil then
			self:_chipLook(j, j == k)
		end
	end
end

function Binder._toast(self: any, text: string)
	local R, N = self.R, self.N
	if R.toast == nil then
		return
	end
	local label = R.toast:FindFirstChild("Text")
	setText(label, text)
	local w = math.max(380, #text * 24 + 60)
	R.toast.Size = UDim2.fromOffset(w, 66)
	if label ~= nil then
		label.Size = UDim2.fromOffset(w, 66)
		label.Position = UDim2.fromOffset(w / 2, 35)
	end
	local n = N.toast
	n.a:set(0)
	n.dy:set(-10)
	n.a:to(1, T.Toast.In)
	n.dy:to(0, T.Toast.In)
	n.a:to(0, T.Toast.Out, T.Toast.In.Time + T.Toast.Hold)
end

------------------------------------------------------------------------------------------------------------------------
-- the actions (M6 EQUIP / M7 UNEQUIP / M9 OPEN / M10 USE / M14 CONTENTS / M16 INSPECT / the wallet's "+")
------------------------------------------------------------------------------------------------------------------------
function Binder._soon(self: any, n: any?)
	if n ~= nil then
		deny(n)
	end
	sound("UiError")
	self:_toast("Soon!")
end

function Binder._action(self: any)
	local card = self:_selectedCard()
	local label = Data.actionOf(card)
	local N, actions = self.N, self.actions
	if card == nil or label == nil then
		return
	end
	if label == "OPEN" or label == "USE" then
		if self.state ~= nil and self.state.Busy then
			deny(N.action)
			sound("UiError")
			self:_toast("Wait for the opening to end")
			return
		end
		sound("UiConfirm")
		local n = math.max(1, math.min(self.amount, card.Count))
		if label == "OPEN" then
			if type(actions.Open) == "function" then
				actions.Open(card.Id, n)
			else
				self:_soon(N.action)
			end
		else
			if type(actions.Use) ~= "function" then
				self:_soon(N.action)
				return
			end
			for k = 1, n do
				local delay = if k <= InventoryScreenTabs.UseBurst then 0 else (k - InventoryScreenTabs.UseBurst) * InventoryScreenTabs.UseGap
				self:_at(delay, function()
					actions.Use(card.Id)
				end)
			end
		end
		return
	end
	-- EQUIP / UNEQUIP (skins, titles): optimistic
	local equip = label == "EQUIP"
	local fn = if equip then actions.Equip else actions.Unequip
	if type(fn) ~= "function" then
		self:_soon(N.action)
		return
	end
	sound("UiConfirm")
	self.overrides[card.Key] = { Equipped = equip, Kind = card.Kind, Id = card.Id, Gun = card.ItemId, At = self.now }
	self:_refreshEquipped(true)
	self:_showButton(if equip then "UNEQUIP" else "EQUIP", true)
	if card.Kind == "Title" then
		self.stage.title = nil
		self:_setTag(if equip then card else nil, true)
	end
	fn(card.Kind, card.Id)
end

-- the checks follow the (optimistic) equipped flags: pop on, shrink off (M6 / M7)
function Binder._refreshEquipped(self: any, animate: boolean)
	local list = self:_listFor(self:_tabName())
	for _, rec in self.cards do
		if rec.card ~= nil then
			local _, fresh = Data.find(list, rec.card.Key)
			local on = fresh ~= nil and fresh.Equipped
			rec.card.Equipped = on
			if animate then
				if on and rec.eq.b < 0.5 then
					rec.eq:set(0)
					rec.eq:to(1, T.Equip.Check)
				elseif not on and rec.eq.b > 0.5 then
					rec.eq:to(0, T.Equip.CheckOff)
				end
			else
				rec.eq:set(if on then 1 else 0)
			end
		end
	end
	local sel = self:_selectedCard()
	if sel ~= nil then
		local _, fresh = Data.find(list, sel.Key)
		if fresh ~= nil then
			sel.Equipped = fresh.Equipped
		end
	end
end

function Binder._contents(self: any)
	local card = self:_selectedCard()
	if card == nil or card.Kind ~= "Crate" then
		return
	end
	self:_setOdds(not self.odds, true)
end

function Binder._inspect(self: any)
	local card = self:_selectedCard()
	if card == nil or card.Kind ~= "Skin" then
		return
	end
	if type(self.actions.Inspect) ~= "function" then
		self:_soon(self.N.inspect)
		return
	end
	self:_at(T.Inspect.Delay, function()
		self.actions.Inspect("Skin", card.Id)
	end)
end

function Binder._shop(self: any, where: string, node: any?)
	if type(self.actions.Shop) ~= "function" then
		self:_soon(node)
		return
	end
	self.actions.Shop(where)
end

-- M11 · close: the cards fold up bottom-first (UiScreens' Pop fades the rest), then Back
function Binder._close(self: any)
	if self.closing then
		return
	end
	self.closing = true
	local n = #self.cards
	for i, rec in self.cards do
		rec.node.dy:to(T.Close.Cards.To, T.Close.Cards, T.Close.Cards.Stagger * (n - i))
	end
	self.blur:to(0, { Time = 0.22, Style = "Quad", Dir = "In" })
	self:_at(1, function()
		if self.shown and self.closing then
			self.closing = false
			for _, rec in self.cards do
				rec.node.dy:to(0, T.Select.Back)
			end
			self.blur:to(T.Open.Blur.To, T.Open.Blur)
		end
	end)
	if type(self.actions.Back) == "function" then
		self.actions.Back()
	end
end

-- M2 · tab
function Binder._tabTo(self: any, i: number)
	if i == self.tab or self.R.tabs[i] == nil then
		return
	end
	local old = self.tab
	self.tab = i
	self.tabOn[old]:to(0, T.Tab.Plate)
	self.tabOn[i]:to(1, T.Tab.Plate)
	if self.odds then
		self:_setOdds(false, true)
	end
	-- the old cards fold out, then the tab's cards rise
	local oc = self.cards
	for k, rec in oc do
		rec.node.dy:to(T.Tab.FoldOut.To, T.Tab.FoldOut, T.Tab.FoldOut.Stagger * (k - 1))
		rec.fadeOut = true
		rec.fadeAt = self.now + T.Tab.FoldOut.Stagger * (k - 1)
	end
	local wait = T.Tab.FoldOut.Stagger * #oc + T.Tab.FoldOut.Time
	self.tabGen = (self.tabGen or 0) + 1
	local gen = self.tabGen
	self:_at(wait, function()
		if gen ~= self.tabGen then
			return
		end
		self.selKey = nil
		self.userPicked = false
		if self.R.scroller ~= nil then
			self.R.scroller.CanvasPosition = Vector2.zero
		end
		self:_buildTab()
		for k, rec in self.cards do
			rec.node.dy:set(T.Tab.Rise.From)
			rec.node.dy:to(0, T.Tab.Rise, T.Tab.Rise.Stagger * (k - 1))
			rec.alpha0 = true
			rec.riseAt = self.now + T.Tab.Rise.Stagger * (k - 1)
			if rec.eq.b > 0.5 then
				rec.eq:set(0)
				rec.eq:to(1, T.Tab.Check, T.Tab.Rise.Stagger * (k - 1))
			end
		end
		local sel = self:_recOf(self.selKey)
		if sel ~= nil then
			sel.e:set(0.7)
			sel.e:to(1, T.Select.Grow, 0.06)
		end
		-- (2026-11-18 console playtest) LB / RB: the pad's focus moves to the new tab's selected card (it stayed on a
		-- removed card of the old tab: no ring, A did nothing)
		self:_padFocus()
	end)
end

------------------------------------------------------------------------------------------------------------------------
-- pad (X = the action, Y = CONTENTS / INSPECT; LB / RB / B are the lobby's), the focus ring (M12)
------------------------------------------------------------------------------------------------------------------------
function Binder._bindInput(self: any)
	self.casName = "InventoryTabsPad_" .. tostring(math.random(1, 1e6))
	table.insert(self.connections, UserInputService.LastInputTypeChanged:Connect(function()
		local before = self.device
		self:_detectDevice()
		if self.device ~= before then
			self:_layout()
		end
	end))
	local cam = workspace.CurrentCamera
	if cam ~= nil then
		table.insert(self.connections, cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			self:Refit()
		end))
	end
	-- (2026-11-18) the board fits the gui's safe area (screenSize): refit when it changes
	table.insert(self.connections, self.gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:Refit()
	end))
end

function Binder._padOn(self: any, on: boolean)
	if on == self.padBound then
		return
	end
	self.padBound = on
	if on then
		ContextActionService:BindActionAtPriority(self.casName, function(_name, inputState, input)
			if inputState ~= Enum.UserInputState.Begin or not self.shown then
				return Enum.ContextActionResult.Pass
			end
			if input.KeyCode == Enum.KeyCode.ButtonX then
				tap(self.N.action)
				self:_action()
				return Enum.ContextActionResult.Sink
			elseif input.KeyCode == Enum.KeyCode.ButtonY then
				local card = self:_selectedCard()
				if card ~= nil and card.Kind == "Crate" then
					tap(self.N.contents)
					self:_contents()
					return Enum.ContextActionResult.Sink
				elseif card ~= nil and card.Kind == "Skin" then
					tap(self.N.inspect)
					self:_inspect()
					return Enum.ContextActionResult.Sink
				end
			end
			return Enum.ContextActionResult.Pass
		end, false, 3101, Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY)
	else
		pcall(function()
			ContextActionService:UnbindAction(self.casName)
		end)
	end
end

-- the pad's focus: the selected card (else the open tab). PlayEntrance, a tab switch, a lost focus (2026-11-18)
function Binder._padFocus(self: any)
	if not self.shown or self.device ~= "Gamepad" then
		return
	end
	local rec = self:_recOf(self.selKey)
	local target = if rec ~= nil and rec.inst.Parent ~= nil then rec.inst else self.R.tabs[self.tab]
	if target == nil then
		return
	end
	self.padFocus = target
	self.ownFocus = target
	pcall(function()
		GuiService.SelectedObject = target
	end)
end

-- what the ring frames for a focused object: a card's visible look (selected: SelLook, else RestLook), else the object
function Binder._ringTarget(self: any, obj: GuiObject): GuiObject
	for _, rec in self.cards do
		if rec.inst == obj then
			if rec.e.v >= 0.5 and rec.selFrame ~= nil then
				return rec.selFrame
			end
			return rec.rest or obj
		end
	end
	return obj
end

function Binder._ringStep(self: any)
	local ring = self.R.ring
	local r = self.N.ring
	if ring == nil then
		return
	end
	local obj = GuiService.SelectedObject
	-- (2026-11-18 console playtest) a rebuilt grid (a tab switch, a crate used up) destroys the focused card: the pad
	-- kept a removed card (no ring, A did nothing), so focus the selected card again
	local own = self.ownFocus
	if self.shown and self.device == "Gamepad" and own ~= nil and own.Parent == nil and (obj == nil or obj == own) then
		self:_padFocus()
		obj = GuiService.SelectedObject
	end
	local on = self.shown and self.device == "Gamepad" and obj ~= nil and obj:IsDescendantOf(self.root)
	if on then
		self.ownFocus = obj
		-- the ring in Fx's board px (the Fx group is identity on every non-phone layout; phones have no pad)
		local fit = if self.fit ~= nil then self.fit.Scale else 1
		local bAbs = self.board.AbsolutePosition
		-- (2026-11-18 console playtest) frame the card you see: the selected look is 1.27x and moved up-left (SEL_K,
		-- SEL_DX / DY), so a ring around the button's own box cut through the enlarged card
		local look = self:_ringTarget(obj)
		local p = (look.AbsolutePosition - bAbs) / fit
		local s = look.AbsoluteSize / fit
		local pad = 8
		local tx, ty, tw, th = p.X - pad, p.Y - pad, s.X + 2 * pad, s.Y + 2 * pad
		if r.a.b < 0.5 then
			r.x:set(tx)
			r.y:set(ty)
			r.w:set(tw)
			r.h:set(th)
			r.a:to(1, T.Ring)
		elseif math.abs(r.x.b - tx) > 0.5 or math.abs(r.y.b - ty) > 0.5 or math.abs(r.w.b - tw) > 0.5 then
			r.x:to(tx, T.Ring)
			r.y:to(ty, T.Ring)
			r.w:to(tw, T.Ring)
			r.h:to(th, T.Ring)
		end
	elseif r.a.b > 0.5 then
		r.a:to(0, T.Ring)
	end
	ring.Visible = r.a.v > 0.01
	ring.Position = UDim2.fromOffset(r.x.v + r.w.v / 2, r.y.v + r.h.v / 2)
	ring.Size = UDim2.fromOffset(r.w.v, r.h.v)
end

------------------------------------------------------------------------------------------------------------------------
-- the API
------------------------------------------------------------------------------------------------------------------------
function Binder.SetState(self: any, state: any)
	self.state = state
	local R = self.R
	if type(state) == "table" then
		setText(find(R.coins, "Amount"), commas(tonumber(state.Coins) or 0))
		setText(find(R.gems, "Amount"), commas(tonumber(state.Gems) or 0))
	end
	-- drop the optimistic overrides the state now agrees with (or that waited too long)
	for key, o in self.overrides do
		if self.now - o.At > InventoryScreenTabs.EquipWait then
			self.overrides[key] = nil
		end
	end
	local list = self:_listFor(self:_tabName())
	local same = #list == #self.list
	if same then
		for i, c in list do
			if self.list[i] == nil or self.list[i].Key ~= c.Key or self.list[i].Owned ~= c.Owned then
				same = false
				break
			end
		end
	end
	if not same then
		self:_buildTab()
		return
	end
	-- the same cards: counts, equipped flags and the info follow in place
	for i, c in list do
		local rec = self.cards[i]
		local old = self.list[i]
		if rec ~= nil and rec.card ~= nil then
			if old.Count ~= c.Count then
				for _, look in { rec.rest, rec.sel } do
					setText(find(look, "Count.Label"), "x" .. tostring(c.Count))
				end
				if c.Count < old.Count or c.Count > old.Count then
					popIt(rec.node, T.Count.Bump.Time)
				end
			end
			local on = c.Equipped
			if on and rec.eq.b < 0.5 then
				rec.eq:set(0)
				rec.eq:to(1, T.Equip.Check)
			elseif not on and rec.eq.b > 0.5 then
				rec.eq:to(0, T.Equip.CheckOff)
			end
			rec.card = c
		end
	end
	local prevSel = self:_selectedCard()
	self.list = list
	local sel = self:_selectedCard()
	if sel ~= nil and prevSel ~= nil then
		local label = Data.actionOf(sel)
		if label ~= Data.actionOf(prevSel) or sel.Count ~= prevSel.Count then
			self:_showButton(label, self.shown)
			self:_showChips(sel, self.shown)
		end
	end
end

function Binder.PlayEntrance(self: any)
	self.shown = true
	self.closing = false
	self:_detectDevice()
	self:_layout()
	self:_padOn(true)
	local O = T.Open
	local N = self.N
	-- the world behind (E2): Lighting blur 0 -> 12 (+ the scrim, which UiScreens' Pop fades in)
	self:_blurOn()
	self.blur:set(0)
	self.blur:to(O.Blur.To, O.Blur)
	local lead = O.Lead
	N.title.dy:set(O.Title.From)
	N.title.dy:to(0, O.Title, lead)
	N.underline.s:set(O.Underline.From)
	N.underline.s:to(1, O.Underline, lead)
	N.close.s:set(O.Close.From)
	N.close.s:to(1, O.Close, lead)
	for i, n in N.tabs do
		n.dy:set(O.Tabs.From)
		n.dy:to(0, O.Tabs, lead + O.Tabs.Stagger * (i - 1))
	end
	for i, rec in self.cards do
		local d = lead + O.Cards.Stagger * (i - 1)
		rec.node.dy:set(O.Cards.From)
		rec.node.dy:to(0, O.Cards, d)
		if rec.card ~= nil and rec.card.Key == self.selKey then
			rec.e:set(O.SelGrow.From)
			rec.e:to(1, O.SelGrow, d + O.Cards.Delay)
		end
		if rec.eq.b > 0.5 then
			rec.eq:set(0)
			rec.eq:to(1, O.Check, d + O.Cards.Delay)
		end
	end
	for j, n in { N.divTop, N.divBottom } do
		n.s:set(O.Dividers.From)
		n.s:to(1, O.Dividers, lead + O.Dividers.Stagger * (j - 1))
	end
	N.info.dx:set(O.Info.From)
	N.info.dx:to(0, O.Info, lead)
	if N.action.a.b > 0.5 then
		N.action.s:set(O.Button.From)
		N.action.s:to(1, O.Button, lead)
	end
	for _, n in { N.contents, N.inspect, N.chips[1], N.chips[2], N.chips[3] } do
		if n.a.b > 0.5 then
			n.s:set(O.Pills.From)
			n.s:to(1, O.Pills, lead)
		end
	end
	for k, n in { N.coins, N.gems } do
		n.dy:set(O.Wallet.From)
		n.dy:to(0, O.Wallet, lead + O.Wallet.Stagger * (k - 1))
	end
	N.view.s:set(O.Stage.From)
	N.view.s:to(1, O.Stage, lead)
	-- the stage: the avatar starts the selected emote / wears the selected title
	local card = self:_selectedCard()
	if card ~= nil then
		self.stage.title = nil
		self:_stageFor(card, false)
	end
	-- the pad's first focus: the selected card
	self:_padFocus()
	self:_newShines()
end

function Binder._blurOn(self: any)
	local blur = Lighting:FindFirstChild("InventoryBlur")
	if blur == nil then
		blur = Instance.new("BlurEffect")
		blur.Name = "InventoryBlur"
		blur.Size = 0
		mark(blur)
		blur.Parent = Lighting
	end
	self.blurFx = blur
end

function Binder._blurOff(self: any)
	local blur = self.blurFx or Lighting:FindFirstChild("InventoryBlur")
	self.blurFx = nil
	if blur ~= nil then
		blur:Destroy()
	end
end

-- M17 · a NEW card shines once when it first shows, then it is marked seen
function Binder._newShines(self: any)
	local keys = {}
	for _, rec in self.cards do
		local c = rec.card
		if c ~= nil and c.Owned and c.New and not self.newShone[c.Key] then
			self.newShone[c.Key] = true
			rec.newShineAt = self.now + 0.4 + 0.08 * #keys
			if c.SeenKey ~= nil then
				table.insert(keys, c.SeenKey)
			elseif (c.Kind == "Crate" or c.Kind == "Use") and type(self.actions.Seen) == "function" then
				self:_at(1.3, function()
					self.actions.Seen(c.Id)
				end)
			end
		end
	end
	if #keys > 0 and type(self.actions.MarkNew) == "function" then
		self:_at(1.3, function()
			self.actions.MarkNew(keys)
		end)
	end
end

function Binder.Step(self: any, dt: number)
	self.now += math.max(dt, 0)
	local now = self.now
	-- timers
	if #self.timers > 0 then
		local due = {}
		local keep = {}
		for _, t in self.timers do
			if now >= t.at then
				table.insert(due, t)
			else
				table.insert(keep, t)
			end
		end
		self.timers = keep
		for _, t in due do
			local ok, err = pcall(t.fn)
			if not ok then
				warn("[InventoryScreenTabs] " .. tostring(err))
			end
		end
	end
	for _, v in self.vals do
		v:step(now)
	end
	local transitions = self:_transitionsRunning()
	if self.wasTransitions and not transitions then
		-- a screen fade ended: every part's own value again
		for _, n in self.nodes do
			n.lastA = -1
		end
		for _, rec in self.cards do
			rec.lastA = -1
		end
	end
	self.wasTransitions = transitions
	for _, n in self.nodes do
		self:_applyNode(n, transitions)
	end
	-- tabs: the white plate and the label colour
	for i, tb in self.R.tabs do
		local on = self.tabOn[i].v
		local white = tb:FindFirstChild("White")
		local label = tb:FindFirstChild("Label")
		local shadow = tb:FindFirstChild("LabelShadow")
		if not transitions then
			if white ~= nil and white.ImageTransparency ~= 1 - on then
				white.ImageTransparency = 1 - on
			end
			if shadow ~= nil and shadow.TextTransparency ~= 0.2 + 0.8 * on then
				shadow.TextTransparency = 0.2 + 0.8 * on
			end
		end
		if label ~= nil then
			local col = C.White:Lerp(C.Navy, on)
			if label.TextColor3 ~= col then
				label.TextColor3 = col
			end
		end
	end
	-- cards: the rest / selected looks in one growing box, the badge, the fades
	for _, rec in self.cards do
		self:_applyCard(rec, transitions, now)
	end
	-- rolls, the description, the odds bars, the scroll glide, the blur
	self:_applyRoll(self.rollName)
	self:_applyRoll(self.rollBtn)
	if not transitions and self.descParts ~= nil and self.descA.v ~= self.lastDesc then
		self.lastDesc = self.descA.v
		fade(self.descParts, self.descA.v)
	end
	for j, fv in self.rowFill do
		local fill = find(self.R.odds, "Row" .. j .. ".Track.Fill")
		if fill ~= nil then
			-- centre-anchored (0.5, 0.5 like every part): the bar grows from the track's left end
			local w = math.max(fv.v, 0.0001)
			fill.Size = UDim2.fromScale(w, 1)
			fill.Position = UDim2.fromScale(w / 2, 0.5)
		end
	end
	if self.scrollV ~= nil and self.scrollV:moving() and self.R.scroller ~= nil then
		local sc = self.R.scroller
		sc.CanvasPosition = Vector2.new(0, self.scrollV.v * canvasK(sc, self.contentH))
	end
	if self.blurFx ~= nil then
		self.blurFx.Size = self.blur.v
	end
	-- the stage: loop the emote, step the title
	local st = self.stage
	if st ~= nil then
		if st.emote ~= nil and self.puppet ~= nil and now - st.emoteAt > self:_emoteDuration(st.emote) + 0.35 then
			st.emoteAt = now
			pcall(function()
				self.puppet:SetEmote(st.emote)
			end)
		end
		if self.puppet ~= nil then
			self:_fitStage(dt)
		end
		if st.render ~= nil then
			st.renderT += dt
			pcall(function()
				st.render:Step(st.renderT, dt, "Full")
			end)
		end
	end
	-- live card art (titles step; skins / titles near the window only)
	self.liveTick = (self.liveTick or 0) + dt
	if self.liveTick > 0.25 then
		self.liveTick = 0
		self:_liveArt()
	end
	for _, rec in self.cards do
		if rec.liveMade ~= nil and #rec.liveMade > 0 then
			rec.liveT = (rec.liveT or 0) + dt
			for _, r in rec.liveMade do
				pcall(function()
					r:Step(rec.liveT, dt, "Lite")
				end)
			end
		end
	end
	self:_ringStep()
end

function Binder._applyCard(self: any, rec: any, transitions: boolean, now: number)
	local e = rec.e.v
	local f = clamp01(e * 1.8)
	local cx = 80 + SEL_DX * clamp01(e)
	local cy = 88 + SEL_DY * clamp01(e)
	local k = lerp(1, SEL_K, e)
	if e ~= rec.lastE then
		rec.lastE = e
		rec.rest.Position = UDim2.fromOffset(cx, cy)
		rec.selFrame.Position = UDim2.fromOffset(cx, cy)
		local rg = rec.rest:FindFirstChild("Grow")
		local sg = rec.selFrame:FindFirstChild("Grow")
		if rg ~= nil then
			rg.Scale = k
		end
		if sg ~= nil then
			sg.Scale = k / SEL_K
		end
		rec.inst.ZIndex = if e > 0.02 then 5 else 1
		rec.selFrame.Visible = (not rec.empty) and f > 0.001
		rec.fadeDirty = true
	end
	-- the card's own alpha: 1, except a tab switch's fold-out / rise
	local a = 1
	if rec.fadeOut and rec.fadeAt ~= nil then
		a = 1 - clamp01((now - rec.fadeAt) / T.Tab.FoldOut.Time)
	elseif rec.alpha0 and rec.riseAt ~= nil then
		a = clamp01((now - rec.riseAt) / T.Tab.Rise.Time)
		if a >= 1 then
			rec.alpha0 = nil
		end
	end
	if not transitions and (rec.fadeDirty or a ~= rec.lastA or rec.partsDirty) then
		if rec.partsDirty then
			rec.partsDirty = nil
			rec.restParts = capture(rec.rest)
			rec.selParts = capture(rec.sel)
		end
		rec.fadeDirty = false
		rec.lastA = a
		fade(rec.restParts, (1 - f) * a)
		if not rec.empty then
			fade(rec.selParts, f * a)
		end
	end
	-- the badge (equipped)
	local q = rec.eq.v
	if q ~= rec.lastEq or e ~= rec.lastBadgeE then
		rec.lastEq = q
		rec.lastBadgeE = e
		local b = rec.badge
		local ce = clamp01(e)
		b.Position = UDim2.fromOffset(lerp(BADGE_REST.X, BADGE_SEL.X, ce), lerp(BADGE_REST.Y, BADGE_SEL.Y, ce))
		local pose = b:FindFirstChild("Pose")
		if pose ~= nil then
			pose.Scale = math.max(q * (0.8 + 0.2 * ce), 0)
		end
		b.Visible = q > 0.01 and not rec.empty
		if not transitions then
			b.ImageTransparency = 1 - clamp01(q * 3) * a
		end
	end
	-- shines (M17): owned Legendary every 2 s; NEW once
	if CardShine ~= nil and not rec.empty then
		local since = now - (self.since or 0) + (rec.i * 0.37) % 1 * 2
		local shown = self.shown and rec.legendary == true
		if rec.newShineAt ~= nil and now >= rec.newShineAt then
			local u = now - rec.newShineAt
			if u < CardShine.Pass then
				shown = true
				since = u
			else
				rec.newShineAt = nil
			end
		end
		for _, p in { rec.shineRest, rec.shineSel } do
			if p ~= nil then
				pcall(CardShine.step, p, since, shown and (if p == rec.shineRest then f < 0.5 else f >= 0.5))
			end
		end
	end
end

function Binder.Reset(self: any)
	self.shown = false
	self.lastTab = self.tab
	self.closing = false
	self:_padOn(false)
	self:_blurOff()
	self.blur:set(0)
	self:_setEmote(nil)
	self:_setTag(nil, false)
	self:_dropPuppet()
	if self.odds then
		self:_setOdds(false, false)
	end
	self.timers = {}
	for _, n in self.nodes do
		for _, k in { "dx", "dy", "press", "pop", "shake", "hov" } do
			n[k]:set(0)
		end
	end
	for _, rec in self.cards do
		rec.fadeOut = nil
		rec.alpha0 = nil
		rec.node.dy:set(0)
	end
	self.N.toast.a:set(0)
	self.N.burst.a:set(0)
	self.N.ring.a:set(0)
	self.N.info.dx:set(0)
	self.N.view.s:set(1)
	self.N.close.s:set(1)
	self.N.underline.s:set(1)
	self.N.divTop.s:set(1)
	self.N.divBottom.s:set(1)
	self:Step(0)
end

function Binder.Destroy(self: any)
	self.shown = false
	if self.bridge ~= nil then
		self.bridge:Destroy()
		self.bridge = nil
	end
	self:_padOn(false)
	self:_blurOff()
	self:_dropPuppet()
	self:_setTag(nil, false)
	for _, c in self.connections do
		c:Disconnect()
	end
	self.connections = {}
	self:_dropCards()
	for _, h in self.hits or {} do
		if h.hit:GetAttribute(RUNTIME) == true then
			h.hit:Destroy()
		end
	end
	self.hits = {}
	for f, vis in self.hidden do
		if f.Parent ~= nil then
			f.Visible = vis
		end
	end
	if self.world ~= nil then
		self.world:Destroy()
	end
	local cam = self.R.view and self.R.view:FindFirstChild("Camera")
	if cam ~= nil and cam:GetAttribute(RUNTIME) == true then
		cam:Destroy()
	end
	self.root.Visible = false
end

function Binder.GetDefault(self: any): string?
	return self.selKey
end

function Binder.CardItem(self: any): string?
	return self.selKey
end

function Binder.IsCardOpen(self: any): boolean
	return self.odds == true
end

function Binder.CloseCard(self: any)
	if self.odds then
		self:_setOdds(false, true)
	end
end

function Binder.HandleBack(self: any): boolean
	if self.odds then
		self:_setOdds(false, true)
		return true
	end
	return false
end

-- OpenCard: the showroom's return and the specs: select that card, on its tab (ALL when the shown tab lacks it)
function Binder.OpenCard(self: any, idOrKey: any): boolean
	if type(idOrKey) ~= "string" then
		return false
	end
	local key = idOrKey
	if not string.find(key, ":", 1, true) then
		key = (if string.sub(key, 1, 1) == "" then "" else InventoryModel.pagesKey("Crate", key))
	end
	if Data.find(self.list, key) == nil then
		local all = self:_listFor("All")
		if Data.find(all, key) == nil then
			return false
		end
		self.tabOn[self.tab]:set(0)
		self.tab = 1
		self.tabOn[1]:set(1)
		self.selKey = key
		self.userPicked = true
		self:_buildTab()
	end
	self.userPicked = true
	self:_select(key, self.shown)
	return true
end

function Binder.SetTab(self: any, which: any)
	local i = if type(which) == "number" then which else table.find(TAB_NAMES, which)
	if type(i) == "number" then
		self:_tabTo(i)
	end
end

function Binder.CycleTab(self: any, dir: number)
	local n = #TAB_NAMES
	local i = ((self.tab - 1 + (if dir < 0 then -1 else 1)) % n) + 1
	if self.N.tabs[i] ~= nil then
		tap(self.N.tabs[i])
	end
	sound("UiClick")
	self:_tabTo(i)
end

function Binder.Throw(_self: any, _id: any): number
	return 0
end

function Binder.PunchCount(self: any, idOrKey: any)
	if type(idOrKey) ~= "string" then
		return
	end
	local key = if string.find(idOrKey, ":", 1, true) then idOrKey else InventoryModel.pagesKey("Crate", idOrKey)
	local rec = self:_recOf(key) or self:_recOf(InventoryModel.pagesKey("Use", idOrKey))
	if rec ~= nil then
		popIt(rec.node, T.Count.Bump.Time)
	end
	self:_showChips(self:_selectedCard(), true)
end

function Binder.Feedback(self: any, kind: string, idOrKey: any, text: any)
	local N = self.N
	local msg = if type(text) == "string" and text ~= "" then text else nil
	local key = if type(idOrKey) == "string" then idOrKey else nil
	if kind == "OpenRefused" or kind == "UseRefused" or kind == "InspectRefused" then
		deny(if kind == "InspectRefused" then N.inspect else N.action)
		sound("UiError")
		self:_toast(msg or "That didn't work. Try again")
	elseif kind == "Used" then
		local card = self:_selectedCard()
		if card ~= nil and card.Toast ~= nil then
			self:_at(T.Count.Delay, function()
				self:_toast(card.Toast)
			end)
		end
	elseif kind == "Equipped" or kind == "Unequipped" then
		if key ~= nil then
			self.overrides[key] = nil
		end
		self:_refreshEquipped(true)
		local sel = self:_selectedCard()
		if sel ~= nil then
			self:_showButton(Data.actionOf(sel), true)
		end
	elseif kind == "EquipRefused" or kind == "UnequipRefused" then
		if key ~= nil then
			self.overrides[key] = nil
		end
		self:_refreshEquipped(true)
		local sel = self:_selectedCard()
		if sel ~= nil then
			self:_showButton(Data.actionOf(sel), true)
			if sel.Kind == "Title" then
				self.stage.title = nil
				self:_setTag(sel, false)
			end
		end
		deny(N.action)
		sound("UiError")
		self:_toast(msg or "Couldn't do that. Try again")
	elseif kind == "ShopRefused" then
		self:_soon(nil)
	end
end

function Binder.Refit(self: any)
	self:_detectDevice()
	self:_layout()
end

function Binder.SetDevice(self: any, device: string?)
	self.forcedDevice = device
	self:Refit()
end

function Binder.SetViewport(self: any, size: Vector2?)
	self.forcedViewport = size
	self:Refit()
end

-- the Pages look's paging calls (InventoryController may call CycleTab only; these stay harmless)
function Binder.TurnPage(_self: any, _dir: number): boolean
	return false
end
function Binder.GoPage(_self: any, _n: number) end
function Binder.Page(_self: any): number
	return 1
end
function Binder.PageCount(_self: any): number
	return 1
end

function Binder.Inspect(self: any): any
	local cards = {}
	for _, rec in self.cards do
		local c = rec.card
		table.insert(cards, {
			Slot = rec.i,
			Key = if c then c.Key else nil,
			Kind = if c then c.Kind else "Empty",
			Owned = if c then c.Owned else false,
			Equipped = if c then c.Equipped else false,
			Count = if c then c.Count else 0,
			Selected = c ~= nil and c.Key == self.selKey,
			Sel = rec.e.v,
			Badge = rec.eq.v,
		})
	end
	local chips = {}
	for k = 1, 3 do
		local n = self.N.chips[k]
		if n.a.b > 0.5 and self.chipValues and self.chipValues[k] then
			table.insert(chips, self.chipValues[k])
		end
	end
	local sel = self:_selectedCard()
	return {
		Design = "Tabs",
		Version = InventoryScreenTabs.Version,
		Tab = self:_tabName(),
		TabIndex = self.tab,
		Tabs = Data.Labels,
		Selected = self.selKey,
		Action = if self.N.action.a.b > 0.5 then Data.actionOf(sel) else nil,
		ActionText = if self.R.labelA then self.rollBtn.next or self.R.labelA.Text else nil,
		Name = if self.R.nameA then self.rollName.next or self.R.nameA.Text else nil,
		Desc = if self.R.desc then self.R.desc.Text else nil,
		Chips = chips,
		Amount = self.amount,
		Contents = self.N.contents.a.b > 0.5,
		InspectPill = self.N.inspect.a.b > 0.5,
		Odds = self.odds == true,
		Cards = cards,
		Count = #self.list,
		Slots = #self.cards,
		Mode = if self.geo then self.geo.Mode else nil,
		Device = self.device,
		Viewport = self.viewport,
		PadFocus = if self.padFocus ~= nil then self.padFocus.Name else nil,
		Fit = if self.fit then self.fit.Scale else nil,
		Shown = self.shown,
		Stage = {
			Kind = if self.stage then self.stage.kind else nil,
			Emote = if self.stage then self.stage.emote else nil,
			Title = if self.stage then self.stage.title else nil,
			Puppet = self.puppet ~= nil,
			Picture = if self.R.picture then self.R.picture.Image else nil,
			Camera = if self.camD ~= nil then { Height = self.camH, Distance = self.camD } else nil,
		},
		Coins = if self.R.coins then find(self.R.coins, "Amount").Text else nil,
		Gems = if self.R.gems then find(self.R.gems, "Amount").Text else nil,
		Overrides = (function()
			local n = 0
			for _ in self.overrides do
				n += 1
			end
			return n
		end)(),
		Blur = if self.blurFx then self.blurFx.Size else 0,
	}
end

-- test hooks: what a click / hover does (false for a hidden or missing part)
function Binder._press(self: any, name: string): boolean
	if string.sub(name, 1, 5) == "Card_" then
		local key = string.sub(name, 6)
		local rec = self:_recOf(key)
		if rec == nil then
			return false
		end
		tap(rec.node)
		self.userPicked = true
		self:_select(key, true)
		return true
	end
	local fn = self.press[name]
	if fn == nil then
		return false
	end
	fn()
	return true
end

function Binder._hover(self: any, name: string, on: boolean): boolean
	if string.sub(name, 1, 5) == "Card_" then
		local rec = self:_recOf(string.sub(name, 6))
		if rec == nil then
			return false
		end
		rec.node.hov:to(if on then 1 else 0, if on then T.Hover.Card else T.Hover.Leave)
		if self.sw.SelectPop and rec.card.Key ~= self.selKey then
			rec.e:to(if on then T.Hover.Pop.To else 0, if on then T.Hover.Pop else T.Hover.Leave)
		end
		return true
	end
	return false
end

function Binder._scroll(self: any, y: number)
	if self.R.scroller ~= nil then
		local sc = self.R.scroller
		sc.CanvasPosition = Vector2.new(0, y * canvasK(sc, self.contentH))
		self:_liveArt()
	end
end

return table.freeze(InventoryScreenTabs)
