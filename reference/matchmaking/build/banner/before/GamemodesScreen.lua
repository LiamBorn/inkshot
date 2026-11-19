--!strict
--[[
	GamemodesScreen — the binder of the InkShot Gamemodes screen (LobbyHUDNew build, decision D1 ★, 2026-10-19;
	reference/lobby_hud_new/build/CONTRACT.md §2.2-2.3, record reference/gamemodes/build/CHANGES.md). It turns the
	template (StarterGui.UI.GamemodesScreen, built by reference/gamemodes/build/template_v2.lua from Figma 962:26; gui
	attribute Version = "InkShotGamemodes") into a working screen; GamemodesController feeds it and owns the outside
	world (LobbyController, SoonBubble, Net, UiScreens).

	  GamemodesScreen.bind(gui, actions) -> Binder      errors when the template lacks a part it needs
	      actions = { Join: (card: GuiButton) -> (), Soon: (button: GuiButton) -> (), Back: () -> () }
	  binder:SetRotation(state, serverNow)   the Join card's live strip (GamemodesModel.strip; Net RotationState)
	  binder:SetVersion(text)                Screen.Version
	  binder:SetHeadshot(image)              Screen.Party.Me (rbxthumb AvatarHeadShot)
	  binder:Prepare()                       every entrance part waits in its first pose (hidden): the screen is up
	                                         but still under the open wipe's cover
	  binder:PlayEntrance()                  the cards land as ink splats (InkSplat Splat, staggered, 1/4 speed),
	                                         the headers stamp, the party row and BACK land after them
	  binder:Reset()                         everything at rest (the screen was hidden)
	  binder:Step(dt, serverNow?)            the one clock: hover look, entrance, the strip's countdown
	  binder:GetDefault() -> GuiObject       the Join card (gamepad default)
	  binder:Press(name) -> boolean          (specs, DevBridge) what a click on that card / BackBtn / InviteN does
	  binder:SetHover(name, on)              (specs) what UiFx's hover / gamepad selection does to a card
	  binder:Inspect() -> { ... }            binder:Destroy()
	Cards: every <Mode>Card (GamemodesModel.Cards) is a UiFx button with its own look (HoverScale / PressScale 1, no
	selection ring): hover or gamepad selection lifts it 6 design px, scales it x1.04 and turns its title the lobby's
	hover yellow; a press dips it to x0.97. The card whose Playable attribute is true (TeamDeathmatchCard) is the Join
	card: a press -> actions.Join; every other card -> actions.Soon (the "Soon!" bubble). Party.Invite1-3 -> Soon,
	BackBtn -> Back. Motion is written to Size / Position / Rotation / Visible only (never transparency: UiScreens'
	transitions restore transparencies), and a card's Rotation only while it lands (SoonBubble shakes it later).
	Owner: LobbyHUDNew build, Gamemodes session, 2026-10-19.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Client = script.Parent.Parent.Parent
local UiFx = require(Client.UI.UiFx) :: any
local InkSplat = require(Client.UI.InkSplat)
local Model = require(script.Parent.GamemodesModel)

local GamemodesScreen = {}
GamemodesScreen.Design = "InkShotGamemodes"
GamemodesScreen.RuntimeAttribute = "GamemodesRuntime" -- nothing is created at runtime today; specs check for it

local DESIGN_H = 1080

export type Actions = {
	Join: (card: GuiButton) -> (),
	Soon: (button: GuiButton) -> (),
	Back: () -> (),
}

type Card = {
	Name: string,
	ModeId: string,
	Index: number,
	Button: GuiButton,
	Playable: boolean,
	Title: TextLabel?,
	TitleColor: Color3,
	BaseSize: UDim2,
	BasePosition: UDim2,
	BaseRotation: number,
	Lift: number, -- Y scale of its parent per design px
	Hover: number,
	Target: number,
	Press: number,
	PressTarget: number,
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

	-- cards
	local cards: { Card } = {}
	local byName: { [string]: Card } = {}
	local join: Card? = nil
	for index, spec in Model.Cards do
		local button = need(screen, spec.Section .. "." .. spec.Name, "GuiButton") :: GuiButton
		local title = textOf(button:FindFirstChild("Title"))
		local card: Card = {
			Name = spec.Name,
			ModeId = if type(button:GetAttribute("ModeId")) == "string" then button:GetAttribute("ModeId") :: any else spec.ModeId,
			Index = index,
			Button = button,
			Playable = button:GetAttribute("Playable") == true,
			Title = title,
			TitleColor = if title ~= nil then title.TextColor3 else Color3.new(1, 1, 1),
			BaseSize = button.Size,
			BasePosition = button.Position,
			BaseRotation = button.Rotation,
			Lift = Model.Hover.Lift / designHeight(button.Parent :: Instance),
			Hover = 0,
			Target = 0,
			Press = 1,
			PressTarget = 1,
			Sign = if index % 2 == 0 then -1 else 1,
		}
		table.insert(cards, card)
		byName[spec.Name] = card
		if card.Playable and join == nil then
			join = card
		end
	end
	if join == nil then
		join = byName[Model.JoinCard]
		if join ~= nil then
			join.Playable = true
		end
	end
	local joinCard = join :: Card
	local live = joinCard.Button:FindFirstChild("Live")
	local liveText = if live ~= nil then textOf(live:FindFirstChild("Text")) else nil
	local joinPill = if live ~= nil then live:FindFirstChild("Join") else nil
	local joinLabel = if joinPill ~= nil then textOf(joinPill:FindFirstChild("Label")) else nil
	local chip = joinCard.Button:FindFirstChild("NowPlaying")
	local chipLabel = if chip ~= nil then textOf(chip:FindFirstChild("Label")) else nil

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

	local function note(entry: string)
		table.insert(presses, entry)
		if #presses > 20 then
			table.remove(presses, 1)
		end
	end

	local function activate(button: GuiButton)
		if destroyed then
			return
		end
		for _, card in cards do
			if card.Button == button then
				if card.Playable then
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
				card.PressTarget = if visual == "Pressed" then Model.Hover.Press else 1
			end))
		end
	end
	connect(back, nil)
	for _, invite in invites do
		connect(invite, nil)
	end

	-- the strip on the Join card
	local function refreshStrip()
		strip = Model.strip(rotation, serverNow, catalog)
		setText(liveText, strip.Text)
		setText(chipLabel, strip.Chip)
		setText(joinLabel, Model.Texts.Join)
	end
	refreshStrip()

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
			card.Hover, card.Target, card.Press, card.PressTarget = 0, 0, 1, 1
		end
		for _, part in parts do
			apply(part, nil, true)
		end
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
			card.Press = Model.approach(card.Press, card.PressTarget, step, rate * 2)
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
		if rotation ~= nil and strip.Live then
			refreshStrip() -- the countdown
		end
	end

	function self.GetDefault(_self: any): GuiObject
		return joinCard.Button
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
		for _, card in cards do
			table.insert(list, {
				Name = card.Name,
				ModeId = card.ModeId,
				Playable = card.Playable,
				Hover = card.Hover,
				Visible = card.Button.Visible,
				Scale = if card.BaseSize.X.Scale > 0 then card.Button.Size.X.Scale / card.BaseSize.X.Scale else 1,
				TitleYellow = if card.Title ~= nil then near(card.Title.TextColor3, Model.Hover.Yellow) else false,
			})
		end
		return {
			Design = GamemodesScreen.Design,
			Join = joinCard.Name,
			Cards = list,
			Strip = { Phase = strip.Phase, Chip = strip.Chip, Text = strip.Text, Live = strip.Live },
			StripLabels = {
				Text = if liveText ~= nil then liveText.Text else nil,
				Chip = if chipLabel ~= nil then chipLabel.Text else nil,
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
	end

	return self
end

return table.freeze(GamemodesScreen)
