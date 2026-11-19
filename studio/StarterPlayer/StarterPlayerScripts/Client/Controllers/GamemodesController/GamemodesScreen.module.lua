--!strict
--[[
	GamemodesScreen — the binder of the InkShot Gamemodes screen (LobbyHUDNew build, decision D1 ★, 2026-10-19;
	reference/lobby_hud_new/build/CONTRACT.md §2.2-2.3, record reference/gamemodes/build/CHANGES.md). It turns the
	template (StarterGui.UI.GamemodesScreen, built by reference/gamemodes/build/template_v2.lua from Figma 962:26; gui
	attribute Version = "InkShotGamemodes") into a working screen; GamemodesController feeds it and owns the outside
	world (LobbyController, MatchmakingController, SoonBubble, Net, UiScreens).
	(2026-10-20, matchmaking build, mm-gm: reference/matchmaking/build/CONTRACT.md, notes/mm-lobby.md G4 / G6, record
	build/gm/CHANGES.md) the cards queue matchmaking playlists, the press splash, the SEARCHING chip.

	  GamemodesScreen.bind(gui, actions) -> Binder      errors when the template lacks a part it needs
	      actions = { Queue: (card: GuiButton, queueId: string) -> (), Join: (card: GuiButton) -> (),
	                  Soon: (button: GuiButton) -> (), Back: () -> () }
	  binder:SetSearching(queueId?, text?)   the searched card wears its SearchChip ("SEARCHING 0:05") and SearchGlow
	                                         (lime inner outline); nil = no card (G6)
	  binder:SetRotation(state, serverNow)   a Join card's live strip (GamemodesModel.strip; only when the template's
	                                         Playable card still has the strip parts: the matchmaking template has none)
	  binder:SetVersion(text)                Screen.Version
	  binder:SetHeadshot(image)              Screen.Party.Me (rbxthumb AvatarHeadShot)
	  binder:Prepare()                       every entrance part waits in its first pose (hidden): the screen is up
	                                         but still under the open wipe's cover
	  binder:PlayEntrance()                  the cards land as ink splats (InkSplat Splat, staggered, 1/4 speed),
	                                         the headers stamp, the party row and BACK land after them
	  binder:Reset()                         everything at rest (the screen was hidden)
	  binder:Step(dt, serverNow?)            the one clock: hover look, entrance, the press splash, the strip's countdown
	  binder:GetDefault() -> GuiObject       the 1v1 card (gamepad default, GamemodesModel.DefaultCard)
	  binder:Press(name) -> boolean          (specs, DevBridge) what a click on that card / BackBtn / InviteN does
	  binder:SetHover(name, on)              (specs) what UiFx's hover / gamepad selection does to a card
	  binder:Inspect() -> { ... }            binder:Destroy()
	Cards: every <Mode>Card (GamemodesModel.Cards) is a UiFx button with its own look (HoverScale / PressScale 1, no
	selection ring): hover or gamepad selection lifts it 6 design px, scales it x1.04 and turns its title the lobby's
	hover yellow; a press dips it to x0.97. A press on a card with a QueueId (the model's, or the template's QueueId
	attribute) while the gui attribute Matchmaking isn't false: the dip + a lime ring and 9 lime drops from its centre
	(G4) -> actions.Queue. Otherwise a card whose Playable attribute is true -> actions.Join, every other card ->
	actions.Soon (the "Soon!" bubble). Party.Invite1-3 -> Soon, BackBtn -> Back. Motion is written to Size / Position /
	Rotation / Visible only (never transparency: UiScreens' transitions restore transparencies), and a card's Rotation
	only while it lands (SoonBubble shakes it later). The splash draws on Screen.GamemodesInkFx (made at bind,
	non-Archivable, attribute GamemodesRuntime; gone at Destroy).
	Owner: LobbyHUDNew build, Gamemodes session, 2026-10-19; matchmaking build, mm-gm, 2026-10-20.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Client = script.Parent.Parent.Parent
local UiFx = require(Client.UI.UiFx) :: any
local InkSplat = require(Client.UI.InkSplat)
local Model = require(script.Parent.GamemodesModel)

local GamemodesScreen = {}
GamemodesScreen.Design = "InkShotGamemodes"
GamemodesScreen.RuntimeAttribute = "GamemodesRuntime" -- marks what the binder makes (the splash layer and ring)
GamemodesScreen.Switch = "Matchmaking" -- gui attribute: false = the queue cards say "Soon!" again (the rollback)
GamemodesScreen.InkLayer = "GamemodesInkFx"

local DESIGN_H = 1080

export type Actions = {
	Queue: ((card: GuiButton, queueId: string) -> ())?,
	Join: (card: GuiButton) -> (),
	Soon: (button: GuiButton) -> (),
	Back: () -> (),
}

type Card = {
	Name: string,
	ModeId: string,
	QueueId: string?,
	Index: number,
	Button: GuiButton,
	Playable: boolean,
	Title: TextLabel?,
	TitleColor: Color3,
	Chip: GuiObject?,
	ChipLabel: TextLabel?,
	Glow: GuiObject?,
	BaseSize: UDim2,
	BasePosition: UDim2,
	BaseRotation: number,
	Lift: number, -- Y scale of its parent per design px
	Hover: number,
	Target: number,
	Press: number,
	Held: boolean, -- UiFx shows it pressed
	PressUntil: number, -- binder clock: a queue press holds the dip until then
	Sign: number,
}

type Part = {
	Name: string,
	Frame: GuiObject,
	BaseSize: UDim2,
	BaseRotation: number,
	Preset: InkSplat.Preset,
	Delay: number, -- plan seconds after the entrance starts
	Sign: number,
	Card: Card?,
}

local function need(root: Instance, path: string, class: string): any
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		node = if node ~= nil then node:FindFirstChild(part) else nil
	end
	if node == nil or not node:IsA(class) then
		error("GamemodesScreen: the template has no " .. path .. " (" .. class .. ")", 0)
	end
	return node
end

-- the design height (px) of a part under Screen (Screen = the 1920 x 1080 board)
local function designHeight(node: Instance): number
	if node.Name == "Screen" or not node:IsA("GuiObject") then
		return DESIGN_H
	end
	local parent = node.Parent
	local h = (node :: GuiObject).Size.Y.Scale * (if parent ~= nil then designHeight(parent) else DESIGN_H)
	return if h > 0 then h else DESIGN_H
end

local function scaled(size: UDim2, k: number): UDim2
	return UDim2.new(size.X.Scale * k, size.X.Offset * k, size.Y.Scale * k, size.Y.Offset * k)
end

-- the text label of a Figma text (Frame { Shadow, Text }) or the label itself
local function textOf(node: Instance?): TextLabel?
	if node == nil then
		return nil
	end
	if node:IsA("TextLabel") then
		return node
	end
	local text = node:FindFirstChild("Text")
	return if text ~= nil and text:IsA("TextLabel") then text else nil
end

local function guiChild(root: Instance, name: string): GuiObject?
	local child = root:FindFirstChild(name)
	return if child ~= nil and child:IsA("GuiObject") then child else nil
end

local function near(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) < 0.5 / 255 and math.abs(a.G - b.G) < 0.5 / 255 and math.abs(a.B - b.B) < 0.5 / 255
end

local function setText(label: TextLabel?, text: string)
	if label ~= nil and label.Text ~= text then
		UiFx.SetText(label, text)
	end
end

local function modeCatalog(): ((string) -> string)?
	local ok, catalog = pcall(function(): any
		return require(ReplicatedStorage.Shared.Modes.ModeCatalog)
	end)
	if ok and type(catalog) == "table" and type(catalog.GetDisplayName) == "function" then
		return catalog.GetDisplayName
	end
	return nil
end

function GamemodesScreen.bind(gui: ScreenGui, actions: Actions): any
	local screen = need(gui, "Screen", "GuiObject")
	local back = need(screen, "BackBtn", "GuiButton") :: GuiButton
	local version = need(screen, "Version", "TextLabel") :: TextLabel
	local party = need(screen, "Party", "GuiObject")
	local me = need(party, "Me", "ImageLabel") :: ImageLabel
	local invites: { GuiButton } = {}
	for i = 1, 3 do
		invites[i] = need(party, "Invite" .. i, "GuiButton")
	end

	local self: any = {}
	local t = 0
	local connections: { any } = {}
	local destroyed = false
	local entranceAt: number? = nil
	local prepared = false
	local entranceEnd = 0
	local entrances = 0
	local presses: { string } = {}
	local rotation: any = nil
	local serverNow: number? = nil
	local strip: Model.Strip = Model.strip(nil, nil)
	local catalog = modeCatalog()
	local searchingId: string? = nil
	local searchingText: string? = nil

	-- cards
	local cards: { Card } = {}
	local byName: { [string]: Card } = {}
	local join: Card? = nil
	-- (2026-11-13, round 4, Remove Ranked) RankedConfig.Enabled = false: the Ranked card is hidden and not bound (gone,
	-- not greyed; the template keeps its place, so no other card moves); Destroy shows it again
	local rankedShown = type((Model :: any).rankedShown) ~= "function" or (Model :: any).rankedShown()
	local hiddenRanked: GuiButton? = nil
	for index, spec in Model.Cards do
		local button = need(screen, spec.Section .. "." .. spec.Name, "GuiButton") :: GuiButton
		if spec.ModeId == "Ranked" and not rankedShown then
			button.Visible = false
			hiddenRanked = button
			continue
		end
		local title = textOf(button:FindFirstChild("Title"))
		local queueAttribute = button:GetAttribute("QueueId")
		local chip = guiChild(button, "SearchChip")
		local card: Card = {
			Name = spec.Name,
			ModeId = if type(button:GetAttribute("ModeId")) == "string" then button:GetAttribute("ModeId") :: any else spec.ModeId,
			QueueId = if type(queueAttribute) == "string"
				then (if queueAttribute ~= "" then queueAttribute else nil)
				else spec.QueueId,
			Index = index,
			Button = button,
			Playable = button:GetAttribute("Playable") == true,
			Title = title,
			TitleColor = if title ~= nil then title.TextColor3 else Color3.new(1, 1, 1),
			Chip = chip,
			ChipLabel = if chip ~= nil then textOf(chip:FindFirstChild("Label")) else nil,
			Glow = guiChild(button, "SearchGlow"),
			BaseSize = button.Size,
			BasePosition = button.Position,
			BaseRotation = button.Rotation,
			Lift = Model.Hover.Lift / designHeight(button.Parent :: Instance),
			Hover = 0,
			Target = 0,
			Press = 1,
			Held = false,
			PressUntil = -1,
			Sign = if index % 2 == 0 then -1 else 1,
		}
		table.insert(cards, card)
		byName[spec.Name] = card
		if card.Playable and join == nil then
			join = card
		end
	end
	-- the Join card (a Playable card: none in the matchmaking template) and its live strip, if the template has one
	local joinCard = join
	local live = if joinCard ~= nil then joinCard.Button:FindFirstChild("Live") else nil
	local liveText = if live ~= nil then textOf(live:FindFirstChild("Text")) else nil
	local joinPill = if live ~= nil then live:FindFirstChild("Join") else nil
	local joinLabel = if joinPill ~= nil then textOf(joinPill:FindFirstChild("Label")) else nil
	local nowPlaying = if joinCard ~= nil then joinCard.Button:FindFirstChild("NowPlaying") else nil
	local nowPlayingLabel = if nowPlaying ~= nil then textOf(nowPlaying:FindFirstChild("Label")) else nil
	local defaultCard = byName[Model.DefaultCard] or cards[1]

	-- the entrance's parts (cards also carry their hover look)
	local parts: { Part } = {}
	local function addPart(frame: Instance?, preset: InkSplat.Preset, delay: number, sign: number, card: Card?)
		if frame == nil or not frame:IsA("GuiObject") then
			return
		end
		table.insert(parts, {
			Name = frame.Name,
			Frame = frame,
			BaseSize = frame.Size,
			BaseRotation = frame.Rotation,
			Preset = preset,
			Delay = delay,
			Sign = sign,
			Card = card,
		})
	end
	local e = Model.Entrance
	addPart(screen:FindFirstChild("CompetitiveHeader"), InkSplat.Presets.Stamp, e.Headers, 1)
	addPart(screen:FindFirstChild("ArcadeHeader"), InkSplat.Presets.Stamp, e.Headers, -1)
	for _, card in cards do
		addPart(card.Button, InkSplat.Presets.Splat, Model.cardDelay(card.Index), card.Sign, card)
	end
	addPart(party, InkSplat.Presets.Panel, e.Party, 1)
	addPart(back, InkSplat.Presets.Panel, e.Back, -1)
	for _, part in parts do
		entranceEnd = math.max(entranceEnd, InkSplat.scaled(part.Delay) + InkSplat.landEnd(part.Preset))
	end

	-- the press splash (G4): a see-through layer over the board holding the droplets and the ring, made now (never
	-- during a screen fade, whose transparency restore would catch them)
	local splash = Model.Splash
	local layer = InkSplat.layer(screen, GamemodesScreen.InkLayer, 50)
	layer:SetAttribute(GamemodesScreen.RuntimeAttribute, true)
	local spray = InkSplat.Spray.new(layer)
	local ring = Instance.new("Frame")
	ring.Name = "PressRing"
	ring.Archivable = false
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.BackgroundTransparency = 1
	ring.BorderSizePixel = 0
	ring.Active = false
	ring.Selectable = false
	ring.Visible = false
	ring.ZIndex = 2
	ring:SetAttribute(GamemodesScreen.RuntimeAttribute, true)
	local ringCorner = Instance.new("UICorner")
	ringCorner.CornerRadius = UDim.new(0.5, 0)
	ringCorner.Parent = ring
	local ringStroke = Instance.new("UIStroke")
	ringStroke.Color = splash.Color
	ringStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ringStroke.Thickness = splash.RingWidth
	pcall(function()
		(ringStroke :: any).BorderStrokePosition = (Enum :: any).BorderStrokePosition.Center
	end)
	ringStroke.Parent = ring
	ring.Parent = layer
	local ringAt: number? = nil
	local ringCentre = Vector2.zero
	local ringRadius = 0
	local ringEnd = InkSplat.burstEnd() / InkSplat.TimeScale * splash.RingSpeed -- real s
	local splashes = 0
	local lastSplash: string? = nil

	-- the droplets' clock: real seconds at the spray's speed (Spray times are InkSplat-scaled real seconds)
	local function sprayClock(): number
		return t * InkSplat.TimeScale / splash.DropSpeed
	end

	local function pixel(): number
		return math.max(screen.AbsoluteSize.Y, 1) / DESIGN_H
	end

	local function splashOn(card: Card)
		splashes += 1
		lastSplash = card.Name
		local size = card.Button.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then
			return -- not drawn (a parked copy)
		end
		local centre = card.Button.AbsolutePosition + size / 2 - layer.AbsolutePosition
		local radius = splash.RingRadius * math.min(size.X, size.Y)
		ringAt, ringCentre, ringRadius = t, centre, radius
		spray:Launch(sprayClock(), centre, radius * splash.DropRadius, splash.Color, {
			Count = splash.Drops,
			Distance = splash.Distance,
			Size = splash.Size,
			Gravity = splash.Gravity,
		})
	end

	local function stepSplash()
		spray:Step(sprayClock())
		local at = ringAt
		if at == nil then
			if ring.Visible then
				ring.Visible = false
			end
			return
		end
		local age = t - at
		if age >= ringEnd then
			ringAt = nil
			ring.Visible = false
			return
		end
		local pose = InkSplat.burst(age * InkSplat.TimeScale / splash.RingSpeed)
		local alpha = pose.Alpha
		local diameter = 2 * ringRadius * pose.Scale
		ring.Position = UDim2.fromOffset(ringCentre.X, ringCentre.Y)
		ring.Size = UDim2.fromOffset(diameter, diameter)
		ringStroke.Thickness = math.max(1, splash.RingWidth * pixel() * (0.4 + 0.6 * alpha))
		ringStroke.Transparency = 1 - alpha
		local visible = alpha > 0
		if ring.Visible ~= visible then
			ring.Visible = visible
		end
	end

	local function clearSplash()
		spray:Clear()
		ringAt = nil
		ring.Visible = false
	end

	local function note(entry: string)
		table.insert(presses, entry)
		if #presses > 20 then
			table.remove(presses, 1)
		end
	end

	local function matchmakingOn(): boolean
		return gui:GetAttribute(GamemodesScreen.Switch) ~= false
	end

	local function activate(button: GuiButton)
		if destroyed then
			return
		end
		for _, card in cards do
			if card.Button == button then
				local queue = actions.Queue
				local queueId = card.QueueId
				if queueId ~= nil and queue ~= nil and matchmakingOn() then
					note("Queue:" .. card.Name)
					card.PressUntil = t + Model.Hover.PressHold
					splashOn(card)
					queue(button, queueId)
				elseif card.Playable then
					note("Join:" .. card.Name)
					actions.Join(button)
				else
					note("Soon:" .. card.Name)
					actions.Soon(button)
				end
				return
			end
		end
		if button == back then
			note("Back")
			actions.Back()
			return
		end
		for i, invite in invites do
			if invite == button then
				note("Soon:Invite" .. i)
				actions.Soon(invite)
				return
			end
		end
	end

	-- buttons: the cards draw their own hover (UiFx scale off, no ring); BACK and the invites keep UiFx's look
	local function connect(button: GuiButton, options: any): any
		local ok, handle = pcall(UiFx.Button, button, options)
		if not ok or handle == nil then
			return nil
		end
		table.insert(connections, handle.Activated:Connect(function()
			activate(button)
		end))
		return handle
	end
	for _, card in cards do
		local handle = connect(card.Button, { HoverScale = 1, PressScale = 1, SelectionRing = false })
		if handle ~= nil and handle.StateChanged ~= nil then
			table.insert(connections, handle.StateChanged:Connect(function(visual: string)
				card.Target = if visual == "Hot" or visual == "Pressed" then 1 else 0
				card.Held = visual == "Pressed"
			end))
		end
	end
	connect(back, nil)
	for _, invite in invites do
		connect(invite, nil)
	end

	-- a Join card's strip (only a template that still has one)
	local function refreshStrip()
		strip = Model.strip(rotation, serverNow, catalog)
		setText(liveText, strip.Text)
		setText(nowPlayingLabel, strip.Chip)
		setText(joinLabel, Model.Texts.Join)
	end
	refreshStrip()

	-- the SEARCHING chip + lime outline on the searched card (G6); written to Visible and the chip's text only
	local function showSearching()
		for _, card in cards do
			local on = searchingId ~= nil and card.QueueId == searchingId
			local chip, glow = card.Chip, card.Glow
			if chip ~= nil and chip.Visible ~= on then
				chip.Visible = on
			end
			if glow ~= nil and glow.Visible ~= on then
				glow.Visible = on
			end
			if on and searchingText ~= nil then
				setText(card.ChipLabel, searchingText)
			end
		end
	end
	showSearching()

	-- one write per frame per part: entrance pose x hover look
	local function apply(part: Part, pose: InkSplat.Pose?, writeRotation: boolean)
		local p = pose or { Scale = 1, Rotation = 0, Alpha = 1 }
		local frame = part.Frame
		local card = part.Card
		local k = p.Scale
		if card ~= nil then
			k *= (1 + (Model.Hover.Scale - 1) * card.Hover) * card.Press
			local base = card.BasePosition
			local position = UDim2.new(base.X.Scale, base.X.Offset, base.Y.Scale - card.Lift * card.Hover, base.Y.Offset)
			if frame.Position ~= position then
				frame.Position = position
			end
			local title = card.Title
			if title ~= nil then
				local color = card.TitleColor:Lerp(Model.Hover.Yellow, card.Hover)
				if title.TextColor3 ~= color then
					title.TextColor3 = color
				end
			end
		end
		local size = scaled(part.BaseSize, k)
		if frame.Size ~= size then
			frame.Size = size
		end
		if writeRotation then
			local r = part.BaseRotation + p.Rotation
			if frame.Rotation ~= r then
				frame.Rotation = r
			end
		end
		local visible = p.Alpha > 0
		if frame.Visible ~= visible then
			frame.Visible = visible
		end
	end

	local function restAll()
		for _, card in cards do
			card.Hover, card.Target, card.Press, card.Held, card.PressUntil = 0, 0, 1, false, -1
		end
		for _, part in parts do
			apply(part, nil, true)
		end
		clearSplash()
	end

	function self.SetSearching(_self: any, queueId: string?, text: string?)
		searchingId = if type(queueId) == "string" and queueId ~= "" then queueId else nil
		searchingText = if searchingId ~= nil and type(text) == "string" then text else nil
		showSearching()
	end

	function self.SetRotation(_self: any, state: any, now: number?)
		rotation = state
		if now ~= nil then
			serverNow = now
		end
		refreshStrip()
	end

	function self.SetVersion(_self: any, text: string)
		if type(text) == "string" and version.Text ~= text then
			version.Text = text
		end
	end

	function self.SetHeadshot(_self: any, image: string)
		if type(image) == "string" and me.Image ~= image then
			me.Image = image
		end
	end

	local function firstPose()
		for _, part in parts do
			apply(part, InkSplat.land(0, part.Preset, part.Sign), true)
		end
	end

	function self.Prepare(_self: any)
		entranceAt = nil
		prepared = true
		firstPose()
	end

	function self.PlayEntrance(_self: any)
		prepared = false
		entranceAt = t
		entrances += 1
		firstPose()
	end

	function self.Reset(_self: any)
		entranceAt = nil
		prepared = false
		restAll()
	end

	function self.Step(_self: any, dt: number, now: number?)
		if destroyed then
			return
		end
		local step = if type(dt) == "number" and dt == dt then math.clamp(dt, 0, 0.25) else 0
		t += step
		if now ~= nil then
			serverNow = now
		end
		local rate = Model.Hover.Rate
		for _, card in cards do
			card.Hover = Model.approach(card.Hover, card.Target, step, rate)
			local pressTarget = if card.Held or t < card.PressUntil then Model.Hover.Press else 1
			card.Press = Model.approach(card.Press, pressTarget, step, rate * 2)
		end
		local started = entranceAt
		if started ~= nil then
			local age = t - started
			local landing = age < entranceEnd
			for _, part in parts do
				local pose = InkSplat.land(age - InkSplat.scaled(part.Delay), part.Preset, part.Sign)
				apply(part, if landing then pose else nil, true)
			end
			if not landing then
				entranceAt = nil -- at rest: rotations stay the cards' own from here (SoonBubble shakes them)
			end
		elseif not prepared then
			for _, part in parts do
				if part.Card ~= nil then
					apply(part, nil, false)
				end
			end
		end
		stepSplash()
		if rotation ~= nil and strip.Live then
			refreshStrip() -- the countdown
		end
	end

	function self.GetDefault(_self: any): GuiObject
		return defaultCard.Button
	end

	function self.Press(_self: any, name: string): boolean
		local target: GuiButton? = nil
		if byName[name] ~= nil then
			target = byName[name].Button
		elseif name == "BackBtn" then
			target = back
		else
			local i = tonumber(string.match(name, "^Invite(%d)$"))
			target = if i ~= nil then invites[i] else nil
		end
		if target == nil then
			return false
		end
		activate(target)
		return true
	end

	function self.SetHover(_self: any, name: string, on: boolean)
		local card = byName[name]
		if card ~= nil then
			card.Target = if on then 1 else 0
		end
	end

	function self.Inspect(_self: any): { [string]: any }
		local list = {}
		local searchedCard: string? = nil
		for _, card in cards do
			local chipShown = card.Chip ~= nil and (card.Chip :: GuiObject).Visible
			if chipShown then
				searchedCard = card.Name
			end
			table.insert(list, {
				Name = card.Name,
				ModeId = card.ModeId,
				QueueId = card.QueueId,
				Playable = card.Playable,
				Hover = card.Hover,
				Press = card.Press,
				Visible = card.Button.Visible,
				Scale = if card.BaseSize.X.Scale > 0 then card.Button.Size.X.Scale / card.BaseSize.X.Scale else 1,
				TitleYellow = if card.Title ~= nil then near(card.Title.TextColor3, Model.Hover.Yellow) else false,
				Searching = chipShown,
				Glow = card.Glow ~= nil and (card.Glow :: GuiObject).Visible,
				Chip = if card.ChipLabel ~= nil then (card.ChipLabel :: TextLabel).Text else nil,
			})
		end
		return {
			Design = GamemodesScreen.Design,
			Join = if joinCard ~= nil then joinCard.Name else nil,
			Default = defaultCard.Name,
			Matchmaking = matchmakingOn(),
			Cards = list,
			Searching = { QueueId = searchingId, Text = searchingText, Card = searchedCard },
			Splash = { Count = splashes, Last = lastSplash, Ring = ringAt ~= nil, Drops = spray:Count() },
			Strip = { Phase = strip.Phase, Chip = strip.Chip, Text = strip.Text, Live = strip.Live },
			StripLabels = {
				Text = if liveText ~= nil then liveText.Text else nil,
				Chip = if nowPlayingLabel ~= nil then nowPlayingLabel.Text else nil,
				Join = if joinLabel ~= nil then joinLabel.Text else nil,
			},
			Version = version.Text,
			Headshot = me.Image,
			Entrance = { Playing = entranceAt ~= nil, Prepared = prepared, Count = entrances, Length = entranceEnd },
			Presses = table.clone(presses),
			Clock = t,
		}
	end

	function self.Destroy(_self: any)
		if destroyed then
			return
		end
		entranceAt = nil
		prepared = false
		restAll()
		destroyed = true
		for _, connection in connections do
			pcall(function()
				connection:Disconnect()
			end)
		end
		table.clear(connections)
		spray:Destroy()
		ring:Destroy()
		layer:Destroy()
		if hiddenRanked ~= nil then -- (2026-11-13, round 4, Remove Ranked) the gui as it was
			hiddenRanked.Visible = true
		end
	end

	return self
end

return table.freeze(GamemodesScreen)
