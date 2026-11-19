--!strict
--[[
	QuestToast (2026-10-11, user request: "make this live within the gameplay"; reference/quest_toast_live/CHANGES.md)
	— the "Quest Completed" banner (Figma QuestCompleted 703:151 -> StarterGui.UI.QuestCompletedScreen) for the local
	player's own completed quests. QuestController binds it and feeds it QuestEvents: Started when the quest's coin
	eruption starts (after a respawn when splatted; in the lobby for a quest the round's end paid), Finished when its
	coins are in. While it is bound the HUD's own "QUEST COMPLETE!" call-out stands down (QuestEvents.hasBanner).

	One banner at a time (several queue, Timing.Gap apart):
	  0 s        it pops up in front of everything (its own screen, ScreenPolicy layer "Toast": over the HUD, the death
	             screen, the map and the lobby's menus): the banner grows from x0.15 past x1.07, the check stamps in, the
	             glow behind the whole pill (Banner.Glow's UIShadow) flares and settles
	  then       the glow breathes and a light band (Clip.Shine) sweeps across the whole frame every Shine.Every s
	  hold       at least HoldMin (3) s and until the eruption's coins are in plus Timing.After, at most HoldMax (5) s (the
	             screen's attributes); cut short when the round-end show starts
	  leaving    (the user's reference video) the pill closes in on its check, the words and the reward cut off by its
	             edge (Clip, a CanvasGroup), then the check badge zooms into the top right (Screen.FlyTarget), shrinking
	             away
	In a round, the HUD parts it covers (the screen's CoverScreen / CoverParts attributes: the team score bar and the
	players' kill bar) shrink away as it pops up and land again as it leaves (a runtime UIScale "QuestCover" on each;
	a part that already has a UIScale is hidden with Visible instead).
	Texts: Subtitle and Reward.Amount from the screen's SubtitleFormat / AmountFormat ({amount} with thousands commas,
	{kind}, {quest}); the Title as authored. A non-coin reward hides Reward.Coin.
	Everything is written on the screen's own clone (its transition is "None", so no fade owns a transparency) and put
	back as authored when each banner ends. Reduced motion: no pop, stamp, sweep or zoom; it appears, holds and goes.

	Pure (specs sample any instant):
	  QuestToast.holdEnd(doneAfter?, holdMin, holdMax) -> number?   seconds after the start the hold ends (nil: coins
	                                                                still coming; the caller uses holdMax meanwhile)
	  QuestToast.pose(t, holdEnd, look?, reduced?) -> Pose            the whole look `t` s after the start
	  QuestToast.format(pattern, info) -> string                      QuestToast.commas(n) -> string
	  QuestToast.textEdge(part, right) -> number?                     where a HUD part's words start / end (px)
	  QuestToast.Timing / QuestToast.Look (defaults; the template's attributes override the Look)
	Runtime:
	  QuestToast.bind(gui, options?) -> Toast?     nil when the screen has no Screen.Banner (or its parts)
	    options { Show: () -> ()?, Hide: () -> ()?, CoverRoot: () -> Instance?, Interrupted: (lobby: boolean) -> boolean?,
	              Reduced: () -> boolean? }
	  :Queue(info, now) -> boolean     info { Key, Text?, Amount, Kind?, Lobby?, Claim? } (QuestEvents.Showing)
	  (2026-11-04, Missions build, ms-systems) info.Claim = true: a finished daily mission, which pays nothing until its CLAIM
	  (Missions D3): the Subtitle reads the screen's ClaimFormat attribute (default "Claim it in Missions") instead of
	  SubtitleFormat; MissionsController queues it on Notify MissionComplete (Done right away: no coins in flight).
	  :Done(key, now)                  its coins are in
	  :Step(now)   :Clear()   :Inspect() -> { [string]: any }   :Destroy()
	Owner: quest banner session (2026-10-11).
]]

local QuestToast = {}
QuestToast.__index = QuestToast

export type Look = {
	GlowRest: number, -- the glow's transparency while it holds
	GlowPulse: number, -- how far it breathes (Rest .. Rest + Pulse)
	GlowPeriod: number, -- seconds per breath
	GlowFlare: number, -- its transparency at the pop's flare
	ShineEvery: number, -- seconds between sweeps
	ShineDuration: number, -- seconds per sweep
}

export type Pose = {
	Phase: string, -- "Pop" | "Hold" | "Close" | "Fly" | "Back" | "Done"
	Scale: number, -- the banner's pop
	Check: number, -- the check's stamp (0 = not in yet)
	Close: number, -- 0 open .. 1 closed on the check
	Fly: number, -- 0 .. 1 of the way to the target (eased)
	FlyScale: number, -- the badge's size while it flies
	Banner: boolean, -- the banner shows (false once it has flown away)
	Glow: number, -- the glow's transparency
	Shine: number?, -- the light band's gradient offset (-1 .. 1), nil = no sweep now
	Cover: number, -- the covered HUD parts' scale (0 = away)
	Beam: number, -- (2026-10-11) the light beam's GroupTransparency (1 = off)
	Finish: number, -- seconds after the start when everything is over
}

type Item = {
	Key: string,
	Text: string,
	Amount: number,
	Kind: string,
	Lobby: boolean,
	Claim: boolean, -- (2026-11-04, Missions build) a daily mission: "Claim it in Missions", nothing paid yet
	At: number, -- queued at
	DoneAt: number?, -- its coins are in
}

type Base = { Position: UDim2, Size: UDim2, Visible: boolean }

type Cover = { Part: GuiObject, Scale: UIScale?, Visible: boolean }

type Active = {
	Item: Item,
	Start: number,
	CutAt: number?, -- the round-end show cut the hold short at this t
	Covers: { Cover },
	Fly: { Center: Vector2, Badge: Vector2, Offset: Vector2, Target: Vector2 }?,
	Pose: Pose?,
}

export type Options = {
	Show: (() -> ())?,
	Hide: (() -> ())?,
	CoverRoot: (() -> Instance?)?,
	Interrupted: ((lobby: boolean) -> boolean)?,
	Reduced: (() -> boolean)?,
}

type Fields = {
	_gui: ScreenGui,
	_options: Options,
	_banner: GuiObject,
	_glow: GuiObject,
	_light: UIShadow?,
	_plate: GuiObject,
	_outline: GuiObject?,
	_clip: GuiObject,
	_content: GuiObject,
	_shine: GuiObject?,
	_beam: CanvasGroup?, -- (2026-10-11) the light beam from the top of the screen
	_beamBase: number,
	_band: UIGradient?,
	_check: GuiObject,
	_pill: { GuiObject }, -- Glow, Plate, Outline, Clip: the pill's box
	_target: GuiObject?,
	_subtitle: TextLabel?,
	_amountLabels: { TextLabel },
	_coin: GuiObject?,
	_pop: UIScale,
	_stamp: UIScale,
	_base: { [GuiObject]: Base },
	_lightBase: number,
	_subtitleBase: string,
	_amountBase: string,
	_coinVisible: boolean,
	_queue: { Item },
	_active: Active?,
	_nextAt: number,
	_shown: number, -- banners shown (Inspect)
}

export type Toast = typeof(setmetatable({} :: Fields, QuestToast))

QuestToast.Timing = table.freeze({
	PopFrom = 0.15, -- the banner grows from this size
	PopPeak = 1.07,
	PopHit = 0.2, -- s to the peak
	PopSettle = 0.22, -- s from the peak to rest
	CheckAt = 0.12, -- the check stamps in this long after the start
	CheckFrom = 1.7,
	CheckDip = 0.94,
	CheckHit = 0.12,
	CheckSettle = 0.14,
	GlowIn = 0.12, -- s to the flare
	GlowSettle = 0.6, -- s from the flare to its resting breath
	ShineAt = 0.35, -- the first sweep starts
	After = 0.6, -- it holds this long after the coins are in
	Close = 0.3, -- the pill closing in on its check (reference video: 5.12 -> 5.40 s)
	Fly = 0.34, -- the badge zooming into the top right (reference video: ~0.25-0.3 s)
	FlyScale = 0.06, -- the badge's size when it arrives
	CoverOut = 0.16, -- the covered HUD parts shrink away
	CoverBack = 0.12, -- they start landing this long after the pill starts closing
	CoverLand = 0.36,
	CoverFrom = 0.55,
	CoverPeak = 1.05,
	Gap = 0.2, -- s between two banners
	Stale = 12, -- a waiting banner whose coins landed this long ago is dropped
	Queue = 4, -- banners waiting at most
})

local T = QuestToast.Timing

QuestToast.Look = table.freeze({
	GlowRest = 0.3,
	GlowPulse = 0.25,
	GlowPeriod = 1.6,
	GlowFlare = 0,
	ShineEvery = 2,
	ShineDuration = 0.6,
} :: Look)

local DEFAULT_HOLD_MIN = 3
local DEFAULT_HOLD_MAX = 5
local DEFAULT_SUBTITLE = "You got {amount} {kind}"
local DEFAULT_AMOUNT = "{amount} {kind}"
local DEFAULT_CLAIM = "Claim it in Missions" -- (2026-11-04, Missions build) the screen's ClaimFormat overrides it
local POP_NAME = "QuestPop"
local STAMP_NAME = "QuestStamp"
local COVER_NAME = "QuestCover"
local HIDDEN = 0.001

------------------------------------------------------------------------------------------------
-- Pure
------------------------------------------------------------------------------------------------

local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end

local function clamp01(u: number): number
	return math.clamp(u, 0, 1)
end

local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end

local function inCubic(u: number): number
	return u * u * u
end

local function inOutCubic(u: number): number
	return if u < 0.5 then 4 * u * u * u else 1 - (-2 * u + 2) ^ 3 / 2
end

local function inOutSine(u: number): number
	return -(math.cos(math.pi * u) - 1) / 2
end

local function finite(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) ~= math.huge
end

-- 1500 -> "1,500"
function QuestToast.commas(value: number): string
	local whole = math.floor(math.abs(value) + 0.5)
	local text = tostring(whole)
	local out = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return (if value < 0 then "-" else "") .. out
end

-- "You got {amount} {kind}" with info { Amount, Kind, Text }.
function QuestToast.format(pattern: string, info: { [string]: any }): string
	local amount = if finite(info.Amount) then QuestToast.commas(info.Amount) else "0"
	local kind = if type(info.Kind) == "string" and info.Kind ~= "" then info.Kind else "Coins"
	local quest = if type(info.Text) == "string" then info.Text else ""
	local out = pattern:gsub("{amount}", (amount:gsub("%%", "%%%%")))
	out = out:gsub("{kind}", (kind:gsub("%%", "%%%%")))
	out = out:gsub("{quest}", (quest:gsub("%%", "%%%%")))
	return out
end

-- Seconds after the start the hold ends: the coins are in `doneAfter` s after the start (nil = still coming).
function QuestToast.holdEnd(doneAfter: number?, holdMin: number, holdMax: number): number?
	local low = math.max(0, if finite(holdMin) then holdMin else DEFAULT_HOLD_MIN)
	local high = math.max(low, if finite(holdMax) then holdMax else DEFAULT_HOLD_MAX)
	if doneAfter == nil or not finite(doneAfter) then
		return nil
	end
	return math.clamp(doneAfter + T.After, low, high)
end

-- The glow's breathing transparency `t` s after the start (before the fly).
local function glowAt(t: number, look: Look): number
	if t < T.GlowIn then
		return lerp(1, look.GlowFlare, clamp01(t / T.GlowIn))
	end
	local settled = T.GlowIn + T.GlowSettle
	if t < settled then
		return lerp(look.GlowFlare, look.GlowRest, outCubic((t - T.GlowIn) / T.GlowSettle))
	end
	local period = math.max(look.GlowPeriod, 0.05)
	return look.GlowRest + look.GlowPulse * (0.5 - 0.5 * math.cos(2 * math.pi * (t - settled) / period))
end

-- The light band's offset `t` s after the start: sweeps every ShineEvery s that end before the pill closes.
local function shineAt(t: number, closeAt: number, look: Look): number?
	local every = math.max(look.ShineEvery, 0.1)
	local duration = math.clamp(look.ShineDuration, 0.05, every)
	if t < T.ShineAt then
		return nil
	end
	local index = math.floor((t - T.ShineAt) / every)
	local from = T.ShineAt + index * every
	local u = (t - from) / duration
	if u >= 1 or from + duration > closeAt then
		return nil
	end
	return lerp(-1, 1, inOutSine(clamp01(u)))
end

function QuestToast.pose(t: number, holdEnd: number, look: Look?, reduced: boolean?): Pose
	local l = look or QuestToast.Look
	local closeAt = math.max(0, holdEnd)
	local flyAt = closeAt + T.Close
	local flown = flyAt + T.Fly
	local coverAt = closeAt + T.CoverBack
	local landed = coverAt + T.CoverLand
	if reduced then
		local over = t >= closeAt
		return {
			Phase = if over then "Done" else "Hold",
			Scale = 1,
			Check = 1,
			Close = 0,
			Fly = 0,
			FlyScale = 1,
			Banner = not over,
			Glow = l.GlowRest,
			Shine = nil,
			Cover = if over then 1 else 0,
			Beam = if over then 1 else 0,
			Finish = closeAt,
		}
	end
	local finish = math.max(flown, landed)
	-- the pop
	local scale = 1
	if t < T.PopHit then
		scale = lerp(T.PopFrom, T.PopPeak, outCubic(clamp01(t / T.PopHit)))
	elseif t < T.PopHit + T.PopSettle then
		scale = lerp(T.PopPeak, 1, outCubic((t - T.PopHit) / T.PopSettle))
	end
	-- the check's stamp
	local tc = t - T.CheckAt
	local checkScale = 1
	if tc <= 0 then
		checkScale = 0
	elseif tc < T.CheckHit then
		checkScale = lerp(T.CheckFrom, T.CheckDip, outCubic(tc / T.CheckHit))
	elseif tc < T.CheckHit + T.CheckSettle then
		checkScale = lerp(T.CheckDip, 1, outCubic((tc - T.CheckHit) / T.CheckSettle))
	end
	-- closing on the check, then the zoom
	local close = if t < closeAt then 0 elseif t < flyAt then inOutCubic((t - closeAt) / T.Close) else 1
	local fly = if t < flyAt then 0 elseif t < flown then clamp01((t - flyAt) / T.Fly) else 1
	local flyPath = fly * fly -- it speeds up into the corner
	local flyScale = lerp(1, T.FlyScale, fly ^ 1.5)
	-- the glow: breathing until the zoom, then out with the badge
	local glow = glowAt(math.min(t, flyAt), l)
	if t >= flyAt then
		glow = lerp(glow, 1, fly)
	end
	-- the HUD parts it covers: away as it pops up, landing again as it leaves
	local cover = 0
	if t < T.CoverOut then
		cover = 1 - inCubic(clamp01(t / T.CoverOut))
	elseif t >= coverAt then
		local u = t - coverAt
		local hit = T.CoverLand * 0.55
		if u < hit then
			cover = lerp(T.CoverFrom, T.CoverPeak, outCubic(u / hit))
		elseif u < T.CoverLand then
			cover = lerp(T.CoverPeak, 1, outCubic((u - hit) / (T.CoverLand - hit)))
		else
			cover = 1
		end
	end
	-- (2026-10-11, user: "white, stronger, from the top down to the frame") the light beam: in with the flare,
	-- breathing with the glow (up to 35 % fainter), fading out as the pill closes
	local beam = 1
	if t < flyAt then
		local shown = clamp01(t / T.GlowIn)
		local settled = T.GlowIn + T.GlowSettle
		local breath = if t < settled then 0 else (glowAt(t, l) - l.GlowRest) / math.max(l.GlowPulse, 1e-3)
		beam = 1 - shown * (1 - 0.35 * clamp01(breath)) * (1 - close)
	end
	local phase = if t < T.PopHit + T.PopSettle
		then "Pop"
		elseif t < closeAt then "Hold"
		elseif t < flyAt then "Close"
		elseif t < flown then "Fly"
		elseif t < finish then "Back"
		else "Done"
	return {
		Phase = phase,
		Scale = scale,
		Check = checkScale,
		Close = close,
		Fly = flyPath,
		FlyScale = flyScale,
		Banner = t < flown,
		Glow = math.clamp(glow, 0, 1),
		Shine = if t < closeAt then shineAt(t, closeAt, l) else nil,
		Cover = cover,
		Beam = math.clamp(beam, 0, 1),
		Finish = finish,
	}
end

------------------------------------------------------------------------------------------------
-- Runtime
------------------------------------------------------------------------------------------------

local function numberAttr(object: Instance?, name: string, default: number): number
	local value = if object ~= nil then object:GetAttribute(name) else nil
	return if finite(value) then value :: number else default
end

local function stringAttr(object: Instance?, name: string, default: string): string
	local value = if object ~= nil then object:GetAttribute(name) else nil
	return if type(value) == "string" then value else default
end

local function guiChild(parent: Instance?, name: string): GuiObject?
	local child = if parent ~= nil then parent:FindFirstChild(name) else nil
	return if child ~= nil and child:IsA("GuiObject") then child else nil
end

local function runtimeScale(parent: Instance, name: string): UIScale
	local existing = parent:FindFirstChild(name)
	if existing ~= nil and existing:IsA("UIScale") then
		return existing
	end
	local scale = Instance.new("UIScale")
	scale.Name = name
	scale.Archivable = false
	scale.Scale = 1
	scale.Parent = parent
	return scale
end

-- The HUD parts named by "A.B, C.D" under `root` (paths of child names).
function QuestToast.resolve(root: Instance?, paths: string): { GuiObject }
	local parts: { GuiObject } = {}
	if root == nil then
		return parts
	end
	for raw in string.gmatch(paths, "[^,]+") do
		local path = raw:match("^%s*(.-)%s*$") or ""
		local node: Instance? = root
		for name in string.gmatch(path, "[^%.]+") do
			node = if node ~= nil then node:FindFirstChild(name) else nil
		end
		if path ~= "" and node ~= nil and node:IsA("GuiObject") then
			table.insert(parts, node)
		end
	end
	return parts
end

-- The look's numbers from the template (Glow / Shine attributes), else the defaults.
local function lookOf(self: Toast): Look
	local glow, shine = self._glow, self._shine
	return {
		GlowRest = numberAttr(glow, "Rest", QuestToast.Look.GlowRest),
		GlowPulse = numberAttr(glow, "Pulse", QuestToast.Look.GlowPulse),
		GlowPeriod = numberAttr(glow, "Period", QuestToast.Look.GlowPeriod),
		GlowFlare = numberAttr(glow, "Flare", QuestToast.Look.GlowFlare),
		ShineEvery = numberAttr(shine, "Every", QuestToast.Look.ShineEvery),
		ShineDuration = numberAttr(shine, "Duration", QuestToast.Look.ShineDuration),
	}
end

function QuestToast.bind(gui: ScreenGui, options: Options?): Toast?
	local screen = gui:FindFirstChild("Screen")
	local banner = guiChild(screen, "Banner")
	local glow = guiChild(banner, "Glow")
	local plate = guiChild(banner, "Plate")
	local clip = guiChild(banner, "Clip")
	local content = guiChild(clip, "Content")
	local check = guiChild(banner, "Check")
	if banner == nil or glow == nil or plate == nil or clip == nil or content == nil or check == nil then
		return nil
	end
	local light = glow:FindFirstChildOfClass("UIShadow")
	local shine = guiChild(clip, "Shine")
	local beamObject = banner:FindFirstChild("Beam")
	local beam = if beamObject ~= nil and beamObject:IsA("CanvasGroup") then beamObject else nil
	local band = if shine ~= nil then shine:FindFirstChildOfClass("UIGradient") else nil
	local subtitleObject = content:FindFirstChild("Subtitle")
	local subtitle = if subtitleObject ~= nil and subtitleObject:IsA("TextLabel") then subtitleObject else nil
	local reward = content:FindFirstChild("Reward")
	local amountObject = if reward ~= nil then reward:FindFirstChild("Amount") else nil
	local amountLabels: { TextLabel } = {}
	if amountObject ~= nil then
		if amountObject:IsA("TextLabel") then
			table.insert(amountLabels, amountObject)
		else
			for _, name in { "Shadow", "Text" } do
				local label = amountObject:FindFirstChild(name)
				if label ~= nil and label:IsA("TextLabel") then
					table.insert(amountLabels, label)
				end
			end
		end
	end
	local coin = guiChild(reward, "Coin")
	local outline = guiChild(banner, "Outline")
	local pill: { GuiObject } = { glow, plate }
	if outline ~= nil then
		table.insert(pill, outline)
	end
	table.insert(pill, clip)
	local saved: { GuiObject } = { banner, content, check }
	for _, part in pill do
		table.insert(saved, part)
	end
	if shine ~= nil then
		table.insert(saved, shine)
	end
	if beam ~= nil then
		table.insert(saved, beam)
	end
	local base: { [GuiObject]: Base } = {}
	for _, part in saved do
		base[part] = { Position = part.Position, Size = part.Size, Visible = part.Visible }
	end
	local fields: Fields = {
		_gui = gui,
		_options = options or {},
		_banner = banner,
		_glow = glow,
		_light = light,
		_plate = plate,
		_outline = outline,
		_clip = clip,
		_content = content,
		_shine = shine,
		_beam = beam,
		_beamBase = if beam ~= nil then beam.GroupTransparency else 0,
		_band = band,
		_check = check,
		_pill = pill,
		_target = guiChild(screen, "FlyTarget"),
		_subtitle = subtitle,
		_amountLabels = amountLabels,
		_coin = coin,
		_pop = runtimeScale(banner, POP_NAME),
		_stamp = runtimeScale(check, STAMP_NAME),
		_base = base,
		_lightBase = if light ~= nil then light.Transparency else 0,
		_subtitleBase = if subtitle ~= nil then subtitle.Text else "",
		_amountBase = if #amountLabels > 0 then amountLabels[1].Text else "",
		_coinVisible = if coin ~= nil then coin.Visible else true,
		_queue = {},
		_active = nil,
		_nextAt = -math.huge,
		_shown = 0,
	}
	return setmetatable(fields, QuestToast)
end

local function reduced(self: Toast): boolean
	local callback = self._options.Reduced
	if callback == nil then
		return false
	end
	local ok, value = pcall(callback)
	return ok and value == true
end

-- Every part back as authored (also the covered HUD parts).
local function restore(self: Toast, active: Active?)
	for part, saved in self._base do
		part.Position = saved.Position
		part.Size = saved.Size
		part.Visible = saved.Visible
	end
	self._pop.Scale = 1
	self._stamp.Scale = 1
	if self._light ~= nil then
		(self._light :: UIShadow).Transparency = self._lightBase
	end
	if self._band ~= nil then
		(self._band :: UIGradient).Offset = Vector2.new(-1, 0)
	end
	if self._beam ~= nil then
		(self._beam :: CanvasGroup).GroupTransparency = self._beamBase
	end
	if active ~= nil then
		for _, cover in active.Covers do
			if cover.Scale ~= nil then
				(cover.Scale :: UIScale):Destroy()
			else
				cover.Part.Visible = cover.Visible
			end
		end
		table.clear(active.Covers)
	end
end

local function call(callback: (() -> ())?)
	if callback ~= nil then
		local ok, err = pcall(callback)
		if not ok then
			warn("QuestToast: " .. tostring(err))
		end
	end
end

-- The screen's numbers for one banner.
local function holdEndOf(self: Toast, active: Active, t: number): number
	local gui = self._gui
	local holdMin = numberAttr(gui, "HoldMin", DEFAULT_HOLD_MIN)
	local holdMax = numberAttr(gui, "HoldMax", DEFAULT_HOLD_MAX)
	local doneAt = active.Item.DoneAt
	local hold = QuestToast.holdEnd(if doneAt ~= nil then doneAt - active.Start else nil, holdMin, holdMax)
		or math.max(holdMin, holdMax)
	if active.CutAt ~= nil then
		hold = math.min(hold, active.CutAt :: number)
	end
	return hold
end

local function fill(self: Toast, item: Item)
	local info = { Amount = item.Amount, Kind = item.Kind, Text = item.Text }
	local subtitle = self._subtitle
	if subtitle ~= nil then
		-- (2026-11-04, Missions build) a finished daily mission pays nothing yet: "Claim it in Missions"
		local pattern = if item.Claim
			then stringAttr(self._gui, "ClaimFormat", DEFAULT_CLAIM)
			else stringAttr(self._gui, "SubtitleFormat", DEFAULT_SUBTITLE)
		subtitle.Text = QuestToast.format(pattern, info)
	end
	local amount = QuestToast.format(stringAttr(self._gui, "AmountFormat", DEFAULT_AMOUNT), info)
	for _, label in self._amountLabels do
		label.Text = amount
	end
	if self._coin ~= nil then
		(self._coin :: GuiObject).Visible = self._coinVisible and item.Kind == "Coins"
	end
end

-- The HUD parts this banner covers (a round only): each gets a "QuestCover" UIScale (or Visible when it has one).
local function coversOf(self: Toast, item: Item): { Cover }
	local covers: { Cover } = {}
	local getRoot = self._options.CoverRoot
	if item.Lobby or getRoot == nil then
		return covers
	end
	local ok, root = pcall(getRoot)
	if not ok or root == nil then
		return covers
	end
	for _, part in QuestToast.resolve(root, stringAttr(self._gui, "CoverParts", "")) do
		local own = part:FindFirstChild(COVER_NAME)
		local other = part:FindFirstChildOfClass("UIScale")
		if other ~= nil and other ~= own then
			table.insert(covers, { Part = part, Scale = nil, Visible = part.Visible }) -- never a second UIScale
		else
			table.insert(covers, { Part = part, Scale = runtimeScale(part, COVER_NAME), Visible = part.Visible })
		end
	end
	return covers
end

-- The banner's authored box on screen, in pixels (from the layout, not the UIScales): centre, size, and the screen's
-- scale factor against the design size.
local function bannerLayout(self: Toast): { Center: Vector2, Width: number, Height: number, K: number }?
	local banner = self._banner
	local parent = banner.Parent
	if parent == nil or not parent:IsA("GuiObject") then
		return nil
	end
	local area = (parent :: GuiObject).AbsoluteSize
	if area.X <= 0 or area.Y <= 0 then
		return nil
	end
	local saved = self._base[banner]
	local ratio = banner:FindFirstChildOfClass("UIAspectRatioConstraint")
	local width = saved.Size.X.Scale * area.X
	local height = saved.Size.Y.Scale * area.Y
	if ratio ~= nil and ratio.AspectRatio > 0 then
		local aspect = ratio.AspectRatio
		if width / height > aspect then
			width = height * aspect
		else
			height = width / aspect
		end
	end
	local origin = (parent :: GuiObject).AbsolutePosition
	local center = origin + Vector2.new(saved.Position.X.Scale * area.X, saved.Position.Y.Scale * area.Y)
	local k = math.min(area.X / numberAttr(self._gui, "DesignWidth", 1920), area.Y / numberAttr(self._gui, "DesignHeight", 1080))
	return { Center = center, Width = width, Height = height, K = k }
end

-- Where the badge flies from / to, in screen pixels.
local function flyGeometry(self: Toast): { Center: Vector2, Badge: Vector2, Offset: Vector2, Target: Vector2 }?
	local target = self._target
	local layout = bannerLayout(self)
	if target == nil or layout == nil then
		return nil
	end
	local checkBase = self._base[self._check]
	local offset = Vector2.new((checkBase.Position.X.Scale - 0.5) * layout.Width, (checkBase.Position.Y.Scale - 0.5) * layout.Height)
	local goal = (target :: GuiObject).AbsolutePosition + (target :: GuiObject).AbsoluteSize / 2
	return { Center = layout.Center, Badge = layout.Center + offset, Offset = offset, Target = goal }
end

-- The left (right = false) or right end of the words drawn in a HUD part (its TextLabels), in screen pixels.
function QuestToast.textEdge(part: Instance, right: boolean): number?
	local labels: { TextLabel } = {}
	if part:IsA("TextLabel") then
		table.insert(labels, part)
	end
	for _, d in part:GetDescendants() do
		if d:IsA("TextLabel") then
			table.insert(labels, d)
		end
	end
	local best: number? = nil
	for _, label in labels do
		if label.Visible and label.Text ~= "" and label.AbsoluteSize.X > 0 then
			local width = math.min(label.TextBounds.X, label.AbsoluteSize.X)
			local slack = label.AbsoluteSize.X - width
			local align = label.TextXAlignment
			local left = label.AbsolutePosition.X
				+ (if align == Enum.TextXAlignment.Left then 0 elseif align == Enum.TextXAlignment.Right then slack else slack / 2)
			local edge = if right then left + width else left
			if best == nil or (right and edge > (best :: number)) or (not right and edge < (best :: number)) then
				best = edge
			end
		end
	end
	return best
end

-- (2026-10-11, user: "stretch the glow ... from the beginning of the 'First To 100!' & the end of 'Team Deathmatch'")
-- In a round the light beam spans from the start of the HUD's goal words to the end of its mode words (the Beam's
-- SpanFrom / SpanTo attributes: paths under the HUD's Screen; SpanPad design px past each end), else as authored.
local function spanBeam(self: Toast, item: Item)
	local beam = self._beam
	if beam == nil then
		return
	end
	local saved = self._base[beam :: GuiObject]
	beam.Position = saved.Position
	beam.Size = saved.Size
	local getRoot = self._options.CoverRoot
	local from, to = beam:GetAttribute("SpanFrom"), beam:GetAttribute("SpanTo")
	if item.Lobby or getRoot == nil or type(from) ~= "string" or type(to) ~= "string" then
		return
	end
	local ok, root = pcall(getRoot)
	if not ok or root == nil then
		return
	end
	local first = QuestToast.resolve(root, from)[1]
	local last = QuestToast.resolve(root, to)[1]
	local layout = bannerLayout(self)
	if first == nil or last == nil or layout == nil then
		return
	end
	local left = QuestToast.textEdge(first, false)
	local right = QuestToast.textEdge(last, true)
	if left == nil or right == nil or (right :: number) <= (left :: number) then
		return
	end
	local pad = numberAttr(beam, "SpanPad", 0) * layout.K
	local l, r = (left :: number) - pad, (right :: number) + pad
	beam.Position = UDim2.new(UDim.new(0.5 + ((l + r) / 2 - layout.Center.X) / layout.Width, 0), saved.Position.Y)
	beam.Size = UDim2.new(UDim.new((r - l) / layout.Width, 0), saved.Size.Y)
end

-- The pill's box (Glow, Plate, Outline, Clip) closing in on the check; Content stays still inside Clip.
local function applyClose(self: Toast, close: number)
	local plateBase = self._base[self._plate]
	local left0 = plateBase.Position.X.Scale - plateBase.Size.X.Scale / 2
	local right0 = plateBase.Position.X.Scale + plateBase.Size.X.Scale / 2
	local ratio = self._banner:FindFirstChildOfClass("UIAspectRatioConstraint")
	local aspect = if ratio ~= nil and ratio.AspectRatio > 0 then ratio.AspectRatio else 1
	local half = plateBase.Size.Y.Scale / aspect / 2 -- the badge's radius in the banner's width units
	local checkX = self._base[self._check].Position.X.Scale
	local left = lerp(left0, checkX - half, close)
	local right = lerp(right0, checkX + half, close)
	local width = math.max(right - left, 1e-4)
	for _, part in self._pill do
		local saved = self._base[part]
		part.Position = UDim2.new(UDim.new((left + right) / 2, 0), saved.Position.Y)
		part.Size = UDim2.new(UDim.new(width, 0), saved.Size.Y)
	end
	local full = right0 - left0
	self._content.Size = UDim2.fromScale(full / width, 1)
	self._content.Position = UDim2.fromScale(((left0 + right0) / 2 - left) / width, 0.5)
end

local function apply(self: Toast, active: Active, pose: Pose)
	self._banner.Visible = pose.Banner
	self._pop.Scale = math.max(pose.Scale * pose.FlyScale, HIDDEN)
	self._check.Visible = pose.Check > 0.01
	self._stamp.Scale = math.max(pose.Check, HIDDEN)
	applyClose(self, pose.Close)
	if self._light ~= nil then
		(self._light :: UIShadow).Transparency = pose.Glow
	end
	local shine = self._shine
	if shine ~= nil then
		shine.Visible = pose.Shine ~= nil
		local band = self._band
		if pose.Shine ~= nil and band ~= nil then
			band.Offset = Vector2.new(pose.Shine :: number, 0)
		end
	end
	local beamGroup = self._beam
	if beamGroup ~= nil then
		beamGroup.GroupTransparency = pose.Beam
	end
	local saved = self._base[self._banner]
	if pose.Fly > 0 then
		if active.Fly == nil then
			active.Fly = flyGeometry(self)
		end
		local fly = active.Fly
		if fly ~= nil then
			local scale = pose.Scale * pose.FlyScale
			local badge = fly.Badge:Lerp(fly.Target, pose.Fly)
			local center = badge - fly.Offset * scale
			local shift = center - fly.Center
			self._banner.Position = UDim2.new(saved.Position.X.Scale, shift.X, saved.Position.Y.Scale, shift.Y)
		end
	else
		self._banner.Position = saved.Position
	end
	for _, cover in active.Covers do
		if cover.Scale ~= nil then
			(cover.Scale :: UIScale).Scale = math.max(pose.Cover, HIDDEN)
		else
			cover.Part.Visible = cover.Visible and pose.Cover >= 0.999
		end
	end
end

local function finish(self: Toast, now: number)
	local active = self._active
	if active == nil then
		return
	end
	self._active = nil
	restore(self, active)
	self._nextAt = now + T.Gap
	call(self._options.Hide)
end

local function find(self: Toast, key: string): Item?
	local active = self._active
	if active ~= nil and active.Item.Key == key then
		return active.Item
	end
	for _, item in self._queue do
		if item.Key == key then
			return item
		end
	end
	return nil
end

-- Queues the banner of a completed quest (its eruption just started).
function QuestToast.Queue(self: Toast, info: { [string]: any }, now: number): boolean
	if type(info) ~= "table" then
		return false
	end
	local key = if type(info.Key) == "string" then info.Key else ("Toast:" .. tostring(now))
	if find(self, key) ~= nil then
		return false
	end
	if #self._queue >= T.Queue then
		table.remove(self._queue, 1)
	end
	table.insert(self._queue, {
		Key = key,
		Text = if type(info.Text) == "string" then info.Text else "",
		Amount = if finite(info.Amount) then math.max(0, info.Amount) else 0,
		Kind = if type(info.Kind) == "string" and info.Kind ~= "" then info.Kind else "Coins",
		Lobby = info.Lobby == true,
		Claim = info.Claim == true, -- (2026-11-04, Missions build)
		At = now,
		DoneAt = nil,
	})
	return true
end

-- Its coins are in: the hold ends Timing.After later (within HoldMin .. HoldMax).
function QuestToast.Done(self: Toast, key: string, now: number)
	local item = find(self, key)
	if item ~= nil and item.DoneAt == nil then
		item.DoneAt = now
	end
end

local function begin(self: Toast, item: Item, now: number)
	local active: Active = { Item = item, Start = now, CutAt = nil, Covers = coversOf(self, item), Fly = nil, Pose = nil }
	self._active = active
	self._shown += 1
	fill(self, item)
	spanBeam(self, item)
	local pose = QuestToast.pose(0, holdEndOf(self, active, 0), lookOf(self), reduced(self))
	active.Pose = pose
	apply(self, active, pose)
	call(self._options.Show)
end

function QuestToast.Step(self: Toast, now: number)
	local active = self._active
	if active == nil then
		if now < self._nextAt then
			return
		end
		while #self._queue > 0 do
			local item = table.remove(self._queue, 1) :: Item
			local doneAt = item.DoneAt
			if doneAt ~= nil and now - doneAt > T.Stale then
				continue -- long over (the screen was away): not shown late
			end
			begin(self, item, now)
			break
		end
		return
	end
	local current = active :: Active
	local t = now - current.Start
	local interrupted = self._options.Interrupted
	if current.CutAt == nil and interrupted ~= nil then
		local ok, cut = pcall(interrupted, current.Item.Lobby)
		if ok and cut == true and t < holdEndOf(self, current, t) then
			current.CutAt = t -- the round-end show: leave now
		end
	end
	local pose = QuestToast.pose(t, holdEndOf(self, current, t), lookOf(self), reduced(self))
	current.Pose = pose
	if t >= pose.Finish then
		finish(self, now)
		return
	end
	apply(self, current, pose)
end

-- No banner, nothing waiting; everything as authored.
function QuestToast.Clear(self: Toast)
	table.clear(self._queue)
	if self._active ~= nil then
		finish(self, -math.huge)
	end
	self._nextAt = -math.huge
end

function QuestToast.Inspect(self: Toast): { [string]: any }
	local active = self._active
	local pose = if active ~= nil then active.Pose else nil
	local queued: { string } = {}
	for _, item in self._queue do
		table.insert(queued, item.Key)
	end
	return {
		Showing = if active ~= nil then active.Item.Key else nil,
		Phase = if pose ~= nil then pose.Phase else nil,
		Lobby = if active ~= nil then active.Item.Lobby else nil,
		Claim = if active ~= nil then active.Item.Claim else nil, -- (2026-11-04, Missions build)
		Cut = if active ~= nil then active.CutAt ~= nil else nil,
		Covered = if active ~= nil then #active.Covers else 0,
		Subtitle = if self._subtitle ~= nil then (self._subtitle :: TextLabel).Text else nil,
		Amount = if #self._amountLabels > 0 then self._amountLabels[#self._amountLabels].Text else nil,
		Queue = queued,
		Shown = self._shown,
	}
end

function QuestToast.Destroy(self: Toast)
	self:Clear()
	if self._subtitle ~= nil then
		(self._subtitle :: TextLabel).Text = self._subtitleBase
	end
	for _, label in self._amountLabels do
		label.Text = self._amountBase
	end
	if self._coin ~= nil then
		(self._coin :: GuiObject).Visible = self._coinVisible
	end
	self._pop:Destroy()
	self._stamp:Destroy()
end

return QuestToast
