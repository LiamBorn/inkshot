--!strict
--[[
	UpdateListController.UpdateListScreen — the binder of the Update List (WHAT'S NEW) screen (2026-11-11, Update List
	build, session ul-screen; reference/update_list/PLAN.md §3-§6 with all 23 ★ picks, build/CONTRACT.md §2-§5; every
	motion is the preview engine's, reference/update_list/preview/updatelist.js). Template: StarterGui.UI.UpdateListScreen
	(the lead's import of Figma 1701:101; same tree as Drafts.UpdateListScreen_Import). It draws the cards the controller
	hands it and reports what the player does; it decides nothing about the data (UpdateLogModel) or the seen mark.

	  UpdateListScreen.bind(gui, ctx) -> Binder
	      ctx = { Now() -> number, Device() -> "PC" | "Touch" | "Pad", TenFoot() -> boolean, Close() (the ✕ / the dark
	              space with no card open: the controller's close), Switch(name) -> boolean? (the controller's Wrap, Shine,
	              InkFx, DetailCard switches; nil / true = on), Preload: boolean? (false: no picture preload, specs) }
	  binder:SetEntries(entries) -> boolean   the cards (UpdateLogModel entries, newest first) as clones of Card1; true if rebuilt
	  binder:Prepare(lastSeen)                 before an open: page 1 (D20), everything hidden, new = Update > lastSeen (D16)
	  binder:SetShown(shown)                   the screen is (not) up: layout, pad glyphs
	  binder:Present(wiped)                    it went up: under the open wipe (wiped) the black is there at once
	  binder:PlayOpen(at?)                     M1 from `at` (the wipe's reveal + 0.05 s; default now)
	  binder:PlayJoin()                        M14: the black fades in 0.20 s, M1 0.12 s later (no wipe)
	  binder:PlayClose() -> (fadeAt, lobbyAt, doneAt)   M8 (an open card closes first); the lobby may come back at lobbyAt
	  binder:Turn(dir, via?) -> boolean        M3 (via "click" | "key" | "wheel" | "pad"); binder:CycleTab(dir) = a key turn
	  binder:Wheel(dir) -> boolean             M4: one page per notch, at most one per 0.18 s; ignored with a card open
	  binder:DragTo(px) / binder:Release(velocityPx?)   M5 (px > 0 / velocity > 0: the finger moves left, to the next page)
	  binder:OpenCard(slot) -> boolean         M7 (slot 0-based on the page shown)   binder:CloseCard() -> boolean
	  binder:IsCardOpen() -> boolean           (also true for the 0.09 s between the click and the card leaving its slot)
	  binder:Focus(slot?, ride?)  binder:PadMove(dir)  binder:PadA()     M9 (Focus(nil) hides the ring)
	  binder:HandleBack() -> boolean           closes the open card (true); false: nothing open here (close the screen)
	  binder:Step(now)                         every frame while shown or closing: motion, timers, the layout follows the screen
	  binder:Rest(shown)                       every part at once at its rest look (shown) or hidden (false)
	  binder:Inspect() -> table                binder:Destroy()
	Devices (PLAN §6, UpdateListLayout): PC / TV use the template's 16:9 board (TV x 0.92); Tablet / Phone re-lay the same
	parts on a touch board (3 a page; a phone shows names only and opens a card sideways). Pad: a white 4 px + green ring
	(no Roblox selection: the cards / boxes are not Selectable; the controller binds the D-pad / A / B / LB / RB), LB / RB / B /
	A glyphs. Gui attributes for previews (session only, Studio): ForceDevice "PC" | "Touch" | "Pad", ForceTenFoot, PreviewSize.
	No CanvasGroups: a card fades through each part's own transparency, so text stays crisp. While it is stepped the binder
	writes every animated transparency each frame (RenderStepped, before the frame draws), so UiScreens' Fade never shows
	through; Prepare writes every one of them hidden before the screen is shown, so the Fade has nothing of ours to capture.
]]

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local UserInputService = game:GetService("UserInputService")

local UI = script.Parent.Parent.Parent.UI
local UiFx = require(UI.UiFx)
local InkSplat = require(UI.InkSplat)
local CardShine = require(UI.CardShine)
local Motion = require(script.Parent.UpdateListMotion)
local Layout = require(script.Parent.UpdateListLayout)

local Glyphs: any = nil
do
	local ok, mod = pcall(function(): any
		local input = ReplicatedStorage.Shared:FindFirstChild("Input")
		local g = if input ~= nil then input:FindFirstChild("Glyphs") else nil
		return if g ~= nil and g:IsA("ModuleScript") then require(g) :: any else nil
	end)
	Glyphs = if ok then mod else nil
end

local T = Motion.T
local Val = Motion.Val
local CARD = Layout.Card
local FSK = Layout.FSK
local WHITE = Color3.new(1, 1, 1)
local FONT = Enum.Font.FredokaOne
local RING_TOP = 50 -- card px: the ring (and the shine) start under the picture's pop-out
local TITLE_W = 600 -- the template's title box at its 86.6 px text
local TITLE_FS = 75 * FSK
local PAGER_W, PAGER_H = 350, 76.2 -- the pager's own px (template / Figma)
local DATE_SEP = " · "

local UpdateListScreen = {}
UpdateListScreen.Version = "2026-11-11 ul-screen"

-- a button's clicks / taps / pad A through the kit (no kit scale, ring or drips: the motion is ours)
local CARD_FX = { HoverScale = 1, PressScale = 1, SelectionRing = false, Drips = false }
local BOX_FX = { HoverScale = 1, PressScale = 1, SelectionRing = false, Drips = false }
local DISMISS_FX = { HoverScale = 1, PressScale = 1, SelectionRing = false, Drips = false, Sound = false, HoverSound = false, MinTouchSize = 0 }

local function round(x: number): number
	return math.floor(x + 0.5)
end

local function measure(text: string, size: number, widthPx: number): Vector2
	local ok, v = pcall(function(): Vector2
		return TextService:GetTextSize(text, size, FONT, Vector2.new(math.max(widthPx, 1), 100000))
	end)
	return if ok then v else Vector2.new(widthPx, size * 1.2 * math.max(1, math.ceil(#text * size * 0.55 / math.max(widthPx, 1))))
end

local function lineHeight(size: number): number
	return math.max(1, measure("Ag", size, 100000).Y)
end

-- a name in its box (card px wide) at `px` screen px per card px: two lines at most, shrinking to MinShrink (D4)
local function fitName(text: string, fs: number, w: number, px: number): (number, number, number, number)
	local shrink = 1
	local size, lh, lines = 1, 1, 1
	for _ = 1, 12 do
		size = math.max(1, round(fs * shrink * px))
		lh = lineHeight(size)
		lines = math.max(1, round(measure(text, size, w * px).Y / lh))
		if lines <= 2 or shrink <= CARD.MinShrink + 1e-6 then
			break
		end
		shrink = math.max(CARD.MinShrink, shrink * CARD.ShrinkStep)
	end
	return size, lh, lines, shrink
end

-- D4's "…" (lead fix 2026-11-12): Roblox's TextTruncate.AtEnd leaves the "…" out when the cut falls at the end of a full
-- line, and under a UIScale (the hover grow), so a card cuts its description itself: the most whole words that fit in
-- maxLines lines at this size and width, trailing punctuation dropped, then "…" (AtEnd stays on as a backstop).
local ELLIPSIS = "\u{2026}"
local function clipText(text: string, size: number, widthPx: number, maxLines: number): string
	local w = math.max(1, math.floor(widthPx) - 1)
	local room = maxLines * lineHeight(size) + 0.5
	local function fits(s: string): boolean
		return measure(s, size, w).Y <= room
	end
	if text == "" or fits(text) then
		return text
	end
	local words = string.split(text, " ")
	local lo, hi, best = 1, #words - 1, ""
	while lo <= hi do
		local mid = (lo + hi) // 2
		local cand = string.gsub(table.concat(words, " ", 1, mid), "[%s%.,;:!%?%-]+$", "") .. ELLIPSIS
		if fits(cand) then
			best, lo = cand, mid + 1
		else
			hi = mid - 1
		end
	end
	return if best ~= "" then best else ELLIPSIS
end

function UpdateListScreen.bind(gui: ScreenGui, ctx: any): any
	local self: any = { Gui = gui, Shown = false }
	local connections: { any } = {}
	local created: { Instance } = {}

	local function find(path: string): any
		local node: Instance? = gui
		for part in string.gmatch(path, "[^%.]+") do
			node = if node ~= nil then node:FindFirstChild(part) else nil
		end
		return node
	end
	local screen = find("Screen")
	local scrim = find("Screen.Scrim")
	local board = find("Screen.Board")
	local pager = find("Screen.Board.Pager")
	local count = find("Screen.Board.Pager.Count")
	local pill = find("Screen.Board.Pager.Count.Pill")
	local countText = find("Screen.Board.Pager.Count.CountText")
	local nextBtn = find("Screen.Board.Pager.NextBtn")
	local prevBtn = find("Screen.Board.Pager.PrevBtn")
	local closeBtn = find("Screen.Board.CloseBtn")
	local title = find("Screen.Board.Title")
	local titleText = find("Screen.Board.Title.Text")
	local titleShadow = find("Screen.Board.Title.Shadow")
	local cardsFrame = find("Screen.Board.Cards")
	local card1 = find("Screen.Board.Cards.Card1")
	assert(
		screen and scrim and board and pager and count and pill and countText and nextBtn and prevBtn and closeBtn and title
			and titleText and cardsFrame and card1,
		"UpdateListScreen: the template is missing a part (Screen / Scrim / Board / Pager.Count / Next / Prev / CloseBtn / Title / Cards.Card1)"
	)
	for _, n in { "Art", "Panel", "UpdateName", "Description", "Tag" } do
		assert(card1:FindFirstChild(n) ~= nil, "UpdateListScreen: Card1 has no " .. n)
	end

	local function now(): number
		return ctx.Now()
	end
	local function on(name: string): boolean
		if ctx.Switch == nil then
			return true
		end
		return ctx.Switch(name) ~= false
	end
	local function connect(sig: RBXScriptSignal, fn: (...any) -> ())
		table.insert(connections, sig:Connect(fn))
	end
	local function make(class: string, props: { [string]: any }, parent: Instance?): any
		local inst = Instance.new(class)
		for k, v in props do
			(inst :: any)[k] = v
		end
		if parent ~= nil then
			inst.Parent = parent
		end
		table.insert(created, inst)
		return inst
	end
	-- clicks, taps (and pad A on a selected button) through UiFx's Activated; a plain Activated without the kit
	local function onActivate(button: GuiButton, opts: any, fn: () -> ())
		local ok, handle = pcall(function(): any
			return (UiFx :: any).Button(button, opts)
		end)
		if ok and handle ~= nil and handle.Activated ~= nil then
			table.insert(connections, handle.Activated:Connect(fn))
		else
			connect(button.Activated, fn)
		end
	end

	-- ------------------------------------------------------------------ the template's rest look
	local rest = {
		Art = card1.Art.ImageTransparency,
		Panel = card1.Panel.ImageTransparency,
		Name = card1.UpdateName.TextTransparency,
		Desc = card1.Description.TextTransparency,
		Tag = card1.Tag.TextTransparency,
		TitleText = titleText.TextTransparency,
		TitleShadow = if titleShadow then titleShadow.TextTransparency else 0.5,
		Pill = 1 - pill.ImageTransparency, -- the pager's 35 % (alpha)
		Count = 1 - countText.TextTransparency,
		Scrim = 1 - scrim.BackgroundTransparency, -- black 80 %
	}
	if rest.Scrim <= 0.01 then
		rest.Scrim = T.Scrim
	end

	-- ------------------------------------------------------------------ the card template (a clean clone of Card1)
	cardsFrame.Visible = false
	local template = card1:Clone()
	for _, d in template:GetDescendants() do
		if d.Name == "UiFxHitArea" or d.Name == "UiFxScale" or d.Name == "UiScreensPop" or string.sub(d.Name, 1, 4) == "Drip" then
			d:Destroy()
		end
	end
	do
		local inner = Instance.new("Frame")
		inner.Name = "Inner"
		inner.BackgroundTransparency = 1
		inner.BorderSizePixel = 0
		inner.AnchorPoint = Vector2.new(0.5, 0.55)
		inner.Position = UDim2.fromScale(0.5, 0.55)
		inner.Size = UDim2.fromScale(1, 1)
		local grow = Instance.new("UIScale")
		grow.Name = "UpdateListGrow"
		grow.Parent = inner
		for _, n in { "Art", "Panel", "UpdateName", "Description", "Tag" } do
			(template :: any)[n].Parent = inner
		end
		inner.Parent = template
		local art = inner.Art
		art.AnchorPoint = Vector2.new(0.5, 1) -- E4: the picture pops out from its bottom centre
		art.Position = UDim2.fromScale(0.5, CARD.ArtH / CARD.H)
		art.Size = UDim2.fromScale(1, CARD.ArtH / CARD.H)
		local pop = Instance.new("UIScale")
		pop.Name = "UpdateListPop"
		pop.Parent = art
		-- the paragraph labels: sized here (CONTRACT §2: TextScaled off, wrapped, px sizes, top, "…")
		for _, n in { "UpdateName", "Description" } do
			local l = inner:FindFirstChild(n) :: TextLabel
			local c = l:FindFirstChildOfClass("UITextSizeConstraint")
			if c ~= nil then
				c:Destroy()
			end
			l.TextScaled = false
			l.TextWrapped = true
			l.TextXAlignment = Enum.TextXAlignment.Left
			l.TextYAlignment = Enum.TextYAlignment.Top
			l.TextTruncate = Enum.TextTruncate.AtEnd
		end
		-- M12 / D16: the CardShine band, once for a new update
		local shine = Instance.new("Frame")
		shine.Name = "Shine"
		shine.BackgroundColor3 = WHITE
		shine.BackgroundTransparency = 1 - T.Shine.Strength
		shine.BorderSizePixel = 0
		shine.AnchorPoint = Vector2.new(0, 0)
		shine.Position = UDim2.fromScale(0, RING_TOP / CARD.H)
		shine.Size = UDim2.fromScale(1, (CARD.H - RING_TOP) / CARD.H)
		shine.ZIndex = 6
		shine.Visible = false
		CardShine.attach(shine)
		shine.Parent = inner
		template.Name = "CardTemplate"
		template.Visible = true
		template.Selectable = false
		template.AutoButtonColor = false
		template.AnchorPoint = Vector2.new(0.5, 0.55)
		template.ZIndex = 1
	end

	-- ------------------------------------------------------------------ parts built at bind
	local strip = make("Frame", {
		Name = "Strip",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		ZIndex = cardsFrame.ZIndex,
	}, board)
	local detailLayer = make("Frame", {
		Name = "Detail",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		ZIndex = cardsFrame.ZIndex + 2,
	}, board)
	-- a click on the dark space (D7): a see-through button over the black, under everything else
	local dismiss = make("TextButton", {
		Name = "Dismiss",
		Text = "",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Selectable = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 1,
	}, scrim)
	-- E8 the pad's focus ring: white 4 px + a green glow
	local ring = make("Frame", {
		Name = "Ring",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 0),
		ZIndex = cardsFrame.ZIndex + 1,
		Visible = false,
	}, board)
	local ringCorner = make("UICorner", {}, ring)
	local ringStroke = make("UIStroke", { Color = WHITE, Thickness = T.Focus.Stroke, Transparency = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, ring)
	local glow = make("Frame", {
		Name = "Glow",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 1,
	}, ring)
	local glowCorner = make("UICorner", {}, glow)
	local glowStroke = make("UIStroke", { Color = Color3.fromRGB(73, 243, 101), Thickness = T.Focus.Glow, Transparency = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, glow)
	-- the board's own scale (M8: 1 -> 0.985)
	local boardZoom = make("UIScale", { Name = "UpdateListZoom" }, board)
	-- E6 the count roll: two labels in a clipping frame over the pill
	local roll = make("Frame", {
		Name = "Roll",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		ClipsDescendants = true,
		ZIndex = countText.ZIndex,
	}, count)
	countText.Visible = false
	local labA = countText:Clone()
	labA.Name = "LabA"
	labA.Visible = true
	labA.Parent = roll
	table.insert(created, labA)
	local labB = countText:Clone()
	labB.Name = "LabB"
	labB.Visible = true
	labB.TextTransparency = 1
	labB.Parent = roll
	table.insert(created, labB)
	local labHome = countText.Position
	local countBump = make("UIScale", { Name = "UpdateListBump" }, count)

	-- ------------------------------------------------------------------ state
	local geo: Layout.Geom? = nil
	local unitPx = 0
	local laidView, laidDevice, laidTen = Vector2.zero, "", false
	local cards: { any } = {}
	local entriesSig = ""
	local nPages = 1
	local pos, drag = Val.new(0), Val.new(0)
	local titleA, titleDy = Val.new(0), Val.new(0)
	local pagerA, pagerDy = Val.new(0), Val.new(0)
	local closeA, closeDx = Val.new(0), Val.new(0)
	local scrimA, zoom = Val.new(0), Val.new(1)
	local rollV, rollDir, rollId = Val.new(0), 1, 0
	local pillS = Val.new(1)
	local R = { X = Val.new(0), Y = Val.new(0), W = Val.new(10), H = Val.new(10), A = Val.new(0) }
	local shownCount = "1/1"
	local hovered: any = nil
	local focused: number? = nil
	local det: any = nil
	local detPending = false
	local dets: { any } = {} -- open and closing detail cards (rendered until removed)
	local splats: { any } = {}
	local timers: { { At: number, Fn: () -> () } } = {}
	local closing = false
	local closeTimes = { Fade = 0, Lobby = 0, Done = 0 }
	local dragging = false
	local dragEndAt = -1e9
	local lastWheel = -1e9
	local splatN = 0
	local homes = {
		Title = { Position = title.Position, Size = title.Size },
		Pager = { Position = pager.Position, Size = pager.Size },
		Close = { Position = closeBtn.Position, Size = closeBtn.Size },
		Board = board.Size,
	}
	local titleHome, pagerHome, closeHome = homes.Title.Position, homes.Pager.Position, homes.Close.Position
	local ar = board:FindFirstChildOfClass("UIAspectRatioConstraint")

	-- written-value cache: Step writes every animated property each frame; unchanged ones are skipped (reset whenever
	-- something else may have written them: Prepare / Present / Rest / a layout)
	local cache: { [any]: { [string]: any } } = {}
	local function putN(obj: any, prop: string, v: number)
		local c = cache[obj]
		if c == nil then
			c = {}
			cache[obj] = c
		end
		local old = c[prop]
		if old == nil or math.abs(old - v) > 1e-4 then
			c[prop] = v
			obj[prop] = v
		end
	end
	local function put(obj: any, prop: string, v: any)
		local c = cache[obj]
		if c == nil then
			c = {}
			cache[obj] = c
		end
		if c[prop] ~= v then
			c[prop] = v
			obj[prop] = v
		end
	end

	local function after(at: number, fn: () -> ())
		table.insert(timers, { At = at, Fn = fn })
	end
	local function runTimers(t: number)
		if #timers == 0 then
			return
		end
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].At <= t then
				table.insert(due, timers[i])
				table.remove(timers, i)
			end
		end
		table.sort(due, function(a, b)
			return a.At < b.At
		end)
		for _, tm in due do
			local ok, err = pcall(tm.Fn)
			if not ok then
				warn("[UpdateListScreen] timer failed: " .. tostring(err))
			end
		end
	end

	-- ------------------------------------------------------------------ devices
	local function currentDevice(): string
		local forced = gui:GetAttribute("ForceDevice")
		if type(forced) == "string" then
			return forced
		end
		local ok, d = pcall(ctx.Device)
		return if ok and type(d) == "string" then d else "PC"
	end
	local function tenFoot(): boolean
		local forced = gui:GetAttribute("ForceTenFoot")
		if type(forced) == "boolean" then
			return forced
		end
		local ok, v = pcall(function(): any
			return if ctx.TenFoot ~= nil then ctx.TenFoot() else false
		end)
		return ok and v == true
	end
	local function viewSize(): Vector2
		local p = gui:GetAttribute("PreviewSize")
		if typeof(p) == "Vector2" then
			return p
		end
		return gui.AbsoluteSize
	end
	local function isPad(): boolean
		return currentDevice() == "Pad"
	end
	local function isTouch(): boolean
		return currentDevice() == "Touch"
	end
	local function wrapOn(): boolean
		return on("Wrap")
	end
	local function G(): Layout.Geom
		return geo :: Layout.Geom
	end
	local function currentUnitPx(): number
		local g = geo
		if g == nil then
			return 0
		end
		local preview = typeof(gui:GetAttribute("PreviewSize")) == "Vector2"
		local abs = board.AbsoluteSize
		if not preview and abs.Y > 1 then
			return abs.Y / g.DH
		end
		local view = viewSize()
		return Layout.unitPx(g, view.X, view.Y)
	end

	-- ------------------------------------------------------------------ pages
	local function page(): number
		return math.round(pos:goal()) % nPages
	end
	local function onPage(p: number): { any }
		local out = {}
		for _, c in cards do
			if c.Page == p then
				table.insert(out, c)
			end
		end
		return out
	end
	local function reflow()
		local per = G().Per
		nPages = Motion.pageCount(#cards, per)
		for i, c in cards do
			local p, j = Motion.place(i, per)
			c.Page, c.Slot = p, j
			c.Count = math.min(per, #cards - p * per)
		end
	end
	local function setCountNow(p: number, n: number)
		shownCount = Motion.countText(p, n)
		labA.Text = shownCount
		labB.Text = shownCount
		rollV:set(0)
		rollId += 1
	end
	-- E6: the count rolls 0.18 s (up for next, down for back); a second turn mid-roll restarts it from its end
	local function setCount(p: number, n: number, dir: number)
		local txt = Motion.countText(p, n)
		if txt == shownCount then
			return
		end
		local t = now()
		if rollV:busy() or rollV:step(t) > 0 then
			labA.Text = shownCount
		end
		shownCount = txt
		rollDir = if dir >= 0 then 1 else -1
		labB.Text = txt
		rollV:set(0):spec(t, 1, T.Roll)
		rollId += 1
		local id = rollId
		after(t + T.Roll.Settle, function()
			if id == rollId then
				labA.Text = txt
				rollV:set(0)
			end
		end)
	end
	local boxes: { any } = {}
	local prevB: any, nextB: any, closeB: any = nil, nil, nil
	-- D9: the arrows only from page 2 (M10: they pop in, 0.28 s Back Out, 40 ms apart)
	local function arrowsShow(show: boolean, animate: boolean)
		local t = now()
		for i, b in { prevB, nextB } do
			if animate then
				if show then
					b.Pop:set(0):spec(t, 1, T.Arrows.In, T.Arrows.In.Stagger * (i - 1))
				else
					b.Pop:spec(t, 0, T.Arrows.Out)
				end
			else
				b.Pop:set(if show then 1 else 0)
			end
		end
	end
	-- M12 / D16: new updates shine once, the first time they're in view
	local function shineNew(p: number, delay: number)
		if not on("Shine") then
			return
		end
		local t = now()
		local j = 0
		for _, c in onPage(p) do
			if c.IsNew then
				c.IsNew = false
				c.ShineAt = t + delay + T.Shine.Gap * j
				j += 1
			end
		end
	end
	local function hover(c: any)
		hovered = c
		local t = now()
		for _, o in cards do
			local want = if o == c then 1 else 0
			if o.Hov:goal() ~= want then
				o.Hov:spec(t, want, T.Card.Hover)
			end
		end
	end

	-- ------------------------------------------------------------------ ink (§5a): white splats, on a click only
	local function splat(parent: Instance, cx: number, cy: number, size: number, pw: number, ph: number, rot: number, z: number)
		if not on("InkFx") or pw <= 0 or ph <= 0 then
			return
		end
		local ok, err = pcall(function()
			local arts = InkSplat.Art.Splats
			splatN = splatN % #arts + 1
			local img = Instance.new("ImageLabel")
			img.Name = "UpdateListSplat"
			img.BackgroundTransparency = 1
			img.BorderSizePixel = 0
			img.Image = arts[splatN]
			img.ImageColor3 = WHITE
			img.ImageTransparency = 1
			img.AnchorPoint = Vector2.new(0.5, 0.5)
			img.Position = UDim2.fromScale(cx / pw, cy / ph)
			img.Size = UDim2.fromScale(size / pw, size / ph)
			img.Rotation = rot
			img.ZIndex = z
			local sc = Instance.new("UIScale")
			sc.Scale = T.Ink.Land.From
			sc.Parent = img
			img.Parent = parent
			local t = now()
			local hold = T.Ink.Land.Time + T.Ink.Hold
			table.insert(splats, {
				Inst = img,
				Scale = sc,
				A = Val.new(0):spec(t, 1, T.Ink.Appear):spec(t, 0, T.Ink.Dry, hold),
				S = Val.new(T.Ink.Land.From):spec(t, 1, T.Ink.Land):spec(t, T.Ink.Dry.To, T.Ink.Dry, hold),
				Ends = t + hold + T.Ink.Dry.Time + 0.05,
			})
		end)
		if not ok then
			warn("[UpdateListScreen] splat failed: " .. tostring(err))
		end
	end
	local function pagerSplat(b: any, dir: number)
		local cx = if b == prevB then 37.5 else PAGER_W - 37.5
		splat(pager, cx, PAGER_H / 2, T.Ink.Box, PAGER_W, PAGER_H, if dir > 0 then T.Ink.Turn else -T.Ink.Turn, 0)
	end
	local function closeCentre(): (number, number, number)
		local g = G()
		if g.Touch then
			local C = g.Close
			return C.X + 37.5 * C.F, C.Y + 38 * C.F, C.F
		end
		local p = homes.Close.Position
		return p.X.Scale * g.DW, p.Y.Scale * g.DH, 1
	end

	-- ------------------------------------------------------------------ boxes (‹ › ✕): 35 % at rest, light + grow on hover / press
	local function newBox(btn: any, isClose: boolean): any
		local box, glyph = btn:FindFirstChild("Box"), btn:FindFirstChild("Glyph")
		btn.Selectable = false
		btn.AutoButtonColor = false
		local b = {
			Btn = btn,
			Box = box,
			Glyph = glyph,
			GlyphHome = if glyph then glyph.Size else UDim2.new(),
			BoxScale = if box then make("UIScale", { Name = "UpdateListScale" }, box) else nil,
			Hv = Val.new(0),
			Lit = Val.new(0),
			Pop = Val.new(1),
			Ps = Val.new(1),
			PressedAt = -1e9,
			IsClose = isClose,
		}
		table.insert(boxes, b)
		return b
	end
	prevB = newBox(prevBtn, false)
	nextB = newBox(nextBtn, false)
	closeB = newBox(closeBtn, true)
	-- a press squashes the box (0.94, 0.06 Quad In -> 0.14 Back Out); the touch-down already did it for a tap
	local function press(b: any, t: number)
		if t - b.PressedAt < 0.2 then
			return
		end
		b.PressedAt = t
		b.Ps:spec(t, T.Press.Down.To, T.Press.Down):spec(t, 1, T.Press.Up)
	end
	local function light(b: any, t: number, hold: number)
		b.Lit:set(0):spec(t, 1, T.Lit.Up):spec(t, 0, T.Lit.Down, hold)
	end

	-- ------------------------------------------------------------------ the layout (PLAN §6)
	local chips: { any } = {}
	local function chip(parent: Instance, code: Enum.KeyCode, cx: number, cy: number, size: number, pw: number, ph: number, group: string): any
		local holder = make("Frame", {
			Name = "PadChip",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(cx / pw, cy / ph),
			Size = UDim2.fromScale(size / pw, size / ph),
			BackgroundColor3 = Color3.fromRGB(20, 20, 24),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ZIndex = 8,
			Visible = false,
		}, parent)
		make("UIAspectRatioConstraint", { AspectRatio = 1 }, holder)
		make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, holder)
		local stroke = make("UIStroke", { Color = WHITE, Thickness = 2, Transparency = 1 }, holder)
		local pic: any, label: any = nil, nil
		local okImage, image = pcall(function(): string
			return UserInputService:GetImageForKeyCode(code)
		end)
		if okImage and type(image) == "string" and image ~= "" then
			pic = make("ImageLabel", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.8, 0.8),
				BackgroundTransparency = 1,
				Image = image,
				ImageTransparency = 1,
				ZIndex = 9,
			}, holder)
		else
			local text = ({ ButtonL1 = "LB", ButtonR1 = "RB", ButtonA = "A", ButtonB = "B" } :: any)[code.Name] or ""
			if Glyphs ~= nil then
				pcall(function()
					local style = Glyphs.DetectPadStyle(function(k: Enum.KeyCode): string
						return UserInputService:GetStringForKeyCode(k)
					end)
					local glyph = Glyphs.ForKeyCode(code, style)
					if glyph ~= nil and type(glyph.Text) == "string" and glyph.Text ~= "" then
						text = glyph.Text
					end
				end)
			end
			label = make("TextLabel", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.78, 0.62),
				BackgroundTransparency = 1,
				Font = FONT,
				TextScaled = true,
				Text = text,
				TextColor3 = WHITE,
				TextTransparency = 1,
				ZIndex = 9,
			}, holder)
		end
		local c = { Holder = holder, Stroke = stroke, Pic = pic, Label = label, Group = group }
		table.insert(chips, c)
		return c
	end
	-- the preview's glyph() spots: LB / RB beside ‹ ›, B on the ✕ (its left), A on the ring's corner
	chip(pager, Enum.KeyCode.ButtonL1, -28, 38, 36, PAGER_W, PAGER_H, "Pager")
	chip(pager, Enum.KeyCode.ButtonR1, PAGER_W + 28, 38, 36, PAGER_W, PAGER_H, "Pager")
	chip(closeBtn, Enum.KeyCode.ButtonB, -26, 38, 36, 75, 76, "Close")
	local aChip = chip(ring, Enum.KeyCode.ButtonA, 0, 0, 1, 1, 1, "Ring")

	local function rect(obj: any, x: number, y: number, w: number, h: number, pw: number, ph: number)
		obj.AnchorPoint = Vector2.new(0.5, 0.5)
		obj.Position = UDim2.fromScale((x + w / 2) / pw, (y + h / 2) / ph)
		obj.Size = UDim2.fromScale(w / pw, h / ph)
	end
	-- "UPDATE N" (Rotation -90): its bottom end stays put, a longer number grows upward
	local function tagRect(obj: any, cx: number, bottom: number, len: number, pw: number, ph: number)
		obj.AnchorPoint = Vector2.new(0.5, 0.5)
		obj.Position = UDim2.fromScale(cx / pw, (bottom - len / 2) / ph)
		obj.Size = UDim2.fromScale(len / pw, CARD.Tag.H / ph)
	end

	-- D4: the name (2 lines at most, shrinking to 70 %), the description right under it (3 or 4 lines, "…")
	local function fitCard(c: any)
		local g = G()
		local px = g.K * unitPx
		if px <= 0.01 then
			return
		end
		local nameFs = CARD.Head.Fs * FSK * g.HeadBump
		local size, lh, lines = fitName(c.Entry.Name, nameFs, g.HeadW, px)
		c.Name.TextSize = size
		local lhC = lh / px
		rect(c.Name, CARD.Head.X, CARD.PanelY + CARD.Head.Y, g.HeadW, math.min(lines, 2) * lhC + 2, CARD.W, CARD.H)
		c.Lines = lines
		c.Desc.Visible = g.Body
		if g.Body then
			local bsize = math.max(1, round(CARD.Body.Fs * FSK * px))
			local blh = lineHeight(bsize) / px
			local top = CARD.Head.Y + math.min(lines, 2) * lhC + CARD.Gap
			local maxLines = if lines >= 2 then CARD.Lines.TwoLines else CARD.Lines.OneLine
			c.Desc.TextSize = bsize
			c.Desc.Text = clipText(tostring(c.Entry.Description or ""), bsize, CARD.Body.W * px, maxLines)
			rect(c.Desc, CARD.Body.X, CARD.PanelY + top, CARD.Body.W, maxLines * blh + 1, CARD.W, CARD.H)
			c.MaxLines = maxLines
		end
		tagRect(c.Tag, CARD.Tag.Cx, CARD.Tag.Bottom, Layout.tagLength(c.Tag.Text), CARD.W, CARD.H)
	end

	-- the opened card's layout at its end scale (M7): the whole description, "Update N · date", the panel's size
	local function fitDetail(d: any)
		local g = G()
		local D = g.Detail
		local SD = D.Side
		local kD = D.K
		local px = math.max(kD * unitPx, 0.05)
		local pw = if SD then SD.Pw else CARD.W
		d.PX = if SD then SD.Px else 0
		d.PW = pw
		d.HeadW = if SD then pw - CARD.Head.X - 52 else g.HeadW
		d.FullW = if SD then pw - CARD.Body.X - 52 else CARD.Body.W + 6
		local nameFs = CARD.Head.Fs * FSK * g.HeadBump
		local _, lh, lines, shrink = fitName(d.Card.Entry.Name, nameFs, d.HeadW, px)
		d.NameFs = nameFs * shrink
		d.NameLh = lh / px
		d.NameLines = math.min(lines, 2)
		d.Top0 = CARD.Head.Y + d.NameLines * d.NameLh + CARD.Gap + 2
		d.FullFs = D.BodyFs
		local fsize = math.max(1, round(D.BodyFs * px))
		d.FullH = measure(d.Full.Text, fsize, d.FullW * px).Y / px
		d.DateFs = CARD.Body.Fs * FSK
		d.DateH = lineHeight(math.max(1, round(d.DateFs * px))) / px
		local pH0 = math.max(CARD.PanelH, d.Top0 + d.FullH + 46)
		d.PT = if SD then SD.Py else D.PanelTop
		d.PH = if SD then math.max(CARD.ArtH - SD.Py, pH0) else pH0
		local dW = math.max(CARD.W, d.PX + pw)
		local dH = math.max(CARD.ArtH, d.PT + d.PH)
		d.To = { X = g.DW / 2 - dW * kD / 2, Y = D.Cy - dH * kD / 2, K = kD }
	end

	local function placeChips()
		local k = G().K
		local s = math.max(1, 40 * k * unitPx)
		local off = 6 * k * unitPx
		aChip.Holder.Position = UDim2.new(1, -off, 1, -off)
		aChip.Holder.Size = UDim2.fromOffset(s, s)
		local pad = isPad()
		for _, c in chips do
			c.Holder.Visible = pad
		end
	end
	local function strokeRing()
		ringStroke.Thickness = math.max(2, T.Focus.Stroke * unitPx)
		glowStroke.Thickness = math.max(3, T.Focus.Glow * unitPx)
		ringCorner.CornerRadius = UDim.new(0, T.Focus.Corner * unitPx)
		glowCorner.CornerRadius = UDim.new(0, T.Focus.Corner * unitPx)
	end
	local function sizeCard(c: any)
		local g = G()
		c.Inst.Size = UDim2.fromScale(CARD.W * g.K / g.DW, CARD.H * g.K / g.DH)
	end
	local function refit()
		for _, c in cards do
			fitCard(c)
		end
		if det ~= nil then
			fitDetail(det)
		end
		strokeRing()
		placeChips()
	end

	local function applyLayout(): boolean
		local view = viewSize()
		if view.X < 2 or view.Y < 2 then
			return false
		end
		local device, ten = currentDevice(), tenFoot()
		local kind = Layout.kind(device, view.Y, ten)
		local g = Layout.geom(kind, view.X, view.Y)
		local old = geo
		local firstShown = if old ~= nil then page() * old.Per + 1 else 1
		geo = g
		laidView, laidDevice, laidTen = view, device, ten
		local preview = typeof(gui:GetAttribute("PreviewSize")) == "Vector2"
		if g.Touch then
			if ar ~= nil then
				ar.Parent = nil
			end
			board.Size = if preview then UDim2.fromOffset(view.X, view.Y) else UDim2.fromScale(1, 1)
			local tfs = g.Title.Fs
			titleHome = UDim2.fromScale(g.Title.Cx / g.DW, (g.Title.Y + 0.6 * tfs) / g.DH)
			title.Size = UDim2.fromScale(TITLE_W * tfs / TITLE_FS / g.DW, tfs / g.DH)
			local P = g.Pager
			pagerHome = UDim2.fromScale((P.X + PAGER_W / 2 * P.F) / g.DW, (P.Y + PAGER_H / 2 * P.F) / g.DH)
			pager.Size = UDim2.fromScale(PAGER_W * P.F / g.DW, PAGER_H * P.F / g.DH)
			local C = g.Close
			closeHome = UDim2.fromScale((C.X + 37.5 * C.F) / g.DW, (C.Y + 38 * C.F) / g.DH)
			closeBtn.Size = UDim2.fromScale(75 * C.F / g.DW, 76 * C.F / g.DH)
		else
			if ar ~= nil then
				ar.Parent = board
			end
			board.Size = UDim2.fromScale(g.Board, g.Board)
			titleHome, pagerHome, closeHome = homes.Title.Position, homes.Pager.Position, homes.Close.Position
			title.Size, pager.Size, closeBtn.Size = homes.Title.Size, homes.Pager.Size, homes.Close.Size
		end
		if old == nil or old.Per ~= g.Per then
			reflow()
			local p = math.clamp((firstShown - 1) // g.Per, 0, nPages - 1)
			pos:set(p)
			drag:set(0)
			setCountNow(p + 1, nPages)
			arrowsShow(nPages > 1, false)
			if focused ~= nil then
				focused = math.min(focused, #onPage(p) - 1)
			end
		end
		unitPx = currentUnitPx()
		for _, c in cards do
			sizeCard(c)
		end
		refit()
		cache = {}
		return true
	end

	-- ------------------------------------------------------------------ cards
	local function preload(list: { any })
		if ctx.Preload == false then
			return
		end
		task.spawn(function()
			pcall(function()
				ContentProvider:PreloadAsync(list)
			end)
		end)
	end
	local function destroyCards()
		for _, c in cards do
			c.Inst:Destroy()
		end
		table.clear(cards)
	end
	local cardActivated: (c: any) -> () = function() end
	local function newCard(entry: any, index: number): any
		local inst = template:Clone()
		inst.Name = "Card_" .. index
		inst.Visible = false
		local inner = inst:FindFirstChild("Inner") :: any
		local c = {
			Inst = inst,
			Inner = inner,
			Scale = inner.UpdateListGrow,
			Art = inner.Art,
			ArtPop = inner.Art.UpdateListPop,
			Panel = inner.Panel,
			Name = inner.UpdateName,
			Desc = inner.Description,
			Tag = inner.Tag,
			Shine = inner.Shine,
			Entry = entry,
			Index = index,
			Page = 0,
			Slot = 0,
			Count = 1,
			Lines = 1,
			MaxLines = 3,
			A = Val.new(0),
			Dy = Val.new(0),
			Hov = Val.new(0),
			Ps = Val.new(1),
			ArtS = Val.new(1),
			TagA = Val.new(1),
			DimA = Val.new(1),
			Hide = Val.new(1),
			ShineAt = -1e9,
			IsNew = false,
			X = 0,
			Y = 0,
			Visible = false,
		}
		c.Art.Image = tostring(entry.Image or "")
		c.Name.Text = tostring(entry.Name or "")
		c.Desc.Text = tostring(entry.Description or "")
		c.Tag.Text = "UPDATE " .. tostring(entry.Update)
		inst.ZIndex = 1
		inst.Parent = strip
		onActivate(inst, CARD_FX, function()
			cardActivated(c)
		end)
		connect(inst.MouseEnter, function()
			if det ~= nil or detPending or dragging or closing or not self.Shown or isTouch() or focused ~= nil then
				return
			end
			if c.Page == page() then
				hover(c)
			end
		end)
		connect(inst.MouseLeave, function()
			if hovered == c and focused == nil then
				hover(nil)
			end
		end)
		return c
	end

	function self:SetEntries(entries: { any }): boolean
		local parts = {}
		for _, e in entries do
			table.insert(parts, table.concat({ tostring(e.Update), tostring(e.Name), tostring(e.Image), tostring(e.Description), tostring(e.DateText) }, "\1"))
		end
		local sig = table.concat(parts, "\2")
		if sig == entriesSig and #cards == #entries then
			return false
		end
		entriesSig = sig
		local before = nPages
		destroyCards()
		for i, e in entries do
			table.insert(cards, newCard(e, i))
		end
		if geo ~= nil then
			reflow()
			pos:set(math.round(pos:goal()) % nPages)
			for _, c in cards do
				sizeCard(c)
				fitCard(c)
			end
			local p = page()
			if self.Shown then
				-- M10 a page appears while it's open: the count rolls, the pill bumps, the arrows pop in at page 2
				setCount(p + 1, nPages, 1)
				if nPages ~= before then
					local t = now()
					pillS:spec(t, T.Pill.Peak, T.Pill):spec(t, 1, T.Pill, T.Pill.Time)
				end
				if before < 2 and nPages > 1 then
					arrowsShow(true, true)
				elseif nPages < 2 then
					arrowsShow(false, true)
				end
			else
				setCountNow(p + 1, nPages)
				arrowsShow(nPages > 1, false)
			end
		end
		-- pictures: page 1 and its neighbours first (PLAN §4), then the rest
		local per = if geo ~= nil then G().Per else 4
		local first, rest2 = {}, {}
		local n = Motion.pageCount(#cards, per)
		for i, c in cards do
			local p = (i - 1) // per
			if p <= 1 or p == n - 1 then
				table.insert(first, c.Art)
			else
				table.insert(rest2, c.Art)
			end
		end
		for _, a in rest2 do
			table.insert(first, a)
		end
		preload(first)
		cache = {}
		return true
	end

	-- every animated part hidden (written straight, no cache): UiScreens' Fade then has nothing of ours to capture
	local function hideAll()
		for _, c in cards do
			c.Inst.Visible = false
			c.Visible = false
			c.Art.ImageTransparency = 1
			c.Panel.ImageTransparency = 1
			c.Name.TextTransparency = 1
			c.Desc.TextTransparency = 1
			c.Tag.TextTransparency = 1
			c.Shine.Visible = false
		end
		titleText.TextTransparency = 1
		if titleShadow then
			titleShadow.TextTransparency = 1
		end
		pill.ImageTransparency = 1
		labA.TextTransparency = 1
		labB.TextTransparency = 1
		for _, b in boxes do
			if b.Box then
				b.Box.BackgroundTransparency = 1
			end
			if b.Glyph then
				b.Glyph.TextTransparency = 1
			end
		end
		scrim.BackgroundTransparency = 1
		ring.Visible = false
		ringStroke.Transparency = 1
		glowStroke.Transparency = 1
		for _, ch in chips do
			ch.Holder.BackgroundTransparency = 1
			ch.Stroke.Transparency = 1
			if ch.Pic then
				ch.Pic.ImageTransparency = 1
			end
			if ch.Label then
				ch.Label.TextTransparency = 1
			end
		end
		cache = {}
	end
	local function clearTransient()
		table.clear(timers)
		for _, d in dets do
			d.Inst:Destroy()
		end
		table.clear(dets)
		det = nil
		detPending = false
		for _, sp in splats do
			sp.Inst:Destroy()
		end
		table.clear(splats)
	end

	-- ------------------------------------------------------------------ the opened card (M7, D8)
	local function removeDetail(d: any)
		local i = table.find(dets, d)
		if i ~= nil then
			table.remove(dets, i)
		end
		d.Inst:Destroy()
	end
	local function openDetail(c: any)
		local g = G()
		local t = now()
		local inst = Instance.new("Frame")
		inst.Name = "OpenedCard"
		inst.BackgroundTransparency = 1
		inst.BorderSizePixel = 0
		inst.AnchorPoint = Vector2.new(0, 0)
		inst.Active = true -- a click on it doesn't reach the dark space behind
		inst.ZIndex = 2
		local src = template:FindFirstChild("Inner") :: any
		local function part(name: string, newName: string?): any
			local p = (src :: any)[name]:Clone()
			if newName ~= nil then
				p.Name = newName
			end
			for _, ch in p:GetChildren() do
				if ch:IsA("UIScale") then
					ch:Destroy()
				end
			end
			p.Parent = inst
			return p
		end
		local art = part("Art")
		art.Image = c.Art.Image
		art.AnchorPoint = Vector2.new(0, 0)
		art.Position = UDim2.fromScale(0, 0)
		art.Size = UDim2.fromScale(1, CARD.ArtH / CARD.H)
		art.ImageTransparency = rest.Art
		local panel = part("Panel")
		panel.ScaleType = Enum.ScaleType.Slice
		panel.SliceCenter = Layout.Panel.SliceCenter
		panel.ImageTransparency = rest.Panel
		local name = part("UpdateName")
		name.Text = c.Name.Text
		name.TextTransparency = rest.Name
		local full = part("Description", "Full")
		full.Text = tostring(c.Entry.Description or "") -- the whole text (the card's own may end in "…")
		full.TextTruncate = Enum.TextTruncate.None
		full.TextTransparency = 1
		local date = part("Description", "Date")
		local entry = c.Entry
		date.Text = "Update " .. tostring(entry.Update) .. DATE_SEP .. tostring(entry.DateText or entry.Date or "")
		date.TextTruncate = Enum.TextTruncate.AtEnd
		date.TextWrapped = false
		date.TextTransparency = 1
		local tag = part("Tag")
		tag.Text = c.Tag.Text
		tag.TextTransparency = rest.Tag
		inst.Parent = detailLayer
		local d = {
			Card = c,
			Inst = inst,
			Art = art,
			Panel = panel,
			Name = name,
			Full = full,
			Date = date,
			Tag = tag,
			U = Val.new(0),
			Pv = Val.new(0),
			Fa = Val.new(0),
			From = { X = c.X, Y = c.Y, K = g.K },
		}
		fitDetail(d)
		c.Hide:set(0)
		c.Hov:set(0)
		d.U:spec(t, 1, T.Detail.Grow)
		d.Pv:spec(t, 1, T.Detail.Panel)
		d.Fa:spec(t, 1, T.Detail.Text)
		for _, o in cards do
			if o ~= c then
				o.DimA:spec(t, T.Detail.Dim.To, T.Detail.Dim)
			end
		end
		pagerA:spec(t, 0, T.Detail.PagerOut)
		if R.A:goal() > 0 then
			R.A:spec(t, 0, T.Detail.RingOut)
		end
		det = d
		table.insert(dets, d)
		-- I2: its white splat lands behind the panel's left end as the card arrives (1.45 x the panel's height)
		after(t + T.Detail.Ink, function()
			if det ~= d or closing then
				return
			end
			local g2 = G()
			local h = CARD.PanelH * d.To.K
			local x = d.To.X + d.PX * d.To.K
			local y = d.To.Y + d.PT * d.To.K
			splat(detailLayer, x + T.Ink.Left.In * h, y + h / 2, T.Ink.Left.Size * h, g2.DW, g2.DH, 0, 1)
		end)
	end

	function self:OpenCard(slot: number): boolean
		if det ~= nil or detPending or closing or not self.Shown or not on("DetailCard") then
			return false
		end
		local c = onPage(page())[slot + 1]
		if c == nil then
			return false
		end
		local t = now()
		c.Ps:spec(t, T.Detail.PressDown.To, T.Detail.PressDown):spec(t, 1, T.Detail.PressUp)
		detPending = true
		after(t + T.Detail.Start, function()
			detPending = false
			if closing or not self.Shown or det ~= nil then
				return
			end
			openDetail(c)
		end)
		return true
	end

	function self:CloseCard(): boolean
		local d = det
		if d == nil then
			return false
		end
		det = nil
		local t = now()
		d.Fa:spec(t, 0, T.Detail.TextOut)
		d.Pv:spec(t, 0, T.Detail.PanelIn)
		d.U:spec(t, 0, T.Detail.Shrink)
		for _, o in cards do
			if o ~= d.Card then
				o.DimA:spec(t, 1, T.Detail.Undim)
			end
		end
		if not closing then
			pagerA:spec(t, 1, T.Detail.PagerIn)
		end
		after(t + T.Detail.Done, function()
			d.Card.Hide:set(1)
			removeDetail(d)
			if focused ~= nil and not closing and self.Shown then
				self:Focus(focused)
			end
		end)
		return true
	end

	function self:IsCardOpen(): boolean
		return det ~= nil or detPending
	end

	-- ------------------------------------------------------------------ the pad's ring (M9)
	function self:Focus(slot: number?, ride: boolean?)
		local t = now()
		focused = slot
		if slot == nil then
			R.A:spec(t, 0, T.Focus.Show)
			hover(nil)
			return
		end
		local list = onPage(page())
		local c = list[math.clamp(slot, 0, math.max(#list - 1, 0)) + 1]
		if c == nil then
			return
		end
		local g = G()
		local k = g.K
		local x = Layout.slotX(g, c.Slot, c.Count)
		local pad = T.Focus.Pad * k
		local gw = CARD.W * k * (1 + T.Card.Grow)
		local gh = (CARD.H - RING_TOP) * k * (1 + T.Card.Grow)
		local tx = x + (CARD.W * k - gw) / 2 - pad
		local ty = g.CardY + RING_TOP * k + ((CARD.H - RING_TOP) * k - gh) / 2 - pad - 0.02 * CARD.H * k
		local w, h = gw + 2 * pad, gh + 2 * pad
		if R.A:goal() < 0.5 then
			R.X:set(tx)
			R.Y:set(ty)
			R.W:set(w)
			R.H:set(h)
			if det == nil and not detPending then
				R.A:spec(t, 1, T.Focus.Show)
			end
		else
			local spec = if ride then T.Focus.Ride else T.Focus.Glide
			R.X:spec(t, tx, spec)
			R.Y:spec(t, ty, spec)
			R.W:spec(t, w, spec)
			R.H:spec(t, h, spec)
		end
		if det == nil and not detPending then
			hover(c)
		end
	end

	-- ------------------------------------------------------------------ paging (M3 / M4 / M5)
	function self:Turn(dir: number, via: string?): boolean
		local how = via or "key"
		if det ~= nil or detPending or closing or not self.Shown then
			return false
		end
		local t = now()
		local b = if dir > 0 then nextB else prevB
		if how == "click" then
			press(b, t)
			pagerSplat(b, dir)
		end
		light(b, t, if how == "click" then T.Lit.HoldClick else T.Lit.HoldKey)
		if nPages < 2 then
			return false
		end
		local target = math.round(pos:goal()) + dir
		if not wrapOn() and (target < 0 or target > nPages - 1) then
			drag:spec(t, -T.Bounce.Out.To * dir, T.Bounce.Out):spec(t, 0, T.Bounce.Back)
			return false
		end
		pos:spec(t, target, T.Turn)
		local p = target % nPages
		setCount(p + 1, nPages, dir)
		shineNew(p, T.Turn.Shine)
		if focused ~= nil then
			self:Focus(focused, true)
		elseif hovered ~= nil then
			hover(nil)
		end
		return true
	end
	function self:CycleTab(dir: number)
		self:Turn(if dir >= 0 then 1 else -1, "key")
	end
	function self:Wheel(dir: number): boolean
		if det ~= nil or detPending or closing or not self.Shown then
			return false
		end
		local t = now()
		if not Motion.wheelOk(lastWheel, t) then
			return false
		end
		lastWheel = t
		return self:Turn(if dir >= 0 then 1 else -1, "wheel")
	end
	-- M5: the strip follows the finger 1 : 1 (px > 0: the finger moved left, towards the next page)
	function self:DragTo(px: number)
		if det ~= nil or detPending or closing or not self.Shown or geo == nil then
			return
		end
		if not dragging then
			dragging = true
			hover(nil)
		end
		local g = G()
		local raw = if unitPx > 0 then px / unitPx / g.Pitch else 0
		if not wrapOn() or nPages < 2 then
			-- no page there: the strip only gives a little (rubber band)
			local p0 = math.round(pos:goal())
			local lo, hi = -p0, (nPages - 1) - p0
			if raw < lo then
				raw = lo + (raw - lo) * 0.35
			elseif raw > hi then
				raw = hi + (raw - hi) * 0.35
			end
		end
		drag:set(raw)
	end
	function self:Release(velocityPx: number?)
		if not dragging then
			return
		end
		dragging = false
		local t = now()
		dragEndAt = t
		local d = drag:step(t)
		local cur = pos:step(t)
		local from = cur + d
		pos:set(from)
		drag:set(0)
		local base = math.round(from - d)
		local g = G()
		local v = if velocityPx ~= nil and unitPx > 0 then velocityPx / unitPx / g.Pitch else 0
		local flick = math.abs(v) >= T.Swipe.Flick and (v > 0) == (d > 0) and d ~= 0
		local target = Motion.swipeTarget(base, d, flick, nPages, wrapOn())
		pos:to(t, target, if target == base then T.Swipe.Back else T.Swipe.Time, T.Swipe.Style, T.Swipe.Dir)
		if target ~= base then
			local p = target % nPages
			setCount(p + 1, nPages, if d > 0 then 1 else -1)
			shineNew(p, T.Swipe.Shine)
			if focused ~= nil then
				self:Focus(focused, true)
			end
		end
	end
	function self:IsDragging(): boolean
		return dragging
	end

	function self:PadMove(dir: number)
		if det ~= nil or detPending or closing or not self.Shown then
			return
		end
		if focused == nil then
			self:Focus(0)
			return
		end
		local p = page()
		local m = #onPage(p)
		local j = (focused :: number) + dir
		if j >= m then
			if nPages < 2 then
				self:Focus(0)
				return
			end
			focused = 0
			if not self:Turn(1, "pad") then
				self:Focus(m - 1)
			end
		elseif j < 0 then
			if nPages < 2 then
				self:Focus(m - 1)
				return
			end
			local np = (p - 1) % nPages
			focused = #onPage(np) - 1
			if not self:Turn(-1, "pad") then
				self:Focus(0)
			end
		else
			self:Focus(j)
		end
	end
	function self:PadA()
		if det == nil and not detPending and focused ~= nil then
			self:OpenCard(focused :: number)
		end
	end
	function self:HandleBack(): boolean
		if det ~= nil then
			self:CloseCard()
			return true
		end
		return detPending
	end

	-- ------------------------------------------------------------------ clicks
	local function tapGuard(): boolean
		return dragging or now() - dragEndAt < 0.15
	end
	cardActivated = function(c: any)
		if closing or not self.Shown or tapGuard() or detPending then
			return
		end
		if det ~= nil then
			self:CloseCard() -- a click outside the open card closes it
			return
		end
		if c.Page ~= page() then
			return
		end
		self:OpenCard(c.Slot)
	end
	onActivate(dismiss, DISMISS_FX, function()
		if closing or not self.Shown or tapGuard() or detPending then
			return
		end
		if det ~= nil then
			self:CloseCard()
		else
			ctx.Close()
		end
	end)
	onActivate(prevBtn, BOX_FX, function()
		if not tapGuard() then
			self:Turn(-1, "click")
		end
	end)
	onActivate(nextBtn, BOX_FX, function()
		if not tapGuard() then
			self:Turn(1, "click")
		end
	end)
	onActivate(closeBtn, BOX_FX, function()
		if closing or not self.Shown or tapGuard() then
			return
		end
		local t = now()
		press(closeB, t)
		if closeB.Hv:goal() < 0.5 then
			light(closeB, t, T.Lit.HoldClick)
		end
		local cx, cy, f = closeCentre()
		local g = G()
		splat(board, cx + closeDx.X, cy, T.Ink.Box * f, g.DW, g.DH, T.Ink.CloseTurn, math.max(closeBtn.ZIndex - 1, 0))
		if det ~= nil then
			self:CloseCard()
		elseif not detPending then
			ctx.Close()
		end
	end)
	for _, b in boxes do
		connect(b.Btn.MouseEnter, function()
			if not isTouch() then
				b.Hv:spec(now(), 1, T.Hover.On)
			end
		end)
		connect(b.Btn.MouseLeave, function()
			b.Hv:spec(now(), 0, T.Hover.Off)
		end)
		-- M13: on touch the press starts on touch-down
		connect(b.Btn.InputBegan, function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				local t = now()
				press(b, t)
				if input.UserInputType == Enum.UserInputType.Touch then
					b.Lit:spec(t, 1, T.Lit.Up)
				end
			end
		end)
	end

	-- ------------------------------------------------------------------ rendering (every frame while stepped)
	local function fadeCard(c: any, a: number, taga: number)
		putN(c.Art, "ImageTransparency", 1 - (1 - rest.Art) * a)
		putN(c.Panel, "ImageTransparency", 1 - (1 - rest.Panel) * a)
		putN(c.Name, "TextTransparency", 1 - (1 - rest.Name) * a)
		putN(c.Desc, "TextTransparency", 1 - (1 - rest.Desc) * a)
		putN(c.Tag, "TextTransparency", 1 - (1 - rest.Tag) * a * taga)
	end
	local function renderBox(b: any, t: number, groupA: number)
		local L = math.max(b.Hv:step(t), b.Lit:step(t))
		local pop = b.Pop:step(t)
		local ps = b.Ps:step(t)
		local A = (T.Hover.Rest + (1 - T.Hover.Rest) * L) * pop * groupA
		local visible = A > 0.003
		put(b.Btn, "Visible", visible)
		if not visible then
			return
		end
		local sc = (1 + T.Hover.Grow * L) * (0.4 + 0.6 * pop) * ps
		if b.Box then
			putN(b.Box, "BackgroundTransparency", 1 - A)
			putN(b.BoxScale, "Scale", sc)
		end
		if b.Glyph then
			putN(b.Glyph, "TextTransparency", 1 - A)
			local h = b.GlyphHome
			put(b.Glyph, "Size", UDim2.new(h.X.Scale * sc, h.X.Offset * sc, h.Y.Scale * sc, h.Y.Offset * sc))
		end
	end
	local function renderChip(ch: any, a: number)
		if not ch.Holder.Visible then
			return
		end
		ch.Holder.BackgroundTransparency = 1 - 0.92 * a
		ch.Stroke.Transparency = 1 - 0.85 * a
		if ch.Pic then
			ch.Pic.ImageTransparency = 1 - a
		end
		if ch.Label then
			ch.Label.TextTransparency = 1 - a
		end
	end
	local function renderDetail(d: any, t: number)
		local g = G()
		local e = d.U:step(t)
		local q = d.Pv:step(t)
		local fa = d.Fa:step(t)
		local x = d.From.X + (d.To.X - d.From.X) * e
		local y = d.From.Y + (d.To.Y - d.From.Y) * e
		local kk = d.From.K + (d.To.K - d.From.K) * e
		local inst = d.Inst
		inst.Position = UDim2.fromScale(x / g.DW, y / g.DH)
		inst.Size = UDim2.fromScale(CARD.W * kk / g.DW, CARD.H * kk / g.DH)
		local px = kk * unitPx -- screen px per card px now
		-- the panel opens (9-slice: its torn edges and the notch keep their size)
		local ph = CARD.PanelH + (d.PH - CARD.PanelH) * q
		local pt = CARD.PanelY + (d.PT - CARD.PanelY) * q
		local p0 = d.PX * q
		local pww = CARD.W + (d.PW - CARD.W) * q
		local m = Layout.Panel.Margin
		rect(d.Panel, p0 - m, pt - m, pww + 2 * m, ph + 2 * m, CARD.W, CARD.H)
		d.Panel.SliceScale = math.max(px / Layout.Panel.ImageScale, 0.01)
		-- the text
		d.Name.TextSize = math.max(1, round(d.NameFs * px))
		rect(d.Name, p0 + CARD.Head.X, pt + CARD.Head.Y, d.HeadW, d.NameLines * d.NameLh + 2, CARD.W, CARD.H)
		d.Full.TextSize = math.max(1, round(d.FullFs * px))
		rect(d.Full, p0 + CARD.Body.X, pt + d.Top0, d.FullW, d.FullH + 2, CARD.W, CARD.H)
		d.Full.TextTransparency = 1 - (1 - rest.Desc) * fa
		d.Date.TextSize = math.max(1, round(d.DateFs * px))
		rect(d.Date, p0 + CARD.Body.X, pt + d.Top0 + d.FullH + 12, d.FullW, d.DateH + 2, CARD.W, CARD.H)
		d.Date.TextTransparency = 1 - 0.6 * fa
		tagRect(d.Tag, p0 + pww - (CARD.W - CARD.Tag.Cx), pt + (CARD.Tag.Bottom - CARD.PanelY), Layout.tagLength(d.Tag.Text), CARD.W, CARD.H)
	end
	local function render(t: number)
		local g = geo
		if g == nil then
			return
		end
		local ps = pos:step(t) + drag:step(t)
		local wrap = wrapOn()
		local w, h = CARD.W * g.K, CARD.H * g.K
		for _, c in cards do
			local r = Motion.relPage(c.Page, ps, nPages, wrap)
			local x = Layout.slotX(g, c.Slot, c.Count) + r * g.Pitch
			local y = g.CardY + c.Dy:step(t) * g.K
			c.X, c.Y = x, y
			local a = c.A:step(t) * Motion.edge(x + w / 2, g.C0, g.CN, g.ZW) * c.DimA:step(t) * c.Hide:step(t)
			local hov, cps, arts, taga = c.Hov:step(t), c.Ps:step(t), c.ArtS:step(t), c.TagA:step(t)
			if a < 0.003 then
				if c.Visible then
					c.Inst.Visible = false
					c.Visible = false
					c.Shine.Visible = false
				end
				continue
			end
			if not c.Visible then
				c.Inst.Visible = true
				c.Visible = true
			end
			put(c.Inst, "Position", UDim2.fromScale((x + 0.5 * w) / g.DW, (y + 0.55 * h) / g.DH))
			putN(c.Scale, "Scale", (1 + T.Card.Grow * hov) * cps)
			putN(c.ArtPop, "Scale", arts)
			put(c.Art, "Position", UDim2.fromScale(0.5, (CARD.ArtH - T.Card.Lift * hov) / CARD.H))
			fadeCard(c, a, taga)
			local since = t - c.ShineAt
			local shining = since >= 0 and since < T.Shine.Pass
			CardShine.step(c.Shine, since, shining)
			if shining then
				putN(c.Shine, "BackgroundTransparency", 1 - T.Shine.Strength * a)
			end
		end
		-- the title, the pager, the ✕, the black, the board
		local ta = titleA:step(t)
		putN(titleText, "TextTransparency", 1 - (1 - rest.TitleText) * ta)
		if titleShadow then
			putN(titleShadow, "TextTransparency", 1 - (1 - rest.TitleShadow) * ta)
		end
		put(title, "Position", titleHome + UDim2.fromScale(0, titleDy:step(t) / g.DH))
		local pa = pagerA:step(t)
		put(pager, "Position", pagerHome + UDim2.fromScale(0, pagerDy:step(t) / g.DH))
		local rv = rollV:step(t)
		local rise = T.Roll.Rise / PAGER_H
		putN(pill, "ImageTransparency", 1 - rest.Pill * pa)
		putN(labA, "TextTransparency", 1 - rest.Count * pa * (1 - rv))
		putN(labB, "TextTransparency", 1 - rest.Count * pa * rv)
		put(labA, "Position", labHome + UDim2.fromScale(0, -rv * rise * rollDir))
		put(labB, "Position", labHome + UDim2.fromScale(0, (1 - rv) * rise * rollDir))
		putN(countBump, "Scale", pillS:step(t))
		renderBox(prevB, t, pa)
		renderBox(nextB, t, pa)
		local ca = closeA:step(t)
		put(closeBtn, "Position", closeHome + UDim2.fromScale(closeDx:step(t) / g.DW, 0))
		renderBox(closeB, t, ca)
		putN(scrim, "BackgroundTransparency", 1 - rest.Scrim * scrimA:step(t))
		putN(boardZoom, "Scale", zoom:step(t))
		-- the ring
		local ra = R.A:step(t)
		local rx, ry, rw, rh = R.X:step(t), R.Y:step(t), R.W:step(t), R.H:step(t)
		put(ring, "Visible", ra > 0.003)
		if ra > 0.003 then
			put(ring, "Position", UDim2.fromScale(rx / g.DW, ry / g.DH))
			put(ring, "Size", UDim2.fromScale(rw / g.DW, rh / g.DH))
			putN(ringStroke, "Transparency", 1 - ra)
			putN(glowStroke, "Transparency", 1 - 0.45 * ra)
		end
		for _, ch in chips do
			renderChip(ch, if ch.Group == "Pager" then pa elseif ch.Group == "Close" then ca else ra)
		end
		-- the opened card(s) and the ink
		for _, d in dets do
			renderDetail(d, t)
		end
		for i = #splats, 1, -1 do
			local sp = splats[i]
			sp.Inst.ImageTransparency = 1 - sp.A:step(t)
			sp.Scale.Scale = sp.S:step(t)
			if t >= sp.Ends then
				sp.Inst:Destroy()
				table.remove(splats, i)
			end
		end
	end

	-- ------------------------------------------------------------------ the screen's moments
	function self:Prepare(lastSeen: number)
		if geo == nil then
			applyLayout()
		end
		clearTransient()
		pos:set(0) -- D20: page 1 every time
		drag:set(0)
		dragging = false
		lastWheel = -1e9
		closing = false
		focused = nil
		hovered = nil
		setCountNow(1, nPages)
		arrowsShow(nPages > 1, false)
		pillS:set(1)
		for _, c in cards do
			c.A:set(if c.Page == 0 then 0 else 1)
			c.Dy:set(0)
			c.Hov:set(0)
			c.Ps:set(1)
			c.ArtS:set(1)
			c.TagA:set(1)
			c.DimA:set(1)
			c.Hide:set(1)
			c.ShineAt = -1e9
			c.IsNew = (tonumber(c.Entry.Update) or 0) > (tonumber(lastSeen) or 0)
		end
		titleA:set(0)
		titleDy:set(0)
		pagerA:set(0)
		pagerDy:set(0)
		closeA:set(0)
		closeDx:set(0)
		scrimA:set(0)
		zoom:set(1)
		for _, b in boxes do
			b.Hv:set(0)
			b.Lit:set(0)
			b.Ps:set(1)
			b.PressedAt = -1e9
		end
		R.A:set(0)
		hideAll()
	end

	function self:SetShown(shown: boolean)
		self.Shown = shown
		if shown then
			applyLayout()
		else
			dragging = false
			if hovered ~= nil and not closing then
				hover(nil)
			end
		end
	end

	function self:Present(wiped: boolean)
		cache = {}
		if wiped then
			scrimA:set(1) -- under the wipe's ink the black is already there
		end
		render(now())
	end

	function self:PlayOpen(at: number?)
		if closing or geo == nil then
			return
		end
		local t = now()
		local d0 = math.max(0, (at or t) - t)
		local p = page()
		local O = T.Open
		local g = G()
		if scrimA:goal() < 1 then
			scrimA:spec(t, 1, T.Join.Scrim) -- (under a wipe it is there already; the join pop fades it itself)
		end
		titleA:set(0)
		titleDy:set(O.TitleRise.From)
		titleA:spec(t, 1, O.TitleFade, d0)
		titleDy:spec(t, 0, O.TitleRise, d0)
		for _, c in cards do
			if c.Page ~= p then
				c.A:set(1)
				c.Dy:set(0)
				c.ArtS:set(1)
				c.TagA:set(1)
			end
		end
		for _, c in onPage(p) do
			local slotDelay = d0 + O.CardFade.Stagger * c.Slot
			c.A:set(0)
			c.Dy:set(O.CardRise.From)
			c.A:spec(t, 1, O.CardFade, slotDelay)
			c.Dy:spec(t, 0, O.CardRise, slotDelay)
			local start = slotDelay + O.CardFade.Delay
			c.ArtS:set(O.ArtPop.From)
			c.ArtS:spec(t, 1, O.ArtPop, start)
			c.TagA:set(0)
			c.TagA:spec(t, 1, O.TagFade, start)
		end
		pagerA:set(0)
		pagerDy:set(O.PagerRise.From * g.Pager.F)
		pagerA:spec(t, 1, O.PagerFade, d0)
		pagerDy:spec(t, 0, O.PagerRise, d0)
		closeA:set(0)
		closeDx:set(O.CloseSlide.From * g.Close.F)
		closeA:spec(t, 1, O.CloseFade, d0)
		closeDx:spec(t, 0, O.CloseSlide, d0)
		shineNew(p, d0 + O.Shine)
		if isPad() then
			after(t + d0 + O.Focus, function()
				if self.Shown and not closing and det == nil and not detPending then
					self:Focus(focused or 0)
				end
			end)
		end
	end

	function self:PlayJoin()
		local t = now()
		scrimA:set(0)
		scrimA:spec(t, 1, T.Join.Scrim)
		self:PlayOpen(t + T.Join.Start)
	end

	function self:PlayClose(): (number, number, number)
		local t = now()
		if closing then
			return closeTimes.Fade, closeTimes.Lobby, closeTimes.Done
		end
		closing = true
		dragging = false
		local extra = 0
		if det ~= nil then
			self:CloseCard()
			extra = T.Detail.ThenClose
		end
		detPending = false
		local C = T.Close
		local list = onPage(page())
		local n = #list
		for i = n, 1, -1 do
			local c = list[i]
			local delay = extra + C.Card.Stagger * (n - i)
			c.A:spec(t, 0, C.Card, delay)
			c.Dy:spec(t, C.Card.Drop, C.Card, delay)
		end
		local d = extra + C.Card.Stagger * n + C.After
		titleA:spec(t, 0, C.Fade, d)
		pagerA:spec(t, 0, C.Fade, d)
		closeA:spec(t, 0, C.Fade, d)
		zoom:spec(t, C.Zoom.To, C.Zoom, d)
		scrimA:spec(t, 0, C.Scrim, d)
		R.A:spec(t, 0, C.Ring)
		focused = nil
		for _, sp in splats do
			sp.A:spec(t, 0, T.Ink.Fade) -- I5
		end
		closeTimes = { Fade = t + d, Lobby = t + d + C.Lobby, Done = t + d + C.Done }
		return closeTimes.Fade, closeTimes.Lobby, closeTimes.Done
	end

	function self:IsClosing(): boolean
		return closing
	end

	function self:Rest(shown: boolean)
		clearTransient()
		closing = false
		dragging = false
		focused = nil
		hovered = nil
		local a = if shown then 1 else 0
		local p = page()
		pos:set(math.round(pos:goal()))
		drag:set(0)
		for _, c in cards do
			c.A:set(if shown or c.Page ~= p then 1 else 0)
			c.Dy:set(0)
			c.Hov:set(0)
			c.Ps:set(1)
			c.ArtS:set(1)
			c.TagA:set(1)
			c.DimA:set(1)
			c.Hide:set(1)
			c.ShineAt = -1e9
		end
		titleA:set(a)
		titleDy:set(0)
		pagerA:set(a)
		pagerDy:set(0)
		closeA:set(a)
		closeDx:set(0)
		scrimA:set(a)
		zoom:set(1)
		rollV:set(0)
		labA.Text = shownCount
		for _, b in boxes do
			b.Hv:set(0)
			b.Lit:set(0)
			b.Ps:set(1)
		end
		R.A:set(0)
		if shown then
			cache = {}
			render(now())
		else
			for _, c in cards do
				c.A:set(if c.Page == p then 0 else 1)
			end
			hideAll()
		end
	end

	function self:Step(t: number)
		local view = viewSize()
		if geo == nil or view ~= laidView or currentDevice() ~= laidDevice or tenFoot() ~= laidTen then
			if not applyLayout() then
				return
			end
		end
		-- the board's real size settles a frame after a change: the text follows it
		local u = currentUnitPx()
		if u > 0 and math.abs(u - unitPx) > 0.01 * math.max(unitPx, 0.01) then
			unitPx = u
			refit()
		end
		runTimers(t)
		render(t)
	end

	function self:Inspect(): { [string]: any }
		local p = page()
		local names, tags, newOnes, onThis = {}, {}, {}, {}
		for _, c in cards do
			table.insert(names, c.Entry.Name)
			table.insert(tags, c.Tag.Text)
			if c.IsNew then
				table.insert(newOnes, c.Index)
			end
			if c.Page == p then
				table.insert(onThis, { Name = c.Entry.Name, Slot = c.Slot, X = c.X, Visible = c.Visible })
			end
		end
		local d = det
		return {
			Version = UpdateListScreen.Version,
			Shown = self.Shown,
			Closing = closing,
			Layout = if geo ~= nil then G().Kind else nil,
			Per = if geo ~= nil then G().Per else nil,
			Cards = #cards,
			Pages = nPages,
			Page = p + 1,
			Count = shownCount,
			Target = pos:goal(),
			Pos = pos.X,
			Drag = drag.X,
			Arrows = prevB.Pop:goal() > 0.5,
			PageCards = onThis,
			Names = names,
			Tags = tags,
			New = newOnes,
			Detail = if d ~= nil
				then { Name = d.Card.Entry.Name, Slot = d.Card.Slot, PanelH = d.PH, Full = d.Full.Text, Date = d.Date.Text, To = d.To }
				else nil,
			DetailPending = detPending,
			Focus = focused,
			Ring = R.A:goal() > 0.5,
			Hovered = if hovered ~= nil then hovered.Index else nil,
			Wrap = wrapOn(),
			Dragging = dragging,
			UnitPx = unitPx,
			Splats = #splats,
			Device = currentDevice(),
		}
	end

	function self:Destroy()
		for _, c in connections do
			pcall(function()
				c:Disconnect()
			end)
		end
		table.clear(connections)
		clearTransient()
		destroyCards()
		for _, inst in created do
			inst:Destroy()
		end
		table.clear(created)
		template:Destroy()
		cardsFrame.Visible = true
		countText.Visible = true
		if ar ~= nil then
			ar.Parent = board
		end
		board.Size = homes.Board
		title.Position, title.Size = homes.Title.Position, homes.Title.Size
		pager.Position, pager.Size = homes.Pager.Position, homes.Pager.Size
		closeBtn.Position, closeBtn.Size = homes.Close.Position, homes.Close.Size
	end

	applyLayout() -- ready before the first open (a gui with no size yet is laid out by Step)
	return self
end

return UpdateListScreen
