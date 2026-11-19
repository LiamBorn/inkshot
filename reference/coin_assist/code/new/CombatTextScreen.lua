--!strict
--[[
	CombatTextScreen — damage numbers and the points feed over the HUD (designer screen CombatTextScreen). Since
	2026-10-07 (user request) the screen is Figma "Gameplay Polishing" 538:2173; the Group 317 screen it replaced is
	parked as StarterGui.UI.Drafts.CombatTextScreen_Group317.

	  DamageNumbers   style templates (hidden): WhiteHit = a normal body hit, GoldHit = a critical hit
	                  (CombatFeedback.Zone "Head"), RedHit = the hit that splats. One number per enemy, beside it in
	                  the world (its live position through SetLocate, else the hit point; projected every frame).
	                  Every hit on that enemy adds into the number with a pop and gives it that hit's colour; the
	                  splatting hit turns it red: it holds, then shrinks away. A number without a new hit for
	                  NumberHold seconds fades out (the user's reference video 1). Blocked hits show nothing.
	  PointsFeed      the coins a splat by the viewer earns (Shared/Modes/KillRewards: what the match payout adds):
	                  KillRow "+5p  Eliminated <name>" on the slime splash, BonusRow1-2 "+3p Headshot" / "+5p
	                  Dominating!" when earned. The splash wipes in from the left, the line slams in, the bonus rows
	                  drop in one after another, then the top number counts up to the total; it holds and fades
	                  (reference video 2). A new splat starts it over. (2026-10-08) An assist by the viewer shows
	                  "+3p  Assisting" on the KillRow (KillRewards.forAssist), no bonus rows, same animation.
	The authored parts are templates; numbers are pooled copies under DamageNumbers (placed in pixels).
	  CombatTextScreen.new(gui)   :SetLocate(fn?)   :OnHit(victimId?, damage, zone?, world?, blocked, killed, now)
	  :OnKill(victimId, victimName, reward, now)   :OnAssist(victimId, reward, now)   :Step(frame)   :Reset()
	  :Inspect()
]]

local TextService = game:GetService("TextService")

local KillRewards = require(game:GetService("ReplicatedStorage").Shared.Modes.KillRewards)
local Format = require(script.Parent.Parent.Parent.ViewModels.Format)
local Ui = require(script.Parent.Parent.Ui)
local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)

export type FrameInfo = { Dt: number, Now: number, Camera: Camera? }

type Style = "White" | "Gold" | "Red"

type StyleInfo = {
	Template: GuiObject,
	Color: Color3,
	Gradient: UIGradient?,
	Width: number, -- the template's width (scale of DamageNumbers) per character of its text
}

type Number = {
	Frame: GuiObject,
	Text: TextLabel?,
	Scale: UIScale,
	Faders: { { Instance: Instance, Property: string, Base: number } },
	Height: UDim, -- the template's height
	VictimId: number?,
	World: Vector3?,
	Total: number,
	Style: Style,
	Born: number,
	LastHit: number,
	PunchAt: number,
	Killed: boolean,
	KilledAt: number,
	Offset: Vector2,
	Active: boolean,
}

type Fader = { Instance: Instance, Property: string, Base: number }

type FeedRow = {
	Row: GuiObject,
	Home: UDim2,
	Points: Instance?,
	Label: Instance?,
	LabelHome: UDim2?,
	LabelText: string,
	Faders: { Fader },
}

type Feed = {
	Root: GuiObject,
	Kill: FeedRow?,
	Art: GuiObject?,
	ArtHome: { Position: UDim2, Size: UDim2 }?,
	ArtWidth: number, -- this splat's splash width (KillRow units): the authored one, longer for a long name
	Line: GuiObject?,
	LineScale: UIScale?,
	LineWidth: number, -- Line's width in KillRow units
	Bonus: { FeedRow },
	Active: boolean,
	StartedAt: number,
	From: number,
	Total: number,
	BonusCount: number,
	VictimId: number?,
	Name: string,
	Shown: number?, -- the top number currently written
}

type Fields = {
	_gui: ScreenGui,
	_root: GuiObject,
	_holder: GuiObject?, -- DamageNumbers
	_styles: { [Style]: StyleInfo },
	_numbers: { Number },
	_feed: Feed?,
	_locate: ((combatantId: number) -> Vector3?)?,
	_jitter: Random,
	_now: number,
	_hits: number,
	_kills: number,
	_assists: number,
}

local CombatTextScreen = {}
CombatTextScreen.__index = CombatTextScreen

export type CombatTextScreen = typeof(setmetatable({} :: Fields, CombatTextScreen))

CombatTextScreen.NumberPool = 8
CombatTextScreen.NumberHold = 1.0 -- s without a new hit before a number fades
CombatTextScreen.NumberFade = 0.3
CombatTextScreen.KillHold = 0.8 -- s the red number holds before it shrinks away
CombatTextScreen.KillOut = 0.25
CombatTextScreen.FeedHold = 3.4 -- s the points feed stays (from its start)
CombatTextScreen.FeedFade = 0.35
CombatTextScreen.HeadLift = 2.6 -- studs above the enemy's position: its head
local NUMBER_OFFSET = Vector2.new(46, -16) -- px at 1080p: right of the head, like the reference
local STYLE_TEMPLATES: { [Style]: string } = { White = "WhiteHit", Gold = "GoldHit", Red = "RedHit" }

-- Width of a one-line FredokaOne text (any unit; only ratios are used).
local function textWidth(text: string): number
	local ok, bounds = pcall(function(): Vector2
		return TextService:GetTextSize(text, 100, Enum.Font.FredokaOne, Vector2.new(100000, 1000))
	end)
	return if ok and bounds.X > 0 then bounds.X else math.max(#text, 1) * 55
end

local function fadersOf(root: Instance): { Fader }
	local list: { Fader } = {}
	local function add(item: Instance)
		if item:IsA("TextLabel") then
			table.insert(list, { Instance = item, Property = "TextTransparency", Base = item.TextTransparency })
		elseif item:IsA("ImageLabel") then
			table.insert(list, { Instance = item, Property = "ImageTransparency", Base = item.ImageTransparency })
		elseif item:IsA("UIStroke") then
			table.insert(list, { Instance = item, Property = "Transparency", Base = item.Transparency })
		end
	end
	add(root)
	for _, item in root:GetDescendants() do
		add(item)
	end
	return list
end

-- 0 = as authored, 1 = gone.
local function fade(faders: { Fader }, amount: number)
	local k = math.clamp(amount, 0, 1)
	for _, fader in faders do
		(fader.Instance :: any)[fader.Property] = fader.Base + (1 - fader.Base) * k
	end
end

local function easeOut(u: number): number
	local v = 1 - math.clamp(u, 0, 1)
	return 1 - v * v * v
end

------------------------------------------------------------------------------------------------
-- Construction
------------------------------------------------------------------------------------------------

local function feedRow(row: GuiObject?): FeedRow?
	if row == nil then
		return nil
	end
	local points = Ui.find(row, "Points") or Ui.find(row, "Line.Points")
	local label = Ui.gui(row, "Label") or Ui.gui(row, "Line.Label")
	return {
		Row = row,
		Home = row.Position,
		Points = points,
		Label = label,
		LabelHome = if label ~= nil then label.Size else nil,
		LabelText = Ui.getText(label),
		Faders = fadersOf(row),
	}
end

function CombatTextScreen.new(gui: ScreenGui): CombatTextScreen
	local root = Ui.gui(gui, "Screen") or (Instance.new("Frame") :: GuiObject)
	local holder = Ui.gui(root, "DamageNumbers")
	local styles: { [Style]: StyleInfo } = {}
	for style, name in STYLE_TEMPLATES do
		local template = Ui.gui(holder, name)
		if template ~= nil then
			template.Visible = false
			local text = Ui.textLabel(template)
			local authored = Ui.getText(template)
			styles[style :: Style] = {
				Template = template,
				Color = if text ~= nil then text.TextColor3 else Color3.new(1, 1, 1),
				Gradient = if text ~= nil then text:FindFirstChildOfClass("UIGradient") else nil,
				Width = template.Size.X.Scale / math.max(#authored, 1),
			}
		end
	end
	-- a screen with only some styles: the others borrow one
	local fallback = styles.White or styles.Gold or styles.Red
	if fallback ~= nil then
		styles.White = styles.White or fallback
		styles.Gold = styles.Gold or styles.White
		styles.Red = styles.Red or styles.White
	end
	local self = setmetatable({
		_gui = gui,
		_root = root,
		_holder = holder,
		_styles = styles,
		_numbers = {},
		_feed = nil,
		_locate = nil,
		_jitter = Random.new(34),
		_now = 0,
		_hits = 0,
		_kills = 0,
		_assists = 0,
	} :: Fields, CombatTextScreen)

	local feedRoot = Ui.gui(root, "PointsFeed")
	if feedRoot ~= nil then
		local killRow = Ui.gui(feedRoot, "KillRow")
		local art = Ui.gui(killRow, "Art")
		local line = Ui.gui(killRow, "Line")
		local bonus: { FeedRow } = {}
		for index = 1, 4 do
			local row = feedRow(Ui.gui(feedRoot, "BonusRow" .. index))
			if row ~= nil then
				table.insert(bonus, row)
			end
		end
		self._feed = {
			Root = feedRoot,
			Kill = feedRow(killRow),
			Art = art,
			ArtHome = if art ~= nil then { Position = art.Position, Size = art.Size } else nil,
			ArtWidth = if art ~= nil then art.Size.X.Scale else 0,
			Line = line,
			LineScale = if line ~= nil then Ui.scaleOf(line, "FeedSlam") else nil,
			LineWidth = if line ~= nil then line.Size.X.Scale else 1,
			Bonus = bonus,
			Active = false,
			StartedAt = -math.huge,
			From = 0,
			Total = 0,
			BonusCount = 0,
			VictimId = nil,
			Name = "",
			Shown = nil,
		}
		feedRoot.Visible = false
	end
	return self
end

-- (Live sources) where an enemy is: numbers follow it; nil = they stay at the hit point.
function CombatTextScreen.SetLocate(self: CombatTextScreen, locate: ((combatantId: number) -> Vector3?)?)
	self._locate = locate
end

------------------------------------------------------------------------------------------------
-- Damage numbers
------------------------------------------------------------------------------------------------

local function applyStyle(self: CombatTextScreen, number: Number, style: Style)
	local info = self._styles[style]
	number.Style = style
	local text = number.Text
	if info == nil or text == nil then
		return
	end
	text.TextColor3 = info.Color
	local old = text:FindFirstChildOfClass("UIGradient")
	if old ~= nil then
		old:Destroy()
	end
	if info.Gradient ~= nil then
		info.Gradient:Clone().Parent = text
	end
end

local function newNumber(self: CombatTextScreen): Number?
	local info = self._styles.White
	local holder = self._holder
	if info == nil or holder == nil then
		return nil
	end
	local frame = info.Template:Clone()
	frame.Name = "Number" .. (#self._numbers + 1)
	frame.Visible = false
	frame.Parent = holder
	local number: Number = {
		Frame = frame,
		Text = Ui.textLabel(frame),
		Scale = Ui.scaleOf(frame, "HudPop"),
		Faders = fadersOf(frame),
		Height = frame.Size.Y,
		VictimId = nil,
		World = nil,
		Total = 0,
		Style = "White",
		Born = 0,
		LastHit = 0,
		PunchAt = -math.huge,
		Killed = false,
		KilledAt = 0,
		Offset = Vector2.zero,
		Active = false,
	}
	table.insert(self._numbers, number)
	return number
end

local function takeNumber(self: CombatTextScreen, victimId: number?): (Number?, boolean)
	-- the enemy's number while it still counts (not splatted, not fading)
	if victimId ~= nil then
		for _, number in self._numbers do
			if number.Active and number.VictimId == victimId and not number.Killed
				and self._now - number.LastHit < CombatTextScreen.NumberHold then
				return number, false
			end
		end
	end
	local oldest: Number? = nil
	for _, number in self._numbers do
		if not number.Active then
			return number, true
		end
		if oldest == nil or number.LastHit < (oldest :: Number).LastHit then
			oldest = number
		end
	end
	if #self._numbers < CombatTextScreen.NumberPool then
		return newNumber(self), true
	end
	return oldest, true -- every copy is busy: reuse the oldest
end

local function setNumberText(self: CombatTextScreen, number: Number, text: string)
	Ui.setText(number.Frame, text)
	local info = self._styles[number.Style] or self._styles.White
	if info ~= nil then
		number.Frame.Size = UDim2.new(info.Width * math.max(#text, 2), 0, number.Height.Scale, number.Height.Offset)
	end
end

--[[
	A hit by the viewer (CombatFeedback): `damage` adds into the enemy's number; zone "Head" = a critical hit (gold);
	`killed` = the hit that splats (red). `world` = the hit point (used when the enemy can't be located).
]]
function CombatTextScreen.OnHit(self: CombatTextScreen, victimId: number?, damage: number, zone: string?, world: Vector3?, blocked: boolean, killed: boolean, now: number)
	if blocked or damage ~= damage or damage <= 0 then
		return
	end
	self._now = now
	local number, fresh = takeNumber(self, victimId)
	if number == nil then
		return
	end
	self._hits += 1
	if fresh then
		number.Active = true
		number.VictimId = victimId
		number.Total = 0
		number.Born = now
		number.Killed = false
		number.Offset = Vector2.new(self._jitter:NextNumber(-6, 6), self._jitter:NextNumber(-6, 6))
		number.Frame.Visible = false -- placed by the next Step
		fade(number.Faders, 0)
	end
	number.World = world or number.World
	number.Total += damage
	number.LastHit = now
	number.PunchAt = if fresh then -math.huge else now
	if killed then
		number.Killed = true
		number.KilledAt = now
		number.PunchAt = now
	end
	applyStyle(self, number, if killed then "Red" elseif zone == "Head" then "Gold" else "White")
	setNumberText(self, number, Format.thousands(math.floor(number.Total + 0.5)))
end

local function stepNumber(self: CombatTextScreen, number: Number, camera: Camera?, now: number)
	local world = number.World
	local locate = self._locate
	if locate ~= nil and number.VictimId ~= nil then
		local ok, position = pcall(locate, number.VictimId :: number)
		if ok and typeof(position) == "Vector3" then
			world = position + Vector3.new(0, CombatTextScreen.HeadLift, 0)
		end
	end
	local alpha, scale, rise = 1, 1, 0
	local age = now - number.Born
	if age < 0.08 then
		scale = 0.5 + (1.18 - 0.5) * (age / 0.08)
	elseif age < 0.18 then
		scale = 1.18 - 0.18 * ((age - 0.08) / 0.1)
	end
	local punch = now - number.PunchAt
	local strength = if number.Killed then 0.35 else 0.22
	if punch >= 0 and punch < 0.14 then
		local u = 1 - punch / 0.14
		scale = math.max(scale, 1 + strength * u * u)
	end
	if number.Killed then
		local after = now - number.KilledAt - CombatTextScreen.KillHold
		if after > 0 then
			local u = after / CombatTextScreen.KillOut
			if u >= 1 then
				number.Active = false
				number.Frame.Visible = false
				return
			end
			scale *= 1 - 0.75 * u
			alpha = 1 - u
		end
	else
		local idle = now - number.LastHit - CombatTextScreen.NumberHold
		if idle > 0 then
			local u = idle / CombatTextScreen.NumberFade
			if u >= 1 then
				number.Active = false
				number.Frame.Visible = false
				return
			end
			alpha = 1 - u
			rise = 14 * u
		end
	end
	local holder = self._holder
	local point: Vector2? = nil
	if world ~= nil and camera ~= nil then
		local projected, onScreen = camera:WorldToViewportPoint(world :: Vector3)
		if onScreen and projected.Z > 0 then
			point = Vector2.new(projected.X, projected.Y)
		end
	elseif camera ~= nil then
		point = camera.ViewportSize / 2 + Vector2.new(70, -40)
	end
	if point == nil or holder == nil then
		number.Frame.Visible = false
		return
	end
	local k = math.max(self._root.AbsoluteSize.Y, 1) / 1080
	local at = (point :: Vector2) - holder.AbsolutePosition + (NUMBER_OFFSET + number.Offset - Vector2.new(0, rise)) * k
	number.Frame.Position = UDim2.fromOffset(at.X, at.Y)
	number.Frame.Visible = true
	number.Scale.Scale = if UiFx.IsReducedMotion() then 1 else scale
	fade(number.Faders, 1 - alpha)
end

------------------------------------------------------------------------------------------------
-- Points feed
------------------------------------------------------------------------------------------------

local function fitLabel(row: FeedRow, text: string): number
	local label = row.Label
	local home = row.LabelHome
	Ui.setText(label, text)
	if label == nil or home == nil or row.LabelText == "" then
		return 0
	end
	local ratio = math.clamp(textWidth(text) / textWidth(row.LabelText), 0.25, 2.5)
	local width = home.X.Scale * ratio
	-- left-aligned labels keep their left edge
	local left = label.Position.X.Scale - label.Size.X.Scale / 2
	label.Size = UDim2.new(width, home.X.Offset, home.Y.Scale, home.Y.Offset)
	label.Position = UDim2.new(left + width / 2, label.Position.X.Offset, label.Position.Y.Scale, label.Position.Y.Offset)
	return width - home.X.Scale
end

local function pointsText(amount: number): string
	return "+" .. Format.thousands(math.max(0, math.floor(amount + 0.5))) .. "p"
end

--[[
	The viewer splatted `victimName`: the feed shows what the splat earns (KillRewards.forSplat). A second report
	of the same splat (CombatFeedback.Killed, then CombatantEliminated) within 0.6 s is ignored.
]]
function CombatTextScreen.OnKill(self: CombatTextScreen, victimId: number, victimName: string, reward: KillRewards.Reward, now: number)
	local feed = self._feed
	self._now = now
	if feed == nil then
		return
	end
	if feed.Active and feed.VictimId == victimId and now - feed.StartedAt < 0.6 then
		return
	end
	self._kills += 1
	feed.Active = true
	feed.StartedAt = now
	feed.VictimId = victimId
	feed.Name = victimName
	feed.From = reward.Splat
	feed.Total = reward.Total
	feed.Shown = nil
	local kill = feed.Kill
	if kill ~= nil then
		Ui.setText(kill.Points, pointsText(reward.Splat))
		local grow = fitLabel(kill, KillRewards.Labels.Splat .. " " .. victimName)
		-- the splash grows with the line (its left edge stays; drawn by stepFeed)
		local home = feed.ArtHome
		if home ~= nil then
			feed.ArtWidth = home.Size.X.Scale + math.max(0, grow) * feed.LineWidth
		end
	end
	local count = 0
	for index, row in feed.Bonus do
		local line = reward.Lines[index + 1]
		row.Row.Visible = line ~= nil
		if line ~= nil then
			count += 1
			Ui.setText(row.Points, pointsText(line.Amount))
			fitLabel(row, line.Label)
			fade(row.Faders, 1)
		end
	end
	feed.BonusCount = count
	if kill ~= nil then
		fade(kill.Faders, 1)
	end
	feed.Root.Visible = true
end

--[[
	(2026-10-08, user request: coins for "Assisting") The viewer assisted the splat of `victimId`: the feed shows
	what the assist earns (KillRewards.forAssist) as "+3p  Assisting" on the KillRow, without bonus rows, with the
	splat's animation. A splat or another assist after it starts the feed over; a second report of the same assist
	within 0.6 s is ignored.
]]
function CombatTextScreen.OnAssist(self: CombatTextScreen, victimId: number, reward: KillRewards.AssistReward, now: number)
	local feed = self._feed
	self._now = now
	if feed == nil then
		return
	end
	if feed.Active and feed.VictimId == victimId and now - feed.StartedAt < 0.6 then
		return
	end
	self._assists += 1
	feed.Active = true
	feed.StartedAt = now
	feed.VictimId = victimId
	feed.Name = ""
	feed.From = reward.Total
	feed.Total = reward.Total
	feed.Shown = nil
	local kill = feed.Kill
	if kill ~= nil then
		Ui.setText(kill.Points, pointsText(reward.Total))
		local grow = fitLabel(kill, KillRewards.Labels.Assist)
		local home = feed.ArtHome
		if home ~= nil then
			feed.ArtWidth = home.Size.X.Scale + math.max(0, grow) * feed.LineWidth
		end
		fade(kill.Faders, 1)
	end
	for _, row in feed.Bonus do
		row.Row.Visible = false
	end
	feed.BonusCount = 0
	feed.Root.Visible = true
end

local function stepFeed(self: CombatTextScreen, feed: Feed, now: number)
	if not feed.Active then
		return
	end
	local t = now - feed.StartedAt
	local reduced = UiFx.IsReducedMotion()
	local outAt = CombatTextScreen.FeedHold
	if t >= outAt + CombatTextScreen.FeedFade then
		feed.Active = false
		feed.Root.Visible = false
		return
	end
	local out = if t > outAt then (t - outAt) / CombatTextScreen.FeedFade else 0
	-- the splash wipes in from the left (0-0.16 s)
	local kill = feed.Kill
	local art, home = feed.Art, feed.ArtHome
	if art ~= nil and home ~= nil and t < 0.25 then
		-- a share of the splash's width, its left edge where the designer put it
		local share = if reduced then 1 else 0.08 + 0.92 * easeOut(t / 0.16)
		local width = feed.ArtWidth * share
		local left = home.Position.X.Scale - home.Size.X.Scale / 2
		art.Size = UDim2.new(width, 0, home.Size.Y.Scale, home.Size.Y.Offset)
		art.Position = UDim2.new(left + width / 2, 0, home.Position.Y.Scale, home.Position.Y.Offset)
	end
	-- the line slams in (0.05-0.23 s); the kill row's texts and splash fade in with it
	if kill ~= nil then
		local appear = if reduced then 1 else math.clamp((t - 0.02) / 0.08, 0, 1)
		fade(kill.Faders, math.max(1 - appear, out))
	end
	local slam = feed.LineScale
	if slam ~= nil then
		local u = math.clamp((t - 0.05) / 0.18, 0, 1)
		slam.Scale = if reduced then 1 else 1 + 0.7 * (1 - easeOut(u))
	end
	-- the bonus rows drop in, one after another
	local shownRows = 0
	for index, row in feed.Bonus do
		if not row.Row.Visible then
			continue
		end
		shownRows += 1
		local start = 0.22 + 0.12 * (shownRows - 1)
		local u = if reduced then 1 else math.clamp((t - start) / 0.16, 0, 1)
		local drop = (1 - easeOut(u)) * 0.12 -- of the feed's height
		row.Row.Position = UDim2.new(row.Home.X.Scale, row.Home.X.Offset, row.Home.Y.Scale - drop, row.Home.Y.Offset)
		fade(row.Faders, math.max(1 - u, out))
	end
	-- the top number counts up to the total once the rows are in
	if kill ~= nil and feed.Total > feed.From then
		local start = 0.27 + 0.12 * feed.BonusCount
		local u = if reduced then 1 else math.clamp((t - start) / 0.55, 0, 1)
		local value = math.floor(feed.From + (feed.Total - feed.From) * easeOut(u) + 0.5)
		if value ~= feed.Shown then
			feed.Shown = value
			Ui.setText(kill.Points, pointsText(value))
			if u >= 1 and kill.Points ~= nil and (kill.Points :: Instance):IsA("GuiObject") and not reduced then
				Ui.pop(kill.Points :: GuiObject, 1.25, 0.2)
			end
		end
	end
end

------------------------------------------------------------------------------------------------
-- Frame loop
------------------------------------------------------------------------------------------------

function CombatTextScreen.Step(self: CombatTextScreen, frame: FrameInfo)
	local now = frame.Now
	self._now = now
	for _, number in self._numbers do
		if number.Active then
			stepNumber(self, number, frame.Camera, now)
		end
	end
	local feed = self._feed
	if feed ~= nil then
		stepFeed(self, feed, now)
	end
end

function CombatTextScreen.Reset(self: CombatTextScreen)
	for _, number in self._numbers do
		number.Active = false
		number.Frame.Visible = false
	end
	local feed = self._feed
	if feed ~= nil then
		feed.Active = false
		feed.Root.Visible = false
	end
end

function CombatTextScreen.Inspect(self: CombatTextScreen): { [string]: any }
	local numbers: { string } = {}
	local active = 0
	for _, number in self._numbers do
		if number.Active then
			active += 1
			table.insert(numbers, Ui.getText(number.Frame) .. ":" .. number.Style)
		end
	end
	local feed = self._feed
	local bonus: { string } = {}
	if feed ~= nil then
		for _, row in feed.Bonus do
			if row.Row.Visible then
				table.insert(bonus, Ui.getText(row.Points) .. " " .. Ui.getText(row.Label))
			end
		end
	end
	return {
		Hits = self._hits,
		Kills = self._kills,
		Assists = self._assists,
		ActiveNumbers = active,
		Numbers = numbers,
		FeedShown = feed ~= nil and feed.Root.Visible,
		FeedPoints = if feed ~= nil and feed.Kill ~= nil then Ui.getText((feed.Kill :: FeedRow).Points) else nil,
		FeedLabel = if feed ~= nil and feed.Kill ~= nil then Ui.getText((feed.Kill :: FeedRow).Label) else nil,
		FeedBonus = bonus,
		FeedTotal = if feed ~= nil then feed.Total else nil,
	}
end

return CombatTextScreen
