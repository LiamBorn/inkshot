--!strict
--[[
	CrateOpenScreen — the opener's crate frame (Lobby Minimal, 2026-10-29; plan reference/lobby_minimal/screens/crates/
	NOTES.md, every ★ pick C1-C16; build record reference/lobby_minimal/build/crates/CHANGES.md). Binds
	StarterGui.UI.CrateOpenScreen (Version "CrateMinimal", built by build/crates/code/template_crates.lua with MinimalKit).
	CrateController drives it; InventoryController opens it from the Inventory's Open ×N (CrateHandoff "Frame").

	What it shows (the user's rules: all crates of one opening together, no Mythic yet, duplicates refund half the
	crate's value, no pity):
	  * a 1 s build-up: the crate picture, three quiet K5 thumps, "Opening 5 Koi Crates", Skip (C5);
	  * one card per item, lowest rarity first (C6), 260 ms apart (160 ms for 6-10, C8), K10 each; rarity is only the
	    3 px edge + label; a duplicate shows "Duplicate + coins" (C12); a Legendary gets a 300 ms beat and one K5
	    press, nothing else (C7);
	  * a summary line, the coin chip counting the refunds (K8), Open ×N again (what's left, C10) and Done (default
	    focus).
	  Tap / Space / A = next; Skip / Back / B = everything at once, then the summary (never cancels, C9); on the
	  summary Back = Done. Summary buttons ignore presses for Model.Guard s.

	  CrateOpenScreen.bind(gui, actions) -> Binder      actions = { Done: () -> (), Again: (n) -> (boolean, string?) }
	  binder:Begin(info) -> number      info = { Data = CrateShow Data, CrateId?, Left, Coins, Gems?, Balance? }; (re)starts the
	                                    frame; returns seconds until the summary
	  binder:Wait(info)                 the frame without results yet (the build-up holds; info = { CrateId, Count, Left,
	                                    Coins, Gems? }); Begin follows when the CrateShow comes
	  binder:Next() / :All() / :Back() -> boolean (true = handled) / :Deny(text) / :Close() -> seconds (K2)
	  binder:Step(dt)   binder:Reset()   binder:GetDefault() -> GuiObject?   binder:Inspect()   binder:Destroy()
	  binder:SetInput(kind)  ("Keyboard" | "Gamepad" | "Touch": the key hints)
	Every motion runs on the binder's own clock (Step), so specs are deterministic. Runtime pieces carry the kit's
	"MinimalRuntime" attribute; the template is never written.
]]

local ContextActionService = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")

local Controllers = script.Parent.Parent
local Client = Controllers.Parent
local Kit = require(Client.UI.MinimalKit) :: any
local Model = require(script.Parent.CrateOpenModel)

local Style = Kit.Style
local C = Style.Color

local Screen = {}
Screen.Version = "CrateMinimal"
Screen.KeysAction = "CrateFrameKeys"
Screen.KeysPriority = Enum.ContextActionPriority.High.Value + 50
Screen.SendTimeout = 10 -- s an "Open again" waits for its results before the button comes back

local uiFx: any = nil
local function sound(name: string)
	if uiFx == nil then
		local ok, mod = pcall(function()
			return require(Client.UI.UiFx) :: any
		end)
		uiFx = if ok then mod else false
	end
	if uiFx then
		pcall(uiFx.PlaySound, (uiFx.Sounds :: any)[name])
	end
end

local weaponModels: any = nil
local function gunIcon(holder: GuiObject, itemId: string, skinId: string): Instance?
	if weaponModels == nil then
		local ok, mod = pcall(function()
			return require(Controllers.LobbyController.WeaponModels) :: any
		end)
		weaponModels = if ok then mod else false
	end
	if not weaponModels then
		return nil
	end
	local ok, viewport = pcall(weaponModels.icon, holder, itemId, skinId)
	if ok and viewport ~= nil then
		Kit.mark(viewport)
		return viewport
	end
	return nil
end

local function need(root: Instance, path: string): any
	local node: Instance? = root
	for _, part in string.split(path, ".") do
		node = if node ~= nil then node:FindFirstChild(part) else nil
	end
	if node == nil then
		error("CrateOpenScreen: the template has no " .. path, 0)
	end
	return node
end

-- a button re-placed at another size: its Row and Ring follow (as Kit.layoutShell does for Back)
local function placeButton(btn: GuiObject, x: number, y: number, w: number, h: number)
	Kit.place(btn, x, y, w, h)
	local row = btn:FindFirstChild("Row")
	if row then
		Kit.place(row, 0, 0, w, h)
	end
	local ring = btn:FindFirstChild("Ring")
	if ring then
		Kit.place(ring, -5, -5, w + 10, h + 10)
	end
end

local function setLabel(btn: Instance, text: string)
	local row = btn:FindFirstChild("Row")
	local label = row and row:FindFirstChild("Label")
	if label then
		Kit.setText(label, text)
		label.Visible = text ~= ""
	end
end

-- a fade + rise group whose resting place follows the layout (Kit.reveal keeps the first Position)
local function group(m: any, obj: GuiObject, rise: number?): any
	local r = rise or Style.Motion.K1.Rise
	local a, y = m:val(0), m:val(r)
	local fader = Kit.fader(obj)
	local g: any = { Obj = obj, Base = obj.Position, Shown = false }
	function g.Show(_: any, delay: number?)
		g.Shown = true
		fader:Refresh()
		fader:Apply(a.V)
		a:to(1, Style.Motion.K1.Content, "outCubic", delay or 0)
		y:to(0, Style.Motion.K1.Content, "outCubic", delay or 0)
	end
	function g.Hide(_: any, delay: number?)
		g.Shown = false
		a:to(0, Style.Motion.K2.Content, "inCubic", delay or 0)
		y:to(Style.Motion.K2.Drop, Style.Motion.K2.Content, "inCubic", delay or 0)
	end
	function g.Set(_: any, on: boolean)
		g.Shown = on
		a:set(if on then 1 else 0)
		y:set(if on then 0 else r)
		fader:Refresh()
		fader:Apply(a.V)
		obj.Visible = on
	end
	function g.Rebase(_: any)
		g.Base = obj.Position
	end
	function g.Refresh(_: any)
		fader:Refresh()
	end
	function g.Alpha(_: any): number
		return a.V
	end
	m:each(function()
		obj.Visible = a.V > 0.001
		fader:Apply(a.V)
		obj.Position = g.Base + UDim2.fromOffset(0, y.V)
	end)
	return g
end

------------------------------------------------------------------------------------------------
-- Binder
------------------------------------------------------------------------------------------------

local Binder = {}
Binder.__index = Binder

export type Actions = {
	Done: () -> (),
	Again: (n: number) -> (boolean, string?),
}

local HINTS = {
	Show = {
		{ Keys = { "Backspace" }, Pad = { "B" }, Label = "Skip" },
		{ Keys = { "Space" }, Pad = { "A" }, Label = "Next" },
	},
	Summary = {
		{ Keys = { "Backspace" }, Pad = { "B" }, Label = "Back" },
		{ Keys = { "Enter" }, Pad = { "A" }, Label = "Done" },
	},
}

function Screen.design(gui: Instance?): string?
	if gui == nil then
		return nil
	end
	return if gui:GetAttribute("Version") == Screen.Version and gui:FindFirstChild("Minimal") ~= nil then "Minimal" else nil
end

-- the template's parts (errors with the missing path) and the kit Shell table over the existing tree
function Screen.refs(gui: Instance): (any, any)
	local root = need(gui, "Minimal")
	local canvas = need(root, "Canvas")
	local shellRoot = need(canvas, "Shell")
	local content = need(shellRoot, "Content")
	local refs = {
		Root = root,
		Canvas = canvas,
		Content = content,
		Tap = need(content, "Tap"),
		Build = need(content, "Build"),
		Crate = need(content, "Build.Crate"),
		BuildLine = need(content, "Build.Line"),
		Cards = need(content, "Cards"),
		Line = need(content, "Line"),
		Row = need(content, "Row"),
		Again = need(content, "Row.Again"),
		Done = need(content, "Row.Done"),
		SkipRow = need(content, "SkipRow"),
		Skip = need(content, "SkipRow.Skip"),
		Card = need(content, "Templates.Card"),
		Templates = need(content, "Templates"),
	}
	local shell = {
		Root = shellRoot,
		Top = need(shellRoot, "Top"),
		Back = need(shellRoot, "Top.Back"),
		Title = need(shellRoot, "Top.Title"),
		Tabs = nil,
		Currency = need(shellRoot, "Top.Currency"),
		Coins = need(shellRoot, "Top.Currency.Coins.Amount"),
		Gems = need(shellRoot, "Top.Currency.Gems.Amount"),
		Divider = need(shellRoot, "Divider"),
		Content = content,
		Foot = need(shellRoot, "Foot"),
		Mode = "Desktop",
	}
	return refs, shell
end

-- The screen's layout (BUILD_CONTRACT "Layout(refs, mode)"): the template builder calls it with "Desktop", the binder
-- again from the kit's fit (phone) and whenever the card count changes. Cards are the binder's (Screen.placeCard).
function Screen.layout(refs: any, shell: any, mode: string, n: number, againVisible: boolean): Model.Layout
	Kit.layoutShell(shell, mode)
	local L = Model.layout(n, mode)
	for _, name in { "Tap", "Build", "Cards" } do
		Kit.place(refs[name], 0, 0, L.W, L.H)
	end
	Kit.place(refs.Crate, L.Crate.X, L.Crate.Y, L.Crate.W, L.Crate.H)
	Kit.place(refs.BuildLine, L.CrateLine.X, L.CrateLine.Y, L.CrateLine.W, L.CrateLine.H)
	Kit.place(refs.Line, L.Line.X, L.Line.Y, L.Line.W, L.Line.H)
	Kit.place(refs.Row, L.Row.X, L.Row.Y, L.Row.W, L.Row.H)
	Kit.place(refs.SkipRow, L.Row.X, L.Row.Y, L.Row.W, L.Row.H)
	placeButton(refs.Skip, (L.W - 120) / 2, 4, 120, 48)
	local total = L.DoneW + (if againVisible then L.AgainW + L.Gap else 0)
	local x0 = (L.W - total) / 2
	if againVisible then
		placeButton(refs.Again, x0, 4, L.AgainW, 48)
		x0 += L.AgainW + L.Gap
	end
	placeButton(refs.Done, x0, 0, L.DoneW, 56)
	return L
end

function Screen.bind(gui: ScreenGui, actions: Actions): any
	local refs, shell = Screen.refs(gui)
	local root, canvas = refs.Root, refs.Canvas
	local m = Kit.motion()
	local self: any = setmetatable({}, Binder)
	self.Gui = gui
	self._actions = actions
	self._m = m
	self._p = refs
	self._shell = shell
	local p = self._p
	p.Templates.Visible = false
	self._gen = 0
	self._phase = "Idle"
	self._items = {}
	self._slots = {}
	self._info = nil
	self._plan = nil
	self._summaryAt = nil
	self._sending = nil
	self._notice = nil
	self._mode = "Desktop"
	self._layoutN = 5
	self._kind = "Keyboard"
	self._hintSet = ""
	self._keysBound = false
	self._shown = false
	self._conns = {}
	self._count = Kit.fxCount(m, self._shell.Coins, 0)
	self._blur = Kit.blur(m)
	self._thump = m:val(0)
	self._fx = {
		Back = Kit.fxButton(m, self._shell.Back),
		Skip = Kit.fxButton(m, p.Skip),
		Again = Kit.fxButton(m, p.Again),
		Done = Kit.fxButton(m, p.Done),
	}
	self._groups = {
		Build = group(m, p.Build),
		Skip = group(m, p.SkipRow, 8),
		Line = group(m, p.Line, 8),
		Row = group(m, p.Row),
	}
	local crate = p.Crate :: GuiObject
	local crateScale = crate:FindFirstChild("Pose") :: UIScale?
	m:each(function()
		if crateScale then
			crateScale.Scale = 1 - (1 - Style.Motion.K5.Scale) * self._thump.V
		end
		self:_stepSlots()
	end)
	local function wire(button: GuiButton, fx: any, fn: () -> (), cue: any?)
		local handle = Kit.wire(button, fn, {
			Sound = cue,
			OnHover = function(on: boolean)
				fx:Hover(on)
			end,
			OnFocus = function(on: boolean)
				fx:Focus(on)
			end,
		})
		table.insert(self._conns, handle)
	end
	wire(self._shell.Back, self._fx.Back, function()
		self._fx.Back:Press()
		self:Back()
	end, "UiBack")
	wire(p.Skip, self._fx.Skip, function()
		self._fx.Skip:Press()
		self:All()
	end)
	wire(p.Again, self._fx.Again, function()
		self:_again()
	end)
	wire(p.Done, self._fx.Done, function()
		self:_done()
	end, "UiConfirm")
	table.insert(self._conns, Kit.wire(p.Tap, function()
		self:Next()
	end, { Sound = false }))
	p.Again.NextSelectionRight = p.Done
	p.Done.NextSelectionLeft = p.Again
	p.Again.NextSelectionLeft = p.Again
	p.Done.NextSelectionRight = p.Done
	if RunService:IsRunning() then
		self._kind = Kit.inputKind()
		table.insert(self._conns, Kit.onInputKind(function(kind: string)
			self:SetInput(kind)
		end))
	end
	self._fit = Kit.fit(root, canvas, function(mode: string)
		self:_layout(mode)
	end)
	self:_layout(self._fit.Mode)
	self:Reset()
	return self
end

------------------------------------------------------------------------------------------------
-- Layout (desktop / phone; Model.layout holds the boxes)
------------------------------------------------------------------------------------------------

-- a card's parts by name (the template card or a runtime copy)
function Screen.cardRefs(card: Instance): any
	local up = need(card, "Up")
	local down = need(card, "Down")
	local rarity = need(up, "Rarity")
	local dupe = need(up, "Dupe")
	return {
		Card = card,
		Up = up,
		Down = down,
		Edge = need(card, "Edge"),
		Stroke = card:FindFirstChildOfClass("UIStroke"),
		Pose = card:FindFirstChild("Pose"),
		Flip = up:FindFirstChild("Flip"),
		Mark = need(down, "Mark"),
		Rarity = rarity,
		Dot = need(rarity, "Dot"),
		RarityLabel = need(rarity, "Label"),
		Picture = need(up, "Picture"),
		Name = need(up, "Name"),
		Gun = need(up, "Gun"),
		New = need(up, "New"),
		Dupe = dupe,
		DupeLabel = need(dupe, "Label"),
		DupeCoin = need(dupe, "Coin"),
		DupeAmount = need(dupe, "Amount"),
	}
end

-- a card's parts for its box (Model.layout's Cards / Dims); the binder and the template builder
function Screen.placeCard(slot: any, box: Model.Box, d: Model.Dims, phone: boolean)
	local card = slot.Card
	local w, h = box.W, box.H
	Kit.place(card, box.X, box.Y, w, h)
	local inner = w - d.Pad * 2
	Kit.place(slot.Edge, 10, 0, w - 20, 3)
	local ring = card:FindFirstChild("Ring")
	if ring then
		Kit.place(ring, -5, -5, w + 10, h + 10)
	end
	Kit.place(slot.Down, 0, 0, w, h)
	local ms = if phone then 28 else 36
	Kit.place(slot.Mark, (w - ms) / 2, (h - ms) / 2, ms, ms)
	Kit.place(slot.Up, 0, 0, w, h)
	Kit.place(slot.Rarity, d.Pad, d.Label, inner, 16)
	Kit.place(slot.Dot, 0, 4, 8, 8)
	Kit.place(slot.RarityLabel, 16, 0, inner - 16, 16)
	Kit.place(slot.Picture, d.Pad, d.PicTop, inner, d.PicH)
	Kit.place(slot.Name, d.Pad, d.Name, inner, math.ceil(d.NameSize * 1.3))
	slot.Name.TextSize = d.NameSize
	Kit.place(slot.Gun, d.Pad, d.Gun, inner, 20)
	local chipW = 52
	Kit.place(slot.New, d.Pad, d.Status, chipW, d.StatusH)
	local newLabel = slot.New:FindFirstChild("Label")
	if newLabel then
		Kit.place(newLabel, 10, 0, chipW - 18, d.StatusH)
	end
	Kit.place(slot.Dupe, d.Pad, d.Status, inner, d.StatusH)
	local short = phone and w < 200
	local labelW = if short then 40 else 74
	Kit.setText(slot.DupeLabel, if short then "Dupe" else "Duplicate")
	Kit.place(slot.DupeLabel, 0, 0, labelW, d.StatusH)
	Kit.place(slot.DupeCoin, labelW + 6, (d.StatusH - 20) / 2, 20, 20)
	Kit.place(slot.DupeAmount, labelW + 32, 0, inner - labelW - 32, d.StatusH)
end

function Binder._layout(self: any, mode: string)
	self._mode = mode
	local L = Screen.layout(self._p, self._shell, mode, self._layoutN, self._p.Again.Visible)
	local phone = mode == "Phone"
	for i, slot in self._slots do
		local box = L.Cards[i]
		if box then
			Screen.placeCard(slot, box, L.Dims, phone)
			slot.Base = slot.Card.Position
		end
	end
	for _, g in self._groups do
		g:Rebase()
	end
	for _, fx in self._fx do
		fx:Rebase()
	end
	-- the summary line is per mode (a phone drops "Best" for 6+ crates)
	if self._phase == "Summary" and self._notice == nil and self._info ~= nil and #self._items > 0 then
		Kit.setText(self._p.Line, Model.summary(self._items, self._info.CrateId, self._info.Left, mode == "Phone"))
	end
end

------------------------------------------------------------------------------------------------
-- Cards
------------------------------------------------------------------------------------------------

function Binder._clearCards(self: any)
	for _, slot in self._slots do
		slot.Card:Destroy()
	end
	self._slots = {}
end

function Binder._makeCard(self: any, index: number, item: Model.Item): any
	local m = self._m
	local card = self._p.Card:Clone() :: Frame
	card.Name = "Card_" .. index
	card.Visible = false
	Kit.mark(card)
	local slot: any = Screen.cardRefs(card)
	slot.Item = item
	slot.A = m:val(0)
	slot.Y = m:val(Style.Motion.K1.Rise)
	slot.F = m:val(0)
	slot.S = m:val(1)
	slot.P = m:val(0)
	slot.Flipped = false
	slot.Base = card.Position
	local up, down, edge = slot.Up, slot.Down, slot.Edge
	local colour = Style.rarity(item.Rarity)
	edge.BackgroundColor3 = colour
	edge.Visible = true
	slot.Dot.BackgroundColor3 = colour
	slot.RarityLabel.TextColor3 = colour
	Kit.setText(slot.RarityLabel, string.upper(item.Rarity))
	Kit.setText(slot.Name, item.Name)
	Kit.setText(slot.Gun, item.Gun)
	slot.New.Visible = not item.Dupe
	slot.Dupe.Visible = item.Dupe
	Kit.setText(slot.DupeAmount, "+" .. Model.fmt(item.Refund))
	card.Parent = self._p.Cards
	gunIcon(slot.Picture, item.ItemId, item.SkinId)
	slot.UpFade = Kit.fader(up)
	slot.DownFade = Kit.fader(down)
	return slot
end

function Binder._stepSlots(self: any)
	local lineT = Style.LineTransparency
	for _, s in self._slots do
		local a = s.A.V
		local f = s.F.V
		local card = s.Card
		card.Visible = a > 0.001
		if not card.Visible then
			continue
		end
		card.Position = s.Base + UDim2.fromOffset(0, s.Y.V)
		card.BackgroundTransparency = 1 - a
		if s.Stroke then
			s.Stroke.Transparency = 1 - (1 - lineT) * a
		end
		s.DownFade:Apply(a * (1 - math.clamp(f * 1.34, 0, 1)))
		s.UpFade:Apply(a * f)
		s.Up.Visible = f > 0.001
		s.Edge.BackgroundTransparency = 1 - a * f
		if s.Flip then
			s.Flip.Scale = Style.Motion.K10.From + (1 - Style.Motion.K10.From) * s.S.V
		end
		if s.Pose then
			s.Pose.Scale = 1 - (1 - Style.Motion.K5.Scale) * s.P.V
		end
	end
end

function Binder._slotIn(self: any, slot: any, delay: number)
	slot.A:to(1, Style.Motion.K1.Content, "outCubic", delay)
	slot.Y:to(0, Style.Motion.K1.Content, "outCubic", delay)
end

-- K10 (+ K5 for the Legendary beat)
function Binder._flip(self: any, slot: any, big: boolean, quiet: boolean?)
	if slot.Flipped then
		return
	end
	slot.Flipped = true
	slot.UpFade:Refresh() -- the gun's viewport came after the template copy
	local pop = Style.Motion.K10.Pop
	slot.S:set(0)
	slot.S:to(1, pop, "outCubic")
	slot.F:to(1, pop, "outCubic")
	if big then
		slot.P:to(1, Style.Motion.K5.Down, "outQuad", pop)
		slot.P:to(0, Style.Motion.K5.Up, "outQuad", pop + Style.Motion.K5.Down)
	end
	if not quiet then
		sound(if big then "Confirm" else "Hover")
	end
end

------------------------------------------------------------------------------------------------
-- The sequence (a generation counter cancels what a skip replaces)
------------------------------------------------------------------------------------------------

function Binder._after(self: any, seconds: number, fn: () -> ())
	local gen = self._gen
	self._m:after(seconds, function()
		if self._gen == gen then
			fn()
		end
	end)
end

function Binder._setHints(self: any, which: string)
	local key = which .. ":" .. self._kind
	if self._hintSet == key then
		return
	end
	self._hintSet = key
	Kit.setHints(self._shell, HINTS[which] or HINTS.Show, self._kind)
end

function Binder._bindKeys(self: any, on: boolean)
	if on == self._keysBound or not RunService:IsRunning() or not RunService:IsClient() then
		return
	end
	self._keysBound = on
	if not on then
		pcall(ContextActionService.UnbindAction, ContextActionService, Screen.KeysAction)
		return
	end
	ContextActionService:BindActionAtPriority(Screen.KeysAction, function(_: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		local phase = self._phase
		if phase == "Build" or phase == "Cards" or phase == "Reveal" then
			self:Next()
			return Enum.ContextActionResult.Sink
		end
		if phase == "Summary" and (input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.KeypadEnter) then
			self:_done()
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Screen.KeysPriority, Enum.KeyCode.Space, Enum.KeyCode.Return, Enum.KeyCode.KeypadEnter, Enum.KeyCode.ButtonA)
end

function Binder._fill(self: any, info: any, n: number)
	local crateId = info.CrateId
	Kit.setText(self._shell.Title, Model.title(crateId, n))
	Kit.setText(self._p.BuildLine, Model.buildLine(crateId, n))
	self._p.Crate.Image = Model.crateIcon(crateId)
	Kit.setText(self._shell.Gems, Kit.fmt(info.Gems or 0))
end

function Binder._open(self: any)
	if self._shown then
		return
	end
	self._shown = true
	self._blur:Set(true) -- frame to frame from the Inventory: the lobby is blurred already (no dip)
end

-- (re)starts the frame on a CrateShow Data
function Binder.Begin(self: any, info: any): number
	local data = if type(info) == "table" then info.Data else nil
	local items = Model.items(data)
	if #items == 0 then
		self:Wait(info)
		return Model.Timing.Wait
	end
	self._gen += 1
	self:_clearCards()
	local crateId = if type(info.CrateId) == "string" then info.CrateId elseif type(data.CrateId) == "string" then data.CrateId else nil
	self._info = {
		CrateId = crateId,
		Count = #items,
		Left = math.max(0, math.floor(tonumber(info.Left) or 0)),
		Coins = math.floor(tonumber(info.Coins) or 0),
		Gems = math.floor(tonumber(info.Gems) or 0),
		SessionId = if type(data.SessionId) == "string" then data.SessionId else nil,
		-- (audit 2026-11-14, round 6, client_ui_meta#32) the server's coins after the open (nil = not in its answer)
		Balance = if type(info.Balance) == "number" and info.Balance == info.Balance then math.max(0, math.floor(info.Balance)) else nil,
	}
	self._items = items
	self._plan = Model.plan(items)
	self._summaryAt = nil
	self._sending = nil
	self._notice = nil
	self._fill(self, self._info, #items)
	self._count:Set(self._info.Coins)
	for i, item in items do
		self._slots[i] = self:_makeCard(i, item)
	end
	self._layoutN = #items
	self._p.Again.Visible = false
	self:_layout(self._mode)
	-- the build-up
	self._phase = "Build"
	self:_open()
	self._groups.Line:Set(false)
	self._groups.Row:Set(false)
	self._groups.Skip:Set(false)
	self._groups.Build:Set(false)
	self._groups.Build:Show(0.04)
	self._groups.Skip:Show(0.07)
	self:_setHints("Show")
	self:_bindKeys(true)
	for _, at in self._plan.Thumps do
		self:_after(at, function()
			self._thump:to(1, Style.Motion.K5.Down, "outQuad")
			self._thump:to(0, Style.Motion.K5.Up, "outQuad", Style.Motion.K5.Down)
			sound("Click")
		end)
	end
	self:_after(self._plan.CardsIn, function()
		self:_cardsIn(true)
	end)
	return self._plan.Summary
end

-- the frame before its CrateShow: the build-up holds (no fake cards), then a "saved" note + Done
function Binder.Wait(self: any, info: any)
	self._gen += 1
	self:_clearCards()
	local n = math.clamp(math.floor(tonumber(info and info.Count) or 1), 1, 10)
	self._info = {
		CrateId = if type(info) == "table" then info.CrateId else nil,
		Count = n,
		Left = math.max(0, math.floor(tonumber(info and info.Left) or 0)),
		Coins = math.floor(tonumber(info and info.Coins) or 0),
		Gems = math.floor(tonumber(info and info.Gems) or 0),
	}
	self._items = {}
	self._plan = nil
	self._fill(self, self._info, n)
	self._count:Set(self._info.Coins)
	self._layoutN = n
	self._p.Again.Visible = false
	self:_layout(self._mode)
	self._phase = "Wait"
	self:_open()
	self._groups.Line:Set(false)
	self._groups.Row:Set(false)
	self._groups.Skip:Set(false)
	self._groups.Build:Set(false)
	self._groups.Build:Show(0.04)
	self:_setHints("Summary")
	self:_bindKeys(false)
	self:_after(Model.Timing.Wait, function()
		self._phase = "Summary"
		self._summaryAt = self._m.T
		self._groups.Build:Hide()
		self._p.Line.RichText = true
		self._p.Line.TextColor3 = C.T2
		Kit.setText(self._p.Line, "Your items are saved. You'll find them in your Inventory.")
		self._groups.Line:Show(0.06)
		self._groups.Row:Show(0.12)
	end)
end

function Binder._cardsIn(self: any, scheduled: boolean)
	self._phase = "Cards"
	self._groups.Build:Hide()
	for i, slot in self._slots do
		self:_slotIn(slot, Style.Motion.K1.Stagger * math.min(i - 1, 9))
	end
	if not scheduled then
		return
	end
	local plan = self._plan
	local base = plan.CardsIn
	for i, slot in self._slots do
		self:_after(plan.Flips[i] - base, function()
			self._phase = "Reveal"
			self:_flip(slot, plan.Big[i])
		end)
	end
	self:_after(plan.Summary - base, function()
		self:_summary()
	end)
end

function Binder._summary(self: any)
	if self._phase == "Summary" then
		return
	end
	self._phase = "Summary"
	self._gen += 1
	self._summaryAt = self._m.T
	local info = self._info
	for _, slot in self._slots do
		if not slot.Flipped then
			self:_flip(slot, false, true)
		end
	end
	self._groups.Skip:Hide()
	local p = self._p
	p.Line.RichText = true
	p.Line.TextColor3 = C.T2
	Kit.setText(p.Line, Model.summary(self._items, info.CrateId, info.Left, self._mode == "Phone"))
	local again = Model.again(info.Count, info.Left)
	p.Again.Visible = again > 0
	if again > 0 then
		setLabel(p.Again, string.format("Open ×%d", again))
		self._fx.Again:SetKind("Secondary")
		local left = p.Again:FindFirstChild("Row") and p.Again.Row:FindFirstChild("Left")
		if left then
			Kit.setText(left, string.format("%d left", info.Left))
			left.Visible = true
		end
	end
	self:_layout(self._mode)
	self._groups.Line:Show(0.06)
	self._groups.Row:Show(0.12)
	local refund = Model.refund(self._items)
	-- (audit 2026-11-14, round 6, client_ui_meta#32) the server's balance after the open when its answer had
	-- it, else the coins at the open + the refunds (a client-side sum) as before
	local balance = info.Balance
	if balance ~= nil then
		if balance ~= info.Coins then
			self._count:To(balance)
		end
	elseif refund > 0 then
		self._count:To(info.Coins + refund)
	end
	self:_setHints("Summary")
	self:_bindKeys(self._kind ~= "Gamepad") -- Enter = Done on a keyboard; a pad uses its selection
	if self._kind == "Gamepad" then
		self:_after(0.16, function()
			self._fx.Done:Focus(true)
			Kit.select(p.Done)
		end)
	end
end

-- tap / Space / A
function Binder.Next(self: any)
	local phase = self._phase
	if phase == "Build" then
		self._gen += 1
		self:_cardsIn(true)
		-- the reveals keep their spacing from now (the rest of the plan moves up)
	elseif phase == "Cards" or phase == "Reveal" then
		self._gen += 1
		for _, slot in self._slots do
			self:_slotIn(slot, 0)
			self:_flip(slot, false, true)
		end
		sound("Hover")
		self:_after(Model.Timing.NextTail, function()
			self:_summary()
		end)
	end
end

-- Skip / Back / B during the show: everything at once, then the summary
function Binder.All(self: any)
	local phase = self._phase
	if phase == "Build" then
		self._gen += 1
		self:_cardsIn(false)
		self:_after(0.12, function()
			for _, slot in self._slots do
				self:_flip(slot, false, true)
			end
		end)
		self:_after(Model.Timing.AllTail, function()
			self:_summary()
		end)
	elseif phase == "Cards" or phase == "Reveal" then
		self:Next()
	end
end

-- Esc-style Back (Backspace / B / the shell's Back): true = handled
function Binder.Back(self: any): boolean
	local phase = self._phase
	if phase == "Build" or phase == "Cards" or phase == "Reveal" then
		self:All()
		return true
	elseif phase == "Summary" or phase == "Wait" then
		self:_done(true)
		return true
	end
	return false
end

function Binder._guarded(self: any): boolean
	return self._phase ~= "Summary" or self._summaryAt == nil or self._m.T - self._summaryAt < Model.Guard
end

function Binder._done(self: any, force: boolean?)
	if self._phase == "Closing" or self._phase == "Idle" then
		return
	end
	if not force and self:_guarded() then
		return
	end
	self._fx.Done:Press()
	local seconds = self:Close()
	local gen = self._gen
	self._m:after(seconds, function()
		if self._gen == gen then
			local ok, err = pcall(self._actions.Done)
			if not ok then
				warn("[CrateOpenScreen] Done failed: " .. tostring(err))
			end
		end
	end)
end

function Binder._again(self: any)
	if self._phase ~= "Summary" or self:_guarded() or self._sending ~= nil or self._info == nil then
		return
	end
	local n = Model.again(self._info.Count, self._info.Left)
	if n <= 0 then
		return
	end
	self._fx.Again:Press()
	local ok, sent, why = pcall(self._actions.Again, n)
	if not ok or sent ~= true then
		self:Deny(if ok then why else "Couldn't open the crates")
		return
	end
	self._sending = { At = self._m.T, Count = n }
	self._fx.Again:SetKind("Disabled")
	setLabel(self._p.Again, "Opening…")
end

-- a refused "Open again": K9 on the button, the reason in the summary line for a moment
function Binder.Deny(self: any, text: string?)
	self._sending = nil
	if self._p.Again.Visible then
		self._fx.Again:SetKind("Secondary")
		if self._info then
			setLabel(self._p.Again, string.format("Open ×%d", Model.again(self._info.Count, self._info.Left)))
		end
		self._fx.Again:Deny()
	end
	sound("Error")
	local line = self._p.Line
	self._notice = { Text = text or "Couldn't open the crates", Until = self._m.T + Style.Motion.K9.RedFor * 2 }
	line.RichText = false
	line.TextColor3 = C.Danger
	Kit.setText(line, self._notice.Text)
	local gen = self._gen
	self._m:after(Style.Motion.K9.RedFor * 2, function()
		if self._gen == gen and self._phase == "Summary" and self._info ~= nil then
			self._notice = nil
			line.RichText = true
			line.TextColor3 = C.T2
			Kit.setText(line, Model.summary(self._items, self._info.CrateId, self._info.Left, self._mode == "Phone"))
		end
	end)
end

-- K2: the frame's content leaves; returns the seconds it takes
function Binder.Close(self: any): number
	self._gen += 1
	self._phase = "Closing"
	self:_bindKeys(false)
	for _, g in self._groups do
		g:Hide()
	end
	for _, slot in self._slots do
		slot.A:to(0, Style.Motion.K2.Content, "inCubic")
		slot.Y:to(Style.Motion.K2.Drop, Style.Motion.K2.Content, "inCubic")
	end
	self._fx.Done:Focus(false)
	-- the blur stays: the Inventory comes back over the same blurred lobby (Reset clears it if nothing does)
	return Style.Motion.K2.Content
end

function Binder.Step(self: any, dt: number)
	local d = if dt ~= dt then 0 else math.clamp(dt, 0, 0.25)
	self._m:Step(d)
	local sending = self._sending
	if sending ~= nil and self._m.T - sending.At > Screen.SendTimeout then
		self:Deny("No answer from the server. Try again.")
	end
end

function Binder.SetInput(self: any, kind: string)
	if kind == self._kind then
		return
	end
	self._kind = kind
	if self._phase == "Summary" then
		self:_setHints("Summary")
		self:_bindKeys(kind ~= "Gamepad")
		if kind == "Gamepad" then
			Kit.select(self._p.Done)
		end
	elseif self._phase ~= "Idle" and self._phase ~= "Closing" then
		self:_setHints("Show")
	end
end

function Binder.GetDefault(self: any): GuiObject?
	return if self._phase == "Summary" then self._p.Done else nil
end

function Binder.IsBusy(self: any): boolean
	local phase = self._phase
	return phase ~= "Idle" and phase ~= "Closing"
end

function Binder.Reset(self: any)
	self._gen += 1
	self._phase = "Idle"
	self._sending = nil
	self._notice = nil
	self._summaryAt = nil
	self:_bindKeys(false)
	self:_clearCards()
	for _, g in self._groups do
		g:Set(false)
	end
	self._thump:set(0)
	self._fx.Done:Focus(false)
	self._fx.Again:SetKind("Secondary")
	self._p.Again.Visible = false
	if self._shown then
		self._shown = false
		self._blur:Set(false)
		self._blur:Destroy()
	end
	self._hintSet = ""
end

function Binder.Inspect(self: any): { [string]: any }
	local cards = {}
	for i, slot in self._slots do
		cards[i] = {
			Name = slot.Item.Name,
			Gun = slot.Item.Gun,
			Rarity = slot.Item.Rarity,
			Dupe = slot.Item.Dupe,
			Refund = slot.Item.Refund,
			Flipped = slot.Flipped,
			Shown = slot.A:rest() > 0.5,
		}
	end
	local p = self._p
	local againLabel = p.Again:FindFirstChild("Row") and p.Again.Row:FindFirstChild("Label")
	return {
		Design = "Minimal",
		Version = Screen.Version,
		Phase = self._phase,
		Mode = self._mode,
		Input = self._kind,
		Title = self._shell.Title.Text,
		BuildLine = p.BuildLine.Text,
		Cards = cards,
		Summary = p.Line.Text,
		SummaryPlain = (string.gsub(p.Line.Text, "<[^>]+>", "")),
		Notice = if self._notice then self._notice.Text else nil,
		AgainVisible = p.Again.Visible,
		AgainLabel = if againLabel then againLabel.Text else nil,
		AgainKind = self._fx.Again.Kind,
		Sending = self._sending ~= nil,
		Coins = self._count:Value(),
		CoinsText = self._shell.Coins.Text,
		Info = if self._info then table.clone(self._info) else nil,
		KeysBound = self._keysBound,
		Hints = self._hintSet,
		Default = if self:GetDefault() then "Done" else nil,
		Clock = self._m.T,
	}
end

function Binder.Destroy(self: any)
	self:Reset()
	for _, handle in self._conns do
		if type(handle) == "table" and handle.Disconnect then
			pcall(handle.Disconnect)
		elseif typeof(handle) == "RBXScriptConnection" then
			handle:Disconnect()
		end
	end
	self._conns = {}
	if self._fit then
		self._fit:Destroy()
	end
	self._m:Clear()
end

-- test hooks: what a click does (refuses hidden parts)
function Binder._press(self: any, name: string): boolean
	local p = self._p
	if name == "Back" then
		self._fx.Back:Press()
		self:Back()
		return true
	end
	local button = p[name]
	if button == nil or not button.Visible then
		return false
	end
	if name == "Skip" then
		self:All()
	elseif name == "Again" then
		self:_again()
	elseif name == "Done" then
		self:_done()
	elseif name == "Tap" then
		self:Next()
	else
		return false
	end
	return true
end

Screen.Binder = Binder
return table.freeze(Screen)
