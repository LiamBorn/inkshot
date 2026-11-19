--!strict
--[[
	MapVotingScreen — the 10-second map vote after the results (designer MapVotingScreen; Documentation/
	WAVE_H.md §3.4, RotationState.Vote from Chat 31's RotationService):

	  Slots 1-6     one per option (the rest hidden): the map name, one ink splat per vote (copies of the
	                authored Vote splats, up to 8) and the count; the viewer's vote outlined in yellow, the
	                leader's count yellow; click / tap / gamepad A on a slot votes (RequestMapVote through
	                the host; shown at once, the server's MyVote confirms); votes can change until the lock
	  Title / count "Map Voting (N)" with the total, and a countdown beside it (tick sounds in the last 5 s)
	  Lock / reveal at 0 s the slots lock; when WinnerMapId arrives the winner pops, the others dim (lock cue)
	  CloseBtn      hides the panel for this vote (the vote itself stands, locks and reveals as normal); (Chat 43)
	                MatchHud then brings the lobby back (UIController.MainMenuRequested -> LobbyController) and
	                the lobby's VOTE plate reopens the panel while the vote takes ballots; a new vote starts open
	Gamepad: the slots are a 2-column grid (UiFx.LinkGrid), the first one selected when the screen opens.
	(Chat 38, user request 2026-10-04) Voter icons: every voter (RotationVoteOption.Voters, Chat 31) shows as
	the designer's vote token (Slot2.Vote1: an ink splat) in their ink, holding their round avatar headshot in
	an ink ring (the viewer's ring yellow), at a RANDOM spot in the card's free area (VoterIcons: inside the
	card, never over the map name or the count, spread out) — random per client, stable while the vote
	stands. The viewer's own icon moves at once to the card they click; clicking their voted card again
	re-rolls their icon to a new spot with a pop and the drip cue (at most every VoterIcons.Cooldown s).
	Without Voters (older servers) only the viewer's own icon shows; anonymous votes keep the generic splats.
]]

local Players = game:GetService("Players")

local NetTypes = require(game:GetService("ReplicatedStorage").Shared.Types.Net)
local Store = require(script.Parent.Parent.Store)
local Ui = require(script.Parent.Parent.Ui)
local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)
local VoteModel = require(script.Parent.Parent.Models.VoteModel)
local VoterIcons = require(script.Parent.Parent.Models.VoterIcons)

type Store = Store.Store

export type FrameInfo = { Now: number, ServerNow: number }

-- (Chat 38) one voter's icon on a card
type Token = {
	Frame: GuiObject,
	Centre: Vector2, -- card scale
	Aspect: number, -- the card aspect it was placed for
}

type SlotView = {
	Frame: GuiObject,
	Name: TextLabel?,
	Count: TextLabel?,
	Stroke: UIStroke?,
	StrokeBase: { Color: Color3, Transparency: number }?,
	Pick: TextButton,
	Handle: UiFx.ButtonHandle,
	Splats: { GuiObject },
	Dim: Frame,
	MapId: string?,
	Key: string,
	Tokens: { [number]: Token }, -- (Chat 38) by UserId
	TokenMap: string?, -- the map the tokens belong to
}

type Fields = {
	_gui: ScreenGui,
	_store: Store,
	_slots: { SlotView },
	_title: TextLabel?,
	_count: TextLabel?,
	_countdown: TextLabel?,
	_close: GuiButton?,
	_view: VoteModel.View?,
	_pending: string?,
	_pendingAt: number,
	_lastSecond: number?,
	_phase: string,
	_gridKey: string,
	_onVote: (mapId: string) -> (),
	_onClose: () -> (),
	_connections: { RBXScriptConnection },
	_tokenTemplate: GuiObject?, -- (Chat 38) the designer's vote token (Slot2.Vote1)
	_random: Random,
	_rerollAt: number?,
	_now: number,
	_userId: number?, -- specs: the viewer (Edit mode has no LocalPlayer)
}

local MapVotingScreen = {}
MapVotingScreen.__index = MapVotingScreen

export type MapVotingScreen = typeof(setmetatable({} :: Fields, MapVotingScreen))

local MAX_SPLATS = 8
local PENDING_TIMEOUT = 2
local YELLOW = Color3.fromRGB(255, 226, 64)
local GOLD = Color3.fromRGB(255, 200, 40)
local WHITE = Color3.new(1, 1, 1)

local function textLabel(parent: Instance?, name: string): TextLabel?
	local found = if parent ~= nil then parent:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("TextLabel") then found else nil
end

-- A copy of a FitLine label and its "<Name>Shadow" copy under new names.
local function copyLabel(parent: Instance, source: TextLabel?, name: string): TextLabel?
	if source == nil then
		return nil
	end
	local shadow = textLabel(parent, source.Name .. "Shadow")
	if shadow ~= nil then
		local shadowCopy = shadow:Clone()
		shadowCopy.Name = name .. "Shadow"
		shadowCopy.Parent = parent
	end
	local copy = source:Clone()
	copy.Name = name
	copy.Parent = parent
	return copy
end

local function buildSlot(frame: GuiObject, splatTemplate: GuiObject?, onPick: (slot: SlotView) -> ()): SlotView
	-- Votes as splats along the bottom of the card.
	local splats: { GuiObject } = {}
	for _, child in frame:GetChildren() do
		if child:IsA("GuiObject") and string.match(child.Name, "^Vote%d+$") then
			child.Visible = false
		end
	end
	if splatTemplate ~= nil then
		for index = 1, MAX_SPLATS do
			local splat = splatTemplate:Clone()
			splat.Name = "VoteSplat" .. index
			splat.AnchorPoint = Vector2.new(0.5, 0.5)
			splat.Size = UDim2.fromScale(0.13, 0.36)
			splat.Position = UDim2.fromScale(0.08 + (index - 1) * 0.085, 0.72)
			splat.Visible = false
			splat.Parent = frame
			table.insert(splats, splat)
		end
	end
	local name = textLabel(frame, "MapName")
	-- One line across the card (the authored box fits "Name"; real map names are longer).
	for _, label in { name, textLabel(frame, "MapNameShadow") } :: { TextLabel? } do
		if label ~= nil then
			local y = label.Position.Y.Scale
			label.AnchorPoint = Vector2.new(0, 0.5)
			label.Position = UDim2.fromScale(0.045, y)
			label.Size = UDim2.fromScale(0.72, label.Size.Y.Scale)
			label.TextXAlignment = Enum.TextXAlignment.Left
			label.TextWrapped = false
		end
	end
	local count = copyLabel(frame, name, "VoteTotal")
	if count ~= nil then
		count.AnchorPoint = Vector2.new(1, 0.5)
		count.Position = UDim2.fromScale(0.95, 0.72)
		count.Size = UDim2.fromScale(0.18, 0.34)
		count.TextXAlignment = Enum.TextXAlignment.Right
		local shadow = textLabel(frame, "VoteTotalShadow")
		if shadow ~= nil then
			shadow.AnchorPoint = count.AnchorPoint
			shadow.Position = count.Position + UDim2.fromScale(0, 0.01)
			shadow.Size = count.Size
			shadow.TextXAlignment = Enum.TextXAlignment.Right
		end
	end
	local dim = Instance.new("Frame")
	dim.Name = "Dim"
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 0.45
	dim.BorderSizePixel = 0
	dim.Size = UDim2.fromScale(1, 1)
	dim.ZIndex = 20
	dim.Visible = false
	local corner = frame:FindFirstChildOfClass("UICorner")
	if corner ~= nil then
		corner:Clone().Parent = dim
	end
	dim.Parent = frame
	local pick = Instance.new("TextButton")
	pick.Name = "Pick"
	pick.Text = ""
	pick.AutoButtonColor = false
	pick.BackgroundTransparency = 1
	pick.Size = UDim2.fromScale(1, 1)
	pick.ZIndex = 30
	pick.Parent = frame
	-- (Chat 38) no click cue of its own: _pick plays confirm (a vote) or the drip pop (a re-roll)
	local handle = UiFx.Button(pick, { HoverScale = 1, PressScale = 1, Sound = false })
	local stroke = frame:FindFirstChildOfClass("UIStroke")
	local view: SlotView = {
		Frame = frame,
		Name = name,
		Count = count,
		Stroke = stroke,
		StrokeBase = if stroke ~= nil then { Color = stroke.Color, Transparency = stroke.Transparency } else nil,
		Pick = pick,
		Handle = handle,
		Splats = splats,
		Dim = dim,
		MapId = nil,
		Key = "",
		Tokens = {},
		TokenMap = nil,
	}
	local scale = Ui.scaleOf(frame, "HudHover")
	handle.StateChanged:Connect(function(visual: string)
		local target = if visual == "Hot" then 1.035 elseif visual == "Pressed" then 0.97 else 1
		UiFx.Tween(scale, 0.12, { Scale = target })
	end)
	handle.Activated:Connect(function()
		onPick(view)
	end)
	return view
end

------------------------------------------------------------------------------------------------
-- (Chat 38) Voter icons
------------------------------------------------------------------------------------------------

local OUTLINE = Color3.fromRGB(10, 7, 18)
local NEUTRAL_INK = Color3.fromRGB(235, 235, 245)

-- The viewer's UserId (specs may set _userId: Edit mode has no LocalPlayer).
function MapVotingScreen._me(self: MapVotingScreen): number?
	if self._userId ~= nil then
		return self._userId
	end
	local player = Players.LocalPlayer
	return if player ~= nil then player.UserId else nil
end

-- A label's rect in card scale units (rendered when the card has a size, else from its properties).
local function rectIn(card: GuiObject, node: GuiObject?): VoterIcons.Rect?
	if node == nil then
		return nil
	end
	local cardSize = card.AbsoluteSize
	if cardSize.X > 1 and cardSize.Y > 1 and node.AbsoluteSize.X > 0 then
		local offset = node.AbsolutePosition - card.AbsolutePosition
		return {
			X0 = offset.X / cardSize.X,
			Y0 = offset.Y / cardSize.Y,
			X1 = (offset.X + node.AbsoluteSize.X) / cardSize.X,
			Y1 = (offset.Y + node.AbsoluteSize.Y) / cardSize.Y,
		}
	end
	local position, size, anchor = node.Position, node.Size, node.AnchorPoint
	local x0 = position.X.Scale - anchor.X * size.X.Scale
	local y0 = position.Y.Scale - anchor.Y * size.Y.Scale
	return { X0 = x0, Y0 = y0, X1 = x0 + size.X.Scale, Y1 = y0 + size.Y.Scale }
end

-- What icons must never cover on a card: the map name and the vote count.
function MapVotingScreen.blockedRects(slot: SlotView): { VoterIcons.Rect }
	local rects: { VoterIcons.Rect } = {}
	for _, node in { slot.Name, slot.Count } :: { GuiObject? } do
		local rect = rectIn(slot.Frame, node)
		if rect ~= nil then
			table.insert(rects, rect)
		end
	end
	return rects
end

local function cardAspect(card: GuiObject): number
	local size = card.AbsoluteSize
	if size.X > 1 and size.Y > 1 then
		return size.X / size.Y
	end
	return 2.75 -- the designer's card
end

function MapVotingScreen._colorOf(self: MapVotingScreen, userId: number): Color3
	for _, entry in self._store.Combatants do
		if entry.UserId == userId and entry.UserId ~= 0 then
			return self._store:InkColor(entry.Id)
		end
	end
	return NEUTRAL_INK
end

local function buildToken(template: GuiObject?, userId: number, color: Color3, mine: boolean): GuiObject
	local token: GuiObject
	if template ~= nil then
		token = template:Clone()
	else
		local frame = Instance.new("Frame")
		frame.BackgroundTransparency = 1
		token = frame
	end
	token.Name = "Voter" .. tostring(userId)
	token.AnchorPoint = Vector2.new(0.5, 0.5)
	token.Visible = true
	token.ZIndex = 5
	token:SetAttribute("HudRuntime", true)
	local splat = token:FindFirstChild("Splat")
	if splat ~= nil and splat:IsA("ImageLabel") then
		splat.Size = UDim2.fromScale(1, 1)
		splat.ImageColor3 = color
		splat.ImageTransparency = 0.05
	end
	local icon = token:FindFirstChild("Icon")
	-- the avatar headshot in an ink ring (the designer's placeholder icon stays only for test users)
	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.48)
	ring.Size = UDim2.fromScale(0.64, 0.64)
	ring.BackgroundColor3 = color
	ring.BorderSizePixel = 0
	ring.ZIndex = 6
	local ringCorner = Instance.new("UICorner")
	ringCorner.CornerRadius = UDim.new(0.5, 0)
	ringCorner.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.Color = if mine then Color3.fromRGB(255, 226, 64) else OUTLINE
	stroke.Thickness = if mine then 2.6 else 2
	stroke:SetAttribute("BaseThickness", if mine then 2.6 else 2) -- UiScale follows the screen
	stroke.Parent = ring
	local photo = Instance.new("ImageLabel")
	photo.Name = "Photo"
	photo.AnchorPoint = Vector2.new(0.5, 0.5)
	photo.Position = UDim2.fromScale(0.5, 0.5)
	photo.Size = UDim2.fromScale(0.84, 0.84)
	photo.BackgroundColor3 = OUTLINE
	photo.BackgroundTransparency = 0.2
	photo.BorderSizePixel = 0
	photo.ZIndex = 7
	photo.ScaleType = Enum.ScaleType.Crop
	local photoCorner = Instance.new("UICorner")
	photoCorner.CornerRadius = UDim.new(0.5, 0)
	photoCorner.Parent = photo
	if userId > 0 then
		photo.Image = Ui.headshot(userId)
		if icon ~= nil and icon:IsA("GuiObject") then
			icon.Visible = false
		end
	elseif icon ~= nil and icon:IsA("GuiObject") then
		icon.ZIndex = 8 -- a test user (no avatar): the designer's placeholder on the ring
		icon.Parent = ring
		icon.Position = UDim2.fromScale(0.5, 0.5)
		icon.Size = UDim2.fromScale(0.6, 0.6)
	end
	photo.Parent = ring
	ring.Parent = token
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.Parent = token
	return token
end

-- A fresh random spot for `userId`'s icon on `slot` (off the name / count, away from the other icons).
function MapVotingScreen._spotFor(self: MapVotingScreen, slot: SlotView, userId: number): (Vector2, number)
	local aspect = cardAspect(slot.Frame)
	local size = VoterIcons.sizeFor(aspect)
	local others: { Vector2 } = {}
	for otherId, token in slot.Tokens do
		if otherId ~= userId then
			table.insert(others, token.Centre)
		end
	end
	local centre = VoterIcons.place(self._random, size, VoterIcons.bounds(), MapVotingScreen.blockedRects(slot), others)
	return centre, aspect
end

local function placeToken(token: Token)
	token.Frame.Position = UDim2.fromScale(token.Centre.X, token.Centre.Y)
end

function MapVotingScreen._reroll(self: MapVotingScreen, slot: SlotView)
	local userId = self:_me()
	local token = if userId ~= nil then slot.Tokens[userId] else nil
	if token == nil or not VoterIcons.canReroll(self._rerollAt, self._now) then
		return
	end
	self._rerollAt = self._now
	token.Centre, token.Aspect = self:_spotFor(slot, userId :: number)
	placeToken(token)
	token.Frame.Rotation = self._random:NextNumber(-10, 10)
	Ui.pop(token.Frame, 1.4, 0.28)
	UiFx.PlaySound(UiFx.Sounds.Drip)
end

local function dropToken(token: Token)
	local frame = token.Frame
	local scale = Ui.scaleOf(frame, "HudPop")
	if UiFx.IsReducedMotion() then
		frame:Destroy()
		return
	end
	UiFx.Tween(scale, 0.12, { Scale = 0 })
	task.delay(0.13, function()
		frame:Destroy()
	end)
end

-- Shows exactly `voters` on the slot: new ones pop in at random spots, gone ones shrink away.
function MapVotingScreen._syncTokens(self: MapVotingScreen, slot: SlotView, mapId: string, voters: { number })
	if slot.TokenMap ~= mapId then
		for _, token in slot.Tokens do
			token.Frame:Destroy()
		end
		table.clear(slot.Tokens)
		slot.TokenMap = mapId
	end
	local wanted: { [number]: boolean } = {}
	for index, userId in voters do
		if index > VoterIcons.MaxPerCard then
			break
		end
		wanted[userId] = true
	end
	for userId, token in slot.Tokens do
		if not wanted[userId] then
			slot.Tokens[userId] = nil
			dropToken(token)
		end
	end
	local me = self:_me()
	local aspect = cardAspect(slot.Frame)
	for index, userId in voters do
		if index > VoterIcons.MaxPerCard then
			break
		end
		local token = slot.Tokens[userId]
		if token == nil then
			local frame = buildToken(self._tokenTemplate, userId, self:_colorOf(userId), userId == me)
			local size = VoterIcons.sizeFor(aspect)
			frame.Size = UDim2.fromScale(size.X, size.Y)
			frame.Rotation = self._random:NextNumber(-10, 10)
			local created: Token = { Frame = frame, Centre = Vector2.new(0.5, 0.6), Aspect = aspect }
			slot.Tokens[userId] = created
			created.Centre, created.Aspect = self:_spotFor(slot, userId)
			placeToken(created)
			frame.Parent = slot.Frame
			Ui.pop(frame, 0.3, 0.3)
		elseif math.abs(token.Aspect - aspect) > 0.02 then
			-- the card's shape changed (resolution): same spot, size and bounds re-checked
			local size = VoterIcons.sizeFor(aspect)
			token.Frame.Size = UDim2.fromScale(size.X, size.Y)
			local rect = VoterIcons.rectOf(token.Centre, size)
			if not VoterIcons.inside(rect, VoterIcons.bounds()) then
				token.Centre = self:_spotFor(slot, userId)
			end
			token.Aspect = aspect
			placeToken(token)
		end
	end
end

function MapVotingScreen._pick(self: MapVotingScreen, slot: SlotView)
	local mapId = slot.MapId
	local view = self._view
	if mapId == nil or view == nil then
		return
	end
	if view.Phase == "Open" and view.MyVote == mapId then
		-- (Chat 38) the card already holds the viewer's vote: their icon jumps to a new spot
		self:_reroll(slot)
		return
	end
	if not VoteModel.canVote(view, mapId) then
		return
	end
	UiFx.PlaySound(UiFx.Sounds.Confirm)
	self._pending = mapId
	self._pendingAt = os.clock()
	self._onVote(mapId)
end

function MapVotingScreen.new(gui: ScreenGui, store: Store, onVote: (mapId: string) -> (), onClose: () -> ()): MapVotingScreen
	local root = gui:FindFirstChild("Screen") or gui
	local panel = Ui.find(root, "VotePanel")
	local fields: Fields = {
		_gui = gui,
		_store = store,
		_slots = {},
		_title = textLabel(panel, "Title"),
		_count = textLabel(panel, "VoteCount"),
		_countdown = nil,
		_close = nil,
		_view = nil,
		_pending = nil,
		_pendingAt = -math.huge,
		_lastSecond = nil,
		_phase = "",
		_gridKey = "",
		_onVote = onVote,
		_onClose = onClose,
		_connections = {},
		_tokenTemplate = nil,
		_random = Random.new(),
		_rerollAt = nil,
		_now = 0,
		_userId = nil,
	}
	local self = setmetatable(fields, MapVotingScreen)
	local slots = Ui.find(panel, "Slots")
	local splatTemplate = Ui.gui(slots, "Slot2.Vote1")
	self._tokenTemplate = splatTemplate
	for index = 1, VoteModel.MAX_OPTIONS do
		local frame = Ui.gui(slots, "Slot" .. index)
		if frame ~= nil then
			table.insert(
				self._slots,
				buildSlot(frame, splatTemplate, function(slot: SlotView)
					self:_pick(slot)
				end)
			)
		end
	end
	if panel ~= nil then
		local countdown = copyLabel(panel, self._count, "Countdown")
		if countdown ~= nil then
			countdown.Position = UDim2.new(0.8, 0, countdown.Position.Y.Scale, 0)
			local shadow = textLabel(panel, "CountdownShadow")
			if shadow ~= nil then
				shadow.Position = UDim2.new(0.8, 0, shadow.Position.Y.Scale, 0)
			end
			self._countdown = countdown
		end
	end
	if self._title ~= nil then
		UiFx.SetText(self._title :: TextLabel, "Map Voting")
	end
	local close = Ui.find(panel, "CloseBtn")
	if close ~= nil and close:IsA("GuiButton") then
		self._close = close
		local handle = UiFx.Button(close, { Sound = UiFx.Sounds.Back })
		table.insert(
			self._connections,
			(handle.Activated :: any):Connect(function()
				self._onClose()
			end)
		)
	end
	return self
end

-- The first visible slot's button (gamepad default selection).
function MapVotingScreen.GetDefaultSelection(self: MapVotingScreen): GuiObject?
	for _, slot in self._slots do
		if slot.Frame.Visible then
			return slot.Pick
		end
	end
	return nil
end

local function drawSplats(slot: SlotView, votes: number, color: Color3)
	for index, splat in slot.Splats do
		local shown = index <= votes
		if shown and not splat.Visible then
			splat.Visible = true
			Ui.pop(splat, 0.4, 0.3)
		elseif not shown then
			splat.Visible = false
		end
		local image = splat:FindFirstChild("Splat")
		if image ~= nil and image:IsA("ImageLabel") then
			image.ImageColor3 = color
		end
	end
end

function MapVotingScreen.Step(self: MapVotingScreen, frame: FrameInfo)
	self._now = frame.Now
	local rotation = self._store.Rotation
	local vote: NetTypes.RotationVote? = if rotation ~= nil then rotation.Vote else nil
	if self._pending ~= nil and (os.clock() - self._pendingAt > PENDING_TIMEOUT or (vote ~= nil and vote.MyVote == self._pending)) then
		self._pending = nil
	end
	local view = VoteModel.build(vote, frame.ServerNow, self._pending)
	self._view = view
	if view == nil then
		for _, slot in self._slots do
			slot.Frame.Visible = false
		end
		return
	end
	local me = self:_me()
	local grid: { { GuiObject } } = {}
	for index, slot in self._slots do
		local option = view.Options[index]
		slot.Frame.Visible = option ~= nil
		slot.MapId = if option ~= nil then option.MapId else nil
		if option == nil then
			self:_syncTokens(slot, "", {})
			continue
		end
		local row = math.ceil(index / 2)
		grid[row] = grid[row] or {}
		table.insert(grid[row], slot.Pick)
		-- (Chat 38) the voters' icons; votes nobody is known for keep the generic splats
		local voters = VoteModel.shownVoters(option, me, view.MyVote)
		self:_syncTokens(slot, option.MapId, voters)
		local known = if option.Voters ~= nil then #(option.Voters :: { number }) else (if option.Mine then 1 else 0)
		local anonymous = math.max(0, option.Votes - known)
		local key = string.format("%s|%d|%s|%s|%s|%s|%d", option.Name, option.Votes, tostring(option.Mine), tostring(option.Leading), tostring(option.Winner), view.Phase, anonymous)
		if key == slot.Key then
			continue
		end
		slot.Key = key
		if slot.Name ~= nil then
			UiFx.SetText(slot.Name :: TextLabel, option.Name)
		end
		if slot.Count ~= nil then
			UiFx.SetText(slot.Count :: TextLabel, if option.Votes > 0 then tostring(option.Votes) else "")
			;(slot.Count :: TextLabel).TextColor3 = if option.Leading then YELLOW else WHITE
		end
		drawSplats(slot, math.min(anonymous, MAX_SPLATS), Color3.fromRGB(235, 235, 245))
		local stroke = slot.Stroke
		local base = slot.StrokeBase
		if stroke ~= nil and base ~= nil then
			local revealed = view.Phase == "Revealed"
			stroke.Color = if option.Winner then GOLD elseif option.Mine then (if revealed then WHITE else YELLOW) else base.Color
			stroke.Transparency = if option.Winner or option.Mine then 0 else base.Transparency
		end
		slot.Dim.Visible = view.Phase == "Revealed" and not option.Winner
		slot.Handle:SetDisabled(view.Phase ~= "Open")
		if option.Winner and view.Phase == "Revealed" then
			Ui.pop(slot.Frame, 1.12, 0.45, "HudHover") -- the slot's one UIScale (hover uses it too)
		end
	end
	local gridKey = tostring(#view.Options)
	if gridKey ~= self._gridKey then
		self._gridKey = gridKey
		UiFx.LinkGrid(grid, false)
	end
	if self._count ~= nil then
		UiFx.SetText(self._count :: TextLabel, "(" .. tostring(view.Total) .. ")")
	end
	local countdown = self._countdown
	if countdown ~= nil then
		local text = if view.Phase == "Open" then tostring(view.SecondsLeft) .. "s" elseif view.Phase == "Locked" then "LOCKED" else "NEXT!"
		UiFx.SetText(countdown, text)
		countdown.TextColor3 = if view.Phase == "Open" and view.SecondsLeft <= 3 then YELLOW else WHITE
	end
	-- Sounds: a tick each second of the last five, the lock cue at the reveal.
	if view.Phase == "Open" and view.SecondsLeft <= 5 and view.SecondsLeft ~= self._lastSecond then
		self._lastSecond = view.SecondsLeft
		UiFx.PlaySound(UiFx.Sounds.VoteTick)
	end
	if view.Phase ~= self._phase then
		if view.Phase == "Revealed" or (view.Phase == "Locked" and self._phase == "Open") then
			UiFx.PlaySound(UiFx.Sounds.VoteLock)
		end
		self._phase = view.Phase
	end
end

function MapVotingScreen.Reset(self: MapVotingScreen)
	self._pending = nil
	self._lastSecond = nil
	self._phase = ""
	self._gridKey = ""
	self._rerollAt = nil
	for _, slot in self._slots do
		slot.Key = ""
		-- (Chat 38) a new vote: icons start over
		for _, token in slot.Tokens do
			token.Frame:Destroy()
		end
		table.clear(slot.Tokens)
		slot.TokenMap = nil
	end
end

function MapVotingScreen.Inspect(self: MapVotingScreen): { [string]: any }
	local view = self._view
	if view == nil then
		return { Open = false }
	end
	local options: { string } = {}
	for _, option in view.Options do
		table.insert(
			options,
			string.format("%s=%d%s%s", option.MapId, option.Votes, if option.Mine then " (mine)" else "", if option.Winner then " (winner)" else "")
		)
	end
	-- (Chat 38) the voter icons per card: "UserId@x,y" in card scale
	local icons: { [string]: { string } } = {}
	for _, slot in self._slots do
		if slot.TokenMap ~= nil and slot.TokenMap ~= "" then
			local list: { string } = {}
			for userId, token in slot.Tokens do
				table.insert(list, string.format("%d@%.2f,%.2f", userId, token.Centre.X, token.Centre.Y))
			end
			table.sort(list)
			icons[slot.TokenMap :: string] = list
		end
	end
	return {
		Open = true,
		Phase = view.Phase,
		SecondsLeft = view.SecondsLeft,
		Total = view.Total,
		MyVote = view.MyVote,
		Winner = view.WinnerMapId,
		Options = options,
		Countdown = if self._countdown ~= nil then (self._countdown :: TextLabel).Text else nil,
		Icons = icons,
	}
end

-- (Chat 38, Studio previews / live checks) a click on the card of `mapId` (vote or re-roll).
function MapVotingScreen.Click(self: MapVotingScreen, mapId: string): boolean
	for _, slot in self._slots do
		if slot.MapId == mapId and slot.Frame.Visible then
			self:_pick(slot)
			return true
		end
	end
	return false
end

function MapVotingScreen.Destroy(self: MapVotingScreen)
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
end

return MapVotingScreen
