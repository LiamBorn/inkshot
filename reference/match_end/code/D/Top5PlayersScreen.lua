--!strict
--[[
	Top5PlayersScreen — part 3 of the round-end show: the cards under the five best players of the round (reference/
	match_end/PLAN.md §7 and §7.1, CONTRACT.md §7.3). Binds the designer's Top5PlayersScreen (Figma "Top5Players"
	634:581, imported to StarterGui.UI.Drafts.Top5PlayersScreen; reference/top5players_export/README.md):

	  Screen.Place1 … Place5      rank 1 … 5 (Place1 the centre, lowest card)
	    Award { Title, Reason }   the award title and its reason, "Mercenary" / "Got 14 kills!" (helper D's addition)
	    PlayerName                Frame { Shadow, Text }
	    Rank                      "1st" … "5th"
	    Stats.Panel.{Score,Kills,Assists,Deaths}Row.Value
	    YouTag                    a "YOU" sticker in the viewer's ink (helper D's addition; optional)
	  Screen.LobbyBtn             the old results board's LOBBY (D7; helper D's addition)
	  Screen.XpStrip              "+120 XP  +40 COINS", with a LevelUp child "LEVEL UP!" (D3; helper D's addition)
	Texts are Frame { Shadow, Text } pairs (Ui.setText sets both).

	l = seconds since the wipe opened on the line-up (MatchHud/RoundEnd's clock); MatchEndConfig.Top5 / .Awards:
	  card r of n (1 = best) pops at CardsAt + CardStagger * (n - r): #n first, #1 last (the lead plays LineupPop on
	      the same beats). It fades in and scales 0.6 -> 1.06 -> 1 over CardPop (ResultsTimeline.popCurve); its stats
	      count up from 0 over CountUp.
	  its award title rolls like a slot machine (a new title every Awards.RollStep) for Awards.RollSeconds, then lands
	      on the best award with its reason; after that it cuts to the next award every Awards.CycleSeconds (a hard
	      cut). One award: it stays. Reduced motion: no roll and no scale (fades, counts and cuts stay).
	  ButtonsAt: LobbyBtn and XpStrip fade in (ResultsTimeline.Beats.XpFade); the strip counts from 0 over
	      ResultsTimeline.Beats.XpCount (the lead plays XpTick over that window); "LEVEL UP!" pops in at its end.
	The viewer's card (LocalId): the name in their ink (toward white for contrast) and the YouTag sticker.
	Unused places (fewer than 5 players) hide (Visible = false). LobbyBtn is Visible = false while hidden, so it is
	never clickable before it appears (the screen stays enabled at alpha 0 for the whole show).

	Big screens: a label over 100 px is drawn at TextSize 100 and enlarged by UiScale's "BigText" UIScale (TextScaled
	off), so a long name would run out of its box; the labels whose words change (names, awards, values, the strip)
	get the TextSize that fits their box (fitText). LEVEL UP! pops by Size, not by a UIScale (UiScale's FitLine sizes
	a label from its parent's AbsoluteSize, which an ancestor UIScale inflates). The cards pop on a UIScale (cheap;
	on 4K, where names are BigText, their text runs a little ahead of the card during the 0.3 s pop).

	The screen shows with no UiScreens transition, so every transparency is written here: each part's authored
	transparencies are captured once at bind time and alpha 0..1 goes on top. Render is pure in time. The binder
	never clones template parts; it only adds UIScales ("Top5Seq", on the cards) at bind time.

	API (MatchHud/RoundEnd):
	  Top5PlayersScreen.new(gui, onLobby?) -> Top5PlayersScreen     binds the UiScreens clone; everything hidden
	  :Prepare({ Entries, NameOf, LocalId?, Colors, Describe? })    Describe: (specs) default Accolades.describe
	  :GetCardPoints() -> { Vector2 }    per rank 1..#Entries, GUI (AbsolutePosition) space: where that player's feet
	                                     go, FeetGap design px (scaled like the screen) above the top of the card's
	                                     top-most part (the award); the rest pose, also mid-pop
	  :Render(l, reduced, xp?)           xp = { Xp?, Coins?, LeveledUp? }; nil hides the strip
	  :GetButtons() -> { GuiButton }     { LobbyBtn } when the template has one
	  :Reset()  :Inspect()  :Destroy()
	Owner: match end build, helper D, 2026-10-09.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local MatchEndConfig = require(ReplicatedStorage.Shared.Config.MatchEndConfig)
local Format = require(script.Parent.Parent.Parent.ViewModels.Format)
local JudgeScreen = require(script.Parent.Parent.Parent.Widgets.JudgeScreen)
local ResultsTimeline = require(script.Parent.Parent.Models.ResultsTimeline)
local Ui = require(script.Parent.Parent.Ui)
local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)
local UiScale = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiScale)

-- The fields of a Showcase entry (Types.Match ShowcaseEntry, CONTRACT.md §2) this screen reads.
export type Entry = {
	CombatantId: number,
	TeamId: number,
	Rank: number?,
	Score: number,
	Kills: number,
	Deaths: number,
	Assists: number,
	Awards: { string },
	AwardValues: { number },
	DisplayName: string?,
}

export type Describe = (id: string, value: number) -> (string, string)

export type PrepareInfo = {
	Entries: { Entry },
	NameOf: (combatantId: number) -> string,
	LocalId: number?,
	Colors: { [number]: Color3 },
	Describe: Describe?, -- (specs) default: Shared.Modes.Accolades.describe
}

export type XpInfo = { Xp: number?, Coins: number?, LeveledUp: boolean? }

export type Award = { Title: string, Reason: string }

-- A part's authored transparencies (captured once) and its current alpha (0 hidden .. 1 authored).
type FadeEntry = { Instance: Instance, Property: string, Base: number }
type FadeGroup = { Entries: { FadeEntry }, Alpha: number }

-- A text frame that scales by Size (its authored Size kept); a label fitted on big screens.
type Sized = { Frame: GuiObject, Base: UDim2, Scale: number }
type Fit = { Label: TextLabel, Key: string, Size: number }

type PlaceView = {
	Index: number,
	Frame: GuiObject,
	Scale: UIScale,
	Group: FadeGroup, -- the card, except the award's reason
	Name: GuiObject?,
	NameColor: Color3?, -- authored
	Rank: GuiObject?,
	Values: { GuiObject? }, -- Score, Kills, Assists, Deaths
	Award: GuiObject?,
	AwardTitle: GuiObject?,
	AwardReason: GuiObject?,
	ReasonGroup: FadeGroup,
	You: GuiObject?,
	Entry: Entry?,
	Stats: { number }, -- Score, Kills, Assists, Deaths
	Awards: { Award },
	Roll: { string },
	IsYou: boolean,
}

type Fields = {
	_gui: ScreenGui,
	_root: Instance,
	_designWidth: number,
	_designHeight: number,
	_places: { PlaceView },
	_count: number,
	_lobby: GuiButton?,
	_lobbyGroup: FadeGroup,
	_onLobby: (() -> ())?,
	_xp: GuiObject?,
	_xpGroup: FadeGroup,
	_level: GuiObject?,
	_levelGroup: FadeGroup,
	_levelSized: Sized?,
	_fits: { Fit },
	_added: { Instance },
	_connections: { any },
	_l: number?,
	_reduced: boolean,
	_destroyed: boolean,
}

local Top5PlayersScreen = {}
Top5PlayersScreen.__index = Top5PlayersScreen

export type Top5PlayersScreen = typeof(setmetatable({} :: Fields, Top5PlayersScreen))

local PLACES = 5
local ORDINALS = { "1st", "2nd", "3rd", "4th", "5th" }
local SCALE_NAME = "Top5Seq"
local CARD_FROM, CARD_PEAK = 0.6, 1.06 -- the card pop (popCurve)
local CARD_FADE = 0.08 -- a card is fully opaque this soon after it starts popping
local LEVEL_FROM, LEVEL_PEAK, LEVEL_POP, LEVEL_FADE = 1.4, 0.92, 0.35, 0.12
local YOU_TINT = 0.3 -- the viewer's name: their ink, this far toward white (reads on the dark outline)
local BIG_TEXT = "BigText" -- UiScale's UIScale on a label over 100 px
local MAX_TEXT = 100
local FIT_FAMILY = "FredokaOne" -- TextService:GetTextSize takes an Enum.Font
local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromRGB(255, 206, 46) -- the YOU sticker without a team ink
local ROW_NAMES = { "ScoreRow", "KillsRow", "AssistsRow", "DeathsRow" }

Top5PlayersScreen.Beats = table.freeze({
	CardFrom = CARD_FROM,
	CardPeak = CARD_PEAK,
	CardFade = CARD_FADE,
	LevelPop = LEVEL_POP,
	LevelFade = LEVEL_FADE,
})

------------------------------------------------------------------------------------------------
-- Timing (pure)
------------------------------------------------------------------------------------------------

local function progress(t: number, start: number, duration: number): number
	if t ~= t then
		return 0
	end
	if duration <= 0 then
		return if t >= start then 1 else 0
	end
	return math.clamp((t - start) / duration, 0, 1)
end

local function outCubic(u: number): number
	local v = 1 - u
	return 1 - v * v * v
end

-- When card `rank` of `count` starts popping (l): #count first, #1 last.
function Top5PlayersScreen.popAt(rank: number, count: number): number
	local beats = MatchEndConfig.Top5
	return beats.CardsAt + beats.CardStagger * math.max(0, count - rank)
end

-- When the award of a card that pops at `popAt` lands (the roll's end; reduced motion: no roll).
function Top5PlayersScreen.landAt(popAt: number, reduced: boolean?): number
	return popAt + (if reduced then 0 else MatchEndConfig.Awards.RollSeconds)
end

-- When the XP count ends and "LEVEL UP!" appears (l).
function Top5PlayersScreen.levelAt(): number
	return MatchEndConfig.Top5.ButtonsAt + ResultsTimeline.Beats.XpCount
end

-- How many titles one roll shows.
function Top5PlayersScreen.rollLength(): number
	local awards = MatchEndConfig.Awards
	return math.max(1, math.ceil(awards.RollSeconds / math.max(awards.RollStep, 1e-3) - 1e-6))
end

-- The value shown at count progress u (0..1).
function Top5PlayersScreen.countAt(value: number, u: number): number
	return math.floor(value * outCubic(math.clamp(u, 0, 1)) + 0.5)
end

-- "+120 XP  +40 COINS" at count progress u ("" with nothing to show).
function Top5PlayersScreen.xpText(xp: XpInfo, u: number): string
	local parts: { string } = {}
	local gained = xp.Xp
	if type(gained) == "number" and gained == gained then
		table.insert(parts, "+" .. Format.thousands(Top5PlayersScreen.countAt(math.max(0, gained), u)) .. " XP")
	end
	local coins = xp.Coins
	if type(coins) == "number" and coins == coins and coins > 0 then
		table.insert(parts, "+" .. Format.thousands(Top5PlayersScreen.countAt(coins, u)) .. " COINS")
	end
	return table.concat(parts, "  ")
end

-- The titles a roll flashes through before landing on `final`: picked from `pool` (never `final`, no title twice
-- in a row), the same for the same seed.
function Top5PlayersScreen.rollTitles(pool: { string }, final: string, count: number, seed: number): { string }
	local candidates: { string } = {}
	local seen: { [string]: boolean } = {}
	for _, title in pool do
		if title ~= "" and title ~= final and not seen[title] then
			seen[title] = true
			table.insert(candidates, title)
		end
	end
	local list: { string } = {}
	if #candidates == 0 then
		return list
	end
	local state = math.floor(seed) % 2147483647
	if state <= 0 then
		state += 2147483646
	end
	local last: number? = nil
	for _ = 1, count do
		state = (state * 48271) % 2147483647
		local pick = state % #candidates + 1
		if pick == last and #candidates > 1 then
			pick = pick % #candidates + 1
		end
		table.insert(list, candidates[pick])
		last = pick
	end
	return list
end

-- The award a card shows at l: title, reason and whether the reason shows (it hides while the title rolls).
function Top5PlayersScreen.awardAt(
	awards: { Award },
	roll: { string },
	l: number,
	popAt: number,
	reduced: boolean?
): (string, string, boolean)
	local first = awards[1]
	if first == nil then
		return "", "", false
	end
	local landAt = Top5PlayersScreen.landAt(popAt, reduced)
	if l < landAt then
		if l < popAt or #roll == 0 then
			return first.Title, first.Reason, true -- not in yet (hidden), or nothing to roll through
		end
		local step = math.floor((l - popAt) / math.max(MatchEndConfig.Awards.RollStep, 1e-3))
		return roll[step % #roll + 1], "", false
	end
	if #awards == 1 then
		return first.Title, first.Reason, true
	end
	local cut = math.floor((l - landAt) / math.max(MatchEndConfig.Awards.CycleSeconds, 1e-3))
	local item = awards[cut % #awards + 1]
	return item.Title, item.Reason, true
end

------------------------------------------------------------------------------------------------
-- Fade groups
------------------------------------------------------------------------------------------------

local function record(group: FadeGroup, instance: Instance, property: string, value: number)
	if value >= 1 then
		return -- invisible as authored: nothing to fade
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

-- Every part under `roots`, except the subtrees in `exclude`.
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

local function setAlpha(group: FadeGroup, alpha: number, force: boolean?)
	local value = if alpha ~= alpha then 0 else math.clamp(alpha, 0, 1)
	if not force and group.Alpha == value then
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

local function setScale(scale: UIScale?, value: number)
	if scale ~= nil and scale.Scale ~= value then
		scale.Scale = value
	end
end

local function setVisible(object: GuiObject?, visible: boolean)
	if object ~= nil and object.Visible ~= visible then
		object.Visible = visible
	end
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

-- The TextSize that fits a BigText label's text into its box (nil: not a BigText label, or no layout yet).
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
	-- the box in TextSize-100 units: UiScale.fitLine makes its unscaled height exactly 100 px (any UIScale above
	-- keeps the ratio)
	local box = MAX_TEXT * size.X / size.Y
	local key = label.Text .. "|" .. math.floor(box + 0.5)
	if fit.Key ~= key then
		fit.Key = key
		local function width(textSize: number): number
			return TextService:GetTextSize(label.Text, textSize, Enum.Font.FredokaOne, Vector2.new(1e5, 1e5)).X
		end
		local full = width(MAX_TEXT)
		local fitted = if full > box then math.max(1, math.floor(MAX_TEXT * box / full)) else MAX_TEXT
		while fitted > 1 and fitted < MAX_TEXT and width(fitted) > box do
			fitted -= 1 -- glyph widths don't scale exactly with the size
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

-- The labels of the text frames under `frames` (Frame { Shadow, Text }) as fits.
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

local function scaleFor(part: GuiObject, added: { Instance }): UIScale
	local had = part:FindFirstChild(SCALE_NAME)
	local scale = Ui.scaleOf(part, SCALE_NAME)
	if had == nil then
		scale.Archivable = false
		table.insert(added, scale)
	end
	return scale
end

local function placeView(frame: GuiObject, index: number, added: { Instance }): PlaceView
	local panel = Ui.find(frame, "Stats.Panel")
	local values: { GuiObject? } = {}
	for slot, row in ROW_NAMES do
		values[slot] = Ui.gui(panel, row .. ".Value")
	end
	local reason = Ui.gui(frame, "Award.Reason")
	local nameLabel = Ui.textLabel(Ui.find(frame, "PlayerName"))
	return {
		Index = index,
		Frame = frame,
		Scale = scaleFor(frame, added),
		Group = fadeGroup({ frame }, { reason }),
		Name = Ui.gui(frame, "PlayerName"),
		NameColor = if nameLabel ~= nil then nameLabel.TextColor3 else nil,
		Rank = Ui.gui(frame, "Rank"),
		Values = values,
		Award = Ui.gui(frame, "Award"),
		AwardTitle = Ui.gui(frame, "Award.Title"),
		AwardReason = reason,
		ReasonGroup = fadeGroup({ reason }),
		You = Ui.gui(frame, "YouTag"),
		Entry = nil,
		Stats = { 0, 0, 0, 0 },
		Awards = {},
		Roll = {},
		IsYou = false,
	}
end

function Top5PlayersScreen.new(gui: ScreenGui, onLobby: (() -> ())?): Top5PlayersScreen
	local root = gui:FindFirstChild("Screen") or gui
	local added: { Instance } = {}
	local places: { PlaceView } = {}
	for index = 1, PLACES do
		local frame = Ui.gui(root, "Place" .. index)
		if frame == nil then
			break -- ranks past a missing card are not shown
		end
		table.insert(places, placeView(frame, index, added))
	end
	local lobbyFound = Ui.find(root, "LobbyBtn")
	local lobby: GuiButton? = if lobbyFound ~= nil and lobbyFound:IsA("GuiButton") then lobbyFound else nil
	local xp = Ui.gui(root, "XpStrip")
	local level = Ui.gui(xp, "LevelUp")
	local width = gui:GetAttribute("DesignWidth")
	local height = gui:GetAttribute("DesignHeight")
	local fields: Fields = {
		_gui = gui,
		_root = root,
		_designWidth = if type(width) == "number" and width > 0 then width else 1920,
		_designHeight = if type(height) == "number" and height > 0 then height else 1080,
		_places = places,
		_count = 0,
		_lobby = lobby,
		_lobbyGroup = fadeGroup({ lobby }),
		_onLobby = onLobby,
		_xp = xp,
		_xpGroup = fadeGroup({ xp }, { level }),
		_level = level,
		_levelGroup = fadeGroup({ level }),
		_levelSized = sized(level),
		_fits = {},
		_added = added,
		_connections = {},
		_l = nil,
		_reduced = false,
		_destroyed = false,
	}
	local self = setmetatable(fields, Top5PlayersScreen)
	-- the labels whose words change; UiScale re-fits a FitLine label when its parent's size changes (TextSize back
	-- to 100): fit it again
	for _, place in places do
		fitsOf({ place.Name, place.AwardTitle, place.AwardReason, place.Values[1], place.Values[2], place.Values[3], place.Values[4] }, self._fits)
	end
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
	self:Reset()
	return self
end

function Top5PlayersScreen.GetButtons(self: Top5PlayersScreen): { GuiButton }
	return if self._lobby ~= nil then { self._lobby :: GuiButton } else {}
end

------------------------------------------------------------------------------------------------
-- Content
------------------------------------------------------------------------------------------------

-- Shared.Modes.Accolades (helper A), found when it exists (nil before it is in the place).
local function accolades(): any
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local modes = if shared ~= nil then shared:FindFirstChild("Modes") else nil
	local module = if modes ~= nil then modes:FindFirstChild("Accolades") else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module)
	return if ok and type(result) == "table" then result else nil
end

local function describerOf(info: PrepareInfo, module: any): Describe
	if info.Describe ~= nil then
		return info.Describe
	end
	if module ~= nil and type(module.describe) == "function" then
		return module.describe
	end
	return function(id: string, _value: number): (string, string)
		return id, "" -- no Accolades module: the id itself
	end
end

local function awardsOf(entry: Entry, describe: Describe): { Award }
	local list: { Award } = {}
	local ids = if type(entry.Awards) == "table" then entry.Awards else {}
	local values = if type(entry.AwardValues) == "table" then entry.AwardValues else {}
	for slot, id in ids do
		local value = values[slot]
		local ok, title, reason = pcall(describe, id, if type(value) == "number" then value else 0)
		if ok and type(title) == "string" and title ~= "" then
			table.insert(list, { Title = title, Reason = if type(reason) == "string" then reason else "" })
		end
	end
	return list
end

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

local function number(value: any): number
	return if type(value) == "number" and value == value then math.max(0, value) else 0
end

function Top5PlayersScreen.Prepare(self: Top5PlayersScreen, info: PrepareInfo)
	local entries: { Entry } = if type(info.Entries) == "table" then info.Entries else {}
	local count = math.min(#entries, #self._places)
	self._count = count
	local module = accolades()
	local describe = describerOf(info, module)
	local colors = if type(info.Colors) == "table" then info.Colors else {}
	-- the titles a roll flashes through: the award list's, and every shown award
	local pool: { string } = {}
	if module ~= nil and type(module.List) == "table" then
		for _, item in module.List do
			if type(item) == "table" and type(item.Title) == "string" then
				table.insert(pool, item.Title)
			end
		end
	end
	local lists: { { Award } } = {}
	for index = 1, count do
		lists[index] = awardsOf(entries[index], describe)
		for _, award in lists[index] do
			table.insert(pool, award.Title)
		end
	end
	for index, place in self._places do
		local entry = if index <= count then entries[index] else nil
		place.Entry = entry
		setVisible(place.Frame, entry ~= nil)
		if entry == nil then
			place.Awards = {}
			place.Roll = {}
			place.IsYou = false
			continue
		end
		Ui.setText(place.Name, nameFor(info, entry))
		Ui.setText(place.Rank, ORDINALS[index] or tostring(index))
		place.Stats = { number(entry.Score), number(entry.Kills), number(entry.Assists), number(entry.Deaths) }
		for slot, value in place.Stats do
			Ui.setText(place.Values[slot], Format.thousands(value))
		end
		-- awards (first = best) and the roll before the first lands
		local awards = lists[index]
		place.Awards = awards
		local first = awards[1]
		place.Roll = if first ~= nil
			then Top5PlayersScreen.rollTitles(pool, first.Title, Top5PlayersScreen.rollLength(), index * 7919 + math.floor(number(entry.CombatantId)))
			else {}
		setVisible(place.Award, first ~= nil)
		Ui.setText(place.AwardTitle, if first ~= nil then first.Title else "")
		Ui.setText(place.AwardReason, if first ~= nil then first.Reason else "")
		-- YOU: the name in the viewer's ink, and the sticker
		local isYou = info.LocalId ~= nil and entry.CombatantId == info.LocalId
		place.IsYou = isYou
		local ink: Color3? = colors[entry.TeamId]
		local authored = place.NameColor
		if isYou and ink ~= nil then
			Ui.setTextColor(place.Name, (ink :: Color3):Lerp(WHITE, YOU_TINT))
		elseif authored ~= nil then
			Ui.setTextColor(place.Name, authored)
		end
		local you = place.You
		if you ~= nil then
			setVisible(you, isYou)
			if isYou then
				local back = ink or GOLD
				you.BackgroundColor3 = back
				Ui.setTextColor(you, JudgeScreen.textOn(back))
			end
		end
	end
	for _, fit in self._fits do
		applyFit(fit)
	end
end

------------------------------------------------------------------------------------------------
-- Layout
------------------------------------------------------------------------------------------------

-- Where each ranked player's feet go (GUI coordinates), from the cards' rest layout.
function Top5PlayersScreen.GetCardPoints(self: Top5PlayersScreen): { Vector2 }
	local points: { Vector2 } = {}
	local root = self._root
	local size = if root:IsA("GuiBase2d") then root.AbsoluteSize else self._gui.AbsoluteSize
	local gap = MatchEndConfig.Top5.FeetGap * UiScale.factor(size, self._designWidth, self._designHeight)
	for index = 1, self._count do
		local place = self._places[index]
		local frame = place.Frame
		-- a pop UIScale scales the card about its anchor: undo it (the rest pose, even mid-pop)
		local scale = place.Scale.Scale
		local s = if scale > 0 then scale else 1
		local position, extent = frame.AbsolutePosition, frame.AbsoluteSize
		local anchor = position + extent * frame.AnchorPoint
		local top = math.huge
		for _, child in frame:GetChildren() do
			if child:IsA("GuiObject") and child.Visible then
				top = math.min(top, child.AbsolutePosition.Y)
			end
		end
		if top == math.huge then
			top = position.Y
		end
		local centreX = position.X + extent.X * 0.5
		table.insert(points, Vector2.new(anchor.X + (centreX - anchor.X) / s, anchor.Y + (top - anchor.Y) / s - gap))
	end
	return points
end

------------------------------------------------------------------------------------------------
-- Frames
------------------------------------------------------------------------------------------------

local function hideLobby(self: Top5PlayersScreen)
	setAlpha(self._lobbyGroup, 0, true)
	local lobby = self._lobby
	if lobby ~= nil then
		if GuiService.SelectedObject == lobby then
			GuiService.SelectedObject = nil
		end
		lobby.Visible = false
	end
end

-- Everything hidden and at rest (the screen can stay enabled: nothing shows, nothing is clickable).
function Top5PlayersScreen.Reset(self: Top5PlayersScreen)
	self._l = nil
	for _, place in self._places do
		setAlpha(place.Group, 0, true)
		setAlpha(place.ReasonGroup, 0, true)
		setScale(place.Scale, 1)
	end
	setAlpha(self._xpGroup, 0, true)
	setAlpha(self._levelGroup, 0, true)
	setSized(self._levelSized, 1)
	setVisible(self._xp, false)
	hideLobby(self)
end

function Top5PlayersScreen.Render(self: Top5PlayersScreen, l: number, reduced: boolean, xp: XpInfo?)
	if self._destroyed then
		return
	end
	local beats = MatchEndConfig.Top5
	local still = reduced == true
	self._l = l
	self._reduced = still
	local count = self._count
	-- the cards: #count first … #1 last
	for index, place in self._places do
		if index > count or place.Entry == nil then
			continue
		end
		local popAt = Top5PlayersScreen.popAt(index, count)
		local popU = progress(l, popAt, beats.CardPop)
		local alpha = if still then popU else progress(l, popAt, CARD_FADE)
		setAlpha(place.Group, alpha)
		setScale(place.Scale, if still or l < popAt then 1 else ResultsTimeline.popCurve(popU, CARD_FROM, CARD_PEAK))
		local countU = progress(l, popAt, beats.CountUp)
		for slot, value in place.Stats do
			Ui.setText(place.Values[slot], Format.thousands(Top5PlayersScreen.countAt(value, countU)))
		end
		local title, reason, reasonShown = Top5PlayersScreen.awardAt(place.Awards, place.Roll, l, popAt, still)
		Ui.setText(place.AwardTitle, title)
		Ui.setText(place.AwardReason, reason)
		setAlpha(place.ReasonGroup, if reasonShown then alpha else 0)
	end
	local fadeIn = progress(l, beats.ButtonsAt, ResultsTimeline.Beats.XpFade)
	-- the XP strip: counts from 0 over XpCount; LEVEL UP! at its end
	local strip = self._xp
	if strip ~= nil then
		local text = if xp ~= nil then Top5PlayersScreen.xpText(xp, progress(l, beats.ButtonsAt, ResultsTimeline.Beats.XpCount)) else ""
		local leveled = xp ~= nil and xp.LeveledUp == true
		local shown = xp ~= nil and (text ~= "" or leveled)
		setVisible(strip, shown)
		setAlpha(self._xpGroup, if shown then fadeIn else 0)
		Ui.setText(strip, text)
		local levelAt = Top5PlayersScreen.levelAt()
		local levelU = progress(l, levelAt, LEVEL_POP)
		if shown and leveled then
			setAlpha(self._levelGroup, progress(l, levelAt, if still then LEVEL_POP else LEVEL_FADE))
			setSized(self._levelSized, if still or l < levelAt then 1 else ResultsTimeline.popCurve(levelU, LEVEL_FROM, LEVEL_PEAK))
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
	for _, fit in self._fits do
		applyFit(fit)
	end
end

function Top5PlayersScreen.Inspect(self: Top5PlayersScreen): { [string]: any }
	local places = {}
	for index, place in self._places do
		places[index] = {
			Shown = place.Frame.Visible,
			Alpha = place.Group.Alpha,
			Scale = place.Scale.Scale,
			Name = Ui.getText(place.Name),
			Rank = Ui.getText(place.Rank),
			Score = Ui.getText(place.Values[1]),
			Kills = Ui.getText(place.Values[2]),
			Assists = Ui.getText(place.Values[3]),
			Deaths = Ui.getText(place.Values[4]),
			Award = Ui.getText(place.AwardTitle),
			Reason = Ui.getText(place.AwardReason),
			ReasonAlpha = place.ReasonGroup.Alpha,
			Awards = #place.Awards,
			You = place.IsYou,
			YouTag = if place.You ~= nil then (place.You :: GuiObject).Visible else nil,
		}
	end
	local strip = self._xp
	local lobby = self._lobby
	return {
		Built = #self._places == PLACES,
		Count = self._count,
		L = self._l,
		Reduced = self._reduced,
		Places = places,
		Xp = if strip ~= nil and (strip :: GuiObject).Visible then Ui.getText(strip) else nil,
		XpAlpha = self._xpGroup.Alpha,
		LevelUp = self._levelGroup.Alpha,
		LevelScale = if self._levelSized ~= nil then (self._levelSized :: Sized).Scale else nil,
		Lobby = if lobby ~= nil then (lobby :: GuiButton).Visible else nil,
		LobbyAlpha = self._lobbyGroup.Alpha,
	}
end

-- The authored look back (alpha 1, scales 1), the added instances removed, LOBBY disconnected.
function Top5PlayersScreen.Destroy(self: Top5PlayersScreen)
	if self._destroyed then
		return
	end
	self._destroyed = true
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	for _, place in self._places do
		setAlpha(place.Group, 1, true)
		setAlpha(place.ReasonGroup, 1, true)
		local authored = place.NameColor
		if authored ~= nil then
			Ui.setTextColor(place.Name, authored)
		end
	end
	setAlpha(self._xpGroup, 1, true)
	setAlpha(self._levelGroup, 1, true)
	setSized(self._levelSized, 1)
	setAlpha(self._lobbyGroup, 1, true)
	for _, item in self._added do
		item:Destroy()
	end
	table.clear(self._added)
end

return Top5PlayersScreen
