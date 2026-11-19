--!strict
--[[
	StatsCard — the weapon stats card (Figma Group 365, a screen's "StatsCard.Panel"), shared by the weapon shop
	(Screens/WeaponShopScreen) and the weapon showroom's showcase HUD (Screens/GunPreviewScreen), so the two cards
	can never disagree (weapon showroom, user request 2026-10-08; PLAN §§6, 8). Factored out of WeaponShopScreen,
	whose card it fills exactly as before.

	The card's parts, by name under the Panel:
	  Title                    the name (a designer label pair); its box follows the text's width (90 % at most)
	  KillsChip > Value|Counter  the chip: hidden when its text is ""; it grows with its text, keeping its padding
	  Stat1-6 > Label, Value|Counter   the six WeaponStats rows (the shop's import names the numbers "Value", the
	                           showroom's "Counter": both work)
	  Chart > Shot1-10 > Bar (> Gloss), Value|Counter   the Spread Per Shot bars, each with its number on top
	  StatsCard.new(panel, { Stats }) -> Card
	  card:Paint({ ItemId, Title?, Chip? }, { Animate?, Intro? }?)
	      Animate: the numbers tween from what the card shows to the new values and the bars grow or shrink
	      (0.3 s); Intro: the rows fade in top to bottom (0.05 s apart), the numbers count up from 0 (0.35 s) and
	      the bars grow from the baseline one after another (0.04 s apart), their numbers popping in on top.
	      Without options the card is written at once (the shop).
	  card:Step(dt)             advances the animations (the binder's frame step; specs step a fixed clock)
	  card:Finish()             jumps every animation to its end
	  card:IsAnimating() -> boolean      card:Inspect() -> { Title, Chip, Stats, Spread }      card:Destroy()
	Pure helpers: StatsCard.valuePart(parent), StatsCard.lerpText(from, to, alpha), StatsCard.textWidth(text),
	StatsCard.textFit(label) / StatsCard.fitWidth(fit, text, maxWidth) (the shop's list headers use them too).
]]

local TextService = game:GetService("TextService")

local Common = require(script.Parent.Common)
local WeaponStats = require(script.Parent.WeaponStats)

export type Paint = {
	ItemId: string?,
	Title: string?, -- default: the item's name in upper case ("" without an item)
	Chip: string?, -- the chip's text ("" or nil hides the chip)
	Catalog: { [string]: any }?, -- item names (ItemCatalog.Items) for the default title
}

export type PaintOptions = {
	Animate: boolean?, -- tween from the shown numbers / bars to the new ones
	Intro: boolean?, -- the opening: rows fade in, numbers count up from 0, bars grow from the baseline
}

export type Options = {
	Stats: WeaponStats.Configs,
}

export type TextFit = { Target: GuiObject, Width: number, Measure: number }

export type Card = {
	Panel: Instance?,
	Paint: (self: Card, paint: Paint, options: PaintOptions?) -> (),
	Step: (self: Card, dt: number) -> (),
	Finish: (self: Card) -> (),
	IsAnimating: (self: Card) -> boolean,
	Inspect: (self: Card) -> { [string]: any },
	Destroy: (self: Card) -> (),
}

-- The Spread Per Shot chart's measures in Chart units (fractions of its height), read from the screen.
type ChartMeasures = {
	Bottom: number, -- the bars stand on this line
	Label: number, -- a number's height
	Gap: number, -- between a number and its bar
	MaxBar: number, -- a full bar (WeaponStats.ChartMax)
	MinBar: number,
	GlossInset: number, -- a bar's height minus its gloss stripe's
}

type Fade = { Instance: Instance, Property: string, Base: number }

type Anim = {
	Delay: number,
	Duration: number,
	Elapsed: number,
	Apply: (alpha: number) -> (),
}

local StatsCard = {}

StatsCard.Timing = table.freeze({
	CountUp = 0.35, -- intro: a number counts up from 0
	Switch = 0.3, -- another item: numbers and bars tween to the new values
	RowStagger = 0.05, -- intro: rows fade in top to bottom
	RowFade = 0.2,
	BarStagger = 0.04, -- intro: bars grow one after another
	BarGrow = 0.3,
	NumberPop = 0.18,
})

local NONE = "—"

local function guiChild(parent: Instance?, name: string): GuiObject?
	local found = if parent ~= nil then parent:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("GuiObject") then found else nil
end

local function mark(instance: Instance): Instance
	instance:SetAttribute(Common.RuntimeAttribute, true)
	return instance
end

-- A row's / column's number: "Value" (the shop's import) or "Counter" (the showroom's).
function StatsCard.valuePart(parent: Instance?): GuiObject?
	return guiChild(parent, "Value") or guiChild(parent, "Counter")
end

-- Width of a one-line FredokaOne text (any unit; only ratios between two texts are used).
function StatsCard.textWidth(text: string): number
	local ok, bounds = pcall(function(): Vector2
		return TextService:GetTextSize(text, 100, Enum.Font.FredokaOne, Vector2.new(100000, 1000))
	end)
	if ok and bounds.X > 0 then
		return bounds.X
	end
	return math.max(#text, 1) * 55
end

-- Resizes a designer label's box for `text` the way its authored text fills it (centre and height kept).
function StatsCard.textFit(target: GuiObject?): TextFit?
	if target == nil then
		return nil
	end
	local authored = Common.labelText(target)
	if authored == nil or authored == "" then
		return nil
	end
	return { Target = target, Width = target.Size.X.Scale, Measure = StatsCard.textWidth(authored) }
end

-- Returns the new width (of its parent), at most `maxWidth`.
function StatsCard.fitWidth(fit: TextFit, text: string, maxWidth: number): number
	local width = math.min(maxWidth, fit.Width * StatsCard.textWidth(text) / fit.Measure)
	local size = fit.Target.Size
	fit.Target.Size = UDim2.new(width, size.X.Offset, size.Y.Scale, size.Y.Offset)
	return width
end

type Token = { Start: number, Finish: number, Value: number, Decimals: number, Fixed: boolean }

local function tokens(text: string): { Token }
	local list: { Token } = {}
	local at = 1
	while true do
		local first, last = string.find(text, "%d+%.?%d*", at)
		if first == nil or last == nil then
			break
		end
		local raw = string.sub(text, first, last)
		if string.sub(raw, -1) == "." then
			raw = string.sub(raw, 1, -2)
			last -= 1
		end
		local dot = string.find(raw, ".", 1, true)
		table.insert(list, {
			Start = first,
			Finish = last,
			Value = tonumber(raw) or 0,
			Decimals = if dot ~= nil then #raw - dot else 0,
			-- "18 x8": the pellet count is a fixed part of the text
			Fixed = first > 1 and string.sub(text, first - 1, first - 1) == "x",
		})
		at = last + 1
	end
	return list
end

--[[
	The text a number counting from `from` to `to` shows at `alpha` (0..1): every number of `to` is interpolated
	from the matching number of `from` (or from 0 when `from` has a different shape), keeping `to`'s words and
	decimals ("30 | 180", "18 x8": the pellet count stays). A text without numbers ("Auto", "—") is `to` at once.
]]
function StatsCard.lerpText(from: string?, to: string, alpha: number): string
	if alpha >= 1 then
		return to
	end
	local targets = tokens(to)
	if #targets == 0 then
		return to
	end
	local sources = if from ~= nil then tokens(from) else {}
	local matched = #sources == #targets
	local parts: { string } = {}
	local at = 1
	local a = math.clamp(alpha, 0, 1)
	for index, token in targets do
		table.insert(parts, string.sub(to, at, token.Start - 1))
		local start = if matched then sources[index].Value else 0
		local value = if token.Fixed then token.Value else start + (token.Value - start) * a
		if token.Decimals > 0 then
			table.insert(parts, string.format("%." .. token.Decimals .. "f", value))
		else
			table.insert(parts, tostring(math.floor(value + 0.5)))
		end
		at = token.Finish + 1
	end
	table.insert(parts, string.sub(to, at))
	return table.concat(parts)
end

local function easeOut(u: number): number
	return 1 - (1 - u) ^ 3
end

local function backOut(u: number): number
	local c = 1.70158
	return 1 + (c + 1) * (u - 1) ^ 3 + c * (u - 1) ^ 2
end

-- The chart's measures from its tallest and shortest designer columns.
local function chartMeasures(chart: Instance?): (ChartMeasures, GuiObject?)
	local m: ChartMeasures = { Bottom = 112 / 152, Label = 16.2 / 152, Gap = 3.4 / 152, MaxBar = 86 / 152, MinBar = 5 / 152, GlossInset = 10 / 152 }
	local tallest: GuiObject? = nil
	local shortest: number? = nil
	for shot = 1, WeaponStats.ChartShots do
		local column = guiChild(chart, "Shot" .. shot)
		local bar = guiChild(column, "Bar")
		if column ~= nil and bar ~= nil then
			if tallest == nil or column.Size.Y.Scale > (tallest :: GuiObject).Size.Y.Scale then
				tallest = column
			end
			local height = bar.Size.Y.Scale * column.Size.Y.Scale
			shortest = if shortest == nil then height else math.min(shortest, height)
		end
	end
	local column = tallest
	local bar = guiChild(column, "Bar")
	local value = StatsCard.valuePart(column)
	if column ~= nil and bar ~= nil and value ~= nil then
		local h = column.Size.Y.Scale
		local top = column.Position.Y.Scale - h / 2
		m.Bottom = top + h
		m.Label = value.Size.Y.Scale * h
		local valueBottom = (value.Position.Y.Scale + value.Size.Y.Scale / 2) * h
		local barTop = (bar.Position.Y.Scale - bar.Size.Y.Scale / 2) * h
		m.Gap = math.max(0, barTop - valueBottom)
		m.MaxBar = math.max(0.05, m.Bottom - top - m.Label - m.Gap)
		local gloss = guiChild(bar, "Gloss")
		if gloss ~= nil then
			m.GlossInset = bar.Size.Y.Scale * h * (1 - gloss.Size.Y.Scale)
		end
	end
	if shortest ~= nil then
		m.MinBar = shortest
	end
	return m, bar
end

-- The authored transparencies of a row (its intro fades from invisible back to them).
local function fadesOf(root: Instance?): { Fade }
	local list: { Fade } = {}
	if root == nil then
		return list
	end
	local function add(instance: Instance, property: string, value: number)
		if value < 1 then
			table.insert(list, { Instance = instance, Property = property, Base = value })
		end
	end
	for _, item in root:GetDescendants() do
		if item:IsA("TextLabel") then
			add(item, "TextTransparency", item.TextTransparency)
		elseif item:IsA("UIStroke") then
			add(item, "Transparency", item.Transparency)
		elseif item:IsA("Frame") then
			add(item, "BackgroundTransparency", item.BackgroundTransparency)
		end
	end
	return list
end

local function applyFade(list: { Fade }, alpha: number)
	for _, fade in list do
		if fade.Instance.Parent ~= nil then
			(fade.Instance :: any)[fade.Property] = fade.Base + (1 - fade.Base) * (1 - alpha)
		end
	end
end

function StatsCard.new(panel: Instance?, options: Options): Card
	local stats = options.Stats
	local title = guiChild(panel, "Title")
	local titleFit = StatsCard.textFit(title)
	local chip = guiChild(panel, "KillsChip")
	local chipLabel = StatsCard.valuePart(chip)
	local chipFit: { Width: number, Label: number, Measure: number }? = nil
	if chip ~= nil and chipLabel ~= nil then
		local authored = Common.labelText(chipLabel)
		if authored ~= nil and authored ~= "" then
			chipFit = { Width = chip.Size.X.Scale, Label = chipLabel.Size.X.Scale, Measure = StatsCard.textWidth(authored) }
		end
	end
	local chart = guiChild(panel, "Chart")
	local chartM, tallBar = chartMeasures(chart)
	local barCorner: UDim? = nil
	local tallCorner = if tallBar ~= nil then tallBar:FindFirstChildOfClass("UICorner") else nil
	if tallCorner ~= nil then
		barCorner = tallCorner.CornerRadius
	end
	local glossSource = guiChild(tallBar, "Gloss")
	for shot = 1, WeaponStats.ChartShots do
		local bar = guiChild(guiChild(chart, "Shot" .. shot), "Bar")
		if bar ~= nil then
			-- every bar gets the gloss stripe and the tall bars' corners (they all change height)
			if guiChild(bar, "Gloss") == nil and glossSource ~= nil then
				mark(glossSource:Clone()).Parent = bar
			end
			local corner = bar:FindFirstChildOfClass("UICorner")
			if corner ~= nil and barCorner ~= nil then
				corner.CornerRadius = barCorner
			end
		end
	end
	-- the rows' authored transparencies (the intro's fades)
	local rowFades: { { Fade } } = {}
	for index = 1, #WeaponStats.Labels do
		rowFades[index] = fadesOf(guiChild(panel, "Stat" .. index))
	end
	-- each number's authored size (the intro pops them from nothing)
	local numberSizes: { [number]: UDim2 } = {}
	for shot = 1, WeaponStats.ChartShots do
		local number = StatsCard.valuePart(guiChild(chart, "Shot" .. shot))
		if number ~= nil then
			numberSizes[shot] = number.Size
		end
	end

	local shownValues: { [number]: string } = {} -- what each row's number says now
	local barHeights: { [number]: number } = {} -- each bar's height now (Chart units)
	local barTexts: { [number]: string } = {}
	local anims: { Anim } = {}
	local self = {} :: Card
	self.Panel = panel

	local function setRowValue(index: number, text: string)
		local stat = guiChild(panel, "Stat" .. index)
		Common.setLabel(StatsCard.valuePart(stat), text)
	end

	-- One column: its bar `barH` high (Chart units) and the number on top; `pop` scales the number (0..1).
	local function placeBar(shot: number, barH: number, text: string, pop: number?)
		local m = chartM
		local column = guiChild(chart, "Shot" .. shot)
		local bar = guiChild(column, "Bar")
		local number = StatsCard.valuePart(column)
		if column == nil or bar == nil then
			return
		end
		local frameH = m.Label + m.Gap + barH
		column.Position = UDim2.new(column.Position.X.Scale, column.Position.X.Offset, m.Bottom - frameH / 2, 0)
		column.Size = UDim2.new(column.Size.X.Scale, column.Size.X.Offset, frameH, 0)
		bar.Size = UDim2.new(bar.Size.X.Scale, bar.Size.X.Offset, barH / frameH, 0)
		bar.Position = UDim2.new(bar.Position.X.Scale, bar.Position.X.Offset, 1 - barH / frameH / 2, 0)
		if number ~= nil then
			local k = if pop ~= nil then pop else 1
			local widthScale = (numberSizes[shot] or number.Size).X.Scale
			number.Size = UDim2.new(widthScale * k, number.Size.X.Offset, m.Label / frameH * k, 0)
			number.Position = UDim2.new(number.Position.X.Scale, number.Position.X.Offset, m.Label / frameH / 2, 0)
			number.Visible = k > 0.01
			Common.setLabel(number, text)
		end
		local gloss = guiChild(bar, "Gloss")
		if gloss ~= nil then
			local glossH = barH - m.GlossInset
			gloss.Visible = glossH > m.MinBar
			if glossH > 0 then
				gloss.Size = UDim2.new(gloss.Size.X.Scale, gloss.Size.X.Offset, glossH / barH, 0)
				gloss.Position = UDim2.new(gloss.Position.X.Scale, gloss.Position.X.Offset, 0.5, 0)
			end
		end
		barHeights[shot] = barH
		barTexts[shot] = text
	end

	local function play(delay: number, duration: number, apply: (alpha: number) -> ())
		apply(0)
		table.insert(anims, { Delay = delay, Duration = math.max(duration, 1e-3), Elapsed = 0, Apply = apply })
	end

	function self.Paint(_self: Card, paint: Paint, paintOptions: PaintOptions?)
		local opts: PaintOptions = paintOptions or {}
		local animate = opts.Animate == true or opts.Intro == true
		local intro = opts.Intro == true
		-- a new paint replaces the running animations (they jump to their end first)
		self:Finish()
		local itemId = paint.ItemId
		local name = paint.Title
		if name == nil then
			name = if itemId ~= nil then string.upper(Common.itemName(itemId, paint.Catalog)) else ""
		end
		local titleText = name :: string
		if titleFit ~= nil and titleText ~= "" then
			StatsCard.fitWidth(titleFit, titleText, 0.9)
		end
		Common.setLabel(title, titleText)
		local chipText = paint.Chip or ""
		Common.setLabel(chipLabel, chipText)
		if chip ~= nil then
			chip.Visible = chipText ~= ""
			local fit = chipFit
			if fit ~= nil and chipLabel ~= nil and chipText ~= "" then
				-- the chip grows with its text, keeping its padding
				local textScale = math.min(0.8, fit.Width * fit.Label * StatsCard.textWidth(chipText) / fit.Measure)
				local width = textScale + fit.Width * (1 - fit.Label)
				chip.Size = UDim2.new(width, 0, chip.Size.Y.Scale, chip.Size.Y.Offset)
				chipLabel.Size = UDim2.new(textScale / width, 0, chipLabel.Size.Y.Scale, chipLabel.Size.Y.Offset)
			end
		end
		-- the six rows
		local rows = if itemId ~= nil then WeaponStats.rows(itemId, stats) else {}
		for index = 1, #WeaponStats.Labels do
			local stat = guiChild(panel, "Stat" .. index)
			if stat == nil then
				continue
			end
			Common.setLabel(stat:FindFirstChild("Label"), WeaponStats.Labels[index])
			local row = rows[index]
			local text = if row ~= nil then row.Value else NONE
			local from = if intro then nil else shownValues[index]
			shownValues[index] = text
			if animate and from ~= text then
				local fades = rowFades[index]
				local rowDelay = if intro then (index - 1) * StatsCard.Timing.RowStagger else 0
				if intro then
					play(rowDelay, StatsCard.Timing.RowFade, function(alpha: number)
						applyFade(fades, alpha)
					end)
				end
				local duration = if intro then StatsCard.Timing.CountUp else StatsCard.Timing.Switch
				play(rowDelay, duration, function(alpha: number)
					setRowValue(index, StatsCard.lerpText(from, text, easeOut(alpha)))
				end)
			else
				setRowValue(index, text)
			end
		end
		-- the chart
		local spread = if itemId ~= nil then WeaponStats.spread(itemId, stats) else {}
		local m = chartM
		for shot = 1, WeaponStats.ChartShots do
			local value = spread[shot] or 0
			local target = math.max(m.MinBar, WeaponStats.barHeight(value) * m.MaxBar)
			local text = WeaponStats.formatNumber(value)
			if not animate then
				placeBar(shot, target, text, nil)
			elseif intro then
				local delay = 0.12 + (shot - 1) * StatsCard.Timing.BarStagger
				play(delay, StatsCard.Timing.BarGrow, function(alpha: number)
					local grown = m.MinBar + (target - m.MinBar) * backOut(alpha)
					local popAt = math.clamp((alpha - 0.45) / 0.55, 0, 1)
					placeBar(shot, math.max(m.MinBar * 0.5, grown), text, backOut(popAt))
				end)
			else
				local from = barHeights[shot] or target
				local fromText = barTexts[shot]
				play(0, StatsCard.Timing.Switch, function(alpha: number)
					local eased = easeOut(alpha)
					placeBar(shot, from + (target - from) * eased, StatsCard.lerpText(fromText, text, eased), nil)
				end)
			end
		end
	end

	function self.Step(_self: Card, dt: number)
		if #anims == 0 then
			return
		end
		local keep: { Anim } = {}
		for _, anim in anims do
			anim.Elapsed += dt
			local t = anim.Elapsed - anim.Delay
			if t < 0 then
				table.insert(keep, anim)
				continue
			end
			local alpha = math.clamp(t / anim.Duration, 0, 1)
			anim.Apply(alpha)
			if alpha < 1 then
				table.insert(keep, anim)
			end
		end
		anims = keep
	end

	function self.Finish(_self: Card)
		local running = anims
		anims = {}
		for _, anim in running do
			anim.Apply(1)
		end
	end

	function self.IsAnimating(_self: Card): boolean
		return #anims > 0
	end

	function self.Inspect(_self: Card): { [string]: any }
		local values: { string } = {}
		for index = 1, #WeaponStats.Labels do
			table.insert(values, Common.labelText(StatsCard.valuePart(guiChild(panel, "Stat" .. index))) or "")
		end
		local spreadText: { string } = {}
		for shot = 1, WeaponStats.ChartShots do
			table.insert(spreadText, Common.labelText(StatsCard.valuePart(guiChild(chart, "Shot" .. shot))) or "")
		end
		return {
			Title = Common.labelText(title),
			Chip = Common.labelText(chipLabel),
			ChipShown = chip ~= nil and chip.Visible,
			Stats = values,
			Spread = spreadText,
			Animating = #anims > 0,
		}
	end

	function self.Destroy(_self: Card)
		self:Finish()
	end

	return self
end

return StatsCard
