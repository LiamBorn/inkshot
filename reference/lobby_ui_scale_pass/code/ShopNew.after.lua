--!strict
--[[
	LobbyController.Screens.ShopNew — the new Shop (2026-11-19). The user, after the plan: "studio is open please build this,
	and remove the old shop with all the scripts for it". Plan reference/shop_newinkshot/PLAN.md (look §3, motion §5 M1-M17,
	effects §5a, the item drag §5b, devices §6, decisions D1-D25), contract reference/shop_newinkshot/build/CONTRACT.md §5,
	record reference/shop_newinkshot/build/CHANGES.md. Template: StarterGui.UI.WeaponShopScreen with Version "ShopNew"
	(the user's NewInkShot frames Section 2442:2055 + Pack View 2448:2489), every number in ShopNewMotion.

	What the player gets:
	  * the page (D19): one titled section per catalog section (Daily Deals = the KOI bundle's wide card + six skins for
	    gems; Crates & Boosts; Gem Packs; Coin Packs), the white bracket at the left (D10), the gem counter + "+", the red X,
	    the server status line; the lobby world behind it (D3, the avatar stays);
	  * M2 hover / pad focus = the frame's look: the white Selection Frame + a 3 degree tilt (the wide card x1.02); M3 press;
	  * D8 a skin card opens its item view, the bundle card its pack view (rows of its items, the first picked: D13); crates
	    and packs buy straight away (gems: our confirm; Robux: Roblox's prompt);
	  * the views: the camera glides behind the avatar and the item floats over its back (ShopShowcase, D5 / D11) and turns
	    when dragged (D12); everything else steps aside while it is dragged (M17, D24 / D25); PURCHASE (M11) / OWNED (D22) /
	    SOLD OUT (D4) in the pink banner (flat: its stripes were removed at the user's request);
	  * the X / B / Esc / Backspace go back one level (D9): a pop-up, the view, then the Shop (M13, no wipe).
	Everything moves from Step(dt) (the binder's own clock, no TweenService), so specs drive it frame by frame.

	The API is ShopPage's (the controller and LobbyController need no new calls): Open, Refresh, SetShop, SetCounters,
	Purchase, ConfirmGems, NotEnough, Toast, Notice, PointAt, PointAtPacks, HandleBack, CycleTab, Step, Inspect, SetDevice,
	Refit, PlayIntro, PlayClose, GetDefault, SetActions, Destroy, + V1's no-ops (SelectTab, CycleSkin, Select, GetSelection,
	SetInkColor). Design = "New" (ShopController's page mode). ShopController:Bind(self) is the binder's last step.
	Owner: New Shop build, lead.
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Motion = require(script.ShopNewMotion)
local T, C, L, Ease = Motion.T, Motion.C, Motion.L, Motion.Ease

local Screens = script.Parent
local LobbyUnit = Screens.Parent
local Controllers = LobbyUnit.Parent
local Client = Controllers.Parent

local function child(root: Instance?, path: string): Instance?
	local cur = root
	for _, seg in string.split(path, ".") do
		if cur == nil then
			return nil
		end
		cur = cur:FindFirstChild(seg)
	end
	return cur
end

local function tryRequire(inst: Instance?): any
	if inst ~= nil and inst:IsA("ModuleScript") then
		local ok, result = pcall(require, inst)
		if ok then
			return result
		end
		warn("[ShopNew] " .. inst:GetFullName() .. " failed to load: " .. tostring(result))
	end
	return nil
end

local CardShine = tryRequire(child(Client, "UI.CardShine"))
local UiFx = tryRequire(child(Client, "UI.UiFx"))
local InkSplat = tryRequire(child(Client, "UI.InkSplat"))
local WeaponModels = tryRequire(LobbyUnit:FindFirstChild("WeaponModels"))
local ServerStatus = tryRequire(child(Controllers, "UIController.MatchHud.Screens.GameplayHUDNew.ServerStatus"))

local ShopNew = {}
ShopNew.Design = "New"
ShopNew.Version = "ShopNew"
ShopNew.Motion = Motion
ShopNew.PadPriority = 3101 -- the Shop's own pad keys (X buys, PageUp / PageDown jump) while it shows
ShopNew.PadAction = "Inkwave.ShopNewPad"
ShopNew.IntroFallback = 1.5 -- s after Open: M1 plays even if no wipe reveal called PlayIntro

local ACTION_NAMES = { "OnBuy", "OnGift", "OnInspect", "OnPlus", "OnBack", "OnConfirm", "OnGiftSearch", "OnGiftPick", "OnGiftCancel", "OnToastAction" }
ShopNew.Actions = ACTION_NAMES

local Binder = {}
Binder.__index = Binder

------------------------------------------------------------------------------------------------
-- values: the binder's own tweens (deterministic: they only move in Step)
------------------------------------------------------------------------------------------------

type Seg = { T0: number, D: number, To: number, From: number?, E: (number) -> number }
type Val = { V: number, Segs: { Seg } }

local function newVal(v: number): Val
	return { V = v, Segs = {} }
end

local function easeOf(style: string?): (number) -> number
	return (if style ~= nil then (Ease :: any)[style] else nil) or Ease.linear
end

local function fmt(n: number): string
	local s = tostring(math.floor(math.abs(n) + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return (if n < 0 then "-" else "") .. out
end
ShopNew.fmt = fmt

------------------------------------------------------------------------------------------------
-- small helpers
------------------------------------------------------------------------------------------------

local function designSize(inst: Instance): Vector2
	local v = inst:GetAttribute("DesignSize")
	if typeof(v) == "Vector2" then
		return v
	end
	if inst:IsA("GuiObject") then
		return inst.AbsoluteSize
	end
	return Vector2.zero
end

-- a template clone placed by design px: its own Scale size -> Offset (centre at x, y in its parent's design px)
local function placeOffset(inst: GuiObject, x: number, y: number, size: Vector2?)
	local s = size or designSize(inst)
	inst.AnchorPoint = Vector2.new(0.5, 0.5)
	inst.Size = UDim2.fromOffset(s.X, s.Y)
	inst.Position = UDim2.fromOffset(x, y)
end

-- the design-px centre of a Scale-placed part inside a parent of `parentSize` design px
local function centreOf(inst: GuiObject, parentSize: Vector2): Vector2
	local p = inst.Position
	return Vector2.new(p.X.Scale * parentSize.X + p.X.Offset, p.Y.Scale * parentSize.Y + p.Y.Offset)
end

-- every visual transparency under `root` with its authored value (the fade helper of M1 / M5 / M10 / M13 / M17)
type FadeEntry = { Inst: Instance, Prop: string, Base: number }
local function collectFade(root: Instance, skip: { [Instance]: boolean }?): { FadeEntry }
	local out: { FadeEntry } = {}
	local function visit(inst: Instance)
		if skip ~= nil and skip[inst] then
			return
		end
		if inst:IsA("GuiObject") then
			if inst.BackgroundTransparency < 1 then
				table.insert(out, { Inst = inst, Prop = "BackgroundTransparency", Base = inst.BackgroundTransparency })
			end
			if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
				table.insert(out, { Inst = inst, Prop = "ImageTransparency", Base = (inst :: any).ImageTransparency })
			elseif inst:IsA("TextLabel") or inst:IsA("TextButton") then
				table.insert(out, { Inst = inst, Prop = "TextTransparency", Base = (inst :: any).TextTransparency })
			elseif inst:IsA("ViewportFrame") then
				table.insert(out, { Inst = inst, Prop = "ImageTransparency", Base = (inst :: any).ImageTransparency })
			end
		elseif inst:IsA("UIStroke") then
			table.insert(out, { Inst = inst, Prop = "Transparency", Base = inst.Transparency })
		end
		for _, c in inst:GetChildren() do
			visit(c)
		end
	end
	visit(root)
	return out
end

local function applyFade(list: { FadeEntry }, alpha: number)
	local a = math.clamp(alpha, 0, 1)
	for _, e in list do
		local v = 1 - (1 - e.Base) * a
		if (e.Inst :: any)[e.Prop] ~= v then
			(e.Inst :: any)[e.Prop] = v
		end
	end
end

-- (live playtest 2026-11-19) UiScreens binds every button with UiFx (its own UIScale, sounds, ring); gamepad A and
-- UiFx.Activate fire only the UiFx handle's Activated. The Shop draws its own looks: UiFx's scale and sounds off.
local BUTTON_FX = table.freeze({ HoverScale = 1, PressScale = 1, Sound = false, HoverSound = false, SelectionRing = false, Drips = false })

-- a button's size times s (the button pops: one UIScale per button, and UiFx owns it)
local function scaledSize(u: UDim2, s: number): UDim2
	return UDim2.new(u.X.Scale * s, u.X.Offset * s, u.Y.Scale * s, u.Y.Offset * s)
end

local function playSound(cue: string)
	if UiFx ~= nil and type(UiFx.PlaySound) == "function" then
		pcall(UiFx.PlaySound, cue)
	end
end

local function setText(label: Instance?, text: string)
	if label ~= nil and (label :: any).Text ~= text then
		(label :: any).Text = text
	end
end

local function setVisible(inst: Instance?, on: boolean)
	if inst ~= nil and inst:IsA("GuiObject") and inst.Visible ~= on then
		inst.Visible = on
	end
end

local function stroke(label: Instance?, color: Color3)
	local st = if label ~= nil then label:FindFirstChildOfClass("UIStroke") else nil
	if st ~= nil and st.Color ~= color then
		st.Color = color
	end
end

------------------------------------------------------------------------------------------------
-- construction
------------------------------------------------------------------------------------------------

function ShopNew.new(screenGui: ScreenGui, ctx: any, actions: any): any
	assert(typeof(screenGui) == "Instance" and screenGui:IsA("LayerCollector"), "ShopNew.new: a ScreenGui is needed")
	local self = setmetatable({}, Binder) :: any
	self.Gui = screenGui
	self.Preview = nil
	self.Design = ShopNew.Design
	self._ctx = if type(ctx) == "table" then ctx else {}
	self._actions = if type(actions) == "table" then actions else {}
	self._ctl = {}
	self._t = 0
	self._active = {} :: { [Val]: boolean }
	self._due = {} :: { { At: number, Fn: () -> () } }
	self._connections = {} :: { RBXScriptConnection }
	self._cardConns = {} :: { RBXScriptConnection }
	self._fx = {} :: { any } -- splats, flying gems, need texts
	self._destroyed = false
	self._shown = false
	self._introAt = nil :: number?
	self._introPlayed = false
	self._openedAt = 0
	self._view = nil :: any -- the open pack / item view
	self._pop = nil :: any -- the open gem confirm
	self._sections = {} :: { any }
	self._cards = {} :: { [string]: any }
	self._order = {} :: { any } -- every card in reading order
	self._shopView = nil :: any
	self._structure = ""
	self._scrollIndex = 1
	self._device = tostring(self._ctx.Device or "Auto")
	self._mode = "Board"
	self._layoutKey = ""
	self._gemsShown = 0
	self._gemsTarget = 0
	self._gemsHoldUntil = -1
	self._waiting = nil :: string?
	self._lastDragging = false
	self._dragEnd = nil :: number?
	self._status = { Clock = 0, Frames = 0, Time = 0, RegionAsked = false }
	self._hover = nil :: any
	self._padBound = false
	self._closing = false
	self._calls = {} :: { [string]: number }
	self._swipe = nil :: any
	self._shineT0 = 0
	self._buyShineAt = nil :: number?
	self._toast = nil :: any

	-- page / fixed / view values (the preview's K.val twins)
	self.V = {
		Page = newVal(0), PageScale = newVal(1), ScrollY = newVal(0), ScrollX = newVal(0),
		Fixed = newVal(0), GemY = newVal(-T.Open.Counter.Drop), Close = newVal(T.Open.Close.From), Status = newVal(0),
		Bracket = newVal(0), CloseHover = newVal(0), ClosePress = newVal(0), PlusHover = newVal(0), PlusPress = newVal(0),
		PlusPulse = newVal(0), GemPunch = newVal(0),
		Pack = newVal(0), PanelX = newVal(T.View.Panel.From), BannerX = newVal(T.View.Banner.From), BuyPop = newVal(0),
		BuyHover = newVal(0), BuyPress = newVal(0), BuyShake = newVal(0), Owned = newVal(0), BuyGone = newVal(0),
		Chrome = newVal(1), Dim = newVal(0), PopA = newVal(0), PopScale = newVal(T.Bought.Confirm.From), PopPress = newVal(0),
		ToastY = newVal(-T.Toast.In), ToastA = newVal(0),
	}

	self:_bindTemplate()
	self:_wireFixed()
	self:_wireInput()
	self:_relayout(true)
	self:_render()
	self:_bindController()
	self:_render()
	return self
end

-- connect a press: the UiFx handle's Activated (clicks, taps, gamepad A, UiFx.Activate) when UiFx is there
function Binder._onPress(self: any, button: GuiButton, fn: () -> ()): any
	local handle: any = nil
	if UiFx ~= nil and type(UiFx.Button) == "function" then
		local ok, result = pcall(UiFx.Button, button, BUTTON_FX)
		if ok then
			handle = result
		end
	end
	;(button :: any).SelectionImageObject = self._noRing
	if handle ~= nil and type(handle) == "table" and handle.Activated ~= nil then
		return handle.Activated:Connect(fn)
	end
	return button.Activated:Connect(fn)
end

function Binder._need(self: any, path: string): Instance
	local inst = child(self.Gui, path)
	assert(inst ~= nil, "ShopNew: the template has no " .. path)
	return inst
end

function Binder._bindTemplate(self: any)
	local gui = self.Gui
	local P = {}
	P.Screen = self:_need("Screen")
	P.Board = self:_need("Screen.Board")
	P.Fit = P.Board:FindFirstChild("Fit") or Instance.new("UIScale")
	if P.Fit.Parent == nil then
		P.Fit.Name = "Fit"
		P.Fit.Parent = P.Board
	end
	P.Page = self:_need("Screen.Board.Page")
	P.Content = self:_need("Screen.Board.Page.Content")
	P.Bracket = self:_need("Screen.Board.Page.Bracket")
	P.BracketArt = self:_need("Screen.Board.Page.Bracket.Art")
	P.Detail = self:_need("Screen.Board.Detail")
	P.Panel = self:_need("Screen.Board.Detail.Panel")
	P.PanelTitle = self:_need("Screen.Board.Detail.Panel.Title")
	P.Divider = self:_need("Screen.Board.Detail.Panel.Divider")
	P.Rows = self:_need("Screen.Board.Detail.Panel.Rows")
	P.Banner = self:_need("Screen.Board.Detail.Banner")
	P.BannerTitle = self:_need("Screen.Board.Detail.Banner.Title")
	P.Price = self:_need("Screen.Board.Detail.Banner.Price")
	P.PriceRobux = self:_need("Screen.Board.Detail.Banner.Price.Robux")
	P.PriceGem = self:_need("Screen.Board.Detail.Banner.Price.Gem")
	P.PriceAmount = self:_need("Screen.Board.Detail.Banner.Price.Amount")
	P.Buy = self:_need("Screen.Board.Detail.Banner.BuyBtn")
	P.BuyShine = self:_need("Screen.Board.Detail.Banner.BuyBtn.Shine")
	P.BuyLabel = self:_need("Screen.Board.Detail.Banner.BuyBtn.Label")
	P.Owned = self:_need("Screen.Board.Detail.Banner.Owned")
	P.SoldOut = self:_need("Screen.Board.Detail.Banner.SoldOut")
	P.Fixed = self:_need("Screen.Board.Fixed")
	P.Gems = self:_need("Screen.Board.Fixed.Gems")
	P.GemsIcon = self:_need("Screen.Board.Fixed.Gems.Icon")
	P.GemsAmount = self:_need("Screen.Board.Fixed.Gems.Amount")
	P.Plus = self:_need("Screen.Board.Fixed.Gems.PlusBtn")
	P.Back = self:_need("Screen.Board.Fixed.BackBtn")
	P.Status = self:_need("Screen.Board.Fixed.Status")
	P.Glyphs = self:_need("Screen.Board.Fixed.Glyphs")
	P.Pop = self:_need("Screen.Board.Pop")
	P.Dim = self:_need("Screen.Board.Pop.Dim")
	P.Confirm = self:_need("Screen.Board.Pop.GemConfirm")
	P.ConfirmTitle = self:_need("Screen.Board.Pop.GemConfirm.Title")
	P.ConfirmAmount = self:_need("Screen.Board.Pop.GemConfirm.Amount")
	P.ConfirmBuy = self:_need("Screen.Board.Pop.GemConfirm.BuyBtn")
	P.ConfirmCancel = self:_need("Screen.Board.Pop.GemConfirm.CancelBtn")
	P.Toast = self:_need("Screen.Board.Pop.Toast")
	P.ToastLabel = self:_need("Screen.Board.Pop.Toast.Label")
	P.Fx = self:_need("Screen.Board.Fx")
	P.Templates = self:_need("Screen.Templates")
	P.TSection = self:_need("Screen.Templates.Section")
	P.TCard = self:_need("Screen.Templates.Card")
	P.TPack = self:_need("Screen.Templates.PackCard")
	P.TRow = self:_need("Screen.Templates.Row")
	P.TGlyph = P.Templates:FindFirstChild("Glyph")
	P.TSplat = P.Templates:FindFirstChild("Splat")
	P.TNeed = P.Templates:FindFirstChild("Need")
	P.TFly = P.Templates:FindFirstChild("FlyGem")
	P.Assets = gui:FindFirstChild("Assets")
	self.P = P

	-- the parts' authored places (relayout and the touch bumps move them from here)
	self._rest = {}
	for _, name in { "Gems", "Back", "Status", "Panel", "Banner", "Confirm", "Toast", "Bracket" } do
		local inst = P[name] :: GuiObject
		self._rest[name] = { Position = inst.Position, Size = inst.Size }
	end
	-- scale handles for the groups (touch bumps, the phone's x0.62 corner parts, M15 hover pops)
	local function uiScale(parent: Instance, name: string): UIScale
		local s = parent:FindFirstChild(name)
		if s == nil or not s:IsA("UIScale") then
			s = Instance.new("UIScale")
			s.Name = name
			s.Parent = parent
		end
		return s :: UIScale
	end
	P.GemsScale = uiScale(P.Gems, "Pose")
	P.PanelScale = uiScale(P.Panel, "Pose")
	P.BannerScale = uiScale(P.Banner, "Pose")
	P.ConfirmScale = uiScale(P.Confirm, "Pose")
	-- buttons pop by their Size (UiFx's UIScale is the one a button can have)
	self._backBase = P.Back.Size
	self._plusBase = P.Plus.Size
	self._buyBase = P.Buy.Size
	self._confirmBuyBase = P.ConfirmBuy.Size
	P.GemsAmountScale = uiScale(P.GemsAmount, "Pose")
	P.PageScale = uiScale(P.Page, "Pose")
	-- the fixed parts fade together (counter, X, status), the views by group
	self._fadeFixed = collectFade(P.Fixed, { [P.Glyphs] = true })
	self._fadePanel = collectFade(P.Panel, { [P.Rows] = true })
	self._fadeBanner = collectFade(P.Banner, { [P.Owned] = true, [P.SoldOut] = true, [P.BuyShine] = true })
	self._fadeConfirm = collectFade(P.Confirm)
	self._fadeToast = collectFade(P.Toast)
	-- Roblox's selection ring is replaced by the frame's own look (M2): an empty selection image
	local ring = gui:FindFirstChild("ShopNewNoRing")
	if ring == nil then
		ring = Instance.new("Frame")
		ring.Name = "ShopNewNoRing"
		ring.BackgroundTransparency = 1
		ring.Archivable = false
		ring.Parent = gui
	end
	self._noRing = ring
	if CardShine ~= nil then
		pcall(CardShine.attach, P.BuyShine)
	end
	P.Templates.Visible = false
	P.Dim.Visible = false
	P.Confirm.Visible = false
	P.Toast.Visible = false
end

-- the picture ids the template carries (Assets: Faces_<Tier>, RowShapes_<i>, Piles_<Gem1>, Items_<NeonArcade>, Gem, Robux)
function Binder._asset(self: any, key: string): string?
	local assets = self.P.Assets
	local v = if assets ~= nil then assets:GetAttribute(key) else nil
	return if type(v) == "string" then v else nil
end

------------------------------------------------------------------------------------------------
-- the controller (ShopController:Bind -> its actions; every call pcall'd)
------------------------------------------------------------------------------------------------

function Binder._bindController(self: any)
	if self._ctlBound or self._destroyed then
		return
	end
	local controller = self._ctx.ShopController
	if controller == false then
		return
	end
	if controller == nil then
		controller = tryRequire(Controllers:FindFirstChild("ShopController"))
	end
	if type(controller) ~= "table" or type(controller.Bind) ~= "function" then
		return
	end
	self._ctlBound = true
	local ok, result = pcall(controller.Bind, controller, self)
	if not ok then
		warn("[ShopNew] ShopController:Bind failed: " .. tostring(result))
	elseif type(result) == "table" then
		self:SetActions(result)
	end
end

function Binder.SetActions(self: any, actions: any)
	if type(actions) ~= "table" then
		return
	end
	for _, name in ACTION_NAMES do
		if type(actions[name]) == "function" then
			self._ctl[name] = actions[name]
		end
	end
end

function Binder._ctlCall(self: any, name: string, ...: any): (boolean, any)
	local fn = self._ctl[name]
	if fn == nil then
		return false, nil
	end
	self._calls[name] = (self._calls[name] or 0) + 1
	local ok, result = pcall(fn, ...)
	if not ok then
		warn("[ShopNew] " .. name .. " failed: " .. tostring(result))
		return false, nil
	end
	return true, result
end

------------------------------------------------------------------------------------------------
-- the clock: values and due calls
------------------------------------------------------------------------------------------------

function Binder._to(self: any, x: Val, to: number, time: number, style: string?, delay: number?, keep: boolean?)
	if not keep then
		table.clear(x.Segs)
	end
	table.insert(x.Segs, { T0 = self._t + (delay or 0), D = math.max(0, time), To = to, From = nil, E = easeOf(style) })
	self._active[x] = true
end

function Binder._set(self: any, x: Val, v: number)
	table.clear(x.Segs)
	x.V = v
	self._active[x] = nil
end

function Binder._stepVals(self: any)
	local t = self._t
	for x in self._active do
		local segs = x.Segs
		while #segs > 0 do
			local s = segs[1]
			if t < s.T0 then
				break
			end
			if s.From == nil then
				s.From = x.V
			end
			local u = if s.D <= 0 then 1 else math.clamp((t - s.T0) / s.D, 0, 1)
			x.V = (s.From :: number) + (s.To - (s.From :: number)) * s.E(u)
			if u >= 1 then
				x.V = s.To
				table.remove(segs, 1)
			else
				break
			end
		end
		if #segs == 0 then
			self._active[x] = nil
		end
	end
end

function Binder._at(self: any, when: number, fn: () -> ())
	table.insert(self._due, { At = when, Fn = fn })
end

function Binder._after(self: any, delay: number, fn: () -> ())
	self:_at(self._t + delay, fn)
end

function Binder._runDue(self: any)
	local due = self._due
	if #due == 0 then
		return
	end
	local now = self._t
	local ready = {}
	local keep = {}
	for _, d in due do
		if d.At <= now then
			table.insert(ready, d)
		else
			table.insert(keep, d)
		end
	end
	if #ready == 0 then
		return
	end
	self._due = keep
	table.sort(ready, function(a, b)
		return a.At < b.At
	end)
	for _, d in ready do
		local ok, problem = pcall(d.Fn)
		if not ok then
			warn("[ShopNew] a timed step failed: " .. tostring(problem))
		end
	end
end

------------------------------------------------------------------------------------------------
-- devices and layout (PLAN §6: board 16:9 fit, console x0.92 title-safe, tablet lift + bumps, phone row)
------------------------------------------------------------------------------------------------

-- (2026-11-20, lobby UI scale pass) Roblox's own top-bar buttons in this gui's px: (their right edge, the band's height),
-- or nil. They take the band above GuiService.TopbarInset.Max.Y left of TopbarInset.Min.X (208 x 58 measured on PC).
-- The gui attribute TopbarBand (a Vector2, same meaning) stands in for them in specs / previews (Edit has no top bar).
function Binder._topBand(self: any): Vector2?
	local o = self.Gui:GetAttribute("TopbarBand")
	if typeof(o) == "Vector2" then
		return if o.Y > 0 then o else nil
	end
	local ok, inset = pcall(function(): Rect
		return GuiService.TopbarInset
	end)
	if not ok or inset.Max.Y <= 0 then
		return nil
	end
	return Vector2.new(inset.Min.X - self.Gui.AbsolutePosition.X, inset.Max.Y)
end

function Binder._viewport(self: any): Vector2
	local s = self.Gui.AbsoluteSize
	if s.X > 1 and s.Y > 1 then
		return s
	end
	local camera = Workspace.CurrentCamera
	return if camera ~= nil then camera.ViewportSize else Vector2.new(1920, 1080)
end

function Binder._detectMode(self: any): string
	local device = self._device
	local size = self:_viewport()
	if device == "Phone" then
		return "Phone"
	elseif device == "Tablet" then
		return "Tablet"
	elseif device == "Gamepad" then
		return "Console"
	elseif device == "MouseKeyboard" then
		return "Board"
	end
	local touch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	if device == "Touch" or touch then
		return if size.Y < L.PhoneHeight then "Phone" else "Tablet"
	end
	local last = UserInputService:GetLastInputType()
	if string.find(last.Name, "Gamepad") ~= nil or GuiService:IsTenFootInterface() then
		return "Console"
	end
	return "Board"
end

function Binder._relayout(self: any, force: boolean?)
	local P = self.P
	local size = self:_viewport()
	local mode = self:_detectMode()
	local key = mode .. ":" .. math.floor(size.X) .. "x" .. math.floor(size.Y)
	if not force and key == self._layoutKey then
		return
	end
	self._layoutKey = key
	local modeChanged = mode ~= self._mode
	self._mode = mode
	local fit = math.min(size.X / 1920, size.Y / 1080)
	local board = Vector2.new(1920, 1080)
	self._lift = 0
	if mode == "Console" then
		fit *= L.ConsoleScale
	elseif mode == "Tablet" then
		self._lift = math.max(0, (size.Y / fit - 1080) / 2)
	elseif mode == "Phone" then
		fit = size.Y / L.PhoneCanvas.Y
		board = Vector2.new(size.X / fit, L.PhoneCanvas.Y)
	end
	self._fit = fit
	self._board = board
	P.Board.Size = UDim2.fromOffset(board.X, board.Y)
	P.Fit.Scale = fit
	-- every layer is a full-board frame (Scale 1, 1): the board's new size carries them
	for _, name in { "Gems", "Back", "Status", "Panel", "Banner", "Confirm", "Toast", "Bracket" } do
		local rest = self._rest[name]
		local inst = P[name] :: GuiObject
		inst.Position = rest.Position
		inst.Size = rest.Size
	end
	P.GemsScale.Scale = 1
	P.PanelScale.Scale = 1
	P.BannerScale.Scale = 1
	P.ConfirmScale.Scale = 1
	if mode == "Phone" then
		-- the phone canvas is board.X wide: the corner parts at x0.62, the panel / banner at the screen edges (D15)
		local ph = L.Phone
		local gs = ph.Gems[3]
		P.Gems.Size = UDim2.fromOffset(282.1, 77.49)
		P.Gems.Position = UDim2.fromOffset(board.X / 2, ph.Gems[2] + 77.49 * gs / 2)
		P.GemsScale.Scale = gs
		local cs = ph.Close[3]
		self._backBase = UDim2.fromOffset(107.21, 99.87)
		P.Back.Position = UDim2.fromOffset(board.X - (1097 - ph.Close[1]) - 107.21 * cs / 2, ph.Close[2] + 99.87 * cs / 2)
		self._backPhoneScale = cs
		-- the panel: left edge at 14, vertically centred, x0.9
		local s = ph.Panel
		self._panelPhone = { Scale = s }
		-- the banner: its board point (1504, 371) at (right edge - 386 s, centred), x0.95
		local bs = ph.Banner
		local bx = board.X - ph.Edge - 386 * bs
		local by = board.Y / 2 - 338 * bs / 2
		local q = Vector2.new(bx, by) - (Vector2.new(1504, 371) - Vector2.new(960, 540)) * bs
		P.Banner.Size = UDim2.fromOffset(1920, 1080)
		P.Banner.Position = UDim2.fromOffset(q.X, q.Y)
		P.BannerScale.Scale = bs
		self._bannerBase = q
		P.Confirm.Position = UDim2.fromOffset(board.X / 2, board.Y / 2)
		P.Confirm.Size = UDim2.fromOffset(540, 400)
		P.ConfirmScale.Scale = 0.62
		P.Toast.Position = UDim2.fromOffset(board.X / 2, 52 + 22)
		P.Toast.Size = UDim2.fromOffset(420, 44)
	else
		self._backPhoneScale = 1
		self._backBase = self._rest.Back.Size
		self._panelPhone = nil
		self._bannerBase = nil
		if mode == "Tablet" then
			-- PLAN §6: the list x1.25, the banner x1.2 (rows 45 pt, PURCHASE 44 pt); the banner scales about (1890, 540)
			P.PanelScale.Scale = L.Tablet.Panel
			local bs = L.Tablet.Banner
			P.BannerScale.Scale = bs
			local q = Vector2.new(L.BannerRight, L.BannerMid) - (Vector2.new(L.BannerRight, L.BannerMid) - Vector2.new(960, 540)) * bs
			P.Banner.Size = UDim2.fromOffset(1920, 1080)
			P.Banner.Position = UDim2.fromOffset(q.X, q.Y)
			self._bannerBase = q
		end
	end
	setVisible(P.Status, mode ~= "Phone")
	setVisible(P.Bracket, mode ~= "Phone")
	if modeChanged or force then
		self:_layoutPage()
		self:_glyphs()
	end
end

------------------------------------------------------------------------------------------------
-- the page: sections and cards (SetShop)
------------------------------------------------------------------------------------------------

-- the place of each card of a section (board px inside the section) and the section's height
function ShopNew.sectionLayout(cards: { any }): ({ { X: number, Y: number, Wide: boolean } }, number)
	local out = {}
	local hasWide = cards[1] ~= nil and cards[1].Wide == true
	local first = 1
	local baseY = L.FirstRowY
	if hasWide then
		out[1] = { X = L.WideAt.X, Y = L.WideAt.Y, Wide = true }
		if cards[2] ~= nil then
			out[2] = { X = L.BesideWide.X, Y = L.BesideWide.Y, Wide = false }
		end
		first = 3
		baseY = L.RowY
	end
	local n = math.max(0, #cards - (first - 1))
	for j = 0, n - 1 do
		local r, c = j // 5, j % 5
		out[first + j] = { X = L.RowXs[c + 1], Y = baseY + r * L.ExtraRow, Wide = false }
	end
	local rows = math.max(1, math.ceil(n / 5))
	local h = (if hasWide then L.WideSectionH else L.SectionH) + (rows - 1) * L.ExtraRow
	return out, h
end

local function structureOf(view: any): string
	local parts = {}
	for _, sec in (if type(view) == "table" then view.Sections else nil) or {} do
		local keys = {}
		for _, card in sec.Cards or {} do
			table.insert(keys, tostring(card.Key) .. "/" .. tostring(card.Kind) .. "/" .. tostring(card.Id))
		end
		table.insert(parts, tostring(sec.Id) .. "{" .. table.concat(keys, ",") .. "}")
	end
	return table.concat(parts, "|")
end

function Binder._clearPage(self: any)
	for _, c in self._cardConns do
		c:Disconnect()
	end
	table.clear(self._cardConns)
	for _, sec in self._sections do
		sec.Frame:Destroy()
	end
	table.clear(self._sections)
	table.clear(self._cards)
	table.clear(self._order)
end

function Binder.SetShop(self: any, view: any)
	if type(view) ~= "table" or type(view.Sections) ~= "table" then
		return
	end
	self._shopView = view
	local structure = structureOf(view)
	if structure ~= self._structure then
		self._structure = structure
		self:_buildPage(view)
	end
	-- the same structure: every card takes the NEW view's data (price states, stock, owned)
	for i, sec in self._sections do
		local fresh = view.Sections[i]
		if fresh ~= nil and fresh.Id == sec.Id then
			sec.Data = fresh
		end
		for j, card in sec.Cards do
			local data = sec.Data.Cards[j]
			if data ~= nil then
				self:_fillCard(card, data)
			end
		end
	end
	-- the open view follows its card's new data (price state, stock, owned)
	local v = self._view
	if v ~= nil then
		local card = self._cards[v.Key]
		if card ~= nil then
			v.Data = card.Data
			self:_fillBanner(v)
		end
	end
	if type(view.Gems) == "number" then
		self:SetCounters(view.Coins, view.Gems)
	end
end

function Binder._buildPage(self: any, view: any)
	local P = self.P
	self:_clearPage()
	local y0 = 0
	for si, sv in view.Sections do
		local frame = P.TSection:Clone() :: Frame
		frame.Name = "Section_" .. tostring(sv.Id)
		local places, h = ShopNew.sectionLayout(sv.Cards or {})
		-- the template section is 1920 x 900: its parts become design px so any height keeps them in place
		local tmplSize = designSize(P.TSection)
		for _, part in frame:GetChildren() do
			if part:IsA("GuiObject") then
				local c = centreOf(part, tmplSize)
				placeOffset(part, c.X, c.Y)
			end
		end
		local cardsFrame = frame:FindFirstChild("Cards") :: Frame
		cardsFrame.Size = UDim2.fromOffset(1920, h)
		cardsFrame.Position = UDim2.fromOffset(960, h / 2)
		placeOffset(frame, 960, y0 + h / 2, Vector2.new(1920, h))
		local title = frame:FindFirstChild("Title")
		local shadow = frame:FindFirstChild("Shadow")
		setText(title, tostring(sv.Title or sv.Id))
		setText(shadow, tostring(sv.Title or sv.Id))
		local sec = {
			Id = sv.Id, Index = si, Frame = frame, Title = title, Shadow = shadow, Cards = {}, Data = sv, Y0 = y0, H = h,
			TitleA = newVal(0), TitleX = newVal(-T.Open.Title.Slide), Shown = false, TitlePunch = newVal(0),
			Fade = collectFade(frame, { [cardsFrame] = true }),
		}
		for i, data in sv.Cards or {} do
			local place = places[i]
			if place ~= nil then
				local card = self:_makeCard(sec, cardsFrame, data, place)
				table.insert(sec.Cards, card)
				self._cards[card.Key] = card
				table.insert(self._order, card)
			end
		end
		frame.Parent = P.Content
		table.insert(self._sections, sec)
		y0 += h
	end
	self._pageH = y0
	self:_layoutPage()
	self:_linkPad()
	-- an open page shows its cards at once (a rebuild while shown: no entrance)
	if self._shown and self._introPlayed and self._view == nil then
		for _, sec in self._sections do
			self:_set(sec.TitleA, 1)
			self:_set(sec.TitleX, 0)
			sec.Shown = true
			for _, card in sec.Cards do
				self:_set(card.Drop, 1)
				self:_set(card.Out, 0)
			end
		end
	end
end

function Binder._makeCard(self: any, sec: any, parent: Instance, data: any, place: any): any
	local P = self.P
	local wide = place.Wide == true
	local btn = (if wide then P.TPack else P.TCard):Clone() :: ImageButton
	btn.Name = "Card_" .. tostring(data.Key)
	local size = if wide then L.Wide else L.Face
	placeOffset(btn, place.X, place.Y, size)
	local pose = btn:FindFirstChild("Pose") :: Frame
	local card = {
		Key = tostring(data.Key), Kind = data.Kind, Data = data, Wide = wide, Section = sec, Btn = btn, Pose = pose,
		Scale = pose:FindFirstChild("Scale") :: UIScale, Frame = pose:FindFirstChild("Frame"), Face = pose:FindFirstChild("Face"),
		Art = pose:FindFirstChild("Art"), Shine = pose:FindFirstChild("Shine"), Item = pose:FindFirstChild("Item"),
		Items = pose:FindFirstChild("Items"), Price = pose:FindFirstChild("Price"), Name = pose:FindFirstChild("Name"),
		TitleLabel = pose:FindFirstChild("Title"), Stock = pose:FindFirstChild("Stock"), Tag = pose:FindFirstChild("Tag"),
		SoldOut = pose:FindFirstChild("SoldOut"), X = place.X, Y = place.Y, PhoneX = place.X, PhoneY = place.Y,
		Hover = newVal(0), FrameA = newVal(0), Press = newVal(0), Drop = newVal(0), Out = newVal(0), StockPunch = newVal(0),
		ItemKey = "", Index = #self._order + 1,
	}
	if card.Shine ~= nil and CardShine ~= nil then
		pcall(CardShine.attach, card.Shine)
	end
	local skip = { [card.Frame] = true }
	if card.Shine ~= nil then
		skip[card.Shine] = true
	end
	card.Fade = collectFade(pose, skip)
	card.Base = card.Fade
	btn.Parent = parent
	-- input: hover (mouse), press, activate; a touch that travelled is a swipe, not a tap
	table.insert(self._cardConns, btn.MouseEnter:Connect(function()
		if not self:_touch() then
			self:_hoverCard(card, true)
		end
	end))
	table.insert(self._cardConns, btn.MouseLeave:Connect(function()
		self:_hoverCard(card, false)
	end))
	table.insert(self._cardConns, self:_onPress(btn, function()
		self:_activateCard(card)
	end))
	return card
end

function Binder._tierColor(_self: any, rarity: any): Color3
	return (C.Tiers :: any)[tostring(rarity)] or C.Tiers.Common
end

-- a card's look from its CardView (CONTRACT §5; ShopView.buildNew): rarity face, name, price row, render, stock
function Binder._fillCard(self: any, card: any, data: any)
	card.Data = data
	local price = data.Price or {}
	local tier = self:_tierColor(data.Rarity)
	local owned = price.State == "Owned"
	local soldOut = data.Stock ~= nil and type(data.Stock.Left) == "number" and data.Stock.Left <= 0 and not owned
	if card.Wide then
		setText(card.TitleLabel, tostring(data.Name or ""))
		if card.Stock ~= nil then
			local stock = data.Stock
			local text = if stock ~= nil and type(stock.Total) == "number"
				then string.format("%d/%d", math.max(0, math.floor(stock.Left or 0)), math.floor(stock.Total)) -- the frame: "327/1000"
				else ""
			if card.StockText ~= nil and card.StockText ~= text and text ~= "" and card.StockText ~= "" then
				-- M16: the count ticks with a x1.15 punch
				self:_set(card.StockPunch, 1)
				self:_to(card.StockPunch, 0, T.Stock.Time, "outQuad")
			end
			card.StockText = text
			setText(card.Stock, text)
			setVisible(card.Stock, text ~= "")
		end
		local priceLabel = card.Price
		setText(priceLabel, if owned then "OWNED" else tostring(price.Text or ""))
		setVisible(card.Tag, not soldOut and not owned and price.State ~= "Soon")
		setVisible(priceLabel, not soldOut and price.State ~= "Soon")
		setVisible(card.SoldOut, soldOut)
		-- the bundle's item renders, spread across the card's items area
		local items = data.Items or {}
		local key = ""
		for _, it in items do
			key ..= tostring(it.ItemId) .. ":" .. tostring(it.SkinId) .. ";"
		end
		if key ~= card.ItemKey and card.Items ~= nil then
			card.ItemKey = key
			self:_renderBundleItems(card, items)
		end
	else
		local face = self:_asset("Faces_" .. tostring(data.Rarity or "Common")) or self:_asset("Faces_Common")
		if card.Face ~= nil and face ~= nil and (card.Face :: any).Image ~= face then
			(card.Face :: any).Image = face
		end
		setText(card.Name, tostring(data.Name or ""))
		stroke(card.Name, tier)
		local amount = if card.Price ~= nil then card.Price:FindFirstChild("Amount") else nil
		local icon = if card.Price ~= nil then card.Price:FindFirstChild("Icon") else nil
		setText(amount, tostring(price.Text or ""))
		stroke(amount, tier)
		if icon ~= nil then
			local robux = price.Currency == "Robux"
			local img = if robux then self:_asset("Robux") else self:_asset("Gem")
			if img ~= nil and (icon :: any).Image ~= img then
				(icon :: any).Image = img
			end
		end
		self:_layoutPriceRow(card, price)
		setVisible(card.Price, not owned and price.State ~= "Soon")
		if card.Tag ~= nil then
			setText(card.Tag, if owned then "OWNED" elseif price.State == "Soon" then "SOON" else "")
			stroke(card.Tag, tier)
			setVisible(card.Tag, owned or price.State == "Soon")
		end
		local itemKey = tostring(data.Kind) .. ":" .. tostring(data.Item and (data.Item.SkinId or data.Item.Pile or data.Item.Image or data.Item.Template))
		if itemKey ~= card.ItemKey then
			card.ItemKey = itemKey
			self:_renderCardItem(card, data)
		end
		card.Legendary = data.Rarity == "Legendary" and Motion.switch(self.Gui, "LegendaryShine") ~= false
	end
end

-- the price row [amount][icon] centred on the card (the frame: 17.3 px text, gem 24.5 px)
function Binder._layoutPriceRow(_self: any, card: any, price: any)
	local row = card.Price
	if row == nil then
		return
	end
	local amount = row:FindFirstChild("Amount") :: TextLabel?
	local icon = row:FindFirstChild("Icon") :: ImageLabel?
	if amount == nil or icon == nil then
		return
	end
	local text = tostring(price.Text or "")
	local w = math.max(10, #text * 17.3 * 0.62)
	local robux = price.Currency == "Robux"
	local iw, ih = (if robux then 17 else 24.5), (if robux then 22 else 24.5)
	local gap = if robux then 4 else 0
	local total = w + gap + iw
	-- the row frame is 140 x 22 design px; its parts in Offset from its centre
	amount.AnchorPoint = Vector2.new(0.5, 0.5)
	amount.Size = UDim2.fromOffset(w + 6, 22)
	amount.Position = UDim2.new(0.5, -total / 2 + w / 2, 0.5, 0)
	amount.TextXAlignment = Enum.TextXAlignment.Center
	icon.Size = UDim2.fromOffset(iw, ih)
	icon.Position = UDim2.new(0.5, -total / 2 + w + gap + iw / 2, 0.5, if robux then 0 else -1)
end

function Binder._clearSlot(_self: any, slot: Instance)
	for _, c in slot:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

function Binder._picture(self: any, slot: Frame, image: string?)
	self:_clearSlot(slot)
	if image == nil then
		return
	end
	local pic = Instance.new("ImageLabel")
	pic.Name = "Picture"
	pic.BackgroundTransparency = 1
	pic.AnchorPoint = Vector2.new(0.5, 0.5)
	pic.Position = UDim2.fromScale(0.5, 0.5)
	pic.Size = UDim2.fromScale(1, 1)
	pic.ScaleType = Enum.ScaleType.Fit
	pic.Image = image
	pic.Parent = slot
end

function Binder._weapon(self: any, slot: Frame, itemId: string?, skinId: string?)
	self:_clearSlot(slot)
	if WeaponModels == nil or itemId == nil then
		return
	end
	local ok, problem = pcall(WeaponModels.icon, slot, itemId, skinId)
	if not ok then
		warn("[ShopNew] a render failed (" .. tostring(itemId) .. "): " .. tostring(problem))
	end
end

-- the render slot of a card: a live render of the skin's gun, or the crate / pile picture (PLAN §3)
function Binder._renderCardItem(self: any, card: any, data: any)
	local slot = card.Item :: Frame?
	if slot == nil then
		return
	end
	local item = data.Item or {}
	local spec = L.SkinSlot
	if data.Kind == "Offer" then
		spec = if item.Template == "QuestReroll" then L.RerollSlot else L.CrateSlot
	elseif data.Kind == "GemPack" or data.Kind == "CoinPack" then
		local pile = tonumber(string.match(tostring(item.Pile or ""), "(%d+)$")) or 1
		local s = L.PileSlots[math.clamp(pile, 1, #L.PileSlots)]
		spec = { s[1], s[2], L.PileY }
	end
	slot.Size = UDim2.fromScale(spec[1] / L.Face.X, spec[2] / L.Face.Y)
	slot.Position = UDim2.fromScale(0.5, 0.5 + spec[3] / L.Face.Y)
	if item.WeaponId ~= nil then
		self:_weapon(slot, item.WeaponId, item.SkinId)
	elseif item.Pile ~= nil then
		self:_picture(slot, self:_asset("Piles_" .. tostring(item.Pile)))
	else
		self:_picture(slot, item.Image or (if item.Template ~= nil then self:_asset("Items_" .. tostring(item.Template)) else nil))
	end
	self:_refade(card)
end

function Binder._renderBundleItems(self: any, card: any, items: { any })
	local area = card.Items :: Frame
	self:_clearSlot(area)
	local n = #items
	if n == 0 then
		return
	end
	-- the frame: the Koi AK 270 x 136 at the left, the Koi Pistol 150 x 134 right of it; any count spreads the same way
	local areaSize = designSize(area)
	local w = areaSize.X / n
	for i, it in items do
		local slot = Instance.new("Frame")
		slot.Name = "Item" .. i
		slot.BackgroundTransparency = 1
		slot.AnchorPoint = Vector2.new(0.5, 0.5)
		slot.Size = UDim2.fromScale(0.94 / n, 0.84)
		slot.Position = UDim2.fromScale((i - 0.5) / n, 0.5)
		slot.Parent = area
		self:_weapon(slot, it.ItemId, it.SkinId)
		local _ = w
	end
	self:_refade(card)
end

-- renders created after the clone join its fade list (their authored transparency is 0)
function Binder._refade(_self: any, card: any)
	local list = {}
	for _, e in card.Base do
		if e.Inst.Parent ~= nil then
			table.insert(list, e)
		end
	end
	local host = card.Item or card.Items
	if host ~= nil then
		for _, d in host:GetDescendants() do
			if d:IsA("ViewportFrame") or d:IsA("ImageLabel") then
				table.insert(list, { Inst = d, Prop = "ImageTransparency", Base = 0 })
			end
		end
	end
	card.Fade = list
end

function Binder._layoutPage(self: any)
	local mode = self._mode
	if mode == "Phone" then
		-- D15: one sideways row of every card at its full size; each section's title above its first card
		local ph = L.Phone
		local x = ph.Left
		for _, sec in self._sections do
			sec.PhoneX0 = x
			for _, card in sec.Cards do
				local w = if card.Wide then L.Wide.X else L.Face.X
				local h = if card.Wide then L.Wide.Y else L.Face.Y
				card.PhoneX = x + w / 2
				card.PhoneY = ph.Top + (if card.Wide then h / 2 + 22 else 92 + h / 2)
				x += w + ph.Gap
			end
			x += ph.Gap
		end
		self._rowWidth = x
	end
	for _, sec in self._sections do
		for _, card in sec.Cards do
			card.Btn.Parent = if mode == "Phone" then self.P.Content else sec.Frame:FindFirstChild("Cards")
		end
		-- the phone shows one title (top left, the section in view) instead of one per section
		setVisible(sec.Title, mode ~= "Phone")
		setVisible(sec.Shadow, mode ~= "Phone")
	end
	local title = self._phoneTitle
	if mode == "Phone" then
		if title == nil then
			local source = self.P.TSection:FindFirstChild("Title")
			if source ~= nil then
				title = source:Clone()
				title.Name = "PhoneTitle"
				title:SetAttribute("BaseTextSize", L.Phone.Title[3])
				title.TextSize = L.Phone.Title[3]
				local st = title:FindFirstChildOfClass("UIStroke")
				if st ~= nil then
					st.Thickness = 2
				end
				title.Parent = self.P.Page
				self._phoneTitle = title
			end
		end
		if title ~= nil then
			local w = 900
			title.Visible = true
			title.Size = UDim2.fromOffset(w, L.Phone.Title[3] * 1.25)
			-- (2026-11-20, lobby UI scale pass) the title sat under Roblox's top-bar buttons: when they cover its left
			-- end it starts 4 px below their band, never lower than the first card allows
			local ty = L.Phone.Title[2]
			local band = self:_topBand()
			if band ~= nil and band.X > L.Phone.Title[1] * self._fit then
				local lowest = L.Phone.Top + 22 - 2 - L.Phone.Title[3] * 1.25 / 2 - L.Phone.Title[3] / 2
				ty = math.clamp((band.Y + 4) / self._fit, ty, math.max(ty, lowest))
			end
			title.Position = UDim2.fromOffset(L.Phone.Title[1] + w / 2, ty + L.Phone.Title[3] / 2)
			self._phoneTitleFade = collectFade(title)
		end
	elseif title ~= nil then
		title.Visible = false
	end
end

-- the phone's title: the section whose cards are in view
function Binder._stepPhoneTitle(self: any)
	local title = self._phoneTitle
	if title == nil or self._mode ~= "Phone" then
		return
	end
	local x = self.V.ScrollX.V + 200
	local current = self._sections[1]
	for _, sec in self._sections do
		if (sec.PhoneX0 or 0) <= x then
			current = sec
		end
	end
	if current ~= nil then
		setText(title, tostring(current.Data.Title or current.Id))
		self._scrollIndex = current.Index
	end
	local a = if current ~= nil then current.TitleA.V * self.V.Page.V else 0
	if self._phoneTitleFade ~= nil then
		applyFade(self._phoneTitleFade, a)
	end
end

------------------------------------------------------------------------------------------------
-- hover, press, click (M2, M3, D8)
------------------------------------------------------------------------------------------------

function Binder._touch(self: any): boolean
	return self._mode == "Phone" or self._mode == "Tablet"
end

function Binder._interactive(self: any): boolean
	return self._shown and not self._closing and self._pop == nil and self.Gui.Enabled
end

function Binder._hoverCard(self: any, card: any, on: boolean)
	if on and (not self:_interactive() or self._view ~= nil) then
		return
	end
	if on and self._hover ~= nil and self._hover ~= card then
		self:_hoverCard(self._hover, false)
	end
	if on then
		if self._hover ~= card then
			playSound("UiHover")
		end
		self._hover = card
	elseif self._hover == card then
		self._hover = nil
	end
	self:_to(card.Hover, if on then 1 else 0, if on then T.Hover.In else T.Hover.Out, T.Hover.Style)
	self:_to(card.FrameA, if on then 1 else 0, if on then T.Hover.FrameIn else T.Hover.FrameOut, T.Hover.Style)
end

function Binder._guardTap(self: any): boolean
	local swipe = self._swipe
	return swipe ~= nil and swipe.Moved == true and self._t - (swipe.EndAt or self._t) < 0.25
end

function Binder._activateCard(self: any, card: any)
	if not self:_interactive() or self._view ~= nil or self:_guardTap() then
		return
	end
	if self._introAt == nil or self._t < (self._introAt :: number) + 0.15 then
		return -- the page is still dropping in
	end
	playSound("UiClick")
	self:_set(card.Press, 0)
	self:_to(card.Press, 1, T.Press.Time, "linear")
	local kind = card.Data.Kind
	if kind == "Bundle" or kind == "Skin" then
		self:_after(0.04, function()
			self:_openView(card, if kind == "Bundle" then "Pack" else "Item")
		end)
	else
		-- crates, rerolls and packs: buy at once (gems: the confirm; Robux: Roblox's prompt)
		self:_ctlCall("OnBuy", card.Key)
	end
end

------------------------------------------------------------------------------------------------
-- the pack / item view (M5-M12, M17; D5, D8, D9, D13, D22, D24, D25)
------------------------------------------------------------------------------------------------

function Binder._showcaseDeps(self: any): any
	local o = self._ctx.Showcase
	local deps = if type(o) == "table" then table.clone(o) else {}
	deps.Board = function(): (Vector2, number)
		return self:_itemMapping()
	end
	deps.Viewport = function(): Vector2
		return self:_viewport()
	end
	return deps
end

-- board px -> screen px for the 3-D item (the phone puts it at its own spot, PLAN §6)
function Binder._itemMapping(self: any): (Vector2, number)
	local size = self:_viewport()
	local fit = self._fit or 1
	local board = self._board or Vector2.new(1920, 1080)
	-- the screen's safe area (DeviceSafeInsets) starts at the gui's AbsolutePosition: the camera's rays count from the
	-- window's corner (IgnoreGuiInset = true: no top-bar offset)
	local inset = GuiService:GetGuiInset() -- (live playtest) GUI y is the viewport's minus this; IgnoreGuiInset guis start at -58
	local origin = self.Gui.AbsolutePosition + inset
	if self._mode == "Phone" then
		local ph = L.Phone.Item
		local scale = fit * ph[3] / L.Item.Z
		local centre = origin + (size - board * fit) / 2 + Vector2.new(ph[1], ph[2]) * fit
		return centre - Vector2.new(L.Item.X, L.Item.Y) * scale, scale
	end
	local topLeft = origin + (size - board * fit) / 2
	return topLeft - Vector2.new(0, (self._lift or 0) * fit), fit
end

function Binder._showcase(self: any): any
	if self._showcaseObj ~= nil then
		return self._showcaseObj
	end
	if self._showcaseFailed then
		return nil
	end
	local Showcase = tryRequire(LobbyUnit:FindFirstChild("ShopShowcase"))
	if Showcase == nil or type(Showcase.new) ~= "function" then
		self._showcaseFailed = true
		return nil
	end
	local ok, result = pcall(Showcase.new, self:_showcaseDeps())
	if not ok then
		warn("[ShopNew] ShopShowcase.new failed: " .. tostring(result))
		self._showcaseFailed = true
		return nil
	end
	self._showcaseObj = result
	return result
end

function Binder._sc(self: any, method: string, ...: any): any
	local sc = self._showcaseObj
	if sc == nil then
		return nil
	end
	local fn = sc[method]
	if type(fn) ~= "function" then
		return nil
	end
	local ok, result = pcall(fn, sc, ...)
	if not ok then
		warn("[ShopNew] ShopShowcase:" .. method .. " failed: " .. tostring(result))
		return nil
	end
	return result
end

function Binder._dropShowcase(self: any)
	local sc = self._showcaseObj
	self._showcaseObj = nil
	if sc ~= nil and type(sc.Destroy) == "function" then
		pcall(sc.Destroy, sc)
	end
end

function Binder._openView(self: any, card: any, kind: string)
	if self._view ~= nil or self._closing then
		return
	end
	local P = self.P
	local data = card.Data
	local v = { Key = card.Key, Kind = kind, Card = card, Data = data, Rows = {}, Row = 1, OpenedAt = self._t }
	self._view = v
	self:_hoverCard(card, false)
	-- the cards fly out (the clicked one last), the page fades; the camera glides behind the avatar (E4)
	local sec = card.Section
	for i, c in sec.Cards do
		self:_to(c.Out, 1, T.View.CardsOut.Time, T.View.CardsOut.Style, if c == card then T.View.CardsOut.ClickedDelay else T.View.CardsOut.Gap * (i - 1))
	end
	self:_to(sec.TitleA, 0, 0.14, "inCubic")
	self:_to(self.V.Bracket, 0, 0.16, "inCubic")
	self:_to(self.V.Page, 0, T.View.PageFade.Time, T.View.PageFade.Style, T.View.PageFade.Delay)
	local sc = self:_showcase()
	if sc ~= nil then
		self:_sc("SetInput", false)
		self:_sc("Enter")
	end
	-- the panel (pack) and the banner slide in; PURCHASE pops
	self:_set(self.V.Pack, 1)
	P.Panel.Visible = kind == "Pack"
	self:_set(self.V.Owned, 0)
	self:_set(self.V.BuyGone, 0)
	self:_buildRows(v)
	self:_fillBanner(v) -- an owned item opens with OWNED in place (sets Owned / BuyGone itself)
	self:_set(self.V.PanelX, T.View.Panel.From)
	if kind == "Pack" then
		self:_to(self.V.PanelX, 0, T.View.Panel.Time, T.View.Panel.Style, T.View.Panel.Delay)
	end
	for i, row in v.Rows do
		self:_set(row.Drop, 0)
		self:_to(row.Drop, 1, T.View.Rows.Time, T.View.Rows.Style, T.View.Rows.Delay + T.View.Rows.Gap * (i - 1))
	end
	self:_set(self.V.BannerX, T.View.Banner.From)
	self:_to(self.V.BannerX, 0, T.View.Banner.Time, T.View.Banner.Style, T.View.Banner.Delay)
	self:_set(self.V.BuyPop, 0)
	self:_to(self.V.BuyPop, 1, T.View.Buy.Time, T.View.Buy.Style, T.View.Buy.Delay)
	self:_set(self.V.Chrome, 1)
	self._dragEnd = nil
	if kind == "Pack" then
		self:_after(T.View.PackItem, function()
			if self._view == v then
				self:_pickRow(1, true)
			end
		end)
	else
		self:_after(T.View.Item, function()
			if self._view == v and data.Item ~= nil then
				self:_sc("Show", { WeaponId = data.Item.WeaponId, SkinId = data.Item.SkinId }, { AfterClick = false })
			end
		end)
	end
	self:_after(0.45, function()
		if self._view == v and self._pop == nil then
			self:_sc("SetInput", true)
		end
	end)
	self:_linkPad()
	if self:_padMode() then
		self:_select(if kind == "Pack" and v.Rows[1] ~= nil then v.Rows[1].Btn else P.Buy)
	end
end

function Binder._buildRows(self: any, v: any)
	local P = self.P
	for _, c in P.Rows:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	for _, c in v.RowConns or {} do
		c:Disconnect()
	end
	v.RowConns = {}
	if v.Kind ~= "Pack" then
		return
	end
	local items = v.Data.Items or {}
	local n = #items
	setText(P.PanelTitle, string.upper(tostring(v.Data.Title or v.Data.Name or "")) .. " ITEMS")
	-- the panel fits its rows (the frame: 284.98 px for two, +93.1 per row)
	local panelH = 284.98 + (math.max(1, n) - L.PanelRows) * L.RowStep
	local rest = self._rest.Panel
	local panelTop = 349
	local scale = if self._panelPhone ~= nil then self._panelPhone.Scale else self.P.PanelScale.Scale
	local panelX = 26.4 + 381 / 2
	local panelY = panelTop + panelH / 2
	if self._panelPhone ~= nil then
		panelX = L.Phone.Edge + 381 * scale / 2
		panelY = (self._board or Vector2.new(1097, 507)).Y / 2
		self.P.PanelScale.Scale = scale
	elseif scale ~= 1 then
		-- the touch bump keeps the panel's left edge and middle (PLAN §6)
		panelX = 26.4 + 381 * scale / 2
	end
	P.Panel.Size = UDim2.fromOffset(381, panelH)
	P.Panel.Position = UDim2.fromOffset(panelX, panelY)
	v.PanelBase = Vector2.new(panelX, panelY)
	local _ = rest
	-- the title / divider keep their design px from the panel's top (Scale was of the 285 px panel)
	placeOffset(P.PanelTitle, 40.4 + 330 / 2, 370 - 349 + 38.3 * 1.25 / 2 - 38.3 * 0.125)
	placeOffset(P.Divider, 381 / 2, 418.3 - 349 + 2.4)
	P.Rows.Size = UDim2.fromOffset(381, panelH)
	P.Rows.Position = UDim2.fromOffset(381 / 2, panelH / 2)
	for i, it in items do
		local btn = P.TRow:Clone() :: ImageButton
		btn.Name = "Row" .. i
		local rim = L.RowRim + Vector2.new(0, (i - 1) * L.RowStep)
		placeOffset(btn, rim.X + 293.76 / 2, rim.Y + 68.16 / 2, Vector2.new(293.76, 68.16))
		local shapeIndex = ((i - 1) % 3) + 1
		local shape = btn:FindFirstChild("Shape")
		local img = self:_asset("RowShapes_" .. shapeIndex)
		if shape ~= nil and img ~= nil then
			(shape :: any).Image = img
		end
		local label = btn:FindFirstChild("Label")
		setText(label, string.upper(tostring(it.Name or it.SkinId or "")))
		stroke(label, C.RowStrokes[shapeIndex])
		local render = btn:FindFirstChild("Render") :: Frame
		self:_weapon(render, it.ItemId, it.SkinId)
		btn.Parent = P.Rows
		local row = {
			Index = i, Btn = btn, Item = it, Outline = btn:FindFirstChild("Outline"), Rim = rim,
			Color = C.RowFaces[shapeIndex], Push = newVal(0), Hover = newVal(0), Sel = newVal(0), Press = newVal(0),
			Drop = newVal(0), Glow = newVal(0),
		}
		row.Fade = collectFade(btn, { [row.Outline] = true })
		for _, d in render:GetDescendants() do
			if d:IsA("ViewportFrame") then
				table.insert(row.Fade, { Inst = d, Prop = "ImageTransparency", Base = 0 })
			end
		end
		table.insert(v.RowConns, btn.MouseEnter:Connect(function()
			if not self:_touch() then
				self:_hoverRow(row, true)
			end
		end))
		table.insert(v.RowConns, btn.MouseLeave:Connect(function()
			self:_hoverRow(row, false)
		end))
		table.insert(v.RowConns, self:_onPress(btn, function()
			if self._view == v and self:_interactive() and self:_chromeShown() then
				self:_pickRow(i, false)
			end
		end))
		table.insert(v.Rows, row)
	end
end

function Binder._hoverRow(self: any, row: any, on: boolean)
	local v = self._view
	if v == nil then
		return
	end
	local target = if on and v.Row ~= row.Index then 1 else 0
	self:_to(row.Hover, target, if on then T.RowHover.In else T.RowHover.Out, T.RowHover.Style)
end

-- M7: the picked row is pushed out 24 px with the gold outline + one glow pulse; the old one slides back; the gun swaps (M9)
function Binder._pickRow(self: any, index: number, first: boolean)
	local v = self._view
	if v == nil then
		return
	end
	local row = v.Rows[index]
	if row == nil then
		return
	end
	if not first and v.Row == index then
		return
	end
	v.Row = index
	for _, r in v.Rows do
		if r ~= row then
			self:_to(r.Push, 0, T.Row.BackTime, T.Row.BackStyle)
			self:_to(r.Sel, 0, T.Row.Outline, "outQuad")
		end
	end
	self:_to(row.Push, 1, T.Row.PushTime, T.Row.PushStyle)
	self:_to(row.Sel, 1, T.Row.Outline, "outQuad")
	self:_to(row.Hover, 0, T.RowHover.Out, T.RowHover.Style)
	self:_set(row.Glow, 0)
	self:_to(row.Glow, 1, T.Row.GlowUp, "outQuad")
	self:_to(row.Glow, 0, T.Row.GlowDown, "inQuad", T.Row.GlowUp, true)
	if not first then
		playSound("UiClick")
		self:_set(row.Press, 0)
		self:_to(row.Press, 1, T.Row.Press, "linear")
		self:_splat(row.Btn, self.P.Rows, row.Color, false)
	end
	local it = row.Item
	self:_sc("Show", { WeaponId = it.ItemId, SkinId = it.SkinId }, { AfterClick = not first })
end

function Binder._fillBanner(self: any, v: any)
	local P = self.P
	local data = v.Data
	local price = data.Price or {}
	local isPack = v.Kind == "Pack"
	setText(P.BannerTitle, string.upper(tostring(if isPack then (data.Title or data.Name) else data.Name or "")))
	local gems = price.Currency ~= "Robux"
	setVisible(P.PriceRobux, not gems)
	setVisible(P.PriceGem, gems)
	setText(P.PriceAmount, tostring(price.Text or ""))
	-- the price row centred on the frame's price centre (1712.7): [icon][gap][amount]
	local text = tostring(price.Text or "")
	local w = #text * 32.7 * 0.62
	local iw = if gems then 44 else 26.08
	local gap = if gems then 8 else 10.3
	local x0 = L.PriceCentre - (iw + gap + w) / 2 - 1640 -- in the Price frame's design px (it starts at x 1640)
	local icon = if gems then P.PriceGem else P.PriceRobux
	icon.Position = UDim2.fromOffset(x0 + iw / 2, 24)
	icon.Size = UDim2.fromOffset(iw, if gems then 44 else 33.51)
	P.PriceAmount.AnchorPoint = Vector2.new(0, 0.5)
	P.PriceAmount.Position = UDim2.fromOffset(x0 + iw + gap, 24)
	P.PriceAmount.Size = UDim2.fromOffset(w + 20, 40.9)
	local owned = price.State == "Owned"
	local soldOut = data.Stock ~= nil and type(data.Stock.Left) == "number" and data.Stock.Left <= 0 and not owned
	local soon = price.State == "Soon"
	v.Owned = owned
	v.SoldOut = soldOut
	-- hide-until-usable (11-04 rule): PURCHASE only when it can be used; OWNED / SOLD OUT in its place
	if owned and self.V.Owned.V < 0.5 and #self.V.Owned.Segs == 0 then
		self:_set(self.V.Owned, 1)
		self:_set(self.V.BuyGone, 1)
	elseif not owned and self.V.Owned.V > 0.5 and #self.V.Owned.Segs == 0 then
		self:_set(self.V.Owned, 0)
		self:_set(self.V.BuyGone, 0)
	end
	v.CanBuy = not owned and not soldOut and not soon
	setVisible(P.SoldOut, soldOut)
	setVisible(P.Price, not owned and not soldOut and not soon)
end

function Binder._chromeShown(self: any): boolean
	return self.V.Chrome.V > 0.5
end

-- M10: back to the page where it was left
function Binder._closeView(self: any)
	local v = self._view
	if v == nil then
		return
	end
	self._view = nil
	playSound("UiBack")
	self:_to(self.V.PanelX, T.View.Panel.From, T.Back.Slide, T.Back.SlideStyle)
	self:_to(self.V.BannerX, T.View.Banner.From, T.Back.Slide, T.Back.SlideStyle)
	self:_to(self.V.BuyPop, 0, 0.16, "inCubic")
	self:_set(self.V.Chrome, 1)
	self:_sc("SetInput", false)
	self:_sc("Leave")
	local sec = v.Card.Section
	self:_after(T.Back.PageAt, function()
		if self._view ~= nil then
			return
		end
		self:_set(self.V.Pack, 0)
		self:_set(self.V.Page, 1)
		self:_to(sec.TitleA, 1, 0.20, "outCubic")
		self:_to(self.V.Bracket, 1, 0.26, "outCubic")
		for i, c in sec.Cards do
			self:_set(c.Out, 0)
			self:_set(c.Drop, 0)
			self:_set(c.Hover, 0)
			self:_set(c.FrameA, 0)
			self:_to(c.Drop, 1, T.Back.Cards, T.Back.CardsStyle, T.Back.CardsGap * (i - 1))
		end
		for _, c in v.RowConns or {} do
			c:Disconnect()
		end
		v.RowConns = {}
		self:_set(self.V.Owned, 0)
		self:_set(self.V.BuyGone, 0)
		self:_linkPad()
		if self:_padMode() then
			self:_select(v.Card.Btn)
		end
	end)
end

------------------------------------------------------------------------------------------------
-- the fixed parts (the X, the +, PURCHASE, the confirm) and their motions (M11, M14, M15; E2)
------------------------------------------------------------------------------------------------

function Binder._wireFixed(self: any)
	local P = self.P
	local function connect(signal: RBXScriptSignal, fn: () -> ())
		table.insert(self._connections, signal:Connect(fn))
	end
	connect(P.Back.MouseEnter, function()
		self:_to(self.V.CloseHover, 1, T.Small.Hover, "outQuad")
	end)
	connect(P.Back.MouseLeave, function()
		self:_to(self.V.CloseHover, 0, T.Small.Hover, "outQuad")
	end)
	table.insert(self._connections, self:_onPress(P.Back, function()
		if not self._shown or self._closing then
			return
		end
		self:_set(self.V.ClosePress, 0)
		self:_to(self.V.ClosePress, 1, T.Small.Press, "linear")
		if self._mode ~= "Phone" then
			self:_splat(P.Back, P.Fixed, C.Red, false)
		end
		self:HandleBack()
	end))
	connect(P.Plus.MouseEnter, function()
		self:_to(self.V.PlusHover, 1, T.Small.Hover, "outQuad")
	end)
	connect(P.Plus.MouseLeave, function()
		self:_to(self.V.PlusHover, 0, T.Small.Hover, "outQuad")
	end)
	table.insert(self._connections, self:_onPress(P.Plus, function()
		if not self:_interactive() then
			return
		end
		playSound("UiClick")
		self:_set(self.V.PlusPress, 0)
		self:_to(self.V.PlusPress, 1, T.Small.Press, "linear")
		self:_splat(P.Plus, P.Gems, C.Plus, true)
		if self._view ~= nil then
			self:_closeView()
			self:_after(T.Back.PageAt + 0.05, function()
				self:_ctlCall("OnPlus", "Gems")
			end)
		else
			self:_ctlCall("OnPlus", "Gems")
		end
	end))
	connect(P.Buy.MouseEnter, function()
		if self._view ~= nil and not self:_touch() then
			self:_to(self.V.BuyHover, 1, T.Buy.Hover, "outQuad")
			self._buyShineAt = self._t
		end
	end)
	connect(P.Buy.MouseLeave, function()
		self:_to(self.V.BuyHover, 0, 0.12, "outQuad")
	end)
	table.insert(self._connections, self:_onPress(P.Buy, function()
		self:_buy()
	end))
	table.insert(self._connections, self:_onPress(P.ConfirmBuy, function()
		self:_answerConfirm(true)
	end))
	table.insert(self._connections, self:_onPress(P.ConfirmCancel, function()
		self:_answerConfirm(false)
	end))
	connect(P.Dim.InputBegan, function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			self:_answerConfirm(false)
		end
	end)
	connect(self.Gui:GetPropertyChangedSignal("Enabled"), function()
		if not self.Gui.Enabled then
			self:_hidden()
		end
	end)
	connect(self.Gui:GetPropertyChangedSignal("AbsoluteSize"), function()
		self:_relayout(false)
	end)
end

-- E2: the click splat at the button's LEFT end (centred on the + square), in the button's own colour, behind it
function Binder._splat(self: any, button: GuiObject, layer: Instance, color: Color3, centred: boolean)
	local P = self.P
	if P.TSplat == nil or Motion.switch(self.Gui, "InkFx") == false then
		return
	end
	local parentSize = designSize(layer)
	local size = designSize(button)
	local c = centreOf(button, parentSize)
	local h = size.Y
	local x = if centred then c.X else c.X - size.X / 2 + T.Splat.Inset * h
	local splat = P.TSplat:Clone() :: ImageLabel
	splat.Name = "Splat"
	splat.Visible = true
	splat.ImageColor3 = color
	if InkSplat ~= nil and InkSplat.Art ~= nil and type(InkSplat.Art.Splats) == "table" then
		local list = InkSplat.Art.Splats
		splat.Image = list[(#self._fx % #list) + 1]
	end
	local d = T.Splat.Size * h
	splat.AnchorPoint = Vector2.new(0.5, 0.5)
	splat.Size = UDim2.fromOffset(d, d)
	splat.Position = UDim2.fromOffset(x, c.Y)
	splat.ZIndex = math.max(0, button.ZIndex - 1)
	splat.Rotation = (#self._fx * 67) % 360
	local scale = Instance.new("UIScale")
	scale.Parent = splat
	splat.Parent = layer
	table.insert(self._fx, { Kind = "Splat", Inst = splat, Scale = scale, T0 = self._t })
end

function Binder._buy(self: any)
	local v = self._view
	if v == nil or not self:_interactive() or not self:_chromeShown() or not v.CanBuy then
		return
	end
	if self.V.BuyPop.V < 0.9 or self._waiting ~= nil then
		return
	end
	playSound("UiClick")
	self:_set(self.V.BuyPress, 0)
	self:_to(self.V.BuyPress, 1, T.Buy.Press, "linear")
	self:_splat(self.P.Buy, self.P.Banner, C.Purchase, false)
	self:_ctlCall("OnBuy", v.Key)
end

function Binder._answerConfirm(self: any, ok: boolean)
	local pop = self._pop
	if pop == nil or pop.Closing then
		return
	end
	if ok then
		playSound("UiClick")
		self:_set(self.V.PopPress, 0)
		self:_to(self.V.PopPress, 1, T.Buy.Press, "linear")
		self:_splat(self.P.ConfirmBuy, self.P.Confirm, C.Purchase, false)
	else
		playSound("UiBack")
	end
	self:_closePop()
	self:_ctlCall("OnConfirm", pop.Key, ok)
end

function Binder._closePop(self: any)
	local pop = self._pop
	if pop == nil then
		return
	end
	pop.Closing = true
	self:_to(self.V.PopA, 0, T.Bought.Confirm.Close, "inQuad")
	self:_to(self.V.PopScale, 0.96, T.Bought.Confirm.Close, "inQuad")
	self:_to(self.V.Dim, 0, T.Bought.Confirm.Close, "inQuad")
	self:_after(T.Bought.Confirm.Close, function()
		if self._pop == pop then
			self._pop = nil
			self.P.Confirm.Visible = false
			self.P.Dim.Visible = false
			if self._view ~= nil then
				self:_sc("SetInput", true)
			end
			self:_linkPad()
		end
	end)
end

------------------------------------------------------------------------------------------------
-- input: wheel / keys scroll a section (M4), the phone row swipe, the pad keys
------------------------------------------------------------------------------------------------

function Binder._wireInput(self: any)
	table.insert(self._connections, UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
		if input.UserInputType == Enum.UserInputType.MouseWheel and self:_interactive() and self._view == nil then
			if self._mode ~= "Phone" then
				local dz = input.Position.Z
				if dz ~= 0 then
					self:_jump(if dz < 0 then 1 else -1)
				end
			end
		elseif input.UserInputType == Enum.UserInputType.Touch and self._swipe ~= nil and self._swipe.Input == input then
			self:_swipeMove(input.Position)
		end
		local _ = processed
	end))
	table.insert(self._connections, UserInputService.InputBegan:Connect(function(input: InputObject, _processed: boolean)
		if input.UserInputType == Enum.UserInputType.Touch and self._mode == "Phone" and self:_interactive() and self._view == nil then
			self._swipe = { Input = input, Start = input.Position, Base = self.V.ScrollX.V, Moved = false }
		end
	end))
	table.insert(self._connections, UserInputService.InputEnded:Connect(function(input: InputObject)
		local swipe = self._swipe
		if swipe ~= nil and swipe.Input == input then
			swipe.EndAt = self._t
			if swipe.Moved then
				self:_settleRow()
			end
			swipe.Input = nil
		end
	end))
	table.insert(self._connections, UserInputService.LastInputTypeChanged:Connect(function()
		if self._device == "Auto" then
			self:_relayout(false)
			self:_glyphs()
		end
	end))
end

function Binder._swipeMove(self: any, pos: Vector3)
	local swipe = self._swipe
	if swipe == nil then
		return
	end
	local dx = (pos.X - swipe.Start.X) / (self._fit or 1)
	if not swipe.Moved and math.abs(dx) > T.Swipe.Slop then
		swipe.Moved = true
		if self._hover ~= nil then
			self:_hoverCard(self._hover, false)
		end
	end
	if swipe.Moved then
		local maxX = math.max(0, (self._rowWidth or 0) - (self._board or Vector2.new(1097, 507)).X)
		self:_set(self.V.ScrollX, math.clamp(swipe.Base - dx, -40, maxX + 40))
	end
end

function Binder._settleRow(self: any)
	local maxX = math.max(0, (self._rowWidth or 0) - (self._board or Vector2.new(1097, 507)).X)
	self:_to(self.V.ScrollX, math.clamp(self.V.ScrollX.V, 0, maxX), T.Swipe.Time, T.Swipe.Style)
end

function Binder._bindPad(self: any, on: boolean)
	if on == self._padBound then
		return
	end
	self._padBound = on
	if on then
		ContextActionService:BindActionAtPriority(ShopNew.PadAction, function(_name: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
			if state ~= Enum.UserInputState.Begin or not self:_interactive() then
				return Enum.ContextActionResult.Pass
			end
			local code = input.KeyCode
			if code == Enum.KeyCode.ButtonX and self._view ~= nil then
				self:_buy()
				return Enum.ContextActionResult.Sink
			elseif (code == Enum.KeyCode.PageDown or code == Enum.KeyCode.PageUp) and self._view == nil then
				self:_jump(if code == Enum.KeyCode.PageDown then 1 else -1)
				return Enum.ContextActionResult.Sink
			end
			return Enum.ContextActionResult.Pass
		end, false, ShopNew.PadPriority, Enum.KeyCode.ButtonX, Enum.KeyCode.PageDown, Enum.KeyCode.PageUp)
	else
		ContextActionService:UnbindAction(ShopNew.PadAction)
	end
end

function Binder._padMode(self: any): boolean
	return self._mode == "Console"
end

function Binder._select(self: any, button: GuiObject?)
	if button == nil or not self._shown then
		return
	end
	pcall(function()
		GuiService.SelectedObject = button
	end)
end

-- the pad's graph: the page's cards (Roblox's spatial navigation between them), or the view's rows + PURCHASE + X
function Binder._linkPad(self: any)
	local inView = self._view ~= nil
	for _, card in self._order do
		card.Btn.Selectable = not inView and self._pop == nil
	end
	local v = self._view
	if v ~= nil then
		for _, row in v.Rows do
			row.Btn.Selectable = self._pop == nil
		end
	end
	self.P.Buy.Selectable = inView and self._pop == nil
	self.P.Plus.Selectable = self._pop == nil
	self.P.Back.Selectable = self._pop == nil
	self.P.ConfirmBuy.Selectable = self._pop ~= nil
	self.P.ConfirmCancel.Selectable = self._pop ~= nil
end

-- pad glyphs (TV / a pad): B by the X, LB / RB by the bracket, X on PURCHASE (PLAN §6)
function Binder._glyphs(self: any)
	local P = self.P
	for _, c in P.Glyphs:GetChildren() do
		c:Destroy()
	end
	if not self:_padMode() or P.TGlyph == nil then
		return
	end
	local function glyph(text: string, x: number, y: number, name: string)
		local g = P.TGlyph:Clone() :: Frame
		g.Name = name
		g.Visible = true
		placeOffset(g, x, y, Vector2.new(40, 40))
		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.BackgroundTransparency = 1
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.5)
		label.Size = UDim2.fromScale(0.9, 0.9)
		label.FontFace = Font.new("rbxasset://fonts/families/LuckiestGuy.json")
		label.TextScaled = true
		label.TextColor3 = Color3.new(1, 1, 1)
		label.Text = text
		label.Parent = g
		g.Parent = P.Glyphs
	end
	glyph("B", 1666.7 + 107.21 + 10, 62.9 + 50, "B")
	glyph("LB", 166, 196, "LB")
	glyph("RB", 166, 1004, "RB")
	glyph("X", 1579.8 - 30, 593 + 31, "X")
end

-- M4: one section up / down
function Binder._jump(self: any, dir: number): boolean
	local n = #self._sections
	if n == 0 then
		return false
	end
	local index = math.clamp(self._scrollIndex + dir, 1, n)
	if index == self._scrollIndex then
		return false
	end
	self:_scrollTo(index, T.Scroll.Time)
	return true
end

function Binder._scrollTo(self: any, index: number, time: number)
	local sec = self._sections[index]
	if sec == nil then
		return
	end
	self._scrollIndex = index
	if self._mode == "Phone" then
		local maxX = math.max(0, (self._rowWidth or 0) - (self._board or Vector2.new(1097, 507)).X)
		self:_to(self.V.ScrollX, math.clamp((sec.PhoneX0 or 0) - L.Phone.Left, 0, maxX), time, T.Scroll.Style)
	else
		local maxY = math.max(0, (self._pageH or 0) - 1080)
		self:_to(self.V.ScrollY, math.clamp(sec.Y0, 0, maxY), time, T.Scroll.Style)
	end
	self:_set(self.V.Bracket, T.Scroll.BracketFrom)
	self:_to(self.V.Bracket, 1, T.Scroll.BracketTime, "outCubic", T.Scroll.BracketDelay)
	self:_revealInView(T.Scroll.DropDelay)
	if self:_padMode() and sec.Cards[1] ~= nil then
		self:_select(sec.Cards[1].Btn)
	end
end

function Binder._revealSection(self: any, sec: any, delay: number)
	if sec.Shown then
		return
	end
	sec.Shown = true
	self:_to(sec.TitleA, 1, T.Open.Title.Time, T.Open.Title.Style, delay)
	self:_to(sec.TitleX, 0, T.Open.Title.Time, T.Open.Title.Style, delay)
	for i, card in sec.Cards do
		self:_set(card.Out, 0)
		self:_to(card.Drop, 1, T.Open.Cards.Time, T.Open.Cards.Style, delay + T.Open.Cards.Delay + T.Open.Cards.Gap * (i - 1))
	end
end

function Binder._revealInView(self: any, delay: number)
	if self._mode == "Phone" then
		for i, sec in self._sections do
			self:_revealSection(sec, delay + (i - 1) * 0.05)
		end
		return
	end
	local top = self.V.ScrollY.V
	local target = (self._sections[self._scrollIndex] or { Y0 = top }).Y0
	local viewH = 1080 + 2 * (self._lift or 0)
	for _, sec in self._sections do
		if sec.Y0 + L.TitleY < target + viewH and sec.Y0 + sec.H > target then
			self:_revealSection(sec, delay)
		end
	end
end

------------------------------------------------------------------------------------------------
-- the API (ShopPage's)
------------------------------------------------------------------------------------------------

function Binder.Open(self: any, _view: any)
	self._shown = true
	self._closing = false
	self._introPlayed = false
	self._introAt = nil
	self._openedAt = self._t
	self._view = nil
	self._pop = nil
	self._waiting = nil
	self._dragEnd = nil
	self:_bindController()
	self:_relayout(true)
	-- everything waits for M1 (the wipe's reveal)
	for _, name in { "Page", "Fixed", "Status", "Bracket", "Pack", "Owned", "BuyGone", "Dim", "PopA", "ToastA" } do
		self:_set(self.V[name], 0)
	end
	self:_set(self.V.PageScale, 1)
	self:_set(self.V.GemY, -T.Open.Counter.Drop)
	self:_set(self.V.Close, T.Open.Close.From)
	self:_set(self.V.Chrome, 1)
	self:_set(self.V.ScrollY, 0)
	self:_set(self.V.ScrollX, 0)
	self._scrollIndex = 1
	for _, sec in self._sections do
		sec.Shown = false
		self:_set(sec.TitleA, 0)
		self:_set(sec.TitleX, -T.Open.Title.Slide)
		for _, card in sec.Cards do
			self:_set(card.Drop, 0)
			self:_set(card.Out, 0)
			self:_set(card.Hover, 0)
			self:_set(card.FrameA, 0)
		end
	end
	self.P.Confirm.Visible = false
	self.P.Dim.Visible = false
	self.P.Toast.Visible = false
	self._toast = nil
	self:_bindPad(true)
	self:_linkPad()
	self:_glyphs()
	self:_render()
end

function Binder.Refresh(_self: any, _view: any) end
function Binder.SelectTab(_self: any, _category: any) end
function Binder.CycleSkin(_self: any): boolean
	return false
end
function Binder.Select(_self: any, _itemId: any, _skinId: any) end
function Binder.GetSelection(_self: any): any
	return nil
end
function Binder.SetInkColor(_self: any, _color: any) end

function Binder.GetDefault(self: any): GuiObject?
	local first = self._order[1]
	return if first ~= nil then first.Btn else self.P.Back
end

-- M1: at the wipe's reveal (LobbyController's OnReveal)
function Binder.PlayIntro(self: any)
	if not self._shown or self._introPlayed then
		return
	end
	self._introPlayed = true
	-- UiScreens' own Pop (no wipe: coming back from another screen) records and rewrites transparencies when it ends:
	-- stop it as a "None" show would, so M1 owns every transparency from here (the Shop v2 binder did the same)
	local transitions = tryRequire(child(Controllers, "UiScreens.Transitions"))
	if transitions ~= nil and type(transitions.IsRunning) == "function" then
		local ok, running = pcall(transitions.IsRunning, self.Gui)
		if ok and running == true then
			pcall(transitions.Cancel, self.Gui)
			if type(transitions.SetVisibility) == "function" then
				pcall(transitions.SetVisibility, self.Gui, 1)
			end
		end
	end
	local o = T.Open
	local at = o.Start
	self._introAt = self._t + at
	self:_to(self.V.Fixed, 1, o.Counter.Time, o.Counter.Style, at)
	self:_to(self.V.GemY, 0, o.Counter.Time, o.Counter.Style, at)
	self:_to(self.V.Close, 1, o.Close.Time, o.Close.Style, at + o.Close.Delay)
	self:_to(self.V.Status, 1, o.Status.Time, o.Status.Style, at)
	self:_set(self.V.Page, 1)
	self:_to(self.V.Bracket, 1, o.Bracket.Time, o.Bracket.Style, at + o.Bracket.Delay)
	self._shineT0 = self._t + at + 0.6
	if self._mode == "Phone" then
		self:_revealInView(at)
	else
		local viewH = 1080 + 2 * (self._lift or 0)
		for i, sec in self._sections do
			if sec.Y0 + L.TitleY < viewH then
				self:_revealSection(sec, at + (i - 1) * o.SectionGap)
			end
		end
	end
	if self:_padMode() then
		self:_after(at + 0.3, function()
			self:_select(self:GetDefault())
		end)
	end
end

-- M13: close the Shop (no wipe on the way out), then `onDone`
function Binder.PlayClose(self: any, onDone: (() -> ())?)
	if self._closing then
		return
	end
	self._closing = true
	local c = T.Close
	self:_to(self.V.Page, 0, c.Time, c.Style)
	self:_to(self.V.PageScale, c.Scale, c.Time, c.Style)
	self:_to(self.V.Fixed, 0, c.Time, c.Style)
	self:_to(self.V.Status, 0, 0.15, "linear")
	for _, card in self._order do
		self:_to(card.Out, 1, c.Time, c.Style)
	end
	self:_after(c.Total, function()
		if onDone ~= nil then
			onDone()
		end
	end)
end

-- Back one level (the X, B, Esc, Backspace; D9): a pop-up, the Studio stand-in, the view, then the Shop. true = handled.
function Binder.HandleBack(self: any): boolean
	if self._destroyed then
		return false
	end
	if self._pop ~= nil then
		self:_answerConfirm(false)
		return true
	end
	local ok, handled = self:_ctlCall("OnBack")
	if ok and handled == true then
		return true
	end
	if self._view ~= nil then
		self:_closeView()
		return true
	end
	if self._closing then
		return true
	end
	playSound("UiBack")
	self:PlayClose(function()
		local back = self._actions.Back
		if type(back) == "function" then
			local okBack, problem = pcall(back)
			if not okBack then
				warn("[ShopNew] Back failed: " .. tostring(problem))
			end
		end
	end)
	return true
end

function Binder.CycleTab(self: any, direction: any): boolean
	if not self:_interactive() or self._view ~= nil then
		return false
	end
	return self:_jump(if type(direction) == "number" and direction < 0 then -1 else 1)
end

-- M8 at a section: "GemPacks" (the gem "+"), "CoinPacks", "Deals", "Offers"
function Binder.PointAt(self: any, sectionId: any): boolean
	local wasView = self._view ~= nil
	if wasView then
		self:_closeView()
	end
	for i, sec in self._sections do
		if sec.Id == sectionId then
			self:_after(if wasView then T.Back.PageAt + 0.02 else 0, function()
				self:_scrollTo(i, T.Scroll.Time)
				self:_set(sec.TitlePunch, 0)
				self:_to(sec.TitlePunch, 1, 0.12, "outQuad", T.Scroll.Time)
				self:_to(sec.TitlePunch, 0, 0.12, "inQuad", T.Scroll.Time + 0.12, true)
			end)
			return true
		end
	end
	return false
end

function Binder.PointAtPacks(self: any): boolean
	return self:PointAt("GemPacks")
end

function Binder.ScrollTo(self: any, sectionId: any, time: number?): boolean
	for i, sec in self._sections do
		if sec.Id == sectionId then
			self:_scrollTo(i, time or T.Scroll.Time)
			return true
		end
	end
	return false
end

-- the gem counter (D17: gems only); E7 counts to a new total
function Binder.SetCounters(self: any, _coins: any, gems: any)
	if type(gems) ~= "number" then
		return
	end
	self._gemsTarget = math.max(0, math.floor(gems))
	if self._t < self._gemsHoldUntil then
		return -- a flight is landing: it counts the gems in
	end
	if not self._shown or self.V.Fixed.V <= 0.01 then
		self._gemsShown = self._gemsTarget
		self:_setGemsText(self._gemsShown)
		return
	end
	self:_countGems(self._gemsTarget, T.Bought.CountDown.Time)
end

function Binder._countGems(self: any, to: number, time: number)
	self._gemsFrom = self._gemsShown
	self._gemsTo = to
	self._gemsT0 = self._t
	self._gemsDur = time
end

function Binder._setGemsText(self: any, value: number)
	setText(self.P.GemsAmount, fmt(value))
end

-- a purchase moment from ShopController: "Prompt" | "Granted" | "Cancelled" | "Failed" | "Soon" (+ info)
function Binder.Purchase(self: any, key: string, phase: string, info: any)
	local o = if type(info) == "table" then info else {}
	local v = self._view
	local inView = v ~= nil and v.Key == key
	if phase == "Prompt" then
		self._waiting = key
		if inView then
			self:_sc("SetInput", false)
		end
		return
	end
	if self._waiting == key then
		self._waiting = nil
	end
	if inView and self._pop == nil then
		self:_sc("SetInput", true)
	end
	if phase == "Granted" then
		playSound("UiConfirm")
		local spent = type(o.Gems) == "number" and o.Gems < 0
		if spent then
			-- M12: the gems fly from the counter to the item, the counter counts down
			self:_flyGems(key, -o.Gems, o.Balance)
		elseif type(o.Gems) == "number" and o.Gems > 0 then
			self._gemsHoldUntil = -1
			self:_countGems(self._gemsTarget, T.Bought.CountDown.Time)
			self:_toastText(string.format("+%s GEMS", fmt(o.Gems)))
		elseif type(o.Coins) == "number" and o.Coins > 0 then
			self:_toastText(string.format("+%s COINS", fmt(o.Coins)))
		end
		if inView and (o.Kind ~= "Pack") then
			self:_after(if spent then T.Bought.Gems.Time + 0.1 else 0.05, function()
				if self._view == v then
					self:_owned()
				end
			end)
			if not spent then
				self:_toastText(string.upper(tostring(v.Data.Title or v.Data.Name or "")) .. " · added to your Inventory")
			end
		end
	elseif phase == "Failed" then
		playSound("UiError")
		if inView then
			self:_shakeBuy()
		end
		if type(o.Text) == "string" and o.Text ~= "" then
			self:_toastText(o.Text)
		end
	elseif phase == "Soon" then
		self:_toastText(if type(o.Text) == "string" then o.Text else "Coming soon")
	end
end

function Binder._owned(self: any)
	self:_to(self.V.BuyGone, 1, T.Bought.Fold.Time, T.Bought.Fold.Style)
	self:_to(self.V.Owned, 1, T.Bought.Owned.Time, T.Bought.Owned.Style, T.Bought.Owned.Delay)
	local v = self._view
	if v ~= nil then
		v.CanBuy = false
		v.Owned = true -- PURCHASE folds away (M12) instead of vanishing
	end
end

function Binder._shakeBuy(self: any)
	self:_set(self.V.BuyShake, 0)
	self:_to(self.V.BuyShake, 1, T.NotEnough.Shake, "linear")
end

-- the gem flight (M12): from the counter's gem to the item (view) or the card, the counter counts down
function Binder._flyGems(self: any, key: string, amount: number, balance: any)
	local P = self.P
	local g = T.Bought.Gems
	local from = self:_gemsIconBoard()
	local to: Vector2
	if self._view ~= nil and self._view.Key == key then
		to = if self._mode == "Phone" then Vector2.new(L.Phone.Item[1], L.Phone.Item[2]) else Vector2.new(L.Item.X, L.Item.Y + 30)
	else
		local card = self._cards[key]
		to = if card ~= nil then self:_cardBoard(card) else Vector2.new(960, 540)
	end
	if P.TFly ~= nil then
		for i = 1, g.Count do
			local gem = P.TFly:Clone() :: ImageLabel
			gem.Visible = false
			gem.Parent = P.Fx
			table.insert(self._fx, {
				Kind = "Gem", Inst = gem, T0 = self._t + g.Gap * (i - 1), From = from,
				To = to + Vector2.new((i - (g.Count + 1) / 2) * g.Spread, 0),
			})
		end
	end
	local target = if type(balance) == "number" then math.max(0, math.floor(balance)) else math.max(0, self._gemsShown - amount)
	self._gemsTarget = target
	self._gemsHoldUntil = self._t + g.Time + g.Gap * (g.Count - 1)
	self:_after(0, function()
		self:_countGems(target, T.Bought.CountDown.Time)
	end)
	self:_after(T.Bought.CountDown.Time, function()
		self:_set(self.V.GemPunch, 1)
		self:_to(self.V.GemPunch, 0, T.Bought.CountDown.PunchTime, "outQuad")
	end)
end

function Binder._gemsIconBoard(self: any): Vector2
	local P = self.P
	if self._mode == "Phone" then
		local ph = L.Phone.Gems
		return Vector2.new((self._board or Vector2.new(1097, 507)).X / 2 - (967 - 826 - 38.7) * ph[3], ph[2] + 38.7 * ph[3])
	end
	local _ = P
	return Vector2.new(826 + 38.7, 26 + 38.7 - (self._lift or 0))
end

function Binder._cardBoard(self: any, card: any): Vector2
	if self._mode == "Phone" then
		return Vector2.new(card.PhoneX - self.V.ScrollX.V, card.PhoneY)
	end
	return Vector2.new(card.X, card.Section.Y0 + card.Y - self.V.ScrollY.V - (self._lift or 0))
end

-- our BUY WITH GEMS confirm (D36's, in the frame's pieces): the item's name and its gem price, BUY / CANCEL
function Binder.ConfirmGems(self: any, key: string, info: any)
	local o = if type(info) == "table" then info else {}
	local P = self.P
	self._pop = { Key = key, Info = o }
	setText(P.ConfirmTitle, string.upper(tostring(o.Name or "")))
	setText(P.ConfirmAmount, fmt(tonumber(o.Price) or 0))
	P.Confirm.Visible = true
	P.Dim.Visible = true
	self:_set(self.V.PopA, 0)
	self:_set(self.V.PopScale, T.Bought.Confirm.From)
	self:_to(self.V.PopA, 1, 0.16, "outQuad")
	self:_to(self.V.PopScale, 1, T.Bought.Confirm.Time, T.Bought.Confirm.Style)
	self:_to(self.V.Dim, 1, T.Bought.Confirm.DimTime, "outQuad")
	self:_sc("SetInput", false)
	self:_linkPad()
	if self:_padMode() then
		self:_select(P.ConfirmBuy)
	end
end

-- M14: not enough gems: PURCHASE shakes, "NEED N MORE" floats up under it, the + pulses twice
function Binder.NotEnough(self: any, key: string, need: any)
	local P = self.P
	local n = math.max(1, math.floor(tonumber(need) or 1))
	playSound("UiError")
	local v = self._view
	local at: Vector2
	if v ~= nil and v.Key == key then
		self:_shakeBuy()
		at = if self._mode == "Phone" then Vector2.new((self._board or Vector2.new(1097, 507)).X - 190, 440) else Vector2.new(1711, 702)
	else
		local card = self._cards[key]
		at = if card ~= nil then self:_cardBoard(card) + Vector2.new(0, 140) else Vector2.new(960, 700)
	end
	if P.TNeed ~= nil then
		local label = P.TNeed:Clone() :: TextLabel
		label.Visible = true
		label.Text = string.format("NEED %s MORE", fmt(n))
		label.Parent = P.Fx
		table.insert(self._fx, { Kind = "Need", Inst = label, T0 = self._t, At = at })
	end
	local nt = T.NotEnough
	self:_set(self.V.PlusPulse, 0)
	for i = 0, nt.Pulses - 1 do
		self:_to(self.V.PlusPulse, 1, nt.PlusPulse, "outQuad", 2 * i * nt.PlusPulse, i > 0)
		self:_to(self.V.PlusPulse, 0, nt.PlusPulse, "inQuad", (2 * i + 1) * nt.PlusPulse, true)
	end
end

function Binder.Toast(self: any, view: any)
	if type(view) ~= "table" then
		return
	end
	local line = tostring(view.Line1 or "")
	if type(view.Line2) == "string" and view.Line2 ~= "" then
		line ..= " · " .. view.Line2
	end
	-- after a spend the toast waits for the gems to land (M12 / M16)
	local delay = math.max(0, self._gemsHoldUntil - self._t)
	self:_after(delay, function()
		self:_toastText(line)
	end)
end

function Binder.Notice(self: any, text: any, _kind: any)
	if type(text) == "string" and text ~= "" then
		self:_toastText(text)
	end
end

function Binder._toastText(self: any, text: string)
	local P = self.P
	setText(P.ToastLabel, text)
	P.Toast.Visible = true
	self._toast = { T0 = self._t }
	self:_set(self.V.ToastY, -T.Toast.In * 120)
	self:_to(self.V.ToastY, 0, T.Toast.In, "outQuart")
	self:_set(self.V.ToastA, 0)
	self:_to(self.V.ToastA, 1, 0.2, "linear")
	self:_to(self.V.ToastY, -30, T.Toast.Out, "inCubic", T.Toast.In + T.Toast.Hold, true)
	self:_to(self.V.ToastA, 0, T.Toast.Out, "linear", T.Toast.In + T.Toast.Hold, true)
end

function Binder.SetDevice(self: any, device: any)
	self._device = if type(device) == "string" and device ~= "" then device else "Auto"
	self:_relayout(true)
end

function Binder.Refit(self: any)
	self:_relayout(true)
end

-- the Shop went away (another screen, a deploy): give the camera back at once and drop the view / pop-up
function Binder._hidden(self: any)
	self._shown = false
	self._closing = false
	self._view = nil
	self._pop = nil
	self._waiting = nil
	self:_dropShowcase()
	self:_bindPad(false)
	self.P.Confirm.Visible = false
	self.P.Dim.Visible = false
	self.P.Toast.Visible = false
	for _, fx in self._fx do
		if fx.Inst ~= nil then
			fx.Inst:Destroy()
		end
	end
	table.clear(self._fx)
	table.clear(self._due)
end

------------------------------------------------------------------------------------------------
-- the frame
------------------------------------------------------------------------------------------------

function Binder.Step(self: any, dt: number?)
	if self._destroyed then
		return
	end
	local d = math.clamp(if type(dt) == "number" then dt else 1 / 60, 0, 0.25)
	self._t += d
	if self._shown and not self._introPlayed and self._t - self._openedAt > ShopNew.IntroFallback then
		self:PlayIntro()
	end
	self:_runDue()
	self:_stepVals()
	self:_stepDrag()
	self:_stepPadFocus()
	self:_sc("Step", d)
	self:_stepStatus(d)
	self:_render()
	self:_stepPhoneTitle()
end

-- M17: the UI steps aside while the gun is dragged (hidden after 6 px, back 0.8 s after the last release)
function Binder._stepDrag(self: any)
	if self._view == nil then
		self._lastDragging = false
		return
	end
	local dragging = self:_sc("Dragging") == true
	local ch = T.Chrome
	if dragging then
		if not self._lastDragging then
			self:_to(self.V.Chrome, 0, ch.HideTime, "outQuad")
		end
		self._dragEnd = nil
	elseif self._lastDragging then
		self._dragEnd = self._t
	end
	self._lastDragging = dragging
	local ended = self._dragEnd
	if ended ~= nil and self._t >= ended + ch.ShowDelay then
		self._dragEnd = nil
		self:_to(self.V.Chrome, 1, ch.ShowTime, "outQuad")
	end
end

-- a pad's selection draws the frame's own looks (M2 on cards, M6 on rows, M11 on PURCHASE)
function Binder._stepPadFocus(self: any)
	if not self:_padMode() or not self._shown then
		return
	end
	local selected = GuiService.SelectedObject
	if selected == self._padSelected then
		return
	end
	self._padSelected = selected
	for _, card in self._order do
		if card.Btn == selected then
			self:_hoverCard(card, true)
		elseif self._hover == card then
			self:_hoverCard(card, false)
		end
	end
	local v = self._view
	if v ~= nil then
		for _, row in v.Rows do
			self:_hoverRow(row, row.Btn == selected)
		end
	end
	self:_to(self.V.BuyHover, if selected == self.P.Buy then 1 else 0, T.Buy.Hover, "outQuad")
	if selected == self.P.Buy then
		self._buyShineAt = self._t
	end
end

function Binder._stepStatus(self: any, dt: number)
	local st = self._status
	st.Frames += 1
	st.Time += dt
	st.Clock += dt
	if st.Clock < 1 then
		return
	end
	st.Clock = 0
	if ServerStatus == nil or not self._shown then
		st.Frames, st.Time = 0, 0
		return
	end
	local P = self.P
	local fps = if st.Time > 0 then st.Frames / st.Time else nil
	st.Frames, st.Time = 0, 0
	local ping: number? = nil
	local player = Players.LocalPlayer
	if player ~= nil then
		local ok, value = pcall(function(): number
			return player:GetNetworkPing()
		end)
		ping = if ok and type(value) == "number" then value * 1000 else nil
	end
	local colors = ServerStatus.Colors
	local function level(value: number?, levelOf: (number) -> string, good: Color3): Color3
		if value == nil then
			return colors.Grey
		end
		local l = levelOf(value)
		return if l == "Good" then good elseif l == "Warn" then colors.Yellow else colors.Red
	end
	local status = P.Status
	setText(status:FindFirstChild("Ping"), ServerStatus.pingText(ping))
	local pingLabel = status:FindFirstChild("Ping") :: TextLabel?
	if pingLabel ~= nil then
		pingLabel.TextColor3 = level(ping, ServerStatus.pingLevel, colors.Grey)
	end
	setText(status:FindFirstChild("Fps"), ServerStatus.fpsText(fps))
	local fpsLabel = status:FindFirstChild("Fps") :: TextLabel?
	if fpsLabel ~= nil then
		fpsLabel.TextColor3 = level(fps, ServerStatus.fpsLevel, colors.Green)
	end
	setText(status:FindFirstChild("Version"), ServerStatus.versionText(game.PlaceVersion, nil))
	if not st.RegionAsked then
		st.RegionAsked = true
		local region = ReplicatedStorage:GetAttribute("ServerRegion")
		if type(region) == "string" and region ~= "" then
			setText(status:FindFirstChild("Region"), ServerStatus.regionText(region))
		elseif player ~= nil then
			task.spawn(function()
				local ok, code = pcall(function()
					return LocalizationService:GetCountryRegionForPlayerAsync(player)
				end)
				if not self._destroyed then
					setText(status:FindFirstChild("Region"), if ok and type(code) == "string" then ServerStatus.regionText(code) else "")
				end
			end)
		end
	end
end

function Binder._render(self: any)
	local P = self.P
	local V = self.V
	local t = self._t
	local phone = self._mode == "Phone"
	local lift = self._lift or 0
	local chrome = V.Chrome.V
	local inView = self._view ~= nil

	-- the page: scroll, fade, close shrink (M1, M4, M5, M10, M13)
	local page = V.Page.V
	P.Page.Position = UDim2.new(0.5, 0, 0.5, -lift)
	P.PageScale.Scale = V.PageScale.V
	P.Content.Position = UDim2.new(0.5, -V.ScrollX.V, 0.5, -V.ScrollY.V)
	P.Page.Visible = page > 0.002
	for _, sec in self._sections do
		local a = sec.TitleA.V * page
		applyFade(sec.Fade, a)
		local punch = 1 + 0.1 * sec.TitlePunch.V
		for _, label in { sec.Title, sec.Shadow } do
			if label ~= nil then
				local base = label:GetAttribute("BaseTextSize")
				if type(base) == "number" then
					local size = base * punch
					if label.TextSize ~= size then
						label.TextSize = size
					end
				end
			end
		end
		for _, card in sec.Cards do
			self:_renderCard(card, page, t)
		end
	end
	-- the bracket draws down from its top (D10)
	local grow = math.clamp(V.Bracket.V, 0, 1)
	local rest = self._rest.Bracket
	P.Bracket.Size = UDim2.new(rest.Size.X.Scale, 0, rest.Size.Y.Scale * grow, 0)
	P.Bracket.Position = UDim2.new(rest.Position.X.Scale, 0, rest.Position.Y.Scale - rest.Size.Y.Scale * (1 - grow) / 2, 0)
	P.BracketArt.Size = UDim2.fromScale(1, if grow > 0.001 then 1 / grow else 1)
	P.BracketArt.Position = UDim2.fromScale(0.5, if grow > 0.001 then 0.5 / grow else 0.5)
	P.Bracket.Visible = grow > 0.002 and not phone

	-- the fixed parts (M1, M15, M17)
	local fixed = V.Fixed.V * chrome
	applyFade(self._fadeFixed, fixed)
	P.Fixed.Visible = fixed > 0.002
	local gemsRest = self._rest.Gems
	if not phone then
		P.Gems.Position = gemsRest.Position + UDim2.fromOffset(0, V.GemY.V - lift)
		P.Back.Position = self._rest.Back.Position + UDim2.fromOffset(0, -lift)
		P.Status.Position = self._rest.Status.Position + UDim2.fromOffset(0, -lift)
	end
	local backScale = (self._backPhoneScale or 1) * V.Close.V * (1 + (T.Small.CloseHover - 1) * V.CloseHover.V)
		* (1 - (1 - T.Small.PressLow) * Motion.pulse(V.ClosePress.V))
	P.Back.Size = scaledSize(self._backBase or self._rest.Back.Size, math.max(0.001, backScale))
	P.Plus.Size = scaledSize(self._plusBase, (1 + (T.Small.PlusHover - 1) * V.PlusHover.V + (T.NotEnough.PlusScale - 1) * V.PlusPulse.V)
		* (1 - (1 - T.Small.PressLow) * Motion.pulse(V.PlusPress.V)))
	P.GemsAmountScale.Scale = 1 + (T.Bought.CountDown.Punch - 1) * V.GemPunch.V
	setVisible(P.Status, not phone and V.Status.V > 0.01)
	if self._gemsDur ~= nil then
		local u = if self._gemsDur <= 0 then 1 else math.clamp((t - self._gemsT0) / self._gemsDur, 0, 1)
		self._gemsShown = math.floor(self._gemsFrom + (self._gemsTo - self._gemsFrom) * Ease.outQuad(u) + 0.5)
		if u >= 1 then
			self._gemsDur = nil
			self._gemsShown = self._gemsTo
		end
	end
	self:_setGemsText(self._gemsShown)

	-- the view (M5-M12, M17): the panel slides from the left, the banner from the right; both step aside while dragging
	local pack = V.Pack.V
	P.Detail.Visible = pack > 0.002
	if pack > 0.002 then
		local aside = T.Chrome.Slide * (1 - chrome)
		local alpha = chrome
		local v = self._view
		local panelBase = if v ~= nil and v.PanelBase ~= nil then v.PanelBase else Vector2.new(26.4 + 381 / 2, 349 + 285 / 2)
		P.Panel.Position = UDim2.fromOffset(panelBase.X + V.PanelX.V * (if phone then 0.5 else 1) - aside, panelBase.Y - (if phone then 0 else lift))
		applyFade(self._fadePanel, alpha)
		if v ~= nil then
			for _, row in v.Rows do
				local x = row.Rim.X + 293.76 / 2 + T.Row.Push * row.Push.V + T.RowHover.Nudge * row.Hover.V
				row.Btn.Position = UDim2.fromOffset(x, row.Rim.Y + 68.16 / 2 - T.View.Rows.Drop * (1 - row.Drop.V))
				local rs = 1 - 0.04 * Motion.pulse(row.Press.V)
				row.Btn.Size = UDim2.fromOffset(293.76 * rs, 68.16 * rs)
				applyFade(row.Fade, row.Drop.V * alpha)
				local outline = row.Outline :: ImageLabel?
				if outline ~= nil then
					outline.ImageTransparency = 1 - row.Sel.V * row.Drop.V * alpha
					local g = 1 + T.Row.Glow * row.Glow.V
					outline.ImageColor3 = Color3.new(math.min(1, g), math.min(1, g), math.min(1, g))
				end
			end
		end
		local bannerBase = self._bannerBase or Vector2.new(960, 540)
		P.Banner.Position = UDim2.fromOffset(bannerBase.X + V.BannerX.V * (if phone then 0.5 else 1) + aside, bannerBase.Y - (if phone then 0 else lift))
		applyFade(self._fadeBanner, alpha)
		-- PURCHASE: pop in, hover x1.05 + shine, press, shake, fold away when OWNED (M11, M12, M14)
		local shake = 0
		if V.BuyShake.V > 0 and V.BuyShake.V < 1 then
			local p = V.BuyShake.V
			shake = math.sin(p * math.pi * 2 * T.NotEnough.Cycles) * T.NotEnough.Amp * (1 - p)
		end
		local buyRest = UDim2.fromScale((1579.8 + 261.1 / 2) / 1920, (593 + 62.4 / 2) / 1080)
		P.Buy.Position = buyRest + UDim2.fromOffset(shake, 0)
		local bs = (0.85 + 0.15 * V.BuyPop.V) * (1 + (T.Buy.HoverScale - 1) * V.BuyHover.V)
			* (1 - 0.07 * Motion.pulse(V.BuyPress.V)) * (1 - V.BuyGone.V)
		P.Buy.Size = scaledSize(self._buyBase, math.max(0.001, bs))
		local canBuy = v ~= nil and v.CanBuy == true
		P.Buy.Visible = canBuy or V.BuyGone.V < 0.999 and v ~= nil and v.Owned == true
		local buyAlpha = math.min(1, V.BuyPop.V * 1.5) * (1 - V.BuyGone.V) * alpha
		for _, part in { P.Buy:FindFirstChild("Art"), P.BuyLabel } do
			if part ~= nil then
				if part:IsA("ImageLabel") then
					part.ImageTransparency = 1 - buyAlpha
				elseif part:IsA("TextLabel") then
					part.TextTransparency = 1 - buyAlpha
					local st = part:FindFirstChildOfClass("UIStroke")
					if st ~= nil then
						st.Transparency = 1 - buyAlpha
					end
				end
			end
		end
		P.Buy.Active = canBuy and chrome > 0.5
		local shineAt = self._buyShineAt
		if CardShine ~= nil and shineAt ~= nil then
			local u = (t - shineAt) / T.Buy.Shine
			if u >= 0 and u <= 1 and buyAlpha > 0.5 then
				P.BuyShine.Visible = true
				local band = P.BuyShine:FindFirstChildOfClass("UIGradient")
				if band ~= nil then
					band.Offset = Vector2.new(-1 + 2 * u, 0)
				end
			else
				P.BuyShine.Visible = false
				if u > 1 then
					self._buyShineAt = nil
				end
			end
		else
			P.BuyShine.Visible = false
		end
		local owned = V.Owned.V
		P.Owned.Visible = owned > 0.002
		P.Owned.TextTransparency = 1 - owned * alpha
		local ost = P.Owned:FindFirstChildOfClass("UIStroke")
		if ost ~= nil then
			ost.Transparency = 1 - owned * alpha
		end
		P.Owned.Rotation = 0
		local ownedScale = P.Owned:FindFirstChild("Pose") :: UIScale?
		if ownedScale == nil then
			ownedScale = Instance.new("UIScale")
			ownedScale.Name = "Pose"
			ownedScale.Parent = P.Owned
		end
		(ownedScale :: UIScale).Scale = T.Bought.Owned.From - (T.Bought.Owned.From - 1) * owned
		P.SoldOut.TextTransparency = 1 - alpha
		for _, part in { P.Panel, P.Banner } do
			part.Visible = (part ~= P.Panel or (v ~= nil and v.Kind == "Pack") or V.PanelX.V > T.View.Panel.From + 1)
		end
	end
	if not inView then
		P.Buy.Active = false
	end

	-- the confirm pop-up and the dim
	local popA = V.PopA.V
	applyFade(self._fadeConfirm, popA)
	P.ConfirmScale.Scale = (if phone then 0.62 else 1) * V.PopScale.V
	P.ConfirmBuy.Size = scaledSize(self._confirmBuyBase, 1 - 0.07 * Motion.pulse(V.PopPress.V))
	local dimShow = P.Dim:GetAttribute("ShowTransparency")
	local dimT = if type(dimShow) == "number" then dimShow else 0.35
	P.Dim.BackgroundTransparency = 1 - (1 - dimT) * V.Dim.V

	-- the toast
	if self._toast ~= nil then
		applyFade(self._fadeToast, V.ToastA.V)
		local rest = self._rest.Toast
		P.Toast.Position = rest.Position + UDim2.fromOffset(0, V.ToastY.V - (if phone then 0 else lift))
		if t - self._toast.T0 > T.Toast.In + T.Toast.Hold + T.Toast.Out + 0.05 then
			self._toast = nil
			P.Toast.Visible = false
		end
	end

	-- splats, flying gems, need texts
	self:_renderFx(t)
end

function Binder._renderCard(self: any, card: any, page: number, t: number)
	local phone = self._mode == "Phone"
	local x = if phone then card.PhoneX else card.X
	local y = if phone then card.PhoneY else card.Y
	card.Btn.Position = UDim2.fromOffset(x, y - T.Open.Cards.Drop * (1 - card.Drop.V) + T.View.CardsOut.Drop * card.Out.V)
	local press = Motion.pulse(card.Press.V)
	local scale = (1 - (if card.Wide then T.Press.WideSquash else T.Press.Squash) * press)
		* (T.Open.Cards.From + (1 - T.Open.Cards.From) * card.Drop.V) * (1 - 0.04 * card.Out.V)
	if card.Wide then
		scale *= 1 + (T.Hover.WideScale - 1) * card.Hover.V
	else
		card.Pose.Rotation = T.Hover.Tilt * card.Hover.V
	end
	if card.Scale ~= nil then
		card.Scale.Scale = scale
	end
	local alpha = card.Drop.V * (1 - card.Out.V) * page
	applyFade(card.Fade, alpha)
	card.Btn.ZIndex = if card.Hover.V > 0.01 or (card.Press.V > 0 and card.Press.V < 1) then 5 else 1
	local frame = card.Frame
	if frame ~= nil then
		if frame:IsA("ImageLabel") then
			frame.ImageTransparency = 1 - card.FrameA.V * alpha
		else
			local border = frame:FindFirstChild("Border") :: UIStroke?
			if border ~= nil then
				border.Transparency = 1 - card.FrameA.V * alpha
			end
		end
	end
	if card.Stock ~= nil then
		local s = card.Stock:FindFirstChild("Pose") :: UIScale?
		if s == nil then
			s = Instance.new("UIScale")
			s.Name = "Pose"
			s.Parent = card.Stock
		end
		(s :: UIScale).Scale = 1 + (T.Stock.Punch - 1) * card.StockPunch.V
	end
	if card.Shine ~= nil and CardShine ~= nil then
		local on = card.Legendary == true and alpha > 0.95
		CardShine.step(card.Shine, t - self._shineT0 - T.Shine.Stagger * ((card.Index or 1) - 1), on)
	end
	card.Btn.Active = alpha > 0.5 and self._view == nil
end

function Binder._renderFx(self: any, t: number)
	if #self._fx == 0 then
		return
	end
	local keep = {}
	local sp = T.Splat
	local g = T.Bought.Gems
	for _, fx in self._fx do
		local age = t - fx.T0
		local alive = true
		if fx.Kind == "Splat" then
			local inst = fx.Inst :: ImageLabel
			local scale: number
			local a = 1
			if age < sp.Up then
				scale = 0.2 + (sp.Pop - 0.2) * Ease.outQuad(age / sp.Up)
			elseif age < sp.Up + sp.Down then
				scale = sp.Pop + (1 - sp.Pop) * Ease.inQuad((age - sp.Up) / sp.Down)
			elseif age < sp.Up + sp.Down + sp.Hold then
				scale = 1
			else
				local u = (age - sp.Up - sp.Down - sp.Hold) / sp.Dry
				scale = 1 - 0.15 * u
				a = 1 - u
				alive = u < 1
			end
			fx.Scale.Scale = scale
			inst.ImageTransparency = 1 - math.clamp(a, 0, 1)
		elseif fx.Kind == "Gem" then
			local inst = fx.Inst :: ImageLabel
			if age < 0 then
				inst.Visible = false
			else
				local u = math.clamp(age / g.Time, 0, 1)
				local e = Ease.inOutCubic(u)
				local p = fx.From:Lerp(fx.To, e) - Vector2.new(0, math.sin(math.pi * u) * g.Lift)
				inst.Visible = u < 1
				inst.Position = UDim2.fromOffset(p.X, p.Y)
				local s = g.Size * (1 - (1 - g.EndScale) * u)
				inst.Size = UDim2.fromOffset(s, s)
				alive = u < 1
			end
		elseif fx.Kind == "Need" then
			local inst = fx.Inst :: TextLabel
			local u = math.clamp(age / T.NotEnough.Float, 0, 1)
			local p = fx.At - Vector2.new(0, T.NotEnough.Rise * Ease.outCubic(u))
			inst.Position = UDim2.fromOffset(p.X, p.Y)
			local a = math.min(1, u * 6) * (1 - math.max(0, (u - 0.6) / 0.4))
			inst.TextTransparency = 1 - a
			local st = inst:FindFirstChildOfClass("UIStroke")
			if st ~= nil then
				st.Transparency = 1 - a
			end
			alive = u < 1
		end
		if alive then
			table.insert(keep, fx)
		elseif fx.Inst ~= nil then
			fx.Inst:Destroy()
		end
	end
	self._fx = keep
end

------------------------------------------------------------------------------------------------
-- inspection (specs, DevBridge) and clean-up
------------------------------------------------------------------------------------------------

function Binder.Inspect(self: any): { [string]: any }
	local sections = {}
	for _, sec in self._sections do
		local cards = {}
		for _, card in sec.Cards do
			table.insert(cards, {
				Key = card.Key, Kind = card.Kind, Name = card.Data.Name, Price = card.Data.Price and card.Data.Price.Text,
				State = card.Data.Price and card.Data.Price.State, Hover = card.Hover.V, Drop = card.Drop.V, Out = card.Out.V,
				X = card.X, Y = card.Y, Wide = card.Wide, Stock = card.StockText,
			})
		end
		table.insert(sections, { Id = sec.Id, Title = sec.Data.Title, Y0 = sec.Y0, H = sec.H, Shown = sec.Shown, Cards = cards })
	end
	local v = self._view
	local rows = {}
	if v ~= nil then
		for _, row in v.Rows do
			table.insert(rows, { Index = row.Index, Name = row.Item.Name, Push = row.Push.V, Sel = row.Sel.V })
		end
	end
	return {
		Design = "New",
		Version = self.Gui:GetAttribute("Version"),
		Shown = self._shown,
		Closing = self._closing,
		IntroPlayed = self._introPlayed,
		Mode = self._mode,
		Device = self._device,
		Fit = self._fit,
		Lift = self._lift,
		Sections = sections,
		Scroll = { Index = self._scrollIndex, Y = self.V.ScrollY.V, X = self.V.ScrollX.V },
		View = if v ~= nil then { Key = v.Key, Kind = v.Kind, Row = v.Row, Rows = rows, CanBuy = v.CanBuy, Owned = v.Owned, SoldOut = v.SoldOut } else nil,
		Pop = if self._pop ~= nil then { Key = self._pop.Key } else nil,
		Chrome = self.V.Chrome.V,
		Gems = self._gemsShown,
		Waiting = self._waiting,
		Fx = #self._fx,
		Calls = table.clone(self._calls),
		Toast = if self._toast ~= nil then self.P.ToastLabel.Text else nil,
		Values = {
			Page = self.V.Page.V, Fixed = self.V.Fixed.V, Pack = self.V.Pack.V, PanelX = self.V.PanelX.V, BannerX = self.V.BannerX.V,
			BuyPop = self.V.BuyPop.V, Owned = self.V.Owned.V, BuyGone = self.V.BuyGone.V, Bracket = self.V.Bracket.V,
		},
		Showcase = self:_sc("Inspect"),
		T = self._t,
	}
end

function Binder.Destroy(self: any)
	if self._destroyed then
		return
	end
	self._destroyed = true
	self:_dropShowcase()
	self:_bindPad(false)
	for _, c in self._connections do
		c:Disconnect()
	end
	table.clear(self._connections)
	self:_clearPage()
	for _, fx in self._fx do
		if fx.Inst ~= nil then
			fx.Inst:Destroy()
		end
	end
	table.clear(self._fx)
	if self._noRing ~= nil then
		self._noRing:Destroy()
	end
end

return ShopNew
