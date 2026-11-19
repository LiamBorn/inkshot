--!strict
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
]]

local ContextActionService = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Store = require(script.Parent.Parent.Store)
local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.UI.InkSplat)
local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)
local VoteModel = require(script.Parent.Parent.Models.VoteModel)
local VoterField = require(script.Parent.Parent.Models.VoterField)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes) -- (2026-11-14, #33) RequestMapVote's rate budget

type Store = Store.Store
type Pose = InkSplat.Pose
type Preset = InkSplat.Preset
type ModeView = VoteModel.ModeView
type ModeOption = VoteModel.ModeOption

export type FrameInfo = { Now: number, ServerNow: number }

export type Options = {
	LowQuality: (() -> boolean)?,
	Random: Random?,
	UserId: number?,
	PlaySound: ((cue: string, volume: number?, pitch: number?) -> ())?,
	Gamepad: boolean?, -- (PickAMap, specs) the pad hints' input (default: UserInputService's last input type)
	Device: string?, -- (PickAMap, specs) "Phone" | "TV" | "PC" (default: the screen size / GuiService)
	Pictures: any?, -- a MapPictures-like table (specs)
	Live: boolean?, -- false: no blur, keys or watchdog even in a running game
	BlurParent: Instance?, -- where the BlurEffect goes (default Lighting, live only; specs pass a folder)
}

export type Box = { X: number, Y: number, W: number, H: number } -- a centre and a size, design px of the board
export type Layout = { Count: number, Scale: number, Cards: { Box }, Panel: Box, Bar: Box, Shield: Box }
export type Authored = { Cards: { Box }, Panel: Box, Bar: Box, TitleTop: number, BarBottom: number }

type FadeEntry = { Instance: Instance, Property: string, Base: number }
type FadeGroup = { Entries: { FadeEntry }, Alpha: number }
type Rest = { Object: GuiObject, Position: UDim2, Size: UDim2, Rotation: number, Visible: boolean }

type Unit = {
	Frame: GuiObject,
	Text: TextLabel?,
	Group: FadeGroup,
	Pose: UIScale,
	Rotation: number,
	Position: UDim2,
}

type Splat = {
	UserId: number,
	Frame: GuiObject,
	Pose: UIScale,
	Group: FadeGroup, -- the splat picture
	Head: GuiObject?,
	HeadPose: UIScale?,
	HeadGroup: FadeGroup, -- the headshot disc, photo and ring
	Ring: GuiObject?,
	Mine: boolean,
	Layer: Instance?, -- where it is parented now (a card's Voters, or the flight layer)
	Landed: number?, -- the flight landing whose droplets were thrown
}

type Spray = {
	Layer: GuiObject,
	LayerSize: Vector2, -- design px of the layer
	Centre: Vector2, -- layer px
	Radius: number,
	Options: InkSplat.SprayOptions,
	TimeScale: number,
	Drops: { InkSplat.Drop },
	Images: { GuiObject },
	Start: number,
	Alpha: number,
	Ends: number,
}

type Card = {
	Index: number,
	Frame: GuiObject,
	Made: boolean, -- Card4 (cloned by the binder)
	Rest: Rest,
	Pose: UIScale,
	Picture: ImageLabel?,
	PictureImage: string, -- the template's picture (put back by Destroy)
	PicturePose: UIScale?, -- E4a lands on it (the Picture's Size is the template's: its overscan)
	PicturePosition: UDim2, -- the template's (the drift's centre)
	PictureVisible: boolean,
	DriftX: number, -- I1: the drift's half-width / half-height (Scale of the Clip; 0 = no overscan, no drift)
	DriftY: number,
	PhaseX: number,
	PhaseY: number,
	Halftone: GuiObject?,
	HalftonePosition: UDim2,
	Glint: GuiObject?,
	GlintPosition: UDim2,
	GlintGroup: FadeGroup,
	Voters: GuiObject,
	Name: Unit?,
	Tag: Unit?,
	Replay: Unit?,
	Dim: GuiObject?,
	DimGroup: FadeGroup,
	Mine: GuiObject?,
	MineGroup: FadeGroup,
	Glow: Frame?,
	GlowGroup: FadeGroup,
	Focus: GuiObject?,
	FocusGroup: FadeGroup,
	FocusStroke: UIStroke?,
	FocusThickness: number?,
	FocusBold: boolean,
	Pick: TextButton,
	Handle: any,
	PlusSplat: Splat?,
	-- layout
	Position: UDim2,
	Size: UDim2,
	-- per vote
	Option: ModeOption?,
	Key: string,
	Hover: number,
	HoverTarget: number,
	HoverAt: number?,
	PressAt: number?,
	MineAlpha: number,
	Plus: number,
	PlusFirst: number?,
	PlusLast: number?,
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
}

type Roulette = { Candidates: { number }, Winner: number, Start: number, Hops: { number }, Played: number }

type Parts = {
	Screen: GuiObject,
	Board: GuiObject,
	Tint: GuiObject?,
	Title: GuiObject?,
	Label: Unit?,
	StarL: GuiObject?,
	StarR: GuiObject?,
	StarLPose: UIScale?,
	StarRPose: UIScale?,
	StarLRest: Rest?,
	StarRRest: Rest?,
	SparkleL: GuiObject?, -- I3: the stars' sparkles (hidden; their own Pose UIScale)
	SparkleR: GuiObject?,
	SparkleLPose: UIScale?,
	SparkleRPose: UIScale?,
	SparkleLRest: Rest?,
	SparkleRRest: Rest?,
	SparkleLScale: number, -- the template's Pose scale (≈ 0)
	SparkleRScale: number,
	LineL: GuiObject?,
	LineR: GuiObject?,
	LineLRest: Rest?,
	LineRRest: Rest?,
	Panel: GuiObject?,
	Bar: GuiObject?,
	Track: GuiObject?,
	TrackRest: Rest?,
	TrackGroup: FadeGroup,
	Fill: GuiObject?,
	FillRest: Rest?,
	FillGroup: FadeGroup,
	Shine: GuiObject?,
	ShineGroup: FadeGroup,
	Flash: GuiObject?,
	FlashGroup: FadeGroup,
	Holder: GuiObject,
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
}

type Fields = {
	_gui: ScreenGui,
	_store: Store,
	_onVote: (optionId: string) -> (),
	_onClose: () -> (),
	_options: Options,
	_p: Parts,
	_cards: { Card },
	_authored: Authored,
	_holderBox: Box,
	_boardBox: Box,
	_layout: Layout,
	_panelSize: UDim2?,
	_stash: { [string]: GuiObject },
	_fx: Frame,
	_burstLayer: Frame,
	_burst: ImageLabel?,
	_burstGroup: FadeGroup,
	_outsideButton: TextButton, -- (not _outside: a field named like a method hides it)
	_shieldButton: TextButton,
	_blank: Frame,
	_connections: { RBXScriptConnection },
	_t: number,
	_lastNow: number?,
	_serverNow: number,
	_openedAt: number,
	_opened: boolean,
	_forceUntil: number,
	_view: ModeView?,
	_pending: string?,
	_pendingAt: number,
	_refusedAt: number?,
	_voteTokens: number?, -- (2026-11-14, audit client_ui_hud#33) the copy of the server's vote budget (VoteCooldown)
	_voteTokensAt: number?,
	_field: VoterField.Field?,
	_splats: { [number]: Splat },
	_quiet: boolean,
	_count: number,
	_idsKey: string,
	_lockAt: number?,
	_winnerAt: number?,
	_winnerIndex: number?,
	_revealAt: number?,
	_revealed: boolean,
	_roulette: Roulette?,
	_lastSecond: number?,
	_lastSplatIn: number,
	_sprays: { Spray },
	_panelSprayed: boolean,
	_drops: number,
	_label: string,
	_low: boolean,
	_lowQuality: boolean?,
	_live: boolean,
	_deployed: boolean,
	_closable: boolean,
	_matchServer: boolean,
	_blur: BlurEffect?,
	_blurSize: number,
	_blurTarget: number,
	_keysBound: boolean,
	_backBound: boolean,
	_watchdog: RBXScriptConnection?,
	_stepSerial: number,
	_seenSerial: number,
	_idleFrames: number,
	_sounds: { string },
	_userId: number?,
	_random: Random?,
	_versionAt: number?,
	_country: string?,
	_destroyed: boolean,
	_selected: number?, -- (PickAMap) the card wearing the Selected look (D2)
	_fillKey: number?,
	_trackKey: number?,
	_hintKey: string?,
}

local MapVotingScreenV2 = {}
MapVotingScreenV2.__index = MapVotingScreenV2

export type MapVotingScreenV2 = typeof(setmetatable({} :: Fields, MapVotingScreenV2))

MapVotingScreenV2.Design = "V2" -- (PickAMap) kept: MatchHud.votePayload sends { OptionId } for "V2"
MapVotingScreenV2.Look = "PickAMap"
MapVotingScreenV2.InkFx = false -- D9 (11-17 "no ink"): the template carries no Drop / Burst either
MapVotingScreenV2.RuntimeAttribute = "MapVoteRuntime"
-- (2026-11-14, audit client_ui_hud#33; DECISIONS_OVERNIGHT Round 6) a client copy of the server's rate budget for
-- RequestMapVote (Remotes: its RateLimit, Net's RateLimiter per player; a request over it is dropped WITHOUT an answer).
-- true: a press that would change the vote with no request left in the budget does nothing (nothing sent, no sound, the
-- cards stay as they are); false = the old answers: every change press sends, the server drops the ones over its budget
MapVotingScreenV2.VoteCooldown = true -- (2026-11-14, R6-13) the recommended option, under the user's standing permission
do
	local limit = ((Remotes :: any).RequestMapVote or {}).RateLimit
	MapVotingScreenV2.VoteBurst = if type(limit) == "table" and type(limit.Burst) == "number" then limit.Burst else 5
	MapVotingScreenV2.VotePerSecond = if type(limit) == "table" and type(limit.PerSecond) == "number" then limit.PerSecond else 2
end
MapVotingScreenV2.VoteMargin = 0.25 -- seconds of refill kept in hand for the trip (QuitModel.RateMargin's rule)

local RUNTIME = MapVotingScreenV2.RuntimeAttribute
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
local TV_SCALE = 0.92 -- a TV keeps the board inside the title-safe area
local DOT = 20 -- design px: the timer fill's first width (E5)
local SHINE_PX = 120 -- design px: the tick shine band (I4)
local PENDING_TIMEOUT = 2 -- s: a vote the server never answers stops showing (B3)
local REOPEN_GAP = 0.3 -- s of MatchHud's clock without a Step: the screen was hidden; the next Step opens it again
local FORCE_AFTER_OPEN = 0.4 -- s: transparencies are rewritten every frame (UiScreens' Pop In runs 0.24 s)
local LOCK_REVEAL = 0.15 -- s: a clear winner shows this long after the lock (vote.js)
local ROULETTE_DELAY = 0.1 -- s: the roulette's first hop after the lock (vote.js)
local SPLAT_IN_GAP = 0.15 -- s: at most one UiSplatIn per (D21)
local SPLAT_IN_VOLUME = 0.35 -- "quiet" (D21)
local ROULETTE_PITCH = 0.8 -- S8: the roulette's hop tick, lower
local LOBBY_TINT, MATCH_TINT = 0.12, 0.18 -- E1
local LOBBY_BLUR, MATCH_BLUR = 8, 14 -- E1 (px)
local BLUR_NAME = "MapVoteBlur"
local BLUR_LIFT = 0.3 -- s (X1)
local KEY_ACTION, BACK_ACTION = "MapVoteKeys", "MapVoteBack"
local KEY_PRIORITY = 3070 -- above InputController (3000), the lobby (3050) and its bundle card (3060); below Settings (3100)
local VERSION_EVERY = 1 -- s
local DRIFT_X, DRIFT_Y = 0.022, 0.018 -- I1: the picture's drift, Scale of the Clip (inside its overscan margin)
local DRIFT_PERIOD_X, DRIFT_PERIOD_Y = 12, 9 -- s: an ellipse, each card its own phase
local SPARKLE_RISE, SPARKLE_FALL, SPARKLE_TURN = 0.12, 0.22, 45 -- I3: 0 -> 1 (out-back) -> 0 (s), a 45° turn over it

local LAVENDER = Color3.fromHex("#B994FF")
local DROP_PANEL = Color3.fromHex("#CDB6FF") -- E2
local DROP_BAR = Color3.fromHex("#E2D2FF") -- R1
local DROP_BURST = Color3.fromHex("#D9C6FF") -- R3
local WHITE = Color3.new(1, 1, 1)

local PANEL_LAND: Preset = { From = 0.55, Peak = 1.05, Hit = 0.09, Settle = 0.16, Turn = 0 } -- E2 (vote.js)
local CARD_LAND: Preset = { From = 0.55, Peak = 1.05, Hit = 0.09, Settle = 0.14, Turn = 5 } -- E4 (vote.js)
local PRESETS = InkSplat.Presets
local AT_REST: Pose = { Scale = 1, Rotation = 0, Alpha = 1 }

local VOTE_KEYS: { [Enum.KeyCode]: number } = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.KeypadOne] = 1,
	[Enum.KeyCode.KeypadTwo] = 2,
	[Enum.KeyCode.KeypadThree] = 3,
	[Enum.KeyCode.KeypadFour] = 4,
}

-- The mock-up's layout (vote.js FIG): the authored one when the template can't be read.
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
}

------------------------------------------------------------------------------------------------
-- Curves (the mock-up's kit.js = the game's InkSplat, at the mock-up's time scales)
------------------------------------------------------------------------------------------------

local function clamp01(x: number): number
	if x ~= x then
		return 0
	end
	return math.clamp(x, 0, 1)
end

local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end

local function outCubic(u: number): number
	return 1 - (1 - clamp01(u)) ^ 3
end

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
end

-- `t` s of a motion played `ts` times slower than the plan's 1x (the mock-up's time scale), on InkSplat's clock.
local function at(t: number, ts: number): number
	return t * InkSplat.TimeScale / ts
end

local function land(t: number, preset: Preset, ts: number, sign: number?): Pose
	return InkSplat.land(at(t, ts), preset, sign)
end

local function dry(t: number, ts: number): Pose
	return InkSplat.dry(at(t, ts))
end

local function punch(t: number, peak: number, ts: number): number
	return InkSplat.punch(at(t, ts), peak)
end

-- HudMotion.press: 0.93 -> 1.06 -> 1 in 0.26 s (B2).
local function press(t: number): number
	if t ~= t or t <= 0 or t >= 0.26 then
		return 1
	end
	if t < 0.05 then
		return lerp(1, 0.93, 1 - (1 - t / 0.05) ^ 4)
	elseif t < 0.12 then
		return lerp(0.93, 1.06, 1 - (1 - (t - 0.05) / 0.07) ^ 4)
	end
	return lerp(1.06, 1, outCubic((t - 0.12) / 0.14))
end

-- A value easing toward its target (hover / selection looks: in 0.1 s, out 0.12 s, B1).
local function ease(value: number, target: number, dt: number, inTime: number, outTime: number): number
	local tau = (if target > value then inTime else outTime) / 3
	local eased = value + (target - value) * (1 - math.exp(-dt / math.max(tau, 1e-4)))
	if math.abs(target - eased) < 1e-3 then
		return target
	end
	return eased
end

------------------------------------------------------------------------------------------------
-- Instances
------------------------------------------------------------------------------------------------

local function find(root: Instance?, path: string): Instance?
	local current = root
	for part in string.gmatch(path, "[^%.]+") do
		if current == nil then
			return nil
		end
		current = current:FindFirstChild(part)
	end
	return current
end

local function guiAt(root: Instance?, path: string): GuiObject?
	local found = find(root, path)
	return if found ~= nil and found:IsA("GuiObject") then found else nil
end

local function need(root: Instance?, path: string): GuiObject
	local found = guiAt(root, path)
	if found == nil then
		error("MapVotingScreenPickAMap: the template has no " .. path, 3)
	end
	return found :: GuiObject
end

local function labelOf(node: Instance?): TextLabel?
	if node == nil then
		return nil
	end
	if node:IsA("TextLabel") then
		return node
	end
	local text = node:FindFirstChild("Text")
	return if text ~= nil and text:IsA("TextLabel") then text else nil
end

local function mark<T>(instance: T): T
	(instance :: any):SetAttribute(RUNTIME, true)
	return instance
end

local function poseOf(object: GuiObject): UIScale
	local existing = object:FindFirstChild("Pose")
	if existing ~= nil and existing:IsA("UIScale") then
		return existing
	end
	local scale = Instance.new("UIScale")
	scale.Name = "Pose"
	mark(scale)
	scale.Parent = object
	return scale
end

local function restOf(object: GuiObject): Rest
	return { Object = object, Position = object.Position, Size = object.Size, Rotation = object.Rotation, Visible = object.Visible }
end

local function setVisible(object: GuiObject?, visible: boolean)
	if object ~= nil and object.Visible ~= visible then
		object.Visible = visible
	end
end

local function setScale(scale: UIScale?, value: number)
	if scale ~= nil then
		local v = if value == value then math.max(value, 0.001) else 1
		if math.abs(scale.Scale - v) > 1e-4 then
			scale.Scale = v
		end
	end
end

local function setPosition(object: GuiObject?, value: UDim2)
	if object ~= nil and object.Position ~= value then
		object.Position = value
	end
end

local function setSize(object: GuiObject?, value: UDim2)
	if object ~= nil and object.Size ~= value then
		object.Size = value
	end
end

local function setRotation(object: GuiObject?, degrees: number)
	if object ~= nil and degrees == degrees and math.abs(object.Rotation - degrees) > 1e-3 then
		object.Rotation = degrees
	end
end

local function setText(label: TextLabel?, text: string)
	if label ~= nil and label.Text ~= text then
		UiFx.SetText(label, text) -- and its "Shadow" (a unit's Text label)
	end
end

local function scaled(base: UDim2, x: number, y: number): UDim2
	return UDim2.new(base.X.Scale * x, base.X.Offset * x, base.Y.Scale * y, base.Y.Offset * y)
end

local function topZ(root: Instance): number
	local top = 1
	for _, item in root:GetDescendants() do
		if item:IsA("GuiObject") then
			top = math.max(top, item.ZIndex)
		end
	end
	return top
end

-- Every see-through value under the roots (their authored values), one alpha on top (Top3's fade groups).
local function record(group: FadeGroup, instance: Instance, property: string, value: number)
	if value < 1 then
		table.insert(group.Entries, { Instance = instance, Property = property, Base = value })
	end
end

local function captureInto(group: FadeGroup, item: Instance)
	if item:IsA("GuiObject") then
		record(group, item, "BackgroundTransparency", item.BackgroundTransparency)
		if item:IsA("TextLabel") or item:IsA("TextButton") or item:IsA("TextBox") then
			local text = item :: any
			record(group, item, "TextTransparency", text.TextTransparency)
			record(group, item, "TextStrokeTransparency", text.TextStrokeTransparency)
		elseif item:IsA("ImageLabel") or item:IsA("ImageButton") then
			record(group, item, "ImageTransparency", (item :: any).ImageTransparency)
		end
	elseif item:IsA("UIStroke") then
		record(group, item, "Transparency", item.Transparency)
	elseif item.ClassName == "UIShadow" then
		local ok, value = pcall(function(): any
			return (item :: any).Transparency
		end)
		if ok and type(value) == "number" then
			record(group, item, "Transparency", value)
		end
	end
end

local function fadeGroup(roots: { Instance? }, exclude: { Instance? }?): FadeGroup
	local group: FadeGroup = { Entries = {}, Alpha = 1 }
	local function skipped(item: Instance): boolean
		if exclude == nil then
			return false
		end
		for _, root in exclude do
			if root ~= nil and (item == root or item:IsDescendantOf(root)) then
				return true
			end
		end
		return false
	end
	for _, root in roots do
		if root ~= nil and not skipped(root) then
			captureInto(group, root)
			for _, item in root:GetDescendants() do
				if not skipped(item) then
					captureInto(group, item)
				end
			end
		end
	end
	return group
end

local function setAlpha(group: FadeGroup?, alpha: number, force: boolean?)
	if group == nil then
		return
	end
	local value = clamp01(alpha)
	if not force and math.abs(group.Alpha - value) < 1e-3 then
		return
	end
	group.Alpha = value
	local hidden = 1 - value
	for _, entry in group.Entries do
		if entry.Instance.Parent ~= nil then
			local target = entry.Base + (1 - entry.Base) * hidden
			local item = entry.Instance :: any
			if item[entry.Property] ~= target then
				item[entry.Property] = target
			end
		end
	end
end

local function unitOf(root: Instance?, name: string): Unit?
	local frame = guiAt(root, name)
	if frame == nil then
		return nil
	end
	return {
		Frame = frame,
		Text = labelOf(frame),
		Group = fadeGroup({ frame }),
		Pose = poseOf(frame),
		Rotation = frame.Rotation,
		Position = frame.Position,
	}
end

local function safe(callback: any, ...: any)
	if type(callback) ~= "function" then
		return
	end
	local ok, err = pcall(callback, ...)
	if not ok then
		warn("[MapVotingScreenPickAMap] callback failed: " .. tostring(err))
	end
end

-- (as MatchHud) a low graphics quality: SavedQualityLevel 1-3 (Automatic is not low).
local function defaultLowQuality(): boolean
	local ok, level = pcall(function(): any
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel
	end)
	return ok and level ~= Enum.SavedQualitySetting.Automatic and typeof(level) == "EnumItem" and (level :: EnumItem).Value <= 3
end

local loadoutModelCache: any = nil

-- LobbyController.LoadoutModel (the InkShot version line, D17 as on the Top 3), when it can be required.
local function loadoutModel(): any
	if loadoutModelCache == nil then
		local controllers = script.Parent.Parent.Parent.Parent
		local lobby = controllers:FindFirstChild("LobbyController")
		local module = if lobby ~= nil then lobby:FindFirstChild("LoadoutModel") else nil
		if module ~= nil and module:IsA("ModuleScript") then
			local ok, result = pcall(require, module)
			loadoutModelCache = if ok and type(result) == "table" then result else false
		else
			loadoutModelCache = false
		end
	end
	return if loadoutModelCache == false then nil else loadoutModelCache
end

local audioCache: any = nil

-- AudioController (a quieter / lower cue: UiFx.PlaySound takes the cue only), in a running client only.
local function audio(): any
	if audioCache == nil then
		audioCache = false
		if RunService:IsRunning() and RunService:IsClient() then
			local controllers = script.Parent.Parent.Parent.Parent
			local module = controllers:FindFirstChild("AudioController")
			if module ~= nil and module:IsA("ModuleScript") then
				local ok, result = pcall(require, module)
				if ok and type(result) == "table" and type(result.Play) == "function" then
					audioCache = result
				end
			end
		end
	end
	return if audioCache == false then nil else audioCache
end

------------------------------------------------------------------------------------------------
-- Layout (design px of the 1920 x 1080 board)
------------------------------------------------------------------------------------------------

-- `object`'s centre and size in design px, inside a parent whose centre / size `parent` is.
local function boxIn(object: GuiObject, parent: Box): Box
	local w = object.Size.X.Scale * parent.W + object.Size.X.Offset
	local h = object.Size.Y.Scale * parent.H + object.Size.Y.Offset
	local x = parent.X - parent.W / 2 + object.Position.X.Scale * parent.W + object.Position.X.Offset + (0.5 - object.AnchorPoint.X) * w
	local y = parent.Y - parent.H / 2 + object.Position.Y.Scale * parent.H + object.Position.Y.Offset + (0.5 - object.AnchorPoint.Y) * h
	return { X = x, Y = y, W = w, H = h }
end

-- A box as a centre Position (AnchorPoint 0.5, 0.5) and a Size in the parent's Scale.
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
end

--[[
	The cards, panel and bar for `count` options (PLAN §14 C1 / C2, vote.js layout): 3 = as drawn; otherwise cards of
	393 x 210 (x0.8 for 4) 16 px apart, 20 px in from the panel's sides, the panel and the bar as wide as that, centred
	where the drawn panel is. Shield = the panel with the title and the bar (a tap there never closes, B9).
]]
function MapVotingScreenV2.layout(count: number, authored: Authored?): Layout
	local a = authored or FIGMA
	local n = math.clamp(math.floor(if count == count then count else 3), 1, 4)
	local cards: { Box } = {}
	local panel: Box
	local bar: Box
	local scale = 1
	if n == 3 and #a.Cards >= 3 then
		for index = 1, 3 do
			cards[index] = table.clone(a.Cards[index])
		end
		panel = table.clone(a.Panel)
		bar = table.clone(a.Bar)
	else
		scale = if n == 4 then 0.8 else 1
		local cw, ch = CARD.X * scale, CARD.Y * scale
		local width = n * cw + (n - 1) * GAP + 2 * PANEL_PAD
		local left = a.Panel.X - width / 2
		local y = if #a.Cards > 0 then a.Cards[1].Y else a.Panel.Y
		for index = 1, n do
			cards[index] = { X = left + PANEL_PAD + (index - 1) * (cw + GAP) + cw / 2, Y = y, W = cw, H = ch }
		end
		panel = { X = a.Panel.X, Y = a.Panel.Y, W = width, H = a.Panel.H }
		bar = { X = a.Bar.X, Y = a.Bar.Y, W = width, H = a.Bar.H }
	end
	local shield: Box = {
		X = panel.X,
		Y = (a.TitleTop + a.BarBottom) / 2,
		W = panel.W + 12,
		H = a.BarBottom - a.TitleTop + 12,
	}
	return { Count = n, Scale = scale, Cards = cards, Panel = panel, Bar = bar, Shield = shield }
end

------------------------------------------------------------------------------------------------
-- Binding
------------------------------------------------------------------------------------------------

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

local function layer(name: string, parent: Instance, zIndex: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.ZIndex = zIndex
	frame.Active = false
	frame.Selectable = false
	mark(frame)
	frame.Parent = parent
	return frame
end

local function hitButton(name: string, parent: Instance, zIndex: number): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.Text = ""
	button.AutoButtonColor = false
	button.BackgroundTransparency = 1
	button.BorderSizePixel = 0
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.fromScale(0.5, 0.5)
	button.Size = UDim2.fromScale(1, 1)
	button.ZIndex = zIndex
	button.Selectable = false
	mark(button)
	button.Parent = parent
	return button
end

--[[
	(2026-11-06, live audit B2: reference/live_audit_2026-11-06/fixes/ui_join) The map pictures' preload holders: one
	unparented, non-Archivable ImageLabel per distinct id in MapPictures.Pictures (`pictures`). ContentProvider:
	PreloadAsync reports a bare "rbxassetid://" string as a Failure for an image (it can't tell its type), so the bind's
	preload of the 7 ids never warmed one; through an ImageLabel they load (Client.UI.UiPreload's rule). The caller
	destroys them after the preload.
]]
function MapVotingScreenV2.pictureHolders(pictures: any): { ImageLabel }
	local holders: { ImageLabel } = {}
	if type(pictures) ~= "table" then
		return holders
	end
	local seen: { [string]: boolean } = {}
	for _, entry in pictures do
		if type(entry) == "table" then
			for _, id in entry do
				if type(id) == "string" and id ~= "" and not seen[id] then
					seen[id] = true
					local holder = Instance.new("ImageLabel")
					holder.Name = "MapPicturePreload"
					holder.Archivable = false
					holder.Image = id
					table.insert(holders, holder)
				end
			end
		end
	end
	return holders
end

function MapVotingScreenV2.new(
	gui: ScreenGui,
	store: Store,
	onVote: (optionId: string) -> (),
	onClose: () -> (),
	options: Options?
): MapVotingScreenV2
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
	-- copies of the parts to clone, made now: no screen transition runs at bind, so they hold the authored values
	local stash: { [string]: GuiObject } = {}
	for _, name in { "VoterSplat", "PlusSplat", "Drop", "Burst" } do
		local found = guiAt(templates, name)
		if found ~= nil then
			stash[name] = found:Clone()
		end
	end
	local fieldsInit: Fields = {
		_gui = gui,
		_store = store,
		_onVote = onVote,
		_onClose = onClose,
		_options = options or {},
		_p = parts,
		_cards = {},
		_authored = authored,
		_holderBox = holderBox,
		_boardBox = boardBox,
		_layout = MapVotingScreenV2.layout(3, authored),
		_panelSize = nil,
		_stash = stash,
		_fx = nil :: any,
		_burstLayer = nil :: any,
		_burst = nil,
		_burstGroup = { Entries = {}, Alpha = 0 },
		_outsideButton = nil :: any,
		_shieldButton = nil :: any,
		_blank = blank,
		_connections = {},
		_t = 0,
		_lastNow = nil,
		_serverNow = 0,
		_openedAt = 0,
		_opened = false,
		_forceUntil = 0,
		_view = nil,
		_pending = nil,
		_pendingAt = -math.huge,
		_refusedAt = nil,
		_field = nil,
		_splats = {},
		_quiet = true,
		_count = 0,
		_idsKey = "",
		_lockAt = nil,
		_winnerAt = nil,
		_winnerIndex = nil,
		_revealAt = nil,
		_revealed = false,
		_roulette = nil,
		_lastSecond = nil,
		_lastSplatIn = -math.huge,
		_sprays = {},
		_panelSprayed = false,
		_drops = 0,
		_label = "PICK A MAP",
		_low = false,
		_lowQuality = nil,
		_live = false,
		_deployed = false,
		_closable = false,
		_matchServer = false,
		_blur = nil,
		_blurSize = 0,
		_blurTarget = 0,
		_keysBound = false,
		_backBound = false,
		_watchdog = nil,
		_stepSerial = 0,
		_seenSerial = 0,
		_idleFrames = 0,
		_sounds = {},
		_userId = nil,
		_random = if options ~= nil then options.Random else nil,
		_versionAt = nil,
		_country = nil,
		_destroyed = false,
		_selected = nil,
		_fillKey = nil,
		_trackKey = nil,
		_hintKey = nil,
	}
	local self = setmetatable(fieldsInit, MapVotingScreenV2)
	local opts = self._options
	self._live = opts.Live ~= false and RunService:IsRunning() and RunService:IsClient() and Players.LocalPlayer ~= nil
	-- Card4 (C2): a copy of Card3 made before Card3 gets its button
	local card3 = guiAt(holder, "Card3")
	if card3 ~= nil and holder:FindFirstChild("Card4") == nil then
		local card4 = card3:Clone()
		card4.Name = "Card4"
		card4.ZIndex = card3.ZIndex + 1
		card4.Visible = false
		mark(card4)
		card4.Parent = holder
	end
	for index = 1, 4 do
		local frame = guiAt(holder, "Card" .. index)
		if frame ~= nil then
			table.insert(self._cards, buildCard(self, frame, index, frame:GetAttribute(RUNTIME) == true))
		end
	end
	-- runtime layers: droplets + flying splats above everything on the board; the winner's burst behind the cards
	local boardTop = 1
	for _, child in board:GetChildren() do
		if child:IsA("GuiObject") then
			boardTop = math.max(boardTop, child.ZIndex)
		end
	end
	self._fx = layer("FxLayer", board, boardTop + 1)
	self._burstLayer = layer("BurstLayer", holder, 0)
	local burstStash = stash.Burst
	if burstStash ~= nil and burstStash:IsA("ImageLabel") then
		local burst = burstStash:Clone()
		burst.Name = "Burst"
		burst.AnchorPoint = Vector2.new(0.5, 0.5)
		burst.Visible = false
		burst.ZIndex = 1
		mark(burst)
		burst.Parent = self._burstLayer
		self._burst = burst
		self._burstGroup = fadeGroup({ burst })
	end
	-- B9: a tap outside the panel (lobby only) — the Shield over the panel, title and bar takes the taps there
	local lowest = math.huge
	for _, child in screen:GetChildren() do
		if child:IsA("GuiObject") then
			lowest = math.min(lowest, child.ZIndex)
		end
	end
	self._outsideButton = hitButton("Outside", screen, (if lowest == math.huge then 1 else lowest) - 1)
	self._shieldButton = hitButton("Shield", board, math.max(1, holder.ZIndex - 1))
	table.insert(self._connections, self._outsideButton.Activated:Connect(function()
		self:_outside()
	end))
	-- the version line's country (as the Top 3)
	if parts.Version ~= nil then
		task.spawn(function()
			local player = Players.LocalPlayer
			if player == nil then
				return
			end
			local ok, code = pcall(function()
				return game:GetService("LocalizationService"):GetCountryRegionForPlayerAsync(player)
			end)
			if ok and type(code) == "string" and not self._destroyed then
				self._country = code
				self._versionAt = nil
			end
		end)
	end
	-- (2026-10-23, lead) every map picture is preloaded at bind: a picture shown for the first time used to land on its
	-- card blank and fill in a moment later (seen live: the TestingMap cards on their first vote). Live games only.
	if self._options.Pictures == nil and RunService:IsRunning() then
		task.spawn(function()
			local shared = ReplicatedStorage:WaitForChild("Shared", 10)
			local config = if shared ~= nil then shared:WaitForChild("Config", 10) else nil
			local module = if config ~= nil then config:WaitForChild("MapPictures", 10) else nil
			if module == nil or not module:IsA("ModuleScript") then
				return
			end
			local ok, pictures = pcall(require, module)
			if not ok or type(pictures) ~= "table" or type(pictures.Pictures) ~= "table" then
				return
			end
			-- (2026-11-06, live audit B2) through ImageLabel holders: bare "rbxassetid://" strings always reported
			-- Failure for images (ContentProvider can't tell their type), so the pictures were never warmed
			local holders = MapVotingScreenV2.pictureHolders(pictures.Pictures)
			if #holders > 0 and not self._destroyed then
				pcall(function()
					game:GetService("ContentProvider"):PreloadAsync(holders)
				end)
			end
			for _, holder in holders do
				holder:Destroy()
			end
		end)
	end
	self:_applyLayout(3)
	self:Reset()
	return self
end

------------------------------------------------------------------------------------------------
-- State
------------------------------------------------------------------------------------------------

-- The viewer's UserId (specs set _userId: Edit mode has no LocalPlayer).
function MapVotingScreenV2._me(self: MapVotingScreenV2): number?
	if self._userId ~= nil then
		return self._userId
	end
	if self._options.UserId ~= nil then
		return self._options.UserId
	end
	local player = Players.LocalPlayer
	return if player ~= nil then player.UserId else nil
end

function MapVotingScreenV2._vote(self: MapVotingScreenV2): any
	local rotation = self._store.Rotation
	return if rotation ~= nil then rotation.Vote else nil
end

function MapVotingScreenV2._buildView(self: MapVotingScreenV2, serverNow: number): ModeView?
	return VoteModel.buildModes(self:_vote(), serverNow, self._pending)
end

function MapVotingScreenV2._sound(self: MapVotingScreenV2, cue: string, volume: number?, pitch: number?)
	table.insert(self._sounds, cue)
	if #self._sounds > 40 then
		table.remove(self._sounds, 1)
	end
	local custom = self._options.PlaySound
	if custom ~= nil then
		safe(custom, cue, volume, pitch)
		return
	end
	if volume ~= nil or pitch ~= nil then
		local controller = audio()
		if controller ~= nil then
			local ok = pcall(function()
				controller:Play(cue, nil, { Volume = volume, Pitch = pitch })
			end)
			if ok then
				return
			end
		end
	end
	UiFx.PlaySound(cue)
end

-- The viewer takes part in the running round (the Player attribute Deployed, else the store's).
function MapVotingScreenV2._isDeployed(self: MapVotingScreenV2): boolean
	local player = Players.LocalPlayer
	if player ~= nil then
		local value = player:GetAttribute("Deployed")
		if type(value) == "boolean" then
			return value
		end
	end
	return self._store.Player.Deployed == true
end

-- A match server's vote (MatchVote, D1): everyone is in the next match there.
function MapVotingScreenV2._isMatchServer(self: MapVotingScreenV2): boolean
	local rotation = self._store.Rotation :: any
	if rotation ~= nil and rotation.Source == "Match" then
		return true
	end
	return ReplicatedStorage:GetAttribute("ServerRole") == "Match"
end

-- B9 / D15: only a lobby player (not deployed, not on a match server) may close the vote.
function MapVotingScreenV2._canClose(self: MapVotingScreenV2): boolean
	return not self._destroyed and not self:_isDeployed() and not self:_isMatchServer()
end

-- Cards take votes: open, not locked, more than one card (C3).
function MapVotingScreenV2._canPress(self: MapVotingScreenV2): boolean
	local view = self._view
	return view ~= nil and view.Phase == "Open" and self._lockAt == nil and self._count >= 2
end

function MapVotingScreenV2._isLow(self: MapVotingScreenV2): boolean
	if self._lowQuality ~= nil then
		return self._lowQuality == true
	end
	local custom = self._options.LowQuality
	if custom ~= nil then
		local ok, value = pcall(custom)
		return ok and value == true
	end
	return defaultLowQuality()
end

------------------------------------------------------------------------------------------------
-- Input
------------------------------------------------------------------------------------------------

function MapVotingScreenV2._hoverChanged(self: MapVotingScreenV2, card: Card, visual: string)
	local hot = visual == "Hot" or visual == "Pressed"
	if hot and card.HoverTarget == 0 then
		card.HoverAt = self._t
		if self:_canPress() and card.Option ~= nil then
			self:_sound(UiFx.Sounds.Hover)
		end
	end
	card.HoverTarget = if hot then 1 else 0
end

-- A press on card `index` (click, tap, gamepad A, a key): vote, change, your own card's hop, or UiError when locked.
function MapVotingScreenV2._activate(self: MapVotingScreenV2, index: number): boolean
	local card = self._cards[index]
	if self._destroyed or card == nil or card.Option == nil or index > self._count then
		return false
	end
	return self:_pick(card)
end

-- (2026-11-14, audit client_ui_hud#33) Spends one request of the copy of the server's RequestMapVote budget on the
-- binder's clock (QuitModel.trySpend's rule: VoteMargin s of refill kept in hand); false: the server would drop it.
local function spendVote(self: MapVotingScreenV2): boolean
	local burst, rate = MapVotingScreenV2.VoteBurst, MapVotingScreenV2.VotePerSecond
	local at = self._voteTokensAt
	local tokens = if at == nil then burst else math.min(burst, (self._voteTokens or burst) + math.max(0, self._t - at) * rate)
	if tokens + 1e-9 < 1 + MapVotingScreenV2.VoteMargin * rate then
		return false
	end
	self._voteTokens = tokens - 1
	self._voteTokensAt = self._t
	return true
end

function MapVotingScreenV2._pick(self: MapVotingScreenV2, card: Card): boolean
	local view = self._view or self:_buildView(self._serverNow)
	local option = card.Option
	if view == nil or option == nil then
		return false
	end
	if not self:_canPress() then
		self:_sound(UiFx.Sounds.Error) -- B5: locked: nothing is sent
		card.ShakeAt = self._t -- (PickAMap) M12
		return false
	end
	card.PressAt = self._t
	if view.MyVote == option.Id then
		-- B3b: your own card again: your splat hops
		local me = self:_me()
		local field = self._field
		if me ~= nil and field ~= nil then
			field:Hop(me)
		end
		self:_sound(UiFx.Sounds.Drip)
		return true
	end
	-- (2026-11-14, audit client_ui_hud#33) VoteCooldown: a change over the server's rate budget does nothing at all
	if MapVotingScreenV2.VoteCooldown == true and not spendVote(self) then
		return false
	end
	self:_sound(UiFx.Sounds.Confirm)
	self._pending = option.Id
	self._pendingAt = self._t
	self._view = self:_buildView(self._serverNow)
	safe(self._onVote, option.Id)
	return true
end

function MapVotingScreenV2._onKey(self: MapVotingScreenV2, input: InputObject): Enum.ContextActionResult
	if input.UserInputState ~= Enum.UserInputState.Begin or UserInputService:GetFocusedTextBox() ~= nil then
		return Enum.ContextActionResult.Pass
	end
	local index = VOTE_KEYS[input.KeyCode]
	if index ~= nil and self:_key(index) then
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end

function MapVotingScreenV2._onBack(self: MapVotingScreenV2, input: InputObject): Enum.ContextActionResult
	if input.UserInputState ~= Enum.UserInputState.Begin or UserInputService:GetFocusedTextBox() ~= nil then
		return Enum.ContextActionResult.Pass
	end
	if self:_key("Back") then
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass -- not in the lobby: Esc opens the Roblox menu as usual
end

-- B7: keys 1–4 while the screen is open and unlocked (live only).
function MapVotingScreenV2._bindKeys(self: MapVotingScreenV2, wanted: boolean)
	local bind = wanted and self._live and not self._destroyed
	if bind == self._keysBound then
		return
	end
	self._keysBound = bind
	if bind then
		local keys: { Enum.KeyCode } = {}
		for key in VOTE_KEYS do
			table.insert(keys, key)
		end
		pcall(function()
			ContextActionService:BindActionAtPriority(KEY_ACTION, function(_: string, _state: Enum.UserInputState, input: InputObject)
				return self:_onKey(input)
			end, false, KEY_PRIORITY, table.unpack(keys))
		end)
	else
		pcall(function()
			ContextActionService:UnbindAction(KEY_ACTION)
		end)
	end
end

-- B9: Esc / ButtonB while the screen is open (they close it only in the lobby; else they pass on).
function MapVotingScreenV2._bindBack(self: MapVotingScreenV2, wanted: boolean)
	local bind = wanted and self._live and not self._destroyed
	if bind == self._backBound then
		return
	end
	self._backBound = bind
	if bind then
		local function handler(_: string, _state: Enum.UserInputState, input: InputObject)
			return self:_onBack(input)
		end
		local ok = pcall(function()
			ContextActionService:BindActionAtPriority(BACK_ACTION, handler, false, KEY_PRIORITY, Enum.KeyCode.Escape, Enum.KeyCode.ButtonB)
		end)
		if not ok then
			pcall(function()
				ContextActionService:BindActionAtPriority(BACK_ACTION, handler, false, KEY_PRIORITY, Enum.KeyCode.ButtonB)
			end)
		end
	else
		pcall(function()
			ContextActionService:UnbindAction(BACK_ACTION)
		end)
	end
end

-- The lobby close path (the old X, D15): back to the lobby screen; its "Vote" button reopens the vote.
function MapVotingScreenV2.Close(self: MapVotingScreenV2): boolean
	if not self:_canClose() then
		return false
	end
	self:_bindKeys(false)
	self:_bindBack(false)
	self:_sound(UiFx.Sounds.Back)
	safe(self._onClose)
	return true
end

-- (test hook) a press on card `index`: the path a click / tap / gamepad A takes.
function MapVotingScreenV2._press(self: MapVotingScreenV2, index: number): boolean
	return self:_activate(index)
end

-- (test hook) a key: 1–4 vote (only while the keys are wanted: open and unlocked), "Back" = Esc / ButtonB.
function MapVotingScreenV2._key(self: MapVotingScreenV2, key: number | string): boolean
	if key == "Back" or key == "Escape" or key == "ButtonB" then
		return self:Close()
	end
	if type(key) ~= "number" or not self:_canPress() then
		return false
	end
	return self:_activate(key :: number)
end

-- (test hook) a tap outside the panel (B9).
function MapVotingScreenV2._outside(self: MapVotingScreenV2): boolean
	return self:Close()
end

-- The vote's answer (Notify MapVote, D19): a refused vote flies back (B11).
function MapVotingScreenV2.OnVoteAnswer(self: MapVotingScreenV2, data: any)
	if self._destroyed or type(data) ~= "table" or data.Ok ~= false then
		return
	end
	local pending = self._pending
	if pending ~= nil then
		local refused = if type(data.OptionId) == "string" then data.OptionId elseif type(data.MapId) == "string" then data.MapId else nil
		local matches = refused == nil or refused == pending
		if not matches and refused ~= nil then
			local view = self._view
			local options: { ModeOption } = if view ~= nil then view.Options else {}
			for _, option in options do
				if option.Id == pending and option.MapId == refused then
					matches = true
				end
			end
		end
		if matches then
			self._pending = nil
			for _, card in self._cards do
				if card.Option ~= nil and card.Option.Id == pending then
					card.ShakeAt = self._t -- (PickAMap) M12: the refused card shakes
				end
			end
		end
	end
	self._refusedAt = self._t
	self:_sound(UiFx.Sounds.Error)
	self._view = self:_buildView(self._serverNow)
end

-- (Studio previews / DevBridge VoteClick) a press on the card of `id` (an option Id, else a MapId).
function MapVotingScreenV2.Click(self: MapVotingScreenV2, id: string): boolean
	for index, card in self._cards do
		local option = card.Option
		if option ~= nil and index <= self._count and card.Frame.Visible and (option.Id == id or option.MapId == id) then
			self:_pick(card)
			return true
		end
	end
	return false
end

-- B6: your vote's card, else the middle card (UiScreens selects it as the screen shows, before the first Step: the
-- cards are laid out for the vote now and the chosen one is made selectable).
function MapVotingScreenV2.GetDefaultSelection(self: MapVotingScreenV2): GuiObject?
	local view = self._view or self:_buildView(Workspace:GetServerTimeNow())
	if view ~= nil and not self._destroyed then
		self:_syncOptions(view)
	end
	local index = VoteModel.defaultCard(view) or 2
	local card = self._cards[index] or self._cards[1]
	if card == nil then
		return nil
	end
	if card.Option ~= nil then
		setVisible(card.Frame, true)
		setVisible(card.Pick, true)
	end
	return card.Pick
end

------------------------------------------------------------------------------------------------
-- Layout, options
------------------------------------------------------------------------------------------------

function MapVotingScreenV2._applyLayout(self: MapVotingScreenV2, count: number)
	local layout = MapVotingScreenV2.layout(count, self._authored)
	self._layout = layout
	self._count = math.min(count, #self._cards)
	local holderBox = self._holderBox
	for index, card in self._cards do
		local box = layout.Cards[index]
		if box ~= nil then
			local position, size = toScale(box, holderBox)
			card.Position = position
			card.Size = size
		end
	end
	local p = self._p
	if p.Panel ~= nil then
		local position, size = toScale(layout.Panel, self._boardBox)
		setPosition(p.Panel, position)
		self._panelSize = size
	end
	if p.Bar ~= nil then
		local position, size = toScale(layout.Bar, self._boardBox)
		setPosition(p.Bar, position)
		setSize(p.Bar, size)
	end
	local position, size = toScale(layout.Shield, self._boardBox)
	setPosition(self._shieldButton, position)
	setSize(self._shieldButton, size)
	-- UiFx gamepad links: ← → over the shown cards, no wrap (B6)
	local list: { GuiObject } = {}
	for index = 1, self._count do
		table.insert(list, self._cards[index].Pick)
	end
	UiFx.LinkSelection(list, "Horizontal", false)
	for index = self._count + 1, #self._cards do
		local pick = self._cards[index].Pick :: any
		pick.NextSelectionLeft = nil
		pick.NextSelectionRight = nil
	end
	local field = self._field
	if field ~= nil then
		field:SetCards(math.max(1, self._count))
		field:SetRects(self:_rects())
	end
end

function MapVotingScreenV2._rects(self: MapVotingScreenV2): { VoterField.Rect }
	local rects: { VoterField.Rect } = {}
	local layout = self._layout
	for _, box in layout.Cards do
		table.insert(rects, { X = box.X - CARD.X * layout.Scale / 2, Y = box.Y - CARD.Y * layout.Scale / 2, Scale = layout.Scale })
	end
	return rects
end

-- The cards' options: texts, mode tags, REPLAY!, pictures (only when they change).
function MapVotingScreenV2._syncOptions(self: MapVotingScreenV2, view: ModeView)
	local ids: { string } = {}
	for _, option in view.Options do
		table.insert(ids, option.Id)
	end
	local idsKey = table.concat(ids, "|")
	if idsKey ~= self._idsKey then
		-- (an admin pin can swap a card's option mid-vote, the lead 2026-10-22) re-keyed by option Id: the cards that
		-- stay keep their voters where they are, a swapped card lands again, its dropped ballots dry away (Sync)
		self._idsKey = idsKey
		self:_applyLayout(math.max(1, #view.Options))
	end
	for index, card in self._cards do
		local option = if index <= self._count then view.Options[index] else nil
		local previous = card.Option
		card.Option = option
		if option == nil then
			continue
		end
		if previous ~= nil and previous.Id ~= option.Id then
			card.EnterAt = self._t
		end
		local key = table.concat({ option.Id, option.Name, option.Mode, tostring(option.Replay) }, "|")
		if key == card.Key then
			continue
		end
		card.Key = key
		-- the map's picture (MapPictures.For); none: the Picture hides and the card's own face shows (the template's
		-- stand-in would name the wrong map; the lead, 2026-10-22)
		local found = VoteModel.mapPicture(option.MapId, option.ModeId, self._options.Pictures)
		card.PictureShown = found ~= nil
		local picture = found or card.PictureImage
		if card.Name ~= nil then
			setText((card.Name :: Unit).Text, string.upper(option.Name)) -- (PickAMap) D6: upper-case, as drawn
		end
		if card.Tag ~= nil then
			setText((card.Tag :: Unit).Text, option.Mode)
		end
		for _, image in card.Pictures do -- (PickAMap) the Rest picture and the Selected one
			if image.Image ~= picture then
				image.Image = picture
			end
		end
	end
end

------------------------------------------------------------------------------------------------
-- The frame loop
------------------------------------------------------------------------------------------------

function MapVotingScreenV2._open(self: MapVotingScreenV2)
	self._opened = true
	self._openedAt = self._t
	self._forceUntil = self._t + FORCE_AFTER_OPEN
	self._quiet = true -- whoever is on the field already shows at rest (E6 / V7)
	self._panelSprayed = false
	self._low = self:_isLow()
	self:_clearSprays()
	for _, card in self._cards do
		card.Hover = 0
		card.PressAt = nil
	end
	if self._field == nil then
		self._field = VoterField.new({
			Cards = math.max(1, self._count),
			Rects = self:_rects(),
			Size = CARD,
			Tag = PICKAMAP_TAG,
			Random = self._random or Random.new(),
			Clock = self._t,
			Me = self:_me(),
		})
	end
end

function MapVotingScreenV2.Step(self: MapVotingScreenV2, frame: FrameInfo)
	if self._destroyed then
		return
	end
	local now = if type(frame.Now) == "number" and frame.Now == frame.Now then frame.Now else self._t
	local last = self._lastNow
	local dt = if last ~= nil then math.clamp(now - last, 0, 0.25) else 0
	local reopened = last ~= nil and now - last > REOPEN_GAP
	self._lastNow = now
	self._t += dt
	self._stepSerial += 1
	self._serverNow = if type(frame.ServerNow) == "number" and frame.ServerNow == frame.ServerNow then frame.ServerNow else Workspace:GetServerTimeNow()
	if not self._opened or reopened then
		self:_open()
	end
	local vote = self:_vote()
	-- B3: a vote just sent shows until the server's MyVote names it (or PENDING_TIMEOUT)
	local pending = self._pending
	if pending ~= nil then
		local server = VoteModel.buildModes(vote, self._serverNow, nil)
		if self._t - self._pendingAt > PENDING_TIMEOUT or (server ~= nil and server.MyVote == pending) then
			self._pending = nil
		end
	end
	local view = self:_buildView(self._serverNow)
	if view ~= nil and self._pending ~= nil and view.WinnerOptionId == nil and view.MyVote ~= self._pending then
		self._pending = nil -- its option went away (an admin pin swapped the card)
	end
	self._view = view
	local field = self._field :: VoterField.Field
	field:Step(self._t - field.Clock) -- the field's clock is the screen's (0 the frame it is made)
	if view == nil then
		for _, card in self._cards do
			card.Option = nil
			setVisible(card.Frame, false)
		end
		self:_bindKeys(false)
		return
	end
	self:_syncOptions(view)
	self:_phases(view)
	self:_environment(view)
	self:_syncVoters(view)
	self:_draw(view, dt)
	self:_stepSprays()
	self:_watch()
end

function MapVotingScreenV2._phases(self: MapVotingScreenV2, view: ModeView)
	local t = self._t
	-- R1: the lock (time up, or a winner first)
	if view.Phase ~= "Open" and self._lockAt == nil then
		self._lockAt = t
		self:_sound(UiFx.Sounds.VoteLock)
		if not self._low then
			local bar = self._layout.Bar
			self:_spray(self._fx, Vector2.new(bar.X, bar.Y), 60, { Squash = 0.8, Drag = 9 }, InkSplat.drops(12, { Distance = { 0.3, 0.8 }, Size = { 10, 20 }, Hold = 0.28 }, 33), DROP_BAR, 1, self._boardBox)
		end
	end
	-- the winner: a roulette over the tied cards (R2, D14), else at once (R3)
	local winnerId = view.WinnerOptionId
	if winnerId ~= nil and self._winnerAt == nil then
		self._winnerAt = t
		local lockAt = self._lockAt :: number
		local winnerIndex = 1
		for index, option in view.Options do
			if option.Id == winnerId then
				winnerIndex = index
			end
		end
		self._winnerIndex = winnerIndex
		local candidates = VoteModel.rouletteCandidates(view)
		if candidates ~= nil and #candidates >= 2 then
			local start = math.max(lockAt + ROULETTE_DELAY, t)
			self._roulette = { Candidates = candidates, Winner = winnerIndex, Start = start, Hops = VoteModel.rouletteHops(), Played = 0 }
			self._revealAt = start + VoteModel.ROULETTE.Length
		else
			self._revealAt = math.max(t, lockAt + LOCK_REVEAL)
		end
	end
	local roulette = self._roulette
	if roulette ~= nil and not self._revealed then
		local rt = t - roulette.Start
		for k = roulette.Played + 1, #roulette.Hops do
			if roulette.Hops[k] <= rt then
				roulette.Played = k
				self:_sound(UiFx.Sounds.VoteTick, nil, ROULETTE_PITCH) -- S8
			else
				break
			end
		end
	end
	local revealAt = self._revealAt
	if revealAt ~= nil and t >= revealAt and not self._revealed then
		self._revealed = true
		self:_setLabel("NEXT!") -- R5 / D13
		if t - (self._lockAt or t) > 0.3 then
			self:_sound(UiFx.Sounds.VoteLock) -- S7: the reveal after a roulette
		end
		local index = self._winnerIndex
		if not self._low and index ~= nil then
			local box = self._layout.Cards[index]
			if box ~= nil then
				self:_spray(self._fx, Vector2.new(box.X, box.Y), 240, { Squash = 0.6, Drag = 9 }, InkSplat.drops(12, { Distance = { 0.25, 0.65 }, Size = { 16, 34 }, Hold = 0.32 }, 91), DROP_BURST, 1, self._boardBox)
			end
		end
	end
	-- S6: a tick each second of the last five
	if view.Phase == "Open" and view.SecondsLeft <= 5 and view.SecondsLeft >= 1 and view.SecondsLeft ~= self._lastSecond then
		self._lastSecond = view.SecondsLeft
		self:_sound(UiFx.Sounds.VoteTick)
	end
	-- C3: a single option is no vote: it shows as NEXT!
	if self._count < 2 then
		self:_setLabel("NEXT!")
	end
end

function MapVotingScreenV2._environment(self: MapVotingScreenV2, view: ModeView)
	self._deployed = self:_isDeployed()
	self._matchServer = self:_isMatchServer()
	self._closable = not self._deployed and not self._matchServer
	local lobby = self._closable
	local v = self._t - self._openedAt
	local u = outCubic(v / 0.4)
	-- E1: the tint (#0B0816) and the blur; lobby players get the lighter one
	local tint = self._p.Tint
	if tint ~= nil then
		local target = 1 - (if lobby then LOBBY_TINT else MATCH_TINT) * u
		if math.abs(tint.BackgroundTransparency - target) > 1e-3 then
			tint.BackgroundTransparency = target
		end
	end
	self._blurTarget = if self._low then 0 else (if lobby then LOBBY_BLUR else MATCH_BLUR)
	self:_setBlur(self._blurTarget * u)
	self:_bindKeys(self:_canPress())
	self:_bindBack(true)
end

function MapVotingScreenV2._setBlur(self: MapVotingScreenV2, size: number)
	self._blurSize = size
	local parent = self._options.BlurParent or (if self._live then Lighting else nil)
	if parent == nil then
		return
	end
	local blur = self._blur
	if size <= 0.01 then
		if blur ~= nil then
			blur:Destroy()
			self._blur = nil
		end
		return
	end
	if blur == nil or blur.Parent == nil then
		local existing = parent:FindFirstChild(BLUR_NAME)
		if existing ~= nil and existing:IsA("BlurEffect") then
			blur = existing
		else
			local made = Instance.new("BlurEffect")
			made.Name = BLUR_NAME
			made.Size = 0
			made.Archivable = false
			mark(made)
			made.Parent = parent
			blur = made
		end
		self._blur = blur
	end
	local effect = blur :: BlurEffect
	if math.abs(effect.Size - size) > 0.01 then
		effect.Size = size
	end
end

-- X1 + B7: when MatchHud stops stepping the screen (it hid), the keys go and the blur lifts (live only).
function MapVotingScreenV2._watch(self: MapVotingScreenV2)
	if self._watchdog ~= nil or not self._live or self._destroyed then
		return
	end
	self._watchdog = RunService.Heartbeat:Connect(function(dt: number)
		if self._destroyed then
			return
		end
		if self._stepSerial ~= self._seenSerial then
			self._seenSerial = self._stepSerial
			self._idleFrames = 0
			if self._gui.Enabled then
				return
			end
		end
		self._idleFrames += 1
		if self._idleFrames < 3 and self._gui.Enabled then
			return
		end
		self:_bindKeys(false)
		self:_bindBack(false)
		local size = self._blurSize - math.max(self._blurTarget, 1) / BLUR_LIFT * dt
		self:_setBlur(math.max(0, size))
		if self._blur == nil then
			local watchdog = self._watchdog
			self._watchdog = nil
			if watchdog ~= nil then
				watchdog:Disconnect()
			end
		end
	end)
end

function MapVotingScreenV2._syncVoters(self: MapVotingScreenV2, view: ModeView)
	local field = self._field :: VoterField.Field
	local me = self:_me()
	field:SetMe(me)
	local lists: { { number } } = {}
	for index, option in view.Options do
		if index > self._count then
			break
		end
		lists[index] = VoteModel.shownVotersOf(option, me, view.MyVote)
	end
	local quiet = self._quiet
	self._quiet = false
	local events = field:Sync(lists, quiet)
	if quiet then
		field:Settle(0.5)
	end
	for _, event in events do
		if event.Kind == "Arrive" then
			local voter = field:Get(event.UserId)
			local card = self._cards[event.Card]
			if voter ~= nil and card ~= nil and not self._low then
				self:_spray(card.Voters, Vector2.new(voter.X, voter.Y), 34, { Drag = 12 }, InkSplat.drops(5, { Distance = { 0.3, 0.7 }, Size = { 8, 15 }, Hold = 0.25 }, event.UserId % 997 + 1), WHITE, 1, nil)
			end
			if event.UserId ~= me and self._t - self._lastSplatIn >= SPLAT_IN_GAP then
				self._lastSplatIn = self._t
				self:_sound(UiFx.Sounds.SplatIn, SPLAT_IN_VOLUME) -- S5 / D21
			end
		end
	end
end

------------------------------------------------------------------------------------------------
-- Drawing
------------------------------------------------------------------------------------------------

function MapVotingScreenV2._setLabel(self: MapVotingScreenV2, text: string)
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

function MapVotingScreenV2._roulettePick(self: MapVotingScreenV2): number?
	local roulette = self._roulette
	if roulette == nil or self._revealed then
		return nil
	end
	local rt = self._t - roulette.Start
	if rt < 0 then
		return nil
	end
	return VoteModel.rouletteAt(rt, roulette.Candidates, roulette.Winner, roulette.Hops)
end

-- s since card `index` started landing: its turn in the entrance (0.30 / 0.42 / 0.54 s, E4), or since its option
-- changed mid-vote.
function MapVotingScreenV2._cardTime(self: MapVotingScreenV2, card: Card, index: number, v: number): number
	local enter = card.EnterAt
	if enter ~= nil and enter >= self._openedAt then
		return self._t - enter
	end
	return v - (0.18 + 0.07 * (index - 1)) -- (PickAMap) M1: 0.18 + 0.07 i
end

function MapVotingScreenV2._drawCard(self: MapVotingScreenV2, card: Card, index: number, view: ModeView, v: number, dt: number, force: boolean)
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

function MapVotingScreenV2._splatFor(self: MapVotingScreenV2, userId: number, mine: boolean): Splat?
	local existing = self._splats[userId]
	if existing ~= nil then
		return existing
	end
	local stash = self._stash.VoterSplat
	if stash == nil then
		return nil
	end
	local frame = stash:Clone()
	frame.Name = "Voter_" .. tostring(userId)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Visible = false
	frame.ZIndex = if mine then 2 else 1
	mark(frame)
	local head = guiAt(frame, "Head")
	local photoFound = find(head, "Photo")
	local photo: ImageLabel? = if photoFound ~= nil and photoFound:IsA("ImageLabel") then photoFound else nil
	if photo ~= nil and userId > 0 then
		photo.Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", math.floor(userId))
	end
	local ring = guiAt(frame, "Ring")
	if ring ~= nil then
		ring.Visible = mine -- V6: yours wears the lavender ring
	end
	local splatImage = guiAt(frame, "Splat")
	local splat: Splat = {
		UserId = userId,
		Frame = frame,
		Pose = poseOf(frame),
		Group = fadeGroup({ splatImage }),
		Head = head,
		HeadPose = if head ~= nil then poseOf(head) else nil,
		HeadGroup = fadeGroup({ head, ring }),
		Ring = ring,
		Mine = mine,
		Layer = nil,
		Landed = nil,
	}
	self._splats[userId] = splat
	return splat
end

function MapVotingScreenV2._drawVoters(self: MapVotingScreenV2, v: number, force: boolean)
	local field = self._field :: VoterField.Field
	local t = self._t
	local me = self:_me()
	local seen: { [number]: boolean } = {}
	local revealAt = self._revealAt
	local revealed = self._revealed and revealAt ~= nil
	local board = self._boardBox
	for _, voter in field:List() do
		local card = self._cards[voter.Card]
		if card == nil or voter.Card > self._count then
			continue
		end
		local mine = voter.UserId == me
		local splat = self:_splatFor(voter.UserId, mine)
		if splat == nil then
			continue
		end
		seen[voter.UserId] = true
		if splat.Mine ~= mine then
			splat.Mine = mine
			setVisible(splat.Ring, mine)
			splat.Frame.ZIndex = if mine then 2 else 1
		end
		local flying = field:Flying(voter)
		local layerNow: Instance = if flying ~= nil then self._fx else card.Voters
		if splat.Layer ~= layerNow then
			splat.Layer = layerNow
			splat.Frame.Parent = layerNow
		end
		-- V2: the splat splats on (InkSplat Splat at 2x), the headshot pops a beat later; quiet ones are at rest
		local since = t - voter.ArrivedAt
		local q = if voter.Quiet then AT_REST else land(since, PRESETS.Splat, 2, voter.Sign)
		local scale = q.Scale
		local alpha = q.Alpha
		local rotation = q.Rotation
		if flying ~= nil then
			scale = 1 + 0.25 * math.sin(math.pi * flying) -- B4: lifts on its way
			alpha = 1
			rotation = 0
		elseif voter.LandedAt ~= nil then
			local lt = t - (voter.LandedAt :: number)
			if lt >= 0 and lt < 0.3 then
				scale *= 1 + 0.12 * math.sin(lt * 2 * math.pi * 3.3) * math.exp(-lt / 0.1) -- lands with a squash
			end
			if splat.Landed ~= voter.LandedAt then
				splat.Landed = voter.LandedAt
				if not self._low then
					self:_spray(card.Voters, Vector2.new(voter.X, voter.Y), 34, { Drag = 12 }, InkSplat.drops(5, { Distance = { 0.3, 0.7 }, Size = { 8, 15 }, Hold = 0.25 }, voter.UserId % 991 + 7), WHITE, 1, nil)
				end
			end
		end
		-- E6: a splat shows once its card has landed
		alpha *= clamp01((self:_cardTime(card, voter.Card, v) - 0.2) / 0.2)
		local left = voter.LeftAt
		if left ~= nil then
			local d = dry(t - left, 2) -- V4: dries away
			alpha *= d.Alpha
			scale *= d.Scale
		end
		if revealed then
			local rt = t - (revealAt :: number)
			if voter.Card == self._winnerIndex then
				scale *= punch(rt - 0.15 - voter.Beat * 0.04, 1.18, 1.4) -- R3: the winner's voters bounce in turn
			else
				alpha *= 1 - 0.45 * outCubic(rt / 0.3) -- R4
			end
		end
		local hopAt = voter.HopAt
		if hopAt ~= nil then
			scale *= punch(t - hopAt, 1.2, 1.3) -- B3b
		end
		local size = voter.Size * (if mine then 1.15 else 1)
		setVisible(splat.Frame, alpha > 0.01)
		setScale(splat.Pose, scale * size)
		setRotation(splat.Frame, rotation + 6 * math.sin(t * 1.3 + voter.Wobble))
		if flying ~= nil then
			local position = field:BoardPosition(voter)
			local cardScale = self._layout.Scale
			setPosition(splat.Frame, UDim2.fromScale((position.X - (board.X - board.W / 2)) / board.W, (position.Y - (board.Y - board.H / 2)) / board.H))
			setSize(splat.Frame, UDim2.fromScale(SPLAT_PX * cardScale / board.W, SPLAT_PX * cardScale / board.H))
		else
			setPosition(splat.Frame, UDim2.fromScale(voter.X / CARD.X, voter.Y / CARD.Y))
			setSize(splat.Frame, UDim2.fromScale(SPLAT_PX / CARD.X, SPLAT_PX / CARD.Y))
		end
		setAlpha(splat.Group, alpha, force)
		local head = if voter.Quiet then AT_REST else land(since - 0.06, PRESETS.Dot, 2)
		if flying ~= nil then
			head = AT_REST
		end
		setScale(splat.HeadPose, head.Scale)
		setAlpha(splat.HeadGroup, alpha * head.Alpha, force)
	end
	for userId, splat in self._splats do
		if not seen[userId] then
			splat.Frame:Destroy()
			self._splats[userId] = nil
		end
	end
end

function MapVotingScreenV2._drawPlus(self: MapVotingScreenV2, card: Card, index: number, v: number)
	local field = self._field :: VoterField.Field
	local plus = field:Plus(index)
	local t = self._t
	if plus > 0 then
		if card.Plus == 0 then
			card.PlusFirst = t
		end
		if plus > card.Plus then
			card.PlusLast = t
		end
	end
	card.Plus = plus
	local splat = card.PlusSplat
	if plus <= 0 then
		if splat ~= nil then
			setVisible(splat.Frame, false)
		end
		return
	end
	if splat == nil then
		local stash = self._stash.PlusSplat
		if stash == nil then
			return
		end
		local frame = stash:Clone()
		frame.Name = "Plus"
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.fromScale(PLUS_AT.X / CARD.X, PLUS_AT.Y / CARD.Y)
		frame.Size = UDim2.fromScale(SPLAT_PX / CARD.X, SPLAT_PX / CARD.Y)
		frame.ZIndex = 3
		mark(frame)
		frame.Parent = card.Voters
		splat = {
			UserId = 0,
			Frame = frame,
			Pose = poseOf(frame),
			Group = fadeGroup({ frame }),
			Head = nil,
			HeadPose = nil,
			HeadGroup = { Entries = {}, Alpha = 1 },
			Ring = nil,
			Mine = false,
			Layer = card.Voters,
			Landed = nil,
		}
		card.PlusSplat = splat
	end
	local s = splat :: Splat
	local count = s.Frame:FindFirstChild("Count")
	if count ~= nil and count:IsA("TextLabel") then
		setText(count, "+" .. tostring(plus))
	end
	local q = land(t - (card.PlusFirst or t), PRESETS.Splat, 2)
	local pp = punch(t - (card.PlusLast or t), 1.15, 1.2)
	local gate = clamp01((self:_cardTime(card, index, v) - 0.2) / 0.2)
	setVisible(s.Frame, q.Alpha * gate > 0.01)
	setScale(s.Pose, q.Scale * pp * 0.9)
	setRotation(s.Frame, q.Rotation)
	setAlpha(s.Group, q.Alpha * gate, t < self._forceUntil)
end

function MapVotingScreenV2._drawBar(self: MapVotingScreenV2, view: ModeView, v: number, force: boolean)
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

function MapVotingScreenV2._drawBurst(self: MapVotingScreenV2, force: boolean)
	local burst = self._burst
	if burst == nil then
		return
	end
	local revealAt = self._revealAt
	local index = self._winnerIndex
	if not self._revealed or revealAt == nil or index == nil or self._low then
		setVisible(burst, false)
		return
	end
	local rt = self._t - revealAt
	local k = InkSplat.burst(at(rt, 2.2))
	local box = self._layout.Cards[index]
	if box == nil or k.Alpha <= 0.001 or rt > 1.2 then
		setVisible(burst, false)
		return
	end
	local holder = self._holderBox
	local position = toScale({ X = box.X, Y = box.Y, W = 520, H = 520 }, holder)
	local size = 520 * k.Scale * 1.25
	setVisible(burst, true)
	setPosition(burst, position)
	setSize(burst, UDim2.fromScale(size / holder.W, size / holder.H))
	setAlpha(self._burstGroup, k.Alpha * 0.55, true)
end

function MapVotingScreenV2._drawVersion(self: MapVotingScreenV2)
	local version = self._p.Version
	if version == nil then
		return
	end
	local second = math.floor(self._t / VERSION_EVERY)
	if self._versionAt == second then
		return
	end
	self._versionAt = second
	local model = loadoutModel()
	if model ~= nil and type(model.version) == "function" then
		local player = Players.LocalPlayer
		local ping = if player ~= nil then player:GetNetworkPing() * 1000 else nil
		local ok, text = pcall(model.version, game.PlaceVersion, self._country, ping)
		if ok and type(text) == "string" and version.Text ~= text then
			version.Text = text
		end
	end
end

------------------------------------------------------------------------------------------------
-- Droplets
------------------------------------------------------------------------------------------------

-- Throws `drops` from `centre` (design px of `layerOf`, the board when `box` is given, else a card's 393 x 210).
function MapVotingScreenV2._spray(
	self: MapVotingScreenV2,
	layerOf: GuiObject,
	centre: Vector2,
	radius: number,
	options: InkSplat.SprayOptions,
	drops: { InkSplat.Drop },
	color: Color3,
	alpha: number,
	box: Box?
)
	local stash = self._stash.Drop
	if stash == nil or #drops == 0 or MapVotingScreenV2.InkFx ~= true then -- (PickAMap) D9: no ink
		return
	end
	local size = if box ~= nil then Vector2.new(box.W, box.H) else CARD
	local images: { GuiObject } = {}
	for _ = 1, #drops do
		self._drops += 1
		local image = stash:Clone()
		image.Name = "Drop_" .. tostring(self._drops)
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.Visible = false
		image.ZIndex = 4
		if image:IsA("ImageLabel") then
			image.ImageColor3 = color
		end
		mark(image)
		image.Parent = layerOf
		table.insert(images, image)
	end
	local longest = 0
	for _, drop in drops do
		longest = math.max(longest, InkSplat.dropEnd(drop, options))
	end
	table.insert(self._sprays, {
		Layer = layerOf,
		LayerSize = size,
		Centre = centre,
		Radius = radius,
		Options = options,
		TimeScale = 2,
		Drops = drops,
		Images = images,
		Start = self._t,
		Alpha = alpha,
		Ends = self._t + longest * 2 / InkSplat.TimeScale + 0.05,
	})
end

function MapVotingScreenV2._stepSprays(self: MapVotingScreenV2)
	local t = self._t
	for index = #self._sprays, 1, -1 do
		local spray = self._sprays[index]
		if t >= spray.Ends or spray.Layer.Parent == nil then
			for _, image in spray.Images do
				image:Destroy()
			end
			table.remove(self._sprays, index)
			continue
		end
		local size = spray.LayerSize
		for k, drop in spray.Drops do
			local image = spray.Images[k]
			local pose = InkSplat.drop(at(t - spray.Start, spray.TimeScale), drop, spray.Radius, spray.Options, 1)
			if pose == nil then
				setVisible(image, false)
				continue
			end
			setVisible(image, true)
			setPosition(image, UDim2.fromScale((spray.Centre.X + pose.X) / size.X, (spray.Centre.Y + pose.Y) / size.Y))
			setSize(image, UDim2.fromScale(math.max(1, pose.Width) / size.X, math.max(1, pose.Height) / size.Y))
			setRotation(image, pose.Rotation)
			local target = 1 - pose.Alpha * spray.Alpha
			local label = image :: any
			if image:IsA("ImageLabel") and label.ImageTransparency ~= target then
				label.ImageTransparency = target
			end
		end
	end
end

function MapVotingScreenV2._clearSprays(self: MapVotingScreenV2)
	for _, spray in self._sprays do
		for _, image in spray.Images do
			image:Destroy()
		end
	end
	table.clear(self._sprays)
end

------------------------------------------------------------------------------------------------
-- Reset / Inspect / Destroy
------------------------------------------------------------------------------------------------

-- A new vote (MatchHud: Voting / Loading begins): every per-vote state starts over; the next Step opens the screen.
function MapVotingScreenV2.Reset(self: MapVotingScreenV2)
	self._pending = nil
	self._pendingAt = -math.huge
	self._refusedAt = nil
	self._lockAt = nil
	self._winnerAt = nil
	self._winnerIndex = nil
	self._revealAt = nil
	self._revealed = false
	self._roulette = nil
	self._lastSecond = nil
	self._lastSplatIn = -math.huge
	self._field = nil
	for _, splat in self._splats do
		splat.Frame:Destroy()
	end
	table.clear(self._splats)
	self:_clearSprays()
	for _, card in self._cards do
		card.Option = nil
		card.Key = ""
		card.MineAlpha = 0
		card.PressAt = nil
		card.HoverAt = nil
		card.Plus = 0
		card.PlusFirst = nil
		card.PlusLast = nil
		card.EnterAt = nil
		if card.PlusSplat ~= nil then
			card.PlusSplat.Frame:Destroy()
			card.PlusSplat = nil
		end
		setVisible(card.Mine, false)
		setVisible(card.Glow, false)
		setVisible(card.Focus, false)
		setVisible(card.Dim, false)
		setVisible(card.Glint, false)
	end
	if self._burst ~= nil then
		setVisible(self._burst, false)
	end
	local p = self._p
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
	self:_setLabel("PICK A MAP")
	self._opened = false
	self._idsKey = ""
	self._view = nil
	self._quiet = true
end

function MapVotingScreenV2.Inspect(self: MapVotingScreenV2): { [string]: any }
	local view = self._view
	local field = self._field
	local base: { [string]: any } = {
		Design = MapVotingScreenV2.Design,
		Look = MapVotingScreenV2.Look,
		Selected = self._selected,
		Device = self._p.DeviceKey,
		Hints = self._p.Hints ~= nil and (self._p.Hints :: GuiObject).Visible,
		Open = view ~= nil,
		Label = self._label,
		Blur = self._blurTarget,
		BlurSize = self._blurSize,
		BlurInstance = self._blur ~= nil and self._blur.Parent ~= nil,
		Closable = self:_canClose(),
		Deployed = self._deployed,
		MatchServer = self._matchServer,
		LowQuality = self._low,
		Live = self._live,
		Keys = self:_canPress() and self._count >= 2,
		KeysBound = self._keysBound,
		Pending = self._pending,
		Refused = self._refusedAt ~= nil,
		Sounds = table.clone(self._sounds),
		Time = self._t,
		Opened = self._t - self._openedAt,
		Count = self._count,
		Sprays = #self._sprays,
		Sparkles = {},
	}
	local p = self._p
	for side = 0, 1 do
		local sparkle = if side == 0 then p.SparkleL else p.SparkleR
		local rest = if side == 0 then p.SparkleLRest else p.SparkleRRest
		local pose = if side == 0 then p.SparkleLPose else p.SparkleRPose
		if sparkle ~= nil then
			table.insert(base.Sparkles, {
				Shown = sparkle.Visible,
				Scale = if pose ~= nil then pose.Scale else 0,
				Rotation = sparkle.Rotation - (if rest ~= nil then rest.Rotation else 0),
			})
		end
	end
	if view == nil then
		return base
	end
	local options: { string } = {}
	local cards: { any } = {}
	for index, option in view.Options do
		table.insert(options, string.format("%s=%d%s%s%s", option.Id, option.Votes, if option.Mine then " (mine)" else "", if option.Winner then " (winner)" else "", if option.Replay then " (replay)" else ""))
		local card = self._cards[index]
		if card == nil or index > self._count then
			continue
		end
		local voters: { number } = {}
		local scale: number? = nil
		local splats = 0
		if field ~= nil then
			for _, voter in field:List() do
				if voter.Card == index and voter.LeftAt == nil then
					splats += 1
					table.insert(voters, voter.UserId)
					scale = voter.Scale
				end
			end
		end
		table.sort(voters)
		local plus = card.PlusSplat
		local count = if plus ~= nil then plus.Frame:FindFirstChild("Count") else nil
		table.insert(cards, {
			Id = option.Id,
			MapId = option.MapId,
			ModeId = option.ModeId,
			Mode = if card.Tag ~= nil and (card.Tag :: Unit).Text ~= nil then ((card.Tag :: Unit).Text :: TextLabel).Text else option.Mode,
			Title = if card.Name ~= nil and (card.Name :: Unit).Text ~= nil then ((card.Name :: Unit).Text :: TextLabel).Text else option.Name,
			Picture = if card.Picture ~= nil and card.PictureShown then (card.Picture :: ImageLabel).Image else nil,
			PictureShown = card.PictureShown,
			PictureOffset = if card.Picture ~= nil
				then {
					X = (card.Picture :: ImageLabel).Position.X.Scale - card.PicturePosition.X.Scale,
					Y = (card.Picture :: ImageLabel).Position.Y.Scale - card.PicturePosition.Y.Scale,
				}
				else nil,
			PictureScale = if card.PicturePose ~= nil then (card.PicturePose :: UIScale).Scale else nil,
			Drift = card.DriftX > 0,
			Replay = option.Replay,
			ReplayShown = card.Replay ~= nil and (card.Replay :: Unit).Frame.Visible,
			Votes = option.Votes,
			Splats = splats,
			Voters = voters,
			SplatScale = scale,
			Plus = if field ~= nil then field:Plus(index) else 0,
			PlusText = if count ~= nil and count:IsA("TextLabel") and plus ~= nil and plus.Frame.Visible then count.Text else nil,
			Mine = option.Mine,
			MineAlpha = card.MineAlpha,
			Focus = card.FocusGroup.Alpha,
			Hover = card.Hover,
			Dim = card.DimNow,
			Selected = card.Sel,
			RestShown = card.RestLook ~= nil and (card.RestLook :: GuiObject).Visible,
			SelectedShown = card.SelLook ~= nil and (card.SelLook :: GuiObject).Visible,
			Glow = card.WinGlowGroup.Alpha,
			Look = if card.Look ~= nil then (card.Look :: UIScale).Scale else 1,
			Scale = card.Pose.Scale,
			Width = card.Size.X.Scale, -- Scale of the Cards holder (the layout's card width)
			X = card.Position.X.Scale,
			Visible = card.Frame.Visible,
		})
	end
	local roulette = self._roulette
	local rouletteInfo: any = false
	if roulette ~= nil then
		local pick = self:_roulettePick()
		local candidates: { string } = {}
		for _, index in roulette.Candidates do
			local option = view.Options[index]
			table.insert(candidates, if option ~= nil then option.Id else tostring(index))
		end
		rouletteInfo = {
			Active = pick ~= nil,
			Focus = if pick ~= nil and view.Options[pick] ~= nil then view.Options[pick].Id else nil,
			Candidates = candidates,
			Hops = roulette.Played,
			Winner = if view.Options[roulette.Winner] ~= nil then view.Options[roulette.Winner].Id else nil,
		}
	end
	local _, fraction = VoteModel.voteClock(view.EndsAt, self._serverNow, VoteModel.voteSeconds())
	base.Phase = if self._revealed then "Revealed" elseif view.Phase ~= "Open" or self._lockAt ~= nil then "Locked" else "Open"
	base.SecondsLeft = view.SecondsLeft
	base.Total = view.Total
	base.MyVote = view.MyVote
	base.Winner = view.WinnerOptionId
	base.Options = options
	base.Cards = cards
	base.BarFrac = fraction
	base.Roulette = rouletteInfo
	base.Revealed = self._revealed
	return base
end

function MapVotingScreenV2.Destroy(self: MapVotingScreenV2)
	if self._destroyed then
		return
	end
	self:_bindKeys(false)
	self:_bindBack(false)
	self._destroyed = true
	local watchdog = self._watchdog
	self._watchdog = nil
	if watchdog ~= nil then
		watchdog:Disconnect()
	end
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	local blur = self._blur
	self._blur = nil
	if blur ~= nil then
		blur:Destroy()
	end
	self:_clearSprays()
	for _, splat in self._splats do
		splat.Frame:Destroy()
	end
	table.clear(self._splats)
	-- the authored look back
	local p = self._p
	for _, rest in p.Rests do
		local object = rest.Object
		if object.Parent ~= nil then
			object.Position = rest.Position
			object.Size = rest.Size
			object.Rotation = rest.Rotation
			object.Visible = rest.Visible
		end
	end
	if p.Tint ~= nil then
		(p.Tint :: GuiObject).BackgroundTransparency = 1
	end
	for _, group in { p.TrackGroup, p.FillGroup, p.ShineGroup } do
		setAlpha(group, 1, true)
	end
	setAlpha(p.FlashGroup, 0, true)
	for _, card in self._cards do
		if card.Handle ~= nil then
			pcall(function()
				card.Handle:Destroy()
			end)
		end
		if card.Made then
			card.Frame:Destroy()
			continue
		end
		local rest = card.Rest
		card.Frame.Position = rest.Position
		card.Frame.Size = rest.Size
		card.Frame.Rotation = rest.Rotation
		card.Frame.Visible = rest.Visible
		for _, unit in { card.Name, card.Tag, card.Replay } :: { Unit? } do
			if unit ~= nil then
				setAlpha(unit.Group, 1, true)
				unit.Frame.Rotation = unit.Rotation
				unit.Frame.Position = unit.Position
			end
		end
		setAlpha(card.GlintGroup, 1, true)
		setAlpha(card.MineGroup, 1, true)
		setAlpha(card.FocusGroup, 1, true)
		if card.FocusStroke ~= nil and card.FocusThickness ~= nil and card.FocusBold then
			(card.FocusStroke :: UIStroke).Thickness = card.FocusThickness :: number
		end
		setAlpha(card.DimGroup, 0, true)
		local picture = card.Picture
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
		end
		local halftone = card.Halftone
		if halftone ~= nil then
			halftone.Position = card.HalftonePosition
		end
		local glint = card.Glint
		if glint ~= nil then
			glint.Position = card.GlintPosition
		end
	end
	for _, unit in { p.Label, p.Next } :: { Unit? } do -- (PickAMap) PICK A MAP and NEXT! back as authored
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
	end
	for side = 0, 1 do
		local sparkle = if side == 0 then p.SparkleL else p.SparkleR
		local rest = if side == 0 then p.SparkleLRest else p.SparkleRRest
		local pose = if side == 0 then p.SparkleLPose else p.SparkleRPose
		if sparkle ~= nil and rest ~= nil then
			sparkle.Visible = rest.Visible
			sparkle.Rotation = rest.Rotation
		end
		if pose ~= nil and pose:GetAttribute(RUNTIME) ~= true then
			pose.Scale = if side == 0 then p.SparkleLScale else p.SparkleRScale
		end
	end
	-- every runtime instance goes (the Pose UIScales may stay at 1)
	for _, item in self._gui:GetDescendants() do
		if item:GetAttribute(RUNTIME) == true then
			if item:IsA("UIScale") then
				item.Scale = 1
			elseif item.Parent ~= nil then
				item:Destroy()
			end
		end
	end
	self._blank:Destroy()
	for _, item in self._stash do
		item:Destroy()
	end
	table.clear(self._stash)
end

return MapVotingScreenV2
