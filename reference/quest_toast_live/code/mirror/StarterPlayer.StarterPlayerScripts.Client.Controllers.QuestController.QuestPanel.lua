--!strict
--[[
	QuestPanel — fills the TAB board's Quests panel (LeaderboardQuestsScreen.Screen.Quests: Figma "Leaderbord&Quests"
	668:146, reference/leaderboard_quests_export/README.md) from the profile view's Quests (reference/quests/CONTRACT.md
	§2, PLAN.md §6.2). The UI tweening session owns the rest of the screen, its visibility and the TAB key.

	  Panel.Subtitle         "New quests every week" (PLAN Q10)
	  Panel.Timer            "<QuestWeek.timeLeftText>\nTill reset", counted down with the server's clock, once a second
	                         while the screen shows (the view's ResetsAt; without a view, the current week's reset)
	  Panel.Quest1..3        one row per slot, in slot order (Easy, Medium, Hard):
	    Description          the quest's text (Shadow + Text)
	    Progress.Bar.Fill    width = progress / target, springing to a new value (it shows the move when the panel
	                         next shows); the row pulses once when its progress moved
	    Progress.Bar.Count   "7/25" with thousands commas ("1,250/5,000"); "Done!" when done. Its box is widened and
	                         centred on the bar at bind (the design's box fit only "5/20")
	    Reward               "500 Coins" (the reward's amount and kind); Coin / Sunburst: the coin art for Coins
	  Done look (built here, no Figma design): the bar full and lime, "Done!", a lime check stamp over the reward
	  (QuestDone; a designer "Done" child in the row is used instead when there is one), the band dimmed and the
	  reward greyed. Colours only: the screen's fades restore transparencies, so nothing here writes one.
	  Fewer slots than rows: the unused rows hide. Enabled = false: the whole panel hides. No Quests in the view yet
	  (the server side not there): no rows, the countdown still runs.
	  The week turns while it shows: the rows flip (a pulse each, one after the other) and fill from empty.

		QuestPanel.bind(root) -> Panel?        root: Screen.Quests (or an ancestor holding it); nil without its Panel
		panel:SetData(quests?, serverNow)      the view's Quests table (nil = none)
		panel:Step(dt, serverNow, visible)     springs, pulses and the countdown (nothing moves while hidden)
		panel:Inspect() -> Inspection          panel:Destroy()   (removes what bind built)
		QuestPanel.countText(progress, target, done) / .rewardText(reward) / .fraction(progress, target, done) /
		QuestPanel.timerText(resetsAt, serverNow)   pure

	Owner: weekly quests build, client helper, 2026-10-10.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local QuestDraw = require(ReplicatedStorage.Shared.Quests.QuestDraw)
local QuestWeek = require(ReplicatedStorage.Shared.Quests.QuestWeek)

local QuestPanel = {}

QuestPanel.Subtitle = "New quests every week"
-- (lead, playtest 2026-10-10) a quest text is at most this share of its box's height, so a one-line text ("Win 3
-- rounds") reads the same size as a two-line one instead of growing to fill the box (TextScaled); longer texts
-- still shrink to fit.
QuestPanel.TextSizeRatio = 0.36
-- (lead, playtest 2026-10-10) the imported Subtitle box starts 7 px left of the panel, which clips its first letter
-- once the text is longer than "Pick a landing spot": its left edge is moved to this share of the panel's width,
-- left-aligned like the title.
QuestPanel.SubtitleLeft = 0.04
QuestPanel.TimerSuffix = "Till reset"
QuestPanel.DoneText = "Done!"
QuestPanel.Rows = 3

local SPRING = 13 -- rad/s
local DAMPING = 0.62 -- a little overshoot: the bar "springs forward"
local PULSE_TIME = 0.36
local PULSE_PEAK = 0.05
local FLIP_STAGGER = 0.09 -- the week turns: row after row
local CHECK_NAME = "QuestDone"
local PULSE_NAME = "QuestPulse"
local COUNT_WIDTH = 0.92 -- of the bar

local LIME_FILL = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(222, 255, 120)),
	ColorSequenceKeypoint.new(0.45, Color3.fromRGB(190, 255, 46)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(140, 226, 20)),
})
local LIME = Color3.fromRGB(176, 250, 36)
local INK_DARK = Color3.fromRGB(10, 7, 18)
local BAND_DIM = Color3.fromRGB(0, 0, 0) -- the white band (95 % transparent) turns a shade darker
local ART_DIM = Color3.fromRGB(105, 105, 112)
local TEXT_DIM = Color3.fromRGB(150, 150, 158)

-- Reward kinds: the label's word and whether the coin art shows (PLAN §5.3: only coins have art today).
QuestPanel.RewardArt = table.freeze({
	Coins = table.freeze({ Word = "Coins", Coin = true }),
	Gems = table.freeze({ Word = "Gems", Coin = false }),
	Xp = table.freeze({ Word = "XP", Coin = false }),
	Chest = table.freeze({ Word = "Chest", Coin = false }),
} :: { [string]: { Word: string, Coin: boolean } })

type Row = {
	Frame: GuiObject,
	Band: GuiObject?,
	BandColor: Color3,
	Fill: GuiObject?,
	FillGradient: UIGradient?,
	FillColor: ColorSequence?,
	FillPosition: UDim2,
	FillSize: UDim2,
	Count: TextLabel?,
	Description: Instance?,
	Coin: ImageLabel?,
	CoinColor: Color3,
	Sunburst: ImageLabel?,
	SunburstColor: Color3,
	Reward: Instance?,
	RewardText: TextLabel?,
	RewardColor: Color3,
	Check: GuiObject?,
	BuiltCheck: boolean,
	Pulse: UIScale,
	Value: number, -- the bar's drawn fraction
	Velocity: number,
	Target: number,
	Done: boolean,
	Shown: boolean,
	Signature: string?, -- text + target: the same quest
	Progress: number?,
	PulseAt: number?, -- the pulse starts this long into the next visible steps (seconds), nil = none pending
	PulseAge: number,
	TextShown: string,
	CountShown: string,
	RewardShown: string,
}

export type RowInspection = {
	Visible: boolean,
	Text: string,
	Count: string,
	Reward: string,
	Fill: number,
	Target: number,
	Done: boolean,
	Check: boolean,
	Coin: boolean,
}

export type Inspection = {
	Visible: boolean,
	Subtitle: string,
	Timer: string,
	Mode: string, -- "Quests" | "None" | "Disabled"
	Week: number?,
	Rows: { RowInspection },
}

type Fields = {
	_root: Instance,
	_panel: GuiObject,
	_subtitle: Instance?,
	_timer: TextLabel?,
	_rows: { Row },
	_mode: string,
	_week: number?,
	_resetsAt: number?,
	_timerShown: string,
	_timerSecond: number?,
	_seen: boolean, -- data applied at least once (the first data snaps, later changes spring)
	_built: { Instance },
	_connections: { RBXScriptConnection },
	_restore: { () -> () }, -- puts back what bind changed on the template's own parts
}

local Panel = {}
Panel.__index = Panel

export type Panel = typeof(setmetatable({} :: Fields, Panel))

------------------------------------------------------------------------------------------------
-- Pure helpers
------------------------------------------------------------------------------------------------

local function num(value: any): number?
	return if type(value) == "number" and value == value and math.abs(value) ~= math.huge then value else nil
end

function QuestPanel.fraction(progress: number?, target: number?, done: boolean?): number
	if done then
		return 1
	end
	local t = num(target)
	local p = num(progress)
	if t == nil or t <= 0 or p == nil then
		return 0
	end
	return math.clamp(p / t, 0, 1)
end

function QuestPanel.countText(progress: number?, target: number?, done: boolean?): string
	if done then
		return QuestPanel.DoneText
	end
	local t = math.max(0, math.floor(num(target) or 0))
	local p = math.clamp(math.floor(num(progress) or 0), 0, math.max(t, 0))
	return QuestDraw.commas(p) .. "/" .. QuestDraw.commas(t)
end

function QuestPanel.rewardText(reward: any): string
	if type(reward) ~= "table" then
		return ""
	end
	local kind = if type(reward.Kind) == "string" then reward.Kind else "Coins"
	local art = QuestPanel.RewardArt[kind]
	local word = if art ~= nil then art.Word else kind
	local amount = num(reward.Amount)
	if amount == nil or (kind == "Chest" and amount <= 1) then
		return word
	end
	return QuestDraw.commas(math.max(0, math.floor(amount))) .. " " .. word
end

function QuestPanel.timerText(resetsAt: number, serverNow: number): string
	return QuestWeek.timeLeftText(resetsAt - serverNow) .. "\n" .. QuestPanel.TimerSuffix
end

------------------------------------------------------------------------------------------------
-- Parts
------------------------------------------------------------------------------------------------

local function child(root: Instance?, path: string): Instance?
	local node = root
	for name in string.gmatch(path, "[^%.]+") do
		if node == nil then
			return nil
		end
		node = (node :: Instance):FindFirstChild(name)
	end
	return node
end

local function asGui(node: Instance?): GuiObject?
	return if node ~= nil and node:IsA("GuiObject") then node else nil
end

local function asText(node: Instance?): TextLabel?
	return if node ~= nil and node:IsA("TextLabel") then node else nil
end

local function asImage(node: Instance?): ImageLabel?
	return if node ~= nil and node:IsA("ImageLabel") then node else nil
end

-- Writes a text part: a TextLabel, or a Frame holding "Text" (+ "Shadow") labels.
local function setText(node: Instance?, text: string)
	if node == nil then
		return
	end
	if node:IsA("TextLabel") then
		if node.Text ~= text then
			node.Text = text
		end
		return
	end
	for _, name in { "Text", "Shadow" } do
		local label = node:FindFirstChild(name)
		if label ~= nil and label:IsA("TextLabel") and label.Text ~= text then
			label.Text = text
		end
	end
end

local function getText(node: Instance?): string
	if node == nil then
		return ""
	end
	if node:IsA("TextLabel") then
		return node.Text
	end
	local label = node:FindFirstChild("Text")
	return if label ~= nil and label:IsA("TextLabel") then label.Text else ""
end

-- The UIScale product above `gui` (the screen's scaler): TextSize and UITextSizeConstraint work before it.
local function scaleAbove(gui: Instance): number
	local scale = 1
	local node: Instance? = gui.Parent
	while node ~= nil do
		local ui = node:FindFirstChildOfClass("UIScale")
		if ui ~= nil and ui.Scale > 0 then
			scale *= ui.Scale
		end
		node = node.Parent
	end
	return scale
end

-- Caps a text part's (Text + Shadow) UITextSizeConstraint at TextSizeRatio of its height, kept up to date when the
-- layout changes.
local function capTextSize(self: any, node: Instance?)
	if node == nil then
		return
	end
	for _, name in { "Text", "Shadow" } do
		local label = node:FindFirstChild(name)
		local constraint = if label ~= nil then label:FindFirstChildOfClass("UITextSizeConstraint") else nil
		if label ~= nil and label:IsA("TextLabel") and constraint ~= nil then
			local original = constraint.MaxTextSize
			table.insert(self._restore, function()
				constraint.MaxTextSize = original
			end)
			local function apply()
				local height = label.AbsoluteSize.Y / scaleAbove(label)
				if height > 0 then
					constraint.MaxTextSize = math.max(constraint.MinTextSize, math.floor(height * QuestPanel.TextSizeRatio))
				end
			end
			apply()
			table.insert(self._connections, label:GetPropertyChangedSignal("AbsoluteSize"):Connect(apply))
		end
	end
end

local function setVisible(gui: GuiObject?, visible: boolean)
	if gui ~= nil and gui.Visible ~= visible then
		gui.Visible = visible
	end
end

local function newArm(parent: Instance, name: string, position: UDim2, size: UDim2, rotation: number)
	local arm = Instance.new("Frame")
	arm.Name = name
	arm.AnchorPoint = Vector2.new(0.5, 0.5)
	arm.Position = position
	arm.Size = size
	arm.Rotation = rotation
	arm.BackgroundColor3 = LIME
	arm.BackgroundTransparency = 0
	arm.BorderSizePixel = 0
	arm.ZIndex = 8
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = arm
	local stroke = Instance.new("UIStroke")
	stroke.Color = INK_DARK
	stroke.Thickness = 2.5
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke:SetAttribute("BaseThickness", 2.5) -- UiScale scales it with the screen
	stroke.Parent = arm
	arm.Parent = parent
end

-- The done stamp: a lime check mark over the reward coin (two rounded arms), tilted like a stamp.
local function buildCheck(row: GuiObject, coin: GuiObject?): Frame
	local check = Instance.new("Frame")
	check.Name = CHECK_NAME
	check.AnchorPoint = Vector2.new(0.5, 0.5)
	local at = if coin ~= nil then coin.Position else UDim2.fromScale(0.82, 0.5)
	check.Position = UDim2.new(at.X.Scale + 0.01, at.X.Offset, at.Y.Scale - 0.06, at.Y.Offset)
	check.Size = UDim2.fromScale(0.2, 0.62)
	check.Rotation = -8
	check.BackgroundTransparency = 1
	check.ZIndex = 8
	check.Visible = false
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.Parent = check
	-- short arm (0.15, 0.55) -> (0.42, 0.82); long arm (0.36, 0.84) -> (0.88, 0.2)
	newArm(check, "Short", UDim2.fromScale(0.285, 0.685), UDim2.fromScale(0.42, 0.17), 45)
	newArm(check, "Long", UDim2.fromScale(0.62, 0.52), UDim2.fromScale(0.86, 0.17), -51)
	check.Parent = row
	return check
end

local function bindRow(self: Panel, frame: GuiObject): Row
	local fill = asGui(child(frame, "Progress.Bar.Fill"))
	local gradient = if fill ~= nil then fill:FindFirstChildOfClass("UIGradient") else nil
	local band = asGui(child(frame, "Band"))
	local coin = asImage(child(frame, "Coin"))
	local sunburst = asImage(child(frame, "Sunburst"))
	local reward = child(frame, "Reward")
	local rewardText = asText(child(reward, "Text")) or asText(reward)
	local count = asText(child(frame, "Progress.Bar.Count"))
	if count ~= nil then
		-- live values ("1,250/5,000"): a box across the bar, the text centred on it
		local size = UDim2.new(COUNT_WIDTH, 0, count.Size.Y.Scale, count.Size.Y.Offset)
		count.Size = size
		count.Position = UDim2.new(0.5, 0, count.Position.Y.Scale, count.Position.Y.Offset)
		count.TextXAlignment = Enum.TextXAlignment.Center
		if count:GetAttribute("BaseSize") ~= nil then
			count:SetAttribute("BaseSize", size) -- UiScale's FitLine keeps the new box
		end
	end
	local designed = asGui(frame:FindFirstChild("Done"))
	local check: GuiObject? = designed
	local built = false
	if check == nil then
		check = buildCheck(frame, coin)
		built = true
		table.insert(self._built, check :: Instance)
	end
	setVisible(check, false)
	local pulse = frame:FindFirstChild(PULSE_NAME)
	if pulse == nil or not pulse:IsA("UIScale") then
		local created = Instance.new("UIScale")
		created.Name = PULSE_NAME
		created.Parent = frame
		pulse = created
		table.insert(self._built, created)
	end
	return {
		Frame = frame,
		Band = band,
		BandColor = if band ~= nil then band.BackgroundColor3 else Color3.new(1, 1, 1),
		Fill = fill,
		FillGradient = gradient,
		FillColor = if gradient ~= nil then gradient.Color else nil,
		FillPosition = if fill ~= nil then fill.Position else UDim2.fromScale(0.5, 0.5),
		FillSize = if fill ~= nil then fill.Size else UDim2.fromScale(1, 1),
		Count = count,
		Description = child(frame, "Description"),
		Coin = coin,
		CoinColor = if coin ~= nil then coin.ImageColor3 else Color3.new(1, 1, 1),
		Sunburst = sunburst,
		SunburstColor = if sunburst ~= nil then sunburst.ImageColor3 else Color3.new(1, 1, 1),
		Reward = reward,
		RewardText = rewardText,
		RewardColor = if rewardText ~= nil then rewardText.TextColor3 else Color3.new(1, 1, 1),
		Check = check,
		BuiltCheck = built,
		Pulse = pulse :: UIScale,
		Value = 0,
		Velocity = 0,
		Target = 0,
		Done = false,
		Shown = frame.Visible,
		Signature = nil,
		Progress = nil,
		PulseAt = nil,
		PulseAge = 0,
		TextShown = getText(child(frame, "Description")),
		CountShown = if count ~= nil then count.Text else "",
		RewardShown = getText(reward),
	}
end

-- The bar at `value` (0..1): Fill keeps its left edge (anchored 0.5, 0.5: the centre moves with the width).
local function drawFill(row: Row, value: number)
	local fill = row.Fill
	if fill == nil then
		return
	end
	local width = math.max(value, 0) * 1 -- of the bar
	local y = row.FillSize.Y
	local size = UDim2.new(width, 0, y.Scale, y.Offset)
	local position = UDim2.new(width / 2, 0, row.FillPosition.Y.Scale, row.FillPosition.Y.Offset)
	if fill.Size ~= size then
		fill.Size = size
	end
	if fill.Position ~= position then
		fill.Position = position
	end
	setVisible(fill, value > 0.004)
end

local function setDone(row: Row, done: boolean)
	row.Done = done
	local gradient = row.FillGradient
	if gradient ~= nil and row.FillColor ~= nil then
		gradient.Color = if done then LIME_FILL else row.FillColor :: ColorSequence
	end
	if row.Band ~= nil then
		(row.Band :: GuiObject).BackgroundColor3 = if done then BAND_DIM else row.BandColor
	end
	if row.Coin ~= nil then
		(row.Coin :: ImageLabel).ImageColor3 = if done then ART_DIM else row.CoinColor
	end
	if row.Sunburst ~= nil then
		(row.Sunburst :: ImageLabel).ImageColor3 = if done then ART_DIM else row.SunburstColor
	end
	if row.RewardText ~= nil then
		(row.RewardText :: TextLabel).TextColor3 = if done then TEXT_DIM else row.RewardColor
	end
	setVisible(row.Check, done)
end

------------------------------------------------------------------------------------------------
-- Panel
------------------------------------------------------------------------------------------------

function QuestPanel.bind(root: Instance): Panel?
	if typeof(root) ~= "Instance" then
		return nil
	end
	local quests: Instance? = root
	if root.Name ~= "Quests" then
		quests = child(root, "Screen.Quests") or root:FindFirstChild("Quests", true)
	end
	local panel = asGui(child(quests, "Panel"))
	if quests == nil or panel == nil then
		return nil
	end
	local fields: Fields = {
		_root = quests :: Instance,
		_panel = panel :: GuiObject,
		_subtitle = child(panel, "Subtitle"),
		_timer = asText(child(panel, "Timer")),
		_rows = {},
		_mode = "None",
		_week = nil,
		_resetsAt = nil,
		_timerShown = "",
		_timerSecond = nil,
		_seen = false,
		_built = {},
		_connections = {},
		_restore = {},
	}
	local self = setmetatable(fields, Panel)
	for index = 1, QuestPanel.Rows do
		local frame = asGui(panel:FindFirstChild("Quest" .. index))
		if frame ~= nil then
			table.insert(self._rows, bindRow(self, frame :: GuiObject))
		end
	end
	setText(self._subtitle, QuestPanel.Subtitle)
	local subtitle = asText(self._subtitle)
	if subtitle ~= nil then
		local position, alignment = subtitle.Position, subtitle.TextXAlignment
		table.insert(self._restore, function()
			subtitle.Position = position
			subtitle.TextXAlignment = alignment
		end)
		local left = QuestPanel.SubtitleLeft + subtitle.Size.X.Scale * subtitle.AnchorPoint.X
		subtitle.Position = UDim2.new(left, subtitle.Position.X.Offset, subtitle.Position.Y.Scale, subtitle.Position.Y.Offset)
		subtitle.TextXAlignment = Enum.TextXAlignment.Left
	end
	for _, row in self._rows do
		capTextSize(self, row.Description)
	end
	-- the starting look, set when bound (before the screen's first fade records anything): no quests yet
	for _, row in self._rows do
		row.Shown = false
		setVisible(row.Frame, false)
		drawFill(row, 0)
	end
	return self
end

function Panel.SetData(self: Panel, quests: any, serverNow: number)
	if type(quests) ~= "table" then
		self._mode = "None"
		self._resetsAt = nil
		for _, row in self._rows do
			row.Shown = false
			row.Signature = nil
			row.Progress = nil
			setVisible(row.Frame, false)
		end
		setVisible(self._panel, true)
		self:_Tick(serverNow, true)
		self._seen = true
		return
	end
	if quests.Enabled == false then
		self._mode = "Disabled"
		setVisible(self._panel, false)
		return
	end
	self._mode = "Quests"
	setVisible(self._panel, true)
	local week = num(quests.Week)
	local previous = self._week
	local turned = self._seen and previous ~= nil and previous > 0 and week ~= nil and week ~= previous
	self._week = week
	local resetsAt = num(quests.ResetsAt)
	self._resetsAt = if resetsAt ~= nil and resetsAt > 0 then resetsAt else nil -- 0 = none drawn yet: this week's reset
	local slots = if type(quests.Slots) == "table" then quests.Slots else {}
	for index, row in self._rows do
		local slot = slots[index]
		if type(slot) ~= "table" then
			row.Shown = false
			row.Signature = nil
			row.Progress = nil
			setVisible(row.Frame, false)
			continue
		end
		local text = if type(slot.Text) == "string" then slot.Text else ""
		local target = num(slot.Target) or 0
		local progress = num(slot.Progress) or 0
		local done = slot.Done == true or (target > 0 and progress >= target)
		local signature = text .. "|" .. tostring(target)
		local first = row.Progress == nil -- this row's first quest since it was hidden
		local fresh = row.Signature ~= signature
		local moved = not fresh and not first and (progress ~= row.Progress or done ~= row.Done)
		row.Signature = signature
		row.Progress = progress
		row.Shown = true
		setVisible(row.Frame, true)
		if row.TextShown ~= text then
			row.TextShown = text
			setText(row.Description, text)
		end
		local count = QuestPanel.countText(progress, target, done)
		if row.Count ~= nil and row.CountShown ~= count then
			row.CountShown = count;
			(row.Count :: TextLabel).Text = count
		end
		local reward = QuestPanel.rewardText(slot.Reward)
		if row.RewardShown ~= reward then
			row.RewardShown = reward
			setText(row.Reward, reward)
		end
		local kind = if type(slot.Reward) == "table" and type(slot.Reward.Kind) == "string" then slot.Reward.Kind else "Coins"
		local art = QuestPanel.RewardArt[kind]
		setVisible(row.Coin, art == nil or art.Coin)
		if done ~= row.Done or not self._seen then
			setDone(row, done)
		end
		row.Target = QuestPanel.fraction(progress, target, done)
		if turned then
			-- the week turned: the row flips over to its new quest and fills from empty
			row.Value = 0
			row.Velocity = 0
			row.PulseAt = (index - 1) * FLIP_STAGGER
		elseif first then
			row.Value = row.Target -- the first look: no animation
			row.Velocity = 0
		elseif moved or fresh then
			row.PulseAt = 0 -- springs (and pulses) the next time it shows
		end
		drawFill(row, row.Value)
	end
	self._seen = true
	self:_Tick(serverNow, true)
end

-- The countdown, written when its second changes (or `force`).
function Panel._Tick(self: Panel, serverNow: number, force: boolean?)
	local timer = self._timer
	if timer == nil then
		return
	end
	local resetsAt = self._resetsAt
	if resetsAt == nil then
		resetsAt = QuestWeek.resetsAt(QuestWeek.weekOf(serverNow))
	end
	local second = math.floor(serverNow)
	if not force and second == self._timerSecond then
		return
	end
	self._timerSecond = second
	local text = QuestPanel.timerText(resetsAt :: number, serverNow)
	if text ~= self._timerShown then
		self._timerShown = text
		timer.Text = text
	end
end

function Panel.Step(self: Panel, dt: number, serverNow: number, visible: boolean)
	if not visible then
		return
	end
	self:_Tick(serverNow, false)
	local step = math.clamp(dt, 0, 0.1)
	for _, row in self._rows do
		if not row.Shown then
			continue
		end
		-- the spring toward the target (semi-implicit Euler, sub-stepped for long frames)
		if math.abs(row.Value - row.Target) > 1e-4 or math.abs(row.Velocity) > 1e-4 then
			local left = step
			while left > 0 do
				local h = math.min(left, 1 / 120)
				left -= h
				local accel = SPRING * SPRING * (row.Target - row.Value) - 2 * DAMPING * SPRING * row.Velocity
				row.Velocity += accel * h
				row.Value += row.Velocity * h
			end
			row.Value = math.clamp(row.Value, 0, 1.04)
			if math.abs(row.Value - row.Target) <= 1e-4 and math.abs(row.Velocity) <= 1e-3 then
				row.Value = row.Target
				row.Velocity = 0
			end
			drawFill(row, row.Value)
		end
		-- the pulse (progress moved, or the week turned)
		local pulseAt = row.PulseAt
		if pulseAt ~= nil then
			if pulseAt > 0 then
				row.PulseAt = pulseAt - step
			else
				row.PulseAge += step
				local t = row.PulseAge / PULSE_TIME
				if t >= 1 then
					row.PulseAt = nil
					row.PulseAge = 0
					row.Pulse.Scale = 1
				else
					row.Pulse.Scale = 1 + PULSE_PEAK * math.sin(math.pi * t)
				end
			end
		end
	end
end

function Panel.Inspect(self: Panel): Inspection
	local rows: { RowInspection } = {}
	for _, row in self._rows do
		table.insert(rows, {
			Visible = row.Frame.Visible,
			Text = getText(row.Description),
			Count = if row.Count ~= nil then (row.Count :: TextLabel).Text else "",
			Reward = getText(row.Reward),
			Fill = if row.Fill ~= nil and (row.Fill :: GuiObject).Visible then (row.Fill :: GuiObject).Size.X.Scale else 0,
			Target = row.Target,
			Done = row.Done,
			Check = row.Check ~= nil and (row.Check :: GuiObject).Visible,
			Coin = row.Coin ~= nil and (row.Coin :: GuiObject).Visible,
		})
	end
	return {
		Visible = self._panel.Visible,
		Subtitle = getText(self._subtitle),
		Timer = if self._timer ~= nil then (self._timer :: TextLabel).Text else "",
		Mode = self._mode,
		Week = self._week,
		Rows = rows,
	}
end

function Panel.Destroy(self: Panel)
	for _, row in self._rows do
		if not row.BuiltCheck and row.Check ~= nil then
			setVisible(row.Check, false)
		end
		row.Pulse.Scale = 1
	end
	for _, instance in self._built do
		instance:Destroy()
	end
	table.clear(self._built)
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	for _, restore in self._restore do
		restore()
	end
	table.clear(self._restore)
	table.clear(self._rows)
end

return QuestPanel
