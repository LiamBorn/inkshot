--!strict
--[[
	GameplayHUDNew.Final.Announce (2026-10-21, FinalGameplayHUD build, announce piece; reference/final_gameplay_hud/PLAN.md §7
	N1-N9, "Colours (you, 10-21)", D9 D10 D12 D13 D14 D23 D27 D30; build/CONTRACT.md; record build/announce/CHANGES.md):
	the Final HUD's announcements, ported from the plan's preview (preview/src/final.js: annPush, startAnn, stepAnn,
	renderAnn, abPush, renderCountdown), the motion of final_streaks.mp4 and final_abilities.mp4.

	Lane A, the event line, on the user's Figma Announcement plate (1213:823), grown for reading (2026-10-22: x1.25 wide
	and x1.1 tall about the Figma centre x 966.5, 856 x 109): the coin line's orange goo plate stretched as drawn, its top
	on the top 10's bottom edge (y 253), with one line in capitals on its bar: FredokaOne at 30.5 px (the Figma 24.4
	x1.25), white, a 2.5 px #0A0A12 outline and a hard shadow 1.9 px down. A longer line shrinks to 24.4 px, then the
	plate stretches from its middle. Coloured words (D30): a player's name in their ink, a team word in that team's
	ink, YOUR FLAG in yours, the streak number and 1ST in gold #FFDE36; the rest white.
	  "<NAME> IS ON A <N> SPLAT STREAK"  every player, every 5 splats in a row (D9; yours too, D10): the record's Streak
	                                     (the Store's Streak field), else MatchHud's KillFeats (options.feats)
	  "<NAME> TOOK 1ST!"                 a splat that puts someone first in the top 10's order (kills, deaths, assists,
	                                     name); at most one every 6 s, none in the match's first 20 s (D12)
	  the CTF flag lines                 today's call-out texts in capitals: "PINK TOOK YOUR FLAG!" ... (N9)
	Lane B, the ability banner (N8, D13 / D14): "<Ability> ready!" when the special or the grenade comes off its lock
	(spawn locks too): the icon in a dark circle ringed in its rarity's ink, the name in its rarity's gradient, the key
	cap, on the coin line's goo plate at x0.8 with its middle on (960, 452). It replaces the SpecialPrompt pill
	(HudCallouts shows no pill on a Design = "Final" template).

	Motion (PLAN §2, the calmed wiggle giggle): each plate moves as ONE unit with its words (and the banner's icon and key
	cap): a gentle pop (x0.7 -> 1.04 -> 1, no turn) and a small wiggle as it lands (x1.02 / x0.96, 1.6 deg, about 0.6 s);
	its five droplets nudge out from under it; the words fade in; it holds 2.2 s (flags 2.4 s, banners 1.7 s), then dries
	away (shrinks 15 % and fades). The banner's icon and key cap pop (x0.85 -> 1.05 -> 1). GooFx = false (D26): no
	droplets and no wiggle.

	Queue (lane A): one line at a time; flags 4 > your streak 3 > other streaks 2 = a new 1st 2. A waiting line at least
	as important as the one showing cuts it once that has shown 0.8 s; 3 wait at most, each dropped after 5 s behind
	other plate lines (12 s in all). Lines start only while the HUD shows (not under the big map). Lane B: a newer
	banner cuts the one showing short and starts once that has dried away.

	The spot (D23): lane A shares today's Callout / KillBanner spot and the countdown ring, one at a time, through
	attributes on the Screen frame (HudCallouts writes its side on a Final template):
	  SpotCallout / SpotBanner / SpotCountdown   (HudCallouts) a call-out shows, a kill-banner line shows, the last-10-s
	                                             countdown runs
	  SpotPlate / SpotPlateFlag                  (here) a lane-A line is up until it has dried away; it is a flag line
	A line waits while a call-out shows; a kill-banner line or the countdown holds every line but a flag line; a call-out
	or the countdown cuts the line showing (a flag line excepted; one cut by a call-out within 0.8 s shows again after).
	HudCallouts keeps its banner lines off a plate and the ring waits while a plate is up.

	Tree (CONTRACT.md "Template tree"): the Final template's own parts (baked by Announce.bake), else built here at runtime
	(Archivable = false, attribute AnnounceRuntime) when the template has none:
	  Screen.Announce   LaneA > Unit (PlateScale) > Stretch > Plate > Body, Drop1-Drop5;  Unit > LineShadow, Line (RichText)
	                    LaneB > Unit (PlateScale) > Plate > Body, Drop1-Drop5;  Unit > Icon (PopScale; Ring, Disc, Image),
	                    Shadow, NameEdge, AbilityName (tier UIGradient; never "Name": a child named after a property
	                    hides behind it), Rest, Key (PopScale; Cap, Drop, Label)
	The goo pictures are Announce.Art (the import's build/import/assets.json "art": GooPlate, GooDrop1-5).
	Screen fades (UiScreens.Transitions records every part's look when the HUD's show / hide starts, drives it toward
	invisible and writes the recorded look back when it ends): the parts' authored looks are captured once, at rest (at
	bind, or the first Step with no transition running; lines wait until then), and a shown lane writes its looks every
	frame, never from a cache, following the screen's own visibility while a transition runs. So neither a capture taken
	mid-fade nor a write-back can leave the plate invisible (the top-10 cards' bug, 2026-10-21).

		Announce.new({ screen, store, gui, feats? }) -> Announce
		Announce.bake(screen) -> Frame               the tree as a template's own, editable parts (the Final draft)
		:OnEvent(name, payload, now)                 "Notify" CTF flag banners (Kind "Banner", Data.Id "Flag...")
		:AbilityReady(key, abilityId, tier?, now)    the X / G slot came off its lock
		:Step(frame, info)                           frame { Now, Device? }, info { Visible?, MapOpen? }
		:Reset()   :Inspect()   :Destroy()
	Pure helpers (specs): Announce.streakLine, firstLine, flagLine, fitLine, bannerLayout, abilityName, leaderOf.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local function optional(node: Instance?): any
	if node == nil or not node:IsA("ModuleScript") then
		return nil
	end
	local ok, value = pcall(require, node)
	return if ok then value else nil
end

local MatchHudFolder = script:FindFirstAncestor("MatchHud") :: Instance
local Goo = require(script.Parent:FindFirstChild("Goo") :: ModuleScript)
local UIController = MatchHudFolder.Parent :: Instance
local Fade = require((UIController:FindFirstChild("UI") :: Instance):FindFirstChild("Fade") :: ModuleScript)
local KeyHints: any = optional(MatchHudFolder:FindFirstChild("KeyHints"))
local WeaponIcon: any = optional(MatchHudFolder:FindFirstChild("WeaponIcon"))
local Models = MatchHudFolder:FindFirstChild("Models")
local KillBarModel: any = optional(if Models ~= nil then Models:FindFirstChild("KillBarModel") else nil)
local Catalog: any = optional(UIController:FindFirstChild("Catalog"))
local UiScreensFolder = (UIController.Parent :: Instance):FindFirstChild("UiScreens")
local Transitions: any = optional(if UiScreensFolder ~= nil then UiScreensFolder:FindFirstChild("Transitions") else nil)
local ItemRarity: any = (function(): any
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local config = if shared ~= nil then shared:FindFirstChild("Config") else nil
	return optional(if config ~= nil then config:FindFirstChild("ItemRarity") else nil)
end)()

local Announce = {}
Announce.__index = Announce

-- timing (PLAN §7 N1-N3, N8 and the queue rules; the preview's startAnn / stepAnn / abPush)
Announce.Hold = 2.2 -- (N2) s a line holds
Announce.FlagHold = 2.4
Announce.BannerHold = 1.7 -- (N8)
Announce.MinShow = 0.8 -- a waiting line at least as important cuts the one showing once that has shown this long
Announce.QueueMax = 3
Announce.QueueLife = 5 -- s a waiting line may spend behind other lines on the plate before it is dropped
-- (lead, 2026-10-21: a 5-splat streak line was lost behind a run of kill-banner lines) time behind a call-out, a
-- kill-banner line, the countdown or a hidden HUD doesn't count toward QueueLife; a line waits WaitMax s at most in all
Announce.WaitMax = 12
Announce.LaneFree = 0.42 -- s after a line starts drying (0.256 s) the lane takes the next one
Announce.BannerFree = 0.35
Announce.StreakStep = 5 -- (N4) every 5 splats in a row
Announce.FirstGap = 6 -- (D12) s between two "took 1st" lines
Announce.FirstQuiet = 20 -- (D12) none in a match's first 20 s
Announce.Priority = table.freeze({ Flag = 4, Mine = 3, Streak = 2, First = 2 })
-- (N9) today's call-out texts (GameplayHUDNew.FlagRest), shown in capitals after the team word
Announce.FlagRest = {
	FlagTaken = { Mine = "Took Your Flag!", Other = "Took The Flag!" },
	FlagCaptured = "Captured The Flag!",
	FlagDropped = "Dropped The Flag!",
	FlagReturned = "Flag Returned!",
}
-- The goo plate's pictures (build/import/assets.json "art": GooPlate = the coin line's plate alone, Group 516 without
-- its droplets, coin or text; GooDrop1-5), drawn at 2.5 px per design px: Size = each picture's size in design px, its
-- top-left 1 px up and left of its Figma layer's. An empty Image = a native orange stand-in. The plate stretches as a
-- whole, as the approved videos show (the Figma Announcement is the coin plate stretched x1.935 / x1.112, splashy ends
-- included), not as a 9-slice.
Announce.Art = {
	Body = { Image = "rbxassetid://74374829457671", Size = { 348.8, 83.2 } },
	Drops = {
		{ Image = "rbxassetid://82861791667539", Size = { 22, 19.2 } },
		{ Image = "rbxassetid://99192177124592", Size = { 16.8, 11.2 } },
		{ Image = "rbxassetid://78665537462969", Size = { 15.2, 12 } },
		{ Image = "rbxassetid://106375472555456", Size = { 15.2, 11.2 } },
		{ Image = "rbxassetid://84958567114631", Size = { 16.8, 12.8 } },
	},
}

local WHITE = Color3.new(1, 1, 1)
local OUTLINE = Color3.fromRGB(10, 10, 18) -- #0A0A12
local DISC = Color3.fromRGB(8, 8, 11) -- #08080B (the icon's dark circle)
local KEY_INK = Color3.fromRGB(28, 23, 51) -- #1C1733
local KEY_DROP = Color3.fromRGB(93, 86, 126) -- #5D567E
local KEY_LOW = Color3.fromRGB(222, 218, 240) -- #DEDAF0
local GOO_LIGHT, GOO_DEEP = Color3.fromRGB(255, 196, 58), Color3.fromRGB(255, 120, 18) -- the stand-in's orange
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json")
local FIGMA_TEXT = 1.155 -- Roblox FredokaOne TextSize per Figma Fredoka Bold px (measured 2026-10-02)
local RUNTIME = "AnnounceRuntime" -- every instance built here carries it

-- design px (1920 x 1080)
local DESIGN = Vector2.new(1920, 1080)
-- the coin line's goo plate (Group 516): its 354 x 89 box, its middle, its layers { x, y, w, h }: the plate and five droplets
local GOO = Vector2.new(354, 89)
local GOO_MID = Vector2.new(177, 49)
local GOO_PLATE = { 0, 9, 346.59, 80.1 }
local GOO_DROPS = { { 45, 0, 20, 16.81 }, { 101, 15, 14.07, 8.9 }, { 128, 66, 12.59, 9.89 }, { 255, 22, 12.59, 8.9 }, { 340, 42, 14.07, 10.88 } }
local ART_OFFSET = -1 -- design px: each picture's top-left sits 1 px up and left of its layer's
-- lane A: the Figma Announcement over the frame (x 624, 685 x 99), its top at y 253.25 (the preview's tPt("roster", 960,
-- 285): the top 10 at x0.85); the plate pops and stretches about A_PIVOT; the line sits on the bar, centred on A_TEXT.
-- (user, 2026-10-22: "Make Notification bar/Announcement more clearer to read, so increase the width and make the wording
-- a little bit bigger") the plate x1.25 wide and x1.1 tall about its centre x (966.5) with its top kept; the words x1.25
-- (Figma 30.5 px, 24.4 at the least), their outline and hard drop with them. A_GROW = (1, 1) is the Figma size.
local A_GROW = Vector2.new(1.25, 1.1)
local A_BOX = { X = 624 + 685 * (1 - A_GROW.X) / 2, Y = 253.25, W = 685 * A_GROW.X, H = 99 * A_GROW.Y }
local A_PIVOT = Vector2.new(335.35 * A_GROW.X, 54.45 * A_GROW.Y)
local A_Q = Vector2.new(A_PIVOT.X / A_BOX.W, A_PIVOT.Y / A_BOX.H) -- the same, as a share of the box
local A_TEXT = Vector2.new(360.5 * A_GROW.X, 51 * A_GROW.Y)
local A_BAR, A_PAD = 573.2 * A_GROW.X, 20 -- the bar's width and the room kept at each end
local A_SIZE, A_MIN = 30.5, 24.4 -- Figma px (24.4 / 19.5 at the Figma size)
local A_OUTLINE, A_DROP = 2.5, 1.9 -- px: the words' outline and their hard shadow's drop (90 %)
local SHADOW_DROP = 1.5 -- px the banner's hard shadow sits under its words
-- lane B: the coin line's plate at x0.8 with its middle on (960, 452), 20 px under the old SpecialPrompt pill
local B_SCALE = 0.8
local B_AT = Vector2.new(960, 452)
local B_BAR = 296 -- the plate's bar
local B_ROW = 182 -- the row's centre in the box (5 px right of the plate's middle)
local B_ICON, B_GAP, B_KEY, B_KEY_GAP, B_SPARE = 45, 10, 34, 12, 36
local B_SIZE = 26 -- Figma px (the coin line's outlined words)
local B_KEY_SIZE = 22
local B_TEXT_Y = 48 -- the words' and key cap's middle in the box
local B_Q = Vector2.new(GOO_MID.X / GOO.X, GOO_MID.Y / GOO.Y) -- the plate's middle, as a share of its box
local TIERS: { [string]: boolean } = { Common = true, Uncommon = true, Rare = true, Epic = true, Legendary = true }

export type Options = {
	screen: Instance?, -- the template's Screen frame
	store: any,
	gui: ScreenGui?,
	feats: any?, -- MatchHud's KillFeats (:Streak(id)), the streak source until the Store has Streak
}

export type FrameInfo = { Now: number, Device: string?, [string]: any }
export type StepInfo = { Visible: boolean?, MapOpen: boolean?, [string]: any }

type Line = {
	Kind: string, -- "Flag" | "Streak" | "First"
	Priority: number,
	Plain: string, -- in capitals
	Rich: string, -- the same with <font color> spans
	Hold: number,
	QueuedAt: number,
	Aged: number, -- s waited while another line held the plate (toward QueueLife)
	At: number, -- shown from (math.huge while waiting)
	ExitAt: number, -- dries from here
	Size: number, -- TextSize, design px
	Width: number, -- the words' width at Size, design px
	Stretch: number, -- the plate's stretch (1 = as drawn)
}

export type BannerLayout = {
	Size: number, -- TextSize, design px (in the 354 x 89 box)
	NameWidth: number,
	RestWidth: number,
	RowWidth: number, -- icon + gap + words (+ gap + key cap)
	Left: number, -- the row's left edge in the box
	Stretch: number,
}

type Banner = {
	Key: string, -- "X" | "G"
	Ability: string,
	Tier: string,
	Name: string,
	Rest: string,
	KeyText: string, -- "" on touch: no key cap
	At: number,
	ExitAt: number,
	Layout: BannerLayout,
}

type Drop = { Part: GuiObject, Position: UDim2, Size: UDim2, Centre: Vector2 }

type LaneA = {
	Lane: GuiObject,
	Unit: GuiObject,
	Scale: UIScale,
	Stretch: GuiObject,
	Body: GuiObject,
	Drops: { Drop },
	Line: TextLabel,
	Shadow: TextLabel?,
	Shown: Line?,
}

type LaneB = {
	Lane: GuiObject,
	Unit: GuiObject,
	Scale: UIScale,
	Plate: GuiObject,
	Body: GuiObject,
	Drops: { Drop },
	Icon: GuiObject,
	IconScale: UIScale,
	Ring: GuiObject?,
	Image: ImageLabel?,
	Shadow: TextLabel?,
	NameEdge: TextLabel?,
	Name: TextLabel,
	Gradient: UIGradient,
	Rest: TextLabel,
	Key: GuiObject,
	KeyScale: UIScale,
	KeyLabel: TextLabel?,
	Shown: Banner?,
	Model: string?, -- the ability whose 3-D model the icon shows (WeaponIcon)
}

type Fields = {
	_screen: Instance,
	_gui: ScreenGui?,
	_store: any,
	_feats: any?,
	_root: GuiObject,
	_built: boolean,
	_a: LaneA,
	_b: LaneB,
	_line: Line?,
	_queue: { Line },
	_banner: Banner?,
	_bannerQueue: { Banner },
	_layer: Instance?, -- the HUD's ScreenGui (its transitions)
	_ready: boolean, -- the faded parts' authored looks are captured (at rest)
	_screenAlpha: number, -- how much of the screen shows while its transition runs (1 at rest)
	_captured: { Instance },
	_now: number,
	_stepped: boolean, -- a Step has run (its clock is _now)
	_visible: boolean,
	_device: string,
	_goo: boolean,
	_matchId: string?,
	_matchSeen: number,
	_streaks: { [number]: number },
	_kills: { [number]: number },
	_leader: number?,
	_lastFirst: number,
	_source: string?, -- where the last streak came from: "Store" | "KillFeats"
}

export type Announce = typeof(setmetatable({} :: Fields, Announce))

------------------------------------------------------------------------------------------------
-- Pure
------------------------------------------------------------------------------------------------

local function u01(t: number, d: number): number
	return math.clamp(t / d, 0, 1)
end

-- The width of `text` in FredokaOne at TextSize `size`.
local function textWidth(text: string, size: number): number
	if text == "" then
		return 0
	end
	local ok, bounds = pcall(function(): Vector2
		return TextService:GetTextSize(text, 100, Enum.Font.FredokaOne, Vector2.new(100000, 1000))
	end)
	return (if ok then bounds.X else 62 * #text) * size / 100
end

type Word = { Text: string, Color: Color3? }

-- One line in capitals: its plain text and its RichText (each coloured word in a <font color> span).
local function compose(words: { Word }): (string, string)
	local plain, rich = {}, {}
	for _, word in words do
		local text = string.upper(word.Text)
		table.insert(plain, text)
		table.insert(rich, Goo.rich(text, word.Color))
	end
	return table.concat(plain), table.concat(rich)
end

-- "<NAME> IS ON A <N> SPLAT STREAK": the name in their ink, the number in gold (N4, D9 / D30).
function Announce.streakLine(name: string, ink: Color3, count: number): (string, string)
	return compose({
		{ Text = name, Color = ink },
		{ Text = " is on a " },
		{ Text = tostring(count), Color = Goo.Gold },
		{ Text = " Splat Streak" },
	})
end

-- "<NAME> TOOK 1ST!": the name in their ink, 1ST in gold (N7, D30).
function Announce.firstLine(name: string, ink: Color3): (string, string)
	return compose({ { Text = name, Color = ink }, { Text = " took " }, { Text = "1st", Color = Goo.Gold }, { Text = "!" } })
end

-- A CTF flag line (N9): the team word in that team's ink, then today's call-out text with YOUR FLAG in `myInk`. nil for
-- an id that isn't a flag event. `mine` = the flag is the viewer's team's (FlagTaken's "Your" / "The").
function Announce.flagLine(id: string?, teamWord: string, teamInk: Color3, myInk: Color3, mine: boolean): (string?, string?)
	local rest: any = if id ~= nil then Announce.FlagRest[id] else nil
	if rest == nil or teamWord == "" then
		return nil, nil
	end
	local text: string = if type(rest) == "table" then (if mine then rest.Mine else rest.Other) else rest
	local words: { Word } = { { Text = teamWord, Color = teamInk } }
	local tail = " " .. text
	local lower = string.lower(tail)
	local from = 1
	while true do
		local first, last = string.find(lower, "your flag", from, true)
		if first == nil or last == nil then
			break
		end
		if first > from then
			table.insert(words, { Text = string.sub(tail, from, first - 1) })
		end
		table.insert(words, { Text = string.sub(tail, first, last), Color = myInk })
		from = last + 1
	end
	if from <= #tail then
		table.insert(words, { Text = string.sub(tail, from) })
	end
	local plain, rich = compose(words)
	return plain, rich
end

-- The line's TextSize (design px), its width and the plate's stretch: A_SIZE (30.5 px); wider than the bar (less A_PAD,
-- 20 px, at each end) it shrinks to A_MIN (24.4 px), then the plate stretches from its middle.
function Announce.fitLine(plain: string): (number, number, number)
	local size = A_SIZE * FIGMA_TEXT
	local width = textWidth(plain, size)
	local room = A_BAR - 2 * A_PAD
	if width > room then
		size = math.max(A_MIN * FIGMA_TEXT, size * room / width)
		width = textWidth(plain, size)
	end
	-- (a line shrunk to just fit measures the bar's width give or take a rounding: no stretch)
	return size, width, if width > room + 1e-3 then (width + 2 * A_PAD) / A_BAR else 1
end

-- The banner's row in the plate's 354 x 89 box: icon, gap, "<Name> ready!", gap, key cap (none when `keyText` is "");
-- a row wider than the bar stretches the plate (the preview's renderAnn lane B).
function Announce.bannerLayout(name: string, rest: string, keyText: string): BannerLayout
	local size = B_SIZE * FIGMA_TEXT
	local nameWidth, restWidth = textWidth(name, size), textWidth(rest, size)
	local row = B_ICON + B_GAP + nameWidth + restWidth + (if keyText ~= "" then B_KEY_GAP + B_KEY else 0)
	return {
		Size = size,
		NameWidth = nameWidth,
		RestWidth = restWidth,
		RowWidth = row,
		Left = B_ROW - row / 2,
		Stretch = math.max(1, (row + B_SPARE) / B_BAR),
	}
end

local NAMES: { [string]: string } = {
	TidalSlam = "Tidal Slam",
	InkTempest = "Ink Tempest",
	InkGrenade = "Ink Grenade",
	InkRPG = "Ink RPG",
	RainCloud = "Rain Cloud",
}

-- An ability's name: the HUD's own words (GameplayHUDNew's), else the catalog's, else the id split at capitals.
function Announce.abilityName(id: string): string
	if NAMES[id] ~= nil then
		return NAMES[id]
	end
	if Catalog ~= nil and type(Catalog.weapon) == "function" then
		local ok, entry = pcall(Catalog.weapon, id)
		if ok and type(entry) == "table" and type(entry.Name) == "string" and entry.Name ~= "" then
			return entry.Name
		end
	end
	local spaced = string.gsub(id, "(%l)(%u)", "%1 %2")
	return spaced
end

-- the top 10's order (D6, KillBarModel.before): kills, then fewer deaths, more assists, the name, the id
local function before(a: any, b: any): boolean
	if KillBarModel ~= nil and type(KillBarModel.before) == "function" then
		return KillBarModel.before(a, b)
	end
	if a.Kills ~= b.Kills then
		return a.Kills > b.Kills
	end
	if a.Deaths ~= b.Deaths then
		return a.Deaths < b.Deaths
	end
	if a.Assists ~= b.Assists then
		return a.Assists > b.Assists
	end
	local lowerA, lowerB = string.lower(a.Name or ""), string.lower(b.Name or "")
	if lowerA ~= lowerB then
		return lowerA < lowerB
	end
	return (a.Id or 0) < (b.Id or 0)
end

-- The first of `entries` in the top 10's order (nil for none).
function Announce.leaderOf(entries: { any }): any
	local best: any = nil
	for _, entry in entries do
		if best == nil or before(entry, best) then
			best = entry
		end
	end
	return best
end

------------------------------------------------------------------------------------------------
-- The tree (built when the template has none)
------------------------------------------------------------------------------------------------

local authoring = false -- (Announce.bake) the parts are a template's own: Archivable, no runtime attribute

local function make(className: string, name: string, parent: Instance?, props: { [string]: any }, attributes: { [string]: any }?): any
	local instance = Instance.new(className)
	instance.Name = name
	for key, value in props do
		(instance :: any)[key] = value
	end
	if not authoring then
		instance:SetAttribute(RUNTIME, true)
	end
	for key, value in attributes or {} do
		instance:SetAttribute(key, value) -- before parenting: the Scaler reads BaseThickness when it's added
	end
	instance.Archivable = authoring
	instance.Parent = parent
	return instance
end

local function box(name: string, parent: Instance, position: UDim2, size: UDim2, anchor: Vector2?, z: number?): Frame
	return make("Frame", name, parent, {
		AnchorPoint = anchor or Vector2.new(0.5, 0.5),
		Position = position,
		Size = size,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = z or 1,
	})
end

local function stroke(parent: Instance, thickness: number, color: Color3?, transparency: number?): UIStroke
	return make("UIStroke", "UIStroke", parent, {
		Color = color or OUTLINE,
		Thickness = thickness,
		Transparency = transparency or 0,
		LineJoinMode = Enum.LineJoinMode.Round,
	}, { BaseThickness = thickness })
end

local function label(name: string, parent: Instance, z: number, rich: boolean): TextLabel
	return make("TextLabel", name, parent, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.5, 0.3),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = FONT,
		RichText = rich,
		Text = "",
		TextColor3 = WHITE,
		TextScaled = true, -- (it sets TextWrapped; turning that off afterwards turns the scaling off)
		ZIndex = z,
	})
end

local function round(parent: Instance, radius: UDim?)
	make("UICorner", "UICorner", parent, { CornerRadius = radius or UDim.new(0.5, 0) })
end

-- A part of the coin plate's box { x, y, w, h } (design px of 354 x 89) as a Position / Size in its scale.
local function inGoo(x: number, y: number, w: number, h: number): (UDim2, UDim2)
	return UDim2.fromScale((x + w / 2) / GOO.X, (y + h / 2) / GOO.Y), UDim2.fromScale(w / GOO.X, h / GOO.Y)
end

type Art = { Image: string, Size: { number } }

-- A layer's box { x, y, w, h }: its picture's box when it has one, else the layer's own (the stand-in).
local function artBox(layer: { number }, art: Art?): (UDim2, UDim2)
	if art ~= nil and art.Image ~= "" then
		return inGoo(layer[1] + ART_OFFSET, layer[2] + ART_OFFSET, art.Size[1], art.Size[2])
	end
	return inGoo(layer[1], layer[2], layer[3], layer[4])
end

-- The plate's body and droplets in `plate` (the goo pictures, else the orange stand-in).
local function buildGoo(plate: Instance)
	local art = Announce.Art
	local bodyArt: Art? = art.Body
	local bodyImage = if bodyArt ~= nil then bodyArt.Image else ""
	local position, size = artBox(GOO_PLATE, bodyArt)
	local body = make("ImageLabel", "Body", plate, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = size,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Image = bodyImage,
		ScaleType = Enum.ScaleType.Stretch,
		ZIndex = 2,
	})
	if bodyImage == "" then
		-- the stand-in: an orange slab with a dark edge
		body.BackgroundTransparency = 0
		body.BackgroundColor3 = WHITE
		round(body, UDim.new(0.45, 0))
		make("UIGradient", "UIGradient", body, {
			Color = ColorSequence.new(GOO_LIGHT, GOO_DEEP),
			Rotation = 90,
		})
		stroke(body, 2)
	end
	for index, spot in GOO_DROPS do
		local dropArt: Art? = art.Drops[index]
		local image = if dropArt ~= nil then dropArt.Image else ""
		local dropPosition, dropSize = artBox(spot, dropArt)
		local drop = make("ImageLabel", "Drop" .. index, plate, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = dropPosition,
			Size = dropSize,
			BackgroundTransparency = if image == "" then 0 else 1,
			BackgroundColor3 = GOO_DEEP,
			BorderSizePixel = 0,
			Image = image,
			ZIndex = 1,
		})
		if image == "" then
			round(drop)
		end
	end
end

-- Screen.Announce with both lanes (the CONTRACT tree), parented last so the Scaler sees every stroke once.
local function build(screen: Instance): GuiObject
	local root = make("Frame", "Announce", nil, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 12,
	})
	-- lane A: its box is the plate's (A_BOX: the Figma 685 x 99 grown by A_GROW). Every part is anchored at 0.5
	-- (CONTRACT.md); the motion keeps the plate's middle (A_PIVOT) still by moving Unit / Stretch (pivotPosition)
	local laneA = make("Frame", "LaneA", root, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale((A_BOX.X + A_BOX.W / 2) / DESIGN.X, (A_BOX.Y + A_BOX.H / 2) / DESIGN.Y),
		Size = UDim2.fromScale(A_BOX.W / DESIGN.X, A_BOX.H / DESIGN.Y),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 12,
	})
	make("UIAspectRatioConstraint", "UIAspectRatioConstraint", laneA, {
		AspectRatio = A_BOX.W / A_BOX.H,
		AspectType = Enum.AspectType.FitWithinMaxSize,
		DominantAxis = Enum.DominantAxis.Width,
	})
	local unitA = box("Unit", laneA, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1))
	make("UIScale", "PlateScale", unitA, { Scale = 1 })
	local stretchA = box("Stretch", unitA, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1))
	local plateA = box("Plate", stretchA, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1))
	buildGoo(plateA)
	local shadowA = label("LineShadow", unitA, 3, true) -- RichText like Line: it lays out the same (see shadowMarkup)
	shadowA.TextColor3 = OUTLINE
	shadowA.TextTransparency = 0.1
	stroke(shadowA, A_OUTLINE, OUTLINE, 0.1)
	local lineA = label("Line", unitA, 4, true)
	stroke(lineA, A_OUTLINE)
	-- lane B: the coin plate's box (354 x 89) at x0.8 with the plate's middle on (960, 452); its box's centre sits
	-- (0.5 - B_Q) of the box from there
	local laneB = make("Frame", "LaneB", root, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(
			(B_AT.X + (0.5 - B_Q.X) * GOO.X * B_SCALE) / DESIGN.X,
			(B_AT.Y + (0.5 - B_Q.Y) * GOO.Y * B_SCALE) / DESIGN.Y
		),
		Size = UDim2.fromScale(GOO.X * B_SCALE / DESIGN.X, GOO.Y * B_SCALE / DESIGN.Y),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 12,
	})
	make("UIAspectRatioConstraint", "UIAspectRatioConstraint", laneB, {
		AspectRatio = GOO.X / GOO.Y,
		AspectType = Enum.AspectType.FitWithinMaxSize,
		DominantAxis = Enum.DominantAxis.Width,
	})
	local unitB = box("Unit", laneB, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1))
	make("UIScale", "PlateScale", unitB, { Scale = 1 })
	local plateB = box("Plate", unitB, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1))
	buildGoo(plateB)
	local icon = box("Icon", unitB, UDim2.fromScale(0.3, B_TEXT_Y / GOO.Y), UDim2.fromScale(B_ICON / GOO.X, B_ICON / GOO.Y), nil, 3)
	make("UIAspectRatioConstraint", "UIAspectRatioConstraint", icon, { AspectRatio = 1 })
	make("UIScale", "PopScale", icon, { Scale = 1 })
	local ring = box("Ring", icon, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(50 / B_ICON, 50 / B_ICON), nil, 3)
	ring.BackgroundTransparency = 0
	ring.BackgroundColor3 = WHITE
	round(ring)
	stroke(ring, 2, OUTLINE)
	local disc = box("Disc", icon, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), nil, 4)
	disc.BackgroundTransparency = 0
	disc.BackgroundColor3 = DISC
	round(disc)
	make("ImageLabel", "Image", icon, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(39 / B_ICON, 39 / B_ICON),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Image = "",
		ScaleType = Enum.ScaleType.Fit,
		ZIndex = 5,
	})
	local shadowB = label("Shadow", unitB, 3, false)
	shadowB.TextColor3 = OUTLINE
	shadowB.TextTransparency = 0.1
	shadowB.TextXAlignment = Enum.TextXAlignment.Left
	stroke(shadowB, 2, OUTLINE, 0.1)
	local edge = label("NameEdge", unitB, 4, false)
	edge.TextColor3 = OUTLINE
	edge.TextXAlignment = Enum.TextXAlignment.Left
	stroke(edge, 2)
	local name = label("AbilityName", unitB, 5, false)
	name.TextXAlignment = Enum.TextXAlignment.Left
	make("UIGradient", "UIGradient", name, { Color = Goo.rarity("Common").Gradient, Rotation = 0 })
	local rest = label("Rest", unitB, 5, false)
	rest.TextXAlignment = Enum.TextXAlignment.Left
	rest.Text = " ready!"
	stroke(rest, 2)
	local key = box("Key", unitB, UDim2.fromScale(0.8, B_TEXT_Y / GOO.Y), UDim2.fromScale(B_KEY / GOO.X, B_KEY / GOO.Y), nil, 5)
	make("UIAspectRatioConstraint", "UIAspectRatioConstraint", key, { AspectRatio = 1 })
	make("UIScale", "PopScale", key, { Scale = 1 })
	local cap = box("Cap", key, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), nil, 6)
	cap.BackgroundTransparency = 0
	cap.BackgroundColor3 = WHITE
	round(cap, UDim.new(7 / B_KEY, 0))
	make("UIGradient", "UIGradient", cap, { Color = ColorSequence.new(WHITE, KEY_LOW), Rotation = 90 })
	stroke(cap, 2.5, Color3.fromRGB(10, 7, 18))
	local drop = box("Drop", key, UDim2.new(0.5, 0, 0.5 + 3 / B_KEY, 0), UDim2.fromScale(1, 1), nil, 5)
	drop.BackgroundTransparency = 0
	drop.BackgroundColor3 = KEY_DROP
	round(drop, UDim.new(7 / B_KEY, 0))
	local keyLabel = label("Label", key, 7, false)
	keyLabel.Size = UDim2.fromScale(0.86, B_KEY_SIZE * FIGMA_TEXT / B_KEY)
	keyLabel.TextColor3 = KEY_INK
	root.Parent = screen
	return root
end

------------------------------------------------------------------------------------------------
-- Binding
------------------------------------------------------------------------------------------------

local function guiChild(parent: Instance?, name: string): GuiObject?
	local found = if parent ~= nil then parent:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("GuiObject") then found else nil
end

local function textChild(parent: Instance?, name: string): TextLabel?
	local found = if parent ~= nil then parent:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("TextLabel") then found else nil
end

local function scaleOf(gui: Instance, name: string): UIScale
	local existing = gui:FindFirstChild(name)
	if existing ~= nil and existing:IsA("UIScale") then
		return existing
	end
	return make("UIScale", name, gui, { Scale = 1 })
end

local function dropsOf(plate: Instance): { Drop }
	local list: { Drop } = {}
	for index = 1, #GOO_DROPS do
		local part = guiChild(plate, "Drop" .. index)
		if part ~= nil then
			local spot = GOO_DROPS[index]
			table.insert(list, {
				Part = part,
				Position = part.Position,
				Size = part.Size,
				Centre = Vector2.new(spot[1] + spot[3] / 2, spot[2] + spot[4] / 2),
			})
		end
	end
	return list
end

-- The lanes' parts by name; nil when the tree lacks one (a broken template: the module rebuilds its own).
local function bindLanes(root: Instance): (LaneA?, LaneB?)
	local laneA, laneB = guiChild(root, "LaneA"), guiChild(root, "LaneB")
	local unitA, unitB = guiChild(laneA, "Unit"), guiChild(laneB, "Unit")
	local stretchA = guiChild(unitA, "Stretch")
	local plateA = guiChild(stretchA, "Plate")
	local bodyA, lineA = guiChild(plateA, "Body"), textChild(unitA, "Line")
	local plateB = guiChild(unitB, "Plate")
	local bodyB, iconB = guiChild(plateB, "Body"), guiChild(unitB, "Icon")
	local nameB, restB, keyB = textChild(unitB, "AbilityName") or textChild(unitB, "Name"), textChild(unitB, "Rest"), guiChild(unitB, "Key")
	if laneA == nil or unitA == nil or stretchA == nil or plateA == nil or bodyA == nil or lineA == nil then
		return nil, nil
	end
	if laneB == nil or unitB == nil or plateB == nil or bodyB == nil or iconB == nil or nameB == nil or restB == nil or keyB == nil then
		return nil, nil
	end
	lineA.RichText = true
	local shadowA = textChild(unitA, "LineShadow")
	if shadowA ~= nil then
		shadowA.RichText = true -- (a template baked before 2026-10-21 22:00 has it plain)
	end
	local gradient = nameB:FindFirstChildOfClass("UIGradient")
	if gradient == nil then
		gradient = make("UIGradient", "UIGradient", nameB, { Rotation = 0 })
	end
	local image = iconB:FindFirstChild("Image")
	local a: LaneA = {
		Lane = laneA,
		Unit = unitA,
		Scale = scaleOf(unitA, "PlateScale"),
		Stretch = stretchA,
		Body = bodyA,
		Drops = dropsOf(plateA),
		Line = lineA,
		Shadow = textChild(unitA, "LineShadow"),
		Shown = nil,
	}
	local b: LaneB = {
		Lane = laneB,
		Unit = unitB,
		Scale = scaleOf(unitB, "PlateScale"),
		Plate = plateB,
		Body = bodyB,
		Drops = dropsOf(plateB),
		Icon = iconB,
		IconScale = scaleOf(iconB, "PopScale"),
		Ring = guiChild(iconB, "Ring"),
		Image = if image ~= nil and image:IsA("ImageLabel") then image else nil,
		Shadow = textChild(unitB, "Shadow"),
		NameEdge = textChild(unitB, "NameEdge"),
		Name = nameB,
		Gradient = gradient :: UIGradient,
		Rest = restB,
		Key = keyB,
		KeyScale = scaleOf(keyB, "PopScale"),
		KeyLabel = textChild(keyB, "Label"),
		Shown = nil,
		Model = nil,
	}
	return a, b
end

-- The parts each lane fades: lane A's body, droplets, line and shadow; lane B's body, droplets, icon, words, key cap.
local function fadeParts(a: LaneA, b: LaneB): { Instance }
	local parts: { Instance } = { a.Body, a.Line, b.Body, b.Icon, b.Name, b.Rest, b.Key }
	for _, extra in { a.Shadow, b.Shadow, b.NameEdge } :: { Instance? } do
		if extra ~= nil then
			table.insert(parts, extra)
		end
	end
	for _, drop in a.Drops do
		table.insert(parts, drop.Part)
	end
	for _, drop in b.Drops do
		table.insert(parts, drop.Part)
	end
	return parts
end

-- The HUD screen's show / hide transition is running (UiScreens.Transitions).
local function fading(self: Announce): boolean
	local layer = self._layer
	if Transitions == nil or layer == nil then
		return false
	end
	local ok, running = pcall(Transitions.IsRunning, layer)
	return ok and running == true
end

-- How much of the screen shows: its transition's visibility while one runs, else 1.
local function screenAlpha(self: Announce): number
	if not fading(self) then
		return 1
	end
	local ok, visibility = pcall(Transitions.GetVisibility, self._layer)
	return if ok and type(visibility) == "number" then math.clamp(visibility, 0, 1) else 1
end

-- Captures each faded part's authored look once, at rest: never while a transition runs, which would take its faded
-- looks as the authored ones. True once captured.
local function captureLooks(self: Announce): boolean
	if self._ready then
		return true
	end
	if fading(self) then
		return false
	end
	for _, part in fadeParts(self._a, self._b) do
		Fade.capture(part)
		table.insert(self._captured, part)
	end
	self._ready = true
	return true
end

function Announce.new(options: Options): Announce
	local gui = options.gui
	local screen: Instance = options.screen or (if gui ~= nil then gui:FindFirstChild("Screen") or gui else nil) :: Instance
	assert(screen ~= nil, "Announce.new: no screen")
	local built = false
	local root = guiChild(screen, "Announce")
	local a, b = nil, nil
	if root ~= nil then
		a, b = bindLanes(root)
		if a == nil then
			warn("[Announce] the template's Announce lacks parts (CONTRACT.md): building our own")
			root.Visible = false
			root.Name = "AnnounceUnbound"
		end
	end
	if a == nil or b == nil then
		local made = build(screen)
		a, b = bindLanes(made)
		root = made
		built = true
	end
	assert(a ~= nil and b ~= nil and root ~= nil, "Announce.new: the lanes could not be bound")
	local fields: Fields = {
		_screen = screen,
		_gui = gui,
		_store = options.store,
		_feats = options.feats,
		_root = root,
		_built = built,
		_a = a,
		_b = b,
		_line = nil,
		_queue = {},
		_banner = nil,
		_bannerQueue = {},
		_layer = gui or screen:FindFirstAncestorWhichIsA("LayerCollector"),
		_ready = false,
		_screenAlpha = 1,
		_captured = {},
		_now = 0,
		_stepped = false,
		_visible = true,
		_device = "KeyboardMouse",
		_goo = Goo.enabled(screen),
		_matchId = nil,
		_matchSeen = -math.huge,
		_streaks = {},
		_kills = {},
		_leader = nil,
		_lastFirst = -math.huge,
		_source = nil,
	}
	local self = setmetatable(fields, Announce)
	captureLooks(self) -- now if the screen is at rest, else on the first Step that is
	a.Lane.Visible = false
	b.Lane.Visible = false
	return self
end

------------------------------------------------------------------------------------------------
-- The queues
------------------------------------------------------------------------------------------------

local function spot(self: Announce, name: string): boolean
	return self._screen:GetAttribute(name) == true
end

local function setSpot(self: Announce, name: string, value: boolean)
	if self._screen:GetAttribute(name) ~= value then
		self._screen:SetAttribute(name, value)
	end
end

local function writeSpot(self: Announce)
	local line = self._line
	setSpot(self, "SpotPlate", line ~= nil)
	setSpot(self, "SpotPlateFlag", line ~= nil and line.Kind == "Flag")
end

-- Queues a lane-A line (waiting lines by priority, first come first within one, `front` = first within it; 3 at most).
local function push(self: Announce, kind: string, priority: number, plain: string, rich: string, now: number, front: boolean?)
	local size, width, stretch = Announce.fitLine(plain)
	local line: Line = {
		Kind = kind,
		Priority = priority,
		Plain = plain,
		Rich = rich,
		Hold = if kind == "Flag" then Announce.FlagHold else Announce.Hold,
		QueuedAt = now,
		Aged = 0,
		At = math.huge,
		ExitAt = math.huge,
		Size = size,
		Width = width,
		Stretch = stretch,
	}
	local queue = self._queue
	local at = #queue + 1
	for index, waiting in queue do
		if line.Priority > waiting.Priority or (front and line.Priority == waiting.Priority) then
			at = index
			break
		end
	end
	table.insert(queue, at, line)
	while #queue > Announce.QueueMax do
		table.remove(queue)
	end
end

-- The line showing starts drying now (it keeps the lane until it has dried away).
local function cut(line: Line, now: number)
	if now < line.ExitAt then
		line.ExitAt = now
	end
end

-- Lane A this frame: waiting lines age (only while another line holds the plate) and go stale, a call-out / the
-- countdown / a more important line cuts the one showing, a dried line frees the lane, the next line starts when the
-- spot is free. `dt` = the time since the last Step.
local function stepLine(self: Announce, now: number, dt: number)
	local queue = self._queue
	local plateBusy = self._line ~= nil -- another line held the plate (showing or drying) since the last Step
	for index = #queue, 1, -1 do
		local waiting = queue[index]
		if plateBusy then
			waiting.Aged += math.min(dt, math.max(0, now - waiting.QueuedAt)) -- (only the time it was really waiting)
		end
		if waiting.Aged >= Announce.QueueLife or now - waiting.QueuedAt >= Announce.WaitMax then
			table.remove(queue, index)
		end
	end
	local line = self._line
	if line ~= nil and now < line.ExitAt then
		if line.Kind ~= "Flag" and spot(self, "SpotCallout") then
			-- a call-out takes the spot; a line it cut early shows again after it
			if now - line.At < Announce.MinShow then
				push(self, line.Kind, line.Priority, line.Plain, line.Rich, now, true)
			end
			cut(line, now)
		elseif line.Kind ~= "Flag" and spot(self, "SpotCountdown") then
			cut(line, now) -- the countdown takes the lane (the preview's stepAnn)
		elseif queue[1] ~= nil and queue[1].Priority >= line.Priority and now - line.At >= Announce.MinShow then
			cut(line, now)
		end
	end
	if line ~= nil and now >= line.ExitAt + Announce.LaneFree then
		self._line = nil
		line = nil
	end
	local head = queue[1]
	if line == nil and head ~= nil and self._visible and not spot(self, "SpotCallout") then
		local flag = head.Kind == "Flag"
		if flag or not (spot(self, "SpotBanner") or spot(self, "SpotCountdown")) then
			table.remove(queue, 1)
			head.At = now
			head.ExitAt = now + head.Hold
			self._line = head
		end
	end
	writeSpot(self)
end

-- Lane B this frame: the banner showing frees the lane once it has dried; the next one starts.
local function stepBanner(self: Announce, now: number)
	local banner = self._banner
	if banner ~= nil and now > banner.ExitAt + Announce.BannerFree then
		local nextBanner = table.remove(self._bannerQueue, 1)
		if nextBanner ~= nil then
			nextBanner.At = now
			nextBanner.ExitAt = now + Announce.BannerHold
		end
		self._banner = nextBanner
	end
end

------------------------------------------------------------------------------------------------
-- What the lines announce
------------------------------------------------------------------------------------------------

local function inkOf(self: Announce, id: number): Color3
	local store = self._store
	local ok, color = pcall(function(): any
		return store:InkColor(id)
	end)
	if ok and typeof(color) == "Color3" then
		return color
	end
	local entry = store:Get(id)
	return Goo.teamInk(store, if entry ~= nil then entry.TeamId else nil, store:LocalTeam())
end

local function localId(self: Announce): number?
	local player = self._store.Player
	return if type(player) == "table" then player.CombatantId else nil
end

-- A new match: the streaks, the 1st and the 20 s quiet start over.
local function noteMatch(self: Announce, now: number)
	local match = self._store.Match
	local id = if type(match) == "table" then match.MatchId else nil
	if id ~= self._matchId or self._matchSeen == -math.huge then
		self._matchId = id
		self._matchSeen = now
		table.clear(self._streaks)
		table.clear(self._kills)
		self._leader = nil
		self._lastFirst = -math.huge
	end
end

-- (N4 / N5) Every 5 splats in a row, for every player: the record's Streak (the Store's field, D11) and KillFeats'
-- count, whichever is higher (the server's covers a late join; KillFeats' stands in while the Store has no Streak or
-- its record lags a frame). A first sight (a late join, a new match) only remembers; a streak that passes a multiple
-- of 5 announces that multiple.
local function watchStreaks(self: Announce, entries: { any }, now: number)
	local feats = self._feats
	local me = localId(self)
	for _, entry in entries do
		local id = entry.Id
		local fromStore: number? = if type(entry.Streak) == "number" then entry.Streak else nil
		local fromFeats: number? = nil
		if feats ~= nil then
			local ok, value = pcall(feats.Streak, feats, id)
			fromFeats = if ok and type(value) == "number" then value else nil
		end
		local streak: number? = if fromStore ~= nil and fromFeats ~= nil then math.max(fromStore, fromFeats) else (fromStore or fromFeats)
		if streak ~= nil then
			self._source = if fromStore ~= nil and (fromFeats == nil or fromStore >= fromFeats) then "Store" else "KillFeats"
			local last = self._streaks[id]
			self._streaks[id] = streak
			local step = Announce.StreakStep
			local reached = math.floor(streak / step) * step
			if last ~= nil and reached > 0 and reached > last then
				local plain, rich = Announce.streakLine(self._store:Name(id), inkOf(self, id), reached)
				local priority = if id == me then Announce.Priority.Mine else Announce.Priority.Streak
				push(self, "Streak", priority, plain, rich, now)
			end
		end
	end
end

-- (N7 / D12) A splat that puts someone first: "<NAME> TOOK 1ST!" (at most one every 6 s, none in the first 20 s).
local function watchLeader(self: Announce, entries: { any }, now: number)
	local leader = Announce.leaderOf(entries)
	local id: number? = if leader ~= nil then leader.Id else nil
	local was = self._leader
	local lastKills = if id ~= nil then self._kills[id] else nil
	for _, entry in entries do
		self._kills[entry.Id] = entry.Kills
	end
	self._leader = id
	if leader == nil or id == nil or was == nil or id == was then
		return
	end
	local kills = leader.Kills or 0
	if kills <= 0 or lastKills == nil or kills <= lastKills then
		return -- not taken with a splat (the old 1st died or left)
	end
	if now - self._matchSeen < Announce.FirstQuiet or now - self._lastFirst < Announce.FirstGap then
		return
	end
	self._lastFirst = now
	local plain, rich = Announce.firstLine(self._store:Name(id), inkOf(self, id))
	push(self, "First", Announce.Priority.First, plain, rich, now)
end

-- (N9) A CTF flag banner (Notify Kind "Banner", Data { Id, TeamId, FlagTeamId }).
function Announce.OnEvent(self: Announce, name: string, payload: any, now: number)
	if name ~= "Notify" or type(payload) ~= "table" or payload.Kind ~= "Banner" then
		return
	end
	local data = if type(payload.Data) == "table" then payload.Data else payload
	local id = data.Id
	if type(id) ~= "string" or Announce.FlagRest[id] == nil then
		return
	end
	local store = self._store
	local teamId, flagTeamId = tonumber(data.TeamId), tonumber(data.FlagTeamId)
	-- whose word it is (GameplayHUDNew.flagLine): the flag's team when it returns, else the team that acted
	local who: number? = if id == "FlagReturned"
		then (flagTeamId or teamId)
		else (teamId or (if flagTeamId ~= nil then 3 - flagTeamId else nil))
	if who == nil or who <= 0 then
		return
	end
	local myTeam = store:LocalTeam()
	local plain, rich = Announce.flagLine(id, store:TeamName(who), Goo.teamInk(store, who, myTeam), Goo.teamInk(store, myTeam, myTeam), flagTeamId == myTeam)
	if plain ~= nil and rich ~= nil then
		push(self, "Flag", Announce.Priority.Flag, plain, rich, now)
	end
end

-- The key cap's text for slot `key` on this device ("" on touch: no cap).
local function keyCap(self: Announce, key: string): string
	if self._device == "Touch" then
		return ""
	end
	if KeyHints ~= nil and type(KeyHints.text) == "function" then
		local ok, text = pcall(KeyHints.text, if key == "X" then "Special" else "Grenade", self._device)
		if ok and type(text) == "string" and text ~= "" then
			return text
		end
	end
	return key
end

-- (N8, D13) The X or G slot came off its lock (a use's or a spawn's): "<Ability> ready!" on lane B. A newer banner
-- cuts the one showing short (abPush). Nothing while the HUD is away.
function Announce.AbilityReady(self: Announce, key: string, abilityId: string?, tier: string?, now: number)
	local slot = string.upper(tostring(key))
	if (slot ~= "X" and slot ~= "G") or type(abilityId) ~= "string" or abilityId == "" or not self._visible then
		return
	end
	local tierName: string = if type(tier) == "string" and TIERS[tier] then tier else "Common"
	if not (type(tier) == "string" and TIERS[tier]) and ItemRarity ~= nil then
		local ok, found = pcall(ItemRarity.of, abilityId)
		tierName = if ok and type(found) == "string" and TIERS[found] then found else "Common"
	end
	local name = Announce.abilityName(abilityId)
	local keyText = keyCap(self, slot)
	local banner: Banner = {
		Key = slot,
		Ability = abilityId,
		Tier = tierName,
		Name = name,
		Rest = " ready!",
		KeyText = keyText,
		At = now,
		ExitAt = now + Announce.BannerHold,
		Layout = Announce.bannerLayout(name, " ready!", keyText),
	}
	local showing = self._banner
	if showing ~= nil and now < showing.ExitAt + 0.3 then
		showing.ExitAt = math.min(showing.ExitAt, now)
		for index = #self._bannerQueue, 1, -1 do
			if self._bannerQueue[index].Key == slot then
				table.remove(self._bannerQueue, index) -- the same slot again: the newer one stands
			end
		end
		table.insert(self._bannerQueue, banner)
	else
		self._banner = banner
	end
end

------------------------------------------------------------------------------------------------
-- Drawing
------------------------------------------------------------------------------------------------

-- Writes a part's look `alpha` of the way from invisible to its authored one (times the screen's visibility while it
-- fades). Every frame while its lane shows, never from a cache: a transition's write-back can't stick.
local function fadeTo(self: Announce, part: Instance, alpha: number)
	Fade.apply(part, math.clamp(1 - alpha * self._screenAlpha, 0, 1))
end

local function setScale(scale: UIScale, value: number)
	local v = math.max(value, 0.001)
	if math.abs(scale.Scale - v) > 1e-4 then
		scale.Scale = v
	end
end

-- Hides a lane (its parts write their looks again every frame once it shows).
local function hideLane(lane: GuiObject)
	if lane.Visible then
		lane.Visible = false
	end
end

-- The plate's motion `at` s after it showed, `leaving` s into its drying (0 while holding): (scale, wiggle sx, sy,
-- turn, alpha); GooFx off: no wiggle.
local function plateMotion(self: Announce, at: number, leaving: number): (number, number, number, number, number)
	local scale, _, alpha = Goo.land(at, Goo.Presets.PlatePop, 2.2, 1)
	if leaving > 0 then
		local dryScale, dryAlpha = Goo.dry(leaving, 1.6)
		scale *= dryScale
		alpha *= dryAlpha
	end
	if not self._goo then
		return scale, 1, 1, 0, alpha
	end
	local sx, sy, turn = Goo.wiggleCalm(at - 0.18)
	return scale, sx, sy, turn, alpha
end

-- Where a part anchored at 0.5 sits when it grows kx / ky times about q (a share of its parent's box) instead of about its
-- own middle: q + (0.5 - q) * k. Every part is anchored at 0.5 (CONTRACT.md), so this keeps the plate's middle still.
local function pivotPosition(q: Vector2, kx: number, ky: number): UDim2
	return UDim2.fromScale(q.X + (0.5 - q.X) * kx, q.Y + (0.5 - q.Y) * ky)
end

-- The unit (plate + words) `scale` times (UIScale) with the wiggle's squash (Size) and tilt, about the plate's middle `q`.
local function moveUnit(unit: GuiObject, q: Vector2, scale: number, sx: number, sy: number, turn: number)
	local size = UDim2.fromScale(sx, sy)
	if unit.Size ~= size then
		unit.Size = size
	end
	local position = pivotPosition(q, scale * sx, scale * sy)
	if unit.Position ~= position then
		unit.Position = position
	end
	if math.abs(unit.Rotation - turn) > 1e-3 then
		unit.Rotation = turn
	end
end

-- The droplets flick out from under the plate (Goo.dropNudge); GooFx off: none.
local function stepDrops(self: Announce, drops: { Drop }, at: number, alpha: number)
	for index, drop in drops do
		local part = drop.Part
		local grow, pull = 0, 1
		if self._goo then
			grow, pull = Goo.dropNudge(index, at)
		end
		if part.Visible ~= (grow > 0) then
			part.Visible = grow > 0
		end
		if grow > 0 then
			local offset = (GOO_MID - drop.Centre) * pull * 0.3
			local position = drop.Position + UDim2.fromScale(offset.X / GOO.X, offset.Y / GOO.Y)
			local size = UDim2.new(drop.Size.X.Scale * grow, 0, drop.Size.Y.Scale * grow, 0)
			if part.Position ~= position then
				part.Position = position
			end
			if part.Size ~= size then
				part.Size = size
			end
			fadeTo(self, part, alpha)
		end
	end
end

-- Lane A's words for `line`: on the bar (its middle moves out with the stretch), the plate stretched.
-- The line's markup with every coloured word in the shadow's colour. The shadow must be RichText with the same markup:
-- under TextScaled, RichText and plain text size differently, and a plain shadow came out narrower than the line and
-- drifted off its letters toward the ends (the user's "fix the stroke & drop shadow", 2026-10-21).
local function shadowMarkup(rich: string): string
	return (string.gsub(rich, '<font color="#%x+">', '<font color="#' .. OUTLINE:ToHex() .. '">'))
end
Announce.shadowMarkup = shadowMarkup

local function layoutLine(a: LaneA, line: Line)
	a.Line.Text = line.Rich
	local x = (A_PIVOT.X + (A_TEXT.X - A_PIVOT.X) * line.Stretch) / A_BOX.W
	local width = (line.Width * 1.04 + 6) / A_BOX.W
	local height = line.Size / A_BOX.H
	a.Line.Position = UDim2.fromScale(x, A_TEXT.Y / A_BOX.H)
	a.Line.Size = UDim2.fromScale(width, height)
	local shadow = a.Shadow
	if shadow ~= nil then
		shadow.Text = shadowMarkup(line.Rich)
		shadow.Position = UDim2.fromScale(x, (A_TEXT.Y + A_DROP) / A_BOX.H)
		shadow.Size = UDim2.fromScale(width, height)
	end
	a.Stretch.Size = UDim2.fromScale(line.Stretch, 1)
	a.Stretch.Position = pivotPosition(A_Q, line.Stretch, 1) -- it widens from the plate's middle
end

local function drawLine(self: Announce, now: number)
	local a = self._a
	local line = self._line
	if line == nil or not self._visible then
		hideLane(a.Lane)
		a.Shown = nil
		return
	end
	if a.Shown ~= line then
		a.Shown = line
		layoutLine(a, line)
	end
	local at = now - line.At
	local scale, sx, sy, turn, alpha = plateMotion(self, at, math.max(0, now - line.ExitAt))
	setScale(a.Scale, scale)
	moveUnit(a.Unit, A_Q, scale, sx, sy, turn)
	fadeTo(self, a.Body, alpha)
	stepDrops(self, a.Drops, at, alpha)
	-- the words ride on the plate and only fade in (no slide)
	local words = alpha * u01(at - 0.06, 0.12)
	fadeTo(self, a.Line, words)
	if a.Shadow ~= nil then
		fadeTo(self, a.Shadow, words)
	end
	if not a.Lane.Visible then
		a.Lane.Visible = true
	end
end

-- The banner's icon: the X slot's picture (the Abilities frame's Icon_<id> / IconDefault), the G slot's 3-D model.
local function setIcon(self: Announce, b: LaneB, banner: Banner)
	local image = b.Image
	if image == nil then
		return
	end
	local abilities = self._screen:FindFirstChild("Abilities")
	local picture: any = if abilities ~= nil then abilities:GetAttribute("Icon_" .. banner.Ability) else nil
	if banner.Key == "X" and picture == nil and abilities ~= nil then
		picture = abilities:GetAttribute("IconDefault")
	end
	if type(picture) == "string" and picture ~= "" then
		if b.Model ~= nil and WeaponIcon ~= nil then
			pcall(WeaponIcon.Clear, image)
			b.Model = nil
		end
		image.Image = picture
		return
	end
	image.Image = ""
	if WeaponIcon ~= nil and b.Model ~= banner.Ability then
		pcall(WeaponIcon.Clear, image)
		local ok, shown = pcall(WeaponIcon.Set, image, banner.Ability, Vector2.new(1, 1), "Model")
		b.Model = if ok and shown then banner.Ability else nil
	end
end

-- Lane B's row for `banner`: icon, the name in its rarity, " ready!", the key cap; the plate stretched.
local function layoutBanner(self: Announce, b: LaneB, banner: Banner)
	local layout = banner.Layout
	local look = Goo.rarity(banner.Tier)
	local y = B_TEXT_Y / GOO.Y
	local height = layout.Size / GOO.Y
	local left = layout.Left
	b.Plate.Size = UDim2.fromScale(layout.Stretch, 1)
	b.Plate.Position = pivotPosition(B_Q, layout.Stretch, 1)
	b.Icon.Position = UDim2.fromScale((left + B_ICON / 2) / GOO.X, y)
	if b.Ring ~= nil then
		(b.Ring :: GuiObject).BackgroundColor3 = look.Ink
	end
	setIcon(self, b, banner)
	local textLeft = left + B_ICON + B_GAP
	local nameWidth = layout.NameWidth * 1.02 + 2
	local nameBox = UDim2.fromScale(nameWidth / GOO.X, height)
	b.Name.Text = banner.Name
	b.Name.Position = UDim2.fromScale((textLeft + nameWidth / 2) / GOO.X, y)
	b.Name.Size = nameBox
	b.Gradient.Color = look.Gradient
	local edge = b.NameEdge
	if edge ~= nil then
		edge.Text = banner.Name
		edge.Position = b.Name.Position
		edge.Size = nameBox
	end
	b.Rest.Text = banner.Rest
	local restWidth = layout.RestWidth * 1.04 + 4
	b.Rest.Position = UDim2.fromScale((textLeft + layout.NameWidth + restWidth / 2) / GOO.X, y)
	b.Rest.Size = UDim2.fromScale(restWidth / GOO.X, height)
	local shadow = b.Shadow
	if shadow ~= nil then
		shadow.Text = banner.Name .. banner.Rest
		local shadowWidth = (layout.NameWidth + layout.RestWidth) * 1.04 + 4
		shadow.Position = UDim2.fromScale((textLeft + shadowWidth / 2) / GOO.X, (B_TEXT_Y + SHADOW_DROP) / GOO.Y)
		shadow.Size = UDim2.fromScale(shadowWidth / GOO.X, height)
	end
	local hasKey = banner.KeyText ~= ""
	b.Key.Visible = hasKey
	if hasKey then
		b.Key.Position = UDim2.fromScale((textLeft + layout.NameWidth + layout.RestWidth + B_KEY_GAP + B_KEY / 2) / GOO.X, y)
		if b.KeyLabel ~= nil then
			(b.KeyLabel :: TextLabel).Text = banner.KeyText
		end
	end
end

local function drawBanner(self: Announce, now: number)
	local b = self._b
	local banner = self._banner
	if banner == nil or not self._visible then
		hideLane(b.Lane)
		b.Shown = nil
		return
	end
	if b.Shown ~= banner then
		b.Shown = banner
		layoutBanner(self, b, banner)
	end
	local at = now - banner.At
	local scale, sx, sy, turn, alpha = plateMotion(self, at, math.max(0, now - banner.ExitAt))
	setScale(b.Scale, scale)
	moveUnit(b.Unit, B_Q, scale, sx, sy, turn)
	fadeTo(self, b.Body, alpha)
	stepDrops(self, b.Drops, at, alpha)
	-- the icon and key cap pop (no spin), the words fade in (no slide)
	setScale(b.IconScale, Goo.pop(at - 0.04, 0.22, 0.85, 1.05))
	local iconAlpha = alpha * u01(at - 0.04, 0.1)
	fadeTo(self, b.Icon, iconAlpha)
	if b.Model ~= nil and WeaponIcon ~= nil and b.Image ~= nil then
		pcall(WeaponIcon.SetTint, b.Image, WHITE, 1 - iconAlpha * self._screenAlpha)
	end
	local words = alpha * u01(at - 0.08, 0.12)
	for _, part in { b.Name, b.Rest, b.NameEdge, b.Shadow } :: { Instance? } do
		if part ~= nil then
			fadeTo(self, part, words)
		end
	end
	setScale(b.KeyScale, Goo.pop(at - 0.12, 0.2, 0.85, 1.05))
	fadeTo(self, b.Key, alpha * u01(at - 0.12, 0.1))
	if not b.Lane.Visible then
		b.Lane.Visible = true
	end
end

------------------------------------------------------------------------------------------------
-- Baking the template's parts (the Final draft, 2026-10-21)
------------------------------------------------------------------------------------------------

Announce.BakedBy = "Announce.bake"

--[[
	Bakes Screen.Announce into a template's Screen (StarterGui.UI.Drafts.GameplayHUDScreen_Final) as the template's own,
	editable parts: the tree Announce.new binds by name (CONTRACT.md), Archivable, without the runtime attribute, with the
	goo pictures, showing a sample line ("LIAMBORN IS ON A 5 SPLAT STREAK") and banner ("Tidal Slam ready!" [X]) where
	the binder draws them. The binder hides both lanes when it binds and lays every line out again, so an edit to a
	part's look (pictures, colours, fonts, strokes, the lanes' Position / Size) carries into the game; the words'
	places on the bar and the plate's stretch are recomputed per line. A bake replaces an earlier bake (BakedBy) and
	refuses to replace an Announce someone else made. With `only` ("LaneA" or "LaneB") it rebakes just that lane inside
	the earlier bake and leaves the other lane (and any edit to it) as it is.
]]
function Announce.bake(screen: Instance, only: string?): GuiObject
	local old = screen:FindFirstChild("Announce")
	if old ~= nil and old:GetAttribute("BakedBy") ~= Announce.BakedBy then
		error("Announce.bake: " .. old:GetFullName() .. " exists and wasn't baked by Announce.bake", 2)
	end
	if only ~= nil and (only ~= "LaneA" and only ~= "LaneB" or old == nil or old:FindFirstChild(only) == nil) then
		error("Announce.bake: no earlier bake's " .. tostring(only) .. " to rebake", 2)
	end
	-- one lane: the whole tree is built away from the screen and only that lane moves in
	local parent = if only ~= nil then Instance.new("Folder") else screen
	if only == nil and old ~= nil then
		old:Destroy()
	end
	authoring = true
	local ok, built = pcall(build, parent)
	authoring = false
	if not ok then
		if only ~= nil then
			parent:Destroy()
		end
		error(built, 2)
	end
	local root = built :: GuiObject
	local a, b = bindLanes(root)
	assert(a ~= nil and b ~= nil, "Announce.bake: the baked lanes don't bind")
	-- the samples, laid out as the binder lays a line out
	local plain, rich = Announce.streakLine("LiamBorn", Color3.fromHex("#a2f00c"), 5)
	local size, width, stretch = Announce.fitLine(plain)
	layoutLine(a, {
		Kind = "Streak",
		Priority = Announce.Priority.Mine,
		Plain = plain,
		Rich = rich,
		Hold = Announce.Hold,
		QueuedAt = 0,
		Aged = 0,
		At = 0,
		ExitAt = Announce.Hold,
		Size = size,
		Width = width,
		Stretch = stretch,
	})
	local keyText = "X"
	local banner: Banner = {
		Key = "X",
		Ability = "TidalSlam",
		Tier = "Rare",
		Name = "Tidal Slam",
		Rest = " ready!",
		KeyText = keyText,
		At = 0,
		ExitAt = Announce.BannerHold,
		Layout = Announce.bannerLayout("Tidal Slam", " ready!", keyText),
	}
	layoutBanner(({ _screen = screen } :: any) :: Announce, b, banner)
	a.Lane.Visible = true
	b.Lane.Visible = true
	if only ~= nil and old ~= nil then
		local previous = old:FindFirstChild(only) :: Instance
		(root:FindFirstChild(only) :: Instance).Parent = old
		previous:Destroy()
		parent:Destroy()
		root = old :: GuiObject
	end
	root:SetAttribute("BakedBy", Announce.BakedBy)
	root:SetAttribute(
		"Note",
		"2026-10-21 FinalGameplayHUD announce piece (reference/final_gameplay_hud/build/announce/CHANGES.md): LaneA = the "
			.. "Figma Announcement plate (1213:823; x1.25 wide, x1.1 tall, words 30.5 px since 2026-10-22), LaneB = the "
			.. "ability-ready banner. GameplayHUDNew.Final.Announce binds these names, hides both lanes and draws every "
			.. "line (words, stretch, motion); edit the looks freely."
	)
	assert(bindLanes(root) ~= nil, "Announce.bake: the baked lanes don't bind")
	return root
end

------------------------------------------------------------------------------------------------
-- Frame loop
------------------------------------------------------------------------------------------------

function Announce.Step(self: Announce, frame: FrameInfo, info: StepInfo?)
	local now = frame.Now
	local dt = if self._stepped then math.max(0, now - self._now) else 0
	self._stepped = true
	self._now = now
	if type(frame.Device) == "string" then
		self._device = frame.Device
	end
	local step: StepInfo = info or {}
	-- nothing shows (and no line starts) until the authored looks are captured at rest
	local ready = captureLooks(self)
	self._visible = step.Visible ~= false and step.MapOpen ~= true and ready
	self._screenAlpha = screenAlpha(self)
	self._goo = Goo.enabled(self._screen)
	noteMatch(self, now)
	local store = self._store
	local ok, entries = pcall(function(): any
		return store:Participants()
	end)
	if ok and type(entries) == "table" then
		watchStreaks(self, entries, now)
		watchLeader(self, entries, now)
	end
	stepLine(self, now, dt)
	stepBanner(self, now)
	drawLine(self, now)
	drawBanner(self, now)
end

-- A new match: nothing showing or waiting, the streaks and the 1st start over.
function Announce.Reset(self: Announce)
	self._line = nil
	table.clear(self._queue)
	self._banner = nil
	table.clear(self._bannerQueue)
	table.clear(self._streaks)
	table.clear(self._kills)
	self._leader = nil
	self._lastFirst = -math.huge
	self._matchId = nil
	self._matchSeen = -math.huge
	hideLane(self._a.Lane)
	hideLane(self._b.Lane)
	self._a.Shown = nil
	self._b.Shown = nil
	writeSpot(self)
end

export type Inspection = {
	Built: boolean, -- Screen.Announce was built here (the template has none)
	Visible: boolean,
	Line: { Text: string, Kind: string, Priority: number, Age: number, Leaving: boolean, Size: number, Stretch: number }?,
	Queue: { string },
	Banner: { Text: string, Key: string, KeyText: string, Ability: string, Tier: string, Age: number, Leaving: boolean, Stretch: number }?,
	BannerQueue: { string },
	ShownA: boolean,
	ShownB: boolean,
	Leader: number?,
	StreakSource: string?,
	Ready: boolean, -- the authored looks are captured (at rest); nothing shows before
}

function Announce.Inspect(self: Announce): Inspection
	local now = self._now
	local queue, bannerQueue = {}, {}
	for _, line in self._queue do
		table.insert(queue, line.Plain)
	end
	for _, banner in self._bannerQueue do
		table.insert(bannerQueue, banner.Name .. banner.Rest)
	end
	local line, banner = self._line, self._banner
	return {
		Built = self._built,
		Visible = self._visible,
		Line = if line ~= nil
			then {
				Text = line.Plain,
				Kind = line.Kind,
				Priority = line.Priority,
				Age = now - line.At,
				Leaving = now >= line.ExitAt,
				Size = line.Size,
				Stretch = line.Stretch,
			}
			else nil,
		Queue = queue,
		Banner = if banner ~= nil
			then {
				Text = banner.Name .. banner.Rest,
				Key = banner.Key,
				KeyText = banner.KeyText,
				Ability = banner.Ability,
				Tier = banner.Tier,
				Age = now - banner.At,
				Leaving = now >= banner.ExitAt,
				Stretch = banner.Layout.Stretch,
			}
			else nil,
		BannerQueue = bannerQueue,
		ShownA = self._a.Lane.Visible,
		ShownB = self._b.Lane.Visible,
		Leader = self._leader,
		StreakSource = self._source,
		Ready = self._ready,
	}
end

function Announce.Destroy(self: Announce)
	local image = self._b.Image
	if image ~= nil and WeaponIcon ~= nil then
		pcall(WeaponIcon.Clear, image)
	end
	for _, part in self._captured do
		Fade.forget(part)
	end
	table.clear(self._captured)
	self._ready = false
	self._line = nil
	self._banner = nil
	table.clear(self._queue)
	table.clear(self._bannerQueue)
	if self._screen:GetAttribute("SpotPlate") ~= nil then
		self._screen:SetAttribute("SpotPlate", nil)
		self._screen:SetAttribute("SpotPlateFlag", nil)
	end
	if self._built then
		self._root:Destroy()
	else
		self._a.Lane.Visible = false
		self._b.Lane.Visible = false
	end
end

return Announce
