--!strict
--[[
	Top3Screen — part 3 of the round-end show as the Figma "Top3" frame (Splatoon UI › InkShot › Top3, 1217:883;
	reference/top3_show/PLAN.md §4 F1-F13, §6 R1-R5, §7, §8, §10, §11; build/CONTRACT.md "Screen"; record
	build/screen/CHANGES.md). The V2 binder of MatchHud.Screens.Top5PlayersScreen: the dispatcher picks it for a gui
	whose Version attribute is "Top3"; the 10-09 top-5 binder is Top5PlayersScreenV1 (the rollback, a template swap).
	It binds StarterGui.UI.Top5PlayersScreen built from Drafts.Top5PlayersScreen_Top3 (build/screen/template_top3.lua
	over t3-import's Drafts.Top3Screen_Import):

	  Screen.First / Second / Third       rank 1 / 2 / 3: a 375 x 208 design-px place group (sized by the screen's
	                                      height, a Phone minimum below PhoneHeight px), at its Figma spot
	    Body [Pose]                       the whole plate; Pose dries it away (F11)
	      Glow                            F8: the 1st's soft gold glow (hidden on the others)
	      Plate { Goo, Glint, Drop1..5 }  the goo plate (the Goo picture's box): F1 splat + F9 jelly, F10 glint, F2
	      Title [Fit] { PlaceWord [Pose], PlayerName }      F3 stamp + shine, F4 slide; shrinks to TitleMax (E5)
	      Splatters [Pose], Lifetime [Pose], Using [Fit] { Label, Weapon [Pose] { Glow, Shadow, Text, Shine } }
	      Plus [Pose]                     the gold "+N" over the Lifetime line (F6)
	      Sparkles { Spark1..5 { Fill } } R3: Epic / Legendary sparkles round the gun's name
	  Screen.LobbyBtn, Screen.XpStrip     today's LOBBY and "+N XP +N COINS" / LEVEL UP!, unchanged (D7, D3)
	  Screen.Version                      the InkShot version line (LoadoutModel.version, once a second of l; D17)
	Texts are units Frame { Shadow, Text [, Shine] [, Glow] } (every label of a unit shows the same words). The binder
	lays them out itself (TextScaled off, TextSize = the design size x the plate's px factor): the stat lines centre
	on the plate outline (LineX), the title row (place word, TitleGap, name) centres on TitleX.

	Part time l = seconds since the line-up part's reveal (RoundEnd). Rank r's plate time p = l - (Top3.Land[r] +
	Top3.PlateDelay): 3rd, 2nd, 1st (F12, D2). The motion is the mock-up's (reference/top3_show/preview/src/plates.js,
	the same numbers; InkSplat curves at the mock-up's time scales): F1 the goo splats on (Splat at x1/4), F2 five
	droplets fly out from under it (p 0.08 -> 0.42), F3 the place word stamps (p 0.16) then a metal shine (0.62 ->
	1.12), F4 the name slides in (0.26), F5 "N Splatters" drops in and counts (0.44, 0.85 s, punch at 1.3), F6 "N
	Lifetime" counts from Lifetime - LifetimeAdd (0.58 / 0.7, 0.9 s, punch at 1.62) under a gold "+N" (0.72 -> 1.72),
	F7 "Using" + the gun stamping in its tier colour (0.72 / 0.84; R2-R3 tier effects from 1.05), F8 the 1st's glow
	and F9 jelly breathing from 1.2, F10 a glint every 4 s, F11 the plates dry at Top3.ExitAt. A bot (no Lifetime)
	folds its Lifetime line away and "Using" moves up a line (D12); "1 Splatter" for one (D19).
	Tier (R1, R4, R5): the skin's ItemRarity tier with a skin (a Mythic skin shows as Legendary), else the gun's; the
	name "<Skin> <Gun>" (D9) else the gun's DisplayName; the frame's top-to-bottom look in ItemRarity's light ->
	middle stops (Common as drawn). Rare: one shine + a glow; Epic / Legendary: shine + sparkles + glow, again every
	3 s (D10). Low quality (SavedQualityLevel <= 3, read as MatchHud reads it, at Prepare): no gold glow (F8) and no
	sparkles. Reduced motion: fades only (no splat, stamp, slide, punch, flight, shine, glint, jelly).
	Placement (D6, M6): Render's `feet` (GUI px, MatchEndShow:FeetPoints()) puts plate r's anchor (the Goo's centre x,
	Top3.FeetDown design px under the group's top) on feet[r]; nil = its rest spot (GetCardPoints). The plates stay
	inside the Screen (the safe area). Rest spots: 3 players the Figma spots (SecondSide "Left" swaps the 2nd's and
	the 3rd's), 2 split round the centre (D15), 1 in the centre (E2).
	The screen shows with no UiScreens transition: every transparency is written here (authored values captured at
	bind, alpha on top), Render is pure in time and never clones (the template holds every part, hidden).

	API (MatchHud/RoundEnd; the same as Top5PlayersScreenV1 plus `feet`):
	  Top3Screen.new(gui, onLobby?, options?) -> Top3Screen   options { LowQuality: (() -> boolean)? } (specs)
	  :Prepare({ Entries, NameOf, LocalId?, Colors, Describe? })   Entries = Showcase.Top (ranks 1..3 are shown)
	  :GetCardPoints() -> { Vector2 }    per rank 1..#shown: GUI px of the plate's anchor at its rest spot
	  :Render(l, reduced, xp?, feet?)    xp = { Xp?, Coins?, LeveledUp? }; feet = { Vector2? } per rank
	  :GetButtons() -> { GuiButton }     { LobbyBtn }
	  :Reset()  :Inspect() (Design = "Top3")  :Destroy()
	Owner: Top 3 build, t3-screen, 2026-10-21.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local ItemRarity = require(ReplicatedStorage.Shared.Config.ItemRarity)
local MatchEndConfig = require(ReplicatedStorage.Shared.Config.MatchEndConfig)
local Format = require(script.Parent.Parent.Parent.ViewModels.Format)
local ResultsTimeline = require(script.Parent.Parent.Models.ResultsTimeline)
local Ui = require(script.Parent.Parent.Ui)
local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.UI.InkSplat)
local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)

export type Entry = {
	CombatantId: number,
	TeamId: number,
	Rank: number?,
	Kills: number,
	WeaponId: string?,
	Skin: string?,
	DisplayName: string?,
	Lifetime: number?, -- lifetime splats after this match (nil = a bot / no profile: the line folds away)
	LifetimeAdd: number?, -- this match's credited splats (the "+N")
}

export type PrepareInfo = {
	Entries: { Entry },
	NameOf: (combatantId: number) -> string,
	LocalId: number?,
	Colors: { [number]: Color3 },
	Describe: any?, -- (V1's award describer; no awards here)
}

export type XpInfo = { Xp: number?, Coins: number?, LeveledUp: boolean? }
export type Options = { LowQuality: (() -> boolean)? }

type FadeEntry = { Instance: Instance, Property: string, Base: number }
type FadeGroup = { Entries: { FadeEntry }, Alpha: number }
type Sized = { Frame: GuiObject, Base: UDim2, Scale: number }
type Fit = { Label: TextLabel, Key: string, Size: number }

-- A text unit: Frame { Shadow, Text [, Shine] [, Glow] } laid out by the binder.
type Unit = {
	Frame: GuiObject,
	Labels: { TextLabel },
	Strokes: { { Stroke: UIStroke, Base: number } },
	Size: number, -- the design TextSize (1080p)
	Height: number, -- the design box height
	Pose: UIScale?,
	Group: FadeGroup, -- every label but Shine / Glow
	Shine: TextLabel?,
	ShineGradient: UIGradient?,
	ShineGroup: FadeGroup?,
	Glow: TextLabel?,
	GlowStroke: UIStroke?,
	GlowGroup: FadeGroup?,
	Gradient: UIGradient?, -- the Text label's own (the metal / tier look)
	Text: string,
}

type Drop = { Image: ImageLabel, Position: UDim2, Size: UDim2, Centre: Vector2, Stagger: number }
type Spark = { Image: ImageLabel, Rim: ImageLabel?, Group: FadeGroup, Size: UDim2 }

-- The authored look of a part the binder moves (put back by Destroy).
type Authored = { Object: GuiObject, Position: UDim2, Size: UDim2, Rotation: number, Visible: boolean }

type Place = {
	Rank: number,
	Frame: GuiObject,
	Spot: UDim2, -- the template Position (the Figma spot, Scale of the Screen)
	SizeBase: UDim2,
	Body: GuiObject,
	BodyPose: UIScale,
	Glow: ImageLabel?,
	GlowGroup: FadeGroup,
	Plate: GuiObject,
	PlateSize: UDim2,
	PlateCentre: Vector2, -- design px in the group (the Goo's centre: the splat's and the dry's pivot)
	PlateDesign: Vector2, -- design px
	Goo: ImageLabel,
	GooGroup: FadeGroup,
	Glint: ImageLabel?,
	GlintGradient: UIGradient?,
	GlintGroup: FadeGroup,
	Drops: { Drop },
	Title: GuiObject,
	TitleFit: UIScale?,
	TitleY: number,
	Word: Unit,
	Name: Unit,
	Splatters: Unit,
	SplattersY: number,
	Lifetime: Unit,
	LifetimeY: number,
	Using: GuiObject,
	UsingFit: UIScale?,
	UsingY: number,
	Label: Unit,
	Weapon: Unit,
	Plus: Unit,
	Sparks: { Spark },
	-- content (Prepare)
	Entry: Entry?,
	Kills: number,
	Life: number?,
	LifeAdd: number,
	WeaponText: string,
	Tier: string,
	Look: TierLook,
	Hidden: boolean,
	-- layout (Render; design px in the group)
	LayoutKey: string,
	WordWidth: number,
	NameWidth: number,
	TitleWidth: number,
	TitleScale: number,
	UsingY_: number,
	LabelWidth: number,
	WeaponWidth: number,
	UsingScale: number,
	LifeRight: number,
	PlusWidth: number,
	Anchor: Vector2?, -- GUI px this frame
}

type Fields = {
	_gui: ScreenGui,
	_root: GuiObject,
	_places: { Place },
	_count: number,
	_options: Options,
	_low: boolean,
	_lobby: GuiButton?,
	_lobbyGroup: FadeGroup,
	_onLobby: (() -> ())?,
	_xp: GuiObject?,
	_xpGroup: FadeGroup,
	_level: GuiObject?,
	_levelGroup: FadeGroup,
	_levelSized: Sized?,
	_fits: { Fit },
	_version: TextLabel?,
	_versionGroup: FadeGroup,
	_versionAt: number?,
	_country: string?,
	_authored: { Authored },
	_connections: { any },
	_k: number,
	_phone: boolean,
	_l: number?,
	_reduced: boolean,
	_destroyed: boolean,
}

local Top3Screen = {}
Top3Screen.__index = Top3Screen

export type Top3Screen = typeof(setmetatable({} :: Fields, Top3Screen))

Top3Screen.Design = "Top3"
Top3Screen.RuntimeAttribute = "Top3Runtime" -- nothing is created at run time (the template holds every part)
Top3Screen.Ranks = table.freeze({ "First", "Second", "Third" })
Top3Screen.Ordinals = table.freeze({ "1st", "2nd", "3rd" })
Top3Screen.PhoneHeight = 500 -- px: below it the plates get PhoneScale (binder-patterns §11)
Top3Screen.PhoneScale = 1.3

-- Design px of a place group (Figma 375 x 208) and of the 1920 x 1080 frame.
local GROUP = Vector2.new(375, 208)
local FRAME = Vector2.new(1920, 1080)
local LINE_X = 183.6 -- the stat lines' centre: the plate outline's centre (PLAN §2)
local LINE_WIDTH = 367.2
local TITLE_X = 170 -- the title row's centre (PLAN §2, plates.js)
local TITLE_GAP = 10 -- place word -> name
local TITLE_MAX = 300 -- the row shrinks to fit the bar (F4, E5)
local USING_MAX = 360 -- "Using “…”" shrinks to fit the plate
local LINE_GAP = 41 -- a bot's "Using" moves up one line (D12)
local PLUS_GAP = 6 -- the "+N" starts this far right of the Lifetime line's end
local SOLO_X = 960 -- (E2) design px of the 1920 frame: one player, centred
local DUO_X = { 730, 1190 } -- (D15) two players: the 1st left of centre in front, the 2nd right behind
local SPLAT_TS, STAMP_TS, DRY_TS, PUNCH_TS, PLUS_TS = 4, 2, 2.2, 1.6, 0.6 -- the mock-up's InkSplat time scales
local FONT = Enum.Font.FredokaOne
local QUOTE_OPEN, QUOTE_CLOSE = "\u{201C}", "\u{201D}"
local GLINT_BAND = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.188, 1),
	NumberSequenceKeypoint.new(0.422, 0.45),
	NumberSequenceKeypoint.new(0.5, 0.15),
	NumberSequenceKeypoint.new(0.578, 0.45),
	NumberSequenceKeypoint.new(0.812, 1),
	NumberSequenceKeypoint.new(1, 1),
})
local SHINE_BAND = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.26, 1),
	NumberSequenceKeypoint.new(0.5, 0.05),
	NumberSequenceKeypoint.new(0.74, 1),
	NumberSequenceKeypoint.new(1, 1),
})
local LEVEL_FROM, LEVEL_PEAK, LEVEL_POP, LEVEL_FADE = 1.4, 0.92, 0.35, 0.12 -- LEVEL UP! (as V1)
local BIG_TEXT = "BigText" -- UiScale's UIScale on a label over 100 px (the XP strip, as V1)
local MAX_TEXT = 100
local FIT_FAMILY = "FredokaOne"
local VERSION_EVERY = 1 -- s of l

-- Plate-time beats (p, seconds; plates.js).
local B = table.freeze({
	DropAt = 0.08,
	DropTime = 0.34,
	DropStagger = 0.012,
	WordAt = 0.16,
	WordShineAt = 0.62,
	WordShine = 0.5,
	NameAt = 0.26,
	NameSlide = 0.3,
	NameFade = 0.12,
	NameFrom = 22, -- design px right of its place (2026-10-21: was -22, from the left, so it passed under the place word)
	LineIn = 0.28,
	LineFrom = -12, -- design px
	SplattersAt = 0.44,
	SplattersCount = 0.85,
	SplattersPunch = 1.3,
	LifetimeAt = 0.58,
	LifetimeCountAt = 0.7,
	LifetimeCount = 0.9,
	LifetimePunch = 1.62,
	PlusAt = 0.72,
	PlusTime = 1.0,
	PlusRise = 24, -- design px
	UsingAt = 0.72,
	WeaponAt = 0.84,
	TierShineAt = 1.05,
	TierShine = 0.55,
	TierEvery = 3, -- Epic / Legendary: the shine again every 3 s
	TierGlowAt = 0.9,
	SparkAt = 1.0,
	IdleAt = 1.2, -- F8 glow + F9 jelly
	GlintAfter = 0.4,
	GlintEvery = 4,
	GlintTime = 0.9,
})
Top3Screen.Beats = B

-- R1: the weapon name's look per tier (top -> bottom), glow ink, effects (D10).
type TierLook = { Top: Color3, Bottom: Color3, Glow: Color3?, Shine: boolean, Sparkle: boolean }

local function tierLook(tier: string): TierLook
	local sequence = ItemRarity.Gradient[tier] or ItemRarity.Gradient.Common
	local keys = sequence.Keypoints
	local top, bottom = keys[1].Value, keys[math.min(2, #keys)].Value
	if tier == "Common" then
		top, bottom = Color3.fromHex("FFFFFF"), Color3.fromHex("999999") -- as drawn (Figma "InkBlaster")
	end
	local rich = tier == "Rare" or tier == "Epic" or tier == "Legendary"
	return {
		Top = top,
		Bottom = bottom,
		Glow = if rich then ItemRarity.Color[tier] else nil,
		Shine = rich,
		Sparkle = tier == "Epic" or tier == "Legendary",
	}
end
Top3Screen.tierLook = tierLook

------------------------------------------------------------------------------------------------
-- Pure helpers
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
	local v = 1 - clamp01(u)
	return 1 - v * v * v
end

local function outBack(u: number, s: number): number
	local v = clamp01(u) - 1
	return 1 + (s + 1) * v * v * v + s * v * v
end

local function smooth(u: number): number
	local v = clamp01(u)
	return v * v * (3 - 2 * v)
end

-- InkSplat at the mock-up's time scale `ts` (InkSplat plays at InkSplat.TimeScale).
local function at(t: number, ts: number): number
	return t * InkSplat.TimeScale / ts
end

local function number(value: any): number
	return if type(value) == "number" and value == value and value ~= math.huge then math.max(0, value) else 0
end

-- When rank r's plate is revealed (part time l).
function Top3Screen.plateAt(rank: number): number
	local top3 = MatchEndConfig.Top3
	return (top3.Land[rank] or top3.Land[#top3.Land]) + top3.PlateDelay
end

-- "137 Splatters"; "1 Splatter" (D19).
function Top3Screen.splattersText(count: number): string
	local n = math.floor(number(count) + 0.5)
	return Format.thousands(n) .. (if n == 1 then " Splatter" else " Splatters")
end

function Top3Screen.lifetimeText(count: number): string
	return Format.thousands(math.floor(number(count) + 0.5)) .. " Lifetime"
end

-- The value a count shows at progress u (0..1, out-cubic), whole.
function Top3Screen.countAt(from: number, to: number, u: number): number
	return math.floor(lerp(from, to, outCubic(u)) + 0.5)
end

local function skinRecord(skin: string?): any
	if type(skin) ~= "string" or skin == "" or skin == ItemCatalog.DefaultSkinId then
		return nil
	end
	local record = (ItemCatalog.Skins :: any)[skin]
	return if type(record) == "table" then record else nil
end

-- The "Using" gun: its name (D9 "<Skin> <Gun>") and tier (R4 the skin's, R5 Mythic -> Legendary; else the gun's).
function Top3Screen.weaponOf(weaponId: string?, skin: string?): (string, string)
	local id = if type(weaponId) == "string" and weaponId ~= "" then weaponId else ItemCatalog.StarterLoadout.Primary
	local item = (ItemCatalog.Items :: any)[id]
	local gun = if type(item) == "table" and type(item.DisplayName) == "string" then item.DisplayName else id
	local tier = ItemRarity.of(id)
	local record = skinRecord(skin)
	if record ~= nil then
		local skinName = if type(record.DisplayName) == "string" then record.DisplayName else ""
		local rarity = record.Rarity
		if rarity == "Mythic" then
			tier = "Legendary"
		elseif ItemRarity.isTier(rarity) then
			tier = rarity
		end
		if skinName ~= "" then
			gun = skinName .. " " .. gun
		end
	end
	return gun, tier
end

-- The rest anchor of rank `rank` among `count` (design px of the 1920 x 1080 frame), from the template's spots
-- (`spots[r]` = the anchor of the First / Second / Third group at its Figma spot).
function Top3Screen.restAnchor(rank: number, count: number, spots: { Vector2 }, secondSide: string?): Vector2
	local left = secondSide == "Left"
	if count >= 3 then
		if rank == 1 then
			return spots[1]
		elseif rank == 2 then
			return if left then spots[3] else spots[2]
		end
		return if left then spots[2] else spots[3]
	elseif count == 2 then
		local x = DUO_X[rank] or SOLO_X
		if left then
			x = FRAME.X - x
		end
		return Vector2.new(x, if rank == 1 then spots[1].Y else spots[2].Y)
	end
	return Vector2.new(SOLO_X, spots[1].Y)
end

------------------------------------------------------------------------------------------------
-- Fade groups (as V1: the authored transparencies, alpha on top)
------------------------------------------------------------------------------------------------

local function record(group: FadeGroup, instance: Instance, property: string, value: number)
	if value >= 1 then
		return
	end
	table.insert(group.Entries, { Instance = instance, Property = property, Base = value })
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
	if not force and math.abs(group.Alpha - value) < 1e-4 then
		return
	end
	group.Alpha = value
	local hidden = 1 - value
	for _, entry in group.Entries do
		if entry.Instance.Parent ~= nil then
			(entry.Instance :: any)[entry.Property] = entry.Base + (1 - entry.Base) * hidden
		end
	end
end

local function setVisible(object: GuiObject?, visible: boolean)
	if object ~= nil and object.Visible ~= visible then
		object.Visible = visible
	end
end

local function setScale(scale: UIScale?, value: number)
	if scale ~= nil and math.abs(scale.Scale - value) > 1e-5 then
		scale.Scale = value
	end
end

local function setPosition(object: GuiObject, value: UDim2)
	if object.Position ~= value then
		object.Position = value
	end
end

local function setSize(object: GuiObject, value: UDim2)
	if object.Size ~= value then
		object.Size = value
	end
end

local function setRotation(object: GuiObject, value: number)
	if math.abs(object.Rotation - value) > 1e-4 then
		object.Rotation = value
	end
end

-- Position + Size of `object` centred at (cx, cy) design px inside a parent of design size `parent`.
local function layoutBox(object: GuiObject, cx: number, cy: number, w: number, h: number, parent: Vector2)
	setPosition(object, UDim2.fromScale(cx / parent.X, cy / parent.Y))
	setSize(object, UDim2.fromScale(w / parent.X, h / parent.Y))
end

local function sized(frame: GuiObject?): Sized?
	return if frame ~= nil then { Frame = frame, Base = frame.Size, Scale = 1 } else nil
end

local function setSized(item: Sized?, value: number)
	if item == nil or item.Scale == value then
		return
	end
	item.Scale = value
	local base = item.Base
	item.Frame.Size = UDim2.new(base.X.Scale * value, base.X.Offset * value, base.Y.Scale * value, base.Y.Offset * value)
end

-- (V1) The TextSize that fits a BigText label's text into its box (the XP strip on very big screens).
local function fitSize(fit: Fit): number?
	local label = fit.Label
	if label.TextScaled or label.Parent == nil then
		return nil
	end
	local big = label:FindFirstChild(BIG_TEXT)
	if big == nil or not big:IsA("UIScale") or not string.find(label.FontFace.Family, FIT_FAMILY, 1, true) then
		return nil
	end
	local size = label.AbsoluteSize
	if not (size.X > 0 and size.Y > 0) then
		return nil
	end
	local box = MAX_TEXT * size.X / size.Y
	local key = label.Text .. "|" .. math.floor(box + 0.5)
	if fit.Key ~= key then
		fit.Key = key
		local function width(textSize: number): number
			return TextService:GetTextSize(label.Text, textSize, FONT, Vector2.new(1e5, 1e5)).X
		end
		local full = width(MAX_TEXT)
		local fitted = if full > box then math.max(1, math.floor(MAX_TEXT * box / full)) else MAX_TEXT
		while fitted > 1 and fitted < MAX_TEXT and width(fitted) > box do
			fitted -= 1
		end
		fit.Size = fitted
	end
	return fit.Size
end

local function applyFit(fit: Fit)
	local target = fitSize(fit)
	if target ~= nil and fit.Label.TextSize ~= target then
		fit.Label.TextSize = target
	end
end

local function fitsOf(frames: { GuiObject? }, into: { Fit })
	for _, frame in frames do
		if frame ~= nil then
			for _, child in frame:GetChildren() do
				if child:IsA("TextLabel") then
					table.insert(into, { Label = child, Key = "", Size = MAX_TEXT })
				end
			end
		end
	end
end

------------------------------------------------------------------------------------------------
-- Construction
------------------------------------------------------------------------------------------------

local function need(root: Instance, path: string): Instance
	local found = Ui.find(root, path)
	if found == nil then
		error("Top3Screen: the template is missing " .. root:GetFullName() .. "." .. path, 3)
	end
	return found
end

local function needGui(root: Instance, path: string): GuiObject
	local found = need(root, path)
	assert(found:IsA("GuiObject"), "Top3Screen: " .. path .. " is not a GuiObject")
	return found
end

local function uiScale(object: Instance?, name: string): UIScale?
	local found = if object ~= nil then object:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("UIScale") then found else nil
end

local function remember(list: { Authored }, object: GuiObject)
	table.insert(list, { Object = object, Position = object.Position, Size = object.Size, Rotation = object.Rotation, Visible = object.Visible })
end

local function unitOf(frame: GuiObject, authored: { Authored }): Unit
	local labels: { TextLabel } = {}
	local strokes: { { Stroke: UIStroke, Base: number } } = {}
	local shine = frame:FindFirstChild("Shine")
	local glow = frame:FindFirstChild("Glow")
	local text = frame:FindFirstChild("Text")
	for _, child in frame:GetChildren() do
		if child:IsA("TextLabel") then
			table.insert(labels, child)
			for _, item in child:GetChildren() do
				-- (the Glow label's stroke pulses in Render)
				if item:IsA("UIStroke") and child ~= glow then
					local base = item:GetAttribute("DesignThickness")
					table.insert(strokes, { Stroke = item, Base = if type(base) == "number" then base else item.Thickness })
				end
			end
		end
	end
	assert(text ~= nil and text:IsA("TextLabel"), "Top3Screen: the text unit " .. frame:GetFullName() .. " has no Text label")
	local size = frame:GetAttribute("DesignTextSize")
	local height = frame:GetAttribute("DesignHeight")
	remember(authored, frame)
	local shineLabel = if shine ~= nil and shine:IsA("TextLabel") then shine else nil
	local glowLabel = if glow ~= nil and glow:IsA("TextLabel") then glow else nil
	local shineGradient = if shineLabel ~= nil then shineLabel:FindFirstChildOfClass("UIGradient") else nil
	local glowStroke = if glowLabel ~= nil then glowLabel:FindFirstChildOfClass("UIStroke") else nil
	if shineLabel ~= nil then
		remember(authored, shineLabel)
	end
	if glowLabel ~= nil then
		remember(authored, glowLabel)
	end
	return {
		Frame = frame,
		Labels = labels,
		Strokes = strokes,
		Size = if type(size) == "number" then size else (text :: TextLabel).TextSize,
		Height = if type(height) == "number" then height else 30,
		Pose = uiScale(frame, "Pose"),
		Group = fadeGroup({ frame }, { shineLabel, glowLabel }),
		Shine = shineLabel,
		ShineGradient = shineGradient,
		ShineGroup = if shineLabel ~= nil then fadeGroup({ shineLabel }) else nil,
		Glow = glowLabel,
		GlowStroke = glowStroke,
		GlowGroup = if glowLabel ~= nil then fadeGroup({ glowLabel }) else nil,
		Gradient = (text :: TextLabel):FindFirstChildOfClass("UIGradient"),
		Text = (text :: TextLabel).Text,
	}
end

-- Every label of a unit shows the same words (Shadow, Text, Shine, Glow).
local function setUnitText(unit: Unit, text: string)
	if unit.Text == text then
		return
	end
	unit.Text = text
	for _, label in unit.Labels do
		if label.Text ~= text then
			label.Text = text
		end
	end
end

-- Centre y (design px in the group) of a unit / frame from its authored Position (Scale of a GROUP-sized parent).
local function yOf(object: GuiObject): number
	return object.Position.Y.Scale * GROUP.Y
end

local function placeOf(root: GuiObject, rank: number, authored: { Authored }): Place
	local frame = needGui(root, Top3Screen.Ranks[rank])
	local body = needGui(frame, "Body")
	local plate = needGui(body, "Plate")
	local goo = need(plate, "Goo") :: ImageLabel
	local glint = Ui.find(plate, "Glint")
	local glow = Ui.find(body, "Glow")
	local title = needGui(body, "Title")
	local using = needGui(body, "Using")
	local drops: { Drop } = {}
	local plateDesign = Vector2.new(plate.Size.X.Scale * GROUP.X, plate.Size.Y.Scale * GROUP.Y)
	local plateCentre = Vector2.new(plate.Position.X.Scale * GROUP.X, plate.Position.Y.Scale * GROUP.Y)
	for index = 1, 5 do
		local drop = Ui.find(plate, "Drop" .. index)
		if drop ~= nil and drop:IsA("ImageLabel") then
			local centre = Vector2.new(drop.Position.X.Scale * plateDesign.X, drop.Position.Y.Scale * plateDesign.Y)
			local groupX = plateCentre.X - plateDesign.X / 2 + centre.X
			remember(authored, drop)
			table.insert(drops, {
				Image = drop,
				Position = drop.Position,
				Size = drop.Size,
				Centre = centre,
				Stagger = math.fmod(math.max(0, groupX), 7) * B.DropStagger,
			})
		end
	end
	local sparks: { Spark } = {}
	local sparkles = Ui.find(body, "Sparkles")
	for index = 1, 5 do
		local spark = if sparkles ~= nil then sparkles:FindFirstChild("Spark" .. index) else nil
		if spark ~= nil and spark:IsA("ImageLabel") then
			local rim = spark:FindFirstChild("Rim")
			remember(authored, spark)
			table.insert(sparks, {
				Image = spark,
				Rim = if rim ~= nil and rim:IsA("ImageLabel") then rim else nil,
				Group = fadeGroup({ spark }),
				Size = spark.Size,
			})
		end
	end
	remember(authored, frame)
	remember(authored, body)
	remember(authored, plate)
	remember(authored, title)
	remember(authored, using)
	local glowImage = if glow ~= nil and glow:IsA("ImageLabel") then glow else nil
	local glintImage = if glint ~= nil and glint:IsA("ImageLabel") then glint else nil
	if glowImage ~= nil then
		remember(authored, glowImage)
	end
	if glintImage ~= nil then
		remember(authored, glintImage)
	end
	local word = unitOf(needGui(title, "PlaceWord"), authored)
	local name = unitOf(needGui(title, "PlayerName"), authored)
	local splatters = unitOf(needGui(body, "Splatters"), authored)
	local lifetime = unitOf(needGui(body, "Lifetime"), authored)
	local label = unitOf(needGui(using, "Label"), authored)
	local weapon = unitOf(needGui(using, "Weapon"), authored)
	local plus = unitOf(needGui(body, "Plus"), authored)
	return {
		Rank = rank,
		Frame = frame,
		Spot = frame.Position,
		SizeBase = frame.Size,
		Body = body,
		BodyPose = uiScale(body, "Pose") or error("Top3Screen: " .. body:GetFullName() .. " has no Pose UIScale"),
		Glow = glowImage,
		GlowGroup = fadeGroup({ glowImage }),
		Plate = plate,
		PlateSize = plate.Size,
		PlateCentre = plateCentre,
		PlateDesign = plateDesign,
		Goo = goo,
		GooGroup = fadeGroup({ goo }),
		Glint = glintImage,
		GlintGradient = if glintImage ~= nil then glintImage:FindFirstChildOfClass("UIGradient") else nil,
		GlintGroup = fadeGroup({ glintImage }),
		Drops = drops,
		Title = title,
		TitleFit = uiScale(title, "Fit"),
		TitleY = yOf(title),
		Word = word,
		Name = name,
		Splatters = splatters,
		SplattersY = yOf(splatters.Frame),
		Lifetime = lifetime,
		LifetimeY = yOf(lifetime.Frame),
		Using = using,
		UsingFit = uiScale(using, "Fit"),
		UsingY = yOf(using),
		Label = label,
		Weapon = weapon,
		Plus = plus,
		Sparks = sparks,
		Entry = nil,
		Kills = 0,
		Life = nil,
		LifeAdd = 0,
		WeaponText = "",
		Tier = "Common",
		Look = tierLook("Common"),
		Hidden = false,
		LayoutKey = "",
		WordWidth = 0,
		NameWidth = 0,
		TitleWidth = 0,
		TitleScale = 1,
		UsingY_ = yOf(using),
		LabelWidth = 0,
		WeaponWidth = 0,
		UsingScale = 1,
		LifeRight = LINE_X,
		PlusWidth = 0,
		Anchor = nil,
	}
end

-- (as MatchHud) a low graphics quality: SavedQualityLevel 1-3 (Automatic is not low).
local function defaultLowQuality(): boolean
	local ok, level = pcall(function(): any
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel
	end)
	return ok and level ~= Enum.SavedQualitySetting.Automatic and (level :: EnumItem).Value <= 3
end

local loadoutModelCache: any = nil

-- LobbyController.LoadoutModel (the InkShot version line), when it can be required.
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

function Top3Screen.new(gui: ScreenGui, onLobby: (() -> ())?, options: Options?): Top3Screen
	local root = needGui(gui, "Screen")
	local authored: { Authored } = {}
	local places: { Place } = {}
	for rank = 1, 3 do
		table.insert(places, placeOf(root, rank, authored))
	end
	local lobbyFound = Ui.find(root, "LobbyBtn")
	local lobby: GuiButton? = if lobbyFound ~= nil and lobbyFound:IsA("GuiButton") then lobbyFound else nil
	local xp = Ui.gui(root, "XpStrip")
	local level = Ui.gui(xp, "LevelUp")
	local versionFound = Ui.find(root, "Version")
	local version: TextLabel? = if versionFound ~= nil and versionFound:IsA("TextLabel") then versionFound else nil
	local fields: Fields = {
		_gui = gui,
		_root = root,
		_places = places,
		_count = 0,
		_options = options or {},
		_low = false,
		_lobby = lobby,
		_lobbyGroup = fadeGroup({ lobby }),
		_onLobby = onLobby,
		_xp = xp,
		_xpGroup = fadeGroup({ xp }, { level }),
		_level = level,
		_levelGroup = fadeGroup({ level }),
		_levelSized = sized(level),
		_fits = {},
		_version = version,
		_versionGroup = fadeGroup({ version }),
		_versionAt = nil,
		_country = nil,
		_authored = authored,
		_connections = {},
		_k = 0,
		_phone = false,
		_l = nil,
		_reduced = false,
		_destroyed = false,
	}
	local self = setmetatable(fields, Top3Screen)
	fitsOf({ xp, level }, self._fits)
	for _, fit in self._fits do
		table.insert(self._connections, fit.Label:GetPropertyChangedSignal("TextSize"):Connect(function()
			applyFit(fit)
		end))
	end
	if lobby ~= nil then
		local handle = UiFx.Button(lobby, { Sound = UiFx.Sounds.Confirm })
		table.insert(
			self._connections,
			(handle.Activated :: any):Connect(function()
				-- never while hidden (the screen stays enabled at alpha 0 through the show)
				if self._destroyed or not lobby.Visible or self._lobbyGroup.Alpha <= 0 then
					return
				end
				local callback = self._onLobby
				if callback ~= nil then
					callback()
				end
			end)
		)
	end
	if version ~= nil then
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
	self:Reset()
	return self
end

function Top3Screen.GetButtons(self: Top3Screen): { GuiButton }
	return if self._lobby ~= nil then { self._lobby :: GuiButton } else {}
end

------------------------------------------------------------------------------------------------
-- Content
------------------------------------------------------------------------------------------------

local function nameFor(info: PrepareInfo, entry: Entry): string
	local name: string? = nil
	if type(info.NameOf) == "function" then
		local ok, value = pcall(info.NameOf, entry.CombatantId)
		if ok and type(value) == "string" and value ~= "" then
			name = value
		end
	end
	if name == nil and type(entry.DisplayName) == "string" and entry.DisplayName ~= "" then
		name = entry.DisplayName
	end
	return name or "Player"
end

local function paintGradient(gradient: UIGradient?, top: Color3, bottom: Color3)
	if gradient == nil then
		return
	end
	local sequence = ColorSequence.new(top, bottom)
	if gradient.Color ~= sequence then
		gradient.Color = sequence
	end
end

function Top3Screen.Prepare(self: Top3Screen, info: PrepareInfo)
	local entries: { Entry } = if type(info.Entries) == "table" then info.Entries else {}
	local count = math.min(#entries, #self._places)
	self._count = count
	local probe = self._options.LowQuality or defaultLowQuality
	local ok, low = pcall(probe)
	self._low = ok and low == true
	for rank, place in self._places do
		local entry = if rank <= count then entries[rank] else nil
		place.Entry = entry
		place.LayoutKey = ""
		setVisible(place.Frame, entry ~= nil)
		if entry == nil then
			continue
		end
		setUnitText(place.Word, Top3Screen.Ordinals[rank])
		setUnitText(place.Name, nameFor(info, entry))
		place.Kills = math.floor(number(entry.Kills) + 0.5)
		local life = entry.Lifetime
		if type(life) == "number" and life == life and life ~= math.huge then
			place.Life = math.floor(math.max(0, life) + 0.5)
			place.LifeAdd = math.min(math.floor(number(entry.LifetimeAdd) + 0.5), place.Life :: number)
		else
			place.Life = nil
			place.LifeAdd = 0
		end
		setVisible(place.Lifetime.Frame, place.Life ~= nil)
		setUnitText(place.Splatters, Top3Screen.splattersText(place.Kills))
		setUnitText(place.Lifetime, Top3Screen.lifetimeText(place.Life or 0))
		setUnitText(place.Plus, "+" .. Format.thousands(place.LifeAdd))
		local gun, tier = Top3Screen.weaponOf(entry.WeaponId, entry.Skin)
		place.WeaponText = QUOTE_OPEN .. gun .. QUOTE_CLOSE
		place.Tier = tier
		setUnitText(place.Label, "Using ")
		setUnitText(place.Weapon, place.WeaponText)
		local look = tierLook(tier)
		place.Look = look
		paintGradient(place.Weapon.Gradient, look.Top, look.Bottom)
		local glow = place.Weapon.Glow
		if glow ~= nil then
			local ink = look.Glow or Color3.new(1, 1, 1)
			glow.TextColor3 = ink
			local stroke = place.Weapon.GlowStroke
			if stroke ~= nil then
				stroke.Color = ink
			end
		end
		for _, spark in place.Sparks do
			local rim = spark.Rim
			if rim ~= nil then
				rim.ImageColor3 = look.Glow or Color3.new(1, 1, 1)
			end
		end
	end
	self._versionAt = nil
end

------------------------------------------------------------------------------------------------
-- Layout
------------------------------------------------------------------------------------------------

-- The Screen's box (GUI px) and the plates' px per design px (by the screen's height; Phone minimum).
local function frameOf(self: Top3Screen): (Vector2, Vector2, number, boolean)
	local root = self._root
	local origin, size = root.AbsolutePosition, root.AbsoluteSize
	if not (size.X > 0 and size.Y > 0) then
		return Vector2.zero, FRAME, 1, false
	end
	local phone = size.Y > 1 and size.Y < Top3Screen.PhoneHeight
	local base = self._places[1].SizeBase
	local k = (base.Y.Scale * size.Y + base.Y.Offset) / GROUP.Y * (if phone then Top3Screen.PhoneScale else 1)
	return origin, size, k, phone
end

-- Where the anchor (the Goo's centre x, FeetDown design px under the top) sits in a group, design px.
local function anchorIn(place: Place): Vector2
	return Vector2.new(place.PlateCentre.X, MatchEndConfig.Top3.FeetDown)
end

-- The template's spots as anchors in 1920 x 1080 design px (for restAnchor).
local function spotAnchors(self: Top3Screen): { Vector2 }
	local list: { Vector2 } = {}
	for rank, place in self._places do
		local spot = place.Spot
		local centre = Vector2.new(spot.X.Scale * FRAME.X, spot.Y.Scale * FRAME.Y)
		list[rank] = centre + anchorIn(place) - GROUP / 2
	end
	return list
end

-- Rank r's rest anchor in GUI px.
local function restAnchorPx(self: Top3Screen, rank: number, origin: Vector2, size: Vector2, k: number): Vector2
	local spots = spotAnchors(self)
	local design = Top3Screen.restAnchor(rank, self._count, spots, MatchEndConfig.Top3.SecondSide)
	-- x / y as fractions of the 1920 x 1080 frame; the anchor's offset from the group's centre is the plate's px
	local place = self._places[rank]
	local spotCentre = design - anchorIn(place) + GROUP / 2 -- the design centre the frame would have
	local centre = origin + Vector2.new(spotCentre.X / FRAME.X * size.X, spotCentre.Y / FRAME.Y * size.Y)
	return centre + (anchorIn(place) - GROUP / 2) * k
end

function Top3Screen.GetCardPoints(self: Top3Screen): { Vector2 }
	local origin, size, k = frameOf(self)
	local points: { Vector2 } = {}
	for rank = 1, self._count do
		table.insert(points, restAnchorPx(self, rank, origin, size, k))
	end
	return points
end

local function textWidth(text: string, designSize: number, k: number): number
	if text == "" then
		return 0
	end
	local px = math.clamp(math.round(designSize * k), 1, MAX_TEXT)
	return TextService:GetTextSize(text, px, FONT, Vector2.new(1e5, 1e5)).X / math.max(k, 1e-3)
end

-- TextSize and outline of a unit at px factor k.
local function sizeUnit(unit: Unit, k: number)
	local px = math.clamp(math.round(unit.Size * k), 1, MAX_TEXT)
	for _, label in unit.Labels do
		if label.TextSize ~= px then
			label.TextSize = px
		end
	end
	for _, item in unit.Strokes do
		local thickness = math.max(item.Base * k, if item.Base > 0 then 0.75 else 0)
		if math.abs(item.Stroke.Thickness - thickness) > 1e-3 then
			item.Stroke.Thickness = thickness
		end
	end
end

-- Lays out one plate's texts (design px in the group) when its words or the px factor change.
local function layoutPlace(place: Place, k: number)
	local key = string.format("%.4f|%s|%s|%s|%s|%s", k, place.Word.Text, place.Name.Text, place.WeaponText, place.Plus.Text, tostring(place.Life))
	if place.LayoutKey == key then
		return
	end
	place.LayoutKey = key
	for _, unit in { place.Word, place.Name, place.Splatters, place.Lifetime, place.Label, place.Weapon, place.Plus } do
		sizeUnit(unit, k)
	end
	-- the title row: place word, TITLE_GAP, name, centred on TITLE_X; shrinks to TITLE_MAX
	local wordW = textWidth(place.Word.Text, place.Word.Size, k)
	local nameW = textWidth(place.Name.Text, place.Name.Size, k)
	local rowW = wordW + TITLE_GAP + nameW
	place.WordWidth, place.NameWidth, place.TitleWidth = wordW, nameW, rowW
	place.TitleScale = if rowW > TITLE_MAX then TITLE_MAX / rowW else 1
	local rowH = math.max(place.Word.Height, place.Name.Height)
	layoutBox(place.Title, TITLE_X, place.TitleY, math.max(rowW, 1), rowH, GROUP)
	local row = Vector2.new(math.max(rowW, 1), rowH)
	layoutBox(place.Word.Frame, wordW / 2, rowH / 2, math.max(wordW, 1), place.Word.Height, row)
	layoutBox(place.Name.Frame, wordW + TITLE_GAP + nameW / 2, rowH / 2, math.max(nameW, 1), place.Name.Height, row)
	setScale(place.TitleFit, place.TitleScale)
	-- the stat lines: full-width, centred on LINE_X (TextXAlignment Center)
	layoutBox(place.Splatters.Frame, LINE_X, place.SplattersY, LINE_WIDTH, place.Splatters.Height, GROUP)
	layoutBox(place.Lifetime.Frame, LINE_X, place.LifetimeY, LINE_WIDTH, place.Lifetime.Height, GROUP)
	-- "Using “Gun”": the two labels centred together; a bot's line moves up one line (D12)
	local all = textWidth("Using " .. place.WeaponText, place.Weapon.Size, k)
	local weaponW = textWidth(place.WeaponText, place.Weapon.Size, k)
	local labelW = math.max(0, all - weaponW)
	place.LabelWidth, place.WeaponWidth = labelW, weaponW
	place.UsingScale = if all > USING_MAX then USING_MAX / all else 1
	place.UsingY_ = if place.Life == nil then place.LifetimeY else place.UsingY
	local usingH = math.max(place.Label.Height, place.Weapon.Height)
	layoutBox(place.Using, LINE_X, place.UsingY_, LINE_WIDTH, usingH, GROUP)
	local line = Vector2.new(LINE_WIDTH, usingH)
	local left = LINE_WIDTH / 2 - all / 2
	layoutBox(place.Label.Frame, left + labelW / 2, usingH / 2, math.max(labelW, 1), place.Label.Height, line)
	layoutBox(place.Weapon.Frame, left + labelW + weaponW / 2, usingH / 2, math.max(weaponW, 1), place.Weapon.Height, line)
	setScale(place.UsingFit, place.UsingScale)
	-- the "+N": right of the Lifetime line's final words
	local lifeW = textWidth(Top3Screen.lifetimeText(place.Life or 0), place.Lifetime.Size, k)
	place.LifeRight = LINE_X + lifeW / 2
	place.PlusWidth = textWidth(place.Plus.Text, place.Plus.Size, k)
end

------------------------------------------------------------------------------------------------
-- Frames
------------------------------------------------------------------------------------------------

local function hideLobby(self: Top3Screen)
	setAlpha(self._lobbyGroup, 0, true)
	local lobby = self._lobby
	if lobby ~= nil then
		if GuiService.SelectedObject == lobby then
			GuiService.SelectedObject = nil
		end
		lobby.Visible = false
	end
end

local function hidePlace(place: Place, force: boolean?)
	if place.Hidden and not force then
		return
	end
	place.Hidden = true
	setAlpha(place.GooGroup, 0, true)
	setAlpha(place.GlintGroup, 0, true)
	setAlpha(place.GlowGroup, 0, true)
	for _, unit in { place.Word, place.Name, place.Splatters, place.Lifetime, place.Label, place.Weapon, place.Plus } do
		setAlpha(unit.Group, 0, true)
		setAlpha(unit.ShineGroup, 0, true)
		setAlpha(unit.GlowGroup, 0, true)
		setVisible(unit.Shine, false)
		setVisible(unit.Glow, false)
		setScale(unit.Pose, 1)
	end
	setVisible(place.Glint, false)
	setVisible(place.Glow, false)
	setVisible(place.Plus.Frame, false)
	for _, drop in place.Drops do
		drop.Image.ImageTransparency = 1
		drop.Image.Visible = false
	end
	for _, spark in place.Sparks do
		setAlpha(spark.Group, 0, true)
		spark.Image.Visible = false
	end
	setScale(place.BodyPose, 1)
	setPosition(place.Body, UDim2.fromScale(0.5, 0.5))
	setSize(place.Plate, place.PlateSize)
	setRotation(place.Plate, 0)
end

-- Everything hidden and at rest (the screen can stay enabled: nothing shows, nothing is clickable).
function Top3Screen.Reset(self: Top3Screen)
	self._l = nil
	for _, place in self._places do
		hidePlace(place, true)
		setPosition(place.Frame, place.Spot)
		place.Anchor = nil
	end
	setAlpha(self._xpGroup, 0, true)
	setAlpha(self._levelGroup, 0, true)
	setSized(self._levelSized, 1)
	setVisible(self._xp, false)
	setAlpha(self._versionGroup, 0, true)
	hideLobby(self)
end

-- A line drops in under the plate (F5-F7): alpha and the y offset (design px).
local function lineIn(p: number, t0: number, reduced: boolean): (number, number)
	local u = (p - t0) / B.LineIn
	if reduced then
		return clamp01(u), 0
	end
	return clamp01(u * 2), lerp(B.LineFrom, 0, outBack(u, 2.2))
end

-- A band sweeping across (0..1 of its pass) as the UIGradient's offset: from left of the part to right of it.
local function sweep(gradient: UIGradient?, u: number, reach: number)
	if gradient ~= nil then
		local offset = Vector2.new(lerp(-reach, reach, clamp01(u)), 0)
		if gradient.Offset ~= offset then
			gradient.Offset = offset
		end
	end
end

local function renderPlace(self: Top3Screen, place: Place, l: number, reduced: boolean, k: number, origin: Vector2, size: Vector2, foot: Vector2?)
	local rank = place.Rank
	local p = l - Top3Screen.plateAt(rank)
	if p <= 0 then
		hidePlace(place)
		place.Anchor = nil
		return
	end
	place.Hidden = false
	layoutPlace(place, k)
	local top3 = MatchEndConfig.Top3
	-- F11 out: the whole plate dries away at ExitAt (about the Goo's centre)
	local dry = InkSplat.dry(at(l - top3.ExitAt, DRY_TS), reduced)
	local fade = dry.Alpha
	local s = dry.Scale
	setScale(place.BodyPose, s)
	local pivot = place.PlateCentre - GROUP / 2
	setPosition(place.Body, UDim2.fromScale(0.5 + pivot.X * (1 - s) / GROUP.X, 0.5 + pivot.Y * (1 - s) / GROUP.Y))
	-- placement (D6, M6): the anchor on the feet, else the rest spot; inside the Screen
	local anchor = foot or restAnchorPx(self, rank, origin, size, k)
	local half = GROUP * k / 2
	local centre = anchor + (GROUP / 2 - anchorIn(place)) * k
	if size.X >= half.X * 2 then
		centre = Vector2.new(math.clamp(centre.X, origin.X + half.X, origin.X + size.X - half.X), centre.Y)
	end
	if size.Y >= half.Y * 2 then
		centre = Vector2.new(centre.X, math.clamp(centre.Y, origin.Y + half.Y, origin.Y + size.Y - half.Y))
	end
	place.Anchor = centre - (GROUP / 2 - anchorIn(place)) * k
	setPosition(place.Frame, UDim2.fromScale((centre.X - origin.X) / size.X, (centre.Y - origin.Y) / size.Y))
	-- F1 the goo splats on; F9 then breathes (squash, each plate out of phase)
	local goo = InkSplat.land(at(p, SPLAT_TS), InkSplat.Presets.Splat, 1, nil, reduced)
	local idle = math.max(0, p - B.IdleAt)
	local bx, by = 1, 1
	if idle > 0 and not reduced then
		local w = math.sin(idle * math.pi * 2 * 0.8 + rank * 1.3) * 0.011 * smooth(idle / 0.6)
		bx, by = 1 + w, 1 - w
	end
	local base = place.PlateSize
	setSize(place.Plate, UDim2.fromScale(base.X.Scale * goo.Scale * bx, base.Y.Scale * goo.Scale * by))
	setRotation(place.Plate, goo.Rotation)
	local plateAlpha = goo.Alpha * fade
	setAlpha(place.GooGroup, plateAlpha)
	-- F2 the droplets fly out from under the plate to their spots, then bob
	for _, drop in place.Drops do
		local u = clamp01((p - B.DropAt - drop.Stagger) / B.DropTime)
		local image = drop.Image
		if u <= 0 then
			image.Visible = false
			continue
		end
		local kk = if reduced then 1 else outCubic(u)
		local scale = if reduced or u >= 1 then 1 elseif u < 0.7 then lerp(0.3, 1.25, u / 0.7) else lerp(1.25, 1, (u - 0.7) / 0.3)
		local mid = place.PlateDesign / 2
		local dx = (mid.X - drop.Centre.X) * (1 - kk)
		local dy = (mid.Y - drop.Centre.Y) * (1 - kk)
		if idle > 0 and not reduced then
			dy += math.sin(idle * 2.1 + drop.Centre.X) * 1.2
		end
		local design = place.PlateDesign
		setPosition(image, UDim2.fromScale(drop.Position.X.Scale + dx / design.X, drop.Position.Y.Scale + dy / design.Y))
		setSize(image, UDim2.fromScale(drop.Size.X.Scale * scale, drop.Size.Y.Scale * scale))
		image.Visible = true
		local transparency = 1 - (if reduced then u else 1) * plateAlpha
		if math.abs(image.ImageTransparency - transparency) > 1e-4 then
			image.ImageTransparency = transparency
		end
	end
	-- F10 a gloss glint across the plate every GlintEvery s once settled
	local glint = place.Glint
	if glint ~= nil then
		local g = if idle > B.GlintAfter and not reduced then math.fmod(idle - B.GlintAfter, B.GlintEvery) / B.GlintTime else 9
		local on = g < 1
		setVisible(glint, on)
		setAlpha(place.GlintGroup, if on then plateAlpha else 0)
		if on then
			sweep(place.GlintGradient, g, 1.28)
		end
	end
	-- F8 the 1st's gold glow (off on low quality)
	local glow = place.Glow
	if glow ~= nil then
		local on = rank == 1 and top3.FirstGlow == true and not self._low and idle > 0
		local alpha = if on then (0.55 + 0.25 * math.sin(idle * 2.4)) * smooth(idle / 0.5) * fade else 0
		setVisible(glow, alpha > 0)
		setAlpha(place.GlowGroup, alpha)
	end
	-- F3 the place word stamps in, then a metal shine sweeps across it
	local word = InkSplat.land(at(p - B.WordAt, STAMP_TS), InkSplat.Presets.Stamp, 1, nil, reduced)
	setScale(place.Word.Pose, word.Scale)
	setAlpha(place.Word.Group, word.Alpha * fade)
	local shine = (p - B.WordShineAt) / B.WordShine
	local shineOn = shine > 0 and shine < 1 and not reduced
	setVisible(place.Word.Shine, shineOn)
	setAlpha(place.Word.ShineGroup, if shineOn then fade else 0)
	if shineOn then
		sweep(place.Word.ShineGradient, shine, 1.2)
	end
	-- F4 the name slides in from the right (2026-10-21, after the live playtest: from the left it passed under the
	-- place word) and never comes closer than TITLE_GAP to the word, however big the word's stamp still is
	local nameU = outCubic((p - B.NameAt) / B.NameSlide)
	local slide = if reduced then 0 else lerp(B.NameFrom, 0, nameU)
	local wordRight = place.WordWidth / 2 * (1 + math.max(word.Scale, 1))
	local nameLeft = math.max(place.WordWidth + TITLE_GAP + slide, wordRight + TITLE_GAP)
	local row = Vector2.new(math.max(place.TitleWidth, 1), math.max(place.Word.Height, place.Name.Height))
	setPosition(place.Name.Frame, UDim2.fromScale((nameLeft + place.NameWidth / 2) / row.X, 0.5))
	setAlpha(place.Name.Group, clamp01((p - B.NameAt) / B.NameFade) * fade)
	-- F5 "N Splatters" drops in, counts from 0, punches when done
	local alpha1, y1 = lineIn(p, B.SplattersAt, reduced)
	setPosition(place.Splatters.Frame, UDim2.fromScale(LINE_X / GROUP.X, (place.SplattersY + y1) / GROUP.Y))
	setAlpha(place.Splatters.Group, alpha1 * fade)
	setUnitText(place.Splatters, Top3Screen.splattersText(Top3Screen.countAt(0, place.Kills, (p - B.SplattersAt) / B.SplattersCount)))
	setScale(place.Splatters.Pose, InkSplat.punch(at(p - B.SplattersPunch, PUNCH_TS), 1.12, reduced))
	-- F6 "N Lifetime" counts from Lifetime - LifetimeAdd under a gold "+N" (folded away for a bot)
	local life = place.Life
	local plusShown = false
	if life ~= nil then
		local alpha2, y2 = lineIn(p, B.LifetimeAt, reduced)
		setPosition(place.Lifetime.Frame, UDim2.fromScale(LINE_X / GROUP.X, (place.LifetimeY + y2) / GROUP.Y))
		setAlpha(place.Lifetime.Group, alpha2 * fade)
		local from = life - place.LifeAdd
		setUnitText(place.Lifetime, Top3Screen.lifetimeText(Top3Screen.countAt(from, life, (p - B.LifetimeCountAt) / B.LifetimeCount)))
		setScale(place.Lifetime.Pose, InkSplat.punch(at(p - B.LifetimePunch, PUNCH_TS), 1.1, reduced))
		local pu = (p - B.PlusAt) / B.PlusTime
		if place.LifeAdd > 0 and pu > 0 and pu < 1 and not reduced then
			plusShown = true
			local alpha = if pu < 0.15 then pu / 0.15 else 1 - math.max(0, (pu - 0.6) / 0.4)
			local y = place.LifetimeY - 3.5 - B.PlusRise * outCubic(pu)
			layoutBox(place.Plus.Frame, place.LifeRight + PLUS_GAP + place.PlusWidth / 2, y, math.max(place.PlusWidth, 1), place.Plus.Height, GROUP)
			setAlpha(place.Plus.Group, alpha * fade)
			setScale(place.Plus.Pose, InkSplat.punch(at(pu, PLUS_TS), 1.25, reduced))
		end
	end
	setVisible(place.Plus.Frame, plusShown)
	if not plusShown then
		setAlpha(place.Plus.Group, 0)
	end
	-- F7 "Using" drops in; the gun stamps in its tier colour; R2 / R3 the tier's shine, glow and sparkles
	local alpha3, y3 = lineIn(p, B.UsingAt, reduced)
	setPosition(place.Using, UDim2.fromScale(LINE_X / GROUP.X, (place.UsingY_ + y3) / GROUP.Y))
	setAlpha(place.Label.Group, alpha3 * fade)
	local gun = InkSplat.land(at(p - B.WeaponAt, STAMP_TS), InkSplat.Presets.Stamp, 1, nil, reduced)
	setScale(place.Weapon.Pose, gun.Scale)
	setAlpha(place.Weapon.Group, alpha3 * gun.Alpha * fade)
	local look = place.Look
	local a = p - B.TierShineAt
	local pass = 9
	if look.Shine and not reduced and a >= 0 then
		if a < B.TierShine then
			pass = a / B.TierShine
		elseif look.Sparkle then
			local again = math.fmod(a - B.TierShine, B.TierEvery)
			if again < B.TierShine then
				pass = again / B.TierShine
			end
		end
	end
	local weaponShine = pass <= 1
	setVisible(place.Weapon.Shine, weaponShine)
	setAlpha(place.Weapon.ShineGroup, if weaponShine then alpha3 * gun.Alpha * fade else 0)
	if weaponShine then
		sweep(place.Weapon.ShineGradient, pass, 1.2)
	end
	local glowOn = look.Glow ~= nil and p > B.TierGlowAt
	setVisible(place.Weapon.Glow, glowOn)
	setAlpha(place.Weapon.GlowGroup, if glowOn then alpha3 * gun.Alpha * fade else 0)
	local glowStroke = place.Weapon.GlowStroke
	if glowOn and glowStroke ~= nil then
		local thickness = (if reduced then 4 else 4 + 2 * math.sin(p * 3)) * k
		if math.abs(glowStroke.Thickness - thickness) > 1e-3 then
			glowStroke.Thickness = thickness
		end
	end
	-- sparkles round the gun's name (Epic / Legendary; none on low quality)
	local sparkleOn = look.Sparkle and not self._low and not reduced
	local nx = LINE_X - (place.LabelWidth + place.WeaponWidth) / 2 * place.UsingScale + place.LabelWidth * place.UsingScale
	local nw = place.WeaponWidth * place.UsingScale
	local lineTop = place.UsingY_ - 15
	for index, spark in place.Sparks do
		local i = index - 1
		local image = spark.Image
		local period = 1.6 + i * 0.37
		local age = p - B.SparkAt - i * 0.21
		if not sparkleOn or age < 0 then
			setAlpha(spark.Group, 0)
			image.Visible = false
			continue
		end
		local phase = math.fmod(age, period) / period
		local kk = math.sin(phase * math.pi)
		local x = nx + math.fmod(i * 0.23 + 0.08, 1) * nw + 16
		local y = lineTop + (if i % 2 == 1 then -6 else 22) + (if i == 2 then 8 else 0)
		local grow = 0.4 + 0.75 * kk
		setPosition(image, UDim2.fromScale(x / GROUP.X, y / GROUP.Y))
		setSize(image, UDim2.fromScale(spark.Size.X.Scale * grow, spark.Size.Y.Scale * grow))
		setRotation(image, phase * 90)
		image.Visible = true
		setAlpha(spark.Group, (if phase < 0.5 then kk else kk * 0.9) * fade)
	end
end

function Top3Screen.Render(self: Top3Screen, l: number, reduced: boolean, xp: XpInfo?, feet: { Vector2? }?)
	if self._destroyed then
		return
	end
	local time = if type(l) == "number" and l == l then l else -1
	local still = reduced == true
	self._l = time
	self._reduced = still
	local origin, size, k, phone = frameOf(self)
	self._k = k
	if phone ~= self._phone then
		self._phone = phone
	end
	-- the place groups at the plates' px size (by the screen's height, the Phone minimum below PhoneHeight)
	for _, place in self._places do
		local base = place.SizeBase
		local m = if phone then Top3Screen.PhoneScale else 1
		setSize(place.Frame, UDim2.new(base.X.Scale * m, base.X.Offset * m, base.Y.Scale * m, base.Y.Offset * m))
	end
	for rank, place in self._places do
		if rank > self._count or place.Entry == nil then
			continue
		end
		local foot = if feet ~= nil then feet[rank] else nil
		renderPlace(self, place, time, still, k, origin, size, if typeof(foot) == "Vector2" then foot else nil)
	end
	local top3 = MatchEndConfig.Top3
	local fadeIn = if time < top3.ButtonsAt then 0 else clamp01((time - top3.ButtonsAt) / ResultsTimeline.Beats.XpFade)
	-- the XP strip (as V1): counts from 0 over XpCount; LEVEL UP! at its end
	local strip = self._xp
	if strip ~= nil then
		local countU = if time < top3.ButtonsAt then 0 else clamp01((time - top3.ButtonsAt) / ResultsTimeline.Beats.XpCount)
		local text = if xp ~= nil then Top3Screen.xpText(xp, countU) else ""
		local leveled = xp ~= nil and xp.LeveledUp == true
		local shown = xp ~= nil and (text ~= "" or leveled)
		setVisible(strip, shown)
		setAlpha(self._xpGroup, if shown then fadeIn else 0)
		Ui.setText(strip, text)
		local levelAt = Top3Screen.levelAt()
		local levelU = if time < levelAt then 0 else clamp01((time - levelAt) / LEVEL_POP)
		if shown and leveled then
			local fadeU = if time < levelAt then 0 else clamp01((time - levelAt) / (if still then LEVEL_POP else LEVEL_FADE))
			setAlpha(self._levelGroup, fadeU)
			setSized(self._levelSized, if still or time < levelAt then 1 else ResultsTimeline.popCurve(levelU, LEVEL_FROM, LEVEL_PEAK))
		else
			setAlpha(self._levelGroup, 0)
			setSized(self._levelSized, 1)
		end
	end
	-- LOBBY: never clickable while hidden
	local lobby = self._lobby
	if lobby ~= nil then
		setAlpha(self._lobbyGroup, fadeIn)
		local visible = fadeIn > 0
		if lobby.Visible ~= visible then
			lobby.Visible = visible
		end
		if not visible and GuiService.SelectedObject == lobby then
			GuiService.SelectedObject = nil
		end
	end
	-- the version line (D17: static), from the reveal; its words once a second of l
	local version = self._version
	if version ~= nil then
		setAlpha(self._versionGroup, if time >= 0 then 1 else 0)
		local second = math.floor(math.max(0, time) / VERSION_EVERY)
		if self._versionAt ~= second then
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
	end
	for _, fit in self._fits do
		applyFit(fit)
	end
end

-- When the XP count ends and "LEVEL UP!" appears (l).
function Top3Screen.levelAt(): number
	return MatchEndConfig.Top3.ButtonsAt + ResultsTimeline.Beats.XpCount
end

-- (V1) "+120 XP  +40 COINS" at count progress u ("" with nothing to show).
function Top3Screen.xpText(xp: XpInfo, u: number): string
	local parts: { string } = {}
	local gained = xp.Xp
	if type(gained) == "number" and gained == gained then
		table.insert(parts, "+" .. Format.thousands(math.floor(math.max(0, gained) * outCubic(u) + 0.5)) .. " XP")
	end
	local coins = xp.Coins
	if type(coins) == "number" and coins == coins and coins > 0 then
		table.insert(parts, "+" .. Format.thousands(math.floor(coins * outCubic(u) + 0.5)) .. " COINS")
	end
	return table.concat(parts, "  ")
end

function Top3Screen.Inspect(self: Top3Screen): { [string]: any }
	local places = {}
	for rank, place in self._places do
		local drops = 0
		for _, drop in place.Drops do
			if drop.Image.Visible and drop.Image.ImageTransparency < 1 then
				drops += 1
			end
		end
		local sparks = 0
		for _, spark in place.Sparks do
			if spark.Image.Visible and spark.Group.Alpha > 0 then
				sparks += 1
			end
		end
		local anchor = place.Anchor
		places[rank] = {
			Shown = place.Frame.Visible,
			Alpha = place.GooGroup.Alpha,
			PlateScale = place.Plate.Size.Y.Scale / math.max(place.PlateSize.Y.Scale, 1e-6),
			Rotation = place.Plate.Rotation,
			Exit = place.BodyPose.Scale,
			Place = place.Word.Text,
			WordAlpha = place.Word.Group.Alpha,
			WordScale = if place.Word.Pose ~= nil then (place.Word.Pose :: UIScale).Scale else 1,
			WordShine = if place.Word.Shine ~= nil then (place.Word.Shine :: TextLabel).Visible else false,
			Name = place.Name.Text,
			NameAlpha = place.Name.Group.Alpha,
			TitleScale = place.TitleScale,
			TitleWidth = place.TitleWidth,
			Splatters = place.Splatters.Text,
			SplattersAlpha = place.Splatters.Group.Alpha,
			Lifetime = if place.Life ~= nil then place.Lifetime.Text else nil,
			LifetimeShown = place.Lifetime.Frame.Visible,
			LifetimeAlpha = place.Lifetime.Group.Alpha,
			Plus = if place.Plus.Frame.Visible then place.Plus.Text else nil,
			PlusAlpha = place.Plus.Group.Alpha,
			Using = place.Label.Text .. place.Weapon.Text,
			Weapon = place.Weapon.Text,
			WeaponAlpha = place.Weapon.Group.Alpha,
			Tier = place.Tier,
			WeaponShine = if place.Weapon.Shine ~= nil then (place.Weapon.Shine :: TextLabel).Visible else false,
			WeaponGlow = if place.Weapon.Glow ~= nil then (place.Weapon.Glow :: TextLabel).Visible else false,
			UsingY = place.UsingY_,
			Drops = drops,
			Glint = if place.Glint ~= nil then (place.Glint :: ImageLabel).Visible else false,
			Glow = if place.Glow ~= nil then (place.Glow :: ImageLabel).Visible else false,
			GlowAlpha = place.GlowGroup.Alpha,
			Sparkles = sparks,
			Anchor = if anchor ~= nil then { X = anchor.X, Y = anchor.Y } else nil,
		}
	end
	local strip = self._xp
	local lobby = self._lobby
	return {
		Design = Top3Screen.Design,
		Built = #self._places == 3,
		Count = self._count,
		L = self._l,
		Reduced = self._reduced,
		LowQuality = self._low,
		Phone = self._phone,
		Factor = self._k,
		Places = places,
		Xp = if strip ~= nil and (strip :: GuiObject).Visible then Ui.getText(strip) else nil,
		XpAlpha = self._xpGroup.Alpha,
		LevelUp = self._levelGroup.Alpha,
		LevelScale = if self._levelSized ~= nil then (self._levelSized :: Sized).Scale else nil,
		Lobby = if lobby ~= nil then (lobby :: GuiButton).Visible else nil,
		LobbyAlpha = self._lobbyGroup.Alpha,
		Version = if self._version ~= nil then (self._version :: TextLabel).Text else nil,
		VersionAlpha = self._versionGroup.Alpha,
	}
end

-- The authored look back (positions, sizes, transparencies), LOBBY disconnected.
function Top3Screen.Destroy(self: Top3Screen)
	if self._destroyed then
		return
	end
	self._destroyed = true
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	for _, place in self._places do
		for _, group in { place.GooGroup, place.GlintGroup, place.GlowGroup } do
			setAlpha(group, 1, true)
		end
		for _, unit in { place.Word, place.Name, place.Splatters, place.Lifetime, place.Label, place.Weapon, place.Plus } do
			setAlpha(unit.Group, 1, true)
			setAlpha(unit.ShineGroup, 1, true)
			setAlpha(unit.GlowGroup, 1, true)
			setScale(unit.Pose, 1)
		end
		for _, spark in place.Sparks do
			setAlpha(spark.Group, 1, true)
		end
		for _, drop in place.Drops do
			drop.Image.ImageTransparency = 0
		end
		setScale(place.BodyPose, 1)
		setScale(place.TitleFit, 1)
		setScale(place.UsingFit, 1)
	end
	for _, item in self._authored do
		local object = item.Object
		if object.Parent ~= nil then
			object.Position = item.Position
			object.Size = item.Size
			object.Rotation = item.Rotation
			object.Visible = item.Visible
		end
	end
	setAlpha(self._xpGroup, 1, true)
	setAlpha(self._levelGroup, 1, true)
	setSized(self._levelSized, 1)
	setAlpha(self._lobbyGroup, 1, true)
	setAlpha(self._versionGroup, 1, true)
end

return Top3Screen
