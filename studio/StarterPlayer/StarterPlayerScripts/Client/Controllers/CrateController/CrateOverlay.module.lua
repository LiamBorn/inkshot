--!strict
--[[
	CrateOverlay — the opener's 2-D layer over a crate opening (skin crates build, helper C2, 2026-10-12;
	build/CONTRACT.md §4 "Opener UI"; the look is reference/skin_crates/preview/src/ui.js: slam, edgeBurst,
	resultsStrip, feedPill). A code-built ScreenGui "CrateOverlay" (DisplayOrder 45, IgnoreGuiInset, not a registered
	UiScreen). Everything is built up front (the gui at new, an opening's cards at Begin): Step only writes properties.
	All timing comes from the server clock the controller passes to Step, relative to the opening's StartAt and
	CrateMath.times, so a late start (rejoin) jumps straight to the right moment.

	  CrateOverlay.new(parent, options?) -> Overlay       options: { Reduced: (() -> boolean)? } (no edge burst)
	  overlay:Begin(data, times)   the local player's opening (CONTRACT §3 Data; times = CrateMath.times(#Items, Best)):
	      * slam text for Epic+ ("EPIC!" 1.6 s / "LEGENDARY!" 1.8 s / "MYTHIC!" 2.0 s from Open): FredokaOne, dark
	        stroke, pop-in with overshoot (ui.js slam);
	      * a screen-edge ink burst for Legendary+ (1.1 s / Mythic 1.3 s): soft vignette + edge blobs and drips in the
	        rarity colour (ui.js edgeBurst);
	      * 2+ crates: the results strip (bottom centre, "UNBOXED xN", cards best first, "+<refund>" on duplicates),
	        sliding in 1.4 s after Open, leaving at End + 2 s (ui.js resultsStrip).
	  overlay:Feed(feed, at)       a CrateFeed line as the top-centre pill at server time `at` (ui.js feedPill, 4 s);
	                               one at a time, queued
	  overlay:Step(now)  overlay:Clear()  overlay:Inspect()  overlay:Destroy()
	Pure helpers (specs): tierColor, tierLabel, sortResults, slamFor, burstFor, stripScale, uiScale, iconTint.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local Rarity = require(ReplicatedStorage.Shared.Config.Rarity)

local CrateFeed = require(script.Parent.CrateFeed)
local WeaponIcon = require(script.Parent.Parent.UIController.MatchHud.WeaponIcon)

export type Result = {
	Index: number, -- drop order index in Data.Items
	SkinId: string,
	ItemId: string,
	Rarity: string,
	Order: number,
	Dupe: boolean,
	Refund: number,
	Name: string, -- skin name
	Gun: string, -- short gun name ("AK")
}

export type Overlay = {
	Gui: ScreenGui,
	Begin: (self: Overlay, data: any, times: any) -> (),
	Feed: (self: Overlay, feed: CrateFeed.Feed, at: number) -> (),
	Step: (self: Overlay, now: number) -> (),
	Clear: (self: Overlay) -> (),
	ClearOpening: (self: Overlay) -> (),
	IsBusy: (self: Overlay, now: number) -> boolean,
	Inspect: (self: Overlay) -> { [string]: any },
	Destroy: (self: Overlay) -> (),
}

local CrateOverlay = {}

CrateOverlay.GuiName = "CrateOverlay"
CrateOverlay.DisplayOrder = 45
CrateOverlay.MythicColor = Color3.fromHex("#FFC93D")
CrateOverlay.StripDelay = 1.4 -- after Open
CrateOverlay.StripIn = 0.6
CrateOverlay.StripLinger = 2 -- after End
CrateOverlay.StripOut = 0.45
CrateOverlay.Design = Vector2.new(1920, 1080) -- the preview's canvas: every size below is in its pixels

local FONT = Enum.Font.FredokaOne
local INK_DARK = Color3.fromHex("#101018")
local WHITE = Color3.new(1, 1, 1)
local CARD_W, CARD_H, CARD_GAP = 160, 190, 14
local SLAM_FONT = 100 -- TextSize caps at 100: the 120 px slam is 100 x 1.2 through its UIScale
local SLAM_BOOST = 1.2
local MYTHIC_SWEEP = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromHex("#FFC93D")),
	ColorSequenceKeypoint.new(1 / 3, Color3.fromHex("#FF6AD5")),
	ColorSequenceKeypoint.new(2 / 3, Color3.fromHex("#6AF0FF")),
	ColorSequenceKeypoint.new(1, Color3.fromHex("#FFC93D")),
})
-- ui.js edgeBurst blobs: { x (screen scale), y (screen scale), radius (design px) }
local BLOBS = {
	{ 0, 0, 210 },
	{ 1, 0, 240 },
	{ 0, 1, 200 },
	{ 1, 1, 220 },
	{ 0.3, 0, 130 },
	{ 0.68, 0, 150 },
}

------------------------------------------------------------------------------------------------
-- Pure helpers
------------------------------------------------------------------------------------------------

local function clamp01(x: number): number
	return if x ~= x then 0 elseif x < 0 then 0 elseif x > 1 then 1 else x
end

local function easeOut(k: number): number
	return 1 - (1 - clamp01(k)) ^ 3
end

local function backOut(k: number, s: number): number
	local x = clamp01(k) - 1
	return 1 + (s + 1) * x * x * x + s * x * x
end

CrateOverlay.easeOut = easeOut
CrateOverlay.backOut = backOut

function CrateOverlay.tierColor(tier: string?): Color3
	local found = if tier ~= nil then Rarity.Tiers[tier] else nil
	if found ~= nil then
		return found.Color
	elseif tier == "Mythic" then
		return CrateOverlay.MythicColor
	end
	return Rarity.Tiers.Common.Color
end

function CrateOverlay.tierLabel(tier: string?): string
	if tier ~= nil and (Rarity.Tiers[tier] ~= nil or tier == "Mythic") then
		return string.upper(tier)
	end
	return "COMMON"
end

-- Slam text and its life (seconds) for the best tier order: Epic and up only.
function CrateOverlay.slamFor(order: number): (string?, number)
	if order >= 6 then
		return "MYTHIC!", 2.0
	elseif order >= 5 then
		return "LEGENDARY!", 1.8
	elseif order >= 4 then
		return "EPIC!", 1.6
	end
	return nil, 0
end

-- The edge burst's life (seconds): Legendary and up only.
function CrateOverlay.burstFor(order: number): number?
	if order >= 6 then
		return 1.3
	elseif order >= 5 then
		return 1.1
	end
	return nil
end

-- The opening's items as strip cards, best first (ties keep the drop order).
function CrateOverlay.sortResults(items: { any }): { Result }
	local out: { Result } = {}
	for index, item in items do
		if type(item) == "table" then
			local skinId = if type(item.SkinId) == "string" then item.SkinId else ""
			local skin = CrateConfig.SkinById[skinId]
			local rarity = if type(item.Rarity) == "string" then item.Rarity elseif skin ~= nil then skin.Rarity else "Common"
			local itemId = if type(item.ItemId) == "string" then item.ItemId elseif skin ~= nil then skin.ItemId else ""
			local refund = if type(item.Refund) == "number" then math.max(0, math.floor(item.Refund)) else 0
			table.insert(out, {
				Index = index,
				SkinId = skinId,
				ItemId = itemId,
				Rarity = rarity,
				Order = CrateConfig.tierOrder(rarity),
				Dupe = item.Dupe == true,
				Refund = refund,
				Name = if skin ~= nil then skin.Name else (string.match(skinId, "_(.+)$") or skinId),
				Gun = CrateFeed.shortGun(itemId),
			})
		end
	end
	table.sort(out, function(a: Result, b: Result): boolean
		if a.Order ~= b.Order then
			return a.Order > b.Order
		end
		return a.Index < b.Index
	end)
	return out
end

-- Design px -> screen px for the burst / slam / feed: the screen height (as the canvas), a bit bigger on short
-- (phone) screens, never wider than the screen allows.
function CrateOverlay.uiScale(viewport: Vector2, designWidth: number?): number
	local base = viewport.Y / CrateOverlay.Design.Y
	if viewport.Y < 700 then
		base *= 1.3
	end
	if designWidth ~= nil and designWidth > 0 then
		base = math.min(base, (viewport.X - 24) / designWidth)
	end
	return math.max(base, 0.05)
end

-- The strip's width in design px for `count` cards (the panel included).
function CrateOverlay.stripWidth(count: number): number
	return count * CARD_W + math.max(count - 1, 0) * CARD_GAP + 52
end

function CrateOverlay.stripScale(viewport: Vector2, count: number): number
	return CrateOverlay.uiScale(viewport, CrateOverlay.stripWidth(count))
end

local function luminance(c: Color3): number
	return 0.2126 * c.R + 0.7152 * c.G + 0.0722 * c.B
end

-- The gun sketch's tint: the skin's main colour (its placeholder Look), lifted so it reads on the dark card.
function CrateOverlay.iconTint(skinId: string?): Color3
	local skin = if skinId ~= nil then CrateConfig.SkinById[skinId] else nil
	if skin == nil then
		return WHITE
	end
	local ivory, dark = skin.Look.Ivory.Color, skin.Look.Dark.Color
	local color = if luminance(ivory) >= 0.22 or luminance(dark) <= luminance(ivory) then ivory else dark
	local light = luminance(color)
	if light < 0.32 then
		color = color:Lerp(WHITE, math.clamp((0.32 - light) / (1 - light) + 0.12, 0, 0.8))
	end
	return color
end

------------------------------------------------------------------------------------------------
-- Building
------------------------------------------------------------------------------------------------

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function roundCorner(parent: Instance)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = parent
end

local function stroke(parent: Instance, color: Color3, thickness: number, border: boolean?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.LineJoinMode = Enum.LineJoinMode.Round
	if border then
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	end
	s.Parent = parent
	return s
end

local function frame(parent: Instance, name: string, position: UDim2, size: UDim2, color: Color3?, zIndex: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Position = position
	f.Size = size
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color or WHITE
	f.BackgroundTransparency = if color ~= nil then 0 else 1
	f.ZIndex = zIndex or 1
	f.Parent = parent
	return f
end

local function label(parent: Instance, name: string, text: string, size: number, color: Color3, zIndex: number?): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.BorderSizePixel = 0
	l.Font = FONT
	l.Text = text
	l.TextSize = size
	l.TextColor3 = color
	l.TextXAlignment = Enum.TextXAlignment.Center
	l.TextYAlignment = Enum.TextYAlignment.Center
	l.ZIndex = zIndex or 1
	l.Parent = parent
	return l
end

-- A fade group: every registered property goes from its base transparency (alpha 1) to fully clear (alpha 0).
type FadeItem = { Instance: Instance, Property: string, Base: number }
type Fade = { Items: { FadeItem }, Alpha: number? }

local function fadeAdd(fade: Fade, instance: Instance, property: string)
	table.insert(fade.Items, { Instance = instance, Property = property, Base = (instance :: any)[property] })
end

local function fadeApply(fade: Fade, alpha: number)
	if fade.Alpha == alpha then
		return
	end
	fade.Alpha = alpha
	for _, item in fade.Items do
		(item.Instance :: any)[item.Property] = 1 - (1 - item.Base) * alpha
	end
end

type Card = { Frame: Frame, Fade: Fade, Gun: Frame, Tint: Color3, IconShown: boolean }

local function buildCard(parent: Instance, result: Result, slot: number): Card
	local color = CrateOverlay.tierColor(result.Rarity)
	local fade: Fade = { Items = {}, Alpha = nil }
	local x = 26 + (slot - 1) * (CARD_W + CARD_GAP)
	local card = frame(parent, "Card" .. slot, UDim2.fromOffset(x, 70), UDim2.fromOffset(CARD_W, CARD_H), Color3.fromRGB(26, 26, 48), 3)
	card:SetAttribute("SkinId", result.SkinId)
	card:SetAttribute("Rarity", result.Rarity)
	corner(card, 20)
	local border = stroke(card, color, if slot == 1 then 4 else 3, true)
	fadeAdd(fade, card, "BackgroundTransparency")
	fadeAdd(fade, border, "Transparency")
	local glow = frame(card, "Glow", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), color, 3)
	corner(glow, 20)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1 - 0x55 / 255),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = glow
	fadeAdd(fade, glow, "BackgroundTransparency")
	local gun = frame(card, "Gun", UDim2.fromOffset(12, 62 - 32), UDim2.fromOffset(CARD_W - 24, 64), nil, 4)
	local gunName = label(card, "GunName", result.Gun, 17, WHITE, 5)
	gunName.Position = UDim2.fromOffset(0, 112 - 10)
	gunName.Size = UDim2.fromOffset(CARD_W, 20)
	gunName.TextTransparency = 0.3
	fadeAdd(fade, gunName, "TextTransparency")
	local pill = frame(card, "Pill", UDim2.fromOffset(10, CARD_H - 66), UDim2.fromOffset(CARD_W - 20, 28), color, 5)
	corner(pill, 14)
	fadeAdd(fade, pill, "BackgroundTransparency")
	local tier = label(pill, "Tier", CrateOverlay.tierLabel(result.Rarity), 20, INK_DARK, 6)
	tier.Size = UDim2.fromScale(1, 1)
	tier.Position = UDim2.fromOffset(0, 1)
	fadeAdd(fade, tier, "TextTransparency")
	local skinName = label(card, "SkinName", result.Name, 22, WHITE, 5)
	skinName.Position = UDim2.fromOffset(8, CARD_H - 20 - 13)
	skinName.Size = UDim2.fromOffset(CARD_W - 16, 26)
	skinName.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 22
	limit.MinTextSize = 8
	limit.Parent = skinName
	fadeAdd(fade, skinName, "TextTransparency")
	if result.Dupe and result.Refund > 0 then
		local tag = frame(card, "Dupe", UDim2.fromOffset(CARD_W - 82, -12), UDim2.fromOffset(92, 30), Color3.fromHex("#FFD447"), 7)
		corner(tag, 15)
		local tagStroke = stroke(tag, INK_DARK, 2, true)
		local amount = label(tag, "Amount", "+" .. tostring(result.Refund), 20, INK_DARK, 8)
		amount.Size = UDim2.fromScale(1, 1)
		amount.Position = UDim2.fromOffset(0, 1)
		fadeAdd(fade, tag, "BackgroundTransparency")
		fadeAdd(fade, tagStroke, "Transparency")
		fadeAdd(fade, amount, "TextTransparency")
	end
	local tint = CrateOverlay.iconTint(result.SkinId)
	local shown = false
	local ok = pcall(function()
		shown = WeaponIcon.Set(gun, result.ItemId, Vector2.new(1, 1), "Sketch")
		if shown then
			WeaponIcon.SetTint(gun, tint, 0)
		end
	end)
	return { Frame = card, Fade = fade, Gun = gun, Tint = tint, IconShown = ok and shown }
end

------------------------------------------------------------------------------------------------
-- The overlay
------------------------------------------------------------------------------------------------

type Opening = {
	SessionId: string,
	StartAt: number,
	OpenAt: number,
	EndAt: number,
	Best: number,
	Tier: string,
	Count: number,
	SlamText: string?,
	SlamLife: number,
	BurstLife: number?,
	Results: { Result },
	Cards: { Card },
	Strip: Frame?,
	StripScale: UIScale?,
}

type FeedItem = { Feed: CrateFeed.Feed, At: number }

function CrateOverlay.new(parent: Instance, options: { Reduced: (() -> boolean)? }?): Overlay
	local opts = options or {}
	local gui = Instance.new("ScreenGui")
	gui.Name = CrateOverlay.GuiName
	gui.DisplayOrder = CrateOverlay.DisplayOrder
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = true

	-- edge burst (one CanvasGroup: the blobs overlap without darker seams; hidden = not drawn)
	local burst = Instance.new("CanvasGroup")
	burst.Name = "Burst"
	burst.BackgroundTransparency = 1
	burst.BorderSizePixel = 0
	burst.Size = UDim2.fromScale(1, 1)
	burst.Visible = false
	burst.ZIndex = 1
	burst.Parent = gui
	local vignette: { Frame } = {}
	for _, edge in {
		{ "Top", UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.34), 90 },
		{ "Bottom", UDim2.fromScale(0, 0.66), UDim2.fromScale(1, 0.34), -90 },
		{ "Left", UDim2.fromScale(0, 0), UDim2.fromScale(0.24, 1), 0 },
		{ "Right", UDim2.fromScale(0.76, 0), UDim2.fromScale(0.24, 1), 180 },
	} do
		local f = frame(burst, "Vignette" .. (edge[1] :: any), edge[2] :: any, edge[3] :: any, WHITE, 1)
		local g = Instance.new("UIGradient")
		g.Rotation = edge[4] :: any
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		})
		g.Parent = f
		table.insert(vignette, f)
	end
	type Blob = { Holder: Frame, Scale: UIScale, Parts: { Frame }, Drips: { { Body: Frame, Head: Frame, Length: number } }, Radius: number }
	local blobs: { Blob } = {}
	for i, def in BLOBS do
		local radius = def[3]
		local holder = frame(burst, "Blob" .. i, UDim2.fromScale(def[1], def[2]), UDim2.fromOffset(0, 0), nil, 2)
		local scale = Instance.new("UIScale")
		scale.Parent = holder
		local parts: { Frame } = {}
		local function circle(name: string, diameter: number, offset: Vector2)
			local c = frame(holder, name, UDim2.fromOffset(offset.X - diameter / 2, offset.Y - diameter / 2), UDim2.fromOffset(diameter, diameter), WHITE, 2)
			roundCorner(c)
			table.insert(parts, c)
		end
		circle("Main", radius * 1.8, Vector2.zero)
		local a1 = i * 2.1
		circle("Lobe1", radius * 1.0, Vector2.new(math.cos(a1), math.sin(a1)) * radius * 0.6)
		local a2 = a1 + 2.4
		circle("Lobe2", radius * 0.8, Vector2.new(math.cos(a2), math.sin(a2)) * radius * 0.65)
		local drips = {}
		if def[2] == 0 then
			for d = 0, 2 do
				local dx = (d - 1) * radius * 0.45
				local body = frame(holder, "Drip" .. d, UDim2.fromOffset(dx - 9, 0), UDim2.fromOffset(18, 0), WHITE, 2)
				roundCorner(body)
				local head = frame(holder, "DripHead" .. d, UDim2.fromOffset(dx - 14, 0), UDim2.fromOffset(28, 28), WHITE, 2)
				roundCorner(head)
				table.insert(parts, body)
				table.insert(parts, head)
				local m = ((i - 1) + d) % 3
				table.insert(drips, { Body = body, Head = head, Length = radius * (0.5 + 0.35 * m) })
			end
		end
		table.insert(blobs, { Holder = holder, Scale = scale, Parts = parts, Drips = drips, Radius = radius })
	end

	-- slam text
	local slam = label(gui, "Slam", "", SLAM_FONT, WHITE, 20)
	slam.AnchorPoint = Vector2.new(0.5, 0.5)
	slam.Position = UDim2.fromScale(0.5, 0.13)
	slam.Size = UDim2.fromOffset(1400, 150)
	slam.Rotation = -math.deg(0.04)
	slam.Visible = false
	local slamStroke = stroke(slam, INK_DARK, 9)
	local slamScale = Instance.new("UIScale")
	slamScale.Parent = slam
	local slamGradient = Instance.new("UIGradient")
	slamGradient.Color = MYTHIC_SWEEP
	slamGradient.Enabled = false
	slamGradient.Parent = slam

	-- feed pill (lobby)
	local feedFrame = frame(gui, "Feed", UDim2.fromScale(0.5, 0), UDim2.fromOffset(0, 66), Color3.fromRGB(10, 10, 24), 30)
	feedFrame.AnchorPoint = Vector2.new(0.5, 0)
	feedFrame.BackgroundTransparency = 0.15
	feedFrame.AutomaticSize = Enum.AutomaticSize.X
	feedFrame.Visible = false
	corner(feedFrame, 33)
	local feedStroke = stroke(feedFrame, WHITE, 3, true)
	local feedScale = Instance.new("UIScale")
	feedScale.Parent = feedFrame
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 24)
	padding.Parent = feedFrame
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = feedFrame
	local star = frame(feedFrame, "Star", UDim2.new(), UDim2.fromOffset(46, 46), WHITE, 31)
	star.LayoutOrder = 1
	roundCorner(star)
	local starGlyph = label(star, "Glyph", "★", 30, INK_DARK, 32)
	starGlyph.Size = UDim2.fromScale(1, 1)
	local gap1 = frame(feedFrame, "Gap1", UDim2.new(), UDim2.fromOffset(14, 2), nil, 31)
	gap1.LayoutOrder = 2
	local function feedText(name: string, order: number, size: number): TextLabel
		local l = label(feedFrame, name, "", size, WHITE, 31)
		l.LayoutOrder = order
		l.AutomaticSize = Enum.AutomaticSize.X
		l.Size = UDim2.fromOffset(0, 66)
		l.Position = UDim2.fromOffset(0, 1)
		return l
	end
	local msg1 = feedText("Who", 3, 34)
	local msg2 = feedText("What", 4, 34)
	local gap2 = frame(feedFrame, "Gap2", UDim2.new(), UDim2.fromOffset(18, 2), nil, 31)
	gap2.LayoutOrder = 5
	local tierText = feedText("Tier", 6, 18)
	local feedFade: Fade = { Items = {}, Alpha = nil }
	fadeAdd(feedFade, feedFrame, "BackgroundTransparency")
	fadeAdd(feedFade, feedStroke, "Transparency")
	fadeAdd(feedFade, star, "BackgroundTransparency")
	fadeAdd(feedFade, starGlyph, "TextTransparency")
	fadeAdd(feedFade, msg1, "TextTransparency")
	fadeAdd(feedFade, msg2, "TextTransparency")
	fadeAdd(feedFade, tierText, "TextTransparency")

	gui.Parent = parent

	local opening: Opening? = nil
	local feedQueue: { FeedItem } = {}
	local feedNow: FeedItem? = nil
	local feedStart = 0
	local lastScale: { [string]: number } = {}
	local destroyed = false

	local self = {} :: Overlay
	self.Gui = gui

	local function viewport(): Vector2
		local size = gui.AbsoluteSize
		if size.X < 2 or size.Y < 2 then
			return CrateOverlay.Design
		end
		return size
	end

	local function setScale(key: string, scale: UIScale, value: number)
		if lastScale[key] ~= value then
			lastScale[key] = value
			scale.Scale = value
		end
	end

	local function dropStrip(current: Opening)
		for _, card in current.Cards do
			pcall(WeaponIcon.Clear, card.Gun)
		end
		table.clear(current.Cards)
		if current.Strip ~= nil then
			(current.Strip :: Frame):Destroy()
			current.Strip = nil
			current.StripScale = nil
		end
	end

	function self.ClearOpening(_self: Overlay)
		local current = opening
		opening = nil
		if current ~= nil then
			dropStrip(current)
		end
		slam.Visible = false
		burst.Visible = false
	end

	function self.Begin(_self: Overlay, data: any, times: any)
		if destroyed or type(data) ~= "table" or type(times) ~= "table" then
			return
		end
		self:ClearOpening()
		local items = if type(data.Items) == "table" then data.Items else {}
		local results = CrateOverlay.sortResults(items)
		local best = if type(data.Best) == "number" then data.Best else 1
		local tier = "Common"
		if results[1] ~= nil then
			best = math.max(best, results[1].Order)
			tier = results[1].Rarity
		end
		if CrateConfig.tierOrder(tier) < best then
			tier = CrateConfig.Tiers[math.clamp(best, 1, #CrateConfig.Tiers)]
		end
		local startAt = if type(data.StartAt) == "number" then data.StartAt else 0
		local slamText, slamLife = CrateOverlay.slamFor(best)
		local current: Opening = {
			SessionId = tostring(data.SessionId),
			StartAt = startAt,
			OpenAt = startAt + (times.Open or 0),
			EndAt = startAt + (times.End or 0),
			Best = best,
			Tier = tier,
			Count = #results,
			SlamText = slamText,
			SlamLife = slamLife,
			BurstLife = CrateOverlay.burstFor(best),
			Results = results,
			Cards = {},
			Strip = nil,
			StripScale = nil,
		}
		local color = CrateOverlay.tierColor(tier)
		if slamText ~= nil then
			slam.Text = slamText
			slam.TextColor3 = if tier == "Mythic" then WHITE else color
			slamGradient.Enabled = tier == "Mythic"
		end
		for _, f in vignette do
			f.BackgroundColor3 = color
		end
		for _, blob in blobs do
			for _, part in blob.Parts do
				part.BackgroundColor3 = color
			end
		end
		if #results >= 2 then
			local width = CrateOverlay.stripWidth(#results)
			local strip = frame(gui, "Results", UDim2.new(0.5, 0, 1, 0), UDim2.fromOffset(width, CARD_H + 96), Color3.fromRGB(8, 8, 20), 2)
			strip.AnchorPoint = Vector2.new(0.5, 1)
			strip.BackgroundTransparency = 0.4
			strip.Visible = false
			corner(strip, 30)
			local scale = Instance.new("UIScale")
			scale.Parent = strip
			local title = label(strip, "Title", "UNBOXED ×" .. tostring(#results), 40, WHITE, 3)
			title.Position = UDim2.fromOffset(0, 34 - 25)
			title.Size = UDim2.fromOffset(width, 50)
			stroke(title, INK_DARK, 4)
			for slot, result in results do
				table.insert(current.Cards, buildCard(strip, result, slot))
			end
			current.Strip = strip
			current.StripScale = scale
			lastScale.Strip = -1
		end
		opening = current
	end

	function self.Feed(_self: Overlay, feed: CrateFeed.Feed, at: number)
		if destroyed then
			return
		end
		if #feedQueue >= CrateFeed.MaxQueue then
			table.remove(feedQueue, 1)
		end
		table.insert(feedQueue, { Feed = feed, At = at })
		table.sort(feedQueue, function(a: FeedItem, b: FeedItem): boolean
			return a.At < b.At
		end)
	end

	local function stepSlam(current: Opening, now: number, px: number)
		local text = current.SlamText
		local k = if current.SlamLife > 0 then (now - current.OpenAt) / current.SlamLife else -1
		if text == nil or k <= 0 or k >= 1 then
			slam.Visible = false
			return
		end
		slam.Visible = true
		local inK = clamp01(k / 0.18)
		local outK = clamp01((k - 0.75) / 0.25)
		local s = (2.2 - 1.2 * backOut(inK, 2.4)) * (1 - 0.15 * outK)
		setScale("Slam", slamScale, s * px * SLAM_BOOST)
		slam.TextTransparency = outK
		slamStroke.Transparency = outK
		if slamGradient.Enabled then
			local sweep = (now % 1)
			slamGradient.Offset = Vector2.new(sweep - 0.5, 0)
		end
	end

	local function stepBurst(current: Opening, now: number, px: number)
		local life = current.BurstLife
		local reduced = opts.Reduced ~= nil and (opts.Reduced :: () -> boolean)()
		local k = if life ~= nil then (now - current.OpenAt) / life else -1
		if life == nil or reduced or k <= 0 or k >= 1 then
			burst.Visible = false
			return
		end
		burst.Visible = true
		burst.GroupTransparency = 1 - (1 - easeOut(k)) * 0.7
		local grow = easeOut(clamp01(k / 0.25))
		local drip = clamp01(k * 3)
		for _, blob in blobs do
			blob.Scale.Scale = math.max(grow * px, 0.001)
			for _, d in blob.Drips do
				local length = d.Length * drip + blob.Radius * 0.6
				d.Body.Size = UDim2.fromOffset(18, length)
				d.Head.Position = UDim2.fromOffset(d.Head.Position.X.Offset, length - 14)
			end
		end
	end

	local function stepStrip(current: Opening, now: number, view: Vector2)
		local strip = current.Strip
		local scale = current.StripScale
		if strip == nil or scale == nil then
			return
		end
		local kIn = (now - current.OpenAt - CrateOverlay.StripDelay) / CrateOverlay.StripIn
		local kOut = (now - current.EndAt - CrateOverlay.StripLinger) / CrateOverlay.StripOut
		if kIn <= 0 or kOut >= 1 then
			strip.Visible = false
			return
		end
		local k = clamp01(kIn)
		local stripScale = CrateOverlay.stripScale(view, current.Count)
		if lastScale.Strip ~= stripScale then
			lastScale.Strip = stripScale;
			(scale :: UIScale).Scale = stripScale
		end
		local slide = (1 - easeOut(k)) * 260 + clamp01(kOut) ^ 2 * 360
		strip.Position = UDim2.new(0.5, 0, 1, math.floor((-20 + slide) * stripScale + 0.5))
		strip.Visible = true
		for j, card in current.Cards do
			local kk = clamp01(k * 1.6 - (j - 1) * 0.06)
			local alpha = clamp01(kk * 2)
			if kk <= 0 then
				alpha = 0
			end
			card.Frame.Visible = kk > 0
			local x = 26 + (j - 1) * (CARD_W + CARD_GAP)
			card.Frame.Position = UDim2.fromOffset(x, 70 + (1 - backOut(kk, 1.8)) * 40)
			if card.Fade.Alpha ~= alpha then
				fadeApply(card.Fade, alpha)
				if card.IconShown then
					pcall(WeaponIcon.SetTint, card.Gun, card.Tint, 1 - alpha)
				end
			end
		end
	end

	local function stepFeed(now: number, view: Vector2)
		if feedNow ~= nil and now - feedStart >= CrateFeed.Hold then
			feedNow = nil
		end
		if feedNow == nil and feedQueue[1] ~= nil and feedQueue[1].At <= now then
			local item = table.remove(feedQueue, 1) :: FeedItem
			feedNow = item
			feedStart = item.At
			if now - feedStart >= CrateFeed.Hold * 0.5 then
				feedStart = now -- a line that waited too long still gets its full time
			end
			local color = CrateOverlay.tierColor(item.Feed.Rarity)
			msg1.Text = if item.Feed.Name ~= "" then item.Feed.Name .. " unboxed " else ""
			msg1.Visible = item.Feed.Name ~= ""
			msg2.Text = item.Feed.Item
			msg2.TextColor3 = color
			tierText.Text = CrateOverlay.tierLabel(item.Feed.Rarity)
			tierText.TextColor3 = color
			star.BackgroundColor3 = color
			feedStroke.Color = color
		end
		local current = feedNow
		if current == nil then
			feedFrame.Visible = false
			return
		end
		local k = (now - feedStart) / CrateFeed.Hold
		local inK = easeOut(clamp01(k / 0.12))
		local outK = clamp01((k - 0.85) / 0.15)
		local scale = CrateOverlay.uiScale(view, nil)
		scale = math.min(scale, view.X / 1100)
		setScale("Feed", feedScale, scale)
		feedFrame.Position = UDim2.new(0.5, 0, 0, math.floor((120 - (1 - inK) * 80) * scale + 0.5))
		feedFrame.Visible = true
		fadeApply(feedFade, 1 - outK)
	end

	function self.Step(_self: Overlay, now: number)
		if destroyed then
			return
		end
		local view = viewport()
		local px = CrateOverlay.uiScale(view, nil)
		local current = opening
		if current ~= nil then
			stepSlam(current, now, px)
			stepBurst(current, now, px)
			stepStrip(current, now, view)
			local stripGone = current.Strip == nil or now >= current.EndAt + CrateOverlay.StripLinger + CrateOverlay.StripOut
			local slamGone = now >= current.OpenAt + math.max(current.SlamLife, current.BurstLife or 0)
			if stripGone and slamGone and now >= current.OpenAt then
				self:ClearOpening()
			end
		else
			slam.Visible = false
			burst.Visible = false
		end
		stepFeed(now, view)
	end

	function self.IsBusy(_self: Overlay, now: number): boolean
		return opening ~= nil or feedNow ~= nil or #feedQueue > 0
	end

	function self.Clear(_self: Overlay)
		self:ClearOpening()
		table.clear(feedQueue)
		feedNow = nil
		feedFrame.Visible = false
	end

	function self.Inspect(_self: Overlay): { [string]: any }
		local current = opening
		local cards = {}
		local strip = if current ~= nil then current.Strip else nil
		if current ~= nil then
			for _, card in current.Cards do
				table.insert(cards, {
					SkinId = card.Frame:GetAttribute("SkinId"),
					Rarity = card.Frame:GetAttribute("Rarity"),
					Visible = card.Frame.Visible,
					Dupe = if card.Frame:FindFirstChild("Dupe") ~= nil then ((card.Frame :: any).Dupe.Amount :: TextLabel).Text else nil,
					Icon = card.IconShown,
				})
			end
		end
		return {
			Opening = if current ~= nil
				then { SessionId = current.SessionId, Best = current.Best, Tier = current.Tier, Count = current.Count }
				else nil,
			Slam = { Visible = slam.Visible, Text = slam.Text },
			Burst = { Visible = burst.Visible },
			Strip = {
				Exists = strip ~= nil,
				Visible = strip ~= nil and (strip :: Frame).Visible,
				Title = if strip ~= nil then ((strip :: any).Title :: TextLabel).Text else nil,
				Cards = cards,
			},
			Feed = {
				Visible = feedFrame.Visible,
				Text = if feedNow ~= nil then (feedNow :: FeedItem).Feed.Text else nil,
				Queue = #feedQueue,
			},
		}
	end

	function self.Destroy(_self: Overlay)
		if destroyed then
			return
		end
		self:Clear()
		destroyed = true
		gui:Destroy()
	end

	return self
end

return table.freeze(CrateOverlay)
