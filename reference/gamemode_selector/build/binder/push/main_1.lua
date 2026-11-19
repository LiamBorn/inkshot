--!strict
--[[
	GamemodesController.GamemodesSelector - the binder of the user's Figma "GamemodeSelector" (Splatoon UI > InkShot): the
	"* CLASSIC GAMEMODES *" header, the Capture the Flag / Team Deathmatch / Free For All cards and the party squares on
	the purple INSPECT backdrop (Gamemode Selector build, gs-binder, 2026-11-13; plan reference/gamemode_selector/PLAN.md,
	every * pick + round 3; contract build/CONTRACT.md S4 / S6; record build/binder/CHANGES.md). GamemodesController's
	dispatcher binds it for gui Version = "GamemodeSelector". Every motion and effect is the approved preview engine's
	(preview/gamemode.js: M1a-M11, E1, E2, E4, E6, E7, E8, E9, the S5b Selected pop) on GamemodesMotion's numbers and one
	Step-driven clock (no TweenService: specs and frozen captures are deterministic); device maths are GamemodesLayout's.

	  GamemodesSelector.bind(gui, actions) -> Binder     actions = { Queue(card, queueId), Cancel(), Join(card),
	                                                     Soon(button), Back() } (GamemodesController's)
	  binder.Design = "GamemodeSelector"   binder.StayOpen = true (G4: a click searches ON the card, the screen stays up)
	  The controller's calls: SetHeadshot(url), SetMatchmaking(state, serverNow, { Off, Refused }), SetPreferred(card?),
	  SetSearching (a fallback feed), SetRotation / SetVersion / SetProfile (quiet), Reset() (hidden: at rest; a close that
	  is playing finishes first), Prepare() (the first pose, under the wipe), PlayEntrance() (M1 from the reveal),
	  Step(dt, serverNow?), GetDefault() -> card (G7), Key(name) -> boolean (Play = the lit card / square, Cancel = stop
	  the search), Press(name) -> boolean, HandleBack() -> boolean (B / Backspace and G5: M7 / E7, then actions.Back at
	  the lobby moment), Inspect(), Destroy().
	  Specs / previews / playtests: SetDevice(kind?) ("PC" | "Console" | "Tablet" | "Phone"; nil = detect), Hover(name?),
	  Focus(name?), Press("CaptureTheFlagCard" | "TeamDeathmatchCard" | "FreeForAllCard" | "Me" | "PartyMember<n>" |
	  "InviteBtn" | "CloseX" | "Backdrop"), SetParty(members, myUserId?) (a party row without PartyController: Edit
	  previews), Refit().
	The user's rules kept here: ink only on a click, at a card's LEFT end, in its own colour (E6, 11-04); hover / focus =
	the white-outline Selected look, never a recolour or ink (D23, 11-06 PLAY); not-usable = hidden, never grey ("+" at
	4 / 4, PartyRow); nothing moves at rest (the SEARCHING clock is the only live motion); Reduce Motion is ignored.
	Switches (gui attributes, read at bind and when they change): Backdrop "Purple" | "Figma" | "Dim", HoverStyle
	"Outline" | "Lift" (the first round's lift, a rollback), OpenShine, ClickSplat, FlyIn, SearchChip, CloseX "Touch" |
	"All" | "None", Copy "Fixed" | "Figma", Matchmaking (false = the cards say Soon!), ForceDevice, UiScale.
	Owner: Gamemode Selector build, gs-binder, 2026-11-13.
]]

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Kit = require(script.SelectorKit) :: any
local Fly = require(script.SelectorFly) :: any
local Motion = require(script.Parent.GamemodesMotion) :: any
local Layout = require(script.Parent.GamemodesLayout) :: any

local Controllers: Instance = (script.Parent :: Instance).Parent :: Instance
local UiFolder: Instance? = if Controllers.Parent ~= nil then (Controllers.Parent :: Instance):FindFirstChild("UI") else nil

local GamemodesSelector = {}
GamemodesSelector.Design = "GamemodeSelector"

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
local DEDUPE = 0.6 -- s: an Activated right after a pointer press is the same press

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
function GamemodesSelector.bind(gui: ScreenGui, actions: any, env: { [string]: any }?): any
	local E: { [string]: any } = env or {}
	local find = Kit.find
	local screen: any = gui:FindFirstChild("Screen")
	local board: any = find(screen, "Board")
	local content: any = find(board, "Content")
	local cardsFrame: any = find(content, "Cards")
	if screen == nil or board == nil or content == nil or cardsFrame == nil then
		error("GamemodesSelector: the gui has no Screen.Board.Content.Cards", 2)
	end
	for _, name in CARD_ORDER do
		local c = cardsFrame:FindFirstChild(name)
		if c == nil or not c:IsA("GuiButton") then
			error("GamemodesSelector: no card " .. name, 2)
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
		Design = GamemodesSelector.Design,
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
	local bdBase = if backdrop ~= nil then backdrop.BackgroundTransparency else 1
	local bdColor = if backdrop ~= nil then backdrop.BackgroundColor3 else Color3.new(0, 0, 0)
	local boardFit = Kit.scaleOf(board, "Fit", true)
	local contentScale = Kit.scaleOf(content, "Scale", true)
	local header = find(content, "Header")
	local clickInk = find(content, "ClickInk") :: GuiObject?
	local party = find(content, "Party") :: GuiObject?
	local closeX = gui:FindFirstChild("CloseX", true) :: GuiButton?
	local glowFader = Kit.fader(W, glow)
	local figmaFader = Kit.fader(W, figma)
	local splats = {}
	for j, name in { "SplatBL", "SplatBR" } do
		local inst = find(fill, name) :: GuiObject?
		if inst ~= nil then
			splats[j] = { Inst = inst, Scale = Kit.scaleOf(inst, "Scale", true), Fader = Kit.fader(W, inst), A = clock:val(1), S = clock:val(1) }
		end
	end

	local H: any = { Parts = {} }
	if header ~= nil then
		local label = header:FindFirstChild("Label") :: GuiObject?
		H.Label = label
		H.LabelRest = if label ~= nil then label.Position else nil
		H.LabelFader = Kit.fader(W, label)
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
	local VH = { A = clock:val(1), LabelA = clock:val(1), LabelDy = clock:val(0), StarS = clock:val(1), StarR = clock:val(0), Lines = clock:val(1) }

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
			Shine = find(body, "Shine") :: GuiObject?,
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
		closeX.Selectable = false -- B closes on a pad; the X is for touch
	end
	local closeScale = Kit.scaleOf(closeX, "Scale", true)
	Kit.first(closeX, closeScale)
	local CX = { A = clock:val(1), Dx = clock:val(0), S = clock:val(1), Shown = false }
	local BD = { A = clock:val(1), Glow = clock:val(1) }
	local partyDx = clock:val(0)
	local partyRest = if party ~= nil then party.Position else nil
	local squaresA = clock:val(1)

	-- ============================================================ switches
	local function switch(name: string): any
		local defaults = { Backdrop = "Purple", HoverStyle = "Outline", OpenShine = true, ClickSplat = true, FlyIn = true,
			SearchChip = true, CloseX = "Touch", Copy = "Fixed", Matchmaking = true }
		return attr(gui, name, defaults[name])
	end
	local blur: BlurEffect? = nil
	local function applySwitches()
		local mode = switch("Backdrop")
		if fill ~= nil then
			fill.Visible = mode == "Purple"
		end
		if figma ~= nil then
			figma.Visible = mode == "Figma"
		end
		if bdGradient ~= nil then
			bdGradient.Enabled = mode == "Purple"
		end
		if backdrop ~= nil then
			backdrop.BackgroundColor3 = if mode == "Dim" then Color3.new(0, 0, 0) else bdColor
		end
		if mode == "Dim" and running and blur == nil then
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
		-- the X (D3: touch only by default), top-right of the safe area
		local mode = switch("CloseX")
		CX.Shown = closeX ~= nil and (mode == "All" or (mode == "Touch" and fit.Touch))
		if closeX ~= nil then
			closeX.AnchorPoint = Vector2.new(1, 0)
			closeX.Size = UDim2.fromOffset(fit.CloseX.Size, fit.CloseX.Size)
			CX.Rest = UDim2.new(1, -fit.CloseX.Right, 0, fit.CloseX.Top)
			if previewing and closeX.Parent == gui then
				CX.Rest = UDim2.new(0.5, size.X / 2 - fit.CloseX.Right, 0.5, -size.Y / 2 + fit.CloseX.Top)
			end
			closeX.Visible = CX.Shown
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
	local hoverSet: (name: string?, on: boolean) -> ()

	local function wireSquare(sq: any)
		local function enter()
			hoverSet(sq.Name, true)
		end
		local function leave()
			hoverSet(sq.Name, false)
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
				pressSquare(sq, "activate")
			end))
		end
	end

	local function rebuildSquares()
		if party == nil then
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
				if self.HoverName == sq.Name then
					self.HoverName = nil
				end
				if self.FocusName == sq.Name then
					self.FocusName = nil
				end
			end
		end
		table.sort(list, function(a: any, b: any): boolean
			if a.Kind == "Plus" or b.Kind == "Plus" then
				return b.Kind == "Plus" and a.Kind ~= "Plus"
			end
			local pa, pb = a.Inst.Position.X, b.Inst.Position.X
			return pa.Scale * 1000 + pa.Offset < pb.Scale * 1000 + pb.Offset
		end)
		squares = list
		-- D12: keep the row centred (0.20 s Cubic Out) as heads come and go
		local n = #list
		local target = if n > 0 then Layout.rowX(n, 0) - Layout.rowX(2, 0) else 0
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
		local pitch = plus.Position.X.Scale - me.Position.X.Scale
		local rest = me.Position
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
		local first: GuiObject? = nil
		for _, sq in squares do
			if sq.Hit ~= nil then
				first = sq.Hit
				break
			end
		end
		for i, c in cardList do
			local inst = c.Inst :: any
			inst.NextSelectionLeft = if i > 1 then cardList[i - 1].Inst else inst
			inst.NextSelectionRight = if i < #cardList then cardList[i + 1].Inst else inst
			inst.NextSelectionUp = inst
			inst.NextSelectionDown = first or inst
		end
		local hits = {}
		for _, sq in squares do
			if sq.Hit ~= nil then
				table.insert(hits, sq.Hit)
			end
		end
		local up = (cards[self.LastCard] or cards[DEFAULT_CARD]).Inst
		for i, hit in hits do
			local h = hit :: any
			h.NextSelectionLeft = if i > 1 then hits[i - 1] else h
			h.NextSelectionRight = if i < #hits then hits[i + 1] else h
			h.NextSelectionUp = up
			h.NextSelectionDown = h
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
	local function squareNamed(name: string?): any
		for _, sq in sqByInst do
			if sq.Name == name then
				return sq
			end
		end
		return nil
	end
	local function light(name: string?, on: boolean)
		if name == nil then
			return
		end
		local c = cards[name]
		if c ~= nil then
			lightCard(c, on)
			return
