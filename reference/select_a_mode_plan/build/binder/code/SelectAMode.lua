--!strict
--[[
	GamemodesController.SelectAMode - the binder of the user's Figma SELECT A MODE frame (Splatoon UI > NewInkShot 2214:918 >
	"Teleporting" 2242:3129): the title and underline, the Capture the Flag / Team Deathmatch / Free For All cards (your
	regular plate at rest, your tilted Selected plate on hover / pad focus), your red X, your party column and your square
	overlay over the blurred lobby (Select A Mode build, 2026-11-17; plan reference/select_a_mode_plan/PLAN.md, every *
	pick; record build/binder/CHANGES.md). A fork of GamemodesSelector (the live picker until 11-17, kept as the rollback):
	the same API and the same search, party, pad and close behaviour on this frame's parts; motion = SelectModeMotion
	(GamemodesMotion's engine), device maths = SelectModeLayout. GamemodesController's dispatcher binds it for gui
	Version = "SelectAMode".

	  SelectAMode.bind(gui, actions) -> Binder     actions = { Queue(card, queueId), Cancel(), Join(card), Soon(button),
	                                               Back() } (GamemodesController's)
	  binder.Design = "SelectAMode"   binder.StayOpen = true (a click searches ON the card, the screen stays up)
	  The controller's calls, the specs' / previews' calls (SetDevice, Hover, Focus, Press incl. "CloseX" and "Backdrop",
	  SetParty, Refit, Inspect) and the switches are GamemodesSelector's; here Backdrop "Squares" (the lobby blurred + your
	  square overlay sweeping in, E2 / E3), CloseX "All" (D7: on every device and in the pad graph), ClickSplat false (D8:
	  no ink), the picture's settle (E10) and your party column (D12: PartyRow's heads re-placed above you).
	The user's rules kept: no ink (11-17); hover / focus = the Selected plate, never a recolour; not-usable = hidden, never
	grey ("+" at 4 / 4); nothing moves at rest (the SEARCHING clock only); Reduce Motion is ignored.
	Owner: Select A Mode build, 2026-11-17.
]]

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Selector: any = (script.Parent :: any).GamemodesSelector -- the live selector's helpers, shared as they are
local Kit = require(Selector.SelectorKit) :: any
local Fly = require(Selector.SelectorFly) :: any
local Motion = require((script.Parent :: any).SelectModeMotion) :: any
local Layout = require((script.Parent :: any).SelectModeLayout) :: any

local Controllers: Instance = (script.Parent :: Instance).Parent :: Instance
local UiFolder: Instance? = if Controllers.Parent ~= nil then (Controllers.Parent :: Instance):FindFirstChild("UI") else nil

local SelectAMode = {}
SelectAMode.Design = "SelectAMode"

local T = Motion.T
local CARD_ORDER: { string } = Layout.CARD_ORDER
local DEFAULT_CARD = "TeamDeathmatchCard" -- G7: no search, nothing queued yet
local SEARCHING: { [string]: boolean } = { Requesting = true, Searching = true, AddingBots = true, Starting = true }
local FOUND: { [string]: boolean } = { Found = true, Teleporting = true }
local SPLATS = { -- InkSplat.Art.Splats (the game's five white splats), read again from InkSplat when it loads
	"rbxassetid://100490368720940", "rbxassetid://99892032649095", "rbxassetid://89322531316842",
	"rbxassetid://109015510302567", "rbxassetid://86700261523352",
}
local SPLAT_LAYERS = { "SplatYellow", "SplatPurple", "Splat1", "Splat2", "Splat3", "Splat4" }
local PLAYER_LAYERS = { "Player1", "Player2", "Player3", "Player4" }
local DEDUPE = 0.6 -- s: a second press of the same card / square this soon is the same press (a held or double click)
local SWITCH_DEFAULTS: { [string]: any } = { Backdrop = "Squares", HoverStyle = "Outline", OpenShine = true, ClickSplat = false,
	FlyIn = true, SearchChip = true, CloseX = "All", Copy = "Fixed", Matchmaking = true }
local POINTERS: { [Enum.UserInputType]: boolean } = {
	[Enum.UserInputType.MouseButton1] = true, [Enum.UserInputType.MouseButton2] = true, [Enum.UserInputType.MouseMovement] = true,
	[Enum.UserInputType.MouseWheel] = true, [Enum.UserInputType.Touch] = true,
}

local function attr(gui: Instance, name: string, default: any): any
	local v = gui:GetAttribute(name)
	if v == nil then
		return default
	end
	return v
end

-- env (specs; the controller passes none): { Party = () -> { Members, IsLeader, InParty, LeaderUserId }?,
-- UserId = () -> number?, Soon = () -> { show(button, opts) }?, OpenParty = () -> boolean? } replace PartyController,
-- LocalPlayer, Client.UI.SoonBubble and PartyController:Open()
function SelectAMode.bind(gui: ScreenGui, actions: any, env: { [string]: any }?): any
	local E: { [string]: any } = env or {}
	local find = Kit.find
	local screen: any = gui:FindFirstChild("Screen")
	local board: any = find(screen, "Board")
	local content: any = find(board, "Content")
	local cardsFrame: any = find(content, "Cards")
	if screen == nil or board == nil or content == nil or cardsFrame == nil then
		error("SelectAMode: the gui has no Screen.Board.Content.Cards", 2)
	end
	for _, name in CARD_ORDER do
		local c = cardsFrame:FindFirstChild(name)
		if c == nil or not c:IsA("GuiButton") then
			error("SelectAMode: no card " .. name, 2)
		end
	end

	local UiFx = Kit.load(if UiFolder ~= nil then UiFolder:FindFirstChild("UiFx") else nil)
	local Transitions = Kit.load(Kit.find(Controllers, "UiScreens.Transitions"))
	local InkSplat = Kit.load(if UiFolder ~= nil then UiFolder:FindFirstChild("InkSplat") else nil)
	if InkSplat ~= nil and type(InkSplat.Art) == "table" and type(InkSplat.Art.Splats) == "table" and #InkSplat.Art.Splats >= 5 then
		SPLATS = InkSplat.Art.Splats
	end

	local running = RunService:IsRunning() and Players.LocalPlayer ~= nil
	local clock = Motion.clock()
	local W = Kit.writer()
	local conns: { RBXScriptConnection } = {}
	local made: { Instance } = {}
	local blank = Kit.blank()
	table.insert(made, blank)

	local self: any = {
		Design = SelectAMode.Design,
		StayOpen = true,
		Phase = "Hidden", -- Hidden | Opening | Open | Closing
		Revealed = false,
		Device = "PC",
		Forced = nil,
		Fit = nil,
		State = nil,
		ServerNow = nil,
		Flags = {},
		Fed = false,
		Preferred = nil,
		SearchCard = nil,
		IsFound = false,
		StartedAt = nil,
		FoundAt = nil,
		HoverName = nil,
		FocusName = nil,
		Lit = nil,
		LastCard = DEFAULT_CARD,
		Entrances = 0,
		Closes = 0,
		Pressed = {},
		Queued = {},
		Bubbles = {},
		ResetPending = false,
		LastRefused = nil,
		LastPressedCard = nil,
		Members = nil,
	}
	local function log(list: { string }, text: string)
		table.insert(list, text)
		if #list > 20 then
			table.remove(list, 1)
		end
	end

	-- ============================================================ parts
	local backdrop = gui:FindFirstChild("Backdrop") :: GuiObject?
	local bdGradient = if backdrop ~= nil then backdrop:FindFirstChildOfClass("UIGradient") else nil
	local fill = find(backdrop, "Fill") :: GuiObject?
	local glow = find(fill, "Glow") :: GuiObject?
	local figma = find(backdrop, "FigmaBackdrop") :: GuiObject?
	local overlay = find(backdrop, "Squares") :: GuiObject? -- E3 your square overlay (Backdrop "Squares")
	local overlayFit = Kit.scaleOf(overlay, "Scale", true)
	local grid = find(overlay, "Grid") :: GuiObject?
	local gridFade = if grid ~= nil then grid:FindFirstChildOfClass("UIGradient") else nil
	local bdBase = if backdrop ~= nil then backdrop.BackgroundTransparency else 1
	local bdColor = if backdrop ~= nil then backdrop.BackgroundColor3 else Color3.new(0, 0, 0)
	local boardFit = Kit.scaleOf(board, "Fit", true)
	local contentScale = Kit.scaleOf(content, "Scale", true)
	local header = find(content, "Header")
	local clickInk = find(content, "ClickInk") :: GuiObject?
	local party = find(screen, "Party") :: GuiObject? -- your column (D12), in the safe area
	local closeX = gui:FindFirstChild("CloseX", true) :: GuiButton?
	local glowFader = Kit.fader(W, glow)
	local figmaFader = Kit.fader(W, figma)
	local gridFader = Kit.fader(W, grid)
	local splats = {}
	for j, name in { "SplatBL", "SplatBR" } do
		local inst = find(fill, name) :: GuiObject?
		if inst ~= nil then
			splats[j] = { Inst = inst, Scale = Kit.scaleOf(inst, "Scale", true), Fader = Kit.fader(W, inst), A = clock:val(1), S = clock:val(1) }
		end
	end

	local H: any = { Parts = {} }
	if header ~= nil then
		local label = header:FindFirstChild("Title") :: GuiObject?
		H.Label = label
		H.LabelRest = if label ~= nil then label.Position else nil
		H.LabelFader = Kit.fader(W, label)
		local under = header:FindFirstChild("Underline") :: GuiObject?
		H.Under = under
		H.UnderSize = if under ~= nil then under.Size else nil
		H.UnderFader = Kit.fader(W, under)
		H.LabelTexts = {}
		if label ~= nil then
			for _, d in label:GetDescendants() do
				if d:IsA("TextLabel") then
					table.insert(H.LabelTexts, { Inst = d, Size = d.TextSize })
				end
			end
			if label:IsA("TextLabel") then
				table.insert(H.LabelTexts, { Inst = label, Size = label.TextSize })
			end
		end
		H.Stars = {}
		for j, name in { "StarLeft", "StarRight" } do
			local star = header:FindFirstChild(name) :: GuiObject?
			if star ~= nil then
				H.Stars[j] = { Inst = star, Rest = star.Position, Rot = star.Rotation, Scale = Kit.scaleOf(star, "Scale", true),
					Fader = Kit.fader(W, star), Board = if j == 1 then Layout.HEADER.StarLeft else Layout.HEADER.StarRight }
			end
		end
		H.Lines = {}
		local hw = (header :: any).Size.X.Offset
		for j, name in { "LineLeft", "LineRight" } do
			local line = header:FindFirstChild(name) :: GuiObject?
			if line ~= nil then
				-- the line's left end in Header px (the template places by Scale, sizes by Offset)
				local w = line.Size.X.Offset
				local left = line.Position.X.Scale * hw + line.Position.X.Offset - line.AnchorPoint.X * w
				local range = if j == 1 then Layout.HEADER.LineLeft else Layout.HEADER.LineRight
				H.Lines[j] = { Inst = line, Rest = line.Position, Size = line.Size, W = w, Left = left, Def = { range[1], range[2] },
					Fader = Kit.fader(W, line), Inner = j == 1 }
			end
		end
	end
	local VH = { A = clock:val(1), LabelA = clock:val(1), LabelDy = clock:val(0), StarS = clock:val(1), StarR = clock:val(0), Lines = clock:val(1),
		UnderA = clock:val(1) }

	-- the cards
	local cards: { [string]: any } = {}
	local cardList: { any } = {}
	for _, name in CARD_ORDER do
		local inst = cardsFrame:FindFirstChild(name) :: GuiButton
		local spec = Layout.CARDS[name]
		local body = inst:FindFirstChild("Body") :: any
		local art = find(body, "Art")
		local text = inst:FindFirstChild("Text")
		local selected = inst:FindFirstChild("Selected") :: GuiObject?
		local title = find(text, "Title") :: GuiObject?
		local sub = find(text, "Subtitle") :: GuiObject?
		local ring = inst:FindFirstChild("SearchGlow") :: GuiObject?
		local shadow = inst:FindFirstChild("Shadow") :: GuiObject?
		local scale = Kit.scaleOf(inst, "Scale", true)
		local c: any = {
			Name = name, Inst = inst, Spec = spec, Order = spec.Order, Scale = scale,
			QueueId = (inst:GetAttribute("QueueId") :: any) or spec.QueueId,
			Ink = (inst:GetAttribute("InkColor") :: any) or spec.Ink,
			RestPos = inst.Position, W = if inst.Size.X.Offset > 0 then inst.Size.X.Offset else spec.W,
			Hgt = if inst.Size.Y.Offset > 0 then inst.Size.Y.Offset else spec.H,
			Body = if body ~= nil and body:IsA("CanvasGroup") then body else nil,
			BodyBase = if body ~= nil and body:IsA("CanvasGroup") then body.GroupTransparency else 0,
			Shadow = shadow, ShadowRest = if shadow ~= nil then shadow.Position else nil,
			ShadowFader = Kit.fader(W, shadow),
			Selected = selected, SelScale = Kit.scaleOf(selected, "Scale", true),
			SelFader = Kit.fader(W, selected, { Shown = if selected ~= nil and selected:IsA("ImageLabel") then { [selected] = { ImageTransparency = 0 } } else nil }),
			Title = title, TitleScale = Kit.scaleOf(title, "Scale", true), TitleFader = Kit.fader(W, title),
			Sub = sub, SubFader = Kit.fader(W, sub), SubTexts = {},
			Ring = ring, RingFader = Kit.fader(W, ring),
			Shine = find(body, "Art.Shine") :: GuiObject?,
			Pic = find(body, "Art.Picture") :: GuiObject?,
			Layers = {}, ArtSplats = {}, Players = {}, Chips = {},
		}
		if c.Shine ~= nil then
			c.ShineRest = c.Shine.Position
			c.ShineW = if c.Shine.Size.X.Offset > 0 then c.Shine.Size.X.Offset else 110
		end
		if sub ~= nil then
			for _, d in sub:GetDescendants() do
				if d:IsA("TextLabel") then
					table.insert(c.SubTexts, { Inst = d, Size = d.TextSize })
				end
			end
		end
		for _, layerName in { "Rays", "LongGun", "Pistol", "Pistol2" } do
			local layer = find(art, layerName) :: GuiObject?
			if layer ~= nil then
				c.Layers[layerName] = { Inst = layer, Rest = layer.Position, Rot = layer.Rotation }
			end
		end
		for _, layerName in SPLAT_LAYERS do
			local layer = find(art, layerName) :: GuiObject?
			if layer ~= nil then
				table.insert(c.ArtSplats, { Inst = layer, Scale = Kit.scaleOf(layer, "Scale", true), Rot = layer.Rotation,
					S = clock:val(1), R = clock:val(0) })
			end
		end
		for _, layerName in PLAYER_LAYERS do
			local layer = find(art, layerName) :: GuiObject?
			if layer ~= nil then
				table.insert(c.Players, { Inst = layer, Rest = layer.Position, Dy = clock:val(0) })
			end
		end
		for kind, chipName in { Arcade = "ArcadeChip", Searching = "SearchChip", Found = "FoundChip" } do
			local chip = find(text, chipName) :: GuiObject?
			if chip ~= nil then
				c.Chips[kind] = { Inst = chip, Rest = chip.Position, W = chip.Size.X.Offset, Anchor = chip.AnchorPoint,
					Scale = Kit.scaleOf(chip, "Scale", true), Fader = Kit.fader(W, chip),
					Clock = if kind == "Searching" then chip:FindFirstChild("Clock") else nil,
					A = clock:val(if kind == "Arcade" then 1 else 0), S = clock:val(if kind == "Arcade" then 1 else 0) }
			end
		end
		-- values (multiplied in render: scale = open x hover x press; alpha x body / Selected / text / chips / ring)
		c.A, c.Dy, c.Os, c.Hs, c.Ps = clock:val(1), clock:val(0), clock:val(1), clock:val(1), clock:val(1)
		c.SelA, c.SelS, c.BodyHide = clock:val(0), clock:val(T.Hover.SelectedFrom), clock:val(0)
		c.TitleA, c.TitleS, c.SubA, c.ChipOpen = clock:val(1), clock:val(1), clock:val(1), clock:val(1)
		c.RingA, c.Aside, c.ShineX = clock:val(0), clock:val(0), clock:val(-200)
		c.Rays, c.Gun, c.GunR, c.P1, c.P2, c.P1R, c.P2R = clock:val(0), clock:val(0), clock:val(0), clock:val(0), clock:val(0), clock:val(0), clock:val(0)
		c.Lift, c.Deep = clock:val(0), clock:val(0)
		c.PicScale = Kit.scaleOf(c.Pic, "Scale", true) -- E10 the picture's settle
		c.PicS = clock:val(1)
		c.Spin = 0
		c.Pistols = {}
		for key, pair in { Pistol = { c.P1, c.P1R }, Pistol2 = { c.P2, c.P2R } } do
			if c.Layers[key] ~= nil then
				table.insert(c.Pistols, { Layer = c.Layers[key], Y = pair[1], R = pair[2] })
			end
		end
		cards[name] = c
		table.insert(cardList, c)
	end
	table.sort(cardList, function(a: any, b: any): boolean
		return a.Order < b.Order
	end)

	-- the UIScales we drive come first (Roblox applies the first one); UiFx's defaults off (it keeps its sounds)
	for _, c in cardList do
		Kit.quiet(UiFx, c.Inst, blank)
		Kit.first(c.Inst, c.Scale)
		c.Inst.Selectable = true
	end
	if closeX ~= nil then
		Kit.quiet(UiFx, closeX, blank)
		closeX.Selectable = true -- D7: your X on every device, and in the pad graph (^ from the cards)
	end
	local closeScale = Kit.scaleOf(closeX, "Scale", true)
	Kit.first(closeX, closeScale)
	local CX = { A = clock:val(1), Dx = clock:val(0), S = clock:val(1), H = clock:val(1), Pop = clock:val(1), Shown = false,
		Rest = if closeX ~= nil then closeX.Position else nil }
	local BD = { A = clock:val(1), Glow = clock:val(1), Blur = clock:val(1), Sweep = clock:val(1) }
	local partyScale = Kit.scaleOf(party, "Scale", true)
	local partyDx = clock:val(0)
	local partyRest = if party ~= nil then party.Position else nil
	local squaresA = clock:val(1)

	-- ============================================================ switches
	local function switch(name: string): any
		return attr(gui, name, SWITCH_DEFAULTS[name])
	end
	-- (review #2) an Activated that a mouse or touch press made: that press already ran on InputBegan (touch-down / mouse
	-- down, the plan's press); only pads, keys and UiFx.Activate press through Activated
	local function pointerInput(): boolean
		return running and POINTERS[UserInputService:GetLastInputType()] == true
	end
	local blur: BlurEffect? = nil
	local function applySwitches()
		local mode = switch("Backdrop")
		if fill ~= nil then
			fill.Visible = mode == "Purple"
		end
		if overlay ~= nil then
			overlay.Visible = mode == "Squares"
		end
		if figma ~= nil then
			figma.Visible = mode == "Figma"
		end
		if bdGradient ~= nil then
			bdGradient.Enabled = mode == "Purple"
		end
		if backdrop ~= nil then
			-- (the UIGradient's colours multiply BackgroundColor3: white under the purple ramp; the template's #251A4B is
			-- the flat colour for "Figma")
			backdrop.BackgroundColor3 = if mode == "Dim" then Color3.new(0, 0, 0) elseif mode == "Purple" then Color3.new(1, 1, 1) else bdColor
		end
		if (mode == "Dim" or mode == "Squares") and running and blur == nil then
			local b = Instance.new("BlurEffect")
			b.Name = "GamemodesBlur"
			b.Size = 0
			Kit.mark(b)
			b.Parent = Lighting
			blur = b
			table.insert(made, b)
		end
		local copy = if switch("Copy") == "Figma" then "Figma" else "Fixed"
		for _, c in cardList do
			if c.Sub ~= nil then
				local words = c.Spec.Subtitle[copy]
				for _, t in c.SubTexts do
					t.Inst.Text = words
				end
			end
		end
	end

	-- ============================================================ layout (GamemodesLayout)
	local function uiScale(): number
		return Kit.uiScale(gui, Controllers)
	end
	local function detect(): string
		local force = self.Forced or gui:GetAttribute("ForceDevice")
		if force == "TV" then
			force = "Console"
		end
		local okTv, tenFoot = pcall(function(): boolean
			return GuiService:IsTenFootInterface()
		end)
		return Layout.detect({
			Touch = UserInputService.TouchEnabled,
			Keyboard = UserInputService.KeyboardEnabled,
			Gamepad = UserInputService.GamepadEnabled,
			TenFoot = okTv and tenFoot == true,
			Height = gui.AbsoluteSize.Y,
			Force = force,
		})
	end
	local squares: { any } = {}
	local relink: () -> ()
	local sizes = { Screen = screen.Size, Backdrop = if backdrop ~= nil then backdrop.Size else nil,
		Clips = if backdrop ~= nil then backdrop.ClipsDescendants else nil, Fill = if fill ~= nil then fill.Size else nil }
	local function refit()
		local size = gui.AbsoluteSize
		-- (Edit previews only: gui attribute PreviewSize draws the screen as a W x H device in the middle of the viewport)
		local preview = gui:GetAttribute("PreviewSize")
		local previewing = typeof(preview) == "Vector2" and preview.X > 0 and preview.Y > 0
		if previewing then
			size = preview
		end
		screen.Size = if previewing then UDim2.fromOffset(size.X, size.Y) else sizes.Screen
		if backdrop ~= nil then
			backdrop.Size = if previewing then UDim2.fromOffset(size.X, size.Y) else sizes.Backdrop
			backdrop.ClipsDescendants = if previewing then true else sizes.Clips
			if fill ~= nil then
				fill.Size = if previewing then UDim2.fromScale(1, 1) else sizes.Fill
			end
		end
		if size.X <= 0 or size.Y <= 0 then
			local cam = workspace.CurrentCamera
			size = if cam ~= nil then cam.ViewportSize else Vector2.new(1920, 1080)
		end
		local device = detect()
		local fit = Layout.fit(size.X, size.Y, device, uiScale())
		self.Device = device
		self.Fit = fit
		if boardFit ~= nil then
			boardFit.Scale = fit.Board
		end
		if contentScale ~= nil then
			contentScale.Scale = fit.Content
		end
		content.Position = UDim2.fromOffset(fit.ContentCenter.X, fit.ContentCenter.Y)
		for _, c in cardList do
			if c.Sub ~= nil then
				c.Sub.Visible = fit.Subtitles
			end
			for _, t in c.SubTexts do
				t.Inst.TextSize = t.Size * fit.SubtitleScale
			end
		end
		if header ~= nil then
			for _, t in H.LabelTexts do
				t.Inst.TextSize = t.Size * fit.HeaderScale
			end
			for j, s in H.Stars do
				local x = if j == 1 then fit.Header.StarLeft else fit.Header.StarRight
				s.Base = s.Rest + UDim2.fromOffset(x - s.Board, 0)
			end
			for j, l in H.Lines do
				-- the layout moves a line's ends (phones: the inner end, with the bigger label); PC keeps the template's
				local range = if j == 1 then fit.Header.LineLeft else fit.Header.LineRight
				l.FitLeft = l.Left + (range[1] - l.Def[1])
				l.FitW = l.W + ((range[2] - range[1]) - (l.Def[2] - l.Def[1]))
			end
		end
		-- your X (D7: every device; "Touch" / "None" stay switches) keeps its Figma spot in the content block
		local mode = switch("CloseX")
		CX.Shown = closeX ~= nil and (mode == "All" or (mode == "Touch" and fit.Touch))
		-- (11-17 device check) touch: your X at least 54 pt; every device: the pills' text at least 14 pt (SelectModeLayout)
		CX.Touch = fit.CloseXScale or 1
		self.PillScale = fit.PillScale or 1
		if closeX ~= nil then
			closeX.Visible = CX.Shown
		end
		-- your square overlay keeps the board's scale; your party column has its own place and scale (PLAN S6)
		if overlayFit ~= nil then
			overlayFit.Scale = fit.Overlay
		end
		if party ~= nil then
			if partyScale ~= nil then
				partyScale.Scale = fit.Party
			end
			partyRest = UDim2.fromOffset(fit.PartyCenter.X, fit.PartyCenter.Y)
		end
		-- the backdrop's glow and corner splats (E1, E2), gui px
		local bd = Layout.backdrop(size.X, size.Y)
		if glow ~= nil then
			glow.Position = UDim2.fromOffset(bd.Glow.Center.X, bd.Glow.Center.Y)
			glow.Size = UDim2.fromOffset(bd.Glow.Size.X, bd.Glow.Size.Y)
		end
		for j, key in { "SplatBL", "SplatBR" } do
			local s = splats[j]
			if s ~= nil then
				local p = bd[key]
				s.Inst.Position = UDim2.fromOffset(p.Center.X, p.Center.Y)
				s.Inst.Size = UDim2.fromOffset(p.Size, p.Size)
				s.Inst.Rotation = p.Rotation
			end
		end
		relink()
		W.Force = true
		self.Dirty = true
	end

	-- ============================================================ the party squares (PartyController.PartyRow, D12)
	local PartyController = if E.Party == nil then Kit.load(Controllers:FindFirstChild("PartyController")) else nil
	local PartyRowModule = Kit.load(Kit.find(Controllers, "PartyController.PartyRow"))
	local function partyState(): any
		local ok: boolean, state: any = false, nil
		if type(E.Party) == "function" then
			ok, state = pcall(E.Party)
		elseif PartyController ~= nil and type(PartyController.GetState) == "function" then
			ok, state = pcall(PartyController.GetState, PartyController)
		end
		return if ok and type(state) == "table" then state else nil
	end
	local function myUserId(): number?
		if type(self.MyUserId) == "number" then
			return self.MyUserId
		end
		if type(E.UserId) == "function" then
			local ok, id = pcall(E.UserId)
			if ok and type(id) == "number" then
				return id
			end
		end
		local player = Players.LocalPlayer
		return if player ~= nil then player.UserId else nil
	end
	local me = find(party, "Me") :: GuiObject?
	local plus = find(party, "InviteBtn") :: GuiButton?
	local meFader = Kit.fader(W, me, { Skip = { [me and me:FindFirstChild("Selected") or blank] = true } })
	local sqByInst: { [Instance]: any } = {}
	local row: any = nil
	-- the Edit row keeps the pitch and Me's rest from the bind, as PartyRow does (b.Pitch / b.MeRest): the "+" moves
	-- with every SetParty, so a pitch read later from it grows (x3 then x9 on two parties of 3)
	local rowPitch: number = 0
	local meRest: UDim2 = UDim2.new()
	-- PartyRow places heads by Scale X (pitch = InviteBtn.X.Scale - Me.X.Scale): an Offset-placed row becomes Scale first
	if party ~= nil and me ~= nil and plus ~= nil then
		local pw = party.Size.X.Offset
		if pw > 0 then
			for _, sq in { me, plus } do
				local p = sq.Position
				if p.X.Scale == 0 and p.X.Offset ~= 0 then
					sq.Position = UDim2.new(p.X.Offset / pw, 0, p.Y.Scale, p.Y.Offset)
				end
			end
		end
		rowPitch = plus.Position.X.Scale - me.Position.X.Scale
		meRest = me.Position
		if PartyRowModule ~= nil and type(PartyRowModule.new) == "function" then
			local ok, made2 = pcall(PartyRowModule.new, {
				Lobby = function(): any
					return gui
				end,
				Open = function()
					self:_openParty(nil)
				end,
			})
			if ok then
				row = made2
			end
		end
	end

	local function squareOf(inst: Instance?): any
		local node = inst
		while node ~= nil and node ~= party do
			local sq = sqByInst[node]
			if sq ~= nil then
				return sq
			end
			node = node.Parent
		end
		return nil
	end

	local pressSquare: (sq: any, via: string) -> boolean
	local hoverSet: (target: any, on: boolean) -> ()

	-- (review #7) a square is known by its object (PartyRow's PartyMember<n> names repeat after a leave and a join)
	local function wireSquare(sq: any)
		local function enter()
			hoverSet(sq.Inst, true)
		end
		local function leave()
			hoverSet(sq.Inst, false)
		end
		local function began(input: InputObject)
			local t = input.UserInputType
			if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
				pressSquare(sq, "pointer")
			end
		end
		for _, target in { sq.Inst, sq.Hit } do
			if target ~= nil and not sq.Wired[target] then
				sq.Wired[target] = true
				table.insert(sq.Conns, target.MouseEnter:Connect(enter))
				table.insert(sq.Conns, target.MouseLeave:Connect(leave))
				table.insert(sq.Conns, target.InputBegan:Connect(began))
			end
		end
		if sq.Kind == "Plus" and sq.Hit ~= nil and not sq.Wired.Activated then
			sq.Wired.Activated = true
			local handle = if UiFx ~= nil then UiFx.Get(sq.Hit) else nil
			local signal = if handle ~= nil then handle.Activated else (sq.Hit :: any).Activated
			table.insert(sq.Conns, signal:Connect(function()
				if not pointerInput() then
					pressSquare(sq, "activate")
				end
			end))
		end
	end

	-- the column (D12): PartyRow lays heads out in a row (an X pitch only), so they are placed here after every Set: a
	-- friend takes the next 85 px slot above you (the "+" square's look), "+" moves up a slot (0.20 s Cubic Out) and hides
	-- at 4 / 4 (PartyRow); your crown sits on your square's top-left, leaning (the plan's look)
	local plusRest: UDim2? = if plus ~= nil then plus.Position else nil
	local function stack(list: { any })
		if plus == nil or plusRest == nil then
			return
		end
		local pitch = T.Party.Pitch
		local n = 0
		for _, sq in list do
			if sq.Kind == "Member" then
				local child = sq.Inst :: GuiObject
				if not sq.Styled then
					sq.Styled = true
					child.Size = plus.Size
					for _, part in { "Panel", "Selected" } do
						local mine, theirs = child:FindFirstChild(part), plus:FindFirstChild(part)
						if mine ~= nil and theirs ~= nil and mine:IsA("GuiObject") and theirs:IsA("GuiObject") then
							mine.Size, mine.Position = theirs.Size, theirs.Position
							if part == "Panel" and mine:IsA("ImageLabel") and theirs:IsA("ImageLabel") then
								mine.Image = theirs.Image
							end
						end
					end
				end
				child.Position = UDim2.new(plusRest.X, UDim.new(plusRest.Y.Scale, plusRest.Y.Offset - pitch * n))
				sq.RestY = child.Position.Y
				n += 1
			end
		end
		local y = UDim.new(plusRest.Y.Scale, plusRest.Y.Offset - pitch * n)
		local psq = sqByInst[plus]
		if psq ~= nil and psq.RestY ~= y then
			local from = if psq.RestY ~= nil then psq.RestY.Offset else y.Offset
			psq.RestY = y
			if self.Phase == "Open" or self.Phase == "Opening" then
				psq.Dy:set(psq.Dy.v + (from - y.Offset))
				psq.Dy:to(0, T.Party.Slot)
			end
		end
		plus.Position = UDim2.new(plusRest.X, y)
		for _, sq in list do
			local crown = sq.Inst:FindFirstChild("PartyCrown")
			if crown ~= nil and crown:IsA("GuiObject") then
				crown.AnchorPoint = Vector2.new(0.5, 0.5)
				crown.Position = UDim2.fromScale(0.2, -0.03)
				crown.Size = UDim2.fromScale(0.5, 0.34)
				crown.Rotation = -18
			end
		end
	end
	local function rebuildSquares()
		if party == nil or self.Destroyed then
			return
		end
		local seen: { [Instance]: boolean } = {}
		local list = {}
		for _, child in party:GetChildren() do
			if child:IsA("GuiObject") and (child == me or child == plus or string.sub(child.Name, 1, 11) == "PartyMember") then
				seen[child] = true
				local sq = sqByInst[child]
				if sq == nil then
					local kind = if child == me then "Me" elseif child == plus then "Plus" else "Member"
					local sel = child:FindFirstChild("Selected") :: GuiObject?
					sq = {
						Name = child.Name, Inst = child, Kind = kind, Selected = sel, Conns = {}, Wired = {},
						SelScale = Kit.scaleOf(sel, "Scale", true),
						Scale = if kind ~= "Member" then Kit.scaleOf(child, "Scale", true) else nil,
						PlusIcon = if kind == "Plus" then child:FindFirstChild("Plus") else nil,
						RestY = child.Position.Y,
						A = clock:val(1), Dy = clock:val(0), Grow = clock:val(1), Press = clock:val(1),
						SelA = clock:val(0), SelS = clock:val(T.Hover.SelectedFrom), Rot = clock:val(0),
					}
					if sq.PlusIcon ~= nil then
						sq.PlusRot = (sq.PlusIcon :: GuiObject).Rotation
					end
					if kind == "Member" and me ~= nil then
						sq.Fader = meFader:Like(me, child)
					else
						sq.Fader = Kit.fader(W, child, { Skip = { [sel or blank] = true } })
					end
					sq.SelFader = Kit.fader(W, sel, { Shown = if sel ~= nil and sel:IsA("ImageLabel") then { [sel] = { ImageTransparency = 0 } } else nil })
					if sq.Scale ~= nil then
						Kit.first(child, sq.Scale)
					end
					sqByInst[child] = sq
				end
				-- the selectable part: PartyRow's PartyHit on a head, the "+" itself
				local hit = if sq.Kind == "Plus" then child else child:FindFirstChild("PartyHit")
				if hit ~= nil and hit:IsA("GuiButton") and sq.Hit ~= hit then
					sq.Hit = hit
					Kit.quiet(UiFx, hit, blank)
					hit.Selectable = true
				end
				local crown = child:FindFirstChild("PartyCrown")
				if crown ~= nil and sq.Crown ~= crown then
					sq.Crown = crown
					table.insert(sq.Fader.Entries, { Inst = crown, Prop = "ImageTransparency", Base = 0 })
					sq.Fader.Alpha = nil
				end
				wireSquare(sq)
				if child.Visible then
					table.insert(list, sq)
				end
			end
		end
		for inst, sq in sqByInst do
			if not seen[inst] then
				for _, cn in sq.Conns do
					cn:Disconnect()
				end
				sqByInst[inst] = nil
				if self.HoverName == inst then
					self.HoverName = nil
				end
				if self.FocusName == inst then
					self.FocusName = nil
				end
				if self.Lit == inst then
					self.Lit = nil
				end
			end
		end
		-- D12: a column, you at the bottom, your friends above you in PartyRow's order, "+" on top
		local function rank(sq: any): number
			if sq.Kind == "Me" then
				return 0
			elseif sq.Kind == "Plus" then
				return 9
			end
			return tonumber(string.sub(sq.Name, 12)) or 5
		end
		table.sort(list, function(a: any, b: any): boolean
			return rank(a) < rank(b)
		end)
		squares = list
		stack(list)
		-- (review #3) a square that shows while the screen is up (the "+" back at 3 / 4) pops in rather than staying at the
		-- first pose; before the reveal PlayEntrance brings it in with the rest
		if self.Phase == "Open" or (self.Phase == "Opening" and self.Revealed) then
			for _, sq in list do
				if sq.A:target() < 1 then
					sq.A:to(1, T.Open.SquareFade)
					sq.Dy:to(0, T.Open.SquareRise)
				end
			end
		end
		-- (a column: nothing to centre)
		local target = 0
		if self.Phase == "Open" or self.Phase == "Opening" then
			partyDx:to(target, T.Party.Recentre)
		else
			partyDx:set(target)
		end
		relink()
		self.Dirty = true
	end

	-- Edit (no LocalPlayer: PartyRow:Set cannot run): the same row by PartyRow's rules, made here (heads = clones of Me,
	-- the leader's crown once 2+, "+" until 4)
	local function rowHere(members: { any }, mine: number?)
		if party == nil or me == nil or plus == nil then
			return
		end
		for _, child in party:GetChildren() do
			if string.sub(child.Name, 1, 11) == "PartyMember" then
				child:Destroy()
			end
		end
		local pitch = rowPitch
		local rest = meRest
		local others = {}
		local leaderId: number? = nil
		for _, m in members do
			if m.Leader then
				leaderId = m.UserId
			end
			if m.UserId ~= mine then
				table.insert(others, m)
			end
		end
		local function crown(square: Instance, on: boolean)
			local old = square:FindFirstChild("PartyCrown")
			if old ~= nil then
				old:Destroy()
			end
			if not on then
				return
			end
			local c = Instance.new("ImageLabel")
			c.Name = "PartyCrown"
			c.BackgroundTransparency = 1
			c.Image = "rbxassetid://132326869194996"
			c.ImageColor3 = Color3.fromRGB(255, 210, 31)
			c.AnchorPoint = Vector2.new(0.5, 0.5)
			c.Position = UDim2.fromScale(0.86, -0.02)
			c.Size = UDim2.fromScale(0.42, 0.28)
			c.Rotation = 12
			c.ZIndex = (square :: GuiObject).ZIndex + 6
			Kit.mark(c)
			c.Parent = square
		end
		crown(me, #members >= 2 and leaderId ~= nil and leaderId == mine)
		for i, m in others do
			if i > 3 then
				break
			end
			local inst = me:Clone()
			inst.Name = "PartyMember" .. tostring(i + 1)
			-- as PartyRow's clones: no UIScale (Me's grow would stick), no PartyHit, no crown
			for _, d in inst:GetDescendants() do
				if d:IsA("UIScale") or d.Name == "PartyHit" or d.Name == "PartyCrown" then
					d:Destroy()
				end
			end
			Kit.mark(inst)
			local shot = inst:FindFirstChild("Headshot")
			if shot ~= nil and shot:IsA("ImageLabel") then
				shot.Image = if type(m.UserId) == "number" and m.UserId > 0 then string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", m.UserId) else ""
			end
			inst.Position = rest + UDim2.fromScale(pitch * i, 0)
			crown(inst, #members >= 2 and m.UserId == leaderId)
			inst.Parent = party
		end
		plus.Position = rest + UDim2.fromScale(pitch * (math.min(#others, 3) + 1), 0)
		plus.Visible = #members < 4
	end
	local function setRow(members: any)
		if self.Destroyed then
			return
		end
		if type(members) == "table" then
			local done = false
			if row ~= nil and running then
				done = pcall(row.Set, row, members)
			end
			if not done and not running then
				rowHere(members, myUserId())
			end
		end
		rebuildSquares()
	end
	local function refreshParty()
		local members: any = self.Members
		if members == nil then
			local state = partyState()
			members = if state ~= nil then state.Members else nil
		end
		setRow(members)
	end
	if PartyController ~= nil and PartyController.Changed ~= nil then
		pcall(function()
			table.insert(conns, PartyController.Changed:Connect(function()
				task.defer(refreshParty)
			end))
		end)
	end
	if party ~= nil then
		table.insert(conns, party.ChildAdded:Connect(function()
			task.defer(rebuildSquares)
		end))
		table.insert(conns, party.ChildRemoved:Connect(function()
			task.defer(rebuildSquares)
		end))
		if me ~= nil then
			table.insert(conns, me.ChildAdded:Connect(function()
				task.defer(rebuildSquares)
			end))
		end
	end

	-- ============================================================ gamepad graph (G7, PLAN S6): < > cards, v squares, ^ back
	relink = function()
		-- PLAN S6: < > between the cards, ^ from any card to your X (v back to the card you left), < from the first card to
		-- your column (^ v inside it, "+" on top; > back to the first card)
		local hits = {}
		for _, sq in squares do
			if sq.Hit ~= nil then
				table.insert(hits, sq.Hit)
			end
		end
		local back = (cards[self.LastCard] or cards[DEFAULT_CARD]).Inst
		local xOn = closeX ~= nil and CX.Shown
		for i, c in cardList do
			local inst = c.Inst :: any
			inst.NextSelectionLeft = if i > 1 then cardList[i - 1].Inst else (hits[1] or inst)
			inst.NextSelectionRight = if i < #cardList then cardList[i + 1].Inst else inst
			inst.NextSelectionUp = if xOn then closeX else inst
			inst.NextSelectionDown = inst
		end
		if closeX ~= nil then
			local x = closeX :: any
			x.NextSelectionDown = back
			x.NextSelectionLeft = back
			x.NextSelectionUp = x
			x.NextSelectionRight = x
		end
		local firstCard = cardList[1].Inst
		for i, hit in hits do
			local h = hit :: any
			h.NextSelectionUp = if i < #hits then hits[i + 1] else h
			h.NextSelectionDown = if i > 1 then hits[i - 1] else h
			h.NextSelectionRight = firstCard
			h.NextSelectionLeft = h
		end
	end

	-- ============================================================ the search on the cards (M6, D13, E9)
	local function chipKind(c: any): string
		if switch("SearchChip") == false or self.SearchCard ~= c.Name then
			return "Arcade"
		end
		return if self.IsFound then "Found" else "Searching"
	end
	local function ringOn(c: any): boolean
		return switch("SearchChip") ~= false and self.SearchCard == c.Name
	end
	-- the chips and the ring at rest for the current search (no motion)
	local function searchAtRest()
		for _, c in cardList do
			local want = chipKind(c)
			for kind, chip in c.Chips do
				local on = kind == want
				chip.A:set(if on then 1 else 0)
				chip.S:set(if on then 1 else 0)
			end
			c.RingA:set(if ringOn(c) then 1 else 0)
		end
		self.Dirty = true
	end
	local function chipSwap(c: any, from: string?, to: string, spec: any)
		local out = if from ~= nil then c.Chips[from] else nil
		if out ~= nil then
			out.S:to(0, T.Search.ChipOut)
			out.A:to(0, T.Search.ChipOutFade)
		end
		local inn = c.Chips[to]
		if inn ~= nil then
			inn.S:set(0)
			inn.A:to(1, T.Search.ChipInFade)
			inn.S:to(1, spec)
		end
	end
	local function applySearch(card: string?, found: boolean)
		local prevCard, prevFound = self.SearchCard, self.IsFound
		if card == prevCard and found == prevFound then
			return
		end
		self.SearchCard, self.IsFound = card, found
		if found and (card ~= prevCard or not prevFound) then
			self.FoundAt = clock.now
		elseif not found then
			self.FoundAt = nil
		end
		if switch("SearchChip") == false then
			return
		end
		if self.Phase ~= "Open" and self.Phase ~= "Opening" then
			searchAtRest()
			return
		end
		if prevCard ~= nil and prevCard ~= card then
			-- M6c: the old card back to ARCADE, its ring out
			local c = cards[prevCard]
			chipSwap(c, if prevFound then "Found" else "Searching", "Arcade", T.Search.ChipIn)
			c.RingA:to(0, T.Search.RingOut)
		end
		if card ~= nil then
			local c = cards[card]
			if card ~= prevCard then
				-- M6a (or straight to M6b): ARCADE out, SEARCHING / MATCH FOUND! pops from the right corner, the ring in
				chipSwap(c, "Arcade", if found then "Found" else "Searching", if found then T.Found.ChipIn else T.Search.ChipIn)
				c.RingA:to(1, T.Search.RingIn)
			elseif found and not prevFound then
				-- M6b: SEARCHING -> MATCH FOUND!, the card bumps 1.06 -> 1
				chipSwap(c, "Searching", "Found", T.Found.ChipIn)
				c.Ps:to(T.Found.BumpUp.To, T.Found.BumpUp)
				c.Ps:to(T.Found.BumpDown.To, T.Found.BumpDown)
			elseif prevFound and not found then
				chipSwap(c, "Found", "Searching", T.Search.ChipIn)
			end
		end
	end
	local function cardOfQueue(queueId: any): string?
		if type(queueId) ~= "string" then
			return nil
		end
		for _, c in cardList do
			if c.QueueId == queueId then
				return c.Name
			end
		end
		return nil
	end

	-- ============================================================ hover / focus = the Selected look (M2, M5, M9; S5b)
	local function lightCard(c: any, on: boolean)
		if switch("HoverStyle") == "Lift" then
			-- the first round's hover (rollback): lift, x1.035, a deeper shadow, one shine, the rays turn, the art moves
			local L = T.Lift
			c.Lift:to(if on then L.Rise.To else 0, L.Rise)
			c.Hs:to(if on then L.Grow.To else 1, L.Grow)
			c.Deep:to(if on then 1 else 0, L.Shadow)
			if on then
				c.ShineX:set(T.Open.Shine.From)
				c.ShineX:to(c.W + T.Open.Shine.ToPastRight, L.Shine)
			else
				c.Rays:tween(c.Rays.v + L.RaysSettle.By, L.RaysSettle.T, L.RaysSettle.S, L.RaysSettle.D)
			end
			c.Spin = if on then L.RaysDegPerSec else 0
			local style, dir = if on then "Back" else "Quad", "Out"
			c.Gun:tween(if on then L.LongGun.X else 0, L.LongGun.T, style, dir)
			c.GunR:tween(if on then L.LongGun.Rotation else 0, L.LongGun.T, style, dir)
			c.P1R:tween(if on then L.Pistols.Rotation else 0, L.Pistols.T, style, dir)
			c.P2R:tween(if on then -L.Pistols.Rotation else 0, L.Pistols.T, style, dir)
			c.P1:tween(if on then L.Pistols.Y else 0, L.Pistols.T, "Quad", "Out")
			c.P2:tween(if on then L.Pistols.Y else 0, L.Pistols.T, "Quad", "Out")
			local ffa = c.Name == "FreeForAllCard"
			for k, s in c.ArtSplats do
				local big = if ffa then L.ArtSplats.ScaleFFA else L.ArtSplats.Scale
				s.S:tween(if on then big else 1, L.ArtSplats.T, if on then "Back" else "Quad", "Out", if on then L.ArtSplats.Stagger * (k - 1) else 0)
				if ffa then
					s.R:tween(if on then L.ArtSplats.RotationFFA * (if k % 2 == 0 then -1 else 1) else 0, L.ArtSplats.T, "Quad", "Out")
				end
			end
			if on then
				local hop = L.PlayersHop
				for k, p in c.Players do
					local d = hop.Stagger * (k - 1)
					p.Dy:tween(hop.Up.Y, hop.Up.T, hop.Up.S, hop.Up.D, d)
					p.Dy:tween(0, hop.Down.T, hop.Down.S, hop.Down.D, d + hop.Up.T)
				end
			end
			return
		end
		if on then
			c.SelS:set(T.Hover.SelectedFrom)
			c.SelA:to(1, T.Hover.SelectedFade)
			c.SelS:to(1, T.Hover.SelectedPop)
			c.BodyHide:to(1, T.Hover.BodyFade)
			c.Hs:to(T.Hover.Grow.To, T.Hover.Grow)
			c.Aside:to(1, T.Hover.RingAside)
		else
			c.SelA:to(0, T.Leave.SelectedFade)
			c.SelS:to(T.Leave.SelectedShrink.To, T.Leave.SelectedShrink)
			c.BodyHide:to(0, T.Leave.BodyBack)
			c.Hs:to(T.Leave.Grow.To, T.Leave.Grow)
			c.Aside:to(0, T.Leave.RingBack)
		end
	end
	local function lightSquare(sq: any, on: boolean)
		if on then
			sq.SelS:set(T.Hover.SelectedFrom)
			sq.SelA:to(1, T.Hover.SelectedFade)
			sq.SelS:to(1, T.Hover.SelectedPop)
			sq.Grow:to(T.Squares.Grow.To, T.Squares.Grow)
		else
			sq.SelA:to(0, T.Leave.SelectedFade)
			sq.SelS:to(T.Leave.SelectedShrink.To, T.Leave.SelectedShrink)
			sq.Grow:to(T.Leave.Grow.To, T.Leave.Grow)
		end
		if sq.Kind == "Plus" then
			sq.Rot:to(if on then T.Squares.PlusTurn.To else T.Squares.PlusBack.To, if on then T.Squares.PlusTurn else T.Squares.PlusBack)
		end
	end
	-- a square by name (specs, Key / Press): the one in the row first (a leaving head can share the name a moment)
	local function squareNamed(name: string?): any
		for _, sq in squares do
			if sq.Name == name then
				return sq
			end
		end
		for _, sq in sqByInst do
			if sq.Name == name then
				return sq
			end
		end
		return nil
	end
	-- a lit / hovered / focused target is a card's name or a square's object
	local function sqOf(target: any): any
		if typeof(target) == "Instance" then
			return sqByInst[target]
		elseif type(target) == "string" and cards[target] == nil then
			return squareNamed(target)
		end
		return nil
	end
	local function targetOf(name: string?): any
		if name == nil or cards[name] ~= nil or name == "CloseX" then
			return name
		end
		local sq = squareNamed(name)
		return if sq ~= nil then sq.Inst else nil
	end
	local function nameOf(target: any): string?
		return if typeof(target) == "Instance" then target.Name else target
	end
	local function light(target: any, on: boolean)
		if target == nil then
			return
		end
		if target == "CloseX" then
			-- M8 / M11: your X grows 8 % on hover and on the pad's focus
			CX.H:to(if on then T.CloseXHover.To else T.CloseXLeave.To, if on then T.CloseXHover else T.CloseXLeave)
			return
		end
		local c = if type(target) == "string" then cards[target] else nil
		if c ~= nil then
			lightCard(c, on)
			return
		end
		local sq = sqOf(target)
		if sq ~= nil then
			lightSquare(sq, on)
		end
	end
	local function focusAllowed(): boolean
		return self.Phase == "Open" or (self.Phase == "Opening" and self.FocusReady == true)
	end
	local function relight()
		local want = self.HoverName
		if want == nil and focusAllowed() then
			want = self.FocusName
		end
		if self.Phase ~= "Open" and self.Phase ~= "Opening" then
			want = nil
		elseif self.Phase == "Opening" and not self.Revealed then
			want = nil
		end
		if want == self.Lit then
			return
		end
		light(self.Lit, false)
		self.Lit = want
		light(want, true)
		if type(want) == "string" and cards[want] ~= nil then
			self.LastCard = want
			relink()
		end
	end
	hoverSet = function(target: any, on: boolean)
		if on then
			-- touch: no hover (a tap presses on touch-down)
			local fit = self.Fit
			if (fit ~= nil and fit.Touch) or UserInputService:GetLastInputType() == Enum.UserInputType.Touch then
				return
			end
			self.HoverName = target
		elseif self.HoverName == target then
			self.HoverName = nil
		end
		relight()
	end
	local function selectable(target: any): GuiObject?
		if target == nil then
			return nil
		end
		if target == "CloseX" then
			return closeX
		end
		local c = if type(target) == "string" then cards[target] else nil
		if c ~= nil then
			return c.Inst
		end
		local sq = sqOf(target)
		return if sq ~= nil then sq.Hit else nil
	end
	local function setFocus(target: any, select: boolean)
		self.FocusName = target
		if select and running then
			local object = selectable(target)
			if object ~= nil and GuiService.SelectedObject ~= object then
				pcall(function()
					GuiService.SelectedObject = object
				end)
			end
		end
		relight()
	end
	if running then
		table.insert(conns, GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
			local obj = GuiService.SelectedObject
			if obj == nil or not obj:IsDescendantOf(gui) then
				if self.FocusName ~= nil then
					setFocus(nil, false)
				end
				return
			end
			if obj == closeX then
				setFocus("CloseX", false)
				return
			end
			for _, c in cardList do
				if c.Inst == obj then
					setFocus(c.Name, false)
					return
				end
			end
			local sq = squareOf(obj)
			if sq ~= nil then
				setFocus(sq.Inst, false)
			end
		end))
	end

	-- ============================================================ ink (E6: a click splat at the LEFT end, the card's colour)
	local inks: { any } = {}
	local function splat(parent: GuiObject?, at: Vector2, size: number, color: Color3, which: number, z: number)
		if parent == nil or switch("ClickSplat") == false then
			return
		end
		local img = Instance.new("ImageLabel")
		img.Name = "ClickSplat"
		img.BackgroundTransparency = 1
		img.Image = SPLATS[((which - 1) % #SPLATS) + 1]
		img.ImageColor3 = color
		img.ImageTransparency = 1
		img.AnchorPoint = Vector2.new(0.5, 0.5)
		-- (UDim offsets are whole px: rounded, not truncated)
		img.Position = UDim2.fromOffset(math.floor(at.X + 0.5), math.floor(at.Y + 0.5))
		local px0 = math.floor(size + 0.5)
		img.Size = UDim2.fromOffset(px0, px0)
		img.ZIndex = z
		Kit.mark(img)
		local sc = Instance.new("UIScale")
		sc.Scale = T.Ink.Land.From
		sc.Parent = img
		img.Parent = parent
		local ink = { Inst = img, Scale = sc, A = clock:val(0), S = clock:val(T.Ink.Land.From) }
		ink.A:to(1, T.Ink.FadeIn)
		ink.S:to(1, T.Ink.Land)
		local dryAt = T.Ink.Land.T + T.Ink.Hold
		ink.A:to(0, T.Ink.Dry, dryAt)
		ink.S:to(T.Ink.Dry.To, T.Ink.Dry, dryAt)
		table.insert(inks, ink)
		clock:after(dryAt + T.Ink.Dry.T + 0.02, function()
			local i = table.find(inks, ink)
			if i ~= nil then
				table.remove(inks, i)
			end
			img:Destroy()
		end)
	end
	local function clearInks()
		for _, ink in inks do
			ink.Inst:Destroy()
		end
		table.clear(inks)
	end

	-- ============================================================ presses (M3, M4, M5, M11)
	local function interactive(): boolean
		return self.Phase == "Open" or (self.Phase == "Opening" and self.Revealed)
	end
	local function bubble(target: GuiObject, text: string, shake: boolean)
		log(self.Bubbles, text)
		local soon: any = nil
		if type(E.Soon) == "function" then
			local ok, m = pcall(E.Soon)
			soon = if ok then m else nil
		else
			soon = Kit.load(if UiFolder ~= nil then UiFolder:FindFirstChild("SoonBubble") else nil)
		end
		if soon ~= nil and type(soon.show) == "function" then
			pcall(soon.show, target, { Text = text, Shake = shake })
		end
	end
	local function matchmakingOff(): boolean
		return switch("Matchmaking") == false or (type(self.Flags) == "table" and self.Flags.Off == true)
	end
	-- D7 / M11: a party member who isn't the leader (PartyController:LeaderStartsMatch; env.Party in specs)
	local function leaderOnly(): boolean
		if type(E.Party) == "function" then
			local state = partyState()
			return state ~= nil and state.InParty == true and state.IsLeader ~= true
		end
		if PartyController == nil or type(PartyController.LeaderStartsMatch) ~= "function" then
			return false
		end
		local ok, starts = pcall(PartyController.LeaderStartsMatch, PartyController)
		return ok and starts == true
	end
	local function pick(c: any)
		if self.Phase ~= "Open" and self.Phase ~= "Opening" then
			return
		end
		if matchmakingOff() then
			log(self.Queued, "soon:" .. c.Name)
			pcall(actions.Soon, c.Inst)
			return
		end
		if self.SearchCard == c.Name then
			if self.IsFound then
				return -- a match was found: the screen closes on its own (G5)
			end
			-- M6c: the searched card again stops the search (any party member may: PartyUI D6)
			log(self.Queued, "cancel:" .. c.Name)
			if type(actions.Cancel) == "function" then
				pcall(actions.Cancel)
			end
			return
		end
		if self.IsFound then
			return
		end
		if leaderOnly() then
			-- M11: only your party leader starts a search
			bubble(c.Inst, T.LeaderBubble.Text, false)
			return
		end
		log(self.Queued, "queue:" .. tostring(c.QueueId))
		self.LastPressedCard = c.Name
		self.PressedAt = os.clock()
		pcall(actions.Queue, c.Inst, c.QueueId)
	end
	local function pressCard(name: string, via: string): boolean
		local c = cards[name]
		if c == nil or not interactive() then
			return false
		end
		-- (review #2) one press per DEDUPE s from real input (a held click's late Activated, a double click): a second
		-- press of the searched card would stop the search it just started. Press() (specs, DevBridge) is never folded.
		local now = os.clock()
		if via ~= "press" and now - (c.PressAt or -math.huge) < DEDUPE then
			return false
		end
		c.PressAt = now
		log(self.Pressed, name .. ":" .. via)
		for _, step in T.Press.Steps do
			c.Ps:to(step.To, step)
		end
		-- E6 at the card's LEFT end: 10 % of its height in, mid-height, 1.45 x its height, behind the cards
		local centre: Vector2
		local p = c.RestPos
		local fw, fh = cardsFrame.Size.X.Offset, cardsFrame.Size.Y.Offset
		if fw > 0 and fh > 0 then
			-- the card's left end and middle in Cards px (= ClickInk px: both are Content's size), Scale or Offset placed
			local cx, cy = p.X.Scale * fw + p.X.Offset, p.Y.Scale * fh + p.Y.Offset
			centre = Vector2.new(cx - c.Inst.AnchorPoint.X * c.W, cy - c.Inst.AnchorPoint.Y * c.Hgt + c.Hgt / 2)
		else
			centre = Vector2.new(c.Spec.X - (Layout.CONTENT.CX - Layout.CONTENT.W / 2), c.Spec.Y + c.Spec.H / 2 - (Layout.CONTENT.CY - Layout.CONTENT.H / 2))
		end
		centre += Vector2.new(T.Ink.InOfHeight * c.Hgt, 0)
		splat(clickInk, centre, T.Ink.SizeOfHeight * c.Hgt, c.Ink, 1 + (c.Order - 1) % 5, 1)
		clock:after(T.Press.PickAfter, function()
			pick(c)
		end)
		return true
	end
	function self._openParty(_: any, sq: any)
		if self.Phase ~= "Open" and self.Phase ~= "Opening" then
			return
		end
		local now = os.clock()
		if sq == nil then
			-- PartyRow's own PartyHit (a head): a mouse / touch press already ran from its InputBegan; a pad's A plays it on
			-- the lit square
			if pointerInput() or now - (self.SquarePressAt or -math.huge) < DEDUPE then
				return
			end
			local target = sqOf(self.Lit) or sqOf(self.FocusName) or squares[1]
			if target ~= nil then
				pressSquare(target, "activate")
			end
			return
		end
		local opened = false
		if type(E.OpenParty) == "function" then
			local ok, result = pcall(E.OpenParty)
			opened = ok and result ~= false
		elseif PartyController ~= nil and type(PartyController.Open) == "function" then
			local ok, result = pcall(PartyController.Open, PartyController)
			opened = ok and result ~= false
		end
		log(self.Queued, "party:" .. tostring(opened))
		if not opened and sq.Kind == "Plus" and type(actions.Soon) == "function" then
			pcall(actions.Soon, sq.Inst)
		end
	end
	pressSquare = function(sq: any, via: string): boolean
		if sq == nil or not interactive() then
			return false
		end
		local now = os.clock()
		if via ~= "press" and now - (sq.PressAt or -math.huge) < DEDUPE then
			return false
		end
		sq.PressAt = now
		self.SquarePressAt = now
		log(self.Pressed, sq.Name .. ":" .. via)
		for _, step in T.Squares.Press do
			sq.Press:to(step.To, step)
		end
		-- a centred splat in the square's colour, behind it
		if party ~= nil then
			local pos = sq.Inst.Position
			local pw = party.Size.X.Offset
			local x = pos.X.Scale * pw + pos.X.Offset
			local y = pos.Y.Scale * party.Size.Y.Offset + pos.Y.Offset
			local size = Layout.SQUARES.Size
			-- (review #8) under every square, not only the pressed one
			local zMin = sq.Inst.ZIndex
			for _, other in sqByInst do
				zMin = math.min(zMin, other.Inst.ZIndex)
			end
			splat(party, Vector2.new(x, y), T.Ink.SquareSizeOfSize * size, T.Ink.SquareColor, 3, zMin - 1)
		end
		clock:after(T.Press.PickAfter, function()
			self:_openParty(sq)
		end)
		return true
	end

	-- ============================================================ open (M1, E1, E2, E4) and rest
	local fly: any = nil
	local tail: RBXScriptConnection? = nil
	local function stopTail()
		if tail ~= nil then
			tail:Disconnect()
			tail = nil
		end
	end
	local function dropFly()
		if fly ~= nil then
			fly.Handle:Destroy()
			fly = nil
		end
	end
	local function setLeaving(on: boolean)
		gui:SetAttribute("Leaving", if on then true else nil)
	end
	-- everything as drawn (the end of the open), no hover / press; the search on its card
	local function applyRest()
		clock:clear()
		stopTail()
		dropFly()
		clearInks()
		setLeaving(false)
		self.HoverName, self.Lit = nil, nil
		self.ResetPending = false
		BD.A:set(1)
		BD.Glow:set(1)
		BD.Blur:set(1)
		BD.Sweep:set(1)
		VH.UnderA:set(1)
		CX.H:set(1)
		CX.Pop:set(1)
		for _, s in splats do
			s.A:set(1)
			s.S:set(1)
		end
		VH.A:set(1)
		VH.LabelA:set(1)
		VH.LabelDy:set(0)
		VH.StarS:set(1)
		VH.StarR:set(0)
		VH.Lines:set(1)
		for _, c in cardList do
			c.A:set(1)
			c.Dy:set(0)
			c.Os:set(1)
			c.Hs:set(1)
			c.Ps:set(1)
			c.SelA:set(0)
			c.SelS:set(T.Hover.SelectedFrom)
			c.BodyHide:set(0)
			c.TitleA:set(1)
			c.TitleS:set(1)
			c.SubA:set(1)
			c.ChipOpen:set(1)
			c.Aside:set(0)
			c.ShineX:set(-200)
			c.PicS:set(1)
			for _, v in { c.Rays, c.Gun, c.GunR, c.P1, c.P2, c.P1R, c.P2R, c.Lift, c.Deep } do
				v:set(0)
			end
			c.Spin = 0
			for _, s in c.ArtSplats do
				s.S:set(1)
				s.R:set(0)
			end
			for _, p in c.Players do
				p.Dy:set(0)
			end
		end
		squaresA:set(1)
		for _, sq in sqByInst do
			sq.A:set(1)
			sq.Dy:set(0)
			sq.Grow:set(1)
			sq.Press:set(1)
			sq.SelA:set(0)
			sq.SelS:set(T.Hover.SelectedFrom)
			sq.Rot:set(0)
		end
		CX.A:set(1)
		CX.Dx:set(0)
		CX.S:set(1)
		searchAtRest()
		-- (review #5) the Dim blur goes now: a hidden screen renders nothing more
		if blur ~= nil then
			W:put(blur, "Size", 0)
		end
		W.Force = true
		self.Dirty = true
	end

	-- ============================================================ close (M7, M8, E7)
	local finishClose: () -> ()
	local function startClose(via: string): boolean
		if self.Phase == "Closing" then
			return true
		end
		if self.Phase ~= "Open" and self.Phase ~= "Opening" then
			return false
		end
		self.Phase = "Closing"
		self.Closes += 1
		self.CloseVia = via
		self.HoverName = nil
		light(self.Lit, false)
		self.Lit = nil
		local C = T.Close
		if via == "x" then
			for _, step in T.CloseXPress.Steps do
				CX.S:to(step.To, step)
			end
		end
		local searched = if self.SearchCard ~= nil then cards[self.SearchCard] else nil
		local flying = false
		if searched ~= nil and switch("FlyIn") ~= false and switch("SearchChip") ~= false then
			local barGui = if gui.Parent ~= nil then gui.Parent:FindFirstChild("MatchmakingScreen") else nil
			local order = if barGui ~= nil and barGui:IsA("ScreenGui") then barGui.DisplayOrder + 1 else 55
			local ok, handle = pcall(Fly.start, searched.Inst, gui, { Order = order, Ring = searched.RingFader, Writer = W,
				Controllers = Controllers, Setting = uiScale() })
			if ok and handle ~= nil then
				flying = true
				fly = { Handle = handle, U = clock:val(0), A = clock:val(1), Ring = clock:val(searched.RingA.v * (1 - searched.Aside.v)), Card = searched.Name }
				fly.U:to(1, C.Fly)
				fly.A:to(0, C.FlyFade)
				fly.Ring:to(0, C.FlyRingOut)
				searched.A:set(0) -- the copy flies; the card itself is gone
			end
		end
		if flying then
			local j = 0
			for _, c in cardList do
				if c ~= searched then
					c.Dy:to(C.OthersDrop.To, C.OthersDrop, C.OthersDrop.Stagger * j)
					c.A:to(0, C.OthersDrop, C.OthersDrop.Stagger * j)
					j += 1
				end
			end
			clock:after(C.BarLandAt, function()
				setLeaving(true) -- E7: MatchmakingController lands the bar now, undocked (its env skips a Leaving gui)
			end)
		else
			for j = #cardList, 1, -1 do
				local c = cardList[j]
				local d = C.CardDrop.Stagger * (#cardList - j)
				c.Dy:to(C.CardDrop.To, C.CardDrop, d)
				c.A:to(0, C.CardDrop, d)
			end
		end
		VH.A:to(0, C.Header)
		squaresA:to(0, C.Squares)
		CX.A:to(0, C.CloseX)
		for _, ink in inks do
			ink.A:to(0, C.Inks)
		end
		BD.A:to(0, C.Backdrop)
		local backAt = if flying then C.FlyLobbyBackAt else C.LobbyBackAt
		local total = if flying then C.FlyTotal else C.Total
		clock:after(backAt, function()
			-- (review #4) not when something else already hid the screen (it would pop that screen instead)
			if self.Phase == "Closing" and not self.ResetPending and type(actions.Back) == "function" then
				pcall(actions.Back)
			end
		end)
		clock:after(total, function()
			finishClose()
		end)
		local serial = self.Closes
		task.delay(total + 0.6, function()
			-- a screen that stopped drawing still finishes its close (no stuck selector)
			if self.Phase == "Closing" and self.Closes == serial and not self.Destroyed then
				finishClose()
			end
		end)
		self.Dirty = true
		return true
	end
	finishClose = function()
		if self.Phase ~= "Closing" then
			return
		end
		self.Phase = "Hidden"
		dropFly()
		clearInks()
		setLeaving(false)
		stopTail()
		if self.ResetPending then
			applyRest()
			return
		end
		if running then
			-- the Back did not hide the screen (the flow refused it): bring it back rather than leave an empty modal
			local serial = self.Closes
			task.delay(0.5, function()
				if self.Phase == "Hidden" and self.Closes == serial and not self.ResetPending and not self.Destroyed and gui.Enabled then
					applyRest()
					self.Phase = "Open"
					self.Revealed = true
					self.FocusReady = true
				end
			end)
		end
	end
	local frame: (dt: number) -> ()
	local function startTail()
		if tail ~= nil or not running then
			return
		end
		tail = RunService.RenderStepped:Connect(function(dt: number)
			if self.Phase ~= "Closing" then
				stopTail()
				return
			end
			frame(dt)
		end)
	end

	-- ============================================================ the frame
	local function px(v: number): number
		return math.floor(v * 1000 + 0.5) / 1000
	end
	local function render()
		local fit = self.Fit
		-- the backdrop (D1 purple, E1, E2)
		local bd = BD.A.v
		local mode = switch("Backdrop")
		if backdrop ~= nil then
			local base = if mode == "Figma" or mode == "Squares" then 1 elseif mode == "Dim" then 0.2 else bdBase
			W:put(backdrop, "BackgroundTransparency", px(1 - (1 - base) * bd))
		end
		if mode == "Figma" then
			figmaFader:Apply(bd)
		end
		if mode == "Purple" then
			glowFader:Apply(bd * BD.Glow.v)
			for _, s in splats do
				s.Fader:Apply(bd * s.A.v)
				W:put(s.Scale, "Scale", px(s.S.v))
			end
		end
		if blur ~= nil then
			local on = (mode == "Dim" or mode == "Squares") and self.Phase ~= "Hidden"
			W:put(blur, "Size", if on then px(T.Open.Blur.To * bd * BD.Blur.v) else 0)
		end
		-- E3: your squares sweep in from the bottom-left (the overlay's UIGradient slides home) and fade with the backdrop
		if mode == "Squares" then
			gridFader:Apply(bd)
			if gridFade ~= nil then
				local k = 1 - BD.Sweep.v
				W:put(gridFade, "Offset", Vector2.new(px(Layout.SWEEP.X * k), px(Layout.SWEEP.Y * k)))
			end
		end
		-- the header (M1c-e)
		if header ~= nil then
			local h = VH.A.v
			if H.Label ~= nil and H.LabelRest ~= nil then
				H.LabelFader:Apply(h * VH.LabelA.v)
				W:put(H.Label, "Position", H.LabelRest + UDim2.fromOffset(0, px(VH.LabelDy.v)))
			end
			for _, s in H.Stars do
				s.Fader:Apply(h)
				W:put(s.Scale, "Scale", px(VH.StarS.v))
				W:put(s.Inst, "Rotation", px(s.Rot + VH.StarR.v))
				W:put(s.Inst, "Position", s.Base or s.Rest)
			end
			local f = math.clamp(VH.Lines.v, 0, 1)
			if H.Under ~= nil and H.UnderSize ~= nil then
				-- the underline grows from its centre (AnchorPoint 0.5) and fades in (M1)
				H.UnderFader:Apply(h * VH.UnderA.v)
				local us = H.UnderSize :: UDim2
				W:put(H.Under, "Size", UDim2.new(us.X.Scale * f, px(us.X.Offset * f), us.Y.Scale, us.Y.Offset))
			end
			for _, l in H.Lines do
				l.Fader:Apply(h)
				local left = l.FitLeft or l.Left
				local fullW = l.FitW or l.W
				local w = fullW * f
				local x = if l.Inner then left + fullW - w else left
				W:put(l.Inst, "Size", UDim2.new(0, px(w), l.Size.Y.Scale, l.Size.Y.Offset))
				W:put(l.Inst, "Position", UDim2.new(0, px(x + l.Inst.AnchorPoint.X * w), l.Rest.Y.Scale, l.Rest.Y.Offset))
				W:put(l.Inst, "Visible", w > 0.05)
			end
		end
		-- the cards
		local showSub = fit == nil or fit.Subtitles
		for _, c in cardList do
			local a = c.A.v
			-- (a card stays Visible at alpha 0: UiScreens selects the pad's default under the wipe)
			W:put(c.Inst, "Position", c.RestPos + UDim2.fromOffset(0, px(c.Dy.v + c.Lift.v)))
			W:put(c.Scale, "Scale", px(c.Os.v * c.Hs.v * c.Ps.v))
			local bodyVis = a * (1 - c.BodyHide.v)
			if c.PicScale ~= nil then
				W:put(c.PicScale, "Scale", px(c.PicS.v))
			end
			if c.Body ~= nil then
				W:put(c.Body, "GroupTransparency", px(1 - (1 - c.BodyBase) * bodyVis))
			end
			c.ShadowFader:Apply(bodyVis)
			if c.Shadow ~= nil and c.ShadowRest ~= nil then
				W:put(c.Shadow, "Position", c.ShadowRest + UDim2.fromOffset(0, px(9 * c.Deep.v)))
			end
			local sel = a * c.SelA.v
			if c.Selected ~= nil then
				c.SelFader:Apply(sel)
				W:put(c.Selected, "Visible", sel > 0.002)
				W:put(c.SelScale, "Scale", px(c.SelS.v))
			end
			c.TitleFader:Apply(a * c.TitleA.v)
			W:put(c.TitleScale, "Scale", px(c.TitleS.v))
			c.SubFader:Apply(if showSub then a * c.SubA.v else 0)
			for _, chip in c.Chips do
				local ca = a * chip.A.v
				local s = c.ChipOpen.v * chip.S.v
				chip.Fader:Apply(ca)
				W:put(chip.Inst, "Visible", ca > 0.002 and s > 0.002)
				W:put(chip.Scale, "Scale", px(s * (self.PillScale or 1)))
				-- your pill pops from its centre at the card's bottom (M4)
				W:put(chip.Inst, "Position", chip.Rest)
			end
			local ra = a * c.RingA.v * (1 - c.Aside.v)
			if c.Ring ~= nil then
				c.RingFader:Apply(ra)
				W:put(c.Ring, "Visible", ra > 0.002)
			end
			if c.Shine ~= nil then
				local x = c.ShineX.v
				local on = x > -c.ShineW - 60 and x < c.W + 40
				W:put(c.Shine, "Visible", on)
				if on then
					W:put(c.Shine, "Position", UDim2.new(0, px(x + c.Shine.AnchorPoint.X * c.ShineW), c.ShineRest.Y.Scale, c.ShineRest.Y.Offset))
				end
			end
			local rays = c.Layers.Rays
			if rays ~= nil then
				W:put(rays.Inst, "Rotation", px(rays.Rot + c.Rays.v))
			end
			local gun = c.Layers.LongGun
			if gun ~= nil then
				W:put(gun.Inst, "Position", gun.Rest + UDim2.fromOffset(px(c.Gun.v), 0))
				W:put(gun.Inst, "Rotation", px(gun.Rot + c.GunR.v))
			end
			for _, pair in c.Pistols do
				W:put(pair.Layer.Inst, "Position", pair.Layer.Rest + UDim2.fromOffset(0, px(pair.Y.v)))
				W:put(pair.Layer.Inst, "Rotation", px(pair.Layer.Rot + pair.R.v))
			end
			for _, s in c.ArtSplats do
				W:put(s.Scale, "Scale", px(s.S.v))
				W:put(s.Inst, "Rotation", px(s.Rot + s.R.v))
			end
			for _, p in c.Players do
				W:put(p.Inst, "Position", p.Rest + UDim2.fromOffset(0, px(p.Dy.v)))
			end
		end
		-- the squares (M1k, M5, M10) and the row's centring
		if party ~= nil and partyRest ~= nil then
			W:put(party, "Position", partyRest + UDim2.fromOffset(px(partyDx.v), 0))
		end
		local sa = squaresA.v
		for _, sq in sqByInst do
			local a = sa * sq.A.v
			sq.Fader:Apply(a)
			local pos = sq.Inst.Position
			local y = UDim.new(sq.RestY.Scale, sq.RestY.Offset + px(sq.Dy.v))
			if pos.Y ~= y then
				sq.Inst.Position = UDim2.new(pos.X, y)
			end
			if sq.Scale ~= nil then
				W:put(sq.Scale, "Scale", px(sq.Grow.v * sq.Press.v))
			end
			if sq.Selected ~= nil then
				local sel = a * sq.SelA.v
				sq.SelFader:Apply(sel)
				W:put(sq.Selected, "Visible", sel > 0.002)
				W:put(sq.SelScale, "Scale", px(sq.SelS.v))
			end
			if sq.PlusIcon ~= nil then
				W:put(sq.PlusIcon, "Rotation", px((sq.PlusRot or 0) + sq.Rot.v))
			end
		end
		-- the X (M1l, M8)
		if closeX ~= nil and CX.Rest ~= nil then
			local a = if CX.Shown then CX.A.v else 0
			W:put(closeX, "Visible", CX.Shown and a > 0.002)
			if CX.Fader == nil then
				CX.Fader = Kit.fader(W, closeX, { Skip = { [closeScale or blank] = true } })
			end
			CX.Fader:Apply(a)
			W:put(closeX, "Position", CX.Rest + UDim2.fromOffset(px(CX.Dx.v), 0))
			W:put(closeScale, "Scale", px(CX.S.v * CX.H.v * CX.Pop.v * (CX.Touch or 1)))
		end
		-- the ink
		for _, ink in inks do
			W:put(ink.Inst, "ImageTransparency", px(1 - ink.A.v))
			W:put(ink.Scale, "Scale", px(ink.S.v))
		end
		-- E7's copy
		if fly ~= nil then
			fly.Handle:Set(Motion.ease("Linear", "In", fly.U.v), fly.A.v, fly.Ring.v)
		end
	end

	-- the SEARCHING clock (m:ss from the search's start, server time): the only thing that changes at rest
	local function tickClock()
		local c = if self.SearchCard ~= nil and not self.IsFound then cards[self.SearchCard] else nil
		if c == nil then
			return
		end
		local chip = c.Chips.Searching
		if chip == nil or chip.Clock == nil then
			return
		end
		local started = self.StartedAt
		local now = self.ServerNow
		local secs = if type(started) == "number" and type(now) == "number" then math.max(0, math.floor(now - started + 1e-6)) else 0
		-- (the text is formatted only when the whole second or the card changes)
		if secs ~= self.ClockSecs or chip ~= self.ClockChip then
			self.ClockSecs, self.ClockChip = secs, chip
			W:put(chip.Clock, "Text", Kit.elapsed(secs))
		end
	end

	local transWas = false
	frame = function(dt: number)
		local wasBusy = clock:busy()
		local hiddenClose = self.Phase == "Closing" and self.ResetPending
		clock:step(math.max(0, dt))
		-- the rollback hover's rays turn while lit (E5)
		for _, c in cardList do
			if c.Spin ~= 0 then
				c.Rays:set(c.Rays.v + c.Spin * dt)
				wasBusy = true
			end
		end
		local trans = Transitions ~= nil and type(Transitions.IsRunning) == "function" and Transitions.IsRunning(gui) == true
		-- (UiScreens' Pop / Fade write the screen's transparencies on Heartbeat while they run: ours are written every
		-- frame then, and once more after, so what is drawn is ours; reference/.../memory "Screen transitions gotcha")
		if trans or transWas then
			W.Force = true
		end
		transWas = trans
		-- (review #1) a close that just finished on a hidden screen: its values went to rest, but UiScreens' Pop out may
		-- still show the gui for a frame or two, so nothing is drawn (the next Prepare writes everything)
		local quiet = hiddenClose and self.Phase == "Hidden"
		if not quiet and (wasBusy or clock:busy() or W.Force or self.Dirty) then
			render()
		end
		W.Force = false
		self.Dirty = false
		if not quiet then
			tickClock()
		end
	end

	-- ============================================================ input
	for _, c in cardList do
		local inst = c.Inst
		table.insert(conns, inst.MouseEnter:Connect(function()
			hoverSet(c.Name, true)
		end))
		table.insert(conns, inst.MouseLeave:Connect(function()
			hoverSet(c.Name, false)
		end))
		table.insert(conns, inst.InputBegan:Connect(function(input: InputObject)
			local t = input.UserInputType
			if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
				pressCard(c.Name, "pointer")
			end
		end))
		local handle = if UiFx ~= nil then UiFx.Get(inst) else nil
		local signal = if handle ~= nil then handle.Activated else (inst :: any).Activated
		table.insert(conns, signal:Connect(function()
			if not pointerInput() then
				pressCard(c.Name, "activate")
			end
		end))
	end
	if closeX ~= nil then
		table.insert(conns, closeX.MouseEnter:Connect(function()
			hoverSet("CloseX", true)
		end))
		table.insert(conns, closeX.MouseLeave:Connect(function()
			hoverSet("CloseX", false)
		end))
		local function hit()
			if interactive() then
				startClose("x")
			end
		end
		table.insert(conns, closeX.InputBegan:Connect(function(input: InputObject)
			local t = input.UserInputType
			if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
				hit()
			end
		end))
		local handle = if UiFx ~= nil then UiFx.Get(closeX) else nil
		table.insert(conns, (if handle ~= nil then handle.Activated else (closeX :: any).Activated):Connect(hit))
	end
	if running then
		-- D3: a MOUSE click on the empty backdrop closes (a tap does nothing); empty = outside the content block
		table.insert(conns, UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if processed or input.UserInputType ~= Enum.UserInputType.MouseButton1 or not gui.Enabled or not interactive() then
				return
			end
			-- (an input's Position and AbsolutePosition share one space: both leave Roblox's top bar out)
			local q = Vector2.new(input.Position.X, input.Position.Y)
			local pos, size = content.AbsolutePosition, content.AbsoluteSize
			if q.X >= pos.X and q.X <= pos.X + size.X and q.Y >= pos.Y and q.Y <= pos.Y + size.Y then
				return
			end
			log(self.Pressed, "Backdrop:pointer")
			startClose("backdrop")
		end))
		table.insert(conns, UserInputService.LastInputTypeChanged:Connect(function()
			local before = self.Device
			if detect() ~= before then
				refit()
			end
		end))
	end
	table.insert(conns, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit))
	for _, name in { "Backdrop", "HoverStyle", "CloseX", "Copy", "ForceDevice", "UiScale", "SearchChip", "PreviewSize" } do
		table.insert(conns, gui:GetAttributeChangedSignal(name):Connect(function()
			applySwitches()
			refit()
			searchAtRest()
		end))
	end
	local Settings = if running then Kit.load(Controllers:FindFirstChild("SettingsController")) else nil
	if Settings ~= nil and Settings.Changed ~= nil then
		pcall(function()
			table.insert(conns, Settings.Changed:Connect(function(key: string)
				if key == "UiScale" then
					task.defer(refit)
				end
			end))
		end)
	end

	-- ============================================================ the controller's API
	function self.SetHeadshot(_: any, image: string)
		local shot = find(me, "Headshot")
		if shot ~= nil and shot:IsA("ImageLabel") and type(image) == "string" and image ~= "" then
			shot.Image = image
		end
	end
	function self.SetRotation(_: any, _state: any, _now: number?) end
	function self.SetVersion(_: any, _text: string) end
	function self.SetProfile(_: any, _coins: number?, _gems: number?, _level: number?) end
	function self.SetPreferred(_: any, card: string?)
		self.Preferred = if type(card) == "string" and cards[card] ~= nil then card else nil
	end

	local function feed(state: any)
		local s = if type(state) == "table" then state.State else nil
		local card = if type(state) == "table" then cardOfQueue(state.QueueId) else nil
		self.StartedAt = if type(state) == "table" and type(state.StartedAt) == "number" then state.StartedAt else nil
		if card ~= nil and SEARCHING[s] then
			applySearch(card, false)
		elseif card ~= nil and FOUND[s] then
			applySearch(card, true)
		else
			applySearch(nil, false)
		end
	end
	function self.SetMatchmaking(_: any, state: any, serverNow: number?, flags: any)
		self.Fed = true
		self.State = if type(state) == "table" then table.clone(state) else nil
		if type(serverNow) == "number" then
			self.ServerNow = serverNow
		end
		self.Flags = if type(flags) == "table" then table.clone(flags) else {}
		feed(self.State)
		-- a refused search says why above the card that was pressed (the bar is down under this screen, G6)
		local refused = self.Flags.Refused
		if type(refused) == "string" and refused ~= self.LastRefused then
			self.LastRefused = refused
			local c = cards[self.LastPressedCard or ""]
			if c ~= nil and interactive() and os.clock() - (self.PressedAt or -math.huge) < 3 then
				bubble(c.Inst, refused, true)
			end
		elseif refused == nil then
			self.LastRefused = nil
		end
		-- (no forced redraw on the 4 Hz feed: a change of search moves its chips, which redraws; the clock ticks itself)
	end
	function self.SetSearching(_: any, queueId: string?, _text: string?)
		if self.Fed then
			return -- SetMatchmaking carries the whole search
		end
		local card = cardOfQueue(queueId)
		applySearch(card, false)
	end

	function self.Reset(_: any)
		if self.Phase == "Closing" then
			-- hidden while its close plays: the close finishes (stepped here: the controller stops stepping a hidden
			-- screen), then everything rests
			self.ResetPending = true
			startTail()
			return
		end
		if (self.Phase == "Open" or self.Phase == "Opening") and self.IsFound and self.FoundAt ~= nil
			and clock.now - self.FoundAt >= T.Found.CloseAfter - 0.1 and switch("FlyIn") ~= false then
			-- G5 without the controller asking HandleBack first: the fly-in still plays (UiScreens' Pop takes the rest)
			if startClose("found") then
				self.ResetPending = true
				startTail()
				return
			end
		end
		applyRest()
		self.Phase = "Hidden"
		self.Revealed = false
		self.FocusReady = false
	end

	function self.Prepare(_: any)
		applyRest()
		applySwitches()
		refit()
		refreshParty()
		self.Phase = "Opening"
		self.Revealed = false
		self.FocusReady = false
		-- the first pose (the wipe covers the screen; the backdrop is up under it)
		BD.A:set(1)
		BD.Glow:set(0)
		-- E2 / E3: the lobby blurs under the wipe now; your squares wait for the reveal
		BD.Blur:set(0)
		BD.Blur:to(1, T.Open.Blur)
		BD.Sweep:set(0)
		VH.UnderA:set(0)
		CX.Pop:set(T.Open.CloseXPop.From)
		for _, s in splats do
			s.A:set(0)
			s.S:set(T.Open.SplatPop.From)
		end
		VH.LabelA:set(0)
		VH.LabelDy:set(T.Open.LabelDrop.From)
		VH.StarS:set(T.Open.StarPop.From)
		VH.StarR:set(T.Open.StarSpin.From)
		VH.Lines:set(T.Open.Lines.From)
		for _, c in cardList do
			c.A:set(0)
			c.Dy:set(T.Open.CardRise.From)
			c.Os:set(T.Open.CardScale.From)
			c.Rays:set(T.Open.Rays.From)
			c.Gun:set(T.Open.LongGun.From)
			c.P1:set(T.Open.Pistol.From)
			c.P2:set(T.Open.Pistol2.From)
			for _, s in c.ArtSplats do
				s.S:set(T.Open.ArtSplats.From)
			end
			for _, p in c.Players do
				p.Dy:set(T.Open.Players.From)
			end
			c.TitleA:set(0)
			c.PicS:set(T.Open.Picture.From)
			c.TitleS:set(T.Open.TitleStamp.From)
			c.SubA:set(0)
			c.ChipOpen:set(T.Open.Chip.From)
		end
		for _, sq in sqByInst do
			sq.A:set(0)
			sq.Dy:set(T.Open.SquareRise.From)
		end
		CX.A:set(0)
		CX.Dx:set(T.Open.CloseXSlide.From)
		W.Force = true
		self.Dirty = true
		frame(0)
	end

	function self.PlayEntrance(_: any)
		if self.Phase ~= "Opening" then
			return
		end
		self.Entrances += 1
		self.Revealed = true
		local O = T.Open
		BD.Glow:to(1, O.Glow)
		for j, s in splats do
			s.A:to(1, O.SplatFade, O.SplatPop.Stagger * (j - 1))
			s.S:to(1, O.SplatPop, O.SplatPop.Stagger * (j - 1))
		end
		VH.LabelA:to(1, O.LabelFade)
		VH.LabelDy:to(0, O.LabelDrop)
		VH.StarS:to(1, O.StarPop)
		VH.StarR:to(0, O.StarSpin)
		VH.Lines:to(1, O.Lines)
		VH.UnderA:to(1, O.UnderFade)
		BD.Sweep:to(1, O.Overlay)
		CX.Pop:to(1, O.CloseXPop)
		for _, c in cardList do
			local d = O.CardDelay + O.CardStagger * (c.Order - 1)
			c.A:to(1, O.CardFade, d)
			c.Dy:to(0, O.CardRise, d)
			c.Os:to(1, O.CardScale, d)
			c.Rays:to(0, O.Rays, d)
			c.Gun:to(0, O.LongGun, d)
			c.P1:to(0, O.Pistol, d)
			c.P2:to(0, O.Pistol2, d)
			for k, s in c.ArtSplats do
				s.S:to(1, O.ArtSplats, d + O.ArtSplats.Stagger * (k - 1))
			end
			for k, p in c.Players do
				p.Dy:to(0, O.Players, d + O.Players.Stagger * (k - 1))
			end
			c.TitleA:to(1, O.TitleFade, d)
			c.PicS:to(1, O.Picture, d)
			c.TitleS:to(1, O.TitleStamp, d)
			c.SubA:to(1, O.Subtitle, d)
			c.ChipOpen:to(1, O.Chip, d)
			if switch("OpenShine") ~= false then
				-- E4: one shine across the row once everything has landed
				clock:after(O.ShineDelay + O.ShineStagger * (c.Order - 1), function()
					c.ShineX:set(O.Shine.From)
					c.ShineX:to(c.W + O.Shine.ToPastRight, O.Shine)
				end)
			end
		end
		for j, sq in squares do
			local d = O.SquareDelay + O.SquareStagger * (j - 1)
			sq.A:to(1, O.SquareFade, d)
			sq.Dy:to(0, O.SquareRise, d)
		end
		CX.A:to(1, O.CloseXFade)
		CX.Dx:to(0, O.CloseXSlide)
		clock:after(O.FocusAfter, function()
			self.FocusReady = true
			-- G7 / D16: a pad's focus lands now on the default card (searched > last queued > TDM), whatever UiScreens
			-- managed to select under the wipe
			if running and self.Phase == "Opening" then
				local ok, isPad = pcall(function(): boolean
					local last = UserInputService:GetLastInputType()
					return string.sub(last.Name, 1, 7) == "Gamepad" or GuiService:IsTenFootInterface()
				end)
				if ok and isPad then
					setFocus(self:GetDefault().Name, true)
					return
				end
			end
			relight()
		end)
		clock:after(O.Total, function()
			if self.Phase == "Opening" then
				self.Phase = "Open"
				relight()
			end
		end)
		self.Dirty = true
		relight()
	end

	function self.Step(_: any, dt: number, serverNow: number?)
		if type(serverNow) == "number" then
			self.ServerNow = serverNow
		end
		frame(dt)
	end

	function self.GetDefault(_: any): GuiObject
		local card = self.SearchCard or self.Preferred or DEFAULT_CARD
		return (cards[card] or cards[DEFAULT_CARD]).Inst
	end

	function self.Key(_: any, name: string): boolean
		if name == "Play" then
			local target = self.Lit or self.HoverName or self.FocusName
			if target == nil then
				return false
			end
			if target == "CloseX" then
				return interactive() and startClose("x")
			end
			if type(target) == "string" and cards[target] ~= nil then
				return pressCard(target, "key")
			end
			return pressSquare(sqOf(target), "key")
		elseif name == "Cancel" then
			if self.SearchCard == nil or self.IsFound or not interactive() or type(actions.Cancel) ~= "function" then
				return false
			end
			log(self.Queued, "cancel:key")
			pcall(actions.Cancel)
			return true
		end
		return false -- (Q / E / Up / Down: no sections or rows here)
	end

	function self.HandleBack(_: any): boolean
		return startClose("key")
	end

	-- kind (specs): the input that pressed, "Touch" or else a mouse / pad / key; only the backdrop cares (D3: a tap there
	-- does nothing, a mouse click closes)
	function self.Press(_: any, name: string, kind: string?): boolean
		if cards[name] ~= nil then
			return pressCard(name, "press")
		elseif name == "CloseX" then
			if not interactive() then
				return false
			end
			return startClose("x")
		elseif name == "Backdrop" then
			-- (no kind on a touch layout = a tap; kind "Mouse" closes anywhere, as the live mouse hook does)
			local fit = self.Fit
			local tap = kind == "Touch" or (kind == nil and fit ~= nil and fit.Touch == true)
			if not interactive() or tap then
				log(self.Pressed, "Backdrop:" .. (if tap then "touch" else "mouse") .. ":ignored")
				return false
			end
			return startClose("backdrop")
		end
		local sq = squareNamed(name)
		if sq ~= nil then
			return pressSquare(sq, "press")
		end
		return false
	end

	function self.Hover(_: any, name: string?)
		self.HoverName = targetOf(name)
		relight()
	end

	function self.Focus(_: any, name: string?): boolean
		local target = targetOf(name)
		if name ~= nil and target == nil then
			return false
		end
		setFocus(target, true)
		return true
	end

	function self.SetDevice(_: any, kind: string?): string
		self.Forced = kind
		refit()
		return self.Device
	end

	function self.Refit(_: any)
		refit()
	end

	-- Edit previews / specs: a party without PartyController (PartyRow reads LocalPlayer, which Edit lacks). members =
	-- { { UserId, Leader? } } with you first; your squares follow PartyRow's rules (heads, the crown, "+" until 4).
	function self.SetParty(_: any, members: { any }, mine: number?)
		self.Members = members
		if type(mine) == "number" then
			self.MyUserId = mine
		end
		setRow(members)
		for _, sq in sqByInst do
			sq.A:set(1)
			sq.Dy:set(0)
		end
		self.Dirty = true
	end

	function self.Inspect(_: any): { [string]: any }
		local fit = self.Fit or {}
		local list = {}
		for _, c in cardList do
			local kind = chipKind(c)
			local clockText = nil
			if kind == "Searching" and c.Chips.Searching ~= nil and c.Chips.Searching.Clock ~= nil then
				clockText = (c.Chips.Searching.Clock :: any).Text
			end
			list[c.Name] = {
				Selected = c.SelA.v,
				Chip = if kind == "Searching" then "SEARCHING" elseif kind == "Found" then "FOUND" else "NONE",
				Picture = c.PicS.v,
				Clock = clockText,
				Ring = c.RingA.v * (1 - c.Aside.v),
				Scale = c.Os.v * c.Hs.v * c.Ps.v,
				Alpha = c.A.v,
				Body = 1 - c.BodyHide.v,
				QueueId = c.QueueId,
			}
		end
		local names = {}
		local heads = 0
		for _, sq in squares do
			table.insert(names, sq.Name)
			if sq.Kind ~= "Plus" then
				heads += 1
			end
		end
		return {
			Design = SelectAMode.Design,
			Device = self.Device,
			Phase = self.Phase,
			Revealed = self.Revealed,
			Focus = nameOf(self.FocusName),
			Hover = nameOf(self.HoverName),
			Lit = nameOf(self.Lit),
			Searching = if self.SearchCard ~= nil then cards[self.SearchCard].QueueId else nil,
			SearchCard = self.SearchCard,
			Found = self.IsFound,
			Board = fit.Board,
			Content = fit.Content,
			ContentCenter = if fit.ContentCenter ~= nil then { X = fit.ContentCenter.X, Y = fit.ContentCenter.Y } else nil,
			Total = fit.Total,
			Subtitles = fit.Subtitles,
			CloseX = CX.Shown,
			CloseXScale = CX.S.v * CX.H.v * CX.Pop.v,
			CloseXTouch = CX.Touch or 1,
			PillScale = self.PillScale or 1,
			Overlay = BD.Sweep.v,
			Blur = if blur ~= nil then blur.Size else nil,
			PartyScale = if partyScale ~= nil then partyScale.Scale else nil,
			Party = { Heads = heads, Plus = plus ~= nil and plus.Visible, Squares = names, Shift = partyDx.v, Row = row ~= nil },
			Cards = list,
			Switches = {
				Backdrop = switch("Backdrop"), HoverStyle = switch("HoverStyle"), OpenShine = switch("OpenShine"),
				ClickSplat = switch("ClickSplat"), FlyIn = switch("FlyIn"), SearchChip = switch("SearchChip"),
				CloseX = switch("CloseX"), Copy = switch("Copy"), Matchmaking = switch("Matchmaking"),
			},
			Default = self:GetDefault().Name,
			Preferred = self.Preferred,
			Entrances = self.Entrances,
			Closes = self.Closes,
			CloseVia = self.CloseVia,
			Leaving = gui:GetAttribute("Leaving") == true,
			Flying = fly ~= nil,
			Inks = #inks,
			Pressed = table.clone(self.Pressed),
			Queued = table.clone(self.Queued),
			Bubbles = table.clone(self.Bubbles),
			Time = clock.now,
		}
	end

	function self.Destroy(_: any)
		self.Destroyed = true
		stopTail()
		dropFly()
		clearInks()
		for _, cn in conns do
			cn:Disconnect()
		end
		table.clear(conns)
		for _, sq in sqByInst do
			for _, cn in sq.Conns do
				cn:Disconnect()
			end
		end
		if row ~= nil then
			pcall(row.Destroy, row)
		end
		clock:clear()
		self.Phase = "Hidden"
		setLeaving(false)
		for _, inst in made do
			inst:Destroy()
		end
		for _, d in gui:GetDescendants() do
			if d:GetAttribute(Kit.RUNTIME) == true and (d:IsA("UIScale") or d.Name == "ClickSplat" or string.sub(d.Name, 1, 11) == "PartyMember") then
				d:Destroy()
			end
		end
	end

	-- ============================================================ first paint: at rest (the template's look)
	applySwitches()
	refit()
	refreshParty()
	applyRest()
	frame(0)
	return self
end

return table.freeze(SelectAMode)
