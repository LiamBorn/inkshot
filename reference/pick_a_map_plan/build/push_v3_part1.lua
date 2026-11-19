-- push_v3_part1.lua (make_v3.py): replays the fork's edits on the live MapVotingScreenV2 source (Edit mode).
local stage = game.ServerStorage:FindFirstChild('ImportStage') or Instance.new('Folder')
stage.Name = 'ImportStage'; stage.Parent = game.ServerStorage
local holder = stage:FindFirstChild('PickAMapV3') or Instance.new('StringValue')
holder.Name = 'PickAMapV3'; holder.Parent = stage
local screens = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local src = screens.MapVotingScreenV2.Source
if #src ~= 104558 or sum(src) ~= 412913608 then return 'V2 changed: ' .. #src .. ' ' .. sum(src) end
local function count(s, needle) local n, at = 0, 1 while true do local i = string.find(s, needle, at, true) if not i then return n end n += 1 at = i + 1 end end
local OPS = {
{ "span", [=====[
--[[]=====], [=====[
]]]=====], [=====[
--[[
	MapVotingScreenPickAMap — the Pick A Map vote (Figma NewInkShot 2246:3225: the user's frame with the plan's ★ picks
	and Luckiest Guy; reference/pick_a_map_plan/PLAN.md §5–§8; record build/CHANGES.md). The V3 binder of
	MatchHud.Screens.MapVotingScreen: the dispatcher picks it for a ScreenGui whose Version is "PickAMap" and that has
	Screen.Board.Cards.Card1.Rest.Clip.Picture (Drafts.MapVotingScreen_V3, swapped in as StarterGui.UI.MapVotingScreen);
	MapVotingScreenV2 (InkShotVote, parked as Drafts.MapVotingScreen_V2) is the rollback: a template swap.

	A fork of MapVotingScreenV2 (2026-11-17, build/make_v3.py): the vote engine is V2's, unchanged — VoteModel +
	VoterField, the pending vote, VoteCooldown, keys 1–4, Esc / B / a tap outside close it in the lobby only, refused
	votes, the roulette, the blur + tint, the watchdog, Inspect's fields (the internal table keeps V2's name so the diff
	against V2 stays small). The look is new (PLAN §5):
	  M1 PICK A MAP fades in and drops 24 px, the underline draws out from its centre, the cards fade in, rise 46 px and
	     grow 0.94 -> 1 left -> right (0.18 + 0.07 i s);
	  M2 one card at a time wears the Selected · Legendary look (D2: the hovered / pad-focused card, else your vote): the
	     Rest and Selected plates cross-fade while the card grows x1.086 / x1.093 about its bottom-left (7.6 px up), the
	     name, tag and voters x1.085 with it (in 0.16 Cubic Out, out 0.14 Quad Out); E3 a shine sweeps it once (D18);
	  M3 press 0.93 -> 1.06 -> 1; M4–M6 the voters (V2's, white ring D7); M7 the underline is the timer: its fill opens
	     from the centre over the vote, a 120 px shine each second, the last 3 s swell x1.3 with a flash; M8 the lock pops
	     it x1.45 and it fades; M9 the roulette hops the Selected look; M10 the winner wears the Selected look, x1.06,
	     8 px up, a white glow 55 % -> 25 %; the others x0.94, dimmed 55 %; PICK A MAP shrinks away as NEXT! stamps in;
	  M12 a press after the lock or a refused vote shakes the card ±6 px; M15 the idle glint + the picture drifting in
	     its overscan; E7 REPLAY! sways. No ink (D9): the template has no Drop / Burst, so V2's droplets and goo burst
	     never draw (MapVotingScreenPickAMap.InkFx is false).
	Devices (§6): a phone (screen under 500 px tall) gets the card row at 94 % of the width and the title stepped down
	(the template's Phone UIScales); a TV (10-foot UI) gets the board x0.92; the pad hints show while a gamepad is the
	last input (B CLOSE only where the vote can close). Low graphics: no blur, drift, glint, shine or glow (V2's rule).
	API = V2's: .new(gui, store, onVote(optionId), onClose(), options?) :GetDefaultSelection() :Step({ Now, ServerNow })
	:Reset() :Inspect() :Click(id) :OnVoteAnswer(data) :Close() :Destroy(), the test hooks _press / _key / _outside;
	options add Gamepad (bool) and Device ("Phone" | "TV" | "PC") for specs. Inspect().Design stays "V2" (MatchHud's
	votePayload sends { OptionId } for it); Inspect().Look = "PickAMap" and each card's Selected (0..1).
	Owner: Pick A Map go-live, 2026-11-17 (forked from mv-screen's MapVotingScreenV2, 2026-10-22).
]]]=====] },
{ "rep", [=====[
	UserId: number?,
	PlaySound: ((cue: string, volume: number?, pitch: number?) -> ())?,]=====], [=====[
]=====], [=====[
	UserId: number?,
	PlaySound: ((cue: string, volume: number?, pitch: number?) -> ())?,
	Gamepad: boolean?, -- (PickAMap, specs) the pad hints' input (default: UserInputService's last input type)
	Device: string?, -- (PickAMap, specs) "Phone" | "TV" | "PC" (default: the screen size / GuiService)]=====] },
{ "rep", [=====[
	EnterAt: number?, -- a card whose option changed mid-vote (an admin pin) lands again from here
	PictureShown: boolean, -- false: no map picture (MapPictures has none): the card's own face shows
}]=====], [=====[
]=====], [=====[
	EnterAt: number?, -- a card whose option changed mid-vote (an admin pin) lands again from here
	PictureShown: boolean, -- false: no map picture (MapPictures has none): the card's own face shows
	-- (PickAMap) the two looks, the content, the Selected morph
	RestLook: GuiObject?,
	SelLook: GuiObject?,
	RestBox: Box, -- rest-space boxes (card px; the card's top-left = 0, 0): the looks move with the morph (M2)
	SelBox: Box,
	GlowBox: Box,
	RestGroup: FadeGroup,
	SelGroup: FadeGroup,
	Content: GuiObject?,
	Look: UIScale?,
	WinGlow: GuiObject?,
	WinGlowGroup: FadeGroup,
	Pictures: { ImageLabel }, -- the Rest picture (= Picture) and the Selected one
	SelPicturePosition: UDim2,
	SelGlint: GuiObject?,
	SelGlintPosition: UDim2,
	SelGlintGroup: FadeGroup,
	Tints: { { Image: ImageLabel, Color: Color3 } }, -- the looks' pictures (M10 dim)
	DimNow: number,
	Sel: number, -- 0..1: the Selected look now
	SelTarget: number,
	SelFrom: number,
	SelAt: number,
	ShineAt: number?, -- E3: the Selected look's shine
	ShakeAt: number?, -- M12
}]=====] },
{ "rep", [=====[
	Version: TextLabel?,
	Rests: { Rest },
}]=====], [=====[
]=====], [=====[
	Version: TextLabel?,
	Rests: { Rest },
	-- (PickAMap)
	Next: Unit?, -- NEXT! (the reveal; the Title is Label)
	Header: GuiObject?,
	BarFrame: GuiObject?, -- the underline (Track) + the timer (Fill / Shine / Flash)
	BarRest: Rest?,
	Window: UIGradient?, -- the fill's window (M7)
	TrackWindow: UIGradient?, -- the underline drawing out (M1, runtime)
	Band: UIGradient?, -- the tick shine (M7 / E2)
	Hints: GuiObject?,
	HintParts: { GuiObject },
	HintGroup: FadeGroup,
	Close: GuiObject?,
	BoardScale: UIScale?, -- a TV's x0.92 (runtime)
	Phone: { UIScale }, -- the template's Phone UIScales: Header, Cards, PadHints
	DeviceKey: string,
}]=====] },
{ "rep", [=====[
	_country: string?,
	_destroyed: boolean,
}]=====], [=====[
]=====], [=====[
	_country: string?,
	_destroyed: boolean,
	_selected: number?, -- (PickAMap) the card wearing the Selected look (D2)
	_fillKey: number?,
	_trackKey: number?,
	_hintKey: string?,
}]=====] },
{ "rep", [=====[
MapVotingScreenV2.Design = "V2"
MapVotingScreenV2.RuntimeAttribute = "MapVoteRuntime"]=====], [=====[
]=====], [=====[
MapVotingScreenV2.Design = "V2" -- (PickAMap) kept: MatchHud.votePayload sends { OptionId } for "V2"
MapVotingScreenV2.Look = "PickAMap"
MapVotingScreenV2.InkFx = false -- D9 (11-17 "no ink"): the template carries no Drop / Burst either
MapVotingScreenV2.RuntimeAttribute = "MapVoteRuntime"]=====] },
{ "rep", [=====[
local CARD = Vector2.new(393, 210) -- the design card (VoterField's card px)
local GAP = 16 -- design px between cards
local PANEL_PAD = 20 -- design px from the panel's sides to the cards
local SPLAT_PX = 77 -- a voter splat (card px)
local PLUS_AT = Vector2.new(351.5, 48.5) -- the "+N" splat's centre (card px: the card's top-right corner)]=====], [=====[
]=====], [=====[
local CARD = Vector2.new(400.3, 279.4) -- (PickAMap) the design card = the Rest plate (VoterField's card px)
local GAP = 40.6 -- design px between cards
local PANEL_PAD = 0 -- (no panel on Pick A Map)
local SPLAT_PX = 77 -- a voter splat (card px)
local PLUS_AT = Vector2.new(358, 48) -- the "+N" splat's centre (card px: the card's top-right corner)
local SEL_SX, SEL_SY, SEL_DY = 434.9 / 400.3, 305.3 / 279.4, 7.6 -- M2: the Selected plate's size about the bottom-left
local LOOK_GROW, LOOK_DY = 0.085, 3.6 -- M2: the content x1.085, 3.6 px up
local SEL_IN, SEL_OUT = 0.16, 0.14 -- s (M2: in Cubic Out, out Quad Out)
local HEADER_H = 120 -- design px: the Header frame (M1's 24 px drop is Scale of it)
local BAR_W = 625 -- design px: the underline picture (M7's 120 px shine band)
local SEL_DRIFT = Vector2.new(385.06 / 480, 264.16 / 380) -- the Selected picture drifts in the Cut (its parent)
local PICKAMAP_TAG = { X0 = 16, Y0 = 14, X1 = 90, Y1 = 50 } -- the mode tag (card px): voters keep off it
local PHONE_HEIGHT = 500 -- px: a screen under this is a phone (§6)
local PHONE_ROW_W, PHONE_ROW_X, PHONE_ROW_TOP = 1316.7, 943.05, 398.5 -- the card row (design px)
local PHONE_FILL, PHONE_TOP = 0.94, 0.296 -- the row fills 94 % of the width, its top at 29.6 % of the height
local PHONE_HEADER, PHONE_HEADER_TOP = 1.32, 0.067 -- the title steps down: x1.32 of the board, its top at 6.7 %
local TV_SCALE = 0.92 -- a TV keeps the board inside the title-safe area]=====] },
{ "rep", [=====[
local FIGMA: Authored = {
	Cards = {
		{ X = 550.5, Y = 560, W = 393, H = 210 },
		{ X = 960, Y = 560, W = 394, H = 210 },
		{ X = 1369.5, Y = 560, W = 393, H = 210 },
	},
	Panel = { X = 960, Y = 557.5, W = 1252, H = 241 },
	Bar = { X = 957, Y = 700, W = 1252, H = 20 },
	TitleTop = 383,
	BarBottom = 710,
}]=====], [=====[
]=====], [=====[
local FIGMA: Authored = { -- (PickAMap) 2246:3225's row: the Rest boxes
	Cards = {
		{ X = 502.15, Y = 538.2, W = 400.3, H = 279.4 },
		{ X = 943.05, Y = 538.2, W = 400.3, H = 279.4 },
		{ X = 1383.95, Y = 538.2, W = 400.3, H = 279.4 },
	},
	Panel = { X = 943.05, Y = 538.2, W = 1282.1, H = 279.4 },
	Bar = { X = 963.35, Y = 361.4, W = 625, H = 25 },
	TitleTop = 267,
	BarBottom = 387,
}]=====] },
{ "rep", [=====[
local function outBack(u: number, s: number): number
	local x = clamp01(u)
	return 1 + (s + 1) * (x - 1) ^ 3 + s * (x - 1) ^ 2
end]=====], [=====[
]=====], [=====[
local function outBack(u: number, s: number): number
	local x = clamp01(u)
	return 1 + (s + 1) * (x - 1) ^ 3 + s * (x - 1) ^ 2
end

-- (PickAMap) the plan's TweenInfo curves, as functions of time
local function outQuad(u: number): number
	local x = clamp01(u)
	return 1 - (1 - x) * (1 - x)
end

local function inQuad(u: number): number
	local x = clamp01(u)
	return x * x
end

local function inOutCubic(u: number): number
	local x = clamp01(u)
	return if x < 0.5 then 4 * x * x * x else 1 - (-2 * x + 2) ^ 3 / 2
end]=====] },
{ "rep", [=====[
		error("MapVotingScreenV2: the template has no " .. path, 3)]=====], [=====[
]=====], [=====[
		error("MapVotingScreenPickAMap: the template has no " .. path, 3)]=====] },
{ "rep", [=====[
		warn("[MapVotingScreenV2] callback failed: " .. tostring(err))]=====], [=====[
]=====], [=====[
		warn("[MapVotingScreenPickAMap] callback failed: " .. tostring(err))]=====] },
{ "rep", [=====[
local function toScale(box: Box, parent: Box): (UDim2, UDim2)
	local left = parent.X - parent.W / 2
	local top = parent.Y - parent.H / 2
	return UDim2.fromScale((box.X - left) / parent.W, (box.Y - top) / parent.H), UDim2.fromScale(box.W / parent.W, box.H / parent.H)
end]=====], [=====[
]=====], [=====[
local function toScale(box: Box, parent: Box): (UDim2, UDim2)
	local left = parent.X - parent.W / 2
	local top = parent.Y - parent.H / 2
	return UDim2.fromScale((box.X - left) / parent.W, (box.Y - top) / parent.H), UDim2.fromScale(box.W / parent.W, box.H / parent.H)
end

-- (PickAMap) a UIGradient window: opaque on [l, r] (0..1 across the picture), clear outside (M1 / M7).
local function windowSequence(l: number, r: number): NumberSequence
	local a, b = clamp01(l), clamp01(r)
	if b - a <= 0.002 then
		return NumberSequence.new(1)
	end
	if a <= 0.001 and b >= 0.999 then
		return NumberSequence.new(0)
	end
	local keys = { NumberSequenceKeypoint.new(0, if a <= 0.001 then 0 else 1) }
	if a > 0.001 then
		table.insert(keys, NumberSequenceKeypoint.new(math.max(a - 0.001, 0.0005), 1))
		table.insert(keys, NumberSequenceKeypoint.new(a, 0))
	end
	if b < 0.999 then
		table.insert(keys, NumberSequenceKeypoint.new(b, 0))
		table.insert(keys, NumberSequenceKeypoint.new(math.min(b + 0.001, 0.9995), 1))
	end
	table.insert(keys, NumberSequenceKeypoint.new(1, if b >= 0.999 then 0 else 1))
	return NumberSequence.new(keys)
end

-- (PickAMap) the tick shine: a soft band of width w centred at c (0..1), peaking at 1 - peak, inside [l, r] (M7 / E2).
local function bandSequence(c: number, w: number, l: number, r: number, peak: number): NumberSequence
	local a = math.max(c - w / 2, l, 0)
	local b = math.min(c + w / 2, r, 1)
	if b - a <= 0.004 or peak <= 0.005 then
		return NumberSequence.new(1)
	end
	local mid = math.clamp(c, a + 0.001, b - 0.001)
	local keys = { NumberSequenceKeypoint.new(0, 1) }
	local last = 0
	for _, pair in { { a, 1 }, { mid, 1 - peak }, { b, 1 } } do
		if pair[1] > last + 1e-4 and pair[1] < 1 - 1e-4 then
			table.insert(keys, NumberSequenceKeypoint.new(pair[1], pair[2]))
			last = pair[1]
		end
	end
	table.insert(keys, NumberSequenceKeypoint.new(1, 1))
	return NumberSequence.new(keys)
end

-- (PickAMap) M2: the Selected look's value at `t` since its last change (in 0.16 Cubic Out, out 0.14 Quad Out).
local function selValue(card: any, t: number): number
	local u = t - card.SelAt
	if card.SelTarget > card.SelFrom then
		return lerp(card.SelFrom, card.SelTarget, outCubic(u / SEL_IN))
	end
	return lerp(card.SelFrom, card.SelTarget, outQuad(u / SEL_OUT))
end]=====] },
{ "region", [=====[
local function buildCard(self: MapVotingScreenV2, frame: GuiObject, index: number, made: boolean): Card]=====], [=====[
local function layer(name: string, parent: Instance, zIndex: number): Frame]=====], [=====[
local function buildCard(self: MapVotingScreenV2, frame: GuiObject, index: number, made: boolean): Card
	-- (PickAMap) Card { Glow, Rest { Plate, Inner, Clip { Picture, Glint }, Ring, Shade, Checker, Halftone },
	-- Selected { Plate, Inner, Clip { Cut { Picture, Glint } }, Ring, Shade, Checker }, Content (Look) { MapName, ModeTag,
	-- Voters, Replay } }
	local restLook = guiAt(frame, "Rest")
	local selLook = guiAt(frame, "Selected")
	local content = guiAt(frame, "Content")
	local clip = guiAt(restLook, "Clip")
	local voters = guiAt(content, "Voters") or content or frame
	local pictureFound = find(clip, "Picture")
	local picture: ImageLabel? = if pictureFound ~= nil and pictureFound:IsA("ImageLabel") then pictureFound else nil
	local selFound = find(selLook, "Clip.Cut.Picture")
	local selPicture: ImageLabel? = if selFound ~= nil and selFound:IsA("ImageLabel") then selFound else nil
	local glint = guiAt(clip, "Glint")
	local selGlint = guiAt(selLook, "Clip.Cut.Glint")
	local winGlow = guiAt(frame, "Glow")
	local lookFound = if content ~= nil then content:FindFirstChild("Look") else nil
	-- the full-card button (CONTRACT: Pick, ZIndex on top, UiFx.Button Hover / PressScale 1: the binder animates)
	local pick = Instance.new("TextButton")
	pick.Name = "Pick"
	pick.Text = ""
	pick.AutoButtonColor = false
	pick.BackgroundTransparency = 1
	pick.BorderSizePixel = 0
	pick.AnchorPoint = Vector2.new(0.5, 0.5)
	pick.Position = UDim2.fromScale(0.5, 0.5)
	pick.Size = UDim2.fromScale(1, 1)
	pick.ZIndex = topZ(frame) + 1
	pick.Selectable = true
	mark(pick)
	pick.Parent = frame
	local handle = UiFx.Button(pick, {
		HoverScale = 1,
		PressScale = 1,
		Sound = false,
		HoverSound = false,
		DisabledSound = false,
		SelectionRing = false,
		Drips = false,
	})
	pick.SelectionImageObject = self._blank -- the hover look is the selection look (B1 / B6): here the Selected look
	local overscan = if picture ~= nil then picture:GetAttribute("Overscan") else nil
	local margin = if type(overscan) == "number" and overscan == overscan and overscan > 0 then overscan / 2 else 0
	local W, H = CARD.X, CARD.Y
	local cardBox: Box = { X = W / 2, Y = H / 2, W = W, H = H }
	local function authoredBox(object: GuiObject?): Box
		return if object ~= nil then boxIn(object, cardBox) else table.clone(cardBox)
	end
	-- a box authored in the Selected look's space (the card x SEL_SX / SEL_SY about its bottom-left, SEL_DY up) -> rest space
	local function fromSelected(b: Box): Box
		return { X = b.X / SEL_SX, Y = H - (H - b.Y - SEL_DY) / SEL_SY, W = b.W / SEL_SX, H = b.H / SEL_SY }
	end
	local tints: { { Image: ImageLabel, Color: Color3 } } = {}
	for _, look in { restLook, selLook } :: { GuiObject? } do
		if look ~= nil then
			for _, item in look:GetDescendants() do
				if item:IsA("ImageLabel") then
					table.insert(tints, { Image = item, Color = item.ImageColor3 })
				end
			end
		end
	end
	local pictures: { ImageLabel } = {}
	if picture ~= nil then
		table.insert(pictures, picture)
	end
	if selPicture ~= nil then
		table.insert(pictures, selPicture)
	end
	local card: Card = {
		Index = index,
		Frame = frame,
		Made = made,
		Rest = restOf(frame),
		Pose = poseOf(frame),
		Picture = picture,
		PictureImage = if picture ~= nil then picture.Image else "",
		PicturePose = nil, -- (PickAMap: the picture doesn't land on its own; the card fades in, M1)
		PicturePosition = if picture ~= nil then picture.Position else UDim2.fromScale(0.5, 0.5),
		PictureVisible = if picture ~= nil then picture.Visible else true,
		DriftX = math.min(DRIFT_X, margin * 0.8),
		DriftY = math.min(DRIFT_Y, margin * 0.8),
		PhaseX = (index - 1) * 2.4 + 0.3,
		PhaseY = (index - 1) * 1.7 + 1.1,
		Halftone = nil, -- (PickAMap: the halftone is cut to the window; it stays put)
		HalftonePosition = UDim2.new(),
		Glint = glint,
		GlintPosition = if glint ~= nil then glint.Position else UDim2.new(),
		GlintGroup = fadeGroup({ glint }),
		Voters = voters,
		Name = unitOf(content, "MapName"),
		Tag = unitOf(content, "ModeTag"),
		Replay = unitOf(content, "Replay"),
		Dim = nil,
		DimGroup = { Entries = {}, Alpha = 0 },
		Mine = nil,
		MineGroup = { Entries = {}, Alpha = 1 },
		Glow = nil,
		GlowGroup = { Entries = {}, Alpha = 1 },
		Focus = nil,
		FocusGroup = { Entries = {}, Alpha = 1 },
		FocusStroke = nil,
		FocusThickness = nil,
		FocusBold = false,
		Pick = pick,
		Handle = handle,
		PlusSplat = nil,
		Position = frame.Position,
		Size = frame.Size,
		Option = nil,
		Key = "",
		Hover = 0,
		HoverTarget = 0,
		HoverAt = nil,
		PressAt = nil,
		MineAlpha = 0,
		Plus = 0,
		PlusFirst = nil,
		PlusLast = nil,
		EnterAt = nil,
		PictureShown = true,
		RestLook = restLook,
		SelLook = selLook,
		RestBox = authoredBox(restLook),
		SelBox = fromSelected(authoredBox(selLook)),
		GlowBox = fromSelected(authoredBox(winGlow)),
		RestGroup = fadeGroup({ restLook }, { glint }),
		SelGroup = fadeGroup({ selLook }, { selGlint }),
		Content = content,
		Look = if lookFound ~= nil and lookFound:IsA("UIScale") then lookFound else nil,
		WinGlow = winGlow,
		WinGlowGroup = fadeGroup({ winGlow }),
		Pictures = pictures,
		SelPicturePosition = if selPicture ~= nil then selPicture.Position else UDim2.fromScale(0.5, 0.5),
		SelGlint = selGlint,
		SelGlintPosition = if selGlint ~= nil then selGlint.Position else UDim2.new(),
		SelGlintGroup = fadeGroup({ selGlint }),
		Tints = tints,
		DimNow = 0,
		Sel = 0,
		SelTarget = 0,
		SelFrom = 0,
		SelAt = -math.huge,
		ShineAt = nil,
		ShakeAt = nil,
	}
	table.insert(self._connections, (handle.StateChanged :: any):Connect(function(visual: string)
		self:_hoverChanged(card, visual)
	end))
	table.insert(self._connections, (handle.Activated :: any):Connect(function()
		self:_activate(card.Index)
	end))
	return card
end

]=====] },
{ "region", [=====[
	local screen = need(gui, "Screen")]=====], [=====[
	-- copies of the parts to clone, made now: no screen transition runs at bind, so they hold the authored values]=====], [=====[
	local screen = need(gui, "Screen")
	local board = need(screen, "Board")
	local holder = need(board, "Cards")
	local card1 = need(holder, "Card1")
	need(card1, "Rest.Clip.Picture")
	local templates = guiAt(screen, "Templates") or guiAt(board, "Templates")
	local designW = gui:GetAttribute("DesignWidth")
	local designH = gui:GetAttribute("DesignHeight")
	local boardBox: Box = {
		X = (if type(designW) == "number" then designW else 1920) / 2,
		Y = (if type(designH) == "number" then designH else 1080) / 2,
		W = if type(designW) == "number" then designW else 1920,
		H = if type(designH) == "number" then designH else 1080,
	}
	local holderBox = boxIn(holder, boardBox)
	-- the drawn layout (board px)
	local authored: Authored = { Cards = {}, Panel = FIGMA.Panel, Bar = FIGMA.Bar, TitleTop = FIGMA.TitleTop, BarBottom = FIGMA.BarBottom }
	for index = 1, 3 do
		local frame = guiAt(holder, "Card" .. index)
		table.insert(authored.Cards, if frame ~= nil then boxIn(frame, holderBox) else FIGMA.Cards[index])
	end
	local header = guiAt(board, "Header")
	if header ~= nil then
		local box = boxIn(header, boardBox)
		authored.TitleTop = box.Y - box.H / 2
		authored.BarBottom = box.Y + box.H / 2
	end
	local blank = Instance.new("Frame")
	blank.Name = "NoSelection"
	blank.BackgroundTransparency = 1
	blank.BorderSizePixel = 0
	blank.Size = UDim2.fromScale(0, 0)
	mark(blank)
	local barFrame = guiAt(header, "Bar")
	local track = guiAt(barFrame, "Track")
	local fill = guiAt(barFrame, "Fill")
	local shine = guiAt(barFrame, "Shine")
	local flash = guiAt(barFrame, "Flash")
	local function gradientOf(object: GuiObject?, name: string): UIGradient?
		local found = if object ~= nil then object:FindFirstChild(name) else nil
		return if found ~= nil and found:IsA("UIGradient") then found else nil
	end
	local trackWindow: UIGradient? = nil
	if track ~= nil then
		local opening = Instance.new("UIGradient")
		opening.Name = "Opening"
		opening.Transparency = NumberSequence.new(1)
		mark(opening)
		opening.Parent = track
		trackWindow = opening
	end
	local hints = guiAt(board, "PadHints")
	local hintParts: { GuiObject } = {}
	for _, name in { "Vote", "Choose", "Close" } do
		local part = guiAt(hints, name)
		if part ~= nil then
			table.insert(hintParts, part)
		end
	end
	local phoneScales: { UIScale } = {}
	for _, group in { header, holder, hints } :: { GuiObject? } do
		local found = if group ~= nil then group:FindFirstChild("Phone") else nil
		if found ~= nil and found:IsA("UIScale") then
			table.insert(phoneScales, found)
		end
	end
	local boardScale = Instance.new("UIScale")
	boardScale.Name = "Safe"
	mark(boardScale)
	boardScale.Parent = board
	local versionFound = find(board, "Version")
	local rests: { Rest } = {}
	for _, object in { header, barFrame, holder, hints, guiAt(board, "Tint"), guiAt(screen, "Tint") } :: { GuiObject? } do
		if object ~= nil then
			table.insert(rests, restOf(object))
		end
	end
	for _, part in hintParts do
		table.insert(rests, restOf(part))
	end
	local parts: Parts = {
		Screen = screen,
		Board = board,
		Tint = guiAt(screen, "Tint") or guiAt(board, "Tint"),
		Title = guiAt(header, "Title"),
		Label = unitOf(header, "Title"),
		StarL = nil,
		StarR = nil,
		StarLPose = nil,
		StarRPose = nil,
		StarLRest = nil,
		StarRRest = nil,
		SparkleL = nil,
		SparkleR = nil,
		SparkleLPose = nil,
		SparkleRPose = nil,
		SparkleLRest = nil,
		SparkleRRest = nil,
		SparkleLScale = 0,
		SparkleRScale = 0,
		LineL = nil,
		LineR = nil,
		LineLRest = nil,
		LineRRest = nil,
		Panel = nil,
		Bar = nil, -- (V2's board-level bar; Pick A Map's underline is Header.Bar = BarFrame, it keeps its width)
		Track = track,
		TrackRest = if track ~= nil then restOf(track) else nil,
		TrackGroup = fadeGroup({ track }),
		Fill = fill,
		FillRest = if fill ~= nil then restOf(fill) else nil,
		FillGroup = fadeGroup({ fill }),
		Shine = shine,
		ShineGroup = fadeGroup({ shine }),
		Flash = flash,
		FlashGroup = { Entries = if flash ~= nil then { { Instance = flash :: any, Property = "ImageTransparency", Base = 0 } } else {}, Alpha = 0 } :: FadeGroup,
		Holder = holder,
		Version = if versionFound ~= nil and versionFound:IsA("TextLabel") then versionFound else nil,
		Rests = rests,
		Next = unitOf(header, "Next"),
		Header = header,
		BarFrame = barFrame,
		BarRest = if barFrame ~= nil then restOf(barFrame) else nil,
		Window = gradientOf(fill, "Window"),
		TrackWindow = trackWindow,
		Band = gradientOf(shine, "Band"),
		Hints = hints,
		HintParts = hintParts,
		HintGroup = fadeGroup({ hints }),
		Close = guiAt(hints, "Close"),
		BoardScale = boardScale,
		Phone = phoneScales,
		DeviceKey = "",
	}
]=====] },
}
for n, op in OPS do
	local kind, a, b, new = op[1], op[2], op[3], op[4]
	if kind == 'rep' then
		if count(src, a) ~= 1 then return 'op ' .. n .. ': rep anchor found ' .. count(src, a) .. ' times' end
		local i = string.find(src, a, 1, true)
		src = string.sub(src, 1, i - 1) .. new .. string.sub(src, i + #a)
	elseif kind == 'region' then
		if count(src, a) ~= 1 then return 'op ' .. n .. ': region start found ' .. count(src, a) .. ' times' end
		local i = string.find(src, a, 1, true)
		local j = string.find(src, b, i + #a, true)
		if not j then return 'op ' .. n .. ': region end missing' end
		src = string.sub(src, 1, i - 1) .. new .. string.sub(src, j)
	elseif kind == 'span' then
		local i = string.find(src, a, 1, true)
		local j = string.find(src, b, i, true)
		src = string.sub(src, 1, i - 1) .. new .. string.sub(src, j + #b)
	end
end
holder.Value = src
return 'push_v3_part1.lua ok: ' .. #src .. ' bytes, sum ' .. sum(src)
