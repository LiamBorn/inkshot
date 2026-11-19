--!strict
--[[
	WeaponsScreenFinal — the binder of the Figma FinalWeapons frame (Splatoon UI › InkShot, GROUP 1639:2455), the lobby's
	Weapons screen (FinalWeapons build, wf-screen, 2026-11-04). Plan: reference/final_weapons/PLAN.md (every ★ D1-D29);
	the motion and every number: the approved preview reference/final_weapons/preview/finalweapons.js; contract
	reference/final_weapons/build/CONTRACT.md; API reference/final_weapons/build/screen/API.md; record build/screen/CHANGES.md.

	Bound by the dispatcher LobbyController.Screens.WeaponsScreen when the ScreenGui has a `Final` frame and the gui
	attribute Design == "Final" (rollback: Design = "Minimal", no code change). Same API as WeaponsScreenMin:
	  new(gui, ctx, actions) -> binder:Refresh(view) / PlayIntro() / SetCategory(name) / CycleTab(dir) / Select(itemId,
	  skinId?) / GetSelection() / SetCurrency(coins, gems?) / Step(dt) / Notice(text, kind) / SetInkColor(color) /
	  HandleBack() / GetDefault() / Inspect() / Destroy(), the field .Preview (the centre WeaponPreview), test hooks
	  _press(name) / _pick(key) / _hover(name, on) / _mode(mode?), Design = "Final"; WeaponsScreenFinal.refs(final).
	While bound, gui.Minimal and gui.Screen are hidden (so UiScreens.showsMinimal is false and the SPAWN wipe plays).

	What it does (PLAN §4, §5): the open tab's items as cards in their rarity colours (WeaponsFinalModel), the user's
	Selected look with the name tag, tabs (M2, the white splat moves), the centre (name roll, kills count, the 3-D gun via
	LoadoutStage), the stats counting, side buttons hidden until usable (M6), one-press BUY + "Not enough coins" (M7),
	SKINS in the same grid with wearing (M9), the PASSIVES pop-up stand-in (M8), the toast, TEST -> actions.Preview
	(M11), open at the wipe's reveal (M1), close (M12), the gamepad graph (D14) with a focus ring (M13), ink (§5a, the
	game's Client.UI.InkSplat kit at Size 0.6), the Epic / Legendary sheen (E6). Device layouts come from
	LobbyController.WeaponsFinalLayout (wf-layout): Layout.mode / apply / grid / glyphs; the PC numbers are the fallback.
	Every motion runs on this binder's own clock (WeaponsMotion.clock, stepped by :Step): deterministic, and specs finish
	it with :Step(5). Scaling is done through Size (anchored at the centre), never a second UIScale: UiFx owns one on
	every button.
	Runtime parts carry the attribute WFRuntime = true and are destroyed by :Destroy().
	Owner: wf-screen (reference/final_weapons/build/screen/CHANGES.md).
]]

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LobbyController = script.Parent.Parent
local Client = LobbyController.Parent.Parent
local Motion = require(LobbyController.WeaponsMotion) :: any
local Model = require(LobbyController.WeaponsFinalModel) :: any
local WeaponsModel = require(LobbyController.WeaponsModel) :: any
local LoadoutStage = require(LobbyController.LoadoutStage) :: any
local CardShine = require(Client.UI.CardShine) :: any

local Final = {}
Final.Design = "Final"
Final.RuntimeAttribute = "WFRuntime"
Final.WornHold = 5 -- seconds a worn skin shows before the profile must agree
Final.Views = table.freeze({ "Guns", "Skins" })

local RUNTIME = Final.RuntimeAttribute
local T = Motion.T
local C = Motion.C
local CARD = Motion.Card
local DEFAULT_BOARD = Vector2.new(1920, 1080)

-- the preview's PC board (BOARD in finalweapons.js): the fallback when WeaponsFinalLayout gives nothing
local PC = {
	Spots = {
		Vector2.new(72, 287), Vector2.new(272, 287), Vector2.new(478, 290),
		Vector2.new(72, 509), Vector2.new(273, 508), Vector2.new(477, 508),
		Vector2.new(72, 727), Vector2.new(274, 727), Vector2.new(477, 727),
	},
	Card = Vector2.new(175, 198),
	RowStep = 220,
	PerRow = 3,
	View = Rect.new(40, 268, 680, 958),
	Behind = {
		{ Size = Vector2.new(110, 110), Offset = Vector2.new(15, 8) },
		{ Size = Vector2.new(159, 150), Offset = Vector2.new(3, -4) },
		{ Size = Vector2.new(130, 130), Offset = Vector2.new(16, -20) },
	},
	Pas = Rect.new(1350, 648, 1876, 1062),
	Toast = Rect.new(660, 970, 1420, 1034),
}

------------------------------------------------------------------------------------------------
-- helpers
------------------------------------------------------------------------------------------------

local function find(root: Instance?, path: string): Instance?
	local node = root
	for _, part in string.split(path, ".") do
		if node == nil then
			return nil
		end
		node = node:FindFirstChild(part)
	end
	return node
end

local function need(root: Instance?, path: string): any
	local node = find(root, path)
	if node == nil then
		error("WeaponsScreenFinal: the template has no " .. path .. (if root ~= nil then " under " .. root:GetFullName() else ""), 2)
	end
	return node
end

-- the first of several names (the import may differ a little; build/import/TREE.md has the real paths)
local function first(root: Instance?, ...: string): Instance?
	if root == nil then
		return nil
	end
	for _, name in { ... } do
		local found = root:FindFirstChild(name)
		if found ~= nil then
			return found
		end
	end
	return nil
end

-- a part anywhere under the frame (the layout may move sections into edge pins)
local function deep(root: Instance, name: string): Instance?
	return root:FindFirstChild(name) or root:FindFirstChild(name, true)
end

local function labelOf(button: Instance?): TextLabel?
	if button == nil then
		return nil
	end
	local named = first(button, "Label", "Text", "Title")
	if named ~= nil and named:IsA("TextLabel") then
		return named
	end
	for _, child in button:GetChildren() do
		if child:IsA("TextLabel") and not string.find(child.Name, "Shadow") then
			return child
		end
	end
	return nil
end

local function safe(fn: any, ...: any): ...any
	if type(fn) ~= "function" then
		return nil
	end
	local packed = table.pack(pcall(fn, ...))
	if not packed[1] then
		warn("[WeaponsScreenFinal] " .. tostring(packed[2]))
		return nil
	end
	return table.unpack(packed, 2, packed.n)
end

local function mark(object: Instance)
	object:SetAttribute(RUNTIME, true)
	object.Archivable = false
end

local function isRuntime(object: Instance): boolean
	return object:GetAttribute(RUNTIME) == true
end

-- a runtime clone of a template part: the Scaler's FitLine / BigText management left out (the binder sizes it)
local function strip(object: Instance)
	for _, d in object:GetDescendants() do
		if d:IsA("UIScale") and d.Name == "BigText" then
			d:Destroy()
		end
	end
	local all = object:GetDescendants()
	table.insert(all, object)
	for _, d in all do
		if d:GetAttribute("FitLine") ~= nil then
			d:SetAttribute("FitLine", nil)
		end
		if d:GetAttribute("BaseSize") ~= nil then
			d:SetAttribute("BaseSize", nil)
		end
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			local cap = d:FindFirstChildOfClass("UITextSizeConstraint")
			if cap == nil then
				local made = Instance.new("UITextSizeConstraint")
				made.MaxTextSize = 100
				made.Parent = d
			end
			(d :: any).TextScaled = true
		end
	end
	for _, d in object:GetDescendants() do
		if d.Name == "UiFxHitArea" or d.Name == "UiFxScale" then
			d:Destroy()
		end
	end
end

local function cloneOf(object: Instance, name: string?, parent: Instance?): any
	local copy = object:Clone()
	strip(copy)
	if name ~= nil then
		copy.Name = name
	end
	mark(copy)
	if parent ~= nil then
		copy.Parent = parent
	end
	return copy
end

local function make(className: string, props: { [string]: any }, parent: Instance?): any
	local object = Instance.new(className) :: any
	if object:IsA("GuiObject") then
		object.AnchorPoint = Vector2.new(0.5, 0.5)
		object.BackgroundTransparency = 1
		object.BorderSizePixel = 0
	end
	for key, value in props do
		object[key] = value
	end
	mark(object)
	if parent ~= nil then
		object.Parent = parent
	end
	return object
end

-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) one band of a Legendary card: its fade, then CardShine's step (shineCard's
-- old inner draw(), unchanged, with alpha and now passed in instead of a new closure per card per frame)
local function drawShine(picture: any, look: boolean, alpha: number, now: number)
	if picture ~= nil then
		picture.ImageTransparency = 1 - CardShine.Strength * alpha
		CardShine.step(picture, now, look and alpha > 0.01)
	end
end

-- (2026-11-08) a Legendary card's band, in the shape of the look on show, fading with the card
local function shineCard(c: any, now: number, screenAlpha: number)
	local p = c.Parts
	if p.ShineRest == nil and p.ShineSel == nil then
		return
	end
	local alpha = c.A.V * screenAlpha
	drawShine(p.ShineRest, not c.Selected, alpha, now)
	drawShine(p.ShineSel, c.Selected, alpha, now)
end

local function setText(label: Instance?, text: string)
	if label == nil then
		return
	end
	local ok = pcall(function()
		local UiFx = require(Client.UI.UiFx) :: any
		UiFx.SetText(label, text)
	end)
	if not ok then
		(label :: any).Text = text
	end
end

local function fmt(n: number): string
	return Model.fmt(n)
end

local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end

local function box4(a: { number }, b: { number }, u: number): { number }
	return { lerp(a[1], b[1], u), lerp(a[2], b[2], u), lerp(a[3], b[3], u), lerp(a[4], b[4], u) }
end

local function playSound(cue: string?)
	if cue == nil then
		return
	end
	pcall(function()
		local UiFx = require(Client.UI.UiFx) :: any
		UiFx.PlaySound(cue)
	end)
end

-- a number to show while it counts (decimals kept, thousands separated)
local function numberText(value: number, decimals: number): string
	if decimals > 0 then
		return string.format("%." .. tostring(decimals) .. "f", value)
	end
	return fmt(math.round(value))
end

-- "340" -> (340, "", 0); "0.95s" -> (0.95, "s", 2); "76/s" -> (76, "/s", 0); words and "21×8" -> nil
local function parseValue(text: string): (number?, string, number)
	if string.find(text, "×", 1, true) then
		return nil, "", 0
	end
	local digits, rest = string.match(text, "^([%d%.,]+)(.*)$")
	if digits == nil then
		return nil, "", 0
	end
	local n = tonumber((string.gsub(digits, ",", "")))
	if n == nil then
		return nil, "", 0
	end
	local decimals = string.match(digits, "%.(%d+)$")
	return n, rest or "", if decimals ~= nil then #decimals else 0
end
Final.parseValue = parseValue

------------------------------------------------------------------------------------------------
-- refs (shared with wf-layout and wf-specs)
------------------------------------------------------------------------------------------------

local function currency(frame: Instance?): { [string]: any }?
	if frame == nil then
		return nil
	end
	return {
		Frame = frame,
		Holder = first(frame, "Holder"),
		Icon = first(frame, "Icon", "Coin", "Gem"),
		Amount = first(frame, "Amount", "Label", "Count"),
		Plus = first(frame, "PlusBtn", "Plus"),
	}
end

-- every template part by role (CONTRACT.md "The template"); optional parts may be nil
function Final.refs(final: Instance): { [string]: any }
	local board = need(final, "Board")
	local r: { [string]: any } = { Final = final, Board = board, Background = first(final, "Background") }
	r.Title = need(board, "Title")
	r.Tabs = need(board, "Tabs")
	r.Tab = {}
	for i, name in { "PrimaryTab", "SecondaryTab", "UtilityTab", "AbilityTab" } do
		local button = need(r.Tabs, name)
		r.Tab[i] = {
			Button = button,
			Label = labelOf(button),
			Texture = first(button, "Texture"),
			Splat = first(button, "Splat") or (if i == 1 then first(r.Tabs, "Splat", "PrimarySplat", "TabSplat") else nil),
			SplatR = first(button, "SplatR"), -- (2026-11-10) the updated frame: the open tab's right splat (your Splat Right)
		}
	end
	r.Grid = need(board, "Grid")
	r.Fade = first(r.Grid, "Fade")
	r.SplatsBehind = first(r.Grid, "SplatsBehind")
	r.Splat = {
		TR = first(r.SplatsBehind, "SplatTR"),
		BR = first(r.SplatsBehind, "SplatBR"),
		BL = first(r.SplatsBehind, "SplatBL"),
	}
	r.Cards = {}
	for i = 1, 4 do
		r.Cards[i] = first(r.Grid, "Card" .. i)
	end
	if r.Cards[1] == nil then
		error("WeaponsScreenFinal: the template has no Grid.Card1 (the Selected card)")
	end
	r.ItemName = need(board, "ItemName")
	r.Kills = need(board, "Kills")
	r.KillsPanel = first(r.Kills, "Panel")
	r.KillsCaption = first(r.Kills, "Caption")
	r.KillsCount = need(r.Kills, "Count")
	r.Stage = need(board, "Stage")
	r.Test = need(board, "TestBtn")
	r.TestSplat = first(r.Test, "Splat") or first(board, "TestSplat")
	r.TestTexture = first(r.Test, "Texture")
	r.TestLabel = labelOf(r.Test)
	r.Side = need(board, "Side")
	r.Skins = need(r.Side, "SkinsBtn")
	r.SkinsLabel = labelOf(r.Skins)
	r.Passives = need(r.Side, "PassivesBtn")
	r.PassivesLabel = labelOf(r.Passives)
	r.Favorite = first(r.Side, "FavoriteBtn") -- (2026-11-08) the reworked frame's FAVORITE; its splat shows while it's on
	r.FavoriteLabel = if r.Favorite ~= nil then labelOf(r.Favorite) else nil
	r.FavoriteSplat = if r.Favorite ~= nil then first(r.Favorite, "Splat") else nil
	r.Buy = need(r.Side, "BuyBtn")
	r.BuyCoin = first(r.Buy, "Coin", "Icon")
	r.BuyLabel = labelOf(r.Buy)
	r.Message = first(r.Side, "Message")
	r.Stats = need(board, "Stats")
	r.BorderSplat = first(r.Stats, "BorderSplat")
	r.PanelLeft = need(r.Stats, "PanelLeft")
	r.PanelRight = need(r.Stats, "PanelRight")
	r.Stat = {}
	for i = 1, 6 do
		local stat = need(r.Stats, "Stat" .. i)
		r.Stat[i] = { Frame = stat, Ribbon = need(stat, "Ribbon"), Label = need(stat, "Label"), Value = need(stat, "Value") }
	end
	r.Coins = currency(deep(final, "Coins"))
	r.Gems = currency(deep(final, "Gems"))
	r.Back = deep(final, "BackBtn")
	if r.Back == nil then
		error("WeaponsScreenFinal: the template has no BackBtn")
	end
	r.BackLabel = labelOf(r.Back)
	return r
end

------------------------------------------------------------------------------------------------
-- the binder
------------------------------------------------------------------------------------------------

function Final.new(gui: ScreenGui, ctx: any, actions: any): any
	local self: any = { Gui = gui, Design = "Final", Preview = nil }
	local root = need(gui, "Final") :: Frame
	local P = Final.refs(root)
	self._p = P
	actions = actions or {}

	-- (CONTRACT) the minimal / V2 frames hide while this one is bound: UiScreens.showsMinimal is then false
	local hiddenFrames: { [Instance]: boolean } = {}
	for _, name in { "Minimal", "Screen" } do
		local other = gui:FindFirstChild(name)
		if other ~= nil and other:IsA("GuiObject") and other ~= root then
			hiddenFrames[other] = other.Visible
			other.Visible = false
		end
	end
	root.Visible = true

	local UiFx: any = nil
	pcall(function()
		UiFx = require(Client.UI.UiFx)
	end)
	local Layout: any = nil
	do
		local module = LobbyController:FindFirstChild("WeaponsFinalLayout")
		if module ~= nil and module:IsA("ModuleScript") then
			local ok, value = pcall(require, module)
			if ok and type(value) == "table" then
				Layout = value
			else
				warn("[WeaponsScreenFinal] WeaponsFinalLayout failed to load (PC layout used): " .. tostring(value))
			end
		end
	end

	local m = Motion.clock()
	self._m = m
	local connections: { RBXScriptConnection } = {}
	local destroyed = false
	local restore: { () -> () } = {} -- undo template edits on Destroy

	-- state
	local view: any = nil
	local tab = 1
	local mode = "Desktop"
	local forcedMode: string? = nil
	local inputKind = "Keyboard"
	local viewName = "Guns" -- "Guns" | "Skins"
	local list: { any } = {} -- the shown entries (items or skins)
	local sel = 1 -- index in list
	local gun: any = nil -- the item whose skins show (Skins view)
	local cards: { any } = {}
	local wornOverlay: { [string]: { Skin: string, Until: number } } = {}
	local favOverlay: { [string]: { On: boolean, Until: number } } = {} -- (2026-11-08) FAVORITE, until the profile agrees
	local ownedSeen: { [string]: boolean } = {}
	local seenSent: { [string]: boolean } = {}
	local openState = "Shown" -- "Shown" | "Opening" | "Closing" | "Closed"
	local passivesOpen = false
	local toastText = ""
	local messageShown = false
	local pendingBought: { Name: string, At: number }? = nil
	local lastUnlockAt = -math.huge
	local coinsSet = false
	local gemsValue = 0
	local busyUntil = 0 -- input is ignored while a tab / skins swap lays new cards
	local forceUntil = 0
	local nextForce = 0
	local hoveredCard: any = nil
	local focusTarget: GuiObject? = nil
	local testHovered = false
	local transitionSerial = 0

	------------------------------------------------------------------------------------------------
	-- geometry (board px: the 1920 x 1080 board, or the mode's board when the layout changes its design size)
	------------------------------------------------------------------------------------------------
	local boardSize = DEFAULT_BOARD
	local function boardScale(): number
		local s = P.Board.AbsoluteSize
		return if s.X > 1 then s.X / boardSize.X else 1
	end
	local designBox: (obj: Instance) -> (number, number, number, number)
	designBox = function(obj: Instance): (number, number, number, number)
		if obj == P.Board then
			return 0, 0, boardSize.X, boardSize.Y
		end
		if obj == root or not obj:IsA("GuiObject") then
			-- the full-screen root in board px (the board centred in it)
			local k = boardScale()
			local abs = root.AbsoluteSize
			local w = if abs.X > 1 then abs.X / k else boardSize.X
			local h = if abs.Y > 1 then abs.Y / k else boardSize.Y
			return -(w - boardSize.X) / 2, -(h - boardSize.Y) / 2, w, h
		end
		local g = obj :: GuiObject
		local parent = g.Parent
		local px, py, pw, ph
		if parent ~= nil and parent:IsA("GuiObject") then
			px, py, pw, ph = designBox(parent)
		else
			px, py, pw, ph = designBox(root)
		end
		local w = g.Size.X.Scale * pw + g.Size.X.Offset
		local h = g.Size.Y.Scale * ph + g.Size.Y.Offset
		local cx = px + g.Position.X.Scale * pw + g.Position.X.Offset
		local cy = py + g.Position.Y.Scale * ph + g.Position.Y.Offset
		return cx - w * g.AnchorPoint.X, cy - h * g.AnchorPoint.Y, w, h
	end
	-- a centred UDim2 box for a child of `parent` from a board-px box
	local function placeIn(object: GuiObject, parent: Instance, x: number, y: number, w: number, h: number)
		local px, py, pw, ph = designBox(parent)
		object.AnchorPoint = Vector2.new(0.5, 0.5)
		object.Position = UDim2.fromScale((x - px + w / 2) / math.max(pw, 1e-3), (y - py + h / 2) / math.max(ph, 1e-3))
		object.Size = UDim2.fromScale(w / math.max(pw, 1e-3), h / math.max(ph, 1e-3))
	end

	------------------------------------------------------------------------------------------------
	-- the ink layer + ink
	------------------------------------------------------------------------------------------------
	local inkLayer = Instance.new("Frame")
	inkLayer.Name = "WFInk"
	inkLayer.BackgroundTransparency = 1
	inkLayer.BorderSizePixel = 0
	inkLayer.AnchorPoint = Vector2.new(0.5, 0.5)
	inkLayer.Position = UDim2.fromScale(0.5, 0.5)
	inkLayer.Size = UDim2.fromScale(1, 1)
	inkLayer.ZIndex = 60
	inkLayer.Active = false
	mark(inkLayer)
	inkLayer.Parent = root
	local ink = Motion.ink(inkLayer, m)

	------------------------------------------------------------------------------------------------
	-- faders and nodes (alpha, offsets in board px, a Size scale with hover / press / pop)
	------------------------------------------------------------------------------------------------
	local nodeSet: { [Instance]: boolean } = {} -- nodes that fade themselves (a parent node's fader leaves them out)
	local fadeSkip: { [Instance]: boolean } = {} -- parts a node's fader must leave out (separately faded)
	local function skipFor(rootObj: Instance): (Instance) -> boolean
		return function(inst: Instance): boolean
			if inst == rootObj then
				return false
			end
			return isRuntime(inst) or nodeSet[inst] == true or fadeSkip[inst] == true or inst.Name == "UiFxHitArea"
		end
	end
	local linkGraph: () -> () = function() end -- the gamepad graph (D14), set below

	local screenA = m:val(1) -- the whole screen (close)
	local screenS = m:val(1)
	local bgA = m:val(1)

	type Node = { [string]: any }
	local nodes: { Node } = {}
	local function node(obj: GuiObject, opts: { [string]: any }?): Node
		local o = opts or {}
		local n: Node = {
			Obj = obj,
			A = m:val(1),
			Dx = m:val(0),
			Dy = m:val(0),
			S = m:val(1),
			Hov = m:val(0),
			Press = m:val(0),
			Pop = m:val(0),
			Grow = o.Grow or 0.05,
			Pk = o.Pk or 0.06,
			PopK = o.PopK or 0.08,
			Screen = o.Screen ~= false, -- fades with the screen (M12)
			Bg = o.Bg == true, -- fades with the background instead
			NoFade = o.NoFade == true,
			NoScale = o.NoScale == true,
			Origin = o.Origin, -- Vector2 (0..1 of its box) a scale grows from (default the centre)
			Visibility = o.Visibility == true, -- hidden while its alpha is 0 (no input)
			Extra = o.Extra, -- () -> alpha multiplier
			ParentNode = o.ParentNode, -- a node it sits in: its alpha multiplies this one's (it fades with it)
			Last = nil,
		}
		if not n.NoFade then
			nodeSet[obj] = true
		end
		table.insert(nodes, n)
		return n
	end
	-- a node's alpha with its parents' and the screen's (M12) or the background's
	local nodeAlpha: (n: Node) -> number
	nodeAlpha = function(n: Node): number
		local a = n.A.V
		local parent = n.ParentNode
		if parent ~= nil then
			a *= nodeAlpha(parent)
		elseif n.Screen then
			a *= if n.Bg then bgA.V else screenA.V
		end
		if n.Extra ~= nil then
			a *= n.Extra()
		end
		return a
	end
	local function captureNode(n: Node)
		n.BasePos = n.Obj.Position
		n.BaseSize = n.Obj.Size
		local parent = n.Obj.Parent
		local _, _, pw, ph = designBox(if parent ~= nil then parent else root)
		n.PW, n.PH = math.max(pw, 1e-3), math.max(ph, 1e-3)
		local _, _, w, h = designBox(n.Obj)
		n.W, n.H = w, h
		if not n.NoFade then
			if n.Fader == nil then
				n.Fader = Motion.fader(n.Obj, skipFor(n.Obj))
			end
		end
		n.Last = nil
	end
	local function paintNode(n: Node, force: boolean)
		local scale = n.S.V * (1 + n.Grow * n.Hov.V - n.Pk * n.Press.V + n.PopK * Motion.bump(n.Pop.V))
		local alpha = nodeAlpha(n)
		local dx, dy = n.Dx.V, n.Dy.V
		local last = n.Last
		if not force and last ~= nil and last[1] == dx and last[2] == dy and last[3] == scale and last[4] == alpha then
			return
		end
		n.Last = { dx, dy, scale, alpha }
		local base = n.BasePos :: UDim2
		local ox, oy = dx, dy
		if n.Origin ~= nil and scale ~= 1 then
			-- grow from a point of the box, not its centre
			ox += (n.Origin.X - 0.5) * n.W * (1 - scale)
			oy += (n.Origin.Y - 0.5) * n.H * (1 - scale)
		end
		n.Obj.Position = base + UDim2.fromScale(ox / n.PW, oy / n.PH)
		if not n.NoScale then
			local size = n.BaseSize :: UDim2
			n.Obj.Size = UDim2.new(size.X.Scale * scale, size.X.Offset * scale, size.Y.Scale * scale, size.Y.Offset * scale)
		end
		if n.Fader ~= nil then
			n.Fader:Apply(alpha, force)
		end
		if n.Visibility then
			n.Obj.Visible = alpha > 0.01
		end
	end
	local function tap(n: Node)
		n.Press:to(1, T.Press.Down.Time, "inQuad")
		n.Press:to(0, T.Press.Up.Time, "outBack", T.Press.Down.Time)
	end
	local function popIt(n: Node, seconds: number?)
		n.Pop:set(0)
		n.Pop:to(1, seconds or 0.22, "outQuad")
	end
	local function shakeShape(p: number): number
		return T.Buy.Shake.Amplitude * math.sin(p * math.pi * 2 * T.Buy.Shake.Swings) * (1 - p)
	end
	local function deny(n: Node)
		n.Dx:play(shakeShape, T.Buy.Shake.Time)
	end

	------------------------------------------------------------------------------------------------
	-- runtime parts
	------------------------------------------------------------------------------------------------

	-- text that rolls (the title, the item's name, the six values): two runtime copies of the template label, wider
	-- than it so long names keep their size (the preview's +300 / +400 / 260 px boxes); the template label stays
	-- (hidden, its Text kept) for the layout and the specs
	type Roll = { [string]: any }
	local rolls: { Roll } = {}
	local function rollOf(label: TextLabel, widen: number?, minWidth: number?): Roll
		local shadow = label.Parent and label.Parent:FindFirstChild(label.Name .. "Shadow")
		local lines = {}
		for i = 1, 2 do
			local copy = cloneOf(label, label.Name .. (if i == 1 then "RollA" else "RollB"), label.Parent)
			local shadowCopy = if shadow ~= nil and shadow:IsA("TextLabel") then cloneOf(shadow, shadow.Name .. (if i == 1 then "RollA" else "RollB"), shadow.Parent) else nil
			copy.ZIndex = label.ZIndex
			-- the faders record the copies' authored transparencies once (never mid-fade)
			lines[i] = {
				Label = copy,
				Shadow = shadowCopy,
				Fader = Motion.fader(copy),
				ShadowFader = if shadowCopy ~= nil then Motion.fader(shadowCopy) else nil,
			}
		end
		local r: Roll = {
			Template = label,
			TemplateShadow = shadow,
			Lines = lines,
			Cur = 1,
			R = m:val(0), -- the roll 0 -> 1 (the new line comes in)
			Widen = widen or 0,
			MinWidth = minWidth or 0,
			Text = label.Text,
			Height = 0,
		}
		r.Node = nil
		table.insert(rolls, r)
		-- the template label (and its shadow copy) stays for the layout, invisible
		local function hide(obj: Instance)
			if obj:IsA("TextLabel") then
				local before = { obj.TextTransparency, obj.TextStrokeTransparency }
				obj.TextTransparency = 1
				obj.TextStrokeTransparency = 1
				fadeSkip[obj] = true
				table.insert(restore, function()
					obj.TextTransparency, obj.TextStrokeTransparency = before[1], before[2]
				end)
				for _, d in obj:GetDescendants() do
					if d:IsA("UIStroke") then
						local t = d.Transparency
						d.Transparency = 1
						table.insert(restore, function()
							d.Transparency = t
						end)
					end
				end
			end
		end
		hide(label)
		if shadow ~= nil then
			hide(shadow)
		end
		return r
	end
	-- lays the two copies over the template label (wider), after every layout change
	local function placeRoll(r: Roll)
		local label = r.Template :: TextLabel
		local parent = label.Parent
		if parent == nil then
			return
		end
		local x, y, w, h = designBox(label)
		local wide = math.max(w + r.Widen, r.MinWidth)
		local nx = x
		if label.TextXAlignment == Enum.TextXAlignment.Left then
			nx = x
		elseif label.TextXAlignment == Enum.TextXAlignment.Right then
			nx = x + w - wide
		else
			nx = x + w / 2 - wide / 2
		end
		r.Height = h
		for _, line in r.Lines do
			placeIn(line.Label, parent, nx, y, wide, h)
			line.Label.Rotation = label.Rotation
			line.BasePos = line.Label.Position
			local sh = r.TemplateShadow
			if line.Shadow ~= nil and sh ~= nil and sh:IsA("GuiObject") then
				local sx, sy, sw2, shh = designBox(sh)
				local swide = math.max(sw2 + r.Widen, r.MinWidth)
				local snx = if label.TextXAlignment == Enum.TextXAlignment.Left then sx
					elseif label.TextXAlignment == Enum.TextXAlignment.Right then sx + sw2 - swide
					else sx + sw2 / 2 - swide / 2
				placeIn(line.Shadow, sh.Parent :: Instance, snx, sy, swide, shh)
				line.Shadow.Rotation = sh.Rotation
				line.ShadowPos = line.Shadow.Position
			end
			local _, _, pw, ph = designBox(parent)
			line.PW, line.PH = math.max(pw, 1e-3), math.max(ph, 1e-3)
		end
		r.Last = nil
	end
	local function setRollText(r: Roll, text: string, animate: boolean, spec: any?)
		setText(r.Template, text)
		if r.TemplateShadow ~= nil then
			(r.TemplateShadow :: any).Text = text
		end
		if text == r.Text and not animate then
			local line = r.Lines[r.Cur]
			line.Label.Text = text
			if line.Shadow ~= nil then
				line.Shadow.Text = text
			end
			return
		end
		if not animate or text == r.Text then
			r.Text = text
			local line = r.Lines[r.Cur]
			line.Label.Text = text
			if line.Shadow ~= nil then
				line.Shadow.Text = text
			end
			r.R:set(0)
			r.Last = nil
			return
		end
		r.Text = text
		-- the new text comes in on the other line; the lines swap roles when it has landed
		local incoming = 3 - r.Cur
		local line = r.Lines[incoming]
		line.Label.Text = text
		if line.Shadow ~= nil then
			line.Shadow.Text = text
		end
		r.Incoming = incoming
		r.R:set(0)
		local roll = spec or T.Select.Name
		r.R:to(1, roll.Time, roll)
		local token = {}
		r.Token = token
		m:after(roll.Time + 0.001, function()
			if r.Token == token then
				r.Cur = incoming
				r.Incoming = nil
				r.R:set(0)
				r.Last = nil
			end
		end)
		r.Last = nil
	end
	local function paintRoll(r: Roll, alpha: number, dy: number, force: boolean)
		local rv = r.R.V
		-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) compared in place: the key table is made only when the roll repaints
		-- (the eight rolls built one each every frame)
		local last = r.Last
		if not force and last ~= nil and last[1] == rv and last[2] == alpha and last[3] == dy and last[4] == r.Cur and last[5] == r.Incoming then
			return
		end
		r.Last = { rv, alpha, dy, r.Cur, r.Incoming }
		local h = math.max(r.Height, 1)
		local visible = (r.Template :: GuiObject).Visible
		for i, line in r.Lines do
			if line.BasePos == nil then
				continue
			end
			local a, off = 0, 0
			if i == r.Cur then
				a = if r.Incoming ~= nil then 1 - rv else 1
				off = if r.Incoming ~= nil then -rv * h * 0.6 else 0
			elseif i == r.Incoming then
				a = rv
				off = (1 - rv) * h * 0.6
			end
			line.Label.Position = line.BasePos + UDim2.fromScale(0, (off + dy) / line.PH)
			line.Fader:Apply(a * alpha, force)
			line.Label.Visible = visible and a * alpha > 0.001
			if line.Shadow ~= nil and line.ShadowPos ~= nil then
				line.Shadow.Position = line.ShadowPos + UDim2.fromScale(0, (off + dy) / line.PH)
				line.ShadowFader:Apply(a * alpha, force)
				line.Shadow.Visible = visible and a * alpha > 0.001
			end
		end
	end

	local titleRoll = rollOf(P.Title, 300)
	local nameRoll = rollOf(P.ItemName, 400)
	local valueRolls: { Roll } = {}
	for i = 1, 6 do
		valueRolls[i] = rollOf(P.Stat[i].Value, 0, 260)
	end

	-- the open tab's white splat (I2): one runtime copy per tab, under all the tabs
	local tabSplats: { ImageLabel } = {}
	local tabSplatsR: { ImageLabel } = {} -- (2026-11-10) the updated tabs' right splats, one per tab beside tabSplats
	local tabTextures: { [number]: GuiObject } = {}
	do
		local template = P.Tab[1].Splat :: ImageLabel?
		local lowest = math.huge
		for _, t in P.Tab do
			lowest = math.min(lowest, (t.Button :: GuiObject).ZIndex)
		end
		for i = 1, 4 do
			local splat: ImageLabel
			if template ~= nil then
				splat = cloneOf(template, "WFTabSplat" .. i)
				for _, child in splat:GetChildren() do
					if child:IsA("GuiObject") then
						child:Destroy()
					end
				end
			else
				splat = make("ImageLabel", { Name = "WFTabSplat" .. i, Image = "rbxassetid://100490368720940", ScaleType = Enum.ScaleType.Fit })
			end
			splat.ImageColor3 = C.White
			splat.ZIndex = math.max(0, lowest - 1)
			splat.Visible = false
			splat.Parent = P.Tabs
			tabSplats[i] = splat
			-- (2026-11-10) the updated tabs: your second splat at the tab's right end (Splat Right), inked with the left one
			local right = P.Tab[1].SplatR :: ImageLabel?
			if right ~= nil then
				local twin = cloneOf(right, "WFTabSplatR" .. i)
				for _, child in twin:GetChildren() do
					if child:IsA("GuiObject") then
						child:Destroy()
					end
				end
				twin.ImageColor3 = C.White
				twin.ZIndex = math.max(0, lowest - 1)
				twin.Visible = false
				twin.Parent = P.Tabs
				tabSplatsR[i] = twin
			end
		end
		if template ~= nil then
			local was = template.Visible
			template.Visible = false
			fadeSkip[template] = true
			table.insert(restore, function()
				template.Visible = was
			end)
		end
		local rightTemplate = P.Tab[1].SplatR :: GuiObject?
		if rightTemplate ~= nil then
			local wasRight = rightTemplate.Visible
			rightTemplate.Visible = false
			fadeSkip[rightTemplate] = true
			table.insert(restore, function()
				rightTemplate.Visible = wasRight
			end)
		end
		-- the dark halftone (Tab Texture): the open tab wears it; the other tabs get a copy of PRIMARY's
		local texture = P.Tab[1].Texture :: GuiObject?
		if texture ~= nil then
			tabTextures[1] = texture
			for i = 2, 4 do
				local own = P.Tab[i].Texture
				if own ~= nil then
					tabTextures[i] = own
				else
					local copy = cloneOf(texture, "Texture", P.Tab[i].Button)
					tabTextures[i] = copy
				end
			end
			for _, tex in tabTextures do
				fadeSkip[tex] = true
			end
		end
	end

	-- the press splats at a button's left end (I3), under the button, in the button's own colour
	local splatArt = "rbxassetid://100490368720940"
	do
		local any = P.Splat.TR or P.Splat.BR or P.Splat.BL or P.Tab[1].Splat or P.TestSplat
		if any ~= nil and any:IsA("ImageLabel") and (any :: ImageLabel).Image ~= "" then
			splatArt = (any :: ImageLabel).Image
		end
	end
	type PressSplat = { Image: ImageLabel, Button: GuiObject, Color: Color3 }
	local pressSplats: { [GuiObject]: PressSplat } = {}
	local function pressSplatFor(button: GuiObject, color: Color3): PressSplat
		-- under the button and every template sibling (a splat must never cover a neighbour: SKINS / PASSIVES / BUY)
		local low = button.ZIndex
		for _, sibling in (button.Parent :: Instance):GetChildren() do
			if sibling:IsA("GuiObject") and not isRuntime(sibling) then
				low = math.min(low, sibling.ZIndex)
			end
		end
		local image = make("ImageLabel", {
			Name = "WFPressSplat",
			Image = splatArt,
			ImageColor3 = color,
			ScaleType = Enum.ScaleType.Fit,
			Visible = false,
			ZIndex = math.max(0, low - 1),
		}, button.Parent)
		local ps = { Image = image, Button = button, Color = color }
		pressSplats[button] = ps
		return ps
	end
	local function placePressSplat(ps: PressSplat)
		local button = ps.Button
		local parent = button.Parent
		if parent == nil then
			return
		end
		if ps.Image.Parent ~= parent then
			ps.Image.Parent = parent
		end
		local x, y, _, h = designBox(button)
		local size = T.Press.SplatSize * h
		local cx = x + T.Press.SplatInset * h
		local cy = y + h / 2
		placeIn(ps.Image, parent, cx - size / 2, cy - size / 2, size, size)
		ps.Image.Rotation = T.Press.SplatTurn
		ink:Track(ps.Image, ps.Image.Size, ps.Image.Rotation)
	end

	-- TEST's own white splat (I5), re-hosted under TEST when the import put it inside the button
	local testSplat: ImageLabel? = nil
	do
		local template = P.TestSplat
		if template ~= nil and template:IsA("ImageLabel") then
			local copy = cloneOf(template, "WFTestSplat")
			for _, child in copy:GetChildren() do
				if child:IsA("GuiObject") then
					child:Destroy()
				end
			end
			copy.Visible = false
			copy.ZIndex = math.max(0, math.min((P.Test :: GuiObject).ZIndex, (P.Side :: GuiObject).ZIndex) - 1) -- behind the whole bottom row
			copy.Parent = (P.Test :: GuiObject).Parent
			testSplat = copy
			local was = template.Visible
			template.Visible = false
			fadeSkip[template] = true
			table.insert(restore, function()
				template.Visible = was
			end)
		end
	end
	local function placeTestSplat()
		local splat = testSplat
		local template = P.TestSplat
		if splat == nil or template == nil then
			return
		end
		local x, y, w, h = designBox(template)
		-- the layout's spot when it has one (touch: 140 px, 15 px in from TEST's left end), in TEST's own Scale
		if Layout ~= nil and type(Layout.testSplat) == "function" and type(plan) == "table" then
			local ok, pos, size = pcall(Layout.testSplat, plan)
			if ok and typeof(pos) == "UDim2" and typeof(size) == "UDim2" then
				local bx, by, bw, bh = designBox(P.Test)
				local cx, cy = bx + pos.X.Scale * bw, by + pos.Y.Scale * bh
				w, h = size.X.Scale * bw, size.Y.Scale * bh
				x, y = cx - w / 2, cy - h / 2
			end
		end
		placeIn(splat, splat.Parent :: Instance, x, y, w, h)
		splat.Rotation = (template :: GuiObject).Rotation
		ink:Track(splat, splat.Size, splat.Rotation)
	end

	-- the grid: a runtime ScrollingFrame inside Grid (above its Fade), the cards and the three corner splats in it
	local scroller = Instance.new("ScrollingFrame")
	scroller.Name = "WFGrid"
	scroller.AnchorPoint = Vector2.new(0.5, 0.5)
	scroller.BackgroundTransparency = 1
	scroller.BorderSizePixel = 0
	scroller.ScrollBarThickness = 0
	scroller.ScrollingDirection = Enum.ScrollingDirection.Y
	scroller.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
	scroller.AutomaticCanvasSize = Enum.AutomaticSize.None
	scroller.ScrollingEnabled = false
	scroller.Selectable = false
	scroller.ClipsDescendants = true
	local gridTop = 1
	for _, child in P.Grid:GetChildren() do
		if child:IsA("GuiObject") then
			gridTop = math.max(gridTop, child.ZIndex)
		end
	end
	scroller.ZIndex = gridTop + 1 -- above the Grid's Fade (and the hidden prototypes)
	mark(scroller)
	scroller.Parent = P.Grid
	-- the Board's top: runtime layers (pop-up, toast, bubbles, glyphs, ring) go above everything the import drew
	local boardTop = 1
	for _, child in P.Board:GetChildren() do
		if child:IsA("GuiObject") then
			boardTop = math.max(boardTop, child.ZIndex)
		end
	end
	-- the template's cards and splats are prototypes: hidden while bound
	for _, card in P.Cards do
		local was = card.Visible
		card.Visible = false
		table.insert(restore, function()
			card.Visible = was
		end)
	end
	if P.SplatsBehind ~= nil then
		local sb = P.SplatsBehind :: GuiObject
		local was = sb.Visible
		sb.Visible = false
		table.insert(restore, function()
			sb.Visible = was
		end)
	end
	-- the soft ends (E8): the grid's own green over its top / bottom edge while there is more to scroll
	local fadeColor = C.Board
	do
		local f = P.Fade
		if f ~= nil and f:IsA("GuiObject") then
			if (f :: any).BackgroundTransparency < 0.5 then
				fadeColor = (f :: any).BackgroundColor3
			elseif (f:IsA("ImageLabel") or f:IsA("ImageButton")) then
				fadeColor = (f :: any).ImageColor3
			end
		end
	end
	local function edge(name: string, top: boolean): Frame
		local frame = make("Frame", { Name = name, BackgroundTransparency = 0, BackgroundColor3 = fadeColor, ZIndex = gridTop + 2, Visible = false }, P.Grid)
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = 90
		gradient.Transparency = if top
			then NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
			else NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) })
		gradient.Parent = frame
		return frame
	end
	local edgeTop = edge("WFEdgeTop", true)
	local edgeBottom = edge("WFEdgeBottom", false)

	local corner: { ImageLabel } = {}
	for i, key in { "TR", "BR", "BL" } do
		local template = P.Splat[key]
		local splat: ImageLabel
		if template ~= nil and template:IsA("ImageLabel") then
			splat = cloneOf(template, "WFSplat" .. key)
		else
			splat = make("ImageLabel", { Name = "WFSplat" .. key, Image = splatArt, ScaleType = Enum.ScaleType.Fit, ImageColor3 = C.White })
			splat.Rotation = ({ -12, -10, 18 })[i]
		end
		splat.ZIndex = 1
		splat.Visible = Motion.CornerSplats ~= false
		splat.Parent = scroller
		corner[i] = splat
	end
	local cornerBase: { Vector2 } = {}
	for i, key in { "TR", "BR", "BL" } do
		local template = P.Splat[key]
		if template ~= nil and template:IsA("GuiObject") then
			local _, _, w, h = designBox(template)
			cornerBase[i] = Vector2.new(w, h)
		else
			cornerBase[i] = PC.Behind[i].Size
		end
	end
	local cornerFaders = {}
	for i, splat in corner do
		cornerFaders[i] = Motion.fader(splat)
	end

	-- the 3-D gun (E11): LoadoutStage in the template's Stage, still unless dragged (no idle loops)
	local stageHost = P.Stage :: GuiObject
	do
		if stageHost:IsA("ImageLabel") or stageHost:IsA("ImageButton") then
			local stageImage = stageHost :: any
			local before = stageImage.ImageTransparency
			stageImage.ImageTransparency = 1
			table.insert(restore, function()
				(stageHost :: any).ImageTransparency = before
			end)
		end
		for _, child in stageHost:GetChildren() do
			if child:IsA("GuiObject") and not isRuntime(child) then
				local was = child.Visible
				child.Visible = false
				table.insert(restore, function()
					child.Visible = was
				end)
			end
		end
	end
	local stage = LoadoutStage.new(stageHost, {
		Calm = true,
		Layout = { Fit = "Side", Heading = math.rad(-12), Sway = 0 },
	})
	self.Preview = stage.Preview
	for _, d in stageHost:GetChildren() do
		if d.Name == "LoadoutStage" then
			mark(d)
		end
	end

	-- the toast (E12): the dark Kills panel shape, the text
	local toastFrame = make("Frame", { Name = "WFToast", ZIndex = boardTop + 3, Visible = false }, P.Board)
	local toastBg: GuiObject
	if P.KillsPanel ~= nil and P.KillsPanel:IsA("ImageLabel") then
		toastBg = cloneOf(P.KillsPanel, "Panel", toastFrame)
		toastBg.Position = UDim2.fromScale(0.5, 0.5)
		toastBg.Size = UDim2.fromScale(1, 1)
		toastBg.ZIndex = 1
	else
		toastBg = make("Frame", { Name = "Panel", BackgroundTransparency = 0, BackgroundColor3 = C.Tab, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 1 }, toastFrame)
		make("UICorner", { CornerRadius = UDim.new(0.2, 0) }, toastBg)
	end
	local toastLabel = make("TextLabel", {
		Name = "Text",
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.92, 30 / 64),
		FontFace = (P.KillsCount :: TextLabel).FontFace,
		TextColor3 = C.White,
		TextScaled = true,
		Text = "",
		ZIndex = 2,
	}, toastFrame)
	make("UITextSizeConstraint", { MaxTextSize = 100 }, toastLabel)

	-- the PASSIVES pop-up (M8, a stand-in in the frame's style until the user designs it, D11)
	local pas = make("Frame", { Name = "WFPassives", ZIndex = boardTop + 2, Visible = false, Active = true }, P.Board)
	do
		local bg: GuiObject
		if P.PanelRight:IsA("ImageLabel") then
			bg = cloneOf(P.PanelRight, "Panel", pas)
			bg.Position = UDim2.fromScale(0.5, 0.5)
			bg.Size = UDim2.fromScale(1, 1)
		else
			bg = make("Frame", { Name = "Panel", BackgroundTransparency = 0, BackgroundColor3 = C.Panel, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1) }, pas)
		end
		bg.ZIndex = 1
		bg.Rotation = 0
		for _, d in bg:GetChildren() do
			if d:IsA("GuiObject") then
				d:Destroy()
			end
		end
	end
	local font = (P.KillsCount :: TextLabel).FontFace
	local pasTitle = make("TextLabel", { Name = "Title", Position = UDim2.fromScale(0.5, 0.13), Size = UDim2.fromScale(0.84, 0.075), FontFace = font,
		TextColor3 = C.White, TextScaled = true, Text = "PASSIVES · 2 ON", ZIndex = 3 }, pas)
	make("UITextSizeConstraint", { MaxTextSize = 100 }, pasTitle)
	local toggleArt = (P.Tab[2].Button :: any).Image
	type PasRow = { [string]: any }
	local pasRows: { PasRow } = {}
	for j = 1, 3 do
		local ry = 0.25 + (j - 1) * 0.24
		local rowFrame = make("Frame", { Name = "Row" .. j, Position = UDim2.fromScale(0.5, ry + 0.1), Size = UDim2.fromScale(0.84, 0.2), ZIndex = 2 }, pas)
		local nameLabel = make("TextLabel", { Name = "Name", Position = UDim2.fromScale(0.357, 0.25), Size = UDim2.fromScale(0.714, 0.5 * 0.55),
			FontFace = font, TextColor3 = C.White, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, Text = "", ZIndex = 1 }, rowFrame)
		local descLabel = make("TextLabel", { Name = "Desc", Position = UDim2.fromScale(0.369, 0.7), Size = UDim2.fromScale(0.738, 0.4 * 0.5),
			FontFace = font, TextColor3 = C.Sub, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, Text = "", ZIndex = 1 }, rowFrame)
		local toggle = make("ImageButton", { Name = "Toggle", Position = UDim2.fromScale(0.857, 0.45), Size = UDim2.fromScale(0.286, 0.7),
			Image = toggleArt, ImageColor3 = C.Green, ScaleType = Enum.ScaleType.Stretch, AutoButtonColor = false, ZIndex = 2, Selectable = true }, rowFrame)
		local toggleLabel = make("TextLabel", { Name = "Label", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.7, 0.55), FontFace = font,
			TextColor3 = C.White, TextScaled = true, Text = "ON", ZIndex = 1 }, toggle)
		for _, l in { nameLabel, descLabel, toggleLabel } do
			make("UITextSizeConstraint", { MaxTextSize = 100 }, l)
		end
		pasRows[j] = { Frame = rowFrame, Name = nameLabel, Desc = descLabel, Toggle = toggle, ToggleLabel = toggleLabel }
	end

	-- the "-3,000" that rises from the coins (E7) and the "Soon!" bubbles of the "+" buttons
	local minusLabel = make("TextLabel", { Name = "WFCoinsMinus", ZIndex = boardTop + 4, Visible = false, FontFace = font, TextColor3 = C.White, TextScaled = true,
		TextStrokeTransparency = 0.6, Text = "" }, P.Board)
	make("UITextSizeConstraint", { MaxTextSize = 100 }, minusLabel)
	local function soonBubble(name: string): TextLabel
		local bubble = make("TextLabel", { Name = name, ZIndex = boardTop + 4, Visible = false, FontFace = font, TextColor3 = C.White, TextScaled = true,
			BackgroundTransparency = 0, BackgroundColor3 = C.Tab, Text = "Soon!" }, P.Board)
		make("UICorner", { CornerRadius = UDim.new(0.3, 0) }, bubble)
		make("UIPadding", { PaddingLeft = UDim.new(0.12, 0), PaddingRight = UDim.new(0.12, 0), PaddingTop = UDim.new(0.14, 0), PaddingBottom = UDim.new(0.14, 0) }, bubble)
		return bubble
	end
	local coinSoon = soonBubble("WFCoinsSoon")
	local gemSoon = soonBubble("WFGemsSoon")

	-- the gamepad focus ring (M13 / E9): white 4 px + a soft white glow
	local ring = make("Frame", { Name = "WFFocus", ZIndex = boardTop + 6, Visible = false }, P.Board)
	make("UICorner", { CornerRadius = UDim.new(0, 14) }, ring)
	local ringStroke = make("UIStroke", { Color = C.White, Thickness = 4, Transparency = 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, ring)
	ringStroke:SetAttribute("BaseThickness", 4)
	local glow = make("Frame", { Name = "Glow", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 0, 1, 0), ZIndex = 1 }, ring)
	make("UICorner", { CornerRadius = UDim.new(0, 18) }, glow)
	local glowStroke = make("UIStroke", { Color = C.White, Thickness = 12, Transparency = 0.75, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, glow)
	glowStroke:SetAttribute("BaseThickness", 12)
	local blankSelection = make("Frame", { Name = "WFNoSelection", BackgroundTransparency = 1, Size = UDim2.fromScale(0, 0) }, nil)

	-- console glyphs (LB / RB on the tabs, Y on TEST, X on SKINS, B on BACK)
	local glyphs: { [string]: ImageLabel } = {}
	local glyphKeys = { LB = Enum.KeyCode.ButtonL1, RB = Enum.KeyCode.ButtonR1, Y = Enum.KeyCode.ButtonY, X = Enum.KeyCode.ButtonX, B = Enum.KeyCode.ButtonB }
	for key, code in glyphKeys do
		local image = ""
		pcall(function()
			image = UserInputService:GetImageForKeyCode(code)
		end)
		local g = make("ImageLabel", { Name = "WFGlyph" .. key, Image = image, ScaleType = Enum.ScaleType.Fit, ZIndex = boardTop + 5, Visible = false }, P.Board)
		if image == "" then
			local t = make("TextLabel", { Name = "Text", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0,
				BackgroundColor3 = Color3.fromHex("3a3f4b"), FontFace = font, TextColor3 = C.White, TextScaled = true, Text = key, ZIndex = 1 }, g)
			make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, t)
		end
		glyphs[key] = g
	end

	-- the card prototype: Card2's rest parts, Card1's Selected parts (edge, halftone, name tag), Card3's lock
	-- the card prototype: Card2's rest pictures, Card1's Selected-only parts (edge, halftone, name tag), Card3's lock. Every
	-- part's box comes from the template itself, in card px from the slot's top-left: Rest from Card2 (a rest card at its
	-- slot), Sel from Card1 (the Selected look sits at slot + (-11, 0)); a part one look lacks is mapped through the plates.
	local protoParts: { [string]: Instance } = {}
	local cardBox: { Rest: { [string]: { number } }, Sel: { [string]: { number } } } = { Rest = {}, Sel = {} }
	local cardW, cardH = CARD.Size.X, CARD.Size.Y
	local PART_NAMES = { "Edge", "Plate", "Face", "Shade", "Texture", "Render", "Tag", "NameTag", "SelPlate", "SelFace", "SelShade", "SelTexture", "Name" }
	do
		local selected = P.Cards[1] :: Instance
		local rest = P.Cards[2] or P.Cards[4] or P.Cards[3] or selected
		local locked = P.Cards[3] or P.Cards[4]
		-- snapshots taken now (no screen fade can be running at bind), so a card built later never copies faded values
		local function snap(part: Instance): Instance
			local copy = part:Clone()
			strip(copy)
			return copy
		end
		local rx, ry, rw, rh = designBox(rest)
		if rest ~= selected and rw > 1 and rh > 1 then
			cardW, cardH = rw, rh
		end
		local sx, sy = designBox(selected)
		local slotSelX, slotSelY = sx - CARD.Sel.Plate[1], sy - CARD.Sel.Plate[2]
		local function rel(part: Instance, ox: number, oy: number): { number }
			local x, y, w, h = designBox(part)
			return { x - ox, y - oy, w, h }
		end
		for _, name in PART_NAMES do
			local r = if rest ~= selected then first(rest, name) else nil
			if r ~= nil and r:IsA("GuiObject") then
				cardBox.Rest[name] = rel(r, rx, ry)
				protoParts[name] = snap(r)
			end
			local s = first(selected, name)
			if s ~= nil and s:IsA("GuiObject") then
				cardBox.Sel[name] = rel(s, slotSelX, slotSelY)
				if protoParts[name] == nil then
					protoParts[name] = snap(s)
				end
			end
		end
		local lock = first(locked, "Lock", "Locked")
		if lock ~= nil and locked ~= nil and lock:IsA("GuiObject") then
			local lx, ly = designBox(locked)
			cardBox.Rest.Lock = rel(lock, lx, ly)
			cardBox.Sel.Lock = cardBox.Rest.Lock -- the lock stays on the rest box (the preview's lockG)
			protoParts.Lock = snap(lock)
		end
		-- the plates are needed by every map below: the preview's when the template has none
		cardBox.Rest.Plate = cardBox.Rest.Plate or table.clone(CARD.Rest.Plate)
		cardBox.Sel.Plate = cardBox.Sel.Plate or table.clone(CARD.Sel.Plate)
		local function map(b: { number }, from: { number }, to: { number }): { number }
			local kx, ky = to[3] / math.max(from[3], 1e-3), to[4] / math.max(from[4], 1e-3)
			return { to[1] + (b[1] - from[1]) * kx, to[2] + (b[2] - from[2]) * ky, b[3] * kx, b[4] * ky }
		end
		for name, b in cardBox.Sel do
			if cardBox.Rest[name] == nil then
				cardBox.Rest[name] = map(b, cardBox.Sel.Plate, cardBox.Rest.Plate)
			end
		end
		for name, b in cardBox.Rest do
			if cardBox.Sel[name] == nil then
				cardBox.Sel[name] = map(b, cardBox.Rest.Plate, cardBox.Sel.Plate)
			end
		end
	end
	self._cardBox = cardBox
	local function protoPart(name: string): Instance?
		local part = protoParts[name]
		if part == nil then
			return nil
		end
		local copy = part:Clone()
		copy.Name = name
		return copy
	end

	------------------------------------------------------------------------------------------------
	-- nodes over the template
	------------------------------------------------------------------------------------------------
	local N: { [string]: any } = {}
	if P.Background ~= nil then
		N.Bg = node(P.Background, { Bg = true, NoScale = true })
	end
	N.Tabs = {}
	for i, t in P.Tab do
		N.Tabs[i] = node(t.Button, { Grow = 0.05 })
		N.Tabs[i].On = m:val(if i == 1 then 1 else 0)
	end
	if P.Fade ~= nil and P.Fade:IsA("GuiObject") then
		N.GridFade = node(P.Fade, { NoScale = true })
	end
	N.Kills = node(P.Kills, { NoScale = true })
	N.Stage = node(stageHost, { NoFade = true })
	N.Test = node(P.Test, { Grow = 0.05 })
	N.Skins = node(P.Skins, { Grow = 0.05, Visibility = true })
	N.Passives = node(P.Passives, { Grow = 0.05, Visibility = true })
	N.Buy = node(P.Buy, { Grow = 0.05, Visibility = true })
	N.Favorite = if P.Favorite ~= nil then node(P.Favorite, { Grow = 0.05, Visibility = true }) else nil
	if N.Favorite ~= nil then
		N.Favorite.On = m:val(0) -- white while it's on (the design's two looks)
	end
	if P.Message ~= nil and P.Message:IsA("GuiObject") then
		N.Message = node(P.Message, { NoScale = true, Visibility = true })
	end
	N.Panels = { node(P.PanelLeft, { NoScale = true }), node(P.PanelRight, { NoScale = true }) }
	if P.BorderSplat ~= nil and P.BorderSplat:IsA("GuiObject") then
		N.Border = node(P.BorderSplat, { Bg = true, NoScale = true })
		if Motion.CornerSplats == false then
			P.BorderSplat.Visible = false
		end
	end
	N.Ribbons = {}
	N.RibbonLabels = {}
	for i, s in P.Stat do
		N.Ribbons[i] = node(s.Ribbon, { PopK = 0.06 })
		N.RibbonLabels[i] = node(s.Label, { PopK = 0.06 })
	end
	N.ValueA = {}
	for i = 1, 6 do
		N.ValueA[i] = m:val(1)
	end
	N.Cur = {}
	for key, cur in { Coins = P.Coins, Gems = P.Gems } do
		if cur ~= nil then
			local entry = { Node = node(cur.Frame, { NoScale = true }) }
			if cur.Plus ~= nil and cur.Plus:IsA("GuiObject") then
				entry.Plus = node(cur.Plus, { Grow = 0.05, ParentNode = entry.Node })
			end
			if cur.Icon ~= nil and cur.Icon:IsA("GuiObject") then
				entry.Icon = node(cur.Icon, { NoFade = true, PopK = 0.18 })
			end
			if cur.Amount ~= nil and cur.Amount:IsA("GuiObject") then
				entry.Amount = node(cur.Amount, { NoFade = true, PopK = 0.08 })
			end
			N.Cur[key] = entry
		end
	end
	N.Back = node(P.Back, { Grow = 0.05 })
	N.Title = { A = m:val(1), Dy = m:val(0) }
	N.Name = { A = m:val(1), Dy = m:val(0) }
	N.Toast = node(toastFrame, { NoScale = true, Visibility = true })
	N.Toast.A:set(0)
	N.Pas = node(pas, { Origin = Vector2.new(0.08, 0.95), Visibility = true })
	N.Pas.A:set(0)
	N.PasRows = {}
	for j, r in pasRows do
		local rowNode = node(r.Frame, { NoScale = true, ParentNode = N.Pas })
		rowNode.Toggle = node(r.Toggle, { ParentNode = rowNode })
		N.PasRows[j] = rowNode
	end
	N.Minus = { V = m:val(0) }
	N.Soon = { Coins = { Node = node(coinSoon, { NoFade = false, Visibility = true }) }, Gems = { Node = node(gemSoon, { NoFade = false, Visibility = true }) } }
	N.Soon.Coins.Node.A:set(0)
	N.Soon.Gems.Node.A:set(0)
	local killsV = m:val(0)
	local killsFixed: string? = nil
	local coinsV = m:val(0)
	local ringX, ringY, ringW, ringH, ringA = m:val(0), m:val(0), m:val(10), m:val(10), m:val(0)
	local scrollV = m:val(0)
	local scrollAnimating = false
	local scrollMax = 0
	local statNum: { any } = {}
	local statInfo: { { Suffix: string, Decimals: number }? } = {}
	for i = 1, 6 do
		statNum[i] = m:val(0)
		statInfo[i] = nil
	end

	-- every press splat (I3)
	local backSplat = pressSplatFor(P.Back, C.Red)
	local skinsSplat = pressSplatFor(P.Skins, C.Tab)
	local passivesSplat = pressSplatFor(P.Passives, C.Tab)
	-- (2026-11-10) the updated frame's price is your yellow splat: its press splat in its own colour
	local buySplat = pressSplatFor(P.Buy, if first(P.Buy, "Splat") ~= nil then ((C :: any).Price or C.Tab) else C.Tab)
	local _ = { backSplat, skinsSplat, passivesSplat, buySplat }

	------------------------------------------------------------------------------------------------
	-- data
	------------------------------------------------------------------------------------------------
	local function data(): any
		local d = if view ~= nil then view.Data else nil
		d = Model.norm(d)
		local now = m.T
		local any = false
		for _, o in wornOverlay do
			if o.Until > now then
				any = true
			end
		end
		if not any then
			return d
		end
		local copy = table.clone(d)
		copy.SkinByGun = table.clone(if type(d.SkinByGun) == "table" then d.SkinByGun else {})
		for id, o in wornOverlay do
			if o.Until > now then
				copy.SkinByGun[id] = o.Skin
			end
		end
		return copy
	end
	local function loadout(): any
		return if view ~= nil and type(view.Loadout) == "table" then view.Loadout else Model.loadoutOf(data(), nil)
	end
	local function current(): any
		return list[sel]
	end
	-- the item the centre shows (the gun in the skins view)
	local function itemShown(): any
		if viewName == "Skins" then
			return gun
		end
		return current()
	end

	------------------------------------------------------------------------------------------------
	-- layout (WeaponsFinalLayout, else the PC board)
	------------------------------------------------------------------------------------------------
	local G: any = nil -- the grid: WeaponsFinalLayout's plan.Grid with the fallbacks filled in (layout px)
	local boxes: any = nil -- { Pas = Rect, Toast = Rect } (layout px)
	local plan: any = nil -- the last Layout.apply plan (Canvas, Grid, Boxes, ShortLabels, TitleShown)
	local function rectOf(box: any): Rect?
		if typeof(box) == "Rect" then
			return box
		elseif type(box) == "table" and tonumber(box.x) ~= nil then
			return Rect.new(box.x, box.y, box.x + box.w, box.y + box.h)
		end
		return nil
	end
	local function gridFrom(g: any): any
		g = if type(g) == "table" then table.clone(g) else {}
		g.Spots = if type(g.Spots) == "table" and #g.Spots > 0 then g.Spots else PC.Spots
		g.Card = if typeof(g.Card) == "Vector2" then g.Card else PC.Card
		g.RowStep = tonumber(g.RowStep) or PC.RowStep
		g.PerRow = tonumber(g.PerRow) or PC.PerRow
		g.View = rectOf(g.View) or PC.View
		g.Board = boardSize
		local k = g.Card.X / PC.Card.X
		g.Behind = {}
		for i, b in PC.Behind do
			g.Behind[i] = { Size = cornerBase[i] * k, Offset = b.Offset * k }
		end
		return g
	end
	local function boxesFrom(md: string, pl: any): any
		local b: any = {}
		local planBoxes = if type(pl) == "table" and type(pl.Boxes) == "table" then pl.Boxes else {}
		b.Pas = rectOf(planBoxes.Passives)
		b.Toast = rectOf(planBoxes.Toast)
		local touch = md == "Phone" or md == "Tablet"
		local W, H = boardSize.X, boardSize.Y
		if b.Pas == nil then
			b.Pas = if touch then Rect.new(W - 14 - 380, if md == "Phone" then 120 else 190, W - 14, (if md == "Phone" then 120 else 190) + 260) else PC.Pas
		end
		if b.Toast == nil then
			local cx = if md == "Phone" then 610 elseif md == "Tablet" then 585 else 1040
			b.Toast = if touch then Rect.new(cx - 280, H - (if md == "Phone" then 70 else 76), cx + 280, H - (if md == "Phone" then 70 else 76) + 56) else PC.Toast
		end
		return b
	end
	local function shortLabels(): boolean
		if type(plan) == "table" and plan.ShortLabels ~= nil then
			return plan.ShortLabels == true
		end
		return mode == "Phone" or mode == "Tablet"
	end
	local function modeNow(): string
		if forcedMode ~= nil then
			return forcedMode :: string
		end
		local viewport = root.AbsoluteSize
		if viewport.X <= 1 then
			local camera = workspace.CurrentCamera
			viewport = if camera ~= nil then camera.ViewportSize else Vector2.new(1920, 1080)
		end
		if Layout ~= nil and type(Layout.mode) == "function" then
			local md = safe(Layout.mode, viewport, inputKind)
			if type(md) == "string" then
				return md
			end
		end
		if inputKind == "Touch" then
			return if viewport.Y < 500 then "Phone" else "Tablet"
		elseif inputKind == "Gamepad" then
			return "Console"
		elseif viewport.X / math.max(viewport.Y, 1) > 2.05 then
			return "Wide"
		end
		return "Desktop"
	end

	------------------------------------------------------------------------------------------------
	-- cards
	------------------------------------------------------------------------------------------------
	type Card = { [string]: any }
	local cardCache: { [string]: Card } = {}
	local function cardKey(entry: any): string
		return if entry.SkinId ~= nil then "skin:" .. tostring(gun and gun.Id) .. ":" .. entry.SkinId else "item:" .. entry.Id
	end

	-- the Lvl tag's stars (a skin): drawn as text (the game's crate screens draw ★ the same way)
	local function makeCard(entry: any): Card
		local frame = make("ImageButton", {
			Name = "Card_" .. (entry.SkinId or entry.Id),
			Image = "",
			ImageTransparency = 1,
			AutoButtonColor = false,
			Selectable = true,
			ZIndex = 2,
		}, nil)
		pcall(function()
			frame.SelectionImageObject = blankSelection
		end)
		local parts: { [string]: any } = {}
		-- the template's order (TREE.md): the white Edge under the Plate (it peeks out round it), the tag over the lock
		-- (2026-11-08) Sel* = the Selected look's own tilted pictures (the reworked frame), over the rest card's
		local z = { Edge = 1, Plate = 2, SelPlate = 2, Shadow = 2, Face = 3, SelFace = 3, Shade = 4, SelShade = 4, Texture = 5, SelTexture = 5, Shine = 6, Render = 7, Sheen = 8, Lock = 9, Tag = 10, NameTag = 11, Name = 12 }
		for _, name in { "Plate", "Edge", "SelPlate", "Shadow", "Face", "SelFace", "Shade", "SelShade", "Texture", "SelTexture", "Render", "Lock", "Tag", "NameTag", "Name" } do
			local part = protoPart(name)
			if part ~= nil and part:IsA("GuiObject") then
				part.AnchorPoint = Vector2.new(0.5, 0.5)
				part.Rotation = 0
				part.Visible = true
				part.ZIndex = z[name] -- siblings in the card; the part's own children keep their order (ZIndexBehavior Sibling)
				part.Parent = frame
				parts[name] = part
			end
		end
		-- the tag's text, stars for skins, the lock's parts
		local tag = parts.Tag
		parts.TagLabel = if tag ~= nil then labelOf(tag) else nil
		if tag ~= nil then
			local stars = make("TextLabel", { Name = "Stars", Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.86, 0.62), FontFace = font,
				TextColor3 = C.Star, TextScaled = true, Text = "", Visible = false, ZIndex = 12 }, tag)
			make("UIStroke", { Color = C.Dark, Thickness = 1.5, Transparency = 0 }, stars):SetAttribute("BaseThickness", 1.5)
			parts.Stars = stars
		end
		local lock = parts.Lock
		if lock ~= nil then
			parts.LockIcon = first(lock, "Icon", "Group 473", "Lock", "Padlock")
			parts.LockName = first(lock, "LockName") -- (2026-11-08) the reworked card: the item's name under the lock
			parts.LockPrice = first(lock, "Price", "Title", "Label")
			if parts.LockPrice == nil and parts.LockName == nil then
				for _, d in lock:GetChildren() do
					if d:IsA("TextLabel") then
						parts.LockPrice = d
					end
				end
			end
			parts.LockCoin = first(lock, "Coin")
			parts.LockShade, parts.LockShadeSel = first(lock, "Shade"), first(lock, "ShadeSel") -- (2026-11-08) the dark shade, in each look's shape
			if parts.LockPrice ~= nil then
				parts.PriceBase = { Pos = parts.LockPrice.Position, Size = parts.LockPrice.Size }
			end
		end
		parts.NameLabel = if parts.NameTag ~= nil then labelOf(parts.NameTag) else nil
		-- the sheen (E6): a white silhouette (the plate's picture) over the face's area, a band gradient sweeping across it
		local mask = parts.Plate or parts.Face
		if mask ~= nil and mask:IsA("ImageLabel") then
			local sheen = make("ImageLabel", { Name = "Sheen", Image = mask.Image, ImageColor3 = C.White, ScaleType = mask.ScaleType,
				SliceCenter = mask.SliceCenter, ImageTransparency = 0.25, Visible = false, ZIndex = z.Sheen }, frame)
			local gradient = make("UIGradient", {
				Rotation = 20,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.38, 1),
					NumberSequenceKeypoint.new(0.5, 0.2),
					NumberSequenceKeypoint.new(0.62, 1),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}, sheen)
			parts.Sheen = sheen
			parts.SheenGradient = gradient
		end
		-- (2026-11-08) Legendary cards: a white band flowing through the card behind the gun, as the bundle pop-up's does behind its chest (a white silhouette per look)
		if entry.Rarity == CardShine.Tier and not entry.Soon and Motion.LegendaryShine ~= false then
			for name, source in { ShineRest = parts.Plate, ShineSel = parts.SelPlate } do
				if source:IsA("ImageLabel") then
					parts[name] = CardShine.attach(make("ImageLabel", { Name = name, Image = source.Image, ImageColor3 = C.White, ScaleType = source.ScaleType,
						SliceCenter = source.SliceCenter, ImageTransparency = 1, Visible = false, ZIndex = z.Shine }, frame))
				end
			end
		end
		-- the render host: the template picture goes, the game's own 3-D gun comes (LoadoutStage.picture)
		local render = parts.Render
		if render ~= nil then
			if render:IsA("ImageLabel") or render:IsA("ImageButton") then
				render.ImageTransparency = 1
			end
			for _, d in render:GetChildren() do
				if d:IsA("GuiObject") then
					d:Destroy()
				end
			end
		end
		local c: Card = {
			Entry = entry,
			Key = cardKey(entry),
			Frame = frame,
			Parts = parts,
			Sel = m:val(0),
			Lift = m:val(0),
			LockV = m:val(0),
			LockS = m:val(1),
			LockDy = m:val(0),
			LockA = m:val(1),
			Sheen = m:val(0),
			TagS = m:val(0),
			TagA = m:val(0),
			A = m:val(1),
			Dy = m:val(0),
			Dx = m:val(0),
			S = m:val(1),
			Hov = m:val(0),
			Press = m:val(0),
			Selected = false,
			Faders = {},
			NameW = 172.4,
			Last = nil,
		}
		if render ~= nil then
			c.Picture = safe(LoadoutStage.picture, render, nil, nil)
		end
		return c
	end

	local function cardFaders(c: Card)
		local p = c.Parts
		local faders = {}
		for _, name in { "Plate", "Face", "Shade", "Shadow", "Edge", "Texture", "Render", "Tag", "NameTag", "Lock", "Sheen", "SelPlate", "SelFace", "SelShade", "SelTexture", "Name" } do
			if p[name] ~= nil then
				local skip = function(inst: Instance): boolean
					return inst ~= p[name] and ((name == "Lock" and (inst == p.LockIcon or (p.LockShadeSel ~= nil and (inst == p.LockShade or inst == p.LockShadeSel)))) or inst.Name == "UiFxHitArea")
				end
				faders[name] = Motion.fader(p[name], skip)
			end
		end
		if p.LockIcon ~= nil then
			faders.LockIcon = Motion.fader(p.LockIcon)
		end
		if p.LockShadeSel ~= nil and p.LockShade ~= nil then
			faders.LockShade = Motion.fader(p.LockShade)
			faders.LockShadeSel = Motion.fader(p.LockShadeSel)
		end
		c.Faders = faders
		c.Last = nil
	end

	-- paints a card's data (colours, the tag, the lock, the picture, the name tag's text)
	local function fillCard(c: Card)
		local e = c.Entry
		local p = c.Parts
		local isSkin = e.SkinId ~= nil
		local rarity = if e.Soon then "Soon" else (e.Rarity or "Common")
		local plate, face = Model.colors(rarity)
		c.Plate, c.Face = plate, face
		if p.Plate ~= nil and (p.Plate:IsA("ImageLabel") or p.Plate:IsA("ImageButton")) then
			p.Plate.ImageColor3 = plate
		end
		if p.Face ~= nil and (p.Face:IsA("ImageLabel") or p.Face:IsA("ImageButton")) then
			p.Face.ImageColor3 = face
		end
		if p.SelPlate ~= nil then
			p.SelPlate.ImageColor3 = plate
		end
		if p.SelFace ~= nil then
			p.SelFace.ImageColor3 = face
		end
		-- (2026-11-10) the card texture (sunburst, checker, corner accent, sparkles): white art in the rarity's light colour
		-- (only a texture marked TintByRarity: the 11-08 halftone keeps its white on the parked frame)
		local accent = if type(Model.accent) == "function" then Model.accent(rarity) else C.White
		for _, texName in { "Texture", "SelTexture" } do
			local tex = p[texName]
			if tex ~= nil then
				-- the texture keeps its own white; its child Accent (the corner band + triangle) takes the colour
				for _, d in { tex, tex:FindFirstChild("Accent") } do
					if (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d:GetAttribute("TintByRarity") == true then
						d.ImageColor3 = accent
					end
				end
			end
		end
		-- the tag: Lvl (items), stars (skins), DEFAULT, SOON
		local tagText = ""
		local stars = 0
		if isSkin then
			if e.SkinId == Model.DefaultSkin then
				tagText = "DEFAULT"
			else
				stars = e.Stars or 1
			end
		elseif e.Soon then
			tagText = "SOON"
		else
			tagText = e.LvlText or Model.levelText(e.Kills)
		end
		c.TagText = if stars > 0 then string.rep("★", stars) else tagText
		c.Stars = if stars > 0 then stars else nil
		if p.TagLabel ~= nil then
			setText(p.TagLabel, tagText)
			p.TagLabel.Visible = stars == 0
		end
		if p.Stars ~= nil then
			p.Stars.Text = string.rep("★", stars)
			p.Stars.Visible = stars > 0
		end
		if p.Tag ~= nil then
			p.Tag.Visible = isSkin or e.Soon == true -- (2026-11-08) guns carry no tag in the reworked frame
		end
		-- the lock: a gun you don't own (coin + price), a skin you don't own (where it drops)
		local locked = e.Locked == true or (isSkin and not e.Owned)
		c.Locked = locked
		local priceText = ""
		if locked then
			if isSkin then
				priceText = e.SourceText or ""
			elseif (e.Price or 0) > 0 then
				priceText = fmt(e.Price)
			end
		end
		c.PriceText = priceText
		if p.LockName ~= nil then
			if locked then
				setText(p.LockName, if isSkin then priceText else Model.shortName(e.Name or e.Id))
			end
			-- at least the layout's touch size (>= 14 pt), the card's own box on PC
			local minCard = if type(plan) == "table" and type(plan.MinCardText) == "number" then plan.MinCardText * 1.1 else 0
			p.LockName.Size = UDim2.fromScale(159 / 175, math.max(24, minCard) / 175)
		end
		-- (2026-11-10) every card names its item (your updated frame): white, grey on a locked card; a locked skin says where it drops
		if p.Name ~= nil then
			local text = if locked and isSkin then priceText else Model.shortName(e.Name or e.Id)
			local minName = if type(plan) == "table" and type(plan.MinCardText) == "number" then plan.MinCardText * 1.1 else 0
			local width, lines = 159, 1
			if minName > 0 then
				-- touch (>= 14 pt): the card's full width, and a name too long for one line at that size goes on two (at its middle space)
				width = 175
				if #text * 0.52 * (minName / 1.1) > width then
					local best: number? = nil
					for at in string.gmatch(text, "() ") do
						if best == nil or math.abs(at - #text / 2) < math.abs((best :: number) - #text / 2) then
							best = at
						end
					end
					if best ~= nil then
						text = string.sub(text, 1, best - 1) .. "\n" .. string.sub(text, best + 1)
						lines = 2
					end
				end
			end
			setText(p.Name, text)
			p.Name.TextColor3 = if locked then Color3.fromHex("928f86") else C.White
			local h = math.max(17, minName) * lines -- 17 card px = your 16.4 px Fredoka name (touch: the 14 pt minimum)
			p.Name.Size = UDim2.fromScale(width / 175, h / 175)
			p.Name.Position = UDim2.fromScale(87.2 / 175, math.min(124.9, 172 - h / 2) / 175)
		end
		if p.LockPrice ~= nil and locked then -- (unlocking: the old price fades out with the lock)
			setText(p.LockPrice, priceText)
			local base = p.PriceBase
			if base ~= nil then
				if isSkin then
					-- a source line: the card's width, no coin
					p.LockPrice.Position = UDim2.fromScale(0.5, (104 + 18) / 198)
					p.LockPrice.Size = UDim2.fromScale(159 / 175, 26 / 198)
				else
					p.LockPrice.Position = base.Pos
					p.LockPrice.Size = base.Size
				end
			end
		end
		if p.LockCoin ~= nil then
			p.LockCoin.Visible = locked and not isSkin and (e.Price or 0) > 0
		end
		-- the name tag: the item's name (a skin's name), fitted 28 -> 17 px; the tag stretches for long names
		local nameText = e.Name or e.Id
		if p.NameLabel ~= nil then
			setText(p.NameLabel, nameText)
		end
		local nf = CARD.NameFit
		local em = if string.find(nameText, "%l") then 0.53 else 0.62
		local fs = math.clamp(nf.Room / math.max(1, #nameText * em), nf.Min, nf.Max)
		c.NameW = math.max(172.4, #nameText * fs * 0.53 + nf.Pad)
		-- the picture (its fader re-records only the render's subtree, put back to authored values first)
		if c.Picture ~= nil then
			local itemId = if isSkin then (gun and gun.Id) else e.Id
			local skinId = if isSkin then (if e.SkinId == Model.DefaultSkin then nil else e.SkinId) else nil
			if not isSkin and itemId ~= nil and not e.Soon then
				local worn = Model.wornSkin(itemId, data(), ctx, loadout())
				skinId = if worn == Model.DefaultSkin then nil else worn
			end
			if c.PicItem ~= itemId or c.PicSkin ~= skinId then
				c.PicItem, c.PicSkin = itemId, skinId
				local renderFader = c.Faders.Render
				if renderFader ~= nil then
					renderFader:Apply(1, true)
				end
				safe(function()
					c.Picture:Set(itemId, skinId)
				end)
				for _, d in p.Render:GetDescendants() do
					if d:IsA("GuiObject") then
						d.Archivable = false
					end
				end
				if renderFader ~= nil then
					renderFader:Recapture()
				end
				c.Last = nil
			end
		end
		c.LockV:set(if locked then 1 else 0)
		c.LockS:set(1)
		c.LockDy:set(0)
		c.LockA:set(1)
		c.Last = nil
	end

	local function cardOf(entry: any): Card
		local key = cardKey(entry)
		local c = cardCache[key]
		if c == nil then
			c = makeCard(entry)
			cardFaders(c) -- once, from the fresh copy's authored values
			cardCache[key] = c
		end
		c.Entry = entry
		return c
	end

	local function spotOf(i: number): Vector2
		local spots = G.Spots
		if i <= #spots then
			return spots[i]
		end
		local per = G.PerRow
		local col = (i - 1) % per + 1
		local rowN = math.floor((i - 1) / per)
		local base = spots[col] or spots[1]
		return Vector2.new(base.X, base.Y + rowN * G.RowStep)
	end
	local contentH = 1
	local function cardScale(): number
		return G.Card.X / CARD.Size.X
	end

	-- the grid's frame, its canvas and the corner splats for `n` cards
	local function layoutGrid(n: number)
		local v = G.View :: Rect
		local vx, vy, vw, vh = v.Min.X, v.Min.Y, v.Width, v.Height
		placeIn(scroller, P.Grid, vx, vy, vw, vh)
		local k = cardScale()
		local bottom = vy + vh
		for i = 1, math.max(n, 1) do
			local s = spotOf(i)
			bottom = math.max(bottom, s.Y + G.Card.Y + 60 * k)
		end
		contentH = math.max(vh, bottom - vy + 10 * k)
		scroller.CanvasSize = UDim2.fromScale(1, contentH / vh)
		scrollMax = math.max(0, contentH - vh)
		scroller.ScrollingEnabled = scrollMax > 1
		-- the soft ends (E8) stay off: the real template shows the board's pattern behind the grid (Grid.Fade is hidden),
		-- so a solid overlay would cover it; the clip's straight edge is what shows
		edgeTop.Visible = false
		edgeBottom.Visible = false
		-- the corner splats keep their offsets from the corner cards (§5d), so 1, 2 or 4 cards stay framed
		if n > 0 then
			local spots: { Vector2 } = {}
			local sizes: { Vector2 } = {}
			local fromLayout = if Layout ~= nil and type(Layout.cornerSplatsOf) == "function" and G.FromLayout then safe(Layout.cornerSplatsOf, G.Raw, n) else nil
			if type(fromLayout) == "table" and fromLayout.TR ~= nil then
				for i, key in { "TR", "BR", "BL" } do
					local s = fromLayout[key]
					spots[i] = if s ~= nil and typeof(s.Center) == "Vector2" then s.Center else Vector2.zero
					sizes[i] = if s ~= nil and typeof(s.Size) == "Vector2" then s.Size else G.Behind[i].Size
				end
			else
				local per = G.PerRow
				local last = n
				local rowStart = per * math.floor((last - 1) / per) + 1
				local tr = spotOf(math.min(per, last))
				local br = spotOf(last)
				local bl = spotOf(rowStart)
				local cw, chh = G.Card.X, G.Card.Y
				spots = {
					Vector2.new(tr.X + cw + G.Behind[1].Offset.X, tr.Y + G.Behind[1].Offset.Y),
					Vector2.new(br.X + cw + G.Behind[2].Offset.X, br.Y + chh + G.Behind[2].Offset.Y),
					Vector2.new(bl.X + G.Behind[3].Offset.X, bl.Y + chh + G.Behind[3].Offset.Y),
				}
				for i = 1, 3 do
					sizes[i] = G.Behind[i].Size
				end
			end
			for i, splat in corner do
				local size = sizes[i]
				local c = spots[i]
				splat.Position = UDim2.fromScale((c.X - vx) / vw, (c.Y - vy) / contentH)
				splat.Size = UDim2.fromScale(size.X / vw, size.Y / contentH)
				splat.Visible = Motion.CornerSplats ~= false
			end
		else
			for _, splat in corner do
				splat.Visible = false
			end
		end
	end

	-- one card's frame and parts from its values (dirty-checked)
	local function paintCard(c: Card, force: boolean)
		local s = c.Sel.V
		local lift = c.Lift.V
		local scale = c.S.V * (1 + 0.04 * c.Hov.V - 0.04 * c.Press.V)
		local alpha = c.A.V * screenA.V
		-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) compared in place: the 14-value key table is made only when the card
		-- repaints (every card built one every frame); a nil Index is left out of the comparison, as #key did
		local dy, dx, lockV, lockS, lockDy, lockA = c.Dy.V, c.Dx.V, c.LockV.V, c.LockS.V, c.LockDy.V, c.LockA.V
		local sheen, tagS, tagA, index = c.Sheen.V, c.TagS.V, c.TagA.V, c.Index
		local last = c.Last
		if not force and last ~= nil and last[1] == s and last[2] == lift and last[3] == scale and last[4] == alpha and last[5] == dy
			and last[6] == dx and last[7] == lockV and last[8] == lockS and last[9] == lockDy and last[10] == lockA
			and last[11] == sheen and last[12] == tagS and last[13] == tagA and (index == nil or last[14] == index) then
			return
		end
		c.Last = { s, lift, scale, alpha, dy, dx, lockV, lockS, lockDy, lockA, sheen, tagS, tagA, index }
		local frame = c.Frame
		local p = c.Parts
		local v = G.View :: Rect
		local k = cardScale()
		local spot = spotOf(c.Index or 1)
		local cw, chh = G.Card.X, G.Card.Y
		local cx = spot.X - v.Min.X + cw / 2 + c.Dx.V
		local cy = spot.Y - v.Min.Y + chh / 2 + c.Dy.V
		frame.Position = UDim2.fromScale(cx / v.Width, cy / contentH)
		frame.Size = UDim2.fromScale(cw * scale / v.Width, chh * scale / contentH)
		frame.Visible = alpha > 0.001
		local W, H = cardW, cardH
		local function set(obj: GuiObject?, b: { number })
			if obj == nil then
				return
			end
			obj.Position = UDim2.fromScale((b[1] + b[3] / 2) / W, (b[2] + b[4] / 2) / H)
			obj.Size = UDim2.fromScale(b[3] / W, b[4] / H)
		end
		local R, S = cardBox.Rest, cardBox.Sel
		local function at(name: string): { number }?
			local a, b = R[name], S[name]
			if a == nil or b == nil then
				return a or b
			end
			return box4(a, b, s)
		end
		-- every part between its rest box and its Selected box (the template's own geometry)
		for _, name in { "Edge", "Plate", "Face", "Shade", "Texture", "SelPlate", "SelFace", "SelShade", "SelTexture" } do
			local b = at(name)
			if b ~= nil then
				set(p[name], b)
			end
		end
		-- (2026-11-10) the card's name tilts with the Selected look (your AK's: 5.85 degrees, counter-clockwise)
		if p.Name ~= nil then
			p.Name.Rotation = -5.85 * s
		end
		local shade = at("Shade") or at("Face")
		if shade ~= nil then
			set(p.Sheen, shade)
		end
		set(p.ShineRest, at("Plate") :: any)
		set(p.ShineSel, at("SelPlate") :: any)
		local art = at("Render")
		if art ~= nil then
			set(p.Render, { art[1], art[2] - CARD.Lift * lift, art[3], art[4] })
		end
		local tagB = at("Tag")
		if tagB ~= nil then
			set(p.Tag, tagB)
		end
		local lb = R.Lock or R.Plate
		set(p.Lock, lb)
		if p.NameTag ~= nil and S.NameTag ~= nil then
			local nb = S.NameTag
			local nw = c.NameW
			local grow = nw / 172.4 -- the preview's tag (172.4 wide) stretches for long names
			local ts = c.TagS.V
			-- it pops from 30 % / 70 % of its box (the preview's origin)
			local bx = nb[1] - (nw - 172.4) * CARD.NameFit.Shift
			local bw, bh = nb[3] * grow, nb[4]
			local ox, oy = bx + bw * 0.3, nb[2] + bh * 0.7
			set(p.NameTag, { ox + (bx - ox) * ts, oy + (nb[2] - oy) * ts, bw * ts, bh * ts })
			p.NameTag.Visible = ts > 0.001 and c.TagA.V > 0.001
		end
		-- the lock icon pops off on a purchase (M7)
		if p.LockIcon ~= nil and p.Lock ~= nil then
			local base = c.LockIconBase
			if base == nil then
				base = { Pos = p.LockIcon.Position, Size = p.LockIcon.Size }
				c.LockIconBase = base
			end
			local ls = c.LockS.V
			p.LockIcon.Position = base.Pos + UDim2.fromScale(0, c.LockDy.V / (lb[4] > 0 and lb[4] or 198))
			p.LockIcon.Size = UDim2.new(base.Size.X.Scale * ls, 0, base.Size.Y.Scale * ls, 0)
		end
		-- transparencies
		local f = c.Faders
		local texOn = if Motion.Textures ~= false then CARD.TextureAlpha / 0.25 else 0
		-- (2026-11-08) the Selected look's own pictures come in over the rest card, which then goes (never see-through)
		local selIn = math.clamp(s / 0.6, 0, 1)
		local restIn = 1 - math.clamp((s - 0.6) / 0.4, 0, 1)
		for name, fader in f do
			local a = alpha
			if name == "Edge" or name == "SelPlate" or name == "SelFace" or name == "SelShade" then
				a *= selIn
			elseif name == "SelTexture" then
				a *= selIn * texOn
			elseif name == "Plate" or name == "Face" or name == "Shade" then
				a *= restIn
			elseif name == "Texture" then
				a *= restIn * texOn
			elseif name == "Lock" then
				a *= math.clamp(c.LockV.V, 0, 1)
			elseif name == "LockIcon" then
				a *= math.clamp(c.LockV.V, 0, 1) * c.LockA.V
			elseif name == "LockShade" then
				a *= math.clamp(c.LockV.V, 0, 1) * restIn
			elseif name == "LockShadeSel" then
				a *= math.clamp(c.LockV.V, 0, 1) * selIn
			elseif name == "NameTag" then
				a *= c.TagA.V
			elseif name == "Sheen" then
				a = 0 -- the sheen draws by its gradient below
			end
			fader:Apply(a, force)
		end
		if p.Lock ~= nil then
			p.Lock.Visible = c.LockV.V > 0.001
		end
		if p.Sheen ~= nil then
			local sv = c.Sheen.V
			local on = Motion.RaritySheen ~= false and sv > 0 and sv < 1 and alpha > 0.01
			p.Sheen.Visible = on
			if on then
				p.Sheen.ImageTransparency = 1 - 0.8 * alpha
				p.SheenGradient.Offset = Vector2.new(-1.6 + 3.2 * sv, 0)
			end
		end
	end

	-- the Selected look on / off (M5)
	local function selectCard(c: Card, on: boolean, now: boolean?)
		if c.Selected == on and not now then
			return
		end
		c.Selected = on
		c.Frame.ZIndex = if on then 3 else 2
		if now then
			c.Sel:set(if on then 1 else 0)
			c.TagS:set(if on then 1 else 0)
			c.TagA:set(if on then 1 else 0)
			return
		end
		if on then
			c.Sel:spec(1, T.Select.Grow, 0)
			-- (2026-11-08) the Selected look has the rest card's size now: M5's grow is a quick pop of the card
			c.S:set(1)
			c.S:to(1.06, T.Select.Grow.Time * 0.5, "outQuad")
			c.S:to(1, T.Select.Grow.Time, "outBack", T.Select.Grow.Time * 0.5)
			c.TagS:set(0)
			c.TagA:set(0)
			c.TagS:to(1, T.Select.Tag.Time, T.Select.Tag, T.Select.Tag.Delay)
			c.TagA:to(1, T.Select.TagFade.Time, T.Select.TagFade, T.Select.TagFade.Delay)
			local rarity = c.Entry.Rarity
			-- (2026-11-08) a Legendary card has its flowing shine instead of this one sweep
			if Motion.RaritySheen ~= false and (rarity == "Epic" or (rarity == "Legendary" and Motion.LegendaryShine == false)) then
				c.Sheen:set(0)
				c.Sheen:to(1, T.Select.Sheen.Time, "linear", T.Select.Sheen.Delay)
			end
		else
			c.Sel:spec(0, T.Select.Shrink, 0)
			c.TagS:to(T.Select.TagOut.To, T.Select.TagOut.Time, T.Select.TagOut)
			c.TagA:to(0, T.Select.TagOut.Time, T.Select.TagOut)
		end
	end

	local wireCard: (c: Card) -> ()
	local dropCard: (key: string, c: Card) -> () -- (audit client_ui_lobby#24) defined with wireCard

	-- shows `entries` as the grid (cached cards come back; others are hidden)
	local function setCards(entries: { any })
		local keep: { [Card]: boolean } = {}
		local newCards = {}
		for i, entry in entries do
			local c = cardOf(entry)
			c.Index = i
			c.Selected = false
			c.Sel:set(0)
			c.TagS:set(0)
			c.TagA:set(0)
			c.Sheen:set(0)
			c.Hov:set(0)
			c.Lift:set(0)
			c.Press:set(0)
			c.Dx:set(0)
			c.Dy:set(0)
			c.S:set(1)
			c.A:set(1)
			c.Frame.ZIndex = 2
			c.Frame.Parent = scroller
			fillCard(c)
			wireCard(c)
			keep[c] = true
			newCards[i] = c
		end
		for _, c in cards do
			if not keep[c] then
				c.Frame.Parent = nil
			end
		end
		-- (2026-11-12, audit client_ui_lobby#24) skin cards no longer in the grid go (opening SKINS on 20 guns used to
		-- keep ~200 hidden cards, each with its own 3-D picture, until Destroy); gun cards stay cached as before
		for key, c in cardCache do
			if not keep[c] and string.sub(key, 1, 5) == "skin:" then
				dropCard(key, c)
			end
		end
		cards = newCards
		layoutGrid(#cards)
		for _, c in cards do
			c.Last = nil
		end
		linkGraph()
	end

	------------------------------------------------------------------------------------------------
	-- the centre (name, kills, the 3-D gun), the stats, the side buttons
	------------------------------------------------------------------------------------------------
	local stageShown: { Id: string?, Skin: string? } = { Id = nil, Skin = nil }
	local function stageFor(entry: any): (string?, string?, any)
		local item = itemShown()
		if item == nil then
			return nil, nil, { Kind = "Gun" }
		end
		local id = item.Id
		local kind = Model.kindOf(id, ctx)
		local soon = item.Soon == true
		local skin: string? = nil
		if not soon and kind ~= "Ability" then
			if viewName == "Skins" and entry ~= nil and entry.SkinId ~= nil then
				skin = entry.SkinId
			else
				skin = Model.wornSkin(id, data(), ctx, loadout())
			end
			if skin == Model.DefaultSkin then
				skin = nil
			end
		end
		return id, skin, { Locked = false, Soon = soon, Kind = kind }
	end
	local function showStage(entry: any, how: string)
		local id, skin, state = stageFor(entry)
		stageShown.Id, stageShown.Skin = id, skin
		safe(function()
			stage:Show(id, skin, state, how)
		end)
		self.Preview = stage.Preview
	end

	local function setStatValue(i: number, text: string, animate: boolean, from: number?)
		local n, suffix, decimals = parseValue(text)
		local r = valueRolls[i]
		if n ~= nil then
			statInfo[i] = { Suffix = suffix, Decimals = decimals }
			r.Text = text
			setText(r.Template, text)
			if animate then
				if from ~= nil then
					statNum[i]:set(from)
				end
				statNum[i]:spec(n, T.Select.Count, 0)
			else
				statNum[i]:set(n)
			end
			r.R:set(0)
			r.Incoming = nil
			r.Last = nil
		else
			statInfo[i] = nil
			setRollText(r, text, animate, T.Select.Roll)
		end
	end

	local passiveToggleAt = -math.huge
	local function fillPassives()
		local item = itemShown()
		local id = if item ~= nil then item.Id else nil
		local rows = if id ~= nil then Model.passives(id, data(), ctx) else {}
		local count = 0
		for _, r in rows do
			if r.On then
				count += 1
			end
		end
		pasTitle.Text = "PASSIVES " .. Model.DOT .. " " .. tostring(count) .. " ON"
		for j, r in pasRows do
			local p = rows[j]
			r.Frame.Visible = p ~= nil
			if p ~= nil then
				r.Name.Text = p.Name
				r.Desc.Text = if p.Unlocked then p.Text else string.format("Unlocks at %d kills", p.Need)
				r.ToggleLabel.Text = if not p.Unlocked then "🔒" elseif p.On then "ON" else "OFF"
				r.Toggle.ImageColor3 = if p.Unlocked and p.On then C.Green else C.Off
				r.Passive = p
			end
		end
	end

	-- (2026-11-08) FAVORITE: saved per gun (actions.Favorite -> RequestSetFavorite); white + its splat while on
	local sideShown = { Buy = false, Skins = false, Passives = false, Favorite = false }
	local favSplat: ImageLabel? = nil
	do
		local template = P.FavoriteSplat
		if template ~= nil and template:IsA("ImageLabel") then
			local copy = cloneOf(template, "WFFavoriteSplat")
			for _, child in copy:GetChildren() do
				if child:IsA("GuiObject") then
					child:Destroy()
				end
			end
			copy.Visible = false
			copy.ZIndex = math.max(0, (P.Favorite :: GuiObject).ZIndex - 1)
			copy.Parent = P.Side
			favSplat = copy
			local was = template.Visible
			template.Visible = false
			fadeSkip[template] = true
			table.insert(restore, function()
				template.Visible = was
			end)
		end
	end
	local favLit: boolean? = nil
	local function favoriteOn(id: string): boolean
		local o = favOverlay[id]
		if o ~= nil then
			if o.Until > m.T then
				return o.On
			end
			favOverlay[id] = nil
		end
		return Model.isFavorite(id, data())
	end
	local function refreshFavorite(now: boolean)
		local n = N.Favorite
		if n == nil then
			return
		end
		local item = itemShown()
		local on = sideShown.Favorite and item ~= nil and not item.Soon and favoriteOn(item.Id)
		if on == favLit and not now then
			return
		end
		local instant = now or favLit == nil
		favLit = on
		if instant then
			n.On:set(if on then 1 else 0)
		else
			n.On:to(if on then 1 else 0, 0.16, "outQuad")
		end
		local splat = favSplat
		if splat ~= nil then
			local x, y, w, h = designBox(P.FavoriteSplat)
			placeIn(splat, P.Side, x, y, w, h)
			splat.Rotation = (P.FavoriteSplat :: GuiObject).Rotation
			ink:Track(splat, splat.Size, splat.Rotation)
			if on then
				if instant then
					ink:Show(splat)
				else
					ink:Land(splat, C.White, 0)
				end
			elseif instant then
				ink:Hide(splat)
			else
				ink:Dry(splat, Motion.Ink.Dry)
			end
		end
	end

	-- M6: the side buttons that apply now pop in (+0.16 + 0.035 j, 0.28 Back Out), the others shrink out
	local function layoutSide(now: boolean)
		local item = itemShown()
		local want = { Buy = false, Skins = false, Passives = false, Favorite = false }
		if item ~= nil then
			want = Model.side(item.Id, data(), ctx, viewName)
		end
		if openState == "Closing" or openState == "Closed" then
			want = { Buy = false, Skins = false, Passives = false, Favorite = false }
		end
		setText(P.SkinsLabel, if viewName == "Skins" then "ALL GUNS" else "EDIT")
		if item ~= nil and want.Buy then
			setText(P.BuyLabel, fmt(item.Price or Model.price(item.Id, ctx)))
		end
		local order = { { "Favorite", N.Favorite }, { "Skins", N.Skins }, { "Passives", N.Passives }, { "Buy", N.Buy } }
		local j = 0
		for _, pair in order do
			local key, n = pair[1], pair[2]
			if n == nil then
				continue
			end
			local on = want[key] == true
			if now then
				sideShown[key] = on
				n.S:set(if on then 1 else 0)
				n.A:set(if on then 1 else 0)
			elseif on and not sideShown[key] then
				sideShown[key] = true
				j += 1
				local d = T.Side.Pop.Delay + T.Side.Pop.Stagger * (j - 1)
				n.S:set(0)
				n.A:set(0)
				n.S:to(1, T.Side.Pop.Time, T.Side.Pop, d)
				n.A:to(1, T.Side.PopFade.Time, T.Side.PopFade, d)
			elseif not on and sideShown[key] then
				sideShown[key] = false
				n.S:to(T.Side.Out.To, T.Side.Out.Time, T.Side.Out)
				n.A:to(0, T.Side.Out.Time, T.Side.Out)
			end
		end
		-- (2026-11-08) the pop-up stays while its gun has passives (EDIT opens it for a gun with no skins)
		if passivesOpen and (item == nil or #Model.passives(item.Id, data(), ctx) == 0) then
			self:_passives(false)
		end
		refreshFavorite(now)
		linkGraph()
	end

	local function markSeen(id: string)
		local keys = safe(WeaponsModel.newKeys, id, data(), ctx)
		if type(keys) ~= "table" or #keys == 0 then
			return
		end
		local fresh = {}
		for _, k in keys do
			if not seenSent[k] then
				seenSent[k] = true
				table.insert(fresh, k)
			end
		end
		if #fresh > 0 then
			safe(actions.MarkSeen, fresh)
		end
	end

	-- the centre and the stats for the selected entry (now = no motion)
	local function showItem(now: boolean)
		local entry = current()
		local item = itemShown()
		if item == nil then
			return
		end
		local nameText = string.upper(item.Name or item.Id)
		setRollText(nameRoll, nameText, not now, T.Select.Name)
		local kills = if item.Soon then 0 else (item.Kills or 0)
		killsFixed = if item.Soon then Model.None else nil
		if now then
			killsV:set(kills)
		else
			killsV:spec(kills, T.Select.Kills, 0)
		end
		-- the 3-D gun: the old one shrinks (0.10 Quad In), the new pops from 0.85 (0.24 Back Out at +0.06)
		if now then
			showStage(entry, "Instant")
			N.Stage.S:set(1)
		else
			N.Stage.S:spec(T.Select.GunOut.To, T.Select.GunOut, 0)
			local token = {}
			N.Stage.Token = token
			m:after(T.Select.GunIn.Delay, function()
				if N.Stage.Token ~= token then
					return
				end
				showStage(current(), "Swap")
				N.Stage.S:set(T.Select.GunIn.From)
				N.Stage.S:spec(1, T.Select.GunIn, 0)
			end)
		end
		-- stats: numbers count, words roll, 35 ms apart; each ribbon bumps
		local stats = Model.stats(item.Id, data(), ctx)
		local short = shortLabels()
		for i = 1, 6 do
			local r = stats[i]
			setText(P.Stat[i].Label, if short then r.Short else r.Label)
			if now then
				setStatValue(i, r.Value, false)
			else
				m:after(T.Select.StatStagger * (i - 1), function()
					setStatValue(i, r.Value, true)
					popIt(N.Ribbons[i], T.Select.Ribbon.Time)
					popIt(N.RibbonLabels[i], T.Select.Ribbon.Time)
				end)
			end
		end
		layoutSide(now)
		if passivesOpen then
			fillPassives()
		end
		markSeen(item.Id)
	end

	------------------------------------------------------------------------------------------------
	-- the toast, the deny line, the coins
	------------------------------------------------------------------------------------------------
	local toastToken = {}
	local function toast(text: string, hold: number?)
		if text == "" then
			return
		end
		toastText = text
		toastLabel.Text = text
		local n = N.Toast
		n.A:set(0)
		n.Dy:set(T.Toast.In.From)
		n.A:to(1, T.Toast.InFade.Time, T.Toast.InFade)
		n.Dy:to(0, T.Toast.In.Time, T.Toast.In)
		local h = hold or T.Toast.Hold
		n.A:to(0, T.Toast.Out.Time, T.Toast.Out, h)
		local token = {}
		toastToken = token
		m:after(h + T.Toast.Out.Time, function()
			if toastToken == token then
				toastText = ""
			end
		end)
	end
	self._toast = toast

	local function showMessage(text: string)
		local n = N.Message
		if n == nil then
			toast(text, T.Toast.ShortHold)
			return
		end
		setText(P.Message, text)
		messageShown = true
		n.A:set(0)
		n.A:to(1, T.Buy.Message.Time, T.Buy.Message)
		n.A:to(0, T.Buy.MessageOut.Time, T.Buy.MessageOut, T.Buy.MessageHold)
		m:after(T.Buy.MessageHold + T.Buy.MessageOut.Time, function()
			if n.A:rest() == 0 then
				messageShown = false
			end
		end)
	end

	-- a centre point (layer px) and a box size of a GuiObject, for the ink
	local function inkCentre(obj: GuiObject): (Vector2, Vector2)
		return ink:CentreOf(obj)
	end

	------------------------------------------------------------------------------------------------
	-- the motions
	------------------------------------------------------------------------------------------------
	local function pressButton(n: Node, ps: PressSplat?, drops: number?, hold: number?)
		tap(n)
		if ps ~= nil and Motion.InkFx ~= false then
			placePressSplat(ps)
			ink:Click(ps.Image, ps.Color, drops or T.Press.Drops, hold or T.Press.SplatHold)
		end
	end

	-- M5 + I4: a card pressed
	local function selectIndex(i: number, via: string)
		local c = cards[i]
		if c == nil or openState == "Closing" or openState == "Closed" then
			return
		end
		local entry = c.Entry
		if entry.Soon then
			c.Press:to(1, T.Press.CardDown.Time, "inQuad")
			c.Press:to(0, T.Press.Up.Time, "outBack", T.Press.CardDown.Time)
			c.Dx:play(shakeShape, T.Buy.Shake.Time)
			playSound("UiError")
			toast(Model.toast("Soon"), T.Toast.ShortHold)
			return
		end
		if via ~= "focus" then
			c.Press:to(1, T.Press.CardDown.Time, "inQuad")
			c.Press:to(0, T.Press.Up.Time, "outBack", T.Press.CardDown.Time)
			if Motion.InkFx ~= false then
				local centre, size = inkCentre(c.Frame)
				ink:Spray(centre, math.max(size.X, size.Y) * 0.45, T.Select.Drops, c.Face or C.White)
			end
		end
		if i == sel then
			-- the selected card again: an owned gun with skins opens SKINS (D14: A on the selected card)
			if viewName == "Guns" and via ~= "focus" then
				local item = current()
				if item ~= nil and Model.side(item.Id, data(), ctx, "Guns").Skins then
					self:_skins(true)
				end
			end
			return
		end
		local old = cards[sel]
		if old ~= nil then
			selectCard(old, false)
		end
		sel = i
		selectCard(c, true)
		if viewName == "Skins" then
			local skin = entry
			if skin.Owned then
				local gunId = gun and gun.Id
				if gunId ~= nil then
					if type(actions.WearSkin) == "function" then
						safe(actions.WearSkin, gunId, skin.SkinId)
					elseif type(actions.Equip) == "function" and safe(WeaponsModel.equipped, gunId, loadout(), ctx) == true then
						safe(actions.Equip, gunId, skin.SkinId)
					end
					wornOverlay[gunId] = { Skin = skin.SkinId, Until = m.T + Final.WornHold }
					for _, other in list do
						other.Worn = other.SkinId == skin.SkinId
					end
					toast(Model.toast("Worn", { Name = gun.Name, SkinName = skin.Name }), T.Toast.ShortHold)
				end
			else
				toast(Model.toast("Source", { Source = skin.Source }), T.Toast.ShortHold)
			end
		end
		showItem(false)
	end

	-- (2026-11-10) the open tab's ink: its left splat and, with the updated tabs, its right one (both take the same ink call)
	local function tabInk(op: string, i: number, ...: any)
		for _, set in { tabSplats, tabSplatsR } do
			local splat = set[i]
			if splat ~= nil then
				(ink :: any)[op](ink, splat, ...)
			end
		end
	end

	-- the open tab's splat (I2) and the tab colours
	local function placeTabSplats()
		-- (2026-11-10) the updated tabs (a SplatR in the template): your two pictures at the tab's two ends, scaled by its height
		-- (WeaponsMotion.Ink.TabSplats, px in the 146 x 48 tab button), under all the tabs as before
		local pair = (Motion.Ink :: any).TabSplats
		if P.Tab[1].SplatR ~= nil and type(pair) == "table" then
			for i, splat in tabSplats do
				local x, y, w, h = designBox(P.Tab[i].Button :: GuiObject)
				local k = h / pair.Button[2]
				local l, r = pair.Left, pair.Right
				placeIn(splat, P.Tabs, x + l[1] * k, y + l[2] * k, l[3] * k, l[4] * k)
				splat.Rotation = 0
				ink:Track(splat, splat.Size, 0)
				local twin = tabSplatsR[i]
				if twin ~= nil then
					placeIn(twin, P.Tabs, x + w + r[1] * k, y + r[2] * k, r[3] * k, r[4] * k)
					twin.Rotation = 0
					ink:Track(twin, twin.Size, 0)
				end
			end
			return
		end
		-- the layout's spot for the open tab's splat, in the tab's own Scale (board: 21 px left of it, 110 px; touch:
		-- 1.6 x the tab's height at its left end)
		local fromLayout: { UDim2 }? = nil
		if Layout ~= nil and type(Layout.tabSplat) == "function" and type(plan) == "table" then
			local ok, pos, size = pcall(Layout.tabSplat, plan)
			if ok and typeof(pos) == "UDim2" and typeof(size) == "UDim2" then
				fromLayout = { pos, size }
			end
		end
		for i, splat in tabSplats do
			local button = P.Tab[i].Button :: GuiObject
			local x, y, w, h = designBox(button)
			local touch = mode == "Phone" or mode == "Tablet"
			local cx, cy, size
			if fromLayout ~= nil then
				local pos, sz = fromLayout[1], fromLayout[2]
				cx, cy = x + pos.X.Scale * w, y + pos.Y.Scale * h
				size = math.max(sz.X.Scale * w, sz.Y.Scale * h)
			elseif touch then
				local ts = Motion.Ink.TouchTabSplat
				size = ts.Size * h
				cx = x + ts.Inset * h
				cy = y + h / 2
			else
				local ts = Motion.Ink.TabSplat
				local k = h / ts.TabHeight
				size = ts.Size * k
				cx = x + ts.OffsetX * k
				cy = y + h / 2 + ts.OffsetY * k
			end
			placeIn(splat, P.Tabs, cx - size / 2, cy - size / 2, size, size)
			local template = P.Tab[1].Splat
			splat.Rotation = if template ~= nil then (template :: GuiObject).Rotation else -Motion.Ink.TabSplat.Turn
			ink:Track(splat, splat.Size, splat.Rotation)
		end
	end

	-- M2: a tab switch
	local function setTab(i: number, instant: boolean?)
		i = math.clamp(i, 1, #Model.Tabs)
		if openState == "Closing" or openState == "Closed" then
			return
		end
		local oldTab = tab
		local sameTab = i == oldTab and viewName == "Guns"
		if sameTab and not instant then
			tap(N.Tabs[i])
			return
		end
		transitionSerial += 1
		local serial = transitionSerial
		tab = i
		if passivesOpen then
			self:_passives(false)
		end
		for j, n in N.Tabs do
			n.On:to(if j == i then 1 else 0, T.Tab.Colour.Time, T.Tab.Colour)
		end
		if instant then
			for j, n in N.Tabs do
				n.On:set(if j == i then 1 else 0)
			end
		end
		if not instant then
			tap(N.Tabs[i])
			tabInk("Dry", oldTab, T.Tab.SplatDry.Time)
			if Motion.InkFx ~= false then
				tabInk("Land", i, C.White, T.Tab.SplatDrops)
			else
				tabInk("Show", i)
			end
		else
			for j in tabSplats do
				tabInk(if j == i then "Show" else "Hide", j)
			end
		end
		local wasSkins = viewName == "Skins"
		viewName = "Guns"
		gun = nil
		local entries = Model.items(i, data(), ctx, loadout())
		local pick = 1
		if instant then
			list = entries
			sel = math.clamp(pick, 1, math.max(1, #list))
			setCards(list)
			scrollV:set(0)
			for j, c in cards do
				selectCard(c, j == sel, true)
			end
			if wasSkins then
				setRollText(titleRoll, "CUSTOMIZATION", false)
			end
			showItem(true)
			return
		end
		-- the old cards fold out (fade + Y +10, 15 ms apart); then the tab's own rise (35 ms apart)
		local olds = cards
		for j, c in olds do
			local d = T.Tab.CardsOut.Stagger * (j - 1)
			c.A:to(0, T.Tab.CardsOut.Time, T.Tab.CardsOut, d)
			c.Dy:to(T.Tab.CardsOut.To, T.Tab.CardsOut.Time, T.Tab.CardsOut, d)
		end
		if wasSkins then
			setRollText(titleRoll, "CUSTOMIZATION", true, T.Skins.Title)
		end
		scrollV:spec(0, T.Tab.Scroll, 0)
		scrollAnimating = true
		busyUntil = m.T + T.Tab.InAfter + T.Tab.CardsOut.Stagger * #olds
		m:after(T.Tab.InAfter + T.Tab.CardsOut.Stagger * #olds, function()
			if serial ~= transitionSerial then
				return
			end
			list = entries
			sel = pick
			setCards(list)
			for j, c in cards do
				local d = T.Tab.CardsIn.Stagger * (j - 1)
				c.A:set(0)
				c.Dy:set(T.Tab.CardsIn.From)
				c.A:to(1, T.Tab.CardsInFade.Time, T.Tab.CardsInFade, d)
				c.Dy:to(0, T.Tab.CardsIn.Time, T.Tab.CardsIn, d)
			end
			m:after(T.Tab.CardsIn.Stagger * #list + T.Tab.SelectAfter, function()
				if serial ~= transitionSerial then
					return
				end
				local c = cards[sel]
				if c ~= nil then
					selectCard(c, true)
				end
			end)
			showItem(false)
		end)
	end
	self._setTab = setTab

	-- M9: the SKINS view (and back to the guns)
	function self._skins(_self: any, on: boolean)
		if on == (viewName == "Skins") or openState == "Closing" or openState == "Closed" then
			return
		end
		local item = if on then current() else gun
		if item == nil then
			return
		end
		transitionSerial += 1
		local serial = transitionSerial
		pressButton(N.Skins, skinsSplat)
		if passivesOpen then
			self:_passives(false)
		end
		local olds = cards
		for j, c in olds do
			local d = T.Skins.CardsOut.Stagger * (j - 1)
			c.A:to(0, T.Skins.CardsOut.Time, T.Skins.CardsOut, d)
			c.S:to(T.Skins.CardsOut.To, T.Skins.CardsOut.Time, T.Skins.CardsOut, d)
		end
		scrollV:spec(0, T.Tab.Scroll, 0)
		scrollAnimating = true
		setRollText(titleRoll, if on then string.upper(item.Name) .. " SKINS" else "CUSTOMIZATION", true, T.Skins.Title)
		busyUntil = m.T + T.Skins.InAfter + T.Skins.CardsOut.Stagger * #olds
		m:after(T.Skins.InAfter + T.Skins.CardsOut.Stagger * #olds, function()
			if serial ~= transitionSerial then
				return
			end
			if on then
				gun = item
				viewName = "Skins"
				list = Model.skins(item.Id, data(), ctx, loadout())
				local worn = Model.wornSkin(item.Id, data(), ctx, loadout())
				sel = 1
				for j, s in list do
					if s.SkinId == worn then
						sel = j
					end
				end
			else
				viewName = "Guns"
				list = Model.items(tab, data(), ctx, loadout())
				sel = 1
				for j, e in list do
					if e.Id == item.Id then
						sel = j
					end
				end
				gun = nil
			end
			setCards(list)
			for j, c in cards do
				local d = T.Skins.CardsIn.Stagger * (j - 1)
				c.A:set(0)
				c.S:set(T.Skins.CardsIn.From)
				c.A:to(1, T.Skins.CardsInFade.Time, T.Skins.CardsInFade, d)
				c.S:to(1, T.Skins.CardsIn.Time, T.Skins.CardsIn, d)
			end
			m:after(T.Skins.CardsIn.Stagger * math.min(9, #list) + T.Skins.SelectAfter, function()
				if serial ~= transitionSerial then
					return
				end
				local c = cards[sel]
				if c ~= nil then
					selectCard(c, true)
				end
			end)
			showItem(false)
			layoutSide(false)
		end)
	end

	-- M8: the PASSIVES pop-up
	function self._passives(_self: any, on: boolean)
		if on == passivesOpen then
			return
		end
		passivesOpen = on
		local n = N.Pas
		if on then
			fillPassives()
			pas.Visible = true
			n.S:set(T.Passives.Open.From)
			n.A:set(0)
			n.S:to(1, T.Passives.Open.Time, T.Passives.Open)
			n.A:to(1, T.Passives.OpenFade.Time, T.Passives.OpenFade)
			for j, rn in N.PasRows do
				local d = T.Passives.Rows.Delay + T.Passives.Rows.Stagger * (j - 1)
				rn.A:set(0)
				rn.Dy:set(T.Passives.Rows.From)
				rn.A:to(1, T.Passives.RowsFade.Time, T.Passives.RowsFade, d)
				rn.Dy:to(0, T.Passives.Rows.Time, T.Passives.Rows, d)
			end
			if inputKind == "Gamepad" then
				for _, r in pasRows do
					if r.Frame.Visible and r.Passive ~= nil and r.Passive.Unlocked then
						pcall(function()
							GuiService.SelectedObject = r.Toggle
						end)
						break
					end
				end
			end
		else
			n.S:to(T.Passives.Close.To, T.Passives.Close.Time, T.Passives.Close)
			n.A:to(0, T.Passives.Close.Time, T.Passives.Close)
			local selected = GuiService.SelectedObject
			if selected ~= nil and selected:IsDescendantOf(pas) then
				pcall(function()
					GuiService.SelectedObject = N.Passives.Obj
				end)
			end
		end
	end

	local function togglePassive(j: number)
		local r = pasRows[j]
		local p = r.Passive
		local item = itemShown()
		if p == nil or item == nil or not passivesOpen then
			return
		end
		local tn = N.PasRows[j].Toggle
		tap(tn)
		if not p.Unlocked then
			deny(N.PasRows[j])
			playSound("UiError")
			toast(Model.toast("PassiveLocked", { Name = p.Name, Need = p.Need }), T.Toast.ShortHold)
			return
		end
		local newList, reason = Model.toggle(item.Id, p.Id, data(), ctx)
		if newList == nil then
			deny(N.PasRows[j])
			playSound("UiError")
			if reason == "Full" then
				toast(Model.toast("PassiveFull"), T.Toast.ShortHold)
			end
			return
		end
		passiveToggleAt = m.T
		safe(actions.SetPassives, item.Id, newList)
		local turnedOn = not p.On
		r.Toggle.ImageColor3 = if turnedOn then C.Green else C.Off
		r.ToggleLabel.Text = if turnedOn then "ON" else "OFF"
		p.On = turnedOn
		if Motion.InkFx ~= false then
			local centre, size = inkCentre(r.Toggle)
			ink:Spray(centre - Vector2.new(size.X / 2 - 16 * boardScale(), 0), size.Y * 0.6, T.Passives.Drops, if turnedOn then C.Green else C.Grey)
		end
		local count = 0
		for _, rr in pasRows do
			if rr.Passive ~= nil and rr.Passive.On then
				count += 1
			end
		end
		pasTitle.Text = "PASSIVES " .. Model.DOT .. " " .. tostring(count) .. " ON"
		toast(Model.toast(if turnedOn then "PassiveOn" else "PassiveOff", { Name = p.Name, Detail = p.Detail }), T.Toast.ShortHold)
	end

	-- M7: BUY (one press, D8) and the deny when the coins are short
	local function pressBuy()
		local item = itemShown()
		if item == nil or not sideShown.Buy or viewName ~= "Guns" or openState ~= "Shown" and openState ~= "Opening" then
			return
		end
		local need = Model.need(item.Id, data(), ctx)
		local purchase = if view ~= nil then view.Purchase else nil
		if type(purchase) == "table" and purchase.Phase == "Pending" then
			tap(N.Buy)
			return
		end
		if need > 0 then
			tap(N.Buy)
			deny(N.Buy)
			playSound("UiError")
			if Motion.InkFx ~= false then
				local centre, size = inkCentre(P.Buy)
				local k = boardScale()
				ink:Spray(Vector2.new(centre.X - size.X / 2 + 20 * k, centre.Y), size.Y * 0.5, T.Buy.DenyDrops, C.Grey)
			end
			showMessage(Model.toast("Poor", { Need = need }))
			local plus = N.Cur.Coins and N.Cur.Coins.Plus
			if plus ~= nil then
				popIt(plus, T.Buy.PlusBump.Time)
				m:after(T.Buy.PlusGap, function()
					popIt(plus, T.Buy.PlusBump.Time)
				end)
			end
			return
		end
		playSound("UiConfirm")
		pressButton(N.Buy, buySplat, T.Buy.Drops, T.Buy.SplatHold)
		local entry = { ItemId = item.Id, SkinId = Model.DefaultSkin } -- (2026-11-13, audit Modular client_ui_lobby#37)
		-- ShopModel's two phases in one press: the first call arms (Confirm), the second sends (Pending)
		safe(actions.Buy, entry)
		safe(actions.Buy, entry)
	end

	-- the unlock (the profile owns the gun now): the lock pops off, 8 drops, the side buttons swap, the toast
	local function playUnlock(c: Card?)
		lastUnlockAt = m.T
		if c ~= nil then
			c.LockS:spec(T.Buy.LockPop.To, T.Buy.LockPop, 0)
			c.LockDy:spec(T.Buy.LockPop.Rise, T.Buy.LockPop, 0)
			c.LockA:spec(0, T.Buy.LockPop, 0)
			c.LockV:spec(0, T.Buy.ShadeLift, T.Buy.ShadeLift.Delay)
			if Motion.InkFx ~= false then
				local centre, size = inkCentre(c.Frame)
				ink:Spray(centre, size.X * 0.55, T.Buy.UnlockDrops, c.Face or C.White)
			end
		end
		layoutSide(false)
		local pending = pendingBought
		if pending ~= nil then
			pendingBought = nil
			m:after(T.Buy.Toast, function()
				toast(Model.toast("Bought", { Name = pending.Name }), T.Toast.BoughtHold)
			end)
		end
	end

	-- M11: TEST (the Test Range via the try-out route)
	local function pressTest()
		if openState == "Closing" or openState == "Closed" then
			return
		end
		local item = itemShown()
		tap(N.Test)
		if item == nil or item.Soon then
			deny(N.Test)
			playSound("UiError")
			toast(Model.toast("TestSoon", { Name = if item ~= nil then item.Name else "It" }), T.Toast.ShortHold)
			return
		end
		playSound("UiConfirm")
		if testSplat ~= nil and Motion.InkFx ~= false then
			placeTestSplat()
			ink:Click(testSplat, C.White, T.Test.Drops, T.Test.SplatHold)
		end
		local skin: string? = nil
		if viewName == "Skins" then
			local entry = current()
			skin = if entry ~= nil then entry.SkinId else nil
		else
			skin = Model.wornSkin(item.Id, data(), ctx, loadout())
		end
		if skin == Model.DefaultSkin then
			skin = nil
		end
		local id = item.Id
		m:after(T.Test.HandOff, function()
			if destroyed then
				return
			end
			if type(actions.Preview) == "function" then
				safe(actions.Preview, id, skin)
			else
				safe(actions.Soon, P.Test, "Test")
			end
		end)
	end

	-- M12: the close (BACK, B, Backspace): the cards fold up bottom-first, then everything fades
	local function startClose(fromButton: boolean)
		if openState == "Closing" or openState == "Closed" then
			return
		end
		openState = "Closing"
		transitionSerial += 1
		if passivesOpen then
			self:_passives(false)
		end
		if fromButton then
			pressButton(N.Back, backSplat)
		end
		ringA:to(0, T.Focus.Time, T.Focus)
		local n = #cards
		for i, c in cards do
			local d = T.Close.Cards.Stagger * (n - i)
			c.A:to(0, T.Close.Cards.Time, T.Close.Cards, d)
			c.Dy:to(T.Close.Cards.To, T.Close.Cards.Time, T.Close.Cards, d)
		end
		local d = T.Close.Cards.Stagger * n + T.Close.After
		screenA:to(0, T.Close.Screen.Time, T.Close.Screen, d)
		screenS:to(T.Close.Screen.To, T.Close.Screen.Time, T.Close.Screen, d)
		bgA:to(0, T.Close.Background.Time, T.Close.Background, d)
		m:after(d, function()
			ink:Close(T.Close.Screen.Time)
			safe(function()
				stage:Show(nil, nil, { Kind = "Gun" }, "Swap")
			end)
		end)
		m:after(d + T.Close.Background.Time + 0.01, function()
			if destroyed or openState ~= "Closing" then
				return
			end
			openState = "Closed"
			self._closedAt = m.T
			safe(actions.Back)
		end)
	end

	-- the screen at rest, as left (a show without the open: the return from the Test Range, a cancelled close)
	local function restoreShown()
		openState = "Shown"
		screenA:set(1)
		screenS:set(1)
		bgA:set(1)
		for _, n in nodes do
			n.Dx:set(0)
			n.Dy:set(0)
			n.Press:set(0)
			if not n.Visibility then
				n.A:set(1)
			end
		end
		N.Toast.A:set(0)
		N.Pas.A:set(if passivesOpen then 1 else 0)
		if N.Message ~= nil then
			N.Message.A:set(0)
		end
		N.Soon.Coins.Node.A:set(0)
		N.Soon.Gems.Node.A:set(0)
		N.Stage.S:set(1)
		N.Test.S:set(1)
		for i = 1, 6 do
			N.Ribbons[i].S:set(1)
			N.RibbonLabels[i].S:set(1)
			N.ValueA[i]:set(1)
		end
		N.Title.A:set(1)
		N.Title.Dy:set(0)
		N.Name.A:set(1)
		N.Name.Dy:set(0)
		for i, c in cards do
			c.A:set(1)
			c.Dy:set(0)
			c.S:set(1)
			selectCard(c, i == sel, true)
		end
		layoutSide(true)
		showStage(current(), "Instant")
		tabInk("Show", tab)
		forceUntil = m.T + 0.3
	end

	------------------------------------------------------------------------------------------------
	-- wiring (UiFx owns every button's activation, sounds and touch hit area; no UiFx scaling or ring)
	------------------------------------------------------------------------------------------------
	local wires: { any } = {}
	local pressers: { [string]: () -> () } = {}
	local hovers: { [string]: (boolean) -> () } = {}
	local function wire(button: GuiButton, fn: () -> (), sound: string | boolean | nil, onHover: ((boolean) -> ())?, onFocus: ((boolean) -> ())?)
		local handle: any = nil
		if UiFx ~= nil then
			for _, c in button:GetChildren() do
				if c.Name == "UiFxHitArea" then
					-- keep it: it brings small buttons up to 44 px on touch
				end
			end
			handle = safe(UiFx.Button, button, {
				HoverScale = 1,
				PressScale = 1,
				SelectionRing = false,
				Sound = if sound == nil then "UiClick" else sound,
				DripSound = false,
				Drips = false,
			})
		end
		pcall(function()
			button.SelectionImageObject = blankSelection
		end)
		local conns: { RBXScriptConnection } = {}
		local run = function()
			if destroyed then
				return
			end
			fn()
		end
		if handle ~= nil and handle.Activated ~= nil then
			table.insert(conns, handle.Activated:Connect(run))
		else
			table.insert(conns, button.Activated:Connect(run))
		end
		if onHover ~= nil then
			table.insert(conns, button.MouseEnter:Connect(function()
				if inputKind ~= "Touch" then
					onHover(true)
				end
			end))
			table.insert(conns, button.MouseLeave:Connect(function()
				onHover(false)
			end))
		end
		table.insert(conns, button.SelectionGained:Connect(function()
			focusTarget = button
			if onFocus ~= nil then
				onFocus(true)
			elseif onHover ~= nil then
				onHover(true)
			end
		end))
		table.insert(conns, button.SelectionLost:Connect(function()
			if focusTarget == button then
				focusTarget = nil
			end
			if onFocus ~= nil then
				onFocus(false)
			elseif onHover ~= nil then
				onHover(false)
			end
		end))
		local record = { Handle = handle, Connections = conns }
		table.insert(wires, record)
		return record
	end

	local function hoverNode(n: Node)
		return function(on: boolean)
			n.Hov:to(if on then 1 else 0, T.Hover.Button.Time, T.Hover.Button)
		end
	end
	-- TEST wears its white splat while selected (D13: CLAIM's rule), and dries when you leave
	local function hoverTest(on: boolean)
		testHovered = on
		N.Test.Hov:to(if on then 1 else 0, T.Hover.Button.Time, T.Hover.Button)
		if Motion.TestSplat ~= "Rest" and testSplat ~= nil and openState ~= "Closing" and openState ~= "Closed" then
			if on then
				placeTestSplat()
				ink:Land(testSplat, C.White, 0)
			else
				ink:Dry(testSplat, Motion.Ink.Dry)
			end
		end
	end

	pressers.Back = function()
		startClose(true)
	end
	pressers.Test = pressTest
	pressers.Skins = function()
		if not sideShown.Skins then
			return
		end
		-- (2026-11-08) EDIT: the gun's skins; a gun with passives but no skins goes straight to its passives
		local item = itemShown()
		if viewName ~= "Skins" and item ~= nil and #Model.skins(item.Id, data(), ctx) == 0 then
			pressButton(N.Skins, skinsSplat)
			self:_passives(not passivesOpen)
			return
		end
		self:_skins(viewName ~= "Skins")
	end
	pressers.Favorite = function()
		if not sideShown.Favorite or N.Favorite == nil then
			return
		end
		local item = itemShown()
		if item == nil or item.Soon then
			return
		end
		local on = not favoriteOn(item.Id)
		favOverlay[item.Id] = { On = on, Until = m.T + 3 }
		tap(N.Favorite)
		refreshFavorite(false)
		if actions.Favorite ~= nil then
			safe(actions.Favorite, item.Id, on)
		end
	end
	pressers.Passives = function()
		if not sideShown.Passives then
			return
		end
		pressButton(N.Passives, passivesSplat)
		self:_passives(not passivesOpen)
	end
	pressers.Buy = pressBuy
	local function pressPlus(key: string)
		local entry = N.Cur[key]
		if entry == nil or entry.Plus == nil then
			return
		end
		tap(entry.Plus)
		if Motion.InkFx ~= false then
			local centre, size = inkCentre(entry.Plus.Obj)
			ink:Spray(centre, size.X * 0.7, T.Press.Drops, if key == "Coins" then C.Gold else C.Blue)
		end
		-- (Shop D11) "Soon!" until coins / gems can be bought
		local bubble = N.Soon[key].Node
		local x, y, w, h = designBox(entry.Plus.Obj)
		placeIn(bubble.Obj, P.Board, x + w / 2 - 50, y + h + 8, 100, 40)
		bubble.BasePos = bubble.Obj.Position
		bubble.BaseSize = bubble.Obj.Size
		local _, _, pw, ph = designBox(P.Board)
		bubble.PW, bubble.PH = pw, ph
		bubble.W, bubble.H = 100, 40
		bubble.Last = nil
		bubble.S:set(0)
		bubble.A:set(1)
		bubble.S:to(1, 0.18, "outBack")
		bubble.A:to(0, 0.2, "inQuad", 1.2)
		playSound("UiError")
	end
	pressers.CoinsPlus = function()
		pressPlus("Coins")
	end
	pressers.GemsPlus = function()
		pressPlus("Gems")
	end
	for i, name in Model.Tabs do
		local fn = function()
			if m.T < busyUntil then
				return
			end
			setTab(i)
		end
		pressers[name] = fn
		pressers["Tab" .. i] = fn
	end
	for j = 1, 3 do
		pressers["Passive" .. j] = function()
			togglePassive(j)
		end
	end

	wire(P.Back, pressers.Back, "UiBack", hoverNode(N.Back))
	wire(P.Test, pressers.Test, false, hoverTest)
	wire(P.Skins, pressers.Skins, "UiClick", hoverNode(N.Skins))
	wire(P.Passives, pressers.Passives, "UiClick", hoverNode(N.Passives))
	if P.Favorite ~= nil then
		wire(P.Favorite, pressers.Favorite, "UiClick", hoverNode(N.Favorite))
	end
	wire(P.Buy, pressers.Buy, false, hoverNode(N.Buy))
	for i, t in P.Tab do
		wire(t.Button, pressers["Tab" .. i], "UiClick", hoverNode(N.Tabs[i]))
	end
	if N.Cur.Coins ~= nil and N.Cur.Coins.Plus ~= nil then
		wire(N.Cur.Coins.Plus.Obj, pressers.CoinsPlus, false, hoverNode(N.Cur.Coins.Plus))
	end
	if N.Cur.Gems ~= nil and N.Cur.Gems.Plus ~= nil then
		wire(N.Cur.Gems.Plus.Obj, pressers.GemsPlus, false, hoverNode(N.Cur.Gems.Plus))
	end
	for j, r in pasRows do
		wire(r.Toggle, pressers["Passive" .. j], "UiClick", hoverNode(N.PasRows[j].Toggle))
	end
	hovers.Back = hoverNode(N.Back)
	hovers.Test = hoverTest
	hovers.Skins = hoverNode(N.Skins)
	hovers.Passives = hoverNode(N.Passives)
	hovers.Buy = hoverNode(N.Buy)

	-- M3: hover / pad focus on a card (no ink)
	local function hoverCard(c: Card, on: boolean)
		if on and hoveredCard ~= nil and hoveredCard ~= c then
			local old = hoveredCard
			old.Hov:to(0, T.Hover.Leave.Time, T.Hover.Leave)
			old.Lift:to(0, T.Hover.Leave.Time, T.Hover.Leave)
		end
		hoveredCard = if on then c else (if hoveredCard == c then nil else hoveredCard)
		c.Hov:to(if on then 1 else 0, if on then T.Hover.Card.Time else T.Hover.Leave.Time, if on then T.Hover.Card else T.Hover.Leave)
		c.Lift:to(if on then 1 else 0, if on then T.Hover.Lift.Time else T.Hover.Leave.Time, if on then T.Hover.Lift else T.Hover.Leave)
	end
	-- (2026-11-12, audit client_ui_lobby#24) a dropped card: its wire's connections, its 3-D picture and its frame
	dropCard = function(key: string, c: Card)
		cardCache[key] = nil
		local w = c.Wire
		if w ~= nil then
			for _, conn in w.Connections do
				conn:Disconnect()
			end
			local at = table.find(wires, w)
			if at ~= nil then
				table.remove(wires, at)
			end
		end
		if c.Picture ~= nil then
			safe(function()
				c.Picture:Destroy()
			end)
		end
		c.Frame:Destroy()
	end
	wireCard = function(c: Card)
		if c.Wired then
			return
		end
		c.Wired = true
		c.Wire = wire(c.Frame, function()
			if m.T < busyUntil then
				return
			end
			local index = table.find(cards, c)
			if index ~= nil then
				selectIndex(index, "click")
			end
		end, if c.Entry.Soon then false else "UiClick", function(on: boolean)
			hoverCard(c, on)
		end, function(on: boolean)
			hoverCard(c, on)
			if on then
				-- keep the focused card in view (M10)
				local index = table.find(cards, c)
				if index ~= nil then
					local spot = spotOf(index)
					local v = G.View :: Rect
					local top = spot.Y - v.Min.Y
					local bottom = top + G.Card.Y + 60 * cardScale()
					local cur = scrollV.V
					local target = cur
					if top < cur then
						target = top - 10
					elseif bottom > cur + v.Height then
						target = bottom - v.Height + 10
					end
					target = math.clamp(target, 0, scrollMax)
					if math.abs(target - cur) > 1 then
						scrollV:spec(target, T.Scroll, 0)
						scrollAnimating = true
					end
				end
			end
		end)
	end

	-- the gamepad graph (D14): cards in rows; the last column -> TEST -> the side buttons; the bottom -> BACK
	linkGraph = function()
		local per = G.PerRow
		local visible = {}
		for _, c in cards do
			table.insert(visible, c.Frame)
		end
		local sideButtons = {}
		-- (2026-11-08) the bottom row left to right: FAVORITE / PASSIVES, EDIT (the coin pill above it), then PREVIEW
		for _, pair in { { "Favorite", P.Favorite }, { "Passives", P.Passives }, { "Skins", P.Skins }, { "Buy", P.Buy } } do
			if sideShown[pair[1]] and pair[2] ~= nil then
				table.insert(sideButtons, pair[2])
			end
		end
		local n = #visible
		for i, frame in visible do
			local col = (i - 1) % per + 1
			local rowN = math.floor((i - 1) / per)
			frame.NextSelectionLeft = if col > 1 then visible[i - 1] else nil
			frame.NextSelectionRight = if col < per and i < n then visible[i + 1] else P.Test
			frame.NextSelectionUp = if rowN > 0 then visible[i - per] else nil
			local below = visible[i + per]
			if below == nil and (rowN + 1) * per < n then
				below = visible[n]
			end
			frame.NextSelectionDown = below or P.Back
		end
		local selectedFrame = if cards[sel] ~= nil then cards[sel].Frame else visible[1]
		P.Test.NextSelectionLeft = sideButtons[#sideButtons] or selectedFrame
		P.Test.NextSelectionRight = nil
		P.Test.NextSelectionDown = P.Back
		P.Test.NextSelectionUp = selectedFrame
		for k, b in sideButtons do
			b.NextSelectionLeft = sideButtons[k - 1] or selectedFrame
			b.NextSelectionRight = sideButtons[k + 1] or P.Test
			b.NextSelectionUp = selectedFrame
			b.NextSelectionDown = P.Back
		end
		local lastRowFirst = visible[per * math.floor(math.max(0, n - 1) / per) + 1]
		P.Back.NextSelectionUp = lastRowFirst
		P.Back.NextSelectionRight = sideButtons[1] or P.Test
		for j, r in pasRows do
			r.Toggle.NextSelectionUp = if j > 1 then pasRows[j - 1].Toggle else nil
			r.Toggle.NextSelectionDown = if j < 3 then pasRows[j + 1].Toggle else nil
		end
	end

	-- keys: X = SKINS (ALL GUNS), Y = TEST (pad); arrows move the selection when nothing is pad-selected
	table.insert(connections, UserInputService.InputBegan:Connect(function(io: InputObject, processed: boolean)
		if destroyed or processed or not gui.Enabled or not root.Visible or UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		if openState == "Closing" or openState == "Closed" then
			return
		end
		local k = io.KeyCode
		if k == Enum.KeyCode.ButtonX then
			if sideShown.Skins then
				pressers.Skins()
			end
		elseif k == Enum.KeyCode.ButtonY then
			pressers.Test()
		elseif (k == Enum.KeyCode.Left or k == Enum.KeyCode.Right or k == Enum.KeyCode.Up or k == Enum.KeyCode.Down) and GuiService.SelectedObject == nil then
			if m.T < busyUntil or #cards == 0 then
				return
			end
			local per = G.PerRow
			local step = if k == Enum.KeyCode.Left then -1 elseif k == Enum.KeyCode.Right then 1 elseif k == Enum.KeyCode.Up then -per else per
			local target = math.clamp(sel + step, 1, #cards)
			if target ~= sel then
				selectIndex(target, "click")
			end
		end
	end))

	------------------------------------------------------------------------------------------------
	-- layout + rebase
	------------------------------------------------------------------------------------------------
	local glyphSpots: { [string]: UDim2 } = {}
	local function placeGlyphs()
		local spots: any = nil
		if mode == "Console" and Layout ~= nil and type(Layout.glyphs) == "function" then
			spots = safe(Layout.glyphs, mode)
		end
		if mode == "Console" and (type(spots) ~= "table" or next(spots) == nil) then
			-- the preview's spots (FW.build "console"): LB / RB beside the tabs, Y on TEST, X on SKINS, B by BACK
			local function at(obj: GuiObject?, fx: number, fy: number, dx: number, dy: number): UDim2?
				if obj == nil then
					return nil
				end
				local x, y, w, h = designBox(obj)
				return UDim2.fromScale((x + w * fx + dx) / boardSize.X, (y + h * fy + dy) / boardSize.Y)
			end
			spots = {
				LB = at(P.Tab[1].Button, 0, 0.5, -31, 0),
				RB = at(P.Tab[4].Button, 1, 0.5, 31, 0),
				Y = at(P.Test, 1, 0, -6, 2),
				X = at(P.Skins, 0, 0, 0, 1),
				B = at(P.Back, 1, 0.5, 36, 0),
			}
		end
		glyphSpots = if type(spots) == "table" then spots else {}
		for key, g in glyphs do
			local spot = glyphSpots[key]
			if typeof(spot) == "UDim2" then
				g.Position = spot
				local size: UDim2? = nil
				if Layout ~= nil and type(Layout.glyphSize) == "function" then
					local ok, value = pcall(Layout.glyphSize, mode, key)
					if ok and typeof(value) == "UDim2" then
						size = value
					end
				end
				if size == nil then
					local px = if key == "B" then 44 elseif key == "X" then 34 elseif key == "Y" then 40 else 42
					size = UDim2.fromScale(px / boardSize.X, px / boardSize.Y)
				end
				g.Size = size :: UDim2
			end
		end
	end

	local function rebase()
		-- every node at its base first (the layout lays out from authored values, not our motion)
		for _, n in nodes do
			if n.BasePos ~= nil then
				n.Obj.Position = n.BasePos
				if not n.NoScale then
					n.Obj.Size = n.BaseSize
				end
			end
		end
		-- WeaponsFinalLayout lays the template out and returns its plan (Canvas = layout px, Grid, Boxes, ShortLabels)
		plan = nil
		if Layout ~= nil and type(Layout.apply) == "function" then
			local ok, value = pcall(Layout.apply, root, mode)
			if ok and type(value) == "table" then
				plan = value
			elseif not ok then
				warn("[WeaponsScreenFinal] WeaponsFinalLayout.apply: " .. tostring(value))
			end
		end
		boardSize = if type(plan) == "table" and typeof(plan.Canvas) == "Vector2" then plan.Canvas else DEFAULT_BOARD
		local rawGrid = if type(plan) == "table" then plan.Grid else nil
		G = gridFrom(rawGrid)
		G.Raw = rawGrid
		G.FromLayout = type(rawGrid) == "table"
		boxes = boxesFrom(mode, plan)
		for _, n in nodes do
			if n.Obj ~= toastFrame and n.Obj ~= pas and n.Obj ~= coinSoon and n.Obj ~= gemSoon then
				captureNode(n)
			end
		end
		-- runtime parts the layout doesn't know
		local tb = boxes.Toast :: Rect
		placeIn(toastFrame, P.Board, tb.Min.X, tb.Min.Y, tb.Width, tb.Height)
		captureNode(N.Toast)
		local pb = boxes.Pas :: Rect
		placeIn(pas, P.Board, pb.Min.X, pb.Min.Y, pb.Width, pb.Height)
		captureNode(N.Pas)
		for _, rn in N.PasRows do
			captureNode(rn)
			captureNode(rn.Toggle)
		end
		captureNode(N.Soon.Coins.Node)
		captureNode(N.Soon.Gems.Node)
		local cur = P.Coins
		if cur ~= nil and cur.Frame:IsA("GuiObject") then
			local hold = cur.Holder or cur.Frame
			local x, y, w, h = designBox(hold :: GuiObject)
			placeIn(minusLabel, P.Board, x + w * 0.1, y + h + 6, w * 0.6, h * 0.62)
			N.Minus.Base = minusLabel.Position
			N.Minus.PH = boardSize.Y
		end
		for _, r in rolls do
			placeRoll(r)
		end
		placeTabSplats()
		placeTestSplat()
		for _, ps in pressSplats do
			placePressSplat(ps)
		end
		placeGlyphs()
		layoutGrid(#cards)
		for _, c in cards do
			c.Last = nil
		end
		-- labels per mode (D15: short labels on touch)
		local item = itemShown()
		if item ~= nil then
			local stats = Model.stats(item.Id, data(), ctx)
			local short = shortLabels()
			for i = 1, 6 do
				setText(P.Stat[i].Label, if short then stats[i].Short else stats[i].Label)
			end
		end
		forceUntil = m.T + 0.2
	end

	local function applyMode()
		local md = modeNow()
		if md ~= mode or G == nil then
			mode = md
		end
		rebase()
	end

	local function onInputKind()
		local last = UserInputService:GetLastInputType()
		local kind = "Keyboard"
		if last == Enum.UserInputType.Touch then
			kind = "Touch"
		elseif string.find(last.Name, "Gamepad") then
			kind = "Gamepad"
		elseif UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled and not UserInputService.GamepadEnabled then
			kind = "Touch"
		end
		if kind ~= inputKind then
			inputKind = kind
			local md = modeNow()
			if md ~= mode then
				mode = md
				rebase()
			end
			for _, g in glyphs do
				g.Visible = mode == "Console" and inputKind == "Gamepad"
			end
		end
	end
	table.insert(connections, UserInputService.LastInputTypeChanged:Connect(onInputKind))
	table.insert(connections, root:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if destroyed then
			return
		end
		local md = modeNow()
		if md ~= mode then
			mode = md
		end
		rebase()
	end))

	------------------------------------------------------------------------------------------------
	-- painting (every Step; dirty-checked)
	------------------------------------------------------------------------------------------------
	local closeScale: UIScale? = nil
	do
		local own = P.Board:FindFirstChildOfClass("UIScale")
		if own == nil then
			local made = Instance.new("UIScale")
			made.Name = "WFCloseScale"
			mark(made)
			made.Parent = P.Board
			closeScale = made
		end
	end
	local lastCoinsText = ""
	-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) the kills and coins counters are formatted again only when their whole
	-- number changed (fmt is a pure function of it; it ran twice every frame); TabBaseT: each tab texture's recorded base
	-- (WFBaseT) once this binder has set it; StageDt / StepStage: Step's stage step, made once (below). One table, not
	-- nine locals: this function is at Luau's limit of 200 local registers
	local held: any = { KillsN = nil, KillsText = "", CoinsN = nil, CoinsText = "", TabBaseT = {}, StageDt = 0 }
	function held.Kills(): string
		local n = math.round(killsV.V)
		if n ~= held.KillsN then
			held.KillsN, held.KillsText = n, fmt(n)
		end
		return held.KillsText
	end
	function held.Coins(): string
		local n = math.round(coinsV.V)
		if n ~= held.CoinsN then
			held.CoinsN, held.CoinsText = n, fmt(n)
		end
		return held.CoinsText
	end
	local function paint(force: boolean)
		for _, n in nodes do
			paintNode(n, force)
		end
		-- (2026-11-08) FAVORITE: white while it's on, like the open tab
		if N.Favorite ~= nil then
			local favOn = N.Favorite.On.V
			local favButton: any = P.Favorite
			favButton.ImageColor3 = C.Tab:Lerp(C.White, favOn)
			if P.FavoriteLabel ~= nil then
				P.FavoriteLabel.TextColor3 = C.White:Lerp(C.Black, favOn)
			end
		end
		-- the tabs' colours and their halftone
		for i, n in N.Tabs do
			local on = n.On.V
			local button = P.Tab[i].Button
			if button:IsA("ImageButton") or button:IsA("ImageLabel") then
				(button :: any).ImageColor3 = C.Tab:Lerp(C.White, on)
			end
			local label = P.Tab[i].Label
			if label ~= nil then
				label.TextColor3 = C.White:Lerp(C.Black, on)
			end
			local tex = tabTextures[i]
			if tex ~= nil then
				local a = n.A.V * screenA.V * on * (if Motion.Textures ~= false then 1 else 0)
				if tex:IsA("ImageLabel") then
					-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) a base this binder set itself (its own restore clears it, and
					-- only its Destroy runs that) is kept in held.TabBaseT; one found on the attribute is still read every frame, as before
					local base: any = held.TabBaseT[i]
					if base == nil then
						base = tex:GetAttribute("WFBaseT")
					end
					if base == nil then
						base = (tex :: ImageLabel).ImageTransparency
						if base >= 0.999 then
							base = 0
						end
						tex:SetAttribute("WFBaseT", base)
						table.insert(restore, function()
							(tex :: ImageLabel).ImageTransparency = base :: number
							tex:SetAttribute("WFBaseT", nil)
						end)
						held.TabBaseT[i] = base
					end
					(tex :: ImageLabel).ImageTransparency = 1 - (1 - (base :: number)) * a
				end
				tex.Visible = a > 0.001
			end
		end
		-- the rolls
		paintRoll(titleRoll, N.Title.A.V * screenA.V, N.Title.Dy.V, force)
		paintRoll(nameRoll, N.Name.A.V * screenA.V, N.Name.Dy.V, force)
		for i, r in valueRolls do
			local info = statInfo[i]
			if info ~= nil then
				-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) the counter is formatted again only when its number, decimals or
				-- suffix changed (a zero's sign too: -0 formats as "-0.0"); the label is still compared every frame, as before
				local num = statNum[i].V
				local text = r.NumText
				if text == nil or num ~= r.NumV or 1 / num ~= 1 / r.NumV or info.Decimals ~= r.NumDecimals or info.Suffix ~= r.NumSuffix then
					text = numberText(num, info.Decimals) .. info.Suffix
					r.NumV, r.NumDecimals, r.NumSuffix, r.NumText = num, info.Decimals, info.Suffix, text
				end
				local line = r.Lines[r.Cur]
				if line.Label.Text ~= text then
					line.Label.Text = text
					if line.Shadow ~= nil then
						line.Shadow.Text = text
					end
				end
			end
			paintRoll(r, N.ValueA[i].V * screenA.V, 0, force)
		end
		-- kills, coins
		local killsText = killsFixed or held.Kills() -- (2026-11-13, round 4 perf, audit client_ui_lobby#33) formatted on a change
		if (P.KillsCount :: TextLabel).Text ~= killsText then
			setText(P.KillsCount, killsText)
		end
		if P.Coins ~= nil and P.Coins.Amount ~= nil then
			local text = held.Coins() -- (2026-11-13, round 4 perf, audit client_ui_lobby#33) formatted on a change
			if text ~= lastCoinsText then
				lastCoinsText = text
				setText(P.Coins.Amount, text)
			end
		end
		-- "-3,000" rising (E7)
		local mv = N.Minus.V.V
		minusLabel.Visible = mv > 0 and mv < 1
		if minusLabel.Visible and N.Minus.Base ~= nil then
			local u = 1 - (1 - mv) ^ 3
			minusLabel.Position = (N.Minus.Base :: UDim2) + UDim2.fromScale(0, -22 * u / boardSize.Y)
			minusLabel.TextTransparency = 1 - math.min(1, mv * 6) * (1 - math.max(0, (mv - 0.6) / 0.4))
		end
		-- the grid: cards, corner splats, scroll, soft ends
		for _, c in cards do
			paintCard(c, force)
			shineCard(c, m.T, screenA.V)
		end
		local ca = screenA.V
		for _, f in cornerFaders do
			f:Apply(ca, force)
		end
		if scroller.AbsoluteSize.Y > 1 then
			local v = G.View :: Rect
			local px = scroller.AbsoluteSize.Y / v.Height
			if scrollAnimating then
				scroller.CanvasPosition = Vector2.new(0, scrollV.V * px)
				if not scrollV:busy() then
					scrollAnimating = false
				end
			else
				scrollV:set(scroller.CanvasPosition.Y / px)
			end
		end
		local sv = scrollV.V
		local _ = sv -- (E8 soft ends: off, see layoutGrid)
		-- the close's scale (M12)
		local cs = closeScale
		if cs ~= nil then
			cs.Scale = screenS.V
		end
		-- the focus ring (M13)
		local ra = ringA.V * screenA.V
		ring.Visible = ra > 0.01
		if ring.Visible then
			ring.Position = UDim2.fromScale((ringX.V + ringW.V / 2) / boardSize.X, (ringY.V + ringH.V / 2) / boardSize.Y)
			ring.Size = UDim2.fromScale(ringW.V / boardSize.X, ringH.V / boardSize.Y)
			ringStroke.Transparency = 1 - ra
			glowStroke.Transparency = 1 - 0.25 * ra
		end
		ink:SetFade(screenA.V)
	end

	-- the ring follows the pad's selection (M13: glides 0.12 s; the first show snaps)
	local function followFocus()
		local target = GuiService.SelectedObject
		local mine = target ~= nil and target:IsDescendantOf(root) and target.Visible
		if not mine or inputKind ~= "Gamepad" or openState == "Closing" or openState == "Closed" then
			if ringA:rest() > 0 then
				ringA:to(0, T.Focus.Time, T.Focus)
			end
			return
		end
		local obj = target :: GuiObject
		local k = boardScale()
		local origin = P.Board.AbsolutePosition
		local pad = T.Focus.Pad
		local x = (obj.AbsolutePosition.X - origin.X) / k - pad
		local y = (obj.AbsolutePosition.Y - origin.Y) / k - pad
		local w = obj.AbsoluteSize.X / k + 2 * pad
		local h = obj.AbsoluteSize.Y / k + 2 * pad
		local snap = ringA.V < 0.05
		local function go(v: any, to: number)
			if snap then
				v:set(to)
			elseif math.abs(v:rest() - to) > 0.5 then
				v:to(to, T.Focus.Time, T.Focus)
			end
		end
		go(ringX, x)
		go(ringY, y)
		go(ringW, w)
		go(ringH, h)
		if ringA:rest() < 1 then
			ringA:to(1, T.Focus.Time, T.Focus)
		end
	end

	------------------------------------------------------------------------------------------------
	-- the API
	------------------------------------------------------------------------------------------------
	local function refreshCards()
		-- the shown list keeps its order while it shows (a purchase doesn't reshuffle the grid); data refreshes in place
		local fresh: { [string]: any } = {}
		if viewName == "Skins" and gun ~= nil then
			for _, s in Model.skins(gun.Id, data(), ctx, loadout()) do
				fresh[s.SkinId] = s
			end
		else
			for _, e in Model.items(tab, data(), ctx, loadout()) do
				fresh[e.Id] = e
			end
		end
		for i, entry in list do
			local key = entry.SkinId or entry.Id
			local newer = fresh[key]
			if newer ~= nil then
				list[i] = newer
				local c = cards[i]
				if c ~= nil then
					local wasLocked = c.Locked
					c.Entry = newer
					local lockV, lockS, lockDy, lockA = c.LockV.V, c.LockS.V, c.LockDy.V, c.LockA.V
					local busy = c.LockV:busy() or c.LockS:busy()
					fillCard(c)
					if busy or (wasLocked and not c.Locked and m.T - lastUnlockAt < 1) then
						c.LockV:set(lockV)
						c.LockS:set(lockS)
						c.LockDy:set(lockDy)
						c.LockA:set(lockA)
					end
					c.Last = nil
				end
			end
		end
		if viewName == "Skins" and gun ~= nil then
			local fg = Model.item(gun.Id, data(), ctx, loadout())
			gun = fg
		end
	end

	function self.Refresh(_self: any, newView: any)
		if destroyed then
			return
		end
		view = newView
		local d = data()
		-- the profile agreed (or the overlay ran out): drop the overlays it now shows
		for id, o in wornOverlay do
			local raw = if type(d.SkinByGun) == "table" then d.SkinByGun[id] else nil
			if o.Until <= m.T or raw == o.Skin or (raw == nil and o.Skin == Model.DefaultSkin) then
				wornOverlay[id] = nil
			end
		end
		-- a screen left closed (M12) that shows again without the open: as it was
		if openState == "Closed" then
			restoreShown()
		end
		if not self._filled then
			-- the first real profile: the list in its true order (owned first), your loadout's gun selected
			self._filled = true
			viewName = "Guns"
			gun = nil
			list = Model.items(tab, d, ctx, loadout())
			sel = 1
			local inSlot = Model.loadoutOf(d, loadout())[Model.Tabs[tab] == "Ability" and "Special" or Model.Tabs[tab]]
			for j, e in list do
				if e.Id == inSlot then
					sel = j
				end
			end
			setCards(list)
			for j, c in cards do
				selectCard(c, j == sel, true)
			end
			showItem(true)
			for _, e in list do
				ownedSeen[e.Id] = e.Owned
			end
			return
		end
		-- a gun bought while shown: its lock pops off (M7)
		local bought: Card? = nil
		local boughtAny = false
		if viewName == "Guns" then
			for i, e in list do
				local now = Model.item(e.Id, d, ctx, loadout())
				if ownedSeen[e.Id] == false and now.Owned then
					boughtAny = true
					if i == sel then
						bought = cards[i]
					end
				end
				ownedSeen[e.Id] = now.Owned
			end
		end
		refreshCards()
		if boughtAny then
			local c = bought
			if c ~= nil then
				-- from the locked look: the lock pops off and the shade lifts (refreshCards already cleared it)
				c.LockV:set(1)
				c.LockS:set(1)
				c.LockDy:set(0)
				c.LockA:set(1)
				c.Last = nil
			end
			playUnlock(c)
			if c ~= nil then
				-- the tag reads Lvl: 1 now; the stats stay (same gun)
				killsV:set(0)
			end
		else
			layoutSide(false)
		end
		if passivesOpen and m.T - passiveToggleAt > 0.5 then
			fillPassives()
		end
		-- the stats follow passives turned on / off
		local item = itemShown()
		if item ~= nil then
			local stats = Model.stats(item.Id, d, ctx)
			for i = 1, 6 do
				local r = valueRolls[i]
				if r.Text ~= stats[i].Value and not statNum[i]:busy() and r.Incoming == nil then
					setStatValue(i, stats[i].Value, true)
				end
			end
		end
		linkGraph()
	end

	function self.SetCurrency(_self: any, coinCount: number, gems: number?)
		local c = tonumber(coinCount) or 0
		if not coinsSet then
			coinsSet = true
			coinsV:set(c)
		else
			local before = coinsV:rest()
			if c ~= before then
				coinsV:spec(c, T.Buy.Coins, 0)
				local entry = N.Cur.Coins
				if entry ~= nil then
					if entry.Icon ~= nil then
						popIt(entry.Icon, T.Buy.CoinBump.Time)
					end
					if entry.Amount ~= nil then
						popIt(entry.Amount, T.Buy.CoinBump.Time)
					end
				end
				if c < before then
					minusLabel.Text = "−" .. fmt(before - c)
					N.Minus.V:set(0)
					N.Minus.V:to(1, T.Buy.Minus.Time, "linear")
				end
			end
		end
		gemsValue = tonumber(gems) or 0
		if P.Gems ~= nil and P.Gems.Amount ~= nil then
			setText(P.Gems.Amount, fmt(gemsValue))
		end
	end

	-- M1: a fresh open, at the SPAWN wipe's reveal: Primary, your loadout's gun (W16), then everything lands in order
	function self.PlayIntro(_self: any)
		if destroyed then
			return
		end
		transitionSerial += 1
		openState = "Opening"
		passivesOpen = false
		self._closedAt = nil
		if viewName == "Skins" then
			viewName = "Guns"
			gun = nil
			setRollText(titleRoll, "CUSTOMIZATION", false)
		end
		tab = 1
		for j, n in N.Tabs do
			n.On:set(if j == 1 then 1 else 0)
		end
		list = Model.items(1, data(), ctx, loadout())
		sel = 1
		local inSlot = Model.loadoutOf(data(), loadout()).Primary
		for j, e in list do
			if e.Id == inSlot then
				sel = j
			end
		end
		for _, e in list do
			ownedSeen[e.Id] = e.Owned
		end
		setCards(list)
		scrollV:set(0)
		scrollAnimating = true
		-- the centre's data first (instant), then everything goes to its closed state below
		showItem(true)
		ink:Clear()
		-- the closed state (the background arrives with the wipe, I1)
		screenA:set(1)
		screenS:set(1)
		bgA:set(1)
		local O = T.Open
		N.Title.A:set(0)
		N.Title.Dy:set(O.Title.From)
		for _, n in N.Tabs do
			n.A:set(0)
			n.Dx:set(O.Tabs.From)
		end
		for _, c in cards do
			c.A:set(0)
			c.Dy:set(O.Cards.From)
			selectCard(c, false, true)
		end
		N.Name.A:set(0)
		N.Name.Dy:set(O.Name.From)
		N.Kills.A:set(0)
		N.Kills.Dy:set(O.Kills.From)
		safe(function()
			stage:Show(nil, nil, { Kind = "Gun" }, "Instant")
		end)
		N.Stage.S:set(O.Stage.From)
		N.Test.A:set(0)
		N.Test.S:set(O.Test.From)
		for _, n in N.Panels do
			n.A:set(0)
			n.Dx:set(O.Panels.From)
		end
		for i = 1, 6 do
			N.Ribbons[i].A:set(0)
			N.Ribbons[i].S:set(O.Ribbons.From)
			N.RibbonLabels[i].A:set(0)
			N.RibbonLabels[i].S:set(O.Ribbons.From)
			N.ValueA[i]:set(0)
		end
		for _, key in { "Skins", "Passives", "Buy" } do
			sideShown[key] = false
			N[key].A:set(0)
			N[key].S:set(0)
		end
		N.Pas.A:set(0)
		N.Toast.A:set(0)
		toastText = ""
		if N.Message ~= nil then
			N.Message.A:set(0)
		end
		local curOrder = { N.Cur.Coins, N.Cur.Gems }
		for _, entry in curOrder do
			if entry ~= nil then
				entry.Node.A:set(0)
				entry.Node.Dy:set(O.Currency.From)
			end
		end
		N.Back.A:set(0)
		N.Back.Dx:set(O.Back.From)
		for j in tabSplats do
			tabInk("Hide", j)
		end
		if testSplat ~= nil then
			ink:Hide(testSplat)
		end
		-- (2026-11-08) FAVORITE's splat: the side buttons pop in after the intro, and layoutSide puts it back with them
		if favSplat ~= nil then
			ink:Hide(favSplat)
		end
		favLit = nil
		ringA:set(0)
		for i = 1, 6 do
			statNum[i]:set(0)
		end
		killsV:set(0)
		forceUntil = m.T + 1.2
		-- M1
		N.Title.A:spec(1, O.TitleFade)
		N.Title.Dy:spec(0, O.Title)
		for i, n in N.Tabs do
			local d = Motion.delayOf(O.Tabs, i)
			n.A:to(1, O.TabsFade.Time, O.TabsFade, d)
			n.Dx:to(0, O.Tabs.Time, O.Tabs, d)
			if i == tab then
				m:after(d + O.TabSplat, function()
					if Motion.InkFx ~= false then
						tabInk("Land", tab, C.White, 0)
					else
						tabInk("Show", tab)
					end
				end)
			end
		end
		for i, c in cards do
			local d = Motion.delayOf(O.Cards, i)
			c.A:to(1, O.CardsFade.Time, O.CardsFade, d)
			c.Dy:to(0, O.Cards.Time, O.Cards, d)
		end
		m:after(Motion.delayOf(O.Cards, #cards + 1) + O.SelectAfter, function()
			local c = cards[sel]
			if c ~= nil and openState ~= "Closing" then
				selectCard(c, true)
			end
		end)
		N.Name.A:spec(1, O.NameFade)
		N.Name.Dy:spec(0, O.Name)
		N.Kills.A:spec(1, O.KillsFade)
		N.Kills.Dy:spec(0, O.Kills)
		local item = itemShown()
		if item ~= nil and not item.Soon then
			killsV:spec(item.Kills or 0, O.KillsCount)
		end
		m:after(O.Stage.Delay, function()
			showStage(current(), "Swap")
		end)
		N.Stage.S:spec(1, O.Stage)
		N.Test.A:spec(1, O.TestFade)
		N.Test.S:spec(1, O.Test)
		if Motion.TestSplat == "Rest" and testSplat ~= nil then
			m:after(O.TestSplat, function()
				ink:Land(testSplat :: ImageLabel, C.White, 0)
			end)
		end
		for i, n in N.Panels do
			local d = Motion.delayOf(O.Panels, i)
			n.A:to(1, O.PanelsFade.Time, O.PanelsFade, d)
			n.Dx:to(0, O.Panels.Time, O.Panels, d)
		end
		for i = 1, 6 do
			local d = Motion.delayOf(O.Ribbons, i)
			N.Ribbons[i].A:to(1, O.RibbonsFade.Time, O.RibbonsFade, d)
			N.Ribbons[i].S:to(1, O.Ribbons.Time, O.Ribbons, d)
			N.RibbonLabels[i].A:to(1, O.RibbonsFade.Time, O.RibbonsFade, d)
			N.RibbonLabels[i].S:to(1, O.Ribbons.Time, O.Ribbons, d)
			local dv = Motion.delayOf(O.ValuesFade, i)
			N.ValueA[i]:to(1, O.ValuesFade.Time, O.ValuesFade, dv)
			local info = statInfo[i]
			if info ~= nil then
				local target = parseValue(valueRolls[i].Text)
				if target ~= nil then
					statNum[i]:to(target, O.Values.Time, O.Values, Motion.delayOf(O.Values, i))
				end
			end
		end
		m:after(O.Side, function()
			if openState ~= "Closing" then
				layoutSide(false)
			end
		end)
		for i, entry in curOrder do
			if entry ~= nil then
				local d = Motion.delayOf(O.Currency, i)
				entry.Node.A:to(1, O.CurrencyFade.Time, O.CurrencyFade, d)
				entry.Node.Dy:to(0, O.Currency.Time, O.Currency, d)
			end
		end
		N.Back.A:spec(1, O.BackFade)
		N.Back.Dx:spec(0, O.Back)
		m:after(0.75, function()
			if openState == "Opening" then
				openState = "Shown"
			end
		end)
		linkGraph()
		-- the closed look at once (the wipe's hole may open before the next Step)
		paint(true)
		ink:Step()
	end

	function self.SetCategory(_self: any, name: string)
		local key = if name == "Abilities" or name == "Special" or string.sub(name, 1, 7) == "Ability" then "Ability" else name
		local i = table.find(Model.Tabs, key)
		if i ~= nil then
			setTab(i)
		end
	end

	function self.CycleTab(_self: any, direction: number)
		if m.T < busyUntil then
			return
		end
		local n = #Model.Tabs
		local i = ((tab - 1 + (if direction < 0 then -1 else 1)) % n) + 1
		setTab(i)
	end

	-- (2026-11-08) FiringRangeUI's EDIT comes back here on that gun's skins
	function self.ShowSkins(_self: any, itemId: string)
		self:Select(itemId)
		layoutSide(true)
		pressers.Skins()
	end

	function self.Select(_self: any, itemId: string, skinId: string?)
		local t = Model.tabOf(itemId, ctx)
		if t ~= nil and (t ~= tab or viewName ~= "Guns") then
			setTab(t, true)
		end
		for i, e in list do
			if e.Id == itemId then
				if i ~= sel then
					selectIndex(i, "focus")
				end
				break
			end
		end
		if skinId ~= nil and skinId ~= Model.DefaultSkin then
			local item = current()
			if item ~= nil and Model.side(item.Id, data(), ctx, "Guns").Skins then
				self:_skins(true)
				m:after(T.Skins.InAfter + 0.2, function()
					for i, s in list do
						if s.SkinId == skinId and i ~= sel then
							local old = cards[sel]
							if old ~= nil then
								selectCard(old, false)
							end
							sel = i
							if cards[i] ~= nil then
								selectCard(cards[i], true)
							end
							showItem(false)
						end
					end
				end)
			end
		end
	end

	function self.GetSelection(_self: any): (string?, string?)
		if viewName == "Skins" and gun ~= nil then
			local entry = current()
			return gun.Id, if entry ~= nil then entry.SkinId else nil
		end
		local entry = current()
		return if entry ~= nil then entry.Id else nil, nil
	end

	function self.Notice(_self: any, text: string?, kind: string?)
		if type(text) ~= "string" or text == "" then
			return
		end
		local msg, _, boughtName = Model.notice(text, kind)
		if boughtName ~= nil then
			if m.T - lastUnlockAt < 1 then
				m:after(T.Buy.Toast, function()
					toast(msg, T.Toast.BoughtHold)
				end)
			else
				pendingBought = { Name = boughtName, At = m.T }
				-- the profile may already show it (no unlock left to play): the toast anyway, a moment later
				m:after(0.5, function()
					if pendingBought ~= nil and pendingBought.Name == boughtName then
						pendingBought = nil
						toast(msg, T.Toast.BoughtHold)
					end
				end)
			end
			return
		end
		if kind == "Error" and sideShown.Buy then
			deny(N.Buy)
		end
		toast(msg)
	end

	function self.SetInkColor(_self: any, color: Color3)
		self._inkColor = color -- the design's ink is white and the buttons' own colours (§5a)
	end

	-- Backspace / B in steps: PASSIVES open -> close it; SKINS -> back to the guns; else the close (M12) plays and the
	-- binder calls actions.Back itself when it has (true either way: the screen goes once it has folded away)
	function self.HandleBack(_self: any): boolean
		if destroyed then
			return false
		end
		if passivesOpen then
			self:_passives(false)
			return true
		end
		if viewName == "Skins" then
			self:_skins(false)
			return true
		end
		if openState == "Closing" then
			return true
		end
		if openState == "Closed" then
			return false
		end
		startClose(false)
		return true
	end

	function self.GetDefault(_self: any): GuiObject?
		local c = cards[sel]
		return if c ~= nil then c.Frame else P.Back
	end

	function self._press(_self: any, name: string): boolean
		local fn = pressers[name]
		if fn == nil then
			return false
		end
		local hiddenWhen: { [string]: boolean } = {
			Buy = not sideShown.Buy,
			Skins = not sideShown.Skins,
			Passives = not sideShown.Passives,
			Favorite = not sideShown.Favorite,
			Passive1 = not passivesOpen,
			Passive2 = not passivesOpen,
			Passive3 = not passivesOpen,
		}
		if hiddenWhen[name] then
			return false -- a hidden button can't be pressed by a click either
		end
		fn()
		return true
	end

	function self._pick(_self: any, key: string): boolean
		for i, e in list do
			if (e.SkinId or e.Id) == key then
				selectIndex(i, "click")
				return true
			end
		end
		return false
	end

	function self._hover(_self: any, name: string, on: boolean): boolean
		local cardId = string.match(name, "^Card:(.+)$")
		if cardId ~= nil then
			for _, c in cards do
				if (c.Entry.SkinId or c.Entry.Id) == cardId then
					hoverCard(c, on)
					return true
				end
			end
			return false
		end
		local fn = hovers[name]
		if fn == nil then
			return false
		end
		fn(on)
		return true
	end

	function self._mode(_self: any, forced: string?)
		forcedMode = forced
		mode = modeNow()
		rebase()
		for _, g in glyphs do
			g.Visible = mode == "Console"
		end
	end

	-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) Step's stage step, made once (a new closure every frame before)
	function held.StepStage()
		stage:Step(held.StageDt)
	end

	function self.Step(_self: any, dt: number)
		if destroyed then
			return
		end
		local d = if dt ~= dt then 0 else math.clamp(dt, 0, 0.25)
		m:Step(d)
		-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) the same pcall and warning as safe(), without its closure and pack
		held.StageDt = d
		local stepped, problem = pcall(held.StepStage)
		if not stepped then
			warn("[WeaponsScreenFinal] " .. tostring(problem))
		end
		self.Preview = stage.Preview
		-- a close whose Back didn't take the screen away: back to the screen as it was
		if openState == "Closed" and self._closedAt ~= nil and m.T - self._closedAt > 0.6 then
			restoreShown()
			self._closedAt = nil
		end
		-- an overlay that ran out without the profile agreeing: the profile wins again
		local changed = false
		for id, o in wornOverlay do
			if o.Until <= m.T then
				wornOverlay[id] = nil
				changed = true
			end
		end
		if changed and view ~= nil then
			refreshCards()
		end
		-- (2026-11-08) a FAVORITE the server didn't confirm: the profile wins again
		for id, o in favOverlay do
			if o.Until <= m.T then
				favOverlay[id] = nil
				refreshFavorite(false)
			end
		end
		followFocus()
		local force = m.T < forceUntil
		if m.T >= nextForce then
			nextForce = m.T + 0.5
			force = true
		end
		paint(force)
		ink:Step()
	end

	function self.Inspect(_self: any): { [string]: any }
		local cardList = {}
		for i, c in cards do
			local e = c.Entry
			table.insert(cardList, {
				Id = e.SkinId or e.Id,
				Name = e.Name,
				Rarity = if e.Soon then nil else e.Rarity,
				Shine = c.Parts.ShineRest ~= nil or c.Parts.ShineSel ~= nil,
				Plate = c.Plate,
				Face = c.Face,
				Selected = c.Selected,
				Locked = c.Locked == true,
				Owned = e.Owned == true,
				Soon = e.Soon == true,
				Lvl = c.TagText or "",
				Stars = c.Stars,
				Worn = if e.SkinId ~= nil then e.Worn == true else nil,
				Price = c.PriceText or "",
				Index = i,
			})
		end
		local stats = {}
		for i = 1, 6 do
			stats[i] = { Label = (P.Stat[i].Label :: TextLabel).Text, Value = valueRolls[i].Text }
		end
		local passives = {}
		for j, r in pasRows do
			if r.Passive ~= nil and r.Frame.Visible then
				passives[j] = { Id = r.Passive.Id, Name = r.Passive.Name, On = r.Passive.On, Unlocked = r.Passive.Unlocked }
			end
		end
		local item = itemShown()
		local entry = current()
		local skin: string? = nil
		if viewName == "Skins" then
			skin = if entry ~= nil then entry.SkinId else nil
		elseif item ~= nil and not item.Soon then
			skin = Model.wornSkin(item.Id, data(), ctx, loadout())
		end
		local focus: string? = nil
		local target = GuiService.SelectedObject
		if target ~= nil and target:IsDescendantOf(root) then
			focus = target.Name
		end
		return {
			Design = "Final",
			Mode = mode,
			Tab = Model.Tabs[tab],
			View = viewName,
			Item = if item ~= nil then item.Id else nil,
			Skin = skin,
			Title = titleRoll.Text,
			Name = nameRoll.Text,
			Kills = killsFixed or fmt(math.round(killsV:rest())),
			Cards = cardList,
			Selected = sel,
			Side = { Buy = sideShown.Buy, Skins = sideShown.Skins, Passives = sideShown.Passives, Favorite = sideShown.Favorite },
			FavoriteOn = favLit == true,
			SkinsLabel = if P.SkinsLabel ~= nil then (P.SkinsLabel :: TextLabel).Text else "",
			BuyText = if P.BuyLabel ~= nil then (P.BuyLabel :: TextLabel).Text else "",
			PassivesOpen = passivesOpen,
			Passives = passives,
			Stats = stats,
			Message = if messageShown and P.Message ~= nil then (P.Message :: TextLabel).Text else "",
			Toast = toastText,
			Coins = fmt(math.round(coinsV:rest())),
			Gems = fmt(gemsValue),
			Focus = focus,
			Glyphs = mode == "Console",
			TestSplat = testSplat ~= nil and ink:IsShown(testSplat),
			Open = openState == "Shown" or openState == "Opening",
			State = openState,
			Busy = m:Busy() or ink:Busy(),
			Ink = ink:Inspect(),
			Scroll = scrollV.V,
			ScrollMax = scrollMax,
			Stage = safe(function()
				return stage:Inspect()
			end),
			Layout = Layout ~= nil,
		}
	end

	function self.Destroy(_self: any)
		if destroyed then
			return
		end
		destroyed = true
		for _, c in connections do
			c:Disconnect()
		end
		for _, w in wires do
			for _, c in w.Connections do
				c:Disconnect()
			end
		end
		safe(function()
			stage:Destroy()
		end)
		for _, c in cardCache do
			if c.Picture ~= nil then
				safe(function()
					c.Picture:Destroy()
				end)
			end
			c.Frame:Destroy()
		end
		ink:Destroy()
		m:Clear()
		-- the template as it was: positions, sizes, transparencies
		for _, n in nodes do
			if n.BasePos ~= nil and not isRuntime(n.Obj) then
				n.Obj.Position = n.BasePos
				if not n.NoScale then
					n.Obj.Size = n.BaseSize
				end
				if n.Fader ~= nil then
					n.Fader:Apply(1, true)
				end
			end
		end
		for _, fn in restore do
			pcall(fn)
		end
		for _, d in root:GetDescendants() do
			if d:GetAttribute(RUNTIME) == true then
				d:Destroy()
			end
		end
		inkLayer:Destroy()
		blankSelection:Destroy()
		for frame, was in hiddenFrames do
			if frame.Parent ~= nil then
				(frame :: GuiObject).Visible = was
			end
		end
	end

	------------------------------------------------------------------------------------------------
	-- first fill
	------------------------------------------------------------------------------------------------
	onInputKind()
	mode = modeNow()
	rebase()
	list = Model.items(1, data(), ctx, loadout())
	sel = 1
	setCards(list)
	for j, c in cards do
		selectCard(c, j == sel, true)
	end
	for j = 1, 4 do
		if j == 1 then
			tabInk("Show", 1)
		else
			tabInk("Hide", j)
		end
	end
	if Motion.TestSplat == "Rest" and testSplat ~= nil then
		ink:Show(testSplat)
	end
	showItem(true)
	linkGraph()
	for _, g in glyphs do
		g.Visible = mode == "Console" and inputKind == "Gamepad"
	end
	paint(true)
	ink:Step()
	return self
end

return table.freeze(Final)
