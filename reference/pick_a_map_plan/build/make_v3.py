"""Builds code/MapVotingScreenPickAMap.lua from pull/MapVotingScreenV2.lua (the live V2, checksum 412913608) — 2026-11-17.
Every edit is an exact, asserted replacement (each old text must occur once), so the fork stays a readable diff of V2:
the vote engine is V2's; the header comment, constants, card build, template lookups, title / card / bar drawing,
device layout, hints, Reset / Inspect / Destroy bits are new (PLAN.md §5 M1-M15, §6, D2-D19)."""
import re, sys
src = open("pull/MapVotingScreenV2.lua", encoding="utf-8").read()
OPS = []
def rep(old, new, count=1):
    global src
    n = src.count(old)
    assert n == count, (n, old[:120])
    src = src.replace(old, new)
    OPS.append(("rep", old, "", new))
def region(start, end, new):
    """Replace from the line starting with `start` up to (not including) the line starting with `end`."""
    global src
    i = src.index(start)
    j = src.index(end, i + len(start))
    assert src.count(start) == 1, start[:80]
    src = src[:i] + new + src[j:]
    OPS.append(("region", start, end, new))

# ---------------------------------------------------------------------------------------------------------- header
i = src.index("--[[")
j = src.index("]]", i) + 2
HEADER_OLD_END = "]]"
src = src[:i] + '''--[[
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
]]''' + src[j:]

# ---------------------------------------------------------------------------------------------------------- types
rep('''	UserId: number?,
	PlaySound: ((cue: string, volume: number?, pitch: number?) -> ())?,''', '''	UserId: number?,
	PlaySound: ((cue: string, volume: number?, pitch: number?) -> ())?,
	Gamepad: boolean?, -- (PickAMap, specs) the pad hints' input (default: UserInputService's last input type)
	Device: string?, -- (PickAMap, specs) "Phone" | "TV" | "PC" (default: the screen size / GuiService)''')
rep('''	EnterAt: number?, -- a card whose option changed mid-vote (an admin pin) lands again from here
	PictureShown: boolean, -- false: no map picture (MapPictures has none): the card's own face shows
}''', '''	EnterAt: number?, -- a card whose option changed mid-vote (an admin pin) lands again from here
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
}''')
rep('''	Version: TextLabel?,
	Rests: { Rest },
}''', '''	Version: TextLabel?,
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
}''')
rep('''	_country: string?,
	_destroyed: boolean,
}''', '''	_country: string?,
	_destroyed: boolean,
	_selected: number?, -- (PickAMap) the card wearing the Selected look (D2)
	_fillKey: number?,
	_trackKey: number?,
	_hintKey: string?,
}''')

# ---------------------------------------------------------------------------------------------------------- statics
rep('''MapVotingScreenV2.Design = "V2"
MapVotingScreenV2.RuntimeAttribute = "MapVoteRuntime"''', '''MapVotingScreenV2.Design = "V2" -- (PickAMap) kept: MatchHud.votePayload sends { OptionId } for "V2"
MapVotingScreenV2.Look = "PickAMap"
MapVotingScreenV2.InkFx = false -- D9 (11-17 "no ink"): the template carries no Drop / Burst either
MapVotingScreenV2.RuntimeAttribute = "MapVoteRuntime"''')
rep('''local CARD = Vector2.new(393, 210) -- the design card (VoterField's card px)
local GAP = 16 -- design px between cards
local PANEL_PAD = 20 -- design px from the panel's sides to the cards
local SPLAT_PX = 77 -- a voter splat (card px)
local PLUS_AT = Vector2.new(351.5, 48.5) -- the "+N" splat's centre (card px: the card's top-right corner)''', '''local CARD = Vector2.new(400.3, 279.4) -- (PickAMap) the design card = the Rest plate (VoterField's card px)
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
local TV_SCALE = 0.92 -- a TV keeps the board inside the title-safe area''')
rep('''local FIGMA: Authored = {
	Cards = {
		{ X = 550.5, Y = 560, W = 393, H = 210 },
		{ X = 960, Y = 560, W = 394, H = 210 },
		{ X = 1369.5, Y = 560, W = 393, H = 210 },
	},
	Panel = { X = 960, Y = 557.5, W = 1252, H = 241 },
	Bar = { X = 957, Y = 700, W = 1252, H = 20 },
	TitleTop = 383,
	BarBottom = 710,
}''', '''local FIGMA: Authored = { -- (PickAMap) 2246:3225's row: the Rest boxes
	Cards = {
		{ X = 502.15, Y = 538.2, W = 400.3, H = 279.4 },
		{ X = 943.05, Y = 538.2, W = 400.3, H = 279.4 },
		{ X = 1383.95, Y = 538.2, W = 400.3, H = 279.4 },
	},
	Panel = { X = 943.05, Y = 538.2, W = 1282.1, H = 279.4 },
	Bar = { X = 963.35, Y = 361.4, W = 625, H = 25 },
	TitleTop = 267,
	BarBottom = 387,
}''')
rep('''local function outBack(u: number, s: number): number
	local x = clamp01(u)
	return 1 + (s + 1) * (x - 1) ^ 3 + s * (x - 1) ^ 2
end''', '''local function outBack(u: number, s: number): number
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
end''')
rep('''		error("MapVotingScreenV2: the template has no " .. path, 3)''', '''		error("MapVotingScreenPickAMap: the template has no " .. path, 3)''')
rep('''		warn("[MapVotingScreenV2] callback failed: " .. tostring(err))''', '''		warn("[MapVotingScreenPickAMap] callback failed: " .. tostring(err))''')

# ---------------------------------------------------------------------------------------------------------- helpers (after toScale)
rep('''local function toScale(box: Box, parent: Box): (UDim2, UDim2)
	local left = parent.X - parent.W / 2
	local top = parent.Y - parent.H / 2
	return UDim2.fromScale((box.X - left) / parent.W, (box.Y - top) / parent.H), UDim2.fromScale(box.W / parent.W, box.H / parent.H)
end''', '''local function toScale(box: Box, parent: Box): (UDim2, UDim2)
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
end''')

# ---------------------------------------------------------------------------------------------------------- buildCard
region("local function buildCard(self: MapVotingScreenV2, frame: GuiObject, index: number, made: boolean): Card", "local function layer(name: string, parent: Instance, zIndex: number): Frame", '''local function buildCard(self: MapVotingScreenV2, frame: GuiObject, index: number, made: boolean): Card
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

''')

# ---------------------------------------------------------------------------------------------------------- new(): template lookups
region('''	local screen = need(gui, "Screen")''', '''	-- copies of the parts to clone, made now: no screen transition runs at bind, so they hold the authored values''', '''	local screen = need(gui, "Screen")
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
''')
rep('''		_label = "VOTING",''', '''		_label = "PICK A MAP",''')
rep('''		_country = nil,
		_destroyed = false,
	}''', '''		_country = nil,
		_destroyed = false,
		_selected = nil,
		_fillKey = nil,
		_trackKey = nil,
		_hintKey = nil,
	}''')

# ---------------------------------------------------------------------------------------------------------- input: M12 shake
rep('''	if not self:_canPress() then
		self:_sound(UiFx.Sounds.Error) -- B5: locked: nothing is sent
		return false
	end''', '''	if not self:_canPress() then
		self:_sound(UiFx.Sounds.Error) -- B5: locked: nothing is sent
		card.ShakeAt = self._t -- (PickAMap) M12
		return false
	end''')
rep('''		if matches then
			self._pending = nil
		end
	end
	self._refusedAt = self._t''', '''		if matches then
			self._pending = nil
			for _, card in self._cards do
				if card.Option ~= nil and card.Option.Id == pending then
					card.ShakeAt = self._t -- (PickAMap) M12: the refused card shakes
				end
			end
		end
	end
	self._refusedAt = self._t''')

# ---------------------------------------------------------------------------------------------------------- options: both pictures
rep('''		local image = card.Picture
		if image ~= nil and image.Image ~= picture then
			image.Image = picture
		end''', '''		for _, image in card.Pictures do -- (PickAMap) the Rest picture and the Selected one
			if image.Image ~= picture then
				image.Image = picture
			end
		end''')

# ---------------------------------------------------------------------------------------------------------- D6: names upper-case
rep('''		if card.Name ~= nil then
			setText((card.Name :: Unit).Text, option.Name)
		end''', '''		if card.Name ~= nil then
			setText((card.Name :: Unit).Text, string.upper(option.Name)) -- (PickAMap) D6: upper-case, as drawn
		end''')

# ---------------------------------------------------------------------------------------------------------- the voters' field: the new card + tag
rep('''			Size = CARD,
			Random = self._random or Random.new(),''', '''			Size = CARD,
			Tag = PICKAMAP_TAG,
			Random = self._random or Random.new(),''')

# ---------------------------------------------------------------------------------------------------------- _spray: InkFx switch
rep('''	local stash = self._stash.Drop
	if stash == nil or #drops == 0 then
		return
	end''', '''	local stash = self._stash.Drop
	if stash == nil or #drops == 0 or MapVotingScreenV2.InkFx ~= true then -- (PickAMap) D9: no ink
		return
	end''')

# ---------------------------------------------------------------------------------------------------------- _setLabel .. _cardTime: new drawing
region("function MapVotingScreenV2._setLabel(self: MapVotingScreenV2, text: string)", "function MapVotingScreenV2._roulettePick(self: MapVotingScreenV2): number?", '''function MapVotingScreenV2._setLabel(self: MapVotingScreenV2, text: string)
	self._label = text -- (PickAMap) PICK A MAP and NEXT! are two labels: _drawTitle swaps them
end

-- (PickAMap) D2: the card wearing the Selected look: the winner once revealed; the roulette's hop; the hovered / pad-focused
-- card while the vote is open; else your vote's card (one card at a time).
function MapVotingScreenV2._selectedIndex(self: MapVotingScreenV2, view: ModeView): number?
	if self._revealed and self._winnerIndex ~= nil then
		return self._winnerIndex
	end
	local hop = self:_roulettePick()
	if hop ~= nil then
		return hop
	end
	if self:_canPress() then
		for index = 1, self._count do
			local card = self._cards[index]
			if card ~= nil and card.HoverTarget > 0 and card.Option ~= nil then
				return index
			end
		end
	end
	for index, option in view.Options do
		if index <= self._count and option.Mine then
			return index
		end
	end
	return nil
end

function MapVotingScreenV2._draw(self: MapVotingScreenV2, view: ModeView, dt: number)
	local t = self._t
	local v = t - self._openedAt
	local force = t < self._forceUntil
	self:_layoutDevice()
	self._selected = self:_selectedIndex(view)
	self:_drawTitle(v)
	for index, card in self._cards do
		self:_drawCard(card, index, view, v, dt, force)
	end
	self:_drawVoters(v, force)
	self:_drawBar(view, v, force)
	self:_drawBurst(force)
	self:_drawVersion()
	self:_drawHints(v, force)
end

-- M1: PICK A MAP fades in (0.20 Quad Out) and drops 24 px (0.26 Cubic Out); M10: it shrinks to x0.8 and fades (0.12 Quad
-- In) as NEXT! stamps in (fades in 0.10 from 0.10, 1.35 -> 0.97 in 0.16 Quad Out -> 1 in 0.10). C3: one option = NEXT!.
function MapVotingScreenV2._drawTitle(self: MapVotingScreenV2, v: number)
	local p = self._p
	local t = self._t
	local force = t < self._forceUntil
	local revealAt = self._revealAt
	local rt = if self._revealed and revealAt ~= nil then t - revealAt elseif self._count < 2 then math.huge else -1
	local open = outQuad(v / 0.2)
	local title = p.Label
	if title ~= nil then
		local alpha, scale = open, 1
		if rt >= 0 then
			local u = rt / 0.12
			alpha *= 1 - inQuad(u)
			scale = lerp(1, 0.8, inQuad(u))
		end
		local drop = (1 - outCubic(v / 0.26)) * 24
		setVisible(title.Frame, alpha > 0.01)
		setAlpha(title.Group, alpha, force)
		setScale(title.Pose, scale)
		local tp = title.Position
		setPosition(title.Frame, UDim2.new(tp.X.Scale, tp.X.Offset, tp.Y.Scale - drop / HEADER_H, tp.Y.Offset))
	end
	local nxt = p.Next
	if nxt ~= nil then
		local alpha, scale = 0, 1.35
		if rt >= 0 then
			local u = rt - 0.1
			alpha = clamp01(u / 0.1) * open
			scale = if u < 0.16 then lerp(1.35, 0.97, outQuad(u / 0.16)) else lerp(0.97, 1, outCubic((u - 0.16) / 0.1))
		end
		setVisible(nxt.Frame, alpha > 0.01)
		setAlpha(nxt.Group, alpha, force)
		setScale(nxt.Pose, scale)
	end
end

''')
rep('''	return v - (0.3 + 0.12 * (index - 1))''', '''	return v - (0.18 + 0.07 * (index - 1)) -- (PickAMap) M1: 0.18 + 0.07 i''')

# ---------------------------------------------------------------------------------------------------------- _drawCard
region("function MapVotingScreenV2._drawCard(self: MapVotingScreenV2, card: Card, index: number, view: ModeView, v: number, dt: number, force: boolean)", "function MapVotingScreenV2._splatFor(self: MapVotingScreenV2, userId: number, mine: boolean): Splat?", '''function MapVotingScreenV2._drawCard(self: MapVotingScreenV2, card: Card, index: number, view: ModeView, v: number, dt: number, force: boolean)
	local option = card.Option
	if option == nil then
		setVisible(card.Frame, false)
		setVisible(card.Pick, false)
		return
	end
	setVisible(card.Pick, true)
	local t = self._t
	local low = self._low
	local holder = self._holderBox
	local W, H = CARD.X, CARD.Y
	-- M1: the card fades in (0.18 Quad Out), rises 46 px and grows 0.94 -> 1 (0.28 Cubic Out), left -> right
	local ct = self:_cardTime(card, index, v)
	local fade = outQuad(ct / 0.18)
	local grow = outCubic(ct / 0.28)
	local scale = lerp(0.94, 1, grow)
	local rise = (1 - grow) * 46
	-- M3: press
	if card.PressAt ~= nil then
		scale *= press(t - (card.PressAt :: number))
	end
	-- M10: the winner x1.06 and 8 px up (0.45 Back Out); the others x0.94 and dimmed 55 % (0.30 Cubic Out)
	local dim = 0
	local revealAt = self._revealAt
	local revealed = self._revealed and revealAt ~= nil
	local rt = if revealed then t - (revealAt :: number) else -1
	if revealed then
		if index == self._winnerIndex then
			scale *= lerp(1, 1.06, outBack(rt / 0.45, 1.70158))
			rise -= 8 * outCubic(rt / 0.45)
		else
			scale *= lerp(1, 0.94, outCubic(rt / 0.3))
			dim = 0.55 * outCubic(rt / 0.3)
		end
	end
	-- M12: a press after the lock / a refused vote: ±6 px, 3 swings in 0.24 s
	local shake = 0
	local shakeAt = card.ShakeAt
	if shakeAt ~= nil then
		local u = (t - shakeAt) / 0.24
		if u >= 0 and u < 1 then
			shake = 6 * math.sin(u * math.pi * 6) * (1 - u)
		end
	end
	-- (a card with an option stays Visible, so a gamepad selection made as the screen shows survives the entrance)
	setVisible(card.Frame, true)
	setScale(card.Pose, if fade > 0.01 then scale else 0.001)
	local base = card.Position
	setPosition(card.Frame, UDim2.new(base.X.Scale + shake / holder.W, base.X.Offset, base.Y.Scale + rise / holder.H, base.Y.Offset))
	setSize(card.Frame, card.Size)
	-- M2: the Selected look (one card at a time, D2), E3 its shine
	local target = if self._selected == index then 1 else 0
	if target ~= card.SelTarget then
		card.SelFrom = selValue(card, t)
		card.SelTarget = target
		card.SelAt = t
		if target == 1 then
			card.ShineAt = t
		end
	end
	local p = selValue(card, t)
	card.Sel = p
	local kx, ky, dy = 1 + (SEL_SX - 1) * p, 1 + (SEL_SY - 1) * p, SEL_DY * p
	local function place(object: GuiObject?, b: Box)
		if object ~= nil then
			setPosition(object, UDim2.fromScale(b.X * kx / W, (H - (H - b.Y) * ky - dy) / H))
			setSize(object, UDim2.fromScale(b.W * kx / W, b.H * ky / H))
		end
	end
	place(card.RestLook, card.RestBox)
	place(card.SelLook, card.SelBox)
	setVisible(card.RestLook, fade * (1 - p) > 0.003)
	setAlpha(card.RestGroup, fade * (1 - p), force)
	setVisible(card.SelLook, fade * p > 0.003)
	setAlpha(card.SelGroup, fade * p, force)
	-- the content (name, tag, voters, REPLAY!) grows x1.085 about the card's bottom-left, 3.6 px up
	local look = 1 + LOOK_GROW * p
	setScale(card.Look, look)
	local content = card.Content
	if content ~= nil then
		setPosition(content, UDim2.fromScale(look / 2, (H - H * look / 2 - LOOK_DY * p) / H))
	end
	-- M10 / E4: the winner's glow, 0 -> 55 % (0.16) -> 25 % (0.50); low graphics: none
	local glow = card.WinGlow
	if glow ~= nil then
		local a = 0
		if revealed and index == self._winnerIndex and not low then
			a = if rt < 0.16 then outQuad(rt / 0.16) else lerp(1, 0.4545, outCubic((rt - 0.16) / 0.5))
		end
		place(glow, card.GlowBox)
		setVisible(glow, a > 0.01)
		setAlpha(card.WinGlowGroup, a, force)
	end
	-- M10: the others' pictures darken
	if math.abs(dim - card.DimNow) > 1e-3 or (force and dim > 0) then
		card.DimNow = dim
		local k = 1 - dim
		for _, tint in card.Tints do
			local c = tint.Color
			local value = Color3.new(c.R * k, c.G * k, c.B * k)
			if tint.Image.ImageColor3 ~= value then
				tint.Image.ImageColor3 = value
			end
		end
	end
	-- M15 / I1: the map picture drifts in its overscan (both looks); none without a picture or on low graphics
	for k, picture in card.Pictures do
		local centre = if k == 1 then card.PicturePosition else card.SelPicturePosition
		local sx = if k == 1 then 1 else SEL_DRIFT.X
		local sy = if k == 1 then 1 else SEL_DRIFT.Y
		setVisible(picture, card.PictureShown)
		if card.DriftX > 0 and card.PictureShown and not low then
			local ddx = card.DriftX * sx * math.sin(t * 2 * math.pi / DRIFT_PERIOD_X + card.PhaseX)
			local ddy = card.DriftY * sy * math.cos(t * 2 * math.pi / DRIFT_PERIOD_Y + card.PhaseY)
			setPosition(picture, UDim2.new(centre.X.Scale + ddx, centre.X.Offset, centre.Y.Scale + ddy, centre.Y.Offset))
		else
			setPosition(picture, centre)
		end
	end
	-- the name, the mode tag and REPLAY! fade with the card (dimmed with the losers); E7: REPLAY! sways ±3°, ±4 %
	local contentAlpha = fade * (1 - dim * 0.8)
	local name = card.Name
	if name ~= nil then
		setVisible(name.Frame, contentAlpha > 0.01)
		setAlpha(name.Group, contentAlpha, force)
	end
	local tag = card.Tag
	if tag ~= nil then
		setVisible(tag.Frame, option.Mode ~= "" and contentAlpha > 0.01)
		setAlpha(tag.Group, contentAlpha, force)
	end
	local replay = card.Replay
	if replay ~= nil then
		setVisible(replay.Frame, option.Replay and contentAlpha > 0.01)
		setAlpha(replay.Group, contentAlpha, force)
		setScale(replay.Pose, 1 + 0.04 * math.sin(v * 6.4))
		setRotation(replay.Frame, replay.Rotation + 3 * math.sin(v * 3.2))
	end
	-- M15: a glint crosses each card every 4.5 s (cards 0.6 s apart, a 0.7 s pass); E3: the Selected look's shine, one
	-- 0.52 s Cubic InOut sweep 0.06 s after it is chosen (D18). Low graphics: neither.
	local function sweep(glint: GuiObject?, group: FadeGroup, rest: UDim2, u: number?)
		if glint == nil then
			return
		end
		if u == nil or low then
			setVisible(glint, false)
			return
		end
		setVisible(glint, true)
		setAlpha(group, math.sin(math.pi * u), true)
		setPosition(glint, UDim2.new(-0.25 + inOutCubic(u) * 1.5, 0, rest.Y.Scale, rest.Y.Offset))
	end
	local phase = ((v - 1.6 - (index - 1) * 0.6) % 4.5 + 4.5) % 4.5
	sweep(card.Glint, card.GlintGroup, card.GlintPosition, if v > 1.6 and phase < 0.7 and p < 0.5 then phase / 0.7 else nil)
	local shineAt = card.ShineAt
	local su = if shineAt ~= nil then (t - shineAt - 0.06) / 0.52 else -1
	sweep(card.SelGlint, card.SelGlintGroup, card.SelGlintPosition, if su >= 0 and su < 1 and p > 0.5 then su else nil)
	-- the "+N" splat (V5 / D8)
	self:_drawPlus(card, index, v)
end

''')

# ---------------------------------------------------------------------------------------------------------- _drawBar -> the underline timer; + hints + device layout
region("function MapVotingScreenV2._drawBar(self: MapVotingScreenV2, view: ModeView, v: number, force: boolean)", "function MapVotingScreenV2._drawBurst(self: MapVotingScreenV2, force: boolean)", '''function MapVotingScreenV2._drawBar(self: MapVotingScreenV2, view: ModeView, v: number, force: boolean)
	local p = self._p
	-- M1: the underline draws out from its centre (0.30 Cubic Out, delay 0.12)
	local ou = outCubic((v - 0.12) / 0.3)
	local trackWindow = p.TrackWindow
	if trackWindow ~= nil then
		local key = math.floor(ou * 400 + 0.5)
		if key ~= self._trackKey then
			self._trackKey = key
			trackWindow.Transparency = windowSequence(0.5 - ou / 2, 0.5 + ou / 2)
		end
	end
	setVisible(p.Track, ou > 0.005)
	local fill = p.Fill
	if fill == nil then
		return
	end
	-- M7: the fill opens from the centre over the vote (Linear, from the server's EndsAt - 10)
	local duration = VoteModel.voteSeconds()
	local elapsed, fraction = VoteModel.voteClock(view.EndsAt, self._serverNow, duration)
	local f = if elapsed < 0 then 0 else math.min(fraction, ou)
	-- M7: the last 3 s swell x1.3 tall (0.09 Quad Out -> 0.16 Quad In) with a 35 % flash (0.25 Quad Out);
	-- M8: the lock pops it x1.45 (0.12 Quad Out -> 0.18 Quad In) with a flash (0.30), then it fades (0.30, after 1.2 s)
	local remain = duration - elapsed
	local second = math.floor(elapsed)
	local since = elapsed - second
	local pulse, flash = 1, 0
	if elapsed >= 0 and remain <= 3 and remain > 0 and since < 0.25 then
		pulse = if since < 0.09 then 1 + 0.3 * outQuad(since / 0.09) else 1 + 0.3 * (1 - inQuad((since - 0.09) / 0.16))
		flash = 0.35 * (1 - outQuad(since / 0.25))
	end
	local lockAt = self._lockAt
	local lt = if lockAt ~= nil then self._t - lockAt else -1
	if lockAt ~= nil then
		pulse = if lt < 0.12 then 1 + 0.45 * outQuad(lt / 0.12) elseif lt < 0.3 then 1 + 0.45 * (1 - inQuad((lt - 0.12) / 0.18)) else 1
		flash = if lt < 0.3 then 1 - outQuad(lt / 0.3) else 0
	end
	local alpha = if lockAt ~= nil then 1 - clamp01((lt - 1.2) / 0.3) else 1
	local barFrame, barRest = p.BarFrame, p.BarRest
	if barFrame ~= nil and barRest ~= nil then
		setSize(barFrame, UDim2.new(barRest.Size.X.Scale, barRest.Size.X.Offset, barRest.Size.Y.Scale * pulse, barRest.Size.Y.Offset))
	end
	local window = p.Window
	local key = math.floor(f * 1000 + 0.5)
	if window ~= nil and key ~= self._fillKey then
		self._fillKey = key
		window.Transparency = windowSequence(0.5 - f / 2, 0.5 + f / 2)
	end
	setVisible(fill, f > 0.002 and alpha > 0.01)
	setAlpha(p.FillGroup, alpha, force)
	setAlpha(p.TrackGroup, alpha, force)
	setVisible(p.Flash, flash * alpha > 0.01)
	setAlpha(p.FlashGroup, flash * alpha, force)
	-- M7 / E2: once a second a 120 px white shine sweeps the fill left -> right in 0.25 s (none on low graphics)
	local shine, band = p.Shine, p.Band
	if shine ~= nil and band ~= nil then
		if elapsed >= 1 and lockAt == nil and since < 0.25 and f > 0.05 and not self._low then
			local u = since / 0.25
			local l, r = 0.5 - f / 2, 0.5 + f / 2
			local w = SHINE_PX / BAR_W
			setVisible(shine, true)
			setAlpha(p.ShineGroup, alpha, true)
			band.Transparency = bandSequence(l - w / 2 + u * (r - l + w), w, l, r, 0.85 * math.sin(math.pi * u))
		else
			setVisible(shine, false)
		end
	end
end

-- (PickAMap) D16: the pad hints show while a gamepad is the last input and the vote takes presses (B CLOSE only where it
-- can close), the shown ones laid out centred; they fade in last (0.22, from 0.42 s, M1).
function MapVotingScreenV2._drawHints(self: MapVotingScreenV2, v: number, force: boolean)
	local p = self._p
	local hints = p.Hints
	if hints == nil then
		return
	end
	local pad = self._options.Gamepad
	if pad == nil then
		local ok, kind = pcall(function(): any
			return UserInputService:GetLastInputType()
		end)
		pad = ok and typeof(kind) == "EnumItem" and string.find(tostring(kind), "Gamepad", 1, true) ~= nil
	end
	local alpha = if pad and self:_canPress() and self._count >= 2 then outQuad((v - 0.42) / 0.22) else 0
	setVisible(hints, alpha > 0.01)
	setAlpha(p.HintGroup, alpha, force)
	local key = tostring(self._closable)
	if key == self._hintKey then
		return
	end
	self._hintKey = key
	setVisible(p.Close, self._closable)
	-- lay the shown hints out centred (design px of the PadHints box; 39.7 px apart, as drawn)
	local hintBox = hints.Size
	local boxW = hintBox.X.Scale * self._boardBox.W
	local shown: { GuiObject } = {}
	local total = 0
	for _, part in p.HintParts do
		if part.Visible then
			table.insert(shown, part)
			total += part.Size.X.Scale * boxW
		end
	end
	total += math.max(0, #shown - 1) * 39.7
	local x = (boxW - total) / 2
	for _, part in shown do
		local w = part.Size.X.Scale * boxW
		setPosition(part, UDim2.new((x + w / 2) / boxW, 0, part.Position.Y.Scale, part.Position.Y.Offset))
		x += w + 39.7
	end
end

-- (PickAMap) §6 devices: a phone (under 500 px tall) = the card row fills 94 % of the width with its top at 29.6 % of the
-- height, the title x1.32 of the board with its top at 6.7 %; a TV (10-foot UI) = the board x0.92 (title-safe).
function MapVotingScreenV2._layoutDevice(self: MapVotingScreenV2)
	local p = self._p
	local size = self._gui.AbsoluteSize
	local device = self._options.Device
	if device == nil then
		local tv = false
		pcall(function()
			tv = game:GetService("GuiService"):IsTenFootInterface()
		end)
		device = if tv then "TV" elseif size.Y > 0 and size.Y < PHONE_HEIGHT then "Phone" else "PC"
	end
	local key = string.format("%s:%d:%d", device :: string, math.floor(size.X), math.floor(size.Y))
	if key == p.DeviceKey then
		return
	end
	p.DeviceKey = key
	setScale(p.BoardScale, if device == "TV" then TV_SCALE else 1)
	local phone = device == "Phone"
	local board = p.Board.AbsoluteSize
	local k = if board.X > 0 then board.X / self._boardBox.W else 1 -- screen px per design px
	local rowScale = if phone and k > 0 then math.max(1, PHONE_FILL * size.X / (PHONE_ROW_W * k)) else 1
	local headerScale = if phone then PHONE_HEADER else 1
	for _, scale in p.Phone do
		local parent = scale.Parent
		setScale(scale, if parent == p.Header then headerScale else rowScale)
	end
	local B = self._boardBox
	for _, rest in p.Rests do
		local object = rest.Object
		if object == p.Holder or object == p.Header or object == p.Hints then
			local position = rest.Position
			if phone then
				local cx = position.X.Scale * B.W
				local cy = position.Y.Scale * B.H
				if object == p.Header then
					local h = rest.Size.Y.Scale * B.H
					local top = (PHONE_HEADER_TOP * size.Y - (size.Y - B.H * k) / 2) / k
					cy = top + h / 2 * headerScale
				else
					-- the row (and the hints under it) as one group scaled about the holder's centre: the row centred, its
					-- top at 29.6 % of the height
					local hx, hy = B.W / 2, B.H / 2
					local top = (PHONE_TOP * size.Y - (size.Y - B.H * k) / 2) / k
					local dx = hx - (hx + (PHONE_ROW_X - hx) * rowScale)
					local dy = top - (hy + (PHONE_ROW_TOP - hy) * rowScale)
					cx = hx + (cx - hx) * rowScale + dx
					cy = hy + (cy - hy) * rowScale + dy
				end
				setPosition(object, UDim2.fromScale(cx / B.W, cy / B.H))
			else
				setPosition(object, position)
			end
		end
	end
end

''')

# ---------------------------------------------------------------------------------------------------------- Reset
rep('''	local p = self._p
	setVisible(p.SparkleL, false)
	setVisible(p.SparkleR, false)
	self:_setLabel("VOTING")''', '''	local p = self._p
	setVisible(p.SparkleL, false)
	setVisible(p.SparkleR, false)
	for _, card in self._cards do -- (PickAMap) every card back to its Rest look
		card.Sel = 0
		card.SelTarget = 0
		card.SelFrom = 0
		card.SelAt = -math.huge
		card.ShineAt = nil
		card.ShakeAt = nil
		setVisible(card.SelGlint, false)
		setVisible(card.WinGlow, false)
	end
	self._selected = nil
	self._fillKey = nil
	self._trackKey = nil
	self._hintKey = nil
	self:_setLabel("PICK A MAP")''')

# ---------------------------------------------------------------------------------------------------------- Inspect
rep('''		Design = MapVotingScreenV2.Design,
		Open = view ~= nil,''', '''		Design = MapVotingScreenV2.Design,
		Look = MapVotingScreenV2.Look,
		Selected = self._selected,
		Device = self._p.DeviceKey,
		Hints = self._p.Hints ~= nil and (self._p.Hints :: GuiObject).Visible,
		Open = view ~= nil,''')
rep('''			Dim = card.DimGroup.Alpha,
			Scale = card.Pose.Scale,''', '''			Dim = card.DimNow,
			Selected = card.Sel,
			RestShown = card.RestLook ~= nil and (card.RestLook :: GuiObject).Visible,
			SelectedShown = card.SelLook ~= nil and (card.SelLook :: GuiObject).Visible,
			Glow = card.WinGlowGroup.Alpha,
			Look = if card.Look ~= nil then (card.Look :: UIScale).Scale else 1,
			Scale = card.Pose.Scale,''')

# ---------------------------------------------------------------------------------------------------------- Destroy
rep('''		local picture = card.Picture
		if picture ~= nil then
			picture.Image = card.PictureImage
			picture.Position = card.PicturePosition
			picture.Visible = card.PictureVisible
		end''', '''		local picture = card.Picture
		if picture ~= nil then
			picture.Image = card.PictureImage
			picture.Position = card.PicturePosition
			picture.Visible = card.PictureVisible
		end
		-- (PickAMap) the looks back to the template's: Rest shown, Selected hidden, the content at rest, colours, glow
		for index, image in card.Pictures do
			if index > 1 then
				image.Image = card.PictureImage
				image.Position = card.SelPicturePosition
				image.Visible = true
			end
		end
		local W, H = CARD.X, CARD.Y
		for _, pair in { { card.RestLook, card.RestBox, true }, { card.SelLook, nil, false } } :: { any } do
			local look = pair[1]
			if look ~= nil then
				if pair[2] ~= nil then
					local b = pair[2]
					look.Position = UDim2.fromScale(b.X / W, b.Y / H)
					look.Size = UDim2.fromScale(b.W / W, b.H / H)
				end
				look.Visible = pair[3]
			end
		end
		setAlpha(card.RestGroup, 1, true)
		setAlpha(card.SelGroup, 1, true)
		if card.Content ~= nil then
			(card.Content :: GuiObject).Position = UDim2.fromScale(0.5, 0.5)
		end
		if card.Look ~= nil then
			(card.Look :: UIScale).Scale = 1
		end
		for _, tint in card.Tints do
			tint.Image.ImageColor3 = tint.Color
		end
		if card.WinGlow ~= nil then
			setAlpha(card.WinGlowGroup, 1, true);
			(card.WinGlow :: GuiObject).Visible = false
		end
		setAlpha(card.SelGlintGroup, 1, true)
		if card.SelGlint ~= nil then
			(card.SelGlint :: GuiObject).Position = card.SelGlintPosition;
			(card.SelGlint :: GuiObject).Visible = false
		end''')
rep('''	if p.Label ~= nil then
		local label = p.Label :: Unit
		label.Frame.Rotation = label.Rotation
		setText(label.Text, "VOTING")
	end''', '''	for _, unit in { p.Label, p.Next } :: { Unit? } do -- (PickAMap) PICK A MAP and NEXT! back as authored
		if unit ~= nil then
			unit.Frame.Rotation = unit.Rotation
			unit.Frame.Position = unit.Position
			setAlpha(unit.Group, 1, true)
		end
	end
	if p.Next ~= nil then
		(p.Next :: Unit).Frame.Visible = false
	end
	setAlpha(p.HintGroup, 1, true)
	for _, scale in p.Phone do
		scale.Scale = 1
	end
	if p.Fill ~= nil and p.Window ~= nil then
		(p.Window :: UIGradient).Transparency = NumberSequence.new(1)
	end''')

# the header: a span op (from the first "--[[" to the first "]]" after it)
_hi = src.index("--[[")
_hj = src.index("]]", _hi) + 2
OPS.insert(0, ("span", "--[[", "]]", src[_hi:_hj]))
open("code/MapVotingScreenPickAMap.lua", "w", encoding="utf-8").write(src)
# ---- the Studio-side patcher, split in two parts of about the same size
import json
def lua_str(t):
    level = 5
    while ("]" + "=" * level + "]") in t:
        level += 1
    eq = "=" * level
    return "[" + eq + "[\n" + t + "]" + eq + "]"
def write_part(name, ops, first, last, total_len, total_sum):
    lines = ["-- " + name + " (make_v3.py): replays the fork's edits on the live MapVotingScreenV2 source (Edit mode)."]
    lines.append("local stage = game.ServerStorage:FindFirstChild('ImportStage') or Instance.new('Folder')")
    lines.append("stage.Name = 'ImportStage'; stage.Parent = game.ServerStorage")
    lines.append("local holder = stage:FindFirstChild('PickAMapV3') or Instance.new('StringValue')")
    lines.append("holder.Name = 'PickAMapV3'; holder.Parent = stage")
    lines.append("local screens = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens")
    lines.append("local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end")
    if first:
        lines.append("local src = screens.MapVotingScreenV2.Source")
        lines.append("if #src ~= 104558 or sum(src) ~= 412913608 then return 'V2 changed: ' .. #src .. ' ' .. sum(src) end")
    else:
        lines.append("local src = holder.Value")
        lines.append("if #src == 0 then return 'part 1 missing' end")
    lines.append("local function count(s, needle) local n, at = 0, 1 while true do local i = string.find(s, needle, at, true) if not i then return n end n += 1 at = i + 1 end end")
    lines.append("local OPS = {")
    for kind, a1, a2, new in ops:
        lines.append("{ " + json.dumps(kind) + ", " + lua_str(a1) + ", " + lua_str(a2) + ", " + lua_str(new) + " },")
    lines.append("}")
    lines.append("""for n, op in OPS do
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
end""")
    if last:
        lines.append("if #src ~= %d or sum(src) ~= %d then return 'result mismatch: ' .. #src .. ' ' .. sum(src) end" % (total_len, total_sum))
        lines.append("local fn, err = loadstring(src)")
        lines.append("if not fn then return 'compile error: ' .. tostring(err) end")
    lines.append("holder.Value = src")
    lines.append("return '" + name + " ok: ' .. #src .. ' bytes, sum ' .. sum(src)")
    open(name, "w", encoding="utf-8").write("\n".join(lines) + "\n")
    return len("\n".join(lines).encode("utf-8"))
# Lua long strings drop a newline right after the opening bracket: lua_str adds one, so the text is exact
data = src.encode("utf-8")
total_sum = 0
for byte in data:
    total_sum = (total_sum * 31 + byte) % 2**32
sizes = [len(op[3]) + len(op[1]) + len(op[2]) for op in OPS]
half, acc, cut = sum(sizes) / 2, 0, len(OPS)
for k, size in enumerate(sizes):
    acc += size
    if acc >= half:
        cut = k + 1
        break
b1 = write_part("push_v3_part1.lua", OPS[:cut], True, False, len(data), total_sum)
b2 = write_part("push_v3_part2.lua", OPS[cut:], False, True, len(data), total_sum)
print("patcher parts:", b1, b2, "bytes;", len(OPS), "ops, split after", cut)
data = src.encode("utf-8")
h = 0
for b in data:
    h = (h * 31 + b) % 2**32
print("code/MapVotingScreenPickAMap.lua", len(data), "bytes, checksum", h)
