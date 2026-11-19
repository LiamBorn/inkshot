--!strict
--[[
	ShopInk — the ink of the FinalShop screen (Shop build 2026-11-04; reference/shop/build/CONTRACT.md §4.5,
	reference/shop/PLAN.md §5a I1-I14, §5b E5 / E6, §5d). User request 2026-11-04: "Look at the entire plan and implement
	it into Studio ... Make sure all the features that are from the plan are working with Studio". Since 2026-11-11 also
	the two-screen page "ShopPage" (reference/shop_v2/build/CONTRACT.md §4.5, reference/shop_v2/PLAN.md §5a I15-I18, §5b
	E15 / E16; the user: "Build it"): Gift, GiftSent, Coins, Spend, Land, Flick; the Featured card's I1 lands behind its
	Base (no Art), the corner splats live in Page.Content, a card clone's price key is its Key attribute. Built on
	Client.UI.InkSplat the way UIController.Menus.Model.SettingsInk is (holders just under what the ink reacts to,
	pooled droplets, the kit's curves and graphics tiers), with the numbers of the preview the user approved
	(reference/shop/preview/shop.js: makeFx, splat, drops, stayingSplat, flyGems) and ShopMotion's (T.Open.InkPanel,
	T.Press.Splat, T.Select, T.Buy.Grant / Gems, T.Soon, T.Point, T.Refresh.DotDrops, T.Close.Total; colours ShopMotion.C).

	ShopInk.new(screen, motion?, opts?) -> Ink
	  screen  the template's Screen frame (or its ScreenGui): Board.FlyLayer holds the droplets and the gems in flight,
	          Templates.Gem is the gem picture, Board.SplatsBehind.* + Featured.SplatOnBorder are the corner splats
	  motion  ShopMotion (default: the sibling module). Switches go through ShopMotion.switch(gui, name), so a gui
	          attribute overrides the default: InkFx, InkSize (the knob, 0.6), InkTimeScale (4), CornerSplats,
	          ClickSplatSide ("Left" | "Centre"), SelectSplat, RestSelected
	  opts    all optional: Tier () -> "Low" | "Medium" | "High" (default the kit's tier), Seed (fixed randomness),
	          Pixel () -> screen px per design px (default the Board's height / 1080), Gui (where switches are read)
	ink:Open()                  I1: two splats fitted to the Featured art (1.07 w x 1.06 h) land behind it, dark then
	                            green 0.05 kit s later; the corner splats shown or hidden (CornerSplats); every price's
	                            Splat back at rest; I12 when RestSelected (each price stamps at its card's +0.16 s, the
	                            Featured at +0.36 s)
	ink:Press(button, color?)   I3: a burst from the button's LEFT end (12 % of its height in, 1.7 x its height; with
	                            ClickSplatSide "Centre" from its middle), 7 droplets. Colour: yellow on prices, red on
	                            BACK, else green; the "+" buttons burst from their middle (x2.2, 6 droplets, gold / blue)
	ink:Stamp(buyBtn)           I14 / D27: the price's own Splat (the template's, under its Label) lands itself
	                            (Stamp: x1.6 -> x0.96 -> x1, turning in) with 3 droplets in its colour, and stays
	ink:Dry(buyBtn, seconds?)   the price's Splat dries: x0.85 while it fades, 0.20 s Quad In (pass 0.30 for OWNED)
	ink:Grant(button)           I5: a big burst (x1.8, 10 droplets) + a green dot (x1.4, 4 droplets) at its left end
	ink:Gems(fromGui, toGui, count?, onEach?)
	                            E6: `count` (5) gems from Templates.Gem fly in the FlyLayer from 35 % down `fromGui`
	                            to `toGui`'s middle on a quadratic curve, 0.04 s apart, 0.52 s InOut Cubic, x1.35
	                            mid-flight; onEach(i, count) as each lands; I6: a blue dot on `toGui` with the last
	ink:Dot(gui, color?, drops?, size?)
	                            I8: a small plop under `gui` (x0.9 of its longer side), 3 droplets
	ink:Sticker(discount)       I9: a pink Stamp lands behind the -30 % sticker (x1.2, holds 0.15, fades 0.30), 5 drops
	ink:Point(header)           I10: the header's own green splat lands at its left end (Stamp + 6 droplets), stays
	                            2.2 s, dries 0.30 s Quad In (made by ShopInk as the header's child "InkPoint")
	ink:Deny(button, shake?)    E5: a grey flick (3 small droplets); shake = true also shakes it +-7 px (3 swings,
	                            0.25 s) for a screen that doesn't shake it itself (ShopFinal shakes its own prices)
	ink:Gift(button)            I15 (11-11): a purple (#BC01F5, the gift square's own colour) burst from its middle, 7 drops
ink:GiftSent(button)        I16: a bigger purple burst (x2.0, 10 droplets) + a yellow dot (x1.2, 4 droplets)
ink:Coins(fromGui, toGui, count?, onEach?)
                            E15: E6 with Templates.Coin (T.Buy.Coins); a gold dot on `toGui` with the last
ink:Spend(fromGui, toGui, count?, onEach?)
                            E16: `count` (5) gems from the middle of `fromGui` (the gem counter) into `toGui` (the item),
                            0.04 s apart, 0.48 s InOut Cubic, shrinking to 60 % (T.GemSpend.Fly); no dot (Land is I17)
ink:Land(item)              I17: a blue dot on the item (x1.0, 4 droplets)
ink:Flick(button)           I18: a grey (#8A8A8A) flick of 3 droplets from the button's left end
ink:Close(seconds?)         I11: everything dries within the close (T.Close.Total, 0.40 s): splats, droplets, the
	                            price and header splats; shakes and gem flights end (the gems' onEach all run now);
	                            the Step that reaches the end clears what is left and drops the pools
	ink:Step(dt) -> busy        moves everything on the ink's own clock (+dt); call it last in the screen's Step;
	                            it returns at once (false) when nothing is live
	ink:IsBusy()  ink:Inspect()  ink:Clear()  ink:Destroy()

	Rules:
	- Switch InkFx = false: no splats, bursts, landings or droplets (Open's I1, Press, Grant, Dot, Sticker, the flick,
	  the stamp's landing and its droplets all do nothing). Kept, because they are the look or carry data: the corner
	  splats (CornerSplats), the price splat of a selected price shown still (Stamp / Dry, needs CornerSplats and
	  SelectSplat, as the preview's "quiet" select), the header splat shown still for 2.2 s (Point, needs CornerSplats),
	  the gems' flight (E6 runs onEach) and Deny's optional shake (E5).
	- Times: the ink (landings, bursts, droplets, the dot, the stamp) runs at InkTimeScale (4: the kit's speed);
	  the dries, the shake and the gems run at the controls' pace (real seconds, ShopMotion's specs).
	- Droplets: the full counts above are thrown as round(n x (0.5 + 0.5 x InkSize)), as the preview and SettingsInk
	  do (7 -> 6, 10 -> 8, 3 -> 2 at 0.6), then the graphics tier trims that (High all, Medium 60 %, Low none); at most
	  60 (High) / 36 (Medium) droplets live at once, and at most 24 splat pictures (the oldest goes first).
	- Owned parts: the template's Splat in each price (ImageTransparency + an "InkLand" UIScale + Rotation while it lands
	  or dries; its rest is ImageTransparency 1), the corner splats' Visible, a shaking button's Position (put back), and
	  everything ShopInk makes (non-archivable: "InkSplat" holders, "Droplet" frames and "FlyGem" clones in the FlyLayer,
	  "InkPoint" in the header). Nothing connects to anything; specs step a fake clock through Step(dt).
	- A target that isn't a GuiObject (a card's `.Name` is its name STRING; its label is FindFirstChild("Name")) is refused
	  with one warning per call name, never an error; Gems still runs its onEach on time.
	Owner: shop-ink session (reference/shop/build/ink/CHANGES.md); the 11-11 page additions: Shop v2 build session
	shop2-page (reference/shop_v2/build/page/CHANGES.md).
]]

local TweenService = game:GetService("TweenService")

local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.UI.InkSplat) -- ShopPage < Screens < LobbyController < Controllers < Client > UI

type Preset = InkSplat.Preset

export type Options = {
	Tier: (() -> string)?,
	Seed: number?,
	Pixel: (() -> number)?,
	Gui: Instance?,
}

local ShopInk = {}

ShopInk.ScaleName = "InkLand" -- the UIScale a self-landing splat wears while it lands or dries
ShopInk.PointName = "InkPoint" -- the header's splat (I10), made by ShopInk, destroyed when it has dried
ShopInk.LayerName = "ShopInk" -- the droplet layer made only when the screen has no FlyLayer
ShopInk.GemName = "FlyGem" -- a gem in flight (a clone of Templates.Gem)
ShopInk.CoinName = "FlyCoin" -- a coin in flight (a clone of Templates.Coin)
ShopInk.Presets = InkSplat.Presets

-- the plan's ink colours (ShopMotion.C wins; these are its values, for a screen without ShopMotion)
ShopInk.Colors = table.freeze({
	Green = Color3.fromHex("49f365"),
	Dark = Color3.fromHex("1f9c3c"),
	Red = Color3.fromHex("ff3d5e"),
	Gold = Color3.fromHex("ffc83d"),
	Blue = Color3.fromHex("3aa8ff"),
	InkPink = Color3.fromHex("f3496e"),
	InkYellow = Color3.fromHex("ffc25a"),
	Grey = Color3.fromHex("8f8f8f"),
	Gift = Color3.fromHex("bc01f5"),
	Deny = Color3.fromHex("8a8a8a"),
})

-- the switches' defaults (ShopMotion's), for a screen without ShopMotion
ShopInk.Defaults = table.freeze({
	InkFx = true,
	InkSize = 0.6,
	InkTimeScale = 4,
	CornerSplats = true,
	ClickSplatSide = "Left",
	SelectSplat = true,
	RestSelected = false,
})

-- ShopMotion's numbers, for a screen without ShopMotion (the same values; ShopMotion wins)
local FALLBACK = {
	InkPanel = { Delay = 0.02, Gap = 0.05, FitW = 1.07, FitH = 1.06, Hold = 0.25, Fade = 0.40 }, -- I1
	PressSplat = { Inset = 0.12, Size = 1.7, Drops = 7, PlusSize = 2.2, PlusDrops = 6 }, -- I3
	SelectDry = { Time = 0.20, Style = "Quad", Dir = "In", To = 0.85 }, -- the price splat dries
	StampDrops = 3, -- I14
	Grant = { Size = 1.8, Drops = 10, DotDrops = 4, DotSize = 1.4 }, -- I5
	Gems = { Time = 0.52, Style = "Cubic", Dir = "InOut", Count = 5, Stagger = 0.04, Peak = 1.35, Lift = 120, Spread = 30, Size = 34 }, -- E6
	Soon = { Time = 0.25, Style = "Linear", Dir = "In", Amplitude = 7, Swings = 3 }, -- E5
	PointDrops = 6, -- I10
	PointHold = 2.2,
	PointDry = { Time = 0.30, Style = "Quad", Dir = "In" },
	DotDrops = 3, -- I8
	CloseTotal = 0.40, -- M9
	RestSelect = { Delay = 0.16, FeaturedDelay = 0.36 }, -- I12 (RestSelected only)
	CardDelays = { DailyDeals = 0.12, CurrencyPacks = 0.24 },
	CardStagger = 0.035,
	-- 11-11 (ShopPage)
	SectionCardDelays = { Deals = 0.12, Offers = 0.24, GemPacks = 0.34, CoinPacks = 0.46 },
	Coins = { Time = 0.52, Style = "Cubic", Dir = "InOut", Count = 5, Stagger = 0.04, Peak = 1.35, Lift = 120, Spread = 30, Size = 34 }, -- E15
	Spend = { Time = 0.48, Style = "Cubic", Dir = "InOut", Count = 5, Stagger = 0.04, EndScale = 0.6, Lift = 90, Spread = 26, Size = 30 }, -- E16
	GiftPress = { Size = 1.7, Drops = 7 }, -- I15
	GiftSentBurst = { Size = 2.0, Drops = 10 }, -- I16
	GiftSentDot = { Size = 1.2, Drops = 4 },
	Land = { Size = 1.0, Drops = 4 }, -- I17
	FlickDrops = 3, -- I18
}

-- the preview's makeFx numbers that ShopMotion doesn't carry. Kit seconds (x the ink's TimeScale) unless named real.
local BASE_KNOB = 0.6 -- left-end splats are sized for the 0.6 knob: x (knob / 0.6)
local LEFT_GROW = 1.15 -- a left-end burst is 1.15 x the press size (1.5 -> 1.725, ShopMotion's "Size = 1.7")
local CENTRE_REACH = 0.55 -- a centred burst throws its droplets from 0.55 x its size
local FLASH_SHRINK = 0.97 -- I1: the green lands a little inside its darker flash
local DROP_LAG = 0.04 -- droplets leave a landing this long after it starts
local DROP_SIZE = 10 -- design px at full size (x 0.6 .. 1.4)
local DROP_HOLD, DROP_FADE, DROP_DRAG, DROP_GRAVITY = 0.6, 0.3, 14, 14 -- 0.25 in the air + 0.35 .. 0.55 sitting
local FLICK_DROPS, FLICK_SIZE, FLICK_SPREAD, FLICK_REACH = 3, 7, 0.6, 70 -- reach: design px at most
local DOT_HOLD, DOT_FADE, DOT_REACH = 0.15, 0.3, 1.6
local DOT_NAME_SIZE = 0.9 -- I8: a dot on a deal's name
local GEM_DOT = { Drops = 3, Size = 1.6 } -- I6: the blue dot on the gem counter (and E15's gold one on the coins)
local SPEND_TO_X = 0.3 -- E16: a spent gem lands 0.3 x its spread off the item's middle (the preview's bx2)
local STICKER = { Size = 1.2, Hold = 0.15, Fade = 0.30, Drops = 5 } -- I9
local POINT = { X = 0.075, Pad = 4, Size = 1.43, Turn = -9 } -- I10: centre 0.075 h + 4 px in, 1.43 h square, Figma +9°
local STAMP_REACH = 0.5 -- a self-landing splat throws its droplets from half its longer side
local GEM_FROM_Y = 0.35 -- the gems leave from 35 % down the card's art
local GEM_LIFT_BASE, GEM_LIFT_ALT = 70, 20 -- design px over the higher end, +20 every other gem (+ T.Buy.Gems.Lift)
local DROP_CAP: { [string]: number } = { High = 60, Medium = 36, Low = 0 } -- live droplets at once
local PIECE_CAP = 24 -- live splat pictures at once (the oldest goes first)
local CALL_LOG = 24
local DESIGN_HEIGHT = 1080
local POINT_ART = "rbxassetid://104354803303416" -- MapVotingScreen's voter splat (the corner splats' art)

type Holder = { Frame: Frame, Live: number }

type Piece = {
	Image: ImageLabel,
	Holder: Holder,
	Burst: boolean,
	Preset: Preset,
	Start: number,
	Rate: number, -- kit seconds per real second (InkSplat.TimeScale / the ink's TimeScale)
	Sign: number,
	Turn: number, -- its own rotation (degrees)
	Size: number, -- in the holder's scale units, at rest
	Hold: number, -- real s it sits once at rest
	Fade: number, -- real s it fades
	DryAt: number?,
	DryRate: number?,
}

type PieceSpec = {
	Color: Color3,
	Preset: Preset,
	Burst: boolean,
	Start: number,
	Fit: boolean,
	Size: number,
	Hold: number, -- kit s
	Fade: number, -- kit s
	ZIndex: number,
}

type DropOptions = { Size: number?, Spread: number?, Delay: number? }

type Droplet = {
	Frame: Frame,
	Drop: InkSplat.Drop,
	Options: InkSplat.SprayOptions,
	Start: number,
	Rate: number,
	Centre: Vector2, -- px in the fly layer
	Radius: number,
	Pixel: number,
	Ends: number,
	DryAt: number?,
	DryRate: number?,
	-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) its frame's Visible and Rotation as last written: _stepDrops
	-- writes those two only when they change
	Shown: boolean?,
	Turn: number?,
}

-- a splat that lands itself and stays (a price's Splat, the header's InkPoint) until it dries
type Stamp = {
	Image: ImageLabel,
	Scale: UIScale?, -- ours ("InkLand") while it is posed
	BaseSize: UDim2?, -- when it wears someone else's UIScale, its Size is scaled instead
	BaseRotation: number,
	Current: number,
	Shown: number, -- its ImageTransparency while shown
	Owned: boolean, -- made by ShopInk: destroyed once dried
	LandAt: number?,
	Sign: number,
	Rate: number,
	DryAt: number?,
	DryTime: number,
	DryTo: number,
	DryStyle: Enum.EasingStyle,
	DryDir: Enum.EasingDirection,
}

type Shake = {
	Target: GuiObject,
	Base: UDim2,
	Last: UDim2,
	Start: number,
	Time: number,
	Amplitude: number,
	Swings: number,
	Style: Enum.EasingStyle,
	Dir: Enum.EasingDirection,
}

type Flight = { OnEach: ((number, number) -> ())?, Target: GuiObject?, Count: number, Landed: number, Dot: Color3? }

type Gem = {
	Image: GuiObject?,
	Flight: Flight,
	Index: number,
	Start: number,
	Time: number,
	Peak: number,
	Style: Enum.EasingStyle,
	Dir: Enum.EasingDirection,
	From: Vector2, -- fractions of the fly layer
	Via: Vector2,
	To: Vector2,
	Size: number, -- fraction of the fly layer's height
	EndScale: number, -- its size at the end (E16 shrinks to 0.6)
	Template: string, -- "Gem" | "Coin": the picture (and the pool) it comes from
}

type Timer = { At: number, Run: () -> () }

type Price = { Key: string, Button: GuiObject, Delay: number }

local function num(value: any, fallback: number): number
	return if type(value) == "number" and value == value then value else fallback
end

local function dig(root: any, ...: string): any
	local at = root
	for _, key in { ... } do
		if type(at) ~= "table" then
			return nil
		end
		at = at[key]
	end
	return at
end

local function easing(spec: any, style: string, dir: string): (Enum.EasingStyle, Enum.EasingDirection)
	local s = if type(spec) == "table" and type(spec.Style) == "string" then spec.Style else style
	local d = if type(spec) == "table" and type(spec.Dir) == "string" then spec.Dir else dir
	local okS, es = pcall(function(): any
		return (Enum.EasingStyle :: any)[s]
	end)
	local okD, ed = pcall(function(): any
		return (Enum.EasingDirection :: any)[d]
	end)
	return (if okS and es ~= nil then es else Enum.EasingStyle.Quad), (if okD and ed ~= nil then ed else Enum.EasingDirection.Out)
end

local function hasLayout(container: Instance): boolean
	for _, child in container:GetChildren() do
		if child:IsA("UIGridStyleLayout") then
			return true
		end
	end
	return false
end

-- the box something is drawn in (a Folder passes through to the GuiObject above it)
local function frameOf(container: Instance): Instance?
	local at: Instance? = container
	while at ~= nil and at:IsA("Folder") do
		at = at.Parent
	end
	if at ~= nil and (at:IsA("GuiObject") or at:IsA("LayerCollector")) then
		return at
	end
	return nil
end

-- a GuiObject the ink can measure; anything else (a card's `.Name` property, the string, instead of its "Name" label) is
-- refused with one warning per call name, never an error
local warned: { [string]: boolean } = {}
local function isGui(value: any, method: string): boolean
	if typeof(value) == "Instance" and value:IsA("GuiObject") then
		return true
	end
	if not warned[method] then
		warned[method] = true
		warn(string.format("[ShopInk] %s: expected a GuiObject, got %s (a card's \"Name\" label: FindFirstChild(\"Name\"))", method, typeof(value)))
	end
	return false
end

-- a target's middle and its size without the UIScale it wears itself (its Pose mid-pop, a press squash)
local function restBox(target: GuiObject): (Vector2, Vector2)
	local size = target.AbsoluteSize
	local centre = target.AbsolutePosition + size / 2
	local own = target:FindFirstChildWhichIsA("UIScale")
	if own ~= nil and own.Scale > 0.05 then
		size /= own.Scale
	end
	return centre, size
end

local function ownScale(target: GuiObject): UIScale?
	local mine = target:FindFirstChild(ShopInk.ScaleName)
	if mine ~= nil and mine:IsA("UIScale") then
		return mine
	end
	if target:FindFirstChildWhichIsA("UIScale") ~= nil then
		return nil
	end
	local scale = Instance.new("UIScale")
	scale.Name = ShopInk.ScaleName
	scale.Archivable = false
	scale.Parent = target
	return scale
end

-- a price button's own splat (the template's "Splat" ImageLabel, under its Label)
local function splatOf(button: Instance?): ImageLabel?
	if button == nil then
		return nil
	end
	local splat = button:FindFirstChild("Splat")
	if splat ~= nil and splat:IsA("ImageLabel") then
		return splat
	end
	return nil
end

-- "Featured" / "Deal1".."Deal3" / "Pack1".."Pack3" (CONTRACT §5.1) for a price button, from where it sits
local function priceKey(button: Instance): string?
	if button:FindFirstAncestor("Featured") ~= nil then
		return "Featured"
	end
	-- the page (11-11): a card clone carries its key (CONTRACT §5.1, "Deal1" .. "CoinPack5")
	local owner = button.Parent
	local own = if owner ~= nil then owner:GetAttribute("Key") else nil
	if type(own) == "string" and own ~= "" then
		return own
	end
	local card = button.Parent
	local index = if card ~= nil then tonumber(string.match(card.Name, "^Card(%d+)$")) else nil
	if index == nil then
		return nil
	end
	if button:FindFirstAncestor("DailyDeals") ~= nil then
		return "Deal" .. index
	elseif button:FindFirstAncestor("CurrencyPacks") ~= nil then
		return "Pack" .. index
	end
	return nil
end

local function defaultMotion(): any
	local parent = script.Parent
	local module = if parent ~= nil then parent:FindFirstChild("ShopMotion") else nil
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, value = pcall(require, module)
		if ok then
			return value
		end
	end
	return nil
end

local Ink = {}
Ink.__index = Ink

type InkFields = {
	_root: Instance,
	_board: GuiObject?,
	_fly: GuiObject,
	_madeFly: boolean,
	_gui: Instance?,
	_motion: any,
	_tier: (() -> string)?,
	_pixel: (() -> number)?,
	_random: Random,
	_t: number,
	_pieces: { Piece },
	_drops: { Droplet },
	_pool: { Frame },
	_stamps: { [ImageLabel]: Stamp },
	_shakes: { [GuiObject]: Shake },
	_gems: { Gem },
	_gemPool: { GuiObject },
	_flyPools: { [string]: { GuiObject } },
	_timers: { Timer },
	_holders: number,
	_closeAt: number?,
	_last: { [string]: any }?,
	_calls: { string },
	_destroyed: boolean,
}

export type Ink = typeof(setmetatable({} :: InkFields, Ink))

function ShopInk.new(screen: Instance, motion: any?, opts: Options?): Ink
	local o: Options = opts or {}
	local root: Instance = screen
	if screen:IsA("LayerCollector") then
		local inner = screen:FindFirstChild("Screen")
		if inner ~= nil then
			root = inner
		end
	end
	local boardAny = root:FindFirstChild("Board")
	local board: GuiObject? = if boardAny ~= nil and boardAny:IsA("GuiObject") then boardAny else nil
	local flyAny = if board ~= nil then board:FindFirstChild("FlyLayer") else root:FindFirstChild("FlyLayer", true)
	local fly: GuiObject
	local made = false
	if flyAny ~= nil and flyAny:IsA("GuiObject") then
		fly = flyAny
	else
		-- no FlyLayer: a see-through layer of our own on top of the board (or the screen)
		fly = InkSplat.layer(if board ~= nil then board else root, ShopInk.LayerName, 1000)
		made = true
	end
	local gui: Instance? = o.Gui
	if gui == nil then
		gui = if screen:IsA("LayerCollector") then screen else screen:FindFirstAncestorWhichIsA("LayerCollector")
	end
	local fields: InkFields = {
		_root = root,
		_board = board,
		_fly = fly,
		_madeFly = made,
		_gui = gui,
		_motion = if motion ~= nil then motion else defaultMotion(),
		_tier = o.Tier,
		_pixel = o.Pixel,
		_random = if o.Seed ~= nil then Random.new(o.Seed) else Random.new(),
		_t = 0,
		_pieces = {},
		_drops = {},
		_pool = {},
		_stamps = {},
		_shakes = {},
		_gems = {},
		_gemPool = {},
		_flyPools = {},
		_timers = {},
		_holders = 0,
		_closeAt = nil,
		_last = nil,
		_calls = {},
		_destroyed = false,
	}
	local self = setmetatable(fields, Ink)
	self:_applyCorners()
	return self
end

------------------------------------------------------------------------------------------------------------ settings
-- a switch: ShopMotion.switch(gui, name) (the gui attribute, else ShopMotion's default), else ours
function Ink._switch(self: Ink, name: string): any
	local motion = self._motion
	local gui = self._gui
	if type(motion) == "table" and type(motion.switch) == "function" then
		local ok, value = pcall(motion.switch, gui, name)
		if ok and value ~= nil then
			return value
		end
	end
	if gui ~= nil then
		local value = gui:GetAttribute(name)
		if value ~= nil then
			return value
		end
	end
	local own = if type(motion) == "table" then motion[name] else nil
	if own ~= nil then
		return own
	end
	return (ShopInk.Defaults :: any)[name]
end

function Ink._inkOn(self: Ink): boolean
	return not self._destroyed and self:_switch("InkFx") ~= false
end

function Ink._knob(self: Ink): number
	local value = num(self:_switch("InkSize"), ShopInk.Defaults.InkSize)
	return if value > 0 then value else ShopInk.Defaults.InkSize
end

-- kit seconds per real second: the kit plays at InkSplat.TimeScale, the shop's ink at InkTimeScale
function Ink._rate(self: Ink): number
	local scale = num(self:_switch("InkTimeScale"), ShopInk.Defaults.InkTimeScale)
	if scale <= 0 then
		scale = ShopInk.Defaults.InkTimeScale
	end
	return InkSplat.TimeScale / scale
end

-- the ink's TimeScale (kit seconds -> real seconds)
function Ink._ts(self: Ink): number
	return InkSplat.TimeScale / self:_rate()
end

function Ink._leftSide(self: Ink): boolean
	local side = self:_switch("ClickSplatSide")
	return side == nil or string.lower(tostring(side)) == "left"
end

function Ink._color(self: Ink, name: string): Color3
	local value = dig(self._motion, "C", name)
	if typeof(value) == "Color3" then
		return value
	end
	return (ShopInk.Colors :: any)[name] or ShopInk.Colors.Green
end

-- the ink of a button: its InkColor attribute, else yellow on prices, red on BACK, gold / blue on the "+", else green
function Ink._colorFor(self: Ink, button: GuiObject): Color3
	local own = button:GetAttribute("InkColor")
	if typeof(own) == "Color3" then
		return own
	end
	local name = button.Name
	if name == "BackBtn" then
		return self:_color("Red")
	elseif name == "PlusBtn" then
		return if button:FindFirstAncestor("Coins") ~= nil then self:_color("Gold") else self:_color("Blue")
	elseif name == "BuyBtn" then
		return self:_color("InkYellow")
	end
	return self:_color("Green")
end

-- ShopMotion.T.<a>.<b>... (nil when it isn't there)
function Ink._spec(self: Ink, ...: string): any
	return dig(self._motion, "T", ...)
end

function Ink._pixelNow(self: Ink): number
	local source = self._pixel
	if source ~= nil then
		local ok, value = pcall(source)
		if ok and type(value) == "number" and value > 0 then
			return value
		end
	end
	local design = DESIGN_HEIGHT
	local gui = self._gui
	if gui ~= nil then
		local attribute = gui:GetAttribute("DesignHeight")
		if type(attribute) == "number" and attribute > 0 then
			design = attribute
		end
	end
	local reference: GuiObject = self._board or self._fly
	return math.max(reference.AbsoluteSize.Y, 1) / design
end

function Ink._tierName(self: Ink): string
	local source = self._tier
	if source ~= nil then
		local ok, value = pcall(source)
		if ok and (value == "Low" or value == "Medium" or value == "High") then
			return value
		end
	end
	local probe = InkSplat.dropletCount(10) -- the kit's own tier: 10 / 6 / 0
	return if probe <= 0 then "Low" elseif probe < 10 then "Medium" else "High"
end

-- the kit's tier rule (InkSplat.dropletCount) on our own tier source, so the shared kit is never configured
function Ink._count(self: Ink, full: number): number
	if full <= 0 then
		return 0
	end
	local tier = self:_tierName()
	if tier == "Low" then
		return 0
	elseif tier == "Medium" then
		return math.max(1, math.floor(full * 0.6 + 0.5))
	end
	return full
end

function Ink._note(self: Ink, name: string)
	local calls = self._calls
	table.insert(calls, name)
	if #calls > CALL_LOG then
		table.remove(calls, 1)
	end
end

function Ink._after(self: Ink, delay: number, run: () -> ())
	table.insert(self._timers, { At = self._t + math.max(delay, 0), Run = run })
end

------------------------------------------------------------------------------------------------------------ parts
function Ink._featured(self: Ink): Instance?
	local board = self._board
	local direct = if board ~= nil then board:FindFirstChild("Featured") else nil
	return direct or self._root:FindFirstChild("Featured", true)
end

function Ink._corners(self: Ink): { GuiObject }
	local list: { GuiObject } = {}
	local board = self._board
	local behind = if board ~= nil then (board:FindFirstChild("SplatsBehind") or board:FindFirstChild("SplatsBehind", true)) else self._root:FindFirstChild("SplatsBehind", true)
	if behind ~= nil then
		for _, child in behind:GetChildren() do
			if child:IsA("GuiObject") then
				table.insert(list, child)
			end
		end
	end
	local featured = self:_featured()
	local border = if featured ~= nil then featured:FindFirstChild("SplatOnBorder") else nil
	if border ~= nil and border:IsA("GuiObject") then
		table.insert(list, border)
	end
	return list
end

-- §5d: the corner splats are template parts, only shown or hidden (CornerSplats)
function Ink._applyCorners(self: Ink)
	local on = self:_switch("CornerSplats") ~= false
	for _, part in self:_corners() do
		part.Visible = on
	end
end

-- every price button with its own Splat, with its I12 delay (RestSelected), in the order they turn
function Ink._prices(self: Ink): { Price }
	local list: { Price } = {}
	local templates = self._root:FindFirstChild("Templates")
	local rest = self:_spec("Open", "RestSelect") or FALLBACK.RestSelect
	local cards = self:_spec("Open", "CardDelays") or FALLBACK.CardDelays
	local stagger = num(dig(self:_spec("Open", "CardFade"), "Stagger"), FALLBACK.CardStagger)
	for _, item in self._root:GetDescendants() do
		if item.Name ~= "BuyBtn" or not item:IsA("GuiObject") or splatOf(item) == nil then
			continue
		end
		if templates ~= nil and item:IsDescendantOf(templates) then
			continue
		end
		local key = priceKey(item)
		if key == nil then
			continue
		end
		local delay: number
		if key == "Featured" then
			delay = num(rest.FeaturedDelay, FALLBACK.RestSelect.FeaturedDelay)
		else
			local index = tonumber(string.match(key, "%d+")) or 1
			local prefix = string.match(key, "^(%a+)%d*$") or ""
			local page = self:_spec("Open", "SectionCardDelays") or FALLBACK.SectionCardDelays
			local pageSection = if prefix == "Deal" then "Deals" elseif prefix == "Offer" then "Offers" elseif prefix == "GemPack" then "GemPacks" elseif prefix == "CoinPack" then "CoinPacks" else nil
			local base: number
			if pageSection ~= nil and string.sub(key, 1, 4) ~= "Pack" then
				base = num((page :: any)[pageSection], (FALLBACK.SectionCardDelays :: any)[pageSection])
			else
				local section = if prefix == "Deal" then "DailyDeals" else "CurrencyPacks"
				base = num(cards[section], (FALLBACK.CardDelays :: any)[section])
			end
			delay = base + stagger * (index - 1) + num(rest.Delay, FALLBACK.RestSelect.Delay)
		end
		table.insert(list, { Key = key, Button = item, Delay = delay })
	end
	table.sort(list, function(a: Price, b: Price): boolean
		return a.Delay < b.Delay
	end)
	return list
end

------------------------------------------------------------------------------------------------------------ pieces
-- A see-through frame for one splat, centred at `centre` (absolute px), `box` px big: just under `behind` in its
-- parent (climbing out of auto-layouts and scrolling frames, which would move or clip it), or in the fly layer.
function Ink._holder(self: Ink, behind: GuiObject?, centre: Vector2, box: Vector2): Holder?
	local container: Instance = self._fly
	local zIndex = 1
	if behind ~= nil then
		local below: GuiObject = behind
		local parent: Instance? = behind.Parent
		while parent ~= nil and parent:IsA("GuiObject") and (parent:IsA("ScrollingFrame") or hasLayout(parent)) do
			below = parent :: any
			parent = parent.Parent
		end
		if parent ~= nil and frameOf(parent) ~= nil and not hasLayout(parent) then
			container = parent
			zIndex = below.ZIndex - 1 -- ties go to the later child: just under `below`, over the rest
		end
	end
	local frame = frameOf(container)
	if frame == nil then
		return nil
	end
	local origin: Vector2 = (frame :: any).AbsolutePosition
	local extent: Vector2 = (frame :: any).AbsoluteSize
	if extent.X <= 0 or extent.Y <= 0 or box.X <= 0 or box.Y <= 0 then
		return nil
	end
	local holder = Instance.new("Frame")
	holder.Name = "InkSplat"
	holder.Archivable = false
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale((centre.X - origin.X) / extent.X, (centre.Y - origin.Y) / extent.Y)
	holder.Size = UDim2.fromScale(box.X / extent.X, box.Y / extent.Y) -- scale units: right under any UIScale
	holder.ZIndex = zIndex
	holder.Active = false
	holder.Selectable = false
	holder:SetAttribute("InkSplatFx", true)
	holder.Parent = container
	self._holders += 1
	return { Frame = holder, Live = 0 }
end

function Ink._piece(self: Ink, holder: Holder, spec: PieceSpec): Piece
	local pieces = self._pieces
	while #pieces >= PIECE_CAP do
		self:_removePiece(1) -- the budget: the oldest picture goes first
	end
	local art = InkSplat.Art.Splats
	local random = self._random
	local image = Instance.new("ImageLabel")
	image.Name = "Ink"
	image.Archivable = false
	image.BackgroundTransparency = 1
	image.BorderSizePixel = 0
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Position = UDim2.fromScale(0.5, 0.5)
	image.Size = UDim2.fromScale(spec.Size, spec.Size)
	image.Image = art[random:NextInteger(1, #art)]
	image.ImageColor3 = spec.Color
	image.ImageTransparency = 1
	image.ScaleType = Enum.ScaleType.Stretch
	image.ZIndex = spec.ZIndex
	image.Active = false
	image.Selectable = false
	-- a fitted (stretched) splat keeps its orientation: turning a wide box would swing its lobes up and down
	local turn = if spec.Fit then (if random:NextNumber() < 0.5 then 0 else 180) else random:NextNumber() * 360
	local sign = if spec.Fit then 0 elseif random:NextNumber() < 0.5 then -1 else 1
	image.Rotation = turn
	image.Parent = holder.Frame
	holder.Live += 1
	local ts = self:_ts()
	local piece: Piece = {
		Image = image,
		Holder = holder,
		Burst = spec.Burst,
		Preset = spec.Preset,
		Start = spec.Start,
		Rate = self:_rate(),
		Sign = sign,
		Turn = turn,
		Size = spec.Size,
		Hold = spec.Hold * ts,
		Fade = spec.Fade * ts,
		DryAt = nil,
		DryRate = nil,
	}
	table.insert(pieces, piece)
	return piece
end

function Ink._removePiece(self: Ink, index: number)
	local piece = table.remove(self._pieces, index)
	if piece == nil then
		return
	end
	piece.Image:Destroy()
	local holder = piece.Holder
	holder.Live -= 1
	if holder.Live <= 0 then
		holder.Frame:Destroy()
		self._holders -= 1
	end
end

-- Droplets the way the preview throws them: from 0.9 of `radius` x the knob round `centre` (absolute px), `full`
-- of them at full size (round(n x (0.5 + 0.5 knob)), then the graphics tier, within the live budget).
function Ink._spray(self: Ink, centre: Vector2, radius: number, full: number?, color: Color3, o: DropOptions?)
	local n = full or 0
	if self._destroyed or n <= 0 then
		return
	end
	local knob = self:_knob()
	local count = self:_count(math.max(2, math.floor(n * (0.5 + 0.5 * knob) + 0.5)))
	local cap = DROP_CAP[self:_tierName()] or DROP_CAP.High
	count = math.min(count, cap - #self._drops)
	if count <= 0 then
		return
	end
	local d: DropOptions = o or {}
	local size = (d.Size or DROP_SIZE) * (0.4 + 0.6 * knob)
	local spread = d.Spread or 1
	local options: InkSplat.SprayOptions = {
		Start = 0.9,
		Distance = { 0.15 * spread, 0.6 * spread },
		Size = { size * 0.6, size * 1.4 },
		Hold = DROP_HOLD,
		Fade = DROP_FADE,
		Drag = DROP_DRAG,
		Gravity = DROP_GRAVITY,
	}
	local layer = self._fly
	local pixel = self:_pixelNow()
	local rate = self:_rate()
	local start = self._t + (d.Delay or 0)
	local at = centre - layer.AbsolutePosition
	for _, drop in InkSplat.drops(count, options, self._random:NextInteger(1, 2147483646)) do
		local frame = table.remove(self._pool)
		if frame == nil then
			local made = Instance.new("Frame")
			made.Name = "Droplet"
			made.Archivable = false
			made.BorderSizePixel = 0
			made.AnchorPoint = Vector2.new(0.5, 0.5)
			made.Active = false
			made.Selectable = false
			made.ZIndex = 2
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.5, 0)
			corner.Parent = made
			made.Parent = layer
			frame = made
		end
		local droplet = frame :: Frame
		droplet.BackgroundColor3 = color
		droplet.BackgroundTransparency = 1
		droplet.Visible = false
		table.insert(self._drops, {
			Frame = droplet,
			Drop = drop,
			Options = options,
			Start = start,
			Rate = rate,
			Centre = at,
			Radius = radius * knob,
			Pixel = pixel,
			Ends = start + InkSplat.dropEnd(drop, options) / rate,
			DryAt = nil,
			DryRate = nil,
			Shown = false, -- (2026-11-13, round 4 perf, audit client_ui_lobby#38) as written above (a pooled frame's Rotation: unknown)
		})
	end
end

function Ink._recycle(self: Ink, frame: Frame)
	frame.Visible = false
	frame.BackgroundTransparency = 1
	table.insert(self._pool, frame)
end

-- the preview's press (makeFx.press): a burst behind `target` and `drops` droplets. `k` is the preview's size:
-- from the left end the splat is 1.15 k (knob / 0.6) x its height, 12 % of its height in (ShopMotion's Inset);
-- from the middle it is k x knob x its longer side.
function Ink._burst(self: Ink, target: GuiObject, color: Color3, drops: number, k: number, left: boolean)
	local centre, extent = restBox(target)
	if extent.X <= 0 or extent.Y <= 0 then
		return
	end
	local knob = self:_knob()
	local at: Vector2
	local side: number
	local reach: number
	if left then
		local h = extent.Y
		local inset = num(dig(self:_spec("Press", "Splat"), "Inset"), FALLBACK.PressSplat.Inset)
		at = Vector2.new(centre.X - extent.X / 2 + inset * h, centre.Y)
		side = LEFT_GROW * k * (knob / BASE_KNOB) * h
		reach = h / 2 * k
	else
		local long = math.max(extent.X, extent.Y)
		at = centre
		side = k * knob * long
		reach = long / 2 * k * CENTRE_REACH
	end
	local holder = self:_holder(target, at, Vector2.new(side, side))
	if holder ~= nil then
		self:_piece(holder, {
			Color = color,
			Preset = InkSplat.Presets.Splat,
			Burst = true,
			Start = self._t,
			Fit = false,
			Size = 1,
			Hold = 0,
			Fade = 0,
			ZIndex = 2,
		})
	end
	self:_spray(at, reach, drops, color, nil)
	self._last = { Kind = "Burst", Target = target:GetFullName(), X = at.X, Y = at.Y, Side = side, Left = left, Drops = drops }
end

-- the preview's dot (makeFx.dot): a small Dot splat that lands under `target`, holds, fades, with `n` droplets
function Ink._dot(self: Ink, target: GuiObject, color: Color3, n: number, size: number, left: boolean)
	local centre, extent = restBox(target)
	if extent.X <= 0 or extent.Y <= 0 then
		return
	end
	local knob = self:_knob()
	local at: Vector2
	local side: number
	local reach: number
	if left then
		local h = extent.Y
		local inset = num(dig(self:_spec("Press", "Splat"), "Inset"), FALLBACK.PressSplat.Inset)
		at = Vector2.new(centre.X - extent.X / 2 + inset * h, centre.Y)
		side = size * (knob / BASE_KNOB) * h
		reach = h / 2 * DOT_REACH
	else
		local long = math.max(extent.X, extent.Y)
		at = centre
		side = size * knob * long
		reach = long / 2 * DOT_REACH
	end
	local holder = self:_holder(target, at, Vector2.new(side, side))
	if holder ~= nil then
		self:_piece(holder, {
			Color = color,
			Preset = InkSplat.Presets.Dot,
			Burst = false,
			Start = self._t,
			Fit = false,
			Size = 1,
			Hold = DOT_HOLD,
			Fade = DOT_FADE,
			ZIndex = 2,
		})
	end
	self:_spray(at, reach, n, color, { Size = FLICK_SIZE })
	self._last = { Kind = "Dot", Target = target:GetFullName(), X = at.X, Y = at.Y, Side = side, Left = left, Drops = n }
end

------------------------------------------------------------------------------------------------------------ stamps
function Ink._stampOf(self: Ink, image: ImageLabel, owned: boolean): Stamp
	local existing = self._stamps[image]
	if existing ~= nil then
		return existing
	end
	local shown = image:GetAttribute("ShowTransparency")
	local dry = self:_spec("Select", "Dry") or FALLBACK.SelectDry
	local style, dir = easing(dry, "Quad", "In")
	local st: Stamp = {
		Image = image,
		Scale = nil,
		BaseSize = nil,
		BaseRotation = image.Rotation,
		Current = 1,
		Shown = math.clamp(num(shown, 0), 0, 1),
		Owned = owned,
		LandAt = nil,
		Sign = 1,
		Rate = self:_rate(),
		DryAt = nil,
		DryTime = num(dry.Time, FALLBACK.SelectDry.Time),
		DryTo = num(dry.To, FALLBACK.SelectDry.To),
		DryStyle = style,
		DryDir = dir,
	}
	self._stamps[image] = st
	return st
end

-- scale and turn a self-landing splat: our UIScale (or its Size when it wears someone else's), back at rest when 1, 0
function Ink._pose(self: Ink, st: Stamp, scale: number, turn: number)
	local image = st.Image
	if math.abs(scale - 1) < 1e-4 and math.abs(turn) < 1e-4 then
		local own = st.Scale
		if own ~= nil then
			own:Destroy()
			st.Scale = nil
		end
		local base = st.BaseSize
		if base ~= nil then
			image.Size = base
			st.BaseSize = nil
		end
		image.Rotation = st.BaseRotation
		st.Current = 1
		return
	end
	if st.Scale == nil and st.BaseSize == nil then
		local own = ownScale(image)
		if own ~= nil then
			st.Scale = own
		else
			st.BaseSize = image.Size
		end
	end
	local own = st.Scale
	local base = st.BaseSize
	if own ~= nil then
		own.Scale = scale
	elseif base ~= nil then
		image.Size = UDim2.new(base.X.Scale * scale, base.X.Offset * scale, base.Y.Scale * scale, base.Y.Offset * scale)
	end
	image.Rotation = st.BaseRotation + turn
	st.Current = scale
end

-- a stamp that has dried (or is cleared): back at rest, hidden (ours: destroyed)
function Ink._endStamp(self: Ink, st: Stamp)
	local image = st.Image
	self._stamps[image] = nil
	self:_pose(st, 1, 0)
	if st.Owned then
		image:Destroy()
	else
		image.ImageTransparency = 1
	end
end

-- lands `st` now (with InkFx: the kit's Stamp preset from x1.6, turning in, `drops` droplets in `color`), or shows it
-- still (InkFx off); it stays until it dries
function Ink._land(self: Ink, st: Stamp, drops: number, color: Color3)
	local image = st.Image
	image.Visible = true
	image.ImageTransparency = st.Shown -- the preview shows it at once, at its start size
	if not self:_inkOn() then
		st.LandAt = nil
		self:_pose(st, 1, 0)
		return
	end
	-- its rest box (without our landing scale) for the droplets
	local centre = image.AbsolutePosition + image.AbsoluteSize / 2
	local extent = image.AbsoluteSize / math.max(st.Current, 0.05)
	st.LandAt = self._t
	st.Rate = self:_rate()
	st.Sign = if self._random:NextNumber() < 0.5 then -1 else 1
	local pose = InkSplat.land(0, InkSplat.Presets.Stamp, st.Sign)
	self:_pose(st, pose.Scale, pose.Rotation)
	if extent.X > 0 and extent.Y > 0 then
		self:_spray(centre, math.max(extent.X, extent.Y) * STAMP_REACH, drops, color, nil)
	end
end

------------------------------------------------------------------------------------------------------------ moments
-- I1 (+ the corner splats, the prices at rest, I12 when RestSelected). Clears what the last visit left.
function Ink.Open(self: Ink)
	if self._destroyed then
		return
	end
	self:Clear()
	self:_note("Open")
	self:_applyCorners()
	local prices = self:_prices()
	for _, price in prices do
		local splat = splatOf(price.Button)
		if splat ~= nil then
			splat.ImageTransparency = 1 -- the rest look (a screen fade may have written back a stamped one)
		end
	end
	if self:_inkOn() then
		local featured = self:_featured()
		local art = if featured ~= nil then featured:FindFirstChild("Art") else nil
		-- the page (11-11): no Art; the splats land behind the Base picture, fitted to the card's own box (the preview's
		-- cardBox: the Featured frame)
		local fit: Instance? = art
		if art == nil and featured ~= nil then
			art = featured:FindFirstChild("Base")
			fit = featured
		end
		if art ~= nil and art:IsA("GuiObject") and fit ~= nil and fit:IsA("GuiObject") then
			local p = self:_spec("Open", "InkPanel") or FALLBACK.InkPanel
			local centre, extent = restBox(fit)
			if extent.X > 0 and extent.Y > 0 then
				local box = Vector2.new(num(p.FitW, 1.07) * extent.X, num(p.FitH, 1.06) * extent.Y)
				local holder = self:_holder(art, centre, box)
				if holder ~= nil then
					local start = self._t + num(p.Delay, 0.02)
					local hold, fade = num(p.Hold, 0.25), num(p.Fade, 0.4)
					self:_piece(holder, {
						Color = self:_color("Dark"),
						Preset = InkSplat.Presets.Panel,
						Burst = false,
						Start = start,
						Fit = true,
						Size = 1,
						Hold = hold,
						Fade = fade,
						ZIndex = 1,
					})
					self:_piece(holder, {
						Color = self:_color("Green"),
						Preset = InkSplat.Presets.Panel,
						Burst = false,
						Start = start + num(p.Gap, 0.05) * self:_ts(),
						Fit = true,
						Size = FLASH_SHRINK,
						Hold = hold,
						Fade = fade,
						ZIndex = 2,
					})
				end
			end
		end
	end
	if self:_switch("RestSelected") == true then
		for _, price in prices do
			local button = price.Button
			self:_after(price.Delay, function()
				self:Stamp(button)
			end)
		end
	end
end

-- I3: a burst from the button's left end (ClickSplatSide), or from the middle of a "+"
function Ink.Press(self: Ink, button: GuiObject, color: Color3?)
	if not self:_inkOn() or not isGui(button, "Press") then
		return
	end
	self:_note("Press")
	local spec = self:_spec("Press", "Splat") or FALLBACK.PressSplat
	local ink = color or self:_colorFor(button)
	if button.Name == "PlusBtn" then
		self:_burst(button, ink, num(spec.PlusDrops, 6), num(spec.PlusSize, 2.2), false)
	else
		self:_burst(button, ink, num(spec.Drops, 7), num(spec.Size, 1.7) / LEFT_GROW, self:_leftSide())
	end
end

-- I14 / D27: the price's own Splat lands itself and stays (it dries on Dry)
function Ink.Stamp(self: Ink, buyBtn: GuiObject)
	if self._destroyed or not isGui(buyBtn, "Stamp") then
		return
	end
	local splat = splatOf(buyBtn)
	if splat == nil or self:_switch("CornerSplats") == false or self:_switch("SelectSplat") == false then
		return
	end
	self:_note("Stamp")
	local st = self:_stampOf(splat, false)
	local dry = self:_spec("Select", "Dry") or FALLBACK.SelectDry
	st.DryAt = nil
	st.DryTime = num(dry.Time, FALLBACK.SelectDry.Time)
	self:_land(st, num(self:_spec("Select", "StampDrops"), FALLBACK.StampDrops), splat.ImageColor3)
end

-- the price's Splat dries: x0.85 while it fades (Quad In), over `seconds` (default T.Select.Dry, 0.20 s)
function Ink.Dry(self: Ink, buyBtn: GuiObject, seconds: number?)
	if self._destroyed or not isGui(buyBtn, "Dry") then
		return
	end
	local splat = splatOf(buyBtn)
	if splat == nil then
		return
	end
	local st = self._stamps[splat]
	if st == nil then
		if splat.ImageTransparency >= 0.999 or not splat.Visible then
			return -- not shown: nothing to dry
		end
		st = self:_stampOf(splat, false)
	end
	local now = self._t
	local stamp = st :: Stamp
	if stamp.DryAt ~= nil and (stamp.DryAt :: number) <= now then
		return -- already drying
	end
	self:_note("Dry")
	local dry = self:_spec("Select", "Dry") or FALLBACK.SelectDry
	stamp.DryAt = now
	stamp.DryTime = math.max(if seconds ~= nil then seconds else num(dry.Time, FALLBACK.SelectDry.Time), 1e-3)
	stamp.DryTo = num(dry.To, FALLBACK.SelectDry.To)
	stamp.DryStyle, stamp.DryDir = easing(dry, "Quad", "In")
end

-- I5: the purchase went through: a big burst and a green dot at the button's left end
function Ink.Grant(self: Ink, button: GuiObject)
	if not self:_inkOn() or not isGui(button, "Grant") then
		return
	end
	self:_note("Grant")
	local spec = self:_spec("Buy", "Grant") or FALLBACK.Grant
	local left = self:_leftSide() and button.Name ~= "PlusBtn"
	self:_burst(button, self:_colorFor(button), num(spec.Drops, 10), num(spec.Size, 1.8), left)
	self:_dot(button, self:_color("Green"), num(spec.DotDrops, 4), num(spec.DotSize, 1.4), left)
end

-- E6 (+ I6): gems fly from `fromGui` to `toGui`; onEach(i, count) as each lands (the counter adds its share)
function Ink.Gems(self: Ink, fromGui: GuiObject, toGui: GuiObject, count: number?, onEach: ((number, number) -> ())?)
	if self._destroyed then
		return
	end
	self:_note("Gems")
	self:_flight(fromGui, toGui, count, onEach, self:_spec("Buy", "Gems") or FALLBACK.Gems, "Gem", false, self:_color("Blue"), "Gems")
end

-- E15 (11-11): coins fly from a coin pack to the coin counter (E6 with Templates.Coin); a gold dot with the last
function Ink.Coins(self: Ink, fromGui: GuiObject, toGui: GuiObject, count: number?, onEach: ((number, number) -> ())?)
	if self._destroyed then
		return
	end
	self:_note("Coins")
	self:_flight(fromGui, toGui, count, onEach, self:_spec("Buy", "Coins") or FALLBACK.Coins, "Coin", false, self:_color("Gold"), "Coins")
end

-- E16 (11-11): gems leave the gem counter for the item, shrinking to 60 % (no dot: the item's landing is Land, I17)
function Ink.Spend(self: Ink, fromGui: GuiObject, toGui: GuiObject, count: number?, onEach: ((number, number) -> ())?)
	if self._destroyed then
		return
	end
	self:_note("Spend")
	self:_flight(fromGui, toGui, count, onEach, self:_spec("GemSpend", "Fly") or FALLBACK.Spend, "Gem", true, nil, "Spend")
end

-- one flight of `count` pictures (Templates.<template>) on quadratic curves through the fly layer: E6 / E15 leave from
-- 35 % down `fromGui` and swell x Peak mid-flight over a high arc; E16 (`spend`) leaves from its middle, arcs Lift px
-- over the higher end and shrinks to EndScale
function Ink._flight(self: Ink, fromGui: GuiObject, toGui: GuiObject, count: number?, onEach: ((number, number) -> ())?, spec: any, template: string, spend: boolean, dot: Color3?, name: string)
	local n = math.max(0, math.floor(if count ~= nil then count else num(spec.Count, 5)))
	if n <= 0 then
		return
	end
	local fromOk, toOk = isGui(fromGui, name), isGui(toGui, name)
	local flight: Flight = { OnEach = onEach, Target = if toOk then toGui else nil, Count = n, Landed = 0, Dot = dot }
	local style, dir = easing(spec, "Cubic", "InOut")
	local time = math.max(num(spec.Time, 0.52), 1e-3)
	local stagger = num(spec.Stagger, 0.04)
	local peak = if spend then 1 else num(spec.Peak, 1.35)
	local endScale = if spend then num(spec.EndScale, 0.6) else 1
	local fly = self._fly
	local origin, area = fly.AbsolutePosition, fly.AbsoluteSize
	local fromCentre, fromSize = Vector2.zero, Vector2.zero
	local toCentre, toSize = Vector2.zero, Vector2.zero
	if fromOk and toOk then
		fromCentre, fromSize = restBox(fromGui)
		toCentre, toSize = restBox(toGui)
	end
	local drawn = area.X > 0 and area.Y > 0 and fromSize.X > 0 and fromSize.Y > 0 and toSize.X > 0 and toSize.Y > 0
	local pixel = self:_pixelNow()
	local a = if spend then fromCentre else Vector2.new(fromCentre.X, fromCentre.Y - fromSize.Y / 2 + fromSize.Y * GEM_FROM_Y)
	local lift = num(spec.Lift, if spend then 90 else 120)
	local spread = num(spec.Spread, if spend then 26 else 30)
	local sizeFraction = if drawn then num(spec.Size, if spend then 30 else 34) * pixel / area.Y else 0
	local safe = Vector2.new(math.max(area.X, 1), math.max(area.Y, 1))
	for k = 0, n - 1 do
		local image: GuiObject? = if drawn then self:_takeFly(template, toGui) else nil
		local ox = (k - (n - 1) / 2) * spread * pixel
		local b = if spend then toCentre + Vector2.new(ox * SPEND_TO_X, 0) else toCentre
		local up = if spend then lift * pixel else (GEM_LIFT_BASE + GEM_LIFT_ALT * (k % 2) + lift) * pixel
		local via = Vector2.new((a.X + b.X) / 2 + ox, math.min(a.Y, b.Y) - up)
		table.insert(self._gems, {
			Image = image,
			Flight = flight,
			Index = k + 1,
			Start = self._t + k * stagger,
			Time = time,
			Peak = peak,
			Style = style,
			Dir = dir,
			From = (a - origin) / safe,
			Via = (via - origin) / safe,
			To = (b - origin) / safe,
			Size = sizeFraction,
			EndScale = endScale,
			Template = template,
		})
	end
end

-- a pooled flight picture: a clone of Templates.<template> (Gem, Coin), else the counter's own icon
function Ink._takeFly(self: Ink, template: string, toGui: GuiObject): GuiObject?
	local pool = self._flyPools[template]
	if pool == nil then
		pool = {}
		self._flyPools[template] = pool
	end
	local pooled = table.remove(pool :: { GuiObject })
	if pooled ~= nil then
		return pooled
	end
	local templates = self._root:FindFirstChild("Templates")
	local source = if templates ~= nil then templates:FindFirstChild(template) else nil
	local made: GuiObject
	if source ~= nil and source:IsA("GuiObject") then
		made = source:Clone()
		for _, item in made:GetDescendants() do
			if item:IsA("UIAspectRatioConstraint") or item:IsA("UISizeConstraint") then
				item:Destroy() -- the flight sets the size
			end
		end
	elseif toGui:IsA("ImageLabel") then
		-- no template: the counter's own icon is the picture
		local image = Instance.new("ImageLabel")
		image.BackgroundTransparency = 1
		image.Image = toGui.Image
		image.ImageColor3 = toGui.ImageColor3
		image.ScaleType = Enum.ScaleType.Fit
		image.Rotation = toGui.Rotation -- the icon's own tilt
		made = image
	else
		return nil
	end
	made.Name = if template == "Coin" then ShopInk.CoinName else ShopInk.GemName
	made.Archivable = false
	made.AnchorPoint = Vector2.new(0.5, 0.5) -- it keeps its own Rotation (the template's gem is tilted like the icon)
	made.ZIndex = 3 -- over the droplets
	made.Visible = false
	made:SetAttribute("FlyKind", template)
	if made:IsA("GuiButton") then
		made.Active = false
	end
	made.Parent = self._fly
	return made
end

-- (the 11-05 name, kept for anyone calling it) a gem picture from Templates.Gem
function Ink._takeGem(self: Ink, toGui: GuiObject): GuiObject?
	return self:_takeFly("Gem", toGui)
end

function Ink._recycleGem(self: Ink, image: GuiObject)
	image.Visible = false
	local kind = image:GetAttribute("FlyKind")
	local name = if type(kind) == "string" then kind else "Gem"
	local pool = self._flyPools[name]
	if pool == nil then
		pool = {}
		self._flyPools[name] = pool
	end
	table.insert(pool :: { GuiObject }, image)
end

-- I8 (and I6's dot): a small plop under `gui` with droplets
function Ink.Dot(self: Ink, gui: GuiObject, color: Color3?, drops: number?, size: number?)
	if not self:_inkOn() or not isGui(gui, "Dot") then
		return
	end
	self:_note("Dot")
	local n = if drops ~= nil then drops else num(self:_spec("Refresh", "DotDrops"), FALLBACK.DotDrops)
	self:_dot(gui, color or self:_color("Green"), n, size or DOT_NAME_SIZE, false)
end

-- I9: a pink Stamp lands behind the -30 % sticker, holds, fades, with 5 droplets
function Ink.Sticker(self: Ink, discount: GuiObject)
	if not self:_inkOn() or not isGui(discount, "Sticker") then
		return
	end
	local centre, extent = restBox(discount)
	if extent.X <= 0 or extent.Y <= 0 then
		return
	end
	self:_note("Sticker")
	local color = self:_color("InkPink")
	local long = math.max(extent.X, extent.Y)
	local side = STICKER.Size * self:_knob() * long
	local holder = self:_holder(discount, centre, Vector2.new(side, side))
	if holder ~= nil then
		self:_piece(holder, {
			Color = color,
			Preset = InkSplat.Presets.Stamp,
			Burst = false,
			Start = self._t,
			Fit = false,
			Size = 1,
			Hold = STICKER.Hold,
			Fade = STICKER.Fade,
			ZIndex = 2,
		})
	end
	self:_spray(centre, long / 2 * STICKER.Size * 0.5, STICKER.Drops, color, { Delay = DROP_LAG * self:_ts() })
	self._last = { Kind = "Sticker", Target = discount:GetFullName(), X = centre.X, Y = centre.Y, Side = side, Left = false, Drops = STICKER.Drops }
end

-- I10: the header's green splat lands at its left end (Stamp + 6 droplets), stays 2.2 s, dries 0.30 s
function Ink.Point(self: Ink, header: GuiObject)
	if self._destroyed or not isGui(header, "Point") or self:_switch("CornerSplats") == false then
		return
	end
	local _, extent = restBox(header)
	if extent.X <= 0 or extent.Y <= 0 then
		return
	end
	self:_note("Point")
	local existing = header:FindFirstChild(ShopInk.PointName)
	local image: ImageLabel
	if existing ~= nil and existing:IsA("ImageLabel") then
		image = existing
	else
		local made = Instance.new("ImageLabel")
		made.Name = ShopInk.PointName
		made.Archivable = false
		made.BackgroundTransparency = 1
		made.BorderSizePixel = 0
		made.AnchorPoint = Vector2.new(0.5, 0.5)
		made.Image = self:_pointArt()
		made.ImageColor3 = self:_color("Green")
		made.ImageTransparency = 1
		made.ScaleType = Enum.ScaleType.Stretch
		made.Active = false
		made.Selectable = false
		made.Rotation = POINT.Turn
		local shape = header:FindFirstChild("Shape")
		made.ZIndex = (if shape ~= nil and shape:IsA("GuiObject") then shape.ZIndex else 1) - 1 -- under the header's shape
		-- in the header's own scale units, so it pops with the header (M8)
		local w, h = extent.X, extent.Y
		local x = POINT.X * h + POINT.Pad * self:_pixelNow()
		made.Position = UDim2.fromScale(x / w, 0.5)
		made.Size = UDim2.fromScale(POINT.Size * h / w, POINT.Size)
		made:SetAttribute("InkSplatFx", true)
		made.Parent = header
		image = made
	end
	local st = self:_stampOf(image, true)
	local dry = self:_spec("Point", "Dry") or FALLBACK.PointDry
	self:_land(st, num(self:_spec("Point", "HeaderDrops"), FALLBACK.PointDrops), image.ImageColor3)
	st.DryAt = self._t + num(self:_spec("Point", "Hold"), FALLBACK.PointHold)
	st.DryTime = math.max(num(dry.Time, FALLBACK.PointDry.Time), 1e-3)
	st.DryTo = num(dry.To, FALLBACK.SelectDry.To)
	st.DryStyle, st.DryDir = easing(dry, "Quad", "In")
	local centre = image.AbsolutePosition + image.AbsoluteSize / 2
	self._last = { Kind = "Point", Target = header:GetFullName(), X = centre.X, Y = centre.Y, Side = POINT.Size * extent.Y, Left = true, Drops = num(self:_spec("Point", "HeaderDrops"), FALLBACK.PointDrops) }
end

function Ink._pointArt(self: Ink): string
	for _, part in self:_corners() do
		if part:IsA("ImageLabel") and part.Image ~= "" then
			return part.Image
		end
	end
	return POINT_ART
end

-- E5: a SOON price flicks grey droplets; with `shake` it also shakes (+-7 px, 3 swings, 0.25 s) and goes back on its
-- spot. ShopFinal shakes its prices itself (it owns their Position through ShopLayout's Rest), so it calls Deny(button).
function Ink.Deny(self: Ink, button: GuiObject, shake: boolean?)
	if self._destroyed or not isGui(button, "Deny") then
		return
	end
	self:_note("Deny")
	if shake == true then
		local spec = self:_spec("Soon") or FALLBACK.Soon
		local style, dir = easing(spec, "Linear", "In")
		local running = self._shakes[button]
		if running == nil then
			self._shakes[button] = {
				Target = button,
				Base = button.Position,
				Last = button.Position,
				Start = self._t,
				Time = math.max(num(spec.Time, 0.25), 1e-3),
				Amplitude = num(spec.Amplitude, 7),
				Swings = num(spec.Swings, 3),
				Style = style,
				Dir = dir,
			}
		else
			running.Start = self._t -- again from the same spot
		end
	end
	if self:_inkOn() then
		local centre, extent = restBox(button)
		if extent.X > 0 and extent.Y > 0 then
			local left = self:_leftSide()
			local at = centre
			local r = math.max(extent.X, extent.Y) / 2
			if left then
				local inset = num(dig(self:_spec("Press", "Splat"), "Inset"), FALLBACK.PressSplat.Inset)
				at = Vector2.new(centre.X - extent.X / 2 + inset * extent.Y, centre.Y)
				r = extent.Y / 2
			end
			local reach = math.min(r, FLICK_REACH * self:_pixelNow()) * 0.9
			self:_spray(at, reach, FLICK_DROPS, self:_color("Grey"), { Size = FLICK_SIZE, Spread = FLICK_SPREAD })
		end
	end
end

-- I15 (11-11): a gift square is pressed: a purple burst from its middle (a small square button), 7 droplets
function Ink.Gift(self: Ink, button: GuiObject)
	if not self:_inkOn() or not isGui(button, "Gift") then
		return
	end
	self:_note("Gift")
	local spec = self:_spec("Gift", "Press") or FALLBACK.GiftPress
	self:_burst(button, self:_color("Gift"), num(spec.Drops, 7), num(spec.Size, 1.7), false)
end

-- I16 (11-11): a gift was sent: a bigger purple burst and a yellow dot on the gift square
function Ink.GiftSent(self: Ink, button: GuiObject)
	if not self:_inkOn() or not isGui(button, "GiftSent") then
		return
	end
	self:_note("GiftSent")
	local burst = self:_spec("Gift", "SentBurst") or FALLBACK.GiftSentBurst
	local dot = self:_spec("Gift", "SentDot") or FALLBACK.GiftSentDot
	self:_burst(button, self:_color("Gift"), num(burst.Drops, 10), num(burst.Size, 2.0), false)
	self:_dot(button, self:_color("InkYellow"), num(dot.Drops, 4), num(dot.Size, 1.2), false)
end

-- I17 (11-11): the spent gems land in the item: a blue dot, 4 droplets
function Ink.Land(self: Ink, item: GuiObject)
	if not self:_inkOn() or not isGui(item, "Land") then
		return
	end
	self:_note("Land")
	local spec = self:_spec("GemSpend", "Dot") or FALLBACK.Land
	self:_dot(item, self:_color("Blue"), num(spec.Drops, 4), num(spec.Size, 1.0), false)
end

-- I18 (11-11): not enough gems: a grey flick of 3 droplets from the price's left end (the binder shakes it itself)
function Ink.Flick(self: Ink, button: GuiObject)
	if not self:_inkOn() or not isGui(button, "Flick") then
		return
	end
	local centre, extent = restBox(button)
	if extent.X <= 0 or extent.Y <= 0 then
		self:_note("Flick")
		return
	end
	self:_note("Flick")
	local left = self:_leftSide()
	local at = centre
	local r = math.max(extent.X, extent.Y) / 2
	if left then
		local inset = num(dig(self:_spec("Press", "Splat"), "Inset"), FALLBACK.PressSplat.Inset)
		at = Vector2.new(centre.X - extent.X / 2 + inset * extent.Y, centre.Y)
		r = extent.Y / 2
	end
	local reach = math.min(r, FLICK_REACH * self:_pixelNow()) * 0.9
	local drops = num(dig(self:_spec("Deny", "Flick"), "Drops"), FALLBACK.FlickDrops)
	self:_spray(at, reach, drops, self:_color("Deny"), { Size = FLICK_SIZE, Spread = FLICK_SPREAD })
	self._last = { Kind = "Flick", Target = button:GetFullName(), X = at.X, Y = at.Y, Side = reach, Left = left, Drops = drops }
end

-- I11: everything dries within `seconds` (default M9's T.Close.Total, 0.40 s); the Step at the end clears the rest
function Ink.Close(self: Ink, seconds: number?)
	if self._destroyed then
		return
	end
	self:_note("Close")
	local now = self._t
	local within = math.max(if seconds ~= nil then seconds else num(self:_spec("Close", "Total"), FALLBACK.CloseTotal), 1e-3)
	local forced = InkSplat.dryEnd() / within -- kit seconds per real second to be dry by then
	for _, piece in self._pieces do
		if piece.DryAt == nil or (piece.DryAt :: number) > now then
			piece.DryAt = now
		end
		piece.DryRate = math.max(piece.DryRate or 0, forced, piece.Rate)
	end
	for _, droplet in self._drops do
		if droplet.DryAt == nil or (droplet.DryAt :: number) > now then
			droplet.DryAt = now
		end
		droplet.DryRate = math.max(droplet.DryRate or 0, forced, droplet.Rate)
	end
	for _, st in self._stamps do
		local at = st.DryAt
		if at == nil or at > now then
			st.DryAt = now
			st.DryTime = math.min(st.DryTime, within)
		elseif at + st.DryTime > now + within then
			st.DryAt = now
			st.DryTime = within
		end
	end
	for target, shake in self._shakes do
		if target.Parent ~= nil then
			target.Position = shake.Base
		end
	end
	table.clear(self._shakes)
	table.clear(self._timers)
	self:_finishGems(true)
	self._closeAt = now + within
end

-- every gem in flight ends now; with `call`, each one's onEach still runs (so the counter gets them all)
function Ink._finishGems(self: Ink, call: boolean)
	local gems = self._gems
	if #gems == 0 then
		return
	end
	self._gems = {}
	table.sort(gems, function(x: Gem, y: Gem): boolean
		return x.Start < y.Start
	end)
	for _, gem in gems do
		local image = gem.Image
		if image ~= nil then
			self:_recycleGem(image)
		end
		if call then
			local flight = gem.Flight
			flight.Landed += 1
			local each = flight.OnEach
			if each ~= nil then
				local ok, err = pcall(each, gem.Index, flight.Count)
				if not ok then
					warn("[ShopInk] Gems onEach: " .. tostring(err))
				end
			end
		end
	end
end

------------------------------------------------------------------------------------------------------------ stepping
function Ink._runTimers(self: Ink, t: number)
	local due: { Timer } = {}
	local keep: { Timer } = {}
	for _, timer in self._timers do
		if timer.At <= t then
			table.insert(due, timer)
		else
			table.insert(keep, timer)
		end
	end
	if #due == 0 then
		return
	end
	self._timers = keep
	table.sort(due, function(a: Timer, b: Timer): boolean
		return a.At < b.At
	end)
	for _, timer in due do
		if self._destroyed then
			return
		end
		self._t = timer.At -- it starts on time, even inside a long step
		local ok, err = pcall(timer.Run)
		self._t = t
		if not ok then
			warn("[ShopInk] " .. tostring(err))
		end
	end
end

function Ink._stepStamps(self: Ink, t: number)
	local stamp = InkSplat.Presets.Stamp
	for image, st in self._stamps do
		if image.Parent == nil then
			self._stamps[image] = nil
			continue
		end
		local landAt = st.LandAt
		local dryAt = st.DryAt
		if landAt == nil and (dryAt == nil or t < dryAt) then
			continue -- shown at rest (or holding until it dries): nothing moves
		end
		local scale, turn = 1, 0
		if landAt ~= nil then
			local kt = math.max(t - landAt, 0) * st.Rate
			if kt >= InkSplat.landEnd(stamp) then
				st.LandAt = nil
			else
				local pose = InkSplat.land(kt, stamp, st.Sign)
				scale, turn = pose.Scale, pose.Rotation
			end
		end
		local alpha = 1
		if dryAt ~= nil and t >= dryAt then
			local u = (t - dryAt) / st.DryTime
			if u >= 1 then
				self:_endStamp(st)
				continue
			end
			local q = TweenService:GetValue(math.clamp(u, 0, 1), st.DryStyle, st.DryDir)
			scale *= 1 - (1 - st.DryTo) * q
			alpha = 1 - q
		end
		image.ImageTransparency = st.Shown + (1 - st.Shown) * (1 - alpha)
		self:_pose(st, scale, turn)
	end
end

function Ink._stepShakes(self: Ink, t: number)
	for target, shake in self._shakes do
		local parent = target.Parent
		if parent == nil then
			self._shakes[target] = nil
			continue
		end
		if target.Position ~= shake.Last then
			shake.Base = target.Position -- its layout moved it: shake round the new spot
		end
		local u = (t - shake.Start) / shake.Time
		if u >= 1 then
			target.Position = shake.Base
			self._shakes[target] = nil
			continue
		end
		local e = TweenService:GetValue(math.clamp(u, 0, 1), shake.Style, shake.Dir)
		local px = shake.Amplitude * self:_pixelNow() * math.sin(2 * math.pi * shake.Swings * e) * (1 - e)
		local width = if parent:IsA("GuiBase2d") then (parent :: GuiBase2d).AbsoluteSize.X else 0
		target.Position = shake.Base + UDim2.fromScale(if width > 0 then px / width else 0, 0)
		shake.Last = target.Position -- read back: the engine stores it as float32
	end
end

function Ink._stepGems(self: Ink, t: number)
	if #self._gems == 0 then
		return
	end
	local area = self._fly.AbsoluteSize
	local aspect = if area.X > 0 then area.Y / area.X else 1
	local landed: { Gem } = {}
	local keep: { Gem } = {}
	for _, gem in self._gems do
		local age = t - gem.Start
		if age >= gem.Time then
			table.insert(landed, gem)
			continue
		end
		table.insert(keep, gem)
		local image = gem.Image
		if image == nil then
			continue
		end
		if age < 0 then
			image.Visible = false
			continue
		end
		local e = TweenService:GetValue(age / gem.Time, gem.Style, gem.Dir)
		local p = gem.From * ((1 - e) * (1 - e)) + gem.Via * (2 * (1 - e) * e) + gem.To * (e * e)
		local h = gem.Size * (1 + (gem.Peak - 1) * math.sin(math.pi * e)) * (1 + (gem.EndScale - 1) * e)
		image.Position = UDim2.fromScale(p.X, p.Y)
		image.Size = UDim2.fromScale(h * aspect, h)
		image.Visible = true
	end
	if #landed == 0 then
		return
	end
	self._gems = keep
	table.sort(landed, function(x: Gem, y: Gem): boolean
		return x.Start < y.Start
	end)
	for _, gem in landed do
		local image = gem.Image
		if image ~= nil then
			self:_recycleGem(image)
		end
		local flight = gem.Flight
		flight.Landed += 1
		local each = flight.OnEach
		if each ~= nil then
			local ok, err = pcall(each, gem.Index, flight.Count)
			if not ok then
				warn("[ShopInk] Gems onEach: " .. tostring(err))
			end
		end
		local target = flight.Target
		local dot = flight.Dot
		if dot ~= nil and flight.Landed >= flight.Count and self:_inkOn() and target ~= nil and target.Parent ~= nil then
			self:_dot(target, dot, GEM_DOT.Drops, GEM_DOT.Size, false) -- I6 (blue on the gems; E15: gold on the coins)
		end
	end
end

function Ink._stepPieces(self: Ink, t: number)
	local pieces = self._pieces
	for index = #pieces, 1, -1 do
		local piece = pieces[index]
		local age = t - piece.Start
		local kt = age * piece.Rate
		local scale, turn, alpha = 1, 0, 0
		local done = false
		if piece.Burst then
			local at = InkSplat.burst(kt)
			scale, alpha = at.Scale, at.Alpha
			done = kt >= InkSplat.burstEnd()
		else
			local at = InkSplat.land(kt, piece.Preset, piece.Sign)
			scale, turn, alpha = at.Scale, at.Rotation, at.Alpha
			local held = InkSplat.landEnd(piece.Preset) / piece.Rate + piece.Hold
			if age > held then
				local v = math.min((age - held) / math.max(piece.Fade, 1e-3), 1)
				done = v >= 1
				alpha *= 1 - v * v
			end
		end
		local dryAt = piece.DryAt
		if dryAt ~= nil and t >= dryAt then
			local since = (t - dryAt) * (piece.DryRate or piece.Rate)
			local dry = InkSplat.dry(since)
			scale *= dry.Scale
			alpha *= dry.Alpha
			done = done or since >= InkSplat.dryEnd()
		end
		if done then
			self:_removePiece(index)
			continue
		end
		local image = piece.Image
		image.Size = UDim2.fromScale(piece.Size * scale, piece.Size * scale)
		image.Rotation = piece.Turn + turn
		image.ImageTransparency = 1 - alpha
	end
end

function Ink._stepDrops(self: Ink, t: number)
	local drops = self._drops
	if #drops == 0 then
		return
	end
	local area = self._fly.AbsoluteSize
	local w, h = math.max(area.X, 1), math.max(area.Y, 1)
	for index = #drops, 1, -1 do
		local droplet = drops[index]
		local frame = droplet.Frame
		local dryAt = droplet.DryAt
		local dry: InkSplat.Pose? = nil
		local over = false
		if dryAt ~= nil and t >= dryAt then
			local since = (t - dryAt) * (droplet.DryRate or droplet.Rate)
			dry = InkSplat.dry(since)
			over = since >= InkSplat.dryEnd()
		end
		if t >= droplet.Ends or over then
			table.remove(drops, index)
			self:_recycle(frame)
			continue
		end
		local at = InkSplat.drop((t - droplet.Start) * droplet.Rate, droplet.Drop, droplet.Radius, droplet.Options, droplet.Pixel)
		if at == nil then
			-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) Visible / Rotation only when they change: nothing but ShopInk
			-- writes a droplet frame's Visible or Rotation (made and pooled here; the binder's fader skips the FlyLayer)
			if droplet.Shown ~= false then
				frame.Visible = false
				droplet.Shown = false
			end
			continue
		end
		local alpha, grow = at.Alpha, 1
		if dry ~= nil then
			alpha *= dry.Alpha
			grow = dry.Scale
		end
		frame.Position = UDim2.fromScale((droplet.Centre.X + at.X) / w, (droplet.Centre.Y + at.Y) / h)
		frame.Size = UDim2.fromScale(math.max(1, at.Width * grow) / w, math.max(1, at.Height * grow) / h)
		if droplet.Turn ~= at.Rotation then -- (2026-11-13, round 4 perf, audit client_ui_lobby#38) when it changes
			frame.Rotation = at.Rotation
			droplet.Turn = at.Rotation
		end
		frame.BackgroundTransparency = 1 - alpha
		if droplet.Shown ~= true then
			frame.Visible = true
			droplet.Shown = true
		end
	end
end

-- Moves everything on the ink's own clock by `dt` real seconds; returns whether anything is still live (false at
-- once when nothing is). Call it last in the screen's Step, after its own fades.
function Ink.Step(self: Ink, dt: number?): boolean
	if self._destroyed then
		return false
	end
	local step = if type(dt) == "number" and dt == dt and dt > 0 then dt else 0
	self._t += step
	if not self:IsBusy() then
		return false
	end
	local t = self._t
	if #self._timers > 0 then
		self:_runTimers(t)
	end
	local closeAt = self._closeAt
	if closeAt ~= nil and t >= closeAt then
		self:_purge()
		return false
	end
	self:_stepStamps(t)
	self:_stepShakes(t)
	self:_stepGems(t)
	self:_stepPieces(t)
	self:_stepDrops(t)
	return self:IsBusy()
end

-- Anything live (a splat, a droplet, a gem, a shake, a stamp landing or drying, a timer, a close under way).
function Ink.IsBusy(self: Ink): boolean
	if #self._pieces > 0 or #self._drops > 0 or #self._gems > 0 or #self._timers > 0 or self._closeAt ~= nil then
		return true
	end
	if next(self._shakes) ~= nil then
		return true
	end
	for _, st in self._stamps do
		if st.LandAt ~= nil or st.DryAt ~= nil then
			return true
		end
	end
	return false
end

function Ink.Inspect(self: Ink): { [string]: any }
	local stamped: { [string]: string } = {}
	local points = 0
	for image, st in self._stamps do
		local state = if st.DryAt ~= nil and (st.DryAt :: number) <= self._t then "Drying" elseif st.LandAt ~= nil then "Landing" else "Shown"
		if st.Owned then
			points += 1
			local header = image.Parent
			stamped["Point:" .. (if header ~= nil and header.Parent ~= nil then header.Parent.Name else "?")] = state
		else
			local button = image.Parent
			stamped[(if button ~= nil then priceKey(button) else nil) or image:GetFullName()] = state
		end
	end
	local shakes = 0
	for _ in self._shakes do
		shakes += 1
	end
	return {
		Clock = self._t,
		InkFx = self:_switch("InkFx") ~= false,
		Size = self:_knob(),
		TimeScale = self:_ts(),
		Side = if self:_leftSide() then "Left" else "Centre",
		Tier = self:_tierName(),
		Splats = #self._pieces,
		Holders = self._holders,
		Drops = #self._drops,
		Pool = #self._pool,
		Stamps = stamped,
		Points = points,
		Shakes = shakes,
		Gems = #self._gems,
		GemPool = #self._gemPool + (if self._flyPools.Gem ~= nil then #self._flyPools.Gem else 0),
		Flights = (function(): { [string]: number }
			local out: { [string]: number } = {}
			for _, gem in self._gems do
				out[gem.Template] = (out[gem.Template] or 0) + 1
			end
			return out
		end)(),
		Timers = #self._timers,
		Closing = self._closeAt ~= nil,
		Layer = self._fly:GetFullName(),
		Last = if self._last ~= nil then table.clone(self._last :: any) else nil,
		Calls = table.clone(self._calls),
		Busy = self:IsBusy(),
	}
end

-- Removes every splat, droplet, gem and timer now, puts shaken buttons back and every stamped splat at rest (hidden;
-- ours destroyed). The pools stay for the next moment. A gem's onEach does not run (Close runs them).
function Ink.Clear(self: Ink)
	for index = #self._pieces, 1, -1 do
		self:_removePiece(index)
	end
	for _, droplet in self._drops do
		self:_recycle(droplet.Frame)
	end
	table.clear(self._drops)
	for _, st in self._stamps do
		self:_endStamp(st)
	end
	table.clear(self._stamps)
	for target, shake in self._shakes do
		if target.Parent ~= nil then
			target.Position = shake.Base
		end
	end
	table.clear(self._shakes)
	self:_finishGems(true) -- (2026-11-12, audit client_ui_lobby#35) with onEach: the counter gets every gem
	table.clear(self._timers)
	self._closeAt = nil
end

-- the end of a close: nothing left behind, the pools too
function Ink._purge(self: Ink)
	self:Clear()
	for _, frame in self._pool do
		frame:Destroy()
	end
	table.clear(self._pool)
	for _, gem in self._gemPool do
		gem:Destroy()
	end
	table.clear(self._gemPool)
	for _, pool in self._flyPools do
		for _, image in pool do
			image:Destroy()
		end
	end
	table.clear(self._flyPools)
end

function Ink.Destroy(self: Ink)
	if self._destroyed then
		return
	end
	self:_purge()
	if self._madeFly then
		self._fly:Destroy()
	end
	self._destroyed = true
end

ShopInk.Ink = Ink

return ShopInk
